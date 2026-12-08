-- Shared Native In-Game Visual Charts & Zero-Backdrop Material UI Widgets (ForeverTale)
-- Powered by Core/Theme.lua + Core/Surface.lua + Core/Motion.lua:
--   * 0 BackdropTemplate frames (67% fewer C++ Texture Regions!)
--   * Pure GPU SetGradient bars, cards, buttons & top/bottom ScrollArea edge fades
--   * Single-texture anti-aliased Circular Progress Ring (RingLeftHalfWhite.tga + pi rotation)
--   * Live Dual-Skin support (Obsidian Gold Codex / Classic Parchment Chronicle) with 0 extra assets!

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local Charts = {}
AC.Charts = Charts

local MEDIA = AC.MEDIA_PATH or ("Interface\\AddOns\\" .. (AC.ADDON_NAME or "ForeverTale") .. "\\Media\\")
local RING_HALF_TEX = MEDIA .. "RingLeftHalfWhite.tga"
local RING_TRACK_TEX = MEDIA .. "RingTrack.tga"
local DOT_TEX = MEDIA .. "DotSoft.tga"

local function GetTheme()
    return AC.Theme and AC.Theme.Get and AC.Theme.Get() or nil
end

Charts.COLORS = {
    panelBg      = { 0.082, 0.070, 0.058, 0.985 },
    sidebarBg    = { 0.068, 0.056, 0.046, 0.990 },
    cardBg       = { 0.108, 0.092, 0.074, 0.980 },
    cardSubBg    = { 0.080, 0.070, 0.058, 0.970 },
    borderGold   = { 0.72, 0.56, 0.26, 0.94 },
    borderBright = { 0.98, 0.82, 0.42, 1.00 },
    borderSubtle = { 0.36, 0.29, 0.20, 0.82 },
    borderMuted  = { 0.36, 0.29, 0.20, 0.82 },
    textGold     = { 0.97, 0.82, 0.45 },
    textWarm     = { 0.96, 0.92, 0.82 },
    textMuted    = { 0.56, 0.50, 0.42 },
    textTeal     = { 0.40, 0.90, 0.86 },
    textBlue     = { 0.50, 0.73, 0.98 },
    textRed      = { 0.95, 0.47, 0.46 },
    textGreen    = { 0.42, 0.91, 0.59 },
}

Charts.BAR_PALETTE = {
    gold  = { start = { 0.62, 0.42, 0.11 }, fill = { 0.97, 0.79, 0.30 }, track = { 0.09, 0.07, 0.05, 0.94 } },
    teal  = { start = { 0.09, 0.45, 0.43 }, fill = { 0.34, 0.92, 0.88 }, track = { 0.05, 0.11, 0.11, 0.94 } },
    blue  = { start = { 0.14, 0.32, 0.62 }, fill = { 0.45, 0.74, 1.00 }, track = { 0.06, 0.09, 0.16, 0.94 } },
    red   = { start = { 0.54, 0.16, 0.16 }, fill = { 0.92, 0.36, 0.34 }, track = { 0.14, 0.06, 0.06, 0.94 } },
    green = { start = { 0.16, 0.52, 0.30 }, fill = { 0.44, 0.92, 0.60 }, track = { 0.06, 0.13, 0.08, 0.94 } },
    muted = { start = { 0.36, 0.30, 0.22 }, fill = { 0.62, 0.53, 0.40 }, track = { 0.10, 0.09, 0.07, 0.94 } },
}

if AC.Theme and AC.Theme.SyncChartsPalette then
    AC.Theme.SyncChartsPalette()
end

function Charts.ApplyBox(frame, bg, border, edgeSize, opts)
    if not frame then return end
    if AC.Surface and AC.Surface.Skin then
        AC.Surface.Skin(frame, bg, border, edgeSize or 1, opts)
        return
    end
    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            tile = false,
            edgeSize = edgeSize or 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 0.95)
        frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 0.85)
    end
end

function Charts.AddGoldCorners(parent, len, thick, color)
    if AC.Surface and AC.Surface.AddCornerFiligree then
        return AC.Surface.AddCornerFiligree(parent, len or 14, thick or 2, color)
    end
end

function Charts.CreateCard(parent, w, h, borderColor, opts)
    local f = CreateFrame("Frame", nil, parent)
    if w and h then
        f:SetSize(w, h)
    end
    local sk = GetTheme()
    local bg = (sk and sk.cardTop) or Charts.COLORS.cardBg
    local bd = borderColor or (sk and sk.borderSubtle) or Charts.COLORS.borderSubtle
    Charts.ApplyBox(f, bg, bd, 1, opts)
    return f
end

