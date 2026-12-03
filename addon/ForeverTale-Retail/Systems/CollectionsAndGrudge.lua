-- ForeverTale: Collections, Safe 12.0 Housing Deferred Probe & Cross-Warband Grudge Tracker
-- L1: C_MountJournal, C_TransmogCollection, C_PetJournal, C_ToyBox, Safe Housing Deferred Probe
-- L2: Cross-Warband Rare Drop Grudge Ledger (boss kill tracking + auto drop detection + auto screenshot)
-- L3: Average Attempts to Win, Persistence Weeks, Weekly Warband CD Availability (ZERO fake drop rates!)

local _, AT = ...
local L = AT.L

local Grudge = {}
AT.Grudge = Grudge

-- Built-in popular classic & modern rare mount presets (encounterID / mountID / itemID)
-- Users can also add ANY custom itemID / boss name via UI or `/ft grudge add`
Grudge.PRESETS = {
    {
        id = "invincible",
        name = "无敌的缰绳",
        instance = "冰冠堡垒",
        boss = "巫妖王",
        bossAliases = { "巫妖王", "Lich King" },
        diffFilter = { "25", "英雄", "Heroic" }, -- Drops only on 25H!
        encounterID = 1106,
        mountID = 363,
        itemID = 50818,
    },
    {
        id = "mimiron",
        name = "米米尔隆的头部",
        instance = "奥杜尔",
        boss = "尤格-萨隆",
        bossAliases = { "尤格-萨隆", "尤格萨隆", "Yogg-Saron" },
        encounterID = 1143,
        mountID = 304,
        itemID = 45693,
    },
    {
        id = "ashes",
        name = "奥的灰烬",
        instance = "风暴要塞",
        boss = "凯尔萨斯·逐日者",
        bossAliases = { "凯尔萨斯", "Kael'thas" },
        encounterID = 733,
        mountID = 183,
        itemID = 32458,
    },
    {
        id = "midnight_kara",
        name = "午夜的永恒缰绳",
        instance = "重返卡拉赞",
        boss = "猎手阿图门",
        bossAliases = { "阿图门", "Attumen" },
        encounterID = 1960,
        mountID = 875,
        itemID = 142236,
    },
    {
        id = "astral_serpent",
        name = "星光云端翔龙",
        instance = "魔古山宝库",
        boss = "伊拉贡",
        bossAliases = { "伊拉贡", "Elegon" },
        encounterID = 1500,
        mountID = 478,
        itemID = 87777,
    },
    {
        id = "gmod",
        name = "幽冥铁幼龙 (G.M.O.D.)",
        instance = "达萨罗之战",
        boss = "大工匠梅卡托克",
        bossAliases = { "梅卡托克", "吉安娜", "Mekkatorque", "Jaina" },
        encounterID = 2276,
        mountID = 1219,
        itemID = 166518,
    },
    {
        id = "fiery_warhorse",
        name = "炽热战马",
        instance = "卡拉赞",
        boss = "猎手阿图门",
        bossAliases = { "阿图门", "Attumen" },
        encounterID = 652,
        mountID = 168,
        itemID = 30480,
    },
    {
        id = "sylvanas_vengeance",
        name = "复仇的缰绳",
        instance = "统御圣所",
        boss = "希尔瓦娜斯·风行者",
        bossAliases = { "希尔瓦娜斯", "Sylvanas" },
        diffFilter = { "史诗", "Mythic" }, -- Drops only on Mythic!
        encounterID = 2435,
        mountID = 1471,
        itemID = 186642,
    },
}

-- ============================================================================
-- 1. L1 Collections Sync (Mounts, Transmog, Battle Pets, Toys)
-- ============================================================================

function Grudge.RefreshCollectionsL1()
    if not AT.char then return end
    local col = AT.char.collections

    -- Mounts (L1)
    if C_MountJournal and type(C_MountJournal.GetMountIDs) == "function" and type(C_MountJournal.GetMountInfoByID) == "function" then
        local ids = AT.SafeCall(C_MountJournal.GetMountIDs)
        if type(ids) == "table" and #ids > 0 then
            local owned, total = 0, 0
            for _, mid in ipairs(ids) do
                local _, _, _, _, _, _, _, _, _, hideOnChar, isCollected = AT.SafeCall(C_MountJournal.GetMountInfoByID, mid)
                if not AT.SafeBool(hideOnChar) then
                    total = total + 1
                    if AT.SafeBool(isCollected) then
                        owned = owned + 1
                    end
                end
            end
            col.mounts = owned
            col.mountsTotal = total
        end
    end

    -- Transmog Appearances (L1 safe count)
    if C_TransmogCollection and type(C_TransmogCollection.GetCategoryCollectedCount) == "function" then
        local owned, total = 0, 0
        for catID = 1, 29 do
            local c = AT.SafeNumber(AT.SafeCall(C_TransmogCollection.GetCategoryCollectedCount, catID), 0)
            local t = AT.SafeNumber(AT.SafeCall(C_TransmogCollection.GetCategoryTotal, catID), 0)
            owned = owned + c
            total = total + t
        end
        if total > 0 then
            col.transmog = owned
            col.transmogTotal = total
        end
    end

    -- Battle Pets (L1)
    if C_PetJournal and type(C_PetJournal.GetNumPets) == "function" then
        local numTotal, numOwned = AT.SafeCall(C_PetJournal.GetNumPets)
        numTotal = AT.SafeNumber(numTotal, 0)
        numOwned = AT.SafeNumber(numOwned, 0)
        if numTotal > 0 or numOwned > 0 then
            col.pets = numOwned
            col.petsTotal = math.max(numTotal, numOwned)
        end
    end

    -- Toys (L1)
    if C_ToyBox and type(C_ToyBox.GetNumLearnedDisplayedToys) == "function" then
        local learned = AT.SafeNumber(AT.SafeCall(C_ToyBox.GetNumLearnedDisplayedToys), 0)
        local total = AT.SafeNumber(AT.SafeCall(C_ToyBox.GetNumTotalDisplayedToys), 0)
        if total > 0 or learned > 0 then
            col.toys = learned
            col.toysTotal = math.max(total, learned)
        end
    end

    -- Auto-check if any active tracked mount was already collected + sync Blizzard historical boss kills!
    Grudge.ReconcileOwnedMounts()
    Grudge.SyncOfficialBossKills()
