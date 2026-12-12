-- ForeverTale: Real-Time Context Scene Tracker (5-Man Dungeon / Raid / Battleground / Flight Taxi)
-- 100% zero CLEU, zero taint, zero idle OnUpdate. Event-driven + throttled scoreboard/lockout refresh.

local _, AC = ...
local L = AC.L

local LiveScene = {}
AC.LiveScene = LiveScene

local activeRun = nil          -- Live dungeon / raid / pvp run telemetry
local suspendedRun = nil       -- Preserved dungeon / raid run during corpse-run (ghost) or brief exit
local lastCompletedRun = nil   -- Most recent completed run
local demoMode = nil           -- nil | "party" | "raid" | "pvp" | "taxi"
local lastBgReqAt = 0
local lastRaidInfoReqAt = 0
local lastBossDedupName = nil
local lastBossDedupAt = 0

local CORPSE_RUN_GRACE_SEC = 600 -- 10 min grace when dead/ghost running back to dungeon/raid
local BRIEF_EXIT_GRACE_SEC = 180 -- 3 min grace when stepping outside alive (repair/summon/sell)
local INSTANCE_CAP_HOUR = 5      -- Classic / Forever 5 new instances per rolling hour (account-wide)
local INSTANCE_CAP_DAY = 30      -- Classic Era 30 new instances per rolling 24 hours (account-wide)

local function RecordAccountInstanceEntry(instName, now)
    ForeverTaleDB = ForeverTaleDB or {}
    ForeverTaleDB.instanceEntries = ForeverTaleDB.instanceEntries or {}
    local list = ForeverTaleDB.instanceEntries
    local cutoff = (now or AC.Now()) - 86400
    for i = #list, 1, -1 do
        local t = tonumber(list[i] and list[i].t) or 0
        if t <= cutoff then
            table.remove(list, i)
        end
    end
    table.insert(list, {
        t = now or AC.Now(),
        name = (instName and instName ~= "") and instName or L["地下城"],
        char = (AC.db and AC.db.meta and AC.db.meta.name) or "",
    })
end

function LiveScene.GetInstanceWindow(now)
    now = now or AC.Now()
    local list = (ForeverTaleDB and type(ForeverTaleDB.instanceEntries) == "table") and ForeverTaleDB.instanceEntries or {}
    local hourTimes, dayTimes, recent = {}, {}, {}
    for i = 1, #list do
        local e = list[i]
        local t = tonumber(e and e.t) or 0
        if t > 0 and t <= now and t > (now - 86400) then
            table.insert(dayTimes, t)
            if t > (now - 3600) then
                table.insert(hourTimes, t)
                table.insert(recent, e)
            end
        end
    end
    table.sort(hourTimes)
    table.sort(dayTimes)
    local inHour = #hourTimes
    local inDay = #dayTimes
    local waitSec = 0
    if inHour >= INSTANCE_CAP_HOUR then
        waitSec = math.max(waitSec, (hourTimes[inHour - INSTANCE_CAP_HOUR + 1] + 3600) - now)
    end
    if inDay >= INSTANCE_CAP_DAY then
        waitSec = math.max(waitSec, (dayTimes[inDay - INSTANCE_CAP_DAY + 1] + 86400) - now)
    end
    local nextFreeSec = (inHour > 0) and math.max(0, (hourTimes[1] + 3600) - now) or 0
    return {
        inHour = inHour,
        maxHour = INSTANCE_CAP_HOUR,
        inDay = inDay,
        maxDay = INSTANCE_CAP_DAY,
        waitSec = math.max(0, math.floor(waitSec)),
        nextFreeSec = math.floor(nextFreeSec),
        isLocked = (waitSec > 0),
        isWarning = (inHour >= INSTANCE_CAP_HOUR - 1),
        recent = recent,
    }
end

local function IsPlayerDeadOrGhostSafe()
    if type(UnitIsDeadOrGhost) == "function" and AC.SafeBool(AC.SafeCall(UnitIsDeadOrGhost, "player")) == true then
        return true
    end
    if type(UnitIsGhost) == "function" and AC.SafeBool(AC.SafeCall(UnitIsGhost, "player")) == true then
        return true
    end
    if type(UnitIsDead) == "function" and AC.SafeBool(AC.SafeCall(UnitIsDead, "player")) == true then
        return true
    end
    return false
end

local function IsSameInstanceRun(run, kind, mapId, name)
    if not run or run.kind ~= kind then return false end
    if mapId and mapId > 0 and run.mapId and run.mapId > 0 then
        return run.mapId == mapId
    end
    return name ~= "" and run.name == name
end

local function SaveRunSnapshotToCharDB()
    if not AC.charDB then return end
    local r = activeRun or suspendedRun
    if r and (r.kind == "party" or r.kind == "raid") then
        r.savedAt = AC.Now()
        AC.charDB.liveSceneRun = r
    else
        AC.charDB.liveSceneRun = nil
    end
end

local function ClearPersistedRun()
    if AC.charDB then
        AC.charDB.liveSceneRun = nil
    end
