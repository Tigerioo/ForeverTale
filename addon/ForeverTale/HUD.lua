-- Azeroth Chronicle: On-Screen Companion Card HUD (方案 B · 迷你圆环伴侣块, v0.3.0)
-- Optimized for zero idle OnUpdate and throttled dirty refreshes via AC.ScheduleHUDRefresh().

local _, AC = ...
local L = AC.L

local MEDIA = "Interface\\AddOns\\ForeverTale\\Media\\"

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
    len = len or 8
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

local function IsPlayerMaxLevel(lv, rawXpMax)
    local maxLv = (type(GetMaxPlayerLevel) == "function" and AC.SafeNumber(AC.SafeCall(GetMaxPlayerLevel), 60)) or 60
    if maxLv <= 0 then maxLv = 60 end
    return (lv >= maxLv) or (rawXpMax <= 0 and lv >= 60)
end

local function ShowHUDTooltip(owner)
    if not GameTooltip or not AC.db then
        return
    end
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), AC.db.summary.currentLevel or 1)
    local rawXpMax = AC.SafeNumber(AC.SafeCall(UnitXPMax, "player"), 0)
    local xp = AC.SafeNumber(AC.SafeCall(UnitXP, "player"), 0)
    local isMaxLevel = IsPlayerMaxLevel(lv, rawXpMax)
    local xpMax = math.max(1, rawXpMax)
    local pct = isMaxLevel and 100 or math.floor((xp / xpMax) * 100)
    local rested = isMaxLevel and 0 or AC.SafeNumber(AC.SafeCall(GetXPExhaustion), 0)
    local restedPct = math.floor((rested / xpMax) * 100)
    local etaSec, xpPerHour = nil, 0
    if not isMaxLevel and AC.EstimateLevelETA then
        etaSec, xpPerHour = AC.EstimateLevelETA()
    end
    local zoneName, zoneSec = AC.GetCurrentZoneLiveStats()
    local totalPlayed, levelPlayed = AC.GetLivePlayedSeconds()

    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:AddLine(string.format(L["|cFFF0CB7EForeverTale · Lv.%d %s|r"], lv, AC.db.meta.className or ""))

    local goalProg = AC.Goals and AC.Goals.GetActiveProgress and AC.Goals.GetActiveProgress() or nil
    if goalProg then
        GameTooltip:AddDoubleLine(L["★ 当前目标："],
            string.format("%s (%d%%)", goalProg.title, goalProg.pct or 0),
            0.96, 0.82, 0.42, 0.98, 0.90, 0.62)
        GameTooltip:AddDoubleLine(L["目标进度："], goalProg.line2 or "", 0.78, 0.75, 0.70, 0.46, 0.92, 0.64)
        GameTooltip:AddLine(" ")
    end

    if not isMaxLevel then
        GameTooltip:AddDoubleLine(L["当前经验："], string.format("%d / %d (%d%%)", xp, xpMax, pct), 0.78, 0.75, 0.70, 0.96, 0.92, 0.82)
        if rested > 0 then
            GameTooltip:AddDoubleLine(L["双倍休息经验："], string.format("+%d (%d%%)", rested, restedPct), 0.78, 0.75, 0.70, 0.45, 0.76, 1.0)
        end
        if xpPerHour and xpPerHour > 0 then
            GameTooltip:AddDoubleLine(L["升级速率 / ETA："],
                string.format(L["%d XP/h · 预计 %s"], math.floor(xpPerHour), etaSec and AC.FormatShortDuration(etaSec) or "--"),
                0.78, 0.75, 0.70, 1.0, 0.84, 0.42)
        end
        GameTooltip:AddDoubleLine(L["当前地图本级停留："], string.format("%s · %s", zoneName, AC.FormatDuration(zoneSec)),
            0.78, 0.75, 0.70, 0.92, 0.86, 0.74)
    else
        local ins = AC.Profile and AC.Profile.GetCareerInsights and AC.Profile.GetCareerInsights(AC.charKey, "daily") or nil
        if ins then
            if (ins.bossTotal or 0) > 0 then
                GameTooltip:AddDoubleLine(L["副本首领墙："], string.format("%d / %d", ins.bossCleared or 0, ins.bossTotal),
                    0.78, 0.75, 0.70, 0.96, 0.82, 0.44)
            end
            GameTooltip:AddDoubleLine(L["今日官方增量："],
                string.format(L["斩怪 +%d · 露营 +%d"], ins.mobsDelta or 0, ins.campsDelta or 0),
                0.78, 0.75, 0.70, 0.46, 0.92, 0.64)
        end
    end

    if AC.Heritage then
        local pinned = AC.Heritage.GetPinnedChallenge and AC.Heritage.GetPinnedChallenge() or nil
        if pinned then
            GameTooltip:AddDoubleLine(L["★ 钉选传承焦点："],
                string.format("%s (%d/%d · %d%%)", pinned.name, pinned.cur, pinned.max, pinned.pct),
                0.96, 0.82, 0.42, 0.98, 0.90, 0.62)
            if not pinned.completed and pinned.missing and #pinned.missing > 0 then
                local pm = {}
                for i = 1, math.min(3, #pinned.missing) do pm[i] = pinned.missing[i] end
                GameTooltip:AddDoubleLine(L["焦点尚缺子项："], table.concat(pm, "、"), 0.78, 0.75, 0.70, 0.50, 0.90, 0.84)
            end
        end
        local ze = AC.Heritage.GetCurrentZoneExplore()
        if ze then
            local statusStr = ze.completed and L["已全图制霸"]
                or string.format("%d/%d (%d%%)", ze.cur, ze.max, ze.pct)
            GameTooltip:AddDoubleLine(L["当前地图传承探索："], statusStr, 0.78, 0.75, 0.70, 0.45, 0.90, 0.86)
            if not ze.completed and ze.missing and #ze.missing > 0 then
                local preview = {}
                for i = 1, math.min(3, #ze.missing) do preview[i] = ze.missing[i] end
                GameTooltip:AddDoubleLine(L["尚缺探索区域："], table.concat(preview, "、"), 0.78, 0.75, 0.70, 0.95, 0.82, 0.48)
            end
        end
        local hs = AC.Heritage.GetSummary()
        if hs then
            if (hs.legacyPointsTotal or 0) > 0 then
                GameTooltip:AddDoubleLine(L["传承点数（对应 Y 面板）："], string.format("%d / %d", hs.legacyPointsCompleted or 0, hs.legacyPointsTotal),
                    0.78, 0.75, 0.70, 0.96, 0.82, 0.44)
            elseif (hs.total or 0) > 0 then
                GameTooltip:AddDoubleLine(L["传承挑战总进度："], string.format("%d / %d", hs.completed or 0, hs.total),
                    0.78, 0.75, 0.70, 0.96, 0.82, 0.44)
            end
            if (hs.zoneExploreTotal or 0) > 0 then
                GameTooltip:AddDoubleLine(L["单图探索制霸："], string.format("%d / %d", hs.zoneExploreCompleted or 0, hs.zoneExploreTotal),
                    0.78, 0.75, 0.70, 0.45, 0.90, 0.86)
            end
        end
    end
    local s = AC.db.summary or {}
    GameTooltip:AddDoubleLine(L["本级 / 累计游戏："],
        string.format("%s / %s", AC.FormatDuration(levelPlayed), AC.FormatDuration(totalPlayed)),
        0.78, 0.75, 0.70, 0.92, 0.86, 0.74)
    if not isMaxLevel then
        GameTooltip:AddDoubleLine(L["本级战绩："],
            string.format(L["任务 %d · 击杀 %d · 阵亡 %d · %s"],
                s.levelQuests or 0, s.levelKills or 0, s.levelDeaths or 0,
                AC.FormatSignedMoney(s.levelGoldDelta or 0)),
            0.78, 0.75, 0.70, 0.45, 0.92, 0.58)
    end
    GameTooltip:AddDoubleLine(L["本次登录："],
        string.format(L["任务 %d · 击杀 %d · 阵亡 %d · %s"],
            AC.state.sessionQuests or 0, AC.state.sessionKills or 0, AC.state.sessionDeaths or 0,
            AC.FormatSignedMoney(AC.state.sessionGoldDelta or 0)),
        0.78, 0.75, 0.70, 0.72, 0.72, 0.68)
    GameTooltip:AddLine(" ")
    local lockTxt = AC.GetSetting("hudLocked") and L["已锁定"] or L["可拖动"]
    GameTooltip:AddLine(L["|cFF9CA3AF左键：打开日志 | 右键：锁定("] .. lockTxt .. L[") | Shift+右键：目标模式|r"])
    GameTooltip:Show()
end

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

    local pctText = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pctText:SetPoint("CENTER", holder, "CENTER", 0, 5)
    pctText:SetTextColor(0.98, 0.88, 0.58)

    local lvSub = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lvSub:SetPoint("CENTER", holder, "CENTER", 0, -8)
    lvSub:SetTextColor(0.72, 0.66, 0.56)
    local fontPath, _, fontFlags = lvSub:GetFont()
    if fontPath then
        lvSub:SetFont(fontPath, 9.5, fontFlags or "")
    end

    local lastCenter, lastSub, lastPct = nil, nil, nil
    function holder:SetRingData(pct, centerText, subText)
        pct = math.max(0, math.min(100, pct or 0))
        if centerText == lastCenter and subText == lastSub and pct == lastPct then
            return
        end
        lastCenter, lastSub, lastPct = centerText, subText, pct
        pctText:SetText(centerText or "")
        lvSub:SetText(subText or "")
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

    function holder:SetProgress(lv, pct, isMaxLevel)
        local p = isMaxLevel and 100 or math.max(0, math.min(100, pct or 0))
        holder:SetRingData(p, isMaxLevel and "MAX" or string.format("%d%%", p), "Lv." .. tostring(lv or 1))
    end

    return holder
end

local function BuildCardHUD()
    if AC.hudCard then
        return AC.hudCard
    end
    local f = CreateFrame("Frame", "ForeverTaleCardHUD", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(296, 88)
    if AC.charDB and AC.charDB.hudCardPos then
        local p = AC.charDB.hudCardPos
        f:SetPoint(p.point or "TOPRIGHT", UIParent, p.relPoint or "TOPRIGHT", p.x or -22, p.y or -228)
    else
        f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -22, -228)
    end
    f:SetFrameStrata("LOW")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    ApplyBox(f, { 0.085, 0.078, 0.068, 0.92 }, { 0.68, 0.54, 0.28, 0.88 }, 1)
    AddGoldCorners(f, 8)

    f:SetScript("OnDragStart", function(self)
        if AC.GetSetting("hudLocked") then
            return
        end
        self:StartMoving()
    end)

    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        if AC.charDB then
            AC.charDB.hudCardPos = { point = point, relPoint = relPoint, x = x, y = y }
        end
    end)

    f:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" then
            if AC.ToggleUI then AC.ToggleUI() end
        elseif button == "RightButton" then
            if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                if AC.Goals and AC.Goals.GetActiveProgress and AC.Goals.GetActiveProgress() then
                    AC.Goals.ToggleHUDDisplay()
                elseif AC.OpenGoalDialog then
                    AC.OpenGoalDialog()
                end
            else
                AC.ToggleHUDLock()
            end
        end
    end)

    f:SetScript("OnEnter", ShowHUDTooltip)
    f:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    f.ring = CreateMiniRing(f, 60)
    f.ring:SetPoint("LEFT", f, "LEFT", 12, 0)

    f.line1 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.line1:SetPoint("TOPLEFT", f.ring, "TOPRIGHT", 11, -3)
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

