-- ForeverTale (无限物语): Battle.net Server-Side Career Profile Scanner (v0.10.0)
-- Passively reads 6 server-persisted data treasures (zero loss across PCs, zero CLEU, zero OnUpdate):
--   1. Lifetime completed quests (C_QuestLog.GetAllCompletedQuestIDs)
--   2. Mounts / Battle Pets / Toys collections (C_MountJournal / C_PetJournal / C_ToyBox)
--   3. Full Azeroth reputations (C_Reputation / GetFactionInfo dual compatibility)
--   4. Professions & learned recipe counts (GetProfessions / GetSkillLineInfo / C_TradeSkillUI)
--   5. PvP lifetime honorable kills & rank (GetPVPLifetimeStats / UnitPVPRank / GetPVPRankInfo)
--   6. Native Blizzard career statistics (GetStatisticsCategoryList / GetStatistic if available)

local _, AC = ...
local L = AC.L

local Profile = {}
AC.Profile = Profile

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
    return sp
end

-- 1. Lifetime Completed Quests
function Profile.ScanCompletedQuests()
    local sp = EnsureProfileDB()
    if not sp then return 0 end
    local count = 0
    if C_QuestLog and type(C_QuestLog.GetAllCompletedQuestIDs) == "function" then
        local ok, list = pcall(C_QuestLog.GetAllCompletedQuestIDs)
        if ok and type(list) == "table" then
            count = #list
        end
    elseif type(GetQuestsCompleted) == "function" then
        local ok, tbl = pcall(GetQuestsCompleted)
        if ok and type(tbl) == "table" then
            for _ in pairs(tbl) do count = count + 1 end
        end
    end
    if count > (sp.completedQuestsTotal or 0) then
        sp.completedQuestsTotal = count
    end
    return sp.completedQuestsTotal or 0
end

-- 2. Collections: Mounts, Battle Pets, Toys
function Profile.ScanCollections()
    local sp = EnsureProfileDB()
    if not sp then return end

    -- Mounts
    local mRec = { available = false, collected = 0, total = 0, items = {} }
    if C_MountJournal and type(C_MountJournal.GetMountIDs) == "function" and type(C_MountJournal.GetMountInfoByID) == "function" then
        local ok, ids = pcall(C_MountJournal.GetMountIDs)
        if ok and type(ids) == "table" and #ids > 0 then
            mRec.available = true
            mRec.total = #ids
            for _, mid in ipairs(ids) do
                local okI, name, spellId, icon, _, _, _, _, _, _, hideOnChar, isCollected = pcall(C_MountJournal.GetMountInfoByID, mid)
                if okI and AC.IsSafeValue(isCollected) and isCollected == true then
                    mRec.collected = mRec.collected + 1
                    if #mRec.items < 60 and AC.IsSafeValue(name) and type(name) == "string" and name ~= "" then
                        table.insert(mRec.items, {
                            id = mid,
                            name = name,
                            icon = AC.IsSafeValue(icon) and icon or "Interface\\Icons\\Ability_Mount_RidingHorse",
                            spellId = AC.SafeNumber(spellId, 0),
                        })
                    end
                elseif okI and AC.IsSafeValue(hideOnChar) and hideOnChar == true then
                    mRec.total = math.max(0, mRec.total - 1)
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
    sp.collections.mounts = mRec

    -- Pets
    local pRec = { available = false, collected = 0, total = 0, items = {} }
    if C_PetJournal and type(C_PetJournal.GetNumPets) == "function" then
        local ok, totalPets, ownedPets = pcall(C_PetJournal.GetNumPets)
        if ok and AC.SafeNumber(totalPets, 0) > 0 then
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
    sp.collections.pets = pRec

    -- Toys
    local tRec = { available = false, collected = 0, total = 0, items = {} }
    if C_ToyBox and type(C_ToyBox.GetNumToys) == "function" then
        local okT, numToys = pcall(C_ToyBox.GetNumToys)
        local okL, learned = pcall(C_ToyBox.GetNumLearnedDisplayedToys or C_ToyBox.GetNumTotalDisplayedToys)
        local totalT = AC.SafeNumber(okT and numToys or 0, 0)
        if totalT > 0 then
            tRec.available = true
            tRec.total = totalT
            if type(C_ToyBox.GetToyFromIndex) == "function" and type(PlayerHasToy) == "function" then
                local col = 0
                for i = 1, math.min(totalT, 500) do
                    local okIdx, itemId = pcall(C_ToyBox.GetToyFromIndex, i)
                    if okIdx and AC.SafeNumber(itemId, 0) > 0 then
                        local okHas, has = pcall(PlayerHasToy, itemId)
                        if okHas and has == true then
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
                    end
                end
                tRec.collected = col
            elseif okL then
                tRec.collected = AC.SafeNumber(learned, 0)
            end
        end
    end
    sp.collections.toys = tRec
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
    local rankName = sp.pvp.rankName or L["无军衔"]
    local rankPct = sp.pvp.rankProgress or 0
    if type(UnitPVPRank) == "function" and type(GetPVPRankInfo) == "function" then
        local okR, r = pcall(UnitPVPRank, "player")
        if okR and AC.SafeNumber(r, 0) > 0 then
            local okI, rName, rNum = pcall(GetPVPRankInfo, r)
            if okI and AC.IsSafeValue(rName) and type(rName) == "string" and rName ~= "" then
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

    sp.pvp = {
        lifetimeHK = hk,
        rankNumber = rankNum,
        rankName = rankName,
        rankProgress = rankPct,
    }
