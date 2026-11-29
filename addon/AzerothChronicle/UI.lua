-- Azeroth Chronicle: Authentic WoW Forever (1.60.1) Native UI
-- Built directly on the Forever client's native PortraitFrameTemplate, NineSlicePanelTemplate
-- ("TooltipGluesLayout"), Options_HorizontalDivider, and right-edge common-sidetab artwork,
-- with optional background theme tones (Forever Native / Modern Dark-Gold / Classic Parchment).

local _, AC = ...

local PANEL_W, PANEL_H = 720, 490
local activeTab = "overview"

local TABS = {
    { key = "overview", label = "冒险总览", icon = "Interface\\Icons\\INV_Misc_Book_09" },
    { key = "levels",   label = "升级编年史", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01" },
    { key = "zones",    label = "地图足迹", icon = "Interface\\Icons\\INV_Misc_Map_01" },
    { key = "session",  label = "本次冒险", icon = "Interface\\Icons\\INV_Sword_04" },
}

local THEMES = {
    forever_native = {
        label = "无限服原生",
        bg = { 30 / 255, 23 / 255, 18 / 255, 0.94 },
        cardBg = { 18 / 255, 14 / 255, 11 / 255, 0.72 },
    },
    modern_gold = {
        label = "暗金深邃",
        bg = { 14 / 255, 18 / 255, 26 / 255, 0.96 },
        cardBg = { 10 / 255, 13 / 255, 20 / 255, 0.80 },
    },
    parchment = {
        label = "暖褐行纪",
        bg = { 54 / 255, 40 / 255, 28 / 255, 0.95 },
        cardBg = { 38 / 255, 28 / 255, 19 / 255, 0.78 },
    },
}

local THEME_ORDER = { "forever_native", "modern_gold", "parchment" }

local ZONE_BAR_COLORS = {
    { 0.85, 0.62, 0.22 }, -- Warm Amber Gold
    { 0.16, 0.60, 0.60 }, -- Deep Azeroth Teal
    { 0.26, 0.48, 0.82 }, -- Stormwind Blue
}

local MILESTONE_ICONS = {
    level_up    = "Interface\\Icons\\Spell_Holy_BlessedRecovery",
    boss_kill   = "Interface\\Icons\\INV_Sword_04",
    quest_count = "Interface\\Icons\\INV_Misc_Book_09",
    first_mount = "Interface\\Icons\\Ability_Mount_RidingHorse",
    achievement = "Interface\\Icons\\Achievement_General",
    custom_note = "Interface\\Icons\\INV_Misc_Note_01",
}

local function GetCurrentThemeKey()
    local k = AzerothChronicleDB and AzerothChronicleDB.settings and AzerothChronicleDB.settings.uiTheme
    return (k and THEMES[k]) and k or "forever_native"
end

-- Authentic WoW Forever NineSlice inner section card
-- IMPORTANT: NineSlicePanelTemplate inherits setAllPoints="true" from FrameXML,
-- so we MUST call ClearAllPoints() before setting explicit anchors and size!
local function CreateNativeSection(parent, w, h)
    local section = CreateFrame("Frame", nil, parent, "NineSlicePanelTemplate")
    section:ClearAllPoints()
    section:SetSize(w, h)
    section:SetFrameLevel(parent:GetFrameLevel() + 1)
    if NineSliceUtil and type(NineSliceUtil.ApplyLayoutByName) == "function" then
        pcall(NineSliceUtil.ApplyLayoutByName, section, "TooltipGluesLayout")
    end
    local bg = section:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", 4, -4)
    bg:SetPoint("BOTTOMRIGHT", -4, 4)
    bg:SetColorTexture(0.06, 0.05, 0.04, 0.62)
    section.bgTex = bg
    return section
end

local function CreateNativeDivider(parent, width)
    local line = parent:CreateTexture(nil, "ARTWORK")
    if line.SetAtlas then
        pcall(line.SetAtlas, line, "Options_HorizontalDivider", false)
    else
        line:SetColorTexture(0.78, 0.61, 0.24, 0.45)
    end
    line:SetSize(width, 8)
    return line
end

local function CreateRowBackdrop(parent, w, h)
    local f = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(w, h)
    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        f:SetBackdropColor(0.05, 0.04, 0.03, 0.68)
        f:SetBackdropBorderColor(0.68, 0.54, 0.28, 0.35)
    end
    return f
end

-- ============================================================================
-- Quick Note Input Dialog
-- ============================================================================

local function ShowNoteDialog()
    if not AC.noteDialog then
        local d = CreateFrame("Frame", "AzerothChronicleNoteDialog", UIParent, "NineSlicePanelTemplate")
        d:ClearAllPoints()
        d:SetSize(430, 134)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
        d:SetFrameStrata("DIALOG")
        d:EnableMouse(true)
        if NineSliceUtil and type(NineSliceUtil.ApplyLayoutByName) == "function" then
            pcall(NineSliceUtil.ApplyLayoutByName, d, "TooltipGluesLayout")
        end
        local bg = d:CreateTexture(nil, "BACKGROUND")
        bg:SetPoint("TOPLEFT", 4, -4)
        bg:SetPoint("BOTTOMRIGHT", -4, 4)
        bg:SetColorTexture(30 / 255, 23 / 255, 18 / 255, 0.96)

        local title = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", d, "TOPLEFT", 18, -16)
        title:SetText("|cFFF2CF7E记录一条艾泽拉斯成长随笔|r")

        local eb = CreateFrame("EditBox", nil, d, "InputBoxTemplate")
        eb:SetSize(386, 28)
        eb:SetPoint("TOPLEFT", d, "TOPLEFT", 22, -46)
        eb:SetAutoFocus(true)
        eb:SetMaxLetters(140)

        local function SubmitNote()
            local txt = (eb:GetText() or ""):match("^%s*(.-)%s*$")
            if txt ~= "" then
                AC.AddMilestone("custom_note", txt, { author = "player" }, false)
                AC.Print("已记入成长随笔：|cFFFFE8A3" .. txt .. "|r")
            end
            eb:SetText("")
            d:Hide()
        end

        eb:SetScript("OnEnterPressed", SubmitNote)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)

        local saveBtn = CreateFrame("Button", nil, d, "UIPanelButtonTemplate")
        saveBtn:SetSize(88, 24)
        saveBtn:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -18, 16)
        saveBtn:SetText("保存随笔")
        saveBtn:SetScript("OnClick", SubmitNote)

        local cancelBtn = CreateFrame("Button", nil, d, "UIPanelButtonTemplate")
        cancelBtn:SetSize(68, 24)
        cancelBtn:SetPoint("RIGHT", saveBtn, "LEFT", -8, 0)
        cancelBtn:SetText("取消")
        cancelBtn:SetScript("OnClick", function() d:Hide() end)

        d.editBox = eb
        AC.noteDialog = d
    end
    AC.noteDialog.editBox:SetText("")
    AC.noteDialog:Show()
    AC.noteDialog.editBox:SetFocus()
