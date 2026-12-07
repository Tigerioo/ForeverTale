-- ForeverTale: Comprehensive Lightweight Guidance Engine (v1.5.0)
-- Zero heavy static DB bloat (<35KB), zero CLEU, zero taint, zero idle OnUpdate.
-- Powers in-context guidance across the entire journal:
--   1. All 33 Classic + WoW Forever 1.60.1 Dungeon/Raid Entrances & Highlights
--   2. Live Quest-Chain Progress Tracker (C_QuestLog.IsQuestFlaggedCompleted)
--   3. Native Transmog/Collection Drop Resolver (C_TransmogCollection.GetAppearanceSourceDrops) + Waypoint Matcher
--   4. Leveling Iconic Gear Milestones by Class & Level Band
--   5. All 65 Blizzard Heritage Challenges + Smart Top-5 Easiest Legacy Recommender
--   6. All 66 Wax-Seal Tips & 8 Secret Feat Riddle Clues

local _, AC = ...
local L = AC.L

local Guide = {}
AC.Guide = Guide

-- ============================================================================
-- 1. All 33 Classic + WoW Forever 1.60.1 Dungeon & Raid Entrances
-- ============================================================================
local DUNGEON_GUIDES = {
    -- Classic 5-Man Dungeons
    {
        key = "rfc", name = "怒焰裂谷", en = "Ragefire Chasm", boss = "巴扎兰",
        lv = "13–18", minLv = 13, maxLv = 18, mapId = 1454, x = 51.5, y = 49.7, zone = "奥格瑞玛", isForever = false,
        tip = "奥格瑞玛暗影裂口深处；部落新手第一座副本，顺路接暗影裂口全部任务一趟清完。",
    },
    {
        key = "wc", name = "哀嚎洞穴", en = "Wailing Caverns", boss = "吞噬者穆坦努斯",
        lv = "17–24", minLv = 17, maxLv = 24, mapId = 1413, x = 46.0, y = 36.4, zone = "贫瘠之地", isForever = false,
        tip = "十字路口西南山洞内；击败 4 位尖牙德鲁伊后护送纳拉雷克斯唤醒尾王穆坦努斯。",
    },
    {
        key = "dm", name = "死亡矿井", en = "The Deadmines", boss = "艾德温·范克里夫",
        lv = "17–26", minLv = 17, maxLv = 26, mapId = 1436, x = 42.5, y = 71.7, zone = "西部荒野", isForever = false,
        tip = "月溪镇废弃矿洞深处；联盟务必先做完哨兵岭「迪菲亚兄弟会」任务链再进本拿蓝装奖励！",
    },
    {
        key = "sfk", name = "影牙城堡", en = "Shadowfang Keep", boss = "大法师阿鲁高",
        lv = "22–30", minLv = 22, maxLv = 30, mapId = 1421, x = 44.8, y = 67.8, zone = "银松森林", isForever = false,
        tip = "银松森林焚木村西侧城堡；物理与法系 25 级前后优质蓝装圣地（阿鲁高法袍 / 陨星碎片）。",
    },
    {
        key = "stockade", name = "暴风城监狱", en = "The Stockade", boss = "巴基尔·斯瑞德",
        lv = "24–32", minLv = 24, maxLv = 32, mapId = 1453, x = 50.4, y = 66.4, zone = "暴风城", isForever = false,
        tip = "暴风城运河中央；进本前记得在暴风城、赤脊山和暮色森林把 6 个监狱任务接齐，经验极肥！",
    },
    {
        key = "bfd", name = "黑暗深渊", en = "Blackfathom Deeps", boss = "阿库麦尔",
        lv = "24–32", minLv = 24, maxLv = 32, mapId = 1440, x = 14.1, y = 13.1, zone = "灰谷", isForever = false,
        tip = "灰谷最西北佐拉姆海岸遗址水下洞口；尾王房间 4 座火盆逐一点燃清理小怪更稳。",
    },
    {
        key = "rfk", name = "剃刀沼泽", en = "Razorfen Kraul", boss = "卡尔加·刺肋",
        lv = "29–38", minLv = 29, maxLv = 38, mapId = 1413, x = 41.8, y = 89.4, zone = "贫瘠之地", isForever = false,
        tip = "贫瘠之地最南端巨型荆棘入口；物理职业必刷「尸身制造者」双手斧与任务「蓝叶薯」。",
    },
    {
        key = "gnomer", name = "诺莫瑞根", en = "Gnomeregan", boss = "机械师瑟玛普拉格",
        lv = "29–38", minLv = 29, maxLv = 38, mapId = 1426, x = 24.4, y = 39.8, zone = "丹莫罗", isForever = false,
        tip = "铁炉堡西侧丹莫罗；联盟在铁炉堡接「大叛徒」，部落可在藏宝海湾乘传送器直达门口。",
    },
    {
        key = "sm_halls", name = "血色大厅", en = "Scarlet Halls", boss = "织焰者孔格勒",
        aliases = { "血色修道院：图书馆", "血色修道院：军械库" },
        lv = "30–40", minLv = 30, maxLv = 40, mapId = 1420, x = 85.2, y = 32.1, zone = "提瑞斯法林地", isForever = false,
        tip = "提瑞斯法林地东北角血色修道院东翼；适合 30–40 级刷级与获取血色前期蓝装及血色钥匙。",
    },
    {
        key = "sm", name = "血色修道院", en = "Scarlet Monastery", boss = "莫格莱尼",
        aliases = { "血色修道院：墓地", "血色修道院：大教堂", "怀特迈恩" },
        lv = "34–45", minLv = 34, maxLv = 45, mapId = 1420, x = 85.2, y = 32.1, zone = "提瑞斯法林地", isForever = false,
        tip = "提瑞斯法林地东北角血色修道院（大教堂 / 军械库）；产出赫洛德肩、破坏者、血色十字军套装！",
    },
    {
        key = "rfd", name = "剃刀高地", en = "Razorfen Downs", boss = "寒冰之王亚门纳尔",
        lv = "37–46", minLv = 37, maxLv = 46, mapId = 1413, x = 49.1, y = 93.4, zone = "贫瘠之地", isForever = false,
        tip = "贫瘠之地东南荆棘高地；记得接「封印之剑 / 带来光明」任务，奖励 40 级神级单手剑「征服者之剑」。",
    },
    {
        key = "ulda", name = "奥达曼", en = "Uldaman", boss = "阿扎达斯",
        lv = "41–51", minLv = 41, maxLv = 51, mapId = 1418, x = 44.6, y = 12.1, zone = "荒芜之地", isForever = false,
        tip = "荒芜之地北部泰坦遗址；附魔大师级训练师安诺拉就在本内，打前准备 45+ 级容错更高。",
    },
    {
        key = "zf", name = "祖尔法拉克", en = "Zul'Farrak", boss = "乌克兹·沙顶",
        lv = "44–54", minLv = 44, maxLv = 54, mapId = 1446, x = 38.7, y = 20.0, zone = "塔纳利斯", isForever = false,
        tip = "加基森西北巨魔古城；携带辛特兰制作的「祖尔法拉克之槌」可召唤加兹瑞拉拿「棍子上的胡萝卜」！",
    },
    {
        key = "mara", name = "玛拉顿", en = "Maraudon", boss = "瑟莱德斯公主",
        lv = "46–55", minLv = 46, maxLv = 55, mapId = 1443, x = 29.1, y = 62.5, zone = "凄凉之地", isForever = false,
        tip = "凄凉之地西侧紫/橙双入口；完成「塞雷布拉斯节杖」可直接传送内层，击杀公主必拿「痛击之刃」任务奖！",
    },
    {
        key = "st", name = "沉没的神庙", en = "Sunken Temple", boss = "伊兰尼库斯的阴影",
        aliases = { "阿塔哈卡神庙" },
        lv = "50–60", minLv = 50, maxLv = 60, mapId = 1435, x = 69.5, y = 52.5, zone = "悲伤沼泽", isForever = false,
        tip = "悲伤沼泽泪水之池中央水下神庙；50 级全职业史诗职业任务终章所在地！",
    },
    {
        key = "brd", name = "黑石深渊", en = "Blackrock Depths", boss = "达格兰·索瑞森大帝",
        lv = "52–60", minLv = 52, maxLv = 60, mapId = 1427, x = 45.6, y = 89.4, zone = "灼热峡谷", isForever = false,
        tip = "黑石山底层巨大迷宫；灵魂形态在黑石山中央铁链接「黑铁的遗产」拿暗炉钥匙，兼顾 MC 调和与黑龙门任务。",
    },
    {
        key = "dm_feralas", name = "厄运之槌", en = "Dire Maul", boss = "戈多克大王",
        aliases = { "厄运之槌：东", "厄运之槌：北", "厄运之槌：西" },
        lv = "54–60", minLv = 54, maxLv = 60, mapId = 1444, x = 62.5, y = 24.9, zone = "菲拉斯", isForever = false,
        tip = "菲拉斯北部精灵废墟；先打东区小鬼普希林拿「月牙钥匙」，再进北区完美贡品拿强力 Buff 与装备！",
    },
    {
        key = "lbrs", name = "黑石塔下层", en = "Lower Blackrock Spire", boss = "维姆萨拉克",
        lv = "55–60", minLv = 55, maxLv = 60, mapId = 1428, x = 33.0, y = 25.2, zone = "燃烧平原", isForever = false,
        tip = "黑石山二层平台右侧进入；收集三颗宝石合成「晋升印章」开启黑上大门，部落黑龙门必经之路。",
    },
    {
        key = "ubrs", name = "黑石塔上层", en = "Upper Blackrock Spire", boss = "达基萨斯将军",
        lv = "58–60", minLv = 58, maxLv = 60, mapId = 1428, x = 33.0, y = 25.2, zone = "燃烧平原", isForever = false,
        tip = "黑石山二层需「晋升印章」开门；60 级三大核心本之一，产出黑手饰物、恶魔之击与 BWL 调和任务。",
    },
    {
        key = "scholo", name = "通灵学院", en = "Scholomance", boss = "黑暗院长加丁",
        lv = "58–60", minLv = 58, maxLv = 60, mapId = 1422, x = 68.9, y = 72.8, zone = "西瘟疫之地", isForever = false,
        tip = "西瘟疫之地凯尔达隆湖心岛；需骷髅钥匙或盗贼开锁，产出大量 T0 套装与 60 级毕业蓝装。",
    },
    {
        key = "strat", name = "斯坦索姆", en = "Stratholme", boss = "瑞文戴尔男爵",
        aliases = { "斯坦索姆：血色区", "斯坦索姆：亡灵区", "斯坦索姆：正门", "斯坦索姆：侧门" },
        lv = "58–60", minLv = 58, maxLv = 60, mapId = 1423, x = 37.5, y = 13.7, zone = "东瘟疫之地", isForever = false,
        tip = "东瘟疫之地北端（血色正门 / 亡灵侧门）；侧门 45 分钟速通挑战、DK 坐骑「死亡军马的缰绳」产地！",
    },
    {
        key = "onyxia", name = "奥妮克希亚的巢穴", en = "Onyxia's Lair", boss = "奥妮克希亚",
        lv = "60 团本", minLv = 60, maxLv = 60, isRaid = true, mapId = 1445, x = 52.3, y = 76.1, zone = "尘泥沼泽", isForever = false,
        tip = "尘泥沼泽南部巨龙沼泽洞穴；全团需佩戴「龙火护符」（黑龙门任务奖励）方可入内，产出 T2 头与黑龙头。",
    },
    {
        key = "mc", name = "熔火之心", en = "Molten Core", boss = "拉格纳罗斯",
        lv = "60 团本", minLv = 60, maxLv = 60, isRaid = true, mapId = 1428, x = 29.0, y = 37.5, zone = "燃烧平原", isForever = false,
        tip = "黑石山底层血精灵洛索斯·天痕处接「熔火之心的传送门」，拿到深渊熔火碎片后可一键传进团本！",
    },
    {
        key = "bwl", name = "黑翼之巢", en = "Blackwing Lair", boss = "奈法利安",
        lv = "60 团本", minLv = 60, maxLv = 60, isRaid = true, mapId = 1428, x = 33.0, y = 25.2, zone = "燃烧平原", isForever = false,
        tip = "黑石塔走廊裂盾军需官掉落「黑手的命令」，摸黑上达基萨斯背后的宝珠后即可点命令宝珠直传！",
    },

    -- WoW Forever 1.60.1 All 9 New 5-Man Dungeons + 2 New Raids!
    {
        key = "hall_of_thanes", name = "领主大厅", en = "Hall of Thanes", boss = "杜根·挽锤",
        lv = "13–18 (无限新本)", minLv = 13, maxLv = 18, mapId = 1455, x = 28.2, y = 47.7, zone = "铁炉堡", isForever = true,
        tip = "铁炉堡地下新 5 人本（楼梯入口 44.2, 52.0）；联盟新手第一座无限服原创副本，计入「新手探地者」传承！",
    },
    {
        key = "ruins_of_lordaeron", name = "洛丹伦废墟", en = "Ruins of Lordaeron", boss = "拉斯玛尔",
        lv = "15–20 (无限新本)", minLv = 15, maxLv = 20, mapId = 1420, x = 65.0, y = 70.0, zone = "提瑞斯法林地", isForever = true,
        tip = "提瑞斯法林地洛丹伦废城深处；无限服新 5 人本，含 8 位首领，通关计入「新手探地者」传承点。",
    },
    {
        key = "excavation_wetlands", name = "挖掘场：湿地", en = "Excavation Site: Wetlands", boss = "遗迹守护者",
        lv = "24–29 (无限新本)", minLv = 24, maxLv = 29, mapId = 1437, x = 47.8, y = 56.3, zone = "湿地", isForever = true,
        tip = "湿地维尔加挖掘场东南山丘大树下的蓝雾传送门（集合石 53.4, 65.3）；击败尾王「遗迹守护者」点亮传承！",
    },
    {
        key = "city_of_dalaran", name = "达拉然城", en = "City of Dalaran", boss = "大法师之影",
        aliases = { "被无视的琳恩" },
        lv = "28–33 (无限新本)", minLv = 28, maxLv = 33, mapId = 1416, x = 8.0, y = 61.2, zone = "奥特兰克山脉", isForever = true,
        tip = "奥特兰克山脉西南紫色穹顶遗址；无限服 30 级段重磅新本，8 位首领含双尾王统计，计入「熟练探地者」。",
    },
    {
        key = "the_drowned_city", name = "沉没之城", en = "The Drowned City", boss = "沉没之城尾王",
        lv = "35–40 (无限新本)", minLv = 35, maxLv = 40, mapId = 1434, x = 25.5, y = 65.0, zone = "荆棘谷", isForever = true,
        tip = "荆棘谷西南外海吉利吉姆岛「沉没洞穴」蓝门；无限服原创巨魔纳迦古城，计入「熟练探地者」传承。",
    },
    {
        key = "kroldok_stronghold", name = "克罗多克要塞", en = "Krol'dok Stronghold", boss = "克罗多克督军",
        lv = "40–45 (无限新本)", minLv = 40, maxLv = 45, mapId = 1424, x = 62.0, y = 22.0, zone = "河林", isForever = true,
        tip = "无限服新区域「河林」内的巨型户外食人魔要塞，计入「熟练探地者」传承挑战。",
    },
    {
        key = "alcaz_prison", name = "奥卡兹监狱", en = "Alcaz Prison", boss = "烈焰咆哮者",
        lv = "48–53 (无限新本)", minLv = 48, maxLv = 53, mapId = 1445, x = 76.0, y = 18.0, zone = "尘泥沼泽", isForever = true,
        tip = "尘泥沼泽东北角奥卡兹岛；无限服 50 级段新 5 人本，尾王烈焰咆哮者，计入「高阶探地者」传承。",
    },
    {
        key = "blackmaw_hold", name = "黑喉要塞", en = "Blackmaw Hold", boss = "黑喉大酋长",
        lv = "55–60 (无限新本)", minLv = 55, maxLv = 60, mapId = 1447, x = 38.0, y = 33.0, zone = "艾萨拉", isForever = true,
        tip = "艾萨拉木喉熊怪大门之后；无限服满级段新 5 人本，地道与深穴团本相连，计入「高阶探地者」。",
    },
    {
        key = "shapers_terrace", name = "塑造者之台", en = "Shaper's Terrace", boss = "娜娜亚",
        aliases = { "塑造者平台" },
        lv = "58–60 (无限新本)", minLv = 58, maxLv = 60, mapId = 1449, x = 50.0, y = 48.0, zone = "安戈洛环形山", isForever = true,
        tip = "安戈洛环形山泰坦高台；无限服满级三大级新 5 人本，尾王娜娜亚，计入「高阶探地者」传承。",
    },
    {
        key = "hyjal_raid", name = "海加尔峰", en = "Mount Hyjal", boss = "荒野之王",
        lv = "60 新团本", minLv = 60, maxLv = 60, isRaid = true, mapId = 1452, x = 58.0, y = 78.0, zone = "海加尔山", isForever = true,
        tip = "无限服原创 13 首领史诗团队副本！击败全部 13 位首领解锁「荒野征服者」传承点。",
    },
    {
        key = "deep_den_raid", name = "深穴", en = "The Deep Den", boss = "索尼娅·暗影之谷",
        lv = "60 新团本", minLv = 60, maxLv = 60, isRaid = true, mapId = 1447, x = 38.0, y = 33.0, zone = "艾萨拉", isForever = true,
        tip = "无限服原创 8 首领团队副本！击败全部 8 位首领解锁「深穴征服者」传承点。",
    },
}
Guide.DUNGEON_GUIDES = DUNGEON_GUIDES

