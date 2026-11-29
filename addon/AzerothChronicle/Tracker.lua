-- Azeroth Chronicle: Gameplay Event Tracker
-- Collects session time, level-ups, zone footprints (AFK-excluded), quests,
-- combat kills (dual-source: CLEU + XP chat for WoW Forever 1.60.x safety),
-- death attribution, categorized gold ledger, companions, and milestones.

local _, AC = ...

-- Runtime state (transient, never persisted directly)
AC.state = {
    session = nil,
    currentZone = nil,
    lastMoney = 0,
    moneyContext = "other",
    suppressTimePlayedChat = false,
    pendingLevelUp = nil,
    lastTriggerSource = nil, -- { kind = "quest"|"kill", label = "..." }
    recentDamage = {},       -- ring buffer of last 5 hits taken (for death attribution)
    lastTargetName = nil,
    lastTargetRank = "normal",
    lastTargetNpcId = 0,
    lastHeartBeat = 0,
    sessionKills = 0,
    sessionDeaths = 0,
    sessionQuests = 0,
    sessionGoldDelta = 0,
    sessionXpGained = 0,
    lastXp = 0,
    lastXpMax = 0,
    xpSamples = {},          -- { { ts = epoch, gain = xp }, ... } rolling 15-min window
    sprintNotifiedLevel = 0, -- prevents repeating 90% sprint pill for same level
    avengedInSession = {},   -- [killerName] = true
    knownZones = nil,        -- cached set of zones already recorded in DB
}

-- Build a Lua pattern from Blizzard's localized COMBATLOG_XPGAIN_FIRSTPERSON ("%s死亡，你获得%d点经验值。")
local XP_GAIN_PATTERNS = {
    "^(.+)死亡，你获得",
    "^(.+)死亡了，你获得",
    "^(.+) dies, you gain",
}
if type(COMBATLOG_XPGAIN_FIRSTPERSON) == "string" then
    local pat = COMBATLOG_XPGAIN_FIRSTPERSON
        :gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
        :gsub("%%%%s", "(.+)")
        :gsub("%%%%d", "%%d+")
    table.insert(XP_GAIN_PATTERNS, 1, "^" .. pat)
end

function AC.GetCurrentZoneLiveStats()
    local _, zone = AC.GetPlayerMapInfo()
    local sec = 0
    if AC.db and AC.db.summary and AC.db.summary.levelZoneSeconds then
        sec = AC.db.summary.levelZoneSeconds[zone] or 0
    elseif AC.state.currentZone and AC.state.currentZone.zone == zone then
        sec = AC.state.currentZone.activeSeconds or 0
    end
    return zone, sec
end

function AC.EstimateLevelETA()
    local xp = UnitXP("player") or 0
    local xpMax = math.max(1, UnitXPMax("player") or 1)
    local remaining = math.max(0, xpMax - xp)
    if remaining == 0 then
        return 0, 0
    end

    local now = AC.Now()
    local cutoff = now - 900 -- 15-minute rolling window
    local samples = AC.state.xpSamples
    while #samples > 0 and samples[1].ts < cutoff do
        table.remove(samples, 1)
    end

    local totalGain = 0
    for _, s in ipairs(samples) do
        totalGain = totalGain + (s.gain or 0)
    end

    if #samples >= 2 and totalGain > 0 then
        local span = math.max(60, now - samples[1].ts)
        local ratePerSec = totalGain / span
        if ratePerSec > 0 then
            return math.floor(remaining / ratePerSec), ratePerSec * 3600
        end
    end

    -- Fallback: current level average rate
    local lvlSec = AC.db and AC.db.summary and AC.db.summary.levelPlayedSec or 0
    if xp > 0 and lvlSec >= 120 then
        local ratePerSec = xp / lvlSec
        if ratePerSec > 0 then
            return math.floor(remaining / ratePerSec), ratePerSec * 3600
        end
    end

    return nil, 0
end

local function EnsureKnownZones()
    if AC.state.knownZones or not AC.db then
        return
    end
    local set = {}
    for _, zs in ipairs(AC.db.zoneSessions or {}) do
        if zs.zone then
            set[zs.zone] = true
        end
    end
    AC.state.knownZones = set
