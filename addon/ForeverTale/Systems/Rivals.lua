-- ForeverTale: Open-World Enemy-Faction PvP Rivals Ledger & Proximity Radar (AC.Rivals)
-- Zero CLEU, zero taint, zero idle OnUpdate.

local _, AC = ...
local L = AC.L

-- ============================================================================
-- 8. Enemy-Faction PvP Rivals Ledger & Proximity Radar (AC.Rivals — v1.2.4)
-- Tracks real enemy-faction players (zero CLEU, zero taint) + Full-Screen Alert!
-- ============================================================================

local Rivals = {}
AC.Rivals = Rivals

local lastEnemyPlayer = nil    -- { name, classToken, className, race, level, guild, seenAt }
local lastEnemyAttacker = nil  -- specifically targeting player or attacking in combat (60s window)
local lastDeadEnemy = nil      -- most recently witnessed dead enemy-faction player (15s window)
local recentEnemies = {}       -- [lowerKey] = info (30s rolling cache for instant victim lookup)
local lastKillLoggedKey = nil
local lastKillLoggedAt = 0

-- Note: NEVER place multi-byte UTF-8 chars inside Lua [...] character classes! Use non-greedy (.-).
local HONOR_KILL_PATTERNS = {
    "^(.-)死亡了，荣誉击杀",
    "^(.-)死亡，荣誉击杀",
    "^(.-)死亡.-荣誉击杀",
    "^(.-)阵亡.-荣誉击杀",
    "^(.+) dies, honorable kill",
}

local function CompileGlobalHonorPattern(gStr)
    if type(gStr) ~= "string" or gStr == "" then return nil end
    local pat = gStr
        :gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
        :gsub("%%%%%d+%%%$s", "(.-)")
        :gsub("%%%%%d+%%%$d", "%%d+")
        :gsub("%%%%s", "(.-)")
        :gsub("%%%%d", "%%d+")
    return "^" .. pat
end

for _, gName in ipairs({ "COMBATLOG_HONORGAIN", "COMBATLOG_HONORGAIN_NO_RANK", "COMBATLOG_HONORGAIN_EXHAUSTION1" }) do
    local compiled = CompileGlobalHonorPattern(_G[gName])
    if compiled then
        table.insert(HONOR_KILL_PATTERNS, 1, compiled)
    end
end

local function EnsureRivalsDB()
    if not AC.db then return nil end
    AC.db.rivals = AC.db.rivals or {}
    return AC.db.rivals
end

local function NormalizeRivalKey(name)
    if type(name) ~= "string" then return nil end
    local clean = name:match("^%s*(.-)%s*$")
    if not clean or clean == "" then return nil end
    -- Strip realm suffix if present for consistent lookup
    local base = clean:match("^([^%-]+)")
    if not base or base == "" then return nil end
    return base:lower(), base
end

local function IsPlayerPvPFlagged()
    if type(UnitIsPVP) == "function" and AC.SafeBool(AC.SafeCall(UnitIsPVP, "player")) == true then
        return true
    end
    if type(UnitIsPVPFreeForAll) == "function" and AC.SafeBool(AC.SafeCall(UnitIsPVPFreeForAll, "player")) == true then
        return true
    end
    return false
end

function Rivals.IsEnemyPlayerUnit(unit, allowUnflagged)
    if not unit or type(UnitExists) ~= "function" then return false end
    if AC.SafeBool(AC.SafeCall(UnitExists, unit)) ~= true then return false end
    if AC.SafeBool(AC.SafeCall(UnitIsPlayer, unit)) ~= true then return false end
    if type(UnitIsUnit) == "function" and AC.SafeBool(AC.SafeCall(UnitIsUnit, "player", unit)) == true then
        return false
    end

    if type(UnitCanAttack) == "function" and AC.SafeBool(AC.SafeCall(UnitCanAttack, "player", unit)) == true then
        return true
    end
    if AC.SafeBool(AC.SafeCall(UnitIsEnemy, "player", unit)) == true then
        return true
    end
    -- Opposite-faction unflagged fallback ONLY when explicitly requested (manual + Target / radar for already-known rivals)
    if allowUnflagged ~= false and type(UnitFactionGroup) == "function" then
        local myFac = AC.SafeString(AC.SafeCall(UnitFactionGroup, "player"), "")
        local uFac = AC.SafeString(AC.SafeCall(UnitFactionGroup, unit), "")
        if myFac ~= "" and uFac ~= "" and myFac ~= "Neutral" and uFac ~= "Neutral" and myFac ~= uFac then
            return true
        end
    end
    return false
end

