-- ForeverTale: Categorized Native Blizzard Settings Console (ESC -> Options -> AddOns)
-- Clean 6-tab card layout so every option is grouped logically with zero endless-list fatigue.
-- Zero dependency on ForeverTale_UI (loads lightweight inside core kernel with AC.Surface support).

local _, AC = ...
local L = AC.L

local settingsCategory = nil
local PANEL_W = 588

local function StyleBox(frame, bg, bd, role)
    if AC.Surface and AC.Surface.Skin then
        AC.Surface.Skin(frame, bg, bd, 1, { role = role or "card", keepDark = true })
        return
    end
    if not frame._bgTex then
        frame._bgTex = frame:CreateTexture(nil, "BACKGROUND")
        frame._bgTex:SetAllPoints(frame)
    end
    frame._bgTex:SetColorTexture(bg[1], bg[2], bg[3], bg[4] or 0.94)
end

local function CreateSectionCard(parent, title, x, y, w, h)
    local card = CreateFrame("Frame", nil, parent)
    card:SetSize(w, h)
    card:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    StyleBox(card, { 0.088, 0.076, 0.062, 0.94 }, { 0.44, 0.35, 0.22, 0.78 }, "card")

    local bar = card:CreateTexture(nil, "OVERLAY")
    bar:SetPoint("TOPLEFT", 10, -10)
    bar:SetSize(3, 13)
    bar:SetColorTexture(0.96, 0.78, 0.34, 0.96)

    local head = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    head:SetPoint("LEFT", bar, "RIGHT", 7, 0)
    head:SetTextColor(0.97, 0.83, 0.46)
    head:SetText(title)

    local div = card:CreateTexture(nil, "ARTWORK")
    div:SetPoint("TOPLEFT", 10, -29)
    div:SetPoint("TOPRIGHT", -10, -29)
    div:SetHeight(1)
    div:SetColorTexture(0.50, 0.40, 0.24, 0.36)

    card.head = head
    return card
end