end

local function FormatCompactNum(n)
    n = math.floor(tonumber(n) or 0)
    local absN = math.abs(n)
    local sign = n < 0 and "-" or ""
    if absN >= 1000000 then
        return string.format("%s%.2fM", sign, absN / 1000000)
    elseif absN >= 10000 then
        return string.format("%s%.1fk", sign, absN / 1000)
    elseif absN >= 1000 then
        return string.format("%s%d,%03d", sign, math.floor(absN / 1000), absN % 1000)
    end
    return tostring(n)
end
LiveScene.FormatCompactNum = FormatCompactNum

local function NormalizeShortName(n)
    if type(n) ~= "string" then return "" end
    return (n:match("^([^%-]+)") or n)
end

local function QueryLiveInstance()
    if type(IsInInstance) ~= "function" then
        return false, "none", "", 0, 0
    end
    local ok, inInst, instType = pcall(IsInInstance)
    if not ok or not inInst or type(instType) ~= "string" or instType == "none" then
        return false, "none", "", 0, 0
    end
    local name, maxPlayers, mapId = "", 0, 0
    if type(GetInstanceInfo) == "function" then
        local okI, iName, _, _, _, iMax, _, _, iMapId = pcall(GetInstanceInfo)
        if okI then
            name = AC.SafeString(iName, "")
            maxPlayers = AC.SafeNumber(iMax, 0)
            mapId = AC.SafeNumber(iMapId, 0)
        end
    end
    if name == "" and AC.GetPlayerMapInfo then
        local mid, zName = AC.GetPlayerMapInfo()
        name = zName or ""
        if mapId == 0 then mapId = mid or 0 end
    end
    return true, instType, name, maxPlayers, mapId
end

local function RefreshSavedRaidProgress(run)
    if not run or (run.kind ~= "raid" and run.kind ~= "party") then
        return
    end
    if type(GetNumSavedInstances) ~= "function" or type(GetSavedInstanceInfo) ~= "function" then
        return
    end
    local okN, num = pcall(GetNumSavedInstances)
    if not okN or type(num) ~= "number" or num <= 0 then
        return
    end
    local targetName = run.name or ""
    for i = 1, num do
        local okI, sName, _, _, _, locked, extended, _, isRaid, _, _, numEnc, encProg = pcall(GetSavedInstanceInfo, i)
        if okI and type(sName) == "string" and sName == targetName then
            local matchType = (run.kind == "raid" and isRaid == true) or (run.kind == "party" and isRaid ~= true)
            if matchType and (locked or extended or (tonumber(encProg) or 0) > 0) then
                run.savedTotal = tonumber(numEnc) or run.savedTotal or 0
                run.savedDefeated = tonumber(encProg) or run.savedDefeated or 0
                return
            end
        end
    end
end

local function RequestRaidInfoThrottled()
    if type(RequestRaidInfo) ~= "function" then return end
    local now = AC.Now()
    if (now - lastRaidInfoReqAt) < 15 then return end
    lastRaidInfoReqAt = now
    pcall(RequestRaidInfo)
end

local function RequestBgScoreThrottled()
    if type(RequestBattlefieldScoreData) ~= "function" then return end
    local now = AC.Now()
    if (now - lastBgReqAt) < 15 then return end
    lastBgReqAt = now
    pcall(RequestBattlefieldScoreData)
end

local function UpdateBattlefieldScoreForPlayer()
    if not activeRun or activeRun.kind ~= "pvp" then return end
    if type(GetNumBattlefieldScores) ~= "function" or type(GetBattlefieldScore) ~= "function" then return end
    local myName = NormalizeShortName(AC.SafeString(AC.SafeCall(UnitName, "player"), ""))
    if myName == "" then return end

    local okN, total = pcall(GetNumBattlefieldScores)
    if not okN or type(total) ~= "number" or total <= 0 then return end
    for i = 1, total do
        local okS, nm, kb, hk, deaths, honorGained, _, _, _, _, a10, a11, a12 = pcall(GetBattlefieldScore, i)
        if okS and type(nm) == "string" and NormalizeShortName(nm) == myName then
            -- Handle both 11-return (modern) and 12-return (Classic Era w/ rank slot) GetBattlefieldScore tuples
            local dmg, heal = 0, 0
            if type(a10) == "number" then
                dmg, heal = a10, tonumber(a11) or 0
            elseif type(a11) == "number" then
                dmg, heal = a11, tonumber(a12) or 0
            end
            activeRun.killingBlows = math.max(activeRun.killingBlows or 0, tonumber(kb) or 0)
            activeRun.honorableKills = math.max(activeRun.honorableKills or 0, tonumber(hk) or 0)
            activeRun.deaths = math.max(activeRun.deaths or 0, tonumber(deaths) or 0)
            activeRun.honorGained = math.max(activeRun.honorGained or 0, tonumber(honorGained) or 0)
            activeRun.damageDone = math.max(activeRun.damageDone or 0, dmg)
            activeRun.healingDone = math.max(activeRun.healingDone or 0, heal)
            break
        end
    end
    if type(GetBattlefieldInstanceRunTime) == "function" then
        local okT, ms = pcall(GetBattlefieldInstanceRunTime)
        if okT and type(ms) == "number" and ms > 0 then
            activeRun.bgRunSec = math.floor(ms / 1000)
        end
    end
    if type(GetBattlefieldWinner) == "function" then
        local okW, winner = pcall(GetBattlefieldWinner)
        if okW and AC.IsSafeValue(winner) and type(winner) == "number" then
            local myFac = AC.SafeString(AC.SafeCall(UnitFactionGroup, "player"), "")
            if myFac == "Horde" then
                activeRun.won = (winner == 0)
            elseif myFac == "Alliance" then
                activeRun.won = (winner == 1)
            end
        end
    end
    if AC.ScheduleHUDRefresh then AC.ScheduleHUDRefresh() end