-- Quartermasters & Iconic PvP / Rep Vendor Waypoints (for item/mount source navigation)
local VENDOR_WAYPOINTS = {
    { keys = { "银翼要塞", "Silverwing", "战歌峡谷", "Warsong" }, faction = "Alliance", mapId = 1440, x = 61.5, y = 83.8, title = "战歌峡谷联盟军需官", zone = "灰谷" },
    { keys = { "战歌氏族", "Warsong Outriders", "战歌峡谷", "Warsong" }, faction = "Horde", mapId = 1413, x = 46.8, y = 8.4, title = "战歌峡谷部落军需官", zone = "贫瘠之地" },
    { keys = { "阿拉索联军", "Arathor", "阿拉希盆地", "Arathi Basin" }, faction = "Alliance", mapId = 1417, x = 45.8, y = 45.6, title = "阿拉希盆地联盟军需官", zone = "阿拉希高地" },
    { keys = { "污染者", "Defilers", "阿拉希盆地", "Arathi Basin" }, faction = "Horde", mapId = 1417, x = 73.2, y = 29.8, title = "阿拉希盆地部落军需官", zone = "阿拉希高地" },
    { keys = { "雷矛卫队", "Stormpike", "奥特兰克山谷", "Alterac Valley" }, faction = "Alliance", mapId = 1416, x = 44.6, y = 46.2, title = "奥特兰克山谷联盟军需官", zone = "奥特兰克山脉" },
    { keys = { "霜狼氏族", "Frostwolf", "奥特兰克山谷", "Alterac Valley" }, faction = "Horde", mapId = 1416, x = 62.2, y = 59.0, title = "奥特兰克山谷部落军需官", zone = "奥特兰克山脉" },
    { keys = { "银色黎明", "Argent Dawn" }, mapId = 1423, x = 71.6, y = 50.1, title = "银色黎明军需官（圣光之愿）", zone = "东瘟疫之地" },
    { keys = { "瑟银兄弟会", "Thorium Brotherhood" }, mapId = 1427, x = 38.6, y = 28.4, title = "瑟银兄弟会营地（瑟银哨塔）", zone = "灼热峡谷" },
    { keys = { "木喉要塞", "Timbermaw" }, mapId = 1448, x = 64.8, y = 8.2, title = "木喉要塞军需官", zone = "费伍德森林" },
    { keys = { "塞纳里奥议会", "Cenarion Circle" }, mapId = 1451, x = 51.2, y = 38.6, title = "塞纳里奥要塞", zone = "希利苏斯" },
    { keys = { "暗月马戏团", "Darkmoon" }, mapId = 1429, x = 42.0, y = 69.0, title = "暗月马戏团（闪金镇/莫高雷轮换）", zone = "艾尔文森林" },
    { keys = { "暴风城", "Stormwind" }, mapId = 1453, x = 62.0, y = 72.0, title = "暴风城贸易区", zone = "暴风城" },
    { keys = { "铁炉堡", "Ironforge" }, mapId = 1455, x = 50.0, y = 42.0, title = "铁炉堡大锻炉", zone = "铁炉堡" },
    { keys = { "奥格瑞玛", "Orgrimmar" }, mapId = 1454, x = 52.0, y = 64.0, title = "奥格瑞玛力量谷", zone = "奥格瑞玛" },
}

