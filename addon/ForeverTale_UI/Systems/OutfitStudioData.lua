-- ForeverTale: Interactive 3D Transmog & Outfit Studio (v2.0.0)
-- 1) 14-slot clickable C-key paperdoll + giant 360-degree rotatable 3D DressUpModel
-- 2) Pop-up per-slot Equipment Picker with real-time keyword search, collection/worn filters & weapon sub-types
-- 3) 1-click Set Templates (Blizzard C_TransmogSets + Time Mirror Lv.1-60 historical snapshots)
-- 4) Account-wide Saved Outfit Plans (ForeverTaleDB.savedOutfits: save, load, overwrite, delete)
-- Zero CLEU, zero taint, zero idle OnUpdate, 100% real WoW Forever 1.60.1 / Classic APIs.

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local Studio = {}
AC.OutfitStudio = Studio

local CONTENT_W = 854
local CONTENT_H = 600

local function GetC()
    return AC.Charts
end

local function ClearPool(pool)
    if not pool then return end
    for i = 1, #pool do
        if pool[i] and pool[i].Hide then
            pool[i]:Hide()
        end
    end
end

-- ============================================================================
-- 1. 14 Visible Transmog Paperdoll Slots & Blizzard Category Mappings
-- ============================================================================
Studio.LEFT_SLOTS = {
    { id = 1,  name = "头部", short = "头盔" },
    { id = 3,  name = "肩部", short = "护肩" },
    { id = 15, name = "背部", short = "披风" },
    { id = 5,  name = "胸部", short = "胸甲" },
    { id = 4,  name = "衬衣", short = "衬衣" },
    { id = 19, name = "战袍", short = "战袍" },
    { id = 9,  name = "手腕", short = "护腕" },
}

Studio.RIGHT_SLOTS = {
    { id = 10, name = "手部", short = "手套" },
    { id = 6,  name = "腰部", short = "腰带" },
    { id = 7,  name = "腿部", short = "护腿" },
    { id = 8,  name = "脚部", short = "鞋子" },
}

Studio.WEAPON_SLOTS = {
    { id = 16, name = "主手", short = "主手" },
    { id = 17, name = "副手", short = "副手" },
    { id = 18, name = "远程", short = "远程" },
}

Studio.ALL_SLOTS = {}
Studio.SLOT_BY_ID = {}
for _, list in ipairs({ Studio.LEFT_SLOTS, Studio.RIGHT_SLOTS, Studio.WEAPON_SLOTS }) do
    for _, s in ipairs(list) do
        table.insert(Studio.ALL_SLOTS, s)
        Studio.SLOT_BY_ID[s.id] = s
    end
end

-- Visual layering order for DressUpModel:TryOn
local APPLY_ORDER = { 4, 5, 7, 8, 6, 9, 10, 3, 15, 19, 1, 16, 17, 18 }

-- Paperdoll slotId -> Blizzard Enum.TransmogCollectionType IDs
local SLOT_TO_TMOG_CATS = {
    [1]  = { 1 },
    [3]  = { 2 },
    [15] = { 3 },
    [5]  = { 4 },
    [4]  = { 5 },
    [19] = { 6 },
    [9]  = { 7 },
    [10] = { 8 },
    [6]  = { 9 },
    [7]  = { 10 },
    [8]  = { 11 },
    [16] = { 14, 13, 15, 16, 17, 21, 20, 22, 23, 24 },
    [17] = { 18, 19, 14, 13, 15, 16, 17 },
    [18] = { 25, 26, 27, 12 },
}

local TWO_HAND_CATS = { [20] = true, [21] = true, [22] = true, [23] = true, [24] = true }

local TMOG_CAT_TO_SLOT = {
    [1] = 1, [2] = 3, [3] = 15, [4] = 5, [5] = 4, [6] = 19,
    [7] = 9, [8] = 10, [9] = 6, [10] = 7, [11] = 8,
    [12] = 18, [13] = 16, [14] = 16, [15] = 16, [16] = 16, [17] = 16,
    [18] = 17, [19] = 17, [20] = 16, [21] = 16, [22] = 16, [23] = 16, [24] = 16,
    [25] = 18, [26] = 18, [27] = 18, [28] = 16, [29] = 16,
}

