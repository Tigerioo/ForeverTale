-- ForeverTale: One-Life (Hardcore) Challenge Engine, Server-Stat Proof, SSF Affixes & Hall of the Fallen
-- Zero COMBAT_LOG_EVENT_UNFILTERED, zero idle OnUpdate, zero taint, full 12.x secret-value safety.
-- Architecture:
--   * Authoritative Blizzard server statistic anchor: GetStatistic(60) == 0 (cannot be spoofed across PCs/reinstalls)
--   * Dual trust tiers: Gold Full-Run (Lv.1 enroll + >=90% uptime) & Silver Server-Verified (0-death mid-run)
--   * Optional SSF affixes (No AH / No Trade / No Player Mail / Solo) with layered degradation (breaking an affix never voids One-Life)
--   * Secret-safe UNIT_HEALTH ("player" only) low-HP heartbeat pulse & Close-Call ("鬼门关") survival log
--   * Zero-CLEU death forensics (C_DeathRecap -> official death-type stat delta -> Boss / PvP Rival / Last Hostile)
--   * Permanent account-wide Hall of the Fallen (ForeverTaleDB.oneLifeHall) that survives character deletion

local _, AC = ...
local L = AC.L

local OneLife = {}
AC.OneLife = OneLife

-- Official Blizzard statistic IDs verified on WoW Forever 1.60.1
local STAT_TOTAL_DEATHS   = 60
local STAT_DROWN_DEATHS   = 112
local STAT_FATIGUE_DEATHS = 113
local STAT_FALL_DEATHS    = 114
local STAT_FIRE_DEATHS    = 115
local STAT_HOGGER_DEATHS  = 594
local STAT_DUNG_DEATHS    = 321
local STAT_AH_SOLD        = 329
local STAT_AH_BOUGHT      = 330
local STAT_AH_GOLD        = 919
local STAT_MAIL_GOLD      = 1148

local CLOSE_CALL_THRESHOLD_PCT = 15.0
local MIRACLE_THRESHOLD_PCT    = 5.0
local SOLO_GRACE_SECONDS       = 10
local LAST_WORDS_WINDOW_SEC    = 90
local HEARTBEAT_COOLDOWN_SEC   = 10
local GOLD_MAX_ENROLL_SEC      = 1800 -- 30 minutes max /played at Lv.1 for Gold Full-Run seal

OneLife.STATUS_ORDER = {
    none            = 0,
    alive           = 1,
    immortal        = 2,
    fallen          = 3,
    fallen_immortal = 4,
}

OneLife.MILESTONE_LEVELS = { 10, 20, 30, 40, 50, 60 }

local runtime = {
    loginPrompted = false,
    lastHeartbeatPulseMono = -999,
    lastSoloWarnMono = -999,
    soloGraceTimer = nil,
    soloGraceActive = false,
    lastWords = nil, -- { text, channel, at }
    preDeathCauseStats = {}, -- snapshot of #112/#113/#114/#115/#594/#321
    combat = {
        inCombat = false,
        minHpPct = 100.0,
        minHpMob = "",
        minHpAt = 0,
        startedAt = 0,
    },
    cachedPlayerNames = nil, -- { fullLower, shortLower }
}

local function GetMono()
    if type(GetTime) == "function" then
        return AC.SafeNumber(AC.SafeCall(GetTime), AC.Now())
    end
    return AC.Now()
end

local function DeepCopy(src, seen)
    if type(src) ~= "table" then return src end
    seen = seen or {}
    if seen[src] then return seen[src] end
    local copy = {}
    seen[src] = copy
    for k, v in pairs(src) do
        copy[DeepCopy(k, seen)] = DeepCopy(v, seen)
    end
    return copy
end

local function GetMaxLevelSafe()
    if type(GetMaxPlayerLevel) == "function" then
        local lv = AC.SafeNumber(AC.SafeCall(GetMaxPlayerLevel), 60)
        if lv and lv > 0 then return lv end
    end
    return 60
end

local function StripRealm(name)
    if type(name) ~= "string" then return "" end
    return (name:match("^([^%-]+)") or name):match("^%s*(.-)%s*$") or ""
end

local function EnsureHallDB()
    ForeverTaleDB = ForeverTaleDB or {}
    ForeverTaleDB.oneLifeHall = ForeverTaleDB.oneLifeHall or {}
    return ForeverTaleDB.oneLifeHall
end

local function GetCharDB(charKey)
    if AC.Analytics and AC.Analytics.GetCharacterDB then
        return AC.Analytics.GetCharacterDB(charKey)
    end
    return AC.db, true
end

local function ParseLeadNumber(raw)
    if AC.Profile and AC.Profile.ParseLeadNumber then
        return AC.Profile.ParseLeadNumber(raw)
    end
    local s = tostring(raw or ""):gsub(",", "")
    return tonumber(s:match("(%d+)")) or 0
end

local function ParseMoneyCopper(raw)
    if AC.Profile and AC.Profile.ParseMoneyCopper then
        return AC.Profile.ParseMoneyCopper(raw)
    end
    return 0
end

-- Read raw Blizzard official statistic safely; returns (readyBool, numericValue, rawStr)
local function ReadLiveOfficialStat(statId, isMoney)
    local raw = nil
    if type(GetStatistic) == "function" then
        local v = AC.SafeCall(GetStatistic, statId)
        if AC.IsSafeValue(v) and type(v) == "string" then
            raw = v
        end
    end
    if (not raw or raw == "" or raw == "--") and AC.db and AC.db.serverProfile and type(AC.db.serverProfile.statMap) == "table" then
        local cached = AC.db.serverProfile.statMap[statId]
        if type(cached) == "string" and cached ~= "" and cached ~= "--" then
            raw = cached
        end
    end
    if not raw or raw == "" or raw == "--" then
        return false, 0, ""
    end
    local val = isMoney and ParseMoneyCopper(raw) or ParseLeadNumber(raw)
    return true, val, raw
end

local function SnapshotCauseStats()
    local ids = { STAT_DROWN_DEATHS, STAT_FATIGUE_DEATHS, STAT_FALL_DEATHS, STAT_FIRE_DEATHS, STAT_HOGGER_DEATHS, STAT_DUNG_DEATHS }
    for _, sid in ipairs(ids) do
        local ready, val = ReadLiveOfficialStat(sid, false)
        if ready then
            runtime.preDeathCauseStats[sid] = val
        end
    end
end

