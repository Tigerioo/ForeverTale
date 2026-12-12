-- ForeverTale: Dungeon & Party Companions + "Old Friend Reunion" Reminder (v1.3.0)
-- 100% real Blizzard APIs (GROUP_ROSTER_UPDATE, GetInstanceInfo, IsInInstance, UnitFullName, UnitClass, GetGuildInfo).
-- Zero CLEU, zero taint, zero idle OnUpdate, 100% backward-compatible with existing AC.db.partyTime.

local _, AC = ...
local L = AC.L

local Companions = {}
AC.Companions = Companions

-- Minimum gap before a past teammate triggers a "故人重逢" reunion reminder (6 hours)
Companions.REUNION_MIN_GAP_SEC = 6 * 3600
-- Minimum prior time together (if no dungeon run yet) to avoid accidental 10s mis-invites
Companions.REUNION_MIN_SECONDS = 180
-- Minimum seconds inside a dungeon/raid together before auto-committing a run (boss kill commits immediately)
Companions.RUN_MIN_COMMIT_SEC = 60
-- Reuse the same dungeon run if zoning out & back in (e.g., corpse run) within 2 hours
Companions.RUN_REUSE_WINDOW_SEC = 2 * 3600
-- Cap per-teammate run history to keep SavedVariables compact
Companions.MAX_RUNS_PER_ALLY = 25

local currentGroupMembers = {}   -- [displayName] = true (currently in party/raid)
local notifiedThisSession = {}   -- [normKey] = true (already alerted in this login session)
local currentRun = nil           -- { dungeon, instanceId, kind, startedAt, lastActiveAt, memberSec, memberRunIdx }
local pendingRosterScan = false

local function NormKey(name)
    if type(name) ~= "string" then return nil end
    local clean = name:match("^%s*(.-)%s*$")
    if not clean or clean == "" then return nil end
    return clean:lower(), clean
end

local function GetCurrentDungeonInfo()
    local inside, kind = AC.SafeCall(IsInInstance)
    if AC.SafeBool(inside) ~= true then
        return false, nil, 0, "none"
    end
    if kind == "pvp" or kind == "arena" then
        return false, nil, 0, kind
    end
    if kind ~= "party" and kind ~= "raid" then
        return false, nil, 0, kind or "none"
    end
    local instName, instId = "", 0
    if type(GetInstanceInfo) == "function" then
        local nm, _, _, _, _, _, _, iid = AC.SafeCall(GetInstanceInfo)
        instName = AC.SafeString(nm, "")
        instId = AC.SafeNumber(iid, 0)
    end
    if instName == "" and AC.GetPlayerMapInfo then
        local _, zName = AC.GetPlayerMapInfo()
        instName = zName or ""
    end
    if instName == "" then
        instName = L["未知副本"]
    end
    return true, instName, instId, kind
end

local function FormatRelativeAgo(now, pastTs)
    if not pastTs or pastTs <= 0 then
        return L["不久前"]
    end
    local diff = math.max(0, now - pastTs)
    if diff < 3600 then
        return string.format(L["%d 分钟前"], math.max(1, math.floor(diff / 60)))
    elseif diff < 86400 then
        return string.format(L["%d 小时前"], math.max(1, math.floor(diff / 3600)))
    elseif diff < 60 * 86400 then
        return string.format(L["%d 天前"], math.max(1, math.floor(diff / 86400)))
    else
        return string.format(L["%d 个月前"], math.max(2, math.floor(diff / (30 * 86400))))
    end
end
Companions.FormatRelativeAgo = FormatRelativeAgo

local function FormatShortCalendarDate(now, ts)
    if not ts or ts <= 0 then return "--" end
    if (now - ts) > 180 * 86400 then
        return date("%Y-%m-%d", ts)
    end
    return date("%m-%d", ts)
end

local function ClassHex(classToken)
    local r, g, b = AC.GetClassColorRGB(classToken)
    return string.format("%02X%02X%02X",
        math.floor(math.max(0, math.min(1, r)) * 255 + 0.5),
        math.floor(math.max(0, math.min(1, g)) * 255 + 0.5),
        math.floor(math.max(0, math.min(1, b)) * 255 + 0.5))
