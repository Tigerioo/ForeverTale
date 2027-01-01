-- Run from the repo root: luajit -joff scripts/test_retail_drop_events.lua [extracted AddOns directory]
local root = arg[1] and (arg[1] .. "/ForeverTale") or "addon/ForeverTale-Retail"
local ft, frame, events = {}, {}, {}
local secret = {}
local now, instance = 1800000000, "Icecrown Citadel"
local guid = "Player-555-001"
time, date, SlashCmdList = function() return now end, os.date, {}
function issecretvalue(v) return v == secret end
function UnitName() return "Hunter" end
function UnitGUID() return guid end
function GetRealmName() return "My Realm" end
function GetNormalizedRealmName() return "MyRealm" end
function GetInstanceInfo() return instance, "raid" end
function CreateFrame() return frame end
function frame:RegisterEvent(name) events[name] = true end
function frame:SetScript(name, fn) self[name] = fn end
local function fire(name, ...)
    assert(events[name], "unregistered: " .. name)
    frame:OnEvent(name, ...)
end
for _, name in ipairs({"Core/Core", "Systems/Season", "Systems/CollectionsAndGrudge", "Systems/DropLockouts",
    "Systems/DropSources", "Tools/Commands"}) do
    assert(loadfile(root .. "/" .. name .. ".lua"))("ForeverTale", ft)
end
fire("PLAYER_LOGIN")
local grudge = ft.Grudge
local inv = grudge.AddTarget(grudge.PRESETS[1])
local revenge = grudge.AddTarget(grudge.PRESETS[8])
inv.difficultyID = nil -- saved before difficulty was tracked
local custom = grudge.AddTarget({name = "Rare toy", itemID = 90001, boss = "The King", instance = "Fortress"})
local function encounter(id, name, difficulty, win)
    fire("ENCOUNTER_START", id, name, difficulty, 25)
    now = now + 1
    fire("ENCOUNTER_END", id, name, difficulty, 25, win)
end
encounter(1106, "巫妖王", 6, 0)
encounter(1106, "巫妖王", 5, 1)
encounter(1106, "巫妖王", 4, 1)
encounter(1106, "巫妖王", secret, 1)
encounter(9999, "巫妖王", 6, 1)
encounter(secret, secret, 6, secret)
assert(inv.attempts == 0, "wipe, wrong difficulty, wrong encounter, or hidden data counted")
encounter(1106, "The Lich King", 6, 1)
fire("ENCOUNTER_END", 1106, "The Lich King", 6, 25, 1)
assert(inv.attempts == 1 and inv.totalFarmSec == 1, "duplicate encounter completion")
encounter(2435, "Sylvanas Windrunner", 15, 1)
assert(revenge.attempts == 0)
encounter(2435, "Sylvanas Windrunner", 16, 1)
assert(revenge.attempts == 1)
encounter(7000, "The King", 2, 1)
instance = "Fortress"
encounter(7001, "The King of Shadows", 2, 1)
assert(custom.attempts == 0, "wrong dungeon or partial boss name counted")
encounter(7002, "The King", 2, 1)
encounter(7002, "The King", 2, 1)
assert(custom.attempts == 2, "separate pulls should count even if fast")

local gmod = grudge.AddTarget(grudge.PRESETS[6])
gmod.mountID, gmod.attempts = 1219, 12
ft.root.grudge.correctedPresets = nil
grudge.EnsureDefaults()
assert(gmod.mountID == 1217 and gmod.attempts == 12)
encounter(2276, "Mekkatorque", 17, 1)
encounter(2281, "Jaina", 16, 1)
assert(gmod.attempts == 12)
encounter(2276, "Mekkatorque", 16, 1)
encounter(2281, "Jaina", 17, 1)
assert(gmod.attempts == 14)
fire("NEW_MOUNT_ADDED", 1219)
assert(not gmod.won)
fire("NEW_MOUNT_ADDED", 1217)
assert(gmod.won)
C_MountJournal = {GetMountFromItem = function(itemID) if itemID == 98800 then return 99200 end end}
local mount = grudge.AddTarget({kind = "mount", itemID = 98800, name = "Test mount"})
fire("NEW_MOUNT_ADDED", 99200)
assert(mount.won and mount.mountID == 99200)

local function loot(text, sender, senderGUID)
    fire("CHAT_MSG_LOOT", text, sender, "", "", "", "", 0, 0, "", 0, 71, senderGUID)
end
LOOT_ITEM_SELF = "You receive loot: %s."
local item = "|cffa335ee|Hitem:50818::::|h[Invincible]|h|r"
local message = LOOT_ITEM_SELF:format(item)
loot("Someone receives loot: " .. item, "", "")
loot(message, "Hunter-OtherRealm", "")
loot(message, "Hunter", "Player-222-003")
loot(message, secret, guid)
loot(message, "", secret)
loot(secret, "Hunter", guid)
fire("ENCOUNTER_LOOT_RECEIVED", 1106, 50818, item, 1, "Hunter-Elsewhere", "HUNTER")
fire("ENCOUNTER_LOOT_RECEIVED", 1106, 50818, item, 1, secret, "HUNTER")
fire("ENCOUNTER_LOOT_RECEIVED", 1106, secret, item, 1, "Hunter", "HUNTER")
fire("NEW_MOUNT_ADDED", secret)
assert(not inv.won, "another player or unverified message awarded loot")
local before = #ft.char.life.timeline
fire("ENCOUNTER_LOOT_RECEIVED", 1106, 50818, item, 1, "Hunter-MyRealm", "HUNTER")
assert(inv.won, "missed personal encounter reward")
assert(not grudge.GetPinnedTarget(), "completed pin would redirect attempts to another target")
loot(message, "Hunter", guid)
fire("NEW_MOUNT_ADDED", 363)
assert(#ft.char.life.timeline == before + 1 and inv.attempts == 1, "duplicate reward history")
LOOT_ITEM_SELF = "你获得了物品：%1$s。"
loot("队友获得了物品：|Hitem:90001::::|h[玩具]|h。")
assert(not custom.won)
loot("你获得了物品：|Hitem:90001::::|h[玩具]|h。")
assert(custom.won, "localized player-only template missed")
loot("Received |Hitem:186642::::|h[Reins]|h", "Hunter-My Realm", guid)
assert(revenge.won and grudge.IsPlayerLootRecipient("Hunter"))
local bonus = grudge.AddTarget({ name = "Bonus", itemID = 90002 })
LOOT_ITEM_PUSHED_SELF_MULTIPLE = "You receive item: %sx%d."
loot(LOOT_ITEM_PUSHED_SELF_MULTIPLE:format("|Hitem:90002|h[Bonus]|h", 2))
assert(bonus.won and bonus.attempts == 0, "receiving loot alone must not fabricate a kill")
print("[PASS] Retail boss difficulty, duplicate kills, personal chat and encounter loot")
