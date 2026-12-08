-- ForeverTale: Dual-Engine Road Navigator, WorldMap/Minimap Route Lines & Exploration Chain (v1.6.2)
-- 100% zero CLEU, zero WorldMapFrame taint, zero idle OnUpdate.
-- Engine 1 (Built-in): Azeroth RoadGraph + A* turn-by-turn arrow + read-only WorldMap & Minimap polylines.
-- Engine 2 (Optional Public API Bridge): Auto-hands off to Polestar / Shortest Path Forever when installed.

local _, AC = ...
local L = AC.L

local Nav = {}
AC.Navigator = Nav

local COMPASS_DIRS = { "东", "东南", "南", "西南", "西", "西北", "北", "东北" }

-- 100% Blizzard WoW Forever 1.60.1.70450 DB2-verified exploration sub-zone coordinates (43 zones, 549 criteria).
-- Derived directly from official Achievement + CriteriaTree + Criteria(Type=43) + WorldMapOverlay + UiMapAssignment.
-- Supports exact O(1) lookup for BOTH zhCN and enUS clients; any future/unlisted sub-zone falls back to C_MapExplorationInfo fog solver.
local EXPLORE_LANDMARKS_RAW = {
    [1411] = { -- 杜隆塔尔 / Durotar (11)
        { "骷髅石", "Skull Rock", 53.6, 12.0 }, { "试炼谷", "Valley of Trials", 44.4, 67.0 },
        { "雷霆山", "Thunder Ridge", 40.7, 24.3 }, { "提拉加德城堡", "Tiragarde Keep", 57.6, 56.1 },
        { "回音群岛", "Echo Isles", 65.4, 84.6 }, { "森金村", "Sen'jin Village", 56.1, 73.0 },
        { "科卡尔峭壁", "Kolkar Crag", 48.9, 79.3 }, { "剃刀岭", "Razor Hill", 54.6, 42.7 },
        { "枯水谷", "Drygulch Ravine", 52.4, 24.7 }, { "奥格瑞玛", "Orgrimmar", 46.9, 5.2 },
        { "钢鬃营地", "Razormane Grounds", 41.2, 43.4 },
    },
    [1412] = { -- 莫高雷 / Mulgore (14)
        { "白鬃石", "Palemane Rock", 34.1, 68.5 }, { "冰蹄水井", "Winterhoof Water Well", 51.9, 68.9 },
        { "雷角水井", "Thunderhorn Water Well", 44.4, 50.0 }, { "金色平原", "The Golden Plains", 49.5, 39.8 },
        { "蛮鬃水井", "Wildmane Water Well", 42.6, 24.3 }, { "草海平原", "The Rolling Plains", 60.4, 68.1 },
        { "巴尔丹挖掘场", "Bael'Dun Digsite", 32.6, 50.7 }, { "红云台地", "Red Cloud Mesa", 46.7, 82.9 },
        { "被破坏的货车", "Ravaged Caravan", 52.0, 52.6 }, { "血蹄村", "Bloodhoof Village", 47.0, 62.4 },
        { "雷霆崖", "Thunder Bluff", 39.4, 36.2 }, { "风怒山", "Windfury Ridge", 50.6, 20.5 },
        { "风险投资公司矿洞", "The Venture Co. Mine", 59.2, 52.1 }, { "赤色石", "Red Rocks", 57.8, 31.6 },
    },
    [1413] = { -- 贫瘠之地 / The Barrens (25)
        { "格罗多姆农场", "Grol'dom Farm", 55.6, 19.1 }, { "石矿洞", "Boulder Lode Mine", 61.9, 6.7 },
        { "巨人旷野", "Field of Giants", 46.2, 70.7 }, { "陶拉祖营地", "Camp Taurajo", 45.7, 61.0 },
        { "前沿哨所", "Far Watch Post", 61.1, 21.3 }, { "棘痕平原", "Bramblescar", 50.6, 58.4 },
        { "无水岭", "The Dry Hills", 39.7, 14.6 }, { "遗忘之池", "The Forgotten Pools", 45.4, 23.6 },
        { "北方城堡", "Northwatch Hold", 61.1, 55.4 }, { "棘齿城", "Ratchet", 62.6, 37.4 },
        { "黑棘山", "Blackthorn Ridge", 41.7, 79.0 }, { "淤泥沼泽", "The Sludge Fen", 55.4, 7.5 },
        { "莫尔杉壁垒", "The Mor'shan Rampart", 47.9, 6.7 }, { "鬼雾峰", "Dreadmist Peak", 48.4, 18.3 },
        { "十字路口", "The Crossroads", 51.6, 28.4 }, { "甜水绿洲", "Lushwater Oasis", 46.7, 38.9 },
        { "阿迦玛戈", "Agama'gor", 43.2, 48.3 }, { "荣耀岗哨", "Honor's Stand", 37.4, 28.4 },
        { "死水绿洲", "The Stagnant Oasis", 55.6, 42.7 }, { "商旅海岸", "The Merchant Coast", 63.6, 45.3 },
        { "巴尔莫丹", "Bael Modan", 47.7, 83.8 }, { "剃刀沼泽", "Razorfen Kraul", 40.9, 88.3 },
        { "剃刀高地", "Razorfen Downs", 48.9, 91.7 }, { "荆棘岭", "Thorn Hill", 56.9, 28.4 },
        { "迅猛龙巢穴", "Raptor Grounds", 55.9, 51.3 },
    },
    [1416] = { -- 奥特兰克山脉 / Alterac Mountains (15)
        { "破碎岭城堡", "Crushridge Hold", 48.4, 41.9 }, { "考兰之匕", "Corrahn's Dagger", 48.2, 83.8 },
        { "雾气湖岸", "Misty Shore", 28.2, 37.8 }, { "洛丹米尔收容所", "Lordamere Internment Camp", 20.5, 85.0 },
        { "达拉然", "Dalaran", 15.2, 65.9 }, { "达伦德农场", "Dandred's Fold", 40.4, 17.2 },
        { "山头营地", "The Headland", 38.9, 90.2 }, { "奥特兰克废墟", "Ruins of Alterac", 39.9, 53.5 },
        { "无草洞", "Growless Cave", 39.7, 69.2 }, { "冰风岗", "Chillwind Point", 82.1, 66.6 },
        { "加文高地", "Gavin's Naze", 30.7, 85.7 }, { "索菲亚高地", "Sofera's Naze", 58.4, 68.9 },
        { "高地", "The Uplands", 56.4, 27.3 }, { "绞刑场", "Gallows' Corner", 50.1, 58.8 },
        { "斯坦恩布莱德", "Strahnbrad", 63.4, 45.3 },
    },
    [1417] = { -- 阿拉希高地 / Arathi Highlands (16)
        { "内禁锢法阵", "Circle of Inner Binding", 36.7, 61.8 }, { "萨多尔大桥", "Thandol Span", 45.9, 83.1 },
        { "枯木村", "Witherbark Village", 66.6, 67.0 }, { "格沙克农场", "Go'Shek Farm", 61.4, 56.5 },
        { "达比雷农场", "Dabyrie's Farmstead", 55.1, 39.7 }, { "外禁锢法阵", "Circle of Outer Binding", 52.6, 52.8 },
        { "索拉丁之墙", "Thoradin's Wall", 17.7, 37.8 }, { "石拳大厅", "Boulderfist Hall", 54.1, 73.7 },
        { "博德戈尔", "Boulder'gor", 37.7, 41.5 }, { "落锤镇", "Hammerfall", 75.1, 36.7 },
        { "法迪尔海湾", "Faldir's Cove", 30.9, 79.7 }, { "避难谷地", "Refuge Pointe", 45.9, 47.2 },
        { "西部禁锢法阵", "Circle of West Binding", 22.2, 25.4 }, { "诺斯弗德农场", "Northfold Manor", 31.7, 31.4 },
        { "激流堡", "Stromgarde Keep", 22.7, 62.1 }, { "东部禁锢法阵", "Circle of East Binding", 63.6, 34.1 },
    },
    [1418] = { -- 荒芜之地 / Badlands (14)
        { "莱瑟罗峡谷", "Lethlor Ravine", 78.3, 50.9 }, { "苦痛堡垒", "Angor Fortress", 42.9, 33.3 },
        { "卡格营地", "Camp Cagg", 13.2, 81.6 }, { "尘风峡谷", "Dustwind Gulch", 62.6, 46.0 },
        { "阿戈莫德的营地", "Agmond's End", 47.2, 74.1 }, { "圣者之陵", "Apocryphan's Rest", 15.7, 61.8 },
        { "漫尘盆地", "The Dustbowl", 30.4, 51.6 }, { "巨牙谷", "Valley of Fangs", 46.4, 56.9 },
        { "造物者遗迹", "The Maker's Terrace", 49.2, 16.5 }, { "柯什营地", "Camp Kosh", 66.1, 22.5 },
        { "铁趾挖掘场", "Hammertoe's Digsite", 56.6, 36.3 }, { "雾气平原", "Mirage Flats", 30.7, 75.2 },
        { "卡加斯", "Kargath", 8.7, 47.5 }, { "博夫营地", "Camp Boff", 61.4, 72.6 },
    },
    [1419] = { -- 诅咒之地 / Blasted Lands (9)
        { "污染者高地", "Rise of the Defiler", 48.7, 29.9 }, { "风暴祭坛", "Altar of Storms", 39.7, 31.8 },
        { "守望堡", "Nethergarde Keep", 64.4, 18.3 }, { "巨槌要塞", "Dreadmaul Hold", 43.2, 14.2 },
        { "盘蛇谷", "Serpent's Coil", 62.9, 33.3 }, { "黑暗之门", "The Dark Portal", 58.4, 56.5 },
        { "巨槌岗哨", "Dreadmaul Post", 50.4, 44.2 }, { "要塞军械库", "Garrison Armory", 55.9, 13.8 },
        { "腐烂之痕", "The Tainted Scar", 37.9, 62.5 },
    },
    [1420] = { -- 提瑞斯法林地 / Tirisfal Glades (16)
        { "丧钟镇", "Deathknell", 34.4, 63.9 }, { "阿加曼德磨坊", "Agamand Mills", 45.2, 36.4 },
        { "布瑞尔", "Brill", 59.6, 55.2 }, { "加伦鬼屋", "Garren's Haunt", 57.8, 38.2 },
        { "巴尼尔农场", "Balnir Farmstead", 72.8, 61.7 }, { "十字军前哨", "Crusader Outpost", 77.9, 51.4 },
        { "耳语花园", "Whispering Gardens", 84.8, 32.9 }, { "噩梦谷", "Nightmare Vale", 47.3, 66.3 },
        { "亡灵壁垒", "The Bulwark", 83.6, 69.6 }, { "炉灰庄园", "Cold Hearth Manor", 53.7, 60.0 },
        { "索利丹农场", "Solliden Farmstead", 36.0, 49.5 }, { "澈水湖", "Brightwater Lake", 68.3, 42.1 },
        { "血色十字军哨岗", "Scarlet Watch Post", 77.8, 32.9 }, { "毒蛛峡谷", "Venomweb Vale", 87.2, 48.5 },
        { "静水池", "Stillwater Pond", 48.0, 51.3 }, { "幽暗城", "Undercity", 61.9, 71.6 },
    },
    [1421] = { -- 银松森林 / Silverpine Forest (15)
        { "北海流谷", "North Tide's Hollow", 40.4, 28.4 }, { "亡者农场", "The Dead Field", 46.4, 21.7 },
        { "埃利姆矿洞", "Deep Elem Mine", 56.1, 48.3 }, { "格雷迈恩之墙", "The Greymane Wall", 46.4, 86.1 },
        { "玛尔丁果园", "Malden's Orchard", 56.6, 10.5 }, { "闪光湖岸", "The Shining Strand", 54.1, 22.8 },
        { "破旧渡口", "The Decrepit Ferry", 55.4, 36.3 }, { "瑟伯切尔", "The Sepulcher", 44.7, 40.8 },
        { "奥森农场", "Olsen's Farthing", 46.9, 53.9 }, { "安伯米尔", "Ambermill", 63.4, 62.9 },
        { "焚木村", "Pyrewood Village", 44.9, 73.7 }, { "粘丝洞", "The Skittering Dark", 37.4, 15.7 },
        { "芬里斯岛", "Fenris Isle", 71.9, 28.8 }, { "影牙城堡", "Shadowfang Keep", 44.2, 66.2 },
        { "博伦的巢穴", "Beren's Peril", 58.9, 72.2 },
    },
    [1422] = { -- 西瘟疫之地 / Western Plaguelands (13)
        { "悔恨岭", "Sorrow Hill", 51.6, 79.3 }, { "索多里尔河", "Thondroril River", 67.6, 38.5 },
        { "北山伐木场", "Northridge Lumber Camp", 47.4, 36.3 }, { "达尔松之泪", "Dalson's Tears", 46.4, 52.8 },
        { "盖罗恩农场", "Gahrron's Withering", 62.9, 57.3 }, { "安多哈尔废墟", "Ruins of Andorhal", 43.7, 69.2 },
        { "达隆米尔湖", "Darrowmere Lake", 68.4, 73.7 }, { "凯尔达隆", "Caer Darrow", 68.9, 75.2 },
        { "嚎哭鬼屋", "The Writhing Haunt", 53.4, 65.5 }, { "费尔斯通农场", "Felstone Field", 37.4, 55.8 },
        { "哭泣之洞", "The Weeping Cave", 65.1, 42.3 }, { "壁炉谷", "Hearthglen", 47.2, 18.0 },
        { "亡灵壁垒", "The Bulwark", 26.4, 58.0 },
    },
    [1423] = { -- 东瘟疫之地 / Eastern Plaguelands (22)
        { "病木林", "Plaguewood", 31.1, 26.6 }, { "米雷达尔湖", "Lake Mereldar", 54.7, 68.3 },
        { "考林路口", "Corin's Crossing", 52.0, 59.6 }, { "达隆郡", "Darrowshire", 34.3, 77.1 },
        { "斯坦索姆", "Stratholme", 26.4, 10.0 }, { "提尔之手", "Tyr's Hand", 74.7, 71.0 },
        { "瘟疫之痕", "Pestilent Scar", 65.0, 52.5 }, { "东墙哨塔", "Eastwall Tower", 59.4, 41.1 },
        { "北谷", "Northdale", 61.9, 24.9 }, { "黑木湖", "Blackwood Lake", 45.1, 41.1 },
        { "祖玛沙尔", "Zul'Mashar", 64.1, 9.4 }, { "奎尔林斯小屋", "Quel'Lithien Lodge", 46.0, 11.1 },
        { "索多里尔河", "Thondroril River", 5.3, 50.5 }, { "墓室", "The Undercroft", 23.9, 72.4 },
        { "北地哨塔", "Northpass Tower", 50.4, 21.8 }, { "圣光之愿礼拜堂", "Light's Hope Chapel", 72.2, 48.8 },
        { "恐惧谷", "Terrordale", 14.3, 25.2 }, { "玛瑞斯农场", "The Marris Stead", 22.4, 62.3 },
        { "皇冠哨塔", "Crown Guard Tower", 33.2, 64.3 }, { "蘑菇谷", "The Fungal Vale", 34.7, 43.0 },
        { "剧毒林地", "The Noxious Glade", 74.2, 33.6 }, { "魔刃之痕", "The Infectis Scar", 45.7, 56.2 },
    },
    [1424] = { -- 希尔斯布莱德丘陵 / Hillsbrad Foothills (12)
        { "南海镇", "Southshore", 49.7, 55.4 }, { "丹加洛克", "Dun Garok", 72.1, 71.5 },
        { "希尔斯布莱德农场", "Hillsbrad Fields", 34.9, 44.9 }, { "赎罪岛", "Purgation Isle", 17.2, 79.7 },
        { "碧玉矿洞", "Azurelode Mine", 26.2, 57.3 }, { "达隆山", "Darrow Hill", 50.9, 33.7 },
        { "塔伦米尔", "Tarren Mill", 61.1, 25.8 }, { "敦霍尔德城堡", "Durnholde Keep", 76.8, 40.8 },
        { "奈杉德哨岗", "Nethander Stead", 63.9, 55.4 }, { "东部海滩", "Eastern Strand", 61.9, 74.5 },
        { "西部海岸", "Western Strand", 35.7, 68.1 }, { "南点哨塔", "Southpoint Tower", 15.5, 46.0 },
    },
    [1425] = { -- 辛特兰 / The Hinterlands (14)
        { "隐匿石", "Skulk Rock", 59.1, 43.0 }, { "望海崖", "The Overlook Cliffs", 79.3, 68.9 },
        { "亚戈瓦萨", "Agol'watha", 49.7, 37.1 }, { "沙德拉洛", "Shadra'Alor", 34.7, 71.5 },
        { "奎尔丹尼小屋", "Quel'Danil Lodge", 31.4, 43.0 }, { "瑟拉丹", "Seradane", 64.1, 25.4 },
        { "毒雾峡谷", "Plaguemist Ravine", 22.7, 38.2 }, { "沙尔瓦萨", "Shaol'watha", 70.1, 50.5 },
        { "鹰巢山", "Aerie Peak", 14.7, 50.5 }, { "西利瓦萨", "Hiri'watha", 28.2, 61.8 },
        { "爬虫废墟", "The Creeping Ruin", 50.1, 53.5 }, { "祖尔祭坛", "The Altar of Zul", 48.7, 66.2 },
        { "辛萨罗", "Jintha'Alor", 62.4, 69.6 }, { "瓦罗温湖", "Valorwind Lake", 40.2, 58.4 },
    },
    [1426] = { -- 丹莫罗 / Dun Morogh (18)
        { "雾松避难所", "Misty Pine Refuge", 57.4, 42.7 }, { "涌冰湖", "Iceflow Lake", 34.9, 38.5 },
        { "盔枕湖", "Helm's Bed Lake", 76.8, 54.3 }, { "闪光岭", "Shimmer Ridge", 40.9, 40.0 },
        { "安威玛尔", "Anvilmar", 26.4, 75.2 }, { "寒风峡谷", "Chill Breeze Valley", 35.9, 53.1 },
        { "卡拉诺斯", "Kharanos", 48.5, 59.0 }, { "冻土岭", "The Tundrid Hills", 59.9, 57.3 },
        { "冻石农场", "Amberstill Ranch", 63.4, 50.5 }, { "寒脊山小径", "Coldridge Pass", 34.9, 68.1 },
        { "古博拉采掘场", "Gol'Bolar Quarry", 68.6, 57.6 }, { "北门哨岗", "North Gate Outpost", 82.8, 37.8 },
        { "霜鬃巨魔要塞", "Frostmane Hold", 28.2, 51.6 }, { "烈酒村", "Brewnall Village", 30.4, 46.0 },
        { "灰色洞穴", "The Grizzled Den", 40.9, 58.0 }, { "诺莫瑞根", "Gnomeregan", 24.2, 38.2 },
        { "铁炉堡大门", "Gates of Ironforge", 49.4, 37.4 }, { "南门哨岗", "South Gate Outpost", 85.3, 50.9 },
    },
    [1427] = { -- 灼热峡谷 / Searing Gorge (7)
        { "观火岭", "Firewatch Ridge", 27.9, 33.7 }, { "尘火谷", "Dustfire Valley", 67.4, 29.2 },
        { "煤渣挖掘场", "Grimesilt Dig Site", 64.9, 58.8 }, { "制皮匠营地", "Tanner Camp", 69.4, 76.3 },
        { "大熔炉", "The Cauldron", 46.2, 49.4 }, { "黑炭谷", "Blackchar Cave", 23.0, 73.4 },
        { "灰烬之海", "The Sea of Cinders", 44.9, 84.2 },
    },
    [1428] = { -- 燃烧平原 / Burning Steppes (10)
        { "德拉考达尔", "Draco'dar", 27.9, 65.5 }, { "黑石小径", "Blackrock Pass", 75.1, 68.5 },
        { "灰烬之柱", "The Pillar of Ash", 50.1, 56.5 }, { "风暴祭坛", "Altar of Storms", 15.7, 32.2 },
        { "黑石山", "Blackrock Mountain", 29.9, 31.8 }, { "龙翼小径", "Terror Wing Path", 88.6, 35.9 },
        { "索瑞森废墟", "Ruins of Thaurissan", 65.1, 34.4 }, { "巨槌石", "Dreadmaul Rock", 81.3, 41.5 },
        { "摩根的岗哨", "Morgan's Vigil", 88.6, 64.7 }, { "黑石要塞", "Blackrock Stronghold", 43.7, 35.2 },
    },
    [1429] = { -- 艾尔文森林 / Elwynn Forest (12)
        { "山巅之塔", "Ridgepoint Tower", 85.1, 80.5 }, { "东谷伐木场", "Eastvale Logging Camp", 83.6, 66.2 },
        { "杰罗德码头", "Jerod's Landing", 53.6, 83.1 }, { "北郡山谷", "Northshire Valley", 51.1, 42.3 },
        { "暴风城", "Stormwind City", 24.2, 35.6 }, { "林边空地", "Forest's Edge", 25.0, 81.6 },
        { "阿祖拉之塔", "Tower of Azora", 67.6, 66.6 }, { "布莱克威尔南瓜田", "Brackwell Pumpkin Patch", 67.4, 79.3 },
        { "水晶湖", "Crystal Lake", 52.6, 64.0 }, { "石碑湖", "Stone Cairn Lake", 75.1, 49.8 },
        { "闪金镇", "Goldshire", 41.2, 64.7 }, { "法戈第矿洞", "Fargodeep Mine", 38.4, 84.2 },
    },
    [1430] = { -- 逆风小径 / Deadwind Pass (3)
        { "死者十字", "Deadman's Crossing", 45.2, 35.9 }, { "罪恶谷", "The Vice", 58.6, 64.7 },
        { "卡拉赞", "Karazhan", 42.7, 68.9 },
    },
    [1431] = { -- 暮色森林 / Duskwood (13)
        { "黎明森林", "Twilight Grove", 47.7, 40.4 }, { "密斯特曼托庄园", "Manor Mistmantle", 74.4, 33.7 },
        { "夜色镇", "Darkshire", 77.1, 44.9 }, { "寂静河岸", "The Hushed Bank", 10.0, 44.5 },
        { "沃古尔食人魔山", "Vul'Gol Ogre Mound", 36.2, 73.4 }, { "约根农场", "The Yorgen Farmstead", 49.2, 73.4 },
        { "阳光树林", "Brightwood Grove", 62.6, 40.8 }, { "静谧花园墓场", "Tranquil Gardens Cemetery", 80.1, 70.0 },
        { "暗色河滩", "The Darkened Bank", 54.6, 21.3 }, { "腐草农场", "Addle's Stead", 21.7, 69.2 },
        { "乌鸦岭", "Raven Hill", 20.7, 56.1 }, { "乌鸦岭墓地", "Raven Hill Cemetery", 20.2, 41.9 },
        { "烂果园", "The Rotting Orchard", 64.1, 73.0 },
    },
    [1432] = { -- 洛克莫丹 / Loch Modan (11)
        { "铁环挖掘场", "Ironband's Excavation Site", 69.4, 65.5 }, { "灰爪山", "Grizzlepaw Ridge", 45.2, 68.9 },
        { "北门小径", "North Gate Pass", 22.5, 15.3 }, { "巨石水坝", "Stonewrought Dam", 47.9, 12.7 },
        { "旅行者营地", "The Farstrider Lodge", 83.1, 62.9 }, { "莫格罗什要塞", "Mo'grosh Stronghold", 70.9, 25.1 },
        { "洛克湖", "The Loch", 50.1, 42.3 }, { "塞尔萨玛", "Thelsamar", 34.9, 46.0 },
        { "碎石怪之谷", "Stonesplinter Valley", 34.9, 77.8 }, { "国王谷", "Valley of Kings", 20.5, 73.7 },
        { "银泉矿洞", "Silver Stream Mine", 34.4, 21.7 },
    },
    [1433] = { -- 赤脊山 / Redridge Mountains (11)
        { "止水湖", "Lake Everstill", 42.0, 59.8 }, { "加拉德尔山谷", "Galardell Valley", 71.1, 42.0 },
        { "石堡瀑布", "Stonewatch Falls", 73.2, 67.2 }, { "石堡", "Stonewatch", 62.3, 56.9 },
        { "湖畔镇", "Lakeshire", 21.4, 45.3 }, { "三角路口", "Three Corners", 11.9, 73.3 },
        { "撕裂者营地", "Render's Camp", 34.1, 14.7 }, { "奥瑟尔伐木场", "Alther's Mill", 47.9, 42.7 },
        { "湖边大道", "Lakeridge Highway", 37.3, 76.9 }, { "赤脊峡谷", "Redridge Canyons", 23.4, 28.7 },
        { "撕裂者山谷", "Render's Valley", 70.4, 79.1 },
    },
    [1434] = { -- 荆棘谷 / Stranglethorn Vale (27)
        { "纳菲瑞提湖", "Lake Nazferiti", 40.4, 18.7 }, { "藏宝海湾", "Booty Bay", 26.2, 74.1 },
        { "血帆营地", "Bloodsail Compound", 26.9, 53.5 }, { "祖玛维废墟", "Ruins of Zul'Mamwe", 46.7, 42.3 },
        { "卡莱废墟", "Kal'ai Ruins", 34.4, 21.0 }, { "哈圭罗岛", "Jaguero Isle", 38.9, 82.3 },
        { "阿博拉兹废墟", "Ruins of Aboraz", 39.7, 59.1 }, { "巴里亚曼废墟", "Balia'mah Ruins", 41.7, 31.1 },
        { "米扎废墟", "Mizjah Ruins", 36.9, 29.6 }, { "风险投资公司营地", "Venture Co. Base Camp", 44.2, 19.8 },
        { "巴拉尔废墟", "Bal'lal Ruins", 29.4, 19.8 }, { "暗礁海", "The Vile Reef", 24.2, 27.7 },
        { "祖尔格拉布", "Zul'Gurub", 59.9, 18.7 }, { "祖丹亚废墟", "Zuuldaia Ruins", 21.2, 15.0 },
        { "库尔森的营地", "Kurzen's Compound", 45.4, 9.4 }, { "水晶矿洞", "Crystalvein Mine", 40.9, 50.5 },
        { "奈辛瓦里远征队营地", "Nesingwary's Expedition", 34.2, 13.1 }, { "反抗军营地", "Rebel Camp", 37.4, 5.6 },
        { "古拉巴什竞技场", "Gurubashi Arena", 29.4, 44.2 }, { "祖昆达废墟", "Ruins of Zul'Kunda", 25.9, 12.4 },
        { "格罗姆高营地", "Grom'gol Base Camp", 31.7, 27.3 }, { "赞塔加废墟", "Ziata'jai Ruins", 40.7, 41.2 },
        { "蛮荒海岸", "Wild Shore", 32.4, 79.3 }, { "纳克迈尼圣泉", "Nek'mani Wellspring", 25.7, 62.5 },
        { "薄雾谷", "Mistvale Valley", 33.7, 64.4 }, { "朱布瓦尔废墟", "Ruins of Jubuwal", 35.7, 51.6 },
        { "莫什奥格食人魔山", "Mosh'Ogg Ogre Mound", 49.4, 29.9 },
    },
    [1435] = { -- 悲伤沼泽 / Swamp of Sorrows (11)
        { "雄鹿沼泽", "Stagalbog", 70.4, 79.0 }, { "流沙泥潭", "The Shifting Mire", 43.9, 34.8 },
        { "迷雾谷", "Misty Valley", 13.2, 35.9 }, { "避难营", "The Harborage", 27.7, 35.9 },
        { "断矛路口", "Splinterspear Junction", 24.5, 52.4 }, { "泪水之池", "Pool of Tears", 71.1, 52.8 },
        { "农田避难所", "Fallow Sanctuary", 65.1, 22.5 }, { "伊萨里奥斯的洞穴", "Itharius's Cave", 15.0, 62.9 },
        { "斯通纳德", "Stonard", 47.7, 55.0 }, { "忧伤湿地", "Sorrowmurk", 83.8, 46.4 },
        { "芦苇海滩", "Misty Reed Strand", 88.3, 52.8 },
    },
    [1436] = { -- 西部荒野 / Westfall (14)
        { "月溪镇", "Moonbrook", 44.2, 65.5 }, { "摩尔森农场", "The Molsen Farm", 44.9, 36.3 },
        { "金海岸矿洞", "Gold Coast Quarry", 31.4, 41.5 }, { "哨兵岭", "Sentinel Hill", 55.9, 49.8 },
        { "贾森农场", "The Jansen Stead", 56.6, 17.6 }, { "詹戈洛德矿洞", "Jangolode Mine", 44.7, 24.3 },
        { "西部荒野灯塔", "Westfall Lighthouse", 31.9, 86.1 }, { "尘埃平原", "The Dust Plains", 63.4, 72.6 },
        { "阿历克斯顿农场", "Alexston Farmstead", 38.2, 52.4 }, { "萨丁农场", "Saldean's Farm", 55.4, 32.6 },
        { "死亡农地", "The Dead Acre", 62.4, 61.4 }, { "匕首岭", "The Dagger Hills", 46.9, 79.0 },
        { "迪蒙特荒野", "Demont's Place", 31.2, 69.6 }, { "法布隆南瓜农场", "Furlbrow's Pumpkin Farm", 50.9, 21.3 },
    },
    [1437] = { -- 湿地 / Wetlands (15)
        { "盐沫沼泽", "Saltspray Glen", 34.2, 24.3 }, { "铁须之墓", "Ironbeard's Tomb", 44.7, 31.1 },
        { "恐龙岭", "Raptor Ridge", 72.1, 38.2 }, { "维尔加挖掘场", "Whelgar's Excavation Site", 35.9, 49.0 },
        { "黑水沼泽", "Black Channel Marsh", 20.0, 49.0 }, { "日落沼泽", "Sundown Marsh", 23.2, 28.4 },
        { "丹莫德", "Dun Modr", 49.4, 16.8 }, { "丹奥加兹", "Dun Algaz", 56.4, 68.9 },
        { "绿带草地", "The Green Belt", 53.6, 36.7 }, { "藓皮沼泽", "Mosshide Fen", 61.9, 54.6 },
        { "蓝鳃沼泽", "Bluegill Marsh", 19.2, 36.3 }, { "怒牙营地", "Angerfang Encampment", 47.4, 48.3 },
        { "格瑞姆巴托", "Grim Batol", 81.8, 63.6 }, { "米奈希尔港", "Menethil Harbor", 10.2, 56.9 },
        { "恶铁岭", "Direforge Hill", 60.6, 32.6 },
    },
    [1438] = { -- 泰达希尔 / Teldrassil (11)
        { "鲁瑟兰村", "Rut'theran Village", 55.6, 90.9 }, { "阿里斯瑞恩之池", "Pools of Arlithrien", 40.4, 63.6 },
        { "奥拉密斯湖", "Lake Al'Ameth", 57.6, 71.1 }, { "幽影谷", "Shadowglen", 59.6, 40.0 },
        { "班尼希尔山谷", "Ban'ethil Hollow", 46.4, 57.3 }, { "多兰纳尔", "Dolanaar", 55.1, 56.9 },
        { "星风村", "Starbreeze Village", 65.6, 57.6 }, { "神谕林地", "The Oracle Glade", 37.9, 36.3 },
        { "涌泉湖", "Wellspring Lake", 46.9, 35.6 }, { "达纳苏斯", "Darnassus", 27.4, 57.6 },
        { "瘤背堡", "Gnarlpine Hold", 43.9, 74.9 },
    },
    [1439] = { -- 黑海岸 / Darkshore (9)
        { "巴莎兰", "Bashal'Aran", 44.9, 36.3 }, { "玛塞斯特拉废墟", "Ruins of Mathystra", 58.6, 16.5 },
        { "雷姆塔维尔挖掘场", "Remtravel's Excavation", 34.9, 85.3 }, { "奥伯丁", "Auberdine", 39.2, 43.8 },
        { "奥萨拉克斯之塔", "Tower of Althalaxx", 56.4, 26.2 }, { "亚米萨兰", "Ameth'Aran", 42.7, 57.6 },
        { "主宰之剑", "The Master's Glaive", 41.4, 88.7 }, { "壁泉河", "Cliffspring River", 53.6, 33.3 },
        { "古树之林", "Grove of the Ancients", 42.9, 77.1 },
    },
    [1440] = { -- 灰谷 / Ashenvale (18)
        { "蓟皮村", "Thistlefur Village", 36.9, 36.7 }, { "阿斯特兰纳", "Astranaar", 37.2, 51.6 },
        { "艾森娜神殿", "The Shrine of Aessina", 22.2, 52.8 }, { "星尘废墟", "The Ruins of Stardust", 33.4, 67.4 },
        { "密斯特拉湖", "Mystral Lake", 49.4, 73.4 }, { "萨提纳尔", "Satyrnaar", 81.8, 48.3 },
        { "大树荫", "Bough Shadow", 93.8, 36.3 }, { "战歌伐木营地", "Warsong Lumber Camp", 91.1, 59.1 },
        { "火痕神殿", "Fire Scar Shrine", 26.7, 63.6 }, { "伊瑞斯湖", "Iris Lake", 46.4, 46.8 },
        { "碎木岗哨", "Splintertree Post", 71.6, 59.1 }, { "狼嚎谷", "The Howling Vale", 56.1, 37.1 },
        { "法拉希姆湖", "Lake Falathim", 20.5, 40.4 }, { "坠星湖", "Fallen Sky Lake", 69.1, 82.0 },
        { "梅伊瑟娜岗哨", "Maestra's Post", 29.2, 25.8 }, { "林中树居", "Raynewood Retreat", 60.9, 51.6 },
        { "冥火岭", "Felfire Hill", 83.1, 77.5 }, { "佐拉姆海岸", "The Zoram Strand", 13.0, 22.1 },
    },
    [1441] = { -- 千针石林 / Thousand Needles (9)
        { "黑云峰", "Darkcloud Pinnacle", 34.9, 36.3 }, { "尖啸峡谷", "The Screeching Canyon", 30.7, 47.5 },
        { "裂蹄峭壁", "Splithoof Crag", 47.9, 41.2 }, { "风巢", "Highperch", 13.5, 34.1 },
        { "升降梯", "The Great Lift", 32.2, 22.5 }, { "风裂峡谷", "Windbreak Canyon", 62.4, 55.0 },
        { "闪光平原", "The Shimmering Flats", 78.3, 73.0 }, { "伊索克营地", "Camp E'thok", 16.2, 17.6 },
        { "乱风岗", "Freewind Post", 46.2, 52.8 },
    },
    [1442] = { -- 石爪山脉 / Stonetalon Mountains (11)
        { "恐怖图腾岗哨", "Grimtotem Post", 75.6, 86.8 }, { "滚岩峡谷", "Boulderslide Ravine", 64.9, 92.8 },
        { "暗色湖", "Mirkfallon Lake", 49.2, 40.8 }, { "焦炭谷", "The Charred Vale", 31.9, 67.0 },
        { "阿帕拉耶营地", "Camp Aparaje", 77.3, 92.4 }, { "希塞尔山谷", "Sishir Canyon", 54.4, 74.9 },
        { "狂风峭壁", "Windshear Crag", 69.9, 50.5 }, { "烈日石居", "Sun Rock Retreat", 46.4, 58.4 },
        { "蛛网小径", "Webwinder Path", 60.4, 68.5 }, { "玛拉卡金", "Malaka'jin", 72.9, 94.7 },
        { "石爪峰", "Stonetalon Peak", 37.2, 13.5 },
    },
    [1443] = { -- 凄凉之地 / Desolace (15)
        { "尼耶尔前哨站", "Nijel's Point", 64.9, 9.4 }, { "萨格隆", "Sargeron", 75.8, 22.8 },
        { "雷斧堡垒", "Thunder Axe Fortress", 54.4, 28.1 }, { "考米克小屋", "Kormek's Hut", 64.4, 40.4 },
        { "科尔卡村", "Kolkar Village", 74.4, 48.7 }, { "长矛谷", "Valley of Spears", 33.2, 52.0 },
        { "玛诺洛克集会所", "Mannoroc Coven", 53.4, 79.3 }, { "艾瑟雷索", "Ethel Rethor", 40.9, 30.7 },
        { "科多兽坟场", "Kodo Graveyard", 50.6, 58.0 }, { "破影峡谷", "Shadowbreak Ravine", 80.3, 79.3 },
        { "拉纳加尔岛", "Ranazjar Isle", 28.9, 8.2 }, { "塔迪萨兰", "Tethris Aran", 54.4, 12.4 },
        { "葬影村", "Shadowprey Village", 25.4, 70.4 }, { "吉尔吉斯村", "Gelkis Village", 38.4, 89.1 },
        { "玛格拉姆村", "Magram Village", 71.1, 73.0 },
    },
    [1444] = { -- 菲拉斯 / Feralas (16)
        { "恐怖图腾营地", "Grimtotem Compound", 67.9, 40.4 }, { "厄运之槌", "Dire Maul", 58.9, 41.9 },
        { "痛苦深渊", "The Writhing Deep", 72.9, 61.0 }, { "深痕谷", "Feral Scar Vale", 54.4, 56.9 },
        { "梦境之树", "Dream Bough", 51.4, 10.1 }, { "被遗忘的海岸", "The Forgotten Coast", 46.4, 62.1 },
        { "伊斯迪尔废墟", "Ruins of Isildien", 61.4, 67.0 }, { "恐怖之岛", "Isle of Dread", 29.7, 79.0 },
        { "低地荒野", "Lower Wilds", 86.1, 43.0 }, { "莫沙彻营地", "Camp Mojache", 75.3, 42.3 },
        { "鸦风废墟", "Ruins of Ravenwind", 39.7, 10.9 }, { "奥奈罗斯", "Oneiros", 54.6, 16.8 },
        { "乱羽高地", "Frayfeather Highlands", 53.6, 71.1 }, { "戈杜尼前哨站", "Gordunni Outpost", 77.3, 31.1 },
        { "萨尔多岛", "Sardor Isle", 30.2, 50.1 }, { "双塔山", "The Twin Colossals", 47.2, 25.4 },
    },
    [1445] = { -- 尘泥沼泽 / Dustwallow Marsh (7)
        { "蕨墙村", "Brackenwall Village", 36.9, 22.8 }, { "泥潭沼泽", "The Quagmire", 44.4, 48.7 },
        { "奥卡兹岛", "Alcaz Island", 75.6, 17.6 }, { "火焰洞穴", "The Den of Flame", 36.9, 61.4 },
        { "塞拉摩岛", "Theramore Isle", 68.1, 51.3 }, { "女巫岭", "Witch Hill", 53.9, 22.8 },
        { "巨龙沼泽", "Wyrmbog", 52.6, 75.2 },
    },
    [1446] = { -- 塔纳利斯 / Tanaris (20)
        { "破碎石柱", "Broken Pillar", 53.1, 45.7 }, { "南月废墟", "Southmoon Ruins", 40.2, 71.5 },
        { "观察者之谷", "Valley of the Watchers", 36.9, 80.5 }, { "热影废墟", "Noonshade Ruins", 59.9, 24.7 },
        { "落帆海湾", "Lost Rigger Cove", 71.6, 47.2 }, { "腐化之巢", "The Noxious Lair", 34.7, 45.7 },
        { "砂槌营地", "Dunemaul Compound", 41.9, 56.1 }, { "大裂口", "The Gaping Chasm", 54.4, 70.7 },
        { "清泉平原", "Waterspring Field", 59.6, 37.8 }, { "灌木谷", "Thistleshrub Valley", 30.7, 62.5 },
        { "祖尔法拉克", "Zul'Farrak", 37.4, 12.7 }, { "天涯海滩", "Land's End Beach", 54.9, 91.7 },
        { "热砂港", "Steamwheedle Port", 66.9, 21.3 }, { "东月废墟", "Eastmoon Ruins", 46.7, 65.1 },
        { "流沙岗哨", "Sandsorrow Watch", 39.9, 28.4 }, { "深沙平原", "Abyssal Sands", 45.7, 42.7 },
        { "塔纳利斯南海", "Southbreak Shore", 62.4, 59.5 }, { "加基森", "Gadgetzan", 51.1, 27.3 },
        { "萨拉辛之穴", "Zalashji's Den", 66.9, 33.3 }, { "时光之穴", "Caverns of Time", 64.1, 49.4 },
    },
    [1447] = { -- 艾萨拉 / Azshara (19)
        { "影歌神殿", "Shadowsong Shrine", 17.5, 74.9 }, { "雷加什营地", "Legash Encampment", 57.9, 18.0 },
        { "乌索兰", "Ursolan", 46.9, 28.4 }, { "木喉要塞", "Timbermaw Hold", 37.2, 33.3 },
        { "瓦罗莫克", "Valormok", 21.5, 50.5 }, { "拉文凯斯雕像", "Ravencrest Monument", 70.6, 85.0 },
        { "凄凉山", "Forlorn Ridge", 29.4, 71.5 }, { "破碎海岸", "The Shattered Strand", 45.7, 46.0 },
        { "锯齿暗礁", "Jagged Reef", 63.9, 11.2 }, { "南山海滩", "Southridge Beach", 58.4, 71.9 },
        { "风暴海湾", "Bay of Storms", 58.9, 54.6 }, { "痛苦海岸", "Bitter Reaches", 76.6, 19.5 },
        { "萨拉斯营地", "Thalassian Base Camp", 60.9, 28.8 }, { "埃达拉之塔", "Tower of Eldara", 88.3, 30.3 },
        { "亚考兰神殿", "Temple of Arkkoran", 76.6, 41.2 }, { "哈达尔营地", "Haldarr Encampment", 20.7, 60.3 },
        { "埃达拉斯废墟", "Ruins of Eldarath", 36.7, 54.3 }, { "门纳尔湖", "Lake Mennar", 43.2, 80.1 },
        { "废墟海岸", "The Ruined Reaches", 58.1, 91.7 },
    },
    [1448] = { -- 费伍德森林 / Felwood (12)
        { "血毒瀑布", "Bloodvenom Falls", 42.4, 48.7 }, { "碧火小径", "Jadefire Run", 41.2, 18.0 },
        { "加德纳尔", "Jaedenar", 36.4, 59.9 }, { "翡翠圣地", "Emerald Sanctuary", 51.6, 79.7 },
        { "死木村", "Deadwood Village", 49.2, 91.3 }, { "摩罗萨兰", "Morlos'Aran", 57.6, 87.9 },
        { "铁木森林", "Irontree Woods", 50.1, 23.6 }, { "克斯特拉斯废墟", "Ruins of Constellas", 37.9, 69.2 },
        { "魔爪村", "Felpaw Village", 63.4, 10.9 }, { "刺枝林地", "Talonbranch Glade", 62.1, 24.3 },
        { "碎痕谷", "Shatter Scar Vale", 42.2, 35.2 }, { "碧火谷", "Jadefire Glen", 41.2, 82.7 },
    },
    [1449] = { -- 安戈洛环形山 / Un'Goro Crater (7)
        { "恐惧小道", "Terror Run", 37.2, 74.1 }, { "葛拉卡温泉", "Golakka Hot Springs", 30.2, 50.1 },
        { "巨痕谷", "The Slithering Scar", 51.6, 80.1 }, { "沼泽地", "The Marshlands", 69.6, 63.2 },
        { "火羽山", "Fire Plume Ridge", 50.4, 49.8 }, { "拉卡利油沼", "Lakkari Tar Pits", 50.6, 20.6 },
        { "铁石高原", "Ironstone Plateau", 72.4, 34.8 },
    },
    [1450] = { -- 月光林地 / Moonglade (1)
        { "月神湖", "Lake Elune'ara", 50.6, 54.6 },
    },
    [1451] = { -- 希利苏斯 / Silithus (6)
        { "塞纳里奥要塞", "Cenarion Hold", 50.6, 37.4 }, { "勇士之墓", "Valor's Rest", 62.4, 53.1 },
        { "水晶谷", "The Crystal Vale", 23.2, 17.6 }, { "甲虫之墙", "The Scarab Wall", 28.9, 95.1 },
        { "佐拉虫巢", "Hive'Zora", 24.7, 58.4 }, { "雷戈虫巢", "Hive'Regal", 57.1, 80.5 },
    },
    [1452] = { -- 冬泉谷 / Winterspring (13)
        { "坠星村", "Starfall Village", 49.7, 28.4 }, { "凯斯利尔湖", "Lake Kel'Theril", 53.1, 43.4 },
        { "冰蓟岭", "Ice Thistle Hills", 68.1, 45.7 }, { "枭翼树丛", "Owl Wing Thicket", 65.4, 61.8 },
        { "暗语峡谷", "Darkwhisper Gorge", 57.9, 83.1 }, { "冰火温泉", "Frostfire Hot Springs", 33.4, 36.7 },
        { "木喉岗哨", "Timbermaw Post", 40.2, 43.4 }, { "霜语峡谷", "Frostwhisper Gorge", 61.9, 68.5 },
        { "寒水村", "Winterfall Village", 68.4, 36.7 }, { "霜刀石", "Frostsaber Rock", 49.4, 12.7 },
        { "隐秘小林", "The Hidden Grove", 64.6, 17.2 }, { "麦索瑞尔", "Mazthoril", 58.4, 58.0 },
        { "永望镇", "Everlook", 60.9, 37.8 },
    },
    [2482] = { -- 海加尔山 / Mount Hyjal (9)
        { "宁静摇篮", "Cradle of Tranquility", 33.8, 42.3 }, { "达尔苟", "Dae'gun", 54.4, 37.3 },
        { "长者之野", "Elderwild", 13.9, 49.9 }, { "邪血伤痕", "Felblood Scar", 46.2, 76.8 },
        { "玛洛恩庇护所", "Malorne's Retreat", 28.8, 70.6 }, { "悲泣之眠", "Mourning's Rest", 24.2, 52.7 },
        { "艾维娜圣殿", "Shrine of Aviana", 50.6, 59.1 }, { "永恒之巅", "Summit of Eternity", 78.4, 35.2 },
        { "污染山麓", "Tainted Foothills", 70.6, 73.0 },
    },
    [2548] = { -- 河林 / Riverglades (12)
        { "博尔德罗克", "Bolder'ok", 65.7, 16.4 }, { "刺毛丘陵", "Bristle Hills", 27.3, 62.6 },
        { "法霍德要塞", "Farholde Keep", 64.8, 82.9 }, { "草甸溪", "Meadowsbrook", 44.8, 81.0 },
        { "爆破引线港", "Powderfuse Port", 76.5, 51.8 }, { "洛格玛", "Rog'mar", 58.7, 46.0 },
        { "阳光林地", "Sunnyglade", 46.1, 51.3 }, { "泰拉尔之望", "Terral's Watch", 60.0, 64.3 },
        { "特纳的伐木场", "Turner's Logging Camp", 38.1, 61.0 }, { "暮光之帷", "Twilight's Shroud", 27.5, 43.9 },
        { "惠勒的垦野", "Wheeler's Grange", 54.2, 77.6 }, { "迎风庄园", "Windstead", 76.2, 34.2 },
    },
    [2652] = { -- 辛德拉 / Shen'dralas (6)
        { "刺背避难所", "Bristleback Retreat", 74.9, 31.1 }, { "暮影瞰台", "Evenshade's Overlook", 30.7, 49.2 },
        { "荒弃花园", "Forlorn Gardens", 72.7, 73.1 }, { "玛格拉姆前线", "Magram Front", 62.2, 55.3 },
        { "流放者隐匿处", "Outcast Hideaway", 29.6, 77.1 }, { "白骨之谷", "Valley of Bones", 39.0, 25.7 },
    },
}

