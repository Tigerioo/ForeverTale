-- ForeverTale: character profile and native statistic observations.
-- All reads are event-driven. Individual APIs may be unavailable on a client.
--   1. Completed quest flags, including hidden quests (C_QuestLog.GetAllCompletedQuestIDs)
--   2. Mounts / Battle Pets / Toys collections (C_MountJournal / C_PetJournal / C_ToyBox)
--   3. Full Azeroth reputations (C_Reputation / GetFactionInfo dual compatibility)
--   4. Professions & learned recipe counts (GetProfessions / GetSkillLineInfo / C_TradeSkillUI)
--   5. PvP lifetime honorable kills & rank (GetPVPLifetimeStats / UnitPVPRank / GetPVPRankInfo)
--   6. Native Blizzard career statistics (GetStatisticsCategoryList / GetStatistic if available)

local _, AC = ...
local L = AC.L

local Profile = {}
AC.Profile = Profile
Profile._dataVersion = 1

local function BumpProfileDataVersion()
    Profile._dataVersion = (Profile._dataVersion or 1) + 1
end

local EMPTY_TBL = {}
local NATIVE_STAT_SYNC_THROTTLE_SEC = 60
local lastNativeStatSyncMono = -NATIVE_STAT_SYNC_THROTTLE_SEC
local nativeStatSyncDirty = false
local latestSync, activeScan
local syncRunning, forceAfterCombat, syncTimerSet = false, false, false
local syncCallbacks = {}

local function GetMonoSec()
    if type(GetTime) == "function" then
        return AC.SafeNumber(AC.SafeCall(GetTime), AC.Now())
    end
    return AC.Now()
end

local function IsInCombatSafe()
    if type(InCombatLockdown) == "function" then
        return AC.SafeBool(AC.SafeCall(InCombatLockdown)) == true
    end
    return false
end

local function GetLangKey()
    return (AC.IsEnglish and AC.IsEnglish()) and "en" or "zh"
end

local function CountTableKeys(tbl)
    if type(tbl) ~= "table" then return 0 end
    local n = 0
    for _ in pairs(tbl) do n = n + 1 end
    return n
end

local insightsCache = {}
local summaryCache = {}
local accountTotalsCache = nil

local STANDING_LABELS = {
    [1] = "仇恨",
    [2] = "敌对",
    [3] = "冷淡",
    [4] = "中立",
    [5] = "友善",
    [6] = "尊敬",
    [7] = "崇敬",
    [8] = "崇拜",
}

local STANDING_COLORS = {
    [1] = { 0.85, 0.25, 0.25 },
    [2] = { 0.90, 0.36, 0.30 },
    [3] = { 0.88, 0.56, 0.30 },
    [4] = { 0.85, 0.78, 0.45 },
    [5] = { 0.44, 0.86, 0.54 },
    [6] = { 0.36, 0.84, 0.80 },
    [7] = { 0.44, 0.72, 0.98 },
    [8] = { 0.98, 0.82, 0.38 },
}

function Profile.GetStandingLabel(id)
    return L[STANDING_LABELS[id or 4] or "中立"]
end

function Profile.GetStandingColor(id)
    local c = STANDING_COLORS[id or 4] or STANDING_COLORS[4]
    return c[1], c[2], c[3]
end

local function EnsureProfileDB()
    if not AC.db then
        return nil
    end
    AC.db.serverProfile = AC.db.serverProfile or {
        updatedAt = 0,
        completedQuestsTotal = 0,
        reputations = {},
        professions = {},
        recipeCounts = {},
        pvp = { lifetimeHK = 0, rankNumber = 0, rankName = L["无军衔"], rankProgress = 0 },
        collections = {
            mounts = { available = false, collected = 0, total = 0, items = {} },
            pets   = { available = false, collected = 0, total = 0, items = {} },
            toys   = { available = false, collected = 0, total = 0, items = {} },
        },
        statistics = {},
    }
    local sp = AC.db.serverProfile
    sp.reputations = sp.reputations or {}
    sp.professions = sp.professions or {}
    sp.recipeCounts = sp.recipeCounts or {}
    sp.pvp = sp.pvp or { lifetimeHK = 0, rankNumber = 0, rankName = L["无军衔"], rankProgress = 0 }
    sp.collections = sp.collections or {
        mounts = { available = false, collected = 0, total = 0, items = {} },
        pets   = { available = false, collected = 0, total = 0, items = {} },
        toys   = { available = false, collected = 0, total = 0, items = {} },
    }
    sp.statistics = sp.statistics or {}
    sp.statMap = sp.statMap or {}
    sp.bosses = sp.bosses or {}
    sp.statSnapshots = sp.statSnapshots or {}
    sp.statCatalog = nil
    return sp
end

