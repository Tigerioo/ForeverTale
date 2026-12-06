-- ForeverTale: Unified Native 3D Waypoint Navigator & Smart Exploration Chain Engine (v1.5.0)
-- 100% zero CLEU, zero taint, zero idle OnUpdate.
-- Uses WoW Forever 1.60.1 native UiMapPoint + C_Map.SetUserWaypoint + C_SuperTrack.SetSuperTrackedUserWaypoint
-- (with optional TomTom bridge) to turn every gap across Maps, Gear, Quests & Achievements into a 1-click 3D arrow!

local _, AC = ...
local L = AC.L

local Nav = {}
AC.Navigator = Nav

local COMPASS_DIRS = { "东", "东南", "南", "西南", "西", "西北", "北", "东北" }

-- Compact curated landmark coordinates (0..100) for high-frequency Classic exploration sub-zones.
-- Any sub-zone not listed here dynamically falls back to Blizzard's live C_MapExplorationInfo fog-gap solver!
local EXPLORE_LANDMARKS = {
    [1411] = { -- 杜隆塔尔
        ["奥格瑞玛"] = { 46, 12 }, ["钢鬃营地"] = { 54, 42 }, ["剃刀岭"] = { 52, 43 },
        ["森金村"] = { 56, 74 }, ["回音群岛"] = { 62, 82 }, ["试炼谷"] = { 44, 66 },
        ["枯水谷"] = { 39, 53 }, ["提拉加德城堡"] = { 58, 56 }, ["骷髅石"] = { 54, 11 },
        ["雷霆山"] = { 40, 27 }, ["怒水河"] = { 35, 42 },
    },
    [1412] = { -- 莫高雷
        ["血蹄村"] = { 47, 60 }, ["雷霆崖"] = { 40, 28 }, ["赤色石"] = { 60, 20 },
        ["风险投资公司矿洞"] = { 61, 47 }, ["白鬃营地"] = { 39, 60 }, ["纳拉其营地"] = { 45, 76 },
        ["滚岩峡谷"] = { 60, 70 }, ["金枝林地"] = { 48, 35 }, ["风怒山"] = { 53, 14 },
        ["雷角水井"] = { 44, 45 }, ["蛮鬃水井"] = { 42, 16 }, ["冰蹄水井"] = { 53, 66 },
        ["被破坏的车队"] = { 53, 48 }, ["刺背营地"] = { 50, 82 },
    },
    [1413] = { -- 贫瘠之地
        ["十字路口"] = { 51, 30 }, ["棘齿城"] = { 63, 37 }, ["陶拉祖营地"] = { 45, 59 },
        ["荆棘岭"] = { 58, 25 }, ["哀嚎洞穴"] = { 46, 36 }, ["剃刀沼泽"] = { 42, 89 },
        ["剃刀高地"] = { 49, 93 }, ["北方城堡"] = { 62, 54 }, ["甜水绿洲"] = { 55, 43 },
        ["死水绿洲"] = { 55, 32 }, ["遗忘之池"] = { 45, 22 }, ["商旅海岸"] = { 64, 45 },
        ["迅猛龙巢穴"] = { 58, 53 }, ["巴尔莫丹"] = { 48, 84 }, ["黑色荆棘山"] = { 44, 79 },
        ["前沿哨所"] = { 62, 19 }, ["摩尔杉营地"] = { 48, 12 }, ["大裂口"] = { 49, 73 },
        ["恐龙岭"] = { 45, 48 }, ["阿迦玛戈"] = { 44, 15 }, ["格罗多姆农场"] = { 56, 20 },
        ["淤泥沼泽"] = { 56, 7 }, ["博尔加多"] = { 61, 4 }, ["尘风峡谷"] = { 52, 46 },
        ["原野"] = { 42, 69 },
    },
    [1416] = { -- 奥特兰克山脉
        ["达拉然"] = { 18, 76 }, ["破碎岭城堡"] = { 40, 49 }, ["斯特拉恩布莱德"] = { 61, 44 },
        ["加文高地"] = { 34, 42 }, ["格罗尔农场"] = { 32, 34 }, ["冰风营地"] = { 80, 74 },
        ["冷酷山脊"] = { 44, 24 }, ["奥特兰克废墟"] = { 41, 52 }, ["霜狼营地"] = { 54, 34 },
        ["冰血营地"] = { 52, 58 }, ["米雷达尔湖"] = { 58, 74 }, ["洛丹米尔收容所"] = { 19, 83 },
        ["无尽之丘"] = { 48, 38 }, ["山头营地"] = { 36, 17 }, ["冰翼小径"] = { 58, 24 },
    },
    [1417] = { -- 阿拉希高地
        ["避难谷地"] = { 45, 46 }, ["落锤镇"] = { 73, 35 }, ["激流堡"] = { 21, 65 },
        ["石拳大厅"] = { 54, 75 }, ["阿拉希盆地"] = { 46, 46 }, ["枯须峡谷"] = { 68, 70 },
        ["法迪尔海湾"] = { 32, 81 }, ["达比雷农场"] = { 56, 40 }, ["格沙克农场"] = { 60, 54 },
        ["枯木村"] = { 63, 66 }, ["禁锢法阵"] = { 25, 30 }, ["外禁锢法阵"] = { 52, 50 },
        ["东禁锢法阵"] = { 66, 29 }, ["西禁锢法阵"] = { 25, 30 }, ["诺斯弗德农场"] = { 31, 28 },
        ["萨多尔大桥"] = { 45, 89 },
    },
    [1418] = { -- 荒芜之地
        ["卡加斯"] = { 4, 46 }, ["奥达曼"] = { 43, 12 }, ["痛苦堡垒"] = { 42, 27 },
        ["圣者之陵"] = { 51, 34 }, ["阿戈莫德的营地"] = { 53, 43 }, ["莱瑟罗峡谷"] = { 72, 48 },
        ["博夫营地"] = { 26, 44 }, ["卡格营地"] = { 17, 62 }, ["尘风洞穴"] = { 4, 61 },
        ["海市蜃楼"] = { 68, 26 }, ["落锤废墟"] = { 50, 62 }, ["迷失者峡谷"] = { 34, 62 },
        ["柯什营地"] = { 60, 22 }, ["荒芜营地"] = { 26, 62 },
    },
    [1419] = { -- 诅咒之地
        ["守望堡"] = { 66, 19 }, ["黑暗之门"] = { 58, 52 }, ["风暴祭坛"] = { 40, 31 },
        ["巨槌要塞"] = { 42, 14 }, ["腐烂之痕"] = { 48, 55 }, ["巨蛇盘踞处"] = { 57, 30 },
        ["魔誓营地"] = { 63, 29 }, ["上升之谷"] = { 42, 37 }, ["红尘营地"] = { 44, 44 },
    },
    [1420] = { -- 提瑞斯法林地
        ["布瑞尔"] = { 60, 52 }, ["丧钟镇"] = { 31, 64 }, ["血色修道院"] = { 85, 32 },
        ["亡灵壁垒"] = { 83, 69 }, ["提瑞斯法林地"] = { 55, 50 }, ["阿加曼德磨坊"] = { 46, 36 },
        ["巴尼尔农场"] = { 74, 60 }, ["索利丹农场"] = { 36, 51 }, ["澈水湖"] = { 67, 46 },
        ["静水池"] = { 60, 66 }, ["加伦鬼屋"] = { 54, 40 }, ["冷炉庄园"] = { 53, 56 },
        ["毒蛛峡谷"] = { 88, 48 }, ["耳语海岸"] = { 36, 42 }, ["洛丹伦废墟"] = { 62, 68 },
        ["夜行蜘蛛洞穴"] = { 26, 59 },
    },
    [1421] = { -- 银松森林
        ["瑟伯切尔"] = { 45, 41 }, ["影牙城堡"] = { 44, 67 }, ["焚木村"] = { 58, 63 },
        ["安伯米尔"] = { 60, 63 }, ["芬里斯岛"] = { 68, 26 }, ["格雷迈恩之墙"] = { 46, 86 },
        ["伯尔根的挖掘场"] = { 55, 47 }, ["深要素矿洞"] = { 56, 46 }, ["奥森农场"] = { 45, 51 },
        ["北方海岸"] = { 36, 26 }, ["闪光湖岸"] = { 50, 29 }, ["马尔登果园"] = { 45, 22 },
        ["亡者农场"] = { 56, 12 }, ["瓦尔甘的农场"] = { 54, 34 }, ["伊斯利恩哨塔"] = { 42, 74 },
    },
    [1422] = { -- 西瘟疫之地
        ["寒风营地"] = { 43, 84 }, ["安多哈尔废墟"] = { 42, 68 }, ["凯尔达隆"] = { 69, 73 },
        ["通灵学院"] = { 69, 73 }, ["壁炉谷"] = { 46, 17 }, ["北山伐木场"] = { 52, 33 },
        ["索多里尔河"] = { 68, 48 }, ["费尔斯通农场"] = { 37, 56 }, ["达尔松之泪"] = { 46, 52 },
        ["哭泣洞穴"] = { 64, 58 }, ["嚎哭鬼屋"] = { 54, 64 }, ["盖罗恩农场"] = { 62, 58 },
        ["悔恨岭"] = { 27, 58 },
    },
    [1423] = { -- 东瘟疫之地
        ["圣光之愿礼拜堂"] = { 81, 59 }, ["斯坦索姆"] = { 30, 14 }, ["病木林"] = { 36, 25 },
        ["达隆郡"] = { 37, 84 }, ["考林路口"] = { 56, 65 }, ["提尔之手"] = { 83, 80 },
        ["皇冠哨塔"] = { 39, 75 }, ["东墙哨塔"] = { 67, 42 }, ["北地哨塔"] = { 52, 24 },
        ["病木哨塔"] = { 22, 33 }, ["玛瑞斯农场"] = { 27, 74 }, ["蘑菇谷"] = { 34, 44 },
        ["感染之痕"] = { 53, 47 }, ["黑木湖"] = { 51, 41 }, ["奎尔林斯小屋"] = { 53, 21 },
        ["祖玛沙尔"] = { 70, 14 }, ["诺斯帕斯哨塔"] = { 53, 24 }, ["剧毒林地"] = { 76, 37 },
        ["索多里尔河"] = { 12, 66 }, ["恐怖谷"] = { 19, 69 }, ["魔刃之痕"] = { 52, 54 },
        ["墓穴"] = { 28, 86 },
    },
    [1424] = { -- 希尔斯布莱德丘陵
        ["南海镇"] = { 50, 57 }, ["塔伦米尔"] = { 62, 20 }, ["敦霍尔德城堡"] = { 75, 42 },
        ["丹加洛克"] = { 69, 72 }, ["希尔斯布莱德农场"] = { 34, 41 }, ["碧玉矿洞"] = { 30, 36 },
        ["奈杉德哨岗"] = { 49, 46 }, ["达拉然巨坑"] = { 30, 16 }, ["东海岸"] = { 61, 63 },
        ["西海岸"] = { 37, 63 }, ["雪人洞穴"] = { 45, 31 }, ["净化之岛"] = { 27, 82 },
    },
    [1425] = { -- 辛特兰
        ["鹰巢山"] = { 14, 45 }, ["恶齿村"] = { 77, 79 }, ["辛萨罗"] = { 63, 74 },
        ["沙德拉洛"] = { 34, 72 }, ["祖尔祭坛"] = { 48, 67 }, ["奎尔丹尼小屋"] = { 32, 46 },
        ["瑟拉丹"] = { 63, 24 }, ["爬虫废墟"] = { 51, 51 }, ["隐匿石"] = { 40, 58 },
        ["望海崖"] = { 80, 48 }, ["瓦罗温湖"] = { 41, 45 }, ["斯干比"] = { 58, 41 },
        ["阿戈瓦沙"] = { 27, 48 }, ["枯木巨魔营地"] = { 24, 65 },
    },
    [1426] = { -- 丹莫罗
        ["卡拉诺斯"] = { 46, 52 }, ["铁炉堡"] = { 54, 34 }, ["诺莫瑞根"] = { 24, 39 },
        ["烈酒村"] = { 35, 53 }, ["寒脊山谷"] = { 29, 71 }, ["古博拉采掘场"] = { 69, 55 },
        ["冻土农场"] = { 63, 50 }, ["冰流湖"] = { 36, 42 }, ["闪光岭"] = { 33, 52 },
        ["西泉哨岗"] = { 28, 60 }, ["东泉哨岗"] = { 63, 50 }, ["北门哨岗"] = { 83, 39 },
        ["南门哨岗"] = { 85, 50 }, ["铁环营地"] = { 77, 62 }, ["霜鬃巨魔洞穴"] = { 42, 65 },
        ["盔枕湖"] = { 75, 52 }, ["雾松避难所"] = { 43, 47 }, ["安威玛尔"] = { 29, 71 },
    },
    [1427] = { -- 灼热峡谷
        ["瑟银哨塔"] = { 38, 28 }, ["大熔炉"] = { 48, 52 }, ["黑炭谷"] = { 65, 62 },
        ["火痕哨岗"] = { 22, 74 }, ["灰烬之海"] = { 45, 72 }, ["尘火谷"] = { 69, 34 },
        ["熏火谷"] = { 28, 48 },
    },
    [1428] = { -- 燃烧平原
        ["摩根的岗哨"] = { 84, 68 }, ["烈焰峰"] = { 65, 24 }, ["黑石山"] = { 28, 36 },
        ["风暴祭坛"] = { 17, 29 }, ["索瑞森废墟"] = { 65, 42 }, ["巨槌石"] = { 80, 45 },
        ["灰烬之柱"] = { 48, 54 }, ["黑石要塞"] = { 43, 36 }, ["龙翼山谷"] = { 58, 64 },
        ["恐怖图腾营地"] = { 30, 56 },
    },
    [1429] = { -- 艾尔文森林
        ["闪金镇"] = { 42, 65 }, ["北郡山谷"] = { 49, 41 }, ["水晶湖"] = { 54, 66 },
        ["东谷伐木场"] = { 83, 66 }, ["阿祖拉之塔"] = { 65, 69 }, ["布莱克威尔南瓜田"] = { 69, 79 },
        ["斯通菲尔德农场"] = { 34, 83 }, ["马科伦农场"] = { 43, 86 }, ["法戈第矿洞"] = { 39, 82 },
        ["玉石矿洞"] = { 61, 51 }, ["明镜湖"] = { 29, 63 }, ["石碑湖"] = { 56, 65 },
    },
    [1430] = { -- 逆风小径
        ["卡拉赞"] = { 46, 75 }, ["罪恶谷"] = { 38, 61 }, ["逆风营地"] = { 40, 32 },
    },
    [1431] = { -- 暮色森林
        ["夜色镇"] = { 74, 46 }, ["乌鸦岭"] = { 20, 55 }, ["乌鸦岭墓地"] = { 20, 45 },
        ["黎明森林"] = { 48, 70 }, ["烂果园"] = { 63, 72 }, ["宁静花园墓场"] = { 78, 35 },
        ["藏尸者的妻子"] = { 38, 39 }, ["阳光树林"] = { 46, 38 }, ["沃古尔食人魔山"] = { 35, 74 },
        ["静谧小径"] = { 50, 42 }, ["烂木园"] = { 63, 70 }, ["约根农场"] = { 50, 77 },
        ["庄园"] = { 28, 31 },
    },
    [1432] = { -- 洛克莫丹
        ["塞尔萨玛"] = { 35, 48 }, ["巨石水坝"] = { 47, 13 }, ["国王谷"] = { 20, 77 },
        ["莫格罗什要塞"] = { 70, 26 }, ["铁环挖掘场"] = { 66, 62 }, ["远行者小屋"] = { 83, 64 },
        ["灰爪山"] = { 41, 66 }, ["洛克湖"] = { 47, 45 }, ["银泉矿洞"] = { 35, 22 },
        ["石碑湖"] = { 58, 38 }, ["北门哨岗"] = { 22, 18 },
    },
    [1433] = { -- 赤脊山
        ["湖畔镇"] = { 27, 44 }, ["止水湖"] = { 40, 52 }, ["石堡要塞"] = { 66, 52 },
        ["加拉德尔山谷"] = { 77, 68 }, ["撕裂者营地"] = { 62, 42 }, ["赤脊峡谷"] = { 32, 22 },
        ["伦德营地"] = { 35, 13 }, ["奥瑟尔伐木场"] = { 38, 38 }, ["三岔路口"] = { 16, 62 },
        ["黑石营地"] = { 76, 48 }, ["湖畔大道"] = { 44, 70 },
    },
    [1434] = { -- 荆棘谷
        ["藏宝海湾"] = { 27, 77 }, ["格罗姆高营地"] = { 32, 29 }, ["反抗军营地"] = { 38, 4 },
        ["奈辛瓦里远征队营地"] = { 35, 11 }, ["古拉巴什竞技场"] = { 30, 47 }, ["祖尔格拉布"] = { 53, 18 },
        ["风险投资公司营地"] = { 42, 43 }, ["库尔森的营地"] = { 44, 9 }, ["祖昆达废墟"] = { 24, 11 },
        ["巴拉尔废墟"] = { 29, 19 }, ["卡莱废墟"] = { 33, 15 }, ["祖玛维废墟"] = { 47, 40 },
        ["血帆营地"] = { 30, 81 }, ["哈圭罗岛"] = { 25, 83 }, ["野蛮海岸"] = { 33, 65 },
        ["晶脉矿洞"] = { 40, 50 }, ["水晶湖"] = { 43, 35 }, ["米扎废墟"] = { 37, 51 },
        ["阿博拉兹废墟"] = { 39, 58 }, ["朱布瓦尔废墟"] = { 34, 52 }, ["莫什奥格食人魔山"] = { 48, 28 },
        ["巴里亚曼废墟"] = { 44, 34 }, ["卡拉赞"] = { 42, 20 }, ["赞吉尔废墟"] = { 36, 63 },
        ["雾谷"] = { 32, 66 }, ["薄雾海岸"] = { 25, 62 }, ["纳菲瑞提湖"] = { 43, 21 },
    },
    [1435] = { -- 悲伤沼泽
        ["斯通纳德"] = { 46, 55 }, ["沉没的神庙"] = { 69, 52 }, ["断矛路口"] = { 26, 54 },
        ["避难营"] = { 26, 32 }, ["芦苇海滩"] = { 88, 48 }, ["泪水之池"] = { 65, 53 },
        ["农田"] = { 60, 26 }, ["迷雾谷"] = { 16, 42 }, ["流沙泥潭"] = { 48, 36 },
        ["伊萨里奥斯的洞穴"] = { 22, 62 }, ["失落的神庙"] = { 70, 50 },
    },
    [1436] = { -- 西部荒野
        ["哨兵岭"] = { 56, 48 }, ["月溪镇"] = { 43, 66 }, ["死亡矿井"] = { 42, 71 },
        ["西部荒野灯塔"] = { 30, 86 }, ["萨丁农场"] = { 56, 31 }, ["摩尔森农场"] = { 45, 35 },
        ["詹戈洛德矿洞"] = { 44, 24 }, ["金海岸矿洞"] = { 32, 44 }, ["阿历克斯顿农场"] = { 38, 52 },
        ["法布隆南瓜农场"] = { 44, 18 }, ["死亡农田"] = { 55, 72 }, ["匕首岭"] = { 46, 78 },
        ["德米特的农场"] = { 49, 20 }, ["长滩"] = { 29, 64 },
    },
    [1437] = { -- 湿地
        ["米奈希尔港"] = { 10, 58 }, ["丹莫德"] = { 47, 17 }, ["恐龙岭"] = { 48, 48 },
        ["维尔加挖掘场"] = { 36, 44 }, ["格瑞姆巴托"] = { 74, 68 }, ["丹奥加兹"] = { 52, 70 },
        ["绿带草地"] = { 58, 50 }, ["黑铁营地"] = { 60, 27 }, ["怒牙营地"] = { 46, 42 },
        ["蓝腮沼泽"] = { 22, 34 }, ["莫斯海德农场"] = { 52, 62 }, ["日落沼泽"] = { 28, 25 },
        ["盐沫沼泽"] = { 19, 44 }, ["龙喉营地"] = { 47, 46 }, ["铁须之墓"] = { 44, 25 },
    },
    [1438] = { -- 泰达希尔
        ["达纳苏斯"] = { 36, 49 }, ["多兰纳尔"] = { 56, 58 }, ["幽影谷"] = { 58, 41 },
        ["鲁瑟兰村"] = { 55, 92 }, ["班尼希尔山谷"] = { 44, 52 }, ["神谕林地"] = { 38, 33 },
        ["涌泉湖"] = { 44, 30 }, ["星风村"] = { 66, 55 }, ["大树"] = { 46, 62 },
        ["奥达希尔"] = { 58, 39 }, ["池塘"] = { 52, 50 },
    },
    [1439] = { -- 黑海岸
        ["奥伯丁"] = { 37, 44 }, ["壁泉河"] = { 44, 36 }, ["主宰之剑"] = { 38, 86 },
        ["古树之林"] = { 44, 76 }, ["阿米萨尔村"] = { 43, 56 }, ["巴莎兰"] = { 54, 33 },
        ["玛塞斯特拉废墟"] = { 59, 21 }, ["亚米萨兰"] = { 40, 62 }, ["雷姆洛斯神殿"] = { 50, 26 },
    },
    [1440] = { -- 灰谷
        ["阿斯特兰纳"] = { 36, 50 }, ["碎木岗哨"] = { 73, 62 }, ["佐拉姆加前哨站"] = { 12, 33 },
        ["黑暗深渊"] = { 14, 13 }, ["迈斯特拉岗哨"] = { 26, 37 }, ["林歌神殿"] = { 87, 43 },
        ["战歌伐木营地"] = { 88, 56 }, ["萨提纳尔"] = { 80, 48 }, ["冥火岭"] = { 56, 46 },
        ["坠星湖"] = { 66, 82 }, ["银风避难所"] = { 50, 66 }, ["密斯特拉湖"] = { 49, 70 },
        ["艾森娜神殿"] = { 22, 53 }, ["月神殿"] = { 35, 34 }, ["伊瑞斯湖"] = { 45, 45 },
        ["绿爪村"] = { 73, 72 }, ["雷霆崖"] = { 62, 50 }, ["夜歌森林"] = { 62, 48 },
    },
    [1441] = { -- 千针石林
        ["乱风岗"] = { 45, 50 }, ["闪光平原"] = { 78, 76 }, ["黑云峰"] = { 36, 38 },
        ["萨兰纳尔"] = { 8, 19 }, ["裂蹄堡"] = { 42, 40 }, ["风巢"] = { 18, 34 },
        ["升降梯"] = { 32, 22 }, ["风蚀台地"] = { 54, 42 }, ["高压山谷"] = { 64, 52 },
    },
    [1442] = { -- 石爪山脉
        ["烈日石居"] = { 47, 60 }, ["石爪峰"] = { 36, 12 }, ["狂风峭壁"] = { 62, 54 },
        ["焦炭谷"] = { 33, 68 }, ["风剪矿洞"] = { 65, 51 }, ["蛛网小径"] = { 58, 72 },
        ["玛拉卡金"] = { 71, 92 }, ["峭壁湖"] = { 48, 41 }, ["暗色湖"] = { 53, 44 },
        ["巨木谷"] = { 58, 86 }, ["阿帕拉耶营地"] = { 77, 90 },
    },
    [1443] = { -- 凄凉之地
        ["尼耶尔前哨站"] = { 66, 10 }, ["葬影村"] = { 24, 71 }, ["玛拉顿"] = { 29, 62 },
        ["科多兽坟场"] = { 50, 56 }, ["萨格隆"] = { 75, 22 }, ["玛诺洛克集会所"] = { 55, 76 },
        ["吉尔吉斯村"] = { 36, 78 }, ["玛格拉姆村"] = { 72, 72 }, ["考米克小屋"] = { 62, 38 },
        ["闪电之拳"] = { 38, 28 }, ["雷斧堡垒"] = { 55, 26 }, ["艾瑟雷索"] = { 38, 26 },
        ["幽灵岗哨"] = { 26, 36 }, ["乱石谷"] = { 47, 78 }, ["沙纳尔神殿"] = { 50, 86 },
    },
    [1444] = { -- 菲拉斯
        ["羽月要塞"] = { 30, 44 }, ["莫沙彻营地"] = { 75, 44 }, ["厄运之槌"] = { 62, 30 },
        ["双塔山"] = { 45, 16 }, ["恐怖之岛"] = { 28, 74 }, ["被遗忘的海岸"] = { 44, 42 },
        ["萨尔多岛"] = { 28, 46 }, ["拉瑞斯小亭"] = { 76, 37 }, ["戈杜尼前哨站"] = { 76, 30 },
        ["低地荒野"] = { 82, 42 }, ["高地荒野"] = { 85, 54 }, ["加德米尔湖"] = { 52, 46 },
        ["鸦风废墟"] = { 41, 18 }, ["索兰萨尔废墟"] = { 26, 52 }, ["伊斯迪尔废墟"] = { 59, 72 },
        ["梦境之树"] = { 51, 11 },
    },
    [1445] = { -- 尘泥沼泽
        ["塞拉摩岛"] = { 66, 48 }, ["蕨墙村"] = { 35, 30 }, ["奥妮克希亚的巢穴"] = { 52, 76 },
        ["泥链营地"] = { 42, 74 }, ["奥卡兹岛"] = { 76, 18 }, ["黑蹄村"] = { 42, 16 },
        ["北方哨塔"] = { 47, 24 },
    },
    [1446] = { -- 塔纳利斯
        ["加基森"] = { 52, 28 }, ["热砂港"] = { 67, 23 }, ["祖尔法拉克"] = { 38, 20 },
        ["时光之穴"] = { 64, 50 }, ["破碎石柱"] = { 52, 45 }, ["落帆海湾"] = { 72, 47 },
        ["天涯海滩"] = { 54, 92 }, ["安戈洛环形山"] = { 28, 56 }, ["沙槌营地"] = { 40, 56 },
        ["落日高地"] = { 38, 30 }, ["东月废墟"] = { 46, 64 }, ["南月废墟"] = { 40, 72 },
        ["南海海盗营地"] = { 72, 46 }, ["腐化之巢"] = { 34, 45 }, ["大裂口"] = { 56, 70 },
        ["清泉平原"] = { 40, 38 }, ["闪光湖"] = { 52, 22 }, ["流沙岗哨"] = { 39, 30 },
        ["热砂湾"] = { 66, 28 }, ["奥丹姆"] = { 36, 82 },
    },
    [1447] = { -- 艾萨拉
        ["瓦罗莫克"] = { 22, 50 }, ["风暴海湾"] = { 54, 56 }, ["乌索兰"] = { 44, 24 },
        ["埃达拉斯废墟"] = { 36, 52 }, ["拉文凯斯雕像"] = { 72, 85 }, ["哈尔达营地"] = { 20, 62 },
        ["门纳尔湖"] = { 39, 76 }, ["锯齿暗礁"] = { 74, 52 }, ["拉玛斯废墟"] = { 52, 30 },
        ["辛玛洛神殿"] = { 34, 46 }, ["暗影之歌神殿"] = { 16, 72 }, ["亚考兰神殿"] = { 78, 38 },
        ["木喉营地"] = { 38, 33 }, ["塔伦迪斯营地"] = { 12, 77 }, ["比特威治"] = { 60, 18 },
        ["勒加什营地"] = { 52, 22 }, ["萨拉斯营地"] = { 55, 28 }, ["南山海滩"] = { 30, 76 },
        ["破碎海岸"] = { 46, 82 },
    },
    [1448] = { -- 费伍德森林
        ["血毒岗哨"] = { 34, 52 }, ["刺枝林地"] = { 62, 24 }, ["翡翠圣地"] = { 51, 82 },
        ["铁木森林"] = { 48, 25 }, ["加德纳尔"] = { 36, 59 }, ["死木村"] = { 48, 88 },
        ["魔爪村"] = { 62, 12 }, ["碎痕谷"] = { 42, 42 }, ["碧火谷"] = { 41, 80 },
        ["碧火小径"] = { 40, 22 }, ["摩罗萨兰"] = { 39, 67 }, ["铁木山洞"] = { 54, 16 },
    },
    [1449] = { -- 安戈洛环形山
        ["马绍尔营地"] = { 44, 10 }, ["火羽山"] = { 50, 48 }, ["拉卡利油沼"] = { 54, 24 },
        ["沼泽地"] = { 64, 56 }, ["恐怖小道"] = { 32, 74 }, ["巨痕谷"] = { 48, 82 },
        ["蘑菇石"] = { 64, 16 },
    },
    [1450] = { -- 月光林地
        ["月神湖"] = { 52, 45 }, ["永夜港"] = { 52, 36 },
    },
    [1451] = { -- 希利苏斯
        ["塞纳里奥要塞"] = { 51, 38 }, ["安其拉"] = { 28, 90 }, ["甲虫之墙"] = { 30, 86 },
        ["亚什虫巢"] = { 46, 22 }, ["佐拉虫巢"] = { 28, 52 }, ["雷戈虫巢"] = { 56, 72 },
        ["水晶谷"] = { 22, 16 }, ["南风村"] = { 63, 46 }, ["勇士之墓"] = { 38, 44 },
    },
    [1452] = { -- 冬泉谷
        ["永望镇"] = { 61, 38 }, ["暗语峡谷"] = { 58, 78 }, ["坠星村"] = { 65, 42 },
        ["凯斯利尔湖"] = { 54, 41 }, ["霜刀石"] = { 49, 10 }, ["枭翼树林"] = { 66, 20 },
        ["冬泉村"] = { 68, 36 }, ["霜语峡谷"] = { 60, 74 }, ["冰蓟岭"] = { 68, 42 },
        ["隐秘小林"] = { 63, 18 }, ["马兹拉罗"] = { 40, 45 }, ["木喉要塞"] = { 28, 36 },
        ["蓝翼栖地"] = { 56, 52 },
    },
}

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