end

-- Safe 12.0 Player Housing Deferred Probe
-- CRITICAL: NEVER called on PLAYER_LOGIN! Only invoked AFTER Blizzard_HousingDashboard loads.
function Grudge.SafeProbeHousing()
    if not AT.char then return end
    if type(C_AddOns) == "table" and type(C_AddOns.IsAddOnLoaded) == "function" then
        local loaded = AT.SafeBool(AT.SafeCall(C_AddOns.IsAddOnLoaded, "Blizzard_HousingDashboard"))
        if not loaded then
            return
        end
    end
    if C_HousingCatalog and type(C_HousingCatalog.GetNumCollectedDecor) == "function" then
        local cnt = AT.SafeNumber(AT.SafeCall(C_HousingCatalog.GetNumCollectedDecor), -1)
        if cnt >= 0 then
            AT.char.collections.housing = cnt
            AT.char.collections.housingSyncedAt = AT.Now()
            AT.ScheduleRefresh()
        end
    elseif C_Housing and type(C_Housing.GetDecorCollectionCount) == "function" then
        local cnt = AT.SafeNumber(AT.SafeCall(C_Housing.GetDecorCollectionCount), -1)
        if cnt >= 0 then
            AT.char.collections.housing = cnt
            AT.char.collections.housingSyncedAt = AT.Now()
            AT.ScheduleRefresh()
        end
    end
end

-- ============================================================================
-- 2. L2 Cross-Warband Grudge Tracker Management & Event Hooks
-- ============================================================================

function Grudge.EnsureDefaults()
    if not AT.root or not AT.root.grudge then return end
    -- Leave empty by default on fresh install? No: pre-seed 3 iconic presets ONLY if user has 0 targets AND hasn't dismissed them,
    -- OR let user click 1-click presets in UI. Pre-seeding 3 unowned classics makes Day-1 immediately actionable!
    local g = AT.root.grudge
    if not g.seeded then
        g.seeded = true
        for i = 1, 3 do
            local p = Grudge.PRESETS[i]
            local isOwned = false
            if p.mountID and C_MountJournal and type(C_MountJournal.GetMountInfoByID) == "function" then
                local _, _, _, _, _, _, _, _, _, _, collected = AT.SafeCall(C_MountJournal.GetMountInfoByID, p.mountID)
                isOwned = AT.SafeBool(collected) == true
            end
            if not isOwned then
                Grudge.AddTarget({
                    id = p.id,
                    name = p.name,
                    instance = p.instance,
                    boss = p.boss,
                    encounterID = p.encounterID,
                    mountID = p.mountID,
                    itemID = p.itemID,
                })
            end
        end
    end
end

function Grudge.AddTarget(spec)
    if not AT.root or not AT.root.grudge or type(spec) ~= "table" then return nil end
    local g = AT.root.grudge
    local name = AT.SafeString(spec.name, "")
    if name == "" then return nil end
    local id = AT.SafeString(spec.id, "")
    if id == "" then
        id = "custom_" .. tostring(AT.Now()) .. "_" .. tostring(math.random(100, 999))
    end
    for _, existing in ipairs(g.targets) do
        if existing.id == id or (spec.itemID and existing.itemID == spec.itemID and spec.itemID > 0) then
            return existing
        end
    end
    local entry = {
        id = id,
        name = name,
        instance = AT.SafeString(spec.instance, ""),
        boss = AT.SafeString(spec.boss, ""),
        encounterID = AT.SafeNumber(spec.encounterID, 0),
        mountID = AT.SafeNumber(spec.mountID, 0),
        itemID = AT.SafeNumber(spec.itemID, 0),
        attempts = math.max(0, AT.SafeNumber(spec.attempts, 0)),
        startedAt = AT.Now(),
        lastAttemptTs = 0,
        lastAttemptChar = "",
        totalFarmSec = 0,
        weeksActive = {}, -- map of weekKey -> true for exact persistence weeks!
        perChar = {},
        won = false,
        wonAt = 0,
        wonChar = "",
        wonPhoto = false,
    }
    table.insert(g.targets, entry)
    if not g.pinnedId then
        g.pinnedId = entry.id
    end
    Grudge.SyncOfficialBossKills()
    AT.ScheduleRefresh()
    return entry
end

function Grudge.RemoveTarget(id)
    if not AT.root or not AT.root.grudge then return end
    local list = AT.root.grudge.targets
    for i = #list, 1, -1 do
        if list[i].id == id then
            table.remove(list, i)
            break
        end
    end
    if AT.root.grudge.pinnedId == id then
        AT.root.grudge.pinnedId = list[1] and list[1].id or nil
    end
    AT.ScheduleRefresh()
end

function Grudge.PinTarget(id)
    if not AT.root or not AT.root.grudge then return end
    AT.root.grudge.pinnedId = id
    AT.ScheduleRefresh()
end

function Grudge.GetPinnedTarget()
    if not AT.root or not AT.root.grudge then return nil end
    local g = AT.root.grudge
    if g.pinnedId then
        for _, t in ipairs(g.targets) do
            if t.id == g.pinnedId and not t.won then
                return t
            end
        end
    end
    for _, t in ipairs(g.targets) do
        if not t.won then return t end
    end
    return g.targets[1]
end

