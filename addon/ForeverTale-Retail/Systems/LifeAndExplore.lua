-- ForeverTale: Azeroth Life Chronicle, Major Factions Renown, 24h Heatmap,
-- Zero-Lag O(1) Achievements & Exploration Radar (catID = 97 ONLY), and L3 Player Archetype Engine.

local _, AT = ...
local L = AT.L

local Life = {}
AT.Life = Life

-- Blizzard Retail Standard Top-Level Achievement Categories (O(1) summary only — NEVER deep-scanned!)
local TOP_ACH_CATEGORIES = {
    { id = 92,    label = "综合" },
    { id = 96,    label = "任务与剧情" },
    { id = 97,    label = "探索" },
    { id = 168,   label = "地下城与团队" },
    { id = 15246, label = "藏品与专业" },
    { id = 95,    label = "PvP" },
    { id = 155,   label = "世界事件" },
    { id = 15522, label = "地下堡与世界" },
}

local EXPLORE_ROOT_CAT_ID = 97

-- Verified Retail Lifetime Statistic IDs (safely read via pcall)
local STAT_IDS = {
    quests = 98,       -- Quests completed
    deaths = 60,       -- Total deaths
    critters = 108,    -- Critters killed
    hearthstones = 353,-- Hearthstones / teleports (fallback safe)
}

-- ============================================================================
-- 1. L1 Major Factions Renown, Lifetime Stats & Zero-Lag Achievements
-- ============================================================================

function Life.RefreshL1()
    if not AT.char then return end
    local lf = AT.char.life
    local ex = AT.char.explore

    -- 1A. Current Expansion Major Factions (Renown) (L1)
    if C_MajorFactions and type(C_MajorFactions.GetMajorFactionIDs) == "function" and type(C_MajorFactions.GetMajorFactionData) == "function" then
        local ids = AT.SafeCall(C_MajorFactions.GetMajorFactionIDs)
        if type(ids) == "table" and #ids > 0 then
            local list = {}
            for _, fid in ipairs(ids) do
                local data = AT.SafeCall(C_MajorFactions.GetMajorFactionData, fid)
                if type(data) == "table" and AT.SafeString(data.name, "") ~= "" then
                    local lv = AT.SafeNumber(data.renownLevel, 0)
                    local maxLv = 0
                    if type(C_MajorFactions.GetRenownLevels) == "function" then
                        local levels = AT.SafeCall(C_MajorFactions.GetRenownLevels, fid)
                        if type(levels) == "table" and #levels > 0 then
                            maxLv = #levels
                        end
                    end
                    if maxLv <= 0 then
                        maxLv = math.max(25, lv)
                    end
                    if type(C_MajorFactions.GetCurrentRenownLevel) == "function" then
                        local curLv = AT.SafeNumber(AT.SafeCall(C_MajorFactions.GetCurrentRenownLevel, fid), 0)
                        if curLv > 0 then lv = curLv end
                    end
                    local isMax = lv >= maxLv
                    if type(C_MajorFactions.HasMaximumRenown) == "function" and AT.SafeBool(AT.SafeCall(C_MajorFactions.HasMaximumRenown, fid)) then
                        isMax = true
                        maxLv = math.max(maxLv, lv)
                    end
                    table.insert(list, {
                        id = AT.SafeNumber(fid, 0),
                        name = AT.SafeString(data.name, ""),
                        level = lv,
                        maxLevel = maxLv,
                        isMax = isMax,
                        expansionID = AT.SafeNumber(data.expansionID, 0),
                    })
                end
            end
            table.sort(list, function(a, b)
                if a.expansionID ~= b.expansionID then return a.expansionID > b.expansionID end
                return a.level > b.level
            end)
            while #list > 8 do table.remove(list) end
            lf.renown = list
        end
    end

    -- 1B. Exalted / Maxed Factions Count (L1)
    if C_Reputation and type(C_Reputation.GetNumFactions) == "function" and type(C_Reputation.GetFactionDataByIndex) == "function" then
        local n = AT.SafeNumber(AT.SafeCall(C_Reputation.GetNumFactions), 0)
        local exalted = 0
        for i = 1, math.min(n, 300) do
            local fd = AT.SafeCall(C_Reputation.GetFactionDataByIndex, i)
            if type(fd) == "table" and not AT.SafeBool(fd.isHeader) then
                if AT.SafeNumber(fd.reaction, 0) >= 8 then
                    exalted = exalted + 1
                end
            end
        end
        if exalted > 0 then lf.exaltedCount = exalted end
    end

    -- 1C. Lifetime Official Statistics (L1)
    if type(GetStatistic) == "function" then
        for k, sid in pairs(STAT_IDS) do
            local raw = AT.SafeString(AT.SafeCall(GetStatistic, sid), "")
            local num = tonumber((raw:gsub("[^%d]", "")))
            if num and num > 0 then
                lf.stats[k] = num
            end
        end
    end

    -- 1D. Zero-Lag O(1) Achievements, Titles & Feats of Strength Overview (L1)
    if type(GetTotalAchievementPoints) == "function" then
        ex.totalPoints = AT.SafeNumber(AT.SafeCall(GetTotalAchievementPoints), ex.totalPoints or 0)
    end
    if type(GetNumTitles) == "function" and type(IsTitleKnown) == "function" then
        local nTitles = AT.SafeNumber(AT.SafeCall(GetNumTitles), 0)
        local known = 0
        for ti = 1, math.min(nTitles, 1200) do
            if AT.SafeBool(AT.SafeCall(IsTitleKnown, ti)) == true then
                known = known + 1
            end
        end
        ex.titleCount = known
    end
    if type(GetCategoryNumAchievements) == "function" then
        local featTot, featDone = AT.SafeCall(GetCategoryNumAchievements, 81, true)
        local fCnt = AT.SafeNumber(featDone, AT.SafeNumber(featTot, 0))
        if fCnt > 0 then ex.featCount = fCnt end
    end
    if type(GetCategoryNumAchievements) == "function" then
        local cats = {}
        for _, cat in ipairs(TOP_ACH_CATEGORIES) do
            local total, completed = AT.SafeCall(GetCategoryNumAchievements, cat.id, true)
            total = AT.SafeNumber(total, 0)
            completed = AT.SafeNumber(completed, 0)
            if total > 0 then
                table.insert(cats, {
                    id = cat.id,
                    label = cat.label,
                    done = completed,
                    total = total,
                    pct = math.floor((completed / total) * 100 + 0.5),
                })
            end
        end
        if #cats > 0 then
            ex.categories = cats
        end
    end

    -- 1E. Targeted Deep-Scan ONLY for Exploration (catID = 97 and children)
    Life.ScanExplorationOnly()
    -- Sync Exploration category bar with exact total from children so KPI and bar match 100%
    if (ex.exploreTotal or 0) > 0 then
        for _, cat in ipairs(ex.categories or {}) do
            if cat.id == EXPLORE_ROOT_CAT_ID then
                cat.done = ex.exploreDone
                cat.total = ex.exploreTotal
                cat.pct = math.floor((cat.done / math.max(1, cat.total)) * 100 + 0.5)
                break
            end
        end
    end
    -- 1F. Targeted Query for User-Pinned Achievements
    Life.RefreshPinnedAchievements()