end

local function ReadGroupMemberUnits()
    if AC.SafeBool(AC.SafeCall(IsInGroup)) ~= true then
        return {}, false, false, nil, 0, "none"
    end
    local inDungeon, dungeonName, instanceId, instKind = GetCurrentDungeonInfo()
    if instKind == "pvp" or instKind == "arena" then
        return {}, false, false, nil, 0, instKind
    end

    local inRaid = (AC.SafeBool(AC.SafeCall(IsInRaid)) == true)
    -- Track 5-player parties everywhere (except BG/Arena), and raids inside PvE dungeons/raids
    if inRaid and not inDungeon then
        return {}, false, true, nil, 0, "none"
    end

    local count = AC.SafeNumber(AC.SafeCall(GetNumGroupMembers), 0)
    if count < 2 then
        return {}, inDungeon, inRaid, dungeonName, instanceId, instKind
    end

    local myGuid = AC.SafeString(AC.SafeCall(UnitGUID, "player"), "")
    local members = {}
    local maxIdx = inRaid and math.min(40, count) or math.min(4, count - 1)
    local prefix = inRaid and "raid" or "party"

    for i = 1, maxIdx do
        local unit = prefix .. i
        if AC.SafeBool(AC.SafeCall(UnitExists, unit)) == true then
            local guid = AC.SafeString(AC.SafeCall(UnitGUID, unit), "")
            if guid ~= "" and guid ~= myGuid and guid:match("^Player%-") then
                local name, second = AC.SafeCall(UnitFullName, unit)
                local safeName = AC.SafeString(name, "")
                if safeName ~= "" then
                    local safeSecond = AC.SafeString(second, "")
                    -- WoW Forever may return a character surname in the second return value
                    local displayName = (safeSecond ~= "") and (safeName .. " " .. safeSecond) or safeName
                    local clsLoc, clsTok = AC.SafeCall(UnitClass, unit)
                    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, unit), 0)
                    local guild = type(GetGuildInfo) == "function" and AC.SafeString(AC.SafeCall(GetGuildInfo, unit), "") or ""
                    members[#members + 1] = {
                        unit = unit,
                        guid = guid,
                        displayName = displayName,
                        className = AC.SafeString(clsLoc, ""),
                        classToken = AC.SafeString(clsTok, ""),
                        level = lv,
                        guild = guild,
                    }
                end
            end
        end
    end

    return members, inDungeon, inRaid, dungeonName, instanceId, instKind
end

