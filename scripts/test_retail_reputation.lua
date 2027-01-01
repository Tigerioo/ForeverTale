-- Run with luajit scripts/test_retail_reputation.lua [extracted AddOns directory]
local src = arg[1] and (arg[1] .. "/ForeverTale") or "addon/ForeverTale-Retail"
local ft = {}
time, date = os.time, os.date
function UnitName() return "Main" end
function GetRealmName() return "Realm" end
for _, path in ipairs({"Core/Core", "Systems/LifeAndExplore", "Systems/Stamps"}) do
    assert(loadfile(src .. "/" .. path .. ".lua"))("ForeverTale", ft)
end
assert(ft.InitDB())
ft.char.life.exaltedCount = 18 -- v0.4.2 visible rows, not account progress
ft.char.stamps = { equipped = {}, notifiedTiers = { exalted_rep = 1 } }
local alt = { life = { exaltedCount = 136 }, meta = {}, stamps = {} }
local secret, visible, scans = {}, 18, 0
function issecretvalue(v) return v == secret end
C_Reputation = {
    GetNumFactions = function() scans = scans + 1; return visible end,
    GetFactionDataByIndex = function() return { reaction = 8 } end,
}
local earned, bars, criteria = {}, {}, {}
function GetAchievementInfo(id)
    if earned[id] == nil then return nil end
    -- The active character has not earned the account achievement.
    return id, "Reputation", 10, earned[id], 1, 1, 26, "", 0, 1, "", false, false
end
function GetStatistic(id)
    if bars[id] == false then error("statistics not ready") end
    return bars[id]
end
function GetAchievementNumCriteria(id)
    return criteria[id] and criteria[id].size or 0
end
function GetAchievementCriteriaInfo(id)
    local c = criteria[id]
    return "progress", 47, false, c.qty, c.required, nil, 0, 0, c.text
end
local notifications = {}
ft.AddTimeline = function(_, title, detail)
    if title:find("崇拜声望") then table.insert(notifications, detail) end
end
local function check(count, tier, label)
    ft.Life.RefreshExalted()
    for _, c in ipairs({ft.char, alt}) do
        local stamp = ft.Stamps.GetSummary(c).byID.exalted_rep
        assert(stamp.value == count and stamp.tier == tier, "count/tier: " .. stamp.value .. "/" .. stamp.tier)
        assert(ft.Stamps.FormatValue(stamp) == label, ft.Stamps.FormatValue(stamp))
    end
    ft.Stamps.CheckTierUps()
    assert(scans == 0, "counted character panel rows")
end

-- No account result is preferable to reporting an unverified total.
check(0, 0, "--")
assert(not ft.char.stamps.exaltedSynced)
earned[12864], earned[12865], earned[12866] = true, false, secret
bars[12865], bars[12866], bars[18471] = "0 / 90", false, secret
criteria[12865] = { size = 1, qty = 1, required = 1 }
criteria[12866] = { size = 200, qty = 100, required = 100 }
check(80, 4, "至少 80")
assert(ft.char.stamps.notifiedTiers.exalted_rep == 4 and #notifications == 0, "spurious migration alert")
local shared
function IsInGuild() return false end
function ChatEdit_InsertLink(text) shared = text end
ft.Stamps.ShareToGuild(ft.Stamps.GetSummary().byID.exalted_rep)
assert(shared:find("至少 80 阵营", 1, true))

visible = 136
bars[12865] = "|cff00ff0084 / 90|r"
check(84, 4, "84")
visible = 0
bars[12865] = "89 / 100" -- wrong denominator for 12865
criteria[12865] = { size = 1, qty = 85, required = 90 }
check(85, 4, "85")
criteria[12865] = { size = 1, qty = secret, required = secret, text = "86/90" }
check(86, 4, "86")
criteria[12865] = { size = 1, qty = secret, required = 90, text = secret }
bars[12865] = "90 points"
check(86, 4, "86") -- preserve confirmed progress through a transient failure
bars[12865], bars[12866] = "90 / 90", "93 / 100"
check(93, 4, "93")
earned[18471] = true
check(110, 4, "至少 110") -- capped achievement cannot prove the 120 stamp
assert(#notifications == 0)

-- A genuine later award still announces the new tier once, even when
-- ACHIEVEMENT_EARNED fires before GetAchievementInfo can return its name.
ft.root.warband.exalted = nil
ft.char.stamps = {notifiedTiers = {exalted_rep = 1}}
earned, bars, criteria = {[11177] = true}, {[12864] = "79 / 80"}, {}
check(79, 3, "79")
assert(#notifications == 0)
local pending
ft.RequestRefresh = function(key) pending = key end
ft.Life.OnAchievementEarned(12864)
assert(pending == "reputation")
check(80, 4, "至少 80")
check(80, 4, "至少 80")
assert(#notifications == 1 and notifications[1]:find("至少 80", 1, true))
print("[PASS] Retail warband exalted achievements, precise progress, lower bounds, migration and notifications")
