-- ForeverTale: Battle.net Server-Side Career Profile Scanner (v0.10.0)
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
    sp.statMap = sp.statMap or {}
    sp.bosses = sp.bosses or {}
    sp.statSnapshots = sp.statSnapshots or {}
    sp.statCatalog = nil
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
            local myFactionStr = AC.SafeString(AC.SafeCall(UnitFactionGroup, "player"), "")
            local myFactionNum = (myFactionStr == "Horde") and 0 or ((myFactionStr == "Alliance") and 1 or nil)
            for _, mid in ipairs(ids) do
                local okI, name, spellId, icon, _, _, _, _, isFactionSpecific, factionNum, hideOnChar, isCollected = pcall(C_MountJournal.GetMountInfoByID, mid)
                local wrongFaction = (okI and AC.IsSafeValue(isFactionSpecific) and isFactionSpecific == true
                    and myFactionNum ~= nil and AC.IsSafeValue(factionNum) and factionNum ~= myFactionNum)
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
                elseif okI and ((AC.IsSafeValue(hideOnChar) and hideOnChar == true) or wrongFaction) then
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

    sp.pvp = {
        lifetimeHK = hk,
        rankNumber = rankNum,
        rankName = rankName,
        rankProgress = rankPct,
    }
end

-- 6. Native Blizzard Statistics, Snapshots, Official Recipes & 30-Boss Wall (v1.1.0)
local FOREVER_BOSS_IDS = {
    [63571] = true, [63572] = true, [63589] = true, [63573] = true,
    [63574] = true, [63575] = true, [63580] = true, [63581] = true,
}

local BOSS_ORDER = {
    15027, 15028, 63570, 1092, 15029, 6137, 6139, 6140, 6141, 6786, 1093,
    6142, 1094, 6143, 6144, 1095, 6146, 6145, 1096, 15030, 15031, 1098,
    63571, 63572, 63589, 63573, 63574, 63575, 63580, 63581,
}
local BOSS_ORDER_IDX = {}
for idx, bid in ipairs(BOSS_ORDER) do
    BOSS_ORDER_IDX[bid] = idx
end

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

function Profile.ParseMoneyCopper(vStr)
    if type(vStr) == "number" then
        return math.max(0, math.floor(vStr))
    end
    if type(vStr) ~= "string" or vStr == "" or vStr == "--" then
        return 0
    end
    local g = tonumber(vStr:match("(%d+)|T[^|]*GoldIcon")) or 0
    local s = tonumber(vStr:match("(%d+)|T[^|]*SilverIcon")) or 0
    local c = tonumber(vStr:match("(%d+)|T[^|]*CopperIcon")) or 0
    if g > 0 or s > 0 or c > 0 then
        return g * 10000 + s * 100 + c
    end
    local plain = vStr:gsub(",", ""):match("^(%d+)$")
    return tonumber(plain) or 0
end

function Profile.ParseLeadNumber(vStr)
    if type(vStr) == "number" then
        return vStr
    end
    if type(vStr) ~= "string" or vStr == "" or vStr == "--" then
        return 0
    end
    if vStr:find("MoneyFrame", 1, true) then
        return Profile.ParseMoneyCopper(vStr)
    end
    local cleaned = vStr:gsub(",", "")
    local n = cleaned:match("^(%d+)")
    return tonumber(n) or 0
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

local function IsBossCategory(cLabel)
    if type(cLabel) ~= "string" then return false end
    return cLabel == "消灭首领" or cLabel:find("首领", 1, true) ~= nil
        or cLabel:lower():find("boss", 1, true) ~= nil
        or cLabel:lower():find("dungeon", 1, true) ~= nil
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
                return AC.SafeNumber(b.kills, 0)
            end
            local al = aliases[bn]
            if al then
                for _, a in ipairs(al) do
                    if lowerEnc:find(a, 1, true) or a:find(lowerEnc, 1, true) then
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
    if not sp or not numMap then return end
    sp.statSnapshots = sp.statSnapshots or {}
    local today = AC.DateKey()
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db and AC.db.summary and AC.db.summary.currentLevel) or 1)

    if type(sp.statSnapshots.daily) ~= "table" or sp.statSnapshots.daily.date ~= today then
        local copy = {}
        for id, val in pairs(numMap) do copy[id] = val end
        sp.statSnapshots.daily = { date = today, vals = copy }
    else
        local base = sp.statSnapshots.daily.vals or {}
        for id, val in pairs(numMap) do
            if base[id] == nil then base[id] = val end
        end
        sp.statSnapshots.daily.vals = base
    end

    if type(sp.statSnapshots.level) ~= "table" or sp.statSnapshots.level.level ~= lv then
        local copy = {}
        for id, val in pairs(numMap) do copy[id] = val end
        sp.statSnapshots.level = { level = lv, vals = copy }
    else
        local base = sp.statSnapshots.level.vals or {}
        for id, val in pairs(numMap) do
            if base[id] == nil then base[id] = val end
        end
        sp.statSnapshots.level.vals = base
    end
end

function Profile.GetStatDelta(sp, statId, mode)
    if not sp or not sp.statMap or not sp.statSnapshots then
        return 0
    end
    local cur = Profile.ParseLeadNumber(sp.statMap[statId])
    if cur <= 0 then return 0 end
    local snap = (mode == "level") and sp.statSnapshots.level or sp.statSnapshots.daily
    if not snap or type(snap.vals) ~= "table" or snap.vals[statId] == nil then
        return 0
    end
    return math.max(0, cur - (snap.vals[statId] or 0))
