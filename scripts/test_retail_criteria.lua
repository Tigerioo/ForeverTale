-- luajit -joff scripts/test_retail_criteria.lua [extracted AddOns directory]
local source = arg[1] and (arg[1] .. "/ForeverTale") or "addon/ForeverTale-Retail"
local AT, timers, now, calls = {}, {}, 0, 0
function GetTimePreciseSec() return now end
function geterrorhandler() return error end
C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end }
local function query()
    -- At 0.11 ms per query, the 1.5 ms budget admits at most 14 calls.
    now, calls = now + 0.00011, calls + 1
end
local function drain(check)
    local frames = 0
    while #timers > 0 do
        local tasks = timers
        timers, calls, frames = {}, 0, frames + 1
        assert(frames < 500, "scan failed to settle")
        for _, run in ipairs(tasks) do run() end
        assert(calls <= 14, "shared frame budget exceeded: " .. calls)
        if check then check(frames) end
    end
end

local categories, criteria, sizes = {}, {}, 0
for i = 97, 196 do categories[#categories + 1] = i end
function GetCategoryList() query(); return categories end
function GetCategoryInfo(id)
    query()
    return "Category", (id > 97 and id <= 147) and 97 or -1
end
function GetCategoryNumAchievements(id)
    query()
    sizes = sizes + 1
    return (id == 97 or id == 147) and 1 or 0
end
function GetAchievementInfo(id, index)
    query()
    if index then return id, "Zone" .. id, 10, id == 147 end
    return id, "Pin" .. id, 10, id == 1 or id == 4
end
function GetAchievementNumCriteria(id)
    query()
    if id == 3 or id == 4 then return 1 end
    return id >= 97 and 40 or 60
end
function GetAchievementCriteriaInfo(id, index)
    query()
    criteria[id] = (criteria[id] or 0) + 1
    return "Area" .. index, 0, index % 2 == 0, 37, 100
end

assert(loadfile(source .. "/Core/Core.lua"))("ForeverTale", AT)
assert(loadfile(source .. "/Systems/LifeAndExplore.lua"))("ForeverTale", AT)
local pins, old, category = {}, { cached = true }, { id = 97, total = 10 }
for id = 1, 12 do pins[id] = { id = id, name = "Old", cur = 7, max = 8 } end
local ex = { pinned = pins, exploreByName = old, exploreTotal = 10, categories = {category} }
AT.char = { explore = ex }
AT.Life.RefreshPinnedAchievements()
AT.Life.ScanExplorationOnly()
assert(calls == 0, "queries ran inline before a frame was scheduled")
drain(function()
    local ready = pins[1].name ~= "Old"
    for _, pin in ipairs(pins) do
        if ready then
            assert(pin.name == "Pin" .. pin.id and pin.pct, "partially published pins")
        else
            assert(pin.name == "Old" and pin.cur == 7 and pin.max == 8, "modified cached pin")
        end
    end
    if ex.exploreByName == old then
        assert(ex.exploreTotal == 10 and category.total == 10, "early exploration count")
    else
        assert(ex.exploreTotal == 2 and category.total == 2 and category.pct == 50)
        assert(ex.exploreByName.Zone97.cur == 20 and ex.exploreByName.Zone147.cur == 40)
    end
end)
assert(sizes == 51 and criteria[97] == 40 and criteria[2] == 60)
assert(not criteria[1] and not criteria[147], "completed multi-criterion achievements queried")
assert(ex.exploreByName.Zone97.missing[5] == "Area9" and #ex.exploreByName.Zone97.missing == 5)
assert(pins[1].completed and pins[1].cur == 60 and pins[1].pct == 100)
assert(not pins[2].completed and pins[2].cur == 30 and pins[2].pct == 50)
assert(pins[3].cur == 37 and pins[3].max == 100 and pins[3].pct == 37)
assert(pins[4].cur == 100 and pins[4].max == 100 and pins[4].pct == 100)

AT.Life.RefreshPinnedAchievements()
drain(function(frame)
    if frame == 1 then AT.Life.UnpinAchievement(2) end
end)
assert(#pins == 11 and pins[2].id == 3 and pins[2].cur == 37, "unpin shifted scan results")

C_Timer = nil
pins[1].cur, ex.exploreByName = -1, old
AT.Life.RefreshPinnedAchievements()
AT.Life.ScanExplorationOnly()
assert(pins[1].cur == 60 and ex.exploreByName.Zone97.cur == 20, "timerless fallback failed")
print("[PASS] Retail category and criterion budgets, atomic progress and timerless scans")
