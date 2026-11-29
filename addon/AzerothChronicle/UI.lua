-- Azeroth Chronicle: Pixel-Faithful Dark-Gold Companion UI
-- Matches the approved Azeroth Chronicle prototype mockup:
--   * Sleek dark charcoal & ornate warm-gold frame with top horizontal tabs
--   * Class icon + "Lv.XX 职业" badge
--   * True 0-100% glowing golden circular progress ring (custom anti-aliased TGA)
--   * 3 pill stat rows (本级耗时 / 累计游戏 / 今日净增)
--   * Luminous gradient zone bars (Amber / Teal / Royal Blue) with hover duration tooltip
--   * RPG-icon milestone cards + green sync dot + 记随笔 / 导出复盘 modals
--   * 100% taint-free (zero Blizzard global overwrites, zero protected API calls)

local _, AC = ...

local MEDIA = "Interface\\AddOns\\AzerothChronicle\\Media\\"
local PANEL_W, PANEL_H = 680, 434
local activeTab = "overview"

local ZONE_STYLES = {
    { fill = { 0.88, 0.57, 0.16 }, track = { 0.22, 0.15, 0.06, 0.92 }, border = { 0.68, 0.48, 0.18, 0.65 } }, -- Amber Gold
    { fill = { 0.09, 0.58, 0.55 }, track = { 0.06, 0.18, 0.18, 0.92 }, border = { 0.18, 0.56, 0.54, 0.65 } }, -- Deep Teal
    { fill = { 0.20, 0.39, 0.78 }, track = { 0.08, 0.13, 0.24, 0.92 }, border = { 0.28, 0.45, 0.78, 0.65 } }, -- Royal Blue
}

local MILESTONE_ICONS = {
    level_up    = "Interface\\Icons\\Spell_Holy_BlessedRecovery",
    boss_kill   = "Interface\\Icons\\INV_Sword_04",
    quest_count = "Interface\\Icons\\Achievement_General",
    first_mount = "Interface\\Icons\\Ability_Mount_RidingHorse",
    achievement = "Interface\\Icons\\Achievement_General",
    custom_note = "Interface\\Icons\\INV_Misc_Note_01",
    quest       = "Interface\\Icons\\INV_Misc_Book_09",
}

local function ApplyBox(frame, bg, border, edgeSize)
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

local function AddGoldCorners(parent)
    local len, thick = 12, 2
    local c = { 0.86, 0.68, 0.32, 0.95 }
    local corners = {
        { "TOPLEFT", 0, 0, len, thick }, { "TOPLEFT", 0, 0, thick, len },
        { "TOPRIGHT", 0, 0, len, thick }, { "TOPRIGHT", 0, 0, thick, len },
        { "BOTTOMLEFT", 0, 0, len, thick }, { "BOTTOMLEFT", 0, 0, thick, len },
        { "BOTTOMRIGHT", 0, 0, len, thick }, { "BOTTOMRIGHT", 0, 0, thick, len },
    }
    for _, spec in ipairs(corners) do
        local t = parent:CreateTexture(nil, "OVERLAY")
        t:SetPoint(spec[1], parent, spec[1], spec[2], spec[3])
        t:SetSize(spec[4], spec[5])
        t:SetColorTexture(c[1], c[2], c[3], c[4])
    end
end

local function CreatePillButton(parent, text, w, h, onClick)
    local btn = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    btn:SetSize(w, h)
    ApplyBox(btn, { 0.14, 0.12, 0.10, 0.95 }, { 0.68, 0.54, 0.28, 0.85 }, 1)

    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.label:SetPoint("CENTER", 0, 0)
    btn.label:SetText(text)
    btn.label:SetTextColor(0.92, 0.84, 0.64)

    btn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(0.24, 0.19, 0.12, 1)
        self:SetBackdropBorderColor(0.96, 0.78, 0.36, 1)
        self.label:SetTextColor(1, 0.92, 0.70)
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(0.14, 0.12, 0.10, 0.95)
        self:SetBackdropBorderColor(0.68, 0.54, 0.28, 0.85)
        self.label:SetTextColor(0.92, 0.84, 0.64)
    end)
    btn:SetScript("OnClick", onClick)
    return btn
end

local function CreateCard(parent, w, h)
    local f = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(w, h)
    ApplyBox(f, { 0.085, 0.078, 0.070, 0.92 }, { 0.36, 0.30, 0.21, 0.78 }, 1)
    return f
end

local function FormatSignedMoney(copper)
    copper = math.floor(copper or 0)
    if copper > 0 then
        return "+" .. AC.FormatMoney(copper)
    end
    return AC.FormatMoney(copper)