end

local function GetGroupMemberCount()
    if type(GetNumGroupMembers) == "function" then
        local n = AC.SafeNumber(AC.SafeCall(GetNumGroupMembers), 0)
        if n > 0 then return n end
    end
    return 1
end

local function EmitRunSummaryToChat(run)
    if not run or AC.GetSetting("quietMode") or AC.GetSetting("hudRunSummary") == false then
        return
    end
    local now = AC.Now()
    local elapsed = math.max(1, now - (run.startedAt or now))
    local meaningful = (elapsed >= 30)
        or ((run.bossKills or 0) > 0)
        or ((run.kills or 0) > 0)
        or ((run.honorableKills or 0) > 0)
        or ((run.killingBlows or 0) > 0)
        or ((run.xpGained or 0) > 0)
    if not meaningful then
        return
    end

    local durText = AC.FormatShortDuration(elapsed)
    local parts = {}

    if run.kind == "pvp" then
        local bgDur = (run.bgRunSec and run.bgRunSec > 0) and AC.FormatShortDuration(run.bgRunSec) or durText
        local honor = math.max(run.honorGained or 0, run.honorFromChat or 0)
        table.insert(parts, L["耗时 "] .. bgDur)
        table.insert(parts, string.format(L["人头 %d · 荣誉击杀 %d · 阵亡 %d"],
            run.killingBlows or 0, run.honorableKills or 0, run.deaths or 0))
        if honor > 0 then
            table.insert(parts, L["荣誉 +"] .. FormatCompactNum(honor))
        end
        local dmg, heal = run.damageDone or 0, run.healingDone or 0
        if heal > dmg and heal > 0 then
            table.insert(parts, L["治疗 "] .. FormatCompactNum(heal))
        elseif dmg > 0 then
            table.insert(parts, L["伤害 "] .. FormatCompactNum(dmg))
        end
        AC.Print(string.format(L["|cFFF87171战场小结「%s」|r：%s"],
            run.name ~= "" and run.name or L["战场"], table.concat(parts, " · ")))

    elseif run.kind == "raid" then
        table.insert(parts, L["耗时 "] .. durText)
        if (run.savedTotal or 0) > 0 then
            table.insert(parts, string.format(L["进度 %d/%d"], run.savedDefeated or 0, run.savedTotal))
        end
        table.insert(parts, string.format(L["本趟首领 %d · 灭团 %d"], run.bossKills or 0, run.bossWipes or 0))
        if (run.lootEpic or 0) > 0 then
            table.insert(parts, string.format(L["紫装 +%d"], run.lootEpic))
        end
        if (run.repairCopper or 0) > 0 then
            table.insert(parts, L["修理 -"] .. AC.FormatMoney(run.repairCopper))
        end
        if (run.goldDelta or 0) ~= 0 then
            table.insert(parts, L["净收支 "] .. AC.FormatSignedMoney(run.goldDelta))
        end
        AC.Print(string.format(L["|cFFC084FC团本小结「%s」|r：%s"],
            run.name ~= "" and run.name or L["团队副本"], table.concat(parts, " · ")))

    elseif run.kind == "party" then
        table.insert(parts, L["耗时 "] .. durText)
        table.insert(parts, string.format(L["首领 %d · 击杀 %d · 阵亡 %d"],
            run.bossKills or 0, run.kills or 0, run.deaths or 0))
        if (run.xpGained or 0) > 0 then
            table.insert(parts, "+" .. FormatCompactNum(run.xpGained) .. " XP")
        end
        local gearCnt = (run.lootBlue or 0) + (run.lootEpic or 0)
        if gearCnt > 0 then
            table.insert(parts, string.format(L["蓝紫装 +%d"], gearCnt))
        end
        if (run.goldDelta or 0) ~= 0 then
            table.insert(parts, L["净收支 "] .. AC.FormatSignedMoney(run.goldDelta))
        end
        AC.Print(string.format(L["|cFF4FD1C5副本小结「%s」|r：%s"],
            run.name ~= "" and run.name or L["地下城"], table.concat(parts, " · ")))
    end
    if AC.Audio and AC.Audio.Play then
        AC.Audio.Play("run_summary")
    end
end

