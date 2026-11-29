-- Azeroth Chronicle: Dual-Mode On-Screen Growth Companion HUD
--   * Mode "ribbon" (方案 A): Sleek 520x54 bottom/top Ribbon HUD with 10-tick luminous gold XP bar,
--     blue Rested-XP overlay, live zone time, level time, XP/h ETA, and session kills/gold.
--   * Mode "card"   (方案 B): Compact 256x92 Companion Card HUD with 64x64 glowing circular XP ring
--     + 3 stacked live companion rows.
--   * Floating Dynamic Event Pill above the active HUD (Nemesis Revenge, 90% Sprint, New Zone).
--   * 100% taint-free, optional combat auto-fade, position lock, and per-mode saved positions.

local _, AC = ...

local MEDIA = "Interface\\AddOns\\AzerothChronicle\\Media\\"

local function ApplyBox(frame, bg, border, edgeSize)
    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            tile = false,
            edgeSize = edgeSize or 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 0.94)
        frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 0.85)
    end
end

local function AddGoldCorners(parent, len)
    len = len or 10
    local thick = 2
    local c = { 0.88, 0.70, 0.34, 0.95 }
    local specs = {
        { "TOPLEFT", 0, 0, len, thick }, { "TOPLEFT", 0, 0, thick, len },
        { "TOPRIGHT", 0, 0, len, thick }, { "TOPRIGHT", 0, 0, thick, len },
        { "BOTTOMLEFT", 0, 0, len, thick }, { "BOTTOMLEFT", 0, 0, thick, len },
        { "BOTTOMRIGHT", 0, 0, len, thick }, { "BOTTOMRIGHT", 0, 0, thick, len },
    }
    for _, s in ipairs(specs) do
        local t = parent:CreateTexture(nil, "OVERLAY")
        t:SetPoint(s[1], parent, s[1], s[2], s[3])
        t:SetSize(s[4], s[5])
        t:SetColorTexture(c[1], c[2], c[3], c[4])
    end
end

local function FormatShortDuration(sec)
    sec = math.max(0, math.floor(sec or 0))
    local h = math.floor(sec / 3600)
    local m = math.floor((sec % 3600) / 60)
    if h > 0 then
        return string.format("%dh%02dm", h, m)
    elseif m > 0 then
        return string.format("%dm", m)
    else
        return string.format("%ds", sec)
    end
end

local function FormatSignedMoney(copper)
    copper = math.floor(copper or 0)
    if copper > 0 then
        return "+" .. AC.FormatMoney(copper)
    end
    return AC.FormatMoney(copper)
end

local function ShowHUDTooltip(owner)
    if not GameTooltip or not AC.db then
        return
    end
    local s = AC.db.summary
    local lv = UnitLevel("player") or s.currentLevel or 1
    local xp = UnitXP("player") or 0
    local xpMax = math.max(1, UnitXPMax("player") or 1)
    local pct = math.floor((xp / xpMax) * 100)
    local rested = (GetXPExhaustion and GetXPExhaustion()) or 0
    local restedPct = math.floor((rested / xpMax) * 100)
    local etaSec, xpPerHour = AC.EstimateLevelETA()
    local zoneName, zoneSec = AC.GetCurrentZoneLiveStats()

    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    GameTooltip:AddLine(string.format("|cFFF0CB7E艾泽拉斯行纪 · Lv.%d %s|r", lv, AC.db.meta.className or ""))
    GameTooltip:AddDoubleLine("当前经验：", string.format("%d / %d (%d%%)", xp, xpMax, pct), 0.78, 0.75, 0.70, 0.96, 0.92, 0.82)
    if rested > 0 then
        GameTooltip:AddDoubleLine("双倍休息经验：", string.format("+%d (%d%%)", rested, restedPct), 0.78, 0.75, 0.70, 0.45, 0.76, 1.0)
    end
    if xpPerHour and xpPerHour > 0 then
        GameTooltip:AddDoubleLine("升级速率 / ETA：",
            string.format("%d XP/h · 预计 %s", math.floor(xpPerHour), etaSec and FormatShortDuration(etaSec) or "--"),
            0.78, 0.75, 0.70, 1.0, 0.84, 0.42)
    end
    GameTooltip:AddDoubleLine("当前地图本级停留：", string.format("%s · %s", zoneName, AC.FormatDuration(zoneSec)),
        0.78, 0.75, 0.70, 0.92, 0.86, 0.74)
    GameTooltip:AddDoubleLine("本级 / 累计游戏：",
        string.format("%s / %s", AC.FormatDuration(s.levelPlayedSec), AC.FormatDuration(s.totalPlayedSec)),
        0.78, 0.75, 0.70, 0.92, 0.86, 0.74)
    GameTooltip:AddDoubleLine("本次战绩：",
        string.format("任务 %d · 击杀 %d · 阵亡 %d · %s",
            AC.state.sessionQuests or 0, AC.state.sessionKills or 0, AC.state.sessionDeaths or 0,
            FormatSignedMoney(AC.state.sessionGoldDelta or 0)),
        0.78, 0.75, 0.70, 0.45, 0.92, 0.58)
    GameTooltip:AddLine(" ")
    local lockTxt = (AzerothChronicleDB and AzerothChronicleDB.settings and AzerothChronicleDB.settings.hudLocked)
        and "已锁定" or "可拖动"
    GameTooltip:AddLine("|cFF9CA3AF左键：打开行纪面板  |  右键：切换条/块形态  |  Shift+右键：锁定(" .. lockTxt .. ")|r")
    GameTooltip:Show()
