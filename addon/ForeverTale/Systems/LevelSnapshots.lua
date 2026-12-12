-- ForeverTale: Level Gear Snapshot & Time Mirror 3D Engine (v2.0.0)
-- Captures a full 19-slot C-key paperdoll snapshot for every character level:
--   * Auto-captures graduating & incoming snapshots on PLAYER_LEVEL_UP
--   * Silently refreshes current level snapshot on PLAYER_EQUIPMENT_CHANGED (0.8s debounce)
--   * Estimates historical gear from observed wear intervals and dated equipment changes
--   * Drives native DressUpModel:SetUnit("player") -> Undress() -> TryOn(transmogOrLink) with async item preload
-- Zero CLEU, zero taint, zero idle OnUpdate.

local _, AC = ...
local L = AC.L

local Snap = {}
AC.LevelSnapshots = Snap

-- Classic / Forever 19 paperdoll slots (1..19; matches classic C-key Character Frame)
Snap.LEFT_SLOTS = {
    { id = 1,  name = "头部", short = "头盔", visible = true },
    { id = 2,  name = "颈部", short = "项链", visible = false },
    { id = 3,  name = "肩部", short = "护肩", visible = true },
    { id = 15, name = "背部", short = "披风", visible = true },
    { id = 5,  name = "胸部", short = "胸甲", visible = true },
    { id = 4,  name = "衬衣", short = "衬衣", visible = true },
    { id = 19, name = "战袍", short = "战袍", visible = true },
    { id = 9,  name = "手腕", short = "护腕", visible = true },
}

Snap.RIGHT_SLOTS = {
    { id = 10, name = "手部", short = "手套", visible = true },
    { id = 6,  name = "腰部", short = "腰带", visible = true },
    { id = 7,  name = "腿部", short = "护腿", visible = true },
    { id = 8,  name = "脚部", short = "鞋子", visible = true },
    { id = 11, name = "戒指", short = "戒指1", visible = false },
    { id = 12, name = "戒指", short = "戒指2", visible = false },
    { id = 13, name = "饰品", short = "饰品1", visible = false },
    { id = 14, name = "饰品", short = "饰品2", visible = false },
}

Snap.WEAPON_SLOTS = {
    { id = 16, name = "主手", short = "主手", visible = true },
    { id = 17, name = "副手", short = "副手", visible = true },
    { id = 18, name = "远程", short = "远程", visible = true },
}

Snap.ALL_SLOTS = {}
Snap.SLOT_BY_ID = {}
for _, list in ipairs({ Snap.LEFT_SLOTS, Snap.RIGHT_SLOTS, Snap.WEAPON_SLOTS }) do
    for _, s in ipairs(list) do
        table.insert(Snap.ALL_SLOTS, s)
        Snap.SLOT_BY_ID[s.id] = s
    end
end

-- Visible slots passed to DressUpModel:TryOn() in clean visual layering order
local VISIBLE_DRESSUP_ORDER = { 4, 5, 7, 8, 6, 9, 10, 3, 15, 19, 1, 16, 17, 18 }

local function GetCharDB(charKey)
    if AC.Analytics and AC.Analytics.GetCharacterDB then
        return AC.Analytics.GetCharacterDB(charKey)
    end
    return AC.db, true
end

local function EnsureSnapshotsDB(db)
    if not db then return nil end
    db.levelSnapshots = db.levelSnapshots or {}
    return db.levelSnapshots
end

local function ParseItemId(link)
    if type(link) ~= "string" then return 0 end
    return tonumber(link:match("item:(%d+)")) or 0
end

local function GetSlotTransmogSource(slotId)
    if not C_Transmog or type(C_Transmog.GetSlotVisualInfo) ~= "function" then
        return nil
    end
    if type(TransmogUtil) == "table" and type(TransmogUtil.GetTransmogLocation) == "function" then
        local okL, loc = pcall(TransmogUtil.GetTransmogLocation, slotId, Enum and Enum.TransmogType and Enum.TransmogType.Appearance or 0, Enum and Enum.TransmogModification and Enum.TransmogModification.Main or 0)
        if okL and loc then
            local okV, _, _, appliedSourceID = pcall(C_Transmog.GetSlotVisualInfo, loc)
            if okV and AC.IsSafeValue(appliedSourceID) and type(appliedSourceID) == "number" and appliedSourceID > 0 then
                return appliedSourceID
            end
        end
    end
    return nil