function Guide.FindDungeonGuide(nameOrBoss)
    if type(nameOrBoss) ~= "string" or nameOrBoss == "" then return nil end
    local low = nameOrBoss:lower()
    -- Pass 1: exact name / en / boss match first (distinguishes 血色大厅 vs 血色修道院!)
    for _, d in ipairs(DUNGEON_GUIDES) do
        if d.name == nameOrBoss or d.en:lower() == low or d.boss == nameOrBoss then
            return d
        end
    end
    -- Pass 2: fuzzy / alias match
    for _, d in ipairs(DUNGEON_GUIDES) do
        if low:find(d.name:lower(), 1, true) or d.name:lower():find(low, 1, true)
            or low:find(d.en:lower(), 1, true) or low:find(d.boss:lower(), 1, true) then
            return d
        end
        if d.aliases then
            for _, al in ipairs(d.aliases) do
                local alLow = al:lower()
                if alLow == low or low:find(alLow, 1, true) or alLow:find(low, 1, true) then
                    return d
                end
            end
        end
    end
    return nil
end

-- Evaluate player-level fit for any dungeon/raid: "fit" | "challenge" | "high" | "over"
function Guide.EvaluateDungeonFit(minLv, maxLv, isRaid, playerLv)
    local lv = tonumber(playerLv) or 1
    local lo = tonumber(minLv) or 1
    local hi = tonumber(maxLv) or lo
    if isRaid then
        if lv >= 60 then return "fit" end
        if lv >= 58 then return "challenge" end
        return "high"
    end
    if lv >= 60 then
        return (hi >= 58) and "fit" or "over"
    end
    if lv >= (lo - 1) and lv <= (hi + 2) then
        return "fit"
    elseif lv < (lo - 1) and lv >= (lo - 5) then
        return "challenge"
    elseif lv < (lo - 5) then
        return "high"
    else
        return "over"
    end
end

Guide.DUNGEON_TIERS = {
    { key = "t1", labelKey = "Lv.13–32 · 启程地下城" },
    { key = "t2", labelKey = "Lv.28–46 · 进阶地下城" },
    { key = "t3", labelKey = "Lv.41–55 · 高阶地下城" },
    { key = "t4", labelKey = "Lv.54–60 · 满级五人本" },
    { key = "t5", labelKey = "Lv.60 · 史诗团队副本" },
}

function Guide.GetDungeonTier(minLv, maxLv, isRaid)
    if isRaid then return "t5" end
    local lo = tonumber(minLv) or 1
    if lo <= 24 then return "t1"
    elseif lo <= 40 then return "t2"
    elseif lo <= 53 then return "t3"
    else return "t4" end
end