end

local function WireHUDInteractions(frame, posKey)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetClampedToScreen(true)

    frame:SetScript("OnDragStart", function(self)
        if AzerothChronicleDB and AzerothChronicleDB.settings and AzerothChronicleDB.settings.hudLocked then
            return
        end
        self:StartMoving()
    end)

    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        if AC.charDB then
            AC.charDB[posKey] = { point = point, relPoint = relPoint, x = x, y = y }
        end
    end)

    frame:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" then
            if AC.ToggleUI then
                AC.ToggleUI()
            end
        elseif button == "RightButton" then
            if IsShiftKeyDown and IsShiftKeyDown() then
                AC.ToggleHUDLock()
            else
                AC.CycleHUDMode(true)
            end
        end
    end)

    frame:SetScript("OnEnter", ShowHUDTooltip)
    frame:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
end

-- ============================================================================
-- Mini Circular Ring (for Option B Companion Card HUD)
-- ============================================================================

local function CreateMiniRing(parent, size)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(size, size)

    local track = holder:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints(holder)
    track:SetTexture(MEDIA .. "RingTrack.tga")

    local halfW = size / 2
    local rightClip = CreateFrame("Frame", nil, holder)
    rightClip:SetSize(halfW, size)
    rightClip:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, 0)
    if rightClip.SetClipsChildren then rightClip:SetClipsChildren(true) end

    local rightArc = rightClip:CreateTexture(nil, "ARTWORK")
    rightArc:SetSize(size, size)
    rightArc:SetPoint("CENTER", holder, "CENTER", 0, 0)
    rightArc:SetTexture(MEDIA .. "RingLeftHalf.tga")

    local leftClip = CreateFrame("Frame", nil, holder)
    leftClip:SetSize(halfW, size)
    leftClip:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    if leftClip.SetClipsChildren then leftClip:SetClipsChildren(true) end

    local leftArc = leftClip:CreateTexture(nil, "ARTWORK")
    leftArc:SetSize(size, size)
    leftArc:SetPoint("CENTER", holder, "CENTER", 0, 0)
    leftArc:SetTexture(MEDIA .. "RingRightHalf.tga")

    local lvText = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    lvText:SetPoint("CENTER", holder, "CENTER", 0, 0)
    lvText:SetTextColor(0.97, 0.87, 0.62)

    function holder:SetProgress(lv, pct)
        pct = math.max(0, math.min(100, pct or 0))
        lvText:SetText(tostring(lv or 1))
        if pct <= 0 then
            rightArc:Hide()
            leftArc:Hide()
        elseif pct <= 50 then
            rightArc:Show()
            rightArc:SetRotation(-math.rad((pct / 50) * 180))
            leftArc:Hide()
        else
            rightArc:Show()
            rightArc:SetRotation(-math.rad(180))
            leftArc:Show()
            leftArc:SetRotation(-math.rad(((pct - 50) / 50) * 180))
        end
    end

    return holder
end

-- ============================================================================
-- Option A: Ribbon HUD (524 x 54, above action bar)
-- ============================================================================