end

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
    local statMap = {}
    local numMap = {}
    local bosses = {}
    local seen = {}
    for _, catId in ipairs(cats) do
        local okCN, catName, parentId = pcall(GetCategoryInfo, catId)
        local cLabel = (okCN and AC.IsSafeValue(catName) and type(catName) == "string") and catName or L["生涯统计"]
        local okNum, num = pcall(GetCategoryNumAchievements, catId)
        local n = okNum and AC.SafeNumber(num, 0) or 0
        local isBossCat = (cLabel == "消灭首领") or (cLabel:lower() == "kills" and false)
        for i = 1, n do
            local okA, aid, name = pcall(GetAchievementInfo, catId, i)
            if okA and aid and AC.IsSafeValue(name) and type(name) == "string" and name ~= "" and not seen[aid] then
                seen[aid] = true
                local okV, val = pcall(GetStatistic, aid)
                local vStr = okV and AC.SafeString(val, "") or ""
                if vStr ~= "" and vStr ~= "--" then
                    statMap[aid] = vStr
                    numMap[aid] = Profile.ParseLeadNumber(vStr)
                    if vStr ~= "0" then
                        table.insert(stats, {
                            id = aid,
                            catId = catId,
                            parentId = AC.SafeNumber(parentId, -1),
                            category = cLabel,
                            name = name,
                            value = vStr,
                        })
                    end
                end
                if BOSS_ORDER_IDX[aid] or isBossCat then
                    local bName, dName = ParseBossDisplayName(name)
                    local kills = Profile.ParseLeadNumber(vStr)
                    table.insert(bosses, {
                        id = aid,
                        rawName = name,
                        boss = bName ~= "" and bName or name,
                        dungeon = dName,
                        kills = kills,
                        isForever = FOREVER_BOSS_IDS[aid] == true,
                        order = BOSS_ORDER_IDX[aid] or 999,
                    })
                end
            end
        end
    end

    table.sort(bosses, function(a, b)
        if (a.kills > 0) ~= (b.kills > 0) then
            return a.kills > b.kills
        end
        if a.order ~= b.order then
            return a.order < b.order
        end
        return a.id < b.id
    end)

    if #stats > 0 then
        sp.statistics = stats
    end
    if next(statMap) ~= nil then
        sp.statMap = statMap
        UpdateStatSnapshots(sp, numMap)
        SyncOfficialRecipeCounts(sp)
    end
    if #bosses > 0 then
        sp.bosses = bosses
    end
    sp.statCatalog = nil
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

