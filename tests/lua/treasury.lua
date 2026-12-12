-- Synthetic balances in copper. Run from the repository root with Lua 5.1 or LuaJIT.
local AC, now, money, level = {}, 1700000000, 12500, 12
local DAY = 86400
time, GetTime, date = function() return now end, function() return now end, os.date
CreateFrame = function() return { SetScript = function() end, RegisterEvent = function() end } end
GetBuildInfo = function() return "1.60.1", "1", "", 16001 end
UnitGUID = function() return "Player-1-01" end
UnitName = function() return "Hero" end
UnitLevel = function() return level end
GetMoney = function() return money end
GetRealZoneText = function() return "Forest" end
C_Map = { GetBestMapForUnit = function() return 1 end }
C_Timer = { After = function() end, NewTicker = function() end }
issecretvalue = function(v) return v == "restricted" end
for _, file in ipairs({"Core/Core", "Core/Analytics", "Systems/Profile", "Systems/Tracker"}) do
    assert(loadfile("addon/ForeverTale/" .. file .. ".lua"))("ForeverTale", AC)
end
AC.Print = function() end
local function emit(event, ...)
    for _, fn in ipairs(assert(AC.handlers[event], event)) do fn(...) end
end
local gold = AC.Analytics.GetGoldAnalytics
local function totals(ga, income, expense)
    assert(ga.totalIn == income, "income: " .. tostring(ga.totalIn) .. " vs " .. income)
    assert(ga.totalOut == expense, "expense: " .. tostring(ga.totalOut) .. " vs " .. expense)
    assert(ga.netCopper == income - expense)
end
local function largest(entry, amount, category, lv, at)
    assert(entry and entry.amount == amount and entry.category == category)
    assert(entry.level == lv and entry.recordedAt == at)
end
local function row(at, delta, balance, cat, lv)
    return AC.MakeGoldRow(at, delta, balance, cat, lv, "Forest", 1)
end
local function alt(key, balance, ledger)
    local db = {
        summary = { lastMoney = balance, currentLevel = 30 },
        meta = { name = key, createdAt = now - 30 * DAY }, goldLedger = ledger or {},
    }
    ForeverTaleDB.characters[key] = db
    return db
end