end

function Life.ScanExplorationOnly()
    if not AT.char or type(GetCategoryNumAchievements) ~= "function" or type(GetAchievementInfo) ~= "function" then
        return
    end
    local ex = AT.char.explore
    local catIDs = { EXPLORE_ROOT_CAT_ID }
    if type(GetCategoryList) == "function" and type(GetCategoryInfo) == "function" then
        local allCats = AT.SafeCall(GetCategoryList)
        if type(allCats) == "table" then
            for _, cid in ipairs(allCats) do
                local _, parentID = AT.SafeCall(GetCategoryInfo, cid)
                if AT.SafeNumber(parentID, 0) == EXPLORE_ROOT_CAT_ID then
                    table.insert(catIDs, cid)
                end
            end
        end
    end

    local doneCount, totalCount = 0, 0
    local byName = {}
    for _, cid in ipairs(catIDs) do
        local num = AT.SafeNumber(AT.SafeCall(GetCategoryNumAchievements, cid), 0)
        for idx = 1, math.min(num, 80) do
            local achID, achName, _, completed = AT.SafeCall(GetAchievementInfo, cid, idx)
            achID = AT.SafeNumber(achID, 0)
            achName = AT.SafeString(achName, "")
            local isDone = AT.SafeBool(completed) == true
            if achID > 0 and achName ~= "" then
                totalCount = totalCount + 1
                if isDone then doneCount = doneCount + 1 end

                local critNum = type(GetAchievementNumCriteria) == "function"
                    and AT.SafeNumber(AT.SafeCall(GetAchievementNumCriteria, achID), 0) or 0
                local critDone = 0
                local missing = {}
                if critNum > 0 and type(GetAchievementCriteriaInfo) == "function" then
                    for ci = 1, math.min(critNum, 40) do
                        local cDesc, _, cDone = AT.SafeCall(GetAchievementCriteriaInfo, achID, ci)
                        if AT.SafeBool(cDone) == true then
                            critDone = critDone + 1
                        else
                            local d = AT.SafeString(cDesc, "")
                            if d ~= "" and #missing < 5 then
                                table.insert(missing, d)
                            end
                        end
                    end
                elseif isDone then
                    critNum = 1
                    critDone = 1
                end

                byName[achName] = {
                    id = achID,
                    name = achName,
                    completed = isDone,
                    cur = isDone and math.max(1, critNum) or critDone,
                    max = math.max(1, critNum),
                    missing = missing,
                }
            end
        end
    end

    if totalCount > 0 then
        ex.exploreDone = doneCount
        ex.exploreTotal = totalCount
        ex.exploreByName = byName
    end
end

function Life.PinAchievement(achID)
    if not AT.char then return false end
    achID = AT.SafeNumber(achID, 0)
    if achID <= 0 then return false end
    local pinned = AT.char.explore.pinned
    for _, p in ipairs(pinned) do
        if p.id == achID then return true end
    end
    local _, name, _, completed = AT.SafeCall(GetAchievementInfo, achID)
    name = AT.SafeString(name, "")
    if name == "" then return false end
    table.insert(pinned, 1, {
        id = achID,
        name = name,
        completed = AT.SafeBool(completed) == true,
        cur = 0,
        max = 1,
        pct = AT.SafeBool(completed) and 100 or 0,
    })
    while #pinned > 12 do table.remove(pinned) end
    Life.RefreshPinnedAchievements()
    AT.ScheduleRefresh()
    return true
end

function Life.UnpinAchievement(achID)
    if not AT.char then return end
    local pinned = AT.char.explore.pinned
    for i = #pinned, 1, -1 do
        if pinned[i].id == achID then
            table.remove(pinned, i)
            break
        end
    end
    AT.ScheduleRefresh()
end