end

local function Summarize(snap)
    local count, sum, n = 0, 0, 0
    local counts = {}
    for sid, item in pairs(snap.slots) do
        count = count + 1
        local q = AC.ReadCounter(item.quality)
        if q then
            q = math.min(q, 5)
            counts[q] = (counts[q] or 0) + 1
        end
        if sid ~= 4 and sid ~= 19 and (item.ilvl or 0) > 0 then
            sum, n = sum + item.ilvl, n + 1
        end
    end
    snap.slotCount, snap.qualityCounts = count, counts
    snap.avgIlvl = n > 0 and math.floor(sum / n * 10 + 0.5) / 10 or 0
    snap.ilvlCount = n
end

local function ReadLiveSlot(sid, old)
    local id, link, tex = AC.Armory.ReadInventorySlot(sid)
    if not id then return nil end -- unknown, including protected data
    if id == 0 then return false end -- observed empty
    if not old or old.itemId ~= id then old = {} end
    local ref = link or (ParseItemId(old.link) == id and old.link) or ("item:" .. id)
    local info = C_Item and C_Item.GetItemInfo or GetItemInfo
    local name, _, quality, ilvl, _, _, _, _, _, icon = AC.SafeCall(info, ref)
    name = AC.SafeString(name)
    quality = AC.ReadCounter(AC.SafeCall(GetInventoryItemQuality, "player", sid))
        or AC.ReadCounter(quality) or old.quality
    ilvl = AC.SafeNumber(ilvl)
    if ilvl <= 0 and C_Item and C_Item.GetCurrentItemLevel and ItemLocation then
        local loc = AC.SafeCall(ItemLocation.CreateFromEquipmentSlot, ItemLocation, sid)
        if loc then ilvl = AC.SafeNumber(AC.SafeCall(C_Item.GetCurrentItemLevel, loc)) end
    end
    if ilvl <= 0 then
        local detailed = C_Item and C_Item.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo
        ilvl = AC.SafeNumber(AC.SafeCall(detailed, ref))
    end
    local pending = not link or name == "" or not quality or ilvl <= 0
    if pending and C_Item then AC.SafeCall(C_Item.RequestLoadItemDataByID, id) end
    return {
        slotId = sid, itemId = id, link = ref,
        name = name ~= "" and name or ref:match("%[(.-)%]") or old.name or (L["物品 #"] .. id),
        quality = quality, ilvl = ilvl > 0 and ilvl or old.ilvl or 0,
        icon = tex or AC.Readable(icon) or old.icon or "Interface\\Icons\\INV_Misc_QuestionMark",
        transmogId = GetSlotTransmogSource(sid),
    }, pending
end

local changedSlots, pendingLevel = {}, nil
local function CurrentLevel()
    local lv = AC.ReadCounter(AC.SafeCall(UnitLevel, "player"))
    if not lv or lv == 0 then return nil end
    -- The level-up event can precede the value returned by UnitLevel.
    if pendingLevel and lv < pendingLevel then return pendingLevel end
    pendingLevel = nil
    return lv
end

local function SavedAt(snaps, lv)
    return snaps and (snaps[lv] or snaps[tostring(lv)])
end

local function HasCapture(s)
    return type(s) == "table" and s.source ~= "backfill" and type(s.slots) == "table" and next(s.slots) ~= nil
end