end

-- ============================================================================
-- True 0-100% Glowing Golden Circular Progress Ring (ClipsChildren + SetRotation)
-- ============================================================================

local function CreateCircularProgressRing(parent, size)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(size, size)

    local track = holder:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints(holder)
    track:SetTexture(MEDIA .. "RingTrack.tga")

    local halfW = size / 2

    -- Right half clip box: holds RingLeftHalf.tga rotated clockwise (0..-180 deg) for 0..50%
    local rightClip = CreateFrame("Frame", nil, holder)
    rightClip:SetSize(halfW, size)
    rightClip:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, 0)
    if rightClip.SetClipsChildren then
        rightClip:SetClipsChildren(true)
    end
    local rightArc = rightClip:CreateTexture(nil, "ARTWORK")
    rightArc:SetSize(size, size)
    rightArc:SetPoint("CENTER", holder, "CENTER", 0, 0)
    rightArc:SetTexture(MEDIA .. "RingLeftHalf.tga")

    -- Left half clip box: holds RingRightHalf.tga rotated clockwise (0..-180 deg) for 50..100%
    local leftClip = CreateFrame("Frame", nil, holder)
    leftClip:SetSize(halfW, size)
    leftClip:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    if leftClip.SetClipsChildren then
        leftClip:SetClipsChildren(true)
    end
    local leftArc = leftClip:CreateTexture(nil, "ARTWORK")
    leftArc:SetSize(size, size)
    leftArc:SetPoint("CENTER", holder, "CENTER", 0, 0)
    leftArc:SetTexture(MEDIA .. "RingRightHalf.tga")

    -- Center labels ("Lv.42" + "(64%)")
    local lvText = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    lvText:SetPoint("CENTER", holder, "CENTER", 0, 10)
    lvText:SetTextColor(0.95, 0.87, 0.70)

    local pctText = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    pctText:SetPoint("TOP", lvText, "BOTTOM", 0, -4)
    pctText:SetTextColor(0.84, 0.78, 0.66)

    function holder:SetProgress(levelNum, pct)
        pct = math.max(0, math.min(100, pct or 0))
        lvText:SetText(string.format("Lv.%d", levelNum or 1))
        pctText:SetText(string.format("(%d%%)", math.floor(pct)))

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

-- ============================================================================
-- Modals: Quick Note Dialog & Export Recap Dialog
-- ============================================================================

local function ShowNoteDialog()
    if not AC.noteDialog then
        local d = CreateFrame("Frame", "AzerothChronicleNoteDialog", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(410, 128)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 70)
        d:SetFrameStrata("DIALOG")
        d:EnableMouse(true)
        ApplyBox(d, { 0.095, 0.086, 0.075, 0.98 }, { 0.76, 0.60, 0.30, 0.95 }, 1)
        AddGoldCorners(d)

        local title = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", d, "TOPLEFT", 16, -14)
        title:SetText("|cFFF0CB78记录成长随笔|r")

        local eb = CreateFrame("EditBox", nil, d, BackdropTemplateMixin and "BackdropTemplate" or nil)
        eb:SetSize(378, 32)
        eb:SetPoint("TOPLEFT", d, "TOPLEFT", 16, -42)
        eb:SetAutoFocus(true)
        eb:SetFontObject("GameFontHighlight")
        eb:SetTextInsets(10, 10, 4, 4)
        eb:SetMaxLetters(140)
        ApplyBox(eb, { 0.05, 0.045, 0.04, 1 }, { 0.50, 0.40, 0.24, 0.85 }, 1)

        local function Submit()
            local txt = (eb:GetText() or ""):match("^%s*(.-)%s*$")
            if txt ~= "" then
                AC.AddMilestone("custom_note", txt, { author = "player" }, false)
                AC.Print("已记入成长随笔：|cFFFFE8A3" .. txt .. "|r")
            end
            eb:SetText("")
            d:Hide()
        end

        eb:SetScript("OnEnterPressed", Submit)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)

        local saveBtn = CreatePillButton(d, "保存随笔", 84, 24, Submit)
        saveBtn:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -16, 14)

        local cancelBtn = CreatePillButton(d, "取消", 62, 24, function() d:Hide() end)
        cancelBtn:SetPoint("RIGHT", saveBtn, "LEFT", -8, 0)

        d.editBox = eb
        AC.noteDialog = d
    end
    AC.noteDialog.editBox:SetText("")
    AC.noteDialog:Show()
    AC.noteDialog.editBox:SetFocus()
end

