-- From repo root: luajit -joff scripts/test_retail_drops.lua [extracted AddOns directory]
local root = arg[1] and (arg[1] .. "/ForeverTale") or "addon/ForeverTale-Retail"
local now = os.time({year = 2026, month = 1, day = 6, hour = 12})
time, date, SlashCmdList = function() return now end, os.date, {}
function UnitName() return "Hunter" end
function GetRealmName() return "Realm" end

local secret = setmetatable({}, {__index = function() error("restricted field read") end})
local function corpse(npc, spawn)
    return "Creature-0-1-2-3-" .. npc .. "-" .. spawn
end
local hiddenGUID = corpse(701, "FFFF")
function issecretvalue(v) return v == secret or v == hiddenGUID end
local slots, queries, messages = {}, 0, {}
function GetNumLootItems()
    queries = queries + 1
    if slots == secret then return secret end
    return #slots
end
function GetLootSourceInfo(i)
    if not slots[i] then error("unavailable slot") end
    return unpack(slots[i])
end
DEFAULT_CHAT_FRAME = {AddMessage = function(_, text) messages[#messages + 1] = text end}

local frame, registered, callbacks, lines
function CreateFrame() return frame end
Enum = { TooltipDataType = { Item = 0, Unit = 2 } }
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn)
    assert(not callbacks[kind], "duplicate tooltip hook")
    callbacks[kind] = fn
end }
GameTooltip = {AddLine = function(_, line) lines[#lines + 1] = line end}
local function tooltip(kind, data, owner)
    lines = {}
    callbacks[Enum.TooltipDataType[kind]](owner or GameTooltip, data)
    return table.concat(lines, "\n")
end
local function fire(name, ...)
    assert(registered[name], "missing event " .. name)
    frame:OnEvent(name, ...)
end
local function login()
    local ft = {}
    frame, registered, callbacks = {}, {}, {}
    function frame:RegisterEvent(name) registered[name] = true end
    function frame:SetScript(name, fn) self[name] = fn end
    for _, name in ipairs({"Core/Core", "Systems/CollectionsAndGrudge", "Systems/DropLockouts", "Systems/DropSources", "Tools/Commands"}) do
        assert(loadfile(root .. "/" .. name .. ".lua"))("ForeverTale", ft)
    end
    fire("PLAYER_LOGIN")
    return ft, ft.Grudge
end
local ft, g = login()
g.InstallDropTooltips()
fire("LOOT_READY")
assert(queries == 0, "loot enumeration with no NPC targets")

-- Percentages are optional. A blank value must never imply a guessed rate.
for text, rate in pairs({["0.5"] = 0.5, [" .125 % "] = 0.125, ["1 / 200"] = 0.5, ["100%"] = 100}) do
    assert(g.ParseRate(text) == rate, text)
end
local blank, err = g.ParseRate("  ")
assert(not blank and not err and not g.ParseRate(secret))
for _, text in ipairs({"no", "0", "-1", "1/0", "0/1", "101%", "1/2%", "0.000000001"}) do
    local rate, why = g.ParseRate(text)
    assert(not rate and why, "accepted invalid rate " .. text)
end
assert(not g.AddTarget({name = "Invalid", dropRate = "101"}))
assert(not g.AddTarget({name = "Ambiguous", boss = "Boss", npcID = 701}))
local target = g.AddTarget({id = "boss", name = "Boss reward", initialCount = 8, dropRate = "10%"})
local me, alt = ft.charKey, "Alt-Realm"
local history = { [me] = { count = 10, details = {{name = "Boss", count = 10}} }, [alt] = {count = 20} }
ft.root.grudge.officialKills[target.id] = history
assert(g.GetDropProgress(target).total == 30, "overlapping initial and official counts added")
g.RecordAttempt(target, 23, "boss")
local eff = g.GetEffectiveAttempts(target)
assert(eff.total == 31 and eff.officialTotal == 30 and eff.postInstallTotal == 1)
assert(eff.perChar[me] == 11 and eff.perChar[alt] == 20 and eff.officialDetails[1].charKey == me)
history[me].count = 11
local p = g.GetDropProgress(target)
assert(p.total == 31 and p.officialTotal == 31, "server catch-up counted one kill twice")
assert(p.day == 1 and p.week == 1 and p.month == 1 and p.session == 1 and p.sessionSec == 23)
assert(math.abs(p.dry - 100 * 0.9^31) < 1e-8 and math.abs(p.chance + p.dry - 100) < 1e-8)
now = now + 86400
p = g.GetDropProgress(target)
assert(p.day == 0 and p.week == 1 and p.month == 1)
now = now + 7 * 86400
p = g.GetDropProgress(target)
assert(p.week == 0 and p.month == 1 and p.session == 1)
now = now + 31 * 86400
assert(g.GetDropProgress(target).month == 0)
g.RecordAttempt(target, 0, "manual")
ft, g = login() -- same saved variables, fresh module-local session
p = g.GetDropProgress(target)
assert(p.total == 32 and p.session == 0 and p.sessionSec == 0 and p.day == 1 and p.week == 1 and p.month == 1)
local long = g.GetDropProgress({dropRate = 1, initialCount = 100000})
assert(long.chance < 100 and long.dry > 0 and g.FormatPercent(long.chance) == ">99.99%")
assert(g.GetDropProgress({dropRate = 100, attempts = 1}).chance == 100)
assert(g.GetDropProgress({dropRate = 100}).chance == 0)

-- Two different rewards can share an NPC. Stack sizes and overlapping AoE slots
-- must not increase the number of unique sources.
local pet = g.AddTarget({id = "pet", name = "Rare pet", itemID = 801, npcID = 701,
    kind = "pet", dropRate = "1/200", initialCount = 10})
local first, second, third = corpse(701, "A"), corpse(701, "B"), corpse(702, "A")
assert(tooltip("Unit", {guid = first}):find("Rare pet", 1, true))
local toy = g.AddTarget({id = "toy", name = "Rare toy", itemID = 802, npcID = 701, kind = "toy"})
local other = g.AddTarget({id = "other", name = "Other loot", itemID = 803, npcID = 702})
local duplicate, added = g.AddTarget({name = "Duplicate", itemID = 801})
assert(duplicate == pet and not added)
messages = {}
ft.SetSetting("dropAttemptMessages", false)
slots = secret
fire("LOOT_READY")
slots = {{first, 5, second, 3, first, 1}, false, {second, 1, third, 6, hiddenGUID, 2},
    {"Player-1-2", 1, "GameObject-0-1-2-3-701-A", 1, secret, 1, corpse(999, "C"), 1}}
fire("LOOT_READY")
fire("LOOT_OPENED")
fire("LOOT_READY")
assert(#messages == 0 and pet.attempts == 2 and toy.attempts == 2 and other.attempts == 1)
assert(pet.history[1].source == "npc" and not pet.won and not other.won)
p = g.GetDropProgress(pet)
assert(p.total == 12 and p.session == 2 and p.week == 2 and p.kindLabel == "宠物")
assert(g.GetDropProgress(toy).chance == nil and g.GetDropProgress(toy).kindLabel == "玩具")

local unit, item = {guid = first}, {id = 801}
local text = tooltip("Item", item)
assert(text:find("Rare pet") and text:find("累计 12 次") and text:find("0.5%", 1, true)
    and text:find("5.84%", 1, true) and not text:find("Rare toy"), "item tooltip missing progress")
text = tooltip("Unit", unit)
assert(text:find("Rare pet") and text:find("Rare toy") and not text:find("Other loot"))
assert(not tooltip("Item", {id = 802}):find("%", 1, true), "invented rate for unknown drop")
assert(tooltip("Unit", {guid = hiddenGUID}) == "" and tooltip("Unit", secret) == "")
assert(tooltip("Item", {id = secret}) == "" and tooltip("Item", item, {}) == "")
ft.SetSetting("dropTooltips", false)
assert(tooltip("Unit", unit) == "" and tooltip("Item", item) == "")
ft.SetSetting("dropTooltips", true)
ft.SetSetting("dropAttemptMessages", true)
g.RemoveTarget(toy.id)
assert(tooltip("Item", {id = 802}) == "" and not tooltip("Unit", unit):find("Rare toy"))
slots = {{corpse(701, "C"), 1}}
fire("LOOT_OPENED")
assert(pet.attempts == 3 and toy.attempts == 2 and #messages == 1 and messages[1]:find("Rare pet"))

local before = #ft.char.life.timeline
fire("ENCOUNTER_LOOT_RECEIVED", 0, 801, "", 1, "Hunter-OtherRealm")
assert(not pet.won)
fire("ENCOUNTER_LOOT_RECEIVED", 0, 801, "", 1, "Hunter-Realm")
g.OnPersonalLoot(801)
slots = {{corpse(701, "D"), 1}}
fire("LOOT_READY")
assert(pet.won and pet.attempts == 3 and not other.won and #ft.char.life.timeline == before + 1)
assert(tooltip("Item", item) == "" and tooltip("Unit", unit) == "")
print("[PASS] Retail drop rates, history, sessions, NPC sources, tooltips and personal rewards")
