-- ForeverTale: Global Quick-Search Command Palette (Spotlight-style Modal)
-- Fast unified index (< 1ms query) across:
--   43+ Zones, 549 Blizzard DB2 Exploration Sub-Zones, 34 Dungeons/Raids (with level-fit tags),
--   65+ Heritage Achievements, 66 Wax Seals, Key Quest Chains, Hunter Pets (when loaded),
--   Companions & Open-World PvP Rivals.
-- Zero UISpecialFrames, zero CLEU, zero idle OnUpdate, 100% combat-safe ESC close.

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local QS = {}
AC.QuickSearch = QS

local function GetC()
    return AC.Charts
end

-- Category badge palette (short pills)
local CAT_STYLES = {
    zone      = { labelKey = "地图",   bg = { 0.08, 0.14, 0.14, 0.94 }, bd = { 0.30, 0.72, 0.68, 0.85 }, fg = { 0.48, 0.92, 0.86 }, prio = 26, group = "map" },
    explore   = { labelKey = "探索点", bg = { 0.07, 0.12, 0.11, 0.94 }, bd = { 0.26, 0.58, 0.54, 0.80 }, fg = { 0.54, 0.88, 0.82 }, prio = 12, group = "map" },
    dungeon   = { labelKey = "副本",   bg = { 0.18, 0.13, 0.07, 0.94 }, bd = { 0.84, 0.64, 0.26, 0.88 }, fg = { 0.98, 0.84, 0.44 }, prio = 32, group = "dungeon" },
    heritage  = { labelKey = "传承",   bg = { 0.10, 0.16, 0.10, 0.94 }, bd = { 0.34, 0.74, 0.46, 0.85 }, fg = { 0.48, 0.92, 0.64 }, prio = 22, group = "heritage" },
    stamp     = { labelKey = "火漆",   bg = { 0.20, 0.11, 0.09, 0.94 }, bd = { 0.86, 0.46, 0.26, 0.88 }, fg = { 0.98, 0.72, 0.48 }, prio = 20, group = "stamp" },
    quest     = { labelKey = "任务链", bg = { 0.16, 0.14, 0.07, 0.94 }, bd = { 0.78, 0.66, 0.24, 0.85 }, fg = { 0.96, 0.86, 0.46 }, prio = 18, group = "other" },
    pet       = { labelKey = "猎宠",   bg = { 0.14, 0.11, 0.18, 0.94 }, bd = { 0.62, 0.44, 0.86, 0.85 }, fg = { 0.84, 0.70, 0.98 }, prio = 16, group = "other" },
    companion = { labelKey = "战友",   bg = { 0.08, 0.12, 0.18, 0.94 }, bd = { 0.34, 0.60, 0.90, 0.85 }, fg = { 0.58, 0.82, 1.00 }, prio = 15, group = "other" },
    rival     = { labelKey = "宿敌",   bg = { 0.20, 0.08, 0.08, 0.94 }, bd = { 0.84, 0.30, 0.28, 0.88 }, fg = { 0.98, 0.50, 0.46 }, prio = 16, group = "other" },
}

local FIT_LABELS = {
    fit       = { key = "本级推荐", hex = "|cFF4ADE80" },
    challenge = { key = "稍具挑战", hex = "|cFFF59E0B" },
    high      = { key = "等级偏高", hex = "|cFFF87171" },
    over      = { key = "轻松碾压", hex = "|cFF9CA3AF" },
}

-- Lazy cached index (rebuilt only on open/search when stale; zero closure allocations per item!)
local indexState = {
    items = nil,
    charKey = nil,
    locale = nil,
    epoch = nil,
    builtAt = 0,
    petsLoaded = false,
}

function QS.InvalidateIndex()
    indexState.items = nil
end

local function SafeLower(s)
    if type(s) ~= "string" then return "" end
    return s:lower()
end

local function BuildEnZoneReverse()
    local rev = {}
    if AC.Heritage and type(AC.Heritage.EN_ZONE_ALIAS) == "table" then
        for en, zh in pairs(AC.Heritage.EN_ZONE_ALIAS) do
            if not rev[zh] or #en > #rev[zh] then
                rev[zh] = en
            end
        end
    end
    return rev
end

local function GetPlayerLevelForChar(charKey)
    local db, isLive
    if AC.Analytics and AC.Analytics.GetCharacterDB then
        db, isLive = AC.Analytics.GetCharacterDB(charKey)
    else
        db, isLive = AC.db, true
    end
    local lv = (db and db.summary and db.summary.currentLevel) or 1
    if isLive and type(UnitLevel) == "function" then
        lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), lv)
    end
    return math.max(1, lv or 1), db
end