--- Searches current character + same-realm/same-faction alts in ForeverTaleDB for the best prior encounter.
local function FindBestPriorEncounter(displayName, guid)
    if not ForeverTaleDB or not ForeverTaleDB.characters then
        return nil
    end
    local myMeta = (AC.db and AC.db.meta) or {}
    local myRealm = myMeta.realm or ""
    local myFaction = myMeta.faction or ""
    local normTarget = NormKey(displayName)
    if not normTarget then return nil end

    local best = nil
    local function consider(rec, recName, charName, isSelfChar)
        if type(rec) ~= "table" then return end
        local lastDungAt = rec.lastDungeonAt or 0
        local lastSeen = rec.lastSeen or 0
        local refAt = (lastDungAt > 0) and lastDungAt or lastSeen
        local runs = rec.dungeonRuns or 0
        local secs = rec.seconds or 0
        if runs <= 0 and secs < Companions.REUNION_MIN_SECONDS then
            return
        end
        local cand = {
            name = recName or displayName,
            rec = rec,
            isSelfChar = isSelfChar,
            altCharName = (not isSelfChar) and charName or nil,
            lastDungeon = rec.lastDungeon or "",
            lastDungeonAt = lastDungAt,
            lastZone = rec.lastZone or "",
            lastSeen = lastSeen,
            refAt = refAt,
            dungeonRuns = runs,
            bossKills = rec.bossKillsTogether or 0,
            seconds = secs,
            note = rec.note or "",
            classToken = rec.classToken or "",
            className = rec.className or "",
        }
        if not best then
            best = cand
            return
        end
        -- Prefer records with real dungeon history, then current char, then most recent encounter
        local candHasDung = (cand.lastDungeon ~= "" and cand.lastDungeonAt > 0)
        local bestHasDung = (best.lastDungeon ~= "" and best.lastDungeonAt > 0)
        if candHasDung ~= bestHasDung then
            if candHasDung then best = cand end
            return
        end
        if cand.isSelfChar ~= best.isSelfChar then
            if cand.isSelfChar then best = cand end
            return
        end
        if cand.refAt > best.refAt then
            best = cand
        end
    end

    for charGuid, cdb in pairs(ForeverTaleDB.characters) do
        local isSelf = (charGuid == AC.charKey)
        local cm = cdb.meta or {}
        local sameContext = isSelf or ((myRealm == "" or cm.realm == myRealm) and (myFaction == "" or cm.faction == myFaction))
        if sameContext and type(cdb.partyTime) == "table" then
            -- Direct name match first
            local direct = cdb.partyTime[displayName]
            if direct then
                consider(direct, displayName, cm.name, isSelf)
            else
                for pname, prec in pairs(cdb.partyTime) do
                    local pNorm = NormKey(pname)
                    if (guid and guid ~= "" and prec.guid == guid) or (pNorm and pNorm == normTarget) then
                        consider(prec, pname, cm.name, isSelf)
                        break
                    end
                end
            end
        end
    end

    return best
end

local function EnsureRunSession(inDungeon, dungeonName, instanceId, instKind, now)
    if not inDungeon or not dungeonName or dungeonName == "" then
        return nil
    end
    if currentRun and currentRun.dungeon == dungeonName
        and (now - (currentRun.lastActiveAt or currentRun.startedAt or 0)) <= Companions.RUN_REUSE_WINDOW_SEC then
        currentRun.lastActiveAt = now
        return currentRun
    end
    currentRun = {
        dungeon = dungeonName,
        instanceId = instanceId or 0,
        kind = instKind or "party",
        startedAt = now,
        lastActiveAt = now,
        memberSec = {},
        memberRunIdx = {},
    }
    return currentRun
end

local function EnsureAllyRecord(member, now, zoneName)
    if not AC.db then return nil end
    AC.db.partyTime = AC.db.partyTime or {}
    local rec = AC.db.partyTime[member.displayName]
    if not rec then
        rec = {
            name = member.displayName,
            guid = member.guid or "",
            className = member.className or "",
            classToken = member.classToken or "",
            level = member.level or 0,
            guild = member.guild or "",
            seconds = 0,
            firstSeen = now,
            lastSeen = now,
            lastZone = zoneName or "",
            dungeonRuns = 0,
            bossKillsTogether = 0,
            lastDungeon = "",
            lastDungeonAt = 0,
            lastDungeonKind = "",
            note = "",
            runs = {},
        }
        AC.db.partyTime[member.displayName] = rec
    else
        rec.name = rec.name or member.displayName
        if member.guid and member.guid ~= "" then rec.guid = member.guid end
        if member.className and member.className ~= "" then rec.className = member.className end
        if member.classToken and member.classToken ~= "" then rec.classToken = member.classToken end
        if (member.level or 0) > 0 then rec.level = member.level end
        if member.guild and member.guild ~= "" then rec.guild = member.guild end
        rec.firstSeen = rec.firstSeen or rec.lastSeen or now
        rec.runs = rec.runs or {}
    end
    return rec
end

