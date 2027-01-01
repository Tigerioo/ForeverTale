-- luajit -joff scripts/test_retail_drop_lockouts.lua [extracted AddOns directory]
local root = arg[1] and (arg[1] .. "/ForeverTale") or "addon/ForeverTale-Retail"
local now, rem = os.time({year=2026, month=12, day=19, hour=14}), 4 * 86400
local frame, secret, requests, saves, direct = {}, {}, 0, {}, {}
local player, diff = "Hunter", 16
time, date, SlashCmdList = function() return now end, os.date, {}
C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return rem end }
function issecretvalue(v) return v == secret end
function UnitName() return player end
function GetRealmName() return "Realm" end
function GetInstanceInfo() return "Amirdrassil, the Dream's Hope", "raid", diff end
function CreateFrame() return frame end
function frame:RegisterEvent(name) self[name] = true end
function frame:SetScript(name, fn) self[name] = fn end
local function fire(name, ...)
    assert(frame[name], name)
    frame:OnEvent(name, ...)
end
function RequestRaidInfo() requests = requests + 1 end
function GetNumSavedInstances() return #saves end
function GetSavedInstanceInfo(i)
    local row = saves[i]
    return row.name, 4321, row.reset or 256000, row.diff, row.active ~= false, row.extended, 0, true,
        20, "Raid", #row.bosses, 1, false, row.map
end
function GetSavedInstanceEncounterInfo(i, j)
    local boss = saves[i].bosses[j]
    return boss[1], boss[3], boss[2], false
end
C_RaidLocks = { IsEncounterComplete = function(map, boss, difficulty)
    return direct[map .. ":" .. boss .. ":" .. difficulty]
end }
local function login()
    local ft = {}
    for _, mod in ipairs({"Core/Core", "Systems/Season", "Systems/CollectionsAndGrudge", "Systems/DropLockouts",
        "Systems/DropSources", "Systems/Warband", "Tools/Commands"}) do
        assert(loadfile(root .. "/" .. mod .. ".lua"))("ForeverTale", ft)
    end
    fire("PLAYER_LOGIN")
    fire("PLAYER_ENTERING_WORLD")
    return ft, ft.Grudge
end

local ft, g = login()
local db, me, alt = ft.root.grudge, ft.charKey, "Mage-Realm"
local old = { id = "mount_1818", name = "阿努雷洛丝，烈焰启迪", mountID = 1818, kind = "mount",
    boss = "", instance = "", encounterID = 0, difficultyID = 0, itemID = 0, attempts = 0,
    startedAt = now - 2*86400, initialCount = 1200, dropRate = 1, won = false }
