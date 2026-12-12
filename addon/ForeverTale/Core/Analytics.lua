-- ForeverTale: Native In-Game Analytics Engine (v0.8.0)
-- Pure on-demand computation over ForeverTaleDB.
-- Zero OnUpdate loops, zero combat overhead, full Battle.net multi-character aggregation.

local _, AC = ...
local L = AC.L

local Analytics = {}
AC.Analytics = Analytics

local EMPTY_TBL = {}

local function GetLangKey()
    return (AC.IsEnglish and AC.IsEnglish()) and "en" or "zh"
end

local function GetEpochSafe(domain)
    return (AC.GetEpoch and AC.GetEpoch(domain)) or 0
end

local function CountKeys(tbl)
    if type(tbl) ~= "table" then return 0 end
    local n = 0
    for _ in pairs(tbl) do n = n + 1 end
    return n
end

-- Per-function zero-allocation memoization caches (invalidated by AC.Epochs + O(1) structural guards)
local listCharsCache = nil
local warbandCache = nil
local zonesCache = {}
local zfCache = {}
local overviewCache = {}
local levelJourneyCache = {}
local nemesisCache = {}
local goldCache = {}
local legacyBaseCache = nil
local legacyQueryCache = {}
local legacyQueryCount = 0

function Analytics.InvalidateCaches()
    listCharsCache = nil
    warbandCache = nil
    zonesCache = {}
    zfCache = {}
    overviewCache = {}
    levelJourneyCache = {}
    nemesisCache = {}
    goldCache = {}
    legacyBaseCache = nil
    legacyQueryCache = {}
    legacyQueryCount = 0
end

local GOLD_CAT_LABELS = {
    quest   = "任务赏金",
    loot    = "拾取与掉落",
    vendor  = "商人买卖",
    repair  = "装备修理",
    flight  = "鸟点飞行",
    taxi    = "鸟点飞行",
    mount   = "坐骑骑术",
    trainer = "技能训练",
    ah      = "拍卖行",
    auction = "拍卖行",
    mail    = "邮件往来",
    trade   = "玩家交易",
    rollup  = "未分类归档",
    other   = "其他收支",
}

local function FormatDateShort(ts)
    if not ts or ts <= 0 then
        return "--"
    end
    return date("%m-%d %H:%M", ts)
end

local function FormatDayKey(ts)
    if not ts or ts <= 0 then
        return L["未知日期"]
    end
    return date("%Y-%m-%d", ts)
end

function Analytics.GetGoldCategoryLabel(cat)
    local key = GOLD_CAT_LABELS[cat]
    if key then
        return L[key]
    end
    return cat or L["其他"]
end

function Analytics.GetCharacterDB(charKey)
    local key = charKey or AC.charKey
    local chars = ForeverTaleDB and ForeverTaleDB.characters
    local db = chars and chars[key]
    if key == AC.charKey then return db or AC.db, true end
    -- A stale selection must never masquerade as the currently logged-in alt.
    return db, false
end

-- Classic / WoW Forever offline Rested XP real-time projection:
-- 5% of a level per 8 hours in an inn/city (1.25% outdoors), capped at 150% (1.5 levels).
local REST_PER_8H = 0.05
local REST_AWAY_FACTOR = 0.25
local REST_CAP_LEVELS = 1.5
local MAX_CLASSIC_LEVEL = 60

function Analytics.ProjectRestedXP(db, isLive, now)
    now = now or AC.Now()
    local s = (db and db.summary) or {}
    local lv = s.currentLevel or 1
    if isLive then
        lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), lv)
    end
    local capLv = (type(GetMaxPlayerLevel) == "function" and AC.SafeNumber(AC.SafeCall(GetMaxPlayerLevel), MAX_CLASSIC_LEVEL)) or MAX_CLASSIC_LEVEL
    if capLv <= 0 then capLv = MAX_CLASSIC_LEVEL end
    if lv >= capLv then
        return {
            isMaxLevel = true,
            current = 0,
            xpMax = 0,
            pct = 0,
            isCapped = false,
            isResting = false,
            isLive = isLive == true,
            lastSeenAt = s.lastLogoutAt or s.restedSavedAt or 0,
        }
    end

    local xpMax = tonumber(s.xpMax) or 0
    local rested = tonumber(s.restedXP) or 0
    local isResting = (s.isResting == true)
    local savedAt = math.max(tonumber(s.restedSavedAt) or 0, tonumber(s.lastLogoutAt) or 0)

    if isLive then
        local liveMax = AC.SafeNumber(AC.SafeCall(UnitXPMax, "player"), 0)
        if liveMax > 0 then xpMax = liveMax end
        if type(GetXPExhaustion) == "function" then
            local rawEx = AC.SafeCall(GetXPExhaustion)
            if AC.IsSafeValue(rawEx) then
                rested = (type(rawEx) == "number" and rawEx > 0) and rawEx or 0
            end
        end
        if type(IsResting) == "function" then
            local r = AC.SafeBool(AC.SafeCall(IsResting))
            if r ~= nil then isResting = r end
        end
    elseif xpMax > 0 and savedAt > 0 and now > savedAt then
        local elapsedHours = (now - savedAt) / 3600
        local ratePerHour = (REST_PER_8H / 8) * (isResting and 1.0 or REST_AWAY_FACTOR)
        local gained = xpMax * ratePerHour * elapsedHours
        rested = math.min(xpMax * REST_CAP_LEVELS, rested + gained)
    end

    local capXP = xpMax * REST_CAP_LEVELS
    local pct = (xpMax > 0) and math.min(150, math.floor((rested / xpMax) * 100 + 0.5)) or 0
    return {
        isMaxLevel = false,
        current = math.floor(rested + 0.5),
        xpMax = xpMax,
        pct = pct,
        isCapped = (xpMax > 0 and rested >= capXP - 1),
        isResting = isResting,
        isLive = isLive == true,
        lastSeenAt = savedAt,
    }
end

function Analytics.ListCharacters()
    local chars = ForeverTaleDB and ForeverTaleDB.characters or nil
    if not chars then
        return {}
    end
    local now = AC.Now()
    local minuteBucket = math.floor(now / 60)
    local lang = GetLangKey()
    local liveKey = AC.charKey
    local epMeta = GetEpochSafe("meta")
    local epGold = GetEpochSafe("gold")
    local epXp = GetEpochSafe("xp")
    local liveSummary = (chars[liveKey] and chars[liveKey].summary) or EMPTY_TBL
    local liveMoney = AC.ReadCounter(AC.SafeCall(GetMoney)) or liveSummary.lastMoney or 0
    local liveLv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 0)

    local charCount, sig = 0, 0
    for guid, db in pairs(chars) do
        charCount = charCount + 1
        local s = db and db.summary or EMPTY_TBL
        if guid ~= liveKey then
            sig = sig + (s.lastMoney or 0) + (s.currentLevel or 1) * 131 + (s.totalPlayedSec or 0) * 7
        end
    end

    if listCharsCache and listCharsCache.chars == chars and listCharsCache.charCount == charCount
        and listCharsCache.sig == sig and listCharsCache.liveKey == liveKey and listCharsCache.lang == lang
        and listCharsCache.epMeta == epMeta and listCharsCache.epGold == epGold and listCharsCache.epXp == epXp
        and listCharsCache.minuteBucket == minuteBucket and listCharsCache.liveLv == liveLv then
        local liveRow = listCharsCache.liveRow
        if liveRow then
            if AC.GetLivePlayedSeconds then
                liveRow.totalPlayedSec = select(1, AC.GetLivePlayedSeconds())
            end
            liveRow.moneyCopper = liveMoney
            liveRow.lastSeenAt = now
        end
        return listCharsCache.result
    end

    local list = {}
    local liveRowRef = nil
    for guid, db in pairs(chars) do
        local isLive = (guid == liveKey)
        local meta = db.meta or {}
        local s = db.summary or {}
        local totalPlayed = s.totalPlayedSec or 0
        local level = s.currentLevel or 1
        if isLive and AC.GetLivePlayedSeconds then
            totalPlayed = select(1, AC.GetLivePlayedSeconds())
            level = (liveLv > 0) and liveLv or AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), level)
        end
        local rested = Analytics.ProjectRestedXP(db, isLive, now)
        local row = {
            guid = guid,
            isLive = isLive,
            name = meta.name or L["未知角色"],
            realm = meta.realm or L["无限服"],
            race = meta.race or "",
            className = meta.className or "",
            classToken = meta.classToken or "",
            faction = meta.faction or "",
            level = level,
            totalPlayedSec = totalPlayed,
            moneyCopper = isLive and liveMoney or (s.lastMoney or 0),
            rested = rested,
            restedPct = rested and rested.pct or 0,
            lastSeenAt = isLive and now or (s.lastLogoutAt or s.restedSavedAt or 0),
        }
        if isLive then liveRowRef = row end
        table.insert(list, row)
    end
    table.sort(list, function(a, b)
        if a.isLive ~= b.isLive then
            return a.isLive
        end
        if a.totalPlayedSec ~= b.totalPlayedSec then
            return a.totalPlayedSec > b.totalPlayedSec
        end
        return a.name < b.name
    end)

    listCharsCache = {
        chars = chars,
        charCount = charCount,
        sig = sig,
        liveKey = liveKey,
        lang = lang,
        epMeta = epMeta,
        epGold = epGold,
        epXp = epXp,
        minuteBucket = minuteBucket,
        liveLv = liveLv,
        liveRow = liveRowRef,
        result = list,
    }
    return list
end

