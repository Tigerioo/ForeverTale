-- ForeverTale: Personal Goal Mode Engine (AC.Goals)
-- Auto-tracked goals pinned right onto Companion HUD with celebration & history.

local _, AC = ...
local L = AC.L

-- ============================================================================
-- 7. Personal Goal Mode Engine (AC.Goals — v1.1.0)
-- Auto-tracked goals pinned right onto Companion HUD with celebration & history.
-- Supported kinds: gold | earn | boss | heritage | camp | mobs | quests | prof | rep
-- ============================================================================

local Goals = {}
AC.Goals = Goals

local function EnsureGoalsDB()
    if not AC.db then return nil end
    AC.db.goals = AC.db.goals or { active = nil, history = {}, hudDisplay = true }
    AC.db.goals.history = AC.db.goals.history or {}
    if AC.db.goals.hudDisplay == nil then
        AC.db.goals.hudDisplay = true
    end
    return AC.db.goals
end

local function MeasureGoalValue(kind, subKey)
    local curMoney = AC.SafeNumber(AC.SafeCall(GetMoney), (AC.db and AC.db.summary and AC.db.summary.lastMoney) or 0)
    if kind == "gold" or kind == "earn" then
        return curMoney
    end
    local ins = AC.Profile.GetCareerInsights(AC.charKey, "daily")
    if kind == "boss" then
        return (ins and ins.bossCleared) or 0
    elseif kind == "heritage" then
        local h = AC.Heritage and AC.Heritage.GetSummary and AC.Heritage.GetSummary() or nil
        if h and (h.legacyPointsTotal or 0) > 0 then
            return h.legacyPointsCompleted or 0
        end
        return (h and h.completed) or (AC.db and AC.db.summary and AC.db.summary.legacyPointsCompleted) or (AC.db and AC.db.summary and AC.db.summary.legacyCompleted) or 0
    elseif kind == "camp" then
        return (ins and ins.camps) or 0
    elseif kind == "mobs" then
        -- Unified lifetime truth: official Blizzard statistic first, addon counter only as fallback
        local official = (ins and ins.mobsKilled) or 0
        return official > 0 and official or ((AC.db and AC.db.summary and AC.db.summary.totalKills) or 0)
    elseif kind == "quests" then
        -- Unified lifetime truth: official Blizzard statistic first (never C_QuestLog.GetAllCompletedQuestIDs hidden flags)
        local official = (ins and ins.officialQuests) or 0
        return official > 0 and official or ((AC.db and AC.db.summary and AC.db.summary.totalQuests) or 0)
    elseif kind == "prof" then
        local sp = AC.db and AC.db.serverProfile
        local best = 0
        for _, pr in ipairs((sp and sp.professions) or {}) do
            if subKey and subKey ~= "" then
                if pr.name == subKey or (pr.name and pr.name:find(subKey, 1, true)) then
                    return pr.rank or 0, pr.name
                end
            elseif pr.isPrimary and (pr.rank or 0) > best then
                best = pr.rank or 0
            end
        end
        return best
    elseif kind == "rep" then
        local sp = AC.db and AC.db.serverProfile
        local bestVal, bestStanding, bestName = 0, 4, subKey or ""
        for _, r in ipairs((sp and sp.reputations) or {}) do
            if subKey and subKey ~= "" then
                if r.name == subKey or (r.name and r.name:find(subKey, 1, true)) then
                    return r.value or 0, r.name, r.standing or 4
                end
            elseif (r.value or 0) > bestVal then
                bestVal = r.value or 0
                bestStanding = r.standing or 4
                bestName = r.name or ""
            end
        end
        return bestVal, bestName, bestStanding
    end
    return 0
end

local function BuildDefaultGoalTitle(kind, target, subKey)
    if kind == "gold" then
        return string.format(L["攒够 %d金"], math.floor(target))
    elseif kind == "earn" then
        return string.format(L["净赚 %d金"], math.floor(target))
    elseif kind == "boss" then
        return string.format(L["副本首领通关 %d 个"], math.floor(target))
    elseif kind == "heritage" then
        return string.format(L["传承点亮 %d 项"], math.floor(target))
    elseif kind == "camp" then
        return string.format(L["野外露营 %d 次"], math.floor(target))
    elseif kind == "mobs" then
        return string.format(L["累计斩怪 %d"], math.floor(target))
    elseif kind == "quests" then
        return string.format(L["完成任务 %d 个"], math.floor(target))
    elseif kind == "prof" then
        local nm = (subKey and subKey ~= "") and subKey or L["主专业"]
        return string.format(L["%s冲到 %d"], nm, math.floor(target))
    elseif kind == "rep" then
        local nm = (subKey and subKey ~= "") and subKey or L["声望"]
        local stLbl = AC.Profile.GetStandingLabel(target >= 8 and 8 or (target >= 7 and 7 or 6))
        return string.format(L["%s冲到%s"], nm, stLbl)
    end
    return L["个人小目标"]