end

local function HasBeenKilledBy(npcName)
    if not AC.db or not npcName or npcName == "" then
        return false
    end
    for _, dr in ipairs(AC.db.deathRecords or {}) do
        if dr.killerName == npcName then
            return true
        end
    end
    return false
end

-- ============================================================================
-- 1. Safe RequestTimePlayed (DO NOT overwrite ChatFrame_DisplayTimePlayed!
--    Overwriting Blizzard ChatFrame globals taints ChatFrame & triggers ADDON_ACTION_BLOCKED.)
-- ============================================================================

function AC.RequestSilentTimePlayed()
    if type(RequestTimePlayed) == "function" then
        pcall(RequestTimePlayed)
    end
end

-- ============================================================================
-- 2. Milestone Helper
-- ============================================================================

function AC.AddMilestone(milestoneType, title, detail, takeScreenshot)
    if not AC.db then
        return
    end
    local mapID, zone, subzone = AC.GetPlayerMapInfo()
    local ts = AC.Now()
    local entry = {
        id = AC.NextEventId(),
        level = UnitLevel("player") or AC.db.summary.currentLevel or 1,
        occurredAt = ts,
        type = milestoneType,
        title = title,
        mapId = mapID,
        zone = zone,
        subzone = subzone,
        detail = detail or {},
    }
    table.insert(AC.db.milestones, entry)

    if takeScreenshot and AzerothChronicleDB and AzerothChronicleDB.settings
        and AzerothChronicleDB.settings.autoScreenshotOnLevelUp and Screenshot then
        C_Timer.After(0.5, function()
            pcall(Screenshot)
        end)
    end

    if AC.RefreshUI then
        AC.RefreshUI()
    end
    return entry
end

-- ============================================================================
-- 3. Session & Zone Footprint Tracking (AFK-Excluded)
-- ============================================================================

local function FlushCurrentZone(now)
    local cz = AC.state.currentZone
    if not cz then
        return
    end
    if cz.activeSeconds > 0 then
        table.insert(AC.db.zoneSessions, {
            id = AC.NextEventId(),
            sessionId = AC.state.session and AC.state.session.sessionId or "",
            level = cz.level,
            mapId = cz.mapId,
            zone = cz.zone,
            subzone = cz.subzone,
            enteredAt = cz.enteredAt,
            leftAt = now,
            activeSeconds = cz.activeSeconds,
        })
    end
    AC.state.currentZone = nil
end

local function SwitchZoneIfNeeded(now)
    local mapID, zone, subzone = AC.GetPlayerMapInfo()
    local level = UnitLevel("player") or 1
    local cz = AC.state.currentZone
    if cz and cz.mapId == mapID and cz.zone == zone and cz.level == level then
        cz.subzone = subzone
        return
    end
    FlushCurrentZone(now)
    EnsureKnownZones()
    if AC.state.knownZones and zone ~= "" and zone ~= "未知区域" and not AC.state.knownZones[zone] then
        AC.state.knownZones[zone] = true
        if AC.ShowCompanionPill and AC.state.session and (now - (AC.state.session.loginAt or now)) > 10 then
            AC.ShowCompanionPill("Interface\\Icons\\INV_Misc_Map_01", "探索新足迹：首次踏足 " .. zone)
        end
    end
    AC.state.currentZone = {
        mapId = mapID,
        zone = zone,
        subzone = subzone,
        level = level,
        enteredAt = now,
        activeSeconds = 0,
    }
    if AC.RefreshHUD then AC.RefreshHUD() end
end

