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
    content:SetSize(580, 892)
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

    CreateCheckbox(content, L["锁定屏幕小卡片位置"],
        L["防止误拖移动位置（也可直接右键小卡片快速锁定）"], "hudLocked", -96)

    CreateCheckbox(content, L["战斗中小卡片自动淡出"],
        L["进入战斗时自动变半透明，脱战恢复"], "hudCombatFade", -134)

    CreateCheckbox(content, L["顺路探索提醒（进度 ≥ 75% 且仅剩 1–3 处时）"],
        L["经过快探索完的地图时轻声提示尚缺地点"], "alertExploreRadar", -172)

    CreateCheckbox(content, L["宿敌现身全屏高亮预警（狭路相逢雷达）"],
        L["江湖恩怨录中的敌对阵营玩家进入视野时，全屏猩红脉冲 + 警报横幅提醒"], "alertRivalRadar", -210)

    CreateCheckbox(content, L["故人重逢提醒（再次与昔日副本/组队战友同行时提示）"],
        L["隔日或跨月再次遇到老队友时，轻声提醒上次何时与他一起打过哪个副本"], "alertCompanionReunion", -248)

    CreateCheckbox(content, L["高光里程碑与达成传承时弹出荣耀横幅"],
        L["屏幕上方 8 秒横幅，支持一键写随笔或生成旅行手账卡片"], "alertBanner", -286)

    CreateCheckbox(content, L["上线导览与顺路提示气泡"],
        L["上线后轻声播报旅途摘要与附近可顺路探索的地图"], "alertPill", -324)

    CreateCheckbox(content, L["开启升级与尾王首杀纪念弹窗（默认关闭，按需勾选）"],
        L["升级或击杀副本尾王脱战后弹出纪念卡片，小首领不打扰"], "alertCeremony", -362)

    CreateCheckbox(content, L["轻柔提示音"],
        L["达成里程碑、传承或宿敌现身时播放暴雪原生提示音"], "alertSound", -400)

    CreateCheckbox(content, L["向公会播报升级 / 传承 / 尾王首杀 / 目标达成（防刷屏）"],
        L["高光时刻向公会发送轻量报喜（20秒冷却，默认开启；可输入 /ft announce off 关闭）"], "guildAnnounce", -438)

    CreateCheckbox(content, L["版本更新后上线自动弹出更新日志"],
        L["新版本发布后首次上线提醒新功能（每版全战网仅弹一次，也可随时手动查看）"], "showUpdatePopup", -476)

    -- Auto-Screenshot Section
    local shotHeader = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    shotHeader:SetPoint("TOPLEFT", 20, -520)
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
        "autoScreenshot", -542, function(checked)
            SyncAutoShotSubControls()
            if checked then
                AC.Print(L["关键时刻自动截图已|cFF4ADE80开启|r（照片保存于魔兽 Screenshots 目录，可按需勾选具体事件）。"])
            end
        end)

    table.insert(autoShotSubChecks, CreateCompactCheckbox(content, L["升级瞬间"], "autoShotLevelUp", 42, -584))
    table.insert(autoShotSubChecks, CreateCompactCheckbox(content, L["传承成就与地图制霸"], "autoShotHeritage", 305, -584))
    table.insert(autoShotSubChecks, CreateCompactCheckbox(content, L["副本尾王首杀"], "autoShotBossFirst", 42, -610))
    table.insert(autoShotSubChecks, CreateCompactCheckbox(content, L["副本全部首领击杀"], "autoShotBossAll", 305, -610))
    table.insert(autoShotSubChecks, CreateCompactCheckbox(content, L["野外首次击杀敌对玩家"], "autoShotPvpFirstKill", 42, -636))
    table.insert(autoShotSubChecks, CreateCompactCheckbox(content, L["野外复仇反杀宿敌"], "autoShotPvpRevenge", 305, -636))

    local shotHint = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    shotHint:SetPoint("TOPLEFT", content, "TOPLEFT", 46, -666)
    shotHint:SetWidth(515)
    shotHint:SetJustifyH("LEFT")
    shotHint:SetWordWrap(true)
    shotHint:SetTextColor(0.60, 0.58, 0.52)
    shotHint:SetText(L["PvP 截图仅限野外并自动排除战场与副本；每名敌对玩家首次击杀仅拍一次，复仇按冷却留影。"])

    -- Quick Tools Section
    local advLabel = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    advLabel:SetPoint("TOPLEFT", 20, -704)
    advLabel:SetText(L["|cFFF0CB7E旅行手账快捷工具|r"])

    local function AddBtn(label, x, y, w, fn)
        local b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        b:SetSize(w, 24)
        b:SetPoint("TOPLEFT", x, y)
        b:SetText(label)
        b:SetScript("OnClick", fn)
        return b
    end

    AddBtn(L["打开旅行手账"], 20, -730, 108, function() if AC.ToggleUI then AC.ToggleUI() end end)
    AddBtn(L["生成手账卡片"], 136, -730, 118, function() if AC.ShowPoster then AC.ShowPoster() end end)
    AddBtn(L["晒数据到公会"], 262, -730, 108, function()
        if AC.Alerts and AC.Alerts.ShareSummaryToChat then
            AC.Alerts.ShareSummaryToChat("GUILD")
        end
    end)
    AddBtn(L["查看更新日志"], 378, -730, 108, function()
        if AC.ShowChangelog then AC.ShowChangelog(false) end
    end)

    AddBtn(L["导出文字日志"], 20, -762, 108, function() if AC.OpenExportDialog then AC.OpenExportDialog() end end)
    AddBtn(L["清理旧流水瘦身"], 136, -762, 118, function()
        if AC.PruneSavedVariables then
            local n = AC.PruneSavedVariables(120)
            AC.Print(string.format(L["已清理 %d 条历史流水，汇总统计、里程碑与随笔完整保留。"], n))
        end
    end)
    AddBtn(L["重看新手导览"], 262, -762, 108, function()
        AC.SetSetting("onboardingDone", false)
        if AC.OpenTab then AC.OpenTab("overview") end
    end)
    AddBtn(L["反馈与建议"], 378, -762, 108, function()
        if AC.ShowFeedbackDialog then AC.ShowFeedbackDialog() end
    end)

    local langLabel = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    langLabel:SetPoint("TOPLEFT", 20, -802)
    langLabel:SetTextColor(0.85, 0.78, 0.62)
    langLabel:SetText(L["界面语言："])

    local function SwitchLang(mode, labelText)
        if AC.SetLocaleOverride then
            AC.SetLocaleOverride(mode)
            AC.Print(string.format(L["语言已切换为 %s（部分静态标签 /reload 后完全刷新）。"], labelText))
        end
    end
    AddBtn(L["自动"], 96, -796, 68, function() SwitchLang("auto", L["自动"]) end)
    AddBtn("简体中文", 170, -796, 78, function() SwitchLang("zh", "简体中文") end)
    AddBtn("English", 254, -796, 78, function() SwitchLang("en", "English") end)

    panel.perfText = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.perfText:SetPoint("TOPLEFT", 350, -802)
    panel.perfText:SetTextColor(0.62, 0.72, 0.62)

    local communityHint = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    communityHint:SetPoint("TOPLEFT", 20, -840)
    communityHint:SetWidth(520)
    communityHint:SetJustifyH("LEFT")
    communityHint:SetTextColor(0.64, 0.76, 0.74)
    communityHint:SetText(L["社区与反馈：CurseForge #1844755 · GitHub Tigerioo/ForeverTale（点击上方「反馈与建议」或输入 /ft feedback 复制链接）"])

    panel:SetScript("OnShow", function(self)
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
    BuildSettingsPanel()
    if Settings and Settings.OpenToCategory and settingsCategory and settingsCategory.GetID then
        pcall(Settings.OpenToCategory, settingsCategory:GetID())
    elseif InterfaceOptionsFrame_OpenToCategory and AC.settingsPanel then
        pcall(InterfaceOptionsFrame_OpenToCategory, AC.settingsPanel)
    else
        AC.Print(L["请按 ESC -> 选项 -> 插件 -> ForeverTale 打开设置。"])
    end
end

AC.RegisterEvent("PLAYER_LOGIN", function()
    BuildSettingsPanel()
end)