-- Resolve a sub-zone exploration coordinate on a zone map (curated exact -> fog gap fallback -> map center)
function Nav.ResolveExploreCoord(zoneKey, subzoneName, mapId, fallbackIdx)
    local mid = mapId or (AC.AtlasData and AC.AtlasData.ResolveZoneMapID and AC.AtlasData.ResolveZoneMapID(zoneKey))
    if not mid or mid <= 0 then return nil, nil, nil, "none" end

    local ztbl = EXPLORE_LANDMARKS[mid]
    if ztbl and type(subzoneName) == "string" and subzoneName ~= "" then
        local exact = ztbl[subzoneName]
        if exact then return mid, exact[1], exact[2], "exact" end
        local low = subzoneName:lower()
        for k, xy in pairs(ztbl) do
            if k:lower() == low or k:find(subzoneName, 1, true) or subzoneName:find(k, 1, true) then
                return mid, xy[1], xy[2], "exact"
            end
        end
    end

    -- Dynamic native fog-gap solver (handles all WoW Forever new zones & unmapped sub-zones!)
    local fogPts = Nav.FindUnexploredFogPoints(mid)
    if #fogPts > 0 then
        local pick = fogPts[((fallbackIdx or 1) - 1) % #fogPts + 1]
        return mid, pick.x, pick.y, "fog"
    end
    return mid, 50.0, 50.0, "center"
end

-- Unified 1-Click Native 3D Waypoint Setter (Blizzard UserWaypoint + SuperTrack + optional TomTom)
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

    -- Optional TomTom mirror if user has TomTom installed
    if type(TomTom) == "table" and type(TomTom.AddWaypoint) == "function" then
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
    if wantMap and not (type(InCombatLockdown) == "function" and AC.SafeBool(AC.SafeCall(InCombatLockdown)) == true) then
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

    Nav.ShowArrow()

    if AC.Audio and AC.Audio.Play and not opts.silent then
        AC.Audio.Play(opts.kind == "explore_chain" and "subtle_ping" or "ui_save")
    end
    if not opts.quiet then
        local where = (mapName ~= "") and (mapName .. " ") or ""
        AC.Print(string.format(L["已开启导航箭头：|cFFF0CB7E%s|r（%s%.1f, %.1f · 左键开地图 / 右键取消）"], label, where, x, y))
    end
    if AC.RefreshHUD then AC.RefreshHUD() end
    return okNative or true
end

function Nav.OpenTargetMap(mapId)
    local mid = tonumber(mapId) or (AC.db and AC.db.activeNav and AC.db.activeNav.mapId) or 0
    if mid <= 0 then return end
    if type(InCombatLockdown) == "function" and AC.SafeBool(AC.SafeCall(InCombatLockdown)) == true then return end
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
    if C_Map and type(C_Map.ClearUserWaypoint) == "function" then
        pcall(C_Map.ClearUserWaypoint)
    end
    if AC.db then
        AC.db.activeNav = nil
    end
    Nav.HideArrow()
    if not quiet then
        AC.Print(L["已清除当前导航路标。"])
    end
    if AC.RefreshHUD then AC.RefreshHUD() end
end

-- Exact cross-zone continental bearing & yardage via C_Map.GetWorldPosFromMapPos (falls back cleanly to same-map coords)
local function ComputeLiveBearing(nav)
    if type(nav) ~= "table" or not nav.mapId then return nil end
    local curMap, pxPct, pyPct = GetCurrentPlayerCoord()
    local sameMap = (curMap == nav.mapId) and (pxPct ~= nil) and (pyPct ~= nil)
    local yards, targetAngle, dirLabel, sameContinent = nil, nil, nil, false

    -- 1. Try Blizzard continental world coordinates (works EVEN across different zones on the same continent!)
    if curMap and curMap > 0 and pxPct and pyPct
        and C_Map and type(C_Map.GetWorldPosFromMapPos) == "function"
        and type(CreateVector2D) == "function" then
        local okP, pInst, pWorld = pcall(C_Map.GetWorldPosFromMapPos, curMap, CreateVector2D(pxPct / 100, pyPct / 100))
        local okT, tInst, tWorld = pcall(C_Map.GetWorldPosFromMapPos, nav.mapId, CreateVector2D((nav.x or 50) / 100, (nav.y or 50) / 100))
        if okP and okT and pInst and tInst and pInst == tInst
            and type(pWorld) == "table" and type(tWorld) == "table"
            and type(pWorld.x) == "number" and type(tWorld.x) == "number" then
            local dNorth = tWorld.x - pWorld.x
            local dWest = tWorld.y - pWorld.y
            yards = math.sqrt(dNorth * dNorth + dWest * dWest)
            targetAngle = math.atan2(dWest, dNorth) -- CCW from North, matching GetPlayerFacing()!
            dirLabel = ComputeDirectionLabel(-dWest, -dNorth) -- screen +X = East (-dWest), +Y = South (-dNorth)
            sameContinent = true
        end
    end

    -- 2. Same-map coordinate fallback (also used in headless Lua 5.1 tests)
    if not sameContinent and sameMap then
        local dx = (nav.x or 50) - pxPct
        local dy = (nav.y or 50) - pyPct
        local distPct = math.sqrt(dx * dx + dy * dy)
        yards = distPct * 35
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
        if live.relAngle ~= nil and type(navFrame.arrow.SetRotation) == "function" then
            navFrame.arrow:SetRotation(live.relAngle)
        end
        if yds <= 22 then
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
    local f = CreateFrame("Button", "ForeverTaleNavArrow", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(236, 58)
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

    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        f:SetBackdropColor(0.06, 0.052, 0.044, 0.92)
        f:SetBackdropBorderColor(0.86, 0.68, 0.30, 0.92)
    end

    f.halo = f:CreateTexture(nil, "BACKGROUND")
    f.halo:SetSize(56, 56)
    f.halo:SetPoint("LEFT", 4, 0)
    f.halo:SetTexture("Interface\\AddOns\\ForeverTale\\Media\\GlowHalo.tga")
    f.halo:SetVertexColor(0.94, 0.74, 0.28, 0.38)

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

local function LookupZoneExplore(zoneKey, charKey)
    if not zoneKey or zoneKey == "" then return nil end
    if AC.Heritage and AC.Heritage.GetExploreByZone then
        local hit = AC.Heritage.GetExploreByZone(zoneKey)
        if hit then return hit end
    end
    -- Fallback directly to SavedVariables legacySnapshot (works before ScanAll finishes & for offline alts)
    local db = (AC.Analytics and AC.Analytics.GetCharacterDB) and select(1, AC.Analytics.GetCharacterDB(charKey)) or AC.db
    local snap = db and db.legacySnapshot
    if type(snap) == "table" then
        local canon = (AC.AtlasData and AC.AtlasData.ResolveCanonicalKey) and AC.AtlasData.ResolveCanonicalKey(zoneKey) or zoneKey
        for _, entry in pairs(snap) do
            if type(entry) == "table" and (entry.isZoneExplore or (type(entry.name) == "string" and (entry.name:find("^探索") or entry.name:find("^Explore ")))) then
                local zk = entry.zoneKey or (entry.name and entry.name:gsub("^探索", ""):gsub("^Explore%s+", "")) or ""
                if zk == zoneKey or zk == canon or (zk ~= "" and (zoneKey:find(zk, 1, true) or zk:find(zoneKey, 1, true))) then
                    return entry
                end
            end
        end
    end
    return nil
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
    if AC.db and AC.db.activeNav and AC.db.activeNav.mapId and (AC.Now() - (AC.db.activeNav.setAt or 0)) <= 21600 then
        Nav.ShowArrow()
    end
end)
AC.RegisterEvent("CRITERIA_UPDATE", CheckExplorationChainAdvance)
AC.RegisterEvent("ACHIEVEMENT_EARNED", CheckExplorationChainAdvance)
AC.RegisterEvent("ZONE_CHANGED", CheckExplorationChainAdvance)
AC.RegisterEvent("ZONE_CHANGED_NEW_AREA", CheckExplorationChainAdvance)
