-- ForeverTale: 45-Line Multi-Tier Evolving Wax-Seal Stamp Book & Daily Story Engine (v2.0.0)
-- 100% real data: every single seal & tier is derived strictly from Blizzard official GetStatistic(),
-- Collections, Reputations, Professions, Heritage, or authentic ForeverTaleDB logs (zero fabrication).
-- Supports 5-tier wax visual evolution (Bronze -> Silver -> Gold -> Purple -> Legendary Ember-Gold),
-- Collector Star Mastery Rank, Detail Dossier drill-down, Cover wearing (max 3), and silent Tier-Up alerts.

local _, AC = ...
local L = AC.L

local Stamps = {}
AC.Stamps = Stamps

-- 5-Tier Wax Material Visual Palette (Rank 0 = Locked, 1 = Bronze, 2 = Silver, 3 = Gold, 4 = Purple, 5 = Legendary)
Stamps.TIER_VISUALS = {
    [0] = { key = "locked",    label = "未启封",   wax = { 0.22, 0.19, 0.16 }, border = { 0.28, 0.24, 0.19 }, halo = { 0.24, 0.20, 0.16 }, hex = "|cFF8A8070" },
    [1] = { key = "bronze",    label = "凡铜火漆", wax = { 0.72, 0.48, 0.30 }, border = { 0.78, 0.54, 0.34 }, halo = { 0.78, 0.52, 0.30 }, hex = "|cFFD49664" },
    [2] = { key = "silver",    label = "秘银火漆", wax = { 0.26, 0.76, 0.72 }, border = { 0.34, 0.86, 0.82 }, halo = { 0.28, 0.84, 0.80 }, hex = "|cFF56E4DC" },
    [3] = { key = "gold",      label = "鎏金火漆", wax = { 0.90, 0.70, 0.26 }, border = { 0.98, 0.80, 0.34 }, halo = { 0.96, 0.78, 0.30 }, hex = "|cFFF8D264" },
    [4] = { key = "purple",    label = "紫晶火漆", wax = { 0.64, 0.38, 0.92 }, border = { 0.76, 0.50, 0.98 }, halo = { 0.70, 0.44, 0.96 }, hex = "|cFFC88CFF" },
    [5] = { key = "legendary", label = "传世赤金", wax = { 0.98, 0.50, 0.16 }, border = { 1.00, 0.72, 0.26 }, halo = { 1.00, 0.56, 0.18 }, hex = "|cFFFFA242" },
}

-- Backward-compatible alias map for UI code referencing Stamps.WAX_COLORS
Stamps.WAX_COLORS = {
    bronze    = Stamps.TIER_VISUALS[1].wax,
    silver    = Stamps.TIER_VISUALS[2].wax,
    teal      = Stamps.TIER_VISUALS[2].wax,
    gold      = Stamps.TIER_VISUALS[3].wax,
    purple    = Stamps.TIER_VISUALS[4].wax,
    crimson   = Stamps.TIER_VISUALS[5].wax,
    legendary = Stamps.TIER_VISUALS[5].wax,
}

-- Collector Mastery Rank Ladder (based on total unlocked stars across all 45 lines)
Stamps.COLLECTOR_RANKS = {
    { minStars = 180, title = "永恒编年史传奇", rank = 5 },
    { minStars = 135, title = "传世火漆宗师",   rank = 5 },
    { minStars = 90,  title = "典藏火漆鉴赏家", rank = 4 },
    { minStars = 50,  title = "双陆风物行者",   rank = 3 },
    { minStars = 20,  title = "艾泽拉斯记事官", rank = 2 },
    { minStars = 0,   title = "初入艾泽集邮客", rank = 1 },
}

-- Legacy ID migration map (preserves equipped seals seamlessly from v2.0.0-alpha)
local LEGACY_ID_MAP = {
    mob_slayer_1000 = "mob_slayer",
    mob_slayer_5000 = "mob_slayer",
    gold_100        = "gold_wealth",
    gold_1000       = "gold_wealth",
    level_60_legend = "level_legend",
}

local ROMAN = { "I", "II", "III", "IV", "V" }

function Stamps.GetTierVisual(rank)
    return Stamps.TIER_VISUALS[rank or 0] or Stamps.TIER_VISUALS[0]
end

function Stamps.FormatStars(tierIdx, maxTier, rank)
    maxTier = math.max(1, maxTier or 5)
    tierIdx = math.max(0, math.min(maxTier, tierIdx or 0))
    local vis = Stamps.GetTierVisual(tierIdx > 0 and (rank or tierIdx) or 0)
    local lit = (tierIdx > 0) and (vis.hex .. string.rep("★", tierIdx) .. "|r") or ""
    local dim = (maxTier > tierIdx) and ("|cFF4A4236" .. string.rep("★", maxTier - tierIdx) .. "|r") or ""
    return lit .. dim
end

function Stamps.GetCollectorRank(earnedStars)
    earnedStars = earnedStars or 0
    for _, r in ipairs(Stamps.COLLECTOR_RANKS) do
        if earnedStars >= r.minStars then
            local vis = Stamps.GetTierVisual(r.rank)
            return {
                title = L[r.title],
                rank = r.rank,
                hex = vis.hex,
                border = vis.border,
            }
        end
    end
    local vis = Stamps.GetTierVisual(1)
    return { title = L["初入艾泽集邮客"], rank = 1, hex = vis.hex, border = vis.border }
end

local function GetCharDB(charKey)
    if AC.Analytics and AC.Analytics.GetCharacterDB then
        return AC.Analytics.GetCharacterDB(charKey)
    end
    return AC.db, true
end

local function ParseLeadNumber(raw)
    if AC.Profile and AC.Profile.ParseLeadNumber then
        return AC.Profile.ParseLeadNumber(raw)
    end
    return tonumber(tostring(raw or ""):match("%d+")) or 0
end

local function ParseMoneyCopper(raw)
    if AC.Profile and AC.Profile.ParseMoneyCopper then
        return AC.Profile.ParseMoneyCopper(raw)
    end
    return 0
end

local function FindOfficialStat(db, statId, keywords)
    local sp = db and db.serverProfile
    if not sp then return 0 end
    local best = 0
    if statId and type(sp.statMap) == "table" and sp.statMap[statId] ~= nil then
        local v = ParseLeadNumber(sp.statMap[statId])
        if v > best then best = v end
    end
    if type(keywords) == "table" and type(sp.statistics) == "table" then
        for _, st in ipairs(sp.statistics) do
            local nm = type(st.name) == "string" and st.name or ""
            if nm ~= "" then
                local low = nm:lower()
                for _, kw in ipairs(keywords) do
                    if nm:find(kw, 1, true) or low:find(kw:lower(), 1, true) then
                        local v = ParseLeadNumber(st.value)
                        if v > best then best = v end
                        break
                    end
                end
            end
        end
    end
    return best
end

local function SumOfficialStatIDs(db, ids)
    local sp = db and db.serverProfile
    if not sp or type(sp.statMap) ~= "table" then return 0 end
    local sum = 0
    for _, id in ipairs(ids) do
        if sp.statMap[id] ~= nil then
            sum = sum + ParseLeadNumber(sp.statMap[id])
        end
    end
    return sum
end

local function FindOfficialMoneyCopper(db, statId)
    local sp = db and db.serverProfile
    if not sp or type(sp.statMap) ~= "table" or not statId then return 0 end
    return ParseMoneyCopper(sp.statMap[statId])
end

local function SumGoldCategory(db, catNames, direction)
    local sum = 0
    for _, gl in ipairs((db and db.goldLedger) or {}) do
        local d = gl.deltaCopper or 0
        local okDir = (direction == "in" and d > 0) or (direction == "out" and d < 0)
        if okDir then
            local c = gl.category or ""
            for _, target in ipairs(catNames) do
                if c == target then
                    sum = sum + math.abs(d)
                    break
                end
            end
        end
    end
    return sum
end

local function SumCapitalSeconds(db)
    local sec = 0
    for _, zs in ipairs((db and db.zoneSessions) or {}) do
        if AC.IsCapitalCity and AC.IsCapitalCity(zs.mapId, zs.zone) then
            sec = sec + (zs.activeSeconds or 0)
        end
    end
    return sec
end

local function CountForeverZonesVisited(db)
    local foreverNames = {
        ["河林"] = true, ["Riverwood"] = true,
        ["海加尔山"] = true, ["Mount Hyjal"] = true, ["Hyjal"] = true,
        ["辛德拉"] = true, ["Cindara"] = true,
        ["泽风岛"] = true, ["Zephyr Isle"] = true,
    }
    local found = {}
    for _, zs in ipairs((db and db.zoneSessions) or {}) do
        if zs.zone and foreverNames[zs.zone] then
            found[zs.zone] = true
        end
    end
    local n = 0
    for _ in pairs(found) do n = n + 1 end
    return n
