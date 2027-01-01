-- ForeverTale: Dual-State On-Screen Companion HUD, Minimap Button & Celebratory Glory Banner
-- Zero idle OnUpdate! Driven by throttled event refreshes and 30s heartbeat.

local _, AT = ...
local L = AT.L

local HUD = {}
AT.HUD = HUD

local hudFrame = nil
local bannerFrame = nil
local minimapBtn = nil
local bannerTimerSeq = 0

local function ShowHUDTooltip(owner)
    if not GameTooltip or not AT.char then return end
    local c = AT.char
    local rCnt, mCnt, wCnt = 0, 0, 0
    if AT.Vault then rCnt, mCnt, wCnt = AT.Vault.GetTrackCounts(c) end
    local perks = c.vault and c.vault.perks or { points = 0, maxPoints = 1000 }
    local upgrades = AT.Season and AT.Season.GetUpgradeSuggestions(c) or {}
    local ze = AT.Life and AT.Life.GetCurrentZoneExploration(c) or nil
    local pinned = AT.Grudge and AT.Grudge.GetPinnedTarget() or nil

    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(string.format("|cFFF0CB7EForeverTale · Lv.%d %s|r", c.meta.level or 1, c.meta.className or ""))
    GameTooltip:AddDoubleLine("宏伟宝库：",
        string.format("团本 %d · 大秘 %d · 堡 %d (%d/9)", rCnt, mCnt, wCnt, c.vault.unlockedCount or 0),
        0.76, 0.72, 0.65, 0.43, 0.90, 0.60)
    GameTooltip:AddDoubleLine("本月商栈：",
        string.format("%d / %d", perks.points or 0, perks.maxPoints or 1000),
        0.76, 0.72, 0.65, 0.95, 0.82, 0.48)
    if (c.season and (c.season.score or 0) > 0) and upgrades[1] then
        local u = upgrades[1]
        GameTooltip:AddDoubleLine("短板提分：",
            string.format("%s +%d→+%d 约 +%d 分", u.name, u.currentLevel, u.targetLevel, u.estGain),
            0.76, 0.72, 0.65, 0.80, 0.58, 0.98)
    end
    if pinned then
        local progress = AT.Grudge.GetDropProgress(pinned)
        local status = string.format("累计 %d 次 · 本次 %d 次", progress.total, progress.session)
        GameTooltip:AddDoubleLine("钉选怨念：",
            string.format("%s (%s)", pinned.name, status),
            0.76, 0.72, 0.65, 0.96, 0.76, 0.40)
        if progress.rate then
            GameTooltip:AddDoubleLine("单次设定 / 累计至少一次",
                AT.Grudge.FormatPercent(progress.rate) .. " / " .. AT.Grudge.FormatPercent(progress.chance))
        end
    end
    if ze then
        local zStr = ze.completed and "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12:0:0|t 全图探索完成"
            or string.format("%s %d/%d · 缺 %s", ze.zone, ze.cur, ze.max, (ze.missing and ze.missing[1]) or "")
        GameTooltip:AddDoubleLine("当前探索：", zStr, 0.76, 0.72, 0.65, 0.45, 0.90, 0.86)
    end
    GameTooltip:AddDoubleLine("本次会话：",
        string.format("净收支 %s · 任务 %d", AT.FormatSignedGoldCompact(AT.state.sessionGoldDelta or 0), AT.state.sessionQuests or 0),
        0.76, 0.72, 0.65, 0.86, 0.82, 0.74)
    GameTooltip:AddLine(" ")
    local lockTxt = AT.GetSetting("hudLocked") and "已锁定" or "可拖动"
    GameTooltip:AddLine("|cFF9CA3AF左键：打开手账 | 右键：锁定(" .. lockTxt .. ") | Shift+右键：切换双态|r")
    GameTooltip:Show()
end

