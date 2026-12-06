-- ForeverTale: Level Gear Snapshot & Time Mirror 3D Engine (v2.0.0)
-- Captures a full 19-slot C-key paperdoll snapshot for every character level:
--   * Auto-captures graduating & incoming snapshots on PLAYER_LEVEL_UP
--   * Silently refreshes current level snapshot on PLAYER_EQUIPMENT_CHANGED (0.8s debounce)
--   * Transparently backfills pre-v2.0 historical levels ONLY where real gearCatalog records exist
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
            if okV and type(appliedSourceID) == "number" and appliedSourceID > 0 then
                return appliedSourceID
            end
        end
    end
    return nil
end

local function ReadLiveSlot(slotId)
    if type(GetInventoryItemLink) ~= "function" then
        return nil
    end
    local link = AC.SafeCall(GetInventoryItemLink, "player", slotId)
    if type(link) ~= "string" or link == "" then
        return nil
    end
    local itemId = ParseItemId(link)
    local tex = AC.SafeCall(GetInventoryItemTexture, "player", slotId)
    local quality = AC.SafeNumber(AC.SafeCall(GetInventoryItemQuality, "player", slotId), -1)
    local name, ilvl = nil, 0

    -- Modern WoW Forever 1.60.1 / 11.x+ engine uses C_Item.GetItemInfo & C_Item.GetCurrentItemLevel!
    local infoFn = (C_Item and type(C_Item.GetItemInfo) == "function") and C_Item.GetItemInfo or GetItemInfo
    if type(infoFn) == "function" then
        local n, _, q, rawIlvl, _, _, _, _, _, icon = AC.SafeCall(infoFn, link)
        if type(n) == "string" and n ~= "" then name = n end
        if quality < 0 and type(q) == "number" then quality = q end
        if type(rawIlvl) == "number" and rawIlvl > 0 then ilvl = rawIlvl end
        if (not tex or tex == "") and icon then tex = icon end
    end
    if ilvl == 0 and C_Item and type(C_Item.GetCurrentItemLevel) == "function" and type(ItemLocation) == "table" and type(ItemLocation.CreateFromEquipmentSlot) == "function" then
        local okLoc, loc = pcall(ItemLocation.CreateFromEquipmentSlot, ItemLocation, slotId)
        if okLoc and loc then
            local curIlvl = AC.SafeNumber(AC.SafeCall(C_Item.GetCurrentItemLevel, loc), 0)
            if curIlvl > 0 then ilvl = curIlvl end
        end
    end
    local detFn = (C_Item and type(C_Item.GetDetailedItemLevelInfo) == "function") and C_Item.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo
    if ilvl == 0 and type(detFn) == "function" then
        local dIlvl = AC.SafeNumber(AC.SafeCall(detFn, link), 0)
        if dIlvl > 0 then ilvl = dIlvl end
    end
    if not name or name == "" then
        name = link:match("%[(.-)%]") or (L["物品 #"] .. tostring(itemId))
    end
    if quality < 0 then quality = 1 end

    return {
        slotId = slotId,
        itemId = itemId,
        link = link,
        name = name,
        quality = quality,
        ilvl = ilvl,
        icon = tex or "Interface\\Icons\\INV_Misc_QuestionMark",
        transmogId = GetSlotTransmogSource(slotId),
    }
end

-- Capture a full 19-slot snapshot for targetLevel (defaults to player's current level)
function Snap.Capture(targetLevel, reason, preserveExisting)
    if not AC.db then return nil end
    local snaps = EnsureSnapshotsDB(AC.db)
    local curLv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (AC.db.summary and AC.db.summary.currentLevel) or 1)
    local lv = tonumber(targetLevel) or curLv
    if lv < 1 then lv = 1 end

    if preserveExisting and snaps[lv] and snaps[lv].source == "live" and snaps[lv].slotCount and snaps[lv].slotCount > 0 then
        return snaps[lv]
    end

    local slots = {}
    local ilvlSum, ilvlCount, slotCount = 0, 0, 0
    local qualityCounts = { [0] = 0, [1] = 0, [2] = 0, [3] = 0, [4] = 0, [5] = 0 }

    for _, def in ipairs(Snap.ALL_SLOTS) do
        local rec = ReadLiveSlot(def.id)
        if rec then
            slots[def.id] = rec
            slotCount = slotCount + 1
            local q = math.min(5, math.max(0, rec.quality or 1))
            qualityCounts[q] = (qualityCounts[q] or 0) + 1
            -- Classic average ilvl excludes shirt (4) & tabard (19)
            if def.id ~= 4 and def.id ~= 19 and (rec.ilvl or 0) > 0 then
                ilvlSum = ilvlSum + rec.ilvl
                ilvlCount = ilvlCount + 1
            end
        end
    end

    -- Guard against Forever 1.60.1 logout/loading teardown returning 0 slots and clobbering a good snapshot
    if slotCount == 0 and snaps[lv] and snaps[lv].source == "live" and (snaps[lv].slotCount or 0) > 0 then
        return snaps[lv]
    end

    local _, zone = AC.GetPlayerMapInfo()
    local totalPlayed = 0
    if AC.GetLivePlayedSeconds then
        totalPlayed = select(1, AC.GetLivePlayedSeconds()) or 0
    elseif AC.db.summary then
        totalPlayed = AC.db.summary.totalPlayedSec or 0
    end
    local moneyCopper = AC.SafeNumber(AC.SafeCall(GetMoney), (AC.db.summary and AC.db.summary.lastMoney) or 0)
    local maxHp = AC.SafeNumber(AC.SafeCall(UnitHealthMax, "player"), 0)
    local maxPower = AC.SafeNumber(AC.SafeCall(UnitPowerMax, "player"), 0)

    local snapshot = {
        level = lv,
        ts = AC.Now(),
        zone = (zone and zone ~= "") and zone or L["艾泽拉斯"],
        playedSec = totalPlayed,
        goldCopper = moneyCopper,
        avgIlvl = ilvlCount > 0 and (math.floor((ilvlSum / ilvlCount) * 10 + 0.5) / 10) or 0,
        maxHp = maxHp,
        maxPower = maxPower,
        slotCount = slotCount,
        qualityCounts = qualityCounts,
        source = "live",
        reason = reason or "auto",
        slots = slots,
    }
    snaps[lv] = snapshot
    return snapshot
