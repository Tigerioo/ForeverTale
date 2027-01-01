-- ForeverTale: Season Journey Collector & L3 Algorithms
-- Covers Mythic+ (L1/L2/L3), Raid Progression Resilience (L1/L2/L3), Delves (L1/L2), and Rated PvP (L1).
-- 100% Retail 12.0 Secret Values safe: ZERO COMBAT_LOG_EVENT_UNFILTERED.

local _, AT = ...
local L = AT.L

local Season = {}
AT.Season = Season

local PVP_BRACKETS = {
    { id = 7, key = "shuffle", label = "单排轮斗" },
    { id = 9, key = "blitz",   label = "闪电战" },
    { id = 1, key = "2v2",     label = "2v2" },
    { id = 2, key = "3v3",     label = "3v3" },
    { id = 4, key = "rbg",     label = "评级战场" },
}

local DIFFICULTY_SHORT = {
    [14] = "N",  -- Normal
    [15] = "H",  -- Heroic
    [16] = "M",  -- Mythic
    [17] = "LFR",
}

-- ============================================================================
-- 1. L1 Server-Direct Sync (Instant Day-1 Data)
-- ============================================================================

local syncWeek, lastRequest
function Season.RequestLockouts()
    local now = AT.Now()
    if lastRequest and now - lastRequest < 2 then return end
    lastRequest = now
    AT.SafeCall(RequestRaidInfo)
end

-- A request is asynchronous. A pre-login empty snapshot does not establish
-- availability for every boss, and UPDATE_INSTANCE_INFO must never re-request.
function Season.RefreshLockouts(received)
    if not AT.char then return end
    local count = AT.SafeNumber(AT.SafeCall(GetNumSavedInstances), -1)
    local rows, raids = {}, {}
    local complete = count >= 0 and type(GetSavedInstanceInfo) == "function"
    if not complete then count = 0 end
    for i = 1, count do
        local name, _, reset, diffID, locked, _, _, raid, _, diffName, numEnc, encProg, _, mapID =
            AT.SafeCall(GetSavedInstanceInfo, i)
        name, reset = AT.SafeString(name, ""), AT.SafeNumber(reset, -1)
        local d = AT.SafeNumber(diffID, 0)
        if AT.SafeBool(locked) == nil or name == "" or d == 0 or reset < 0 then
            complete = false
        elseif locked and reset > 0 then
            local total = AT.SafeNumber(numEnc, 0)
            rows[#rows + 1] = { index = i, name = name, difficultyID = d, total = total,
                mapID = AT.SafeNumber(mapID, 0) }
            if AT.SafeBool(raid) then
                raids[#raids + 1] = {
                    name = name, difficultyID = d, diffShort = DIFFICULTY_SHORT[d] or AT.SafeString(diffName, ""),
                    diffName = AT.SafeString(diffName, ""), killed = AT.SafeNumber(encProg, 0),
                    total = total, reset = reset,
                }
            end
        end
    end
    if complete then AT.char.season.raidLockouts = raids end
    local wk = AT.WeekKey()
    if received then syncWeek = wk end
    if AT.Grudge then AT.Grudge.SyncWeeklyCDs(rows, syncWeek == wk, complete) end
end

function Season.RefreshCompanion()
    if not AT.char or not C_DelvesUI then return end
    local info = AT.SafeCall(C_DelvesUI.GetCompanionInfoForActivePlayer)
    local d = AT.char.season.delves
    if type(info) == "table" then
        d.companionLevel = AT.SafeNumber(info.level or info.companionLevel, d.companionLevel)
        d.companionName = AT.SafeString(info.name or info.companionName, d.companionName)
    elseif AT.SafeNumber(info, 0) > 0 and C_MajorFactions then
        local faction = AT.SafeNumber(AT.SafeCall(C_DelvesUI.GetFactionForCompanion, info), 0)
        if faction <= 0 then return end
        local data = AT.SafeCall(C_MajorFactions.GetMajorFactionData, faction)
        local level = AT.SafeNumber(AT.SafeCall(C_MajorFactions.GetCurrentRenownLevel, faction), 0)
        if level == 0 and type(data) == "table" then level = AT.SafeNumber(data.renownLevel, 0) end
        if level > 0 then
            d.companionLevel = level
            d.companionName = type(data) == "table" and AT.SafeString(data.name, "") or ""
        end
    end
end