function Profile.GetCareerInsights(charKey, deltaMode)
    local db, isLive = AC.Analytics.GetCharacterDB(charKey)
    if isLive and db and (not db.serverProfile or (db.serverProfile.updatedAt or 0) == 0) then
        Profile.ScanAll()
    end
    local sp = (db and db.serverProfile) or {}
    local sm = sp.statMap or {}
    -- Backfill statMap from sp.statistics for older SavedVariables before v1.1.0
    if next(sm) == nil and #(sp.statistics or {}) > 0 then
        sm = {}
        for _, st in ipairs(sp.statistics) do
            if st.id then sm[st.id] = st.value end
        end
    end
    local function N(id) return Profile.ParseLeadNumber(sm[id]) end
    local function M(id) return Profile.ParseMoneyCopper(sm[id]) end
    local function D(id) return Profile.GetStatDelta(sp, id, deltaMode or "daily") end

    local totalPlayedSec = (db and db.summary and db.summary.totalPlayedSec) or 0
    if isLive and AC.GetLivePlayedSeconds then
        totalPlayedSec = select(1, AC.GetLivePlayedSeconds())
    end
    local playedHours = math.max(0.1, totalPlayedSec / 3600)

    local mobsKilled = N(107)
    local topMobType = Profile.ParseParenLabel(sm[1336])
    local topMobCount = N(1336)
    local topMobPct = (mobsKilled > 0 and topMobCount > 0) and math.min(100, math.floor((topMobCount / mobsKilled) * 100 + 0.5)) or 0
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

    local deathsTotal = N(60)
    local drownDeaths = N(112)
    local fallDeaths = N(114)
    local fatigueDeaths = N(113)
    local fireDeaths = N(115)
    local hoggerDeaths = N(594)
    local dungDeaths = N(321)
    local dungEnters = N(932)

    local officialQuests = N(98)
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

    local rawBosses = sp.bosses or {}
    local bosses = {}
    local bossCleared, bossTotal = 0, #rawBosses
    local classicCleared, classicTotal = 0, 0
    local foreverCleared, foreverTotal = 0, 0
    for _, b in ipairs(rawBosses) do
        local bn = b.boss or b.bossName or ""
        local mergedKills = math.max(b.kills or 0, LookupLocalBossKills(bn))
        local entry = {
            id = b.id,
            boss = bn,
            bossName = bn,
            dungeon = b.dungeon,
            kills = mergedKills,
            isForever = b.isForever,
            order = b.order,
        }
        table.insert(bosses, entry)
        local done = mergedKills > 0
        if done then bossCleared = bossCleared + 1 end
        if b.isForever then
            foreverTotal = foreverTotal + 1
            if done then foreverCleared = foreverCleared + 1 end
        else
            classicTotal = classicTotal + 1
            if done then classicCleared = classicCleared + 1 end
        end
    end
    table.sort(bosses, function(a, b)
        local aD, bD = (a.kills or 0) > 0, (b.kills or 0) > 0
        if aD ~= bD then return aD end
        if (a.order or 999) ~= (b.order or 999) then return (a.order or 999) < (b.order or 999) end
        return (a.id or 0) < (b.id or 0)
    end)

    -- Build Life Details Wall (grounded, concise, zero truncation in WoW font)
    local lifeWall = {}
    local campFreqStr = (camps > 0) and string.format(L["约 %.1fh 一次"], playedHours / camps) or L["随时可搭帐篷"]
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

    local qDenom = math.max(1, officialQuests + abandonedQuests)
    local qKeepPct = math.floor((officialQuests / qDenom) * 100 + 0.5)
    table.insert(lifeWall, {
        title = L["任务洁癖与割舍"],
        desc = string.format(L["完成 %d 个 · 放弃 %d 个"], officialQuests, abandonedQuests),
        valueText = string.format("%d / %d", officialQuests, abandonedQuests),
        delta = D(98),
        tagText = D(98) > 0 and nil or string.format(L["完成率 %d%%"], qKeepPct),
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

    return {
        isLive = isLive,
        deltaMode = deltaMode or "daily",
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
        categories = categories,
        statistics = sp.statistics or {},
        statSnapshots = sp.statSnapshots or {},
        easterEggLine = easterEggLine,
    }
end

function Profile.GetAccountCareerTotals()
    local totalMobs, totalCamps, totalGold, totalDeaths, totalBosses = 0, 0, 0, 0, 0
    local topSlayer, topCamper, topEarner = nil, nil, nil
    if ForeverTaleDB and ForeverTaleDB.characters then
        for guid, cdb in pairs(ForeverTaleDB.characters) do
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
    return {
        totalMobs = totalMobs,
        totalCamps = totalCamps,
        totalGold = totalGold,
        totalDeaths = totalDeaths,
        totalBosses = totalBosses,
        topSlayer = topSlayer,
        topCamper = topCamper,
        topEarner = topEarner,
    }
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

AC.RegisterEvent("QUEST_TURNED_IN", function()
    if C_Timer and C_Timer.After then
        C_Timer.After(1.0, function()
            Profile.ScanCompletedQuests()
            Profile.ScanNativeStatistics()
            if AC.Goals and AC.Goals.CheckCompletion then AC.Goals.CheckCompletion() end
        end)
    end
end)

AC.RegisterEvent("PLAYER_LEVEL_UP", function()
    if C_Timer and C_Timer.After then
        C_Timer.After(1.5, function()
            Profile.ScanNativeStatistics()
            if AC.Goals and AC.Goals.CheckCompletion then AC.Goals.CheckCompletion() end
        end)
    end
end)

AC.RegisterEvent("BOSS_KILL", function()
    if C_Timer and C_Timer.After then
        C_Timer.After(2.0, function()
            Profile.ScanNativeStatistics()
            if AC.Goals and AC.Goals.CheckCompletion then AC.Goals.CheckCompletion() end
        end)
    end
end)

AC.RegisterEvent("ACHIEVEMENT_EARNED", function()
    if C_Timer and C_Timer.After then
        C_Timer.After(1.2, function()
            if AC.Goals and AC.Goals.CheckCompletion then AC.Goals.CheckCompletion() end
        end)
    end
end)

-- ============================================================================
-- 7. Personal Goal Mode Engine (AC.Goals — v1.1.0)
-- Auto-tracked goals pinned right onto Companion HUD with celebration & history.
-- Supported kinds: gold | earn | boss | heritage | camp | mobs | quests | prof | rep
-- ============================================================================

local Goals = {}
AC.Goals = Goals

local function EnsureGoalsDB()
    if not AC.db then return nil end
    AC.db.goals = AC.db.goals or { active = nil, history = {}, hudDisplay = true }
    AC.db.goals.history = AC.db.goals.history or {}
    if AC.db.goals.hudDisplay == nil then
        AC.db.goals.hudDisplay = true
    end
    return AC.db.goals
end

local function MeasureGoalValue(kind, subKey)
    local curMoney = AC.SafeNumber(AC.SafeCall(GetMoney), (AC.db and AC.db.summary and AC.db.summary.lastMoney) or 0)
    if kind == "gold" or kind == "earn" then
        return curMoney
    end
    local ins = Profile.GetCareerInsights(AC.charKey, "daily")
    if kind == "boss" then
        return (ins and ins.bossCleared) or 0
    elseif kind == "heritage" then
        local h = AC.Heritage and AC.Heritage.GetSummary and AC.Heritage.GetSummary() or nil
        if h and (h.legacyPointsTotal or 0) > 0 then
            return h.legacyPointsCompleted or 0
        end
        return (h and h.completed) or (AC.db and AC.db.summary and AC.db.summary.legacyPointsCompleted) or (AC.db and AC.db.summary and AC.db.summary.legacyCompleted) or 0
    elseif kind == "camp" then
        return (ins and ins.camps) or 0
    elseif kind == "mobs" then
        -- Unified lifetime truth: official Blizzard statistic first, addon counter only as fallback
        local official = (ins and ins.mobsKilled) or 0
        return official > 0 and official or ((AC.db and AC.db.summary and AC.db.summary.totalKills) or 0)
    elseif kind == "quests" then
        -- Unified lifetime truth: official Blizzard statistic first (never C_QuestLog.GetAllCompletedQuestIDs hidden flags)
        local official = (ins and ins.officialQuests) or 0
        return official > 0 and official or ((AC.db and AC.db.summary and AC.db.summary.totalQuests) or 0)
    elseif kind == "prof" then
        local sp = AC.db and AC.db.serverProfile
        local best = 0
        for _, pr in ipairs((sp and sp.professions) or {}) do
            if subKey and subKey ~= "" then
                if pr.name == subKey or (pr.name and pr.name:find(subKey, 1, true)) then
                    return pr.rank or 0, pr.name
                end
            elseif pr.isPrimary and (pr.rank or 0) > best then
                best = pr.rank or 0
            end
        end
        return best
    elseif kind == "rep" then
        local sp = AC.db and AC.db.serverProfile
        local bestVal, bestStanding, bestName = 0, 4, subKey or ""
        for _, r in ipairs((sp and sp.reputations) or {}) do
            if subKey and subKey ~= "" then
                if r.name == subKey or (r.name and r.name:find(subKey, 1, true)) then
                    return r.value or 0, r.name, r.standing or 4
                end
            elseif (r.value or 0) > bestVal then
                bestVal = r.value or 0
                bestStanding = r.standing or 4
                bestName = r.name or ""
            end
        end
        return bestVal, bestName, bestStanding
    end
    return 0
end

local function BuildDefaultGoalTitle(kind, target, subKey)
    if kind == "gold" then
        return string.format(L["攒够 %dg"], math.floor(target))
    elseif kind == "earn" then
        return string.format(L["净赚 %dg"], math.floor(target))
    elseif kind == "boss" then
        return string.format(L["副本首领通关 %d 个"], math.floor(target))
    elseif kind == "heritage" then
        return string.format(L["传承点亮 %d 项"], math.floor(target))
    elseif kind == "camp" then
        return string.format(L["野外露营 %d 次"], math.floor(target))
    elseif kind == "mobs" then
        return string.format(L["累计斩怪 %d"], math.floor(target))
    elseif kind == "quests" then
        return string.format(L["完成任务 %d 个"], math.floor(target))
    elseif kind == "prof" then
        local nm = (subKey and subKey ~= "") and subKey or L["主专业"]
        return string.format(L["%s冲到 %d"], nm, math.floor(target))
    elseif kind == "rep" then
        local nm = (subKey and subKey ~= "") and subKey or L["声望"]
        local stLbl = Profile.GetStandingLabel(target >= 8 and 8 or (target >= 7 and 7 or 6))
        return string.format(L["%s冲到%s"], nm, stLbl)
    end
    return L["个人小目标"]
end

function Goals.SetGoal(kind, target, customTitle, subKey)
    local gdb = EnsureGoalsDB()
    if not gdb then return false end
    kind = (kind or "gold"):lower()
    if kind == "money" or kind == "g" then kind = "gold" end
    if kind == "bosses" then kind = "boss" end
    if kind == "legacy" then kind = "heritage" end
    if kind == "camps" then kind = "camp" end
    if kind == "kills" or kind == "mob" then kind = "mobs" end
    if kind == "quest" then kind = "quests" end
    if kind == "profession" then kind = "prof" end
    if kind == "reputation" then kind = "rep" end

    local valid = { gold = true, earn = true, boss = true, heritage = true, camp = true, mobs = true, quests = true, prof = true, rep = true }
    if not valid[kind] then
        return false
    end

    target = tonumber(target) or 0
    if kind == "rep" and target <= 0 then target = 8 end -- Default Exalted
    if target <= 0 then
        return false
    end

    local startVal, resolvedName = MeasureGoalValue(kind, subKey)
    local resolvedSub = (subKey and subKey ~= "") and subKey or (type(resolvedName) == "string" and resolvedName or "")
    local title = (customTitle and customTitle ~= "") and customTitle or BuildDefaultGoalTitle(kind, target, resolvedSub)
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db.summary and AC.db.summary.currentLevel) or 1)

    gdb.active = {
        id = AC.NextEventId(),
        kind = kind,
        target = target,
        subKey = resolvedSub,
        title = title,
        startVal = startVal or 0,
        createdAt = AC.Now(),
        createdLevel = lv,
    }
    gdb.hudDisplay = true

    AC.Print(string.format(L["已设定目标并钉选到 HUD：|cFFFFD100%s|r"], title))
    Goals.CheckCompletion()
    if AC.RefreshHUD then AC.RefreshHUD() end
    if AC.RefreshUI then AC.RefreshUI() end
    return true
