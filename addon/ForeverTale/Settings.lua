-- ForeverTale (无限物语): Native Blizzard Settings Panel (ESC -> Options -> AddOns)
-- Clean player-facing toggles on top; journal utilities neatly separated below.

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

    local panel = CreateFrame("Frame", "ForeverTaleSettingsPanel")
    panel.name = L["无限物语"]

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 18, -18)
    title:SetText(string.format(L["|cFFF0CB7E无限物语 · ForeverTale|r  |cFF9CA3AFv%s|r"], AC.VERSION))

    local sub = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetTextColor(0.75, 0.72, 0.66)
    sub:SetText(L["你的艾泽拉斯旅行日志与冒险统计，勾选即时生效 · 输入 /ft 打开面板"])

    CreateCheckbox(panel, L["显示屏幕旅伴小卡片（HUD）"],
        L["实时展示当前等级进度、地图足迹与已钉选的传承目标"], "hudMode", -56)

    CreateCheckbox(panel, L["锁定屏幕小卡片位置"],
        L["防止误拖移动位置（也可直接右键小卡片快速锁定）"], "hudLocked", -98)

    CreateCheckbox(panel, L["战斗中小卡片自动淡出"],
        L["进入战斗时自动变半透明，脱战恢复"], "hudCombatFade", -140)

    CreateCheckbox(panel, L["顺路探索提醒（进度 ≥ 75% 且仅剩 1–3 处时）"],
        L["经过快探索完的地图时轻声提示尚缺地点"], "alertExploreRadar", -182)

    CreateCheckbox(panel, L["高光里程碑与达成传承时弹出荣耀横幅"],
        L["屏幕上方 8 秒横幅，支持一键写随笔或生成旅行手账卡片"], "alertBanner", -224)

    CreateCheckbox(panel, L["上线导览与顺路提示气泡"],
        L["上线后轻声播报旅途摘要与附近可顺路探索的地图"], "alertPill", -266)

    CreateCheckbox(panel, L["开启升级与首杀纪念弹窗（默认关闭，按需勾选）"],
        L["升级或首杀脱战后弹出纪念卡片，方便立刻写一句心情随笔"], "alertCeremony", -308)

    CreateCheckbox(panel, L["轻柔提示音"],
        L["达成里程碑或传承时播放暴雪原生柔和提示音"], "alertSound", -350)

    CreateCheckbox(panel, L["向公会播报升级 / 传承 / 首杀 / 达成目标（防刷屏）"],
        L["自动向公会发送一句轻量报喜（20秒冷却，默认关闭按需开启；也可用 /ft share 手动分享）"], "guildAnnounce", -392)

    local advLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    advLabel:SetPoint("TOPLEFT", 20, -444)
    advLabel:SetText(L["|cFFF0CB7E旅行日志快捷工具|r"])

    local function AddBtn(label, x, y, w, fn)
        local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        b:SetSize(w, 24)
        b:SetPoint("TOPLEFT", x, y)
        b:SetText(label)
        b:SetScript("OnClick", fn)
        return b
    end

    AddBtn(L["打开旅行日志"], 20, -470, 108, function() if AC.ToggleUI then AC.ToggleUI() end end)
    AddBtn(L["生成手账卡片"], 136, -470, 108, function() if AC.ShowPoster then AC.ShowPoster() end end)
    AddBtn(L["晒数据到公会"], 252, -470, 108, function()
        if AC.Alerts and AC.Alerts.ShareSummaryToChat then
            AC.Alerts.ShareSummaryToChat("GUILD")
        end
    end)
    AddBtn(L["预览高光横幅"], 368, -470, 108, function()
        if AC.Alerts then
            AC.Alerts.NotifyBanner({
                icon = "Interface\\Icons\\INV_Misc_Book_09",
                title = L["★ 旅途高光：探索西部荒野达成！"],
                subtitle = L["预览效果 · 点击右侧按钮即可写一句随笔或生成手账卡片"],
                accent = "teal",
                allowNote = true,
                allowPoster = true,
            })
        end
    end)

    AddBtn(L["导出文字日志"], 20, -502, 108, function() if AC.OpenExportDialog then AC.OpenExportDialog() end end)
    AddBtn(L["清理旧流水瘦身"], 136, -502, 118, function()
        if AC.PruneSavedVariables then
            local n = AC.PruneSavedVariables(120)
            AC.Print(string.format(L["已清理 %d 条历史流水，汇总统计、里程碑与随笔完整保留。"], n))
        end
    end)
    AddBtn(L["重看新手导览"], 262, -502, 108, function()
        AC.SetSetting("onboardingDone", false)
        if AC.OpenTab then AC.OpenTab("overview") end
    end)

    local langLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    langLabel:SetPoint("TOPLEFT", 20, -542)
    langLabel:SetTextColor(0.85, 0.78, 0.62)
    langLabel:SetText(L["界面语言："])

    local function SwitchLang(mode, labelText)
        if AC.SetLocaleOverride then
            AC.SetLocaleOverride(mode)
            AC.Print(string.format(L["语言已切换为 %s（部分静态标签 /reload 后完全刷新）。"], labelText))
        end
    end
    AddBtn(L["自动"], 96, -536, 68, function() SwitchLang("auto", L["自动"]) end)
    AddBtn("简体中文", 170, -536, 78, function() SwitchLang("zh", "简体中文") end)
    AddBtn("English", 254, -536, 78, function() SwitchLang("en", "English") end)

    panel.perfText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.perfText:SetPoint("TOPLEFT", 380, -508)
    panel.perfText:SetTextColor(0.62, 0.72, 0.62)

    panel:SetScript("OnShow", function(self)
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
        AC.Print(L["请按 ESC -> 选项 -> 插件 -> 无限物语 打开设置。"])
    end
end

AC.RegisterEvent("PLAYER_LOGIN", function()
    BuildSettingsPanel()
end)