-- Resolve a clickable waypoint from any free-text source string (instance name, faction, vendor, zone)
function Guide.FindWaypointFromText(text, faction)
    if type(text) ~= "string" or text == "" then return nil end
    local dg = Guide.FindDungeonGuide(text)
    if dg then
        local mapId = dg.mapId
        if (not mapId or mapId == 0) and AC.AtlasData and AC.AtlasData.ResolveZoneMapID then
            mapId = AC.AtlasData.ResolveZoneMapID(dg.zone) or 0
        end
        return { mapId = mapId, x = dg.x, y = dg.y, title = L[dg.name] or dg.name, zone = dg.zone, dungeon = dg }
    end
    local low = text:lower()
    for _, vw in ipairs(VENDOR_WAYPOINTS) do
        if not vw.faction or not faction or vw.faction == faction then
            for _, k in ipairs(vw.keys) do
                if low:find(k:lower(), 1, true) then
                    return { mapId = vw.mapId, x = vw.x, y = vw.y, title = L[vw.title] or vw.title, zone = vw.zone }
                end
            end
        end
    end
    return nil
end

-- ============================================================================
-- 2. Native Transmog / Collection Item Source Resolver (Zero Heavy Item DB!)
-- ============================================================================
local sourceDropCache = {}

function Guide.ResolveItemSource(sourceId, itemId, sourceType, fallbackSourceText)
    local cacheKey = tostring(sourceId or 0) .. ":" .. tostring(itemId or 0)
    if sourceDropCache[cacheKey] ~= nil then
        return sourceDropCache[cacheKey]
    end
    local faction = (AC.db and AC.db.meta and AC.db.meta.faction) or "Alliance"
    local bossName, dungeonName = "", ""

    -- 1. Query Blizzard native C_TransmogCollection.GetAppearanceSourceDrops(sourceID)
    if sourceId and sourceId > 0 and C_TransmogCollection and type(C_TransmogCollection.GetAppearanceSourceDrops) == "function" then
        local ok, drops = pcall(C_TransmogCollection.GetAppearanceSourceDrops, sourceId)
        if ok and type(drops) == "table" and #drops > 0 and type(drops[1]) == "table" then
            bossName = AC.SafeString(drops[1].encounter, "")
            dungeonName = AC.SafeString(drops[1].instance, "")
        end
    end

    local summary = ""
    if dungeonName ~= "" and bossName ~= "" then
        summary = dungeonName .. " · " .. bossName
    elseif dungeonName ~= "" then
        summary = dungeonName
    elseif bossName ~= "" then
        summary = bossName
    elseif type(fallbackSourceText) == "string" and fallbackSourceText ~= "" then
        summary = fallbackSourceText
    end

    local nav = Guide.FindWaypointFromText(dungeonName ~= "" and dungeonName or summary, faction)
    local bossKills = nil
    if bossName ~= "" and AC.Profile and AC.Profile.GetOfficialBossKills then
        bossKills = AC.Profile.GetOfficialBossKills(bossName)
    end

    local out = {
        text = summary,
        bossName = bossName,
        dungeonName = dungeonName,
        bossKills = bossKills,
        nav = nav,
    }
    if sourceId and sourceId > 0 then
        sourceDropCache[cacheKey] = out
    end
    return out
end