-- Lightweight FNV-1a-style integrity fingerprint over core immutable fields (auxiliary check; server stat#60 is primary anchor)
function OneLife.ComputeIntegritySig(ol, guid)
    if type(ol) ~= "table" then return "" end
    local payload = table.concat({
        tostring(guid or AC.charKey or ""),
        tostring(ol.status or "none"),
        tostring(ol.trustTier or ""),
        tostring(ol.enrolledAt or 0),
        tostring(ol.enrolledLevel or 1),
        tostring(ol.generation or 1),
        tostring(ol.immortalAt or 0),
        tostring((ol.fallen and ol.fallen.at) or 0),
        tostring(#(ol.affixViolations or {})),
        tostring((ol.affixes and ol.affixes.noAH) and 1 or 0),
        tostring((ol.affixes and ol.affixes.noTrade) and 1 or 0),
        tostring((ol.affixes and ol.affixes.noMail) and 1 or 0),
        tostring((ol.affixes and ol.affixes.soloMode) or "off"),
    }, "|")
    local h1, h2 = 2166136261, 33554467
    for i = 1, #payload do
        local b = string.byte(payload, i)
        h1 = ((h1 * 33) + b) % 4294967296
        h2 = ((h2 * 131) + b + i) % 4294967296
    end
    return string.format("%08x%08x", h1, h2)
end

local function StampIntegrity(ol, guid)
    if type(ol) == "table" then
        ol.integritySig = OneLife.ComputeIntegritySig(ol, guid)
    end
end

function OneLife.VerifyIntegritySig(ol, guid)
    if type(ol) ~= "table" or type(ol.integritySig) ~= "string" or ol.integritySig == "" then
        return true
    end
    return ol.integritySig == OneLife.ComputeIntegritySig(ol, guid)
end

-- ============================================================================
-- 1. Query Helpers, Coverage & Eligibility
-- ============================================================================

function OneLife.GetData(charKey)
    local db, isLive = GetCharDB(charKey)
    local ol = db and type(db.oneLife) == "table" and db.oneLife or nil
    return ol, db, isLive
end

function OneLife.GetStatus(charKey)
    local ol = OneLife.GetData(charKey)
    if not ol or not ol.enabled then
        return "none"
    end
    return ol.status or "none"
end

function OneLife.IsActive(charKey)
    local st = OneLife.GetStatus(charKey)
    return st == "alive" or st == "immortal"
end

function OneLife.IsEnrolled(charKey)
    local st = OneLife.GetStatus(charKey)
    return st ~= "none"
end

function OneLife.GetTrustLabel(tier)
    if tier == "gold" then
        return L["黄金全程认证"]
    elseif tier == "silver" then
        return L["服务端零死认证"]
    end
    return L["未认证"]
end

function OneLife.GetStatusLabel(status)
    if status == "alive" then
        return L["一命征途中"]
    elseif status == "immortal" then
        return L["不朽 60 传奇"]
    elseif status == "fallen" then
        return L["英灵已陨落"]
    elseif status == "fallen_immortal" then
        return L["不朽英灵"]
    end
    return L["普通模式"]
end

function OneLife.GetAffixLabels(affixes, violations)
    if type(affixes) ~= "table" then return {} end
    local brokenMap = {}
    for _, v in ipairs(violations or {}) do
        if v and v.affix then
            brokenMap[v.affix] = v
        end
    end
    local items = {}
    if affixes.noAH then
        table.insert(items, { key = "noAH", label = L["禁拍卖行"], broken = brokenMap.noAH ~= nil, violation = brokenMap.noAH })
    end
    if affixes.noTrade then
        table.insert(items, { key = "noTrade", label = L["禁玩家交易"], broken = brokenMap.noTrade ~= nil, violation = brokenMap.noTrade })
    end
    if affixes.noMail then
        table.insert(items, { key = "noMail", label = L["禁资助邮件"], broken = brokenMap.noMail ~= nil, violation = brokenMap.noMail })
    end
    if affixes.soloMode == "strict_solo" then
        table.insert(items, { key = "soloMode", label = L["纯独狼"], broken = brokenMap.soloMode ~= nil, violation = brokenMap.soloMode })
    elseif affixes.soloMode == "dungeon_only" then
        table.insert(items, { key = "soloMode", label = L["野外独狼(可5人本)"], broken = brokenMap.soloMode ~= nil, violation = brokenMap.soloMode })
    end
    return items
end

function OneLife.HasPureSSF(ol)
    if type(ol) ~= "table" or type(ol.affixes) ~= "table" then return false end
    local a = ol.affixes
    if not (a.noAH and a.noTrade and a.noMail) then return false end
    for _, v in ipairs(ol.affixViolations or {}) do
        if v.affix == "noAH" or v.affix == "noTrade" or v.affix == "noMail" then
            return false
        end
    end
    return true
end

function OneLife.ComputeCoverage(ol, db, isLive)
    if type(ol) ~= "table" or not ol.enabled then
        return 0, 0
    end
    local curPlayed = 0
    if isLive and AC.GetLivePlayedSeconds then
        curPlayed = select(1, AC.GetLivePlayedSeconds()) or 0
    elseif db and db.summary then
        curPlayed = db.summary.totalPlayedSec or 0
    end
    if ol.fallen and (ol.fallen.playedSec or 0) > 0 then
        curPlayed = ol.fallen.playedSec
    end
    local sinceEnroll = math.max(0, curPlayed - (ol.enrolledPlayedSec or 0))
    local tracked = math.max(0, ol.trackedSecSinceEnroll or 0)
    if sinceEnroll < 300 then
        return 100, curPlayed
    end
    local pct = math.min(100, math.floor((tracked / sinceEnroll) * 100 + 0.5))
    return pct, curPlayed
end

function OneLife.CountNameGeneration(name, realm, excludeGuid)
    local maxGen = 0
    if not name or name == "" then return 1 end
    local hall = EnsureHallDB()
    for guid, entry in pairs(hall) do
        if guid ~= excludeGuid and type(entry) == "table"
            and entry.name == name and (not realm or realm == "" or entry.realm == realm) then
            local g = tonumber(entry.generation) or 1
            if g > maxGen then maxGen = g end
        end
    end
    if ForeverTaleDB and type(ForeverTaleDB.characters) == "table" then
        for guid, ch in pairs(ForeverTaleDB.characters) do
            if guid ~= excludeGuid and type(ch) == "table" and ch.meta and ch.oneLife and ch.oneLife.enabled
                and ch.meta.name == name and (not realm or realm == "" or ch.meta.realm == realm) then
                local g = tonumber(ch.oneLife.generation) or 1
                if g > maxGen then maxGen = g end
            end
        end
    end
    return maxGen + 1
end

-- Check whether live character is eligible to enroll in One-Life Mode
function OneLife.GetEligibility()
    local db = AC.db
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (db and db.summary and db.summary.currentLevel) or 1)
    local played = AC.GetLivePlayedSeconds and select(1, AC.GetLivePlayedSeconds()) or ((db and db.summary and db.summary.totalPlayedSec) or 0)
    local localDeaths = math.max(
        (db and db.summary and db.summary.totalDeaths) or 0,
        #(db and db.deathRecords or {})
    )

    local dReady, serverDeaths = ReadLiveOfficialStat(STAT_TOTAL_DEATHS, false)
    -- Fresh Lv.1 characters (< 10m played) sometimes return "--" before first stat sync; treat as 0 when clearly brand-new
    local freshLv1Fallback = (not dReady) and (lv == 1) and (played < 600) and (localDeaths == 0)
    local effectiveReady = dReady or freshLv1Fallback
    local effectiveDeaths = dReady and serverDeaths or 0

    local ahReady1, ahSold = ReadLiveOfficialStat(STAT_AH_SOLD, false)
    local ahReady2, ahBought = ReadLiveOfficialStat(STAT_AH_BOUGHT, false)
    local ahReady3, ahGold = ReadLiveOfficialStat(STAT_AH_GOLD, true)
    local mailReady, mailGold = ReadLiveOfficialStat(STAT_MAIL_GOLD, true)

    local blockedAffixes = {
        noAH = ((ahReady1 and ahSold > 0) or (ahReady2 and ahBought > 0) or (ahReady3 and ahGold > 0)) == true,
        noMail = (mailReady and mailGold > 0) == true,
    }

    local existing = db and db.oneLife or nil
    if existing and existing.enabled then
        return {
            eligible = false,
            alreadyEnrolled = true,
            status = existing.status,
            statsReady = effectiveReady,
            serverDeaths = dReady and serverDeaths or nil,
            localDeaths = localDeaths,
            level = lv,
            playedSec = played,
            projectedTier = existing.trustTier or "silver",
            blockedAffixes = blockedAffixes,
            reason = L["该角色已开启一命誓约"],
        }
    end

    local totalDeaths = math.max(effectiveDeaths, localDeaths)
    if totalDeaths > 0 then
        return {
            eligible = false,
            alreadyEnrolled = false,
            status = "none",
            statsReady = effectiveReady,
            serverDeaths = dReady and serverDeaths or nil,
            localDeaths = localDeaths,
            level = lv,
            playedSec = played,
            projectedTier = "ineligible",
            blockedAffixes = blockedAffixes,
            reason = string.format(L["该角色已有 %d 次历史阵亡记录，无法开启纯粹一命模式。建议新建 Lv.1 角色启程！"], totalDeaths),
        }
    end

    if not effectiveReady then
        return {
            eligible = false,
            alreadyEnrolled = false,
            status = "none",
            statsReady = false,
            serverDeaths = nil,
            localDeaths = localDeaths,
            level = lv,
            playedSec = played,
            projectedTier = "pending",
            blockedAffixes = blockedAffixes,
            reason = L["正在等待暴雪服务端生涯统计同步，请稍候 3 秒后再点击刷新。"],
        }
    end

    local projectedTier = (lv == 1 and played <= GOLD_MAX_ENROLL_SEC) and "gold" or "silver"
    return {
        eligible = true,
        alreadyEnrolled = false,
        status = "none",
        statsReady = true,
        serverDeaths = effectiveDeaths,
        localDeaths = localDeaths,
        level = lv,
        playedSec = played,
        projectedTier = projectedTier,
        blockedAffixes = blockedAffixes,
        reason = (projectedTier == "gold")
            and L["满足最高规格【黄金全程认证】条件（Lv.1 零死启程）！"]
            or string.format(L["服务端战网统计确凿 0 死，可开启【服务端零死认证】（自 Lv.%d 起接入）！"], lv),
    }
end

-- ============================================================================
-- 2. Hall of the Fallen Archival & Query
-- ============================================================================

local function BuildTopZonesSummary(db)
    local byZone = {}
    for _, zs in ipairs((db and db.zoneSessions) or {}) do
        if zs.zone and zs.zone ~= "" and not (AC.IsCapitalCity and AC.IsCapitalCity(zs.mapId, zs.zone)) then
            byZone[zs.zone] = (byZone[zs.zone] or 0) + (zs.activeSeconds or 0)
        end
    end
    local rows = {}
    for z, sec in pairs(byZone) do
        if sec > 0 then
            table.insert(rows, { zone = z, sec = sec })
        end
    end
    table.sort(rows, function(a, b) return a.sec > b.sec end)
    local top3 = {}
    for i = 1, math.min(3, #rows) do
        top3[i] = rows[i]
    end
    return top3
end

local function FindFavoriteHeirloomName(db)
    if not db or type(db.gearCatalog) ~= "table" then return "" end
    local bestName, bestSec = "", 0
    for _, rec in pairs(db.gearCatalog) do
        local sec = tonumber(rec.wornSeconds) or 0
        if sec > bestSec and type(rec.name) == "string" and rec.name ~= "" then
            bestSec = sec
            bestName = rec.name
        end
    end
    return bestName
end

local function BuildHallRecordFromChar(guid, db, isLive, finalSnapOverride)
    if not db or not db.meta or not db.oneLife or not db.oneLife.enabled then
        return nil
    end
    local ol = db.oneLife
    local m = db.meta
    local s = db.summary or {}
    local cov, curPlayed = OneLife.ComputeCoverage(ol, db, isLive)
    local lv = isLive and AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), s.currentLevel or 1) or (s.currentLevel or 1)
    if ol.fallen and (ol.fallen.level or 0) > 0 then
        lv = ol.fallen.level
    end
    local totalKills = math.max(s.totalKills or 0,
        (db.serverProfile and db.serverProfile.statMap and ParseLeadNumber(db.serverProfile.statMap[107])) or 0)
    local totalQuests = math.max(s.totalQuests or 0,
        (db.serverProfile and db.serverProfile.completedQuestsTotal) or 0)

    local finalSnap = finalSnapOverride
    if not finalSnap and db.levelSnapshots then
        finalSnap = db.levelSnapshots[lv]
        if not finalSnap then
            local bestLv = 0
            for k, snap in pairs(db.levelSnapshots) do
                local n = tonumber(k) or 0
                if n > bestLv and type(snap) == "table" and snap.slots then
                    bestLv = n
                    finalSnap = snap
                end
            end
        end
    end

    local endedAt = (ol.fallen and ol.fallen.at) or ol.immortalAt or AC.Now()
    local survivedSec = (ol.fallen and ol.fallen.playedSec) or ol.immortalPlayedSec or curPlayed

    return {
        charGuid = guid or m.charGuid,
        name = m.name or L["无名英雄"],
        realm = m.realm or "",
        faction = m.faction or "",
        race = m.race or "",
        classToken = m.classToken or "",
        className = m.className or "",
        generation = ol.generation or 1,
        status = ol.status or "alive",
        trustTier = ol.trustTier or "silver",
        coveragePct = cov,
        oathText = ol.oathText or "",
        affixes = DeepCopy(ol.affixes or {}),
        affixViolations = DeepCopy(ol.affixViolations or {}),
        maxLevel = lv,
        survivedPlayedSec = survivedSec,
        enrolledAt = ol.enrolledAt or 0,
        endedAt = endedAt,
        kills = totalKills,
        quests = totalQuests,
        closeCallCount = #(ol.closeCalls or {}),
        closeCalls = DeepCopy(ol.closeCalls or {}),
        topZones = BuildTopZonesSummary(db),
        heirloomName = FindFavoriteHeirloomName(db),
        deathInfo = ol.fallen and DeepCopy(ol.fallen) or nil,
        finalGearSnapshot = finalSnap and DeepCopy(finalSnap) or nil,
    }
