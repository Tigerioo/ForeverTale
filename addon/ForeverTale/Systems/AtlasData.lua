-- ForeverTale: Real Blizzard C_Map Dual-Continent Atlas & Flight-Arc Engine (v2.0.1)
-- Renders 100% authentic in-game Blizzard world map tiles via C_Map.GetMapArtLayers / GetMapArtLayerTextures
-- and computes exact pixel-perfect zone coordinates via C_Map.GetMapChildrenInfo + C_Map.GetMapRectOnMap
-- (automatically aligning all 43 Classic + WoW Forever zones: 河林 / 海加尔山 / 辛德拉 / 泽风岛!).
-- Gracefully falls back to Media\AzerothAtlas.tga only in headless tests or if C_Map art APIs are absent.

local _, AC = ...
local L = AC.L

local Atlas = {}
AC.AtlasData = Atlas

Atlas.MAP_TEXTURE = nil -- Native C_Map art tiles + 0-KB ocean gradient fallback (AzerothAtlas.tga retired)
Atlas.WAX_TEXTURE = "Interface\\AddOns\\ForeverTale\\Media\\WaxSealRing.tga"
Atlas.HALO_TEXTURE = "Interface\\AddOns\\ForeverTale\\Media\\GlowHalo.tga"
Atlas.DOT_TEXTURE = "Interface\\AddOns\\ForeverTale\\Media\\DotSoft.tga"
Atlas.ARROW_TEXTURE = "Interface\\AddOns\\ForeverTale\\Media\\NavArrow.tga"
Atlas.RING_TEXTURE = "Interface\\AddOns\\ForeverTale\\Media\\RingTrack.tga"

-- Classic / WoW Forever canonical uiMapIDs
Atlas.MAP_IDS = {
    WORLD = 947,  -- Azeroth (World)
    KAL   = 1414, -- Kalimdor
    EK    = 1415, -- Eastern Kingdoms
}

-- Fallback normalized coordinates (used ONLY if C_Map.GetMapRectOnMap is unavailable)
Atlas.ZONE_COORDS = {
    ["提瑞斯法林地"]     = { x = 0.70, y = 0.14, c = "EK" },
    ["幽暗城"]           = { x = 0.72, y = 0.17, c = "EK", capital = true },
    ["西瘟疫之地"]       = { x = 0.77, y = 0.16, c = "EK" },
    ["东瘟疫之地"]       = { x = 0.85, y = 0.15, c = "EK" },
    ["银松森林"]         = { x = 0.67, y = 0.24, c = "EK" },
    ["奥特兰克山脉"]     = { x = 0.75, y = 0.24, c = "EK" },
    ["希尔斯布莱德丘陵"] = { x = 0.74, y = 0.30, c = "EK" },
    ["辛特兰"]           = { x = 0.84, y = 0.27, c = "EK" },
    ["阿拉希高地"]       = { x = 0.81, y = 0.35, c = "EK" },
    ["河林"]             = { x = 0.71, y = 0.22, c = "EK", forever = true },
    ["湿地"]             = { x = 0.76, y = 0.41, c = "EK" },
    ["丹莫罗"]           = { x = 0.73, y = 0.49, c = "EK" },
    ["铁炉堡"]           = { x = 0.75, y = 0.46, c = "EK", capital = true },
    ["洛克莫丹"]         = { x = 0.83, y = 0.49, c = "EK" },
    ["灼热峡谷"]         = { x = 0.77, y = 0.56, c = "EK" },
    ["荒芜之地"]         = { x = 0.85, y = 0.57, c = "EK" },
    ["燃烧平原"]         = { x = 0.79, y = 0.61, c = "EK" },
    ["暴风城"]           = { x = 0.69, y = 0.59, c = "EK", capital = true },
    ["艾尔文森林"]       = { x = 0.72, y = 0.62, c = "EK" },
    ["赤脊山"]           = { x = 0.81, y = 0.66, c = "EK" },
    ["西部荒野"]         = { x = 0.67, y = 0.69, c = "EK" },
    ["暮色森林"]         = { x = 0.75, y = 0.72, c = "EK" },
    ["逆风小径"]         = { x = 0.80, y = 0.73, c = "EK" },
    ["悲伤沼泽"]         = { x = 0.86, y = 0.73, c = "EK" },
    ["诅咒之地"]         = { x = 0.84, y = 0.81, c = "EK" },
    ["荆棘谷"]           = { x = 0.74, y = 0.84, c = "EK" },

    ["泰达希尔"]         = { x = 0.16, y = 0.11, c = "KAL" },
    ["达纳苏斯"]         = { x = 0.13, y = 0.13, c = "KAL", capital = true },
    ["黑海岸"]           = { x = 0.19, y = 0.21, c = "KAL" },
    ["月光林地"]         = { x = 0.26, y = 0.14, c = "KAL" },
    ["费伍德森林"]       = { x = 0.25, y = 0.23, c = "KAL" },
    ["冬泉谷"]           = { x = 0.34, y = 0.18, c = "KAL" },
    ["海加尔山"]         = { x = 0.29, y = 0.21, c = "KAL", forever = true },
    ["泽风岛"]           = { x = 0.13, y = 0.27, c = "KAL", forever = true },
    ["灰谷"]             = { x = 0.24, y = 0.34, c = "KAL" },
    ["艾萨拉"]           = { x = 0.36, y = 0.32, c = "KAL" },
    ["石爪山脉"]         = { x = 0.18, y = 0.42, c = "KAL" },
    ["杜隆塔尔"]         = { x = 0.36, y = 0.45, c = "KAL" },
    ["奥格瑞玛"]         = { x = 0.35, y = 0.41, c = "KAL", capital = true },
    ["贫瘠之地"]         = { x = 0.30, y = 0.52, c = "KAL" },
    ["莫高雷"]           = { x = 0.23, y = 0.54, c = "KAL" },
    ["雷霆崖"]           = { x = 0.22, y = 0.50, c = "KAL", capital = true },
    ["凄凉之地"]         = { x = 0.15, y = 0.54, c = "KAL" },
    ["尘泥沼泽"]         = { x = 0.35, y = 0.62, c = "KAL" },
    ["菲拉斯"]           = { x = 0.17, y = 0.67, c = "KAL" },
    ["辛德拉"]           = { x = 0.14, y = 0.72, c = "KAL", forever = true },
    ["千针石林"]         = { x = 0.28, y = 0.68, c = "KAL" },
    ["塔纳利斯"]         = { x = 0.34, y = 0.78, c = "KAL" },
    ["安戈洛环形山"]     = { x = 0.25, y = 0.78, c = "KAL" },
    ["希利苏斯"]         = { x = 0.19, y = 0.83, c = "KAL" },
}

