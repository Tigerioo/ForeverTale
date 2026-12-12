-- ForeverTale: 66 Wax-Seal Catalog Definitions (Extracted from Systems/Stamps.lua)
-- Pure declarative definitions + lightweight eval lambdas using Stamps._H helpers.
-- Loaded immediately after Systems\Stamps.lua via ForeverTale.toc.

local _, AC = ...
local Stamps = AC.Stamps
if not Stamps or not Stamps._H then return end

local H = Stamps._H
local BestHeirloomQualifyingTier = H.BestHeirloomQualifyingTier
local ComputeWildernessHermit = H.ComputeWildernessHermit
local CountCustomNotes = H.CountCustomNotes
local CountForeverZonesVisited = H.CountForeverZonesVisited
local CountLiveSnapshots = H.CountLiveSnapshots
local CountLocalDungeonRuns = H.CountLocalDungeonRuns
local CountReputationsAtLeast = H.CountReputationsAtLeast
local FindOfficialMoneyCopper = H.FindOfficialMoneyCopper
local FindOfficialStat = H.FindOfficialStat
local MaxSingleExpenseCopper = H.MaxSingleExpenseCopper
local SumCapitalSeconds = H.SumCapitalSeconds
local SumGoldCategory = H.SumGoldCategory
local SumOfficialStatIDs = H.SumOfficialStatIDs