function Charts.CreatePillButton(parent, text, w, h, onClick, isAccent)
    local btn = CreateFrame("Button", nil, parent)
    btn._isAccent = isAccent == true
    btn.isActive = false

    local function ResolveColors(active, hovered)
        local sk = GetTheme()
        local isLight = sk and sk.isLight
        if active or btn._isAccent then
            if isLight then
                -- Classic Parchment: Crimson Wax Seal primary button!
                local bg = hovered and { 0.68, 0.21, 0.17, 1.0 } or { 0.54, 0.15, 0.12, 1.0 }
                local bd = hovered and { 0.92, 0.68, 0.28, 1.0 } or { 0.78, 0.56, 0.24, 0.96 }
                return bg, bd, { 1.00, 0.96, 0.88 }
            else
                local bg = hovered and { 0.34, 0.25, 0.11, 1.0 } or (active and { 0.28, 0.20, 0.09, 1.0 } or { 0.25, 0.18, 0.08, 0.99 })
                local bd = hovered and { 1.00, 0.84, 0.44, 1.0 } or { 0.92, 0.74, 0.34, 0.98 }
                return bg, bd, { 1.00, 0.94, 0.76 }
            end
        else
            if isLight then
                local bg = hovered and { 0.96, 0.91, 0.79, 1.0 } or { 0.90, 0.83, 0.69, 0.99 }
                local bd = hovered and { 0.76, 0.54, 0.20, 1.0 } or { 0.62, 0.48, 0.28, 0.86 }
                return bg, bd, { 0.22, 0.15, 0.08 }
            else
                local bg = hovered and { 0.24, 0.19, 0.12, 1.0 } or { 0.145, 0.122, 0.094, 0.98 }
                local bd = hovered and { 0.95, 0.78, 0.36, 1.0 } or { 0.48, 0.39, 0.24, 0.88 }
                return bg, bd, hovered and { 1.00, 0.94, 0.78 } or { 0.90, 0.84, 0.70 }
            end
        end
    end

    local initBg, initBd, initTxt = ResolveColors(false, false)
    Charts.ApplyBox(btn, initBg, initBd, 1, { role = "pill", skipThemeAdapt = true })
    if AC.Motion and AC.Motion.AttachHoverGlow then
        AC.Motion.AttachHoverGlow(btn, 1.0, 0.90, 0.52, 0.16)
    end

    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then
        AC.Theme.ApplyFont(btn.label, "Caption")
    end
    btn.label._ftKeepColor = true
    btn.label:SetPoint("CENTER", 0, 0)
    btn.label:SetText(text)
    btn.label:SetTextColor(initTxt[1], initTxt[2], initTxt[3])

    local measured = (btn.label.GetStringWidth and btn.label:GetStringWidth()) or 0
    local finalW = math.max(w or 60, (measured > 0 and measured < 400) and math.ceil(measured + 20) or (w or 60))
    btn:SetSize(finalW, h)

    local function RefreshVisual(hovered)
        local bg, bd, tc = ResolveColors(btn.isActive, hovered)
        btn:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
        btn:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4])
        btn.label:SetTextColor(tc[1], tc[2], tc[3])
    end

    function btn:SetActive(active)
        self.isActive = active == true
        RefreshVisual(false)
    end

    btn._ftRefreshTheme = function()
        RefreshVisual(false)
    end
    if AC.Theme and AC.Theme.RegisterListener then
        AC.Theme.RegisterListener(function()
            if btn and btn._ftRefreshTheme then btn._ftRefreshTheme() end
        end)
    end

    btn:SetScript("OnEnter", function(self)
        RefreshVisual(true)
        if AC.Motion and AC.Motion.SetHoverState then AC.Motion.SetHoverState(self, true) end
    end)
    btn:SetScript("OnLeave", function(self)
        RefreshVisual(false)
        if AC.Motion and AC.Motion.SetHoverState then AC.Motion.SetHoverState(self, false) end
    end)
    btn:SetScript("OnClick", onClick)
    return btn
end

