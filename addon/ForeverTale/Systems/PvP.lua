-- ForeverTale: Comprehensive 3-Pillar PvP Engine (World PvP / Battlegrounds / 1v1 Duels)
-- 100% zero CLEU, zero taint, zero idle OnUpdate.
-- Captures:
--   1. Universal Honor Kills (BOTH Battlegrounds & Open World) via CHAT_MSG_COMBAT_HONOR_GAIN + GetPVPLifetimeStats delta fallback
--   2. Battleground & Arena Match History (via LiveScene finalization + GetBattlefieldWinner)
--   3. 1v1 Duel Records & 9-Class Matchup Win Rates (via DUEL_REQUESTED + CHAT_MSG_SYSTEM)
--   4. Official Blizzard PvP Career Statistics, Reputations & Heritage Mastery synthesis

local _, AC = ...
local L = AC.L

local PvP = {}
AC.PvP = PvP

local MAX_KILLS_STORED = 400
local MAX_MATCHES_STORED = 250
local MAX_DUELS_STORED = 300

local lastChatHonorAt = 0
local pendingDeltaSync = false
local lastDuelTarget = nil -- { name, shortName, classToken, className, level, seenAt }

local CLASSIC_CLASSES = {
    { token = "WARRIOR", name = "战士" },
    { token = "MAGE",    name = "法师" },
    { token = "ROGUE",   name = "盗贼" },
    { token = "PRIEST",  name = "牧师" },
    { token = "WARLOCK", name = "术士" },
    { token = "HUNTER",  name = "猎人" },
    { token = "DRUID",   name = "德鲁伊" },
    { token = "PALADIN", name = "圣骑士" },
    { token = "SHAMAN",  name = "萨满祭司" },
}
PvP.CLASSIC_CLASSES = CLASSIC_CLASSES

local BG_DEFS = {
    {
        key = "wsg",
        name = "战歌峡谷",
        enName = "Warsong Gulch",
        aliases = { "战歌峡谷", "战歌", "warsong gulch", "warsong" },
        allianceRep = { "银翼要塞", "Silverwing Sentinels" },
        hordeRep = { "战歌氏族", "Warsong Outriders" },
        masteryKeys = { "战歌峡谷主宰", "Master of Warsong Gulch" },
        icon = "Interface\\Icons\\INV_BannerPVP_02",
    },
    {
        key = "ab",
        name = "阿拉希盆地",
        enName = "Arathi Basin",
        aliases = { "阿拉希盆地", "arathi basin" },
        allianceRep = { "阿拉索联军", "The League of Arathor" },
        hordeRep = { "污染者", "The Defilers" },
        masteryKeys = { "阿拉希盆地主宰", "Master of Arathi Basin" },
        icon = "Interface\\Icons\\INV_Jewelry_Amulet_07",
    },
    {
        key = "av",
        name = "奥特兰克山谷",
        enName = "Alterac Valley",
        aliases = { "奥特兰克山谷", "奥山", "alterac valley" },
        allianceRep = { "雷矛卫队", "Stormpike Guard" },
        hordeRep = { "霜狼氏族", "Frostwolf Clan" },
        masteryKeys = { "奥特兰克山谷主宰", "Master of Alterac Valley" },
        icon = "Interface\\Icons\\INV_Jewelry_Necklace_21",
    },
}
PvP.BG_DEFS = BG_DEFS

local function DedupKillPairs(kills)
    if type(kills) ~= "table" or #kills < 2 then return end
    local i = 2
    while i <= #kills do
        local prev = kills[i - 1]
        local cur = kills[i]
        local dt = math.abs((cur.ts or 0) - (prev.ts or 0))
        local samePlace = (prev.isBg == cur.isBg) and ((prev.zone or "") == (cur.zone or ""))
        local oneApiZero = (prev.source == "api_delta" and (prev.honor or 0) == 0 and cur.source == "chat")
            or (cur.source == "api_delta" and (cur.honor or 0) == 0 and prev.source == "chat")
        if dt <= 2 and samePlace and oneApiZero then
            -- Keep the richer "chat" record and drop the duplicate zero-honor api_delta record
            if prev.source == "api_delta" then
                if (cur.classToken or "") == "" and (prev.classToken or "") ~= "" then
                    cur.classToken, cur.className = prev.classToken, prev.className
                end
                table.remove(kills, i - 1)
            else
                table.remove(kills, i)
            end
        else
            i = i + 1
        end
    end
end

local function EnsurePvPDB(targetDB)
    local db = targetDB or AC.db
    if not db then return nil end
    db.pvpData = db.pvpData or {}
    local p = db.pvpData
    p.kills = p.kills or {}
    if not p._dedupedV162 then
        DedupKillPairs(p.kills)
        p._dedupedV162 = true
    end
    p.matches = p.matches or {}
    p.duels = p.duels or {}
    p.duelStreak = p.duelStreak or 0
    p.duelBestStreak = p.duelBestStreak or 0
    return p
end

local function TrimOldest(arr, maxLen)
    while #arr > maxLen do
        table.remove(arr, 1)
    end
end

local function StripNameClean(raw)
    if type(raw) ~= "string" then return "" end
    local s = raw:match("^%s*(.-)%s*$") or ""
    -- Strip color codes or trailing rank/parenthetical suffixes if captured
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    s = s:gsub("^%[(.-)%]$", "%1")
    s = s:match("^([^%-]+)") or s
    return (s:match("^%s*(.-)%s*$")) or ""