function Life.RefreshPinnedAchievements()
    if not AT.char or type(GetAchievementInfo) ~= "function" then return end
    for _, p in ipairs(AT.char.explore.pinned or {}) do
        local _, name, _, completed = AT.SafeCall(GetAchievementInfo, p.id)
        if AT.SafeString(name, "") ~= "" then
            p.name = AT.SafeString(name, p.name)
            p.completed = AT.SafeBool(completed) == true
            local cNum = type(GetAchievementNumCriteria) == "function"
                and AT.SafeNumber(AT.SafeCall(GetAchievementNumCriteria, p.id), 0) or 0
            if cNum == 1 and type(GetAchievementCriteriaInfo) == "function" then
                local _, _, cDone, qty, reqQty = AT.SafeCall(GetAchievementCriteriaInfo, p.id, 1)
                reqQty = math.max(1, AT.SafeNumber(reqQty, 1))
                qty = AT.SafeNumber(qty, AT.SafeBool(cDone) and reqQty or 0)
                p.cur = p.completed and reqQty or qty
                p.max = reqQty
            elseif cNum > 1 and type(GetAchievementCriteriaInfo) == "function" then
                local done = 0
                for ci = 1, math.min(cNum, 60) do
                    local _, _, cDone = AT.SafeCall(GetAchievementCriteriaInfo, p.id, ci)
                    if AT.SafeBool(cDone) == true then done = done + 1 end
                end
                p.cur = p.completed and cNum or done
                p.max = cNum
            else
                p.cur = p.completed and 1 or 0
                p.max = 1
            end
            p.pct = math.min(100, math.floor((p.cur / math.max(1, p.max)) * 100 + 0.5))
        end
    end
end

function Life.GetCurrentZoneExploration(char)
    char = char or AT.char
    if not char or not char.explore or not char.explore.exploreByName then return nil end
    local zone = AT.SafeString(AT.SafeCall(GetRealZoneText), "")
    if zone == "" then return nil end
    for achName, info in pairs(char.explore.exploreByName) do
        if achName:find(zone, 1, true) then
            return {
                zone = zone,
                achName = achName,
                completed = info.completed,
                cur = info.cur,
                max = info.max,
                pct = math.floor((info.cur / math.max(1, info.max)) * 100 + 0.5),
                missing = info.missing or {},
            }
        end
    end
    return nil
end

function Life.OnAchievementEarned(achID)
    if not AT.char then return end
    achID = AT.SafeNumber(achID, 0)
    if achID <= 0 then return end
    local _, name = AT.SafeCall(GetAchievementInfo, achID)
    name = AT.SafeString(name, "")
    if name == "" then return end

    -- Check if it's an exploration or pinned achievement
    local isTracked = false
    for _, p in ipairs(AT.char.explore.pinned or {}) do
        if p.id == achID then isTracked = true; break end
    end
    if not isTracked and AT.char.explore.exploreByName[name] then
        isTracked = true
    end
    if isTracked then
        local photo = AT.TryAutoScreenshot("autoShotExplore")
        AT.AddTimeline("explore", "◎ 达成追踪成就：" .. name, AT.SafeString(AT.SafeCall(GetRealZoneText), ""), photo)
        table.insert(AT.char.explore.recentUnlocks, 1, { ts = AT.Now(), date = AT.DateKey(), name = name })
        while #AT.char.explore.recentUnlocks > 20 do table.remove(AT.char.explore.recentUnlocks) end
        if AT.HUD and AT.HUD.ShowBanner then
            AT.HUD.ShowBanner("◎ 成就达成：" .. name, "已自动记录至探索与高光时间轴", "teal")
        end
    end
    Life.RefreshL1()
    AT.ScheduleRefresh()
end

-- ============================================================================
-- 2. L2 Periodic Heartbeat (30s Ticker): Wilderness Zones, 24h Heatmap, War Mode
-- ============================================================================

function Life.OnHeartbeat(intervalSec)
    if not AT.char then return end
    intervalSec = intervalSec or 30
    local lf = AT.char.life

    -- 24h Activity Heatmap (0..23 using WoW realm/local clock cleanly)
    local hour = nil
    if type(GetGameTime) == "function" then
        local h = AT.SafeCall(GetGameTime)
        if type(h) == "number" and h >= 0 and h <= 23 then
            hour = math.floor(h)
        end
    end
    if hour == nil then
        hour = tonumber(date("%H")) or 0
    end
    lf.hourly[hour] = (lf.hourly[hour] or 0) + intervalSec

    -- Wilderness Zone Footprint (strictly excludes Capital Cities & instances)
    local _, instType = AT.SafeCall(GetInstanceInfo)
    instType = AT.SafeString(instType, "none")
    if instType == "none" then
        local mapID = C_Map and C_Map.GetBestMapForUnit and AT.SafeNumber(AT.SafeCall(C_Map.GetBestMapForUnit, "player"), 0) or 0
        if not AT.IsCapitalMap(mapID) then
            local zone = AT.SafeString(AT.SafeCall(GetRealZoneText), "")
            if zone ~= "" then
                lf.zones[zone] = (lf.zones[zone] or 0) + intervalSec
            end
        end
        -- Lightweight War Mode outdoor active time (zero CLEU)
        if AT.GetSetting("warModeLightTrack") and C_PvP and type(C_PvP.IsWarModeDesired) == "function" then
            if AT.SafeBool(AT.SafeCall(C_PvP.IsWarModeDesired)) == true then
                lf.warModeSeconds = (lf.warModeSeconds or 0) + intervalSec
            end
        end
    end
end

function Life.OnPlayedTime(totalSec, levelSec)
    if not AT.char then return end
    AT.char.meta.playedTotal = AT.SafeNumber(totalSec, AT.char.meta.playedTotal or 0)
    AT.char.meta.playedLevel = AT.SafeNumber(levelSec, AT.char.meta.playedLevel or 0)
    AT.char.meta.playedUpdatedAt = AT.Now()
    AT.ScheduleRefresh()