local function CommitMemberToRun(rec, displayName, run, now, bossIncrement, bossName)
    if not rec or not run then return end
    rec.runs = rec.runs or {}
    local idx = run.memberRunIdx[displayName]
    local entry = idx and rec.runs[idx] or nil
    if not entry then
        local myLv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db and AC.db.summary and AC.db.summary.currentLevel) or 1)
        entry = {
            dungeon = run.dungeon,
            instanceId = run.instanceId or 0,
            kind = run.kind or "party",
            at = now,
            seconds = run.memberSec[displayName] or 0,
            bosses = 0,
            bossNames = {},
            myLevel = myLv,
        }
        table.insert(rec.runs, entry)
        while #rec.runs > Companions.MAX_RUNS_PER_ALLY do
            table.remove(rec.runs, 1)
        end
        run.memberRunIdx[displayName] = #rec.runs
        rec.dungeonRuns = (rec.dungeonRuns or 0) + 1
    else
        entry.seconds = math.max(entry.seconds or 0, run.memberSec[displayName] or 0)
    end
    if (bossIncrement or 0) > 0 then
        entry.bosses = (entry.bosses or 0) + bossIncrement
        rec.bossKillsTogether = (rec.bossKillsTogether or 0) + bossIncrement
        if bossName and bossName ~= "" then
            entry.bossNames = entry.bossNames or {}
            if #entry.bossNames < 8 then
                table.insert(entry.bossNames, bossName)
            end
        end
    end
    rec.lastDungeon = run.dungeon
    rec.lastDungeonAt = now
    rec.lastDungeonKind = run.kind or "party"
end