-- ============================================================================
-- 3. High-Value Quest Chain Progress Engine (Live IsQuestFlaggedCompleted!)
-- ============================================================================
local QUEST_CHAINS = {
    -- Class Essential Chains
    {
        id = "war_whirlwind", cat = "class", class = "WARRIOR", minLv = 30, recLv = "30–36",
        name = "战士必做：旋风武器史诗链", reward = "旋风之斧 / 剑 / 锤（蓝装神兵，可一直用到 42+ 级！）",
        steps = {
            { qid = 1712, name = "旋风武器：寻找巴斯兰", npc = "战士训练师 / 巴斯兰（希尔斯布莱德）", mapId = 1424, x = 80.5, y = 66.8 },
            { qid = 1791, name = "风怒者：收集符咒与巨魔獠牙", npc = "捕风者巴斯拉（希尔斯布莱德河畔）", mapId = 1424, x = 79.3, y = 7.0 },
            { qid = 1792, name = "旋风武器：击败塞克隆尼亚", npc = "捕风者巴斯拉（建议找满级好友助拳！）", mapId = 1424, x = 79.3, y = 7.0 },
        },
    },
    {
        id = "war_berserker", cat = "class", class = "WARRIOR", minLv = 30, recLv = "30",
        name = "战士必做：狂暴姿态试炼", reward = "解锁狂暴姿态 + 拦截技能",
        steps = {
            { qid = 1718, name = "岛民（前往勇士岛）", npc = "主城战士训练师 → 棘齿城南勇士岛", mapId = 1413, x = 68.6, y = 49.2 },
            { qid = 1719, name = "大乱斗（竞技场试炼）", npc = "克兰诺克·马克雷德（勇士岛）", mapId = 1413, x = 68.6, y = 49.2 },
        },
    },
    {
        id = "pal_mount", cat = "class", class = "PALADIN", minLv = 40, recLv = "40 / 60",
        name = "圣骑士必做：军马与千金战马链", reward = "免费 40 级军马 / 60 级史诗战马",
        steps = {
            { qid = 1661, name = "贵族之书（Lv.40 召唤军马）", npc = "达索瑞安·拉尔（暴风城大教堂）", mapId = 1453, x = 40.0, y = 29.8 },
            { qid = 7637, name = "强调牺牲（Lv.60 战马起手）", npc = "格雷森·沙东布瑞克公爵（暴风城）", mapId = 1453, x = 37.2, y = 33.0 },
        },
    },
    {
        id = "rog_poisons", cat = "class", class = "ROGUE", minLv = 20, recLv = "20",
        name = "盗贼必做：毒药与菊花茶", reward = "解锁制毒技能 + 菊花茶配方",
        steps = {
            { qid = 2359, name = "克拉文之塔（联盟）", faction = "Alliance", npc = "马迪亚斯·肖尔（暴风城军情七处）", mapId = 1453, x = 75.8, y = 59.8 },
            { qid = 2478, name = "基本不可能的任务（部落）", faction = "Horde", npc = "申苏尔（奥格瑞玛暗影裂口）", mapId = 1454, x = 43.0, y = 53.5 },
        },
    },
    {
        id = "mage_water", cat = "class", class = "MAGE", minLv = 30, recLv = "30–50",
        name = "法师必做：尘泥高塔与法力之旅", reward = "蓝装魔杖 / 法师长袍",
        steps = {
            { qid = 1951, name = "仪式（尘泥沼泽塔贝萨）", npc = "塔贝萨（尘泥沼泽）", mapId = 1445, x = 46.0, y = 57.0 },
            { qid = 1952, name = "法师的魔杖（35 级蓝魔杖）", npc = "塔贝萨（尘泥沼泽）", mapId = 1445, x = 46.0, y = 57.0 },
        },
    },
    {
        id = "priest_benediction", cat = "class", class = "PRIEST", minLv = 60, recLv = "60",
        name = "牧师史诗：祈福 / 咒逐", reward = "经典史诗神杖「祈福」",
        steps = {
            { qid = 7622, name = "光影平衡（东瘟疫之地试炼）", npc = "艾里斯·哈文法（东瘟疫之地）", mapId = 1423, x = 19.0, y = 14.2 },
        },
    },
    {
        id = "hunter_rhok", cat = "class", class = "HUNTER", minLv = 60, recLv = "60",
        name = "猎人史诗：伦鲁迪洛尔长弓", reward = "经典史诗长弓「伦鲁迪洛尔」",
        steps = {
            { qid = 7636, name = "远古树叶的试炼（四恶魔单挑）", npc = "费伍德森林古树三长老", mapId = 1448, x = 49.0, y = 24.0 },
        },
    },
    {
        id = "lock_dreadsteed", cat = "class", class = "WARLOCK", minLv = 60, recLv = "60",
        name = "术士史诗：恐惧战马召唤仪式", reward = "60 级史诗恐惧战马",
        steps = {
            { qid = 7562, name = "莫苏尔·召血者（燃烧平原起手）", npc = "莫苏尔·召血者（燃烧平原）", mapId = 1428, x = 12.4, y = 31.6 },
        },
    },
    {
        id = "druid_aquatic", cat = "class", class = "DRUID", minLv = 16, recLv = "16",
        name = "德鲁伊必做：水栖形态试炼", reward = "解锁水栖形态（水下呼吸+游泳加速）",
        steps = {
            { qid = 30, name = "海狮试炼（联盟）", faction = "Alliance", npc = "丹德里·星焰（月光林地）", mapId = 1450, x = 56.2, y = 30.6 },
            { qid = 272, name = "海狮试炼（部落）", faction = "Horde", npc = "丹德里·星焰（月光林地）", mapId = 1450, x = 56.2, y = 30.6 },
        },
    },
    {
        id = "sham_water", cat = "class", class = "SHAMAN", minLv = 20, recLv = "20",
        name = "萨满必做：水之召唤图腾链", reward = "解锁水系图腾",
        steps = {
            { qid = 1530, name = "水之召唤（贫瘠之地起手）", npc = "伊斯伦·预言者（棘齿城南）", mapId = 1413, x = 65.8, y = 43.8 },
        },
    },

    -- High-Value Dungeon Quest & Key Chains
    {
        id = "dung_deadmines", cat = "dungeon", dungeon = "死亡矿井", faction = "Alliance", minLv = 16, recLv = "18–24",
        name = "死亡矿井主线：迪菲亚兄弟会", reward = "蓝装护胸 / 法杖（西部荒野必做神链）",
        steps = {
            { qid = 166, name = "迪菲亚兄弟会（击败范克里夫）", npc = "格里安·斯托曼（哨兵岭）", mapId = 1436, x = 56.3, y = 47.5 },
            { qid = 373, name = "未寄出的信（暴风城收尾奖励）", npc = "范克里夫掉落信件 → 暴风城", mapId = 1453, x = 78.0, y = 18.0 },
        },
    },
    {
        id = "dung_sm_a", cat = "dungeon", dungeon = "血色修道院", faction = "Alliance", minLv = 34, recLv = "36–42",
        name = "血色修道院：以圣光之名", reward = "平静之剑 / 噬骨者 / 洛瑞恩之珠（40 级神装！）",
        steps = {
            { qid = 1053, name = "以圣光之名（击杀四翼首领）", npc = "瑞利·格雷曼（惨凄之地/南海镇线索 → 凄凉之地）", mapId = 1443, x = 66.5, y = 7.9 },
        },
    },
    {
        id = "dung_sm_h", cat = "dungeon", dungeon = "血色修道院", faction = "Horde", minLv = 34, recLv = "36–42",
        name = "血色修道院：深入血色修道院", reward = "平静之剑 / 预兆之剑 / 洛瑞恩之珠",
        steps = {
            { qid = 1048, name = "深入血色修道院（击杀四翼首领）", npc = "瓦里玛萨斯（幽暗城皇家区）", mapId = 1458, x = 56.2, y = 92.2 },
        },
    },
    {
        id = "dung_mara", cat = "dungeon", dungeon = "玛拉顿", minLv = 45, recLv = "46–52",
        name = "玛拉顿：节杖传送 & 痛击之刃", reward = "塞雷布拉斯节杖 + 神级单手剑「痛击之刃」",
        steps = {
            { qid = 7046, name = "塞雷布拉斯节杖（解锁瀑布直传）", npc = "被赎的塞雷布拉斯（玛拉顿内）", mapId = 1443, x = 29.1, y = 62.5 },
            { qid = 7067, name = "贱民的指引（奖痛击之刃/绿色透镜）", npc = "半人马贱民（凄凉之地）", mapId = 1443, x = 50.4, y = 86.2 },
        },
    },
    {
        id = "dung_brd_key", cat = "dungeon", dungeon = "黑石深渊", minLv = 48, recLv = "52–58",
        name = "黑石深渊：暗炉钥匙", reward = "永久钥匙「暗炉钥匙」（跳过大段清怪）",
        steps = {
            { qid = 3801, name = "黑铁的遗产（灵魂形态接取）", npc = "弗兰克罗恩·铸铁（黑石山中央铁链）", mapId = 1427, x = 45.6, y = 89.4 },
        },
    },
    {
        id = "dung_scholo_key", cat = "dungeon", dungeon = "通灵学院", minLv = 55, recLv = "58–60",
        name = "通灵学院：骷髅钥匙", reward = "永久钥匙「骷髅钥匙」",
        steps = {
            { qid = 5505, name = "通灵学院钥匙（联盟）", faction = "Alliance", npc = "指挥官阿什拉姆（寒风营地）", mapId = 1422, x = 42.8, y = 84.0 },
            { qid = 5511, name = "通灵学院钥匙（部落）", faction = "Horde", npc = "高级执行官德里顿（亡灵壁垒）", mapId = 1420, x = 83.2, y = 68.8 },
        },
    },

    -- Raid Attunement & Forever Epic Chains
    {
        id = "raid_ony_a", cat = "raid", dungeon = "奥妮克希亚的巢穴", faction = "Alliance", minLv = 54, recLv = "56–60",
        name = "联盟黑龙门任务：龙火护符", reward = "「龙火护符」（进奥妮克希亚团本必备！）",
        steps = {
            { qid = 4182, name = "黑龙的威胁（燃烧平原起手）", npc = "赫林迪斯·河角（摩根的岗哨）", mapId = 1428, x = 85.8, y = 69.0 },
            { qid = 4322, name = "越狱（黑石深渊护送温德索尔元帅）", npc = "温德索尔元帅（黑石深渊牢房）", mapId = 1427, x = 45.6, y = 89.4 },
            { qid = 6403, name = "暴风城大游行（揭穿卡特拉娜）", npc = "温德索尔元帅（暴风城门口）", mapId = 1453, x = 62.0, y = 72.0 },
            { qid = 6502, name = "黑龙勇士之血（黑上尾王收尾）", npc = "哈勒（冬泉谷麦索瑞尔）", mapId = 1452, x = 54.4, y = 51.2 },
        },
    },
    {
        id = "raid_ony_h", cat = "raid", dungeon = "奥妮克希亚的巢穴", faction = "Horde", minLv = 54, recLv = "56–60",
        name = "部落黑龙门任务：龙火护符", reward = "「龙火护符」（进奥妮克希亚团本必备！）",
        steps = {
            { qid = 4903, name = "高图斯的命令（荒芜之地卡加斯）", npc = "军官高图斯（卡加斯哨塔）", mapId = 1418, x = 5.8, y = 47.6 },
            { qid = 4974, name = "为了部落！（黑上击杀雷德）", npc = "萨尔（奥格瑞玛智慧谷）", mapId = 1454, x = 31.8, y = 37.8 },
            { qid = 6602, name = "黑龙勇士之血（尘泥沼泽雷克萨）", npc = "雷克萨（凄凉之地巡逻）", mapId = 1443, x = 55.0, y = 55.0 },
        },
    },
    {
        id = "raid_mc", cat = "raid", dungeon = "熔火之心", minLv = 55, recLv = "58–60",
        name = "熔火之心门任务：调和传送", reward = "永久直传熔火之心（免绕黑石深渊）",
        steps = {
            { qid = 7848, name = "熔火之心的传送门", npc = "洛索斯·天痕（黑石山底层）", mapId = 1427, x = 45.6, y = 89.4 },
        },
    },
    {
        id = "raid_bwl", cat = "raid", dungeon = "黑翼之巢", minLv = 55, recLv = "58–60",
        name = "黑翼之巢门任务：黑手的命令", reward = "永久点宝珠直传黑翼之巢",
        steps = {
            { qid = 7761, name = "黑手的命令（击杀走廊军需官掉落）", npc = "裂盾军需官（黑石塔门外右侧）", mapId = 1428, x = 33.0, y = 25.2 },
        },
    },
    {
        id = "raid_naxx", cat = "raid", dungeon = "纳克萨玛斯", minLv = 60, recLv = "60",
        name = "纳克萨玛斯门任务：恐怖之城", reward = "解锁纳克萨玛斯团队副本传送",
        steps = {
            { qid = 9121, name = "恐怖之城——纳克萨玛斯", npc = "大法师安吉拉（圣光之愿礼拜堂）", mapId = 1423, x = 71.7, y = 48.6 },
        },
    },
    {
        id = "forever_valthalak", cat = "forever", minLv = 60, recLv = "60",
        name = "无限服传承史诗：让瓦塔拉克公爵安息（T0.5）", reward = "T0.5 史诗套装 + 1 点官方传承点！",
        steps = {
            { qid = 8903, name = "热心的建议（铁炉堡/奥格瑞玛起手）", npc = "德丽亚娜（铁炉堡）/ 莫克瓦尔（奥格）", mapId = 1455, x = 43.2, y = 55.6 },
            { qid = 8978, name = "最后的奖赏（击败黑上瓦塔拉克公爵）", npc = "黑石塔上层召唤台", mapId = 1428, x = 33.0, y = 25.2 },
        },
    },
}

