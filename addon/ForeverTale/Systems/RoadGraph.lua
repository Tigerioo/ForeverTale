-- ForeverTale: Lightweight Azeroth Road Topology & A* Shortest-Path Engine (v1.6.2)
-- 100% original MIT code & road-network data. Zero external dependencies, zero idle CPU.
-- Converts zone map coordinates to real Blizzard continental world yards via C_Map.GetWorldPosFromMapPos
-- (with accurate Classic continent bounding-box fallback for headless verification).

local _, AC = ...

local RoadGraph = {}
AC.RoadGraph = RoadGraph

local sqrt, abs, huge = math.sqrt, math.abs, math.huge

-- ============================================================================
-- 1. Exact Blizzard 1.60.1.70450 UiMapAssignment World-Yard Bounds
--    (Fallback when C_Map world APIs are absent; live game calls C_Map directly)
--    Blizzard world axes: wx increases North (top > bottom), wy increases West (left > right).
-- ============================================================================
local FALLBACK_ZONE_BOUNDS = {
    -- Eastern Kingdoms (instance 0)
    [1415] = { inst = 0, top =  7466.6, bottom = -16000.0, left =  16000.0, right = -19199.9 }, -- Continent EK
    [1420] = { inst = 0, top =  3837.5, bottom =    825.0, left =   3033.3, right =  -1485.4 }, -- Tirisfal Glades
    [1458] = { inst = 0, top =  1877.9, bottom =   1237.8, left =    873.2, right =    -86.2 }, -- Undercity
    [1422] = { inst = 0, top =  3366.7, bottom =    500.0, left =    416.7, right =  -3883.3 }, -- Western Plaguelands
    [1423] = { inst = 0, top =  3691.7, bottom =    825.0, left =  -2256.2, right =  -6558.3 }, -- Eastern Plaguelands (1.60.1)
    [1421] = { inst = 0, top =  1666.7, bottom =  -1133.3, left =   3450.0, right =   -750.0 }, -- Silverpine Forest
    [1416] = { inst = 0, top =  1500.0, bottom =   -366.7, left =    783.3, right =  -2016.7 }, -- Alterac Mountains
    [1424] = { inst = 0, top =   400.0, bottom =  -1733.3, left =   1066.7, right =  -2133.3 }, -- Hillsbrad Foothills
    [1425] = { inst = 0, top =  1466.7, bottom =  -1100.0, left =  -1575.0, right =  -5425.0 }, -- The Hinterlands
    [1417] = { inst = 0, top =  -133.3, bottom =  -2533.3, left =   -866.7, right =  -4466.7 }, -- Arathi Highlands
    [1437] = { inst = 0, top = -2147.9, bottom =  -4904.2, left =   -389.6, right =  -4525.0 }, -- Wetlands
    [1426] = { inst = 0, top = -3877.1, bottom =  -7160.4, left =   1802.1, right =  -3122.9 }, -- Dun Morogh
    [1455] = { inst = 0, top = -4569.2, bottom =  -5096.8, left =   -713.6, right =  -1504.2 }, -- Ironforge
    [1432] = { inst = 0, top = -4487.5, bottom =  -6327.1, left =  -1993.7, right =  -4752.1 }, -- Loch Modan
    [1427] = { inst = 0, top = -6100.0, bottom =  -7587.5, left =   -322.9, right =  -2554.2 }, -- Searing Gorge
    [1418] = { inst = 0, top = -5889.6, bottom =  -7547.9, left =  -2079.2, right =  -4566.7 }, -- Badlands
    [1428] = { inst = 0, top = -7031.2, bottom =  -8983.3, left =   -266.7, right =  -3195.8 }, -- Burning Steppes
    [1429] = { inst = 0, top = -7939.6, bottom = -10254.2, left =   1535.4, right =  -1935.4 }, -- Elwynn Forest
    [1453] = { inst = 0, top = -7995.8, bottom =  -9154.2, left =   1722.9, right =    -14.6 }, -- Stormwind City (1.60.1)
    [1433] = { inst = 0, top = -8575.0, bottom = -10022.9, left =  -1681.2, right =  -3852.1 }, -- Redridge Mountains (1.60.1)
    [1436] = { inst = 0, top = -9400.0, bottom = -11733.3, left =   3016.7, right =   -483.3 }, -- Westfall
    [1431] = { inst = 0, top = -9716.7, bottom = -11516.7, left =    833.3, right =  -1866.7 }, -- Duskwood
    [1430] = { inst = 0, top = -9866.7, bottom = -11533.3, left =   -833.3, right =  -3333.3 }, -- Deadwind Pass
    [1435] = { inst = 0, top = -9620.8, bottom = -11150.0, left =  -2222.9, right =  -4516.7 }, -- Swamp of Sorrows
    [1419] = { inst = 0, top = -10566.7, bottom = -12800.0, left = -1241.7, right =  -4591.7 }, -- Blasted Lands
    [1434] = { inst = 0, top = -11168.8, bottom = -15422.9, left =  2220.8, right =  -4160.4 }, -- Stranglethorn Vale
    [2548] = { inst = 0, top = -6466.7, bottom =  -9700.0, left =  -1891.7, right =  -6741.7 }, -- Riverglades (1.60.1)

    -- Kalimdor (instance 1)
    [1414] = { inst = 1, top = 12799.9, bottom = -11733.3, left =  17066.6, right = -19733.2 }, -- Continent KAL
    [1438] = { inst = 1, top = 11831.2, bottom =   8437.5, left =   3814.6, right =  -1277.1 }, -- Teldrassil
    [1457] = { inst = 1, top = 10238.3, bottom =   9532.6, left =   2938.4, right =   1880.0 }, -- Darnassus
    [1439] = { inst = 1, top =  8333.3, bottom =   3966.7, left =   2941.7, right =  -3608.3 }, -- Darkshore
    [1450] = { inst = 1, top =  8491.7, bottom =   6952.1, left =  -1381.2, right =  -3689.6 }, -- Moonglade
    [1448] = { inst = 1, top =  7133.3, bottom =   3300.0, left =   1641.7, right =  -4108.3 }, -- Felwood
    [1452] = { inst = 1, top =  8533.3, bottom =   3800.0, left =   -316.7, right =  -7416.7 }, -- Winterspring
    [2482] = { inst = 1, top =  6304.2, bottom =   3989.6, left =   -922.9, right =  -4395.8 }, -- Mount Hyjal (1.60.1)
    [1440] = { inst = 1, top =  4672.9, bottom =    829.2, left =   1700.0, right =  -4066.7 }, -- Ashenvale
    [1447] = { inst = 1, top =  5341.7, bottom =   1960.4, left =  -3277.1, right =  -8347.9 }, -- Azshara
    [1442] = { inst = 1, top =  2916.7, bottom =   -339.6, left =   3245.8, right =  -1637.5 }, -- Stonetalon Mountains
    [1411] = { inst = 1, top =  1808.3, bottom =  -1716.7, left =  -1962.5, right =  -7250.0 }, -- Durotar
    [1454] = { inst = 1, top =  2273.9, bottom =   1338.5, left =  -3680.6, right =  -5083.2 }, -- Orgrimmar
    [1413] = { inst = 1, top =  1612.5, bottom =  -5143.8, left =   2622.9, right =  -7510.4 }, -- The Barrens
    [1412] = { inst = 1, top =   266.7, bottom =  -3835.4, left =   2479.2, right =  -3675.0 }, -- Mulgore (1.60.1)
    [1456] = { inst = 1, top =  -850.0, bottom =  -1545.8, left =    516.7, right =   -527.1 }, -- Thunder Bluff
    [1443] = { inst = 1, top =   452.1, bottom =  -2545.8, left =   4233.3, right =   -262.5 }, -- Desolace
    [1445] = { inst = 1, top = -2033.3, bottom =  -5533.3, left =   -975.0, right =  -6225.0 }, -- Dustwallow Marsh
    [1444] = { inst = 1, top = -2366.7, bottom =  -7000.0, left =   5441.7, right =  -1508.3 }, -- Feralas
    [2652] = { inst = 1, top = -1900.0, bottom =  -3266.7, left =   2025.0, right =    -25.0 }, -- Shen'dralas (1.60.1)
    [1441] = { inst = 1, top = -3966.7, bottom =  -6900.0, left =   -433.3, right =  -4833.3 }, -- Thousand Needles
    [1446] = { inst = 1, top = -5875.0, bottom = -10475.0, left =   -218.7, right =  -7118.7 }, -- Tanaris
    [1449] = { inst = 1, top = -5966.7, bottom =  -8433.3, left =    533.3, right =  -3166.7 }, -- Un'Goro Crater
    [1451] = { inst = 1, top = -5958.3, bottom =  -8281.2, left =   2537.5, right =   -945.8 }, -- Silithus
    [2521] = { inst = 2991, top = 4956.2, bottom = 1247.9, left =   4231.2, right =  -1331.2 }, -- Zephras Isle (1.60.1)
}

-- Reusable scratch Vector2D to keep zero GC allocations during projection
local scratchVec = nil
local function GetScratchVec(x, y)
    if type(CreateVector2D) == "function" then
        if not scratchVec then
            local ok, v = pcall(CreateVector2D, x, y)
            if ok and v then scratchVec = v end
        end
        if scratchVec then
            if type(scratchVec.SetXY) == "function" then
                scratchVec:SetXY(x, y)
            else
                scratchVec.x = x
                scratchVec.y = y
            end
            return scratchVec
        end
    end
    return { x = x, y = y }
end

-- Convert (mapId, xPct 0..100, yPct 0..100) -> (continentInst, wx, wy)
function RoadGraph.MapToWorld(mapId, xPct, yPct)
    local mid = tonumber(mapId)
    if not mid or mid <= 0 then return nil, nil, nil end
    local xf = (tonumber(xPct) or 50) / 100
    local yf = (tonumber(yPct) or 50) / 100
    if C_Map and type(C_Map.GetWorldPosFromMapPos) == "function" and type(CreateVector2D) == "function" then
        local ok, inst, wp = pcall(C_Map.GetWorldPosFromMapPos, mid, GetScratchVec(xf, yf))
        if ok and type(inst) == "number" and type(wp) == "table" and type(wp.x) == "number" and type(wp.y) == "number" then
            return inst, wp.x, wp.y
        end
    end
    local b = FALLBACK_ZONE_BOUNDS[mid]
    if b then
        local wx = b.top + (b.bottom - b.top) * yf
        local wy = b.left + (b.right - b.left) * xf
        return b.inst, wx, wy
    end
    return nil, nil, nil