end

function Goals.ClearActive()
    local gdb = EnsureGoalsDB()
    if not gdb then return end
    if gdb.active then
        local old = gdb.active.title or L["个人小目标"]
        gdb.active = nil
        AC.Print(string.format(L["已取消当前目标：%s（HUD 已切回默认模式）"], old))
    else
        AC.Print(L["当前没有进行中的目标。"])
    end
    if AC.RefreshHUD then AC.RefreshHUD() end
    if AC.RefreshUI then AC.RefreshUI() end
end

function Goals.ToggleHUDDisplay()
    local gdb = EnsureGoalsDB()
    if not gdb or not gdb.active then
        AC.Print(L["当前没有进行中的目标，输入 |cFFFFD100/ft goal|r 设定一个吧！"])
        return false
    end
    gdb.hudDisplay = not gdb.hudDisplay
    AC.Print(gdb.hudDisplay and L["HUD 已切换为：|cFFF0CB7E目标模式|r"] or L["HUD 已临时切回：|cFF67DED4默认模式|r（目标仍在后台追踪）"])
    if AC.RefreshHUD then AC.RefreshHUD() end
    return gdb.hudDisplay
end

function Goals.ShouldShowOnHUD()
    local gdb = EnsureGoalsDB()
    return gdb ~= nil and gdb.active ~= nil and gdb.hudDisplay == true
end

function Goals.GetHistory()
    local gdb = EnsureGoalsDB()
    return (gdb and gdb.history) or {}
end

function Goals.GetActiveProgress()
    local gdb = EnsureGoalsDB()
    local g = gdb and gdb.active
    if not g then return nil end

    local ins = Profile.GetCareerInsights(AC.charKey, "daily")
    local kind = g.kind
    local curRaw, _, standing = MeasureGoalValue(kind, g.subKey)
    curRaw = curRaw or 0

    local current, targetVal, remaining, pct = 0, 1, 0, 0
    local line2, line3 = "", ""

    if kind == "gold" then
        targetVal = math.max(10000, math.floor((g.target or 1) * 10000))
        current = curRaw
        remaining = math.max(0, targetVal - current)
        pct = math.min(100, math.floor((current / targetVal) * 100))
        line2 = string.format(L["%s / %dg · 差 %s"], AC.FormatMoney(current), math.floor(g.target), AC.FormatMoney(remaining))
        local sessG = (AC.state and AC.state.sessionGoldDelta) or 0
        local avgDay = (ins and ins.goldAvgDay) or 0
        local etaPart = ""
        if remaining > 0 and avgDay > 0 then
            local days = math.max(1, math.ceil(remaining / avgDay))
            etaPart = string.format(L[" · 约 %d 天"], days)
        end
        line3 = string.format(L["本次 %s%s"], AC.FormatSignedMoney(sessG), etaPart)
    elseif kind == "earn" then
        targetVal = math.max(10000, math.floor((g.target or 1) * 10000))
        current = math.max(0, curRaw - (g.startVal or 0))
        remaining = math.max(0, targetVal - current)
        pct = math.min(100, math.floor((current / targetVal) * 100))
        line2 = string.format(L["已赚 %s / %dg"], AC.FormatMoney(current), math.floor(g.target))
        local sessG = (AC.state and AC.state.sessionGoldDelta) or 0
        line3 = string.format(L["还差 %s · 本次 %s"], AC.FormatMoney(remaining), AC.FormatSignedMoney(sessG))
    elseif kind == "rep" then
        -- Reputation threshold values: Honored=9000, Revered=21000, Exalted=42000
        local tStanding = g.target >= 8 and 8 or (g.target >= 7 and 7 or 6)
        targetVal = (tStanding == 8 and 42000) or (tStanding == 7 and 21000) or 9000
        current = math.max(0, curRaw)
        remaining = math.max(0, targetVal - current)
        pct = ((standing or 0) >= tStanding) and 100 or math.min(100, math.floor((current / targetVal) * 100))
        line2 = string.format("%s · %d / %d", Profile.GetStandingLabel(standing or 4), current, targetVal)
        line3 = string.format(L["目标 %s · 还差 %d"], Profile.GetStandingLabel(tStanding), remaining)
    else
        targetVal = math.max(1, math.floor(g.target or 1))
        current = curRaw
        remaining = math.max(0, targetVal - current)
        pct = math.min(100, math.floor((current / targetVal) * 100))
        line2 = string.format(L["进度 %d / %d · 还差 %d"], current, targetVal, remaining)
        local delta = 0
        if kind == "camp" then delta = (ins and ins.campsDelta) or 0
        elseif kind == "mobs" then delta = (ins and ins.mobsDelta) or 0
        end
        local zoneName = AC.GetCurrentZoneLiveStats and select(1, AC.GetCurrentZoneLiveStats()) or L["艾泽拉斯"]
        if delta > 0 then
            line3 = string.format(L["今日 +%d · %s"], delta, zoneName)
        else
            local elapsed = math.max(0, AC.Now() - (g.createdAt or AC.Now()))
            line3 = string.format(L["已追踪 %s · %s"], AC.FormatShortDuration(elapsed), zoneName)
        end
    end

    return {
        goal = g,
        title = g.title or L["个人小目标"],
        current = current,
        target = targetVal,
        remaining = remaining,
        pct = pct,
        completed = (pct >= 100),
        line1 = "★ " .. (g.title or L["个人小目标"]),
        line2 = line2,
        line3 = line3,
    }