local function CaptureAt(lv, reason, settled)
    local db = AC.db
    if not db or not lv or not AC.Armory or not AC.Armory.ReadInventorySlot then return nil, false end
    local snaps = EnsureSnapshotsDB(db)
    local old = SavedAt(snaps, lv)
    local reference = HasCapture(old) and old or SavedAt(snaps, lv - 1)
    local prior = reference and reference.source == "live" and reference.slots or {}
    local slots, pending, checkEmpty, unchanged = {}, false, false, {}
    -- Commit the scan as a unit. Never patch a failed read with what used to
    -- be in a slot, or let an inventory teardown replace an intact picture.
    for _, def in ipairs(Snap.ALL_SLOTS) do
        local sid = def.id
        local item, loading = ReadLiveSlot(sid, prior[sid])
        if item == nil then return old, false end
        if item then
            slots[sid] = item
            pending = pending or loading
            if changedSlots[sid] then changedSlots[sid] = "changed" end
        elseif prior[sid] then
            if not (settled and changedSlots[sid]) then return old, false end
            if changedSlots[sid] ~= "empty" then
                checkEmpty = true
                changedSlots[sid] = "empty"
            end
        end
        if changedSlots[sid] and (item and item.itemId or 0) == (prior[sid] and prior[sid].itemId or 0) then
            unchanged[sid] = changedSlots[sid]
        end
    end
    if checkEmpty or not next(slots) then return old, false end

    local _, zone = AC.GetPlayerMapInfo()
    local played = AC.GetLivePlayedSeconds and AC.GetLivePlayedSeconds()
    local snapshot = {
        level = lv, ts = AC.Now(), zone = zone and zone ~= "" and zone or L["艾泽拉斯"],
        playedSec = played or (db.summary and db.summary.totalPlayedSec),
        goldCopper = AC.ReadCounter(AC.SafeCall(GetMoney)),
        maxHp = AC.ReadCounter(AC.SafeCall(UnitHealthMax, "player")),
        maxPower = AC.ReadCounter(AC.SafeCall(UnitPowerMax, "player")),
        source = "live", complete = true, reason = reason or "auto", slots = slots,
    }
    Summarize(snapshot)
    snaps[lv], snaps[tostring(lv)] = snapshot, nil
    if AC.MarkDirty then AC.MarkDirty("gear", "stamps") end
    changedSlots = unchanged
    return snapshot, true, pending, next(unchanged) ~= nil
end

-- Manual requests and delayed callbacks may only photograph the current level.
function Snap.Capture(targetLevel, reason, preserveExisting)
    local lv = CurrentLevel()
    if not AC.db or not lv or (targetLevel and tonumber(targetLevel) ~= lv) then return nil, false end
    local prior = SavedAt(AC.db.levelSnapshots, lv)
    if preserveExisting and prior and prior.complete and prior.source == "live" then return prior, false end
    return CaptureAt(lv, reason, false)
end

-- A catalogue range is evidence of wear, not a picture taken at a single
-- instant. Resolve each slot independently and never save estimates as live.
local function HistoryItem(rec, sid, id, fallback)
    fallback = fallback or {}
    local link = rec.link or fallback.link
    if ParseItemId(link) ~= id then link = "item:" .. id end
    return {
        itemId = id, slotId = sid, link = link,
        name = rec.name or fallback.name or link:match("%[(.-)%]") or (L["物品 #"] .. id),
        icon = rec.icon or fallback.icon or "Interface\\Icons\\INV_Misc_QuestionMark",
        quality = rec.quality or fallback.quality,
        ilvl = rec.itemLevel or rec.ilvl or fallback.itemLevel or 0,
    }
end

local function HistoryLevel(value)
    local lv = AC.ReadCounter(value)
    if lv and lv > 0 and lv <= 255 then return lv end
end