-- Build dual-language (zhCN + enUS + lowercase) fast lookup index lazily on first use
-- (avoids allocating ~2,200 hash entries at cold load when player never opens explore navigation!)
local EXPLORE_LANDMARKS = nil
local EXPLORE_LANDMARKS_LOW = nil

local function EnsureExploreIndex()
    if EXPLORE_LANDMARKS then
        return EXPLORE_LANDMARKS, EXPLORE_LANDMARKS_LOW
    end
    EXPLORE_LANDMARKS = {}
    EXPLORE_LANDMARKS_LOW = {}
    for mid, list in pairs(EXPLORE_LANDMARKS_RAW) do
        local exact, low = {}, {}
        for i = 1, #list do
            local e = list[i]
            if e[1] and e[1] ~= "" then
                exact[e[1]] = e
                low[e[1]:lower()] = e
            end
            if e[2] and e[2] ~= "" then
                exact[e[2]] = e
                low[e[2]:lower()] = e
            end
        end
        EXPLORE_LANDMARKS[mid] = exact
        EXPLORE_LANDMARKS_LOW[mid] = low
    end
    return EXPLORE_LANDMARKS, EXPLORE_LANDMARKS_LOW
end

function Nav.GetExploreLandmarksRaw()
    return EXPLORE_LANDMARKS_RAW
