-- ForeverTale: Armory & Gear Chronicle Engine (v0.9.0)
-- 1) Zero-footprint live scan of Blizzard native C_TransmogCollection (weapons & armor appearances)
-- 2) Passive equipment lifetime tracker (hours worn, level span, kills accompanied — AFK excluded)
-- 3) 1-60 Weapon & Gear Evolution timeline (PLAYER_EQUIPMENT_CHANGED, zero CLEU, zero OnUpdate)

local _, AC = ...
local L = AC.L

local Armory = {}
AC.Armory = Armory

local TRACKED_SLOTS = {
    { id = 16, name = "主手", isWeapon = true },
    { id = 17, name = "副手", isWeapon = true },
    { id = 18, name = "远程", isWeapon = true },
    { id = 1,  name = "头部", isWeapon = false },
    { id = 2,  name = "颈部", isWeapon = false },
    { id = 3,  name = "肩部", isWeapon = false },
    { id = 15, name = "背部", isWeapon = false },
    { id = 5,  name = "胸部", isWeapon = false },
    { id = 9,  name = "手腕", isWeapon = false },
    { id = 10, name = "手部", isWeapon = false },
    { id = 6,  name = "腰部", isWeapon = false },
    { id = 7,  name = "腿部", isWeapon = false },
    { id = 8,  name = "脚部", isWeapon = false },
    { id = 11, name = "戒指", isWeapon = false },
    { id = 12, name = "戒指", isWeapon = false },
    { id = 13, name = "饰品", isWeapon = false },
    { id = 14, name = "饰品", isWeapon = false },
}

local SLOT_BY_ID = {}
for _, s in ipairs(TRACKED_SLOTS) do
    SLOT_BY_ID[s.id] = s
end

local QUALITY_COLORS = {
    [0] = { 0.62, 0.62, 0.62, "|cFF9D9D9D" },
    [1] = { 0.96, 0.96, 0.96, "|cFFFFFFFF" },
    [2] = { 0.12, 1.00, 0.00, "|cFF1EFF00" },
    [3] = { 0.00, 0.56, 0.96, "|cFF0080FF" },
    [4] = { 0.72, 0.34, 0.98, "|cFFA335EE" },
    [5] = { 1.00, 0.50, 0.00, "|cFFFF8000" },
}

function Armory.GetSlotLabel(slotName, slotId)
    if slotName and slotName ~= "" then
        return L[slotName]
    end
    local def = slotId and SLOT_BY_ID[slotId]
    if def then
        return L[def.name]
    end
    return L["栏位"] .. tostring(slotId or "")
end

function Armory.GetQualityColor(q)
    local c = QUALITY_COLORS[q or 1] or QUALITY_COLORS[1]
    return c[1], c[2], c[3], c[4]
end

local tmogCache = {
    scanned = false,
    available = false,
    categories = {},       -- ordered list of { id, name, isWeapon, collected, total, pct, visualIds }
    byId = {},
    weaponCollected = 0,
    weaponTotal = 0,
    armorCollected = 0,
    armorTotal = 0,
    completedCats = 0,
    detailsCache = {},     -- [catId] = { { itemId, name, link, icon, quality, visualId }, ... }
}

-- Active equipped itemIDs per slot for lifetime/evolution tracking
local activeSlots = {} -- [slotId] = itemId
local activeItemSet = {} -- [itemId] = true (O(1) equipped lookup for UI)
local tmogRefreshTimer = nil
local SELF_LOOT_PREFIXES = {}

local function RebuildActiveItemSet()
    activeItemSet = {}
    for _, itemId in pairs(activeSlots) do
        if itemId and itemId > 0 then
            activeItemSet[itemId] = true
        end
    end
end

function Armory.IsItemEquipped(itemId)
    return itemId ~= nil and activeItemSet[itemId] == true
end