end

-- Transparently reconstruct partial historical snapshots ONLY from real gearCatalog records
-- Never invents items; clearly marked source = "backfill" so UI distinguishes live vs backfilled levels.
function Snap.BuildBackfillMap(charKey)
    local db = select(1, GetCharDB(charKey))
    if not db or type(db.gearCatalog) ~= "table" then
        return {}
    end
    local existing = db.levelSnapshots or {}
    local byLevel = {}

    for _, rec in pairs(db.gearCatalog) do
        local slotId = tonumber(rec.slotId)
        local minLv = tonumber(rec.minLevel or rec.firstLevel)
        local maxLv = tonumber(rec.maxLevel or rec.minLevel or rec.firstLevel)
        if slotId and Snap.SLOT_BY_ID[slotId] and minLv and minLv >= 1 then
            maxLv = math.max(minLv, maxLv or minLv)
            -- Record at the level it was acquired (minLv) if no live snapshot exists there
            if not existing[minLv] then
                local bucket = byLevel[minLv]
                if not bucket then
                    bucket = {
                        level = minLv,
                        ts = rec.firstSeenAt or 0,
                        zone = rec.firstZone or L["艾泽拉斯"],
                        playedSec = 0,
                        goldCopper = 0,
                        avgIlvl = 0,
                        maxHp = 0,
                        slotCount = 0,
                        qualityCounts = { [0] = 0, [1] = 0, [2] = 0, [3] = 0, [4] = 0, [5] = 0 },
                        source = "backfill",
                        slots = {},
                    }
                    byLevel[minLv] = bucket
                end
                local cur = bucket.slots[slotId]
                if not cur or (rec.itemLevel or 0) > (cur.ilvl or 0) or (rec.quality or 0) > (cur.quality or 0) then
                    bucket.slots[slotId] = {
                        slotId = slotId,
                        itemId = rec.itemId or 0,
                        link = rec.link or ("item:" .. tostring(rec.itemId or 0)),
                        name = rec.name or L["未知装备"],
                        quality = rec.quality or 1,
                        ilvl = rec.itemLevel or 0,
                        icon = rec.icon or "Interface\\Icons\\INV_Misc_QuestionMark",
                    }
                end
            end
        end
    end

    -- Enrich backfilled buckets with real levelSplits timestamp/zone/playedSec when available
    local splitsByLv = {}
    for _, sp in ipairs(db.levelSplits or {}) do
        if sp.level then splitsByLv[sp.level] = sp end
    end
    for lv, b in pairs(byLevel) do
        local sp = splitsByLv[lv]
        if sp then
            if (sp.reachedAt or 0) > 0 then b.ts = sp.reachedAt end
            if sp.zone and sp.zone ~= "" then b.zone = sp.zone end
            if (sp.totalPlayedSec or 0) > 0 then b.playedSec = sp.totalPlayedSec end
        end
        local cnt, sum, icnt = 0, 0, 0
        for sid, s in pairs(b.slots) do
            cnt = cnt + 1
            local q = math.min(5, math.max(0, s.quality or 1))
            b.qualityCounts[q] = (b.qualityCounts[q] or 0) + 1
            if sid ~= 4 and sid ~= 19 and (s.ilvl or 0) > 0 then
                sum = sum + s.ilvl
                icnt = icnt + 1
            end
        end
        b.slotCount = cnt
        b.avgIlvl = icnt > 0 and (math.floor((sum / icnt) * 10 + 0.5) / 10) or 0
    end

    return byLevel
