-- ForeverTale: Dynamic Context-Aware On-Screen Companion Card HUD
-- Auto-switches visual theme & live telemetry across:
--   Raid (Epic Violet) > Battleground/Arena (Crimson) > 5-Man Dungeon (Emerald Cyan)
--   > Flight Taxi (Sky Blue) > Pinned Goal / Lv.60 Endgame / Lv.1-59 Leveling (Classic Obsidian Gold)
-- Zero CLEU, zero taint, zero idle OnUpdate, dirty-checked theme & ring updates.

local _, AC = ...
local L = AC.L

local MEDIA = "Interface\\AddOns\\ForeverTale\\Media\\"

-- Cohesive per-scene visual palettes (background, border, corner ornaments, ring glow, text hierarchy)
local SCENE_THEMES = {
    normal = {
        bg      = { 0.085, 0.078, 0.068, 0.92 },
        border  = { 0.68,  0.54,  0.28,  0.88 },
        corner  = { 0.88,  0.70,  0.34,  0.95 },
        ring    = { 0.98,  0.78,  0.32,  1.00 },
        center  = { 0.98,  0.88,  0.58 },
        sub     = { 0.72,  0.66,  0.56 },
        line1   = { 0.96,  0.91,  0.80 },
        line2   = { 0.92,  0.80,  0.52 },
        line3   = { 0.78,  0.74,  0.68 },
    },
    party = {
        bg      = { 0.055, 0.088, 0.095, 0.93 },
        border  = { 0.26,  0.72,  0.74,  0.92 },
        corner  = { 0.38,  0.90,  0.88,  0.96 },
        ring    = { 0.28,  0.88,  0.86,  1.00 },
        center  = { 0.64,  0.98,  0.96 },
        sub     = { 0.50,  0.82,  0.82 },
        line1   = { 0.78,  0.98,  0.96 },
        line2   = { 0.56,  0.88,  0.90 },
        line3   = { 0.74,  0.82,  0.82 },
    },
    raid = {
        bg      = { 0.090, 0.060, 0.118, 0.94 },
        border  = { 0.64,  0.40,  0.90,  0.92 },
        corner  = { 0.84,  0.64,  1.00,  0.96 },
        ring    = { 0.76,  0.48,  1.00,  1.00 },
        center  = { 0.92,  0.78,  1.00 },
        sub     = { 0.76,  0.64,  0.88 },
        line1   = { 0.95,  0.86,  1.00 },
        line2   = { 0.96,  0.78,  0.48 },
        line3   = { 0.80,  0.75,  0.86 },
    },
    pvp = {
        bg      = { 0.115, 0.054, 0.058, 0.94 },
        border  = { 0.84,  0.28,  0.28,  0.92 },
        corner  = { 1.00,  0.44,  0.38,  0.96 },
        ring    = { 0.96,  0.32,  0.32,  1.00 },
        center  = { 1.00,  0.78,  0.74 },
        sub     = { 0.88,  0.56,  0.54 },
        line1   = { 1.00,  0.85,  0.80 },
        line2   = { 0.98,  0.66,  0.46 },
        line3   = { 0.84,  0.74,  0.74 },
    },
    taxi = {
        bg      = { 0.058, 0.082, 0.116, 0.93 },
        border  = { 0.34,  0.66,  0.94,  0.92 },
        corner  = { 0.54,  0.82,  1.00,  0.96 },
        ring    = { 0.40,  0.78,  1.00,  1.00 },
        center  = { 0.76,  0.92,  1.00 },
        sub     = { 0.58,  0.78,  0.92 },
        line1   = { 0.84,  0.94,  1.00 },
        line2   = { 0.62,  0.84,  0.98 },
        line3   = { 0.74,  0.80,  0.86 },
    },
}

local function ApplyBox(frame, bg, border, edgeSize, opts)
    if AC.Surface and AC.Surface.Skin then
        local o = opts or {}
        if o.keepDark == nil then o.keepDark = true end
        AC.Surface.Skin(frame, bg, border, edgeSize or 1, o)
        return
    end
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
    if AC.Surface and AC.Surface.AddCornerFiligree then
        return AC.Surface.AddCornerFiligree(parent, len or 8, 2, SCENE_THEMES.normal.corner)
    end
end

local function ApplyHUDTheme(card, themeKey)
    local key = SCENE_THEMES[themeKey] and themeKey or "normal"
    if card._themeKey == key then
        return
    end
    card._themeKey = key
    local th = SCENE_THEMES[key]
    if card.SetBackdropColor then
        card:SetBackdropColor(th.bg[1], th.bg[2], th.bg[3], th.bg[4])
    end
    if card.SetBackdropBorderColor then
        card:SetBackdropBorderColor(th.border[1], th.border[2], th.border[3], th.border[4])
    end
    if card.pillar then
        if AC.Surface and AC.Surface.SetVerticalGradient then
            AC.Surface.SetVerticalGradient(card.pillar, 1.0, 0.96, 0.88, 0.98, th.ring[1], th.ring[2], th.ring[3], 0.96)
        else
            card.pillar:SetColorTexture(th.ring[1], th.ring[2], th.ring[3], 0.98)
        end
    end
    if card._corners then
        for i = 1, #card._corners do
            card._corners[i]:SetColorTexture(th.corner[1], th.corner[2], th.corner[3], th.corner[4])
        end
    end
    if card.ring and card.ring.SetThemeColors then
        card.ring:SetThemeColors(th.ring, th.center, th.sub)
    end
    card.line1:SetTextColor(th.line1[1], th.line1[2], th.line1[3])
    card.line2:SetTextColor(th.line2[1], th.line2[2], th.line2[3])
    card.line3:SetTextColor(th.line3[1], th.line3[2], th.line3[3])
end

local function IsPlayerMaxLevel(lv, rawXpMax)
    local maxLv = (type(GetMaxPlayerLevel) == "function" and AC.SafeNumber(AC.SafeCall(GetMaxPlayerLevel), 60)) or 60
    if maxLv <= 0 then maxLv = 60 end
    return (lv >= maxLv) or (rawXpMax <= 0 and lv >= 60)
end

local function FormatCompactNum(n)
    if AC.LiveScene and AC.LiveScene.FormatCompactNum then
        return AC.LiveScene.FormatCompactNum(n)
    end
    return tostring(math.floor(tonumber(n) or 0))
end

local function FormatClockMMSS(sec)
    sec = math.max(0, math.floor(tonumber(sec) or 0))
    local m = math.floor(sec / 60)
    local s = sec % 60
    if m > 0 then
        return string.format("%d:%02d", m, s)
    end
    return string.format("%ds", s)
end