local function InitSelfLootPrefixes()
    SELF_LOOT_PREFIXES = {}
    local globals = {
        _G.LOOT_ITEM_SELF,
        _G.LOOT_ITEM_SELF_MULTIPLE,
        _G.LOOT_ITEM_PUSHED_SELF,
        _G.LOOT_ITEM_PUSHED_SELF_MULTIPLE,
        _G.LOOT_ITEM_CREATED_SELF,
    }
    local seen = {}
    for _, tpl in ipairs(globals) do
        if type(tpl) == "string" and tpl ~= "" then
            local prefix = tpl:match("^(.-)%%")
            if prefix and #prefix >= 4 and not seen[prefix] then
                seen[prefix] = true
                table.insert(SELF_LOOT_PREFIXES, prefix)
            end
        end
    end
    if #SELF_LOOT_PREFIXES == 0 then
        SELF_LOOT_PREFIXES = { "你获得了", "你制造了", "You receive loot:", "You receive item:", "You create:" }
    end
end
InitSelfLootPrefixes()

local function IsSelfLootMessage(msg)
    if not AC.IsSafeValue(msg) or type(msg) ~= "string" or msg == "" then
        return false
    end
    for i = 1, #SELF_LOOT_PREFIXES do
        local p = SELF_LOOT_PREFIXES[i]
        if msg:sub(1, #p) == p then
            return true
        end
    end
    return false
end

local function SafeGetItemInfo(itemOrLink)
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(fn) ~= "function" or not itemOrLink then
        return nil
    end
    local ok, name, link, quality, iLevel, _, itemType, itemSubType, _, _, icon = pcall(fn, itemOrLink)
    if not ok or not name or not AC.IsSafeValue(name) then
        return nil
    end
    return {
        name = AC.SafeString(name, ""),
        link = AC.SafeString(link, ""),
        quality = AC.SafeNumber(quality, 1),
        itemLevel = AC.SafeNumber(iLevel, 0),
        itemType = AC.SafeString(itemType, ""),
        itemSubType = AC.SafeString(itemSubType, ""),
        icon = AC.IsSafeValue(icon) and icon or "Interface\\Icons\\INV_Sword_04",
    }
end

local function SafeGetItemIcon(itemId)
    if C_Item and type(C_Item.GetItemIconByID) == "function" then
        local ok, ic = pcall(C_Item.GetItemIconByID, itemId)
        if ok and ic and AC.IsSafeValue(ic) then
            return ic
        end
    end
    if type(GetItemIcon) == "function" then
        local ok, ic = pcall(GetItemIcon, itemId)
        if ok and ic and AC.IsSafeValue(ic) then
            return ic
        end
    end
    return "Interface\\Icons\\INV_Sword_04"
end

local function ParseItemIdFromLink(link)
    if type(link) ~= "string" then
        return 0
    end
    local id = link:match("item:(%d+)")
    return tonumber(id) or 0
end

local function EnsureGearDB()
    if not AC.db then
        return nil
    end
    AC.db.gearCatalog = AC.db.gearCatalog or {}
    AC.db.gearHistory = AC.db.gearHistory or {}
    AC.db.armorySnapshot = AC.db.armorySnapshot or {}
    AC.db.recentLootOrigins = AC.db.recentLootOrigins or {}
    return AC.db
end

-- Retroactively distinguish pre-existing baseline gear (scanned together at initial login)
-- from newly acquired items so legacy saves never show false dungeon/city "looted in" labels.
function Armory.HealLegacyOrigins(db)
    if not db or not db.gearCatalog then
        return 0
    end
    local buckets = {}
    local legacyCount = 0
    for _, rec in pairs(db.gearCatalog) do
        if type(rec) == "table" and not rec.originType then
            legacyCount = legacyCount + 1
            local bKey = math.floor((rec.firstSeenAt or 0) / 5)
            buckets[bKey] = buckets[bKey] or {}
            table.insert(buckets[bKey], rec)
        end
    end
    if legacyCount == 0 then
        return 0
    end
    local healed = 0
    for _, list in pairs(buckets) do
        local isBaselineBatch = (#list >= 3)
        for _, rec in ipairs(list) do
            rec.originType = isBaselineBatch and "baseline" or "equip"
            healed = healed + 1
        end
    end
    return healed
end

function Armory.OnLootMessage(msg)
    if not IsSelfLootMessage(msg) then
        return false
    end
    local itemId = ParseItemIdFromLink(msg)
    if itemId <= 0 then
        return false
    end
    local db = EnsureGearDB()
    if not db then
        return false
    end
    local _, zone = AC.GetPlayerMapInfo()
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (db.summary and db.summary.currentLevel) or 1)
    local now = AC.Now()
    db.recentLootOrigins[itemId] = {
        zone = zone or L["艾泽拉斯"],
        level = lv,
        at = now,
    }
    -- Keep recentLootOrigins bounded to at most 80 recent items
    local n = 0
    local oldestId, oldestAt = nil, now + 1
    for id, entry in pairs(db.recentLootOrigins) do
        n = n + 1
        if (entry.at or 0) < oldestAt then
            oldestAt = entry.at or 0
            oldestId = id
        end
    end
    if n > 80 and oldestId then
        db.recentLootOrigins[oldestId] = nil
    end
    return true
end

-- ============================================================================
-- 1. Live Blizzard Transmog Collection Scan (Zero Static DB, < 2ms)
-- ============================================================================

function Armory.ScanTransmogCollection(force)
    if tmogCache.scanned and not force then
        return tmogCache
    end
    tmogCache.scanned = true
    tmogCache.categories = {}
    tmogCache.byId = {}
    tmogCache.detailsCache = {}
    tmogCache.weaponCollected = 0
    tmogCache.weaponTotal = 0
    tmogCache.armorCollected = 0
    tmogCache.armorTotal = 0
    tmogCache.completedCats = 0

    local C = C_TransmogCollection
    if type(C) ~= "table" or type(C.GetCategoryInfo) ~= "function" then
        tmogCache.available = false
        return tmogCache
    end

    tmogCache.available = true
    local snap = {}

    for catId = 1, 32 do
        local okInfo, name, isWeapon = pcall(C.GetCategoryInfo, catId)
        if okInfo and AC.IsSafeValue(name) and type(name) == "string" and name ~= "" then
            local total, collected = 0, 0

            -- Prefer O(1) zero-allocation counts first (saves ~7 MB vs eager GetCategoryAppearances!)
            if type(C.GetCategoryTotal) == "function" and type(C.GetCategoryCollectedCount) == "function" then
                local okT, t = pcall(C.GetCategoryTotal, catId)
                local okC, c = pcall(C.GetCategoryCollectedCount, catId)
                if okT and AC.IsSafeValue(t) then total = AC.SafeNumber(t, 0) end
                if okC and AC.IsSafeValue(c) then collected = AC.SafeNumber(c, 0) end
            end

            -- Fallback only if O(1) API returned 0 (do NOT retain full apps table in memory!)
            if total == 0 and type(C.GetCategoryAppearances) == "function" then
                local okApps, apps = pcall(C.GetCategoryAppearances, catId)
                if okApps and type(apps) == "table" and #apps > 0 then
                    total = #apps
                    for i = 1, #apps do
                        local app = apps[i]
                        if type(app) == "table" and app.isCollected == true then
                            collected = collected + 1
                        end
                    end
                end
            end

            if total > 0 then
                local isWep = (isWeapon == true) or (catId >= 12)
                local pct = math.floor((collected / total) * 100 + 0.5)
                local entry = {
                    id = catId,
                    name = name,
                    isWeapon = isWep,
                    collected = collected,
                    total = total,
                    pct = pct,
                    visualIds = nil, -- lazily loaded ONLY when user clicks this category!
                }
                table.insert(tmogCache.categories, entry)
                tmogCache.byId[catId] = entry
                if isWep then
                    tmogCache.weaponCollected = tmogCache.weaponCollected + collected
                    tmogCache.weaponTotal = tmogCache.weaponTotal + total
                else
                    tmogCache.armorCollected = tmogCache.armorCollected + collected
                    tmogCache.armorTotal = tmogCache.armorTotal + total
                end
                if collected >= total then
                    tmogCache.completedCats = tmogCache.completedCats + 1
                end
                table.insert(snap, {
                    id = catId,
                    name = name,
                    isWeapon = isWep,
                    collected = collected,
                    total = total,
                    pct = pct,
                })
            end
        end
    end

    table.sort(tmogCache.categories, function(a, b)
        if a.isWeapon ~= b.isWeapon then
            return a.isWeapon
        end
        if a.collected ~= b.collected then
            return a.collected > b.collected
        end
        if a.total ~= b.total then
            return a.total > b.total
        end
        return a.id < b.id
    end)

    -- Persist lightweight snapshot so offline/alt views and Excel export can read it
    local db = EnsureGearDB()
    if db and #snap > 0 then
        db.armorySnapshot = {
            updatedAt = AC.Now(),
            weaponCollected = tmogCache.weaponCollected,
            weaponTotal = tmogCache.weaponTotal,
            armorCollected = tmogCache.armorCollected,
            armorTotal = tmogCache.armorTotal,
            categories = snap,
        }
    end

    return tmogCache
end

function Armory.GetCategoryCollectedItems(catId)
    local cat = tmogCache.byId[catId]
    if not cat then
        return {}
    end
    if tmogCache.detailsCache[catId] then
        return tmogCache.detailsCache[catId]
    end
    local items = {}
    local C = C_TransmogCollection
    local pendingUncached = false

    -- Lazily collect visual IDs for ONLY this single selected category
    if not cat.visualIds and type(C) == "table" and type(C.GetCategoryAppearances) == "function" then
        cat.visualIds = {}
        local okApps, apps = pcall(C.GetCategoryAppearances, catId)
        if okApps and type(apps) == "table" then
            for i = 1, #apps do
                local app = apps[i]
                if type(app) == "table" and app.isCollected == true and app.visualID then
                    table.insert(cat.visualIds, app.visualID)
                    if #cat.visualIds >= 60 then break end
                end
            end
        end
    end

    if type(C) == "table" and type(C.GetAppearanceSources) == "function" then
        local seenItem = {}
        for _, vid in ipairs(cat.visualIds or {}) do
            local okS, sources = pcall(C.GetAppearanceSources, vid)
            if okS and type(sources) == "table" then
                for _, src in ipairs(sources) do
                    if type(src) == "table" and src.isCollected == true and src.itemID and not seenItem[src.itemID] then
                        seenItem[src.itemID] = true
                        local info = SafeGetItemInfo(src.itemID)
                        local rawName = (info and info.name ~= "" and info.name) or AC.SafeString(src.name, "")
                        local hasName = (rawName ~= "")
                        if not hasName then
                            pendingUncached = true
                            if C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
                                pcall(C_Item.RequestLoadItemDataByID, src.itemID)
                            end
                        end
                        local quality = (info and info.quality) or AC.SafeNumber(src.quality, 2)
                        local icon = (info and info.icon) or SafeGetItemIcon(src.itemID)
                        local link = (info and info.link ~= "" and info.link) or ("item:" .. tostring(src.itemID))
                        table.insert(items, {
                            itemId = src.itemID,
                            visualId = vid,
                            name = hasName and rawName or (L["加载中 #"] .. tostring(src.itemID)),
                            hasName = hasName,
                            link = link,
                            icon = icon,
                            quality = quality,
                            itemLevel = info and info.itemLevel or 0,
                        })
                        break -- one representative collected item per unique visual
                    end
                end
            end
        end
    end

    table.sort(items, function(a, b)
        if a.hasName ~= b.hasName then return a.hasName end
        if a.quality ~= b.quality then return a.quality > b.quality end
        if a.itemLevel ~= b.itemLevel then return a.itemLevel > b.itemLevel end
        return a.name < b.name
    end)

    -- Only freeze cache once item names finish loading; re-query briefly if server data is arriving
    if not pendingUncached then
        tmogCache.detailsCache[catId] = items
    else
        C_Timer.After(1.2, function()
            tmogCache.detailsCache[catId] = nil
            if AC.uiFrame and AC.uiFrame:IsShown() and AC.RefreshUI then
                AC.RefreshUI()
            end
        end)
    end
    return items
end

-- ============================================================================
-- 2. Personal Equipment Lifetime & Evolution Tracking (Passive, Zero CLEU)
-- ============================================================================

local function RecordGearItem(slotId, itemLink, isSwap)
    local db = EnsureGearDB()
    if not db or not itemLink or itemLink == "" then
        return nil
    end
    local itemId = ParseItemIdFromLink(itemLink)
    if itemId <= 0 then
        return nil
    end

    local slotDef = SLOT_BY_ID[slotId]
    local slotName = slotDef and slotDef.name or (L["栏位"] .. tostring(slotId))
    local isWeapon = slotDef and slotDef.isWeapon or false
    local info = SafeGetItemInfo(itemLink)
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (db.summary and db.summary.currentLevel) or 1)
    local _, zone = AC.GetPlayerMapInfo()
    local now = AC.Now()

    local rec = db.gearCatalog[itemId]
    local isNewToCatalog = (rec == nil)
    if not rec then
        local originType = isSwap and "equip" or "baseline"
        local originZone = zone or L["艾泽拉斯"]
        local originLevel = lv
        if isSwap and db.recentLootOrigins and db.recentLootOrigins[itemId] then
            local loot = db.recentLootOrigins[itemId]
            -- Match freshly looted gear within 7 days so equipping back in town still credits the real drop zone
            if (now - (loot.at or 0)) <= 7 * 86400 then
                originType = "loot"
                originZone = loot.zone or originZone
                originLevel = loot.level or originLevel
            end
        end
        rec = {
            itemId = itemId,
            name = (info and info.name ~= "" and info.name) or itemLink:match("%[(.-)%]") or (L["物品 #"] .. tostring(itemId)),
            link = itemLink,
            icon = (info and info.icon) or SafeGetItemIcon(itemId),
            quality = (info and info.quality) or 1,
            itemLevel = (info and info.itemLevel) or 0,
            slotId = slotId,
            slotName = slotName,
            equipType = (info and info.itemSubType ~= "" and info.itemSubType) or slotName,
            isWeapon = isWeapon,
            originType = originType, -- "baseline" | "loot" | "equip"
            firstSeenAt = now,
            lastSeenAt = now,
            firstLevel = originLevel,
            minLevel = lv,
            maxLevel = lv,
            firstZone = originZone,
            equippedSec = 0,
            killsWith = 0,
        }
        db.gearCatalog[itemId] = rec
    else
        rec.lastSeenAt = now
        rec.link = itemLink
        if info then
            if info.name ~= "" then rec.name = info.name end
            if info.icon then rec.icon = info.icon end
            if info.quality then rec.quality = info.quality end
            if info.itemLevel and info.itemLevel > 0 then rec.itemLevel = info.itemLevel end
            if info.itemSubType ~= "" then rec.equipType = info.itemSubType end
        end
        if lv < (rec.minLevel or 999) then rec.minLevel = lv end
        if lv > (rec.maxLevel or 0) then rec.maxLevel = lv end
    end

    local prevId = activeSlots[slotId]
    activeSlots[slotId] = itemId
    RebuildActiveItemSet()

    if isSwap and prevId and prevId ~= itemId then
        local prevRec = db.gearCatalog[prevId]
        local shouldLog = isWeapon or (rec.quality or 1) >= 2 or isNewToCatalog
        if shouldLog then
            table.insert(db.gearHistory, {
                id = AC.NextEventId(),
                occurredAt = now,
                level = lv,
                zone = zone or L["艾泽拉斯"],
                slotId = slotId,
                slotName = slotName,
                isWeapon = isWeapon,
                itemId = itemId,
                name = rec.name,
                link = rec.link,
                icon = rec.icon,
                quality = rec.quality,
                equipType = rec.equipType,
                prevItemId = prevId,
                prevName = prevRec and prevRec.name or "",
                prevSec = prevRec and (prevRec.equippedSec or 0) or 0,
            })
            if #db.gearHistory > 150 then
                table.remove(db.gearHistory, 1)
            end
        end
    end

    return rec
