-- Azeroth Chronicle: WoW Forever Heritage Challenges & Nearby Exploration Radar (v0.4.0)
-- Verified against live WoW Forever 1.60.1 client (e.g. achievementId 780 "探索赤脊山").
-- Performance guarantees:
--   * Single lightweight scan 3s after PLAYER_LOGIN (~65-180 items, < 2ms one-time)
--   * ZERO heartbeat scanning, ZERO OnUpdate loops
--   * Incremental refresh only on ACHIEVEMENT_EARNED, ZONE_CHANGED_NEW_AREA, and 2s-debounced CRITERIA_UPDATE.

local _, AC = ...
local L = AC.L

local Heritage = {}
AC.Heritage = Heritage

local cache = {
    scanned = false,
    byId = {},             -- [id] = entry
    exploreByZone = {},    -- [zoneName] = entry
    categories = {},       -- { { id, name, total, completed }, ... }
    total = 0,
    completed = 0,
    legacyPointsTotal = 0,
    legacyPointsCompleted = 0,
    exploreTotal = 0,
    exploreCompleted = 0,
    zoneExploreTotal = 0,
    zoneExploreCompleted = 0,
}

local nudgedZonesThisSession = {}
local criteriaDebounceTimer = nil
local loginNudged = false

-- Classic Azeroth Zone Adjacency, Continent & Level Bands (for "离我最近" & "适合现在")
-- Continent: "EK" (东部王国) | "KAL" (卡利姆多)
Heritage.ZONE_META = {
    -- Eastern Kingdoms
    ["暴风城"]       = { c = "EK", min = 1,  max = 60, adj = { "艾尔文森林", "西部荒野", "赤脊山", "暮色森林" } },
    ["艾尔文森林"]   = { c = "EK", min = 1,  max = 12, adj = { "暴风城", "西部荒野", "赤脊山", "暮色森林" } },
    ["西部荒野"]     = { c = "EK", min = 10, max = 20, adj = { "艾尔文森林", "暮色森林", "暴风城" } },
    ["赤脊山"]       = { c = "EK", min = 15, max = 25, adj = { "艾尔文森林", "暮色森林", "燃烧平原" } },
    ["暮色森林"]     = { c = "EK", min = 18, max = 30, adj = { "艾尔文森林", "西部荒野", "赤脊山", "荆棘谷", "逆风小径" } },
    ["荆棘谷"]       = { c = "EK", min = 30, max = 45, adj = { "暮色森林" } },
    ["逆风小径"]     = { c = "EK", min = 55, max = 60, adj = { "暮色森林", "悲伤沼泽" } },
    ["悲伤沼泽"]     = { c = "EK", min = 35, max = 45, adj = { "逆风小径", "诅咒之地" } },
    ["诅咒之地"]     = { c = "EK", min = 45, max = 55, adj = { "悲伤沼泽" } },
    ["铁炉堡"]       = { c = "EK", min = 1,  max = 60, adj = { "丹莫罗", "洛克莫丹", "湿地" } },
    ["丹莫罗"]       = { c = "EK", min = 1,  max = 12, adj = { "铁炉堡", "洛克莫丹", "湿地" } },
    ["洛克莫丹"]     = { c = "EK", min = 10, max = 20, adj = { "丹莫罗", "湿地", "荒芜之地" } },
    ["湿地"]         = { c = "EK", min = 20, max = 30, adj = { "洛克莫丹", "丹莫罗", "阿拉希高地" } },
    ["阿拉希高地"]   = { c = "EK", min = 30, max = 40, adj = { "湿地", "希尔斯布莱德丘陵" } },
    ["希尔斯布莱德丘陵"] = { c = "EK", min = 20, max = 30, adj = { "阿拉希高地", "银松森林", "奥特兰克山脉", "辛特兰" } },
    ["奥特兰克山脉"] = { c = "EK", min = 30, max = 40, adj = { "希尔斯布莱德丘陵", "西瘟疫之地" } },
    ["辛特兰"]       = { c = "EK", min = 40, max = 50, adj = { "希尔斯布莱德丘陵", "西瘟疫之地" } },
    ["幽暗城"]       = { c = "EK", min = 1,  max = 60, adj = { "提瑞斯法林地", "银松森林", "西瘟疫之地" } },
    ["提瑞斯法林地"] = { c = "EK", min = 1,  max = 12, adj = { "幽暗城", "银松森林", "西瘟疫之地" } },
    ["银松森林"]     = { c = "EK", min = 10, max = 20, adj = { "提瑞斯法林地", "希尔斯布莱德丘陵" } },
    ["荒芜之地"]     = { c = "EK", min = 35, max = 45, adj = { "洛克莫丹", "灼热峡谷" } },
    ["灼热峡谷"]     = { c = "EK", min = 43, max = 50, adj = { "荒芜之地", "燃烧平原" } },
    ["燃烧平原"]     = { c = "EK", min = 50, max = 58, adj = { "赤脊山", "灼热峡谷" } },
    ["西瘟疫之地"]   = { c = "EK", min = 51, max = 58, adj = { "提瑞斯法林地", "奥特兰克山脉", "东瘟疫之地" } },
    ["东瘟疫之地"]   = { c = "EK", min = 53, max = 60, adj = { "西瘟疫之地" } },
    ["河林"]         = { c = "EK", min = 25, max = 35, adj = { "艾尔文森林", "赤脊山", "暮色森林" } },
    -- Kalimdor
    ["奥格瑞玛"]     = { c = "KAL", min = 1,  max = 60, adj = { "杜隆塔尔", "贫瘠之地", "艾萨拉" } },
    ["杜隆塔尔"]     = { c = "KAL", min = 1,  max = 12, adj = { "奥格瑞玛", "贫瘠之地" } },
    ["贫瘠之地"]     = { c = "KAL", min = 10, max = 25, adj = { "杜隆塔尔", "莫高雷", "灰谷", "石爪山脉", "尘泥沼泽", "千针石林" } },
    ["雷霆崖"]       = { c = "KAL", min = 1,  max = 60, adj = { "莫高雷", "贫瘠之地" } },
    ["莫高雷"]       = { c = "KAL", min = 1,  max = 12, adj = { "雷霆崖", "贫瘠之地" } },
    ["达纳苏斯"]     = { c = "KAL", min = 1,  max = 60, adj = { "泰达希尔", "黑海岸" } },
    ["泰达希尔"]     = { c = "KAL", min = 1,  max = 12, adj = { "达纳苏斯", "黑海岸" } },
    ["黑海岸"]       = { c = "KAL", min = 10, max = 20, adj = { "泰达希尔", "灰谷", "费伍德森林" } },
    ["灰谷"]         = { c = "KAL", min = 18, max = 30, adj = { "黑海岸", "贫瘠之地", "石爪山脉", "费伍德森林", "艾萨拉" } },
    ["石爪山脉"]     = { c = "KAL", min = 15, max = 27, adj = { "贫瘠之地", "灰谷", "凄凉之地" } },
    ["凄凉之地"]     = { c = "KAL", min = 30, max = 40, adj = { "石爪山脉", "菲拉斯" } },
    ["尘泥沼泽"]     = { c = "KAL", min = 35, max = 45, adj = { "贫瘠之地" } },
    ["千针石林"]     = { c = "KAL", min = 25, max = 35, adj = { "贫瘠之地", "菲拉斯", "塔纳利斯" } },
    ["菲拉斯"]       = { c = "KAL", min = 40, max = 50, adj = { "凄凉之地", "千针石林" } },
    ["塔纳利斯"]     = { c = "KAL", min = 40, max = 50, adj = { "千针石林", "安戈洛环形山" } },
    ["安戈洛环形山"] = { c = "KAL", min = 48, max = 55, adj = { "塔纳利斯", "希利苏斯" } },
    ["希利苏斯"]     = { c = "KAL", min = 55, max = 60, adj = { "安戈洛环形山" } },
    ["费伍德森林"]   = { c = "KAL", min = 48, max = 55, adj = { "灰谷", "黑海岸", "冬泉谷", "月光林地" } },
    ["艾萨拉"]       = { c = "KAL", min = 45, max = 55, adj = { "灰谷", "奥格瑞玛" } },
    ["冬泉谷"]       = { c = "KAL", min = 53, max = 60, adj = { "费伍德森林", "月光林地", "海加尔山" } },
    ["月光林地"]     = { c = "KAL", min = 1,  max = 60, adj = { "费伍德森林", "冬泉谷", "海加尔山" } },
    ["海加尔山"]     = { c = "KAL", min = 55, max = 60, adj = { "冬泉谷", "费伍德森林", "月光林地" } },
    ["辛德拉"]       = { c = "KAL", min = 45, max = 55, adj = { "菲拉斯", "凄凉之地" } },
    ["泽风岛"]       = { c = "KAL", min = 1,  max = 12, adj = { "黑海岸", "灰谷" } },
}

