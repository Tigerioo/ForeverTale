-- ForeverTale: Native Blizzard Settings Panel (ESC -> Options -> AddOns)
-- Clean player-facing toggles inside a scrollable canvas; zero clipping at any UI scale.

local _, AC = ...
local L = AC.L

local settingsCategory = nil

local function CreateCheckbox(parent, label, desc, settingKey, yOffset, onChanged)
    local cb = CreateFrame("CheckButton", nil, parent, "InterfaceOptionsCheckButtonTemplate")
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", 20, yOffset)
    if cb.Text then
        cb.Text:SetText("  " .. label)
        cb.Text:SetTextColor(0.95, 0.88, 0.72)
    end
    if desc then
        local sub = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sub:SetPoint("TOPLEFT", cb, "BOTTOMLEFT", 28, -1)
        sub:SetWidth(520)
        sub:SetJustifyH("LEFT")
        sub:SetWordWrap(false)
        sub:SetTextColor(0.65, 0.62, 0.56)
        sub:SetText(desc)
    end
    cb:SetScript("OnShow", function(self)
        if settingKey == "hudMode" then
            self:SetChecked(AC.GetSetting("hudMode") ~= "off")
        elseif settingKey == "showMinimapButton" then
            self:SetChecked(AC.GetSetting("showMinimapButton") ~= false)
        elseif settingKey == "navWorldPins" then
            self:SetChecked(AC.GetSetting("navWorldPins") ~= false)
        else
            self:SetChecked(AC.GetSetting(settingKey) == true)
        end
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

local function CreateCompactCheckbox(parent, label, settingKey, xOffset, yOffset)
    local cb = CreateFrame("CheckButton", nil, parent, "InterfaceOptionsCheckButtonTemplate")
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", xOffset, yOffset)
    if cb.Text then
        cb.Text:SetText(" " .. label)
        cb.Text:SetTextColor(0.88, 0.84, 0.74)
    end
    cb:SetScript("OnShow", function(self)
        self:SetChecked(AC.GetSetting(settingKey) == true)
    end)
    cb:SetScript("OnClick", function(self)
        local checked = self:GetChecked() == true
        AC.SetSetting(settingKey, checked)
    end)
    return cb
end

local function BuildSettingsPanel()
    if AC.settingsPanel then
        return AC.settingsPanel
    end

    local panel = CreateFrame("Frame", "ForeverTaleSettingsPanel")
    panel.name = L["ForeverTale"]

    local scrollFrame = CreateFrame("ScrollFrame", "ForeverTaleSettingsScroll", panel, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -4)
    scrollFrame:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -28, 4)
    scrollFrame:EnableMouseWheel(true)
    scrollFrame:SetScript("OnMouseWheel", function(self, delta)
        local cur = self:GetVerticalScroll() or 0
        local maxScroll = self:GetVerticalScrollRange() or 0
        local nextVal = cur - (delta * 36)
        if nextVal < 0 then nextVal = 0 end
        if nextVal > maxScroll then nextVal = maxScroll end
        self:SetVerticalScroll(nextVal)
    end)

    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetSize(580, 1446)
    scrollFrame:SetScrollChild(content)

    local title = content:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 18, -14)
    title:SetText(string.format(L["|cFFF0CB7EForeverTale|r  |cFF9CA3AFv%s|r"], AC.VERSION))

    local sub = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetTextColor(0.75, 0.72, 0.66)
    sub:SetText(L["你的艾泽拉斯旅行手账与冒险统计，勾选即时生效 · 输入 /ft 打开面板"])

    CreateCheckbox(content, L["显示屏幕旅伴小卡片（HUD）"],
        L["实时展示当前等级进度、地图足迹与已钉选的传承目标"], "hudMode", -58)

    CreateCheckbox(content, L["显示小地图快捷按钮"],
        L["左键开关主面板 · 右键快捷菜单 · 悬停查看战网总金币 · 支持绕小地图拖拽（/ft minimap）"], "showMinimapButton", -96, function()
            if AC.RefreshMinimapButton then AC.RefreshMinimapButton() end
        end)

    CreateCheckbox(content, L["锁定屏幕小卡片位置"],
        L["防止误拖移动位置（也可直接右键小卡片快速锁定）"], "hudLocked", -134)

    CreateCheckbox(content, L["战斗中小卡片自动淡出"],
        L["进入战斗时自动变半透明，脱战恢复"], "hudCombatFade", -172)

    CreateCheckbox(content, L["HUD 场景自动切换（5人副本 / 团本 / 战场 / 航旅）"],
        L["进入副本、团本、战场或坐鸟时自动变色并切换专属实时战报（Alt+右键可快速切换）"], "hudDynamicMode", -210, function()
            if AC.RefreshHUD then AC.RefreshHUD() end
        end)

    CreateCheckbox(content, L["离开副本或战场时在聊天框播报本趟战报小结"],
        L["出本或战场结束时输出一行清爽的耗时、首领/荣誉与收支汇总"], "hudRunSummary", -248)

    CreateCheckbox(content, L["顺路探索提醒（进度 ≥ 75% 且仅剩 1–3 处时）"],
        L["经过快探索完的地图时轻声提示尚缺地点"], "alertExploreRadar", -286)

    CreateCheckbox(content, L["宿敌现身全屏高亮预警（狭路相逢雷达）"],
        L["江湖恩怨录中的敌对阵营玩家进入视野时，全屏猩红脉冲 + 警报横幅提醒"], "alertRivalRadar", -324)

    CreateCheckbox(content, L["故人重逢提醒（再次与昔日副本/组队战友同行时提示）"],
        L["隔日或跨月再次遇到老队友时，轻声提醒上次何时与他一起打过哪个副本"], "alertCompanionReunion", -362)

    CreateCheckbox(content, L["高光里程碑与达成传承时弹出荣耀横幅"],
        L["屏幕上方 8 秒横幅，支持一键写随笔或生成旅行手账卡片"], "alertBanner", -400)

    CreateCheckbox(content, L["上线导览与顺路提示气泡"],
        L["上线后轻声播报旅途摘要与附近可顺路探索的地图"], "alertPill", -438)

    CreateCheckbox(content, L["开启升级与尾王首杀纪念弹窗（默认关闭，按需勾选）"],
        L["升级或击杀副本尾王脱战后弹出纪念卡片，小首领不打扰"], "alertCeremony", -476)

    CreateCheckbox(content, L["向公会播报升级 / 传承 / 尾王首杀 / 目标达成（防刷屏）"],
        L["高光时刻向公会发送轻量报喜（20秒冷却，默认开启；可输入 /ft announce off 关闭）"], "guildAnnounce", -514)

    CreateCheckbox(content, L["版本更新后上线自动弹出更新日志"],
        L["新版本发布后首次上线提醒新功能（每版全战网仅弹一次，也可随时手动查看）"], "showUpdatePopup", -552)

    CreateCheckbox(content, L["鼠标指向装备时显示获取时间与陪伴履历"],
        L["悬停背包、角色装备栏或聊天链接的装备时，自动附带获取日期、地点与陪伴时长（/ft tooltip）"], "itemTooltipHistory", -590)

    CreateCheckbox(content, L["猎人指向野兽时提示可学技能与稀有图鉴"],
        L["仅对猎人角色生效：悬停野生野兽时标出未掌握的宠物技能等级与稀有明星宠提示（/ft pet tooltip）"], "beastTooltipHint", -628)

    CreateCheckbox(content, L["在大地图与小地图绘制道路导航折线"],
        L["内置双大陆道路拓扑自动沿大路/桥梁/山口连线，支持转向箭头指引（/ft nav lines）"], "navRouteLines", -666, function()
            if AC.Navigator and AC.Navigator.ReapplyActiveRoute then AC.Navigator.ReapplyActiveRoute() end
        end)

    CreateCheckbox(content, L["检测到 Polestar / Shortest Path Forever 时优先联动地形寻路"],
        L["已装外部地形寻路插件时自动移交路线并隐藏本插件箭头防重叠，关闭则使用内置道路线（/ft nav bridge）"], "navExternalBridge", -704, function()
            if AC.Navigator and AC.Navigator.ReapplyActiveRoute then AC.Navigator.ReapplyActiveRoute() end
        end)

    CreateCheckbox(content, L["在大地图标注当前区域未探索点（点击直接导航）"],
        L["打开暴雪世界地图时以暗金图钉标出尚未探索的子区域，左键点击即可规划道路导航（/ft nav pins）"], "navWorldPins", -742, function()
            if AC.Navigator and AC.Navigator.RefreshWorldMapPins then AC.Navigator.RefreshWorldMapPins() end
        end)

    local function AddBtn(label, x, y, w, fn)
        local b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        b:SetSize(w, 24)
        b:SetPoint("TOPLEFT", x, y)
        b:SetText(label)
        b:SetScript("OnClick", fn)
        return b
    end

    -- Unified Audio & Sound Effects Section
    local soundHeader = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    soundHeader:SetPoint("TOPLEFT", 20, -786)
    soundHeader:SetText(L["|cFFF0CB7E音效与听觉反馈|r"])

    local soundSubChecks = {}
    local soundChannelLabel = nil
    local function SyncSoundSubControls()
        local enabled = AC.GetSetting("alertSound") == true
        for i = 1, #soundSubChecks do
            local cb = soundSubChecks[i]
            if enabled then
                cb:Enable()
                cb:SetAlpha(1.0)
            else
                cb:Disable()
                cb:SetAlpha(0.45)
            end
        end
        if soundChannelLabel then
            local curCh = AC.GetSetting("soundChannel") or "SFX"
            soundChannelLabel:SetText(string.format(L["音量通道（当前：%s）："], curCh))
        end
    end

    local masterSoundCb = CreateCheckbox(content,
        L["开启 ForeverTale 全局音效（暴雪原生提示音 · 智能防刷屏）"],
        L["支持按场景分组控制；宿敌预警与长途航旅落地在 SFX 模式下自动升至主音量防漏听"],
        "alertSound", -808, function()
            SyncSoundSubControls()
        end)

    table.insert(soundSubChecks, CreateCompactCheckbox(content, L["荣耀与成就（印章/传承/首杀）"], "soundGlory", 42, -850))
    table.insert(soundSubChecks, CreateCompactCheckbox(content, L["雷达与安全（宿敌/爆本/长途落地）"], "soundRadar", 305, -850))
    table.insert(soundSubChecks, CreateCompactCheckbox(content, L["轻提示反馈（外观+1/探索/冲刺）"], "soundSubtle", 42, -876))
    table.insert(soundSubChecks, CreateCompactCheckbox(content, L["手账界面触感（翻书/盖章/试衣）"], "soundUI", 305, -876))
    table.insert(soundSubChecks, CreateCompactCheckbox(content, L["战斗中静默非紧急音效（仅放行宿敌/爆本/成就）"], "soundCombatMute", 42, -902))

    soundChannelLabel = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    soundChannelLabel:SetPoint("TOPLEFT", 44, -938)
    soundChannelLabel:SetTextColor(0.85, 0.78, 0.62)
    soundChannelLabel:SetText(L["音量通道（当前：SFX）："])

    local function SelectSoundChannel(ch)
        if AC.Audio and AC.Audio.SetChannel then
            AC.Audio.SetChannel(ch)
            SyncSoundSubControls()
            AC.Audio.Play("ui_save", { force = true, channel = ch })
            AC.Print(string.format(L["音效通道已切换为 |cFFF0CB7E%s|r。"], ch))
        end
    end
    AddBtn(L["SFX 推荐"], 204, -932, 78, function() SelectSoundChannel("SFX") end)
    AddBtn("Master", 288, -932, 68, function() SelectSoundChannel("Master") end)
    AddBtn("Dialog", 362, -932, 68, function() SelectSoundChannel("Dialog") end)
    AddBtn(L["试听音效"], 442, -932, 84, function()
        if AC.Audio and AC.Audio.PreviewCycle then AC.Audio.PreviewCycle() end
    end)

    -- Auto-Screenshot Section
    local shotHeader = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    shotHeader:SetPoint("TOPLEFT", 20, -980)
    shotHeader:SetText(L["|cFFF0CB7E高光时刻自动截图|r"])

    local autoShotSubChecks = {}
    local function SyncAutoShotSubControls()
        local enabled = AC.GetSetting("autoScreenshot") == true
        for i = 1, #autoShotSubChecks do
            local cb = autoShotSubChecks[i]
            if enabled then
                cb:Enable()
                cb:SetAlpha(1.0)
            else
                cb:Disable()
                cb:SetAlpha(0.45)
            end
        end
    end

    local masterShotCb = CreateCheckbox(content,
        L["开启关键时刻自动截图（默认关闭，保存至 Screenshots 文件夹）"],
        L["按下方勾选自动留影 · 内置 10 秒防连拍冷却，不隐藏游戏界面"],
        "autoScreenshot", -1002, function(checked)
            SyncAutoShotSubControls()
            if checked then
                AC.Print(L["关键时刻自动截图已|cFF4ADE80开启|r（照片保存于魔兽 Screenshots 目录，可按需勾选具体事件）。"])
            end
        end)

    table.insert(autoShotSubChecks, CreateCompactCheckbox(content, L["升级瞬间"], "autoShotLevelUp", 42, -1044))
    table.insert(autoShotSubChecks, CreateCompactCheckbox(content, L["传承成就与地图制霸"], "autoShotHeritage", 305, -1044))
    table.insert(autoShotSubChecks, CreateCompactCheckbox(content, L["副本尾王首杀"], "autoShotBossFirst", 42, -1070))
    table.insert(autoShotSubChecks, CreateCompactCheckbox(content, L["副本全部首领击杀"], "autoShotBossAll", 305, -1070))
    table.insert(autoShotSubChecks, CreateCompactCheckbox(content, L["野外首次击杀敌对玩家"], "autoShotPvpFirstKill", 42, -1096))
    table.insert(autoShotSubChecks, CreateCompactCheckbox(content, L["野外复仇反杀宿敌"], "autoShotPvpRevenge", 305, -1096))

    local shotHint = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    shotHint:SetPoint("TOPLEFT", content, "TOPLEFT", 46, -1126)
    shotHint:SetWidth(515)
    shotHint:SetJustifyH("LEFT")
    shotHint:SetWordWrap(true)
    shotHint:SetTextColor(0.60, 0.58, 0.52)
    shotHint:SetText(L["PvP 截图仅限野外并自动排除战场与副本；每名敌对玩家首次击杀仅拍一次，复仇按冷却留影。"])

    -- Quick Tools Section
    local advLabel = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    advLabel:SetPoint("TOPLEFT", 20, -1164)
    advLabel:SetText(L["|cFFF0CB7E旅行手账快捷工具|r"])

    AddBtn(L["打开旅行手账"], 20, -1190, 108, function()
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
    end)
    AddBtn(L["生成手账卡片"], 136, -1190, 118, function() if AC.ShowPoster then AC.ShowPoster() end end)
    AddBtn(L["晒数据到公会"], 262, -1190, 108, function()
        if AC.Alerts and AC.Alerts.ShareSummaryToChat then
            AC.Alerts.ShareSummaryToChat("GUILD")
        end
    end)
    AddBtn(L["查看更新日志"], 378, -1190, 108, function()
        if AC.ShowChangelog then AC.ShowChangelog(false) end
    end)

    AddBtn(L["导出文字日志"], 20, -1222, 108, function() if AC.OpenExportDialog then AC.OpenExportDialog() end end)
    AddBtn(L["清理旧流水瘦身"], 136, -1222, 118, function()
        if AC.PruneSavedVariables then
            local n = AC.PruneSavedVariables(120)
            AC.Print(string.format(L["已清理 %d 条历史流水，汇总统计、里程碑与随笔完整保留。"], n))
        end
    end)
    AddBtn(L["重看新手导览"], 262, -1222, 108, function()
        AC.SetSetting("onboardingDone", false)
        if AC.OpenTab then AC.OpenTab("overview") end
    end)
    AddBtn(L["反馈与建议"], 378, -1222, 108, function()
        if AC.ShowFeedbackDialog then AC.ShowFeedbackDialog() end
    end)

    -- Visual Skin & Micro-Motion Section (Zero-Cost Live Hot-Switch!)
    local skinLabel = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    skinLabel:SetPoint("TOPLEFT", 20, -1262)
    skinLabel:SetTextColor(0.85, 0.78, 0.62)
    skinLabel:SetText(L["典籍皮肤："])

    AddBtn(L["黑曜鎏金典籍"], 96, -1256, 112, function()
        if AC.Theme and AC.Theme.SetTheme then AC.Theme.SetTheme("obsidian") end
    end)
    AddBtn(L["经典羊皮手账"], 214, -1256, 112, function()
        if AC.Theme and AC.Theme.SetTheme then AC.Theme.SetTheme("parchment") end
    end)
    CreateCompactCheckbox(content, L["减弱界面微动效"], "reducedMotion", 344, -1256)

    local langLabel = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    langLabel:SetPoint("TOPLEFT", 20, -1302)
    langLabel:SetTextColor(0.85, 0.78, 0.62)
    langLabel:SetText(L["界面语言："])

    local function SwitchLang(mode, labelText)
        if AC.SetLocaleOverride then
            AC.SetLocaleOverride(mode)
            AC.Print(string.format(L["语言已切换为 %s（部分静态标签 /reload 后完全刷新）。"], labelText))
        end
    end
    AddBtn(L["自动"], 96, -1296, 68, function() SwitchLang("auto", L["自动"]) end)
    AddBtn("简体中文", 170, -1296, 78, function() SwitchLang("zh", "简体中文") end)
    AddBtn("English", 254, -1296, 78, function() SwitchLang("en", "English") end)

    panel.perfText = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.perfText:SetPoint("TOPLEFT", 350, -1302)
    panel.perfText:SetTextColor(0.62, 0.72, 0.62)

    local communityHint = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    communityHint:SetPoint("TOPLEFT", 20, -1344)
    communityHint:SetWidth(520)
    communityHint:SetJustifyH("LEFT")
    communityHint:SetTextColor(0.64, 0.76, 0.74)
    communityHint:SetText(L["社区与反馈：CurseForge #1844755 · GitHub Tigerioo/ForeverTale（点击上方「反馈与建议」或输入 /ft feedback 复制链接）"])

    panel:SetScript("OnShow", function(self)
        masterSoundCb:SetChecked(AC.GetSetting("alertSound") == true)
        SyncSoundSubControls()
        masterShotCb:SetChecked(AC.GetSetting("autoScreenshot") == true)
        SyncAutoShotSubControls()
        local st = AC.GetPerformanceStats()
        self.perfText:SetText(string.format(L["占用 %.1f KB · 已记录 %d 条"], st.memKB, st.storedRows))
    end)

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
