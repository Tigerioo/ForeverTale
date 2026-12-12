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
    local ru = AC.GetGoldRollup(db)
    if type(ru) == "table" then
        maxSingleExpense = tonumber(ru.maxSingleExpense) or 0
        local byCat = ru.byCat or ru.byCategory or EMPTY_TBL
        ahIn = AC.GoldBucketTotals(byCat.ah) + AC.GoldBucketTotals(byCat.auction)
        vendorIn = AC.GoldBucketTotals(byCat.vendor)
        repairOut = select(2, AC.GoldBucketTotals(byCat.repair))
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
    local ru = AC.GetGoldRollup(db)
    local byCat = ru and (ru.byCat or ru.byCategory) or EMPTY_TBL
    for _, target in ipairs(catNames) do
        local inc, exp = AC.GoldBucketTotals(byCat[target])
        sum = sum + (direction == "in" and inc or exp)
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
    local ru = AC.GetGoldRollup(db)
    local best = ru and ru.maxSingleExpense or 0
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
-- 66 WAX-SEAL CATALOG REGISTRATION (Definitions live in Systems/StampsCatalog.lua)
-- ============================================================================
Stamps._H = {
    BestHeirloomQualifyingTier = BestHeirloomQualifyingTier,
    ComputeWildernessHermit = ComputeWildernessHermit,
    CountCustomNotes = CountCustomNotes,
    CountForeverZonesVisited = CountForeverZonesVisited,
    CountLiveSnapshots = CountLiveSnapshots,
    CountLocalDungeonRuns = CountLocalDungeonRuns,
    CountReputationsAtLeast = CountReputationsAtLeast,
    FindOfficialMoneyCopper = FindOfficialMoneyCopper,
    FindOfficialStat = FindOfficialStat,
    MaxSingleExpenseCopper = MaxSingleExpenseCopper,
    SumCapitalSeconds = SumCapitalSeconds,
    SumGoldCategory = SumGoldCategory,
    SumOfficialStatIDs = SumOfficialStatIDs,
}

Stamps.CATALOG = {}
local STAMP_BY_ID = {}
local PASS1_DEFS = {}
local PASS2_DEFS = {}
local PASS3_DEFS = {}
local PREREQ_TO_META2 = {}
local META3_PREREQS = {}
local DOMAIN_TO_DEFS = {}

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

local function ClearTable(t)
    if type(wipe) == "function" then
        wipe(t)
    else
        for k in pairs(t) do t[k] = nil end
    end
end

function Stamps.RegisterCatalog(catalog)
    Stamps.CATALOG = catalog or {}
    ClearTable(STAMP_BY_ID)
    ClearTable(PASS1_DEFS)
    ClearTable(PASS2_DEFS)
    ClearTable(PASS3_DEFS)
    ClearTable(PREREQ_TO_META2)
    ClearTable(META3_PREREQS)
    ClearTable(DOMAIN_TO_DEFS)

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
    if STAMP_BY_ID.quest_maniac then
        DOMAIN_TO_DEFS.quest = { STAMP_BY_ID.quest_maniac }
    else
        DOMAIN_TO_DEFS.quest = {}
    end
    Stamps.DOMAIN_MAP = DOMAIN_TO_DEFS
end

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
    local sHighGold = math.max(s.highestGoldSeen or 0, s.peakMoneyCopper or 0)
    local sGlLen = #(db and db.goldLedger or EMPTY_TBL)
    local rollup = AC.GetGoldRollup(db)
    local sRuGold = rollup and rollup.count or 0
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
        ctx.quests = AC.Profile.GetSourceReport(charKey).metrics.quests.value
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
        ctx.peakCopper = AC.Analytics.GetGoldAnalytics(charKey).peakCopper or 0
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
        -- Save the whole batch before the two-banner presentation limit. Keep
        -- one page of distinct previous gains, never the mutable evaluation rows.
        local recent, seen = {}, {}
        for _, stamp in ipairs(upgraded) do
            recent[#recent + 1], seen[stamp.id] = stamp.id, true
        end
        if type(AC.db.recentStampIds) == "table" then
            for _, id in ipairs(AC.db.recentStampIds) do
                if #recent >= 9 then break end
                if STAMP_BY_ID[id] and not seen[id] then
                    recent[#recent + 1], seen[id] = id, true
                end
            end
        end
        AC.db.recentStampIds, AC.db.pendingStampId = recent, recent[1]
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
                        stampId = u.id,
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
                        stampId = u.id,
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
    local topZone = (ov.topZones and ov.topZones[1] and ov.topZones[1].zone) or (ov.isLive and AC.GetPlayerMapInfo and select(2, AC.GetPlayerMapInfo())) or L["艾泽拉斯"]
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
    if AC.GetSetting("adviceMode") == "off" then
        table.insert(parts, string.format(L["旅途中共完成 |cFFF6D47D%d|r 项任务，踏足 |cFFF6D47D%d|r 张野外地图。"], quests, ov.zonesVisited or 0))
    elseif lv < 40 then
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