local INVTYPE_TO_SLOT = {
    -- Numeric Enum.InventoryType
    [1] = 1, [3] = 3, [4] = 4, [5] = 5, [6] = 6, [7] = 7, [8] = 8,
    [9] = 9, [10] = 10, [13] = 16, [14] = 17, [15] = 18, [16] = 15,
    [17] = 16, [19] = 19, [20] = 5, [21] = 16, [22] = 17, [23] = 17,
    [25] = 18, [26] = 18,
    -- String equipLoc fallback
    INVTYPE_HEAD = 1, INVTYPE_SHOULDER = 3, INVTYPE_BODY = 4, INVTYPE_CHEST = 5,
    INVTYPE_ROBE = 5, INVTYPE_WAIST = 6, INVTYPE_LEGS = 7, INVTYPE_FEET = 8,
    INVTYPE_WRIST = 9, INVTYPE_HAND = 10, INVTYPE_CLOAK = 15,
    INVTYPE_WEAPON = 16, INVTYPE_2HWEAPON = 16, INVTYPE_WEAPONMAINHAND = 16,
    INVTYPE_SHIELD = 17, INVTYPE_HOLDABLE = 17, INVTYPE_WEAPONOFFHAND = 17,
    INVTYPE_RANGED = 18, INVTYPE_RANGEDRIGHT = 18, INVTYPE_THROWN = 18,
    INVTYPE_TABARD = 19,
}

local TMOG_CAT_FALLBACK_NAMES = {
    [1] = "头部", [2] = "肩部", [3] = "背部", [4] = "胸部", [5] = "衬衣", [6] = "战袍",
    [7] = "手腕", [8] = "手部", [9] = "腰部", [10] = "腿部", [11] = "脚部",
    [12] = "魔杖", [13] = "单手斧", [14] = "单手剑", [15] = "单手锤", [16] = "匕首", [17] = "拳套",
    [18] = "盾牌", [19] = "副手物品", [20] = "双手斧", [21] = "双手剑", [22] = "双手锤",
    [23] = "法杖", [24] = "长柄武器", [25] = "弓", [26] = "枪械", [27] = "弩",
}

local TMOG_SOURCE_LABELS = {
    [1] = "副本掉落", [2] = "任务奖励", [3] = "商人出售", [4] = "世界掉落",
    [5] = "成就奖励", [6] = "专业制造", [7] = "节日活动", [8] = "传承典藏",
}

local catCache = {} -- [catId] = { catId, catName, items = {...} }
local slotCatalogCache = {} -- [cacheKey] = merged item list
local setTemplateCache = nil

function Studio.InvalidateCache()
    catCache = {}
    slotCatalogCache = {}
    setTemplateCache = nil
end

local function SafeGetItemBasic(itemOrLink)
    if not itemOrLink or itemOrLink == 0 or itemOrLink == "" then return nil end
    local fn = (C_Item and type(C_Item.GetItemInfo) == "function") and C_Item.GetItemInfo or GetItemInfo
    if type(fn) ~= "function" then return nil end
    local ok, name, link, quality, _, _, _, _, _, equipLoc, icon = pcall(fn, itemOrLink)
    if not ok or not AC.IsSafeValue(name) or type(name) ~= "string" or name == "" then
        return nil
    end
    return {
        name = name,
        link = AC.SafeString(link, ""),
        quality = AC.SafeNumber(quality, 1),
        equipLoc = AC.SafeString(equipLoc, ""),
        icon = AC.IsSafeValue(icon) and icon or nil,
    }
end

local function SafeGetItemIcon(itemId)
    if not itemId or itemId <= 0 then return nil end
    if C_Item and type(C_Item.GetItemIconByID) == "function" then
        local ok, ic = pcall(C_Item.GetItemIconByID, itemId)
        if ok and AC.IsSafeValue(ic) and ic then return ic end
    end
    if type(GetItemIcon) == "function" then
        local ok, ic = pcall(GetItemIcon, itemId)
        if ok and AC.IsSafeValue(ic) and ic then return ic end
    end
    return nil
end

function Studio.CloneSlotItem(it, slotId)
    if type(it) ~= "table" then return nil end
    local sid = slotId or it.slotId or 16
    local iid = tonumber(it.itemId) or 0
    local lnk = (type(it.link) == "string" and it.link ~= "") and it.link or (iid > 0 and ("item:" .. tostring(iid)) or "")
    return {
        slotId = sid,
        sourceId = tonumber(it.sourceId or it.transmogId) or 0,
        itemId = iid,
        catId = tonumber(it.catId) or 0,
        name = AC.SafeString(it.name, iid > 0 and ("Item #" .. tostring(iid)) or L["未知装备"]),
        link = lnk,
        icon = it.icon or SafeGetItemIcon(iid) or "Interface\\Icons\\INV_Sword_04",
        quality = tonumber(it.quality) or 1,
        isCollected = (it.isCollected == true or it.collected == true),
        wasWorn = (it.wasWorn == true),
        sourceKey = it.sourceKey or "",
        isTwoHand = (it.isTwoHand == true) or (TWO_HAND_CATS[tonumber(it.catId) or 0] == true),
    }