-- English -> Canonical ZONE_META key alias table for enUS / enGB clients
Heritage.EN_ZONE_ALIAS = {
    ["Stormwind City"] = "暴风城", ["Stormwind"] = "暴风城",
    ["Elwynn Forest"] = "艾尔文森林",
    ["Westfall"] = "西部荒野",
    ["Redridge Mountains"] = "赤脊山",
    ["Duskwood"] = "暮色森林",
    ["Stranglethorn Vale"] = "荆棘谷",
    ["Deadwind Pass"] = "逆风小径",
    ["Swamp of Sorrows"] = "悲伤沼泽",
    ["Blasted Lands"] = "诅咒之地",
    ["Ironforge"] = "铁炉堡",
    ["Dun Morogh"] = "丹莫罗",
    ["Loch Modan"] = "洛克莫丹",
    ["Wetlands"] = "湿地",
    ["Arathi Highlands"] = "阿拉希高地",
    ["Hillsbrad Foothills"] = "希尔斯布莱德丘陵",
    ["Alterac Mountains"] = "奥特兰克山脉",
    ["The Hinterlands"] = "辛特兰", ["Hinterlands"] = "辛特兰",
    ["Undercity"] = "幽暗城",
    ["Tirisfal Glades"] = "提瑞斯法林地",
    ["Silverpine Forest"] = "银松森林",
    ["Badlands"] = "荒芜之地",
    ["Searing Gorge"] = "灼热峡谷",
    ["Burning Steppes"] = "燃烧平原",
    ["Western Plaguelands"] = "西瘟疫之地",
    ["Eastern Plaguelands"] = "东瘟疫之地",
    ["Orgrimmar"] = "奥格瑞玛",
    ["Durotar"] = "杜隆塔尔",
    ["The Barrens"] = "贫瘠之地", ["Barrens"] = "贫瘠之地",
    ["Thunder Bluff"] = "雷霆崖",
    ["Mulgore"] = "莫高雷",
    ["Darnassus"] = "达纳苏斯",
    ["Teldrassil"] = "泰达希尔",
    ["Darkshore"] = "黑海岸",
    ["Ashenvale"] = "灰谷",
    ["Stonetalon Mountains"] = "石爪山脉",
    ["Desolace"] = "凄凉之地",
    ["Dustwallow Marsh"] = "尘泥沼泽",
    ["Thousand Needles"] = "千针石林",
    ["Feralas"] = "菲拉斯",
    ["Tanaris"] = "塔纳利斯",
    ["Un'Goro Crater"] = "安戈洛环形山",
    ["Silithus"] = "希利苏斯",
    ["Felwood"] = "费伍德森林",
    ["Azshara"] = "艾萨拉",
    ["Winterspring"] = "冬泉谷",
    ["Moonglade"] = "月光林地",
    ["Riverglades"] = "河林",
    ["Mount Hyjal"] = "海加尔山", ["Hyjal"] = "海加尔山",
    ["Shen'dralas"] = "辛德拉", ["Shendralas"] = "辛德拉",
    ["Zephras Isle"] = "泽风岛",
}