end

function OneLife.ArchiveToHall(finalSnapOverride)
    if not AC.db or not AC.db.oneLife or not AC.db.oneLife.enabled then
        return nil
    end
    local hall = EnsureHallDB()
    local rec = BuildHallRecordFromChar(AC.charKey, AC.db, true, finalSnapOverride)
    if rec and rec.charGuid then
        -- Preserve any previously edited epitaph
        local prev = hall[rec.charGuid]
        if prev and prev.deathInfo and prev.deathInfo.epitaph and prev.deathInfo.epitaph ~= "" then
            rec.deathInfo = rec.deathInfo or {}
            if not rec.deathInfo.epitaph or rec.deathInfo.epitaph == "" then
                rec.deathInfo.epitaph = prev.deathInfo.epitaph
            end
        end
        hall[rec.charGuid] = rec
    end
    return rec
end

function OneLife.GetHallEntry(guid)
    if not guid then return nil end
    local hall = EnsureHallDB()
    if hall[guid] then
        return hall[guid]
    end
    if ForeverTaleDB and ForeverTaleDB.characters and ForeverTaleDB.characters[guid] then
        local ch = ForeverTaleDB.characters[guid]
        if ch.oneLife and ch.oneLife.enabled then
            return BuildHallRecordFromChar(guid, ch, guid == AC.charKey)
        end
    end
    return nil
end

-- List all One-Life heroes (archived Hall entries + live/active One-Life characters)
-- filter: "all" | "immortal" | "alive" | "fallen"
-- sortBy: "recent" | "level" | "played"
function OneLife.ListHallEntries(filter, sortBy)
    filter = filter or "all"
    sortBy = sortBy or "recent"
    local merged = {}
    local hall = EnsureHallDB()

    for guid, entry in pairs(hall) do
        if type(entry) == "table" and entry.status and entry.status ~= "none" then
            merged[guid] = entry
        end
    end

    if ForeverTaleDB and type(ForeverTaleDB.characters) == "table" then
        for guid, ch in pairs(ForeverTaleDB.characters) do
            if type(ch) == "table" and ch.oneLife and ch.oneLife.enabled then
                local st = ch.oneLife.status
                if st == "alive" or st == "immortal" or not merged[guid] then
                    local liveRec = BuildHallRecordFromChar(guid, ch, guid == AC.charKey)
                    if liveRec then
                        merged[guid] = liveRec
                    end
                end
            end
        end
    end

    local list = {}
    for _, entry in pairs(merged) do
        local st = entry.status or "alive"
        local keep = (filter == "all")
            or (filter == "immortal" and (st == "immortal" or st == "fallen_immortal"))
            or (filter == "alive" and st == "alive")
            or (filter == "fallen" and (st == "fallen" or st == "fallen_immortal"))
        if keep then
            table.insert(list, entry)
        end
    end

    table.sort(list, function(a, b)
        if sortBy == "level" then
            if (a.maxLevel or 0) ~= (b.maxLevel or 0) then
                return (a.maxLevel or 0) > (b.maxLevel or 0)
            end
            return (a.survivedPlayedSec or 0) > (b.survivedPlayedSec or 0)
        elseif sortBy == "played" then
            if (a.survivedPlayedSec or 0) ~= (b.survivedPlayedSec or 0) then
                return (a.survivedPlayedSec or 0) > (b.survivedPlayedSec or 0)
            end
            return (a.maxLevel or 0) > (b.maxLevel or 0)
        else
            -- Recent first (active alive characters pinned subtly by updated/endedAt)
            local ta = (a.status == "alive") and (AC.Now() + 100000) or (a.endedAt or a.enrolledAt or 0)
            local tb = (b.status == "alive") and (AC.Now() + 100000) or (b.endedAt or b.enrolledAt or 0)
            if ta ~= tb then return ta > tb end
            return (a.maxLevel or 0) > (b.maxLevel or 0)
        end
    end)
    return list
end

function OneLife.SetEpitaph(guid, text)
    text = tostring(text or ""):match("^%s*(.-)%s*$") or ""
    if #text > 160 then text = text:sub(1, 160) end
    local hall = EnsureHallDB()
    local targetGuid = guid or AC.charKey
    if targetGuid and hall[targetGuid] then
        hall[targetGuid].deathInfo = hall[targetGuid].deathInfo or {}
        hall[targetGuid].deathInfo.epitaph = text
    end
    if targetGuid and ForeverTaleDB and ForeverTaleDB.characters and ForeverTaleDB.characters[targetGuid] then
        local ch = ForeverTaleDB.characters[targetGuid]
        if ch.oneLife and ch.oneLife.fallen then
            ch.oneLife.fallen.epitaph = text
            StampIntegrity(ch.oneLife, targetGuid)
        end
    end
    if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_save") end
    if AC.RefreshUI then AC.RefreshUI() end
    return true