local function CreateRunObject(kind, name, maxPlayers, mapId, isArena)
    return {
        kind = kind,
        isArena = isArena == true,
        name = name or "",
        maxPlayers = maxPlayers or 0,
        mapId = mapId or 0,
        startedAt = AC.Now(),
        hadGroup = (GetGroupMemberCount() > 1),
        lastDeathAt = 0,
        leftAt = 0,
        isCorpseRun = false,
        graceSec = BRIEF_EXIT_GRACE_SEC,
        xpGained = 0,
        kills = 0,
        deaths = 0,
        goldDelta = 0,
        repairCopper = 0,
        bossKills = 0,
        bossNames = {},
        bossWipes = 0,
        bossAttempts = {},
        activeBoss = nil,
        lootBlue = 0,
        lootEpic = 0,
        savedDefeated = 0,
        savedTotal = 0,
        -- PvP fields
        killingBlows = 0,
        honorableKills = 0,
        honorGained = 0,
        honorFromChat = 0,
        damageDone = 0,
        healingDone = 0,
        bgRunSec = 0,
    }
end

local function RecordDungeonStats(run)
    if not run or (run.kind ~= "party" and run.kind ~= "raid") then return end
    if not AC.db then return end
    local now = AC.Now()
    local elapsed = math.max(0, (run.leftAt and run.leftAt > 0 and run.leftAt or now) - (run.startedAt or now))
    local meaningful = (elapsed >= 30) or ((run.bossKills or 0) > 0) or ((run.kills or 0) >= 3)
    if not meaningful then return end

    local dg = (AC.Guide and AC.Guide.FindDungeonGuide) and AC.Guide.FindDungeonGuide(run.name or "") or nil
    local key = (dg and dg.key) or (run.name and run.name ~= "" and run.name) or nil
    if not key then return end

    AC.db.dungeonStats = AC.db.dungeonStats or {}
    local rec = AC.db.dungeonStats[key]
    if type(rec) ~= "table" then
        rec = { entries = 0, clears = 0, totalSec = 0, lastAt = 0, name = (dg and dg.name) or run.name or key }
        AC.db.dungeonStats[key] = rec
    end
    rec.entries = (tonumber(rec.entries) or 0) + 1
    if (run.bossKills or 0) > 0 then
        local finalHit = false
        if dg and dg.boss and type(run.bossNames) == "table" then
            for _, bn in ipairs(run.bossNames) do
                if bn == dg.boss or (type(bn) == "string" and bn:find(dg.boss, 1, true)) then
                    finalHit = true
                    break
                end
            end
        end
        if finalHit or (run.bossKills or 0) >= 2 then
            rec.clears = (tonumber(rec.clears) or 0) + 1
        end
    end
    rec.totalSec = (tonumber(rec.totalSec) or 0) + elapsed
    rec.lastAt = math.max(tonumber(rec.lastAt) or 0, now)
    if dg and dg.name then rec.name = dg.name end
    if AC.MarkDirty then AC.MarkDirty("profile", "all") end
end

local function FinalizeRun(run)
    if not run then return end
    if run.kind == "pvp" then
        UpdateBattlefieldScoreForPlayer()
        if AC.PvP and AC.PvP.RecordMatch then
            AC.PvP.RecordMatch(run)
        end
    elseif run.kind == "party" or run.kind == "raid" then
        RecordDungeonStats(run)
    end
    lastCompletedRun = run
    EmitRunSummaryToChat(run)
    if activeRun == run then activeRun = nil end
    if suspendedRun == run then suspendedRun = nil end
    ClearPersistedRun()
end

local function ShouldFinalizeSuspendedNow(run)
    if not run then return false end
    local now = AC.Now()
    -- NEVER finalize a dungeon/raid while the player is dead/ghost running back!
    if IsPlayerDeadOrGhostSafe() then
        run.isCorpseRun = true
        run.graceSec = CORPSE_RUN_GRACE_SEC
        return false
    end
    -- If player returned to life outside (e.g. spirit healer / hearth to city / left group):
    local mapID, zone = AC.GetPlayerMapInfo()
    if AC.IsCapitalCity and AC.IsCapitalCity(mapID, zone) then
        return true
    end
    local awaySec = now - (run.leftAt or now)
    if run.hadGroup and GetGroupMemberCount() <= 1 and awaySec >= 15 then
        return true
    end
    local grace = run.graceSec or BRIEF_EXIT_GRACE_SEC
    return awaySec >= grace
end