function HUD.Build()
    if hudFrame then return hudFrame end
    local Charts = AT.Charts

    local f = CreateFrame("Button", "ForeverTaleHUD", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(348, 76)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    Charts.ApplyBox(f, { 0.075, 0.066, 0.056, 0.95 }, Charts.COLORS.borderGold, 1)
    Charts.AddGoldCorners(f, 8, 2)

    local pt = AT.GetSetting("hudPoint") or AT.DEFAULT_SETTINGS.hudPoint
    f:SetPoint(pt.point or "TOPRIGHT", UIParent, pt.relPoint or "TOPRIGHT", pt.x or -220, pt.y or -110)

    -- Keep the number and the progress indicator in separate rows. A small
    -- circular gauge did not have room for both a four-digit score and label.
    local metric = Charts.CreateCard(f, 88, 58, Charts.COLORS.borderSubtle)
    metric:SetPoint("LEFT", 10, 0)
    f.metricLabel = metric:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.metricLabel:SetPoint("TOP", 0, -5)
    f.metricLabel:SetJustifyH("CENTER")
    f.metricValue = metric:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.metricValue:SetPoint("TOP", 0, -22)
    f.metricValue:SetJustifyH("CENTER")
    local track = metric:CreateTexture(nil, "BORDER")
    track:SetSize(72, 3)
    track:SetPoint("BOTTOM", 0, 6)
    track:SetColorTexture(0.26, 0.22, 0.17, 1)
    f.progress = metric:CreateTexture(nil, "ARTWORK")
    f.progress:SetPoint("LEFT", track, "LEFT", 0, 0)
    function f:SetMetric(label, value, pct, color)
        AT.VisualViews.FitLine(self.metricLabel, label, 78, 15)
        AT.VisualViews.FitLine(self.metricValue, value, 78, 22)
        self.metricValue:SetTextColor(unpack(color))
        self.progress:SetColorTexture(color[1], color[2], color[3], 1)
        if pct > 0 then
            self.progress:SetSize(72 * math.min(100, pct) / 100, 3)
            self.progress:Show()
        else
            self.progress:Hide()
        end
    end

    f.line1 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.line1:SetPoint("TOPLEFT", metric, "TOPRIGHT", 10, 0)
    f.line1:SetJustifyH("LEFT")
    f.line1:SetWordWrap(false)
    f.line1:SetTextColor(0.96, 0.91, 0.80)

    f.line2 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.line2:SetPoint("TOPLEFT", metric, "TOPRIGHT", 10, -21)
    f.line2:SetJustifyH("LEFT")
    f.line2:SetWordWrap(false)
    f.line2:SetTextColor(0.92, 0.76, 0.38)

    f.line3 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.line3:SetPoint("TOPLEFT", metric, "TOPRIGHT", 10, -42)
    f.line3:SetJustifyH("LEFT")
    f.line3:SetWordWrap(false)
    f.line3:SetTextColor(0.64, 0.58, 0.49)

    f:SetScript("OnDragStart", function(self)
        if not AT.GetSetting("hudLocked") then
            self:StartMoving()
        end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        AT.SetSetting("hudPoint", { point = p, relPoint = rp, x = math.floor(x or 0), y = math.floor(y or 0) })
    end)
    f:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                local cur = AT.GetSetting("hudView") or "auto"
                local nextView = (cur == "auto" and "leveling") or (cur == "leveling" and "season") or "auto"
                AT.SetSetting("hudView", nextView)
                AT.Print("旅伴 HUD 切换为：" .. (nextView == "season" and "满级赛季态" or nextView == "leveling" and "升级/探索态" or "自动双态"))
                HUD.Refresh()
            else
                local locked = not AT.GetSetting("hudLocked")
                AT.SetSetting("hudLocked", locked)
                AT.Print("旅伴小卡片已" .. (locked and "锁定" or "解锁，可拖拽移动"))
            end
        else
            if AT.UI and AT.UI.Toggle then AT.UI.Toggle() end
        end
    end)
    f:SetScript("OnEnter", ShowHUDTooltip)
    f:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    hudFrame = f
    HUD.Refresh()
    return f
end

function HUD.Refresh()
    if not hudFrame or not AT.char then return end
    if AT.GetSetting("hudMode") == "off" then
        hudFrame:Hide()
        return
    end
    hudFrame:Show()

    local c = AT.char
    local view = AT.GetSetting("hudView") or "auto"
    local isSeasonMode = (view == "season") or (view == "auto" and AT.IsMaxLevel(c))

    local function line(font, text)
        AT.VisualViews.FitLine(font, text, 228, 16)
    end
    if isSeasonMode then
        local score = (c.season and c.season.score) or 0
        local pct = math.min(100, math.floor((score / 3000) * 100))
        hudFrame:SetMetric("M+ 评分", AT.FormatNumber(score), pct, AT.Charts.COLORS.textGold)

        local pinned = AT.Grudge and AT.Grudge.GetPinnedTarget() or nil
        if pinned then
            local total = AT.Grudge.GetEffectiveAttempts(pinned, true).total
            line(hudFrame.line1, string.format("★ %s · %d次", AT.TruncateUTF8(pinned.name, 12), total))
        else
            local ze = AT.Life and AT.Life.GetCurrentZoneExploration(c)
            if ze and not ze.completed then
                line(hudFrame.line1, string.format("◎ %s · 探索 %d/%d", ze.zone, ze.cur, ze.max))
            else
                line(hudFrame.line1, string.format("★ %s · 装等 %d", c.meta.name or "", c.meta.ilvl or 0))
            end
        end

        local perks = c.vault and c.vault.perks or { points = 0, maxPoints = 1000 }
        line(hudFrame.line2, string.format("低保 %d/9 · 商栈 %d/%d",
            c.vault.unlockedCount or 0, perks.points or 0, perks.maxPoints or 1000))
        line(hudFrame.line3, string.format("装等 %d · 本次 %s",
            c.meta.ilvl or 0, AT.FormatSignedGoldCompact(AT.state.sessionGoldDelta or 0)))
    else
        local xp = AT.SafeNumber(AT.SafeCall(UnitXP, "player"), 0)
        local xpMax = math.max(1, AT.SafeNumber(AT.SafeCall(UnitXPMax, "player"), 1))
        local pct = math.min(100, math.floor((xp / xpMax) * 100))
        hudFrame:SetMetric(string.format("Lv.%d", c.meta.level or 1), string.format("%d%%", pct), pct, AT.Charts.COLORS.textPurple)

        local ze = AT.Life and AT.Life.GetCurrentZoneExploration(c)
        if ze then
            line(hudFrame.line1, string.format("%s · 探索 %d/%d", ze.zone, ze.cur, ze.max))
        else
            line(hudFrame.line1, AT.SafeString(AT.SafeCall(GetRealZoneText), "艾泽拉斯"))
        end
        local _, lvPlayed = AT.Life.GetLivePlayedSeconds(c)
        line(hudFrame.line2, string.format("本级耗时 %s · 装等 %d", AT.FormatShortDuration(lvPlayed), c.meta.ilvl or 0))
        line(hudFrame.line3, string.format("任务 %d · 本次 %s",
            AT.state.sessionQuests or 0, AT.FormatSignedGoldCompact(AT.state.sessionGoldDelta or 0)))
    end