local FOREVER_ZONE_KEYS = {
    ["河林"] = true, ["Riverwood"] = true, ["Riverglades"] = true,
    ["海加尔山"] = true, ["Mount Hyjal"] = true, ["Hyjal"] = true,
    ["辛德拉"] = true, ["Cindara"] = true, ["Shen'dralas"] = true,
    ["泽风岛"] = true, ["Zephyr Isle"] = true, ["Zephras Isle"] = true,
}

-- Resolve any localized zone name (zhCN or enUS) to canonical key
function Atlas.ResolveCanonicalKey(zoneName)
    if type(zoneName) ~= "string" or zoneName == "" then return nil end
    if Atlas.ZONE_COORDS[zoneName] then return zoneName end
    local alias = AC.Heritage and AC.Heritage.EN_ZONE_ALIAS and AC.Heritage.EN_ZONE_ALIAS[zoneName]
    if alias and Atlas.ZONE_COORDS[alias] then return alias end
    local stripped = zoneName:gsub("^探索", ""):gsub("^Explore%s+", "")
    if Atlas.ZONE_COORDS[stripped] then return stripped end
    if alias and Atlas.ZONE_COORDS[alias] then return alias end
    for k in pairs(Atlas.ZONE_COORDS) do
        if zoneName:find(k, 1, true) then return k end
    end
    return zoneName
end

function Atlas.ResolveZoneCoord(zoneName)
    local key = Atlas.ResolveCanonicalKey(zoneName)
    if not key then return nil, nil end
    return key, Atlas.ZONE_COORDS[key]
end

-- Detect player's current continent ("EK" or "KAL") from live C_Map parent walk
function Atlas.GetPlayerContinent()
    if C_Map and type(C_Map.GetBestMapForUnit) == "function" and type(C_Map.GetMapInfo) == "function" then
        local mid = AC.SafeNumber(AC.SafeCall(C_Map.GetBestMapForUnit, "player"), 0)
        local guard = 0
        while mid > 0 and guard < 8 do
            guard = guard + 1
            if mid == Atlas.MAP_IDS.EK then return "EK" end
            if mid == Atlas.MAP_IDS.KAL then return "KAL" end
            local info = AC.SafeCall(C_Map.GetMapInfo, mid)
            if type(info) == "table" and type(info.parentMapID) == "number" and info.parentMapID > 0 and info.parentMapID ~= mid then
                mid = info.parentMapID
            else
                break
            end
        end
    end
    local _, zone = AC.GetPlayerMapInfo()
    local _, coord = Atlas.ResolveZoneCoord(zone or "")
    return (coord and coord.c) or "EK"
end

-- Cache real Blizzard zone positions & geographic silhouette highlights discovered via C_Map
local liveRectCache = {} -- [viewMapID] = { [canonicalKey] = { x, y, minX, maxX, minY, maxY, mapId, cont, name } }
local liveZoneMapIDs = {} -- [canonicalKey] = uiMapID
local highlightCache = {} -- [cacheKey] = highlightTable | false

-- Fallback Classic uiMapIDs so single-zone Blizzard map tiles work even before live continent scan
Atlas.CLASSIC_ZONE_MAP_IDS = {
    ["杜隆塔尔"] = 1411, ["莫高雷"] = 1412, ["贫瘠之地"] = 1413, ["阿拉希高地"] = 1417,
    ["荒芜之地"] = 1418, ["诅咒之地"] = 1419, ["提瑞斯法林地"] = 1420, ["银松森林"] = 1421,
    ["西瘟疫之地"] = 1422, ["东瘟疫之地"] = 1423, ["希尔斯布莱德丘陵"] = 1424, ["辛特兰"] = 1425,
    ["丹莫罗"] = 1426, ["灼热峡谷"] = 1427, ["燃烧平原"] = 1428, ["艾尔文森林"] = 1429,
    ["逆风小径"] = 1430, ["暮色森林"] = 1431, ["洛克莫丹"] = 1432, ["赤脊山"] = 1433,
    ["荆棘谷"] = 1434, ["悲伤沼泽"] = 1435, ["西部荒野"] = 1436, ["湿地"] = 1437,
    ["泰达希尔"] = 1438, ["黑海岸"] = 1439, ["灰谷"] = 1440, ["千针石林"] = 1441,
    ["石爪山脉"] = 1442, ["凄凉之地"] = 1443, ["菲拉斯"] = 1444, ["尘泥沼泽"] = 1445,
    ["塔纳利斯"] = 1446, ["艾萨拉"] = 1447, ["费伍德森林"] = 1448, ["安戈洛环形山"] = 1449,
    ["月光林地"] = 1450, ["希利苏斯"] = 1451, ["冬泉谷"] = 1452,
    ["暴风城"] = 1453, ["奥格瑞玛"] = 1454, ["铁炉堡"] = 1455, ["雷霆崖"] = 1456,
    ["达纳苏斯"] = 1457, ["幽暗城"] = 1458, ["奥特兰克山脉"] = 1416,
    -- WoW Forever 1.60.1 new outdoor zones (official UiMap DB2 IDs)
    ["海加尔山"] = 2482, ["泽风岛"] = 2521, ["河林"] = 2548, ["辛德拉"] = 2652,
}

