-- ForeverTale: Dynamic Retail Native C_Map Atlas, Tile Renderer & 3-Lens Heatmap Data
-- Works cleanly across 11.x The War Within, 12.0 Midnight, Dragonflight, Eastern Kingdoms & Kalimdor.
-- Zero hardcoded static coordinates: reads real C_Map.GetMapArtLayers / GetMapArtLayerTextures / GetMapRectOnMap!

local _, AT = ...
local L = AT.L

local Atlas = {}
AT.RetailAtlas = Atlas

Atlas.CONTINENT_PRESETS = {
    { key = "current", label = "当前大陆", mapID = 0 },
    { key = "tww",     label = "卡兹阿加", mapID = 2274 },
    { key = "df",      label = "巨龙群岛", mapID = 1978 },
    { key = "ek",      label = "东部王国", mapID = 13 },
    { key = "kal",     label = "卡利姆多", mapID = 12 },
    { key = "world",   label = "全景",     mapID = 947 },
}

-- Walk parentMapID chain to find the continent-level uiMapID (mapType == 2) of the player's current location
function Atlas.GetCurrentContinentMapID()
    if not C_Map or type(C_Map.GetBestMapForUnit) ~= "function" then
        return 2274, "卡兹阿加"
    end
    local cur = AT.SafeNumber(AT.SafeCall(C_Map.GetBestMapForUnit, "player"), 0)
    local guard = 0
    local fallbackID, fallbackName = 2274, "卡兹阿加"
    while cur > 0 and guard < 8 do
        guard = guard + 1
        local info = type(C_Map.GetMapInfo) == "function" and AT.SafeCall(C_Map.GetMapInfo, cur) or nil
        if type(info) ~= "table" then break end
        if info.mapType == 2 then -- Enum.UIMapType.Continent
            return cur, AT.SafeString(info.name, "当前大陆")
        end
        if info.mapType == 3 and fallbackID == 2274 then
            fallbackID = cur
            fallbackName = AT.SafeString(info.name, fallbackName)
        end
        cur = AT.SafeNumber(info.parentMapID, 0)
    end
    return fallbackID, fallbackName
end

function Atlas.ResolveMapID(presetKey)
    if presetKey == "current" or not presetKey then
        return Atlas.GetCurrentContinentMapID()
    end
    for _, p in ipairs(Atlas.CONTINENT_PRESETS) do
        if p.key == presetKey and p.mapID > 0 then
            local nm = p.label
            if C_Map and type(C_Map.GetMapInfo) == "function" then
                local info = AT.SafeCall(C_Map.GetMapInfo, p.mapID)
                if type(info) == "table" and AT.SafeString(info.name, "") ~= "" then
                    nm = AT.SafeString(info.name, nm)
                end
            end
            return p.mapID, nm
        end
    end
    return Atlas.GetCurrentContinentMapID()
end

-- Fetch real Blizzard map art tiles for any Retail uiMapID (Continent or Single Zone!)
function Atlas.GetMapTiles(uiMapID)
    if not uiMapID or uiMapID <= 0 or not C_Map then return nil end
    if type(C_Map.GetMapArtLayers) ~= "function" or type(C_Map.GetMapArtLayerTextures) ~= "function" then
        return nil
    end
    local layers = AT.SafeCall(C_Map.GetMapArtLayers, uiMapID)
    if type(layers) ~= "table" or #layers == 0 then return nil end
    local layer = layers[1]
    local textures = AT.SafeCall(C_Map.GetMapArtLayerTextures, uiMapID, 1)
    if type(textures) ~= "table" or #textures == 0 then return nil end

    local lw = AT.SafeNumber(layer.layerWidth, 1002)
    local lh = AT.SafeNumber(layer.layerHeight, 668)
    local tw = AT.SafeNumber(layer.tileWidth, 256)
    local th = AT.SafeNumber(layer.tileHeight, 256)
    if lw <= 0 or lh <= 0 or tw <= 0 or th <= 0 then return nil end

    local cols = math.ceil(lw / tw)
    local rows = math.ceil(lh / th)
    return {
        uiMapID = uiMapID,
        layerWidth = lw,
        layerHeight = lh,
        tileWidth = tw,
        tileHeight = th,
        cols = cols,
        rows = rows,
        textures = textures,
    }
end

-- Record outdoor player death coordinates safely (zero CLEU)
function Atlas.RecordOutdoorDeath()
    if not AT.char or not C_Map or type(C_Map.GetBestMapForUnit) ~= "function" then return false end
    local _, instType = AT.SafeCall(GetInstanceInfo)
    if instType and instType ~= "none" then return false end

    local mapID = AT.SafeNumber(AT.SafeCall(C_Map.GetBestMapForUnit, "player"), 0)
    if mapID <= 0 then return false end
    local x, y = 0.5, 0.5
    if type(C_Map.GetPlayerMapPosition) == "function" then
        local pos = AT.SafeCall(C_Map.GetPlayerMapPosition, mapID, "player")
        if type(pos) == "table" and type(pos.GetXY) == "function" then
            local px, py = AT.SafeCall(pos.GetXY, pos)
            if type(px) == "number" and type(py) == "number" and px > 0 and py > 0 then
                x, y = px, py
            end
        end
    end
    local zone = AT.SafeString(AT.SafeCall(GetRealZoneText), "")
    AT.char.life.deathCoords = AT.char.life.deathCoords or {}
    table.insert(AT.char.life.deathCoords, 1, {
        mapID = mapID,
        x = math.floor(x * 10000) / 10000,
        y = math.floor(y * 10000) / 10000,
        zone = zone,
        ts = AT.Now(),
        date = AT.DateKey(),
    })
    while #AT.char.life.deathCoords > 200 do
        table.remove(AT.char.life.deathCoords)
    end
    return true