end

-- Project continental world yards (inst, wx, wy) -> normalized (nx, ny) on viewMapId
function RoadGraph.WorldToMap(inst, wx, wy, viewMapId)
    local mid = tonumber(viewMapId)
    if not inst or not wx or not wy or not mid or mid <= 0 then return nil, nil end
    if C_Map and type(C_Map.GetMapPosFromWorldPos) == "function" and type(CreateVector2D) == "function" then
        local ok, _, mp = pcall(C_Map.GetMapPosFromWorldPos, inst, GetScratchVec(wx, wy), mid)
        if ok and type(mp) == "table" then
            local nx, ny
            if type(mp.GetXY) == "function" then
                local okXY, px, py = pcall(mp.GetXY, mp)
                if okXY then nx, ny = px, py end
            else
                nx, ny = mp.x, mp.y
            end
            if type(nx) == "number" and type(ny) == "number" and nx == nx and ny == ny then
                return nx, ny
            end
        end
    end
    local b = FALLBACK_ZONE_BOUNDS[mid]
    if b and b.inst == inst then
        local spanX = b.right - b.left
        local spanY = b.bottom - b.top
        if abs(spanX) > 1 and abs(spanY) > 1 then
            return (wy - b.left) / spanX, (wx - b.top) / spanY
        end
    end
    return nil, nil
end

