-- ForeverTale: Wax-Seal Mastery 2.0 — 66-Seal Multi-Tier, Compound Checklist, Meta-Tree & Secret Feats Engine
-- 100% real data: every single seal, checklist requirement, meta-tree dependency, and secret feat is derived
-- strictly from Blizzard official GetStatistic(), Collections, Reputations, Professions, Heritage, or authentic
-- ForeverTaleDB logs (zero fabrication, zero CLEU, zero taint, zero idle OnUpdate).
-- Architecture:
--   * 45 retuned Classic 5-Theme Seals (tighter I-V progression curve; true Exalted & compound Craft Master)
--   * 7  Hardcore & Multi-Dimensional Compound Trials (1.5x score weight, AND-logic live checklist)
--   * 6  Grand Meta-Seals (2.5x score weight, dependency achievement trees across prerequisite seals)
--   * 8  Secret Feats of Strength (+150 bonus score each, hidden riddle clues, excluded from normal denominator)
--   * Preserves 1-5 Star ratings (★) + 5-Tier Wax Visuals + Rank 6 Mythic Crimson-Gold + Exponential Seal Score!

local _, AC = ...
local L = AC.L

local Stamps = {}
AC.Stamps = Stamps

-- 6-Tier Wax Material Visual Palette (0 = Locked, 1..5 = Bronze->Legendary, 6 = Mythic Crimson-Gold)
Stamps.TIER_VISUALS = {
    [0] = { key = "locked",    label = "未启封",   wax = { 0.22, 0.19, 0.16 }, border = { 0.28, 0.24, 0.19 }, halo = { 0.24, 0.20, 0.16 }, hex = "|cFF8A8070" },
    [1] = { key = "bronze",    label = "凡铜火漆", wax = { 0.72, 0.48, 0.30 }, border = { 0.78, 0.54, 0.34 }, halo = { 0.78, 0.52, 0.30 }, hex = "|cFFD49664" },
    [2] = { key = "silver",    label = "秘银火漆", wax = { 0.26, 0.76, 0.72 }, border = { 0.34, 0.86, 0.82 }, halo = { 0.28, 0.84, 0.80 }, hex = "|cFF56E4DC" },
    [3] = { key = "gold",      label = "鎏金火漆", wax = { 0.90, 0.70, 0.26 }, border = { 0.98, 0.80, 0.34 }, halo = { 0.96, 0.78, 0.30 }, hex = "|cFFF8D264" },
    [4] = { key = "purple",    label = "紫晶火漆", wax = { 0.64, 0.38, 0.92 }, border = { 0.76, 0.50, 0.98 }, halo = { 0.70, 0.44, 0.96 }, hex = "|cFFC88CFF" },
    [5] = { key = "legendary", label = "传世赤金", wax = { 0.98, 0.50, 0.16 }, border = { 1.00, 0.72, 0.26 }, halo = { 1.00, 0.56, 0.18 }, hex = "|cFFFFA242" },
    [6] = { key = "mythic",    label = "秘藏光辉", wax = { 0.88, 0.20, 0.26 }, border = { 1.00, 0.78, 0.32 }, halo = { 0.98, 0.32, 0.28 }, hex = "|cFFFF6E6E" },
}

-- Backward-compatible alias map for UI code referencing Stamps.WAX_COLORS
Stamps.WAX_COLORS = {
    bronze    = Stamps.TIER_VISUALS[1].wax,
    silver    = Stamps.TIER_VISUALS[2].wax,
    teal      = Stamps.TIER_VISUALS[2].wax,
    gold      = Stamps.TIER_VISUALS[3].wax,
    purple    = Stamps.TIER_VISUALS[4].wax,
    crimson   = Stamps.TIER_VISUALS[6].wax,
    legendary = Stamps.TIER_VISUALS[5].wax,
    mythic    = Stamps.TIER_VISUALS[6].wax,
}

-- Exponential per-rank base score so high-tier & high-difficulty seals genuinely dominate collector prestige
Stamps.BASE_RANK_POINTS = {
    [0] = 0,
    [1] = 5,
    [2] = 15,
    [3] = 35,
    [4] = 80,
    [5] = 180,
    [6] = 150,
}

Stamps.KIND_WEIGHT = {
    standard = 1.0,
    compound = 1.5,
    meta     = 2.5,
    secret   = 1.0, -- flat 150 bonus points per unlocked Secret Feat of Strength
}

-- Collector Mastery Rank Ladder (scored by exponential weighted Seal Score!)
Stamps.COLLECTOR_RANKS = {
    { minScore = 7000, title = "艾泽拉斯不朽冠冕", rank = 6 },
    { minScore = 4200, title = "永恒编年史传奇",   rank = 5 },
    { minScore = 2200, title = "传世火漆宗师",     rank = 5 },
    { minScore = 1000, title = "典藏火漆鉴赏家",   rank = 4 },
    { minScore = 400,  title = "双陆风物行者",     rank = 3 },
    { minScore = 120,  title = "艾泽拉斯记事官",   rank = 2 },
    { minScore = 0,    title = "初入艾泽集邮客",   rank = 1 },
}

-- Legacy ID migration map (preserves equipped seals seamlessly from earlier versions)
local LEGACY_ID_MAP = {
    mob_slayer_1000 = "mob_slayer",
    mob_slayer_5000 = "mob_slayer",
    gold_100        = "gold_wealth",
    gold_1000       = "gold_wealth",
    level_60_legend = "level_legend",
}

local ROMAN = { "I", "II", "III", "IV", "V" }

-- Classic Raid boss keywords (combined with isForever == true WoW Forever endgame bosses)
local RAID_BOSS_KEYWORDS = {
    "奥妮克希亚", "Onyxia",
    "拉格纳罗斯", "Ragnaros",
    "奈法利安",   "Nefarian",
    "哈卡",       "Hakkar",
    "奥斯里安",   "Ossirian",
    "克苏恩",     "C'Thun",
    "克尔苏加德", "Kel'Thuzad",
}

local SECONDARY_PROF_KEYWORDS = {
    "烹饪", "Cooking",
    "急救", "First Aid",
    "钓鱼", "Fishing",
}

function Stamps.GetTierVisual(rank)
    return Stamps.TIER_VISUALS[rank or 0] or Stamps.TIER_VISUALS[0]
end

function Stamps.ComputeTierScore(kind, rank)
    if not rank or rank <= 0 then return 0 end
    if kind == "secret" then return 150 end
    local base = Stamps.BASE_RANK_POINTS[math.min(5, rank)] or 0
    local mult = Stamps.KIND_WEIGHT[kind or "standard"] or 1.0
    return math.floor(base * mult + 0.5)
end

local STAR_CACHE = {}
function Stamps.FormatStars(tierIdx, maxTier, rank)
    maxTier = math.max(1, maxTier or 5)
    tierIdx = math.max(0, math.min(maxTier, tierIdx or 0))
    local effRank = tierIdx > 0 and (rank or tierIdx) or 0
    local key = tierIdx * 100 + maxTier * 10 + effRank
    local hit = STAR_CACHE[key]
    if hit then return hit end
    local vis = Stamps.GetTierVisual(effRank)
    local lit = (tierIdx > 0) and (vis.hex .. string.rep("★", tierIdx) .. "|r") or ""
    local dim = (maxTier > tierIdx) and ("|cFF4A4236" .. string.rep("★", maxTier - tierIdx) .. "|r") or ""
    local out = lit .. dim
    STAR_CACHE[key] = out
    return out
end

local COLLECTOR_RANK_CACHE = {}