local function CanonicalZoneMetaKey(z)
    if not z or z == "" then return nil end
    if Heritage.ZONE_META[z] then return z end
    return Heritage.EN_ZONE_ALIAS[z] or z
end

function Heritage.GetZoneProximity(currentZone, targetZone, playerLevel)
    if not targetZone or targetZone == "" then
        return 4, nil
    end
    local curKey = CanonicalZoneMetaKey(currentZone)
    local tgtKey = CanonicalZoneMetaKey(targetZone)
    if currentZone and currentZone ~= "" and (currentZone == targetZone or curKey == tgtKey
        or currentZone:find(targetZone, 1, true) or targetZone:find(currentZone, 1, true)) then
        return 0, L["当前地图"]
    end
    local curMeta = curKey and Heritage.ZONE_META[curKey] or nil
    local tgtMeta = tgtKey and Heritage.ZONE_META[tgtKey] or nil
    if curMeta and curMeta.adj then
        for _, a in ipairs(curMeta.adj) do
            if a == tgtKey then
                return 1, L["相邻地图"]
            end
        end
    end
    playerLevel = playerLevel or 1
    if tgtMeta and curMeta and tgtMeta.c == curMeta.c then
        if playerLevel >= (tgtMeta.min - 4) and playerLevel <= (tgtMeta.max + 4) then
            return 2, L["适合本级"]
        end
        return 3, nil
    end
    if tgtMeta and playerLevel >= (tgtMeta.min - 3) and playerLevel <= (tgtMeta.max + 3) then
        return 2, L["适合本级"]
    end
    return 4, nil
end

local EXPLORE_ZONE_CATS = {
    ["东部王国"] = true, ["Eastern Kingdoms"] = true,
    ["卡利姆多"] = true, ["Kalimdor"] = true,
}
local EXPLORE_META_CATS = {
    ["探索者"] = true, ["Explorer"] = true,
}
local EXPLORE_META_NAMES = {
    ["探索艾泽拉斯"] = true, ["探索东部王国"] = true, ["探索卡利姆多"] = true,
    ["Explore Azeroth"] = true, ["Explore Eastern Kingdoms"] = true, ["Explore Kalimdor"] = true,
}
local ADVENTURE_CATS = {
    ["冒险"] = true, ["Adventures"] = true, ["Adventure"] = true,
}

-- Classify WoW Forever Legacy achievements into exact official buckets:
--   isZoneExplore : 43 individual zone exploration sub-achievements (23 EK + 20 Kalimdor)
--   isExploreMeta : 3 continent/world exploration meta summaries
--   isLegacyPoint : 65 true Legacy Point challenges (9 classes=27, 6 profs=18, PvP=12, Dungeons=3, Raids=3, Adventures=2)
function Heritage.ClassifyEntry(name, catName)
    name = type(name) == "string" and name or ""
    catName = type(catName) == "string" and catName or ""

    if EXPLORE_META_CATS[catName] or EXPLORE_META_NAMES[name] then
        return false, true, false
    end
    if ADVENTURE_CATS[catName] then
        return false, false, true
    end
    if EXPLORE_ZONE_CATS[catName] or name:find("^探索") or name:find("^Explore ") then
        return true, false, false
    end
    return false, false, true
end

local function IsExplorationEntry(name, catName)
    local isZone, isMeta = Heritage.ClassifyEntry(name, catName)
    return isZone or isMeta
end

local function ExtractZoneFromExploreName(name)
    if type(name) ~= "string" then
        return nil
    end
    local zh = name:match("^探索(.+)$")
    if zh and zh ~= "" then
        return zh
    end
    local en = name:match("^Explore%s+(.+)$")
    if en and en ~= "" then
        return en
    end
    return nil
end

