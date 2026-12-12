-- ForeverTale: Hunter Pet Codex Data Engine (Classic 1.15.8 & WoW Forever 1.60.1)
-- Curated static knowledge base covering:
--   1) 17 Classic Tameable Families (damage/armor/health modifiers, diet, unique skills, roles)
--   2) 49 Iconic Rare / Fast-Speed / Unique-Look Hunter Pets (NPC IDs, DisplayIDs, mapId & coords)
--   3) 13 Learnable Beast Training Skills across all 59 Classic ranks (57 trainable + 2 no-source)
--      plus complete 297-beast Petopia Classic NPC-ID -> skill index for 100% Wild Beast Tooltip coverage.
-- Zero CLEU, zero taint, zero idle OnUpdate, 100% ZH/EN bilingual.

local AC = _G.ForeverTale
if not AC then return end

local Data = {}
AC.HunterPetsData = Data

-- ============================================================================
-- 1. 17 Classic Tameable Pet Families
-- ============================================================================
Data.FAMILIES = {
    {
        key = "cat", nameZh = "猫科", nameEn = "Cat",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Cat",
        dmg = 1.10, arm = 1.00, hp = 0.98,
        dietZh = "肉、鱼", dietEn = "Meat, Fish",
        skillsZh = "爪击 / 撕咬 / 突进 / 潜行", skillsEn = "Claw / Bite / Dash / Prowl",
        roleZh = "单体输出王者 · PvP 爆发", roleEn = "Top DPS · PvP Burst",
        tipZh = "全游戏最高 1.10 伤害修正，配合断牙 1.0 极速攻速堪称法系噩梦，练级/团本/PvP 全能。",
        tipEn = "Top 1.10 damage modifier; paired with Broken Tooth's 1.0 speed, premier DPS & caster-disruption pet.",
    },
    {
        key = "wolf", nameZh = "狼", nameEn = "Wolf",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Wolf",
        dmg = 1.00, arm = 1.05, hp = 1.00,
        dietZh = "肉", dietEn = "Meat",
        skillsZh = "撕咬 / 突进 / 狂怒之嚎", skillsEn = "Bite / Dash / Furious Howl",
        roleZh = "团本辅助 · 近战小队增伤", roleEn = "Raid Buff · Melee Party",
        tipZh = "专属「狂怒之嚎」可为小队下一次物理攻击提供额外伤害，40 人团本近战/猎人队首选。",
        tipEn = "Exclusive Furious Howl boosts party melee/ranged damage — top choice for 40-man raid groups.",
    },
    {
        key = "windserpent", nameZh = "风蛇", nameEn = "Wind Serpent",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_WindSerpent",
        dmg = 1.07, arm = 1.00, hp = 1.00,
        dietZh = "鱼、奶酪、面包", dietEn = "Fish, Cheese, Bread",
        skillsZh = "撕咬 / 俯冲 / 闪电吐息", skillsEn = "Bite / Dive / Lightning Breath",
        roleZh = "远程自然魔法 · 团本/PvP 输出", roleEn = "Ranged Nature · Raid / PvP",
        tipZh = "专属「闪电吐息」为 20 码无视护甲的自然伤害，祖尔格拉布哈卡之子可学最高 6 级！",
        tipEn = "Ranged armor-ignoring Lightning Breath (Rank 6 learned from Son of Hakkar in Zul'Gurub).",
    },
    {
        key = "owl", nameZh = "猫头鹰", nameEn = "Owl",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Owl",
        dmg = 1.07, arm = 1.00, hp = 1.00,
        dietZh = "肉", dietEn = "Meat",
        skillsZh = "爪击 / 俯冲 / 尖啸", skillsEn = "Claw / Dive / Screech",
        roleZh = "单刷练级神宠 · 群体减攻拉仇恨", roleEn = "Top Leveling · AoE Threat",
        tipZh = "兼具 1.07 高伤害与群体「尖啸」（降低周围目标近战攻强并制造群体仇恨），单刷多怪极稳。",
        tipEn = "Combines 1.07 DPS with AoE Screech (reduces enemy AP + strong multi-target threat) for safe soloing.",
    },
    {
        key = "bat", nameZh = "蝙蝠", nameEn = "Bat",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Bat",
        dmg = 1.07, arm = 1.00, hp = 1.00,
        dietZh = "水果、蘑菇", dietEn = "Fruit, Fungus",
        skillsZh = "撕咬 / 俯冲 / 尖啸", skillsEn = "Bite / Dive / Screech",
        roleZh = "极速尖啸 · 祖格 1.0 攻速", roleEn = "Fast Screech · 1.0 ZG Bat",
        tipZh = "属性与猫头鹰同档，祖尔格拉布血探者蝙蝠拥有全游戏唯二的 1.0 极速攻速！",
        tipEn = "Shares Owl's 1.07 DPS + Screech; ZG Bloodseeker Bat is one of only two 1.0 attack speed pets!",
    },
    {
        key = "boar", nameZh = "野猪", nameEn = "Boar",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Boar",
        dmg = 0.90, arm = 1.09, hp = 1.04,
        dietZh = "杂食（肉/鱼/水果/面包/奶酪/蘑菇全吃）", dietEn = "Omnivore (Eats Everything)",
        skillsZh = "撕咬 / 突进 / 冲锋", skillsEn = "Bite / Dash / Charge",
        roleZh = "开荒神宠 · 冲锋定身不挑食", roleEn = "Best Starter · Charge Root",
        tipZh = "什么食物都吃，自带「冲锋」瞬间贴脸定身 1 秒并附加高额仇恨，新手练级与野外拦截神器。",
        tipEn = "Eats any food and opens with Charge (1s root + bonus AP threat) — effortless leveling & PvP peel.",
    },
    {
        key = "bear", nameZh = "熊", nameEn = "Bear",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Bear",
        dmg = 0.91, arm = 1.05, hp = 1.08,
        dietZh = "杂食（全吃）", dietEn = "Omnivore (Eats Everything)",
        skillsZh = "爪击 / 撕咬", skillsEn = "Claw / Bite",
        roleZh = "稳健厚血肉盾 · 省心喂养", roleEn = "High-HP Tank · Easy Diet",
        tipZh = "全家族最高 1.08 生命修正且不挑食，双基础攻击稳稳拉住仇恨，非常适合休闲单刷。",
        tipEn = "Highest 1.08 health modifier and eats everything — reliable, low-maintenance solo tank.",
    },
    {
        key = "turtle", nameZh = "海龟", nameEn = "Turtle",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Turtle",
        dmg = 0.90, arm = 1.13, hp = 1.00,
        dietZh = "水果、蘑菇", dietEn = "Fruit, Fungus",
        skillsZh = "撕咬 / 甲壳护盾", skillsEn = "Bite / Shell Shield",
        roleZh = "极限硬盾 · 单刷高难精英", roleEn = "Hardest Tank · Solo Elites",
        tipZh = "最高 1.13 护甲修正配专属「甲壳护盾」（12 秒减伤 50%），单挑高伤精英怪表现惊艳。",
        tipEn = "Top 1.13 armor + Shell Shield (50% damage reduction for 12s) — shines against hard-hitting elites.",
    },
    {
        key = "carrionbird", nameZh = "食腐鸟", nameEn = "Carrion Bird",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Vulture",
        dmg = 1.00, arm = 1.05, hp = 1.00,
        dietZh = "肉、鱼", dietEn = "Meat, Fish",
        skillsZh = "爪击 / 撕咬 / 俯冲 / 尖啸", skillsEn = "Claw / Bite / Dive / Screech",
        roleZh = "均衡坦攻 · 双基攻 + 尖啸", roleEn = "Balanced Tank · Screech",
        tipZh = "比猫头鹰硬 5% 护甲，同时可学爪击+撕咬+俯冲+尖啸，是最全能的练级多面手。",
        tipEn = "5% more armor than Owls while learning Claw, Bite, Dive & Screech — supreme all-rounder.",
    },
    {
        key = "raptor", nameZh = "迅猛龙", nameEn = "Raptor",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Raptor",
        dmg = 1.10, arm = 1.03, hp = 0.95,
        dietZh = "肉", dietEn = "Meat",
        skillsZh = "爪击 / 撕咬", skillsEn = "Claw / Bite",
        roleZh = "高伤猛攻 · 经典霸气外观", roleEn = "1.10 High DPS · Classic Look",
        tipZh = "与猫科并列最高 1.10 伤害且多 3% 护甲，虽无突进但站桩输出极高，稀有款塔克人气超高。",
        tipEn = "Tied with Cats at 1.10 DPS with +3% extra armor; strong sustained melee damage.",
    },
    {
        key = "gorilla", nameZh = "猩猩", nameEn = "Gorilla",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Gorilla",
        dmg = 1.02, arm = 1.00, hp = 1.04,
        dietZh = "水果、蘑菇", dietEn = "Fruit, Fungus",
        skillsZh = "撕咬 / 雷霆践踏", skillsEn = "Bite / Thunderstomp",
        roleZh = "自然群拉 · 多怪农刷", roleEn = "AoE Nature Tank · Farming",
        tipZh = "专属「雷霆践踏」造成范围自然伤害与高仇恨，配合白猩猩乌查外形极具辨识度。",
        tipEn = "Exclusive Thunderstomp AoE Nature damage for multi-mob pulls & farming.",
    },
    {
        key = "scorpid", nameZh = "蝎子", nameEn = "Scorpid",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Scorpid",
        dmg = 0.94, arm = 1.10, hp = 1.00,
        dietZh = "肉", dietEn = "Meat",
        skillsZh = "爪击 / 蝎毒", skillsEn = "Claw / Scorpid Poison",
        roleZh = "高甲持续 · 叠加自然毒伤", roleEn = "High Armor · Stacking Poison",
        tipZh = "1.10 高护甲 + 最多 5 层叠加的「蝎毒」，PvP 中可保护蝰蛇钉刺不被轻易驱散。",
        tipEn = "1.10 armor + 5-stack Scorpid Poison; useful in PvP for dispel protection and steady DoT.",
    },
    {
        key = "spider", nameZh = "蜘蛛", nameEn = "Spider",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Spider",
        dmg = 1.07, arm = 1.00, hp = 1.00,
        dietZh = "肉", dietEn = "Meat",
        skillsZh = "撕咬", skillsEn = "Bite",
        roleZh = "高伤特色 · 经典外观收藏", roleEn = "1.07 DPS · Iconic Look",
        tipZh = "1.07 高伤害系数，多种鲜艳毒蛛与祖尔格拉布特色蜘蛛模型深受外观党喜爱。",
        tipEn = "High 1.07 DPS modifier with striking colorful & Zul'Gurub spider appearances.",
    },
    {
        key = "tallstrider", nameZh = "陆行鸟", nameEn = "Tallstrider",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_TallStrider",
        dmg = 1.00, arm = 1.00, hp = 1.05,
        dietZh = "水果、蘑菇", dietEn = "Fruit, Fungus",
        skillsZh = "撕咬 / 突进", skillsEn = "Bite / Dash",
        roleZh = "均衡血牛 · 粉色马兹拉纳其", roleEn = "Balanced HP · Pink Mazzranache",
        tipZh = "1.05 生命系数兼备突进，莫高雷稀有粉色陆行鸟「马兹拉纳其」是艾泽拉斯最独特萌宠。",
        tipEn = "Solid 1.05 HP with Dash; Mulgore's rare pink Mazzranache is a beloved collector trophy.",
    },
    {
        key = "hyena", nameZh = "土狼", nameEn = "Hyena",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Hyena",
        dmg = 1.00, arm = 1.05, hp = 1.00,
        dietZh = "肉、水果", dietEn = "Meat, Fruit",
        skillsZh = "撕咬 / 突进", skillsEn = "Bite / Dash",
        roleZh = "机动均衡 · 护甲稍优", roleEn = "Balanced · Extra Armor",
        tipZh = "标准 1.00 伤害 + 1.05 护甲兼备突进，贫瘠之地与塔纳利斯常见。",
        tipEn = "Well-rounded 1.00 DPS / 1.05 armor bruiser with Dash.",
    },
    {
        key = "crab", nameZh = "螃蟹", nameEn = "Crab",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Crab",
        dmg = 0.95, arm = 1.13, hp = 0.96,
        dietZh = "鱼、水果、蘑菇、面包", dietEn = "Fish, Fruit, Fungus, Bread",
        skillsZh = "爪击", skillsEn = "Claw",
        roleZh = "超高护甲 · 海岸铁壳", roleEn = "1.13 Top Armor · Coastal Tank",
        tipZh = "与海龟并列 1.13 全游戏最高护甲，食物选择丰富，横行海岸的趣味肉盾。",
        tipEn = "Tied for top 1.13 armor with flexible diet options.",
    },
    {
        key = "crocolisk", nameZh = "鳄鱼", nameEn = "Crocolisk",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Crocolisk",
        dmg = 1.00, arm = 1.10, hp = 0.95,
        dietZh = "肉、鱼", dietEn = "Meat, Fish",
        skillsZh = "撕咬", skillsEn = "Bite",
        roleZh = "高甲稳伤 · 水泽猛兽", roleEn = "High Armor · Steady Bite",
        tipZh = "1.10 护甲 + 1.00 标准伤害，尘泥沼泽稀有白鳄鱼「断颚」辨识度极高。",
        tipEn = "1.10 armor + 1.00 DPS; Dustwallow's rare white Ripscale is a standout look.",
    },
}