local function AddItem(list, catKey, title, sub, altText, extra)
    if type(title) ~= "string" or title == "" then return end
    local st = CAT_STYLES[catKey] or CAT_STYLES.zone
    local tLow = title:lower()
    local catTag = (L[st.labelKey] or st.labelKey):lower() .. " " .. st.labelKey:lower() .. " " .. catKey
    local blob = tLow
        .. "\0" .. SafeLower(altText)
        .. "\0" .. SafeLower(sub)
        .. "\0" .. catTag
    local item = extra or {}
    item.catKey = catKey
    item.group = st.group
    item.title = title
    item.titleLow = tLow
    item.sub = sub or ""
    item.searchBlob = blob
    item.prio = (item.prio or 0) + st.prio
    list[#list + 1] = item
end

local function BuildIndex(charKey, force)
    charKey = charKey or (AC.GetSelectedCharKey and AC.GetSelectedCharKey()) or AC.charKey
    local isEn = (AC.IsEnglish and AC.IsEnglish()) == true
    local loc = isEn and "en" or "zh"
    local curEpoch = (AC.GetEpoch and AC.GetEpoch("all")) or nil
    local now = (AC.Now and AC.Now()) or 0
    local petsReady = (AC.HunterPetsData ~= nil)

    if (not force) and indexState.items
        and indexState.charKey == charKey
        and indexState.locale == loc
        and indexState.petsLoaded == petsReady
        and ((curEpoch ~= nil and indexState.epoch == curEpoch)
            or (curEpoch == nil and (now - (indexState.builtAt or 0)) < 15)) then
        return indexState.items
    end

    local items = {}
    local playerLv, db = GetPlayerLevelForChar(charKey)
    local zhToEn = BuildEnZoneReverse()

    -- 1. 43+ Zones
    local zoneExploreMap = {}
    local leg = (AC.Analytics and AC.Analytics.GetAccountLegacyProgress)
        and AC.Analytics.GetAccountLegacyProgress("all") or nil
    if leg and type(leg.challenges) == "table" then
        for _, ch in ipairs(leg.challenges) do
            if ch.isZoneExplore and ch.zoneKey and ch.zoneKey ~= "" then
                zoneExploreMap[ch.zoneKey] = ch
            end
        end
    end

    local zoneSeen = {}
    local zCoords = (AC.AtlasData and AC.AtlasData.ZONE_COORDS) or {}
    local zMapIds = (AC.AtlasData and AC.AtlasData.CLASSIC_ZONE_MAP_IDS) or {}
    for zKey, meta in pairs(zCoords) do
        zoneSeen[zKey] = true
        local enNm = zhToEn[zKey] or ""
        local dispName = isEn and (enNm ~= "" and enNm or (L[zKey] or zKey)) or zKey
        local mid = zMapIds[zKey] or (AC.AtlasData and AC.AtlasData.ResolveZoneMapID and AC.AtlasData.ResolveZoneMapID(zKey, charKey)) or 0
        local zm = AC.Heritage and AC.Heritage.ZONE_META and AC.Heritage.ZONE_META[zKey]
        local ex = zoneExploreMap[zKey] or (AC.Heritage and AC.Heritage.GetExploreByZone and AC.Heritage.GetExploreByZone(zKey)) or nil
        local parts = {}
        if meta.c == "KAL" then
            parts[#parts + 1] = L["卡利姆多"]
        else
            parts[#parts + 1] = L["东部王国"]
        end
        if zm and zm.min and zm.max then
            parts[#parts + 1] = string.format("Lv.%d-%d", zm.min, zm.max)
        end
        if ex and (ex.max or 0) > 0 then
            parts[#parts + 1] = ex.completed and L["已制霸"]
                or string.format(L["探索 %d/%d"], ex.cur or 0, ex.max)
        end
        AddItem(items, "zone", dispName, table.concat(parts, " · "), zKey .. " " .. enNm .. " 地图 zone", {
            zoneKey = zKey,
            mapId = mid,
            x = 50,
            y = 50,
            canNav = (mid and mid > 0) == true,
            isZoneExplore = (ex ~= nil and not ex.completed),
        })
    end

    -- 2. 549 Official Blizzard DB2 Exploration Sub-Zones (from Navigator.GetExploreLandmarksRaw)
    local rawLandmarks = (AC.Navigator and AC.Navigator.GetExploreLandmarksRaw)
        and AC.Navigator.GetExploreLandmarksRaw() or nil
    if type(rawLandmarks) == "table" then
        for mid, subList in pairs(rawLandmarks) do
            local zKey = (AC.Navigator and AC.Navigator.ResolveZoneKeyFromMapID)
                and AC.Navigator.ResolveZoneKeyFromMapID(mid) or ""
            local zEn = zhToEn[zKey] or ""
            local zDisp = isEn and (zEn ~= "" and zEn or (L[zKey] or zKey)) or zKey
            for i = 1, #subList do
                local e = subList[i]
                local zhNm, enNm, rx, ry = e[1], e[2], e[3], e[4]
                local disp = (isEn and enNm and enNm ~= "") and enNm or zhNm
                local subTxt = string.format("%s (%.1f, %.1f)", zDisp, rx or 50, ry or 50)
                AddItem(items, "explore", disp, subTxt,
                    (zhNm or "") .. " " .. (enNm or "") .. " " .. (zKey or "") .. " " .. zEn .. " 探索 雾 pin", {
                    mapId = mid,
                    x = rx,
                    y = ry,
                    zoneKey = zKey,
                    zoneDisplay = zDisp,
                    subzone = disp,
                    canNav = true,
                })
            end
        end
    end

    -- 3. 34 Dungeons & Raids (with Live Level-Fit Tags & Bosses)
    local bossKillByDungeon = {}
    if AC.Profile and AC.Profile.GetCareerInsights then
        local ins = AC.Profile.GetCareerInsights(charKey, "daily")
        if ins and type(ins.bosses) == "table" then
            for _, b in ipairs(ins.bosses) do
                if b.dungeon and b.dungeon ~= "" then
                    bossKillByDungeon[b.dungeon] = math.max(bossKillByDungeon[b.dungeon] or 0, b.kills or 0)
                end
            end
        end
    end
    local dGuides = (AC.Guide and AC.Guide.DUNGEON_GUIDES) or {}
    for i = 1, #dGuides do
        local dg = dGuides[i]
        local disp = isEn and (dg.en or dg.name) or dg.name
        local fitKey = (AC.Guide and AC.Guide.EvaluateDungeonFit)
            and AC.Guide.EvaluateDungeonFit(dg.minLv, dg.maxLv, dg.isRaid, playerLv) or "high"
        local fitInfo = FIT_LABELS[fitKey] or FIT_LABELS.high
        local kills = bossKillByDungeon[dg.name] or 0
        local lvStr = dg.isRaid and L["Lv.60 团本"] or string.format("Lv.%d-%d", dg.minLv or 1, dg.maxLv or 60)
        local zoneDisp = isEn and (zhToEn[dg.zone] or dg.zone or "") or (dg.zone or "")
        local bossDisp = L[dg.boss] or dg.boss or ""
        local doneTag = (kills > 0) and string.format(L["已通×%d"], kills) or L["未通关"]
        local subTxt = string.format("%s[%s]|r · %s · %s · %s",
            fitInfo.hex, L[fitInfo.key] or fitInfo.key, lvStr, zoneDisp, doneTag)
        local aliasTxt = dg.aliases and table.concat(dg.aliases, " ") or ""
        local alt = (dg.name or "") .. " " .. (dg.en or "") .. " " .. (dg.key or "")
            .. " " .. (dg.boss or "") .. " " .. bossDisp .. " " .. (dg.zone or "")
            .. " " .. aliasTxt .. " 副本 地下城 团本 dungeon raid boss"
        AddItem(items, "dungeon", disp, subTxt, alt, {
            dungeonKey = dg.key,
            dungeonName = dg.name,
            bossName = dg.boss,
            zoneKey = dg.zone,
            mapId = dg.mapId,
            x = dg.x,
            y = dg.y,
            fitKey = fitKey,
            prio = (fitKey == "fit" and kills == 0) and 16 or (fitKey == "fit" and 8 or 0),
            canNav = (dg.mapId and dg.mapId > 0) == true,
        })
    end

    -- 4. 65+ Heritage Achievements (Legacy Points + Zone Explores)
    local hList = (leg and leg.challenges)
        or (AC.Heritage and AC.Heritage.GetAllChallenges and AC.Heritage.GetAllChallenges())
        or {}
    local seenAch = {}
    for i = 1, #hList do
        local ch = hList[i]
        if ch and ch.id and not seenAch[ch.id] then
            seenAch[ch.id] = true
            local statusStr = ch.completed and L["已完成"]
                or string.format("%d/%d (%d%%)", ch.cur or 0, ch.max or 1, ch.pct or 0)
            local catLbl = ch.catName or L["薪火传承"]
            local subTxt = string.format("%s · %s", catLbl, statusStr)
            local gd = (AC.Guide and AC.Guide.GetHeritageGuide) and AC.Guide.GetHeritageGuide(ch) or nil
            local nav = gd and gd.nav or nil
            local canNav = (nav ~= nil and nav.mapId and nav.mapId > 0) or (ch.isZoneExplore == true and ch.zoneKey ~= nil and ch.zoneKey ~= "")
            AddItem(items, "heritage", ch.name or "", subTxt,
                (ch.catName or "") .. " " .. (ch.desc or "") .. " " .. (ch.zoneKey or "") .. " 传承 成就 heritage legacy", {
                achId = ch.id,
                zoneKey = ch.zoneKey,
                isZoneExplore = ch.isZoneExplore == true,
                mapId = nav and nav.mapId or (gd and gd.mapId) or nil,
                x = nav and nav.x or nil,
                y = nav and nav.y or nil,
                navTitle = nav and nav.title or ch.name,
                canNav = canNav,
            })
        end
    end

    -- 5. 66 Wax Seals
    if AC.Stamps and AC.Stamps.EvaluateAll then
        local stEval = AC.Stamps.EvaluateAll(charKey)
        for _, st in ipairs((stEval and stEval.stamps) or {}) do
            local nm = st.name or ""
            if nm ~= "" then
                local statusStr = st.isMaxed and L["★ 传世满阶"]
                    or (st.unlocked and string.format("%s · %d%%", st.rankLabel or "", st.pct or 0)
                        or string.format("%d%% · %s", st.pct or 0, st.nextName or ""))
                local subTxt = string.format("%s · %s", st.cat or L["火漆印章"], statusStr)
                local isExp = (st.id and st.id:find("explore", 1, true) ~= nil)
                AddItem(items, "stamp", nm, subTxt,
                    (st.nextName or "") .. " " .. (st.cat or "") .. " " .. (st.tagline or "") .. " 火漆 印章 成就 stamp seal", {
                    stampId = st.id,
                    stampRef = st,
                    isExploreStamp = isExp,
                    canNav = isExp,
                })
            end
        end
    end

    -- 6. Key Quest Chains
    if AC.Guide and AC.Guide.GetQuestChains then
        local chains = AC.Guide.GetQuestChains(charKey, "all")
        for _, ch in ipairs(chains or {}) do
            local st = ch.nextStep or (ch.steps and ch.steps[1]) or nil
            local stepText = (ch.totalSteps and ch.totalSteps > 0)
                and string.format("%d/%d", ch.doneCnt or 0, ch.totalSteps) or ""
            local subTxt = string.format("Lv.%s · %s · %s", ch.recLv or tostring(ch.minLv or 1), stepText, ch.reward or "")
            local npcBlob = st and ((st.name or "") .. " " .. (st.npc or "")) or ""
            AddItem(items, "quest", ch.name or "", subTxt,
                (ch.dungeon or "") .. " " .. (ch.reward or "") .. " " .. npcBlob .. " 任务链 门任务 quest chain", {
                chainId = ch.id,
                mapId = st and st.mapId or nil,
                x = st and st.x or nil,
                y = st and st.y or nil,
                navTitle = (st and st.name) or ch.name,
                canNav = (st ~= nil and st.mapId ~= nil and st.mapId > 0),
            })
        end
    end

    -- 7. Notable Hunter Pets (ONLY when ForeverTale_Pets data is already loaded — zero forced LoD load!)
    if AC.HunterPetsData and type(AC.HunterPetsData.NOTABLE_PETS) == "table" then
        for _, p in ipairs(AC.HunterPetsData.NOTABLE_PETS) do
            local disp = isEn and (p.nameEn or p.nameZh) or p.nameZh
            local zDisp = isEn and (p.zoneEn or p.zoneZh or "") or (p.zoneZh or "")
            local skDisp = isEn and (p.skillsEn or "") or (p.skillsZh or "")
            local subTxt = string.format("Lv.%d · %s · %.1fs%s",
                p.level or 1, zDisp, p.speed or 2.0, (skDisp ~= "" and (" · " .. skDisp) or ""))
            AddItem(items, "pet", disp, subTxt,
                (p.nameZh or "") .. " " .. (p.nameEn or "") .. " " .. (p.zoneZh or "") .. " " .. (p.zoneEn or "")
                .. " " .. (p.family or "") .. " " .. (p.skillsZh or "") .. " " .. (p.skillsEn or "") .. " 猎宠 宠物 稀有 pet", {
                npcId = p.npcId,
                mapId = p.mapId,
                x = p.x,
                y = p.y,
                zoneKey = p.zoneZh,
                canNav = (p.mapId ~= nil and p.mapId > 0),
            })
        end
    end

    -- 8. Companions & PvP Rivals
    if AC.Companions and AC.Companions.GetList then
        local cData = AC.Companions.GetList(charKey, "all")
        for _, ally in ipairs((cData and cData.list) or {}) do
            local subParts = {}
            if ally.className and ally.className ~= "" then subParts[#subParts + 1] = ally.className end
            if (ally.dungeonRuns or 0) > 0 then
                subParts[#subParts + 1] = string.format(L["%d 次副本"], ally.dungeonRuns)
            end
            if ally.lastDungeon and ally.lastDungeon ~= "" then subParts[#subParts + 1] = ally.lastDungeon end
            if ally.note and ally.note ~= "" then subParts[#subParts + 1] = ally.note end
            local dg = (ally.lastDungeon and ally.lastDungeon ~= "" and AC.Guide and AC.Guide.FindDungeonGuide)
                and AC.Guide.FindDungeonGuide(ally.lastDungeon) or nil
            AddItem(items, "companion", ally.name or "", table.concat(subParts, " · "),
                (ally.guild or "") .. " " .. (ally.className or "") .. " " .. (ally.lastDungeon or "") .. " " .. (ally.note or "") .. " 战友 队友 ally companion", {
                rawName = ally.name,
                mapId = dg and dg.mapId or nil,
                x = dg and dg.x or nil,
                y = dg and dg.y or nil,
                zoneKey = dg and dg.zone or nil,
                canNav = (dg ~= nil and dg.mapId ~= nil and dg.mapId > 0),
            })
        end
    end
    if AC.Rivals and AC.Rivals.GetList then
        local rList = AC.Rivals.GetList(charKey)
        for _, rv in ipairs(rList or {}) do
            local subTxt = string.format(L["%d胜 %d负 · %s%s"],
                rv.kills or 0, rv.deaths or 0, rv.lastZone or L["艾泽拉斯"],
                (rv.note and rv.note ~= "") and (" · " .. rv.note) or "")
            local rMid = (rv.lastZone and rv.lastZone ~= "" and AC.AtlasData and AC.AtlasData.ResolveZoneMapID)
                and AC.AtlasData.ResolveZoneMapID(rv.lastZone, charKey) or nil
            AddItem(items, "rival", rv.name or "", subTxt,
                (rv.guild or "") .. " " .. (rv.className or "") .. " " .. (rv.lastZone or "") .. " " .. (rv.note or "") .. " 宿敌 pvp rival", {
                rawName = rv.name,
                mapId = rMid,
                x = 50,
                y = 50,
                zoneKey = rv.lastZone,
                canNav = (rMid ~= nil and rMid > 0),
            })
        end
    end

    indexState.items = items
    indexState.charKey = charKey
    indexState.locale = loc
    indexState.epoch = curEpoch
    indexState.builtAt = now
    indexState.petsLoaded = petsReady
    return items
end

-- Lightweight ASCII subsequence fuzzy check (only used as fallback when direct matches are sparse)
local function IsSubsequence(haystack, needle)
    local nLen = #needle
    if nLen < 2 or nLen > 24 then return false end
    local pos = 1
    for i = 1, nLen do
        local b = needle:byte(i)
        if b >= 128 then return false end -- multi-byte UTF-8 uses exact substring path
        local ch = needle:sub(i, i)
        local f = haystack:find(ch, pos, true)
        if not f then return false end
        pos = f + 1
    end
    return true
end

-- Ultra-fast unified search (< 1ms across ~850 indexed items!)
function QS.Search(query, opts)
    opts = opts or {}
    local items = BuildIndex(opts.charKey, opts.rebuild == true)
    local groupFilter = opts.group or "all"
    local limit = opts.limit or 40

    local q = type(query) == "string" and query:match("^%s*(.-)%s*$") or ""
    local qLow = q:lower()
    local results = {}

    if qLow == "" then
        -- Curated default view when Spotlight opens with empty query: fit dungeons, zones, heritage, stamps
        for i = 1, #items do
            local it = items[i]
            if (groupFilter == "all" or it.group == groupFilter) and it.catKey ~= "explore" then
                it._score = it.prio
                results[#results + 1] = it
            end
        end
        table.sort(results, function(a, b)
            if a._score ~= b._score then return a._score > b._score end
            return a.title < b.title
        end)
        if #results > limit then
            for i = #results, limit + 1, -1 do results[i] = nil end
        end
        return results
    end

    -- Split tokens only if whitespace exists (zero table allocation for single-word queries!)
    local hasSpace = qLow:find("%s") ~= nil
    local tok1, extraTokens = qLow, nil
    if hasSpace then
        extraTokens = {}
        for tok in qLow:gmatch("%S+") do
            if not extraTokens[1] then
                tok1 = tok
                extraTokens[1] = tok
            else
                extraTokens[#extraTokens + 1] = tok
            end
        end
    end

    local qLen = #qLow
    for i = 1, #items do
        local it = items[i]
        if groupFilter == "all" or it.group == groupFilter then
            local blob = it.searchBlob
            if blob:find(tok1, 1, true) then
                local ok = true
                if extraTokens then
                    for t = 2, #extraTokens do
                        if not blob:find(extraTokens[t], 1, true) then
                            ok = false
                            break
                        end
                    end
                end
                if ok then
                    local score = it.prio
                    local tLow = it.titleLow
                    if tLow == qLow then
                        score = score + 1000
                    elseif tLow:sub(1, qLen) == qLow then
                        score = score + 620
                    elseif tLow:find(tok1, 1, true) then
                        score = score + 360
                    else
                        score = score + 130
                    end
                    it._score = score
                    results[#results + 1] = it
                end
            end
        end
    end

    -- Optional ASCII subsequence fallback if very few direct matches (e.g., typing "wlk" or "stm")
    if #results < 6 and not hasSpace and qLen >= 2 and qLen <= 12 and qLow:byte(1) < 128 then
        local seen = {}
        for i = 1, #results do seen[results[i]] = true end
        for i = 1, #items do
            local it = items[i]
            if not seen[it] and (groupFilter == "all" or it.group == groupFilter) then
                if IsSubsequence(it.titleLow, qLow) then
                    it._score = it.prio + 40
                    results[#results + 1] = it
                    if #results >= 16 then break end
                end
            end
        end
    end

    table.sort(results, function(a, b)
        if a._score ~= b._score then return a._score > b._score end
        return a.title < b.title
    end)
    if #results > limit then
        for i = #results, limit + 1, -1 do results[i] = nil end
    end
    return results
end
QS.Query = QS.Search

-- Shared zero-closure action dispatchers
function QS.ExecuteOpen(item)
    if type(item) ~= "table" then return false end
    local charKey = (AC.GetSelectedCharKey and AC.GetSelectedCharKey()) or AC.charKey
    local cat = item.catKey

    if cat == "zone" or cat == "explore" then
        if AC.OpenTab then AC.OpenTab("journey", "atlas") end
        if AC.Drill and AC.Drill.Push and item.zoneKey and item.zoneKey ~= "" then
            AC.Drill.Push("zone_dossier", { zone = item.zoneKey, mapId = item.mapId }, item.zoneDisplay or item.title)
        end
        return true
    elseif cat == "dungeon" then
        if AC.OpenTab then AC.OpenTab("dungeons", "bosses") end
        if AC.Drill and AC.Drill.Push and item.bossName and item.bossName ~= "" then
            AC.Drill.Push("boss_dossier", { boss = item.bossName }, item.title)
        end
        return true
    elseif cat == "heritage" then
        if AC.OpenTab then AC.OpenTab("achievements", "heritage") end
        if AC.Drill and AC.Drill.Push and item.achId then
            AC.Drill.Push("heritage_detail", { id = item.achId }, item.title)
        end
        return true
    elseif cat == "stamp" then
        if AC.OpenTab then AC.OpenTab("achievements", "stamps") end
        if item.stampRef and AC.ShowStampDetail then
            AC.ShowStampDetail(item.stampRef, charKey)
        end
        return true
    elseif cat == "quest" then
        if AC.OpenTab then AC.OpenTab("dungeons", "bosses") end
        if AC.Drill and AC.Drill.Push then
            AC.Drill.Push("adventure_guide", { tab = "quests" }, L["冒险指引中心"])
        end
        return true
    elseif cat == "pet" then
        if AC.OpenTab then AC.OpenTab("hunterpets", "codex") end
        return true
    elseif cat == "companion" then
        if AC.OpenTab then AC.OpenTab("dungeons", "companions") end
        if AC.Drill and AC.Drill.Push and item.rawName then
            AC.Drill.Push("companion_dossier", { name = item.rawName }, item.rawName)
        end
        return true
    elseif cat == "rival" then
        if AC.OpenTab then AC.OpenTab("pvp", "world") end
        if AC.Drill and AC.Drill.Push and item.rawName then
            AC.Drill.Push("rival_dossier", { name = item.rawName }, item.rawName)
        end
        return true
    end
    return false
end

function QS.ExecuteNav(item)
    if type(item) ~= "table" then return false end
    local Nav = AC.Navigator
    if not Nav then return QS.ExecuteOpen(item) end

    if item.catKey == "explore" and item.mapId and item.x and item.y then
        Nav.SetWaypoint(item.mapId, item.x, item.y, item.title, {
            zoneKey = item.zoneKey,
            subzone = item.subzone or item.title,
            kind = "explore_chain",
        })
        return true
    elseif item.catKey == "zone" and item.zoneKey then
        if item.isZoneExplore and Nav.StartExplorationChain then
            local ok = Nav.StartExplorationChain(item.zoneKey, { openMap = false })
            if ok then return true end
        end
        if item.mapId and item.mapId > 0 then
            Nav.SetWaypoint(item.mapId, item.x or 50, item.y or 50, item.title, { zoneKey = item.zoneKey })
            return true
        end
    elseif item.catKey == "heritage" then
        if item.mapId and item.x and item.y then
            Nav.SetWaypoint(item.mapId, item.x, item.y, item.navTitle or item.title, { zoneKey = item.zoneKey })
            return true
        elseif item.isZoneExplore and item.zoneKey and Nav.StartExplorationChain then
            Nav.StartExplorationChain(item.zoneKey, { openMap = false })
            return true
        end
    elseif item.catKey == "stamp" and item.isExploreStamp and Nav.StartExplorationChain then
        Nav.StartExplorationChain(nil, { openMap = false })
        return true
    elseif item.mapId and item.mapId > 0 then
        Nav.SetWaypoint(item.mapId, item.x or 50, item.y or 50, item.navTitle or item.title, { zoneKey = item.zoneKey })
        return true
    end
    return QS.ExecuteOpen(item)
end

-- ============================================================================
-- Spotlight Modal UI (ForeverTaleQuickSearch)
-- ============================================================================
local qsFrame = nil
local qsCatcher = nil
local qsResults = {}
local qsSelectedIdx = 1
local qsActiveGroup = "all"
local VISIBLE_ROWS = 10

local function HideModal()
    if qsFrame then qsFrame:Hide() end
    if qsCatcher then qsCatcher:Hide() end
end

local function RenderResults()
    if not qsFrame then return end
    local C = GetC()
    local total = #qsResults
    if total == 0 then
        qsSelectedIdx = 0
    else
        qsSelectedIdx = math.max(1, math.min(total, qsSelectedIdx))
    end

    qsFrame.countTxt:SetText(string.format(L["匹配 %d 项"], total))

    if total == 0 then
        for i = 1, VISIBLE_ROWS do qsFrame.rows[i]:Hide() end
        qsFrame.emptyTxt:Show()
        return
    end
    qsFrame.emptyTxt:Hide()

    -- Keep selected row inside the 10-row viewport cleanly
    local offset = qsFrame._scrollOffset or 0
    if qsSelectedIdx - 1 < offset then
        offset = qsSelectedIdx - 1
    elseif qsSelectedIdx > offset + VISIBLE_ROWS then
        offset = qsSelectedIdx - VISIBLE_ROWS
    end
    offset = math.max(0, math.min(math.max(0, total - VISIBLE_ROWS), offset))
    qsFrame._scrollOffset = offset

    for i = 1, VISIBLE_ROWS do
        local row = qsFrame.rows[i]
        local idx = offset + i
        local item = qsResults[idx]
        if not item then
            row._item = nil
            row:Hide()
        else
            row._item = item
            row._idx = idx
            local st = CAT_STYLES[item.catKey] or CAT_STYLES.zone
            local selected = (idx == qsSelectedIdx)

            C.ApplyBox(row,
                selected and { 0.18, 0.14, 0.08, 0.98 } or { 0.08, 0.072, 0.062, 0.88 },
                selected and { 0.94, 0.76, 0.34, 0.96 } or { 0.28, 0.23, 0.17, 0.55 },
                1)
            C.ApplyBox(row.badge, st.bg, st.bd, 1)
            row.badgeTxt:SetText(L[st.labelKey] or st.labelKey)
            row.badgeTxt:SetTextColor(st.fg[1], st.fg[2], st.fg[3])

            row.titleTxt:SetText(item.title or "")
            row.titleTxt:SetTextColor(selected and 1.0 or 0.96, selected and 0.92 or 0.88, selected and 0.68 or 0.74)

            row.subTxt:SetText(item.sub or "")
            if item.canNav then
                row.actTxt:SetText(L["右键导航"])
                row.actTxt:SetTextColor(0.46, 0.92, 0.86)
            else
                row.actTxt:SetText(L["打开 >"])
                row.actTxt:SetTextColor(0.68, 0.62, 0.52)
            end
            row:Show()
        end
    end
end

local function RunLiveFilter(resetSelection)
    if not qsFrame then return end
    local q = (qsFrame.editBox and qsFrame.editBox.GetText and qsFrame.editBox:GetText()) or ""
    qsResults = QS.Search(q, { group = qsActiveGroup, limit = 50 })
    if resetSelection then
        qsSelectedIdx = (#qsResults > 0) and 1 or 0
        qsFrame._scrollOffset = 0
    end
    RenderResults()
end

local function MoveSelection(delta)
    local total = #qsResults
    if total <= 0 then return end
    qsSelectedIdx = qsSelectedIdx + delta
    if qsSelectedIdx < 1 then qsSelectedIdx = total end
    if qsSelectedIdx > total then qsSelectedIdx = 1 end
    RenderResults()
end

local function ActivateSelected(forceNav)
    local item = qsResults[qsSelectedIdx]
    if not item then return end
    HideModal()
    if forceNav or (type(IsShiftKeyDown) == "function" and IsShiftKeyDown() == true) then
        QS.ExecuteNav(item)
    else
        QS.ExecuteOpen(item)
    end
end

local function EnsureModal()
    if qsFrame then return qsFrame end
    local C = GetC()

    qsCatcher = CreateFrame("Button", nil, UIParent)
    qsCatcher:SetAllPoints(UIParent)
    qsCatcher:SetFrameStrata("DIALOG")
    qsCatcher:SetFrameLevel(35)
    if type(qsCatcher.RegisterForClicks) == "function" then
        qsCatcher:RegisterForClicks("AnyUp")
    end
    qsCatcher:SetScript("OnClick", HideModal)
    qsCatcher:Hide()

    local f = CreateFrame("Frame", "ForeverTaleQuickSearch", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(560, 446)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 52)
    f:SetFrameStrata("DIALOG")
    f:SetFrameLevel(40)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    C.ApplyBox(f, { 0.062, 0.054, 0.046, 0.99 }, C.COLORS.borderBright, 2)
    C.AddGoldCorners(f, 14, 2)

    local hdr = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hdr:SetPoint("TOPLEFT", 16, -12)
    hdr:SetText(L["★ ForeverTale · 全局快速检索"])
    hdr:SetTextColor(0.98, 0.84, 0.46)
    f.hdr = hdr

    f.countTxt = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.countTxt:SetPoint("TOPRIGHT", -42, -13)
    f.countTxt:SetTextColor(0.60, 0.56, 0.48)

    local closeBtn = C.CreatePillButton(f, "×", 24, 22, HideModal)
    closeBtn:SetPoint("TOPRIGHT", -10, -8)

    -- Search Input Box
    local eb = CreateFrame("EditBox", "ForeverTaleQuickSearchInput", f,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    eb:SetSize(528, 30)
    eb:SetPoint("TOPLEFT", 16, -36)
    eb:SetAutoFocus(false)
    eb:SetFontObject(GameFontHighlight)
    eb:SetTextInsets(10, 28, 0, 0)
    eb:SetMaxLetters(80)
    C.ApplyBox(eb, { 0.035, 0.032, 0.028, 0.98 }, { 0.72, 0.56, 0.26, 0.92 }, 1)

    local placeholder = eb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    placeholder:SetPoint("LEFT", 10, 0)
    placeholder:SetText(L["输入关键词：地图 / 探索点 / 副本 / 传承 / 火漆 / 任务链 / 猎宠 / 战友..."])
    placeholder:SetTextColor(0.50, 0.46, 0.40)
    f.placeholder = placeholder

    eb:SetScript("OnTextChanged", function(self)
        local txt = self:GetText() or ""
        if txt == "" then placeholder:Show() else placeholder:Hide() end
        RunLiveFilter(true)
    end)
    eb:SetScript("OnEscapePressed", HideModal)
    eb:SetScript("OnEnterPressed", function()
        ActivateSelected(false)
    end)
    eb:SetScript("OnKeyDown", function(_, key)
        if key == "DOWN" then
            MoveSelection(1)
        elseif key == "UP" then
            MoveSelection(-1)
        end
    end)
    f.editBox = eb

    -- Category Group Filter Pills
    local gDefs = {
        { key = "all",      label = L["全部"],     w = 48 },
        { key = "map",      label = L["地图/探索"], w = 78 },
        { key = "dungeon",  label = L["副本"],     w = 48 },
        { key = "heritage", label = L["传承"],     w = 48 },
        { key = "stamp",    label = L["火漆"],     w = 48 },
        { key = "other",    label = L["任务/其他"], w = 78 },
    }
    f.groupBtns = {}
    local gx = 16
    for _, gd in ipairs(gDefs) do
        local b = C.CreatePillButton(f, gd.label, gd.w, 22, function()
            qsActiveGroup = gd.key
            for k, btn in pairs(f.groupBtns) do btn:SetActive(k == qsActiveGroup) end
            RunLiveFilter(true)
        end)
        b:SetPoint("TOPLEFT", gx, -74)
        f.groupBtns[gd.key] = b
        gx = gx + (b:GetWidth() or gd.w) + 6
    end
    f.groupBtns.all:SetActive(true)

    -- Bounded 10-row Result Viewport (zero per-search frame allocations!)
    f.rows = {}
    for i = 1, VISIBLE_ROWS do
        local row = CreateFrame("Button", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(528, 30)
        row:SetPoint("TOPLEFT", 16, -104 - (i - 1) * 31)
        if type(row.RegisterForClicks) == "function" then
            row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        end

        row.badge = CreateFrame("Frame", nil, row, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row.badge:SetSize(50, 18)
        row.badge:SetPoint("LEFT", 6, 0)
        row.badgeTxt = row.badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.badgeTxt:SetPoint("CENTER", 0, 0)

        row.titleTxt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.titleTxt:SetPoint("LEFT", 64, 0)
        row.titleTxt:SetWidth(168)
        row.titleTxt:SetJustifyH("LEFT")
        row.titleTxt:SetWordWrap(false)

        row.subTxt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.subTxt:SetPoint("LEFT", 236, 0)
        row.subTxt:SetWidth(220)
        row.subTxt:SetJustifyH("LEFT")
        row.subTxt:SetWordWrap(false)
        row.subTxt:SetTextColor(0.68, 0.64, 0.56)

        row.actTxt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.actTxt:SetPoint("RIGHT", -8, 0)

        row:SetScript("OnEnter", function(self)
            if self._idx and self._idx ~= qsSelectedIdx then
                qsSelectedIdx = self._idx
                RenderResults()
            end
        end)
        row:SetScript("OnClick", function(self, btn)
            if not self._item then return end
            HideModal()
            if btn == "RightButton" or (type(IsShiftKeyDown) == "function" and IsShiftKeyDown() == true) then
                QS.ExecuteNav(self._item)
            else
                QS.ExecuteOpen(self._item)
            end
        end)
        row:Hide()
        f.rows[i] = row
    end

    f.emptyTxt = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.emptyTxt:SetPoint("CENTER", 0, -24)
    f.emptyTxt:SetText(L["未找到匹配条目，换个关键词或切换分类试试。"])
    f.emptyTxt:SetTextColor(0.60, 0.56, 0.48)
    f.emptyTxt:Hide()

    f:SetScript("OnMouseWheel", function(_, delta)
        local total = #qsResults
        if total <= VISIBLE_ROWS then return end
        local nextOff = (f._scrollOffset or 0) - (delta * 2)
        f._scrollOffset = math.max(0, math.min(total - VISIBLE_ROWS, nextOff))
        qsSelectedIdx = math.max(f._scrollOffset + 1, math.min(f._scrollOffset + VISIBLE_ROWS, qsSelectedIdx))
        RenderResults()
    end)

    local footer = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    footer:SetPoint("BOTTOMLEFT", 16, 10)
    footer:SetText(L["↑↓ 选择  |  Enter / 左键：打开档案  |  Shift+Enter / 右键：道路导航  |  ESC 关闭"])
    footer:SetTextColor(0.56, 0.52, 0.44)
    f.footer = footer

    f:SetScript("OnHide", function()
        if qsCatcher then qsCatcher:Hide() end
        if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_close") end
    end)

    if AC.EnableSafeEscapeClose then
        AC.EnableSafeEscapeClose(f, HideModal, {
            onKeyDown = function(_, key)
                if key == "DOWN" then
                    MoveSelection(1)
                    return true
                elseif key == "UP" then
                    MoveSelection(-1)
                    return true
                elseif key == "ENTER" then
                    ActivateSelected(false)
                    return true
                end
                return false
            end,
        })
    end

    f:Hide()
    qsFrame = f
    AC.quickSearchFrame = f
    return f
end

function QS.IsShown()
    return qsFrame ~= nil and qsFrame.IsShown and qsFrame:IsShown() == true
end

function QS.Open(initialQuery)
    local f = EnsureModal()
    if f.hdr then f.hdr:SetText(L["★ ForeverTale · 全局快速检索"]) end
    if f.placeholder then f.placeholder:SetText(L["输入关键词：地图 / 探索点 / 副本 / 传承 / 火漆 / 任务链 / 猎宠 / 战友..."]) end
    if f.emptyTxt then f.emptyTxt:SetText(L["未找到匹配条目，换个关键词或切换分类试试。"]) end
    if f.footer then f.footer:SetText(L["↑↓ 选择  |  Enter / 左键：打开档案  |  Shift+Enter / 右键：道路导航  |  ESC 关闭"]) end
    qsActiveGroup = "all"
    for k, btn in pairs(f.groupBtns or {}) do
        if btn.SetActive then btn:SetActive(k == "all") end
    end
    qsCatcher:Show()
    f:Show()
    if type(f.Raise) == "function" then f:Raise() end
    if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_open") end
    local qStr = type(initialQuery) == "string" and initialQuery or ""
    f.editBox:SetText(qStr)
    if qStr == "" then f.placeholder:Show() else f.placeholder:Hide() end
    RunLiveFilter(true)
    if type(f.editBox.SetFocus) == "function" then
        f.editBox:SetFocus()
    end
    if qStr ~= "" and type(f.editBox.HighlightText) == "function" then
        f.editBox:HighlightText()
    end
end
QS.Show = QS.Open

function QS.Hide()
    HideModal()
end
QS.Close = QS.Hide

function QS.Toggle(initialQuery)
    if QS.IsShown() then
        QS.Hide()
    else
        QS.Open(initialQuery)
    end
end

function AC.ShowQuickSearch(initialQuery)
    return QS.Open(initialQuery)
end

function AC.ToggleQuickSearch(initialQuery)
    return QS.Toggle(initialQuery)
end
