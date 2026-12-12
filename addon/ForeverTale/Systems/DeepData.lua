-- ForeverTale: Lazy On-Demand Deep Analytics, Collection Drill-Down & Alt Inspector Engine (v1.4.0)
-- 100% real WoW Forever 1.60.1 / Classic Era APIs + ForeverTaleDB cross-referenced intelligence.
-- Zero CLEU, zero taint, zero idle OnUpdate, all heavy queries strictly lazy on Level-2/3 drill-down.

local _, AC = ...
local L = AC.L

local DeepData = {}
AC.DeepData = DeepData

local SHEET_SLOTS = {
    { id = 1,  name = "头部" },
    { id = 2,  name = "颈部" },
    { id = 3,  name = "肩部" },
    { id = 15, name = "背部" },
    { id = 5,  name = "胸部" },
    { id = 9,  name = "手腕" },
    { id = 10, name = "手部" },
    { id = 6,  name = "腰部" },
    { id = 7,  name = "腿部" },
    { id = 8,  name = "脚部" },
    { id = 11, name = "戒指" },
    { id = 12, name = "戒指" },
    { id = 13, name = "饰品" },
    { id = 14, name = "饰品" },
    { id = 16, name = "主手" },
    { id = 17, name = "副手" },
    { id = 18, name = "远程" },
}

local MOUNT_SOURCE_LABELS = {
    [1]  = "副本/世界掉落",
    [2]  = "任务奖励",
    [3]  = "商人/声望",
    [4]  = "专业制造",
    [5]  = "宠物对战",
    [6]  = "成就/传承",
    [7]  = "节日活动",
    [8]  = "特殊活动",
    [9]  = "典藏/卡牌",
    [10] = "商城",
    [11] = "探索发现",
    [12] = "其他途径",
}

local TMOG_SOURCE_LABELS = {
    [1] = "首领/副本掉落",
    [2] = "任务奖励",
    [3] = "商人购买",
    [4] = "世界掉落",
    [5] = "成就/传承",
    [6] = "专业制造",
}

local PET_FAMILY_LABELS = {
    [1]  = "人型",
    [2]  = "龙类",
    [3]  = "飞行",
    [4]  = "亡灵",
    [5]  = "小动物",
    [6]  = "魔法",
    [7]  = "元素",
    [8]  = "野兽",
    [9]  = "水栖",
    [10] = "机械",
}

-- Standing thresholds for Classic WoW (cumulative within current standing tier)
local STANDING_CAPS = {
    [1] = 36000, -- Hated
    [2] = 3000,  -- Hostile
    [3] = 3000,  -- Unfriendly
    [4] = 3000,  -- Neutral
    [5] = 6000,  -- Friendly
    [6] = 12000, -- Honored
    [7] = 21000, -- Revered
    [8] = 0,     -- Exalted
}

local lazyCache = {
    mounts = nil,
    pets = nil,
    toys = nil,
    sets = nil,
    wardrobe = {}, -- [catId] = { items, sourceCounts, scannedAt }
}

function DeepData.InvalidateCollectionCaches()
    lazyCache.mounts = nil
    lazyCache.pets = nil
    lazyCache.toys = nil
    lazyCache.sets = nil
    lazyCache.wardrobe = {}
end

local function CleanText(s)
    s = AC.SafeString(s, "")
    s = s:gsub("|T.-|t", "")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", "")
    s = s:gsub("|r", "")
    s = s:gsub("|n", " ")
    s = s:gsub("[\r\n]+", " ")
    return s:match("^%s*(.-)%s*$") or ""
end

local function GetCharDB(charKey)
    if AC.Analytics and AC.Analytics.GetCharacterDB then
        return AC.Analytics.GetCharacterDB(charKey)
    end
    return AC.db, true
end

-- ============================================================================
-- 1. Safe Native In-Game Actions (DressUp, Chat Link, Mount/Pet Summon)
-- ============================================================================

function DeepData.TryDressUp(itemLink, sourceId)
    if type(DressUpItemLink) == "function" and type(itemLink) == "string" and itemLink ~= "" then
        local ok = pcall(DressUpItemLink, itemLink)
        if ok then return true end
    end
    if type(DressUpVisual) == "function" and sourceId and sourceId > 0 then
        local ok = pcall(DressUpVisual, sourceId)
        if ok then return true end
    end
    return false
end

function DeepData.TryInsertChatLink(link)
    if type(link) ~= "string" or link == "" then return false end
    if type(ChatEdit_InsertLink) == "function" then
        local ok, inserted = pcall(ChatEdit_InsertLink, link)
        return ok and inserted == true
    end
    return false
end

function DeepData.SummonMount(mountID)
    if not mountID or mountID <= 0 then return false end
    if type(InCombatLockdown) == "function" and AC.SafeBool(AC.SafeCall(InCombatLockdown)) == true then
        AC.Print(L["战斗中无法召唤坐骑。"])
        return false
    end
    if C_MountJournal and type(C_MountJournal.SummonByID) == "function" then
        local ok = pcall(C_MountJournal.SummonByID, mountID)
        return ok
    end
    return false
end

function DeepData.SummonPet(petID)
    if not petID or petID == "" then return false end
    if type(InCombatLockdown) == "function" and AC.SafeBool(AC.SafeCall(InCombatLockdown)) == true then
        AC.Print(L["战斗中无法召唤小宠物。"])
        return false
    end
    if C_PetJournal and type(C_PetJournal.SummonPetByGUID) == "function" then
        local ok = pcall(C_PetJournal.SummonPetByGUID, petID)
        return ok
    end
    return false
end

-- ============================================================================
-- 2. Alt Character Sheet Snapshot (17 Equipped Slots, Bags & Raid Lockouts)
-- ============================================================================

local function GetItemInfoSafe(linkOrId)
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(fn) ~= "function" or not linkOrId then return nil end
    local ok, name, link, quality, iLvl, _, _, _, _, _, icon = pcall(fn, linkOrId)
    if not ok or not name or not AC.IsSafeValue(name) then return nil end
    local realIlvl = AC.SafeNumber(iLvl, 0)
    local detFn = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
    if type(detFn) == "function" and link then
        local okD, dLvl = pcall(detFn, link)
        if okD and AC.SafeNumber(dLvl, 0) > 0 then
            realIlvl = AC.SafeNumber(dLvl, realIlvl)
        end
    end
    return {
        name = AC.SafeString(name, ""),
        link = AC.SafeString(link, ""),
        quality = AC.SafeNumber(quality, 1),
        itemLevel = realIlvl,
        icon = AC.IsSafeValue(icon) and icon or "Interface\\Icons\\INV_Misc_QuestionMark",
    }
end

function DeepData.CaptureCharSheet()
    if not AC.db then return nil end
    AC.db.charSheet = AC.db.charSheet or {}
    local cs = AC.db.charSheet
    local now = AC.Now()

    -- 1) 17 Equipped Slots
    local equip = {}
    local ilvlSum, ilvlCount = 0, 0
    if type(GetInventoryItemLink) == "function" then
        for _, sl in ipairs(SHEET_SLOTS) do
            local link = AC.SafeString(AC.SafeCall(GetInventoryItemLink, "player", sl.id), "")
            if link ~= "" then
                local itemId = tonumber(link:match("item:(%d+)")) or 0
                local info = GetItemInfoSafe(link)
                local icon = (info and info.icon)
                    or (type(GetInventoryItemTexture) == "function" and AC.SafeCall(GetInventoryItemTexture, "player", sl.id))
                    or "Interface\\Icons\\INV_Misc_QuestionMark"
                local quality = (info and info.quality)
                    or (type(GetInventoryItemQuality) == "function" and AC.SafeNumber(AC.SafeCall(GetInventoryItemQuality, "player", sl.id), 1))
                    or 1
                local name = (info and info.name ~= "" and info.name) or (link:match("%[(.-)%]") or ("Item #" .. tostring(itemId)))
                local ilvl = (info and info.itemLevel) or 0
                if ilvl <= 0 and C_Item and type(C_Item.GetCurrentItemLevel) == "function"
                    and ItemLocation and type(ItemLocation.CreateFromEquipmentSlot) == "function" then
                    local okLoc, loc = pcall(ItemLocation.CreateFromEquipmentSlot, ItemLocation, sl.id)
                    if okLoc and loc then
                        local okLv, curLv = pcall(C_Item.GetCurrentItemLevel, loc)
                        if okLv and AC.SafeNumber(curLv, 0) > 0 then
                            ilvl = AC.SafeNumber(curLv, 0)
                        end
                    end
                end
                if ilvl > 0 and sl.id ~= 4 and sl.id ~= 19 then
                    ilvlSum = ilvlSum + ilvl
                    ilvlCount = ilvlCount + 1
                end
                equip[#equip + 1] = {
                    slotId = sl.id,
                    slotName = sl.name,
                    itemId = itemId,
                    link = link,
                    name = name,
                    icon = AC.IsSafeValue(icon) and icon or "Interface\\Icons\\INV_Misc_QuestionMark",
                    quality = quality,
                    itemLevel = ilvl,
                }
            end
        end
    end
    -- Guard against Forever 1.60.1 logout/loading teardown returning empty equipment slots
    if #equip > 0 or type(cs.equipment) ~= "table" or #cs.equipment == 0 then
        cs.equipment = equip
        cs.avgItemLevel = ilvlCount > 0 and math.floor((ilvlSum / ilvlCount) * 10 + 0.5) / 10 or (cs.avgItemLevel or 0)
    end

    -- 2) Bag Slots (0..4)
    local freeFn = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
    local totalFn = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    if type(freeFn) == "function" and type(totalFn) == "function" then
        local freeSum, totalSum = 0, 0
        for bag = 0, 4 do
            local fSlots = AC.SafeNumber(AC.SafeCall(freeFn, bag), 0)
            local tSlots = AC.SafeNumber(AC.SafeCall(totalFn, bag), 0)
            if tSlots > 0 then
                freeSum = freeSum + fSlots
                totalSum = totalSum + tSlots
            end
        end
        cs.bags = { free = freeSum, total = totalSum }
    end

    -- 3) Active Raid / Dungeon Lockouts (GetSavedInstanceInfo)
    if type(GetNumSavedInstances) == "function" and type(GetSavedInstanceInfo) == "function" then
        local num = AC.SafeNumber(AC.SafeCall(GetNumSavedInstances), 0)
        local locks = {}
        for i = 1, num do
            local name, _, reset, _, locked, extended, _, isRaid, maxPlayers, diffName, numEnc, encProg = AC.SafeCall(GetSavedInstanceInfo, i)
            local cleanName = AC.SafeString(name, "")
            local isLocked = (AC.SafeBool(locked) == true) or (AC.SafeBool(extended) == true)
            local resetSec = AC.SafeNumber(reset, 0)
            if cleanName ~= "" and isLocked and resetSec > 0 then
                locks[#locks + 1] = {
                    name = cleanName,
                    isRaid = AC.SafeBool(isRaid) == true,
                    maxPlayers = AC.SafeNumber(maxPlayers, 0),
                    difficultyName = AC.SafeString(diffName, ""),
                    encounterProgress = AC.SafeNumber(encProg, 0),
                    numEncounters = AC.SafeNumber(numEnc, 0),
                    resetAt = now + resetSec,
                }
            end
        end
        cs.lockouts = locks
    end

    cs.updatedAt = now
    return cs