local function QueryQuestState(qid)
    if not qid or qid <= 0 then return "unknown" end
    if C_QuestLog and type(C_QuestLog.IsQuestFlaggedCompleted) == "function" then
        local ok, done = pcall(C_QuestLog.IsQuestFlaggedCompleted, qid)
        if ok and done == true then return "done" end
    elseif type(IsQuestFlaggedCompleted) == "function" then
        local ok, done = pcall(IsQuestFlaggedCompleted, qid)
        if ok and done == true then return "done" end
    end
    if C_QuestLog and type(C_QuestLog.IsOnQuest) == "function" then
        local ok, onQ = pcall(C_QuestLog.IsOnQuest, qid)
        if ok and onQ == true then return "active" end
    end
    return "available"
end

function Guide.GetQuestChains(charKey, filterCat, filterDungeon)
    local db = (AC.Analytics and AC.Analytics.GetCharacterDB) and select(1, AC.Analytics.GetCharacterDB(charKey)) or AC.db
    local meta = (db and db.meta) or {}
    local faction = meta.faction or "Alliance"
    local cls = meta.classToken or ""
    local lv = (db and db.summary and db.summary.currentLevel) or AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 1)

    local out = {}
    for _, ch in ipairs(QUEST_CHAINS) do
        local okFac = (not ch.faction) or (ch.faction == faction)
        local okCls = (not ch.class) or (ch.class == cls)
        local okCat = (not filterCat) or (filterCat == "all") or (ch.cat == filterCat)
        local okDung = (not filterDungeon) or (ch.dungeon and (ch.dungeon == filterDungeon or filterDungeon:find(ch.dungeon, 1, true) or ch.dungeon:find(filterDungeon, 1, true)))
        if okFac and okCls and okCat and okDung then
            local stepsOut = {}
            local doneCnt, activeCnt = 0, 0
            local nextStep = nil
            for _, st in ipairs(ch.steps) do
                if not st.faction or st.faction == faction then
                    local state = QueryQuestState(st.qid)
                    if state == "done" then
                        doneCnt = doneCnt + 1
                    elseif state == "active" then
                        activeCnt = activeCnt + 1
                        if not nextStep then nextStep = st end
                    else
                        if not nextStep then nextStep = st end
                    end
                    stepsOut[#stepsOut + 1] = {
                        qid = st.qid,
                        name = L[st.name] or st.name,
                        npc = L[st.npc] or st.npc,
                        mapId = st.mapId,
                        x = st.x,
                        y = st.y,
                        state = state,
                    }
                end
            end
            local totalSteps = #stepsOut
            local status = (totalSteps > 0 and doneCnt >= totalSteps) and "done"
                or (activeCnt > 0 and "active" or (lv < (ch.minLv or 1) and "locked" or "available"))
            out[#out + 1] = {
                id = ch.id,
                cat = ch.cat,
                dungeon = ch.dungeon,
                minLv = ch.minLv or 1,
                recLv = ch.recLv or "",
                name = L[ch.name] or ch.name,
                reward = L[ch.reward] or ch.reward,
                steps = stepsOut,
                doneCnt = doneCnt,
                totalSteps = totalSteps,
                status = status,
                nextStep = nextStep,
            }
        end
    end
    table.sort(out, function(a, b)
        local ord = { active = 1, available = 2, locked = 3, done = 4 }
        if ord[a.status] ~= ord[b.status] then return ord[a.status] < ord[b.status] end
        return (a.minLv or 1) < (b.minLv or 1)
    end)
    return out
end

-- ============================================================================
-- 4. Leveling Iconic Gear Milestones by Class & Level Band
-- ============================================================================
local GEAR_MILESTONES = {
    { minLv = 17, maxLv = 26, roles = { WARRIOR = 1, ROGUE = 1, PALADIN = 1, HUNTER = 1 }, name = "残酷倒钩", source = "死亡矿井 · 艾德温·范克里夫", dungeon = "死亡矿井", tip = "20 级前最强单手蓝剑，物理职业人手一把！" },
    { minLv = 17, maxLv = 26, roles = { MAGE = 1, PRIEST = 1, WARLOCK = 1, DRUID = 1, SHAMAN = 1 }, name = "余烬石法杖", source = "死亡矿井 · 斯尼德的伐木机", dungeon = "死亡矿井", tip = "前期智耐双优蓝色法杖，配煤油灯用到 30 级。" },
    { minLv = 22, maxLv = 30, roles = { MAGE = 1, PRIEST = 1, WARLOCK = 1, DRUID = 1 }, name = "阿鲁高的法袍", source = "影牙城堡 · 大法师阿鲁高", dungeon = "影牙城堡", tip = "24 级极品高智力蓝袍，法系升级续航神器。" },
    { minLv = 24, maxLv = 32, roles = { WARRIOR = 1, PALADIN = 1, SHAMAN = 1, HUNTER = 1, DRUID = 1 }, name = "湿地挖掘场蓝装套", source = "挖掘场：湿地（无限服新 5 人本）", dungeon = "挖掘场：湿地", tip = "25 级段无限服新本，顺手打通还能点亮「新手探地者」传承！" },
    { minLv = 28, maxLv = 38, roles = { WARRIOR = 1 }, name = "旋风之斧（职业神兵）", source = "战士 30 级职业任务链", mapId = 1424, x = 79.3, y = 7.0, tip = "30 级必拿！可一路砍到 42 级换血色大教堂/玛拉顿武器。" },
    { minLv = 28, maxLv = 36, roles = { MAGE = 1, PRIEST = 1, WARLOCK = 1, DRUID = 1, SHAMAN = 1 }, name = "达拉然城法系蓝装", source = "达拉然城（无限服新 5 人本）", dungeon = "达拉然城", tip = "30 级段无限服重磅新本，双尾王统计 + 丰厚蓝装掉落。" },
    { minLv = 32, maxLv = 42, roles = { MAGE = 1, PRIEST = 1, WARLOCK = 1, DRUID = 1, SHAMAN = 1 }, name = "催眠之刃 / 幻影法杖", source = "血色修道院：图书馆 · 奥法师杜安", dungeon = "血色修道院", tip = "法系 35 级标配神兵，高智力法伤一把用到 48 级。" },
    { minLv = 34, maxLv = 44, roles = { WARRIOR = 1, PALADIN = 1, ROGUE = 1, HUNTER = 1, SHAMAN = 1 }, name = "平静之剑 / 破坏者", source = "血色修道院任务「以圣光之名」& 赫洛德", dungeon = "血色修道院", tip = "38 级物理职业里程碑！平静之剑属性超模，赫洛德肩膀头盔一起刷。" },
    { minLv = 44, maxLv = 54, roles = { WARRIOR = 1, ROGUE = 1, PALADIN = 1, HUNTER = 1, DRUID = 1, SHAMAN = 1 }, name = "痛击之刃（任务必得）", source = "玛拉顿任务「贱民的指引」击败公主", dungeon = "玛拉顿", tip = "48 级神级单手剑，特效双连击可直接带进 60 级团本！" },
    { minLv = 44, maxLv = 54, roles = { WARRIOR = 1, ROGUE = 1, PALADIN = 1, HUNTER = 1, MAGE = 1, PRIEST = 1, WARLOCK = 1, DRUID = 1, SHAMAN = 1 }, name = "棍子上的胡萝卜", source = "祖尔法拉克 · 召唤加兹瑞拉任务", dungeon = "祖尔法拉克", tip = "永久骑速 +3% 跑图神饰品，全职业必拿传家宝！" },
    { minLv = 54, maxLv = 60, roles = { WARRIOR = 1, ROGUE = 1, HUNTER = 1, PALADIN = 1, DRUID = 1 }, name = "黑手饰物 / 正义之手", source = "黑石塔上层任务 & 黑石深渊安格弗将军", dungeon = "黑石塔上层", tip = "物理系 60 级两大毕业级 Pre-BiS 饰品，越早拿到越早起飞！" },
    { minLv = 54, maxLv = 60, roles = { MAGE = 1, PRIEST = 1, WARLOCK = 1, DRUID = 1, SHAMAN = 1, PALADIN = 1 }, name = "比斯巨兽之眼 / 石楠之环", source = "黑石塔上层任务 & 稀有杰德", dungeon = "黑石塔上层", tip = "法系与治疗 60 级三大核心饰品，进军团本前的必刷毕业件！" },
}

