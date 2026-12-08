-- ForeverTale: High-Performance, Zero-CLEU Gameplay Event Tracker (v1.3.0)
-- Audit-hardened for WoW Forever 1.60.1:
--   * ZERO COMBAT_LOG_EVENT_UNFILTERED (eliminates high-frequency combat CPU & GC overhead)
--   * Authoritative GetTime() played-time projection (no heartbeat drift)
--   * Online-consistent heartbeat (no AFK exclusion; matches /played)
--   * Exact repair-cost, trade, timed quest-reward, and AH-mailbox attribution
--   * Quest title pre-caching on QUEST_ACCEPTED
--   * 5-player non-PvP/non-Arena party companion tracking (zero solo overhead)
--   * Gold ledger 3s coalescing & SavedVariables pruning support (/ft prune)

local _, AC = ...
local L = AC.L

local function GetMono()
    if type(GetTime) == "function" then
        return AC.SafeNumber(AC.SafeCall(GetTime), AC.Now())
    end
    return AC.Now()
end

AC.state = {
    session = nil,
    currentZone = nil,
    lastMoney = 0,
    moneyContext = "other",
    pendingQuestMoney = nil,   -- { amount, untilMono }
    pendingAhMailUntil = 0,
    prevRepairCost = 0,
    playedAnchor = nil,        -- { total, level, atGetTime, charLevel }
    pendingLevelUp = nil,
    lastTriggerSource = nil,   -- { kind = "quest"|"kill", label = "..." }
    lastHostileName = nil,
    lastHostileRank = "normal",
    lastHostileNpcId = 0,
    lastXpKillMono = -99,
    lastHeartBeat = 0,
    sessionKills = 0,
    sessionDeaths = 0,
    sessionQuests = 0,
    sessionGoldDelta = 0,
    sessionXpGained = 0,
    lastXp = 0,
    lastXpMax = 0,
    xpSamples = {},            -- rolling 15-min XP samples for ETA
    sprintNotifiedLevel = 0,
    knownZones = nil,
    activeEncounterStart = nil,
    activeEncounterName = nil,
    activeFlight = nil,        -- { startedAt, level, fromMapId, fromZone, fromSubzone, costCopper }
    pendingTaxiCost = 0,
    pendingTaxiAt = 0,
    sessionFlights = 0,
    hudDirty = false,
}

-- Build localized Lua pattern from Blizzard's COMBATLOG_XPGAIN_FIRSTPERSON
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

-- ============================================================================
-- 1. Throttled HUD Refresh (0.5s dirty coalescer, 0 wasted ticks when hidden)
-- ============================================================================

function AC.ScheduleHUDRefresh()
    if AC.GetSetting("hudMode") == "off" then
        return
    end
    if AC.state.hudDirty then
        return
    end
    AC.state.hudDirty = true
    C_Timer.After(0.5, function()
        AC.state.hudDirty = false
        if AC.RefreshHUD then
            AC.RefreshHUD()
        end
    end)
end

-- ============================================================================
-- 2. Authoritative Played-Time Projection (GetTime() delta, zero drift)
-- ============================================================================

function AC.RequestPlayedTimeSafe()
    if type(RequestTimePlayed) == "function" then
        pcall(RequestTimePlayed)
    end
end

function AC.GetLivePlayedSeconds()
    local a = AC.state.playedAnchor
    local nowGt = AC.SafeNumber(AC.SafeCall(GetTime), 0)
    if a and nowGt >= a.atGetTime then
        local elapsed = math.floor(nowGt - a.atGetTime)
        local curLv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), a.charLevel)
        local lvlSec = (curLv == a.charLevel) and (a.level + elapsed) or (AC.db and AC.db.summary.levelPlayedSec or 0)
        return a.total + elapsed, lvlSec
    end
    if AC.db and AC.db.summary then
        return AC.db.summary.totalPlayedSec or 0, AC.db.summary.levelPlayedSec or 0
    end
    return 0, 0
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
    local xp = AC.SafeNumber(AC.SafeCall(UnitXP, "player"), 0)
    local xpMax = math.max(1, AC.SafeNumber(AC.SafeCall(UnitXPMax, "player"), 1))
    local remaining = math.max(0, xpMax - xp)
    if remaining == 0 then
        return 0, 0
    end

    local now = AC.Now()
    local cutoff = now - 900
    local samples = AC.state.xpSamples
    while #samples > 0 and samples[1].ts < cutoff do
        table.remove(samples, 1)
    end

    local totalGain = 0
    for i = 1, #samples do
        totalGain = totalGain + (samples[i].gain or 0)
    end

    if #samples >= 2 and totalGain > 0 then
        local span = math.max(60, now - samples[1].ts)
        local ratePerSec = totalGain / span
        if ratePerSec > 0 then
            return math.floor(remaining / ratePerSec), ratePerSec * 3600
        end
    end

    local _, lvlSec = AC.GetLivePlayedSeconds()
    if xp > 0 and lvlSec >= 120 then
        local ratePerSec = xp / lvlSec
        if ratePerSec > 0 then
            return math.floor(remaining / ratePerSec), ratePerSec * 3600
        end
    end
    return nil, 0
end

-- ============================================================================
-- 3. Milestone Helper + O(1) Index Initialization
-- ============================================================================

function AC.AddMilestone(milestoneType, title, detail, takeScreenshot, explicitLevel)
    if not AC.db then
        return nil
    end
    local mapID, zone, subzone = AC.GetPlayerMapInfo()
    local lv = explicitLevel or AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), AC.db.summary.currentLevel or 1)
    local entry = {
        id = AC.NextEventId(),
        level = lv,
        occurredAt = AC.Now(),
        type = milestoneType,
        title = title,
        mapId = mapID,
        zone = zone,
        subzone = subzone,
        detail = detail or {},
    }
    table.insert(AC.db.milestones, entry)
    if AC.MarkDirty then AC.MarkDirty("meta", "stamps") end

    if AC.RefreshUI and AC.uiFrame and AC.uiFrame:IsShown() then
        AC.RefreshUI()
    end
    return entry
end

function AC.DeleteCustomNote(noteId, occurredAt, title)
    if not AC.db or not AC.db.milestones then return false end
    local ms = AC.db.milestones
    for i = #ms, 1, -1 do
        local m = ms[i]
        if m.type == "custom_note" then
            if (noteId and m.id == noteId) or (occurredAt and m.occurredAt == occurredAt and m.title == title) then
                table.remove(ms, i)
                if AC.MarkDirty then AC.MarkDirty("meta", "stamps") end
                if AC.RefreshUI then AC.RefreshUI() end
                return true
            end
        end
    end
    return false
end

local function BuildLoginCaches()
    local known = {}
    if AC.db.summary and type(AC.db.summary.zoneTimeTotals) == "table" then
        for _, zt in pairs(AC.db.summary.zoneTimeTotals) do
            local zn = zt and (zt.z or zt.zone)
            if zn and zn ~= "" then
                known[zn] = true
            end
        end
    end
    for _, zs in ipairs(AC.db.zoneSessions or {}) do
        if zs.zone and zs.zone ~= "" then
            known[zs.zone] = true
        end
    end
    AC.state.knownZones = known

    -- Scan currently equipped item quality once as baseline (prevents false "first blue" on existing characters!)
    if AC.db.summary.highestItemQualitySeen == 0 and type(GetInventoryItemQuality) == "function" then
        local bestQ = 0
        for slot = 1, 18 do
            local q = AC.SafeNumber(AC.SafeCall(GetInventoryItemQuality, "player", slot), 0)
            if q > bestQ then
                bestQ = q
            end
        end
        AC.db.summary.highestItemQualitySeen = bestQ
    end
end

-- ============================================================================
-- 4. Zone Footprint & 5-Player Party Companion Tracking (Online-Consistent)
-- ============================================================================