end

function Armory.ScanEquippedSlots(isSwap)
    if type(GetInventoryItemLink) ~= "function" then
        return
    end
    local db = EnsureGearDB()
    if db then
        Armory.HealLegacyOrigins(db)
    end
    for _, slot in ipairs(TRACKED_SLOTS) do
        local link = AC.SafeString(AC.SafeCall(GetInventoryItemLink, "player", slot.id), "")
        if link ~= "" then
            RecordGearItem(slot.id, link, isSwap)
        else
            activeSlots[slot.id] = nil
        end
    end
    RebuildActiveItemSet()
end

function Armory.TickEquipped(dt)
    if not dt or dt <= 0 or not AC.db or not AC.db.gearCatalog then
        return
    end
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 1)
    local now = AC.Now()
    local seen = {}
    for _, itemId in pairs(activeSlots) do
        if itemId and not seen[itemId] then
            seen[itemId] = true
            local rec = AC.db.gearCatalog[itemId]
            if rec then
                rec.equippedSec = (rec.equippedSec or 0) + dt
                rec.lastSeenAt = now
                if lv > (rec.maxLevel or 0) then
                    rec.maxLevel = lv
                end
            end
        end
    end
end

function Armory.OnKill()
    if not AC.db or not AC.db.gearCatalog then
        return
    end
    local seen = {}
    for _, itemId in pairs(activeSlots) do
        if itemId and not seen[itemId] then
            seen[itemId] = true
            local rec = AC.db.gearCatalog[itemId]
            if rec then
                rec.killsWith = (rec.killsWith or 0) + 1
            end
        end
    end
