-- Synthetic equipment events. Run from the repository root with Lua 5.1 or LuaJIT.
local AC, now, level = {}, 1700000000, 12
local inventory, blocked, timers = {}, {}, {}
time, GetTime, date = function() return math.floor(now) end, function() return now end, os.date
CreateFrame = function() return { SetScript = function() end, RegisterEvent = function() end } end
GetBuildInfo = function() return "1.60.1", "1", "", 16001 end
UnitGUID = function() return "Player-1-01" end
UnitName = function() return "Hero" end
UnitLevel = function() return level end
GetRealZoneText = function() return "Forest" end
issecretvalue = function(v) return v == "restricted" end
C_Timer = { After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end }
local function advance(seconds)
    local finish = now + seconds
    for _ = 1, 150 do
        table.sort(timers, function(a, b) return a.at < b.at end)
        if not timers[1] or timers[1].at > finish then now = finish return end
        local job = table.remove(timers, 1)
        now = job.at
        job.fn()
    end
    error("unbounded item retries")
end
local function item(id)
    return { id = id, link = "|Hitem:" .. id .. ":12|h[Gear " .. id .. "]|h", texture = id + 1000 }
end
local function field(slot, name)
    local value = (inventory[slot] or {})[name]
    if value == "error" then error("loading") end
    return value
end
GetInventoryItemID = function(_, slot) return field(slot, "id") end
GetInventoryItemLink = function(_, slot) return field(slot, "link") end
GetInventoryItemTexture = function(_, slot) return field(slot, "texture") end
GetItemInfo = function(input)
    local id = tonumber(input) or tonumber(input:match("item:(%d+)"))
    if blocked[id] then return nil end
    return "Gear " .. id, "item:" .. id, 1, 37, 0, "Armor", "Cloth", nil, nil, id + 1000
end
for _, file in ipairs({"Core/Core", "Core/Analytics", "Systems/Armory"}) do
    assert(loadfile("addon/ForeverTale/" .. file .. ".lua"))("ForeverTale", AC)
end
local function emit(event, ...)
    for _, fn in ipairs(assert(AC.handlers[event], event)) do fn(...) end
end
local function equip(slot, data, flag)
    inventory[slot] = data
    emit("PLAYER_EQUIPMENT_CHANGED", slot, flag)
end
local A = AC.Armory
local function read() return A.ReadInventorySlot(1) end
assert(read() == 0)
inventory[1] = { id = "restricted" }
assert(read() == nil)
inventory[1] = { link = "error" }
assert(read() == nil)
inventory[1] = { link = "loading", texture = 42 }
local id, link, tex = read()
assert(id == nil and link == nil and tex == 42)
inventory[1] = { id = 7, link = "item:8" }
assert(read() == nil, "conflicting identifiers must not be used")
inventory[1] = { id = 7, link = "restricted", texture = 42 }
id, link, tex = read()
assert(id == 7 and link == nil and tex == 42)
local getID, getLink = GetInventoryItemID, GetInventoryItemLink
GetInventoryItemLink = nil
assert(read() == 7)
GetInventoryItemID = nil
inventory[1] = nil
assert(read() == nil, "no identity APIs")
GetInventoryItemLink = getLink
inventory[1] = item(7)
assert(read() == 7)
GetInventoryItemID = getID