local function FlushCurrentZone(now)
    local cz = AC.state.currentZone
    if not cz or not AC.db then
        return
    end
    -- Record all zones (including capital cities) so tracked time reconciles with /played;
    -- wilderness footprint displays filter capital cities at presentation time.
    if cz.activeSeconds > 0 then
        -- Merge with previous entry if same session, canonical map, and level
        local list = AC.db.zoneSessions
        local last = list[#list]
        local curSid = AC.state.session and AC.state.session.sessionId or ""
        local sameMap = last and (((cz.mapId or 0) > 0 and last.mapId == cz.mapId) or last.zone == cz.zone)
        if last and last.sessionId == curSid and sameMap and last.level == cz.level then
            if rawget(last, "s") ~= nil then
                last.b = now
                last.z = cz.zone
                last.s = (last.s or 0) + cz.activeSeconds
                if cz.subzone ~= "" and cz.subzone ~= cz.zone then
                    last.sz = cz.subzone
                end
            else
                last.leftAt = now
                last.zone = cz.zone
                last.activeSeconds = (last.activeSeconds or 0) + cz.activeSeconds
                if cz.subzone ~= "" then
                    last.subzone = cz.subzone
                end
            end
        elseif AC.MakeZoneRow then
            table.insert(list, AC.MakeZoneRow(
                cz.mapId, cz.zone, cz.subzone, cz.level, cz.activeSeconds, cz.enteredAt, now, curSid, 1
            ))
        else
            table.insert(list, {
                id = AC.NextEventId(),
                sessionId = curSid,
                level = cz.level,
                mapId = cz.mapId,
                zone = cz.zone,
                subzone = cz.subzone,
                enteredAt = cz.enteredAt,
                leftAt = now,
                activeSeconds = cz.activeSeconds,
            })
        end
        if AC.MarkDirty then AC.MarkDirty("zone") end
    end
    AC.state.currentZone = nil
end

local function SwitchZoneIfNeeded(now)
    local mapID, zone, subzone = AC.GetPlayerMapInfo()
    local level = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 1)
    local cz = AC.state.currentZone
    if cz and cz.level == level and ((mapID > 0 and cz.mapId == mapID) or (mapID == 0 and cz.zone == zone)) then
        cz.subzone = subzone
        return
    end
    FlushCurrentZone(now)

    if AC.state.knownZones and zone ~= "" and zone ~= L["未知区域"]
        and not (AC.IsCapitalCity and AC.IsCapitalCity(mapID, zone))
        and not AC.state.knownZones[zone] then
        AC.state.knownZones[zone] = true
        if AC.Alerts and AC.state.session and (now - (AC.state.session.loginAt or now)) > 10 then
            AC.Alerts.NotifyPill("new_zone", "Interface\\Icons\\INV_Misc_Map_01", L["探索新足迹：首次踏足 "] .. zone)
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
    if AC.MarkDirty then AC.MarkDirty("zone") end
    AC.ScheduleHUDRefresh()
end

-- Delegate party & dungeon/raid companion tracking + reunion detection to Companions.lua
local function TrackPartyCompanions(dt)
    if AC.Companions and AC.Companions.Tick then
        AC.Companions.Tick(dt)
    end
end

local function StartHeartbeat()
    local interval = AC.GetSetting("trackZoneIntervalSec") or 15
    AC.state.lastHeartBeat = AC.Now()

    C_Timer.NewTicker(interval, function()
        if not AC.db or not AC.state.session then
            return
        end
        local now = AC.Now()
        local dt = math.max(0, math.min(now - AC.state.lastHeartBeat, interval * 3))
        AC.state.lastHeartBeat = now

        SwitchZoneIfNeeded(now)

        -- Online-consistent accounting (no AFK pause): matches /played seamlessly
        AC.state.session.activeSeconds = AC.state.session.activeSeconds + dt
        if AC.state.currentZone then
            AC.state.currentZone.activeSeconds = AC.state.currentZone.activeSeconds + dt
            local zName = AC.state.currentZone.zone
            AC.db.summary.levelZoneSeconds[zName] = (AC.db.summary.levelZoneSeconds[zName] or 0) + dt
        end
        local totalLive, lvlLive = AC.GetLivePlayedSeconds()
        AC.db.summary.totalPlayedSec = totalLive
        AC.db.summary.levelPlayedSec = lvlLive
        TrackPartyCompanions(dt)
        if AC.Armory and AC.Armory.TickEquipped then
            AC.Armory.TickEquipped(dt)
        end
        if AC.HunterPets and AC.HunterPets.OnZoneTick then
            AC.HunterPets.OnZoneTick(dt)
        end
        if AC.LiveScene and AC.LiveScene.OnHeartbeat then
            AC.LiveScene.OnHeartbeat()
        end

        local inCombat = (type(InCombatLockdown) == "function") and (AC.SafeBool(AC.SafeCall(InCombatLockdown)) == true)
        if not inCombat and AC.RefreshUI and AC.uiFrame and AC.uiFrame:IsShown() then
            AC.RefreshUI(true)
        end
        AC.ScheduleHUDRefresh()
    end)
end

-- ============================================================================
-- 5. Gold Ledger (Exact Repair Attribution + 3s Coalescing + Wealth Milestones)
-- ============================================================================

local WEALTH_THRESHOLDS = {
    { copper = 100000,   label = "10g",   title = L["财富里程碑：身家突破 10 金！"] },
    { copper = 1000000,  label = "100g",  title = L["财富里程碑：随身金币突破 100 金！"] },
    { copper = 10000000, label = "1000g", title = L["财富里程碑：艾泽拉斯大富豪，突破 1,000 金！"] },
}

local function SetMoneyContext(ctx)
    AC.state.moneyContext = ctx
end

local function CheckWealthMilestones(prevHighest, current)
    if current <= prevHighest then
        return
    end
    for _, th in ipairs(WEALTH_THRESHOLDS) do
        if prevHighest < th.copper and current >= th.copper then
            AC.AddMilestone("wealth", th.title, { gold = th.label }, false)
            if AC.Alerts then
                AC.Alerts.NotifyBanner({
                    icon = "Interface\\Icons\\INV_Misc_Coin_02",
                    title = th.title,
                    subtitle = L["当前随身资产 "] .. AC.FormatMoney(current) .. L[" · 已记入财富编年史"],
                    accent = "teal",
                })
            end
        end
    end
end