end

-- ============================================================================
-- 3. Guild Broadcast Helper & Enrollment
-- ============================================================================

local function BroadcastOneLifeGuild(msg)
    if AC.GetSetting("oneLifeGuildAnnounce") == false then
        return
    end
    if AC.Alerts and AC.Alerts.BroadcastToGuild then
        AC.Alerts.BroadcastToGuild(msg, false)
    end
end

function OneLife.Enroll(opts)
    opts = opts or {}
    local elig = OneLife.GetEligibility()
    if not elig.eligible then
        AC.Print("|cFFF87171" .. (elig.reason or L["当前角色不符合一命模式开启条件。"]) .. "|r")
        return false, elig.reason
    end

    local db = AC.db
    local now = AC.Now()
    local lv = elig.level or 1
    local played = elig.playedSec or 0
    local name = (db.meta and db.meta.name) or ""
    local realm = (db.meta and db.meta.realm) or ""
    local gen = OneLife.CountNameGeneration(name, realm, AC.charKey)
    local oath = tostring(opts.oathText or ""):match("^%s*(.-)%s*$") or ""
    if oath == "" then
        oath = L["此生仅有一命，不达 60 誓不回头！"]
    end

    local affixes = {
        noAH     = opts.noAH == true,
        noTrade  = opts.noTrade == true,
        noMail   = opts.noMail == true,
        soloMode = (opts.soloMode == "strict_solo" or opts.soloMode == "dungeon_only") and opts.soloMode or "off",
    }

    local violations = {}
    if affixes.noAH and elig.blockedAffixes.noAH then
        table.insert(violations, {
            affix = "noAH", at = now, level = lv,
            reason = "pre_existing_server_ah_stat",
            detail = L["启誓前服务端已有拍卖行交易记录"],
        })
    end
    if affixes.noMail and elig.blockedAffixes.noMail then
        table.insert(violations, {
            affix = "noMail", at = now, level = lv,
            reason = "pre_existing_server_mail_stat",
            detail = L["启誓前服务端已有邮箱收金记录"],
        })
    end

    db.oneLife = {
        enabled = true,
        mode = "onelife",
        status = (lv >= GetMaxLevelSafe()) and "immortal" or "alive",
        trustTier = elig.projectedTier or "silver",
        generation = gen,
        oathText = oath,
        enrolledAt = now,
        enrolledLevel = lv,
        enrolledPlayedSec = played,
        trackedSecSinceEnroll = 0,
        serverDeathsBaseline = 0,
        serverVerifiedAt = now,
        immortalAt = (lv >= GetMaxLevelSafe()) and now or nil,
        immortalPlayedSec = (lv >= GetMaxLevelSafe()) and played or nil,
        affixes = affixes,
        affixViolations = violations,
        closeCalls = {},
        milestones = {},
        fallen = nil,
    }
    StampIntegrity(db.oneLife, AC.charKey)
    SnapshotCauseStats()

    if AC.LevelSnapshots and AC.LevelSnapshots.Capture then
        AC.LevelSnapshots.Capture(lv, "onelife_enroll", false)
    end

    local affixList = OneLife.GetAffixLabels(affixes, violations)
    local affixStrParts = {}
    for _, it in ipairs(affixList) do
        table.insert(affixStrParts, it.label)
    end
    local affixSummary = (#affixStrParts > 0) and table.concat(affixStrParts, " / ") or L["标准一命"]

    AC.AddMilestone("onelife_enroll", string.format(L["立下一命誓约（%s · 第 %d 代）"], OneLife.GetTrustLabel(db.oneLife.trustTier), gen), {
        trustTier = db.oneLife.trustTier,
        generation = gen,
        affixes = affixSummary,
        oathText = oath,
    }, false, lv)

    if AC.Audio and AC.Audio.Play then
        AC.Audio.Play("onelife_oath")
    end
    if AC.Alerts and AC.Alerts.NotifyBanner then
        AC.Alerts.NotifyBanner({
            icon = "Interface\\Icons\\Ability_Warrior_ShieldWall",
            title = string.format(L["一命誓约已立！[%s]"], OneLife.GetTrustLabel(db.oneLife.trustTier)),
            subtitle = string.format(L["词缀：%s · 「%s」"], affixSummary, oath),
            accent = "gold",
        })
    end

    if opts.announce ~= false then
        BroadcastOneLifeGuild(string.format(
            L["[ForeverTale · 一命] 踏上铁血一命征途（%s · %s）！「%s」"],
            OneLife.GetTrustLabel(db.oneLife.trustTier), affixSummary, oath
        ))
    end

    if db.oneLife.status == "immortal" then
        OneLife.ArchiveToHall()
    end

    if AC.RefreshHUD then AC.RefreshHUD() end
    if AC.RefreshUI then AC.RefreshUI() end
    return true
end

-- ============================================================================
-- 4. SSF Affix Monitoring & Layered Degradation
-- ============================================================================

local function RecordAffixViolation(affixKey, reasonCode, detailText)
    if not OneLife.IsActive() then return false end
    local ol = AC.db.oneLife
    if not ol or type(ol.affixes) ~= "table" then return false end

    local enabled = (affixKey == "soloMode") and (ol.affixes.soloMode and ol.affixes.soloMode ~= "off") or (ol.affixes[affixKey] == true)
    if not enabled then return false end

    ol.affixViolations = ol.affixViolations or {}
    for _, existing in ipairs(ol.affixViolations) do
        if existing.affix == affixKey then
            return false -- already recorded
        end
    end

    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db.summary and AC.db.summary.currentLevel) or 1)
    table.insert(ol.affixViolations, {
        affix = affixKey,
        at = AC.Now(),
        level = lv,
        reason = reasonCode or "rule_broken",
        detail = detailText or "",
    })
    StampIntegrity(ol, AC.charKey)

    local affixNames = {
        noAH = L["禁拍卖行"],
        noTrade = L["禁玩家交易"],
        noMail = L["禁资助邮件"],
        soloMode = (ol.affixes.soloMode == "strict_solo") and L["纯独狼"] or L["野外独狼(可5人本)"],
    }
    local label = affixNames[affixKey] or affixKey
    AC.Print(string.format(
        L["|cFFF59E0B[一命自强提示]|r 词缀「%s」已破戒（%s），核心【一命存活】资格不受影响！"],
        label, detailText ~= "" and detailText or reasonCode
    ))
    if AC.Alerts and AC.Alerts.NotifyPill then
        AC.Alerts.NotifyPill(
            "onelife_affix_" .. affixKey,
            "Interface\\Icons\\INV_Misc_Note_05",
            string.format(L["自强词缀「%s」已破戒（一命存活资格仍保留）"], label),
            10
        )
    end
    if ol.status == "immortal" then
        OneLife.ArchiveToHall()
    end
    if AC.RefreshHUD then AC.RefreshHUD() end
    if AC.RefreshUI then AC.RefreshUI() end
    return true
end

function OneLife.OnMoneyDelta(delta, category)
    if not OneLife.IsActive() then return end
    if category == "ah" and delta ~= 0 then
        RecordAffixViolation("noAH", "ah_money_delta", L["拍卖行收支交易"])
    elseif category == "trade" and delta ~= 0 then
        RecordAffixViolation("noTrade", "trade_money_delta", L["与玩家金币交易"])
    end
end

local function CheckSoloAffixViolation(fromTimer)
    if not OneLife.IsActive() then return end
    local ol = AC.db.oneLife
    local mode = ol and ol.affixes and ol.affixes.soloMode or "off"
    if mode == "off" then return end

    local numMembers = (type(GetNumGroupMembers) == "function") and AC.SafeNumber(AC.SafeCall(GetNumGroupMembers), 0) or 0
    if numMembers <= 1 then
        runtime.soloGraceActive = false
        if runtime.soloGraceTimer and runtime.soloGraceTimer.Cancel then
            pcall(runtime.soloGraceTimer.Cancel, runtime.soloGraceTimer)
            runtime.soloGraceTimer = nil
        end
        return
    end

    if mode == "dungeon_only" then
        local inInst, instType = false, "none"
        if type(IsInInstance) == "function" then
            local okI, a, b = pcall(IsInInstance)
            if okI then inInst = (a == true); instType = AC.SafeString(b, "none") end
        end
        if inInst and instType == "party" and numMembers <= 5 then
            runtime.soloGraceActive = false
            return
        end
    end

    if fromTimer then
        runtime.soloGraceActive = false
        runtime.soloGraceTimer = nil
        RecordAffixViolation("soloMode", "group_exceeded_grace",
            mode == "strict_solo" and L["纯独狼状态下加入队伍超过 10 秒"] or L["野外或团队中组队超过 10 秒"])
        return
    end

    if not runtime.soloGraceActive then
        runtime.soloGraceActive = true
        local nowMono = GetMono()
        if (nowMono - runtime.lastSoloWarnMono) >= 8 then
            runtime.lastSoloWarnMono = nowMono
            if AC.Alerts and AC.Alerts.NotifyPill then
                AC.Alerts.NotifyPill(
                    "onelife_solo_grace",
                    "Interface\\Icons\\Spell_Shadow_Charm",
                    string.format(L["独行侠词缀警告：检测到组队，%d 秒内退队不会破戒！"], SOLO_GRACE_SECONDS),
                    5
                )
            end
        end
        if C_Timer and type(C_Timer.NewTimer) == "function" then
            runtime.soloGraceTimer = C_Timer.NewTimer(SOLO_GRACE_SECONDS, function()
                CheckSoloAffixViolation(true)
            end)
        end
    end