-- Establish a baseline from all 19 paperdoll slots. A pair of identical rings
-- shares lifetime counters, but replacing either slot has its own history.
for slot = 1, 19 do inventory[slot] = item(100 + slot) end
inventory[12] = item(111)
inventory[16].link = nil
emit("PLAYER_LOGIN")
assert(AC.InitDB())
local db = AC.db
emit("PLAYER_ENTERING_WORLD")
advance(5)
assert(A.GetSummary().totalOwned == 18 and #db.gearHistory == 0)
assert(A.IsItemEquipped(104) and A.IsItemEquipped(119) and A.IsItemEquipped(116))
assert(db.gearCatalog[116].name == "Gear 116" and db.gearCatalog[116].originType == "baseline")
local full = inventory
inventory = { [1] = full[1] }
A.ScanEquippedSlots(false)
assert(A.IsItemEquipped(116) and A.IsItemEquipped(119))
inventory = {}
emit("PLAYER_EQUIPMENT_CHANGED", 16, false)
advance(5)
assert(A.IsItemEquipped(116) and #db.gearHistory == 0 and #timers == 0)
inventory = full
A.TickEquipped(9)
A.OnKill()
assert(db.gearCatalog[111].equippedSec == 9 and db.gearCatalog[111].killsWith == 1)

-- A false flag with a readable replacement and a true flag with a confirmed
-- empty slot are both intentional. The flag differs between game versions.
local history = db.gearHistory
equip(11, item(211), false)
assert(A.IsItemEquipped(111) and A.IsItemEquipped(211))
assert(history[1].slotId == 11 and history[1].prevItemId == 111 and history[1].prevSec == 9)
equip(11, item(111), true)
assert(#history == 2 and history[2].prevItemId == 211 and history[2].itemId == 111)
assert(history[2].quality == 1 and history[2].itemLevel == 37)
equip(11, item(111), true)
advance(4)
assert(#history == 2, "repeated updates for one item")
equip(19, nil, true)
advance(4)
assert(not A.IsItemEquipped(119) and history[3].unequipped and history[3].itemId == 0)
assert(history[3].prevItemId == 119 and history[3].slotId == 19)
equip(19, item(119), false)
assert(#history == 4 and history[4].prevItemId == 0 and history[4].itemId == 119)

-- A transient empty read, an old link, and a newly loaded link belong to
-- one change. Cancellation and bounded retries avoid phantom removals.
equip(1, nil, false)
equip(1, { id = 201, link = "item:101" }, true)
advance(0.5)
assert(A.IsItemEquipped(101) and #history == 4)
inventory[1] = item(201)
advance(4)
assert(#history == 5 and history[5].prevItemId == 101 and history[5].itemId == 201)
local saved = db.gearCatalog[201].link
inventory[1].link = nil
A.ScanEquippedSlots(false)
assert(db.gearCatalog[201].link == saved)
equip(2, {id = "restricted", link = "error"}, false)
advance(5)
assert(A.IsItemEquipped(102) and #history == 5 and #timers == 0)

-- Item identity is useful before metadata arrives. Fill in details without
-- issuing another swap or moving the event to the next character level.
blocked[202] = true
local at = time()
equip(2, {id = 202}, true)
assert(history[6].itemId == 202)
blocked[202], inventory[2], level = nil, item(202), 13
advance(5)
assert(#history == 6 and history[6].occurredAt == at and history[6].level == 12)
assert(history[6].name == "Gear 202" and history[6].link == inventory[2].link)
assert(history[6].itemLevel == 37 and db.gearCatalog[202].itemLevel == 37)

-- Newer events in a different slot can finish before an older pending read.
equip(3, {link = "error"}, true)
advance(1.2)
equip(4, item(204), true)
inventory[3] = item(203)
advance(4)
assert(history[7].itemId == 203 and history[8].itemId == 204)
assert(history[7].occurredAt < history[8].occurredAt)
assert(A.GetSummary().history[1] == history[8])

-- Persist and restore compact v8 rows; use the real acquisition date after a
-- deferred equip while keeping the worn interval separate from time in bags.
assert(A.OnLootMessage("You receive loot: " .. item(305).link))
local acquired = time()
advance(120)
level = 14
equip(5, item(305), true)
assert(db.gearCatalog[305].firstSeenAt == acquired and db.gearCatalog[305].firstLevel == 13)
assert(db.gearCatalog[305].minLevel == 14 and history[9].level == 14)
AC.CompactCharacterSchemaV8(db, time())
for _, rec in pairs(db.gearCatalog) do setmetatable(rec, nil) end
AC.HydrateCompactDB(db)
level = 15
A.TickEquipped(3)
assert(db.gearCatalog[305].minLevel == 14 and db.gearCatalog[305].maxLevel == 15)
assert(db.gearCatalog[305].equippedSec == 3 and db.gearCatalog[111].equippedSec == 12)
equip(5, item(105), true)
assert(history[10].prevItemId == 305 and history[10].prevName == "Gear 305" and history[10].prevSec == 3)
-- The first read may still expose the previous item. A delayed metadata read
-- afterwards must never report another change for the same event.
emit("PLAYER_EQUIPMENT_CHANGED", 5, false)
advance(0.5)
inventory[5] = { id = 405 }
advance(0.6)
assert(#history == 11 and history[11].itemId == 405)
inventory[5] = nil
advance(5)
assert(#history == 11 and A.IsItemEquipped(405))
-- Rebuilding the active set for another character must discard pending reads.
equip(6, { link = "error" }, true)
AC.db = {summary = {currentLevel = 15}}
inventory = {[6] = item(406)}
A.ScanEquippedSlots(false)
advance(5)
assert(A.IsItemEquipped(406) and not A.IsItemEquipped(405))
assert(#history == 11 and #AC.db.gearHistory == 0)
assert(#timers == 0)
print("armory: inventory reads, swaps, removals, late metadata and compact history passed")
