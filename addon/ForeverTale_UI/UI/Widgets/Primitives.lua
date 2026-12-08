-- ForeverTale: Shared v2.0 UI Primitives, Visual Views Namespace & Shared Shell State
-- Provides 3D rotatable DressUp/PlayerModel, C-key paperdoll slots, vector line segments, and pill layouts.

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local VV = AC.VisualViews or {}
AC.VisualViews = VV
VV.CONTENT_W = 854
VV.CONTENT_H = 600

-- Shared selected character state across Shell, Dialogs, and Classic/Visual Views
AC.UIState = AC.UIState or { selectedCharKey = nil }

function AC.GetSelectedCharKey()
    return AC.UIState.selectedCharKey or AC.charKey
end

function AC.SetSelectedCharKey(charKey)
    AC.UIState.selectedCharKey = charKey
end

local function GetC()
    return AC.Charts
end

function VV.ClearPool(pool)
    if not pool then return end
    for i = 1, #pool do
        if pool[i] and pool[i].Hide then
            pool[i]:Hide()
        end
    end
end

function VV.FormatShortDate(ts)
    if not ts or ts <= 0 then return "--" end
    return date("%m-%d %H:%M", ts)
end

function VV.AddCardHeader(card, title, rightHint, titleColor)
    local t = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    t:SetPoint("TOPLEFT", 12, -10)
    t:SetText(title)
    local tc = titleColor or { 0.92, 0.78, 0.48 }
    t:SetTextColor(tc[1], tc[2], tc[3])

    local r = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r:SetPoint("TOPRIGHT", -12, -11)
    r:SetText(rightHint or "")
    r:SetTextColor(0.56, 0.51, 0.43)
    return t, r
end

-- ============================================================================
-- Shared v2.0 Visual Primitives (Rotatable 3D Model, Line Segments, Paperdoll Slots)
-- ============================================================================

function VV.CreateRotatableModel(parent, w, h, frameType)
    local kind = frameType or "DressUpModel"
    local ok, m = pcall(CreateFrame, kind, nil, parent)
    if not ok or not m then
        ok, m = pcall(CreateFrame, "PlayerModel", nil, parent)
    end
    if not ok or not m then
        m = CreateFrame("Frame", nil, parent)
    end
    m:SetSize(w, h)
    m:EnableMouse(true)
    if type(m.EnableMouseWheel) == "function" then
        pcall(m.EnableMouseWheel, m, true)
    end
    m._facing = 0.22
    m._zoom = 1.0
    m._dragging = false
    m._lastX = 0

    local function stopDrag(self)
        self._dragging = false
        self:SetScript("OnUpdate", nil)
    end

    m:SetScript("OnMouseDown", function(self, btn)
        if btn == "LeftButton" and type(GetCursorPosition) == "function" and type(self.SetFacing) == "function" then
            self._dragging = true
            self._lastX = select(1, GetCursorPosition()) or 0
            -- OnUpdate ONLY active while actively dragging; cleared immediately on MouseUp/Hide!
            self:SetScript("OnUpdate", function(s)
                if not s._dragging then
                    s:SetScript("OnUpdate", nil)
                    return
                end
                local cx = select(1, GetCursorPosition()) or s._lastX
                local dx = cx - s._lastX
                s._lastX = cx
                if dx ~= 0 then
                    s._facing = (s._facing or 0) + dx * 0.015
                    pcall(s.SetFacing, s, s._facing)
                end
            end)
        end
    end)
    m:SetScript("OnMouseUp", stopDrag)
    m:SetScript("OnHide", stopDrag)
    m:SetScript("OnMouseWheel", function(self, delta)
        if type(self.SetCamDistanceScale) == "function" then
            self._zoom = math.max(0.55, math.min(1.65, (self._zoom or 1.0) - (delta or 0) * 0.12))
            pcall(self.SetCamDistanceScale, self, self._zoom)
        end
    end)

    function m:ResetCamera(facing, zoom)
        self._facing = facing or 0.22
        self._zoom = zoom or 1.0
        if type(self.SetFacing) == "function" then pcall(self.SetFacing, self, self._facing) end
        if type(self.SetCamDistanceScale) == "function" then pcall(self.SetCamDistanceScale, self, self._zoom) end
    end

    return m
end

