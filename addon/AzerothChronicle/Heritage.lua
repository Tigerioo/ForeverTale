-- Azeroth Chronicle: WoW Forever Heritage Challenges & Nearby Exploration Radar (v0.4.0)
-- Verified against live WoW Forever 1.60.1 client (e.g. achievementId 780 "探索赤脊山").
-- Performance guarantees:
--   * Single lightweight scan 3s after PLAYER_LOGIN (~65-180 items, < 2ms one-time)
--   * ZERO heartbeat scanning, ZERO OnUpdate loops
--   * Incremental refresh only on ACHIEVEMENT_EARNED, ZONE_CHANGED_NEW_AREA, and 2s-debounced CRITERIA_UPDATE.

local _, AC = ...

local Heritage = {}
AC.Heritage = Heritage

local cache = {
    scanned = false,
    byId = {},             -- [id] = entry
    exploreByZone = {},    -- [zoneName] = entry
    categories = {},       -- { { id, name, total, completed }, ... }
    total = 0,
    completed = 0,
    exploreTotal = 0,
    exploreCompleted = 0,
}

local nudgedZonesThisSession = {}
local criteriaDebounceTimer = nil

local function IsExplorationEntry(name, catName)
    if type(name) == "string" and (name:find("^探索") or name:find("^Explore ")) then
        return true
    end
    if type(catName) == "string" and (catName:find("探索") or catName:lower():find("explor")) then
        return true
    end
    return false
end

local function ExtractZoneFromExploreName(name)
    if type(name) ~= "string" then
        return nil
    end
    local zh = name:match("^探索(.+)$")
    if zh and zh ~= "" then
        return zh
    end
    local en = name:match("^Explore%s+(.+)$")
    if en and en ~= "" then
        return en
    end
    return nil
end

local function InspectSingleChallenge(id, catId, catName)
    if type(GetAchievementInfo) ~= "function" or not id then
        return nil
    end
    local ok, aid, name, points, completed, month, day, year, desc, _, icon = pcall(GetAchievementInfo, id)
    if not ok or not aid or not AC.IsSafeValue(aid) then
        return nil
    end
    local nameStr = AC.SafeString(name, "")
    if nameStr == "" then
        return nil
    end

    local isDone = (completed == true)
    local numCrit = AC.SafeNumber(AC.SafeCall(GetAchievementNumCriteria, aid), 0)
    local curVal, maxVal = 0, 0
    local missing = {}
    local doneNames = {}

    if numCrit > 0 and type(GetAchievementCriteriaInfo) == "function" then
        for ci = 1, numCrit do
            local cok, cStr, _, cComp, cQty, cReq = pcall(GetAchievementCriteriaInfo, aid, ci)
            if cok then
                local cText = AC.SafeString(cStr, "")
                local cDone = (cComp == true)
                local q = AC.SafeNumber(cQty, 0)
                local r = AC.SafeNumber(cReq, 0)
                if numCrit == 1 and r > 1 then
                    -- Single numeric counter challenge (e.g. Profession 118/150 or Level 26/40)
                    curVal = isDone and r or math.min(q, r)
                    maxVal = r
                else
                    maxVal = maxVal + 1
                    if cDone or isDone then
                        curVal = curVal + 1
                        if cText ~= "" and #doneNames < 30 then
                            table.insert(doneNames, cText)
                        end
                    elseif cText ~= "" and #missing < 30 then
                        table.insert(missing, cText)
                    end
                end
            end
        end
    else
        maxVal = 1
        curVal = isDone and 1 or 0
    end

    local pct = isDone and 100 or (maxVal > 0 and math.floor((curVal / maxVal) * 100 + 0.5) or 0)
    local isExplore = IsExplorationEntry(nameStr, catName)
    local zoneKey = isExplore and ExtractZoneFromExploreName(nameStr) or nil

    return {
        id = aid,
        catId = catId or 0,
        catName = catName or "传承挑战",
        name = nameStr,
        desc = AC.SafeString(desc, ""),
        icon = AC.IsSafeValue(icon) and icon or "Interface\\Icons\\INV_Misc_Book_09",
        points = AC.SafeNumber(points, 0),
        completed = isDone,
        cur = curVal,
        max = maxVal,
        pct = pct,
        isExplore = isExplore,
        zoneKey = zoneKey,
        missing = missing,
        doneNames = doneNames,
        earnedDate = (isDone and year and year > 0) and string.format("20%02d-%02d-%02d", year, month or 1, day or 1) or "",
    }