end

-- ============================================================================
-- Minimap Floating Companion Button (Draggable around Minimap)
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
        GameTooltip:AddLine("|cFFF2CF7E艾泽拉斯行纪 · Azeroth Chronicle|r")
        if AC.db and AC.db.summary then
            local s = AC.db.summary
            GameTooltip:AddDoubleLine("本级耗时：", AC.FormatDuration(s.levelPlayedSec), 0.78, 0.75, 0.70, 1, 0.85, 0.45)
            GameTooltip:AddDoubleLine("本场击杀 / 任务：",
                string.format("%d / %d", AC.state.sessionKills or 0, AC.state.sessionQuests or 0),
                0.78, 0.75, 0.70, 0.95, 0.93, 0.88)
            GameTooltip:AddDoubleLine("本场金币净变：", AC.FormatMoney(AC.state.sessionGoldDelta or 0),
                0.78, 0.75, 0.70, 0.4, 0.92, 0.55)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cFF9CA3AF左键：打开行纪面板  |  右键：快速记随笔  |  拖动：移动图标|r")
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    UpdateMinimapButtonPosition(btn)
    AC.minimapBtn = btn
end

-- ============================================================================
-- Main Native Forever Portrait Window + Right-Side common-sidetab Tabs
-- ============================================================================

function AC.ApplyTheme()
    local f = AC.uiFrame
    if not f then
        return
    end
    local key = GetCurrentThemeKey()
    local t = THEMES[key]
    if f.Bg then
        f.Bg:SetColorTexture(t.bg[1], t.bg[2], t.bg[3], t.bg[4])
    end
    for _, card in ipairs({ f.overviewLeft, f.overviewZones, f.overviewMilestones, f.listCard }) do
        if card and card.bgTex and t.cardBg then
            card.bgTex:SetColorTexture(t.cardBg[1], t.cardBg[2], t.cardBg[3], t.cardBg[4])
        end
    end
    if f.themeBtn then
        f.themeBtn:SetText("色调: " .. t.label)
    end