function Snap.BuildBackfillMap(charKey)
    local db = GetCharDB(charKey)
    if not db then return {} end
    local existing = db.levelSnapshots or {}
    local catalogue = db.gearCatalog or {}
    local byLevel, arrivals = {}, {}
    for _, log in ipairs({ db.levelSplits or {}, db.levelHistory or {} }) do
        for _, entry in pairs(log) do
            local lv = HistoryLevel(entry.level)
            if lv and (entry.reachedAt or 0) > 0 then arrivals[lv] = entry end
        end
    end

    local function offer(lv, sid, item, observedLv, at, order, continues)
        local saved = existing[lv] or existing[tostring(lv)]
        -- A legacy partial picture only proves the slots it actually contains.
        -- A complete scan also proves empties and must stay untouched.
        if HasCapture(saved) and (saved.complete == true or saved.slots[sid]
            or (saved.emptySlots and saved.emptySlots[sid])) then return end
        local bucket = byLevel[lv]
        if not bucket then
            local entry = arrivals[lv] or {}
            bucket = {
                level = lv, ts = entry.reachedAt or 0, zone = entry.zone,
                playedSec = entry.totalPlayedSec, source = "backfill", estimated = true,
                slots = {}, emptySlots = {}, evidence = {},
            }
            byLevel[lv] = bucket
        end
        -- Latest observation wins, even for a lower-quality replacement.
        -- A timed swap breaks a tie with catalogue data, never table order.
        local rank = bucket.evidence[sid]
        if rank then
            if observedLv < rank.level then return end
            if observedLv == rank.level and order == 0 and rank.order == 0
                and (at == 0 or rank.at == 0) and continues ~= rank.continues then
                -- If acquisition predates wear, the only timing evidence left
                -- is which of the two items extends into the following level.
                if not continues then return end
            elseif observedLv == rank.level then
                if at < rank.at or (at == rank.at and order < rank.order) then return end
                if at == rank.at and order == rank.order then
                    if not item or not bucket.slots[sid] or item.itemId ~= bucket.slots[sid].itemId then
                        bucket.slots[sid], bucket.emptySlots[sid] = nil, nil
                    end
                    return
                end
            end
        end
        bucket.evidence[sid] = { level = observedLv, at = at, order = order, continues = continues }
        bucket.slots[sid] = item
        bucket.emptySlots[sid] = not item or nil
    end

    for key, rec in pairs(catalogue) do
        local sid = tonumber(rec.slotId)
        local first = HistoryLevel(rec.minLevel or rec.firstLevel)
        local last = HistoryLevel(rec.maxLevel) or first
        local id = AC.ReadCounter(rec.itemId or key)
        if Snap.SLOT_BY_ID[sid] and first and id and id > 0 then
            local item = HistoryItem(rec, sid, id)
            -- firstLevel can refer to loot in a bag. Only minLevel marks wear.
            local firstAt = (not rec.firstLevel or rec.firstLevel == first) and rec.firstSeenAt or 0
            for lv = first, math.max(first, last) do
                local seen = lv == last and (rec.lastSeenAt or 0) > 0
                offer(lv, sid, item, seen and last or first, seen and rec.lastSeenAt or firstAt, 0, last > lv)
            end
        end
    end
    for i, change in ipairs(db.gearHistory or {}) do
        local sid = tonumber(change.slotId)
        local lv = HistoryLevel(change.level)
        local id = AC.ReadCounter(change.itemId)
        if lv and Snap.SLOT_BY_ID[sid] and id and (id > 0 or change.unequipped) then
            local at = tonumber(change.occurredAt or change.equippedAt) or 0
            local item = id > 0 and HistoryItem(change, sid, id, catalogue[id]) or nil
            offer(lv, sid, item, lv, at, i)
            -- Don't carry an item through a documented removal or replacement.
            -- Later levels need independent evidence to identify the new item.
            for later, bucket in pairs(byLevel) do
                local rank = bucket.evidence[sid]
                if later > lv and rank and rank.level <= lv and (rank.level < lv or rank.at <= at)
                    and bucket.slots[sid] and bucket.slots[sid].itemId ~= id then
                    bucket.slots[sid] = nil
                end
            end
        end
    end
    for lv, snapshot in pairs(byLevel) do
        snapshot.evidence = nil
        Summarize(snapshot)
        if snapshot.slotCount == 0 and not next(snapshot.emptySlots) then byLevel[lv] = nil end
    end
    return byLevel
end

function Snap.IsUnknownSlot(snapshot, sid)
    if not snapshot then return true end
    if snapshot.slots and snapshot.slots[sid] then return false end
    if snapshot.emptySlots and snapshot.emptySlots[sid] then return false end
    return snapshot.complete ~= true or snapshot.source == "backfill"
        or (snapshot.unknownSlots and snapshot.unknownSlots[sid]) == true
end

-- Returns sorted list of available levels and unified lookup map (live takes precedence over backfill)
function Snap.GetAllSnapshots(charKey)
    local db, isLive = GetCharDB(charKey)
    if not db then
        return {}, {}
    end
    -- Ensure live character always has current level captured
    if isLive then
        local curLv = CurrentLevel()
        if curLv and not HasCapture(SavedAt(db.levelSnapshots, curLv)) then
            Snap.Capture(curLv, "ondemand", false)
        end
    end

    local map = Snap.BuildBackfillMap(charKey)
    for lv, s in pairs(db.levelSnapshots or {}) do
        local nlv = HistoryLevel(lv)
        local inferred = nlv and map[nlv]
        if inferred and HasCapture(s) and s.complete ~= true then
            local combined = {}
            for key, value in pairs(s) do combined[key] = value end
            combined.level, combined.slots, combined.emptySlots = nlv, {}, {}
            combined.estimated, combined.inferredSlots = true, {}
            for sid, item in pairs(inferred.slots) do
                combined.slots[sid], combined.inferredSlots[sid] = item, true
            end
            for sid in pairs(inferred.emptySlots) do
                combined.emptySlots[sid], combined.inferredSlots[sid] = true, true
            end
            for sid, item in pairs(s.slots) do combined.slots[sid] = item end
            for sid, empty in pairs(s.emptySlots or {}) do combined.emptySlots[sid] = empty end
            Summarize(combined)
            map[nlv] = combined
        elseif nlv and (HasCapture(s) or (type(s) == "table" and s.source == "backfill" and not inferred)) then
            map[nlv] = s
        end
    end

    local levels = {}
    for lv in pairs(map) do
        table.insert(levels, lv)
    end
    table.sort(levels)
    return levels, map