end

local mapIdToZoneKey = nil
local function ResolveZoneKeyFromMapID(mapId)
    if not mapId or mapId <= 0 then return nil end
    if not mapIdToZoneKey then
        mapIdToZoneKey = {}
        if AC.AtlasData and type(AC.AtlasData.CLASSIC_ZONE_MAP_IDS) == "table" then
            for zKey, mid in pairs(AC.AtlasData.CLASSIC_ZONE_MAP_IDS) do
                mapIdToZoneKey[mid] = zKey
            end
        end
    end
    if mapIdToZoneKey[mapId] then
        return mapIdToZoneKey[mapId]
    end
    if C_Map and type(C_Map.GetMapInfo) == "function" then
        local info = AC.SafeCall(C_Map.GetMapInfo, mapId)
        local nm = type(info) == "table" and AC.SafeString(info.name, "") or ""
        if nm ~= "" then
            local canon = (AC.AtlasData and AC.AtlasData.ResolveCanonicalKey)
                and AC.AtlasData.ResolveCanonicalKey(nm) or nm
            mapIdToZoneKey[mapId] = canon
            return canon
        end
    end
    return nil
end
Nav.ResolveZoneKeyFromMapID = ResolveZoneKeyFromMapID

local function GetCurrentPlayerCoord(targetMapId)
    if not (C_Map and type(C_Map.GetBestMapForUnit) == "function" and type(C_Map.GetPlayerMapPosition) == "function") then
        return nil, nil, nil
    end
    local curMap = AC.SafeNumber(AC.SafeCall(C_Map.GetBestMapForUnit, "player"), 0)
    if curMap <= 0 then return nil, nil, nil end
    local checkMap = targetMapId or curMap
    local pos = AC.SafeCall(C_Map.GetPlayerMapPosition, checkMap, "player")
    if type(pos) == "table" and type(pos.GetXY) == "function" then
        local ok, px, py = pcall(pos.GetXY, pos)
        if ok and type(px) == "number" and type(py) == "number" and (px > 0 or py > 0) then
            return curMap, px * 100, py * 100
        end
    end
    return curMap, nil, nil
