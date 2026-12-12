-- ForeverTale: Shared v2.0 UI Primitives, Museum-Grade 3D Studio Stage & Paperdoll Slots
-- Upgrades all 7 3D Model Viewports automatically with:
--   * SetClipsChildren(true) boundary clipping (fixes swords/wings poking outside panels!)
--   * Safe 3-point warm key + cool rim studio lighting (SetLight)
--   * Elliptical dark foot contact shadow + subtle golden runic floor pedestal ring + class aura backlight
--   * Zero-BackdropTemplate recessed Paperdoll Slots with Blizzard rarity inner glow!

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local VV = AC.VisualViews or {}
AC.VisualViews = VV
VV.CONTENT_W = 854
VV.CONTENT_H = 600

local MEDIA = AC.MEDIA_PATH or "Interface\\AddOns\\ForeverTale\\Media\\"
local HALO_TEX = MEDIA .. "GlowHalo.tga"
local RING_TRACK_TEX = MEDIA .. "RingTrack.tga"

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
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(t, "Section", "textGold") end
    t:SetPoint("TOPLEFT", 12, -10)
    t:SetText(title)
    if titleColor then
        t:SetTextColor(titleColor[1], titleColor[2], titleColor[3])
    end

    local r = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(r, "Micro", "textMuted") end
    r:SetPoint("TOPRIGHT", -12, -11)
    r:SetText(rightHint or "")
    return t, r
end

-- ============================================================================
-- Studio Lighting & Pedestal Staging (Automatically Applied to All 7 3D Stages!)
-- ============================================================================

function VV.ApplyStudioLighting(model)
    if not model or type(model.SetLight) ~= "function" then return end
    -- WoW 10.x-12.x / Forever 1.60.1 takes SetLight(enabled, lightTable); legacy Classic takes positional args
    local ok = pcall(model.SetLight, model, true, {
        omnidirectional = false,
        point = CreateVector3D and CreateVector3D(-0.85, -0.65, -0.75) or nil,
        ambientIntensity = 0.62,
        ambientColor = CreateColor and CreateColor(0.76, 0.80, 0.90) or nil,
        diffuseIntensity = 0.92,
        diffuseColor = CreateColor and CreateColor(1.00, 0.91, 0.74) or nil,
    })
    if not ok then
        pcall(model.SetLight, model, true, false, -0.85, -0.65, -0.75, 0.62, 0.76, 0.80, 0.90, 0.92, 1.00, 0.91, 0.74)
    end
end