local function BuildRibbonHUD()
    if AC.hudRibbon then
        return AC.hudRibbon
    end
    local f = CreateFrame("Frame", "AzerothChronicleRibbonHUD", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(524, 54)
    if AC.charDB and AC.charDB.hudRibbonPos then
        local p = AC.charDB.hudRibbonPos
        f:SetPoint(p.point or "BOTTOM", UIParent, p.relPoint or "BOTTOM", p.x or 0, p.y or 132)
    else
        f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 132)
    end
    f:SetFrameStrata("LOW")
    ApplyBox(f, { 0.085, 0.078, 0.068, 0.90 }, { 0.68, 0.54, 0.28, 0.88 }, 1)
    AddGoldCorners(f, 8)
    WireHUDInteractions(f, "hudRibbonPos")

    -- Top XP + Rested Bar (496 x 11)
    local barW = 496
    local barTrack = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    barTrack:SetSize(barW, 11)
    barTrack:SetPoint("TOP", f, "TOP", 0, -10)
    ApplyBox(barTrack, { 0.05, 0.045, 0.04, 0.96 }, { 0.50, 0.40, 0.22, 0.75 }, 1)

    -- Rested XP layer (behind/extending past XP bar)
    local restedBar = CreateFrame("StatusBar", nil, barTrack)
    restedBar:SetPoint("TOPLEFT", barTrack, "TOPLEFT", 1, -1)
    restedBar:SetPoint("BOTTOMRIGHT", barTrack, "BOTTOMRIGHT", -1, 1)
    restedBar:SetStatusBarTexture(MEDIA .. "BarGrad.tga")
    restedBar:SetStatusBarColor(0.28, 0.56, 0.88, 0.62)
    restedBar:SetMinMaxValues(0, 100)
    restedBar:SetFrameLevel(barTrack:GetFrameLevel() + 1)

    -- Active Golden XP Bar
    local xpBar = CreateFrame("StatusBar", nil, barTrack)
    xpBar:SetPoint("TOPLEFT", barTrack, "TOPLEFT", 1, -1)
    xpBar:SetPoint("BOTTOMRIGHT", barTrack, "BOTTOMRIGHT", -1, 1)
    xpBar:SetStatusBarTexture(MEDIA .. "BarGrad.tga")
    xpBar:SetStatusBarColor(0.92, 0.68, 0.24, 0.96)
    xpBar:SetMinMaxValues(0, 100)
    xpBar:SetFrameLevel(barTrack:GetFrameLevel() + 2)

    -- 10 subtle tick marks across the bar
    local tickLayer = CreateFrame("Frame", nil, barTrack)
    tickLayer:SetAllPoints(barTrack)
    tickLayer:SetFrameLevel(barTrack:GetFrameLevel() + 3)
    for i = 1, 9 do
        local tick = tickLayer:CreateTexture(nil, "OVERLAY")
        tick:SetSize(1, 9)
        tick:SetPoint("LEFT", tickLayer, "LEFT", math.floor((barW / 10) * i), 0)
        tick:SetColorTexture(0.06, 0.05, 0.04, 0.55)
    end

    -- Bottom crisp info row
    f.leftText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.leftText:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 10)
    f.leftText:SetTextColor(0.96, 0.88, 0.68)

    f.centerText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.centerText:SetPoint("BOTTOM", f, "BOTTOM", 0, 10)
    f.centerText:SetTextColor(0.90, 0.86, 0.78)

    f.rightText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.rightText:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 10)
    f.rightText:SetTextColor(0.88, 0.82, 0.68)

    f.xpBar = xpBar
    f.restedBar = restedBar
    AC.hudRibbon = f
    return f
end

-- ============================================================================
-- Option B: Companion Card HUD (260 x 92, below minimap)
-- ============================================================================

local function BuildCardHUD()
    if AC.hudCard then
        return AC.hudCard
    end
    local f = CreateFrame("Frame", "AzerothChronicleCardHUD", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(260, 92)
    if AC.charDB and AC.charDB.hudCardPos then
        local p = AC.charDB.hudCardPos
        f:SetPoint(p.point or "TOPRIGHT", UIParent, p.relPoint or "TOPRIGHT", p.x or -22, p.y or -228)
    else
        f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -22, -228)
    end
    f:SetFrameStrata("LOW")
    ApplyBox(f, { 0.085, 0.078, 0.068, 0.92 }, { 0.68, 0.54, 0.28, 0.88 }, 1)
    AddGoldCorners(f, 8)
    WireHUDInteractions(f, "hudCardPos")

    f.ring = CreateMiniRing(f, 64)
    f.ring:SetPoint("LEFT", f, "LEFT", 14, 0)

    f.line1 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.line1:SetPoint("TOPLEFT", f.ring, "TOPRIGHT", 12, -4)
    f.line1:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    f.line1:SetJustifyH("LEFT")
    f.line1:SetWordWrap(false)
    f.line1:SetTextColor(0.96, 0.91, 0.80)

    f.line2 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.line2:SetPoint("TOPLEFT", f.line1, "BOTTOMLEFT", 0, -7)
    f.line2:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    f.line2:SetJustifyH("LEFT")
    f.line2:SetWordWrap(false)
    f.line2:SetTextColor(0.92, 0.80, 0.52)

    f.line3 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.line3:SetPoint("TOPLEFT", f.line2, "BOTTOMLEFT", 0, -7)
    f.line3:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    f.line3:SetJustifyH("LEFT")
    f.line3:SetWordWrap(false)
    f.line3:SetTextColor(0.78, 0.74, 0.68)

    AC.hudCard = f
    return f