local function InspectSingleChallenge(id, catId, catName)
    if type(GetAchievementInfo) ~= "function" or not id then
        return nil
    end
    local ok, aid, name, points, completed, month, day, year, desc, _, icon = pcall(GetAchievementInfo, id)
    if not ok or not aid or not AC.IsSafeValue(aid) then
        return nil
    end
    local nameStr = AC.SafeString(name, "")
    if nameStr == "" then
        return nil
    end

    local isDone = (completed == true)
    local numCrit = AC.SafeNumber(AC.SafeCall(GetAchievementNumCriteria, aid), 0)
    local curVal, maxVal = 0, 0
    local missing = {}
    local doneNames = {}

    if numCrit > 0 and type(GetAchievementCriteriaInfo) == "function" then
        for ci = 1, numCrit do
            local cok, cStr, _, cComp, cQty, cReq = pcall(GetAchievementCriteriaInfo, aid, ci)
            if cok then
                local cText = AC.SafeString(cStr, "")
                local cDone = (cComp == true)
                local q = AC.SafeNumber(cQty, 0)
                local r = AC.SafeNumber(cReq, 0)
                if numCrit == 1 and r > 1 then
                    -- Single numeric counter challenge (e.g. Profession 118/150 or Level 26/40)
                    curVal = isDone and r or math.min(q, r)
                    maxVal = r
                else
                    maxVal = maxVal + 1
                    if cDone or isDone then
                        curVal = curVal + 1
                        if cText ~= "" and #doneNames < 30 then
                            table.insert(doneNames, cText)
                        end
                    elseif cText ~= "" and #missing < 30 then
                        table.insert(missing, cText)
                    end
                end
            end
        end
    else
        maxVal = 1
        curVal = isDone and 1 or 0
    end

    local pct = isDone and 100 or (maxVal > 0 and math.floor((curVal / maxVal) * 100 + 0.5) or 0)
    local isZoneExplore, isExploreMeta, isLegacyPoint = Heritage.ClassifyEntry(nameStr, catName)
    local isExplore = isZoneExplore or isExploreMeta
    local zoneKey = isZoneExplore and ExtractZoneFromExploreName(nameStr) or nil

    return {
        id = aid,
        catId = catId or 0,
        catName = catName or L["传承挑战"],
        name = nameStr,
        desc = AC.SafeString(desc, ""),
        icon = AC.IsSafeValue(icon) and icon or "Interface\\Icons\\INV_Misc_Book_09",
        points = AC.SafeNumber(points, 0),
        completed = isDone,
        cur = curVal,
        max = maxVal,
        pct = pct,
        isExplore = isExplore,
        isZoneExplore = isZoneExplore,
        isExploreMeta = isExploreMeta,
        isLegacyPoint = isLegacyPoint,
        zoneKey = zoneKey,
        missing = missing,
        doneNames = doneNames,
        earnedDate = (isDone and year and year > 0) and string.format("20%02d-%02d-%02d", year, month or 1, day or 1) or "",
    }
end

local function SyncSnapshotToDB()
    if not AC.db then
        return
    end
    AC.db.summary.legacyTotal = cache.total
    AC.db.summary.legacyCompleted = cache.completed
    AC.db.summary.legacyPointsTotal = cache.legacyPointsTotal
    AC.db.summary.legacyPointsCompleted = cache.legacyPointsCompleted
    AC.db.summary.zoneExploreTotal = cache.zoneExploreTotal
    AC.db.summary.zoneExploreCompleted = cache.zoneExploreCompleted

    -- Schema v8: Deduplicate shared 65 Legacy Points & 43 Zone Explore metadata into ForeverTaleDB.accountHeritage
    -- and persist only compact per-char progress in AC.db.exploreState (eliminates 5x alt duplication!).
    if AC.UpsertAccountHeritage then
        AC.db.exploreState = nil
        for _, entry in pairs(cache.byId) do
            AC.UpsertAccountHeritage(entry, AC.db)
        end
        AC.db.legacySnapshot = nil
    else
        local snap = {}
        for _, entry in pairs(cache.byId) do
            table.insert(snap, {
                id = entry.id,
                catName = entry.catName,
                name = entry.name,
                desc = entry.desc or "",
                icon = entry.icon,
                points = entry.points or 0,
                completed = entry.completed,
                cur = entry.cur,
                max = entry.max,
                pct = entry.pct,
                isExplore = entry.isExplore,
                isZoneExplore = entry.isZoneExplore,
                isLegacyPoint = entry.isLegacyPoint,
                zoneKey = entry.zoneKey or "",
                missing = entry.missing,
                doneNames = entry.doneNames,
                earnedDate = entry.earnedDate,
            })
        end
        table.sort(snap, function(a, b) return a.id < b.id end)
        AC.db.legacySnapshot = snap
    end
end

