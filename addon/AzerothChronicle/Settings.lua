-- Azeroth Chronicle: Native Blizzard Settings Panel (ESC -> Options -> AddOns)
-- Matches top-tier addon usability: zero slash-command memorization required.

local _, AC = ...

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
        sub:SetPoint("TOPLEFT", cb, "BOTTOMLEFT", 28, -2)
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

local function BuildSettingsPanel()
    if AC.settingsPanel then
        return AC.settingsPanel
    end

    local panel = CreateFrame("Frame", "AzerothChronicleSettingsPanel")
    panel.name = "艾泽拉斯行纪"

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 18, -18)
    title:SetText(string.format("|cFFF0CB7EAzeroth Chronicle · 艾泽拉斯行纪|r  |cFF9CA3AFv%s|r", AC.VERSION))

    local sub = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetTextColor(0.75, 0.72, 0.66)
    sub:SetText("零 CLEU 高性能本地成长伴侣 · 勾选即刻生效，所有数据 100% 本地落盘")

    CreateCheckbox(panel, "显示常驻「迷你圆环伴侣块 HUD」（方案 B）",
        "在小地图下方展示当前等级圆环、地图停留、本级耗时与预计升级倒计时", "hudMode", -64)

    CreateCheckbox(panel, "锁定伴侣块 HUD 位置",
        "开启后防止左键误拖移动位置（也可在伴侣块上直接右键锁定）", "hudLocked", -114)

    CreateCheckbox(panel, "战斗中伴侣块自动淡出",
        "进入战斗时自动降至 32% 透明度，脱战恢复，打本零视野干扰", "hudCombatFade", -164)

    CreateCheckbox(panel, "Tier 1 · 升级 & 首领首杀仪式纪念确认框",
        "战斗中自动暂存队列，脱战 1.5 秒后居中弹出，支持选填心情与一键留影", "alertCeremony", -218)

    CreateCheckbox(panel, "Tier 2 · 重要事件横幅（宿敌复仇 / 财富破百 / 蓝紫装突破 / 任务里程碑）",
        "屏幕上方 8 秒倒计时横幅，鼠标悬停暂停倒计时", "alertBanner", -268)

    CreateCheckbox(panel, "Tier 3 · 顺路探索雷达（当前地图探索 ≥ 75% 且剩 1~3 点时提醒）",
        "紧贴伴侣块提醒你顺路踩亮最后几个探索点，轻松点亮无限服传承挑战", "alertExploreRadar", -318)

    CreateCheckbox(panel, "仪式弹窗播放轻量提示音",
        "仅在 Tier 1 升级或首领首杀纪念弹出时播放暴雪原生柔和音效", "alertSound", -368)

    CreateCheckbox(panel, "升级 / 首领首杀时自动截屏留念",
        "开启后升级瞬间自动调用暴雪截图，本机同步时自动关联至时间轴", "autoScreenshotOnLevelUp", -418)

    -- Test Preview & Maintenance Buttons
    local actionLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    actionLabel:SetPoint("TOPLEFT", 20, -476)
    actionLabel:SetText("|cFFF0CB7E效果预览与维护工具|r")

    local function AddBtn(label, x, y, w, fn)
        local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        b:SetSize(w, 24)
        b:SetPoint("TOPLEFT", x, y)
        b:SetText(label)
        b:SetScript("OnClick", fn)
        return b
    end

    AddBtn("预览升级确认框", 20, -502, 126, function() if AC.Alerts then AC.Alerts.RunTest("levelup") end end)
    AddBtn("预览宿敌横幅", 154, -502, 114, function() if AC.Alerts then AC.Alerts.RunTest("banner") end end)
    AddBtn("预览微气泡", 276, -502, 100, function() if AC.Alerts then AC.Alerts.RunTest("pill") end end)
    AddBtn("打开主面板", 384, -502, 96, function() if AC.ToggleUI then AC.ToggleUI() end end)

    panel.perfText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.perfText:SetPoint("TOPLEFT", 20, -540)
    panel.perfText:SetTextColor(0.60, 0.78, 0.64)

    panel:SetScript("OnShow", function(self)
        local st = AC.GetPerformanceStats()
        self.perfText:SetText(string.format(
            "性能自检：插件内存 %.1f KB  |  已处理事件 %d  |  存档条目 %d  |  CLEU 战斗日志：已关闭（0 帧率损耗）",
            st.memKB, st.events, st.storedRows
        ))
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
        AC.Print("请按 ESC -> 选项 -> 插件 -> 艾泽拉斯行纪 打开设置。")
    end
end

AC.RegisterEvent("PLAYER_LOGIN", function()
    BuildSettingsPanel()
end)