-- An opening balance is not earned income. The live balance may change before
-- PLAYER_MONEY, including a real zero or a temporarily unreadable value.
emit("PLAYER_LOGIN")
local db = AC.db
local ga = gold()
totals(ga, 0, 0)
assert(ga.peakCopper == 12500 and ga.peakLevel == level and ga.peakAt == now)
assert(ga.currentCopper == 12500 and not ga.largestIn and not ga.largestOut)
assert(ga.weekNet == nil)
money = 0
assert(gold().currentCopper == 0 and gold().balanceKnown and gold().balanceLive)
money = "restricted"
assert(gold().currentCopper == 12500 and not gold().balanceLive)
money, now = 13000, now + 5
emit("PLAYER_MONEY")
totals(gold(), 500, 0)
money, now = 14123, now + 1
emit("PLAYER_MONEY")
assert(#db.goldLedger == 1, "rapid same-direction changes coalesce")
ga = gold()
totals(ga, 1623, 0)
assert(ga.peakCopper == 14123 and ga.peakAt == now and ga.peakLevel == level)
assert(db.summary.highestGoldSeen == 14123 and db.summary.highestGoldAt == now)
assert(db.summary.highestGoldLevel == level)
largest(ga.largestIn, 1623, "other", level, now)
money, now = 0, now + 1
emit("PLAYER_MONEY")
ga = gold()
totals(ga, 1623, 14123)
assert(ga.currentCopper == 0 and ga.peakCopper == 14123 and ga.peakAt == now - 1)
assert(ga.levelBars[1].value == 0 and ga.curve[#ga.curve] == 0)
largest(ga.largestOut, 14123, "other", level, now)

-- Existing peak-only saves have no evidence for the level or date of the peak.
db.summary.highestGoldSeen, db.summary.highestGoldAt, db.summary.highestGoldLevel = 70000, nil, nil
money, level, now = 70000, 13, now + 100
emit("PLAYER_LOGIN")
ga = gold()
assert(ga.peakCopper == 70000 and ga.peakAt == nil and ga.peakLevel == nil)
assert(db.summary.highestGoldAt == nil and db.summary.highestGoldLevel == nil)

-- An offline character's official lifetime peak is separate from its holdings,
-- tracked cash flow and total gold ever earned (#328).
local old = alt("old", 400)
old.summary.peakMoneyCopper = 3500
ga = gold("old")
assert(ga.currentCopper == 400 and ga.peakCopper == 3500 and not ga.peakOfficial)
assert(ga.peakAt == nil and ga.peakLevel == nil)
local texture = "1,234|TInterface\\MoneyFrame\\UI-GoldIcon:0|t 5|TInterface\\MoneyFrame\\UI-SilverIcon:0|t 6|TInterface\\MoneyFrame\\UI-CopperIcon:0|t"
old.serverProfile = { statMap = { [334] = texture, [328] = "999999999" } }
assert(AC.Profile.GetOfficialGoldPeak(old) == 12340506)
ga = gold("old")
assert(ga.peakCopper == 12340506 and ga.peakOfficial and ga.currentCopper == 400)
assert(ga.peakLevel == nil and ga.peakAt == nil)
totals(ga, 0, 0)
old.serverProfile.statMap[334] = "--"
assert(gold("old").peakCopper == 3500)
old.serverProfile = { statistics = { { id = 334, value = "1,200" } } }
assert(AC.Profile.GetOfficialGoldPeak(old) == 1200)
assert(gold("old").peakCopper == 3500 and not gold("old").peakOfficial)
old.serverProfile = { statMap = { ["334"] = 0 } }
assert(AC.Profile.GetOfficialGoldPeak(old) == 0)
old.serverProfile.statMap["334"] = "restricted"
assert(AC.Profile.GetOfficialGoldPeak(old) == nil)

-- Only observed levels can supply peak metadata. A reconstructed outfit or a
-- bucket containing income and expense data supplies no observed wallet value.
local snapshots = alt("snapshots", 800)
snapshots.levelSnapshots = {
    [15] = { source = "live", ts = now - 2 * DAY, goldCopper = 3200 },
    [16] = { source = "backfill", ts = now - DAY, goldCopper = 50000 },
}
snapshots.summary.rolledUpGold = { byLevel = { [17] = { income = 90000 }, [18] = 900 } }
ga = gold("snapshots")
assert(ga.peakCopper == 3200 and ga.peakLevel == 15 and ga.peakAt == now - 2 * DAY)
local buckets = alt("buckets", 500)
buckets.summary.rolledUpGold = { byLevel = { ["21"] = 1100 } }
ga = gold("buckets")
assert(ga.peakCopper == 1100 and ga.peakLevel == 21 and ga.peakAt == nil)

-- Manual pruning must change storage only. Archived totals, largest transactions
-- and the highest observed balance must survive both the first and second pass.
local t = now - 12 * DAY
local archive = alt("archive", 475, {
    row(t, 900, 900, "quest", 4), row(t + 1, -400, 500, "trainer", 5),
    row(t + 2, 100, 600, "quest", 6), row(t + 3, 125, 725, "loot", 7),
    row(t + 4, -250, 475, "vendor", 7),
})
local function checkArchive()
    local a = gold("archive")
    totals(a, 1125, 650)
    assert(a.peakCopper == 900 and a.peakLevel == 4 and a.peakAt == t)
    largest(a.largestIn, 900, "quest", 4, t)
    largest(a.largestOut, 400, "trainer", 5, t + 1)
end
checkArchive()
assert(AC.RollupGoldLedger(archive, now, 2) == 3)
local ru = archive.summary.rolledUpGold
assert(ru.totalIn == 1000 and ru.totalOut == 400 and ru.topIncome)
assert(archive.summary.highestGoldSeen == 900 and archive.summary.highestGoldLevel == 4)
assert(archive.summary.highestGoldAt == t)
checkArchive()
assert(AC.RollupGoldLedger(archive, now, 2) == 0)
checkArchive()

-- Switching the reporting range changes only flow totals, categories and
-- transaction rankings. Holdings and the evidence behind them stay the same.
local function sameEvidence(full, recent)
    assert(full.currentCopper == recent.currentCopper and full.peakCopper == recent.peakCopper)
    assert(full.peakLevel == recent.peakLevel and full.peakAt == recent.peakAt)
    assert(full.peakOfficial == recent.peakOfficial and full.detailCount == recent.detailCount)
    assert(full.archivedCount == recent.archivedCount and full.archiveUnverified == recent.archiveUnverified)
    assert(#full.curve == #recent.curve)
    for i, value in ipairs(full.curve) do assert(value == recent.curve[i]) end
end
local full, recent = gold("archive"), gold("archive", true)
sameEvidence(full, recent)
assert(recent.archivedCount == 3 and recent.detailCount == 2)
totals(recent, 125, 250)
largest(recent.largestIn, 125, "loot", 7, t + 3)
largest(recent.largestOut, 250, "vendor", 7, t + 4)
assert(#recent.biggestExpenses == 1 and #recent.categories == 2)
assert(recent.categories[1].category == "vendor" and recent.categories[2].category == "loot")
totals(AC.Analytics.GetGoldReport("archive"), 1125, 650)
totals(AC.Analytics.GetGoldReport("archive", false), 125, 250)
checkArchive()

-- Some old saves store category buckets only and omit cnt or net. A real
-- transaction at the same second as the cutoff must not be silently removed.
local legacy = alt("legacy", 180, {
    { ts = t, delta = 50, balance = 200, category = "quest", level = 6 },
    { recordedAt = t + 5, deltaCopper = -20, balanceCopper = 180, category = "repair", level = 6 },
})
legacy.rolledUpGold = { cutoffTs = t, byCategory = { quest = { income = 150, expense = 0, count = 1 } } }
ga = gold("legacy")
totals(ga, 200, 20)
assert(ga.peakCopper == 200)
assert(AC.RollupGoldLedger(legacy, now, 1) == 1)
totals(gold("legacy"), 200, 20)
local sparse = alt("sparse", 45, { row(t, 20, 50, "loot", 3), row(t + 3, -5, 45, "repair", 3) })
sparse.summary.rolledUpGold = { byCat = { loot = { inc = 30, exp = 0 } } }
assert(AC.RollupGoldLedger(sparse, now, 1) == 1)
totals(gold("sparse"), 50, 5)
local placeholder = alt("placeholder", 400)
placeholder.summary.rolledUpGold = {}
placeholder.rolledUpGold = { totalIn = 400, totalOut = 0, count = 1, cutoffTs = t }
totals(gold("placeholder"), 400, 0)
recent = gold("placeholder", true)
totals(recent, 0, 0)
assert(not recent.largestIn and not recent.largestOut and recent.archivedCount == 1)
placeholder.rolledUpGold.totalIn = 450
totals(gold("placeholder"), 450, 0)
local incomplete = alt("incomplete", 800)
incomplete.rolledUpGold = { beforeTs = t, totalIncome = 800, byCategory = { quest = { income = 500 } } }
local report = gold("incomplete")
assert(report.archiveUnverified and report.categories[2].category == "rollup" and report.categories[2].income == 300)
local numeric = alt("numeric", 80, { row(t + 1, 20, 120, "quest", 6), row(t + 2, -40, 80, "vendor", 6) })
numeric.summary.rolledUpGold = { cutoffTs = t, byCat = { quest = 150, repair = -50 } }
totals(gold("numeric"), 170, 90)
assert(gold("numeric").archiveUnverified)
assert(AC.RollupGoldLedger(numeric, now, 1) == 1)
totals(gold("numeric"), 170, 90)
assert(gold("numeric").archiveUnverified)

-- A retained transaction earlier than the rollup boundary is suspicious.
-- Same-second transactions are legal unless other evidence suggests overlap.
local overlap = alt("overlap", 150, { row(t, 50, 150, "quest", 6) })
overlap.summary.rolledUpGold = { cutoffTs = t + 1, count = 1, totalIn = 100,
    byCat = { quest = { inc = 100, exp = 0, cnt = 1 } } }
full, recent = gold("overlap"), gold("overlap", true)
assert(full.archiveUnverified and #overlap.goldLedger == 1)
sameEvidence(full, recent)
totals(recent, 50, 0)
totals(AC.Analytics.GetGoldReport("overlap"), 50, 0)
totals(AC.Analytics.GetGoldReport("overlap", true), 150, 0)
totals(AC.Analytics.GetGoldReport("overlap"), 50, 0)
local boundary = alt("boundary", 150, { row(t, 50, 150, "quest", 6) })
boundary.summary.rolledUpGold = { cutoffTs = t, count = 1, totalIn = 100,
    byCat = { quest = { inc = 100, exp = 0, cnt = 1 } } }
assert(not gold("boundary").archiveUnverified)
totals(gold("boundary"), 150, 0)
local repeated = alt("repeated", 50, { row(t, -50, 50, "vendor", 21) })
repeated.summary.rolledUpGold = { cutoffTs = t, count = 1, totalOut = 50,
    byCat = { vendor = { inc = 0, exp = 50, cnt = 1 } },
    topExpenses = { { c = "vendor", a = 50, z = "Forest", l = 21, t = t } } }
full, recent = gold("repeated"), gold("repeated", true)
assert(full.archiveUnverified and #full.biggestExpenses == 1)
sameEvidence(full, recent)
totals(recent, 0, 50)

-- Preserve the older, verbose expense sample when trimming the top eight.
local expenses = alt("expenses", 955)
local remainder = 1000
for i = 1, 9 do
    remainder = remainder - i
    expenses.goldLedger[i] = row(t + i, -i, remainder, "vendor", 21)
end
expenses.summary.rolledUpGold = { cutoffTs = t, count = 1, totalOut = 999,
    topExpenses = { { amount = 999, category = "vendor", level = 20, recordedAt = t } } }
assert(AC.RollupGoldLedger(expenses, now, 1) == 8)
largest(gold("expenses").largestOut, 999, "vendor", 20, t)
largest(gold("expenses", true).largestOut, 9, "vendor", 21, t + 9)

-- Legacy aliases, signed amounts and the original timestamps survive pruning.
local aliases = alt("aliases", 101)
aliases.summary.rolledUpGold = {
    beforeTs = t, rowsRolled = 2, totalIncome = 1500, totalExpense = -999,
    byCategory = { mail = { incomeCopper = 1500, count = 1 }, vendor = { expenseCopper = -999, count = 1 } },
    topIncome = { deltaCopper = 1500, recordedAt = t, category = "mail", level = 20 },
    topExpenses = { { d = -999, t = t, c = "vendor", l = 20 } },
}
aliases.goldLedger[1] = row(t + 1, 1, 502, "mail", 21)
for i = 1, 9 do aliases.goldLedger[i + 1] = row(t + 1 + i, -i, 502 - i*(i+1)/2, "vendor", 21) end
totals(gold("aliases"), 1501, 1044)
assert(not gold("aliases").archiveUnverified and gold("aliases").archivedCount == 2)
assert(AC.RollupGoldLedger(aliases, now, 1) == 9)
totals(gold("aliases"), 1501, 1044)
assert(not gold("aliases").archiveUnverified and gold("aliases").archivedCount == 11)
largest(gold("aliases").largestIn, 1500, "mail", 20, t)
largest(gold("aliases").largestOut, 999, "vendor", 20, t)
local ni, ne, _, partialNet = AC.GoldBucketTotals({ net = -34 })
assert(ni == 0 and ne == 34 and partialNet)

-- Automatic compaction keeps the most recent 400 rows. A missing balance
-- must remain unknown instead of drawing a drop to zero in the chart.
local auto = alt("auto", 500)
for i = 1, 402 do
    auto.goldLedger[i] = row(t + i, 1, 98 + i, "quest", 5)
end
auto.goldLedger[100].b = nil
auto.goldLedger[1], auto.goldLedger[402] = auto.goldLedger[402], auto.goldLedger[1]
assert(AC.RollupGoldLedger(auto, now) == 2)
assert(#auto.goldLedger == 400 and auto.goldLedger[1].t == t + 3)
assert(AC.GoldRowBalance(auto.goldLedger[98]) == nil)
ga = gold("auto")
totals(ga, 402, 0)
for _, balance in ipairs(ga.curve) do assert(balance > 0) end

-- The same payment in an old and a compact save has identical balance
-- evidence. A real second payment at the same price ends at a different balance.
local duplicate = alt("duplicate", 80, {
    row(t, 100, 100, "quest", 3),
    {t=t+1,d=-10,b=90,c="repair",l=3,z="Forest"},
    {recordedAt=t+1,deltaCopper=-10,balanceCopper=90,category="repair",level=3,zone="Forest",mapId=1},
    row(t+1, -10, 80, "repair", 3),
})
totals(gold("duplicate"), 100, 20)
assert(gold("duplicate").detailCount == 3 and #duplicate.goldLedger == 4)
assert(AC.RollupGoldLedger(duplicate, now, 1) == 2)
totals(gold("duplicate"), 100, 20)
assert(duplicate.summary.rolledUpGold.totalOut == 10 and duplicate.goldLedger[1].b == 80)

-- Compaction must not turn hours of separate loot into one huge receipt.
local individual = alt("individual", 149, {
    row(now - 8500, 40, 40, "loot", 3), row(now - 8300, 50, 90, "loot", 3),
    row(now - 7200, 60, 150, "loot", 3), row(now, -1, 149, "repair", 3)
})
AC.RollupGoldLedger(individual, now)
assert(#individual.goldLedger == 4 and gold("individual").largestIn.amount == 60)

-- The curve spans chronological balances, preserving both extrema and the
-- selected character's actual current amount. Reading cannot reorder saves.
local points, last = {}, 0
for i = 1, 39 do
    local value = i == 6 and 98765 or i == 22 and 0 or i * 100
    points[i] = row(now - 100 + i, value - last, value, "other", 20)
    last = value
end
points[6], points[30] = points[30], points[6]
alt("points", 4321, points)
ga = gold("points")
local seen = {}
for _, value in ipairs(ga.curve) do seen[value] = true end
assert(#ga.curve <= 18 and seen[98765] and seen[0] and ga.curve[#ga.curve] == 4321)
assert(ga.peakCopper == 98765 and ga.peakAt == now - 94 and ga.peakLevel == 20)
assert(points[6].balanceCopper == 3000 and points[30].balanceCopper == 98765)

-- Weekly estimates require seven days of coverage and continuous balances.
local function week()
    return { row(now - 8 * DAY, 250, 250, "quest", 8), row(now - 6 * DAY, -150, 100, "vendor", 9),
        row(now - 2 * DAY, 90, 190, "loot", 9), row(now - DAY, 60, 250, "loot", 10) }
end
alt("week", 250, week())
assert(gold("week").weekNet == 0)
local partial = alt("partial", 250, week())
partial.summary.rolledUpGold = { cutoffTs = now - 3 * DAY, totalIn = 900 }
assert(gold("partial").weekNet == nil)
local broken = alt("broken", 250, week())
broken.goldLedger[2].b = 600
assert(gold("broken").weekNet == nil)
now = now + 2 * DAY
assert(gold("week").weekNet == 150, "the seven-day window must age out cached transactions")
-- An uninterrupted sequence of sales must not extend the initial three
-- seconds indefinitely or reach back into a previous session.
local baseline = #db.goldLedger
for _ = 1, 4 do
    money, now = money + 1, now + 1
    emit("PLAYER_MONEY")
end
assert(#db.goldLedger == baseline + 1)
money, now = money + 1, now + 1
emit("PLAYER_MONEY")
assert(#db.goldLedger == baseline + 2)
emit("PLAYER_LOGIN")
money, now = money + 1, now + 1
emit("PLAYER_MONEY")
assert(#db.goldLedger == baseline + 3)
print("treasury: peak provenance, cash flow, archive, chart and weekly coverage passed")