local function TrackPartyCompanions(dt)
    if not IsInGroup or not IsInGroup() then
        return
    end
    local count = GetNumGroupMembers and GetNumGroupMembers() or 0
    if count <= 1 then
        return
    end
    local prefix = IsInRaid() and "raid" or "party"
    local maxIdx = IsInRaid() and count or (count - 1)
    local now = AC.Now()
    for i = 1, maxIdx do
        local unit = prefix .. i
        if UnitExists(unit) and not UnitIsUnit(unit, "player") then
            local name, realm = UnitName(unit)
            if AC.IsSafeValue(name) and name and name ~= "" then
                local full = (AC.IsSafeValue(realm) and realm and realm ~= "") and (name .. "-" .. realm) or name
                local rec = AC.db.partyTime[full]
                if not rec then
                    rec = { seconds = 0, lastSeen = now, className = "" }
                    AC.db.partyTime[full] = rec
                end
                rec.seconds = rec.seconds + dt
                rec.lastSeen = now
                local cls = UnitClass(unit)
                if AC.IsSafeValue(cls) and cls then
                    rec.className = cls
                end
            end
        end
    end
end

local function StartHeartbeat()
    local interval = (AzerothChronicleDB and AzerothChronicleDB.settings
        and AzerothChronicleDB.settings.trackZoneIntervalSec) or 15
    AC.state.lastHeartBeat = AC.Now()

    C_Timer.NewTicker(interval, function()
        if not AC.db or not AC.state.session then
            return
        end
        local now = AC.Now()
        local dt = math.max(0, math.min(now - AC.state.lastHeartBeat, interval * 3))
        AC.state.lastHeartBeat = now

        SwitchZoneIfNeeded(now)

        if AC.IsPlayerAFK() then
            AC.state.session.afkSeconds = AC.state.session.afkSeconds + dt
        else
            AC.state.session.activeSeconds = AC.state.session.activeSeconds + dt
            if AC.state.currentZone then
                AC.state.currentZone.activeSeconds = AC.state.currentZone.activeSeconds + dt
                local zName = AC.state.currentZone.zone
                AC.db.summary.levelZoneSeconds[zName] = (AC.db.summary.levelZoneSeconds[zName] or 0) + dt
            end
            AC.db.summary.levelPlayedSec = (AC.db.summary.levelPlayedSec or 0) + dt
            AC.db.summary.totalPlayedSec = (AC.db.summary.totalPlayedSec or 0) + dt
            TrackPartyCompanions(dt)
        end

        if AC.RefreshUI and AC.uiFrame and AC.uiFrame:IsShown() then
            AC.RefreshUI()
        end
        if AC.RefreshHUD then
            AC.RefreshHUD()
        end
    end)
end

-- ============================================================================
-- 4. Gold Categorization State Machine
-- ============================================================================

local function SetMoneyContext(ctx)
    AC.state.moneyContext = ctx
end

local function RecordMoneyChange()
    if not AC.db then
        return
    end
    local current = GetMoney() or 0
    local delta = current - AC.state.lastMoney
    AC.state.lastMoney = current
    AC.db.summary.lastMoney = current

    if delta == 0 then
        return
    end

    AC.state.sessionGoldDelta = AC.state.sessionGoldDelta + delta
    if AC.state.session then
        AC.state.session.copperDelta = (AC.state.session.copperDelta or 0) + delta
    end

    local category = AC.state.moneyContext or "other"
    if category == "vendor" and delta < 0 and type(GetRepairAllCost) == "function" then
        local ok, repairCost = pcall(GetRepairAllCost)
        if ok and AC.IsSafeValue(repairCost) and repairCost == 0 then
            category = "repair"
        end
    end

    local mapID, zone = AC.GetPlayerMapInfo()
    table.insert(AC.db.goldLedger, {
        id = AC.NextEventId(),
        level = UnitLevel("player") or 1,
        mapId = mapID,
        zone = zone,
        recordedAt = AC.Now(),
        deltaCopper = delta,
        balanceCopper = current,
        category = category,
    })
end

-- ============================================================================
-- 5. Combat Kill & Death Attribution (Forever 1.60.x Secret-Value Safe)
-- ============================================================================

