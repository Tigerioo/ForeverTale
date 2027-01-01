-- Weekly drop eligibility is character-, boss- and difficulty-specific.
-- A saved raid lock proves a lockout, not that the player was there for a kill.
local _, AT = ...
local G = AT.Grudge
local labels = { [6] = "25人英雄", [14] = "普通", [15] = "英雄", [16] = "史诗", [17] = "随机" }
local weeklyRaid = { [3] = true, [4] = true, [5] = true, [6] = true, [7] = true,
    [9] = true, [14] = true, [15] = true, [16] = true, [17] = true }

function G.TracksWeeklyCD(t)
    return t and not t.won and (t.npcID or 0) == 0 and (t.instance or "") ~= ""
        and t.difficultyID ~= 1 and t.difficultyID ~= 2 and t.difficultyID ~= 8
        and ((t.encounterID or 0) > 0 or (t.boss or "") ~= "")
end

local function Difficulties(t)
    local p = G.GetPreset(t)
    if p and p.difficulties and (t.difficultyID or 0) == 0 then return p.difficulties end
    return { (p and p.difficultyID) or t.difficultyID or 0 }
end

-- Zero is an explicit name-only rule. Nil means the difficulty is ineligible.
function G.EncounterForDifficulty(t, diff)
    local p = G.GetPreset(t)
    local required = (p and p.difficultyID) or t.difficultyID or 0
    if required > 0 and required ~= diff then return end
    if p and p.difficulties then
        if diff < 14 or diff > 17 then return end
        -- G.M.O.D. drops from Jaina in Raid Finder and Mekkatorque elsewhere.
        if p.id == "gmod" and diff == 17 then return 2281 end
    end
    return t.encounterID or 0
end

local function Current(t, ck, wk)
    local cds = AT.root.grudge.weeklyCDs
    local cd = cds[ck]
    if not cd or cd.weekKey ~= wk or not cd.targets then
        -- Pre-0.4.4 "instances" was a set of names, never evidence of a boss kill.
        cd = { weekKey = wk, targets = {} }
        cds[ck] = cd
    end
    cd.targets[t.id] = cd.targets[t.id] or {}
    return cd.targets[t.id]
end

function G.AcceptKill(t, diff)
    if not G.TracksWeeklyCD(t) then return true end
    local states = Current(t, AT.charKey, AT.WeekKey())
    -- A saved lock predating the pull means a repeat kill had no loot roll.
    -- Never apply a weekly cap to repeatable dungeons. For custom encounters
    -- without a difficulty filter, count separate raid difficulties separately.
    if weeklyRaid[diff] and (states[diff] == "kill" or states[diff] == "locked") then return false end
    states[diff] = "kill"
    if Difficulties(t)[1] == 0 then states[0] = "kill" end
    return true
end