end

local function IsSelfPlayerName(candidate)
    local c = StripNameClean(candidate):lower()
    if c == "" then return false end
    local full, short = "", ""
    if AC.GetUnitFullNameSafe then
        full, short = AC.GetUnitFullNameSafe("player")
    else
        full = AC.SafeString(AC.SafeCall(UnitName, "player"), "")
        short = full
    end
    local fLow = StripNameClean(full):lower()
    local sLow = StripNameClean(short):lower()
    if fLow ~= "" and (c == fLow or c == sLow) then return true end
    local dbName = (AC.db and AC.db.meta and AC.db.meta.name) or ""
    if dbName ~= "" and c == StripNameClean(dbName):lower() then return true end
    return false
end

function PvP.ClassifyBattleground(name, isArena)
    if isArena then return "arena" end
    local low = (type(name) == "string" and name:lower()) or ""
    if low == "" then return "other" end
    for _, def in ipairs(BG_DEFS) do
        for _, al in ipairs(def.aliases) do
            if low:find(al:lower(), 1, true) then
                return def.key
            end
        end
    end
    if low:find("竞技场", 1, true) or low:find("arena", 1, true) then
        return "arena"
    end
    return "other"
end

-- ============================================================================
-- 1. Universal Honor Kill Parser (Open World + Battlegrounds + API Delta Fallback)
-- ============================================================================

local HONOR_PATTERNS = {
    "^(.-)死亡了，荣誉击杀",
    "^(.-)死亡，荣誉击杀",
    "^(.-)死亡.-荣誉击杀",
    "^(.-)阵亡.-荣誉击杀",
    "^(.+) dies, honorable kill",
}

local function CompileBlizzPattern(gStr)
    if type(gStr) ~= "string" or gStr == "" then return nil end
    local pat = gStr
        :gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
        :gsub("%%%%%d+%%%$s", "(.-)")
        :gsub("%%%%%d+%%%$d", "(%%d+)")
        :gsub("%%%%s", "(.-)")
        :gsub("%%%%d", "(%%d+)")
    return "^" .. pat
end

for _, gName in ipairs({ "COMBATLOG_HONORGAIN", "COMBATLOG_HONORGAIN_NO_RANK", "COMBATLOG_HONORGAIN_EXHAUSTION1" }) do
    local compiled = CompileBlizzPattern(_G[gName])
    if compiled then
        table.insert(HONOR_PATTERNS, 1, compiled)
    end
end

function PvP.ParseHonorMessage(msg)
    if type(msg) ~= "string" or msg == "" then return nil, 0 end
    local victim = nil
    for i = 1, #HONOR_PATTERNS do
        local c1 = msg:match(HONOR_PATTERNS[i])
        if c1 and c1 ~= "" then
            victim = StripNameClean(c1)
            break
        end
    end
    local honor = tonumber(msg:match("荣誉值[%s:：]*([%d]+)"))
        or tonumber(msg:match("Estimated Honor Points:[%s]*([%d]+)"))
        or tonumber(msg:match("(%d+)%s*点荣誉"))
        or tonumber(msg:match("(%d+)%s*[Hh]onor"))
        or 0
    return victim, honor
end

local function QueryCurrentPvPPlace()
    local isBg = false
    local placeName = ""
    if type(IsInInstance) == "function" then
        local ok, inInst, instType = pcall(IsInInstance)
        if ok and inInst and (instType == "pvp" or instType == "arena") then
            isBg = true
            if type(GetInstanceInfo) == "function" then
                local okI, nm = pcall(GetInstanceInfo)
                if okI then placeName = AC.SafeString(nm, "") end
            end
        end
    elseif AC.IsInOpenWorld and not AC.IsInOpenWorld() then
        isBg = true
    end
    if placeName == "" and AC.GetPlayerMapInfo then
        local _, z = AC.GetPlayerMapInfo()
        placeName = z or ""
    end
    if placeName == "" then
        placeName = isBg and L["战场"] or L["艾泽拉斯"]
    end
    return isBg, placeName
end

local function LookupTargetClassForName(victimName)
    if not victimName or victimName == "" then return "", "" end
    local vLow = StripNameClean(victimName):lower()
    for _, unit in ipairs({ "target", "mouseover", "focus" }) do
        if type(UnitExists) == "function" and AC.SafeBool(AC.SafeCall(UnitExists, unit)) == true
            and AC.SafeBool(AC.SafeCall(UnitIsPlayer, unit)) == true then
            local full, short
            if AC.GetUnitFullNameSafe then
                full, short = AC.GetUnitFullNameSafe(unit)
            else
                full = AC.SafeString(AC.SafeCall(UnitName, unit), "")
                short = full
            end
            if StripNameClean(full):lower() == vLow or (short ~= "" and StripNameClean(short):lower() == vLow) then
                local cLoc, cTok = AC.SafeCall(UnitClass, unit)
                return AC.SafeString(cTok, ""), AC.SafeString(cLoc, "")
            end
        end
    end
    return "", ""
end

