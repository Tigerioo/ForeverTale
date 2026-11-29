-- Azeroth Chronicle: 1:1 Dark-Gold Companion Main Panel (v0.3.0)
-- 5 views: 总览 (Circular Ring Prototype) / 升级记录 / 地图足迹 / 宿敌画像 / 本次冒险

local _, AC = ...

local MEDIA = "Interface\\AddOns\\AzerothChronicle\\Media\\"
local PANEL_W, PANEL_H = 716, 440
local activeTab = "overview"

local ZONE_STYLES = {
    { fill = { 0.88, 0.57, 0.16 }, track = { 0.22, 0.15, 0.06, 0.92 }, border = { 0.68, 0.48, 0.18, 0.65 } },
    { fill = { 0.09, 0.58, 0.55 }, track = { 0.06, 0.18, 0.18, 0.92 }, border = { 0.18, 0.56, 0.54, 0.65 } },
    { fill = { 0.20, 0.39, 0.78 }, track = { 0.08, 0.13, 0.24, 0.92 }, border = { 0.28, 0.45, 0.78, 0.65 } },
}

local MILESTONE_ICONS = {
    level_up           = "Interface\\Icons\\Spell_Holy_BlessedRecovery",
    boss_kill          = "Interface\\Icons\\INV_Sword_04",
    nemesis_revenge    = "Interface\\Icons\\INV_Sword_04",
    quest_count        = "Interface\\Icons\\Achievement_General",
    flight_count       = "Interface\\Icons\\Ability_Mount_Gryphon_01",
    heritage_explore   = "Interface\\Icons\\INV_Misc_Map_01",
    heritage_challenge = "Interface\\Icons\\Achievement_General",
    wealth             = "Interface\\Icons\\INV_Misc_Coin_02",
    gear_breakthrough  = "Interface\\Icons\\INV_Chest_Plate06",
    first_mount        = "Interface\\Icons\\Ability_Mount_RidingHorse",
    achievement        = "Interface\\Icons\\Achievement_General",
    custom_note        = "Interface\\Icons\\INV_Misc_Note_01",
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

local function CreateCircularProgressRing(parent, size)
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

AC.OpenQuickNoteDialog = ShowNoteDialog

local function BuildRecapText()
    if not AC.db then
        return "暂无数据"
    end
    local s = AC.db.summary
    local ses = AC.state.session or {}
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), s.currentLevel or 1)
    local totalPlayed, levelPlayed = AC.GetLivePlayedSeconds()
    local profile = AC.ComputeAdventurerProfile()
    local lines = {
        string.format("# 艾泽拉斯行纪复盘 · %s (Lv.%d %s)", AC.db.meta.name or "", lv, AC.db.meta.className or ""),
        string.format("- 冒险画像：%s", profile.title),
        string.format("- 本级耗时：%s | 累计游戏：%s", AC.FormatDuration(levelPlayed), AC.FormatDuration(totalPlayed)),
        string.format("- 本次冒险：有效 %s（挂机 %s）| 经验击杀 %d | 阵亡 %d | 任务 %d | 金币 %s",
            AC.FormatDuration(ses.activeSeconds or 0),
            AC.FormatDuration(ses.afkSeconds or 0),
            AC.state.sessionKills or 0,
            AC.state.sessionDeaths or 0,
            AC.state.sessionQuests or 0,
            AC.FormatSignedMoney(AC.state.sessionGoldDelta or 0)
        ),
    }
    local topZone, topPct = AC.GetTopZoneForMap(s.levelZoneSeconds)
    if topPct > 0 then
        table.insert(lines, string.format("- 本级主战场：%s (%d%%)", topZone, topPct))
    end
    local nem = AC.GetNemesisLeaderboard(1)
    if nem[1] then
        table.insert(lines, string.format("- 最大宿敌：%s（击杀你 %d 次 / 已反杀 %d 次）",
            nem[1].name, nem[1].deaths, nem[1].revenge))
    end
    if #AC.db.milestones > 0 then
        table.insert(lines, "- 最近里程碑：")
        for i = #AC.db.milestones, math.max(1, #AC.db.milestones - 2), -1 do
            local m = AC.db.milestones[i]
            table.insert(lines, string.format("  * [Lv.%d] %s", m.level or lv, m.title or ""))
        end
    end
    return table.concat(lines, "\n")