end

function Snap.GetSnapshot(charKey, level)
    local levels, map = Snap.GetAllSnapshots(charKey)
    if level then
        return map[tonumber(level)], levels, map
    end
    local latest = levels[#levels]
    return latest and map[latest] or nil, levels, map
end

-- Compute slot-by-slot upgrade diff between targetLevel and prevLevel (or previous captured level)
function Snap.GetDiff(charKey, targetLevel, compareLevel, levels, map)
    if not levels or not map then levels, map = Snap.GetAllSnapshots(charKey) end
    local cur = targetLevel and map[targetLevel]
    if not cur then
        return { changes = {}, changedBySlot = {}, prevLevel = nil, comparableCount = 0, unknownCount = 0, ilvlDelta = 0, hpDelta = 0 }
    end

    local prevLv = compareLevel
    if not prevLv then
        for i = #levels, 1, -1 do
            if levels[i] < targetLevel then
                prevLv = levels[i]
                break
            end
        end
    end
    local prev = prevLv and map[prevLv] or nil
    local changes = {}
    local changedBySlot = {}

    local comparable, unknown = 0, 0
    if prev then
        for _, def in ipairs(Snap.ALL_SLOTS) do
            local a = prev.slots and prev.slots[def.id]
            local b = cur.slots and cur.slots[def.id]
            local aid = a and (a.itemId or 0) or 0
            local bid = b and (b.itemId or 0) or 0
            local known = not Snap.IsUnknownSlot(prev, def.id) and not Snap.IsUnknownSlot(cur, def.id)
            if known then comparable = comparable + 1 else unknown = unknown + 1 end
            if known and aid ~= bid then
                local ch = {
                    slotId = def.id,
                    slotName = L[def.short or def.name],
                    oldItem = a,
                    newItem = b,
                    ilvlDelta = (b and b.ilvl or 0) - (a and a.ilvl or 0),
                }
                table.insert(changes, ch)
                changedBySlot[def.id] = ch
            end
        end
    end

    local ilvlDelta = (prev and unknown == 0 and (cur.avgIlvl or 0) > 0 and (prev.avgIlvl or 0) > 0)
        and (math.floor(((cur.avgIlvl or 0) - (prev.avgIlvl or 0)) * 10 + 0.5) / 10) or 0
    local hpDelta = (prev and (cur.maxHp or 0) > 0 and (prev.maxHp or 0) > 0)
        and ((cur.maxHp or 0) - (prev.maxHp or 0)) or 0

    return {
        changes = changes,
        changedBySlot = changedBySlot,
        prevLevel = prev and prevLv or nil,
        comparableCount = comparable,
        unknownCount = unknown,
        ilvlDelta = ilvlDelta,
        hpDelta = hpDelta,
    }
end

-- Apply a snapshot cleanly to a native WoW DressUpModel (zero-flicker bind-once + uncached-only async TryOn!)

local function ComputeSnapSignature(snapshot)
    local parts = { tostring(snapshot.level or 0), tostring(snapshot.ts or 0) }
    local slots = snapshot.slots or {}
    for _, sid in ipairs(VISIBLE_DRESSUP_ORDER) do
        local it = slots[sid]
        if it then
            parts[#parts + 1] = tostring(sid) .. ":" .. tostring(it.transmogId or 0) .. ":" .. tostring(it.itemId or 0)
        end
    end
    return table.concat(parts, "|")
end

local function TryOnSnapshotSlot(model, item)
    if not model or not item or type(model.TryOn) ~= "function" then return end
    local okT = false
    if item.transmogId and item.transmogId > 0 then
        okT = pcall(model.TryOn, model, item.transmogId)
    end
    if not okT and type(item.link) == "string" and item.link ~= "" then
        pcall(model.TryOn, model, item.link)
    elseif not okT and item.itemId and item.itemId > 0 then
        pcall(model.TryOn, model, "item:" .. tostring(item.itemId))
    end
end

function Snap.ApplyToDressUpModel(model, snapshot, isLiveChar, forceRebind)
    if not model or not snapshot then return false end
    local sig = ComputeSnapSignature(snapshot)
    if not forceRebind and model._unitBound and model._snapSig == sig and model:IsShown() then
        return true
    end

    local mySeq = (model._ftOutfitSeq or 0) + 1
    model._ftOutfitSeq = mySeq
    model._snapSig = sig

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

    local slots = snapshot.slots or {}
    local uncached = {}
    if type(model.TryOn) == "function" then
        for _, sid in ipairs(VISIBLE_DRESSUP_ORDER) do
            local item = slots[sid]
            if item then
                TryOnSnapshotSlot(model, item)
                if item.itemId and item.itemId > 0 and C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
                    local cached = AC.Readable(AC.SafeCall(C_Item.GetItemInfo or GetItemInfo, item.itemId))
                    if not cached then
                        pcall(C_Item.RequestLoadItemDataByID, item.itemId)
                        uncached[#uncached + 1] = item
                    end
                end
            end
        end
    end

    if #uncached > 0 and C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0.50, function()
            if mySeq ~= model._ftOutfitSeq or not model:IsShown() then
                return
            end
            for _, item in ipairs(uncached) do
                TryOnSnapshotSlot(model, item)
            end
        end)
    end
    return true
end

-- ============================================================================
-- Passive Event Hooks (Zero Overhead, Debounced)
-- ============================================================================
-- Coalesce changes to both hands / multiple slots. The generation and level
-- checks prevent a late timer from writing new equipment into an old level.
local generation = 0
local function ScheduleCapture(reason, delay, level)
    generation = generation + 1
    local seq, owner = generation, AC.db
    local retries, attempt = { 0.5, 1.5, 3 }, 0
    local function run()
        if seq ~= generation or (owner and owner ~= AC.db) then return end
        local lv = CurrentLevel()
        if level and lv and lv ~= level then return end
        local _, saved, loading, unchanged = CaptureAt(lv, reason, true)
        -- The first read after a swap can still return the outgoing item.
        -- Keep the affected slots until a confirming scan or the retry limit.
        local retry = (not saved or loading or unchanged) and retries[attempt + 1] and C_Timer and C_Timer.After
        if saved then
            if not retry or not unchanged then changedSlots = {} end
            if AC.uiFrame and AC.uiFrame:IsShown() and AC.RefreshUI then AC.RefreshUI() end
        end
        attempt = attempt + 1
        if retry then
            C_Timer.After(retries[attempt], run)
        end
    end
    if C_Timer and C_Timer.After then C_Timer.After(delay, run) else run() end
end

AC.RegisterEvent("PLAYER_LOGIN", function()
    changedSlots, pendingLevel = {}, nil
    ScheduleCapture("login", 2)
end)

AC.RegisterEvent("PLAYER_LEVEL_UP", function(newLevel)
    local lv = AC.ReadCounter(newLevel)
    if not lv or lv < 2 or not AC.db then return end
    local previous = AC.db.summary and AC.db.summary.currentLevel
    if (previous and previous >= lv) or (pendingLevel and pendingLevel >= lv) then return end
    pendingLevel = lv
    -- At the transition, finish a pending swap before freezing the old level.
    -- Never project a newly acquired set backwards over unobserved levels.
    local old = SavedAt(AC.db.levelSnapshots, lv - 1)
    if previous == lv - 1 and (not old or not old.complete or next(changedSlots)) then
        CaptureAt(lv - 1, "level_graduate", true)
    end
    CaptureAt(lv, "level_up", false)
    ScheduleCapture("level_up_post", 1.5, lv)
end)

AC.RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function(slotId)
    local sid = AC.ReadCounter(slotId)
    if not sid or not Snap.SLOT_BY_ID[sid] then return end
    changedSlots[sid] = AC.Armory.ReadInventorySlot(sid) == 0 and "empty" or "changed"
    ScheduleCapture("equip_update", 0.8, CurrentLevel())
end)
AC.RegisterEvent("PLAYER_CAMPING", function() Snap.Capture(nil, "camp") end)
AC.RegisterEvent("PLAYER_QUITING", function() Snap.Capture(nil, "quit") end)