end

function Goals.CheckCompletion()
    local gdb = EnsureGoalsDB()
    if not gdb or not gdb.active then return false end
    local prog = Goals.GetActiveProgress()
    if not prog or not prog.completed then return false end

    local g = gdb.active
    local now = AC.Now()
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db.summary and AC.db.summary.currentLevel) or 1)
    local _, zone = AC.GetPlayerMapInfo()
    local dur = math.max(0, now - (g.createdAt or now))

    table.insert(gdb.history, {
        id = g.id,
        kind = g.kind,
        title = g.title,
        target = g.target,
        createdAt = g.createdAt,
        completedAt = now,
        durationSec = dur,
        completedLevel = lv,
        completedZone = zone or L["艾泽拉斯"],
    })
    gdb.active = nil

    AC.AddMilestone("goal_complete", L["目标达成："] .. (g.title or L["个人小目标"]), {
        kind = g.kind,
        target = g.target,
        durationSec = dur,
    }, false, lv)

    if AC.Alerts then
        AC.Alerts.NotifyBanner({
            icon = "Interface\\Icons\\INV_Misc_Coin_02",
            title = L["★ 目标达成："] .. (g.title or "") .. "！",
            subtitle = string.format(L["Lv.%d · %s · 耗时 %s 顺利达成"], lv, zone or L["艾泽拉斯"], AC.FormatDuration(dur)),
            accent = "gold",
            allowNote = true,
            allowPoster = true,
        })
        if AC.Alerts.BroadcastToGuild then
            AC.Alerts.BroadcastToGuild(string.format(
                L["[ForeverTale] 个人目标达成：「%s」（耗时 %s）！"],
                g.title or "", AC.FormatDuration(dur)
            ), false)
        end
    end
    AC.Print(string.format(L["|cFF4ADE80★ 恭喜！个人目标已达成：|r|cFFFFD100%s|r（耗时 %s）"], g.title or "", AC.FormatDuration(dur)))
    if AC.RefreshHUD then AC.RefreshHUD() end
    if AC.RefreshUI then AC.RefreshUI() end
    return true
end

-- ============================================================================
-- 8. Enemy-Faction PvP Rivals Ledger & Proximity Radar (AC.Rivals — v1.2.4)
-- Tracks real enemy-faction players (zero CLEU, zero taint) + Full-Screen Alert!
-- ============================================================================

local Rivals = {}
AC.Rivals = Rivals

local lastEnemyPlayer = nil    -- { name, classToken, className, race, level, guild, seenAt }
local lastEnemyAttacker = nil  -- specifically targeting player or attacking in combat (60s window)

-- Note: NEVER place multi-byte UTF-8 chars inside Lua [...] character classes! Use non-greedy (.-).
local HONOR_KILL_PATTERNS = {
    "^(.-)死亡了，荣誉击杀",
    "^(.-)死亡，荣誉击杀",
    "^(.-)死亡.-荣誉击杀",
    "^(.-)阵亡.-荣誉击杀",
    "^(.+) dies, honorable kill",
}

local function CompileGlobalHonorPattern(gStr)
    if type(gStr) ~= "string" or gStr == "" then return nil end
    local pat = gStr
        :gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
        :gsub("%%%%%d+%%%$s", "(.-)")
        :gsub("%%%%%d+%%%$d", "%%d+")
        :gsub("%%%%s", "(.-)")
        :gsub("%%%%d", "%%d+")
    return "^" .. pat
end

for _, gName in ipairs({ "COMBATLOG_HONORGAIN", "COMBATLOG_HONORGAIN_NO_RANK", "COMBATLOG_HONORGAIN_EXHAUSTION1" }) do
    local compiled = CompileGlobalHonorPattern(_G[gName])
    if compiled then
        table.insert(HONOR_KILL_PATTERNS, 1, compiled)
    end
end

local function EnsureRivalsDB()
    if not AC.db then return nil end
    AC.db.rivals = AC.db.rivals or {}
    return AC.db.rivals
end

local function NormalizeRivalKey(name)
    if type(name) ~= "string" then return nil end
    local clean = name:match("^%s*(.-)%s*$")
    if not clean or clean == "" then return nil end
    -- Strip realm suffix if present for consistent lookup
    local base = clean:match("^([^%-]+)") or clean
    return base:lower(), base
end

local function IsPlayerPvPFlagged()
    if type(UnitIsPVP) == "function" and AC.SafeBool(AC.SafeCall(UnitIsPVP, "player")) == true then
        return true
    end
    if type(UnitIsPVPFreeForAll) == "function" and AC.SafeBool(AC.SafeCall(UnitIsPVPFreeForAll, "player")) == true then
        return true
    end
    return false
end

function Rivals.IsEnemyPlayerUnit(unit, allowUnflagged)
    if not unit or type(UnitExists) ~= "function" then return false end
    if AC.SafeBool(AC.SafeCall(UnitExists, unit)) ~= true then return false end
    if AC.SafeBool(AC.SafeCall(UnitIsPlayer, unit)) ~= true then return false end
    if type(UnitIsUnit) == "function" and AC.SafeBool(AC.SafeCall(UnitIsUnit, "player", unit)) == true then
        return false
    end

    if type(UnitCanAttack) == "function" and AC.SafeBool(AC.SafeCall(UnitCanAttack, "player", unit)) == true then
        return true
    end
    if AC.SafeBool(AC.SafeCall(UnitIsEnemy, "player", unit)) == true then
        return true
    end
    -- Opposite-faction unflagged fallback ONLY when explicitly requested (manual + Target / radar for already-known rivals)
    if allowUnflagged ~= false and type(UnitFactionGroup) == "function" then
        local myFac = AC.SafeString(AC.SafeCall(UnitFactionGroup, "player"), "")
        local uFac = AC.SafeString(AC.SafeCall(UnitFactionGroup, unit), "")
        if myFac ~= "" and uFac ~= "" and myFac ~= "Neutral" and uFac ~= "Neutral" and myFac ~= uFac then
            return true
        end
    end
    return false