end

local function ComputeDirectionLabel(dx, dy)
    -- Screen coords: +dx = East, +dy = South
    local angle = math.atan2(dy, dx) -- radians, 0 = East, pi/2 = South
    local deg = math.deg(angle)
    if deg < 0 then deg = deg + 360 end
    local idx = (math.floor((deg + 22.5) / 45) % 8) + 1
    return L[COMPASS_DIRS[idx]] or COMPASS_DIRS[idx]
end

-- Dynamic unexplored fog centroid finder using native C_MapExplorationInfo.GetExploredMapTextures!
-- Works for ALL 43 zones, including brand-new WoW Forever 1.60.1 zones (河林 / 海加尔山 / 辛德拉)!
function Nav.FindUnexploredFogPoints(mapId)
    if not mapId or mapId <= 0 then return {} end
    if not (C_Map and type(C_Map.GetMapArtLayers) == "function"
        and C_MapExplorationInfo and type(C_MapExplorationInfo.GetExploredMapTextures) == "function") then
        return {}
    end
    local okL, layers = pcall(C_Map.GetMapArtLayers, mapId)
    local layer = okL and type(layers) == "table" and layers[1] or nil
    local lw = (layer and tonumber(layer.layerWidth)) or 1002
    local lh = (layer and tonumber(layer.layerHeight)) or 668
    if lw <= 0 or lh <= 0 then return {} end

    local okE, explored = pcall(C_MapExplorationInfo.GetExploredMapTextures, mapId)
    if not okE or type(explored) ~= "table" then return {} end

    -- Sample an 8x8 interior grid and pick points not covered by any explored fog overlay
    local uncovered = {}
    for gx = 1, 8 do
        local xPct = 10 + (gx - 0.5) * (80 / 8)
        local px = (xPct / 100) * lw
        for gy = 1, 8 do
            local yPct = 10 + (gy - 0.5) * (80 / 8)
            local py = (yPct / 100) * lh
            local hit = false
            for i = 1, #explored do
                local e = explored[i]
                if type(e) == "table" and e.offsetX and e.offsetY and e.textureWidth and e.textureHeight then
                    if px >= e.offsetX and px <= (e.offsetX + e.textureWidth)
                        and py >= e.offsetY and py <= (e.offsetY + e.textureHeight) then
                        hit = true
                        break
                    end
                end
            end
            if not hit then
                uncovered[#uncovered + 1] = { x = math.floor(xPct * 10 + 0.5) / 10, y = math.floor(yPct * 10 + 0.5) / 10 }
            end
        end
    end
    return uncovered
end

-- Resolve a sub-zone exploration coordinate on a zone map (Blizzard 1.60.1 DB2 exact ZH/EN -> fog gap fallback -> center)
function Nav.ResolveExploreCoord(zoneKey, subzoneName, mapId, fallbackIdx)
    local mid = mapId or (AC.AtlasData and AC.AtlasData.ResolveZoneMapID and AC.AtlasData.ResolveZoneMapID(zoneKey))
    if not mid or mid <= 0 then return nil, nil, nil, "none" end

    local landmarks, landmarksLow = EnsureExploreIndex()
    local ztbl = landmarks[mid]
    if ztbl and type(subzoneName) == "string" and subzoneName ~= "" then
        local exact = ztbl[subzoneName]
        if exact then return mid, exact[3], exact[4], "exact" end
        local low = subzoneName:lower()
        local ltbl = landmarksLow[mid]
        if ltbl and ltbl[low] then
            return mid, ltbl[low][3], ltbl[low][4], "exact"
        end
        for k, entry in pairs(ztbl) do
            if k:find(subzoneName, 1, true) or subzoneName:find(k, 1, true) then
                return mid, entry[3], entry[4], "exact"
            end
        end
    end

    -- Dynamic native fog-gap solver (handles any future custom zones or unlisted sub-zones!)
    local fogPts = Nav.FindUnexploredFogPoints(mid)
    if #fogPts > 0 then
        local pick = fogPts[((fallbackIdx or 1) - 1) % #fogPts + 1]
        return mid, pick.x, pick.y, "fog"
    end
    return mid, 50.0, 50.0, "center"
end

-- ============================================================================
-- Engine 2: Optional Public API Bridge (Polestar / Shortest Path Forever)
-- Strictly calls documented public runtime APIs; zero code or data shared.
-- ============================================================================
local EXTERNAL_OWNER = "ForeverTale"
local activeExternalBridge = nil  -- "polestar" | "spf" | nil
local pendingExternalCancel = nil -- Deferred cancel if cleared during combat lockdown

local function IsInCombatSafe()
    return type(InCombatLockdown) == "function" and AC.SafeBool(AC.SafeCall(InCombatLockdown)) == true
end

local function GetMonoNow()
    if type(GetTime) == "function" then
        return AC.SafeNumber(AC.SafeCall(GetTime), AC.Now())
    end
    return AC.Now()
end

function Nav.DetectExternalEngine()
    local P = _G.Polestar
    if type(P) == "table" and type(P.Nav) == "table" and type(P.Nav.API) == "table" then
        local api = P.Nav.API
        if type(api.Navigate) == "function" and type(api.Cancel) == "function" then
            return "polestar", api, "Polestar"
        end
    end
    local S = _G.ShortestPathForever
    if type(S) == "table" and type(S.API) == "table" then
        local api = S.API
        if (api.version == 1 or api.version == 2)
            and type(api.Cancel) == "function"
            and (type(api.NavigateRoute) == "function" or type(api.Navigate) == "function") then
            return "spf", api, "Shortest Path Forever"
        end
    end
    return nil, nil, nil
end

local function CancelExternalBridge()
    local eng = activeExternalBridge or pendingExternalCancel
    activeExternalBridge = nil
    if not eng then return end
    if IsInCombatSafe() then
        pendingExternalCancel = eng
        return
    end
    pendingExternalCancel = nil
    if eng == "polestar" then
        local api = _G.Polestar and _G.Polestar.Nav and _G.Polestar.Nav.API
        if type(api) == "table" and type(api.Cancel) == "function" then
            pcall(api.Cancel, EXTERNAL_OWNER)
        end
    elseif eng == "spf" then
        local api = _G.ShortestPathForever and _G.ShortestPathForever.API
        if type(api) == "table" and type(api.Cancel) == "function" then
            pcall(api.Cancel, EXTERNAL_OWNER)
        end
    end
end

local function TryExternalBridge(mid, xPct, yPct, label)
    if AC.GetSetting and AC.GetSetting("navExternalBridge") == false then
        return false, nil, nil
    end
    if IsInCombatSafe() then
        return false, nil, nil
    end
    local eng, api, displayName = Nav.DetectExternalEngine()
    if not eng or not api then
        return false, nil, nil
    end
    local xf, yf = xPct / 100, yPct / 100
    local ok, took = false, false
    if eng == "polestar" then
        ok, took = pcall(api.Navigate, EXTERNAL_OWNER, mid, xf, yf, label)
    elseif eng == "spf" then
        if type(api.NavigateRoute) == "function" then
            ok, took = pcall(api.NavigateRoute, EXTERNAL_OWNER, { { map = mid, x = xf, y = yf, title = label } })
        elseif type(api.Navigate) == "function" then
            ok, took = pcall(api.Navigate, EXTERNAL_OWNER, mid, xf, yf, label)
        end
    end
    if ok and took == true then
        activeExternalBridge = eng
        pendingExternalCancel = nil
        return true, eng, displayName
    end
    return false, nil, nil
end

-- ============================================================================
-- Engine 1: Built-in Road Route State (A* Path + Turn-by-Turn Progress)
-- ============================================================================
local activeRoute = nil
local routeStepIdx = 2
local routeTargetKey = nil
local lastRerouteAt = 0

local function ResetRouteState()
    activeRoute = nil
    routeStepIdx = 2
    routeTargetKey = nil
    lastRerouteAt = 0
end

local function BuildTargetKey(nav)
    if type(nav) ~= "table" or not nav.mapId then return "" end
    return string.format("%d:%.2f:%.2f", nav.mapId, nav.x or 50, nav.y or 50)
end

local function EnsureActiveRoute(nav, force)
    if type(nav) ~= "table" or not nav.mapId then
        ResetRouteState()
        return nil
    end
    if not (AC.RoadGraph and type(AC.RoadGraph.FindRoute) == "function") then
        return nil
    end
    local key = BuildTargetKey(nav)
    if not force and activeRoute and routeTargetKey == key then
        return activeRoute
    end
    local curMap, pxPct, pyPct = GetCurrentPlayerCoord()
    if not curMap or curMap <= 0 or not pxPct or not pyPct then
        return activeRoute
    end
    local route = AC.RoadGraph.FindRoute(curMap, pxPct, pyPct, nav.mapId, nav.x or 50, nav.y or 50)
    activeRoute = route
    routeStepIdx = 2
    routeTargetKey = key
    lastRerouteAt = GetMonoNow()
    return activeRoute
end

local function AdvanceRouteProgress(nav, pInst, pwx, pwy)
    if not (activeRoute and activeRoute.inst == pInst and type(activeRoute.nodes) == "table" and #activeRoute.nodes >= 2) then
        return
    end
    local nodes = activeRoute.nodes
    if routeStepIdx < 2 then routeStepIdx = 2 end
    if routeStepIdx > #nodes then routeStepIdx = #nodes end

    -- Advance past intermediate road junctions once player reaches within 45 yd or smoothly enters the next leg
    while routeStepIdx < #nodes do
        local curNode = nodes[routeStepIdx]
        local dx, dy = curNode.wx - pwx, curNode.wy - pwy
        local distCur = math.sqrt(dx * dx + dy * dy)
        if distCur <= 45 then
            routeStepIdx = routeStepIdx + 1
        else
            local nxtNode = nodes[routeStepIdx + 1]
            local ndx, ndy = nxtNode.wx - pwx, nxtNode.wy - pwy
            local segDx, segDy = nxtNode.wx - curNode.wx, nxtNode.wy - curNode.wy
            local distNxt = math.sqrt(ndx * ndx + ndy * ndy)
            local segLen = math.sqrt(segDx * segDx + segDy * segDy)
            if segLen > 20 and distNxt < segLen * 0.92 and distCur < 120 then
                routeStepIdx = routeStepIdx + 1
            else
                break
            end
        end
    end

    -- Auto-reroute (throttled >= 2s) if player strays far from the current road leg
    if AC.RoadGraph and type(AC.RoadGraph.DistanceToActiveSegment) == "function" then
        local offDist = AC.RoadGraph.DistanceToActiveSegment(activeRoute, routeStepIdx, pwx, pwy)
        if offDist and offDist > 175 and (GetMonoNow() - lastRerouteAt) >= 2.0 then
            EnsureActiveRoute(nav, true)
        end
    end
end

function Nav.GetActiveRoute()
    return activeRoute, routeStepIdx
end

function Nav.GetExternalBridge()
    return activeExternalBridge
end

-- Forward declarations for route & fog-pin overlays (defined right below arrow UI)
local RefreshRouteOverlays
local HideRouteOverlays
local RefreshWorldMapPins
local HideWorldMapPins

-- Unified 1-Click Waypoint Setter (Auto-Bridges Polestar/SPF OR Built-in RoadGraph + WorldMap/Minimap Lines)
function Nav.SetWaypoint(mapId, xPct, yPct, title, opts)
    opts = opts or {}
    local mid = tonumber(mapId) or 0
    if mid <= 0 then
        AC.Print(L["无法定位目标地图，请先访问对应大陆地图。"])
        return false
    end
    local x = tonumber(xPct) or 50
    local y = tonumber(yPct) or 50
    if x <= 1 and y <= 1 and (x > 0 or y > 0) then
        x, y = x * 100, y * 100
    end
    x = math.max(1, math.min(99, x))
    y = math.max(1, math.min(99, y))

    local label = (type(title) == "string" and title ~= "") and title or L["冒险路标"]
    CancelExternalBridge()
    ResetRouteState()

    local okNative = false
    if UiMapPoint and type(UiMapPoint.CreateFromCoordinates) == "function"
        and C_Map and type(C_Map.SetUserWaypoint) == "function" then
        local canSet = true
        if type(C_Map.CanSetUserWaypointOnMap) == "function" then
            local okCan, res = pcall(C_Map.CanSetUserWaypointOnMap, mid)
            if okCan and res == false then canSet = false end
        end
        if canSet then
            local okP, pt = pcall(UiMapPoint.CreateFromCoordinates, mid, x / 100, y / 100)
            if okP and pt then
                local okSet = pcall(C_Map.SetUserWaypoint, pt)
                if okSet then
                    okNative = true
                    if C_SuperTrack and type(C_SuperTrack.SetSuperTrackedUserWaypoint) == "function" then
                        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
                    end
                end
            end
        end
    end

    -- Try Engine 2 (Polestar / Shortest Path Forever public API) when installed & enabled
    local bridged, _, bridgeName = TryExternalBridge(mid, x, y, label)

    -- Optional TomTom mirror only when NOT handed off to Polestar/SPF (prevents duplicate arrows)
    if not bridged and type(TomTom) == "table" and type(TomTom.AddWaypoint) == "function" then
        pcall(TomTom.AddWaypoint, TomTom, mid, x / 100, y / 100, {
            title = "ForeverTale: " .. label,
            persistent = false,
            minimap = true,
            world = true,
            crazy = true,
        })
    end

    -- Open World Map on explicit opts.openMap or Shift-click (never in combat!)
    local wantMap = opts.openMap == true or (type(IsShiftKeyDown) == "function" and IsShiftKeyDown() == true)
    if wantMap and not IsInCombatSafe() then
        Nav.OpenTargetMap(mid)
    end

    local mapName = opts.zoneKey or ""
    if mapName == "" and C_Map and type(C_Map.GetMapInfo) == "function" then
        local info = AC.SafeCall(C_Map.GetMapInfo, mid)
        if type(info) == "table" and info.name then mapName = AC.SafeString(info.name, "") end
    end

    if AC.db then
        AC.db.activeNav = {
            mapId = mid,
            x = x,
            y = y,
            title = label,
            kind = opts.kind or "manual",
            zoneKey = mapName,
            subzone = opts.subzone or "",
            achId = opts.achId,
            setAt = AC.Now(),
        }
    end

    local route = nil
    if bridged then
        -- Let Polestar / SPF own the floating arrow & map lines cleanly (zero overlap)
        Nav.HideArrow()
        if HideRouteOverlays then HideRouteOverlays() end
    else
        route = EnsureActiveRoute(AC.db and AC.db.activeNav, true)
        Nav.ShowArrow()
        if RefreshRouteOverlays then RefreshRouteOverlays() end
    end

    if AC.Audio and AC.Audio.Play and not opts.silent then
        AC.Audio.Play(opts.kind == "explore_chain" and "subtle_ping" or "ui_save")
    end
    if not opts.quiet then
        local where = (mapName ~= "") and (mapName .. " ") or ""
        if bridged and bridgeName then
            AC.Print(string.format(L["已联动 |cFF34D399%s|r 地形寻路：|cFFF0CB7E%s|r（%s%.1f, %.1f）"],
                bridgeName, label, where, x, y))
        elseif route and route.isRoad then
            local distStr = (route.totalYards >= 1000)
                and string.format("%.1fkm", route.totalYards / 1000)
                or string.format(L["%d 码"], math.floor(route.totalYards + 0.5))
            AC.Print(string.format(L["已规划道路导航：|cFFF0CB7E%s|r（%s%.1f, %.1f · 道路总程 %s · 左键开地图 / 右键取消）"],
                label, where, x, y, distStr))
        else
            AC.Print(string.format(L["已开启导航箭头：|cFFF0CB7E%s|r（%s%.1f, %.1f · 左键开地图 / 右键取消）"], label, where, x, y))
        end
    end
    if AC.RefreshHUD then AC.RefreshHUD() end
    if RefreshWorldMapPins then RefreshWorldMapPins() end
    return okNative or true
end

function Nav.OpenTargetMap(mapId)
    local mid = tonumber(mapId) or (AC.db and AC.db.activeNav and AC.db.activeNav.mapId) or 0
    if mid <= 0 then return end
    if IsInCombatSafe() then return end
    if C_Map and type(C_Map.OpenWorldMap) == "function" then
        pcall(C_Map.OpenWorldMap, mid)
    elseif type(OpenWorldMap) == "function" then
        pcall(OpenWorldMap, mid)
    elseif WorldMapFrame and type(WorldMapFrame.SetMapID) == "function" then
        pcall(WorldMapFrame.Show, WorldMapFrame)
        pcall(WorldMapFrame.SetMapID, WorldMapFrame, mid)
    end
end

function Nav.ClearWaypoint(quiet)
    CancelExternalBridge()
    ResetRouteState()
    if C_Map and type(C_Map.ClearUserWaypoint) == "function" then
        pcall(C_Map.ClearUserWaypoint)
    end
    if AC.db then
        AC.db.activeNav = nil
    end
    Nav.HideArrow()
    if HideRouteOverlays then HideRouteOverlays() end
    if not quiet then
        AC.Print(L["已清除当前导航路标。"])
    end
    if AC.RefreshHUD then AC.RefreshHUD() end
    if RefreshWorldMapPins then RefreshWorldMapPins() end
end

-- Re-evaluate active target when user toggles navRouteLines or navExternalBridge in Settings / slash command
function Nav.ReapplyActiveRoute()
    local nav = AC.db and AC.db.activeNav
    if type(nav) ~= "table" or not nav.mapId then
        CancelExternalBridge()
        ResetRouteState()
        Nav.HideArrow()
        if HideRouteOverlays then HideRouteOverlays() end
        return
    end
    CancelExternalBridge()
    ResetRouteState()
    local bridged = TryExternalBridge(nav.mapId, nav.x or 50, nav.y or 50, nav.title or L["冒险路标"])
    if bridged then
        Nav.HideArrow()
        if HideRouteOverlays then HideRouteOverlays() end
    else
        EnsureActiveRoute(nav, true)
        Nav.ShowArrow()
        if RefreshRouteOverlays then RefreshRouteOverlays() end
    end
end

-- Exact cross-zone continental bearing & turn-by-turn road guidance
local function ComputeLiveBearing(nav)
    if type(nav) ~= "table" or not nav.mapId then return nil end
    local curMap, pxPct, pyPct = GetCurrentPlayerCoord()
    local sameMap = (curMap == nav.mapId) and (pxPct ~= nil) and (pyPct ~= nil)
    local yards, directYards, turnYards, turnName = nil, nil, nil, nil
    local targetAngle, dirLabel, sameContinent, isRoadRoute = nil, nil, false, false

    -- 1. Try continental world coordinates (works across different zones on the same continent + headless fallback!)
    if curMap and curMap > 0 and pxPct and pyPct and AC.RoadGraph and AC.RoadGraph.MapToWorld then
        local pInst, pwx, pwy = AC.RoadGraph.MapToWorld(curMap, pxPct, pyPct)
        local tInst, twx, twy = AC.RoadGraph.MapToWorld(nav.mapId, nav.x or 50, nav.y or 50)
        if pInst ~= nil and tInst ~= nil and pInst == tInst and pwx and twx then
            local dNorthFinal = twx - pwx
            local dWestFinal  = twy - pwy
            directYards = math.sqrt(dNorthFinal * dNorthFinal + dWestFinal * dWestFinal)
            yards = directYards
            sameContinent = true

            -- Engage built-in RoadGraph turn-by-turn steering when not externally bridged
            local steerWx, steerWy = twx, twy
            if not activeExternalBridge then
                local route = EnsureActiveRoute(nav, false)
                if route and route.inst == pInst and type(route.nodes) == "table" and #route.nodes >= 2 then
                    AdvanceRouteProgress(nav, pInst, pwx, pwy)
                    route = activeRoute -- may have rerouted
                    if route and route.nodes and #route.nodes >= 2 then
                        local stepNode = route.nodes[math.min(routeStepIdx, #route.nodes)]
                        if stepNode then
                            steerWx, steerWy = stepNode.wx, stepNode.wy
                            local rem = AC.RoadGraph.ComputeRemainingYards(route, routeStepIdx, pwx, pwy)
                            if rem then yards = rem end
                            if route.isRoad and routeStepIdx < #route.nodes then
                                isRoadRoute = true
                                local tdx, tdy = stepNode.wx - pwx, stepNode.wy - pwy
                                turnYards = math.floor(math.sqrt(tdx * tdx + tdy * tdy) + 0.5)
                                turnName = (stepNode.name and stepNode.name ~= "") and stepNode.name or nil
                            elseif route.isRoad then
                                isRoadRoute = true
                            end
                        end
                    end
                end
            end

            local dNorth = steerWx - pwx
            local dWest  = steerWy - pwy
            targetAngle = math.atan2(dWest, dNorth) -- CCW from North, matching GetPlayerFacing()!
            dirLabel = ComputeDirectionLabel(-dWest, -dNorth) -- screen +X = East (-dWest), +Y = South (-dNorth)
        end
    end

    -- 2. Same-map coordinate fallback (if continent bounds unavailable)
    if not sameContinent and sameMap then
        local dx = (nav.x or 50) - pxPct
        local dy = (nav.y or 50) - pyPct
        local distPct = math.sqrt(dx * dx + dy * dy)
        yards = distPct * 35
        directYards = yards
        targetAngle = math.atan2(-dx, -dy) -- CCW from North!
        dirLabel = ComputeDirectionLabel(dx, dy)
        sameContinent = true
    end

    local facing = (type(GetPlayerFacing) == "function") and AC.SafeNumber(AC.SafeCall(GetPlayerFacing), nil) or nil
    local relAngle = (targetAngle ~= nil and facing ~= nil) and (targetAngle - facing) or targetAngle

    return {
        sameMap = sameMap,
        sameContinent = sameContinent,
        yards = yards and math.floor(yards + 0.5) or nil,
        directYards = directYards and math.floor(directYards + 0.5) or nil,
        turnYards = turnYards,
        turnName = turnName,
        isRoadRoute = isRoadRoute,
        relAngle = relAngle,
        dirLabel = dirLabel,
    }
end

function Nav.GetActiveNav()
    local nav = AC.db and AC.db.activeNav
    if type(nav) ~= "table" or not nav.mapId then return nil end
    -- Auto-expire stale manual pins after 6 hours
    if (AC.Now() - (nav.setAt or 0)) > 21600 then
        AC.db.activeNav = nil
        ResetRouteState()
        return nil
    end
    local live = ComputeLiveBearing(nav) or {}
    return {
        mapId = nav.mapId,
        x = nav.x,
        y = nav.y,
        title = nav.title,
        kind = nav.kind,
        zoneKey = nav.zoneKey,
        subzone = nav.subzone,
        achId = nav.achId,
        sameMap = live.sameMap == true,
        sameContinent = live.sameContinent == true,
        approxYards = live.yards,
        directYards = live.directYards,
        turnYards = live.turnYards,
        turnName = live.turnName,
        isRoadRoute = live.isRoadRoute == true,
        externalBridge = activeExternalBridge,
        routeNodes = activeRoute and #activeRoute.nodes or 0,
        relAngle = live.relAngle,
        dirLabel = live.dirLabel,
    }
end

-- ============================================================================
-- Floating Interactive Golden Compass Arrow (0% Idle CPU — OnUpdate ONLY while Shown!)
-- ============================================================================
local navFrame = nil
local navAccum = 0
local arrivedAt = nil

local function FormatYardsEta(yards)
    if not yards then return "" end
    local spd = (type(GetUnitSpeed) == "function") and AC.SafeNumber(AC.SafeCall(GetUnitSpeed, "player"), 0) or 0
    if spd < 1 then spd = 7 end -- standard walking/running baseline (~7 yd/s)
    local eta = math.floor(yards / spd + 0.5)
    local yStr = (yards >= 1000) and string.format("%.1fkm", yards / 1000) or string.format(L["%d 码"], yards)
    if eta >= 60 then
        return string.format(L["%s · 约 %dm%02ds"], yStr, math.floor(eta / 60), eta % 60)
    elseif eta > 0 then
        return string.format(L["%s · 约 %d秒"], yStr, eta)
    end
    return yStr
end

local function RefreshArrowVisuals()
    if not navFrame or not navFrame:IsShown() then return end
    local nav = AC.db and AC.db.activeNav
    if type(nav) ~= "table" or not nav.mapId then
        navFrame:Hide()
        return
    end
    local live = ComputeLiveBearing(nav)
    navFrame.title:SetText(nav.title or L["冒险路标"])

    if live and live.sameContinent and live.yards ~= nil then
        local yds = live.yards
        local arrivalYds = live.directYards or yds
        if live.relAngle ~= nil and type(navFrame.arrow.SetRotation) == "function" then
            navFrame.arrow:SetRotation(live.relAngle)
        end
        if arrivalYds <= 22 then
            -- Arrived!
            navFrame.arrow:SetVertexColor(0.36, 0.96, 0.56, 1)
            navFrame.halo:SetVertexColor(0.30, 0.92, 0.52, 0.55)
            navFrame:SetBackdropBorderColor(0.36, 0.90, 0.54, 0.96)
            if nav.kind == "explore_chain" then
                navFrame.dist:SetText(L["★ 已到点位 · 稍移动踩亮"])
                navFrame.dist:SetTextColor(0.46, 0.96, 0.64)
            else
                navFrame.dist:SetText(L["★ 已抵达目标附近！"])
                navFrame.dist:SetTextColor(0.46, 0.96, 0.64)
                if not arrivedAt then
                    arrivedAt = AC.Now()
                    if AC.Audio and AC.Audio.Play then AC.Audio.Play("subtle_ping") end
                    AC.Print(string.format(L["★ 已抵达导航目标：|cFF4ADE80%s|r"], nav.title or ""))
                elseif (AC.Now() - arrivedAt) >= 2 then
                    arrivedAt = nil
                    Nav.ClearWaypoint(true)
                    return
                end
            end
        elseif live.isRoadRoute and live.turnYards and live.turnYards < (yds - 35) then
            arrivedAt = nil
            navFrame.arrow:SetVertexColor(0.38, 0.94, 0.88, 1)
            navFrame.halo:SetVertexColor(0.30, 0.86, 0.80, 0.44)
            navFrame:SetBackdropBorderColor(0.34, 0.86, 0.80, 0.92)
            local turnStr = (live.turnYards >= 1000)
                and string.format("%.1fkm", live.turnYards / 1000)
                or string.format(L["%d码"], live.turnYards)
            local totStr = (yds >= 1000)
                and string.format("%.1fkm", yds / 1000)
                or string.format(L["%d码"], yds)
            navFrame.dist:SetText(string.format(L["拐点 %s · 总 %s%s"],
                turnStr, totStr, live.dirLabel and (" · " .. live.dirLabel) or ""))
            navFrame.dist:SetTextColor(0.56, 0.94, 0.88)
        elseif yds <= 120 then
            arrivedAt = nil
            navFrame.arrow:SetVertexColor(0.36, 0.94, 0.88, 1)
            navFrame.halo:SetVertexColor(0.28, 0.84, 0.80, 0.45)
            navFrame:SetBackdropBorderColor(0.34, 0.86, 0.82, 0.92)
            navFrame.dist:SetText(FormatYardsEta(yds) .. (live.dirLabel and (" · " .. live.dirLabel) or ""))
            navFrame.dist:SetTextColor(0.50, 0.94, 0.88)
        else
            arrivedAt = nil
            navFrame.arrow:SetVertexColor(0.98, 0.82, 0.36, 1)
            navFrame.halo:SetVertexColor(0.94, 0.74, 0.28, 0.38)
            navFrame:SetBackdropBorderColor(0.86, 0.68, 0.30, 0.92)
            navFrame.dist:SetText(FormatYardsEta(yds) .. (live.dirLabel and (" · " .. live.dirLabel) or ""))
            navFrame.dist:SetTextColor(0.92, 0.86, 0.70)
        end
    else
        arrivedAt = nil
        if type(navFrame.arrow.SetRotation) == "function" then
            navFrame.arrow:SetRotation(0)
        end
        navFrame.arrow:SetVertexColor(0.72, 0.68, 0.58, 0.85)
        navFrame.halo:SetVertexColor(0.56, 0.48, 0.34, 0.25)
        navFrame:SetBackdropBorderColor(0.60, 0.50, 0.32, 0.85)
        local zn = (nav.zoneKey and nav.zoneKey ~= "") and nav.zoneKey or L["目标大陆"]
        navFrame.dist:SetText(string.format(L["前往 %s (%.0f, %.0f)"], zn, nav.x or 50, nav.y or 50))
        navFrame.dist:SetTextColor(0.78, 0.74, 0.64)
    end
end

local function EnsureNavArrowFrame()
    if navFrame then return navFrame end
    local f = CreateFrame("Button", "ForeverTaleNavArrow", UIParent)
    f:SetSize(236, 60)
    f:SetFrameStrata("MEDIUM")
    f:SetFrameLevel(18)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    if type(f.RegisterForClicks) == "function" then
        f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    end

    local pos = ForeverTaleDB and ForeverTaleDB.settings and ForeverTaleDB.settings.navPos
    if type(pos) == "table" and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or -96)
    else
        f:SetPoint("TOP", UIParent, "TOP", 0, -96)
    end

    if AC.Surface and AC.Surface.Skin then
        AC.Surface.Skin(f, { 0.072, 0.115, 0.115, 0.94 }, { 0.34, 0.86, 0.82, 0.94 }, 1, { role = "hud", keepDark = true, shadow = true, shadowSpread = 10 })
    end

    f.halo = f:CreateTexture(nil, "BACKGROUND")
    f.halo:SetSize(56, 56)
    f.halo:SetPoint("LEFT", 4, 0)
    f.halo:SetTexture("Interface\\AddOns\\ForeverTale\\Media\\GlowHalo.tga")
    if type(f.halo.SetBlendMode) == "function" then pcall(f.halo.SetBlendMode, f.halo, "ADD") end
    f.halo:SetVertexColor(0.36, 0.92, 0.86, 0.42)

    local wellRing = f:CreateTexture(nil, "ARTWORK")
    wellRing:SetSize(46, 46)
    wellRing:SetPoint("LEFT", 9, 0)
    wellRing:SetTexture("Interface\\AddOns\\ForeverTale\\Media\\RingTrack.tga")
    wellRing:SetVertexColor(0.36, 0.88, 0.84, 0.72)

    f.arrow = f:CreateTexture(nil, "OVERLAY")
    f.arrow:SetSize(38, 38)
    f.arrow:SetPoint("LEFT", 13, 0)
    -- Use crisp custom beveled TGA arrow; gracefully fall back to Blizzard's native MinimapArrow if hot-reloaded pre-restart!
    local loaded = f.arrow:SetTexture("Interface\\AddOns\\ForeverTale\\Media\\NavArrow.tga")
    if loaded == false then
        f.arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
    end
    f.arrow:SetVertexColor(0.98, 0.82, 0.36, 1)

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 58, -11)
    f.title:SetWidth(154)
    f.title:SetJustifyH("LEFT")
    f.title:SetWordWrap(false)
    f.title:SetTextColor(0.98, 0.88, 0.56)

    f.dist = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.dist:SetPoint("BOTTOMLEFT", 58, 12)
    f.dist:SetWidth(166)
    f.dist:SetJustifyH("LEFT")
    f.dist:SetWordWrap(false)
    f.dist:SetTextColor(0.88, 0.82, 0.70)

    local closeBtn = CreateFrame("Button", nil, f)
    closeBtn:SetSize(18, 18)
    closeBtn:SetPoint("TOPRIGHT", -4, -4)
    local ct = closeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ct:SetPoint("CENTER", 0, 0)
    ct:SetText("×")
    ct:SetTextColor(0.70, 0.64, 0.54)
    closeBtn:SetScript("OnClick", function() Nav.ClearWaypoint() end)

    f:SetScript("OnDragStart", function(self)
        self._dragging = true
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self._dragging = false
        if type(self.GetPoint) == "function" then
            local pt, _, relPt, ox, oy = self:GetPoint()
            if pt and ForeverTaleDB and ForeverTaleDB.settings then
                ForeverTaleDB.settings.navPos = { point = pt, relPoint = relPt, x = math.floor(ox or 0), y = math.floor(oy or 0) }
            end
        end
    end)
    f:SetScript("OnClick", function(self, btn)
        if self._dragging then return end
        if btn == "RightButton" then
            Nav.ClearWaypoint()
        else
            Nav.OpenTargetMap()
        end
    end)
    f:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        local nav = AC.db and AC.db.activeNav
        if not nav then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("ForeverTale · " .. (nav.title or L["冒险路标"]), 0.98, 0.86, 0.48)
        GameTooltip:AddLine(string.format("%s (%.1f, %.1f)", nav.zoneKey or "", nav.x or 50, nav.y or 50), 0.78, 0.74, 0.66)
        local live = ComputeLiveBearing(nav)
        if live and live.isRoadRoute and live.turnYards then
            local turnLbl = live.turnName or L["前方道路拐点"]
            GameTooltip:AddLine(string.format(L["沿道路导航 · 下一拐点：%s（%d 码）"], turnLbl, live.turnYards), 0.46, 0.94, 0.86)
        end
        GameTooltip:AddLine(L["左键：打开大地图定位 | 右键：取消导航 | 拖拽移动"], 0.48, 0.90, 0.84)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

    -- Active ONLY while navFrame:IsShown()! 0% idle CPU when no waypoint is active.
    f:SetScript("OnUpdate", function(_, elapsed)
        navAccum = navAccum + (elapsed or 0)
        if navAccum < 0.05 then return end
        navAccum = 0
        RefreshArrowVisuals()
    end)

    f:Hide()
    navFrame = f
    AC.navArrowFrame = f
    return f
end

function Nav.ShowArrow()
    local nav = AC.db and AC.db.activeNav
    if type(nav) ~= "table" or not nav.mapId then return end
    arrivedAt = nil
    local f = EnsureNavArrowFrame()
    f:Show()
    RefreshArrowVisuals()
end

function Nav.HideArrow()
    arrivedAt = nil
    if navFrame then
        navFrame:Hide()
    end
end

-- ============================================================================
-- Zero-Taint Read-Only WorldMap & Minimap Route Line Renderers (v1.6.2)
-- NEVER calls WorldMapFrame:AddDataProvider or AcquirePin (zero map taint!).
-- Both overlays hide completely when idle -> 0% idle OnUpdate CPU!
-- ============================================================================
local worldOverlay = nil
local worldLines = {}
local worldDots = {}
local worldDestHalo = nil
local worldDestPin = nil
local worldAccum = 0
local worldHooked = false

local minimapOverlay = nil
local minimapLines = {}
local minimapAccum = 0

local MAX_WORLD_LINES = 240
local MAX_MINIMAP_LINES = 140
local MAX_WORLD_DOTS = 36

-- Classic outdoor & indoor minimap view radii in yards by zoom level (0..5)
local MINIMAP_RADIUS_OUTDOOR = { [0] = 233.33, [1] = 200.0, [2] = 166.67, [3] = 133.33, [4] = 100.0, [5] = 66.67 }
local MINIMAP_RADIUS_INDOOR  = { [0] = 150.0,  [1] = 120.0, [2] =  90.0,  [3] =  60.0,  [4] =  40.0, [5] = 25.0  }

-- Liang-Barsky 2D line-segment clipping against axis-aligned box [xmin, xmax] x [ymin, ymax]
local function ClipSegmentToRect(x1, y1, x2, y2, xmin, ymin, xmax, ymax)
    local dx, dy = x2 - x1, y2 - y1
    local t0, t1 = 0.0, 1.0
    local p = { -dx, dx, -dy, dy }
    local q = { x1 - xmin, xmax - x1, y1 - ymin, ymax - y1 }
    for i = 1, 4 do
        local pi, qi = p[i], q[i]
        if math.abs(pi) < 1e-8 then
            if qi < 0 then return nil end
        else
            local r = qi / pi
            if pi < 0 then
                if r > t1 then return nil end
                if r > t0 then t0 = r end
            else
                if r < t0 then return nil end
                if r < t1 then t1 = r end
            end
        end
    end
    return x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy
end

-- Exact line-segment clipping against circle x^2 + y^2 <= R^2 (for round Minimap)
local function ClipSegmentToCircle(x1, y1, x2, y2, R)
    local r2 = R * R
    local d1 = x1 * x1 + y1 * y1
    local d2 = x2 * x2 + y2 * y2
    if d1 <= r2 and d2 <= r2 then
        return x1, y1, x2, y2
    end
    local dx, dy = x2 - x1, y2 - y1
    local a = dx * dx + dy * dy
    if a < 1e-6 then return nil end
    local b = 2 * (x1 * dx + y1 * dy)
    local c = d1 - r2
    local disc = b * b - 4 * a * c
    if disc <= 0 then return nil end
    local sq = math.sqrt(disc)
    local s1 = (-b - sq) / (2 * a)
    local s2 = (-b + sq) / (2 * a)
    local t0 = math.max(0.0, s1)
    local t1 = math.min(1.0, s2)
    if t1 <= t0 then return nil end
    return x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy
end

-- Acquire & draw a single line segment in a bounded pool (supports WoW CreateLine + rotated WHITE8x8 fallback)
local function DrawPooledLine(parent, pool, maxCap, used, anchor, x1, y1, x2, y2, thickness, r, g, b, a, layer, sublevel)
    if used >= maxCap then return used end
    local idx = used + 1
    local line = pool[idx]
    if not line then
        if type(parent.CreateLine) == "function" then
            local ok, l = pcall(parent.CreateLine, parent, nil, layer or "OVERLAY", nil, sublevel or 0)
            if ok and l then
                line = l
                line._isLine = true
            end
        end
        if not line then
            line = parent:CreateTexture(nil, layer or "OVERLAY", nil, sublevel or 0)
            line:SetTexture("Interface\\Buttons\\WHITE8x8")
            line._isLine = false
        end
        pool[idx] = line
    end
    if line._isLine then
        if type(line.SetDrawLayer) == "function" then
            pcall(line.SetDrawLayer, line, layer or "OVERLAY", sublevel or 0)
        end
        line:SetThickness(thickness)
        line:SetColorTexture(r, g, b, a)
        line:ClearAllPoints()
        line:SetStartPoint(anchor, parent, x1, y1)
        line:SetEndPoint(anchor, parent, x2, y2)
        line:Show()
    else
        local mx, my = (x1 + x2) * 0.5, (y1 + y2) * 0.5
        local dx, dy = x2 - x1, y2 - y1
        local len = math.max(1.5, math.sqrt(dx * dx + dy * dy))
        line:ClearAllPoints()
        line:SetPoint("CENTER", parent, anchor, mx, my)
        line:SetSize(len, thickness)
        if type(line.SetColorTexture) == "function" then
            line:SetColorTexture(r, g, b, a)
        elseif type(line.SetVertexColor) == "function" then
            line:SetVertexColor(r, g, b, a)
        end
        if type(line.SetRotation) == "function" then
            line:SetRotation(math.atan2(dy, dx))
        end
        line:Show()
    end
    return idx
end

-- Draw an outlined road segment (solid for paved road legs, dashed for off-road approach/exit)
local function DrawStyledRouteSegment(parent, pool, maxCap, used, anchor, x1, y1, x2, y2, width, r, g, b, a, dashed, dashLen, gapLen)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 1.5 then return used end
    local outlineW = width + 2.2
    local outlineA = math.min(0.88, a * 0.85)
    if not dashed then
        used = DrawPooledLine(parent, pool, maxCap, used, anchor, x1, y1, x2, y2, outlineW, 0.04, 0.035, 0.028, outlineA, "ARTWORK", 1)
        used = DrawPooledLine(parent, pool, maxCap, used, anchor, x1, y1, x2, y2, width, r, g, b, a, "OVERLAY", 2)
        return used
    end
    local dl = dashLen or 8
    local gl = gapLen or 6
    local step = dl + gl
    local ux, uy = dx / len, dy / len
    local pos = 0
    while pos < len and used + 2 <= maxCap do
        local segEnd = math.min(len, pos + dl)
        if segEnd - pos >= 1.5 then
            local sx, sy = x1 + ux * pos, y1 + uy * pos
            local ex, ey = x1 + ux * segEnd, y1 + uy * segEnd
            used = DrawPooledLine(parent, pool, maxCap, used, anchor, sx, sy, ex, ey, outlineW, 0.04, 0.035, 0.028, outlineA, "ARTWORK", 1)
            used = DrawPooledLine(parent, pool, maxCap, used, anchor, sx, sy, ex, ey, width, r, g, b, a, "OVERLAY", 2)
        end
        pos = pos + step
    end
    return used
end

local function HidePoolFrom(pool, startIdx)
    for i = startIdx, #pool do
        if pool[i] then pool[i]:Hide() end
    end
end

local function ShouldDrawBuiltInLines()
    if activeExternalBridge ~= nil then return false end
    if AC.GetSetting and AC.GetSetting("navRouteLines") == false then return false end
    local nav = AC.db and AC.db.activeNav
    return type(nav) == "table" and nav.mapId ~= nil and nav.mapId > 0
end

local function BuildLiveWorldSegments(nav)
    local curMap, pxPct, pyPct = GetCurrentPlayerCoord()
    local pInst, pwx, pwy = nil, nil, nil
    if curMap and curMap > 0 and pxPct and pyPct and AC.RoadGraph and AC.RoadGraph.MapToWorld then
        pInst, pwx, pwy = AC.RoadGraph.MapToWorld(curMap, pxPct, pyPct)
    end
    local route = EnsureActiveRoute(nav, false)
    if route and pInst ~= nil and route.inst == pInst and pwx and pwy then
        AdvanceRouteProgress(nav, pInst, pwx, pwy)
        route = activeRoute
    end
    if not (route and type(route.nodes) == "table" and #route.nodes >= 2) then
        return nil
    end

    local segs = {}
    local nodes = route.nodes
    local step = math.max(2, math.min(#nodes, routeStepIdx or 2))

    -- 1. Walked prefix (faded)
    for i = 1, step - 2 do
        local a, b = nodes[i], nodes[i + 1]
        segs[#segs + 1] = {
            ax = a.wx, ay = a.wy, bx = b.wx, by = b.wy,
            state = "walked",
            offRoad = a.offRoadToNext == true,
        }
    end

    -- 2. Active leg from live player position (if on same continent) to active next vertex
    if pInst == route.inst and pwx and pwy then
        local targetNode = nodes[step]
        segs[#segs + 1] = {
            ax = pwx, ay = pwy, bx = targetNode.wx, by = targetNode.wy,
            state = "active",
            offRoad = (not route.isRoad) or (step == #nodes and not targetNode.isRoad),
        }
    elseif step >= 2 then
        local a, b = nodes[step - 1], nodes[step]
        segs[#segs + 1] = {
            ax = a.wx, ay = a.wy, bx = b.wx, by = b.wy,
            state = "active",
            offRoad = a.offRoadToNext == true,
        }
    end

    -- 3. Remaining road legs ahead
    for i = step, #nodes - 1 do
        local a, b = nodes[i], nodes[i + 1]
        segs[#segs + 1] = {
            ax = a.wx, ay = a.wy, bx = b.wx, by = b.wy,
            state = "upcoming",
            offRoad = a.offRoadToNext == true,
        }
    end

    return route, segs, step, pInst, pwx, pwy
end

local function RenderWorldMapRoute()
    if not worldOverlay then return end
    if not ShouldDrawBuiltInLines() then
        worldOverlay:Hide()
        return
    end
    if not (WorldMapFrame and type(WorldMapFrame.IsShown) == "function" and WorldMapFrame:IsShown()) then
        worldOverlay:Hide()
        return
    end
    local canvas = (type(WorldMapFrame.GetCanvas) == "function") and AC.SafeCall(WorldMapFrame.GetCanvas, WorldMapFrame) or nil
    if not canvas then return end

    local viewMapId = (type(WorldMapFrame.GetMapID) == "function") and AC.SafeNumber(AC.SafeCall(WorldMapFrame.GetMapID, WorldMapFrame), 0) or 0
    local cw = (type(canvas.GetWidth) == "function") and AC.SafeNumber(AC.SafeCall(canvas.GetWidth, canvas), 0) or 0
    local ch = (type(canvas.GetHeight) == "function") and AC.SafeNumber(AC.SafeCall(canvas.GetHeight, canvas), 0) or 0
    if viewMapId <= 0 or cw < 10 or ch < 10 then
        HidePoolFrom(worldLines, 1)
        HidePoolFrom(worldDots, 1)
        if worldDestHalo then worldDestHalo:Hide() end
        if worldDestPin then worldDestPin:Hide() end
        return
    end

    local nav = AC.db and AC.db.activeNav
    local route, segs, step = BuildLiveWorldSegments(nav)
    if not route or not segs or not (AC.RoadGraph and AC.RoadGraph.WorldToMap) then
        HidePoolFrom(worldLines, 1)
        HidePoolFrom(worldDots, 1)
        if worldDestHalo then worldDestHalo:Hide() end
        if worldDestPin then worldDestPin:Hide() end
        return
    end

    local canvasScale = (type(WorldMapFrame.GetCanvasScale) == "function")
        and AC.SafeNumber(AC.SafeCall(WorldMapFrame.GetCanvasScale, WorldMapFrame), 1) or 1
    if canvasScale < 0.3 then canvasScale = 1 end
    local invScale = math.max(0.55, math.min(1.6, 1 / math.sqrt(canvasScale)))
    local baseWidth = 3.2 * invScale
    local dashLen = 10 * invScale
    local gapLen = 7 * invScale

    local usedLines = 0
    for i = 1, #segs do
        local s = segs[i]
        local ax, ay = AC.RoadGraph.WorldToMap(route.inst, s.ax, s.ay, viewMapId)
        local bx, by = AC.RoadGraph.WorldToMap(route.inst, s.bx, s.by, viewMapId)
        if ax and ay and bx and by then
            local cx1, cy1, cx2, cy2 = ClipSegmentToRect(ax, ay, bx, by, 0.004, 0.004, 0.996, 0.996)
            if cx1 then
                local px1, py1 = cx1 * cw, -cy1 * ch
                local px2, py2 = cx2 * cw, -cy2 * ch
                local r, g, b, a = 0.98, 0.84, 0.34, 0.96
                if s.state == "active" then
                    r, g, b, a = 0.34, 0.96, 0.90, 0.98
                    usedLines = DrawPooledLine(worldOverlay, worldLines, MAX_WORLD_LINES, usedLines, "TOPLEFT", px1, py1, px2, py2, baseWidth * 2.8, 0.24, 0.92, 0.86, 0.26, "ARTWORK", 0)
                elseif s.state == "walked" then
                    r, g, b, a = 0.62, 0.54, 0.36, 0.42
                end
                usedLines = DrawStyledRouteSegment(
                    worldOverlay, worldLines, MAX_WORLD_LINES, usedLines,
                    "TOPLEFT", px1, py1, px2, py2,
                    baseWidth, r, g, b, a, s.offRoad, dashLen, gapLen
                )
            end
        end
    end
    HidePoolFrom(worldLines, usedLines + 1)

    -- Subtle junction dots on visible road turns
    local usedDots = 0
    local nodes = route.nodes
    for i = step, #nodes - 1 do
        if usedDots >= MAX_WORLD_DOTS then break end
        local n = nodes[i]
        if n.isRoad then
            local nx, ny = AC.RoadGraph.WorldToMap(route.inst, n.wx, n.wy, viewMapId)
            if nx and ny and nx >= 0.01 and nx <= 0.99 and ny >= 0.01 and ny <= 0.99 then
                usedDots = usedDots + 1
                local dot = worldDots[usedDots]
                if not dot then
                    dot = worldOverlay:CreateTexture(nil, "OVERLAY", nil, 3)
                    dot:SetTexture("Interface\\AddOns\\ForeverTale\\Media\\DotSoft.tga")
                    worldDots[usedDots] = dot
                end
                local dsz = (i == step) and (9 * invScale) or (6.5 * invScale)
                dot:SetSize(dsz, dsz)
                dot:ClearAllPoints()
                dot:SetPoint("CENTER", worldOverlay, "TOPLEFT", nx * cw, -ny * ch)
                if i == step then
                    dot:SetVertexColor(0.36, 0.96, 0.90, 0.96)
                else
                    dot:SetVertexColor(0.98, 0.86, 0.42, 0.90)
                end
                dot:Show()
            end
        end
    end
    HidePoolFrom(worldDots, usedDots + 1)

    -- Destination marker halo + core pin
    local dest = nodes[#nodes]
    local dx, dy = dest and AC.RoadGraph.WorldToMap(route.inst, dest.wx, dest.wy, viewMapId)
    if dx and dy and dx >= 0.005 and dx <= 0.995 and dy >= 0.005 and dy <= 0.995 then
        if not worldDestHalo then
            worldDestHalo = worldOverlay:CreateTexture(nil, "OVERLAY", nil, 4)
            worldDestHalo:SetTexture("Interface\\AddOns\\ForeverTale\\Media\\GlowHalo.tga")
            if type(worldDestHalo.SetBlendMode) == "function" then pcall(worldDestHalo.SetBlendMode, worldDestHalo, "ADD") end
        end
        if not worldDestPin then
            worldDestPin = worldOverlay:CreateTexture(nil, "OVERLAY", nil, 5)
            worldDestPin:SetTexture("Interface\\AddOns\\ForeverTale\\Media\\DotSoft.tga")
        end
        local hx, hy = dx * cw, -dy * ch
        worldDestHalo:SetSize(28 * invScale, 28 * invScale)
        worldDestHalo:ClearAllPoints()
        worldDestHalo:SetPoint("CENTER", worldOverlay, "TOPLEFT", hx, hy)
        worldDestHalo:SetVertexColor(1.0, 0.84, 0.32, 0.82)
        worldDestHalo:Show()
        if AC.Motion and AC.Motion.SetBreathActive then
            AC.Motion.SetBreathActive(worldDestHalo, true, 0.32, 0.92, 0.95, 1.32)
        end

        worldDestPin:SetSize(11 * invScale, 11 * invScale)
        worldDestPin:ClearAllPoints()
        worldDestPin:SetPoint("CENTER", worldOverlay, "TOPLEFT", hx, hy)
        worldDestPin:SetVertexColor(1.0, 0.95, 0.60, 1.0)
        worldDestPin:Show()
    else
        if worldDestHalo then
            if AC.Motion and AC.Motion.SetBreathActive then AC.Motion.SetBreathActive(worldDestHalo, false) end
            worldDestHalo:Hide()
        end
        if worldDestPin then worldDestPin:Hide() end
    end
end

local function EnsureWorldMapOverlay()
    if worldOverlay then return worldOverlay end
    if not (WorldMapFrame and type(WorldMapFrame.GetCanvas) == "function") then return nil end
    local canvas = AC.SafeCall(WorldMapFrame.GetCanvas, WorldMapFrame)
    if not canvas then return nil end

    -- Read-only child frame on canvas: zero AddDataProvider / AcquirePin taint!
    local f = CreateFrame("Frame", "ForeverTaleWorldRouteOverlay", canvas)
    f:SetAllPoints(canvas)
    if type(canvas.GetFrameLevel) == "function" then
        f:SetFrameLevel((AC.SafeNumber(AC.SafeCall(canvas.GetFrameLevel, canvas), 1)) + 12)
    end
    if type(f.EnableMouse) == "function" then f:EnableMouse(false) end

    -- Runs ONLY while worldOverlay:IsShown() (i.e. WorldMap is open AND active route exists!)
    f:SetScript("OnUpdate", function(_, elapsed)
        worldAccum = worldAccum + (elapsed or 0)
        if worldAccum < 0.12 then return end
        worldAccum = 0
        RenderWorldMapRoute()
    end)
    f:Hide()
    worldOverlay = f
    AC.worldRouteOverlay = f

    if not worldHooked and type(WorldMapFrame.HookScript) == "function" then
        worldHooked = true
        WorldMapFrame:HookScript("OnShow", function()
            if ShouldDrawBuiltInLines() then
                worldOverlay:Show()
                RenderWorldMapRoute()
            end
            if RefreshWorldMapPins then RefreshWorldMapPins() end
        end)
        WorldMapFrame:HookScript("OnHide", function()
            if worldOverlay then worldOverlay:Hide() end
            if HideWorldMapPins then HideWorldMapPins() end
        end)
    end
    return f
end

-- ============================================================================
-- Read-Only WorldMap Unexplored Fog Pins Layer (0 AddDataProvider / 0 AcquirePin)
-- Reuses the 549 Blizzard 1.60.1 DB2 coordinates in EXPLORE_LANDMARKS_RAW +
-- Heritage / C_MapExplorationInfo live fog check. Zero idle OnUpdate!
-- ============================================================================
local worldFogOverlay = nil
local worldFogPins = {}
local worldFogHooksInstalled = false
local lastFogMapId = nil
local MAX_WORLD_FOG_PINS = 32

local function IsWorldPinsEnabled()
    if AC.GetSetting then
        return AC.GetSetting("navWorldPins") ~= false
    end
    return true
end

local function FindZoneExploreFromList(list, zoneKey, canon, allowPartial)
    if type(list) ~= "table" then return nil end
    for _, entry in pairs(list) do
        if type(entry) == "table" and (entry.isZoneExplore or (type(entry.name) == "string" and (entry.name:find("^探索") or entry.name:find("^Explore ")))) then
            local zk = entry.zoneKey or (entry.name and entry.name:gsub("^探索", ""):gsub("^Explore%s+", "")) or ""
            if zk == zoneKey or zk == canon
                or (allowPartial and zk ~= "" and (zoneKey:find(zk, 1, true) or zk:find(zoneKey, 1, true))) then
                return entry
            end
        end
    end
    return nil
end

local function LookupZoneExploreUnified(zoneKey, charKey, allowPartial)
    if not zoneKey or zoneKey == "" then return nil end
    if AC.Heritage and AC.Heritage.GetExploreByZone then
        local hit = AC.Heritage.GetExploreByZone(zoneKey)
        if hit then return hit end
    end
    local canon = (AC.AtlasData and AC.AtlasData.ResolveCanonicalKey) and AC.AtlasData.ResolveCanonicalKey(zoneKey) or zoneKey
    -- Schema v8 & v7 unified fallback via Analytics.GetAccountLegacyProgress("all")
    if AC.Analytics and AC.Analytics.GetAccountLegacyProgress then
        local leg = AC.Analytics.GetAccountLegacyProgress("all")
        local hit = leg and FindZoneExploreFromList(leg.challenges, zoneKey, canon, allowPartial) or nil
        if hit then return hit end
    end
    -- Legacy direct SavedVariables fallback (when Analytics isn't loaded in isolated tests)
    local db = (AC.Analytics and AC.Analytics.GetCharacterDB) and select(1, AC.Analytics.GetCharacterDB(charKey)) or AC.db
    return FindZoneExploreFromList(db and db.legacySnapshot, zoneKey, canon, allowPartial)
end

local function GetUnexploredPinsForMap(viewMapId, charKey)
    if not viewMapId or viewMapId <= 0 then return {}, nil end
    EnsureExploreIndex()
    local rawList = EXPLORE_LANDMARKS_RAW[viewMapId]
    local zoneKey = ResolveZoneKeyFromMapID(viewMapId)
    local ex = (zoneKey and zoneKey ~= "") and LookupZoneExploreUnified(zoneKey, charKey, false) or nil

    local pins = {}
    local isEn = (AC.IsEnglish and AC.IsEnglish()) == true

    -- Path 1: Official Heritage achievement has active missing criteria (most authoritative!)
    if ex and not ex.completed and #(ex.missing or {}) > 0 then
        for idx, subName in ipairs(ex.missing) do
            if #pins >= MAX_WORLD_FOG_PINS then break end
            local rMid, rx, ry, prec = Nav.ResolveExploreCoord(zoneKey, subName, viewMapId, idx)
            if rx and ry then
                pins[#pins + 1] = {
                    mapId = rMid or viewMapId,
                    x = rx,
                    y = ry,
                    subzone = subName,
                    label = subName,
                    zoneKey = zoneKey or ex.zoneKey or "",
                    achId = ex.id,
                    cur = ex.cur,
                    max = ex.max,
                    precision = prec,
                }
            end
        end
        return pins, ex
    end

    -- Path 2: DB2 EXPLORE_LANDMARKS_RAW filtered by live per-character C_MapExplorationInfo fog boxes
    -- Handles both pre-scan state AND alts whose own map still has fog after account-wide Heritage completion!
    if not rawList or #rawList == 0 then
        return pins, ex
    end

    local hasFogAPI = (C_MapExplorationInfo and type(C_MapExplorationInfo.GetExploredMapTextures) == "function") == true
    -- If Heritage is already completed AND live fog API is unavailable, assume explored (0 clutter)
    if ex and ex.completed and not hasFogAPI then
        return pins, ex
    end

    local explored = nil
    local lw, lh = 1002, 668
    if hasFogAPI then
        local okE, list = pcall(C_MapExplorationInfo.GetExploredMapTextures, viewMapId)
        if okE and type(list) == "table" then
            explored = list
        end
        if C_Map and type(C_Map.GetMapArtLayers) == "function" then
            local okL, layers = pcall(C_Map.GetMapArtLayers, viewMapId)
            local layer = okL and type(layers) == "table" and layers[1] or nil
            if layer then
                lw = tonumber(layer.layerWidth) or lw
                lh = tonumber(layer.layerHeight) or lh
            end
        end
    end

    for i = 1, #rawList do
        if #pins >= MAX_WORLD_FOG_PINS then break end
        local e = rawList[i]
        local rx, ry = e[3], e[4]
        local covered = false
        if explored then
            local px = (rx / 100) * lw
            local py = (ry / 100) * lh
            for j = 1, #explored do
                local t = explored[j]
                if type(t) == "table" and t.offsetX and t.offsetY and t.textureWidth and t.textureHeight then
                    if px >= t.offsetX and px <= (t.offsetX + t.textureWidth)
                        and py >= t.offsetY and py <= (t.offsetY + t.textureHeight) then
                        covered = true
                        break
                    end
                end
            end
        end
        if not covered then
            local nm = (isEn and e[2] and e[2] ~= "") and e[2] or e[1]
            pins[#pins + 1] = {
                mapId = viewMapId,
                x = rx,
                y = ry,
                subzone = nm,
                label = nm,
                zoneKey = zoneKey or "",
                altFogOnly = (ex ~= nil and ex.completed == true),
                precision = "exact",
            }
        end
    end
    return pins, ex
end

local function ApplyFogPinStyle(pin, hovered)
    local active = pin._isActiveTarget == true
    if hovered then
        pin.halo:SetVertexColor(1.0, 0.90, 0.44, 0.92)
        pin.core:SetVertexColor(1.0, 0.98, 0.78, 1.0)
    elseif active then
        pin.halo:SetVertexColor(0.32, 0.96, 0.88, 0.88)
        pin.core:SetVertexColor(0.46, 0.98, 0.92, 1.0)
    else
        pin.halo:SetVertexColor(0.96, 0.76, 0.28, 0.72)
        pin.core:SetVertexColor(0.99, 0.86, 0.44, 0.98)
    end
end

local function AcquireFogPin(parent, idx)
    local pin = worldFogPins[idx]
    if pin then return pin end

    pin = CreateFrame("Button", nil, parent)
    pin:SetSize(18, 18)
    if type(pin.RegisterForClicks) == "function" then
        pin:RegisterForClicks("LeftButtonUp")
    end

    pin.halo = pin:CreateTexture(nil, "BACKGROUND")
    pin.halo:SetPoint("CENTER", 0, 0)
    pin.halo:SetTexture("Interface\\AddOns\\ForeverTale\\Media\\GlowHalo.tga")

    pin.bg = pin:CreateTexture(nil, "ARTWORK")
    pin.bg:SetPoint("CENTER", 0, 0)
    pin.bg:SetTexture("Interface\\AddOns\\ForeverTale\\Media\\DotSoft.tga")
    pin.bg:SetVertexColor(0.06, 0.05, 0.04, 0.94)

    pin.core = pin:CreateTexture(nil, "OVERLAY")
    pin.core:SetPoint("CENTER", 0, 0)
    pin.core:SetTexture("Interface\\AddOns\\ForeverTale\\Media\\DotSoft.tga")

    pin:SetScript("OnEnter", function(self)
        ApplyFogPinStyle(self, true)
        local p = self._pinData
        if not (GameTooltip and p) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("★ " .. (p.label or ""), 0.98, 0.86, 0.48)
        local zLbl = (p.zoneKey and p.zoneKey ~= "" and (L[p.zoneKey] or p.zoneKey)) or ""
        local coordStr = string.format("(%.1f, %.1f)", p.x or 50, p.y or 50)
        if p.cur and p.max and p.max > 0 then
            GameTooltip:AddLine(string.format("%s %s · %d/%d", zLbl, coordStr, p.cur, p.max), 0.74, 0.70, 0.62)
        elseif zLbl ~= "" then
            GameTooltip:AddLine(zLbl .. " " .. coordStr, 0.74, 0.70, 0.62)
        else
            GameTooltip:AddLine(coordStr, 0.74, 0.70, 0.62)
        end
        GameTooltip:AddLine(L["左键：道路导航至此"], 0.46, 0.94, 0.64)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function(self)
        ApplyFogPinStyle(self, false)
        if GameTooltip then GameTooltip:Hide() end
    end)
    pin:SetScript("OnClick", function(self, btn)
        if btn and btn ~= "LeftButton" then return end
        local p = self._pinData
        if not p then return end
        local title = p.label or p.subzone or L["探索点"]
        if p.cur and p.max and p.max > 0 then
            title = string.format("%s (%d/%d)", title, p.cur + 1, p.max)
        end
        Nav.SetWaypoint(p.mapId, p.x, p.y, title, {
            zoneKey = p.zoneKey,
            subzone = p.subzone,
            achId = p.achId,
            kind = "explore_chain",
        })
        if RefreshWorldMapPins then RefreshWorldMapPins() end
    end)

    pin:Hide()
    worldFogPins[idx] = pin
    return pin
end

local function EnsureWorldMapFogOverlay()
    if worldFogOverlay then return worldFogOverlay end
    if not (WorldMapFrame and type(WorldMapFrame.GetCanvas) == "function") then return nil end
    local canvas = AC.SafeCall(WorldMapFrame.GetCanvas, WorldMapFrame)
    if not canvas then return nil end

    -- Read-only child frame on canvas: ZERO AddDataProvider / AcquirePin taint, ZERO OnUpdate!
    local f = CreateFrame("Frame", "ForeverTaleWorldFogPinsOverlay", canvas)
    f:SetAllPoints(canvas)
    if type(canvas.GetFrameLevel) == "function" then
        f:SetFrameLevel((AC.SafeNumber(AC.SafeCall(canvas.GetFrameLevel, canvas), 1)) + 14)
    end
    if type(f.EnableMouse) == "function" then f:EnableMouse(false) end
    f:Hide()
    worldFogOverlay = f
    AC.worldFogPinsOverlay = f
    return f
end

HideWorldMapPins = function()
    lastFogMapId = nil
    HidePoolFrom(worldFogPins, 1)
    if worldFogOverlay then
        worldFogOverlay:Hide()
    end
end

RefreshWorldMapPins = function()
    if not IsWorldPinsEnabled() then
        HideWorldMapPins()
        return 0
    end
    if not (WorldMapFrame and type(WorldMapFrame.IsShown) == "function" and WorldMapFrame:IsShown()) then
        HideWorldMapPins()
        return 0
    end
    local canvas = (type(WorldMapFrame.GetCanvas) == "function") and AC.SafeCall(WorldMapFrame.GetCanvas, WorldMapFrame) or nil
    if not canvas then
        HideWorldMapPins()
        return 0
    end
    local viewMapId = (type(WorldMapFrame.GetMapID) == "function") and AC.SafeNumber(AC.SafeCall(WorldMapFrame.GetMapID, WorldMapFrame), 0) or 0
    local cw = (type(canvas.GetWidth) == "function") and AC.SafeNumber(AC.SafeCall(canvas.GetWidth, canvas), 0) or 0
    local ch = (type(canvas.GetHeight) == "function") and AC.SafeNumber(AC.SafeCall(canvas.GetHeight, canvas), 0) or 0
    if viewMapId <= 0 or cw < 10 or ch < 10 then
        HideWorldMapPins()
        return 0
    end

    local pins = GetUnexploredPinsForMap(viewMapId)
    if #pins == 0 then
        HideWorldMapPins()
        return 0
    end

    local f = EnsureWorldMapFogOverlay()
    if not f then return 0 end
    lastFogMapId = viewMapId

    local canvasScale = (type(WorldMapFrame.GetCanvasScale) == "function")
        and AC.SafeNumber(AC.SafeCall(WorldMapFrame.GetCanvasScale, WorldMapFrame), 1) or 1
    if canvasScale < 0.3 then canvasScale = 1 end
    local invScale = math.max(0.65, math.min(1.45, 1 / math.sqrt(canvasScale)))

    local activeNav = AC.db and AC.db.activeNav or nil
    local hitSz = math.max(14, math.min(24, math.floor(18 * invScale + 0.5)))
    local haloSz = math.floor(24 * invScale + 0.5)
    local bgSz = math.floor(13 * invScale + 0.5)
    local coreSz = math.floor(8.5 * invScale + 0.5)

    for i = 1, #pins do
        local p = pins[i]
        local pin = AcquireFogPin(f, i)
        pin._pinData = p
        pin._isActiveTarget = (activeNav ~= nil and activeNav.mapId == p.mapId
            and activeNav.subzone ~= "" and activeNav.subzone == p.subzone)
        pin:SetSize(hitSz, hitSz)
        pin.halo:SetSize(haloSz, haloSz)
        pin.bg:SetSize(bgSz, bgSz)
        pin.core:SetSize(coreSz, coreSz)
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", f, "TOPLEFT", (p.x / 100) * cw, -(p.y / 100) * ch)
        ApplyFogPinStyle(pin, false)
        pin:Show()
    end
    HidePoolFrom(worldFogPins, #pins + 1)
    f:Show()
    return #pins
end

local function EnsureWorldMapFogHooks()
    if worldFogHooksInstalled or not WorldMapFrame then return end
    worldFogHooksInstalled = true
    if type(WorldMapFrame.HookScript) == "function" then
        WorldMapFrame:HookScript("OnShow", function()
            if RefreshWorldMapPins then RefreshWorldMapPins() end
        end)
        WorldMapFrame:HookScript("OnHide", function()
            if HideWorldMapPins then HideWorldMapPins() end
        end)
    end
    if type(hooksecurefunc) == "function" then
        if type(WorldMapFrame.SetMapID) == "function" then
            pcall(hooksecurefunc, WorldMapFrame, "SetMapID", function()
                if RefreshWorldMapPins then RefreshWorldMapPins() end
            end)
        end
        if type(WorldMapFrame.OnMapChanged) == "function" then
            pcall(hooksecurefunc, WorldMapFrame, "OnMapChanged", function()
                if RefreshWorldMapPins then RefreshWorldMapPins() end
            end)
        end
        if type(WorldMapFrame.OnCanvasScaleChanged) == "function" then
            pcall(hooksecurefunc, WorldMapFrame, "OnCanvasScaleChanged", function()
                if RefreshWorldMapPins then RefreshWorldMapPins() end
            end)
        end
    end
end

if WorldMapFrame then
    EnsureWorldMapFogHooks()
end

local function GetMinimapViewRadiusYards()
    if C_Minimap and type(C_Minimap.GetViewRadius) == "function" then
        local r = AC.SafeNumber(AC.SafeCall(C_Minimap.GetViewRadius), 0)
        if r and r >= 20 and r <= 1000 then return r end
    end
    local zoom = (Minimap and type(Minimap.GetZoom) == "function")
        and AC.SafeNumber(AC.SafeCall(Minimap.GetZoom, Minimap), 0) or 0
    local indoors = (type(IsIndoors) == "function") and (AC.SafeBool(AC.SafeCall(IsIndoors)) == true) or false
    local tbl = indoors and MINIMAP_RADIUS_INDOOR or MINIMAP_RADIUS_OUTDOOR
    return tbl[zoom] or 200.0
end

local function RenderMinimapRoute()
    if not minimapOverlay then return end
    if not ShouldDrawBuiltInLines() then
        minimapOverlay:Hide()
        return
    end
    if not (Minimap and type(Minimap.GetWidth) == "function") then return end
    if type(Minimap.IsShown) == "function" and not Minimap:IsShown() then
        HidePoolFrom(minimapLines, 1)
        return
    end

    local nav = AC.db and AC.db.activeNav
    local route, segs, _, pInst, pwx, pwy = BuildLiveWorldSegments(nav)
    if not (route and segs and pInst == route.inst and pwx and pwy) then
        HidePoolFrom(minimapLines, 1)
        return
    end

    local mw = AC.SafeNumber(AC.SafeCall(Minimap.GetWidth, Minimap), 140)
    local mh = AC.SafeNumber(AC.SafeCall(Minimap.GetHeight, Minimap), 140)
    local radiusPx = math.min(mw, mh) * 0.47
    local viewYards = GetMinimapViewRadiusYards()
    if radiusPx < 20 or viewYards <= 0 then
        HidePoolFrom(minimapLines, 1)
        return
    end

    local pxPerYard = radiusPx / viewYards
    local rotate = (type(GetCVar) == "function") and (AC.SafeCall(GetCVar, "rotateMinimap") == "1") or false
    local cosF, sinF = 1, 0
    if rotate and type(GetPlayerFacing) == "function" then
        local facing = AC.SafeNumber(AC.SafeCall(GetPlayerFacing), 0)
        cosF = math.cos(facing)
        sinF = math.sin(facing)
    end
    local isSquare = (type(GetMinimapShape) == "function") and (AC.SafeCall(GetMinimapShape) == "SQUARE") or false

    local usedLines = 0
    for i = 1, #segs do
        local s = segs[i]
        if s.state ~= "walked" then
            -- World yards -> East (+dx), North (+dy)
            local axE, ayN = -(s.ay - pwy), (s.ax - pwx)
            local bxE, byN = -(s.by - pwy), (s.bx - pwx)
            local x1, y1, x2, y2
            if rotate then
                x1 = (axE * cosF + ayN * sinF) * pxPerYard
                y1 = (-axE * sinF + ayN * cosF) * pxPerYard
                x2 = (bxE * cosF + byN * sinF) * pxPerYard
                y2 = (-bxE * sinF + byN * cosF) * pxPerYard
            else
                x1, y1 = axE * pxPerYard, ayN * pxPerYard
                x2, y2 = bxE * pxPerYard, byN * pxPerYard
            end

            local cx1, cy1, cx2, cy2
            if isSquare then
                cx1, cy1, cx2, cy2 = ClipSegmentToRect(x1, y1, x2, y2, -radiusPx, -radiusPx, radiusPx, radiusPx)
            else
                cx1, cy1, cx2, cy2 = ClipSegmentToCircle(x1, y1, x2, y2, radiusPx)
            end
            if cx1 then
                local r, g, b, a = 0.98, 0.84, 0.34, 0.92
                if s.state == "active" then
                    r, g, b, a = 0.34, 0.94, 0.88, 0.96
                end
                usedLines = DrawStyledRouteSegment(
                    minimapOverlay, minimapLines, MAX_MINIMAP_LINES, usedLines,
                    "CENTER", cx1, cy1, cx2, cy2,
                    2.6, r, g, b, a, s.offRoad, 6, 5
                )
            end
        end
    end
    HidePoolFrom(minimapLines, usedLines + 1)
end

local function EnsureMinimapOverlay()
    if minimapOverlay then return minimapOverlay end
    if not Minimap then return nil end

    local f = CreateFrame("Frame", "ForeverTaleMinimapRouteOverlay", Minimap)
    f:SetAllPoints(Minimap)
    if type(Minimap.GetFrameLevel) == "function" then
        f:SetFrameLevel((AC.SafeNumber(AC.SafeCall(Minimap.GetFrameLevel, Minimap), 2)) + 3)
    end
    if type(f.EnableMouse) == "function" then f:EnableMouse(false) end

    -- Runs ONLY while minimapOverlay:IsShown() (0% idle CPU when no active route!)
    f:SetScript("OnUpdate", function(_, elapsed)
        minimapAccum = minimapAccum + (elapsed or 0)
        if minimapAccum < 0.05 then return end
        minimapAccum = 0
        RenderMinimapRoute()
    end)
    f:Hide()
    minimapOverlay = f
    AC.minimapRouteOverlay = f
    return f
end

HideRouteOverlays = function()
    if worldOverlay then
        HidePoolFrom(worldLines, 1)
        HidePoolFrom(worldDots, 1)
        if worldDestHalo then worldDestHalo:Hide() end
        if worldDestPin then worldDestPin:Hide() end
        worldOverlay:Hide()
    end
    if minimapOverlay then
        HidePoolFrom(minimapLines, 1)
        minimapOverlay:Hide()
    end
end

RefreshRouteOverlays = function()
    if not ShouldDrawBuiltInLines() then
        HideRouteOverlays()
        return
    end
    local wf = EnsureWorldMapOverlay()
    if wf then
        if WorldMapFrame and type(WorldMapFrame.IsShown) == "function" and WorldMapFrame:IsShown() then
            wf:Show()
            RenderWorldMapRoute()
        else
            wf:Hide()
        end
    end
    local mf = EnsureMinimapOverlay()
    if mf then
        mf:Show()
        RenderMinimapRoute()
    end
end

-- Expose deterministic render triggers & geometry helpers for E2E verification
Nav.RenderWorldMapRoute = RenderWorldMapRoute
Nav.RenderMinimapRoute = RenderMinimapRoute
Nav.RefreshRouteOverlays = RefreshRouteOverlays
Nav.RefreshWorldMapPins = RefreshWorldMapPins
Nav.HideWorldMapPins = HideWorldMapPins
Nav.GetUnexploredPinsForMap = GetUnexploredPinsForMap
Nav.ClipSegmentToRect = ClipSegmentToRect
Nav.ClipSegmentToCircle = ClipSegmentToCircle

local function LookupZoneExplore(zoneKey, charKey)
    return LookupZoneExploreUnified(zoneKey, charKey, true)
end

-- Build distance-sorted list of all missing exploration sub-zones for a zone
function Nav.GetZoneExplorationTargets(zoneKey, charKey)
    local zk = zoneKey
    if not zk or zk == "" then
        local _, curZone = AC.GetPlayerMapInfo()
        zk = curZone
    end
    if not zk or zk == "" then
        return {}, nil
    end
    local ex = LookupZoneExplore(zk, charKey)
    if not ex or ex.completed then return {}, ex end

    local mid = (AC.AtlasData and AC.AtlasData.ResolveZoneMapID and AC.AtlasData.ResolveZoneMapID(zk, charKey)) or 0
    local curMap, px, py = GetCurrentPlayerCoord(mid > 0 and mid or nil)
    local onSameMap = (mid > 0 and curMap == mid and px ~= nil and py ~= nil)

    local targets = {}
    for idx, subName in ipairs(ex.missing or {}) do
        local rMid, rx, ry, prec = Nav.ResolveExploreCoord(zk, subName, mid, idx)
        local dist = nil
        if onSameMap and rx and ry then
            local dx, dy = rx - px, ry - py
            dist = math.sqrt(dx * dx + dy * dy)
        end
        targets[#targets + 1] = {
            subzone = subName,
            zoneKey = zk,
            achId = ex.id,
            mapId = rMid or mid,
            x = rx or 50,
            y = ry or 50,
            precision = prec, -- "exact" | "fog" | "center"
            distPct = dist,
            approxYards = dist and math.floor(dist * 35 + 0.5) or nil,
            dirLabel = (dist and rx and ry) and ComputeDirectionLabel(rx - px, ry - py) or nil,
        }
    end
    if onSameMap then
        table.sort(targets, function(a, b)
            return (a.distPct or 999) < (b.distPct or 999)
        end)
    end
    return targets, ex
end

-- Start or advance Smart Exploration Chain (auto-routes nearest unexplored spot -> auto-advances on discovery!)
function Nav.StartExplorationChain(zoneKey, opts)
    opts = opts or {}
    local zk = zoneKey
    if not zk or zk == "" then
        local _, curZone = AC.GetPlayerMapInfo()
        zk = curZone
    end
    local targets, ex = Nav.GetZoneExplorationTargets(zk)
    if not ex then
        if not opts.quiet then
            AC.Print(L["当前地图暂无对应的官方探索成就。"])
        end
        return false
    end
    if ex.completed or #targets == 0 then
        if AC.db and AC.db.activeNav and AC.db.activeNav.kind == "explore_chain" then
            Nav.ClearWaypoint(true)
        end
        if not opts.quiet then
            AC.Print(string.format(L["★「%s」已 100%% 全图探索制霸！"], ex.name or zk))
        end
        return false
    end

    -- Pin this exploration challenge to HUD too so player sees live progress
    if ex.id and AC.Heritage and AC.Heritage.SetPinnedChallenge then
        if not (AC.charDB and AC.charDB.pinnedHeritageId == ex.id) then
            AC.Heritage.SetPinnedChallenge(ex.id)
        end
    end

    local nxt = targets[1]
    local title = string.format("%s (%d/%d)", nxt.subzone, (ex.cur or 0) + 1, ex.max or 1)
    Nav.SetWaypoint(nxt.mapId, nxt.x, nxt.y, title, {
        kind = "explore_chain",
        zoneKey = zk,
        subzone = nxt.subzone,
        achId = ex.id,
        openMap = opts.openMap,
        quiet = opts.quiet,
    })
    return true, nxt
end

-- Auto-advance exploration chain whenever a sub-zone is discovered! (Event-driven, 0 OnUpdate!)
local function CheckExplorationChainAdvance()
    local nav = AC.db and AC.db.activeNav
    if type(nav) ~= "table" or nav.kind ~= "explore_chain" or not nav.zoneKey or nav.zoneKey == "" then
        return
    end
    if AC.Heritage and AC.Heritage.CheckCurrentZoneRadar then
        AC.Heritage.CheckCurrentZoneRadar(false)
    end
    local ex = LookupZoneExplore(nav.zoneKey)
    if not ex then return end
    if ex.completed then
        Nav.ClearWaypoint(true)
        if AC.Audio and AC.Audio.Play then AC.Audio.Play("glory_achieve") end
        AC.Print(string.format(L["★ 顺路探索完成！「%s」已全部踩亮！"], ex.name or nav.zoneKey))
        return
    end
    -- Check if current target subzone is still missing
    local stillMissing = false
    for _, m in ipairs(ex.missing or {}) do
        if m == nav.subzone then
            stillMissing = true
            break
        end
    end
    if not stillMissing then
        -- Discovered! Automatically lock onto the next nearest missing spot!
        local ok, nxt = Nav.StartExplorationChain(nav.zoneKey, { quiet = true })
        if ok and nxt then
            AC.Print(string.format(L["★ 已踩亮「%s」，3D 路标已自动切至下一处：|cFFF0CB7E%s|r（%.1f, %.1f）"],
                nav.subzone or "", nxt.subzone, nxt.x, nxt.y))
        end
    end
end

AC.RegisterEvent("PLAYER_LOGIN", function()
    EnsureWorldMapFogHooks()
    if AC.db and AC.db.activeNav and AC.db.activeNav.mapId and (AC.Now() - (AC.db.activeNav.setAt or 0)) <= 21600 then
        Nav.ReapplyActiveRoute()
    end
end)
AC.RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if pendingExternalCancel then
        CancelExternalBridge()
    end
end)
local function OnExploreProgressEvent()
    CheckExplorationChainAdvance()
    if RefreshWorldMapPins and WorldMapFrame and type(WorldMapFrame.IsShown) == "function" and WorldMapFrame:IsShown() then
        RefreshWorldMapPins()
    end
end
AC.RegisterEvent("CRITERIA_UPDATE", OnExploreProgressEvent)
AC.RegisterEvent("ACHIEVEMENT_EARNED", OnExploreProgressEvent)
AC.RegisterEvent("ZONE_CHANGED", OnExploreProgressEvent)
AC.RegisterEvent("ZONE_CHANGED_NEW_AREA", OnExploreProgressEvent)
