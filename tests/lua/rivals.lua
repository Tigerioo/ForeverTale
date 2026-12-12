-- Run from the repository root with Lua 5.1 or LuaJIT. All player data is synthetic.
local AC, timers, now = {}, {}, 1700000000
local dead, flagged, visible, targeting, instance = false, true, false, false, "none"
local events, reads, badArgs = nil, 0, false
time, date, GetTime = function() return math.floor(now) end, os.date, function() return now end
GetServerTime = time
GetBuildInfo = function() return "1.60.1", "1", "", 16001 end
CreateFrame = function() return { SetScript = function() end, RegisterEvent = function() end } end
UnitGUID = function(unit) return unit == "player" and "Player-1-00000001" or "Player-1-00000002" end
UnitName = function(unit)
    if unit == "player" then return "Hero" end
    return "Nearby", "Briar"
end
UnitLevel = function() return 43 end
UnitIsDeadOrGhost = function(unit) return unit == "player" and dead end
UnitIsPVP = function() return flagged end
UnitExists = function(unit) return unit == "player" or (visible and unit == "nameplate1") end
UnitIsPlayer = UnitExists
UnitIsUnit = function(a, b) return a == b or (targeting and a == "nameplate1target" and b == "player") end
UnitCanAttack = function(_, unit) return unit == "nameplate1" and visible end
UnitAffectingCombat = function() return visible end
IsInInstance = function() return instance ~= "none", instance end
GetRealZoneText = function() return "Forest" end
C_Map = { GetBestMapForUnit = function() return 1 end }
issecretvalue = function(v) return v == "restricted" end
local recap = { GetRecapEvents = function(...)
    reads = reads + 1
    if select("#", ...) ~= 0 then badArgs = true end
    if events == "error" then error("not ready") end
    return events
end }
C_DeathRecap = recap
C_Timer = {
    NewTicker = function() end,
    After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end,
}
local function advance(seconds)
    local untilTime = now + seconds
    for _ = 1, 100 do
        table.sort(timers, function(a, b) return a.at < b.at end)
        if not timers[1] or timers[1].at > untilTime then now = untilTime return end
        local task = table.remove(timers, 1)
        now = task.at
        task.fn()
    end
    error("timers failed to settle")
end

for _, file in ipairs({"Core/Core", "Core/Analytics", "Systems/Profile", "Systems/Rivals", "Systems/PvP", "Systems/Tracker"}) do
    assert(loadfile("addon/ForeverTale/" .. file .. ".lua"))("ForeverTale", AC)
end
AC.Print = function() end
local function emit(event, ...)
    for _, fn in ipairs(assert(AC.handlers[event], event)) do fn(...) end
end
emit("PLAYER_LOGIN")
advance(10)
local db, key, rivals = AC.db, AC.charKey, AC.Rivals
local guids, nextGUID = {}, 3
local function hit(name)
    local short = name:match("^[^-]+")
    if not guids[short] then
        guids[short] = string.format("Player-1-%08X", nextGUID)
        nextGUID = nextGUID + 1
    end
    return { sourceName = name, sourceGUID = guids[short], sourceFlags = 0x548,
        event = "SWING_DAMAGE", timestamp = time(), amount = 90, overkill = 0 }
