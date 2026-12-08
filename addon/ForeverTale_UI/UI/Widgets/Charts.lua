-- Shared Native In-Game Visual Charts & Dark-Gold UI Widgets (ForeverTale & AzerothTale)
-- 100% pure WoW API widgets (BackdropTemplate + Texture + ScrollFrame), zero taint, zero external libs.

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local Charts = {}
AC.Charts = Charts

local MEDIA = AC.MEDIA_PATH or ("Interface\\AddOns\\" .. (AC.ADDON_NAME or "ForeverTale") .. "\\Media\\")

Charts.COLORS = {
    panelBg      = { 0.065, 0.058, 0.052, 0.97 },
    sidebarBg    = { 0.048, 0.042, 0.038, 0.98 },
    cardBg       = { 0.095, 0.084, 0.074, 0.94 },
    cardSubBg    = { 0.075, 0.066, 0.058, 0.92 },
    borderGold   = { 0.62, 0.48, 0.24, 0.92 },
    borderBright = { 0.94, 0.76, 0.36, 1.00 },
    borderSubtle = { 0.34, 0.28, 0.20, 0.78 },
    textGold     = { 0.95, 0.80, 0.45 },
    textWarm     = { 0.95, 0.90, 0.78 },
    textMuted    = { 0.64, 0.58, 0.49 },
    textTeal     = { 0.48, 0.88, 0.84 },
    textBlue     = { 0.53, 0.71, 0.96 },
    textRed      = { 0.92, 0.46, 0.46 },
    textGreen    = { 0.43, 0.89, 0.60 },
}

Charts.BAR_PALETTE = {
    gold  = { fill = { 0.88, 0.64, 0.22 }, track = { 0.20, 0.15, 0.07, 0.90 } },
    teal  = { fill = { 0.14, 0.66, 0.62 }, track = { 0.07, 0.18, 0.18, 0.90 } },
    blue  = { fill = { 0.26, 0.48, 0.86 }, track = { 0.08, 0.13, 0.24, 0.90 } },
    red   = { fill = { 0.78, 0.28, 0.28 }, track = { 0.22, 0.09, 0.09, 0.90 } },
    muted = { fill = { 0.54, 0.46, 0.34 }, track = { 0.16, 0.14, 0.11, 0.90 } },
}

function Charts.ApplyBox(frame, bg, border, edgeSize)
    if frame and frame.SetBackdrop then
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

function Charts.AddGoldCorners(parent, len, thick)
    len = len or 14
    thick = thick or 2
    local c = { 0.92, 0.74, 0.36, 0.95 }
    local specs = {
        { "TOPLEFT", 0, 0, len, thick }, { "TOPLEFT", 0, 0, thick, len },
        { "TOPRIGHT", 0, 0, len, thick }, { "TOPRIGHT", 0, 0, thick, len },
        { "BOTTOMLEFT", 0, 0, len, thick }, { "BOTTOMLEFT", 0, 0, thick, len },
        { "BOTTOMRIGHT", 0, 0, len, thick }, { "BOTTOMRIGHT", 0, 0, thick, len },
    }
    for _, s in ipairs(specs) do
        local t = parent:CreateTexture(nil, "OVERLAY")
        t:SetPoint(s[1], parent, s[1], s[2], s[3])
        t:SetSize(s[4], s[5])
        t:SetColorTexture(c[1], c[2], c[3], c[4])
    end
end

function Charts.CreateCard(parent, w, h, borderColor)
    local f = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if w and h then
        f:SetSize(w, h)
    end
    Charts.ApplyBox(f, Charts.COLORS.cardBg, borderColor or Charts.COLORS.borderSubtle, 1)
    return f
end

