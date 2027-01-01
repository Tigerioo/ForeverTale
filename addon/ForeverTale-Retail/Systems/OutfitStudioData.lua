-- ForeverTale: 3D Transmog Outfit Studio Data, Saved Outfits & Season Gear Time Mirror
-- Retail 11.x / 12.x native C_TransmogCollection + C_TransmogSets + C_Item.GetItemInfoInstant engine.

local _, AT = ...
local L = AT.L

local Studio = {}
AT.OutfitStudio = Studio

-- Visible Retail Transmog Slots (7 Left + 6 Right = 13 visible dressing slots)
Studio.LEFT_SLOTS = {
    { id = 1,  label = "头部", catIDs = { 1 },  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Head" },
    { id = 3,  label = "肩部", catIDs = { 2 },  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Shoulder" },
    { id = 15, label = "披风", catIDs = { 3 },  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Chest" },
    { id = 5,  label = "胸部", catIDs = { 4 },  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Chest" },
    { id = 4,  label = "衬衣", catIDs = { 5 },  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Shirt" },
    { id = 19, label = "战袍", catIDs = { 6 },  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Tabard" },
    { id = 9,  label = "护腕", catIDs = { 7 },  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Wrists" },
}

Studio.RIGHT_SLOTS = {
    { id = 10, label = "手部", catIDs = { 8 },  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Hands" },
    { id = 6,  label = "腰部", catIDs = { 9 },  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Waist" },
    { id = 7,  label = "腿部", catIDs = { 10 }, emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Legs" },
    { id = 8,  label = "脚部", catIDs = { 11 }, emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Feet" },
    { id = 16, label = "主手", catIDs = { 12, 13, 14, 15, 16, 17, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29 }, emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-MainHand" },
    { id = 17, label = "副手", catIDs = { 18, 19, 12, 13, 14, 15, 16, 29 }, emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-SecondaryHand" },
}

Studio.ALL_SLOTS = {}
Studio.SLOT_BY_ID = {}
for _, s in ipairs(Studio.LEFT_SLOTS) do
    table.insert(Studio.ALL_SLOTS, s)
    Studio.SLOT_BY_ID[s.id] = s
end
for _, s in ipairs(Studio.RIGHT_SLOTS) do
    table.insert(Studio.ALL_SLOTS, s)
    Studio.SLOT_BY_ID[s.id] = s
end

local EQUIPLOC_TO_SLOT = {
    INVTYPE_HEAD = 1, INVTYPE_SHOULDER = 3, INVTYPE_CLOAK = 15,
    INVTYPE_CHEST = 5, INVTYPE_ROBE = 5, INVTYPE_BODY = 4, INVTYPE_TABARD = 19,
    INVTYPE_WRIST = 9, INVTYPE_HAND = 10, INVTYPE_WAIST = 6,
    INVTYPE_LEGS = 7, INVTYPE_FEET = 8,
    INVTYPE_WEAPON = 16, INVTYPE_2HWEAPON = 16, INVTYPE_WEAPONMAINHAND = 16, INVTYPE_RANGED = 16, INVTYPE_RANGEDRIGHT = 16,
    INVTYPE_SHIELD = 17, INVTYPE_HOLDABLE = 17, INVTYPE_WEAPONOFFHAND = 17,
}

local slotItemCache = {}
local setTemplateCache = nil

function Studio.InvalidateCache()
    slotItemCache = {}
    setTemplateCache = nil
end

function Studio.GetCurrentWornOutfit()
    local slots = {}
    if type(GetInventoryItemLink) ~= "function" then return slots end
    for _, sp in ipairs(Studio.ALL_SLOTS) do
        local link = AT.SafeString(AT.SafeCall(GetInventoryItemLink, "player", sp.id), "")
        if link ~= "" then
            local name = link:match("%[(.-)%]") or sp.label
            local itemID = tonumber(link:match("item:(%d+)")) or 0
            local icon = 0
            local quality = 3
            if type(GetInventoryItemTexture) == "function" then
                icon = AT.SafeCall(GetInventoryItemTexture, "player", sp.id) or 0
            end
            if icon == 0 and C_Item and type(C_Item.GetItemInfoInstant) == "function" then
                local _, _, _, _, instIcon = AT.SafeCall(C_Item.GetItemInfoInstant, link)
                icon = instIcon or 0
            end
            if type(GetInventoryItemQuality) == "function" then
                quality = AT.SafeNumber(AT.SafeCall(GetInventoryItemQuality, "player", sp.id), 3)
            end
            slots[sp.id] = {
                slotID = sp.id,
                name = name,
                itemID = itemID,
                link = link,
                sourceID = 0,
                icon = icon ~= 0 and icon or sp.emptyIcon,
                quality = quality,
                collected = true,
                worn = true,
            }
        end
    end
    return slots
end

local function ScanSlotAppearances(slotID)
    if slotItemCache[slotID] then return slotItemCache[slotID] end
    local spec = Studio.SLOT_BY_ID[slotID]
    if not spec then return {} end

    local list = {}
    local seen = {}
    local worn = Studio.GetCurrentWornOutfit()[slotID]
    if worn then
        table.insert(list, worn)
        if worn.itemID and worn.itemID > 0 then seen[worn.itemID] = true end
    end

    -- 1. Native Retail C_TransmogCollection.GetCategoryAppearances (capped cleanly per slot for instant responsiveness)
    if C_TransmogCollection and type(C_TransmogCollection.GetCategoryAppearances) == "function" then
        local maxPerCat = (#spec.catIDs > 2) and 35 or 180
        for _, catID in ipairs(spec.catIDs) do
            local apps = AT.SafeCall(C_TransmogCollection.GetCategoryAppearances, catID)
            if type(apps) == "table" then
                local added = 0
                for _, app in ipairs(apps) do
                    if added >= maxPerCat then break end
                    local visualID = AT.SafeNumber(app.visualID, 0)
                    local isCol = AT.SafeBool(app.isCollected) == true
                    if visualID > 0 and not AT.SafeBool(app.isHideVisual) then
                        local srcID = 0
                        if type(C_TransmogCollection.GetAllAppearanceSources) == "function" then
                            local srcs = AT.SafeCall(C_TransmogCollection.GetAllAppearanceSources, visualID)
                            if type(srcs) == "table" and srcs[1] then
                                srcID = AT.SafeNumber(srcs[1], 0)
                            end
                        end
                        if srcID > 0 then
                            local sInfo = type(C_TransmogCollection.GetSourceInfo) == "function"
                                and AT.SafeCall(C_TransmogCollection.GetSourceInfo, srcID) or nil
                            local itemID = type(sInfo) == "table" and AT.SafeNumber(sInfo.itemID, 0) or 0
                            local name = type(sInfo) == "table" and AT.SafeString(sInfo.name, "") or ""
                            local quality = type(sInfo) == "table" and AT.SafeNumber(sInfo.quality, isCol and 4 or 3) or 3
                            local icon = 0
                            local itemLink = ""
                            if type(C_TransmogCollection.GetAppearanceSourceInfo) == "function" then
                                local _, _, _, srcIcon, srcCol, srcLink = AT.SafeCall(C_TransmogCollection.GetAppearanceSourceInfo, srcID)
                                if srcIcon and srcIcon ~= 0 then icon = srcIcon end
                                if srcCol ~= nil then isCol = AT.SafeBool(srcCol) == true end
                                itemLink = AT.SafeString(srcLink, "")
                            end
                            if itemID > 0 and C_Item and type(C_Item.GetItemInfoInstant) == "function" then
                                local _, _, _, _, instIcon = AT.SafeCall(C_Item.GetItemInfoInstant, itemID)
                                if icon == 0 and instIcon and instIcon ~= 0 then icon = instIcon end
                            end
                            if name == "" and itemLink ~= "" then
                                name = itemLink:match("%[(.-)%]") or ""
                            end
                            if name == "" and itemID > 0 then
                                name = string.format("外观 #%d", itemID)
                            end
                            local dedupeKey = itemID > 0 and itemID or ("src_" .. srcID)
                            if not seen[dedupeKey] then
                                seen[dedupeKey] = true
                                table.insert(list, {
                                    slotID = slotID,
                                    catID = catID,
                                    visualID = visualID,
                                    sourceID = srcID,
                                    itemID = itemID,
                                    link = itemLink,
                                    name = name,
                                    icon = icon ~= 0 and icon or spec.emptyIcon,
                                    quality = quality,
                                    collected = isCol,
                                    worn = false,
                                })
                                added = added + 1
                            end
                        end
                    end
                end
            end
        end
    end

    -- 2. If GetCategoryAppearances returned sparse entries, enrich with pieces from class-matching Blizzard Transmog Sets
    if #list < 20 and AT.Grudge and type(AT.Grudge.GetTransmogBreakdown) == "function" and type(AT.Grudge.GetSetSlotDetails) == "function" then
        local tm = AT.Grudge.GetTransmogBreakdown()
        local checked = 0
        for _, st in ipairs((tm and tm.allSets) or {}) do
            if st.matchesClass ~= false and checked < 18 then
                checked = checked + 1
                local pieces = AT.Grudge.GetSetSlotDetails(st.setID)
                for _, piece in ipairs(pieces or {}) do
                    local eq = piece.equipLoc or ""
                    if eq == "" and piece.itemID and piece.itemID > 0 and C_Item and type(C_Item.GetItemInfoInstant) == "function" then
                        local _, _, _, instEq = AT.SafeCall(C_Item.GetItemInfoInstant, piece.itemID)
                        eq = AT.SafeString(instEq, "")
                    end
                    local mappedSlot = EQUIPLOC_TO_SLOT[eq]
                    if mappedSlot == slotID then
                        local key = (piece.itemID and piece.itemID > 0) and piece.itemID or ("src_" .. tostring(piece.sourceID or 0))
                        if not seen[key] then
                            seen[key] = true
                            table.insert(list, {
                                slotID = slotID,
                                sourceID = piece.sourceID or 0,
                                itemID = piece.itemID or 0,
                                link = piece.itemLink or "",
                                name = piece.itemName or spec.label,
                                sourceText = st.name or "",
                                icon = (piece.icon and piece.icon ~= 0) and piece.icon or spec.emptyIcon,
                                quality = piece.collected and 4 or 3,
                                collected = piece.collected == true,
                                worn = false,
                            })
                        end
                    end
                end
            end
        end
    end

    table.sort(list, function(a, b)
        if a.worn ~= b.worn then return a.worn end
        if a.collected ~= b.collected then return a.collected end
        return (a.name or "") < (b.name or "")
    end)

    slotItemCache[slotID] = list
    return list
end

function Studio.GetSlotItems(slotID, query, filterMode)
    local all = ScanSlotAppearances(slotID)
    local q = (query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local out = {}
    for _, it in ipairs(all) do
        local passFilter = true
        if filterMode == "collected" then
            passFilter = it.collected == true
        elseif filterMode == "uncollected" then
            passFilter = not it.collected
        elseif filterMode == "worn" then
            passFilter = it.worn == true
        end
        if passFilter then
            if q == "" then
                table.insert(out, it)
            else
                local hay = ((it.name or "") .. " " .. (it.sourceText or "")):lower()
                if hay:find(q, 1, true) then
                    table.insert(out, it)
                end
            end
        end
    end
    return out
end

function Studio.GetSetTemplates()
    if setTemplateCache then return setTemplateCache end
    local out = {}
    if AT.Grudge and type(AT.Grudge.GetTransmogBreakdown) == "function" then
        local tm = AT.Grudge.GetTransmogBreakdown()
        for _, st in ipairs((tm and tm.allSets) or {}) do
            table.insert(out, {
                setID = st.setID,
                name = st.name,
                desc = st.desc or "",
                expName = st.label or "",
                matchesClass = st.matchesClass ~= false,
                collected = st.collected or 0,
                total = st.total or 0,
                pct = st.pct or 0,
            })
        end
    end
    table.sort(out, function(a, b)
        if a.matchesClass ~= b.matchesClass then return a.matchesClass end
        if a.pct ~= b.pct then return a.pct > b.pct end
        return (a.name or "") < (b.name or "")
    end)
    setTemplateCache = out
    return out
end

function Studio.ResolveSetSlots(setID)
    local slotMap = {}
    if not setID or setID <= 0 or not AT.Grudge or type(AT.Grudge.GetSetSlotDetails) ~= "function" then
        return slotMap
    end
    local pieces = AT.Grudge.GetSetSlotDetails(setID) or {}
    for _, piece in ipairs(pieces) do
        local eq = piece.equipLoc or ""
        if eq == "" and piece.itemID and piece.itemID > 0 and C_Item and type(C_Item.GetItemInfoInstant) == "function" then
            local _, _, _, instEq = AT.SafeCall(C_Item.GetItemInfoInstant, piece.itemID)
            eq = AT.SafeString(instEq, "")
        end
        local sid = EQUIPLOC_TO_SLOT[eq]
        if sid and not slotMap[sid] then
            slotMap[sid] = {
                slotID = sid,
                sourceID = piece.sourceID or 0,
                itemID = piece.itemID or 0,
                link = piece.itemLink or "",
                name = piece.itemName or piece.slotName or "",
                icon = (piece.icon and piece.icon ~= 0) and piece.icon or (Studio.SLOT_BY_ID[sid] and Studio.SLOT_BY_ID[sid].emptyIcon) or 134400,
                quality = piece.collected and 4 or 3,
                collected = piece.collected == true,
            }
        end
    end
    return slotMap
end

function Studio.CountOutfitCollection(slots)
    local total, collected = 0, 0
    for _, sp in ipairs(Studio.ALL_SLOTS) do
        local it = slots and slots[sp.id]
        if it then
            total = total + 1
            if it.collected then collected = collected + 1 end
        end
    end
    return total, collected
end

function Studio.ApplyOutfitToModel(model, slots, opts)
    if not model then return end
    opts = opts or {}
    if type(model.SetUnit) == "function" then
        pcall(model.SetUnit, model, "player")
    end
    if type(model.Undress) == "function" then
        pcall(model.Undress, model)
    end
    if type(model.TryOn) == "function" then
        for _, sp in ipairs(Studio.ALL_SLOTS) do
            local skip = (sp.id == 1 and opts.hideHelm) or (sp.id == 15 and opts.hideCloak)
            local it = (not skip) and slots and slots[sp.id] or nil
            if it then
                local tried = false
                if type(it.sourceID) == "number" and it.sourceID > 0 then
                    tried = pcall(model.TryOn, model, it.sourceID)
                end
                if (not tried) and type(it.link) == "string" and it.link:find("item:", 1, true) then
                    tried = pcall(model.TryOn, model, it.link)
                end
                if (not tried) and type(it.itemID) == "number" and it.itemID > 0 then
                    pcall(model.TryOn, model, "item:" .. tostring(it.itemID))
                end
            end
        end
    end
end

-- Account-wide Saved Outfits CRUD
function Studio.GetSavedOutfits()
    if not AT.root then return {} end
    if type(AT.root.savedOutfits) ~= "table" then AT.root.savedOutfits = {} end
    return AT.root.savedOutfits
end

function Studio.SaveOutfit(name, slots, overwriteIdx)
    name = AT.SafeString(name, ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return nil, "请输入方案名称" end
    local list = Studio.GetSavedOutfits()
    local copied = {}
    for _, sp in ipairs(Studio.ALL_SLOTS) do
        local it = slots and slots[sp.id]
        if it then
            copied[sp.id] = {
                slotID = sp.id,
                sourceID = it.sourceID or 0,
                itemID = it.itemID or 0,
                link = it.link or "",
                name = it.name or "",
                icon = it.icon or sp.emptyIcon,
                quality = it.quality or 3,
                collected = it.collected == true,
            }
        end
    end
    local rec = {
        id = "outfit_" .. tostring(AT.Now()) .. "_" .. tostring(math.random(100, 999)),
        name = name,
        savedAt = AT.Now(),
        savedBy = AT.char and AT.char.meta and AT.char.meta.name or "",
        classFile = AT.char and AT.char.meta and AT.char.meta.classFile or "WARRIOR",
        slots = copied,
    }
    if overwriteIdx and list[overwriteIdx] then
        rec.id = list[overwriteIdx].id or rec.id
        list[overwriteIdx] = rec
    else
        table.insert(list, 1, rec)
        while #list > 30 do table.remove(list) end
    end
    return rec
end

function Studio.DeleteOutfit(idx)
    local list = Studio.GetSavedOutfits()
    if idx and list[idx] then
        table.remove(list, idx)
        return true
    end
    return false
end

-- ============================================================================
-- Season Gear Time Mirror (赛季装等时光镜 — 16-Slot Snapshots & Upgrade Diff)
-- ============================================================================

function Studio.CaptureSnapshot(reason, force)
    if not AT.char then return nil end
    if AT.Warband and AT.Warband.SyncCurrentCharacterDetails then
        if AT.Warband.SyncCurrentCharacterDetails() == false then return nil end
    end
    AT.char.snapshots = AT.char.snapshots or {}
    local snaps = AT.char.snapshots
    local ilvl = AT.char.meta.ilvl or 0
    local score = (AT.char.season and AT.char.season.score) or 0
    local level = AT.char.meta.level or 1

    if not force and #snaps > 0 then
        local latest = snaps[1]
        if math.abs((latest.ilvl or 0) - ilvl) < 5 and (latest.level or 0) == level and (AT.Now() - (latest.ts or 0)) < 3600 then
            return nil
        end
    end

    local copiedSlots = {}
    local savedSlots = (AT.char.armory and AT.char.armory.slots) or {}
    for _, sp in ipairs(AT.Warband.GEAR_SLOTS) do
        local s = savedSlots[sp.id]
        if s then
            copiedSlots[sp.id] = {
                slotID = sp.id,
                label = sp.label,
                name = s.name or "",
                link = s.link or "",
                itemID = s.itemID or 0,
                icon = s.icon or sp.emptyIcon,
                ilvl = s.ilvl or 0,
                quality = s.quality or 1,
            }
        end
    end

    local snap = {
        id = "snap_" .. tostring(AT.Now()) .. "_" .. tostring(math.random(100, 999)),
        ts = AT.Now(),
        date = AT.DateKey(),
        level = level,
        ilvl = ilvl,
        score = score,
        zone = AT.SafeString(AT.SafeCall(GetRealZoneText), ""),
        reason = reason or "手动留影",
        slots = copiedSlots,
    }
    table.insert(snaps, 1, snap)
    while #snaps > 40 do table.remove(snaps) end
    return snap
end

function Studio.MaybeAutoSnapshot(reason)
    if not AT.char or not AT.GetSetting("autoSeasonSnapshot") then return nil end
    AT.RefreshBasicMeta()
    AT.char.snapshots = AT.char.snapshots or {}
    local snaps = AT.char.snapshots
    local curIlvl = AT.char.meta.ilvl or 0
    local curLv = AT.char.meta.level or 1
    if #snaps == 0 then
        return Studio.CaptureSnapshot("建档首拍", true)
    end
    local latest = snaps[1]
    if reason == "宏伟宝库升级" then
        return Studio.CaptureSnapshot(reason, true)
    end
    if curLv > (latest.level or 0) then
        return Studio.CaptureSnapshot(string.format("升至 %d 级", curLv), true)
    end
    if curIlvl >= (latest.ilvl or 0) + 5 then
        return Studio.CaptureSnapshot(string.format("装等跃升至 %d", curIlvl), true)
    end
    return nil
end

function Studio.GetSnapshots(char)
    char = char or AT.GetCharacter()
    if not char then return {} end
    if type(char.snapshots) ~= "table" then char.snapshots = {} end
    return char.snapshots
end

function Studio.DiffSnapshots(snap, prevSnap)
    local changed = {}
    local list = {}
    if not snap or not prevSnap then return changed, list end
    for _, sp in ipairs(AT.Warband.GEAR_SLOTS) do
        local cur = snap.slots and snap.slots[sp.id]
        local old = prevSnap.slots and prevSnap.slots[sp.id]
        local curID = cur and cur.itemID or 0
        local oldID = old and old.itemID or 0
        local curIlvl = cur and cur.ilvl or 0
        local oldIlvl = old and old.ilvl or 0
        if curID > 0 and (curID ~= oldID or curIlvl > oldIlvl) then
            changed[sp.id] = true
            table.insert(list, {
                slotID = sp.id,
                label = sp.label,
                name = cur.name or sp.label,
                oldName = old and old.name or "空槽",
                ilvl = curIlvl,
                delta = curIlvl - oldIlvl,
                icon = cur.icon or sp.emptyIcon,
                quality = cur.quality or 3,
                link = cur.link or "",
                itemID = curID,
            })
        end
    end
    return changed, list
end