local function ShouldShowPinnedOnLine1(pinned, ze)
    if not pinned or pinned.completed then
        return false
    end
    -- A zone-specific exploration pin should ONLY appear on HUD Line 1 while inside that zone;
    -- in any other zone, always show the player's actual current zone so the HUD never looks stale!
    if pinned.isExplore or pinned.isZoneExplore then
        return (ze ~= nil and ze.id == pinned.id)
    end
    return true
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
    local scene = AC.LiveScene and AC.LiveScene.GetContext and AC.LiveScene.GetContext() or { mode = "normal" }

    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:AddLine(string.format(L["|cFFF0CB7EForeverTale · Lv.%d %s|r"], lv, AC.db.meta.className or ""))

    -- Context Scene Live Breakdown at top of Tooltip
    if scene.mode == "raid" then
        local tag = scene.isDemo and L["（预览演示）"] or ""
        GameTooltip:AddLine(string.format(L["|cFFC084FC◆ 团队副本模式：%s%s|r"], scene.name or L["团队副本"], tag))
        GameTooltip:AddDoubleLine(L["本趟耗时 / 团队人数："],
            string.format("%s · %d/%d", AC.FormatDuration(scene.elapsedSec or 0), scene.groupMembers or 1, scene.maxPlayers or 40),
            0.78, 0.75, 0.84, 0.95, 0.86, 1.0)
        if (scene.savedTotal or 0) > 0 then
            GameTooltip:AddDoubleLine(L["副本进度 / 灭团："],
                string.format(L["%d/%d 首领 · 灭团 %d 次"], scene.savedDefeated or 0, scene.savedTotal, scene.bossWipes or 0),
                0.78, 0.75, 0.84, 0.96, 0.80, 0.46)
        else
            GameTooltip:AddDoubleLine(L["本趟首领 / 灭团："],
                string.format(L["斩杀 %d · 灭团 %d 次"], scene.bossKills or 0, scene.bossWipes or 0),
                0.78, 0.75, 0.84, 0.96, 0.80, 0.46)
        end
        if scene.activeBoss and scene.activeBoss.name then
            GameTooltip:AddDoubleLine(L["当前交战首领："],
                string.format(L["%s · 第 %d 把"], scene.activeBoss.name, scene.activeBoss.attempt or 1),
                0.78, 0.75, 0.84, 1.0, 0.56, 0.44)
        end
        GameTooltip:AddDoubleLine(L["本趟收获 / 账单："],
            string.format(L["紫装 +%d · 修理 -%s · 净 %s"],
                scene.lootEpic or 0, AC.FormatMoney(scene.repairCopper or 0), AC.FormatSignedMoney(scene.goldDelta or 0)),
            0.78, 0.75, 0.84, 0.46, 0.92, 0.64)
        GameTooltip:AddLine(" ")

    elseif scene.mode == "pvp" then
        local tag = scene.isDemo and L["（预览演示）"] or ""
        local modeTitle = scene.isArena and L["竞技场模式"] or L["战场模式"]
        GameTooltip:AddLine(string.format("|cFFF87171◆ %s：%s%s|r", modeTitle, scene.name or L["战场"], tag))
        GameTooltip:AddDoubleLine(L["本场时长 / 荣誉："],
            string.format(L["%s · 荣誉 +%s"], AC.FormatDuration(scene.elapsedSec or 0), FormatCompactNum(scene.honorGained or 0)),
            0.84, 0.75, 0.75, 1.0, 0.84, 0.46)
        GameTooltip:AddDoubleLine(L["战绩（人头 / HK / 阵亡）："],
            string.format("%d / %d / %d", scene.killingBlows or 0, scene.honorableKills or 0, scene.deaths or 0),
            0.84, 0.75, 0.75, 1.0, 0.68, 0.62)
        GameTooltip:AddDoubleLine(L["官方记分（伤害 / 治疗）："],
            string.format("%s / %s", FormatCompactNum(scene.damageDone or 0), FormatCompactNum(scene.healingDone or 0)),
            0.84, 0.75, 0.75, 0.50, 0.92, 0.86)
        GameTooltip:AddLine(" ")

    elseif scene.mode == "party" then
        local tag = scene.isDemo and L["（预览演示）"] or ""
        GameTooltip:AddLine(string.format(L["|cFF4FD1C5◆ 5人副本模式：%s%s|r"], scene.name or L["地下城"], tag))
        GameTooltip:AddDoubleLine(L["本趟耗时 / 队伍："],
            string.format("%s · %d/%d", AC.FormatDuration(scene.elapsedSec or 0), scene.groupMembers or 1, scene.maxPlayers or 5),
            0.74, 0.82, 0.82, 0.76, 0.98, 0.96)
        GameTooltip:AddDoubleLine(L["本趟战绩："],
            string.format(L["首领 %d · 击杀 %d · 阵亡 %d"], scene.bossKills or 0, scene.kills or 0, scene.deaths or 0),
            0.74, 0.82, 0.82, 0.96, 0.84, 0.48)
        local gearCnt = (scene.lootBlue or 0) + (scene.lootEpic or 0)
        GameTooltip:AddDoubleLine(L["本趟收获："],
            string.format(L["+%s XP · 蓝紫装 +%d · %s"],
                FormatCompactNum(scene.xpGained or 0), gearCnt, AC.FormatSignedMoney(scene.goldDelta or 0)),
            0.74, 0.82, 0.82, 0.46, 0.92, 0.64)
        local win = scene.instanceWindow
        if win then
            local wStr = string.format(L["1小时 %d/%d · 24小时 %d/%d"], win.inHour, win.maxHour, win.inDay, win.maxDay)
            if win.isLocked then
                wStr = wStr .. string.format(L["（已爆本 · 等 %s）"], AC.FormatShortDuration(win.waitSec))
            elseif win.nextFreeSec > 0 then
                wStr = wStr .. string.format(L["（%s后释放1席）"], AC.FormatShortDuration(win.nextFreeSec))
            end
            GameTooltip:AddDoubleLine(L["爆本窗口："], wStr,
                0.74, 0.82, 0.82, win.isLocked and 0.98 or (win.isWarning and 0.98 or 0.56), win.isLocked and 0.42 or 0.88, win.isLocked and 0.42 or 0.72)
        end
        GameTooltip:AddLine(" ")

    elseif scene.mode == "taxi" then
        local tag = scene.isDemo and L["（预览演示）"] or ""
        GameTooltip:AddLine(string.format(L["|cFF60A5FA◆ 飞行航旅模式%s|r"], tag))
        local origLbl = scene.fromNode or scene.fromZone or ""
        local destLbl = (scene.toNode and scene.toNode ~= "") and scene.toNode or (scene.curZone or "")
        GameTooltip:AddDoubleLine(L["当前航线："],
            string.format("%s -> %s", origLbl, destLbl),
            0.74, 0.80, 0.86, 0.82, 0.94, 1.0)
        if (scene.estimatedSec or 0) > 0 then
            local approx = (scene.durationSource == "seed") and "~" or ""
            local remLabel = scene.isOvertime and L["即将降落"] or (approx .. FormatClockMMSS(scene.remainingSec or 0))
            local srcNote = (scene.durationSource == "learned") and L["（实测校准）"] or L["（航线估算）"]
            GameTooltip:AddDoubleLine(L["预计倒计时 / 总耗时："],
                string.format("%s / %s%s %s", remLabel, approx, AC.FormatDuration(scene.estimatedSec), srcNote),
                0.74, 0.80, 0.86, 0.56, 0.94, 0.88)
        end
        GameTooltip:AddDoubleLine(L["本次飞行 / 累计航次："],
            string.format(L["%s · 第 %d 航次（累计 %s）"],
                AC.FormatDuration(scene.elapsedSec or 0), scene.totalFlights or 1,
                AC.FormatDuration(scene.totalFlightSeconds or 0)),
            0.74, 0.80, 0.86, 0.62, 0.86, 1.0)
        if (scene.costCopper or 0) > 0 then
            GameTooltip:AddDoubleLine(L["本趟航旅费用："], "-" .. AC.FormatMoney(scene.costCopper),
                0.74, 0.80, 0.86, 0.96, 0.78, 0.46)
        end
        GameTooltip:AddLine(" ")
    end

    local activeNav = AC.Navigator and AC.Navigator.GetActiveNav and AC.Navigator.GetActiveNav() or nil
    if activeNav then
        local navPos = activeNav.sameMap
            and string.format(L["%s ~%d码 (%.0f, %.0f)"], activeNav.dirLabel or "", activeNav.approxYards or 0, activeNav.x or 50, activeNav.y or 50)
            or string.format("%s (%.0f, %.0f)", activeNav.zoneKey or "", activeNav.x or 50, activeNav.y or 50)
        GameTooltip:AddDoubleLine(L["★ 3D 导航路标："],
            string.format("%s · %s", activeNav.title or "", navPos),
            0.46, 0.92, 0.86, 0.98, 0.88, 0.52)
        GameTooltip:AddLine(" ")
    end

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
    if AC.Analytics and AC.Analytics.AppendWarbandGoldTooltip then
        GameTooltip:AddLine(" ")
        AC.Analytics.AppendWarbandGoldTooltip(GameTooltip, nil, {
            compact = true,
            maxRows = 5,
            showPct = false,
        })
    end
    if AC.NextAction and AC.NextAction.GetTopAction then
        local topAct = AC.NextAction.GetTopAction(AC.charKey)
        if topAct and topAct.title and topAct.title ~= "" then
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine(
                L["★ 下一步建议："],
                topAct.shortTitle or topAct.title,
                0.96, 0.82, 0.44, 0.46, 0.94, 0.86
            )
        end
    end
    GameTooltip:AddLine(" ")
    local dynTxt = (AC.GetSetting("hudDynamicMode") ~= false) and L["自动"] or L["常态"]
    GameTooltip:AddLine(string.format(L["|cFF9CA3AF左键：手账 | Shift+左键：执行建议 | 右键：快捷设置 | Alt+右键：场景(%s)|r"], dynTxt))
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
    rightArc:SetTexture(MEDIA .. "RingLeftHalfWhite.tga")

    local leftClip = CreateFrame("Frame", nil, holder)
    leftClip:SetSize(halfW, size)
    leftClip:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    if leftClip.SetClipsChildren then leftClip:SetClipsChildren(true) end

    local leftArc = leftClip:CreateTexture(nil, "ARTWORK")
    leftArc:SetSize(size, size)
    leftArc:SetPoint("CENTER", holder, "CENTER", 0, 0)
    leftArc:SetTexture(MEDIA .. "RingLeftHalfWhite.tga")

    -- Luminous leading-edge tip spark on progress arc
    local tipDot = holder:CreateTexture(nil, "OVERLAY", nil, 4)
    tipDot:SetSize(7, 7)
    tipDot:SetTexture(MEDIA .. "DotSoft.tga")
    if type(tipDot.SetBlendMode) == "function" then pcall(tipDot.SetBlendMode, tipDot, "ADD") end
    tipDot:SetVertexColor(1, 0.96, 0.84, 0.92)
    tipDot:Hide()

    local pctText = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(pctText, "Section") end
    pctText:SetPoint("CENTER", holder, "CENTER", 0, 5)
    pctText:SetTextColor(0.98, 0.88, 0.58)

    local lvSub = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(lvSub, "Micro") end
    lvSub:SetPoint("CENTER", holder, "CENTER", 0, -8)
    lvSub:SetTextColor(0.72, 0.66, 0.56)

    function holder:SetThemeColors(ringRGB, centerRGB, subRGB)
        if ringRGB then
            rightArc:SetVertexColor(ringRGB[1], ringRGB[2], ringRGB[3], ringRGB[4] or 1)
            leftArc:SetVertexColor(ringRGB[1], ringRGB[2], ringRGB[3], ringRGB[4] or 1)
            tipDot:SetVertexColor(math.min(1, ringRGB[1] + 0.3), math.min(1, ringRGB[2] + 0.3), math.min(1, ringRGB[3] + 0.3), 0.95)
        end
        if centerRGB then
            pctText:SetTextColor(centerRGB[1], centerRGB[2], centerRGB[3])
        end
        if subRGB then
            lvSub:SetTextColor(subRGB[1], subRGB[2], subRGB[3])
        end
    end

    local defaultTh = SCENE_THEMES.normal
    holder:SetThemeColors(defaultTh.ring, defaultTh.center, defaultTh.sub)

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
            tipDot:Hide()
        elseif pct <= 50 then
            rightArc:Show()
            rightArc:SetRotation(-math.rad((pct / 50) * 180))
            leftArc:Hide()
        else
            rightArc:Show()
            rightArc:SetRotation(-math.rad(180))
            leftArc:Show()
            leftArc:SetRotation(math.pi - math.rad(((pct - 50) / 50) * 180))
        end
        if pct > 2 and pct < 99 then
            local rad = math.rad(90 - (pct / 100) * 360)
            local rMid = size * 0.40
            tipDot:ClearAllPoints()
            tipDot:SetPoint("CENTER", holder, "CENTER", math.cos(rad) * rMid, math.sin(rad) * rMid)
            tipDot:Show()
        else
            tipDot:Hide()
        end
    end

    function holder:SetProgress(lv, pct, isMaxLevel)
        local p = isMaxLevel and 100 or math.max(0, math.min(100, pct or 0))
        holder:SetRingData(p, isMaxLevel and "MAX" or string.format("%d%%", p), "Lv." .. tostring(lv or 1))
    end

    return holder