end
local function die(entries)
    local n = #db.deathRecords + 1
    dead, events = true, entries
    emit("PLAYER_DEAD")
    assert(#db.deathRecords == n and db.summary.totalDeaths == n and db.summary.levelDeaths == n)
    assert(AC.state.sessionDeaths == n)
    return db.deathRecords[n]
end
local function revive(event)
    advance(10)
    dead, flagged, visible, targeting, instance = false, true, false, false, "none"
    emit(event or "PLAYER_ALIVE")
end
local function losses(name)
    local rec = db.rivals and db.rivals[name:lower()]
    return rec and rec.deaths or 0
end

-- No visible units. A zero-overkill hit is lethal even when the PvP flag disappears.
local first = die({hit("Shade-Realm")})
assert(reads >= 1 and not badArgs, "read the current recap immediately without a recap ID")
assert(first.rivalSource == "player" and first.rivalKey == "shade" and first.killerName == "Shade")
advance(2)
emit("PLAYER_DEAD")
assert(#db.deathRecords == 1 and losses("Shade") == 1 and db.summary.totalDeaths == 1)
revive("PLAYER_UNGHOST")
visible, targeting = true, true
emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
emit("PLAYER_REGEN_DISABLED")
flagged = false
local spell = hit("Shade")
spell.overkill, spell.event = 12, "SPELL_DAMAGE"
assert(die({spell}).rivalKey == "shade" and losses("Shade") == 2 and losses("Nearby Briar") == 0)
revive()
visible, targeting = true, true
emit("PLAYER_REGEN_DISABLED")
advance(20)
visible = false
assert(die({hit("Vanish")}).rivalKey == "vanish" and losses("Vanish") == 1)

-- A fresh table can contain the preceding lethal hit, even in the same server second.
revive()
local previous = die({hit("Twice")})
dead = false
emit("PLAYER_ALIVE")
local stale = die({hit("Twice")})
assert(previous.diedAt == stale.diedAt and previous ~= stale)
advance(5)
assert(previous.rivalKey == "twice" and not stale.rivalKey and losses("Twice") == 1)

-- A nearby bystander and a nonlethal player hit provide no evidence of who killed us.
revive()
visible = true
emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
emit("PLAYER_REGEN_DISABLED")
local assist, wolf = hit("Assist"), hit("Wolf")
assist.overkill = -1
wolf.sourceGUID, wolf.sourceFlags = "Creature-0-1-2-3-4-5", 0xA48
local npc = die({assist, wolf})
revive()
assert(npc.rivalSource == "other" and not npc.rivalKey)
assert(losses("Nearby Briar") + losses("Assist") + losses("Wolf") == 0)
assert(not rivals.ConfirmDeath(key, npc, "Nearby"))
local fall = { event = "ENVIRONMENTAL_DAMAGE", timestamp = time(), amount = 100, overkill = 10 }
local environment = die({fall})
revive()
assert(environment.rivalSource == "other" and not environment.rivalKey)
local pet = hit("Wolf")
pet.sourceGUID, pet.sourceFlags = "Pet-0-1-2-3-4-5", 0x1148
local controlled = die({pet})
revive()
assert(controlled.rivalSource == "anonymous" and not controlled.rivalKey and losses("Wolf") == 0)
local anonymous = die({hit("restricted")})
revive()
assert(anonymous.rivalSource == "anonymous" and not anonymous.rivalKey and anonymous.killerName == "")
assert(losses("restricted") == 0)
for field, value in pairs({
    sourceGUID = UnitGUID("player"), sourceFlags = 0x510, timestamp = time() - 5,
    event = "SPELL_HEAL", overkill = -1, destGUID = "Player-2-00000009",
}) do
    local invalid = hit("Decoy")
    invalid[field] = value
    local row = die({invalid})
    revive()
    assert(not row.rivalKey and losses("Decoy") == 0, "unverified hit accepted for " .. field)
end
local future = hit("Future")
future.timestamp = time() + 3
assert(not die({future}).rivalKey)
revive()
assert(losses("Future") == 0)
local conflicted = die({hit("One"), hit("Two")})
revive()
assert(not conflicted.rivalKey and losses("One") + losses("Two") == 0)

-- Only a matching GUID can supply the surname missing from Forever's recap.
visible = true
emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
local known = hit("Nearby-Realm")
known.sourceGUID = UnitGUID("nameplate1")
visible = false
assert(die({known}).killerName == "Nearby Briar" and losses("Nearby Briar") == 1)
revive()

-- A late recap belongs to the same death and must settle only once.
local before = reads
local late = die("error")
assert(reads > before and not late.rivalKey)
events = {hit("Delayed")}
advance(5)
assert(late.rivalKey == "delayed" and losses("Delayed") == 1)
emit("PLAYER_DEAD")
revive()
assert(losses("Delayed") == 1)
local missing = die({})
revive()
assert(missing.rivalSource == "unknown" and not missing.rivalKey)
before = reads
advance(60)
assert(reads == before, "recap retry loop must stop")

-- Correcting one row must retain prior losses, manual watch entries, notes and kill counts.
assert(rivals.AddManual("Watch", "keep"))
db.rivals.watch.kills = 3
local manual = die(nil)
assert(not rivals.ConfirmDeath("missing", manual, "Nope"))
assert(not rivals.ConfirmDeath(key, {}, "Nope"))
assert(not rivals.ConfirmDeath(key, manual, "|cffffffffNope|r"))
assert(not rivals.ConfirmDeath(key, manual, "Hero"))
assert(not rivals.ConfirmDeath(key, first, "Nope"))
rivals.ConfirmDeath(key, manual, "Shade")
assert(manual.rivalSource == "manual" and manual.rivalKey == "shade" and losses("Shade") == 3)
events = {hit("TooLate")}
advance(5)
assert(manual.rivalKey == "shade" and losses("TooLate") == 0)
rivals.ConfirmDeath(key, manual, "Shade")
assert(losses("Shade") == 3)
rivals.ConfirmDeath(key, manual, "Watch")
assert(manual.killerName == "Watch" and manual.rivalKey == "watch" and losses("Watch") == 1 and losses("Shade") == 2)
rivals.UndoDeath(key, manual)
rivals.UndoDeath(key, manual)
assert(not manual.rivalKey and manual.killerName == "" and losses("Watch") == 0)
assert(db.rivals.watch.manual and db.rivals.watch.note == "keep" and db.rivals.watch.kills == 3)
assert(rivals.ConfirmDeath(key, anonymous, "Talon") and rivals.Remove("Talon"))
assert(rivals.ConfirmDeath(key, missing, "Talon") and losses("Talon") == 1)
assert(rivals.UndoDeath(key, anonymous) and anonymous.rivalSource == "anonymous")
assert(losses("Talon") == 1, "undo must not debit the re-created rival")
revive()
C_DeathRecap = nil
local unsupported = die(nil)
revive()
assert(unsupported.rivalSource == "unknown" and not unsupported.rivalKey)
C_DeathRecap = recap
for _, kind in ipairs({"party", "pvp", "arena"}) do
    instance = kind
    local row = die({hit("Inside")})
    revive()
    assert(row.inInstance and not row.rivalKey and losses("Inside") == 0)
    assert(not rivals.ConfirmDeath(key, row, "Inside"))
end
local world = rivals.GetWorldDeaths(key)
assert(#world == #db.deathRecords - 3 and world[1] == unsupported and world[#world] == first)
for i, row in ipairs(world) do assert(row == db.deathRecords[#world - i + 1]) end
assert(db.summary.totalDeaths == #db.deathRecords and not badArgs)

-- Some clients expose both APIs but only populate the older one.
DeathRecap_GetEvents = function() return {hit("Legacy")} end
assert(die({}).rivalKey == "legacy")
revive()
DeathRecap_GetEvents = nil

-- Server totals are independent aggregates, never evidence for an individual rival.
db.serverProfile = { updatedAt = time(), statistics = {} }
local summary = AC.PvP.GetSummary(key)
assert(summary.officialPlayerDeaths == nil and summary.officialFactionDeaths == nil)
db.serverProfile.statistics = { { id = 1501, value = "1,234" } }
db.serverProfile.statMap = { [318] = "0" }
summary = AC.PvP.GetSummary(key)
assert(summary.officialPlayerDeaths == 1234 and summary.officialFactionDeaths == 0)
db.serverProfile.statMap = { [1501] = "--", [318] = "1,23" }
summary = AC.PvP.GetSummary(key)
assert(summary.officialPlayerDeaths == nil and summary.officialFactionDeaths == nil)
assert(losses("Shade") == 2 and losses("Nearby") == 0)
db.rivals.shade.lastZone = "Later sighting"
for _, zone in ipairs(AC.PvP.GetSummary(key).worldZones) do assert(zone.zone ~= "Later sighting") end
local tally = {}
for _, rec in ipairs(AC.Analytics.GetNemesisAndCompanions(key).nemeses) do tally[rec.name] = rec.deaths end
assert(tally.Shade == 2 and tally.Talon == 1 and not tally.Wolf)
local legacy = AC.MakeDeathRow(32, 1, "Town", "", nil, nil, false, 2000, "Wolf")
local duplicate = AC.MakeDeathRow(32, 1, "Town", "", nil, nil, false, 2000, "Wolf")
local conflicting = AC.MakeDeathRow(32, 1, "Town", "", nil, nil, false, 2000, "Boar")
local edited = AC.MakeDeathRow(32, 1, "Town", "", nil, nil, false, 2000, "Wolf")
edited.rivalUpdatedAt = 2002
ForeverTaleDB.characters.offline = { summary={totalDeaths=7}, deathRecords={legacy,duplicate,conflicting,edited} }
AC.MigrateDBToV8()
local oldLog = rivals.GetWorldDeaths("offline")
assert(#oldLog == 3 and oldLog[1] == edited and oldLog[2] == conflicting and oldLog[3] == legacy)
assert(ForeverTaleDB.characters.offline.summary.totalDeaths == 7)
rivals.PrintDebugStatus()
print("rivals: world death attribution, retries, corrections and PvP totals passed")