function Guide.GetGearMilestones(charKey)
    local db = (AC.Analytics and AC.Analytics.GetCharacterDB) and select(1, AC.Analytics.GetCharacterDB(charKey)) or AC.db
    local meta = (db and db.meta) or {}
    local cls = meta.classToken or ""
    local lv = (db and db.summary and db.summary.currentLevel) or AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 1)
    local catalog = (db and db.gearCatalog) or {}

    local out = {}
    for _, gm in ipairs(GEAR_MILESTONES) do
        if cls == "" or not gm.roles or gm.roles[cls] then
            -- Check if player has already owned this item in gearCatalog!
            local owned = false
            for _, g in pairs(catalog) do
                if type(g) == "table" and type(g.name) == "string" and g.name ~= "" then
                    if gm.name:find(g.name, 1, true) or g.name:find(gm.name, 1, true) then
                        owned = true
                        break
                    end
                end
            end
            local dg = gm.dungeon and Guide.FindDungeonGuide(gm.dungeon) or nil
            local nav = nil
            if dg then
                nav = { mapId = dg.mapId, x = dg.x, y = dg.y, title = L[dg.name] or dg.name, zone = dg.zone }
            elseif gm.mapId then
                nav = { mapId = gm.mapId, x = gm.x, y = gm.y, title = L[gm.name] or gm.name }
            end
            local inBand = (lv >= gm.minLv - 4 and lv <= gm.maxLv + 4)
            out[#out + 1] = {
                name = L[gm.name] or gm.name,
                source = L[gm.source] or gm.source,
                tip = L[gm.tip] or gm.tip,
                minLv = gm.minLv,
                maxLv = gm.maxLv,
                lvText = string.format("Lv.%d–%d", gm.minLv, gm.maxLv),
                owned = owned,
                inBand = inBand,
                nav = nav,
            }
        end
    end
    table.sort(out, function(a, b)
        if a.owned ~= b.owned then return not a.owned end
        if a.inBand ~= b.inBand then return a.inBand end
        return a.minLv < b.minLv
    end)
    return out
end

-- ============================================================================
-- 5. All 65 Blizzard Heritage Challenges Guides + Top-5 Easiest Recommender
-- ============================================================================
local HERITAGE_SPECIFIC = {
    [684]   = { lv = "60", tip = "先完成黑龙门任务拿到「龙火护符」，组团击败尘泥沼泽奥妮克希亚即可斩获该传承点。", nav = { mapId = 1445, x = 52.3, y = 76.1, title = "奥妮克希亚的巢穴" } },
    [62031] = { lv = "15–30", tip = "依次通关 6 座新手 5 人本（含无限服新本：领主大厅 / 洛丹伦废墟 / 挖掘场：湿地），前期最容易拿的地下城传承点！" },
    [62032] = { lv = "28–45", tip = "涵盖达拉然城、血色修道院四翼、剃刀沼泽、诺莫瑞根、沉没之城与克罗多克要塞，升级途中顺路扫本即可攒齐。" },
    [62033] = { lv = "40–60", tip = "覆盖全部 17 座经典与无限服中高阶 5 人本（含奥卡兹监狱 / 黑喉要塞 / 塑造者之台），满级刷三大本顺手完成。" },
    [62034] = { lv = "60 团本", tip = "无限服原创海加尔峰 13 首领团队副本全通挑战，建议加入固定公会团分周开荒。", nav = { mapId = 1452, x = 58.0, y = 78.0, title = "海加尔峰入口" } },
    [62035] = { lv = "60 团本", tip = "无限服原创深穴 8 首领团队副本全通挑战，入口位于艾萨拉黑喉熊怪通道深处。", nav = { mapId = 1447, x = 38.0, y = 33.0, title = "深穴入口" } },
    [62041] = { lv = "任意", tip = "PvP 荣誉军衔达 R3（中士）难度最低！打几场阿拉希/战歌或顺手野外荣誉击杀，单周即可达成。" },
    [62042] = { lv = "40–60", tip = "PvP R7 军衔建议趁周末战场节日冲荣誉，同时兼顾战场声望主宰传承一举两得！" },
    [62043] = { lv = "50–60", tip = "PvP R10（少校/勇士）性价比极高，解锁蓝色军装套且无需极致爆肝。" },
    [62044] = { lv = "60", tip = "PvP R13 需连续数周保持高额周荣誉，建议固定国家队打战歌/阿拉希冲榜。" },
    [62045] = { lv = "60", tip = "PvP 终极巅峰 R14（大元帅/高阶督军），建议提前规划每周荣誉上限阈值。" },
    [62046] = { lv = "51–60", tip = "奥山崇拜是 4 个战场声望里最快的一个！积极交护甲片/血肉与开塔，几天即可崇拜拿传承点。", nav = { mapId = 1416, x = 44.6, y = 46.2, title = "奥特兰克山谷入口" } },
    [62047] = { lv = "20–60", tip = "阿拉希盆地每 160 资源跳声望，趁阿拉希节日周末排战场效率翻倍！", nav = { mapId = 1417, x = 45.8, y = 45.6, title = "阿拉希盆地入口" } },
    [62048] = { lv = "10–60", tip = "战歌峡谷每交一面旗帜给声望，推荐组建固定旗手队或节日周末冲刺。", nav = { mapId = 1440, x = 61.5, y = 83.8, title = "战歌峡谷入口" } },
    [62049] = { lv = "60", tip = "暗矛突袭者（部落）或塞拉摩远征军（联盟）声望冲刺崇拜，多做对应阵营日常与捐献任务。", nav = { mapId = 1445, x = 66.0, y = 48.0, title = "塞拉摩岛" } },
    [62054] = { lv = "60", tip = "经典 T0.5 史诗任务链「让瓦塔拉克公爵安息」：在主城接「热心的建议」，备好 T0 套与 45 分钟通斯坦索姆队伍！", nav = { mapId = 1455, x = 43.2, y = 55.6, title = "铁炉堡 T0.5 起始 NPC" } },
    [62382] = { lv = "1–60", tip = "点亮东部王国与卡利姆多全部 43 张地图即可达成！在「足迹地图」用「顺路探索连跑」最省心。" },
    [63340] = { lv = "任意", tip = "按节奏完成每周「荣誉之地」赛季旅程目标，第 4 周即可轻松到手 1 点传承！" },
    [63341] = { lv = "任意", tip = "持续跟进赛季旅程周常，第 7 周节点奖励稳定白给传承点。" },
    [63342] = { lv = "任意", tip = "完成全部 10 周赛季旅程，稳定收官拿满 3 点赛季传承！" },
}