function G.GetWeeklyCDState(t, ck, wk)
    if not G.TracksWeeklyCD(t) then return end
    local cd = AT.root.grudge.weeklyCDs[ck]
    local states = cd and cd.weekKey == (wk or AT.WeekKey()) and cd.targets and cd.targets[t.id]
    local diffs = Difficulties(t)
    if #diffs == 1 then
        local state = states and states[diffs[1]]
        local status = (state == "kill" or state == "locked") and "done" or state == "open" and "available" or "unknown"
        return status, labels[diffs[1]]
    end
    local done, available = {}, false
    for _, d in ipairs(diffs) do
        local state = states and states[d]
        if state == "kill" or state == "locked" then
            done[#done + 1] = labels[d] or tostring(d)
        elseif state == "open" then
            available = true
        end
    end
    local note = #done > 0 and ("已刷 " .. table.concat(done, "、")) or "随机、普通、英雄、史诗"
    if #done == #diffs then return "done", note end
    return available and "available" or "unknown", note
end

function G.GetWeeklyWarbandCDStatus(t)
    local wk, done, total, available = AT.WeekKey(), 0, 0, 0
    for ck in pairs(AT.root.characters) do
        local state = G.GetWeeklyCDState(t, ck, wk)
        if state then total = total + 1 end
        if state == "done" then done = done + 1 end
        if state == "available" then available = available + 1 end
    end
    return done, total, available, total - done - available
end

-- Only a matching, dated win in the character's own old seasonal log can
-- recover an attempt. Never infer wins from lifetime statistics or raid IDs.
local function Recover(t, ck, rec, diff, start, cutoff, wk, used)
    local states = Current(t, ck, wk)
    if states[diff] == "kill" then return end
    for _, pull in ipairs(rec.pullHistory or {}) do
        local ts = pull.ts
        if pull.win and ts and ts >= start and ts <= cutoff then
            states[diff] = "kill"
            if not t.startedAt or ts < t.startedAt then return end
            local manual
            for _, h in ipairs(t.history or {}) do
                if h.charKey == ck and (h.ts or 0) >= start and not used[h] then
                    if h.source == "manual" then manual = h
                    elseif h.source ~= "recovered" and math.abs(h.ts - ts) <= 3 then used[h] = true; return end
                end
            end
            if manual then used[manual] = true; return end
            G.RecordAttempt(t, pull.durationSec, "recovered", { charKey = ck, ts = ts })
            return
        end
    end
end

-- One migration on first journal open. Later additions can still use existing
-- logs to establish a lock, but never for attempts made before tracking began.
function G.RecoverWeeklyKills(added)
    local g = AT.root.grudge
    if not added and g.recoveredWeeklyKills then return end
    local rem = AT.SafeNumber(AT.SafeCall(C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset), 0)
    if rem <= 0 or rem > 604800 then return end
    local now, wk = AT.Now(), AT.WeekKey()
    for _, t in ipairs(added and { added } or g.targets) do
        if G.TracksWeeklyCD(t) then
            local used = {}
            for _, diff in ipairs(Difficulties(t)) do
                local id = G.EncounterForDifficulty(t, diff)
                if id and id > 0 and diff >= 14 and diff <= 16 then
                    local key = id .. ":" .. diff
                    for ck, char in pairs(AT.root.characters) do
                        local log = char.season and char.season.raidEncounters
                        if log and log[key] then
                            local cutoff = added and now or AT.state.sessionStart
                            Recover(t, ck, log[key], diff, now + rem - 604800, cutoff, wk, used)
                        end
                    end
                end
            end
        end
    end
    if not added then g.recoveredWeeklyKills = true end
end

-- The second result of GetSavedInstanceEncounterInfo is an icon, not an ID.
-- Use the name only within the correct instance and difficulty.
local function SavedBoss(row, t, p, diff)
    if not row.bosses then
        row.bosses = {}
        for j = 1, row.total do
            local name, _, killed = AT.SafeCall(GetSavedInstanceEncounterInfo, row.index, j)
            name = AT.SafeString(name, "")
            if name ~= "" then row.bosses[name] = AT.SafeBool(killed) end
        end
    end
    if p and p.id == "gmod" then
        if diff == 17 then return row.bosses["吉安娜·普罗德摩尔"] or row.bosses["Lady Jaina Proudmoore"] end
        return row.bosses["大工匠梅卡托克"] or row.bosses["High Tinker Mekkatorque"]
    end
    if row.bosses[t.boss] ~= nil then return row.bosses[t.boss] end
    for _, name in ipairs(p and p.bossAliases or {}) do
        if row.bosses[name] ~= nil then return row.bosses[name] end
    end
end

local function Query(t, p, diff, rows, synced, complete)
    local id = G.EncounterForDifficulty(t, diff)
    local map = p and p.mapID
    local lookup = C_RaidLocks and C_RaidLocks.IsEncounterComplete
    local direct
    if map and id and id > 0 and diff > 0 then
        direct = AT.SafeBool(AT.SafeCall(lookup, map, id, diff))
        if direct then return "locked" end
    end
    local found, open = false, false
    for _, row in ipairs(rows) do
        local same = row.name == t.instance
        if map and row.mapID > 0 then same = map == row.mapID end
        if same and (diff == 0 or row.difficultyID == diff) then
            found = true
            local killed
            if id and id > 0 and row.mapID > 0 and (not map or diff == 0) then
                killed = AT.SafeBool(AT.SafeCall(lookup, row.mapID, id, row.difficultyID))
            end
            if not killed then killed = SavedBoss(row, t, p, row.difficultyID) end
            if killed then return "locked" end
            if killed == false then open = true end
        end
    end
    if open or (synced and ((not found and complete) or direct == false)) then return "open" end
end

function G.SyncWeeklyCDs(rows, synced, complete)
    local wk = AT.WeekKey()
    for _, t in ipairs(AT.root.grudge.targets) do
        if G.TracksWeeklyCD(t) then
            local states = Current(t, AT.charKey, wk)
            local p = G.GetPreset(t)
            for _, diff in ipairs(Difficulties(t)) do
                -- Empty or delayed server data must not erase a confirmed kill.
                local active = AT.state.activeEncounter
                local inPull = active and active.difficultyID == diff
                    and active.encounterID == G.EncounterForDifficulty(t, diff)
                if not inPull and states[diff] ~= "kill" and states[diff] ~= "locked" then
                    states[diff] = Query(t, p, diff, rows, synced, complete) or states[diff]
                end
            end
        end
    end
end