function Charts.CreatePillButton(parent, text, w, h, onClick, isAccent)
    local btn = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    local baseBg = isAccent and { 0.24, 0.17, 0.08, 0.98 } or { 0.13, 0.11, 0.09, 0.95 }
    local baseBd = isAccent and { 0.88, 0.68, 0.30, 0.95 } or { 0.48, 0.39, 0.24, 0.85 }
    local baseTxt = isAccent and { 0.99, 0.91, 0.68 } or { 0.88, 0.82, 0.68 }
    Charts.ApplyBox(btn, baseBg, baseBd, 1)

    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.label:SetPoint("CENTER", 0, 0)
    btn.label:SetText(text)
    btn.label:SetTextColor(baseTxt[1], baseTxt[2], baseTxt[3])

    -- Auto-fit Chinese/English text width so pill labels never clip or bleed outside borders
    local measured = (btn.label.GetStringWidth and btn.label:GetStringWidth()) or 0
    local finalW = math.max(w or 60, (measured > 0 and measured < 400) and math.ceil(measured + 20) or (w or 60))
    btn:SetSize(finalW, h)

    btn.isActive = false
    function btn:SetActive(active)
        self.isActive = active == true
        if self.isActive then
            self:SetBackdropColor(0.26, 0.19, 0.10, 1)
            self:SetBackdropBorderColor(0.95, 0.77, 0.36, 1)
            self.label:SetTextColor(1, 0.93, 0.72)
        else
            self:SetBackdropColor(baseBg[1], baseBg[2], baseBg[3], baseBg[4])
            self:SetBackdropBorderColor(baseBd[1], baseBd[2], baseBd[3], baseBd[4])
            self.label:SetTextColor(baseTxt[1], baseTxt[2], baseTxt[3])
        end
    end

    btn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(0.28, 0.21, 0.11, 1)
        self:SetBackdropBorderColor(0.96, 0.78, 0.36, 1)
        self.label:SetTextColor(1, 0.94, 0.75)
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetActive(self.isActive)
    end)
    btn:SetScript("OnClick", onClick)
    return btn
end

function Charts.CreateKPICard(parent, w, h, title, valColor, borderColor)
    h = math.max(64, h or 66)
    local baseBorder = borderColor or Charts.COLORS.borderMuted
    local card = Charts.CreateCard(parent, w, h, baseBorder)
    card._baseBorder = baseBorder
    local innerW = math.max(40, (w or 110) - 18)

    card.title = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.title:SetPoint("TOPLEFT", 9, -7)
    card.title:SetWidth(innerW)
    card.title:SetJustifyH("LEFT")
    card.title:SetWordWrap(false)
    card.title:SetText(title or "")
    card.title:SetTextColor(0.64, 0.58, 0.49)

    card.value = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    card.value:SetPoint("TOPLEFT", 9, -25)
    card.value:SetWidth(innerW)
    card.value:SetJustifyH("LEFT")
    card.value:SetWordWrap(false)
    local vc = valColor or Charts.COLORS.textWarm
    card.value:SetTextColor(vc[1], vc[2], vc[3])

    card.sub = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.sub:SetPoint("BOTTOMLEFT", 9, 7)
    card.sub:SetWidth(innerW - 12)
    card.sub:SetJustifyH("LEFT")
    card.sub:SetWordWrap(false)
    card.sub:SetTextColor(0.56, 0.50, 0.42)

    card.chevron = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.chevron:SetPoint("BOTTOMRIGHT", -8, 7)
    card.chevron:SetText(">")
    card.chevron:SetTextColor(0.76, 0.62, 0.34)
    card.chevron:Hide()

    function card:SetData(valText, subText)
        self.value:SetText(valText or "--")
        self.sub:SetText(subText or "")
    end

    local function EnsureInteractiveHooks(s)
        if s._interactiveHooked then return end
        s._interactiveHooked = true
        s:EnableMouse(true)
        s:SetScript("OnEnter", function(self)
            if self._onClickFn then
                if self.SetBackdropBorderColor then
                    self:SetBackdropBorderColor(0.95, 0.78, 0.36, 1.0)
                end
                if self.SetBackdropColor then
                    self:SetBackdropColor(0.14, 0.12, 0.095, 0.96)
                end
                if self.chevron then
                    self.chevron:SetTextColor(0.98, 0.86, 0.48)
                end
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
                local b = self._baseBorder or Charts.COLORS.borderMuted
                if self.SetBackdropBorderColor then
                    self:SetBackdropBorderColor(b[1], b[2], b[3], b[4] or 0.85)
                end
                if self.SetBackdropColor then
                    local bg = Charts.COLORS.cardBg
                    self:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 0.92)
                end
                if self.chevron then
                    self.chevron:SetTextColor(0.76, 0.62, 0.34)
                end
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
        if self.chevron then
            self.chevron:SetShown(fn ~= nil)
        end
        if fn ~= nil then
            EnsureInteractiveHooks(self)
        end
    end
    return card