local function AppendKillRecord(victimName, honor, source, classToken, className, victimInfo)
    local p = EnsurePvPDB()
    if not p then return nil end
    local isBg, placeName = QueryCurrentPvPPlace()
    local now = AC.Now()
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db and AC.db.summary and AC.db.summary.currentLevel) or 1)

    local info = victimInfo
    if not info and AC.Rivals and AC.Rivals.ResolveRecentVictim then
        local hint = (victimName and victimName ~= "" and victimName ~= L["敌对阵营玩家"]) and victimName or nil
        info = AC.Rivals.ResolveRecentVictim(hint)
    end
    local finalName = (victimName and victimName ~= "" and victimName ~= L["敌对阵营玩家"]) and victimName
        or (info and info.name)
        or L["敌对阵营玩家"]
    local cTok = (classToken and classToken ~= "") and classToken or (info and info.classToken) or ""
    local cLoc = (className and className ~= "") and className or (info and info.className) or ""
    if cTok == "" and finalName ~= "" and finalName ~= L["敌对阵营玩家"] then
        cTok, cLoc = LookupTargetClassForName(finalName)
    end
    local vLevel = (info and info.level and info.level > 0) and info.level or 0
    local vRace = (info and info.race) or ""
    local vGuild = (info and info.guild) or ""

    -- Merge in-place if a zero-honor api_delta record was just written within 3s for this exact kill!
    local lastRec = p.kills[#p.kills]
    if source == "chat" and lastRec and lastRec.source == "api_delta" and (lastRec.honor or 0) == 0
        and lastRec.isBg == isBg and (now - (lastRec.ts or 0)) <= 3 then
        lastRec.honor = tonumber(honor) or 0
        lastRec.source = "chat"
        if finalName ~= L["敌对阵营玩家"] then lastRec.victimName = finalName end
        if cTok ~= "" then lastRec.classToken = cTok; lastRec.className = cLoc end
        if vLevel > 0 then lastRec.victimLevel = vLevel end
        if vRace ~= "" then lastRec.victimRace = vRace end
        if vGuild ~= "" then lastRec.victimGuild = vGuild end
        if AC.RefreshUI and AC.uiFrame and AC.uiFrame:IsShown() then AC.RefreshUI() end
        return lastRec
    end

    local rec = {
        id = AC.NextEventId and AC.NextEventId() or now,
        ts = now,
        level = lv,
        isBg = isBg,
        bgKey = isBg and PvP.ClassifyBattleground(placeName, false) or nil,
        zone = placeName,
        victimName = finalName,
        classToken = cTok,
        className = cLoc,
        victimLevel = vLevel,
        victimRace = vRace,
        victimGuild = vGuild,
        honor = tonumber(honor) or 0,
        source = source or "chat",
    }
    table.insert(p.kills, rec)
    TrimOldest(p.kills, MAX_KILLS_STORED)
    if AC.RefreshUI and AC.uiFrame and AC.uiFrame:IsShown() then
        AC.RefreshUI()
    end
    return rec
end

function PvP.OnHonorGain(msg)
    if not AC.IsSafeValue(msg) or type(msg) ~= "string" then return false end
    local victim, honor = PvP.ParseHonorMessage(msg)
    if (not victim or victim == "") and honor <= 0 then
        if not msg:find("荣誉击杀", 1, true) and not msg:lower():find("honorable kill", 1, true) then
            return false
        end
    end
    lastChatHonorAt = AC.Now()
    local p = EnsurePvPDB()
    if p and type(GetPVPLifetimeStats) == "function" then
        local ok, hk = pcall(GetPVPLifetimeStats)
        if ok and AC.IsSafeValue(hk) and type(hk) == "number" then
            p.lastLifetimeHK = math.max(p.lastLifetimeHK or 0, hk)
        end
    end
    local info = (AC.Rivals and AC.Rivals.ResolveRecentVictim) and AC.Rivals.ResolveRecentVictim(victim) or nil
    AppendKillRecord(victim, honor, "chat", nil, nil, info)
    return true
end

function PvP.SyncLifetimeHKDelta()
    local p = EnsurePvPDB()
    if not p or type(GetPVPLifetimeStats) ~= "function" then return 0 end
    local ok, rawHk = pcall(GetPVPLifetimeStats)
    if not ok or not AC.IsSafeValue(rawHk) or type(rawHk) ~= "number" or rawHk < 0 then
        return 0
    end
    if p.lastLifetimeHK == nil then
        p.lastLifetimeHK = rawHk
        return 0
    end
    local delta = rawHk - p.lastLifetimeHK
    if delta > 0 then
        p.lastLifetimeHK = rawHk
        -- If chat parser didn't already log this kill within the last 4s, backfill accurately with victim lookup!
        if (AC.Now() - lastChatHonorAt) >= 4 then
            local capDelta = math.min(delta, 10)
            local resolved = (capDelta == 1 and AC.Rivals and AC.Rivals.ResolveRecentVictim) and AC.Rivals.ResolveRecentVictim(nil) or nil
            for idx = 1, capDelta do
                local vInfo = (idx == 1) and resolved or nil
                AppendKillRecord(vInfo and vInfo.name or L["敌对阵营玩家"], 0, "api_delta", nil, nil, vInfo)
            end
            if resolved and AC.Rivals and AC.Rivals.RecordWorldKill then
                AC.Rivals.RecordWorldKill(resolved.name, resolved)
            end
        end
        return delta
    end
    return 0
end

-- ============================================================================
-- 2. Battleground / Arena Match History Archive (Called by LiveScene on Exit)
-- ============================================================================

function PvP.RecordMatch(run)
    if not run or run.kind ~= "pvp" then return nil end
    local p = EnsurePvPDB()
    if not p then return nil end

    local now = AC.Now()
    local elapsed = (run.bgRunSec and run.bgRunSec > 0) and run.bgRunSec or math.max(1, now - (run.startedAt or now))
    local kb = run.killingBlows or 0
    local hk = run.honorableKills or 0
    local deaths = run.deaths or 0
    local honor = math.max(run.honorGained or 0, run.honorFromChat or 0)
    local dmg = run.damageDone or 0
    local heal = run.healingDone or 0
    local meaningful = (elapsed >= 30) or (kb > 0) or (hk > 0) or (deaths > 0) or (honor > 0) or (dmg > 0) or (heal > 0)
    if not meaningful then return nil end

    local won = run.won -- true | false | nil (left early / undecided)
    if won == nil and type(GetBattlefieldWinner) == "function" then
        local okW, winner = pcall(GetBattlefieldWinner)
        if okW and AC.IsSafeValue(winner) and type(winner) == "number" then
            local myFac = AC.SafeString(AC.SafeCall(UnitFactionGroup, "player"), "")
            if myFac == "Horde" then
                won = (winner == 0)
            elseif myFac == "Alliance" then
                won = (winner == 1)
            end
        end
    end

    local nm = (run.name and run.name ~= "") and run.name or (run.isArena and L["竞技场"] or L["战场"])
    local rec = {
        id = AC.NextEventId and AC.NextEventId() or now,
        ts = now,
        bgKey = PvP.ClassifyBattleground(nm, run.isArena),
        name = nm,
        isArena = run.isArena == true,
        won = won,
        elapsedSec = elapsed,
        kb = kb,
        hk = hk,
        deaths = deaths,
        honor = honor,
        damage = dmg,
        healing = heal,
    }
    table.insert(p.matches, rec)
    TrimOldest(p.matches, MAX_MATCHES_STORED)
    if AC.RefreshUI and AC.uiFrame and AC.uiFrame:IsShown() then
        AC.RefreshUI()
    end
    return rec
end

-- ============================================================================
-- 3. 1v1 Duel Tracker (Zero CLEU! DUEL_REQUESTED + CHAT_MSG_SYSTEM)
-- ============================================================================

local DUEL_WIN_PATTERNS = {
    "^(.-)在决斗中战胜了(.-)[。!！%.]*$",
    "^(.+) has defeated (.+) in a duel[%!%.]*$",
}
local DUEL_FLEE_PATTERNS = {
    "^(.-)逃离了与(.-)的决斗[。!！%.]*$",
    "^(.+) has fled from (.+) in a duel[%!%.]*$",
}

local function CompileDuelPattern(gStr)
    if type(gStr) ~= "string" or gStr == "" then return nil end
    local pat = gStr
        :gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
        :gsub("%%%%1%%%$s", "(.+)")
        :gsub("%%%%2%%%$s", "(.+)")
        :gsub("%%%%s", "(.+)")
    return "^" .. pat .. "$"
end

if type(DUEL_WINNER_KNOCKOUT) == "string" then
    local p1 = CompileDuelPattern(DUEL_WINNER_KNOCKOUT)
    if p1 then table.insert(DUEL_WIN_PATTERNS, 1, p1) end
end
if type(DUEL_WINNER_RETREAT) == "string" then
    local p2 = CompileDuelPattern(DUEL_WINNER_RETREAT)
    if p2 then table.insert(DUEL_FLEE_PATTERNS, 1, p2) end
end

local function CacheDuelUnit(unit, explicitName)
    local name, short = "", ""
    if unit and type(UnitExists) == "function" and AC.SafeBool(AC.SafeCall(UnitExists, unit)) == true
        and AC.SafeBool(AC.SafeCall(UnitIsPlayer, unit)) == true
        and not (type(UnitIsUnit) == "function" and AC.SafeBool(AC.SafeCall(UnitIsUnit, "player", unit)) == true) then
        if AC.GetUnitFullNameSafe then
            name, short = AC.GetUnitFullNameSafe(unit)
        else
            name = AC.SafeString(AC.SafeCall(UnitName, unit), "")
            short = name
        end
        if name ~= "" then
            local cLoc, cTok = AC.SafeCall(UnitClass, unit)
            local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, unit), 0)
            lastDuelTarget = {
                name = name,
                shortName = short ~= "" and short or name,
                classToken = AC.SafeString(cTok, ""),
                className = AC.SafeString(cLoc, ""),
                level = lv,
                seenAt = AC.Now(),
            }
            return
        end
    end
    if type(explicitName) == "string" and explicitName ~= "" then
        local clean = StripNameClean(explicitName)
        if clean ~= "" and (not lastDuelTarget or StripNameClean(lastDuelTarget.name):lower() ~= clean:lower()) then
            lastDuelTarget = {
                name = clean,
                shortName = clean,
                classToken = "",
                className = "",
                level = 0,
                seenAt = AC.Now(),
            }
        end
    end