local function RecordMoneyChange()
    if not AC.db then
        return
    end
    local current = AC.SafeNumber(AC.SafeCall(GetMoney), 0)
    local delta = current - AC.state.lastMoney
    AC.state.lastMoney = current
    AC.db.summary.lastMoney = current

    if delta == 0 then
        return
    end

    AC.state.sessionGoldDelta = AC.state.sessionGoldDelta + delta
    AC.db.summary.levelGoldDelta = (AC.db.summary.levelGoldDelta or 0) + delta
    if AC.state.session then
        AC.state.session.copperDelta = (AC.state.session.copperDelta or 0) + delta
    end

    local prevHigh = AC.db.summary.highestGoldSeen or 0
    if current > prevHigh then
        CheckWealthMilestones(prevHigh, current)
        AC.db.summary.highestGoldSeen = current
    end
    if AC.Goals and AC.Goals.CheckCompletion then
        AC.Goals.CheckCompletion()
    end

    -- Exact category attribution:
    --   1) Timed quest-reward window (2s) prevents permanent "quest" bleed onto later trades/loots
    --   2) AH mailbox payout detection via zero-taint TakeInboxMoney / AutoLootMailItem hook
    --   3) Exact repair detection when merchant deduction matches GetRepairAllCost()
    local mono = GetMono()
    local category = AC.state.moneyContext or "other"
    local matchedQuest = nil
    local pq = AC.state.pendingQuestMoney
    if pq then
        if mono <= (pq.untilMono or 0) then
            if delta > 0 and ((pq.amount or 0) <= 0 or delta == pq.amount) then
                category = "quest"
                matchedQuest = pq
                AC.state.pendingQuestMoney = nil
            end
        else
            AC.state.pendingQuestMoney = nil
        end
    end
    if category == "mail" and mono <= (AC.state.pendingAhMailUntil or 0) then
        category = "ah"
    end
    if category == "taxi" and delta < 0 then
        AC.state.pendingTaxiCost = math.abs(delta)
        AC.state.pendingTaxiAt = AC.Now()
    end
    if category == "vendor" and delta < 0 and (AC.state.prevRepairCost or 0) > 0 then
        local newRepair = AC.SafeNumber(AC.SafeCall(GetRepairAllCost), 0)
        if newRepair == 0 and math.abs(delta) == AC.state.prevRepairCost then
            category = "repair"
            AC.state.prevRepairCost = 0
        else
            AC.state.prevRepairCost = newRepair
        end
    end

    local now = AC.Now()
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 1)
    local list = AC.db.goldLedger
    local last = list[#list]
    -- Coalesce rapid identical-category non-quest transactions within 3 seconds (e.g. selling 20 grey items).
    -- Never coalesce distinct quest rewards so each quest keeps its exact questId & title!
    if category ~= "quest" and last and last.category == category and last.level == lv and (now - (last.recordedAt or 0)) <= 3 then
        if rawget(last, "t") ~= nil then
            last.d = (last.d or 0) + delta
            last.b = current
            last.t = now
        else
            last.deltaCopper = (last.deltaCopper or 0) + delta
            last.balanceCopper = current
            last.recordedAt = now
        end
    else
        local mapID, zone = AC.GetPlayerMapInfo()
        if AC.MakeGoldRow then
            table.insert(list, AC.MakeGoldRow(now, delta, current, category, lv, zone, mapID, matchedQuest))
        else
            local entry = {
                id = AC.NextEventId(),
                level = lv,
                mapId = mapID,
                zone = zone,
                recordedAt = now,
                deltaCopper = delta,
                balanceCopper = current,
                category = category,
            }
            if matchedQuest then
                if (matchedQuest.questId or 0) > 0 then entry.questId = matchedQuest.questId end
                if type(matchedQuest.questTitle) == "string" and matchedQuest.questTitle ~= "" then entry.questTitle = matchedQuest.questTitle end
                if (matchedQuest.xpReward or 0) > 0 then entry.xpReward = matchedQuest.xpReward end
                if (matchedQuest.acceptedAt or 0) > 0 then entry.acceptedAt = matchedQuest.acceptedAt end
            end
            table.insert(list, entry)
        end
    end

    if AC.MarkDirty then AC.MarkDirty("gold", "stamps") end
    if AC.LiveScene and AC.LiveScene.OnMoneyDelta then
        AC.LiveScene.OnMoneyDelta(delta, category)
    end
    AC.ScheduleHUDRefresh()
end

-- ============================================================================
-- 6. Zero-CLEU Leveling Kills, Boss First Kills & Hostile-Only Death Tracking
-- ============================================================================

local function RecordMobKill(npcId, npcName, rank)
    if not AC.db or not npcName or npcName == "" then
        return
    end
    local level = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 1)
    local mapID = select(1, AC.GetPlayerMapInfo())
    local key = table.concat({
        AC.DateKey(),
        tostring(level),
        tostring(mapID),
        tostring(npcId or 0),
        npcName,
        rank or "normal",
    }, "|")

    AC.db.combatStats[key] = (AC.db.combatStats[key] or 0) + 1
    AC.db.summary.totalKills = (AC.db.summary.totalKills or 0) + 1
    AC.db.summary.levelKills = (AC.db.summary.levelKills or 0) + 1
    AC.state.sessionKills = AC.state.sessionKills + 1
    AC.state.lastTriggerSource = { kind = "kill", label = L["击杀 "] .. npcName }

    if AC.Armory and AC.Armory.OnKill then
        AC.Armory.OnKill()
    end
    if AC.HunterPets and AC.HunterPets.OnKillCredit then
        AC.HunterPets.OnKillCredit(false)
    end
    if AC.MarkDirty then AC.MarkDirty("profile", "stamps") end
    if AC.LiveScene and AC.LiveScene.OnMobKill then
        AC.LiveScene.OnMobKill()
    end

    AC.ScheduleHUDRefresh()
end

-- Track ONLY hostile targets so party/friendly targets are NEVER blamed on death!
AC.RegisterEvent("PLAYER_TARGET_CHANGED", function()
    if AC.SafeBool(AC.SafeCall(UnitExists, "target")) ~= true then
        return
    end
    if AC.SafeBool(AC.SafeCall(UnitCanAttack, "player", "target")) ~= true then
        return
    end
    local name = AC.SafeString(AC.SafeCall(UnitName, "target"), "")
    if name ~= "" then
        AC.state.lastHostileName = name
        AC.state.lastHostileRank = AC.SafeString(AC.SafeCall(UnitClassification, "target"), "normal")
        AC.state.lastHostileNpcId = AC.ParseNpcIDFromGUID(AC.SafeCall(UnitGUID, "target"))
    end
end)

-- Zero-CLEU leveling kill capture (fires once per XP-granting kill!)
AC.RegisterEvent("CHAT_MSG_COMBAT_XP_GAIN", function(msg)
    if not AC.IsSafeValue(msg) or type(msg) ~= "string" then
        return
    end
    local mobName = nil
    for i = 1, #XP_GAIN_PATTERNS do
        mobName = msg:match(XP_GAIN_PATTERNS[i])
        if mobName and mobName ~= "" then
            break
        end
    end
    if mobName and mobName ~= "" then
        local npcId = (mobName == AC.state.lastHostileName) and AC.state.lastHostileNpcId or 0
        local rank = (mobName == AC.state.lastHostileName) and AC.state.lastHostileRank or "normal"
        AC.state.lastXpKillMono = GetMono()
        RecordMobKill(npcId, mobName, rank)
    end
end)

-- Native Boss Encounter tracking (fires once at start/end of official encounters)
AC.RegisterEvent("ENCOUNTER_START", function(_, encounterName)
    AC.state.activeEncounterStart = AC.Now()
    AC.state.activeEncounterName = AC.SafeString(encounterName, "")
    if AC.LiveScene and AC.LiveScene.OnEncounterStart then
        AC.LiveScene.OnEncounterStart(AC.state.activeEncounterName)
    end
end)

AC.RegisterEvent("ENCOUNTER_END", function(encounterID, encounterName, _, groupSize, success)
    local duration = AC.state.activeEncounterStart and math.max(1, AC.Now() - AC.state.activeEncounterStart) or 0
    AC.state.activeEncounterStart = nil
    AC.state.activeEncounterName = nil
    if AC.LiveScene and AC.LiveScene.OnEncounterEnd then
        AC.LiveScene.OnEncounterEnd(encounterName, success)
    end

    if AC.IsSafeValue(success) and success == 1 then
        local eid = AC.SafeNumber(encounterID, 0)
        local name = AC.SafeString(encounterName, L["首领 #"] .. tostring(eid))
        local gSize = AC.SafeNumber(groupSize, 1)
        local _, zone = AC.GetPlayerMapInfo()
        -- Avoid double-counting dungeon bosses that just fired CHAT_MSG_COMBAT_XP_GAIN
        if (GetMono() - (AC.state.lastXpKillMono or -99)) > 2.0 then
            RecordMobKill(eid, name, "boss")
        end

        local firstKills = AC.db.summary.bossFirstKills
        local officialBefore = (AC.Profile and AC.Profile.GetOfficialBossKills)
            and AC.Profile.GetOfficialBossKills(name) or nil
        local isFirst = (not firstKills[name]) and (officialBefore == nil or officialBefore == 0)
        firstKills[name] = (firstKills[name] or 0) + 1
        if AC.MarkDirty then AC.MarkDirty("profile", "stamps", "meta") end
        local isFinalBoss = (AC.Profile and AC.Profile.IsFinalBoss and AC.Profile.IsFinalBoss(name)) == true
        if AC.Companions and AC.Companions.OnBossKill then
            AC.Companions.OnBossKill(name)
        end
        if AC.HunterPets and AC.HunterPets.OnKillCredit then
            AC.HunterPets.OnKillCredit(true)
        end

        local ms = AC.AddMilestone("boss_kill", (isFirst and L["首领首杀："] or L["击败首领："]) .. name, {
            encounterId = eid,
            groupSize = gSize,
            durationSec = duration,
            firstKill = isFirst,
            finalBoss = isFinalBoss,
        }, false)

        if AC.TryAutoScreenshot then
            local shot = false
            if isFirst and isFinalBoss then
                shot = AC.TryAutoScreenshot("boss_first", {
                    label = L["尾王首杀："] .. name,
                    milestone = ms,
                })
            end
            if not shot then
                AC.TryAutoScreenshot("boss_all", {
                    label = L["副本首领："] .. name,
                    milestone = ms,
                })
            end
        end

        -- Only trigger celebration ceremony modal & guild broadcast on Dungeon/Raid Final Boss (尾王)!
        if isFirst and isFinalBoss and AC.Alerts then
            AC.Alerts.NotifyCeremony({
                kind = "boss",
                title = L["尾王首杀纪念："] .. name .. "！",
                subtitle = string.format(L["%s · %d 人小队%s"], zone, gSize,
                    duration > 0 and (L["历时 "] .. AC.FormatDuration(duration) .. L[" 击败"]) or L["成功击败"]),
                badgeText = "BOSS",
                milestone = ms,
            })
            if AC.Alerts.BroadcastToGuild then
                local durPart = duration > 0 and (L["历时 "] .. AC.FormatDuration(duration)) or L["成功击败"]
                AC.Alerts.BroadcastToGuild(string.format(
                    L["[ForeverTale] 通关首杀尾王「%s」（%s · %d人小队%s）！"],
                    name, zone, gSize, durPart
                ), false)
            end
        end
    end
end)