end

local function MatchExploreInfo(zoneName, byName)
    if not zoneName or zoneName == "" or type(byName) ~= "table" then return nil end
    -- Direct match or "探索<zoneName>" / "Explore <zoneName>"
    if byName["探索" .. zoneName] then return byName["探索" .. zoneName] end
    if byName["Explore " .. zoneName] then return byName["Explore " .. zoneName] end
    for achName, info in pairs(byName) do
        if achName:find(zoneName, 1, true) then
            return info
        end
    end
    return nil
end

-- Build child zone overlays with exact normalized bounding boxes on the given continent uiMapID
function Atlas.GetZonesForMap(parentMapID, char)
    local c = char or AT.GetCharacter()
    local zones = {}
    if not parentMapID or parentMapID <= 0 or not C_Map or type(C_Map.GetMapChildrenInfo) ~= "function" then
        return zones
    end

    local exploreByName = (c and c.explore and c.explore.exploreByName) or {}
    local zoneTimes = (c and c.life and c.life.zones) or {}
    local deathCoords = (c and c.life and c.life.deathCoords) or {}

    local deathByMap = {}
    local deathByName = {}
    for _, d in ipairs(deathCoords) do
        if d.mapID then deathByMap[d.mapID] = (deathByMap[d.mapID] or 0) + 1 end
        if d.zone and d.zone ~= "" then deathByName[d.zone] = (deathByName[d.zone] or 0) + 1 end
    end

    local maxTime = 1
    for _, sec in pairs(zoneTimes) do
        if sec > maxTime then maxTime = sec end
    end
    local maxDeaths = 1
    for _, cnt in pairs(deathByMap) do
        if cnt > maxDeaths then maxDeaths = cnt end
    end

    -- mapType = 3 (Zone), or nil if world map (947 -> continents mapType 2)
    local targetType = (parentMapID == 947) and 2 or 3
    local children = AT.SafeCall(C_Map.GetMapChildrenInfo, parentMapID, targetType, true)
    if type(children) ~= "table" then return zones end

    local seen = {}
    for _, ch in ipairs(children) do
        local cid = AT.SafeNumber(ch.mapID, 0)
        local cname = AT.SafeString(ch.name, "")
        if cid > 0 and cname ~= "" and not seen[cid] then
            local minX, maxX, minY, maxY
            if type(C_Map.GetMapRectOnMap) == "function" then
                minX, maxX, minY, maxY = AT.SafeCall(C_Map.GetMapRectOnMap, cid, parentMapID)
            end
            if type(minX) == "number" and type(maxX) == "number" and type(minY) == "number" and type(maxY) == "number"
                and maxX > minX and maxY > minY and minX >= 0 and maxX <= 1.05 and minY >= 0 and maxY <= 1.05 then
                seen[cid] = true
                local expInfo = MatchExploreInfo(cname, exploreByName)
                local dwellSec = zoneTimes[cname] or 0
                local dCount = math.max(deathByMap[cid] or 0, deathByName[cname] or 0)

                table.insert(zones, {
                    mapID = cid,
                    name = cname,
                    minX = math.max(0, minX),
                    maxX = math.min(1, maxX),
                    minY = math.max(0, minY),
                    maxY = math.min(1, maxY),
                    cx = (minX + maxX) * 0.5,
                    cy = (minY + maxY) * 0.5,
                    explore = expInfo,
                    explored = expInfo and expInfo.completed == true or false,
                    exploreCur = expInfo and expInfo.cur or 0,
                    exploreMax = expInfo and expInfo.max or 0,
                    missing = expInfo and expInfo.missing or {},
                    dwellSec = dwellSec,
                    footprintHeat = dwellSec > 0 and math.max(0.22, math.min(1.0, dwellSec / maxTime)) or 0,
                    deaths = dCount,
                    deathHeat = dCount > 0 and math.max(0.28, math.min(1.0, dCount / maxDeaths)) or 0,
                })
            end
        end
    end

    table.sort(zones, function(a, b) return (a.name or "") < (b.name or "") end)
    return zones
end

function Atlas.GetDeathsForZone(mapID, zoneName, char)
    local c = char or AT.GetCharacter()
    local out = {}
    for _, d in ipairs((c and c.life and c.life.deathCoords) or {}) do
        if (mapID and d.mapID == mapID) or (zoneName and zoneName ~= "" and d.zone == zoneName) then
            table.insert(out, d)
        end
    end
    return out
end