end

function Goals.SetGoal(kind, target, customTitle, subKey)
    local gdb = EnsureGoalsDB()
    if not gdb then return false end
    kind = (kind or "gold"):lower()
    if kind == "money" or kind == "g" then kind = "gold" end
    if kind == "bosses" then kind = "boss" end
    if kind == "legacy" then kind = "heritage" end
    if kind == "camps" then kind = "camp" end
    if kind == "kills" or kind == "mob" then kind = "mobs" end
    if kind == "quest" then kind = "quests" end
    if kind == "profession" then kind = "prof" end
    if kind == "reputation" then kind = "rep" end

    local valid = { gold = true, earn = true, boss = true, heritage = true, camp = true, mobs = true, quests = true, prof = true, rep = true }
    if not valid[kind] then
        return false
    end

    target = tonumber(target) or 0
    if kind == "rep" and target <= 0 then target = 8 end -- Default Exalted
    if target <= 0 then
        return false
    end

    local startVal, resolvedName = MeasureGoalValue(kind, subKey)
    local resolvedSub = (subKey and subKey ~= "") and subKey or (type(resolvedName) == "string" and resolvedName or "")
    local title = (customTitle and customTitle ~= "") and customTitle or BuildDefaultGoalTitle(kind, target, resolvedSub)
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db.summary and AC.db.summary.currentLevel) or 1)

    gdb.active = {
        id = AC.NextEventId(),
        kind = kind,
        target = target,
        subKey = resolvedSub,
        title = title,
        startVal = startVal or 0,
        createdAt = AC.Now(),
        createdLevel = lv,
    }
    gdb.hudDisplay = true

    AC.Print(string.format(L["已设定目标并钉选到 HUD：|cFFFFD100%s|r"], title))
    Goals.CheckCompletion()
    if AC.RefreshHUD then AC.RefreshHUD() end
    if AC.RefreshUI then AC.RefreshUI() end
    return true
end

function Goals.ClearActive()
    local gdb = EnsureGoalsDB()
    if not gdb then return end
    if gdb.active then
        local old = gdb.active.title or L["个人小目标"]
        gdb.active = nil
        AC.Print(string.format(L["已取消当前目标：%s（HUD 已切回默认模式）"], old))
    else
        AC.Print(L["当前没有进行中的目标。"])
    end
    if AC.RefreshHUD then AC.RefreshHUD() end
    if AC.RefreshUI then AC.RefreshUI() end
end

function Goals.ToggleHUDDisplay()
    local gdb = EnsureGoalsDB()
    if not gdb or not gdb.active then
        AC.Print(L["当前没有进行中的目标，输入 |cFFFFD100/ft goal|r 设定一个吧！"])
        return false
    end
    gdb.hudDisplay = not gdb.hudDisplay
    AC.Print(gdb.hudDisplay and L["HUD 已切换为：|cFFF0CB7E目标模式|r"] or L["HUD 已临时切回：|cFF67DED4默认模式|r（目标仍在后台追踪）"])
    if AC.RefreshHUD then AC.RefreshHUD() end
    return gdb.hudDisplay
end

function Goals.ShouldShowOnHUD()
    local gdb = EnsureGoalsDB()
    return gdb ~= nil and gdb.active ~= nil and gdb.hudDisplay == true
end

function Goals.GetHistory()
    local gdb = EnsureGoalsDB()
    return (gdb and gdb.history) or {}
end