end

local function ReadEnemyPlayerUnit(unit, allowUnflagged)
    if not Rivals.IsEnemyPlayerUnit(unit, allowUnflagged) then return nil end

    local name = AC.SafeString(AC.SafeCall(UnitName, unit), "")
    if name == "" or name == "Unknown" or name == "未知目标" then return nil end
    local clsLoc, clsTok = AC.SafeCall(UnitClass, unit)
    local raceLoc = AC.SafeCall(UnitRace, unit)
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, unit), 0)
    local guild = type(GetGuildInfo) == "function" and AC.SafeString(AC.SafeCall(GetGuildInfo, unit), "") or ""
    local targetingMe = (type(UnitIsUnit) == "function") and (AC.SafeBool(AC.SafeCall(UnitIsUnit, unit .. "target", "player")) == true)
    local inCombat = (type(UnitAffectingCombat) == "function") and (AC.SafeBool(AC.SafeCall(UnitAffectingCombat, unit)) == true)
    local canAttack = (type(UnitCanAttack) == "function") and (AC.SafeBool(AC.SafeCall(UnitCanAttack, "player", unit)) == true)
    return {
        name = name,
        classToken = AC.SafeString(clsTok, ""),
        className = AC.SafeString(clsLoc, ""),
        race = AC.SafeString(raceLoc, ""),
        level = lv,
        guild = guild,
        targetingMe = targetingMe,
        inCombat = inCombat,
        canAttack = canAttack,
        seenAt = AC.Now(),
    }
end

local function ScanNearbyEnemyPlayers(strictAttackable)
    local units = { "target", "targettarget", "focus", "mouseover", "party1target", "party2target", "party3target", "party4target" }
    local seenUnit = {}
    if C_NamePlate and type(C_NamePlate.GetNamePlates) == "function" then
        local ok, plates = pcall(C_NamePlate.GetNamePlates)
        if ok and type(plates) == "table" then
            for i = 1, #plates do
                local tok = plates[i] and plates[i].namePlateUnitToken
                if type(tok) == "string" and tok ~= "" and not seenUnit[tok] then
                    seenUnit[tok] = true
                    table.insert(units, tok)
                end
            end
        end
    end
    for i = 1, 20 do
        local tok = "nameplate" .. tostring(i)
        if not seenUnit[tok] and type(UnitExists) == "function" and AC.SafeBool(AC.SafeCall(UnitExists, tok)) == true then
            seenUnit[tok] = true
            table.insert(units, tok)
        end
    end

    local targetingBest, targetSlotBest, combatBest = nil, nil, nil
    for i = 1, #units do
        local u = units[i]
        local info = ReadEnemyPlayerUnit(u, not strictAttackable)
        if info then
            if info.targetingMe and info.canAttack and not targetingBest then
                targetingBest = info
            end
            if (u == "target" or u == "targettarget") and info.canAttack and info.inCombat and not targetSlotBest then
                targetSlotBest = info
            end
            if info.inCombat and info.canAttack and not combatBest then
                combatBest = info
            end
        end
    end
    return targetingBest, targetSlotBest, combatBest
end

function Rivals.InspectUnit(unit)
    local info = ReadEnemyPlayerUnit(unit, true)
    if not info then return nil end

    lastEnemyPlayer = info
    local playerInCombat = (type(UnitAffectingCombat) == "function") and (AC.SafeBool(AC.SafeCall(UnitAffectingCombat, "player")) == true)
    if info.canAttack and (info.targetingMe or (playerInCombat and info.inCombat)) then
        lastEnemyAttacker = info
    end

    local rdb = EnsureRivalsDB()
    if not rdb then return info end

    local key = NormalizeRivalKey(info.name)
    local rec = key and rdb[key] or nil
    -- Full-screen crimson proximity alert fires ONLY in Open World AND ONLY for true rivals (killed you or manual watchlist)!
    if rec and ((rec.deaths or 0) > 0 or rec.manual == true) then
        if info.classToken ~= "" then rec.classToken = info.classToken end
        if info.className ~= "" then rec.className = info.className end
        if info.race ~= "" then rec.race = info.race end
        if info.level > 0 then rec.level = info.level end
        if info.guild ~= "" then rec.guild = info.guild end
        local _, zone = AC.GetPlayerMapInfo()
        rec.lastSeenAt = AC.Now()
        rec.lastZone = zone or rec.lastZone or L["艾泽拉斯"]

        local inOpenWorld = (not AC.IsInOpenWorld) or AC.IsInOpenWorld()
        if inOpenWorld and AC.Alerts and AC.Alerts.TriggerRivalAlert then
            AC.Alerts.TriggerRivalAlert(rec, false)
        end
    end
    return info
end

function Rivals.OnCombatEnter()
    if AC.IsInOpenWorld and not AC.IsInOpenWorld() then return end
    if not IsPlayerPvPFlagged() then return end
    local targetingBest, targetSlotBest, combatBest = ScanNearbyEnemyPlayers(true)
    local picked = targetingBest or targetSlotBest or combatBest
    if picked and picked.canAttack then
        lastEnemyAttacker = picked
    end
end