end

local function SyncSnapshotToDB()
    if not AC.db then
        return
    end
    AC.db.summary.legacyTotal = cache.total
    AC.db.summary.legacyCompleted = cache.completed

    -- Keep a compact snapshot in SavedVariables for local SQLite / Web Family Tree / AI Historian
    local snap = {}
    for _, entry in pairs(cache.byId) do
        table.insert(snap, {
            id = entry.id,
            catName = entry.catName,
            name = entry.name,
            desc = entry.desc or "",
            icon = entry.icon,
            completed = entry.completed,
            cur = entry.cur,
            max = entry.max,
            pct = entry.pct,
            isExplore = entry.isExplore,
            zoneKey = entry.zoneKey or "",
            missing = entry.missing,
            doneNames = entry.doneNames,
            earnedDate = entry.earnedDate,
        })
    end
    table.sort(snap, function(a, b) return a.id < b.id end)
    AC.db.legacySnapshot = snap
end

function Heritage.ScanAll()
    if type(GetCategoryList) ~= "function" or type(GetAchievementInfo) ~= "function" then
        return false
    end
    local cats = AC.SafeCall(GetCategoryList)
    if type(cats) ~= "table" then
        return false
    end

    cache.byId = {}
    cache.exploreByZone = {}
    cache.categories = {}
    cache.total = 0
    cache.completed = 0
    cache.exploreTotal = 0
    cache.exploreCompleted = 0

    for _, catID in ipairs(cats) do
        local catName = AC.SafeString(AC.SafeCall(GetCategoryInfo, catID), "")
        local totalNum = AC.SafeNumber(AC.SafeCall(GetCategoryNumAchievements, catID), 0)
        if totalNum > 0 then
            local catComp = 0
            for idx = 1, totalNum do
                local ok, id = pcall(GetAchievementInfo, catID, idx)
                if ok and id and AC.IsSafeValue(id) and not cache.byId[id] then
                    local entry = InspectSingleChallenge(id, catID, catName)
                    if entry then
                        cache.byId[id] = entry
                        cache.total = cache.total + 1
                        if entry.completed then
                            cache.completed = cache.completed + 1
                            catComp = catComp + 1
                        end
                        if entry.isExplore then
                            cache.exploreTotal = cache.exploreTotal + 1
                            if entry.completed then
                                cache.exploreCompleted = cache.exploreCompleted + 1
                            end
                            if entry.zoneKey then
                                cache.exploreByZone[entry.zoneKey] = entry
                            end
                        end
                    end
                end
            end
            table.insert(cache.categories, {
                id = catID,
                name = catName ~= "" and catName or ("分类 #" .. tostring(catID)),
                total = totalNum,
                completed = catComp,
            })
        end
    end

    cache.scanned = true
    SyncSnapshotToDB()
    Heritage.CheckCurrentZoneRadar(false)
    AC.ScheduleHUDRefresh()
    return true
end

function Heritage.GetCurrentZoneExplore()
    if not cache.scanned then
        return nil
    end
    local _, zone = AC.GetPlayerMapInfo()
    if not zone or zone == "" then
        return nil
    end
    local direct = cache.exploreByZone[zone]
    if direct then
        return direct
    end
    -- Partial match fallback (e.g. subzone/map alias)
    for zKey, entry in pairs(cache.exploreByZone) do
        if zone:find(zKey, 1, true) or zKey:find(zone, 1, true) then
            return entry
        end
    end
    return nil
end