function LiveScene.SyncInstanceState()
    local inInst, instType, name, maxPlayers, mapId = QueryLiveInstance()
    local normalizedKind = nil
    local isArena = false
    if inInst then
        if instType == "raid" then
            normalizedKind = "raid"
        elseif instType == "party" then
            normalizedKind = "party"
        elseif instType == "pvp" or instType == "arena" then
            normalizedKind = "pvp"
            isArena = (instType == "arena")
        end
    end

    if normalizedKind then
        if IsSameInstanceRun(activeRun, normalizedKind, mapId, name) then
            -- Still in the exact same active run
            if name ~= "" and activeRun.name == "" then activeRun.name = name end
            if maxPlayers > 0 and activeRun.maxPlayers == 0 then activeRun.maxPlayers = maxPlayers end
            if GetGroupMemberCount() > 1 then activeRun.hadGroup = true end
            if normalizedKind == "raid" or normalizedKind == "party" then
                RefreshSavedRaidProgress(activeRun)
            end
        elseif IsSameInstanceRun(suspendedRun, normalizedKind, mapId, name) then
            -- Resumed the SAME dungeon/raid after corpse run or brief repair exit — ZERO reset!
            activeRun = suspendedRun
            suspendedRun = nil
            activeRun.isCorpseRun = false
            activeRun.leftAt = 0
            if name ~= "" and activeRun.name == "" then activeRun.name = name end
            if maxPlayers > 0 and activeRun.maxPlayers == 0 then activeRun.maxPlayers = maxPlayers end
            if GetGroupMemberCount() > 1 then activeRun.hadGroup = true end
            if normalizedKind == "raid" or normalizedKind == "party" then
                RefreshSavedRaidProgress(activeRun)
                RequestRaidInfoThrottled()
            end
            SaveRunSnapshotToCharDB()
        else
            -- Entering a brand-new or different instance: finalize any previous run first
            if activeRun then FinalizeRun(activeRun) end
            if suspendedRun then FinalizeRun(suspendedRun) end

            -- Check if we just /reload-ed inside this exact dungeon/raid (< 3 hours old)
            local restored = nil
            if (normalizedKind == "party" or normalizedKind == "raid")
                and AC.charDB and type(AC.charDB.liveSceneRun) == "table" then
                local saved = AC.charDB.liveSceneRun
                if IsSameInstanceRun(saved, normalizedKind, mapId, name)
                    and (AC.Now() - (saved.savedAt or saved.startedAt or 0)) < 10800 then
                    restored = saved
                    restored.isCorpseRun = false
                    restored.leftAt = 0
                    restored.activeBoss = nil
                end
            end

            activeRun = restored or CreateRunObject(normalizedKind, name, maxPlayers, mapId, isArena)
            if normalizedKind == "raid" or normalizedKind == "party" then
                if not restored then
                    RecordAccountInstanceEntry(name, AC.Now())
                    local win = LiveScene.GetInstanceWindow(AC.Now())
                    if win and (win.isWarning or win.isLocked) and AC.Audio and AC.Audio.Play then
                        AC.Audio.Play("lockout_warn")
                    end
                end
                RefreshSavedRaidProgress(activeRun)
                RequestRaidInfoThrottled()
                SaveRunSnapshotToCharDB()
            elseif normalizedKind == "pvp" then
                RequestBgScoreThrottled()
            end
        end
    else
        -- Player is currently outdoors (instanceType == "none")
        if activeRun then
            if activeRun.kind == "pvp" then
                -- Leaving a BG/Arena always ends that match cleanly
                FinalizeRun(activeRun)
            else
                -- Dungeon / Raid exit: check if dead/ghost (corpse run!) or brief exit vs finished
                local now = AC.Now()
                local deadOrGhost = IsPlayerDeadOrGhostSafe()
                    or ((now - (activeRun.lastDeathAt or 0)) <= 45)
                local curMapId, curZone = AC.GetPlayerMapInfo()
                local inCapital = (not deadOrGhost) and (AC.IsCapitalCity and AC.IsCapitalCity(curMapId, curZone))
                local disbandedOutside = (not deadOrGhost) and activeRun.hadGroup and (GetGroupMemberCount() <= 1)

                if inCapital or disbandedOutside then
                    FinalizeRun(activeRun)
                else
                    -- Preserve run seamlessly during corpse-run (10 min) or brief exit (3 min)!
                    activeRun.leftAt = now
                    activeRun.isCorpseRun = deadOrGhost
                    activeRun.graceSec = deadOrGhost and CORPSE_RUN_GRACE_SEC or BRIEF_EXIT_GRACE_SEC
                    activeRun.activeBoss = nil
                    suspendedRun = activeRun
                    activeRun = nil
                    SaveRunSnapshotToCharDB()
                end
            end
        elseif suspendedRun then
            if ShouldFinalizeSuspendedNow(suspendedRun) then
                FinalizeRun(suspendedRun)
            end
        end
    end

    if AC.ScheduleHUDRefresh then
        AC.ScheduleHUDRefresh()
    end
end

-- ============================================================================
-- Hooks called cleanly by Tracker.lua & Armory.lua (Zero duplicate events!)
-- ============================================================================

function LiveScene.OnXpGain(gain)
    if activeRun and (activeRun.kind == "party" or activeRun.kind == "raid") and (gain or 0) > 0 then
        activeRun.xpGained = (activeRun.xpGained or 0) + gain
    end
end

function LiveScene.OnMobKill()
    if activeRun and (activeRun.kind == "party" or activeRun.kind == "raid") then
        activeRun.kills = (activeRun.kills or 0) + 1
    end
end