function Grudge.RecordAttempt(target, farmSec)
    if not target or target.won or not AT.root or not AT.root.grudge then return end
    local g = AT.root.grudge
    local wk = AT.WeekKey()
    target.attempts = (target.attempts or 0) + 1
    target.lastAttemptTs = AT.Now()
    target.lastAttemptChar = AT.charKey or ""
    target.totalFarmSec = (target.totalFarmSec or 0) + math.max(0, farmSec or 0)
    target.weeksActive = target.weeksActive or {}
    target.weeksActive[wk] = true
    target.perChar = target.perChar or {}
    target.perChar[AT.charKey or ""] = (target.perChar[AT.charKey or ""] or 0) + 1
    target.history = target.history or {}
    table.insert(target.history, 1, {
        ts = AT.Now(),
        date = AT.DateKey(),
        charKey = AT.charKey or "",
        durationSec = math.max(0, farmSec or 0),
    })
    while #target.history > 50 do table.remove(target.history) end

    g.totalRuns = (g.totalRuns or 0) + 1
    g.perCharRuns[AT.charKey or ""] = (g.perCharRuns[AT.charKey or ""] or 0) + 1

    -- Mark this character's weekly CD for this instance immediately
    if target.instance and target.instance ~= "" then
        g.weeklyCDs[AT.charKey or ""] = g.weeklyCDs[AT.charKey or ""] or { weekKey = wk, instances = {} }
        if g.weeklyCDs[AT.charKey or ""].weekKey ~= wk then
            g.weeklyCDs[AT.charKey or ""] = { weekKey = wk, instances = {} }
        end
        g.weeklyCDs[AT.charKey or ""].instances[target.instance] = true
    end
    AT.ScheduleRefresh()
end

function Grudge.MarkWon(target)
    if not target or target.won or not AT.root or not AT.root.grudge then return end
    target.won = true
    target.wonAt = AT.Now()
    target.wonChar = AT.charKey or ""
    if (target.attempts or 0) <= 0 then
        target.attempts = 1
    end
    local photo = AT.TryAutoScreenshot("autoShotGrudge")
    target.wonPhoto = photo

    local title = string.format("★ 怨念圆梦：获得「%s」！", target.name)
    local detail = string.format("%s · 第 %d 次刷本终结怨念%s",
        target.instance ~= "" and target.instance or "稀有掉落",
        target.attempts,
        photo and " · 已自动留影" or "")
    AT.AddTimeline("grudge", title, detail, photo)
    if AT.HUD and AT.HUD.ShowBanner then
        AT.HUD.ShowBanner(title, detail, "green")
    end
    AT.ScheduleRefresh()
end

function Grudge.OnBossKill(encounterID, bossName, instanceName, pullSec)
    if not AT.root or not AT.root.grudge then return end
    bossName = AT.SafeString(bossName, "")
    instanceName = AT.SafeString(instanceName, "")
    for _, t in ipairs(AT.root.grudge.targets) do
        if not t.won then
            local matchID = (t.encounterID or 0) > 0 and t.encounterID == encounterID
            local matchBoss = (not matchID) and t.boss ~= "" and bossName ~= "" and bossName:find(t.boss, 1, true)
            if matchID or matchBoss then
                Grudge.RecordAttempt(t, pullSec)
            end
        end
    end
end

function Grudge.OnMountAdded(mountID)
    if not AT.root or not AT.root.grudge then return end
    mountID = AT.SafeNumber(mountID, 0)
    if mountID <= 0 then return end
    for _, t in ipairs(AT.root.grudge.targets) do
        if not t.won and t.mountID == mountID then
            Grudge.MarkWon(t)
        end
    end
    Grudge.RefreshCollectionsL1()
end

function Grudge.OnLootMessage(msg)
    if not AT.root or not AT.root.grudge then return end
    msg = AT.SafeString(msg, "")
    local itemID = tonumber(msg:match("|Hitem:(%d+):"))
    if not itemID or itemID <= 0 then return end
    for _, t in ipairs(AT.root.grudge.targets) do
        if not t.won and t.itemID == itemID then
            Grudge.MarkWon(t)
        end
    end
end

function Grudge.ReconcileOwnedMounts()
    if not AT.root or not AT.root.grudge or not C_MountJournal or type(C_MountJournal.GetMountInfoByID) ~= "function" then
        return
    end
    for _, t in ipairs(AT.root.grudge.targets) do
        if not t.won and (t.mountID or 0) > 0 then
            local _, _, _, _, _, _, _, _, _, _, collected = AT.SafeCall(C_MountJournal.GetMountInfoByID, t.mountID)
            if AT.SafeBool(collected) == true then
                t.won = true
                t.wonAt = AT.Now()
                t.wonChar = AT.charKey or ""
            end
        end
    end
end

-- ============================================================================
-- 3. L3 Grudge Deterministic Analytics (ZERO Fake Drop Rates!)
-- ============================================================================

function Grudge.GetPersistenceWeeks(target)
    if not target then return 0 end
    local cnt = 0
    for _ in pairs(target.weeksActive or {}) do
        cnt = cnt + 1
    end
    return cnt
end

-- Cross-Warband Weekly Lockout Check for a tracked target
function Grudge.GetWeeklyWarbandCDStatus(target)
    if not AT.root or not AT.root.characters then
        return 0, 0, 0
    end
    local wk = AT.WeekKey()
    local totalChars, doneChars = 0, 0
    local inst = (target and target.instance) or ""
    for charKey, _ in pairs(AT.root.characters) do
        totalChars = totalChars + 1
        local cd = AT.root.grudge.weeklyCDs[charKey]
        if cd and cd.weekKey == wk and inst ~= "" and cd.instances and cd.instances[inst] then
            doneChars = doneChars + 1
        end
    end
    return doneChars, totalChars, math.max(0, totalChars - doneChars)
end

-- Day-1 Historical Boss Kills Sync via Blizzard's GetStatisticsCategoryList() + GetStatistic(id)
-- Automatically fills pre-install historical kill counts for every tracked raid boss across the Warband!
local PRESET_BY_ID = nil
local function GetPresetMeta(target)
    if not PRESET_BY_ID then
        PRESET_BY_ID = {}
        for _, pr in ipairs(Grudge.PRESETS) do PRESET_BY_ID[pr.id] = pr end
    end
    return target and PRESET_BY_ID[target.id] or nil
end