function AC.ApplyHUDCombatAlpha(inCombat)
    local alpha = (inCombat and AC.GetSetting("hudCombatFade")) and 0.32 or 1.0
    if AC.hudCard then
        AC.hudCard:SetAlpha(alpha)
    end
end

function AC.RefreshHUD()
    if not AC.db then
        return
    end
    if AC.GetSetting("hudMode") == "off" then
        if AC.hudCard then AC.hudCard:Hide() end
        return
    end

    AC.metrics.hudRefreshes = AC.metrics.hudRefreshes + 1
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), AC.db.summary.currentLevel or 1)
    local rawXpMax = AC.SafeNumber(AC.SafeCall(UnitXPMax, "player"), 0)
    local xp = AC.SafeNumber(AC.SafeCall(UnitXP, "player"), 0)
    local isMaxLevel = IsPlayerMaxLevel(lv, rawXpMax)
    local xpMax = math.max(1, rawXpMax)
    local pct = isMaxLevel and 100 or math.floor((xp / xpMax) * 100)

    local zoneName, zoneSec = AC.GetCurrentZoneLiveStats()
    local totalPlayed, levelPlayed = AC.GetLivePlayedSeconds()

    local c = BuildCardHUD()
    c:Show()

    -- Mode 1: Personal Goal Mode (takes priority when an active goal is pinned to HUD)
    local goalProg = (AC.Goals and AC.Goals.ShouldShowOnHUD and AC.Goals.ShouldShowOnHUD())
        and AC.Goals.GetActiveProgress() or nil
    if goalProg then
        c.ring:SetRingData(goalProg.pct or 0, string.format("%d%%", goalProg.pct or 0), L["目标"])
        c.line1:SetText(goalProg.line1 or "")
        c.line2:SetText(goalProg.line2 or "")
        c.line3:SetText(goalProg.line3 or "")
    elseif isMaxLevel then
        -- Mode 2: Max-Level Lv.60 Endgame / Collection Mode (zero dead XP/ETA fields!)
        local hs = AC.Heritage and AC.Heritage.GetSummary and AC.Heritage.GetSummary() or nil
        local hTotal = (hs and (hs.legacyPointsTotal or 0) > 0 and hs.legacyPointsTotal)
            or (AC.db.summary and (AC.db.summary.legacyPointsTotal or 0) > 0 and AC.db.summary.legacyPointsTotal)
            or (hs and hs.total) or (AC.db.summary and AC.db.summary.legacyTotal) or 0
        local hDone = (hs and (hs.legacyPointsTotal or 0) > 0 and (hs.legacyPointsCompleted or 0))
            or (AC.db.summary and (AC.db.summary.legacyPointsTotal or 0) > 0 and (AC.db.summary.legacyPointsCompleted or 0))
            or (hs and hs.completed) or (AC.db.summary and AC.db.summary.legacyCompleted) or 0
        local hPct = hTotal > 0 and math.floor((hDone / hTotal) * 100 + 0.5) or 100
        c.ring:SetRingData(hPct, hTotal > 0 and string.format("%d%%", hPct) or "MAX", "Lv." .. tostring(lv))

        local pinned = AC.Heritage and AC.Heritage.GetPinnedChallenge and AC.Heritage.GetPinnedChallenge() or nil
        local ze = AC.Heritage and AC.Heritage.GetCurrentZoneExplore() or nil
        if pinned and not pinned.completed then
            c.line1:SetText(string.format("★ %s %d/%d", pinned.name, pinned.cur, pinned.max))
        elseif ze and not ze.completed and ze.max > 0 then
            c.line1:SetText(string.format(L["%s · 探索 %d/%d"], zoneName, ze.cur, ze.max))
        else
            c.line1:SetText(string.format(L["%s · 累计 %.0fh"], zoneName, (totalPlayed or 0) / 3600))
        end

        local ins = AC.Profile and AC.Profile.GetCareerInsights and AC.Profile.GetCareerInsights(AC.charKey, "daily") or nil
        local bCleared = (ins and ins.bossCleared) or 0
        local bTotal = (ins and ins.bossTotal) or 0
        if bTotal > 0 then
            c.line2:SetText(string.format(L["传承点 %d/%d · 首领 %d/%d"], hDone, hTotal, bCleared, bTotal))
        else
            c.line2:SetText(string.format(L["传承点 %d/%d · 累计 %.0fh"], hDone, hTotal, (totalPlayed or 0) / 3600))
        end

        local mDelta = (ins and ins.mobsDelta) or 0
        local cDelta = (ins and ins.campsDelta) or 0
        local sessG = (AC.state and AC.state.sessionGoldDelta) or 0
        if mDelta > 0 or cDelta > 0 then
            c.line3:SetText(string.format(L["今日斩怪 +%d · 露营 +%d · %s"], mDelta, cDelta, AC.FormatSignedMoney(sessG)))
        else
            c.line3:SetText(string.format(L["斩怪 %d · 露营 %d · %s"],
                (ins and ins.mobsKilled) or (AC.db.summary and AC.db.summary.totalKills) or 0,
                (ins and ins.camps) or 0,
                AC.FormatSignedMoney(sessG)))
        end
    else
        -- Mode 3: Leveling Mode (Lv.1-59)
        local etaSec = AC.EstimateLevelETA()
        c.ring:SetProgress(lv, pct, false)
        local pinned = AC.Heritage and AC.Heritage.GetPinnedChallenge and AC.Heritage.GetPinnedChallenge() or nil
        local ze = AC.Heritage and AC.Heritage.GetCurrentZoneExplore() or nil
        if pinned and not pinned.completed then
            c.line1:SetText(string.format("★ %s %d/%d", pinned.name, pinned.cur, pinned.max))
        elseif ze and not ze.completed and ze.max > 0 then
            c.line1:SetText(string.format(L["%s · 探索 %d/%d"], zoneName, ze.cur, ze.max))
        else
            c.line1:SetText(string.format("%s · %s", zoneName, AC.FormatShortDuration(zoneSec)))
        end
        local etaPart = etaSec and (L["约剩 "] .. AC.FormatShortDuration(etaSec)) or L["估算中"]
        c.line2:SetText(string.format(L["本级 %s · %s"], AC.FormatShortDuration(levelPlayed), etaPart))
        local sum = AC.db.summary or {}
        c.line3:SetText(string.format(L["任务 %d · 击杀 %d · %s"],
            sum.levelQuests or 0, sum.levelKills or 0,
            AC.FormatSignedMoney(sum.levelGoldDelta or 0)))
    end

    -- Auto-fit card width cleanly so long zone names or durations never truncate
    local w1 = (c.line1.GetUnboundedStringWidth and c.line1:GetUnboundedStringWidth()) or c.line1:GetStringWidth() or 0
    local w2 = (c.line2.GetUnboundedStringWidth and c.line2:GetUnboundedStringWidth()) or c.line2:GetStringWidth() or 0
    local w3 = (c.line3.GetUnboundedStringWidth and c.line3:GetUnboundedStringWidth()) or c.line3:GetStringWidth() or 0
    local maxTextW = math.max(w1, w2, w3)
    local targetW = math.max(296, math.min(360, math.ceil(maxTextW) + 102))
    if math.abs((c:GetWidth() or 0) - targetW) >= 4 then
        c:SetWidth(targetW)
    end