local function RecordMobKill(npcId, npcName, rank)
    if not AC.db or not npcName or npcName == "" then
        return
    end
    local level = UnitLevel("player") or 1
    local mapID = select(1, AC.GetPlayerMapInfo())
    local dKey = AC.DateKey()
    local key = table.concat({
        dKey,
        tostring(level),
        tostring(mapID),
        tostring(npcId or 0),
        npcName,
        rank or "normal",
    }, "|")

    AC.db.combatStats[key] = (AC.db.combatStats[key] or 0) + 1
    AC.db.summary.totalKills = (AC.db.summary.totalKills or 0) + 1
    AC.state.sessionKills = AC.state.sessionKills + 1
    AC.state.lastTriggerSource = { kind = "kill", label = "击杀 " .. npcName }

    -- Nemesis revenge companion pill!
    if HasBeenKilledBy(npcName) and not AC.state.avengedInSession[npcName] then
        AC.state.avengedInSession[npcName] = true
        if AC.ShowCompanionPill then
            AC.ShowCompanionPill("Interface\\Icons\\INV_Sword_04", "宿敌复仇！成功反杀 " .. npcName)
        end
    end

    if AC.RefreshHUD then
        AC.RefreshHUD()
    end
end

local function PushRecentDamage(sourceName, spellName, amount)
    table.insert(AC.state.recentDamage, {
        ts = AC.Now(),
        source = sourceName or "未知来源",
        spell = spellName or "普通攻击",
        amount = amount or 0,
    })
    if #AC.state.recentDamage > 5 then
        table.remove(AC.state.recentDamage, 1)
    end
end

-- Track current target metadata as a Secret-Value-proof fallback for kills & deaths
AC.RegisterEvent("PLAYER_TARGET_CHANGED", function()
    if not UnitExists("target") then
        return
    end
    local name = UnitName("target")
    if AC.IsSafeValue(name) and type(name) == "string" and name ~= "" then
        AC.state.lastTargetName = name
        local cls = UnitClassification and UnitClassification("target") or "normal"
        AC.state.lastTargetRank = AC.IsSafeValue(cls) and cls or "normal"
        AC.state.lastTargetNpcId = AC.ParseNpcIDFromGUID(UnitGUID("target"))
    end
end)

-- Source A: CLEU (Works outdoors / non-restricted contexts; fully guarded against 12.x/1.60 Secret Values)
AC.RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED", function()
    if not CombatLogGetCurrentEventInfo then
        return
    end
    local _, subEvent, _, _, sourceName, _, _, destGUID, destName, _, _, arg12, arg13, _, arg15 =
        CombatLogGetCurrentEventInfo()

    if not AC.IsSafeValue(subEvent) then
        return
    end

    if subEvent == "PARTY_KILL" then
        if AC.IsSafeValue(destName) and type(destName) == "string" then
            local npcId = AC.ParseNpcIDFromGUID(destGUID)
            local rank = (npcId > 0 and npcId == AC.state.lastTargetNpcId) and AC.state.lastTargetRank or "normal"
            RecordMobKill(npcId, destName, rank)
        end
    elseif subEvent == "SWING_DAMAGE" or subEvent == "SPELL_DAMAGE" or subEvent == "RANGE_DAMAGE"
        or subEvent == "SPELL_PERIODIC_DAMAGE" then
        local playerGUID = UnitGUID("player")
        if AC.IsSafeValue(destGUID) and AC.IsSafeValue(playerGUID) and destGUID == playerGUID then
            local src = AC.SafeString(sourceName, AC.state.lastTargetName or "未知敌人")
            local spell = (subEvent == "SWING_DAMAGE") and "近战攻击" or AC.SafeString(arg13, "技能伤害")
            local amt = (subEvent == "SWING_DAMAGE") and AC.SafeNumber(arg12, 0) or AC.SafeNumber(arg15, 0)
            PushRecentDamage(src, spell, amt)
        end
    end
end)