end

-- Compact Right-Click Quick-Settings Popover (Polestar-inspired, 0 UISpecialFrames, click-outside close!)
local hudQuickMenu = nil
local hudQuickCatcher = nil

local function HideHUDQuickMenu()
    if hudQuickMenu then hudQuickMenu:Hide() end
    if hudQuickCatcher then hudQuickCatcher:Hide() end
end

local function RefreshHUDQuickMenu()
    if not hudQuickMenu or not hudQuickMenu:IsShown() then return end
    for _, row in ipairs(hudQuickMenu.toggleRows or {}) do
        local on = row.getter()
        row.check:SetText(on and "|cFF4ADE80[★]|r" or "|cFF6B7280[  ]|r")
        row.lbl:SetTextColor(on and 0.96 or 0.68, on and 0.90 or 0.64, on and 0.74 or 0.56)
    end
    local curAlpha = tonumber(AC.GetSetting("hudOpacity")) or 1.0
    for _, ob in ipairs(hudQuickMenu.alphaBtns or {}) do
        local active = math.abs(curAlpha - ob.val) < 0.04
        ApplyBox(ob, active and { 0.22, 0.17, 0.09, 0.96 } or { 0.09, 0.08, 0.07, 0.92 },
            active and { 0.92, 0.74, 0.34, 0.95 } or { 0.34, 0.28, 0.20, 0.70 }, 1)
        ob.txt:SetTextColor(active and 0.98 or 0.72, active and 0.88 or 0.68, active and 0.56 or 0.58)
    end
    if hudQuickMenu.nextActionBtn and hudQuickMenu.nextActionBtn.txt then
        local topAct = (AC.NextAction and AC.NextAction.GetTopAction) and AC.NextAction.GetTopAction(AC.charKey) or nil
        hudQuickMenu.nextActionBtn._rec = topAct
        if topAct then
            hudQuickMenu.nextActionBtn.txt:SetText("★ " .. (topAct.shortTitle or topAct.title or L["下一步建议"]))
        else
            hudQuickMenu.nextActionBtn.txt:SetText(L["★ 打开全局快速检索"])
        end
    end
    if hudQuickMenu.navBtn and hudQuickMenu.navBtn.txt then
        local hasNav = (AC.Navigator and AC.Navigator.GetActiveNav and AC.Navigator.GetActiveNav() ~= nil)
        hudQuickMenu.navBtn.txt:SetText(hasNav and L["× 清除当前 3D 导航路标"] or L["★ 当前地图顺路探索导航"])
        hudQuickMenu.navBtn.txt:SetTextColor(hasNav and 0.98 or 0.46, hasNav and 0.64 or 0.92, hasNav and 0.56 or 0.86)
    end
    if hudQuickMenu.hideBtn and hudQuickMenu.hideBtn.txt then
        local hudOff = (AC.GetSetting("hudMode") == "off")
        if hudOff then
            ApplyBox(hudQuickMenu.hideBtn, { 0.08, 0.14, 0.10, 0.95 }, { 0.30, 0.76, 0.50, 0.86 }, 1)
            hudQuickMenu.hideBtn.txt:SetText(L["显示 HUD"])
            hudQuickMenu.hideBtn.txt:SetTextColor(0.56, 0.96, 0.70)
        else
            ApplyBox(hudQuickMenu.hideBtn, { 0.14, 0.08, 0.07, 0.94 }, { 0.54, 0.30, 0.26, 0.80 }, 1)
            hudQuickMenu.hideBtn.txt:SetText(L["隐藏 HUD"])
            hudQuickMenu.hideBtn.txt:SetTextColor(0.96, 0.68, 0.62)
        end
    end