-- Death location, exact outdoor (x, y) coordinates & level logging (honest empty killerName; PvP kills are tracked strictly in Profile.Rivals)
AC.RegisterEvent("PLAYER_DEAD", function()
    if not AC.db then
        return
    end
    local mapID, zone, subzone = AC.GetPlayerMapInfo()
    local isInst = false
    if type(IsInInstance) == "function" then
        local okI, inInst = pcall(IsInInstance)
        if okI and inInst then isInst = true end
    end
    local px, py = nil, nil
    if not isInst and AC.GetPlayerMapPositionSafe then
        px, py = AC.GetPlayerMapPositionSafe(mapID)
    end

    local lvNow = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 1)
    if AC.MakeDeathRow then
        table.insert(AC.db.deathRecords, AC.MakeDeathRow(lvNow, mapID, zone, subzone, px, py, isInst, AC.Now(), "", "", 0))
    else
        table.insert(AC.db.deathRecords, {
            id = AC.NextEventId(),
            level = lvNow,
            mapId = mapID,
            zone = zone,
            subzone = subzone,
            x = px,
            y = py,
            inInstance = isInst,
            diedAt = AC.Now(),
            killerName = "",
            killingSpell = "",
            damageAmount = 0,
        })
    end
    AC.db.summary.totalDeaths = (AC.db.summary.totalDeaths or 0) + 1
    AC.db.summary.levelDeaths = (AC.db.summary.levelDeaths or 0) + 1
    AC.state.sessionDeaths = AC.state.sessionDeaths + 1
    if AC.MarkDirty then AC.MarkDirty("zone", "profile", "stamps") end
    if AC.LiveScene and AC.LiveScene.OnDeath then
        AC.LiveScene.OnDeath()
    end
    AC.ScheduleHUDRefresh()
end)

-- Equipment quality breakthrough (only triggers when genuinely exceeding baseline!)
AC.RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function(slot)
    if not AC.db or not AC.state.session then
        return
    end
    -- Ignore initial login bursts within first 8 seconds
    if (AC.Now() - (AC.state.session.loginAt or 0)) < 8 then
        return
    end
    slot = AC.SafeNumber(slot, 0)
    if slot < 1 or slot > 18 or type(GetInventoryItemQuality) ~= "function" then
        return
    end
    local q = AC.SafeNumber(AC.SafeCall(GetInventoryItemQuality, "player", slot), 0)
    local prev = AC.db.summary.highestItemQualitySeen or 0
    if q > prev and (q == 3 or q == 4) then
        AC.db.summary.highestItemQualitySeen = q
        if AC.MarkDirty then AC.MarkDirty("gear", "stamps") end
        local link = AC.SafeString(AC.SafeCall(GetInventoryItemLink, "player", slot), "")
        local qLabel = (q == 4) and L["史诗紫装"] or L["精良蓝装"]
        AC.AddMilestone("gear_breakthrough", L["装备跃迁：首次穿戴"] .. qLabel, {
            quality = q,
            itemLink = link,
        }, false)
        if AC.Alerts then
            AC.Alerts.NotifyBanner({
                icon = "Interface\\Icons\\INV_Chest_Plate06",
                title = L["装备跃迁：首次穿戴"] .. qLabel .. "！",
                subtitle = (link ~= "" and (L["新装备："] .. link) or L["角色战力迈入全新阶段"]),
                accent = "gold",
            })
        end
    end
end)

-- ============================================================================
-- 6B. Flight Path / Taxi Tracking + Live Countdown (Zero OnUpdate, 1s Flight-Only Ticker)
-- ============================================================================

local flightTicker = nil
local currentTaxiOrigin = nil

-- Common Classic Era / WoW Forever route baseline durations (seconds); auto-calibrated by real flights!
local SEED_FLIGHT_DURATIONS = {
    -- Alliance Eastern Kingdoms (zhCN)
    ["夜色镇|暴风城"] = 88,   ["暴风城|夜色镇"] = 86,
    ["哨兵岭|暴风城"] = 78,   ["暴风城|哨兵岭"] = 78,
    ["湖畔镇|暴风城"] = 113,  ["暴风城|湖畔镇"] = 113,
    ["藏宝海湾|暴风城"] = 244, ["暴风城|藏宝海湾"] = 244,
    ["铁炉堡|暴风城"] = 210,  ["暴风城|铁炉堡"] = 210,
    ["夜色镇|哨兵岭"] = 62,   ["哨兵岭|夜色镇"] = 62,
    ["夜色镇|湖畔镇"] = 60,   ["湖畔镇|夜色镇"] = 60,
    ["夜色镇|藏宝海湾"] = 175, ["藏宝海湾|夜色镇"] = 175,
    ["哨兵岭|湖畔镇"] = 128,  ["湖畔镇|哨兵岭"] = 128,
    ["哨兵岭|藏宝海湾"] = 180, ["藏宝海湾|哨兵岭"] = 180,
    ["铁炉堡|米奈希尔港"] = 114, ["米奈希尔港|铁炉堡"] = 114,
    ["铁炉堡|塞尔萨玛"] = 110, ["塞尔萨玛|铁炉堡"] = 110,
    ["铁炉堡|南海镇"] = 216,  ["南海镇|铁炉堡"] = 216,
    ["铁炉堡|避难谷地"] = 235, ["避难谷地|铁炉堡"] = 235,
    ["铁炉堡|鹰巢山"] = 250,  ["鹰巢山|铁炉堡"] = 250,
    ["铁炉堡|寒风营地"] = 290, ["寒风营地|铁炉堡"] = 290,
    ["米奈希尔港|南海镇"] = 118, ["南海镇|米奈希尔港"] = 118,
    ["暴风城|守望堡"] = 178,  ["守望堡|暴风城"] = 178,
    -- Horde Kalimdor & EK (zhCN)
    ["奥格瑞玛|十字路口"] = 108, ["十字路口|奥格瑞玛"] = 108,
    ["十字路口|棘齿城"] = 52,  ["棘齿城|十字路口"] = 52,
    ["十字路口|雷霆崖"] = 158, ["雷霆崖|十字路口"] = 158,
    ["奥格瑞玛|雷霆崖"] = 207, ["雷霆崖|奥格瑞玛"] = 207,
    ["十字路口|陶拉祖营地"] = 74, ["陶拉祖营地|十字路口"] = 74,
    ["十字路口|乱风岗"] = 186, ["乱风岗|十字路口"] = 186,
    ["十字路口|加基森"] = 305, ["加基森|十字路口"] = 305,
    ["奥格瑞玛|碎木哨岗"] = 96, ["碎木哨岗|奥格瑞玛"] = 96,
    ["幽暗城|瑟伯切尔"] = 100, ["瑟伯切尔|幽暗城"] = 100,
    ["幽暗城|塔伦米尔"] = 140, ["塔伦米尔|幽暗城"] = 140,
    ["幽暗城|落锤镇"] = 240,  ["落锤镇|幽暗城"] = 240,
    ["格罗姆高营地|藏宝海湾"] = 78, ["藏宝海湾|格罗姆高营地"] = 78,
    -- English common routes (enUS)
    ["Darkshire|Stormwind"] = 88,      ["Stormwind|Darkshire"] = 86,
    ["Sentinel Hill|Stormwind"] = 78,  ["Stormwind|Sentinel Hill"] = 78,
    ["Lakeshire|Stormwind"] = 113,     ["Stormwind|Lakeshire"] = 113,
    ["Booty Bay|Stormwind"] = 244,     ["Stormwind|Booty Bay"] = 244,
    ["Ironforge|Stormwind"] = 210,     ["Stormwind|Ironforge"] = 210,
    ["Darkshire|Sentinel Hill"] = 62,  ["Sentinel Hill|Darkshire"] = 62,
    ["Darkshire|Lakeshire"] = 60,      ["Lakeshire|Darkshire"] = 60,
    ["Darkshire|Booty Bay"] = 175,     ["Booty Bay|Darkshire"] = 175,
    ["Ironforge|Menethil Harbor"] = 114, ["Menethil Harbor|Ironforge"] = 114,
    ["Ironforge|Thelsamar"] = 110,     ["Thelsamar|Ironforge"] = 110,
    ["Orgrimmar|Crossroads"] = 108,    ["Crossroads|Orgrimmar"] = 108,
    ["Crossroads|Ratchet"] = 52,       ["Ratchet|Crossroads"] = 52,
    ["Crossroads|Thunder Bluff"] = 158, ["Thunder Bluff|Crossroads"] = 158,
    ["Orgrimmar|Thunder Bluff"] = 207, ["Thunder Bluff|Orgrimmar"] = 207,
    ["Undercity|Tarren Mill"] = 140,   ["Tarren Mill|Undercity"] = 140,
}