end

function DeepData.GetAltDossier(charKey)
    local db, isLive = GetCharDB(charKey)
    if not db then return nil end
    if isLive then
        DeepData.CaptureCharSheet()
    end
    local ov = AC.Analytics and AC.Analytics.GetOverview and AC.Analytics.GetOverview(charKey) or {}
    local profSum = AC.Profile and AC.Profile.GetSummary and AC.Profile.GetSummary(charKey) or {}
    local cs = db.charSheet or {}
    local now = AC.Now()

    -- Filter out expired raid lockouts automatically for offline alts!
    local activeLocks = {}
    for _, lk in ipairs(cs.lockouts or {}) do
        if (lk.resetAt or 0) > now then
            activeLocks[#activeLocks + 1] = {
                name = lk.name,
                isRaid = lk.isRaid,
                maxPlayers = lk.maxPlayers or 0,
                difficultyName = lk.difficultyName or "",
                encounterProgress = lk.encounterProgress or 0,
                numEncounters = lk.numEncounters or 0,
                remainingSec = math.max(0, (lk.resetAt or now) - now),
            }
        end
    end

    return {
        charKey = charKey,
        isLive = isLive,
        meta = db.meta or {},
        level = ov.level or (db.summary and db.summary.currentLevel) or 1,
        totalPlayedSec = ov.totalPlayedSec or 0,
        moneyCopper = ov.moneyCopper or 0,
        avgItemLevel = cs.avgItemLevel or 0,
        equipment = cs.equipment or {},
        bags = cs.bags or { free = 0, total = 0 },
        lockouts = activeLocks,
        professions = profSum.professions or {},
        pvp = profSum.pvp or {},
        quests = ov.totalQuests or 0,
        kills = ov.totalKills or 0,
        deaths = ov.totalDeaths or 0,
        updatedAt = cs.updatedAt or 0,
    }
end

-- ============================================================================
-- 3. Armory Deep Scanners: Mounts, Wardrobe (Collected + Missing), Sets, Pets, Toys, Slot Lineage
-- ============================================================================