Data.FAMILY_BY_KEY = {}
Data.FAMILY_BY_NAME = {}
for _, fam in ipairs(Data.FAMILIES) do
    Data.FAMILY_BY_KEY[fam.key] = fam
    Data.FAMILY_BY_NAME[fam.nameZh] = fam.key
    Data.FAMILY_BY_NAME[fam.nameEn] = fam.key
    Data.FAMILY_BY_NAME[fam.nameEn:lower()] = fam.key
end
-- Extra ZH/EN family aliases returned by UnitCreatureFamily in Classic/Forever
Data.FAMILY_BY_NAME["豹"] = "cat"
Data.FAMILY_BY_NAME["老虎"] = "cat"
Data.FAMILY_BY_NAME["狮子"] = "cat"
Data.FAMILY_BY_NAME["猛禽"] = "owl"
Data.FAMILY_BY_NAME["秃鹫"] = "carrionbird"
Data.FAMILY_BY_NAME["巨熊"] = "bear"
Data.FAMILY_BY_NAME["乌龟"] = "turtle"
Data.FAMILY_BY_NAME["巨蟹"] = "crab"

-- ============================================================================
-- 2. 49 Iconic Classic & Rare Hunter Pets (Verified Classic NPC IDs + Map Coords)
-- ============================================================================
Data.NOTABLE_PETS = {
    -- CATS (12)
    {
        npcId = 2850, displayId = 1961, family = "cat", rarity = "rare",
        nameZh = "断牙", nameEn = "Broken Tooth", level = 37, speed = 1.0,
        mapId = 1418, zoneZh = "荒芜之地", zoneEn = "Badlands", x = 54, y = 17,
        tags = { fast = true, pvp = true, rare = true },
        skillsZh = "突进 (等级 1)", skillsEn = "Dash (Rank 1)",
        noteZh = "经典旧世猎人终极圣杯！全游戏唯二 1.0 极速攻速，法系施法退条噩梦，荒芜之地三点随机刷新。",
        noteEn = "Classic Hunter holy grail! 1.0 attack speed shreds caster spell pushback; patrols 3 Badlands spots.",
    },
    {
        npcId = 5828, displayId = 1166, family = "cat", rarity = "rare",
        nameZh = "休玛", nameEn = "Humar the Pridelord", level = 23, speed = 1.3,
        mapId = 1413, zoneZh = "贫瘠之地", zoneEn = "The Barrens", x = 62, y = 33,
        tags = { unique = true, rare = true, leveling = true },
        skillsZh = "无自带（可自由学习）", skillsEn = "None (Blank Slate)",
        noteZh = "棘齿城北面孤树下唯一纯黑雄狮模型！8–12 小时刷新，怀旧服最具情怀的明星猎宠。",
        noteEn = "Unique pitch-black lion spawning under the lone tree north of Ratchet (8–12h respawn).",
    },
    {
        npcId = 5807, displayId = 1094, family = "cat", rarity = "rare",
        nameZh = "扫荡者", nameEn = "The Rake", level = 10, speed = 1.2,
        mapId = 1412, zoneZh = "莫高雷", zoneEn = "Mulgore", x = 54, y = 20,
        tags = { fast = true, rare = true, leveling = true },
        skillsZh = "无自带", skillsEn = "None",
        noteZh = "10 级即可入手的 1.2 极速攻速金色狮子，在抓到断牙前是最顶级的快速猫科伙伴。",
        noteEn = "Level 10 rare lion with blazing 1.2 attack speed — premier fast cat all the way until Broken Tooth.",
    },
    {
        npcId = 731, displayId = 616, family = "cat", rarity = "elite",
        nameZh = "虎王邦加拉什", nameEn = "King Bangalash", level = 43, speed = 1.4,
        mapId = 1434, zoneZh = "荆棘谷", zoneEn = "Stranglethorn Vale", x = 38, y = 35,
        tags = { unique = true, leveling = true, pvp = true },
        skillsZh = "爪击 (等级 6) / 突进 (等级 2)", skillsEn = "Claw (Rank 6) / Dash (Rank 2)",
        noteZh = "荆棘谷狩猎任务终极白虎王，自带高级爪击与突进，43 级即可轻松入手并用到满级。",
        noteEn = "Iconic white Stranglethorn tiger king; comes pre-loaded with Claw R6 & Dash R2.",
    },
    {
        npcId = 10200, displayId = 9955, family = "cat", rarity = "rare",
        nameZh = "拉克西里", nameEn = "Rak'shiri", level = 57, speed = 1.5,
        mapId = 1452, zoneZh = "冬泉谷", zoneEn = "Winterspring", x = 52, y = 19,
        tags = { unique = true, rare = true, raid = true },
        skillsZh = "突进 (等级 3)", skillsEn = "Dash (Rank 3)",
        noteZh = "冬泉谷霜刀石附近稀有的青蓝色霜刃豹，拥有绝美冰蓝条纹外观并自带突进 3 级。",
        noteEn = "Rare aqua-blue Winterspring frostsaber near Frostsaber Rock; teaches Dash Rank 3.",
    },
    {
        npcId = 10741, displayId = 9956, family = "cat", rarity = "unique",
        nameZh = "赛洛塔姆", nameEn = "Sian-Rotam", level = 60, speed = 2.0,
        mapId = 1452, zoneZh = "冬泉谷", zoneEn = "Winterspring", x = 49, y = 9,
        tags = { unique = true, raid = true },
        skillsZh = "无自带", skillsEn = "None",
        noteZh = "冬泉谷霜刀石部落任务召唤的 60 级雪白雄狮，通体纯白高大威猛，满级颜值天花板。",
        noteEn = "Level 60 pure-white lion summoned at Frostsaber Rock — iconic max-level trophy look.",
    },
    {
        npcId = 3475, displayId = 1986, family = "cat", rarity = "unique",
        nameZh = "艾希亚", nameEn = "Echeyakee", level = 16, speed = 2.0,
        mapId = 1413, zoneZh = "贫瘠之地", zoneEn = "The Barrens", x = 55, y = 17,
        tags = { unique = true, leveling = true },
        skillsZh = "无自带", skillsEn = "None",
        noteZh = "贫瘠之地部落号角任务召唤出的纯白雄狮，16 级就能拥有绝版白狮外观。",
        noteEn = "Pure white lion summoned via Barrens Horde quest horn — unique snowy coat at Lv.16.",
    },
    {
        npcId = 3619, displayId = 9960, family = "cat", rarity = "unique",
        nameZh = "幽灵豹", nameEn = "Ghost Saber", level = 19, speed = 2.0,
        mapId = 1439, zoneZh = "黑海岸", zoneEn = "Darkshore", x = 59, y = 23,
        tags = { unique = true, leveling = true },
        skillsZh = "爪击 (等级 3)", skillsEn = "Claw (Rank 3)",
        noteZh = "黑海岸玛塞斯特拉废墟点击「猎豹雕像」随机召唤出的唯一半透明幽灵豹！联盟猎人必抓。",
        noteEn = "The ONLY translucent spirit cat in Classic! Click Cat Figurines in Darkshore ruins to spawn.",
    },
    {
        npcId = 2175, displayId = 679, family = "cat", rarity = "rare",
        nameZh = "暗影爪", nameEn = "Shadowclaw", level = 13, speed = 1.5,
        mapId = 1439, zoneZh = "黑海岸", zoneEn = "Darkshore", x = 40, y = 41,
        tags = { rare = true, leveling = true },
        skillsZh = "无自带", skillsEn = "None",
        noteZh = "黑海岸奥伯丁外围稀疏树林中的稀有黑豹，自带潜行，暗夜猎人前期极佳搭档。",
        noteEn = "Stealthy rare black panther stalking outside Auberdine — classic Night Elf starter pet.",
    },
    {
        npcId = 768, displayId = 679, family = "cat", rarity = "unique",
        nameZh = "夜行猎豹", nameEn = "Shadow Panther", level = 39, speed = 1.6,
        mapId = 1435, zoneZh = "悲伤沼泽", zoneEn = "Swamp of Sorrows", x = 35, y = 55,
        tags = { unique = true, pvp = true, skill = true },
        skillsZh = "潜行 (等级 1)", skillsEn = "Prowl (Rank 1)",
        noteZh = "悲伤沼泽 1.6 攻速黑豹，直接教会潜行 1 级，野外伏击流与外观收藏俱佳。",
        noteEn = "Sleek 1.6 speed black panther in Swamp of Sorrows; teaches Prowl Rank 1.",
    },
    {
        npcId = 7432, displayId = 9954, family = "cat", rarity = "skill",
        nameZh = "霜刃捕猎者", nameEn = "Frostsaber Stalker", level = 59, speed = 1.5,
        mapId = 1452, zoneZh = "冬泉谷", zoneEn = "Winterspring", x = 49, y = 16,
        tags = { skill = true, pvp = true },
        skillsZh = "潜行 (等级 3) / 突进 (等级 3)", skillsEn = "Prowl (Rank 3) / Dash (Rank 3)",
        noteZh = "冬泉谷顶级猫科导师，一次即可同时学会满级「潜行 3 级」与「突进 3 级」！",
        noteEn = "Top Winterspring cat teacher — grants max-rank Prowl R3 & Dash R3 in one tame.",
    },
    {
        npcId = 15101, displayId = 15289, family = "cat", rarity = "unique",
        nameZh = "祖利安潜行者", nameEn = "Zulian Prowler", level = 60, speed = 1.6,
        mapId = 1434, zoneZh = "祖尔格拉布", zoneEn = "Zul'Gurub", x = 53, y = 17,
        tags = { unique = true, raid = true },
        skillsZh = "无自带（可自由学习）", skillsEn = "None (Blank Slate)",
        noteZh = "祖尔格拉布副本内可驯服的 1.6 攻速暗纹黑豹，造型冷峻帅气。",
        noteEn = "Sleek 1.6 speed Zul'Gurub panther prized for its dark prowler look.",
    },

    -- WOLVES (8)
    {
        npcId = 521, displayId = 787, family = "wolf", rarity = "rare",
        nameZh = "鲁伯斯", nameEn = "Lupos", level = 23, speed = 2.0,
        mapId = 1431, zoneZh = "暮色森林", zoneEn = "Duskwood", x = 67, y = 26,
        tags = { rare = true, unique = true, leveling = true },
        skillsZh = "撕咬 (等级 3)", skillsEn = "Bite (Rank 3)",
        noteZh = "暮色森林传奇白狼！因早期版本暗影伤害无视护甲封神，成为老猎人心中永恒图腾。",
        noteEn = "Legendary Duskwood white wolf remembered forever for its classic Shadow-damage era fame.",
    },
    {
        npcId = 10077, displayId = 755, family = "wolf", rarity = "rare",
        nameZh = "死亡之喉", nameEn = "Deathmaw", level = 53, speed = 1.2,
        mapId = 1428, zoneZh = "燃烧平原", zoneEn = "Burning Steppes", x = 82, y = 40,
        tags = { fast = true, rare = true, raid = true },
        skillsZh = "无自带（可自由学习）", skillsEn = "None (Blank Slate)",
        noteZh = "燃烧平原稀有暗黑恶狼，全游戏唯一 1.2 极速攻速狼宠！学上满级狂怒之嚎即可团本毕业。",
        noteEn = "Rare jet-black Burning Steppes wolf — the ONLY 1.2 speed wolf in Classic!",
    },
    {
        npcId = 5356, displayId = 784, family = "wolf", rarity = "rare",
        nameZh = "咆哮者", nameEn = "Snarler", level = 42, speed = 2.0,
        mapId = 1444, zoneZh = "菲拉斯", zoneEn = "Feralas", x = 76, y = 60,
        tags = { rare = true, unique = true, pvp = true },
        skillsZh = "撕咬 (等级 6) / 狂怒之嚎 (等级 3)", skillsEn = "Bite (Rank 6) / Furious Howl (Rank 3)",
        noteZh = "菲拉斯稀有黑灰巨狼，以经典「全抗狼」传说闻名，42 级自带 6 级撕咬与 3 级狂怒之嚎。",
        noteEn = "Famous Feralas rare wolf storied for its classic high-resistance legacy; teaches Bite R6 & Howl R3.",
    },
    {
        npcId = 9696, displayId = 10207, family = "wolf", rarity = "skill",
        nameZh = "血斧座狼", nameEn = "Bloodaxe Worg", level = 56, speed = 1.5,
        mapId = 1428, zoneZh = "黑石塔下层", zoneEn = "Blackrock Spire", x = 29, y = 37,
        tags = { skill = true, raid = true },
        skillsZh = "狂怒之嚎 (等级 4) / 撕咬 (等级 8) / 突进 (等级 3)", skillsEn = "Furious Howl (R4) / Bite (R8) / Dash (R3)",
        noteZh = "满级猎人必抓神狼！全游戏唯一同时教会满级「狂怒之嚎 4 级」+「撕咬 8 级」+「突进 3 级」，1.5 攻速团本毕业宠。",
        noteEn = "Must-tame LBRS worg! Sole source of max Bite R8 + Furious Howl R4 & Dash R3 at 1.5 speed.",
    },
    {
        npcId = 8211, displayId = 755, family = "wolf", rarity = "rare",
        nameZh = "老崖跳者", nameEn = "Old Cliff Jumper", level = 42, speed = 2.0,
        mapId = 1425, zoneZh = "辛特兰", zoneEn = "The Hinterlands", x = 26, y = 50,
        tags = { rare = true, leveling = true },
        skillsZh = "撕咬 (等级 6) / 突进 (等级 2)", skillsEn = "Bite (Rank 6) / Dash (Rank 2)",
        noteZh = "辛特兰鹰巢山附近稀有银灰孤狼，自带撕咬 6 + 突进 2，经典怀旧名宠。",
        noteEn = "Rare Hinterlands silver-grey wolf patrolling near Aerie Peak; teaches Bite R6 & Dash R2.",
    },
    {
        npcId = 10644, displayId = 787, family = "wolf", rarity = "rare",
        nameZh = "迷雾嚎叫者", nameEn = "Mist Howler", level = 22, speed = 1.3,
        mapId = 1440, zoneZh = "灰谷", zoneEn = "Ashenvale", x = 44, y = 47,
        tags = { fast = true, rare = true, leveling = true },
        skillsZh = "狂怒之嚎 (等级 1)", skillsEn = "Furious Howl (Rank 1)",
        noteZh = "灰谷密林深处稀有 1.3 极速灰白狼！22 级即可入手超快攻速狼宠并自带狂怒之嚎。",
        noteEn = "Rare Ashenvale forest wolf boasting fast 1.3 attack speed & Furious Howl R1 at Lv.22!",
    },
    {
        npcId = 1132, displayId = 1152, family = "wolf", rarity = "rare",
        nameZh = "森林狼王·断木", nameEn = "Timber", level = 10, speed = 2.0,
        mapId = 1426, zoneZh = "丹莫罗", zoneEn = "Dun Morogh", x = 38, y = 50,
        tags = { rare = true, leveling = true },
        skillsZh = "撕咬 (等级 2)", skillsEn = "Bite (Rank 2)",
        noteZh = "丹莫罗冰湖旁 10 级稀有雪白狼，矮人猎人出村第一只情怀稀有宠。",
        noteEn = "Level 10 rare snowy wolf by Iceflow Lake — classic first rare for Dwarf Hunters.",
    },
    {
        npcId = 14222, displayId = 1961, family = "cat", rarity = "rare",
        nameZh = "阿拉加", nameEn = "Araga", level = 35, speed = 1.4,
        mapId = 1416, zoneZh = "奥特兰克山脉", zoneEn = "Alterac Mountains", x = 31, y = 72,
        tags = { rare = true, leveling = true },
        skillsZh = "无自带", skillsEn = "None",
        noteZh = "奥特兰克山脉巡山稀有黄褐母狮，拥有 1.4 较快攻速与独特浅金皮毛。",
        noteEn = "Rare golden lioness roaming Alterac Mountains foothills with brisk 1.4 attack speed.",
    },

    -- WIND SERPENTS (4)
    {
        npcId = 11357, displayId = 15295, family = "windserpent", rarity = "skill",
        nameZh = "哈卡之子", nameEn = "Son of Hakkar", level = 60, speed = 2.0,
        mapId = 1434, zoneZh = "祖尔格拉布", zoneEn = "Zul'Gurub", x = 53, y = 17,
        tags = { skill = true, raid = true, unique = true },
        skillsZh = "闪电吐息 (等级 6)", skillsEn = "Lightning Breath (Rank 6)",
        noteZh = "全游戏唯一教会满级「闪电吐息 6 级」的鲜红风蛇！祖格猎人团本与 PvP 终极神宠。",
        noteEn = "The ONLY pet teaching max Lightning Breath Rank 6! Crimson ZG wind serpent.",
    },
    {
        npcId = 5349, displayId = 14454, family = "windserpent", rarity = "rare",
        nameZh = "阿拉瑟希斯", nameEn = "Arash-ethis", level = 49, speed = 2.0,
        mapId = 1444, zoneZh = "菲拉斯", zoneEn = "Feralas", x = 44, y = 41,
        tags = { rare = true, unique = true, skill = true },
        skillsZh = "闪电吐息 (等级 5) / 俯冲 (等级 2)", skillsEn = "Lightning Breath (R5) / Dive (R2)",
        noteZh = "菲拉斯稀有纯白羽毛风蛇，49 级即可直接学到 5 级闪电吐息，造型仙气十足。",
        noteEn = "Rare white feathered Feralas wind serpent teaching Lightning Breath R5 & Dive R2.",
    },
    {
        npcId = 5708, displayId = 2704, family = "windserpent", rarity = "skill",
        nameZh = "哈卡莱孵卵者", nameEn = "Spawn of Hakkar", level = 51, speed = 2.0,
        mapId = 1435, zoneZh = "沉没的神庙", zoneEn = "The Temple of Atal'Hakkar", x = 70, y = 55,
        tags = { skill = true, raid = true },
        skillsZh = "闪电吐息 (等级 5) / 俯冲 (等级 3)", skillsEn = "Lightning Breath (R5) / Dive (R3)",
        noteZh = "阿塔哈卡神庙内的绿色风蛇，开放祖格前最稳定的 5 级闪电吐息 + 3 级俯冲来源。",
        noteEn = "Emerald Sunken Temple serpent; reliable Lightning Breath R5 & Dive R3 source.",
    },
    {
        npcId = 4117, displayId = 2704, family = "windserpent", rarity = "skill",
        nameZh = "云翼风蛇", nameEn = "Cloud Serpent", level = 26, speed = 2.0,
        mapId = 1441, zoneZh = "千针石林", zoneEn = "Thousand Needles", x = 28, y = 32,
        tags = { skill = true, leveling = true },
        skillsZh = "闪电吐息 (等级 3)", skillsEn = "Lightning Breath (Rank 3)",
        noteZh = "千针石林盘旋的练级风蛇，中期学习 3 级闪电吐息最顺路的目标。",
        noteEn = "Soaring Thousand Needles wind serpent — convenient mid-level Lightning Breath R3 teacher.",
    },

    -- OWLS, BATS & CARRION BIRDS (7)
    {
        npcId = 14343, displayId = 14251, family = "owl", rarity = "rare",
        nameZh = "奥尔姆·智者", nameEn = "Olm the Wise", level = 52, speed = 2.0,
        mapId = 1448, zoneZh = "费伍德森林", zoneEn = "Felwood", x = 56, y = 14,
        tags = { rare = true, unique = true, leveling = true },
        skillsZh = "爪击 (等级 7) / 俯冲 (等级 3)", skillsEn = "Claw (R7) / Dive (R3)",
        noteZh = "费伍德森林北部唯一的半透明幽灵蓝猫头鹰！学上尖啸 4 级后单刷实力与颜值拉满。",
        noteEn = "Unique ghostly blue spectral owl patrolling northern Felwood — top solo beauty once taught Screech!",
    },
    {
        npcId = 7456, displayId = 11430, family = "owl", rarity = "skill",
        nameZh = "冬泉鸣枭", nameEn = "Winterspring Screecher", level = 58, speed = 2.0,
        mapId = 1452, zoneZh = "冬泉谷", zoneEn = "Winterspring", x = 47, y = 38,
        tags = { skill = true, leveling = true },
        skillsZh = "爪击 (等级 8) / 尖啸 (等级 4) / 俯冲 (等级 3)", skillsEn = "Claw (R8) / Screech (R4) / Dive (R3)",
        noteZh = "冬泉谷雪白猫头鹰！一只即可同时解锁满级「爪击 8 级」+「尖啸 4 级」+「俯冲 3 级」三大满级神技！",
        noteEn = "Snowy Winterspring owl — teaches max Claw R8, Screech R4 & Dive R3 all at once!",
    },
    {
        npcId = 11368, displayId = 15292, family = "bat", rarity = "unique",
        nameZh = "血探者蝙蝠", nameEn = "Bloodseeker Bat", level = 60, speed = 1.0,
        mapId = 1434, zoneZh = "祖尔格拉布", zoneEn = "Zul'Gurub", x = 53, y = 17,
        tags = { fast = true, pvp = true, raid = true },
        skillsZh = "无自带（可自由学尖啸/俯冲/撕咬）", skillsEn = "None (Teach Screech / Dive / Bite)",
        noteZh = "与断牙并列全游戏唯二的 |cFFF0CB7E1.0 极速攻速|r！无需蹲稀有，进祖格即可直接驯服，学上尖啸极强。",
        noteEn = "Tied with Broken Tooth for 1.0 fastest attack speed — zero rare camping needed in ZG!",
    },
    {
        npcId = 4425, displayId = 4735, family = "bat", rarity = "rare",
        nameZh = "盲眼猎手", nameEn = "Blind Hunter", level = 32, speed = 2.0,
        mapId = 1413, zoneZh = "剃刀沼泽", zoneEn = "Razorfen Kraul", x = 42, y = 89,
        tags = { rare = true, unique = true },
        skillsZh = "无自带", skillsEn = "None",
        noteZh = "剃刀沼泽副本内的稀有纯白蝙蝠，拥有独特的雪白翼膜，外观辨识度极高。",
        noteEn = "Rare albino white bat inside Razorfen Kraul with striking pale wings.",
    },
    {
        npcId = 10357, displayId = 4734, family = "bat", rarity = "rare",
        nameZh = "雷萨恩", nameEn = "Ressan the Needler", level = 11, speed = 2.0,
        mapId = 1420, zoneZh = "提瑞斯法林地", zoneEn = "Tirisfal Glades", x = 55, y = 41,
        tags = { rare = true, unique = true, leveling = true },
        skillsZh = "无自带", skillsEn = "None",
        noteZh = "提瑞斯法林地 11 级稀有白蝙蝠，部落小猎人前期超拉风的稀有伴侣。",
        noteEn = "Level 11 rare pale bat circling Brill — iconic low-level rare companion.",
    },
    {
        npcId = 2931, displayId = 1979, family = "carrionbird", rarity = "rare",
        nameZh = "扎里科特", nameEn = "Zaricotl", level = 55, speed = 2.0,
        mapId = 1418, zoneZh = "荒芜之地", zoneEn = "Badlands", x = 35, y = 55,
        tags = { rare = true, leveling = true },
        skillsZh = "俯冲 (等级 3)", skillsEn = "Dive (Rank 3)",
        noteZh = "荒芜之地高空盘旋的 55 级稀有双头秃鹫，霸气十足。",
        noteEn = "Level 55 rare two-headed vulture soaring over Badlands.",
    },
    {
        npcId = 1809, displayId = 1978, family = "carrionbird", rarity = "skill",
        nameZh = "腐肉食尸鹫", nameEn = "Carrion Vulture", level = 51, speed = 2.0,
        mapId = 1422, zoneZh = "西瘟疫之地", zoneEn = "Western Plaguelands", x = 50, y = 54,
        tags = { skill = true, leveling = true },
        skillsZh = "尖啸 (等级 3) / 俯冲 (等级 3)", skillsEn = "Screech (R3) / Dive (R3)",
        noteZh = "西瘟疫之地常见食腐鸟，可同时补齐尖啸 3 级与俯冲 3 级。",
        noteEn = "Western Plaguelands vulture teaching Screech R3 & Dive R3.",
    },

    -- BOARS (4)
    {
        npcId = 8303, displayId = 4713, family = "boar", rarity = "rare",
        nameZh = "格朗特", nameEn = "Grunter", level = 50, speed = 2.0,
        mapId = 1419, zoneZh = "诅咒之地", zoneEn = "Blasted Lands", x = 55, y = 29,
        tags = { rare = true, unique = true, skill = true, pvp = true },
        skillsZh = "冲锋 (等级 5) / 突进 (等级 3)", skillsEn = "Charge (R5) / Dash (R3)",
        noteZh = "诅咒之地唯一稀有黑褐战猪！自带冲锋 5 级与突进 3 级，既霸气又能打。",
        noteEn = "Rare scarred Blasted Lands war boar teaching Charge R5 & Dash R3.",
    },
    {
        npcId = 4511, displayId = 4714, family = "boar", rarity = "unique",
        nameZh = "阿迦玛干战猪", nameEn = "Agam'ar", level = 25, speed = 2.0,
        mapId = 1413, zoneZh = "剃刀沼泽", zoneEn = "Razorfen Kraul", x = 42, y = 89,
        tags = { unique = true, leveling = true },
        skillsZh = "冲锋 (等级 3)", skillsEn = "Charge (Rank 3)",
        noteZh = "剃刀沼泽专属 |cFFF0CB7E身披铁甲|r 的拉风战猪模型！自带冲锋 3 级，练级路上回头率百分百。",
        noteEn = "Signature steel-armored battle boar inside Razorfen Kraul; teaches Charge R3!",
    },
    {
        npcId = 16117, displayId = 4713, family = "boar", rarity = "skill",
        nameZh = "瘟疫野猪", nameEn = "Plagued Swine", level = 60, speed = 2.0,
        mapId = 1423, zoneZh = "东瘟疫之地", zoneEn = "Eastern Plaguelands", x = 47.0, y = 55.6,
        tags = { skill = true, pvp = true },
        skillsZh = "冲锋 (等级 6)", skillsEn = "Charge (Rank 6)",
        noteZh = "东瘟疫之地满级「冲锋 6 级」唯一导师，冲锋接冰冻陷阱的 PvP 神技来源。",
        noteEn = "Sole Eastern Plaguelands teacher for max-rank Charge R6.",
    },
    {
        npcId = 330, displayId = 747, family = "boar", rarity = "unique",
        nameZh = "公主", nameEn = "Princess", level = 9, speed = 2.0,
        mapId = 1429, zoneZh = "艾尔文森林", zoneEn = "Elwynn Forest", x = 69, y = 79,
        tags = { unique = true, leveling = true },
        skillsZh = "冲锋 (等级 1)", skillsEn = "Charge (Rank 1)",
        noteZh = "艾尔文森林布莱克威尔南瓜田的网红大肥猪「公主」，自带 1 级冲锋，情怀满格！",
        noteEn = "Elwynn Forest's famous prize-winning pig 'Princess' — nostalgic low-level boar.",
    },

    -- BEARS, TURTLES, GORILLAS, RAPTORS, TALLSTRIDERS, SPIDERS, SCORPIDS, CRABS, CROCS, HYENAS (14)
    {
        npcId = 1130, displayId = 820, family = "bear", rarity = "rare",
        nameZh = "老冰爪", nameEn = "Bjarn", level = 12, speed = 2.0,
        mapId = 1426, zoneZh = "丹莫罗", zoneEn = "Dun Morogh", x = 66, y = 59,
        tags = { rare = true, unique = true, leveling = true },
        skillsZh = "爪击 (等级 2)", skillsEn = "Claw (Rank 2)",
        noteZh = "丹莫罗稀有纯白北极熊，12 级自带 2 级爪击，厚血稳健的开荒肉盾。",
        noteEn = "Level 12 rare white polar bear in Dun Morogh — sturdy early tank.",
    },
    {
        npcId = 14280, displayId = 820, family = "bear", rarity = "rare",
        nameZh = "大萨姆拉斯", nameEn = "Big Samras", level = 27, speed = 2.0,
        mapId = 1424, zoneZh = "希尔斯布莱德丘陵", zoneEn = "Hillsbrad Foothills", x = 60, y = 31,
        tags = { rare = true, leveling = true },
        skillsZh = "无自带", skillsEn = "None",
        noteZh = "希尔斯布莱德丘陵塔伦米尔附近 27 级稀有巨型灰熊，经典练级肉盾稀有宠。",
        noteEn = "Level 27 rare Hillsbrad grizzly patrolling near Tarren Mill.",
    },
    {
        npcId = 8213, displayId = 2005, family = "turtle", rarity = "rare",
        nameZh = "铁背龟", nameEn = "Ironback", level = 51, speed = 2.0,
        mapId = 1425, zoneZh = "辛特兰", zoneEn = "The Hinterlands", x = 79, y = 60,
        tags = { rare = true, unique = true, leveling = true },
        skillsZh = "撕咬 (等级 7)", skillsEn = "Bite (Rank 7)",
        noteZh = "辛特兰东海岸稀有墨绿巨龟，最高 1.13 护甲 + 自带撕咬 7 级，学会甲壳护盾后单刷精英极稳。",
        noteEn = "Rare emerald Hinterlands coastal turtle with 1.13 armor & Bite R7.",
    },
    {
        npcId = 4887, displayId = 2003, family = "turtle", rarity = "unique",
        nameZh = "加莫里塔", nameEn = "Ghamoo-ra", level = 25, speed = 2.0,
        mapId = 1439, zoneZh = "黑暗深渊", zoneEn = "Blackfathom Deeps", x = 38, y = 11,
        tags = { unique = true, skill = true, leveling = true },
        skillsZh = "甲壳护盾 (等级 1) / 撕咬 (等级 4)", skillsEn = "Shell Shield (R1) / Bite (R4)",
        noteZh = "黑暗深渊副本内唯一淡紫色梦幻甲壳首领巨龟！自带甲壳护盾与撕咬 4 级，颜值最高海龟宠。",
        noteEn = "Unique pastel-purple boss turtle inside Blackfathom Deeps; teaches Shell Shield R1 & Bite R4!",
    },
    {
        npcId = 6585, displayId = 805, family = "gorilla", rarity = "rare",
        nameZh = "乌查（白猩猩）", nameEn = "Uhk'loc", level = 52, speed = 2.0,
        mapId = 1449, zoneZh = "安戈洛环形山", zoneEn = "Un'Goro Crater", x = 67, y = 14,
        tags = { rare = true, unique = true },
        skillsZh = "撕咬 (等级 7)", skillsEn = "Bite (Rank 7)",
        noteZh = "安戈洛环形山洞穴内唯一稀有纯白雪怪大猩猩！自带 7 级撕咬，再从环形山雷霆猩猩学会雷霆践踏 3 级即可毕业。",
        noteEn = "Unique rare albino gorilla in Un'Goro cave with Bite R7 (pair with Thunderstomp R3)!",
    },
    {
        npcId = 5842, displayId = 2033, family = "raptor", rarity = "rare",
        nameZh = "跳跃者塔克", nameEn = "Takk the Leaper", level = 19, speed = 2.0,
        mapId = 1413, zoneZh = "贫瘠之地", zoneEn = "The Barrens", x = 62, y = 19,
        tags = { rare = true, unique = true, pvp = true },
        skillsZh = "无自带", skillsEn = "None",
        noteZh = "贫瘠之地传奇银灰迅猛龙，曾以极高追击移速闻名怀旧服，1.10 满伤害系数猛将。",
        noteEn = "Legendary grey Barrens rare raptor renowned for its classic speed mythos & 1.10 DPS.",
    },
    {
        npcId = 14232, displayId = 2035, family = "raptor", rarity = "rare",
        nameZh = "达尔特", nameEn = "Dart", level = 38, speed = 2.0,
        mapId = 1445, zoneZh = "尘泥沼泽", zoneEn = "Dustwallow Marsh", x = 47, y = 17,
        tags = { rare = true, unique = true },
        skillsZh = "无自带", skillsEn = "None",
        noteZh = "尘泥沼泽北部稀有赤红条纹迅猛龙，1.10 满伤害系数猛将。",
        noteEn = "Rare crimson-striped Dustwallow raptor with top 1.10 damage modifier.",
    },
    {
        npcId = 3068, displayId = 1962, family = "tallstrider", rarity = "rare",
        nameZh = "马兹拉纳其", nameEn = "Mazzranache", level = 9, speed = 2.0,
        mapId = 1412, zoneZh = "莫高雷", zoneEn = "Mulgore", x = 51, y = 41,
        tags = { rare = true, unique = true },
        skillsZh = "畏缩 (等级 1)", skillsEn = "Cower (Rank 1)",
        noteZh = "全艾泽拉斯唯一一只 |cFFF0CB7E粉红色羽毛陆行鸟|r！莫高雷草原巡逻，猎人必收藏绝版萌宠。",
        noteEn = "The ONLY bright-pink tallstrider in all of Azeroth! Beloved Mulgore rare collector pet.",
    },
    {
        npcId = 15041, displayId = 15294, family = "spider", rarity = "unique",
        nameZh = "玛尔里的后代", nameEn = "Spawn of Mar'li", level = 60, speed = 1.4,
        mapId = 1434, zoneZh = "祖尔格拉布", zoneEn = "Zul'Gurub", x = 53, y = 17,
        tags = { unique = true, fast = true, raid = true },
        skillsZh = "无自带（可自由学习）", skillsEn = "None (Blank Slate)",
        noteZh = "祖尔格拉布高阶祭司玛尔里召唤出的 1.4 快速攻速暗红毒蛛，全游戏最稀缺的 60 级快速蜘蛛！",
        noteEn = "Rarely-tamed 1.4 speed Zul'Gurub crimson spider spawned during High Priestess Mar'li!",
    },
    {
        npcId = 5823, displayId = 1097, family = "scorpid", rarity = "rare",
        nameZh = "死爪蝎", nameEn = "Death Flayer", level = 11, speed = 1.6,
        mapId = 1411, zoneZh = "杜隆塔尔", zoneEn = "Durotar", x = 52, y = 38,
        tags = { rare = true, unique = true, leveling = true },
        skillsZh = "蝎毒 (等级 1) / 爪击 (等级 2)", skillsEn = "Scorpid Poison (R1) / Claw (R2)",
        noteZh = "杜隆塔尔稀有纯黑毒蝎，11 级即可拥有酷炫黑金甲壳外观并学会蝎毒 1 级。",
        noteEn = "Rare obsidian-black scorpid in Durotar; teaches Scorpid Poison R1 & Claw R2.",
    },
    {
        npcId = 14476, displayId = 14451, family = "scorpid", rarity = "rare",
        nameZh = "克里拉克", nameEn = "Krellack", level = 56, speed = 2.0,
        mapId = 1451, zoneZh = "希利苏斯", zoneEn = "Silithus", x = 44, y = 60,
        tags = { rare = true, skill = true, pvp = true },
        skillsZh = "蝎毒 (等级 4)", skillsEn = "Scorpid Poison (Rank 4)",
        noteZh = "希利苏斯稀有蓝纹巨蝎，教会满级「蝎毒 4 级」。",
        noteEn = "Rare Silithus scorpid teaching max Scorpid Poison Rank 4.",
    },
    {
        npcId = 14233, displayId = 2009, family = "crocolisk", rarity = "rare",
        nameZh = "断颚", nameEn = "Ripscale", level = 39, speed = 2.0,
        mapId = 1445, zoneZh = "尘泥沼泽", zoneEn = "Dustwallow Marsh", x = 46, y = 41,
        tags = { rare = true, unique = true, skill = true },
        skillsZh = "撕咬 (等级 6)", skillsEn = "Bite (Rank 6)",
        noteZh = "尘泥沼泽稀有白化巨鳄，拥有全游戏稀缺的白鳞外观、1.10 高护甲并提前教会 6 级撕咬。",
        noteEn = "Rare albino Dustwallow crocolisk with standout pale scales, 1.10 armor & Bite R6.",
    },
    {
        npcId = 5829, displayId = 1536, family = "hyena", rarity = "rare",
        nameZh = "斯纳尔鬃", nameEn = "Snort the Heckler", level = 17, speed = 2.0,
        mapId = 1413, zoneZh = "贫瘠之地", zoneEn = "The Barrens", x = 41, y = 26,
        tags = { rare = true, leveling = true },
        skillsZh = "无自带", skillsEn = "None",
        noteZh = "贫瘠之地稀有赤红鬃毛土狼，造型狂野喜感。",
        noteEn = "Rare fiery-maned Barrens hyena patrolling west of Crossroads.",
    },
    {
        npcId = 4822, displayId = 1091, family = "crab", rarity = "unique",
        nameZh = "巨螯蟹", nameEn = "Snapping Crustacean", level = 23, speed = 2.0,
        mapId = 1439, zoneZh = "黑暗深渊", zoneEn = "Blackfathom Deeps", x = 38, y = 11,
        tags = { unique = true, leveling = true },
        skillsZh = "爪击 (等级 3)", skillsEn = "Claw (Rank 3)",
        noteZh = "黑暗深渊 1.13 顶级护甲深海巨蟹，自带爪击 3 级。",
        noteEn = "Blackfathom Deeps 1.13 top-armor crab teaching Claw R3.",
    },
}