function Grudge.SyncOfficialBossKills()
    if not AT.root or not AT.root.grudge or not AT.charKey then return end
    if type(GetStatisticsCategoryList) ~= "function" or type(GetCategoryNumAchievements) ~= "function"
        or type(GetAchievementInfo) ~= "function" or type(GetStatistic) ~= "function" then
        return
    end
    local g = AT.root.grudge
    g.officialKills = g.officialKills or {}
    local targets = g.targets or {}
    if #targets == 0 then return end

    -- Locate all Dungeons & Raids statistics categories dynamically (parentID == 14807 or matching name)
    local allCats = AT.SafeCall(GetStatisticsCategoryList)
    if type(allCats) ~= "table" then return end
    local raidCats = {}
    for _, cid in ipairs(allCats) do
        local cName, parentID = AT.SafeCall(GetCategoryInfo, cid)
        local pid = AT.SafeNumber(parentID, 0)
        local cn = AT.SafeString(cName, "")
        if cid == 14807 or pid == 14807
            or cn:find("团队", 1, true) or cn:find("地下城", 1, true)
            or cn:find("Raid", 1, true) or cn:find("Dungeon", 1, true) then
            table.insert(raidCats, cid)
        end
    end
    if #raidCats == 0 then return end

    -- Collect all non-zero boss kill statistics once
    local bossStats = {}
    for _, cid in ipairs(raidCats) do
        local num = AT.SafeNumber(AT.SafeCall(GetCategoryNumAchievements, cid), 0)
        for idx = 1, math.min(num, 200) do
            local sid, sName = AT.SafeCall(GetAchievementInfo, cid, idx)
            sid = AT.SafeNumber(sid, 0)
            sName = AT.SafeString(sName, "")
            if sid > 0 and sName ~= "" then
                local raw = AT.SafeString(AT.SafeCall(GetStatistic, sid), "")
                local parsed = AT.ParseBlizzardStatValue(raw)
                if parsed and parsed.kind == "number" and parsed.value > 0 then
                    table.insert(bossStats, { id = sid, name = sName, count = parsed.value })
                end
            end
        end
    end

    for _, t in ipairs(targets) do
        local pr = GetPresetMeta(t)
        local aliases = {}
        if pr and pr.bossAliases then
            for _, a in ipairs(pr.bossAliases) do table.insert(aliases, a) end
        elseif t.boss and t.boss ~= "" then
            table.insert(aliases, t.boss)
        end

        if #aliases > 0 then
            local diffFilter = pr and pr.diffFilter or nil
            local total = 0
            local details = {}
            for _, bs in ipairs(bossStats) do
                local matchedAlias = false
                for _, al in ipairs(aliases) do
                    if al ~= "" and bs.name:find(al, 1, true) then
                        matchedAlias = true
                        break
                    end
                end
                if matchedAlias then
                    local okDiff = true
                    if diffFilter then
                        -- Require difficulty match (e.g. Invincible: must contain "25" AND ("英雄" or "Heroic"))
                        local hasNum, hasDiffWord = true, false
                        local needs25 = false
                        for _, df in ipairs(diffFilter) do
                            if df == "25" then needs25 = true end
                        end
                        if needs25 then
                            hasNum = (bs.name:find("25", 1, true) ~= nil)
                        end
                        for _, df in ipairs(diffFilter) do
                            if df ~= "25" and bs.name:find(df, 1, true) then
                                hasDiffWord = true
                                break
                            end
                        end
                        okDiff = hasNum and hasDiffWord
                    end
                    if okDiff then
                        total = total + bs.count
                        table.insert(details, { name = bs.name, count = bs.count })
                    end
                end
            end
            g.officialKills[t.id] = g.officialKills[t.id] or {}
            g.officialKills[t.id][AT.charKey] = {
                count = total,
                details = details,
                syncedAt = AT.Now(),
            }
        end
    end
end

-- Aggregate Warband attempts cleanly with ZERO double-counting between Blizzard official history & post-install runs
function Grudge.GetEffectiveAttempts(target)
    if not target then
        return { total = 0, officialTotal = 0, postInstallTotal = 0, perChar = {}, officialDetails = {} }
    end
    local g = (AT.root and AT.root.grudge) or {}
    local offMap = (g.officialKills and g.officialKills[target.id]) or {}
    local postMap = target.perChar or {}

    local allKeys = {}
    for ck in pairs(offMap) do allKeys[ck] = true end
    for ck in pairs(postMap) do allKeys[ck] = true end

    local total, officialTotal, postTotal = 0, 0, 0
    local perChar = {}
    local officialDetails = {}
    for ck in pairs(allKeys) do
        local offRec = offMap[ck]
        local offCnt = type(offRec) == "table" and (offRec.count or 0) or 0
        local postCnt = postMap[ck] or 0
        local eff = math.max(offCnt, postCnt)
        officialTotal = officialTotal + offCnt
        postTotal = postTotal + postCnt
        total = total + eff
        if eff > 0 then
            perChar[ck] = eff
        end
        if type(offRec) == "table" and offRec.details then
            for _, d in ipairs(offRec.details) do
                table.insert(officialDetails, { charKey = ck, name = d.name, count = d.count })
            end
        end
    end
    -- Preserve manual "+1次" total if higher than per-char map
    if (target.attempts or 0) > postTotal then
        local manualDelta = (target.attempts or 0) - postTotal
        total = total + manualDelta
        postTotal = target.attempts or 0
    end
    return {
        total = total,
        officialTotal = officialTotal,
        postInstallTotal = postTotal,
        perChar = perChar,
        officialDetails = officialDetails,
    }
end

function Grudge.GetSummary()
    local g = (AT.root and AT.root.grudge) or {}
    local targets = g.targets or {}
    local wonCount, activeCount, sumWonAttempts, totalEffective = 0, 0, 0, 0
    local perCharTotal = {}
    for _, t in ipairs(targets) do
        local eff = Grudge.GetEffectiveAttempts(t)
        totalEffective = totalEffective + eff.total
        for ck, cnt in pairs(eff.perChar) do
            perCharTotal[ck] = (perCharTotal[ck] or 0) + cnt
        end
        if t.won then
            wonCount = wonCount + 1
            sumWonAttempts = sumWonAttempts + eff.total
        else
            activeCount = activeCount + 1
        end
    end
    local avgWon = wonCount > 0 and math.floor((sumWonAttempts / wonCount) + 0.5) or 0

    local topFarmerKey, topFarmerRuns = nil, 0
    for ck, runs in pairs(g.perCharRuns or {}) do
        perCharTotal[ck] = math.max(perCharTotal[ck] or 0, runs)
    end
    for ck, runs in pairs(perCharTotal) do
        if runs > topFarmerRuns then
            topFarmerRuns = runs
            topFarmerKey = ck
        end
    end

    return {
        wonCount = wonCount,
        activeCount = activeCount,
        avgAttemptsToWin = avgWon,
        totalRuns = math.max(g.totalRuns or 0, totalEffective),
        topFarmerKey = topFarmerKey,
        topFarmerRuns = topFarmerRuns,
        perCharTotal = perCharTotal,
    }