end

function PvP.ParseDuelSystemMessage(msg)
    if type(msg) ~= "string" or msg == "" then return nil, nil end
    for i = 1, #DUEL_WIN_PATTERNS do
        local w, l = msg:match(DUEL_WIN_PATTERNS[i])
        if w and l and w ~= "" and l ~= "" then
            return StripNameClean(w), StripNameClean(l)
        end
    end
    for i = 1, #DUEL_FLEE_PATTERNS do
        local fled, victor = msg:match(DUEL_FLEE_PATTERNS[i])
        if fled and victor and fled ~= "" and victor ~= "" then
            return StripNameClean(victor), StripNameClean(fled)
        end
    end
    return nil, nil
end

function PvP.OnSystemMessage(msg)
    if not AC.IsSafeValue(msg) or type(msg) ~= "string" then return false end
    if not msg:find("决斗", 1, true) and not msg:lower():find("duel", 1, true) then
        return false
    end
    local winner, loser = PvP.ParseDuelSystemMessage(msg)
    if not winner or not loser then return false end

    local iWon = IsSelfPlayerName(winner)
    local iLost = IsSelfPlayerName(loser)
    if not iWon and not iLost then return false end

    local p = EnsurePvPDB()
    if not p then return false end
    local opponent = iWon and loser or winner
    local oppLow = StripNameClean(opponent):lower()
    local cTok, cLoc = LookupTargetClassForName(opponent)
    if cTok == "" and lastDuelTarget and (AC.Now() - (lastDuelTarget.seenAt or 0)) <= 600 then
        if StripNameClean(lastDuelTarget.name):lower() == oppLow or StripNameClean(lastDuelTarget.shortName):lower() == oppLow then
            cTok = lastDuelTarget.classToken or ""
            cLoc = lastDuelTarget.className or ""
        end
    end

    if iWon then
        p.duelStreak = (p.duelStreak or 0) + 1
        if p.duelStreak > (p.duelBestStreak or 0) then
            p.duelBestStreak = p.duelStreak
        end
    else
        p.duelStreak = 0
    end

    local _, zone = AC.GetPlayerMapInfo()
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db and AC.db.summary and AC.db.summary.currentLevel) or 1)
    local rec = {
        id = AC.NextEventId and AC.NextEventId() or AC.Now(),
        ts = AC.Now(),
        opponent = opponent,
        classToken = cTok,
        className = cLoc,
        won = iWon,
        zone = (zone and zone ~= "") and zone or L["艾泽拉斯"],
        level = lv,
    }
    table.insert(p.duels, rec)
    TrimOldest(p.duels, MAX_DUELS_STORED)

    if iWon and AC.Audio and AC.Audio.Play then
        AC.Audio.Play("glory_revenge")
    end
    if AC.RefreshUI and AC.uiFrame and AC.uiFrame:IsShown() then
        AC.RefreshUI()
    end
    return true