-- ============================================================================
-- 2. Original Azeroth Main Road, Bridge, Tunnel & Mountain Pass Topology
--    Node format: { id, mapId, x, y, name, chokepoint? }
-- ============================================================================
local RAW_NODES = {
    -- ==================== EASTERN KINGDOMS (inst = 0) ====================
    -- Stormwind & Elwynn Forest (1453 / 1429)
    { "ek_sw_trade",       1453, 62.0, 72.0, "暴风城贸易区" },
    { "ek_sw_valley",      1453, 68.5, 84.0, "暴风城英雄谷", true },
    { "ek_sw_gate",        1429, 32.0, 49.5, "暴风城大门", true },
    { "ek_elwynn_nw",      1429, 34.5, 56.8, "艾尔文北道" },
    { "ek_goldshire",      1429, 42.1, 65.8, "闪金镇路口" },
    { "ek_northshire_jct", 1429, 48.2, 55.0, "北郡岔口" },
    { "ek_northshire",     1429, 48.8, 42.5, "北郡修道院" },
    { "ek_elwynn_w_fork",  1429, 25.0, 69.5, "艾尔文西道" },
    { "ek_elwynn_wf_br",   1429, 23.0, 79.0, "西部荒野渡桥", true },
    { "ek_elwynn_crystal", 1429, 53.5, 68.0, "水晶湖大道" },
    { "ek_elwynn_tower",   1429, 64.5, 69.5, "阿祖拉路口" },
    { "ek_elwynn_s_br",    1429, 62.8, 86.5, "暮色森林渡桥", true },
    { "ek_elwynn_east",    1429, 82.0, 66.5, "东谷伐木场" },
    { "ek_elwynn_rr_bdr",  1429, 93.0, 72.0, "艾尔文东界" },

    -- Westfall (1436)
    { "ek_wf_bridge",      1436, 60.5, 19.0, "西部荒野北桥", true },
    { "ek_wf_saldean",     1436, 56.5, 31.5, "萨丁农场路口" },
    { "ek_wf_sentinel",    1436, 55.8, 48.5, "哨兵岭" },
    { "ek_wf_w_road",      1436, 44.5, 51.0, "西部荒野西道" },
    { "ek_wf_moonbrook",   1436, 44.0, 65.5, "月溪镇" },
    { "ek_wf_lighthouse",  1436, 33.5, 82.0, "灯塔小径" },
    { "ek_wf_dagger",      1436, 48.0, 75.0, "匕首岭路口" },
    { "ek_wf_dw_bdr",      1436, 65.5, 60.5, "西荒东界" },

    -- Duskwood (1431)
    { "ek_dw_w_bdr",       1431,  8.5, 56.0, "暮色西界" },
    { "ek_dw_raven",       1431, 20.5, 55.5, "乌鸦岭路口" },
    { "ek_dw_cem",         1431, 21.0, 44.5, "乌鸦岭墓地" },
    { "ek_dw_mid_w",       1431, 34.5, 52.0, "暮色西大道" },
    { "ek_dw_xr",          1431, 44.8, 56.5, "暮色十字路口" },
    { "ek_dw_n_br",        1431, 46.5, 22.0, "暮色北桥", true },
    { "ek_dw_s_bdr",       1431, 44.8, 86.5, "荆棘谷北口", true },
    { "ek_dw_dark_w",      1431, 61.5, 49.5, "夜色西道" },
    { "ek_dw_darkshire",   1431, 74.2, 46.2, "夜色镇" },
    { "ek_dw_e_fork",      1431, 84.0, 47.0, "夜色东岔口" },
    { "ek_dw_rr_n",        1431, 84.5, 23.0, "赤脊南道" },

    -- Redridge Mountains (1433)
    { "ek_rr_three",       1433, 15.8, 62.5, "三岔路口" },
    { "ek_rr_lakeshire",   1433, 28.0, 46.5, "湖畔镇石桥", true },
    { "ek_rr_n_pass",      1433, 30.8, 25.0, "赤脊北谷道" },
    { "ek_rr_bs_gate",     1433, 33.5, 11.0, "燃烧平原山口", true },
    { "ek_rr_e_lake",      1433, 47.5, 53.0, "止水湖大道" },
    { "ek_rr_stonewatch",  1433, 62.0, 54.0, "石堡路口" },
    { "ek_rr_galardell",   1433, 74.5, 68.0, "加拉德尔道" },

    -- Stranglethorn Vale (1434)
    { "ek_stv_rebel",      1434, 38.0,  4.5, "反抗军营地", true },
    { "ek_stv_nesing",     1434, 35.8, 11.5, "奈辛瓦里营地" },
    { "ek_stv_kurzen",     1434, 42.8, 10.5, "库尔森营地" },
    { "ek_stv_zg_fork",    1434, 44.0, 19.5, "祖尔格拉布岔口" },
    { "ek_stv_zg",         1434, 52.5, 18.0, "祖尔格拉布正门" },
    { "ek_stv_n_road",     1434, 38.5, 22.5, "荆棘谷北大道" },
    { "ek_stv_gg_jct",     1434, 37.5, 31.5, "格罗姆高路口" },
    { "ek_stv_gromgol",    1434, 32.2, 29.2, "格罗姆高营地" },
    { "ek_stv_mid",        1434, 37.0, 41.5, "风险投资公司道" },
    { "ek_stv_arena",      1434, 32.5, 48.0, "古拉巴什竞技场" },
    { "ek_stv_s_mid",      1434, 33.5, 59.5, "荆棘谷南大道" },
    { "ek_stv_mistvale",   1434, 31.0, 69.0, "雾谷大道" },
    { "ek_stv_bb_tun",     1434, 28.5, 73.5, "藏宝海湾隧道", true },
    { "ek_stv_bb",         1434, 27.2, 77.2, "藏宝海湾" },

    -- Deadwind Pass (1430), Swamp of Sorrows (1435), Blasted Lands (1419)
    { "ek_dwp_w",          1430, 18.0, 45.0, "逆风西口", true },
    { "ek_dwp_mid",        1430, 39.5, 50.5, "逆风小径" },
    { "ek_dwp_kara",       1430, 46.5, 74.0, "卡拉赞大道" },
    { "ek_dwp_e",          1430, 62.0, 43.0, "逆风东口", true },
    { "ek_sos_w",          1435, 12.0, 50.0, "悲伤沼泽西口" },
    { "ek_sos_spear",      1435, 27.5, 53.5, "断矛路口" },
    { "ek_sos_stonard",    1435, 45.8, 54.8, "斯通纳德" },
    { "ek_sos_s_bdr",      1435, 35.0, 82.0, "诅咒之地山口", true },
    { "ek_sos_temple",     1435, 68.5, 53.0, "泪水之池大道" },
    { "ek_sos_coast",      1435, 84.5, 52.0, "芦苇海滩道" },
    { "ek_bl_n_bdr",       1419, 51.5, 11.5, "诅咒之地北口", true },
    { "ek_bl_nether",      1419, 64.5, 19.5, "守望堡" },
    { "ek_bl_mid",         1419, 53.5, 31.5, "诅咒大道" },
    { "ek_bl_portal",      1419, 58.0, 52.5, "黑暗之门" },

    -- Burning Steppes (1428), Searing Gorge (1427), Badlands (1418)
    { "ek_bs_rr_pass",     1428, 79.0, 83.0, "赤脊北山口", true },
    { "ek_bs_morgan",      1428, 83.5, 67.5, "摩根的岗哨" },
    { "ek_bs_mid",         1428, 63.0, 51.0, "燃烧平原大道" },
    { "ek_bs_flame",       1428, 65.0, 26.0, "烈焰峰" },
    { "ek_bs_brm_s",       1428, 30.5, 38.5, "黑石山南口", true },
    { "ek_sg_brm_n",       1427, 35.0, 83.5, "黑石山北口", true },
    { "ek_sg_caul_w",      1427, 30.0, 54.0, "大熔炉西道" },
    { "ek_sg_thorium",     1427, 38.0, 29.0, "瑟银哨塔" },
    { "ek_sg_east",        1427, 68.5, 54.0, "灼热东山口", true },
    { "ek_sg_lm_gate",     1427, 50.0, 12.5, "石坝铁门", true },
    { "ek_bad_kargath",    1418,  6.0, 46.5, "卡加斯", true },
    { "ek_bad_mid_w",      1418, 25.5, 45.0, "荒芜西大道" },
    { "ek_bad_mid",        1418, 45.0, 38.0, "荒芜中大道" },
    { "ek_bad_uldaman",    1418, 43.0, 13.5, "奥达曼大门" },
    { "ek_bad_lm_pass",    1418, 52.5, 11.5, "洛克莫丹山口", true },
    { "ek_bad_east",       1418, 68.0, 45.0, "莱瑟罗峡谷道" },

    -- Dun Morogh (1426), Ironforge (1455), Loch Modan (1432)
    { "ek_if_commons",     1455, 29.0, 72.0, "铁炉堡平民区" },
    { "ek_if_gate_in",     1455, 17.5, 84.0, "铁炉堡城门", true },
    { "ek_dm_if_gate",     1426, 53.5, 35.5, "铁炉堡大门", true },
    { "ek_dm_kharanos",    1426, 46.8, 52.2, "卡拉诺斯" },
    { "ek_dm_coldridge",   1426, 34.5, 65.0, "寒脊隧道", true },
    { "ek_dm_anvilmar",    1426, 29.5, 71.0, "安威玛尔" },
    { "ek_dm_brewnall",    1426, 34.0, 51.0, "烈酒村路口" },
    { "ek_dm_gnomer",      1426, 24.5, 39.5, "诺莫瑞根" },
    { "ek_dm_amber",       1426, 62.5, 50.0, "冻土农场道" },
    { "ek_dm_golbolar",    1426, 69.0, 55.5, "古博拉采掘场" },
    { "ek_dm_ngate",       1426, 82.5, 39.5, "北门哨岗隧道", true },
    { "ek_dm_sgate",       1426, 85.0, 50.5, "南门哨岗隧道", true },
    { "ek_lm_valley",      1432, 21.5, 75.5, "国王谷隧道", true },
    { "ek_lm_ngate",       1432, 21.5, 19.0, "洛克北门", true },
    { "ek_lm_thelsamar",   1432, 34.8, 48.5, "塞尔萨玛" },
    { "ek_lm_dam_road",    1432, 34.5, 25.0, "巨石水坝路口" },
    { "ek_lm_algaz",       1432, 25.5, 11.0, "丹奥加兹隧道", true },
    { "ek_lm_dam",         1432, 47.0, 14.0, "巨石水坝" },
    { "ek_lm_s_bdr",       1432, 47.0, 86.0, "荒芜山口", true },
    { "ek_lm_excav",       1432, 65.5, 63.0, "铁环挖掘场" },
    { "ek_lm_farstrider",  1432, 81.5, 64.0, "远行者小屋" },

    -- Wetlands (1437)
    { "ek_wet_algaz",      1437, 53.5, 71.5, "丹奥加兹北口", true },
    { "ek_wet_xr",         1437, 46.8, 56.5, "湿地十字路口" },
    { "ek_wet_men_e",      1437, 29.0, 58.0, "米奈希尔大道" },
    { "ek_wet_menethil",   1437, 10.5, 58.5, "米奈希尔港" },
    { "ek_wet_whelgar",    1437, 36.5, 46.0, "维尔加挖掘场" },
    { "ek_wet_grimbatol",  1437, 67.5, 64.0, "格瑞姆巴托道" },
    { "ek_wet_n_road",     1437, 49.5, 36.0, "湿地北大道" },
    { "ek_wet_dunmodr",    1437, 49.8, 18.0, "丹莫德" },
    { "ek_wet_thandol",    1437, 51.0, 10.5, "萨多尔大桥南端", true },

    -- Arathi Highlands (1417)
    { "ek_ara_thandol",    1417, 45.4, 88.5, "萨多尔大桥北端", true },
    { "ek_ara_s_road",     1417, 45.0, 68.0, "阿拉希南大道" },
    { "ek_ara_refuge",     1417, 45.5, 46.5, "避难谷地" },
    { "ek_ara_strom",      1417, 28.0, 57.5, "激流堡大道" },
    { "ek_ara_thoradin",   1417, 17.7, 37.8, "索拉丁之墙", true },
    { "ek_ara_hf_jct",     1417, 59.5, 41.5, "落锤镇路口" },
    { "ek_ara_hammer",     1417, 73.0, 35.5, "落锤镇" },
    { "ek_ara_faldir",     1417, 31.5, 79.0, "法迪尔海湾隧道", true },

    -- Hillsbrad (1424), Alterac (1416), Hinterlands (1425)
    { "ek_hb_thoradin",    1424, 83.0, 35.5, "索拉丁之墙西口", true },
    { "ek_hb_durnholde",   1424, 74.5, 42.5, "敦霍尔德大道" },
    { "ek_hb_tm_jct",      1424, 59.5, 33.0, "塔伦米尔路口" },
    { "ek_hb_southshore",  1424, 50.5, 57.0, "南海镇" },
    { "ek_hb_tm",          1424, 62.0, 20.5, "塔伦米尔" },
    { "ek_hb_hin_pass",    1424, 82.0, 12.0, "辛特兰山径", true },
    { "ek_hb_w_road",      1424, 37.0, 37.0, "希尔斯布莱德西道" },
    { "ek_hb_sp_bdr",      1424, 15.0, 44.5, "银松东界", true },
    { "ek_hb_dal_jct",     1424, 28.5, 22.0, "达拉然北道" },
    { "ek_alt_dalaran",    1416, 20.5, 76.0, "达拉然路口" },
    { "ek_alt_mid",        1416, 40.5, 62.0, "奥特兰克大道" },
    { "ek_alt_stranh",     1416, 61.5, 45.0, "斯特拉恩布莱德" },
    { "ek_alt_chill",      1416, 79.5, 74.0, "冰风山道", true },
    { "ek_hin_w_pass",     1425,  9.0, 45.0, "辛特兰西山口", true },
    { "ek_hin_aerie",      1425, 14.5, 45.5, "鹰巢山" },
    { "ek_hin_mid_w",      1425, 33.5, 51.0, "奎尔丹尼大道" },
    { "ek_hin_mid_e",      1425, 53.0, 52.0, "辛特兰中道" },
    { "ek_hin_jintha",     1425, 63.0, 72.5, "辛萨罗大道" },
    { "ek_hin_revan",      1425, 77.0, 79.5, "恶齿村" },

    -- Silverpine (1421), Tirisfal (1420), Undercity (1458)
    { "ek_sp_hb_bdr",      1421, 66.5, 79.5, "银松南山道", true },
    { "ek_sp_amber",       1421, 58.0, 65.5, "安伯米尔路口" },
    { "ek_sp_sfk",         1421, 45.5, 67.5, "影牙城堡大道" },
    { "ek_sp_wall",        1421, 46.5, 84.0, "格雷迈恩之墙" },
    { "ek_sp_sepulcher",   1421, 45.5, 41.5, "瑟伯切尔" },
    { "ek_sp_n_road",      1421, 51.5, 24.0, "银松北大道" },
    { "ek_sp_tg_bdr",      1421, 54.0,  8.5, "提瑞斯法南界" },
    { "ek_tg_s_bdr",       1420, 53.5, 76.0, "提瑞斯法南大道" },
    { "ek_tg_uc_gate",     1420, 61.8, 68.5, "洛丹伦废墟大门", true },
    { "ek_uc_trade",       1458, 66.0, 44.0, "幽暗城贸易区" },
    { "ek_tg_brill",       1420, 60.5, 52.5, "布瑞尔" },
    { "ek_tg_w_road",      1420, 45.0, 56.5, "丧钟镇大道" },
    { "ek_tg_deathknell",  1420, 32.0, 63.5, "丧钟镇" },
    { "ek_tg_sm_fork",     1420, 72.5, 46.0, "血色大道岔口" },
    { "ek_tg_sm",          1420, 84.5, 32.5, "血色修道院" },
    { "ek_tg_bulwark",     1420, 83.2, 69.0, "亡灵壁垒", true },

    -- Western Plaguelands (1422), Eastern Plaguelands (1423)
    { "ek_wpl_bulwark",    1422, 26.5, 58.0, "亡灵壁垒东口", true },
    { "ek_wpl_felstone",   1422, 37.5, 58.5, "费尔斯通大道" },
    { "ek_wpl_andorhal",   1422, 43.0, 68.5, "安多哈尔路口" },
    { "ek_wpl_chill",      1422, 43.2, 84.0, "寒风营地", true },
    { "ek_wpl_hg_jct",     1422, 47.0, 51.0, "壁炉谷南道" },
    { "ek_wpl_hearth",     1422, 46.0, 18.5, "壁炉谷" },
    { "ek_wpl_scholo_jct", 1422, 62.5, 65.0, "凯尔达隆路口" },
    { "ek_wpl_scholo",     1422, 69.0, 73.5, "通灵学院渡桥" },
    { "ek_wpl_bridge",     1422, 69.5, 50.5, "索多里尔河桥", true },
    { "ek_epl_bridge",     1423,  9.6, 55.6, "索多里尔桥东", true },
    { "ek_epl_marris",     1423, 22.6, 62.4, "玛瑞斯农场道" },
    { "ek_epl_crown",      1423, 33.9, 63.3, "皇冠哨塔" },
    { "ek_epl_darrow",     1423, 32.1, 72.3, "达隆郡" },
    { "ek_epl_corin",      1423, 49.2, 55.2, "考林路口" },
    { "ek_epl_lhc",        1423, 70.8, 49.3, "圣光之愿礼拜堂" },
    { "ek_epl_tyr",        1423, 72.6, 67.4, "提尔之手大道" },
    { "ek_epl_eastwall",   1423, 58.2, 34.5, "东墙哨塔" },
    { "ek_epl_northpass",  1423, 46.0, 18.3, "北地哨塔" },
    { "ek_epl_strat",      1423, 26.2,  9.7, "斯坦索姆正门" },
    { "ek_epl_plague",     1423, 29.4, 35.4, "蘑菇谷大道" },

    -- ==================== KALIMDOR (inst = 1) ====================
    -- Orgrimmar & Durotar (1454 / 1411)
    { "kal_org_valley",    1454, 48.0, 76.0, "奥格瑞玛力量谷" },
    { "kal_org_gate",      1411, 46.0, 13.5, "奥格瑞玛正门", true },
    { "kal_dur_n_fork",    1411, 48.5, 28.5, "杜隆塔尔北道" },
    { "kal_dur_razor",     1411, 52.0, 42.5, "剃刀岭" },
    { "kal_dur_bridge",    1411, 35.5, 42.0, "怒水河大桥", true },
    { "kal_dur_senjin",    1411, 55.8, 73.5, "森金村" },
    { "kal_dur_valley",    1411, 44.5, 67.5, "试炼谷口" },

    -- The Barrens (1413)
    { "kal_bar_bridge",    1413, 62.5, 19.5, "前沿哨所大桥", true },
    { "kal_bar_ashen",     1413, 49.0,  7.5, "摩尔杉壁垒", true },
    { "kal_bar_xr",        1413, 51.5, 30.3, "十字路口" },
    { "kal_bar_rat_jct",   1413, 57.5, 34.5, "棘齿城岔口" },
    { "kal_bar_ratchet",   1413, 63.0, 37.5, "棘齿城" },
    { "kal_bar_wc",        1413, 46.5, 35.5, "哀嚎洞穴路口" },
    { "kal_bar_st_pass",   1413, 36.5, 29.5, "石爪山通道", true },
    { "kal_bar_mid_s",     1413, 48.5, 46.0, "黄金之路中段" },
    { "kal_bar_taurajo",   1413, 45.2, 59.0, "陶拉祖营地" },
    { "kal_bar_mul_gate",  1413, 38.5, 59.0, "莫高雷大门", true },
    { "kal_bar_dwm_road",  1413, 53.5, 66.0, "尘泥沼泽路口" },
    { "kal_bar_s_road",    1413, 46.5, 76.0, "黄金之路南段" },
    { "kal_bar_rfk",       1413, 42.5, 88.5, "剃刀沼泽" },
    { "kal_bar_rfd",       1413, 49.0, 92.5, "剃刀高地" },
    { "kal_bar_lift_top",  1413, 44.5, 92.0, "千针升降梯顶端", true },

    -- Mulgore & Thunder Bluff (1412 / 1456)
    { "kal_mul_gate",      1412, 68.0, 56.5, "莫高雷东门", true },
    { "kal_mul_bloodhoof", 1412, 47.2, 60.0, "血蹄村" },
    { "kal_mul_narache",   1412, 45.5, 76.5, "纳拉其营地" },
    { "kal_mul_tb_lift",   1412, 40.5, 33.5, "雷霆崖升降梯", true },
    { "kal_tb_center",     1456, 45.0, 52.0, "雷霆崖下层" },

    -- Dustwallow Marsh (1445)
    { "kal_dwm_bdr",       1445, 28.5, 28.0, "尘泥西口" },
    { "kal_dwm_bracken",   1445, 36.5, 31.5, "蕨墙村" },
    { "kal_dwm_sentry",    1445, 46.5, 38.0, "泥沼大道" },
    { "kal_dwm_causeway",  1445, 56.5, 45.5, "塞拉摩石堤", true },
    { "kal_dwm_theramore", 1445, 66.5, 48.5, "塞拉摩岛" },
    { "kal_dwm_onyxia",    1445, 52.0, 74.5, "奥妮克希亚巢穴道" },

    -- Thousand Needles (1441)
    { "kal_1k_lift",       1441, 32.0, 22.5, "千针升降梯底端", true },
    { "kal_1k_thalanaar",  1441,  9.0, 19.5, "萨兰纳尔", true },
    { "kal_1k_w_road",     1441, 22.5, 28.0, "千针西峡谷" },
    { "kal_1k_freewind",   1441, 45.5, 50.5, "乱风岗" },
    { "kal_1k_canyon_e",   1441, 61.5, 58.0, "千针东峡谷" },
    { "kal_1k_flats",      1441, 78.0, 75.5, "闪光平原赛车场" },
    { "kal_1k_tan_bdr",    1441, 74.5, 93.0, "塔纳利斯北山口", true },

    -- Tanaris (1446), Un'Goro Crater (1449), Silithus (1451)
    { "kal_tan_n_pass",    1446, 51.5, 19.5, "塔纳利斯北口", true },
    { "kal_tan_gadget",    1446, 52.2, 28.2, "加基森" },
    { "kal_tan_steam",     1446, 66.8, 23.5, "热砂港" },
    { "kal_tan_zf",        1446, 37.4, 12.7, "祖尔法拉克" },
    { "kal_tan_mid",       1446, 51.5, 44.5, "沙漠中大道" },
    { "kal_tan_cot",       1446, 64.5, 50.0, "时光之穴道" },
    { "kal_tan_ug_pass",   1446, 28.5, 56.5, "安戈洛坡道口", true },
    { "kal_tan_south",     1446, 53.5, 76.0, "塔纳利斯南道" },
    { "kal_ug_ramp",       1449, 71.0, 76.0, "环形山东坡道", true },
    { "kal_ug_east",       1449, 63.5, 52.0, "环形山东径" },
    { "kal_ug_marshal",    1449, 44.5, 11.5, "马绍尔营地" },
    { "kal_ug_fireplume",  1449, 50.5, 48.0, "火羽山" },
    { "kal_ug_w_pass",     1449, 29.0, 76.5, "希利苏斯山口", true },
    { "kal_sil_e_pass",    1451, 80.5, 19.0, "希利苏斯东北口", true },
    { "kal_sil_cenarion",  1451, 51.5, 38.5, "塞纳里奥要塞" },
    { "kal_sil_mid_s",     1451, 41.5, 62.5, "希利苏斯南道" },
    { "kal_sil_aq",        1451, 29.5, 88.0, "安其拉之门" },

    -- Feralas (1444), Desolace (1443), Stonetalon (1442)
    { "kal_fer_e_bdr",     1444, 88.0, 42.5, "菲拉斯东口", true },
    { "kal_fer_mojache",   1444, 75.5, 44.0, "莫沙彻营地" },
    { "kal_fer_dm",        1444, 62.5, 32.0, "厄运之槌大道" },
    { "kal_fer_mid",       1444, 53.0, 46.0, "菲拉斯中道" },
    { "kal_fer_twins",     1444, 46.5, 18.0, "双塔山北道", true },
    { "kal_fer_coast",     1444, 43.5, 43.0, "羽月码头" },
    { "kal_des_s_pass",    1443, 44.5, 87.5, "凄凉南山口", true },
    { "kal_des_kodo",      1443, 50.5, 56.0, "科多兽坟场" },
    { "kal_des_shadow",    1443, 25.5, 70.0, "葬影村" },
    { "kal_des_maraudon",  1443, 30.5, 60.5, "玛拉顿路口" },
    { "kal_des_nijel_jct", 1443, 56.5, 24.5, "凄凉北岔口" },
    { "kal_des_nijel",     1443, 66.0, 11.0, "尼耶尔前哨站" },
    { "kal_des_st_pass",   1443, 54.5,  9.0, "石爪南山口", true },
    { "kal_st_s_pass",     1442, 30.5, 78.0, "焦炭谷山口", true },
    { "kal_st_sunrock",    1442, 47.0, 60.5, "烈日石居" },
    { "kal_st_mid",        1442, 58.5, 65.0, "狂风峭壁路口" },
    { "kal_st_malak",      1442, 71.5, 92.0, "玛拉卡金" },
    { "kal_st_bar_pass",   1442, 80.5, 86.5, "石爪东隧道", true },
    { "kal_st_peak",       1442, 36.8,  7.9, "石爪峰" },
    { "kal_st_ash_tun",    1442, 78.5, 42.5, "石爪小径隧道", true },

    -- Ashenvale (1440), Azshara (1447), Darkshore (1439), Teldrassil (1438/1457)
    { "kal_ash_s_bdr",     1440, 68.5, 86.5, "灰谷南哨口", true },
    { "kal_ash_talon",     1440, 42.0, 71.5, "石爪隧道北口", true },
    { "kal_ash_splinter",  1440, 73.0, 61.5, "碎木岗哨" },
    { "kal_ash_azs_bdr",   1440, 93.5, 48.0, "艾萨拉西口", true },
    { "kal_ash_fel_jct",   1440, 55.5, 53.5, "灰谷中路口" },
    { "kal_ash_fel_bdr",   1440, 55.5, 28.0, "费伍德南口", true },
    { "kal_ash_astranaar", 1440, 36.5, 50.0, "阿斯特兰纳" },
    { "kal_ash_maestra",   1440, 27.0, 37.0, "迈斯特拉岗哨" },
    { "kal_ash_zoram",     1440, 13.0, 33.0, "佐拉姆加前哨" },
    { "kal_ash_bfd",       1440, 14.5, 15.0, "黑暗深渊" },
    { "kal_ash_ds_bdr",    1440, 29.0, 16.0, "黑海岸南口", true },
    { "kal_azs_w_bdr",     1447, 11.5, 77.5, "塔伦迪斯营地", true },
    { "kal_azs_valormok",  1447, 22.0, 51.0, "瓦罗莫克" },
    { "kal_azs_mid",       1447, 39.5, 51.5, "埃达拉斯大道" },
    { "kal_azs_bay",       1447, 54.0, 54.0, "风暴海湾道" },
    { "kal_azs_n_road",    1447, 46.5, 28.5, "艾萨拉北大道" },
    { "kal_ds_s_bdr",      1439, 43.5, 92.0, "黑海岸南大道", true },
    { "kal_ds_grove",      1439, 43.5, 75.0, "古树之林" },
    { "kal_ds_ameth",      1439, 42.5, 58.0, "亚米萨兰道" },
    { "kal_ds_auberdine",  1439, 37.5, 44.0, "奥伯丁" },
    { "kal_ds_bashal",     1439, 51.0, 35.0, "巴莎兰道" },
    { "kal_ds_n_road",     1439, 56.5, 22.0, "黑海岸北道" },
    { "kal_tel_rut",       1438, 55.5, 91.5, "鲁瑟兰村" },
    { "kal_tel_darn_g",    1438, 36.5, 50.0, "达纳苏斯门" },
    { "kal_tel_darn",      1457, 64.6, 40.6, "达纳苏斯" },
    { "kal_tel_dolanaar",  1438, 56.0, 58.5, "多兰纳尔" },
    { "kal_tel_shadow",    1438, 58.5, 41.5, "幽影谷" },

    -- Felwood (1448), Moonglade (1450), Winterspring (1452)
    { "kal_fel_s_bdr",     1448, 54.5, 89.0, "费伍德南大道", true },
    { "kal_fel_emerald",   1448, 51.0, 81.5, "翡翠圣地" },
    { "kal_fel_jaed",      1448, 41.5, 61.5, "加德纳尔大道" },
    { "kal_fel_blood",     1448, 36.5, 52.5, "血毒岗哨" },
    { "kal_fel_mid_n",     1448, 46.5, 36.0, "费伍德北大道" },
    { "kal_fel_talon",     1448, 62.0, 24.5, "刺枝林地" },
    { "kal_fel_timber",    1448, 64.5,  8.5, "木喉要塞隧道", true },
    { "kal_mg_tunnel",     1450, 36.5, 71.0, "月光林地隧道", true },
    { "kal_mg_night",      1450, 52.0, 38.0, "永夜港" },
    { "kal_ws_timber",     1452, 28.0, 36.5, "木喉隧道东口", true },
    { "kal_ws_maz",        1452, 43.5, 42.0, "冬泉西大道" },
    { "kal_ws_everlook",   1452, 61.0, 38.5, "永望镇" },
    { "kal_ws_frost",      1452, 52.0, 16.0, "霜刀石道" },
    { "kal_ws_gorge",      1452, 59.0, 74.0, "暗语峡谷道" },
}

