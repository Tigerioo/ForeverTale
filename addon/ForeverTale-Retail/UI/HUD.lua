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
    local rCnt, mCnt, wCnt = AT.Vault and AT.Vault.GetTrackCounts(c) or 0, 0, 0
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
        local status = pinned.won and "已圆梦！" or string.format("第 %d 次", pinned.attempts or 0)
        GameTooltip:AddDoubleLine("钉选怨念：",
            string.format("%s (%s)", pinned.name, status),
            0.76, 0.72, 0.65, 0.96, 0.76, 0.40)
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
    f:SetSize(296, 74)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    Charts.ApplyBox(f, { 0.075, 0.066, 0.056, 0.95 }, Charts.COLORS.borderGold, 1)
    Charts.AddGoldCorners(f, 8, 2)

    local pt = AT.GetSetting("hudPoint") or AT.DEFAULT_SETTINGS.hudPoint
    f:SetPoint(pt.point or "TOPRIGHT", UIParent, pt.relPoint or "TOPRIGHT", pt.x or -220, pt.y or -110)

    f.ring = Charts.CreateCircularProgressRing(f, 54)
    f.ring:SetPoint("LEFT", 10, 0)

    f.line1 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.line1:SetPoint("TOPLEFT", f.ring, "TOPRIGHT", 10, -2)
    f.line1:SetWidth(212)
    f.line1:SetJustifyH("LEFT")
    f.line1:SetWordWrap(false)
    f.line1:SetTextColor(0.96, 0.91, 0.80)

    f.line2 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.line2:SetPoint("TOPLEFT", f.line1, "BOTTOMLEFT", 0, -5)
    f.line2:SetWidth(212)
    f.line2:SetJustifyH("LEFT")
    f.line2:SetWordWrap(false)
    f.line2:SetTextColor(0.92, 0.76, 0.38)

    f.line3 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.line3:SetPoint("TOPLEFT", f.line2, "BOTTOMLEFT", 0, -5)
    f.line3:SetWidth(212)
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

    if isSeasonMode then
        local score = (c.season and c.season.score) or 0
        local pct = math.min(100, math.floor((score / 3000) * 100))
        hudFrame.ring:SetTint({ 0.94, 0.76, 0.36 })
        hudFrame.ring:SetProgress(c.meta.level, pct, AT.FormatNumber(score), "M+评分")

        local pinned = AT.Grudge and AT.Grudge.GetPinnedTarget() or nil
        if pinned then
            hudFrame.line1:SetText(string.format("★ 怨念：%s 第%d次", pinned.name, pinned.attempts or 0))
        else
            local ze = AT.Life and AT.Life.GetCurrentZoneExploration(c)
            if ze and not ze.completed then
                hudFrame.line1:SetText(string.format("◎ %s · 探索 %d/%d", ze.zone, ze.cur, ze.max))
            else
                hudFrame.line1:SetText(string.format("★ %s · 装等 %d", c.meta.name or "", c.meta.ilvl or 0))
            end
        end

        local perks = c.vault and c.vault.perks or { points = 0, maxPoints = 1000 }
        hudFrame.line2:SetText(string.format("低保 %d/9 · 商栈 %d/%d",
            c.vault.unlockedCount or 0, perks.points or 0, perks.maxPoints or 1000))
        hudFrame.line3:SetText(string.format("ilvl %d · 本次 %s",
            c.meta.ilvl or 0, AT.FormatSignedGoldCompact(AT.state.sessionGoldDelta or 0)))
    else
        local xp = AT.SafeNumber(AT.SafeCall(UnitXP, "player"), 0)
        local xpMax = math.max(1, AT.SafeNumber(AT.SafeCall(UnitXPMax, "player"), 1))
        local pct = math.min(100, math.floor((xp / xpMax) * 100))
        hudFrame.ring:SetTint({ 0.75, 0.48, 0.96 })
        hudFrame.ring:SetProgress(c.meta.level or 1, pct, string.format("%d%%", pct), string.format("Lv.%d", c.meta.level or 1))

        local ze = AT.Life and AT.Life.GetCurrentZoneExploration(c)
        if ze then
            hudFrame.line1:SetText(string.format("%s · 探索 %d/%d", ze.zone, ze.cur, ze.max))
        else
            hudFrame.line1:SetText(AT.SafeString(AT.SafeCall(GetRealZoneText), "艾泽拉斯"))
        end
        local _, lvPlayed = AT.Life and AT.Life.GetLivePlayedSeconds(c) or 0, 0
        hudFrame.line2:SetText(string.format("本级耗时 %s · 装等 %d", AT.FormatShortDuration(lvPlayed), c.meta.ilvl or 0))
        hudFrame.line3:SetText(string.format("任务 %d · 本次 %s",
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

    btn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale() or 1
            cx, cy = cx / scale, cy / scale
            local deg = math.deg(math.atan2(cy - my, cx - mx))
            AT.SetSetting("minimapAngle", deg)
            UpdatePos()
        end)
    end)
    btn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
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