function Rivals.OnPlayerDead()
    local rdb = EnsureRivalsDB()
    if not rdb then return false end

    -- Strict Gate 1: Open World ONLY (battlegrounds, arenas, dungeons never pollute open-world rivals)
    if AC.IsInOpenWorld and not AC.IsInOpenWorld() then
        return false
    end
    -- Strict Gate 2: Player must be PvP-flagged (unflagged PvE/fall/drown deaths can NEVER blame a passerby!)
    if not IsPlayerPvPFlagged() then
        return false
    end

    -- Strict Gate 3: Only attribute to an attackable enemy player actively targeting/fighting me within 15s (zero bystander fallbacks!)
    local now = AC.Now()
    local targetingBest, targetSlotBest = ScanNearbyEnemyPlayers(true)
    local enemy = targetingBest
        or (lastEnemyAttacker and lastEnemyAttacker.canAttack and (now - (lastEnemyAttacker.seenAt or 0)) <= 15 and lastEnemyAttacker or nil)
        or targetSlotBest
    if not enemy then return false end

    local key, cleanName = NormalizeRivalKey(enemy.name)
    if not key then return false end

    local _, zone = AC.GetPlayerMapInfo()
    local rec = rdb[key]
    if not rec then
        rec = {
            name = cleanName,
            classToken = enemy.classToken or "",
            className = enemy.className or "",
            race = enemy.race or "",
            level = enemy.level or 0,
            guild = enemy.guild or "",
            kills = 0,
            deaths = 0,
            firstSeenAt = now,
            lastSeenAt = now,
            lastZone = zone or L["艾泽拉斯"],
            note = "",
            manual = false,
        }
        rdb[key] = rec
    end
    rec.deaths = (rec.deaths or 0) + 1
    rec.lastSeenAt = now
    rec.lastZone = zone or rec.lastZone
    if enemy.level and enemy.level > 0 then rec.level = enemy.level end
    if enemy.classToken and enemy.classToken ~= "" then rec.classToken = enemy.classToken end
    if enemy.className and enemy.className ~= "" then rec.className = enemy.className end
    if enemy.guild and enemy.guild ~= "" then rec.guild = enemy.guild end

    AC.Print(string.format(L["已将敌对玩家 |cFFF87171%s|r 记入江湖恩怨录（当前 %d胜 %d负），下次狭路相逢将全屏高亮预警！"],
        rec.name, rec.kills or 0, rec.deaths or 0))
    if AC.RefreshUI then AC.RefreshUI() end
    return true
end

function Rivals.OnHonorGain(msg)
    if not AC.IsSafeValue(msg) or type(msg) ~= "string" then return false end
    -- Strictly Open World ONLY: battlegrounds & arenas never pollute open-world PvP Rivals ledger
    if AC.IsInOpenWorld and not AC.IsInOpenWorld() then return false end

    local victimName = nil
    for i = 1, #HONOR_KILL_PATTERNS do
        victimName = msg:match(HONOR_KILL_PATTERNS[i])
        if victimName and victimName ~= "" then break end
    end
    if not victimName or victimName == "" then return false end

    local rdb = EnsureRivalsDB()
    if not rdb then return false end
    local key, cleanName = NormalizeRivalKey(victimName)
    if not key then return false end

    local _, zone = AC.GetPlayerMapInfo()
    local now = AC.Now()
    local matchInfo = ReadEnemyPlayerUnit("target", true)
    if not matchInfo or NormalizeRivalKey(matchInfo.name) ~= key then
        if lastEnemyAttacker and NormalizeRivalKey(lastEnemyAttacker.name) == key then
            matchInfo = lastEnemyAttacker
        elseif lastEnemyPlayer and NormalizeRivalKey(lastEnemyPlayer.name) == key then
            matchInfo = lastEnemyPlayer
        else
            matchInfo = nil
        end
    end

    local rec = rdb[key]
    local wasExistingNemesis = (rec ~= nil) and ((rec.deaths or 0) > 0 or rec.manual == true)
    if not rec then
        rec = {
            name = cleanName,
            classToken = (matchInfo and matchInfo.classToken) or "",
            className = (matchInfo and matchInfo.className) or "",
            race = (matchInfo and matchInfo.race) or "",
            level = (matchInfo and matchInfo.level) or 0,
            guild = (matchInfo and matchInfo.guild) or "",
            kills = 0,
            deaths = 0,
            firstSeenAt = now,
            lastSeenAt = now,
            lastZone = zone or L["艾泽拉斯"],
            note = "",
            manual = false,
        }
        rdb[key] = rec
    elseif matchInfo then
        if matchInfo.classToken ~= "" then rec.classToken = matchInfo.classToken end
        if matchInfo.className ~= "" then rec.className = matchInfo.className end
        if matchInfo.level > 0 then rec.level = matchInfo.level end
        if matchInfo.guild ~= "" then rec.guild = matchInfo.guild end
    end

    local isOpenWorld = (not AC.IsInOpenWorld) or AC.IsInOpenWorld()
    local priorWorldKills = (rec.kills or 0) - (rec.bgKills or 0)

    rec.kills = (rec.kills or 0) + 1
    if not isOpenWorld then
        rec.bgKills = (rec.bgKills or 0) + 1
    end
    rec.lastSeenAt = now
    rec.lastZone = zone or rec.lastZone

    local isFirstWorldKill = isOpenWorld and (priorWorldKills <= 0)
    local revengeMs = nil
    if wasExistingNemesis then
        revengeMs = AC.AddMilestone("nemesis_revenge", string.format(L["狭路雪耻：反杀宿敌 %s"], cleanName), {
            rival = cleanName,
            kills = rec.kills,
            deaths = rec.deaths,
            openWorld = isOpenWorld,
        }, false)
        if AC.Alerts then
            AC.Alerts.NotifyBanner({
                icon = "Interface\\Icons\\INV_Sword_04",
                title = L["★ 狭路相逢终雪耻！"],
                subtitle = string.format(L["在%s反杀宿敌「%s」 · 当前战绩 %d胜 %d负"], zone or L["艾泽拉斯"], cleanName, rec.kills, rec.deaths),
                accent = "gold",
                allowNote = true,
                allowPoster = true,
            })
            if AC.Alerts.BroadcastToGuild then
                AC.Alerts.BroadcastToGuild(string.format(
                    L["[ForeverTale] 狭路相逢终雪耻！在%s反杀宿敌「%s」（战绩 %d胜 %d负）！"],
                    zone or L["艾泽拉斯"], cleanName, rec.kills, rec.deaths
                ), false)
            end
        end
    else
        AC.Print(string.format(L["江湖交手已记入恩怨录：击败敌对玩家 |cFF4ADE80%s|r（当前 %d胜 %d负）"],
            rec.name, rec.kills, rec.deaths or 0))
    end

    -- Open-world PvP auto-screenshot (strictly excludes battlegrounds/arenas/instances)
    if isOpenWorld and AC.TryAutoScreenshot then
        local shot = false
        if wasExistingNemesis then
            shot = AC.TryAutoScreenshot("pvp_revenge", {
                label = string.format(L["野外复仇反杀：%s"], cleanName),
                milestone = revengeMs,
            })
        end
        if (not shot) and isFirstWorldKill then
            AC.TryAutoScreenshot("pvp_first_kill", {
                label = string.format(L["野外首次击败：%s"], cleanName),
                milestone = revengeMs,
            })
        end
    end
    if AC.RefreshUI then AC.RefreshUI() end
    return true