-- 1. Quest completion flags (separate from lifetime statistic #98).
function Profile.ScanCompletedQuests()
    local sp = EnsureProfileDB()
    if not sp then return 0 end
    local count = 0
    if C_QuestLog and type(C_QuestLog.GetAllCompletedQuestIDs) == "function" then
        local ok, list = pcall(C_QuestLog.GetAllCompletedQuestIDs)
        if ok and type(list) == "table" then
            count = #list
        end
    end
    if count == 0 and type(GetQuestsCompleted) == "function" then
        -- Some clients fill a caller-provided table instead of returning one.
        local output = {}
        local ok, tbl = pcall(GetQuestsCompleted, output)
        if ok then
            for _, done in pairs(type(tbl) == "table" and tbl or output) do
                if AC.IsSafeValue(done) and done then count = count + 1 end
            end
        end
    end
    if count > (sp.completedQuestsTotal or 0) then
        sp.completedQuestsTotal = count
        BumpProfileDataVersion()
        if AC.MarkDirty then AC.MarkDirty("profile", "stamps") end
    end
    return sp.completedQuestsTotal or 0
end

-- A missing API or an unpopulated journal must not erase previously observed items.
local function SaveCollection(sp, key, rec)
    if rec.available then
        rec.updatedAt = AC.Now()
        sp.collections[key] = rec
    elseif not sp.collections[key] then
        sp.collections[key] = { available = false, collected = 0, total = 0, items = {} }
    end
end

-- 2. Collections: Mounts, Battle Pets, Toys
function Profile.ScanCollections(yieldInCoro)
    local sp = EnsureProfileDB()
    if not sp then return end

    -- Mounts
    local mRec = { available = false, collected = 0, total = 0, items = {} }
    if C_MountJournal and type(C_MountJournal.GetMountIDs) == "function" and type(C_MountJournal.GetMountInfoByID) == "function" then
        local ok, ids = pcall(C_MountJournal.GetMountIDs)
        if ok and type(ids) == "table" and #ids > 0 then
            mRec.available = true
            mRec.total = #ids
            local myFactionStr = AC.SafeString(AC.SafeCall(UnitFactionGroup, "player"), "")
            local myFactionNum = (myFactionStr == "Horde") and 0 or ((myFactionStr == "Alliance") and 1 or nil)
            for idx, mid in ipairs(ids) do
                local okI, name, spellId, icon, _, _, _, _, isFactionSpecific, factionNum, hideOnChar, isCollected = pcall(C_MountJournal.GetMountInfoByID, mid)
                local wrongFaction = (okI and AC.IsSafeValue(isFactionSpecific) and isFactionSpecific == true
                    and myFactionNum ~= nil and AC.IsSafeValue(factionNum) and factionNum ~= myFactionNum)
                if not okI or not AC.IsSafeValue(isCollected) or type(isCollected) ~= "boolean" then
                    mRec.available = false
                elseif isCollected then
                    mRec.collected = mRec.collected + 1
                    if #mRec.items < 60 and AC.IsSafeValue(name) and type(name) == "string" and name ~= "" then
                        table.insert(mRec.items, {
                            id = mid,
                            name = name,
                            icon = AC.IsSafeValue(icon) and icon or "Interface\\Icons\\Ability_Mount_RidingHorse",
                            spellId = AC.SafeNumber(spellId, 0),
                        })
                    end
                elseif okI and ((AC.IsSafeValue(hideOnChar) and hideOnChar == true) or wrongFaction) then
                    mRec.total = math.max(0, mRec.total - 1)
                end
                if yieldInCoro and (idx % 40 == 0) and AC.YieldIfOverBudget then
                    AC.YieldIfOverBudget()
                end
            end
        end
    elseif type(GetNumCompanions) == "function" and type(GetCompanionInfo) == "function" then
        local okN, num = pcall(GetNumCompanions, "MOUNT")
        if okN and AC.SafeNumber(num, 0) > 0 then
            mRec.available = true
            mRec.collected = AC.SafeNumber(num, 0)
            mRec.total = mRec.collected
            for i = 1, math.min(60, mRec.collected) do
                local okI, _, name, spellId, icon = pcall(GetCompanionInfo, "MOUNT", i)
                if okI and AC.IsSafeValue(name) and type(name) == "string" and name ~= "" then
                    table.insert(mRec.items, {
                        id = i,
                        name = name,
                        icon = AC.IsSafeValue(icon) and icon or "Interface\\Icons\\Ability_Mount_RidingHorse",
                        spellId = AC.SafeNumber(spellId, 0),
                    })
                end
            end
        end
    end
    SaveCollection(sp, "mounts", mRec)

    -- Pets
    local pRec = { available = false, collected = 0, total = 0, items = {} }
    if C_PetJournal and type(C_PetJournal.GetNumPets) == "function" then
        local ok, totalPets, ownedPets = pcall(C_PetJournal.GetNumPets)
        if ok and AC.SafeNumber(totalPets, 0) > 0 and AC.SafeNumber(ownedPets, -1) >= 0 then
            pRec.available = true
            pRec.total = AC.SafeNumber(totalPets, 0)
            pRec.collected = AC.SafeNumber(ownedPets, 0)
            if type(C_PetJournal.GetPetInfoByIndex) == "function" then
                local seen = {}
                for i = 1, math.min(pRec.total, 300) do
                    local okP, petID, speciesID, isOwned, customName, _, _, _, name, icon = pcall(C_PetJournal.GetPetInfoByIndex, i)
                    if okP and AC.IsSafeValue(isOwned) and isOwned == true then
                        local nm = (AC.IsSafeValue(customName) and type(customName) == "string" and customName ~= "" and customName)
                            or (AC.IsSafeValue(name) and name) or ""
                        local key = AC.SafeNumber(speciesID, 0)
                        if nm ~= "" and (key == 0 or not seen[key]) and #pRec.items < 60 then
                            if key > 0 then seen[key] = true end
                            table.insert(pRec.items, {
                                id = key,
                                name = nm,
                                icon = AC.IsSafeValue(icon) and icon or "Interface\\Icons\\INV_Box_PetCarrier_01",
                            })
                        end
                    end
                    if yieldInCoro and (i % 40 == 0) and AC.YieldIfOverBudget then
                        AC.YieldIfOverBudget()
                    end
                end
            end
        end
    elseif type(GetNumCompanions) == "function" and type(GetCompanionInfo) == "function" then
        local okN, num = pcall(GetNumCompanions, "CRITTER")
        if okN and AC.SafeNumber(num, 0) > 0 then
            pRec.available = true
            pRec.collected = AC.SafeNumber(num, 0)
            pRec.total = pRec.collected
            for i = 1, math.min(60, pRec.collected) do
                local okI, _, name, _, icon = pcall(GetCompanionInfo, "CRITTER", i)
                if okI and AC.IsSafeValue(name) and type(name) == "string" and name ~= "" then
                    table.insert(pRec.items, {
                        id = i,
                        name = name,
                        icon = AC.IsSafeValue(icon) and icon or "Interface\\Icons\\INV_Box_PetCarrier_01",
                    })
                end
            end
        end
    end
    SaveCollection(sp, "pets", pRec)

    -- Toys
    local tRec = { available = false, collected = 0, total = 0, items = {} }
    if C_ToyBox and type(C_ToyBox.GetNumToys) == "function" then
        local okT, numToys = pcall(C_ToyBox.GetNumToys)
        local totalT = AC.SafeNumber(okT and numToys or 0, 0)
        if totalT > 0 then
            tRec.total = totalT
            if type(C_ToyBox.GetToyFromIndex) == "function" and type(PlayerHasToy) == "function" then
                tRec.available = true
                local col = 0
                for i = 1, totalT do
                    local okIdx, itemId = pcall(C_ToyBox.GetToyFromIndex, i)
                    if okIdx and AC.SafeNumber(itemId, 0) > 0 then
                        local okHas, has = pcall(PlayerHasToy, itemId)
                        if not okHas or not AC.IsSafeValue(has) or type(has) ~= "boolean" then
                            tRec.available = false
                            break
                        elseif has then
                            col = col + 1
                            if #tRec.items < 60 and type(C_ToyBox.GetToyInfo) == "function" then
                                local okInfo, _, toyName, toyIcon = pcall(C_ToyBox.GetToyInfo, itemId)
                                if okInfo and AC.IsSafeValue(toyName) and type(toyName) == "string" and toyName ~= "" then
                                    table.insert(tRec.items, {
                                        id = itemId,
                                        name = toyName,
                                        icon = AC.IsSafeValue(toyIcon) and toyIcon or "Interface\\Icons\\INV_Misc_Toy_09",
                                    })
                                end
                            end
                        end
                    else
                        tRec.available = false
                        break
                    end
                    if yieldInCoro and (i % 40 == 0) and AC.YieldIfOverBudget then
                        AC.YieldIfOverBudget()
                    end
                end
                tRec.collected = col
            end
            if not tRec.available then
                -- Displayed totals include unowned toys. Use a learned count only
                -- when the displayed list covers the entire journal.
                local displayed = AC.SafeNumber(AC.SafeCall(C_ToyBox.GetNumTotalDisplayedToys), -1)
                local learned = AC.SafeNumber(AC.SafeCall(C_ToyBox.GetNumLearnedDisplayedToys), -1)
                if displayed == totalT and learned >= 0 and learned <= totalT then
                    tRec.available = true
                    tRec.collected = learned
                end
            end
        end
    end
    SaveCollection(sp, "toys", tRec)
    BumpProfileDataVersion()
    if AC.MarkDirty then AC.MarkDirty("profile", "stamps") end
end

-- 3. Reputations (C_Reputation modern + GetFactionInfo classic dual compatibility)
function Profile.ScanReputations()
    local sp = EnsureProfileDB()
    if not sp then return end

    local list = {}
    local seen = {}

    if C_Reputation and type(C_Reputation.GetNumFactions) == "function" and type(C_Reputation.GetFactionDataByIndex) == "function" then
        local okN, num = pcall(C_Reputation.GetNumFactions)
        num = okN and AC.SafeNumber(num, 0) or 0
        for i = 1, num do
            local okD, d = pcall(C_Reputation.GetFactionDataByIndex, i)
            if okD and type(d) == "table" and not d.isHeader and AC.IsSafeValue(d.name) and type(d.name) == "string" and d.name ~= "" then
                local fid = AC.SafeNumber(d.factionID, i)
                if not seen[fid] then
                    seen[fid] = true
                    local standing = AC.SafeNumber(d.reaction, 4)
                    local barMin = AC.SafeNumber(d.currentReactionThreshold, 0)
                    local barMax = AC.SafeNumber(d.nextReactionThreshold, 3000)
                    local barVal = AC.SafeNumber(d.currentStanding, 0)
                    local span = math.max(1, barMax - barMin)
                    local cur = math.max(0, barVal - barMin)
                    local pct = (standing >= 8) and 100 or math.min(100, math.floor((cur / span) * 100 + 0.5))
                    table.insert(list, {
                        id = fid,
                        name = d.name,
                        standing = standing,
                        standingLabel = Profile.GetStandingLabel(standing),
                        cur = (standing >= 8) and 999 or cur,
                        max = (standing >= 8) and 999 or span,
                        value = barVal,
                        pct = pct,
                    })
                end
            end
        end
    elseif type(GetNumFactions) == "function" and type(GetFactionInfo) == "function" then
        local okN, num = pcall(GetNumFactions)
        num = okN and AC.SafeNumber(num, 0) or 0
        for i = 1, num do
            local okF, name, _, standingID, barMin, barMax, barValue, _, _, isHeader, _, _, _, _, factionID = pcall(GetFactionInfo, i)
            if okF and not isHeader and AC.IsSafeValue(name) and type(name) == "string" and name ~= "" then
                local fid = AC.SafeNumber(factionID, i)
                if not seen[fid] then
                    seen[fid] = true
                    local st = AC.SafeNumber(standingID, 4)
                    local bMin = AC.SafeNumber(barMin, 0)
                    local bMax = AC.SafeNumber(barMax, 3000)
                    local bVal = AC.SafeNumber(barValue, 0)
                    local span = math.max(1, bMax - bMin)
                    local cur = math.max(0, bVal - bMin)
                    local pct = (st >= 8) and 100 or math.min(100, math.floor((cur / span) * 100 + 0.5))
                    table.insert(list, {
                        id = fid,
                        name = name,
                        standing = st,
                        standingLabel = Profile.GetStandingLabel(st),
                        cur = (st >= 8) and 999 or cur,
                        max = (st >= 8) and 999 or span,
                        value = bVal,
                        pct = pct,
                    })
                end
            end
        end
    end

    table.sort(list, function(a, b)
        if a.standing ~= b.standing then return a.standing > b.standing end
        if a.value ~= b.value then return a.value > b.value end
        return a.name < b.name
    end)

    if #list > 0 then
        sp.reputations = list
        BumpProfileDataVersion()
        if AC.MarkDirty then AC.MarkDirty("profile", "stamps") end
    end
end

-- 4. Professions & Learned Recipe Counts
local SECONDARY_PROFS = {
    ["烹饪"] = true, ["急救"] = true, ["钓鱼"] = true, ["考古学"] = true,
    ["Cooking"] = true, ["First Aid"] = true, ["Fishing"] = true, ["Archaeology"] = true,
}

local PRIMARY_PROFS = {
    ["炼金术"] = true, ["锻造"] = true, ["附魔"] = true, ["工程学"] = true, ["草药学"] = true,
    ["制皮"] = true, ["采矿"] = true, ["剥皮"] = true, ["裁缝"] = true, ["珠宝加工"] = true, ["铭文"] = true,
    ["Alchemy"] = true, ["Blacksmithing"] = true, ["Enchanting"] = true, ["Engineering"] = true, ["Herbalism"] = true,
    ["Leatherworking"] = true, ["Mining"] = true, ["Skinning"] = true, ["Tailoring"] = true,
}

function Profile.ScanProfessions()
    local sp = EnsureProfileDB()
    if not sp then return end

    local profs = {}
    local seen = {}

    if type(GetProfessions) == "function" and type(GetProfessionInfo) == "function" then
        local ok, p1, p2, arch, fish, cook, fa = pcall(GetProfessions)
        if ok then
            local slots = {
                { idx = p1, isPrimary = true },
                { idx = p2, isPrimary = true },
                { idx = cook, isPrimary = false },
                { idx = fa, isPrimary = false },
                { idx = fish, isPrimary = false },
                { idx = arch, isPrimary = false },
            }
            for _, sl in ipairs(slots) do
                if sl.idx then
                    local okI, name, icon, rank, maxRank = pcall(GetProfessionInfo, sl.idx)
                    if okI and AC.IsSafeValue(name) and type(name) == "string" and name ~= "" and not seen[name] then
                        seen[name] = true
                        local r = AC.SafeNumber(rank, 0)
                        local mr = math.max(1, AC.SafeNumber(maxRank, 75))
                        table.insert(profs, {
                            name = name,
                            icon = AC.IsSafeValue(icon) and icon or "Interface\\Icons\\Trade_BlackSmithing",
                            rank = r,
                            maxRank = mr,
                            pct = math.min(100, math.floor((r / mr) * 100 + 0.5)),
                            isPrimary = sl.isPrimary,
                            recipesKnown = (sp.recipeCounts and sp.recipeCounts[name]) or 0,
                        })
                    end
                end
            end
        end
    elseif type(GetNumSkillLines) == "function" and type(GetSkillLineInfo) == "function" then
        local okN, num = pcall(GetNumSkillLines)
        num = okN and AC.SafeNumber(num, 0) or 0
        for i = 1, num do
            local okS, name, isHeader, _, rank, _, _, maxRank = pcall(GetSkillLineInfo, i)
            if okS and not isHeader and AC.IsSafeValue(name) and type(name) == "string" and not seen[name] then
                if PRIMARY_PROFS[name] or SECONDARY_PROFS[name] then
                    seen[name] = true
                    local r = AC.SafeNumber(rank, 0)
                    local mr = math.max(1, AC.SafeNumber(maxRank, 75))
                    table.insert(profs, {
                        name = name,
                        icon = "Interface\\Icons\\Trade_BlackSmithing",
                        rank = r,
                        maxRank = mr,
                        pct = math.min(100, math.floor((r / mr) * 100 + 0.5)),
                        isPrimary = PRIMARY_PROFS[name] == true,
                        recipesKnown = (sp.recipeCounts and sp.recipeCounts[name]) or 0,
                    })
                end
            end
        end
    end

    if #profs > 0 then
        sp.professions = profs
        BumpProfileDataVersion()
        if AC.MarkDirty then AC.MarkDirty("profile", "stamps") end
    end
end

function Profile.CaptureOpenTradeSkillRecipes()
    local sp = EnsureProfileDB()
    if not sp then return end
    if C_TradeSkillUI and type(C_TradeSkillUI.GetBaseProfessionInfo) == "function" and type(C_TradeSkillUI.GetAllRecipeIDs) == "function" then
        if C_TradeSkillUI.IsTradeSkillLinked and C_TradeSkillUI.IsTradeSkillLinked() then return end
        local okB, base = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
        local okR, ids = pcall(C_TradeSkillUI.GetAllRecipeIDs)
        if okB and type(base) == "table" and AC.IsSafeValue(base.professionName) and type(base.professionName) == "string" and base.professionName ~= ""
            and okR and type(ids) == "table" then
            local learned = 0
            for _, rid in ipairs(ids) do
                if type(C_TradeSkillUI.GetRecipeInfo) == "function" then
                    local okI, info = pcall(C_TradeSkillUI.GetRecipeInfo, rid)
                    if okI and type(info) == "table" and info.learned == true then
                        learned = learned + 1
                    end
                else
                    learned = learned + 1
                end
            end
            if learned > 0 then
                sp.recipeCounts[base.professionName] = math.max(sp.recipeCounts[base.professionName] or 0, learned)
                Profile.ScanProfessions()
            end
        end
    elseif type(GetTradeSkillLine) == "function" and type(GetNumTradeSkills) == "function" then
        local okL, profName = pcall(GetTradeSkillLine)
        local okN, num = pcall(GetNumTradeSkills)
        if okL and AC.IsSafeValue(profName) and type(profName) == "string" and profName ~= "" and profName ~= "UNKNOWN" and okN then
            local learned = 0
            for i = 1, AC.SafeNumber(num, 0) do
                local okI, _, sType = pcall(GetTradeSkillInfo, i)
                if okI and sType ~= "header" then
                    learned = learned + 1
                end
            end
            if learned > 0 then
                sp.recipeCounts[profName] = math.max(sp.recipeCounts[profName] or 0, learned)
                Profile.ScanProfessions()
            end
        end
    end
end

-- 5. PvP Lifetime Honorable Kills & Classic Rank
function Profile.ScanPvP()
    local sp = EnsureProfileDB()
    if not sp then return end

    local hk = sp.pvp.lifetimeHK or 0
    if type(GetPVPLifetimeStats) == "function" then
        local ok, kills = pcall(GetPVPLifetimeStats)
        if ok and AC.IsSafeValue(kills) then
            hk = math.max(hk, AC.SafeNumber(kills, 0))
        end
    end

    local rankNum = sp.pvp.rankNumber or 0
    local rankName = sp.pvp.rankName or ""
    if rankName == "" or rankName == "Unranked" or rankName == "无军衔" then
        rankName = ""
    end
    local rankPct = sp.pvp.rankProgress or 0
    if type(UnitPVPRank) == "function" and type(GetPVPRankInfo) == "function" then
        local okR, r = pcall(UnitPVPRank, "player")
        if okR and AC.SafeNumber(r, 0) > 0 then
            local okI, rName, rNum = pcall(GetPVPRankInfo, r)
            if okI and AC.IsSafeValue(rName) and type(rName) == "string" and rName ~= "" and rName ~= "Unranked" then
                rankName = rName
                rankNum = AC.SafeNumber(rNum, 0)
            end
        end
    end
    if type(GetPVPRankProgress) == "function" then
        local okP, prog = pcall(GetPVPRankProgress)
        if okP and AC.IsSafeValue(prog) and type(prog) == "number" then
            rankPct = math.floor(math.max(0, math.min(1, prog)) * 100 + 0.5)
        end
    end

    local todayHK, yesterdayHK = sp.pvp.todayHK or 0, sp.pvp.yesterdayHK or 0
    local thisWeekHK, thisWeekHonor = sp.pvp.thisWeekHK or 0, sp.pvp.thisWeekHonor or 0
    local lastWeekHK, lastWeekHonor = sp.pvp.lastWeekHK or 0, sp.pvp.lastWeekHonor or 0
    if type(GetPVPSessionStats) == "function" then
        local ok, thk = pcall(GetPVPSessionStats)
        if ok and AC.IsSafeValue(thk) then todayHK = AC.SafeNumber(thk, todayHK) end
    end
    if type(GetPVPYesterdayStats) == "function" then
        local ok, yhk = pcall(GetPVPYesterdayStats)
        if ok and AC.IsSafeValue(yhk) then yesterdayHK = AC.SafeNumber(yhk, yesterdayHK) end
    end
    if type(GetPVPThisWeekStats) == "function" then
        local ok, whk, whon = pcall(GetPVPThisWeekStats)
        if ok and AC.IsSafeValue(whk) then
            thisWeekHK = AC.SafeNumber(whk, thisWeekHK)
            thisWeekHonor = AC.SafeNumber(whon, thisWeekHonor)
        end
    end
    if type(GetPVPLastWeekStats) == "function" then
        local ok, lhk, lhon = pcall(GetPVPLastWeekStats)
        if ok and AC.IsSafeValue(lhk) then
            lastWeekHK = AC.SafeNumber(lhk, lastWeekHK)
            lastWeekHonor = AC.SafeNumber(lhon, lastWeekHonor)
        end
    end

    sp.pvp = {
        lifetimeHK = hk,
        todayHK = todayHK,
        yesterdayHK = yesterdayHK,
        thisWeekHK = thisWeekHK,
        thisWeekHonor = thisWeekHonor,
        lastWeekHK = lastWeekHK,
        lastWeekHonor = lastWeekHonor,
        rankNumber = rankNum,
        rankName = rankName,
        rankProgress = rankPct,
    }
    BumpProfileDataVersion()
    if AC.MarkDirty then AC.MarkDirty("pvp", "profile", "stamps") end
end

-- 6. Native Blizzard Statistics, Snapshots, Official Recipes & 34-Boss Wall (v1.5.0)
local FOREVER_BOSS_IDS = {
    [63571] = true, [63572] = true, [63589] = true, [63573] = true,
    [63574] = true, [63575] = true, [63580] = true, [63581] = true,
    [90001] = true, [90002] = true, [90003] = true, [90004] = true,
}

local BOSS_ORDER = {
    15027, 15028, 63570, 1092, 15029, 6137, 6139, 6140, 6141, 6786, 1093,
    6142, 1094, 6143, 6144, 1095, 6146, 6145, 1096, 15030, 15031, 1098,
    63573, 63571, 90001, 63572, 63589, 90002, 90003, 63575, 90004, 63574, 63580, 63581,
}
local BOSS_ORDER_IDX = {}
for idx, bid in ipairs(BOSS_ORDER) do
    BOSS_ORDER_IDX[bid] = idx
end

-- 4 WoW Forever 1.60.1 new 5-man dungeons present in Blizzard's Delver achievements (62031/62032/62033)
-- but omitted from Blizzard's native [消灭首领] statistic category. Auto-dedupes if Blizzard adds them later!
local SUPPLEMENTAL_FOREVER_BOSSES = {
    { id = 90001, boss = "遗迹守护者",   dungeon = "挖掘场：湿地", isForever = true, order = 25, legacyKey = "挖掘场：湿地", aliases = { "遗迹守护者", "Relic Guardian", "Excavation Site: Wetlands" } },
    { id = 90002, boss = "沉没之城尾王", dungeon = "沉没之城",     isForever = true, order = 28, legacyKey = "沉没之城",     aliases = { "沉没之城", "辛阿卡", "祖阿莱", "The Drowned City" } },
    { id = 90003, boss = "克罗多克督军", dungeon = "克罗多克要塞", isForever = true, order = 29, legacyKey = "克罗多克要塞", aliases = { "克罗多克", "Krol'dok Stronghold" } },
    { id = 90004, boss = "黑喉大酋长",   dungeon = "黑喉要塞",     isForever = true, order = 31, legacyKey = "黑喉要塞",     aliases = { "黑喉", "Blackmaw Hold" } },
}

local PROF_RECIPE_STAT_IDS = {
    ["烹饪"] = 1745, ["Cooking"] = 1745,
    ["急救"] = 1748, ["First Aid"] = 1748,
    ["附魔"] = 178,  ["Enchanting"] = 178,
    ["炼金术"] = 1729, ["Alchemy"] = 1729,
    ["锻造"] = 1730, ["Blacksmithing"] = 1730,
    ["工程学"] = 1734, ["Engineering"] = 1734,
    ["铭文"] = 1735, ["Inscription"] = 1735,
    ["制皮"] = 1740, ["Leatherworking"] = 1740,
    ["裁缝"] = 1741, ["Tailoring"] = 1741,
    ["采矿"] = 3216, ["Mining"] = 3216,
}

-- Never infer the presence of a statistic from "value > 0". The client
-- distinguishes a recorded zero from an unreadable value or a "--" placeholder.
local LIFETIME_IDS = { [98] = true, [107] = true, [60] = true }
local PVP_COUNTERS = { [1501] = true, [318] = true, [381] = true, [588] = true }
local MONEY_IDS = {
    [328] = true, [753] = true, [326] = true, [333] = true, [921] = true,
    [919] = true, [334] = true, [1146] = true, [1148] = true,
}

local function CleanStat(v)
    local s = AC.SafeString(v, "")
    if s == "" or s:match("^%d+$") then return s end
    if s:find("|", 1, true) then
        s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    end
    s = s:gsub("，", ","):gsub("\194\160", " "):gsub("\226\128\175", " ")
    return s:gsub("(%d) (%d)", "%1,%2"):match("^%s*(.-)%s*$")
end

local function ParseCount(s)
    if s:find(",", 1, true) then
        -- Reject malformed grouping instead of silently truncating a count.
        local first, rest = s:match("^(%d%d?%d?)(,.*)$")
        if not first or rest:gsub(",%d%d%d", "") ~= "" then return nil end
        s = s:gsub(",", "")
    end
    local value = s:match("^%d+$") and tonumber(s)
    if value and value < math.huge then return value end
end

function Profile.ParseCounter(raw)
    return ParseCount(CleanStat(raw))
end

local function ParseCopper(s)
    if not s:find("|T", 1, true) then return ParseCount(s) end
    local total = 0
    while s ~= "" do
        local amount, texture, rest = s:match("^([%d,]+)%s*|T([^|]+)|t%s*(.*)$")
        if not amount then return nil end
        local n = ParseCount(amount)
        local unit = texture:find("GoldIcon", 1, true) and 10000
            or texture:find("SilverIcon", 1, true) and 100
            or texture:find("CopperIcon", 1, true) and 1
        if not n or not unit then return nil end
        total, s = total + n * unit, rest
    end
    if total < math.huge then return total end
end

local function ParseNumericStat(s, id, isBoss)
    if LIFETIME_IDS[id] or PVP_COUNTERS[id] or isBoss then return ParseCount(s) end
    if MONEY_IDS[id] or s:find("MoneyFrame", 1, true) then return ParseCopper(s) end
    if s:match("^%d+%.%d+$") then return AC.SafeNumber(s, 0) end
    local lead = s:match("^([%d,]+)")
    if lead then return ParseCount(lead) end
end

-- Public helpers preserve the zero default expected by existing displays.
function Profile.ParseMoneyCopper(v)
    return ParseCopper(CleanStat(v)) or 0
end

function Profile.ParseLeadNumber(v)
    return ParseNumericStat(CleanStat(v)) or 0
end

local function ReadStatMap(sp)
    if type(sp.statMap) == "table" and next(sp.statMap) then return sp.statMap end
    -- Older saves only stored the list. Do not write to an offline character.
    if not sp.statistics or #sp.statistics == 0 then return EMPTY_TBL end
    local sm = {}
    for _, st in ipairs(sp.statistics) do
        if st.id then sm[st.id] = st.value end
    end
    return sm
end

-- Statistic 334 is maximum money held. Missing/unreadable is distinct from 0.
function Profile.GetOfficialGoldPeak(db)
    local sp = db and db.serverProfile
    if not sp then return nil end
    local map = sp.statMap or EMPTY_TBL
    local raw = map[334] or map["334"]
    if raw == nil then
        for _, stat in ipairs(sp.statistics or EMPTY_TBL) do
            if tonumber(stat.id) == 334 then raw = stat.value break end
        end
    end
    return ParseCopper(CleanStat(raw))
end

-- Read-only diagnostics. A general profile refresh (collections, PvP, etc.)
-- never makes an old statistic appear fresh. Legacy timestamps are unknown.
function Profile.GetSourceReport(charKey)
    local db, isLive = AC.Analytics.GetCharacterDB(charKey)
    local sp = (db and db.serverProfile) or EMPTY_TBL
    local summary = (db and db.summary) or EMPTY_TBL
    local sm = ReadStatMap(sp)
    local sync = sp.statSync or EMPTY_TBL
    local retainedAt = sync.retainedAt or EMPTY_TBL
    local current = isLive and sync == latestSync and (sync.received or 0) > 0
    local function metric(id, tracked)
        local official = ParseCount(CleanStat(sm[id]))
        local fresh = current and retainedAt[id] == nil
        tracked = AC.ReadCounter(tracked)
        return {
            trackedKnown = tracked ~= nil,
            id = id,
            value = official or tracked or 0,
            official = official,
            tracked = tracked or 0,
            source = not official and "tracked" or (fresh and "official" or "cached"),
            updatedAt = official and (retainedAt[id] or sync.updatedAt) or 0,
        }
    end
    return {
        isLive = isLive,
        status = isLive and sync ~= latestSync and "unscanned" or sync.status or "unscanned",
        attemptedAt = sync.attemptedAt or 0,
        updatedAt = sync.updatedAt or 0,
        received = sync.received or 0,
        retained = sync.retained or CountTableKeys(sm),
        pending = isLive and (syncRunning or forceAfterCombat or activeScan ~= nil),
        metrics = {
            quests = metric(98, summary.totalQuests),
            kills = metric(107, summary.totalKills),
            deaths = metric(60, summary.totalDeaths),
        },
    }
end

function Profile.ParseParenLabel(vStr)
    if type(vStr) ~= "string" then
        return ""
    end
    return vStr:match("%((.-)%)") or vStr:match("（(.-)）") or ""
end

local function ParseBossDisplayName(rawName)
    if type(rawName) ~= "string" or rawName == "" then
        return "", ""
    end
    -- Chinese: "消灭艾德温·范克里夫（死亡矿井）" / "杀死莫格莱尼（血色修道院）"
    local bZh, dZh = rawName:match("^(.-)（(.-)）$")
    if bZh and dZh then
        bZh = bZh:gsub("^消灭", ""):gsub("^杀死", ""):gsub("^击败", "")
        return bZh, dZh
    end
    -- English: "Edwin VanCleef kills (The Deadmines)" / "Defeat X (Dungeon)"
    local bEn, dEn = rawName:match("^(.-)%s*%((.-)%)$")
    if bEn and dEn then
        bEn = bEn:gsub("%s+[Kk]ills$", ""):gsub("^[Dd]efeat%s+", ""):gsub("^[Kk]ill%s+", "")
        return bEn, dEn
    end
    return rawName, ""
end

-- Classic 5-man & Raid Final Bosses (zhCN + enUS fallback; plus live matching against all 30 Blizzard [消灭首领] bosses incl. WoW Forever originals!)
local FINAL_BOSS_KEYWORDS = {
    -- 5-Man Dungeons (Classic)
    "塔拉加曼", "巴扎兰", "Taragaman", "Bazzalan",
    "范克里夫", "VanCleef",
    "穆坦努斯", "Mutanus",
    "阿鲁高", "Arugal",
    "阿库麦尔", "Aku'mai",
    "巴吉尔", "巴基尔", "特雷德", "斯瑞德", "Bazil Thredd",
    "瑟玛普拉格", "Thermaplugg",
    "卡尔加", "刺肋", "Charlga",
    "萨尔诺斯", "杜安", "赫洛德", "怀特迈恩", "莫格莱尼",
    "Thalnos", "Doan", "Herod", "Whitemane", "Mograine",
    "亚门纳尔", "Amnennar",
    "阿扎达斯", "Archaedas",
    "乌克兹", "沙顶", "Ukorz",
    "瑟莱德丝", "Theradras",
    "伊兰尼库斯", "Eranikus",
    "索瑞森", "Thaurissan",
    "维姆萨拉克", "Wyrmthalak",
    "达基萨斯", "Drakkisath",
    "奥兹恩", "戈多克", "托塞德林", "Alzzin", "Gordok", "Tortheldrin",
    "加丁", "Gandling",
    "瑞文戴尔", "巴纳扎尔", "Rivendare", "Balnazzar",
    -- WoW Forever 1.60.1 New 5-Man & Raid Final Bosses
    "杜根·挽锤", "拉斯玛尔", "遗迹守护者", "Relic Guardian",
    "大法师之影", "被无视的琳恩", "烈焰咆哮者", "娜娜亚",
    "荒野之王", "索尼娅·暗影之谷",
    -- Classic Raids
    "奥妮克希亚", "Onyxia",
    "拉格纳罗斯", "Ragnaros",
    "奈法利安", "Nefarian",
    "哈卡", "Hakkar",
    "奥斯里安", "Ossirian",
    "克苏恩", "C'Thun",
    "克尔苏加德", "Kel'Thuzad",
}

function Profile.IsFinalBoss(encounterName)
    if type(encounterName) ~= "string" or encounterName == "" then
        return false
    end
    local lowerEnc = encounterName:lower()

    -- 1. Live match against Blizzard's native [消灭首领] final-boss list (includes all 8 WoW Forever original final bosses!)
    local sp = AC.db and AC.db.serverProfile
    if sp and type(sp.bosses) == "table" then
        for _, b in ipairs(sp.bosses) do
            local bn = b.boss or b.bossName or ""
            if bn ~= "" then
                local lbn = bn:lower()
                if lowerEnc == lbn or lowerEnc:find(lbn, 1, true) or lbn:find(lowerEnc, 1, true) then
                    return true
                end
            end
        end
    end

    -- 2. Classic 5-man & Raid final boss fallback table (zhCN + enUS)
    for i = 1, #FINAL_BOSS_KEYWORDS do
        local kw = FINAL_BOSS_KEYWORDS[i]:lower()
        if lowerEnc:find(kw, 1, true) then
            return true
        end
    end
    return false
end

-- Query Blizzard official [消灭首领] kill count BEFORE post-kill refresh so true first-kills are verified against server history.
-- Returns numeric count (0, 1, ...) if the boss is tracked in sp.bosses, or nil if unavailable.
function Profile.GetOfficialBossKills(encounterName)
    if type(encounterName) ~= "string" or encounterName == "" then
        return nil
    end
    local sp = AC.db and AC.db.serverProfile
    if not sp or type(sp.bosses) ~= "table" or #sp.bosses == 0 then
        return nil
    end
    local lowerEnc = encounterName:lower()
    local aliases = {
        ["巴基尔·斯瑞德"] = { "巴吉尔·特雷德", "巴基尔·斯瑞德", "bazil thredd" },
        ["巴吉尔·特雷德"] = { "巴吉尔·特雷德", "巴基尔·斯瑞德", "bazil thredd" },
        ["机械师瑟玛普拉格"] = { "麦克尼尔·瑟玛普拉格", "机械师瑟玛普拉格", "thermaplugg" },
        ["莫格莱尼"] = { "雷诺·莫格莱尼", "大检察官怀特迈恩", "莫格莱尼", "whitemane", "mograine" },
    }
    for _, b in ipairs(sp.bosses) do
        local bn = b.boss or b.bossName or ""
        if bn ~= "" then
            local lbn = bn:lower()
            if lowerEnc == lbn or lowerEnc:find(lbn, 1, true) or lbn:find(lowerEnc, 1, true) then
                if b.available == false then return nil end
                return AC.SafeNumber(b.kills, 0)
            end
            local al = aliases[bn]
            if al then
                for _, a in ipairs(al) do
                    if lowerEnc:find(a, 1, true) or a:find(lowerEnc, 1, true) then
                        if b.available == false then return nil end
                        return AC.SafeNumber(b.kills, 0)
                    end
                end
            end
        end
    end
    return nil
end

local function SyncOfficialRecipeCounts(sp)
    if not sp or not sp.statMap then return end
    -- Prefer name-based matching over hardcoded stat IDs so patch ID changes never misattribute recipes
    local nameMatched = {}
    for _, st in ipairs(sp.statistics or {}) do
        local sName = type(st.name) == "string" and st.name or ""
        local lowerS = sName:lower()
        if sName ~= "" and (sName:find("配方", 1, true) or sName:find("图纸", 1, true) or lowerS:find("recipe", 1, true) or lowerS:find("pattern", 1, true) or lowerS:find("schematic", 1, true)) then
            local cnt = Profile.ParseLeadNumber(st.value)
            if cnt > 0 then
                for _, pr in ipairs(sp.professions or {}) do
                    if pr.name and pr.name ~= "" and (sName:find(pr.name, 1, true) or lowerS:find(pr.name:lower(), 1, true)) then
                        if cnt > (nameMatched[pr.name] or 0) then
                            nameMatched[pr.name] = cnt
                        end
                    end
                end
            end
        end
    end
    for _, pr in ipairs(sp.professions or {}) do
        local cnt = nameMatched[pr.name] or 0
        if cnt == 0 then
            local sid = PROF_RECIPE_STAT_IDS[pr.name]
            if sid and sp.statMap[sid] then
                cnt = Profile.ParseLeadNumber(sp.statMap[sid])
            end
        end
        if cnt > (pr.recipesKnown or 0) then
            pr.recipesKnown = cnt
            sp.recipeCounts[pr.name] = math.max(sp.recipeCounts[pr.name] or 0, cnt)
        end
    end
end

local function UpdateStatSnapshots(sp, numMap)
    -- Seed only the first *successful* observation of each ID in this period.
    -- Neither a retained value nor a failed read is a new baseline.
    local function update(mode, key, period)
        local snap = sp.statSnapshots[mode]
        if type(snap) ~= "table" or snap[key] ~= period or type(snap.vals) ~= "table" then
            snap = { [key] = period, vals = {} }
            sp.statSnapshots[mode] = snap
        end
        for id, val in pairs(numMap) do
            if type(snap.vals[id]) ~= "number" then snap.vals[id] = val end
        end
    end
    update("daily", "date", AC.DateKey())
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db.summary or EMPTY_TBL).currentLevel or 0)
    if lv > 0 then update("level", "level", lv) end