end

local function MaxProfessionRank(db)
    local sp = db and db.serverProfile
    local best = 0
    for _, pr in ipairs((sp and sp.professions) or {}) do
        local r = tonumber(pr.rank or pr.skillLevel or 0) or 0
        if r > best then best = r end
    end
    return best
end

local function CountHonoredReputations(db, minStanding)
    local sp = db and db.serverProfile
    local n = 0
    for _, rep in ipairs((sp and sp.reputations) or {}) do
        if (tonumber(rep.standing) or 0) >= (minStanding or 6) then
            n = n + 1
        end
    end
    return n
end

local function CountLiveSnapshots(db)
    local n = 0
    for _, snap in pairs((db and db.levelSnapshots) or {}) do
        if type(snap) == "table" and snap.slots and next(snap.slots) ~= nil then
            n = n + 1
        end
    end
    return n
end

local function CountCustomNotes(db)
    local n = 0
    for _, m in ipairs((db and db.milestones) or {}) do
        if m.type == "custom_note" then n = n + 1 end
    end
    return n
end

local function CountLocalDungeonRuns(db)
    local best = 0
    for _, rec in pairs((db and db.partyTime) or {}) do
        local c = rec.runs and #rec.runs or (rec.encounters or 0)
        if c > best then best = c end
    end
    return best
end