-- Bidirectional road edges: { idA, idB, weightMul? }
local RAW_EDGES = {
    -- ==================== EASTERN KINGDOMS ====================
    -- Stormwind & Elwynn
    { "ek_sw_trade", "ek_sw_valley" },
    { "ek_sw_valley", "ek_sw_gate" },
    { "ek_sw_gate", "ek_elwynn_nw" },
    { "ek_elwynn_nw", "ek_goldshire" },
    { "ek_goldshire", "ek_northshire_jct" },
    { "ek_northshire_jct", "ek_northshire" },
    { "ek_goldshire", "ek_elwynn_w_fork" },
    { "ek_elwynn_w_fork", "ek_elwynn_wf_br" },
    { "ek_goldshire", "ek_elwynn_crystal" },
    { "ek_elwynn_crystal", "ek_elwynn_tower" },
    { "ek_elwynn_tower", "ek_elwynn_s_br" },
    { "ek_elwynn_tower", "ek_elwynn_east" },
    { "ek_elwynn_east", "ek_elwynn_rr_bdr" },

    -- Elwynn <-> Westfall
    { "ek_elwynn_wf_br", "ek_wf_bridge" },
    { "ek_wf_bridge", "ek_wf_saldean" },
    { "ek_wf_saldean", "ek_wf_sentinel" },
    { "ek_wf_sentinel", "ek_wf_w_road" },
    { "ek_wf_w_road", "ek_wf_moonbrook" },
    { "ek_wf_sentinel", "ek_wf_moonbrook" },
    { "ek_wf_moonbrook", "ek_wf_lighthouse" },
    { "ek_wf_moonbrook", "ek_wf_dagger" },
    { "ek_wf_sentinel", "ek_wf_dw_bdr" },

    -- Westfall & Elwynn <-> Duskwood
    { "ek_wf_dw_bdr", "ek_dw_w_bdr" },
    { "ek_dw_w_bdr", "ek_dw_raven" },
    { "ek_dw_raven", "ek_dw_cem" },
    { "ek_dw_raven", "ek_dw_mid_w" },
    { "ek_dw_mid_w", "ek_dw_xr" },
    { "ek_elwynn_s_br", "ek_dw_n_br" },
    { "ek_dw_n_br", "ek_dw_xr" },
    { "ek_dw_xr", "ek_dw_s_bdr" },
    { "ek_dw_xr", "ek_dw_dark_w" },
    { "ek_dw_dark_w", "ek_dw_darkshire" },
    { "ek_dw_darkshire", "ek_dw_e_fork" },
    { "ek_dw_e_fork", "ek_dw_rr_n" },

    -- Elwynn & Duskwood <-> Redridge
    { "ek_elwynn_rr_bdr", "ek_rr_three" },
    { "ek_dw_rr_n", "ek_rr_three" },
    { "ek_rr_three", "ek_rr_lakeshire" },
    { "ek_rr_lakeshire", "ek_rr_n_pass" },
    { "ek_rr_n_pass", "ek_rr_bs_gate" },
    { "ek_rr_lakeshire", "ek_rr_e_lake" },
    { "ek_rr_e_lake", "ek_rr_stonewatch" },
    { "ek_rr_stonewatch", "ek_rr_galardell" },

    -- Duskwood <-> Stranglethorn Vale
    { "ek_dw_s_bdr", "ek_stv_rebel" },
    { "ek_stv_rebel", "ek_stv_nesing" },
    { "ek_stv_rebel", "ek_stv_kurzen" },
    { "ek_stv_nesing", "ek_stv_n_road" },
    { "ek_stv_kurzen", "ek_stv_zg_fork" },
    { "ek_stv_zg_fork", "ek_stv_zg" },
    { "ek_stv_zg_fork", "ek_stv_n_road" },
    { "ek_stv_n_road", "ek_stv_gg_jct" },
    { "ek_stv_gg_jct", "ek_stv_gromgol" },
    { "ek_stv_gg_jct", "ek_stv_mid" },
    { "ek_stv_mid", "ek_stv_arena" },
    { "ek_stv_arena", "ek_stv_s_mid" },
    { "ek_stv_s_mid", "ek_stv_mistvale" },
    { "ek_stv_mistvale", "ek_stv_bb_tun" },
    { "ek_stv_bb_tun", "ek_stv_bb" },

    -- Duskwood <-> Deadwind Pass <-> Swamp of Sorrows <-> Blasted Lands
    { "ek_dw_e_fork", "ek_dwp_w" },
    { "ek_dwp_w", "ek_dwp_mid" },
    { "ek_dwp_mid", "ek_dwp_kara" },
    { "ek_dwp_mid", "ek_dwp_e" },
    { "ek_dwp_e", "ek_sos_w" },
    { "ek_sos_w", "ek_sos_spear" },
    { "ek_sos_spear", "ek_sos_stonard" },
    { "ek_sos_spear", "ek_sos_s_bdr" },
    { "ek_sos_stonard", "ek_sos_temple" },
    { "ek_sos_temple", "ek_sos_coast" },
    { "ek_sos_s_bdr", "ek_bl_n_bdr" },
    { "ek_bl_n_bdr", "ek_bl_nether" },
    { "ek_bl_n_bdr", "ek_bl_mid" },
    { "ek_bl_mid", "ek_bl_portal" },

    -- Redridge <-> Burning Steppes <-> Searing Gorge <-> Badlands
    { "ek_rr_bs_gate", "ek_bs_rr_pass" },
    { "ek_bs_rr_pass", "ek_bs_morgan" },
    { "ek_bs_morgan", "ek_bs_mid" },
    { "ek_bs_mid", "ek_bs_flame" },
    { "ek_bs_mid", "ek_bs_brm_s" },
    { "ek_bs_brm_s", "ek_sg_brm_n", 1.15 }, -- Blackrock Mountain tunnel
    { "ek_sg_brm_n", "ek_sg_caul_w" },
    { "ek_sg_caul_w", "ek_sg_thorium" },
    { "ek_sg_thorium", "ek_sg_lm_gate", 1.35 }, -- Keyed gate to Loch Modan
    { "ek_sg_brm_n", "ek_sg_east" },
    { "ek_sg_thorium", "ek_sg_east" },
    { "ek_sg_east", "ek_bad_kargath" },
    { "ek_bad_kargath", "ek_bad_mid_w" },
    { "ek_bad_mid_w", "ek_bad_mid" },
    { "ek_bad_mid", "ek_bad_uldaman" },
    { "ek_bad_mid", "ek_bad_lm_pass" },
    { "ek_bad_mid", "ek_bad_east" },

    -- Dun Morogh, Ironforge, Loch Modan
    { "ek_if_commons", "ek_if_gate_in" },
    { "ek_if_gate_in", "ek_dm_if_gate" },
    { "ek_dm_if_gate", "ek_dm_kharanos" },
    { "ek_dm_kharanos", "ek_dm_coldridge" },
    { "ek_dm_coldridge", "ek_dm_anvilmar" },
    { "ek_dm_kharanos", "ek_dm_brewnall" },
    { "ek_dm_brewnall", "ek_dm_gnomer" },
    { "ek_dm_kharanos", "ek_dm_amber" },
    { "ek_dm_if_gate", "ek_dm_amber" },
    { "ek_dm_amber", "ek_dm_golbolar" },
    { "ek_dm_amber", "ek_dm_ngate" },
    { "ek_dm_golbolar", "ek_dm_sgate" },
    { "ek_dm_sgate", "ek_lm_valley" },
    { "ek_dm_ngate", "ek_lm_ngate" },
    { "ek_lm_valley", "ek_lm_thelsamar" },
    { "ek_lm_ngate", "ek_lm_thelsamar" },
    { "ek_lm_ngate", "ek_lm_dam_road" },
    { "ek_lm_thelsamar", "ek_lm_dam_road" },
    { "ek_lm_dam_road", "ek_lm_algaz" },
    { "ek_lm_dam_road", "ek_lm_dam" },
    { "ek_lm_thelsamar", "ek_lm_s_bdr" },
    { "ek_lm_valley", "ek_lm_s_bdr" },
    { "ek_lm_s_bdr", "ek_bad_lm_pass" },
    { "ek_sg_lm_gate", "ek_lm_valley", 1.35 },
    { "ek_lm_s_bdr", "ek_lm_excav" },
    { "ek_lm_excav", "ek_lm_farstrider" },

    -- Loch Modan <-> Wetlands <-> Arathi
    { "ek_lm_algaz", "ek_wet_algaz" },
    { "ek_wet_algaz", "ek_wet_xr" },
    { "ek_wet_xr", "ek_wet_men_e" },
    { "ek_wet_men_e", "ek_wet_menethil" },
    { "ek_wet_men_e", "ek_wet_whelgar" },
    { "ek_wet_xr", "ek_wet_whelgar" },
    { "ek_wet_xr", "ek_wet_grimbatol" },
    { "ek_wet_xr", "ek_wet_n_road" },
    { "ek_wet_n_road", "ek_wet_dunmodr" },
    { "ek_wet_dunmodr", "ek_wet_thandol" },
    { "ek_wet_thandol", "ek_ara_thandol" },

    -- Arathi <-> Hillsbrad <-> Alterac / Hinterlands
    { "ek_ara_thandol", "ek_ara_s_road" },
    { "ek_ara_s_road", "ek_ara_refuge" },
    { "ek_ara_s_road", "ek_ara_faldir" },
    { "ek_ara_refuge", "ek_ara_strom" },
    { "ek_ara_refuge", "ek_ara_thoradin" },
    { "ek_ara_strom", "ek_ara_thoradin" },
    { "ek_ara_refuge", "ek_ara_hf_jct" },
    { "ek_ara_hf_jct", "ek_ara_hammer" },
    { "ek_ara_thoradin", "ek_hb_thoradin" },
    { "ek_hb_thoradin", "ek_hb_durnholde" },
    { "ek_hb_durnholde", "ek_hb_tm_jct" },
    { "ek_hb_tm_jct", "ek_hb_southshore" },
    { "ek_hb_tm_jct", "ek_hb_tm" },
    { "ek_hb_tm", "ek_hb_hin_pass" },
    { "ek_hb_durnholde", "ek_hb_hin_pass" },
    { "ek_hb_hin_pass", "ek_hin_w_pass" },
    { "ek_hin_w_pass", "ek_hin_aerie" },
    { "ek_hin_aerie", "ek_hin_mid_w" },
    { "ek_hin_mid_w", "ek_hin_mid_e" },
    { "ek_hin_mid_e", "ek_hin_jintha" },
    { "ek_hin_jintha", "ek_hin_revan" },
    { "ek_hb_tm_jct", "ek_hb_w_road" },
    { "ek_hb_southshore", "ek_hb_w_road" },
    { "ek_hb_w_road", "ek_hb_sp_bdr" },
    { "ek_hb_w_road", "ek_hb_dal_jct" },
    { "ek_hb_tm", "ek_alt_mid" },
    { "ek_hb_dal_jct", "ek_alt_dalaran" },
    { "ek_alt_dalaran", "ek_alt_mid" },
    { "ek_alt_mid", "ek_alt_stranh" },
    { "ek_alt_stranh", "ek_alt_chill" },
    { "ek_hb_tm", "ek_alt_chill" },

    -- Hillsbrad <-> Silverpine <-> Tirisfal <-> Undercity
    { "ek_hb_sp_bdr", "ek_sp_hb_bdr" },
    { "ek_sp_hb_bdr", "ek_sp_amber" },
    { "ek_sp_amber", "ek_sp_sfk" },
    { "ek_sp_sfk", "ek_sp_wall" },
    { "ek_sp_amber", "ek_sp_sepulcher" },
    { "ek_sp_sfk", "ek_sp_sepulcher" },
    { "ek_sp_sepulcher", "ek_sp_n_road" },
    { "ek_sp_n_road", "ek_sp_tg_bdr" },
    { "ek_sp_tg_bdr", "ek_tg_s_bdr" },
    { "ek_tg_s_bdr", "ek_tg_uc_gate" },
    { "ek_tg_uc_gate", "ek_uc_trade" },
    { "ek_tg_uc_gate", "ek_tg_brill" },
    { "ek_tg_brill", "ek_tg_w_road" },
    { "ek_tg_w_road", "ek_tg_deathknell" },
    { "ek_tg_brill", "ek_tg_sm_fork" },
    { "ek_tg_sm_fork", "ek_tg_sm" },
    { "ek_tg_brill", "ek_tg_bulwark" },
    { "ek_tg_uc_gate", "ek_tg_bulwark" },

    -- Tirisfal & Alterac <-> WPL <-> EPL
    { "ek_tg_bulwark", "ek_wpl_bulwark" },
    { "ek_wpl_bulwark", "ek_wpl_felstone" },
    { "ek_wpl_felstone", "ek_wpl_andorhal" },
    { "ek_wpl_andorhal", "ek_wpl_chill" },
    { "ek_alt_chill", "ek_wpl_chill" },
    { "ek_wpl_felstone", "ek_wpl_hg_jct" },
    { "ek_wpl_andorhal", "ek_wpl_hg_jct" },
    { "ek_wpl_hg_jct", "ek_wpl_hearth" },
    { "ek_wpl_andorhal", "ek_wpl_scholo_jct" },
    { "ek_wpl_scholo_jct", "ek_wpl_scholo" },
    { "ek_wpl_hg_jct", "ek_wpl_bridge" },
    { "ek_wpl_scholo_jct", "ek_wpl_bridge" },
    { "ek_wpl_bridge", "ek_epl_bridge" },
    { "ek_epl_bridge", "ek_epl_marris" },
    { "ek_epl_marris", "ek_epl_crown" },
    { "ek_epl_crown", "ek_epl_darrow" },
    { "ek_epl_crown", "ek_epl_corin" },
    { "ek_epl_corin", "ek_epl_lhc" },
    { "ek_epl_lhc", "ek_epl_tyr" },
    { "ek_epl_lhc", "ek_epl_eastwall" },
    { "ek_epl_corin", "ek_epl_eastwall" },
    { "ek_epl_eastwall", "ek_epl_northpass" },
    { "ek_epl_northpass", "ek_epl_strat" },
    { "ek_epl_crown", "ek_epl_plague" },
    { "ek_epl_plague", "ek_epl_strat" },
    { "ek_epl_plague", "ek_epl_northpass" },

    -- ==================== KALIMDOR ====================
    -- Orgrimmar & Durotar
    { "kal_org_valley", "kal_org_gate" },
    { "kal_org_gate", "kal_dur_n_fork" },
    { "kal_dur_n_fork", "kal_dur_razor" },
    { "kal_dur_n_fork", "kal_dur_bridge" },
    { "kal_dur_razor", "kal_dur_bridge" },
    { "kal_dur_razor", "kal_dur_senjin" },
    { "kal_dur_razor", "kal_dur_valley" },
    { "kal_dur_senjin", "kal_dur_valley" },

    -- Durotar <-> Barrens <-> Mulgore / Dustwallow / Stonetalon / Ashenvale / Thousand Needles
    { "kal_dur_bridge", "kal_bar_bridge" },
    { "kal_bar_bridge", "kal_bar_xr" },
    { "kal_bar_xr", "kal_bar_ashen" },
    { "kal_bar_xr", "kal_bar_rat_jct" },
    { "kal_bar_rat_jct", "kal_bar_ratchet" },
    { "kal_bar_xr", "kal_bar_wc" },
    { "kal_bar_xr", "kal_bar_st_pass" },
    { "kal_bar_xr", "kal_bar_mid_s" },
    { "kal_bar_mid_s", "kal_bar_taurajo" },
    { "kal_bar_taurajo", "kal_bar_mul_gate" },
    { "kal_bar_mul_gate", "kal_mul_gate" },
    { "kal_mul_gate", "kal_mul_bloodhoof" },
    { "kal_mul_bloodhoof", "kal_mul_narache" },
    { "kal_mul_bloodhoof", "kal_mul_tb_lift" },
    { "kal_mul_tb_lift", "kal_tb_center" },
    { "kal_bar_taurajo", "kal_bar_dwm_road" },
    { "kal_bar_taurajo", "kal_bar_s_road" },
    { "kal_bar_s_road", "kal_bar_rfk" },
    { "kal_bar_s_road", "kal_bar_rfd" },
    { "kal_bar_s_road", "kal_bar_lift_top" },

    -- Dustwallow Marsh
    { "kal_bar_dwm_road", "kal_dwm_bdr" },
    { "kal_dwm_bdr", "kal_dwm_bracken" },
    { "kal_dwm_bracken", "kal_dwm_sentry" },
    { "kal_dwm_sentry", "kal_dwm_causeway" },
    { "kal_dwm_causeway", "kal_dwm_theramore" },
    { "kal_dwm_sentry", "kal_dwm_onyxia" },

    -- Thousand Needles <-> Tanaris <-> Un'Goro <-> Silithus
    { "kal_bar_lift_top", "kal_1k_lift" },
    { "kal_1k_lift", "kal_1k_w_road" },
    { "kal_1k_w_road", "kal_1k_thalanaar" },
    { "kal_1k_lift", "kal_1k_freewind" },
    { "kal_1k_w_road", "kal_1k_freewind" },
    { "kal_1k_freewind", "kal_1k_canyon_e" },
    { "kal_1k_canyon_e", "kal_1k_flats" },
    { "kal_1k_flats", "kal_1k_tan_bdr" },
    { "kal_1k_tan_bdr", "kal_tan_n_pass" },
    { "kal_tan_n_pass", "kal_tan_gadget" },
    { "kal_tan_gadget", "kal_tan_steam" },
    { "kal_tan_gadget", "kal_tan_zf" },
    { "kal_tan_gadget", "kal_tan_mid" },
    { "kal_tan_mid", "kal_tan_cot" },
    { "kal_tan_mid", "kal_tan_ug_pass" },
    { "kal_tan_mid", "kal_tan_south" },
    { "kal_tan_ug_pass", "kal_ug_ramp" },
    { "kal_ug_ramp", "kal_ug_east" },
    { "kal_ug_east", "kal_ug_marshal" },
    { "kal_ug_east", "kal_ug_fireplume" },
    { "kal_ug_fireplume", "kal_ug_marshal" },
    { "kal_ug_fireplume", "kal_ug_w_pass" },
    { "kal_ug_ramp", "kal_ug_w_pass" },
    { "kal_ug_w_pass", "kal_sil_e_pass" },
    { "kal_sil_e_pass", "kal_sil_cenarion" },
    { "kal_sil_cenarion", "kal_sil_mid_s" },
    { "kal_sil_mid_s", "kal_sil_aq" },

    -- Thousand Needles <-> Feralas <-> Desolace <-> Stonetalon
    { "kal_1k_thalanaar", "kal_fer_e_bdr" },
    { "kal_fer_e_bdr", "kal_fer_mojache" },
    { "kal_fer_mojache", "kal_fer_dm" },
    { "kal_fer_mojache", "kal_fer_mid" },
    { "kal_fer_dm", "kal_fer_mid" },
    { "kal_fer_mid", "kal_fer_coast" },
    { "kal_fer_mid", "kal_fer_twins" },
    { "kal_fer_twins", "kal_des_s_pass" },
    { "kal_des_s_pass", "kal_des_kodo" },
    { "kal_des_kodo", "kal_des_shadow" },
    { "kal_des_kodo", "kal_des_maraudon" },
    { "kal_des_shadow", "kal_des_maraudon" },
    { "kal_des_kodo", "kal_des_nijel_jct" },
    { "kal_des_nijel_jct", "kal_des_nijel" },
    { "kal_des_nijel_jct", "kal_des_st_pass" },
    { "kal_des_st_pass", "kal_st_s_pass" },
    { "kal_st_s_pass", "kal_st_sunrock" },
    { "kal_st_sunrock", "kal_st_mid" },
    { "kal_st_sunrock", "kal_st_peak" },
    { "kal_st_mid", "kal_st_malak" },
    { "kal_st_mid", "kal_st_bar_pass" },
    { "kal_st_malak", "kal_st_bar_pass" },
    { "kal_st_bar_pass", "kal_bar_st_pass" },
    { "kal_st_mid", "kal_st_ash_tun" },

    -- Ashenvale <-> Azshara / Darkshore / Felwood <-> Moonglade / Winterspring
    { "kal_bar_ashen", "kal_ash_s_bdr" },
    { "kal_ash_s_bdr", "kal_ash_splinter" },
    { "kal_st_ash_tun", "kal_ash_talon" },
    { "kal_ash_talon", "kal_ash_astranaar" },
    { "kal_ash_talon", "kal_ash_fel_jct" },
    { "kal_ash_splinter", "kal_ash_azs_bdr" },
    { "kal_ash_splinter", "kal_ash_fel_jct" },
    { "kal_ash_fel_jct", "kal_ash_fel_bdr" },
    { "kal_ash_fel_jct", "kal_ash_astranaar" },
    { "kal_ash_astranaar", "kal_ash_maestra" },
    { "kal_ash_maestra", "kal_ash_zoram" },
    { "kal_ash_zoram", "kal_ash_bfd" },
    { "kal_ash_maestra", "kal_ash_ds_bdr" },
    { "kal_ash_azs_bdr", "kal_azs_w_bdr" },
    { "kal_azs_w_bdr", "kal_azs_valormok" },
    { "kal_azs_valormok", "kal_azs_mid" },
    { "kal_azs_mid", "kal_azs_bay" },
    { "kal_azs_mid", "kal_azs_n_road" },
    { "kal_ash_ds_bdr", "kal_ds_s_bdr" },
    { "kal_ds_s_bdr", "kal_ds_grove" },
    { "kal_ds_grove", "kal_ds_ameth" },
    { "kal_ds_ameth", "kal_ds_auberdine" },
    { "kal_ds_auberdine", "kal_ds_bashal" },
    { "kal_ds_bashal", "kal_ds_n_road" },
    { "kal_tel_rut", "kal_tel_dolanaar" },
    { "kal_tel_dolanaar", "kal_tel_darn_g" },
    { "kal_tel_darn_g", "kal_tel_darn" },
    { "kal_tel_dolanaar", "kal_tel_shadow" },
    { "kal_ash_fel_bdr", "kal_fel_s_bdr" },
    { "kal_fel_s_bdr", "kal_fel_emerald" },
    { "kal_fel_emerald", "kal_fel_jaed" },
    { "kal_fel_jaed", "kal_fel_blood" },
    { "kal_fel_blood", "kal_fel_mid_n" },
    { "kal_fel_mid_n", "kal_fel_talon" },
    { "kal_fel_talon", "kal_fel_timber" },
    { "kal_fel_timber", "kal_mg_tunnel" },
    { "kal_mg_tunnel", "kal_mg_night" },
    { "kal_fel_timber", "kal_ws_timber" },
    { "kal_mg_tunnel", "kal_ws_timber" },
    { "kal_ws_timber", "kal_ws_maz" },
    { "kal_ws_maz", "kal_ws_everlook" },
    { "kal_ws_everlook", "kal_ws_frost" },
    { "kal_ws_everlook", "kal_ws_gorge" },
}