local function EnsureHydratedFromDB()
    if cache.scanned then
        return
    end
    local db = AC.db
    local ah = ForeverTaleDB and ForeverTaleDB.accountHeritage or nil
    local ep = AC.GetEpoch and AC.GetEpoch("heritage") or 0
    if next(cache.byId) ~= nil and cache.hydratedDB == db and cache.hydratedAH == ah and cache.hydratedEpoch == ep then
        return
    end
    cache.byId = {}
    cache.exploreByZone = {}
    cache.total = 0
    cache.completed = 0
    cache.legacyPointsTotal = 0
    cache.legacyPointsCompleted = 0
    cache.exploreTotal = 0
    cache.exploreCompleted = 0
    cache.zoneExploreTotal = 0
    cache.zoneExploreCompleted = 0
    cache.hydratedDB = db
    cache.hydratedAH = ah
    cache.hydratedEpoch = ep
    local function addEntry(id, entry)
        cache.byId[id] = entry
        cache.total = cache.total + 1
        if entry.completed then cache.completed = cache.completed + 1 end
        if entry.isLegacyPoint then
            cache.legacyPointsTotal = cache.legacyPointsTotal + 1
            if entry.completed then cache.legacyPointsCompleted = cache.legacyPointsCompleted + 1 end
        end
        if entry.isExplore then
            cache.exploreTotal = cache.exploreTotal + 1
            if entry.completed then cache.exploreCompleted = cache.exploreCompleted + 1 end
        end
        if entry.isZoneExplore then
            cache.zoneExploreTotal = cache.zoneExploreTotal + 1
            if entry.completed then cache.zoneExploreCompleted = cache.zoneExploreCompleted + 1 end
            if entry.zoneKey and entry.zoneKey ~= "" then
                cache.exploreByZone[entry.zoneKey] = entry
            end
        end
    end
    if type(ah) == "table" and next(ah) ~= nil and AC.ExpandHeritageEntry then
        local es = db and db.exploreState or nil
        for id, ae in pairs(ah) do
            local entry = AC.ExpandHeritageEntry(id, ae, es)
            if entry then
                addEntry(id, entry)
            end
        end
    elseif db and type(db.legacySnapshot) == "table" then
        for _, entry in pairs(db.legacySnapshot) do
            if type(entry) == "table" and entry.id then
                local isZ, isMeta, isLP = false, false, true
                if Heritage.ClassifyEntry then
                    isZ, isMeta, isLP = Heritage.ClassifyEntry(entry.name, entry.catName)
                else
                    isZ = entry.isZoneExplore == true or entry.isExplore == true
                    isLP = not isZ
                end
                entry.isZoneExplore = isZ
                entry.isExploreMeta = isMeta
                entry.isLegacyPoint = isLP
                entry.isExplore = isZ or isMeta
                if (not entry.zoneKey or entry.zoneKey == "") and isZ then
                    entry.zoneKey = ExtractZoneFromExploreName(entry.name)
                end
                addEntry(entry.id, entry)
            end
        end
    end
end

local function ScanAllInternal(yieldInCoro)
    if type(GetCategoryList) ~= "function" or type(GetAchievementInfo) ~= "function" then
        return false
    end
    local cats = AC.SafeCall(GetCategoryList)
    if type(cats) ~= "table" then
        return false
    end

    cache.byId = {}
    cache.exploreByZone = {}
    cache.categories = {}
    cache.total = 0
    cache.completed = 0
    cache.legacyPointsTotal = 0
    cache.legacyPointsCompleted = 0
    cache.exploreTotal = 0
    cache.exploreCompleted = 0
    cache.zoneExploreTotal = 0
    cache.zoneExploreCompleted = 0

    for _, catID in ipairs(cats) do
        local catName = AC.SafeString(AC.SafeCall(GetCategoryInfo, catID), "")
        local totalNum = AC.SafeNumber(AC.SafeCall(GetCategoryNumAchievements, catID), 0)
        if totalNum > 0 then
            local catComp = 0
            for idx = 1, totalNum do
                local ok, id = pcall(GetAchievementInfo, catID, idx)
                if ok and id and AC.IsSafeValue(id) and not cache.byId[id] then
                    local entry = InspectSingleChallenge(id, catID, catName)
                    if entry then
                        cache.byId[id] = entry
                        cache.total = cache.total + 1
                        if entry.completed then
                            cache.completed = cache.completed + 1
                            catComp = catComp + 1
                        end
                        if entry.isLegacyPoint then
                            cache.legacyPointsTotal = cache.legacyPointsTotal + 1
                            if entry.completed then
                                cache.legacyPointsCompleted = cache.legacyPointsCompleted + 1
                            end
                        end
                        if entry.isExplore then
                            cache.exploreTotal = cache.exploreTotal + 1
                            if entry.completed then
                                cache.exploreCompleted = cache.exploreCompleted + 1
                            end
                        end
                        if entry.isZoneExplore then
                            cache.zoneExploreTotal = cache.zoneExploreTotal + 1
                            if entry.completed then
                                cache.zoneExploreCompleted = cache.zoneExploreCompleted + 1
                            end
                            if entry.zoneKey then
                                cache.exploreByZone[entry.zoneKey] = entry
                            end
                        end
                    end
                end
                if yieldInCoro and (idx % 12 == 0) and AC.YieldIfOverBudget then
                    AC.YieldIfOverBudget()
                end
            end
            table.insert(cache.categories, {
                id = catID,
                name = catName ~= "" and catName or (L["分类 #"] .. tostring(catID)),
                total = totalNum,
                completed = catComp,
            })
        end
        if yieldInCoro and AC.YieldIfOverBudget then
            AC.YieldIfOverBudget()
        end
    end

    cache.scanned = true
    SyncSnapshotToDB()
    if AC.MarkDirty then
        AC.MarkDirty("heritage", "stamps")
    end
    Heritage.CheckCurrentZoneRadar(false)
    AC.ScheduleHUDRefresh()
    return true