end

function Life.GetLivePlayedSeconds(char)
    char = char or AT.char
    if not char or not char.meta then return 0, 0 end
    local baseTotal = char.meta.playedTotal or 0
    local baseLevel = char.meta.playedLevel or 0
    if char.charKey == AT.charKey and (char.meta.playedUpdatedAt or 0) > 0 then
        local elapsed = math.max(0, AT.Now() - char.meta.playedUpdatedAt)
        return baseTotal + elapsed, baseLevel + elapsed
    end
    return baseTotal, baseLevel
end

-- ============================================================================
-- 3. L3 Deterministic Analytics: Archetype DNA, Top Zones, Peak Activity Window
-- ============================================================================

function Life.GetTopZones(char, limit)
    char = char or AT.char
    limit = limit or 5
    local list = {}
    for z, sec in pairs((char and char.life and char.life.zones) or {}) do
        if sec > 0 then
            table.insert(list, { name = z, sec = sec })
        end
    end
    table.sort(list, function(a, b) return a.sec > b.sec end)
    while #list > limit do table.remove(list) end
    return list
end

-- L3 Algorithm: 12 x 2-hour buckets + Peak Activity Window
function Life.GetHourlyHeatmap(char)
    char = char or AT.char
    local hourly = (char and char.life and char.life.hourly) or {}
    local buckets = {}
    local totalSec, maxSec, peakIdx = 0, 0, 11
    for i = 0, 11 do
        local sec = (hourly[i * 2] or 0) + (hourly[i * 2 + 1] or 0)
        totalSec = totalSec + sec
        if sec > maxSec then
            maxSec = sec
            peakIdx = i + 1
        end
        buckets[i + 1] = {
            hourStart = i * 2,
            label = string.format("%02dh", i * 2),
            sec = sec,
        }
    end
    for _, b in ipairs(buckets) do
        local frac = maxSec > 0 and (b.sec / maxSec) or 0
        if frac >= 0.75 then b.level = 3
        elseif frac >= 0.40 then b.level = 2
        elseif frac > 0.05 then b.level = 1
        else b.level = 0 end
    end
    local peakBucket = buckets[peakIdx]
    local peakLabel = totalSec > 0
        and string.format("%02d:00-%02d:00", peakBucket.hourStart, (peakBucket.hourStart + 2) % 24)
        or "统计中"
    local persona = "全天候旅人"
    if totalSec <= 0 then
        persona = "在线积累中"
    elseif peakBucket.hourStart >= 20 then
        persona = "夜航旅人"
    elseif peakBucket.hourStart < 6 then
        persona = "凌晨守夜人"
    elseif peakBucket.hourStart < 12 then
        persona = "晨光早鸟"
    elseif peakBucket.hourStart < 18 then
        persona = "午后漫游者"
    else
        persona = "晚间冲层党"
    end
    local sharePct = totalSec > 0 and math.floor((maxSec / totalSec) * 100 + 0.5) or 0
    return buckets, peakLabel, persona, sharePct
end

-- L3 Algorithm: Deterministic Weighted Player Archetype DNA (over L1 + L2)
function Life.GetPlayerArchetype(char)
    char = char or AT.char
    if not char then return L["艾泽拉斯新旅人"], "" end

    local mplusScore = (char.season and char.season.score) or 0
    local timedRate = ((char.season and char.season.runsTotal or 0) > 0)
        and ((char.season.runsTimed or 0) / char.season.runsTotal) or 0
    local raidKills = 0
    for _, r in ipairs((char.season and char.season.raidLockouts) or {}) do
        raidKills = raidKills + (r.killed or 0)
    end
    local delveCount = (char.season and char.season.delves and char.season.delves.completedSinceInstall) or 0
    local pvpBest = AT.Season and AT.Season.GetHighestPvPRating(char) or 0
    local mounts = (char.collections and char.collections.mounts) or 0
    local explorePct = ((char.explore and char.explore.exploreTotal or 0) > 0)
        and ((char.explore.exploreDone or 0) / char.explore.exploreTotal * 100) or 0
    local perksPts = (char.vault and char.vault.perks and char.vault.perks.points) or 0
    local gold = (char.gold and char.gold.current) or 0
    local grudgeRuns = (AT.root and AT.root.grudge and AT.root.grudge.totalRuns) or 0

    local scores = {
        { tag = L["大秘境稳健车头"], score = (mplusScore / 30) + (timedRate * 25) },
        { tag = L["团本开荒铁人"], score = raidKills * 9 },
        { tag = L["独行地下堡旅人"], score = delveCount * 3.5 + ((char.season.delves.companionLevel or 0) * 0.8) },
        { tag = L["竞技场决斗家"], score = pvpBest / 22 },
        { tag = L["坐骑执念收藏家"], score = (mounts / 6) + (grudgeRuns * 0.6) },
        { tag = L["艾泽全图漫游者"], score = explorePct * 0.9 },
        { tag = L["商栈满勤达人"], score = perksPts / 15 },
        { tag = L["艾泽财富地精"], score = math.min(95, (gold / 10000) / 15000) },
    }
    table.sort(scores, function(a, b) return a.score > b.score end)

    local primary = (scores[1] and scores[1].score >= 15) and scores[1].tag or L["艾泽拉斯新旅人"]
    local secondary = (scores[2] and scores[2].score >= 20) and scores[2].tag or ""
    if secondary ~= "" then
        return primary .. " · " .. secondary, primary
    end
    return primary, primary
end