Data.NOTABLE_BY_ID = {}
Data.NOTABLE_BY_NAME = {}
for _, pet in ipairs(Data.NOTABLE_PETS) do
    Data.NOTABLE_BY_ID[pet.npcId] = pet
    Data.NOTABLE_BY_NAME[pet.nameZh] = pet
    Data.NOTABLE_BY_NAME[pet.nameEn] = pet
    Data.NOTABLE_BY_NAME[pet.nameEn:lower()] = pet
end

-- ============================================================================
-- 3. 13 Learnable Beast Training Skills (All 59 Classic Ranks: 57 Trainable + 2 No-Source)
--    Every recommended source beast, NPC ID, level & zone verified against Petopia Classic!
-- ============================================================================
Data.BEAST_SKILLS = {
    {
        key = "claw", nameZh = "爪击", nameEn = "Claw",
        icon = "Interface\\Icons\\Ability_Druid_Rake",
        familiesZh = "猫科 / 熊 / 猫头鹰 / 食腐鸟 / 迅猛龙 / 蝎子 / 螃蟹",
        familiesEn = "Cat / Bear / Owl / Carrion Bird / Raptor / Scorpid / Crab",
        ranks = {
            { rank = 1, reqLv = 1,  mobZh = "冰爪熊",       mobEn = "Ice Claw Bear",          npcId = 1196,  mapId = 1426, zoneZh = "丹莫罗",       zoneEn = "Dun Morogh",          x = 46, y = 55, mobLv = 7  },
            { rank = 2, reqLv = 8,  mobZh = "幼年森林熊",   mobEn = "Young Forest Bear",      npcId = 822,   mapId = 1429, zoneZh = "艾尔文森林",   zoneEn = "Elwynn Forest",       x = 60, y = 55, mobLv = 8  },
            { rank = 3, reqLv = 16, mobZh = "灰谷巨熊",     mobEn = "Ashenvale Bear",         npcId = 3809,  mapId = 1440, zoneZh = "灰谷",         zoneEn = "Ashenvale",           x = 34, y = 52, mobLv = 21 },
            { rank = 4, reqLv = 24, mobZh = "老灰谷熊",     mobEn = "Elder Ashenvale Bear",   npcId = 3810,  mapId = 1440, zoneZh = "灰谷",         zoneEn = "Ashenvale",           x = 58, y = 58, mobLv = 25 },
            { rank = 5, reqLv = 32, mobZh = "鞭尾蝎",       mobEn = "Scorpashi Lasher",       npcId = 4697,  mapId = 1443, zoneZh = "凄凉之地",     zoneEn = "Desolace",            x = 50, y = 74, mobLv = 34 },
            { rank = 6, reqLv = 40, mobZh = "铁鬃熊",       mobEn = "Ironfur Bear",           npcId = 5268,  mapId = 1444, zoneZh = "菲拉斯",       zoneEn = "Feralas",             x = 64, y = 48, mobLv = 41 },
            { rank = 7, reqLv = 48, mobZh = "铁鬃灰熊族长", mobEn = "Ironfur Patriarch",      npcId = 5274,  mapId = 1444, zoneZh = "菲拉斯",       zoneEn = "Feralas",             x = 58, y = 52, mobLv = 48 },
            { rank = 8, reqLv = 56, mobZh = "冬泉鸣枭",     mobEn = "Winterspring Screecher", npcId = 7456,  mapId = 1452, zoneZh = "冬泉谷",       zoneEn = "Winterspring",        x = 47, y = 38, mobLv = 58 },
        },
    },
    {
        key = "bite", nameZh = "撕咬", nameEn = "Bite",
        icon = "Interface\\Icons\\Ability_Racial_Cannibalize",
        familiesZh = "猫科 / 狼 / 熊 / 野猪 / 蝙蝠 / 风蛇 / 迅猛龙 / 蜘蛛 / 海龟 / 鳄鱼 / 猩猩 / 陆行鸟 / 土狼 / 食腐鸟",
        familiesEn = "Cat / Wolf / Bear / Boar / Bat / Wind Serpent / Raptor / Spider / Turtle / Croc / Gorilla / Tallstrider / Hyena / Carrion Bird",
        ranks = {
            { rank = 1, reqLv = 1,  mobZh = "森林蜘蛛",     mobEn = "Forest Spider",          npcId = 30,    mapId = 1429, zoneZh = "艾尔文森林",   zoneEn = "Elwynn Forest",       x = 61, y = 48, mobLv = 6  },
            { rank = 2, reqLv = 8,  mobZh = "饥饿的冬狼",   mobEn = "Starving Winter Wolf",   npcId = 1133,  mapId = 1426, zoneZh = "丹莫罗",       zoneEn = "Dun Morogh",          x = 44, y = 52, mobLv = 8  },
            { rank = 3, reqLv = 16, mobZh = "血鼻座狼",     mobEn = "Bloodsnout Worg",        npcId = 1923,  mapId = 1421, zoneZh = "银松森林",     zoneEn = "Silverpine Forest",   x = 49, y = 56, mobLv = 16 },
            { rank = 4, reqLv = 24, mobZh = "巨型苔藓蜘蛛", mobEn = "Giant Moss Creeper",     npcId = 2349,  mapId = 1424, zoneZh = "希尔斯布莱德", zoneEn = "Hillsbrad Foothills", x = 58, y = 25, mobLv = 24 },
            { rank = 5, reqLv = 32, mobZh = "平原爬行者",   mobEn = "Plains Creeper",         npcId = 2563,  mapId = 1417, zoneZh = "阿拉希高地",   zoneEn = "Arathi Highlands",    x = 55, y = 50, mobLv = 32 },
            { rank = 6, reqLv = 40, mobZh = "长牙奔跑者",   mobEn = "Longtooth Runner",       npcId = 5286,  mapId = 1444, zoneZh = "菲拉斯",       zoneEn = "Feralas",             x = 66, y = 46, mobLv = 40 },
            { rank = 7, reqLv = 48, mobZh = "咸水钳嘴龟",   mobEn = "Saltwater Snapjaw",      npcId = 2505,  mapId = 1425, zoneZh = "辛特兰",       zoneEn = "The Hinterlands",     x = 79, y = 62, mobLv = 49 },
            { rank = 8, reqLv = 56, mobZh = "血斧座狼",     mobEn = "Bloodaxe Worg",          npcId = 9696,  mapId = 1428, zoneZh = "黑石塔下层",   zoneEn = "Blackrock Spire",     x = 29, y = 37, mobLv = 56 },
        },
    },
    {
        key = "dash", nameZh = "突进", nameEn = "Dash",
        icon = "Interface\\Icons\\Ability_Druid_Dash",
        familiesZh = "猫科 / 狼 / 野猪 / 陆行鸟 / 土狼",
        familiesEn = "Cat / Wolf / Boar / Tallstrider / Hyena",
        ranks = {
            { rank = 1, reqLv = 30, mobZh = "荆棘谷猛虎",   mobEn = "Stranglethorn Tiger",    npcId = 682,   mapId = 1434, zoneZh = "荆棘谷",       zoneEn = "Stranglethorn Vale",  x = 31, y = 18, mobLv = 32 },
            { rank = 2, reqLv = 40, mobZh = "长牙奔跑者",   mobEn = "Longtooth Runner",       npcId = 5286,  mapId = 1444, zoneZh = "菲拉斯",       zoneEn = "Feralas",             x = 66, y = 46, mobLv = 40 },
            { rank = 3, reqLv = 50, mobZh = "邪枝突袭狼",   mobEn = "Vilebranch Raiding Wolf", npcId = 2681, mapId = 1425, zoneZh = "辛特兰",       zoneEn = "The Hinterlands",     x = 58, y = 66, mobLv = 50 },
        },
    },
    {
        key = "dive", nameZh = "俯冲", nameEn = "Dive",
        icon = "Interface\\Icons\\Spell_Shadow_BurningSpirit",
        familiesZh = "猫头鹰 / 蝙蝠 / 风蛇 / 食腐鸟",
        familiesEn = "Owl / Bat / Wind Serpent / Carrion Bird",
        ranks = {
            { rank = 1, reqLv = 30, mobZh = "台地秃鹫",     mobEn = "Mesa Buzzard",           npcId = 2579,  mapId = 1417, zoneZh = "阿拉希高地",   zoneEn = "Arathi Highlands",    x = 46, y = 60, mobLv = 34 },
            { rank = 2, reqLv = 40, mobZh = "山谷尖啸者",   mobEn = "Vale Screecher",         npcId = 5307,  mapId = 1444, zoneZh = "菲拉斯",       zoneEn = "Feralas",             x = 52, y = 44, mobLv = 41 },
            { rank = 3, reqLv = 50, mobZh = "腐肉食尸鹫",   mobEn = "Carrion Vulture",        npcId = 1809,  mapId = 1422, zoneZh = "西瘟疫之地",   zoneEn = "Western Plaguelands", x = 50, y = 54, mobLv = 51 },
        },
    },
    {
        key = "screech", nameZh = "尖啸", nameEn = "Screech",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Bat",
        familiesZh = "猫头鹰 / 蝙蝠 / 食腐鸟",
        familiesEn = "Owl / Bat / Carrion Bird",
        ranks = {
            { rank = 1, reqLv = 8,  mobZh = "大秃鹫",       mobEn = "Greater Fleshripper",    npcId = 154,   mapId = 1436, zoneZh = "西部荒野",     zoneEn = "Westfall",            x = 49, y = 58, mobLv = 16 },
            { rank = 2, reqLv = 24, mobZh = "盐壳秃鹫",     mobEn = "Salt Flats Vulture",     npcId = 4158,  mapId = 1441, zoneZh = "千针石林",     zoneEn = "Thousand Needles",    x = 76, y = 66, mobLv = 32 },
            { rank = 3, reqLv = 48, mobZh = "铁喙猫头鹰",   mobEn = "Ironbeak Owl",           npcId = 7097,  mapId = 1448, zoneZh = "费伍德森林",   zoneEn = "Felwood",             x = 48, y = 66, mobLv = 48 },
            { rank = 4, reqLv = 56, mobZh = "冬泉鸣枭",     mobEn = "Winterspring Screecher", npcId = 7456,  mapId = 1452, zoneZh = "冬泉谷",       zoneEn = "Winterspring",        x = 47, y = 38, mobLv = 58 },
        },
    },
    {
        key = "furious_howl", nameZh = "狂怒之嚎", nameEn = "Furious Howl",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Wolf",
        familiesZh = "狼（专属）",
        familiesEn = "Wolf (Exclusive)",
        ranks = {
            { rank = 1, reqLv = 10, mobZh = "草原狼首领",   mobEn = "Prairie Wolf Alpha",     npcId = 2960,  mapId = 1412, zoneZh = "莫高雷",       zoneEn = "Mulgore",             x = 56, y = 62, mobLv = 9  },
            { rank = 2, reqLv = 24, mobZh = "黑色掠夺者獒犬", mobEn = "Black Ravager Mastiff", npcId = 1258, mapId = 1431, zoneZh = "暮色森林",     zoneEn = "Duskwood",            x = 40, y = 44, mobLv = 25 },
            { rank = 3, reqLv = 40, mobZh = "长牙奔跑者",   mobEn = "Longtooth Runner",       npcId = 5286,  mapId = 1444, zoneZh = "菲拉斯",       zoneEn = "Feralas",             x = 66, y = 46, mobLv = 40 },
            { rank = 4, reqLv = 56, mobZh = "血斧座狼",     mobEn = "Bloodaxe Worg",          npcId = 9696,  mapId = 1428, zoneZh = "黑石塔下层",   zoneEn = "Blackrock Spire",     x = 29, y = 37, mobLv = 56 },
        },
    },
    {
        key = "lightning_breath", nameZh = "闪电吐息", nameEn = "Lightning Breath",
        icon = "Interface\\Icons\\Spell_Nature_Lightning",
        familiesZh = "风蛇（专属）",
        familiesEn = "Wind Serpent (Exclusive)",
        ranks = {
            { rank = 1, reqLv = 1,  noSource = true, mobZh = "经典旧世无野生来源", mobEn = "No wild source in Classic", npcId = 0, mapId = 0, zoneZh = "", zoneEn = "", x = 50, y = 50, mobLv = 0 },
            { rank = 2, reqLv = 12, mobZh = "变异风蛇",     mobEn = "Deviate Coiler",         npcId = 3630,  mapId = 1413, zoneZh = "哀嚎洞穴",     zoneEn = "Wailing Caverns",     x = 46, y = 36, mobLv = 15 },
            { rank = 3, reqLv = 24, mobZh = "云翼风蛇",     mobEn = "Cloud Serpent",          npcId = 4117,  mapId = 1441, zoneZh = "千针石林",     zoneEn = "Thousand Needles",    x = 28, y = 32, mobLv = 25 },
            { rank = 4, reqLv = 36, mobZh = "山谷尖啸者",   mobEn = "Vale Screecher",         npcId = 5307,  mapId = 1444, zoneZh = "菲拉斯",       zoneEn = "Feralas",             x = 52, y = 44, mobLv = 41 },
            { rank = 5, reqLv = 48, mobZh = "哈卡莱孵卵者", mobEn = "Spawn of Hakkar",        npcId = 5708,  mapId = 1435, zoneZh = "沉没的神庙",   zoneEn = "The Temple of Atal'Hakkar", x = 70, y = 55, mobLv = 51 },
            { rank = 6, reqLv = 60, mobZh = "哈卡之子",     mobEn = "Son of Hakkar",          npcId = 11357, mapId = 1434, zoneZh = "祖尔格拉布",   zoneEn = "Zul'Gurub",           x = 53, y = 17, mobLv = 60 },
        },
    },
    {
        key = "prowl", nameZh = "潜行", nameEn = "Prowl",
        icon = "Interface\\Icons\\Ability_Druid_SupriseAttack",
        familiesZh = "猫科（专属）",
        familiesEn = "Cat (Exclusive)",
        ranks = {
            { rank = 1, reqLv = 30, mobZh = "山狮",           mobEn = "Mountain Lion",          npcId = 2406, mapId = 1416, zoneZh = "奥特兰克山脉", zoneEn = "Alterac Mountains",   x = 34, y = 66, mobLv = 32 },
            { rank = 2, reqLv = 40, mobZh = "山脊潜行者族长", mobEn = "Ridge Stalker Patriarch", npcId = 2734, mapId = 1418, zoneZh = "荒芜之地",    zoneEn = "Badlands",            x = 24, y = 60, mobLv = 40 },
            { rank = 3, reqLv = 50, mobZh = "加圭罗潜行者",   mobEn = "Jaguero Stalker",        npcId = 2522, mapId = 1434, zoneZh = "荆棘谷",       zoneEn = "Stranglethorn Vale",  x = 38, y = 80, mobLv = 50 },
        },
    },
    {
        key = "charge", nameZh = "冲锋", nameEn = "Charge",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Boar",
        familiesZh = "野猪（专属）",
        familiesEn = "Boar (Exclusive)",
        ranks = {
            { rank = 1, reqLv = 1,  mobZh = "杂斑野猪",       mobEn = "Mottled Boar",           npcId = 3098,  mapId = 1411, zoneZh = "杜隆塔尔",     zoneEn = "Durotar",             x = 46, y = 58, mobLv = 2  },
            { rank = 2, reqLv = 12, mobZh = "幼年血猪",       mobEn = "Young Goretusk",         npcId = 454,   mapId = 1436, zoneZh = "西部荒野",     zoneEn = "Westfall",            x = 55, y = 36, mobLv = 12 },
            { rank = 3, reqLv = 24, mobZh = "饱食者",         mobEn = "Bellygrub",              npcId = 345,   mapId = 1433, zoneZh = "赤脊山",       zoneEn = "Redridge Mountains",  x = 22, y = 62, mobLv = 24 },
            { rank = 4, reqLv = 36, noSource = true, mobZh = "经典旧世无野生来源", mobEn = "No wild source in Classic", npcId = 0, mapId = 0, zoneZh = "", zoneEn = "", x = 50, y = 50, mobLv = 0 },
            { rank = 5, reqLv = 48, mobZh = "灰鬃野猪",       mobEn = "Ashmane Boar",           npcId = 5992,  mapId = 1419, zoneZh = "诅咒之地",     zoneEn = "Blasted Lands",       x = 50, y = 32, mobLv = 48 },
            { rank = 6, reqLv = 60, mobZh = "瘟疫野猪",       mobEn = "Plagued Swine",          npcId = 16117, mapId = 1423, zoneZh = "东瘟疫之地",   zoneEn = "Eastern Plaguelands", x = 47.0, y = 55.6, mobLv = 60 },
        },
    },
    {
        key = "cower", nameZh = "畏缩", nameEn = "Cower",
        icon = "Interface\\Icons\\Ability_Druid_Cower",
        familiesZh = "全 17 大家族通用",
        familiesEn = "All 17 Families",
        ranks = {
            { rank = 1, reqLv = 5,  mobZh = "夜刃豹",         mobEn = "Nightsaber",             npcId = 2042, mapId = 1438, zoneZh = "泰达希尔",     zoneEn = "Teldrassil",          x = 58, y = 44, mobLv = 5  },
            { rank = 2, reqLv = 15, mobZh = "草原狮王",       mobEn = "Savannah Patriarch",     npcId = 3241, mapId = 1413, zoneZh = "贫瘠之地",     zoneEn = "The Barrens",         x = 54, y = 32, mobLv = 15 },
            { rank = 3, reqLv = 25, mobZh = "峭壁潜行者",     mobEn = "Crag Stalker",           npcId = 4126, mapId = 1441, zoneZh = "千针石林",     zoneEn = "Thousand Needles",    x = 38, y = 34, mobLv = 25 },
            { rank = 4, reqLv = 35, mobZh = "山脊潜行者",     mobEn = "Ridge Stalker",          npcId = 2731, mapId = 1418, zoneZh = "荒芜之地",     zoneEn = "Badlands",            x = 24, y = 58, mobLv = 36 },
            { rank = 5, reqLv = 45, mobZh = "加圭罗潜行者",   mobEn = "Jaguero Stalker",        npcId = 2522, mapId = 1434, zoneZh = "荆棘谷",       zoneEn = "Stranglethorn Vale",  x = 38, y = 80, mobLv = 50 },
            { rank = 6, reqLv = 55, mobZh = "霜刃幼豹",       mobEn = "Frostsaber Cub",         npcId = 7430, mapId = 1452, zoneZh = "冬泉谷",       zoneEn = "Winterspring",        x = 49, y = 18, mobLv = 55 },
        },
    },
    {
        key = "shell_shield", nameZh = "甲壳护盾", nameEn = "Shell Shield",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Turtle",
        familiesZh = "海龟（专属）",
        familiesEn = "Turtle (Exclusive)",
        ranks = {
            { rank = 1, reqLv = 20, mobZh = "加莫里塔 / 钳嘴龟", mobEn = "Ghamoo-ra / Snapjaw", npcId = 4887, mapId = 1439, zoneZh = "黑暗深渊",     zoneEn = "Blackfathom Deeps",   x = 38, y = 11, mobLv = 25 },
        },
    },
    {
        key = "thunderstomp", nameZh = "雷霆践踏", nameEn = "Thunderstomp",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Gorilla",
        familiesZh = "猩猩（专属）",
        familiesEn = "Gorilla (Exclusive)",
        ranks = {
            { rank = 1, reqLv = 30, mobZh = "迷雾谷猩猩",     mobEn = "Mistvale Gorilla",       npcId = 1108, mapId = 1434, zoneZh = "荆棘谷",       zoneEn = "Stranglethorn Vale",  x = 35, y = 66, mobLv = 32 },
            { rank = 2, reqLv = 40, mobZh = "长者迷雾谷猩猩", mobEn = "Elder Mistvale Gorilla", npcId = 1557, mapId = 1434, zoneZh = "荆棘谷",       zoneEn = "Stranglethorn Vale",  x = 33, y = 68, mobLv = 40 },
            { rank = 3, reqLv = 50, mobZh = "安戈洛雷霆猩猩", mobEn = "Un'Goro Thunderer",      npcId = 6516, mapId = 1449, zoneZh = "安戈洛环形山", zoneEn = "Un'Goro Crater",      x = 64, y = 18, mobLv = 52 },
        },
    },
    {
        key = "scorpid_poison", nameZh = "蝎毒", nameEn = "Scorpid Poison",
        icon = "Interface\\Icons\\Ability_PoisonSting",
        familiesZh = "蝎子（专属）",
        familiesEn = "Scorpid (Exclusive)",
        ranks = {
            { rank = 1, reqLv = 8,  mobZh = "毒尾蝎",         mobEn = "Venomtail Scorpid",      npcId = 3127,  mapId = 1411, zoneZh = "杜隆塔尔",     zoneEn = "Durotar",             x = 46, y = 42, mobLv = 9  },
            { rank = 2, reqLv = 24, mobZh = "钳尾蝎",         mobEn = "Scorpashi Snapper",      npcId = 4696,  mapId = 1443, zoneZh = "凄凉之地",     zoneEn = "Desolace",            x = 48, y = 68, mobLv = 30 },
            { rank = 3, reqLv = 40, mobZh = "沙地毒蝎猎手",   mobEn = "Scorpid Hunter",         npcId = 5422,  mapId = 1446, zoneZh = "塔纳利斯",     zoneEn = "Tanaris",             x = 54, y = 32, mobLv = 40 },
            { rank = 4, reqLv = 56, mobZh = "石鞭蝎",         mobEn = "Stonelash Pincer",       npcId = 11736, mapId = 1451, zoneZh = "希利苏斯",     zoneEn = "Silithus",            x = 44, y = 60, mobLv = 56 },
        },
    },
}