function LiveScene.OnDeath()
    if activeRun then
        activeRun.deaths = (activeRun.deaths or 0) + 1
        activeRun.lastDeathAt = AC.Now()
        SaveRunSnapshotToCharDB()
    end
end

function LiveScene.OnMoneyDelta(delta, category)
    local target = activeRun or (suspendedRun and category == "repair" and suspendedRun) or nil
    if not target or not delta or delta == 0 then return end
    target.goldDelta = (target.goldDelta or 0) + delta
    if category == "repair" and delta < 0 then
        target.repairCopper = (target.repairCopper or 0) + math.abs(delta)
    end
end

function LiveScene.OnSelfLoot(quality)
    if not activeRun or (activeRun.kind ~= "party" and activeRun.kind ~= "raid") then return end
    quality = tonumber(quality) or 0
    if quality == 3 then
        activeRun.lootBlue = (activeRun.lootBlue or 0) + 1
        if AC.ScheduleHUDRefresh then AC.ScheduleHUDRefresh() end
    elseif quality >= 4 then
        activeRun.lootEpic = (activeRun.lootEpic or 0) + 1
        if AC.ScheduleHUDRefresh then AC.ScheduleHUDRefresh() end
    end
end

function LiveScene.OnEncounterStart(encounterName)
    if not activeRun or (activeRun.kind ~= "party" and activeRun.kind ~= "raid") then return end
    local nm = AC.SafeString(encounterName, "")
    if nm == "" then return end
    local att = (activeRun.bossAttempts[nm] or 0) + 1
    activeRun.bossAttempts[nm] = att
    activeRun.activeBoss = {
        name = nm,
        startedAt = AC.Now(),
        attempt = att,
    }
    if AC.ScheduleHUDRefresh then AC.ScheduleHUDRefresh() end
end

local function RecordBossKillOnRun(bossName)
    if not activeRun or (activeRun.kind ~= "party" and activeRun.kind ~= "raid") then return end
    local now = AC.Now()
    local nm = AC.SafeString(bossName, "")
    if nm ~= "" and nm == lastBossDedupName and (now - lastBossDedupAt) <= 3 then
        return
    end
    lastBossDedupName = nm
    lastBossDedupAt = now
    activeRun.bossKills = (activeRun.bossKills or 0) + 1
    if nm ~= "" then
        table.insert(activeRun.bossNames, nm)
    end
    RefreshSavedRaidProgress(activeRun)
    RequestRaidInfoThrottled()
    if AC.ScheduleHUDRefresh then AC.ScheduleHUDRefresh() end
end

function LiveScene.OnEncounterEnd(encounterName, success)
    if not activeRun or (activeRun.kind ~= "party" and activeRun.kind ~= "raid") then return end
    activeRun.activeBoss = nil
    if AC.IsSafeValue(success) and success == 1 then
        RecordBossKillOnRun(encounterName)
    elseif AC.IsSafeValue(success) and success == 0 then
        activeRun.bossWipes = (activeRun.bossWipes or 0) + 1
        if AC.ScheduleHUDRefresh then AC.ScheduleHUDRefresh() end
    end
end

function LiveScene.OnHeartbeat()
    if activeRun then
        if activeRun.kind == "pvp" then
            RequestBgScoreThrottled()
            if type(GetBattlefieldInstanceRunTime) == "function" then
                local okT, ms = pcall(GetBattlefieldInstanceRunTime)
                if okT and type(ms) == "number" and ms > 0 then
                    activeRun.bgRunSec = math.floor(ms / 1000)
                end
            end
        elseif activeRun.kind == "raid" then
            RefreshSavedRaidProgress(activeRun)
            SaveRunSnapshotToCharDB()
        elseif activeRun.kind == "party" then
            SaveRunSnapshotToCharDB()
        end
    elseif suspendedRun then
        if ShouldFinalizeSuspendedNow(suspendedRun) then
            FinalizeRun(suspendedRun)
            if AC.ScheduleHUDRefresh then AC.ScheduleHUDRefresh() end
        end
    end
end

-- ============================================================================
-- Demo / Preview Mode (/ft hud demo party|raid|pvp|taxi|off)
-- ============================================================================

function LiveScene.SetDemoMode(mode)
    local m = type(mode) == "string" and mode:lower() or ""
    if m == "" or m == "off" or m == "normal" or m == "clear" or m == "reset" then
        demoMode = nil
    elseif m == "party" or m == "dungeon" or m == "5" then
        demoMode = "party"
    elseif m == "raid" or m == "boss" then
        demoMode = "raid"
    elseif m == "pvp" or m == "bg" or m == "battleground" then
        demoMode = "pvp"
    elseif m == "taxi" or m == "flight" or m == "fly" then
        demoMode = "taxi"
    else
        return false
    end
    if AC.RefreshHUD then AC.RefreshHUD() end
    return true
end

function LiveScene.GetDemoMode()
    return demoMode
end