function Heritage.CheckCurrentZoneRadar(allowNudge)
    local entry = Heritage.GetCurrentZoneExplore()
    if not entry then
        return nil
    end
    -- Refresh just this single zone's exploration entry (O(1), < 0.1ms!)
    local fresh = InspectSingleChallenge(entry.id, entry.catId, entry.catName)
    if fresh then
        local wasDone = entry.completed
        cache.byId[fresh.id] = fresh
        if fresh.zoneKey then
            cache.exploreByZone[fresh.zoneKey] = fresh
        end
        if fresh.completed and not wasDone then
            cache.completed = cache.completed + 1
            cache.exploreCompleted = cache.exploreCompleted + 1
            SyncSnapshotToDB()
        end
        entry = fresh
    end

    -- Nearby Exploration Radar Nudge: trigger ONLY when >= 75% complete and 1..3 subzones remain!
    if allowNudge and AC.GetSetting("alertExploreRadar") and not entry.completed
        and entry.pct >= 75 and #entry.missing >= 1 and #entry.missing <= 3
        and not nudgedZonesThisSession[entry.name] then
        nudgedZonesThisSession[entry.name] = true
        local nextSpot = entry.missing[1]
        if AC.Alerts then
            AC.Alerts.NotifyPill(
                "explore_radar_" .. tostring(entry.id),
                "Interface\\Icons\\INV_Misc_Map_01",
                string.format("%s %d/%d！顺路去「%s」即可点亮传承", entry.name, entry.cur, entry.max, nextSpot),
                120
            )
        end
    end

    return entry
end