local function ReadEnemyPlayerUnit(unit, allowUnflagged)
    if not Rivals.IsEnemyPlayerUnit(unit, allowUnflagged) then return nil end

    local fullNm = AC.GetUnitFullNameSafe and select(1, AC.GetUnitFullNameSafe(unit)) or ""
    local name = (fullNm ~= "" and fullNm) or AC.SafeString(AC.SafeCall(UnitName, unit), "")
    if name == "" or name == "Unknown" or name == "未知目标" then return nil end
    local clsLoc, clsTok = AC.SafeCall(UnitClass, unit)
    local raceLoc = AC.SafeCall(UnitRace, unit)
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, unit), 0)
    local guild = type(GetGuildInfo) == "function" and AC.SafeString(AC.SafeCall(GetGuildInfo, unit), "") or ""
    local targetingMe = (type(UnitIsUnit) == "function") and (AC.SafeBool(AC.SafeCall(UnitIsUnit, unit .. "target", "player")) == true)
    local inCombat = (type(UnitAffectingCombat) == "function") and (AC.SafeBool(AC.SafeCall(UnitAffectingCombat, unit)) == true)
    local canAttack = (type(UnitCanAttack) == "function") and (AC.SafeBool(AC.SafeCall(UnitCanAttack, "player", unit)) == true)
    local isDead = (type(UnitIsDeadOrGhost) == "function") and (AC.SafeBool(AC.SafeCall(UnitIsDeadOrGhost, unit)) == true)
    if not isDead and type(UnitHealth) == "function" then
        local hp = AC.SafeNumber(AC.SafeCall(UnitHealth, unit), 1)
        local maxHp = type(UnitHealthMax) == "function" and AC.SafeNumber(AC.SafeCall(UnitHealthMax, unit), 1) or 1
        if maxHp > 0 and hp <= 0 then isDead = true end
    end
    return {
        name = name,
        guid = AC.SafeString(AC.SafeCall(UnitGUID, unit), ""),
        classToken = AC.SafeString(clsTok, ""),
        className = AC.SafeString(clsLoc, ""),
        race = AC.SafeString(raceLoc, ""),
        level = lv,
        guild = guild,
        targetingMe = targetingMe,
        inCombat = inCombat,
        canAttack = canAttack,
        isDead = isDead,
        seenAt = AC.Now(),
    }
end

local function CacheRecentEnemy(info)
    if not info or not info.name then return end
    local key = NormalizeRivalKey(info.name)
    if not key then return end
    local prev = recentEnemies[key]
    if prev then
        -- Preserve non-empty fields if unit becomes dead/out-of-range
        if info.classToken == "" and prev.classToken ~= "" then info.classToken = prev.classToken end
        if info.className == "" and prev.className ~= "" then info.className = prev.className end
        if info.race == "" and prev.race ~= "" then info.race = prev.race end
        if (info.level or 0) <= 0 and (prev.level or 0) > 0 then info.level = prev.level end
        if info.guild == "" and prev.guild ~= "" then info.guild = prev.guild end
    end
    recentEnemies[key] = info
    if info.isDead then
        lastDeadEnemy = info
    end
    -- Prune entries older than 45s
    local now = AC.Now()
    for k, v in pairs(recentEnemies) do
        if (now - (v.seenAt or 0)) > 45 then
            recentEnemies[k] = nil
        end
    end
end

function Rivals.ResolveRecentVictim(hintName)
    local now = AC.Now()
    local hintKey = hintName and NormalizeRivalKey(hintName) or nil
    local probeUnits = { "target", "mouseover", "focus", "targettarget", "party1target", "party2target", "party3target", "party4target" }
    for i = 1, 20 do
        local tok = "nameplate" .. tostring(i)
        if type(UnitExists) == "function" and AC.SafeBool(AC.SafeCall(UnitExists, tok)) == true then
            table.insert(probeUnits, tok)
        end
    end

    if hintKey then
        for _, u in ipairs(probeUnits) do
            local info = ReadEnemyPlayerUnit(u, true)
            if info and NormalizeRivalKey(info.name) == hintKey then
                CacheRecentEnemy(info)
                return info
            end
        end
        if lastDeadEnemy and NormalizeRivalKey(lastDeadEnemy.name) == hintKey and (now - (lastDeadEnemy.seenAt or 0)) <= 30 then
            return lastDeadEnemy
        end
        local cached = recentEnemies[hintKey]
        if cached and (now - (cached.seenAt or 0)) <= 45 then
            return cached
        end
        if lastEnemyAttacker and NormalizeRivalKey(lastEnemyAttacker.name) == hintKey and (now - (lastEnemyAttacker.seenAt or 0)) <= 45 then
            return lastEnemyAttacker
        end
        if lastEnemyPlayer and NormalizeRivalKey(lastEnemyPlayer.name) == hintKey and (now - (lastEnemyPlayer.seenAt or 0)) <= 45 then
            return lastEnemyPlayer
        end
        return nil
    end

    -- No victim name in chat (e.g. WoW 1.60.1 COMBATLOG_HONORAWARD "你获得了10点荣誉值。") ->
    -- Priority 1: Live dead enemy player on target / mouseover / focus / nameplate
    for _, u in ipairs(probeUnits) do
        local info = ReadEnemyPlayerUnit(u, true)
        if info and info.isDead then
            CacheRecentEnemy(info)
            return info
        end
    end
    -- Priority 2: Recently observed dying enemy player (captured via UNIT_HEALTH <= 15s ago)
    if lastDeadEnemy and (now - (lastDeadEnemy.seenAt or 0)) <= 15 then
        return lastDeadEnemy
    end
    -- Priority 3: Active enemy attacker / combat target (<= 20s ago)
    if lastEnemyAttacker and (now - (lastEnemyAttacker.seenAt or 0)) <= 20 then
        return lastEnemyAttacker
    end
    -- Priority 4: Recently targeted enemy player (<= 12s ago, e.g. quick ambush / burst kill)
    if lastEnemyPlayer and (now - (lastEnemyPlayer.seenAt or 0)) <= 12 then
        return lastEnemyPlayer
    end
    return nil
