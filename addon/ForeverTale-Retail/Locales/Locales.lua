-- ForeverTale: Bilingual Localization (zhCN default + full enUS + zhTW graceful fallback)

local _, AT = ...

local locale = (type(GetLocale) == "function" and GetLocale()) or "zhCN"

local EN = {
    -- Brand & Navigation
    ["艾泽拉斯永恒手账"] = "ForeverTale",
    ["艾泽拉斯永恒手账 · 正式服"] = "ForeverTale · Retail",
    ["行者小传"] = "Chronicle",
    ["赛季征途"] = "Season Journey",
    ["低保与金簿"] = "Vault & Ledger",
    ["藏品与怨念"] = "Wonders & Grudge",
    ["艾泽浮生录"] = "Azeroth Life",
    ["探索与成就"] = "Explore & Feats",
    ["战团族谱"] = "Warband Roster",
    ["核心"] = "CORE",
    ["★ 生成旅行手账卡片"] = "★ Share Travel Postcard",
    ["记随笔"] = "Add Note",
    ["设置"] = "Settings",

    -- Provenance Tiers
    ["L1 官方直读"] = "L1 Server API",
    ["L2 事件留档"] = "L2 Event Log",
    ["L3 算法推导"] = "L3 Algorithm",
    ["L1"] = "L1",
    ["L2"] = "L2",
    ["L3"] = "L3",
    ["L1+L2"] = "L1+L2",
    ["L1+L3"] = "L1+L3",
    ["L2+L3"] = "L2+L3",

    -- Archetypes
    ["大秘境稳健车头"] = "Mythic+ Keystone Leader",
    ["团本开荒铁人"] = "Raid Progression Veteran",
    ["独行地下堡旅人"] = "Solo Delve Explorer",
    ["竞技场决斗家"] = "Rated PvP Gladiator",
    ["坐骑执念收藏家"] = "Mount & Rare Collector",
    ["艾泽全图漫游者"] = "Azeroth Cartographer",
    ["商栈满勤达人"] = "Trading Post Regular",
    ["艾泽财富地精"] = "Azeroth Trade Mogul",
    ["艾泽拉斯新旅人"] = "Azeroth Wayfarer",

    -- Chapter 1: Chronicle
    ["冒险画像："] = "Archetype: ",
    ["大秘境评分"] = "Mythic+ Score",
    ["宏伟宝库 & 商栈"] = "Vault & Trading Post",
    ["藏品与圆梦"] = "Collections & Grudge",
    ["金库与燃金率"] = "Gold & Burn Rate",
    ["本周赛季速览（周四刷新）"] = "Weekly Snapshot (Resets Thu)",
    ["常驻野外足迹（排除主城）"] = "Top Wilderness Zones (Excl. Cities)",
    ["旅途高光与随笔时间轴"] = "Highlights & Notes Timeline",
    ["暂无野外足迹，前往非主城地图自动记录"] = "No wilderness time logged yet.",
    ["暂无高光记录，大秘境/低保/随笔/出货将自动留档"] = "No highlights yet. Runs, Vault, Grudge drops & notes log automatically.",

    -- Chapter 2: Season Journey
    ["大秘境轨迹"] = "Mythic+ Runs",
    ["团本开荒 & 地下堡"] = "Raids & Delves",
    ["评级 PvP"] = "Rated PvP",
    ["野外足迹与升级"] = "Zones & Leveling",
    ["8 地下城最高战绩与短板提分"] = "8-Dungeon Bests & Upgrade Targets",
    ["周度评分爬坡曲线"] = "Weekly Score Progression",
    ["8 地下城分数分布（首日 L1 直读）"] = "8-Dungeon Score Distribution (Day-1 L1)",
    ["黄金车队默契榜 TOP 5"] = "Golden Premade Synergy TOP 5",
    ["限时率与福地"] = "Timed Rate & Lucky Map",
    ["团本开荒韧性"] = "Raid Progression",
    ["地下堡 & 评级PvP"] = "Delves & Rated PvP",

    -- Chapter 3: Vault & Gold
    ["本周宏伟宝库 9 格状态（周四开奖）"] = "Weekly Great Vault (9 Slots)",
    ["低保领取客观实录（零主观臆测）"] = "Objective Vault Claim Log",
    ["赛季现金流归因（按交互场景精确记账）"] = "Attributed Seasonal Cashflow",
    ["团队副本"] = "Raids",
    ["大秘境"] = "Mythic+",
    ["地下堡"] = "Delves",
    ["未解锁"] = "Locked",
    ["低保装备采纳率"] = "Vault Gear Pick Rate",
    ["建档净收支"] = "Net Cashflow",
    ["开荒燃金率"] = "Raid/M+ Burn Rate",

    -- Chapter 4: Wonders & Grudge
    ["稀有掉落「怨念账本」（零假掉率，只记真实坚持）"] = "Rare Drop Grudge Ledger (Zero Fake Odds)",
    ["本周战团可刷 CD 提醒"] = "Weekly Warband Lockout Check",
    ["+ 新增追踪"] = "+ Track Rare",
    ["坐骑"] = "Mounts",
    ["幻化外观"] = "Transmog",
    ["战斗宠物"] = "Battle Pets",
    ["玩具箱"] = "Toys",
    ["本月商栈"] = "Traveler's Log",

    -- Chapter 5: Life
    ["名望与阵营"] = "Renown & Factions",
    ["野外足迹与作息"] = "Zones & Schedule",
    ["社交与轻量遭遇"] = "Life & War Mode",
    ["当前资料片主要阵营名望"] = "Major Faction Renown",
    ["在线作息热力图（每 2 小时活跃占比）"] = "24h Playtime Activity Heatmap",
    ["生涯生活趣闻总账"] = "Lifetime Adventure Trivia",
    ["轻量野外战争模式遭遇（可选开关）"] = "Lightweight Outdoor War Mode Log",

    -- Chapter 6: Explore & Achievements
    ["总成就点数"] = "Achievement Pts",
    ["全图探索成就"] = "World Exploration",
    ["当前地图缺口"] = "Current Zone Gap",
    ["自定义钉选"] = "Pinned Feats",
    ["全成就大类进度（O(1) 轻量接口汇总）"] = "Achievement Categories (O(1) Fast Summary)",
    ["自定义钉选成就墙（按需精确追踪）"] = "Pinned Achievements Wall",
    ["+ 钉选成就 ID"] = "+ Pin Feat ID",

    -- Chapter 7: Warband
    ["战团冲层车头"] = "Top M+ Pusher",
    ["低保全勤王"] = "Top Vault Earner",
    ["怨念刷本劳模"] = "Top Grudge Farmer",
    ["战团合库总资产"] = "Warband Total Gold",
    ["战团角色周常全景（每次登录角色自动静默同步）"] = "Warband Weekly Panoramic Roster",

    -- Postcard & HUD & Settings
    ["赛季战报手账"] = "Season Report Card",
    ["艾泽拉斯生涯手账"] = "Career Chronicle Card",
    ["纯净截图模式"] = "Clean Screenshot",
    ["退出纯净模式"] = "Show Controls",
    ["关闭"] = "Close",
    ["[随笔] "] = "[Note] ",
    ["艾泽拉斯旅途"] = "Journey across Azeroth",
    ["暂无足够数据"] = "Not enough data yet",
}

if locale == "enUS" or locale == "enGB" then
    AT.L = setmetatable(EN, {
        __index = function(_, key)
            return type(key) == "string" and key or tostring(key or "")
        end,
    })
end