local manual = { id = "custom", name = "原型A.S.M.R.", itemID = 236960, npcID = 123, kind = "item" }
local revenge = g.AddTarget(g.PRESETS[8])
local nine = { id = "custom_nine", name = "圣所阴郁军马", itemID = 186656, kind = "item", startedAt = now-2*86400 }
local duplicate = {id = "manual_copy", name=old.name, attempts=7}
db.targets, db.pinnedId = { revenge, old, nine, manual, duplicate }, old.id
db.weeklyCDs[me] = { weekKey = ft.WeekKey(), instances = { ["统御圣所"] = true } }
g.EnsureDefaults()
assert(old.encounterID == 2677 and old.difficultyID == 16 and old.itemID == 210061)
assert(nine.encounterID == 2429 and nine.mountID == 1500 and nine.kind == "mount")
assert(g.GetPinnedTarget() == old and old.initialCount == 1200 and old.dropRate == 1)
assert(manual.npcID == 123 and not manual.encounterID and not g.TracksWeeklyCD(manual))
assert(not duplicate.sourcePreset and duplicate.attempts == 7)
g.RemoveTarget(manual.id)
local prototype = g.AddTarget({ name = "原型 A.S.M.R." })
assert(prototype.mountID == 2507 and prototype.encounterID == 3016)
assert(g.AddTarget({ name = "Item", itemID = 236960 }) == prototype)
assert(g.TrackMountAsGrudge({name = "Anu'relos, Flame's Guidance", mountID = 1818}) == old)
local function state(t, ck) return g.GetWeeklyCDState(t, ck or me) end
assert(state(revenge) == "unknown", "old raid name treated as a confirmed boss kill")
assert(requests == 1, "initial request missing or event storm")
saves = {
    {name = "统御圣所", map = 2450, diff = 16, bosses = {{"九武神", true, 2435}, {"希尔瓦娜斯·风行者", false}}},
    {name = "统御圣所", map = 2450, diff = 15, bosses = {{"希尔瓦娜斯·风行者", true}}},
    {name = "阿梅达希尔，梦境之愿", map = 2549, diff = 15, bosses = {{"火光之龙菲莱克", true}}},
    {name = "解放安德麦", map = 2769, diff = 16, bosses = {{"铬武大王加里维克斯", true}}, reset = 0},
}
direct["2769:3016:17"] = true
fire("UPDATE_INSTANCE_INFO")
local status, note = state(nine)
assert(state(revenge) == "available" and state(old) == "available", "another boss or difficulty shared CD")
assert(status == "available" and note == "已刷 史诗" and select(2, state(prototype)) == "已刷 随机")
assert(requests == 1 and #ft.char.season.raidLockouts == 3)
direct["2450:2435:16"] = true
fire("UPDATE_INSTANCE_INFO")
assert(state(revenge) == "done" and revenge.attempts == 0, "lockout created an unobserved attempt")

-- Log recovery is limited to our own successful pulls this week. No current
-- character, day or session credit for a previous day's win on an alt.
ft.root.characters[alt] = {charKey=alt, meta={name="Mage"}, season={raidEncounters={
    ["2677:16"] = {pullHistory={{win=true, ts=now-86400, durationSec=17},{win=true, ts=now-86400}}},
    ["2435:16"] = {pullHistory={{win=true, ts=now-604800}, {win=false, ts=now-60}}},
    ["2429:15"] = {pullHistory={{win=true, ts=now-26000}}},
    ["2429:14"] = {pullHistory={{win=true, ts=now-31000}}},
    ["2429:16"] = {pullHistory={{win=true, ts=now-29000}}},
}}}
nine.history = {{source="manual", charKey=alt, ts=now-25000}}
nine.attempts, nine.perChar = 1, {[alt]=1}
db.officialKills[old.id] = { [alt] = {count=18} }
ft.EnsureJournalData()
g.RecoverWeeklyKills()
local p = g.GetDropProgress(old)
assert(p.total == 1201 and p.week == 1 and p.day == 0 and p.session == 0)
assert(old.history[1].source == "recovered" and old.history[1].charKey == alt and old.perChar[alt] == 1)
assert(g.GetEffectiveAttempts(old).perChar[alt] == 18 and state(old, alt) == "done")
assert(nine.attempts == 3 and state(revenge, alt) == "unknown", "one manual entry covered several different difficulties")
assert(ft.Warband.GetCharacterInspection(alt).grudgeCDs[2].locked)
local done, total, available, unknown = g.GetWeeklyWarbandCDStatus(old)
assert(done == 1 and total == 2 and available == 1 and unknown == 0)

local function ending(id, d, win) fire("ENCOUNTER_END", id, "Boss", d, 20, win) end
ending(2677, 16, 0)
ending(2677, 15, 1)
ending(2677, secret, 1)
ending(2677, 16, secret)
ending(3016, 220, 1)
assert(old.attempts == 1 and prototype.attempts == 0)
now = now + 30
fire("ENCOUNTER_START", 2677, "Fyrakk the Blazing", 16)
now = now + 17
direct["2549:2677:16"] = true
fire("UPDATE_INSTANCE_INFO") -- server lock applied before END for this pull
fire("BOSS_KILL", 2677, "Fyrakk the Blazing")
ending(2677, 16, 1)
saves, direct = {}, {}
fire("UPDATE_INSTANCE_INFO")
now = now + 15
ending(2677, 16, 1)
assert(state(old) == "done" and state(revenge) == "done", "empty snapshot erased kill")
p = g.GetDropProgress(old)
assert(p.total == 1202 and p.session == 1 and p.sessionSec == 17 and p.week == 2)
for _, d in ipairs({17,14,15,16}) do
    diff = d
    fire("BOSS_KILL", 3016, "Chrome King Gallywix")
    ending(3016, d, 1)
end
assert(prototype.attempts == 3 and state(prototype) == "done", "Raid Finder was already locked before this pull")
local repeatable = g.AddTarget({name="Dungeon", instance="Fortress", encounterID=3333, difficultyID=1})
local flexible = g.AddTarget({name="Raid", instance="Fortress", encounterID=4444})
for _, d in ipairs({14,15}) do
    now = now + 600
    ending(3333, 1, 1)
    ending(4444, d, 1)
end
assert(repeatable.attempts == 2 and flexible.attempts == 2)
ft.root.characters[alt].season.raidEncounters["4567:16"] = {pullHistory={{win=true, ts=now-1000}}}
local fresh = g.AddTarget({name="New mount",instance="Raid",encounterID=4567,difficultyID=16})
assert(state(fresh, alt) == "done" and fresh.attempts == 0, "pre-tracking kills should only establish CD")
ft, g = login()
fire("UPDATE_INSTANCE_INFO")
ft.EnsureJournalData()
ending(2677, 16, 1)
assert(state(old) == "done" and old.attempts == 2 and g.GetDropProgress(old).session == 0)
now = now + 604800
assert(state(old) == "unknown" and state(old, alt) == "unknown")
fire("UPDATE_INSTANCE_INFO")
assert(state(old) == "available" and state(old, alt) == "unknown")
ending(2677, 16, 1)
assert(state(old) == "done" and old.attempts == 3 and g.GetDropProgress(old).week == 1)
g.RemoveTarget(revenge.id)
local named = g.AddTarget({name="Vengeance",itemID=186642,encounterID=2435})
ending(2435, 15, 1)
assert(named.attempts == 0 and named.difficultyID == 16)
ending(2435, 16, 1)
assert(named.attempts == 1)
GetNumSavedInstances = nil
direct["2769:3016:14"] = true
fire("UPDATE_INSTANCE_INFO")
assert(select(2, state(prototype)) == "已刷 普通", "direct CD lookup failed without saved-instance list")
print("[PASS] Retail legacy mount migration, weekly recovery, difficulty CD, alternate characters, events and reset")