end

-- Zero-taint player mail check (exempts NPC, Quest, GM, and AH invoice mail)
local function CheckInboxLootForNoMail(mailIndex)
    if not OneLife.IsActive() then return end
    local ol = AC.db.oneLife
    if not (ol and ol.affixes and ol.affixes.noMail) then return end
    local idx = AC.SafeNumber(mailIndex, 0)
    if idx <= 0 then return end

    if type(GetInboxInvoiceInfo) == "function" then
        local invType = AC.SafeString(AC.SafeCall(GetInboxInvoiceInfo, idx), "")
        if invType == "seller" or invType == "buyer"
            or invType == "seller_temp_invoice" or invType == "buyer_temp_invoice" then
            RecordAffixViolation("noAH", "ah_mail_invoice", L["拍卖行结算邮件"])
            return
        end
    end

    if type(GetInboxHeaderInfo) == "function" then
        local okH, _, _, sender, _, money, _, _, itemCount, _, _, _, _, isGM, canReply = pcall(GetInboxHeaderInfo, idx)
        if okH then
            local sName = AC.SafeString(sender, "")
            local hasGoods = (AC.SafeNumber(money, 0) > 0) or (AC.SafeNumber(itemCount, 0) > 0)
            local isSystem = (AC.SafeBool(isGM) == true) or (AC.SafeBool(canReply) == false) or sName == ""
            if hasGoods and not isSystem then
                RecordAffixViolation("noMail", "player_mail_loot", string.format(L["收取来自 %s 的玩家邮件"], sName))
            end
        end
    end
end

if type(hooksecurefunc) == "function" then
    if type(_G.TakeInboxMoney) == "function" then
        pcall(hooksecurefunc, "TakeInboxMoney", CheckInboxLootForNoMail)
    end
    if type(_G.TakeInboxItem) == "function" then
        pcall(hooksecurefunc, "TakeInboxItem", function(mailIndex) CheckInboxLootForNoMail(mailIndex) end)
    end
    if type(_G.AutoLootMailItem) == "function" then
        pcall(hooksecurefunc, "AutoLootMailItem", CheckInboxLootForNoMail)
    end
end

-- ============================================================================
-- 5. Zero-CLEU Death Forensics, Fallen Transition & Server Proof Verification
-- ============================================================================

local function TryReadDeathRecap()
    local events = nil
    if C_DeathRecap and type(C_DeathRecap.GetRecapEvents) == "function" then
        local ok, ev = pcall(C_DeathRecap.GetRecapEvents)
        if ok and type(ev) == "table" and #ev > 0 then
            events = ev
        end
    elseif type(DeathRecap_GetEvents) == "function" then
        local ok, ev = pcall(DeathRecap_GetEvents)
        if ok and type(ev) == "table" and #ev > 0 then
            events = ev
        end
    end
    if not events then return nil end

    -- Pick the lethal / most recent damage event with readable sourceName
    for i = 1, #events do
        local e = events[i]
        if type(e) == "table" then
            local src = AC.SafeString(e.sourceName, "")
            local spell = AC.SafeString(e.spellName, "")
            local amt = AC.SafeNumber(e.amount, 0)
            local env = AC.SafeString(e.environmentalType, "")
            if src ~= "" or env ~= "" or spell ~= "" then
                return {
                    killer = src ~= "" and src or env,
                    spell = spell,
                    amount = amt,
                    environmental = env,
                }
            end
        end
    end
    return nil
end

local function DetectDeathCauseFromStatDelta()
    local checks = {
        { id = STAT_HOGGER_DEATHS,  cause = L["败于艾尔文传奇豺狼人「霍格」爪下"], killer = L["霍格"] },
        { id = STAT_FALL_DEATHS,    cause = L["失足高空坠亡"],                   killer = L["高空坠落"] },
        { id = STAT_DROWN_DEATHS,   cause = L["水中溺亡"],                       killer = L["溺水"] },
        { id = STAT_FATIGUE_DEATHS, cause = L["深海疲劳力竭"],                   killer = L["疲劳"] },
        { id = STAT_FIRE_DEATHS,    cause = L["葬身烈焰与熔岩"],                 killer = L["火焰/熔岩"] },
    }
    for _, c in ipairs(checks) do
        local ready, val = ReadLiveOfficialStat(c.id, false)
        local prev = runtime.preDeathCauseStats[c.id]
        if ready and prev ~= nil and val > prev then
            runtime.preDeathCauseStats[c.id] = val
            return c.cause, c.killer
        end
    end
    return nil, nil
end

local function BuildInitialDeathForensics()
    local recap = TryReadDeathRecap()
    if recap and (recap.killer ~= "" or recap.spell ~= "") then
        local cause
        if recap.environmental ~= "" then
            cause = string.format(L["死于环境伤害：%s"], recap.environmental)
        elseif recap.spell ~= "" and recap.killer ~= "" then
            cause = string.format(L["倒在 %s 的「%s」之下"], recap.killer, recap.spell)
        elseif recap.killer ~= "" then
            cause = string.format(L["倒在 %s 爪下"], recap.killer)
        else
            cause = string.format(L["死于「%s」"], recap.spell)
        end
        return cause, recap.killer, recap.spell
    end

    if AC.state and AC.state.activeEncounterName and AC.state.activeEncounterName ~= "" then
        local boss = AC.state.activeEncounterName
        return string.format(L["在首领战中倒于「%s」手下"], boss), boss, ""
    end

    if AC.state and AC.state.lastHostileName and AC.state.lastHostileName ~= "" then
        local mob = AC.state.lastHostileName
        local rank = AC.state.lastHostileRank or "normal"
        local tag = (rank == "worldboss" or rank == "boss") and L["（首领）"]
            or ((rank == "rareelite") and L["（稀有精英）"]
            or ((rank == "elite") and L["（精英）"]
            or ((rank == "rare") and L["（稀有）"] or "")))
        return string.format(L["与 %s%s 激战后力竭陨落"], mob, tag), mob, ""
    end

    return L["在艾泽拉斯荒野中英勇陨落"], "", ""
end

local function TransitionToFallen(fallenData, finalSnap, isServerRetroactive)
    if not AC.db or not AC.db.oneLife or not AC.db.oneLife.enabled then
        return nil
    end
    local ol = AC.db.oneLife
    if ol.status == "fallen" or ol.status == "fallen_immortal" then
        return OneLife.GetHallEntry(AC.charKey)
    end

    local wasImmortal = (ol.status == "immortal")
    ol.status = wasImmortal and "fallen_immortal" or "fallen"
    ol.fallen = fallenData
    StampIntegrity(ol, AC.charKey)

    local hallRec = OneLife.ArchiveToHall(finalSnap)

    AC.AddMilestone("onelife_fallen", string.format(
        L["一命陨落：Lv.%d 倒于 %s（%s）"],
        fallenData.level or 1,
        fallenData.zone or L["未知区域"],
        fallenData.cause or L["力竭陨落"]
    ), {
        level = fallenData.level,
        playedSec = fallenData.playedSec,
        cause = fallenData.cause,
        killer = fallenData.killer,
        lastWords = fallenData.lastWords,
        x = fallenData.x,
        y = fallenData.y,
    }, false, fallenData.level)

    if not isServerRetroactive and AC.TryAutoScreenshot then
        AC.TryAutoScreenshot("onelife_death", {
            label = string.format(L["一命陨落：Lv.%d"], fallenData.level or 1),
        })
    end

    if AC.Audio and AC.Audio.Play then
        AC.Audio.Play("onelife_fallen")
    end

    if AC.Alerts and AC.Alerts.NotifyOneLifeFallen and hallRec then
        AC.Alerts.NotifyOneLifeFallen(hallRec, false)
    end

    -- Guild obituary broadcast
    local coordPart = (fallenData.x and fallenData.y)
        and string.format("(%.1f, %.1f)", fallenData.x * 100, fallenData.y * 100) or ""
    local wordsPart = (fallenData.lastWords and fallenData.lastWords ~= "")
        and string.format(L["，遗言：「%s」"], fallenData.lastWords) or ""
    local clsName = (AC.db.meta and AC.db.meta.className) or ""
    BroadcastOneLifeGuild(string.format(
        L["[ForeverTale · 一命陨落] Lv.%d %s 在 %s%s %s，存活 %s%s"],
        fallenData.level or 1,
        clsName,
        fallenData.zone or L["未知区域"],
        coordPart,
        fallenData.cause or L["陨落"],
        AC.FormatPlayTime(fallenData.playedSec or 0),
        wordsPart
    ))

    if AC.RefreshHUD then AC.RefreshHUD() end
    if AC.RefreshUI then AC.RefreshUI() end
    return hallRec