function DeepData.GetMountsDeep(force)
    if lazyCache.mounts and not force then
        return lazyCache.mounts
    end
    local res = {
        available = false,
        collected = 0,
        total = 0,
        favorites = 0,
        bySource = {},
        byMoveType = {},
        items = {},
    }
    if not (C_MountJournal and type(C_MountJournal.GetMountIDs) == "function" and type(C_MountJournal.GetMountInfoByID) == "function") then
        lazyCache.mounts = res
        return res
    end

    local ok, ids = pcall(C_MountJournal.GetMountIDs)
    if not ok or type(ids) ~= "table" or #ids == 0 then
        lazyCache.mounts = res
        return res
    end

    res.available = true
    local myFac = AC.SafeString(AC.SafeCall(UnitFactionGroup, "player"), "")
    local myFacNum = (myFac == "Horde") and 0 or ((myFac == "Alliance") and 1 or nil)
    local srcMap = {}
    local moveMap = {}

    for _, mid in ipairs(ids) do
        local okI, name, spellId, icon, isActive, isUsable, sourceType, isFavorite, isFactionSpec, factionNum, hideOnChar, isCollected =
            pcall(C_MountJournal.GetMountInfoByID, mid)
        if okI and AC.IsSafeValue(name) and type(name) == "string" and name ~= "" then
            local col = (AC.IsSafeValue(isCollected) and isCollected == true)
            local wrongFac = (AC.IsSafeValue(isFactionSpec) and isFactionSpec == true
                and myFacNum ~= nil and AC.IsSafeValue(factionNum) and factionNum ~= myFacNum)
            local hidden = (not col) and ((AC.IsSafeValue(hideOnChar) and hideOnChar == true) or wrongFac)
            if not hidden then
                res.total = res.total + 1
                if col then res.collected = res.collected + 1 end
                local fav = (AC.IsSafeValue(isFavorite) and isFavorite == true)
                if fav then res.favorites = res.favorites + 1 end

                local st = AC.SafeNumber(sourceType, 12)
                local stKey = MOUNT_SOURCE_LABELS[st] or "其他途径"
                srcMap[stKey] = srcMap[stKey] or { key = stKey, sourceType = st, collected = 0, total = 0 }
                srcMap[stKey].total = srcMap[stKey].total + 1
                if col then srcMap[stKey].collected = srcMap[stKey].collected + 1 end

                local desc, srcText, moveKey, dispId = "", "", "地面坐骑", 0
                if type(C_MountJournal.GetMountInfoExtraByID) == "function" then
                    local okE, cDisp, dTxt, sTxt, _, mType = pcall(C_MountJournal.GetMountInfoExtraByID, mid)
                    if okE then
                        dispId = AC.SafeNumber(cDisp, 0)
                        desc = CleanText(dTxt)
                        srcText = CleanText(sTxt)
                        local mt = AC.SafeNumber(mType, 230)
                        if mt == 247 or mt == 248 or mt == 402 or mt == 424 then
                            moveKey = "飞行坐骑"
                        elseif mt == 231 or mt == 232 or mt == 254 or mt == 407 then
                            moveKey = "水下/两栖"
                        else
                            moveKey = "地面坐骑"
                        end
                    end
                end
                moveMap[moveKey] = moveMap[moveKey] or { key = moveKey, collected = 0, total = 0 }
                moveMap[moveKey].total = moveMap[moveKey].total + 1
                if col then moveMap[moveKey].collected = moveMap[moveKey].collected + 1 end

                res.items[#res.items + 1] = {
                    mountID = mid,
                    id = mid,
                    creatureDisplayID = dispId,
                    name = name,
                    spellId = AC.SafeNumber(spellId, 0),
                    icon = AC.IsSafeValue(icon) and icon or "Interface\\Icons\\Ability_Mount_RidingHorse",
                    isCollected = col,
                    isUsable = AC.IsSafeValue(isUsable) and isUsable == true,
                    isFavorite = fav,
                    sourceType = st,
                    sourceKey = stKey,
                    sourceText = srcText,
                    description = desc,
                    moveKey = moveKey,
                }
            end
        end
    end

    for _, row in pairs(srcMap) do
        row.pct = row.total > 0 and math.floor((row.collected / row.total) * 100 + 0.5) or 0
        res.bySource[#res.bySource + 1] = row
    end
    table.sort(res.bySource, function(a, b)
        if a.total ~= b.total then return a.total > b.total end
        return a.collected > b.collected
    end)

    for _, row in pairs(moveMap) do
        row.pct = row.total > 0 and math.floor((row.collected / row.total) * 100 + 0.5) or 0
        res.byMoveType[#res.byMoveType + 1] = row
    end
    table.sort(res.byMoveType, function(a, b) return a.total > b.total end)

    table.sort(res.items, function(a, b)
        if a.isCollected ~= b.isCollected then return a.isCollected end
        if a.isFavorite ~= b.isFavorite then return a.isFavorite end
        return a.name < b.name
    end)

    lazyCache.mounts = res
    return res
end

function DeepData.GetWardrobeCategoryDeep(catId, force)
    if not catId then return nil end
    if lazyCache.wardrobe[catId] and not force then
        return lazyCache.wardrobe[catId]
    end
    local C = C_TransmogCollection
    local out = {
        available = false,
        catId = catId,
        catName = "",
        collected = 0,
        total = 0,
        pct = 0,
        items = {},
        bySource = {},
    }
    if type(C) ~= "table" or type(C.GetCategoryAppearances) ~= "function" then
        return out
    end
    if type(C.GetCategoryInfo) == "function" then
        local okN, nm = pcall(C.GetCategoryInfo, catId)
        if okN then out.catName = AC.SafeString(nm, "") end
    end

    local okA, apps = pcall(C.GetCategoryAppearances, catId)
    if not okA or type(apps) ~= "table" then
        return out
    end
    out.available = true
    out.total = #apps

    local srcMap = {}
    local cap = math.min(#apps, 360) -- Keep UI responsive while covering Classic categories completely
    for i = 1, #apps do
        local app = apps[i]
        if type(app) == "table" then
            local col = (app.isCollected == true)
            if col then out.collected = out.collected + 1 end
            if i <= cap then
                local vid = app.visualID
                local sourceId, itemId, itemName, itemLink, itemIcon, quality, srcType = 0, 0, "", "", nil, 1, 0
                if vid and type(C.GetAllAppearanceSources) == "function" then
                    local okS, srcs = pcall(C.GetAllAppearanceSources, vid)
                    if okS and type(srcs) == "table" and #srcs > 0 then
                        -- Prefer a collected source if item is collected
                        local chosen = srcs[1]
                        if col and type(C.GetSourceInfo) == "function" then
                            for si = 1, math.min(6, #srcs) do
                                local okI, info = pcall(C.GetSourceInfo, srcs[si])
                                if okI and type(info) == "table" and info.isCollected then
                                    chosen = srcs[si]
                                    break
                                end
                            end
                        end
                        sourceId = chosen or 0
                        if sourceId > 0 and type(C.GetSourceInfo) == "function" then
                            local okI, info = pcall(C.GetSourceInfo, sourceId)
                            if okI and type(info) == "table" then
                                itemId = AC.SafeNumber(info.itemID, 0)
                                itemName = AC.SafeString(info.name, "")
                                quality = AC.SafeNumber(info.quality, 1)
                                srcType = AC.SafeNumber(info.sourceType, 0)
                            end
                        end
                        if sourceId > 0 and type(C.GetAppearanceSourceInfo) == "function" then
                            local okAS, _, _, _, ic, _, lnk = pcall(C.GetAppearanceSourceInfo, sourceId)
                            if okAS then
                                if AC.IsSafeValue(ic) and ic then itemIcon = ic end
                                if AC.IsSafeValue(lnk) and type(lnk) == "string" and lnk ~= "" then itemLink = lnk end
                            end
                        end
                    end
                end
                if itemId > 0 and (itemName == "" or itemLink == "" or not itemIcon) then
                    local gi = GetItemInfoSafe(itemId)
                    if gi then
                        if itemName == "" then itemName = gi.name end
                        if itemLink == "" then itemLink = gi.link end
                        if not itemIcon then itemIcon = gi.icon end
                        if quality <= 1 then quality = gi.quality end
                    end
                end
                if itemName == "" then
                    itemName = (itemId > 0) and ("Item #" .. tostring(itemId)) or ("Appearance #" .. tostring(vid or i))
                end
                local srcKey = TMOG_SOURCE_LABELS[srcType] or "其他途径"
                srcMap[srcKey] = srcMap[srcKey] or { key = srcKey, collected = 0, total = 0 }
                srcMap[srcKey].total = srcMap[srcKey].total + 1
                if col then srcMap[srcKey].collected = srcMap[srcKey].collected + 1 end

                out.items[#out.items + 1] = {
                    visualId = vid or 0,
                    sourceId = sourceId,
                    itemId = itemId,
                    name = itemName,
                    link = itemLink,
                    icon = itemIcon or "Interface\\Icons\\INV_Sword_04",
                    quality = quality,
                    isCollected = col,
                    sourceType = srcType,
                    sourceKey = srcKey,
                }
            end
        end
    end

    out.pct = out.total > 0 and math.floor((out.collected / out.total) * 100 + 0.5) or 0
    for _, sr in pairs(srcMap) do
        out.bySource[#out.bySource + 1] = sr
    end
    table.sort(out.bySource, function(a, b) return a.total > b.total end)

    lazyCache.wardrobe[catId] = out
    return out
end

function DeepData.GetTransmogSetsRadar(force)
    if lazyCache.sets and not force then
        return lazyCache.sets
    end
    local res = { available = false, sets = {}, nearComplete = 0, completed = 0, total = 0 }
    if type(C_TransmogSets) ~= "table" or type(C_TransmogSets.GetAllSets) ~= "function" then
        lazyCache.sets = res
        return res
    end
    local ok, allSets = pcall(C_TransmogSets.GetAllSets)
    if not ok or type(allSets) ~= "table" or #allSets == 0 then
        lazyCache.sets = res
        return res
    end
    res.available = true
    for _, st in ipairs(allSets) do
        if type(st) == "table" and st.setID then
            local pieces = {}
            local col, tot = 0, 0
            if type(C_TransmogSets.GetSetPrimaryAppearances) == "function" then
                local okP, apps = pcall(C_TransmogSets.GetSetPrimaryAppearances, st.setID)
                if okP and type(apps) == "table" then
                    for _, pa in ipairs(apps) do
                        tot = tot + 1
                        local got = (pa.collected == true)
                        if got then col = col + 1 end
                        local pName, pLink, pIcon, pItemId = "", "", nil, 0
                        if pa.appearanceID and C_TransmogCollection and type(C_TransmogCollection.GetSourceInfo) == "function" then
                            local okI, info = pcall(C_TransmogCollection.GetSourceInfo, pa.appearanceID)
                            if okI and type(info) == "table" then
                                pName = AC.SafeString(info.name, "")
                                pItemId = AC.SafeNumber(info.itemID, 0)
                            end
                        end
                        if pItemId > 0 then
                            local gi = GetItemInfoSafe(pItemId)
                            if gi then
                                if pName == "" then pName = gi.name end
                                pLink = gi.link
                                pIcon = gi.icon
                            end
                        end
                        pieces[#pieces + 1] = {
                            sourceId = pa.appearanceID or 0,
                            itemId = pItemId,
                            name = pName ~= "" and pName or ("Piece #" .. tostring(tot)),
                            link = pLink,
                            icon = pIcon or "Interface\\Icons\\INV_Chest_Plate06",
                            collected = got,
                        }
                    end
                end
            end
            if tot > 0 then
                local missing = tot - col
                res.total = res.total + 1
                if missing == 0 then res.completed = res.completed + 1
                elseif missing <= 2 and col > 0 then res.nearComplete = res.nearComplete + 1 end
                res.sets[#res.sets + 1] = {
                    setID = st.setID,
                    name = AC.SafeString(st.name, "Set #" .. tostring(st.setID)),
                    label = AC.SafeString(st.label, ""),
                    collected = col,
                    total = tot,
                    missing = missing,
                    pct = math.floor((col / tot) * 100 + 0.5),
                    pieces = pieces,
                }
            end
        end
    end
    -- Float "missing 1-2 pieces" sets right to the very top!
    table.sort(res.sets, function(a, b)
        local aNear = (a.missing > 0 and a.missing <= 2 and a.collected > 0)
        local bNear = (b.missing > 0 and b.missing <= 2 and b.collected > 0)
        if aNear ~= bNear then return aNear end
        if a.missing == 0 ~= (b.missing == 0) then return a.missing > 0 end
        if a.pct ~= b.pct then return a.pct > b.pct end
        return a.name < b.name
    end)
    lazyCache.sets = res
    return res
end

function DeepData.GetPetsDeep(force)
    if lazyCache.pets and not force then
        return lazyCache.pets
    end
    local res = { available = false, owned = 0, total = 0, tradeable = 0, byFamily = {}, items = {} }
    if not (C_PetJournal and type(C_PetJournal.GetNumPets) == "function" and type(C_PetJournal.GetPetInfoByIndex) == "function") then
        lazyCache.pets = res
        return res
    end
    local okN, numPets, numOwned = pcall(C_PetJournal.GetNumPets)
    if not okN or AC.SafeNumber(numPets, 0) <= 0 then
        lazyCache.pets = res
        return res
    end
    res.available = true
    res.total = AC.SafeNumber(numPets, 0)
    res.owned = AC.SafeNumber(numOwned, 0)

    local famMap = {}
    local seenSpecies = {}
    local scanLim = math.min(res.total, 600)
    for i = 1, scanLim do
        local okP, petID, speciesID, isOwned, customName, level, fav, _, spName, icon, petType, _, srcText, desc, _, _, isTradeable =
            pcall(C_PetJournal.GetPetInfoByIndex, i)
        if okP and AC.IsSafeValue(spName) and type(spName) == "string" and spName ~= "" then
            local owned = (AC.IsSafeValue(isOwned) and isOwned == true)
            local sid = AC.SafeNumber(speciesID, 0)
            local dedupeKey = owned and ("own:" .. AC.SafeString(petID, tostring(i))) or ("sp:" .. tostring(sid))
            if not seenSpecies[dedupeKey] then
                seenSpecies[dedupeKey] = true
                local fIdx = AC.SafeNumber(petType, 0)
                local fKey = PET_FAMILY_LABELS[fIdx] or "其他"
                famMap[fKey] = famMap[fKey] or { key = fKey, owned = 0, total = 0 }
                famMap[fKey].total = famMap[fKey].total + 1
                if owned then famMap[fKey].owned = famMap[fKey].owned + 1 end
                local trd = (AC.IsSafeValue(isTradeable) and isTradeable == true)
                if owned and trd then res.tradeable = res.tradeable + 1 end

                res.items[#res.items + 1] = {
                    petID = AC.SafeString(petID, ""),
                    speciesID = sid,
                    name = (AC.IsSafeValue(customName) and type(customName) == "string" and customName ~= "") and customName or spName,
                    speciesName = spName,
                    icon = AC.IsSafeValue(icon) and icon or "Interface\\Icons\\INV_Box_PetCarrier_01",
                    isOwned = owned,
                    level = AC.SafeNumber(level, 1),
                    isFavorite = AC.IsSafeValue(fav) and fav == true,
                    familyKey = fKey,
                    isTradeable = trd,
                    sourceText = CleanText(srcText),
                    description = CleanText(desc),
                }
            end
        end
    end
    for _, fr in pairs(famMap) do
        res.byFamily[#res.byFamily + 1] = fr
    end
    table.sort(res.byFamily, function(a, b)
        if a.owned ~= b.owned then return a.owned > b.owned end
        return a.total > b.total
    end)
    table.sort(res.items, function(a, b)
        if a.isOwned ~= b.isOwned then return a.isOwned end
        if a.level ~= b.level then return a.level > b.level end
        return a.name < b.name
    end)
    lazyCache.pets = res
    return res
end

function DeepData.GetToysDeep(force)
    if lazyCache.toys and not force then
        return lazyCache.toys
    end
    local res = { available = false, owned = 0, total = 0, items = {} }
    if not (C_ToyBox and type(C_ToyBox.GetNumToys) == "function" and type(C_ToyBox.GetToyFromIndex) == "function") then
        lazyCache.toys = res
        return res
    end
    local num = AC.SafeNumber(AC.SafeCall(C_ToyBox.GetNumToys), 0)
    if num <= 0 then
        lazyCache.toys = res
        return res
    end
    res.available = true
    res.total = num
    local cap = math.min(num, 400)
    for i = 1, cap do
        local itemId = AC.SafeNumber(AC.SafeCall(C_ToyBox.GetToyFromIndex, i), 0)
        if itemId > 0 then
            local has = type(PlayerHasToy) == "function" and (AC.SafeBool(AC.SafeCall(PlayerHasToy, itemId)) == true)
            if has then res.owned = res.owned + 1 end
            local tName, tIcon, tFav = "", nil, false
            if type(C_ToyBox.GetToyInfo) == "function" then
                local okI, _, nm, ic, fav = pcall(C_ToyBox.GetToyInfo, itemId)
                if okI then
                    tName = AC.SafeString(nm, "")
                    if AC.IsSafeValue(ic) then tIcon = ic end
                    tFav = AC.IsSafeValue(fav) and fav == true
                end
            end
            local link = (type(C_ToyBox.GetToyLink) == "function" and AC.SafeString(AC.SafeCall(C_ToyBox.GetToyLink, itemId), "")) or ""
            res.items[#res.items + 1] = {
                itemId = itemId,
                name = tName ~= "" and tName or ("Toy #" .. tostring(itemId)),
                icon = tIcon or "Interface\\Icons\\INV_Misc_Toy_07",
                link = link,
                isOwned = has,
                isFavorite = tFav,
            }
        end
    end
    table.sort(res.items, function(a, b)
        if a.isOwned ~= b.isOwned then return a.isOwned end
        return a.name < b.name
    end)
    lazyCache.toys = res
    return res
end

function DeepData.GetSlotLineage(charKey, slotId)
    local db, isLive = GetCharDB(charKey)
    if not db then
        return { slotId = slotId, slotName = "", items = {}, totalGenerations = 0, minIlvl = 0, maxIlvl = 0, totalKills = 0, totalSec = 0 }
    end
    local slotName = slotId and ((AC.Armory and AC.Armory.GetSlotLabel) and AC.Armory.GetSlotLabel("", slotId) or (L["栏位"] .. tostring(slotId))) or L["全部传家神兵"]
    local byId = {}

    -- 1. Primary source: db.gearCatalog (rich duration, killsWith, firstLevel, originZone)
    for _, rec in pairs(db.gearCatalog or {}) do
        if type(rec) == "table" and (rec.itemId or 0) > 0 and (not slotId or rec.slotId == slotId) then
            local equipped = isLive and AC.Armory and AC.Armory.IsItemEquipped and AC.Armory.IsItemEquipped(rec.itemId) or false
            local wSec = rec.wornSec or rec.equippedSec or 0
            local flv = rec.firstLevel or rec.minLevel or 1
            local llv = math.max(flv, rec.lastLevel or rec.maxLevel or flv)
            byId[rec.itemId] = {
                itemId = rec.itemId,
                slotId = rec.slotId or slotId or 16,
                slotName = rec.slotName or ((AC.Armory and AC.Armory.GetSlotLabel) and AC.Armory.GetSlotLabel("", rec.slotId) or slotName),
                name = rec.name or "?",
                link = rec.link or "",
                icon = rec.icon or "Interface\\Icons\\INV_Sword_04",
                quality = rec.quality or 1,
                itemLevel = rec.itemLevel or 0,
                wornSec = wSec,
                killsWith = rec.killsWith or 0,
                firstLevel = flv,
                lastLevel = llv,
                firstSeenAt = rec.firstSeenAt or 0,
                originZone = rec.originZone or rec.firstZone or "",
                originType = rec.originType or "equip",
                isEquipped = equipped,
            }
        end
    end

    -- 2. Supplemental source: db.levelSnapshots (guarantees weapons captured in Time Mirror snapshots also appear!)
    for lvKey, snap in pairs(db.levelSnapshots or {}) do
        local sLv = tonumber(snap and snap.level or lvKey) or 1
        if type(snap) == "table" and type(snap.slots) == "table" then
            for sId, it in pairs(snap.slots) do
                local nsId = tonumber(sId) or 0
                if (not slotId or nsId == slotId) and type(it) == "table" and (it.itemId or 0) > 0 then
                    local ex = byId[it.itemId]
                    if ex then
                        if sLv < (ex.firstLevel or 99) then ex.firstLevel = sLv end
                        if sLv > (ex.lastLevel or 0) then ex.lastLevel = sLv end
                        if (ex.itemLevel or 0) <= 0 and (it.ilvl or 0) > 0 then ex.itemLevel = it.ilvl end
                        if (ex.originZone or "") == "" and (snap.zone or "") ~= "" then ex.originZone = snap.zone end
                    else
                        local equipped = isLive and AC.Armory and AC.Armory.IsItemEquipped and AC.Armory.IsItemEquipped(it.itemId) or false
                        byId[it.itemId] = {
                            itemId = it.itemId,
                            slotId = nsId,
                            slotName = (AC.Armory and AC.Armory.GetSlotLabel) and AC.Armory.GetSlotLabel("", nsId) or slotName,
                            name = it.name or "?",
                            link = it.link or "",
                            icon = it.icon or "Interface\\Icons\\INV_Sword_04",
                            quality = it.quality or 1,
                            itemLevel = it.ilvl or 0,
                            wornSec = 0,
                            killsWith = 0,
                            firstLevel = sLv,
                            lastLevel = sLv,
                            firstSeenAt = snap.capturedAt or 0,
                            originZone = snap.zone or "",
                            originType = "snapshot",
                            isEquipped = equipped,
                        }
                    end
                end
            end
        end
    end

    -- 3. Supplemental source: current charSheet (ensures currently worn weapon is ALWAYS present)
    local cs = db.charSheet
    if cs and type(cs.equipment) == "table" then
        local curLv = (db.summary and db.summary.currentLevel) or 1
        for _, eq in ipairs(cs.equipment) do
            if (not slotId or eq.slotId == slotId) and (eq.itemId or 0) > 0 then
                local ex = byId[eq.itemId]
                if ex then
                    ex.isEquipped = true
                    if (ex.itemLevel or 0) <= 0 and (eq.itemLevel or 0) > 0 then ex.itemLevel = eq.itemLevel end
                else
                    byId[eq.itemId] = {
                        itemId = eq.itemId,
                        slotId = eq.slotId,
                        slotName = eq.slotName or slotName,
                        name = eq.name or "?",
                        link = eq.link or "",
                        icon = eq.icon or "Interface\\Icons\\INV_Sword_04",
                        quality = eq.quality or 1,
                        itemLevel = eq.itemLevel or 0,
                        wornSec = 0,
                        killsWith = 0,
                        firstLevel = curLv,
                        lastLevel = curLv,
                        firstSeenAt = cs.updatedAt or AC.Now(),
                        originZone = "",
                        originType = "live",
                        isEquipped = true,
                    }
                end
            end
        end
    end

    local items = {}
    for _, row in pairs(byId) do
        -- Enrich missing iLvl via C_Item if available
        if (row.itemLevel or 0) <= 0 and row.link and row.link ~= "" then
            local info = GetItemInfoSafe(row.link)
            if info and (info.itemLevel or 0) > 0 then row.itemLevel = info.itemLevel end
        end
        items[#items + 1] = row
    end

    -- Sort chronologically from Generation 1 (lowest level / earliest seen) -> Latest Generation!
    table.sort(items, function(a, b)
        if (a.firstLevel or 1) ~= (b.firstLevel or 1) then return (a.firstLevel or 1) < (b.firstLevel or 1) end
        if (a.firstSeenAt or 0) ~= (b.firstSeenAt or 0) then return (a.firstSeenAt or 0) < (b.firstSeenAt or 0) end
        if (a.itemLevel or 0) ~= (b.itemLevel or 0) then return (a.itemLevel or 0) < (b.itemLevel or 0) end
        return (a.itemId or 0) < (b.itemId or 0)
    end)

    local minIlvl, maxIlvl, totalKills, totalSec, maxWorn = 9999, 0, 0, 0, 0
    local heirloomItem, currentItem = nil, nil
    local prevIlvl = nil
    for idx, it in ipairs(items) do
        it.generation = idx
        local lv = it.itemLevel or 0
        if lv > 0 then
            if lv < minIlvl then minIlvl = lv end
            if lv > maxIlvl then maxIlvl = lv end
            it.ilvlDelta = prevIlvl and (lv - prevIlvl) or 0
            prevIlvl = lv
        else
            it.ilvlDelta = 0
        end
        totalKills = totalKills + (it.killsWith or 0)
        totalSec = totalSec + (it.wornSec or 0)
        local score = (it.wornSec or 0) + (it.killsWith or 0) * 15
        if score > maxWorn or (not heirloomItem) then
            maxWorn = score
            heirloomItem = it
        end
        if it.isEquipped then
            currentItem = it
        end
    end
    if minIlvl == 9999 then minIlvl = 0 end
    if heirloomItem then heirloomItem.isHeirloom = true end

    return {
        slotId = slotId,
        slotName = slotName,
        items = items,
        totalGenerations = #items,
        minIlvl = minIlvl,
        maxIlvl = maxIlvl,
        totalKills = totalKills,
        totalSec = totalSec,
        heirloomItem = heirloomItem,
        currentItem = currentItem or items[#items],
    }
end

-- ============================================================================
-- 4. Journey Deep Builders: Level Slice, Zone Dossier & Complete Flight Log
-- ============================================================================

function DeepData.GetLevelSlice(charKey, targetLevel)
    local db, isLive = GetCharDB(charKey)
    if not db then return nil end
    targetLevel = tonumber(targetLevel) or 1
    local curLv = (db.summary and db.summary.currentLevel) or 1
    if isLive then
        curLv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), curLv)
    end

    -- Duration for targetLevel: if it matches a completed level, levelHistory entry for (targetLevel + 1) holds targetLevel's duration!
    local durationSec = 0
    local reachedNextAt = 0
    local triggerSource = ""
    local hist = db.levelHistory or {}
    local recentSum, recentCnt = 0, 0
    for i, rec in ipairs(hist) do
        local completedLv = (rec.level or 2) - 1
        if completedLv == targetLevel then
            durationSec = rec.levelPlayedSec or 0
            reachedNextAt = rec.reachedAt or 0
            triggerSource = rec.triggerSource or ""
        end
        if completedLv < targetLevel and completedLv >= targetLevel - 5 and (rec.levelPlayedSec or 0) > 60 then
            recentSum = recentSum + rec.levelPlayedSec
            recentCnt = recentCnt + 1
        end
    end
    if targetLevel == curLv and durationSec == 0 then
        if isLive and AC.GetLivePlayedSeconds then
            durationSec = select(2, AC.GetLivePlayedSeconds())
        else
            durationSec = (db.summary and db.summary.levelPlayedSec) or 0
        end
    end
    local avgRecentSec = recentCnt > 0 and math.floor(recentSum / recentCnt) or 0

    -- Zones visited at targetLevel
    local zMap = {}
    for _, zs in ipairs(db.zoneSessions or {}) do
        if (zs.level or 1) == targetLevel and (zs.activeSeconds or 0) > 0 then
            local zn = zs.zone or L["未知区域"]
            zMap[zn] = (zMap[zn] or 0) + zs.activeSeconds
        end
    end
    if isLive and targetLevel == curLv and AC.state and AC.state.currentZone then
        local cz = AC.state.currentZone
        if cz.zone and (cz.activeSeconds or 0) > 0 then
            zMap[cz.zone] = (zMap[cz.zone] or 0) + cz.activeSeconds
        end
    end
    local zones = {}
    local totalZoneSec = 0
    for zn, sec in pairs(zMap) do
        totalZoneSec = totalZoneSec + sec
        zones[#zones + 1] = { zone = zn, seconds = sec }
    end
    table.sort(zones, function(a, b) return a.seconds > b.seconds end)

    -- Quests, Gear, Gold, Deaths, Flights, Milestones at targetLevel
    local quests = {}
    for _, q in ipairs(db.questEvents or {}) do
        if (q.level or 1) == targetLevel then
            quests[#quests + 1] = q
        end
    end

    local gear = {}
    for _, g in ipairs(db.gearHistory or {}) do
        if (g.level or 1) == targetLevel then
            gear[#gear + 1] = g
        end
    end

    local goldIn, goldOut, goldTx = 0, 0, 0
    for _, gl in ipairs(db.goldLedger or {}) do
        if (gl.level or 1) == targetLevel then
            local d = gl.deltaCopper or 0
            if d > 0 then goldIn = goldIn + d elseif d < 0 then goldOut = goldOut + math.abs(d) end
            goldTx = goldTx + 1
        end
    end

    local deaths = {}
    for _, dr in ipairs(db.deathRecords or {}) do
        if (dr.level or 1) == targetLevel then deaths[#deaths + 1] = dr end
    end

    local flights = {}
    for _, fl in ipairs(db.flightRecords or {}) do
        if (fl.level or 1) == targetLevel then flights[#flights + 1] = fl end
    end

    local milestones = {}
    for _, m in ipairs(db.milestones or {}) do
        if (m.level or 1) == targetLevel then milestones[#milestones + 1] = m end
    end

    local untrackedSec = math.max(0, (durationSec or 0) - (totalZoneSec or 0))
    return {
        level = targetLevel,
        isCurrent = (targetLevel == curLv),
        durationSec = durationSec,
        avgRecentSec = avgRecentSec,
        reachedNextAt = reachedNextAt,
        triggerSource = triggerSource,
        zones = zones,
        totalZoneSec = totalZoneSec,
        untrackedSec = untrackedSec,
        quests = quests,
        gear = gear,
        goldIn = goldIn,
        goldOut = goldOut,
        goldNet = goldIn - goldOut,
        goldTx = goldTx,
        deaths = deaths,
        flights = flights,
        milestones = milestones,
    }
end

function DeepData.GetZoneDossier(charKey, zoneName, mapId)
    local db, isLive = GetCharDB(charKey)
    if not db or not zoneName or zoneName == "" then return nil end

    local totalSec, visits = 0, 0
    local firstAt, lastAt = 0, 0
    local minLv, maxLv = 999, 0

    local function matchZone(z, mid)
        if mapId and mapId > 0 and mid and mid > 0 and mid == mapId then
            return true
        end
        return z == zoneName
    end

    for _, zs in ipairs(db.zoneSessions or {}) do
        if matchZone(zs.zone, zs.mapId) then
            totalSec = totalSec + (zs.activeSeconds or 0)
            visits = visits + 1
            local lv = zs.level or 1
            if lv < minLv then minLv = lv end
            if lv > maxLv then maxLv = lv end
            local ea = zs.enteredAt or 0
            local la = zs.leftAt or ea
            if ea > 0 and (firstAt == 0 or ea < firstAt) then firstAt = ea end
            if la > lastAt then lastAt = la end
        end
    end
    if isLive and AC.state and AC.state.currentZone then
        local cz = AC.state.currentZone
        if matchZone(cz.zone, cz.mapId) then
            totalSec = totalSec + (cz.activeSeconds or 0)
            if visits == 0 then visits = 1 end
            local lv = cz.level or 1
            if lv < minLv then minLv = lv end
            if lv > maxLv then maxLv = lv end
            if cz.enteredAt and (firstAt == 0 or cz.enteredAt < firstAt) then firstAt = cz.enteredAt end
            lastAt = AC.Now()
        end
    end

    local quests = {}
    for _, q in ipairs(db.questEvents or {}) do
        if matchZone(q.zone, q.mapId) then quests[#quests + 1] = q end
    end

    local deaths = {}
    for _, d in ipairs(db.deathRecords or {}) do
        if matchZone(d.zone, d.mapId) then deaths[#deaths + 1] = d end
    end

    local flights = {}
    for _, fl in ipairs(db.flightRecords or {}) do
        if fl.fromZone == zoneName or fl.toZone == zoneName then
            flights[#flights + 1] = fl
        end
    end

    local gearFound = {}
    for _, g in pairs(db.gearCatalog or {}) do
        if type(g) == "table" and g.originZone == zoneName and g.originType ~= "baseline" then
            gearFound[#gearFound + 1] = g
        end
    end
    table.sort(gearFound, function(a, b) return (a.firstSeenAt or 0) > (b.firstSeenAt or 0) end)

    local explore = AC.Heritage and AC.Heritage.GetExploreByZone and AC.Heritage.GetExploreByZone(zoneName) or nil

    return {
        zone = zoneName,
        mapId = mapId or 0,
        totalSec = totalSec,
        visits = visits,
        firstAt = firstAt,
        lastAt = lastAt,
        minLv = (minLv < 999) and minLv or 0,
        maxLv = maxLv,
        quests = quests,
        deaths = deaths,
        flights = flights,
        gearFound = gearFound,
        explore = explore,
    }
end

function DeepData.GetFlightLog(charKey)
    local db = select(1, GetCharDB(charKey))
    if not db then return { flights = {}, routes = {}, totalFlights = 0, totalSeconds = 0, totalCostCopper = 0 } end
    local raw = db.flightRecords or {}
    local flights = {}
    local routeMap = {}
    local totalSec, totalCost = 0, 0
    for i = #raw, 1, -1 do
        local fl = raw[i]
        flights[#flights + 1] = fl
        totalSec = totalSec + (fl.durationSec or 0)
        totalCost = totalCost + (fl.costCopper or 0)
        local key = (fl.fromZone or "?") .. " -> " .. (fl.toZone or "?")
        local r = routeMap[key]
        if not r then
            r = { route = key, count = 0, seconds = 0, cost = 0 }
            routeMap[key] = r
        end
        r.count = r.count + 1
        r.seconds = r.seconds + (fl.durationSec or 0)
        r.cost = r.cost + (fl.costCopper or 0)
    end
    local routes = {}
    for _, r in pairs(routeMap) do routes[#routes + 1] = r end
    table.sort(routes, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.seconds > b.seconds
    end)
    return {
        flights = flights,
        routes = routes,
        totalFlights = #raw,
        totalSeconds = totalSec,
        totalCostCopper = totalCost,
    }
end

-- ============================================================================
-- 5. Gold Ledger Deep Builder (Filterable Transactions + Top Incomes/Expenses)
-- ============================================================================

function DeepData.GetGoldLedgerDeep(charKey, opts)
    opts = opts or {}
    local db = select(1, GetCharDB(charKey))
    if not db then
        return { rows = {}, totalIn = 0, totalOut = 0, net = 0, topIn = {}, topOut = {} }
    end
    local catFilter = opts.category or "all"
    local dirFilter = opts.direction or "all" -- "all" | "in" | "out"
    local lvFilter = opts.level

    -- Index questEvents so BOTH new and historical quest-reward ledger rows resolve exact questId, title & xpReward!
    local questEvents = db.questEvents or {}
    local questById = {}
    for _, qe in ipairs(questEvents) do
        if (qe.questId or 0) > 0 and not questById[qe.questId] then
            questById[qe.questId] = qe
        end
    end
    local usedQuestIdx = {}
    local function FindMatchingQuestEvent(gl)
        if (gl.questId or 0) > 0 then
            return questById[gl.questId]
        end
        local ts = gl.recordedAt or gl.ts or 0
        local amt = gl.deltaCopper or 0
        local bestIdx, bestScore = nil, 999
        for qi, qe in ipairs(questEvents) do
            if not usedQuestIdx[qi] then
                local dt = math.abs(ts - (qe.turnedInAt or 0))
                if dt <= 8 then
                    local exactAmt = (amt > 0 and (qe.copperReward or 0) == amt)
                    local score = dt + (exactAmt and 0 or 100)
                    if score < bestScore then
                        bestScore = score
                        bestIdx = qi
                    end
                end
            end
        end
        if bestIdx then
            usedQuestIdx[bestIdx] = true
            return questEvents[bestIdx]
        end
        return nil
    end

    local raw = AC.GoldHistory(db.goldLedger or {})
    local rows, topIn, topOut = {}, {}, {}
    local totalIn, totalOut = 0, 0

    for i = #raw, 1, -1 do
        local gl = raw[i]
        -- Long legacy rows use ts/delta/balance, compact ones have aliases
        -- once hydrated. Normalize just the rows missing those aliases.
        if gl.deltaCopper == nil or gl.recordedAt == nil then
            gl = AC.MakeGoldRow(AC.GoldRowTime(gl), gl.d or gl.deltaCopper or gl.delta,
                AC.GoldRowBalance(gl), gl.c or gl.category, gl.l or gl.level, gl.z or gl.zone, gl.m or gl.mapId, gl)
        end
        local cat = gl.category or "other"
        if cat == "flight" then cat = "taxi" end
        local d = gl.deltaCopper or 0
        local matchCat = (catFilter == "all") or (cat == catFilter) or (catFilter == "taxi" and gl.category == "flight")
        local matchDir = (dirFilter == "all") or (dirFilter == "in" and d > 0) or (dirFilter == "out" and d < 0)
        local matchLv = (not lvFilter) or ((gl.level or 1) == lvFilter)
        if matchCat and matchDir and matchLv then
            local row = gl
            if cat == "quest" then
                local qe = FindMatchingQuestEvent(gl)
                local qid = (gl.questId and gl.questId > 0) and gl.questId or (qe and qe.questId) or 0
                local qTitle = (type(gl.questTitle) == "string" and gl.questTitle ~= "") and gl.questTitle or (qe and qe.title) or ""
                if qid > 0 and (qTitle == "" or qTitle == L["未知任务"]) and AC.GetQuestTitleSafe then
                    local liveT = AC.GetQuestTitleSafe(qid)
                    if liveT and liveT ~= "" then qTitle = liveT end
                end
                local qXp = (gl.xpReward and gl.xpReward > 0) and gl.xpReward or (qe and qe.xpReward) or 0
                local qAcc = (gl.acceptedAt and gl.acceptedAt > 0) and gl.acceptedAt or (qe and qe.acceptedAt) or 0
                row = {
                    id = gl.id,
                    level = gl.level,
                    mapId = gl.mapId,
                    zone = gl.zone,
                    recordedAt = gl.recordedAt or gl.ts,
                    deltaCopper = gl.deltaCopper,
                    balanceCopper = AC.GoldRowBalance(gl),
                    category = gl.category,
                    questId = qid,
                    questTitle = qTitle,
                    xpReward = qXp,
                    acceptedAt = qAcc,
                }
            end
            if d > 0 then
                totalIn = totalIn + d
                topIn[#topIn + 1] = row
            elseif d < 0 then
                totalOut = totalOut + math.abs(d)
                topOut[#topOut + 1] = row
            end
            rows[#rows + 1] = row
        end
    end

    table.sort(topIn, function(a, b) return (a.deltaCopper or 0) > (b.deltaCopper or 0) end)
    table.sort(topOut, function(a, b) return math.abs(a.deltaCopper or 0) > math.abs(b.deltaCopper or 0) end)
    while #topIn > 8 do table.remove(topIn) end
    while #topOut > 8 do table.remove(topOut) end

    return {
        rows = rows,
        totalIn = totalIn,
        totalOut = totalOut,
        net = totalIn - totalOut,
        topIn = topIn,
        topOut = topOut,
    }
end

-- ============================================================================
-- 6. Life Saga Cross-Referenced Dossiers: Bosses <-> Companions, Rivals, Rep/Prof
-- ============================================================================

function DeepData.GetBossDossier(charKey, bossName)
    local db = select(1, GetCharDB(charKey))
    if not db or not bossName or bossName == "" then return nil end

    local ins = AC.Profile and AC.Profile.GetCareerInsights and AC.Profile.GetCareerInsights(charKey, "daily") or {}
    local bossObj = nil
    local lowTarget = bossName:lower()
    for _, b in ipairs(ins.bosses or {}) do
        local bn = b.boss or b.bossName or ""
        if bn:lower() == lowTarget or bn:lower():find(lowTarget, 1, true) then
            bossObj = b
            break
        end
    end
    bossObj = bossObj or { boss = bossName, dungeon = L["未知副本"], kills = 0, isForever = false }
    local dungeonName = bossObj.dungeon or ""

    -- Local recorded encounter history from milestones
    local encounters = {}
    for i = #(db.milestones or {}), 1, -1 do
        local m = db.milestones[i]
        if m.type == "boss_kill" and m.title and m.title:lower():find(lowTarget, 1, true) then
            encounters[#encounters + 1] = m
        end
    end

    -- Cross-reference Companions who ran this dungeon or slew this boss with you!
    local allies = {}
    for pname, rec in pairs(db.partyTime or {}) do
        local matchedRuns, matchedBosses, latestAt = 0, 0, 0
        for _, r in ipairs(rec.runs or {}) do
            local dMatch = (dungeonName ~= "" and r.dungeon and (r.dungeon == dungeonName or r.dungeon:find(dungeonName, 1, true) or dungeonName:find(r.dungeon, 1, true)))
            local bMatch = false
            for _, bnm in ipairs(r.bossNames or {}) do
                if bnm:lower():find(lowTarget, 1, true) then bMatch = true; break end
            end
            if dMatch or bMatch then
                matchedRuns = matchedRuns + 1
                if bMatch then matchedBosses = matchedBosses + 1 end
                if (r.at or 0) > latestAt then latestAt = r.at or 0 end
            end
        end
        if matchedRuns > 0 then
            allies[#allies + 1] = {
                name = pname,
                className = rec.className or "",
                classToken = rec.classToken or "",
                runs = matchedRuns,
                bosses = matchedBosses,
                lastAt = latestAt,
                note = rec.note or "",
            }
        end
    end
    table.sort(allies, function(a, b)
        if a.runs ~= b.runs then return a.runs > b.runs end
        return a.lastAt > b.lastAt
    end)

    return {
        boss = bossObj.boss or bossName,
        dungeon = dungeonName,
        kills = bossObj.kills or 0,
        isForever = bossObj.isForever == true,
        encounters = encounters,
        allies = allies,
    }
end

function DeepData.GetCompanionDossier(charKey, allyName)
    local db = select(1, GetCharDB(charKey))
    if not db or not allyName or allyName == "" then return nil end
    local rec = db.partyTime and db.partyTime[allyName]
    if not rec then return nil end

    -- Aggregate dungeon frequency
    local dMap = {}
    local runsDesc = {}
    for i = #(rec.runs or {}), 1, -1 do
        local r = rec.runs[i]
        runsDesc[#runsDesc + 1] = r
        local dn = r.dungeon or L["未知副本"]
        local dm = dMap[dn]
        if not dm then
            dm = { dungeon = dn, count = 0, seconds = 0, bosses = 0, lastAt = 0 }
            dMap[dn] = dm
        end
        dm.count = dm.count + 1
        dm.seconds = dm.seconds + (r.seconds or 0)
        dm.bosses = dm.bosses + (r.bosses or 0)
        if (r.at or 0) > dm.lastAt then dm.lastAt = r.at or 0 end
    end
    local byDungeon = {}
    for _, dm in pairs(dMap) do byDungeon[#byDungeon + 1] = dm end
    table.sort(byDungeon, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.seconds > b.seconds
    end)

    -- Cross-alt shared history across ForeverTaleDB.characters
    local altShared = {}
    if ForeverTaleDB and ForeverTaleDB.characters then
        for cKey, cdb in pairs(ForeverTaleDB.characters) do
            if cKey ~= charKey and type(cdb.partyTime) == "table" then
                local arec = cdb.partyTime[allyName]
                if not arec and rec.guid and rec.guid ~= "" then
                    for _, prec in pairs(cdb.partyTime) do
                        if prec.guid == rec.guid then arec = prec; break end
                    end
                end
                if arec then
                    altShared[#altShared + 1] = {
                        charName = (cdb.meta and cdb.meta.name) or cKey,
                        classToken = (cdb.meta and cdb.meta.classToken) or "",
                        seconds = arec.seconds or 0,
                        dungeonRuns = arec.dungeonRuns or 0,
                        lastDungeon = arec.lastDungeon or "",
                    }
                end
            end
        end
    end

    return {
        name = allyName,
        guid = rec.guid or "",
        className = rec.className or "",
        classToken = rec.classToken or "",
        level = rec.level or 0,
        guild = rec.guild or "",
        seconds = rec.seconds or 0,
        firstSeen = rec.firstSeen or rec.lastSeen or 0,
        lastSeen = rec.lastSeen or 0,
        lastZone = rec.lastZone or "",
        lastDungeon = rec.lastDungeon or "",
        lastDungeonAt = rec.lastDungeonAt or 0,
        dungeonRuns = rec.dungeonRuns or 0,
        bossKillsTogether = rec.bossKillsTogether or 0,
        note = rec.note or "",
        byDungeon = byDungeon,
        runs = runsDesc,
        altShared = altShared,
    }
end

function DeepData.GetRivalDossier(charKey, rivalName)
    local db = select(1, GetCharDB(charKey))
    if not db or not rivalName or rivalName == "" then return nil end
    local rec = nil
    local low = rivalName:lower()
    for _, rv in pairs(db.rivals or {}) do
        if rv.name and rv.name:lower() == low then
            rec = rv
            break
        end
    end
    if not rec then return nil end

    local events = {}
    for i = #(db.milestones or {}), 1, -1 do
        local m = db.milestones[i]
        if m.type == "nemesis_revenge" and m.detail and m.detail.rival and m.detail.rival:lower() == low then
            events[#events + 1] = m
        end
    end

    return {
        rival = rec,
        events = events,
        radarEligible = ((rec.deaths or 0) > 0) or (rec.manual == true),
    }
end

function DeepData.GetReputationDossier(charKey, factionName)
    local data = AC.Profile and AC.Profile.GetSummary and AC.Profile.GetSummary(charKey) or {}
    local target = nil
    for _, r in ipairs(data.reputations or {}) do
        if r.name == factionName then target = r; break end
    end
    if not target then return nil end

    local st = target.standing or 4
    local cur = target.cur or 0
    local maxVal = target.max or 1
    local toNext = (st >= 8) and 0 or math.max(0, maxVal - cur)
    local toExalted = toNext
    for tier = st + 1, 7 do
        toExalted = toExalted + (STANDING_CAPS[tier] or 0)
    end

    -- Check if tied to WoW Forever's 4 BG Exalted Heritage challenges
    local linkedHeritage = nil
    local leg = AC.Analytics and AC.Analytics.GetAccountLegacyProgress and AC.Analytics.GetAccountLegacyProgress("all") or nil
    if leg and leg.challenges then
        local bgKeys = {
            { f = { "战歌", "银翼要塞", "warsong", "silverwing" }, h = { "战歌", "warsong" } },
            { f = { "阿拉希", "污染者", "阿拉索", "defilers", "arathor" }, h = { "阿拉希", "arathi" } },
            { f = { "雷矛", "霜狼", "stormpike", "frostwolf" }, h = { "奥特兰克", "alterac" } },
            { f = { "暗矛", "darkspear" }, h = { "暗矛", "darkspear" } },
        }
        local lowF = factionName:lower()
        for _, bk in ipairs(bgKeys) do
            local matchedF = false
            for _, fk in ipairs(bk.f) do
                if lowF:find(fk, 1, true) then matchedF = true; break end
            end
            if matchedF then
                for _, ch in ipairs(leg.challenges) do
                    local lowH = (ch.name or ""):lower()
                    for _, hk in ipairs(bk.h) do
                        if lowH:find(hk, 1, true) then
                            linkedHeritage = ch
                            break
                        end
                    end
                    if linkedHeritage then break end
                end
            end
            if linkedHeritage then break end
        end
    end

    return {
        rep = target,
        standing = st,
        standingLabel = (AC.Profile and AC.Profile.GetStandingLabel) and AC.Profile.GetStandingLabel(st) or L[target.standingLabel or "中立"],
        toNext = toNext,
        toExalted = toExalted,
        linkedHeritage = linkedHeritage,
    }
end

function DeepData.GetProfessionDossier(charKey, profName)
    local data = AC.Profile and AC.Profile.GetSummary and AC.Profile.GetSummary(charKey) or {}
    local target = nil
    for _, pr in ipairs(data.professions or {}) do
        if pr.name == profName then target = pr; break end
    end
    if not target then return nil end

    local linked = {}
    local leg = AC.Analytics and AC.Analytics.GetAccountLegacyProgress and AC.Analytics.GetAccountLegacyProgress("all") or nil
    if leg and leg.challenges then
        local lowP = profName:lower()
        for _, ch in ipairs(leg.challenges) do
            local hay = ((ch.name or "") .. " " .. (ch.desc or "") .. " " .. (ch.catName or "")):lower()
            if hay:find(lowP, 1, true) then
                linked[#linked + 1] = ch
            end
        end
    end

    return {
        prof = target,
        to300 = math.max(0, 300 - (target.rank or 0)),
        linkedChallenges = linked,
    }
end

-- ============================================================================
-- 7. Heritage Dual-Dimension Breakdown (65 Legacy Points Pillars + 43 Zone Atlas)
-- ============================================================================

local PILLAR_ORDER = {
    "职业与等级",
    "专业大师",
    "地下城",
    "团队副本",
    "PvP 荣耀",
    "世界与声望",
}

local function MapToMasterPillar(catName, achName)
    local hay = ((catName or "") .. " " .. (achName or "")):lower()
    -- 1. Dungeons & Raids
    if hay:find("团队", 1, true) or hay:find("团本", 1, true) or hay:find("raid", 1, true) then
        return "团队副本"
    end
    if hay:find("地下城", 1, true) or hay:find("副本", 1, true) or hay:find("dungeon", 1, true) then
        return "地下城"
    end
    -- 2. PvP
    if hay:find("pvp", 1, true) or hay:find("战场", 1, true) or hay:find("荣誉", 1, true)
        or hay:find("战歌", 1, true) or hay:find("阿拉希", 1, true) or hay:find("奥特兰克", 1, true) then
        return "PvP 荣耀"
    end
    -- 3. Professions (all primary & secondary crafting/gathering skills)
    local profKeys = {
        "专业", "锻造", "附魔", "采药", "草药", "炼金", "制皮", "工程", "裁缝", "采矿", "剥皮",
        "烹饪", "钓鱼", "急救", "profession", "blacksmith", "enchant", "herbal", "alchem",
        "leatherwork", "engineer", "tailor", "mining", "skinning", "cooking", "fishing", "first aid",
    }
    for _, pk in ipairs(profKeys) do
        if hay:find(pk, 1, true) then return "专业大师" end
    end
    -- 4. Class Challenges & Leveling
    local classKeys = {
        "职业", "等级", "战士", "圣骑士", "猎人", "潜行者", "牧师", "萨满", "法师", "术士", "德鲁伊",
        "class", "level", "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid",
    }
    for _, ck in ipairs(classKeys) do
        if hay:find(ck, 1, true) then return "职业与等级" end
    end
    -- 5. World, Reputation & General Exploration
    return "世界与声望"
end

function DeepData.GetHeritagePillars()
    local leg = AC.Analytics and AC.Analytics.GetAccountLegacyProgress and AC.Analytics.GetAccountLegacyProgress("all") or nil
    if not leg then
        return { pillars = {}, sprint = {}, ekZones = {}, kalZones = {}, nearZones = {}, summary = {} }
    end

    local pillarMap = {}
    for _, pKey in ipairs(PILLAR_ORDER) do
        pillarMap[pKey] = { key = pKey, name = L[pKey], completed = 0, total = 0, items = {} }
    end
    local sprint = {}
    local ekZones, kalZones, nearZones = {}, {}, {}
    local zoneMeta = (AC.Heritage and AC.Heritage.ZONE_META) or {}

    for _, ch in ipairs(leg.challenges or {}) do
        local isZE = ch.isZoneExplore == true
        local isLP = ch.isLegacyPoint == true
        if isLP then
            local pKey = MapToMasterPillar(ch.catName, ch.name)
            local pm = pillarMap[pKey]
            pm.total = pm.total + 1
            if ch.completed then pm.completed = pm.completed + 1 end
            ch.masterPillar = pKey
            pm.items[#pm.items + 1] = ch

            if (not ch.completed) and (ch.pct or 0) >= 50 then
                sprint[#sprint + 1] = ch
            end
        elseif isZE then
            local zName = ch.zoneName or ch.name
            local meta = zoneMeta[zName]
            local cont = (meta and (meta.c or meta.cont)) or "EK"
            if cont == "KAL" then
                kalZones[#kalZones + 1] = ch
            else
                ekZones[#ekZones + 1] = ch
            end
            local rem = math.max(0, (ch.max or 1) - (ch.cur or 0))
            if (not ch.completed) and rem >= 1 and rem <= 3 then
                nearZones[#nearZones + 1] = ch
            end
        end
    end

    local pillars = {}
    for _, pKey in ipairs(PILLAR_ORDER) do
        local pm = pillarMap[pKey]
        if pm.total > 0 then
            pm.pct = math.floor((pm.completed / pm.total) * 100 + 0.5)
            -- Sort inside pillar: completed -> highest progress -> name
            table.sort(pm.items, function(a, b)
                if (a.completed == true) ~= (b.completed == true) then return a.completed == true end
                if (a.pct or 0) ~= (b.pct or 0) then return (a.pct or 0) > (b.pct or 0) end
                return (a.name or "") < (b.name or "")
            end)
            pillars[#pillars + 1] = pm
        end
    end

    table.sort(sprint, function(a, b) return (a.pct or 0) > (b.pct or 0) end)
    table.sort(nearZones, function(a, b)
        local ra = (a.max or 1) - (a.cur or 0)
        local rb = (b.max or 1) - (b.cur or 0)
        if ra ~= rb then return ra < rb end
        return (a.pct or 0) > (b.pct or 0)
    end)

    return {
        pillars = pillars,
        sprint = sprint,
        ekZones = ekZones,
        kalZones = kalZones,
        nearZones = nearZones,
        summary = leg.summary or {},
    }
end

-- ============================================================================
-- 8. Complete Chronicle Archive + Custom Note Edit + Postcard Featured Quote
-- ============================================================================

local function ClassifyMilestone(m)
    local t = m.type or ""
    if t == "custom_note" then return "note"
    elseif t == "level_up" then return "level"
    elseif t == "boss_kill" then return "boss"
    elseif t == "heritage_explore" or t == "heritage_challenge" or t == "achievement" then return "heritage"
    elseif t == "wealth" or t == "gear_breakthrough" or t == "first_mount" or t == "goal_complete" then return "wealth"
    elseif t == "nemesis_revenge" then return "pvp"
    end
    return "other"
end

function DeepData.GetChronicleArchive(charKey, catFilter, searchText)
    local db = select(1, GetCharDB(charKey))
    if not db then return { rows = {}, counts = {}, featuredQuoteId = nil } end
    catFilter = catFilter or "all"
    local q = (searchText or ""):lower():match("^%s*(.-)%s*$")

    local counts = { all = 0, note = 0, level = 0, boss = 0, heritage = 0, wealth = 0, pvp = 0 }
    local rows = {}
    local ms = db.milestones or {}
    for i = #ms, 1, -1 do
        local m = ms[i]
        local c = ClassifyMilestone(m)
        counts.all = counts.all + 1
        if counts[c] ~= nil then counts[c] = counts[c] + 1 end
        local matchCat = (catFilter == "all") or (c == catFilter)
        local matchSearch = (q == "") or ((m.title or ""):lower():find(q, 1, true) ~= nil)
            or ((m.zone or ""):lower():find(q, 1, true) ~= nil)
        if matchCat and matchSearch then
            rows[#rows + 1] = m
        end
    end

    return {
        rows = rows,
        counts = counts,
        featuredQuoteId = db.summary and db.summary.featuredQuoteId or nil,
    }
end

-- ============================================================================
-- 8. Dungeon World Atlas Aggregator (All 34 Dungeons/Raids + Run Counts + Warband Mode)
-- ============================================================================
local function MatchDungeonNameLoose(candidate, dg)
    if type(candidate) ~= "string" or candidate == "" or not dg then return false end
    local cLow = candidate:lower()
    if candidate == dg.name or (dg.en and cLow == dg.en:lower()) then return true end
    if dg.aliases then
        for _, al in ipairs(dg.aliases) do
            if candidate == al or cLow:find(al:lower(), 1, true) then return true end
        end
    end
    if dg.name and cLow:find(dg.name:lower(), 1, true) then return true end
    if dg.en and cLow:find(dg.en:lower(), 1, true) then return true end
    return false
end

local function ComputeCharDungeonMetrics(charKey, dg, bossByDungeon, bossByName)
    local db = (AC.Analytics and AC.Analytics.GetCharacterDB) and select(1, AC.Analytics.GetCharacterDB(charKey)) or nil
    if not db then
        return { count = 0, officialKills = 0, localEntries = 0, localClears = 0, compRuns = 0, totalSec = 0, lastAt = 0, clearedByLegacy = false, companions = {} }
    end

    -- 1. Official final-boss kill count + local boss kills + Delver legacy guarantee
    local bEntry = (bossByDungeon and bossByDungeon[dg.name]) or (bossByName and bossByName[dg.boss]) or nil
    local officialKills = (bEntry and tonumber(bEntry.kills)) or 0
    local clearedByLegacy = (bEntry and bEntry.clearedByLegacy == true) or false

    -- 2. Persistent LiveScene dungeonStats (entries, clears, totalSec, lastAt)
    local dsMap = type(db.dungeonStats) == "table" and db.dungeonStats or nil
    local ds = dsMap and (dsMap[dg.key] or dsMap[dg.name]) or nil
    local localEntries = (ds and tonumber(ds.entries)) or 0
    local localClears = (ds and tonumber(ds.clears)) or 0
    local totalSec = (ds and tonumber(ds.totalSec)) or 0
    local lastAt = (ds and tonumber(ds.lastAt)) or 0

    -- 3. Companions historical run fallback & top teammates for this dungeon
    local compRuns = 0
    local compList = {}
    local pt = type(db.partyTime) == "table" and db.partyTime or nil
    if pt then
        for allyName, rec in pairs(pt) do
            if type(rec) == "table" then
                local runs = rec.runs or rec.r
                if type(runs) == "table" then
                    local matchedRuns, matchedSec, matchedLast = 0, 0, 0
                    for dName, rInfo in pairs(runs) do
                        if MatchDungeonNameLoose(dName, dg) and type(rInfo) == "table" then
                            local cnt = tonumber(rInfo.count or rInfo.c) or 0
                            matchedRuns = matchedRuns + cnt
                            matchedSec = matchedSec + (tonumber(rInfo.seconds or rInfo.s) or 0)
                            matchedLast = math.max(matchedLast, tonumber(rInfo.lastAt or rInfo.l) or 0)
                        end
                    end
                    if matchedRuns > 0 then
                        if matchedRuns > compRuns then compRuns = matchedRuns end
                        if matchedLast > lastAt then lastAt = matchedLast end
                        if totalSec == 0 and matchedSec > 0 then totalSec = math.max(totalSec, matchedSec) end
                        table.insert(compList, {
                            name = allyName,
                            classToken = rec.classToken or rec.ct or "",
                            runs = matchedRuns,
                            seconds = matchedSec,
                        })
                    end
                end
            end
        end
        table.sort(compList, function(a, b)
            if a.runs ~= b.runs then return a.runs > b.runs end
            return (a.seconds or 0) > (b.seconds or 0)
        end)
    end

    local count = math.max(officialKills, localEntries, localClears, compRuns, clearedByLegacy and 1 or 0)
    return {
        count = count,
        officialKills = officialKills,
        localEntries = localEntries,
        localClears = localClears,
        compRuns = compRuns,
        totalSec = totalSec,
        lastAt = lastAt,
        clearedByLegacy = clearedByLegacy,
        companions = compList,
    }
end

function DeepData.GetDungeonAtlasData(charKey, warbandMode)
    charKey = charKey or (AC.GetSelectedCharKey and AC.GetSelectedCharKey()) or AC.charKey
    local db, isLive = AC.Analytics.GetCharacterDB(charKey)
    local playerLv = (db and db.summary and db.summary.currentLevel) or 1
    if isLive and type(UnitLevel) == "function" then
        playerLv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), playerLv)
    end
    playerLv = math.max(1, playerLv or 1)

    local guides = (AC.Guide and AC.Guide.DUNGEON_GUIDES) or {}
    local Atlas = AC.AtlasData

    -- Pre-build character boss lookup maps (current char always; all chars when warbandMode = true)
    local charKeys = {}
    if warbandMode and ForeverTaleDB and type(ForeverTaleDB.characters) == "table" then
        for ck in pairs(ForeverTaleDB.characters) do
            table.insert(charKeys, ck)
        end
    else
        charKeys[1] = charKey
    end

    local charBossMaps = {}
    for _, ck in ipairs(charKeys) do
        local ins = (AC.Profile and AC.Profile.GetCareerInsights) and AC.Profile.GetCareerInsights(ck, "daily") or nil
        local byD, byB = {}, {}
        for _, b in ipairs((ins and ins.bosses) or {}) do
            if b.dungeon and b.dungeon ~= "" then byD[b.dungeon] = b end
            if b.boss and b.boss ~= "" then byB[b.boss] = b end
        end
        charBossMaps[ck] = { byD = byD, byB = byB }
    end

    -- Active weekly raid lockouts for current selected character
    local lockoutByName = {}
    local sheet = db and db.charSheet
    local now = AC.Now()
    if type(sheet) == "table" and type(sheet.raidLockouts) == "table" then
        for _, lo in ipairs(sheet.raidLockouts) do
            if type(lo) == "table" and (tonumber(lo.expiresAt) or 0) > now then
                lockoutByName[lo.name or ""] = lo
            end
        end
    end

    local items = {}
    local totals = {
        all = 0, cleared = 0, runs = 0,
        ekTotal = 0, ekCleared = 0, ekRuns = 0,
        kalTotal = 0, kalCleared = 0, kalRuns = 0,
        fitTodo = 0,
    }

    for idx, dg in ipairs(guides) do
        local cont = (Atlas and Atlas.GetZoneContinent) and Atlas.GetZoneContinent(dg.zone) or "EK"
        local fitKey = (AC.Guide and AC.Guide.EvaluateDungeonFit)
            and AC.Guide.EvaluateDungeonFit(dg.minLv, dg.maxLv, dg.isRaid == true, playerLv) or "high"
        local lvRangeText = (dg.isRaid == true) and L["Lv.60 团本"]
            or string.format("Lv.%d-%d", dg.minLv or 1, dg.maxLv or 60)

        local sumCount, sumOfficial, sumEntries, sumClears, sumSec, maxLastAt = 0, 0, 0, 0, 0, 0
        local anyLegacy = false
        local primaryComps = {}
        local charBreakdown = {}

        for _, ck in ipairs(charKeys) do
            local bm = charBossMaps[ck]
            local m = ComputeCharDungeonMetrics(ck, dg, bm.byD, bm.byB)
            sumCount = sumCount + m.count
            sumOfficial = sumOfficial + m.officialKills
            sumEntries = sumEntries + m.localEntries
            sumClears = sumClears + m.localClears
            sumSec = sumSec + m.totalSec
            if m.lastAt > maxLastAt then maxLastAt = m.lastAt end
            if m.clearedByLegacy then anyLegacy = true end
            if ck == charKey then
                primaryComps = m.companions
            end
            if m.count > 0 then
                local cdb = ForeverTaleDB and ForeverTaleDB.characters and ForeverTaleDB.characters[ck]
                local cmeta = cdb and cdb.meta or {}
                table.insert(charBreakdown, {
                    charKey = ck,
                    name = cmeta.name or ck,
                    classToken = cmeta.classToken or "",
                    level = (cdb and cdb.summary and cdb.summary.currentLevel) or 1,
                    count = m.count,
                })
            end
        end
        table.sort(charBreakdown, function(a, b) return a.count > b.count end)

        -- Match active raid lockout if raid
        local lockout = nil
        if dg.isRaid then
            for loName, lo in pairs(lockoutByName) do
                if MatchDungeonNameLoose(loName, dg) then
                    lockout = lo
                    break
                end
            end
        end

        local item = {
            idx = idx,
            key = dg.key,
            name = dg.name,
            en = dg.en,
            boss = dg.boss,
            zone = dg.zone,
            cont = cont,
            mapId = dg.mapId,
            x = dg.x,
            y = dg.y,
            minLv = dg.minLv or 1,
            maxLv = dg.maxLv or 60,
            lvRangeText = lvRangeText,
            isRaid = dg.isRaid == true,
            isForever = dg.isForever == true,
            tip = dg.tip or "",
            fitKey = fitKey,
            count = sumCount,
            officialKills = sumOfficial,
            localEntries = sumEntries,
            localClears = sumClears,
            totalSec = sumSec,
            lastAt = maxLastAt,
            clearedByLegacy = anyLegacy,
            companions = primaryComps,
            charBreakdown = charBreakdown,
            lockout = lockout,
        }
        items[#items + 1] = item

        totals.all = totals.all + 1
        totals.runs = totals.runs + sumCount
        if sumCount > 0 then totals.cleared = totals.cleared + 1 end
        if fitKey == "fit" and sumCount == 0 then totals.fitTodo = totals.fitTodo + 1 end
        if cont == "KAL" then
            totals.kalTotal = totals.kalTotal + 1
            totals.kalRuns = totals.kalRuns + sumCount
            if sumCount > 0 then totals.kalCleared = totals.kalCleared + 1 end
        else
            totals.ekTotal = totals.ekTotal + 1
            totals.ekRuns = totals.ekRuns + sumCount
            if sumCount > 0 then totals.ekCleared = totals.ekCleared + 1 end
        end
    end

    return {
        items = items,
        totals = totals,
        playerLv = playerLv,
        warbandMode = warbandMode == true,
        charCount = #charKeys,
    }
end

function AC.EditCustomNote(noteId, newText, previousTitle)
    if not noteId or not AC.db or not AC.db.milestones then return false end
    newText = (newText or ""):match("^%s*(.-)%s*$")
    if newText == "" then return false end
    for _, m in ipairs(AC.db.milestones) do
        if m.type == "custom_note" and m.id == noteId then
            if previousTitle and previousTitle ~= m.title then return false end
            m.title, m.editedAt = newText, AC.Now()
            if AC.MarkDirty then AC.MarkDirty("meta") end
            if AC.RefreshOpenPoster then AC.RefreshOpenPoster() end
            if AC.RefreshUI then AC.RefreshUI() end
            return true
        end
    end
    return false
end

function AC.SetFeaturedQuote(noteId)
    if not AC.db or not AC.db.summary then return false end
    local found = false
    for _, m in ipairs(AC.db.milestones or {}) do
        if m.type == "custom_note" and noteId and m.id == noteId then found = true; break end
    end
    if not found then return false end
    if AC.db.summary.featuredQuoteId == noteId then
        AC.db.summary.featuredQuoteId = nil
    else
        AC.db.summary.featuredQuoteId = noteId
    end
    if AC.MarkDirty then AC.MarkDirty("meta") end
    if AC.RefreshOpenPoster then AC.RefreshOpenPoster() end
    if AC.RefreshUI then AC.RefreshUI() end
    return true
end

-- Passive CharSheet + Raid Lockout capture hooks (zero overhead, throttled!)
local sheetThrottle = false
local function ScheduleSheetCapture()
    if sheetThrottle then return end
    sheetThrottle = true
    local function doCap()
        sheetThrottle = false
        DeepData.CaptureCharSheet()
    end
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(2.0, doCap)
    else
        doCap()
    end
end

AC.RegisterEvent("PLAYER_LOGIN", function()
    if type(RequestRaidInfo) == "function" then
        pcall(RequestRaidInfo)
    end
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(4.0, DeepData.CaptureCharSheet)
    else
        DeepData.CaptureCharSheet()
    end
end)
AC.RegisterEvent("PLAYER_EQUIPMENT_CHANGED", ScheduleSheetCapture)
AC.RegisterEvent("UPDATE_INSTANCE_INFO", ScheduleSheetCapture)
-- Capture cleanly on camp/quit request while world state is still 100% live (avoid Forever 1.60.1 PLAYER_LOGOUT blank API reads)
AC.RegisterEvent("PLAYER_CAMPING", DeepData.CaptureCharSheet)
AC.RegisterEvent("PLAYER_QUITING", DeepData.CaptureCharSheet)
AC.RegisterEvent("NEW_MOUNT_ADDED", DeepData.InvalidateCollectionCaches)
AC.RegisterEvent("TRANSMOG_COLLECTION_UPDATED", DeepData.InvalidateCollectionCaches)
AC.RegisterEvent("NEW_TOY_ADDED", DeepData.InvalidateCollectionCaches)
AC.RegisterEvent("PET_JOURNAL_LIST_UPDATE", DeepData.InvalidateCollectionCaches)
