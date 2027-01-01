-- Lookup only targets the player added. Never enumerate the loot journal,
-- bags or collection on login, mouseover or loot.
local _, AT = ...
local Grudge = AT.Grudge
local items, npcs

function Grudge.InvalidateSources()
    items, npcs = nil, nil
end

local function IndexSources()
    if items then return end
    items, npcs = {}, {}
    for _, target in ipairs(AT.root.grudge.targets) do
        if (target.itemID or 0) > 0 then items[target.itemID] = target end
        if (target.npcID or 0) > 0 then
            local id = target.npcID
            npcs[id] = npcs[id] or {}
            table.insert(npcs[id], target)
        end
    end
end

local function CreatureID(guid)
    if not AT.IsSafeValue(guid) or type(guid) ~= "string" then return end
    return tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-") or "")
end

-- Multiple slots, AoE loot and reopening a corpse can repeat the same GUID.
-- Bound the cache and keep it off disk. A source is not proof of acquisition.
local seen, recent, cursor = {}, {}, 1
local function RecordSources(...)
    for i = 1, select("#", ...), 2 do
        local guid = select(i, ...)
        local id = CreatureID(guid)
        local targets = id and npcs[id]
        if targets and not seen[guid] then
            if recent[cursor] then seen[recent[cursor]] = nil end
            recent[cursor], seen[guid] = guid, true
            cursor = cursor % 256 + 1
            for _, target in ipairs(targets) do
                if not target.won then Grudge.RecordAttempt(target, 0, "npc") end
            end
        end
    end
end

function Grudge.OnLootReady()
    if not AT.root or not AT.root.grudge then return end
    if type(GetLootSourceInfo) ~= "function" or type(GetNumLootItems) ~= "function" then return end
    IndexSources()
    if not next(npcs) then return end
    local count = AT.SafeNumber(AT.SafeCall(GetNumLootItems), 0)
    for slot = 1, count do
        RecordSources(AT.SafeCall(GetLootSourceInfo, slot))
    end
end

local function AddProgress(tooltip, target)
    if not target or target.won then return end
    local p = Grudge.GetDropProgress(target)
    tooltip:AddLine(string.format("ForeverTale · %s", target.name), 0.97, 0.80, 0.40, true)
    tooltip:AddLine(string.format("累计 %d 次 · 本次登录 %d 次 · 本周 %d 次", p.total, p.session, p.week),
        0.48, 0.90, 0.86, true)
    if p.rate then
        tooltip:AddLine("设定掉率 " .. Grudge.FormatPercent(p.rate) .. " · 累计至少一次 " ..
            Grudge.FormatPercent(p.chance) .. "（估算）", 0.76, 0.72, 0.65, true)
    end
end

local installed = false
function Grudge.InstallDropTooltips()
    local register = TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
    local types = Enum and Enum.TooltipDataType
    if installed or type(register) ~= "function" or not types then return end
    installed = true
    local function Enabled(tooltip, data)
        return tooltip == GameTooltip and AT.GetSetting("dropTooltips")
            and AT.IsSafeValue(data) and type(data) == "table"
    end
    if types.Item then
        register(types.Item, function(tooltip, data)
            if not Enabled(tooltip, data) then return end
            local id = AT.SafeNumber(data.id, 0)
            if id <= 0 then return end
            -- The ledger supplies its own extended version of these lines.
            if Grudge.ledgerRows and tooltip.GetOwner then
                local owner = AT.SafeCall(tooltip.GetOwner, tooltip)
                if AT.IsSafeValue(owner) and Grudge.ledgerRows[owner] then return end
            end
            IndexSources()
            AddProgress(tooltip, items[id])
        end)
    end
    if types.Unit then
        register(types.Unit, function(tooltip, data)
            if not Enabled(tooltip, data) then return end
            local id = CreatureID(data.guid)
            if not id then return end
            IndexSources()
            if not npcs[id] then return end
            for _, target in ipairs(npcs[id]) do AddProgress(tooltip, target) end
        end)
    end
end