end

-- Smooth Anti-Aliased Circular Progress Ring (using Media/Ring*.tga)
function Charts.CreateCircularProgressRing(parent, size)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(size, size)

    local track = holder:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints(holder)
    track:SetTexture(MEDIA .. "RingTrack.tga")

    local halfW = size / 2
    local rightClip = CreateFrame("Frame", nil, holder)
    rightClip:SetSize(halfW, size)
    rightClip:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, 0)
    if rightClip.SetClipsChildren then rightClip:SetClipsChildren(true) end
    local rightArc = rightClip:CreateTexture(nil, "ARTWORK")
    rightArc:SetSize(size, size)
    rightArc:SetPoint("CENTER", holder, "CENTER", 0, 0)
    rightArc:SetTexture(MEDIA .. "RingLeftHalf.tga")

    local leftClip = CreateFrame("Frame", nil, holder)
    leftClip:SetSize(halfW, size)
    leftClip:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    if leftClip.SetClipsChildren then leftClip:SetClipsChildren(true) end
    local leftArc = leftClip:CreateTexture(nil, "ARTWORK")
    leftArc:SetSize(size, size)
    leftArc:SetPoint("CENTER", holder, "CENTER", 0, 0)
    leftArc:SetTexture(MEDIA .. "RingRightHalf.tga")

    local lvText = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    lvText:SetPoint("CENTER", holder, "CENTER", 0, 9)
    lvText:SetTextColor(0.96, 0.88, 0.72)

    local pctText = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    pctText:SetPoint("TOP", lvText, "BOTTOM", 0, -3)
    pctText:SetTextColor(0.82, 0.76, 0.64)

    function holder:SetProgress(levelNum, pct, customCenterText, customSubText)
        pct = math.max(0, math.min(100, pct or 0))
        if customCenterText then
            lvText:SetText(customCenterText)
        else
            lvText:SetText(string.format("Lv.%d", levelNum or 1))
        end
        pctText:SetText(customSubText or string.format("%d%%", math.floor(pct)))

        if pct <= 0 then
            rightArc:Hide()
            leftArc:Hide()
        elseif pct <= 50 then
            rightArc:Show()
            rightArc:SetRotation(-math.rad((pct / 50) * 180))
            leftArc:Hide()
        else
            rightArc:Show()
            rightArc:SetRotation(-math.rad(180))
            leftArc:Show()
            leftArc:SetRotation(-math.rad(((pct - 50) / 50) * 180))
        end
    end

    return holder
end