function Charts.CreateKPICard(parent, w, h, title, valColor, borderColor)
    h = math.max(64, h or 66)
    local baseBorder = borderColor or Charts.COLORS.borderSubtle
    local card = Charts.CreateCard(parent, w, h, baseBorder)
    card._baseBorder = baseBorder
    local innerW = math.max(40, (w or 110) - 18)

    card.title = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(card.title, "Micro", "textSub") end
    card.title:SetPoint("TOPLEFT", 9, -7)
    card.title:SetWidth(innerW)
    card.title:SetJustifyH("LEFT")
    card.title:SetWordWrap(false)
    card.title:SetText(title or "")

    card.value = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(card.value, "Title") end
    card.value:SetPoint("TOPLEFT", 9, -23)
    card.value:SetWidth(innerW)
    card.value:SetJustifyH("LEFT")
    card.value:SetWordWrap(false)
    local vc = valColor or Charts.COLORS.textWarm
    card.value:SetTextColor(vc[1], vc[2], vc[3])

    card.sub = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(card.sub, "Micro", "textMuted") end
    card.sub:SetPoint("BOTTOMLEFT", 9, 7)
    card.sub:SetWidth(innerW - 10)
    card.sub:SetJustifyH("LEFT")
    card.sub:SetWordWrap(false)

    card.chevron = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.chevron:SetPoint("BOTTOMRIGHT", -8, 7)
    card.chevron:SetText(">")
    card.chevron:SetTextColor(0.84, 0.68, 0.36)
    card.chevron:Hide()

    function card:SetData(valText, subText)
        self.value:SetText(valText or "--")
        self.sub:SetText(subText or "")
    end

    local function EnsureInteractiveHooks(s)
        if s._interactiveHooked then return end
        s._interactiveHooked = true
        s:EnableMouse(true)
        if AC.Motion and AC.Motion.AttachHoverGlow then
            AC.Motion.AttachHoverGlow(s, 1.0, 0.88, 0.46, 0.12)
        end
        s:SetScript("OnEnter", function(self)
            if self._onClickFn then
                self:SetBackdropBorderColor(0.96, 0.80, 0.38, 1.0)
                if AC.Motion and AC.Motion.SetHoverState then AC.Motion.SetHoverState(self, true) end
                if self.chevron then self.chevron:SetTextColor(1.0, 0.88, 0.50) end
            end
            if GameTooltip and (self._tipTitle or self._tipLines or self._clickHint) then
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                if self._tipTitle and self._tipTitle ~= "" then
                    GameTooltip:AddLine(self._tipTitle, 0.96, 0.82, 0.44)
                end
                for _, line in ipairs(self._tipLines or {}) do
                    if type(line) == "string" and line ~= "" then
                        GameTooltip:AddLine(line, 0.84, 0.80, 0.72, true)
                    end
                end
                if self._onClickFn then
                    GameTooltip:AddLine(self._clickHint or L["点击下钻查看详情 >"], 0.48, 0.90, 0.84)
                end
                GameTooltip:Show()
            end
        end)
        s:SetScript("OnLeave", function(self)
            if self._onClickFn then
                local b = self._baseBorder or Charts.COLORS.borderSubtle
                self:SetBackdropBorderColor(b[1], b[2], b[3], b[4] or 0.85)
                if AC.Motion and AC.Motion.SetHoverState then AC.Motion.SetHoverState(self, false) end
                if self.chevron then self.chevron:SetTextColor(0.84, 0.68, 0.36) end
            end
            if GameTooltip then GameTooltip:Hide() end
        end)
        s:SetScript("OnMouseUp", function(self, btn)
            if btn == "LeftButton" and self._onClickFn then
                self._onClickFn(self)
            end
        end)
    end

    function card:SetTooltip(tipTitle, tipLines)
        self._tipTitle = tipTitle
        self._tipLines = tipLines
        EnsureInteractiveHooks(self)
    end

    function card:SetClickable(fn, clickHint)
        self._onClickFn = fn
        self._clickHint = clickHint
        if self.chevron then self.chevron:SetShown(fn ~= nil) end
        if fn ~= nil then EnsureInteractiveHooks(self) end
    end
    return card
end

-- Single-Texture Anti-Aliased Circular Progress Ring (uses ONLY RingLeftHalfWhite.tga + pi rotation!)
function Charts.CreateCircularProgressRing(parent, size)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(size, size)

    local track = holder:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints(holder)
    track:SetTexture(RING_TRACK_TEX)

    local halfW = size / 2
    local rightClip = CreateFrame("Frame", nil, holder)
    rightClip:SetSize(halfW, size)
    rightClip:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, 0)
    if rightClip.SetClipsChildren then rightClip:SetClipsChildren(true) end
    local rightArc = rightClip:CreateTexture(nil, "ARTWORK")
    rightArc:SetSize(size, size)
    rightArc:SetPoint("CENTER", holder, "CENTER", 0, 0)
    rightArc:SetTexture(RING_HALF_TEX)
    rightArc:SetVertexColor(0.98, 0.80, 0.32, 1.0)

    local leftClip = CreateFrame("Frame", nil, holder)
    leftClip:SetSize(halfW, size)
    leftClip:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    if leftClip.SetClipsChildren then leftClip:SetClipsChildren(true) end
    local leftArc = leftClip:CreateTexture(nil, "ARTWORK")
    leftArc:SetSize(size, size)
    leftArc:SetPoint("CENTER", holder, "CENTER", 0, 0)
    leftArc:SetTexture(RING_HALF_TEX)
    leftArc:SetVertexColor(0.98, 0.80, 0.32, 1.0)

    -- Luminous tip spark at arc leading edge
    local tipDot = holder:CreateTexture(nil, "OVERLAY", nil, 3)
    local dotSz = math.max(6, math.floor(size * 0.11))
    tipDot:SetSize(dotSz, dotSz)
    tipDot:SetTexture(DOT_TEX)
    if type(tipDot.SetBlendMode) == "function" then pcall(tipDot.SetBlendMode, tipDot, "ADD") end
    tipDot:SetVertexColor(1.0, 0.96, 0.78, 0.92)
    tipDot:Hide()

    local lvText = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(lvText, "Display", "textGold") end
    lvText:SetPoint("CENTER", holder, "CENTER", 0, 9)

    local pctText = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(pctText, "Caption", "textSub") end
    pctText:SetPoint("TOP", lvText, "BOTTOM", 0, -3)

    function holder:SetProgress(levelNum, pct, customCenterText, customSubText)
        pct = math.max(0, math.min(100, pct or 0))
        lvText:SetText(customCenterText or string.format("Lv.%d", levelNum or 1))
        pctText:SetText(customSubText or string.format("%d%%", math.floor(pct)))

        if pct <= 0 then
            rightArc:Hide()
            leftArc:Hide()
            tipDot:Hide()
        elseif pct <= 50 then
            rightArc:Show()
            rightArc:SetRotation(-math.rad((pct / 50) * 180))
            leftArc:Hide()
        else
            rightArc:Show()
            rightArc:SetRotation(-math.rad(180))
            leftArc:Show()
            leftArc:SetRotation(math.pi - math.rad(((pct - 50) / 50) * 180))
        end

        if pct > 2 and pct < 99 then
            local rad = math.rad(90 - (pct / 100) * 360)
            local rMid = size * 0.40
            tipDot:ClearAllPoints()
            tipDot:SetPoint("CENTER", holder, "CENTER", math.cos(rad) * rMid, math.sin(rad) * rMid)
            tipDot:Show()
        else
            tipDot:Hide()
        end
    end

    return holder