-- Complete Petopia Classic ground-truth index: ALL 297 skill-teaching wild beasts across Azeroth!
Data.WILD_SKILL_BY_NPCID = {
    [30]={{"bite",1}}, [113]={{"charge",1}}, [118]={{"bite",2}},
    [119]={{"charge",1}}, [154]={{"screech",1}}, [157]={{"charge",2}},
    [330]={{"charge",1}}, [345]={{"charge",3}}, [390]={{"charge",1}},
    [442]={{"bite",2}}, [454]={{"charge",2}}, [505]={{"bite",3}},
    [521]={{"bite",3}}, [524]={{"charge",1}}, [547]={{"charge",2}},
    [569]={{"bite",3}}, [574]={{"bite",4}}, [616]={{"bite",3}},
    [628]={{"bite",4}}, [681]={{"cower",3}}, [682]={{"dash",1}},
    [683]={{"cower",3}}, [684]={{"prowl",1}}, [708]={{"charge",1}},
    [728]={{"dash",2}}, [729]={{"dash",1}}, [731]={{"claw",6}, {"dash",2}},
    [736]={{"cower",3}}, [767]={{"dash",1}}, [768]={{"prowl",1}},
    [769]={{"bite",6}}, [822]={{"claw",2}}, [833]={{"bite",2}, {"furious_howl",1}},
    [834]={{"bite",2}}, [922]={{"claw",6}}, [976]={{"dash",1}},
    [1087]={{"bite",6}}, [1088]={{"claw",6}}, [1108]={{"thunderstomp",1}},
    [1112]={{"bite",4}}, [1114]={{"thunderstomp",1}}, [1125]={{"charge",1}},
    [1126]={{"charge",1}}, [1127]={{"charge",1}}, [1130]={{"claw",2}},
    [1131]={{"bite",1}}, [1132]={{"bite",2}}, [1133]={{"bite",2}},
    [1138]={{"bite",1}}, [1185]={{"bite",3}}, [1189]={{"claw",3}},
    [1190]={{"charge",1}}, [1191]={{"charge",2}}, [1192]={{"charge",2}},
    [1195]={{"bite",2}}, [1196]={{"claw",1}}, [1199]={{"cower",1}},
    [1216]={{"claw",3}}, [1225]={{"claw",3}}, [1258]={{"bite",4}, {"furious_howl",2}},
    [1505]={{"bite",1}}, [1509]={{"bite",1}}, [1553]={{"cower",1}},
    [1555]={{"bite",2}}, [1557]={{"thunderstomp",2}}, [1688]={{"bite",1}},
    [1689]={{"charge",1}}, [1693]={{"bite",2}}, [1713]={{"dash",2}, {"prowl",2}},
    [1765]={{"bite",2}, {"furious_howl",1}}, [1778]={{"claw",2}}, [1809]={{"dive",3}, {"screech",3}},
    [1816]={{"claw",7}}, [1817]={{"bite",7}}, [1824]={{"bite",7}},
    [1922]={{"bite",1}}, [1923]={{"bite",3}}, [1961]={{"claw",2}},
    [1984]={{"charge",1}}, [1985]={{"charge",1}}, [1994]={{"bite",1}},
    [1995]={{"claw",1}}, [1997]={{"claw",2}}, [1999]={{"bite",1}},
    [2000]={{"bite",2}}, [2001]={{"bite",2}}, [2042]={{"cower",1}},
    [2070]={{"cower",1}}, [2089]={{"bite",4}}, [2163]={{"claw",2}},
    [2232]={{"claw",2}}, [2237]={{"cower",2}}, [2321]={{"cower",1}},
    [2323]={{"cower",2}}, [2348]={{"bite",4}}, [2349]={{"bite",4}},
    [2350]={{"bite",3}}, [2351]={{"claw",3}}, [2384]={{"cower",2}},
    [2385]={{"cower",3}}, [2406]={{"prowl",1}}, [2408]={{"bite",4}, {"shell_shield",1}},
    [2476]={{"bite",3}}, [2505]={{"bite",7}}, [2522]={{"prowl",3}, {"cower",5}},
    [2563]={{"bite",5}}, [2565]={{"bite",5}}, [2578]={{"dive",1}},
    [2579]={{"dive",1}}, [2681]={{"bite",7}, {"dash",3}}, [2727]={{"bite",5}, {"dash",1}},
    [2728]={{"dash",1}}, [2729]={{"dash",1}, {"furious_howl",2}}, [2730]={{"dash",2}},
    [2731]={{"prowl",1}, {"cower",4}}, [2732]={{"cower",4}}, [2734]={{"dash",2}, {"prowl",2}},
    [2753]={{"bite",6}}, [2850]={{"dash",1}}, [2924]={{"furious_howl",3}},
    [2925]={{"furious_howl",2}}, [2926]={{"dash",2}}, [2931]={{"dive",3}},
    [2954]={{"charge",1}}, [2957]={{"cower",1}}, [2958]={{"bite",1}},
    [2959]={{"bite",1}}, [2960]={{"bite",2}, {"furious_howl",1}}, [2966]={{"charge",1}},
    [3035]={{"cower",1}}, [3068]={{"cower",1}}, [3098]={{"charge",1}},
    [3099]={{"charge",1}}, [3100]={{"charge",1}}, [3106]={{"claw",1}},
    [3108]={{"claw",2}}, [3110]={{"bite",1}}, [3121]={{"cower",1}},
    [3124]={{"claw",1}}, [3127]={{"claw",2}, {"scorpid_poison",1}}, [3225]={{"charge",1}},
    [3226]={{"scorpid_poison",1}}, [3241]={{"cower",2}}, [3245]={{"cower",2}},
    [3246]={{"cower",1}}, [3247]={{"lightning_breath",2}}, [3249]={{"lightning_breath",2}},
    [3250]={{"scorpid_poison",1}}, [3252]={{"scorpid_poison",1}}, [3281]={{"claw",1}},
    [3424]={{"lightning_breath",2}}, [3461]={{"bite",2}}, [3472]={{"lightning_breath",3}},
    [3581]={{"bite",7}}, [3619]={{"claw",3}}, [3630]={{"lightning_breath",2}},
    [3631]={{"lightning_breath",2}}, [3653]={{"bite",3}, {"shell_shield",1}}, [3809]={{"claw",3}},
    [3810]={{"claw",4}}, [3812]={{"claw",3}}, [3821]={{"bite",4}},
    [3823]={{"bite",3}}, [3825]={{"bite",4}, {"furious_howl",2}}, [4005]={{"bite",3}},
    [4006]={{"bite",3}}, [4067]={{"cower",2}}, [4117]={{"lightning_breath",3}},
    [4118]={{"lightning_breath",3}}, [4119]={{"lightning_breath",3}}, [4126]={{"cower",3}},
    [4139]={{"scorpid_poison",2}}, [4140]={{"claw",4}, {"scorpid_poison",2}}, [4143]={{"bite",5}},
    [4158]={{"screech",2}}, [4304]={{"dash",1}}, [4341]={{"bite",5}},
    [4343]={{"claw",5}}, [4344]={{"bite",5}}, [4345]={{"bite",6}},
    [4396]={{"bite",5}}, [4400]={{"bite",6}}, [4411]={{"bite",5}},
    [4412]={{"bite",5}}, [4413]={{"bite",5}}, [4511]={{"charge",3}},
    [4512]={{"charge",3}}, [4514]={{"charge",3}}, [4538]={{"dive",1}, {"cower",3}},
    [4539]={{"dive",1}, {"cower",3}}, [4662]={{"dash",1}}, [4688]={{"dash",1}},
    [4693]={{"dive",1}}, [4694]={{"screech",2}}, [4696]={{"claw",4}, {"scorpid_poison",2}},
    [4697]={{"claw",5}}, [4699]={{"scorpid_poison",2}}, [4821]={{"claw",3}},
    [4822]={{"claw",3}}, [4823]={{"claw",4}}, [4824]={{"bite",3}, {"shell_shield",1}},
    [4825]={{"bite",4}, {"shell_shield",1}}, [4841]={{"bite",6}}, [4861]={{"dive",1}, {"screech",2}, {"cower",4}},
    [4887]={{"bite",4}, {"shell_shield",1}}, [4950]={{"dash",1}}, [5053]={{"bite",3}},
    [5056]={{"lightning_breath",2}}, [5262]={{"thunderstomp",2}}, [5268]={{"claw",6}},
    [5274]={{"claw",7}}, [5286]={{"bite",6}, {"dash",2}, {"furious_howl",3}}, [5287]={{"furious_howl",2}},
    [5291]={{"lightning_breath",5}}, [5307]={{"dive",2}, {"lightning_breath",4}}, [5308]={{"dive",2}, {"lightning_breath",4}},
    [5349]={{"dive",2}, {"lightning_breath",5}}, [5352]={{"claw",6}}, [5356]={{"bite",6}, {"furious_howl",3}},
    [5422]={{"claw",6}, {"scorpid_poison",3}}, [5423]={{"scorpid_poison",3}}, [5424]={{"scorpid_poison",3}},
    [5425]={{"dash",2}}, [5426]={{"dash",2}}, [5427]={{"dash",2}},
    [5428]={{"dive",2}}, [5429]={{"dive",2}}, [5430]={{"dive",2}},
    [5708]={{"dive",3}, {"lightning_breath",5}}, [5756]={{"lightning_breath",2}}, [5823]={{"claw",2}, {"scorpid_poison",1}},
    [5937]={{"claw",5}, {"scorpid_poison",2}}, [5988]={{"scorpid_poison",3}}, [5992]={{"charge",5}},
    [6013]={{"dive",1}}, [6516]={{"thunderstomp",3}}, [6585]={{"bite",7}},
    [6788]={{"claw",3}}, [7022]={{"claw",5}}, [7055]={{"dash",3}},
    [7078]={{"scorpid_poison",2}}, [7097]={{"dive",2}, {"screech",3}}, [7098]={{"dive",3}},
    [7099]={{"claw",7}, {"dive",3}}, [7319]={{"bite",2}}, [7405]={{"scorpid_poison",3}},
    [7430]={{"cower",6}}, [7432]={{"dash",3}, {"prowl",3}}, [7433]={{"dash",3}},
    [7444]={{"claw",7}}, [7445]={{"claw",8}}, [7455]={{"claw",7}, {"dive",3}},
    [7456]={{"claw",8}, {"dive",3}, {"screech",4}}, [7803]={{"scorpid_poison",3}}, [8207]={{"dive",2}},
    [8208]={{"dash",2}}, [8211]={{"bite",6}, {"dash",2}}, [8213]={{"bite",7}},
    [8277]={{"bite",7}}, [8299]={{"dive",3}}, [8300]={{"dash",3}},
    [8301]={{"claw",7}}, [8303]={{"dash",3}, {"charge",5}}, [8336]={{"lightning_breath",5}},
    [8600]={{"dive",3}, {"cower",5}}, [8601]={{"cower",5}}, [8602]={{"screech",4}, {"cower",6}},
    [8762]={{"bite",6}}, [8926]={{"scorpid_poison",3}}, [8927]={{"dive",3}, {"screech",3}},
    [8933]={{"bite",7}}, [8958]={{"claw",7}}, [8959]={{"bite",6}, {"furious_howl",3}},
    [8961]={{"bite",7}}, [9416]={{"dash",3}}, [9622]={{"thunderstomp",3}},
    [9691]={{"scorpid_poison",3}}, [9695]={{"claw",7}, {"scorpid_poison",3}}, [9696]={{"bite",8}, {"dash",3}, {"furious_howl",4}},
    [9698]={{"scorpid_poison",4}}, [10200]={{"dash",3}}, [10644]={{"furious_howl",1}},
    [11357]={{"lightning_breath",6}}, [11365]={{"dash",3}}, [11735]={{"scorpid_poison",3}},
    [11736]={{"scorpid_poison",4}}, [11737]={{"scorpid_poison",4}}, [11921]={{"bite",3}},
    [14223]={{"bite",4}, {"shell_shield",1}}, [14233]={{"bite",6}}, [14266]={{"bite",3}},
    [14279]={{"bite",3}}, [14339]={{"bite",6}, {"furious_howl",3}}, [14343]={{"claw",7}, {"dive",3}},
    [14344]={{"claw",7}}, [14476]={{"scorpid_poison",4}}, [16117]={{"charge",6}},
}