function Season.RefreshL1(received)
    if not AT.char then return end
    local s = AT.char.season

    -- 1A. Mythic+ Overall Score & Current Season
    if C_MythicPlus and type(C_MythicPlus.GetCurrentSeason) == "function" then
        local sid = AT.SafeNumber(AT.SafeCall(C_MythicPlus.GetCurrentSeason), 0)
        if sid > 0 then
            local last = AT.char.meta.seasonID or 0
            if last > 0 and last ~= sid then
                s.maps, s.highestKey, s.highestMapName, s.score = {}, 0, "", 0
                s.runsTotal, s.runsTimed, s.runsThisWeek = 0, 0, 0
            end
            AT.char.meta.seasonID = sid
        end
    end
    if C_ChallengeMode and type(C_ChallengeMode.GetOverallDungeonScore) == "function" then
        local score = AT.SafeNumber(AT.SafeCall(C_ChallengeMode.GetOverallDungeonScore), -1)
        if score > 0 then s.score = score end
    end

    -- 1B. Run History Totals (L1 server history for current season)
    local mapCounts, historyReady = {}, false
    local week = AT.WeekKey()
    if s.historyWeek ~= week then s.historyWeek, s.runsThisWeek = week, 0 end
    if C_MythicPlus and type(C_MythicPlus.GetRunHistory) == "function" then
        local history = AT.SafeCall(C_MythicPlus.GetRunHistory, true, true, true)
        if type(history) == "table" and (#history > 0 or (s.runsTotal or 0) == 0) then
            historyReady = true
            local total, timed, thisWeek = 0, 0, 0
            for _, run in ipairs(history) do
                if type(run) == "table" then
                    total = total + 1
                    local isCompleted = AT.SafeBool(run.completed)
                    if isCompleted then timed = timed + 1 end
                    if AT.SafeBool(run.thisWeek) then thisWeek = thisWeek + 1 end
                    local mid = AT.SafeNumber(run.mapChallengeModeID, 0)
                    if mid > 0 then
                        local mc = mapCounts[mid] or { total = 0, timed = 0 }
                        mc.total = mc.total + 1
                        if isCompleted then mc.timed = mc.timed + 1 end
                        mapCounts[mid] = mc
                    end
                end
            end
            s.runsTotal = total
            s.runsTimed = timed
            s.runsThisWeek = thisWeek
        end
    end

    -- 1C. 8 Seasonal Dungeons Best Scores & Best-Run Teammates (L1)
    if C_ChallengeMode and type(C_ChallengeMode.GetMapTable) == "function" then
        local mapIDs = AT.SafeCall(C_ChallengeMode.GetMapTable)
        if type(mapIDs) == "table" and #mapIDs > 0 then
            local highestKey = 0
            local highestName = ""
            local freshMaps = {}
            for _, mapID in ipairs(mapIDs) do
                mapID = AT.SafeNumber(mapID, 0)
                if mapID > 0 then
                    local mapName, _, timeLimit, texture = AT.SafeCall(C_ChallengeMode.GetMapUIInfo, mapID)
                    mapName = AT.SafeString(mapName, "Map #" .. tostring(mapID))
                    timeLimit = AT.SafeNumber(timeLimit, 0)

                    local bestLv, bestDur, bestScore, bestOnTime, bestMembers = 0, 0, 0, false, {}
                    if C_MythicPlus and type(C_MythicPlus.GetSeasonBestForMap) == "function" then
                        local intime, overtime = AT.SafeCall(C_MythicPlus.GetSeasonBestForMap, mapID)
                        local chosen = nil
                        if type(intime) == "table" and AT.SafeNumber(intime.dungeonScore, 0) >= AT.SafeNumber(type(overtime) == "table" and overtime.dungeonScore or 0, 0) then
                            chosen = intime
                            bestOnTime = true
                        elseif type(overtime) == "table" then
                            chosen = overtime
                            bestOnTime = false
                        end
                        if type(chosen) == "table" then
                            bestLv = AT.SafeNumber(chosen.level, 0)
                            bestDur = AT.SafeNumber(chosen.durationSec, 0)
                            bestScore = AT.SafeNumber(chosen.dungeonScore, 0)
                            if type(chosen.members) == "table" then
                                for _, m in ipairs(chosen.members) do
                                    if type(m) == "table" then
                                        local mName = AT.SafeString(m.name, "")
                                        if mName ~= "" and mName ~= AT.char.meta.name and mName ~= AT.char.meta.fullName then
                                            table.insert(bestMembers, {
                                                name = mName,
                                                classID = AT.SafeNumber(m.classID, 0),
                                                specID = AT.SafeNumber(m.specID, 0),
                                            })
                                        end
                                    end
                                end
                            end
                        end
                    end

                    local prior = s.maps and s.maps[mapID]
                    if prior and bestLv == 0 and (prior.bestLevel or 0) > 0 then
                        bestLv, bestDur, bestScore = prior.bestLevel, prior.bestDurationSec or 0, prior.bestScore or 0
                        bestOnTime, bestMembers = prior.bestOnTime, prior.bestMembers or {}
                    end
                    local mc = mapCounts[mapID] or { total = 0, timed = 0 }
                    if not historyReady and prior then mc.total, mc.timed = prior.runsTotal or 0, prior.runsTimed or 0 end
                    local stars = 0
                    if bestOnTime and timeLimit > 0 and bestDur > 0 then
                        local ratio = bestDur / timeLimit
                        if ratio <= 0.60 then stars = 3
                        elseif ratio <= 0.80 then stars = 2
                        else stars = 1 end
                    end

                    freshMaps[mapID] = {
                        mapID = mapID,
                        name = mapName,
                        icon = texture or 0,
                        timeLimit = timeLimit,
                        bestLevel = bestLv,
                        bestDurationSec = bestDur,
                        bestScore = bestScore,
                        bestOnTime = bestOnTime,
                        stars = stars,
                        runsTotal = mc.total,
                        runsTimed = mc.timed,
                        bestMembers = bestMembers,
                    }
                    if bestLv > highestKey or (bestLv == highestKey and bestScore > 0 and highestName == "") then
                        highestKey = bestLv
                        highestName = mapName
                    end
                end
            end
            s.maps = freshMaps
            s.highestKey = highestKey
            s.highestMapName = highestName
        end
    end

    -- 1D. Weekly Raid Lockouts (L1)
    Season.RefreshLockouts(received)

    Season.RefreshCompanion()

    -- 1F. Rated PvP & Honor (L1)
    if type(UnitHonorLevel) == "function" then
        s.pvp.honorLevel = AT.SafeNumber(AT.SafeCall(UnitHonorLevel, "player"), s.pvp.honorLevel or 0)
    end
    if type(GetPVPLifetimeStats) == "function" then
        local hk = AT.SafeCall(GetPVPLifetimeStats)
        s.pvp.lifetimeHK = AT.SafeNumber(hk, s.pvp.lifetimeHK or 0)
    end
    if type(GetPersonalRatedInfo) == "function" then
        local brackets = {}
        for _, b in ipairs(PVP_BRACKETS) do
            local rating, seasonBest, weeklyBest, seasonPlayed, seasonWon = AT.SafeCall(GetPersonalRatedInfo, b.id)
            if AT.SafeNumber(rating, -1) < 0 then
                brackets[b.key] = s.pvp.brackets[b.key]
            else
                brackets[b.key] = {
                    id = b.id,
                    key = b.key,
                    label = b.label,
                    rating = AT.SafeNumber(rating, 0),
                    seasonBest = AT.SafeNumber(seasonBest, 0),
                    weeklyBest = AT.SafeNumber(weeklyBest, 0),
                    played = AT.SafeNumber(seasonPlayed, 0),
                    won = AT.SafeNumber(seasonWon, 0),
                }
            end
        end
        s.pvp.brackets = brackets
    end

    Season.RecordWeeklySnapshot()
end

-- ============================================================================
-- 2. L2 Native Event Handlers (Post-Run / Out-of-Combat / Zero CLEU)
-- ============================================================================

local function ReadCompletion()
    local info = AT.SafeCall(C_ChallengeMode.GetChallengeCompletionInfo)
    if type(info) == "table" then
        return info.mapChallengeModeID, info.level, info.time, info.onTime, info.keystoneUpgradeLevels,
            info.practiceRun, info.oldOverallDungeonScore, info.newOverallDungeonScore, info.isMapRecord, info.members
    end
    local id, level, ms, timed, upgrade, practice, old, new, record, _, _, memberList, members =
        AT.SafeCall(C_ChallengeMode.GetCompletionInfo)
    return id, level, ms, timed, upgrade, practice, old, new, record, members or memberList
end

function Season.OnChallengeModeCompleted()
    if not AT.char or not C_ChallengeMode then return end
    local mapID, level, durationMs, onTime, upgradeLv, practiceRun, oldScore, newScore, isMapRecord, members =
        ReadCompletion()

    mapID = AT.SafeNumber(mapID, 0)
    level = AT.SafeNumber(level, 0)
    durationMs = AT.SafeNumber(durationMs, 0)
    onTime = AT.SafeBool(onTime) == true
    upgradeLv = AT.SafeNumber(upgradeLv, 0)
    newScore = AT.SafeNumber(newScore, 0)
    oldScore = AT.SafeNumber(oldScore, newScore)
    isMapRecord = AT.SafeBool(isMapRecord) == true

    if mapID <= 0 or level <= 0 or AT.SafeBool(practiceRun) == true then
        return
    end

    local mapName = ""
    if type(C_ChallengeMode.GetMapUIInfo) == "function" then
        local nm = AT.SafeCall(C_ChallengeMode.GetMapUIInfo, mapID)
        mapName = AT.SafeString(nm, "Map #" .. tostring(mapID))
    end

    local s = AT.char.season
    local durationSec = math.floor(durationMs / 1000)
    AT.char.gold.instancedSeconds = (AT.char.gold.instancedSeconds or 0) + durationSec

    -- Extract teammates safely (post-run summary is NOT secret in Retail 12.0!)
    local partyNames = {}
    local playerName = AT.char.meta.name
    local playerFull = AT.char.meta.fullName
    if type(members) == "table" then
        for _, m in ipairs(members) do
            if type(m) == "table" then
                local mName = AT.SafeString(m.name or m.memberName, "")
                if mName ~= "" and mName ~= playerName and mName ~= playerFull then
                    table.insert(partyNames, mName)
                    local tm = s.teammates[mName]
                    if type(tm) ~= "table" then
                        tm = {
                            name = mName,
                            classID = AT.SafeNumber(m.classID, 0),
                            classFile = AT.SafeString(m.classFile, ""),
                            runs = 0,
                            timed = 0,
                            durationSec = 0,
                            highestKey = 0,
                            lastTogetherTs = 0,
                        }
                        s.teammates[mName] = tm
                    end
                    tm.runs = tm.runs + 1
                    if onTime then tm.timed = tm.timed + 1 end
                    tm.durationSec = tm.durationSec + durationSec
                    if level > tm.highestKey then tm.highestKey = level end
                    tm.lastTogetherTs = AT.Now()
                end
            end
        end
    end

    table.insert(s.runLog, 1, {
        ts = AT.Now(),
        weekKey = AT.WeekKey(),
        mapID = mapID,
        mapName = mapName,
        level = level,
        durationSec = durationSec,
        onTime = onTime,
        upgrade = upgradeLv,
        scoreGain = math.max(0, newScore - oldScore),
        newScore = newScore,
        isMapRecord = isMapRecord,
        party = partyNames,
    })
    while #s.runLog > 120 do
        table.remove(s.runLog)
    end

    Season.RefreshL1()
    if newScore > 0 then s.score = newScore; Season.RecordWeeklySnapshot() end

    local scoreGain = math.max(0, newScore - oldScore)
    if isMapRecord or scoreGain > 0 then
        local starStr = onTime and string.format(" +%d", math.max(1, upgradeLv)) or " (超时)"
        local photo = AT.TryAutoScreenshot("autoShotMplusRecord")
        local title = string.format("★ 大秘境新高：+%d %s%s", level, mapName, starStr)
        local detail = string.format("评分 +%d → %s · 耗时 %s",
            scoreGain, AT.FormatNumber(s.score), AT.FormatTimerMS(durationMs))
        if #partyNames > 0 then
            detail = detail .. " · 队友：" .. table.concat(partyNames, "、")
        end
        AT.AddTimeline("mplus", title, detail, photo)
        if AT.HUD and AT.HUD.ShowBanner then
            AT.HUD.ShowBanner(title, detail, "gold")
        end
    end
    AT.ScheduleRefresh()
end

function Season.OnEncounterStart(encounterID, encounterName, difficultyID)
    if not AT.char then return end
    local eid = AT.SafeNumber(encounterID, 0)
    local ename = AT.SafeString(encounterName, "")
    local diffID = AT.SafeNumber(difficultyID, 0)
    if eid <= 0 or ename == "" then return end

    local instName, instType = AT.SafeCall(GetInstanceInfo)
    instName = AT.SafeString(instName, "")
    instType = AT.SafeString(instType, "")

    AT.state.activeEncounter = {
        encounterID = eid,
        encounterName = ename,
        difficultyID = diffID,
        instanceName = instName,
        instanceType = instType,
        startTs = AT.Now(),
    }
end

function Season.OnBossKill(encounterID, name)
    local id = AT.SafeNumber(encounterID, 0)
    if id <= 0 or not AT.Grudge then return end
    local active = AT.state.activeEncounter
    if active and active.encounterID ~= id then active = nil end
    local instance, _, difficulty = AT.SafeCall(GetInstanceInfo)
    local diff = active and active.difficultyID or AT.SafeNumber(difficulty, 0)
    if diff <= 0 then return end
    AT.Grudge.OnBossKill(id, name, active and active.instanceName or instance,
        active and math.max(1, AT.Now() - active.startTs) or 0, diff, active)
end

function Season.OnEncounterEnd(encounterID, encounterName, difficultyID, _, success)
    if not AT.char then return end
    local eid = AT.SafeNumber(encounterID, 0)
    local ename = AT.SafeString(encounterName, "")
    local diffID = AT.SafeNumber(difficultyID, 0)
    local isWin = (AT.SafeNumber(success, 0) == 1)

    local active = AT.state.activeEncounter
    AT.state.activeEncounter = nil
    if eid <= 0 then return end
    if active and (active.encounterID ~= eid or active.difficultyID ~= diffID) then active = nil end
    local pullSec = (active and active.startTs) and math.max(1, AT.Now() - active.startTs) or 0
    local instName = (active and active.instanceName) or AT.SafeString(AT.SafeCall(GetInstanceInfo), "")

    if pullSec > 0 then
        AT.char.gold.instancedSeconds = (AT.char.gold.instancedSeconds or 0) + pullSec
    end

    -- Forward boss kill to Grudge Tracker (for old raids / rare drops)
    if isWin and AT.Grudge and AT.Grudge.OnBossKill then
        AT.Grudge.OnBossKill(eid, ename, instName, pullSec, diffID, active)
    end

    -- Track raid progression resilience (Normal=14, Heroic=15, Mythic=16)
    if diffID == 14 or diffID == 15 or diffID == 16 then
        local key = string.format("%d:%d", eid, diffID)
        local rec = AT.char.season.raidEncounters[key]
        if type(rec) ~= "table" then
            rec = {
                encounterID = eid,
                name = ename,
                instanceName = instName,
                difficultyID = diffID,
                diffShort = DIFFICULTY_SHORT[diffID] or "",
                wipes = 0,
                kills = 0,
                wipesBeforeFirstKill = 0,
                firstKillTs = 0,
                totalPullSec = 0,
                pulls = 0,
            }
            AT.char.season.raidEncounters[key] = rec
        end
        rec.pulls = rec.pulls + 1
        rec.totalPullSec = rec.totalPullSec + pullSec
        rec.pullHistory = rec.pullHistory or {}
        table.insert(rec.pullHistory, {
            ts = AT.Now(),
            date = AT.DateKey(),
            durationSec = pullSec,
            win = isWin,
        })
        while #rec.pullHistory > 30 do table.remove(rec.pullHistory, 1) end
        if isWin then
            local wasFirst = (rec.kills == 0)
            rec.kills = rec.kills + 1
            if wasFirst then
                rec.firstKillTs = AT.Now()
                rec.wipesBeforeFirstKill = rec.wipes
                if rec.wipes >= 3 then
                    local title = string.format("★ 团本首杀：%s (%s)", ename, rec.diffShort)
                    local detail = string.format("开荒灭 %d 把终首杀 · 累计耗时 %s", rec.wipes, AT.FormatDuration(rec.totalPullSec))
                    AT.AddTimeline("raid", title, detail, false)
                    if AT.HUD and AT.HUD.ShowBanner then
                        AT.HUD.ShowBanner(title, detail, "purple")
                    end
                end
            end
        else
            rec.wipes = rec.wipes + 1
        end
    end
    AT.ScheduleRefresh()
end

function Season.CheckDelveState()
    if not C_DelvesUI or type(C_DelvesUI.HasActiveDelve) ~= "function" then
        return false
    end
    local active = AT.SafeBool(AT.SafeCall(C_DelvesUI.HasActiveDelve)) == true
    if active and not AT.state.inDelve then
        AT.state.inDelve = true
        AT.state.delveDeaths = 0
        AT.state.delveStartTs = AT.Now()
    elseif not active and AT.state.inDelve then
        AT.state.inDelve = false
    end
    return active
end

function Season.OnDelveDeath()
    if AT.state.inDelve then
        AT.state.delveDeaths = (AT.state.delveDeaths or 0) + 1
    end
end

function Season.OnScenarioCompleted()
    if not AT.char then return end
    if AT.state.inDelve or Season.CheckDelveState() then
        local d = AT.char.season.delves
        local durSec = (AT.state.delveStartTs and AT.state.delveStartTs > 0) and (AT.Now() - AT.state.delveStartTs) or 0
        local zeroDeath = (AT.state.delveDeaths or 0) == 0
        d.completedSinceInstall = (d.completedSinceInstall or 0) + 1
        if zeroDeath then
            d.t11ZeroDeathSinceInstall = (d.t11ZeroDeathSinceInstall or 0) + 1
        end
        if durSec > 0 then
            AT.char.gold.instancedSeconds = (AT.char.gold.instancedSeconds or 0) + durSec
        end
        local zone = AT.SafeString(AT.SafeCall(GetRealZoneText), "地下堡")
        table.insert(d.log, 1, {
            ts = AT.Now(),
            zone = zone,
            durationSec = durSec,
            deaths = AT.state.delveDeaths or 0,
            zeroDeath = zeroDeath,
        })
        while #d.log > 40 do table.remove(d.log) end
        AT.state.inDelve = false
        AT.state.delveDeaths = 0
        Season.RefreshL1()
        AT.ScheduleRefresh()
    end
end

function Season.RecordWeeklySnapshot()
    if not AT.char then return end
    local wk = AT.WeekKey()
    local list = AT.char.season.weeklySnapshots
    local existing = nil
    for _, snap in ipairs(list) do
        if snap.weekKey == wk then
            existing = snap
            break
        end
    end
    local score = AT.char.season.score or 0
    local ilvl = AT.char.meta.ilvl or 0
    local gold = AT.char.gold.current or 0
    local vaultUnlocked = AT.char.vault.unlockedCount or 0
    if existing then
        existing.score = math.max(existing.score or 0, score)
        existing.ilvl = math.max(existing.ilvl or 0, ilvl)
        existing.gold = gold
        existing.vaultUnlocked = math.max(existing.vaultUnlocked or 0, vaultUnlocked)
        existing.ts = AT.Now()
    else
        table.insert(list, {
            weekKey = wk,
            ts = AT.Now(),
            score = score,
            ilvl = ilvl,
            gold = gold,
            vaultUnlocked = vaultUnlocked,
        })
        while #list > 26 do
            table.remove(list, 1)
        end
    end
end

-- ============================================================================
-- 3. L3 Deterministic Algorithms (Transparent Formulas, Zero Fabrication)
-- ============================================================================

-- Get sorted list of the 8 seasonal maps
function Season.GetSortedMaps(char)
    char = char or AT.char
    local out = {}
    if not char or not char.season or not char.season.maps then return out end
    for _, m in pairs(char.season.maps) do
        table.insert(out, m)
    end
    table.sort(out, function(a, b)
        if (a.bestScore or 0) ~= (b.bestScore or 0) then
            return (a.bestScore or 0) > (b.bestScore or 0)
        end
        return (a.name or "") < (b.name or "")
    end)
    return out
end

-- L3 Algorithm: Lucky Map (福地本) vs Curse Map (克星本)
function Season.GetLuckyAndCurse(char)
    char = char or AT.char
    local maps = Season.GetSortedMaps(char)
    local lucky, curse = nil, nil
    for _, m in ipairs(maps) do
        if (m.runsTotal or 0) >= 3 then
            local rate = (m.runsTimed or 0) / math.max(1, m.runsTotal)
            local margin = 0
            if m.bestOnTime and (m.timeLimit or 0) > 0 and (m.bestDurationSec or 0) > 0 then
                margin = (m.timeLimit - m.bestDurationSec) / m.timeLimit
            end
            local metric = rate * 100 + margin * 20
            if not lucky or metric > lucky.metric then
                lucky = { mapID = m.mapID, name = m.name, rate = rate * 100, metric = metric }
            end
            if not curse or metric < curse.metric then
                curse = { mapID = m.mapID, name = m.name, rate = rate * 100, metric = metric }
            end
        end
    end
    if lucky and curse and lucky.mapID == curse.mapID then
        curse = nil
    end
    return lucky, curse
end

-- L3 Algorithm: Shortest-Path M+ Score Upgrade Suggestions (短板提分)
-- Deterministic: finds lowest-score seasonal maps and calculates estimated next-level gain
-- using standard Blizzard single-key level scaling (~15 pts per +1 level above +2, ~18 pts for unattempted).
function Season.GetUpgradeSuggestions(char)
    char = char or AT.char
    local maps = Season.GetSortedMaps(char)
    if #maps == 0 then return {} end
    local copy = {}
    for i = 1, #maps do copy[i] = maps[i] end
    table.sort(copy, function(a, b)
        return (a.bestScore or 0) < (b.bestScore or 0)
    end)
    local out = {}
    local topAvg = 0
    local countTop = math.min(4, #maps)
    for i = 1, countTop do
        topAvg = topAvg + (maps[i].bestScore or 0)
    end
    topAvg = countTop > 0 and (topAvg / countTop) or 0

    for i = 1, math.min(2, #copy) do
        local m = copy[i]
        local curLv = m.bestLevel or 0
        local targetLv = math.max(2, curLv + 1)
        local estGain
        if curLv == 0 then
            estGain = 140
        else
            local gap = math.max(12, math.min(24, math.floor((topAvg - (m.bestScore or 0)) * 0.65) + 12))
            estGain = gap
        end
        out[i] = {
            mapID = m.mapID,
            name = m.name,
            currentLevel = curLv,
            targetLevel = targetLv,
            estGain = estGain,
        }
    end
    return out
end

-- L3 Algorithm: Golden Premade Synergy Top N
-- Formula: winGain = teammateTimedRate - playerGlobalTimedRate (unlocked at >= 5 runs together)
-- Day-1 cold-start fallback: shows L1 GetSeasonBestForMap members cleanly labeled as L1 fallback.
function Season.GetPremadeSynergy(char, limit)
    char = char or AT.char
    limit = limit or 5
    if not char or not char.season then return {}, false end
    local s = char.season
    local globalRate = (s.runsTotal or 0) > 0 and ((s.runsTimed or 0) / s.runsTotal * 100) or 0

    local l2List = {}
    for _, tm in pairs(s.teammates or {}) do
        if (tm.runs or 0) > 0 then
            local rate = (tm.timed or 0) / tm.runs * 100
            local gain = (tm.runs >= 5 and (s.runsTotal or 0) >= 5) and (rate - globalRate) or nil
            local synergyScore = (tm.timed or 0) * (rate / 100) * (1 + (tm.highestKey or 0) * 0.03)
            table.insert(l2List, {
                name = tm.name,
                classFile = tm.classFile,
                runs = tm.runs,
                timed = tm.timed,
                rate = rate,
                winGain = gain,
                durationSec = tm.durationSec or 0,
                highestKey = tm.highestKey or 0,
                synergyScore = synergyScore,
                isL1Fallback = false,
            })
        end
    end

    if #l2List > 0 then
        table.sort(l2List, function(a, b)
            if a.runs ~= b.runs then return a.runs > b.runs end
            return a.synergyScore > b.synergyScore
        end)
        while #l2List > limit do table.remove(l2List) end
        return l2List, false
    end

    -- Day-1 L1 Fallback from GetSeasonBestForMap members
    local seen = {}
    local l1List = {}
    for _, m in pairs(s.maps or {}) do
        for _, mem in ipairs(m.bestMembers or {}) do
            if mem.name and mem.name ~= "" then
                local entry = seen[mem.name]
                if not entry then
                    entry = {
                        name = mem.name,
                        runs = 0,
                        timed = 0,
                        rate = 100,
                        winGain = nil,
                        durationSec = 0,
                        highestKey = 0,
                        isL1Fallback = true,
                    }
                    seen[mem.name] = entry
                    table.insert(l1List, entry)
                end
                entry.runs = entry.runs + 1
                if m.bestOnTime then entry.timed = entry.timed + 1 end
                if (m.bestLevel or 0) > entry.highestKey then entry.highestKey = m.bestLevel end
            end
        end
    end
    table.sort(l1List, function(a, b)
        if a.runs ~= b.runs then return a.runs > b.runs end
        return a.highestKey > b.highestKey
    end)
    while #l1List > limit do table.remove(l1List) end
    return l1List, true
end

-- L3 Algorithm: Hardest Raid Bosses (团本开荒最硬骨头)
function Season.GetHardestBosses(char, limit)
    char = char or AT.char
    limit = limit or 5
    local out = {}
    if not char or not char.season then return out end
    for _, rec in pairs(char.season.raidEncounters or {}) do
        if (rec.pulls or 0) > 0 then
            table.insert(out, rec)
        end
    end
    table.sort(out, function(a, b)
        local wa = (a.kills > 0) and a.wipesBeforeFirstKill or a.wipes
        local wb = (b.kills > 0) and b.wipesBeforeFirstKill or b.wipes
        if wa ~= wb then return wa > wb end
        return (a.totalPullSec or 0) > (b.totalPullSec or 0)
    end)
    while #out > limit do table.remove(out) end
    return out
end

-- Weekly score progression data (or Day-1 L1 8-dungeon distribution fallback)
function Season.GetChartSeries(char)
    char = char or AT.char
    local snaps = (char and char.season and char.season.weeklySnapshots) or {}
    if #snaps >= 2 then
        local items = {}
        local startIdx = math.max(1, #snaps - 7)
        for i = startIdx, #snaps do
            local sn = snaps[i]
            local isLast = (i == #snaps)
            table.insert(items, {
                label = isLast and "本周" or ("W" .. tostring(i)),
                value = sn.score or 0,
                accent = isLast and "teal" or "gold",
                tooltipTitle = sn.weekKey or ("W" .. tostring(i)),
                tooltipLines = {
                    string.format("大秘境评分：%s", AT.FormatNumber(sn.score or 0)),
                    string.format("当时装等：%d", sn.ilvl or 0),
                    string.format("解锁低保：%d / 9 格", sn.vaultUnlocked or 0),
                },
            })
        end
        return items, "weekly"
    end

    -- Day-1 Honest L1 Fallback: 8-dungeon score bar chart
    local maps = Season.GetSortedMaps(char)
    local items = {}
    for i, m in ipairs(maps) do
        table.insert(items, {
            label = "#" .. tostring(i),
            value = m.bestScore or 0,
            accent = i <= 2 and "teal" or "gold",
            tooltipTitle = m.name or "",
            tooltipLines = {
                string.format("最高限时：+%d · %d 分", m.bestLevel or 0, m.bestScore or 0),
                string.format("场次：%d/%d 限时", m.runsTimed or 0, m.runsTotal or 0),
            },
        })
    end
    return items, "maps"
end

function Season.GetHighestPvPRating(char)
    char = char or AT.char
    local best, bestLabel = 0, ""
    if not char or not char.season or not char.season.pvp then return 0, "" end
    for _, b in pairs(char.season.pvp.brackets or {}) do
        if (b.rating or 0) > best then
            best = b.rating
            bestLabel = b.label or b.key or ""
        end
    end
    return best, bestLabel
end

function Season.GetWeeklyRaidSummaryText(char)
    char = char or AT.char
    local lockouts = (char and char.season and char.season.raidLockouts) or {}
    if #lockouts == 0 then
        return "本周未进本"
    end
    local parts = {}
    for i = 1, math.min(2, #lockouts) do
        local r = lockouts[i]
        table.insert(parts, string.format("%d/%d%s", r.killed or 0, r.total or 0, r.diffShort or ""))
    end
    return table.concat(parts, " · ")
end

-- ============================================================================
-- 4. Wave-2 Drilldowns: Single-Dungeon Chronicle, Teammate Dossier & Boss Curve
-- ============================================================================

function Season.GetDungeonChronicle(char, mapID)
    char = char or AT.char
    if not char or not char.season then return nil end
    local m = char.season.maps and char.season.maps[mapID]
    local runs = {}
    local partnerCounts = {}
    for _, r in ipairs(char.season.runLog or {}) do
        if r.mapID == mapID then
            table.insert(runs, r)
            for _, pn in ipairs(r.party or {}) do
                local pc = partnerCounts[pn] or { name = pn, runs = 0, timed = 0 }
                pc.runs = pc.runs + 1
                if r.onTime then pc.timed = pc.timed + 1 end
                partnerCounts[pn] = pc
            end
        end
    end
    local topPartners = {}
    for _, pc in pairs(partnerCounts) do table.insert(topPartners, pc) end
    table.sort(topPartners, function(a, b) return a.runs > b.runs end)
    while #topPartners > 4 do table.remove(topPartners) end
    return {
        map = m,
        runs = runs,
        topPartners = topPartners,
    }
end

function Season.GetTeammateDossier(char, teammateName)
    char = char or AT.char
    if not char or not char.season or not teammateName then return nil end
    local tm = char.season.teammates and char.season.teammates[teammateName]
    local runs = {}
    local byMap = {}
    for _, r in ipairs(char.season.runLog or {}) do
        local found = false
        for _, pn in ipairs(r.party or {}) do
            if pn == teammateName then found = true; break end
        end
        if found then
            table.insert(runs, r)
            local mn = r.mapName or ("#" .. tostring(r.mapID or 0))
            local bm = byMap[mn] or { name = mn, runs = 0, timed = 0 }
            bm.runs = bm.runs + 1
            if r.onTime then bm.timed = bm.timed + 1 end
            byMap[mn] = bm
        end
    end
    local mapList = {}
    for _, bm in pairs(byMap) do table.insert(mapList, bm) end
    table.sort(mapList, function(a, b) return a.runs > b.runs end)

    local globalRate = (char.season.runsTotal or 0) > 0 and ((char.season.runsTimed or 0) / char.season.runsTotal * 100) or 0
    local tmRate = (tm and tm.runs and tm.runs > 0) and (tm.timed / tm.runs * 100) or 0
    return {
        name = teammateName,
        tm = tm,
        runs = runs,
        mapList = mapList,
        winGain = (tm and (tm.runs or 0) >= 5 and (char.season.runsTotal or 0) >= 5) and (tmRate - globalRate) or nil,
        note = tm and tm.note or "",
    }
end

function Season.SetTeammateNote(char, teammateName, noteText)
    char = char or AT.char
    if not char or not char.season or not char.season.teammates then return false end
    local tm = char.season.teammates[teammateName]
    if not tm then return false end
    tm.note = AT.SafeString(noteText, ""):gsub("^%s+", ""):gsub("%s+$", "")
    AT.ScheduleRefresh()
    return true
end