end

-- ============================================================================
-- Floating Dynamic Companion Event Pill (above active HUD)
-- ============================================================================

local pillTimer = nil

function AC.ShowCompanionPill(iconPath, text)
    if not text or text == "" then
        return
    end
    local mode = (AzerothChronicleDB and AzerothChronicleDB.settings and AzerothChronicleDB.settings.hudMode) or "ribbon"
    local anchor = (mode == "ribbon" and AC.hudRibbon and AC.hudRibbon:IsShown()) and AC.hudRibbon
        or (mode == "card" and AC.hudCard and AC.hudCard:IsShown()) and AC.hudCard
        or UIParent

    if not AC.hudPill then
        local p = CreateFrame("Frame", "AzerothChronicleCompanionPill", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        p:SetHeight(28)
        p:SetFrameStrata("MEDIUM")
        ApplyBox(p, { 0.11, 0.095, 0.075, 0.96 }, { 0.86, 0.68, 0.30, 0.95 }, 1)

        p.icon = p:CreateTexture(nil, "ARTWORK")
        p.icon:SetSize(16, 16)
        p.icon:SetPoint("LEFT", p, "LEFT", 10, 0)
        p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        p.text = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        p.text:SetPoint("LEFT", p.icon, "RIGHT", 7, 0)
        p.text:SetTextColor(0.98, 0.86, 0.54)
        p:Hide()
        AC.hudPill = p
    end

    local p = AC.hudPill
    p.icon:SetTexture(iconPath or "Interface\\Icons\\INV_Misc_Book_09")
    p.text:SetText(text)
    local w = math.max(180, math.min(420, (p.text:GetStringWidth() or 160) + 44))
    p:SetWidth(w)
    p:ClearAllPoints()
    if anchor == UIParent then
        p:SetPoint("TOP", UIParent, "TOP", 0, -140)
    else
        p:SetPoint("BOTTOM", anchor, "TOP", 0, 8)
    end
    p:Show()

    if pillTimer and pillTimer.Cancel then
        pillTimer:Cancel()
    end
    pillTimer = C_Timer.NewTimer(5.5, function()
        if AC.hudPill then
            AC.hudPill:Hide()
        end
    end)
end

-- ============================================================================
-- HUD State Control & Refresh
-- ============================================================================

function AC.ApplyHUDCombatAlpha(inCombat)
    local fade = AzerothChronicleDB and AzerothChronicleDB.settings and AzerothChronicleDB.settings.hudCombatFade
    local alpha = (inCombat and fade) and 0.32 or 1.0
    if AC.hudRibbon then AC.hudRibbon:SetAlpha(alpha) end
    if AC.hudCard then AC.hudCard:SetAlpha(alpha) end
end

function AC.RefreshHUD()
    if not AC.db then
        return
    end
    local mode = (AzerothChronicleDB and AzerothChronicleDB.settings and AzerothChronicleDB.settings.hudMode) or "ribbon"

    if mode == "off" then
        if AC.hudRibbon then AC.hudRibbon:Hide() end
        if AC.hudCard then AC.hudCard:Hide() end
        return
    end

    local s = AC.db.summary
    local lv = UnitLevel("player") or s.currentLevel or 1
    local xp = UnitXP("player") or 0
    local xpMax = math.max(1, UnitXPMax("player") or 1)
    local pct = math.floor((xp / xpMax) * 100)
    local rested = (GetXPExhaustion and GetXPExhaustion()) or 0
    local restedTotalPct = math.min(100, math.floor(((xp + rested) / xpMax) * 100))

    local zoneName, zoneSec = AC.GetCurrentZoneLiveStats()
    local etaSec = AC.EstimateLevelETA()
    local etaStr = etaSec and FormatShortDuration(etaSec) or "计算中"
    local kills = AC.state.sessionKills or 0
    local quests = AC.state.sessionQuests or 0
    local moneyStr = FormatSignedMoney(AC.state.sessionGoldDelta or 0)

    if mode == "ribbon" then
        local r = BuildRibbonHUD()
        if AC.hudCard then AC.hudCard:Hide() end
        r:Show()

        r.xpBar:SetValue(pct)
        if rested > 0 then
            r.restedBar:Show()
            r.restedBar:SetValue(restedTotalPct)
        else
            r.restedBar:Hide()
        end

        r.leftText:SetText(string.format("Lv.%d (%d%%)", lv, pct))
        r.centerText:SetText(string.format("%s %s · 本级 %s · 预计 %s 升级",
            zoneName, FormatShortDuration(zoneSec), FormatShortDuration(s.levelPlayedSec), etaStr))
        r.rightText:SetText(string.format("杀怪 %d · %s", kills, moneyStr))
    elseif mode == "card" then
        local c = BuildCardHUD()
        if AC.hudRibbon then AC.hudRibbon:Hide() end
        c:Show()

        c.ring:SetProgress(lv, pct)
        c.line1:SetText(string.format("%s · 停留 %s", zoneName, FormatShortDuration(zoneSec)))
        c.line2:SetText(string.format("本级 %s · ETA %s", FormatShortDuration(s.levelPlayedSec), etaStr))
        c.line3:SetText(string.format("任务 %d · 击杀 %d · %s", quests, kills, moneyStr))
    end
end

function AC.SetHUDMode(mode)
    if mode ~= "ribbon" and mode ~= "card" and mode ~= "off" then
        AC.Print("HUD 模式可选：|cFFFFD100ribbon|r（成长条） / |cFFFFD100card|r（圆环块） / |cFFFFD100off|r（隐藏）")
        return
    end
    if AzerothChronicleDB and AzerothChronicleDB.settings then
        AzerothChronicleDB.settings.hudMode = mode
    end
    AC.RefreshHUD()
    local labels = { ribbon = "方案 A · 行纪成长条", card = "方案 B · 迷你圆环伴侣块", off = "已隐藏" }
    AC.Print("常驻 HUD 模式已切换为：|cFFF0CB7E" .. (labels[mode] or mode) .. "|r")
end

function AC.CycleHUDMode(onlyVisible)
    local cur = (AzerothChronicleDB and AzerothChronicleDB.settings and AzerothChronicleDB.settings.hudMode) or "ribbon"
    local nxt
    if onlyVisible then
        nxt = (cur == "ribbon") and "card" or "ribbon"
    else
        nxt = (cur == "ribbon") and "card" or ((cur == "card") and "off" or "ribbon")
    end
    AC.SetHUDMode(nxt)
end

function AC.ToggleHUDLock()
    if not AzerothChronicleDB or not AzerothChronicleDB.settings then return end
    local locked = not AzerothChronicleDB.settings.hudLocked
    AzerothChronicleDB.settings.hudLocked = locked
    AC.Print("常驻 HUD 位置已" .. (locked and "|cFFF0CB7E锁定|r" or "|cFF4ADE80解锁（可自由拖动）|r"))
end

function AC.ToggleHUDCombatFade()
    if not AzerothChronicleDB or not AzerothChronicleDB.settings then return end
    local fade = not AzerothChronicleDB.settings.hudCombatFade
    AzerothChronicleDB.settings.hudCombatFade = fade
    AC.Print("战斗中 HUD 自动淡出已" .. (fade and "|cFF4ADE80开启|r" or "|cFFF87171关闭|r"))
end

-- Lifecycle & live event hooks
AC.RegisterEvent("PLAYER_LOGIN", function()
    C_Timer.After(0.5, function()
        AC.RefreshHUD()
    end)
end)

AC.RegisterEvent("PLAYER_XP_UPDATE", function() AC.RefreshHUD() end)
AC.RegisterEvent("UPDATE_EXHAUSTION", function() AC.RefreshHUD() end)
AC.RegisterEvent("PLAYER_LEVEL_UP", function() AC.RefreshHUD() end)
AC.RegisterEvent("ZONE_CHANGED_NEW_AREA", function() AC.RefreshHUD() end)
AC.RegisterEvent("PLAYER_MONEY", function() AC.RefreshHUD() end)
AC.RegisterEvent("PLAYER_REGEN_DISABLED", function() AC.ApplyHUDCombatAlpha(true) end)
AC.RegisterEvent("PLAYER_REGEN_ENABLED", function() AC.ApplyHUDCombatAlpha(false) end)
