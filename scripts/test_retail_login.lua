-- Run from the repo root: luajit -joff scripts/test_retail_login.lua [extracted AddOns directory]
-- Mock frame boundaries, not a wall-clock benchmark. No game files or saved data needed.
local source = arg[1] and (arg[1] .. "/ForeverTale") or "addon/ForeverTale-Retail"
local AT, events, frame = {}, {}, {}
time, date, SlashCmdList = os.time, os.date, {}
-- Exercise the actual /ft -> shell -> refresh path with inert UI widgets.
local function noop() end
local widgets = {}
local function widget() return setmetatable({}, { __index = widgets }) end
for method in ("SetSize SetPoint SetFrameStrata SetMovable EnableMouse SetClampedToScreen " ..
    "RegisterForDrag SetScript SetTexture SetWidth SetJustifyH SetWordWrap SetTextColor " ..
    "SetText SetColorTexture SetBackdropColor SetBackdropBorderColor ClearAllPoints"):gmatch("%S+") do
    widgets[method] = noop
end
widgets.CreateFontString, widgets.CreateTexture = widget, widget
function widgets:Show() self.shown = true end
function widgets:Hide() self.shown = false end
function widgets:IsShown() return self.shown end
function CreateFrame(_, name)
    if name == "ForeverTaleEventFrame" then return frame end
    return widget()
end
function frame:RegisterEvent(name) events[name] = true end
function frame:SetScript(name, fn) self[name] = fn end
local function fire(name, ...)
    assert(events[name], "event not registered: " .. name)
    frame:OnEvent(name, ...)
end

local now, tick, queue = 0, 0, {}
local frameTime = 1/60
function GetTimePreciseSec() return now end
function geterrorhandler() return error end
local equipmentPasses = 0
function GetInventoryItemLink(_, slot)
    if slot ~= 1 then return end
    equipmentPasses = equipmentPasses + 1
    return "|Hitem:1234|h[Hat]|h"
