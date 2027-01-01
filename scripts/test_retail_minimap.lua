-- Run from the repo root: luajit -joff scripts/test_retail_minimap.lua [extracted AddOns directory]
local source = arg[1] and (arg[1] .. "/ForeverTale") or "addon/ForeverTale-Retail"
time, date, SlashCmdList = os.time, os.date, {}
local map = {
    GetCenter = function() return 20, 30 end,
    GetEffectiveScale = function() return 2 end,
}
function GetCursorPosition() return 40, 80 end

local events, button, count
local frame = {}
function frame:RegisterEvent(name) self.events[name] = true end
function frame:SetScript(key, fn) self[key] = fn end
function frame:GetScript(key) return self[key] end
function frame:GetParent() return self.parent end
function frame:SetParent(parent) self.parent = parent end
function frame:EnableMouse(enabled) self.mouse = enabled end
function frame:SetSize(w, h) self.width, self.height = w, h end
function frame:Hide() self.hidden = true end
function frame:Show() self.hidden = false end
function frame:ClearAllPoints() self.anchor = nil end
function frame:SetPoint(...) self.anchor = {...} end
function frame:CreateTexture() return setmetatable({}, {__index = frame}) end
function frame:SetFrameStrata() end
function frame:RegisterForClicks() end
function frame:RegisterForDrag() end
function frame:SetTexture() end
function CreateFrame(kind, name, parent)
    local f = setmetatable({parent = parent, events = {}}, {__index = frame})
    if kind == "Frame" and name == "ForeverTaleEventFrame" then
        events = f
    else
        assert(kind == "Button" and name == "ForeverTaleMinimapButton" and parent == map)
        count, button = count + 1, f
    end
    return f
end
local function fire(event, ...)
    assert(events.events[event])
    events:OnEvent(event, ...)
end
local function login(minimap, hidden)
    Minimap, button, count = minimap, nil, 0
    ForeverTaleDB = {settings = {minimapHidden = hidden}}
    ForeverTaleCharDB = nil
    local ft = {}
    for _, name in ipairs({"Core/Core", "UI/HUD", "Tools/Commands"}) do
        assert(loadfile(source .. "/" .. name .. ".lua"))("ForeverTale", ft)
    end
    -- Keep only the minimap part of the HUD active.
    ft.HUD.Build, ft.HUD.Refresh = function() end, function() end
    fire("PLAYER_LOGIN")
    assert(ft.state.initialized)
    return ft
end

login(nil, false)
assert(count == 0)
Minimap = map
fire("PLAYER_ENTERING_WORLD", true, false)
assert(count == 1 and button.mouse and button.OnClick and not button.hidden, "missed late Minimap")

local ft = login(map, false)
assert(count == 1 and button.mouse and button.width == 31 and button.height == 31, "missing or non-interactive minimap button")
assert(button.anchor[2] == map and button.OnClick and not button.OnUpdate)
local original, center = button.anchor, map.GetCenter
map.GetCenter = function() return nil, nil end
button:OnDragStart()
button:OnUpdate()
assert(button.anchor == original, "drag moved the button before the minimap was laid out")
map.GetCenter = center
button:OnUpdate()
assert(math.abs(ft.GetSetting("minimapAngle") - 90) < 0.001)
button:OnDragStop()
assert(not button.OnUpdate)

-- A drawer adopts the button in the middle of a drag, before first world entry.
button:OnDragStart()
local drag = assert(button.OnUpdate)
local drawer = {}
button:SetParent(drawer)
button:SetPoint("TOPLEFT", drawer, "TOPLEFT", 0, 0)
local anchor = button.anchor
button:Hide()
button:OnUpdate()
button:OnDragStart()
assert(not button.OnUpdate and button.anchor == anchor)
fire("PLAYER_ENTERING_WORLD", true, false)
fire("PLAYER_ENTERING_WORLD", false, false)
assert(count == 1 and button.hidden and button.parent == drawer and button.anchor == anchor)
local opened, posted = 0, 0
ft.UI = { Toggle = function() opened = opened + 1 end }
ft.Poster = { Toggle = function() posted = posted + 1 end }
button:OnClick("LeftButton")
button:OnClick("RightButton")
assert(opened == 1 and posted == 1, "drawer must preserve left and right click actions")

-- Preserve another addon's script even if a previously scheduled drag callback runs.
local function foreign() end
button:SetScript("OnUpdate", foreign)
drag(button)
button:OnDragStop()
assert(button.OnUpdate == foreign and button.anchor == anchor)
button:SetParent(map)
button:OnDragStart()
button:OnDragStop()
assert(button.OnUpdate == foreign and button.anchor == anchor)
button:SetScript("OnUpdate", nil)
button:OnDragStart()
button:SetScript("OnUpdate", foreign)
drag(button)
button:OnDragStop()
assert(button.OnUpdate == foreign and button.anchor == anchor)
button:SetScript("OnUpdate", nil)
button:OnDragStart()
button:OnUpdate()
button:OnDragStop()
assert(not button.OnUpdate and button.anchor[2] == map)

login(map, true)
fire("PLAYER_ENTERING_WORLD", false, true)
assert(count == 1 and button.hidden)
print("[PASS] ForeverTale Retail minimap login, late creation, drawer ownership and dragging")