local function DiscoverLiveZoneRects(viewMapID)
    if liveRectCache[viewMapID] then
        return liveRectCache[viewMapID]
    end
    local out = {}
    if not (C_Map and type(C_Map.GetMapChildrenInfo) == "function" and type(C_Map.GetMapRectOnMap) == "function") then
        return out
    end

    local function scanContinent(contMapID, contCode)
        -- 3 = Enum.UIMapType.Zone; pass allDescendants = true to include WoW Forever custom sub-continent zones
        local children = AC.SafeCall(C_Map.GetMapChildrenInfo, contMapID, 3, true)
        if type(children) ~= "table" then return end
        for _, child in ipairs(children) do
            local cid = child and child.mapID
            local cname = child and AC.SafeString(child.name, "")
            if cid and cid > 0 and cname ~= "" then
                local minX, maxX, minY, maxY = AC.SafeCall(C_Map.GetMapRectOnMap, cid, viewMapID)
                if type(minX) == "number" and type(maxX) == "number" and type(minY) == "number" and type(maxY) == "number"
                    and maxX > minX and maxY > minY and minX >= -0.05 and maxX <= 1.05 and minY >= -0.05 and maxY <= 1.05 then
                    local cx = math.max(0.03, math.min(0.97, (minX + maxX) * 0.5))
                    local cy = math.max(0.04, math.min(0.96, (minY + maxY) * 0.5))
                    local key = Atlas.ResolveCanonicalKey(cname) or cname
                    liveZoneMapIDs[key] = liveZoneMapIDs[key] or cid
                    liveZoneMapIDs[cname] = liveZoneMapIDs[cname] or cid
                    if not out[key] then
                        out[key] = {
                            x = cx, y = cy,
                            minX = math.max(0, minX), maxX = math.min(1, maxX),
                            minY = math.max(0, minY), maxY = math.min(1, maxY),
                            mapId = cid, cont = contCode, name = cname,
                        }
                    end
                    -- Also index directly by raw localized name & mapID
                    out[cname] = out[cname] or out[key]
                end
            end
        end
    end

    if viewMapID == Atlas.MAP_IDS.EK then
        scanContinent(Atlas.MAP_IDS.EK, "EK")
    elseif viewMapID == Atlas.MAP_IDS.KAL then
        scanContinent(Atlas.MAP_IDS.KAL, "KAL")
    else
        scanContinent(Atlas.MAP_IDS.EK, "EK")
        scanContinent(Atlas.MAP_IDS.KAL, "KAL")
    end

    -- Only freeze cache if live client actually returned zones
    if next(out) ~= nil then
        liveRectCache[viewMapID] = out
    end
    return out
end