local function CreateTabPill(parent, text, w, h, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(w, h)
    btn._active = false
    StyleBox(btn, { 0.13, 0.11, 0.085, 0.96 }, { 0.44, 0.36, 0.22, 0.80 }, "pill")

    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.label:SetPoint("CENTER", 0, 0)
    btn.label:SetText(text)
    btn.label:SetTextColor(0.86, 0.80, 0.68)

    btn.activeBar = btn:CreateTexture(nil, "OVERLAY")
    btn.activeBar:SetPoint("BOTTOMLEFT", 4, 1)
    btn.activeBar:SetPoint("BOTTOMRIGHT", -4, 1)
    btn.activeBar:SetHeight(2)
    btn.activeBar:SetColorTexture(0.98, 0.82, 0.36, 1.0)
    btn.activeBar:Hide()

    local function ApplyVisual(hovered)
        if btn._active then
            if btn.SetBackdropColor then btn:SetBackdropColor(0.28, 0.20, 0.09, 1.0) end
            if btn.SetBackdropBorderColor then btn:SetBackdropBorderColor(0.96, 0.80, 0.38, 1.0) end
            btn.label:SetTextColor(1.00, 0.94, 0.74)
            btn.activeBar:Show()
        elseif hovered then
            if btn.SetBackdropColor then btn:SetBackdropColor(0.21, 0.17, 0.11, 1.0) end
            if btn.SetBackdropBorderColor then btn:SetBackdropBorderColor(0.84, 0.68, 0.32, 0.95) end
            btn.label:SetTextColor(0.98, 0.91, 0.74)
            btn.activeBar:Hide()
        else
            if btn.SetBackdropColor then btn:SetBackdropColor(0.12, 0.10, 0.08, 0.95) end
            if btn.SetBackdropBorderColor then btn:SetBackdropBorderColor(0.42, 0.34, 0.22, 0.76) end
            btn.label:SetTextColor(0.82, 0.76, 0.64)
            btn.activeBar:Hide()
        end
    end

    function btn:SetActive(active)
        self._active = (active == true)
        ApplyVisual(false)
    end

    btn:SetScript("OnEnter", function() ApplyVisual(true) end)
    btn:SetScript("OnLeave", function() ApplyVisual(false) end)
    btn:SetScript("OnClick", onClick)
    return btn
end

local function CreateActionBtn(parent, text, x, y, w, h, onClick, isAccent)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(w, h or 24)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    btn._accent = isAccent == true
    btn._active = false
    StyleBox(btn,
        btn._accent and { 0.25, 0.18, 0.08, 0.98 } or { 0.14, 0.12, 0.092, 0.96 },
        btn._accent and { 0.92, 0.74, 0.34, 0.96 } or { 0.46, 0.38, 0.24, 0.84 }, "pill")

    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.label:SetPoint("CENTER", 0, 0)
    btn.label:SetText(text)
    btn.label:SetTextColor(btn._accent and 1.0 or 0.90, btn._accent and 0.93 or 0.84, btn._accent and 0.72 or 0.70)

    local function Refresh(hovered)
        local hi = btn._active or btn._accent
        if btn.SetBackdropColor then
            if hi then
                btn:SetBackdropColor(hovered and 0.34 or 0.27, hovered and 0.25 or 0.19, hovered and 0.11 or 0.085, 1.0)
            else
                btn:SetBackdropColor(hovered and 0.22 or 0.14, hovered and 0.18 or 0.12, hovered and 0.12 or 0.092, 0.98)
            end
        end
        if btn.SetBackdropBorderColor then
            if hi then
                btn:SetBackdropBorderColor(hovered and 1.0 or 0.92, hovered and 0.84 or 0.74, hovered and 0.44 or 0.34, 1.0)
            else
                btn:SetBackdropBorderColor(hovered and 0.90 or 0.46, hovered and 0.74 or 0.38, hovered and 0.34 or 0.24, 0.92)
            end
        end
        btn.label:SetTextColor(hi and 1.0 or (hovered and 0.98 or 0.88), hi and 0.93 or (hovered and 0.90 or 0.82), hi and 0.72 or (hovered and 0.74 or 0.68))
    end

    function btn:SetActive(active)
        self._active = (active == true)
        Refresh(false)
    end

    btn:SetScript("OnEnter", function() Refresh(true) end)
    btn:SetScript("OnLeave", function() Refresh(false) end)
    btn:SetScript("OnClick", onClick)
    return btn
end

local function ReadCheckboxState(settingKey)
    if settingKey == "hudMode" then
        return AC.GetSetting("hudMode") ~= "off"
    elseif settingKey == "showMinimapButton" then
        return AC.GetSetting("showMinimapButton") ~= false
    elseif settingKey == "navWorldPins" then
        return AC.GetSetting("navWorldPins") ~= false
    end
    return AC.GetSetting(settingKey) == true
end

local function CreateOptionToggle(parent, label, desc, settingKey, x, y, descW, onChanged)
    local cb = CreateFrame("CheckButton", nil, parent, "InterfaceOptionsCheckButtonTemplate")
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    if cb.Text then
        cb.Text:SetText("  " .. label)
        cb.Text:SetJustifyH("LEFT")
        cb.Text:SetTextColor(0.95, 0.89, 0.75)
    end
    if desc and desc ~= "" then
        local sub = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sub:SetPoint("TOPLEFT", cb, "BOTTOMLEFT", 28, 2)
        sub:SetWidth(descW or 516)
        sub:SetJustifyH("LEFT")
        sub:SetWordWrap(true)
        sub:SetTextColor(0.76, 0.72, 0.64)
        sub:SetText(desc)
        cb._desc = sub
    end
    cb:SetScript("OnShow", function(self)
        self:SetChecked(ReadCheckboxState(settingKey))
    end)
    cb:SetScript("OnClick", function(self)
        local checked = self:GetChecked() == true
        if settingKey == "hudMode" then
            AC.SetSetting("hudMode", checked and "card" or "off")
            if AC.RefreshHUD then AC.RefreshHUD() end
        else
            AC.SetSetting(settingKey, checked)
        end
        if onChanged then
            onChanged(checked)
        end
    end)
    return cb
end

local function CreateCompactCheckbox(parent, label, settingKey, x, y, onChanged)
    local cb = CreateFrame("CheckButton", nil, parent, "InterfaceOptionsCheckButtonTemplate")
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    if cb.Text then
        cb.Text:SetText(" " .. label)
        cb.Text:SetTextColor(0.90, 0.85, 0.74)
    end
    cb:SetScript("OnShow", function(self)
        self:SetChecked(ReadCheckboxState(settingKey))
    end)
    cb:SetScript("OnClick", function(self)
        local checked = self:GetChecked() == true
        AC.SetSetting(settingKey, checked)
        if onChanged then onChanged(checked) end
    end)
    return cb
end

local function CloseBlizzardSettingsAndOpenUI()
    local inCombat = (type(InCombatLockdown) == "function") and InCombatLockdown()
    if not inCombat and type(HideUIPanel) == "function" then
        if SettingsPanel and SettingsPanel.IsShown and SettingsPanel:IsShown() then
            pcall(HideUIPanel, SettingsPanel)
        elseif InterfaceOptionsFrame and InterfaceOptionsFrame.IsShown and InterfaceOptionsFrame:IsShown() then
            pcall(HideUIPanel, InterfaceOptionsFrame)
        end
    end
    if AC.OpenTab then
        AC.OpenTab("overview")
    elseif AC.ToggleUI then
        AC.ToggleUI()
    end
end

local function BuildSettingsPanel()
    if AC.settingsPanel then
        return AC.settingsPanel
    end

    local panel = CreateFrame("Frame", "ForeverTaleSettingsPanel")
    panel.name = L["ForeverTale"]

    -- Top Header Banner (Always visible above tabs!)
    local header = CreateFrame("Frame", nil, panel)
    header:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -10)
    header:SetSize(PANEL_W, 48)
    StyleBox(header, { 0.075, 0.064, 0.052, 0.96 }, { 0.68, 0.54, 0.25, 0.85 }, "hero")

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 12, -8)
    title:SetText(string.format(L["|cFFF0CB7EForeverTale|r  |cFF9CA3AFv%s|r"], AC.DISPLAY_VERSION))

    local sub = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    sub:SetTextColor(0.72, 0.68, 0.58)

    local function SyncQuietHint()
        sub:SetText(AC.GetSetting("quietMode") and L["勿扰中 · 各项偏好会保留，关闭勿扰后生效"]
            or L["艾泽拉斯旅行手账与冒险统计 · 勾选即时生效 · /ft 打开主面板"])
    end
    local openMainBtn = CreateActionBtn(header, L["★ 打开旅行手账"], PANEL_W - 122, -11, 112, 26, CloseBlizzardSettingsAndOpenUI, true)
    panel.openMainBtn = openMainBtn

    -- 6-Tab Category Switcher Bar
    local tabBar = CreateFrame("Frame", nil, panel)
    tabBar:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -66)
    tabBar:SetSize(PANEL_W, 28)

    -- Scrollable Page Host (most tabs fit on 1 screen with 0 scroll; safe at large UI scales!)
    local scrollFrame = CreateFrame("ScrollFrame", "ForeverTaleSettingsScroll", panel, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -102)
    scrollFrame:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -30, 10)
    scrollFrame:EnableMouseWheel(true)
    scrollFrame:SetScript("OnMouseWheel", function(self, delta)
        local cur = self:GetVerticalScroll() or 0
        local maxScroll = self:GetVerticalScrollRange() or 0
        local nextVal = math.max(0, math.min(maxScroll, cur - (delta * 36)))
        self:SetVerticalScroll(nextVal)
    end)

    local pageContainer = CreateFrame("Frame", nil, scrollFrame)
    pageContainer:SetSize(PANEL_W - 8, 460)
    scrollFrame:SetScrollChild(pageContainer)

    local pages = {}
    local tabBtns = {}
    local activeTabKey = "comfort"
    local syncCallbacks = { SyncQuietHint }

    local function CreateTabPage(key, contentH)
        local pg = CreateFrame("Frame", nil, pageContainer)
        pg:SetPoint("TOPLEFT", 0, 0)
        pg:SetSize(PANEL_W - 8, contentH or 440)
        pg._contentH = contentH or 440
        pg:Hide()
        pages[key] = pg
        return pg
    end

    local function SelectTab(key)
        activeTabKey = key
        for k, b in pairs(tabBtns) do b:SetActive(k == key) end
        for k, pg in pairs(pages) do
            if k == key then
                pageContainer:SetHeight(pg._contentH or 440)
                pg:Show()
            else
                pg:Hide()
            end
        end
        if scrollFrame.SetVerticalScroll then
            scrollFrame:SetVerticalScroll(0)
        end
        for _, cb in ipairs(syncCallbacks) do
            pcall(cb)
        end
    end

    local tabDefs = {
        { key = "comfort", label = L["阅读偏好"] },
        { key = "hud",    label = L["界面与 HUD"] },
        { key = "nav",    label = L["导航与探索"] },
        { key = "alerts", label = L["提醒与社交"] },
        { key = "media",  label = L["音效与截图"] },
        { key = "tools",  label = L["工具与关于"] },
    }
    local tabW = math.floor((PANEL_W - (#tabDefs - 1) * 6) / #tabDefs)
    for i, td in ipairs(tabDefs) do
        local tb = CreateTabPill(tabBar, td.label, tabW, 26, function() SelectTab(td.key) end)
        tb:SetPoint("TOPLEFT", (i - 1) * (tabW + 6), 0)
        tabBtns[td.key] = tb
    end

    local CARD_W = PANEL_W - 12 -- 576px

    local pComfort = CreateTabPage("comfort", 584)
    local appearance = CreateSectionCard(pComfort, L["手账外观"], 0, 0, CARD_W, 232)
    local function Caption(parent, x, y, width, text)
        local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        AC.Theme.ApplyFont(fs, "Body", "textSub")
        fs:SetPoint("TOPLEFT", x, y)
        fs:SetWidth(width)
        fs:SetJustifyH("LEFT")
        fs:SetText(text)
        return fs
    end
    local themes, scales = {}, {}
    local fitted = Caption(appearance, 18, -121, 540, "")
    local function SyncDisplay()
        local key = AC.Theme.GetKey()
        for k, btn in pairs(themes) do btn:SetActive(k == key) end
        for n, btn in pairs(scales) do btn:SetActive(n == AC.GetSetting("journalScale")) end
        local effective = AC.Theme.JournalScale(UIParent:GetWidth(), UIParent:GetHeight())
        fitted:SetText(string.format(L["当前实际大小 %d%%，窗口会自动适应可用屏幕。"], math.floor(effective * 100 + 0.5)))
    end
    Caption(appearance, 18, -49, 112, L["配色"])
    for i, opt in ipairs({ {"obsidian", "暮金"}, {"harbor", "静海"}, {"contrast", "高对比度"} }) do
        local key = opt[1]
        themes[key] = CreateActionBtn(appearance, L[opt[2]], 134 + (i - 1) * 142, -42, 134, 27, function()
            AC.Theme.SetTheme(key)
            SyncDisplay()
        end)
    end
    Caption(appearance, 18, -88, 112, L["手账缩放"])
    for i, percent in ipairs({ 85, 100, 115, 130 }) do
        local scale = percent / 100
        scales[scale] = CreateActionBtn(appearance, percent .. "%", 134 + (i - 1) * 106, -81, 98, 27, function()
            AC.SetSetting("journalScale", scale)
            if AC.ApplyJournalScale then AC.ApplyJournalScale() end
            SyncDisplay()
        end)
    end
    CreateCompactCheckbox(appearance, L["减弱界面微动效"], "reducedMotion", 14, -149, function()
        AC.Motion.SyncBreathing()
    end)
    CreateActionBtn(appearance, L["恢复默认外观"], 14, -190, 166, 26, function()
        AC.SetSetting("journalScale", 1)
        AC.Theme.SetTheme("obsidian")
        if AC.ApplyJournalScale then AC.ApplyJournalScale() end
        SyncDisplay()
    end)
    CreateActionBtn(appearance, L["将手账移回屏幕中央"], 190, -190, 188, 26, function()
        if AC.charDB then AC.charDB.uiPos = nil end
        if AC.uiFrame then
            AC.uiFrame:ClearAllPoints()
            AC.uiFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 16)
        end
    end)
    table.insert(syncCallbacks, SyncDisplay)

    local control = CreateSectionCard(pComfort, L["提醒与数据"], 0, -388, CARD_W, 186)
    local quietCheck = CreateOptionToggle(control, L["勿扰模式"], L["继续记录，暂停提醒、音效、自动截图和公会播报。关闭后恢复原设置。"],
        "quietMode", 14, -38, 520, function(enabled)
            AC.Alerts.SetQuietMode(enabled)
            SyncQuietHint()
        end)
    table.insert(syncCallbacks, function() quietCheck:SetChecked(AC.GetSetting("quietMode") == true) end)
    Caption(control, 18, -101, 540, L["查看当前所选角色的统计来源、离线快照和读取时间。"])
    CreateActionBtn(control, L["数据来源"], 14, -138, 166, 28, function()
        CloseBlizzardSettingsAndOpenUI()
        AC.ShowSources()
    end, true)
    CreateActionBtn(control, L["预览清理范围"], 190, -138, 188, 28, function()
        AC.PreviewPrune(120, true)
    end)
    CreateActionBtn(control, L["提醒与社交"], 388, -138, 166, 28, function() SelectTab("alerts") end)

    local choices = CreateSectionCard(pComfort, L["冒险建议与卡片隐私"], 0, -242, CARD_W, 136)
    local function ChoiceRow(y, label, setting, options)
        local buttons = {}
        local step = math.floor(423 / #options)
        Caption(choices, 18, y - 7, 118, label)
        local function update()
            local selected = AC.GetSetting(setting)
            for key, btn in pairs(buttons) do btn:SetActive(selected == key) end
        end
        for i, option in ipairs(options) do
            local key = option[1]
            buttons[key] = CreateActionBtn(choices, option[2], 134 + (i - 1) * step, y, step - 6, 26, function()
                AC.SetSetting(setting, key)
                AC.MarkDirty("meta")
                if AC.RefreshUI then AC.RefreshUI() end
                if setting == "posterNotes" and AC.RefreshOpenPoster then AC.RefreshOpenPoster() end
                update()
                if AC.RefreshHUD then AC.RefreshHUD() end
            end)
        end
        table.insert(syncCallbacks, update)
    end
    ChoiceRow(-39, L["优先建议"], "adviceMode", {
        { "auto", L["自动"] }, { "explore", L["探索"] }, { "dungeon", L["副本"] },
        { "goal", L["我的目标"] }, { "off", L["关闭"] },
    })
    ChoiceRow(-77, L["卡片随笔"], "posterNotes", {
        { "featured", L["仅限置顶"] }, { "latest", L["置顶或最新"] }, { "off", L["隐藏全部"] },
    })
    Caption(choices, 18, -112, 540, L["点击总览里的随笔可管理置顶。此偏好仅影响旅行手账卡片。"])

    -- ========================================================================
    -- TAB 1: 界面与 HUD (HUD, Minimap, Tooltips, Language & Motion)
    -- ========================================================================
    local pHud = CreateTabPage("hud", 434)

    local hudCard = CreateSectionCard(pHud, L["屏幕旅伴小卡片（HUD）与小地图"], 0, 0, CARD_W, 224)
    CreateOptionToggle(hudCard, L["显示屏幕旅伴小卡片（HUD）"],
        L["实时展示当前等级进度、地图足迹与已钉选的传承目标"], "hudMode", 14, -36, 520)
    CreateCompactCheckbox(hudCard, L["锁定小卡片位置（防误拖）"], "hudLocked", 38, -84)
    CreateCompactCheckbox(hudCard, L["战斗中自动淡出（脱战恢复）"], "hudCombatFade", 296, -84)
    CreateOptionToggle(hudCard, L["HUD 场景自动切换（5人副本 / 团本 / 战场 / 航旅）"],
        L["进入副本、团本、战场或坐鸟时自动切换专属战报（Alt+右键快速切换）"], "hudDynamicMode", 14, -114, 520, function()
            if AC.RefreshHUD then AC.RefreshHUD() end
        end)
    CreateOptionToggle(hudCard, L["显示小地图快捷按钮"],
        L["左键开关主面板 · 右键快捷菜单 · 悬停查战网总金币（/ft minimap）"], "showMinimapButton", 14, -168, 520, function()
            if AC.RefreshMinimapButton then AC.RefreshMinimapButton() end
        end)

    local tipCard = CreateSectionCard(pHud, L["鼠标提示增强与界面偏好"], 0, -234, CARD_W, 192)
    CreateOptionToggle(tipCard, L["鼠标指向装备时显示获取时间与陪伴履历"],
        L["悬停背包、装备栏或聊天链接时，附带获取日期、出处与陪伴时长（/ft tooltip）"], "itemTooltipHistory", 14, -36, 520)
    CreateOptionToggle(tipCard, L["猎人指向野兽时提示可学技能与稀有图鉴"],
        L["仅猎人生效：悬停野生野兽标出未学宠物技能等级与明星稀有宠（/ft pet tooltip）"], "beastTooltipHint", 14, -90, 520)

    local langLabel = tipCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    langLabel:SetPoint("TOPLEFT", 18, -152)
    langLabel:SetTextColor(0.86, 0.78, 0.62)
    langLabel:SetText(L["界面语言："])

    local langBtns = {}
    local function SyncLangButtons()
        local cur = (AC.GetLocaleMode and AC.GetLocaleMode()) or "auto"
        for k, b in pairs(langBtns) do b:SetActive(k == cur) end
    end
    local function SwitchLang(mode, labelText)
        if AC.SetLocaleOverride then
            AC.SetLocaleOverride(mode)
            SyncLangButtons()
            AC.Print(string.format(L["语言已切换为 %s（部分静态标签 /reload 后完全刷新）。"], labelText))
        end
    end
    langBtns.auto = CreateActionBtn(tipCard, L["自动"], 92, -146, 62, 24, function() SwitchLang("auto", L["自动"]) end)
    langBtns.zh   = CreateActionBtn(tipCard, "简体中文", 160, -146, 74, 24, function() SwitchLang("zh", "简体中文") end)
    langBtns.en   = CreateActionBtn(tipCard, "English", 240, -146, 74, 24, function() SwitchLang("en", "English") end)

    table.insert(syncCallbacks, SyncLangButtons)

    -- ========================================================================
    -- TAB 2: 导航与探索 (Road Nav, Polestar Bridge, Fog Pins, Explore Radar)
    -- ========================================================================
    local pNav = CreateTabPage("nav", 362)

    local navCard = CreateSectionCard(pNav, L["双引擎道路寻路与世界地图标注"], 0, 0, CARD_W, 206)
    CreateOptionToggle(navCard, L["在大地图与小地图绘制道路导航折线"],
        L["内置双大陆道路网自动沿大路、桥梁与山口连线并配转向箭头（/ft nav lines）"], "navRouteLines", 14, -36, 520, function()
            if AC.Navigator and AC.Navigator.ReapplyActiveRoute then AC.Navigator.ReapplyActiveRoute() end
        end)
    CreateOptionToggle(navCard, L["检测到 Polestar / Shortest Path Forever 时优先联动地形寻路"],
        L["已装外部寻路插件时自动移交路线并隐藏本插件箭头防重叠，关闭则改用内置道路线"], "navExternalBridge", 14, -90, 520, function()
            if AC.Navigator and AC.Navigator.ReapplyActiveRoute then AC.Navigator.ReapplyActiveRoute() end
        end)
    CreateOptionToggle(navCard, L["在大地图标注当前区域未探索点（点击直接导航）"],
        L["打开暴雪世界地图时以图钉标出尚未探索的子区域，左键点击即可导航（/ft nav pins）"], "navWorldPins", 14, -144, 520, function()
            if AC.Navigator and AC.Navigator.RefreshWorldMapPins then AC.Navigator.RefreshWorldMapPins() end
        end)

    local expCard = CreateSectionCard(pNav, L["探索雷达与快捷操作"], 0, -216, CARD_W, 136)
    CreateOptionToggle(expCard, L["顺路探索提醒（进度 >= 75% 且仅剩 1-3 处时）"],
        L["经过即将全图制霸的区域时轻声提示尚缺子区域名称"], "alertExploreRadar", 14, -36, 520)

    CreateActionBtn(expCard, L["★ 开启当前图顺路开雾"], 16, -96, 152, 24, function()
        if AC.Navigator and AC.Navigator.StartExplorationChain then
            AC.Navigator.StartExplorationChain()
        end
    end, true)
    CreateActionBtn(expCard, L["清除当前导航路标"], 178, -96, 132, 24, function()
        if AC.Navigator and AC.Navigator.ClearWaypoint then
            AC.Navigator.ClearWaypoint(false)
        end
    end)
    CreateActionBtn(expCard, L["打开足迹地图"], 320, -96, 112, 24, function()
        CloseBlizzardSettingsAndOpenUI()
        if AC.OpenTab then AC.OpenTab("journey", "atlas") end
    end)

    -- ========================================================================
    -- TAB 3: 提醒与社交 (Radars, Banners, Popups, Guild Announce)
    -- ========================================================================
    local pAlerts = CreateTabPage("alerts", 472)

    local radarCard = CreateSectionCard(pAlerts, L["江湖宿敌、故人重逢与战报小结"], 0, 0, CARD_W, 192)
    CreateOptionToggle(radarCard, L["宿敌现身全屏高亮预警（狭路相逢雷达）"],
        L["江湖恩怨录中的敌对玩家进入视野时，全屏猩红脉冲 + 警报横幅提醒"], "alertRivalRadar", 14, -36, 520)
    CreateOptionToggle(radarCard, L["故人重逢提醒（与昔日副本/组队战友同行）"],
        L["隔日或跨月再遇老队友时，轻声提醒上次何时同打过哪个副本"], "alertCompanionReunion", 14, -88, 520)
    CreateOptionToggle(radarCard, L["离开副本或战场时在聊天框播报本趟战报小结"],
        L["出本或战场结束时输出一行清爽的耗时、首领/荣誉与收支汇总"], "hudRunSummary", 14, -140, 520)

    local socialCard = CreateSectionCard(pAlerts, L["荣耀横幅、纪念弹窗与公会报喜"], 0, -202, CARD_W, 262)
    CreateOptionToggle(socialCard, L["高光里程碑与达成传承时弹出荣耀横幅"],
        L["屏幕上方 8 秒荣耀横幅，支持一键写随笔或生成旅行手账卡片"], "alertBanner", 14, -36, 520)
    CreateOptionToggle(socialCard, L["上线导览与顺路提示气泡"],
        L["上线后轻声播报旅途摘要与附近可顺路探索的地图"], "alertPill", 14, -86, 520)
    CreateOptionToggle(socialCard, L["开启升级与尾王首杀纪念弹窗（默认关闭，按需勾选）"],
        L["升级或击杀副本尾王脱战后弹出纪念卡片，小首领不打扰"], "alertCeremony", 14, -136, 520)
    CreateOptionToggle(socialCard, L["向公会播报升级 / 传承 / 尾王首杀 / 目标达成（防刷屏）"],
        L["高光时刻向公会发送轻量报喜（20秒冷却；可输入 /ft announce off 关闭）"], "guildAnnounce", 14, -186, 520)
    CreateCompactCheckbox(socialCard, L["版本更新后上线自动弹出更新日志（每版全战网仅弹一次）"], "showUpdatePopup", 14, -232)

    -- ========================================================================
    -- TAB 4: 音效与截图 (Audio Groups + Auto-Screenshot Events)
    -- ========================================================================
    local pMedia = CreateTabPage("media", 448)

    local soundCard = CreateSectionCard(pMedia, L["音效与听觉反馈"], 0, 0, CARD_W, 216)
    local soundSubChecks = {}
    local soundChanBtns = {}
    local function SyncSoundSubControls()
        local enabled = AC.GetSetting("alertSound") == true
        for _, cb in ipairs(soundSubChecks) do
            if enabled then cb:Enable(); cb:SetAlpha(1.0) else cb:Disable(); cb:SetAlpha(0.45) end
        end
        local curCh = AC.GetSetting("soundChannel") or "SFX"
        for k, b in pairs(soundChanBtns) do b:SetActive(k == curCh) end
    end

    local masterSoundCb = CreateOptionToggle(soundCard,
        L["开启 ForeverTale 全局音效（暴雪原生提示音 · 智能防刷屏）"],
        L["宿敌预警与长途落地在 SFX 模式下自动升至主音量防漏听"],
        "alertSound", 14, -36, 520, SyncSoundSubControls)

    table.insert(soundSubChecks, CreateCompactCheckbox(soundCard, L["荣耀与成就（印章/传承/首杀）"], "soundGlory", 34, -86))
    table.insert(soundSubChecks, CreateCompactCheckbox(soundCard, L["雷达与安全（宿敌/爆本/落地）"], "soundRadar", 296, -86))
    table.insert(soundSubChecks, CreateCompactCheckbox(soundCard, L["轻提示反馈（外观+1/探索）"], "soundSubtle", 34, -112))
    table.insert(soundSubChecks, CreateCompactCheckbox(soundCard, L["手账界面触感（翻书/盖章/试衣）"], "soundUI", 296, -112))
    table.insert(soundSubChecks, CreateCompactCheckbox(soundCard, L["战斗中静默非紧急音效（仅放行宿敌/爆本/成就）"], "soundCombatMute", 34, -138))

    local chLbl = soundCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    chLbl:SetPoint("TOPLEFT", 36, -178)
    chLbl:SetTextColor(0.86, 0.78, 0.62)
    chLbl:SetText(L["音量通道："])

    local function SelectSoundChannel(ch)
        if AC.Audio and AC.Audio.SetChannel then
            AC.Audio.SetChannel(ch)
            SyncSoundSubControls()
            AC.Audio.Play("ui_save", { force = true, channel = ch })
            AC.Print(string.format(L["音效通道已切换为 |cFFF0CB7E%s|r。"], ch))
        end
    end
    soundChanBtns.SFX    = CreateActionBtn(soundCard, L["SFX 推荐"], 112, -172, 78, 24, function() SelectSoundChannel("SFX") end)
    soundChanBtns.Master = CreateActionBtn(soundCard, "Master", 196, -172, 68, 24, function() SelectSoundChannel("Master") end)
    soundChanBtns.Dialog = CreateActionBtn(soundCard, "Dialog", 270, -172, 68, 24, function() SelectSoundChannel("Dialog") end)
    CreateActionBtn(soundCard, L["试听音效"], 354, -172, 86, 24, function()
        if AC.Audio and AC.Audio.PreviewCycle then AC.Audio.PreviewCycle() end
    end, true)

    local shotCard = CreateSectionCard(pMedia, L["高光时刻自动截图"], 0, -226, CARD_W, 214)
    local autoShotSubChecks = {}
    local function SyncAutoShotSubControls()
        local enabled = AC.GetSetting("autoScreenshot") == true
        for _, cb in ipairs(autoShotSubChecks) do
            if enabled then cb:Enable(); cb:SetAlpha(1.0) else cb:Disable(); cb:SetAlpha(0.45) end
        end
    end

    local masterShotCb = CreateOptionToggle(shotCard,
        L["开启关键时刻自动截图（默认关闭，保存至 Screenshots 目录）"],
        L["内置 10 秒防连拍冷却，不隐藏游戏界面"],
        "autoScreenshot", 14, -36, 520, function(checked)
            SyncAutoShotSubControls()
            if checked then
                AC.Print(L["关键时刻自动截图已|cFF4ADE80开启|r（照片保存于魔兽 Screenshots 目录，可按需勾选具体事件）。"])
            end
        end)

    table.insert(autoShotSubChecks, CreateCompactCheckbox(shotCard, L["升级瞬间"], "autoShotLevelUp", 34, -86))
    table.insert(autoShotSubChecks, CreateCompactCheckbox(shotCard, L["传承成就与地图制霸"], "autoShotHeritage", 296, -86))
    table.insert(autoShotSubChecks, CreateCompactCheckbox(shotCard, L["副本尾王首杀"], "autoShotBossFirst", 34, -112))
    table.insert(autoShotSubChecks, CreateCompactCheckbox(shotCard, L["副本全部首领击杀"], "autoShotBossAll", 296, -112))
    table.insert(autoShotSubChecks, CreateCompactCheckbox(shotCard, L["野外首次击杀敌对玩家"], "autoShotPvpFirstKill", 34, -138))
    table.insert(autoShotSubChecks, CreateCompactCheckbox(shotCard, L["野外复仇反杀宿敌"], "autoShotPvpRevenge", 296, -138))

    local shotHint = shotCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    shotHint:SetPoint("TOPLEFT", 36, -172)
    shotHint:SetWidth(520)
    shotHint:SetJustifyH("LEFT")
    shotHint:SetWordWrap(true)
    shotHint:SetTextColor(0.62, 0.58, 0.50)
    shotHint:SetText(L["PvP 截图仅限野外并自动排除战场与副本；每名敌对玩家首次击杀仅拍一次，复仇按冷却留影。"])

    table.insert(syncCallbacks, function()
        masterSoundCb:SetChecked(AC.GetSetting("alertSound") == true)
        SyncSoundSubControls()
        masterShotCb:SetChecked(AC.GetSetting("autoScreenshot") == true)
        SyncAutoShotSubControls()
    end)

    -- ========================================================================
    -- TAB 5: 工具与关于 (Quick Tools, Maintenance, Perf & Community)
    -- ========================================================================
    local pTools = CreateTabPage("tools", 330)

    local toolsCard = CreateSectionCard(pTools, L["旅行手账快捷工具"], 0, 0, CARD_W, 134)
    local bw = 128
    CreateActionBtn(toolsCard, L["打开旅行手账"], 14, -42, bw, 28, CloseBlizzardSettingsAndOpenUI, true)
    CreateActionBtn(toolsCard, L["生成手账卡片"], 14 + (bw + 10) * 1, -42, bw, 28, function() if AC.ShowPoster then AC.ShowPoster() end end)
    CreateActionBtn(toolsCard, L["预览公会分享"], 14 + (bw + 10) * 2, -42, bw, 28, function()
        AC.Alerts.PreviewGuildShare(AC.charKey)
    end)
    CreateActionBtn(toolsCard, L["查看更新日志"], 14 + (bw + 10) * 3, -42, bw, 28, function()
        if AC.ShowChangelog then AC.ShowChangelog(false) end
    end)

    CreateActionBtn(toolsCard, L["导出文字日志"], 14, -84, bw, 28, function() if AC.OpenExportDialog then AC.OpenExportDialog() end end)
    CreateActionBtn(toolsCard, L["预览清理范围"], 14 + (bw + 10) * 1, -84, bw, 28, function()
        AC.PreviewPrune(120, true)
    end)
    CreateActionBtn(toolsCard, L["重看新手导览"], 14 + (bw + 10) * 2, -84, bw, 28, function()
        AC.SetSetting("onboardingDone", false)
        CloseBlizzardSettingsAndOpenUI()
    end)
    CreateActionBtn(toolsCard, L["反馈与建议"], 14 + (bw + 10) * 3, -84, bw, 28, function()
        if AC.ShowFeedbackDialog then AC.ShowFeedbackDialog() end
    end)

    local infoCard = CreateSectionCard(pTools, L["性能监控、常用命令与社区反馈"], 0, -144, CARD_W, 176)
    panel.perfText = infoCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    panel.perfText:SetPoint("TOPLEFT", 16, -42)
    panel.perfText:SetTextColor(0.54, 0.90, 0.72)

    local cmdHint = infoCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cmdHint:SetPoint("TOPLEFT", 16, -68)
    cmdHint:SetWidth(544)
    cmdHint:SetJustifyH("LEFT")
    cmdHint:SetWordWrap(true)
    cmdHint:SetSpacing(4)
    cmdHint:SetTextColor(0.80, 0.76, 0.66)
    cmdHint:SetText(L["常用命令：|cFFF0CB7E/ft|r 主面板  ·  |cFFF0CB7E/ft find|r 快速搜索  ·  |cFFF0CB7E/ft nav|r 导航开关  ·  |cFFF0CB7E/ft studio|r 幻化试衣间  ·  |cFFF0CB7E/ft changelog|r 更新日志  ·  |cFFF0CB7E/ft help|r 全部命令"])

    local communityHint = infoCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    communityHint:SetPoint("TOPLEFT", 16, -126)
    communityHint:SetWidth(544)
    communityHint:SetJustifyH("LEFT")
    communityHint:SetWordWrap(true)
    communityHint:SetTextColor(0.56, 0.86, 0.84)
    communityHint:SetText(L["社区与反馈：CurseForge #1844755 · GitHub Tigerioo/ForeverTale（点击上方「反馈与建议」或输入 /ft feedback 复制链接）"])

    table.insert(syncCallbacks, function()
        if AC.GetPerformanceStats and panel.perfText then
            local st = AC.GetPerformanceStats()
            panel.perfText:SetText(string.format(L["当前运行占用：%.1f KB  ·  已记录流水：%d 条"], st.memKB, st.storedRows))
        end
    end)

    panel:SetScript("OnShow", function()
        SelectTab(activeTabKey or "hud")
    end)

    SelectTab("comfort")

    if Settings and Settings.RegisterCanvasLayoutCategory then
        settingsCategory = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(settingsCategory)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end

    AC.settingsPanel = panel
    return panel
end

function AC.OpenSettings()
    if type(InCombatLockdown) == "function" and InCombatLockdown() then
        AC.Print(L["战斗中无法打开系统设置，脱战后重试。"])
        return
    end
    BuildSettingsPanel()
    -- Hide main window & changelog before opening Blizzard Settings so the Settings panel is never obscured!
    if AC.uiFrame and AC.uiFrame.IsShown and AC.uiFrame:IsShown() then
        AC.uiFrame:Hide()
    end
    if AC.changelogFrame and AC.changelogFrame.IsShown and AC.changelogFrame:IsShown() then
        AC.changelogFrame:Hide()
    end
    if Settings and Settings.OpenToCategory and settingsCategory and settingsCategory.GetID then
        pcall(Settings.OpenToCategory, settingsCategory:GetID())
    elseif InterfaceOptionsFrame_OpenToCategory and AC.settingsPanel then
        pcall(InterfaceOptionsFrame_OpenToCategory, AC.settingsPanel)
        pcall(InterfaceOptionsFrame_OpenToCategory, AC.settingsPanel)
    else
        AC.Print(L["请按 ESC -> 选项 -> 插件 -> ForeverTale 打开设置。"])
    end
end

AC.RegisterEvent("PLAYER_LOGIN", function()
    BuildSettingsPanel()
end)