function Guide.GetHeritageGuide(ch)
    if type(ch) ~= "table" then return nil end
    if ch.id and HERITAGE_SPECIFIC[ch.id] then
        local sp = HERITAGE_SPECIFIC[ch.id]
        return {
            lv = sp.lv,
            tip = L[sp.tip] or sp.tip,
            nav = sp.nav,
        }
    end
    -- Zone Exploration achievement
    if ch.isZoneExplore then
        local mid = AC.AtlasData and AC.AtlasData.ResolveZoneMapID and AC.AtlasData.ResolveZoneMapID(ch.zoneKey or ch.name)
        return {
            lv = L["任意等级"],
            tip = L["点击下方任意「待前往」地点可直插 3D 路标，或点右上「顺路探索导航」自动按由近到远顺序连跑踩亮全图！"],
            isExplore = true,
            zoneKey = ch.zoneKey,
            mapId = mid,
        }
    end
    -- Profession 150 / 225 / 300 challenges
    local cat = ch.catName or ""
    if cat == "炼金术" or cat == "锻造" or cat == "附魔" or cat == "工程学" or cat == "制皮" or cat == "裁缝" then
        local target = ch.max or 150
        local tip = (target <= 150) and L["1–150 阶段成本极低！备齐初级草药/矿石/布匹在主城训练师旁 15 分钟即可速冲到手 1 点传承。"]
            or ((target <= 225) and L["150–225 阶段记得提前找高级训练师解锁上限（225 需 20 级），顺手分解/制作绿装冲点最省钱。"]
            or L["225–300 宗师阶段需 35 级并拜访大师级训练师，建议搭配双采小号或拍卖行低价扫货冲刺。"])
        return {
            lv = target <= 150 and "10+" or (target <= 225 and "20+" or "35+"),
            tip = tip,
        }
    end
    -- Class leveling 25 / 45 / 60 challenges
    if ch.name and (ch.name:find("新手", 1, true) or ch.name:find("熟练", 1, true) or ch.name:find("高阶", 1, true)) then
        local targetLv = ch.name:find("新手", 1, true) and "25" or (ch.name:find("熟练", 1, true) and "45" or "60")
        return {
            lv = "Lv." .. targetLv,
            tip = string.format(L["将「%s」职业练至 %s 级即可永久点亮该战网传承点；多利用旅店双倍经验与副本任务提速！"], cat, targetLv),
        }
    end
    return {
        lv = L["生涯挑战"],
        tip = (ch.desc and ch.desc ~= "") and ch.desc or L["在游戏内完成对应进度条件即可点亮该传承点。"],
    }
end

function Guide.GetRecommendedHeritage(charKey, limit)
    limit = limit or 8
    local leg = AC.Analytics and AC.Analytics.GetAccountLegacyProgress and AC.Analytics.GetAccountLegacyProgress("all") or nil
    if not leg or not leg.challenges then return {} end

    local db = (AC.Analytics and AC.Analytics.GetCharacterDB) and select(1, AC.Analytics.GetCharacterDB(charKey)) or AC.db
    local meta = (db and db.meta) or {}
    local sp = (db and db.serverProfile) or {}
    local myClassName = meta.className or ""
    local myProfs = {}
    for _, pr in ipairs(sp.professions or {}) do
        if pr.name then myProfs[pr.name] = pr.rank or 0 end
    end

    local scored = {}
    for _, ch in ipairs(leg.challenges) do
        if not ch.completed and ch.isLegacyPoint then
            local score = (ch.pct or 0) * 1.4
            local reason = ""
            if ch.catName == myClassName then
                score = score + 45
                reason = L["当前职业专属"]
            elseif myProfs[ch.catName] ~= nil then
                score = score + 50
                reason = string.format(L["已学专业 (%d/%d)"], ch.cur or 0, ch.max or 150)
            elseif ch.id == 62031 or ch.id == 62041 or ch.id == 63340 then
                score = score + 38
                reason = L["高性价比速拿"]
            elseif (ch.pct or 0) >= 40 then
                score = score + 30
                reason = string.format(L["进度领先 %d%%"], ch.pct or 0)
            else
                reason = ch.catName or L["传承点"]
            end
            local gd = Guide.GetHeritageGuide(ch)
            scored[#scored + 1] = {
                ch = ch,
                score = score,
                reason = reason,
                guide = gd,
            }
        end
    end
    table.sort(scored, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return (a.ch.id or 0) < (b.ch.id or 0)
    end)
    local res = {}
    for i = 1, math.min(limit, #scored) do
        res[i] = scored[i]
    end
    return res
end

-- ============================================================================
-- 6. All 66 Wax-Seal Tips & 8 Secret Feat Semi-Spoiler Clues
-- ============================================================================
local SECRET_CLUES = {
    secret_deathless_40 = "神秘线索：有人一路步步为营，在未曾踏入墓地之前便已具备骑乘战马的资格……",
    secret_deathless_60 = "神秘线索：零阵亡登顶艾泽拉斯之巅，真正的铁血传奇从不向灵魂医者低头。",
    secret_zero_death_raid = "神秘线索：在团队副本或史诗首领战中零倒地凯旋而归。",
    secret_grave_collector = "神秘线索：在许多个不同的野外区域留下墓碑，连灵魂医者都成了老熟人……",
    secret_marathon_session = "神秘线索：一次足够投入的长途在线冒险，不知不觉已度过数个艾泽拉斯昼夜。",
    secret_millionaire = "神秘线索：当行囊里的金币重到足以买下整条暴风城运河的商铺……",
    secret_night_owl = "神秘线索：午夜之后至破晓之前，艾泽拉斯的星辰只为不眠旅人闪耀。",
    secret_revenge_sweet = "神秘线索：在野外被敌对阵营伏击后铭记于心，终有一天亲手雪耻复仇！",
}

local STAMP_CATEGORY_TIPS = {
    ["远行与探索"] = "在「旅程 → 足迹地图」开启「顺路探索连跑」，跑图与飞行同步累积印章阶级。",
    ["成长与试炼"] = "保持旅店双倍经验、多清副本任务并坚持提升等级与活跃天数即可稳步升阶。",
    ["战利与典藏"] = "常去「装备 → 兵器谱 / 套装」与「藏品」查缺补漏，每收集 1 件外观/坐骑/宠物均计入。",
    ["烟火与商海"] = "记得在野外多露营、勤用绷带烹饪、在拍卖行买卖流转，生活类印章最容易冲上鎏金！",
    ["征战与江湖"] = "多下 5 人本点亮「副本 → 首领墙」、结交固定战友，并在「PvP」积极参与野外/战场。",
    ["史诗试炼"]   = "复合试炼要求全部条件同时满足，点开上方清单逐项查缺，优先补最接近的那一项！",
    ["传世总纲"]   = "总纲印章由多枚前置印章共同解锁，先将前置印章升至要求星级即可点亮传世赤金！",
}

function Guide.GetStampGuide(stamp)
    if type(stamp) ~= "table" then return nil end
    if stamp.isSecret then
        if stamp.unlocked then
            return L["★ 已启封秘藏光辉！可佩戴至首页封面或点击下方晒到公会。"]
        end
        local clue = SECRET_CLUES[stamp.id] or "神秘线索：在艾泽拉斯的某个意想不到的角落与时刻，静待有缘人亲手触发……"
        return L[clue] or clue
    end
    if stamp.id and stamp.id:find("explore", 1, true) then
        return L["速刷建议：前往「旅程 → 足迹地图」点击任意区域，开启「顺路探索导航」自动 3D 箭头连跑！"]
    elseif stamp.id and (stamp.id:find("boss", 1, true) or stamp.id:find("dungeon", 1, true)) then
        return L["速刷建议：前往「副本 → 首领墙」切至「待征战」，点击未击败首领即可一键导航到副本门口！"]
    elseif stamp.id and (stamp.id:find("pvp", 1, true) or stamp.id:find("rival", 1, true) or stamp.id:find("honor", 1, true)) then
        return L["速刷建议：前往「PvP → 野外 / 战场 / 插旗」查看实时战绩，打战场或完成野外荣誉击杀即可升阶。"]
    elseif stamp.id and (stamp.id:find("gold", 1, true) or stamp.id:find("auction", 1, true)) then
        return L["速刷建议：在「金币 → 流水与目标」设定阶段目标，多跑任务与拍卖行流转稳步积累财富。"]
    end
    local cTip = STAMP_CATEGORY_TIPS[stamp.cat or ""] or "在对应玩法中持续积累进度，满 5 阶即可升华至传世赤金火漆！"
    return L[cTip] or cTip
end