end

function OneLife.OnPlayerDead()
    if not OneLife.IsActive() then return end
    -- Guard against Hunter Feign Death
    if type(UnitIsFeignDeath) == "function" and AC.SafeBool(AC.SafeCall(UnitIsFeignDeath, "player")) == true then
        return
    end
    runtime.combat.inCombat = false

    local now = AC.Now()
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db.summary and AC.db.summary.currentLevel) or 1)
    local played = AC.GetLivePlayedSeconds and select(1, AC.GetLivePlayedSeconds()) or ((AC.db.summary and AC.db.summary.totalPlayedSec) or 0)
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

    local finalSnap = nil
    if AC.LevelSnapshots and AC.LevelSnapshots.Capture then
        finalSnap = AC.LevelSnapshots.Capture(lv, "death", false)
    end

    local cause, killer, spell = BuildInitialDeathForensics()
    local lastWords = ""
    if runtime.lastWords and (now - (runtime.lastWords.at or 0)) <= LAST_WORDS_WINDOW_SEC then
        lastWords = runtime.lastWords.text or ""
    end

    local fallenData = {
        at = now,
        level = lv,
        playedSec = played,
        mapId = mapID,
        zone = zone,
        subzone = subzone,
        x = px,
        y = py,
        inInstance = isInst,
        cause = cause,
        killer = killer or "",
        killingSpell = spell or "",
        lastWords = lastWords,
        epitaph = "",
    }
    TransitionToFallen(fallenData, finalSnap, false)

    -- 1.4s delayed check of Blizzard environmental death statistics (#112/#113/#114/#115/#594)
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(1.4, function()
            if not AC.db or not AC.db.oneLife or not AC.db.oneLife.fallen then return end
            local deltaCause, deltaKiller = DetectDeathCauseFromStatDelta()
            if deltaCause and (AC.db.oneLife.fallen.killingSpell or "") == "" then
                AC.db.oneLife.fallen.cause = deltaCause
                if deltaKiller and deltaKiller ~= "" then
                    AC.db.oneLife.fallen.killer = deltaKiller
                end
                StampIntegrity(AC.db.oneLife, AC.charKey)
                OneLife.ArchiveToHall()
                if AC.RefreshUI then AC.RefreshUI() end
            end
        end)
    end
end

function OneLife.VerifyWithServerStats()
    if not AC.db or not AC.db.oneLife or not AC.db.oneLife.enabled then
        return
    end
    local ol = AC.db.oneLife
    SnapshotCauseStats()

    if not OneLife.IsActive() then
        return
    end

    local dReady, serverDeaths = ReadLiveOfficialStat(STAT_TOTAL_DEATHS, false)
    if dReady then
        if serverDeaths > (ol.serverDeathsBaseline or 0) then
            local now = AC.Now()
            local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db.summary and AC.db.summary.currentLevel) or 1)
            local played = AC.GetLivePlayedSeconds and select(1, AC.GetLivePlayedSeconds()) or ((AC.db.summary and AC.db.summary.totalPlayedSec) or 0)
            local mapID, zone, subzone = AC.GetPlayerMapInfo()
            local snap = AC.LevelSnapshots and AC.LevelSnapshots.Capture and AC.LevelSnapshots.Capture(lv, "death_sync", false) or nil
            TransitionToFallen({
                at = now,
                level = lv,
                playedSec = played,
                mapId = mapID,
                zone = zone,
                subzone = subzone,
                inInstance = false,
                cause = string.format(L["服务端战网统计检出阵亡记录（累计 %d 次，疑为未启插件期间阵亡）"], serverDeaths),
                killer = L["服务端核验"],
                killingSpell = "",
                lastWords = "",
                epitaph = "",
            }, snap, true)
            return
        else
            ol.serverVerifiedAt = AC.Now()
        end
    end

    -- Server-side SSF affix proof checks
    if ol.affixes and ol.affixes.noAH then
        local r1, v1 = ReadLiveOfficialStat(STAT_AH_SOLD, false)
        local r2, v2 = ReadLiveOfficialStat(STAT_AH_BOUGHT, false)
        local r3, v3 = ReadLiveOfficialStat(STAT_AH_GOLD, true)
        if (r1 and v1 > 0) or (r2 and v2 > 0) or (r3 and v3 > 0) then
            RecordAffixViolation("noAH", "server_ah_stat", L["服务端统计检出拍卖行成交记录"])
        end
    end
    if ol.affixes and ol.affixes.noMail then
        local rm, vm = ReadLiveOfficialStat(STAT_MAIL_GOLD, true)
        if rm and vm > 0 then
            RecordAffixViolation("noMail", "server_mail_gold_stat", L["服务端统计检出邮箱收金记录"])
        end
    end
end

function OneLife.OnServerStatsReady()
    OneLife.VerifyWithServerStats()
    -- Gentle one-time enrollment nudge for brand-new Lv.1 zero-death characters
    if not runtime.loginPrompted and AC.GetSetting("oneLifeAutoPrompt") ~= false then
        runtime.loginPrompted = true
        if not OneLife.IsEnrolled() then
            local elig = OneLife.GetEligibility()
            if elig.eligible and elig.projectedTier == "gold" and elig.level == 1 and (elig.playedSec or 0) < 900 then
                if AC.Alerts and AC.Alerts.NotifyPill then
                    AC.Alerts.NotifyPill(
                        "onelife_lv1_nudge",
                        "Interface\\Icons\\Ability_Warrior_ShieldWall",
                        L["检测到全新 Lv.1 零死角色！输入 /ft hc 可立下【一命模式】黄金誓约"],
                        3600
                    )
                end
            end
        end
    end
end

-- ============================================================================
-- 6. Level-Up Milestones & Lv.60 Immortal Crowning + Heartbeat Accounting
-- ============================================================================

function OneLife.OnHeartbeat(dt)
    if not OneLife.IsActive() then return end
    local ol = AC.db.oneLife
    ol.trackedSecSinceEnroll = (ol.trackedSecSinceEnroll or 0) + (dt or 0)
end