function VV.DrawSegment(parent, pool, idx, x1, y1, x2, y2, thickness, r, g, b, a)
    local line = pool[idx]
    if not line then
        if type(parent.CreateLine) == "function" then
            local ok, l = pcall(parent.CreateLine, parent, nil, "ARTWORK")
            if ok and l then
                line = l
                line._isLine = true
            end
        end
        if not line then
            line = parent:CreateTexture(nil, "ARTWORK")
            line._isLine = false
        end
        pool[idx] = line
    end
    if line._isLine then
        line:SetThickness(thickness or 2)
        line:SetColorTexture(r, g, b, a or 1)
        line:ClearAllPoints()
        line:SetStartPoint("BOTTOMLEFT", parent, x1, y1)
        line:SetEndPoint("BOTTOMLEFT", parent, x2, y2)
        line:Show()
    else
        local mx, my = (x1 + x2) * 0.5, (y1 + y2) * 0.5
        local len = math.max(2, math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2))
        line:ClearAllPoints()
        line:SetPoint("CENTER", parent, "BOTTOMLEFT", mx, my)
        line:SetSize(len, thickness or 2)
        line:SetColorTexture(r, g, b, a or 1)
        line:Show()
    end
    return idx + 1
end

function VV.CreatePaperdollSlot(parent, size)
    local C = GetC()
    size = size or 42
    local btn = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    btn:SetSize(size, size)
    C.ApplyBox(btn, { 0.08, 0.072, 0.062, 0.94 }, { 0.30, 0.26, 0.20, 0.72 }, 1)

    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetPoint("TOPLEFT", 2, -2)
    btn.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    btn.emptyLbl = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.emptyLbl:SetPoint("CENTER", 0, 0)
    btn.emptyLbl:SetTextColor(0.45, 0.40, 0.34)

    btn.newTag = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.newTag:SetPoint("TOPRIGHT", -1, -1)
    btn.newTag:SetTextColor(0.32, 0.95, 0.58)
    btn.newTag:Hide()

    btn.hl = btn:CreateTexture(nil, "OVERLAY")
    btn.hl:SetAllPoints(btn)
    btn.hl:SetColorTexture(1.0, 0.88, 0.48, 0.16)
    btn.hl:Hide()

    btn:SetScript("OnEnter", function(self)
        self.hl:Show()
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self._item and type(self._item.link) == "string" and self._item.link ~= "" then
                local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, self._item.link)
                if not ok then
                    GameTooltip:SetText(self._item.name or L["未知装备"], 0.96, 0.82, 0.46)
                end
                if self._extraHint and self._extraHint ~= "" then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine(self._extraHint, 0.48, 0.92, 0.86, true)
                end
            else
                GameTooltip:SetText(self._slotLabel or L["空槽位"], 0.72, 0.66, 0.56)
                GameTooltip:AddLine(L["该等级快照此部位未佩戴装备"], 0.55, 0.50, 0.42)
            end
            GameTooltip:Show()
        end
    end)
    btn:SetScript("OnLeave", function(self)
        self.hl:Hide()
        if GameTooltip then GameTooltip:Hide() end
    end)
    btn:SetScript("OnClick", function(self)
        if not self._item then return end
        if IsShiftKeyDown and IsShiftKeyDown() and AC.DeepData and AC.DeepData.TryInsertChatLink then
            AC.DeepData.TryInsertChatLink(self._item.link)
        elseif self._onSelect then
            self._onSelect(self._item, self._slotId)
        end
    end)

    function btn:SetSlotItem(slotId, slotLabel, item, isNew, extraHint, highlightDiff)
        self._slotId = slotId
        self._slotLabel = slotLabel
        self._item = item
        self._extraHint = extraHint
        if item then
            self.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            self.icon:Show()
            self.emptyLbl:SetText("")
            local qr, qg, qb = 0.75, 0.72, 0.65
            if AC.Armory and AC.Armory.GetQualityColor then
                qr, qg, qb = AC.Armory.GetQualityColor(item.quality or 1)
            end
            if highlightDiff then
                self:SetBackdropBorderColor(0.32, 0.95, 0.86, 1.0)
                self:SetBackdropColor(0.08, 0.18, 0.18, 0.96)
            else
                self:SetBackdropBorderColor(qr, qg, qb, 0.95)
                self:SetBackdropColor(qr * 0.16, qg * 0.16, qb * 0.16, 0.92)
            end
            if isNew then
                self.newTag:SetText(L["新"])
                self.newTag:Show()
            else
                self.newTag:Hide()
            end
        else
            self.icon:Hide()
            self.emptyLbl:SetText(slotLabel or "")
            self:SetBackdropBorderColor(0.28, 0.24, 0.19, 0.60)
            self:SetBackdropColor(0.06, 0.055, 0.048, 0.80)
            self.newTag:Hide()
        end
    end

    return btn
end

-- Layout horizontal row of auto-sized pill buttons with guaranteed spacing (zero overlap!)
function VV.LayoutPillRow(buttons, startX, y, gap)
    local x = startX or 0
    gap = gap or 8
    for _, b in ipairs(buttons) do
        if b and b.GetWidth then
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", x, y or 0)
            x = x + (b:GetWidth() or 80) + gap
        end
    end
    return x
end