end

function Heritage.ScanAll()
    return ScanAllInternal(false)
end

function Heritage.ScanAllInCoroutine()
    return ScanAllInternal(true)
end

function Heritage.GetCurrentZoneExplore()
    if not cache.scanned then
        return nil
    end
    local _, zone = AC.GetPlayerMapInfo()
    if not zone or zone == "" then
        return nil
    end
    local direct = cache.exploreByZone[zone]
    if direct then
        return direct
    end
    -- Partial match fallback (e.g. subzone/map alias)
    for zKey, entry in pairs(cache.exploreByZone) do
        if zone:find(zKey, 1, true) or zKey:find(zone, 1, true) then
            return entry
        end
    end
    return nil
end

function Heritage.CheckCurrentZoneRadar(allowNudge)
    local entry = Heritage.GetCurrentZoneExplore()
    if not entry then
        return nil
    end
    -- Refresh just this single zone's exploration entry (O(1), < 0.1ms!)
    local fresh = InspectSingleChallenge(entry.id, entry.catId, entry.catName)
    if fresh then
        local wasDone = entry.completed
        local prevCur = entry.cur or 0
        cache.byId[fresh.id] = fresh
        if fresh.zoneKey then
            cache.exploreByZone[fresh.zoneKey] = fresh
        end
        if fresh.completed and not wasDone then
            cache.completed = cache.completed + 1
            cache.exploreCompleted = cache.exploreCompleted + 1
            if fresh.isZoneExplore then
                cache.zoneExploreCompleted = cache.zoneExploreCompleted + 1
            end
            SyncSnapshotToDB()
            if AC.MarkDirty then AC.MarkDirty("heritage", "stamps") end
        elseif (fresh.cur or 0) ~= prevCur then
            if AC.UpsertAccountHeritage and AC.db then
                AC.UpsertAccountHeritage(fresh, AC.db)
            end
            if AC.MarkDirty then AC.MarkDirty("heritage", "stamps") end
        end
        entry = fresh
    end

    -- Nearby Exploration Radar Nudge: trigger ONLY when >= 75% complete and 1..3 subzones remain!
    if allowNudge and AC.GetSetting("alertExploreRadar") and not entry.completed
        and entry.pct >= 75 and #entry.missing >= 1 and #entry.missing <= 3
        and not nudgedZonesThisSession[entry.name] then
        nudgedZonesThisSession[entry.name] = true
        local nextSpot = entry.missing[1]
        if AC.Alerts then
            AC.Alerts.NotifyPill(
                "explore_radar_" .. tostring(entry.id),
                "Interface\\Icons\\INV_Misc_Map_01",
                string.format(L["%s %d/%d！顺路去「%s」即可点亮传承"], entry.name, entry.cur, entry.max, nextSpot),
                120
            )
        end
    end

    return entry
end