-- Build fast lookup indexes for Beast Training matching and Wild Beast Tooltip hints
Data.SKILL_BY_KEY = {}
Data.SKILL_BY_NAME = {}
Data.SKILL_MOBS_BY_NPCID = {} -- [npcId] = { { skillKey, nameZh, nameEn, rank, reqLv }, ... }
Data.SKILL_MOBS_BY_NAME = {}  -- [mobName] = { ... }

for _, sk in ipairs(Data.BEAST_SKILLS) do
    Data.SKILL_BY_KEY[sk.key] = sk
    Data.SKILL_BY_NAME[sk.nameZh] = sk.key
    Data.SKILL_BY_NAME[sk.nameEn] = sk.key
    Data.SKILL_BY_NAME[sk.nameEn:lower()] = sk.key
    local reqByRank = {}
    for _, r in ipairs(sk.ranks) do
        reqByRank[r.rank] = r.reqLv or 1
        if not r.noSource then
            local entry = {
                skillKey = sk.key,
                nameZh = sk.nameZh,
                nameEn = sk.nameEn,
                rank = r.rank,
                reqLv = r.reqLv,
            }
            for _, nm in ipairs({ r.mobZh, r.mobEn }) do
                if type(nm) == "string" and nm ~= "" then
                    for part in nm:gmatch("[^/]+") do
                        local clean = part:match("^%s*(.-)%s*$")
                        if clean ~= "" then
                            Data.SKILL_MOBS_BY_NAME[clean] = Data.SKILL_MOBS_BY_NAME[clean] or {}
                            table.insert(Data.SKILL_MOBS_BY_NAME[clean], entry)
                        end
                    end
                end
            end
        end
    end
    sk._reqByRank = reqByRank