local function NotifyReunions(reunions, now, inRaid)
    if #reunions == 0 then return end
    if AC.GetSetting and (AC.GetSetting("quietMode") or AC.GetSetting("alertCompanionReunion") == false) then
        return
    end

    -- Prioritize teammates with real dungeon history, then most runs, then longest time
    table.sort(reunions, function(a, b)
        local aD = (a.hist.lastDungeon ~= "" and a.hist.lastDungeonAt > 0)
        local bD = (b.hist.lastDungeon ~= "" and b.hist.lastDungeonAt > 0)
        if aD ~= bD then return aD end
        if (a.hist.dungeonRuns or 0) ~= (b.hist.dungeonRuns or 0) then
            return (a.hist.dungeonRuns or 0) > (b.hist.dungeonRuns or 0)
        end
        return (a.hist.seconds or 0) > (b.hist.seconds or 0)
    end)

    -- Compact single-line summary for large raids (>= 5 reunited allies) so raids never spam chat
    if inRaid and #reunions >= 5 then
        local previews = {}
        for i = 1, math.min(3, #reunions) do
            local r = reunions[i]
            local h = r.hist
            local ago = FormatRelativeAgo(now, h.refAt)
            local where = (h.lastDungeon ~= "") and h.lastDungeon or ((h.lastZone ~= "") and h.lastZone or L["组队同行"])
            previews[#previews + 1] = string.format("|cFF%s%s|r(%s·%s)",
                ClassHex(r.member.classToken ~= "" and r.member.classToken or h.classToken),
                r.member.displayName, ago, where)
        end
        AC.Print(string.format(L["★ 故人重逢：当前团队有 %d 位昔日战友 — %s 等"],
            #reunions, table.concat(previews, "、")))
        if AC.Alerts and AC.Alerts.NotifyPill then
            AC.Alerts.NotifyPill("reunion_raid", "Interface\\Icons\\INV_Misc_GroupLooking",
                string.format(L["★ 故人重逢：团内遇到 %d 位昔日战友！"], #reunions))
        end
        return
    end

    -- Detailed warm greeting for 5-man parties or 1–4 reunited teammates
    for i = 1, math.min(4, #reunions) do
        local r = reunions[i]
        local h = r.hist
        local hex = ClassHex(r.member.classToken ~= "" and r.member.classToken or h.classToken)
        local clsLabel = (r.member.className ~= "" and r.member.className) or h.className or ""
        local nameStyled = string.format("|cFF%s%s|r", hex, r.member.displayName)
        local ago = FormatRelativeAgo(now, h.refAt)
        local dateStr = FormatShortCalendarDate(now, h.refAt)
        local altTag = h.altCharName and string.format(L["（曾用「%s」）"], h.altCharName) or ""
        local noteTag = (h.note and h.note ~= "") and string.format(L[" · 备注：%s"], h.note) or ""

        if h.lastDungeon ~= "" and (h.lastDungeonAt or 0) > 0 then
            AC.Print(string.format(
                L["★ 故人重逢！上次与 %s%s%s 并肩是 |cFFFFD100%s|r（%s · %s，累计 %d 次副本 · %s）%s"],
                clsLabel ~= "" and (clsLabel .. " ") or "",
                nameStyled, altTag, ago, dateStr, h.lastDungeon,
                math.max(1, h.dungeonRuns or 1), AC.FormatShortDuration(h.seconds or 0), noteTag
            ))
        else
            local zPart = (h.lastZone and h.lastZone ~= "") and (" · " .. h.lastZone) or ""
            AC.Print(string.format(
                L["★ 故人重逢！上次与 %s%s%s 组队同行是 |cFFFFD100%s|r（%s%s，共并肩 %s）%s"],
                clsLabel ~= "" and (clsLabel .. " ") or "",
                nameStyled, altTag, ago, dateStr, zPart,
                AC.FormatShortDuration(h.seconds or 0), noteTag
            ))
        end
    end

    -- One non-intrusive top pill for the primary reunited teammate
    local top = reunions[1]
    if top and AC.Alerts and AC.Alerts.NotifyPill then
        local h = top.hist
        local ago = FormatRelativeAgo(now, h.refAt)
        local extra = (#reunions > 1) and string.format(L[" 等%d人"], #reunions) or ""
        local pillText
        if h.lastDungeon ~= "" and (h.lastDungeonAt or 0) > 0 then
            pillText = string.format(L["★ 故人重逢：%s%s · %s同打 %s"],
                top.member.displayName, extra, ago, h.lastDungeon)
        else
            pillText = string.format(L["★ 故人重逢：%s%s · %s曾组队同行"],
                top.member.displayName, extra, ago)
        end
        AC.Alerts.NotifyPill("reunion_" .. (NormKey(top.member.displayName) or "ally"),
            "Interface\\Icons\\INV_Misc_GroupLooking", pillText)
    end
end

--- Checks current party/raid roster for newly joined old friends BEFORE mutating lastSeen timestamps!
function Companions.ScanRosterForReunions(now)
    if not AC.db then return {} end
    now = now or AC.Now()
    local members, _, inRaid = ReadGroupMemberUnits()

    if #members == 0 then
        currentGroupMembers = {}
        return {}
    end

    local nextPresent = {}
    local reunions = {}
    for _, m in ipairs(members) do
        local norm = NormKey(m.displayName)
        if norm then
            nextPresent[norm] = true
            if (not currentGroupMembers[norm]) and (not notifiedThisSession[norm]) then
                local hist = FindBestPriorEncounter(m.displayName, m.guid)
                if hist and hist.refAt > 0 and (now - hist.refAt) >= Companions.REUNION_MIN_GAP_SEC then
                    notifiedThisSession[norm] = true
                    reunions[#reunions + 1] = { member = m, hist = hist }
                end
            end
        end
    end
    currentGroupMembers = nextPresent

    if #reunions > 0 then
        NotifyReunions(reunions, now, inRaid)
    end
    return reunions
end

local function ScheduleRosterScan()
    if pendingRosterScan then return end
    pendingRosterScan = true
    local function run()
        pendingRosterScan = false
        Companions.ScanRosterForReunions(AC.Now())
    end
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(1.5, run)
    else
        run()
    end
end

--- Called every heartbeat interval (default 15s) from Tracker.lua.
function Companions.Tick(dt)
    if not AC.db or not dt or dt <= 0 then return end
    local now = AC.Now()
    local members, inDungeon, _, dungeonName, instanceId, instKind = ReadGroupMemberUnits()
    if #members == 0 then
        currentGroupMembers = {}
        return
    end

    -- Always check for reunions BEFORE updating lastSeen / lastDungeonAt!
    Companions.ScanRosterForReunions(now)

    local _, zoneName = AC.GetPlayerMapInfo()
    local run = EnsureRunSession(inDungeon, dungeonName, instanceId, instKind, now)

    for _, m in ipairs(members) do
        local rec = EnsureAllyRecord(m, now, zoneName)
        if rec then
            rec.seconds = (rec.seconds or 0) + dt
            rec.lastSeen = now
            if zoneName and zoneName ~= "" then
                rec.lastZone = zoneName
            end
            if run then
                run.memberSec[m.displayName] = (run.memberSec[m.displayName] or 0) + dt
                if run.memberSec[m.displayName] >= Companions.RUN_MIN_COMMIT_SEC then
                    CommitMemberToRun(rec, m.displayName, run, now, 0, nil)
                end
            end
        end
    end
end

--- Called immediately on ENCOUNTER_END (success == 1) from Tracker.lua.
function Companions.OnBossKill(bossName)
    if not AC.db then return end
    local now = AC.Now()
    local members, inDungeon, _, dungeonName, instanceId, instKind = ReadGroupMemberUnits()
    if #members == 0 then return end

    -- Always verify reunions first so boss kill never masks a brand-new reunion
    Companions.ScanRosterForReunions(now)

    local _, zoneName = AC.GetPlayerMapInfo()
    local run = EnsureRunSession(inDungeon, dungeonName, instanceId, instKind, now)
    for _, m in ipairs(members) do
        local rec = EnsureAllyRecord(m, now, zoneName)
        if rec then
            rec.lastSeen = now
            if run then
                CommitMemberToRun(rec, m.displayName, run, now, 1, bossName)
            else
                rec.bossKillsTogether = (rec.bossKillsTogether or 0) + 1
            end
        end
    end
end

function Companions.SetNote(nameArg, noteText)
    if not AC.db or not AC.db.partyTime then return false end
    local norm = NormKey(nameArg)
    if not norm then return false end
    for pname, rec in pairs(AC.db.partyTime) do
        if NormKey(pname) == norm then
            rec.note = (noteText or ""):match("^%s*(.-)%s*$") or ""
            if AC.RefreshUI then AC.RefreshUI() end
            return true, pname
        end
    end
    return false
end

function Companions.Remove(nameArg)
    if not AC.db or not AC.db.partyTime then return false end
    local norm = NormKey(nameArg)
    if not norm then return false end
    for pname in pairs(AC.db.partyTime) do
        if NormKey(pname) == norm then
            AC.db.partyTime[pname] = nil
            if AC.RefreshUI then AC.RefreshUI() end
            return true, pname
        end
    end
    return false
end

--- Returns rich sorted companion list + KPI summary for UI.lua (supports charKey & filterMode = "all"|"dungeon").
function Companions.GetList(charKey, filterMode)
    local db = (AC.Analytics and AC.Analytics.GetCharacterDB)
        and select(1, AC.Analytics.GetCharacterDB(charKey)) or AC.db
    if not db or type(db.partyTime) ~= "table" then
        return {
            list = {}, totalCount = 0, dungeonAllyCount = 0,
            totalRuns = 0, totalBosses = 0, topCompanion = nil, latestDungeonAlly = nil,
        }
    end

    local allRows = {}
    local dungeonAllyCount, totalRuns, totalBosses = 0, 0, 0
    local latestDungeonAlly = nil

    for pname, rec in pairs(db.partyTime) do
        local secs = rec.seconds or 0
        local runs = rec.dungeonRuns or 0
        if secs >= 30 or runs >= 1 then
            local hasDungeon = (runs >= 1) or (rec.lastDungeon and rec.lastDungeon ~= "")
            if hasDungeon then
                dungeonAllyCount = dungeonAllyCount + 1
            end
            totalRuns = totalRuns + runs
            totalBosses = totalBosses + (rec.bossKillsTogether or 0)

            -- Collect up to 3 distinct recent dungeon names for quick inline summary
            local recentDungs, seenD = {}, {}
            local rawRuns = rec.runs or {}
            for i = #rawRuns, 1, -1 do
                local dn = rawRuns[i] and rawRuns[i].dungeon
                if dn and dn ~= "" and not seenD[dn] then
                    seenD[dn] = true
                    recentDungs[#recentDungs + 1] = dn
                    if #recentDungs >= 3 then break end
                end
            end

            local row = {
                name = pname,
                guid = rec.guid or "",
                className = rec.className or "",
                classToken = rec.classToken or "",
                level = rec.level or 0,
                guild = rec.guild or "",
                seconds = secs,
                firstSeen = rec.firstSeen or rec.lastSeen or 0,
                lastSeen = rec.lastSeen or 0,
                lastZone = rec.lastZone or "",
                dungeonRuns = runs,
                bossKillsTogether = rec.bossKillsTogether or 0,
                lastDungeon = rec.lastDungeon or "",
                lastDungeonAt = rec.lastDungeonAt or 0,
                lastDungeonKind = rec.lastDungeonKind or "",
                note = rec.note or "",
                runs = rawRuns,
                recentDungeons = recentDungs,
                hasDungeon = hasDungeon,
            }
            allRows[#allRows + 1] = row

            if hasDungeon then
                local rAt = (row.lastDungeonAt > 0) and row.lastDungeonAt or row.lastSeen
                local prevAt = latestDungeonAlly and ((latestDungeonAlly.lastDungeonAt > 0) and latestDungeonAlly.lastDungeonAt or latestDungeonAlly.lastSeen) or 0
                if not latestDungeonAlly or rAt > prevAt then
                    latestDungeonAlly = row
                end
            end
        end
    end

    table.sort(allRows, function(a, b)
        if a.dungeonRuns ~= b.dungeonRuns then
            return a.dungeonRuns > b.dungeonRuns
        end
        if a.seconds ~= b.seconds then
            return a.seconds > b.seconds
        end
        return a.lastSeen > b.lastSeen
    end)

    local filtered = allRows
    if filterMode == "dungeon" then
        filtered = {}
        for _, r in ipairs(allRows) do
            if r.hasDungeon then
                filtered[#filtered + 1] = r
            end
        end
    end

    return {
        list = filtered,
        totalCount = #allRows,
        dungeonAllyCount = dungeonAllyCount,
        totalRuns = totalRuns,
        totalBosses = totalBosses,
        topCompanion = allRows[1],
        latestDungeonAlly = latestDungeonAlly or allRows[1],
    }
end

function Companions.PreviewReunion()
    local now = AC.Now()
    local sample = {
        member = {
            displayName = L["山丘老王"],
            className = L["战士"],
            classToken = "WARRIOR",
        },
        hist = {
            name = L["山丘老王"],
            className = L["战士"],
            classToken = "WARRIOR",
            lastDungeon = L["暴风城监狱"],
            lastDungeonAt = now - 28 * 86400,
            refAt = now - 28 * 86400,
            dungeonRuns = 2,
            seconds = 5040,
            note = L["稳健防战"],
        },
    }
    -- Temporarily bypass setting check for manual preview so user always sees it
    local prev = AC.GetSetting and AC.GetSetting("alertCompanionReunion")
    if prev == false and ForeverTaleDB and ForeverTaleDB.settings then
        ForeverTaleDB.settings.alertCompanionReunion = true
        NotifyReunions({ sample }, now, false)
        ForeverTaleDB.settings.alertCompanionReunion = false
    else
        NotifyReunions({ sample }, now, false)
    end
end

function Companions.ResetSessionState()
    currentGroupMembers = {}
    notifiedThisSession = {}
    currentRun = nil
    pendingRosterScan = false
end

AC.RegisterEvent("GROUP_ROSTER_UPDATE", ScheduleRosterScan)
AC.RegisterEvent("PLAYER_ENTERING_WORLD", ScheduleRosterScan)
AC.RegisterEvent("ZONE_CHANGED_NEW_AREA", ScheduleRosterScan)