-- ============================================================================
-- 45 MULTI-TIER EVOLVING WAX-SEAL LINES (5 THEMES · 212 COLLECTIBLE TIERS)
-- Exact faithful implementation of wax_seal_progression_design.md
-- ============================================================================
Stamps.CATALOG = {
    -- ========================================================================
    -- 主题一：生活趣味 · 艾泽百态（18 条）
    -- ========================================================================
    {
        id = "drown_duck", series = "水下历险", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\Spell_Frost_SummonWaterElemental",
        unit = "次溺水", sourceDesc = "暴雪官方统计 #112（溺水死亡次数）",
        eval = function(db) return FindOfficialStat(db, 112, { "溺水", "drowning", "drowned" }) end,
        tiers = {
            { target = 1,  rank = 1, name = "呛水萌新",     tagline = "第一口艾泽拉斯湖水" },
            { target = 3,  rank = 2, name = "旱鸭子",       tagline = "游泳课正式挂科认证" },
            { target = 8,  rank = 3, name = "憋气挑战者",   tagline = "总以为还能再多潜三秒" },
            { target = 20, rank = 4, name = "深海沉石",     tagline = "穿着板甲下水的狠人" },
            { target = 50, rank = 5, name = "鱼人荣誉市民", tagline = "海底墓地常驻原住民" },
        },
    },
    {
        id = "gravity_fan", series = "重力实验", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\Spell_Magic_FeatherFall",
        unit = "次摔死", sourceDesc = "暴雪官方统计 #114（坠落死亡次数）",
        eval = function(db) return FindOfficialStat(db, 114, { "摔", "跌落", "坠落", "falling", "fall" }) end,
        tiers = {
            { target = 1,   rank = 1, name = "脚滑行者",     tagline = "少看了一眼脚下的悬崖" },
            { target = 5,   rank = 2, name = "地心引力粉",   tagline = "与大地保持亲密接触" },
            { target = 15,  rank = 3, name = "悬崖跳水家",   tagline = "千针石林电梯常客" },
            { target = 40,  rank = 4, name = "自由落体宗师", tagline = "每次抄近道都用脸刹车" },
            { target = 100, rank = 5, name = "牛顿代言人",   tagline = "用生命验证艾泽拉斯重力" },
        },
    },
    {
        id = "hogger_victim", series = "闪金噩梦", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\INV_Misc_MonsterClaw_03",
        unit = "次败于霍格", sourceDesc = "暴雪官方统计 #594（死于霍格次数）",
        eval = function(db) return FindOfficialStat(db, 594, { "霍格", "hogger" }) end,
        tiers = {
            { target = 1,  rank = 1, name = "初识豺狼王",   tagline = "艾尔文森林第一堂社会课" },
            { target = 3,  rank = 3, name = "霍格老熟人",   tagline = "打不过就叫上全村人来" },
            { target = 10, rank = 5, name = "豺狼王赞助商", tagline = "以身饲虎的闪金镇传奇" },
        },
    },
    {
        id = "fatigue_swimmer", series = "无尽之海", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\Spell_Shadow_DemonBreath",
        unit = "次疲劳亡", sourceDesc = "暴雪官方统计 #113（疲劳死亡次数）",
        eval = function(db) return FindOfficialStat(db, 113, { "疲劳", "fatigue" }) end,
        tiers = {
            { target = 1,  rank = 1, name = "越界泳者",   tagline = "好奇心带我游出了地图" },
            { target = 3,  rank = 3, name = "大洋漂流者", tagline = "非要亲眼看看世界尽头" },
            { target = 10, rank = 5, name = "迷雾航海家", tagline = "用蓝条丈量无尽之海" },
        },
    },
    {
        id = "roasted_hero", series = "烈火淬炼", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\Spell_Fire_LavaSpawn",
        unit = "次火/岩浆亡", sourceDesc = "暴雪官方统计 #115（火焰与岩浆死亡次数）",
        eval = function(db) return FindOfficialStat(db, 115, { "熔岩", "岩浆", "火焰", "灼烧", "lava", "fire" }) end,
        tiers = {
            { target = 1,  rank = 1, name = "初尝烈焰",     tagline = "帮队友试探了下岩浆温度" },
            { target = 5,  rank = 2, name = "铁板烧体验官", tagline = "站在火里输出就是高" },
            { target = 15, rank = 3, name = "黑石山烤肉王", tagline = "熔火之心自带孜然香气" },
            { target = 40, rank = 5, name = "炎魔试菜员",   tagline = "拉格纳罗斯看了都直呼内行" },
        },
    },
    {
        id = "graveyard_vip", series = "灵魂旅人", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\Spell_Holy_Resurrection",
        unit = "次阵亡", sourceDesc = "暴雪官方统计 #60（累计死亡总次数）",
        eval = function(db)
            local off = FindOfficialStat(db, 60, { "死亡总次数", "total deaths" })
            local loc = (db and db.summary and db.summary.totalDeaths) or 0
            return math.max(off, loc)
        end,
        tiers = {
            { target = 10,   rank = 1, name = "灵魂初离体", tagline = "第一次看清黑白色的世界" },
            { target = 50,   rank = 2, name = "墓地熟面孔", tagline = "跑尸路线已烂熟于心" },
            { target = 150,  rank = 3, name = "天使老朋友", tagline = "灵魂医者已经记住你名字" },
            { target = 400,  rank = 4, name = "跑尸马拉松", tagline = "倒下是为了更猛地站起" },
            { target = 1000, rank = 5, name = "不灭英灵",   tagline = "千死犹战的艾泽铁血老兵" },
        },
    },
    {
        id = "field_medic", series = "战地急救", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\INV_Misc_Bandage_12",
        unit = "次绷带", sourceDesc = "暴雪官方统计 #344（使用绷带次数）",
        eval = function(db) return FindOfficialStat(db, 344, { "绷带", "bandage" }) end,
        tiers = {
            { target = 15,   rank = 1, name = "急救学徒",     tagline = "打完怪顺手缠上一卷亚麻" },
            { target = 60,   rank = 2, name = "战地华佗",     tagline = "没有治疗也能靠自己续命" },
            { target = 200,  rank = 3, name = "绷带批发商",   tagline = "背包里永远留着一组丝绸" },
            { target = 600,  rank = 4, name = "木乃伊大师",   tagline = "浑身缠满符文布的狠角色" },
            { target = 1500, rank = 5, name = "艾泽白衣圣手", tagline = "一卷绷带救回半个团本" },
        },
    },
    {
        id = "hearth_addict", series = "旅店归途", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\INV_Misc_Rune_01",
        unit = "次炉石", sourceDesc = "暴雪官方统计 #353（使用炉石次数）",
        eval = function(db) return FindOfficialStat(db, 353, { "炉石", "hearthstone" }) end,
        tiers = {
            { target = 10,   rank = 1, name = "归心似箭",   tagline = "冒险再远也记得回家歇脚" },
            { target = 40,   rank = 2, name = "炉石成瘾",   tagline = "冷却一好就忍不住搓回城" },
            { target = 120,  rank = 3, name = "旅店亲儿子", tagline = "炉边位置永远为你留着" },
            { target = 350,  rank = 4, name = "传送门常客", tagline = "半小时一趟的铁杆老主顾" },
            { target = 1000, rank = 5, name = "时空归乡客", tagline = "这块石头已被你盘出包浆" },
        },
    },
    {
        id = "foodie_feast", series = "舌尖艾泽", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\INV_Misc_Food_14",
        unit = "次进食", sourceDesc = "暴雪官方统计 #347（食用食物次数）",
        eval = function(db) return FindOfficialStat(db, 347, { "进食", "食物", "food", "eaten" }) end,
        tiers = {
            { target = 20,   rank = 1, name = "路边野餐客",   tagline = "打完架先啃口烤野猪肉" },
            { target = 100,  rank = 2, name = "寻味行者",     tagline = "走遍南北品尝各地风味" },
            { target = 300,  rank = 3, name = "艾泽大胃王",   tagline = "行囊里一半空间都装着干粮" },
            { target = 1000, rank = 4, name = "铁炉堡食神",   tagline = "连矮人厨师都赞不绝口" },
            { target = 3000, rank = 5, name = "满汉全席宗师", tagline = "吃遍艾泽拉斯山珍海味" },
        },
    },
    {
        id = "tavern_drinker", series = "琼浆玉液", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\INV_Drink_07",
        unit = "次饮水", sourceDesc = "暴雪官方统计 #346（饮用饮料次数）",
        eval = function(db) return FindOfficialStat(db, 346, { "饮水", "饮料", "drink", "beverages" }) end,
        tiers = {
            { target = 20,   rank = 1, name = "清泉解渴客",   tagline = "空蓝坐地板是老玩家日常" },
            { target = 100,  rank = 2, name = "干杯不醉",     tagline = "蓝条不够，晨露泉水来凑" },
            { target = 300,  rank = 3, name = "水壶终结者",   tagline = "喝水的功夫比打怪还长" },
            { target = 1000, rank = 4, name = "法师老主顾",   tagline = "进本先喊一声：老板来组水" },
            { target = 3000, rank = 5, name = "饮尽永恒之井", tagline = "全艾泽拉斯的水源为你倾倒" },
        },
    },
    {
        id = "potion_chugger", series = "炼金狂饮", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\INV_Potion_54",
        unit = "瓶药水", sourceDesc = "暴雪官方统计 #345 + #923（药水与药剂消耗）",
        eval = function(db)
            local byId = SumOfficialStatIDs(db, { 345, 923 })
            local byKw = FindOfficialStat(db, nil, { "治疗药水", "药剂", "potion", "elixir" })
            return math.max(byId, byKw)
        end,
        tiers = {
            { target = 10,   rank = 1, name = "应急小瓶",     tagline = "关键时刻一口红蓝救大命" },
            { target = 40,   rank = 2, name = "吨吨吨药罐子", tagline = "炼金师最爱的稳定大客户" },
            { target = 150,  rank = 3, name = "合剂重度户",   tagline = "不开药剂绝不进首领房" },
            { target = 500,  rank = 4, name = "药池泡澡人",   tagline = "血管里流淌着猫鼬与泰坦" },
            { target = 1500, rank = 5, name = "炼金活体样本", tagline = "喝过的药水能装满半条运河" },
        },
    },
    {
        id = "wild_camper", series = "篝火露营", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\Spell_Fire_Fire",
        unit = "次露营", sourceDesc = "暴雪官方统计 #64222（野外露营次数）",
        eval = function(db) return FindOfficialStat(db, 64222, { "露营", "篝火", "campfire", "cooking fire" }) end,
        tiers = {
            { target = 3,   rank = 1, name = "荒野初宿",     tagline = "点起第一簇温暖旅途的篝火" },
            { target = 15,  rank = 2, name = "荒野露营家",   tagline = "四海为家，随处皆是营地" },
            { target = 50,  rank = 3, name = "星空守夜人",   tagline = "听着林风与柴火声入眠" },
            { target = 150, rank = 4, name = "篝火传道者",   tagline = "走到哪都能搭起温馨聚会点" },
            { target = 400, rank = 5, name = "艾泽荒野贝爷", tagline = "真正的野外生存传奇大师" },
        },
    },
    {
        id = "critter_bane", series = "萌物天敌", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\Ability_Hunter_Pet_Wolf",
        unit = "只小动物", sourceDesc = "暴雪官方统计 #108（击杀小动物数量）",
        eval = function(db) return FindOfficialStat(db, 108, { "小动物", "critter" }) end,
        tiers = {
            { target = 15,   rank = 1, name = "误伤路人",     tagline = "发誓那只兔子是自己撞上来的" },
            { target = 60,   rank = 2, name = "小动物克星",   tagline = "路过的松鼠纷纷连夜搬家" },
            { target = 200,  rank = 3, name = "草原清道夫",   tagline = "暴风城的老鼠见你绕道走" },
            { target = 600,  rank = 4, name = "生态毁灭者",   tagline = "顺劈斩之下无一只无辜生灵" },
            { target = 2000, rank = 5, name = "德鲁伊通缉犯", tagline = "塞纳里奥议会已对你发出警告" },
        },
    },
    {
        id = "quest_dropper", series = "潇洒断舍离", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\INV_Scroll_02",
        unit = "个放弃任务", sourceDesc = "暴雪官方统计 #94（放弃任务数量）",
        eval = function(db) return FindOfficialStat(db, 94, { "放弃的任务", "abandoned" }) end,
        tiers = {
            { target = 3,   rank = 1, name = "偶尔偷懒",     tagline = "这任务看着太远，下次再说" },
            { target = 12,  rank = 2, name = "优雅放弃大师", tagline = "护送任务谁爱做谁做" },
            { target = 35,  rank = 3, name = "任务筛选专家", tagline = "只做性价比最高的精选任务" },
            { target = 100, rank = 5, name = "断舍离宗师",   tagline = "任务栏永远保持清爽整洁" },
        },
    },
    {
        id = "emote_socialite", series = "社交达人", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\INV_Misc_Bell_01",
        unit = "次表情互动", sourceDesc = "暴雪官方统计（拥抱/大笑/欢呼/挥手汇总）",
        eval = function(db)
            local byId = SumOfficialStatIDs(db, { 1042, 1066, 1045, 1065, 1047, 1067 })
            local byKw = FindOfficialStat(db, nil, { "拥抱", "大笑", "欢呼", "挥手", "hug", "laugh", "cheer", "wave" })
            return math.max(byId, byKw)
        end,
        tiers = {
            { target = 15,   rank = 1, name = "礼貌行者",     tagline = "擦肩而过总不忘挥手致意" },
            { target = 60,   rank = 2, name = "酒馆气氛组",   tagline = "欢呼、大笑与拥抱样样精通" },
            { target = 200,  rank = 3, name = "艾泽社交悍匪", tagline = "走到哪都能和路人打成一片" },
            { target = 600,  rank = 4, name = "狂欢领舞者",   tagline = "主城广场最靓的互动风景线" },
            { target = 1500, rank = 5, name = "艾泽魅力之星", tagline = "用温暖表情点亮整片大陆" },
        },
    },
    {
        id = "angler_zen", series = "垂钓闲情", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\Trade_Fishing",
        unit = "条鱼获", sourceDesc = "暴雪官方统计 #1518（钓鱼捕获数量）",
        eval = function(db) return FindOfficialStat(db, 1518, { "钓鱼", "捕获的鱼", "fish caught", "fishing" }) end,
        tiers = {
            { target = 15,   rank = 1, name = "甩竿新人",     tagline = "安静看着浮标轻点水面" },
            { target = 60,   rank = 2, name = "艾泽钓鱼佬",   tagline = "打本哪有湖边垂钓香" },
            { target = 200,  rank = 3, name = "藏宝海湾常客", tagline = "每一片水域都留过你的鱼线" },
            { target = 700,  rank = 4, name = "荆棘谷钓王",   tagline = "海鲜大餐全靠自己一竿钓起" },
            { target = 2500, rank = 5, name = "纳特帕格传人", tagline = "传说连鱼群都会主动咬钩" },
        },
    },
    {
        id = "dust_breaker", series = "奥术拆解", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\INV_Enchant_Disenchant",
        unit = "件分解", sourceDesc = "暴雪官方统计 #181（附魔分解件数）",
        eval = function(db) return FindOfficialStat(db, 181, { "分解", "disenchant" }) end,
        tiers = {
            { target = 10,   rank = 1, name = "拆解学徒",     tagline = "第一次把绿装化作奇异之尘" },
            { target = 50,   rank = 2, name = "拆迁办主任",   tagline = "万物皆可化作附魔材料" },
            { target = 200,  rank = 3, name = "装备粉碎机",   tagline = "刷本蓝装全进你的附魔袋" },
            { target = 600,  rank = 4, name = "魔光提炼师",   tagline = "分解出的精华堆成一座小山" },
            { target = 2000, rank = 5, name = "万物归尘宗师", tagline = "手一挥，紫装也能瞬间化尘" },
        },
    },
    {
        id = "summon_taxi", series = "虚空专车", theme = "fun", cat = "趣味",
        icon = "Interface\\Icons\\Spell_Shadow_Twilight",
        unit = "次被召唤", sourceDesc = "暴雪官方统计 #2277（被术士召唤次数）",
        eval = function(db) return FindOfficialStat(db, 2277, { "被召唤", "summon" }) end,
        tiers = {
            { target = 1,  rank = 1, name = "初乘传送门",   tagline = "感谢术士大哥的一块灵魂碎片" },
            { target = 5,  rank = 2, name = "拉人专车 VIP", tagline = "跑本是什么？123 求拉门！" },
            { target = 20, rank = 3, name = "术士御用乘客", tagline = "全团最省鞋底的尊贵成员" },
            { target = 60, rank = 5, name = "虚空头等舱",   tagline = "双脚从不沾副本门口的土" },
        },
    },

    -- ========================================================================
    -- 主题二：山河行旅 · 探索藏品（9 条）
    -- ========================================================================
    {
        id = "mount_rider", series = "座驾图鉴", theme = "journey", cat = "旅途",
        icon = "Interface\\Icons\\Ability_Mount_WhiteTiger",
        unit = "匹坐骑", sourceDesc = "暴雪官方坐骑藏品库（已收藏数量）",
        eval = function(db)
            local m = db and db.serverProfile and db.serverProfile.collections and db.serverProfile.collections.mounts
            return (m and m.collected) or 0
        end,
        tiers = {
            { target = 1,  rank = 1, name = "初试鞍马",   tagline = "告别铁脚板，拥有人生第一匹座驾" },
            { target = 5,  rank = 2, name = "轻骑游侠",   tagline = "数匹爱驹轮换出街，回头率渐涨" },
            { target = 15, rank = 3, name = "策马奔腾",   tagline = "马厩渐满，南北双陆处处留蹄声" },
            { target = 35, rank = 4, name = "皇家御马官", tagline = "陆行珍奇尽入囊中，威仪赫赫" },
            { target = 60, rank = 5, name = "万骥之主",   tagline = "百骑朝宗，艾泽拉斯座驾活体图鉴" },
        },
    },
    {
        id = "pet_tamer", series = "萌宠同行", theme = "journey", cat = "旅途",
        icon = "Interface\\Icons\\INV_Box_PetCarrier_01",
        unit = "只战宠", sourceDesc = "暴雪官方小宠物藏品库（已收藏数量）",
        eval = function(db)
            local p = db and db.serverProfile and db.serverProfile.collections and db.serverProfile.collections.pets
            return (p and p.collected) or 0
        end,
        tiers = {
            { target = 1,  rank = 1, name = "首个伙伴",     tagline = "漫长旅途终于有了贴身小跟班" },
            { target = 5,  rank = 2, name = "萌宠铲屎官",   tagline = "走到哪身后都跟着欢快小脚印" },
            { target = 15, rank = 3, name = "暖心驯兽师",   tagline = "奇珍异兽皆愿随你周游世界" },
            { target = 35, rank = 4, name = "艾泽动物园长", tagline = "飞禽走兽龙宝宝一应俱全" },
            { target = 60, rank = 5, name = "万灵挚友",     tagline = "全艾泽拉斯小生灵的共同挚爱" },
        },
    },
    {
        id = "sky_flyer", series = "云端航旅", theme = "journey", cat = "旅途",
        icon = "Interface\\Icons\\Ability_Mount_Gryphon_01",
        unit = "次航行", sourceDesc = "暴雪官方统计 #349（乘坐飞行路线）与本地航旅记录",
        eval = function(db)
            local off = FindOfficialStat(db, 349, { "飞行路线", "flight paths" })
            local loc = (db and db.summary and db.summary.totalFlights) or 0
            return math.max(off, loc)
        end,
        tiers = {
            { target = 10,   rank = 1, name = "初乘狮鹫",     tagline = "第一次俯瞰艾泽拉斯壮丽山河" },
            { target = 40,   rank = 2, name = "云端常客",     tagline = "鸟点管理员见你直接免排队" },
            { target = 120,  rank = 3, name = "苍穹金卡会员", tagline = "双大陆航线闭着眼都能背出来" },
            { target = 350,  rank = 4, name = "御风使者",     tagline = "一半的冒险时光都在云端度过" },
            { target = 1000, rank = 5, name = "艾泽航空元老", tagline = "狮鹫与双足飞龙的终身荣誉机长" },
        },
    },
    {
        id = "quest_maniac", series = "使命必达", theme = "journey", cat = "旅途",
        icon = "Interface\\Icons\\INV_Misc_Note_01",
        unit = "项任务", sourceDesc = "暴雪官方完成任务总数与本地任务账本",
        eval = function(_, ctx) return ctx.quests or 0 end,
        tiers = {
            { target = 50,   rank = 1, name = "助人为乐",   tagline = "从新手村开始热心排忧解难" },
            { target = 200,  rank = 2, name = "旅途多面手", tagline = "南北营地到处传颂你的名号" },
            { target = 500,  rank = 3, name = "任务洁癖",   tagline = "视野所及不留一个黄色感叹号" },
            { target = 1000, rank = 4, name = "艾泽大忙人", tagline = "半个大陆的危机都由你化解" },
            { target = 1500, rank = 5, name = "博学者传奇", tagline = "亲历艾泽拉斯每一段史诗故事" },
        },
    },
    {
        id = "explorer_pioneer", series = "双陆勘探", theme = "journey", cat = "旅途",
        icon = "Interface\\Icons\\INV_Misc_Map_01",
        unit = "张制霸地图", sourceDesc = "暴雪官方 43 张双大陆探索成就进度",
        eval = function(_, ctx) return ctx.zoneExploreDone or 0 end,
        tiers = {
            { target = 1,  rank = 1, name = "初绘舆图",     tagline = "亲脚点亮第一张完整区域地图" },
            { target = 5,  rank = 2, name = "踏遍山河",     tagline = "地图迷雾在你脚下节节消散" },
            { target = 15, rank = 3, name = "勘探先锋",     tagline = "险峰荒漠皆曾印下你的足迹" },
            { target = 30, rank = 4, name = "制图大师",     tagline = "几乎踏遍东西双陆的每个角落" },
            { target = 43, rank = 5, name = "艾泽全图制霸", tagline = "双大陆 43 域无一寸未至之地！" },
        },
    },
    {
        id = "forever_pioneer", series = "无限新境", theme = "journey", cat = "旅途",
        icon = "Interface\\Icons\\Spell_Arcane_PortalStormWind",
        unit = "张无限新图", sourceDesc = "ForeverTale 无限服 4 大专属新图足迹记录",
        eval = function(db) return CountForeverZonesVisited(db) end,
        tiers = {
            { target = 1, rank = 1, name = "新境初探",     tagline = "迈出踏入无限服专属疆域第一步" },
            { target = 2, rank = 2, name = "秘境漫游者",   tagline = "穿梭于经典之外的全新传奇之地" },
            { target = 3, rank = 3, name = "无限开拓者",   tagline = "几乎领略所有无限服原创风貌" },
            { target = 4, rank = 5, name = "无限全境先驱", tagline = "河林、海加尔、辛德拉、泽风全踏破！" },
        },
    },
    {
        id = "time_traveler", series = "时光印记", theme = "journey", cat = "旅途",
        icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
        unit = "级快照", sourceDesc = "时光试衣镜已实拍等级装备快照数",
        eval = function(db) return CountLiveSnapshots(db) end,
        tiers = {
            { target = 3,  rank = 1, name = "初留剪影",     tagline = "用时光试衣镜定格最初的模样" },
            { target = 10, rank = 2, name = "时光摄影师",   tagline = "一路换装成长均有影像可循" },
            { target = 25, rank = 3, name = "编年档案员",   tagline = "翻开相册就是半部青春冒险史" },
            { target = 45, rank = 4, name = "变装收藏家",   tagline = "从绿装新手到紫装战神的蜕变" },
            { target = 60, rank = 5, name = "满级全卷宗师", tagline = "完整封存 1->60 级每一级容颜！" },
        },
    },
    {
        id = "chronicler_pen", series = "旅途笔墨", theme = "journey", cat = "旅途",
        icon = "Interface\\Icons\\INV_Feather_07",
        unit = "条随笔", sourceDesc = "ForeverTale 个人手账随笔记录数",
        eval = function(db) return CountCustomNotes(db) end,
        tiers = {
            { target = 1,   rank = 1, name = "落笔初章",   tagline = "写下艾泽拉斯旅行手账第一句话" },
            { target = 5,   rank = 2, name = "旅途随笔客", tagline = "把沿途奇遇与心情悄悄记进本子" },
            { target = 15,  rank = 3, name = "游记作家",   tagline = "字里行间皆是鲜活的冒险回忆" },
            { target = 40,  rank = 4, name = "编年史书吏", tagline = "你的手账已成为一部厚重长卷" },
            { target = 100, rank = 5, name = "传世说书人", tagline = "百篇随笔铸就独一无二的魔兽人生" },
        },
    },
    {
        id = "capital_citizen", series = "主城情怀", theme = "journey", cat = "旅途",
        icon = "Interface\\Icons\\INV_Misc_Key_14",
        unit = "小时驻城", sourceDesc = "ForeverTale 主城驻足时长累计",
        eval = function(db) return math.floor(SumCapitalSeconds(db) / 3600) end,
        tiers = {
            { target = 3,   rank = 1, name = "进城赶集",     tagline = "学技能、逛拍卖、看看繁华主城" },
            { target = 15,  rank = 2, name = "主城老居民",   tagline = "银行门口与邮箱旁的常驻嘉宾" },
            { target = 50,  rank = 3, name = "广场守望者",   tagline = "看着一批批冒险者来来往往" },
            { target = 150, rank = 4, name = "城邦元老",     tagline = "主城每一块石板都熟悉你的脚步" },
            { target = 400, rank = 5, name = "永恒发呆之王", tagline = "在主城挂机也是一种修行艺术" },
        },
    },

    -- ========================================================================
    -- 主题三：沙场荣耀 · 试炼成长（8 条）
    -- ========================================================================
    {
        id = "level_legend", series = "成长加冕", theme = "glory", cat = "荣耀",
        icon = "Interface\\Icons\\INV_Crown_01",
        unit = "级", sourceDesc = "角色当前最高等级",
        eval = function(_, ctx) return ctx.level or 1 end,
        tiers = {
            { target = 10, rank = 1, name = "初出茅庐", tagline = "告别新手试炼，真正步入世界" },
            { target = 25, rank = 2, name = "崭露头角", tagline = "天赋初成，开始闯荡经典副本" },
            { target = 40, rank = 3, name = "铁马半途", tagline = "四十不惑，迎来中阶征程里程碑" },
            { target = 50, rank = 4, name = "艾泽老兵", tagline = "历经南北洗礼，巅峰近在咫尺" },
            { target = 60, rank = 5, name = "六十加冕", tagline = "满级并非终点，史诗才刚刚启幕" },
        },
    },
    {
        id = "mob_slayer", series = "百战斩妖", theme = "glory", cat = "荣耀",
        icon = "Interface\\Icons\\Ability_Warrior_Cleave",
        unit = "次击杀", sourceDesc = "暴雪官方统计 #107（击杀怪物总数）",
        eval = function(db)
            local off = FindOfficialStat(db, 107, { "杀死怪物总数", "total kills" })
            local loc = (db and db.summary and db.summary.totalKills) or 0
            return math.max(off, loc)
        end,
        tiers = {
            { target = 200,   rank = 1, name = "初试锋芒",   tagline = "手中兵器初染荒野敌酋之血" },
            { target = 1000,  rank = 2, name = "千斩修罗",   tagline = "手起刀落，扫平一路宵小" },
            { target = 5000,  rank = 3, name = "艾泽割草机", tagline = "所过之处如秋风扫落叶" },
            { target = 20000, rank = 4, name = "战场收割者", tagline = "魔物闻你名号便已望风而逃" },
            { target = 50000, rank = 5, name = "万敌斩传奇", tagline = "五万斩获铸就艾泽拉斯杀神威名" },
        },
    },
    {
        id = "boss_hunter", series = "首领克星", theme = "glory", cat = "荣耀",
        icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
        unit = "位经典首领", sourceDesc = "暴雪官方 [消灭首领] 30 位首领战利品墙",
        eval = function(_, ctx) return ctx.bossesSlain or 0 end,
        tiers = {
            { target = 1,  rank = 1, name = "首杀破冰",     tagline = "在战利品墙刻下第一位强敌之名" },
            { target = 5,  rank = 2, name = "副本猎手",     tagline = "五人地下城尾王相继伏诛" },
            { target = 12, rank = 3, name = "强敌终结者",   tagline = "半壁经典首领已成你的手下败将" },
            { target = 20, rank = 4, name = "屠龙先锋",     tagline = "连顶级团本巨擘也难挡你的锋芒" },
            { target = 30, rank = 5, name = "全首领大满贯", tagline = "30 位经典与无限服首领全数征服！" },
        },
    },
    {
        id = "dungeon_crawler", series = "地下城行者", theme = "glory", cat = "荣耀",
        icon = "Interface\\Icons\\INV_Misc_Key_03",
        unit = "次下本", sourceDesc = "暴雪官方统计 #932（进入地下城次数）",
        eval = function(db)
            local off = FindOfficialStat(db, 932, { "进入地下城", "dungeons entered" })
            local loc = CountLocalDungeonRuns(db)
            return math.max(off, loc)
        end,
        tiers = {
            { target = 3,   rank = 1, name = "初探地城",     tagline = "五人同心，迈入幽暗副本大门" },
            { target = 15,  rank = 2, name = "地下城老司机", tagline = "哪波怪会巡逻都印在脑子里" },
            { target = 50,  rank = 3, name = "钥匙大师",     tagline = "各大五人本就像回自家后院" },
            { target = 150, rank = 4, name = "副本常青树",   tagline = "带新带团永不缺席的可靠战力" },
            { target = 400, rank = 5, name = "地城活地图",   tagline = "闭着眼也能指挥全队速通" },
        },
    },
    {
        id = "dungeon_wipe_vet", series = "百折不挠", theme = "glory", cat = "荣耀",
        icon = "Interface\\Icons\\Ability_Creature_Cursed_02",
        unit = "次本内亡", sourceDesc = "暴雪官方统计 #321（地下城阵亡次数）",
        eval = function(db) return FindOfficialStat(db, 321, { "在地下城中死亡", "dungeon deaths" }) end,
        tiers = {
            { target = 3,   rank = 1, name = "初尝团灭",     tagline = "交点学费才懂副本的险恶" },
            { target = 15,  rank = 2, name = "灭团抗压王",   tagline = "跑尸路上心态稳如泰山" },
            { target = 50,  rank = 3, name = "开荒硬骨头",   tagline = "灭了五十次依然不散的真硬汉" },
            { target = 150, rank = 4, name = "铁血开荒团长", tagline = "每一次团灭都是首杀的铺垫" },
            { target = 400, rank = 5, name = "不屈战魂",     tagline = "千锤百炼方成团本定海神针" },
        },
    },
    {
        id = "gear_collector", series = "神兵宝库", theme = "glory", cat = "荣耀",
        icon = "Interface\\Icons\\INV_Chest_Plate06",
        unit = "件蓝/紫装", sourceDesc = "ForeverTale 兵器库精良/史诗以上装备记录",
        eval = function(db)
            local n = 0
            for _, g in pairs((db and db.gearCatalog) or {}) do
                if (g.quality or 0) >= 3 then n = n + 1 end
            end
            return n
        end,
        tiers = {
            { target = 3,   rank = 1, name = "初获蓝装",   tagline = "换下绿装，感受精良装备的质变" },
            { target = 12,  rank = 2, name = "装备达人",   tagline = "一身蓝光渐成旅途可靠依仗" },
            { target = 35,  rank = 3, name = "百兵藏家",   tagline = "仓库与背包里尽是心爱名器" },
            { target = 80,  rank = 4, name = "军械库统帅", tagline = "从经典蓝装到紫装神兵琳琅满目" },
            { target = 160, rank = 5, name = "传世神兵主", tagline = "你的装备史就是一部怀旧服兵器志" },
        },
    },
    {
        id = "heritage_spark", series = "薪火传承", theme = "glory", cat = "荣耀",
        icon = "Interface\\Icons\\Achievement_General",
        unit = "点传承", sourceDesc = "战网共享 65 点无限服传承进度",
        eval = function(_, ctx) return ctx.legacyPoints or 0 end,
        tiers = {
            { target = 1,  rank = 1, name = "薪火初燃",     tagline = "点亮战网第一枚无限传承石" },
            { target = 8,  rank = 2, name = "传承行者",     tagline = "六大支柱渐次闪耀微光" },
            { target = 20, rank = 3, name = "薪火执灯人",   tagline = "跨越职业与专业的深度沉淀" },
            { target = 40, rank = 4, name = "无限服典范",   tagline = "全服屈指可数的传承大宗师" },
            { target = 65, rank = 5, name = "永恒薪火圆满", tagline = "65 枚传承星盘全部点亮加冕！" },
        },
    },
    {
        id = "craft_master", series = "匠魂巧手", theme = "glory", cat = "荣耀",
        icon = "Interface\\Icons\\Trade_Engineering",
        unit = "点专业技能", sourceDesc = "主专业最高技能等级（满级 300）",
        eval = function(db) return MaxProfessionRank(db) end,
        tiers = {
            { target = 75,  rank = 1, name = "匠人学徒",   tagline = "拜师学艺，初窥专业制造门径" },
            { target = 150, rank = 2, name = "熟练工匠",   tagline = "自给自足，开始帮朋友做装备" },
            { target = 225, rank = 3, name = "专业专家",   tagline = "精雕细琢，技艺已具大师气象" },
            { target = 275, rank = 4, name = "宗师候补",   tagline = "离怀旧服专业巅峰仅差临门一脚" },
            { target = 300, rank = 5, name = "艾泽大宗师", tagline = "满级 300 宗师，招牌响彻主城！" },
        },
    },

    -- ========================================================================
    -- 主题四：财富商道 · 地精风云（5 条）
    -- ========================================================================
    {
        id = "gold_wealth", series = "金库霸主", theme = "wealth", cat = "财富",
        icon = "Interface\\Icons\\INV_Misc_Coin_01",
        unit = "金峰值", sourceDesc = "暴雪官方历史最高持有金币 #334 与金库峰值",
        eval = function(_, ctx) return math.floor((ctx.peakCopper or 0) / 10000) end,
        tiers = {
            { target = 10,    rank = 1, name = "初有积蓄",     tagline = "告别按铜板算账的清贫日子" },
            { target = 100,   rank = 2, name = "小马梦圆",     tagline = "身价破百，第一匹坐骑稳了！" },
            { target = 500,   rank = 3, name = "艾泽中产",     tagline = "合剂修理随心花，旅途从容不迫" },
            { target = 2000,  rank = 4, name = "千金大亨",     tagline = "千金马轻松拿下，富甲一方" },
            { target = 10000, rank = 5, name = "藏宝海湾财阀", tagline = "万金加身，地精亲王见你都要行礼" },
        },
    },
    {
        id = "ah_goblin", series = "拍卖巨擘", theme = "wealth", cat = "财富",
        icon = "Interface\\Icons\\INV_Misc_Coin_02",
        unit = "金拍卖入账", sourceDesc = "暴雪官方统计 #919 与本地拍卖行入账",
        eval = function(db)
            local offG = math.floor(FindOfficialMoneyCopper(db, 919) / 10000)
            local locG = math.floor(SumGoldCategory(db, { "ah", "auction" }, "in") / 10000)
            return math.max(offG, locG)
        end,
        tiers = {
            { target = 10,   rank = 1, name = "首次出货",     tagline = "把多余材料变成叮当作响的金币" },
            { target = 50,   rank = 2, name = "拍卖行地精",   tagline = "时间就是金钱，我的朋友！" },
            { target = 250,  rank = 3, name = "商海弄潮儿",   tagline = "摸透了全服物价的涨跌节奏" },
            { target = 1000, rank = 4, name = "拍卖行大鳄",   tagline = "一人撑起半个品类的市场供应" },
            { target = 5000, rank = 5, name = "华尔街之狼",   tagline = "金币如潮水般涌入你的信箱" },
        },
    },
    {
        id = "ah_tycoon_trades", series = "交易奇才", theme = "wealth", cat = "财富",
        icon = "Interface\\Icons\\INV_Box_02",
        unit = "笔拍卖成交", sourceDesc = "暴雪官方统计 #329 + #330（拍卖行买卖笔数）",
        eval = function(db) return SumOfficialStatIDs(db, { 329, 330 }) end,
        tiers = {
            { target = 10,   rank = 1, name = "试水市集",     tagline = "开始学会逛拍卖行淘便宜货" },
            { target = 50,   rank = 2, name = "拍卖操盘手",   tagline = "低买高卖深谙商道精髓" },
            { target = 200,  rank = 3, name = "贸易枢纽",     tagline = "邮箱里永远排着长队等待收款" },
            { target = 600,  rank = 4, name = "商业巨头",     tagline = "拍卖师早已把你列为头号贵宾" },
            { target = 2000, rank = 5, name = "地精名誉会长", tagline = "两千笔成交写就商业传奇" },
        },
    },
    {
        id = "vendor_cleaner", series = "清空行囊", theme = "wealth", cat = "财富",
        icon = "Interface\\Icons\\INV_Misc_Bag_08",
        unit = "金卖店收入", sourceDesc = "暴雪官方统计 #921 与本地卖店入账",
        eval = function(db)
            local offG = math.floor(FindOfficialMoneyCopper(db, 921) / 10000)
            local locG = math.floor(SumGoldCategory(db, { "vendor" }, "in") / 10000)
            return math.max(offG, locG)
        end,
        tiers = {
            { target = 5,    rank = 1, name = "勤俭持家",     tagline = "每一件灰色垃圾都不舍得丢弃" },
            { target = 30,   rank = 2, name = "杂货店大客户", tagline = "清完一包灰装换满袋亮闪银币" },
            { target = 120,  rank = 3, name = "拾荒致富家",   tagline = "积少成多，靠卖店也能攒出小马" },
            { target = 400,  rank = 4, name = "商人好伙伴",   tagline = "各地杂货商靠收你的货发了大财" },
            { target = 1500, rank = 5, name = "艾泽废品大王", tagline = "垃圾堆里淘出黄金帝国" },
        },
    },
    {
        id = "smith_vip", series = "铁匠贵宾", theme = "wealth", cat = "财富",
        icon = "Interface\\Icons\\Trade_BlackSmithing",
        unit = "金修装", sourceDesc = "ForeverTale 累计装备修理开销",
        eval = function(db) return math.floor(SumGoldCategory(db, { "repair" }, "out") / 10000) end,
        tiers = {
            { target = 2,   rank = 1, name = "轻擦装甲",     tagline = "偶有磨损，找铁匠敲两锤" },
            { target = 15,  rank = 2, name = "铁匠铺 VIP",   tagline = "你的修理费养活了半条铁匠街" },
            { target = 60,  rank = 3, name = "铠甲粉碎者",   tagline = "开荒灭到红装是家常便饭" },
            { target = 200, rank = 4, name = "铁砧首席股东", tagline = "全主城铁匠见你进门集体起立" },
            { target = 600, rank = 5, name = "战损荣誉勋章", tagline = "每一枚修理金币都是血战的见证" },
        },
    },

    -- ========================================================================
    -- 主题五：江湖情义 · 同袍恩怨（5 条）
    -- ========================================================================
    {
        id = "tavern_popular", series = "酒馆同袍", theme = "social", cat = "社交",
        icon = "Interface\\Icons\\INV_Drink_05",
        unit = "位副本战友", sourceDesc = "ForeverTale 同行战友录累计同袍人数",
        eval = function(db)
            local n = 0
            for _ in pairs((db and db.partyTime) or {}) do n = n + 1 end
            return n
        end,
        tiers = {
            { target = 3,   rank = 1, name = "初遇队友",   tagline = "孤身旅途迎来了并肩的伙伴" },
            { target = 15,  rank = 2, name = "酒馆人气王", tagline = "四海之内皆同袍，处处遇熟人" },
            { target = 50,  rank = 3, name = "艾泽万事通", tagline = "无论进哪个本都能碰到老战友" },
            { target = 120, rank = 4, name = "阵营名宿",   tagline = "走遍主城频频触发故人重逢" },
            { target = 300, rank = 5, name = "传奇号召者", tagline = "三百同袍共谱一段艾泽佳话" },
        },
    },
    {
        id = "blood_brother", series = "铁杆羁绊", theme = "social", cat = "社交",
        icon = "Interface\\Icons\\INV_Banner_03",
        unit = "次同队", sourceDesc = "与单名战友最高同队/共战次数",
        eval = function(db)
            local best = 0
            for _, rec in pairs((db and db.partyTime) or {}) do
                local c = rec.runs and #rec.runs or (rec.encounters or 0)
                if c > best then best = c end
            end
            return best
        end,
        tiers = {
            { target = 2,  rank = 1, name = "再续前缘",     tagline = "有缘千里来相会，再次并肩" },
            { target = 5,  rank = 2, name = "过命之交",     tagline = "默契配合，一个眼神就懂走位" },
            { target = 12, rank = 3, name = "固定车队铁角", tagline = "副本路上最值得托付后背的人" },
            { target = 30, rank = 4, name = "异姓手足",     tagline = "三十度春秋共战，情比金坚" },
            { target = 60, rank = 5, name = "永恒战友羁绊", tagline = "魔兽世界最好的装备，是身边的你" },
        },
    },
    {
        id = "reputation_exalted", series = "声名远播", theme = "social", cat = "社交",
        icon = "Interface\\Icons\\INV_Jewelry_Talisman_07",
        unit = "个尊敬阵营", sourceDesc = "暴雪官方声望达到尊敬及以上的阵营数",
        eval = function(db) return CountHonoredReputations(db, 6) end,
        tiers = {
            { target = 1,  rank = 1, name = "初获信赖",     tagline = "赢得首个艾泽拉斯阵营的敬意" },
            { target = 3,  rank = 2, name = "名望显赫",     tagline = "四方势力皆奉你为座上宾" },
            { target = 6,  rank = 3, name = "外交大使",     tagline = "南北阵营处处通行无阻" },
            { target = 10, rank = 5, name = "艾泽万邦敬仰", tagline = "十大阵营共颂你的不朽功绩" },
        },
    },
    {
        id = "blood_feud", series = "江湖恩怨", theme = "social", cat = "社交",
        icon = "Interface\\Icons\\Ability_Rogue_Ambush",
        unit = "位野外宿敌", sourceDesc = "ForeverTale 江湖恩怨录宿敌人数",
        eval = function(db)
            local n = 0
            for _ in pairs((db and db.rivals) or {}) do n = n + 1 end
            return n
        end,
        tiers = {
            { target = 1,  rank = 1, name = "冤家路窄",     tagline = "第一笔野外恩怨已记入小本本" },
            { target = 5,  rank = 3, name = "江湖风云客",   tagline = "野外狭路相逢，恩怨渐成传奇" },
            { target = 20, rank = 5, name = "悬赏档案官",   tagline = "半个敌对阵营都在你的雷达名单里" },
        },
    },
    {
        id = "sweet_revenge", series = "快意恩仇", theme = "social", cat = "社交",
        icon = "Interface\\Icons\\INV_Sword_04",
        unit = "次雪耻", sourceDesc = "野外成功反杀通缉宿敌的复仇人数",
        eval = function(db)
            local n = 0
            for _, rv in pairs((db and db.rivals) or {}) do
                if (rv.kills or 0) > 0 and (rv.deaths or 0) > 0 then n = n + 1 end
            end
            return n
        end,
        tiers = {
            { target = 1,  rank = 1, name = "初雪前耻",     tagline = "君子报仇，绝不隔夜，盖下翠绿章" },
            { target = 5,  rank = 3, name = "快意恩仇",     tagline = "悬赏令上的名字被一个个亲手划掉" },
            { target = 15, rank = 5, name = "荒野复仇传说", tagline = "敌对阵营暗传：千万别在野外惹这位" },
        },
    },
}