end

function HUD.SetCombatFade(inCombat)
    if not hudFrame then return end
    if inCombat and AT.GetSetting("hudCombatFade") then
        hudFrame:SetAlpha(0.32)
    else
        hudFrame:SetAlpha(1.0)
    end
end

-- Celebratory Glory Banner (Top Center, auto-hides after 7s)
-- Separate from the milestone banner: a boss kill can trigger both at once.
local dropFrame, currentDrop
local waiting = {}

function HUD.ClearDropNotices()
    waiting, currentDrop = {}, nil
    if dropFrame then dropFrame:Hide() end
end

local function NextDrop()
    currentDrop = table.remove(waiting, 1)
    if not currentDrop then dropFrame:Hide() return end
    local notice = currentDrop
    dropFrame.title:SetText(notice.name)
    dropFrame.counts:SetText(notice.counts)
    dropFrame.yell:Show()
    dropFrame:Show()
    C_Timer.After(8, function()
        if currentDrop == notice then NextDrop() end
    end)
end

function HUD.ShowDropNotice(target, counts)
    if not C_Timer or not C_Timer.After then return end
    if not dropFrame then
        local f = CreateFrame("Frame", "ForeverTaleDropNotice", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        f:SetSize(484, 72)
        f:SetPoint("TOP", UIParent, "TOP", 0, -170)
        f:SetFrameStrata("HIGH")
        f:EnableMouse(false)
        AT.Charts.ApplyBox(f, {0.07, 0.05, 0.04, 0.96}, AT.Charts.COLORS.borderBright, 1)
        AT.Charts.AddGoldCorners(f, 10, 2)
        f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        f.title:SetPoint("TOPLEFT", 16, -12)
        f.title:SetWidth(352)
        f.title:SetJustifyH("LEFT")
        f.title:SetWordWrap(false)
        f.counts = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        f.counts:SetPoint("BOTTOMLEFT", 16, 12)
        f.counts:SetTextColor(1, 0.84, 0.4)
        f.yell = AT.Charts.CreatePillButton(f, "大喊 /y", 86, 30, function()
            local notice = currentDrop
            if not notice or notice.sent or not AT.GetSetting("dropAttemptBanner") then return end
            local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
            notice.sent = true
            local ok, result = pcall(send, "「" .. notice.name .. "」" .. notice.counts, "YELL")
            if ok and result ~= false then
                f.yell:Hide()
            else
                notice.sent = false
                AT.Print("大喊未能发送，计次已保留。")
            end
        end, true)
        f.yell:SetPoint("RIGHT", -16, 0)
        dropFrame = f
    end
    local name = AT.TruncateUTF8(target.name:gsub("[|%c]", ""), 32)
    local notice = { target = target, name = name, counts = counts }
    -- Repeated attempts on one target replace its stale countdown.
    if currentDrop and currentDrop.target == target then
        table.insert(waiting, 1, notice)
        NextDrop()
        return
    end
    for i, queued in ipairs(waiting) do
        if queued.target == target then waiting[i] = notice return end
    end
    table.insert(waiting, notice)
    if not currentDrop then NextDrop() end
end

function HUD.ShowBanner(title, subtitle, accent)
    if not AT.GetSetting("alertBanner") then return end
    local Charts = AT.Charts
    if not bannerFrame then
        local b = CreateFrame("Button", "ForeverTaleBanner", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        b:SetSize(440, 62)
        b:SetPoint("TOP", UIParent, "TOP", 0, -96)
        b:SetFrameStrata("DIALOG")
        Charts.ApplyBox(b, { 0.08, 0.065, 0.052, 0.96 }, Charts.COLORS.borderBright, 1)
        Charts.AddGoldCorners(b, 10, 2)

        b.logo = b:CreateTexture(nil, "ARTWORK")
        b.logo:SetSize(38, 38)
        b.logo:SetPoint("LEFT", 12, 0)
        b.logo:SetTexture(AT.LOGO_TEXTURE)

        b.title = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        b.title:SetPoint("TOPLEFT", b.logo, "TOPRIGHT", 10, -2)
        b.title:SetWidth(366)
        b.title:SetJustifyH("LEFT")
        b.title:SetWordWrap(false)

        b.sub = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.sub:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -5)
        b.sub:SetWidth(366)
        b.sub:SetJustifyH("LEFT")
        b.sub:SetWordWrap(false)
        b.sub:SetTextColor(0.84, 0.78, 0.66)

        b:SetScript("OnClick", function(self)
            self:Hide()
            if AT.UI and AT.UI.Toggle then AT.UI.Toggle(true) end
        end)
        bannerFrame = b
    end

    local borderMap = {
        gold = Charts.COLORS.borderBright,
        green = { 0.32, 0.86, 0.52, 0.95 },
        teal = Charts.COLORS.borderTeal,
        purple = Charts.COLORS.borderPurple,
    }
    local bd = borderMap[accent or "gold"] or Charts.COLORS.borderBright
    bannerFrame:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4] or 0.95)
    bannerFrame.title:SetText(title or "")
    bannerFrame.sub:SetText(subtitle or "")
    bannerFrame:Show()

    if AT.GetSetting("alertSound") and type(PlaySound) == "function" and SOUNDKIT and SOUNDKIT.UI_BONUS_LOOT_ROLL_END then
        pcall(PlaySound, SOUNDKIT.UI_BONUS_LOOT_ROLL_END)
    end

    bannerTimerSeq = bannerTimerSeq + 1
    local mySeq = bannerTimerSeq
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(7.5, function()
            if bannerFrame and bannerTimerSeq == mySeq then
                bannerFrame:Hide()
            end
        end)
    end