function Analytics.GetWarbandGoldSummary()
    local chars = Analytics.ListCharacters()
    local totalCopper = 0
    local totalPlayedSec = 0
    local charCount = #chars
    for i = 1, charCount do
        local ch = chars[i]
        totalCopper = totalCopper + (ch.moneyCopper or 0)
        totalPlayedSec = totalPlayedSec + (ch.totalPlayedSec or 0)
    end

    if warbandCache and warbandCache.chars == chars and warbandCache.charCount == charCount
        and warbandCache.totalCopper == totalCopper and warbandCache.totalPlayedSec == totalPlayedSec then
        return warbandCache.result
    end

    local realms = {}
    local realmCount = 0
    for i = 1, charCount do
        local rm = chars[i].realm or ""
        if rm ~= "" and not realms[rm] then
            realms[rm] = true
            realmCount = realmCount + 1
        end
    end

    local rows = {}
    for i = 1, charCount do
        local ch = chars[i]
        local copper = ch.moneyCopper or 0
        local pct = (totalCopper > 0) and math.floor((copper / totalCopper) * 100 + 0.5) or 0
        rows[i] = {
            guid = ch.guid,
            name = ch.name,
            realm = ch.realm or "",
            level = ch.level or 1,
            classToken = ch.classToken or "",
            className = ch.className or "",
            isLive = ch.isLive == true,
            moneyCopper = copper,
            pct = pct,
            totalPlayedSec = ch.totalPlayedSec or 0,
        }
    end
    table.sort(rows, function(a, b)
        if a.moneyCopper ~= b.moneyCopper then
            return a.moneyCopper > b.moneyCopper
        end
        if a.isLive ~= b.isLive then
            return a.isLive
        end
        if a.level ~= b.level then
            return a.level > b.level
        end
        return (a.name or "") < (b.name or "")
    end)

    local out = {
        totalCopper = totalCopper,
        totalPlayedSec = totalPlayedSec,
        charCount = #rows,
        multiRealm = realmCount > 1,
        rows = rows,
    }
    warbandCache = {
        chars = chars,
        charCount = charCount,
        totalCopper = totalCopper,
        totalPlayedSec = totalPlayedSec,
        result = out,
    }
    return out
end

