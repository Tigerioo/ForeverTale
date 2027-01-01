-- ForeverTale: Retail 12.0-Native Blizzard Settings Panel (ESC -> Options -> AddOns)
-- Clean scrollable canvas with all v0.4.0 Living 3D Codex toggles.

local _, AT = ...
local L = AT.L

local SettingsMod = {}
AT.Settings = SettingsMod

local settingsCategory = nil
local settingsPanel = nil

function SettingsMod.Build()
    if settingsPanel then return settingsPanel end
    local Charts = AT.Charts

    local panel = CreateFrame("Frame", "ForeverTaleSettingsPanel")
    panel.name = "ForeverTale · " .. L["艾泽拉斯永恒手账"]

    local scroll = Charts.CreateScrollArea(panel, 600, 540)
    scroll:SetPoint("TOPLEFT", 10, -10)
    scroll:SetPoint("BOTTOMRIGHT", -10, 10)
    local content = scroll.content

    local title = content:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 10, -6)
    title:SetText(string.format("|cFFF0CB7EForeverTale|r · %s  |cFF9CA3AFv%s|r", L["艾泽拉斯永恒手账"], AT.VERSION))

    local sub = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -5)
    sub:SetText("输入 /ft 打开手账主面板 · 勾选即时生效")
    sub:SetTextColor(0.72, 0.68, 0.60)

    local y = -50
    local function AddToggle(label, desc, key, onChange)
        local cb = Charts.CreateCheckbox(content, label, desc,
            key == "hudMode" and (AT.GetSetting("hudMode") ~= "off") or (AT.GetSetting(key) == true),
            function(checked)
                if key == "hudMode" then
                    AT.SetSetting("hudMode", checked and "card" or "off")
                    if AT.HUD and AT.HUD.Refresh then AT.HUD.Refresh() end
                else
                    AT.SetSetting(key, checked)
                end
                if onChange then onChange(checked) end
            end)
        cb:SetPoint("TOPLEFT", 12, y)
        y = y - (desc and 42 or 26)
        return cb
    end

    AddToggle("显示屏幕旅伴小卡片（HUD）", "满级显示评分/低保/商栈，升级期间自动切为经验与探索进度", "hudMode")
    AddToggle("锁定屏幕旅伴位置", "防止误拖移动（也可直接右键小卡片快速锁定）", "hudLocked")
    AddToggle("进入战斗自动淡出旅伴小卡片", "战斗时自动半透明，脱战恢复", "hudCombatFade")
    AddToggle("高光时刻弹出荣耀横幅", "怨念圆梦、大秘境新高、团本首杀、火漆晋阶与追踪成就达成时顶部提醒", "alertBanner")
    AddToggle("跨战团「故人重逢」战友提醒", "与昔日并肩过的副本战友隔 6 小时再遇时轻声提醒（团本自动合并防刷屏）", "alertCompanionReunion")
    AddToggle("赛季装等时光镜自动留影", "装等跃升 +5、升级或领取宏伟宝库装备时自动抓拍 16 槽装备快照", "autoSeasonSnapshot")
    AddToggle("新版上线弹出更新日志", "每次更新版本后首次登录弹出一次更新亮点说明（战斗中自动延后）", "showUpdatePopup")
    AddToggle("提示音效", "配合荣耀横幅播放提示音", "alertSound")
    AddToggle("聊天框显示稀有掉落计次", "自动记录首领击杀或指定 NPC 拾取后，在聊天框显示进度", "dropAttemptMessages")
    AddToggle("稀有掉落大字提醒与一键大喊", "自动计次时在屏幕上方显示 8 秒，仅点击「大喊」后附近玩家可见", "dropAttemptBanner", function(enabled)
        if not enabled and AT.HUD then AT.HUD.ClearDropNotices() end
    end)
    AddToggle("在物品和 NPC 提示框中显示掉落追踪", "仅显示已添加的目标，可用 /ft rarity 管理", "dropTooltips")
    AddToggle("记录野外战争模式时长", "在「艾泽浮生录」中统计战争模式野外活跃时间", "warModeLightTrack")
    AddToggle("开启关键时刻自动截图", "自动保存至魔兽 Screenshots 目录（10 秒防连拍冷却）", "autoScreenshot")
    AddToggle("  └ 怨念坐骑/稀有掉落圆梦留影", nil, "autoShotGrudge")
    AddToggle("  └ 大秘境个人新高限时留影", nil, "autoShotMplusRecord")
    AddToggle("  └ 宏伟宝库领取装备留影", nil, "autoShotVault")
    AddToggle("  └ 钉选成就与地图探索留影", nil, "autoShotExplore")

    local btnOpen = Charts.CreatePillButton(content, "打开手账主面板 (/ft)", 152, 26, function()
        if AT.UI and AT.UI.Toggle then AT.UI.Toggle(true) end
    end, true)
    btnOpen:SetPoint("TOPLEFT", 12, y - 6)

    local btnPost = Charts.CreatePillButton(content, "生成旅行手账卡片", 138, 26, function()
        if AT.Poster and AT.Poster.Toggle then AT.Poster.Toggle("season") end
    end)
    btnPost:SetPoint("LEFT", btnOpen, "RIGHT", 8, 0)

    local btnLog = Charts.CreatePillButton(content, "查看版本更新日志", 132, 26, function()
        if AT.Changelog and AT.Changelog.ShowHistory then AT.Changelog.ShowHistory() end
    end)
    btnLog:SetPoint("LEFT", btnPost, "RIGHT", 8, 0)

    local btnAudit = Charts.CreatePillButton(content, "运行诊断 (/ft audit)", 132, 26, function()
        if AT.Audit and AT.Audit.ShowModal then AT.Audit.ShowModal() end
    end)
    btnAudit:SetPoint("LEFT", btnLog, "RIGHT", 8, 0)

    scroll:SetContentHeight(math.abs(y) + 58)

    if Settings and type(Settings.RegisterCanvasLayoutCategory) == "function" then
        local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, panel, panel.name)
        if ok and cat then
            settingsCategory = cat
            pcall(Settings.RegisterAddOnCategory, cat)
        end
    end

    settingsPanel = panel
    return panel
end

function SettingsMod.Open()
    SettingsMod.Build()
    if Settings and type(Settings.OpenToCategory) == "function" and settingsCategory then
        local ok = pcall(Settings.OpenToCategory, settingsCategory.ID or settingsCategory)
        if ok then return end
    end
    AT.Print("请在 ESC -> 选项 -> 插件 -> ForeverTale 中调整设置。")
end
