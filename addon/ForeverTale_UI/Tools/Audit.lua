-- ForeverTale: Live Client API & Data-Consistency Audit Tool (/ft audit, v1.3.0)
-- 100% read-only diagnostic scanner: inspects live WoW Forever / Classic Era APIs,
-- dumps official statistics & legacy category trees, probes candidate APIs,
-- and verifies ForeverTale's own SavedVariables self-consistency.
-- Zero taint, zero UISpecialFrames mutation, zero combat overhead.

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local Audit = {}
AC.Audit = Audit

local function CleanStr(v)
    local s = AC.SafeString(v, "")
    s = s:gsub("|T.-|t", "")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", "")
    s = s:gsub("|r", "")
    s = s:gsub("[\r\n]+", " ")
    return s
end

local function IsFn(tbl, key)
    if tbl == nil then return false end
    return type(tbl[key]) == "function"
end

--- Executes the read-only client audit, saves a structured snapshot to ForeverTaleDB.auditReport,
--- and returns (reportText, reportStruct).
function AC.RunClientAudit()
    local lines = {}
    local function push(s)
        lines[#lines + 1] = s
    end

    local ver, build, buildDate, tocVer = "", "", "", 0
    if type(GetBuildInfo) == "function" then
        local v1, v2, v3, v4 = AC.SafeCall(GetBuildInfo)
        ver = AC.SafeString(v1, "")
        build = AC.SafeString(v2, "")
        buildDate = AC.SafeString(v3, "")
        tocVer = AC.SafeNumber(v4, 0)
    end
    local locale = type(GetLocale) == "function" and AC.SafeString(AC.SafeCall(GetLocale), "") or ""
    local flavor = AC.GetGameFlavor and AC.GetGameFlavor() or "unknown"
    local lv = type(UnitLevel) == "function" and AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 0) or 0
    local cls = type(UnitClass) == "function" and AC.SafeString(AC.SafeCall(UnitClass, "player"), "") or ""
    local fac = type(UnitFactionGroup) == "function" and AC.SafeString(AC.SafeCall(UnitFactionGroup, "player"), "") or ""
    local openW = AC.IsInOpenWorld and AC.IsInOpenWorld() or false
    local pvpFlag = type(UnitIsPVP) == "function" and (AC.SafeBool(AC.SafeCall(UnitIsPVP, "player")) == true) or false

    push("============================================================")
    push(string.format("ForeverTale v%s Live Client Audit (%s)", AC.VERSION or "?", date("%Y-%m-%d %H:%M:%S")))
    push("============================================================")
    push(string.format("Client: %s (build %s, %s, interface=%d) | Locale=%s | Flavor=%s",
        ver, build, buildDate, tocVer, locale, flavor))
    push(string.format("Char: Lv.%d %s (%s) | OpenWorld=%s | PvPFlag=%s",
        lv, cls, fac, tostring(openW), tostring(pvpFlag)))
    push("")

    local struct = {
        auditedAt = AC.Now(),
        addonVersion = AC.VERSION,
        client = { version = ver, build = build, date = buildDate, interface = tocVer, locale = locale, flavor = flavor },
        statCategories = {},
        statCatalog = {},
        legacyCategories = {},
        namespaces = {},
        probes = {},
        reconciliation = {},
    }

    -- ------------------------------------------------------------------------
    -- 1. Blizzard Native Statistics Dictionary (GetStatisticsCategoryList)
    -- ------------------------------------------------------------------------
    push("[1] BLIZZARD STATISTICS DICTIONARY (GetStatisticsCategoryList)")
    if type(GetStatisticsCategoryList) == "function" and type(GetCategoryNumAchievements) == "function" then
        local cats = AC.SafeCall(GetStatisticsCategoryList)
        local totalStats, nonZeroStats = 0, 0
        if type(cats) == "table" then
            for _, catId in ipairs(cats) do
                local cName, parentId = "", -1
                if type(GetCategoryInfo) == "function" then
                    local n1, p1 = AC.SafeCall(GetCategoryInfo, catId)
                    cName = CleanStr(n1)
                    parentId = AC.SafeNumber(p1, -1)
                end
                local num = AC.SafeNumber(AC.SafeCall(GetCategoryNumAchievements, catId), 0)
                local nz = 0
                local nonZeroSamples = {}
                local zeroSamples = {}
                for i = 1, num do
                    local id, name = AC.SafeCall(GetAchievementInfo, catId, i)
                    local sid = AC.SafeNumber(id, 0)
                    local sname = CleanStr(name)
                    if sid > 0 and sname ~= "" then
                        totalStats = totalStats + 1
                        local rawVal = type(GetStatistic) == "function" and AC.SafeString(AC.SafeCall(GetStatistic, sid), "") or ""
                        local cleanVal = CleanStr(rawVal)
                        local isNZ = (cleanVal ~= "" and cleanVal ~= "--" and cleanVal ~= "0")
                        if isNZ then
                            nz = nz + 1
                            nonZeroStats = nonZeroStats + 1
                            if #nonZeroSamples < 12 then
                                nonZeroSamples[#nonZeroSamples + 1] = string.format("%d:%s=%s", sid, sname, cleanVal)
                            end
                        else
                            if #zeroSamples < 6 then
                                zeroSamples[#zeroSamples + 1] = string.format("%d:%s", sid, sname)
                            end
                        end
                        struct.statCatalog[#struct.statCatalog + 1] = {
                            id = sid, catId = catId, catName = cName, name = sname, value = cleanVal,
                        }
                    end
                end
                struct.statCategories[#struct.statCategories + 1] = {
                    catId = catId, name = cName, parentId = parentId, total = num, nonZero = nz,
                }
                push(string.format("  Cat %d (%s, parent=%d): %d/%d non-zero", catId, cName, parentId, nz, num))
                if #nonZeroSamples > 0 then
                    push("    NZ: " .. table.concat(nonZeroSamples, " | "))
                end
                if #zeroSamples > 0 and num <= 25 then
                    push("    Zero sample: " .. table.concat(zeroSamples, " | "))
                end
            end
            push(string.format("  => Total Statistics: %d (%d non-zero, %d categories; full list saved to ForeverTaleDB.auditReport.statCatalog)",
                totalStats, nonZeroStats, #cats))
        else
            push("  GetStatisticsCategoryList returned non-table")
        end
    else
        push("  Statistics API unavailable on this client")
    end
    push("")

    -- ------------------------------------------------------------------------
    -- 2. Legacy / Achievements Category Tree (GetCategoryList)
    -- ------------------------------------------------------------------------
    push("[2] LEGACY / ACHIEVEMENT TREE (GetCategoryList)")
    if type(GetCategoryList) == "function" and type(GetCategoryNumAchievements) == "function" then
        local cats = AC.SafeCall(GetCategoryList)
        local grandTotal, grandDone = 0, 0
        local lpTotal, lpDone, zeTotal, zeDone, metaTotal = 0, 0, 0, 0, 0
        local ptsSum, ptsDone, nonzeroPtsItems, zeroPtsItems = 0, 0, 0, 0
        if type(cats) == "table" then
            for _, catId in ipairs(cats) do
                local cName, parentId = "", -1
                if type(GetCategoryInfo) == "function" then
                    local n1, p1 = AC.SafeCall(GetCategoryInfo, catId)
                    cName = CleanStr(n1)
                    parentId = AC.SafeNumber(p1, -1)
                end
                local num = AC.SafeNumber(AC.SafeCall(GetCategoryNumAchievements, catId), 0)
                local done, cPtsTotal, cPtsDone, cLP, cZE = 0, 0, 0, 0, 0
                for i = 1, num do
                    local id, name, pts, completed = AC.SafeCall(GetAchievementInfo, catId, i)
                    local aid = AC.SafeNumber(id, 0)
                    local aname = CleanStr(name)
                    if aid > 0 and aname ~= "" then
                        local p = AC.SafeNumber(pts, 0)
                        local isDone = (AC.SafeBool(completed) == true)
                        grandTotal = grandTotal + 1
                        if isDone then grandDone = grandDone + 1; done = done + 1 end
                        cPtsTotal = cPtsTotal + p
                        ptsSum = ptsSum + p
                        if isDone then cPtsDone = cPtsDone + p; ptsDone = ptsDone + p end
                        if p > 0 then nonzeroPtsItems = nonzeroPtsItems + 1 else zeroPtsItems = zeroPtsItems + 1 end
                        if AC.Heritage and AC.Heritage.ClassifyEntry then
                            local isZE, isEM, isLP = AC.Heritage.ClassifyEntry(aname, cName)
                            if isZE then zeTotal = zeTotal + 1; cZE = cZE + 1; if isDone then zeDone = zeDone + 1 end end
                            if isEM then metaTotal = metaTotal + 1 end
                            if isLP then lpTotal = lpTotal + 1; cLP = cLP + 1; if isDone then lpDone = lpDone + 1 end end
                        end
                    end
                end
                struct.legacyCategories[#struct.legacyCategories + 1] = {
                    catId = catId, name = cName, parentId = parentId,
                    total = num, done = done, pointsTotal = cPtsTotal, pointsDone = cPtsDone,
                    legacyPointItems = cLP, zoneExploreItems = cZE,
                }
                push(string.format("  Cat %d (%s, parent=%d): %d/%d done | pts=%d/%d | LP=%d ZE=%d",
                    catId, cName, parentId, done, num, cPtsDone, cPtsTotal, cLP, cZE))
            end
            push(string.format("  => Grand: %d/%d | ClassifyEntry: LP=%d/%d ZE=%d/%d Meta=%d | RawPoints: %d/%d (items with pts>0: %d, pts=0: %d)",
                grandDone, grandTotal, lpDone, lpTotal, zeDone, zeTotal, metaTotal, ptsDone, ptsSum, nonzeroPtsItems, zeroPtsItems))
        end
    else
        push("  GetCategoryList unavailable")
    end
    push("")

    -- ------------------------------------------------------------------------
    -- 3. API & Namespace Availability Probe
    -- ------------------------------------------------------------------------
    push("[3] CLIENT API & C_* NAMESPACE PROBE")
    local nsList = {}
    for k, v in pairs(_G) do
        if type(k) == "string" and k:sub(1, 2) == "C_" and type(v) == "table" then
            if k:match("Legacy") or k:match("Heritage") or k:match("Camp") or k:match("Death")
                or k:match("Forever") or k:match("Season") or k:match("Transmog") or k:match("PvP")
                or k:match("Quest") or k:match("Instance") or k:match("Achievement") or k:match("Reputation")
                or k:match("TradeSkill") or k:match("Mount") or k:match("Pet") or k:match("Stable") or k:match("Toy")
                or k:match("Honor") or k:match("Talent") or k:match("Map") then
                local fnCnt = 0
                for _, fn in pairs(v) do
                    if type(fn) == "function" then fnCnt = fnCnt + 1 end
                end
                nsList[#nsList + 1] = { name = k, count = fnCnt }
            end
        end
    end
    table.sort(nsList, function(a, b) return a.name < b.name end)
    local nsParts = {}
    for _, ns in ipairs(nsList) do
        nsParts[#nsParts + 1] = string.format("%s(%d)", ns.name, ns.count)
        struct.namespaces[ns.name] = ns.count
    end
    push("  C_* matched: " .. (#nsParts > 0 and table.concat(nsParts, ", ") or "(none)"))

    local function probe(label, fn)
        local ok, res = pcall(fn)
        local valStr = ok and tostring(res) or ("ERR: " .. tostring(res))
        struct.probes[label] = valStr
        push("  " .. label .. ": " .. valStr)
    end

    probe("GetInboxInvoiceInfo", function() return type(GetInboxInvoiceInfo) == "function" and "YES" or "NO" end)
    probe("TakeInboxMoney / AutoLootMailItem", function()
        return string.format("TakeInboxMoney=%s AutoLootMailItem=%s",
            type(TakeInboxMoney) == "function" and "YES" or "NO",
            type(AutoLootMailItem) == "function" and "YES" or "NO")
    end)
    probe("SavedInstances", function()
        if type(GetNumSavedInstances) ~= "function" then return "NO" end
        local n = AC.SafeNumber(AC.SafeCall(GetNumSavedInstances), 0)
        local samples = {}
        if type(GetSavedInstanceInfo) == "function" then
            for i = 1, math.min(5, n) do
                local nm, _, reset, _, locked, _, _, _, _, diff = AC.SafeCall(GetSavedInstanceInfo, i)
                samples[#samples + 1] = string.format("%s(locked=%s,reset=%ds)", CleanStr(nm), tostring(locked), AC.SafeNumber(reset, 0))
            end
        end
        return string.format("YES count=%d %s", n, #samples > 0 and ("[" .. table.concat(samples, ", ") .. "]") or "")
    end)
    probe("PvP Weekly/Rank APIs", function()
        local parts = {}
        if type(GetPVPThisWeekStats) == "function" then
            local hk, cp = AC.SafeCall(GetPVPThisWeekStats)
            parts[#parts + 1] = string.format("ThisWeek(hk=%d,cp=%d)", AC.SafeNumber(hk, 0), AC.SafeNumber(cp, 0))
        else
            parts[#parts + 1] = "ThisWeek=NO"
        end
        if type(GetPVPLastWeekStats) == "function" then
            local hk, dk, cp, r = AC.SafeCall(GetPVPLastWeekStats)
            parts[#parts + 1] = string.format("LastWeek(hk=%d,dk=%d,cp=%d,rank=%d)",
                AC.SafeNumber(hk, 0), AC.SafeNumber(dk, 0), AC.SafeNumber(cp, 0), AC.SafeNumber(r, 0))
        else
            parts[#parts + 1] = "LastWeek=NO"
        end
        if type(GetPVPRankProgress) == "function" then
            parts[#parts + 1] = string.format("RankProg=%.3f", AC.SafeNumber(AC.SafeCall(GetPVPRankProgress), 0))
        else
            parts[#parts + 1] = "RankProg=NO"
        end
        return table.concat(parts, " | ")
    end)
    probe("Talents API", function()
        local ag = type(GetActiveTalentGroup) == "function" and tostring(AC.SafeCall(GetActiveTalentGroup)) or "NO"
        local nt = type(GetNumTalentTabs) == "function" and AC.SafeNumber(AC.SafeCall(GetNumTalentTabs), 0) or 0
        local tabs = {}
        if nt > 0 and type(GetTalentTabInfo) == "function" then
            for i = 1, nt do
                local a, b, c, d, e = AC.SafeCall(GetTalentTabInfo, i)
                -- Classic returns (name, texture, pointsSpent, fileName) or (id, name, desc, icon, pointsSpent)
                local tName = (type(a) == "string") and a or ((type(b) == "string") and b or ("Tab" .. i))
                local pts = (type(c) == "number") and c or ((type(e) == "number") and e or 0)
                tabs[#tabs + 1] = string.format("%s:%d", CleanStr(tName), pts)
            end
        end
        return string.format("ActiveGroup=%s Tabs=%d [%s]", ag, nt, table.concat(tabs, "/"))
    end)
    probe("DeathRecap / C_DeathInfo", function()
        return string.format("DeathRecap_GetEvents=%s C_DeathInfo=%s C_DeathRecap=%s",
            type(DeathRecap_GetEvents) == "function" and "YES" or "NO",
            type(C_DeathInfo) == "table" and "YES" or "NO",
            type(C_DeathRecap) == "table" and "YES" or "NO")
    end)
    probe("Mounts (Raw vs Faction-Filtered)", function()
        if not (C_MountJournal and IsFn(C_MountJournal, "GetMountIDs") and IsFn(C_MountJournal, "GetMountInfoByID")) then
            return "NO"
        end
        local ids = AC.SafeCall(C_MountJournal.GetMountIDs)
        if type(ids) ~= "table" then return "empty" end
        local rawTotal, rawCol, filtTotal, filtCol = 0, 0, 0, 0
        local myFacNum = (fac == "Horde") and 0 or ((fac == "Alliance") and 1 or -1)
        for _, mid in ipairs(ids) do
            local _, _, _, _, _, _, _, isFac, fNum, hideOnChar, isCol = AC.SafeCall(C_MountJournal.GetMountInfoByID, mid)
            rawTotal = rawTotal + 1
            if AC.SafeBool(isCol) == true then rawCol = rawCol + 1 end
            local hidden = (AC.SafeBool(hideOnChar) == true)
                or (AC.SafeBool(isFac) == true and myFacNum >= 0 and AC.SafeNumber(fNum, -1) ~= myFacNum)
            if not hidden then
                filtTotal = filtTotal + 1
                if AC.SafeBool(isCol) == true then filtCol = filtCol + 1 end
            end
        end
        return string.format("raw=%d/%d | factionFiltered=%d/%d", rawCol, rawTotal, filtCol, filtTotal)
    end)
    probe("CompletedQuestIDs vs Official #98", function()
        local ids = (C_QuestLog and IsFn(C_QuestLog, "GetAllCompletedQuestIDs"))
            and AC.SafeCall(C_QuestLog.GetAllCompletedQuestIDs) or nil
        local rawCnt = (type(ids) == "table") and #ids or -1
        local off98 = type(GetStatistic) == "function" and CleanStr(AC.SafeCall(GetStatistic, 98)) or "N/A"
        return string.format("GetAllCompletedQuestIDs=%d | GetStatistic(98)=%s", rawCnt, off98)
    end)
    probe("Drilldown Collection APIs", function()
        local setsCnt = -1
        if C_TransmogSets and IsFn(C_TransmogSets, "GetAllSets") then
            local s = AC.SafeCall(C_TransmogSets.GetAllSets)
            setsCnt = type(s) == "table" and #s or 0
        end
        return string.format("C_TransmogSets=%s(sets=%d) | MountExtra=%s | DressUpItemLink=%s | SummonByID=%s",
            type(C_TransmogSets) == "table" and "YES" or "NO", setsCnt,
            (C_MountJournal and IsFn(C_MountJournal, "GetMountInfoExtraByID")) and "YES" or "NO",
            type(DressUpItemLink) == "function" and "YES" or "NO",
            (C_MountJournal and IsFn(C_MountJournal, "SummonByID")) and "YES" or "NO")
    end)
    probe("Hunter Pet & Stable APIs", function()
        local lodLoaded = (AC.HunterPets ~= nil and AC.HunterPetsData ~= nil)
        local hasCStable = type(C_StableInfo) == "table"
        local hasClassicStable = type(GetStablePetInfo) == "function"
        local hasCraft = type(GetNumCrafts) == "function" and type(GetCraftInfo) == "function"
        local hasPetSp = type(HasPetSpells) == "function"
        local hasSpBook = type(GetSpellBookItemName) == "function"
            or (type(C_SpellBook) == "table" and type(C_SpellBook.GetSpellBookItemName) == "function")
        local hasHappy = type(GetPetHappiness) == "function"
        local hasFood = type(GetPetFoodTypes) == "function"
        local hasPet = type(UnitExists) == "function" and AC.SafeBool(AC.SafeCall(UnitExists, "pet")) == true
        local petInfo = hasPet and string.format("%s(Lv%d,%s)",
            CleanStr(AC.SafeCall(UnitName, "pet")),
            AC.SafeNumber(AC.SafeCall(UnitLevel, "pet"), 0),
            CleanStr(AC.SafeCall(UnitCreatureFamily, "pet"))) or "none"
        return string.format("PetsLoD=%s C_StableInfo=%s GetStablePetInfo=%s Craft=%s PetSpells=%s SpellBook=%s Happy=%s Food=%s ActivePet=%s",
            lodLoaded and "LOADED" or "UNLOADED",
            hasCStable and "YES" or "NO",
            hasClassicStable and "YES" or "NO",
            hasCraft and "YES" or "NO",
            hasPetSp and "YES" or "NO",
            hasSpBook and "YES" or "NO",
            hasHappy and "YES" or "NO",
            hasFood and "YES" or "NO",
            petInfo)
    end)
    push("")

    -- ------------------------------------------------------------------------
    -- 4. ForeverTale Data Self-Consistency Reconciliation
    -- ------------------------------------------------------------------------
    push("[4] FOREVERTALE SELF-CONSISTENCY RECONCILIATION")
    local db = AC.db
    local ov = AC.Analytics and AC.Analytics.GetOverview and AC.Analytics.GetOverview(AC.charKey) or nil
    if db and ov then
        local totalPlayed = ov.totalPlayedSec or 0
        local rolled = db.summary.rolledUpSessions or {}
        local sessActive, sessAfk = rolled.activeSeconds or 0, rolled.afkSeconds or 0
        for _, s in ipairs(db.sessions or {}) do
            sessActive = sessActive + (s.activeSeconds or 0)
            sessAfk = sessAfk + (s.afkSeconds or 0)
        end
        local zoneWildSec, zoneCapSec = 0, 0
        for _, bucket in pairs(db.summary.zoneTimeTotals or {}) do
            local sec = bucket.s or bucket.activeSeconds or 0
            if AC.IsCapitalCity and AC.IsCapitalCity(bucket.m or bucket.mapId, bucket.z or bucket.zone) then
                zoneCapSec = zoneCapSec + sec
            else
                zoneWildSec = zoneWildSec + sec
            end
        end
        for _, zs in ipairs(db.zoneSessions or {}) do
            local sec = zs.activeSeconds or 0
            if AC.IsCapitalCity and AC.IsCapitalCity(zs.mapId, zs.zone) then
                zoneCapSec = zoneCapSec + sec
            else
                zoneWildSec = zoneWildSec + sec
            end
        end
        if AC.state and AC.state.currentZone then
            local cz = AC.state.currentZone
            local sec = cz.activeSeconds or 0
            if AC.IsCapitalCity and AC.IsCapitalCity(cz.mapId, cz.zone) then
                zoneCapSec = zoneCapSec + sec
            else
                zoneWildSec = zoneWildSec + sec
            end
        end
        local zoneAllSec = zoneWildSec + zoneCapSec

        struct.eventErrors = AC.metrics.eventErrors
        struct.lastFailedEvent = AC.metrics.lastFailedEvent
        struct.lastFailureAt = AC.metrics.lastFailureAt
        push(string.format("  Event handler failures this login: %d | last=%s | at=%s",
            struct.eventErrors, struct.lastFailedEvent or "-", struct.lastFailureAt and date("%Y-%m-%d %H:%M", struct.lastFailureAt) or "-"))
        push(string.format("  Time: played=%ds (%.2fh) | sessionsActive=%ds | zoneAll=%ds (wild=%ds + capital=%ds) | legacyAfk=%ds",
            totalPlayed, totalPlayed / 3600, sessActive, zoneAllSec, zoneWildSec, zoneCapSec, sessAfk))
        for _, field in ipairs({ "quests", "kills", "deaths" }) do
            local metric = ov.sources[field]
            local known = metric.official ~= nil or metric.trackedKnown
            push(string.format("  %s: unified=%s | official=%s | tracked=%s | source=%s", field,
                known and tostring(metric.value) or "-", tostring(metric.official or "-"),
                metric.trackedKnown and tostring(metric.tracked) or "-", known and metric.source or "-"))
        end
        push(string.format("  Heritage: LP=%d/%d | ZE=%d/%d | raw=%d/%d",
            ov.legacyPointsCompleted or 0, ov.legacyPointsTotal or 0,
            ov.zoneExploreCompleted or 0, ov.zoneExploreTotal or 0,
            ov.legacyCompleted or 0, ov.legacyTotal or 0))

        -- Gold ledger categories summary
        local gCats = {}
        local gCount = 0
        for _, gl in ipairs(db.goldLedger or {}) do
            local c = gl.category or "other"
            gCats[c] = (gCats[c] or 0) + (gl.deltaCopper or 0)
            gCount = gCount + 1
        end
        local gParts = {}
        for c, amt in pairs(gCats) do
            gParts[#gParts + 1] = string.format("%s=%+dc", c, amt)
        end
        table.sort(gParts)
        push(string.format("  GoldLedger (%d rows): %s", gCount, #gParts > 0 and table.concat(gParts, ", ") or "(empty)"))

        -- Armory origin breakdown
        local oCounts = { baseline = 0, loot = 0, equip = 0, legacy = 0 }
        local gearTotal = 0
        for _, rec in pairs(db.gearCatalog or {}) do
            gearTotal = gearTotal + 1
            local ot = rec.originType
            if ot == "baseline" or ot == "loot" or ot == "equip" then
                oCounts[ot] = oCounts[ot] + 1
            else
                oCounts.legacy = oCounts.legacy + 1
            end
        end
        push(string.format("  Armory (%d items): baseline=%d loot=%d equip=%d legacy=%d",
            gearTotal, oCounts.baseline, oCounts.loot, oCounts.equip, oCounts.legacy))

        struct.reconciliation = {
            totalPlayedSec = totalPlayed,
            sessionsActiveSec = sessActive,
            zoneWildSec = zoneWildSec,
            zoneCapSec = zoneCapSec,
            questsUnified = ov.totalQuests or 0,
            questsOfficial = ov.sources.quests.official,
            questsTracked = ov.trackedQuests or 0,
            killsUnified = ov.totalKills or 0,
            killsOfficial = ov.sources.kills.official,
            killsTracked = ov.trackedKills or 0,
            deathsUnified = ov.totalDeaths or 0,
            deathsOfficial = ov.sources.deaths.official,
            deathsTracked = ov.trackedDeaths or 0,
            legacyPointsCompleted = ov.legacyPointsCompleted or 0,
            legacyPointsTotal = ov.legacyPointsTotal or 0,
            zoneExploreCompleted = ov.zoneExploreCompleted or 0,
            zoneExploreTotal = ov.zoneExploreTotal or 0,
            goldLedgerRows = gCount,
            armoryOrigins = oCounts,
        }
    else
        push("  AC.db or Analytics.GetOverview unavailable")
    end

    local reportText = table.concat(lines, "\n")
    struct.reportText = reportText
    if ForeverTaleDB then
        ForeverTaleDB.auditReport = struct
    end
    return reportText, struct
end

function AC.ShowAuditDialog()
    local C = AC.Charts
    if not C then
        local txt = AC.RunClientAudit()
        AC.Print(L["客户端数据审计已完成（已写入 ForeverTaleDB.auditReport）。"])
        return txt
    end
    if not AC.auditDialog then
        local d = CreateFrame("Frame", "ForeverTaleAuditFrame", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(640, 470)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
        d:SetFrameStrata("DIALOG")
        d:EnableMouse(true)
        d:SetMovable(true)
        d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart", d.StartMoving)
        d:SetScript("OnDragStop", d.StopMovingOrSizing)
        C.ApplyBox(d, C.COLORS.panelBg, C.COLORS.borderGold, 2)
        C.AddGoldCorners(d, 12, 2)

        local title = d:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 18, -14)
        title:SetText(L["ForeverTale 客户端实测审计报告（/ft audit）"])
        title:SetTextColor(0.95, 0.80, 0.45)

        local sub = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sub:SetPoint("TOPLEFT", 18, -36)
        sub:SetText(L["按 Ctrl+C / Cmd+C 复制全文；完整 197+ 统计字典已同步写入 SavedVariables (auditReport)"])
        sub:SetTextColor(0.66, 0.62, 0.54)

        local sf = CreateFrame("ScrollFrame", "ForeverTaleAuditScroll", d, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", 16, -58)
        sf:SetPoint("BOTTOMRIGHT", -36, 48)

        local eb = CreateFrame("EditBox", nil, sf)
        eb:SetMultiLine(true)
        eb:SetFontObject(GameFontHighlightSmall)
        eb:SetWidth(576)
        eb:SetAutoFocus(false)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)
        sf:SetScrollChild(eb)

        local rescanBtn = C.CreatePillButton(d, L["重新扫描"], 92, 26, function()
            local fresh = AC.RunClientAudit()
            eb:SetText(fresh or "")
            eb:SetFocus()
            eb:HighlightText()
        end)
        rescanBtn:SetPoint("BOTTOMLEFT", 16, 12)

        local selBtn = C.CreatePillButton(d, L["全选文本"], 92, 26, function()
            eb:SetFocus()
            eb:HighlightText()
        end, true)
        selBtn:SetPoint("LEFT", rescanBtn, "RIGHT", 8, 0)

        local closeBtn = C.CreatePillButton(d, L["关闭"], 86, 26, function() d:Hide() end)
        closeBtn:SetPoint("BOTTOMRIGHT", -16, 12)

        d.editBox = eb
        AC.auditDialog = d
    end

    local text = AC.RunClientAudit()
    AC.auditDialog.editBox:SetText(text or "")
    AC.auditDialog:Show()
    AC.auditDialog.editBox:SetFocus()
    AC.auditDialog.editBox:HighlightText()
    AC.Print(L["客户端实测审计完成：已弹出复制窗口，完整字典同步保存至 ForeverTaleDB.auditReport。"])
    return text
end