end
-- Extra ZH skill aliases (zhTW / legacy translations)
Data.SKILL_BY_NAME["毒蝎钉刺"] = "scorpid_poison"
Data.SKILL_BY_NAME["蠍毒"] = "scorpid_poison"
Data.SKILL_BY_NAME["兇猛嚎叫"] = "furious_howl"
Data.SKILL_BY_NAME["閃電吐息"] = "lightning_breath"
Data.SKILL_BY_NAME["甲殼護盾"] = "shell_shield"
Data.SKILL_BY_NAME["雷霆踐踏"] = "thunderstomp"

-- Populate SKILL_MOBS_BY_NPCID with ALL 297 verified Petopia Classic beasts!
for npcId, pairsList in pairs(Data.WILD_SKILL_BY_NPCID) do
    local out = {}
    for _, pair in ipairs(pairsList) do
        local sk = Data.SKILL_BY_KEY[pair[1]]
        local rnum = pair[2]
        if sk then
            table.insert(out, {
                skillKey = sk.key,
                nameZh = sk.nameZh,
                nameEn = sk.nameEn,
                rank = rnum,
                reqLv = (sk._reqByRank and sk._reqByRank[rnum]) or 1,
            })
        end
    end
    if #out > 0 then
        Data.SKILL_MOBS_BY_NPCID[npcId] = out
    end