end

-- ============================================================================
-- 2. Per-Category Lazy Appearance Scanner & Slot Search Engine
-- ============================================================================
local function ScanTransmogCategory(catId, force)
    if catCache[catId] and not force then
        return catCache[catId]
    end
    local C = C_TransmogCollection
    local out = {
        catId = catId,
        catName = L[TMOG_CAT_FALLBACK_NAMES[catId] or "装备"],
        items = {},
    }
    if type(C) ~= "table" or type(C.GetCategoryAppearances) ~= "function" then
        catCache[catId] = out
        return out
    end
    if type(C.GetCategoryInfo) == "function" then
        local okN, nm = pcall(C.GetCategoryInfo, catId)
        if okN and AC.IsSafeValue(nm) and type(nm) == "string" and nm ~= "" then
            out.catName = nm
        end
    end

    local okA, apps = pcall(C.GetCategoryAppearances, catId)
    if not okA or type(apps) ~= "table" or #apps == 0 then
        catCache[catId] = out
        return out
    end

    local cap = math.min(#apps, 500)
    local is2H = (TWO_HAND_CATS[catId] == true)
    for i = 1, cap do
        local app = apps[i]
        if type(app) == "table" then
            local col = (app.isCollected == true)
            local vid = app.visualID
            local sourceId, itemId, itemName, itemLink, itemIcon, quality, srcType = 0, 0, "", "", nil, 1, 0
            if vid and type(C.GetAllAppearanceSources) == "function" then
                local okS, srcs = pcall(C.GetAllAppearanceSources, vid)
                if okS and type(srcs) == "table" and #srcs > 0 then
                    local chosen = srcs[1]
                    if col and type(C.GetSourceInfo) == "function" then
                        for si = 1, math.min(5, #srcs) do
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
            if itemId > 0 and not itemIcon then
                itemIcon = SafeGetItemIcon(itemId)
            end
            if itemId > 0 and (itemName == "" or itemLink == "") then
                local gi = SafeGetItemBasic(itemId)
                if gi then
                    if itemName == "" then itemName = gi.name end
                    if itemLink == "" then itemLink = gi.link end
                    if not itemIcon and gi.icon then itemIcon = gi.icon end
                    if quality <= 1 then quality = gi.quality end
                end
            end
            if itemName == "" then
                itemName = (itemId > 0) and ("Item #" .. tostring(itemId)) or ("Appearance #" .. tostring(vid or i))
            end
            if itemLink == "" and itemId > 0 then
                itemLink = "item:" .. tostring(itemId)
            end
            local srcLabel = L[TMOG_SOURCE_LABELS[srcType] or "其他途径"]
            out.items[#out.items + 1] = {
                visualId = vid or 0,
                sourceId = sourceId,
                itemId = itemId,
                catId = catId,
                catName = out.catName,
                name = itemName,
                link = itemLink,
                icon = itemIcon or "Interface\\Icons\\INV_Sword_04",
                quality = quality,
                isCollected = col,
                wasWorn = false,
                sourceKey = srcLabel,
                isTwoHand = is2H,
                _hay = (itemName .. " " .. srcLabel .. " " .. out.catName):lower(),
            }
        end
    end

    catCache[catId] = out
    return out
end

-- O(1) lightweight weapon sub-category lookup: NEVER scans 5,000 appearances just to render pill buttons!
function Studio.GetSlotSubCategories(slotId)
    local cats = SLOT_TO_TMOG_CATS[slotId] or {}
    if #cats <= 1 then return {} end
    local C = C_TransmogCollection
    local res = {}
    for _, cid in ipairs(cats) do
        local total = 0
        local cname = L[TMOG_CAT_FALLBACK_NAMES[cid] or "装备"]
        if type(C) == "table" then
            if type(C.GetCategoryInfo) == "function" then
                local okN, nm = pcall(C.GetCategoryInfo, cid)
                if okN and AC.IsSafeValue(nm) and type(nm) == "string" and nm ~= "" then
                    cname = nm
                end
            end
            if type(C.GetCategoryTotal) == "function" then
                local okT, t = pcall(C.GetCategoryTotal, cid)
                if okT and AC.IsSafeValue(t) then total = AC.SafeNumber(t, 0) end
            end
        end
        if total == 0 and catCache[cid] then
            total = #(catCache[cid].items or {})
        end
        if total > 0 or type(C) ~= "table" then
            table.insert(res, { id = cid, name = cname, count = total })
        end
    end
    return res
end

-- Build merged searchable catalog for a given slotId (cached to eliminate per-keystroke table churn!)
function Studio.GetSlotCatalog(slotId, subCatId, charKey, force)
    local subKey = tonumber(subCatId) or 0
    local cacheKey = tostring(slotId or 0) .. ":" .. tostring(subKey) .. ":" .. tostring(charKey or "")
    if not force and slotCatalogCache[cacheKey] then
        return slotCatalogCache[cacheKey]
    end

    local cats = SLOT_TO_TMOG_CATS[slotId] or {}
    local merged = {}
    local byItemId = {}
    local bySourceId = {}

    local function addItem(it, fromWorn)
        if not it then return end
        local iid = tonumber(it.itemId) or 0
        local sid = tonumber(it.sourceId) or 0
        local ex = (sid > 0 and bySourceId[sid]) or (iid > 0 and byItemId[iid])
        if ex then
            if fromWorn then ex.wasWorn = true; ex.isCollected = true end
            if (ex.link == "" or ex.link:sub(1, 5) == "item:") and type(it.link) == "string" and it.link:find("|H", 1, true) then
                ex.link = it.link
            end
            return
        end
        local copy = Studio.CloneSlotItem(it, slotId)
        copy.catName = it.catName or L[TMOG_CAT_FALLBACK_NAMES[copy.catId] or "装备"]
        if fromWorn then
            copy.wasWorn = true
            copy.isCollected = true
            if copy.sourceKey == "" then copy.sourceKey = L["曾佩戴过"] end
        end
        copy._hay = it._hay or ((copy.name or "") .. " " .. (copy.sourceKey or "") .. " " .. (copy.catName or "")):lower()
        merged[#merged + 1] = copy
        if iid > 0 then byItemId[iid] = copy end
        if sid > 0 then bySourceId[sid] = copy end
    end

    -- 1. Blizzard live Transmog Collection categories for this slot
    for _, cid in ipairs(cats) do
        if subKey == 0 or subKey == cid then
            local catData = ScanTransmogCategory(cid, force)
            for _, it in ipairs(catData.items or {}) do
                addItem(it, false)
            end
        end
    end

    -- 2. Merge player's own worn gear (gearCatalog + levelSnapshots + charSheet)
    if subKey == 0 then
        local lin = (AC.DeepData and AC.DeepData.GetSlotLineage) and AC.DeepData.GetSlotLineage(charKey, slotId) or nil
        for _, g in ipairs((lin and lin.items) or {}) do
            addItem({
                slotId = slotId,
                itemId = g.itemId,
                sourceId = g.transmogId or 0,
                name = g.name,
                link = g.link,
                icon = g.icon,
                quality = g.quality,
                isCollected = true,
                wasWorn = true,
                sourceKey = (g.originZone and g.originZone ~= "") and (L["曾佩戴 · "] .. g.originZone) or L["曾佩戴过"],
            }, true)
        end
    end

    table.sort(merged, function(a, b)
        if a.isCollected ~= b.isCollected then return a.isCollected end
        if a.wasWorn ~= b.wasWorn then return a.wasWorn end
        if (a.quality or 1) ~= (b.quality or 1) then return (a.quality or 1) > (b.quality or 1) end
        return (a.name or "") < (b.name or "")
    end)

    slotCatalogCache[cacheKey] = merged
    return merged
end

function Studio.SearchSlotItems(slotId, opts)
    opts = opts or {}
    local all = Studio.GetSlotCatalog(slotId, opts.subCatId, opts.charKey, opts.force)
    local filter = opts.filter or "all" -- "all" | "collected" | "uncollected" | "worn"
    local rawQ = (opts.query or ""):match("^%s*(.-)%s*$") or ""
    local tokens = {}
    if rawQ ~= "" then
        for tok in rawQ:lower():gmatch("%S+") do
            table.insert(tokens, tok)
        end
    end

    local out = {}
    for _, it in ipairs(all) do
        local okFilter = (filter == "all")
            or (filter == "collected" and it.isCollected)
            or (filter == "uncollected" and not it.isCollected)
            or (filter == "worn" and it.wasWorn)
        if okFilter then
            local okQuery = true
            if #tokens > 0 then
                local hay = it._hay or ((it.name or "") .. " " .. (it.sourceKey or "") .. " " .. (it.catName or "")):lower()
                for _, tok in ipairs(tokens) do
                    if not hay:find(tok, 1, true) then
                        okQuery = false
                        break
                    end
                end
            end
            if okQuery then
                out[#out + 1] = it
            end
        end
    end
    return out, #all
end

-- ============================================================================
-- 3. Set Templates (Blizzard C_TransmogSets + Time Mirror Snapshots)
-- ============================================================================
local function ResolvePieceSlot(info, gi)
    if type(info) == "table" then
        if info.categoryID and TMOG_CAT_TO_SLOT[info.categoryID] then
            return TMOG_CAT_TO_SLOT[info.categoryID]
        end
        if info.invType and INVTYPE_TO_SLOT[info.invType] then
            return INVTYPE_TO_SLOT[info.invType]
        end
    end
    if type(gi) == "table" and gi.equipLoc and INVTYPE_TO_SLOT[gi.equipLoc] then
        return INVTYPE_TO_SLOT[gi.equipLoc]
    end
    return nil
end

function Studio.GetSetTemplates(charKey, force)
    if not setTemplateCache or force then
        local sets = {}
        if type(C_TransmogSets) == "table" and type(C_TransmogSets.GetAllSets) == "function" then
            local ok, allSets = pcall(C_TransmogSets.GetAllSets)
            if ok and type(allSets) == "table" then
                for _, st in ipairs(allSets) do
                    if type(st) == "table" and st.setID then
                        local pieces = {}
                        local slotsMap = {}
                        local col, tot = 0, 0
                        if type(C_TransmogSets.GetSetPrimaryAppearances) == "function" then
                            local okP, apps = pcall(C_TransmogSets.GetSetPrimaryAppearances, st.setID)
                            if okP and type(apps) == "table" then
                                for _, pa in ipairs(apps) do
                                    tot = tot + 1
                                    local got = (pa.collected == true)
                                    if got then col = col + 1 end
                                    local srcId = tonumber(pa.appearanceID) or 0
                                    local pName, pLink, pIcon, pItemId, pQual, pCat = "", "", nil, 0, 3, 0
                                    local info = nil
                                    if srcId > 0 and C_TransmogCollection and type(C_TransmogCollection.GetSourceInfo) == "function" then
                                        local okI, inf = pcall(C_TransmogCollection.GetSourceInfo, srcId)
                                        if okI and type(inf) == "table" then
                                            info = inf
                                            pName = AC.SafeString(inf.name, "")
                                            pItemId = AC.SafeNumber(inf.itemID, 0)
                                            pQual = AC.SafeNumber(inf.quality, 3)
                                            pCat = AC.SafeNumber(inf.categoryID, 0)
                                        end
                                    end
                                    if srcId > 0 and C_TransmogCollection and type(C_TransmogCollection.GetAppearanceSourceInfo) == "function" then
                                        local okAS, _, _, _, ic, _, lnk = pcall(C_TransmogCollection.GetAppearanceSourceInfo, srcId)
                                        if okAS then
                                            if AC.IsSafeValue(ic) and ic then pIcon = ic end
                                            if AC.IsSafeValue(lnk) and type(lnk) == "string" and lnk ~= "" then pLink = lnk end
                                        end
                                    end
                                    local gi = pItemId > 0 and SafeGetItemBasic(pItemId) or nil
                                    if gi then
                                        if pName == "" then pName = gi.name end
                                        if pLink == "" then pLink = gi.link end
                                        if not pIcon and gi.icon then pIcon = gi.icon end
                                        if gi.quality and gi.quality > 0 then pQual = gi.quality end
                                    end
                                    if not pIcon and pItemId > 0 then pIcon = SafeGetItemIcon(pItemId) end
                                    local slotId = ResolvePieceSlot(info, gi)
                                    local pieceObj = {
                                        slotId = slotId,
                                        sourceId = srcId,
                                        itemId = pItemId,
                                        catId = pCat,
                                        name = pName ~= "" and pName or ("Piece #" .. tostring(tot)),
                                        link = pLink ~= "" and pLink or (pItemId > 0 and ("item:" .. tostring(pItemId)) or ""),
                                        icon = pIcon or "Interface\\Icons\\INV_Chest_Plate06",
                                        quality = pQual,
                                        isCollected = got,
                                    }
                                    pieces[#pieces + 1] = pieceObj
                                    if slotId and Studio.SLOT_BY_ID[slotId] and not slotsMap[slotId] then
                                        slotsMap[slotId] = Studio.CloneSlotItem(pieceObj, slotId)
                                    end
                                end
                            end
                        end
                        if tot > 0 then
                            sets[#sets + 1] = {
                                kind = "set",
                                id = "set:" .. tostring(st.setID),
                                setID = st.setID,
                                name = AC.SafeString(st.name, "Set #" .. tostring(st.setID)),
                                label = AC.SafeString(st.label, L["经典套装"]),
                                collected = col,
                                total = tot,
                                missing = tot - col,
                                pct = math.floor((col / tot) * 100 + 0.5),
                                pieces = pieces,
                                slots = slotsMap,
                            }
                        end
                    end
                end
            end
        end
        table.sort(sets, function(a, b)
            local aNear = (a.collected > 0 and a.missing <= 2)
            local bNear = (b.collected > 0 and b.missing <= 2)
            if aNear ~= bNear then return aNear end
            if a.pct ~= b.pct then return a.pct > b.pct end
            return a.name < b.name
        end)
        setTemplateCache = sets
    end

    -- Also build Time Mirror Level Snapshot templates (so players can remix any Lv.1-60 look!)
    local snapTemplates = {}
    if AC.LevelSnapshots and AC.LevelSnapshots.GetAllSnapshots then
        local lvs, smap = AC.LevelSnapshots.GetAllSnapshots(charKey)
        for i = #lvs, 1, -1 do
            local lv = lvs[i]
            local s = smap[lv]
            if s and type(s.slots) == "table" then
                local slotsMap, pieces = {}, {}
                for _, def in ipairs(Studio.ALL_SLOTS) do
                    local it = s.slots[def.id]
                    if it then
                        local c = Studio.CloneSlotItem(it, def.id)
                        c.isCollected = true
                        c.wasWorn = true
                        slotsMap[def.id] = c
                        pieces[#pieces + 1] = c
                    end
                end
                if #pieces > 0 then
                    snapTemplates[#snapTemplates + 1] = {
                        kind = "snapshot",
                        id = "snap:" .. tostring(lv),
                        name = string.format(L["Lv.%d 时光快照穿搭"], lv),
                        label = (s.zone and s.zone ~= "") and (s.zone .. (s.source == "backfill" and L[" · 回溯"] or L[" · 实拍"])) or L["时光试衣镜"],
                        collected = #pieces,
                        total = #pieces,
                        missing = 0,
                        pct = 100,
                        pieces = pieces,
                        slots = slotsMap,
                    }
                end
            end
        end
    end

    return setTemplateCache, snapTemplates
end

-- Read player's currently equipped live appearance into a clean 14-slot studio table
function Studio.ReadCurrentPlayerOutfit(charKey)
    local out = {}
    local _, isLive = AC.Analytics and AC.Analytics.GetCharacterDB and AC.Analytics.GetCharacterDB(charKey)
    if isLive ~= false and type(GetInventoryItemLink) == "function" then
        for _, def in ipairs(Studio.ALL_SLOTS) do
            local link = AC.SafeCall(GetInventoryItemLink, "player", def.id)
            if type(link) == "string" and link ~= "" then
                local itemId = tonumber(link:match("item:(%d+)")) or 0
                local tex = AC.SafeCall(GetInventoryItemTexture, "player", def.id)
                local qual = AC.SafeNumber(AC.SafeCall(GetInventoryItemQuality, "player", def.id), 1)
                local gi = SafeGetItemBasic(link)
                local name = (gi and gi.name) or link:match("%[(.-)%]") or ("Item #" .. tostring(itemId))
                local srcId = 0
                if C_Transmog and type(C_Transmog.GetSlotVisualInfo) == "function"
                    and type(TransmogUtil) == "table" and type(TransmogUtil.GetTransmogLocation) == "function" then
                    local okL, loc = pcall(TransmogUtil.GetTransmogLocation, def.id,
                        Enum and Enum.TransmogType and Enum.TransmogType.Appearance or 0,
                        Enum and Enum.TransmogModification and Enum.TransmogModification.Main or 0)
                    if okL and loc then
                        local okV, _, _, appliedSourceID = pcall(C_Transmog.GetSlotVisualInfo, loc)
                        if okV and type(appliedSourceID) == "number" and appliedSourceID > 0 then
                            srcId = appliedSourceID
                        end
                    end
                end
                out[def.id] = Studio.CloneSlotItem({
                    slotId = def.id,
                    sourceId = srcId,
                    itemId = itemId,
                    name = name,
                    link = link,
                    icon = tex or (gi and gi.icon) or SafeGetItemIcon(itemId),
                    quality = qual,
                    isCollected = true,
                    wasWorn = true,
                    isTwoHand = (gi and gi.equipLoc == "INVTYPE_2HWEAPON") or false,
                }, def.id)
            end
        end
    end
    -- Fallback to latest snapshot if offline alt or empty
    if next(out) == nil and AC.LevelSnapshots and AC.LevelSnapshots.GetSnapshot then
        local snap = AC.LevelSnapshots.GetSnapshot(charKey)
        if snap and snap.slots then
            for _, def in ipairs(Studio.ALL_SLOTS) do
                if snap.slots[def.id] then
                    out[def.id] = Studio.CloneSlotItem(snap.slots[def.id], def.id)
                    out[def.id].isCollected = true
                end
            end
        end
    end
    return out
end

-- ============================================================================
-- 4. Account-Wide Saved Outfits Persistence (ForeverTaleDB.savedOutfits)
-- ============================================================================
local function EnsureSavedOutfitsDB()
    ForeverTaleDB = ForeverTaleDB or {}
    ForeverTaleDB.savedOutfits = ForeverTaleDB.savedOutfits or {}
    return ForeverTaleDB.savedOutfits
end

function Studio.ListSavedOutfits()
    local list = EnsureSavedOutfitsDB()
    return list
end

function Studio.CountOutfitCollection(slots)
    local total, collected = 0, 0
    for _, def in ipairs(Studio.ALL_SLOTS) do
        local it = slots and slots[def.id]
        if it then
            total = total + 1
            local owned = (it.isCollected == true or it.wasWorn == true)
            if (not owned) and it.sourceId and it.sourceId > 0 and C_TransmogCollection and type(C_TransmogCollection.GetSourceInfo) == "function" then
                local okI, info = pcall(C_TransmogCollection.GetSourceInfo, it.sourceId)
                if okI and type(info) == "table" and info.isCollected then owned = true end
            end
            if (not owned) and it.itemId and it.itemId > 0 and C_TransmogCollection and type(C_TransmogCollection.PlayerHasTransmogByItemInfo) == "function" then
                local okH, has = pcall(C_TransmogCollection.PlayerHasTransmogByItemInfo, it.itemId)
                if okH and has == true then owned = true end
            end
            if owned then collected = collected + 1 end
        end
    end
    return total, collected
end

function Studio.SaveOutfit(name, slots, overwriteId)
    local list = EnsureSavedOutfitsDB()
    local cleanName = (type(name) == "string" and name:match("^%s*(.-)%s*$")) or ""
    if cleanName == "" then
        cleanName = string.format(L["自定义幻化方案 #%d"], #list + 1)
    end
    local savedSlots = {}
    local count = 0
    for _, def in ipairs(Studio.ALL_SLOTS) do
        local it = slots and slots[def.id]
        if it then
            savedSlots[def.id] = Studio.CloneSlotItem(it, def.id)
            count = count + 1
        end
    end
    if count == 0 then
        return nil, L["当前试衣间尚未穿戴任何装备，无法保存空方案。"]
    end

    local now = AC.Now()
    if overwriteId then
        for _, entry in ipairs(list) do
            if entry.id == overwriteId then
                if cleanName ~= "" then entry.name = cleanName end
                entry.slots = savedSlots
                entry.updatedAt = now
                return entry
            end
        end
    end

    local _, classToken = AC.SafeCall(UnitClass, "player")
    local rec = {
        id = string.format("outfit_%d_%d", now, math.random(1000, 9999)),
        name = cleanName,
        createdAt = now,
        updatedAt = now,
        classToken = AC.SafeString(classToken, ""),
        slots = savedSlots,
    }
    table.insert(list, 1, rec)
    if AC.Stamps and AC.Stamps.ScheduleCheckTierUps then
        AC.Stamps.ScheduleCheckTierUps(0.8)
    end
    return rec
end

function Studio.DeleteOutfit(outfitId)
    local list = EnsureSavedOutfitsDB()
    for i = #list, 1, -1 do
        if list[i].id == outfitId then
            table.remove(list, i)
            return true
        end
    end
    return false
end

-- ============================================================================
-- 5. Zero-Flicker Live 3D DressUpModel Application Engine (MainHand / OffHand Safe!)
-- ============================================================================
local studioApplySeq = 0

local function ComputeOutfitSignature(slots, hideHead, hideCloak)
    local parts = { hideHead and "H0" or "H1", hideCloak and "C0" or "C1" }
    if type(slots) == "table" then
        for _, sid in ipairs(APPLY_ORDER) do
            local it = slots[sid]
            if it then
                parts[#parts + 1] = tostring(sid) .. ":" .. tostring(it.sourceId or 0) .. ":" .. tostring(it.itemId or 0)
            end
        end
    end
    return table.concat(parts, "|")
end

local function TryOnSingleSlot(model, sid, it)
    if not model or not it or type(model.TryOn) ~= "function" then return end
    local handSlot = (sid == 16 and "MAINHANDSLOT") or (sid == 17 and "SECONDARYHANDSLOT") or nil
    local applied = false
    if it.sourceId and it.sourceId > 0 then
        local okT, res = pcall(model.TryOn, model, it.sourceId, handSlot)
        if okT and (res == nil or res == 0) then applied = true end
    end
    if not applied and type(it.link) == "string" and it.link ~= "" then
        pcall(model.TryOn, model, it.link, handSlot)
    elseif not applied and it.itemId and it.itemId > 0 then
        pcall(model.TryOn, model, "item:" .. tostring(it.itemId), handSlot)
    end
end

-- Fast single-slot hot-swap: tries on ONLY the changed piece without SetUnit() or Undress() flicker!
function Studio.ApplySingleSlotToModel(model, slotId, item, allSlots, hideHead, hideCloak)
    if not model or not model._unitBound or not model:IsShown() then
        return Studio.ApplyOutfitToModel(model, allSlots, hideHead, hideCloak)
    end
    -- Clearing a slot, hiding head/cloak, or equipping a 2H weapon requires a clean Undress pass (still NO SetUnit reload!)
    if not item or (slotId == 1 and hideHead) or (slotId == 15 and hideCloak) or (slotId == 16 and item.isTwoHand) then
        return Studio.ApplyOutfitToModel(model, allSlots, hideHead, hideCloak)
    end

    studioApplySeq = studioApplySeq + 1
    local mySeq = studioApplySeq
    model._appliedSig = ComputeOutfitSignature(allSlots, hideHead, hideCloak)

    TryOnSingleSlot(model, slotId, item)

    -- If this item isn't cached yet, preload ONLY this item and retry TryOn without stripping the character!
    if item.itemId and item.itemId > 0 and C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
        local cached = type(GetItemInfo) == "function" and AC.SafeCall(GetItemInfo, item.itemId)
        if not cached then
            pcall(C_Item.RequestLoadItemDataByID, item.itemId)
            if C_Timer and type(C_Timer.After) == "function" then
                C_Timer.After(0.45, function()
                    if mySeq == studioApplySeq and model:IsShown() then
                        TryOnSingleSlot(model, slotId, item)
                    end
                end)
            end
        end
    end
    return true
end

function Studio.ApplyOutfitToModel(model, slots, hideHead, hideCloak, forceRebind)
    if not model then return false end
    local sig = ComputeOutfitSignature(slots, hideHead, hideCloak)
    -- Skip completely when identical outfit is already rendered on the bound 3D model (eliminates 15s ticker & search flicker!)
    if not forceRebind and model._unitBound and model._appliedSig == sig and model:IsShown() then
        return true
    end

    studioApplySeq = studioApplySeq + 1
    local mySeq = studioApplySeq
    model._appliedSig = sig

    -- Bind player mesh ONCE per show cycle (repeated SetUnit("player") causes full 3D skeleton reload blink!)
    if (not model._unitBound or forceRebind) and type(model.SetUnit) == "function" then
        if type(model.SetAutoDress) == "function" then
            pcall(model.SetAutoDress, model, false)
        end
        pcall(model.SetUnit, model, "player")
        model._unitBound = true
        if type(model.ResetCamera) == "function" then
            model:ResetCamera(model._facing or 0.22, model._zoom or 1.0)
        end
    end

    if type(model.Undress) == "function" then
        pcall(model.Undress, model)
    end

    local uncached = {}
    if type(model.TryOn) == "function" and type(slots) == "table" then
        for _, sid in ipairs(APPLY_ORDER) do
            local skip = (sid == 1 and hideHead) or (sid == 15 and hideCloak)
            local it = (not skip) and slots[sid] or nil
            if it then
                TryOnSingleSlot(model, sid, it)
                if it.itemId and it.itemId > 0 and C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
                    local cached = type(GetItemInfo) == "function" and AC.SafeCall(GetItemInfo, it.itemId)
                    if not cached then
                        pcall(C_Item.RequestLoadItemDataByID, it.itemId)
                        uncached[#uncached + 1] = { sid = sid, item = it }
                    end
                end
            end
        end
    end

    -- Async retry ONLY the uncached items via TryOn — NEVER calls SetUnit() or Undress() again!
    if #uncached > 0 and C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0.50, function()
            if mySeq ~= studioApplySeq or not model:IsShown() then
                return
            end
            for _, entry in ipairs(uncached) do
                TryOnSingleSlot(model, entry.sid, entry.item)
            end
        end)
    end
    return true
end

-- ============================================================================
-- 6. Pop-up Save Outfit Dialog & Searchable Per-Slot Equipment Picker Modal

-- Invalidate transmog cache cleanly when player learns a new appearance
if AC.RegisterEvent then
    AC.RegisterEvent("TRANSMOG_COLLECTION_UPDATED", function()
        Studio.InvalidateCache()
    end)
end