local function BuildDemoContext(mode)
    local now = AC.Now()
    if mode == "party" then
        return {
            mode = "party",
            isDemo = true,
            name = L["血色修道院"],
            elapsedSec = 1080,
            groupMembers = 5,
            maxPlayers = 5,
            xpGained = 14820,
            kills = 64,
            deaths = 0,
            goldDelta = 24500,
            repairCopper = 0,
            bossKills = 3,
            bossWipes = 0,
            bossNames = { L["审讯员韦沙斯"], L["血法师萨尔诺斯"], L["大检察官怀特迈恩"] },
            lootBlue = 2,
            lootEpic = 0,
            savedDefeated = 3,
            savedTotal = 4,
        }
    elseif mode == "raid" then
        return {
            mode = "raid",
            isDemo = true,
            name = L["熔火之心"],
            elapsedSec = 4320,
            groupMembers = 39,
            maxPlayers = 40,
            xpGained = 0,
            kills = 118,
            deaths = 2,
            goldDelta = -31000,
            repairCopper = 42000,
            bossKills = 6,
            bossWipes = 2,
            bossNames = { L["鲁西弗隆"], L["玛格曼达"], L["基赫纳斯"], L["加尔"], L["迦顿男爵"], L["沙斯拉尔"] },
            activeBoss = { name = L["拉格纳罗斯"], startedAt = now - 95, attempt = 2 },
            lootBlue = 0,
            lootEpic = 1,
            savedDefeated = 6,
            savedTotal = 10,
        }
    elseif mode == "pvp" then
        return {
            mode = "pvp",
            isDemo = true,
            isArena = false,
            name = L["战歌峡谷"],
            elapsedSec = 840,
            killingBlows = 8,
            honorableKills = 24,
            deaths = 2,
            honorGained = 1420,
            damageDone = 48200,
            healingDone = 11400,
        }
    elseif mode == "taxi" then
        return {
            mode = "taxi",
            isDemo = true,
            fromNode = L["夜色镇"],
            toNode = L["暴风城"],
            fromZone = L["暮色森林"],
            curZone = L["艾尔文森林"],
            elapsedSec = 26,
            estimatedSec = 88,
            remainingSec = 62,
            costCopper = 150,
            totalFlights = math.max(1, (AC.db and AC.db.summary and AC.db.summary.totalFlights or 0) + 1),
            totalFlightSeconds = (AC.db and AC.db.summary and AC.db.summary.totalFlightSeconds or 0) + 26,
        }
    end
    return { mode = "normal" }
end

-- ============================================================================
-- Public Read API for HUD.lua (Strict Priority: Demo -> Raid -> PvP -> Party -> Taxi -> Normal)
-- ============================================================================

function LiveScene.GetContext()
    if demoMode then
        return BuildDemoContext(demoMode)
    end
    if AC.GetSetting and AC.GetSetting("hudDynamicMode") == false then
        return { mode = "normal" }
    end

    -- Show active run, OR keep showing suspended run seamlessly while running back as a ghost!
    local shownRun = activeRun
    if not shownRun and suspendedRun and (suspendedRun.isCorpseRun or IsPlayerDeadOrGhostSafe()) then
        shownRun = suspendedRun
    end

    if shownRun then
        local now = AC.Now()
        local elapsed = math.max(1, now - (shownRun.startedAt or now))
        if shownRun.kind == "pvp" then
            local bgSec = (shownRun.bgRunSec and shownRun.bgRunSec > 0) and shownRun.bgRunSec or elapsed
            return {
                mode = "pvp",
                isArena = shownRun.isArena,
                name = shownRun.name ~= "" and shownRun.name or (shownRun.isArena and L["竞技场"] or L["战场"]),
                elapsedSec = bgSec,
                killingBlows = shownRun.killingBlows or 0,
                honorableKills = shownRun.honorableKills or 0,
                deaths = shownRun.deaths or 0,
                honorGained = math.max(shownRun.honorGained or 0, shownRun.honorFromChat or 0),
                damageDone = shownRun.damageDone or 0,
                healingDone = shownRun.healingDone or 0,
            }
        elseif shownRun.kind == "raid" or shownRun.kind == "party" then
            return {
                mode = shownRun.kind,
                name = shownRun.name ~= "" and shownRun.name or (shownRun.kind == "raid" and L["团队副本"] or L["地下城"]),
                elapsedSec = elapsed,
                groupMembers = GetGroupMemberCount(),
                maxPlayers = shownRun.maxPlayers or (shownRun.kind == "raid" and 40 or 5),
                xpGained = shownRun.xpGained or 0,
                kills = shownRun.kills or 0,
                deaths = shownRun.deaths or 0,
                goldDelta = shownRun.goldDelta or 0,
                repairCopper = shownRun.repairCopper or 0,
                bossKills = shownRun.bossKills or 0,
                bossWipes = shownRun.bossWipes or 0,
                bossNames = shownRun.bossNames or {},
                activeBoss = shownRun.activeBoss,
                lootBlue = shownRun.lootBlue or 0,
                lootEpic = shownRun.lootEpic or 0,
                savedDefeated = shownRun.savedDefeated or 0,
                savedTotal = shownRun.savedTotal or 0,
                isCorpseRun = (shownRun == suspendedRun),
                instanceWindow = LiveScene.GetInstanceWindow(now),
            }
        end
    end

    -- Flight Taxi micro-scene (while flying between flight masters!)
    local fl = AC.state and AC.state.activeFlight or nil
    local onTaxi = (fl ~= nil) or (type(UnitOnTaxi) == "function" and AC.SafeBool(AC.SafeCall(UnitOnTaxi, "player")) == true)
    if onTaxi then
        local now = AC.Now()
        local _, curZone = AC.GetPlayerMapInfo()
        local elapsed = fl and math.max(0, now - (fl.startedAt or now)) or 0
        local estSec = (fl and tonumber(fl.estimatedSec)) or 0
        local estSource = (fl and fl.durationSource) or (estSec > 0 and "seed" or "unknown")
        local remSec = (estSec > 0) and math.max(0, estSec - elapsed) or nil
        local isOvertime = (estSec > 0 and elapsed >= estSec)
        local totalF = ((AC.db and AC.db.summary and AC.db.summary.totalFlights) or 0) + 1
        local totalFSec = ((AC.db and AC.db.summary and AC.db.summary.totalFlightSeconds) or 0) + elapsed
        return {
            mode = "taxi",
            fromNode = (fl and fl.fromNode and fl.fromNode ~= "") and fl.fromNode or nil,
            toNode = (fl and fl.toNode and fl.toNode ~= "") and fl.toNode or nil,
            fromZone = (fl and fl.fromZone and fl.fromZone ~= "") and fl.fromZone or (curZone or L["艾泽拉斯"]),
            curZone = (curZone and curZone ~= "") and curZone or L["艾泽拉斯"],
            elapsedSec = elapsed,
            estimatedSec = estSec,
            durationSource = estSource,
            isOvertime = isOvertime,
            remainingSec = remSec,
            costCopper = (fl and fl.costCopper) or 0,
            totalFlights = totalF,
            totalFlightSeconds = totalFSec,
        }
    end

    return { mode = "normal" }