end

function Rivals.PrintDebugStatus()
    local tName = type(UnitName) == "function" and AC.SafeString(AC.SafeCall(UnitName, "target"), "--") or "--"
    local tIsPlr = type(UnitIsPlayer) == "function" and tostring(AC.SafeBool(AC.SafeCall(UnitIsPlayer, "target"))) or "nil"
    local tIsEn = type(UnitIsEnemy) == "function" and tostring(AC.SafeBool(AC.SafeCall(UnitIsEnemy, "player", "target"))) or "nil"
    local tFac = type(UnitFactionGroup) == "function" and AC.SafeString(AC.SafeCall(UnitFactionGroup, "target"), "--") or "--"
    local myFac = type(UnitFactionGroup) == "function" and AC.SafeString(AC.SafeCall(UnitFactionGroup, "player"), "--") or "--"
    local atk = lastEnemyAttacker and (lastEnemyAttacker.name .. " (" .. tostring(AC.Now() - (lastEnemyAttacker.seenAt or 0)) .. "s)") or "none"
    local seen = lastEnemyPlayer and (lastEnemyPlayer.name .. " (" .. tostring(AC.Now() - (lastEnemyPlayer.seenAt or 0)) .. "s)") or "none"
    AC.Print(string.format("Rivals status | target=%s isPlayer=%s isEnemy=%s fac=%s/%s | lastAtk=%s | lastSeen=%s",
        tName, tIsPlr, tIsEn, tFac, myFac, atk, seen))
end

function Rivals.AddManual(nameArg, noteArg)
    local rdb = EnsureRivalsDB()
    if not rdb then return false end

    local targetInfo = ReadEnemyPlayerUnit("target", true)
    local rawName = (nameArg and nameArg ~= "") and nameArg or (targetInfo and targetInfo.name) or nil
    if not rawName or rawName == "" then
        AC.Print(L["请先选中一名敌对阵营玩家，或输入 |cFFFFD100/ft rival <玩家名> [备注]|r"])
        return false
    end

    local key, cleanName = NormalizeRivalKey(rawName)
    if not key then return false end
    local _, zone = AC.GetPlayerMapInfo()
    local now = AC.Now()

    local rec = rdb[key]
    if not rec then
        rec = {
            name = cleanName,
            classToken = (targetInfo and targetInfo.name == cleanName and targetInfo.classToken) or "",
            className = (targetInfo and targetInfo.name == cleanName and targetInfo.className) or "",
            race = (targetInfo and targetInfo.name == cleanName and targetInfo.race) or "",
            level = (targetInfo and targetInfo.name == cleanName and targetInfo.level) or 0,
            guild = (targetInfo and targetInfo.name == cleanName and targetInfo.guild) or "",
            kills = 0,
            deaths = 0,
            firstSeenAt = now,
            lastSeenAt = now,
            lastZone = zone or L["艾泽拉斯"],
            note = noteArg or "",
            manual = true,
        }
        rdb[key] = rec
    else
        rec.manual = true
        rec.lastSeenAt = now
        if noteArg and noteArg ~= "" then rec.note = noteArg end
        if targetInfo and targetInfo.name == cleanName then
            if targetInfo.classToken ~= "" then rec.classToken = targetInfo.classToken end
            if targetInfo.className ~= "" then rec.className = targetInfo.className end
            if targetInfo.level > 0 then rec.level = targetInfo.level end
            if targetInfo.guild ~= "" then rec.guild = targetInfo.guild end
        end
    end

    AC.Print(string.format(L["已将 |cFFF87171%s|r 收入江湖恩怨录，下次出现在附近将全屏高亮预警！"], rec.name))
    if AC.RefreshUI then AC.RefreshUI() end
    return true
end

function Rivals.Remove(nameArg)
    local rdb = EnsureRivalsDB()
    if not rdb then return false end
    local key, cleanName = NormalizeRivalKey(nameArg)
    if key and rdb[key] then
        rdb[key] = nil
        AC.Print(string.format(L["已从江湖恩怨录移除：%s"], cleanName))
        if AC.RefreshUI then AC.RefreshUI() end
        return true
    end
    return false
end

function Rivals.GetList(charKey)
    local db = select(1, AC.Analytics.GetCharacterDB(charKey))
    local rdb = (db and db.rivals) or {}
    local list = {}
    local avengedCount = 0
    for _, rec in pairs(rdb) do
        table.insert(list, rec)
        if (rec.kills or 0) > 0 then
            avengedCount = avengedCount + 1
        end
    end
    table.sort(list, function(a, b)
        local aPend = ((a.deaths or 0) > 0 and (a.kills or 0) == 0)
        local bPend = ((b.deaths or 0) > 0 and (b.kills or 0) == 0)
        if aPend ~= bPend then return aPend end
        if (a.deaths or 0) ~= (b.deaths or 0) then return (a.deaths or 0) > (b.deaths or 0) end
        return (a.lastSeenAt or 0) > (b.lastSeenAt or 0)
    end)
    return list, avengedCount
end

-- Zero-CLEU PvP Rival Proximity & Combat Hooks
AC.RegisterEvent("NAME_PLATE_UNIT_ADDED", function(unit)
    Rivals.InspectUnit(unit)
end)
AC.RegisterEvent("UPDATE_MOUSEOVER_UNIT", function()
    Rivals.InspectUnit("mouseover")
end)
AC.RegisterEvent("PLAYER_TARGET_CHANGED", function()
    Rivals.InspectUnit("target")
end)
AC.RegisterEvent("UNIT_TARGET", function(unit)
    if type(unit) ~= "string" or unit == "player" then return end
    if unit == "target" or unit == "mouseover" or unit == "focus" or unit:sub(1, 9) == "nameplate" or unit:sub(1, 5) == "party" then
        Rivals.InspectUnit(unit)
    end
end)
AC.RegisterEvent("PLAYER_REGEN_DISABLED", function()
    Rivals.OnCombatEnter()
end)
AC.RegisterEvent("PLAYER_DEAD", function()
    Rivals.OnPlayerDead()
end)
AC.RegisterEvent("CHAT_MSG_COMBAT_HONOR_GAIN", function(msg)
    Rivals.OnHonorGain(msg)
end)