end

local function ShowExportRecapDialog()
    if not AC.exportDialog then
        local d = CreateFrame("Frame", "AzerothChronicleExportDialog", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(480, 248)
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
    AC.exportDialog.editBox:SetText(BuildRecapText())
    AC.exportDialog:Show()
    AC.exportDialog.editBox:SetFocus()
    AC.exportDialog.editBox:HighlightText()
end

-- ============================================================================
-- Minimap Floating Companion Button (Draggable)
-- ============================================================================

local function UpdateMinimapButtonPosition(btn)
    local angle = math.rad(AC.GetSetting("minimapAngle") or 220)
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
            AC.SetSetting("minimapAngle", math.deg(math.atan2(cy - my, cx - mx)))
            UpdateMinimapButtonPosition(self)
        end)
    end)
    btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    btn:SetScript("OnClick", function(_, mouseBtn)
        if mouseBtn == "RightButton" then ShowNoteDialog() else AC.ToggleUI() end
    end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("|cFFF0CB7EAzeroth Chronicle · 艾泽拉斯行纪|r")
        if AC.db then
            local _, levelPlayed = AC.GetLivePlayedSeconds()
            GameTooltip:AddDoubleLine("本级耗时：", AC.FormatDuration(levelPlayed), 0.78, 0.75, 0.70, 1, 0.85, 0.45)
            GameTooltip:AddDoubleLine("经验击杀 / 任务：",
                string.format("%d / %d", AC.state.sessionKills or 0, AC.state.sessionQuests or 0),
                0.78, 0.75, 0.70, 0.95, 0.93, 0.88)
            GameTooltip:AddDoubleLine("今日净增：", AC.FormatSignedMoney(AC.state.sessionGoldDelta or 0),
                0.78, 0.75, 0.70, 0.4, 0.92, 0.55)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cFF9CA3AF左键：打开伴侣面板  |  右键：记随笔  |  拖动：移动图标|r")
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    UpdateMinimapButtonPosition(btn)
    AC.minimapBtn = btn
end

-- ============================================================================
-- Main Companion Window (5 Tabs)
-- ============================================================================

local function CreateTopTab(parent, label, key, xOffset)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(74, 38)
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
        if activeTab ~= key then self.text:SetTextColor(0.95, 0.88, 0.72) end
    end)
    btn:SetScript("OnLeave", function(self)
        if activeTab ~= key then self.text:SetTextColor(0.72, 0.68, 0.60) end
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

    ApplyBox(f, { 0.095, 0.088, 0.078, 0.96 }, { 0.62, 0.50, 0.30, 0.92 }, 2)
    AddGoldCorners(f)

    -- 1. Top Title Bar
    local titleBar = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    titleBar:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
    titleBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    titleBar:SetHeight(34)
    ApplyBox(titleBar, { 0.14, 0.115, 0.092, 0.98 }, { 0.45, 0.36, 0.22, 0.80 }, 1)

    local title = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("CENTER", titleBar, "CENTER", 0, 0)
    title:SetText("|cFFF0CB7EAzeroth Chronicle|r")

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

    -- 2. Sub-Header Nav Bar (Class Icon + 5 Tabs)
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
        overview = CreateTopTab(f, "总览", "overview", 206),
        levels   = CreateTopTab(f, "升级记录", "levels", 286),
        zones    = CreateTopTab(f, "地图足迹", "zones", 368),
        heritage = CreateTopTab(f, "传承印记", "heritage", 450),
        nemesis  = CreateTopTab(f, "宿敌画像", "nemesis", 532),
        session  = CreateTopTab(f, "本次冒险", "session", 614),
    }

    local navLine = f:CreateTexture(nil, "ARTWORK")
    navLine:SetHeight(1)
    navLine:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -77)
    navLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -77)
    navLine:SetColorTexture(0.42, 0.35, 0.24, 0.75)

    -- 3. Content Body (684 x 306)
    f.content = CreateFrame("Frame", nil, f)
    f.content:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -88)
    f.content:SetSize(684, 306)

    -- 3A. Overview Left Card (274 x 306)
    f.overviewLeft = CreateCard(f.content, 274, 306)
    f.overviewLeft:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, 0)

    f.ring = CreateCircularProgressRing(f.overviewLeft, 152)
    f.ring:SetPoint("TOP", f.overviewLeft, "TOP", 0, -16)

    f.statRows = {}
    local statLabels = { "本级耗时", "累计游戏", "今日净增" }
    for i, lbl in ipairs(statLabels) do
        local pill = CreateFrame("Frame", nil, f.overviewLeft, BackdropTemplateMixin and "BackdropTemplate" or nil)
        pill:SetSize(222, 28)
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

    -- 3B. Overview Right-Top Card: 本级地图停留 (396 x 146)
    f.overviewZones = CreateCard(f.content, 396, 146)
    f.overviewZones:SetPoint("TOPLEFT", f.content, "TOPLEFT", 288, 0)

    local zTitle = f.overviewZones:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    zTitle:SetPoint("TOPLEFT", f.overviewZones, "TOPLEFT", 14, -12)
    zTitle:SetTextColor(0.92, 0.85, 0.70)
    zTitle:SetText("本级地图停留")

    f.zoneBars = {}
    for i = 1, 3 do
        local st = ZONE_STYLES[i]
        local track = CreateFrame("Frame", nil, f.overviewZones, BackdropTemplateMixin and "BackdropTemplate" or nil)
        track:SetSize(368, 26)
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
        track:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        f.zoneBars[i] = slot
    end

    f.zoneEmptyHint = f.overviewZones:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.zoneEmptyHint:SetPoint("CENTER", f.overviewZones, "CENTER", 0, -10)
    f.zoneEmptyHint:SetTextColor(0.62, 0.58, 0.52)
    f.zoneEmptyHint:SetText("每 15 秒自动统计本级地图停留（自动剔除挂机）")
    f.zoneEmptyHint:Hide()

    -- 3C. Overview Right-Bottom Card: 成长里程碑 (396 x 148)
    f.overviewMilestones = CreateCard(f.content, 396, 148)
    f.overviewMilestones:SetPoint("TOPLEFT", f.content, "TOPLEFT", 288, -158)

    local mTitle = f.overviewMilestones:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    mTitle:SetPoint("TOPLEFT", f.overviewMilestones, "TOPLEFT", 14, -12)
    mTitle:SetTextColor(0.92, 0.85, 0.70)
    mTitle:SetText("成长里程碑")

    f.milestoneRows = {}
    for i = 1, 3 do
        local row = CreateFrame("Frame", nil, f.overviewMilestones, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(368, 28)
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

    -- 3D. Dedicated Heritage Tab ("传承印记" — WoW Forever Signature View)
    f.heritageLeft = CreateCard(f.content, 274, 306)
    f.heritageLeft:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, 0)
    f.heritageLeft:Hide()

    f.herZoneTitle = f.heritageLeft:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.herZoneTitle:SetPoint("TOPLEFT", f.heritageLeft, "TOPLEFT", 14, -12)
    f.herZoneTitle:SetTextColor(0.56, 0.92, 0.88)

    f.herZoneSub = f.heritageLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.herZoneSub:SetPoint("TOPLEFT", f.herZoneTitle, "BOTTOMLEFT", 0, -5)
    f.herZoneSub:SetTextColor(0.68, 0.65, 0.58)

    local hBarBg = CreateFrame("Frame", nil, f.heritageLeft, BackdropTemplateMixin and "BackdropTemplate" or nil)
    hBarBg:SetSize(246, 14)
    hBarBg:SetPoint("TOPLEFT", f.herZoneSub, "BOTTOMLEFT", 0, -10)
    ApplyBox(hBarBg, { 0.05, 0.12, 0.12, 0.95 }, { 0.22, 0.62, 0.58, 0.85 }, 1)

    f.herZoneBar = CreateFrame("StatusBar", nil, hBarBg)
    f.herZoneBar:SetPoint("TOPLEFT", 1, -1)
    f.herZoneBar:SetPoint("BOTTOMRIGHT", -1, 1)
    f.herZoneBar:SetStatusBarTexture(MEDIA .. "BarGrad.tga")
    f.herZoneBar:SetStatusBarColor(0.20, 0.72, 0.68, 0.95)
    f.herZoneBar:SetMinMaxValues(0, 100)

    f.herMissingBody = f.heritageLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.herMissingBody:SetPoint("TOPLEFT", hBarBg, "BOTTOMLEFT", 0, -12)
    f.herMissingBody:SetWidth(246)
    f.herMissingBody:SetJustifyH("LEFT")
    f.herMissingBody:SetSpacing(6)
    f.herMissingBody:SetTextColor(0.90, 0.86, 0.76)

    f.herAccountSummary = f.heritageLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.herAccountSummary:SetPoint("BOTTOMLEFT", f.heritageLeft, "BOTTOMLEFT", 14, 14)
    f.herAccountSummary:SetTextColor(0.95, 0.82, 0.48)

    f.heritageRightTop = CreateCard(f.content, 396, 152)
    f.heritageRightTop:SetPoint("TOPLEFT", f.content, "TOPLEFT", 288, 0)
    f.heritageRightTop:Hide()

    local htTitle = f.heritageRightTop:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    htTitle:SetPoint("TOPLEFT", f.heritageRightTop, "TOPLEFT", 14, -12)
    htTitle:SetTextColor(0.95, 0.82, 0.48)
    htTitle:SetText("最接近达成的传承挑战 TOP 3")

    f.herNearestBars = {}
    for i = 1, 3 do
        local track = CreateFrame("Frame", nil, f.heritageRightTop, BackdropTemplateMixin and "BackdropTemplate" or nil)
        track:SetSize(368, 28)
        track:SetPoint("TOPLEFT", f.heritageRightTop, "TOPLEFT", 14, -40 - (i - 1) * 35)
        ApplyBox(track, { 0.10, 0.09, 0.08, 0.92 }, { 0.48, 0.39, 0.24, 0.75 }, 1)

        local bar = CreateFrame("StatusBar", nil, track)
        bar:SetPoint("TOPLEFT", 1, -1)
        bar:SetPoint("BOTTOMRIGHT", -1, 1)
        bar:SetStatusBarTexture(MEDIA .. "BarGrad.tga")
        bar:SetMinMaxValues(0, 100)

        local nm = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nm:SetPoint("LEFT", bar, "LEFT", 10, 0)
        nm:SetPoint("RIGHT", bar, "RIGHT", -96, 0)
        nm:SetJustifyH("LEFT")
        nm:SetWordWrap(false)

        local pr = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pr:SetPoint("RIGHT", bar, "RIGHT", -10, 0)
        pr:SetTextColor(0.98, 0.92, 0.78)

        f.herNearestBars[i] = { box = track, bar = bar, name = nm, prog = pr }
    end

    f.heritageRightBot = CreateCard(f.content, 396, 142)
    f.heritageRightBot:SetPoint("TOPLEFT", f.content, "TOPLEFT", 288, -164)
    f.heritageRightBot:Hide()

    local hbTitle = f.heritageRightBot:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hbTitle:SetPoint("TOPLEFT", f.heritageRightBot, "TOPLEFT", 14, -12)
    hbTitle:SetTextColor(0.95, 0.82, 0.48)
    hbTitle:SetText("最近点亮的传承印记")

    f.herUnlocksBody = f.heritageRightBot:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.herUnlocksBody:SetPoint("TOPLEFT", hbTitle, "BOTTOMLEFT", 0, -10)
    f.herUnlocksBody:SetWidth(368)
    f.herUnlocksBody:SetJustifyH("LEFT")
    f.herUnlocksBody:SetSpacing(7)
    f.herUnlocksBody:SetTextColor(0.88, 0.84, 0.76)

    -- 3E. Secondary Tabs Card
    f.listCard = CreateCard(f.content, 684, 306)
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
    f.listBody:SetWidth(652)
    f.listBody:SetJustifyH("LEFT")
    f.listBody:SetSpacing(8)
    f.listBody:SetTextColor(0.90, 0.86, 0.78)
    f.listCard:Hide()

    -- 4. Footer Bar
    local dot = f:CreateTexture(nil, "ARTWORK")
    dot:SetSize(13, 13)
    dot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 16)
    dot:SetTexture(MEDIA .. "DotGreen.tga")

    f.footer = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.footer:SetPoint("LEFT", dot, "RIGHT", 6, 0)
    f.footer:SetTextColor(0.76, 0.72, 0.65)
    f.footer:SetText("本地数据就绪 · 下线自动同步")

    local exportBtn = CreatePillButton(f, "导出复盘", 76, 24, ShowExportRecapDialog)
    exportBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 11)

    local noteBtn = CreatePillButton(f, "记随笔", 64, 24, ShowNoteDialog)
    noteBtn:SetPoint("RIGHT", exportBtn, "LEFT", -6, 0)

    local hudBtn = CreatePillButton(f, "伴侣HUD", 70, 24, function()
        if AC.ToggleHUD then AC.ToggleHUD() end
    end)
    hudBtn:SetPoint("RIGHT", noteBtn, "LEFT", -6, 0)

    local cfgBtn = CreatePillButton(f, "设置", 52, 24, function()
        if AC.OpenSettings then AC.OpenSettings() end
    end)
    cfgBtn:SetPoint("RIGHT", hudBtn, "LEFT", -6, 0)

    AC.uiFrame = f
    return f