-- ============================================================================
-- 4. Lazy On-Demand Drilldown Queries: Near-Complete Achievements, Exploration Radar,
--    Achievement Criteria Details, Renown Upcoming Rewards & Full Timeline Filter
-- ============================================================================

local nearAchCache = {}
local lifetimeStatsCache = nil
local honorWallCache = nil

function Life.InvalidateAchievementCache()
    nearAchCache = {}
    lifetimeStatsCache = nil
    honorWallCache = nil
end

function Life.GetAchievementDetails(achID)
    achID = AT.SafeNumber(achID, 0)
    if achID <= 0 or type(GetAchievementInfo) ~= "function" then return nil end
    local id, name, points, completed, month, day, year, desc, _, icon = AT.SafeCall(GetAchievementInfo, achID)
    name = AT.SafeString(name, "")
    if name == "" then return nil end
    local isDone = AT.SafeBool(completed) == true
    local cNum = type(GetAchievementNumCriteria) == "function"
        and AT.SafeNumber(AT.SafeCall(GetAchievementNumCriteria, achID), 0) or 0
    local criteria = {}
    local cur, max = 0, 1
    if cNum == 1 and type(GetAchievementCriteriaInfo) == "function" then
        local cDesc, _, cDone, qty, reqQty = AT.SafeCall(GetAchievementCriteriaInfo, achID, 1)
        reqQty = math.max(1, AT.SafeNumber(reqQty, 1))
        qty = AT.SafeNumber(qty, AT.SafeBool(cDone) and reqQty or 0)
        cur = isDone and reqQty or qty
        max = reqQty
        table.insert(criteria, {
            desc = AT.SafeString(cDesc, name),
            done = isDone or AT.SafeBool(cDone) == true,
            qty = cur,
            reqQty = max,
        })
    elseif cNum > 1 and type(GetAchievementCriteriaInfo) == "function" then
        max = cNum
        for ci = 1, math.min(cNum, 40) do
            local cDesc, _, cDone, qty, reqQty = AT.SafeCall(GetAchievementCriteriaInfo, achID, ci)
            local ok = isDone or AT.SafeBool(cDone) == true
            if ok then cur = cur + 1 end
            local d = AT.SafeString(cDesc, "")
            if d ~= "" then
                table.insert(criteria, {
                    desc = d,
                    done = ok,
                    qty = AT.SafeNumber(qty, ok and 1 or 0),
                    reqQty = math.max(1, AT.SafeNumber(reqQty, 1)),
                })
            end
        end
        table.sort(criteria, function(a, b)
            if a.done ~= b.done then return not a.done end -- missing FIRST!
            return (a.desc or "") < (b.desc or "")
        end)
    else
        cur = isDone and 1 or 0
        max = 1
    end
    local link = type(GetAchievementLink) == "function" and AT.SafeString(AT.SafeCall(GetAchievementLink, achID), "") or ""
    return {
        id = AT.SafeNumber(id, achID),
        name = name,
        icon = icon or 236681,
        points = AT.SafeNumber(points, 0),
        completed = isDone,
        desc = AT.SafeString(desc, ""),
        cur = cur,
        max = math.max(1, max),
        pct = math.min(100, math.floor((cur / math.max(1, max)) * 100 + 0.5)),
        criteria = criteria,
        link = link,
        dateStr = isDone and string.format("%04d-%02d-%02d", AT.SafeNumber(year, 0) + 2000, AT.SafeNumber(month, 1), AT.SafeNumber(day, 1)) or "",
    }
end

function Life.GetNearCompleteExplorationMaps(char, maxMissing)
    char = char or AT.char
    maxMissing = maxMissing or 99
    local out = {}
    for _, info in pairs((char and char.explore and char.explore.exploreByName) or {}) do
        if not info.completed and (info.max or 0) > 1 then
            local miss = math.max(0, (info.max or 1) - (info.cur or 0))
            if miss >= 1 and miss <= maxMissing then
                local pct = math.floor(((info.cur or 0) / math.max(1, info.max or 1)) * 100 + 0.5)
                local icon = 236681
                if info.id and info.id > 0 and type(GetAchievementInfo) == "function" then
                    local _, _, _, _, _, _, _, _, _, ic = AT.SafeCall(GetAchievementInfo, info.id)
                    if ic and ic ~= 0 then icon = ic end
                end
                table.insert(out, {
                    id = info.id,
                    name = info.name,
                    icon = icon,
                    catLabel = "探索",
                    cur = info.cur or 0,
                    max = info.max or 1,
                    missing = miss,
                    pct = pct,
                    missingList = info.missing or {},
                })
            end
        end
    end
    table.sort(out, function(a, b)
        if a.missing ~= b.missing then return a.missing < b.missing end
        return a.pct > b.pct
    end)
    return out
end

