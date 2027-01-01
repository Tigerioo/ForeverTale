-- luajit scripts/test_retail_stamps.lua [extracted AddOns directory]
local src = arg[1] and (arg[1] .. "/ForeverTale") or "addon/ForeverTale-Retail"
time, date = os.time, os.date
local ft = {}
local function loadModule(path)
    assert(loadfile(src .. "/" .. path .. ".lua"))("ForeverTale", ft)
end
for _, path in ipairs({"Core/Core", "Systems/LifeAndExplore", "Systems/CollectionsAndGrudge", "Systems/DropLockouts",
    "Systems/Warband", "Systems/Stamps"}) do loadModule(path) end

local roster, history = {}, {}
ft.root = {
    characters = roster, warband = { bankGold = 500000000 },
    grudge = { targets = {{ id = "mount", won = true }}, officialKills = { mount = history } },
}
for i = 1, 40 do
    local key = "Alt" .. i
    roster[key] = {
        charKey = key, meta = { name = key, level = 90, playedTotal = 3600 * i },
        gold = { current = 100000000 }, season = { score = 1800 + i },
        life = { stats = { quests = 2000 } }, collections = { mounts = 150 },
        explore = { totalPoints = 18000 },
    }
    history[key] = { count = i }
end
ft.charKey, ft.char = "Alt1", roster.Alt1
local function countCalls(mod, key)
    local fn, n = mod[key], 0
    mod[key] = function(...)
        n = n + 1
        return fn(...)
    end
    return function() return n end
end
local grudge = countCalls(ft.Grudge, "GetSummary")
local totals = countCalls(ft.Warband, "GetTotals")
local rosters = countCalls(ft.Warband, "GetRoster")
local notifications, banners = {}, 0
ft.AddTimeline = function(_, title) notifications[#notifications+1] = title end
ft.HUD = { ShowBanner = function() banners = banners + 1 end }

ft.Stamps.CheckTierUps(true)
local tiers = ft.char.stamps.notifiedTiers
assert(grudge() == 0 and rosters() == 0 and totals() == 1)
assert(tiers.mplus_score == 2 and tiers.wb_chars == 5 and tiers.wb_gold == 2 and tiers.wb_played == 3)
assert(not tiers.quests_done and not tiers.mounts_col and not tiers.grudge_runs)
assert(#notifications == 0 and banners == 0)

-- A later session may be the first one in which the journal is opened.
loadModule("Systems/Stamps")
ft.char.season.score = 3010
ft.Stamps.CheckTierUps(true)
assert(grudge() == 0 and rosters() == 0 and totals() == 2)
assert(tiers.mplus_score == 5 and #notifications == 1 and notifications[1]:find("钥石攀峰"))
ft.Stamps.CheckTierUps()
assert(grudge() == 1 and rosters() == 0 and totals() == 3)
assert(tiers.quests_done == 3 and tiers.ach_points == 3 and tiers.mounts_col == 2 and tiers.grudge_runs == 5)
assert(#notifications == 1 and banners == 1, "baseline should be silent")
ft.char.collections.mounts = 300
ft.Stamps.CheckTierUps(true)
assert(tiers.mounts_col == 2 and #notifications == 1)
ft.Stamps.CheckTierUps()
ft.Stamps.CheckTierUps()
assert(tiers.mounts_col == 3 and #notifications == 2 and banners == 2 and notifications[2]:find("万骥图鉴"))

local before = grudge()
local beforeTotals = totals()
ft.Stamps.CheckTierUps(false, "exalted_rep")
assert(grudge() == before and totals() == beforeTotals, "reputation triggered warband or grudge aggregation")
local wb = ft.Warband.GetSuperlatives()
assert(grudge() == before + 1 and rosters() == 1, "recomputed account history for each character")
assert(wb.roster[1].charKey == ft.charKey and wb.topFarmer.charKey == "Alt40" and wb.topFarmer.grudgeRuns == 40)
local brief = ft.Warband.GetTotals()
for _, k in ipairs({"charCount", "totalPlayed", "totalGold", "bankGold"}) do
    assert(brief[k] == wb[k], k)
end
local seals = ft.Stamps.GetSummary(ft.char, "collect")
assert(#seals.items == 6 and seals.byID.grudge_runs.value == 820 and seals.byID.grudge_won.value == 1)
assert(ft.Stamps.BuildDailyStory(ft.char, seals):find("820 次"))
assert(grudge() == before + 2 and rosters() == 1, "duplicate stamp summary")
print("[PASS] Retail stamp seeding, tier notifications and 40-character roster aggregation")