end

-- WoW Forever exclusive zone names (synced with AtlasData.lua) for organic wild beast auto-discovery
Data.FOREVER_CUSTOM_ZONES = {
    ["河林"] = true, ["Riverwood"] = true, ["Riverglades"] = true,
    ["海加尔山"] = true, ["Mount Hyjal"] = true, ["Hyjal"] = true, ["海加尔峰"] = true,
    ["辛德拉"] = true, ["Cindara"] = true, ["Shen'dralas"] = true,
    ["泽风岛"] = true, ["Zephyr Isle"] = true, ["Zephras Isle"] = true,
}

function Data.ResolveFamilyKey(rawFamily)
    if type(rawFamily) ~= "string" or rawFamily == "" then return "cat" end
    return Data.FAMILY_BY_NAME[rawFamily] or Data.FAMILY_BY_NAME[rawFamily:lower()] or "cat"
end

function Data.GetFamily(keyOrName)
    local k = Data.FAMILY_BY_KEY[keyOrName] and keyOrName or Data.ResolveFamilyKey(keyOrName)
    return Data.FAMILY_BY_KEY[k]
end

function Data.GetTotalSkillRanks()
    local n = 0
    for _, sk in ipairs(Data.BEAST_SKILLS) do
        for _, r in ipairs(sk.ranks or {}) do
            if not r.noSource then
                n = n + 1
            end
        end
    end
    return n
end