function VV.DecorateModelStage(parent, model, opts)
    if not (parent and model) then return end
    opts = opts or {}
    parent._keepDarkStage = true
    if type(parent.SetClipsChildren) == "function" then
        pcall(parent.SetClipsChildren, parent, true)
    end
    if type(model.SetClipsChildren) == "function" then
        pcall(model.SetClipsChildren, model, true)
    end
    if parent._ftStageDecorated then return end
    parent._ftStageDecorated = true

    local pw = (type(model.GetWidth) == "function" and model:GetWidth()) or 260
    local ph = (type(model.GetHeight) == "function" and model:GetHeight()) or 320

    -- 1. Soft elliptical dark contact shadow under boots/hooves (eliminates "floating in void"!)
    local shadow = parent:CreateTexture(nil, "BACKGROUND", nil, 0)
    shadow:SetTexture(HALO_TEX)
    shadow:SetSize(math.floor(pw * 0.72), math.max(26, math.floor(ph * 0.11)))
    shadow:SetPoint("BOTTOM", model, "BOTTOM", 0, opts.floorOffset or 12)
    shadow:SetVertexColor(0, 0, 0, 0.82)
    parent._ftFloorShadow = shadow

    -- 2. Subtle Golden Runic Pedestal Floor Ring (squashed RingTrack.tga -> 0 KB!)
    local rune = parent:CreateTexture(nil, "BACKGROUND", nil, 1)
    rune:SetTexture(RING_TRACK_TEX)
    rune:SetSize(math.floor(pw * 0.78), math.max(30, math.floor(ph * 0.13)))
    rune:SetPoint("BOTTOM", model, "BOTTOM", 0, (opts.floorOffset or 12) - 2)
    if type(rune.SetBlendMode) == "function" then pcall(rune.SetBlendMode, rune, "ADD") end
    rune:SetVertexColor(0.96, 0.78, 0.36, 0.36)
    parent._ftFloorRune = rune

    -- 3. Class/Rarity Backlight Halo (ADD blend behind shoulders/silhouette)
    local aura = parent:CreateTexture(nil, "BACKGROUND", nil, -1)
    aura:SetTexture(HALO_TEX)
    local asz = math.floor(math.min(pw, ph) * 0.95)
    aura:SetSize(asz, asz)
    aura:SetPoint("CENTER", model, "CENTER", 0, 14)
    if type(aura.SetBlendMode) == "function" then pcall(aura.SetBlendMode, aura, "ADD") end
    aura:SetVertexColor(0.92, 0.72, 0.34, 0.22)
    parent._ftStageAura = aura

    -- 4. Bottom Dark Gradient Scrim behind nameplates so text never clashes with bright boots/weapons
    if opts.withBottomScrim then
        local scrim = parent:CreateTexture(nil, "ARTWORK", nil, 4)
        scrim:SetPoint("BOTTOMLEFT", model, "BOTTOMLEFT", -6, -6)
        scrim:SetPoint("BOTTOMRIGHT", model, "BOTTOMRIGHT", 6, -6)
        scrim:SetHeight(opts.scrimHeight or 44)
        if AC.Surface and AC.Surface.SetVerticalGradient then
            AC.Surface.SetVerticalGradient(scrim, 0.04, 0.034, 0.028, 0.0, 0.04, 0.034, 0.028, 0.88)
        end
        parent._ftStageScrim = scrim
    end

    function model:SetStageAuraColor(r, g, b, a)
        if parent._ftStageAura then
            parent._ftStageAura:SetVertexColor(r or 0.92, g or 0.72, b or 0.34, a or 0.24)
        end
        if parent._ftFloorRune then
            parent._ftFloorRune:SetVertexColor(r or 0.96, g or 0.78, b or 0.36, 0.34)
        end
    end
end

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

    VV.ApplyStudioLighting(m)
    VV.DecorateModelStage(parent, m)

    local function stopDrag(self)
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
        VV.ApplyStudioLighting(self)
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