end

local function ToggleHUDQuickMenu(anchor)
    if hudQuickMenu and hudQuickMenu:IsShown() then
        HideHUDQuickMenu()
        return
    end
    if not hudQuickMenu then
        hudQuickCatcher = CreateFrame("Button", nil, UIParent)
        hudQuickCatcher:SetAllPoints(UIParent)
        hudQuickCatcher:SetFrameStrata("DIALOG")
        hudQuickCatcher:SetFrameLevel(1)
        hudQuickCatcher:RegisterForClicks("AnyUp")
        hudQuickCatcher:SetScript("OnClick", HideHUDQuickMenu)
        hudQuickCatcher:Hide()

        local m = CreateFrame("Frame", "ForeverTaleHUDQuickMenu", UIParent)
        m:SetSize(238, 368)
        m:SetFrameStrata("DIALOG")
        m:SetFrameLevel(20)
        m:SetClampedToScreen(true)
        m:EnableMouse(true)
        ApplyBox(m, { 0.072, 0.062, 0.052, 0.98 }, { 0.86, 0.68, 0.30, 0.96 }, 1, { role = "hero", keepDark = true, shadow = true, shadowSpread = 10 })
        AddGoldCorners(m, 8)

        local hdr = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        hdr:SetPoint("TOPLEFT", 12, -10)
        hdr:SetText(L["★ HUD 快捷设置"])
        hdr:SetTextColor(0.96, 0.82, 0.44)

        local closeBtn = CreateFrame("Button", nil, m)
        closeBtn:SetSize(20, 20)
        closeBtn:SetPoint("TOPRIGHT", -6, -6)
        local ct = closeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ct:SetPoint("CENTER", 0, 0)
        ct:SetText("×")
        ct:SetTextColor(0.76, 0.70, 0.60)
        closeBtn:SetScript("OnClick", HideHUDQuickMenu)

        local div = m:CreateTexture(nil, "ARTWORK")
        div:SetPoint("TOPLEFT", 10, -30)
        div:SetPoint("TOPRIGHT", -10, -30)
        div:SetHeight(1)
        div:SetColorTexture(0.45, 0.36, 0.22, 0.65)

        local specs = {
            { label = L["锁定 HUD 位置"],     getter = function() return AC.GetSetting("hudLocked") == true end,          toggle = function() AC.ToggleHUDLock() end },
            { label = L["动态场景自动换肤"],   getter = function() return AC.GetSetting("hudDynamicMode") ~= false end,    toggle = function() AC.ToggleHUDDynamicMode() end },
            { label = L["离本战报小结"],       getter = function() return AC.GetSetting("hudRunSummary") ~= false end,     toggle = function() AC.ToggleHUDRunSummary() end },
            { label = L["战斗中自动淡出"],     getter = function() return AC.GetSetting("hudCombatFade") == true end,      toggle = function() AC.ToggleHUDCombatFade() end },
            { label = L["野外宿敌接近预警"],   getter = function() return AC.GetSetting("alertRivalRadar") ~= false end,   toggle = function()
                AC.SetSetting("alertRivalRadar", not (AC.GetSetting("alertRivalRadar") ~= false))
            end },
            { label = L["全局音效提示"],       getter = function() return AC.GetSetting("alertSound") == true end,         toggle = function()
                local nextVal = not (AC.GetSetting("alertSound") == true)
                AC.SetSetting("alertSound", nextVal)
                if nextVal and AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_save", { force = true }) end
            end },
        }
        m.toggleRows = {}
        for i, sp in ipairs(specs) do
            local row = CreateFrame("Button", nil, m)
            row:SetSize(218, 24)
            row:SetPoint("TOPLEFT", 10, -36 - (i - 1) * 26)
            row.hl = row:CreateTexture(nil, "BACKGROUND")
            row.hl:SetAllPoints(row)
            row.hl:SetColorTexture(0.24, 0.19, 0.11, 0.65)
            row.hl:Hide()
            row.check = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.check:SetPoint("LEFT", 4, 0)
            row.lbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.lbl:SetPoint("LEFT", 32, 0)
            row.lbl:SetText(sp.label)
            row.getter = sp.getter
            row:SetScript("OnEnter", function(s) s.hl:Show() end)
            row:SetScript("OnLeave", function(s) s.hl:Hide() end)
            row:SetScript("OnClick", function()
                sp.toggle()
                RefreshHUDQuickMenu()
            end)
            m.toggleRows[i] = row
        end

        local alphaLbl = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        alphaLbl:SetPoint("TOPLEFT", 14, -200)
        alphaLbl:SetText(L["不透明度"])
        alphaLbl:SetTextColor(0.76, 0.70, 0.58)

        m.alphaBtns = {}
        local alphaVals = { { val = 1.0, text = "100%" }, { val = 0.85, text = "85%" }, { val = 0.70, text = "70%" } }
        for i, av in ipairs(alphaVals) do
            local b = CreateFrame("Button", nil, m)
            b:SetSize(44, 20)
            b:SetPoint("TOPLEFT", 86 + (i - 1) * 48, -196)
            b.txt = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            b.txt:SetPoint("CENTER", 0, 0)
            b.txt:SetText(av.text)
            b.val = av.val
            b:SetScript("OnClick", function()
                AC.SetSetting("hudOpacity", av.val)
                AC.ApplyHUDCombatAlpha(type(InCombatLockdown) == "function" and InCombatLockdown() == true)
                RefreshHUDQuickMenu()
            end)
            m.alphaBtns[i] = b
        end

        local nextActionBtn = CreateFrame("Button", nil, m)
        nextActionBtn:SetSize(214, 24)
        nextActionBtn:SetPoint("TOPLEFT", 12, -226)
        ApplyBox(nextActionBtn, { 0.16, 0.12, 0.06, 0.96 }, { 0.86, 0.68, 0.30, 0.92 }, 1)
        nextActionBtn.txt = nextActionBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nextActionBtn.txt:SetPoint("LEFT", 8, 0)
        nextActionBtn.txt:SetPoint("RIGHT", -8, 0)
        nextActionBtn.txt:SetJustifyH("CENTER")
        nextActionBtn.txt:SetWordWrap(false)
        nextActionBtn.txt:SetText(L["★ 下一步冒险建议"])
        nextActionBtn.txt:SetTextColor(0.98, 0.88, 0.54)
        nextActionBtn:SetScript("OnClick", function(self)
            HideHUDQuickMenu()
            if self._rec and AC.NextAction and AC.NextAction.Execute then
                AC.NextAction.Execute(self._rec, false)
            elseif AC.QuickSearch and AC.QuickSearch.Open then
                AC.QuickSearch.Open()
            end
        end)
        m.nextActionBtn = nextActionBtn

        local navBtn = CreateFrame("Button", nil, m)
        navBtn:SetSize(214, 24)
        navBtn:SetPoint("TOPLEFT", 12, -256)
        ApplyBox(navBtn, { 0.08, 0.13, 0.13, 0.96 }, { 0.30, 0.76, 0.72, 0.88 }, 1)
        navBtn.txt = navBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        navBtn.txt:SetPoint("CENTER", 0, 0)
        navBtn.txt:SetText(L["★ 当前地图顺路探索导航"])
        navBtn.txt:SetTextColor(0.46, 0.92, 0.86)
        navBtn:SetScript("OnClick", function()
            if AC.Navigator then
                if AC.Navigator.GetActiveNav and AC.Navigator.GetActiveNav() then
                    AC.Navigator.ClearWaypoint()
                else
                    AC.Navigator.StartExplorationChain()
                end
            end
            HideHUDQuickMenu()
        end)
        m.navBtn = navBtn

        local noteBtn = CreateFrame("Button", nil, m)
        noteBtn:SetSize(104, 24)
        noteBtn:SetPoint("TOPLEFT", 12, -286)
        ApplyBox(noteBtn, { 0.12, 0.10, 0.08, 0.95 }, { 0.48, 0.38, 0.22, 0.80 }, 1)
        local nt = noteBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nt:SetPoint("CENTER", 0, 0)
        nt:SetText(L["记随笔"])
        nt:SetTextColor(0.94, 0.86, 0.66)
        noteBtn:SetScript("OnClick", function()
            HideHUDQuickMenu()
            if AC.OpenQuickNoteDialog then AC.OpenQuickNoteDialog() end
        end)

        local posterBtn = CreateFrame("Button", nil, m)
        posterBtn:SetSize(104, 24)
        posterBtn:SetPoint("TOPRIGHT", -12, -286)
        ApplyBox(posterBtn, { 0.12, 0.10, 0.08, 0.95 }, { 0.48, 0.38, 0.22, 0.80 }, 1)
        local pt = posterBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pt:SetPoint("CENTER", 0, 0)
        pt:SetText(L["手账卡片"])
        pt:SetTextColor(0.94, 0.86, 0.66)
        posterBtn:SetScript("OnClick", function()
            HideHUDQuickMenu()
            if AC.ShowPoster then AC.ShowPoster() end
        end)

        local div2 = m:CreateTexture(nil, "ARTWORK")
        div2:SetPoint("TOPLEFT", 10, -318)
        div2:SetPoint("TOPRIGHT", -10, -318)
        div2:SetHeight(1)
        div2:SetColorTexture(0.45, 0.36, 0.22, 0.55)

        local hideBtn = CreateFrame("Button", nil, m)
        hideBtn:SetSize(96, 26)
        hideBtn:SetPoint("BOTTOMLEFT", 12, 12)
        ApplyBox(hideBtn, { 0.14, 0.08, 0.07, 0.94 }, { 0.54, 0.30, 0.26, 0.80 }, 1)
        local ht = hideBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ht:SetPoint("CENTER", 0, 0)
        ht:SetText(L["隐藏 HUD"])
        ht:SetTextColor(0.96, 0.68, 0.62)
        hideBtn.txt = ht
        hideBtn:SetScript("OnClick", function()
            HideHUDQuickMenu()
            AC.ToggleHUD()
        end)
        m.hideBtn = hideBtn

        local allBtn = CreateFrame("Button", nil, m)
        allBtn:SetSize(110, 26)
        allBtn:SetPoint("BOTTOMRIGHT", -12, 12)
        ApplyBox(allBtn, { 0.19, 0.14, 0.08, 0.96 }, { 0.86, 0.68, 0.30, 0.92 }, 1)
        local at = allBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        at:SetPoint("CENTER", 0, 0)
        at:SetText(L["全部设置..."])
        at:SetTextColor(0.98, 0.88, 0.56)
        allBtn:SetScript("OnClick", function()
            HideHUDQuickMenu()
            if AC.OpenSettings then AC.OpenSettings() end
        end)

        m:SetScript("OnHide", function()
            if hudQuickCatcher then hudQuickCatcher:Hide() end
        end)
        if AC.EnableSafeEscapeClose then
            AC.EnableSafeEscapeClose(m, HideHUDQuickMenu)
        end
        m:Hide()
        hudQuickMenu = m
    end

    hudQuickMenu:ClearAllPoints()
    if anchor then
        hudQuickMenu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -6)
    else
        hudQuickMenu:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    hudQuickCatcher:Show()
    hudQuickMenu:Show()
    if AC.Motion and AC.Motion.PlayReveal then AC.Motion.PlayReveal(hudQuickMenu, 6, 0.12) end
    if hudQuickMenu.Raise then hudQuickMenu:Raise() end
    RefreshHUDQuickMenu()
