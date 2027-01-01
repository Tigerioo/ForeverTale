-- ForeverTale: Shared v0.4.0 Visual UI Primitives
-- Provides zero-idle-CPU 3D rotatable PlayerModel/DressUpModel, C-key paperdoll slots, and pill layout helpers.

local _, AT = ...
local L = AT.L

local VV = {}
AT.VisualViews = VV
VV.CONTENT_W = 854
VV.CONTENT_H = 600

-- Single-line fields use the player's font, including any custom UI font.
-- Measure the unwrapped string before constraining it to its own column.
function VV.FitLine(label, value, width, height)
    if label._fittedValue == value then return end
    label._fittedValue = value
    if label._baseFont then label:SetFont(unpack(label._baseFont)) end
    label:SetWordWrap(false)
    label:SetWidth(0)
    label:SetText(value)
    if label.GetStringWidth and label.GetFont then
        local path, size, flags = label:GetFont()
        local measured = label.GetUnboundedStringWidth and label:GetUnboundedStringWidth() or label:GetStringWidth()
        local scale = math.min(1, (width - 2) / math.max(1, measured),
            height / math.max(1, label:GetStringHeight()))
        if path and size and size > 10 and scale < 1 then
            label._baseFont = label._baseFont or { path, size, flags }
            label:SetFont(path, math.max(10, math.floor(size * scale)), flags)
        end
    end
    label:SetWidth(width)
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

-- ============================================================================
-- Zero-Idle-CPU 360-Degree Rotatable 3D Model (DressUpModel / PlayerModel)
-- OnUpdate is attached ONLY during active mouse drag and cleared on MouseUp/Hide!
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

    local function StopDrag(self)
        self._dragging = false
        self:SetScript("OnUpdate", nil)
    end

    m:SetScript("OnMouseDown", function(self, btn)
        if btn == "LeftButton" and type(GetCursorPosition) == "function" and type(self.SetFacing) == "function" then
            self._dragging = true
            self._lastX = select(1, GetCursorPosition()) or 0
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
        elseif btn == "RightButton" then
            self:ResetCamera(self._defaultFacing or 0.22, self._defaultZoom or 1.0)
        end
    end)
    m:SetScript("OnMouseUp", StopDrag)
    m:SetScript("OnHide", StopDrag)
    m:SetScript("OnMouseWheel", function(self, delta)
        if type(self.SetCamDistanceScale) == "function" then
            self._zoom = math.max(0.55, math.min(1.85, (self._zoom or 1.0) - (delta or 0) * 0.12))
            pcall(self.SetCamDistanceScale, self, self._zoom)
        end
    end)

    function m:ResetCamera(facing, zoom)
        self._defaultFacing = facing or 0.22
        self._defaultZoom = zoom or 1.0
        self._facing = self._defaultFacing
        self._zoom = self._defaultZoom
        if type(self.SetFacing) == "function" then pcall(self.SetFacing, self, self._facing) end
        if type(self.SetCamDistanceScale) == "function" then pcall(self.SetCamDistanceScale, self, self._zoom) end
    end

    return m
end