-- Source B: XP Gain chat fallback (100% immune to CLEU/Secret Value restrictions while leveling!)
AC.RegisterEvent("CHAT_MSG_COMBAT_XP_GAIN", function(msg)
    if not AC.IsSafeValue(msg) or type(msg) ~= "string" then
        return
    end
    local mobName = nil
    for _, pat in ipairs(XP_GAIN_PATTERNS) do
        mobName = msg:match(pat)
        if mobName and mobName ~= "" then
            break
        end
    end
    if mobName and mobName ~= "" then
        if AC.state.lastTriggerSource and AC.state.lastTriggerSource.label == ("击杀 " .. mobName) then
            return
        end
        local npcId = (mobName == AC.state.lastTargetName) and AC.state.lastTargetNpcId or 0
        local rank = (mobName == AC.state.lastTargetName) and AC.state.lastTargetRank or "normal"
        RecordMobKill(npcId, mobName, rank)
    end
end)

-- Boss kill tracking (native encounter event, unrestricted in 12.x/1.60)
AC.RegisterEvent("ENCOUNTER_END", function(encounterID, encounterName, difficultyID, groupSize, success)
    if AC.IsSafeValue(success) and success == 1 then
        local name = AC.SafeString(encounterName, "首领 #" .. tostring(encounterID))
        RecordMobKill(AC.SafeNumber(encounterID, 0), name, "boss")
        AC.AddMilestone("boss_kill", "击败首领：" .. name, {
            encounterId = AC.SafeNumber(encounterID, 0),
            groupSize = AC.SafeNumber(groupSize, 1),
        }, true)
    end
end)