end

function AC.SetHUDMode(mode)
    if mode == "on" then mode = "card" end
    if mode ~= "card" and mode ~= "off" then
        AC.Print(L["HUD 命令可选：|cFFFFD100on|r / |cFFFFD100off|r / |cFFFFD100lock|r / |cFFFFD100fade|r"])
        return
    end
    AC.SetSetting("hudMode", mode)
    AC.RefreshHUD()
    AC.Print(L["迷你圆环伴侣块 HUD 已"] .. (mode == "card" and L["|cFF4ADE80显示|r"] or L["|cFFF87171隐藏|r"]))
end

function AC.ToggleHUD()
    AC.SetHUDMode(AC.GetSetting("hudMode") == "off" and "card" or "off")
end

function AC.ToggleHUDLock()
    local locked = not AC.GetSetting("hudLocked")
    AC.SetSetting("hudLocked", locked)
    AC.Print(L["伴侣块 HUD 位置已"] .. (locked and L["|cFFF0CB7E锁定|r"] or L["|cFF4ADE80解锁（可自由拖动）|r"]))
end

function AC.ToggleHUDCombatFade()
    local fade = not AC.GetSetting("hudCombatFade")
    AC.SetSetting("hudCombatFade", fade)
    AC.Print(L["战斗中伴侣块自动淡出已"] .. (fade and L["|cFF4ADE80开启|r"] or L["|cFFF87171关闭|r"]))
end

AC.RegisterEvent("PLAYER_LOGIN", function()
    C_Timer.After(0.5, function()
        AC.RefreshHUD()
    end)
end)

AC.RegisterEvent("UPDATE_EXHAUSTION", function() AC.ScheduleHUDRefresh() end)
AC.RegisterEvent("PLAYER_REGEN_DISABLED", function() AC.ApplyHUDCombatAlpha(true) end)
AC.RegisterEvent("PLAYER_REGEN_ENABLED", function() AC.ApplyHUDCombatAlpha(false) end)