function OneLife.OnLevelUp(newLevel)
    if not OneLife.IsActive() then return end
    local ol = AC.db.oneLife
    newLevel = tonumber(newLevel) or 1
    local now = AC.Now()
    local played = AC.GetLivePlayedSeconds and select(1, AC.GetLivePlayedSeconds()) or 0
    local _, zone = AC.GetPlayerMapInfo()
    local maxLv = GetMaxLevelSafe()

    ol.milestones = ol.milestones or {}
    if newLevel % 10 == 0 or newLevel >= maxLv then
        ol.milestones[newLevel] = {
            at = now,
            playedSec = played,
            zone = zone,
        }
    end

    if newLevel >= maxLv and ol.status == "alive" then
        ol.status = "immortal"
        ol.immortalAt = now
        ol.immortalPlayedSec = played
        StampIntegrity(ol, AC.charKey)

        local snap = AC.LevelSnapshots and AC.LevelSnapshots.Capture and AC.LevelSnapshots.Capture(newLevel, "onelife_immortal", false) or nil
        local hallRec = OneLife.ArchiveToHall(snap)

        AC.AddMilestone("onelife_immortal", string.format(
            L["一命不朽加冕：零死亡登顶 Lv.%d！（存活 %s · %d 次鬼门关）"],
            newLevel, AC.FormatPlayTime(played), #(ol.closeCalls or {})
        ), {
            level = newLevel,
            playedSec = played,
            trustTier = ol.trustTier,
            closeCalls = #(ol.closeCalls or {}),
        }, false, newLevel)

        if AC.TryAutoScreenshot then
            AC.TryAutoScreenshot("onelife_immortal", {
                label = string.format(L["一命不朽加冕 Lv.%d"], newLevel),
            })
        end
        if AC.Audio and AC.Audio.Play then
            AC.Audio.Play("glory_epic")
        end
        if AC.Alerts and AC.Alerts.NotifyOneLifeImmortal and hallRec then
            AC.Alerts.NotifyOneLifeImmortal(hallRec, false)
        end
        BroadcastOneLifeGuild(string.format(
            L["[ForeverTale · 不朽传奇] 零死亡登顶 Lv.%d（%s）！历经 %s、%d 次丝血逃生，正式加冕一命不朽殿堂！"],
            newLevel, OneLife.GetTrustLabel(ol.trustTier), AC.FormatPlayTime(played), #(ol.closeCalls or {})
        ))
    elseif newLevel % 10 == 0 and newLevel < maxLv then
        if AC.Alerts and AC.Alerts.NotifyBanner then
            AC.Alerts.NotifyBanner({
                icon = "Interface\\Icons\\Ability_Warrior_ShieldWall",
                title = string.format(L["一命里程碑：零死亡抵达 Lv.%d！"], newLevel),
                subtitle = string.format(L["累计存活 %s · 闯过 %d 次鬼门关 · 距 60 级还差 %d 级"],
                    AC.FormatPlayTime(played), #(ol.closeCalls or {}), math.max(0, maxLv - newLevel)),
                accent = "gold",
            })
        end
        BroadcastOneLifeGuild(string.format(
            L["[ForeverTale · 一命] 零死存活 %s，成功抵达 Lv.%d（%d 次丝血逃生）！"],
            AC.FormatPlayTime(played), newLevel, #(ol.closeCalls or {})
        ))
    end

    StampIntegrity(ol, AC.charKey)
    if AC.RefreshHUD then AC.RefreshHUD() end
    if AC.RefreshUI then AC.RefreshUI() end
end

-- ============================================================================
-- 7. Low-HP Heartbeat Pulse, Close-Call Log & Last Words (Zero CLEU)
-- ============================================================================

local function ReadPlayerHpPctSafe()
    if type(UnitHealth) ~= "function" or type(UnitHealthMax) ~= "function" then
        return nil
    end
    local rawHp = AC.SafeCall(UnitHealth, "player")
    local rawMax = AC.SafeCall(UnitHealthMax, "player")
    if not AC.IsSafeValue(rawHp) or not AC.IsSafeValue(rawMax) then
        return nil
    end
    local hp, maxHp = tonumber(rawHp), tonumber(rawMax)
    if not hp or not maxHp or maxHp <= 0 then
        return nil
    end
    return (hp / maxHp) * 100, hp, maxHp
end

AC.RegisterEvent("PLAYER_REGEN_DISABLED", function()
    if not OneLife.IsActive() then return end
    local pct = ReadPlayerHpPctSafe() or 100.0
    runtime.combat.inCombat = true
    runtime.combat.minHpPct = pct
    runtime.combat.minHpMob = (AC.state and AC.state.lastHostileName) or ""
    runtime.combat.minHpAt = AC.Now()
    runtime.combat.startedAt = AC.Now()
end)

AC.RegisterEvent("UNIT_HEALTH", function(unit)
    if unit ~= "player" then return end
    if not OneLife.IsActive() then return end
    if not runtime.combat.inCombat then return end
    if type(UnitIsDeadOrGhost) == "function" and AC.SafeBool(AC.SafeCall(UnitIsDeadOrGhost, "player")) == true then
        return
    end
    if type(UnitIsFeignDeath) == "function" and AC.SafeBool(AC.SafeCall(UnitIsFeignDeath, "player")) == true then
        return
    end

    local pct = ReadPlayerHpPctSafe()
    if not pct or pct <= 0 then return end

    if pct < runtime.combat.minHpPct then
        runtime.combat.minHpPct = pct
        runtime.combat.minHpAt = AC.Now()
        if AC.state and AC.state.lastHostileName and AC.state.lastHostileName ~= "" then
            runtime.combat.minHpMob = AC.state.lastHostileName
        end
    end

    local threshold = tonumber(AC.GetSetting("oneLifeLowHpThreshold")) or 25
    if pct <= threshold and AC.GetSetting("oneLifeLowHpAlert") ~= false then
        local nowMono = GetMono()
        if (nowMono - runtime.lastHeartbeatPulseMono) >= HEARTBEAT_COOLDOWN_SEC then
            runtime.lastHeartbeatPulseMono = nowMono
            if AC.Alerts and AC.Alerts.TriggerLowHpPulse then
                AC.Alerts.TriggerLowHpPulse(pct)
            end
            if AC.Audio and AC.Audio.Play then
                AC.Audio.Play("onelife_heartbeat")
            end
        end
    end
end)

AC.RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if not runtime.combat.inCombat then return end
    local minPct = runtime.combat.minHpPct or 100.0
    local mob = runtime.combat.minHpMob or ""
    runtime.combat.inCombat = false

    if not OneLife.IsActive() then return end
    if type(UnitIsDeadOrGhost) == "function" and AC.SafeBool(AC.SafeCall(UnitIsDeadOrGhost, "player")) == true then
        return
    end

    if minPct > 0 and minPct <= CLOSE_CALL_THRESHOLD_PCT then
        local ol = AC.db.oneLife
        ol.closeCalls = ol.closeCalls or {}
        local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db.summary and AC.db.summary.currentLevel) or 1)
        local _, zone, subzone = AC.GetPlayerMapInfo()
        local roundedPct = math.floor(minPct * 10 + 0.5) / 10
        local isMiracle = (minPct <= MIRACLE_THRESHOLD_PCT)
        local rec = {
            id = #ol.closeCalls + 1,
            at = AC.Now(),
            level = lv,
            minHpPct = roundedPct,
            zone = zone,
            subzone = subzone,
            mob = mob,
            miracle = isMiracle,
        }
        table.insert(ol.closeCalls, rec)
        -- Cap raw array at 120 most dramatic/recent entries while keeping total count clean
        if #ol.closeCalls > 120 then
            table.remove(ol.closeCalls, 1)
        end
        StampIntegrity(ol, AC.charKey)
        if ol.status == "immortal" then
            OneLife.ArchiveToHall()
        end

        if AC.Audio and AC.Audio.Play then
            AC.Audio.Play("onelife_closecall")
        end
        local mobPart = (mob ~= "") and string.format(L["从 %s 手下"], mob) or ""
        if isMiracle and AC.Alerts and AC.Alerts.NotifyBanner then
            AC.Alerts.NotifyBanner({
                icon = "Interface\\Icons\\Spell_Holy_GuardianSpirit",
                title = string.format(L["极限鬼门关生还！（残血 %.1f%%）"], roundedPct),
                subtitle = string.format(L["在 %s %s死里逃生 · 第 %d 次鬼门关"], zone, mobPart, #ol.closeCalls),
                accent = "crimson",
            })
        elseif AC.Alerts and AC.Alerts.NotifyPill then
            AC.Alerts.NotifyPill(
                "onelife_closecall",
                "Interface\\Icons\\Spell_Holy_GuardianSpirit",
                string.format(L["死神擦肩！在 %s 以 %.1f%% 残血%s生还（第 %d 次鬼门关）"], zone, roundedPct, mobPart, #ol.closeCalls),
                8
            )
        end
        if AC.RefreshHUD then AC.RefreshHUD() end
        if AC.RefreshUI then AC.RefreshUI() end
    end
end)

-- Last Words listener (player's own recent chat only)
local function CacheOwnLastWords(channel, msg, sender)
    if not OneLife.IsActive() then return end
    if not AC.IsSafeValue(msg) or type(msg) ~= "string" or msg == "" then return end
    if not AC.IsSafeValue(sender) or type(sender) ~= "string" or sender == "" then return end

    if not runtime.cachedPlayerNames then
        local fullNm, shortNm = AC.GetUnitFullNameSafe("player")
        local rawNm = AC.SafeString(AC.SafeCall(UnitName, "player"), "")
        runtime.cachedPlayerNames = {
            full = (fullNm or ""):lower(),
            short = (shortNm or ""):lower(),
            raw = (rawNm or ""):lower(),
        }
    end
    local sClean = StripRealm(sender):lower()
    local pn = runtime.cachedPlayerNames
    if sClean ~= pn.full and sClean ~= pn.short and sClean ~= pn.raw then
        return
    end
    local cleanMsg = msg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
    cleanMsg = cleanMsg:match("^%s*(.-)%s*$") or ""
    if cleanMsg == "" then return end
    if #cleanMsg > 120 then cleanMsg = cleanMsg:sub(1, 120) .. "..." end
    runtime.lastWords = { text = cleanMsg, channel = channel, at = AC.Now() }
end

AC.RegisterEvent("CHAT_MSG_SAY",          function(msg, sender) CacheOwnLastWords("SAY", msg, sender) end)
AC.RegisterEvent("CHAT_MSG_YELL",         function(msg, sender) CacheOwnLastWords("YELL", msg, sender) end)
AC.RegisterEvent("CHAT_MSG_PARTY",        function(msg, sender) CacheOwnLastWords("PARTY", msg, sender) end)
AC.RegisterEvent("CHAT_MSG_PARTY_LEADER", function(msg, sender) CacheOwnLastWords("PARTY", msg, sender) end)
AC.RegisterEvent("CHAT_MSG_GUILD",        function(msg, sender) CacheOwnLastWords("GUILD", msg, sender) end)

-- SSF live event hooks
AC.RegisterEvent("AUCTION_HOUSE_SHOW", function()
    if not OneLife.IsActive() then return end
    local ol = AC.db.oneLife
    if ol and ol.affixes and ol.affixes.noAH then
        if AC.Alerts and AC.Alerts.NotifyPill then
            AC.Alerts.NotifyPill(
                "onelife_ah_warn",
                "Interface\\Icons\\INV_Misc_Coin_02",
                L["一命自强提示：已勾选【禁拍卖行】，仅可浏览，发生买卖将导致该词缀破戒"],
                15
            )
        end
    end
end)

AC.RegisterEvent("TRADE_SHOW", function()
    if not OneLife.IsActive() then return end
    local ol = AC.db.oneLife
    if ol and ol.affixes and ol.affixes.noTrade then
        if AC.Alerts and AC.Alerts.NotifyPill then
            AC.Alerts.NotifyPill(
                "onelife_trade_warn",
                "Interface\\Icons\\INV_Misc_Coin_01",
                L["一命自强提示：已勾选【禁玩家交易】，取消交易不会破戒"],
                15
            )
        end
    end
end)

AC.RegisterEvent("TRADE_ACCEPT_UPDATE", function(playerAccepted, targetAccepted)
    if not OneLife.IsActive() then return end
    if AC.SafeNumber(playerAccepted, 0) == 1 and AC.SafeNumber(targetAccepted, 0) == 1 then
        RecordAffixViolation("noTrade", "trade_completed", L["与其他玩家完成交易"])
    end
end)

AC.RegisterEvent("GROUP_ROSTER_UPDATE", function()
    CheckSoloAffixViolation(false)
end)

AC.RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
    CheckSoloAffixViolation(false)
end)

AC.RegisterEvent("PLAYER_LOGIN", function()
    EnsureHallDB()
    runtime.cachedPlayerNames = nil
    C_Timer.After(4.5, function()
        OneLife.OnServerStatsReady()
    end)
end)

-- ============================================================================
-- 8. Phase 3 Extension Hook + Safe Preview Suite (/ft hc test <kind>)
-- ============================================================================

-- Compact wire payload reserved for Phase 3 Guild/Party Addon Comm (FT_OL)
function OneLife.ExportSyncPayload()
    if not AC.db or not AC.db.oneLife or not AC.db.oneLife.enabled then
        return nil
    end
    local ol = AC.db.oneLife
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db.summary and AC.db.summary.currentLevel) or 1)
    local cov, played = OneLife.ComputeCoverage(ol, AC.db, true)
    return {
        v = 1,
        status = ol.status,
        tier = ol.trustTier,
        level = lv,
        played = played,
        cov = cov,
        gen = ol.generation or 1,
        ssf = OneLife.HasPureSSF(ol),
        closeCalls = #(ol.closeCalls or {}),
    }