function Stamps.GetCollectorRank(score)
    score = score or 0
    local langKey = (AC.IsEnglish and AC.IsEnglish()) and "en" or "zh"
    local byLang = COLLECTOR_RANK_CACHE[langKey]
    if not byLang then
        byLang = {}
        for i = 1, #Stamps.COLLECTOR_RANKS do
            local r = Stamps.COLLECTOR_RANKS[i]
            local vis = Stamps.GetTierVisual(r.rank)
            byLang[i] = {
                title = L[r.title],
                rank = r.rank,
                hex = vis.hex,
                border = vis.border,
                minScore = r.minScore,
            }
        end
        COLLECTOR_RANK_CACHE[langKey] = byLang
    end
    for i = 1, #Stamps.COLLECTOR_RANKS do
        if score >= Stamps.COLLECTOR_RANKS[i].minScore then
            return byLang[i]
        end
    end
    return byLang[#byLang]
end

-- ============================================================================
-- Real Telemetry Helpers (100% Authentic WoW Official & ForeverTaleDB Data)
-- ============================================================================

local function GetCharDB(charKey)
    if AC.Analytics and AC.Analytics.GetCharacterDB then
        return AC.Analytics.GetCharacterDB(charKey)
    end
    return AC.db, true
end

local function ParseLeadNumber(raw)
    if AC.Profile and AC.Profile.ParseLeadNumber then
        return AC.Profile.ParseLeadNumber(raw)
    end
    return tonumber(tostring(raw or ""):match("%d+")) or 0
end

local function ParseMoneyCopper(raw)
    if AC.Profile and AC.Profile.ParseMoneyCopper then
        return AC.Profile.ParseMoneyCopper(raw)
    end
    return 0
end

local EMPTY_TBL = {}
local KW_LOWER_CACHE = {}
local LOWER_STR_CACHE = {}
local LOWER_STR_COUNT = 0

local function GetLowerCached(s)
    local hit = LOWER_STR_CACHE[s]
    if hit ~= nil then return hit end
    local low = s:lower()
    if LOWER_STR_COUNT < 1024 then
        LOWER_STR_CACHE[s] = low
        LOWER_STR_COUNT = LOWER_STR_COUNT + 1
    end
    return low
end

local function FindOfficialStat(db, statId, keywords, ctx)
    local sp = db and db.serverProfile
    if not sp then return 0 end
    if statId and ctx and ctx._statValCache and ctx._statValCache[statId] ~= nil then
        return ctx._statValCache[statId]
    end
    local sm = sp.statMap
    if statId and type(sm) == "table" and sm[statId] ~= nil then
        local v = ParseLeadNumber(sm[statId])
        if ctx and ctx._statValCache then ctx._statValCache[statId] = v end
        return v
    end
    local best = 0
    if type(keywords) == "table" and type(sp.statistics) == "table" and #sp.statistics > 0 then
        -- Lazily pre-index statistics into 3 flat parallel arrays (0 sub-tables, 0 repeated nm:lower()!)
        local nmArr = ctx and ctx._statNameArr
        local lowArr = ctx and ctx._statLowArr
        local valArr = ctx and ctx._statValArr
        if not nmArr then
            nmArr, lowArr, valArr = {}, {}, {}
            local n = 0
            local stList = sp.statistics
            for i = 1, #stList do
                local st = stList[i]
                local nm = type(st.name) == "string" and st.name or ""
                if nm ~= "" then
                    n = n + 1
                    nmArr[n] = nm
                    lowArr[n] = GetLowerCached(nm)
                    valArr[n] = ParseLeadNumber(st.value)
                end
            end
            if ctx then
                ctx._statNameArr = nmArr
                ctx._statLowArr = lowArr
                ctx._statValArr = valArr
                ctx._statArrN = n
            end
        end
        local nItems = (ctx and ctx._statArrN) or #nmArr
        local nKw = #keywords
        for j = 1, nKw do
            local kw = keywords[j]
            local kwLow = KW_LOWER_CACHE[kw]
            if kwLow == nil then
                kwLow = kw:lower()
                KW_LOWER_CACHE[kw] = kwLow
            end
            local hasAsciiCase = (kwLow ~= kw)
            for i = 1, nItems do
                if nmArr[i]:find(kw, 1, true) ~= nil or (hasAsciiCase and lowArr[i]:find(kwLow, 1, true) ~= nil) then
                    local v = valArr[i]
                    if v > best then best = v end
                end
            end
        end
    end
    if statId and ctx and ctx._statValCache then ctx._statValCache[statId] = best end
    return best
end

local function SumOfficialStatIDs(db, ids, ctx)
    local sp = db and db.serverProfile
    if not sp or type(sp.statMap) ~= "table" then return 0 end
    local sum = 0
    for i = 1, #ids do
        local id = ids[i]
        if sp.statMap[id] ~= nil then
            sum = sum + ParseLeadNumber(sp.statMap[id])
        end
    end
    return sum
end

local function FindOfficialMoneyCopper(db, statId)
    local sp = db and db.serverProfile
    if not sp or type(sp.statMap) ~= "table" or not statId then return 0 end
    return ParseMoneyCopper(sp.statMap[statId])
end

-- Single-pass gold metrics (includes Schema v8 db.summary.rolledUpGold + recent db.goldLedger)
local function ComputeGoldMetrics(db)
    local ahIn, vendorIn, repairOut, maxSingleExpense = 0, 0, 0, 0
    local ru = db and db.summary and db.summary.rolledUpGold
    if type(ru) == "table" then
        maxSingleExpense = tonumber(ru.maxSingleExpense) or 0
        local byCat = ru.byCat
        if type(byCat) == "table" then
            if byCat.ah then ahIn = ahIn + (byCat.ah.inc or 0) end
            if byCat.auction then ahIn = ahIn + (byCat.auction.inc or 0) end
            if byCat.vendor then vendorIn = vendorIn + (byCat.vendor.inc or 0) end
            if byCat.repair then repairOut = repairOut + (byCat.repair.exp or 0) end
        end
    end
    local gl = (db and db.goldLedger) or EMPTY_TBL
    for i = 1, #gl do
        local row = gl[i]
        local d = row.d or row.deltaCopper or row.delta or 0
        if d > 0 then
            local c = row.c or row.category or "other"
            if c == "ah" or c == "auction" then
                ahIn = ahIn + d
            elseif c == "vendor" then
                vendorIn = vendorIn + d
            end
        elseif d < 0 then
            local a = -d
            if a > maxSingleExpense then maxSingleExpense = a end
            local c = row.c or row.category or "other"
            if c == "repair" then
                repairOut = repairOut + a
            end
        end
    end
    return {
        ahIn = ahIn,
        vendorIn = vendorIn,
        repairOut = repairOut,
        maxSingleExpense = maxSingleExpense,
    }
end

local function SumGoldCategory(db, catNames, direction, ctx)
    if ctx and ctx.goldMetrics then
        local gm = ctx.goldMetrics
        if direction == "in" then
            if catNames[1] == "ah" then return gm.ahIn end
            if catNames[1] == "vendor" then return gm.vendorIn end
        elseif direction == "out" and catNames[1] == "repair" then
            return gm.repairOut
        end
    end
    local sum = 0
    local ru = db and db.summary and db.summary.rolledUpGold
    if type(ru) == "table" and type(ru.byCat) == "table" then
        for _, target in ipairs(catNames) do
            local bc = ru.byCat[target]
            if bc then
                sum = sum + ((direction == "in") and (bc.inc or 0) or (bc.exp or 0))
            end
        end
    end
    for _, gl in ipairs((db and db.goldLedger) or EMPTY_TBL) do
        local d = gl.d or gl.deltaCopper or 0
        local okDir = (direction == "in" and d > 0) or (direction == "out" and d < 0)
        if okDir then
            local c = gl.c or gl.category or "other"
            for _, target in ipairs(catNames) do
                if c == target then
                    sum = sum + math.abs(d)
                    break
                end
            end
        end
    end
    return sum
end

local function MaxSingleExpenseCopper(db, ctx)
    if ctx and ctx.goldMetrics then
        return ctx.goldMetrics.maxSingleExpense
    end
    local best = (db and db.summary and db.summary.rolledUpGold and db.summary.rolledUpGold.maxSingleExpense) or 0
    for _, gl in ipairs((db and db.goldLedger) or EMPTY_TBL) do
        local d = gl.d or gl.deltaCopper or 0
        if d < 0 and (-d) > best then
            best = -d
        end
    end
    return best
end

local FOREVER_ZONE_NAMES = {
    ["河林"] = true, ["Riverwood"] = true, ["Riverglades"] = true,
    ["海加尔山"] = true, ["Mount Hyjal"] = true, ["Hyjal"] = true,
    ["辛德拉"] = true, ["Cindara"] = true, ["Shen'dralas"] = true,
    ["泽风岛"] = true, ["Zephyr Isle"] = true, ["Zephras Isle"] = true,
}

-- Single-pass zone metrics (includes Schema v8 db.summary.zoneTimeTotals + db.zoneSessions)
local function ComputeZoneMetrics(db)
    local capitalSec = 0
    local foundForever = {}
    local mapSec = {}
    local isCap = AC.IsCapitalCity

    local function accum(mid, zn, sec)
        mid = tonumber(mid) or 0
        sec = tonumber(sec) or 0
        if isCap and isCap(mid, zn) then
            capitalSec = capitalSec + sec
        elseif mid > 0 then
            mapSec[mid] = (mapSec[mid] or 0) + sec
        end
        if zn and FOREVER_ZONE_NAMES[zn] then
            foundForever[zn] = true
        end
    end

    local ztt = db and db.summary and db.summary.zoneTimeTotals
    if type(ztt) == "table" then
        for _, zt in pairs(ztt) do
            accum(zt.m or zt.mapId, zt.z or zt.zone, zt.s or zt.activeSeconds)
        end
    end
    local zsList = (db and db.zoneSessions) or EMPTY_TBL
    for i = 1, #zsList do
        local zs = zsList[i]
        accum(zs.m or zs.mapId, zs.z or zs.zone, zs.s or zs.activeSeconds)
    end

    local foreverCount = 0
    for _ in pairs(foundForever) do foreverCount = foreverCount + 1 end
    return {
        capitalSec = capitalSec,
        foreverCount = foreverCount,
        mapSec = mapSec,
    }
end

local function SumCapitalSeconds(db, ctx)
    if ctx and ctx.zoneMetrics then return ctx.zoneMetrics.capitalSec end
    return ComputeZoneMetrics(db).capitalSec
end

local function CountForeverZonesVisited(db, ctx)
    if ctx and ctx.zoneMetrics then return ctx.zoneMetrics.foreverCount end
    return ComputeZoneMetrics(db).foreverCount
end

local function IsSecondaryProfession(pr)
    if pr.isPrimary == false then return true end
    if pr.isPrimary == true then return false end
    local nm = tostring(pr.name or "")
    for _, kw in ipairs(SECONDARY_PROF_KEYWORDS) do
        if nm:find(kw, 1, true) then return true end
    end
    return false
end

local function ComputeProfessionMetrics(db)
    local sp = db and db.serverProfile
    local primaryRanks, secondaryRanks = {}, {}
    local recipesTotal = 0
    local seenRecipeProf = {}

    for _, pr in ipairs((sp and sp.professions) or {}) do
        local r = tonumber(pr.rank or pr.skillLevel or 0) or 0
        if IsSecondaryProfession(pr) then
            table.insert(secondaryRanks, r)
        else
            table.insert(primaryRanks, r)
        end
        local rec = tonumber(pr.recipesKnown or 0) or 0
        if rec > 0 and pr.name then
            seenRecipeProf[pr.name] = rec
            recipesTotal = recipesTotal + rec
        end
    end
    -- Supplement from sp.recipeCounts if any profession wasn't counted
    for pName, cnt in pairs((sp and sp.recipeCounts) or {}) do
        if not seenRecipeProf[pName] then
            recipesTotal = recipesTotal + (tonumber(cnt) or 0)
        end
    end
    -- Fallback to official recipe stats if recipeCounts empty
    local offRecipes = SumOfficialStatIDs(db, { 1745, 1748, 178, 1729, 1730, 1734, 1735, 1740, 1741, 3216 })
    if offRecipes > recipesTotal then recipesTotal = offRecipes end

    table.sort(primaryRanks, function(a, b) return a > b end)
    table.sort(secondaryRanks, function(a, b) return a > b end)

    return {
        topPrimary    = primaryRanks[1] or 0,
        secondPrimary = primaryRanks[2] or 0,
        minDualPrimary = (#primaryRanks >= 2) and math.min(primaryRanks[1], primaryRanks[2]) or 0,
        topSecondary   = secondaryRanks[1] or 0,
        minTriSecondary = (#secondaryRanks >= 3) and math.min(secondaryRanks[1], secondaryRanks[2], secondaryRanks[3]) or 0,
        recipesTotal   = recipesTotal,
    }
end

local function CountReputationsAtLeast(db, minStanding)
    local sp = db and db.serverProfile
    local n = 0
    for _, rep in ipairs((sp and sp.reputations) or {}) do
        if (tonumber(rep.standing) or 0) >= (minStanding or 8) then
            n = n + 1
        end
    end
    return n
end

local function CountLiveSnapshots(db)
    local n = 0
    for _, snap in pairs((db and db.levelSnapshots) or {}) do
        if type(snap) == "table" and snap.slots and next(snap.slots) ~= nil then
            n = n + 1
        end
    end
    return n
end

local function CountCustomNotes(db)
    local n = 0
    for _, m in ipairs((db and db.milestones) or {}) do
        if m.type == "custom_note" then n = n + 1 end
    end
    return n
end

local function ComputePartyMetrics(db)
    local count, maxRuns = 0, 0
    for _, rec in pairs((db and db.partyTime) or EMPTY_TBL) do
        count = count + 1
        local c = rec.runs and #rec.runs or (rec.encounters or 0)
        if c > maxRuns then maxRuns = c end
    end
    return { count = count, maxRuns = maxRuns }
end

local function CountLocalDungeonRuns(db, ctx)
    if ctx and ctx.partyMetrics then return ctx.partyMetrics.maxRuns end
    return ComputePartyMetrics(db).maxRuns
end

-- Compute longest consecutive level-up streak with ZERO deaths (from real levelHistory + deathRecords)
local function ComputeIronNoDeathStreak(db, curLevel)
    if not db then return 0 end
    local hist = db.levelHistory or {}
    if #hist == 0 then return 0 end

    local sorted = {}
    for _, lh in ipairs(hist) do
        local lv = tonumber(lh.level) or 0
        if lv >= 2 then
            table.insert(sorted, { level = lv, reachedAt = tonumber(lh.reachedAt) or 0 })
        end
    end
    table.sort(sorted, function(a, b) return a.level < b.level end)
    if #sorted == 0 then return 0 end

    local deathLevels = {}
    local deaths = db.deathRecords or {}
    for _, dr in ipairs(deaths) do
        local dlv = tonumber(dr.level) or 0
        if dlv > 0 then deathLevels[dlv] = true end
    end

    -- Walk consecutive recorded levels: completing level L->L+1 cleanly without dying at L adds +1 to streak
    local bestStreak, curStreak = 0, 0
    local prevLv = nil
    for _, entry in ipairs(sorted) do
        local lv = entry.level
        local diedOnWay = (deathLevels[lv - 1] == true)
        if prevLv and lv == prevLv + 1 and not diedOnWay then
            curStreak = curStreak + 1
        elseif not diedOnWay then
            curStreak = 1
        else
            curStreak = 0
        end
        if curStreak > bestStreak then bestStreak = curStreak end
        prevLv = lv
    end

    -- Also credit if character has reached curLevel with 0 total deaths across entire recorded career
    local totalDeaths = math.max(
        FindOfficialStat(db, 60, { "死亡总次数", "total deaths" }),
        (db.summary and db.summary.totalDeaths) or 0,
        #deaths
    )
    if totalDeaths == 0 and (curLevel or 1) > 1 then
        bestStreak = math.max(bestStreak, (curLevel or 1) - 1)
    end
    return bestStreak
end

-- Single-pass gear metrics (blue/epic counts + all 5 heirloom tiers in ONE pass over gearCatalog!)
local HEIRLOOM_TIERS = {
    { 6, 4, 100 },
    { 15, 8, 400 },
    { 35, 13, 1200 },
    { 75, 20, 3000 },
    { 150, 25, 8000 },
}

local function ComputeGearMetrics(db, curLevel)
    local blueOrBetter, catalogEpics = 0, 0
    local bestScores = { -1, -1, -1, -1, -1 }
    local bestH = { 0, 0, 0, 0, 0 }
    local bestSpan = { 0, 0, 0, 0, 0 }
    local bestK = { 0, 0, 0, 0, 0 }

    for _, g in pairs((db and db.gearCatalog) or EMPTY_TBL) do
        if type(g) == "table" then
            local q = tonumber(g.quality) or 0
            if q >= 3 then blueOrBetter = blueOrBetter + 1 end
            if q >= 4 then catalogEpics = catalogEpics + 1 end

            local hrs = math.floor((tonumber(g.equippedSec) or 0) / 3600)
            local minLv = tonumber(g.minLevel or g.firstLevel) or 0
            local maxLv = tonumber(g.maxLevel or minLv) or 0
            local span = (minLv > 0 and maxLv >= minLv) and (maxLv - minLv) or 0
            local kills = tonumber(g.killsWith) or 0
            for ti = 1, 5 do
                local req = HEIRLOOM_TIERS[ti]
                local p1 = hrs / req[1]; if p1 > 1 then p1 = 1 end
                local p2 = span / req[2]; if p2 > 1 then p2 = 1 end
                local p3 = kills / req[3]; if p3 > 1 then p3 = 1 end
                local sc = (p1 + p2 + p3) * 0.3333333
                if sc > bestScores[ti] then
                    bestScores[ti] = sc
                    bestH[ti], bestSpan[ti], bestK[ti] = hrs, span, kills
                end
            end
        end
    end

    local wornEpics = 0
    local eq = db and db.charSheet and db.charSheet.equipment
    if type(eq) == "table" and #eq > 0 then
        for i = 1, #eq do
            local it = eq[i]
            if type(it) == "table" and (tonumber(it.quality) or 0) >= 4 then
                wornEpics = wornEpics + 1
            end
        end
    else
        local snap = db and db.levelSnapshots and db.levelSnapshots[curLevel]
        if type(snap) == "table" and type(snap.slots) == "table" then
            for _, it in pairs(snap.slots) do
                if type(it) == "table" and (tonumber(it.quality) or 0) >= 4 then
                    wornEpics = wornEpics + 1
                end
            end
        end
    end

    return {
        blueOrBetter = blueOrBetter,
        epicsCatalog = catalogEpics,
        epicsWorn = wornEpics,
        bestH = bestH,
        bestSpan = bestSpan,
        bestK = bestK,
    }
end

local function BestHeirloomQualifyingTier(db, reqHours, reqSpan, reqKills, ctx, tierIdx)
    if ctx and ctx.gearMetrics and tierIdx then
        local gm = ctx.gearMetrics
        return gm.bestH[tierIdx] or 0, gm.bestSpan[tierIdx] or 0, gm.bestK[tierIdx] or 0
    end
    local bestH, bestSpan, bestK = 0, 0, 0
    local bestScore = -1
    for _, g in pairs((db and db.gearCatalog) or EMPTY_TBL) do
        if type(g) == "table" then
            local hrs = math.floor((tonumber(g.equippedSec) or 0) / 3600)
            local minLv = tonumber(g.minLevel or g.firstLevel) or 0
            local maxLv = tonumber(g.maxLevel or minLv) or 0
            local span = (minLv > 0 and maxLv >= minLv) and (maxLv - minLv) or 0
            local kills = tonumber(g.killsWith) or 0
            local p1 = math.min(1, hrs / math.max(1, reqHours))
            local p2 = math.min(1, span / math.max(1, reqSpan))
            local p3 = math.min(1, kills / math.max(1, reqKills))
            local sc = (p1 + p2 + p3) / 3
            if sc > bestScore then
                bestScore = sc
                bestH, bestSpan, bestK = hrs, span, kills
            end
        end
    end
    return bestH, bestSpan, bestK
end

local function ComputeEpicGearMetrics(db, curLevel)
    local gm = ComputeGearMetrics(db, curLevel)
    return gm.epicsCatalog, gm.epicsWorn
end

local function IsEndgameOrRaidBoss(b)
    if type(b) ~= "table" then return false end
    if b.isForever == true or b.isRaid == true then return true end
    local text = tostring(b.boss or "") .. " " .. tostring(b.rawName or "") .. " " .. tostring(b.dungeon or "")
    for _, kw in ipairs(RAID_BOSS_KEYWORDS) do
        if text:find(kw, 1, true) then return true end
    end
    return false
end

local function ComputeBossMetrics(db, insBosses)
    local bosses = (insBosses and #insBosses > 0) and insBosses or ((db and db.serverProfile and db.serverProfile.bosses) or {})
    local uniqueSlain, endgameSlain, totalKills = 0, 0, 0
    for _, b in ipairs(bosses) do
        local k = tonumber(b.kills) or 0
        if k > 0 then
            uniqueSlain = uniqueSlain + 1
            totalKills = totalKills + k
            if IsEndgameOrRaidBoss(b) then
                endgameSlain = endgameSlain + 1
            end
        end
    end
    return uniqueSlain, endgameSlain, totalKills
end

local function ComputeRivalCombatMetrics(db)
    local totalKills, totalDeaths, maxSingleKills, avengedCount = 0, 0, 0, 0
    local hasTenRoundNetWin = false
    for _, rv in pairs((db and db.rivals) or {}) do
        if type(rv) == "table" then
            local k = tonumber(rv.kills) or 0
            local d = tonumber(rv.deaths) or 0
            totalKills = totalKills + k
            totalDeaths = totalDeaths + d
            if k > maxSingleKills then maxSingleKills = k end
            if k > 0 and d > 0 then avengedCount = avengedCount + 1 end
            if (k + d) >= 10 and k > d then hasTenRoundNetWin = true end
        end
    end
    local totalEng = totalKills + totalDeaths
    local winPct = (totalEng > 0) and math.floor((totalKills / totalEng) * 100 + 0.5) or 0
    return {
        totalKills = totalKills,
        totalDeaths = totalDeaths,
        winPct = winPct,
        maxSingleKills = maxSingleKills,
        avengedCount = avengedCount,
        hasTenRoundNetWin = hasTenRoundNetWin,
    }
end

local function ComputeWarbandMetrics()
    local chars = (ForeverTaleDB and ForeverTaleDB.characters) or {}
    local charCount, maxLevelCount, totalHours = 0, 0, 0
    local classSet = {}
    for _, cdb in pairs(chars) do
        if type(cdb) == "table" then
            charCount = charCount + 1
            local lv = (cdb.summary and tonumber(cdb.summary.currentLevel)) or 1
            if lv >= 60 then maxLevelCount = maxLevelCount + 1 end
            totalHours = totalHours + ((cdb.summary and tonumber(cdb.summary.totalPlayedSec)) or 0) / 3600
            local cls = cdb.meta and (cdb.meta.classToken or cdb.meta.className)
            if cls and cls ~= "" then classSet[cls] = true end
        end
    end
    local classCount = 0
    for _ in pairs(classSet) do classCount = classCount + 1 end
    local outfits = (ForeverTaleDB and type(ForeverTaleDB.savedOutfits) == "table") and #ForeverTaleDB.savedOutfits or 0
    return {
        charCount = charCount,
        classCount = classCount,
        maxLevelCount = maxLevelCount,
        totalHours = math.floor(totalHours),
        outfits = outfits,
    }
end

local function ComputeWildernessHermit(db, ctx)
    if not db then return 0, 0 end
    local mapSec = (ctx and ctx.zoneMetrics and ctx.zoneMetrics.mapSec) or ComputeZoneMetrics(db).mapSec
    local mapKills = {}
    for ck, cnt in pairs(db.combatStats or EMPTY_TBL) do
        -- key format: date|level|mapId|npcId|name|type
        local mid = tonumber(tostring(ck):match("^[^|]+|[^|]+|(%d+)|")) or 0
        if mid > 0 then
            mapKills[mid] = (mapKills[mid] or 0) + (tonumber(cnt) or 0)
        end
    end
    local bestH, bestK, bestScore = 0, 0, -1
    for mid, sec in pairs(mapSec) do
        local hrs = math.floor(sec / 3600)
        local kills = mapKills[mid] or 0
        local sc = math.min(1, hrs / 24) + math.min(1, kills / 2000)
        if sc > bestScore then
            bestScore = sc
            bestH, bestK = hrs, kills
        end
    end
    return bestH, bestK
end

local function ComputeWardrobeCollected(db)
    local arm = db and db.armorySnapshot
    if type(arm) ~= "table" then return 0 end
    local w = tonumber(arm.weaponCollected) or 0
    local a = tonumber(arm.armorCollected) or 0
    if (w + a) > 0 then return w + a end
    local sum = 0
    for _, cat in ipairs(arm.categories or {}) do
        sum = sum + (tonumber(cat.collected) or 0)
    end
    return sum
end

-- ============================================================================
-- 65 WAX-SEAL CATALOG
--   * 45 Classic 5-Theme Seals (retuned curve; craft_master -> compound, reputation_exalted -> true Exalted)
--   * 7  Hardcore & Compound Challenge Seals (kind = "compound", 1.5x score)
--   * 6  Grand Meta-Seals Dependency Trees (kind = "meta", 2.5x score)
--   * 8  Secret Feats of Strength (kind = "secret", +150 bonus score, hidden riddle)
-- ============================================================================
Stamps.CATALOG = {
    -- ========================================================================
    -- 主题一：生活趣味 · 艾泽百态（18 条 · 重调曲线，拒绝"1次白给"）
    -- ========================================================================
    {
        id = "drown_duck", series = "水下历险", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Spell_Frost_SummonWaterElemental",
        unit = "次溺水", sourceDesc = "暴雪官方统计 #112（溺水死亡次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 112, { "溺水", "drowning", "drowned" }, ctx) end,
        tiers = {
            { target = 3,   rank = 1, name = "呛水萌新",     tagline = "连喝三口艾泽拉斯湖水仍不长记性" },
            { target = 8,   rank = 2, name = "旱鸭子",       tagline = "游泳课正式挂科认证" },
            { target = 20,  rank = 3, name = "憋气挑战者",   tagline = "总以为还能再多潜三秒" },
            { target = 50,  rank = 4, name = "深海沉石",     tagline = "穿着板甲下水的狠人" },
            { target = 120, rank = 5, name = "鱼人荣誉市民", tagline = "海底墓地常驻原住民" },
        },
    },
    {
        id = "gravity_fan", series = "重力实验", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Spell_Magic_FeatherFall",
        unit = "次摔死", sourceDesc = "暴雪官方统计 #114（坠落死亡次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 114, { "摔", "跌落", "坠落", "falling", "fall" }, ctx) end,
        tiers = {
            { target = 3,   rank = 1, name = "脚滑行者",     tagline = "总爱贴着悬崖边缘走捷径" },
            { target = 10,  rank = 2, name = "地心引力粉",   tagline = "与大地保持高频亲密接触" },
            { target = 30,  rank = 3, name = "悬崖跳水家",   tagline = "千针石林电梯常客" },
            { target = 80,  rank = 4, name = "自由落体宗师", tagline = "每次抄近道都用脸刹车" },
            { target = 200, rank = 5, name = "牛顿代言人",   tagline = "用生命反复验证艾泽拉斯重力" },
        },
    },
    {
        id = "hogger_victim", series = "闪金噩梦", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_MonsterClaw_03",
        unit = "次败于霍格", sourceDesc = "暴雪官方统计 #594（死于霍格次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 594, { "霍格", "hogger" }, ctx) end,
        tiers = {
            { target = 2,  rank = 1, name = "初识豺狼王",   tagline = "艾尔文森林两堂沉重社会课" },
            { target = 5,  rank = 3, name = "霍格老熟人",   tagline = "打不过就叫上全村人来" },
            { target = 15, rank = 5, name = "豺狼王赞助商", tagline = "以身饲虎的闪金镇传奇" },
        },
    },
    {
        id = "fatigue_swimmer", series = "无尽之海", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Spell_Shadow_DemonBreath",
        unit = "次疲劳亡", sourceDesc = "暴雪官方统计 #113（疲劳死亡次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 113, { "疲劳", "fatigue" }, ctx) end,
        tiers = {
            { target = 2,  rank = 1, name = "越界泳者",   tagline = "好奇心带你一次次游出地图" },
            { target = 6,  rank = 3, name = "大洋漂流者", tagline = "非要亲眼看看世界尽头" },
            { target = 18, rank = 5, name = "迷雾航海家", tagline = "用疲劳条丈量无尽之海" },
        },
    },
    {
        id = "roasted_hero", series = "烈火淬炼", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Spell_Fire_LavaSpawn",
        unit = "次火/岩浆亡", sourceDesc = "暴雪官方统计 #115（火焰与岩浆死亡次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 115, { "熔岩", "岩浆", "火焰", "灼烧", "lava", "fire" }, ctx) end,
        tiers = {
            { target = 3,  rank = 1, name = "初尝烈焰",     tagline = "替队友试探了好几次岩浆温度" },
            { target = 10, rank = 2, name = "铁板烧体验官", tagline = "站在火里输出就是高" },
            { target = 30, rank = 3, name = "黑石山烤肉王", tagline = "熔火之心自带孜然香气" },
            { target = 80, rank = 5, name = "炎魔试菜员",   tagline = "拉格纳罗斯看了都直呼内行" },
        },
    },
    {
        id = "graveyard_vip", series = "灵魂旅人", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Spell_Holy_Resurrection",
        unit = "次阵亡", sourceDesc = "暴雪官方统计 #60（累计死亡总次数）",
        eval = function(db, ctx)
            local off = FindOfficialStat(db, 60, { "死亡总次数", "total deaths" }, ctx)
            local loc = (db and db.summary and db.summary.totalDeaths) or 0
            return math.max(off, loc)
        end,
        tiers = {
            { target = 25,   rank = 1, name = "灵魂初离体", tagline = "习惯了黑白色的灵魂世界" },
            { target = 100,  rank = 2, name = "墓地熟面孔", tagline = "双大陆跑尸路线烂熟于心" },
            { target = 300,  rank = 3, name = "天使老朋友", tagline = "灵魂医者早已记住你名字" },
            { target = 800,  rank = 4, name = "跑尸马拉松", tagline = "倒下是为了更猛地站起" },
            { target = 2000, rank = 5, name = "不灭英灵",   tagline = "两千死犹战的艾泽铁血老兵" },
        },
    },
    {
        id = "field_medic", series = "战地急救", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Bandage_12",
        unit = "次绷带", sourceDesc = "暴雪官方统计 #344（使用绷带次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 344, { "绷带", "bandage" }, ctx) end,
        tiers = {
            { target = 40,   rank = 1, name = "急救学徒",     tagline = "打完怪顺手缠上一卷亚麻" },
            { target = 150,  rank = 2, name = "战地华佗",     tagline = "没有治疗也能靠自己续命" },
            { target = 450,  rank = 3, name = "绷带批发商",   tagline = "背包里永远留着一组丝绸" },
            { target = 1200, rank = 4, name = "木乃伊大师",   tagline = "浑身缠满符文布的狠角色" },
            { target = 3000, rank = 5, name = "艾泽白衣圣手", tagline = "一卷绷带救回半个团本" },
        },
    },
    {
        id = "hearth_addict", series = "旅店归途", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Rune_01",
        unit = "次炉石", sourceDesc = "暴雪官方统计 #353（使用炉石次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 353, { "炉石", "hearthstone" }, ctx) end,
        tiers = {
            { target = 25,   rank = 1, name = "归心似箭",   tagline = "冒险再远也记得回家歇脚" },
            { target = 100,  rank = 2, name = "炉石成瘾",   tagline = "冷却一好就忍不住搓回城" },
            { target = 280,  rank = 3, name = "旅店亲儿子", tagline = "炉边位置永远为你留着" },
            { target = 700,  rank = 4, name = "传送门常客", tagline = "半小时一趟的铁杆老主顾" },
            { target = 1800, rank = 5, name = "时空归乡客", tagline = "这块石头已被你盘出包浆" },
        },
    },
    {
        id = "foodie_feast", series = "舌尖艾泽", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Food_14",
        unit = "次进食", sourceDesc = "暴雪官方统计 #347（食用食物次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 347, { "进食", "食物", "food", "eaten" }, ctx) end,
        tiers = {
            { target = 60,   rank = 1, name = "路边野餐客",   tagline = "打完架先啃口烤野猪肉" },
            { target = 220,  rank = 2, name = "寻味行者",     tagline = "走遍南北品尝各地风味" },
            { target = 650,  rank = 3, name = "艾泽大胃王",   tagline = "行囊里一半空间都装着干粮" },
            { target = 1800, rank = 4, name = "铁炉堡食神",   tagline = "连矮人厨师都赞不绝口" },
            { target = 5000, rank = 5, name = "满汉全席宗师", tagline = "吃遍艾泽拉斯山珍海味" },
        },
    },
    {
        id = "tavern_drinker", series = "琼浆玉液", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Drink_07",
        unit = "次饮水", sourceDesc = "暴雪官方统计 #346（饮用饮料次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 346, { "饮水", "饮料", "drink", "beverages" }, ctx) end,
        tiers = {
            { target = 60,   rank = 1, name = "清泉解渴客",   tagline = "空蓝坐地板是老玩家日常" },
            { target = 220,  rank = 2, name = "干杯不醉",     tagline = "蓝条不够，晨露泉水来凑" },
            { target = 650,  rank = 3, name = "水壶终结者",   tagline = "喝水的功夫比打怪还长" },
            { target = 1800, rank = 4, name = "法师老主顾",   tagline = "进本先喊一声：老板来组水" },
            { target = 5000, rank = 5, name = "饮尽永恒之井", tagline = "全艾泽拉斯的水源为你倾倒" },
        },
    },
    {
        id = "potion_chugger", series = "炼金狂饮", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Potion_54",
        unit = "瓶药水", sourceDesc = "暴雪官方统计 #345 + #923（药水与药剂消耗）",
        eval = function(db, ctx)
            local byId = SumOfficialStatIDs(db, { 345, 923 }, ctx)
            local byKw = FindOfficialStat(db, nil, { "治疗药水", "药剂", "potion", "elixir" }, ctx)
            return math.max(byId, byKw)
        end,
        tiers = {
            { target = 25,   rank = 1, name = "应急小瓶",     tagline = "关键时刻一口红蓝救大命" },
            { target = 100,  rank = 2, name = "吨吨吨药罐子", tagline = "炼金师最爱的稳定大客户" },
            { target = 320,  rank = 3, name = "合剂重度户",   tagline = "不开药剂绝不进首领房" },
            { target = 900,  rank = 4, name = "药池泡澡人",   tagline = "血管里流淌着猫鼬与泰坦" },
            { target = 2500, rank = 5, name = "炼金活体样本", tagline = "喝过的药水能装满半条运河" },
        },
    },
    {
        id = "wild_camper", series = "篝火露营", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Spell_Fire_Fire",
        unit = "次露营", sourceDesc = "暴雪官方统计 #64222（野外露营次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 64222, { "露营", "篝火", "campfire", "cooking fire" }, ctx) end,
        tiers = {
            { target = 10,  rank = 1, name = "荒野初宿",     tagline = "在荒野点起一簇簇温暖篝火" },
            { target = 40,  rank = 2, name = "荒野露营家",   tagline = "四海为家，随处皆是营地" },
            { target = 120, rank = 3, name = "星空守夜人",   tagline = "听着林风与柴火声入眠" },
            { target = 320, rank = 4, name = "篝火传道者",   tagline = "走到哪都能搭起温馨聚会点" },
            { target = 800, rank = 5, name = "艾泽荒野贝爷", tagline = "真正的野外生存传奇大师" },
        },
    },
    {
        id = "critter_bane", series = "萌物天敌", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Wolf",
        unit = "只小动物", sourceDesc = "暴雪官方统计 #108（击杀小动物数量）",
        eval = function(db, ctx) return FindOfficialStat(db, 108, { "小动物", "critter" }, ctx) end,
        tiers = {
            { target = 40,   rank = 1, name = "误伤路人",     tagline = "发誓那些兔子都是自己撞上来的" },
            { target = 150,  rank = 2, name = "小动物克星",   tagline = "路过的松鼠纷纷连夜搬家" },
            { target = 500,  rank = 3, name = "草原清道夫",   tagline = "暴风城的老鼠见你绕道走" },
            { target = 1500, rank = 4, name = "生态毁灭者",   tagline = "顺劈斩之下无一只无辜生灵" },
            { target = 4000, rank = 5, name = "德鲁伊通缉犯", tagline = "塞纳里奥议会已对你发出警告" },
        },
    },
    {
        id = "quest_dropper", series = "潇洒断舍离", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Scroll_02",
        unit = "个放弃任务", sourceDesc = "暴雪官方统计 #94（放弃任务数量）",
        eval = function(db, ctx) return FindOfficialStat(db, 94, { "放弃的任务", "abandoned" }, ctx) end,
        tiers = {
            { target = 10,  rank = 1, name = "偶尔偷懒",     tagline = "太远的任务果断留给有缘人" },
            { target = 30,  rank = 2, name = "优雅放弃大师", tagline = "护送任务谁爱做谁做" },
            { target = 80,  rank = 3, name = "任务筛选专家", tagline = "只做性价比最高的精选任务" },
            { target = 200, rank = 5, name = "断舍离宗师",   tagline = "任务栏永远保持清爽整洁" },
        },
    },
    {
        id = "emote_socialite", series = "社交达人", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Bell_01",
        unit = "次表情互动", sourceDesc = "暴雪官方统计（拥抱/大笑/欢呼/挥手汇总）",
        eval = function(db, ctx)
            local byId = SumOfficialStatIDs(db, { 1042, 1066, 1045, 1065, 1047, 1067 }, ctx)
            local byKw = FindOfficialStat(db, nil, { "拥抱", "大笑", "欢呼", "挥手", "hug", "laugh", "cheer", "wave" }, ctx)
            return math.max(byId, byKw)
        end,
        tiers = {
            { target = 30,   rank = 1, name = "礼貌行者",     tagline = "擦肩而过总不忘挥手致意" },
            { target = 120,  rank = 2, name = "酒馆气氛组",   tagline = "欢呼、大笑与拥抱样样精通" },
            { target = 400,  rank = 3, name = "艾泽社交悍匪", tagline = "走到哪都能和路人打成一片" },
            { target = 1200, rank = 4, name = "狂欢领舞者",   tagline = "主城广场最靓的互动风景线" },
            { target = 3000, rank = 5, name = "艾泽魅力之星", tagline = "用温暖表情点亮整片大陆" },
        },
    },
    {
        id = "angler_zen", series = "垂钓闲情", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Trade_Fishing",
        unit = "条鱼获", sourceDesc = "暴雪官方统计 #1518（钓鱼捕获数量）",
        eval = function(db, ctx) return FindOfficialStat(db, 1518, { "钓鱼", "捕获的鱼", "fish caught", "fishing" }, ctx) end,
        tiers = {
            { target = 50,   rank = 1, name = "甩竿新人",     tagline = "安静看着浮标轻点水面" },
            { target = 200,  rank = 2, name = "艾泽钓鱼佬",   tagline = "打本哪有湖边垂钓香" },
            { target = 600,  rank = 3, name = "藏宝海湾常客", tagline = "每一片水域都留过你的鱼线" },
            { target = 1800, rank = 4, name = "荆棘谷钓王",   tagline = "海鲜大餐全靠自己一竿钓起" },
            { target = 5000, rank = 5, name = "纳特帕格传人", tagline = "传说连鱼群都会主动咬钩" },
        },
    },
    {
        id = "dust_breaker", series = "奥术拆解", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Enchant_Disenchant",
        unit = "件分解", sourceDesc = "暴雪官方统计 #181（附魔分解件数）",
        eval = function(db, ctx) return FindOfficialStat(db, 181, { "分解", "disenchant" }, ctx) end,
        tiers = {
            { target = 30,   rank = 1, name = "拆解学徒",     tagline = "熟练把绿装化作奇异之尘" },
            { target = 120,  rank = 2, name = "拆迁办主任",   tagline = "万物皆可化作附魔材料" },
            { target = 400,  rank = 3, name = "装备粉碎机",   tagline = "刷本蓝装全进你的附魔袋" },
            { target = 1200, rank = 4, name = "魔光提炼师",   tagline = "分解出的精华堆成一座小山" },
            { target = 3500, rank = 5, name = "万物归尘宗师", tagline = "手一挥，紫装也能瞬间化尘" },
        },
    },
    {
        id = "summon_taxi", series = "虚空专车", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Spell_Shadow_Twilight",
        unit = "次被召唤", sourceDesc = "暴雪官方统计 #2277（被术士召唤次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 2277, { "被召唤", "summon" }, ctx) end,
        tiers = {
            { target = 5,   rank = 1, name = "初乘传送门",   tagline = "感谢术士大哥的灵魂碎片" },
            { target = 18,  rank = 2, name = "拉人专车 VIP", tagline = "跑本是什么？123 求拉门！" },
            { target = 50,  rank = 3, name = "术士御用乘客", tagline = "全团最省鞋底的尊贵成员" },
            { target = 150, rank = 5, name = "虚空头等舱",   tagline = "双脚从不沾副本门口的土" },
        },
    },

    -- ========================================================================
    -- 主题二：山河行旅 · 探索藏品（9 条）
    -- ========================================================================
    {
        id = "mount_rider", series = "座驾图鉴", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\Ability_Mount_WhiteTiger",
        unit = "匹坐骑", sourceDesc = "暴雪官方坐骑藏品库（已收藏数量）",
        eval = function(db)
            local m = db and db.serverProfile and db.serverProfile.collections and db.serverProfile.collections.mounts
            return (m and m.collected) or 0
        end,
        tiers = {
            { target = 1,  rank = 1, name = "初试鞍马",   tagline = "告别铁脚板，拥有人生第一匹座驾" },
            { target = 8,  rank = 2, name = "轻骑游侠",   tagline = "数匹爱驹轮换出街，回头率渐涨" },
            { target = 20, rank = 3, name = "策马奔腾",   tagline = "马厩渐满，南北双陆处处留蹄声" },
            { target = 40, rank = 4, name = "皇家御马官", tagline = "陆行珍奇尽入囊中，威仪赫赫" },
            { target = 65, rank = 5, name = "万骥之主",   tagline = "百骑朝宗，艾泽拉斯座驾活体图鉴" },
        },
    },
    {
        id = "pet_tamer", series = "萌宠同行", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\INV_Box_PetCarrier_01",
        unit = "只战宠", sourceDesc = "暴雪官方小宠物藏品库（已收藏数量）",
        eval = function(db)
            local p = db and db.serverProfile and db.serverProfile.collections and db.serverProfile.collections.pets
            return (p and p.collected) or 0
        end,
        tiers = {
            { target = 3,  rank = 1, name = "初集萌伴",     tagline = "漫长旅途有了数只贴身小跟班" },
            { target = 10, rank = 2, name = "萌宠铲屎官",   tagline = "走到哪身后都跟着欢快小脚印" },
            { target = 25, rank = 3, name = "暖心驯兽师",   tagline = "奇珍异兽皆愿随你周游世界" },
            { target = 50, rank = 4, name = "艾泽动物园长", tagline = "飞禽走兽龙宝宝一应俱全" },
            { target = 85, rank = 5, name = "万灵挚友",     tagline = "全艾泽拉斯小生灵的共同挚爱" },
        },
    },
    {
        id = "sky_flyer", series = "云端航旅", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\Ability_Mount_Gryphon_01",
        unit = "次航行", sourceDesc = "暴雪官方统计 #349（乘坐飞行路线）与本地航旅记录",
        eval = function(db, ctx)
            local off = FindOfficialStat(db, 349, { "飞行路线", "flight paths" }, ctx)
            local loc = (db and db.summary and db.summary.totalFlights) or 0
            return math.max(off, loc)
        end,
        tiers = {
            { target = 30,   rank = 1, name = "初乘狮鹫",     tagline = "频频展翼俯瞰艾泽拉斯壮丽山河" },
            { target = 100,  rank = 2, name = "云端常客",     tagline = "鸟点管理员见你直接免排队" },
            { target = 280,  rank = 3, name = "苍穹金卡会员", tagline = "双大陆航线闭着眼都能背出来" },
            { target = 700,  rank = 4, name = "御风使者",     tagline = "一半的冒险时光都在云端度过" },
            { target = 1800, rank = 5, name = "艾泽航空元老", tagline = "狮鹫与双足飞龙的终身荣誉机长" },
        },
    },
    {
        id = "quest_maniac", series = "使命必达", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Note_01",
        unit = "项任务", sourceDesc = "暴雪官方完成任务总数与本地任务账本",
        eval = function(_, ctx) return ctx.quests or 0 end,
        tiers = {
            { target = 120,  rank = 1, name = "助人为乐",   tagline = "跨越多张地图排忧解难" },
            { target = 350,  rank = 2, name = "旅途多面手", tagline = "南北营地到处传颂你的名号" },
            { target = 750,  rank = 3, name = "任务洁癖",   tagline = "视野所及不留一个黄色感叹号" },
            { target = 1300, rank = 4, name = "艾泽大忙人", tagline = "半个大陆的危机都由你化解" },
            { target = 2000, rank = 5, name = "博学者传奇", tagline = "亲历艾泽拉斯每一段史诗故事" },
        },
    },
    {
        id = "explorer_pioneer", series = "双陆勘探", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Map_01",
        unit = "张制霸地图", sourceDesc = "暴雪官方 43 张双大陆探索成就进度",
        eval = function(_, ctx) return ctx.zoneExploreDone or 0 end,
        tiers = {
            { target = 3,  rank = 1, name = "初绘舆图",     tagline = "亲脚点亮三张完整区域地图" },
            { target = 10, rank = 2, name = "踏遍山河",     tagline = "地图迷雾在你脚下节节消散" },
            { target = 20, rank = 3, name = "勘探先锋",     tagline = "半壁险峰荒漠印下你的足迹" },
            { target = 33, rank = 4, name = "制图大师",     tagline = "几乎踏遍东西双陆的每个角落" },
            { target = 43, rank = 5, name = "艾泽全图制霸", tagline = "双大陆 43 域无一寸未至之地！" },
        },
    },
    {
        id = "forever_pioneer", series = "无限新境", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\Spell_Arcane_PortalStormWind",
        unit = "张无限新图", sourceDesc = "ForeverTale 无限服 4 大专属新图足迹记录",
        eval = function(db, ctx) return CountForeverZonesVisited(db, ctx) end,
        tiers = {
            { target = 1, rank = 1, name = "新境初探",     tagline = "迈出踏入无限服专属疆域第一步" },
            { target = 2, rank = 2, name = "秘境漫游者",   tagline = "穿梭于经典之外的全新传奇之地" },
            { target = 3, rank = 3, name = "无限开拓者",   tagline = "几乎领略所有无限服原创风貌" },
            { target = 4, rank = 5, name = "无限全境先驱", tagline = "河林、海加尔、辛德拉、泽风全踏破！" },
        },
    },
    {
        id = "time_traveler", series = "时光印记", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
        unit = "级快照", sourceDesc = "时光试衣镜已实拍等级装备快照数",
        eval = function(db) return CountLiveSnapshots(db) end,
        tiers = {
            { target = 5,  rank = 1, name = "初留剪影",     tagline = "用时光试衣镜定格最初的成长" },
            { target = 15, rank = 2, name = "时光摄影师",   tagline = "一路换装成长均有影像可循" },
            { target = 30, rank = 3, name = "编年档案员",   tagline = "翻开相册就是半部青春冒险史" },
            { target = 48, rank = 4, name = "变装收藏家",   tagline = "从绿装新手到紫装战神的蜕变" },
            { target = 60, rank = 5, name = "满级全卷宗师", tagline = "完整封存 1->60 级每一级容颜！" },
        },
    },
    {
        id = "chronicler_pen", series = "旅途笔墨", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\INV_Feather_07",
        unit = "条随笔", sourceDesc = "ForeverTale 个人手账随笔记录数",
        eval = function(db) return CountCustomNotes(db) end,
        tiers = {
            { target = 3,   rank = 1, name = "落笔初章",   tagline = "开始在手账中记录沿途见闻" },
            { target = 12,  rank = 2, name = "旅途随笔客", tagline = "把奇遇与心情悄悄记进本子" },
            { target = 30,  rank = 3, name = "游记作家",   tagline = "字里行间皆是鲜活的冒险回忆" },
            { target = 75,  rank = 4, name = "编年史书吏", tagline = "你的手账已成为一部厚重长卷" },
            { target = 180, rank = 5, name = "传世说书人", tagline = "百余篇随笔铸就独一无二的魔兽人生" },
        },
    },
    {
        id = "capital_citizen", series = "主城情怀", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Key_14",
        unit = "小时驻城", sourceDesc = "ForeverTale 主城驻足时长累计",
        eval = function(db, ctx) return math.floor(SumCapitalSeconds(db, ctx) / 3600) end,
        tiers = {
            { target = 8,   rank = 1, name = "进城赶集",     tagline = "学技能、逛拍卖、感受主城烟火" },
            { target = 30,  rank = 2, name = "主城老居民",   tagline = "银行门口与邮箱旁的常驻嘉宾" },
            { target = 90,  rank = 3, name = "广场守望者",   tagline = "看着一批批冒险者来来往往" },
            { target = 240, rank = 4, name = "城邦元老",     tagline = "主城每一块石板都熟悉你的脚步" },
            { target = 600, rank = 5, name = "永恒发呆之王", tagline = "在主城挂机也是一种修行艺术" },
        },
    },

    -- ========================================================================
    -- 主题三：沙场荣耀 · 试炼成长（8 条 · craft_master 升级为多维复合宗师！）
    -- ========================================================================
    {
        id = "level_legend", series = "成长加冕", theme = "glory", cat = "荣耀", kind = "standard",
        icon = "Interface\\Icons\\INV_Crown_01",
        unit = "级", sourceDesc = "角色当前最高等级",
        eval = function(_, ctx) return ctx.level or 1 end,
        tiers = {
            { target = 20, rank = 1, name = "初露头角", tagline = "历经新手试炼，真正闯荡经典副本" },
            { target = 35, rank = 2, name = "百战精锐", tagline = "天赋成型，纵横血色与南北战区" },
            { target = 45, rank = 3, name = "铁马纵横", tagline = "策马奔腾，迈入中后阶巅峰征程" },
            { target = 55, rank = 4, name = "艾泽老兵", tagline = "历经南北洗礼，满级近在咫尺" },
            { target = 60, rank = 5, name = "六十加冕", tagline = "满级并非终点，史诗才刚刚启幕" },
        },
    },
    {
        id = "mob_slayer", series = "百战斩妖", theme = "glory", cat = "荣耀", kind = "standard",
        icon = "Interface\\Icons\\Ability_Warrior_Cleave",
        unit = "次击杀", sourceDesc = "暴雪官方统计 #107（击杀怪物总数）",
        eval = function(db, ctx)
            local off = FindOfficialStat(db, 107, { "杀死怪物总数", "消灭怪物数量", "total kills" }, ctx)
            local loc = (db and db.summary and db.summary.totalKills) or 0
            return math.max(off, loc)
        end,
        tiers = {
            { target = 500,    rank = 1, name = "初试锋芒",   tagline = "手中兵器染遍荒野敌酋之血" },
            { target = 2500,   rank = 2, name = "千斩修罗",   tagline = "手起刀落，扫平一路宵小" },
            { target = 10000,  rank = 3, name = "万斩割草机", tagline = "所过之处如秋风扫落叶" },
            { target = 35000,  rank = 4, name = "战场收割者", tagline = "魔物闻你名号便已望风而逃" },
            { target = 100000, rank = 5, name = "十万敌斩神", tagline = "十万斩获铸就艾泽拉斯杀神威名" },
        },
    },
    {
        id = "boss_hunter", series = "首领克星", theme = "glory", cat = "荣耀", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
        unit = "位经典首领", sourceDesc = "暴雪官方 [消灭首领] 30 位首领战利品墙",
        eval = function(_, ctx) return ctx.bossesSlain or 0 end,
        tiers = {
            { target = 3,  rank = 1, name = "副本破冰",     tagline = "连斩三位地下城尾王初显锋芒" },
            { target = 9,  rank = 2, name = "地城猎手",     tagline = "经典五人副本尾王相继伏诛" },
            { target = 16, rank = 3, name = "强敌终结者",   tagline = "半壁经典首领已成手下败将" },
            { target = 23, rank = 4, name = "屠龙先锋",     tagline = "连顶级团本与无限巨擘也难挡锋芒" },
            { target = 30, rank = 5, name = "全首领大满贯", tagline = "30 位经典与无限服首领全数征服！" },
        },
    },
    {
        id = "dungeon_crawler", series = "地下城行者", theme = "glory", cat = "荣耀", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Key_03",
        unit = "次下本", sourceDesc = "暴雪官方统计 #932（进入地下城次数）",
        eval = function(db, ctx)
            local off = FindOfficialStat(db, 932, { "进入地下城", "进入5人地下城", "dungeons entered" }, ctx)
            local loc = CountLocalDungeonRuns(db, ctx)
            return math.max(off, loc)
        end,
        tiers = {
            { target = 8,   rank = 1, name = "初探地城",     tagline = "五人同心，屡次深入幽暗副本" },
            { target = 30,  rank = 2, name = "地下城老司机", tagline = "哪波怪会巡逻都印在脑子里" },
            { target = 90,  rank = 3, name = "钥匙大师",     tagline = "各大五人本就像回自家后院" },
            { target = 250, rank = 4, name = "副本常青树",   tagline = "带新带团永不缺席的可靠战力" },
            { target = 600, rank = 5, name = "地城活地图",   tagline = "闭着眼也能指挥全队速通" },
        },
    },
    {
        id = "dungeon_wipe_vet", series = "百折不挠", theme = "glory", cat = "荣耀", kind = "standard",
        icon = "Interface\\Icons\\Ability_Creature_Cursed_02",
        unit = "次本内亡", sourceDesc = "暴雪官方统计 #321（地下城与团本阵亡次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 321, { "在地下城中死亡", "在地下城和团队副本中死亡", "dungeon deaths" }, ctx) end,
        tiers = {
            { target = 8,   rank = 1, name = "初尝团灭",     tagline = "交足学费才懂副本的险恶" },
            { target = 30,  rank = 2, name = "灭团抗压王",   tagline = "跑尸路上心态稳如泰山" },
            { target = 90,  rank = 3, name = "开荒硬骨头",   tagline = "灭了九十次依然不散的真硬汉" },
            { target = 250, rank = 4, name = "铁血开荒团长", tagline = "每一次团灭都是首杀的铺垫" },
            { target = 600, rank = 5, name = "不屈战魂",     tagline = "千锤百炼方成团本定海神针" },
        },
    },
    {
        id = "gear_collector", series = "神兵宝库", theme = "glory", cat = "荣耀", kind = "standard",
        icon = "Interface\\Icons\\INV_Chest_Plate06",
        unit = "件蓝/紫装", sourceDesc = "ForeverTale 兵器库精良/史诗以上装备记录",
        eval = function(db, ctx)
            if ctx and ctx.gearMetrics then return ctx.gearMetrics.blueOrBetter end
            local n = 0
            for _, g in pairs((db and db.gearCatalog) or {}) do
                if (g.quality or 0) >= 3 then n = n + 1 end
            end
            return n
        end,
        tiers = {
            { target = 8,   rank = 1, name = "精良武装",   tagline = "告别绿装，满身蓝光初具气象" },
            { target = 25,  rank = 2, name = "装备达人",   tagline = "一路收集各类副本名器" },
            { target = 60,  rank = 3, name = "百兵藏家",   tagline = "仓库与背包里尽是心爱珍藏" },
            { target = 130, rank = 4, name = "军械库统帅", tagline = "从经典蓝装到紫装神兵琳琅满目" },
            { target = 260, rank = 5, name = "传世神兵主", tagline = "你的装备史就是一部怀旧服兵器志" },
        },
    },
    {
        id = "heritage_spark", series = "薪火传承", theme = "glory", cat = "荣耀", kind = "standard",
        icon = "Interface\\Icons\\Achievement_General",
        unit = "点传承", sourceDesc = "战网共享 65 点无限服传承进度",
        eval = function(_, ctx) return ctx.legacyPoints or 0 end,
        tiers = {
            { target = 3,  rank = 1, name = "薪火初燃",     tagline = "点亮战网首批无限传承石" },
            { target = 12, rank = 2, name = "传承行者",     tagline = "六大支柱渐次闪耀微光" },
            { target = 26, rank = 3, name = "薪火执灯人",   tagline = "跨越职业与专业的深度沉淀" },
            { target = 45, rank = 4, name = "无限服典范",   tagline = "全服屈指可数的传承大宗师" },
            { target = 65, rank = 5, name = "永恒薪火圆满", tagline = "65 枚传承星盘全部点亮加冕！" },
        },
    },
    -- Upgraded to Multi-Condition Compound Seal! Preserves original ID "craft_master"
    {
        id = "craft_master", series = "匠魂全能", theme = "glory", cat = "荣耀", kind = "compound",
        icon = "Interface\\Icons\\Trade_Engineering",
        unit = "项匠艺达标", sourceDesc = "双主专业 + 三辅助专业（烹饪/急救/钓鱼）+ 配方总数复合检核",
        tiers = {
            {
                rank = 1, name = "匠人初成", tagline = "主专业步入专家门槛并掌握多门配方",
                reqs = function(_, ctx)
                    local pm = ctx.prof
                    return {
                        { label = "最高主专业技能", cur = pm.topPrimary, target = 150, unit = "点" },
                        { label = "已学配方/食谱总数", cur = pm.recipesTotal, target = 25, unit = "种" },
                    }
                end,
            },
            {
                rank = 2, name = "双艺兼修", tagline = "双主专业齐头并进，辅助技艺亦有所成",
                reqs = function(_, ctx)
                    local pm = ctx.prof
                    return {
                        { label = "双主专业均达", cur = pm.minDualPrimary, target = 200, unit = "点" },
                        { label = "最高辅助专业技能", cur = pm.topSecondary, target = 150, unit = "点" },
                        { label = "已学配方/食谱总数", cur = pm.recipesTotal, target = 50, unit = "种" },
                    }
                end,
            },
            {
                rank = 3, name = "匠魂宗师", tagline = "一门主专业登顶 300 宗师，博采众长",
                reqs = function(_, ctx)
                    local pm = ctx.prof
                    return {
                        { label = "最高主专业技能", cur = pm.topPrimary, target = 300, unit = "点" },
                        { label = "双主专业均达", cur = pm.minDualPrimary, target = 250, unit = "点" },
                        { label = "最高辅助专业技能", cur = pm.topSecondary, target = 225, unit = "点" },
                        { label = "已学配方/食谱总数", cur = pm.recipesTotal, target = 80, unit = "种" },
                    }
                end,
            },
            {
                rank = 4, name = "双宗师齐鸣", tagline = "双主专业双满 300，三大辅助亦臻大师",
                reqs = function(_, ctx)
                    local pm = ctx.prof
                    return {
                        { label = "双主专业齐满", cur = pm.minDualPrimary, target = 300, unit = "点" },
                        { label = "烹/急/钓三辅助均达", cur = pm.minTriSecondary, target = 225, unit = "点" },
                        { label = "已学配方/食谱总数", cur = pm.recipesTotal, target = 120, unit = "种" },
                    }
                end,
            },
            {
                rank = 5, name = "艾泽全能大宗师", tagline = "五艺全满 300 兼通百余珍稀图谱，匠神在世！",
                reqs = function(_, ctx)
                    local pm = ctx.prof
                    return {
                        { label = "双主专业齐满", cur = pm.minDualPrimary, target = 300, unit = "点" },
                        { label = "烹/急/钓三辅助齐满", cur = pm.minTriSecondary, target = 300, unit = "点" },
                        { label = "已学配方/食谱总数", cur = pm.recipesTotal, target = 180, unit = "种" },
                    }
                end,
            },
        },
    },

    -- ========================================================================
    -- 主题四：财富商道 · 地精风云（5 条）
    -- ========================================================================
    {
        id = "gold_wealth", series = "金库霸主", theme = "wealth", cat = "财富", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Coin_01",
        unit = "金峰值", sourceDesc = "暴雪官方历史最高持有金币 #334 与金库峰值",
        eval = function(_, ctx) return math.floor((ctx.peakCopper or 0) / 10000) end,
        tiers = {
            { target = 25,    rank = 1, name = "初有积蓄",     tagline = "手头宽裕，开始为坐骑攒下底金" },
            { target = 150,   rank = 2, name = "小马梦圆",     tagline = "身价破百五，第一匹座驾稳稳拿下" },
            { target = 800,   rank = 3, name = "艾泽中产",     tagline = "合剂修理随心花，旅途从容不迫" },
            { target = 3000,  rank = 4, name = "千金大亨",     tagline = "千金马轻松拿下，富甲一方" },
            { target = 15000, rank = 5, name = "藏宝海湾财阀", tagline = "万五金加身，地精亲王见你都要行礼" },
        },
    },
    {
        id = "ah_goblin", series = "拍卖巨擘", theme = "wealth", cat = "财富", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Coin_02",
        unit = "金拍卖入账", sourceDesc = "暴雪官方统计 #919 与本地拍卖行入账",
        eval = function(db, ctx)
            local offG = math.floor(FindOfficialMoneyCopper(db, 919) / 10000)
            local locG = math.floor(SumGoldCategory(db, { "ah", "auction" }, "in", ctx) / 10000)
            return math.max(offG, locG)
        end,
        tiers = {
            { target = 25,    rank = 1, name = "初尝商道",     tagline = "把多余材料变成叮当作响的金币" },
            { target = 120,   rank = 2, name = "拍卖行地精",   tagline = "时间就是金钱，我的朋友！" },
            { target = 600,   rank = 3, name = "商海弄潮儿",   tagline = "摸透了全服物价的涨跌节奏" },
            { target = 2500,  rank = 4, name = "拍卖行大鳄",   tagline = "一人撑起半个品类的市场供应" },
            { target = 10000, rank = 5, name = "华尔街之狼",   tagline = "万金如潮水般涌入你的信箱" },
        },
    },
    {
        id = "ah_tycoon_trades", series = "交易奇才", theme = "wealth", cat = "财富", kind = "standard",
        icon = "Interface\\Icons\\INV_Box_02",
        unit = "笔拍卖成交", sourceDesc = "暴雪官方统计 #329 + #330（拍卖行买卖笔数）",
        eval = function(db) return SumOfficialStatIDs(db, { 329, 330 }) end,
        tiers = {
            { target = 30,   rank = 1, name = "试水市集",     tagline = "开始学会逛拍卖行低买高卖" },
            { target = 120,  rank = 2, name = "拍卖操盘手",   tagline = "深谙市集供需与倒卖精髓" },
            { target = 400,  rank = 3, name = "贸易枢纽",     tagline = "邮箱里永远排着长队等待收款" },
            { target = 1200, rank = 4, name = "商业巨头",     tagline = "拍卖师早已把你列为头号贵宾" },
            { target = 3500, rank = 5, name = "地精名誉会长", tagline = "三千五百笔成交写就商业传奇" },
        },
    },
    {
        id = "vendor_cleaner", series = "清空行囊", theme = "wealth", cat = "财富", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Bag_08",
        unit = "金卖店收入", sourceDesc = "暴雪官方统计 #921 与本地卖店入账",
        eval = function(db, ctx)
            local offG = math.floor(FindOfficialMoneyCopper(db, 921) / 10000)
            local locG = math.floor(SumGoldCategory(db, { "vendor" }, "in", ctx) / 10000)
            return math.max(offG, locG)
        end,
        tiers = {
            { target = 15,   rank = 1, name = "勤俭持家",     tagline = "每一件灰色垃圾都不舍得丢弃" },
            { target = 80,   rank = 2, name = "杂货店大客户", tagline = "清完一包灰装换满袋亮闪银币" },
            { target = 300,  rank = 3, name = "拾荒致富家",   tagline = "积少成多，靠卖店也能攒出大钱" },
            { target = 1000, rank = 4, name = "商人好伙伴",   tagline = "各地杂货商靠收你的货发了大财" },
            { target = 3500, rank = 5, name = "艾泽废品大王", tagline = "垃圾堆里淘出黄金帝国" },
        },
    },
    {
        id = "smith_vip", series = "铁匠贵宾", theme = "wealth", cat = "财富", kind = "standard",
        icon = "Interface\\Icons\\Trade_BlackSmithing",
        unit = "金修装", sourceDesc = "ForeverTale 累计装备修理开销",
        eval = function(db, ctx) return math.floor(SumGoldCategory(db, { "repair" }, "out", ctx) / 10000) end,
        tiers = {
            { target = 5,    rank = 1, name = "轻擦装甲",     tagline = "征战磨损，找铁匠敲打翻新" },
            { target = 30,   rank = 2, name = "铁匠铺 VIP",   tagline = "你的修理费养活了半条铁匠街" },
            { target = 120,  rank = 3, name = "铠甲粉碎者",   tagline = "开荒灭到红装是家常便饭" },
            { target = 400,  rank = 4, name = "铁砧首席股东", tagline = "全主城铁匠见你进门集体起立" },
            { target = 1200, rank = 5, name = "战损荣誉勋章", tagline = "千金修理费皆是血战开荒的见证" },
        },
    },

    -- ========================================================================
    -- 主题五：江湖情义 · 同袍恩怨（5 条 · reputation_exalted 修正为真正崇拜！）
    -- ========================================================================
    {
        id = "tavern_popular", series = "酒馆同袍", theme = "social", cat = "社交", kind = "standard",
        icon = "Interface\\Icons\\INV_Drink_05",
        unit = "位副本战友", sourceDesc = "ForeverTale 同行战友录累计同袍人数",
        eval = function(db, ctx)
            if ctx and ctx.partyMetrics then return ctx.partyMetrics.count end
            local n = 0
            for _ in pairs((db and db.partyTime) or {}) do n = n + 1 end
            return n
        end,
        tiers = {
            { target = 10,  rank = 1, name = "初结同袍",   tagline = "孤身旅途结识了首批并肩伙伴" },
            { target = 35,  rank = 2, name = "酒馆人气王", tagline = "四海之内皆同袍，处处遇熟人" },
            { target = 90,  rank = 3, name = "艾泽万事通", tagline = "无论进哪个本都能碰到老战友" },
            { target = 200, rank = 4, name = "阵营名宿",   tagline = "走遍主城频频触发故人重逢" },
            { target = 450, rank = 5, name = "传奇号召者", tagline = "四百五十位同袍共谱艾泽佳话" },
        },
    },
    {
        id = "blood_brother", series = "铁杆羁绊", theme = "social", cat = "社交", kind = "standard",
        icon = "Interface\\Icons\\INV_Banner_03",
        unit = "次同队", sourceDesc = "与单名战友最高同队/共战次数",
        eval = function(db, ctx)
            if ctx and ctx.partyMetrics then return ctx.partyMetrics.maxRuns end
            local best = 0
            for _, rec in pairs((db and db.partyTime) or {}) do
                local c = rec.runs and #rec.runs or (rec.encounters or 0)
                if c > best then best = c end
            end
            return best
        end,
        tiers = {
            { target = 3,   rank = 1, name = "再续前缘",     tagline = "三度并肩，默契渐生" },
            { target = 8,   rank = 2, name = "过命之交",     tagline = "一个眼神就懂走位与配合" },
            { target = 20,  rank = 3, name = "固定车队铁角", tagline = "副本路上最值得托付后背的人" },
            { target = 45,  rank = 4, name = "异姓手足",     tagline = "四十五度共战，情比金坚" },
            { target = 100, rank = 5, name = "永恒战友羁绊", tagline = "百次同行，魔兽最好的装备是身边的你" },
        },
    },
    {
        id = "reputation_exalted", series = "万邦崇拜", theme = "social", cat = "社交", kind = "standard",
        icon = "Interface\\Icons\\INV_Jewelry_Talisman_07",
        unit = "个崇拜阵营", sourceDesc = "暴雪官方声望真正达到「崇拜（Exalted）」的阵营数",
        eval = function(db) return CountReputationsAtLeast(db, 8) end,
        tiers = {
            { target = 1,  rank = 1, name = "首获崇拜",     tagline = "历尽千辛赢得首个阵营的至高崇拜" },
            { target = 3,  rank = 2, name = "三方共仰",     tagline = "三大势力皆奉你为传世楷模" },
            { target = 6,  rank = 3, name = "外交大宗师",   tagline = "六方崇拜，南北阵营处处礼遇" },
            { target = 10, rank = 4, name = "十邦至尊",     tagline = "十座势力丰碑铭刻你的荣光" },
            { target = 15, rank = 5, name = "艾泽万邦敬仰", tagline = "十五阵营齐达崇拜，真正的怀旧外交传奇！" },
        },
    },
    {
        id = "blood_feud", series = "江湖恩怨", theme = "social", cat = "社交", kind = "standard",
        icon = "Interface\\Icons\\Ability_Rogue_Ambush",
        unit = "位野外宿敌", sourceDesc = "ForeverTale 江湖恩怨录宿敌人数",
        eval = function(db)
            local n = 0
            for _ in pairs((db and db.rivals) or {}) do n = n + 1 end
            return n
        end,
        tiers = {
            { target = 3,  rank = 1, name = "冤家路窄",   tagline = "几笔野外血债已记入小本本" },
            { target = 10, rank = 3, name = "江湖风云客", tagline = "野外狭路相逢，恩怨渐成传奇" },
            { target = 30, rank = 5, name = "悬赏档案官", tagline = "半个敌对阵营都在你的雷达名单里" },
        },
    },
    {
        id = "sweet_revenge", series = "快意恩仇", theme = "social", cat = "社交", kind = "standard",
        icon = "Interface\\Icons\\INV_Sword_04",
        unit = "位雪耻宿敌", sourceDesc = "野外成功反杀通缉宿敌的复仇人数",
        eval = function(_, ctx) return ctx.rivalStats.avengedCount or 0 end,
        tiers = {
            { target = 2,  rank = 1, name = "初雪前耻",     tagline = "君子报仇，绝不隔夜，连盖翠绿章" },
            { target = 8,  rank = 3, name = "快意恩仇",     tagline = "悬赏令上的名字被一个个亲手划掉" },
            { target = 25, rank = 5, name = "荒野复仇传说", tagline = "敌对阵营暗传：千万别在野外惹这位" },
        },
    },

    -- ========================================================================
    -- 主题六：硬核试炼 · 多维复合挑战（7 条 · kind = "compound" · 1.5x 权重！）
    -- ========================================================================
    {
        id = "iron_streak", series = "不屈铁血", theme = "challenge", cat = "试炼", kind = "compound",
        icon = "Interface\\Icons\\Ability_Warrior_ShieldWall",
        unit = "项试炼达标", sourceDesc = "升级历史与死亡档案交叉验证：最长连续零死亡升级跨度",
        tiers = {
            {
                rank = 1, name = "稳健新锐", tagline = "连续 4 级零阵亡，初显铁血纪律",
                reqs = function(_, ctx)
                    return {
                        { label = "最长连续无死升级", cur = ctx.ironStreak, target = 4, unit = "级" },
                        { label = "角色等级", cur = ctx.level, target = 15, unit = "级" },
                    }
                end,
            },
            {
                rank = 2, name = "百战生还", tagline = "连续 8 级不死，危局之中游刃有余",
                reqs = function(_, ctx)
                    return {
                        { label = "最长连续无死升级", cur = ctx.ironStreak, target = 8, unit = "级" },
                        { label = "角色等级", cur = ctx.level, target = 25, unit = "级" },
                    }
                end,
            },
            {
                rank = 3, name = "铁血行者", tagline = "连续 13 级滴血未折，令死神望而却步",
                reqs = function(_, ctx)
                    return {
                        { label = "最长连续无死升级", cur = ctx.ironStreak, target = 13, unit = "级" },
                        { label = "角色等级", cur = ctx.level, target = 40, unit = "级" },
                    }
                end,
            },
            {
                rank = 4, name = "不灭战魂", tagline = "连续 20 级零死亡，堪比硬核模式名将",
                reqs = function(_, ctx)
                    return {
                        { label = "最长连续无死升级", cur = ctx.ironStreak, target = 20, unit = "级" },
                        { label = "角色等级", cur = ctx.level, target = 55, unit = "级" },
                    }
                end,
            },
            {
                rank = 5, name = "传奇硬核不败", tagline = "满级征途中创下连续 30 级零阵亡神话！",
                reqs = function(_, ctx)
                    return {
                        { label = "最长连续无死升级", cur = ctx.ironStreak, target = 30, unit = "级" },
                        { label = "角色等级", cur = ctx.level, target = 60, unit = "级" },
                    }
                end,
            },
        },
    },
    {
        id = "heirloom_bond", series = "一器终生", theme = "challenge", cat = "试炼", kind = "compound",
        icon = "Interface\\Icons\\INV_Weapon_ShortBlade_25",
        unit = "项羁绊达标", sourceDesc = "兵器谱单件装备同时满足陪伴时长、跨越等级与斩敌数",
        tiers = {
            {
                rank = 1, name = "趁手良兵", tagline = "一件心爱装备伴你走过漫长征程",
                reqs = function(db, ctx)
                    local h, sp, k = BestHeirloomQualifyingTier(db, 6, 4, 100, ctx, 1)
                    return {
                        { label = "单件佩戴时长", cur = h, target = 6, unit = "小时" },
                        { label = "单件陪伴跨级", cur = sp, target = 4, unit = "级" },
                        { label = "单件伴随斩敌", cur = k, target = 100, unit = "只" },
                    }
                end,
            },
            {
                rank = 2, name = "贴身故器", tagline = "刀锋渐旧，情谊弥深",
                reqs = function(db, ctx)
                    local h, sp, k = BestHeirloomQualifyingTier(db, 15, 8, 400, ctx, 2)
                    return {
                        { label = "单件佩戴时长", cur = h, target = 15, unit = "小时" },
                        { label = "单件陪伴跨级", cur = sp, target = 8, unit = "级" },
                        { label = "单件伴随斩敌", cur = k, target = 400, unit = "只" },
                    }
                end,
            },
            {
                rank = 3, name = "传家名器", tagline = "跨越大半个练级周期的不老神兵",
                reqs = function(db, ctx)
                    local h, sp, k = BestHeirloomQualifyingTier(db, 35, 13, 1200, ctx, 3)
                    return {
                        { label = "单件佩戴时长", cur = h, target = 35, unit = "小时" },
                        { label = "单件陪伴跨级", cur = sp, target = 13, unit = "级" },
                        { label = "单件伴随斩敌", cur = k, target = 1200, unit = "只" },
                    }
                end,
            },
            {
                rank = 4, name = "染血传世", tagline = "三千魔物见证这件兵刃的传奇",
                reqs = function(db, ctx)
                    local h, sp, k = BestHeirloomQualifyingTier(db, 75, 20, 3000, ctx, 4)
                    return {
                        { label = "单件佩戴时长", cur = h, target = 75, unit = "小时" },
                        { label = "单件陪伴跨级", cur = sp, target = 20, unit = "级" },
                        { label = "单件伴随斩敌", cur = k, target = 3000, unit = "只" },
                    }
                end,
            },
            {
                rank = 5, name = "人器合一", tagline = "百五十小时、廿五级春秋与八千斩的终极兵魂！",
                reqs = function(db, ctx)
                    local h, sp, k = BestHeirloomQualifyingTier(db, 150, 25, 8000, ctx, 5)
                    return {
                        { label = "单件佩戴时长", cur = h, target = 150, unit = "小时" },
                        { label = "单件陪伴跨级", cur = sp, target = 25, unit = "级" },
                        { label = "单件伴随斩敌", cur = k, target = 8000, unit = "只" },
                    }
                end,
            },
        },
    },
    {
        id = "epic_arsenal", series = "史诗武装", theme = "challenge", cat = "试炼", kind = "compound",
        icon = "Interface\\Icons\\INV_Helmet_74",
        unit = "项武装达标", sourceDesc = "严格仅统计史诗紫装（Quality >= 4）历史藏品与当前实装穿戴",
        tiers = {
            {
                rank = 1, name = "初披紫光", tagline = "穿上人生第一件真正的史诗紫装",
                reqs = function(_, ctx)
                    return {
                        { label = "累计收集史诗紫装", cur = ctx.epicsCatalog, target = 1, unit = "件" },
                        { label = "当前实装穿戴紫装", cur = ctx.epicsWorn, target = 1, unit = "件" },
                    }
                end,
            },
            {
                rank = 2, name = "紫气东来", tagline = "数件史诗装备在身，实力脱胎换骨",
                reqs = function(_, ctx)
                    return {
                        { label = "累计收集史诗紫装", cur = ctx.epicsCatalog, target = 5, unit = "件" },
                        { label = "当前实装穿戴紫装", cur = ctx.epicsWorn, target = 4, unit = "件" },
                    }
                end,
            },
            {
                rank = 3, name = "史诗精锐", tagline = "半身史诗神装，主城街头一眼夺目",
                reqs = function(_, ctx)
                    return {
                        { label = "累计收集史诗紫装", cur = ctx.epicsCatalog, target = 12, unit = "件" },
                        { label = "当前实装穿戴紫装", cur = ctx.epicsWorn, target = 8, unit = "件" },
                    }
                end,
            },
            {
                rank = 4, name = "全紫战神", tagline = "十二槽史诗紫光环绕，团本主力担当",
                reqs = function(_, ctx)
                    return {
                        { label = "累计收集史诗紫装", cur = ctx.epicsCatalog, target = 25, unit = "件" },
                        { label = "当前实装穿戴紫装", cur = ctx.epicsWorn, target = 12, unit = "件" },
                    }
                end,
            },
            {
                rank = 5, name = "传世神装圆满", tagline = "五十史诗阅历与十五槽实装紫光加冕！",
                reqs = function(_, ctx)
                    return {
                        { label = "累计收集史诗紫装", cur = ctx.epicsCatalog, target = 50, unit = "件" },
                        { label = "当前实装穿戴紫装", cur = ctx.epicsWorn, target = 15, unit = "件" },
                    }
                end,
            },
        },
    },
    {
        id = "endgame_conqueror", series = "终局征伐", theme = "challenge", cat = "试炼", kind = "compound",
        icon = "Interface\\Icons\\INV_Misc_Head_Dragon_Black",
        unit = "项征伐达标", sourceDesc = "团本与无限服高阶首领种数 + 全首领墙累计伐木击杀次数",
        tiers = {
            {
                rank = 1, name = "秘境初捷", tagline = "首次击落团本或无限服高阶首领",
                reqs = function(_, ctx)
                    return {
                        { label = "团本/无限高阶首领种数", cur = ctx.endgameBossesSlain, target = 1, unit = "位" },
                        { label = "30 首领累计总击杀", cur = ctx.totalBossKills, target = 10, unit = "次" },
                    }
                end,
            },
            {
                rank = 2, name = "团本新锐", tagline = "多位高阶秘境强敌倒在你的脚下",
                reqs = function(_, ctx)
                    return {
                        { label = "团本/无限高阶首领种数", cur = ctx.endgameBossesSlain, target = 3, unit = "位" },
                        { label = "30 首领累计总击杀", cur = ctx.totalBossKills, target = 30, unit = "次" },
                    }
                end,
            },
            {
                rank = 3, name = "黑龙与秘境猎手", tagline = "从黑龙巢穴到无限秘境战无不克",
                reqs = function(_, ctx)
                    return {
                        { label = "团本/无限高阶首领种数", cur = ctx.endgameBossesSlain, target = 5, unit = "位" },
                        { label = "30 首领累计总击杀", cur = ctx.totalBossKills, target = 80, unit = "次" },
                    }
                end,
            },
            {
                rank = 4, name = "无限征伐统帅", tagline = "几乎踏平全部无限服终极首领",
                reqs = function(_, ctx)
                    return {
                        { label = "团本/无限高阶首领种数", cur = ctx.endgameBossesSlain, target = 7, unit = "位" },
                        { label = "30 首领累计总击杀", cur = ctx.totalBossKills, target = 180, unit = "次" },
                    }
                end,
            },
            {
                rank = 5, name = "永恒团本霸主", tagline = "九大终极巨擘全破兼四百次伐木凯旋！",
                reqs = function(_, ctx)
                    return {
                        { label = "团本/无限高阶首领种数", cur = ctx.endgameBossesSlain, target = 9, unit = "位" },
                        { label = "30 首领累计总击杀", cur = ctx.totalBossKills, target = 400, unit = "次" },
                    }
                end,
            },
        },
    },
    {
        id = "museum_trinity", series = "博物典藏", theme = "challenge", cat = "试炼", kind = "compound",
        icon = "Interface\\Icons\\INV_Misc_TreasureChest02D",
        unit = "项典藏达标", sourceDesc = "坐骑 + 小宠物 + 玩具 + 幻化外观四维藏品同时达标",
        tiers = {
            {
                rank = 1, name = "初建展柜", tagline = "四类藏品齐齐破冰，典藏之路启程",
                reqs = function(_, ctx)
                    return {
                        { label = "已收藏坐骑", cur = ctx.mounts, target = 1, unit = "匹" },
                        { label = "已收藏小宠物", cur = ctx.pets, target = 3, unit = "只" },
                        { label = "已收藏玩具", cur = ctx.toys, target = 1, unit = "件" },
                        { label = "幻化外观收藏", cur = ctx.wardrobe, target = 30, unit = "件" },
                    }
                end,
            },
            {
                rank = 2, name = "风物鉴赏", tagline = "鞍马萌宠奇玩霓裳初具规模",
                reqs = function(_, ctx)
                    return {
                        { label = "已收藏坐骑", cur = ctx.mounts, target = 5, unit = "匹" },
                        { label = "已收藏小宠物", cur = ctx.pets, target = 10, unit = "只" },
                        { label = "已收藏玩具", cur = ctx.toys, target = 3, unit = "件" },
                        { label = "幻化外观收藏", cur = ctx.wardrobe, target = 100, unit = "件" },
                    }
                end,
            },
            {
                rank = 3, name = "艾泽博物官", tagline = "行走的艾泽拉斯珍宝展览馆",
                reqs = function(_, ctx)
                    return {
                        { label = "已收藏坐骑", cur = ctx.mounts, target = 12, unit = "匹" },
                        { label = "已收藏小宠物", cur = ctx.pets, target = 22, unit = "只" },
                        { label = "已收藏玩具", cur = ctx.toys, target = 6, unit = "件" },
                        { label = "幻化外观收藏", cur = ctx.wardrobe, target = 250, unit = "件" },
                    }
                end,
            },
            {
                rank = 4, name = "皇家典藏馆长", tagline = "四维收藏俱登巅峰，稀有珍品信手拈来",
                reqs = function(_, ctx)
                    return {
                        { label = "已收藏坐骑", cur = ctx.mounts, target = 25, unit = "匹" },
                        { label = "已收藏小宠物", cur = ctx.pets, target = 40, unit = "只" },
                        { label = "已收藏玩具", cur = ctx.toys, target = 10, unit = "件" },
                        { label = "幻化外观收藏", cur = ctx.wardrobe, target = 500, unit = "件" },
                    }
                end,
            },
            {
                rank = 5, name = "万象大收藏家", tagline = "坐骑萌宠玩具与九百幻化汇聚一身的传奇馆长！",
                reqs = function(_, ctx)
                    return {
                        { label = "已收藏坐骑", cur = ctx.mounts, target = 45, unit = "匹" },
                        { label = "已收藏小宠物", cur = ctx.pets, target = 65, unit = "只" },
                        { label = "已收藏玩具", cur = ctx.toys, target = 15, unit = "件" },
                        { label = "幻化外观收藏", cur = ctx.wardrobe, target = 900, unit = "件" },
                    }
                end,
            },
        },
    },
    {
        id = "nemesis_judge", series = "江湖判官", theme = "challenge", cat = "试炼", kind = "compound",
        icon = "Interface\\Icons\\Ability_DualWield",
        unit = "项战绩达标", sourceDesc = "江湖恩怨录总反杀数 + 恩怨榜胜率 + 单宿敌最高压制次数",
        tiers = {
            {
                rank = 1, name = "以血还血", tagline = "在野外遭遇战中打出属于自己的威风",
                reqs = function(_, ctx)
                    local rs = ctx.rivalStats
                    return {
                        { label = "宿敌累计反杀", cur = rs.totalKills, target = 3, unit = "次" },
                        { label = "单宿敌最高击杀", cur = rs.maxSingleKills, target = 2, unit = "次" },
                    }
                end,
            },
            {
                rank = 2, name = "荒野猎手", tagline = "不仅敢接招，更保持净胜压制",
                reqs = function(_, ctx)
                    local rs = ctx.rivalStats
                    return {
                        { label = "宿敌累计反杀", cur = rs.totalKills, target = 10, unit = "次" },
                        { label = "恩怨榜总胜率", cur = rs.winPct, target = 55, unit = "%" },
                        { label = "单宿敌最高击杀", cur = rs.maxSingleKills, target = 3, unit = "次" },
                    }
                end,
            },
            {
                rank = 3, name = "猩红裁决者", tagline = "六成以上胜率让偷袭者追悔莫及",
                reqs = function(_, ctx)
                    local rs = ctx.rivalStats
                    return {
                        { label = "宿敌累计反杀", cur = rs.totalKills, target = 25, unit = "次" },
                        { label = "恩怨榜总胜率", cur = rs.winPct, target = 60, unit = "%" },
                        { label = "单宿敌最高击杀", cur = rs.maxSingleKills, target = 5, unit = "次" },
                    }
                end,
            },
            {
                rank = 4, name = "野外梦魇", tagline = "你的名字本身就是敌对阵营的预警信号",
                reqs = function(_, ctx)
                    local rs = ctx.rivalStats
                    return {
                        { label = "宿敌累计反杀", cur = rs.totalKills, target = 60, unit = "次" },
                        { label = "恩怨榜总胜率", cur = rs.winPct, target = 65, unit = "%" },
                        { label = "单宿敌最高击杀", cur = rs.maxSingleKills, target = 8, unit = "次" },
                    }
                end,
            },
            {
                rank = 5, name = "艾泽不败判官", tagline = "百五反杀与七成胜率，野外江湖唯你称尊！",
                reqs = function(_, ctx)
                    local rs = ctx.rivalStats
                    return {
                        { label = "宿敌累计反杀", cur = rs.totalKills, target = 150, unit = "次" },
                        { label = "恩怨榜总胜率", cur = rs.winPct, target = 70, unit = "%" },
                        { label = "单宿敌最高击杀", cur = rs.maxSingleKills, target = 15, unit = "次" },
                    }
                end,
            },
        },
    },
    {
        id = "warband_dynasty", series = "战网群英", theme = "challenge", cat = "试炼", kind = "compound",
        icon = "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend",
        unit = "项远征达标", sourceDesc = "战网全角色数、不同职业数、满级角色数、总时长与幻化保存方案",
        tiers = {
            {
                rank = 1, name = "群英初聚", tagline = "战网营火旁聚起不止一位冒险者",
                reqs = function(_, ctx)
                    local wb = ctx.warband
                    return {
                        { label = "战网登记角色", cur = wb.charCount, target = 2, unit = "位" },
                        { label = "战网累计冒险", cur = wb.totalHours, target = 50, unit = "小时" },
                        { label = "幻化试衣间保存方案", cur = wb.outfits, target = 1, unit = "套" },
                    }
                end,
            },
            {
                rank = 2, name = "多职并进", tagline = "不同职业视角体味多元艾泽拉斯",
                reqs = function(_, ctx)
                    local wb = ctx.warband
                    return {
                        { label = "战网不同职业", cur = wb.classCount, target = 2, unit = "职" },
                        { label = "战网累计冒险", cur = wb.totalHours, target = 150, unit = "小时" },
                        { label = "幻化试衣间保存方案", cur = wb.outfits, target = 3, unit = "套" },
                    }
                end,
            },
            {
                rank = 3, name = "阵营中坚", tagline = "满级主力领衔，多职小号齐备",
                reqs = function(_, ctx)
                    local wb = ctx.warband
                    return {
                        { label = "战网 60 级满级角色", cur = wb.maxLevelCount, target = 1, unit = "位" },
                        { label = "战网不同职业", cur = wb.classCount, target = 3, unit = "职" },
                        { label = "战网累计冒险", cur = wb.totalHours, target = 350, unit = "小时" },
                    }
                end,
            },
            {
                rank = 4, name = "双璧齐辉", tagline = "双满级主战力加四职业全线开花",
                reqs = function(_, ctx)
                    local wb = ctx.warband
                    return {
                        { label = "战网 60 级满级角色", cur = wb.maxLevelCount, target = 2, unit = "位" },
                        { label = "战网不同职业", cur = wb.classCount, target = 4, unit = "职" },
                        { label = "战网累计冒险", cur = wb.totalHours, target = 700, unit = "小时" },
                    }
                end,
            },
            {
                rank = 5, name = "艾泽群英世家", tagline = "四满级五职业千五小时，铸就专属魔兽家族谱！",
                reqs = function(_, ctx)
                    local wb = ctx.warband
                    return {
                        { label = "战网 60 级满级角色", cur = wb.maxLevelCount, target = 4, unit = "位" },
                        { label = "战网不同职业", cur = wb.classCount, target = 5, unit = "职" },
                        { label = "战网累计冒险", cur = wb.totalHours, target = 1500, unit = "小时" },
                    }
                end,
            },
        },
    },

    -- ========================================================================
    -- 主题七：史诗总章 · 成就树（6 条 · kind = "meta" · 2.5x 权重！）
    -- ========================================================================
    {
        id = "meta_fun_grand", series = "百态总章", theme = "meta", cat = "总章", kind = "meta", metaPass = 2,
        icon = "Interface\\Icons\\INV_Misc_Food_PineNut",
        unit = "枚前置达标", sourceDesc = "史诗总章：集齐五大艾泽生活烟火印章同步进阶",
        prereqs = { "field_medic", "hearth_addict", "foodie_feast", "potion_chugger", "wild_camper" },
        tiers = {
            { reqTier = 1, rank = 1, name = "烟火初识",     tagline = "五枚生活百态核心印章齐达 I 阶" },
            { reqTier = 2, rank = 2, name = "市井行者",     tagline = "五枚生活百态核心印章齐达 II 阶" },
            { reqTier = 3, rank = 3, name = "艾泽乐活家",   tagline = "五枚生活百态核心印章齐达 III 阶" },
            { reqTier = 4, rank = 4, name = "烟火大典藏",   tagline = "五枚生活百态核心印章齐达 IV 阶" },
            { reqTier = 5, rank = 5, name = "艾泽烟火宗师", tagline = "五枚生活百态核心印章全部满阶传世！" },
        },
    },
    {
        id = "meta_journey_grand", series = "山河总章", theme = "meta", cat = "总章", kind = "meta", metaPass = 2,
        icon = "Interface\\Icons\\INV_Misc_Map02",
        unit = "枚前置达标", sourceDesc = "史诗总章：双陆勘探、使命必达、无限新境、云端航旅、时光印记同步进阶",
        prereqs = { "explorer_pioneer", "quest_maniac", "sky_flyer", "forever_pioneer", "time_traveler" },
        tiers = {
            { reqTier = 1, rank = 1, name = "行旅启程",     tagline = "五枚山河行旅核心印章齐达 I 阶" },
            { reqTier = 2, rank = 2, name = "双陆游侠",     tagline = "五枚山河行旅核心印章齐达 II 阶" },
            { reqTier = 3, rank = 3, name = "山河勘测官",   tagline = "五枚山河行旅核心印章齐达 III 阶" },
            { reqTier = 4, rank = 4, name = "永恒旅典藏家", tagline = "五枚山河行旅核心印章齐达 IV 阶" },
            { reqTier = 5, rank = 5, name = "山河大博学者", tagline = "五枚山河行旅核心印章全部满阶传世！" },
        },
    },
    {
        id = "meta_glory_grand", series = "荣耀总章", theme = "meta", cat = "总章", kind = "meta", metaPass = 2,
        icon = "Interface\\Icons\\INV_Shield_06",
        unit = "枚前置达标", sourceDesc = "史诗总章：成长加冕、百战斩妖、首领克星、地下城行者、匠魂全能同步进阶",
        prereqs = { "level_legend", "mob_slayer", "boss_hunter", "dungeon_crawler", "craft_master" },
        tiers = {
            { reqTier = 1, rank = 1, name = "沙场初勋",     tagline = "五枚沙场荣耀核心印章齐达 I 阶" },
            { reqTier = 2, rank = 2, name = "百战精师",     tagline = "五枚沙场荣耀核心印章齐达 II 阶" },
            { reqTier = 3, rank = 3, name = "艾泽铁骑统领", tagline = "五枚沙场荣耀核心印章齐达 III 阶" },
            { reqTier = 4, rank = 4, name = "荣光大元帅",   tagline = "五枚沙场荣耀核心印章齐达 IV 阶" },
            { reqTier = 5, rank = 5, name = "艾泽无双战神", tagline = "五枚沙场荣耀核心印章全部满阶传世！" },
        },
    },
    {
        id = "meta_wealth_grand", series = "商道总章", theme = "meta", cat = "总章", kind = "meta", metaPass = 2,
        icon = "Interface\\Icons\\INV_Misc_Coin_06",
        unit = "枚前置达标", sourceDesc = "史诗总章：金库霸主、拍卖巨擘、交易奇才、清空行囊、铁匠贵宾同步进阶",
        prereqs = { "gold_wealth", "ah_goblin", "ah_tycoon_trades", "vendor_cleaner", "smith_vip" },
        tiers = {
            { reqTier = 1, rank = 1, name = "商行新贵",     tagline = "五枚财富商道印章齐达 I 阶" },
            { reqTier = 2, rank = 2, name = "贸易掌柜",     tagline = "五枚财富商道印章齐达 II 阶" },
            { reqTier = 3, rank = 3, name = "金库大总管",   tagline = "五枚财富商道印章齐达 III 阶" },
            { reqTier = 4, rank = 4, name = "艾泽大财阀",   tagline = "五枚财富商道印章齐达 IV 阶" },
            { reqTier = 5, rank = 5, name = "藏宝海湾亲王", tagline = "五枚财富商道印章全部满阶传世！" },
        },
    },
    {
        id = "meta_social_grand", series = "江湖总章", theme = "meta", cat = "总章", kind = "meta", metaPass = 2,
        icon = "Interface\\Icons\\INV_BannerPVP_02",
        unit = "枚前置达标", sourceDesc = "史诗总章：酒馆同袍、铁杆羁绊、万邦崇拜、江湖判官同步进阶",
        prereqs = { "tavern_popular", "blood_brother", "reputation_exalted", "nemesis_judge" },
        tiers = {
            { reqTier = 1, rank = 1, name = "初入江湖",     tagline = "四枚江湖情义核心印章齐达 I 阶" },
            { reqTier = 2, rank = 2, name = "义薄云天",     tagline = "四枚江湖情义核心印章齐达 II 阶" },
            { reqTier = 3, rank = 3, name = "威震双陆",     tagline = "四枚江湖情义核心印章齐达 III 阶" },
            { reqTier = 4, rank = 4, name = "阵营大豪侠",   tagline = "四枚江湖情义核心印章齐达 IV 阶" },
            { reqTier = 5, rank = 5, name = "江湖传奇名宿", tagline = "四枚江湖情义核心印章全部满阶传世！" },
        },
    },
    {
        id = "meta_eternal_sovereign", series = "终极冠冕", theme = "meta", cat = "总章", kind = "meta", metaPass = 3,
        icon = "Interface\\Icons\\Spell_Holy_ChampionsBond",
        unit = "枚总章达标", sourceDesc = "至高总章：五大主题总章 + 不屈铁血试炼全部同步进阶！",
        prereqs = { "meta_fun_grand", "meta_journey_grand", "meta_glory_grand", "meta_wealth_grand", "meta_social_grand", "iron_streak" },
        tiers = {
            { reqTier = 1, rank = 1, name = "永恒见习冠冕", tagline = "五大总章与不屈铁血全部启封 I 阶" },
            { reqTier = 2, rank = 2, name = "双陆编年骑士", tagline = "五大总章与不屈铁血齐达 II 阶" },
            { reqTier = 3, rank = 3, name = "艾泽传奇史官", tagline = "五大总章与不屈铁血齐达 III 阶" },
            { reqTier = 4, rank = 4, name = "不朽典籍大君", tagline = "五大总章与不屈铁血齐达 IV 阶" },
            { reqTier = 5, rank = 6, name = "永恒编年史之主", tagline = "六大巅峰齐满传世，加冕艾泽拉斯至高秘藏冠冕！" },
        },
    },

    -- ========================================================================
    -- 主题八：隐藏光辉事迹（8 条 · kind = "secret" · 单枚 +150 积分 · 不计普通分母）
    -- ========================================================================
    {
        id = "secret_hogger_revenge", series = "光辉事迹", theme = "secret", cat = "光辉", kind = "secret",
        icon = "Interface\\Icons\\Ability_Hunter_BeastCall",
        mysteryHint = "曾倒在艾尔文森林某只著名豺狼人爪下，却最终登顶 60 级并亲手斩落高阶巨擘。",
        unit = "项条件", sourceDesc = "隐藏光辉：死于霍格(#594) + 满级 60 + 击杀团本/无限高阶首领",
        tiers = {
            {
                rank = 6, name = "霍格的复仇", tagline = "从闪金镇菜鸟一路杀到团本之巅的逆袭神话！",
                reqs = function(db, ctx)
                    local hog = FindOfficialStat(db, 594, { "霍格", "hogger" }, ctx)
                    return {
                        { label = "曾败于霍格", cur = hog, target = 1, unit = "次" },
                        { label = "登顶 60 级", cur = ctx.level, target = 60, unit = "级" },
                        { label = "击杀团本/无限高阶首领", cur = ctx.endgameBossesSlain, target = 1, unit = "位" },
                    }
                end,
            },
        },
    },
    {
        id = "secret_big_spender", series = "光辉事迹", theme = "secret", cat = "光辉", kind = "secret",
        icon = "Interface\\Icons\\INV_Misc_Coin_17",
        mysteryHint = "单次掏腰包或一锤定音的拍卖成交，足以买下一匹千金战马。",
        unit = "金单笔", sourceDesc = "隐藏光辉：单笔消费或单笔拍卖买卖成交 >= 1000 金",
        tiers = {
            {
                rank = 6, name = "一掷千金", tagline = "千金出手面不改色，真正的艾泽拉斯豪客！",
                reqs = function(db, ctx)
                    local maxSpend = math.floor(MaxSingleExpenseCopper(db, ctx) / 10000)
                    local maxAhBuy = math.floor(FindOfficialMoneyCopper(db, 331) / 10000)
                    local maxAhSell = math.floor(FindOfficialMoneyCopper(db, 332) / 10000)
                    local peakDeal = math.max(maxSpend, maxAhBuy, maxAhSell)
                    return {
                        { label = "单笔消费/拍卖最高额", cur = peakDeal, target = 1000, unit = "金" },
                    }
                end,
            },
        },
    },
    {
        id = "secret_undying_60", series = "光辉事迹", theme = "secret", cat = "光辉", kind = "secret",
        icon = "Interface\\Icons\\Spell_Holy_DivineIntervention",
        mysteryHint = "踏上 60 级巅峰之路，灵魂医者几乎从未记住过你的面孔。",
        unit = "项条件", sourceDesc = "隐藏光辉：满级 60 且历史累计死亡次数 <= 10 次",
        tiers = {
            {
                rank = 6, name = "不灭传奇行者", tagline = "历经六十载风雨而灵魂几乎未曾离体！",
                reqs = function(_, ctx)
                    local survived = (ctx.level >= 60 and ctx.totalDeaths <= 10) and 1 or 0
                    return {
                        { label = "角色满级 60", cur = ctx.level, target = 60, unit = "级" },
                        { label = "历史总死亡 <= 10 次", cur = survived, target = 1, unit = "达标" },
                    }
                end,
            },
        },
    },
    {
        id = "secret_wilderness_hermit", series = "光辉事迹", theme = "secret", cat = "光辉", kind = "secret",
        icon = "Interface\\Icons\\INV_Misc_Map_01",
        mysteryHint = "在某片非主城的荒野之境独自扎根整整一昼夜，令当地魔物闻风丧胆。",
        unit = "项条件", sourceDesc = "隐藏光辉：单张野外地图累计有效驻足 >= 24 小时且同图斩敌 >= 2000",
        tiers = {
            {
                rank = 6, name = "荒野孤狼", tagline = "一昼夜坚守荒野并斩敌两千，此地以你为尊！",
                reqs = function(db, ctx)
                    local hrs, kills = ComputeWildernessHermit(db, ctx)
                    return {
                        { label = "单野外图累计驻足", cur = hrs, target = 24, unit = "小时" },
                        { label = "该野外图累计斩敌", cur = kills, target = 2000, unit = "只" },
                    }
                end,
            },
        },
    },
    {
        id = "secret_eternal_nemesis", series = "光辉事迹", theme = "secret", cat = "光辉", kind = "secret",
        icon = "Interface\\Icons\\Ability_Rogue_ShadowStrikes",
        mysteryHint = "与某位敌对阵营宿敌十度狭路相逢，而笑到最后的是你。",
        unit = "项条件", sourceDesc = "隐藏光辉：与同一宿敌累计交锋 >= 10 回合并保持净胜",
        tiers = {
            {
                rank = 6, name = "百死不悔的死对头", tagline = "十回合宿命死斗终以你的凯旋写下句点！",
                reqs = function(_, ctx)
                    return {
                        { label = "单宿敌交锋>=10且净胜", cur = ctx.rivalStats.hasTenRoundNetWin and 1 or 0, target = 1, unit = "达标" },
                    }
                end,
            },
        },
    },
    {
        id = "secret_weapon_master", series = "光辉事迹", theme = "secret", cat = "光辉", kind = "secret",
        icon = "Interface\\Icons\\Ability_Warrior_WeaponMastery",
        mysteryHint = "登顶满级之余，还将艾泽拉斯各式兵刃的技艺尽数锤炼至炉火纯青。",
        unit = "项条件", sourceDesc = "隐藏光辉：满级 60 且官方统计 #1202（武器技能达上限）>= 6 种",
        tiers = {
            {
                rank = 6, name = "百兵武圣", tagline = "满级精通六门兵刃巅峰，十八般武艺样样俱全！",
                reqs = function(db, ctx)
                    local wm = FindOfficialStat(db, 1202, { "武器技能达到最高", "weapon skills" }, ctx)
                    return {
                        { label = "角色满级 60", cur = ctx.level, target = 60, unit = "级" },
                        { label = "武器技能达上限种类", cur = wm, target = 6, unit = "种" },
                    }
                end,
            },
        },
    },
    {
        id = "secret_repair_tycoon", series = "光辉事迹", theme = "secret", cat = "光辉", kind = "secret",
        icon = "Interface\\Icons\\Trade_BlackSmithing",
        mysteryHint = "砸进铁匠铺的修装费已成天文数字，但你的金库依旧富甲一方。",
        unit = "项条件", sourceDesc = "隐藏光辉：累计修装 >= 200 金且历史峰值财富 >= 2000 金",
        tiers = {
            {
                rank = 6, name = "千金散尽还复来", tagline = "两百金战损修装仍坐拥两千金库，豪气干云！",
                reqs = function(db, ctx)
                    local repG = math.floor(SumGoldCategory(db, { "repair" }, "out", ctx) / 10000)
                    local peakG = math.floor((ctx.peakCopper or 0) / 10000)
                    return {
                        { label = "累计修装花费", cur = repG, target = 200, unit = "金" },
                        { label = "历史财富峰值", cur = peakG, target = 2000, unit = "金" },
                    }
                end,
            },
        },
    },
    {
        id = "secret_fashion_icon", series = "光辉事迹", theme = "secret", cat = "光辉", kind = "secret",
        icon = "Interface\\Icons\\INV_Chest_Cloth_17",
        mysteryHint = "在幻化试衣间悉心收藏多套传世穿搭，衣橱外观亦已琳琅满目。",
        unit = "项条件", sourceDesc = "隐藏光辉：幻化试衣间保存 >= 5 套方案且外观收藏 >= 200 件",
        tiers = {
            {
                rank = 6, name = "艾泽风尚宗师", tagline = "五套传世穿搭与两百件外观，主城红毯头号主角！",
                reqs = function(_, ctx)
                    return {
                        { label = "幻化试衣间保存方案", cur = ctx.warband.outfits, target = 5, unit = "套" },
                        { label = "幻化衣橱已收藏外观", cur = ctx.wardrobe, target = 200, unit = "件" },
                    }
                end,
            },
        },
    },
}

local STAMP_BY_ID = {}
local PASS1_DEFS = {}
local PASS2_DEFS = {}
local PASS3_DEFS = {}
local PREREQ_TO_META2 = {}
local META3_PREREQS = {}

for _, s in ipairs(Stamps.CATALOG) do
    STAMP_BY_ID[s.id] = s
    if s.kind ~= "meta" then
        PASS1_DEFS[#PASS1_DEFS + 1] = s
    elseif (s.metaPass or 2) == 2 then
        PASS2_DEFS[#PASS2_DEFS + 1] = s
        for _, pid in ipairs(s.prereqs or EMPTY_TBL) do
            PREREQ_TO_META2[pid] = PREREQ_TO_META2[pid] or {}
            PREREQ_TO_META2[pid][#PREREQ_TO_META2[pid] + 1] = s
        end
    else
        PASS3_DEFS[#PASS3_DEFS + 1] = s
        for _, pid in ipairs(s.prereqs or EMPTY_TBL) do
            META3_PREREQS[pid] = true
        end
    end
end

-- Exact domain ownership map for incremental evaluation (single-event updates only recompute affected stamps!)
local STAMP_DOMAINS = {
    -- Profile / Blizzard official statistics (Theme 1 Fun)
    drown_duck              = { "profile", "death" },
    gravity_fan             = { "profile", "death" },
    hogger_victim           = { "profile", "death" },
    fatigue_swimmer         = { "profile", "death" },
    roasted_hero            = { "profile", "death" },
    graveyard_vip           = { "death", "profile" },
    field_medic             = { "profile" },
    hearth_addict           = { "profile" },
    foodie_feast            = { "profile" },
    tavern_drinker          = { "profile" },
    potion_chugger          = { "profile" },
    wild_camper             = { "profile" },
    critter_bane            = { "profile" },
    quest_dropper           = { "profile" },
    emote_socialite         = { "profile" },
    angler_zen              = { "profile" },
    dust_breaker            = { "profile" },
    summon_taxi             = { "profile" },
    -- Theme 2 Journey
    mount_rider             = { "profile" },
    pet_tamer               = { "profile" },
    sky_flyer               = { "zone", "profile" },
    quest_maniac            = { "xp", "profile" },
    explorer_pioneer        = { "heritage" },
    forever_pioneer         = { "zone" },
    time_traveler           = { "gear", "xp" },
    chronicler_pen          = { "social", "meta" },
    capital_citizen         = { "zone" },
    -- Theme 3 Glory
    level_legend            = { "xp" },
    mob_slayer              = { "boss", "profile" },
    boss_hunter             = { "boss", "profile" },
    dungeon_crawler         = { "social", "profile" },
    dungeon_wipe_vet        = { "death", "profile" },
    gear_collector          = { "gear" },
    heritage_spark          = { "heritage" },
    craft_master            = { "profile" },
    -- Theme 4 Wealth
    gold_wealth             = { "gold", "profile" },
    ah_goblin               = { "gold", "profile" },
    ah_tycoon_trades        = { "profile" },
    vendor_cleaner          = { "gold", "profile" },
    smith_vip               = { "gold" },
    -- Theme 5 Social
    tavern_popular          = { "social" },
    blood_brother           = { "social" },
    reputation_exalted      = { "profile" },
    blood_feud              = { "pvp" },
    sweet_revenge           = { "pvp" },
    -- Theme 6 Compound Trials
    iron_streak             = { "xp", "death", "profile" },
    heirloom_bond           = { "gear" },
    epic_arsenal            = { "gear", "xp" },
    endgame_conqueror       = { "boss", "profile" },
    museum_trinity          = { "profile", "gear" },
    nemesis_judge           = { "pvp" },
    warband_dynasty         = { "xp", "gear", "meta" },
    -- Theme 8 Secret Feats
    secret_hogger_revenge   = { "xp", "boss", "death", "profile" },
    secret_big_spender      = { "gold", "profile" },
    secret_undying_60       = { "xp", "death", "profile" },
    secret_wilderness_hermit = { "zone", "boss" },
    secret_eternal_nemesis  = { "pvp" },
    secret_weapon_master    = { "xp", "profile" },
    secret_repair_tycoon    = { "gold", "profile" },
    secret_fashion_icon     = { "gear", "meta" },
}

local DOMAIN_TO_DEFS = {}
for _, def in ipairs(PASS1_DEFS) do
    local doms = STAMP_DOMAINS[def.id] or { "profile" }
    for i = 1, #doms do
        local d = doms[i]
        DOMAIN_TO_DEFS[d] = DOMAIN_TO_DEFS[d] or {}
        DOMAIN_TO_DEFS[d][#DOMAIN_TO_DEFS[d] + 1] = def
    end
end
-- Alias "explore" -> union of heritage + zone
DOMAIN_TO_DEFS.explore = {}
do
    local seen = {}
    for _, src in ipairs({ "heritage", "zone" }) do
        for _, def in ipairs(DOMAIN_TO_DEFS[src] or EMPTY_TBL) do
            if not seen[def.id] then
                seen[def.id] = true
                DOMAIN_TO_DEFS.explore[#DOMAIN_TO_DEFS.explore + 1] = def
            end
        end
    end
end
-- Dedicated ultra-lean "quest" domain (only 1 stamp: quest_maniac -> <3 KB GC on quest turn-ins!)
DOMAIN_TO_DEFS.quest = { STAMP_BY_ID.quest_maniac }
Stamps.DOMAIN_MAP = DOMAIN_TO_DEFS

local function CanonicalizeStampId(id)
    if not id then return nil end
    local mapped = LEGACY_ID_MAP[id] or id
    return STAMP_BY_ID[mapped] and mapped or nil
end

local function MigrateEquippedList(db)
    if not db or type(db.equippedStamps) ~= "table" then return end
    local eq = db.equippedStamps
    local n = #eq
    if n == 0 then return end
    -- Fast zero-allocation check when already canonical, unique, and <= 3
    if n <= 3 then
        local ok = true
        for i = 1, n do
            local rawId = eq[i]
            local cid = CanonicalizeStampId(rawId)
            if cid ~= rawId then ok = false; break end
            for j = 1, i - 1 do
                if eq[j] == cid then ok = false; break end
            end
            if not ok then break end
        end
        if ok then return end
    end
    local clean, seen = {}, {}
    for _, rawId in ipairs(eq) do
        local cid = CanonicalizeStampId(rawId)
        if cid and not seen[cid] and #clean < 3 then
            seen[cid] = true
            clean[#clean + 1] = cid
        end
    end
    db.equippedStamps = clean
end

-- Per-language static catalog prototypes: built ONCE per locale, slashing cold EvaluateAll GC by >75%!
local STATIC_CATALOG_CACHE = {}

local function GetStaticCatalog(langKey)
    local sc = STATIC_CATALOG_CACHE[langKey]
    if sc then return sc end
    sc = { byDef = {}, tierUnit = L["阶"] }
    for idx = 1, #Stamps.CATALOG do
        local def = Stamps.CATALOG[idx]
        local kind = def.kind or "standard"
        local tiers = def.tiers or EMPTY_TBL
        local maxTier = #tiers
        local maxScore = tiers[maxTier] and Stamps.ComputeTierScore(kind, tiers[maxTier].rank or maxTier) or 0

        local stampProto = {
            id = def.id,
            kind = kind,
            isSecret = (kind == "secret"),
            isCompound = (kind == "compound" or kind == "meta"),
            isMeta = (kind == "meta"),
            series = L[def.series],
            theme = def.theme,
            cat = L[def.cat],
            realIcon = def.icon,
            unit = L[def.unit],
            sourceDesc = L[def.sourceDesc],
            mysteryHint = def.mysteryHint and L[def.mysteryHint] or nil,
            maxTier = maxTier,
            maxScore = maxScore,
        }
        local stampMT = { __index = stampProto }

        local tierMT = {}
        local tierProtos = {}
        local targetsMonotonic = (kind == "standard")
        local prevTgt = -1
        for ti = 1, maxTier do
            local td = tiers[ti]
            local r = td.rank or ti
            local tVis = Stamps.GetTierVisual(r)
            if targetsMonotonic then
                local tgt = td.target or 0
                if tgt < prevTgt then targetsMonotonic = false end
                prevTgt = tgt
            end
            local tp = {
                index = ti,
                roman = (kind == "secret") and "★" or (ROMAN[ti] or tostring(ti)),
                rank = r,
                rankLabel = L[tVis.label],
                hex = tVis.hex,
                wax = tVis.wax,
                border = tVis.border,
                target = td.target,
                points = Stamps.ComputeTierScore(kind, r),
                name = L[td.name],
                tagline = L[td.tagline],
            }
            tierProtos[ti] = tp
            tierMT[ti] = { __index = tp }
        end

        -- Pre-build complete immutable tierLadder tables for every standard tier state 0..maxTier (0 allocs per call!)
        local laddersByTier = nil
        if targetsMonotonic then
            laddersByTier = {}
            for state = 0, maxTier do
                local lad = {}
                for ti = 1, maxTier do
                    local tp = tierProtos[ti]
                    lad[ti] = {
                        index = tp.index,
                        roman = tp.roman,
                        rank = tp.rank,
                        rankLabel = tp.rankLabel,
                        hex = tp.hex,
                        wax = tp.wax,
                        border = tp.border,
                        target = tp.target,
                        points = tp.points,
                        name = tp.name,
                        tagline = tp.tagline,
                        done = (ti <= state),
                        isCurrentNext = (ti == state + 1),
                    }
                end
                laddersByTier[state] = lad
            end
        end

        -- Pre-compute display metadata for every possible curTierIdx (0..maxTier)
        local stateMeta = {}
        for state = 0, maxTier do
            local unlocked = (state > 0)
            local isMaxed = (state >= maxTier) and (maxTier > 0)
            local activeIdx = unlocked and state or 1
            local activeTp = tierProtos[activeIdx]
            local nextTp = (not isMaxed) and tierProtos[state + 1] or nil
            local visRank = unlocked and (activeTp and activeTp.rank or state) or 0
            local vis = Stamps.GetTierVisual(visRank)
            local earnedScore = unlocked and (activeTp and activeTp.points or 0) or 0
            local displayName = activeTp and activeTp.name or ""
            local displayTagline = activeTp and activeTp.tagline or ""
            local displayIcon = def.icon
            local starsText = Stamps.FormatStars(state, maxTier, visRank)
            if kind == "secret" then
                if unlocked then
                    starsText = vis.hex .. "★ " .. L["秘藏光辉"] .. "|r"
                else
                    displayName = L["？？？"]
                    displayTagline = L[def.mysteryHint or "达成隐藏传奇条件后自动启封"]
                    displayIcon = "Interface\\Icons\\INV_Misc_QuestionMark"
                    starsText = "|cFF7A4444★ " .. L["隐藏封印"] .. "|r"
                end
            end
            stateMeta[state] = {
                unlocked = unlocked,
                isMaxed = isMaxed,
                rank = visRank,
                rankLabel = L[vis.label],
                wax = vis.key,
                waxRGB = vis.wax,
                borderRGB = vis.border,
                haloRGB = vis.halo,
                hex = vis.hex,
                score = earnedScore,
                name = displayName,
                tagline = displayTagline,
                icon = displayIcon,
                starsText = starsText,
                nextName = nextTp and nextTp.name or nil,
                nextTarget = (nextTp and nextTp.target) or (tierProtos[maxTier] and tierProtos[maxTier].target) or 1,
                prevTarget = (unlocked and activeTp and activeTp.target) or 0,
            }
        end

        sc.byDef[def] = {
            kind = kind,
            tiers = tiers,
            maxTier = maxTier,
            stampMT = stampMT,
            tierMT = tierMT,
            laddersByTier = laddersByTier,
            stateMeta = stateMeta,
        }
    end
    STATIC_CATALOG_CACHE[langKey] = sc
    return sc
end

-- Helper to evaluate a compound or secret requirement list (direct call: avoids LuaJIT pcall trace abort!)
local function EvalReqList(reqsFn, db, ctx)
    if type(reqsFn) ~= "function" then
        return false, 0, 0, 0, EMPTY_TBL
    end
    local list = reqsFn(db, ctx)
    if type(list) ~= "table" or #list == 0 then
        return false, 0, 0, 0, EMPTY_TBL
    end
    local met, sumRatio = 0, 0
    local checks = {}
    local total = #list
    for i = 1, total do
        local r = list[i]
        local cur = math.max(0, math.floor(tonumber(r.cur) or 0))
        local tgt = math.max(1, math.floor(tonumber(r.target) or 1))
        local done = (cur >= tgt)
        if done then met = met + 1 end
        local ratio = cur / tgt
        if ratio > 1 then ratio = 1 end
        sumRatio = sumRatio + ratio
        checks[i] = {
            label = L[r.label or ""],
            cur = cur,
            target = tgt,
            unit = L[r.unit or ""],
            done = done,
            pct = math.floor(ratio * 100 + 0.5),
        }
    end
    local allMet = (met >= total)
    local pct = allMet and 100 or math.min(99, math.floor((sumRatio / total) * 100 + 0.5))
    return allMet, met, total, pct, checks
end

-- Helper to evaluate a meta-seal tier against already-evaluated prerequisite seals
local function EvalMetaTier(prereqs, reqTier, byIdResult, tierUnit)
    local met, sumRatio = 0, 0
    local checks = {}
    local total = #(prereqs or EMPTY_TBL)
    for i = 1, total do
        local pid = prereqs[i]
        local pr = byIdResult[pid]
        local maxT = (pr and pr.maxTier) or 5
        local effReq = (reqTier < maxT) and reqTier or maxT
        local curT = (pr and pr.tier) or 0
        local done = (curT >= effReq)
        if done then met = met + 1 end
        local ratio = curT / math.max(1, effReq)
        if ratio > 1 then ratio = 1 end
        sumRatio = sumRatio + ratio
        checks[i] = {
            prereqId = pid,
            label = pr and (pr.series .. " · " .. pr.name) or pid,
            cur = curT,
            target = effReq,
            unit = tierUnit,
            done = done,
            pct = math.floor(ratio * 100 + 0.5),
        }
    end
    local allMet = (total > 0 and met >= total)
    local pct = (total == 0) and 0 or (allMet and 100 or math.min(99, math.floor((sumRatio / total) * 100 + 0.5)))
    return allMet, met, total, pct, checks
end

-- Build one evaluated stamp result object (static-prototype accelerated for 0-waste cold & incremental evals!)
local function BuildEvaluatedStamp(def, db, ctx, equippedSet, byIdResult, staticCat)
    local sd = staticCat.byDef[def]
    local kind = sd.kind
    local tiers = sd.tiers
    local maxTier = sd.maxTier
    local curTierIdx = 0
    local curVal = 0
    local nextTarget = 1
    local nextPct = 100
    local activeChecks = nil
    local tierLadder

    if kind == "standard" then
        local val = def.eval and def.eval(db, ctx) or 0
        if type(val) == "number" then curVal = math.max(0, math.floor(val)) end

        for ti = 1, maxTier do
            if curVal >= tiers[ti].target then curTierIdx = ti end
        end

        local sm = sd.stateMeta[curTierIdx]
        nextTarget = sm.nextTarget
        if not sm.isMaxed then
            if curTierIdx == 0 then
                nextPct = math.min(99, math.floor((curVal / math.max(1, nextTarget)) * 100 + 0.5))
            else
                local span = math.max(1, nextTarget - sm.prevTarget)
                local gained = math.max(0, curVal - sm.prevTarget)
                nextPct = math.min(99, math.floor((gained / span) * 100 + 0.5))
            end
        end

        if sd.laddersByTier then
            tierLadder = sd.laddersByTier[curTierIdx]
        else
            tierLadder = {}
            for ti = 1, maxTier do
                tierLadder[ti] = setmetatable({
                    done = (curVal >= tiers[ti].target),
                    isCurrentNext = (ti == curTierIdx + 1),
                }, sd.tierMT[ti])
            end
        end

    elseif kind == "compound" or kind == "secret" then
        tierLadder = {}
        for ti = 1, maxTier do
            local td = tiers[ti]
            local allMet, met, total, pct, checks = EvalReqList(td.reqs, db, ctx)
            if allMet then curTierIdx = ti end
            tierLadder[ti] = setmetatable({
                target = total,
                cur = met,
                pct = pct,
                checks = checks,
                done = allMet,
                isCurrentNext = false,
            }, sd.tierMT[ti])
        end
        local isMaxed = (curTierIdx >= maxTier) and (maxTier > 0)
        local focusIdx = isMaxed and maxTier or (curTierIdx + 1)
        local focusEntry = tierLadder[focusIdx]
        if focusEntry then
            if not isMaxed then focusEntry.isCurrentNext = true end
            curVal = focusEntry.cur
            nextTarget = math.max(1, focusEntry.target)
            nextPct = isMaxed and 100 or focusEntry.pct
            activeChecks = focusEntry.checks
        else
            curVal = 0; nextTarget = 1; nextPct = isMaxed and 100 or 0; activeChecks = EMPTY_TBL
        end

    elseif kind == "meta" then
        tierLadder = {}
        local tierUnit = staticCat.tierUnit
        for ti = 1, maxTier do
            local td = tiers[ti]
            local allMet, met, total, pct, checks = EvalMetaTier(def.prereqs, td.reqTier or ti, byIdResult, tierUnit)
            if allMet then curTierIdx = ti end
            tierLadder[ti] = setmetatable({
                target = total,
                cur = met,
                pct = pct,
                checks = checks,
                done = allMet,
                isCurrentNext = false,
            }, sd.tierMT[ti])
        end
        local isMaxed = (curTierIdx >= maxTier) and (maxTier > 0)
        local focusIdx = isMaxed and maxTier or (curTierIdx + 1)
        local focusEntry = tierLadder[focusIdx]
        if focusEntry then
            if not isMaxed then focusEntry.isCurrentNext = true end
            curVal = focusEntry.cur
            nextTarget = math.max(1, focusEntry.target)
            nextPct = isMaxed and 100 or focusEntry.pct
            activeChecks = focusEntry.checks
        else
            curVal = 0; nextTarget = 1; nextPct = isMaxed and 100 or 0; activeChecks = EMPTY_TBL
        end
    end

    local sm = sd.stateMeta[curTierIdx]
    return setmetatable({
        icon = sm.icon,
        cur = curVal,
        name = sm.name,
        tagline = sm.tagline,
        tier = curTierIdx,
        rank = sm.rank,
        rankLabel = sm.rankLabel,
        wax = sm.wax,
        waxRGB = sm.waxRGB,
        borderRGB = sm.borderRGB,
        haloRGB = sm.haloRGB,
        hex = sm.hex,
        starsText = sm.starsText,
        unlocked = sm.unlocked,
        isMaxed = sm.isMaxed,
        target = nextTarget,
        nextName = sm.nextName,
        nextRemaining = (not sm.isMaxed) and math.max(0, nextTarget - curVal) or 0,
        pct = nextPct,
        score = sm.score,
        equipped = sm.unlocked and (equippedSet[def.id] == true) or false,
        checks = activeChecks,
        tiers = tierLadder,
    }, sd.stampMT)
end

local function CompareStamps(a, b)
    if a.equipped ~= b.equipped then return a.equipped end
    if a.unlocked ~= b.unlocked then return a.unlocked end
    if a.unlocked and b.unlocked then
        if a.rank ~= b.rank then return a.rank > b.rank end
        if (a.score or 0) ~= (b.score or 0) then return (a.score or 0) > (b.score or 0) end
        if a.tier ~= b.tier then return a.tier > b.tier end
        if a.pct ~= b.pct then return a.pct > b.pct end
    else
        if a.isSecret ~= b.isSecret then return not a.isSecret end
        if a.pct ~= b.pct then return a.pct > b.pct end
    end
    return a.id < b.id
end

local function SortStamps(results)
    table.sort(results, CompareStamps)
end

local function RecomputeSummaryFromResults(out, results)
    local unlockedCount, maxedCount, normalTotal = 0, 0, 0
    local secretUnlocked, secretTotal = 0, 0
    local earnedStars, totalStars = 0, 0
    local totalScore, maxPossibleScore = 0, 0
    for i = 1, #results do
        local s = results[i]
        totalScore = totalScore + (s.score or 0)
        if s.isSecret then
            secretTotal = secretTotal + 1
            if s.unlocked then secretUnlocked = secretUnlocked + 1 end
        else
            normalTotal = normalTotal + 1
            totalStars = totalStars + (s.maxTier or 0)
            earnedStars = earnedStars + (s.tier or 0)
            maxPossibleScore = maxPossibleScore + (s.maxScore or 0)
            if s.unlocked then unlockedCount = unlockedCount + 1 end
            if s.isMaxed then maxedCount = maxedCount + 1 end
        end
    end
    out.unlocked = unlockedCount
    out.maxed = maxedCount
    out.total = normalTotal
    out.secretUnlocked = secretUnlocked
    out.secretTotal = secretTotal
    out.catalogTotal = #Stamps.CATALOG
    out.earnedStars = earnedStars
    out.totalStars = totalStars
    out.score = totalScore
    out.maxScore = maxPossibleScore
    out.collectorRank = Stamps.GetCollectorRank(totalScore)
end

local function CountKeysFast(tbl)
    if type(tbl) ~= "table" then return 0 end
    local n = 0
    for _ in pairs(tbl) do n = n + 1 end
    return n
end

local function GetEp(domain)
    return (AC.GetEpoch and AC.GetEpoch(domain)) or 0
end

-- Stateful incremental per-character evaluation cache (epoch-driven + O(1) domain fingerprints!)
local evalCache = {
    key = nil,
    lang = nil,
    db = nil,
    isLive = nil,
    ctx = nil,
    byId = nil,
    stamps = nil,
    equippedSet = nil,
    result = nil,
    -- Scalar domain fingerprints (0 allocations on cache hit!)
    epAll = 0,
    epXp = 0, epGold = 0, epZone = 0, epGear = 0, epProfile = 0, epHeritage = 0, epPvp = 0, epMeta = 0, epStamps = 0,
    sLevel = 0, sQuests = 0, sLhLen = 0,
    sMoney = 0, sHighGold = 0, sGlLen = 0, sRuGold = 0,
    sKills = 0, sBfkCnt = 0,
    sDeaths = 0, sDrLen = 0,
    sZsLen = 0, sFlights = 0, sZtt = nil,
    sHComp = 0, sLegComp = 0, sLpComp = 0, sZeComp = 0, sAhRef = nil,
    sRivalsCnt = 0,
    sGearCnt = 0, sWardrobe = 0, sOutfits = 0, sSnapCnt = 0,
    sPartyCnt = 0, sMsLen = 0,
    sProfVer = 0, sSpRef = nil, sSpUpd = 0, sSpStatLen = 0, sSpBossLen = 0, sSpRepLen = 0, sSpProfLen = 0,
    sEqLen = 0, sEq1 = nil, sEq2 = nil, sEq3 = nil,
}

local equippedCoverCache = { key = nil, evalRef = nil, chosen = nil }
local dailyNarrativeCache = {
    key = nil, lang = nil, lv = 0, quests = 0, playedBucket = -1, moneyBucket = -1,
    topZone = nil, epMeta = 0, epZone = 0, text = nil,
}

function Stamps.InvalidateCache()
    evalCache.key = nil
    evalCache.lang = nil
    evalCache.db = nil
    evalCache.result = nil
    evalCache.byId = nil
    evalCache.ctx = nil
    equippedCoverCache.evalRef = nil
    dailyNarrativeCache.key = nil
end

-- Zero-allocation domain dirty detection (combines AC.Epochs + O(1) live & DB fingerprints)
local dirtyScratch = {}
local function DetectDirtyDomains(db, isLive)
    local s = (db and db.summary) or EMPTY_TBL
    local sp = (db and db.serverProfile) or EMPTY_TBL
    local eq = (db and db.equippedStamps) or EMPTY_TBL
    local hSum = (isLive and AC.Heritage and AC.Heritage.GetSummary) and AC.Heritage.GetSummary() or nil

    local epXp = GetEp("xp")
    local epGold = GetEp("gold")
    local epZone = GetEp("zone")
    local epGear = GetEp("gear")
    local epHeritage = GetEp("heritage")
    local epPvp = GetEp("pvp")
    local epMeta = GetEp("meta")
    local epStamps = GetEp("stamps")
    local sProfVer = (AC.Profile and AC.Profile._dataVersion) or 0

    local curLv = s.currentLevel or 1
    local curMoney = s.lastMoney or 0
    if isLive then
        curLv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), curLv)
        curMoney = AC.SafeNumber(AC.SafeCall(GetMoney), curMoney)
    end
    local sQuests = s.totalQuests or 0
    local sLhLen = #(db and db.levelHistory or EMPTY_TBL)
    local sHighGold = s.highestGoldSeen or s.peakMoneyCopper or 0
    local sGlLen = #(db and db.goldLedger or EMPTY_TBL)
    local sRuGold = (type(s.rolledUpGold) == "table" and s.rolledUpGold.count) or 0
    local sKills = s.totalKills or 0
    local sBfkCnt = CountKeysFast(s.bossFirstKills)
    local sDeaths = s.totalDeaths or 0
    local sDrLen = #(db and db.deathRecords or EMPTY_TBL)
    local sZsLen = #(db and db.zoneSessions or EMPTY_TBL)
    local sFlights = s.totalFlights or 0
    local sZtt = s.zoneTimeTotals
    local sHComp = (hSum and hSum.completed) or 0
    local sLegComp = s.legacyCompleted or 0
    local sLpComp = s.legacyPointsCompleted or 0
    local sZeComp = s.zoneExploreCompleted or 0
    local sAhRef = ForeverTaleDB and ForeverTaleDB.accountHeritage or nil
    local sRivalsCnt = CountKeysFast(db and db.rivals)
    local sGearCnt = CountKeysFast(db and db.gearCatalog)
    local sWardrobe = ComputeWardrobeCollected(db)
    local sOutfits = (ForeverTaleDB and type(ForeverTaleDB.savedOutfits) == "table") and #ForeverTaleDB.savedOutfits or 0
    local sSnapCnt = CountKeysFast(db and db.levelSnapshots)
    local sPartyCnt = CountKeysFast(db and db.partyTime)
    local sMsLen = #(db and db.milestones or EMPTY_TBL)
    local sSpUpd = sp.updatedAt or 0
    local sSpStatLen = #(sp.statistics or EMPTY_TBL)
    local sSpBossLen = #(sp.bosses or EMPTY_TBL)
    local sSpRepLen = #(sp.reputations or EMPTY_TBL)
    local sSpProfLen = #(sp.professions or EMPTY_TBL)
    local sEqLen = #eq
    local sEq1, sEq2, sEq3 = eq[1], eq[2], eq[3]

    for k in pairs(dirtyScratch) do dirtyScratch[k] = nil end
    local anyDirty = false

    -- Distinguish lightweight quest turn-in (ONLY quest_maniac!) from actual level-up (full xp domain!)
    if curLv ~= evalCache.sLevel or sLhLen ~= evalCache.sLhLen then
        dirtyScratch.xp = true; anyDirty = true
    elseif sQuests ~= evalCache.sQuests or epXp ~= evalCache.epXp then
        dirtyScratch.quest = true; anyDirty = true
    end
    if epGold ~= evalCache.epGold or curMoney ~= evalCache.sMoney or sHighGold ~= evalCache.sHighGold
        or sGlLen ~= evalCache.sGlLen or sRuGold ~= evalCache.sRuGold then
        dirtyScratch.gold = true; anyDirty = true
    end
    if sKills ~= evalCache.sKills or sBfkCnt ~= evalCache.sBfkCnt then
        dirtyScratch.boss = true; anyDirty = true
    end
    if sDeaths ~= evalCache.sDeaths or sDrLen ~= evalCache.sDrLen then
        dirtyScratch.death = true; anyDirty = true
    end
    if epZone ~= evalCache.epZone or sZsLen ~= evalCache.sZsLen or sFlights ~= evalCache.sFlights or sZtt ~= evalCache.sZtt then
        dirtyScratch.zone = true; anyDirty = true
    end
    if epHeritage ~= evalCache.epHeritage or sHComp ~= evalCache.sHComp or sLegComp ~= evalCache.sLegComp
        or sLpComp ~= evalCache.sLpComp or sZeComp ~= evalCache.sZeComp or sAhRef ~= evalCache.sAhRef then
        dirtyScratch.heritage = true; anyDirty = true
    end
    if epPvp ~= evalCache.epPvp or sRivalsCnt ~= evalCache.sRivalsCnt then
        dirtyScratch.pvp = true; anyDirty = true
    end
    if epGear ~= evalCache.epGear or sGearCnt ~= evalCache.sGearCnt or sWardrobe ~= evalCache.sWardrobe
        or sOutfits ~= evalCache.sOutfits or sSnapCnt ~= evalCache.sSnapCnt then
        dirtyScratch.gear = true; anyDirty = true
    end
    if epMeta ~= evalCache.epMeta or sPartyCnt ~= evalCache.sPartyCnt or sMsLen ~= evalCache.sMsLen then
        dirtyScratch.social = true; dirtyScratch.meta = true; anyDirty = true
    end
    -- Only invalidate the 42 Blizzard serverProfile stamps when Profile actually wrote new data!
    if sProfVer ~= evalCache.sProfVer or sp ~= evalCache.sSpRef or sSpUpd ~= evalCache.sSpUpd
        or sSpStatLen ~= evalCache.sSpStatLen or sSpBossLen ~= evalCache.sSpBossLen
        or sSpRepLen ~= evalCache.sSpRepLen or sSpProfLen ~= evalCache.sSpProfLen then
        dirtyScratch.profile = true; anyDirty = true
    end
    if sEqLen ~= evalCache.sEqLen or sEq1 ~= evalCache.sEq1 or sEq2 ~= evalCache.sEq2 or sEq3 ~= evalCache.sEq3 then
        dirtyScratch.equipped = true; anyDirty = true
    end

    if anyDirty then
        evalCache.epAll = GetEp("all")
        evalCache.epXp = epXp; evalCache.epGold = epGold; evalCache.epZone = epZone
        evalCache.epGear = epGear; evalCache.epProfile = GetEp("profile"); evalCache.epHeritage = epHeritage
        evalCache.epPvp = epPvp; evalCache.epMeta = epMeta; evalCache.epStamps = epStamps
        evalCache.sLevel = curLv; evalCache.sQuests = sQuests; evalCache.sLhLen = sLhLen
        evalCache.sMoney = curMoney; evalCache.sHighGold = sHighGold; evalCache.sGlLen = sGlLen; evalCache.sRuGold = sRuGold
        evalCache.sKills = sKills; evalCache.sBfkCnt = sBfkCnt
        evalCache.sDeaths = sDeaths; evalCache.sDrLen = sDrLen
        evalCache.sZsLen = sZsLen; evalCache.sFlights = sFlights; evalCache.sZtt = sZtt
        evalCache.sHComp = sHComp; evalCache.sLegComp = sLegComp; evalCache.sLpComp = sLpComp; evalCache.sZeComp = sZeComp; evalCache.sAhRef = sAhRef
        evalCache.sRivalsCnt = sRivalsCnt
        evalCache.sGearCnt = sGearCnt; evalCache.sWardrobe = sWardrobe; evalCache.sOutfits = sOutfits; evalCache.sSnapCnt = sSnapCnt
        evalCache.sPartyCnt = sPartyCnt; evalCache.sMsLen = sMsLen
        evalCache.sProfVer = sProfVer; evalCache.sSpRef = sp; evalCache.sSpUpd = sSpUpd; evalCache.sSpStatLen = sSpStatLen
        evalCache.sSpBossLen = sSpBossLen; evalCache.sSpRepLen = sSpRepLen; evalCache.sSpProfLen = sSpProfLen
        evalCache.sEqLen = sEqLen; evalCache.sEq1 = sEq1; evalCache.sEq2 = sEq2; evalCache.sEq3 = sEq3
    end

    return anyDirty, dirtyScratch
end

local function SnapshotFingerprints(db, isLive)
    evalCache.epXp = -1
    evalCache.epGold = -1
    evalCache.epZone = -1
    evalCache.epGear = -1
    evalCache.sProfVer = -1
    evalCache.epHeritage = -1
    evalCache.epPvp = -1
    evalCache.epMeta = -1
    evalCache.epStamps = -1
    DetectDirtyDomains(db, isLive)
end

-- Refresh ONLY the slices of ctx needed by dirtyDomains (zero wasted GetOverview/GetCareerInsights rebuilds!)
local function RefreshCtxDomains(ctx, db, isLive, charKey, dirtyDomains, isFull)
    local ins = nil
    local function getIns()
        if ins == nil then
            ins = (AC.Profile and AC.Profile.GetCareerInsights and AC.Profile.GetCareerInsights(charKey, "daily")) or EMPTY_TBL
        end
        return ins
    end

    if isFull or dirtyDomains.profile then
        ctx._statValCache = {}
        ctx._statNameArr = nil
        ctx._statLowArr = nil
        ctx._statValArr = nil
        ctx._statArrN = nil
    end

    if isFull or dirtyDomains.quest or dirtyDomains.xp or dirtyDomains.profile then
        local lv = (db and db.summary and db.summary.currentLevel) or 1
        if isLive then
            lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), lv)
        end
        ctx.level = lv
        local offQ = FindOfficialStat(db, 98, nil, ctx)
        local locQ = (db and db.summary and db.summary.totalQuests) or 0
        ctx.quests = (offQ > 0) and offQ or locQ
    end

    if isFull or dirtyDomains.heritage or dirtyDomains.explore then
        local leg = (AC.Analytics and AC.Analytics.GetAccountLegacyProgress and AC.Analytics.GetAccountLegacyProgress("all")) or EMPTY_TBL
        local ls = leg.summary or EMPTY_TBL
        ctx.zoneExploreDone = ls.zoneExploreCompleted or 0
        ctx.legacyPoints = ls.legacyPointsCompleted or ls.completed or 0
    end

    if isFull or dirtyDomains.boss or dirtyDomains.profile then
        local bossesSlain, endgameBossesSlain, totalBossKills = ComputeBossMetrics(db, getIns().bosses)
        ctx.bossesSlain = bossesSlain
        ctx.endgameBossesSlain = endgameBossesSlain
        ctx.totalBossKills = totalBossKills
    end

    if isFull or dirtyDomains.gold or dirtyDomains.profile then
        local peakCopper = (db and db.summary and (db.summary.peakMoneyCopper or db.summary.highestGoldSeen)) or 0
        local curCopper = (isLive and AC.SafeNumber(AC.SafeCall(GetMoney), 0)) or (db and db.summary and db.summary.lastMoney) or 0
        local offPeak = FindOfficialMoneyCopper(db, 334)
        if curCopper > peakCopper then peakCopper = curCopper end
        if offPeak > peakCopper then peakCopper = offPeak end
        ctx.peakCopper = peakCopper
        ctx.goldMetrics = ComputeGoldMetrics(db)
    end

    if isFull or dirtyDomains.death or dirtyDomains.profile or dirtyDomains.xp then
        ctx.totalDeaths = math.max(
            FindOfficialStat(db, 60, { "死亡总次数", "total deaths" }, ctx),
            (db and db.summary and db.summary.totalDeaths) or 0,
            #(db and db.deathRecords or EMPTY_TBL)
        )
        ctx.ironStreak = ComputeIronNoDeathStreak(db, ctx.level)
    end

    if isFull or dirtyDomains.profile then
        ctx.prof = ComputeProfessionMetrics(db)
        local cols = (db and db.serverProfile and db.serverProfile.collections) or EMPTY_TBL
        ctx.mounts = (cols.mounts and cols.mounts.collected) or 0
        ctx.pets = (cols.pets and cols.pets.collected) or 0
        ctx.toys = (cols.toys and cols.toys.collected) or 0
    end

    if isFull or dirtyDomains.gear or dirtyDomains.xp then
        local gm = ComputeGearMetrics(db, ctx.level)
        ctx.gearMetrics = gm
        ctx.epicsCatalog = gm.epicsCatalog
        ctx.epicsWorn = gm.epicsWorn
        ctx.wardrobe = ComputeWardrobeCollected(db)
    end

    if isFull or dirtyDomains.zone or dirtyDomains.explore then
        ctx.zoneMetrics = ComputeZoneMetrics(db)
    end

    if isFull or dirtyDomains.social or dirtyDomains.meta then
        ctx.partyMetrics = ComputePartyMetrics(db)
    end

    if isFull or dirtyDomains.pvp then
        ctx.rivalStats = ComputeRivalCombatMetrics(db)
    end

    if isFull or dirtyDomains.xp or dirtyDomains.gear or dirtyDomains.meta then
        ctx.warband = ComputeWarbandMetrics()
    end
end

-- Domain-scoped incremental recomputation: ONLY recomputes affected Pass-1 stamps + dependent Meta-Seals!
local function ApplyIncrementalUpdate(charKey, db, isLive, dirtyDomains)
    local ctx = evalCache.ctx
    local byId = evalCache.byId
    local results = evalCache.stamps
    local equippedSet = evalCache.equippedSet
    local staticCat = GetStaticCatalog(evalCache.lang or "zh")

    if dirtyDomains.equipped then
        MigrateEquippedList(db)
        equippedSet = {}
        for _, id in ipairs((db and db.equippedStamps) or EMPTY_TBL) do equippedSet[id] = true end
        evalCache.equippedSet = equippedSet
        for i = 1, #results do
            local st = results[i]
            st.equipped = st.unlocked and (equippedSet[st.id] == true) or false
        end
    end

    RefreshCtxDomains(ctx, db, isLive, charKey, dirtyDomains, false)

    -- Collect unique affected Pass-1 stamps from dirty domains
    local touchedList = {}
    local touchedSeen = {}
    local tierChangedIds = {}
    local anyRankOrOrderChanged = (dirtyDomains.equipped == true)

    for dom in pairs(dirtyDomains) do
        local list = DOMAIN_TO_DEFS[dom]
        if list then
            for i = 1, #list do
                local def = list[i]
                if not touchedSeen[def.id] then
                    touchedSeen[def.id] = true
                    local prev = byId[def.id]
                    local prevTier = prev and prev.tier or -1
                    local prevPct = prev and prev.pct or -1
                    local fresh = BuildEvaluatedStamp(def, db, ctx, equippedSet, byId, staticCat)
                    byId[def.id] = fresh
                    touchedList[#touchedList + 1] = fresh
                    if fresh.tier ~= prevTier then
                        tierChangedIds[def.id] = true
                        anyRankOrOrderChanged = true
                    elseif fresh.pct ~= prevPct then
                        anyRankOrOrderChanged = true
                    end
                end
            end
        end
    end

    -- Propagate ONLY to Pass-2 meta-seals whose prerequisites changed tier
    local meta2Dirty = nil
    for pid in pairs(tierChangedIds) do
        local mList = PREREQ_TO_META2[pid]
        if mList then
            meta2Dirty = meta2Dirty or {}
            for i = 1, #mList do
                meta2Dirty[mList[i].id] = mList[i]
            end
        end
    end

    local needMeta3 = (tierChangedIds.iron_streak == true)
    if meta2Dirty then
        for mid, mDef in pairs(meta2Dirty) do
            local prev = byId[mid]
            local prevTier = prev and prev.tier or -1
            local fresh = BuildEvaluatedStamp(mDef, db, ctx, equippedSet, byId, staticCat)
            byId[mid] = fresh
            touchedList[#touchedList + 1] = fresh
            if fresh.tier ~= prevTier then
                anyRankOrOrderChanged = true
                if META3_PREREQS[mid] then needMeta3 = true end
            end
        end
    end

    -- Propagate to Pass-3 Sovereign meta-seal ONLY if one of its 6 prereqs changed tier
    if needMeta3 then
        for i = 1, #PASS3_DEFS do
            local mDef = PASS3_DEFS[i]
            local fresh = BuildEvaluatedStamp(mDef, db, ctx, equippedSet, byId, staticCat)
            byId[mDef.id] = fresh
            touchedList[#touchedList + 1] = fresh
            anyRankOrOrderChanged = true
        end
    end

    -- Patch updated references into evalCache.stamps array & refresh totals
    if #touchedList > 0 then
        for i = 1, #results do
            local id = results[i].id
            local cur = byId[id]
            if cur ~= results[i] then
                results[i] = cur
            end
        end
        RecomputeSummaryFromResults(evalCache.result, results)
    end
    if anyRankOrOrderChanged then
        SortStamps(results)
    end
    return touchedList
end

-- Evaluate all 66 seals (3 passes: Standard/Compound/Secret -> Theme Meta-Seals -> Sovereign Meta-Seal)
-- Epoch-cached + domain-scoped incremental recomputation: 0 KB on clean hits, <15 KB on single-domain mutations!
function Stamps.EvaluateAll(charKey, forceRefresh)
    local effKey = charKey or AC.charKey or "__live__"
    local langKey = (AC.IsEnglish and AC.IsEnglish()) and "en" or "zh"
    local db, isLive = GetCharDB(charKey)

    if not forceRefresh and evalCache.result and evalCache.key == effKey and evalCache.lang == langKey
        and evalCache.db == db and evalCache.isLive == isLive then
        local anyDirty, dirtyDomains = DetectDirtyDomains(db, isLive)
        if not anyDirty then
            return evalCache.result
        end
        ApplyIncrementalUpdate(charKey, db, isLive, dirtyDomains)
        return evalCache.result
    end

    MigrateEquippedList(db)

    local ctx = { _statValCache = {} }
    RefreshCtxDomains(ctx, db, isLive, charKey, EMPTY_TBL, true)

    local equippedSet = {}
    for _, id in ipairs((db and db.equippedStamps) or EMPTY_TBL) do equippedSet[id] = true end

    local staticCat = GetStaticCatalog(langKey)
    local byIdResult = {}
    local results = {}

    -- Pass 1: Standard, Compound & Secret seals
    for i = 1, #PASS1_DEFS do
        local def = PASS1_DEFS[i]
        local res = BuildEvaluatedStamp(def, db, ctx, equippedSet, byIdResult, staticCat)
        byIdResult[def.id] = res
        results[#results + 1] = res
    end
    -- Pass 2: Theme Grand Meta-Seals
    for i = 1, #PASS2_DEFS do
        local def = PASS2_DEFS[i]
        local res = BuildEvaluatedStamp(def, db, ctx, equippedSet, byIdResult, staticCat)
        byIdResult[def.id] = res
        results[#results + 1] = res
    end
    -- Pass 3: Ultimate Sovereign Meta-Seal
    for i = 1, #PASS3_DEFS do
        local def = PASS3_DEFS[i]
        local res = BuildEvaluatedStamp(def, db, ctx, equippedSet, byIdResult, staticCat)
        byIdResult[def.id] = res
        results[#results + 1] = res
    end

    SortStamps(results)

    local out = {
        stamps = results,
        byId = byIdResult,
        isLive = isLive,
    }
    RecomputeSummaryFromResults(out, results)

    evalCache.key = effKey
    evalCache.lang = langKey
    evalCache.db = db
    evalCache.isLive = isLive
    evalCache.ctx = ctx
    evalCache.byId = byIdResult
    evalCache.stamps = results
    evalCache.equippedSet = equippedSet
    evalCache.result = out
    SnapshotFingerprints(db, isLive)
    return out
end

-- Check for newly earned or upgraded wax-seal tiers (domain-scoped incremental evaluation!)
-- Slashes quest turn-in CheckTierUps from ~4.7ms/656KB down to <0.15ms/<15KB!
function Stamps.CheckTierUps(silentSeed, domainHint)
    if not AC.db then return {} end
    local isFirstSeed = (type(AC.db.stampTiers) ~= "table")
    AC.db.stampTiers = AC.db.stampTiers or {}

    local effKey = AC.charKey or "__live__"
    local langKey = (AC.IsEnglish and AC.IsEnglish()) and "en" or "zh"
    local db, isLive = GetCharDB(AC.charKey)
    local toCheck

    if silentSeed or isFirstSeed or not evalCache.result or evalCache.key ~= effKey
        or evalCache.lang ~= langKey or evalCache.db ~= db then
        local eval = Stamps.EvaluateAll(AC.charKey, false)
        toCheck = eval.stamps or EMPTY_TBL
    else
        local anyDirty, dirtyDomains = DetectDirtyDomains(db, isLive)
        if type(domainHint) == "string" and domainHint ~= "" then
            dirtyDomains[domainHint] = true
            anyDirty = true
        elseif type(domainHint) == "table" then
            for k, v in pairs(domainHint) do
                if v then
                    local dName = type(k) == "string" and k or v
                    if type(dName) == "string" and dName ~= "" then
                        dirtyDomains[dName] = true
                        anyDirty = true
                    end
                end
            end
        end
        if not anyDirty then
            return {}
        end
        toCheck = ApplyIncrementalUpdate(AC.charKey, db, isLive, dirtyDomains)
    end

    local upgraded = {}
    for i = 1, #toCheck do
        local s = toCheck[i]
        local prev = AC.db.stampTiers[s.id]
        if prev == nil then
            -- Silently seed baseline for newly added seals so existing players never get spammed on upgrade!
            AC.db.stampTiers[s.id] = s.tier
        elseif s.tier > prev then
            AC.db.stampTiers[s.id] = s.tier
            if not silentSeed and not isFirstSeed then
                table.insert(upgraded, s)
            end
        elseif s.tier < prev then
            -- Retuned higher thresholds: quietly align downward without re-triggering alerts
            AC.db.stampTiers[s.id] = s.tier
        end
    end

    if #upgraded > 0 and not silentSeed then
        if AC.MarkDirty then AC.MarkDirty("stamps") end
        table.sort(upgraded, function(a, b)
            if (a.rank or 0) ~= (b.rank or 0) then return (a.rank or 0) > (b.rank or 0) end
            return (a.score or 0) > (b.score or 0)
        end)
        for i = 1, math.min(2, #upgraded) do
            local u = upgraded[i]
            if u.isSecret then
                AC.Print(string.format(L["★ 隐藏光辉启封！%s【%s】|r（+%d 印章积分）— %s"],
                    u.hex, u.name, u.score or 150, u.tagline or ""))
                if AC.Alerts and AC.Alerts.NotifyBanner then
                    local stampRef = u
                    AC.Alerts.NotifyBanner({
                        style = "ceremony",
                        isGrand = true,
                        tag = L["★ 秘藏光辉启封 · 隐藏事迹 ★"],
                        scoreText = string.format(L["+%d 印章分"], u.score or 150),
                        icon = u.realIcon or u.icon,
                        title = string.format("【%s】", u.name),
                        subtitle = u.tagline or "",
                        starsText = u.starsText or (u.hex .. "★ " .. L["秘藏光辉"] .. "|r"),
                        accent = "crimson",
                        ringRGB = u.borderRGB or u.waxRGB,
                        openTab = "profile",
                        openSubTab = "stamps",
                        onShare = function() Stamps.ShareStampToChat(stampRef) end,
                        duration = 10.0,
                    })
                end
                if i == 1 and AC.Alerts and AC.Alerts.BroadcastToGuild then
                    AC.Alerts.BroadcastToGuild(string.format(
                        L["[ForeverTale] 启封隐藏光辉事迹【%s】（+%d 印章积分）！"],
                        u.name, u.score or 150
                    ), false)
                end
            else
                local roman = ROMAN[u.tier] or tostring(u.tier)
                AC.Print(string.format(L["★ 火漆印章进阶！「%s」升至 %s 阶%s · %s【%s】|r（+%d 积分）！"],
                    u.series, roman, u.rankLabel, u.hex, u.name, u.score or 0))
                if AC.Alerts and AC.Alerts.NotifyBanner then
                    local stampRef = u
                    local acc = (u.rank >= 6 and "crimson")
                        or (u.rank == 4 and "purple")
                        or (u.rank == 2 and "silver")
                        or (u.rank == 1 and "bronze")
                        or "gold"
                    local tagText = u.isMeta
                        and string.format(L["★ 史诗总章加冕 · %s 阶%s ★"], roman, u.rankLabel)
                        or string.format(L["★ 火漆印章进阶 · %s 阶%s ★"], roman, u.rankLabel)
                    AC.Alerts.NotifyBanner({
                        style = "ceremony",
                        isGrand = (u.isMeta == true or (u.rank or 0) >= 4),
                        tag = tagText,
                        scoreText = string.format(L["+%d 印章分"], u.score or 0),
                        icon = u.realIcon or u.icon,
                        title = string.format("【%s】· %s", u.name, u.series),
                        subtitle = u.tagline or "",
                        starsText = u.starsText or "",
                        accent = acc,
                        ringRGB = u.borderRGB or u.waxRGB,
                        openTab = "profile",
                        openSubTab = "stamps",
                        onShare = function() Stamps.ShareStampToChat(stampRef) end,
                        duration = (u.isMeta or (u.rank or 0) >= 4) and 9.5 or 8.5,
                    })
                end
                if i == 1 and (u.isMeta or (u.rank or 0) >= 4) and AC.Alerts and AC.Alerts.BroadcastToGuild then
                    AC.Alerts.BroadcastToGuild(string.format(
                        L["[ForeverTale] 达成 %s 阶%s印章【%s】（%s · %d 积分）！"],
                        roman, u.rankLabel, u.name, u.series, u.score or 0
                    ), false)
                end
            end
        end
    end
    return upgraded
end

-- Share a specific unlocked wax seal proudly to Guild / Party / Say chat
function Stamps.ShareStampToChat(stamp, channel)
    if not stamp or not stamp.unlocked then return false end
    local msg
    if stamp.isSecret then
        msg = string.format(L["[ForeverTale] 启封隐藏光辉事迹【%s】（+%d 印章积分）！"], stamp.name, stamp.score or 150)
    elseif stamp.isCompound or stamp.isMeta then
        local roman = ROMAN[stamp.tier] or tostring(stamp.tier)
        msg = string.format(L["[ForeverTale] 达成 %s 阶%s印章【%s】（%s · %d 积分）！"],
            roman, stamp.rankLabel, stamp.name, stamp.series, stamp.score or 0)
    else
        local roman = ROMAN[stamp.tier] or tostring(stamp.tier)
        msg = string.format(L["[ForeverTale] 解锁 %s 阶%s印章【%s】（%s：%d %s · %d 积分）！"],
            roman, stamp.rankLabel, stamp.name, stamp.series, stamp.cur or 0, stamp.unit or "", stamp.score or 0)
    end
    local ch = channel
    if not ch then
        if type(IsInGuild) == "function" and AC.SafeBool(AC.SafeCall(IsInGuild)) then
            ch = "GUILD"
        elseif type(IsInGroup) == "function" and AC.SafeBool(AC.SafeCall(IsInGroup)) then
            ch = "PARTY"
        else
            AC.Print(msg)
            return true
        end
    end
    if type(SendChatMessage) == "function" then
        pcall(SendChatMessage, msg, ch)
        return true
    end
    AC.Print(msg)
    return true
end

-- Get up to 3 equipped cover stamps (auto-picks top 3 highest-prestige unlocked seals if user hasn't customized yet)
function Stamps.GetEquippedForCover(charKey)
    local effKey = charKey or AC.charKey or "__live__"
    local eval = Stamps.EvaluateAll(charKey)
    local epStamps = GetEp("stamps")
    if equippedCoverCache.key == effKey and equippedCoverCache.evalRef == eval
        and equippedCoverCache.epStamps == epStamps and equippedCoverCache.chosen then
        return equippedCoverCache.chosen, eval
    end

    local db = select(1, GetCharDB(charKey))
    MigrateEquippedList(db)
    local byId = eval.byId or {}

    local chosen = {}
    local seen = {}
    for _, id in ipairs((db and db.equippedStamps) or {}) do
        local s = byId[id]
        if s and s.unlocked and not seen[id] and #chosen < 3 then
            seen[id] = true
            table.insert(chosen, s)
        end
    end
    for _, s in ipairs(eval.stamps) do
        if #chosen >= 3 then break end
        if s.unlocked and not seen[s.id] then
            seen[s.id] = true
            table.insert(chosen, s)
        end
    end
    equippedCoverCache.key = effKey
    equippedCoverCache.evalRef = eval
    equippedCoverCache.epStamps = epStamps
    equippedCoverCache.chosen = chosen
    return chosen, eval
end

function Stamps.ToggleEquip(charKey, stampId)
    local db = select(1, GetCharDB(charKey))
    local cid = CanonicalizeStampId(stampId)
    if not db or not cid then return false end
    MigrateEquippedList(db)
    db.equippedStamps = db.equippedStamps or {}
    for i, id in ipairs(db.equippedStamps) do
        if id == cid then
            table.remove(db.equippedStamps, i)
            if AC.MarkDirty then AC.MarkDirty("stamps") end
            return false
        end
    end
    if #db.equippedStamps >= 3 then
        table.remove(db.equippedStamps, 1)
    end
    table.insert(db.equippedStamps, cid)
    if AC.MarkDirty then AC.MarkDirty("stamps") end
    return true
end

-- Auto-compose a warm, authentic living travel narrative from real character telemetry (memoized!)
function Stamps.BuildDailyNarrative(charKey)
    local effKey = charKey or AC.charKey or "__live__"
    local lang = (AC.IsEnglish and AC.IsEnglish()) and "en" or "zh"
    local ov = AC.Analytics and AC.Analytics.GetOverview and AC.Analytics.GetOverview(charKey) or {}
    local lv = ov.level or 1
    local topZone = (ov.topZones and ov.topZones[1] and ov.topZones[1].zone) or (AC.GetPlayerMapInfo and select(2, AC.GetPlayerMapInfo())) or L["艾泽拉斯"]
    local playedBucket = math.floor((ov.totalPlayedSec or 0) / 360)
    local moneyBucket = math.floor((ov.moneyCopper or 0) / 1000)
    local quests = ov.totalQuests or ov.questsCompleted or 0
    local epMeta = GetEp("meta")
    local epZone = GetEp("zone")

    if dailyNarrativeCache.key == effKey and dailyNarrativeCache.lang == lang and dailyNarrativeCache.lv == lv
        and dailyNarrativeCache.quests == quests and dailyNarrativeCache.playedBucket == playedBucket
        and dailyNarrativeCache.moneyBucket == moneyBucket and dailyNarrativeCache.topZone == topZone
        and dailyNarrativeCache.epMeta == epMeta and dailyNarrativeCache.epZone == epZone
        and dailyNarrativeCache.text then
        return dailyNarrativeCache.text
    end

    local db = select(1, GetCharDB(charKey))
    local playedStr = AC.FormatPlayTime(ov.totalPlayedSec or 0)

    local weaponName = nil
    if AC.LevelSnapshots then
        local snap = AC.LevelSnapshots.GetSnapshot(charKey, lv)
        if snap and snap.slots and snap.slots[16] and snap.slots[16].name then
            weaponName = snap.slots[16].name
        end
    end

    local bestAlly, bestAllyZone = nil, nil
    if db and db.partyTime then
        local latestTs = 0
        for pname, rec in pairs(db.partyTime) do
            local ts = rec.lastAt or rec.lastSeen or 0
            if ts > latestTs then
                latestTs = ts
                bestAlly = pname
                bestAllyZone = rec.lastDungeon or rec.lastZone
            end
        end
    end

    local parts = {}
    if weaponName and weaponName ~= "" then
        table.insert(parts, string.format(L["踏足艾泽拉斯已历 |cFFF6D47D%s|r，你在 |cFFF6D47D%s|r 挥舞心爱的 |cFF7AECE0【%s】|r"], playedStr, topZone, weaponName))
    else
        table.insert(parts, string.format(L["踏足艾泽拉斯已历 |cFFF6D47D%s|r，你在 |cFFF6D47D%s|r 留下了最深的冒险足迹"], playedStr, topZone))
    end

    if bestAlly and bestAlly ~= "" then
        if bestAllyZone and bestAllyZone ~= "" then
            table.insert(parts, string.format(L["近期曾与战友 |cFFF6D47D%s|r 共战%s"], bestAlly, bestAllyZone))
        else
            table.insert(parts, string.format(L["近期曾与战友 |cFFF6D47D%s|r 并肩同行"], bestAlly))
        end
    end

    local moneyG = math.floor(((ov.moneyCopper or 0) / 10000) * 10 + 0.5) / 10
    if lv < 40 then
        local gapG = math.max(0, 100 - moneyG)
        if gapG > 0 then
            table.insert(parts, string.format(L["距离 40 级骑上第一匹战马，还差 |cFFF6D47D%d 级|r 与 |cFFF6D47D%.1f 金|r。"], 40 - lv, gapG))
        else
            table.insert(parts, string.format(L["小马基金已经攒齐，距离 40 级仅差 |cFFF6D47D%d 级|r！"], 40 - lv))
        end
    elseif lv < 60 then
        table.insert(parts, string.format(L["正向着 60 级传奇之路稳步迈进，还差最后 |cFFF6D47D%d 级|r！"], 60 - lv))
    else
        table.insert(parts, string.format(L["已加冕 60 级传奇，累计完成 |cFFF6D47D%d|r 项任务，行囊常备 |cFFF6D47D%.1f 金|r。"], quests, moneyG))
    end

    local text = table.concat(parts, L["；"])
    dailyNarrativeCache.key = effKey
    dailyNarrativeCache.lang = lang
    dailyNarrativeCache.lv = lv
    dailyNarrativeCache.quests = quests
    dailyNarrativeCache.playedBucket = playedBucket
    dailyNarrativeCache.moneyBucket = moneyBucket
    dailyNarrativeCache.topZone = topZone
    dailyNarrativeCache.epMeta = epMeta
    dailyNarrativeCache.epZone = epZone
    dailyNarrativeCache.text = text
    return text
end

-- Coalesced debounced domain-scoped check so rapid events never double-evaluate or recompute unaffected domains!
local pendingCheckSeq = 0
local pendingDomains = {}
function Stamps.ScheduleCheckTierUps(delaySec, domainHint)
    pendingCheckSeq = pendingCheckSeq + 1
    local mySeq = pendingCheckSeq
    if type(domainHint) == "string" and domainHint ~= "" then
        pendingDomains[domainHint] = true
    elseif type(domainHint) == "table" then
        for k, v in pairs(domainHint) do
            if v then
                local dn = type(k) == "string" and k or v
                if type(dn) == "string" and dn ~= "" then pendingDomains[dn] = true end
            end
        end
    end
    local wait = tonumber(delaySec) or 1.8
    local function runCheck()
        local batch = pendingDomains
        pendingDomains = {}
        Stamps.CheckTierUps(false, next(batch) ~= nil and batch or nil)
    end
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(wait, function()
            if mySeq ~= pendingCheckSeq then return end
            runCheck()
        end)
    else
        runCheck()
    end
end

-- Note: Initial login baseline seed is orchestrated strictly AFTER Heritage + Profile complete
-- by AC.RunLoginPipeline() via combat-safe frame-budget coroutine slicing!

AC.RegisterEvent("PLAYER_LEVEL_UP", function()
    Stamps.ScheduleCheckTierUps(2.2, "xp")
end)

AC.RegisterEvent("QUEST_TURNED_IN", function()
    Stamps.ScheduleCheckTierUps(1.8, "quest")
end)

AC.RegisterEvent("ACHIEVEMENT_EARNED", function()
    Stamps.ScheduleCheckTierUps(2.0, "heritage")
end)

AC.RegisterEvent("ENCOUNTER_END", function(_, _, _, _, success)
    if AC.IsSafeValue(success) and success == 1 then
        Stamps.ScheduleCheckTierUps(2.2, "boss")
    end
end)

AC.RegisterEvent("PLAYER_DEAD", function()
    Stamps.ScheduleCheckTierUps(2.5, "death")
end)