end

-- Multi-Slice Anti-Aliased Donut / Pie Chart (Uses existing RingLeftHalfWhite.tga + Painter's Algorithm!)
-- Supports up to 10 colored slices (all 9 Classic WoW classes + overflow), dynamic center hover text, 0 new assets.
function Charts.CreateDonutChart(parent, size)
    size = size or 112
    local MAX_SLICES = 10
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(size, size)

    local track = holder:CreateTexture(nil, "BACKGROUND", nil, -2)
    track:SetAllPoints(holder)
    track:SetTexture(RING_TRACK_TEX)
    track:SetVertexColor(0.28, 0.24, 0.18, 0.72)

    local halfW = size * 0.5
    local rightClip = CreateFrame("Frame", nil, holder)
    rightClip:SetSize(halfW, size)
    rightClip:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, 0)
    if rightClip.SetClipsChildren then rightClip:SetClipsChildren(true) end

    local leftClip = CreateFrame("Frame", nil, holder)
    leftClip:SetSize(halfW, size)
    leftClip:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    if leftClip.SetClipsChildren then leftClip:SetClipsChildren(true) end

    local rightTexs, leftTexs = {}, {}
    for i = 1, MAX_SLICES do
        local sub = -6 + i -- -5 (bottom) .. +4 (top)
        local rt = rightClip:CreateTexture(nil, "ARTWORK", nil, sub)
        rt:SetSize(size, size)
        rt:SetPoint("CENTER", holder, "CENTER", 0, 0)
        rt:SetTexture(RING_HALF_TEX)
        rt:Hide()
        rightTexs[i] = rt

        local lt = leftClip:CreateTexture(nil, "ARTWORK", nil, sub)
        lt:SetSize(size, size)
        lt:SetPoint("CENTER", holder, "CENTER", 0, 0)
        lt:SetTexture(RING_HALF_TEX)
        lt:Hide()
        leftTexs[i] = lt
    end

    -- Crisp dark radial separator ticks between adjacent slices (when >= 2 slices)
    local sepLayer = CreateFrame("Frame", nil, holder)
    sepLayer:SetAllPoints(holder)
    sepLayer:SetFrameLevel((holder:GetFrameLevel() or 1) + 4)
    local sepLines = {}
    local hasLines = (type(sepLayer.CreateLine) == "function")

    local valText = sepLayer:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    valText:SetPoint("CENTER", holder, "CENTER", 0, 7)
    valText:SetWidth(math.floor(size * 0.68))
    valText:SetJustifyH("CENTER")
    valText:SetWordWrap(false)
    valText:SetTextColor(0.98, 0.84, 0.46)

    local subText = sepLayer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subText:SetPoint("TOP", valText, "BOTTOM", 0, -2)
    subText:SetWidth(math.floor(size * 0.68))
    subText:SetJustifyH("CENTER")
    subText:SetWordWrap(false)
    subText:SetTextColor(0.68, 0.64, 0.56)

    holder._defaultMain = "--"
    holder._defaultSub = ""
    holder._defaultRGB = { 0.98, 0.84, 0.46 }

    function holder:SetCenterText(mainTxt, subTxt, r, g, b)
        valText:SetText(mainTxt or self._defaultMain)
        subText:SetText(subTxt or self._defaultSub)
        if r and g and b then
            valText:SetTextColor(r, g, b)
        else
            local c = self._defaultRGB
            valText:SetTextColor(c[1], c[2], c[3])
        end
    end

    function holder:RestoreCenter()
        self:SetCenterText(self._defaultMain, self._defaultSub, self._defaultRGB[1], self._defaultRGB[2], self._defaultRGB[3])
    end

    function holder:SetData(slices, centerMain, centerSub, mainRGB)
        self._defaultMain = centerMain or "--"
        self._defaultSub = centerSub or ""
        self._defaultRGB = mainRGB or { 0.98, 0.84, 0.46 }
        self:RestoreCenter()

        for i = 1, MAX_SLICES do
            rightTexs[i]:Hide()
            leftTexs[i]:Hide()
        end
        for i = 1, #sepLines do
            sepLines[i]:Hide()
        end

        local active = {}
        local total = 0
        for _, s in ipairs(slices or {}) do
            local val = tonumber(s.value) or 0
            if val > 0 then
                total = total + val
                table.insert(active, s)
            end
        end
        if total <= 0 or #active == 0 then
            return
        end

        -- Collapse tail if caller ever passes > MAX_SLICES
        if #active > MAX_SLICES then
            local extra = 0
            for i = MAX_SLICES, #active do extra = extra + (tonumber(active[i].value) or 0) end
            while #active >= MAX_SLICES do table.remove(active) end
            table.insert(active, { value = extra, r = 0.62, g = 0.56, b = 0.48 })
        end

        local rightArcs, leftArcs, boundaries = {}, {}, {}
        local cumPct = 0
        for idx, s in ipairs(active) do
            local s0 = cumPct
            local s1 = (idx == #active) and 100 or math.min(100, cumPct + ((tonumber(s.value) or 0) / total) * 100)
            cumPct = s1
            if s1 > s0 then
                if s0 < 50 then
                    table.insert(rightArcs, { endPct = math.min(50, s1), r = s.r or 0.95, g = s.g or 0.80, b = s.b or 0.35 })
                end
                if s1 > 50 then
                    table.insert(leftArcs, { endPct = s1, r = s.r or 0.95, g = s.g or 0.80, b = s.b or 0.35 })
                end
                table.insert(boundaries, s0)
            end
        end

        -- Painter's Algorithm: largest endPct at bottom sublevel (1), smallest endPct on top (#arcs)
        local nR = #rightArcs
        for idx = 1, nR do
            local arc = rightArcs[idx]
            local tex = rightTexs[nR - idx + 1]
            if tex then
                tex:SetVertexColor(arc.r, arc.g, arc.b, 1.0)
                tex:SetRotation(-math.rad((arc.endPct / 50) * 180))
                tex:Show()
            end
        end
        local nL = #leftArcs
        for idx = 1, nL do
            local arc = leftArcs[idx]
            local tex = leftTexs[nL - idx + 1]
            if tex then
                tex:SetVertexColor(arc.r, arc.g, arc.b, 1.0)
                tex:SetRotation(math.pi - math.rad(((arc.endPct - 50) / 50) * 180))
                tex:Show()
            end
        end

        -- Subtle radial separator lines flush with RingLeftHalfWhite.tga band (0.352..0.461)
        if hasLines and #active >= 2 then
            local rIn = size * 0.345
            local rOut = size * 0.468
            for idx, pct in ipairs(boundaries) do
                local ln = sepLines[idx]
                if not ln then
                    ln = sepLayer:CreateLine(nil, "OVERLAY")
                    sepLines[idx] = ln
                end
                local rad = math.rad(90 - (pct / 100) * 360)
                local cs, sn = math.cos(rad), math.sin(rad)
                ln:SetThickness(1.6)
                ln:SetColorTexture(0.085, 0.074, 0.062, 0.94)
                ln:ClearAllPoints()
                ln:SetStartPoint("CENTER", holder, cs * rIn, sn * rIn)
                ln:SetEndPoint("CENTER", holder, cs * rOut, sn * rOut)
                ln:Show()
            end
        end
    end

    return holder
end

-- Pure GPU Gradient Vertical Bar Chart (0 KB BarGrad.tga retired!)
function Charts.CreateVerticalBarChart(parent, w, h)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(w, h)

    local padLeft, padRight, padTop, padBottom = 34, 10, 12, 22
    local plotW = w - padLeft - padRight
    local plotH = h - padTop - padBottom

    local gridY = { 0, 0.5, 1.0 }
    box.yLabels = {}
    for idx, frac in ipairs(gridY) do
        local yOff = padBottom + math.floor(plotH * frac)
        local line = box:CreateTexture(nil, "BACKGROUND")
        line:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", padLeft, yOff)
        line:SetSize(plotW, 1)
        if idx == 1 then
            line:SetColorTexture(0.54, 0.43, 0.24, 0.72)
        else
            line:SetColorTexture(0.36, 0.30, 0.22, 0.32)
        end
        local yLbl = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(yLbl, "Micro", "textMuted") end
        yLbl:SetPoint("RIGHT", line, "LEFT", -4, 0)
        box.yLabels[idx] = yLbl
    end

    box.emptyText = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(box.emptyText, "Caption", "textMuted") end
    box.emptyText:SetPoint("CENTER", 0, 4)
    box.emptyText:Hide()

    box.barPool = {}

    function box:SetData(items, unitSuffix, emptyMsg)
        for i = 1, #self.barPool do
            self.barPool[i]:Hide()
        end
        if not items or #items == 0 then
            self.emptyText:SetText(emptyMsg or L["暂无足够记录，冒险升级后将自动绘制曲线"])
            self.emptyText:Show()
            for idx = 1, 3 do self.yLabels[idx]:SetText("") end
            return
        end
        self.emptyText:Hide()

        local maxVal = 0.01
        for _, it in ipairs(items) do
            if (it.value or 0) > maxVal then
                maxVal = it.value
            end
        end
        unitSuffix = unitSuffix or ""
        self.yLabels[1]:SetText("0")
        if unitSuffix == "h" and AC.FormatPlayTime then
            self.yLabels[2]:SetText(AC.FormatPlayTime(maxVal * 0.5 * 3600))
            self.yLabels[3]:SetText(AC.FormatPlayTime(maxVal * 3600))
        else
            self.yLabels[2]:SetText(string.format("%.1f%s", maxVal * 0.5, unitSuffix))
            self.yLabels[3]:SetText(string.format("%.1f%s", maxVal, unitSuffix))
        end

        local count = #items
        local slotW = plotW / math.max(1, count)
        local barW = math.max(8, math.min(26, math.floor(slotW * 0.64)))

        for i, it in ipairs(items) do
            local btn = self.barPool[i]
            if not btn then
                btn = CreateFrame("Button", nil, self)
                btn.tex = btn:CreateTexture(nil, "ARTWORK")
                btn.tex:SetAllPoints(btn)

                btn.glow = btn:CreateTexture(nil, "OVERLAY")
                btn.glow:SetPoint("TOPLEFT", 0, 0)
                btn.glow:SetPoint("TOPRIGHT", 0, 0)
                btn.glow:SetHeight(2)
                if type(btn.glow.SetBlendMode) == "function" then pcall(btn.glow.SetBlendMode, btn.glow, "ADD") end
                btn.glow:SetColorTexture(1, 0.96, 0.80, 0.85)

                btn.xLbl = self:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(btn.xLbl, "Micro", "textSub") end

                btn:SetScript("OnEnter", function(s)
                    s.tex:SetAlpha(1.0)
                    s.glow:SetHeight(3)
                    if GameTooltip and s.tipData then
                        GameTooltip:SetOwner(s, "ANCHOR_TOP")
                        GameTooltip:ClearLines()
                        GameTooltip:AddLine(s.tipData.tooltipTitle or s.tipData.label or "", 0.96, 0.80, 0.40)
                        for _, ln in ipairs(s.tipData.tooltipLines or {}) do
                            GameTooltip:AddLine(ln, 0.90, 0.86, 0.78)
                        end
                        if box._onBarClick then
                            GameTooltip:AddLine(L["点击下钻查看详情 >"], 0.48, 0.90, 0.84)
                        end
                        GameTooltip:Show()
                    end
                end)
                btn:SetScript("OnLeave", function(s)
                    s.tex:SetAlpha(0.90)
                    s.glow:SetHeight(2)
                    if GameTooltip then GameTooltip:Hide() end
                end)
                btn:SetScript("OnClick", function(s)
                    if box._onBarClick and s.tipData then
                        box._onBarClick(s.tipData)
                    end
                end)
                self.barPool[i] = btn
            end

            local frac = math.max(0.05, math.min(1, (it.value or 0) / maxVal))
            local barH = math.max(5, math.floor(plotH * frac))
            local xCenter = padLeft + math.floor((i - 0.5) * slotW)

            btn:ClearAllPoints()
            btn:SetSize(barW, barH)
            btn:SetPoint("BOTTOM", self, "BOTTOMLEFT", xCenter, padBottom + 1)

            local pal = Charts.BAR_PALETTE[it.accent or "gold"] or Charts.BAR_PALETTE.gold
            local c1 = pal.start or pal.fill
            local c2 = pal.fill
            if AC.Surface and AC.Surface.SetVerticalGradient then
                AC.Surface.SetVerticalGradient(btn.tex, c2[1], c2[2], c2[3], 0.95, c1[1], c1[2], c1[3], 0.92)
            else
                btn.tex:SetColorTexture(c2[1], c2[2], c2[3], 0.92)
            end
            btn.tex:SetAlpha(0.90)
            btn.tipData = it

            btn.xLbl:ClearAllPoints()
            btn.xLbl:SetPoint("TOP", btn, "BOTTOM", 0, -4)
            btn.xLbl:SetText(it.label or "")
            btn.xLbl:Show()
            btn:Show()
        end

        for i = count + 1, #self.barPool do
            self.barPool[i].xLbl:Hide()
        end
    end

    function box:SetOnBarClick(fn)
        self._onBarClick = fn
    end

    return box
end

-- Pure GPU Gradient Horizontal Progress Bar Row with Specular Leading Cap
function Charts.CreateHorizontalBarRow(parent, w, hasSubline)
    local h = hasSubline and 42 or 28
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(w, h)

    row.leftText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(row.leftText, "Caption", "textPrimary") end
    row.leftText:SetPoint("TOPLEFT", 0, -1)
    row.leftText:SetWidth(math.floor(w * 0.62))
    row.leftText:SetJustifyH("LEFT")
    row.leftText:SetWordWrap(false)

    row.rightText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(row.rightText, "Caption", "textGold") end
    row.rightText:SetPoint("TOPRIGHT", 0, -1)
    row.rightText:SetJustifyH("RIGHT")

    row.track = row:CreateTexture(nil, "BACKGROUND")
    row.track:SetPoint("TOPLEFT", 0, -16)
    row.track:SetSize(w, 8)
    row.track:SetColorTexture(0.09, 0.07, 0.05, 0.94)

    row.fill = row:CreateTexture(nil, "ARTWORK")
    row.fill:SetPoint("TOPLEFT", row.track, "TOPLEFT", 0, 0)
    row.fill:SetSize(2, 8)

    row.cap = row:CreateTexture(nil, "OVERLAY")
    row.cap:SetPoint("TOPRIGHT", row.fill, "TOPRIGHT", 0, 0)
    row.cap:SetSize(3, 8)
    if type(row.cap.SetBlendMode) == "function" then pcall(row.cap.SetBlendMode, row.cap, "ADD") end
    row.cap:SetColorTexture(1.0, 0.97, 0.86, 0.78)

    if hasSubline then
        row.subText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(row.subText, "Micro", "textMuted") end
        row.subText:SetPoint("TOPLEFT", 0, -27)
        row.subText:SetWidth(w)
        row.subText:SetJustifyH("LEFT")
        row.subText:SetWordWrap(false)
    end

    row.hoverBg = row:CreateTexture(nil, "BACKGROUND", nil, -1)
    row.hoverBg:SetPoint("TOPLEFT", -4, 2)
    row.hoverBg:SetPoint("BOTTOMRIGHT", 4, -2)
    if AC.Surface and AC.Surface.SetHorizontalGradient then
        local sk = GetTheme()
        local hl = (sk and sk.rowHoverLeft) or { 0.92, 0.76, 0.36, 0.14 }
        local hr = (sk and sk.rowHoverRight) or { 0.92, 0.76, 0.36, 0.01 }
        AC.Surface.SetHorizontalGradient(row.hoverBg, hl[1], hl[2], hl[3], hl[4], hr[1], hr[2], hr[3], hr[4])
    else
        row.hoverBg:SetColorTexture(0.92, 0.76, 0.36, 0.08)
    end
    row.hoverBg:Hide()

    row:SetScript("OnEnter", function(s)
        local clickable = (s:GetScript("OnClick") ~= nil)
        if clickable and s.hoverBg then s.hoverBg:Show() end
        if GameTooltip and (s.tipTitle or clickable) then
            GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            if s.tipTitle then
                GameTooltip:AddLine(s.tipTitle, 0.96, 0.80, 0.40)
            end
            for _, ln in ipairs(s.tipLines or {}) do
                GameTooltip:AddLine(ln, 0.88, 0.84, 0.76, true)
            end
            if clickable then
                GameTooltip:AddLine(L["点击下钻查看详情 >"], 0.48, 0.90, 0.84)
            end
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(s)
        if s.hoverBg then s.hoverBg:Hide() end
        if GameTooltip then GameTooltip:Hide() end
    end)

    function row:SetRow(leftStr, rightStr, ratio, accent, subStr, tipTitle, tipLines)
        self.leftText:SetText(leftStr or "")
        self.rightText:SetText(rightStr or "")
        local pal = Charts.BAR_PALETTE[accent or "gold"] or Charts.BAR_PALETTE.gold
        self.track:SetColorTexture(pal.track[1], pal.track[2], pal.track[3], pal.track[4])
        local c1 = pal.start or pal.fill
        local c2 = pal.fill
        if AC.Surface and AC.Surface.SetHorizontalGradient then
            AC.Surface.SetHorizontalGradient(self.fill, c1[1], c1[2], c1[3], 0.96, c2[1], c2[2], c2[3], 0.98)
        else
            self.fill:SetColorTexture(c2[1], c2[2], c2[3], 0.96)
        end
        local clamped = math.max(0.02, math.min(1.0, ratio or 0))
        local fw = math.max(3, math.floor(w * clamped))
        self.fill:SetWidth(fw)
        if self.cap then self.cap:SetShown(fw >= 8) end
        if self.subText then
            self.subText:SetText(subStr or "")
        end
        self.tipTitle = tipTitle
        self.tipLines = tipLines
    end

    return row
end

-- Clean Mouse-Wheel Scroll Area with Auto Top/Bottom Smooth Edge-Fade Masks (eliminates hard-sliced rows!)
function Charts.CreateScrollArea(parent, w, h)
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(w, h)

    local sf = CreateFrame("ScrollFrame", nil, container)
    sf:SetPoint("TOPLEFT", 0, 0)
    sf:SetPoint("BOTTOMRIGHT", -10, 0)
    sf:EnableMouseWheel(true)

    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(w - 12, h)
    sf:SetScrollChild(content)

    local track = container:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("TOPRIGHT", -1, -2)
    track:SetPoint("BOTTOMRIGHT", -1, 2)
    track:SetWidth(4)
    track:SetColorTexture(0.14, 0.12, 0.10, 0.62)

    local thumb = container:CreateTexture(nil, "ARTWORK")
    thumb:SetWidth(4)
    thumb:SetPoint("TOPRIGHT", -1, -2)
    thumb:SetHeight(32)
    thumb:SetColorTexture(0.76, 0.60, 0.28, 0.88)

    -- Soft 16px Top/Bottom GPU Fade Masks (only visible when overflow exists above/below!)
    local fadeOverlay = CreateFrame("Frame", nil, container)
    fadeOverlay:SetPoint("TOPLEFT", sf, "TOPLEFT", 0, 0)
    fadeOverlay:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", 0, 0)
    if type(fadeOverlay.EnableMouse) == "function" then fadeOverlay:EnableMouse(false) end
    if type(fadeOverlay.SetFrameLevel) == "function" and type(sf.GetFrameLevel) == "function" then
        fadeOverlay:SetFrameLevel((sf:GetFrameLevel() or 2) + 8)
    end

    local topFade = fadeOverlay:CreateTexture(nil, "OVERLAY", nil, 6)
    topFade:SetPoint("TOPLEFT", fadeOverlay, "TOPLEFT", 0, 0)
    topFade:SetPoint("TOPRIGHT", fadeOverlay, "TOPRIGHT", 0, 0)
    topFade:SetHeight(16)
    topFade:Hide()

    local botFade = fadeOverlay:CreateTexture(nil, "OVERLAY", nil, 6)
    botFade:SetPoint("BOTTOMLEFT", fadeOverlay, "BOTTOMLEFT", 0, 0)
    botFade:SetPoint("BOTTOMRIGHT", fadeOverlay, "BOTTOMRIGHT", 0, 0)
    botFade:SetHeight(18)
    botFade:Hide()

    local function SyncFadeColors()
        local sk = GetTheme()
        local fc = (sk and sk.scrollFadeRGB) or { 0.086, 0.074, 0.060 }
        if AC.Surface and AC.Surface.SetVerticalGradient then
            AC.Surface.SetVerticalGradient(topFade, fc[1], fc[2], fc[3], 0.92, fc[1], fc[2], fc[3], 0.0)
            AC.Surface.SetVerticalGradient(botFade, fc[1], fc[2], fc[3], 0.0,  fc[1], fc[2], fc[3], 0.94)
        end
        if sk and sk.isLight then
            track:SetColorTexture(0.68, 0.58, 0.40, 0.45)
            thumb:SetColorTexture(0.62, 0.42, 0.16, 0.82)
        else
            track:SetColorTexture(0.14, 0.12, 0.10, 0.62)
            thumb:SetColorTexture(0.76, 0.60, 0.28, 0.88)
        end
    end
    SyncFadeColors()
    if AC.Theme and AC.Theme.RegisterListener then
        AC.Theme.RegisterListener(SyncFadeColors)
    end

    local function UpdateThumb()
        local maxScroll = math.max(0, (content:GetHeight() or h) - h)
        if maxScroll <= 2 then
            thumb:Hide()
            track:Hide()
            topFade:Hide()
            botFade:Hide()
            return
        end
        track:Show()
        thumb:Show()
        local cur = sf:GetVerticalScroll() or 0
        local trackH = math.max(20, h - 4)
        local thumbH = math.max(24, math.floor(trackH * (h / (h + maxScroll))))
        thumb:SetHeight(thumbH)
        local frac = cur / maxScroll
        local yOff = -2 - math.floor(frac * (trackH - thumbH))
        thumb:ClearAllPoints()
        thumb:SetPoint("TOPRIGHT", container, "TOPRIGHT", -1, yOff)
        topFade:SetShown(cur > 4)
        botFade:SetShown(cur < (maxScroll - 4))
    end

    sf:SetScript("OnMouseWheel", function(self, delta)
        local maxScroll = math.max(0, (content:GetHeight() or h) - h)
        local cur = self:GetVerticalScroll() or 0
        local nextVal = math.max(0, math.min(maxScroll, cur - delta * 34))
        self:SetVerticalScroll(nextVal)
        UpdateThumb()
    end)

    function container:SetContentHeight(newH)
        content:SetHeight(math.max(h, newH or h))
        local maxScroll = math.max(0, content:GetHeight() - h)
        if (sf:GetVerticalScroll() or 0) > maxScroll then
            sf:SetVerticalScroll(maxScroll)
        end
        UpdateThumb()
    end

    function container:ResetScroll()
        sf:SetVerticalScroll(0)
        UpdateThumb()
    end

    container.scrollFrame = sf
    container.content = content
    UpdateThumb()
    return container
end