end

-- ============================================================================
-- 4. Lazy On-Demand Deep Drilldown Queries (Mounts, Transmog Sets, Pets, Toys)
-- Executed ONLY when user opens the corresponding Level-2 page, cached in RAM.
-- ============================================================================

local mountCache = nil
local transmogCache = nil
local petCache = nil

function Grudge.InvalidateCaches()
    mountCache = nil
    transmogCache = nil
    petCache = nil
end

local SOURCE_BUCKET_MAP = {
    [1]  = { key = "drop",    label = "副本与团队掉落", accent = "purple" },
    [3]  = { key = "vendor",  label = "声望、名望与商人", accent = "gold" },
    [2]  = { key = "quest",   label = "任务与成就奖励", accent = "teal" },
    [6]  = { key = "quest",   label = "任务与成就奖励", accent = "teal" },
    [7]  = { key = "event",   label = "商栈与世界事件", accent = "green" },
    [12] = { key = "event",   label = "商栈与世界事件", accent = "green" },
    [4]  = { key = "prof",    label = "专业制造与钓鱼", accent = "blue" },
}
local SOURCE_BUCKET_ORDER = {
    { key = "drop",   label = "副本与团队掉落", accent = "purple" },
    { key = "vendor", label = "声望、名望与商人", accent = "gold" },
    { key = "quest",  label = "任务与成就奖励", accent = "teal" },
    { key = "event",  label = "商栈与世界事件", accent = "green" },
    { key = "prof",   label = "专业制造与钓鱼", accent = "blue" },
    { key = "other",  label = "PvP、活动与其他", accent = "gold" },
}

local AQUATIC_MOUNT_TYPES = { [231] = true, [232] = true, [254] = true }
local FLYING_MOUNT_TYPES = { [247] = true, [248] = true, [402] = true, [424] = true }