local function ShortTaxiNodeName(raw)
    if type(raw) ~= "string" or raw == "" then return "" end
    -- Strip ", ZoneName" or "，区域名" suffix cleanly
    local s = raw:match("^(.-)，") or raw:match("^(.-),") or raw
    return (s:match("^%s*(.-)%s*$")) or ""
end

local function LookupEstimatedFlightSec(fromNode, toNode)
    if not fromNode or fromNode == "" or not toNode or toNode == "" then
        return 0, "unknown"
    end
    local key = fromNode .. "|" .. toNode
    if ForeverTaleDB and type(ForeverTaleDB.flightDurations) == "table" then
        local learned = tonumber(ForeverTaleDB.flightDurations[key]) or 0
        if learned >= 5 and learned <= 650 then
            return math.floor(learned + 0.5), "learned"
        end
    end
    local seeded = SEED_FLIGHT_DURATIONS[key]
    if seeded and seeded > 0 then
        return seeded, "seed"
    end
    return 0, "unknown"
end

-- Guard against learning corrupted flight times if player disconnected, hearthed, or got summoned mid-flight
local function IsPlausibleLanding(fl, duration, toZone, toSubzone)
    if duration < 5 or duration > 650 then
        return false
    end
    if type(UnitIsDeadOrGhost) == "function" and AC.SafeBool(AC.SafeCall(UnitIsDeadOrGhost, "player")) == true then
        return false
    end
    if type(IsInInstance) == "function" and AC.SafeBool(AC.SafeCall(IsInInstance)) == true then
        return false
    end
    local est = tonumber(fl and fl.estimatedSec) or 0
    if est >= 10 and (duration < est * 0.35 or duration > est * 2.2) then
        return false
    end
    local raw = fl and fl.toNodeRaw or ""
    local dest = fl and fl.toNode or ""
    if raw ~= "" or dest ~= "" then
        local hay = (raw .. " " .. dest):lower()
        local z = (toZone or ""):lower()
        local sz = (toSubzone or ""):lower()
        local matched = (sz ~= "" and hay:find(sz, 1, true) ~= nil)
            or (z ~= "" and hay:find(z, 1, true) ~= nil)
            or (dest ~= "" and ((z ~= "" and z:find(dest:lower(), 1, true) ~= nil) or (sz ~= "" and sz:find(dest:lower(), 1, true) ~= nil)))
        if not matched and z ~= "" and z ~= (AC.L["未知区域"]):lower() then
            -- Allow if we don't know the node-to-zone mapping unless landed back at departure zone
            local fromZ = (fl.fromZone or ""):lower()
            if fromZ ~= "" and z == fromZ and (fl.fromNode or "") ~= dest then
                return false
            end
        end
    end
    return true
end

local function StopFlightTicker()
    if flightTicker and type(flightTicker.Cancel) == "function" then
        pcall(flightTicker.Cancel, flightTicker)
    end
    flightTicker = nil
end

local FinishActiveFlight

local function BeginFlightIfOnTaxi()
    if AC.state.activeFlight or not AC.db then
        return
    end
    if AC.SafeBool(AC.SafeCall(UnitOnTaxi, "player")) ~= true then
        return
    end
    local now = AC.Now()
    local mapID, zone, subzone = AC.GetPlayerMapInfo()
    local pendingRoute = AC.state.pendingTaxiRoute
    local useRoute = pendingRoute and ((now - (pendingRoute.at or 0)) <= 12)
    local fromNode = (useRoute and pendingRoute.fromNode ~= "" and pendingRoute.fromNode)
        or (subzone ~= "" and subzone) or zone
    local toNode = (useRoute and pendingRoute.toNode) or ""
    local cost = (useRoute and (pendingRoute.costCopper or 0) > 0 and pendingRoute.costCopper)
        or (((now - (AC.state.pendingTaxiAt or 0)) <= 8) and (AC.state.pendingTaxiCost or 0) or 0)
    AC.state.pendingTaxiCost = 0
    AC.state.pendingTaxiRoute = nil

    local routeKey = (fromNode ~= "" and toNode ~= "") and (fromNode .. "|" .. toNode) or nil
    local estSec, estSource = LookupEstimatedFlightSec(fromNode, toNode)

    AC.state.activeFlight = {
        startedAt = now,
        level = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 1),
        fromMapId = mapID,
        fromZone = zone,
        fromSubzone = subzone,
        fromNode = fromNode,
        toNode = toNode,
        toNodeRaw = (useRoute and pendingRoute.toNodeRaw) or "",
        routeKey = routeKey,
        estimatedSec = estSec,
        durationSource = estSource,
        costCopper = cost,
    }

    -- Start 1-second flight-only ticker for live countdown + reliable landing detection (cancelled on land!)
    StopFlightTicker()
    if C_Timer and type(C_Timer.NewTicker) == "function" then
        flightTicker = C_Timer.NewTicker(1.0, function()
            local fl = AC.state.activeFlight
            if not fl then
                StopFlightTicker()
                return
            end
            if (AC.Now() - (fl.startedAt or 0)) >= 2 and AC.SafeBool(AC.SafeCall(UnitOnTaxi, "player")) ~= true then
                FinishActiveFlight(false)
                return
            end
            -- Alt-tab rescue chime: 10 seconds before landing on long flights (>= 60s)!
            local est = tonumber(fl.estimatedSec) or 0
            if est >= 60 and not fl.landingChimed then
                local rem = est - (AC.Now() - (fl.startedAt or 0))
                if rem <= 10 and rem > 0 then
                    fl.landingChimed = true
                    if AC.Audio and AC.Audio.Play then
                        AC.Audio.Play("flight_landing")
                    end
                end
            end
            if AC.RefreshHUD then AC.RefreshHUD() end
        end)
    end
    if AC.RefreshHUD then AC.RefreshHUD() else AC.ScheduleHUDRefresh() end
end

