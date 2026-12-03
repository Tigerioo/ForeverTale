-- Shared Native In-Game Visual Charts & Dark-Gold UI Widgets
-- Used by ForeverTale across WoW Classic / Infinite and WoW Retail (11.x / 12.x Midnight).
-- 100% pure WoW API widgets (BackdropTemplate + Texture + ScrollFrame), zero taint, zero external libs.

local _, AC = ...
local L = AC.L

local Charts = {}
AC.Charts = Charts

local function GetMediaPath()
    if AC and type(AC.MEDIA_PATH) == "string" and AC.MEDIA_PATH ~= "" then
        return AC.MEDIA_PATH
    end
    return "Interface\\AddOns\\ForeverTale\\Media\\"
end

Charts.COLORS = {
    panelBg      = { 0.065, 0.058, 0.052, 0.97 },
    sidebarBg    = { 0.048, 0.042, 0.038, 0.98 },
    cardBg       = { 0.095, 0.084, 0.074, 0.94 },
    cardSubBg    = { 0.075, 0.066, 0.058, 0.92 },
    borderGold   = { 0.62, 0.48, 0.24, 0.92 },
    borderBright = { 0.94, 0.76, 0.36, 1.00 },
    borderSubtle = { 0.34, 0.28, 0.20, 0.78 },
    borderTeal   = { 0.28, 0.74, 0.70, 0.85 },
    borderPurple = { 0.68, 0.42, 0.92, 0.85 },
    textGold     = { 0.95, 0.80, 0.45 },
    textWarm     = { 0.95, 0.90, 0.78 },
    textMuted    = { 0.64, 0.58, 0.49 },
    textTeal     = { 0.48, 0.88, 0.84 },
    textBlue     = { 0.53, 0.71, 0.96 },
    textRed      = { 0.92, 0.46, 0.46 },
    textGreen    = { 0.43, 0.89, 0.60 },
    textPurple   = { 0.78, 0.56, 0.98 },
}

Charts.BAR_PALETTE = {
    gold   = { fill = { 0.88, 0.64, 0.22 }, track = { 0.20, 0.15, 0.07, 0.90 } },
    teal   = { fill = { 0.14, 0.66, 0.62 }, track = { 0.07, 0.18, 0.18, 0.90 } },
    blue   = { fill = { 0.26, 0.48, 0.86 }, track = { 0.08, 0.13, 0.24, 0.90 } },
    green  = { fill = { 0.20, 0.70, 0.42 }, track = { 0.07, 0.18, 0.11, 0.90 } },
    purple = { fill = { 0.60, 0.34, 0.88 }, track = { 0.15, 0.09, 0.22, 0.90 } },
    red    = { fill = { 0.78, 0.28, 0.28 }, track = { 0.22, 0.09, 0.09, 0.90 } },
    muted  = { fill = { 0.54, 0.46, 0.34 }, track = { 0.16, 0.14, 0.11, 0.90 } },
}