end

function AC.RefreshUI()
    if not AC.uiFrame or not AC.db then
        return
    end
    local f = AC.uiFrame
    local s = AC.db.summary
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), s.currentLevel or 1)
    local xp = AC.SafeNumber(AC.SafeCall(UnitXP, "player"), 0)
    local xpMax = math.max(1, AC.SafeNumber(AC.SafeCall(UnitXPMax, "player"), 1))
    local pct = math.floor((xp / xpMax) * 100)
    local totalPlayed, levelPlayed = AC.GetLivePlayedSeconds()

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
    local isHer = (activeTab == "heritage")
    f.overviewLeft:SetShown(isOv)
    f.overviewZones:SetShown(isOv)
    f.overviewMilestones:SetShown(isOv)
    f.heritageLeft:SetShown(isHer)
    f.heritageRightTop:SetShown(isHer)
    f.heritageRightBot:SetShown(isHer)
    f.listCard:SetShown(not isOv and not isHer)

    if isOv then
        f.ring:SetProgress(lv, pct)
        f.statRows[1]:SetText(AC.FormatDuration(levelPlayed))
        f.statRows[2]:SetText(AC.FormatDuration(totalPlayed))
        f.statRows[3]:SetText(AC.FormatSignedMoney(AC.state.sessionGoldDelta))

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
    elseif activeTab == "heritage" then
        local _, zoneName = AC.GetPlayerMapInfo()
        local ze = AC.Heritage and AC.Heritage.CheckCurrentZoneRadar(false) or nil
        local hs = AC.Heritage and AC.Heritage.GetSummary() or { total = 0, completed = 0, exploreTotal = 0, exploreCompleted = 0 }

        f.herZoneTitle:SetText("当前地图探索雷达 · " .. zoneName)
        if ze then
            f.herZoneSub:SetText(string.format("%s  (%d/%d · %d%%)", ze.name, ze.cur, ze.max, ze.pct))
            f.herZoneBar:SetValue(ze.pct)
            if ze.completed then
                f.herMissingBody:SetText("|cFF4ADE80★ 恭喜！你已完成当前地图全部子区域探索，传承印记已点亮！|r")
            else
                local lines = { string.format("|cFFF0CB7E尚缺 %d 个未点亮区域：|r", #ze.missing) }
                for i = 1, math.min(6, #ze.missing) do
                    table.insert(lines, "  ○  " .. ze.missing[i])
                end
                if #ze.missing > 6 then
                    table.insert(lines, string.format("  ... 另有 %d 处未探索", #ze.missing - 6))
                end
                f.herMissingBody:SetText(table.concat(lines, "\n"))
            end
        else
            f.herZoneSub:SetText("当前区域无独立探索传承挑战")
            f.herZoneBar:SetValue(0)
            f.herMissingBody:SetText("进入野外地图（如赤脊山、暮色森林、荆棘谷）后将自动追踪未点亮子区域，并在 ≥ 75% 时推送顺路微气泡。")
        end

        f.herAccountSummary:SetText(string.format("全账号传承：%d/%d  ·  全图探索：%d/%d",
            hs.completed, hs.total, hs.exploreCompleted, hs.exploreTotal))

        local nearest = AC.Heritage and AC.Heritage.GetNearestChallenges(3) or {}
        for i = 1, 3 do
            local slot = f.herNearestBars[i]
            local item = nearest[i]
            if item then
                slot.box:Show()
                slot.bar:SetValue(item.pct)
                if item.isExplore then
                    slot.bar:SetStatusBarColor(0.14, 0.62, 0.58, 0.85)
                else
                    slot.bar:SetStatusBarColor(0.84, 0.58, 0.18, 0.85)
                end
                slot.name:SetText(item.name)
                slot.prog:SetText(string.format("%d/%d (%d%%)", item.cur, item.max, item.pct))
            else
                slot.box:Hide()
            end
        end

        local uLines = {}
        local unlocks = AC.db.legacyUnlocks or {}
        for i = #unlocks, math.max(1, #unlocks - 3), -1 do
            local u = unlocks[i]
            table.insert(uLines, string.format("|cFFF0CB7E★|r [Lv.%d] %s  |cFF9CA3AF(%s · %s)|r",
                u.level or lv, u.name or "", date("%m-%d", u.unlockedAt or 0), u.zone or ""))
        end
        f.herUnlocksBody:SetText(#uLines > 0 and table.concat(uLines, "\n")
            or "后续达成任何传承挑战（探索/职业/专业/副本）将自动刻入此处并同步到本机「战网传承家族谱」。")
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
        f.listBody:SetText(#lines > 0 and table.concat(lines, "\n") or "尚无升级记录，下一次升级时将自动留档并弹出脱战纪念确认框。")
    elseif activeTab == "zones" then
        f.listTitle:SetText("地图足迹停留排行（累计有效时长 · 已剔除挂机）")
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
    elseif activeTab == "nemesis" then
        local profile = AC.ComputeAdventurerProfile()
        f.listTitle:SetText("冒险画像与宿敌恩怨录  ·  " .. profile.title)
        local lines = { "|cFFF0CB7E【你的艾泽拉斯画像】|r" }
        for _, tr in ipairs(profile.traits) do
            table.insert(lines, string.format("  • |cFFFFE8A3%s|r — %s", tr.tag, tr.desc))
        end
        table.insert(lines, "")
        table.insert(lines, "|cFFF0CB7E【宿敌恩怨榜（仅统计敌对目标）】|r")
        local nem = AC.GetNemesisLeaderboard(5)
        if #nem == 0 then
            table.insert(lines, "  尚未记录宿敌，继续保持无伤传说！")
        else
            for i, n in ipairs(nem) do
                local status = (n.revenge > 0)
                    and string.format("|cFF4ADE80已复仇（反杀 %d 次）|r", n.revenge)
                    or "|cFFF87171尚未反杀|r"
                table.insert(lines, string.format("  %d. %-16s  杀你 %d 次 · %s · %s",
                    i, n.name, n.deaths, n.lastZone, status))
            end
        end
        f.listBody:SetText(table.concat(lines, "\n"))
    elseif activeTab == "session" then
        f.listTitle:SetText("本次冒险小结 & 性能自检")
        local ses = AC.state.session or {}
        local perf = AC.GetPerformanceStats()
        f.listBody:SetText(table.concat({
            "本次有效冒险时长：    " .. AC.FormatDuration(ses.activeSeconds or 0),
            "本次挂机 (AFK) 时长： " .. AC.FormatDuration(ses.afkSeconds or 0),
            "本次获取经验：        " .. tostring(AC.state.sessionXpGained or 0),
            "本次完成任务：        " .. tostring(AC.state.sessionQuests or 0),
            "本次经验击杀：        " .. tostring(AC.state.sessionKills or 0),
            "本次阵亡次数：        " .. tostring(AC.state.sessionDeaths or 0),
            "本次金币净变动：      " .. AC.FormatSignedMoney(AC.state.sessionGoldDelta or 0),
            string.format("航旅飞行统计：        本次 %d 次 · 累计 %d 次（空中 %s）",
                AC.state.sessionFlights or 0, s.totalFlights or 0, AC.FormatDuration(s.totalFlightSeconds or 0)),
            "",
            string.format("|cFF4ADE80性能自检：|r内存 %.1f KB · 已处理事件 %d · 存档行 %d · 零 CLEU 帧率损耗",
                perf.memKB, perf.events, perf.storedRows),
            "|cFF9CA3AF提示：可随时输入 /ac test levelup 预览升级仪式确认框，/ac config 打开原生设置页。|r",
        }, "\n"))
    end
end

function AC.OpenTab(tabKey)
    if tabKey then
        activeTab = tabKey
    end
    local f = AC.BuildUI()
    AC.RefreshUI()
    f:Show()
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

AC.RegisterEvent("PLAYER_LOGIN", function()
    AC.BuildMinimapButton()
end)