end

function AC.CycleTheme(explicitKey)
    local cur = GetCurrentThemeKey()
    local nextKey = explicitKey
    if not nextKey or not THEMES[nextKey] then
        for i, k in ipairs(THEME_ORDER) do
            if k == cur then
                nextKey = THEME_ORDER[(i % #THEME_ORDER) + 1]
                break
            end
        end
    end
    nextKey = nextKey or "forever_native"
    if AzerothChronicleDB and AzerothChronicleDB.settings then
        AzerothChronicleDB.settings.uiTheme = nextKey
    end
    AC.ApplyTheme()
    AC.Print("面板色调已切换为：|cFFF2CF7E" .. THEMES[nextKey].label .. "|r")
end

function AC.BuildUI()
    if AC.uiFrame then
        return AC.uiFrame
    end

    local f = CreateFrame("Frame", "AzerothChronicleMainFrame", UIParent, "PortraitFrameTemplate")
    f:Hide()
    f:SetSize(PANEL_W, PANEL_H)
    if AC.charDB and AC.charDB.uiPos then
        local p = AC.charDB.uiPos
        f:SetPoint(p.point or "CENTER", UIParent, p.relPoint or "CENTER", p.x or 0, p.y or 0)
    else
        f:SetPoint("CENTER")
    end
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:SetFrameStrata("DIALOG")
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

    -- NOTE: Do NOT insert into global UISpecialFrames (taints CloseSpecialWindows in combat on 12.x/1.60).
    if f.SetTitle then
        f:SetTitle("艾泽拉斯行纪 · Azeroth Chronicle")
    end
    if type(f.SetPortraitTextureRaw) == "function" then
        f:SetPortraitTextureRaw("Interface\\Icons\\INV_Misc_Book_09")
    elseif f.PortraitContainer and f.PortraitContainer.portrait and SetPortraitTexture then
        pcall(SetPortraitTexture, f.PortraitContainer.portrait, "player")
    end

    -- Version & subtitle badge in title bar
    local titleParent = f.TitleContainer or f
    local creditsLayer = CreateFrame("Frame", nil, titleParent)
    creditsLayer:SetAllPoints(titleParent)
    creditsLayer:SetFrameLevel(titleParent:GetFrameLevel() + 1)
    creditsLayer:EnableMouse(false)
    f.charBadge = creditsLayer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.charBadge:SetPoint("RIGHT", titleParent, "RIGHT", -34, 0)
    f.charBadge:SetJustifyH("RIGHT")

    -- Authentic Forever Right-Side Tabs using common-sidetab Atlases
    f.sideTabs = {}
    for index, entry in ipairs(TABS) do
        local tab = CreateFrame("Button", nil, f)
        tab:SetSize(52, 52)
        tab:SetPoint("TOPLEFT", f, "TOPRIGHT", -2, -38 - (index - 1) * 51)

        local bg = tab:CreateTexture(nil, "BACKGROUND")
        if bg.SetAtlas then
            pcall(bg.SetAtlas, bg, "common-sidetab", false)
        end
        bg:SetAllPoints()

        local icon = tab:CreateTexture(nil, "ARTWORK")
        icon:SetSize(32, 32)
        icon:SetPoint("CENTER", -2, 0)
        icon:SetTexture(entry.icon)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        tab.icon = icon

        local sel = tab:CreateTexture(nil, "OVERLAY")
        if sel.SetAtlas then
            pcall(sel.SetAtlas, sel, "common-sidetab-selected", false)
        end
        sel:SetAllPoints()
        sel:Hide()
        tab.selectedTex = sel

        local hover = tab:CreateTexture(nil, "HIGHLIGHT")
        if hover.SetAtlas then
            pcall(hover.SetAtlas, hover, "common-sidetab-hover", false)
        end
        hover:SetAllPoints()

        tab:SetScript("OnClick", function()
            activeTab = entry.key
            AC.RefreshUI()
        end)
        tab:SetScript("OnEnter", function(self)
            if GameTooltip then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(entry.label)
                GameTooltip:Show()
            end
        end)
        tab:SetScript("OnLeave", function()
            if GameTooltip then GameTooltip:Hide() end
        end)

        f.sideTabs[entry.key] = tab
    end

    -- Main content area inside PortraitFrameTemplate safe insets (688 x 382)
    f.content = CreateFrame("Frame", nil, f)
    f.content:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -64)
    f.content:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 44)

    -- Left summary NineSlice card (x: 0..248, y: 0..382)
    f.overviewLeft = CreateNativeSection(f.content, 248, 382)
    f.overviewLeft:ClearAllPoints()
    f.overviewLeft:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, 0)
    f.overviewLeft:SetSize(248, 382)

    f.ovLevelText = f.overviewLeft:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    f.ovLevelText:SetPoint("TOP", f.overviewLeft, "TOP", 0, -20)

    f.ovXpPct = f.overviewLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.ovXpPct:SetPoint("TOP", f.ovLevelText, "BOTTOM", 0, -8)

    local xpBg = CreateRowBackdrop(f.overviewLeft, 208, 14)
    xpBg:SetPoint("TOP", f.ovXpPct, "BOTTOM", 0, -10)

    f.xpBar = CreateFrame("StatusBar", nil, xpBg)
    f.xpBar:SetPoint("TOPLEFT", xpBg, "TOPLEFT", 1, -1)
    f.xpBar:SetPoint("BOTTOMRIGHT", xpBg, "BOTTOMRIGHT", -1, 1)
    f.xpBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    f.xpBar:SetMinMaxValues(0, 100)

    local divLeft = CreateNativeDivider(f.overviewLeft, 212)
    divLeft:SetPoint("TOP", xpBg, "BOTTOM", 0, -14)

    f.statRows = {}
    local statLabels = { "本级耗时", "累计游戏", "本场净增", "累计击杀", "累计任务" }
    for i, lbl in ipairs(statLabels) do
        local row = CreateRowBackdrop(f.overviewLeft, 212, 32)
        row:SetPoint("TOP", divLeft, "BOTTOM", 0, -10 - (i - 1) * 40)

        local k = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        k:SetPoint("LEFT", row, "LEFT", 12, 0)
        k:SetTextColor(0.75, 0.72, 0.66)
        k:SetText(lbl)

        local v = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        v:SetPoint("RIGHT", row, "RIGHT", -12, 0)
        v:SetTextColor(0.98, 0.85, 0.48)

        f.statRows[i] = v
    end

    -- Right top: Graphical Zone Progress Bars (x: 260..688, y: 0..182)
    f.overviewZones = CreateNativeSection(f.content, 428, 182)
    f.overviewZones:ClearAllPoints()
    f.overviewZones:SetPoint("TOPLEFT", f.content, "TOPLEFT", 260, 0)
    f.overviewZones:SetSize(428, 182)

    local zTitle = f.overviewZones:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    zTitle:SetPoint("TOPLEFT", f.overviewZones, "TOPLEFT", 16, -14)
    zTitle:SetText("|cFFF2CF7E本级地图停留 TOP 3|r")

    local zDiv = CreateNativeDivider(f.overviewZones, 396)
    zDiv:SetPoint("TOPLEFT", zTitle, "BOTTOMLEFT", 0, -6)

    f.zoneBars = {}
    for i = 1, 3 do
        local bg = CreateRowBackdrop(f.overviewZones, 396, 30)
        bg:SetPoint("TOPLEFT", zDiv, "BOTTOMLEFT", 0, -8 - (i - 1) * 38)

        local bar = CreateFrame("StatusBar", nil, bg)
        bar:SetPoint("TOPLEFT", bg, "TOPLEFT", 1, -1)
        bar:SetPoint("BOTTOMRIGHT", bg, "BOTTOMRIGHT", -1, 1)
        bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
        local c = ZONE_BAR_COLORS[i]
        bar:SetStatusBarColor(c[1], c[2], c[3], 0.80)
        bar:SetMinMaxValues(0, 100)

        local nameTxt = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        nameTxt:SetPoint("LEFT", bar, "LEFT", 10, 0)

        local pctTxt = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pctTxt:SetPoint("RIGHT", bar, "RIGHT", -10, 0)

        f.zoneBars[i] = { box = bg, bar = bar, name = nameTxt, pct = pctTxt }
    end

    f.zoneEmptyHint = f.overviewZones:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.zoneEmptyHint:SetPoint("CENTER", f.overviewZones, "CENTER", 0, -14)
    f.zoneEmptyHint:SetTextColor(0.70, 0.67, 0.62)
    f.zoneEmptyHint:SetText("继续冒险即可每 15 秒自动统计本级地图停留…")
    f.zoneEmptyHint:Hide()

    -- Right bottom: Milestones with RPG icons (x: 260..688, y: 194..382)
    f.overviewMilestones = CreateNativeSection(f.content, 428, 188)
    f.overviewMilestones:ClearAllPoints()
    f.overviewMilestones:SetPoint("TOPLEFT", f.content, "TOPLEFT", 260, -194)
    f.overviewMilestones:SetSize(428, 188)

    local mTitle = f.overviewMilestones:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    mTitle:SetPoint("TOPLEFT", f.overviewMilestones, "TOPLEFT", 16, -14)
    mTitle:SetText("|cFFF2CF7E最近成长里程碑|r")

    local mDiv = CreateNativeDivider(f.overviewMilestones, 396)
    mDiv:SetPoint("TOPLEFT", mTitle, "BOTTOMLEFT", 0, -6)

    f.milestoneRows = {}
    for i = 1, 3 do
        local row = CreateRowBackdrop(f.overviewMilestones, 396, 36)
        row:SetPoint("TOPLEFT", mDiv, "BOTTOMLEFT", 0, -8 - (i - 1) * 42)

        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(24, 24)
        icon:SetPoint("LEFT", row, "LEFT", 8, 0)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        local txt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        txt:SetPoint("LEFT", icon, "RIGHT", 10, 0)
        txt:SetPoint("RIGHT", row, "RIGHT", -10, 0)
        txt:SetJustifyH("LEFT")
        txt:SetWordWrap(false)

        f.milestoneRows[i] = { row = row, icon = icon, text = txt }
    end

    f.milestoneEmptyHint = f.overviewMilestones:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.milestoneEmptyHint:SetPoint("CENTER", f.overviewMilestones, "CENTER", 0, -14)
    f.milestoneEmptyHint:SetTextColor(0.70, 0.67, 0.62)
    f.milestoneEmptyHint:SetText("点击下方「记随笔」记录你的第一条艾泽拉斯记忆")
    f.milestoneEmptyHint:Hide()

    -- List view card for levels / zones / session tabs (688 x 382)
    f.listCard = CreateNativeSection(f.content, 688, 382)
    f.listCard:ClearAllPoints()
    f.listCard:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, 0)
    f.listCard:SetSize(688, 382)

    f.listTitle = f.listCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.listTitle:SetPoint("TOPLEFT", f.listCard, "TOPLEFT", 18, -16)

    local lDiv = CreateNativeDivider(f.listCard, 652)
    lDiv:SetPoint("TOPLEFT", f.listTitle, "BOTTOMLEFT", 0, -8)

    f.listBody = f.listCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.listBody:SetPoint("TOPLEFT", lDiv, "BOTTOMLEFT", 0, -12)
    f.listBody:SetWidth(652)
    f.listBody:SetJustifyH("LEFT")
    f.listBody:SetSpacing(8)
    f.listCard:Hide()

    -- Bottom native action bar (NOTE: Never call protected ReloadUI() from addon OnClick!)
    f.footer = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.footer:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 20, 16)
    f.footer:SetText("|cFF4ADE80●|r 本地数据就绪 · 下线或输入 /reload 落盘同步")

    local refreshBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    refreshBtn:SetSize(88, 24)
    refreshBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 12)
    refreshBtn:SetText("刷新数据")
    refreshBtn:SetScript("OnClick", function()
        AC.RefreshUI()
        AC.Print("面板已刷新。输入 |cFFFFD100/reload|r 或正常下线即可将数据落盘同步到本地伴侣。")
    end)

    local noteBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    noteBtn:SetSize(82, 24)
    noteBtn:SetPoint("RIGHT", refreshBtn, "LEFT", -8, 0)
    noteBtn:SetText("记随笔")
    noteBtn:SetScript("OnClick", ShowNoteDialog)

    f.themeBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.themeBtn:SetSize(116, 24)
    f.themeBtn:SetPoint("RIGHT", noteBtn, "LEFT", -8, 0)
    f.themeBtn:SetScript("OnClick", function()
        AC.CycleTheme()
    end)

    AC.uiFrame = f
    AC.ApplyTheme()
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
    local r, g, b = AC.GetClassColorRGB(AC.db.meta.classToken)

    f.charBadge:SetText(string.format("Lv.%d %s · v%s", lv, AC.db.meta.className or "", AC.VERSION))
    f.charBadge:SetTextColor(r, g, b)

    for key, tab in pairs(f.sideTabs) do
        local isSel = (key == activeTab)
        tab.selectedTex:SetShown(isSel)
        tab.icon:SetAlpha(isSel and 1.0 or 0.70)
    end

    local isOv = (activeTab == "overview")
    f.overviewLeft:SetShown(isOv)
    f.overviewZones:SetShown(isOv)
    f.overviewMilestones:SetShown(isOv)
    f.listCard:SetShown(not isOv)

    if isOv then
        f.ovLevelText:SetText(string.format("|cFFF2CF7ELv.%d|r", lv))
        f.ovXpPct:SetText(string.format("当前等级经验  %d%%", pct))
        f.xpBar:SetValue(pct)
        f.xpBar:SetStatusBarColor(r, g, b, 0.92)

        f.statRows[1]:SetText(AC.FormatDuration(s.levelPlayedSec))
        f.statRows[2]:SetText(AC.FormatDuration(s.totalPlayedSec))
        f.statRows[3]:SetText(AC.FormatMoney(AC.state.sessionGoldDelta))
        f.statRows[4]:SetText(tostring(s.totalKills or 0))
        f.statRows[5]:SetText(tostring(s.totalQuests or 0))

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
                local share = math.max(1, math.floor((item.sec / totalZ) * 100))
                slot.box:Show()
                slot.bar:SetValue(share)
                slot.name:SetText(item.name)
                slot.pct:SetText(string.format("%s (%d%%)", AC.FormatDuration(item.sec), share))
            else
                slot.box:Hide()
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
                slot.text:SetText(string.format("|cFFF2CF7E[Lv.%d]|r %s", m.level or lv, m.title or ""))
            else
                slot.row:Hide()
            end
        end
    elseif activeTab == "levels" then
        f.listTitle:SetText("|cFFF2CF7E升级编年史（最近 12 级）|r")
        local lines = {}
        local n = #AC.db.levelHistory
        for i = n, math.max(1, n - 11), -1 do
            local rec = AC.db.levelHistory[i]
            table.insert(lines, string.format(
                "|cFFFFD100Lv.%-2d|r  %s  |  耗时 %-8s  |  %s  (%s)",
                rec.level, date("%m-%d %H:%M", rec.reachedAt or 0),
                AC.FormatDuration(rec.levelPlayedSec), rec.zone or "", rec.triggerSource or ""
            ))
        end
        f.listBody:SetText(#lines > 0 and table.concat(lines, "\n") or "尚无升级记录，下一次升级时将自动留档。")
    elseif activeTab == "zones" then
        f.listTitle:SetText("|cFFF2CF7E地图足迹停留排行（累计有效时长）|r")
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
        for i = 1, math.min(12, #arr) do
            table.insert(lines, string.format("%2d. %-20s  %s", i, arr[i].zone, AC.FormatDuration(arr[i].sec)))
        end
        f.listBody:SetText(#lines > 0 and table.concat(lines, "\n") or "开始探索艾泽拉斯吧，每 15 秒自动记录有效停留时长。")
    elseif activeTab == "session" then
        f.listTitle:SetText("|cFFF2CF7E本次冒险小结 (Session Recap)|r")
        local ses = AC.state.session or {}
        f.listBody:SetText(table.concat({
            "本次有效冒险时长：  " .. AC.FormatDuration(ses.activeSeconds or 0),
            "本次挂机 (AFK) 时长：" .. AC.FormatDuration(ses.afkSeconds or 0),
            "本次获取经验：      " .. tostring(AC.state.sessionXpGained or 0),
            "本次完成任务：      " .. tostring(AC.state.sessionQuests or 0),
            "本次击杀怪物：      " .. tostring(AC.state.sessionKills or 0),
            "本次阵亡次数：      " .. tostring(AC.state.sessionDeaths or 0),
            "本次金币净变动：    " .. AC.FormatMoney(AC.state.sessionGoldDelta or 0),
            "",
            "|cFF9CA3AF提示：下线或点击右下角「立即同步」后，本机伴侣看板与 AI 史官将自动刷新最新数据。|r",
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
        local t = CreateFrame("Frame", "AzerothChronicleToast", UIParent, "NineSlicePanelTemplate")
        t:ClearAllPoints()
        t:SetSize(380, 92)
        t:SetPoint("TOP", UIParent, "TOP", 0, -120)
        t:SetFrameStrata("DIALOG")
        if NineSliceUtil and type(NineSliceUtil.ApplyLayoutByName) == "function" then
            pcall(NineSliceUtil.ApplyLayoutByName, t, "TooltipGluesLayout")
        end
        local bg = t:CreateTexture(nil, "BACKGROUND")
        bg:SetPoint("TOPLEFT", 4, -4)
        bg:SetPoint("BOTTOMRIGHT", -4, 4)
        bg:SetColorTexture(30 / 255, 23 / 255, 18 / 255, 0.95)

        t.title = t:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        t.title:SetPoint("TOP", t, "TOP", 0, -18)
        t.body = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t.body:SetPoint("TOP", t.title, "BOTTOM", 0, -10)
        t:Hide()
        AC.toastFrame = t
    end
    AC.toastFrame.title:SetText(string.format("|cFFFFD100★ 成长里程碑：恭喜晋升 Lv.%d ★|r", newLevel))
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