-- Zero-BackdropTemplate Recessed Paperdoll Slot with Crisp 2px Quality Frame (Zero Center Smudge!)
function VV.CreatePaperdollSlot(parent, size)
    local C = GetC()
    size = size or 42
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(size, size)
    C.ApplyBox(btn, { 0.055, 0.048, 0.040, 0.96 }, { 0.34, 0.28, 0.20, 0.78 }, 2, { role = "well", keepDark = true })

    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetPoint("TOPLEFT", 2, -2)
    btn.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    btn.emptyLbl = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(btn.emptyLbl, "Micro") end
    btn.emptyLbl._ftKeepColor = true
    btn.emptyLbl:SetPoint("CENTER", 0, 0)
    btn.emptyLbl:SetWidth(size - 4)
    btn.emptyLbl:SetWordWrap(false)
    btn.emptyLbl:SetTextColor(0.50, 0.44, 0.36)

    btn.newTag = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.newTag._ftKeepColor = true
    btn.newTag:SetPoint("TOPRIGHT", -2, -2)
    btn.newTag:SetTextColor(0.32, 0.96, 0.60)
    btn.newTag:Hide()

    if AC.Motion and AC.Motion.AttachHoverGlow then
        AC.Motion.AttachHoverGlow(btn, 1.0, 0.90, 0.52, 0.16)
    end

    btn:SetScript("OnEnter", function(self)
        if AC.Motion and AC.Motion.SetHoverState then AC.Motion.SetHoverState(self, true) end
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self._item then
                local ok = false
                if type(self._item.link) == "string" and self._item.link ~= "" then
                    ok = pcall(GameTooltip.SetHyperlink, GameTooltip, self._item.link)
                elseif type(self._item.itemId) == "number" and self._item.itemId > 0 and type(GameTooltip.SetItemByID) == "function" then
                    ok = pcall(GameTooltip.SetItemByID, GameTooltip, self._item.itemId)
                end
                if not ok then
                    GameTooltip:SetText(self._item.name or self._slotLabel or L["未知装备"], 0.96, 0.82, 0.46)
                end
            else
                GameTooltip:SetText(self._slotLabel or L["空槽位"], 0.72, 0.66, 0.56)
                if self._unknown then
                    GameTooltip:AddLine(L["缺少此部位的记录，无法判断当时是否佩戴。"], 0.98, 0.82, 0.52, true)
                elseif self._snapshot then
                    GameTooltip:AddLine(L["该等级快照此部位未佩戴装备"], 0.78, 0.74, 0.66, true)
                else
                    GameTooltip:AddLine(L["空槽位"], 0.78, 0.74, 0.66)
                end
            end
            if self._estimated and not self._unknown then
                GameTooltip:AddLine(L["推算的是该等级最后有记录的装备。"], 0.98, 0.82, 0.52, true)
            end
            if self._extraHint and self._extraHint ~= "" then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(self._extraHint, 0.48, 0.92, 0.86, true)
            end
            GameTooltip:Show()
        end
    end)
    btn:SetScript("OnLeave", function(self)
        if AC.Motion and AC.Motion.SetHoverState then AC.Motion.SetHoverState(self, false) end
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

    -- Only the mirror supplies snapshot evidence. Studio and roster slots remain ordinary slots.
    function btn:SetSlotItem(slotId, slotLabel, item, isNew, extraHint, highlightDiff, evidence)
        self._slotId = slotId
        self._slotLabel = slotLabel
        self._item = item
        self._extraHint = extraHint
        self._snapshot = evidence ~= nil
        self._unknown = not item and evidence and evidence.unknown or false
        self._estimated = evidence and evidence.estimated or false
        if item then
            self.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            self.icon:Show()
            self.emptyLbl:SetText("")
            local qr, qg, qb = 0.75, 0.72, 0.65
            if item.quality and AC.Armory and AC.Armory.GetQualityColor then
                qr, qg, qb = AC.Armory.GetQualityColor(item.quality)
            end
            self:SetBackdropBorderColor(qr, qg, qb, 0.98)
            self:SetBackdropColor(qr * 0.16, qg * 0.16, qb * 0.16, 0.94)
        else
            self.icon:Hide()
            self.emptyLbl:SetText(slotLabel or "")
            if self._unknown then
                self.emptyLbl:SetTextColor(0.84, 0.74, 0.56)
                self:SetBackdropBorderColor(0.53, 0.42, 0.27, 0.78)
                self:SetBackdropColor(0.12, 0.097, 0.062, 0.92)
            else
                self.emptyLbl:SetTextColor(0.62, 0.56, 0.46)
                self:SetBackdropBorderColor(0.28, 0.24, 0.19, 0.65)
                self:SetBackdropColor(0.055, 0.048, 0.040, 0.86)
            end
        end
        if highlightDiff and not self._unknown then
            self:SetBackdropBorderColor(0.32, 0.95, 0.86, 1.0)
            self:SetBackdropColor(0.08, 0.18, 0.18, 0.96)
        end
        local tag = self._unknown and "?" or (evidence and evidence.tag) or (isNew and L["新"])
        self.newTag:SetShown(not not tag)
        if tag then
            self.newTag:SetText(tag)
            if self._unknown then self.newTag:SetTextColor(0.98, 0.82, 0.52)
            elseif not item then self.newTag:SetTextColor(1.00, 0.60, 0.48)
            else self.newTag:SetTextColor(0.32, 0.96, 0.60) end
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