-- ============================================================================
-- Classic C-Key Paperdoll Equipment Slot (Quality Border, ilvl Tag, Diff Badge)
-- ============================================================================
function VV.CreatePaperdollSlot(parent, size)
    local C = AT.Charts
    size = size or 42
    local btn = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    btn:SetSize(size, size)
    C.ApplyBox(btn, { 0.06, 0.05, 0.04, 0.96 }, C.COLORS.borderSubtle, 1)

    local tex = btn:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", 2, -2)
    tex:SetPoint("BOTTOMRIGHT", -2, 2)
    if tex.SetTexCoord then
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    btn.tex = tex

    -- Subtle slot label shown when empty
    local emptyLbl = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    emptyLbl:SetPoint("CENTER", 0, 0)
    emptyLbl:SetTextColor(0.56, 0.50, 0.42)
    btn.emptyLbl = emptyLbl

    -- Bottom-right ilvl tag
    local ilvlBg = btn:CreateTexture(nil, "OVERLAY")
    ilvlBg:SetPoint("BOTTOMRIGHT", -1, 1)
    ilvlBg:SetSize(size - 2, 13)
    ilvlBg:SetColorTexture(0.04, 0.035, 0.03, 0.80)
    ilvlBg:Hide()
    btn.ilvlBg = ilvlBg

    local ilvlTxt = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ilvlTxt:SetPoint("BOTTOMRIGHT", -2, 2)
    ilvlTxt:SetTextColor(0.98, 0.86, 0.48)
    ilvlTxt:Hide()
    btn.ilvlTxt = ilvlTxt

    -- Top-left green "新" diff badge (for Season Gear Time Mirror)
    local diffBadge = btn:CreateTexture(nil, "OVERLAY")
    diffBadge:SetPoint("TOPLEFT", 1, -1)
    diffBadge:SetSize(16, 14)
    diffBadge:SetColorTexture(0.14, 0.56, 0.30, 0.96)
    diffBadge:Hide()
    btn.diffBadge = diffBadge

    local diffTxt = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    diffTxt:SetPoint("CENTER", diffBadge, "CENTER", 0, 0)
    diffTxt:SetText("新")
    diffTxt:SetTextColor(0.92, 1.0, 0.94)
    diffTxt:Hide()
    btn.diffTxt = diffTxt

    -- Selected golden glow ring
    local selGlow = btn:CreateTexture(nil, "OVERLAY")
    selGlow:SetAllPoints(btn)
    selGlow:SetColorTexture(0.98, 0.82, 0.36, 0.22)
    selGlow:Hide()
    btn.selGlow = selGlow

    function btn:SetSlotData(data)
        self._data = data
        if data and (data.equipped or (data.itemID and data.itemID > 0) or (data.link and data.link ~= "")) then
            self.tex:SetTexture(data.icon or 134400)
            self.tex:SetAlpha(1.0)
            if self.tex.SetDesaturated then pcall(self.tex.SetDesaturated, self.tex, false) end
            self.emptyLbl:Hide()
            local qc = C.QUALITY_COLORS[data.quality or 3] or C.COLORS.borderGold
            self._restBorder = qc
            self:SetBackdropBorderColor(qc[1], qc[2], qc[3], qc[4] or 0.94)
            if data.ilvl and data.ilvl > 0 then
                self.ilvlBg:Show()
                self.ilvlTxt:SetText(tostring(data.ilvl))
                self.ilvlTxt:Show()
            else
                self.ilvlBg:Hide()
                self.ilvlTxt:Hide()
            end
        else
            self.tex:SetTexture((data and data.emptyIcon) or (data and data.icon) or 134400)
            self.tex:SetAlpha(0.32)
            if self.tex.SetDesaturated then pcall(self.tex.SetDesaturated, self.tex, true) end
            self.emptyLbl:SetText((data and data.label) or "")
            self.emptyLbl:Show()
            self._restBorder = C.COLORS.borderSubtle
            self:SetBackdropBorderColor(0.34, 0.28, 0.20, 0.78)
            self.ilvlBg:Hide()
            self.ilvlTxt:Hide()
        end
        local isDiff = data and data.isNew == true
        self.diffBadge:SetShown(isDiff)
        self.diffTxt:SetShown(isDiff)
    end

    function btn:SetSelected(sel)
        self._selected = sel == true
        self.selGlow:SetShown(self._selected)
        if self._selected then
            self:SetBackdropBorderColor(1.0, 0.84, 0.36, 1.0)
        elseif self._restBorder then
            local b = self._restBorder
            self:SetBackdropBorderColor(b[1], b[2], b[3], b[4] or 0.90)
        end
    end

    btn:SetScript("OnEnter", function(s)
        s:SetBackdropBorderColor(1.0, 0.86, 0.42, 1.0)
        local d = s._data
        if not d then return end
        if (d.link and d.link ~= "") or (d.itemID and d.itemID > 0) then
            local extras = {}
            if d.extraHint then table.insert(extras, { d.extraHint, 0.48, 0.90, 0.86 }) end
            AT.UI.ShowItemTooltip(s, d.link, d.itemID, extras, "ANCHOR_RIGHT")
        else
            AT.UI.ShowSimpleTooltip(s, d.label or "装备栏位", {
                { d.emptyHint or "当前未装备物品", 0.72, 0.68, 0.60 },
            }, "ANCHOR_RIGHT")
        end
    end)

    btn:SetScript("OnLeave", function(s)
        if GameTooltip then GameTooltip:Hide() end
        if s._selected then
            s:SetBackdropBorderColor(1.0, 0.84, 0.36, 1.0)
        elseif s._restBorder then
            local b = s._restBorder
            s:SetBackdropBorderColor(b[1], b[2], b[3], b[4] or 0.90)
        end
    end)

    return btn
end

-- Auto-layout horizontal pill button rows cleanly with zero overlap
function VV.LayoutPillRow(buttons, startX, startY, gap)
    local x = startX or 0
    local y = startY or 0
    gap = gap or 6
    for _, btn in ipairs(buttons or {}) do
        if btn and btn.ClearAllPoints then
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", x, y)
            x = x + (btn:GetWidth() or 70) + gap
        end
    end
    return x
end

function VV.SetPillActive(btn, active)
    if not btn or not btn.SetBackdropColor then return end
    if active then
        btn:SetBackdropColor(0.24, 0.17, 0.08, 0.98)
        btn:SetBackdropBorderColor(0.95, 0.78, 0.36, 1.0)
        if btn.label then btn.label:SetTextColor(1.0, 0.93, 0.72) end
    else
        btn:SetBackdropColor(0.11, 0.095, 0.08, 0.92)
        btn:SetBackdropBorderColor(0.40, 0.33, 0.22, 0.80)
        if btn.label then btn.label:SetTextColor(0.76, 0.70, 0.58) end
    end
end