-- Death attribution
AC.RegisterEvent("PLAYER_DEAD", function()
    if not AC.db then
        return
    end
    local mapID, zone, subzone = AC.GetPlayerMapInfo()
    local now = AC.Now()
    local killer = AC.state.lastTargetName or "环境 / 未知敌人"
    local spell = "致命一击"
    local dmg = 0

    local lastHit = AC.state.recentDamage[#AC.state.recentDamage]
    if lastHit and (now - lastHit.ts) <= 10 then
        killer = lastHit.source
        spell = lastHit.spell
        dmg = lastHit.amount
    end

    table.insert(AC.db.deathRecords, {
        id = AC.NextEventId(),
        level = UnitLevel("player") or 1,
        mapId = mapID,
        zone = zone,
        subzone = subzone,
        diedAt = now,
        killerName = killer,
        killingSpell = spell,
        damageAmount = dmg,
    })
    AC.db.summary.totalDeaths = (AC.db.summary.totalDeaths or 0) + 1
    AC.state.sessionDeaths = AC.state.sessionDeaths + 1
    AC.state.recentDamage = {}
end)

-- ============================================================================
-- 6. Quest, Level-Up & Core Lifecycle Handlers
-- ============================================================================

AC.RegisterEvent("PLAYER_LOGIN", function()
    AC.InitDB()
    local now = AC.Now()
    local sid = tostring(now) .. "-" .. tostring(math.random(1000, 9999))
    AC.state.session = {
        sessionId = sid,
        loginAt = now,
        logoutAt = now,
        activeSeconds = 0,
        afkSeconds = 0,
        xpGained = 0,
        copperDelta = 0,
        startLevel = UnitLevel("player") or 1,
        endLevel = UnitLevel("player") or 1,
    }
    table.insert(AC.db.sessions, AC.state.session)

    AC.state.lastMoney = GetMoney() or 0
    AC.db.summary.lastMoney = AC.state.lastMoney
    AC.state.lastXp = UnitXP("player") or 0
    AC.state.lastXpMax = UnitXPMax("player") or 1

    SwitchZoneIfNeeded(now)
    StartHeartbeat()
    AC.RequestSilentTimePlayed()

    AC.Print("已就绪（无限服 1.60 适配版）。输入 |cFFFFD100/ac|r 打开成长面板，|cFFFFD100/ac note <内容>|r 记录冒险随笔。")
end)

AC.RegisterEvent("PLAYER_ENTERING_WORLD", function()
    if AC.db and AC.db.meta then
        local r = AC.SafeString(GetRealmName and GetRealmName() or "", "")
        if r == "" and GetNormalizedRealmName then
            r = AC.SafeString(GetNormalizedRealmName(), "")
        end
        if r ~= "" then
            AC.db.meta.realm = r
        end
    end
end)

AC.RegisterEvent("PLAYER_LOGOUT", function()
    if not AC.db then
        return
    end
    local now = AC.Now()
    FlushCurrentZone(now)
    if AC.state.session then
        AC.state.session.logoutAt = now
        AC.state.session.endLevel = UnitLevel("player") or AC.state.session.endLevel
    end
end)

AC.RegisterEvent("TIME_PLAYED_MSG", function(totalTime, levelTime)
    if not AC.db then
        return
    end
    local total = AC.SafeNumber(totalTime, AC.db.summary.totalPlayedSec)
    local lvl = AC.SafeNumber(levelTime, AC.db.summary.levelPlayedSec)

    -- If a level-up just occurred, backfill the exact final duration of the previous level
    if AC.state.pendingLevelUp then
        local rec = AC.state.pendingLevelUp
        rec.totalPlayedSec = total
        AC.state.pendingLevelUp = nil
    end

    AC.db.summary.totalPlayedSec = total
    AC.db.summary.levelPlayedSec = lvl
    if AC.RefreshHUD then AC.RefreshHUD() end
end)

AC.RegisterEvent("PLAYER_XP_UPDATE", function()
    local cur = UnitXP("player") or 0
    local maxXp = math.max(1, UnitXPMax("player") or 1)
    local gain = 0
    if cur >= AC.state.lastXp then
        gain = cur - AC.state.lastXp
    else
        gain = (AC.state.lastXpMax - AC.state.lastXp) + cur
    end
    AC.state.lastXp = cur
    AC.state.lastXpMax = maxXp
    if gain > 0 then
        AC.state.sessionXpGained = AC.state.sessionXpGained + gain
        table.insert(AC.state.xpSamples, { ts = AC.Now(), gain = gain })
        if AC.state.session then
            AC.state.session.xpGained = (AC.state.session.xpGained or 0) + gain
        end
    end

    -- 90% sprint companion pill (once per level)
    local lv = UnitLevel("player") or 1
    local pct = math.floor((cur / maxXp) * 100)
    if pct >= 90 and AC.state.sprintNotifiedLevel ~= lv then
        AC.state.sprintNotifiedLevel = lv
        if AC.ShowCompanionPill then
            AC.ShowCompanionPill(
                "Interface\\Icons\\Spell_Holy_BlessedRecovery",
                string.format("冲刺时刻！距离 Lv.%d 仅剩 %d%%", lv + 1, 100 - pct)
            )
        end
    end
end)

AC.RegisterEvent("PLAYER_LEVEL_UP", function(newLevel)
    if not AC.db then
        return
    end
    newLevel = AC.SafeNumber(newLevel, (UnitLevel("player") or 1))
    local now = AC.Now()
    local prevLevelDuration = AC.db.summary.levelPlayedSec or 0
    local totalPlayed = AC.db.summary.totalPlayedSec or 0
    local mapID, zone, subzone = AC.GetPlayerMapInfo()

    local trigger = (AC.state.lastTriggerSource and AC.state.lastTriggerSource.label) or "冒险探索"

    local levelEntry = {
        id = AC.NextEventId(),
        level = newLevel,
        reachedAt = now,
        levelPlayedSec = prevLevelDuration,
        totalPlayedSec = totalPlayed,
        mapId = mapID,
        zone = zone,
        subzone = subzone,
        triggerSource = trigger,
    }
    table.insert(AC.db.levelHistory, levelEntry)
    AC.state.pendingLevelUp = levelEntry

    AC.db.summary.currentLevel = newLevel
    AC.db.summary.levelPlayedSec = 0
    AC.db.summary.levelZoneSeconds = {}

    AC.AddMilestone("level_up", string.format("晋升至 Lv.%d（%s）", newLevel, zone), {
        level = newLevel,
        prevLevelSec = prevLevelDuration,
        trigger = trigger,
    }, true)

    -- Refresh authoritative /played after level up
    C_Timer.After(1.0, function()
        AC.RequestSilentTimePlayed()
    end)

    if AC.ShowLevelUpToast and AzerothChronicleDB.settings.showLevelUpToast then
        AC.ShowLevelUpToast(newLevel, prevLevelDuration, zone, trigger)
    end
end)

AC.RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
    if AC.db then
        SwitchZoneIfNeeded(AC.Now())
    end
end)