FinishActiveFlight = function(forceFlush)
    local fl = AC.state.activeFlight
    if not fl or not AC.db then
        StopFlightTicker()
        return
    end
    if not forceFlush and AC.SafeBool(AC.SafeCall(UnitOnTaxi, "player")) == true then
        return
    end
    StopFlightTicker()
    AC.state.activeFlight = nil
    local now = AC.Now()
    local duration = math.max(1, now - (fl.startedAt or now))
    local toMapID, toZone, toSubzone = fl.fromMapId, fl.fromZone, fl.fromSubzone
    if not forceFlush then
        toMapID, toZone, toSubzone = AC.GetPlayerMapInfo()
    end

    -- Calibrate & persist exact real flight duration ONLY on verified normal landings!
    if not forceFlush and IsPlausibleLanding(fl, duration, toZone, toSubzone) then
        local destNode = (fl.toNode and fl.toNode ~= "") and fl.toNode or (toSubzone ~= "" and toSubzone or toZone)
        local origNode = (fl.fromNode and fl.fromNode ~= "") and fl.fromNode or fl.fromZone
        if origNode and origNode ~= "" and destNode and destNode ~= "" and origNode ~= destNode then
            ForeverTaleDB = ForeverTaleDB or {}
            ForeverTaleDB.flightDurations = ForeverTaleDB.flightDurations or {}
            ForeverTaleDB.flightDurations[origNode .. "|" .. destNode] = duration
        end
    end

    if AC.MakeFlightRow then
        table.insert(AC.db.flightRecords, AC.MakeFlightRow(
            fl.level, fl.startedAt, now, duration,
            fl.fromMapId, fl.fromZone, fl.fromSubzone, fl.fromNode,
            toMapID, toZone, toSubzone, fl.toNode, fl.costCopper or 0
        ))
    else
        table.insert(AC.db.flightRecords, {
            id = AC.NextEventId(),
            level = fl.level,
            startedAt = fl.startedAt,
            landedAt = now,
            durationSec = duration,
            fromMapId = fl.fromMapId,
            fromZone = fl.fromZone,
            fromSubzone = fl.fromSubzone,
            fromNode = fl.fromNode,
            toMapId = toMapID,
            toZone = toZone,
            toSubzone = toSubzone,
            toNode = fl.toNode,
            costCopper = fl.costCopper or 0,
        })
    end

    AC.db.summary.totalFlights = (AC.db.summary.totalFlights or 0) + 1
    AC.db.summary.totalFlightSeconds = (AC.db.summary.totalFlightSeconds or 0) + duration
    AC.state.sessionFlights = (AC.state.sessionFlights or 0) + 1
    if AC.MarkDirty then AC.MarkDirty("zone", "stamps") end
    -- If this was a first-time long flight (>= 60s) with no prior ETA, chime cleanly on landing!
    if not forceFlush and not fl.landingChimed and duration >= 60 and (tonumber(fl.estimatedSec) or 0) == 0 then
        if AC.Audio and AC.Audio.Play then
            AC.Audio.Play("flight_landing")
        end
    end
    if AC.RefreshHUD then AC.RefreshHUD() else AC.ScheduleHUDRefresh() end

    local totalF = AC.db.summary.totalFlights
    if totalF % 25 == 0 then
        AC.AddMilestone("flight_count", string.format(L["航旅里程碑：累计乘坐飞行点 %d 次"], totalF), {
            count = totalF,
            totalFlightSeconds = AC.db.summary.totalFlightSeconds,
        }, false)
        if AC.Alerts then
            AC.Alerts.NotifyBanner({
                icon = "Interface\\Icons\\Ability_Mount_Gryphon_01",
                title = string.format(L["航旅里程碑：累计飞行 %d 次！"], totalF),
                subtitle = string.format(L["已在艾泽拉斯云端累计飞行 %s"], AC.FormatDuration(AC.db.summary.totalFlightSeconds)),
                accent = "teal",
            })
        end
    end
end

-- Taint-free capture of origin & destination taxi node names
local function DetectCurrentTaxiOrigin()
    if type(NumTaxiNodes) ~= "function" or type(TaxiNodeGetType) ~= "function" or type(TaxiNodeName) ~= "function" then
        return nil
    end
    local n = AC.SafeNumber(AC.SafeCall(NumTaxiNodes), 0)
    for i = 1, n do
        if AC.SafeCall(TaxiNodeGetType, i) == "CURRENT" then
            local raw = AC.SafeString(AC.SafeCall(TaxiNodeName, i), "")
            if raw ~= "" then
                return ShortTaxiNodeName(raw)
            end
        end
    end
    return nil
end

AC.RegisterEvent("TAXIMAP_OPENED", function()
    currentTaxiOrigin = DetectCurrentTaxiOrigin()
end)

if type(hooksecurefunc) == "function" and type(TakeTaxiNode) == "function" then
    pcall(hooksecurefunc, "TakeTaxiNode", function(slotIndex)
        if type(slotIndex) ~= "number" then return end
        local orig = DetectCurrentTaxiOrigin() or currentTaxiOrigin or ""
        local rawDest = (type(TaxiNodeName) == "function") and AC.SafeString(AC.SafeCall(TaxiNodeName, slotIndex), "") or ""
        local dest = ShortTaxiNodeName(rawDest)
        local cost = (type(TaxiNodeCost) == "function") and AC.SafeNumber(AC.SafeCall(TaxiNodeCost, slotIndex), 0) or 0
        AC.state.pendingTaxiRoute = {
            fromNode = orig,
            toNode = dest,
            toNodeRaw = rawDest,
            costCopper = cost,
            at = AC.Now(),
        }
    end)
end

AC.RegisterEvent("PLAYER_CONTROL_LOST", function()
    BeginFlightIfOnTaxi()
    -- Some clients toggle UnitOnTaxi one frame after PLAYER_CONTROL_LOST; check once 0.3s later.
    if not AC.state.activeFlight then
        C_Timer.After(0.3, BeginFlightIfOnTaxi)
    end
end)

AC.RegisterEvent("PLAYER_CONTROL_GAINED", function()
    FinishActiveFlight(false)
end)

-- ============================================================================
-- 7. Lifecycle, Quests, Level-Up & SavedVariables Prune
-- ============================================================================

-- Capture Rested XP & Resting state ONLY during live world gameplay (never during PLAYER_LOGOUT teardown!)
local function CaptureRestedSnapshot()
    if not AC.db or not AC.db.summary then return end
    local s = AC.db.summary
    local xpMax = AC.SafeNumber(AC.SafeCall(UnitXPMax, "player"), 0)
    local xpCur = AC.SafeNumber(AC.SafeCall(UnitXP, "player"), -1)
    if xpMax > 0 then
        s.xpMax = xpMax
        if xpCur >= 0 then s.xpCur = xpCur end
    end
    if type(GetXPExhaustion) == "function" then
        local rawEx = AC.SafeCall(GetXPExhaustion)
        if AC.IsSafeValue(rawEx) then
            s.restedXP = (type(rawEx) == "number" and rawEx > 0) and rawEx or 0
        end
    end
    if type(IsResting) == "function" then
        local resting = AC.SafeBool(AC.SafeCall(IsResting))
        if resting ~= nil then
            s.isResting = resting
        end
    end
    s.restedSavedAt = AC.Now()
end
AC.CaptureRestedSnapshot = CaptureRestedSnapshot

AC.RegisterEvent("PLAYER_LOGIN", function()
    AC.InitDB()
    BuildLoginCaches()

    -- On-demand load Hunter-exclusive Pet Codex ONLY on Hunter logins (0 KB on non-Hunters!)
    if AC.IsCharacterHunter and AC.IsCharacterHunter(AC.charKey) and AC.EnsureHunterPetsLoaded then
        AC.EnsureHunterPetsLoaded()
    end

    local now = AC.Now()
    local sid = tostring(now) .. "-" .. tostring(math.random(1000, 9999))
    local curLv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 1)
    AC.state.session = {
        sessionId = sid,
        loginAt = now,
        logoutAt = now,
        activeSeconds = 0,
        afkSeconds = 0,
        xpGained = 0,
        copperDelta = 0,
        startLevel = curLv,
        endLevel = curLv,
    }
    table.insert(AC.db.sessions, AC.state.session)

    AC.state.lastMoney = AC.SafeNumber(AC.SafeCall(GetMoney), 0)
    AC.db.summary.lastMoney = AC.state.lastMoney
    AC.state.lastXp = AC.SafeNumber(AC.SafeCall(UnitXP, "player"), 0)
    AC.state.lastXpMax = math.max(1, AC.SafeNumber(AC.SafeCall(UnitXPMax, "player"), 1))
    CaptureRestedSnapshot()

    SwitchZoneIfNeeded(now)
    StartHeartbeat()
    AC.RequestPlayedTimeSafe()

    -- Schedule ordered, combat-safe frame-budget login pipeline: Heritage -> Profile -> Stamps
    if AC.RunLoginPipeline then
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(2.5, function()
                AC.RunLoginPipeline()
            end)
        else
            AC.RunLoginPipeline()
        end
    end

    AC.Print(string.format(L["v%s 已就绪，正在静默记录你的艾泽拉斯旅程。输入 |cFFFFD100/ft|r 打开旅行手账，|cFFFFD100/ft help|r 查看命令。"], AC.VERSION))
    if AC.GetSetting("guildAnnounce") then
        AC.Print(L["公会高光通告已开启（升级/传承/首杀/目标/雪耻自动报喜），如需关闭可输入 |cFFFFD100/ft announce off|r 或在「设置」中取消勾选。"])
    end