local function BuildRecapText()
    if not AC.db then
        return "暂无数据"
    end
    local s = AC.db.summary
    local ses = AC.state.session or {}
    local lv = UnitLevel("player") or s.currentLevel or 1
    local lines = {
        string.format("# 艾泽拉斯行纪复盘 · %s (Lv.%d %s)", AC.db.meta.name or "", lv, AC.db.meta.className or ""),
        string.format("- 本级已耗时：%s | 累计游戏：%s", AC.FormatDuration(s.levelPlayedSec), AC.FormatDuration(s.totalPlayedSec)),
        string.format("- 本次冒险：有效 %s（挂机 %s）| 击杀 %d | 阵亡 %d | 任务 %d | 金币 %s",
            AC.FormatDuration(ses.activeSeconds or 0),
            AC.FormatDuration(ses.afkSeconds or 0),
            AC.state.sessionKills or 0,
            AC.state.sessionDeaths or 0,
            AC.state.sessionQuests or 0,
            FormatSignedMoney(AC.state.sessionGoldDelta or 0)
        ),
    }
    local zList = {}
    for zn, sec in pairs(s.levelZoneSeconds or {}) do
        table.insert(zList, { name = zn, sec = sec })
    end
    table.sort(zList, function(a, b) return a.sec > b.sec end)
    if #zList > 0 then
        local zParts = {}
        for i = 1, math.min(3, #zList) do
            table.insert(zParts, string.format("%s %s", zList[i].name, AC.FormatDuration(zList[i].sec)))
        end
        table.insert(lines, "- 本级主要足迹：" .. table.concat(zParts, " / "))
    end
    if #AC.db.milestones > 0 then
        table.insert(lines, "- 最近里程碑：")
        for i = #AC.db.milestones, math.max(1, #AC.db.milestones - 2), -1 do
            local m = AC.db.milestones[i]
            table.insert(lines, string.format("  * [Lv.%d] %s", m.level or lv, m.title or ""))
        end
    end
    table.insert(lines, "（提示：下线或输入 /reload 后，本地伴侣 Web 端与 AI 史官将自动同步完整记录）")
    return table.concat(lines, "\n")
end

local function ShowExportRecapDialog()
    if not AC.exportDialog then
        local d = CreateFrame("Frame", "AzerothChronicleExportDialog", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(480, 236)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
        d:SetFrameStrata("DIALOG")
        d:EnableMouse(true)
        ApplyBox(d, { 0.095, 0.086, 0.075, 0.98 }, { 0.76, 0.60, 0.30, 0.95 }, 1)
        AddGoldCorners(d)

        local title = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", d, "TOPLEFT", 16, -14)
        title:SetText("|cFFF0CB78导出本场冒险复盘（Ctrl/Cmd+C 复制）|r")

        local box = CreateFrame("Frame", nil, d, BackdropTemplateMixin and "BackdropTemplate" or nil)
        box:SetPoint("TOPLEFT", d, "TOPLEFT", 16, -40)
        box:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -16, 46)
        ApplyBox(box, { 0.05, 0.045, 0.04, 1 }, { 0.42, 0.34, 0.22, 0.8 }, 1)

        local eb = CreateFrame("EditBox", nil, box)
        eb:SetMultiLine(true)
        eb:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -8)
        eb:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -8, 8)
        eb:SetFontObject("GameFontHighlightSmall")
        eb:SetAutoFocus(false)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)

        local closeBtn = CreatePillButton(d, "关闭", 74, 24, function() d:Hide() end)
        closeBtn:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -16, 12)

        d.editBox = eb
        AC.exportDialog = d
    end
    local text = BuildRecapText()
    AC.exportDialog.editBox:SetText(text)
    AC.exportDialog:Show()
    AC.exportDialog.editBox:SetFocus()
    AC.exportDialog.editBox:HighlightText()
end

-- ============================================================================
-- Minimap Floating Companion Button (Draggable)
-- ============================================================================

local function UpdateMinimapButtonPosition(btn)
    local angle = math.rad((AzerothChronicleDB and AzerothChronicleDB.settings
        and AzerothChronicleDB.settings.minimapAngle) or 220)
    local radius = 80
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