-- On-demand lazy scan of uncompleted achievements with progress >= minPct (NEVER runs on login!)
function Life.GetNearCompleteAchievements(catIDFilter, minPct)
    minPct = minPct or 60
    local cacheKey = tostring(catIDFilter or "all") .. ":" .. tostring(minPct)
    if nearAchCache[cacheKey] then return nearAchCache[cacheKey] end

    local out = {}
    local seen = {}
    if type(GetCategoryNumAchievements) ~= "function" or type(GetAchievementInfo) ~= "function" then
        return out
    end

    local targetCats = {}
    if catIDFilter and catIDFilter > 0 then
        table.insert(targetCats, { id = catIDFilter, label = "" })
        if type(GetCategoryList) == "function" and type(GetCategoryInfo) == "function" then
            local allC = AT.SafeCall(GetCategoryList)
            if type(allC) == "table" then
                for _, cid in ipairs(allC) do
                    local cName, parentID = AT.SafeCall(GetCategoryInfo, cid)
                    if AT.SafeNumber(parentID, 0) == catIDFilter then
                        table.insert(targetCats, { id = cid, label = AT.SafeString(cName, "") })
                    end
                end
            end
        end
    else
        local topLabels = {}
        for _, tc in ipairs(TOP_ACH_CATEGORIES) do
            table.insert(targetCats, { id = tc.id, label = tc.label })
            topLabels[tc.id] = tc.label
        end
        if type(GetCategoryList) == "function" and type(GetCategoryInfo) == "function" then
            local allC = AT.SafeCall(GetCategoryList)
            if type(allC) == "table" then
                for _, cid in ipairs(allC) do
                    local _, parentID = AT.SafeCall(GetCategoryInfo, cid)
                    local pid = AT.SafeNumber(parentID, 0)
                    if topLabels[pid] then
                        table.insert(targetCats, { id = cid, label = topLabels[pid] })
                    end
                end
            end
        end
    end

    local scannedTotal = 0
    for _, cat in ipairs(targetCats) do
        if scannedTotal >= 1200 then break end
        local num = AT.SafeNumber(AT.SafeCall(GetCategoryNumAchievements, cat.id), 0)
        for idx = 1, math.min(num, 45) do
            scannedTotal = scannedTotal + 1
            if scannedTotal > 1200 then break end
            local achID, achName, pts, completed, _, _, _, _, _, achIcon = AT.SafeCall(GetAchievementInfo, cat.id, idx)
            achID = AT.SafeNumber(achID, 0)
            if achID > 0 and not seen[achID] and not AT.SafeBool(completed) then
                seen[achID] = true
                local cNum = type(GetAchievementNumCriteria) == "function"
                    and AT.SafeNumber(AT.SafeCall(GetAchievementNumCriteria, achID), 0) or 0
                local cur, max = 0, 0
                if cNum == 1 and type(GetAchievementCriteriaInfo) == "function" then
                    local _, _, cDone, qty, reqQty = AT.SafeCall(GetAchievementCriteriaInfo, achID, 1)
                    reqQty = AT.SafeNumber(reqQty, 0)
                    qty = AT.SafeNumber(qty, 0)
                    if reqQty > 1 and not AT.SafeBool(cDone) then
                        cur, max = qty, reqQty
                    end
                elseif cNum > 1 and type(GetAchievementCriteriaInfo) == "function" then
                    max = cNum
                    for ci = 1, math.min(cNum, 30) do
                        local _, _, cDone = AT.SafeCall(GetAchievementCriteriaInfo, achID, ci)
                        if AT.SafeBool(cDone) == true then cur = cur + 1 end
                    end
                end
                if max > 1 and cur > 0 and cur < max then
                    local pct = math.floor((cur / max) * 100 + 0.5)
                    if pct >= minPct then
                        table.insert(out, {
                            id = achID,
                            name = AT.SafeString(achName, ""),
                            icon = achIcon or 236681,
                            points = AT.SafeNumber(pts, 0),
                            catLabel = cat.label ~= "" and cat.label or "成就",
                            cur = cur,
                            max = max,
                            pct = pct,
                        })
                    end
                end
            end
        end
    end

    table.sort(out, function(a, b)
        if a.pct ~= b.pct then return a.pct > b.pct end
        return (a.max - a.cur) < (b.max - b.cur)
    end)
    while #out > 40 do table.remove(out) end
    nearAchCache[cacheKey] = out
    return out
end

-- Renown Upcoming Rewards via C_MajorFactions.GetRenownRewardsForLevel (with icons & descriptions)
function Life.GetRenownUpcomingRewards(factionID, currentLevel, maxLevel)
    local out = {}
    if not C_MajorFactions or type(C_MajorFactions.GetRenownRewardsForLevel) ~= "function" then
        return out
    end
    local startLv = math.max(1, (currentLevel or 0) + 1)
    local endLv = math.min(maxLevel or 25, startLv + 5)
    for lv = startLv, endLv do
        local rewards = AT.SafeCall(C_MajorFactions.GetRenownRewardsForLevel, factionID, lv)
        if type(rewards) == "table" then
            local names = {}
            local descs = {}
            local firstIcon = 0
            for _, rw in ipairs(rewards) do
                if type(rw) == "table" then
                    local nm = AT.SafeString(rw.name, "")
                    if nm ~= "" then table.insert(names, nm) end
                    local ds = AT.SafeString(rw.description, "")
                    if ds ~= "" then table.insert(descs, ds) end
                    if firstIcon == 0 and rw.icon and rw.icon ~= 0 then
                        firstIcon = rw.icon
                    end
                end
            end
            table.insert(out, {
                level = lv,
                icon = firstIcon ~= 0 and firstIcon or 236681,
                summary = #names > 0 and table.concat(names, " · ") or ("名望 " .. lv .. " 级解锁奖励"),
                desc = table.concat(descs, "\n"),
            })
        end
    end
    return out
end

function Life.LinkAchievement(achID)
    if type(GetAchievementLink) == "function" and type(ChatEdit_InsertLink) == "function" then
        local link = AT.SafeString(AT.SafeCall(GetAchievementLink, achID), "")
        if link ~= "" then pcall(ChatEdit_InsertLink, link) end
    end
end

function Life.OpenAchievementInUI(achID)
    if not achID or achID <= 0 then return false end
    if type(OpenAchievementFrameToAchievement) ~= "function" and C_AddOns and type(C_AddOns.LoadAddOn) == "function" then
        pcall(C_AddOns.LoadAddOn, "Blizzard_AchievementUI")
    end
    if type(OpenAchievementFrameToAchievement) == "function" then
        pcall(OpenAchievementFrameToAchievement, achID)
        return true
    end
    return false
