-- Regression coverage for the time mirror. No client or real account data.
local AC, now, level, queue, inventory = {}, 10000, 37, {}, {}
time, date, GetTime = function() return now end, os.date, function() return now end
GetBuildInfo = function() return "1.60.1", "1", "", 16001 end
UnitLevel = function() return level end
CreateFrame = function() return { SetScript = function() end, RegisterEvent = function() end } end
GetMoney = function() return 0 end
issecretvalue = function(value) return value == "protected" end
C_Timer = { After = function(delay, fn) queue[#queue + 1] = { at = now + delay, fn = fn } end }
local function advance(delta)
    local untilTime = now + delta
    for _ = 1, 150 do
        table.sort(queue, function(a,b) return a.at < b.at end)
        if not queue[1] or queue[1].at > untilTime then now = untilTime return end
        local nextTask = table.remove(queue, 1)
        now = nextTask.at
        nextTask.fn()
    end
    error("unbounded retries")
end
local noLink, mismatch, waiting = nil, nil, nil
GetInventoryItemID = function(_, sid) return inventory[sid] end
GetInventoryItemLink = function(_, sid)
    if not inventory[sid] or noLink == sid then return nil end
    return "item:" .. (mismatch == sid and 88888 or inventory[sid])
end
GetItemInfo = function(ref)
    if waiting then return nil end
    return "Name " .. ref, ref, 2, 34
end
SlashCmdList = {}
for _, file in ipairs({"Core/Core", "Core/Analytics", "Systems/Armory", "Systems/LevelSnapshots", "Tools/Commands"}) do
    assert(loadfile("addon/ForeverTale/" .. file .. ".lua"))("ForeverTale", AC)
end
local lastMessage
AC.Print = function(message) lastMessage = message end
AC.GetPlayerMapInfo = function() return 1, "Valley" end
local db = { summary = { currentLevel = 37 }, levelSnapshots = {} }
local alt = { gearCatalog = {}, gearHistory = {}, levelHistory = {}, levelSnapshots = {} }
ForeverTaleDB = { characters = { live = db, alt = alt } }
AC.db, AC.charKey = db, "live"
local snap = AC.LevelSnapshots
local function emit(event, ...)
    for _, fn in ipairs(AC.handlers[event]) do fn(...) end
end
-- Only two items first appear at 34. The earlier thirteen remain equipped.
for _, sid in ipairs({1,2,3,5,6,7,8,9,11,12,13,15,17}) do
    alt.gearCatalog[sid] = { itemId = sid, slotId = sid, firstLevel = 26, maxLevel = 35,
        itemLevel = 30, quality = 2, firstSeenAt = 1, lastSeenAt = 95 }
end
for _, sid in ipairs({10,16}) do
    alt.gearCatalog[sid] = { itemId = sid, slotId = sid, firstLevel = 26, maxLevel = 34,
        itemLevel = 55, quality = 4, firstSeenAt = 1, lastSeenAt = 82 }
    alt.gearCatalog[100 + sid] = { itemId = 100 + sid, slotId = sid, firstLevel = 29, minLevel = 34,
        maxLevel = 35, firstSeenAt = 50, lastSeenAt = 97, itemLevel = 32, quality = 2 }
end
alt.levelHistory[1] = { level = 34, reachedAt = 80, zone = "Hill", totalPlayedSec = 777 }
local s, levels, map = snap.GetSnapshot("alt", 34)
assert(#levels == 10 and map[27] and map[33] and not map[25] and not map[36])
assert(not next(alt.levelSnapshots) and not next(db.levelSnapshots))
assert(s.estimated and s.slotCount == 15 and s.ts == 80 and s.playedSec == 777 and s.zone == "Hill")
assert(s.slots[10].itemId == 110 and s.slots[16].itemId == 116 and s.slots[5].itemId == 5)
assert(s.qualityCounts[2] == 15 and s.avgIlvl == 30.3)
assert(snap.IsUnknownSlot(s, 14) and not snap.IsUnknownSlot(s, 11))
assert(not snap.GetSnapshot("alt", 36))
alt.levelSnapshots[27] = { source = "live", slots = {}, slotCount = 0 }
assert(snap.GetSnapshot("alt", 27).slotCount == 15)
local diff = snap.GetDiff("alt", 34, nil, levels, map)
assert(#diff.changes == 2 and diff.comparableCount == 15 and diff.unknownCount == 4 and diff.prevLevel == 33)
assert(diff.changedBySlot[16].oldItem.itemId == 16 and diff.changedBySlot[16].newItem.itemId == 116)
alt.gearHistory[1] = { occurredAt = 84, level = 34, slotId = 17, itemId = 0, unequipped = true }
alt.gearHistory[2] = { occurredAt = 88, level = 34, slotId = 10, itemId = 77, quality = 0, name = "Worn" }
local edited = snap.GetSnapshot("alt", 34)
assert(not edited.slots[17] and not snap.IsUnknownSlot(edited, 17) and edited.slots[10].itemId == 77)
assert(edited.qualityCounts[0] == 1 and not snap.GetDiff("alt", 34).changedBySlot[17].newItem)
-- One saved slot must neither hide fourteen known slots nor be replaced by an estimate.
local fragment = { source = "live", ts = 90, slots = { [5] = { itemId = 999 } }, emptySlots = { [1] = true } }
alt.levelSnapshots[34] = fragment
local mixed = snap.GetSnapshot("alt", 34)
assert(mixed.level == 34 and mixed.estimated and mixed.inferredSlots[10] and not mixed.inferredSlots[5])
assert(mixed.slots[5].itemId == 999 and not mixed.slots[1] and mixed.emptySlots[1])
assert(mixed.slots[10].itemId == 77 and mixed.emptySlots[17] and mixed.slotCount == 13)
assert(fragment.slots[10] == nil and not fragment.estimated and fragment.emptySlots[17] == nil)
alt.levelSnapshots[34] = { source = "live", complete = true, level = 34, slots = { [5] = { itemId = 999 } } }
assert(snap.GetSnapshot("alt", 34) == alt.levelSnapshots[34])
assert(not snap.IsUnknownSlot(alt.levelSnapshots[34], 17))
assert(not next(db.levelSnapshots))

-- Inventory reads include both identical rings and the two cosmetic slots.
for sid = 1, 19 do inventory[sid] = 2000 + sid end
inventory[12], noLink = inventory[11], 16
local actual, ok = snap.Capture(nil, "manual")
assert(ok and actual.complete and actual.slotCount == 19 and actual.ilvlCount == 17)
assert(actual.slots[16].link == "item:2016" and actual.slots[11].itemId == actual.slots[12].itemId)
assert(not snap.Capture(36, "manual") and not db.levelSnapshots[36])
noLink, mismatch = nil, 5
SlashCmdList.FOREVERTALE("snap now")
assert(lastMessage:find("未保存") and db.levelSnapshots[37] == actual)
mismatch, inventory[9] = nil, "protected"
local _, saved = snap.Capture()
assert(not saved)
inventory[9] = 2009
local prior = inventory
inventory = { [10] = 2010, [16] = 2016 }
emit("PLAYER_EQUIPMENT_CHANGED", 10, true)
advance(10)
assert(db.levelSnapshots[37] == actual and #queue == 0)
inventory = prior
inventory[10] = 4010
emit("PLAYER_EQUIPMENT_CHANGED", 10, false)
advance(2)
local new = db.levelSnapshots[37]
assert(new.slotCount == 19 and new.slots[10].itemId == 4010 and new.slots[5].itemId == 2005)
-- A pending hand swap at level-up belongs to both the departing and incoming set.
inventory[16] = 4016
emit("PLAYER_EQUIPMENT_CHANGED", 16, true)
emit("PLAYER_LEVEL_UP", 38)
assert(db.levelSnapshots[37].slots[16].itemId == 4016 and db.levelSnapshots[38].slotCount == 19)
level, db.summary.currentLevel = 38, 38
inventory[17] = nil
emit("PLAYER_EQUIPMENT_CHANGED", 17, false)
advance(2)
assert(db.levelSnapshots[38].slotCount == 18 and db.levelSnapshots[37].slotCount == 19)
diff = snap.GetDiff("live", 38)
assert(diff.comparableCount == 19 and #diff.changes == 1 and not diff.changedBySlot[17].newItem)
local frozen = db.levelSnapshots[38]
emit("PLAYER_LEVEL_UP", 39)
level, db.summary.currentLevel = 39, 39
emit("PLAYER_LEVEL_UP", 40)
level, db.summary.currentLevel = 40, 40
inventory[17], waiting = 5017, true
emit("PLAYER_EQUIPMENT_CHANGED", 17, true)
advance(1)
assert(db.levelSnapshots[40].slots[17].itemId == 5017)
waiting = nil
advance(6)
assert(db.levelSnapshots[38] == frozen and db.levelSnapshots[39].slotCount == 18)
assert(db.levelSnapshots[40].slotCount == 19 and db.levelSnapshots[40].slots[17].ilvl == 34)
assert(snap.GetDiff("live", 40).changedBySlot[17].oldItem == nil)
emit("PLAYER_EQUIPMENT_CHANGED", 5, true)
advance(0.9)
inventory[5] = 6005
advance(6)
assert(db.levelSnapshots[40].slots[5].itemId == 6005 and #queue == 0)
print("snapshots: level ranges, full outfits, swaps, removals, delayed data and level transitions passed")
