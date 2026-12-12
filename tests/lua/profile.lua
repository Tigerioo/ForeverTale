-- Run from the repository root with lua5.1 or luajit. No real saves are loaded.
local now, level, inCombat = 1700000000, 30, false
local timers = {}
time = function() return now end
date = function(fmt, t) return os.date("!" .. fmt, t) end
GetTime = time
UnitLevel = function() return level end
InCombatLockdown = function() return inCombat end
CreateFrame = function()
    return {
        RegisterEvent = function() end,
        SetScript = function(self, key, fn) self[key] = fn end,
    }
end
C_Timer = { After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end }
local function nextTimer()
    local t = assert(table.remove(timers, 1), "expected a scheduled job")
    now = math.max(now, t.at)
    t.fn()
end
local AC = {}
local function loadAddon(path)
    assert(loadfile("addon/ForeverTale/" .. path .. ".lua"))("ForeverTale", AC)
end
loadAddon("Core/Core")
loadAddon("Core/Analytics")
loadAddon("Systems/Profile")
local P, A = AC.Profile, AC.Analytics
local summary = { totalKills = 18, totalDeaths = 3, totalQuests = 10, currentLevel = 30, lastMoney = 4321 }
local db = { summary = summary, meta = { name = "Example" } }
local offline = {
    summary = { totalDeaths = 8, lastMoney = 123 },
    serverProfile = { statistics = { { id = 98, value = "321" } }, updatedAt = now },
}
AC.charKey, AC.db = "live", db
ForeverTaleDB = { characters = { live = db, alt = offline } }