function AC.BuildMinimapButton()
    if AC.minimapBtn or not Minimap then
        return
    end
    local btn = CreateFrame("Button", "AzerothChronicleMinimapBtn", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    btn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            local deg = math.deg(math.atan2(cy - my, cx - mx))
            if AzerothChronicleDB and AzerothChronicleDB.settings then
                AzerothChronicleDB.settings.minimapAngle = deg
            end
            UpdateMinimapButtonPosition(self)
        end)
    end)

    btn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    btn:SetScript("OnClick", function(_, mouseBtn)
        if mouseBtn == "RightButton" then
            ShowNoteDialog()
        else
            AC.ToggleUI()
        end
    end)

    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("|cFFF0CB7EAzeroth Chronicle · 艾泽拉斯行纪|r")
        if AC.db and AC.db.summary then
            local s = AC.db.summary
            GameTooltip:AddDoubleLine("本级耗时：", AC.FormatDuration(s.levelPlayedSec), 0.78, 0.75, 0.70, 1, 0.85, 0.45)
            GameTooltip:AddDoubleLine("本场击杀 / 任务：",
                string.format("%d / %d", AC.state.sessionKills or 0, AC.state.sessionQuests or 0),
                0.78, 0.75, 0.70, 0.95, 0.93, 0.88)
            GameTooltip:AddDoubleLine("今日净增：", FormatSignedMoney(AC.state.sessionGoldDelta or 0),
                0.78, 0.75, 0.70, 0.4, 0.92, 0.55)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cFF9CA3AF左键：打开伴侣面板  |  右键：记随笔  |  拖动：移动图标|r")
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    UpdateMinimapButtonPosition(btn)
    AC.minimapBtn = btn
end

-- ============================================================================
-- Main Companion Window (1:1 Prototype Layout)
-- ============================================================================

local function CreateTopTab(parent, label, key, xOffset)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(88, 38)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", xOffset, -38)

    btn.text = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    btn.text:SetPoint("CENTER", 0, 1)
    btn.text:SetText(label)

    btn.underline = btn:CreateTexture(nil, "OVERLAY")
    btn.underline:SetHeight(2)
    btn.underline:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 6, 0)
    btn.underline:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -6, 0)
    btn.underline:SetColorTexture(0.95, 0.76, 0.30, 1)
    btn.underline:Hide()

    btn:SetScript("OnClick", function()
        activeTab = key
        AC.RefreshUI()
    end)
    btn:SetScript("OnEnter", function(self)
        if activeTab ~= key then
            self.text:SetTextColor(0.95, 0.88, 0.72)
        end
    end)
    btn:SetScript("OnLeave", function(self)
        if activeTab ~= key then
            self.text:SetTextColor(0.72, 0.68, 0.60)
        end
    end)
    return btn
end