-- Native Hoverable Vertical Bar Chart (for Level Duration & Net Worth Trends)
function Charts.CreateVerticalBarChart(parent, w, h)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(w, h)

    local padLeft, padRight, padTop, padBottom = 34, 10, 12, 22
    local plotW = w - padLeft - padRight
    local plotH = h - padTop - padBottom

    -- Baseline + 2 subtle horizontal grid lines
    local gridY = { 0, 0.5, 1.0 }
    box.yLabels = {}
    for idx, frac in ipairs(gridY) do
        local yOff = padBottom + math.floor(plotH * frac)
        local line = box:CreateTexture(nil, "BACKGROUND")
        line:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", padLeft, yOff)
        line:SetSize(plotW, 1)
        if idx == 1 then
            line:SetColorTexture(0.45, 0.36, 0.22, 0.85)
        else
            line:SetColorTexture(0.28, 0.23, 0.17, 0.45)
        end
        local yLbl = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        yLbl:SetPoint("RIGHT", line, "LEFT", -4, 0)
        yLbl:SetTextColor(0.55, 0.50, 0.42)
        box.yLabels[idx] = yLbl
    end

    box.emptyText = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    box.emptyText:SetPoint("CENTER", 0, 4)
    box.emptyText:SetTextColor(0.58, 0.53, 0.45)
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
                btn.tex:SetTexture(MEDIA .. "BarGrad.tga")

                btn.glow = btn:CreateTexture(nil, "OVERLAY")
                btn.glow:SetPoint("TOPLEFT", 0, 0)
                btn.glow:SetPoint("TOPRIGHT", 0, 0)
                btn.glow:SetHeight(2)
                btn.glow:SetColorTexture(1, 0.92, 0.68, 0.9)

                btn.xLbl = self:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                btn.xLbl:SetTextColor(0.65, 0.59, 0.49)

                btn:SetScript("OnEnter", function(s)
                    s.tex:SetAlpha(1.0)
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
                    s.tex:SetAlpha(0.88)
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
            btn.tex:SetVertexColor(pal.fill[1], pal.fill[2], pal.fill[3])
            btn.tex:SetAlpha(0.88)
            btn.tipData = it

            btn.xLbl:ClearAllPoints()
            btn.xLbl:SetPoint("TOP", btn, "BOTTOM", 0, -4)
            btn.xLbl:SetText(it.label or "")
            btn.xLbl:Show()
            btn:Show()
        end

        -- Hide unused x-axis labels from previous larger dataset
        for i = count + 1, #self.barPool do
            self.barPool[i].xLbl:Hide()
        end
    end

    function box:SetOnBarClick(fn)
        self._onBarClick = fn
    end

    return box
end

-- Native Horizontal Gradient Progress Bar Row (reusable for Zones, Gold, Heritage, Nemesis)
function Charts.CreateHorizontalBarRow(parent, w, hasSubline)
    local h = hasSubline and 42 or 28
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(w, h)

    row.leftText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.leftText:SetPoint("TOPLEFT", 0, -1)
    row.leftText:SetWidth(math.floor(w * 0.62))
    row.leftText:SetJustifyH("LEFT")
    row.leftText:SetWordWrap(false)
    row.leftText:SetTextColor(0.94, 0.89, 0.78)

    row.rightText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.rightText:SetPoint("TOPRIGHT", 0, -1)
    row.rightText:SetJustifyH("RIGHT")
    row.rightText:SetTextColor(0.92, 0.76, 0.38)

    row.track = row:CreateTexture(nil, "BACKGROUND")
    row.track:SetPoint("TOPLEFT", 0, -16)
    row.track:SetSize(w, 8)
    row.track:SetColorTexture(0.18, 0.14, 0.09, 0.90)

    row.fill = row:CreateTexture(nil, "ARTWORK")
    row.fill:SetPoint("TOPLEFT", row.track, "TOPLEFT", 0, 0)
    row.fill:SetSize(1, 8)
    row.fill:SetTexture(MEDIA .. "BarGrad.tga")

    if hasSubline then
        row.subText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.subText:SetPoint("TOPLEFT", 0, -27)
        row.subText:SetWidth(w)
        row.subText:SetJustifyH("LEFT")
        row.subText:SetWordWrap(false)
        row.subText:SetTextColor(0.58, 0.53, 0.45)
    end

    row.hoverBg = row:CreateTexture(nil, "BACKGROUND")
    row.hoverBg:SetPoint("TOPLEFT", -4, 2)
    row.hoverBg:SetPoint("BOTTOMRIGHT", 4, -2)
    row.hoverBg:SetColorTexture(0.92, 0.76, 0.36, 0.08)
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
        self.fill:SetVertexColor(pal.fill[1], pal.fill[2], pal.fill[3])
        local clamped = math.max(0.02, math.min(1.0, ratio or 0))
        self.fill:SetWidth(math.max(2, math.floor(w * clamped)))
        if self.subText then
            self.subText:SetText(subStr or "")
        end
        self.tipTitle = tipTitle
        self.tipLines = tipLines
    end

    return row
end

-- Clean Mouse-Wheel Scroll Area (sleek custom dark-gold thumb, no parchment clutter)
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
    track:SetWidth(5)
    track:SetColorTexture(0.14, 0.12, 0.10, 0.75)

    local thumb = container:CreateTexture(nil, "ARTWORK")
    thumb:SetWidth(5)
    thumb:SetPoint("TOPRIGHT", -1, -2)
    thumb:SetHeight(32)
    thumb:SetColorTexture(0.68, 0.54, 0.26, 0.85)

    local function UpdateThumb()
        local maxScroll = math.max(0, (content:GetHeight() or h) - h)
        if maxScroll <= 2 then
            thumb:Hide()
            track:Hide()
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