end

local function BuildCardHUD()
    if AC.hudCard then
        return AC.hudCard
    end
    local f = CreateFrame("Frame", "ForeverTaleCardHUD", UIParent)
    f:SetSize(298, 88)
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
    ApplyBox(f, SCENE_THEMES.normal.bg, SCENE_THEMES.normal.border, 1, { role = "hud", keepDark = true, grain = true, shadow = true, shadowSpread = 10, shadowAlpha = 0.48 })
    AddGoldCorners(f, 8)

    -- Left 3px Luminous Scene Accent Pillar (auto-tints with Raid/Party/PvP/Taxi/Normal!)
    local pillar = f:CreateTexture(nil, "OVERLAY", nil, 3)
    pillar:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -8)
    pillar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 8)
    pillar:SetWidth(3)
    local nr = SCENE_THEMES.normal.ring
    if AC.Surface and AC.Surface.SetVerticalGradient then
        AC.Surface.SetVerticalGradient(pillar, 1.0, 0.96, 0.86, 0.98, nr[1], nr[2], nr[3], 0.95)
    else
        pillar:SetColorTexture(nr[1], nr[2], nr[3], 0.95)
    end
    f.pillar = pillar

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
            if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                local rec = AC.NextAction and AC.NextAction.GetTopAction(AC.charKey)
                if rec then
                    AC.NextAction.Execute(rec, false)
                    return
                end
            end
            if AC.ToggleUI then AC.ToggleUI() end
        elseif button == "RightButton" then
            if type(IsAltKeyDown) == "function" and IsAltKeyDown() then
                AC.ToggleHUDDynamicMode()
            elseif type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                if AC.Goals and AC.Goals.GetActiveProgress and AC.Goals.GetActiveProgress() then
                    AC.Goals.ToggleHUDDisplay()
                elseif AC.OpenGoalDialog then
                    AC.OpenGoalDialog()
                end
            else
                if GameTooltip then GameTooltip:Hide() end
                ToggleHUDQuickMenu(f)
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

    f._themeKey = "normal"
    AC.hudCard = f
    return f