end

-- ============================================================================
-- 3. Query API for UI & Analytics
-- ============================================================================

function Armory.GetSummary(charKey)
    local db, isLive = AC.Analytics.GetCharacterDB(charKey)
    if db then
        Armory.HealLegacyOrigins(db)
    end
    if isLive and not tmogCache.scanned then
        Armory.ScanTransmogCollection(false)
    end

    local categories = {}
    local wCol, wTot, aCol, aTot, compCats = 0, 0, 0, 0, 0

    if isLive and tmogCache.available and #tmogCache.categories > 0 then
        categories = tmogCache.categories
        wCol, wTot = tmogCache.weaponCollected, tmogCache.weaponTotal
        aCol, aTot = tmogCache.armorCollected, tmogCache.armorTotal
        compCats = tmogCache.completedCats
    elseif db and db.armorySnapshot and db.armorySnapshot.categories then
        local snap = db.armorySnapshot
        categories = snap.categories or {}
        wCol, wTot = snap.weaponCollected or 0, snap.weaponTotal or 0
        aCol, aTot = snap.armorCollected or 0, snap.armorTotal or 0
        for _, c in ipairs(categories) do
            if (c.total or 0) > 0 and (c.collected or 0) >= c.total then
                compCats = compCats + 1
            end
        end
    end

    local catalogList = {}
    local totalOwned = 0
    local qualityCounts = { [0] = 0, [1] = 0, [2] = 0, [3] = 0, [4] = 0, [5] = 0 }
    if db and db.gearCatalog then
        for _, rec in pairs(db.gearCatalog) do
            totalOwned = totalOwned + 1
            local q = rec.quality or 1
            qualityCounts[q] = (qualityCounts[q] or 0) + 1
            table.insert(catalogList, rec)
        end
    end

    table.sort(catalogList, function(a, b)
        if (a.equippedSec or 0) ~= (b.equippedSec or 0) then
            return (a.equippedSec or 0) > (b.equippedSec or 0)
        end
        if (a.quality or 1) ~= (b.quality or 1) then
            return (a.quality or 1) > (b.quality or 1)
        end
        return (a.firstSeenAt or 0) > (b.firstSeenAt or 0)
    end)

    local history = {}
    if db and db.gearHistory then
        for i = #db.gearHistory, 1, -1 do
            table.insert(history, db.gearHistory[i])
        end
    end

    -- Top weapon by lifetime
    local topWeapon = nil
    for _, rec in ipairs(catalogList) do
        if rec.isWeapon then
            topWeapon = rec
            break
        end
    end

    return {
        isLive = isLive,
        tmogAvailable = (isLive and tmogCache.available) or (#categories > 0),
        weaponCollected = wCol,
        weaponTotal = wTot,
        armorCollected = aCol,
        armorTotal = aTot,
        completedCats = compCats,
        totalOwned = totalOwned,
        qualityCounts = qualityCounts,
        categories = categories,
        lifetimeList = catalogList,
        history = history,
        topWeapon = topWeapon,
    }
end

-- ============================================================================
-- 4. Event Wiring (Strictly Passive, Zero Combat Overhead)
-- ============================================================================

AC.RegisterEvent("PLAYER_LOGIN", function()
    if C_Timer and C_Timer.After then
        C_Timer.After(4, function()
            Armory.ScanEquippedSlots(false)
            Armory.ScanTransmogCollection(true)
        end)
    else
        Armory.ScanEquippedSlots(false)
        Armory.ScanTransmogCollection(true)
    end
end)

AC.RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function(slotId, hasCurrent)
    if not SLOT_BY_ID[slotId] then
        return
    end
    if hasCurrent == false then
        activeSlots[slotId] = nil
        RebuildActiveItemSet()
        return
    end
    if type(GetInventoryItemLink) == "function" then
        local link = AC.SafeString(AC.SafeCall(GetInventoryItemLink, "player", slotId), "")
        if link ~= "" then
            RecordGearItem(slotId, link, true)
            if AC.RefreshUI then AC.RefreshUI() end
        end
    end
end)

AC.RegisterEvent("CHAT_MSG_LOOT", function(msg)
    Armory.OnLootMessage(msg)
end)

AC.RegisterEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", function(sourceID)
    if tmogRefreshTimer then
        return
    end
    if C_Timer and C_Timer.After then
        tmogRefreshTimer = true
        C_Timer.After(1.5, function()
            tmogRefreshTimer = nil
            Armory.ScanTransmogCollection(true)
            if AC.Alerts and AC.GetSetting("alertPill") then
                local itemName = nil
                if C_TransmogCollection and C_TransmogCollection.GetSourceInfo and sourceID then
                    local ok, info = pcall(C_TransmogCollection.GetSourceInfo, sourceID)
                    if ok and type(info) == "table" and AC.IsSafeValue(info.name) then
                        itemName = info.name
                    end
                end
                local msg = itemName and (L["兵器谱 +1：收录外观《"] .. itemName .. "》") or L["兵器谱 +1：解锁了新的装备外观！"]
                AC.Alerts.NotifyPill("tmog_add", "Interface\\Icons\\INV_Sword_04", msg)
            end
            if AC.RefreshUI then AC.RefreshUI() end
        end)
    end
end)