function Grudge.GetMountBreakdown(force)
    if mountCache and not force then return mountCache end
    local out = {
        total = 0, owned = 0,
        sources = {},
        movement = { flying = 0, ground = 0, aquatic = 0 },
        items = {},
    }
    local srcMap = {}
    for i, sb in ipairs(SOURCE_BUCKET_ORDER) do
        local entry = { key = sb.key, label = sb.label, accent = sb.accent, owned = 0, total = 0 }
        out.sources[i] = entry
        srcMap[sb.key] = entry
    end

    if C_MountJournal and type(C_MountJournal.GetMountIDs) == "function" then
        local ids = AT.SafeCall(C_MountJournal.GetMountIDs)
        if type(ids) == "table" then
            for _, mid in ipairs(ids) do
                local name, spellID, icon, _, _, sourceType, isFavorite, _, _, hideOnChar, isCollected, _, isDragon =
                    AT.SafeCall(C_MountJournal.GetMountInfoByID, mid)
                if not AT.SafeBool(hideOnChar) and AT.SafeString(name, "") ~= "" then
                    local owned = AT.SafeBool(isCollected) == true
                    local sType = AT.SafeNumber(sourceType, 0)
                    local bucketSpec = SOURCE_BUCKET_MAP[sType]
                    local bucketKey = bucketSpec and bucketSpec.key or "other"
                    local b = srcMap[bucketKey]
                    out.total = out.total + 1
                    b.total = b.total + 1
                    if owned then
                        out.owned = out.owned + 1
                        b.owned = b.owned + 1
                    end

                    local displayID, desc, sourceText, _, mountTypeID =
                        AT.SafeCall(C_MountJournal.GetMountInfoExtraByID, mid)
                    mountTypeID = AT.SafeNumber(mountTypeID, 230)
                    displayID = AT.SafeNumber(displayID, 0)
                    if owned then
                        if AQUATIC_MOUNT_TYPES[mountTypeID] then
                            out.movement.aquatic = out.movement.aquatic + 1
                        elseif AT.SafeBool(isDragon) or FLYING_MOUNT_TYPES[mountTypeID] then
                            out.movement.flying = out.movement.flying + 1
                        else
                            out.movement.ground = out.movement.ground + 1
                        end
                    end

                    local cleanSource = AT.SafeString(sourceText, ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|n", " · "):gsub("\n", " · ")
                    table.insert(out.items, {
                        mountID = AT.SafeNumber(mid, 0),
                        spellID = AT.SafeNumber(spellID, 0),
                        displayID = displayID,
                        name = AT.SafeString(name, ""),
                        icon = icon,
                        sourceKey = bucketKey,
                        sourceType = sType,
                        sourceText = cleanSource,
                        desc = AT.SafeString(desc, ""),
                        owned = owned,
                        favorite = AT.SafeBool(isFavorite) == true,
                        mountTypeID = mountTypeID,
                    })
                end
            end
        end
    end
    table.sort(out.items, function(a, b)
        if a.favorite ~= b.favorite then return a.favorite end
        return (a.name or "") < (b.name or "")
    end)
    mountCache = out
    return out
end

function Grudge.IsMountTracked(mountID, name)
    if not AT.root or not AT.root.grudge then return false end
    for _, t in ipairs(AT.root.grudge.targets or {}) do
        if (mountID and mountID > 0 and t.mountID == mountID) or (name and t.name == name) then
            return true
        end
    end
    return false
end

function Grudge.TrackMountAsGrudge(mount)
    if not mount then return nil end
    -- Check preset match first for exact encounterID/boss/instance metadata
    for _, p in ipairs(Grudge.PRESETS) do
        if p.mountID == mount.mountID or p.name == mount.name then
            return Grudge.AddTarget(p)
        end
    end
    return Grudge.AddTarget({
        id = "mount_" .. tostring(mount.mountID or AT.Now()),
        name = mount.name,
        instance = AT.TruncateUTF8(mount.sourceText or "", 14),
        boss = "",
        mountID = mount.mountID or 0,
    })
end

function Grudge.SummonMount(mountID)
    if C_MountJournal and type(C_MountJournal.SummonByID) == "function" and mountID and mountID > 0 then
        pcall(C_MountJournal.SummonByID, mountID)
    end
end

function Grudge.LinkMount(spellID)
    if not spellID or spellID <= 0 then return end
    local link = nil
    if C_Spell and type(C_Spell.GetSpellLink) == "function" then
        link = AT.SafeString(AT.SafeCall(C_Spell.GetSpellLink, spellID), "")
    elseif type(GetSpellLink) == "function" then
        link = AT.SafeString(AT.SafeCall(GetSpellLink, spellID), "")
    end
    if link and link ~= "" and type(ChatEdit_InsertLink) == "function" then
        pcall(ChatEdit_InsertLink, link)
    end
end

local ARMOR_CATEGORIES = {
    [1]  = { global = "HEADSLOT",     fallback = "头部", icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Head" },
    [2]  = { global = "SHOULDERSLOT", fallback = "肩部", icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Shoulder" },
    [3]  = { global = "BACKSLOT",     fallback = "背部", icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Chest" },
    [4]  = { global = "CHESTSLOT",    fallback = "胸部", icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Chest" },
    [5]  = { global = "SHIRTSLOT",    fallback = "衬衣", icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Shirt" },
    [6]  = { global = "TABARDSLOT",   fallback = "战袍", icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Tabard" },
    [7]  = { global = "WRISTSLOT",    fallback = "手腕", icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Wrists" },
    [8]  = { global = "HANDSSLOT",    fallback = "手部", icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Hands" },
    [9]  = { global = "WAISTSLOT",    fallback = "腰部", icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Waist" },
    [10] = { global = "LEGSSLOT",     fallback = "腿部", icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Legs" },
    [11] = { global = "FEETSLOT",     fallback = "脚部", icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Feet" },
}

local TRANSMOG_SOURCE_LABELS = {
    [1] = "副本首领掉落",
    [2] = "任务奖励",
    [3] = "商人兑换",
    [4] = "世界掉落",
    [5] = "成就奖励",
    [6] = "专业制造",
}

local SLOT_SORT_ORDER = {
    INVTYPE_HEAD = 1, INVTYPE_SHOULDER = 2, INVTYPE_CLOAK = 3,
    INVTYPE_CHEST = 4, INVTYPE_ROBE = 4, INVTYPE_BODY = 5, INVTYPE_TABARD = 6,
    INVTYPE_WRIST = 7, INVTYPE_HAND = 8, INVTYPE_WAIST = 9,
    INVTYPE_LEGS = 10, INVTYPE_FEET = 11,
}

-- Retail C_TransmogCollection.GetSourceInfo().invType uses 1-indexed Enum.InventoryType (+1)
local SOURCE_INVTYPE_EQUIPLOC = {
    [2]  = "INVTYPE_HEAD",
    [4]  = "INVTYPE_SHOULDER",
    [5]  = "INVTYPE_BODY",
    [6]  = "INVTYPE_CHEST",
    [7]  = "INVTYPE_WAIST",
    [8]  = "INVTYPE_LEGS",
    [9]  = "INVTYPE_FEET",
    [10] = "INVTYPE_WRIST",
    [11] = "INVTYPE_HAND",
    [17] = "INVTYPE_CLOAK",
    [20] = "INVTYPE_TABARD",
    [21] = "INVTYPE_ROBE",
}

local EQUIPLOC_CN_FALLBACK = {
    INVTYPE_HEAD = "头部", INVTYPE_SHOULDER = "肩部", INVTYPE_CLOAK = "背部",
    INVTYPE_CHEST = "胸部", INVTYPE_ROBE = "胸部", INVTYPE_BODY = "衬衣",
    INVTYPE_TABARD = "战袍", INVTYPE_WRIST = "手腕", INVTYPE_HAND = "手部",
    INVTYPE_WAIST = "腰部", INVTYPE_LEGS = "腿部", INVTYPE_FEET = "脚部",
}

-- Resolve real icon & spell/item metadata for a grudge target
function Grudge.GetTargetVisual(target)
    if not target then return 134400, 0, 0 end
    local icon, spellID, itemID = 0, 0, AT.SafeNumber(target.itemID, 0)
    if target.mountID and target.mountID > 0 and C_MountJournal and type(C_MountJournal.GetMountInfoByID) == "function" then
        local _, spID, ic = AT.SafeCall(C_MountJournal.GetMountInfoByID, target.mountID)
        spellID = AT.SafeNumber(spID, 0)
        if ic and ic ~= 0 then icon = ic end
    end
    if icon == 0 and itemID > 0 and C_Item and type(C_Item.GetItemInfoInstant) == "function" then
        local _, _, _, _, ic = AT.SafeCall(C_Item.GetItemInfoInstant, itemID)
        if ic and ic ~= 0 then icon = ic end
    end
    if icon == 0 then icon = 132261 end
    return icon, spellID, itemID
end

-- Transmog Breakdown: All 11 Armor + 18 Weapon Categories + Near-Complete Sets Radar (1-2 missing!)
function Grudge.GetTransmogBreakdown(force)
    if transmogCache and not force then return transmogCache end
    local out = {
        armor = {},
        weapons = {},
        nearSets = {},
        allSets = {},
        completeSetCount = 0,
        totalCollected = 0,
        totalPossible = 0,
    }

    if C_TransmogCollection and type(C_TransmogCollection.GetCategoryCollectedCount) == "function" then
        for catID = 1, 29 do
            local apiName, isWeapon
            if type(C_TransmogCollection.GetCategoryInfo) == "function" then
                apiName, isWeapon = AT.SafeCall(C_TransmogCollection.GetCategoryInfo, catID)
            end
            local name = AT.SafeString(apiName, "")
            local isArmor = (catID <= 11)
            local icon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-MainHand"
            if isArmor then
                local spec = ARMOR_CATEGORIES[catID]
                if name == "" and spec then
                    name = (_G[spec.global] and AT.SafeString(_G[spec.global], "")) or spec.fallback
                end
                icon = spec and spec.icon or icon
                isWeapon = false
            else
                isWeapon = (AT.SafeBool(isWeapon) ~= false)
            end

            if name ~= "" then
                local owned = AT.SafeNumber(AT.SafeCall(C_TransmogCollection.GetCategoryCollectedCount, catID), 0)
                local total = AT.SafeNumber(AT.SafeCall(C_TransmogCollection.GetCategoryTotal, catID), 0)
                if total > 0 then
                    out.totalCollected = out.totalCollected + owned
                    out.totalPossible = out.totalPossible + total
                    local row = {
                        catID = catID,
                        name = name,
                        icon = icon,
                        owned = owned,
                        total = total,
                        pct = math.floor((owned / total) * 100 + 0.5),
                    }
                    if isWeapon then
                        table.insert(out.weapons, row)
                    else
                        table.insert(out.armor, row)
                    end
                end
            end
        end
    end
    table.sort(out.armor, function(a, b) return a.catID < b.catID end)
    table.sort(out.weapons, function(a, b) return a.pct > b.pct end)

    -- Player class bitmask for optional "本职业套装" filter
    local playerBit = 0
    if type(UnitClass) == "function" and bit and type(bit.lshift) == "function" then
        local _, _, classID = AT.SafeCall(UnitClass, "player")
        classID = AT.SafeNumber(classID, 0)
        if classID >= 1 and classID <= 20 then
            playerBit = bit.lshift(1, classID - 1)
        end
    end

    -- Modern Retail Transmog Sets API: C_TransmogSets.GetAllSets + GetSetPrimaryAppearances
    if C_TransmogSets and type(C_TransmogSets.GetAllSets) == "function" and type(C_TransmogSets.GetSetPrimaryAppearances) == "function" then
        local sets = AT.SafeCall(C_TransmogSets.GetAllSets)
        if type(sets) == "table" then
            for _, s in ipairs(sets) do
                if type(s) == "table" and AT.SafeNumber(s.setID, 0) > 0 then
                    local sid = AT.SafeNumber(s.setID, 0)
                    local apps = AT.SafeCall(C_TransmogSets.GetSetPrimaryAppearances, sid)
                    if type(apps) == "table" and #apps > 0 then
                        local got = 0
                        for _, ap in ipairs(apps) do
                            if type(ap) == "table" and AT.SafeBool(ap.collected) then
                                got = got + 1
                            end
                        end
                        local tot = #apps
                        local miss = tot - got
                        if miss == 0 then
                            out.completeSetCount = out.completeSetCount + 1
                        end
                        local cm = AT.SafeNumber(s.classMask, 0)
                        local matchesClass = (cm == 0) or (playerBit == 0)
                            or (bit and type(bit.band) == "function" and bit.band(cm, playerBit) ~= 0)
                        local rec = {
                            setID = sid,
                            name = AT.SafeString(s.name, "套装 #" .. sid),
                            label = AT.SafeString(s.label, ""),
                            desc = AT.SafeString(s.description, ""),
                            classMask = cm,
                            matchesClass = matchesClass,
                            collected = got,
                            total = tot,
                            missing = miss,
                            pct = math.floor((got / math.max(1, tot)) * 100 + 0.5),
                        }
                        table.insert(out.allSets, rec)
                        if miss >= 1 and miss <= 2 and tot >= 4 then
                            table.insert(out.nearSets, rec)
                        end
                    end
                end
            end
        end
    end
    table.sort(out.nearSets, function(a, b)
        if a.matchesClass ~= b.matchesClass then return a.matchesClass end
        if a.missing ~= b.missing then return a.missing < b.missing end
        return a.pct > b.pct
    end)
    table.sort(out.allSets, function(a, b)
        if a.matchesClass ~= b.matchesClass then return a.matchesClass end
        if a.pct ~= b.pct then return a.pct > b.pct end
        return (a.name or "") < (b.name or "")
    end)
    transmogCache = out
    return out
end

function Grudge.GetSetSlotDetails(setID)
    local slots = {}
    if not C_TransmogSets or type(C_TransmogSets.GetSetPrimaryAppearances) ~= "function" then
        return slots
    end
    local apps = AT.SafeCall(C_TransmogSets.GetSetPrimaryAppearances, setID)
    if type(apps) ~= "table" then return slots end
    for idx, ap in ipairs(apps) do
        if type(ap) == "table" then
            local srcID = AT.SafeNumber(ap.appearanceID, 0)
            local got = AT.SafeBool(ap.collected) == true
            local itemID, quality, srcType, catID, rawInvType = 0, 4, 0, 0, 0
            local itemName, itemLink, equipLoc = "", "", ""
            local icon = 0

            if srcID > 0 and C_TransmogCollection then
                if type(C_TransmogCollection.GetSourceInfo) == "function" then
                    local sInfo = AT.SafeCall(C_TransmogCollection.GetSourceInfo, srcID)
                    if type(sInfo) == "table" then
                        itemID = AT.SafeNumber(sInfo.itemID, 0)
                        itemName = AT.SafeString(sInfo.name, "")
                        quality = AT.SafeNumber(sInfo.quality, 4)
                        srcType = AT.SafeNumber(sInfo.sourceType, 0)
                        catID = AT.SafeNumber(sInfo.categoryID, 0)
                        rawInvType = AT.SafeNumber(sInfo.invType, 0)
                    end
                end
                if type(C_TransmogCollection.GetAppearanceSourceInfo) == "function" then
                    local cat, _, _, appIcon, _, link, tLink, appSrc = AT.SafeCall(C_TransmogCollection.GetAppearanceSourceInfo, srcID)
                    if catID == 0 then catID = AT.SafeNumber(cat, 0) end
                    if appIcon and appIcon ~= 0 then icon = appIcon end
                    local lStr = AT.SafeString(link, "")
                    if lStr:find("item:", 1, true) then
                        itemLink = lStr
                    else
                        local tStr = AT.SafeString(tLink, "")
                        if tStr:find("item:", 1, true) then itemLink = tStr end
                    end
                    if srcType == 0 then srcType = AT.SafeNumber(appSrc, 0) end
                    if itemName == "" and lStr ~= "" then
                        itemName = lStr:match("%[(.-)%]") or ""
                    end
                end
            end

            -- Synchronous, 100% accurate slot equipLoc & item icon via C_Item.GetItemInfoInstant
            if itemID > 0 and C_Item then
                if type(C_Item.RequestLoadItemDataByID) == "function" then
                    pcall(C_Item.RequestLoadItemDataByID, itemID)
                end
                if type(C_Item.GetItemInfoInstant) == "function" then
                    local _, _, _, eqLoc, instIcon = AT.SafeCall(C_Item.GetItemInfoInstant, itemID)
                    equipLoc = AT.SafeString(eqLoc, "")
                    if instIcon and instIcon ~= 0 then icon = instIcon end
                end
                if itemLink == "" and type(C_Item.GetItemInfo) == "function" then
                    local nm, l, q = AT.SafeCall(C_Item.GetItemInfo, itemID)
                    if AT.SafeString(l, "") ~= "" then itemLink = AT.SafeString(l, "") end
                    if itemName == "" and AT.SafeString(nm, "") ~= "" then itemName = AT.SafeString(nm, "") end
                    if type(q) == "number" then quality = q end
                end
            end

            if equipLoc == "" and SOURCE_INVTYPE_EQUIPLOC[rawInvType] then
                equipLoc = SOURCE_INVTYPE_EQUIPLOC[rawInvType]
            end

            local slotName = ""
            if equipLoc ~= "" then
                slotName = (_G[equipLoc] and AT.SafeString(_G[equipLoc], "")) or EQUIPLOC_CN_FALLBACK[equipLoc] or ""
            end
            if slotName == "" and ARMOR_CATEGORIES[catID] then
                local sp = ARMOR_CATEGORIES[catID]
                slotName = (_G[sp.global] and AT.SafeString(_G[sp.global], "")) or sp.fallback
            end
            if slotName == "" then slotName = "部件 #" .. idx end

            table.insert(slots, {
                slotName = slotName,
                equipLoc = equipLoc,
                sortOrder = SLOT_SORT_ORDER[equipLoc] or (20 + idx),
                itemID = itemID,
                itemName = itemName,
                itemLink = itemLink,
                icon = icon,
                quality = quality,
                sourceType = srcType,
                sourceHint = TRANSMOG_SOURCE_LABELS[srcType] or "",
                sourceID = srcID,
                collected = got,
            })
        end
    end
    table.sort(slots, function(a, b)
        if a.collected ~= b.collected then return not a.collected end -- missing pieces FIRST!
        return (a.sortOrder or 99) < (b.sortOrder or 99)
    end)
    return slots
end

function Grudge.PreviewSetInDressingRoom(setID)
    local slots = Grudge.GetSetSlotDetails(setID)
    if AT.UI and AT.UI.PreviewTransmogSet then
        return AT.UI.PreviewTransmogSet(setID, slots)
    end
    return false
end

-- Battle Pets Breakdown: 10 Pet Families + Level 25 + Rare Blue + Tradeable + Icons + Stats
local PET_FAMILIES = {
    [1] = "人型", [2] = "龙类", [3] = "飞行", [4] = "亡灵", [5] = "小动物",
    [6] = "魔法", [7] = "元素", [8] = "野兽", [9] = "水栖", [10] = "机械",
}

function Grudge.GetPetBreakdown(force)
    if petCache and not force then return petCache end
    local out = {
        totalOwned = 0, maxLevel25 = 0, rareBlue = 0, tradeable = 0,
        families = {},
        items = {},
    }
    local famMap = {}
    for i = 1, 10 do
        local f = { id = i, label = PET_FAMILIES[i] or ("家族" .. i), count = 0 }
        out.families[i] = f
        famMap[i] = f
    end

    if C_PetJournal and type(C_PetJournal.GetNumPets) == "function" and type(C_PetJournal.GetPetInfoByIndex) == "function" then
        local numTotal = AT.SafeNumber(AT.SafeCall(C_PetJournal.GetNumPets), 0)
        for idx = 1, math.min(numTotal, 2500) do
            local petID, speciesID, owned, customName, level, favorite, _, speciesName, icon, petType, _, sourceText, desc, _, _, isTradeable =
                AT.SafeCall(C_PetJournal.GetPetInfoByIndex, idx)
            if AT.SafeBool(owned) == true then
                out.totalOwned = out.totalOwned + 1
                local lv = AT.SafeNumber(level, 1)
                if lv >= 25 then out.maxLevel25 = out.maxLevel25 + 1 end
                if AT.SafeBool(isTradeable) then out.tradeable = out.tradeable + 1 end
                local maxHp, power, speed, rarity = 0, 0, 0, 1
                if petID and type(C_PetJournal.GetPetStats) == "function" then
                    local _, mhp, pw, sp, r = AT.SafeCall(C_PetJournal.GetPetStats, petID)
                    maxHp = AT.SafeNumber(mhp, 0)
                    power = AT.SafeNumber(pw, 0)
                    speed = AT.SafeNumber(sp, 0)
                    rarity = AT.SafeNumber(r, 1)
                end
                if rarity >= 4 then out.rareBlue = out.rareBlue + 1 end
                local pt = AT.SafeNumber(petType, 1)
                if famMap[pt] then famMap[pt].count = famMap[pt].count + 1 end

                local nm = AT.SafeString(customName, "")
                if nm == "" then nm = AT.SafeString(speciesName, "战宠") end
                local cleanSrc = AT.SafeString(sourceText, ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|n", " · "):gsub("\n", " · ")
                table.insert(out.items, {
                    petID = petID,
                    speciesID = AT.SafeNumber(speciesID, 0),
                    name = nm,
                    speciesName = AT.SafeString(speciesName, nm),
                    icon = icon,
                    level = lv,
                    rarity = rarity,
                    maxHealth = maxHp,
                    power = power,
                    speed = speed,
                    petType = pt,
                    familyLabel = PET_FAMILIES[pt] or "",
                    sourceText = cleanSrc,
                    desc = AT.SafeString(desc, ""),
                    favorite = AT.SafeBool(favorite) == true,
                    tradeable = AT.SafeBool(isTradeable) == true,
                })
            end
        end
    end
    table.sort(out.families, function(a, b) return a.count > b.count end)
    table.sort(out.items, function(a, b)
        if a.level ~= b.level then return a.level > b.level end
        if a.rarity ~= b.rarity then return a.rarity > b.rarity end
        return (a.name or "") < (b.name or "")
    end)
    petCache = out
    return out
end