end)

AC.RegisterEvent("PLAYER_ENTERING_WORLD", function()
    if AC.db and AC.db.meta then
        local r = AC.GetRealmSafe()
        if r ~= L["无限服"] or (AC.db.meta.realm or "") == "" then
            AC.db.meta.realm = r
        end
    end
end)

AC.RegisterEvent("PLAYER_UPDATE_RESTING", CaptureRestedSnapshot)
AC.RegisterEvent("UPDATE_EXHAUSTION", CaptureRestedSnapshot)
AC.RegisterEvent("PLAYER_CAMPING", CaptureRestedSnapshot)
AC.RegisterEvent("PLAYER_QUITING", CaptureRestedSnapshot)

AC.RegisterEvent("PLAYER_LOGOUT", function()
    if not AC.db then
        return
    end
    local now = AC.Now()
    FlushCurrentZone(now)
    FinishActiveFlight(true)
    local totalLive, lvlLive = AC.GetLivePlayedSeconds()
    AC.db.summary.totalPlayedSec = totalLive
    AC.db.summary.levelPlayedSec = lvlLive
    -- Never blindly overwrite resting/gold/level from Forever 1.60.1 teardown APIs; only stamp logout time!
    AC.db.summary.lastLogoutAt = now
    if AC.state.session then
        AC.state.session.logoutAt = now
        local cachedLv = AC.db.summary.currentLevel or AC.state.session.endLevel or 1
        AC.state.session.endLevel = cachedLv
    end
    -- Keep SavedVariables permanently compact via lossless rollup on logout
    if AC.RollupGoldLedger and type(AC.db.goldLedger) == "table" and #AC.db.goldLedger > 400 then
        AC.RollupGoldLedger(AC.db, now)
    end
    if AC.RollupZoneSessions and type(AC.db.zoneSessions) == "table" and #AC.db.zoneSessions > 300 then
        AC.RollupZoneSessions(AC.db)
    end
end)

AC.RegisterEvent("TIME_PLAYED_MSG", function(totalTime, levelTime)
    if not AC.db then
        return
    end
    local total = AC.SafeNumber(totalTime, AC.db.summary.totalPlayedSec)
    local lvl = AC.SafeNumber(levelTime, AC.db.summary.levelPlayedSec)
    local nowGt = AC.SafeNumber(AC.SafeCall(GetTime), 0)
    local curLv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), AC.db.summary.currentLevel or 1)

    AC.state.playedAnchor = {
        total = total,
        level = lvl,
        atGetTime = nowGt,
        charLevel = curLv,
    }

    if AC.state.pendingLevelUp then
        AC.state.pendingLevelUp.totalPlayedSec = total
        AC.state.pendingLevelUp = nil
    end

    AC.db.summary.totalPlayedSec = total
    AC.db.summary.levelPlayedSec = lvl
    if AC.MarkDirty then AC.MarkDirty("meta") end
    AC.ScheduleHUDRefresh()
end)

AC.RegisterEvent("PLAYER_XP_UPDATE", function()
    local cur = AC.SafeNumber(AC.SafeCall(UnitXP, "player"), 0)
    local maxXp = math.max(1, AC.SafeNumber(AC.SafeCall(UnitXPMax, "player"), 1))
    local gain = (cur >= AC.state.lastXp) and (cur - AC.state.lastXp) or ((AC.state.lastXpMax - AC.state.lastXp) + cur)
    AC.state.lastXp = cur
    AC.state.lastXpMax = maxXp
    CaptureRestedSnapshot()
    if gain > 0 then
        AC.state.sessionXpGained = AC.state.sessionXpGained + gain
        table.insert(AC.state.xpSamples, { ts = AC.Now(), gain = gain })
        if AC.state.session then
            AC.state.session.xpGained = (AC.state.session.xpGained or 0) + gain
        end
        if AC.MarkDirty then AC.MarkDirty("xp") end
        if AC.LiveScene and AC.LiveScene.OnXpGain then
            AC.LiveScene.OnXpGain(gain)
        end
    end

    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 1)
    local pct = math.floor((cur / maxXp) * 100)
    if pct >= 90 and AC.state.sprintNotifiedLevel ~= lv then
        AC.state.sprintNotifiedLevel = lv
        if AC.Alerts then
            local eta = AC.EstimateLevelETA()
            local etaPart = eta and (L[" · 约 "] .. AC.FormatShortDuration(eta)) or ""
            AC.Alerts.NotifyPill(
                "sprint_90",
                "Interface\\Icons\\Spell_Holy_BlessedRecovery",
                string.format(L["冲刺时刻！距离 Lv.%d 仅剩 %d%%%s"], lv + 1, 100 - pct, etaPart)
            )
        end
    end
    AC.ScheduleHUDRefresh()
end)

AC.RegisterEvent("PLAYER_LEVEL_UP", function(newLevel)
    if not AC.db then
        return
    end
    newLevel = AC.SafeNumber(newLevel, AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 1))
    local now = AC.Now()
    local totalPlayed, prevLevelDuration = AC.GetLivePlayedSeconds()
    local mapID, zone, subzone = AC.GetPlayerMapInfo()
    local trigger = (AC.state.lastTriggerSource and AC.state.lastTriggerSource.label) or L["冒险探索"]

    -- Snapshot previous level DNA BEFORE resetting per-level counters!
    local topZone, topZonePct = AC.GetTopZoneForMap(AC.db.summary.levelZoneSeconds)
    if topZone == L["未知区域"] then topZone = zone end
    local prevQuests = AC.db.summary.levelQuests or 0
    local prevKills = AC.db.summary.levelKills or 0
    local prevDeaths = AC.db.summary.levelDeaths or 0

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
    AC.db.summary.levelQuests = 0
    AC.db.summary.levelKills = 0
    AC.db.summary.levelDeaths = 0
    AC.db.summary.levelGoldDelta = 0
    if AC.MarkDirty then AC.MarkDirty("xp", "profile", "stamps", "zone", "meta") end

    local ms = AC.AddMilestone("level_up", string.format(L["晋升至 Lv.%d（%s）"], newLevel, zone), {
        level = newLevel,
        prevLevelSec = prevLevelDuration,
        topZone = topZone,
        topZonePct = topZonePct,
        quests = prevQuests,
        kills = prevKills,
        deaths = prevDeaths,
        trigger = trigger,
    }, false, newLevel)

    if AC.TryAutoScreenshot then
        AC.TryAutoScreenshot("level_up", {
            label = string.format(L["晋升至 Lv.%d"], newLevel),
            milestone = ms,
        })
    end

    local insight = AC.BuildLevelComparisonInsight(prevLevelDuration, zone)

    if AC.Alerts then
        AC.Alerts.NotifyCeremony({
            kind = "levelup",
            level = newLevel,
            isEpic = (newLevel % 10 == 0),
            title = string.format(L["恭喜晋升 Lv.%d！"], newLevel),
            subtitle = string.format(L["%s · 临门一脚：%s"], zone, trigger),
            badgeText = tostring(newLevel),
            stat1Label = string.format(L["Lv.%d 耗时"], math.max(1, newLevel - 1)),
            stat1Val = AC.FormatDuration(prevLevelDuration),
            stat2Label = L["主战场地图"],
            stat2Val = topZonePct > 0 and string.format("%s (%d%%)", topZone, topZonePct) or topZone,
            stat3Label = L["本级战绩"],
            stat3Val = string.format(L["任务 %d · 击杀 %d"], prevQuests, prevKills),
            insight = insight,
            milestone = ms,
        })
        if AC.Alerts.BroadcastToGuild then
            AC.Alerts.BroadcastToGuild(string.format(
                L["[ForeverTale] 升到 Lv.%d 啦！上一级在%s冒险 %s（完成 %d 任务 · 斩怪 %d）"],
                newLevel, topZone, AC.FormatDuration(prevLevelDuration), prevQuests, prevKills
            ), false)
        end
    end

    C_Timer.After(1.0, function()
        AC.RequestPlayedTimeSafe()
    end)
    AC.ScheduleHUDRefresh()