Charts.TIER_STYLES = {
    L1 = { bg = { 0.09, 0.24, 0.23, 0.92 }, bd = { 0.30, 0.80, 0.76, 0.75 }, txt = { 0.52, 0.95, 0.91 } },
    L2 = { bg = { 0.24, 0.18, 0.08, 0.92 }, bd = { 0.85, 0.67, 0.29, 0.80 }, txt = { 0.97, 0.85, 0.54 } },
    L3 = { bg = { 0.21, 0.11, 0.30, 0.92 }, bd = { 0.70, 0.44, 0.94, 0.80 }, txt = { 0.89, 0.75, 1.00 } },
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

function Charts.AddGoldCorners(parent, len, thick, customColor)
    len = len or 14
    thick = thick or 2
    local c = customColor or { 0.92, 0.74, 0.36, 0.95 }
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
        t:SetColorTexture(c[1], c[2], c[3], c[4] or 0.95)
    end
end

Charts.QUALITY_COLORS = {
    [0] = { 0.58, 0.56, 0.52, 0.85 }, -- Poor
    [1] = { 0.88, 0.86, 0.80, 0.88 }, -- Common
    [2] = { 0.14, 0.90, 0.20, 0.92 }, -- Uncommon
    [3] = { 0.24, 0.62, 1.00, 0.95 }, -- Rare
    [4] = { 0.72, 0.36, 0.98, 0.96 }, -- Epic
    [5] = { 1.00, 0.52, 0.12, 1.00 }, -- Legendary
    [6] = { 0.92, 0.80, 0.52, 0.96 }, -- Artifact
    [7] = { 0.20, 0.84, 0.98, 0.95 }, -- Heirloom
}

-- Crisp cropped icon slot with quality border and optional corner status badge
function Charts.CreateIconSlot(parent, size)
    size = size or 32
    local f = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(size, size)
    Charts.ApplyBox(f, { 0.06, 0.05, 0.04, 0.96 }, Charts.COLORS.borderSubtle, 1)

    local tex = f:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", 1, -1)
    tex:SetPoint("BOTTOMRIGHT", -1, 1)
    if tex.SetTexCoord then
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    f.tex = tex

    local badge = f:CreateTexture(nil, "OVERLAY")
    badge:SetSize(math.max(11, math.floor(size * 0.42)), math.max(11, math.floor(size * 0.42)))
    badge:SetPoint("BOTTOMRIGHT", 2, -2)
    badge:Hide()
    f.badge = badge

    function f:SetIcon(iconTex, quality, badgeTex, desaturate)
        if iconTex and iconTex ~= 0 and iconTex ~= "" then
            self.tex:SetTexture(iconTex)
            self.tex:SetAlpha(desaturate and 0.48 or 1.0)
        else
            self.tex:SetTexture(134400)
            self.tex:SetAlpha(0.35)
        end
        if self.tex.SetDesaturated then
            pcall(self.tex.SetDesaturated, self.tex, desaturate == true)
        end
        local qc = Charts.QUALITY_COLORS[quality] or Charts.COLORS.borderGold
        self:SetBackdropBorderColor(qc[1], qc[2], qc[3], qc[4] or 0.90)
        if badgeTex and badgeTex ~= "" then
            self.badge:SetTexture(badgeTex)
            self.badge:Show()
        else
            self.badge:Hide()
        end
    end

    return f
end

-- Compact dark-gold search box with placeholder and clear button
function Charts.CreateSearchBox(parent, w, h, placeholder, onChanged)
    local box = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    box:SetSize(w or 140, h or 22)
    Charts.ApplyBox(box, { 0.08, 0.07, 0.06, 0.96 }, Charts.COLORS.borderSubtle, 1)

    local eb = CreateFrame("EditBox", nil, box)
    eb:SetPoint("TOPLEFT", 6, -1)
    eb:SetPoint("BOTTOMRIGHT", -20, 1)
    eb:SetAutoFocus(false)
    eb:SetFontObject(GameFontHighlightSmall)
    eb:SetMaxLetters(40)
    box.eb = eb

    local ph = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ph:SetPoint("LEFT", 7, 0)
    ph:SetText(placeholder or "搜索...")
    ph:SetTextColor(0.50, 0.46, 0.39)
    box.placeholder = ph

    local clr = CreateFrame("Button", nil, box)
    clr:SetSize(16, 16)
    clr:SetPoint("RIGHT", -3, 0)
    clr.txt = clr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    clr.txt:SetPoint("CENTER", 0, 0)
    clr.txt:SetText("×")
    clr.txt:SetTextColor(0.68, 0.60, 0.48)
    clr:Hide()
    box.clearBtn = clr

    local function Notify()
        local txt = eb:GetText() or ""
        ph:SetShown(txt == "")
        clr:SetShown(txt ~= "")
        if onChanged then onChanged(txt) end
    end

    eb:SetScript("OnTextChanged", Notify)
    eb:SetScript("OnEditFocusGained", function()
        box:SetBackdropBorderColor(0.95, 0.78, 0.36, 1)
    end)
    eb:SetScript("OnEditFocusLost", function()
        box:SetBackdropBorderColor(0.34, 0.28, 0.20, 0.78)
    end)
    eb:SetScript("OnEscapePressed", function(s)
        s:SetText("")
        s:ClearFocus()
    end)
    eb:SetScript("OnEnterPressed", function(s) s:ClearFocus() end)
    clr:SetScript("OnClick", function()
        eb:SetText("")
        eb:ClearFocus()
    end)

    function box:GetText() return eb:GetText() or "" end
    function box:SetText(t) eb:SetText(t or "") end
    return box
end

function Charts.CreateCard(parent, w, h, borderColor)
    local f = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if w and h then
        f:SetSize(w, h)
    end
    Charts.ApplyBox(f, Charts.COLORS.cardBg, borderColor or Charts.COLORS.borderSubtle, 1)
    return f
end

-- Small L1 / L2 / L3 provenance badge pill (with optional hover explanation)
function Charts.CreateSourceTag(parent, tier, label, tipTitle, tipLines)
    local style = Charts.TIER_STYLES[tier] or Charts.TIER_STYLES.L1
    local f = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    local txt = label or tier or "L1"
    local w = math.max(26, (#txt * 6) + 10)
    f:SetSize(w, 16)
    Charts.ApplyBox(f, style.bg, style.bd, 1)

    f.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.label:SetPoint("CENTER", 0, 0)
    f.label:SetText(txt)
    f.label:SetTextColor(style.txt[1], style.txt[2], style.txt[3])

    f.tipTitle = tipTitle
    f.tipLines = tipLines
    f:SetScript("OnEnter", function(s)
        if GameTooltip and s.tipTitle then
            GameTooltip:SetOwner(s, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(s.tipTitle, 0.96, 0.80, 0.40)
            for _, ln in ipairs(s.tipLines or {}) do
                GameTooltip:AddLine(ln, 0.88, 0.84, 0.76, true)
            end
            GameTooltip:Show()
        end
    end)
    f:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    return f
end

function Charts.CreatePillButton(parent, text, w, h, onClick, isAccent)
    local btn = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    btn:SetSize(w, h)
    local baseBg = isAccent and { 0.24, 0.17, 0.08, 0.98 } or { 0.13, 0.11, 0.09, 0.95 }
    local baseBd = isAccent and { 0.88, 0.68, 0.30, 0.95 } or { 0.48, 0.39, 0.24, 0.85 }
    local baseTxt = isAccent and { 0.99, 0.91, 0.68 } or { 0.88, 0.82, 0.68 }
    Charts.ApplyBox(btn, baseBg, baseBd, 1)

    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.label:SetPoint("CENTER", 0, 0)
    btn.label:SetText(text)
    btn.label:SetTextColor(baseTxt[1], baseTxt[2], baseTxt[3])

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

-- Retail 12.0-Safe Checkbox (NEVER uses removed InterfaceOptionsCheckButtonTemplate)
function Charts.CreateCheckbox(parent, label, desc, initialVal, onChanged)
    local ok, cb = pcall(CreateFrame, "CheckButton", nil, parent, "UICheckButtonTemplate")
    if not ok or not cb then
        cb = CreateFrame("CheckButton", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        cb:SetSize(20, 20)
        Charts.ApplyBox(cb, { 0.12, 0.10, 0.08, 0.98 }, Charts.COLORS.borderGold, 1)
        cb._mark = cb:CreateTexture(nil, "OVERLAY")
        cb._mark:SetSize(16, 16)
        cb._mark:SetPoint("CENTER", 0, 0)
        cb._mark:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
        cb._mark:Hide()
        local origSetChecked = cb.SetChecked
        function cb:SetChecked(v)
            self._checked = v == true
            if origSetChecked then pcall(origSetChecked, self, self._checked) end
            if self._mark then self._mark:SetShown(self._checked) end
        end
        function cb:GetChecked()
            return self._checked == true
        end
    else
        cb:SetSize(24, 24)
    end

    cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    cb.label:SetText(label or "")
    cb.label:SetTextColor(0.95, 0.88, 0.72)

    if desc and desc ~= "" then
        cb.desc = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cb.desc:SetPoint("TOPLEFT", cb.label, "BOTTOMLEFT", 0, -2)
        cb.desc:SetWidth(520)
        cb.desc:SetJustifyH("LEFT")
        cb.desc:SetWordWrap(true)
        cb.desc:SetTextColor(0.62, 0.58, 0.50)
        cb.desc:SetText(desc)
    end

    cb:SetChecked(initialVal == true)
    cb:SetScript("OnClick", function(self)
        local checked
        if self._mark then
            checked = not (self._checked == true)
            self:SetChecked(checked)
        else
            checked = self:GetChecked() == true
        end
        if onChanged then
            onChanged(checked)
        end
    end)
    return cb
end

function Charts.CreateKPICard(parent, w, h, title, valColor, borderColor, tier, tierLabel)
    h = math.max(64, h or 66)
    local card = Charts.CreateCard(parent, w, h, borderColor)
    local innerW = math.max(40, (w or 110) - 18)

    card.title = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.title:SetPoint("TOPLEFT", 9, -7)
    card.title:SetWidth(tier and math.max(36, innerW - 36) or innerW)
    card.title:SetJustifyH("LEFT")
    card.title:SetWordWrap(false)
    card.title:SetText(title or "")
    card.title:SetTextColor(0.64, 0.58, 0.49)

    if tier then
        card.tag = Charts.CreateSourceTag(card, tier, tierLabel or tier)
        card.tag:SetPoint("TOPRIGHT", -7, -6)
    end

    card.value = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    card.value:SetPoint("TOPLEFT", 9, -25)
    card.value:SetWidth(innerW)
    card.value:SetJustifyH("LEFT")
    card.value:SetWordWrap(false)
    local vc = valColor or Charts.COLORS.textWarm
    card.value:SetTextColor(vc[1], vc[2], vc[3])

    card.sub = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.sub:SetPoint("BOTTOMLEFT", 9, 7)
    card.sub:SetWidth(innerW)
    card.sub:SetJustifyH("LEFT")
    card.sub:SetWordWrap(false)
    card.sub:SetTextColor(0.56, 0.50, 0.42)

    function card:SetData(valText, subText, colorOverride)
        self.value:SetText(valText or "--")
        self.sub:SetText(subText or "")
        if colorOverride then
            self.value:SetTextColor(colorOverride[1], colorOverride[2], colorOverride[3])
        end
    end
    return card
end

-- Smooth Anti-Aliased Circular Progress Ring (using Media/Ring*.tga)
function Charts.CreateCircularProgressRing(parent, size, ringTint)
    local media = GetMediaPath()
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(size, size)

    local track = holder:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints(holder)
    track:SetTexture(media .. "RingTrack.tga")

    local halfW = size / 2
    local rightClip = CreateFrame("Frame", nil, holder)
    rightClip:SetSize(halfW, size)
    rightClip:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, 0)
    if rightClip.SetClipsChildren then rightClip:SetClipsChildren(true) end
    local rightArc = rightClip:CreateTexture(nil, "ARTWORK")
    rightArc:SetSize(size, size)
    rightArc:SetPoint("CENTER", holder, "CENTER", 0, 0)
    rightArc:SetTexture(media .. "RingLeftHalf.tga")

    local leftClip = CreateFrame("Frame", nil, holder)
    leftClip:SetSize(halfW, size)
    leftClip:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    if leftClip.SetClipsChildren then leftClip:SetClipsChildren(true) end
    local leftArc = leftClip:CreateTexture(nil, "ARTWORK")
    leftArc:SetSize(size, size)
    leftArc:SetPoint("CENTER", holder, "CENTER", 0, 0)
    leftArc:SetTexture(media .. "RingRightHalf.tga")

    if ringTint then
        rightArc:SetVertexColor(ringTint[1], ringTint[2], ringTint[3])
        leftArc:SetVertexColor(ringTint[1], ringTint[2], ringTint[3])
    end

    local lvText = holder:CreateFontString(nil, "OVERLAY", size >= 80 and "GameFontNormalHuge" or "GameFontNormal")
    lvText:SetPoint("CENTER", holder, "CENTER", 0, size >= 80 and 9 or 6)
    lvText:SetTextColor(0.96, 0.88, 0.72)

    local pctText = holder:CreateFontString(nil, "OVERLAY", size >= 80 and "GameFontHighlight" or "GameFontHighlightSmall")
    pctText:SetPoint("TOP", lvText, "BOTTOM", 0, -2)
    pctText:SetTextColor(0.82, 0.76, 0.64)

    holder.rightArc = rightArc
    holder.leftArc = leftArc
    holder.lvText = lvText
    holder.pctText = pctText

    function holder:SetTint(tint)
        if tint then
            rightArc:SetVertexColor(tint[1], tint[2], tint[3])
            leftArc:SetVertexColor(tint[1], tint[2], tint[3])
        else
            rightArc:SetVertexColor(1, 1, 1)
            leftArc:SetVertexColor(1, 1, 1)
        end
    end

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

-- Native Hoverable Vertical Bar Chart
function Charts.CreateVerticalBarChart(parent, w, h)
    local media = GetMediaPath()
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(w, h)

    local padLeft, padRight, padTop, padBottom = 38, 10, 12, 22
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

    function box:SetData(items, unitSuffix, emptyMsg, isInteger)
        for i = 1, #self.barPool do
            self.barPool[i]:Hide()
            if self.barPool[i].xLbl then self.barPool[i].xLbl:Hide() end
        end
        if not items or #items == 0 then
            self.emptyText:SetText(emptyMsg or L["暂无足够数据"])
            self.emptyText:Show()
            for idx = 1, 3 do self.yLabels[idx]:SetText("") end
            return
        end
        self.emptyText:Hide()

        local maxVal = 0
        for _, it in ipairs(items) do
            if (it.value or 0) > maxVal then
                maxVal = it.value
            end
        end
        if maxVal <= 0 then
            self.emptyText:SetText(emptyMsg or L["暂无足够数据"])
            self.emptyText:Show()
            for idx = 1, 3 do self.yLabels[idx]:SetText("") end
            return
        end
        unitSuffix = unitSuffix or ""
        self.yLabels[1]:SetText("0")
        if isInteger then
            self.yLabels[2]:SetText(string.format("%d%s", math.floor(maxVal * 0.5), unitSuffix))
            self.yLabels[3]:SetText(string.format("%d%s", math.floor(maxVal), unitSuffix))
        else
            self.yLabels[2]:SetText(string.format("%.1f%s", maxVal * 0.5, unitSuffix))
            self.yLabels[3]:SetText(string.format("%.1f%s", maxVal, unitSuffix))
        end

        local count = #items
        local slotW = plotW / math.max(1, count)
        local barW = math.max(8, math.min(26, math.floor(slotW * 0.62)))

        for i, it in ipairs(items) do
            local btn = self.barPool[i]
            if not btn then
                btn = CreateFrame("Button", nil, self)
                btn.tex = btn:CreateTexture(nil, "ARTWORK")
                btn.tex:SetAllPoints(btn)
                btn.tex:SetTexture(media .. "BarGrad.tga")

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
                        GameTooltip:Show()
                    end
                end)
                btn:SetScript("OnLeave", function(s)
                    s.tex:SetAlpha(0.88)
                    if GameTooltip then GameTooltip:Hide() end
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
    end

    return box
end

-- Native Horizontal Gradient Progress Bar Row
function Charts.CreateHorizontalBarRow(parent, w, hasSubline)
    local media = GetMediaPath()
    local h = hasSubline and 42 or 28
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(w, h)

    row.leftText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.leftText:SetPoint("TOPLEFT", 0, -1)
    row.leftText:SetWidth(math.floor(w * 0.64))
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
    row.fill:SetTexture(media .. "BarGrad.tga")

    if hasSubline then
        row.subText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.subText:SetPoint("TOPLEFT", 0, -27)
        row.subText:SetWidth(w)
        row.subText:SetJustifyH("LEFT")
        row.subText:SetWordWrap(false)
        row.subText:SetTextColor(0.58, 0.53, 0.45)
    end

    row:SetScript("OnEnter", function(s)
        s.leftText:SetTextColor(1.0, 0.93, 0.72)
        if GameTooltip and s.tipTitle then
            GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(s.tipTitle, 0.96, 0.80, 0.40)
            for _, ln in ipairs(s.tipLines or {}) do
                GameTooltip:AddLine(ln, 0.88, 0.84, 0.76, true)
            end
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(s)
        s.leftText:SetTextColor(0.94, 0.89, 0.78)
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

-- Clean Mouse-Wheel Scroll Area (zero template dependency, 12.0-safe)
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