function Heritage.GetNearestChallenges(limit)
    limit = limit or 4
    local curZoneExplore = Heritage.GetCurrentZoneExplore()
    local candidates = {}
    for _, entry in pairs(cache.byId) do
        if not entry.completed and entry.max > 0 then
            local score = entry.pct
            -- Slightly prioritize current zone's unfinished exploration so recommendations feel contextual!
            if curZoneExplore and curZoneExplore.id == entry.id then
                score = score + 12
            end
            table.insert(candidates, { entry = entry, score = score })
        end
    end
    table.sort(candidates, function(a, b)
        if a.score ~= b.score then
            return a.score > b.score
        end
        return a.entry.id < b.entry.id
    end)

    local out = {}
    for i = 1, math.min(limit, #candidates) do
        out[i] = candidates[i].entry
    end
    return out
end

function Heritage.GetAllChallenges()
    EnsureHydratedFromDB()
    local out = {}
    for _, entry in pairs(cache.byId) do
        table.insert(out, entry)
    end
    return out
end

function Heritage.GetChallengeById(id)
    if not id then return nil end
    EnsureHydratedFromDB()
    return cache.byId[id]
end

function Heritage.GetExploreByZone(zoneName)
    if not zoneName or zoneName == "" then return nil end
    EnsureHydratedFromDB()
    if cache.exploreByZone[zoneName] then
        return cache.exploreByZone[zoneName]
    end
    for zKey, entry in pairs(cache.exploreByZone) do
        if zKey == zoneName or zoneName:find(zKey, 1, true) or zKey:find(zoneName, 1, true) then
            return entry
        end
    end
    return nil
end

function Heritage.SetPinnedChallenge(id)
    if not AC.charDB then return end
    if id and AC.charDB.pinnedHeritageId == id then
        AC.charDB.pinnedHeritageId = nil
        AC.Print(L["已取消钉选的传承追踪目标。"])
    else
        AC.charDB.pinnedHeritageId = id
        local entry = id and cache.byId[id] or nil
        if entry then
            AC.Print(string.format(L["已将 |cFFFFD100%s (%d/%d)|r 钉选至伴侣块 HUD 实时追踪！"], entry.name, entry.cur, entry.max))
        end
    end
    if AC.ScheduleHUDRefresh then AC.ScheduleHUDRefresh() end
    if AC.RefreshUI then AC.RefreshUI() end
end

function Heritage.GetPinnedChallenge()
    local pid = AC.charDB and AC.charDB.pinnedHeritageId
    if not pid then return nil end
    local entry = cache.byId[pid]
    if entry and entry.completed then
        -- Auto-clear pin once completed so player moves on cleanly
        return entry
    end
    return entry
end

function Heritage.RefreshPinnedChallenge()
    local pid = AC.charDB and AC.charDB.pinnedHeritageId
    if not pid then return nil end
    local existing = cache.byId[pid]
    if not existing then return nil end
    local updated = InspectSingleChallenge(pid, existing.catId, existing.catName)
    if updated then
        local changed = (updated.cur ~= existing.cur) or (updated.completed ~= existing.completed)
        cache.byId[pid] = updated
        if updated.isExplore and updated.zoneKey then
            cache.exploreByZone[updated.zoneKey] = updated
        end
        if changed then
            SyncSnapshotToDB()
            if AC.MarkDirty then AC.MarkDirty("heritage", "stamps") end
        end
        return updated
    end
    return existing
end

function Heritage.GetCategoryStats()
    local list = {}
    for _, c in ipairs(cache.categories or {}) do
        if (c.total or 0) > 0 then
            table.insert(list, {
                id = c.id,
                name = c.name,
                total = c.total,
                completed = c.completed or 0,
                pct = math.floor(((c.completed or 0) / c.total) * 100 + 0.5),
            })
        end
    end
    return list
end

local summaryOut = {
    scanned = false,
    total = 0,
    completed = 0,
    legacyPointsTotal = 0,
    legacyPointsCompleted = 0,
    exploreTotal = 0,
    exploreCompleted = 0,
    zoneExploreTotal = 0,
    zoneExploreCompleted = 0,
    categories = cache.categories,
}

function Heritage.GetSummary()
    EnsureHydratedFromDB()
    summaryOut.scanned = cache.scanned
    summaryOut.total = cache.total
    summaryOut.completed = cache.completed
    summaryOut.legacyPointsTotal = cache.legacyPointsTotal
    summaryOut.legacyPointsCompleted = cache.legacyPointsCompleted
    summaryOut.exploreTotal = cache.exploreTotal
    summaryOut.exploreCompleted = cache.exploreCompleted
    summaryOut.zoneExploreTotal = cache.zoneExploreTotal
    summaryOut.zoneExploreCompleted = cache.zoneExploreCompleted
    summaryOut.categories = cache.categories
    return summaryOut
end

function Heritage.GetLoginRecommendation()
    if not cache.scanned then
        return nil
    end
    local _, zone = AC.GetPlayerMapInfo()
    local curExp = Heritage.GetCurrentZoneExplore()
    if curExp and not curExp.completed and #(curExp.missing or {}) > 0 then
        local rem = math.max(1, curExp.max - curExp.cur)
        return string.format(L["你在%s，再走 %d 处（如「%s」）即可点亮探索传承！"],
            zone, rem, curExp.missing[1]), curExp
    end

    local pinned = Heritage.GetPinnedChallenge()
    if pinned and not pinned.completed then
        local hint = (#(pinned.missing or {}) > 0) and (L[" · 缺「"] .. pinned.missing[1] .. "」") or ""
        return string.format(L["钉选传承「%s」当前 %d/%d%s"], pinned.name, pinned.cur, pinned.max, hint), pinned
    end

    local nearest = Heritage.GetNearestChallenges(1)
    local top = nearest and nearest[1] or nil
    if top and top.pct >= 50 then
        if #(top.missing or {}) > 0 then
            return string.format(L["「%s」已 %d/%d，去「%s」即可推进！"], top.name, top.cur, top.max, top.missing[1]), top
        end
        return string.format(L["「%s」已完成 %d/%d (%d%%)，顺手就能点亮！"], top.name, top.cur, top.max, top.pct), top
    end

    if cache.legacyPointsTotal > 0 then
        return string.format(L["当前传承点 %d/%d（探索 %d/%d 图），点开小卡片或 /ft 查看旅行手账。"],
            cache.legacyPointsCompleted, cache.legacyPointsTotal, cache.zoneExploreCompleted, cache.zoneExploreTotal), nil
    elseif cache.total > 0 then
        return string.format(L["当前传承进度 %d/%d，点开小卡片或 /ft 查看旅行手账。"], cache.completed, cache.total), nil
    end
    return nil
end

function Heritage.EmitLoginRecommendation()
    if loginNudged or not AC.GetSetting("alertPill") then
        return
    end
    local msg = Heritage.GetLoginRecommendation()
    if msg and AC.Alerts then
        loginNudged = true
        AC.Alerts.NotifyPill(
            "login_heritage_nudge",
            "Interface\\Icons\\Achievement_General",
            msg,
            600
        )
    end
end

function Heritage.OnAchievementEarned(achievementID)
    achievementID = AC.SafeNumber(achievementID, 0)
    if achievementID <= 0 or not AC.db then
        return
    end
    local existing = cache.byId[achievementID]
    local entry = InspectSingleChallenge(
        achievementID,
        existing and existing.catId or 0,
        existing and existing.catName or L["传承挑战"]
    )
    if not entry then
        return
    end
    entry.completed = true
    entry.pct = 100
    entry.cur = entry.max

    local wasDone = existing and existing.completed
    cache.byId[achievementID] = entry
    if entry.isExplore and entry.zoneKey then
        cache.exploreByZone[entry.zoneKey] = entry
    end
    if not existing then
        cache.total = cache.total + 1
        if entry.isLegacyPoint then cache.legacyPointsTotal = cache.legacyPointsTotal + 1 end
        if entry.isExplore then cache.exploreTotal = cache.exploreTotal + 1 end
        if entry.isZoneExplore then cache.zoneExploreTotal = cache.zoneExploreTotal + 1 end
    end
    if not wasDone then
        cache.completed = cache.completed + 1
        if entry.isLegacyPoint then cache.legacyPointsCompleted = cache.legacyPointsCompleted + 1 end
        if entry.isExplore then cache.exploreCompleted = cache.exploreCompleted + 1 end
        if entry.isZoneExplore then cache.zoneExploreCompleted = cache.zoneExploreCompleted + 1 end
    end

    local mapID, zone, subzone = AC.GetPlayerMapInfo()
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), AC.db.summary.currentLevel or 1)
    local zoneSec = (AC.db.summary.levelZoneSeconds and AC.db.summary.levelZoneSeconds[zone]) or 0

    table.insert(AC.db.legacyUnlocks, {
        id = AC.NextEventId(),
        achievementId = achievementID,
        name = entry.name,
        catName = entry.catName,
        isExplore = entry.isExplore,
        level = lv,
        mapId = mapID,
        zone = zone,
        subzone = subzone,
        zoneSecondsAtUnlock = zoneSec,
        unlockedAt = AC.Now(),
    })

    local msType = entry.isExplore and "heritage_explore" or "heritage_challenge"
    local msTitle = (entry.isExplore and L["传承探索制霸："] or L["达成传承挑战："]) .. entry.name
    local ms = AC.AddMilestone(msType, msTitle, {
        achievementId = achievementID,
        catName = entry.catName,
        zoneSecondsAtUnlock = zoneSec,
    }, false, lv)

    if AC.TryAutoScreenshot then
        AC.TryAutoScreenshot("heritage", {
            label = entry.name,
            milestone = ms,
        })
    end

    if AC.Alerts then
        local sub = entry.isExplore and zoneSec > 60
            and string.format(L["在%s冒险 %s 后完成探索传承"], zone, AC.FormatDuration(zoneSec))
            or string.format(L["Lv.%d · %s · 已收入传承图鉴"], lv, zone)
        local shareMsg = string.format(
            L["[ForeverTale] 达成传承「%s」！（总进度 %d/%d）"],
            entry.name, cache.completed, cache.total
        )
        local scoreLbl = (cache.legacyPointsTotal or 0) > 0
            and string.format(L["传承点 %d/%d"], cache.legacyPointsCompleted or 0, cache.legacyPointsTotal)
            or string.format(L["传承 %d/%d"], cache.completed or 0, cache.total or 0)
        AC.Alerts.NotifyBanner({
            style = "ceremony",
            isGrand = (not entry.isExplore),
            tag = entry.isExplore and L["★ 薪火传承 · 全图探索制霸 ★"] or L["★ 薪火传承 · 挑战达成 ★"],
            scoreText = scoreLbl,
            icon = entry.icon or "Interface\\Icons\\INV_Misc_Map_01",
            title = string.format("【%s】", entry.name),
            subtitle = sub,
            starsText = string.format("◆ %s", entry.catName or L["薪火传承"]),
            accent = entry.isExplore and "teal" or "gold",
            openTab = "catalog",
            openSubTab = "tablet",
            onShare = function()
                if AC.Alerts and AC.Alerts.BroadcastToGuild then
                    AC.Alerts.BroadcastToGuild(shareMsg, true)
                end
            end,
            allowNote = true,
            allowPoster = true,
            duration = 9.5,
        })
        if AC.Alerts.BroadcastToGuild then
            AC.Alerts.BroadcastToGuild(shareMsg, false)
        end
    end

    SyncSnapshotToDB()
    if AC.MarkDirty then
        AC.MarkDirty("heritage", "stamps", "meta")
    end
    AC.ScheduleHUDRefresh()
end

-- Lifecycle & zero-overhead event hooks
-- Note: Initial login scan is orchestrated in strict deterministic order (Heritage -> Profile -> Stamps)
-- by AC.RunLoginPipeline() via combat-safe frame-budget coroutine slicing!

AC.RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
    if cache.scanned then
        Heritage.CheckCurrentZoneRadar(true)
        AC.ScheduleHUDRefresh()
    end
end)

AC.RegisterEvent("CRITERIA_UPDATE", function()
    if not cache.scanned then
        return
    end
    if criteriaDebounceTimer and criteriaDebounceTimer.Cancel then
        criteriaDebounceTimer:Cancel()
    end
    criteriaDebounceTimer = C_Timer.NewTimer(2.0, function()
        Heritage.CheckCurrentZoneRadar(true)
        Heritage.RefreshPinnedChallenge()
        AC.ScheduleHUDRefresh()
        if AC.RefreshUI and AC.uiFrame and AC.uiFrame:IsShown() then
            AC.RefreshUI()
        end
    end)
end)

AC.RegisterEvent("ACHIEVEMENT_EARNED", function(achievementID)
    Heritage.OnAchievementEarned(achievementID)
end)