end

local function ScanNearbyEnemyPlayers(strictAttackable)
    local units = { "target", "targettarget", "focus", "mouseover", "party1target", "party2target", "party3target", "party4target" }
    local seenUnit = {}
    if C_NamePlate and type(C_NamePlate.GetNamePlates) == "function" then
        local ok, plates = pcall(C_NamePlate.GetNamePlates)
        if ok and type(plates) == "table" then
            for i = 1, #plates do
                local tok = plates[i] and plates[i].namePlateUnitToken
                if type(tok) == "string" and tok ~= "" and not seenUnit[tok] then
                    seenUnit[tok] = true
                    table.insert(units, tok)
                end
            end
        end
    end
    for i = 1, 20 do
        local tok = "nameplate" .. tostring(i)
        if not seenUnit[tok] and type(UnitExists) == "function" and AC.SafeBool(AC.SafeCall(UnitExists, tok)) == true then
            seenUnit[tok] = true
            table.insert(units, tok)
        end
    end

    local targetingBest, targetSlotBest, combatBest = nil, nil, nil
    for i = 1, #units do
        local u = units[i]
        local info = ReadEnemyPlayerUnit(u, not strictAttackable)
        if info then
            if info.targetingMe and info.canAttack and not targetingBest then
                targetingBest = info
            end
            if (u == "target" or u == "targettarget") and info.canAttack and info.inCombat and not targetSlotBest then
                targetSlotBest = info
            end
            if info.inCombat and info.canAttack and not combatBest then
                combatBest = info
            end
        end
    end
    return targetingBest, targetSlotBest, combatBest
end

function Rivals.InspectUnit(unit)
    local info = ReadEnemyPlayerUnit(unit, true)
    if not info then return nil end

    CacheRecentEnemy(info)
    lastEnemyPlayer = info
    local playerInCombat = (type(UnitAffectingCombat) == "function") and (AC.SafeBool(AC.SafeCall(UnitAffectingCombat, "player")) == true)
    if info.canAttack and (info.targetingMe or (playerInCombat and info.inCombat)) then
        lastEnemyAttacker = info
    end

    local rdb = EnsureRivalsDB()
    if not rdb then return info end

    local key = NormalizeRivalKey(info.name)
    local rec = key and rdb[key] or nil
    -- Full-screen crimson proximity alert fires ONLY in Open World AND ONLY for true rivals (killed you or manual watchlist)!
    if rec and ((rec.deaths or 0) > 0 or rec.manual == true) then
        if info.classToken ~= "" then rec.classToken = info.classToken end
        if info.className ~= "" then rec.className = info.className end
        if info.race ~= "" then rec.race = info.race end
        if info.level > 0 then rec.level = info.level end
        if info.guild ~= "" then rec.guild = info.guild end
        local _, zone = AC.GetPlayerMapInfo()
        rec.lastSeenAt = AC.Now()
        rec.lastZone = zone or rec.lastZone or L["艾泽拉斯"]

        local inOpenWorld = (not AC.IsInOpenWorld) or AC.IsInOpenWorld()
        if inOpenWorld and AC.Alerts and AC.Alerts.TriggerRivalAlert then
            AC.Alerts.TriggerRivalAlert(rec, false)
        end
    end
    return info
end