end

-- Clean Minimap Button
function HUD.BuildMinimapButton()
    if minimapBtn or not Minimap then return minimapBtn end
    local btn = CreateFrame("Button", "ForeverTaleMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:EnableMouse(true)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")

    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", 0, 0)
    icon:SetTexture(AT.LOGO_TEXTURE)

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(52, 52)
    border:SetPoint("TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    local function UpdatePos()
        local angle = math.rad(AT.GetSetting("minimapAngle") or 215)
        local r = 80
        btn:ClearAllPoints()
        btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
    end
    UpdatePos()

    -- A minimap drawer can reparent the button or install its own update script.
    local function UpdateDrag(self)
        if self:GetScript("OnUpdate") ~= UpdateDrag then return end
        if not Minimap or self:GetParent() ~= Minimap then
            self:SetScript("OnUpdate", nil)
            return
        end
        local mx, my = Minimap:GetCenter()
        if not mx or not my then return end
        local cx, cy = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale() or 1
        cx, cy = cx / scale, cy / scale
        local deg = math.deg(math.atan2(cy - my, cx - mx))
        AT.SetSetting("minimapAngle", deg)
        UpdatePos()
    end
    btn:SetScript("OnDragStart", function(self)
        if Minimap and self:GetParent() == Minimap and not self:GetScript("OnUpdate") then
            self:SetScript("OnUpdate", UpdateDrag)
        end
    end)
    btn:SetScript("OnDragStop", function(self)
        if self:GetScript("OnUpdate") == UpdateDrag then self:SetScript("OnUpdate", nil) end
    end)
    btn:SetScript("OnClick", function(_, b)
        if b == "RightButton" then
            if AT.Poster and AT.Poster.Toggle then AT.Poster.Toggle() end
        else
            if AT.UI and AT.UI.Toggle then AT.UI.Toggle() end
        end
    end)
    btn:SetScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine("|cFFF0CB7EForeverTale · 艾泽拉斯永恒手账|r")
            GameTooltip:AddLine("左键：打开正式服手账主面板", 0.9, 0.86, 0.78)
            GameTooltip:AddLine("右键：生成双模式旅行手账卡片", 0.48, 0.88, 0.84)
            GameTooltip:AddLine("拖拽：调整小地图按钮位置", 0.65, 0.60, 0.52)
            GameTooltip:Show()
        end
    end)
    btn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    if AT.GetSetting("minimapHidden") then btn:Hide() end
    minimapBtn = btn
    return btn
end