end

-- ============================================================================
-- 4. Unified PvP Analytics Summary (for UI/Views/PvPView.lua & Sidebar Badge)
-- ============================================================================

local function FindStatByIdOrName(profile, id, nameSub)
    -- Zero-valued statistics are stored in statMap but omitted from the display list.
    local map = profile.statMap or {}
    local raw = map[id] or map[tostring(id)]
    if raw == nil then
        for _, st in ipairs(profile.statistics or {}) do
            if st.id == id then raw = st.value; break end
            if nameSub and type(st.name) == "string" and st.name:find(nameSub, 1, true) then raw = st.value end
        end
    end
    local parse = AC.Profile and AC.Profile.ParseCounter or AC.ReadCounter
    return raw, parse(raw)
end

local function FindBgReputation(reps, aliases)
    for _, r in ipairs(reps or {}) do
        local nm = (r.name or ""):lower()
        for _, al in ipairs(aliases or {}) do
            if nm == al:lower() or nm:find(al:lower(), 1, true) then
                return r
            end
        end
    end
    return nil
end

local function FindBgMastery(legacySnap, masteryKeys)
    for _, entry in pairs(legacySnap or {}) do
        local nm = (entry.name or ""):lower()
        for _, mk in ipairs(masteryKeys or {}) do
            if nm == mk:lower() or nm:find(mk:lower(), 1, true) then
                return entry
            end
        end
    end
    return nil
end