end

-- Returns sorted list of available levels and unified lookup map (live takes precedence over backfill)
function Snap.GetAllSnapshots(charKey)
    local db, isLive = GetCharDB(charKey)
    if not db then
        return {}, {}
    end
    -- Ensure live character always has current level captured
    if isLive then
        local curLv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), (db.summary and db.summary.currentLevel) or 1)
        if not (db.levelSnapshots and db.levelSnapshots[curLv]) then
            Snap.Capture(curLv, "ondemand", false)
        end
    end

    local map = {}
    local backfill = Snap.BuildBackfillMap(charKey)
    for lv, b in pairs(backfill) do
        map[lv] = b
    end
    for lv, s in pairs(db.levelSnapshots or {}) do
        local nlv = tonumber(lv)
        if nlv and type(s) == "table" then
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
    if level and map[level] then
        return map[level], levels, map
    end
    local latest = levels[#levels]
    return latest and map[latest] or nil, levels, map
end

-- Compute slot-by-slot upgrade diff between targetLevel and prevLevel (or previous captured level)
function Snap.GetDiff(charKey, targetLevel, compareLevel)
    local levels, map = Snap.GetAllSnapshots(charKey)
    local cur = targetLevel and map[targetLevel]
    if not cur then
        return { changes = {}, changedBySlot = {}, prevLevel = nil, ilvlDelta = 0, hpDelta = 0 }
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

    if prev then
        local prevIsBackfill = (prev.source == "backfill")
        for _, def in ipairs(Snap.ALL_SLOTS) do
            local a = prev.slots and prev.slots[def.id]
            local b = cur.slots and cur.slots[def.id]
            local aid = a and (a.itemId or 0) or 0
            local bid = b and (b.itemId or 0) or 0
            -- When comparing against a partial historical backfill, only flag slots that actually had a recorded item in prev!
            local validDiff = (bid > 0 and bid ~= aid) and ((not prevIsBackfill) or (aid > 0))
            if validDiff then
                local ch = {
                    slotId = def.id,
                    slotName = L[def.short or def.name],
                    oldItem = a,
                    newItem = b,
                    ilvlDelta = (b.ilvl or 0) - (a and a.ilvl or 0),
                }
                table.insert(changes, ch)
                changedBySlot[def.id] = ch
            end
        end
    end

    local ilvlDelta = (prev and (cur.avgIlvl or 0) > 0 and (prev.avgIlvl or 0) > 0)
        and (math.floor(((cur.avgIlvl or 0) - (prev.avgIlvl or 0)) * 10 + 0.5) / 10) or 0
    local hpDelta = (prev and (cur.maxHp or 0) > 0 and (prev.maxHp or 0) > 0)
        and ((cur.maxHp or 0) - (prev.maxHp or 0)) or 0

    return {
        changes = changes,
        changedBySlot = changedBySlot,
        prevLevel = prevLv,
        ilvlDelta = ilvlDelta,
        hpDelta = hpDelta,
    }
end

-- Apply a snapshot cleanly to a native WoW DressUpModel (zero-flicker bind-once + uncached-only async TryOn!)
local modelApplySeq = 0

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

    modelApplySeq = modelApplySeq + 1
    local mySeq = modelApplySeq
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
                    local cached = type(GetItemInfo) == "function" and AC.SafeCall(GetItemInfo, item.itemId)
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
            if mySeq ~= modelApplySeq or not model:IsShown() then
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
local equipDebounce = false

local function ScheduleEquipRefresh()
    if equipDebounce then return end
    equipDebounce = true
    local function run()
        equipDebounce = false
        Snap.Capture(nil, "equip_update", false)
    end
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0.8, run)
    else
        run()
    end
end

AC.RegisterEvent("PLAYER_LOGIN", function()
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(3.2, function()
            Snap.Capture(nil, "login", false)
        end)
    else
        Snap.Capture(nil, "login", false)
    end
end)

AC.RegisterEvent("PLAYER_LEVEL_UP", function(newLevel)
    local lv = tonumber(newLevel) or AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 1)
    -- Preserve graduating snapshot of (lv - 1) if not yet saved
    if lv > 1 then
        Snap.Capture(lv - 1, "level_graduate", true)
    end
    -- Capture incoming snapshot at new level (and refresh after 1.5s for updated UnitHealthMax)
    Snap.Capture(lv, "level_up", false)
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(1.5, function()
            Snap.Capture(lv, "level_up_post", false)
        end)
    end
end)

AC.RegisterEvent("PLAYER_EQUIPMENT_CHANGED", ScheduleEquipRefresh)
-- Capture cleanly when player initiates camp/quit while world state is still live (never read blank gear on PLAYER_LOGOUT)
AC.RegisterEvent("PLAYER_CAMPING", function()
    Snap.Capture(nil, "camp", false)
end)
AC.RegisterEvent("PLAYER_QUITING", function()
    Snap.Capture(nil, "quit", false)
end)