end

function LiveScene.GetLastCompletedRun()
    return lastCompletedRun
end

-- ============================================================================
-- Low-Frequency Event Registration
-- ============================================================================

AC.RegisterEvent("PLAYER_ENTERING_WORLD", function()
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0.6, LiveScene.SyncInstanceState)
    else
        LiveScene.SyncInstanceState()
    end
end)

AC.RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
    LiveScene.SyncInstanceState()
end)

AC.RegisterEvent("UPDATE_INSTANCE_INFO", function()
    if activeRun and (activeRun.kind == "raid" or activeRun.kind == "party") then
        RefreshSavedRaidProgress(activeRun)
        if AC.ScheduleHUDRefresh then AC.ScheduleHUDRefresh() end
    end
end)

AC.RegisterEvent("BOSS_KILL", function(_, name)
    if activeRun and (activeRun.kind == "raid" or activeRun.kind == "party") then
        RecordBossKillOnRun(name)
    end
end)

AC.RegisterEvent("UPDATE_BATTLEFIELD_SCORE", function()
    UpdateBattlefieldScoreForPlayer()
end)

AC.RegisterEvent("UPDATE_BATTLEFIELD_STATUS", function()
    if activeRun and activeRun.kind == "pvp" then
        UpdateBattlefieldScoreForPlayer()
    end
end)

AC.RegisterEvent("CHAT_MSG_COMBAT_HONOR_GAIN", function(msg)
    if not activeRun or activeRun.kind ~= "pvp" then return end
    if not AC.IsSafeValue(msg) or type(msg) ~= "string" then return end
    local n = tonumber(msg:match("(%d+)")) or 0
    if n > 0 then
        activeRun.honorFromChat = (activeRun.honorFromChat or 0) + n
        if AC.ScheduleHUDRefresh then AC.ScheduleHUDRefresh() end
    end
end)

AC.RegisterEvent("GROUP_ROSTER_UPDATE", function()
    if activeRun and (activeRun.kind == "raid" or activeRun.kind == "party") then
        if GetGroupMemberCount() > 1 then activeRun.hadGroup = true end
        if AC.ScheduleHUDRefresh then AC.ScheduleHUDRefresh() end
    elseif suspendedRun and ShouldFinalizeSuspendedNow(suspendedRun) then
        FinalizeRun(suspendedRun)
        if AC.ScheduleHUDRefresh then AC.ScheduleHUDRefresh() end
    end
end)

AC.RegisterEvent("PLAYER_LOGOUT", function()
    SaveRunSnapshotToCharDB()
end)

-- If the party leader explicitly resets all instances, finalize the previous suspended run so the next farm run starts fresh!
if type(hooksecurefunc) == "function" and type(ResetInstances) == "function" then
    pcall(hooksecurefunc, "ResetInstances", function()
        if suspendedRun then
            FinalizeRun(suspendedRun)
            if AC.ScheduleHUDRefresh then AC.ScheduleHUDRefresh() end
        end
    end)
end