local checks = 0
local function eq(actual, expected, msg)
    checks = checks + 1
    assert(actual == expected, msg .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

-- Reads do not trigger a blocking full-profile scan or mutate old saves.
eq(P.GetSourceReport().status, "unscanned", "no observations")
eq(A.GetOverview().totalKills, 18, "local fallback")
eq(P.GetSourceReport().metrics.quests.source, "tracked", "local source")
eq(db.serverProfile, nil, "no writes in diagnostics")
eq(P.GetSourceReport("alt").metrics.quests.value, 321, "legacy list")
eq(P.GetSourceReport("alt").metrics.quests.source, "cached", "offline origin")
eq(P.GetSourceReport("alt").metrics.quests.trackedKnown, false, "absent counter is not zero")
eq(P.GetSourceReport("alt").metrics.deaths.trackedKnown, true, "known counter")
eq(P.GetSourceReport("alt").metrics.quests.updatedAt, 0, "no invented time")
eq(offline.serverProfile.statMap, nil, "no writes to offline character")
eq(A.GetOverview("removed"), nil, "missing GUID is not the live player")
eq(P.GetSourceReport("removed").metrics.deaths.value, 0, "missing character isolation")
eq(P.GetCareerInsights().mobsKilled, 18, "career uses local kill fallback")
eq(P.GetCareerInsights("alt").deathsTotal, 8, "offline death fallback")
summary.totalKills = 19
eq(P.GetCareerInsights().mobsKilled, 19, "increment while native data unavailable")
eq(P.GetAccountCareerTotals().totalDeaths, 11, "account totals use each character's data")
summary.totalQuests = 11
eq(A.GetOverview().sources.quests.value, 11, "cache tracks fallback increments")
eq(P.GetCareerInsights().lifeWall[4].valueText, "11", "no fabricated quest percentage")

-- The character list used to display a false zero only on a cache hit.
GetMoney = function() error("unavailable") end
eq(A.ListCharacters()[1].moneyCopper, 4321, "money on first read")
eq(A.ListCharacters()[1].moneyCopper, 4321, "money on cached read")
eq(A.GetWarbandGoldSummary().totalCopper, 4444, "warband fallback")
GetMoney = function() return -1 end
eq(A.GetOverview().moneyCopper, 4321, "negative balance rejected")
eq(A.GetGoldAnalytics().currentCopper, 4321, "ledger rejects invalid balance")
GetMoney = function() return 0 end
eq(A.GetWarbandGoldSummary().totalCopper, 123, "genuine zero gold")

-- Completion flags have a different meaning from the lifetime quest statistic.
C_QuestLog = { GetAllCompletedQuestIDs = function() error("not ready") end }
GetQuestsCompleted = function(out) out[3], out[7], out[11] = true, true, false end
eq(P.ScanCompletedQuests(), 2, "legacy out-parameter fallback")
eq(P.GetSourceReport().metrics.quests.value, 11, "hidden flags do not replace totals")
eq(P.ScanNativeStatistics(), false, "unsupported client")
eq(P.GetSourceReport().status, "unsupported", "unsupported status")

local gold = "1,234|TInterface\\MoneyFrame\\UI-GoldIcon:0|t 56|TInterface\\MoneyFrame\\UI-SilverIcon:0|t 7|TInterface\\MoneyFrame\\UI-CopperIcon:0|t"
eq(P.ParseMoneyCopper(gold), 12345607, "currency thousands and icons")
eq(P.ParseMoneyCopper(gold .. " ???"), 0, "reject truncated money")
eq(P.ParseLeadNumber(" |cFF00FF001,234|r (Human) "), 1234, "colored statistic")
eq(P.ParseLeadNumber("12，345（野兽）"), 12345, "localized separator")
eq(P.ParseLeadNumber("1\194\160234\194\160567"), 1234567, "nonbreaking spaces")
eq(P.ParseLeadNumber("1,2"), 0, "malformed grouping")
local ids = { 98, 107, 60, 328, 1092, 64222, 98 }
local stats = { [98] = "0", [107] = "1,200", [60] = 0, [328] = gold, [1092] = "2", [64222] = 1 }
GetStatisticsCategoryList = function() return { 1 } end
GetCategoryNumAchievements = function() return #ids end
GetCategoryInfo = function() return "Statistics", 0 end
GetAchievementInfo = function(_, i)
    local id = ids[i]
    return id, id == 1092 and "Defeat Sample (Dungeon)" or "Test " .. id
end
GetStatistic = function(id)
    if stats[id] == "error" then error("loading") end
    return stats[id]
end
issecretvalue = function(v) return v == "restricted" end

eq(P.ScanNativeStatistics(), true, "initial complete scan")
local t1 = now
local sp = db.serverProfile
local report = P.GetSourceReport()
eq(report.status, "ready", "successful status")
eq(report.received, 6, "duplicate statistic IDs counted once")
eq(report.metrics.kills.value, 1200, "grouped number")
eq(report.metrics.quests.source, "official", "published zero is authoritative")
eq(report.metrics.deaths.value, 0, "numeric zero")
eq(A.GetOverview().totalDeaths, 0, "overview agrees")
eq(A.GetOverview().traits[1], "零阵亡纪录", "archetype agrees")
summary.totalQuests = 12
eq(A.GetOverview().sources.quests.tracked, 12, "tracked increments visible")
eq(A.GetOverview().totalQuests, 0, "cache honors official zero")
eq(P.GetOfficialBossKills("Sample"), 2, "boss lookup")
eq(P.GetCareerInsights().goldTotal, 12345607, "money in career")

now = now + 60
stats[98], stats[107], stats[60], stats[1092], stats[64222] = "7", "error", "restricted", "--", "5"
eq(P.ScanNativeStatistics(), true, "partial success")
local t2 = now
report = P.GetSourceReport()
eq(report.status, "partial", "partial status")
eq(report.retained, 3, "per-ID retention")
eq(report.metrics.kills.source, "cached", "cached after exception")
eq(report.metrics.deaths.source, "cached", "restricted value is not zero")
eq(report.metrics.kills.updatedAt, t1, "old timestamp")
eq(report.metrics.quests.updatedAt, t2, "fresh timestamp")
eq(P.GetOfficialBossKills("Sample"), 2, "boss retained")
eq(P.GetStatDelta(sp, 98, "daily"), 7, "zero baseline")
eq(P.GetStatDelta({ statMap = sp.statMap, statSnapshots = { daily = sp.statSnapshots.daily } }, 98, "level"),
    0, "absent level snapshots never reuse daily values")
eq(P.GetCareerInsights().lifeWall[1].delta, 4, "daily insight cached")
eq(#sp.statistics, 5, "retained list rows")

now = now + 60
stats[98], stats[107], stats[60], stats[328], stats[64222] = "3.5", nil, "1,23", "--", "loading"
eq(P.ScanNativeStatistics(), false, "full failure")
report = P.GetSourceReport()
eq(report.status, "failed", "error status")
eq(report.updatedAt, t2, "failed scan does not advance timestamp")
eq(report.metrics.quests.source, "cached", "superseded source")
eq(report.metrics.kills.updatedAt, t1, "older timestamp survives full failure")
eq(report.metrics.quests.value, 7, "malformed count rejected")
eq(report.retained, 6, "complete retention")
eq(P.GetCareerInsights().goldTotal, 12345607, "career preserved")

now = now + 86400
eq(P.GetStatDelta(sp, 98, "daily"), 0, "yesterday is not today's delta")
eq(P.GetCareerInsights().lifeWall[1].delta, 0, "midnight invalidates insight cache")
level = 31
eq(P.GetCareerInsights(nil, "level").lifeWall[1].delta, 0, "level boundary")
stats[98] = "9"
P.ScanNativeStatistics()
eq(sp.statSnapshots.daily.vals[107], nil, "no invented daily baseline")
eq(sp.statSnapshots.level.vals[60], nil, "no invented level baseline")
eq(P.GetSourceReport().metrics.kills.updatedAt, t1, "repeated retention")
stats[107], stats[60] = "1,211", "1"
P.ScanNativeStatistics()
eq(P.GetStatDelta(sp, 107, "daily"), 0, "first good reading seeds period")
eq(P.GetStatDelta(sp, 60, "level"), 0, "late level baseline")
for _, id in ipairs(ids) do stats[id] = "0" end
P.ScanNativeStatistics()
eq(#sp.statistics, 0, "all-zero scan clears older nonzero list")
eq(P.GetSourceReport().status, "ready", "full recovery")
eq(A.GetOverview().hasOfficialStats, true, "known zeros remain official")

-- One deferred request, two callers, zero combat scans.
inCombat = true
local completions = 0
local function callback(ok) if ok then completions = completions + 1 end end
stats[107] = "99"
eq(P.SyncNativeStatsIfDirty(true, callback), false, "deferred refresh")
P.SyncNativeStatsIfDirty(true, callback)
eq(P.GetSourceReport().pending, true, "pending flag")
eq(#timers, 0, "never poll in combat")
inCombat = false
AC.eventFrame:OnEvent("PLAYER_REGEN_ENABLED")
eq(#timers, 1, "one sliced job")
nextTimer()
eq(completions, 2, "both callers notified")
eq(P.GetSourceReport().pending, false, "completed flag")
eq(A.GetOverview().totalKills, 99, "post-combat refresh")
P.MarkStatsDirty()
P.MarkStatsDirty()
eq(#timers, 1, "burst coalescing")
stats[107] = "100"
nextTimer()
nextTimer()
eq(A.GetOverview().totalKills, 100, "throttled refresh")
eq(#timers, 0, "no idle polling")

-- A yield can separate reading data and committing the scan. Preserve
-- events arriving in that gap and prefer newer synchronous results.
local yieldImpl = AC.YieldIfOverBudget
AC.YieldIfOverBudget = function() coroutine.yield() end
stats[107] = "101"
local job = coroutine.create(function() P.ScanNativeStatistics(true) end)
assert(coroutine.resume(job))
eq(A.GetOverview().totalKills, 100, "no half-written scan")
stats[107] = "102"
P.ScanNativeStatistics(false)
assert(coroutine.resume(job))
eq(A.GetOverview().totalKills, 102, "superseded scan discarded")
stats[107] = "103"
job = coroutine.create(function() P.ScanNativeStatistics(true) end)
assert(coroutine.resume(job))
P.MarkStatsDirty()
stats[107] = "104"
assert(coroutine.resume(job))
AC.YieldIfOverBudget = yieldImpl
nextTimer()
nextTimer()
eq(A.GetOverview().totalKills, 104, "events during a scan are not lost")

-- Do not count unowned toys, truncate the total to 500, or erase a known
-- collection on an API outage.
C_ToyBox = {
    GetNumToys = function() return 505 end,
    GetNumTotalDisplayedToys = function() return 505 end,
}
P.ScanCollections()
eq(sp.collections.toys.available, false, "displayed count is not ownership")
C_ToyBox.GetToyFromIndex = function(i) return i end
PlayerHasToy = function(i) return i > 500 end
P.ScanCollections()
eq(sp.collections.toys.collected, 5, "full toy enumeration")
C_ToyBox.GetToyFromIndex = function() error("loading") end
P.ScanCollections()
eq(sp.collections.toys.collected, 5, "missing items do not erase known collection")

inCombat = true
stats[107] = "105"
P.ScanAll()
P.ScanAll()
eq(P.GetSourceReport().metrics.kills.value, 104, "full refresh deferred in combat")
eq(AC.GetSlicedJobStatus().activeCount, 1, "full refresh coalesced in combat")
inCombat = false
AC.eventFrame:OnEvent("PLAYER_REGEN_ENABLED")
nextTimer()
eq(P.GetSourceReport().metrics.kills.value, 105, "full refresh resumed")

-- A saved, successful scan is not a fresh read after a UI reload.
loadAddon("Systems/Profile")
eq(AC.Profile.GetSourceReport().status, "unscanned", "reload awaits verification")
eq(AC.Profile.GetSourceReport().metrics.kills.source, "cached", "reload marks saved observations")
eq(AC.Profile.GetSourceReport().metrics.kills.updatedAt, sp.statSync.updatedAt, "saved timestamp retained")

print("profile.lua: " .. checks .. " checks passed")