end

function AC.ApplyHUDCombatAlpha(inCombat)
    local baseAlpha = tonumber(AC.GetSetting("hudOpacity")) or 1.0
    local alpha = (inCombat and AC.GetSetting("hudCombatFade")) and math.min(0.32, baseAlpha) or baseAlpha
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
    if not c:IsShown() then c:Show() end
    AC.ApplyHUDCombatAlpha(type(InCombatLockdown) == "function" and InCombatLockdown() == true)

    local scene = AC.LiveScene and AC.LiveScene.GetContext and AC.LiveScene.GetContext() or { mode = "normal" }

    -- Priority 1: Dynamic Context Scene Modes (Raid > PvP > 5-Man Party > Flight Taxi)
    if scene.mode == "raid" then
        ApplyHUDTheme(c, "raid")
        local def = scene.savedDefeated or 0
        local tot = scene.savedTotal or 0
        local bk = scene.bossKills or 0
        if tot > 0 then
            local rPct = math.floor((def / tot) * 100 + 0.5)
            c.ring:SetRingData(rPct, string.format("%d/%d", def, tot), L["团本"])
        else
            local rPct = math.min(100, math.max(12, bk * 15))
            local centerTxt = bk > 0 and ("★" .. tostring(bk)) or AC.FormatShortDuration(scene.elapsedSec or 0)
            c.ring:SetRingData(rPct, centerTxt, L["团本"])
        end

        local demoTag = scene.isDemo and L["[预览] "] or ""
        if scene.activeBoss and scene.activeBoss.name then
            c.line1:SetText(string.format(L["%s◆ %s · 第 %d 把"], demoTag, scene.activeBoss.name, scene.activeBoss.attempt or 1))
        else
            c.line1:SetText(string.format("%s◆ %s · %s", demoTag, scene.name or L["团队副本"], AC.FormatShortDuration(scene.elapsedSec or 0)))
        end

        if tot > 0 then
            c.line2:SetText(string.format(L["进度 %d/%d · 灭团 %d · 团员 %d/%d"],
                def, tot, scene.bossWipes or 0, scene.groupMembers or 1, scene.maxPlayers or 40))
        else
            c.line2:SetText(string.format(L["首领 %d · 灭团 %d · 团员 %d/%d"],
                bk, scene.bossWipes or 0, scene.groupMembers or 1, scene.maxPlayers or 40))
        end

        local rep = scene.repairCopper or 0
        local ep = scene.lootEpic or 0
        if rep > 0 then
            c.line3:SetText(string.format(L["紫装 +%d · 修理 -%s · 净 %s"],
                ep, AC.FormatMoney(rep), AC.FormatSignedMoney(scene.goldDelta or 0)))
        else
            c.line3:SetText(string.format(L["紫装 +%d · 阵亡 %d · 净 %s"],
                ep, scene.deaths or 0, AC.FormatSignedMoney(scene.goldDelta or 0)))
        end

    elseif scene.mode == "pvp" then
        ApplyHUDTheme(c, "pvp")
        local kb = scene.killingBlows or 0
        local hk = scene.honorableKills or 0
        local d = scene.deaths or 0
        local subLbl = scene.isArena and L["竞技场"] or L["战场"]
        if (kb + hk + d) > 0 then
            local ratioPct = math.floor(((kb + hk) / (kb + hk + d)) * 100 + 0.5)
            c.ring:SetRingData(math.max(10, ratioPct), string.format("%d-%d", kb, d), subLbl)
        else
            c.ring:SetRingData(100, AC.FormatShortDuration(scene.elapsedSec or 0), subLbl)
        end

        local demoTag = scene.isDemo and L["[预览] "] or ""
        c.line1:SetText(string.format("%s◆ %s · %s", demoTag, scene.name or subLbl, AC.FormatShortDuration(scene.elapsedSec or 0)))
        c.line2:SetText(string.format(L["人头 %d · 荣誉击杀 %d · 阵亡 %d"], kb, hk, d))
        local dmg, heal = scene.damageDone or 0, scene.healingDone or 0
        if heal > dmg and heal > 0 then
            c.line3:SetText(string.format(L["荣誉 +%s · 治疗 %s"], FormatCompactNum(scene.honorGained or 0), FormatCompactNum(heal)))
        else
            c.line3:SetText(string.format(L["荣誉 +%s · 伤害 %s"], FormatCompactNum(scene.honorGained or 0), FormatCompactNum(dmg)))
        end

    elseif scene.mode == "party" then
        ApplyHUDTheme(c, "party")
        local bk = scene.bossKills or 0
        local def = scene.savedDefeated or 0
        local tot = scene.savedTotal or 0
        if not isMaxLevel then
            c.ring:SetRingData(pct, string.format("%d%%", pct), L["副本"])
        elseif tot > 0 then
            c.ring:SetRingData(math.floor((def / tot) * 100 + 0.5), string.format("%d/%d", def, tot), L["副本"])
        else
            local rPct = math.min(100, math.max(15, bk * 25))
            local centerTxt = bk > 0 and ("★" .. tostring(bk)) or AC.FormatShortDuration(scene.elapsedSec or 0)
            c.ring:SetRingData(rPct, centerTxt, L["副本"])
        end

        local demoTag = scene.isDemo and L["[预览] "] or ""
        c.line1:SetText(string.format("%s◆ %s · %s", demoTag, scene.name or L["地下城"], AC.FormatShortDuration(scene.elapsedSec or 0)))
        local gearCnt = (scene.lootBlue or 0) + (scene.lootEpic or 0)
        if not isMaxLevel then
            c.line2:SetText(string.format(L["本趟 +%s XP · 首领 %d · 死 %d"],
                FormatCompactNum(scene.xpGained or 0), bk, scene.deaths or 0))
            if gearCnt > 0 then
                c.line3:SetText(string.format(L["蓝紫 +%d · 击杀 %d · %s"],
                    gearCnt, scene.kills or 0, AC.FormatSignedMoney(scene.goldDelta or 0)))
            else
                c.line3:SetText(string.format(L["击杀 %d · 净收支 %s"],
                    scene.kills or 0, AC.FormatSignedMoney(scene.goldDelta or 0)))
            end
        else
            c.line2:SetText(string.format(L["首领 %d · 蓝紫装 +%d · 死 %d"], bk, gearCnt, scene.deaths or 0))
            c.line3:SetText(string.format(L["队友 %d/%d · 净收支 %s"],
                scene.groupMembers or 1, scene.maxPlayers or 5, AC.FormatSignedMoney(scene.goldDelta or 0)))
        end

    elseif scene.mode == "taxi" then
        ApplyHUDTheme(c, "taxi")
        local el = scene.elapsedSec or 0
        local est = scene.estimatedSec or 0
        local demoTag = scene.isDemo and L["[预览] "] or ""
        local origLbl = scene.fromNode or scene.fromZone or zoneName
        local destLbl = (scene.toNode and scene.toNode ~= "") and scene.toNode
            or ((scene.curZone and scene.curZone ~= origLbl) and scene.curZone or nil)

        if est > 0 then
            local rem = math.max(0, est - el)
            local remPct = math.max(0, math.min(100, math.floor((rem / est) * 100 + 0.5)))
            local approx = (scene.durationSource == "seed") and "~" or ""
            if scene.isOvertime or rem <= 0 then
                c.ring:SetRingData(0, L["降落"], L["即将抵达"])
            else
                c.ring:SetRingData(remPct, approx .. FormatClockMMSS(rem), L["倒计时"])
            end
        else
            local arcPct = math.max(12, math.min(100, math.floor(((el % 120) / 120) * 100)))
            c.ring:SetRingData(arcPct, FormatClockMMSS(el), L["计时中"])
        end

        if destLbl then
            c.line1:SetText(string.format(L["%s◆ 航旅 · %s -> %s"], demoTag, origLbl, destLbl))
        else
            c.line1:SetText(string.format(L["%s◆ 航旅中 · %s"], demoTag, origLbl))
        end

        if est > 0 then
            local approx = (scene.durationSource == "seed") and "~" or ""
            if scene.isOvertime then
                c.line2:SetText(string.format(L["即将降落 · 已飞 %s · #%d"], AC.FormatDuration(el), scene.totalFlights or 1))
            else
                c.line2:SetText(string.format(L["预计 %s%s · 已飞 %s · #%d"],
                    approx, AC.FormatDuration(est), AC.FormatDuration(el), scene.totalFlights or 1))
            end
        else
            c.line2:SetText(string.format(L["首次航线计时 · 第 %d 次航班"], scene.totalFlights or 1))
        end

        if (scene.costCopper or 0) > 0 then
            c.line3:SetText(string.format(L["鸟费 -%s · 累计飞 %s"],
                AC.FormatMoney(scene.costCopper), AC.FormatShortDuration(scene.totalFlightSeconds or el)))
        elseif est == 0 then
            c.line3:SetText(L["降落后自动记住耗时 · 下次显倒计时"])
        else
            c.line3:SetText(string.format(L["云端累计飞行 %s"], AC.FormatDuration(scene.totalFlightSeconds or el)))
        end

    else
        -- Classic Obsidian Gold Normal Modes (Goal > Lv.60 Endgame > Lv.1-59 Leveling)
        ApplyHUDTheme(c, "normal")
        local goalProg = (AC.Goals and AC.Goals.ShouldShowOnHUD and AC.Goals.ShouldShowOnHUD())
            and AC.Goals.GetActiveProgress() or nil
        if goalProg then
            c.ring:SetRingData(goalProg.pct or 0, string.format("%d%%", goalProg.pct or 0), L["目标"])
            c.line1:SetText(goalProg.line1 or "")
            c.line2:SetText(goalProg.line2 or "")
            c.line3:SetText(goalProg.line3 or "")
        elseif isMaxLevel then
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
            if ShouldShowPinnedOnLine1(pinned, ze) then
                c.line1:SetText(string.format("★ %s %d/%d", pinned.name, pinned.cur, pinned.max))
            elseif ze and not ze.completed and ze.max > 0 then
                c.line1:SetText(string.format(L["%s · 探索 %d/%d"], zoneName, ze.cur, ze.max))
            else
                c.line1:SetText(string.format(L["%s · 累计 %s"], zoneName, AC.FormatPlayTime(totalPlayed or 0)))
            end

            local ins = AC.Profile and AC.Profile.GetCareerInsights and AC.Profile.GetCareerInsights(AC.charKey, "daily") or nil
            local bCleared = (ins and ins.bossCleared) or 0
            local bTotal = (ins and ins.bossTotal) or 0
            if bTotal > 0 then
                c.line2:SetText(string.format(L["传承点 %d/%d · 首领 %d/%d"], hDone, hTotal, bCleared, bTotal))
            else
                c.line2:SetText(string.format(L["传承点 %d/%d · 累计 %s"], hDone, hTotal, AC.FormatPlayTime(totalPlayed or 0)))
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
            local etaSec = AC.EstimateLevelETA()
            c.ring:SetProgress(lv, pct, false)
            local pinned = AC.Heritage and AC.Heritage.GetPinnedChallenge and AC.Heritage.GetPinnedChallenge() or nil
            local ze = AC.Heritage and AC.Heritage.GetCurrentZoneExplore() or nil
            if ShouldShowPinnedOnLine1(pinned, ze) then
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
    end

    -- Auto-fit card width cleanly so long zone names or durations never truncate
    local w1 = (c.line1.GetUnboundedStringWidth and c.line1:GetUnboundedStringWidth()) or c.line1:GetStringWidth() or 0
    local w2 = (c.line2.GetUnboundedStringWidth and c.line2:GetUnboundedStringWidth()) or c.line2:GetStringWidth() or 0
    local w3 = (c.line3.GetUnboundedStringWidth and c.line3:GetUnboundedStringWidth()) or c.line3:GetStringWidth() or 0
    local maxTextW = math.max(w1, w2, w3)
    local targetW = math.max(296, math.min(372, math.ceil(maxTextW) + 102))
    if math.abs((c:GetWidth() or 0) - targetW) >= 4 then
        c:SetWidth(targetW)
    end