end

-- 6. Native Blizzard Statistics (Dynamically discovered if open in 1.60.1)
function Profile.ScanNativeStatistics()
    local sp = EnsureProfileDB()
    if not sp then return end
    if type(GetStatisticsCategoryList) ~= "function" or type(GetCategoryNumAchievements) ~= "function"
        or type(GetAchievementInfo) ~= "function" or type(GetStatistic) ~= "function" then
        return
    end
    local okCats, cats = pcall(GetStatisticsCategoryList)
    if not okCats or type(cats) ~= "table" or #cats == 0 then
        return
    end

    local stats = {}
    for _, catId in ipairs(cats) do
        local okCN, catName = pcall(GetCategoryInfo, catId)
        local cLabel = (okCN and AC.IsSafeValue(catName) and type(catName) == "string") and catName or L["生涯统计"]
        local okNum, num = pcall(GetCategoryNumAchievements, catId)
        local n = okNum and AC.SafeNumber(num, 0) or 0
        for i = 1, math.min(n, 40) do
            local okA, aid, name = pcall(GetAchievementInfo, catId, i)
            if okA and aid and AC.IsSafeValue(name) and type(name) == "string" and name ~= "" then
                local okV, val = pcall(GetStatistic, aid)
                local vStr = okV and AC.SafeString(val, "") or ""
                if vStr ~= "" and vStr ~= "--" and vStr ~= "0" then
                    table.insert(stats, {
                        id = aid,
                        category = cLabel,
                        name = name,
                        value = vStr,
                    })
                    if #stats >= 60 then break end
                end
            end
        end
        if #stats >= 60 then break end
    end
    if #stats > 0 then
        sp.statistics = stats
    end
end

function Profile.ScanAll()
    local sp = EnsureProfileDB()
    if not sp then return nil end
    Profile.ScanCompletedQuests()
    Profile.ScanCollections()
    Profile.ScanReputations()
    Profile.ScanProfessions()
    Profile.ScanPvP()
    Profile.ScanNativeStatistics()
    sp.updatedAt = AC.Now()
    return sp
end

function Profile.GetSummary(charKey)
    local db, isLive = AC.Analytics.GetCharacterDB(charKey)
    if isLive and db and (not db.serverProfile or (db.serverProfile.updatedAt or 0) == 0) then
        Profile.ScanAll()
    end
    local sp = (db and db.serverProfile) or {}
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

    return {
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
end

-- Event Wiring (Strictly Passive, Zero Combat Overhead)
AC.RegisterEvent("PLAYER_LOGIN", function()
    if C_Timer and C_Timer.After then
        C_Timer.After(5, function()
            Profile.ScanAll()
            if AC.RefreshUI and AC.uiFrame and AC.uiFrame:IsShown() then
                AC.RefreshUI()
            end
        end)
    else
        Profile.ScanAll()
    end
end)

AC.RegisterEvent("UPDATE_FACTION", function()
    Profile.ScanReputations()
end)

AC.RegisterEvent("SKILL_LINES_CHANGED", function()
    Profile.ScanProfessions()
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

AC.RegisterEvent("QUEST_TURNED_IN", function()
    if C_Timer and C_Timer.After then
        C_Timer.After(1.0, Profile.ScanCompletedQuests)
    end
end)