function Goals.GetActiveProgress()
    local gdb = EnsureGoalsDB()
    local g = gdb and gdb.active
    if not g then return nil end

    local ins = AC.Profile.GetCareerInsights(AC.charKey, "daily")
    local kind = g.kind
    local curRaw, _, standing = MeasureGoalValue(kind, g.subKey)
    curRaw = curRaw or 0

    local current, targetVal, remaining, pct = 0, 1, 0, 0
    local line2, line3 = "", ""

    if kind == "gold" then
        targetVal = math.max(10000, math.floor((g.target or 1) * 10000))
        current = curRaw
        remaining = math.max(0, targetVal - current)
        pct = math.min(100, math.floor((current / targetVal) * 100))
        line2 = string.format(L["%s / %d金 · 差 %s"], AC.FormatMoney(current), math.floor(g.target), AC.FormatMoney(remaining))
        local sessG = (AC.state and AC.state.sessionGoldDelta) or 0
        local avgDay = (ins and ins.goldAvgDay) or 0
        local etaPart = ""
        if remaining > 0 and avgDay > 0 then
            local days = math.max(1, math.ceil(remaining / avgDay))
            etaPart = string.format(L[" · 约 %d 天"], days)
        end
        line3 = string.format(L["本次 %s%s"], AC.FormatSignedMoney(sessG), etaPart)
    elseif kind == "earn" then
        targetVal = math.max(10000, math.floor((g.target or 1) * 10000))
        current = math.max(0, curRaw - (g.startVal or 0))
        remaining = math.max(0, targetVal - current)
        pct = math.min(100, math.floor((current / targetVal) * 100))
        line2 = string.format(L["已赚 %s / %d金"], AC.FormatMoney(current), math.floor(g.target))
        local sessG = (AC.state and AC.state.sessionGoldDelta) or 0
        line3 = string.format(L["还差 %s · 本次 %s"], AC.FormatMoney(remaining), AC.FormatSignedMoney(sessG))
    elseif kind == "rep" then
        -- Reputation threshold values: Honored=9000, Revered=21000, Exalted=42000
        local tStanding = g.target >= 8 and 8 or (g.target >= 7 and 7 or 6)
        targetVal = (tStanding == 8 and 42000) or (tStanding == 7 and 21000) or 9000
        current = math.max(0, curRaw)
        remaining = math.max(0, targetVal - current)
        pct = ((standing or 0) >= tStanding) and 100 or math.min(100, math.floor((current / targetVal) * 100))
        line2 = string.format("%s · %d / %d", AC.Profile.GetStandingLabel(standing or 4), current, targetVal)
        line3 = string.format(L["目标 %s · 还差 %d"], AC.Profile.GetStandingLabel(tStanding), remaining)
    else
        targetVal = math.max(1, math.floor(g.target or 1))
        current = curRaw
        remaining = math.max(0, targetVal - current)
        pct = math.min(100, math.floor((current / targetVal) * 100))
        line2 = string.format(L["进度 %d / %d · 还差 %d"], current, targetVal, remaining)
        local delta = 0
        if kind == "camp" then delta = (ins and ins.campsDelta) or 0
        elseif kind == "mobs" then delta = (ins and ins.mobsDelta) or 0
        end
        local zoneName = AC.GetCurrentZoneLiveStats and select(1, AC.GetCurrentZoneLiveStats()) or L["艾泽拉斯"]
        if delta > 0 then
            line3 = string.format(L["今日 +%d · %s"], delta, zoneName)
        else
            local elapsed = math.max(0, AC.Now() - (g.createdAt or AC.Now()))
            line3 = string.format(L["已追踪 %s · %s"], AC.FormatShortDuration(elapsed), zoneName)
        end
    end

    return {
        goal = g,
        title = g.title or L["个人小目标"],
        current = current,
        target = targetVal,
        remaining = remaining,
        pct = pct,
        completed = (pct >= 100),
        line1 = "★ " .. (g.title or L["个人小目标"]),
        line2 = line2,
        line3 = line3,
    }
end

function Goals.CheckCompletion()
    local gdb = EnsureGoalsDB()
    if not gdb or not gdb.active then return false end
    local prog = Goals.GetActiveProgress()
    if not prog or not prog.completed then return false end

    local g = gdb.active
    local now = AC.Now()
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db.summary and AC.db.summary.currentLevel) or 1)
    local _, zone = AC.GetPlayerMapInfo()
    local dur = math.max(0, now - (g.createdAt or now))

    table.insert(gdb.history, {
        id = g.id,
        kind = g.kind,
        title = g.title,
        target = g.target,
        createdAt = g.createdAt,
        completedAt = now,
        durationSec = dur,
        completedLevel = lv,
        completedZone = zone or L["艾泽拉斯"],
    })
    gdb.active = nil

    AC.AddMilestone("goal_complete", L["目标达成："] .. (g.title or L["个人小目标"]), {
        kind = g.kind,
        target = g.target,
        durationSec = dur,
    }, false, lv)

    if AC.Alerts then
        AC.Alerts.NotifyBanner({
            icon = "Interface\\Icons\\INV_Misc_Coin_02",
            title = L["★ 目标达成："] .. (g.title or "") .. "！",
            subtitle = string.format(L["Lv.%d · %s · 耗时 %s 顺利达成"], lv, zone or L["艾泽拉斯"], AC.FormatDuration(dur)),
            accent = "gold",
            allowNote = true,
            allowPoster = true,
        })
        if AC.Alerts.BroadcastToGuild then
            AC.Alerts.BroadcastToGuild(string.format(
                L["[ForeverTale] 个人目标达成：「%s」（耗时 %s）！"],
                g.title or "", AC.FormatDuration(dur)
            ), false)
        end
    end
    AC.Print(string.format(L["|cFF4ADE80★ 恭喜！个人目标已达成：|r|cFFFFD100%s|r（耗时 %s）"], g.title or "", AC.FormatDuration(dur)))
    if AC.RefreshHUD then AC.RefreshHUD() end
    if AC.RefreshUI then AC.RefreshUI() end
    return true
end