end

function Profile.GetStatDelta(sp, statId, mode, level)
    if not sp or not sp.statMap or not sp.statSnapshots then return 0 end
    local snap = sp.statSnapshots[mode == "level" and "level" or "daily"]
    if not snap or type(snap.vals) ~= "table" then return 0 end
    if mode == "level" then
        if level and snap.level ~= level then return 0 end
    elseif snap.date ~= AC.DateKey() then
        return 0
    end
    local base = snap.vals[statId]
    if type(base) ~= "number" then return 0 end
    local cur = ParseNumericStat(CleanStat(sp.statMap[statId]), statId)
    return cur and math.max(0, cur - base) or 0
end

-- The scan is staged entirely in local tables. Lua coroutines can yield for
-- multiple frames; a newer synchronous scan (e.g. logout) always wins.
function Profile.ScanNativeStatistics(yieldInCoro)
    local sp = EnsureProfileDB()
    if not sp then return false end
    local scan = { attemptedAt = AC.Now(), received = 0, retained = 0 }
    activeScan = scan
    nativeStatSyncDirty = false
    local prior = sp.statSync or EMPTY_TBL
    local oldMap = ReadStatMap(sp)
    local function finish(status)
        if activeScan ~= scan then return false end
        activeScan = nil
        scan.status = status
        if scan.received == 0 then
            scan.retained = CountTableKeys(oldMap)
            scan.updatedAt = prior.updatedAt or 0
            scan.retainedAt = prior.retainedAt
        end
        sp.statSync, latestSync = scan, scan
        lastNativeStatSyncMono = GetMonoSec()
        BumpProfileDataVersion()
        if AC.MarkDirty then AC.MarkDirty("profile", "stamps") end
        return scan.received > 0
    end
    if type(GetStatisticsCategoryList) ~= "function" or type(GetCategoryNumAchievements) ~= "function"
        or type(GetAchievementInfo) ~= "function" or type(GetStatistic) ~= "function" then
        return finish("unsupported")
    end
    local cats = AC.SafeCall(GetStatisticsCategoryList)
    if type(cats) ~= "table" or #cats == 0 then return finish("failed") end

    local stats, statMap, numMap, bosses, seen = {}, {}, {}, {}, {}
    local partial = false
    for _, catId in ipairs(cats) do
        local catName, parentId = AC.SafeCall(GetCategoryInfo, catId)
        local cLabel = AC.SafeString(catName, L["生涯统计"])
        local n = AC.SafeNumber(AC.SafeCall(GetCategoryNumAchievements, catId), -1)
        if n < 0 then partial = true end
        local isBossCat = cLabel == "消灭首领" or cLabel == "消滅首領" or cLabel:lower() == "bosses"
        for i = 1, n do
            local aid, name = AC.SafeCall(GetAchievementInfo, catId, i)
            aid, name = AC.SafeNumber(aid, 0), AC.SafeString(name, "")
            if aid <= 0 or name == "" then
                partial = true
            elseif not seen[aid] then
                local isBoss = BOSS_ORDER_IDX[aid] or isBossCat
                local raw = AC.SafeString(AC.SafeCall(GetStatistic, aid), "")
                local clean = CleanStat(raw)
                local number = ParseNumericStat(clean, aid, isBoss)
                local available = clean ~= "" and not clean:match("^%-+$") and clean ~= "N/A" and clean ~= "—"
                if LIFETIME_IDS[aid] or PVP_COUNTERS[aid] or isBoss or MONEY_IDS[aid] then
                    available = number ~= nil
                elseif number == nil and oldMap[aid] and ParseNumericStat(CleanStat(oldMap[aid]), aid) then
                    -- Preserve numeric statistics on transient text/"loading" replies.
                    available = false
                end
                if available then
                    seen[aid] = true
                    statMap[aid], numMap[aid] = raw, number
                    scan.received = scan.received + 1
                    if clean ~= "0" then
                        stats[#stats + 1] = {
                            id = aid,
                            catId = catId,
                            parentId = AC.SafeNumber(parentId, -1),
                            category = cLabel,
                            name = name,
                            value = raw,
                        }
                    end
                elseif clean ~= "--" then
                    partial = true
                end
                if isBoss then
                    local bName, dName = ParseBossDisplayName(name)
                    local kills = number or ParseCount(CleanStat(oldMap[aid]))
                    bosses[aid] = {
                        id = aid,
                        rawName = name,
                        boss = bName ~= "" and bName or name,
                        dungeon = dName,
                        kills = kills or 0,
                        available = kills ~= nil,
                        isForever = FOREVER_BOSS_IDS[aid] == true,
                        order = BOSS_ORDER_IDX[aid] or 999,
                    }
                end
            end
            if yieldInCoro and (i % 20 == 0) and AC.YieldIfOverBudget then AC.YieldIfOverBudget() end
        end
        if yieldInCoro and AC.YieldIfOverBudget then AC.YieldIfOverBudget() end
    end
    if activeScan ~= scan then return false end
    if scan.received == 0 then return finish("failed") end

    -- Store timestamps only for retained IDs. Repeated partial scans cannot
    -- advance the timestamp of a missing metric, even after a complete failure.
    scan.updatedAt = AC.Now()
    scan.retainedAt = {}
    for id, raw in pairs(oldMap) do
        if not seen[id] then
            statMap[id] = raw
            scan.retained = scan.retained + 1
            scan.retainedAt[id] = (prior.retainedAt and prior.retainedAt[id]) or prior.updatedAt or 0
        end
    end
    for _, row in ipairs(sp.statistics) do
        if row.id and not seen[row.id] and statMap[row.id] == row.value then
            stats[#stats + 1] = row
        end
    end
    for _, b in ipairs(sp.bosses) do
        if b.id and (not bosses[b.id] or (not bosses[b.id].available and (b.kills or 0) > 0)) then
            bosses[b.id] = b
        end
    end
    local sorted = {}
    for _, b in pairs(bosses) do sorted[#sorted + 1] = b end
    table.sort(sorted, function(a, b)
        local ak, bk = a.kills or 0, b.kills or 0
        if (ak > 0) ~= (bk > 0) then return ak > bk end
        if (a.order or 999) ~= (b.order or 999) then return (a.order or 999) < (b.order or 999) end
        return a.id < b.id
    end)

    sp.statistics, sp.statMap, sp.bosses = stats, statMap, sorted
    UpdateStatSnapshots(sp, numMap)
    SyncOfficialRecipeCounts(sp)
    for id in pairs(LIFETIME_IDS) do
        if not seen[id] then partial = true end
    end
    return finish((partial or scan.retained > 0) and "partial" or "ready")
end

function Profile.ScanAll()
    local sp = EnsureProfileDB()
    if not sp then return nil end
    if IsInCombatSafe() then
        -- Older refresh buttons still call this synchronous entry point.
        -- The core scheduler resumes queued jobs after PLAYER_REGEN_ENABLED.
        if AC.RunSlicedJob then
            AC.RunSlicedJob("profile_full_refresh", Profile.ScanAllInCoroutine, { budgetMs = 1.8, replace = true })
        end
        return sp
    end
    Profile.ScanCompletedQuests()
    Profile.ScanCollections(false)
    Profile.ScanReputations()
    Profile.ScanProfessions()
    Profile.ScanPvP()
    Profile.ScanNativeStatistics(false)
    sp.updatedAt = AC.Now()
    BumpProfileDataVersion()
    if AC.MarkDirty then AC.MarkDirty("profile", "pvp", "stamps") end
    return sp
end

-- Chunked combat-safe login scan invoked inside AC.RunLoginPipeline() coroutine (<= 1.8ms/frame)
function Profile.ScanAllInCoroutine()
    local sp = EnsureProfileDB()
    if not sp then return nil end
    Profile.ScanCompletedQuests()
    if AC.YieldIfOverBudget then AC.YieldIfOverBudget() end
    Profile.ScanCollections(true)
    if AC.YieldIfOverBudget then AC.YieldIfOverBudget() end
    Profile.ScanReputations()
    if AC.YieldIfOverBudget then AC.YieldIfOverBudget() end
    Profile.ScanProfessions()
    if AC.YieldIfOverBudget then AC.YieldIfOverBudget() end
    Profile.ScanPvP()
    if AC.YieldIfOverBudget then AC.YieldIfOverBudget() end
    Profile.ScanNativeStatistics(true)
    sp.updatedAt = AC.Now()
    BumpProfileDataVersion()
    if AC.MarkDirty then AC.MarkDirty("profile", "pvp", "stamps") end
    return sp
end

-- One deferred refresh per burst of events. No polling while idle or in
-- combat, and no lost changes when an event arrives during a sliced scan.
local function ScheduleStatSync()
    if syncTimerSet or syncRunning or IsInCombatSafe() or not (C_Timer and C_Timer.After) then return end
    local wait = math.max(2, NATIVE_STAT_SYNC_THROTTLE_SEC - (GetMonoSec() - lastNativeStatSyncMono))
    syncTimerSet = true
    C_Timer.After(wait, function()
        syncTimerSet = false
        Profile.SyncNativeStatsIfDirty(false)
    end)
end

function Profile.MarkStatsDirty()
    if nativeStatSyncDirty then return end
    nativeStatSyncDirty = true
    if AC.MarkDirty then AC.MarkDirty("profile", "stamps") end
    ScheduleStatSync()
end

function Profile.SyncNativeStatsIfDirty(force, callback)
    if not force and not nativeStatSyncDirty then return false end
    if type(callback) == "function" then syncCallbacks[#syncCallbacks + 1] = callback end
    if syncRunning and force ~= "sync" then return true end
    if IsInCombatSafe() then
        nativeStatSyncDirty = true
        if force then forceAfterCombat = true end
        return false
    end
    if not force and (GetMonoSec() - lastNativeStatSyncMono) < NATIVE_STAT_SYNC_THROTTLE_SEC then
        ScheduleStatSync()
        return false
    end
    forceAfterCombat, syncRunning = false, true
    local success = false
    local function run(sliced)
        Profile.ScanCompletedQuests()
        if sliced and AC.YieldIfOverBudget then AC.YieldIfOverBudget() end
        success = Profile.ScanNativeStatistics(sliced)
        if AC.Goals and AC.Goals.CheckCompletion then AC.Goals.CheckCompletion() end
    end
    local function done(ok)
        syncRunning = false
        if not ok then activeScan = nil end
        if nativeStatSyncDirty then ScheduleStatSync() end
        local callbacks = syncCallbacks
        syncCallbacks = {}
        for _, fn in ipairs(callbacks) do pcall(fn, ok and success) end
    end
    if force == "sync" or not AC.RunSlicedJob then
        run(false)
        done(true)
    else
        AC.RunSlicedJob("profile_stat_sync", function() run(true) end, { budgetMs = 1.8, onDone = done })
    end
    return true
end

function Profile.GetCareerInsights(charKey, deltaMode)
    local db, isLive = AC.Analytics.GetCharacterDB(charKey)
    if isLive and db and not AC.RunLoginPipeline and not IsInCombatSafe()
        and (not db.serverProfile or (db.serverProfile.updatedAt or 0) == 0) then
        Profile.ScanAll()
    elseif isLive and nativeStatSyncDirty then
        Profile.SyncNativeStatsIfDirty(false)
    end
    local effKey = charKey or AC.charKey or "__live__"
    local mode = deltaMode or "daily"
    local lang = GetLangKey()
    local sp = (db and db.serverProfile) or EMPTY_TBL
    local dataVer = Profile._dataVersion or 1
    local epHeritage = AC.GetEpoch and AC.GetEpoch("heritage") or 0
    local epMeta = AC.GetEpoch and AC.GetEpoch("meta") or 0

    local totalPlayedSec = (db and db.summary and db.summary.totalPlayedSec) or 0
    if isLive and AC.GetLivePlayedSeconds then
        totalPlayedSec = select(1, AC.GetLivePlayedSeconds())
    end
    local today = mode == "daily" and AC.DateKey() or nil
    local playerLv = (db and db.summary and db.summary.currentLevel) or 1
    if isLive then playerLv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), playerLv) end
    if not playerLv or playerLv < 1 then playerLv = 1 end

    local localBossKills = (db and db.summary and db.summary.bossFirstKills) or EMPTY_TBL
    local bfkCount = CountTableKeys(localBossKills)
    local spUpdated = sp.updatedAt or 0
    local spStatsLen = #(sp.statistics or EMPTY_TBL)
    local spBossLen = #(sp.bosses or EMPTY_TBL)
    local ahRef = ForeverTaleDB and ForeverTaleDB.accountHeritage or nil
    local playedBucket = math.floor(totalPlayedSec / 600)
    local summary = (db and db.summary) or EMPTY_TBL

    local byMode = insightsCache[effKey]
    local slot = byMode and byMode[mode] or nil
    if slot and slot.db == db and slot.isLive == isLive and slot.lang == lang
        and slot.sp == sp and slot.spUpdated == spUpdated and slot.spStatsLen == spStatsLen and slot.spBossLen == spBossLen
        and slot.bfkCount == bfkCount and slot.playerLv == playerLv and slot.ahRef == ahRef and slot.today == today
        and slot.dataVer == dataVer and slot.epHeritage == epHeritage and slot.epMeta == epMeta
        and slot.trackedDeaths == summary.totalDeaths and slot.trackedQuests == summary.totalQuests
        and (slot.camps == 0 or slot.playedBucket == playedBucket) then
        if slot.localKills then slot.result.mobsKilled = summary.totalKills or 0 end
        return slot.result
    end

    local sm = ReadStatMap(sp)
    local function N(id) return ParseNumericStat(CleanStat(sm[id]), id) or 0 end
    local function M(id) return Profile.ParseMoneyCopper(sm[id]) end
    local function D(id) return Profile.GetStatDelta(sp, id, mode, playerLv) end

    local metrics = Profile.GetSourceReport(charKey).metrics
    local mobsKilled = metrics.kills.value
    local topMobType = Profile.ParseParenLabel(sm[1336])
    local topMobCount = N(1336)
    local topMobPct = (metrics.kills.official and mobsKilled > 0 and topMobCount > 0)
        and math.min(100, math.floor((topMobCount / mobsKilled) * 100 + 0.5)) or 0
    local critters = N(108)
    local xpKills = N(1198)
    local topContinent = Profile.ParseParenLabel(sm[1489])
    local topContinentCount = N(1489)

    local camps = N(64222)
    local hearth = N(353)
    local flights = N(349)
    local summons = N(2277)

    local bandages = N(344)
    local favBandage = Profile.ParseParenLabel(sm[1125])
    local favBandageCount = N(1125)
    local food = N(347)
    local drinks = N(346)
    local healPots = N(345)
    local elixirs = N(923)

    local deathsTotal = metrics.deaths.value
    local drownDeaths = N(112)
    local fallDeaths = N(114)
    local fatigueDeaths = N(113)
    local fireDeaths = N(115)
    local hoggerDeaths = N(594)
    local dungDeaths = N(321)
    local dungEnters = N(932)

    local officialQuests = metrics.quests.official or 0
    local abandonedQuests = N(94)
    local disenchantCount = N(181)
    local disenchantMats = N(183)
    local fishCaught = N(1518)

    local emoteHugs = N(1042)
    local emoteLaughs = N(1066)
    local emoteCheers = N(1045)
    local emoteWaves = N(1065)
    local emoteTotal = emoteHugs + emoteLaughs + emoteCheers + emoteWaves + N(1047) + N(1067)

    -- Official Lifetime Wealth Breakdown
    local goldTotal = M(328)
    local goldAvgDay = M(753)
    local goldQuest = M(326)
    local goldLoot = M(333)
    local goldVendor = M(921)
    local goldAH = M(919)
    local goldMaxHeld = M(334)
    local goldTravel = M(1146)
    local goldMail = M(1148)
    local ahSold = N(329)
    local ahBought = N(330)
    local sumParts = math.max(1, goldQuest + goldLoot + goldVendor + goldAH)

    local wealthRows = {
        { label = L["任务奖励所得"], copper = goldQuest, pct = math.floor((goldQuest / sumParts) * 100 + 0.5), accent = "gold" },
        { label = L["野外拾取金币"], copper = goldLoot, pct = math.floor((goldLoot / sumParts) * 100 + 0.5), accent = "teal" },
        { label = L["向商人出售物品"], copper = goldVendor, pct = math.floor((goldVendor / sumParts) * 100 + 0.5), accent = "blue" },
        { label = L["拍卖行成交所得"], copper = goldAH, pct = math.floor((goldAH / sumParts) * 100 + 0.5), accent = "green" },
    }
    table.sort(wealthRows, function(a, b) return a.copper > b.copper end)

    -- Boss Wall stats (dual-source: Blizzard official [消灭首领] + ForeverTale bossFirstKills fallback for translation/counting quirks like 巴吉尔·特雷德 / 巴基尔·斯瑞德)
    local BOSS_NAME_ALIASES = {
        ["巴基尔·斯瑞德"] = { "巴吉尔·特雷德", "巴基尔·斯瑞德", "Bazil Thredd" },
        ["巴吉尔·特雷德"] = { "巴吉尔·特雷德", "巴基尔·斯瑞德", "Bazil Thredd" },
        ["机械师瑟玛普拉格"] = { "麦克尼尔·瑟玛普拉格", "机械师瑟玛普拉格", "Thermaplugg" },
        ["莫格莱尼"] = { "雷诺·莫格莱尼", "大检察官怀特迈恩", "莫格莱尼", "Whitemane", "Mograine" },
    }
    local localBossKills = (db and db.summary and db.summary.bossFirstKills) or {}
    local function LookupLocalBossKills(bossName)
        if not bossName or bossName == "" then return 0 end
        local best = localBossKills[bossName] or 0
        local aliases = BOSS_NAME_ALIASES[bossName]
        if aliases then
            for _, a in ipairs(aliases) do
                best = math.max(best, localBossKills[a] or 0)
            end
        end
        if best == 0 then
            local lbn = bossName:lower()
            for kn, kv in pairs(localBossKills) do
                local lkn = tostring(kn):lower()
                if lkn:find(lbn, 1, true) or lbn:find(lkn, 1, true) then
                    best = math.max(best, kv or 0)
                end
            end
        end
        return best
    end

    -- Collect completed dungeon criteria from Blizzard's official Delver achievements (62031/62032/62033)
    -- Supports both Schema v8 ForeverTaleDB.accountHeritage (zero-allocation direct scan of LP doneNames!) and legacy db.legacySnapshot.
    local legacyDoneDungeons = {}
    local function recordDoneName(dn)
        if type(dn) == "string" and dn ~= "" then
            legacyDoneDungeons[dn] = true
            legacyDoneDungeons[dn:lower()] = true
        end
    end
    local function recordPipeDone(pipeStr)
        if type(pipeStr) ~= "string" or pipeStr == "" then return end
        local start = 1
        local len = #pipeStr
        while start <= len do
            local pos = pipeStr:find("|", start, true)
            if not pos then
                recordDoneName(pipeStr:sub(start))
                break
            end
            recordDoneName(pipeStr:sub(start, pos - 1))
            start = pos + 1
        end
    end
    if type(ahRef) == "table" then
        for _, ae in pairs(ahRef) do
            if type(ae) == "table" and not rawget(ae, "ze") and not rawget(ae, "em")
                and not rawget(ae, "isZoneExplore") and not rawget(ae, "isExploreMeta") then
                local isDone = (rawget(ae, "done") == true) or (rawget(ae, "completed") == true)
                if isDone then
                    recordPipeDone(rawget(ae, "cr") or rawget(ae, "criteria"))
                else
                    recordPipeDone(rawget(ae, "dn") or rawget(ae, "doneNames"))
                end
            end
        end
    end
    for _, ach in pairs((db and db.legacySnapshot) or EMPTY_TBL) do
        if type(ach) == "table" and type(ach.doneNames) == "table" then
            for _, dn in ipairs(ach.doneNames) do recordDoneName(dn) end
        end
    end
    local function IsClearedInDelverLegacy(dungeonName, legacyKey, aliases)
        local keys = {}
        if dungeonName and dungeonName ~= "" then keys[#keys + 1] = dungeonName end
        if legacyKey and legacyKey ~= "" then keys[#keys + 1] = legacyKey end
        for _, a in ipairs(aliases or {}) do keys[#keys + 1] = a end
        for _, k in ipairs(keys) do
            if legacyDoneDungeons[k] or legacyDoneDungeons[k:lower()] then
                return true
            end
            -- Also match combined criteria like "怒焰裂谷或领主大厅"
            local kl = k:lower()
            for dn in pairs(legacyDoneDungeons) do
                if type(dn) == "string" and (#k >= 3) and dn:lower():find(kl, 1, true) then
                    return true
                end
            end
        end
        return false
    end

    local rawBosses = {}
    local seenDungeons = {}
    for _, b in ipairs(sp.bosses or {}) do
        rawBosses[#rawBosses + 1] = b
        if b.dungeon and b.dungeon ~= "" then
            seenDungeons[b.dungeon] = true
        end
    end
    for _, sb in ipairs(SUPPLEMENTAL_FOREVER_BOSSES) do
        if not seenDungeons[sb.dungeon] then
            rawBosses[#rawBosses + 1] = sb
        end
    end

    local bosses = {}
    local bossCleared, bossTotal = 0, #rawBosses
    local classicCleared, classicTotal = 0, 0
    local foreverCleared, foreverTotal = 0, 0
    local fitBossCount, fitTodoCount = 0, 0
    local fitUniqueSeen, fitTodoNames, fitDoneNames = {}, {}, {}

    for _, b in ipairs(rawBosses) do
        local bn = b.boss or b.bossName or ""
        local locKills = LookupLocalBossKills(bn)
        if locKills == 0 and b.aliases then
            for _, a in ipairs(b.aliases) do
                locKills = math.max(locKills, LookupLocalBossKills(a))
            end
        end
        local offKills = b.kills or 0
        local legacyClear = false
        if offKills == 0 and locKills == 0 and b.legacyKey then
            legacyClear = IsClearedInDelverLegacy(b.dungeon, b.legacyKey, b.aliases)
        end
        local mergedKills = math.max(offKills, locKills, legacyClear and 1 or 0)
        local dg = (AC.Guide and AC.Guide.FindDungeonGuide)
            and (AC.Guide.FindDungeonGuide(b.dungeon) or AC.Guide.FindDungeonGuide(bn)) or nil
        local minLv = (dg and dg.minLv) or 60
        local maxLv = (dg and dg.maxLv) or minLv
        local isRaid = (dg and dg.isRaid == true) or false
        local lvRangeText = isRaid and L["Lv.60 团本"] or string.format("Lv.%d–%d", minLv, maxLv)
        local fitKey = (AC.Guide and AC.Guide.EvaluateDungeonFit)
            and AC.Guide.EvaluateDungeonFit(minLv, maxLv, isRaid, playerLv) or "high"
        local tierKey = (AC.Guide and AC.Guide.GetDungeonTier)
            and AC.Guide.GetDungeonTier(minLv, maxLv, isRaid) or "t4"

        local entry = {
            id = b.id,
            boss = bn,
            bossName = bn,
            dungeon = b.dungeon,
            kills = mergedKills,
            isForever = b.isForever == true,
            isRaid = isRaid,
            minLv = minLv,
            maxLv = maxLv,
            lvRangeText = lvRangeText,
            fitKey = fitKey,
            tierKey = tierKey,
            zone = (dg and dg.zone) or "",
            tip = (dg and dg.tip) or "",
            mapId = (dg and dg.mapId) or nil,
            x = (dg and dg.x) or nil,
            y = (dg and dg.y) or nil,
            clearedByLegacy = legacyClear,
            order = BOSS_ORDER_IDX[b.id] or b.order or 999,
        }
        table.insert(bosses, entry)
        local done = mergedKills > 0
        if done then bossCleared = bossCleared + 1 end
        if entry.isForever then
            foreverTotal = foreverTotal + 1
            if done then foreverCleared = foreverCleared + 1 end
        else
            classicTotal = classicTotal + 1
            if done then classicCleared = classicCleared + 1 end
        end
        if fitKey == "fit" then
            fitBossCount = fitBossCount + 1
            if not done then fitTodoCount = fitTodoCount + 1 end
            local dName = entry.dungeon or bn
            if dName ~= "" and not fitUniqueSeen[dName] then
                fitUniqueSeen[dName] = true
                if not done then
                    table.insert(fitTodoNames, dName)
                else
                    table.insert(fitDoneNames, dName)
                end
            end
        end
    end
    local fitSampleNames = {}
    for _, nm in ipairs(fitTodoNames) do
        if #fitSampleNames < 3 then table.insert(fitSampleNames, nm) end
    end
    for _, nm in ipairs(fitDoneNames) do
        if #fitSampleNames < 3 then table.insert(fitSampleNames, nm) end
    end
    table.sort(bosses, function(a, b)
        if (a.minLv or 99) ~= (b.minLv or 99) then return (a.minLv or 99) < (b.minLv or 99) end
        if (a.maxLv or 99) ~= (b.maxLv or 99) then return (a.maxLv or 99) < (b.maxLv or 99) end
        if (a.order or 999) ~= (b.order or 999) then return (a.order or 999) < (b.order or 999) end
        return (a.id or 0) < (b.id or 0)
    end)

    -- Build Life Details Wall (grounded, concise, zero truncation in WoW font)
    local lifeWall = {}
    local campFreqStr = (camps > 0) and string.format(L["约 %s 一次"], AC.FormatPlayTime(math.max(360, totalPlayedSec) / camps)) or L["随时可搭帐篷"]
    table.insert(lifeWall, {
        title = camps >= 20 and L["野外露营老驴友"] or L["野外露营记录"],
        desc = string.format(L["露营 %d 次 · %s"], camps, campFreqStr),
        valueText = string.format(L["%d 次"], camps),
        delta = D(64222),
        tagText = D(64222) > 0 and nil or (hearth > 0 and string.format(L["炉石 %d"], hearth) or L["野外生存"]),
        accent = "teal",
        highlight = camps > 0,
    })

    local favBandageStr = (favBandage ~= "" and favBandageCount > 0)
        and string.format(L["%s %d"], favBandage, favBandageCount)
        or string.format(L["绷带 %d"], bandages)
    table.insert(lifeWall, {
        title = bandages >= 50 and L["战地急救大户"] or L["战地补给消耗"],
        desc = string.format(L["%s · 食物 %d · 药 %d"], favBandageStr, food, healPots + elixirs),
        valueText = string.format(L["%d 卷"], bandages),
        delta = D(344),
        tagText = D(344) > 0 and nil or string.format(L["吃喝 %d"], food + drinks),
        accent = "gold",
    })

    local quirkVal, quirkTag
    if hoggerDeaths > 0 then
        quirkVal = string.format(L["霍格 %d 次"], hoggerDeaths)
        quirkTag = L["闪金镇传奇"]
    elseif drownDeaths > 0 then
        quirkVal = string.format(L["溺水 %d 次"], drownDeaths)
        quirkTag = L["潜水注意换气"]
    elseif fallDeaths > 0 then
        quirkVal = string.format(L["坠落 %d 次"], fallDeaths)
        quirkTag = L["恐高预警"]
    elseif fireDeaths > 0 then
        quirkVal = string.format(L["灼烧 %d 次"], fireDeaths)
        quirkTag = L["别站火里"]
    else
        quirkVal = string.format(L["阵亡 %d 次"], deathsTotal)
        quirkTag = L["死法很体面"]
    end
    table.insert(lifeWall, {
        title = L["奇葩死法记录"],
        desc = string.format(L["阵亡 %d · 溺水 %d · 坠落 %d"], deathsTotal, drownDeaths, fallDeaths),
        valueText = quirkVal,
        delta = 0,
        tagText = quirkTag,
        accent = "red",
    })

    -- Completion flags can include hidden quest IDs. Only combine two
    -- comparable native counters when showing a completion percentage.
    local qDenom = officialQuests + abandonedQuests
    local qKeepPct = metrics.quests.official and ParseCount(CleanStat(sm[94])) and qDenom > 0
        and math.floor((officialQuests / qDenom) * 100 + 0.5)
    table.insert(lifeWall, {
        title = L["任务洁癖与割舍"],
        desc = qKeepPct and string.format(L["完成 %d 个 · 放弃 %d 个"], officialQuests, abandonedQuests)
            or string.format(L["完成任务 %d 个"], metrics.quests.value),
        valueText = qKeepPct and string.format("%d / %d", officialQuests, abandonedQuests) or tostring(metrics.quests.value),
        delta = D(98),
        tagText = D(98) == 0 and qKeepPct and string.format(L["完成率 %d%%"], qKeepPct) or nil,
        accent = "gold",
    })

    table.insert(lifeWall, {
        title = disenchantCount > 0 and L["小动物 & 附魔拆解"] or L["小动物与采集足迹"],
        desc = disenchantCount > 0
            and string.format(L["小动物 %d · 分解 %d 件得 %d 材"], critters, disenchantCount, disenchantMats)
            or string.format(L["小动物 %d 只 · 钓鱼 %d 条"], critters, fishCaught),
        valueText = string.format(L["%d 只"], critters),
        delta = D(108),
        tagText = disenchantCount > 0 and string.format(L["分解 %d 件"], disenchantCount) or (fishCaught > 0 and string.format(L["钓鱼 %d"], fishCaught) or L["野外趣闻"]),
        accent = "gold",
    })

    table.insert(lifeWall, {
        title = L["主战场大陆"],
        desc = (topContinent ~= "" and topContinentCount > 0)
            and string.format(L["%s斩 %d · 经验杀 %d"], topContinent, topContinentCount, xpKills)
            or string.format(L["经验杀 %d · 怪物 %d 种"], xpKills, N(1337)),
        valueText = topContinent ~= "" and topContinent or L["艾泽拉斯"],
        delta = 0,
        tagText = L["主力练级区"],
        accent = "teal",
    })

    if emoteTotal > 0 then
        table.insert(lifeWall, {
            title = L["艾泽拉斯社交达人"],
            desc = string.format(L["大笑 %d · 欢呼 %d · 挥手 %d · 拥抱 %d"], emoteLaughs, emoteCheers, emoteWaves, emoteHugs),
            valueText = string.format(L["%d 次"], emoteTotal),
            delta = 0,
            tagText = L["热心肠"],
            accent = "teal",
        })
    end

    -- Distinct categories for "全部统计" filter
    local catSeen, categories = {}, {}
    for _, st in ipairs(sp.statistics or {}) do
        local cn = st.category or L["生涯统计"]
        if not catSeen[cn] then
            catSeen[cn] = true
            table.insert(categories, cn)
        end
    end

    -- One-line summary for Overview & Postcard (concise so it never clips)
    local parts = {}
    if favBandage ~= "" and favBandageCount > 0 then
        table.insert(parts, string.format(L["%s %d"], favBandage, favBandageCount))
    elseif bandages > 0 then
        table.insert(parts, string.format(L["绷带 %d"], bandages))
    end
    if drownDeaths > 0 then
        table.insert(parts, string.format(L["溺水 %d 次"], drownDeaths))
    elseif fallDeaths > 0 then
        table.insert(parts, string.format(L["坠落 %d 次"], fallDeaths))
    elseif critters > 0 then
        table.insert(parts, string.format(L["小动物 %d 只"], critters))
    end
    if disenchantCount > 0 then
        table.insert(parts, string.format(L["分解 %d 件"], disenchantCount))
    elseif abandonedQuests > 0 then
        table.insert(parts, string.format(L["放弃任务 %d"], abandonedQuests))
    end
    local easterEggLine = #parts > 0
        and (L["★ 生活彩蛋："] .. table.concat(parts, " · "))
        or L["★ 正在书写属于自己的无限服旅途物语"]

    local res = {
        isLive = isLive,
        deltaMode = mode,
        mobsKilled = mobsKilled,
        mobsDelta = D(107),
        topMobType = topMobType,
        topMobPct = topMobPct,
        critters = critters,
        camps = camps,
        campsDelta = D(64222),
        hearth = hearth,
        flights = flights,
        summons = summons,
        bandages = bandages,
        bandagesDelta = D(344),
        food = food,
        drinks = drinks,
        healPots = healPots,
        deathsTotal = deathsTotal,
        drownDeaths = drownDeaths,
        fallDeaths = fallDeaths,
        hoggerDeaths = hoggerDeaths,
        dungEnters = dungEnters,
        dungDeaths = dungDeaths,
        officialQuests = officialQuests,
        abandonedQuests = abandonedQuests,
        disenchantCount = disenchantCount,
        disenchantMats = disenchantMats,
        fishCaught = fishCaught,
        goldTotal = goldTotal,
        goldAvgDay = goldAvgDay,
        goldMaxHeld = goldMaxHeld,
        goldTravel = goldTravel,
        goldMail = goldMail,
        ahSold = ahSold,
        ahBought = ahBought,
        wealthRows = wealthRows,
        lifeWall = lifeWall,
        bosses = bosses,
        bossCleared = bossCleared,
        bossTotal = bossTotal,
        classicCleared = classicCleared,
        classicTotal = classicTotal,
        foreverCleared = foreverCleared,
        foreverTotal = foreverTotal,
        playerLevel = playerLv,
        fitBossCount = fitBossCount,
        fitTodoCount = fitTodoCount,
        fitSampleNames = fitSampleNames,
        categories = categories,
        statistics = sp.statistics or {},
        statSnapshots = sp.statSnapshots or {},
        easterEggLine = easterEggLine,
    }
    byMode = byMode or {}
    insightsCache[effKey] = byMode
    byMode[mode] = {
        db = db,
        isLive = isLive,
        lang = lang,
        sp = sp,
        spUpdated = spUpdated,
        spStatsLen = spStatsLen,
        spBossLen = spBossLen,
        bfkCount = bfkCount,
        today = today,
        localKills = metrics.kills.source == "tracked",
        trackedDeaths = summary.totalDeaths,
        trackedQuests = summary.totalQuests,
        playerLv = playerLv,
        ahRef = ahRef,
        dataVer = dataVer,
        epHeritage = epHeritage,
        epMeta = epMeta,
        camps = camps,
        playedBucket = playedBucket,
        result = res,
    }
    return res
end

function Profile.GetAccountCareerTotals()
    local chars = ForeverTaleDB and ForeverTaleDB.characters or nil
    local charCount = CountTableKeys(chars)
    local lang = GetLangKey()
    local epProfile = AC.GetEpoch and AC.GetEpoch("profile") or 0
    local epMeta = AC.GetEpoch and AC.GetEpoch("meta") or 0
    if accountTotalsCache and accountTotalsCache.chars == chars and accountTotalsCache.charCount == charCount
        and accountTotalsCache.lang == lang and accountTotalsCache.epProfile == epProfile and accountTotalsCache.epMeta == epMeta then
        return accountTotalsCache.result
    end

    local totalMobs, totalCamps, totalGold, totalDeaths, totalBosses = 0, 0, 0, 0, 0
    local topSlayer, topCamper, topEarner = nil, nil, nil
    if chars then
        for guid, cdb in pairs(chars) do
            local name = (cdb.meta and cdb.meta.name) or L["未知角色"]
            local ins = Profile.GetCareerInsights(guid, "daily")
            totalMobs = totalMobs + (ins.mobsKilled or 0)
            totalCamps = totalCamps + (ins.camps or 0)
            totalGold = totalGold + (ins.goldTotal or 0)
            totalDeaths = totalDeaths + (ins.deathsTotal or 0)
            totalBosses = totalBosses + (ins.bossCleared or 0)
            if (ins.mobsKilled or 0) > 0 and (not topSlayer or ins.mobsKilled > topSlayer.val) then
                topSlayer = { name = name, val = ins.mobsKilled }
            end
            if (ins.camps or 0) > 0 and (not topCamper or ins.camps > topCamper.val) then
                topCamper = { name = name, val = ins.camps }
            end
            if (ins.goldTotal or 0) > 0 and (not topEarner or ins.goldTotal > topEarner.val) then
                topEarner = { name = name, val = ins.goldTotal }
            end
        end
    end
    local out = {
        totalMobs = totalMobs,
        totalCamps = totalCamps,
        totalGold = totalGold,
        totalDeaths = totalDeaths,
        totalBosses = totalBosses,
        topSlayer = topSlayer,
        topCamper = topCamper,
        topEarner = topEarner,
    }
    accountTotalsCache = {
        chars = chars,
        charCount = charCount,
        lang = lang,
        epProfile = epProfile,
        epMeta = epMeta,
        result = out,
    }
    return out
end

function Profile.GetSummary(charKey)
    local db, isLive = AC.Analytics.GetCharacterDB(charKey)
    if isLive and db and not AC.RunLoginPipeline and not IsInCombatSafe()
        and (not db.serverProfile or (db.serverProfile.updatedAt or 0) == 0) then
        Profile.ScanAll()
    end
    local effKey = charKey or AC.charKey or "__live__"
    local lang = GetLangKey()
    local sp = (db and db.serverProfile) or EMPTY_TBL
    local epProfile = AC.GetEpoch and AC.GetEpoch("profile") or 0
    local epPvp = AC.GetEpoch and AC.GetEpoch("pvp") or 0
    local epMeta = AC.GetEpoch and AC.GetEpoch("meta") or 0
    local slot = summaryCache[effKey]
    if slot and slot.db == db and slot.isLive == isLive and slot.lang == lang and slot.sp == sp
        and slot.spUpdated == (sp.updatedAt or 0) and slot.repLen == #(sp.reputations or EMPTY_TBL)
        and slot.epProfile == epProfile and slot.epPvp == epPvp and slot.epMeta == epMeta then
        return slot.result
    end

    local reps = sp.reputations or {}
    local exaltedCount, reveredCount = 0, 0
    for _, r in ipairs(reps) do
        if (r.standing or 0) >= 8 then
            exaltedCount = exaltedCount + 1
        elseif (r.standing or 0) >= 7 then
            reveredCount = reveredCount + 1
        end
    end

    local cols = sp.collections or {}
    local mounts = cols.mounts or { available = false, collected = 0, total = 0, items = {} }
    local pets   = cols.pets   or { available = false, collected = 0, total = 0, items = {} }
    local toys   = cols.toys   or { available = false, collected = 0, total = 0, items = {} }

    local out = {
        isLive = isLive,
        updatedAt = sp.updatedAt or 0,
        completedQuestsTotal = sp.completedQuestsTotal or 0,
        reputations = reps,
        exaltedCount = exaltedCount,
        reveredCount = reveredCount,
        professions = sp.professions or {},
        pvp = sp.pvp or { lifetimeHK = 0, rankNumber = 0, rankName = L["无军衔"], rankProgress = 0 },
        collections = { mounts = mounts, pets = pets, toys = toys },
        statistics = sp.statistics or {},
    }
    summaryCache[effKey] = {
        db = db,
        isLive = isLive,
        lang = lang,
        sp = sp,
        spUpdated = sp.updatedAt or 0,
        repLen = #reps,
        epProfile = epProfile,
        epPvp = epPvp,
        epMeta = epMeta,
        result = out,
    }
    return out
end

-- Event Wiring (Strictly Passive, Zero Combat Overhead)
-- Note: Initial login scan is orchestrated in strict deterministic order (Heritage -> Profile -> Stamps)
-- by AC.RunLoginPipeline() via combat-safe frame-budget coroutine slicing!

AC.RegisterEvent("UPDATE_FACTION", function()
    Profile.ScanReputations()
    if AC.Goals and AC.Goals.CheckCompletion then AC.Goals.CheckCompletion() end
end)

AC.RegisterEvent("SKILL_LINES_CHANGED", function()
    Profile.ScanProfessions()
    if AC.Goals and AC.Goals.CheckCompletion then AC.Goals.CheckCompletion() end
end)

AC.RegisterEvent("TRADE_SKILL_SHOW", function()
    if C_Timer and C_Timer.After then
        C_Timer.After(0.4, Profile.CaptureOpenTradeSkillRecipes)
    else
        Profile.CaptureOpenTradeSkillRecipes()
    end
end)

AC.RegisterEvent("PLAYER_PVP_KILLS_CHANGED", function()
    Profile.ScanPvP()
end)

-- Deferred Native Stat Sync: NEVER rescan all completed quests + 197 Blizzard stats on every quest turn-in!
-- Instead mark profile dirty and defer full native stat sync to zone/level/boss/UI-open/logout or throttled >= 60s window.
AC.RegisterEvent("QUEST_TURNED_IN", function()
    Profile.MarkStatsDirty()
    if AC.Goals and AC.Goals.CheckCompletion then AC.Goals.CheckCompletion() end
end)

AC.RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
    Profile.SyncNativeStatsIfDirty(false)
end)

AC.RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if forceAfterCombat then
        Profile.SyncNativeStatsIfDirty(true)
    elseif nativeStatSyncDirty then
        ScheduleStatSync()
    end
end)

AC.RegisterEvent("PLAYER_LOGOUT", function()
    if (nativeStatSyncDirty or syncRunning or activeScan) and not IsInCombatSafe() then
        Profile.SyncNativeStatsIfDirty("sync")
    end
end)

AC.RegisterEvent("PLAYER_LEVEL_UP", function()
    Profile.MarkStatsDirty()
    if C_Timer and C_Timer.After then
        C_Timer.After(1.5, function()
            Profile.SyncNativeStatsIfDirty(true)
        end)
    else
        Profile.SyncNativeStatsIfDirty(true)
    end
end)

AC.RegisterEvent("BOSS_KILL", function()
    Profile.MarkStatsDirty()
    if C_Timer and C_Timer.After then
        C_Timer.After(2.0, function()
            Profile.SyncNativeStatsIfDirty(true)
        end)
    else
        Profile.SyncNativeStatsIfDirty(true)
    end
end)

AC.RegisterEvent("ACHIEVEMENT_EARNED", function()
    if C_Timer and C_Timer.After then
        C_Timer.After(1.2, function()
            if AC.Goals and AC.Goals.CheckCompletion then AC.Goals.CheckCompletion() end
        end)
    end
end)