function Atlas.ResolveZoneMapID(zoneKey, charKey)
    if not zoneKey or zoneKey == "" then return nil end
    local key = Atlas.ResolveCanonicalKey(zoneKey) or zoneKey
    if liveZoneMapIDs[key] then return liveZoneMapIDs[key] end
    if liveZoneMapIDs[zoneKey] then return liveZoneMapIDs[zoneKey] end
    if Atlas.CLASSIC_ZONE_MAP_IDS[key] then return Atlas.CLASSIC_ZONE_MAP_IDS[key] end
    -- Check recorded ForeverTaleDB mapIds (automatically covers WoW Forever's 4 custom zones too!)
    local db = (AC.Analytics and AC.Analytics.GetCharacterDB) and select(1, AC.Analytics.GetCharacterDB(charKey)) or AC.db
    if db then
        for _, dr in ipairs(db.deathRecords or {}) do
            if dr.mapId and dr.mapId > 0 and (Atlas.ResolveCanonicalKey(dr.zone) == key or dr.zone == zoneKey) then
                return dr.mapId
            end
        end
        for _, zs in ipairs(db.zoneSessions or {}) do
            if zs.mapId and zs.mapId > 0 and (Atlas.ResolveCanonicalKey(zs.zone) == key or zs.zone == zoneKey) then
                return zs.mapId
            end
        end
    end
    return nil
end

-- Aggregate all recorded deaths (zone totals, top deadly subzones & exact outdoor (x, y) coordinates)
function Atlas.BuildDeathReport(charKey)
    local db = (AC.Analytics and AC.Analytics.GetCharacterDB) and select(1, AC.Analytics.GetCharacterDB(charKey)) or AC.db
    local byZone = {}
    local totalDeaths, outdoorDeaths, instanceDeaths, coordDeaths = 0, 0, 0, 0

    for _, dr in ipairs((db and db.deathRecords) or {}) do
        local rawZone = dr.zone or ""
        if rawZone ~= "" then
            totalDeaths = totalDeaths + 1
            local key = Atlas.ResolveCanonicalKey(rawZone) or rawZone
            local z = byZone[key]
            if not z then
                z = {
                    key = key,
                    name = L[key] or rawZone,
                    total = 0,
                    outdoor = 0,
                    inst = 0,
                    withCoords = 0,
                    mapId = (dr.mapId and dr.mapId > 0) and dr.mapId or Atlas.ResolveZoneMapID(key, charKey),
                    subzones = {},
                    points = {},
                    records = {},
                }
                byZone[key] = z
            end
            z.total = z.total + 1
            if (not z.mapId or z.mapId == 0) and dr.mapId and dr.mapId > 0 then
                z.mapId = dr.mapId
            end
            local isInst = (dr.inInstance == true)
            if isInst then
                z.inst = z.inst + 1
                instanceDeaths = instanceDeaths + 1
            else
                z.outdoor = z.outdoor + 1
                outdoorDeaths = outdoorDeaths + 1
            end
            local sub = (type(dr.subzone) == "string" and dr.subzone ~= "") and dr.subzone or z.name
            z.subzones[sub] = (z.subzones[sub] or 0) + 1
            table.insert(z.records, {
                level = dr.level or 1,
                subzone = sub,
                diedAt = dr.diedAt or 0,
                x = dr.x,
                y = dr.y,
                inInstance = isInst,
            })
            if type(dr.x) == "number" and type(dr.y) == "number" and dr.x > 0 and dr.x <= 1 and dr.y > 0 and dr.y <= 1 then
                z.withCoords = z.withCoords + 1
                coordDeaths = coordDeaths + 1
                table.insert(z.points, {
                    x = dr.x,
                    y = dr.y,
                    level = dr.level or 1,
                    subzone = sub,
                    diedAt = dr.diedAt or 0,
                })
            end
        end
    end

    local topZones = {}
    for _, z in pairs(byZone) do
        local bestSub, bestCnt = "", 0
        for sName, cnt in pairs(z.subzones) do
            if cnt > bestCnt then
                bestSub, bestCnt = sName, cnt
            end
        end
        z.topSubzone = bestSub
        z.topSubzoneCount = bestCnt
        table.sort(z.records, function(a, b) return (a.diedAt or 0) > (b.diedAt or 0) end)
        table.insert(topZones, z)
    end
    table.sort(topZones, function(a, b)
        if a.total ~= b.total then return a.total > b.total end
        return a.key < b.key
    end)

    return {
        byZone = byZone,
        topZones = topZones,
        totalDeaths = totalDeaths,
        outdoorDeaths = outdoorDeaths,
        instanceDeaths = instanceDeaths,
        coordDeaths = coordDeaths,
    }
end

function Atlas.GetZoneDeaths(charKey, zoneKey)
    local rep = Atlas.BuildDeathReport(charKey)
    local key = Atlas.ResolveCanonicalKey(zoneKey or "") or zoneKey or ""
    return rep.byZone[key] or {
        key = key, name = L[key] or key, total = 0, outdoor = 0, inst = 0,
        withCoords = 0, mapId = Atlas.ResolveZoneMapID(key, charKey),
        subzones = {}, topSubzone = "", topSubzoneCount = 0, points = {}, records = {},
    }, rep
end

-- Query & cache Blizzard's exact geographic zone silhouette highlight for whole-zone heatmaps
function Atlas.GetZoneHighlight(viewMapID, cx, cy, minX, maxX, minY, maxY)
    if not viewMapID or not cx or not cy then return nil end
    if not (C_Map and type(C_Map.GetMapHighlightInfoAtPosition) == "function") then
        return nil
    end
    local cacheKey = string.format("%d:%.3f:%.3f", viewMapID, cx, cy)
    if highlightCache[cacheKey] ~= nil then
        return highlightCache[cacheKey] or nil
    end

    local w = (maxX and minX and maxX > minX) and (maxX - minX) or 0.08
    local h = (maxY and minY and maxY > minY) and (maxY - minY) or 0.09
    local probes = {
        { cx, cy },
        { cx, math.max(0.02, cy - h * 0.18) },
        { cx, math.min(0.98, cy + h * 0.18) },
        { math.max(0.02, cx - w * 0.18), cy },
        { math.min(0.98, cx + w * 0.18), cy },
    }
    for _, pr in ipairs(probes) do
        local ok, fileDataID, atlasID, texPctX, texPctY, texX, texY, offX, offY =
            pcall(C_Map.GetMapHighlightInfoAtPosition, viewMapID, pr[1], pr[2])
        if ok and AC.IsSafeValue(texX) and AC.IsSafeValue(texY) then
            local fid = AC.SafeNumber(fileDataID, 0)
            local aid = AC.SafeString(atlasID, "")
            local tw = AC.SafeNumber(texX, 0)
            local th = AC.SafeNumber(texY, 0)
            if (fid > 0 or aid ~= "") and tw > 0 and th > 0 then
                local info = {
                    fileDataID = fid,
                    atlasID = aid,
                    texPctX = AC.SafeNumber(texPctX, 1),
                    texPctY = AC.SafeNumber(texPctY, 1),
                    texX = tw,
                    texY = th,
                    offX = AC.SafeNumber(offX, 0),
                    offY = AC.SafeNumber(offY, 0),
                }
                if info.texPctX <= 0 then info.texPctX = 1 end
                if info.texPctY <= 0 then info.texPctY = 1 end
                highlightCache[cacheKey] = info
                return info
            end
        end
    end

    highlightCache[cacheKey] = false
    return nil
end

-- Render 100% authentic Blizzard in-game world/zone map tiles directly onto canvas (supports zoom layerW/layerH!)
function Atlas.RenderBlizzardMapTiles(canvas, viewMode, tilePool, fallbackTex, customMapID, explicitW, explicitH)
    tilePool = type(tilePool) == "table" and tilePool or {}
    -- Hide previous tiles
    for i = 1, #tilePool do
        if tilePool[i] then tilePool[i]:Hide() end
    end

    local uiMapID = (type(customMapID) == "number" and customMapID > 0 and customMapID)
        or (viewMode == "EK" and Atlas.MAP_IDS.EK)
        or (viewMode == "KAL" and Atlas.MAP_IDS.KAL)
        or Atlas.MAP_IDS.WORLD

    if C_Map and type(C_Map.GetMapArtLayers) == "function" and type(C_Map.GetMapArtLayerTextures) == "function" then
        local layers = AC.SafeCall(C_Map.GetMapArtLayers, uiMapID)
        local layer = type(layers) == "table" and layers[1] or nil
        local textures = layer and AC.SafeCall(C_Map.GetMapArtLayerTextures, uiMapID, 1) or nil
        if layer and type(textures) == "table" and #textures > 0 then
            local lw = AC.SafeNumber(layer.layerWidth, 1002)
            local lh = AC.SafeNumber(layer.layerHeight, 668)
            local tw = AC.SafeNumber(layer.tileWidth, 256)
            local th = AC.SafeNumber(layer.tileHeight, 256)
            if lw > 0 and lh > 0 and tw > 0 and th > 0 then
                local cols = math.ceil(lw / tw)
                local rows = math.ceil(lh / th)
                local cw = explicitW or canvas:GetWidth() or 578
                local ch = explicitH or canvas:GetHeight() or 384
                local sx = cw / lw
                local sy = ch / lh

                if fallbackTex then fallbackTex:Hide() end
                local idx = 0
                for row = 0, rows - 1 do
                    for col = 0, cols - 1 do
                        idx = idx + 1
                        local fileID = textures[idx]
                        if fileID then
                            local tex = tilePool[idx]
                            if not tex then
                                tex = canvas:CreateTexture(nil, "BACKGROUND")
                                tilePool[idx] = tex
                            end
                            tex:ClearAllPoints()
                            tex:SetTexture(fileID)
                            -- Subtle vintage parchment tint so Blizzard's official map blends into our dark-gold codex!
                            tex:SetVertexColor(0.88, 0.84, 0.76, 1.0)
                            local drawW = math.min(tw, lw - col * tw) * sx
                            local drawH = math.min(th, lh - row * th) * sy
                            tex:SetSize(drawW + 0.5, drawH + 0.5)
                            tex:SetPoint("TOPLEFT", canvas, "TOPLEFT", col * tw * sx, -row * th * sy)
                            -- Crop right/bottom transparent tile padding cleanly
                            local uMax = math.min(1, (lw - col * tw) / tw)
                            local vMax = math.min(1, (lh - row * th) / th)
                            tex:SetTexCoord(0, uMax, 0, vMax)
                            tex:Show()
                        end
                    end
                end
                return true, uiMapID
            end
        end
    end

    if fallbackTex then
        fallbackTex:Show()
    end
    return false, uiMapID
end

-- Build unified interactive map pins for viewMode ("EK" | "KAL" | "WORLD") & lensMode ("explore" | "footprint")
function Atlas.BuildPins(charKey, viewMode, lensMode)
    viewMode = viewMode or "EK"
    if viewMode == "all" then viewMode = "WORLD" end
    lensMode = lensMode or "explore"

    local uiMapID = (viewMode == "EK" and Atlas.MAP_IDS.EK)
        or (viewMode == "KAL" and Atlas.MAP_IDS.KAL)
        or Atlas.MAP_IDS.WORLD

    local liveRects = DiscoverLiveZoneRects(uiMapID)
    local hasLiveMap = (next(liveRects) ~= nil)

    local fp = (AC.Analytics and AC.Analytics.GetZonesAndFlights and AC.Analytics.GetZonesAndFlights(charKey)) or {}
    local hp = (AC.DeepData and AC.DeepData.GetHeritagePillars and AC.DeepData.GetHeritagePillars()) or {}

    local pinMap = {}

    local function resolveXY(rawName)
        local key = Atlas.ResolveCanonicalKey(rawName)
        if not key then return nil, nil, nil, nil end
        local lr = liveRects[rawName] or liveRects[key]
        if lr then
            return key, lr.x, lr.y, lr.cont, lr.name, lr.minX, lr.maxX, lr.minY, lr.maxY
        end
        local fb = Atlas.ZONE_COORDS[key]
        local rx = (viewMode == "WORLD") and 0.042 or 0.068
        local ry = (viewMode == "WORLD") and 0.052 or 0.082
        if fb and not hasLiveMap then
            return key, fb.x, fb.y, fb.c, L[key] or key,
                math.max(0.01, fb.x - rx), math.min(0.99, fb.x + rx),
                math.max(0.01, fb.y - ry), math.min(0.99, fb.y + ry)
        end
        -- When viewing single continent in live client, if a zone wasn't found on THIS continent, skip it
        if fb and viewMode == "WORLD" then
            return key, fb.x, fb.y, fb.c, L[key] or key,
                math.max(0.01, fb.x - rx), math.min(0.99, fb.x + rx),
                math.max(0.01, fb.y - ry), math.min(0.99, fb.y + ry)
        end
        return nil, nil, nil, nil
    end

    local function ensurePin(rawName)
        local key, x, y, cont, dispName, minX, maxX, minY, maxY = resolveXY(rawName)
        if not key or not x or not y then return nil end
        if viewMode == "EK" and cont ~= "EK" then return nil end
        if viewMode == "KAL" and cont ~= "KAL" then return nil end

        local p = pinMap[key]
        if not p then
            local meta = AC.Heritage and AC.Heritage.ZONE_META and AC.Heritage.ZONE_META[key]
            local fb = Atlas.ZONE_COORDS[key]
            p = {
                key = key,
                name = dispName or L[key] or key,
                x = x,
                y = y,
                minX = minX or math.max(0.01, x - 0.05),
                maxX = maxX or math.min(0.99, x + 0.05),
                minY = minY or math.max(0.01, y - 0.06),
                maxY = maxY or math.min(0.99, y + 0.06),
                cont = cont or (fb and fb.c) or "EK",
                mapId = Atlas.ResolveZoneMapID(key, charKey),
                isForever = (FOREVER_ZONE_KEYS[key] == true) or (fb and fb.forever == true) or false,
                isCapital = (fb and fb.capital == true) or false,
                minLv = meta and meta.min or 1,
                maxLv = meta and meta.max or 60,
                activeSeconds = 0,
                quests = 0,
                deaths = 0,
                topSubzone = "",
                topSubzoneCount = 0,
                coordDeathCount = 0,
                exploreCur = 0,
                exploreMax = 0,
                exploreDone = false,
                exploreMissing = 0,
                exploreId = nil,
            }
            pinMap[key] = p
        end
        return p
    end

    -- 1. Merge ALL 43 official zone exploration achievements
    for _, list in ipairs({ hp.ekZones or {}, hp.kalZones or {} }) do
        for _, ch in ipairs(list) do
            local zName = ch.zoneName or ch.name or ""
            local p = ensurePin(zName)
            if p then
                p.exploreId = ch.id
                p.exploreCur = ch.cur or 0
                p.exploreMax = ch.max or 0
                p.exploreDone = ch.completed == true
                p.exploreMissing = p.exploreDone and 0 or math.max(0, (p.exploreMax or 0) - (p.exploreCur or 0))
            end
        end
    end

    -- 2. Merge recorded ForeverTale zone footprint hours / quests / deaths
    for _, z in ipairs(fp.zones or {}) do
        local p = ensurePin(z.zone)
        if p then
            p.activeSeconds = p.activeSeconds + (z.activeSec or z.activeSeconds or 0)
            p.quests = p.quests + (z.quests or 0)
            p.deaths = math.max(p.deaths, z.deaths or 0)
        end
    end

    -- 2b. Merge complete Death Heatmap Report (historical + exact outdoor (x, y) coords!)
    local deathRep = Atlas.BuildDeathReport(charKey)
    for zKey, zd in pairs(deathRep.byZone or {}) do
        local p = ensurePin(zKey)
        if p then
            p.deaths = math.max(p.deaths or 0, zd.total or 0)
            p.topSubzone = zd.topSubzone or ""
            p.topSubzoneCount = zd.topSubzoneCount or 0
            p.coordDeathCount = zd.withCoords or 0
            if (not p.mapId or p.mapId == 0) and zd.mapId and zd.mapId > 0 then
                p.mapId = zd.mapId
            end
        end
    end

    -- 3. Always ensure WoW Forever's 4 exclusive zones appear on their matching continent
    for _, fz in ipairs({ "河林", "海加尔山", "辛德拉", "泽风岛" }) do
        ensurePin(fz)
    end

    local pins = {}
    local stats = {
        total = 0, done = 0, near = 0, visited = 0,
        totalQuests = 0, totalActiveSec = 0, maxHeat = 1,
        totalDeaths = 0, maxDeaths = 1, deadZones = 0, coordDeaths = deathRep.coordDeaths or 0,
        deathReport = deathRep,
    }
    for _, p in pairs(pinMap) do
        -- Only flag "near completion (1-3 left)" when player has genuinely explored >= 1 subzone in that zone
        local isNear = (not p.exploreDone) and ((p.exploreCur or 0) > 0) and (p.exploreMissing >= 1) and (p.exploreMissing <= 3) and (p.exploreMax > 0)
        local hasTime = (p.activeSeconds or 0) > 0 or (p.quests or 0) > 0
        local visited = hasTime or p.exploreDone or (p.exploreCur or 0) > 0 or (p.deaths or 0) > 0
        p.isNear = isNear
        p.hasTime = hasTime
        p.visited = visited
        p.heatScore = (p.quests or 0) * 600 + (p.activeSeconds or 0)

        if p.heatScore > stats.maxHeat then stats.maxHeat = p.heatScore end
        stats.totalQuests = stats.totalQuests + (p.quests or 0)
        stats.totalActiveSec = stats.totalActiveSec + (p.activeSeconds or 0)
        if (p.deaths or 0) > 0 then
            stats.totalDeaths = stats.totalDeaths + p.deaths
            stats.deadZones = stats.deadZones + 1
            if p.deaths > stats.maxDeaths then stats.maxDeaths = p.deaths end
        end

        if p.exploreMax > 0 then
            stats.total = stats.total + 1
            if p.exploreDone then stats.done = stats.done + 1 end
            if isNear then stats.near = stats.near + 1 end
        end
        if visited then stats.visited = stats.visited + 1 end

        if lensMode == "explore" then
            if p.exploreDone then p.state = "done"
            elseif isNear then p.state = "near"
            elseif p.isForever then p.state = "forever"
            elseif (p.exploreCur or 0) > 0 then p.state = "partial"
            else p.state = "unvisited" end
        elseif lensMode == "death" then
            if (p.deaths or 0) >= 3 then p.state = "death_hot"
            elseif (p.deaths or 0) >= 1 then p.state = "death_warm"
            elseif visited then p.state = "safe"
            else p.state = "unvisited" end
        else
            if hasTime then p.state = "visited"
            elseif p.isForever then p.state = "forever"
            elseif p.exploreDone then p.state = "done"
            else p.state = "unvisited" end
        end

        local keep = true
        if viewMode == "WORLD" then
            if lensMode == "footprint" then
                keep = hasTime or p.isForever or isNear
            elseif lensMode == "death" then
                keep = (p.deaths or 0) > 0 or hasTime
            end
        end
        if keep then
            table.insert(pins, p)
        end
    end

    -- Priority ordering for smart label placement & default selection
    table.sort(pins, function(a, b)
        if lensMode == "explore" then
            if a.isNear ~= b.isNear then return a.isNear end
            if a.exploreDone ~= b.exploreDone then return a.exploreDone end
            if a.activeSeconds ~= b.activeSeconds then return a.activeSeconds > b.activeSeconds end
        elseif lensMode == "death" then
            if (a.deaths or 0) ~= (b.deaths or 0) then return (a.deaths or 0) > (b.deaths or 0) end
            if a.activeSeconds ~= b.activeSeconds then return a.activeSeconds > b.activeSeconds end
        else
            if (a.heatScore or 0) ~= (b.heatScore or 0) then return (a.heatScore or 0) > (b.heatScore or 0) end
            if a.exploreDone ~= b.exploreDone then return a.exploreDone end
        end
        if a.isForever ~= b.isForever then return a.isForever end
        return a.key < b.key
    end)

    -- Real recorded flight arcs
    local arcs = {}
    local fl = AC.DeepData and AC.DeepData.GetFlightLog and AC.DeepData.GetFlightLog(charKey) or {}
    for _, r in ipairs(fl.routes or {}) do
        if #arcs >= 10 then break end
        local fromZ, toZ = (r.route or ""):match("^(.-)%s*%->%s*(.-)$")
        local fk, fx, fy, fc = resolveXY(fromZ or "")
        local tk, tx, ty, tc = resolveXY(toZ or "")
        if fk and tk and fk ~= tk and fx and tx then
            local okView = (viewMode == "WORLD") or (fc == viewMode and tc == viewMode)
            if okView then
                table.insert(arcs, {
                    fromKey = fk, toKey = tk,
                    x1 = fx, y1 = fy,
                    x2 = tx, y2 = ty,
                    count = r.count or 1,
                    sameCont = (fc == tc),
                })
            end
        end
    end

    return pins, arcs, stats, hasLiveMap
end

-- Detect player's live normalized (x, y) position on any uiMapID (World, Continent, or Zone), plus facing & current zone key
function Atlas.GetPlayerPositionOnMap(targetMapID)
    if not (C_Map and type(C_Map.GetBestMapForUnit) == "function") then
        return nil
    end
    local curMap = AC.SafeNumber(AC.SafeCall(C_Map.GetBestMapForUnit, "player"), 0)
    if curMap <= 0 then return nil end

    local curZoneName = ""
    if type(C_Map.GetMapInfo) == "function" then
        local info = AC.SafeCall(C_Map.GetMapInfo, curMap)
        if type(info) == "table" and type(info.name) == "string" then
            curZoneName = AC.SafeString(info.name, "")
        end
    end
    if curZoneName == "" and AC.GetPlayerMapInfo then
        local _, zName = AC.GetPlayerMapInfo()
        curZoneName = zName or ""
    end
    local curZoneKey = Atlas.ResolveCanonicalKey(curZoneName) or curZoneName
    local curCont = Atlas.GetPlayerContinent and Atlas.GetPlayerContinent() or "EK"

    local px, py = nil, nil
    if targetMapID and targetMapID > 0 and type(C_Map.GetPlayerMapPosition) == "function" then
        local pos = AC.SafeCall(C_Map.GetPlayerMapPosition, targetMapID, "player")
        if type(pos) == "table" and type(pos.GetXY) == "function" then
            local ok, x, y = pcall(pos.GetXY, pos)
            if ok and type(x) == "number" and type(y) == "number" and x > 0 and x < 1 and y > 0 and y < 1 then
                px, py = x, y
            end
        end
    end
    -- Fallback for Continent/World views when C_Map.GetPlayerMapPosition returns nil for parent maps
    if (not px or not py) and curMap > 0 and targetMapID and targetMapID > 0 and curMap ~= targetMapID
        and type(C_Map.GetPlayerMapPosition) == "function" and type(C_Map.GetMapRectOnMap) == "function" then
        local pos = AC.SafeCall(C_Map.GetPlayerMapPosition, curMap, "player")
        local minX, maxX, minY, maxY = AC.SafeCall(C_Map.GetMapRectOnMap, curMap, targetMapID)
        if type(pos) == "table" and type(pos.GetXY) == "function"
            and type(minX) == "number" and type(maxX) == "number" and type(minY) == "number" and type(maxY) == "number"
            and maxX > minX and maxY > minY then
            local ok, lx, ly = pcall(pos.GetXY, pos)
            if ok and type(lx) == "number" and type(ly) == "number" and (lx > 0 or ly > 0) then
                local gx = minX + lx * (maxX - minX)
                local gy = minY + ly * (maxY - minY)
                if gx > 0 and gx < 1 and gy > 0 and gy < 1 then
                    px, py = gx, gy
                end
            end
        end
    end

    local facing = (type(GetPlayerFacing) == "function") and AC.SafeNumber(AC.SafeCall(GetPlayerFacing), nil) or nil
    return {
        x = px,
        y = py,
        facing = facing,
        curMapId = curMap,
        curZoneKey = curZoneKey,
        curZoneName = curZoneName ~= "" and curZoneName or (L[curZoneKey] or curZoneKey),
        curCont = curCont,
    }
end

local CAPITAL_PARENT_FALLBACK = {
    ["暴风城"]   = { mapId = 1429, x = 0.29, y = 0.40 }, -- 艾尔文森林西北角
    ["铁炉堡"]   = { mapId = 1426, x = 0.54, y = 0.35 }, -- 丹莫罗北部
    ["奥格瑞玛"] = { mapId = 1411, x = 0.46, y = 0.11 }, -- 杜隆塔尔北部
    ["幽暗城"]   = { mapId = 1420, x = 0.62, y = 0.69 }, -- 提瑞斯法林地
    ["雷霆崖"]   = { mapId = 1412, x = 0.41, y = 0.25 }, -- 莫高雷北部
    ["达纳苏斯"] = { mapId = 1438, x = 0.29, y = 0.52 }, -- 泰达希尔西侧
}

function Atlas.GetZoneContinent(zoneName)
    local key = Atlas.ResolveCanonicalKey(zoneName or "")
    local zc = key and Atlas.ZONE_COORDS[key]
    return (zc and zc.c) or "EK"
end

-- Project any zone-local (xPct, yPct) [0..100] onto viewMode ("WORLD" | "EK" | "KAL") normalized [0..1] coordinates.
-- Uses live Blizzard C_Map.GetMapRectOnMap for pixel-perfect placement, with capital-city & ZONE_COORDS fallbacks.
function Atlas.ProjectPointToView(zoneMapId, xPct, yPct, viewMode, fallbackZoneKey)
    viewMode = viewMode or "WORLD"
    local targetMapID = (viewMode == "EK" and Atlas.MAP_IDS.EK)
        or (viewMode == "KAL" and Atlas.MAP_IDS.KAL)
        or Atlas.MAP_IDS.WORLD

    local canonKey = Atlas.ResolveCanonicalKey(fallbackZoneKey or "") or fallbackZoneKey or ""
    local cont = Atlas.GetZoneContinent(canonKey)
    local lx = math.max(0.0, math.min(1.0, (tonumber(xPct) or 50) / 100.0))
    local ly = math.max(0.0, math.min(1.0, (tonumber(yPct) or 50) / 100.0))

    local function TryRect(mid, nx, ny)
        if not mid or mid <= 0 or not (C_Map and type(C_Map.GetMapRectOnMap) == "function") then
            return nil, nil
        end
        local minX, maxX, minY, maxY = AC.SafeCall(C_Map.GetMapRectOnMap, mid, targetMapID)
        if type(minX) == "number" and type(maxX) == "number" and type(minY) == "number" and type(maxY) == "number"
            and maxX > minX and maxY > minY and minX >= -0.08 and maxX <= 1.08 and minY >= -0.08 and maxY <= 1.08 then
            local gx = math.max(0.02, math.min(0.98, minX + nx * (maxX - minX)))
            local gy = math.max(0.03, math.min(0.97, minY + ny * (maxY - minY)))
            return gx, gy
        end
        return nil, nil
    end

    -- 1. Prefer official 1.60.1 zone mapId (handles Riverglades 2548 & Mount Hyjal 2482 cleanly!)
    local preferredId = (canonKey ~= "" and Atlas.CLASSIC_ZONE_MAP_IDS and Atlas.CLASSIC_ZONE_MAP_IDS[canonKey]) or nil
    local px, py
    if preferredId and preferredId > 0 then
        px, py = TryRect(preferredId, lx, ly)
    end
    if (not px or not py) and zoneMapId and zoneMapId > 0 and zoneMapId ~= preferredId then
        px, py = TryRect(zoneMapId, lx, ly)
    end

    -- 2. Capital-city parent zone projection (e.g. Stockade in Stormwind, RFC in Orgrimmar, Hall of Thanes in Ironforge)
    if (not px or not py) and CAPITAL_PARENT_FALLBACK[canonKey] then
        local cap = CAPITAL_PARENT_FALLBACK[canonKey]
        px, py = TryRect(cap.mapId, cap.x, cap.y)
    end

    -- 3. Live discovered zone rects cache
    if (not px or not py) and canonKey ~= "" then
        local liveRects = DiscoverLiveZoneRects(targetMapID)
        local lr = liveRects and liveRects[canonKey]
        if lr and lr.maxX and lr.minX and lr.maxX > lr.minX and lr.maxY > lr.minY then
            px = math.max(0.02, math.min(0.98, lr.minX + lx * (lr.maxX - lr.minX)))
            py = math.max(0.03, math.min(0.97, lr.minY + ly * (lr.maxY - lr.minY)))
        end
    end

    -- 4. Static ZONE_COORDS fallback (remap WORLD -> single continent cleanly if needed)
    if not px or not py then
        local zc = Atlas.ZONE_COORDS[canonKey]
        if zc then
            if viewMode == "EK" then
                px = math.max(0.06, math.min(0.94, ((zc.x - 0.62) / 0.28) * 0.56 + 0.22))
                py = math.max(0.06, math.min(0.94, zc.y))
            elseif viewMode == "KAL" then
                px = math.max(0.06, math.min(0.94, ((zc.x - 0.10) / 0.30) * 0.56 + 0.22))
                py = math.max(0.06, math.min(0.94, zc.y))
            else
                px, py = zc.x, zc.y
            end
        else
            px, py = 0.50, 0.50
        end
    end

    return px, py, cont
end

-- Build complete sub-zone exploration dossier for a single zone (both missing AND explored, with exact 1.60.1 DB2 coordinates!)
function Atlas.GetZoneSubzones(zoneKey, mapId, exploreId, charKey)
    local key = Atlas.ResolveCanonicalKey(zoneKey or "") or zoneKey or ""
    local mid = (type(mapId) == "number" and mapId > 0 and mapId) or Atlas.ResolveZoneMapID(key, charKey) or 0
    local aid = exploreId
    if (not aid or aid <= 0) and AC.DeepData and AC.DeepData.GetHeritagePillars then
        local hp = AC.DeepData.GetHeritagePillars() or {}
        for _, list in ipairs({ hp.ekZones or {}, hp.kalZones or {} }) do
            for _, ch in ipairs(list) do
                if Atlas.ResolveCanonicalKey(ch.zoneName or ch.name or "") == key then
                    aid = ch.id
                    break
                end
            end
            if aid and aid > 0 then break end
        end
    end

    local playerPos = (mid > 0) and Atlas.GetPlayerPositionOnMap(mid) or nil
    local onSameMap = (playerPos ~= nil and playerPos.curMapId == mid and playerPos.x ~= nil and playerPos.y ~= nil)

    local missing, done = {}, {}
    local nav = AC.Navigator
    if aid and aid > 0 and type(GetAchievementNumCriteria) == "function" and type(GetAchievementCriteriaInfo) == "function" then
        local num = AC.SafeNumber(AC.SafeCall(GetAchievementNumCriteria, aid), 0)
        local missIdx = 0
        for ci = 1, num do
            local cName, _, completed = AC.SafeCall(GetAchievementCriteriaInfo, aid, ci)
            if type(cName) == "string" and cName ~= "" then
                local isDone = (completed == true)
                if not isDone then missIdx = missIdx + 1 end
                local rMid, rx, ry, prec = mid, nil, nil, "none"
                if nav and type(nav.ResolveExploreCoord) == "function" and mid > 0 then
                    rMid, rx, ry, prec = nav.ResolveExploreCoord(key, cName, mid, isDone and ci or missIdx)
                end
                local distPct = nil
                if onSameMap and rx and ry then
                    local dx = (rx / 100) - playerPos.x
                    local dy = (ry / 100) - playerPos.y
                    distPct = math.sqrt(dx * dx + dy * dy) * 100
                end
                local entry = {
                    name = cName,
                    completed = isDone,
                    mapId = rMid or mid,
                    x = rx,       -- 0..100
                    y = ry,       -- 0..100
                    precision = prec or "none",
                    distPct = distPct,
                    approxYards = distPct and math.floor(distPct * 35 + 0.5) or nil,
                    achId = aid,
                    zoneKey = key,
                }
                if isDone then
                    table.insert(done, entry)
                else
                    table.insert(missing, entry)
                end
            end
        end
    end

    if onSameMap then
        table.sort(missing, function(a, b)
            return (a.distPct or 999) < (b.distPct or 999)
        end)
    end

    return {
        zoneKey = key,
        mapId = mid,
        exploreId = aid,
        missing = missing,
        done = done,
        cur = #done,
        total = #done + #missing,
        completed = (#done + #missing) > 0 and (#missing == 0),
        playerPos = onSameMap and playerPos or nil,
    }
end

-- Greedy nearest-neighbor route order for single-zone exploration sweep preview
function Atlas.BuildOptimalExploreOrder(missingList, startX, startY)
    if type(missingList) ~= "table" or #missingList == 0 then return {} end
    local pool = {}
    for _, item in ipairs(missingList) do
        if type(item.x) == "number" and type(item.y) == "number" then
            table.insert(pool, item)
        end
    end
    if #pool <= 1 then return pool end

    local ordered = {}
    local used = {}
    local cx, cy = startX, startY
    if not (cx and cy) then
        -- Start from westernmost/northernmost point for a natural cartographic sweep
        local firstIdx, bestScore = 1, 999999
        for i, p in ipairs(pool) do
            local sc = p.x + p.y * 0.7
            if sc < bestScore then bestScore, firstIdx = sc, i end
        end
        used[firstIdx] = true
        table.insert(ordered, pool[firstIdx])
        cx, cy = pool[firstIdx].x, pool[firstIdx].y
    end

    while #ordered < #pool do
        local bestIdx, bestD = nil, 999999
        for i, p in ipairs(pool) do
            if not used[i] then
                local dx, dy = p.x - cx, p.y - cy
                local d = dx * dx + dy * dy
                if d < bestD then bestD, bestIdx = d, i end
            end
        end
        if not bestIdx then break end
        used[bestIdx] = true
        table.insert(ordered, pool[bestIdx])
        cx, cy = pool[bestIdx].x, pool[bestIdx].y
    end
    return ordered
end

-- Draw smooth curved quadratic Bezier dotted flight arc (TOPLEFT coordinate space matching Blizzard C_Map!)
function Atlas.DrawFlightArcTopLeft(parent, dotPool, poolOffset, x1, y1, x2, y2, r, g, b, a, steps, dotSize)
    steps = steps or 14
    dotSize = dotSize or 4
    local mx = (x1 + x2) * 0.5
    local my = (y1 + y2) * 0.5
    local dx, dy = x2 - x1, y2 - y1
    local dist = math.sqrt(dx * dx + dy * dy)
    local lift = math.min(42, math.max(12, dist * 0.22))
    local cx = mx - (dy / math.max(1, dist)) * (lift * 0.25)
    local cy = my - lift

    local used = poolOffset
    for i = 1, steps - 1 do
        local t = i / steps
        local inv = 1 - t
        local px = inv * inv * x1 + 2 * inv * t * cx + t * t * x2
        local py = inv * inv * y1 + 2 * inv * t * cy + t * t * y2

        used = used + 1
        local dot = dotPool[used]
        if not dot then
            dot = parent:CreateTexture(nil, "ARTWORK")
            dot:SetTexture(Atlas.DOT_TEXTURE)
            dotPool[used] = dot
        end
        dot:ClearAllPoints()
        local sz = (i == steps - 1) and (dotSize + 1.5) or dotSize
        dot:SetSize(sz, sz)
        dot:SetPoint("CENTER", parent, "TOPLEFT", px, -py)
        if type(dot.SetBlendMode) == "function" then dot:SetBlendMode("ADD") end
        dot:SetVertexColor(r, g, b, a)
        dot:Show()
    end
    return used
end

-- Draw clean evenly-spaced dotted line between two map pixels (for optimal exploration route preview!)
function Atlas.DrawDottedLineTopLeft(parent, dotPool, poolOffset, x1, y1, x2, y2, r, g, b, a, spacing, dotSize)
    spacing = spacing or 11
    dotSize = dotSize or 3.5
    local dx, dy = x2 - x1, y2 - y1
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist < spacing * 1.4 then return poolOffset end
    local steps = math.min(28, math.max(2, math.floor(dist / spacing)))
    local used = poolOffset
    for i = 1, steps - 1 do
        local t = i / steps
        local px = x1 + dx * t
        local py = y1 + dy * t
        used = used + 1
        local dot = dotPool[used]
        if not dot then
            dot = parent:CreateTexture(nil, "ARTWORK")
            dot:SetTexture(Atlas.DOT_TEXTURE)
            dotPool[used] = dot
        end
        dot:ClearAllPoints()
        dot:SetSize(dotSize, dotSize)
        dot:SetPoint("CENTER", parent, "TOPLEFT", px, -py)
        if type(dot.SetBlendMode) == "function" then dot:SetBlendMode("ADD") end
        dot:SetVertexColor(r, g, b, a)
        dot:Show()
    end
    return used
end