end

function AC.SetHUDMode(mode)
    if mode == "on" then mode = "card" end
    if mode ~= "card" and mode ~= "off" then
        AC.Print(L["HUD 命令可选：|cFFFFD100on|r / |cFFFFD100off|r / |cFFFFD100lock|r / |cFFFFD100fade|r / |cFFFFD100dynamic|r / |cFFFFD100summary|r / |cFFFFD100demo|r"])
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

function AC.ToggleHUDDynamicMode()
    local nextVal = not (AC.GetSetting("hudDynamicMode") ~= false)
    AC.SetSetting("hudDynamicMode", nextVal)
    AC.RefreshHUD()
    AC.Print(L["HUD 场景自动切换（副本/团本/战场/航旅）已"] .. (nextVal and L["|cFF4ADE80开启|r"] or L["|cFFF87171关闭（锁定常态）|r"]))
end

function AC.ToggleHUDRunSummary()
    local nextVal = not (AC.GetSetting("hudRunSummary") ~= false)
    AC.SetSetting("hudRunSummary", nextVal)
    AC.Print(L["离开副本/战场聊天框战报小结已"] .. (nextVal and L["|cFF4ADE80开启|r"] or L["|cFFF87171关闭|r"]))
end

-- ============================================================================
-- Standard Draggable Minimap Button (Zero-Idle OnUpdate, Classic + Square Safe)
-- ============================================================================