function AC.BuildUI()
    if AC.uiFrame then
        return AC.uiFrame
    end

    local f = CreateFrame("Frame", "AzerothChronicleMainFrame", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(PANEL_W, PANEL_H)
    if AC.charDB and AC.charDB.uiPos then
        local p = AC.charDB.uiPos
        f:SetPoint(p.point or "CENTER", UIParent, p.relPoint or "CENTER", p.x or 0, p.y or 0)
    else
        f:SetPoint("CENTER")
    end
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        if AC.charDB then
            AC.charDB.uiPos = { point = point, relPoint = relPoint, x = x, y = y }
        end
    end)
    f:SetClampedToScreen(true)
    f:SetFrameStrata("DIALOG")
    f:Hide()

    -- Outer ornate dark-charcoal & warm-bronze frame
    ApplyBox(f, { 0.095, 0.088, 0.078, 0.96 }, { 0.62, 0.50, 0.30, 0.92 }, 2)
    AddGoldCorners(f)

    -- 1. Top Title Bar (36px)
    local titleBar = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    titleBar:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
    titleBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    titleBar:SetHeight(34)
    ApplyBox(titleBar, { 0.14, 0.115, 0.092, 0.98 }, { 0.45, 0.36, 0.22, 0.80 }, 1)

    local title = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("CENTER", titleBar, "CENTER", 0, 0)
    title:SetText("|cFFF0CB7EAzeroth Chronicle|r")

    -- Compact dark-crimson square close button (matches mockup top-right X)
    local closeBtn = CreateFrame("Button", nil, titleBar, BackdropTemplateMixin and "BackdropTemplate" or nil)
    closeBtn:SetSize(24, 24)
    closeBtn:SetPoint("RIGHT", titleBar, "RIGHT", -6, 0)
    ApplyBox(closeBtn, { 0.42, 0.12, 0.10, 0.95 }, { 0.72, 0.52, 0.28, 0.90 }, 1)
    local xTxt = closeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    xTxt:SetPoint("CENTER", 0, 1)
    xTxt:SetText("×")
    xTxt:SetTextColor(0.98, 0.88, 0.76)
    closeBtn:SetScript("OnEnter", function(self) self:SetBackdropColor(0.60, 0.16, 0.12, 1) end)
    closeBtn:SetScript("OnLeave", function(self) self:SetBackdropColor(0.42, 0.12, 0.10, 0.95) end)
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    -- 2. Sub-Header Nav Bar (Class Icon + Lv.XX 职业 | 4 Horizontal Tabs)
    local classBox = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    classBox:SetSize(28, 28)
    classBox:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -43)
    ApplyBox(classBox, { 0.06, 0.055, 0.05, 1 }, { 0.58, 0.46, 0.26, 0.85 }, 1)

    f.classIcon = classBox:CreateTexture(nil, "ARTWORK")
    f.classIcon:SetPoint("TOPLEFT", classBox, "TOPLEFT", 2, -2)
    f.classIcon:SetPoint("BOTTOMRIGHT", classBox, "BOTTOMRIGHT", -2, 2)

    f.charBadge = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.charBadge:SetPoint("LEFT", classBox, "RIGHT", 10, 0)
    f.charBadge:SetTextColor(0.92, 0.86, 0.74)

    f.tabs = {
        overview = CreateTopTab(f, "总览", "overview", 232),
        levels   = CreateTopTab(f, "升级记录", "levels", 334),
        zones    = CreateTopTab(f, "地图足迹", "zones", 436),
        session  = CreateTopTab(f, "本次冒险", "session", 538),
    }

    local navLine = f:CreateTexture(nil, "ARTWORK")
    navLine:SetHeight(1)
    navLine:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -77)
    navLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -77)
    navLine:SetColorTexture(0.42, 0.35, 0.24, 0.75)

    -- 3. Content Body (648 x 304)
    f.content = CreateFrame("Frame", nil, f)
    f.content:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -88)
    f.content:SetSize(648, 300)

    -- 3A. Overview Left Card (264 x 300)
    f.overviewLeft = CreateCard(f.content, 264, 300)
    f.overviewLeft:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, 0)

    f.ring = CreateCircularProgressRing(f.overviewLeft, 152)
    f.ring:SetPoint("TOP", f.overviewLeft, "TOP", 0, -16)

    f.statRows = {}
    local statLabels = { "本级耗时", "累计游戏", "今日净增" }
    for i, lbl in ipairs(statLabels) do
        local pill = CreateFrame("Frame", nil, f.overviewLeft, BackdropTemplateMixin and "BackdropTemplate" or nil)
        pill:SetSize(218, 28)
        pill:SetPoint("TOP", f.ring, "BOTTOM", 0, -10 - (i - 1) * 35)
        ApplyBox(pill, { 0.115, 0.108, 0.098, 0.92 }, { 0.34, 0.29, 0.21, 0.70 }, 1)

        local k = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        k:SetPoint("LEFT", pill, "LEFT", 14, 0)
        k:SetTextColor(0.76, 0.72, 0.65)
        k:SetText(lbl)

        local v = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        v:SetPoint("RIGHT", pill, "RIGHT", -14, 0)
        v:SetTextColor(0.95, 0.91, 0.82)

        f.statRows[i] = v
    end

    -- 3B. Overview Right-Top Card: 本级地图停留 (370 x 144)
    f.overviewZones = CreateCard(f.content, 370, 144)
    f.overviewZones:SetPoint("TOPLEFT", f.content, "TOPLEFT", 278, 0)

    local zTitle = f.overviewZones:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    zTitle:SetPoint("TOPLEFT", f.overviewZones, "TOPLEFT", 14, -12)
    zTitle:SetTextColor(0.92, 0.85, 0.70)
    zTitle:SetText("本级地图停留")

    f.zoneBars = {}
    for i = 1, 3 do
        local st = ZONE_STYLES[i]
        local track = CreateFrame("Frame", nil, f.overviewZones, BackdropTemplateMixin and "BackdropTemplate" or nil)
        track:SetSize(342, 26)
        track:SetPoint("TOPLEFT", f.overviewZones, "TOPLEFT", 14, -38 - (i - 1) * 33)
        ApplyBox(track, st.track, st.border, 1)
        track:EnableMouse(true)

        local bar = CreateFrame("StatusBar", nil, track)
        bar:SetPoint("TOPLEFT", track, "TOPLEFT", 1, -1)
        bar:SetPoint("BOTTOMRIGHT", track, "BOTTOMRIGHT", -1, 1)
        bar:SetStatusBarTexture(MEDIA .. "BarGrad.tga")
        bar:SetStatusBarColor(st.fill[1], st.fill[2], st.fill[3], 0.94)
        bar:SetMinMaxValues(0, 100)

        local nameTxt = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        nameTxt:SetPoint("LEFT", bar, "LEFT", 10, 0)
        nameTxt:SetTextColor(0.97, 0.94, 0.88)

        local pctTxt = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        pctTxt:SetPoint("RIGHT", bar, "RIGHT", -10, 0)
        pctTxt:SetTextColor(0.95, 0.92, 0.85)

        local slot = { box = track, bar = bar, name = nameTxt, pct = pctTxt, tipText = nil }
        track:SetScript("OnEnter", function(self)
            if slot.tipText and GameTooltip then
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(slot.tipText)
                GameTooltip:Show()
            end
        end)
        track:SetScript("OnLeave", function()
            if GameTooltip then GameTooltip:Hide() end
        end)
        f.zoneBars[i] = slot
    end

    f.zoneEmptyHint = f.overviewZones:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.zoneEmptyHint:SetPoint("CENTER", f.overviewZones, "CENTER", 0, -10)
    f.zoneEmptyHint:SetTextColor(0.62, 0.58, 0.52)
    f.zoneEmptyHint:SetText("每 15 秒自动统计本级地图停留（自动剔除挂机）")
    f.zoneEmptyHint:Hide()

    -- 3C. Overview Right-Bottom Card: 成长里程碑 (370 x 144)
    f.overviewMilestones = CreateCard(f.content, 370, 144)
    f.overviewMilestones:SetPoint("TOPLEFT", f.content, "TOPLEFT", 278, -156)

    local mTitle = f.overviewMilestones:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    mTitle:SetPoint("TOPLEFT", f.overviewMilestones, "TOPLEFT", 14, -12)
    mTitle:SetTextColor(0.92, 0.85, 0.70)
    mTitle:SetText("成长里程碑")

    f.milestoneRows = {}
    for i = 1, 3 do
        local row = CreateFrame("Frame", nil, f.overviewMilestones, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(342, 28)
        row:SetPoint("TOPLEFT", f.overviewMilestones, "TOPLEFT", 14, -38 - (i - 1) * 33)
        ApplyBox(row, { 0.11, 0.10, 0.09, 0.90 }, { 0.34, 0.28, 0.20, 0.65 }, 1)

        local iconFrame = CreateFrame("Frame", nil, row, BackdropTemplateMixin and "BackdropTemplate" or nil)
        iconFrame:SetSize(22, 22)
        iconFrame:SetPoint("LEFT", row, "LEFT", 5, 0)
        ApplyBox(iconFrame, { 0.05, 0.05, 0.05, 1 }, { 0.60, 0.48, 0.26, 0.85 }, 1)

        local icon = iconFrame:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", iconFrame, "TOPLEFT", 1, -1)
        icon:SetPoint("BOTTOMRIGHT", iconFrame, "BOTTOMRIGHT", -1, 1)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        local txt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        txt:SetPoint("LEFT", iconFrame, "RIGHT", 9, 0)
        txt:SetPoint("RIGHT", row, "RIGHT", -10, 0)
        txt:SetJustifyH("LEFT")
        txt:SetWordWrap(false)
        txt:SetTextColor(0.92, 0.88, 0.78)

        f.milestoneRows[i] = { row = row, icon = icon, text = txt }
    end

    f.milestoneEmptyHint = f.overviewMilestones:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.milestoneEmptyHint:SetPoint("CENTER", f.overviewMilestones, "CENTER", 0, -10)
    f.milestoneEmptyHint:SetTextColor(0.62, 0.58, 0.52)
    f.milestoneEmptyHint:SetText("点击下方「记随笔」或升级/击败首领后自动留档")
    f.milestoneEmptyHint:Hide()

    -- 3D. Secondary Tabs Card (升级记录 / 地图足迹 / 本次冒险)
    f.listCard = CreateCard(f.content, 648, 300)
    f.listCard:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, 0)

    f.listTitle = f.listCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.listTitle:SetPoint("TOPLEFT", f.listCard, "TOPLEFT", 16, -14)
    f.listTitle:SetTextColor(0.95, 0.82, 0.50)

    local listLine = f.listCard:CreateTexture(nil, "ARTWORK")
    listLine:SetHeight(1)
    listLine:SetPoint("TOPLEFT", f.listCard, "TOPLEFT", 14, -36)
    listLine:SetPoint("TOPRIGHT", f.listCard, "TOPRIGHT", -14, -36)
    listLine:SetColorTexture(0.38, 0.31, 0.22, 0.65)

    f.listBody = f.listCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.listBody:SetPoint("TOPLEFT", f.listCard, "TOPLEFT", 16, -48)
    f.listBody:SetWidth(616)
    f.listBody:SetJustifyH("LEFT")
    f.listBody:SetSpacing(8)
    f.listBody:SetTextColor(0.90, 0.86, 0.78)
    f.listCard:Hide()

    -- 4. Footer Bar (Green Dot + Status | 记随笔 + 导出复盘)
    local dot = f:CreateTexture(nil, "ARTWORK")
    dot:SetSize(13, 13)
    dot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 16)
    dot:SetTexture(MEDIA .. "DotGreen.tga")

    f.footer = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.footer:SetPoint("LEFT", dot, "RIGHT", 6, 0)
    f.footer:SetTextColor(0.76, 0.72, 0.65)
    f.footer:SetText("本地数据就绪 · 下线自动同步")

    local exportBtn = CreatePillButton(f, "导出复盘", 82, 24, ShowExportRecapDialog)
    exportBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 11)

    local noteBtn = CreatePillButton(f, "记随笔", 70, 24, ShowNoteDialog)
    noteBtn:SetPoint("RIGHT", exportBtn, "LEFT", -8, 0)

    local hudBtn = CreatePillButton(f, "切换HUD", 76, 24, function()
        if AC.CycleHUDMode then
            AC.CycleHUDMode(false)
        end
    end)
    hudBtn:SetPoint("RIGHT", noteBtn, "LEFT", -8, 0)

    AC.uiFrame = f
    return f