local CATALOG = {
    -- ========================================================================
    -- 主题一：生活趣味 · 艾泽百态（18 条 · 重调曲线，拒绝"1次白给"）
    -- ========================================================================
    {
        id = "drown_duck", series = "水下历险", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Spell_Frost_SummonWaterElemental",
        unit = "次溺水", sourceDesc = "暴雪官方统计 #112（溺水死亡次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 112, { "溺水", "drowning", "drowned" }, ctx) end,
        tiers = {
            { target = 3,   rank = 1, name = "呛水萌新",     tagline = "连喝三口艾泽拉斯湖水仍不长记性" },
            { target = 8,   rank = 2, name = "旱鸭子",       tagline = "游泳课正式挂科认证" },
            { target = 20,  rank = 3, name = "憋气挑战者",   tagline = "总以为还能再多潜三秒" },
            { target = 50,  rank = 4, name = "深海沉石",     tagline = "穿着板甲下水的狠人" },
            { target = 120, rank = 5, name = "鱼人荣誉市民", tagline = "海底墓地常驻原住民" },
        },
    },
    {
        id = "gravity_fan", series = "重力实验", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Spell_Magic_FeatherFall",
        unit = "次摔死", sourceDesc = "暴雪官方统计 #114（坠落死亡次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 114, { "摔", "跌落", "坠落", "falling", "fall" }, ctx) end,
        tiers = {
            { target = 3,   rank = 1, name = "脚滑行者",     tagline = "总爱贴着悬崖边缘走捷径" },
            { target = 10,  rank = 2, name = "地心引力粉",   tagline = "与大地保持高频亲密接触" },
            { target = 30,  rank = 3, name = "悬崖跳水家",   tagline = "千针石林电梯常客" },
            { target = 80,  rank = 4, name = "自由落体宗师", tagline = "每次抄近道都用脸刹车" },
            { target = 200, rank = 5, name = "牛顿代言人",   tagline = "用生命反复验证艾泽拉斯重力" },
        },
    },
    {
        id = "hogger_victim", series = "闪金噩梦", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_MonsterClaw_03",
        unit = "次败于霍格", sourceDesc = "暴雪官方统计 #594（死于霍格次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 594, { "霍格", "hogger" }, ctx) end,
        tiers = {
            { target = 2,  rank = 1, name = "初识豺狼王",   tagline = "艾尔文森林两堂沉重社会课" },
            { target = 5,  rank = 3, name = "霍格老熟人",   tagline = "打不过就叫上全村人来" },
            { target = 15, rank = 5, name = "豺狼王赞助商", tagline = "以身饲虎的闪金镇传奇" },
        },
    },
    {
        id = "fatigue_swimmer", series = "无尽之海", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Spell_Shadow_DemonBreath",
        unit = "次疲劳亡", sourceDesc = "暴雪官方统计 #113（疲劳死亡次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 113, { "疲劳", "fatigue" }, ctx) end,
        tiers = {
            { target = 2,  rank = 1, name = "越界泳者",   tagline = "好奇心带你一次次游出地图" },
            { target = 6,  rank = 3, name = "大洋漂流者", tagline = "非要亲眼看看世界尽头" },
            { target = 18, rank = 5, name = "迷雾航海家", tagline = "用疲劳条丈量无尽之海" },
        },
    },
    {
        id = "roasted_hero", series = "烈火淬炼", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Spell_Fire_LavaSpawn",
        unit = "次火/岩浆亡", sourceDesc = "暴雪官方统计 #115（火焰与岩浆死亡次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 115, { "熔岩", "岩浆", "火焰", "灼烧", "lava", "fire" }, ctx) end,
        tiers = {
            { target = 3,  rank = 1, name = "初尝烈焰",     tagline = "替队友试探了好几次岩浆温度" },
            { target = 10, rank = 2, name = "铁板烧体验官", tagline = "站在火里输出就是高" },
            { target = 30, rank = 3, name = "黑石山烤肉王", tagline = "熔火之心自带孜然香气" },
            { target = 80, rank = 5, name = "炎魔试菜员",   tagline = "拉格纳罗斯看了都直呼内行" },
        },
    },
    {
        id = "graveyard_vip", series = "灵魂旅人", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Spell_Holy_Resurrection",
        unit = "次阵亡", sourceDesc = "暴雪官方统计 #60（累计死亡总次数）",
        eval = function(db, ctx)
            local off = FindOfficialStat(db, 60, { "死亡总次数", "total deaths" }, ctx)
            local loc = (db and db.summary and db.summary.totalDeaths) or 0
            return math.max(off, loc)
        end,
        tiers = {
            { target = 25,   rank = 1, name = "灵魂初离体", tagline = "习惯了黑白色的灵魂世界" },
            { target = 100,  rank = 2, name = "墓地熟面孔", tagline = "双大陆跑尸路线烂熟于心" },
            { target = 300,  rank = 3, name = "天使老朋友", tagline = "灵魂医者早已记住你名字" },
            { target = 800,  rank = 4, name = "跑尸马拉松", tagline = "倒下是为了更猛地站起" },
            { target = 2000, rank = 5, name = "不灭英灵",   tagline = "两千死犹战的艾泽铁血老兵" },
        },
    },
    {
        id = "field_medic", series = "战地急救", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Bandage_12",
        unit = "次绷带", sourceDesc = "暴雪官方统计 #344（使用绷带次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 344, { "绷带", "bandage" }, ctx) end,
        tiers = {
            { target = 40,   rank = 1, name = "急救学徒",     tagline = "打完怪顺手缠上一卷亚麻" },
            { target = 150,  rank = 2, name = "战地华佗",     tagline = "没有治疗也能靠自己续命" },
            { target = 450,  rank = 3, name = "绷带批发商",   tagline = "背包里永远留着一组丝绸" },
            { target = 1200, rank = 4, name = "木乃伊大师",   tagline = "浑身缠满符文布的狠角色" },
            { target = 3000, rank = 5, name = "艾泽白衣圣手", tagline = "一卷绷带救回半个团本" },
        },
    },
    {
        id = "hearth_addict", series = "旅店归途", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Rune_01",
        unit = "次炉石", sourceDesc = "暴雪官方统计 #353（使用炉石次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 353, { "炉石", "hearthstone" }, ctx) end,
        tiers = {
            { target = 25,   rank = 1, name = "归心似箭",   tagline = "冒险再远也记得回家歇脚" },
            { target = 100,  rank = 2, name = "炉石成瘾",   tagline = "冷却一好就忍不住搓回城" },
            { target = 280,  rank = 3, name = "旅店亲儿子", tagline = "炉边位置永远为你留着" },
            { target = 700,  rank = 4, name = "传送门常客", tagline = "半小时一趟的铁杆老主顾" },
            { target = 1800, rank = 5, name = "时空归乡客", tagline = "这块石头已被你盘出包浆" },
        },
    },
    {
        id = "foodie_feast", series = "舌尖艾泽", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Food_14",
        unit = "次进食", sourceDesc = "暴雪官方统计 #347（食用食物次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 347, { "进食", "食物", "food", "eaten" }, ctx) end,
        tiers = {
            { target = 60,   rank = 1, name = "路边野餐客",   tagline = "打完架先啃口烤野猪肉" },
            { target = 220,  rank = 2, name = "寻味行者",     tagline = "走遍南北品尝各地风味" },
            { target = 650,  rank = 3, name = "艾泽大胃王",   tagline = "行囊里一半空间都装着干粮" },
            { target = 1800, rank = 4, name = "铁炉堡食神",   tagline = "连矮人厨师都赞不绝口" },
            { target = 5000, rank = 5, name = "满汉全席宗师", tagline = "吃遍艾泽拉斯山珍海味" },
        },
    },
    {
        id = "tavern_drinker", series = "琼浆玉液", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Drink_07",
        unit = "次饮水", sourceDesc = "暴雪官方统计 #346（饮用饮料次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 346, { "饮水", "饮料", "drink", "beverages" }, ctx) end,
        tiers = {
            { target = 60,   rank = 1, name = "清泉解渴客",   tagline = "空蓝坐地板是老玩家日常" },
            { target = 220,  rank = 2, name = "干杯不醉",     tagline = "蓝条不够，晨露泉水来凑" },
            { target = 650,  rank = 3, name = "水壶终结者",   tagline = "喝水的功夫比打怪还长" },
            { target = 1800, rank = 4, name = "法师老主顾",   tagline = "进本先喊一声：老板来组水" },
            { target = 5000, rank = 5, name = "饮尽永恒之井", tagline = "全艾泽拉斯的水源为你倾倒" },
        },
    },
    {
        id = "potion_chugger", series = "炼金狂饮", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Potion_54",
        unit = "瓶药水", sourceDesc = "暴雪官方统计 #345 + #923（药水与药剂消耗）",
        eval = function(db, ctx)
            local byId = SumOfficialStatIDs(db, { 345, 923 }, ctx)
            local byKw = FindOfficialStat(db, nil, { "治疗药水", "药剂", "potion", "elixir" }, ctx)
            return math.max(byId, byKw)
        end,
        tiers = {
            { target = 25,   rank = 1, name = "应急小瓶",     tagline = "关键时刻一口红蓝救大命" },
            { target = 100,  rank = 2, name = "吨吨吨药罐子", tagline = "炼金师最爱的稳定大客户" },
            { target = 320,  rank = 3, name = "合剂重度户",   tagline = "不开药剂绝不进首领房" },
            { target = 900,  rank = 4, name = "药池泡澡人",   tagline = "血管里流淌着猫鼬与泰坦" },
            { target = 2500, rank = 5, name = "炼金活体样本", tagline = "喝过的药水能装满半条运河" },
        },
    },
    {
        id = "wild_camper", series = "篝火露营", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Spell_Fire_Fire",
        unit = "次露营", sourceDesc = "暴雪官方统计 #64222（野外露营次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 64222, { "露营", "篝火", "campfire", "cooking fire" }, ctx) end,
        tiers = {
            { target = 10,  rank = 1, name = "荒野初宿",     tagline = "在荒野点起一簇簇温暖篝火" },
            { target = 40,  rank = 2, name = "荒野露营家",   tagline = "四海为家，随处皆是营地" },
            { target = 120, rank = 3, name = "星空守夜人",   tagline = "听着林风与柴火声入眠" },
            { target = 320, rank = 4, name = "篝火传道者",   tagline = "走到哪都能搭起温馨聚会点" },
            { target = 800, rank = 5, name = "艾泽荒野贝爷", tagline = "真正的野外生存传奇大师" },
        },
    },
    {
        id = "critter_bane", series = "萌物天敌", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Wolf",
        unit = "只小动物", sourceDesc = "暴雪官方统计 #108（击杀小动物数量）",
        eval = function(db, ctx) return FindOfficialStat(db, 108, { "小动物", "critter" }, ctx) end,
        tiers = {
            { target = 40,   rank = 1, name = "误伤路人",     tagline = "发誓那些兔子都是自己撞上来的" },
            { target = 150,  rank = 2, name = "小动物克星",   tagline = "路过的松鼠纷纷连夜搬家" },
            { target = 500,  rank = 3, name = "草原清道夫",   tagline = "暴风城的老鼠见你绕道走" },
            { target = 1500, rank = 4, name = "生态毁灭者",   tagline = "顺劈斩之下无一只无辜生灵" },
            { target = 4000, rank = 5, name = "德鲁伊通缉犯", tagline = "塞纳里奥议会已对你发出警告" },
        },
    },
    {
        id = "quest_dropper", series = "潇洒断舍离", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Scroll_02",
        unit = "个放弃任务", sourceDesc = "暴雪官方统计 #94（放弃任务数量）",
        eval = function(db, ctx) return FindOfficialStat(db, 94, { "放弃的任务", "abandoned" }, ctx) end,
        tiers = {
            { target = 10,  rank = 1, name = "偶尔偷懒",     tagline = "太远的任务果断留给有缘人" },
            { target = 30,  rank = 2, name = "优雅放弃大师", tagline = "护送任务谁爱做谁做" },
            { target = 80,  rank = 3, name = "任务筛选专家", tagline = "只做性价比最高的精选任务" },
            { target = 200, rank = 5, name = "断舍离宗师",   tagline = "任务栏永远保持清爽整洁" },
        },
    },
    {
        id = "emote_socialite", series = "社交达人", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Bell_01",
        unit = "次表情互动", sourceDesc = "暴雪官方统计（拥抱/大笑/欢呼/挥手汇总）",
        eval = function(db, ctx)
            local byId = SumOfficialStatIDs(db, { 1042, 1066, 1045, 1065, 1047, 1067 }, ctx)
            local byKw = FindOfficialStat(db, nil, { "拥抱", "大笑", "欢呼", "挥手", "hug", "laugh", "cheer", "wave" }, ctx)
            return math.max(byId, byKw)
        end,
        tiers = {
            { target = 30,   rank = 1, name = "礼貌行者",     tagline = "擦肩而过总不忘挥手致意" },
            { target = 120,  rank = 2, name = "酒馆气氛组",   tagline = "欢呼、大笑与拥抱样样精通" },
            { target = 400,  rank = 3, name = "艾泽社交悍匪", tagline = "走到哪都能和路人打成一片" },
            { target = 1200, rank = 4, name = "狂欢领舞者",   tagline = "主城广场最靓的互动风景线" },
            { target = 3000, rank = 5, name = "艾泽魅力之星", tagline = "用温暖表情点亮整片大陆" },
        },
    },
    {
        id = "angler_zen", series = "垂钓闲情", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Trade_Fishing",
        unit = "条鱼获", sourceDesc = "暴雪官方统计 #1518（钓鱼捕获数量）",
        eval = function(db, ctx) return FindOfficialStat(db, 1518, { "钓鱼", "捕获的鱼", "fish caught", "fishing" }, ctx) end,
        tiers = {
            { target = 50,   rank = 1, name = "甩竿新人",     tagline = "安静看着浮标轻点水面" },
            { target = 200,  rank = 2, name = "艾泽钓鱼佬",   tagline = "打本哪有湖边垂钓香" },
            { target = 600,  rank = 3, name = "藏宝海湾常客", tagline = "每一片水域都留过你的鱼线" },
            { target = 1800, rank = 4, name = "荆棘谷钓王",   tagline = "海鲜大餐全靠自己一竿钓起" },
            { target = 5000, rank = 5, name = "纳特帕格传人", tagline = "传说连鱼群都会主动咬钩" },
        },
    },
    {
        id = "dust_breaker", series = "奥术拆解", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\INV_Enchant_Disenchant",
        unit = "件分解", sourceDesc = "暴雪官方统计 #181（附魔分解件数）",
        eval = function(db, ctx) return FindOfficialStat(db, 181, { "分解", "disenchant" }, ctx) end,
        tiers = {
            { target = 30,   rank = 1, name = "拆解学徒",     tagline = "熟练把绿装化作奇异之尘" },
            { target = 120,  rank = 2, name = "拆迁办主任",   tagline = "万物皆可化作附魔材料" },
            { target = 400,  rank = 3, name = "装备粉碎机",   tagline = "刷本蓝装全进你的附魔袋" },
            { target = 1200, rank = 4, name = "魔光提炼师",   tagline = "分解出的精华堆成一座小山" },
            { target = 3500, rank = 5, name = "万物归尘宗师", tagline = "手一挥，紫装也能瞬间化尘" },
        },
    },
    {
        id = "summon_taxi", series = "虚空专车", theme = "fun", cat = "趣味", kind = "standard",
        icon = "Interface\\Icons\\Spell_Shadow_Twilight",
        unit = "次被召唤", sourceDesc = "暴雪官方统计 #2277（被术士召唤次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 2277, { "被召唤", "summon" }, ctx) end,
        tiers = {
            { target = 5,   rank = 1, name = "初乘传送门",   tagline = "感谢术士大哥的灵魂碎片" },
            { target = 18,  rank = 2, name = "拉人专车 VIP", tagline = "跑本是什么？123 求拉门！" },
            { target = 50,  rank = 3, name = "术士御用乘客", tagline = "全团最省鞋底的尊贵成员" },
            { target = 150, rank = 5, name = "虚空头等舱",   tagline = "双脚从不沾副本门口的土" },
        },
    },

    -- ========================================================================
    -- 主题二：山河行旅 · 探索藏品（9 条）
    -- ========================================================================
    {
        id = "mount_rider", series = "座驾图鉴", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\Ability_Mount_WhiteTiger",
        unit = "匹坐骑", sourceDesc = "暴雪官方坐骑藏品库（已收藏数量）",
        eval = function(db)
            local m = db and db.serverProfile and db.serverProfile.collections and db.serverProfile.collections.mounts
            return (m and m.collected) or 0
        end,
        tiers = {
            { target = 1,  rank = 1, name = "初试鞍马",   tagline = "告别铁脚板，拥有人生第一匹座驾" },
            { target = 8,  rank = 2, name = "轻骑游侠",   tagline = "数匹爱驹轮换出街，回头率渐涨" },
            { target = 20, rank = 3, name = "策马奔腾",   tagline = "马厩渐满，南北双陆处处留蹄声" },
            { target = 40, rank = 4, name = "皇家御马官", tagline = "陆行珍奇尽入囊中，威仪赫赫" },
            { target = 65, rank = 5, name = "万骥之主",   tagline = "百骑朝宗，艾泽拉斯座驾活体图鉴" },
        },
    },
    {
        id = "pet_tamer", series = "萌宠同行", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\INV_Box_PetCarrier_01",
        unit = "只战宠", sourceDesc = "暴雪官方小宠物藏品库（已收藏数量）",
        eval = function(db)
            local p = db and db.serverProfile and db.serverProfile.collections and db.serverProfile.collections.pets
            return (p and p.collected) or 0
        end,
        tiers = {
            { target = 3,  rank = 1, name = "初集萌伴",     tagline = "漫长旅途有了数只贴身小跟班" },
            { target = 10, rank = 2, name = "萌宠铲屎官",   tagline = "走到哪身后都跟着欢快小脚印" },
            { target = 25, rank = 3, name = "暖心驯兽师",   tagline = "奇珍异兽皆愿随你周游世界" },
            { target = 50, rank = 4, name = "艾泽动物园长", tagline = "飞禽走兽龙宝宝一应俱全" },
            { target = 85, rank = 5, name = "万灵挚友",     tagline = "全艾泽拉斯小生灵的共同挚爱" },
        },
    },
    {
        id = "sky_flyer", series = "云端航旅", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\Ability_Mount_Gryphon_01",
        unit = "次航行", sourceDesc = "暴雪官方统计 #349（乘坐飞行路线）与本地航旅记录",
        eval = function(db, ctx)
            local off = FindOfficialStat(db, 349, { "飞行路线", "flight paths" }, ctx)
            local loc = (db and db.summary and db.summary.totalFlights) or 0
            return math.max(off, loc)
        end,
        tiers = {
            { target = 30,   rank = 1, name = "初乘狮鹫",     tagline = "频频展翼俯瞰艾泽拉斯壮丽山河" },
            { target = 100,  rank = 2, name = "云端常客",     tagline = "鸟点管理员见你直接免排队" },
            { target = 280,  rank = 3, name = "苍穹金卡会员", tagline = "双大陆航线闭着眼都能背出来" },
            { target = 700,  rank = 4, name = "御风使者",     tagline = "一半的冒险时光都在云端度过" },
            { target = 1800, rank = 5, name = "艾泽航空元老", tagline = "狮鹫与双足飞龙的终身荣誉机长" },
        },
    },
    {
        id = "quest_maniac", series = "使命必达", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Note_01",
        unit = "项任务", sourceDesc = "暴雪官方完成任务总数与本地任务账本",
        eval = function(_, ctx) return ctx.quests or 0 end,
        tiers = {
            { target = 120,  rank = 1, name = "助人为乐",   tagline = "跨越多张地图排忧解难" },
            { target = 350,  rank = 2, name = "旅途多面手", tagline = "南北营地到处传颂你的名号" },
            { target = 750,  rank = 3, name = "任务洁癖",   tagline = "视野所及不留一个黄色感叹号" },
            { target = 1300, rank = 4, name = "艾泽大忙人", tagline = "半个大陆的危机都由你化解" },
            { target = 2000, rank = 5, name = "博学者传奇", tagline = "亲历艾泽拉斯每一段史诗故事" },
        },
    },
    {
        id = "explorer_pioneer", series = "双陆勘探", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Map_01",
        unit = "张制霸地图", sourceDesc = "暴雪官方 43 张双大陆探索成就进度",
        eval = function(_, ctx) return ctx.zoneExploreDone or 0 end,
        tiers = {
            { target = 3,  rank = 1, name = "初绘舆图",     tagline = "亲脚点亮三张完整区域地图" },
            { target = 10, rank = 2, name = "踏遍山河",     tagline = "地图迷雾在你脚下节节消散" },
            { target = 20, rank = 3, name = "勘探先锋",     tagline = "半壁险峰荒漠印下你的足迹" },
            { target = 33, rank = 4, name = "制图大师",     tagline = "几乎踏遍东西双陆的每个角落" },
            { target = 43, rank = 5, name = "艾泽全图制霸", tagline = "双大陆 43 域无一寸未至之地！" },
        },
    },
    {
        id = "forever_pioneer", series = "无限新境", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\Spell_Arcane_PortalStormWind",
        unit = "张无限新图", sourceDesc = "ForeverTale 无限服 4 大专属新图足迹记录",
        eval = function(db, ctx) return CountForeverZonesVisited(db, ctx) end,
        tiers = {
            { target = 1, rank = 1, name = "新境初探",     tagline = "迈出踏入无限服专属疆域第一步" },
            { target = 2, rank = 2, name = "秘境漫游者",   tagline = "穿梭于经典之外的全新传奇之地" },
            { target = 3, rank = 3, name = "无限开拓者",   tagline = "几乎领略所有无限服原创风貌" },
            { target = 4, rank = 5, name = "无限全境先驱", tagline = "河林、海加尔、辛德拉、泽风全踏破！" },
        },
    },
    {
        id = "time_traveler", series = "时光印记", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
        unit = "级快照", sourceDesc = "时光试衣镜已实拍等级装备快照数",
        eval = function(db) return CountLiveSnapshots(db) end,
        tiers = {
            { target = 5,  rank = 1, name = "初留剪影",     tagline = "用时光试衣镜定格最初的成长" },
            { target = 15, rank = 2, name = "时光摄影师",   tagline = "一路换装成长均有影像可循" },
            { target = 30, rank = 3, name = "编年档案员",   tagline = "翻开相册就是半部青春冒险史" },
            { target = 48, rank = 4, name = "变装收藏家",   tagline = "从绿装新手到紫装战神的蜕变" },
            { target = 60, rank = 5, name = "满级全卷宗师", tagline = "完整封存 1->60 级每一级容颜！" },
        },
    },
    {
        id = "chronicler_pen", series = "旅途笔墨", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\INV_Feather_07",
        unit = "条随笔", sourceDesc = "ForeverTale 个人手账随笔记录数",
        eval = function(db) return CountCustomNotes(db) end,
        tiers = {
            { target = 3,   rank = 1, name = "落笔初章",   tagline = "开始在手账中记录沿途见闻" },
            { target = 12,  rank = 2, name = "旅途随笔客", tagline = "把奇遇与心情悄悄记进本子" },
            { target = 30,  rank = 3, name = "游记作家",   tagline = "字里行间皆是鲜活的冒险回忆" },
            { target = 75,  rank = 4, name = "编年史书吏", tagline = "你的手账已成为一部厚重长卷" },
            { target = 180, rank = 5, name = "传世说书人", tagline = "百余篇随笔铸就独一无二的魔兽人生" },
        },
    },
    {
        id = "capital_citizen", series = "主城情怀", theme = "journey", cat = "旅途", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Key_14",
        unit = "小时驻城", sourceDesc = "ForeverTale 主城驻足时长累计",
        eval = function(db, ctx) return math.floor(SumCapitalSeconds(db, ctx) / 3600) end,
        tiers = {
            { target = 8,   rank = 1, name = "进城赶集",     tagline = "学技能、逛拍卖、感受主城烟火" },
            { target = 30,  rank = 2, name = "主城老居民",   tagline = "银行门口与邮箱旁的常驻嘉宾" },
            { target = 90,  rank = 3, name = "广场守望者",   tagline = "看着一批批冒险者来来往往" },
            { target = 240, rank = 4, name = "城邦元老",     tagline = "主城每一块石板都熟悉你的脚步" },
            { target = 600, rank = 5, name = "永恒发呆之王", tagline = "在主城挂机也是一种修行艺术" },
        },
    },

    -- ========================================================================
    -- 主题三：沙场荣耀 · 试炼成长（8 条 · craft_master 升级为多维复合宗师！）
    -- ========================================================================
    {
        id = "level_legend", series = "成长加冕", theme = "glory", cat = "荣耀", kind = "standard",
        icon = "Interface\\Icons\\INV_Crown_01",
        unit = "级", sourceDesc = "角色当前最高等级",
        eval = function(_, ctx) return ctx.level or 1 end,
        tiers = {
            { target = 20, rank = 1, name = "初露头角", tagline = "历经新手试炼，真正闯荡经典副本" },
            { target = 35, rank = 2, name = "百战精锐", tagline = "天赋成型，纵横血色与南北战区" },
            { target = 45, rank = 3, name = "铁马纵横", tagline = "策马奔腾，迈入中后阶巅峰征程" },
            { target = 55, rank = 4, name = "艾泽老兵", tagline = "历经南北洗礼，满级近在咫尺" },
            { target = 60, rank = 5, name = "六十加冕", tagline = "满级并非终点，史诗才刚刚启幕" },
        },
    },
    {
        id = "mob_slayer", series = "百战斩妖", theme = "glory", cat = "荣耀", kind = "standard",
        icon = "Interface\\Icons\\Ability_Warrior_Cleave",
        unit = "次击杀", sourceDesc = "暴雪官方统计 #107（击杀怪物总数）",
        eval = function(db, ctx)
            local off = FindOfficialStat(db, 107, { "杀死怪物总数", "消灭怪物数量", "total kills" }, ctx)
            local loc = (db and db.summary and db.summary.totalKills) or 0
            return math.max(off, loc)
        end,
        tiers = {
            { target = 500,    rank = 1, name = "初试锋芒",   tagline = "手中兵器染遍荒野敌酋之血" },
            { target = 2500,   rank = 2, name = "千斩修罗",   tagline = "手起刀落，扫平一路宵小" },
            { target = 10000,  rank = 3, name = "万斩割草机", tagline = "所过之处如秋风扫落叶" },
            { target = 35000,  rank = 4, name = "战场收割者", tagline = "魔物闻你名号便已望风而逃" },
            { target = 100000, rank = 5, name = "十万敌斩神", tagline = "十万斩获铸就艾泽拉斯杀神威名" },
        },
    },
    {
        id = "boss_hunter", series = "首领克星", theme = "glory", cat = "荣耀", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
        unit = "位经典首领", sourceDesc = "暴雪官方 [消灭首领] 30 位首领战利品墙",
        eval = function(_, ctx) return ctx.bossesSlain or 0 end,
        tiers = {
            { target = 3,  rank = 1, name = "副本破冰",     tagline = "连斩三位地下城尾王初显锋芒" },
            { target = 9,  rank = 2, name = "地城猎手",     tagline = "经典五人副本尾王相继伏诛" },
            { target = 16, rank = 3, name = "强敌终结者",   tagline = "半壁经典首领已成手下败将" },
            { target = 23, rank = 4, name = "屠龙先锋",     tagline = "连顶级团本与无限巨擘也难挡锋芒" },
            { target = 30, rank = 5, name = "全首领大满贯", tagline = "30 位经典与无限服首领全数征服！" },
        },
    },
    {
        id = "dungeon_crawler", series = "地下城行者", theme = "glory", cat = "荣耀", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Key_03",
        unit = "次下本", sourceDesc = "暴雪官方统计 #932（进入地下城次数）",
        eval = function(db, ctx)
            local off = FindOfficialStat(db, 932, { "进入地下城", "进入5人地下城", "dungeons entered" }, ctx)
            local loc = CountLocalDungeonRuns(db, ctx)
            return math.max(off, loc)
        end,
        tiers = {
            { target = 8,   rank = 1, name = "初探地城",     tagline = "五人同心，屡次深入幽暗副本" },
            { target = 30,  rank = 2, name = "地下城老司机", tagline = "哪波怪会巡逻都印在脑子里" },
            { target = 90,  rank = 3, name = "钥匙大师",     tagline = "各大五人本就像回自家后院" },
            { target = 250, rank = 4, name = "副本常青树",   tagline = "带新带团永不缺席的可靠战力" },
            { target = 600, rank = 5, name = "地城活地图",   tagline = "闭着眼也能指挥全队速通" },
        },
    },
    {
        id = "dungeon_wipe_vet", series = "百折不挠", theme = "glory", cat = "荣耀", kind = "standard",
        icon = "Interface\\Icons\\Ability_Creature_Cursed_02",
        unit = "次本内亡", sourceDesc = "暴雪官方统计 #321（地下城与团本阵亡次数）",
        eval = function(db, ctx) return FindOfficialStat(db, 321, { "在地下城中死亡", "在地下城和团队副本中死亡", "dungeon deaths" }, ctx) end,
        tiers = {
            { target = 8,   rank = 1, name = "初尝团灭",     tagline = "交足学费才懂副本的险恶" },
            { target = 30,  rank = 2, name = "灭团抗压王",   tagline = "跑尸路上心态稳如泰山" },
            { target = 90,  rank = 3, name = "开荒硬骨头",   tagline = "灭了九十次依然不散的真硬汉" },
            { target = 250, rank = 4, name = "铁血开荒团长", tagline = "每一次团灭都是首杀的铺垫" },
            { target = 600, rank = 5, name = "不屈战魂",     tagline = "千锤百炼方成团本定海神针" },
        },
    },
    {
        id = "gear_collector", series = "神兵宝库", theme = "glory", cat = "荣耀", kind = "standard",
        icon = "Interface\\Icons\\INV_Chest_Plate06",
        unit = "件蓝/紫装", sourceDesc = "ForeverTale 兵器库精良/史诗以上装备记录",
        eval = function(db, ctx)
            if ctx and ctx.gearMetrics then return ctx.gearMetrics.blueOrBetter end
            local n = 0
            for _, g in pairs((db and db.gearCatalog) or {}) do
                if (g.quality or 0) >= 3 then n = n + 1 end
            end
            return n
        end,
        tiers = {
            { target = 8,   rank = 1, name = "精良武装",   tagline = "告别绿装，满身蓝光初具气象" },
            { target = 25,  rank = 2, name = "装备达人",   tagline = "一路收集各类副本名器" },
            { target = 60,  rank = 3, name = "百兵藏家",   tagline = "仓库与背包里尽是心爱珍藏" },
            { target = 130, rank = 4, name = "军械库统帅", tagline = "从经典蓝装到紫装神兵琳琅满目" },
            { target = 260, rank = 5, name = "传世神兵主", tagline = "你的装备史就是一部怀旧服兵器志" },
        },
    },
    {
        id = "heritage_spark", series = "薪火传承", theme = "glory", cat = "荣耀", kind = "standard",
        icon = "Interface\\Icons\\Achievement_General",
        unit = "点传承", sourceDesc = "战网共享 65 点无限服传承进度",
        eval = function(_, ctx) return ctx.legacyPoints or 0 end,
        tiers = {
            { target = 3,  rank = 1, name = "薪火初燃",     tagline = "点亮战网首批无限传承石" },
            { target = 12, rank = 2, name = "传承行者",     tagline = "六大支柱渐次闪耀微光" },
            { target = 26, rank = 3, name = "薪火执灯人",   tagline = "跨越职业与专业的深度沉淀" },
            { target = 45, rank = 4, name = "无限服典范",   tagline = "全服屈指可数的传承大宗师" },
            { target = 65, rank = 5, name = "永恒薪火圆满", tagline = "65 枚传承星盘全部点亮加冕！" },
        },
    },
    -- Upgraded to Multi-Condition Compound Seal! Preserves original ID "craft_master"
    {
        id = "craft_master", series = "匠魂全能", theme = "glory", cat = "荣耀", kind = "compound",
        icon = "Interface\\Icons\\Trade_Engineering",
        unit = "项匠艺达标", sourceDesc = "双主专业 + 三辅助专业（烹饪/急救/钓鱼）+ 配方总数复合检核",
        tiers = {
            {
                rank = 1, name = "匠人初成", tagline = "主专业步入专家门槛并掌握多门配方",
                reqs = function(_, ctx)
                    local pm = ctx.prof
                    return {
                        { label = "最高主专业技能", cur = pm.topPrimary, target = 150, unit = "点" },
                        { label = "已学配方/食谱总数", cur = pm.recipesTotal, target = 25, unit = "种" },
                    }
                end,
            },
            {
                rank = 2, name = "双艺兼修", tagline = "双主专业齐头并进，辅助技艺亦有所成",
                reqs = function(_, ctx)
                    local pm = ctx.prof
                    return {
                        { label = "双主专业均达", cur = pm.minDualPrimary, target = 200, unit = "点" },
                        { label = "最高辅助专业技能", cur = pm.topSecondary, target = 150, unit = "点" },
                        { label = "已学配方/食谱总数", cur = pm.recipesTotal, target = 50, unit = "种" },
                    }
                end,
            },
            {
                rank = 3, name = "匠魂宗师", tagline = "一门主专业登顶 300 宗师，博采众长",
                reqs = function(_, ctx)
                    local pm = ctx.prof
                    return {
                        { label = "最高主专业技能", cur = pm.topPrimary, target = 300, unit = "点" },
                        { label = "双主专业均达", cur = pm.minDualPrimary, target = 250, unit = "点" },
                        { label = "最高辅助专业技能", cur = pm.topSecondary, target = 225, unit = "点" },
                        { label = "已学配方/食谱总数", cur = pm.recipesTotal, target = 80, unit = "种" },
                    }
                end,
            },
            {
                rank = 4, name = "双宗师齐鸣", tagline = "双主专业双满 300，三大辅助亦臻大师",
                reqs = function(_, ctx)
                    local pm = ctx.prof
                    return {
                        { label = "双主专业齐满", cur = pm.minDualPrimary, target = 300, unit = "点" },
                        { label = "烹/急/钓三辅助均达", cur = pm.minTriSecondary, target = 225, unit = "点" },
                        { label = "已学配方/食谱总数", cur = pm.recipesTotal, target = 120, unit = "种" },
                    }
                end,
            },
            {
                rank = 5, name = "艾泽全能大宗师", tagline = "五艺全满 300 兼通百余珍稀图谱，匠神在世！",
                reqs = function(_, ctx)
                    local pm = ctx.prof
                    return {
                        { label = "双主专业齐满", cur = pm.minDualPrimary, target = 300, unit = "点" },
                        { label = "烹/急/钓三辅助齐满", cur = pm.minTriSecondary, target = 300, unit = "点" },
                        { label = "已学配方/食谱总数", cur = pm.recipesTotal, target = 180, unit = "种" },
                    }
                end,
            },
        },
    },

    -- ========================================================================
    -- 主题四：财富商道 · 地精风云（5 条）
    -- ========================================================================
    {
        id = "gold_wealth", series = "金库霸主", theme = "wealth", cat = "财富", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Coin_01",
        unit = "金峰值", sourceDesc = "暴雪官方历史最高持有金币 #334 与金库峰值",
        eval = function(_, ctx) return math.floor((ctx.peakCopper or 0) / 10000) end,
        tiers = {
            { target = 25,    rank = 1, name = "初有积蓄",     tagline = "手头宽裕，开始为坐骑攒下底金" },
            { target = 150,   rank = 2, name = "小马梦圆",     tagline = "身价破百五，第一匹座驾稳稳拿下" },
            { target = 800,   rank = 3, name = "艾泽中产",     tagline = "合剂修理随心花，旅途从容不迫" },
            { target = 3000,  rank = 4, name = "千金大亨",     tagline = "千金马轻松拿下，富甲一方" },
            { target = 15000, rank = 5, name = "藏宝海湾财阀", tagline = "万五金加身，地精亲王见你都要行礼" },
        },
    },
    {
        id = "ah_goblin", series = "拍卖巨擘", theme = "wealth", cat = "财富", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Coin_02",
        unit = "金拍卖入账", sourceDesc = "暴雪官方统计 #919 与本地拍卖行入账",
        eval = function(db, ctx)
            local offG = math.floor(FindOfficialMoneyCopper(db, 919) / 10000)
            local locG = math.floor(SumGoldCategory(db, { "ah", "auction" }, "in", ctx) / 10000)
            return math.max(offG, locG)
        end,
        tiers = {
            { target = 25,    rank = 1, name = "初尝商道",     tagline = "把多余材料变成叮当作响的金币" },
            { target = 120,   rank = 2, name = "拍卖行地精",   tagline = "时间就是金钱，我的朋友！" },
            { target = 600,   rank = 3, name = "商海弄潮儿",   tagline = "摸透了全服物价的涨跌节奏" },
            { target = 2500,  rank = 4, name = "拍卖行大鳄",   tagline = "一人撑起半个品类的市场供应" },
            { target = 10000, rank = 5, name = "华尔街之狼",   tagline = "万金如潮水般涌入你的信箱" },
        },
    },
    {
        id = "ah_tycoon_trades", series = "交易奇才", theme = "wealth", cat = "财富", kind = "standard",
        icon = "Interface\\Icons\\INV_Box_02",
        unit = "笔拍卖成交", sourceDesc = "暴雪官方统计 #329 + #330（拍卖行买卖笔数）",
        eval = function(db) return SumOfficialStatIDs(db, { 329, 330 }) end,
        tiers = {
            { target = 30,   rank = 1, name = "试水市集",     tagline = "开始学会逛拍卖行低买高卖" },
            { target = 120,  rank = 2, name = "拍卖操盘手",   tagline = "深谙市集供需与倒卖精髓" },
            { target = 400,  rank = 3, name = "贸易枢纽",     tagline = "邮箱里永远排着长队等待收款" },
            { target = 1200, rank = 4, name = "商业巨头",     tagline = "拍卖师早已把你列为头号贵宾" },
            { target = 3500, rank = 5, name = "地精名誉会长", tagline = "三千五百笔成交写就商业传奇" },
        },
    },
    {
        id = "vendor_cleaner", series = "清空行囊", theme = "wealth", cat = "财富", kind = "standard",
        icon = "Interface\\Icons\\INV_Misc_Bag_08",
        unit = "金卖店收入", sourceDesc = "暴雪官方统计 #921 与本地卖店入账",
        eval = function(db, ctx)
            local offG = math.floor(FindOfficialMoneyCopper(db, 921) / 10000)
            local locG = math.floor(SumGoldCategory(db, { "vendor" }, "in", ctx) / 10000)
            return math.max(offG, locG)
        end,
        tiers = {
            { target = 15,   rank = 1, name = "勤俭持家",     tagline = "每一件灰色垃圾都不舍得丢弃" },
            { target = 80,   rank = 2, name = "杂货店大客户", tagline = "清完一包灰装换满袋亮闪银币" },
            { target = 300,  rank = 3, name = "拾荒致富家",   tagline = "积少成多，靠卖店也能攒出大钱" },
            { target = 1000, rank = 4, name = "商人好伙伴",   tagline = "各地杂货商靠收你的货发了大财" },
            { target = 3500, rank = 5, name = "艾泽废品大王", tagline = "垃圾堆里淘出黄金帝国" },
        },
    },
    {
        id = "smith_vip", series = "铁匠贵宾", theme = "wealth", cat = "财富", kind = "standard",
        icon = "Interface\\Icons\\Trade_BlackSmithing",
        unit = "金修装", sourceDesc = "ForeverTale 累计装备修理开销",
        eval = function(db, ctx) return math.floor(SumGoldCategory(db, { "repair" }, "out", ctx) / 10000) end,
        tiers = {
            { target = 5,    rank = 1, name = "轻擦装甲",     tagline = "征战磨损，找铁匠敲打翻新" },
            { target = 30,   rank = 2, name = "铁匠铺 VIP",   tagline = "你的修理费养活了半条铁匠街" },
            { target = 120,  rank = 3, name = "铠甲粉碎者",   tagline = "开荒灭到红装是家常便饭" },
            { target = 400,  rank = 4, name = "铁砧首席股东", tagline = "全主城铁匠见你进门集体起立" },
            { target = 1200, rank = 5, name = "战损荣誉勋章", tagline = "千金修理费皆是血战开荒的见证" },
        },
    },

    -- ========================================================================
    -- 主题五：江湖情义 · 同袍恩怨（5 条 · reputation_exalted 修正为真正崇拜！）
    -- ========================================================================
    {
        id = "tavern_popular", series = "酒馆同袍", theme = "social", cat = "社交", kind = "standard",
        icon = "Interface\\Icons\\INV_Drink_05",
        unit = "位副本战友", sourceDesc = "ForeverTale 同行战友录累计同袍人数",
        eval = function(db, ctx)
            if ctx and ctx.partyMetrics then return ctx.partyMetrics.count end
            local n = 0
            for _ in pairs((db and db.partyTime) or {}) do n = n + 1 end
            return n
        end,
        tiers = {
            { target = 10,  rank = 1, name = "初结同袍",   tagline = "孤身旅途结识了首批并肩伙伴" },
            { target = 35,  rank = 2, name = "酒馆人气王", tagline = "四海之内皆同袍，处处遇熟人" },
            { target = 90,  rank = 3, name = "艾泽万事通", tagline = "无论进哪个本都能碰到老战友" },
            { target = 200, rank = 4, name = "阵营名宿",   tagline = "走遍主城频频触发故人重逢" },
            { target = 450, rank = 5, name = "传奇号召者", tagline = "四百五十位同袍共谱艾泽佳话" },
        },
    },
    {
        id = "blood_brother", series = "铁杆羁绊", theme = "social", cat = "社交", kind = "standard",
        icon = "Interface\\Icons\\INV_Banner_03",
        unit = "次同队", sourceDesc = "与单名战友最高同队/共战次数",
        eval = function(db, ctx)
            if ctx and ctx.partyMetrics then return ctx.partyMetrics.maxRuns end
            local best = 0
            for _, rec in pairs((db and db.partyTime) or {}) do
                local c = rec.runs and #rec.runs or (rec.encounters or 0)
                if c > best then best = c end
            end
            return best
        end,
        tiers = {
            { target = 3,   rank = 1, name = "再续前缘",     tagline = "三度并肩，默契渐生" },
            { target = 8,   rank = 2, name = "过命之交",     tagline = "一个眼神就懂走位与配合" },
            { target = 20,  rank = 3, name = "固定车队铁角", tagline = "副本路上最值得托付后背的人" },
            { target = 45,  rank = 4, name = "异姓手足",     tagline = "四十五度共战，情比金坚" },
            { target = 100, rank = 5, name = "永恒战友羁绊", tagline = "百次同行，魔兽最好的装备是身边的你" },
        },
    },
    {
        id = "reputation_exalted", series = "万邦崇拜", theme = "social", cat = "社交", kind = "standard",
        icon = "Interface\\Icons\\INV_Jewelry_Talisman_07",
        unit = "个崇拜阵营", sourceDesc = "暴雪官方声望真正达到「崇拜（Exalted）」的阵营数",
        eval = function(db) return CountReputationsAtLeast(db, 8) end,
        tiers = {
            { target = 1,  rank = 1, name = "首获崇拜",     tagline = "历尽千辛赢得首个阵营的至高崇拜" },
            { target = 3,  rank = 2, name = "三方共仰",     tagline = "三大势力皆奉你为传世楷模" },
            { target = 6,  rank = 3, name = "外交大宗师",   tagline = "六方崇拜，南北阵营处处礼遇" },
            { target = 10, rank = 4, name = "十邦至尊",     tagline = "十座势力丰碑铭刻你的荣光" },
            { target = 15, rank = 5, name = "艾泽万邦敬仰", tagline = "十五阵营齐达崇拜，真正的怀旧外交传奇！" },
        },
    },
    {
        id = "blood_feud", series = "江湖恩怨", theme = "social", cat = "社交", kind = "standard",
        icon = "Interface\\Icons\\Ability_Rogue_Ambush",
        unit = "位野外宿敌", sourceDesc = "ForeverTale 江湖恩怨录宿敌人数",
        eval = function(db)
            local n = 0
            for _ in pairs((db and db.rivals) or {}) do n = n + 1 end
            return n
        end,
        tiers = {
            { target = 3,  rank = 1, name = "冤家路窄",   tagline = "几笔野外血债已记入小本本" },
            { target = 10, rank = 3, name = "江湖风云客", tagline = "野外狭路相逢，恩怨渐成传奇" },
            { target = 30, rank = 5, name = "悬赏档案官", tagline = "半个敌对阵营都在你的雷达名单里" },
        },
    },
    {
        id = "sweet_revenge", series = "快意恩仇", theme = "social", cat = "社交", kind = "standard",
        icon = "Interface\\Icons\\INV_Sword_04",
        unit = "位雪耻宿敌", sourceDesc = "野外成功反杀通缉宿敌的复仇人数",
        eval = function(_, ctx) return ctx.rivalStats.avengedCount or 0 end,
        tiers = {
            { target = 2,  rank = 1, name = "初雪前耻",     tagline = "君子报仇，绝不隔夜，连盖翠绿章" },
            { target = 8,  rank = 3, name = "快意恩仇",     tagline = "悬赏令上的名字被一个个亲手划掉" },
            { target = 25, rank = 5, name = "荒野复仇传说", tagline = "敌对阵营暗传：千万别在野外惹这位" },
        },
    },

    -- ========================================================================
    -- 主题六：硬核试炼 · 多维复合挑战（7 条 · kind = "compound" · 1.5x 权重！）
    -- ========================================================================
    {
        id = "iron_streak", series = "不屈铁血", theme = "challenge", cat = "试炼", kind = "compound",
        icon = "Interface\\Icons\\Ability_Warrior_ShieldWall",
        unit = "项试炼达标", sourceDesc = "升级历史与死亡档案交叉验证：最长连续零死亡升级跨度",
        tiers = {
            {
                rank = 1, name = "稳健新锐", tagline = "连续 4 级零阵亡，初显铁血纪律",
                reqs = function(_, ctx)
                    return {
                        { label = "最长连续无死升级", cur = ctx.ironStreak, target = 4, unit = "级" },
                        { label = "角色等级", cur = ctx.level, target = 15, unit = "级" },
                    }
                end,
            },
            {
                rank = 2, name = "百战生还", tagline = "连续 8 级不死，危局之中游刃有余",
                reqs = function(_, ctx)
                    return {
                        { label = "最长连续无死升级", cur = ctx.ironStreak, target = 8, unit = "级" },
                        { label = "角色等级", cur = ctx.level, target = 25, unit = "级" },
                    }
                end,
            },
            {
                rank = 3, name = "铁血行者", tagline = "连续 13 级滴血未折，令死神望而却步",
                reqs = function(_, ctx)
                    return {
                        { label = "最长连续无死升级", cur = ctx.ironStreak, target = 13, unit = "级" },
                        { label = "角色等级", cur = ctx.level, target = 40, unit = "级" },
                    }
                end,
            },
            {
                rank = 4, name = "不灭战魂", tagline = "连续 20 级零死亡，堪比硬核模式名将",
                reqs = function(_, ctx)
                    return {
                        { label = "最长连续无死升级", cur = ctx.ironStreak, target = 20, unit = "级" },
                        { label = "角色等级", cur = ctx.level, target = 55, unit = "级" },
                    }
                end,
            },
            {
                rank = 5, name = "传奇硬核不败", tagline = "满级征途中创下连续 30 级零阵亡神话！",
                reqs = function(_, ctx)
                    return {
                        { label = "最长连续无死升级", cur = ctx.ironStreak, target = 30, unit = "级" },
                        { label = "角色等级", cur = ctx.level, target = 60, unit = "级" },
                    }
                end,
            },
        },
    },
    {
        id = "heirloom_bond", series = "一器终生", theme = "challenge", cat = "试炼", kind = "compound",
        icon = "Interface\\Icons\\INV_Weapon_ShortBlade_25",
        unit = "项羁绊达标", sourceDesc = "兵器谱单件装备同时满足陪伴时长、跨越等级与斩敌数",
        tiers = {
            {
                rank = 1, name = "趁手良兵", tagline = "一件心爱装备伴你走过漫长征程",
                reqs = function(db, ctx)
                    local h, sp, k = BestHeirloomQualifyingTier(db, 6, 4, 100, ctx, 1)
                    return {
                        { label = "单件佩戴时长", cur = h, target = 6, unit = "小时" },
                        { label = "单件陪伴跨级", cur = sp, target = 4, unit = "级" },
                        { label = "单件伴随斩敌", cur = k, target = 100, unit = "只" },
                    }
                end,
            },
            {
                rank = 2, name = "贴身故器", tagline = "刀锋渐旧，情谊弥深",
                reqs = function(db, ctx)
                    local h, sp, k = BestHeirloomQualifyingTier(db, 15, 8, 400, ctx, 2)
                    return {
                        { label = "单件佩戴时长", cur = h, target = 15, unit = "小时" },
                        { label = "单件陪伴跨级", cur = sp, target = 8, unit = "级" },
                        { label = "单件伴随斩敌", cur = k, target = 400, unit = "只" },
                    }
                end,
            },
            {
                rank = 3, name = "传家名器", tagline = "跨越大半个练级周期的不老神兵",
                reqs = function(db, ctx)
                    local h, sp, k = BestHeirloomQualifyingTier(db, 35, 13, 1200, ctx, 3)
                    return {
                        { label = "单件佩戴时长", cur = h, target = 35, unit = "小时" },
                        { label = "单件陪伴跨级", cur = sp, target = 13, unit = "级" },
                        { label = "单件伴随斩敌", cur = k, target = 1200, unit = "只" },
                    }
                end,
            },
            {
                rank = 4, name = "染血传世", tagline = "三千魔物见证这件兵刃的传奇",
                reqs = function(db, ctx)
                    local h, sp, k = BestHeirloomQualifyingTier(db, 75, 20, 3000, ctx, 4)
                    return {
                        { label = "单件佩戴时长", cur = h, target = 75, unit = "小时" },
                        { label = "单件陪伴跨级", cur = sp, target = 20, unit = "级" },
                        { label = "单件伴随斩敌", cur = k, target = 3000, unit = "只" },
                    }
                end,
            },
            {
                rank = 5, name = "人器合一", tagline = "百五十小时、廿五级春秋与八千斩的终极兵魂！",
                reqs = function(db, ctx)
                    local h, sp, k = BestHeirloomQualifyingTier(db, 150, 25, 8000, ctx, 5)
                    return {
                        { label = "单件佩戴时长", cur = h, target = 150, unit = "小时" },
                        { label = "单件陪伴跨级", cur = sp, target = 25, unit = "级" },
                        { label = "单件伴随斩敌", cur = k, target = 8000, unit = "只" },
                    }
                end,
            },
        },
    },
    {
        id = "epic_arsenal", series = "史诗武装", theme = "challenge", cat = "试炼", kind = "compound",
        icon = "Interface\\Icons\\INV_Helmet_74",
        unit = "项武装达标", sourceDesc = "严格仅统计史诗紫装（Quality >= 4）历史藏品与当前实装穿戴",
        tiers = {
            {
                rank = 1, name = "初披紫光", tagline = "穿上人生第一件真正的史诗紫装",
                reqs = function(_, ctx)
                    return {
                        { label = "累计收集史诗紫装", cur = ctx.epicsCatalog, target = 1, unit = "件" },
                        { label = "当前实装穿戴紫装", cur = ctx.epicsWorn, target = 1, unit = "件" },
                    }
                end,
            },
            {
                rank = 2, name = "紫气东来", tagline = "数件史诗装备在身，实力脱胎换骨",
                reqs = function(_, ctx)
                    return {
                        { label = "累计收集史诗紫装", cur = ctx.epicsCatalog, target = 5, unit = "件" },
                        { label = "当前实装穿戴紫装", cur = ctx.epicsWorn, target = 4, unit = "件" },
                    }
                end,
            },
            {
                rank = 3, name = "史诗精锐", tagline = "半身史诗神装，主城街头一眼夺目",
                reqs = function(_, ctx)
                    return {
                        { label = "累计收集史诗紫装", cur = ctx.epicsCatalog, target = 12, unit = "件" },
                        { label = "当前实装穿戴紫装", cur = ctx.epicsWorn, target = 8, unit = "件" },
                    }
                end,
            },
            {
                rank = 4, name = "全紫战神", tagline = "十二槽史诗紫光环绕，团本主力担当",
                reqs = function(_, ctx)
                    return {
                        { label = "累计收集史诗紫装", cur = ctx.epicsCatalog, target = 25, unit = "件" },
                        { label = "当前实装穿戴紫装", cur = ctx.epicsWorn, target = 12, unit = "件" },
                    }
                end,
            },
            {
                rank = 5, name = "传世神装圆满", tagline = "五十史诗阅历与十五槽实装紫光加冕！",
                reqs = function(_, ctx)
                    return {
                        { label = "累计收集史诗紫装", cur = ctx.epicsCatalog, target = 50, unit = "件" },
                        { label = "当前实装穿戴紫装", cur = ctx.epicsWorn, target = 15, unit = "件" },
                    }
                end,
            },
        },
    },
    {
        id = "endgame_conqueror", series = "终局征伐", theme = "challenge", cat = "试炼", kind = "compound",
        icon = "Interface\\Icons\\INV_Misc_Head_Dragon_Black",
        unit = "项征伐达标", sourceDesc = "团本与无限服高阶首领种数 + 全首领墙累计伐木击杀次数",
        tiers = {
            {
                rank = 1, name = "秘境初捷", tagline = "首次击落团本或无限服高阶首领",
                reqs = function(_, ctx)
                    return {
                        { label = "团本/无限高阶首领种数", cur = ctx.endgameBossesSlain, target = 1, unit = "位" },
                        { label = "30 首领累计总击杀", cur = ctx.totalBossKills, target = 10, unit = "次" },
                    }
                end,
            },
            {
                rank = 2, name = "团本新锐", tagline = "多位高阶秘境强敌倒在你的脚下",
                reqs = function(_, ctx)
                    return {
                        { label = "团本/无限高阶首领种数", cur = ctx.endgameBossesSlain, target = 3, unit = "位" },
                        { label = "30 首领累计总击杀", cur = ctx.totalBossKills, target = 30, unit = "次" },
                    }
                end,
            },
            {
                rank = 3, name = "黑龙与秘境猎手", tagline = "从黑龙巢穴到无限秘境战无不克",
                reqs = function(_, ctx)
                    return {
                        { label = "团本/无限高阶首领种数", cur = ctx.endgameBossesSlain, target = 5, unit = "位" },
                        { label = "30 首领累计总击杀", cur = ctx.totalBossKills, target = 80, unit = "次" },
                    }
                end,
            },
            {
                rank = 4, name = "无限征伐统帅", tagline = "几乎踏平全部无限服终极首领",
                reqs = function(_, ctx)
                    return {
                        { label = "团本/无限高阶首领种数", cur = ctx.endgameBossesSlain, target = 7, unit = "位" },
                        { label = "30 首领累计总击杀", cur = ctx.totalBossKills, target = 180, unit = "次" },
                    }
                end,
            },
            {
                rank = 5, name = "永恒团本霸主", tagline = "九大终极巨擘全破兼四百次伐木凯旋！",
                reqs = function(_, ctx)
                    return {
                        { label = "团本/无限高阶首领种数", cur = ctx.endgameBossesSlain, target = 9, unit = "位" },
                        { label = "30 首领累计总击杀", cur = ctx.totalBossKills, target = 400, unit = "次" },
                    }
                end,
            },
        },
    },
    {
        id = "museum_trinity", series = "博物典藏", theme = "challenge", cat = "试炼", kind = "compound",
        icon = "Interface\\Icons\\INV_Misc_TreasureChest02D",
        unit = "项典藏达标", sourceDesc = "坐骑 + 小宠物 + 玩具 + 幻化外观四维藏品同时达标",
        tiers = {
            {
                rank = 1, name = "初建展柜", tagline = "四类藏品齐齐破冰，典藏之路启程",
                reqs = function(_, ctx)
                    return {
                        { label = "已收藏坐骑", cur = ctx.mounts, target = 1, unit = "匹" },
                        { label = "已收藏小宠物", cur = ctx.pets, target = 3, unit = "只" },
                        { label = "已收藏玩具", cur = ctx.toys, target = 1, unit = "件" },
                        { label = "幻化外观收藏", cur = ctx.wardrobe, target = 30, unit = "件" },
                    }
                end,
            },
            {
                rank = 2, name = "风物鉴赏", tagline = "鞍马萌宠奇玩霓裳初具规模",
                reqs = function(_, ctx)
                    return {
                        { label = "已收藏坐骑", cur = ctx.mounts, target = 5, unit = "匹" },
                        { label = "已收藏小宠物", cur = ctx.pets, target = 10, unit = "只" },
                        { label = "已收藏玩具", cur = ctx.toys, target = 3, unit = "件" },
                        { label = "幻化外观收藏", cur = ctx.wardrobe, target = 100, unit = "件" },
                    }
                end,
            },
            {
                rank = 3, name = "艾泽博物官", tagline = "行走的艾泽拉斯珍宝展览馆",
                reqs = function(_, ctx)
                    return {
                        { label = "已收藏坐骑", cur = ctx.mounts, target = 12, unit = "匹" },
                        { label = "已收藏小宠物", cur = ctx.pets, target = 22, unit = "只" },
                        { label = "已收藏玩具", cur = ctx.toys, target = 6, unit = "件" },
                        { label = "幻化外观收藏", cur = ctx.wardrobe, target = 250, unit = "件" },
                    }
                end,
            },
            {
                rank = 4, name = "皇家典藏馆长", tagline = "四维收藏俱登巅峰，稀有珍品信手拈来",
                reqs = function(_, ctx)
                    return {
                        { label = "已收藏坐骑", cur = ctx.mounts, target = 25, unit = "匹" },
                        { label = "已收藏小宠物", cur = ctx.pets, target = 40, unit = "只" },
                        { label = "已收藏玩具", cur = ctx.toys, target = 10, unit = "件" },
                        { label = "幻化外观收藏", cur = ctx.wardrobe, target = 500, unit = "件" },
                    }
                end,
            },
            {
                rank = 5, name = "万象大收藏家", tagline = "坐骑萌宠玩具与九百幻化汇聚一身的传奇馆长！",
                reqs = function(_, ctx)
                    return {
                        { label = "已收藏坐骑", cur = ctx.mounts, target = 45, unit = "匹" },
                        { label = "已收藏小宠物", cur = ctx.pets, target = 65, unit = "只" },
                        { label = "已收藏玩具", cur = ctx.toys, target = 15, unit = "件" },
                        { label = "幻化外观收藏", cur = ctx.wardrobe, target = 900, unit = "件" },
                    }
                end,
            },
        },
    },
    {
        id = "nemesis_judge", series = "江湖判官", theme = "challenge", cat = "试炼", kind = "compound",
        icon = "Interface\\Icons\\Ability_DualWield",
        unit = "项战绩达标", sourceDesc = "江湖恩怨录总反杀数 + 恩怨榜胜率 + 单宿敌最高压制次数",
        tiers = {
            {
                rank = 1, name = "以血还血", tagline = "在野外遭遇战中打出属于自己的威风",
                reqs = function(_, ctx)
                    local rs = ctx.rivalStats
                    return {
                        { label = "宿敌累计反杀", cur = rs.totalKills, target = 3, unit = "次" },
                        { label = "单宿敌最高击杀", cur = rs.maxSingleKills, target = 2, unit = "次" },
                    }
                end,
            },
            {
                rank = 2, name = "荒野猎手", tagline = "不仅敢接招，更保持净胜压制",
                reqs = function(_, ctx)
                    local rs = ctx.rivalStats
                    return {
                        { label = "宿敌累计反杀", cur = rs.totalKills, target = 10, unit = "次" },
                        { label = "恩怨榜总胜率", cur = rs.winPct, target = 55, unit = "%" },
                        { label = "单宿敌最高击杀", cur = rs.maxSingleKills, target = 3, unit = "次" },
                    }
                end,
            },
            {
                rank = 3, name = "猩红裁决者", tagline = "六成以上胜率让偷袭者追悔莫及",
                reqs = function(_, ctx)
                    local rs = ctx.rivalStats
                    return {
                        { label = "宿敌累计反杀", cur = rs.totalKills, target = 25, unit = "次" },
                        { label = "恩怨榜总胜率", cur = rs.winPct, target = 60, unit = "%" },
                        { label = "单宿敌最高击杀", cur = rs.maxSingleKills, target = 5, unit = "次" },
                    }
                end,
            },
            {
                rank = 4, name = "野外梦魇", tagline = "你的名字本身就是敌对阵营的预警信号",
                reqs = function(_, ctx)
                    local rs = ctx.rivalStats
                    return {
                        { label = "宿敌累计反杀", cur = rs.totalKills, target = 60, unit = "次" },
                        { label = "恩怨榜总胜率", cur = rs.winPct, target = 65, unit = "%" },
                        { label = "单宿敌最高击杀", cur = rs.maxSingleKills, target = 8, unit = "次" },
                    }
                end,
            },
            {
                rank = 5, name = "艾泽不败判官", tagline = "百五反杀与七成胜率，野外江湖唯你称尊！",
                reqs = function(_, ctx)
                    local rs = ctx.rivalStats
                    return {
                        { label = "宿敌累计反杀", cur = rs.totalKills, target = 150, unit = "次" },
                        { label = "恩怨榜总胜率", cur = rs.winPct, target = 70, unit = "%" },
                        { label = "单宿敌最高击杀", cur = rs.maxSingleKills, target = 15, unit = "次" },
                    }
                end,
            },
        },
    },
    {
        id = "warband_dynasty", series = "战网群英", theme = "challenge", cat = "试炼", kind = "compound",
        icon = "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend",
        unit = "项远征达标", sourceDesc = "战网全角色数、不同职业数、满级角色数、总时长与幻化保存方案",
        tiers = {
            {
                rank = 1, name = "群英初聚", tagline = "战网营火旁聚起不止一位冒险者",
                reqs = function(_, ctx)
                    local wb = ctx.warband
                    return {
                        { label = "战网登记角色", cur = wb.charCount, target = 2, unit = "位" },
                        { label = "战网累计冒险", cur = wb.totalHours, target = 50, unit = "小时" },
                        { label = "幻化试衣间保存方案", cur = wb.outfits, target = 1, unit = "套" },
                    }
                end,
            },
            {
                rank = 2, name = "多职并进", tagline = "不同职业视角体味多元艾泽拉斯",
                reqs = function(_, ctx)
                    local wb = ctx.warband
                    return {
                        { label = "战网不同职业", cur = wb.classCount, target = 2, unit = "职" },
                        { label = "战网累计冒险", cur = wb.totalHours, target = 150, unit = "小时" },
                        { label = "幻化试衣间保存方案", cur = wb.outfits, target = 3, unit = "套" },
                    }
                end,
            },
            {
                rank = 3, name = "阵营中坚", tagline = "满级主力领衔，多职小号齐备",
                reqs = function(_, ctx)
                    local wb = ctx.warband
                    return {
                        { label = "战网 60 级满级角色", cur = wb.maxLevelCount, target = 1, unit = "位" },
                        { label = "战网不同职业", cur = wb.classCount, target = 3, unit = "职" },
                        { label = "战网累计冒险", cur = wb.totalHours, target = 350, unit = "小时" },
                    }
                end,
            },
            {
                rank = 4, name = "双璧齐辉", tagline = "双满级主战力加四职业全线开花",
                reqs = function(_, ctx)
                    local wb = ctx.warband
                    return {
                        { label = "战网 60 级满级角色", cur = wb.maxLevelCount, target = 2, unit = "位" },
                        { label = "战网不同职业", cur = wb.classCount, target = 4, unit = "职" },
                        { label = "战网累计冒险", cur = wb.totalHours, target = 700, unit = "小时" },
                    }
                end,
            },
            {
                rank = 5, name = "艾泽群英世家", tagline = "四满级五职业千五小时，铸就专属魔兽家族谱！",
                reqs = function(_, ctx)
                    local wb = ctx.warband
                    return {
                        { label = "战网 60 级满级角色", cur = wb.maxLevelCount, target = 4, unit = "位" },
                        { label = "战网不同职业", cur = wb.classCount, target = 5, unit = "职" },
                        { label = "战网累计冒险", cur = wb.totalHours, target = 1500, unit = "小时" },
                    }
                end,
            },
        },
    },

    -- ========================================================================
    -- 主题七：史诗总章 · 成就树（6 条 · kind = "meta" · 2.5x 权重！）
    -- ========================================================================
    {
        id = "meta_fun_grand", series = "百态总章", theme = "meta", cat = "总章", kind = "meta", metaPass = 2,
        icon = "Interface\\Icons\\INV_Misc_Food_PineNut",
        unit = "枚前置达标", sourceDesc = "史诗总章：集齐五大艾泽生活烟火印章同步进阶",
        prereqs = { "field_medic", "hearth_addict", "foodie_feast", "potion_chugger", "wild_camper" },
        tiers = {
            { reqTier = 1, rank = 1, name = "烟火初识",     tagline = "五枚生活百态核心印章齐达 I 阶" },
            { reqTier = 2, rank = 2, name = "市井行者",     tagline = "五枚生活百态核心印章齐达 II 阶" },
            { reqTier = 3, rank = 3, name = "艾泽乐活家",   tagline = "五枚生活百态核心印章齐达 III 阶" },
            { reqTier = 4, rank = 4, name = "烟火大典藏",   tagline = "五枚生活百态核心印章齐达 IV 阶" },
            { reqTier = 5, rank = 5, name = "艾泽烟火宗师", tagline = "五枚生活百态核心印章全部满阶传世！" },
        },
    },
    {
        id = "meta_journey_grand", series = "山河总章", theme = "meta", cat = "总章", kind = "meta", metaPass = 2,
        icon = "Interface\\Icons\\INV_Misc_Map02",
        unit = "枚前置达标", sourceDesc = "史诗总章：双陆勘探、使命必达、无限新境、云端航旅、时光印记同步进阶",
        prereqs = { "explorer_pioneer", "quest_maniac", "sky_flyer", "forever_pioneer", "time_traveler" },
        tiers = {
            { reqTier = 1, rank = 1, name = "行旅启程",     tagline = "五枚山河行旅核心印章齐达 I 阶" },
            { reqTier = 2, rank = 2, name = "双陆游侠",     tagline = "五枚山河行旅核心印章齐达 II 阶" },
            { reqTier = 3, rank = 3, name = "山河勘测官",   tagline = "五枚山河行旅核心印章齐达 III 阶" },
            { reqTier = 4, rank = 4, name = "永恒旅典藏家", tagline = "五枚山河行旅核心印章齐达 IV 阶" },
            { reqTier = 5, rank = 5, name = "山河大博学者", tagline = "五枚山河行旅核心印章全部满阶传世！" },
        },
    },
    {
        id = "meta_glory_grand", series = "荣耀总章", theme = "meta", cat = "总章", kind = "meta", metaPass = 2,
        icon = "Interface\\Icons\\INV_Shield_06",
        unit = "枚前置达标", sourceDesc = "史诗总章：成长加冕、百战斩妖、首领克星、地下城行者、匠魂全能同步进阶",
        prereqs = { "level_legend", "mob_slayer", "boss_hunter", "dungeon_crawler", "craft_master" },
        tiers = {
            { reqTier = 1, rank = 1, name = "沙场初勋",     tagline = "五枚沙场荣耀核心印章齐达 I 阶" },
            { reqTier = 2, rank = 2, name = "百战精师",     tagline = "五枚沙场荣耀核心印章齐达 II 阶" },
            { reqTier = 3, rank = 3, name = "艾泽铁骑统领", tagline = "五枚沙场荣耀核心印章齐达 III 阶" },
            { reqTier = 4, rank = 4, name = "荣光大元帅",   tagline = "五枚沙场荣耀核心印章齐达 IV 阶" },
            { reqTier = 5, rank = 5, name = "艾泽无双战神", tagline = "五枚沙场荣耀核心印章全部满阶传世！" },
        },
    },
    {
        id = "meta_wealth_grand", series = "商道总章", theme = "meta", cat = "总章", kind = "meta", metaPass = 2,
        icon = "Interface\\Icons\\INV_Misc_Coin_06",
        unit = "枚前置达标", sourceDesc = "史诗总章：金库霸主、拍卖巨擘、交易奇才、清空行囊、铁匠贵宾同步进阶",
        prereqs = { "gold_wealth", "ah_goblin", "ah_tycoon_trades", "vendor_cleaner", "smith_vip" },
        tiers = {
            { reqTier = 1, rank = 1, name = "商行新贵",     tagline = "五枚财富商道印章齐达 I 阶" },
            { reqTier = 2, rank = 2, name = "贸易掌柜",     tagline = "五枚财富商道印章齐达 II 阶" },
            { reqTier = 3, rank = 3, name = "金库大总管",   tagline = "五枚财富商道印章齐达 III 阶" },
            { reqTier = 4, rank = 4, name = "艾泽大财阀",   tagline = "五枚财富商道印章齐达 IV 阶" },
            { reqTier = 5, rank = 5, name = "藏宝海湾亲王", tagline = "五枚财富商道印章全部满阶传世！" },
        },
    },
    {
        id = "meta_social_grand", series = "江湖总章", theme = "meta", cat = "总章", kind = "meta", metaPass = 2,
        icon = "Interface\\Icons\\INV_BannerPVP_02",
        unit = "枚前置达标", sourceDesc = "史诗总章：酒馆同袍、铁杆羁绊、万邦崇拜、江湖判官同步进阶",
        prereqs = { "tavern_popular", "blood_brother", "reputation_exalted", "nemesis_judge" },
        tiers = {
            { reqTier = 1, rank = 1, name = "初入江湖",     tagline = "四枚江湖情义核心印章齐达 I 阶" },
            { reqTier = 2, rank = 2, name = "义薄云天",     tagline = "四枚江湖情义核心印章齐达 II 阶" },
            { reqTier = 3, rank = 3, name = "威震双陆",     tagline = "四枚江湖情义核心印章齐达 III 阶" },
            { reqTier = 4, rank = 4, name = "阵营大豪侠",   tagline = "四枚江湖情义核心印章齐达 IV 阶" },
            { reqTier = 5, rank = 5, name = "江湖传奇名宿", tagline = "四枚江湖情义核心印章全部满阶传世！" },
        },
    },
    {
        id = "meta_eternal_sovereign", series = "终极冠冕", theme = "meta", cat = "总章", kind = "meta", metaPass = 3,
        icon = "Interface\\Icons\\Spell_Holy_ChampionsBond",
        unit = "枚总章达标", sourceDesc = "至高总章：五大主题总章 + 不屈铁血试炼全部同步进阶！",
        prereqs = { "meta_fun_grand", "meta_journey_grand", "meta_glory_grand", "meta_wealth_grand", "meta_social_grand", "iron_streak" },
        tiers = {
            { reqTier = 1, rank = 1, name = "永恒见习冠冕", tagline = "五大总章与不屈铁血全部启封 I 阶" },
            { reqTier = 2, rank = 2, name = "双陆编年骑士", tagline = "五大总章与不屈铁血齐达 II 阶" },
            { reqTier = 3, rank = 3, name = "艾泽传奇史官", tagline = "五大总章与不屈铁血齐达 III 阶" },
            { reqTier = 4, rank = 4, name = "不朽典籍大君", tagline = "五大总章与不屈铁血齐达 IV 阶" },
            { reqTier = 5, rank = 6, name = "永恒编年史之主", tagline = "六大巅峰齐满传世，加冕艾泽拉斯至高秘藏冠冕！" },
        },
    },

    -- ========================================================================
    -- 主题八：隐藏光辉事迹（8 条 · kind = "secret" · 单枚 +150 积分 · 不计普通分母）
    -- ========================================================================
    {
        id = "secret_hogger_revenge", series = "光辉事迹", theme = "secret", cat = "光辉", kind = "secret",
        icon = "Interface\\Icons\\Ability_Hunter_BeastCall",
        mysteryHint = "曾倒在艾尔文森林某只著名豺狼人爪下，却最终登顶 60 级并亲手斩落高阶巨擘。",
        unit = "项条件", sourceDesc = "隐藏光辉：死于霍格(#594) + 满级 60 + 击杀团本/无限高阶首领",
        tiers = {
            {
                rank = 6, name = "霍格的复仇", tagline = "从闪金镇菜鸟一路杀到团本之巅的逆袭神话！",
                reqs = function(db, ctx)
                    local hog = FindOfficialStat(db, 594, { "霍格", "hogger" }, ctx)
                    return {
                        { label = "曾败于霍格", cur = hog, target = 1, unit = "次" },
                        { label = "登顶 60 级", cur = ctx.level, target = 60, unit = "级" },
                        { label = "击杀团本/无限高阶首领", cur = ctx.endgameBossesSlain, target = 1, unit = "位" },
                    }
                end,
            },
        },
    },
    {
        id = "secret_big_spender", series = "光辉事迹", theme = "secret", cat = "光辉", kind = "secret",
        icon = "Interface\\Icons\\INV_Misc_Coin_17",
        mysteryHint = "单次掏腰包或一锤定音的拍卖成交，足以买下一匹千金战马。",
        unit = "金单笔", sourceDesc = "隐藏光辉：单笔消费或单笔拍卖买卖成交 >= 1000 金",
        tiers = {
            {
                rank = 6, name = "一掷千金", tagline = "千金出手面不改色，真正的艾泽拉斯豪客！",
                reqs = function(db, ctx)
                    local maxSpend = math.floor(MaxSingleExpenseCopper(db, ctx) / 10000)
                    local maxAhBuy = math.floor(FindOfficialMoneyCopper(db, 331) / 10000)
                    local maxAhSell = math.floor(FindOfficialMoneyCopper(db, 332) / 10000)
                    local peakDeal = math.max(maxSpend, maxAhBuy, maxAhSell)
                    return {
                        { label = "单笔消费/拍卖最高额", cur = peakDeal, target = 1000, unit = "金" },
                    }
                end,
            },
        },
    },
    {
        id = "secret_undying_60", series = "光辉事迹", theme = "secret", cat = "光辉", kind = "secret",
        icon = "Interface\\Icons\\Spell_Holy_DivineIntervention",
        mysteryHint = "踏上 60 级巅峰之路，灵魂医者几乎从未记住过你的面孔。",
        unit = "项条件", sourceDesc = "隐藏光辉：满级 60 且历史累计死亡次数 <= 10 次",
        tiers = {
            {
                rank = 6, name = "不灭传奇行者", tagline = "历经六十载风雨而灵魂几乎未曾离体！",
                reqs = function(_, ctx)
                    local survived = (ctx.level >= 60 and ctx.totalDeaths <= 10) and 1 or 0
                    return {
                        { label = "角色满级 60", cur = ctx.level, target = 60, unit = "级" },
                        { label = "历史总死亡 <= 10 次", cur = survived, target = 1, unit = "达标" },
                    }
                end,
            },
        },
    },
    {
        id = "secret_wilderness_hermit", series = "光辉事迹", theme = "secret", cat = "光辉", kind = "secret",
        icon = "Interface\\Icons\\INV_Misc_Map_01",
        mysteryHint = "在某片非主城的荒野之境独自扎根整整一昼夜，令当地魔物闻风丧胆。",
        unit = "项条件", sourceDesc = "隐藏光辉：单张野外地图累计有效驻足 >= 24 小时且同图斩敌 >= 2000",
        tiers = {
            {
                rank = 6, name = "荒野孤狼", tagline = "一昼夜坚守荒野并斩敌两千，此地以你为尊！",
                reqs = function(db, ctx)
                    local hrs, kills = ComputeWildernessHermit(db, ctx)
                    return {
                        { label = "单野外图累计驻足", cur = hrs, target = 24, unit = "小时" },
                        { label = "该野外图累计斩敌", cur = kills, target = 2000, unit = "只" },
                    }
                end,
            },
        },
    },
    {
        id = "secret_eternal_nemesis", series = "光辉事迹", theme = "secret", cat = "光辉", kind = "secret",
        icon = "Interface\\Icons\\Ability_Rogue_ShadowStrikes",
        mysteryHint = "与某位敌对阵营宿敌十度狭路相逢，而笑到最后的是你。",
        unit = "项条件", sourceDesc = "隐藏光辉：与同一宿敌累计交锋 >= 10 回合并保持净胜",
        tiers = {
            {
                rank = 6, name = "百死不悔的死对头", tagline = "十回合宿命死斗终以你的凯旋写下句点！",
                reqs = function(_, ctx)
                    return {
                        { label = "单宿敌交锋>=10且净胜", cur = ctx.rivalStats.hasTenRoundNetWin and 1 or 0, target = 1, unit = "达标" },
                    }
                end,
            },
        },
    },
    {
        id = "secret_weapon_master", series = "光辉事迹", theme = "secret", cat = "光辉", kind = "secret",
        icon = "Interface\\Icons\\Ability_Warrior_WeaponMastery",
        mysteryHint = "登顶满级之余，还将艾泽拉斯各式兵刃的技艺尽数锤炼至炉火纯青。",
        unit = "项条件", sourceDesc = "隐藏光辉：满级 60 且官方统计 #1202（武器技能达上限）>= 6 种",
        tiers = {
            {
                rank = 6, name = "百兵武圣", tagline = "满级精通六门兵刃巅峰，十八般武艺样样俱全！",
                reqs = function(db, ctx)
                    local wm = FindOfficialStat(db, 1202, { "武器技能达到最高", "weapon skills" }, ctx)
                    return {
                        { label = "角色满级 60", cur = ctx.level, target = 60, unit = "级" },
                        { label = "武器技能达上限种类", cur = wm, target = 6, unit = "种" },
                    }
                end,
            },
        },
    },
    {
        id = "secret_repair_tycoon", series = "光辉事迹", theme = "secret", cat = "光辉", kind = "secret",
        icon = "Interface\\Icons\\Trade_BlackSmithing",
        mysteryHint = "砸进铁匠铺的修装费已成天文数字，但你的金库依旧富甲一方。",
        unit = "项条件", sourceDesc = "隐藏光辉：累计修装 >= 200 金且历史峰值财富 >= 2000 金",
        tiers = {
            {
                rank = 6, name = "千金散尽还复来", tagline = "两百金战损修装仍坐拥两千金库，豪气干云！",
                reqs = function(db, ctx)
                    local repG = math.floor(SumGoldCategory(db, { "repair" }, "out", ctx) / 10000)
                    local peakG = math.floor((ctx.peakCopper or 0) / 10000)
                    return {
                        { label = "累计修装花费", cur = repG, target = 200, unit = "金" },
                        { label = "历史财富峰值", cur = peakG, target = 2000, unit = "金" },
                    }
                end,
            },
        },
    },
    {
        id = "secret_fashion_icon", series = "光辉事迹", theme = "secret", cat = "光辉", kind = "secret",
        icon = "Interface\\Icons\\INV_Chest_Cloth_17",
        mysteryHint = "在幻化试衣间悉心收藏多套传世穿搭，衣橱外观亦已琳琅满目。",
        unit = "项条件", sourceDesc = "隐藏光辉：幻化试衣间保存 >= 5 套方案且外观收藏 >= 200 件",
        tiers = {
            {
                rank = 6, name = "艾泽风尚宗师", tagline = "五套传世穿搭与两百件外观，主城红毯头号主角！",
                reqs = function(_, ctx)
                    return {
                        { label = "幻化试衣间保存方案", cur = ctx.warband.outfits, target = 5, unit = "套" },
                        { label = "幻化衣橱已收藏外观", cur = ctx.wardrobe, target = 200, unit = "件" },
                    }
                end,
            },
        },
    },
}

Stamps.RegisterCatalog(CATALOG)
Stamps._H = nil