local function UpdateMinimapButtonPosition(btn)
    if not btn or not Minimap then return end
    local angle = tonumber(AC.GetSetting("minimapAngle")) or 220
    local rad = math.rad(angle)
    local cosA, sinA = math.cos(rad), math.sin(rad)
    local halfW = ((Minimap.GetWidth and Minimap:GetWidth()) or 140) / 2
    local halfH = ((Minimap.GetHeight and Minimap:GetHeight()) or 140) / 2
    local rx = halfW + 8
    local ry = halfH + 8
    local px, py
    local shape = (type(GetMinimapShape) == "function") and GetMinimapShape() or "ROUND"
    if shape == "SQUARE" then
        px = math.max(-rx, math.min(rx, cosA * rx * 1.4142))
        py = math.max(-ry, math.min(ry, sinA * ry * 1.4142))
    else
        px = cosA * rx
        py = sinA * ry
    end
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", px, py)
end

local function ShowMinimapTooltip(owner)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:ClearLines()
    GameTooltip:AddDoubleLine(
        L["|cFFF0CB7EForeverTale|r"],
        "|cFF9CA3AFv" .. tostring(AC.VERSION or "") .. "|r",
        0.96, 0.82, 0.44, 0.62, 0.64, 0.68
    )

    if AC.db then
        local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db.summary and AC.db.summary.currentLevel) or 1)
        local totalPlayed = select(1, AC.GetLivePlayedSeconds())
        local _, zoneName = AC.GetPlayerMapInfo()
        local cls = (AC.db.meta and AC.db.meta.className) or ""
        local name = (AC.db.meta and AC.db.meta.name) or ""
        local cr, cg, cb = AC.GetClassColorRGB(AC.db.meta and AC.db.meta.classToken)
        GameTooltip:AddDoubleLine(
            string.format("%s · Lv.%d %s", name, lv, cls),
            AC.FormatPlayTime(totalPlayed),
            cr, cg, cb, 0.94, 0.88, 0.74
        )
        if zoneName and zoneName ~= "" then
            local ze = AC.Heritage and AC.Heritage.GetCurrentZoneExplore and AC.Heritage.GetCurrentZoneExplore() or nil
            local zRight = zoneName
            if ze and (ze.max or 0) > 0 then
                zRight = ze.completed
                    and (zoneName .. " · " .. L["已全图制霸"])
                    or string.format("%s · %d/%d (%d%%)", zoneName, ze.cur or 0, ze.max, ze.pct or 0)
            end
            GameTooltip:AddDoubleLine(L["当前区域："], zRight, 0.78, 0.75, 0.70, 0.45, 0.90, 0.86)
        end
        if AC.Heritage and AC.Heritage.GetSummary then
            local hs = AC.Heritage.GetSummary()
            if hs and (hs.legacyPointsTotal or 0) > 0 then
                GameTooltip:AddDoubleLine(
                    L["传承点数："],
                    string.format("%d / %d", hs.legacyPointsCompleted or 0, hs.legacyPointsTotal),
                    0.78, 0.75, 0.70, 0.96, 0.82, 0.44
                )
            end
        end
    end

    if AC.Analytics and AC.Analytics.AppendWarbandGoldTooltip then
        GameTooltip:AddLine(" ")
        AC.Analytics.AppendWarbandGoldTooltip(GameTooltip, nil, {
            compact = true,
            maxRows = 5,
            showPct = false,
        })
    end

    GameTooltip:AddLine(" ")
    local hudTxt = (AC.GetSetting("hudMode") == "off") and L["开启 HUD"] or L["隐藏 HUD"]
    GameTooltip:AddLine(L["|cFF9CA3AF左键：旅行手账 | 右键：快捷菜单|r"])
    GameTooltip:AddLine(string.format(L["|cFF9CA3AFShift+左键：%s | 拖拽：移动图标位置|r"], hudTxt))
    GameTooltip:Show()
end

local function BuildMinimapButton()
    if AC.minimapBtn then
        return AC.minimapBtn
    end
    if not Minimap then
        return nil
    end

    local btn = CreateFrame("Button", "ForeverTaleMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetPoint("CENTER", 0, 0)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetVertexColor(0.08, 0.06, 0.04, 0.92)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", 0, 0)
    icon:SetTexture(MEDIA .. "Logo.tga")
    icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    if btn.CreateMaskTexture then
        local mask = btn:CreateMaskTexture()
        mask:SetAllPoints(icon)
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        icon:AddMaskTexture(mask)
    end
    btn.icon = icon

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    local isDragging = false

    btn:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" and self.icon then
            self.icon:ClearAllPoints()
            self.icon:SetPoint("CENTER", 1, -1)
        end
    end)
    btn:SetScript("OnMouseUp", function(self)
        if self.icon then
            self.icon:ClearAllPoints()
            self.icon:SetPoint("CENTER", 0, 0)
        end
    end)

    btn:SetScript("OnDragStart", function(self)
        isDragging = true
        if GameTooltip then GameTooltip:Hide() end
        self:SetScript("OnUpdate", function(s)
            if not Minimap or not Minimap.GetCenter or type(GetCursorPosition) ~= "function" then
                return
            end
            local mx, my = Minimap:GetCenter()
            if not mx or not my then return end
            local scale = (Minimap.GetEffectiveScale and Minimap:GetEffectiveScale()) or 1
            local cx, cy = GetCursorPosition()
            cx, cy = cx / scale, cy / scale
            local angle = math.deg(math.atan2(cy - my, cx - mx))
            if angle < 0 then angle = angle + 360 end
            AC.SetSetting("minimapAngle", math.floor(angle + 0.5))
            UpdateMinimapButtonPosition(s)
        end)
    end)

    btn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        C_Timer.After(0.05, function() isDragging = false end)
    end)

    btn:SetScript("OnClick", function(self, button)
        if isDragging then return end
        if button == "RightButton" then
            if GameTooltip then GameTooltip:Hide() end
            ToggleHUDQuickMenu(self)
        elseif button == "LeftButton" then
            if IsShiftKeyDown and IsShiftKeyDown() then
                AC.ToggleHUD()
            elseif AC.ToggleUI then
                AC.ToggleUI()
            end
        end
    end)

    btn:SetScript("OnEnter", ShowMinimapTooltip)
    btn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    AC.minimapBtn = btn
    UpdateMinimapButtonPosition(btn)
    return btn
end

function AC.RefreshMinimapButton()
    if AC.GetSetting("showMinimapButton") == false then
        if AC.minimapBtn then
            AC.minimapBtn:SetScript("OnUpdate", nil)
            AC.minimapBtn:Hide()
        end
        return
    end
    local btn = BuildMinimapButton()
    if btn then
        UpdateMinimapButtonPosition(btn)
        btn:Show()
    end
end

function AC.SetMinimapButtonShown(show)
    AC.SetSetting("showMinimapButton", show == true)
    AC.RefreshMinimapButton()
    AC.Print(L["小地图快捷按钮已"] .. (show and L["|cFF4ADE80显示|r"] or L["|cFFF87171隐藏|r"]))
end

function AC.ToggleMinimapButton()
    AC.SetMinimapButtonShown(AC.GetSetting("showMinimapButton") == false)
end

AC.RegisterEvent("PLAYER_LOGIN", function()
    C_Timer.After(0.5, function()
        AC.RefreshHUD()
        AC.RefreshMinimapButton()
    end)
end)

AC.RegisterEvent("UPDATE_EXHAUSTION", function() AC.ScheduleHUDRefresh() end)
AC.RegisterEvent("PLAYER_REGEN_DISABLED", function() AC.ApplyHUDCombatAlpha(true) end)
AC.RegisterEvent("PLAYER_REGEN_ENABLED", function() AC.ApplyHUDCombatAlpha(false) end)
