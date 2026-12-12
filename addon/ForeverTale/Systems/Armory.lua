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
    { id = 4,  name = "衬衣", isWeapon = false },
    { id = 19, name = "战袍", isWeapon = false },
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
local activeDB, pending = nil, {}
local tmogRefreshTimer = nil
local SELF_LOOT_PREFIXES = {}
local SELF_CRAFT_PREFIXES = {}
local lastQuestTurnInAt = 0
local lastBossKill = nil -- { name, at }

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

function Armory.InvalidateDetailsCache()
    tmogCache.detailsCache = {}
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
    SELF_CRAFT_PREFIXES = { "你制造了", "You create:" }
    if type(_G.LOOT_ITEM_CREATED_SELF) == "string" and _G.LOOT_ITEM_CREATED_SELF ~= "" then
        local cp = _G.LOOT_ITEM_CREATED_SELF:match("^(.-)%%")
        if cp and #cp >= 4 then
            table.insert(SELF_CRAFT_PREFIXES, 1, cp)
        end
    end
end
InitSelfLootPrefixes()

local function IsCraftLootMessage(msg)
    if not AC.IsSafeValue(msg) or type(msg) ~= "string" or msg == "" then
        return false
    end
    for i = 1, #SELF_CRAFT_PREFIXES do
        local p = SELF_CRAFT_PREFIXES[i]
        if msg:sub(1, #p) == p then
            return true
        end
    end
    return false
end

local function SafeGetItemInfo(itemOrLink)
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(fn) ~= "function" or not itemOrLink then return nil end
    local name, link, quality, iLevel, _, itemType, itemSubType, _, _, icon = AC.SafeCall(fn, itemOrLink)
    name = AC.SafeString(name, "")
    if name == "" then return nil end
    return {
        name = name,
        link = AC.SafeString(link, ""),
        quality = AC.ReadCounter(quality),
        itemLevel = AC.SafeNumber(iLevel, 0),
        itemType = AC.SafeString(itemType, ""),
        itemSubType = AC.SafeString(itemSubType, ""),
        icon = AC.Readable(icon),
    }
end

local function IsEquippableGearItem(itemId)
    if not itemId or itemId <= 0 then return false end
    local fn = (C_Item and type(C_Item.GetItemInfoInstant) == "function" and C_Item.GetItemInfoInstant)
        or (type(GetItemInfoInstant) == "function" and GetItemInfoInstant)
    if fn then
        local ok, _, _, _, equipLoc, _, classID = pcall(fn, itemId)
        if ok and AC.IsSafeValue(equipLoc) then
            if type(equipLoc) == "string" and equipLoc ~= "" and equipLoc ~= "INVTYPE_BAG" and equipLoc ~= "INVTYPE_QUIVER" then
                return true
            end
            classID = AC.ReadCounter(classID)
            if classID == 2 or classID == 4 then
                return true
            end
            return false
        end
    end
    local info = SafeGetItemInfo(itemId)
    if info and (info.itemType == "武器" or info.itemType == "护甲" or info.itemType == "Weapon" or info.itemType == "Armor") then
        return true
    end
    return false
end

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

local function SafeGetItemIcon(itemId)
    if C_Item and type(C_Item.GetItemIconByID) == "function" then
        local ok, ic = pcall(C_Item.GetItemIconByID, itemId)
        if ok and AC.IsSafeValue(ic) and ic then
            return ic
        end
    end
    if type(GetItemIcon) == "function" then
        local ok, ic = pcall(GetItemIcon, itemId)
        if ok and AC.IsSafeValue(ic) and ic then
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
    return AC.ReadCounter(id) or 0
end

local function ReadSlotValue(fn, slotId)
    if type(fn) ~= "function" then return nil, nil end
    local ok, value = pcall(fn, "player", slotId)
    if not ok or not AC.IsSafeValue(value) then return nil, false end
    return value, true
end

-- Return a positive item ID, zero for an observed empty slot, or nil for an
-- inconclusive read. A missing link alone does not mean the item was removed.
function Armory.ReadInventorySlot(slotId)
    slotId = AC.ReadCounter(slotId)
    if not SLOT_BY_ID[slotId] then return nil end
    local rawId, idOK = ReadSlotValue(GetInventoryItemID, slotId)
    local link, linkOK = ReadSlotValue(GetInventoryItemLink, slotId)
    local tex, texOK = ReadSlotValue(GetInventoryItemTexture, slotId)
    if tex == 0 or tex == "" then tex = nil end
    if tex ~= nil and type(tex) ~= "number" and type(tex) ~= "string" then tex, texOK = nil, false end
    local id, linked = AC.ReadCounter(rawId), ParseItemIdFromLink(link)
    if linked > 0 then
        if id and id > 0 and id ~= linked then return nil, nil, tex end
        return linked, link, tex
    end
    if id and id > 0 then return id, nil, tex end
    if tex ~= nil or idOK == false or linkOK == false or texOK == false
        or (not idOK and not linkOK) or (rawId ~= nil and id ~= 0)
        or (link ~= nil and link ~= "") then return nil, nil, tex end
    return 0
end

local function EnsureGearDB()
    if not AC.db then
        return nil
    end
    if AC.db ~= activeDB then
        activeDB, activeSlots, activeItemSet, pending = AC.db, {}, {}, {}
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
    local isGear = IsEquippableGearItem(itemId)
    local srcKind = "loot"
    local bossNm = nil
    if IsCraftLootMessage(msg) then
        srcKind = "craft"
    elseif (now - lastQuestTurnInAt) <= 3 then
        srcKind = "quest"
    elseif lastBossKill and (now - (lastBossKill.at or 0)) <= 90 then
        srcKind = "boss"
        bossNm = lastBossKill.name
    end

    local prev = db.recentLootOrigins[itemId]
    if prev and isGear and (prev.at or 0) > 0 then
        -- Preserve earliest acquisition timestamp for gear already looted earlier
        prev.lastAt = now
        prev.isGear = true
    else
        db.recentLootOrigins[itemId] = {
            zone = zone or L["艾泽拉斯"],
            level = lv,
            at = now,
            source = srcKind,
            bossName = bossNm,
            isGear = isGear,
        }
    end
    -- Keep recentLootOrigins bounded to 250 items, always evicting non-gear items first so bag/bank gear keeps its date!
    local n = 0
    local oldestNonGearId, oldestNonGearAt = nil, now + 1
    local oldestAnyId, oldestAnyAt = nil, now + 1
    for id, entry in pairs(db.recentLootOrigins) do
        n = n + 1
        local eat = entry.at or 0
        if not entry.isGear and eat < oldestNonGearAt then
            oldestNonGearAt = eat
            oldestNonGearId = id
        end
        if eat < oldestAnyAt then
            oldestAnyAt = eat
            oldestAnyId = id
        end
    end
    if n > 250 then
        local dropId = oldestNonGearId or oldestAnyId
        if dropId then
            db.recentLootOrigins[dropId] = nil
        end
    end
    if AC.LiveScene and AC.LiveScene.OnSelfLoot then
        local q = 0
        if type(msg) == "string" then
            if msg:find("|cffa335ee", 1, true) or msg:find("|cFFA335EE", 1, true) then
                q = 4
            elseif msg:find("|cffff8000", 1, true) or msg:find("|cFFFF8000", 1, true) then
                q = 5
            elseif msg:find("|cff0070dd", 1, true) or msg:find("|cFF0070DD", 1, true) then
                q = 3
            end
        end
        if q == 0 and type(GetItemInfo) == "function" then
            local _, _, iq = AC.SafeCall(GetItemInfo, itemId)
            q = AC.SafeNumber(iq, 0)
        end
        if q >= 3 then
            AC.LiveScene.OnSelfLoot(q)
        end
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

local function Observation(db)
    local _, zone = AC.GetPlayerMapInfo()
    local level = AC.ReadCounter(AC.SafeCall(UnitLevel, "player"))
    if not level or level == 0 then level = (db.summary and db.summary.currentLevel) or 1 end
    return { level = level, zone = zone or L["艾泽拉斯"], at = AC.Now() }
end

local function RecordGearItem(db, slotId, itemId, link, tex, isSwap, observation)
    local slotDef = SLOT_BY_ID[slotId]
    local slotName, isWeapon = slotDef.name, slotDef.isWeapon
    local info = SafeGetItemInfo(link or itemId)
    local lv, zone, now = observation.level, observation.zone, observation.at
    local rec = db.gearCatalog[itemId]
    local quality = AC.ReadCounter(AC.SafeCall(GetInventoryItemQuality, "player", slotId)) or (info and info.quality)
    if not rec then
        local originType = isSwap and "equip" or "baseline"
        local originZone = zone or L["艾泽拉斯"]
        local originLevel = lv
        local originAt = now
        local originBoss = nil
        if isSwap and db.recentLootOrigins and db.recentLootOrigins[itemId] then
            local loot = db.recentLootOrigins[itemId]
            -- Match looted/crafted/quested gear (up to 90 days in bags/bank) so real acquisition time & zone are preserved!
            if loot.at and loot.at > 0 and now >= loot.at and now - loot.at <= 90 * 86400 then
                originType = loot.source or "loot"
                originZone = loot.zone or originZone
                originLevel = loot.level or originLevel
                originAt = math.min(now, loot.at or now)
                originBoss = loot.bossName
            end
        end
        rec = {
            itemId = itemId,
            name = (info and info.name) or (link and link:match("%[(.-)%]")) or (L["物品 #"] .. tostring(itemId)),
            link = link or ("item:" .. tostring(itemId)),
            icon = tex or (info and info.icon) or SafeGetItemIcon(itemId),
            quality = quality or 1,
            itemLevel = (info and info.itemLevel) or 0,
            slotId = slotId,
            slotName = slotName,
            equipType = (info and info.itemSubType ~= "" and info.itemSubType) or slotName,
            isWeapon = isWeapon,
            originType = originType, -- "baseline" | "loot" | "boss" | "quest" | "craft" | "equip"
            bossName = originBoss,
            firstSeenAt = originAt,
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
        rec.lastSeenAt = math.max(now, rec.lastSeenAt or 0)
        rec.itemId = itemId
        if link then
            rec.link = link
            if not rec.name or rec.name == L["物品 #"] .. tostring(itemId) then
                rec.name = link:match("%[(.-)%]") or rec.name
            end
        end
        if quality then rec.quality = quality end
        if tex then rec.icon = tex end
        if info then
            rec.name = info.name
            if not tex and info.icon then rec.icon = info.icon end
            if info.itemLevel and info.itemLevel > 0 then rec.itemLevel = info.itemLevel end
            if info.itemSubType ~= "" then rec.equipType = info.itemSubType end
        end
        if lv < (rec.minLevel or 999) then rec.minLevel = lv end
        if lv > (rec.maxLevel or 0) then rec.maxLevel = lv end
    end

    return rec, info
end

local function FillHistoryItem(row, rec)
    row.name, row.link, row.icon = rec.name, rec.link, rec.icon
    row.quality, row.itemLevel, row.equipType = rec.quality, rec.itemLevel, rec.equipType
end

local function RecordChange(db, slotId, prevId, rec, observation)
    local slot = SLOT_BY_ID[slotId]
    local prev = db.gearCatalog[prevId]
    local row = {
        id = AC.NextEventId(), occurredAt = observation.at, level = observation.level, zone = observation.zone,
        slotId = slotId, slotName = slot.name, isWeapon = slot.isWeapon,
        prevItemId = prevId or 0, prevName = prev and prev.name or "", prevSec = prev and prev.equippedSec or 0,
        itemId = rec and rec.itemId or 0,
    }
    if rec then
        FillHistoryItem(row, rec)
    else
        row.unequipped, row.name = true, L["空槽位"]
        row.icon = prev and prev.icon
    end
    local history = db.gearHistory
    -- A delayed read in one slot can finish after a newer event in another.
    local index = #history + 1
    while index > 1 and (history[index - 1].occurredAt or 0) > row.occurredAt do index = index - 1 end
    table.insert(history, index, row)
    if #history > 150 then table.remove(history, 1) end
    return row
end

-- Some clients invert the second PLAYER_EQUIPMENT_CHANGED argument. Confirm
-- removals from repeated reads and reject a whole inventory going unavailable.
local function OtherSlotsReadable(slotId)
    local others = false
    for id in pairs(activeSlots) do
        if id ~= slotId then
            others = true
            if (Armory.ReadInventorySlot(id) or 0) > 0 then return true end
        end
    end
    return not others
end

local RETRIES = { 0.25, 0.75, 1.5 }
local function ObserveSlot(db, slotId, observation, isSwap, attempt, wasEmpty, historyRow)
    local itemId, link, tex = Armory.ReadInventorySlot(slotId)
    -- Once a change is recorded, a retry may only supply missing details.
    if historyRow and itemId ~= historyRow.itemId then
        pending[slotId] = nil
        return false
    end
    local prevId = activeSlots[slotId]
    local changed, retry = false, false
    if itemId and itemId > 0 then
        local rec, info = RecordGearItem(db, slotId, itemId, link, tex, isSwap, observation)
        changed = itemId ~= prevId
        if changed then
            activeSlots[slotId] = itemId
            if isSwap or prevId then
                historyRow = RecordChange(db, slotId, prevId, rec, observation)
            end
        elseif historyRow and historyRow.itemId == itemId then
            FillHistoryItem(historyRow, rec)
        end
        if not info and attempt == 0 and C_Item and C_Item.RequestLoadItemDataByID then
            AC.SafeCall(C_Item.RequestLoadItemDataByID, itemId)
        end
        -- On the event frame even the old ID may still be visible.
        retry = (isSwap and not changed and not historyRow)
            or (not link and type(GetInventoryItemLink) == "function")
            or (not info and ((C_Item and C_Item.GetItemInfo) or GetItemInfo))
    elseif isSwap then
        if itemId == 0 and prevId and wasEmpty and OtherSlotsReadable(slotId) then
            activeSlots[slotId] = nil
            RecordChange(db, slotId, prevId, nil, observation)
            changed = true
        else
            retry = true
        end
    elseif itemId == nil then
        retry = true
    end
    if retry and RETRIES[attempt + 1] and C_Timer and C_Timer.After then
        pending[slotId] = observation
        C_Timer.After(RETRIES[attempt + 1], function()
            if AC.db == db and pending[slotId] == observation then
                ObserveSlot(db, slotId, observation, isSwap, attempt + 1, itemId == 0, historyRow)
            end
        end)
    else
        pending[slotId] = nil
    end
    if changed and (isSwap or attempt > 0) then
        RebuildActiveItemSet()
        AC.MarkDirty("gear", "stamps")
        if isSwap and AC.RefreshUI then AC.RefreshUI() end
    end
    return changed
end

function Armory.ScanEquippedSlots(isSwap)
    if type(GetInventoryItemLink) ~= "function" and type(GetInventoryItemID) ~= "function" then return end
    local db = EnsureGearDB()
    if not db then return end
    Armory.HealLegacyOrigins(db)
    local observation, changed = Observation(db), false
    for _, slot in ipairs(TRACKED_SLOTS) do
        -- Passive scans cannot turn transiently missing links into removals.
        if isSwap or not pending[slot.id] then
            if ObserveSlot(db, slot.id, observation, isSwap, 0) then changed = true end
        end
    end
    if changed and not isSwap then
        RebuildActiveItemSet()
        AC.MarkDirty("gear", "stamps")
    end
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

AC.RegisterEvent("PLAYER_ENTERING_WORLD", function()
    if AC.db and not next(activeSlots) then Armory.ScanEquippedSlots(false) end
end)

AC.RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function(slotId)
    slotId = AC.ReadCounter(slotId)
    if not SLOT_BY_ID[slotId] then return end
    local db = EnsureGearDB()
    if db then ObserveSlot(db, slotId, Observation(db), true, 0) end
end)

AC.RegisterEvent("CHAT_MSG_LOOT", function(msg)
    Armory.OnLootMessage(msg)
end)

AC.RegisterEvent("QUEST_TURNED_IN", function()
    lastQuestTurnInAt = AC.Now()
end)

AC.RegisterEvent("ENCOUNTER_END", function(_, encounterName, _, _, success)
    if success == 1 and AC.IsSafeValue(encounterName) and type(encounterName) == "string" and encounterName ~= "" then
        lastBossKill = { name = encounterName, at = AC.Now() }
    end
end)

-- ============================================================================
-- 5. Item Tooltip Chronicle Hook (Zero Taint, Forever 1.60.1 TooltipDataProcessor + Classic Fallback)
-- Shows when, where, and at what level any hovered gear was obtained + companionship lifetime!
-- ============================================================================

local ORIGIN_LABEL_KEYS = {
    loot     = "拾取时间：",
    boss     = "首领掉落：",
    quest    = "任务获得：",
    craft    = "打造时间：",
    equip    = "获取时间：",
    baseline = "首次记录：",
}

local function FormatAcquiredTime(ts)
    if not ts or ts <= 0 then return "" end
    return date("%Y-%m-%d %H:%M", ts)
end

-- Query acquisition & lifetime chronicle for any itemId (current char -> bag loot -> Warband alts)
function Armory.GetItemChronicle(itemId)
    itemId = tonumber(itemId) or 0
    if itemId <= 0 then return nil end

    -- 1. Current character equipped/worn gearCatalog
    local db = AC.db
    if db and db.gearCatalog and db.gearCatalog[itemId] then
        local r = db.gearCatalog[itemId]
        return {
            scope = "self_gear",
            originType = r.originType or "equip",
            at = r.firstSeenAt or 0,
            level = r.firstLevel or r.minLevel or 1,
            minLevel = r.minLevel or r.firstLevel or 1,
            maxLevel = r.maxLevel or r.firstLevel or 1,
            zone = r.firstZone or "",
            bossName = r.bossName,
            equippedSec = r.equippedSec or 0,
            killsWith = r.killsWith or 0,
            isEquipped = Armory.IsItemEquipped(itemId),
        }
    end

    -- 2. Current character looted/crafted/quested item sitting in bags/bank (not yet equipped)
    if db and db.recentLootOrigins and db.recentLootOrigins[itemId] then
        local lt = db.recentLootOrigins[itemId]
        if lt.isGear or IsEquippableGearItem(itemId) then
            return {
                scope = "self_bag",
                originType = lt.source or "loot",
                at = lt.at or 0,
                level = lt.level or 1,
                zone = lt.zone or "",
                bossName = lt.bossName,
                equippedSec = 0,
                killsWith = 0,
                isEquipped = false,
            }
        end
    end

    -- 3. Cross-character Warband history (another alt on this account obtained it!)
    if ForeverTaleDB and type(ForeverTaleDB.characters) == "table" then
        local bestAlt, bestAt = nil, math.huge
        for guid, cdb in pairs(ForeverTaleDB.characters) do
            if guid ~= AC.charKey and type(cdb) == "table" then
                local hit = (cdb.gearCatalog and cdb.gearCatalog[itemId])
                    or (cdb.recentLootOrigins and cdb.recentLootOrigins[itemId] and cdb.recentLootOrigins[itemId].isGear and cdb.recentLootOrigins[itemId])
                if hit then
                    local at = hit.firstSeenAt or hit.at or 0
                    if at > 0 and at < bestAt then
                        bestAt = at
                        bestAlt = {
                            scope = "warband_alt",
                            altName = (cdb.meta and cdb.meta.name) or L["小号"],
                            altClass = (cdb.meta and cdb.meta.classToken) or "",
                            originType = hit.originType or hit.source or "equip",
                            at = at,
                            level = hit.firstLevel or hit.level or 1,
                            zone = hit.firstZone or hit.zone or "",
                            equippedSec = hit.equippedSec or 0,
                        }
                    end
                end
            end
        end
        if bestAlt then return bestAlt end
    end

    return nil
end

function Armory.AttachTooltipChronicle(tooltip, itemId)
    if AC.GetSetting and AC.GetSetting("itemTooltipHistory") == false then return false end
    if not tooltip or not itemId or itemId <= 0 then return false end
    if type(tooltip.IsForbidden) == "function" then
        local okF, forb = pcall(tooltip.IsForbidden, tooltip)
        if not okF or forb == true then return false end
    end
    if type(tooltip.AddLine) ~= "function" or type(tooltip.AddDoubleLine) ~= "function" then
        return false
    end

    -- Per-tooltip dedup guard (prevents duplicate lines if multiple tooltip hooks or refreshes fire)
    local curLines = (type(tooltip.NumLines) == "function" and AC.SafeNumber(AC.SafeCall(tooltip.NumLines, tooltip), 0)) or 0
    if tooltip._ftTipItemId == itemId and tooltip._ftTipLineCount and curLines >= tooltip._ftTipLineCount then
        return false
    end

    local chron = Armory.GetItemChronicle(itemId)
    if not chron then
        return false
    end

    local timeStr = FormatAcquiredTime(chron.at)
    local placePart = (chron.zone and chron.zone ~= "")
        and string.format("Lv.%d · %s", chron.level or 1, chron.zone)
        or string.format("Lv.%d", chron.level or 1)
    local whenVal = (timeStr ~= "") and string.format("%s（%s）", timeStr, placePart) or placePart

    tooltip:AddLine(" ")
    if chron.scope == "warband_alt" then
        tooltip:AddLine("|cFFC89B3C★ ForeverTale|r |cFF9E9484· " .. L["战团装备履历"] .. "|r")
        local r, g, b = AC.GetClassColorRGB(chron.altClass)
        tooltip:AddDoubleLine(L["战团成员："], chron.altName or L["小号"], 0.72, 0.68, 0.60, r, g, b)
        tooltip:AddDoubleLine(L[ORIGIN_LABEL_KEYS[chron.originType] or "获取时间："], whenVal, 0.72, 0.68, 0.60, 0.98, 0.88, 0.56)
    else
        tooltip:AddLine("|cFFC89B3C★ ForeverTale|r |cFF9E9484· " .. L["装备履历"] .. "|r")
        local lblKey = ORIGIN_LABEL_KEYS[chron.originType] or "获取时间："
        tooltip:AddDoubleLine(L[lblKey], whenVal, 0.72, 0.68, 0.60, 0.98, 0.88, 0.56)
        if chron.bossName and chron.bossName ~= "" then
            tooltip:AddDoubleLine(L["击败首领："], chron.bossName, 0.72, 0.68, 0.60, 0.50, 0.92, 0.86)
        end
        if chron.scope == "self_bag" then
            tooltip:AddDoubleLine(L["当前状态："], L["收藏于行囊（尚未佩戴）"], 0.72, 0.68, 0.60, 0.50, 0.88, 0.84)
        else
            local parts = {}
            if chron.isEquipped then
                parts[#parts + 1] = L["佩戴中"]
            end
            if (chron.maxLevel or 0) > (chron.minLevel or 0) then
                parts[#parts + 1] = string.format("Lv.%d→%d", chron.minLevel, chron.maxLevel)
            end
            if (chron.equippedSec or 0) >= 60 then
                parts[#parts + 1] = AC.FormatShortDuration(chron.equippedSec)
            end
            if (chron.killsWith or 0) > 0 then
                parts[#parts + 1] = string.format(L["斩敌 %d"], chron.killsWith)
            end
            if #parts > 0 then
                tooltip:AddDoubleLine(L["陪伴历程："], table.concat(parts, " · "), 0.72, 0.68, 0.60, 0.46, 0.92, 0.64)
            end
        end
    end

    tooltip._ftTipItemId = itemId
    tooltip._ftTipLineCount = (type(tooltip.NumLines) == "function" and AC.SafeNumber(AC.SafeCall(tooltip.NumLines, tooltip), 0)) or (curLines + 3)
    return true
end

local function ExtractTooltipItemId(tooltip, data)
    if type(data) == "table" and AC.IsSafeValue(data.id) then
        local n = tonumber(data.id)
        if n and n > 0 then return n end
    end
    if tooltip and type(tooltip.GetItem) == "function" then
        local ok, _, link = pcall(tooltip.GetItem, tooltip)
        if ok and AC.IsSafeValue(link) and type(link) == "string" then
            local id = ParseItemIdFromLink(link)
            if id > 0 then return id end
        end
    end
    return 0
end

local tooltipHookInstalled = false
local function ResetTooltipStamp(tt)
    if tt then
        tt._ftTipItemId = nil
        tt._ftTipLineCount = nil
    end
end

local function HookClearScripts(tt)
    if not tt or tt._ftClearHooked or type(tt.HookScript) ~= "function" then return end
    tt._ftClearHooked = true
    if type(tt.HasScript) ~= "function" or tt:HasScript("OnTooltipCleared") then
        pcall(tt.HookScript, tt, "OnTooltipCleared", ResetTooltipStamp)
    end
    if type(tt.HasScript) ~= "function" or tt:HasScript("OnHide") then
        pcall(tt.HookScript, tt, "OnHide", ResetTooltipStamp)
    end
end

function Armory.InstallItemTooltipHook()
    if tooltipHookInstalled then return end
    tooltipHookInstalled = true

    for _, tt in ipairs({ _G.GameTooltip, _G.ItemRefTooltip, _G.ShoppingTooltip1, _G.ShoppingTooltip2 }) do
        if tt then HookClearScripts(tt) end
    end

    -- 1. Primary: WoW Forever 1.60.1 / Modern native TooltipDataProcessor (zero taint, covers ALL item tooltips!)
    if TooltipDataProcessor and type(TooltipDataProcessor.AddTooltipPostCall) == "function"
        and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
        pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tooltip, data)
            HookClearScripts(tooltip)
            local iid = ExtractTooltipItemId(tooltip, data)
            if iid > 0 then
                Armory.AttachTooltipChronicle(tooltip, iid)
            end
        end)
        return
    end

    -- 2. Classic Era Fallback: OnTooltipSetItem script hook
    for _, tt in ipairs({ _G.GameTooltip, _G.ItemRefTooltip, _G.ShoppingTooltip1, _G.ShoppingTooltip2 }) do
        if tt and type(tt.HookScript) == "function" and (type(tt.HasScript) ~= "function" or tt:HasScript("OnTooltipSetItem")) then
            pcall(tt.HookScript, tt, "OnTooltipSetItem", function(self)
                local iid = ExtractTooltipItemId(self, nil)
                if iid > 0 then
                    Armory.AttachTooltipChronicle(self, iid)
                end
            end)
        end
    end
end

Armory.InstallItemTooltipHook()

local lastAddedSourceId = nil
AC.RegisterEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", function(sourceID)
    if sourceID then
        lastAddedSourceId = sourceID
    end
    if tmogRefreshTimer then
        return
    end
    if C_Timer and C_Timer.After then
        tmogRefreshTimer = true
        C_Timer.After(1.5, function()
            tmogRefreshTimer = nil
            local srcId = lastAddedSourceId
            lastAddedSourceId = nil
            Armory.ScanTransmogCollection(true)
            if AC.Alerts and AC.GetSetting("alertPill") then
                local itemName, itemIcon = nil, nil
                if C_TransmogCollection and C_TransmogCollection.GetSourceInfo and srcId then
                    local ok, info = pcall(C_TransmogCollection.GetSourceInfo, srcId)
                    if ok and type(info) == "table" then
                        if AC.IsSafeValue(info.name) and type(info.name) == "string" and info.name ~= "" then
                            itemName = info.name
                        end
                        local iid = AC.SafeNumber(info.itemID, 0)
                        if iid > 0 then
                            if C_Item and type(C_Item.GetItemIconByID) == "function" then
                                itemIcon = AC.SafeCall(C_Item.GetItemIconByID, iid)
                            elseif type(GetItemIcon) == "function" then
                                itemIcon = AC.SafeCall(GetItemIcon, iid)
                            end
                        end
                    end
                end
                local col = (tmogCache.weaponCollected or 0) + (tmogCache.armorCollected or 0)
                local tot = (tmogCache.weaponTotal or 0) + (tmogCache.armorTotal or 0)
                local countTail = ""
                if tot > 0 then
                    local pct = (col / tot) * 100
                    countTail = string.format(L[" · 已解锁 %d/%d (%.1f%%)"], col, tot, pct)
                elseif col > 0 then
                    countTail = string.format(L[" · 已解锁 %d 件"], col)
                end
                local baseMsg = itemName
                    and (L["兵器谱 +1：收录外观《"] .. itemName .. "》")
                    or L["兵器谱 +1：解锁了新的装备外观！"]
                AC.Alerts.NotifyPill("tmog_add", itemIcon or "Interface\\Icons\\INV_Sword_04", baseMsg .. countTail)
            end
            if AC.Stamps and AC.Stamps.ScheduleCheckTierUps then
                AC.Stamps.ScheduleCheckTierUps(1.0)
            end
            if AC.RefreshUI then AC.RefreshUI() end
        end)
    end
end)