function PvP.GetSummary(charKey)
    local db, isLive = AC.Analytics.GetCharacterDB(charKey)
    db = db or {}
    if isLive and AC.Profile and AC.Profile.ScanAll and (not db.serverProfile or (db.serverProfile.updatedAt or 0) == 0) then
        pcall(AC.Profile.ScanAll)
    end
    local sp = db.serverProfile or {}
    local pvp = sp.pvp or {}
    local pdata = db.pvpData or { kills = {}, matches = {}, duels = {}, duelStreak = 0, duelBestStreak = 0 }
    if db.pvpData and db.pvpData.kills and not db.pvpData._dedupedV162 then
        DedupKillPairs(db.pvpData.kills)
        db.pvpData._dedupedV162 = true
    end
    local faction = (db.meta and db.meta.faction) or "Alliance"

    -- Live Blizzard PvP stats (falls back cleanly to saved serverProfile.pvp for offline alts)
    local lifetimeHK = pvp.lifetimeHK or 0
    local todayHK = pvp.todayHK or 0
    local yesterdayHK = pvp.yesterdayHK or 0
    local thisWeekHK = pvp.thisWeekHK or 0
    local thisWeekHonor = pvp.thisWeekHonor or 0
    local lastWeekHK = pvp.lastWeekHK or 0
    local rankName = pvp.rankName or ""
    local rankNumber = pvp.rankNumber or 0
    local rankProgress = pvp.rankProgress or 0

    if isLive then
        if type(GetPVPLifetimeStats) == "function" then
            local ok, hk = pcall(GetPVPLifetimeStats)
            if ok and AC.IsSafeValue(hk) then lifetimeHK = math.max(lifetimeHK, AC.SafeNumber(hk, 0)) end
        end
        if type(GetPVPSessionStats) == "function" then
            local ok, hk = pcall(GetPVPSessionStats)
            if ok and AC.IsSafeValue(hk) then todayHK = AC.SafeNumber(hk, todayHK) end
        end
        if type(GetPVPYesterdayStats) == "function" then
            local ok, hk = pcall(GetPVPYesterdayStats)
            if ok and AC.IsSafeValue(hk) then yesterdayHK = AC.SafeNumber(hk, yesterdayHK) end
        end
        if type(GetPVPThisWeekStats) == "function" then
            local ok, hk, hon = pcall(GetPVPThisWeekStats)
            if ok and AC.IsSafeValue(hk) then
                thisWeekHK = AC.SafeNumber(hk, thisWeekHK)
                thisWeekHonor = AC.SafeNumber(hon, thisWeekHonor)
            end
        end
        if type(GetPVPLastWeekStats) == "function" then
            local ok, hk = pcall(GetPVPLastWeekStats)
            if ok and AC.IsSafeValue(hk) then lastWeekHK = AC.SafeNumber(hk, lastWeekHK) end
        end
    end

    -- Official Blizzard Statistics (already persisted on WoW Forever 1.60.1!)
    local _, statTotalHK = FindStatByIdOrName(sp, 588, "荣誉消灭总数")
    local _, statWorldHK = FindStatByIdOrName(sp, 381, "世界荣誉消灭")
    local _, statDeathsByPlayer = FindStatByIdOrName(sp, 1501, "被其他玩家消灭次数")
    local _, statDeathsByEnemy = FindStatByIdOrName(sp, 318, "被敌对阵营消灭")
    local topContinentRaw = select(1, FindStatByIdOrName(sp, 1458, "最常获得荣誉杀敌的大陆"))

    lifetimeHK = math.max(lifetimeHK, statTotalHK or 0)

    -- Split tracked kills into World vs Battleground + Zone & Class tallies
    local worldKills, bgKills = {}, {}
    local worldZoneMap, worldClassMap = {}, {}
    local bgKillCountByKey = {}
    for i = #(pdata.kills or {}), 1, -1 do
        local k = pdata.kills[i]
        if k.isBg then
            table.insert(bgKills, k)
            local bk = k.bgKey or PvP.ClassifyBattleground(k.zone, false)
            bgKillCountByKey[bk] = (bgKillCountByKey[bk] or 0) + 1
        else
            table.insert(worldKills, k)
            local zn = (k.zone and k.zone ~= "") and k.zone or L["艾泽拉斯"]
            worldZoneMap[zn] = (worldZoneMap[zn] or 0) + 1
            if k.classToken and k.classToken ~= "" then
                worldClassMap[k.classToken] = (worldClassMap[k.classToken] or 0) + 1
            end
        end
    end

    -- Include Rivals in world zone & class stats WITHOUT double-counting kills already in worldKills!
    local rivalList, rivalAvenged = {}, 0
    if AC.Rivals and AC.Rivals.GetList then
        rivalList, rivalAvenged = AC.Rivals.GetList(charKey)
    end
    local rivalDeathsSum, pendingRivals = 0, 0
    local rivalZoneKills, rivalZoneDeaths, rivalClassKills = {}, {}, {}
    -- A later radar sighting may change lastZone. Keep each linked loss at
    -- the place of death and use the old aggregate only for unlinked losses.
    local linked = {}
    for _, row in ipairs(db.deathRecords or {}) do
        local key = row.rivalKey
        if key and not row.inInstance and not row.rivalRemoved and db.rivals and db.rivals[key] then
            local zone = row.zone and row.zone ~= "" and row.zone or L["艾泽拉斯"]
            linked[key] = (linked[key] or 0) + 1
            rivalZoneDeaths[zone] = (rivalZoneDeaths[zone] or 0) + 1
        end
    end
    for _, rv in ipairs(rivalList) do
        local rk = math.max(0, (rv.kills or 0) - (rv.bgKills or 0))
        local rd = rv.deaths or 0
        rivalDeathsSum = rivalDeathsSum + rd
        if rd > 0 and (rv.kills or 0) == 0 then
            pendingRivals = pendingRivals + 1
        end
        if rv.lastZone and rv.lastZone ~= "" then
            if rk > 0 then rivalZoneKills[rv.lastZone] = (rivalZoneKills[rv.lastZone] or 0) + rk end
            local unlinked = rd - (linked[(rv.name or ""):lower()] or 0)
            if unlinked > 0 then rivalZoneDeaths[rv.lastZone] = (rivalZoneDeaths[rv.lastZone] or 0) + unlinked end
        end
        if rv.classToken and rv.classToken ~= "" and rk > 0 then
            rivalClassKills[rv.classToken] = (rivalClassKills[rv.classToken] or 0) + rk
        end
    end
    for zn, rk in pairs(rivalZoneKills) do
        worldZoneMap[zn] = math.max(worldZoneMap[zn] or 0, rk)
    end
    for zn, rd in pairs(rivalZoneDeaths) do
        worldZoneMap[zn] = (worldZoneMap[zn] or 0) + rd
    end
    for tok, rk in pairs(rivalClassKills) do
        worldClassMap[tok] = math.max(worldClassMap[tok] or 0, rk)
    end

    local worldHK = math.max(statWorldHK or 0, #worldKills)
    local bgHK = math.max(#bgKills, math.max(0, lifetimeHK - worldHK))
    local pvpDeaths = math.max(statDeathsByPlayer or 0, statDeathsByEnemy or 0, rivalDeathsSum)
    local kdText = (pvpDeaths > 0) and string.format("%.2f", lifetimeHK / pvpDeaths)
        or (lifetimeHK > 0 and string.format("%.2f", lifetimeHK) or "--")

    local worldZones = {}
    for zn, cnt in pairs(worldZoneMap) do table.insert(worldZones, { zone = zn, count = cnt }) end
    table.sort(worldZones, function(a, b) return a.count > b.count end)

    local worldClasses = {}
    for tok, cnt in pairs(worldClassMap) do table.insert(worldClasses, { token = tok, count = cnt }) end
    table.sort(worldClasses, function(a, b) return a.count > b.count end)

    -- Battleground Matches aggregation
    local matches = {}
    local bgAgg = {}
    local bgTotalMatches, bgWins, bgLosses, bgTotalKB, bgTotalHK, bgTotalHonor, bgMaxDmg, bgMaxHeal = 0, 0, 0, 0, 0, 0, 0, 0
    local bgMaxDmgName, bgMaxHealName = "", ""
    for i = #(pdata.matches or {}), 1, -1 do
        local m = pdata.matches[i]
        table.insert(matches, m)
        bgTotalMatches = bgTotalMatches + 1
        if m.won == true then bgWins = bgWins + 1
        elseif m.won == false then bgLosses = bgLosses + 1 end
        bgTotalKB = bgTotalKB + (m.kb or 0)
        bgTotalHK = bgTotalHK + (m.hk or 0)
        bgTotalHonor = bgTotalHonor + (m.honor or 0)
        if (m.damage or 0) > bgMaxDmg then bgMaxDmg = m.damage; bgMaxDmgName = m.name or "" end
        if (m.healing or 0) > bgMaxHeal then bgMaxHeal = m.healing; bgMaxHealName = m.name or "" end

        local k = m.bgKey or PvP.ClassifyBattleground(m.name, m.isArena)
        local agg = bgAgg[k]
        if not agg then
            agg = { matches = 0, wins = 0, losses = 0, kb = 0, hk = 0, honor = 0, bestDmg = 0, bestHeal = 0 }
            bgAgg[k] = agg
        end
        agg.matches = agg.matches + 1
        if m.won == true then agg.wins = agg.wins + 1
        elseif m.won == false then agg.losses = agg.losses + 1 end
        agg.kb = agg.kb + (m.kb or 0)
        agg.hk = agg.hk + (m.hk or 0)
        agg.honor = agg.honor + (m.honor or 0)
        if (m.damage or 0) > agg.bestDmg then agg.bestDmg = m.damage end
        if (m.healing or 0) > agg.bestHeal then agg.bestHeal = m.healing end
    end
    local decidedBG = bgWins + bgLosses
    local bgWinRate = decidedBG > 0 and math.floor((bgWins / decidedBG) * 100 + 0.5) or 0

    -- Build the 3 Iconic Classic Battleground Cards (WSG / AB / AV)
    local bgCards = {}
    for _, def in ipairs(BG_DEFS) do
        local agg = bgAgg[def.key] or { matches = 0, wins = 0, losses = 0, kb = 0, hk = 0, honor = 0, bestDmg = 0, bestHeal = 0 }
        local repAliases = (faction == "Horde") and def.hordeRep or def.allianceRep
        local rep = FindBgReputation(sp.reputations, repAliases)
        local mastery = FindBgMastery(db.legacySnapshot, def.masteryKeys)
        local dec = agg.wins + agg.losses
        table.insert(bgCards, {
            key = def.key,
            name = L[def.name],
            icon = def.icon,
            matches = agg.matches,
            wins = agg.wins,
            losses = agg.losses,
            winRate = dec > 0 and math.floor((agg.wins / dec) * 100 + 0.5) or 0,
            kb = agg.kb,
            hk = math.max(agg.hk, bgKillCountByKey[def.key] or 0),
            honor = agg.honor,
            repName = (rep and rep.name) or L[repAliases[1]],
            repStanding = rep and rep.standing or 0,
            repLabel = rep and ((AC.Profile and AC.Profile.GetStandingLabel) and AC.Profile.GetStandingLabel(rep.standing) or rep.standingLabel) or L["尚未结识"],
            repPct = rep and rep.pct or 0,
            masteryCur = mastery and mastery.cur or 0,
            masteryMax = mastery and mastery.max or 42000,
            masteryDone = mastery and mastery.completed == true,
        })
    end

    -- 1v1 Duels aggregation + 9-Class Matchup Win Rates
    local duels = {}
    local duelWins, duelLosses = 0, 0
    local classMatchups = {}
    for _, cc in ipairs(CLASSIC_CLASSES) do
        classMatchups[cc.token] = { token = cc.token, name = L[cc.name], wins = 0, losses = 0, total = 0, winRate = 0 }
    end
    for i = #(pdata.duels or {}), 1, -1 do
        local d = pdata.duels[i]
        table.insert(duels, d)
        if d.won then duelWins = duelWins + 1 else duelLosses = duelLosses + 1 end
        if d.classToken and classMatchups[d.classToken] then
            local cm = classMatchups[d.classToken]
            cm.total = cm.total + 1
            if d.won then cm.wins = cm.wins + 1 else cm.losses = cm.losses + 1 end
        end
    end
    local duelTotal = duelWins + duelLosses
    local duelWinRate = duelTotal > 0 and math.floor((duelWins / duelTotal) * 100 + 0.5) or 0

    local duelClassesList = {}
    local bestClass, worstClass = nil, nil
    for _, cc in ipairs(CLASSIC_CLASSES) do
        local cm = classMatchups[cc.token]
        if cm.total > 0 then
            cm.winRate = math.floor((cm.wins / cm.total) * 100 + 0.5)
            if not bestClass or cm.winRate > bestClass.winRate or (cm.winRate == bestClass.winRate and cm.wins > bestClass.wins) then
                bestClass = cm
            end
            if not worstClass or cm.winRate < worstClass.winRate or (cm.winRate == worstClass.winRate and cm.losses > worstClass.losses) then
                worstClass = cm
            end
        end
        table.insert(duelClassesList, cm)
    end
    table.sort(duelClassesList, function(a, b)
        if (a.total > 0) ~= (b.total > 0) then return a.total > 0 end
        if a.total ~= b.total then return a.total > b.total end
        return a.token < b.token
    end)

    return {
        -- Global PvP Career
        lifetimeHK = lifetimeHK,
        worldHK = worldHK,
        bgHK = bgHK,
        pvpDeaths = pvpDeaths,
        officialPlayerDeaths = statDeathsByPlayer,
        officialFactionDeaths = statDeathsByEnemy,
        namedRivalDeaths = rivalDeathsSum,
        kdText = kdText,
        topContinent = (type(topContinentRaw) == "string" and topContinentRaw ~= "" and topContinentRaw ~= "--") and topContinentRaw or nil,
        todayHK = todayHK,
        yesterdayHK = yesterdayHK,
        thisWeekHK = thisWeekHK,
        thisWeekHonor = thisWeekHonor,
        lastWeekHK = lastWeekHK,
        rankName = (rankName ~= "" and rankName ~= "无军衔" and rankName ~= "Unranked") and rankName or L["无军衔"],
        rankNumber = rankNumber,
        rankProgress = rankProgress,

        -- Pillar 1: World PvP & Rivals
        rivals = rivalList,
        rivalAvenged = rivalAvenged,
        pendingRivals = pendingRivals,
        worldKills = worldKills,
        worldZones = worldZones,
        worldClasses = worldClasses,

        -- Pillar 2: Battlegrounds
        bgCards = bgCards,
        matches = matches,
        bgKills = bgKills,
        bgTotalMatches = bgTotalMatches,
        bgWins = bgWins,
        bgLosses = bgLosses,
        bgWinRate = bgWinRate,
        bgTotalKB = bgTotalKB,
        bgTotalHK = math.max(bgTotalHK, bgHK),
        bgTotalHonor = bgTotalHonor,
        bgMaxDmg = bgMaxDmg,
        bgMaxDmgName = bgMaxDmgName,
        bgMaxHeal = bgMaxHeal,
        bgMaxHealName = bgMaxHealName,

        -- Pillar 3: 1v1 Duels
        duels = duels,
        duelTotal = duelTotal,
        duelWins = duelWins,
        duelLosses = duelLosses,
        duelWinRate = duelWinRate,
        duelStreak = pdata.duelStreak or 0,
        duelBestStreak = pdata.duelBestStreak or 0,
        duelClasses = duelClassesList,
        bestDuelClass = bestClass,
        worstDuelClass = worstClass,
    }
end

-- ============================================================================
-- Low-Frequency Zero-CLEU Event Registration
-- ============================================================================

AC.RegisterEvent("PLAYER_LOGIN", function()
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(2.0, PvP.SyncLifetimeHKDelta)
    else
        PvP.SyncLifetimeHKDelta()
    end
end)

AC.RegisterEvent("CHAT_MSG_COMBAT_HONOR_GAIN", function(msg)
    PvP.OnHonorGain(msg)
end)

AC.RegisterEvent("PLAYER_PVP_KILLS_CHANGED", function()
    -- Debounce by 1.2s so CHAT_MSG_COMBAT_HONOR_GAIN always claims the kill first with honor & victim details!
    if C_Timer and type(C_Timer.After) == "function" then
        if pendingDeltaSync then return end
        pendingDeltaSync = true
        C_Timer.After(1.2, function()
            pendingDeltaSync = false
            PvP.SyncLifetimeHKDelta()
        end)
    else
        PvP.SyncLifetimeHKDelta()
    end
end)

AC.RegisterEvent("DUEL_REQUESTED", function(challenger)
    CacheDuelUnit("target", challenger)
end)

AC.RegisterEvent("PLAYER_TARGET_CHANGED", function()
    CacheDuelUnit("target")
end)

AC.RegisterEvent("CHAT_MSG_SYSTEM", function(msg)
    PvP.OnSystemMessage(msg)
end)