function Analytics.AppendWarbandGoldTooltip(tooltip, summary, opts)
    if not tooltip then return end
    summary = summary or Analytics.GetWarbandGoldSummary()
    if not summary or summary.charCount <= 0 then return end
    opts = opts or {}

    local maxRows = opts.maxRows or 12
    local showPct = opts.showPct ~= false
    local compact = opts.compact == true

    if compact then
        tooltip:AddDoubleLine(
            string.format(L["战网总金币（%d 角色）："], summary.charCount),
            AC.FormatMoney(summary.totalCopper or 0),
            0.78, 0.75, 0.70, 0.99, 0.88, 0.50
        )
        if summary.charCount < 2 then
            return
        end
    else
        tooltip:SetText(L["战网家族合库明细"], 0.98, 0.84, 0.44)
        tooltip:AddDoubleLine(
            string.format(L["全账号总计（%d 名角色）："], summary.charCount),
            AC.FormatMoney(summary.totalCopper or 0),
            0.78, 0.75, 0.70, 0.99, 0.88, 0.50
        )
        tooltip:AddLine(" ")
    end

    local shown = math.min(#summary.rows, maxRows)
    for i = 1, shown do
        local r = summary.rows[i]
        local cr, cg, cb = AC.GetClassColorRGB(r.classToken)
        local realmPart = (summary.multiRealm and r.realm ~= "") and (" · " .. r.realm) or ""
        local prefix = compact and "  " or ""
        local leftTxt = string.format("%s%s%s  |cFF9E9484Lv.%d%s|r",
            prefix, r.name or L["未知角色"], r.isLive and " ★" or "", r.level or 1, realmPart)
        local rightTxt = AC.FormatMoney(r.moneyCopper or 0)
        if showPct and (summary.totalCopper or 0) > 0 then
            rightTxt = string.format("%s  |cFF9E9484(%d%%)|r", rightTxt, r.pct or 0)
        end
        tooltip:AddDoubleLine(leftTxt, rightTxt, cr, cg, cb, 0.96, 0.86, 0.54)
    end

    if #summary.rows > shown then
        local restCopper = 0
        for i = shown + 1, #summary.rows do
            restCopper = restCopper + (summary.rows[i].moneyCopper or 0)
        end
        local prefix = compact and "  " or ""
        tooltip:AddDoubleLine(
            prefix .. string.format(L["+ 其他 %d 名角色"], #summary.rows - shown),
            AC.FormatMoney(restCopper),
            0.66, 0.62, 0.54, 0.86, 0.76, 0.46
        )
    end

    if not compact then
        tooltip:AddLine(" ")
        tooltip:AddLine(opts.footerHint or L["各角色登录一次后自动同步最新随身金币"], 0.56, 0.90, 0.86)
    end
end

local function CollectZonesMap(db, isLive, charKey)
    if not db then return {} end
    local effKey = charKey or (isLive and (AC.charKey or "__live__")) or tostring(db)
    local lang = GetLangKey()
    local epZone = GetEpochSafe("zone")
    local epMeta = GetEpochSafe("meta")
    local zsList = db.zoneSessions or EMPTY_TBL
    local qeList = db.questEvents or EMPTY_TBL
    local drList = db.deathRecords or EMPTY_TBL
    local ztt = db.summary and db.summary.zoneTimeTotals or nil
    local cz = (isLive and AC.state and AC.state.currentZone) or nil
    local czMapId = cz and cz.mapId or 0
    local czZone = cz and cz.zone or ""
    local czLv = cz and cz.level or 0
    local czSec = cz and (cz.activeSeconds or 0) or 0

    local slot = zonesCache[effKey]
    if slot and slot.db == db and slot.isLive == isLive and slot.lang == lang
        and slot.epZone == epZone and slot.epMeta == epMeta
        and slot.zsLen == #zsList and slot.qeLen == #qeList and slot.drLen == #drList and slot.ztt == ztt
        and slot.czMapId == czMapId and slot.czZone == czZone and slot.czLv == czLv then
        if isLive and czSec ~= slot.lastCzSec then
            slot.lastCzSec = czSec
            local liveRow = slot.liveZoneRow
            if liveRow then
                liveRow.activeSec = (slot.liveZoneBaseSec or 0) + czSec
                local idx = slot.liveZoneIdx
                local sorted = slot.result
                while idx and idx > 1 and sorted[idx].activeSec > sorted[idx - 1].activeSec do
                    sorted[idx], sorted[idx - 1] = sorted[idx - 1], sorted[idx]
                    idx = idx - 1
                end
                slot.liveZoneIdx = idx
            end
        end
        return slot.result
    end

    local byKey = {}
    local mapIdToName = {}
    local nameToMapId = {}
    local mapIdZoneScore = {}
    local zoneMeta = (AC.Heritage and AC.Heritage.ZONE_META) or {}

    local function registerNameCandidate(mapId, name, weight)
        if type(mapId) ~= "number" or mapId <= 0 or type(name) ~= "string" or name == "" or name == L["未知区域"] then
            return
        end
        if not nameToMapId[name] then
            nameToMapId[name] = mapId
        end
        if not mapIdToName[mapId] and C_Map and C_Map.GetMapInfo and AC.ResolveCanonicalZone then
            local _, cname = AC.ResolveCanonicalZone(mapId, "")
            if cname ~= "" and cname ~= L["未知区域"] then
                mapIdToName[mapId] = cname
                nameToMapId[cname] = mapId
                return
            end
        end
        -- Offline fallback: prioritize canonical Classic zone names in ZONE_META, else highest weight
        local score = (weight or 1) + (zoneMeta[name] and 100000000 or 0)
        mapIdZoneScore[mapId] = mapIdZoneScore[mapId] or {}
        mapIdZoneScore[mapId][name] = (mapIdZoneScore[mapId][name] or 0) + score
    end

    if type(ztt) == "table" then
        for _, zt in pairs(ztt) do
            registerNameCandidate(zt.m or zt.mapId, zt.z or zt.zone, (zt.s or zt.activeSeconds or 1) + 1)
        end
    end
    for _, zs in ipairs(zsList) do
        registerNameCandidate(zs.mapId, zs.zone, (zs.activeSeconds or 1) + 1)
    end
    if cz then
        registerNameCandidate(cz.mapId, cz.zone, (cz.activeSeconds or 1) + 1)
    end
    for _, q in ipairs(qeList) do
        registerNameCandidate(q.mapId, q.zone, 5)
    end
    for _, d in ipairs(drList) do
        registerNameCandidate(d.mapId, d.zone, 5)
    end

    for mapId, candidates in pairs(mapIdZoneScore) do
        if not mapIdToName[mapId] then
            local bestName, bestScore = nil, -1
            for nm, sc in pairs(candidates) do
                if sc > bestScore then
                    bestScore = sc
                    bestName = nm
                end
            end
            if bestName then
                mapIdToName[mapId] = bestName
                nameToMapId[bestName] = mapId
            end
        end
    end

    local function resolveKeyAndName(mapId, rawZone)
        local mid = (type(mapId) == "number" and mapId > 0) and mapId or 0
        if mid == 0 and type(rawZone) == "string" and rawZone ~= "" and nameToMapId[rawZone] then
            mid = nameToMapId[rawZone]
        end
        local canonicalId = mid
        local canonicalName = ""
        if mid > 0 then
            if AC.ResolveCanonicalZone and C_Map and C_Map.GetMapInfo then
                canonicalId, canonicalName = AC.ResolveCanonicalZone(mid, rawZone)
            end
            if canonicalName == "" or canonicalName == L["未知区域"] then
                canonicalName = mapIdToName[mid] or rawZone or ""
            end
        else
            canonicalName = rawZone or ""
        end
        if canonicalName == "" then
            canonicalName = L["未知区域"]
        end
        if AC.IsCapitalCity and AC.IsCapitalCity(canonicalId, canonicalName) then
            return nil, nil
        end
        -- Strictly one entry per map: unify by canonical mapId when known, else by zone name
        local aggKey = (canonicalId > 0) and ("map:" .. tostring(canonicalId)) or ("name:" .. canonicalName)
        return aggKey, canonicalName, canonicalId
    end

    local function ensure(mapId, rawZone)
        local key, zName, cid = resolveKeyAndName(mapId, rawZone)
        if not key then
            return nil
        end
        if not byKey[key] then
            byKey[key] = {
                mapId = (cid and cid > 0) and cid or ((type(mapId) == "number" and mapId > 0) and mapId or 0),
                zone = zName,
                activeSec = 0,
                visits = 0,
                minLv = 999,
                maxLv = 0,
                quests = 0,
                deaths = 0,
            }
        end
        return byKey[key]
    end

    -- Include lossless Schema v8 rolled-up zone totals first
    if type(ztt) == "table" then
        for _, zt in pairs(ztt) do
            local row = ensure(zt.m or zt.mapId, zt.z or zt.zone)
            if row then
                row.activeSec = row.activeSec + (zt.s or zt.activeSeconds or 0)
                row.visits = row.visits + (zt.v or zt.visits or 1)
                local lo = zt.lo or zt.minLv or 1
                local hi = zt.hi or zt.maxLv or lo
                if lo < row.minLv then row.minLv = lo end
                if hi > row.maxLv then row.maxLv = hi end
            end
        end
    end

    for _, zs in ipairs(zsList) do
        local row = ensure(zs.mapId, zs.zone)
        if row then
            row.activeSec = row.activeSec + (zs.activeSeconds or 0)
            row.visits = row.visits + (zs.visits or 1)
            local lv = zs.level or 1
            if lv < row.minLv then row.minLv = lv end
            if lv > row.maxLv then row.maxLv = lv end
        end
    end

    local liveZoneRow, liveZoneBaseSec = nil, 0
    if cz and cz.zone then
        local row = ensure(cz.mapId, cz.zone)
        if row then
            liveZoneRow = row
            liveZoneBaseSec = row.activeSec
            row.activeSec = row.activeSec + czSec
            local lv = cz.level or 1
            if lv < row.minLv then row.minLv = lv end
            if lv > row.maxLv then row.maxLv = lv end
            if row.visits == 0 then row.visits = 1 end
        end
    end

    for _, q in ipairs(qeList) do
        local row = ensure(q.mapId, q.zone)
        if row then
            row.quests = row.quests + 1
        end
    end

    for _, d in ipairs(drList) do
        local row = ensure(d.mapId, d.zone)
        if row then
            row.deaths = row.deaths + 1
        end
    end

    local sorted = {}
    for _, row in pairs(byKey) do
        if row.minLv == 999 then row.minLv = 1 end
        if row.activeSec > 0 or row.quests > 0 or row.deaths > 0 then
            table.insert(sorted, row)
        end
    end
    table.sort(sorted, function(a, b)
        if a.activeSec ~= b.activeSec then
            return a.activeSec > b.activeSec
        end
        return a.quests > b.quests
    end)

    local liveZoneIdx = nil
    if liveZoneRow then
        for i = 1, #sorted do
            if sorted[i] == liveZoneRow then
                liveZoneIdx = i
                break
            end
        end
    end

    zonesCache[effKey] = {
        db = db,
        isLive = isLive,
        lang = lang,
        epZone = epZone,
        epMeta = epMeta,
        zsLen = #zsList,
        qeLen = #qeList,
        drLen = #drList,
        ztt = ztt,
        czMapId = czMapId,
        czZone = czZone,
        czLv = czLv,
        lastCzSec = czSec,
        liveZoneRow = liveZoneRow,
        liveZoneBaseSec = liveZoneBaseSec,
        liveZoneIdx = liveZoneIdx,
        result = sorted,
    }
    return sorted
end

function Analytics.GetZoneFootprint(charKey)
    local db, isLive = Analytics.GetCharacterDB(charKey)
    if not db then
        return {}
    end
    return CollectZonesMap(db, isLive, charKey)
end

local function ComputeArchetype(db, sources, level, totalPlayedSec, zones, legacyDone, flightsCount)
    local deaths = sources.deaths.value
    local quests = sources.quests.value
    local kills = sources.kills.value
    local className = (db.meta and db.meta.className) or L["冒险者"]

    local prefix = L["艾泽拉斯行者"]
    if sources.deaths.official == 0 and level >= 15 then
        prefix = L["不灭铁人"]
    elseif deaths <= 3 and totalPlayedSec >= 36000 then
        prefix = L["坚毅先锋"]
    elseif quests >= 120 then
        prefix = L["博学行者"]
    elseif kills >= 400 then
        prefix = L["铁血猎手"]
    elseif flightsCount >= 10 then
        prefix = L["云端旅人"]
    end

    local suffix = className
    if legacyDone >= 10 then
        suffix = L["传承筑梦者"]
    elseif legacyDone >= 1 then
        suffix = L["无限服探索者"]
    elseif #zones >= 8 then
        suffix = L["万里踏足者"]
    end

    local traits = {}
    if deaths == 0 and level >= 10 then
        table.insert(traits, sources.deaths.official == 0 and L["零阵亡纪录"] or L["记录期内保持零阵亡"])
    elseif deaths > 0 then
        table.insert(traits, string.format(L["%d次阵亡"], deaths))
    end
    if legacyDone > 0 then
        table.insert(traits, string.format(L["传承 %d 项"], legacyDone))
    end
    if zones[1] and zones[1].activeSec >= 3600 then
        table.insert(traits, L["最爱"] .. zones[1].zone)
    end
    if flightsCount >= 3 then
        table.insert(traits, string.format(L["航旅 %d 次"], flightsCount))
    end
    if #traits == 0 then
        table.insert(traits, L["无限服纯手打"])
    end

    return prefix .. " · " .. suffix, traits
end

function Analytics.GetOverview(charKey)
    local db, isLive = Analytics.GetCharacterDB(charKey)
    if not db then
        return nil
    end
    local effKey = charKey or AC.charKey or "__live__"
    local lang = GetLangKey()
    local meta = db.meta or EMPTY_TBL
    local s = db.summary or EMPTY_TBL

    local totalPlayedSec = s.totalPlayedSec or 0
    local levelPlayedSec = s.levelPlayedSec or 0
    local level = s.currentLevel or 1
    local moneyCopper = s.lastMoney or 0
    local xpPct = 0

    if isLive then
        if AC.GetLivePlayedSeconds then
            totalPlayedSec, levelPlayedSec = AC.GetLivePlayedSeconds()
        end
        level = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), level)
        moneyCopper = AC.ReadCounter(AC.SafeCall(GetMoney)) or moneyCopper
        local xp = AC.SafeNumber(AC.SafeCall(UnitXP, "player"), 0)
        local xpMax = AC.SafeNumber(AC.SafeCall(UnitXPMax, "player"), 1)
        if xpMax > 0 then
            xpPct = math.floor((xp / xpMax) * 100 + 0.5)
        end
    end

    local epZone = GetEpochSafe("zone")
    local epHeritage = GetEpochSafe("heritage")
    local epMeta = GetEpochSafe("meta")
    local profVer = (AC.Profile and AC.Profile._dataVersion) or 0
    local hSum = (isLive and AC.Heritage and AC.Heritage.GetSummary) and AC.Heritage.GetSummary() or nil
    local hScanned = (hSum and hSum.scanned == true) or false
    local hComp = (hSum and hSum.completed) or 0
    local msLen = #(db.milestones or EMPTY_TBL)
    local zsLen = #(db.zoneSessions or EMPTY_TBL)
    local flLen = #(db.flightRecords or EMPTY_TBL)
    local spUpdated = (db.serverProfile and db.serverProfile.updatedAt) or 0
    local ahRef = ForeverTaleDB and ForeverTaleDB.accountHeritage or nil
    local curTrackedQuests = s.totalQuests or 0

    local slot = overviewCache[effKey]
    if slot and slot.db == db and slot.isLive == isLive and slot.lang == lang and slot.level == level
        and slot.epZone == epZone and slot.profVer == profVer
        and slot.epHeritage == epHeritage and slot.epMeta == epMeta
        and slot.hScanned == hScanned and slot.hComp == hComp and slot.msLen == msLen
        and slot.zsLen == zsLen and slot.flLen == flLen and slot.spUpdated == spUpdated and slot.ahRef == ahRef
        and slot.tKills == (s.totalKills or 0)
        and slot.tDeaths == (s.totalDeaths or 0) and slot.tFlights == (s.totalFlights or 0)
        and slot.legComp == (s.legacyCompleted or 0) and slot.lpComp == (s.legacyPointsCompleted or 0)
        and slot.zeComp == (s.zoneExploreCompleted or 0)
        and ((curTrackedQuests >= 120) == (slot.tQuests >= 120))
        and ((totalPlayedSec >= 36000) == (slot.result.totalPlayedSec >= 36000)) then
        -- Lightweight live overlay (0 allocations!)
        local out = slot.result
        out.totalPlayedSec = totalPlayedSec
        out.levelPlayedSec = levelPlayedSec
        out.moneyCopper = moneyCopper
        out.xpPct = xpPct
        if curTrackedQuests ~= slot.tQuests then
            slot.tQuests = curTrackedQuests
            out.trackedQuests = curTrackedQuests
            out.sources.quests.tracked = curTrackedQuests
            out.sources.quests.trackedKnown = s.totalQuests ~= nil
            if out.sources.quests.source == "tracked" then
                out.totalQuests = curTrackedQuests
                out.sources.quests.value = curTrackedQuests
            end
        end
        if isLive then
            CollectZonesMap(db, true, charKey)
        end
        return out
    end

    local zones = CollectZonesMap(db, isLive, charKey)
    local legacyCompleted = s.legacyCompleted or 0
    local legacyTotal = s.legacyTotal or 0
    local legacyPointsCompleted = s.legacyPointsCompleted or 0
    local legacyPointsTotal = s.legacyPointsTotal or 0
    local zoneExploreCompleted = s.zoneExploreCompleted or 0
    local zoneExploreTotal = s.zoneExploreTotal or 0

    if hScanned and hSum then
        legacyCompleted = hSum.completed
        legacyTotal = hSum.total
        legacyPointsCompleted = hSum.legacyPointsCompleted or 0
        legacyPointsTotal = hSum.legacyPointsTotal or 0
        zoneExploreCompleted = hSum.zoneExploreCompleted or 0
        zoneExploreTotal = hSum.zoneExploreTotal or 0
    elseif legacyPointsTotal == 0 then
        if type(ahRef) == "table" and next(ahRef) ~= nil and AC.ExpandHeritageEntry then
            local es = db.exploreState
            for id, ae in pairs(ahRef) do
                local exp = AC.ExpandHeritageEntry(id, ae, es)
                if exp then
                    legacyTotal = legacyTotal + 1
                    if exp.completed then legacyCompleted = legacyCompleted + 1 end
                    if exp.isLegacyPoint then
                        legacyPointsTotal = legacyPointsTotal + 1
                        if exp.completed then legacyPointsCompleted = legacyPointsCompleted + 1 end
                    elseif exp.isZoneExplore then
                        zoneExploreTotal = zoneExploreTotal + 1
                        if exp.completed then zoneExploreCompleted = zoneExploreCompleted + 1 end
                    end
                end
            end
        elseif #(db.legacySnapshot or EMPTY_TBL) > 0 and AC.Heritage and AC.Heritage.ClassifyEntry then
            for _, snap in ipairs(db.legacySnapshot) do
                local isZ, _, isLP = AC.Heritage.ClassifyEntry(snap.name, snap.catName)
                if isLP then
                    legacyPointsTotal = legacyPointsTotal + 1
                    if snap.completed then legacyPointsCompleted = legacyPointsCompleted + 1 end
                elseif isZ then
                    zoneExploreTotal = zoneExploreTotal + 1
                    if snap.completed then zoneExploreCompleted = zoneExploreCompleted + 1 end
                end
            end
        end
    end

    local flightsCount = math.max(s.totalFlights or 0, flLen)
    local sources = AC.Profile.GetSourceReport(charKey).metrics
    local archetypeTitle, traits = ComputeArchetype(db, sources, level, totalPlayedSec, zones,
        legacyPointsTotal > 0 and legacyPointsCompleted or legacyCompleted, flightsCount)

    -- Recent milestones (newest first)
    local recentMilestones = {}
    local msList = db.milestones or EMPTY_TBL
    for i = #msList, math.max(1, #msList - 7), -1 do
        table.insert(recentMilestones, msList[i])
    end

    -- Top 6 zones
    local topZones = {}
    for i = 1, math.min(6, #zones) do
        topZones[i] = zones[i]
    end

    local out = {
        isLive = isLive,
        meta = meta,
        level = level,
        xpPct = xpPct,
        totalPlayedSec = totalPlayedSec,
        levelPlayedSec = levelPlayedSec,
        moneyCopper = moneyCopper,
        sources = sources,
        totalQuests = sources.quests.value,
        trackedQuests = sources.quests.tracked,
        officialQuests = sources.quests.official or 0,
        totalKills = sources.kills.value,
        trackedKills = sources.kills.tracked,
        officialKills = sources.kills.official or 0,
        totalDeaths = sources.deaths.value,
        trackedDeaths = sources.deaths.tracked,
        officialDeaths = sources.deaths.official or 0,
        hasOfficialStats = sources.quests.official ~= nil or sources.kills.official ~= nil or sources.deaths.official ~= nil,
        totalFlights = flightsCount,
        totalFlightSeconds = s.totalFlightSeconds or 0,
        legacyCompleted = legacyCompleted,
        legacyTotal = legacyTotal,
        legacyPointsCompleted = legacyPointsCompleted,
        legacyPointsTotal = legacyPointsTotal,
        zoneExploreCompleted = zoneExploreCompleted,
        zoneExploreTotal = zoneExploreTotal,
        archetypeTitle = archetypeTitle,
        traits = traits,
        topZones = topZones,
        recentMilestones = recentMilestones,
        zonesVisited = #zones,
    }
    overviewCache[effKey] = {
        db = db,
        isLive = isLive,
        lang = lang,
        level = level,
        epZone = epZone,
        profVer = profVer,
        epHeritage = epHeritage,
        epMeta = epMeta,
        hScanned = hScanned,
        hComp = hComp,
        msLen = msLen,
        zsLen = zsLen,
        flLen = flLen,
        spUpdated = spUpdated,
        ahRef = ahRef,
        tQuests = out.trackedQuests,
        tKills = out.trackedKills,
        tDeaths = out.trackedDeaths,
        tFlights = s.totalFlights or 0,
        legComp = s.legacyCompleted or 0,
        lpComp = s.legacyPointsCompleted or 0,
        zeComp = s.zoneExploreCompleted or 0,
        result = out,
    }
    return out
end

function Analytics.GetLevelJourney(charKey, fromLv, toLv)
    local db, isLive = Analytics.GetCharacterDB(charKey)
    if not db then
        return { rows = {}, bars = {}, count = 0, totalSec = 0, avgSec = 0 }
    end
    fromLv = fromLv or 1
    toLv = toLv or 60
    local effKey = charKey or AC.charKey or "__live__"
    local lang = GetLangKey()
    local epXp = GetEpochSafe("xp")
    local epMeta = GetEpochSafe("meta")

    local curLv = (db.summary and db.summary.currentLevel) or 1
    local curSec = (db.summary and db.summary.levelPlayedSec) or 0
    if isLive then
        curLv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), curLv)
        if AC.GetLivePlayedSeconds then
            curSec = select(2, AC.GetLivePlayedSeconds())
        end
    end
    local lhList = db.levelHistory or EMPTY_TBL
    local minBucket = math.floor(curSec / 60)

    local slot = levelJourneyCache[effKey]
    if slot and slot.db == db and slot.isLive == isLive and slot.lang == lang
        and slot.fromLv == fromLv and slot.toLv == toLv
        and slot.epXp == epXp and slot.epMeta == epMeta
        and slot.lhLen == #lhList and slot.curLv == curLv and slot.minBucket == minBucket then
        if slot.liveBar then
            slot.liveBar.value = curSec / 3600
        end
        return slot.result
    end

    local rows = {}
    local bars = {}
    local totalSec = 0
    local fastest, slowest = nil, nil

    local seenBarLv = {}
    for _, lv in ipairs(lhList) do
        local reachedLv = lv.level or 1
        local completedLv = math.max(1, reachedLv - 1)
        if completedLv >= fromLv and completedLv <= toLv and not seenBarLv[completedLv] then
            seenBarLv[completedLv] = true
            local sec = lv.levelPlayedSec or 0
            totalSec = totalSec + sec
            local item = {
                level = reachedLv,
                completedLevel = completedLv,
                durationSec = sec,
                totalPlayedSec = lv.totalPlayedSec or 0,
                zone = lv.zone or L["未知区域"],
                triggerSource = lv.triggerSource or L["冒险探索"],
                reachedAt = lv.reachedAt or 0,
                isCurrent = false,
            }
            table.insert(rows, item)
            table.insert(bars, {
                label = tostring(completedLv),
                value = sec / 3600,
                displayValue = AC.FormatDuration(sec),
                accent = "gold",
                tooltipTitle = string.format(L["Lv.%d -> Lv.%d"], completedLv, reachedLv),
                tooltipLines = {
                    string.format(L["Lv.%d 停留耗时："], completedLv) .. AC.FormatDuration(sec),
                    L["达成地点："] .. item.zone,
                    L["升级来源："] .. item.triggerSource,
                    L["记录时间："] .. FormatDateShort(item.reachedAt),
                },
            })
            if sec > 0 then
                if not fastest or sec < fastest.durationSec then fastest = item end
                if not slowest or sec > slowest.durationSec then slowest = item end
            end
        end
    end

    local liveBarRef = nil
    if curLv >= fromLv and curLv <= toLv and curSec > 0 then
        liveBarRef = {
            label = tostring(curLv) .. "*",
            value = curSec / 3600,
            displayValue = AC.FormatDuration(curSec),
            accent = "teal",
            tooltipTitle = string.format(L["当前等级 Lv.%d（进行中）"], curLv),
            tooltipLines = {
                L["本级已耗时："] .. AC.FormatDuration(curSec),
                L["提示：升级后将正式刻入编年史"],
            },
        }
        table.insert(bars, liveBarRef)
    end

    if #bars > 18 then
        local sliced = {}
        for i = #bars - 17, #bars do
            table.insert(sliced, bars[i])
        end
        bars = sliced
    end

    local avgSec = (#rows > 0) and math.floor(totalSec / #rows) or 0
    local out = {
        rows = rows,
        bars = bars,
        count = #rows,
        totalSec = totalSec,
        avgSec = avgSec,
        fastest = fastest,
        slowest = slowest,
    }
    levelJourneyCache[effKey] = {
        db = db,
        isLive = isLive,
        lang = lang,
        fromLv = fromLv,
        toLv = toLv,
        epXp = epXp,
        epMeta = epMeta,
        lhLen = #lhList,
        curLv = curLv,
        minBucket = minBucket,
        liveBar = liveBarRef,
        result = out,
    }
    return out
end

function Analytics.GetZonesAndFlights(charKey)
    local db, isLive = Analytics.GetCharacterDB(charKey)
    if not db then
        return { zones = {}, flights = { totalFlights = 0, totalSeconds = 0, totalCostCopper = 0, routes = {}, recent = {} } }
    end

    local zones = CollectZonesMap(db, isLive, charKey)
    local effKey = charKey or AC.charKey or "__live__"
    local lang = GetLangKey()
    local epZone = GetEpochSafe("zone")
    local epMeta = GetEpochSafe("meta")
    local records = db.flightRecords or EMPTY_TBL
    local s = db.summary or EMPTY_TBL

    local slot = zfCache[effKey]
    if slot and slot.db == db and slot.zones == zones and slot.lang == lang
        and slot.epZone == epZone and slot.epMeta == epMeta
        and slot.flLen == #records and slot.tFl == (s.totalFlights or 0) and slot.tFlSec == (s.totalFlightSeconds or 0) then
        return slot.result
    end

    local totalFlights = #records
    local totalSec = 0
    local totalCost = 0
    local routeMap = {}

    for _, fl in ipairs(records) do
        local dur = fl.durationSec or 0
        local cost = fl.costCopper or 0
        totalSec = totalSec + dur
        totalCost = totalCost + cost
        local fromLabel = (fl.fromSubzone and fl.fromSubzone ~= "") and fl.fromSubzone or (fl.fromZone or L["起点"])
        local toLabel = (fl.toSubzone and fl.toSubzone ~= "") and fl.toSubzone or (fl.toZone or L["终点"])
        local key = fromLabel .. " -> " .. toLabel
        local r = routeMap[key]
        if not r then
            r = { route = key, count = 0, totalSec = 0, totalCost = 0 }
            routeMap[key] = r
        end
        r.count = r.count + 1
        r.totalSec = r.totalSec + dur
        r.totalCost = r.totalCost + cost
    end

    local routes = {}
    for _, r in pairs(routeMap) do
        r.avgSec = r.count > 0 and math.floor(r.totalSec / r.count) or 0
        table.insert(routes, r)
    end
    table.sort(routes, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.totalSec > b.totalSec
    end)

    local recent = {}
    for i = #records, math.max(1, #records - 9), -1 do
        table.insert(recent, records[i])
    end

    local out = {
        zones = zones,
        flights = {
            totalFlights = math.max(totalFlights, s.totalFlights or 0),
            totalSeconds = math.max(totalSec, s.totalFlightSeconds or 0),
            totalCostCopper = totalCost,
            topRoute = routes[1] and routes[1].route or L["暂无航线"],
            routes = routes,
            recent = recent,
        },
    }
    zfCache[effKey] = {
        db = db,
        zones = zones,
        lang = lang,
        epZone = epZone,
        epMeta = epMeta,
        flLen = #records,
        tFl = s.totalFlights or 0,
        tFlSec = s.totalFlightSeconds or 0,
        result = out,
    }
    return out
end

function Analytics.GetNemesisAndCompanions(charKey)
    local db = select(1, Analytics.GetCharacterDB(charKey))
    if not db then
        return { nemeses = {}, companions = {}, hunted = {}, recentDeaths = {} }
    end
    local effKey = charKey or AC.charKey or "__live__"
    local lang = GetLangKey()
    local epProfile = GetEpochSafe("profile")
    local epZone = GetEpochSafe("zone")
    local epMeta = GetEpochSafe("meta")
    local deaths = db.deathRecords or EMPTY_TBL
    local s = db.summary or EMPTY_TBL
    local partyCnt = CountKeys(db.partyTime)

    local slot = nemesisCache[effKey]
    if slot and slot.db == db and slot.lang == lang and slot.epProfile == epProfile
        and slot.epZone == epZone and slot.epMeta == epMeta and slot.dLen == #deaths
        and slot.tKills == (s.totalKills or 0) and slot.partyCnt == partyCnt then
        return slot.result
    end

    -- Parse combatStats: "date|level|mapID|npcId|npcName|rank"
    local killsByName = {}
    local rankByName = {}
    for key, count in pairs(db.combatStats or EMPTY_TBL) do
        local _, _, _, _, npcName, rank = strsplit("|", key)
        if npcName and npcName ~= "" then
            killsByName[npcName] = (killsByName[npcName] or 0) + (count or 0)
            if rank and rank ~= "" then
                rankByName[npcName] = rank
            end
        end
    end

    local hunted = {}
    for name, count in pairs(killsByName) do
        table.insert(hunted, { name = name, kills = count, rank = rankByName[name] or "normal" })
    end
    table.sort(hunted, function(a, b)
        if a.kills ~= b.kills then return a.kills > b.kills end
        return a.name < b.name
    end)

    -- Nemeses from deathRecords
    local nemMap = {}
    for _, d in ipairs(deaths) do
        local killer = d.killerName or L["环境 / 未知敌人"]
        local tracked = d.rivalKey and not d.rivalRemoved
        local legacy = not d.rivalSource and not d.rivalUpdatedAt
        if (tracked or legacy or d.rivalSource == "other") and killer ~= L["环境 / 未知敌人"] and killer ~= "" then
            local key = tracked and ("player:" .. d.rivalKey) or ("npc:" .. killer)
            local rec = nemMap[key]
            if not rec then
                rec = { name = killer, deaths = 0, lastZone = d.zone or "", lastLevel = d.level or 1 }
                if tracked then
                    local rival = db.rivals and db.rivals[d.rivalKey]
                    rec.kills = rival and math.max(0, (rival.kills or 0) - (rival.bgKills or 0)) or 0
                else
                    rec.kills = killsByName[killer] or 0
                end
                nemMap[key] = rec
            end
            rec.deaths = rec.deaths + 1
            rec.lastZone = d.zone or rec.lastZone
            rec.lastLevel = d.level or rec.lastLevel
        end
    end

    local nemeses = {}
    for _, rec in pairs(nemMap) do
        rec.avenged = rec.kills > 0
        table.insert(nemeses, rec)
    end
    table.sort(nemeses, function(a, b)
        if a.deaths ~= b.deaths then return a.deaths > b.deaths end
        return a.kills > b.kills
    end)

    local recentDeaths = {}
    for i = #deaths, math.max(1, #deaths - 11), -1 do
        table.insert(recentDeaths, deaths[i])
    end

    -- Party Companions
    local companions = {}
    for name, rec in pairs(db.partyTime or EMPTY_TBL) do
        if (rec.seconds or 0) >= 30 then
            table.insert(companions, {
                name = name,
                className = rec.className or "",
                seconds = rec.seconds or 0,
                lastSeen = rec.lastSeen or 0,
            })
        end
    end
    table.sort(companions, function(a, b)
        return a.seconds > b.seconds
    end)

    local out = {
        nemeses = nemeses,
        companions = companions,
        hunted = hunted,
        recentDeaths = recentDeaths,
    }
    nemesisCache[effKey] = {
        db = db,
        lang = lang,
        epProfile = epProfile,
        epZone = epZone,
        epMeta = epMeta,
        dLen = #deaths,
        tKills = s.totalKills or 0,
        partyCnt = partyCnt,
        result = out,
    }
    return out
end

-- Keep the actual high and low even when a short-lived peak falls between
-- sampled points. Split the widest remaining interval until the chart is full.
local function SampleBalances(values)
    if #values <= 18 then return values end
    local lo, hi = 1, 1
    for i = 2, #values do
        if values[i] < values[lo] then lo = i end
        if values[i] > values[hi] then hi = i end
    end
    local indices = { 1, #values }
    for _, i in ipairs({lo, hi}) do
        if i > 1 and i < #values then indices[#indices + 1] = i end
    end
    table.sort(indices)
    while #indices < 18 do
        local gap, pos = 0, 0
        for i = 2, #indices do
            local distance = indices[i] - indices[i - 1]
            if distance > gap then gap, pos = distance, i end
        end
        table.insert(indices, pos, indices[pos - 1] + math.floor(gap / 2))
    end
    local result = {}
    for i, index in ipairs(indices) do result[i] = values[index] end
    return result
end

local function GoldEntry(row, amount)
    local cat = row.c or row.category or "other"
    return {
        category = cat, label = Analytics.GetGoldCategoryLabel(cat),
        amount = amount or AC.GoldEntryAmount(row),
        level = tonumber(row.l or rawget(row, "level")),
        zone = (row.z and row.z ~= "" and row.z) or row.zone or L["未知区域"],
        recordedAt = AC.GoldRowTime(row),
    }
end

local function GoldSampleKey(entry)
    return table.concat({entry.recordedAt, entry.amount, entry.category, entry.level or 0, entry.zone}, "|")
end

function Analytics.GetGoldAnalytics(charKey, detailsOnly)
    local db, isLive = Analytics.GetCharacterDB(charKey)
    if not db then
        return {
            currentCopper = 0, balanceKnown = false, totalIn = 0, totalOut = 0, netCopper = 0,
            categories = {}, biggestExpenses = {}, levelBars = {}, curve = {},
        }
    end

    local s = db.summary or EMPTY_TBL
    local liveMoney = isLive and AC.ReadCounter(AC.SafeCall(GetMoney)) or nil
    local current = liveMoney or AC.ReadCounter(s.lastMoney)
    local official = AC.Profile and AC.Profile.GetOfficialGoldPeak and AC.Profile.GetOfficialGoldPeak(db)
    local now = AC.Now()
    local effKey = charKey or AC.charKey or "__live__"
    local lang = GetLangKey()
    local epGold, epMeta, epGear = GetEpochSafe("gold"), GetEpochSafe("meta"), GetEpochSafe("gear")
    local gl = db.goldLedger or EMPTY_TBL
    local glLen = #gl
    local lastRow = gl[glLen]
    local lastDelta = lastRow and (lastRow.d or lastRow.deltaCopper or lastRow.delta)
    local lastBalance = lastRow and AC.GoldRowBalance(lastRow)
    local ru = AC.GetGoldRollup(db)
    local totalIn, totalOut, ruCount, unverified = AC.GoldRollupTotals(ru)
    local archivedIn, archivedOut = totalIn, totalOut
    local cutoffTs = AC.GoldCutoff(ru)
    if detailsOnly and ru then
        effKey = effKey .. "/details"
    else
        detailsOnly = false
    end

    local slot = goldCache[effKey]
    if slot and slot.db == db and slot.isLive == isLive and slot.lang == lang
        and slot.epGold == epGold and slot.epMeta == epMeta and slot.epGear == epGear
        and slot.glLen == glLen and slot.lastRow == lastRow and slot.lastDelta == lastDelta
        and slot.lastBalance == lastBalance and slot.ru == ru and slot.ruCount == ruCount
        and slot.archivedIn == archivedIn and slot.archivedOut == archivedOut
        and slot.uncertain == unverified and slot.cutoffTs == cutoffTs
        and slot.current == current and slot.liveMoney == liveMoney and slot.official == official and slot.high == s.highestGoldSeen
        and slot.level == s.highestGoldLevel and slot.at == s.highestGoldAt
        and slot.oldPeak == s.peakMoneyCopper and now >= slot.builtAt and now < slot.expiresAt then
        return slot.result
    end

    local uncertain = unverified
    local peak = AC.GetRecordedGoldPeak(db)
    AC.NoteGoldPeak(peak, official)
    if liveMoney then AC.NoteGoldPeak(peak, liveMoney, AC.SafeCall(UnitLevel, "player"), now) end

    local catMap, dayNet, levelBalance, expenses, balances = {}, {}, {}, {}, {}
    local largestIn, archivedSamples
    if detailsOnly then
        totalIn, totalOut = 0, 0
        unverified = Analytics.GetGoldAnalytics(charKey).archiveUnverified
    elseif ru then
        local missingIn, missingOut = totalIn, totalOut
        for cat, bc in pairs(ru.byCat or ru.byCategory or EMPTY_TBL) do
            local inc, exp, count = AC.GoldBucketTotals(bc)
            missingIn, missingOut = missingIn - inc, missingOut - exp
            catMap[cat] = {
                category = cat, label = Analytics.GetGoldCategoryLabel(cat),
                income = inc, expense = exp, net = inc - exp, count = count,
            }
        end
        if missingIn > 0 or missingOut > 0 then
            local bucket = catMap.rollup or { category = "rollup", label = L["未分类归档"], income = 0, expense = 0, count = 0 }
            bucket.income = bucket.income + math.max(missingIn, 0)
            bucket.expense = bucket.expense + math.max(missingOut, 0)
            bucket.net = bucket.income - bucket.expense
            catMap.rollup = bucket
        end
        for dk, net in pairs(ru.dayNet or EMPTY_TBL) do dayNet[dk] = net end
        for lv, bal in pairs(ru.byLevel or EMPTY_TBL) do
            if tonumber(lv) then levelBalance[tonumber(lv)] = AC.ReadCounter(bal) end
        end
        if type(ru.topIncome) == "table" then largestIn = GoldEntry(ru.topIncome) end
        archivedSamples = {}
        for _, ex in ipairs(ru.topExpenses or EMPTY_TBL) do
            local entry = GoldEntry(ex)
            local key = GoldSampleKey(entry)
            -- Duplicate old archive samples cannot prove how often a payment
            -- occurred. Collapse the display only, without rewriting amounts.
            if archivedSamples[key] and entry.recordedAt > 0 then
                unverified = true
            else
                expenses[#expenses + 1] = entry
                archivedSamples[key] = true
            end
        end
    end

    gl = AC.GoldHistory(gl)
    local week = 7 * 86400
    local cutoff, weekNet, expiresAt = now - week, 0, now + week
    local covered = false
    local continuous = not ru or (cutoffTs > 0 and cutoffTs <= cutoff)
    local previous
    for i = 1, #gl do
        local row = gl[i]
        local delta = row.d or row.deltaCopper or row.delta or 0
        local cat = row.c or row.category or "other"
        local ts = AC.GoldRowTime(row)
        local lv = tonumber(row.l or rawget(row, "level"))
        local bal = AC.GoldRowBalance(row)
        if ts < cutoffTs then unverified = true end
        local cRec = catMap[cat]
        if not cRec then
            cRec = { category = cat, label = Analytics.GetGoldCategoryLabel(cat), income = 0, expense = 0, net = 0, count = 0 }
            catMap[cat] = cRec
        end
        cRec.count = cRec.count + 1
        cRec.net = cRec.net + delta
        if delta >= 0 then
            totalIn = totalIn + delta
            cRec.income = cRec.income + delta
            if delta > (largestIn and largestIn.amount or 0) then largestIn = GoldEntry(row, delta) end
        else
            totalOut = totalOut - delta
            cRec.expense = cRec.expense - delta
            local entry = GoldEntry(row, -delta)
            if archivedSamples and ts > 0 and archivedSamples[GoldSampleKey(entry)] then
                unverified = true
            else
                expenses[#expenses + 1] = entry
            end
        end

        local dayKey = FormatDayKey(ts)
        dayNet[dayKey] = (dayNet[dayKey] or 0) + delta
        if bal then
            balances[#balances + 1] = bal
            if lv then levelBalance[lv] = bal end
        end
        -- Require a dated opening balance and a complete chain through now.
        -- Login gaps and archived transactions invalidate the projection.
        if ts <= 0 or ts > now then
            continuous = false
        elseif ts <= cutoff then
            covered = bal ~= nil
        else
            if not previous or not bal or previous + delta ~= bal then continuous = false end
            weekNet = weekNet + delta
            expiresAt = math.min(expiresAt, ts + week)
        end
        previous = bal
    end
    if not covered or not continuous or not current or previous ~= current or (isLive and not liveMoney) then weekNet = nil end
    if current and current ~= balances[#balances] then balances[#balances + 1] = current end

    local categories = {}
    for _, cRec in pairs(catMap) do
        table.insert(categories, cRec)
    end
    table.sort(categories, function(a, b)
        return math.max(a.income, a.expense) > math.max(b.income, b.expense)
    end)

    table.sort(expenses, function(a, b)
        if a.amount == b.amount then return a.recordedAt < b.recordedAt end
        return a.amount > b.amount
    end)
    local biggestExpenses = {}
    for i = 1, math.min(8, #expenses) do
        biggestExpenses[i] = expenses[i]
    end

    local richestDay, richestNet = nil, 0
    for dKey, net in pairs(dayNet) do
        if net > richestNet then
            richestNet = net
            richestDay = dKey
        end
    end

    local lvKeys = {}
    for lv in pairs(levelBalance) do
        table.insert(lvKeys, lv)
    end
    table.sort(lvKeys)
    if #lvKeys > 14 then
        local sliced = {}
        for i = #lvKeys - 13, #lvKeys do
            table.insert(sliced, lvKeys[i])
        end
        lvKeys = sliced
    end
    local levelBars = {}
    for _, lv in ipairs(lvKeys) do
        local bal = levelBalance[lv] or 0
        table.insert(levelBars, {
            label = tostring(lv),
            value = bal / 10000,
            displayValue = AC.FormatMoney(bal),
            accent = "gold",
            tooltipTitle = string.format(L["Lv.%d 时期资产快照"], lv),
            tooltipLines = {
                L["记录余额："] .. AC.FormatMoney(bal),
            },
        })
    end

    local largestOut = expenses[1]
    if not detailsOnly and ru and (ru.maxSingleExpense or 0) > (largestOut and largestOut.amount or 0) then
        largestOut = { amount = ru.maxSingleExpense, label = L["未知"] }
    end
    local out = {
        currentCopper = current or 0, balanceKnown = current ~= nil, balanceLive = liveMoney ~= nil,
        peakCopper = peak.highestGoldSeen,
        peakLevel = peak.highestGoldLevel,
        peakAt = peak.highestGoldAt,
        peakOfficial = official ~= nil and official == peak.highestGoldSeen,
        detailCount = #gl, archivedCount = ruCount, archiveUnverified = unverified,
        hasArchive = ruCount > 0 or archivedIn > 0 or archivedOut > 0,
        detailsOnly = detailsOnly,
        curve = SampleBalances(balances), weekNet = weekNet,
        largestIn = largestIn, largestOut = largestOut,
        totalIn = totalIn,
        totalOut = totalOut,
        netCopper = totalIn - totalOut,
        richestDay = richestDay,
        richestNet = richestNet,
        categories = categories,
        biggestExpenses = biggestExpenses,
        levelBars = levelBars,
    }
    goldCache[effKey] = {
        db = db,
        isLive = isLive,
        lang = lang,
        epGold = epGold,
        epMeta = epMeta, epGear = epGear,
        archivedIn = archivedIn, archivedOut = archivedOut, uncertain = uncertain, cutoffTs = cutoffTs,
        builtAt = now, expiresAt = expiresAt, current = current, liveMoney = liveMoney, official = official,
        lastBalance = lastBalance, high = s.highestGoldSeen, oldPeak = s.peakMoneyCopper,
        level = s.highestGoldLevel, at = s.highestGoldAt,
        glLen = glLen,
        lastRow = lastRow,
        lastDelta = lastDelta,
        ru = ru,
        ruCount = ruCount,
        result = out,
    }
    return out
end

-- Start with the checkable detail rows when an old archive could overlap.
function Analytics.GetGoldReport(charKey, includeArchive)
    local ga = Analytics.GetGoldAnalytics(charKey)
    if ga.hasArchive and (includeArchive == false or (includeArchive == nil and ga.archiveUnverified)) then
        return Analytics.GetGoldAnalytics(charKey, true)
    end
    return ga
end

local function ComputeHeritageRank(completed, total)
    if completed >= 90 then return L["无限服传奇宗师"]
    elseif completed >= 60 then return L["永恒传承大师"]
    elseif completed >= 30 then return L["艾泽拉斯守望者"]
    elseif completed >= 15 then return L["秘境物语官"]
    elseif completed >= 5 then return L["印记寻路人"]
    elseif completed >= 1 then return L["传承启程者"]
    end
    return L["初入无限服"]
end

local function BuildAccountLegacyBase()
    local lang = GetLangKey()
    local epHeritage = GetEpochSafe("heritage")
    local epMeta = GetEpochSafe("meta")
    local chars = (ForeverTaleDB and ForeverTaleDB.characters) or EMPTY_TBL
    local ah = (ForeverTaleDB and ForeverTaleDB.accountHeritage) or nil
    local hSum = (AC.Heritage and AC.Heritage.GetSummary) and AC.Heritage.GetSummary() or nil
    local hScanned = (hSum and hSum.scanned == true) or false
    local hCompleted = (hSum and hSum.completed) or 0

    local charCount, unlockSig = 0, 0
    for _, cdb in pairs(chars) do
        charCount = charCount + 1
        unlockSig = unlockSig + #(cdb.legacyUnlocks or EMPTY_TBL) + #(cdb.milestones or EMPTY_TBL) * 13 + #(cdb.legacySnapshot or EMPTY_TBL) * 31
    end
    local ahCount = CountKeys(ah)

    if legacyBaseCache and legacyBaseCache.lang == lang and legacyBaseCache.epHeritage == epHeritage
        and legacyBaseCache.epMeta == epMeta and legacyBaseCache.chars == chars
        and legacyBaseCache.charCount == charCount and legacyBaseCache.ah == ah and legacyBaseCache.ahCount == ahCount
        and legacyBaseCache.hScanned == hScanned and legacyBaseCache.hCompleted == hCompleted
        and legacyBaseCache.unlockSig == unlockSig then
        local liveFam = legacyBaseCache.liveFamRow
        if liveFam and AC.GetLivePlayedSeconds then
            liveFam.playedSec = select(1, AC.GetLivePlayedSeconds())
        end
        return legacyBaseCache
    end

    local mergedById = {}
    local familyList = {}
    local unlockHistory = {}
    local unlockDedup = {}

    local function mergeChallenge(entry)
        if not entry or not entry.id then return end
        local cur = mergedById[entry.id]
        if not cur then
            mergedById[entry.id] = {
                id = entry.id,
                catName = entry.catName or L["传承挑战"],
                name = entry.name or (L["传承 #"] .. tostring(entry.id)),
                desc = entry.desc or "",
                icon = entry.icon or "Interface\\Icons\\Achievement_General",
                completed = entry.completed == true,
                cur = entry.cur or 0,
                max = entry.max or 1,
                pct = entry.pct or 0,
                isExplore = entry.isExplore == true,
                zoneKey = entry.zoneKey or "",
                missing = entry.missing or {},
                doneNames = entry.doneNames or {},
                earnedDate = entry.earnedDate or "",
            }
        else
            if (entry.desc or "") ~= "" and cur.desc == "" then cur.desc = entry.desc end
            if entry.icon and cur.icon == "Interface\\Icons\\Achievement_General" then cur.icon = entry.icon end
            if #(entry.doneNames or EMPTY_TBL) > #(cur.doneNames or EMPTY_TBL) then cur.doneNames = entry.doneNames end
            if entry.completed and not cur.completed then
                cur.completed = true
                cur.pct = 100
                cur.cur = entry.max or cur.max
                cur.missing = {}
                cur.earnedDate = entry.earnedDate or cur.earnedDate
            elseif not cur.completed and (entry.pct or 0) > cur.pct then
                cur.cur = entry.cur or cur.cur
                cur.max = entry.max or cur.max
                cur.pct = entry.pct or cur.pct
                cur.missing = entry.missing or cur.missing
            end
        end
    end

    -- 1. Live Heritage cache first (most up-to-date for current character)
    if AC.Heritage then
        local allLive = AC.Heritage.GetAllChallenges and AC.Heritage.GetAllChallenges() or nil
        if allLive then
            for _, e in ipairs(allLive) do
                mergeChallenge(e)
            end
        end
    end

    -- 2. Schema v8 shared ForeverTaleDB.accountHeritage (65 LP + 43 ZE + 3 Meta)
    if type(ah) == "table" and AC.ExpandHeritageEntry then
        for id, ae in pairs(ah) do
            mergeChallenge(AC.ExpandHeritageEntry(id, ae, nil))
        end
    end

    -- 3. Aggregate across ALL characters in ForeverTaleDB.characters (per-char exploreState + legacy legacySnapshot)
    local liveFamRow = nil
    for guid, cdb in pairs(chars) do
        local meta = cdb.meta or {}
        local charName = meta.name or L["未知角色"]
        local className = meta.className or ""
        local classToken = meta.classToken or ""
        local lv = (cdb.summary and cdb.summary.currentLevel) or 1
        local playedSec = (cdb.summary and cdb.summary.totalPlayedSec) or 0
        if guid == AC.charKey then
            lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), lv)
            if AC.GetLivePlayedSeconds then
                playedSec = select(1, AC.GetLivePlayedSeconds())
            end
        end

        if type(ah) == "table" and type(cdb.exploreState) == "table" and AC.ExpandHeritageEntry then
            for id in pairs(cdb.exploreState) do
                local ae = ah[id]
                if ae then
                    mergeChallenge(AC.ExpandHeritageEntry(id, ae, cdb.exploreState))
                end
            end
        end
        for _, snap in ipairs(cdb.legacySnapshot or EMPTY_TBL) do
            mergeChallenge(snap)
        end

        local charItems = {}
        local charSeen = {}

        local function pushUnlock(name, catName, isExplore, uLevel, zone, subzone, ts)
            if not name or name == "" then return end
            if not charSeen[name] then
                charSeen[name] = true
                table.insert(charItems, name)
            end
            local dKey = guid .. "|" .. name
            if not unlockDedup[dKey] then
                unlockDedup[dKey] = true
                table.insert(unlockHistory, {
                    charGuid = guid,
                    charName = charName,
                    className = className,
                    classToken = classToken,
                    name = name,
                    catName = catName or L["传承挑战"],
                    isExplore = isExplore == true,
                    level = uLevel or lv,
                    zone = zone or "",
                    subzone = subzone or "",
                    unlockedAt = ts or 0,
                })
            end
        end

        for _, u in ipairs(cdb.legacyUnlocks or EMPTY_TBL) do
            pushUnlock(u.name, u.catName, u.isExplore, u.level, u.zone, u.subzone, u.unlockedAt)
        end
        for _, m in ipairs(cdb.milestones or EMPTY_TBL) do
            if m.type == "achievement" or m.type == "heritage_explore" or m.type == "heritage_challenge" then
                local clean = (m.title or "")
                    :gsub("^达成成就：", "")
                    :gsub("^传承探索制霸：", "")
                    :gsub("^达成传承挑战：", "")
                    :gsub("^Zone Explored: ", "")
                    :gsub("^Heritage Unlocked: ", "")
                local isExp = (m.type == "heritage_explore") or (clean:find("^探索") ~= nil) or (clean:find("^Explore ") ~= nil)
                pushUnlock(clean, isExp and L["探索"] or L["传承挑战"], isExp, m.level, m.zone, m.subzone, m.recordedAt)
            end
        end

        local fRow = {
            guid = guid,
            charName = charName,
            className = className,
            classToken = classToken,
            level = lv,
            playedSec = playedSec,
            count = #charItems,
            items = charItems,
        }
        if guid == AC.charKey then liveFamRow = fRow end
        table.insert(familyList, fRow)
    end

    table.sort(familyList, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.level > b.level
    end)

    table.sort(unlockHistory, function(a, b)
        return (a.unlockedAt or 0) > (b.unlockedAt or 0)
    end)

    local total, completed, expTotal, expDone, sprintCount = 0, 0, 0, 0, 0
    local lpTotal, lpDone, zoneExpTotal, zoneExpDone = 0, 0, 0, 0
    local catMap = {}
    local allItems = {}

    for _, ch in pairs(mergedById) do
        local isZ, isMeta, isLP = false, false, true
        if AC.Heritage and AC.Heritage.ClassifyEntry then
            isZ, isMeta, isLP = AC.Heritage.ClassifyEntry(ch.name, ch.catName)
        elseif AC.ClassifyHeritageEntry then
            isZ, isMeta, isLP = AC.ClassifyHeritageEntry(ch.name, ch.catName)
        else
            isZ = ch.isExplore == true
            isLP = not isZ
        end
        ch.isZoneExplore = isZ
        ch.isExploreMeta = isMeta
        ch.isLegacyPoint = isLP
        ch.isExplore = isZ or isMeta

        total = total + 1
        if ch.completed then
            completed = completed + 1
        elseif ch.pct >= 75 then
            sprintCount = sprintCount + 1
        end
        if isLP then
            lpTotal = lpTotal + 1
            if ch.completed then lpDone = lpDone + 1 end
        end
        if ch.isExplore then
            expTotal = expTotal + 1
            if ch.completed then expDone = expDone + 1 end
        end
        if isZ then
            zoneExpTotal = zoneExpTotal + 1
            if ch.completed then zoneExpDone = zoneExpDone + 1 end
        end

        local cName = ch.catName or L["综合"]
        local cRec = catMap[cName]
        if not cRec then
            cRec = { name = cName, total = 0, completed = 0 }
            catMap[cName] = cRec
        end
        cRec.total = cRec.total + 1
        if ch.completed then cRec.completed = cRec.completed + 1 end
        allItems[#allItems + 1] = ch
    end

    if completed < #unlockHistory and total == 0 then
        completed = #unlockHistory
    end

    local categories = {}
    for _, cRec in pairs(catMap) do
        cRec.pct = cRec.total > 0 and math.floor((cRec.completed / cRec.total) * 100 + 0.5) or 0
        table.insert(categories, cRec)
    end
    table.sort(categories, function(a, b)
        if a.total ~= b.total then return a.total > b.total end
        return a.name < b.name
    end)

    local categoryBars = {}
    local barAccents = { "gold", "teal", "blue" }
    for i = 1, math.min(10, #categories) do
        local c = categories[i]
        local shortLbl = c.name
        if #shortLbl > 12 then
            shortLbl = shortLbl:sub(1, 12)
        end
        table.insert(categoryBars, {
            label = shortLbl,
            value = c.pct,
            displayValue = string.format("%d/%d", c.completed, c.total),
            accent = (c.name:find("探索") or c.name:lower():find("explor")) and "teal" or barAccents[((i - 1) % 3) + 1],
            tooltipTitle = c.name,
            tooltipLines = {
                string.format(L["已完成：%d / %d (%d%%)"], c.completed, c.total, c.pct),
                string.format(L["还差：%d 项"], math.max(0, c.total - c.completed)),
            },
        })
    end

    local summary = {
        total = total,
        completed = completed,
        pct = total > 0 and math.floor((completed / total) * 100 + 0.5) or 0,
        legacyPointsTotal = lpTotal,
        legacyPointsCompleted = lpDone,
        legacyPointsPct = lpTotal > 0 and math.floor((lpDone / lpTotal) * 100 + 0.5) or 0,
        exploreTotal = expTotal,
        exploreCompleted = expDone,
        zoneExploreTotal = zoneExpTotal,
        zoneExploreCompleted = zoneExpDone,
        sprintCount = sprintCount,
        familyChars = #familyList,
        unlockCount = #unlockHistory,
        heritageRank = ComputeHeritageRank(lpTotal > 0 and lpDone or completed, lpTotal > 0 and lpTotal or total),
    }

    legacyBaseCache = {
        lang = lang,
        epHeritage = epHeritage,
        epMeta = epMeta,
        chars = chars,
        charCount = charCount,
        ah = ah,
        ahCount = ahCount,
        hScanned = hScanned,
        hCompleted = hCompleted,
        unlockSig = unlockSig,
        liveFamRow = liveFamRow,
        allItems = allItems,
        summary = summary,
        categories = categories,
        categoryBars = categoryBars,
        familyContributions = familyList,
        unlockHistory = unlockHistory,
        proxZone = nil,
        proxLv = nil,
        version = ((legacyBaseCache and legacyBaseCache.version) or 0) + 1,
    }
    legacyQueryCache = {}
    legacyQueryCount = 0
    return legacyBaseCache
end

function Analytics.GetAccountLegacyProgress(filterMode, searchText, currentZone, playerLevel)
    filterMode = filterMode or "nearby" -- "nearby" | "sprint" | "all" | "explore" | "done" | "unfinished"
    local q = (type(searchText) == "string" and searchText ~= "") and searchText:match("^%s*(.-)%s*$"):lower() or ""
    if not currentZone and AC.GetPlayerMapInfo then
        currentZone = select(2, AC.GetPlayerMapInfo())
    end
    currentZone = currentZone or ""
    if not playerLevel then
        playerLevel = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db and AC.db.summary and AC.db.summary.currentLevel) or 1)
    end

    local base = BuildAccountLegacyBase()

    -- Fast Level-2 query hit (zero string concat when q == ""!)
    if base.proxZone == currentZone and base.proxLv == playerLevel then
        local byFilter = legacyQueryCache[filterMode]
        local hit = byFilter and byFilter[q] or nil
        if hit then
            return hit
        end
    else
        -- Recompute proximity tags cleanly for the new (currentZone, playerLevel)
        local allItems = base.allItems
        local getProx = AC.Heritage and AC.Heritage.GetZoneProximity or nil
        for i = 1, #allItems do
            local ch = allItems[i]
            local proxRank, proxTag = 4, nil
            if ch.isExplore and ch.zoneKey and ch.zoneKey ~= "" and getProx then
                proxRank, proxTag = getProx(currentZone, ch.zoneKey, playerLevel)
            elseif not ch.completed and ch.pct >= 65 then
                proxRank = 2
                proxTag = L["快完成"]
            end
            ch.proxRank = proxRank
            ch.proxTag = proxTag
        end
        base.proxZone = currentZone
        base.proxLv = playerLevel
        legacyQueryCache = {}
        legacyQueryCount = 0
    end

    local filtered = {}
    local targetCat = filterMode:match("^cat:(.+)$")

    local function MatchesSearch(ch)
        if q == "" then return true end
        if (ch.name or ""):lower():find(q, 1, true) then return true end
        if (ch.catName or ""):lower():find(q, 1, true) then return true end
        if (ch.desc or ""):lower():find(q, 1, true) then return true end
        for _, m in ipairs(ch.missing or EMPTY_TBL) do
            if tostring(m):lower():find(q, 1, true) then return true end
        end
        return false
    end

    local allItems = base.allItems
    for i = 1, #allItems do
        local ch = allItems[i]
        local cName = ch.catName or L["综合"]
        local match = false
        if targetCat then
            match = (cName == targetCat)
        elseif filterMode == "nearby" then
            match = (not ch.completed) and ((ch.proxRank or 4) <= 2 or ch.pct >= 60)
        elseif filterMode == "all" then
            match = true
        elseif filterMode == "sprint" then
            match = (not ch.completed) and ch.pct >= 50
        elseif filterMode == "explore" then
            match = ch.isExplore
        elseif filterMode == "unfinished" then
            match = not ch.completed
        elseif filterMode == "done" then
            match = ch.completed
        end
        if match and MatchesSearch(ch) then
            filtered[#filtered + 1] = ch
        end
    end

    if filterMode == "nearby" and #filtered == 0 and q == "" then
        for i = 1, #allItems do
            local ch = allItems[i]
            if not ch.completed then
                filtered[#filtered + 1] = ch
            end
        end
    end

    table.sort(filtered, function(a, b)
        if filterMode == "done" then
            return (a.earnedDate or "") > (b.earnedDate or "")
        end
        if a.completed ~= b.completed then
            return not a.completed
        end
        if (filterMode == "nearby" or filterMode == "explore") and (a.proxRank or 4) ~= (b.proxRank or 4) then
            return (a.proxRank or 4) < (b.proxRank or 4)
        end
        if a.pct ~= b.pct then
            return a.pct > b.pct
        end
        return a.id < b.id
    end)

    local out = {
        summary = base.summary,
        categories = base.categories,
        categoryBars = base.categoryBars,
        familyContributions = base.familyContributions,
        challenges = filtered,
        unlockHistory = base.unlockHistory,
    }
    if legacyQueryCount >= 12 then
        legacyQueryCache = {}
        legacyQueryCount = 0
    end
    legacyQueryCache[filterMode] = legacyQueryCache[filterMode] or {}
    legacyQueryCache[filterMode][q] = out
    legacyQueryCount = legacyQueryCount + 1
    return out
end

function Analytics.BuildMarkdownRecap(charKey)
    local ov = Analytics.GetOverview(charKey)
    if not ov then
        return L["暂无数据。"]
    end
    local leg = Analytics.GetAccountLegacyProgress("all")
    local zf = Analytics.GetZonesAndFlights(charKey)
    local ga = Analytics.GetGoldReport(charKey)
    local db = select(1, Analytics.GetCharacterDB(charKey))

    local legDone = (leg.summary.legacyPointsTotal or 0) > 0 and leg.summary.legacyPointsCompleted or leg.summary.completed
    local legTot  = (leg.summary.legacyPointsTotal or 0) > 0 and leg.summary.legacyPointsTotal or leg.summary.total
    local legPct  = (leg.summary.legacyPointsTotal or 0) > 0 and leg.summary.legacyPointsPct or leg.summary.pct
    local zeDone  = (leg.summary.zoneExploreTotal or 0) > 0 and leg.summary.zoneExploreCompleted or leg.summary.exploreCompleted
    local zeTot   = (leg.summary.zoneExploreTotal or 0) > 0 and leg.summary.zoneExploreTotal or leg.summary.exploreTotal

    local lines = {
        string.format(L["# ForeverTale · 艾泽拉斯旅行手账 — %s (%s)"], ov.meta.name or L["冒险者"], ov.meta.realm or L["无限服"]),
        string.format(L["- 角色档案：Lv.%d %s %s | 冒险画像：**%s**"],
            ov.level, ov.meta.race or "", ov.meta.className or "", ov.archetypeTitle or L["艾泽拉斯旅人"]),
        string.format(L["- 旅途总览：累计游玩 **%s** | 踏足 **%d** 张地图 | 完成 **%d** 任务 | 击败 **%d** 敌手 | 阵亡 **%d** 次"],
            AC.FormatDuration(ov.totalPlayedSec), ov.zonesVisited or 0, ov.totalQuests or 0, ov.totalKills or 0, ov.totalDeaths or 0
        ),
        string.format(L["- 航旅与财富：乘坐狮鹫/飞龙 **%d** 次（空中 %s） | 当前资产 **%s**（记录期净收支 %s）"],
            zf.flights.totalFlights or 0, AC.FormatShortDuration(zf.flights.totalSeconds or 0),
            AC.FormatMoney(ga.currentCopper), AC.FormatSignedMoney(ga.netCopper or 0)
        ),
        string.format(L["- 传承点数：**%d / %d (%d%%)** | 地图探索 %d / %d"],
            legDone, legTot, legPct, zeDone, zeTot
        ),
        "",
        L["## 最深足迹 TOP 5"],
    }

    for i = 1, math.min(5, #zf.zones) do
        local z = zf.zones[i]
        table.insert(lines, string.format(L["%d. **%s** — 停留 %s（%d 任务 · %d 次阵亡）"],
            i, z.zone, AC.FormatDuration(z.activeSec), z.quests or 0, z.deaths or 0))
    end

    if AC.Profile and AC.Profile.GetCareerInsights then
        local ins = AC.Profile.GetCareerInsights(charKey, "daily")
        if ins and ((ins.mobsKilled or 0) > 0 or (ins.camps or 0) > 0 or (ins.bossTotal or 0) > 0) then
            table.insert(lines, "")
            table.insert(lines, L["## 艾泽拉斯生活志与副本首领墙"])
            table.insert(lines, string.format(L["- 野外生存：累计斩怪 **%d** | 露营 **%d** 次 | 炉石 **%d** 次 | 绷带 **%d** 卷 | 阵亡 **%d** 次（溺水 %d）"],
                ov.totalKills, ins.camps or 0, ins.hearth or 0, ins.bandages or 0, ov.totalDeaths, ins.drownDeaths or 0))
            if (ins.bossTotal or 0) > 0 then
                table.insert(lines, string.format(L["- 副本首领墙：已通关 **%d / %d**（经典 %d/%d · 无限服新本 %d/%d）"],
                    ins.bossCleared or 0, ins.bossTotal or 0,
                    ins.classicCleared or 0, ins.classicTotal or 0,
                    ins.foreverCleared or 0, ins.foreverTotal or 0))
            end
        end
    end

    if db and #(db.milestones or {}) > 0 then
        table.insert(lines, "")
        table.insert(lines, L["## 近期旅途高光与随笔"])
        local added = 0
        for i = #db.milestones, 1, -1 do
            local m = db.milestones[i]
            if m and m.title and added < 8 then
                added = added + 1
                local prefix = (m.type == "custom_note") and L["[随笔]"] or L["[里程碑]"]
                table.insert(lines, string.format("- %s [Lv.%d · %s] %s",
                    prefix, m.level or 1, m.zone or L["艾泽拉斯"], m.title))
            end
        end
    end

    if AC.Armory and AC.Armory.GetSummary then
        local arm = AC.Armory.GetSummary(charKey)
        if arm and ((arm.weaponTotal or 0) > 0 or (arm.totalOwned or 0) > 0) then
            table.insert(lines, "")
            table.insert(lines, L["## 兵器谱与传家宝"])
            if (arm.weaponTotal or 0) > 0 then
                table.insert(lines, string.format(L["- 武器外观：**%d / %d** | 护甲外观：**%d / %d** | 已收录实得装备：**%d** 件"],
                    arm.weaponCollected or 0, arm.weaponTotal or 0,
                    arm.armorCollected or 0, arm.armorTotal or 0,
                    arm.totalOwned or 0))
            end
            if arm.topWeapon then
                local tw = arm.topWeapon
                table.insert(lines, string.format(L["- 陪伴最久武器：**%s**（陪伴 %s · 并肩击败 %d 敌手）"],
                    tw.name or "", AC.FormatDuration(tw.equippedSec or 0), tw.killsWith or 0))
            end
        end
    end

    if AC.Profile and AC.Profile.GetSummary then
        local prof = AC.Profile.GetSummary(charKey)
        if prof then
            table.insert(lines, "")
            table.insert(lines, L["## 生涯档案（声望 · 专业 · 荣誉）"])
            local rawRank = (prof.pvp and prof.pvp.rankName) or ""
            local pvpRankLabel = (rawRank == "" or rawRank == "无军衔") and L["无军衔"] or rawRank
            table.insert(lines, string.format(L["- 阵营声望：已结识 **%d** 阵营（崇拜 %d · 崇敬 %d） | 荣誉击杀 **%d**（%s）"],
                #(prof.reputations or {}), prof.exaltedCount or 0, prof.reveredCount or 0,
                (prof.pvp and prof.pvp.lifetimeHK) or 0, pvpRankLabel))
            if #(prof.professions or {}) > 0 then
                local pParts = {}
                for _, pr in ipairs(prof.professions) do
                    local rTxt = (pr.recipesKnown or 0) > 0 and string.format(L["(%d配方)"], pr.recipesKnown) or ""
                    table.insert(pParts, string.format("%s %d/%d%s", pr.name, pr.rank or 0, pr.maxRank or 0, rTxt))
                end
                table.insert(lines, L["- 专业技能："] .. table.concat(pParts, " · "))
            end
        end
    end

    return table.concat(lines, "\n")
end