local STAMP_BY_ID = {}
for _, s in ipairs(Stamps.CATALOG) do
    STAMP_BY_ID[s.id] = s
end

local function CanonicalizeStampId(id)
    if not id then return nil end
    local mapped = LEGACY_ID_MAP[id] or id
    return STAMP_BY_ID[mapped] and mapped or nil
end

local function MigrateEquippedList(db)
    if not db or type(db.equippedStamps) ~= "table" then return end
    local clean, seen = {}, {}
    for _, rawId in ipairs(db.equippedStamps) do
        local cid = CanonicalizeStampId(rawId)
        if cid and not seen[cid] and #clean < 3 then
            seen[cid] = true
            table.insert(clean, cid)
        end
    end
    db.equippedStamps = clean
end

-- Evaluate all 45 evolving seal lines & total Star Mastery for charKey
function Stamps.EvaluateAll(charKey)
    local db, isLive = GetCharDB(charKey)
    MigrateEquippedList(db)

    local ov = AC.Analytics and AC.Analytics.GetOverview and AC.Analytics.GetOverview(charKey) or {}
    local leg = AC.Analytics and AC.Analytics.GetAccountLegacyProgress and AC.Analytics.GetAccountLegacyProgress("all") or {}
    local ls = leg.summary or {}
    local ins = (AC.Profile and AC.Profile.GetCareerInsights) and AC.Profile.GetCareerInsights(charKey, "daily") or {}

    local bossesSlain = 0
    for _, b in ipairs(ins.bosses or {}) do
        if (b.kills or 0) > 0 then bossesSlain = bossesSlain + 1 end
    end

    local peakCopper = (db and db.summary and db.summary.peakMoneyCopper) or 0
    local curCopper = (ov and ov.moneyCopper) or (db and db.summary and db.summary.lastMoney) or 0
    local offPeak = FindOfficialMoneyCopper(db, 334)
    if curCopper > peakCopper then peakCopper = curCopper end
    if offPeak > peakCopper then peakCopper = offPeak end

    local ctx = {
        level = ov.level or (db and db.summary and db.summary.currentLevel) or 1,
        quests = ov.totalQuests or ov.questsCompleted or 0,
        zoneExploreDone = ls.zoneExploreCompleted or 0,
        legacyPoints = ls.legacyPointsCompleted or ls.completed or 0,
        bossesSlain = bossesSlain,
        peakCopper = peakCopper,
    }

    local equippedSet = {}
    for _, id in ipairs((db and db.equippedStamps) or {}) do equippedSet[id] = true end

    local results = {}
    local unlockedCount = 0
    local maxedCount = 0
    local earnedStars = 0
    local totalStars = 0

    for _, def in ipairs(Stamps.CATALOG) do
        local cur = 0
        local ok, val = pcall(def.eval, db, ctx)
        if ok and type(val) == "number" then cur = math.max(0, math.floor(val)) end

        local tiers = def.tiers or {}
        local maxTier = #tiers
        totalStars = totalStars + maxTier

        local curTierIdx = 0
        for ti, td in ipairs(tiers) do
            if cur >= td.target then
                curTierIdx = ti
            end
        end

        local unlocked = curTierIdx > 0
        local isMaxed = (curTierIdx >= maxTier) and (maxTier > 0)
        if unlocked then unlockedCount = unlockedCount + 1 end
        if isMaxed then maxedCount = maxedCount + 1 end
        earnedStars = earnedStars + curTierIdx

        local activeDef = unlocked and tiers[curTierIdx] or tiers[1]
        local nextDef = (not isMaxed) and tiers[curTierIdx + 1] or nil
        local prevTarget = unlocked and tiers[curTierIdx].target or 0
        local nextTarget = nextDef and nextDef.target or (tiers[maxTier] and tiers[maxTier].target or 1)

        -- Overall progress toward next tier (0..100)
        local nextPct = 100
        if nextDef then
            local span = math.max(1, nextTarget - prevTarget)
            local gained = math.max(0, cur - prevTarget)
            -- Use absolute cur/nextTarget for Tier 1, and smooth step progress for Tier 2+
            nextPct = (curTierIdx == 0)
                and math.min(99, math.floor((cur / math.max(1, nextTarget)) * 100 + 0.5))
                or math.min(99, math.floor((gained / span) * 100 + 0.5))
        end

        local visRank = unlocked and (activeDef.rank or curTierIdx) or 0
        local vis = Stamps.GetTierVisual(visRank)

        -- Pre-build localized tier ladder for the clickable Detail Dossier modal!
        local tierLadder = {}
        for ti, td in ipairs(tiers) do
            local tVis = Stamps.GetTierVisual(td.rank or ti)
            table.insert(tierLadder, {
                index = ti,
                roman = ROMAN[ti] or tostring(ti),
                rank = td.rank or ti,
                rankLabel = L[tVis.label],
                hex = tVis.hex,
                wax = tVis.wax,
                border = tVis.border,
                target = td.target,
                name = L[td.name],
                tagline = L[td.tagline],
                done = cur >= td.target,
                isCurrentNext = (ti == curTierIdx + 1),
            })
        end

        table.insert(results, {
            id = def.id,
            series = L[def.series],
            theme = def.theme,
            cat = L[def.cat],
            icon = def.icon,
            unit = L[def.unit],
            sourceDesc = L[def.sourceDesc],
            cur = cur,
            -- Active tier display fields (backward compatible with v2.0.0 callers!)
            name = L[activeDef.name],
            tagline = L[activeDef.tagline],
            tier = curTierIdx,
            maxTier = maxTier,
            rank = visRank,
            rankLabel = L[vis.label],
            wax = vis.key,
            waxRGB = vis.wax,
            borderRGB = vis.border,
            haloRGB = vis.halo,
            hex = vis.hex,
            starsText = Stamps.FormatStars(curTierIdx, maxTier, visRank),
            unlocked = unlocked,
            isMaxed = isMaxed,
            target = nextTarget,
            nextName = nextDef and L[nextDef.name] or nil,
            nextRemaining = nextDef and math.max(0, nextTarget - cur) or 0,
            pct = nextPct,
            equipped = unlocked and (equippedSet[def.id] == true) or false,
            tiers = tierLadder,
        })
    end

    -- Default sort: equipped first -> unlocked (highest rank, then closest to next tier) -> locked (closest to Tier 1)
    table.sort(results, function(a, b)
        if a.equipped ~= b.equipped then return a.equipped end
        if a.unlocked ~= b.unlocked then return a.unlocked end
        if a.unlocked and b.unlocked then
            if a.rank ~= b.rank then return a.rank > b.rank end
            if a.tier ~= b.tier then return a.tier > b.tier end
            if a.pct ~= b.pct then return a.pct > b.pct end
        else
            if a.pct ~= b.pct then return a.pct > b.pct end
        end
        return a.id < b.id
    end)

    return {
        stamps = results,
        unlocked = unlockedCount,
        maxed = maxedCount,
        total = #Stamps.CATALOG,
        earnedStars = earnedStars,
        totalStars = totalStars,
        collectorRank = Stamps.GetCollectorRank(earnedStars),
        isLive = isLive,
    }