function Rivals.OnCombatEnter()
    if AC.IsInOpenWorld and not AC.IsInOpenWorld() then return end
    if not IsPlayerPvPFlagged() then return end
    local targetingBest, targetSlotBest, combatBest = ScanNearbyEnemyPlayers(true)
    local picked = targetingBest or targetSlotBest or combatBest
    if picked and picked.canAttack then
        CacheRecentEnemy(picked)
        lastEnemyAttacker = picked
    end
end

-- A nearby player is at most a hint. Only a killing blow in this death's
-- recap, or an explicit correction by the player, changes the rival score.
local function RefreshDeaths()
    AC.MarkDirty("zone", "meta", "pvp", "profile", "stamps")
    if AC.RefreshUI then AC.RefreshUI() end
end

local function SetKiller(row, name)
    if rawget(row, "t") then
        row.k = name ~= "" and name or nil
        row.killerName = nil
    else
        row.killerName = name
    end
end

local function StampChange(row)
    row.rivalUpdatedAt = math.max(AC.Now(), (row.rivalUpdatedAt or 0) + 1)
end

local function OwnsDeath(charKey, row)
    if not charKey or charKey ~= AC.charKey or not AC.db or not row or row.inInstance then return false end
    for _, d in ipairs(AC.db.deathRecords or {}) do
        if row == d then return true end
    end
    return false
end

