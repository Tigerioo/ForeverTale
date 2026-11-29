-- Azeroth Chronicle: Native Blizzard Settings Panel (ESC -> Options -> AddOns)
-- Clean player-facing toggles on top; advanced/maintenance utilities neatly separated below.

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
    panel.name = "无限服传承助手"

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 18, -18)
    title:SetText(string.format("|cFFF0CB7E无限服传承助手 · 艾泽拉斯行纪|r  |cFF9CA3AFv%s|r", AC.VERSION))

    local sub = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetTextColor(0.75, 0.72, 0.66)
    sub:SetText("勾选即可实时生效，输入 /ac 打开传承图鉴")

    CreateCheckbox(panel, "显示屏幕小卡片（HUD）",
        "在小地图旁实时展示钉选传承进度或当前地图探索进度", "hudMode", -60)

    CreateCheckbox(panel, "锁定屏幕小卡片位置",
        "防止误拖移动位置（也可直接右键小卡片快速锁定）", "hudLocked", -108)

    CreateCheckbox(panel, "战斗中小卡片自动淡出",
        "进入战斗时自动变半透明，脱战恢复", "hudCombatFade", -156)

    CreateCheckbox(panel, "顺路探索提醒（进度 ≥ 75% 且仅剩 1–3 处时）",
        "自动提醒你还差哪几个地点即可点亮当前地图传承", "alertExploreRadar", -208)

    CreateCheckbox(panel, "达成传承时弹出荣耀横幅（支持一键生成战报）",
        "屏幕上方 8 秒横幅，鼠标移上去可暂停倒计时", "alertBanner", -256)

    CreateCheckbox(panel, "登录推荐与顺路提醒气泡",
        "上线后一句话告诉你现在去哪里最容易点亮新传承", "alertPill", -304)

    CreateCheckbox(panel, "开启升级纪念弹窗（默认关闭，按需勾选）",
        "升级脱战后弹出升级纪念卡片与随笔输入框", "alertCeremony", -352)

    CreateCheckbox(panel, "达成提示音与升级自动截屏",
        "播放暴雪原生柔和提示音", "alertSound", -400)

    -- Advanced / Maintenance Section (Developer tools tucked away here cleanly)
    local advLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    advLabel:SetPoint("TOPLEFT", 20, -456)
    advLabel:SetText("|cFFF0CB7E高级维护与工具|r")

    local function AddBtn(label, x, y, w, fn)
        local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        b:SetSize(w, 24)
        b:SetPoint("TOPLEFT", x, y)
        b:SetText(label)
        b:SetScript("OnClick", fn)
        return b
    end

    AddBtn("打开传承图鉴", 20, -482, 108, function() if AC.ToggleUI then AC.ToggleUI() end end)
    AddBtn("生成战报卡片", 136, -482, 108, function() if AC.ShowPoster then AC.ShowPoster() end end)
    AddBtn("预览达成横幅", 252, -482, 108, function()
        if AC.Alerts then
            AC.Alerts.NotifyBanner({
                icon = "Interface\\Icons\\INV_Misc_Map_01",
                title = "★ 达成传承：探索西部荒野！",
                subtitle = "预览效果 · 点击右侧按钮即可生成战报分享",
                accent = "teal",
                allowNote = true,
                allowPoster = true,
            })
        end
    end)
    AddBtn("重看新手引导", 368, -482, 108, function()
        AC.SetSetting("onboardingDone", false)
        if AC.OpenTab then AC.OpenTab("catalog") end
    end)

    AddBtn("导出文本记录", 20, -514, 108, function() if AC.OpenExportDialog then AC.OpenExportDialog() end end)
    AddBtn("清理旧流水瘦身", 136, -514, 118, function()
        if AC.PruneSavedVariables then
            local n = AC.PruneSavedVariables(120)
            AC.Print(string.format("已清理 %d 条历史流水，传承与随笔完整保留。", n))
        end
    end)

    panel.perfText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.perfText:SetPoint("TOPLEFT", 264, -520)
    panel.perfText:SetTextColor(0.62, 0.72, 0.62)

    panel:SetScript("OnShow", function(self)
        local st = AC.GetPerformanceStats()
        self.perfText:SetText(string.format("占用 %.1f KB · 记录 %d 条", st.memKB, st.storedRows))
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
        AC.Print("请按 ESC -> 选项 -> 插件 -> 无限服传承助手 打开设置。")
    end
end

AC.RegisterEvent("PLAYER_LOGIN", function()
    BuildSettingsPanel()
end)