end

-- Check for newly earned or upgraded wax-seal tiers (silent baseline seed on first run; zero login spam!)
function Stamps.CheckTierUps(silentSeed)
    if not AC.db then return {} end
    local isFirstSeed = (type(AC.db.stampTiers) ~= "table")
    AC.db.stampTiers = AC.db.stampTiers or {}

    local eval = Stamps.EvaluateAll(AC.charKey)
    local upgraded = {}
    for _, s in ipairs(eval.stamps or {}) do
        local prev = AC.db.stampTiers[s.id]
        if prev == nil then
            -- First time seeing this seal: silently seed baseline so existing players never get spammed
            AC.db.stampTiers[s.id] = s.tier
        elseif s.tier > prev then
            AC.db.stampTiers[s.id] = s.tier
            if not silentSeed and not isFirstSeed then
                table.insert(upgraded, s)
            end
        end
    end

    if #upgraded > 0 and not silentSeed then
        -- Announce up to 2 highest-rank upgrades gracefully (never spam!)
        table.sort(upgraded, function(a, b) return (a.rank or 0) > (b.rank or 0) end)
        for i = 1, math.min(2, #upgraded) do
            local u = upgraded[i]
            local roman = ROMAN[u.tier] or tostring(u.tier)
            AC.Print(string.format(L["★ 火漆印章进阶！「%s」升至 %s 阶%s · %s【%s】|r（%d %s）！"],
                u.series, roman, u.rankLabel, u.hex, u.name, u.cur, u.unit))
            if i == 1 and AC.Alerts and AC.Alerts.ShowBanner then
                AC.Alerts.ShowBanner({
                    tag = L["火漆印章进阶"],
                    title = string.format("%s · %s", u.name, u.starsText),
                    subtitle = string.format(L["「%s」升至 %s 阶%s（%d %s）"], u.series, roman, u.rankLabel, u.cur, u.unit),
                    accent = u.rank >= 4 and "purple" or "gold",
                })
            end
        end
    end
    return upgraded
end

-- Share a specific unlocked wax seal proudly to Guild / Party / Say chat
function Stamps.ShareStampToChat(stamp, channel)
    if not stamp or not stamp.unlocked then return false end
    local roman = ROMAN[stamp.tier] or tostring(stamp.tier)
    local msg = string.format(L["[ForeverTale] 解锁 %s 阶%s印章【%s】（%s：%d %s）！"],
        roman, stamp.rankLabel, stamp.name, stamp.series, stamp.cur or 0, stamp.unit or "")
    local ch = channel
    if not ch then
        if type(IsInGuild) == "function" and AC.SafeBool(AC.SafeCall(IsInGuild)) then
            ch = "GUILD"
        elseif type(IsInGroup) == "function" and AC.SafeBool(AC.SafeCall(IsInGroup)) then
            ch = "PARTY"
        else
            AC.Print(msg)
            return true
        end
    end
    if type(SendChatMessage) == "function" then
        pcall(SendChatMessage, msg, ch)
        return true
    end
    AC.Print(msg)
    return true
end

-- Get up to 3 equipped cover stamps (auto-picks top 3 highest-rank unlocked seals if user hasn't customized yet)
function Stamps.GetEquippedForCover(charKey)
    local db = select(1, GetCharDB(charKey))
    MigrateEquippedList(db)
    local eval = Stamps.EvaluateAll(charKey)
    local byId = {}
    for _, s in ipairs(eval.stamps) do byId[s.id] = s end

    local chosen = {}
    local seen = {}
    for _, id in ipairs((db and db.equippedStamps) or {}) do
        local s = byId[id]
        if s and s.unlocked and not seen[id] and #chosen < 3 then
            seen[id] = true
            table.insert(chosen, s)
        end
    end
    for _, s in ipairs(eval.stamps) do
        if #chosen >= 3 then break end
        if s.unlocked and not seen[s.id] then
            seen[s.id] = true
            table.insert(chosen, s)
        end
    end
    return chosen, eval
end

function Stamps.ToggleEquip(charKey, stampId)
    local db = select(1, GetCharDB(charKey))
    local cid = CanonicalizeStampId(stampId)
    if not db or not cid then return false end
    MigrateEquippedList(db)
    db.equippedStamps = db.equippedStamps or {}
    for i, id in ipairs(db.equippedStamps) do
        if id == cid then
            table.remove(db.equippedStamps, i)
            return false
        end
    end
    if #db.equippedStamps >= 3 then
        table.remove(db.equippedStamps, 1)
    end
    table.insert(db.equippedStamps, cid)
    return true
end

-- Auto-compose a warm, authentic living travel narrative from real character telemetry
function Stamps.BuildDailyNarrative(charKey)
    local db = select(1, GetCharDB(charKey))
    local ov = AC.Analytics and AC.Analytics.GetOverview and AC.Analytics.GetOverview(charKey) or {}
    local hours = (ov.totalPlayedSec or 0) / 3600
    local lv = ov.level or 1
    local topZone = (ov.topZones and ov.topZones[1] and ov.topZones[1].zone) or (AC.GetPlayerMapInfo and select(2, AC.GetPlayerMapInfo())) or L["艾泽拉斯"]

    local weaponName = nil
    if AC.LevelSnapshots then
        local snap = AC.LevelSnapshots.GetSnapshot(charKey, lv)
        if snap and snap.slots and snap.slots[16] and snap.slots[16].name then
            weaponName = snap.slots[16].name
        end
    end

    local bestAlly, bestAllyZone = nil, nil
    if db and db.partyTime then
        local latestTs = 0
        for pname, rec in pairs(db.partyTime) do
            local ts = rec.lastAt or 0
            if ts > latestTs then
                latestTs = ts
                bestAlly = pname
                bestAllyZone = rec.lastDungeon or rec.lastZone
            end
        end
    end

    local parts = {}
    if weaponName and weaponName ~= "" then
        table.insert(parts, string.format(L["踏足艾泽拉斯第 |cFFF6D47D%.1f 小时|r，你在 |cFFF6D47D%s|r 挥舞心爱的 |cFF7AECE0【%s】|r"], hours, topZone, weaponName))
    else
        table.insert(parts, string.format(L["踏足艾泽拉斯第 |cFFF6D47D%.1f 小时|r，你在 |cFFF6D47D%s|r 留下了最深的冒险足迹"], hours, topZone))
    end

    if bestAlly and bestAlly ~= "" then
        if bestAllyZone and bestAllyZone ~= "" then
            table.insert(parts, string.format(L["近期曾与战友 |cFFF6D47D%s|r 共战%s"], bestAlly, bestAllyZone))
        else
            table.insert(parts, string.format(L["近期曾与战友 |cFFF6D47D%s|r 并肩同行"], bestAlly))
        end
    end

    local moneyG = math.floor(((ov.moneyCopper or 0) / 10000) * 10 + 0.5) / 10
    if lv < 40 then
        local gapG = math.max(0, 100 - moneyG)
        if gapG > 0 then
            table.insert(parts, string.format(L["距离 40 级骑上第一匹战马，还差 |cFFF6D47D%d 级|r 与 |cFFF6D47D%.1f 金|r。"], 40 - lv, gapG))
        else
            table.insert(parts, string.format(L["小马基金已经攒齐，距离 40 级仅差 |cFFF6D47D%d 级|r！"], 40 - lv))
        end
    elseif lv < 60 then
        table.insert(parts, string.format(L["正向着 60 级传奇之路稳步迈进，还差最后 |cFFF6D47D%d 级|r！"], 60 - lv))
    else
        table.insert(parts, string.format(L["已加冕 60 级传奇，累计完成 |cFFF6D47D%d|r 项任务，行囊常备 |cFFF6D47D%.1f 金|r。"], ov.totalQuests or ov.questsCompleted or 0, moneyG))
    end

    return table.concat(parts, L["；"])
end

-- Seed baseline tier map silently after login (4.5s after Profile scan) and check periodically on milestones
AC.RegisterEvent("PLAYER_LOGIN", function()
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(4.5, function()
            Stamps.CheckTierUps(true)
        end)
    else
        Stamps.CheckTierUps(true)
    end
end)

AC.RegisterEvent("PLAYER_LEVEL_UP", function()
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(2.0, function() Stamps.CheckTierUps(false) end)
    end
end)

AC.RegisterEvent("QUEST_TURNED_IN", function()
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(1.5, function() Stamps.CheckTierUps(false) end)
    end
end)

AC.RegisterEvent("ACHIEVEMENT_EARNED", function()
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(1.5, function() Stamps.CheckTierUps(false) end)
    end
end)