function Rivals.GetWorldDeaths(charKey)
    local db = AC.Analytics.GetCharacterDB(charKey)
    local records, result = db and db.deathRecords or {}, {}
    for i = #records, 1, -1 do
        local row = records[i]
        if not row.inInstance then result[#result + 1] = row end
    end
    return result
end

local function SubtractDeath(row)
    local key = row.rivalKey
    local rdb = EnsureRivalsDB()
    local rec = key and not row.rivalRemoved and rdb[key]
    if not rec then return end
    rec.deaths = math.max(0, (rec.deaths or 0) - 1)
    if rec.deaths == 0 and (rec.kills or 0) == 0 and not rec.manual and (rec.note or "") == "" then
        rdb[key] = nil
    end
end

local function AssignDeath(row, name, source, enemy)
    local key, clean = NormalizeRivalKey(name)
    if not key or clean == UNKNOWNOBJECT or key == "unknown" or clean == "未知目标" or clean == "未知敌人"
        or clean == L["环境 / 未知敌人"] or name:find("[|%c]") or #name > 160 then return false end
    if source == "manual" and key == NormalizeRivalKey(AC.GetUnitFullNameSafe("player")) then return false end
    if row.rivalKey == key and not row.rivalRemoved and row.rivalSource == source then return true end
    local rdb = EnsureRivalsDB()
    if source == "manual" and row.rivalSource ~= "manual" then
        row.rivalOriginalSource = row.rivalSource
        row.rivalOriginalKiller = row.killerName ~= "" and row.killerName or nil
    end
    SubtractDeath(row)
    local ts = row.diedAt or AC.Now()
    local rec = rdb[key] or {
        name = clean, kills = 0, deaths = 0, manual = false, note = "",
        classToken = "", className = "", race = "", guild = "", level = 0,
    }
    rdb[key] = rec
    rec.deaths = (rec.deaths or 0) + 1
    rec.firstSeenAt = math.min(rec.firstSeenAt or ts, ts)
    if ts >= (rec.lastSeenAt or 0) then
        rec.lastSeenAt, rec.lastZone = ts, row.zone
    end
    if enemy then
        for _, k in ipairs({ "className", "classToken", "guild", "race" }) do
            if enemy[k] and enemy[k] ~= "" then rec[k] = enemy[k] end
        end
        if (enemy.level or 0) > 0 then rec.level = enemy.level end
    end
    SetKiller(row, clean)
    row.rivalKey, row.rivalSource, row.rivalRemoved = key, source, nil
    StampChange(row)
    if source == "player" and not AC.GetSetting("quietMode") then
        AC.Print(string.format(L["死亡回顾确认对手为 %s，已记入恩怨录（%d 胜 %d 负）。"],
            clean, rec.kills or 0, rec.deaths))
    end
    RefreshDeaths()
    return true
end

function Rivals.ConfirmDeath(charKey, row, name)
    if not OwnsDeath(charKey, row) or row.rivalSource == "other" or row.rivalSource == "player" then return false end
    return AssignDeath(row, name, "manual")
end

function Rivals.UndoDeath(charKey, row)
    if not OwnsDeath(charKey, row) or row.rivalSource ~= "manual" then return false end
    SubtractDeath(row)
    SetKiller(row, row.rivalOriginalKiller or "")
    row.rivalSource = row.rivalOriginalSource
    row.rivalOriginalSource, row.rivalOriginalKiller, row.rivalKey, row.rivalRemoved = nil, nil, nil, nil
    StampChange(row)
    RefreshDeaths()
    return true
end

local lastRecapKey
local function ReadKillingBlow(stamp, playerGUID)
    local read = C_DeathRecap and C_DeathRecap.GetRecapEvents or DeathRecap_GetEvents
    local events = AC.Readable(AC.SafeCall(read))
    if type(DeathRecap_GetEvents) == "function" and read ~= DeathRecap_GetEvents
        and (events == nil or (type(events) == "table" and not next(events))) then
        events = AC.Readable(AC.SafeCall(DeathRecap_GetEvents))
    end
    if type(events) ~= "table" then return end
    local latest, latestAt, duplicate = nil, nil, false
    for _, event in ipairs(events) do
        if AC.IsSafeValue(event) and type(event) == "table" then
            local at = AC.SafeNumber(event.timestamp, 0)
            local kind = AC.SafeString(event.event, "")
            local dest = AC.SafeString(event.destGUID, "")
            local damage = AC.ReadCounter(event.amount)
            -- A zero overkill is an exact lethal hit. A previous recap can
            -- remain visible briefly after a second PLAYER_DEAD notification.
            if at > 0 and at >= stamp - 4 and at < stamp + 1 and AC.ReadCounter(event.overkill)
                and AC.IsSafeValue(event.destGUID) and AC.IsSafeValue(event.event)
                and (kind:match("_DAMAGE$") or (kind == "" and damage and damage > 0))
                and (dest == "" or dest == playerGUID) and (not latestAt or at >= latestAt) then
                duplicate = latestAt == at
                latest, latestAt = event, at
            end
        end
    end
    if not latest or duplicate then return end
    local guid = AC.SafeString(latest.sourceGUID, "")
    local signature = tostring(latestAt) .. "/" .. guid .. "/" .. tostring(AC.ReadCounter(latest.amount) or "")
    if lastRecapKey == signature then return end
    local flags = AC.ReadCounter(latest.sourceFlags)
    local hostile = flags and math.floor(flags / 64) % 2 == 1 -- COMBATLOG_OBJECT_REACTION_HOSTILE
    if AC.SafeString(latest.event, "") == "ENVIRONMENTAL_DAMAGE" then
        return "other", signature
    end
    if guid:match("^Creature%-") or guid:match("^Pet%-") or guid:match("^Vehicle%-") then
        -- A controlled unit's name is never the name of its owner.
        if hostile and math.floor(flags / 256) % 2 == 1 then return "anonymous", signature end
        if guid:match("^Creature%-") and flags and math.floor(flags / 512) % 2 == 1 then
            return "other", signature
        end
        return
    end
    if not guid:match("^Player%-") or guid == playerGUID or not hostile then return end
    local name, info = AC.SafeString(latest.sourceName, ""), nil
    for _, seen in pairs(recentEnemies) do
        if seen.guid == guid and math.abs(AC.Now() - seen.seenAt) <= 45 then
            info, name = seen, seen.name
            break
        end
    end
    if not info then
        local className, token, race, _, _, given = AC.SafeCall(GetPlayerInfoByGUID, guid)
        info = { className = AC.SafeString(className), classToken = AC.SafeString(token), race = AC.SafeString(race) }
        if name == "" then name = AC.SafeString(given) end
    end
    if name == "" or name == UNKNOWNOBJECT or name == "Unknown" or name == "未知目标" then
        return "anonymous", signature
    end
    return "player", signature, name, info
end

function Rivals.OnPlayerDead(row)
    if not AC.db or not row or row.inInstance or row.rivalSource or row.rivalUpdatedAt then return end
    local db, now = AC.db, AC.Now()
    local stamp = AC.ReadCounter(AC.SafeCall(GetServerTime)) or now
    local guid = AC.SafeString(AC.SafeCall(UnitGUID, "player"), AC.charKey)
    row.rivalSource = "unknown"
    local seen = lastEnemyAttacker
    if seen and seen.targetingMe and seen.inCombat and seen.canAttack and now - seen.seenAt <= 12 then
        row.rivalHint = seen.name
    end
    lastEnemyAttacker = nil
    local delays, attempt = { 0.25, 0.8, 1.5 }, 0
    local function resolve()
        if AC.db ~= db or db.deathRecords[#db.deathRecords] ~= row or row.rivalUpdatedAt then return end
        local ok, kind, signature, name, info = pcall(ReadKillingBlow, stamp, guid)
        if ok and kind then
            if kind == "player" and AssignDeath(row, name, kind, info) then
                lastRecapKey = signature
                return
            end
            row.rivalSource = kind == "other" and "other" or "anonymous"
            if kind == "other" then row.rivalHint = nil end
        end
        attempt = attempt + 1
        if row.rivalSource ~= "other" and delays[attempt] and C_Timer and C_Timer.After then
            C_Timer.After(delays[attempt], resolve)
        else
            if ok and signature then lastRecapKey = signature end
            StampChange(row)
        end
        if attempt == 1 or row.rivalUpdatedAt then RefreshDeaths() end
    end
    resolve()
end

function Rivals.RecordWorldKill(victimName, resolvedInfo)
    if AC.IsInOpenWorld and not AC.IsInOpenWorld() then return false end
    local matchInfo = resolvedInfo or Rivals.ResolveRecentVictim(victimName)
    local finalName = (victimName and victimName ~= "") and victimName or (matchInfo and matchInfo.name) or nil
    if not finalName or finalName == "" then return false end

    local rdb = EnsureRivalsDB()
    if not rdb then return false end
    local key, cleanName = NormalizeRivalKey(finalName)
    if not key then return false end

    local now = AC.Now()
    -- 2-second dedup guard so chat + api_delta never double-count the same kill in Rivals!
    if lastKillLoggedKey == key and (now - lastKillLoggedAt) <= 2 then
        return true
    end
    lastKillLoggedKey = key
    lastKillLoggedAt = now

    local _, zone = AC.GetPlayerMapInfo()
    local rec = rdb[key]
    local wasExistingNemesis = (rec ~= nil) and ((rec.deaths or 0) > 0 or rec.manual == true)
    if not rec then
        rec = {
            name = cleanName,
            classToken = (matchInfo and matchInfo.classToken) or "",
            className = (matchInfo and matchInfo.className) or "",
            race = (matchInfo and matchInfo.race) or "",
            level = (matchInfo and matchInfo.level) or 0,
            guild = (matchInfo and matchInfo.guild) or "",
            kills = 0,
            deaths = 0,
            firstSeenAt = now,
            lastSeenAt = now,
            lastZone = zone or L["艾泽拉斯"],
            note = "",
            manual = false,
        }
        rdb[key] = rec
    elseif matchInfo then
        if matchInfo.classToken and matchInfo.classToken ~= "" then rec.classToken = matchInfo.classToken end
        if matchInfo.className and matchInfo.className ~= "" then rec.className = matchInfo.className end
        if matchInfo.race and matchInfo.race ~= "" then rec.race = matchInfo.race end
        if matchInfo.level and matchInfo.level > 0 then rec.level = matchInfo.level end
        if matchInfo.guild and matchInfo.guild ~= "" then rec.guild = matchInfo.guild end
    end

    local isOpenWorld = (not AC.IsInOpenWorld) or AC.IsInOpenWorld()
    local priorWorldKills = (rec.kills or 0) - (rec.bgKills or 0)

    rec.kills = (rec.kills or 0) + 1
    AC.MarkDirty("pvp", "profile", "meta")
    if not isOpenWorld then
        rec.bgKills = (rec.bgKills or 0) + 1
    end
    rec.lastSeenAt = now
    rec.lastZone = zone or rec.lastZone

    local isFirstWorldKill = isOpenWorld and (priorWorldKills <= 0)
    local revengeMs = nil
    if wasExistingNemesis then
        revengeMs = AC.AddMilestone("nemesis_revenge", string.format(L["狭路雪耻：反杀宿敌 %s"], cleanName), {
            rival = cleanName,
            kills = rec.kills,
            deaths = rec.deaths,
            openWorld = isOpenWorld,
        }, false)
        if AC.Alerts then
            AC.Alerts.NotifyBanner({
                icon = "Interface\\Icons\\INV_Sword_04",
                title = L["★ 狭路相逢终雪耻！"],
                subtitle = string.format(L["在%s反杀宿敌「%s」 · 当前战绩 %d胜 %d负"], zone or L["艾泽拉斯"], cleanName, rec.kills, rec.deaths),
                accent = "gold",
                allowNote = true,
                allowPoster = true,
            })
            if AC.Alerts.BroadcastToGuild then
                AC.Alerts.BroadcastToGuild(string.format(
                    L["[ForeverTale] 狭路相逢终雪耻！在%s反杀宿敌「%s」（战绩 %d胜 %d负）！"],
                    zone or L["艾泽拉斯"], cleanName, rec.kills, rec.deaths
                ), false)
            end
        end
    else
        local clsSuffix = (rec.className and rec.className ~= "") and (" (" .. rec.className .. ")") or ""
        AC.Print(string.format(L["江湖交手已记入恩怨录：击败敌对玩家 |cFF4ADE80%s%s|r（当前 %d胜 %d负）"],
            rec.name, clsSuffix, rec.kills, rec.deaths or 0))
    end

    -- Open-world PvP auto-screenshot (strictly excludes battlegrounds/arenas/instances)
    if isOpenWorld and AC.TryAutoScreenshot then
        local shot = false
        if wasExistingNemesis then
            shot = AC.TryAutoScreenshot("pvp_revenge", {
                label = string.format(L["野外复仇反杀：%s"], cleanName),
                milestone = revengeMs,
            })
        end
        if (not shot) and isFirstWorldKill then
            AC.TryAutoScreenshot("pvp_first_kill", {
                label = string.format(L["野外首次击败：%s"], cleanName),
                milestone = revengeMs,
            })
        end
    end
    if AC.RefreshUI then AC.RefreshUI() end
    return true
end

function Rivals.OnHonorGain(msg)
    if not AC.IsSafeValue(msg) or type(msg) ~= "string" then return false end
    if AC.IsInOpenWorld and not AC.IsInOpenWorld() then return false end

    local victimName, honor = nil, 0
    if AC.PvP and AC.PvP.ParseHonorMessage then
        victimName, honor = AC.PvP.ParseHonorMessage(msg)
    end
    if not victimName or victimName == "" then
        for i = 1, #HONOR_KILL_PATTERNS do
            victimName = msg:match(HONOR_KILL_PATTERNS[i])
            if victimName and victimName ~= "" then break end
        end
    end
    -- Even when WoW 1.60.1 emits COMBATLOG_HONORAWARD ("你获得了10点荣誉值。") without a name,
    -- resolve the dying/recently fought enemy player from target/nameplates/recent cache!
    if (not victimName or victimName == "") and (honor or 0) <= 0 then
        if not msg:find("荣誉", 1, true) and not msg:lower():find("honor", 1, true) then
            return false
        end
    end
    return Rivals.RecordWorldKill(victimName, nil)
end

function Rivals.PrintDebugStatus()
    local deaths = Rivals.GetWorldDeaths(AC.charKey)
    local named, anonymous, unknown = 0, 0, 0
    for _, row in ipairs(deaths) do
        if row.rivalSource == "anonymous" then anonymous = anonymous + 1
        elseif row.rivalKey and not row.rivalRemoved then named = named + 1
        elseif not row.rivalSource or row.rivalSource == "unknown" then unknown = unknown + 1 end
    end
    AC.Print(string.format(L["非副本阵亡 %d 次 · 已记入恩怨录 %d · 玩家姓名未知 %d · 原因未核实 %d"],
        #deaths, named, anonymous, unknown))
    local tName = type(UnitName) == "function" and AC.SafeString(AC.SafeCall(UnitName, "target"), "--") or "--"
    local tIsPlr = type(UnitIsPlayer) == "function" and tostring(AC.SafeBool(AC.SafeCall(UnitIsPlayer, "target"))) or "nil"
    local tIsEn = type(UnitIsEnemy) == "function" and tostring(AC.SafeBool(AC.SafeCall(UnitIsEnemy, "player", "target"))) or "nil"
    local tFac = type(UnitFactionGroup) == "function" and AC.SafeString(AC.SafeCall(UnitFactionGroup, "target"), "--") or "--"
    local myFac = type(UnitFactionGroup) == "function" and AC.SafeString(AC.SafeCall(UnitFactionGroup, "player"), "--") or "--"
    local atk = lastEnemyAttacker and (lastEnemyAttacker.name .. " (" .. tostring(AC.Now() - (lastEnemyAttacker.seenAt or 0)) .. "s)") or "none"
    local seen = lastEnemyPlayer and (lastEnemyPlayer.name .. " (" .. tostring(AC.Now() - (lastEnemyPlayer.seenAt or 0)) .. "s)") or "none"
    AC.Print(string.format("Rivals status | target=%s isPlayer=%s isEnemy=%s fac=%s/%s | lastAtk=%s | lastSeen=%s",
        tName, tIsPlr, tIsEn, tFac, myFac, atk, seen))
end

function Rivals.AddManual(nameArg, noteArg)
    local rdb = EnsureRivalsDB()
    if not rdb then return false end

    local targetInfo = ReadEnemyPlayerUnit("target", true)
    local rawName = (nameArg and nameArg ~= "") and nameArg or (targetInfo and targetInfo.name) or nil
    if not rawName or rawName == "" then
        AC.Print(L["请先选中一名敌对阵营玩家，或输入 |cFFFFD100/ft rival <玩家名> [备注]|r"])
        return false
    end

    local key, cleanName = NormalizeRivalKey(rawName)
    if not key then return false end
    local _, zone = AC.GetPlayerMapInfo()
    local now = AC.Now()

    local rec = rdb[key]
    if not rec then
        rec = {
            name = cleanName,
            classToken = (targetInfo and targetInfo.name == cleanName and targetInfo.classToken) or "",
            className = (targetInfo and targetInfo.name == cleanName and targetInfo.className) or "",
            race = (targetInfo and targetInfo.name == cleanName and targetInfo.race) or "",
            level = (targetInfo and targetInfo.name == cleanName and targetInfo.level) or 0,
            guild = (targetInfo and targetInfo.name == cleanName and targetInfo.guild) or "",
            kills = 0,
            deaths = 0,
            firstSeenAt = now,
            lastSeenAt = now,
            lastZone = zone or L["艾泽拉斯"],
            note = noteArg or "",
            manual = true,
        }
        rdb[key] = rec
    else
        rec.manual = true
        rec.lastSeenAt = now
        if noteArg and noteArg ~= "" then rec.note = noteArg end
        if targetInfo and targetInfo.name == cleanName then
            if targetInfo.classToken ~= "" then rec.classToken = targetInfo.classToken end
            if targetInfo.className ~= "" then rec.className = targetInfo.className end
            if targetInfo.level > 0 then rec.level = targetInfo.level end
            if targetInfo.guild ~= "" then rec.guild = targetInfo.guild end
        end
    end

    AC.MarkDirty("pvp", "profile", "meta")
    AC.Print(string.format(L["已将 |cFFF87171%s|r 收入江湖恩怨录，下次出现在附近将全屏高亮预警！"], rec.name))
    if AC.RefreshUI then AC.RefreshUI() end
    return true
end

function Rivals.Remove(nameArg)
    local rdb = EnsureRivalsDB()
    if not rdb then return false end
    local key, cleanName = NormalizeRivalKey(nameArg)
    if key and rdb[key] then
        rdb[key] = nil
        for _, row in ipairs(AC.db.deathRecords or {}) do
            if row.rivalKey == key and not row.rivalRemoved then
                row.rivalRemoved = true
                StampChange(row)
            end
        end
        AC.MarkDirty("pvp", "profile", "meta")
        AC.Print(string.format(L["已从江湖恩怨录移除：%s"], cleanName))
        if AC.RefreshUI then AC.RefreshUI() end
        return true
    end
    return false
end

function Rivals.GetList(charKey)
    local db = select(1, AC.Analytics.GetCharacterDB(charKey))
    local rdb = (db and db.rivals) or {}
    local list = {}
    local avengedCount = 0
    for _, rec in pairs(rdb) do
        table.insert(list, rec)
        if (rec.kills or 0) > 0 then
            avengedCount = avengedCount + 1
        end
    end
    table.sort(list, function(a, b)
        local aPend = ((a.deaths or 0) > 0 and (a.kills or 0) == 0)
        local bPend = ((b.deaths or 0) > 0 and (b.kills or 0) == 0)
        if aPend ~= bPend then return aPend end
        if (a.deaths or 0) ~= (b.deaths or 0) then return (a.deaths or 0) > (b.deaths or 0) end
        return (a.lastSeenAt or 0) > (b.lastSeenAt or 0)
    end)
    return list, avengedCount
end

-- Zero-CLEU PvP Rival Proximity & Combat Hooks
AC.RegisterEvent("NAME_PLATE_UNIT_ADDED", function(unit)
    Rivals.InspectUnit(unit)
end)
AC.RegisterEvent("UPDATE_MOUSEOVER_UNIT", function()
    Rivals.InspectUnit("mouseover")
end)
AC.RegisterEvent("PLAYER_TARGET_CHANGED", function()
    Rivals.InspectUnit("target")
end)
AC.RegisterEvent("UNIT_TARGET", function(unit)
    if type(unit) ~= "string" or unit == "player" then return end
    if unit == "target" or unit == "mouseover" or unit == "focus" or unit:sub(1, 9) == "nameplate" or unit:sub(1, 5) == "party" then
        Rivals.InspectUnit(unit)
    end
end)
AC.RegisterEvent("UNIT_HEALTH", function(unit)
    if unit ~= "target" and unit ~= "focus" and unit ~= "mouseover" then return end
    if type(UnitIsPlayer) == "function" and AC.SafeBool(AC.SafeCall(UnitIsPlayer, unit)) == true then
        local info = ReadEnemyPlayerUnit(unit, true)
        if info then
            CacheRecentEnemy(info)
            if info.isDead then
                lastDeadEnemy = info
            end
        end
    end
end)
AC.RegisterEvent("PLAYER_REGEN_DISABLED", function()
    Rivals.OnCombatEnter()
end)
AC.RegisterEvent("CHAT_MSG_COMBAT_HONOR_GAIN", function(msg)
    Rivals.OnHonorGain(msg)
end)