end

-- ============================================================================
-- 5. Day-1 Blizzard Historical Treasure Engines (Zero Guesswork, Zero Fabrication)
--   A. Lifetime Wealth, Deaths, Combat/BG & World Fun Stats (GetStatisticsCategoryList)
--   B. Honor Wall: AOTC / CE / KSM / Feats of Strength (cat 81) / Legacy (cat 15234)
--   C. Earned Titles Closet (GetNumTitles / IsTitleKnown / SetCurrentTitle)
-- ============================================================================

function Life.GetLifetimeChronicleStats(force)
    if lifetimeStatsCache and not force then return lifetimeStatsCache end
    local out = {
        wealth = {},
        deaths = {},
        combat = {},
        world = {},
        peakGold = nil,
        lootedGold = nil,
        totalEntries = 0,
    }
    if type(GetStatisticsCategoryList) ~= "function" or type(GetCategoryInfo) ~= "function"
        or type(GetCategoryNumAchievements) ~= "function" or type(GetAchievementInfo) ~= "function"
        or type(GetStatistic) ~= "function" then
        lifetimeStatsCache = out
        return out
    end

    local allCats = AT.SafeCall(GetStatisticsCategoryList)
    if type(allCats) ~= "table" then
        lifetimeStatsCache = out
        return out
    end

    -- Build parent map so nested subcategories classify accurately
    local catMeta = {}
    for _, cid in ipairs(allCats) do
        local cName, parentID = AT.SafeCall(GetCategoryInfo, cid)
        catMeta[cid] = { name = AT.SafeString(cName, ""), parentID = AT.SafeNumber(parentID, -1) }
    end

    local function ClassifyCategory(cid)
        local m = catMeta[cid]
        if not m then return nil end
        local cn = m.name
        local pid = m.parentID
        local pName = (catMeta[pid] and catMeta[pid].name) or ""
        local both = cn .. " " .. pName

        -- Skip individual expansion raid boss kill lists here (those are used by Grudge boss sync)
        if cid == 14807 or pid == 14807 then
            return nil
        end
        if cid == 140 or both:find("财富", 1, true) or both:find("Wealth", 1, true) then
            return "wealth"
        end
        if cid == 122 or pid == 122 or both:find("死亡", 1, true) or both:find("Death", 1, true) then
            return "deaths"
        end
        if cid == 141 or cid == 128 or cid == 21 or pid == 21
            or both:find("战斗", 1, true) or both:find("击杀", 1, true)
            or both:find("战场", 1, true) or both:find("玩家对战", 1, true) or both:find("竞技场", 1, true)
            or both:find("Combat", 1, true) or both:find("Kills", 1, true) or both:find("Battleground", 1, true) or both:find("Player vs", 1, true) then
            return "combat"
        end
        if cid == 130 or cid == 131 or cid == 132 or cid == 133 or cid == 134 or pid == 130
            or both:find("任务", 1, true) or both:find("旅行", 1, true) or both:find("社交", 1, true) or both:find("角色", 1, true)
            or both:find("Quest", 1, true) or both:find("Travel", 1, true) or both:find("Social", 1, true) or both:find("Character", 1, true) then
            return "world"
        end
        return nil
    end

    local seen = {}
    for _, cid in ipairs(allCats) do
        local bucket = ClassifyCategory(cid)
        if bucket then
            local catLabel = (catMeta[cid] and catMeta[cid].name) or ""
            local num = AT.SafeNumber(AT.SafeCall(GetCategoryNumAchievements, cid), 0)
            for idx = 1, math.min(num, 120) do
                local sid, sName = AT.SafeCall(GetAchievementInfo, cid, idx)
                sid = AT.SafeNumber(sid, 0)
                sName = AT.SafeString(sName, "")
                if sid > 0 and not seen[sid] and sName ~= "" then
                    seen[sid] = true
                    local raw = AT.SafeString(AT.SafeCall(GetStatistic, sid), "")
                    local parsed = AT.ParseBlizzardStatValue(raw)
                    if parsed then
                        local item = {
                            id = sid,
                            name = sName,
                            catLabel = catLabel,
                            kind = parsed.kind,
                            value = parsed.value,
                            display = parsed.display,
                        }
                        table.insert(out[bucket], item)
                        out.totalEntries = out.totalEntries + 1

                        if bucket == "wealth" and parsed.kind == "gold" then
                            if sName:find("最多", 1, true) or sName:find("最高", 1, true) or sName:find("Most gold", 1, true) then
                                out.peakGold = item
                            elseif sName:find("拾取", 1, true) or sName:find("looted", 1, true) or sName:find("Looted", 1, true) then
                                out.lootedGold = item
                            end
                        end
                    end
                end
            end
        end
    end

    local function SortBucket(list)
        table.sort(list, function(a, b)
            if a.value ~= b.value then return (a.value or 0) > (b.value or 0) end
            return (a.name or "") < (b.name or "")
        end)
    end
    SortBucket(out.wealth)
    SortBucket(out.deaths)
    SortBucket(out.combat)
    SortBucket(out.world)

    lifetimeStatsCache = out
    return out
end

-- Honor Wall: AOTC / Cutting Edge / Keystone Master / Feats of Strength (81) / Legacy (15234)
local SEASONAL_HONOR_KEYWORDS = {
    "引领潮流", "千钧一发", "钥石大师", "钥石英雄", "钥石传奇", "角斗士", "斗士",
    "Ahead of the Curve", "Cutting Edge", "Keystone Master", "Keystone Hero", "Keystone Legend", "Gladiator",
}