end

function AC.RefreshUI()
    if not AC.uiFrame or not AC.db then
        return
    end
    local f = AC.uiFrame
    local s = AC.db.summary
    local lv = UnitLevel("player") or s.currentLevel or 1
    local xp = UnitXP("player") or 0
    local xpMax = math.max(1, UnitXPMax("player") or 1)
    local pct = math.floor((xp / xpMax) * 100)

    -- Update class icon from Blizzard's native class atlas coordinates
    local classToken = AC.db.meta.classToken or ""
    if CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classToken] then
        local c = CLASS_ICON_TCOORDS[classToken]
        f.classIcon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        f.classIcon:SetTexCoord(c[1] + 0.02, c[2] - 0.02, c[3] + 0.02, c[4] - 0.02)
    else
        f.classIcon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
        f.classIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end

    f.charBadge:SetText(string.format("Lv.%d %s", lv, AC.db.meta.className or ""))

    for key, btn in pairs(f.tabs) do
        if key == activeTab then
            btn.text:SetTextColor(0.96, 0.80, 0.36)
            btn.underline:Show()
        else
            btn.text:SetTextColor(0.72, 0.68, 0.60)
            btn.underline:Hide()
        end
    end

    local isOv = (activeTab == "overview")
    f.overviewLeft:SetShown(isOv)
    f.overviewZones:SetShown(isOv)
    f.overviewMilestones:SetShown(isOv)
    f.listCard:SetShown(not isOv)

    if isOv then
        f.ring:SetProgress(lv, pct)
        f.statRows[1]:SetText(AC.FormatDuration(s.levelPlayedSec))
        f.statRows[2]:SetText(AC.FormatDuration(s.totalPlayedSec))
        f.statRows[3]:SetText(FormatSignedMoney(AC.state.sessionGoldDelta))

        -- Top 3 zones for current level
        local zList = {}
        local totalZ = 0
        for zName, sec in pairs(s.levelZoneSeconds or {}) do
            table.insert(zList, { name = zName, sec = sec })
            totalZ = totalZ + sec
        end
        table.sort(zList, function(a, b) return a.sec > b.sec end)

        f.zoneEmptyHint:SetShown(#zList == 0)
        for i = 1, 3 do
            local slot = f.zoneBars[i]
            local item = zList[i]
            if item and totalZ > 0 then
                local share = math.max(1, math.floor((item.sec / totalZ) * 100 + 0.5))
                slot.box:Show()
                slot.bar:SetValue(share)
                slot.name:SetText(item.name)
                slot.pct:SetText(string.format("%d%%", share))
                slot.tipText = string.format("%s · 本级停留 %s (%d%%)", item.name, AC.FormatDuration(item.sec), share)
            else
                slot.box:Hide()
                slot.tipText = nil
            end
        end

        -- Latest 3 milestones
        local totalM = #AC.db.milestones
        f.milestoneEmptyHint:SetShown(totalM == 0)
        for i = 1, 3 do
            local slot = f.milestoneRows[i]
            local mIdx = totalM - (i - 1)
            local m = (mIdx >= 1) and AC.db.milestones[mIdx] or nil
            if m then
                slot.row:Show()
                slot.icon:SetTexture(MILESTONE_ICONS[m.type] or MILESTONE_ICONS.custom_note)
                slot.text:SetText(m.title or "")
            else
                slot.row:Hide()
            end
        end
    elseif activeTab == "levels" then
        f.listTitle:SetText("升级记录（最近 11 级）")
        local lines = {}
        local n = #AC.db.levelHistory
        for i = n, math.max(1, n - 10), -1 do
            local rec = AC.db.levelHistory[i]
            table.insert(lines, string.format(
                "|cFFF0CB7ELv.%-2d|r   %s   ·   耗时 %-8s   ·   %s  (%s)",
                rec.level, date("%m-%d %H:%M", rec.reachedAt or 0),
                AC.FormatDuration(rec.levelPlayedSec), rec.zone or "", rec.triggerSource or ""
            ))
        end
        f.listBody:SetText(#lines > 0 and table.concat(lines, "\n") or "尚无升级记录，下一次升级时将自动留档。")
    elseif activeTab == "zones" then
        f.listTitle:SetText("地图足迹停留排行（累计有效时长）")
        local agg = {}
        for _, zs in ipairs(AC.db.zoneSessions) do
            agg[zs.zone] = (agg[zs.zone] or 0) + (zs.activeSeconds or 0)
        end
        if AC.state.currentZone then
            local cz = AC.state.currentZone
            agg[cz.zone] = (agg[cz.zone] or 0) + (cz.activeSeconds or 0)
        end
        local arr = {}
        for z, sec in pairs(agg) do
            table.insert(arr, { zone = z, sec = sec })
        end
        table.sort(arr, function(a, b) return a.sec > b.sec end)
        local lines = {}
        for i = 1, math.min(11, #arr) do
            table.insert(lines, string.format("|cFFF0CB7E%2d.|r  %-18s   %s", i, arr[i].zone, AC.FormatDuration(arr[i].sec)))
        end
        f.listBody:SetText(#lines > 0 and table.concat(lines, "\n") or "继续探索艾泽拉斯，每 15 秒自动记录有效停留时长。")
    elseif activeTab == "session" then
        f.listTitle:SetText("本次冒险小结")
        local ses = AC.state.session or {}
        f.listBody:SetText(table.concat({
            "本次有效冒险时长：  " .. AC.FormatDuration(ses.activeSeconds or 0),
            "本次挂机 (AFK) 时长：" .. AC.FormatDuration(ses.afkSeconds or 0),
            "本次获取经验：      " .. tostring(AC.state.sessionXpGained or 0),
            "本次完成任务：      " .. tostring(AC.state.sessionQuests or 0),
            "本次击杀怪物：      " .. tostring(AC.state.sessionKills or 0),
            "本次阵亡次数：      " .. tostring(AC.state.sessionDeaths or 0),
            "本次金币净变动：    " .. FormatSignedMoney(AC.state.sessionGoldDelta or 0),
            "累计完成任务 / 击杀：" .. string.format("%d / %d", s.totalQuests or 0, s.totalKills or 0),
            "",
            "|cFF9CA3AF提示：输入 /reload 或下线落盘后，本地 Web 看板与 AI 史官将同步本次完整记录。|r",
        }, "\n"))
    end
end

function AC.ToggleUI()
    local f = AC.BuildUI()
    if f:IsShown() then
        f:Hide()
    else
        AC.RefreshUI()
        f:Show()
    end
end

function AC.ShowLevelUpToast(newLevel, prevDurationSec, zone, trigger)
    if not AC.toastFrame then
        local t = CreateFrame("Frame", "AzerothChronicleToast", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        t:SetSize(360, 86)
        t:SetPoint("TOP", UIParent, "TOP", 0, -120)
        t:SetFrameStrata("DIALOG")
        ApplyBox(t, { 0.095, 0.088, 0.078, 0.96 }, { 0.86, 0.68, 0.32, 0.95 }, 2)
        AddGoldCorners(t)

        t.title = t:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        t.title:SetPoint("TOP", t, "TOP", 0, -16)
        t.body = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t.body:SetPoint("TOP", t.title, "BOTTOM", 0, -10)
        t:Hide()
        AC.toastFrame = t
    end
    AC.toastFrame.title:SetText(string.format("|cFFF0CB7E成长里程碑：恭喜晋升 Lv.%d|r", newLevel))
    AC.toastFrame.body:SetText(string.format("上一级耗时 %s · %s · %s",
        AC.FormatDuration(prevDurationSec), zone or "", trigger or ""))
    AC.toastFrame:Show()
    C_Timer.After(8, function()
        if AC.toastFrame then
            AC.toastFrame:Hide()
        end
    end)
end

AC.RegisterEvent("PLAYER_LOGIN", function()
    AC.BuildMinimapButton()
end)