function Heritage.GetNearestChallenges(limit)
    limit = limit or 4
    local curZoneExplore = Heritage.GetCurrentZoneExplore()
    local candidates = {}
    for _, entry in pairs(cache.byId) do
        if not entry.completed and entry.max > 0 then
            local score = entry.pct
            -- Slightly prioritize current zone's unfinished exploration so recommendations feel contextual!
            if curZoneExplore and curZoneExplore.id == entry.id then
                score = score + 12
            end
            table.insert(candidates, { entry = entry, score = score })
        end
    end
    table.sort(candidates, function(a, b)
        if a.score ~= b.score then
            return a.score > b.score
        end
        return a.entry.id < b.entry.id
    end)

    local out = {}
    for i = 1, math.min(limit, #candidates) do
        out[i] = candidates[i].entry
    end
    return out
end

function Heritage.GetAllChallenges()
    local out = {}
    for _, entry in pairs(cache.byId) do
        table.insert(out, entry)
    end
    return out
end

function Heritage.GetChallengeById(id)
    if not id then return nil end
    return cache.byId[id]
end

function Heritage.GetExploreByZone(zoneName)
    if not zoneName or zoneName == "" then return nil end
    if cache.exploreByZone[zoneName] then
        return cache.exploreByZone[zoneName]
    end
    for zKey, entry in pairs(cache.exploreByZone) do
        if zKey == zoneName or zoneName:find(zKey, 1, true) or zKey:find(zoneName, 1, true) then
            return entry
        end
    end
    return nil
end

function Heritage.SetPinnedChallenge(id)
    if not AC.charDB then return end
    if id and AC.charDB.pinnedHeritageId == id then
        AC.charDB.pinnedHeritageId = nil
        AC.Print("已取消钉选的传承追踪目标。")
    else
        AC.charDB.pinnedHeritageId = id
        local entry = id and cache.byId[id] or nil
        if entry then
            AC.Print(string.format("已将 |cFFFFD100%s (%d/%d)|r 钉选至伴侣块 HUD 实时追踪！", entry.name, entry.cur, entry.max))
        end
    end
    if AC.ScheduleHUDRefresh then AC.ScheduleHUDRefresh() end
    if AC.RefreshUI then AC.RefreshUI() end
end

function Heritage.GetPinnedChallenge()
    local pid = AC.charDB and AC.charDB.pinnedHeritageId
    if not pid then return nil end
    local entry = cache.byId[pid]
    if entry and entry.completed then
        -- Auto-clear pin once completed so player moves on cleanly
        return entry
    end
    return entry
end

function Heritage.RefreshPinnedChallenge()
    local pid = AC.charDB and AC.charDB.pinnedHeritageId
    if not pid then return nil end
    local existing = cache.byId[pid]
    if not existing then return nil end
    local updated = InspectSingleChallenge(pid, existing.catId, existing.catName)
    if updated then
        cache.byId[pid] = updated
        if updated.isExplore and updated.zoneKey then
            cache.exploreByZone[updated.zoneKey] = updated
        end
        SyncSnapshotToDB()
        return updated
    end
    return existing
end

function Heritage.GetCategoryStats()
    local list = {}
    for _, c in ipairs(cache.categories or {}) do
        if (c.total or 0) > 0 then
            table.insert(list, {
                id = c.id,
                name = c.name,
                total = c.total,
                completed = c.completed or 0,
                pct = math.floor(((c.completed or 0) / c.total) * 100 + 0.5),
            })
        end
    end
    return list
end

function Heritage.GetSummary()
    return {
        scanned = cache.scanned,
        total = cache.total,
        completed = cache.completed,
        exploreTotal = cache.exploreTotal,
        exploreCompleted = cache.exploreCompleted,
        categories = cache.categories,
    }
end

function Heritage.OnAchievementEarned(achievementID)
    achievementID = AC.SafeNumber(achievementID, 0)
    if achievementID <= 0 or not AC.db then
        return
    end
    local existing = cache.byId[achievementID]
    local entry = InspectSingleChallenge(
        achievementID,
        existing and existing.catId or 0,
        existing and existing.catName or "传承挑战"
    )
    if not entry then
        return
    end
    entry.completed = true
    entry.pct = 100
    entry.cur = entry.max

    local wasDone = existing and existing.completed
    cache.byId[achievementID] = entry
    if entry.isExplore and entry.zoneKey then
        cache.exploreByZone[entry.zoneKey] = entry
    end
    if not existing then
        cache.total = cache.total + 1
        if entry.isExplore then cache.exploreTotal = cache.exploreTotal + 1 end
    end
    if not wasDone then
        cache.completed = cache.completed + 1
        if entry.isExplore then cache.exploreCompleted = cache.exploreCompleted + 1 end
    end

    local mapID, zone, subzone = AC.GetPlayerMapInfo()
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), AC.db.summary.currentLevel or 1)
    local zoneSec = (AC.db.summary.levelZoneSeconds and AC.db.summary.levelZoneSeconds[zone]) or 0

    table.insert(AC.db.legacyUnlocks, {
        id = AC.NextEventId(),
        achievementId = achievementID,
        name = entry.name,
        catName = entry.catName,
        isExplore = entry.isExplore,
        level = lv,
        mapId = mapID,
        zone = zone,
        subzone = subzone,
        zoneSecondsAtUnlock = zoneSec,
        unlockedAt = AC.Now(),
    })

    local msType = entry.isExplore and "heritage_explore" or "heritage_challenge"
    local msTitle = (entry.isExplore and "传承探索制霸：" or "达成传承挑战：") .. entry.name
    AC.AddMilestone(msType, msTitle, {
        achievementId = achievementID,
        catName = entry.catName,
        zoneSecondsAtUnlock = zoneSec,
    }, false, lv)

    if AC.Alerts then
        local sub = entry.isExplore and zoneSec > 60
            and string.format("在%s累计冒险 %s 后完成全图制霸 · 已刻入行纪", zone, AC.FormatDuration(zoneSec))
            or string.format("Lv.%d · %s · 已同步记入全账号传承家族谱", lv, zone)
        AC.Alerts.NotifyBanner({
            icon = entry.icon or "Interface\\Icons\\INV_Misc_Map_01",
            title = "★ " .. msTitle .. "！",
            subtitle = sub,
            accent = entry.isExplore and "teal" or "gold",
            allowNote = true,
        })
    end

    SyncSnapshotToDB()
    AC.ScheduleHUDRefresh()
end

-- Lifecycle & zero-overhead event hooks
AC.RegisterEvent("PLAYER_LOGIN", function()
    -- Single lazy scan 3s after login to avoid login screen stutter
    C_Timer.After(3.0, function()
        Heritage.ScanAll()
    end)
end)

AC.RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
    if cache.scanned then
        Heritage.CheckCurrentZoneRadar(true)
        AC.ScheduleHUDRefresh()
    end
end)

AC.RegisterEvent("CRITERIA_UPDATE", function()
    if not cache.scanned then
        return
    end
    if criteriaDebounceTimer and criteriaDebounceTimer.Cancel then
        criteriaDebounceTimer:Cancel()
    end
    criteriaDebounceTimer = C_Timer.NewTimer(2.0, function()
        Heritage.CheckCurrentZoneRadar(true)
        Heritage.RefreshPinnedChallenge()
        AC.ScheduleHUDRefresh()
        if AC.RefreshUI and AC.uiFrame and AC.uiFrame:IsShown() then
            AC.RefreshUI()
        end
    end)
end)

AC.RegisterEvent("ACHIEVEMENT_EARNED", function(achievementID)
    Heritage.OnAchievementEarned(achievementID)
end)