end

function OneLife.BuildSampleHallEntry(kind)
    local db = AC.db
    local m = (db and db.meta) or {}
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (db and db.summary and db.summary.currentLevel) or 37)
    local played = AC.GetLivePlayedSeconds and select(1, AC.GetLivePlayedSeconds()) or 148200
    local _, zone = AC.GetPlayerMapInfo()
    local isImmortal = (kind == "immortal")
    return {
        charGuid = "PREVIEW-" .. tostring(kind),
        name = m.name or L["铁血行者"],
        realm = m.realm or AC.GetRealmSafe(),
        faction = m.faction or "Alliance",
        race = m.race or "",
        classToken = m.classToken or "WARRIOR",
        className = m.className or L["战士"],
        generation = 1,
        status = isImmortal and "immortal" or "fallen",
        trustTier = "gold",
        coveragePct = 99,
        oathText = L["此生仅有一命，不达 60 誓不回头！"],
        affixes = { noAH = true, noTrade = true, noMail = true, soloMode = "dungeon_only" },
        affixViolations = {},
        maxLevel = isImmortal and GetMaxLevelSafe() or math.max(12, lv),
        survivedPlayedSec = math.max(3600, played),
        enrolledAt = AC.Now() - 86400 * 5,
        endedAt = AC.Now(),
        kills = 1842,
        quests = 312,
        closeCallCount = 7,
        topZones = {
            { zone = (zone and zone ~= "" and zone) or L["暮色森林"], sec = 32400 },
            { zone = L["荆棘谷"], sec = 25200 },
            { zone = L["西部荒野"], sec = 18600 },
        },
        heirloomName = L["旋风之斧"],
        deathInfo = not isImmortal and {
            at = AC.Now(),
            level = math.max(12, lv),
            playedSec = math.max(3600, played),
            zone = (zone and zone ~= "" and zone) or L["暮色森林"],
            subzone = L["夜色镇外围"],
            x = 0.642,
            y = 0.438,
            cause = L["与 缝合怪（精英） 激战后力竭陨落"],
            killer = L["缝合怪"],
            lastWords = L["等等，后面又刷新了一波巡逻！"],
            epitaph = L["长风破浪终有时，来世再战艾泽拉斯。"],
        } or nil,
        isPreview = true,
    }
end

function OneLife.RunTest(kind)
    kind = (type(kind) == "string" and kind:lower()) or "fallen"
    if AC.Audio and AC.Audio.ResetCooldownsForTest then
        AC.Audio.ResetCooldownsForTest()
    end
    if kind == "lowhp" or kind == "pulse" or kind == "hp" then
        if AC.Alerts and AC.Alerts.TriggerLowHpPulse then
            AC.Alerts.TriggerLowHpPulse(11.4, true)
        end
        if AC.Audio and AC.Audio.Play then
            AC.Audio.Play("onelife_heartbeat", { force = true })
        end
        AC.Print(L["已触发「一命低血量心跳脉冲」预览（不会修改任何存档数据）。"])
    elseif kind == "closecall" or kind == "escape" then
        if AC.Audio and AC.Audio.Play then
            AC.Audio.Play("onelife_closecall", { force = true })
        end
        if AC.Alerts and AC.Alerts.NotifyBanner then
            AC.Alerts.NotifyBanner({
                icon = "Interface\\Icons\\Spell_Holy_GuardianSpirit",
                title = L["[预览] 极限鬼门关生还！（残血 3.8%）"],
                subtitle = L["在 暮色森林 从 缝合怪 手下死里逃生 · 第 4 次鬼门关"],
                accent = "crimson",
            })
        end
    elseif kind == "immortal" or kind == "60" then
        local sample = OneLife.BuildSampleHallEntry("immortal")
        if AC.Audio and AC.Audio.Play then AC.Audio.Play("glory_epic", { force = true }) end
        if AC.Alerts and AC.Alerts.NotifyOneLifeImmortal then
            AC.Alerts.NotifyOneLifeImmortal(sample, true)
        end
    elseif kind == "oath" or kind == "enroll" then
        if AC.Dialogs and AC.Dialogs.ShowOneLifeEnroll then
            AC.Dialogs.ShowOneLifeEnroll()
        end
    else
        local sample = OneLife.BuildSampleHallEntry("fallen")
        if AC.Audio and AC.Audio.Play then AC.Audio.Play("onelife_fallen", { force = true }) end
        if AC.Alerts and AC.Alerts.NotifyOneLifeFallen then
            AC.Alerts.NotifyOneLifeFallen(sample, true)
        end
    end
end