end
function GetAverageItemLevel() return 326, 326 end
C_ChallengeMode = { GetOverallDungeonScore = function() return 3010 end }
C_Timer = { After = function(delay, fn)
    queue[#queue+1] = { due = now + delay, run = fn }
end }
local function drain(check)
    local limit = tick + 5000
    while #queue > 0 do
        tick, now = tick + 1, now + frameTime
        assert(tick < limit, "refresh queue did not become idle")
        local current = queue
        queue = {}
        for _, task in ipairs(current) do
            if task.due <= now then task.run() else queue[#queue+1] = task end
        end
        if check then check() end
    end
end

-- A tiny synthetic cost per query also exercises time-budgeted work queues.
local calls, first, last = {}, {}, {}
local function hit(key)
    calls[key] = (calls[key] or 0) + 1
    first[key], last[key] = first[key] or tick, tick
    now = now + 0.00005
end
local ids, won, pets, kills = {}, false, 3, 17
local otherKills, repCount = 2, 84
for id = 1, 2000 do ids[id] = id end
C_MountJournal = {
    GetMountIDs = function() hit("mountList"); return ids end,
    GetMountInfoByID = function(id)
        if id > 1000 then hit("mount") end -- ignore individual preset ownership probes
        return "Mount", id, 1, false, true, 1, false, false, false, false, id == 1 or (id == 363 and won)
    end,
}
C_PetJournal = { GetNumPets = function() hit("pets"); return 10, pets end }
C_ToyBox = {
    GetNumLearnedDisplayedToys = function() hit("toys"); return 5 end,
    GetNumTotalDisplayedToys = function() return 20 end,
}
C_TransmogCollection = {
    GetCategoryCollectedCount = function() hit("appearance"); return 1 end,
    GetCategoryTotal = function() return 10 end,
}
function GetNumTitles() return 1000 end
function IsTitleKnown(id) hit("title"); return id % 2 == 0 end
function GetStatisticsCategoryList() hit("history"); return {14807, 14808} end
function GetCategoryList() hit("explore"); return {97, 98} end
function GetCategoryInfo(id)
    if id == 14808 then return "Raids", 14807 end
    return "Explore", id == 98 and 97 or -1
end
function GetCategoryNumAchievements(id)
    if id == 14807 or id == 14808 then return 200 end
    if id == 97 or id == 98 then return 80, 40 end
    return 0, 0
end
function GetAchievementInfo(cat, index)
    if not index and cat < 97000 then
        hit("repAward")
        return cat, "Reputation", 10, cat == 12864
    end
    if not index then return cat, "Zone" .. cat, 10, true end
    local id = cat * 1000 + index
    if cat >= 14807 then
        hit("boss")
        if id == 14807001 then return id, "Lich King 25 Heroic" end
        if id == 14808001 then return id, "Test Boss" end
        return id, "Lich King 10 Normal"
    end
    hit("zone")
    return id, "Zone" .. id, 10, index % 2 == 0
end
function GetStatistic(id)
    if id == 12865 then hit("repBar"); return repCount .. " / 90" end
    if id >= 14807000 then hit("bossStat") end
    if id == 14807001 then return tostring(kills) end
    if id == 14808001 then return tostring(otherKills) end
    return "2"
end
function GetAchievementNumCriteria() return 12 end
function GetAchievementCriteriaInfo(id, index)
    hit(id % 2 == 0 and "completedCriterion" or "criterion")
    return "Area" .. index, 0, index <= 9
end

local function loadSession()
    AT, events, frame.OnEvent = {}, {}, nil
    AT.Charts = {
        COLORS = {}, ApplyBox = noop, AddGoldCorners = noop,
        CreateCard = widget, CreatePillButton = widget,
    }
    for _, name in ipairs({
        "Core/Core", "Systems/Season", "Systems/VaultAndGold", "Systems/CollectionsAndGrudge", "Systems/DropLockouts",
        "Systems/LifeAndExplore", "Systems/Warband", "Systems/OutfitStudioData", "Systems/Stamps",
        "Systems/Companions", "Systems/RetailAtlasData", "UI/Shell", "Tools/Commands",
    }) do
        assert(loadfile(source .. "/" .. name .. ".lua"))("ForeverTale", AT)
    end
end
loadSession()

assert(SLASH_FOREVERTALE1 == "/ft" and SLASH_FOREVERTALE2 == "/forevertale")
local function report()
    local lines = {}
    DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) lines[#lines + 1] = msg end }
    SlashCmdList.FOREVERTALE("perf")
    DEFAULT_CHAT_FRAME = nil
    assert(#lines == 2 and lines[1]:find(AT.VERSION, 1, true))
    assert(not ForeverTaleDB.perf and not ForeverTaleCharDB.perf)
    return table.concat(lines, " ")
end
local initDB = AT.InitDB
AT.InitDB = function()
    now = now + 0.002
    return initDB()
end
fire("PLAYER_LOGIN")
assert(AT.state.initialized)
assert(not next(calls), "journal scan during PLAYER_LOGIN")
fire("ACHIEVEMENT_EARNED", 97002) -- before the exploration index exists
fire("CURRENCY_DISPLAY_UPDATE")
drain()
assert(not calls.history and not calls.mountList and not calls.explore, "journal scan before world entry")
fire("PLAYER_ENTERING_WORLD", true, false)
for slot = 1, 16 do fire("PLAYER_EQUIPMENT_CHANGED", slot) end
for _ = 1, 10 do
    fire("UPDATE_FACTION")
    fire("FACTION_STANDING_CHANGED")
    fire("PET_JOURNAL_LIST_UPDATE")
    fire("TOYS_UPDATED")
    fire("TRANSMOG_COLLECTION_UPDATED")
end
assert(not calls.mountList and not calls.history and not calls.explore and not calls.title,
    "login or notification burst started a synchronous scan")
drain()
local loginReport = report()
assert(loginReport:find("存档初始化 2.00 ms", 1, true) and loginReport:find("未请求", 1, true))
assert(#queue == 0 and AT.state.perf.firstRefresh, "diagnostics triggered a scan or missed the first refresh")
assert(not next(calls), "login or a delayed notification started a background scan")
assert(AT.char.armory.updatedAt > 0, "gear data must still sync without opening the journal")
assert(equipmentPasses == 1, "login snapshot and equipment notifications scanned gear more than once")
local tiers = AT.char.stamps.notifiedTiers
assert(AT.char.season.score == 3010 and tiers.mplus_score == 5 and not tiers.titles_owned)
local snapshot = assert(AT.char.snapshots[1], "no initial gear snapshot")
assert(snapshot.slots[1] and snapshot.slots[1].itemID == 1234 and snapshot.ilvl == 326 and snapshot.score == 3010,
    "snapshot ran before gear and season data")
SlashCmdList.FOREVERTALE("")
SlashCmdList.FOREVERTALE("warband")
assert(AT.state.activeTab == "warband")
assert(not next(calls), "opening the journal scanned synchronously")

local col, ex, g = AT.char.collections, AT.char.explore, AT.root.grudge
local function official(key)
    local entry = g.officialKills[key]
    return entry and entry[AT.charKey] and entry[AT.charKey].count
end
drain(function()
    assert(col.mountsTotal == 0 or col.mountsTotal == #ids, "partial mount count")
    assert(ex.titleCount == 0 or ex.titleCount == 500, "partial title count")
    assert(ex.exploreTotal == 0 or ex.exploreTotal == 160, "partial exploration count")
    assert(not next(ex.exploreByName) or (ex.exploreByName.Zone97001 and ex.exploreByName.Zone98080),
        "partial exploration table")
end)
assert(calls.mountList == 1 and calls.history == 1 and calls.explore == 1, "repeated full scan")
assert(report():find("已请求", 1, true) and AT.state.perf.scanPeak > 0)
assert(calls.appearance == 29 and calls.pets == 1 and calls.toys == 1, "collection burst did not merge")
assert(calls.zone == 160 and calls.title == 1000 and calls.mount == 1000)
assert(not calls.completedCriterion, "queried criteria for a completed zone")
for _, key in ipairs({"mount", "boss", "criterion"}) do
    assert(first[key] < last[key], key .. " queries monopolized one frame")
end
assert(#g.targets == 3 and official("invincible") == kills and calls.bossStat == 1)
assert(#ex.recentUnlocks == 1 and ex.recentUnlocks[1].name == "Zone97002")
assert(calls.criterion == 80 * 12, "completed achievements should skip criteria")
assert(col.mounts == 1 and col.mountsTotal == #ids and col.pets == pets and col.toys == 5)
assert(col.transmog == 29 and col.transmogTotal == 290)
assert(ex.titleCount == 500 and ex.exploreTotal == 160 and ex.exploreDone == 80)
assert(tiers.titles_owned == 5 and #AT.char.life.timeline == 1, "deferred stamp baseline missed or announced")
assert(tiers.exalted_rep == 4 and AT.Life.GetExaltedProgress().count == 84 and calls.repBar == 1)
assert(ex.exploreByName.Zone97001.cur == 9 and #ex.exploreByName.Zone97001.missing == 3)
assert(ex.exploreByName.Zone98080.completed and #ex.exploreByName.Zone98080.missing == 0)
SlashCmdList.FOREVERTALE("") -- hide
SlashCmdList.FOREVERTALE("") -- reopen
drain()
assert(calls.mountList == 1 and calls.history == 1 and calls.explore == 1, "reopening rescanned")

repCount = 85
for _ = 1, 20 do fire("UPDATE_FACTION"); fire("FACTION_STANDING_CHANGED") end
drain()
assert(AT.Life.GetExaltedProgress().count == 85 and calls.repBar == 2, "reputation update not coalesced")
assert(calls.explore == 1 and calls.history == 1 and calls.title == 1000, "reputation triggered unrelated scans")

pets = 6
for _ = 1, 10 do fire("PET_JOURNAL_LIST_UPDATE") end
drain()
assert(col.pets == pets and calls.pets == 2)
assert(calls.mountList == 1 and calls.history == 1 and calls.appearance == 29 and calls.toys == 1,
    "pet changes refreshed unrelated collections")

won = true
fire("NEW_MOUNT_ADDED", 363)
drain()
assert(col.mounts == 2 and g.targets[1].won)
local wins = 0
for _, item in ipairs(AT.char.life.timeline) do
    if item.kind == "grudge" then wins = wins + 1 end
end
assert(wins == 1, "mount acquisition was missed or counted twice")
assert(calls.history == 1, "mount changes rescanned raid statistics")
AT.Grudge.AddTarget({id = "test", name = "Test Target", boss = "Test Boss"})
drain()
assert(official("test") == 2)

kills, otherKills = 21, 6
SlashCmdList.FOREVERTALE("refresh")
drain()
assert(official("test") == 6 and calls.explore == 2, "manual refresh kept stale data")
assert(official("invincible") == 17, "new kills changed a completed target")
-- An ordinary zone transition refreshes current data without a complete rescan.
local beforeMounts, beforeHistory, beforeExplore = calls.mountList, calls.history, calls.explore
fire("PLAYER_ENTERING_WORLD", false, false)
drain()
assert(calls.mountList == beforeMounts and calls.history == beforeHistory and calls.explore == beforeExplore)

-- Keep ticking at 10 FPS with notifications faster than one scan. At least
-- one complete result must land during the burst, then the queue must empty.
frameTime = 0.1
local burstStart = tick
local published
C_TransmogCollection.GetCategoryCollectedCount = function() return 2 end
fire("TRANSMOG_COLLECTION_UPDATED")
drain(function()
    if tick - burstStart <= 40 then
        fire("TRANSMOG_COLLECTION_UPDATED")
        if col.transmog == 58 then published = true end
    end
    assert(col.transmog == 29 or col.transmog == 58)
end)
assert(published and col.transmog == 58, "a stream of events starved the scan")
assert(calls.mountList == beforeMounts and calls.history == beforeHistory)

-- Temporary incomplete server data must not overwrite earlier lifetime kills.
kills, otherKills = 0, 0
AT.Grudge.SyncOfficialBossKills()
drain()
assert(official("test") == 6 and official("invincible") == 17)

-- A real character switch reloads the addon code, retains the account and
-- swaps the per-character file. Exercise both an empty and a warm cache.
local account, main, mainFile = ForeverTaleDB, AT.char, ForeverTaleCharDB
local charFiles = { Traveler = mainFile }
for _, name in ipairs({"Alt", "Traveler", "Alt", "Traveler"}) do
    UnitName = function() return name end
    ForeverTaleCharDB, calls = charFiles[name], {}
    loadSession()
    fire("PLAYER_LOGIN")
    fire("PLAYER_ENTERING_WORLD", true, false)
    drain()
    for i = 1, 10 do
        fire("TRANSMOG_COLLECTION_UPDATED")
        fire("PET_JOURNAL_LIST_UPDATE")
        fire("TOYS_UPDATED")
        drain()
    end
    fire("PLAYER_ENTERING_WORLD", false, false)
    drain()
    assert(not next(calls), "character switch or spaced events ran a journal scan")
    assert(AT.root == account and AT.char.meta.name == name and AT.char.armory.updatedAt > 0)
    assert(AT.Stamps.GetSummary().byID.exalted_rep.value == 85)
    if name == "Traveler" then
        assert(AT.char == main and AT.char.collections.mounts == 2 and AT.char.explore.exploreTotal == 160)
        if not main.explore.exploreByName.Zone97001.completed then
            fire("ACHIEVEMENT_EARNED", 97001)
            assert(main.explore.exploreByName.Zone97001.completed and main.explore.exploreDone == 81)
        end
    else
        assert(AT.char ~= main and AT.char.explore.exploreTotal == 0)
        if #AT.char.explore.recentUnlocks == 0 then
            GetAchievementCategory = function() return 98 end
            fire("ACHIEVEMENT_EARNED", 98002)
            GetAchievementCategory = nil
        end
        assert(AT.char.explore.recentUnlocks[1].name == "Zone98002")
    end
    drain()
    assert(not next(calls), "recording an award forced a deep scan")
    charFiles[name] = ForeverTaleCharDB
end
SlashCmdList.FOREVERTALE("refresh")
drain()
assert(calls.history == 1 and calls.mountList == 1 and calls.explore == 1, "manual refresh before open")
print("[PASS] ForeverTale character switches, event bursts, lazy refresh, scans and cache preservation")