-- ============================================================================
-- 3. Lazy Compiled World-Yard Adjacency Graph & Binary Min-Heap A*
-- ============================================================================
local compiled = nil

local function Dist2D(ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    return sqrt(dx * dx + dy * dy)
end

-- Project point (px, py) onto segment (ax, ay)-(bx, by), returning clamped foot & distance
local function ProjectPointToSegment(px, py, ax, ay, bx, by)
    local vx, vy = bx - ax, by - ay
    local len2 = vx * vx + vy * vy
    if len2 < 1e-6 then
        return ax, ay, 0, Dist2D(px, py, ax, ay)
    end
    local t = ((px - ax) * vx + (py - ay) * vy) / len2
    if t < 0 then t = 0 elseif t > 1 then t = 1 end
    local fx, fy = ax + t * vx, ay + t * vy
    return fx, fy, t, Dist2D(px, py, fx, fy)
end

function RoadGraph.InvalidateCache()
    compiled = nil
end

local function EnsureCompiled()
    if compiled then return compiled end
    local nodes = {}
    local byId = {}
    local byInst = { [0] = {}, [1] = {} }
    local adj = {}

    for i = 1, #RAW_NODES do
        local r = RAW_NODES[i]
        local inst, wx, wy = RoadGraph.MapToWorld(r[2], r[3], r[4])
        if inst ~= nil and wx ~= nil and wy ~= nil then
            local idx = #nodes + 1
            local node = {
                idx = idx,
                id = r[1],
                mapId = r[2],
                x = r[3],
                y = r[4],
                name = r[5] or "",
                chokepoint = r[6] == true,
                inst = inst,
                wx = wx,
                wy = wy,
            }
            nodes[idx] = node
            byId[node.id] = idx
            adj[idx] = {}
            if not byInst[inst] then byInst[inst] = {} end
            byInst[inst][#byInst[inst] + 1] = idx
        end
    end

    for i = 1, #RAW_EDGES do
        local e = RAW_EDGES[i]
        local ia, ib = byId[e[1]], byId[e[2]]
        if ia and ib and ia ~= ib then
            local na, nb = nodes[ia], nodes[ib]
            if na.inst == nb.inst then
                local d = Dist2D(na.wx, na.wy, nb.wx, nb.wy)
                local w = d * (e[3] or 1.0)
                adj[ia][#adj[ia] + 1] = { to = ib, cost = w, dist = d }
                adj[ib][#adj[ib] + 1] = { to = ia, cost = w, dist = d }
            end
        end
    end

    compiled = { nodes = nodes, byId = byId, byInst = byInst, adj = adj }
    return compiled
end

-- Expose raw metadata for integrity verification tests
function RoadGraph.GetStats()
    local g = EnsureCompiled()
    local edgeCount = 0
    for i = 1, #g.adj do edgeCount = edgeCount + #g.adj[i] end
    return {
        rawNodes = #RAW_NODES,
        rawEdges = #RAW_EDGES,
        compiledNodes = #g.nodes,
        directedEdges = edgeCount,
        ekNodes = #(g.byInst[0] or {}),
        kalNodes = #(g.byInst[1] or {}),
    }
end

function RoadGraph.ValidateIntegrity()
    local idSet = {}
    local issues = {}
    for i = 1, #RAW_NODES do
        local r = RAW_NODES[i]
        if type(r[1]) ~= "string" or r[1] == "" then
            issues[#issues + 1] = "invalid_node_id_" .. i
        elseif idSet[r[1]] then
            issues[#issues + 1] = "duplicate_node_" .. r[1]
        else
            idSet[r[1]] = true
        end
        if type(r[3]) ~= "number" or r[3] < 0 or r[3] > 100 or type(r[4]) ~= "number" or r[4] < 0 or r[4] > 100 then
            issues[#issues + 1] = "bad_coord_" .. tostring(r[1])
        end
    end
    for i = 1, #RAW_EDGES do
        local e = RAW_EDGES[i]
        if not idSet[e[1]] then issues[#issues + 1] = "dangling_edge_a_" .. tostring(e[1]) end
        if not idSet[e[2]] then issues[#issues + 1] = "dangling_edge_b_" .. tostring(e[2]) end
    end
    return #issues == 0, issues
end

-- Find top-K nearest road nodes to a world point on the same continent
local function FindNearestNodes(g, inst, wx, wy, prefMapId, maxDist, maxK)
    local list = g.byInst[inst]
    if not list or #list == 0 then return {} end
    local cands = {}
    for i = 1, #list do
        local idx = list[i]
        local n = g.nodes[idx]
        local d = Dist2D(wx, wy, n.wx, n.wy)
        if d <= maxDist then
            -- Slight score preference for road nodes in the same zone map (avoids snapping over zone border walls)
            local score = (prefMapId and n.mapId == prefMapId) and (d * 0.92) or d
            cands[#cands + 1] = { idx = idx, dist = d, score = score }
        end
    end
    table.sort(cands, function(a, b) return a.score < b.score end)
    if #cands > maxK then
        for i = #cands, maxK + 1, -1 do cands[i] = nil end
    end
    return cands
end

-- Binary min-heap for fast A* (< 0.5 ms on 200 nodes)
local function HeapPush(heap, prio, id)
    local n = #heap + 1
    heap[n] = { f = prio, id = id }
    while n > 1 do
        local p = math.floor(n / 2)
        if heap[p].f <= heap[n].f then break end
        heap[p], heap[n] = heap[n], heap[p]
        n = p
    end
end

local function HeapPop(heap)
    local n = #heap
    if n == 0 then return nil end
    local top = heap[1]
    if n == 1 then
        heap[1] = nil
        return top
    end
    heap[1] = heap[n]
    heap[n] = nil
    n = n - 1
    local i = 1
    while true do
        local l, r = i * 2, i * 2 + 1
        local s = i
        if l <= n and heap[l].f < heap[s].f then s = l end
        if r <= n and heap[r].f < heap[s].f then s = r end
        if s == i then break end
        heap[i], heap[s] = heap[s], heap[i]
        i = s
    end
    return top
end

-- Compute road route between two points on the same continent.
-- Returns:
--   {
--     inst = 0|1,
--     isRoad = true|false,
--     directYards = number,
--     totalYards = number,
--     nodes = { { wx, wy, mapId, x, y, name, isRoad, isEndpoint, offRoadToNext } ... }
--   }
function RoadGraph.FindRoute(fromMapId, fromXPct, fromYPct, toMapId, toXPct, toYPct)
    local fInst, fwx, fwy = RoadGraph.MapToWorld(fromMapId, fromXPct, fromYPct)
    local tInst, twx, twy = RoadGraph.MapToWorld(toMapId, toXPct, toYPct)
    if fInst == nil or tInst == nil or fInst ~= tInst then
        return nil
    end

    local directDist = Dist2D(fwx, fwy, twx, twy)
    local startPt = { wx = fwx, wy = fwy, mapId = fromMapId, x = fromXPct, y = fromYPct, name = "", isRoad = false, isEndpoint = true }
    local endPt   = { wx = twx, wy = twy, mapId = toMapId,   x = toXPct,   y = toYPct,   name = "", isRoad = false, isEndpoint = true }

    -- Short local hop inside the same zone: direct line is cleaner than detouring to a road
    if fromMapId == toMapId and directDist < 220 then
        startPt.offRoadToNext = true
        return {
            inst = fInst,
            isRoad = false,
            directYards = directDist,
            totalYards = directDist,
            nodes = { startPt, endPt },
        }
    end

    local g = EnsureCompiled()
    local SNAP_MAX = 2200
    local OFFROAD_MUL = 1.22 -- Prefer staying on roads instead of cutting off-road across mountains
    local starts = FindNearestNodes(g, fInst, fwx, fwy, fromMapId, SNAP_MAX, 4)
    local goals  = FindNearestNodes(g, tInst, twx, twy, toMapId,   SNAP_MAX, 4)

    if #starts == 0 or #goals == 0 then
        startPt.offRoadToNext = true
        return {
            inst = fInst,
            isRoad = false,
            directYards = directDist,
            totalYards = directDist,
            nodes = { startPt, endPt },
        }
    end

    -- Multi-source, multi-target A* using virtual goal id = 0
    local GOAL_ID = 0
    local goalLookup = {}
    for i = 1, #goals do
        goalLookup[goals[i].idx] = goals[i].dist * OFFROAD_MUL
    end

    local gScore = {}
    local cameFrom = {}
    local closed = {}
    local heap = {}

    for i = 1, #starts do
        local s = starts[i]
        local gs = s.dist * OFFROAD_MUL
        local n = g.nodes[s.idx]
        gScore[s.idx] = gs
        cameFrom[s.idx] = -1 -- virtual start
        HeapPush(heap, gs + Dist2D(n.wx, n.wy, twx, twy), s.idx)
    end

    local foundGoal = false
    while #heap > 0 do
        local cur = HeapPop(heap)
        if not cur then break end
        local u = cur.id
        if u == GOAL_ID then
            foundGoal = true
            break
        end
        if not closed[u] then
            closed[u] = true
            local gu = gScore[u]

            -- Transition to virtual goal if u is a goal snap candidate
            local goalEdge = goalLookup[u]
            if goalEdge then
                local tg = gu + goalEdge
                if not gScore[GOAL_ID] or tg < gScore[GOAL_ID] then
                    gScore[GOAL_ID] = tg
                    cameFrom[GOAL_ID] = u
                    HeapPush(heap, tg, GOAL_ID)
                end
            end

            -- Relax road neighbors
            local edges = g.adj[u]
            for i = 1, #edges do
                local e = edges[i]
                local v = e.to
                if not closed[v] then
                    local tg = gu + e.cost
                    if not gScore[v] or tg < gScore[v] then
                        gScore[v] = tg
                        cameFrom[v] = u
                        local nv = g.nodes[v]
                        HeapPush(heap, tg + Dist2D(nv.wx, nv.wy, twx, twy), v)
                    end
                end
            end
        end
    end

    if not foundGoal then
        startPt.offRoadToNext = true
        return {
            inst = fInst,
            isRoad = false,
            directYards = directDist,
            totalYards = directDist,
            nodes = { startPt, endPt },
        }
    end

    -- Reconstruct road node chain
    local rev = {}
    local cur = cameFrom[GOAL_ID]
    while cur and cur > 0 do
        rev[#rev + 1] = cur
        cur = cameFrom[cur]
    end
    local chain = {}
    for i = #rev, 1, -1 do
        local n = g.nodes[rev[i]]
        chain[#chain + 1] = {
            wx = n.wx,
            wy = n.wy,
            mapId = n.mapId,
            x = n.x,
            y = n.y,
            name = n.name,
            chokepoint = n.chokepoint,
            isRoad = true,
        }
    end

    -- Trim start backtrack: if player is already alongside segment chain[1]->chain[2], merge forward cleanly!
    if #chain >= 2 and not chain[1].chokepoint then
        local a, b = chain[1], chain[2]
        local fx, fy, t, dFoot = ProjectPointToSegment(fwx, fwy, a.wx, a.wy, b.wx, b.wy)
        local dDirectNext = Dist2D(fwx, fwy, b.wx, b.wy)
        local dViaFirst = Dist2D(fwx, fwy, a.wx, a.wy) + Dist2D(a.wx, a.wy, b.wx, b.wy)
        if t > 0.12 and t < 0.92 and dFoot < 420 and (dFoot + Dist2D(fx, fy, b.wx, b.wy)) < dViaFirst then
            -- Replace chain[1] with road merge point right ahead on the road segment
            chain[1] = { wx = fx, wy = fy, mapId = a.mapId, name = b.name, isRoad = true }
        elseif dDirectNext < dViaFirst * 0.95 and Dist2D(fwx, fwy, a.wx, a.wy) < 350 then
            table.remove(chain, 1)
        end
    end

    -- Trim end overshoot: if target is alongside segment chain[k-1]->chain[k], exit onto target cleanly!
    if #chain >= 2 and not chain[#chain].chokepoint then
        local a, b = chain[#chain - 1], chain[#chain]
        local fx, fy, t, dFoot = ProjectPointToSegment(twx, twy, a.wx, a.wy, b.wx, b.wy)
        local dViaLast = Dist2D(a.wx, a.wy, b.wx, b.wy) + Dist2D(b.wx, b.wy, twx, twy)
        if t > 0.08 and t < 0.88 and dFoot < 420 and (Dist2D(a.wx, a.wy, fx, fy) + dFoot) < dViaLast then
            chain[#chain] = { wx = fx, wy = fy, mapId = b.mapId, name = a.name, isRoad = true }
        elseif Dist2D(a.wx, a.wy, twx, twy) < dViaLast * 0.95 and Dist2D(b.wx, b.wy, twx, twy) < 350 then
            table.remove(chain, #chain)
        end
    end

    -- Drop leading/trailing road nodes that are practically on top of start/end (< 35 yd)
    while #chain > 0 and Dist2D(fwx, fwy, chain[1].wx, chain[1].wy) < 35 do
        table.remove(chain, 1)
    end
    while #chain > 0 and Dist2D(twx, twy, chain[#chain].wx, chain[#chain].wy) < 35 do
        table.remove(chain, #chain)
    end

    -- Assemble full polyline: start -> road chain -> end
    local full = { startPt }
    for i = 1, #chain do
        full[#full + 1] = chain[i]
    end
    full[#full + 1] = endPt

    -- Compute actual route yardage and mark off-road approach/exit legs
    local total = 0
    for i = 1, #full - 1 do
        local a, b = full[i], full[i + 1]
        total = total + Dist2D(a.wx, a.wy, b.wx, b.wy)
        a.offRoadToNext = not (a.isRoad and b.isRoad)
    end

    -- Sanity guard: if a same-zone short route ended up > 2.4x longer than direct AND no road leg exists, keep direct
    local hasRoadLeg = (#chain >= 2)
    if not hasRoadLeg and fromMapId == toMapId and total > directDist * 1.35 then
        startPt.offRoadToNext = true
        return {
            inst = fInst,
            isRoad = false,
            directYards = directDist,
            totalYards = directDist,
            nodes = { startPt, endPt },
        }
    end

    return {
        inst = fInst,
        isRoad = (#chain >= 1),
        directYards = directDist,
        totalYards = total,
        nodes = full,
    }
end

-- Helper: remaining yards along route from current player world position (px, py) starting at stepIdx
function RoadGraph.ComputeRemainingYards(route, stepIdx, px, py)
    if type(route) ~= "table" or type(route.nodes) ~= "table" or #route.nodes < 2 then return nil end
    local nodes = route.nodes
    local idx = math.max(2, math.min(#nodes, stepIdx or 2))
    local rem = Dist2D(px, py, nodes[idx].wx, nodes[idx].wy)
    for i = idx, #nodes - 1 do
        rem = rem + Dist2D(nodes[i].wx, nodes[i].wy, nodes[i + 1].wx, nodes[i + 1].wy)
    end
    return rem
end

-- Helper: distance from player (px, py) to current active segment (nodes[stepIdx-1] -> nodes[stepIdx])
function RoadGraph.DistanceToActiveSegment(route, stepIdx, px, py)
    if type(route) ~= "table" or type(route.nodes) ~= "table" or #route.nodes < 2 then return huge end
    local nodes = route.nodes
    local idx = math.max(2, math.min(#nodes, stepIdx or 2))
    local a, b = nodes[idx - 1], nodes[idx]
    local _, _, _, d = ProjectPointToSegment(px, py, a.wx, a.wy, b.wx, b.wy)
    return d
end