AC.RegisterEvent("ZONE_CHANGED", function()
    if AC.db then
        SwitchZoneIfNeeded(AC.Now())
    end
end)

AC.RegisterEvent("QUEST_ACCEPTED", function(arg1, arg2)
    -- Signature differs across WoW versions: (questID) in modern / (questLogIndex, questID) in older
    local questID = AC.SafeNumber(arg2 or arg1, 0)
    if questID > 0 and AC.charDB then
        AC.charDB.activeQuests[questID] = AC.Now()
    end
end)

AC.RegisterEvent("QUEST_TURNED_IN", function(questID, xpReward, moneyReward)
    if not AC.db then
        return
    end
    questID = AC.SafeNumber(questID, 0)
    local title = AC.GetQuestTitleSafe(questID)
    local now = AC.Now()
    local acceptedAt = (AC.charDB and AC.charDB.activeQuests and AC.charDB.activeQuests[questID]) or now
    if AC.charDB and AC.charDB.activeQuests then
        AC.charDB.activeQuests[questID] = nil
    end
    local mapID, zone = AC.GetPlayerMapInfo()

    AC.state.moneyContext = "quest"
    table.insert(AC.db.questEvents, {
        id = AC.NextEventId(),
        questId = questID,
        title = title,
        level = UnitLevel("player") or 1,
        mapId = mapID,
        zone = zone,
        acceptedAt = acceptedAt,
        turnedInAt = now,
        xpReward = AC.SafeNumber(xpReward, 0),
        copperReward = AC.SafeNumber(moneyReward, 0),
    })

    AC.db.summary.totalQuests = (AC.db.summary.totalQuests or 0) + 1
    AC.state.sessionQuests = AC.state.sessionQuests + 1
    AC.state.lastTriggerSource = { kind = "quest", label = "完成任务：" .. title }

    -- Milestone every 50 quests
    if AC.db.summary.totalQuests % 50 == 0 then
        AC.AddMilestone("quest_count", string.format("累计完成 %d 个任务", AC.db.summary.totalQuests), {
            count = AC.db.summary.totalQuests,
        }, false)
    end
end)

-- Money context events
AC.RegisterEvent("PLAYER_MONEY", RecordMoneyChange)
AC.RegisterEvent("MERCHANT_SHOW", function() SetMoneyContext("vendor") end)
AC.RegisterEvent("MERCHANT_CLOSED", function() SetMoneyContext("other") end)
AC.RegisterEvent("MAIL_SHOW", function() SetMoneyContext("mail") end)
AC.RegisterEvent("MAIL_CLOSED", function() SetMoneyContext("other") end)
AC.RegisterEvent("AUCTION_HOUSE_SHOW", function() SetMoneyContext("ah") end)
AC.RegisterEvent("AUCTION_HOUSE_CLOSED", function() SetMoneyContext("other") end)
AC.RegisterEvent("LOOT_OPENED", function() SetMoneyContext("loot") end)
AC.RegisterEvent("LOOT_CLOSED", function() SetMoneyContext("other") end)
AC.RegisterEvent("TAXIMAP_OPENED", function() SetMoneyContext("taxi") end)
AC.RegisterEvent("TAXIMAP_CLOSED", function() SetMoneyContext("other") end)
AC.RegisterEvent("TRAINER_SHOW", function() SetMoneyContext("trainer") end)
AC.RegisterEvent("TRAINER_CLOSED", function() SetMoneyContext("other") end)

-- Achievements (if enabled on flavor)
AC.RegisterEvent("ACHIEVEMENT_EARNED", function(achievementID)
    achievementID = AC.SafeNumber(achievementID, 0)
    if achievementID > 0 and GetAchievementInfo then
        local _, name = GetAchievementInfo(achievementID)
        if AC.IsSafeValue(name) and name then
            AC.AddMilestone("achievement", "达成成就：" .. name, { achievementId = achievementID }, false)
        end
    end
end)
