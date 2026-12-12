-- Synthetic character progress and UI objects. No SavedVariables or game client required.
local function noop() end
local timer, pills, selected = nil, {}, "alt"
local Methods = {}
local function node(kind)
    return setmetatable({ kind = kind, scripts = {}, shown = true }, { __index = Methods })
end
for key in ("SetPoint SetHeight SetWidth SetAllPoints SetBackdropColor SetBackdropBorderColor SetBackdrop SetRotation SetFrameStrata SetClipsChildren SetFrameLevel SetTexCoord SetJustifyH SetTextColor SetVertexColor SetColorTexture SetSpacing SetDesaturated SetTexture SetWordWrap SetAlpha SetBlendMode SetStatusBarTexture SetMinMaxValues SetStatusBarColor SetValue ClearAllPoints SetActive"):gmatch("%S+") do
    Methods[key] = noop
end
function Methods:CreateFontString() return node() end
function Methods:CreateTexture() return node() end
function Methods:SetHighlightTexture(t) self.highlight = t end
function Methods:SetFrameStrata(s) self.strata = s end
function Methods:GetFrameLevel() return 1 end
function Methods:EnableMouse(v) self.mouse = v end
function Methods:RegisterForClicks(v) self.click = v end
function Methods:SetScript(k, fn) self.scripts[k] = fn end
function Methods:SetText(text) self.text = text end
function Methods:SetSize(w) self.w = w end
function Methods:GetWidth() return self.w end
function Methods:IsMouseOver() return self.hover end
function Methods:IsShown() return self.shown end
function Methods:SetShown(v) if v then self:Show() else self:Hide() end end
function Methods:Show() self.shown = true end
function Methods:Hide()
    if self.shown and self.scripts.OnHide then self.scripts.OnHide(self) end
    self.shown = false
end
CreateFrame, UIParent = node, node()
C_Timer = { After = function(_, f) timer = f end }
local AC = {
    L = setmetatable({}, { __index = function(_, k) return k end }),
    db = {}, charKey = "live", uiFrame = node(), RegisterEvent = noop, Print = noop,
    SafeBool = noop, SafeCall = noop, GetEpoch = function() return 1 end,
    GetSetting = function(k) return k == "onboardingDone" or k == "alertBanner" end,
    SetSelectedCharKey = function(key) selected = key end,
    VisualViews = { CONTENT_W = 854, CONTENT_H = 600, LayoutPillRow = noop },
    Charts = {
        CreateCard = node, ApplyBox = noop, COLORS = { borderGold = {} },
        CreatePillButton = function(_, label, _, _, f)
            local b = node()
            b.label, b.press, pills[label] = node(), f, b
            return b
        end,
    },
}
ForeverTale = AC
AC.Analytics = { GetCharacterDB = function(k)
    if k == "live" then return AC.db, true end
    return {}, false
end }
for _, file in ipairs({"ForeverTale/Systems/Stamps", "ForeverTale/UI/Alerts",
        "ForeverTale_UI/UI/Views/LifeStampsView", "ForeverTale_UI/UI/Shell"}) do
    assert(loadfile("addon/" .. file .. ".lua"))("ForeverTale", AC)
end
local function upvalue(fn, key, replacement)
    for i = 1, 60 do
        local name, val = debug.getupvalue(fn, i)
        if name == key then
            if replacement ~= nil then debug.setupvalue(fn, i, replacement) end
            return val
        end
    end
    error("Missing upvalue " .. key)
end
-- Keep real routing, cache and view code. Suppress only unrelated shell chrome.
upvalue(AC.RefreshUI, "UpdateShellVisuals", noop)
upvalue(AC.OpenTab, "selectedCharKey", "alt")
local view = AC.VisualViews.BuildLifeStampsView(AC.uiFrame, { getCharKey = function() return selected end })
upvalue(AC.RefreshUI, "views").stamps = view
local stamps, byId, shares = {}, {}, 0
for i = 1, 24 do
    local s = { id = "seal" .. i, name = "Title " .. i, series = "series", rankLabel = "", hex = "",
        tier = 0, rank = 1, score = i, isSecret = i == 1 or i == 22, theme = i == 2 and "fun" or "journey" }
    stamps[i], byId[s.id] = s, s
end
local function earn(i, tier)
    stamps[i].unlocked, stamps[i].tier, stamps[i].rank = true, tier or 1, tier or 1
end
AC.Stamps.RegisterCatalog(stamps)
AC.Stamps.EvaluateAll = function() return { stamps = stamps, byId = byId } end
AC.Stamps.ShareStampToChat = function() shares = shares + 1 end
AC.Alerts.BroadcastToGuild = noop
local check = AC.Stamps.CheckTierUps
earn(2)
check(false)
earn(3)
check(true)
assert(not AC.db.recentStampIds and not AC.Alerts.bannerFrame)
AC.OpenTab("stamps")
pills["生活趣味"].press()
earn(21, 2); earn(22, 3); earn(11)
assert(#check(false) == 3)
assert(#AC.db.recentStampIds == 3 and AC.db.recentStampIds[3] == "seal11")
local b = AC.Alerts.bannerFrame
assert(b.kind == "Button" and b.mouse and b.click == "LeftButtonUp")
assert(b.highlight and b.strata == "DIALOG")
b.hover = true
b.scripts.OnUpdate(b, 30)
b.scripts.OnClick(b, "RightButton")
assert(b:IsShown() and selected == "alt")
b.scripts.OnClick(b, "LeftButton")
assert(not b:IsShown() and selected == "live" and view.dossier._stamp.id == "seal22")
assert(view.stampPageLbl.text == "3 / 3" and view.sealTiles[3].latest:IsShown())
assert(not AC.db.pendingStampId and shares == 0)
timer()
b.primaryBtn.scripts.OnClick(b.primaryBtn, "LeftButton")
assert(view.dossier._stamp.id == "seal21" and view.sealTiles[2].name.text == "Title 21")
assert(shares == 0)
view.sealTiles[1].scripts.OnClick(view.sealTiles[1], "LeftButton")
earn(11, 2)
check(false)
b.hover = false
b.scripts.OnUpdate(b, 30)
assert(not b:IsShown() and #AC.db.recentStampIds == 3 and AC.db.pendingStampId == "seal11")
view:Refresh()
assert(view.dossier._stamp.id == "seal20", "a fresh gain must not steal focus mid-visit")
view:Hide()
AC.OpenTab("stamps")
assert(view.dossier._stamp.id == "seal11" and view.stampPageLbl.text == "2 / 3")
assert(view.sealTiles[1].latest:IsShown() and not AC.db.pendingStampId)
pills["最近获得"].press()
assert(view.stampPageLbl.text == "1 / 1" and view.sealTiles[2].name.text == "Title 22")
view.sealTiles[3].scripts.OnClick(view.sealTiles[3], "LeftButton")
view:Hide()
AC.OpenTab("stamps")
assert(view.dossier._stamp.id == "seal21" and shares == 0)
selected = "alt"
view:Refresh()
assert(not pills["最近获得"]:IsShown() and not view.sealTiles[1].latest:IsShown())
AC.Alerts.NotifyBanner({ title = "other", openTab = "overview" })
b.scripts.OnClick(b, "LeftButton")
assert(b:IsShown() and b.strata == "HIGH" and shares == 0, "ordinary notifications keep their old controls")
AC.Alerts.HideBanner()
earn(13)
check(false)
b.secondaryBtn.scripts.OnClick(b.secondaryBtn, "LeftButton")
assert(not b:IsShown() and shares == 1)
print("Stamp discovery: seed, batch, HUD, queue, exact pages, cache, history and alt isolation passed")