end)

AC.RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
    if AC.db then SwitchZoneIfNeeded(AC.Now()) end
end)

AC.RegisterEvent("ZONE_CHANGED", function()
    if AC.db then SwitchZoneIfNeeded(AC.Now()) end
end)

AC.RegisterEvent("QUEST_ACCEPTED", function(arg1, arg2)
    local questID = AC.SafeNumber(arg2 or arg1, 0)
    if questID > 0 and AC.charDB then
        AC.charDB.activeQuests[questID] = AC.Now()
        -- Pre-cache title while quest is active in log so turned-in never becomes "任务 #ID"
        local title = AC.GetQuestTitleSafe(questID)
        if title and not title:match("^任务 #") and not title:match("^Quest #") then
            AC.charDB.questTitles[questID] = title
        end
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
    if AC.charDB then
        if AC.charDB.activeQuests then AC.charDB.activeQuests[questID] = nil end
        if AC.charDB.questTitles then AC.charDB.questTitles[questID] = nil end
    end
    local mapID, zone = AC.GetPlayerMapInfo()
    local rewardCopper = AC.SafeNumber(moneyReward, 0)

    -- 2s timed window for quest reward copper so later trades/loots are never misclassified as "quest"
    AC.state.pendingQuestMoney = {
        amount = rewardCopper,
        untilMono = GetMono() + 2.0,
        questId = questID,
        questTitle = title,
        xpReward = AC.SafeNumber(xpReward, 0),
        acceptedAt = acceptedAt,
    }
    local lvNow = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 1)
    local xpVal = AC.SafeNumber(xpReward, 0)
    if AC.MakeQuestRow then
        table.insert(AC.db.questEvents, AC.MakeQuestRow(questID, title, lvNow, mapID, zone, now, acceptedAt, xpVal, rewardCopper))
    else
        table.insert(AC.db.questEvents, {
            id = AC.NextEventId(),
            questId = questID,
            title = title,
            level = lvNow,
            mapId = mapID,
            zone = zone,
            acceptedAt = acceptedAt,
            turnedInAt = now,
            xpReward = xpVal,
            copperReward = rewardCopper,
        })
    end

    AC.db.summary.totalQuests = (AC.db.summary.totalQuests or 0) + 1
    AC.db.summary.levelQuests = (AC.db.summary.levelQuests or 0) + 1
    AC.state.sessionQuests = AC.state.sessionQuests + 1
    AC.state.lastTriggerSource = { kind = "quest", label = L["完成任务："] .. title }
    if AC.MarkDirty then AC.MarkDirty("xp", "profile", "stamps", "zone") end

    if AC.db.summary.totalQuests % 50 == 0 then
        local cnt = AC.db.summary.totalQuests
        AC.AddMilestone("quest_count", string.format(L["累计完成 %d 个任务"], cnt), { count = cnt }, false)
        if AC.Alerts then
            AC.Alerts.NotifyBanner({
                icon = "Interface\\Icons\\INV_Misc_Book_09",
                title = string.format(L["里程碑达成：累计完成 %d 个任务！"], cnt),
                subtitle = L["你的艾泽拉斯任务史又翻开崭新一页"],
                accent = "gold",
            })
        end
    end
    AC.ScheduleHUDRefresh()
end)

-- Zero-taint AH mailbox payout detection via GetInboxInvoiceInfo
local function MarkAhMailIfInvoice(mailIndex)
    if type(GetInboxInvoiceInfo) ~= "function" then
        return false
    end
    local idx = AC.SafeNumber(mailIndex, 0)
    if idx <= 0 then
        return false
    end
    local invoiceType = AC.SafeString(AC.SafeCall(GetInboxInvoiceInfo, idx), "")
    if invoiceType == "seller" or invoiceType == "buyer"
        or invoiceType == "seller_temp_invoice" or invoiceType == "buyer_temp_invoice" then
        AC.state.pendingAhMailUntil = GetMono() + 2.5
        return true
    end
    return false
end
AC._MarkAhMailIfInvoice = MarkAhMailIfInvoice

if type(hooksecurefunc) == "function" then
    if type(_G.TakeInboxMoney) == "function" then
        pcall(hooksecurefunc, "TakeInboxMoney", MarkAhMailIfInvoice)
    end
    if type(_G.AutoLootMailItem) == "function" then
        pcall(hooksecurefunc, "AutoLootMailItem", MarkAhMailIfInvoice)
    end
end

-- Money context events
AC.RegisterEvent("PLAYER_MONEY", RecordMoneyChange)
AC.RegisterEvent("MERCHANT_SHOW", function()
    SetMoneyContext("vendor")
    AC.state.prevRepairCost = AC.SafeNumber(AC.SafeCall(GetRepairAllCost), 0)
end)
AC.RegisterEvent("MERCHANT_CLOSED", function()
    SetMoneyContext("other")
    AC.state.prevRepairCost = 0
end)
AC.RegisterEvent("MAIL_SHOW", function() SetMoneyContext("mail") end)
AC.RegisterEvent("MAIL_CLOSED", function()
    SetMoneyContext("other")
    AC.state.pendingAhMailUntil = 0
end)
AC.RegisterEvent("AUCTION_HOUSE_SHOW", function() SetMoneyContext("ah") end)
AC.RegisterEvent("AUCTION_HOUSE_CLOSED", function() SetMoneyContext("other") end)
AC.RegisterEvent("TRADE_SHOW", function() SetMoneyContext("trade") end)
AC.RegisterEvent("TRADE_CLOSED", function() SetMoneyContext("other") end)
AC.RegisterEvent("LOOT_OPENED", function() SetMoneyContext("loot") end)
AC.RegisterEvent("LOOT_CLOSED", function() SetMoneyContext("other") end)
AC.RegisterEvent("TAXIMAP_OPENED", function() SetMoneyContext("taxi") end)
AC.RegisterEvent("TAXIMAP_CLOSED", function() SetMoneyContext("other") end)
AC.RegisterEvent("TRAINER_SHOW", function() SetMoneyContext("trainer") end)
AC.RegisterEvent("TRAINER_CLOSED", function() SetMoneyContext("other") end)

-- Note: ACHIEVEMENT_EARNED (Forever Heritage Challenges) is handled in Heritage.lua!

--- Trim bulky historical detail arrays in SavedVariables after syncing to local SQLite.
--- Keeps summary, levelHistory, milestones, and latest 120 detailed rows so SavedVariables stays tiny.
function AC.PruneSavedVariables(keepLast)
    if not AC.db then
        return 0
    end
    keepLast = keepLast or 120
    local removed = 0
    local function trimArray(arr)
        if type(arr) ~= "table" or #arr <= keepLast then
            return
        end
        local cut = #arr - keepLast
        local fresh = {}
        for i = cut + 1, #arr do
            fresh[#fresh + 1] = arr[i]
        end
        removed = removed + cut
        return fresh
    end
    AC.db.goldLedger = trimArray(AC.db.goldLedger) or AC.db.goldLedger
    AC.db.zoneSessions = trimArray(AC.db.zoneSessions) or AC.db.zoneSessions
    AC.db.questEvents = trimArray(AC.db.questEvents) or AC.db.questEvents
    AC.db.sessions = trimArray(AC.db.sessions) or AC.db.sessions
    if AC.MarkDirty then AC.MarkDirty("gold", "zone", "profile", "stamps", "meta") end
    return removed
end