local function IsSeasonalHonorName(name)
    if not name or name == "" then return false end
    for _, kw in ipairs(SEASONAL_HONOR_KEYWORDS) do
        if name:find(kw, 1, true) then return true end
    end
    return false
end

function Life.GetHonorWall(force)
    if honorWallCache and not force then return honorWallCache end
    local out = {
        seasonal = {},
        feats = {},
        legacy = {},
    }
    if type(GetCategoryList) ~= "function" or type(GetCategoryInfo) ~= "function"
        or type(GetCategoryNumAchievements) ~= "function" or type(GetAchievementInfo) ~= "function" then
        honorWallCache = out
        return out
    end

    local allCats = AT.SafeCall(GetCategoryList)
    if type(allCats) ~= "table" then
        honorWallCache = out
        return out
    end

    local parentOf = {}
    local nameOf = {}
    for _, cid in ipairs(allCats) do
        local cName, pid = AT.SafeCall(GetCategoryInfo, cid)
        parentOf[cid] = AT.SafeNumber(pid, -1)
        nameOf[cid] = AT.SafeString(cName, "")
    end

    local function IsDescendantOf(cid, rootID)
        local cur = cid
        for _ = 1, 5 do
            if cur == rootID then return true end
            cur = parentOf[cur]
            if not cur or cur <= 0 then return false end
        end
        return false
    end

    local featCats, legacyCats = { 81 }, { 15234 }
    local seenCat = { [81] = true, [15234] = true }
    for _, cid in ipairs(allCats) do
        if not seenCat[cid] then
            if IsDescendantOf(cid, 81) then
                table.insert(featCats, cid)
                seenCat[cid] = true
            elseif IsDescendantOf(cid, 15234) then
                table.insert(legacyCats, cid)
                seenCat[cid] = true
            end
        end
    end

    local seenAch = {}
    local function ScanCats(cats, targetBucket)
        for _, cid in ipairs(cats) do
            local cLabel = nameOf[cid] or ""
            local num = AT.SafeNumber(AT.SafeCall(GetCategoryNumAchievements, cid), 0)
            for idx = 1, math.min(num, 250) do
                local id, name, pts, completed, month, day, year, desc, _, icon = AT.SafeCall(GetAchievementInfo, cid, idx)
                id = AT.SafeNumber(id, 0)
                if id > 0 and not seenAch[id] and AT.SafeBool(completed) == true then
                    seenAch[id] = true
                    name = AT.SafeString(name, "")
                    local y = AT.SafeNumber(year, 0)
                    local m = AT.SafeNumber(month, 1)
                    local d = AT.SafeNumber(day, 1)
                    local fullYear = (y > 0 and y < 100) and (2000 + y) or y
                    local rec = {
                        id = id,
                        name = name,
                        icon = icon or 236681,
                        points = AT.SafeNumber(pts, 0),
                        desc = AT.SafeString(desc, ""),
                        catLabel = cLabel,
                        dateStr = fullYear > 0 and string.format("%04d-%02d-%02d", fullYear, m, d) or "",
                        sortDate = fullYear * 10000 + m * 100 + d,
                    }
                    table.insert(out[targetBucket], rec)
                    if IsSeasonalHonorName(name) then
                        table.insert(out.seasonal, rec)
                    end
                end
            end
        end
    end

    ScanCats(featCats, "feats")
    ScanCats(legacyCats, "legacy")

    local function SortNewest(list)
        table.sort(list, function(a, b)
            if a.sortDate ~= b.sortDate then return a.sortDate > b.sortDate end
            return (a.name or "") < (b.name or "")
        end)
    end
    SortNewest(out.seasonal)
    SortNewest(out.feats)
    SortNewest(out.legacy)

    honorWallCache = out
    return out
end

-- Earned Titles Closet (GetNumTitles / IsTitleKnown / GetTitleName / SetCurrentTitle)
function Life.GetEarnedTitles()
    local out = { items = {}, total = 0, currentTitleID = 0 }
    if type(GetNumTitles) ~= "function" or type(IsTitleKnown) ~= "function" or type(GetTitleName) ~= "function" then
        return out
    end
    local curID = type(GetCurrentTitle) == "function" and AT.SafeNumber(AT.SafeCall(GetCurrentTitle), 0) or 0
    out.currentTitleID = curID
    local n = AT.SafeNumber(AT.SafeCall(GetNumTitles), 0)
    local pName = (AT.char and AT.char.meta and AT.char.meta.name) or "玩家"
    for ti = 1, math.min(n, 1200) do
        if AT.SafeBool(AT.SafeCall(IsTitleKnown, ti)) == true then
            local raw = AT.SafeString(AT.SafeCall(GetTitleName, ti), "")
            local clean = raw:gsub("^%s+", ""):gsub("%s+$", "")
            if clean ~= "" then
                local preview = clean:find("%%s") and clean:gsub("%%s", pName) or (clean .. " " .. pName)
                table.insert(out.items, {
                    id = ti,
                    name = clean,
                    preview = preview,
                    active = (ti == curID),
                })
            end
        end
    end
    table.sort(out.items, function(a, b)
        if a.active ~= b.active then return a.active end
        return (a.name or "") < (b.name or "")
    end)
    out.total = #out.items
    return out
end

function Life.EquipTitle(titleID)
    if type(SetCurrentTitle) == "function" then
        pcall(SetCurrentTitle, AT.SafeNumber(titleID, 0))
        AT.ScheduleRefresh()
        return true
    end
    return false
end
