-- ForeverTale: Retail-Native 30-Line 5-Tier Evolving Wax-Seal Book (五阶火漆印章簿)
-- 30 evolving lines x 5 tiers (Bronze -> Silver -> Gold -> Purple -> Legendary Ember-Gold) = 150 stars.
-- 100% genuine Blizzard Retail & local SavedVariables metrics; zero fabricated numbers.

local _, AT = ...
local L = AT.L

local Stamps = {}
AT.Stamps = Stamps

Stamps.TIER_NAMES = { "凡铜", "秘银", "鎏金", "紫晶", "传世赤金" }
Stamps.TIER_COLORS = {
    [0] = { 0.44, 0.40, 0.35 }, -- Locked
    [1] = { 0.80, 0.54, 0.30 }, -- Bronze
    [2] = { 0.78, 0.84, 0.90 }, -- Silver
    [3] = { 0.96, 0.80, 0.34 }, -- Gold
    [4] = { 0.78, 0.46, 0.98 }, -- Purple
    [5] = { 1.00, 0.56, 0.16 }, -- Legendary Ember-Gold
}

Stamps.CATEGORIES = {
    { key = "all",     label = "全部 (30)" },
    { key = "season",  label = "赛季冲层" },
    { key = "collect", label = "藏品怨念" },
    { key = "explore", label = "探索伟业" },
    { key = "life",    label = "财富生活" },
    { key = "warband", label = "战团荣耀" },
}

Stamps.COLLECTOR_RANKS = {
    { minStars = 0,   title = "艾泽初行者",   color = { 0.72, 0.68, 0.60 } },
    { minStars = 18,  title = "旅途集印人",   color = { 0.80, 0.56, 0.32 } },
    { minStars = 42,  title = "秘银典籍官",   color = { 0.76, 0.86, 0.94 } },
    { minStars = 72,  title = "鎏金博物家",   color = { 0.96, 0.80, 0.34 } },
    { minStars = 105, title = "紫晶秘境藏家", color = { 0.80, 0.48, 0.98 } },
    { minStars = 132, title = "传世赤金宗师", color = { 1.00, 0.58, 0.18 } },
}

-- Each evaluation owns its snapshot so a later event always sees changes.
local function GetGrudgeSum(snapshot)
    snapshot = snapshot or {}
    snapshot.grudge = snapshot.grudge or (AT.Grudge and AT.Grudge.GetSummary and AT.Grudge.GetSummary()) or {}
    return snapshot.grudge
end

local function GetWbSum(snapshot)
    snapshot = snapshot or {}
    snapshot.warband = snapshot.warband or (AT.Warband and AT.Warband.GetTotals()) or {}
    return snapshot.warband
end

local function CountRaidBossKills(c)
    local n = 0
    for _, enc in pairs((c.season and c.season.raidEncounters) or {}) do
        if (enc.kills or 0) > 0 then n = n + 1 end
    end
    for _, lk in ipairs((c.season and c.season.raidLockouts) or {}) do
        n = n + (lk.defeated or 0)
    end
    return n
end

local function CountMaxRenown(c)
    local n = 0
    for _, f in ipairs((c.life and c.life.renown) or {}) do
        if f.isMax then n = n + 1 end
    end
    return n
end

-- 30 Retail-Native 5-Tier Evolving Wax-Seal Definitions (6 per category)
Stamps.LINES = {
    -- Category 1: 赛季冲层 (6)
    {
        id = "mplus_score", cat = "season", name = "钥石攀峰", icon = "Interface\\Icons\\INV_Relics_Hourglass",
        unit = "分", thresholds = { 1000, 1500, 2000, 2500, 3000 },
        titles = { "钥石试炼者", "秘境探索者", "钥石大师", "钥石英雄", "秘境传世巨擘" },
        desc = "大秘境赛季综合评分达到各阶门槛",
        eval = function(c) return (c.season and c.season.score) or 0 end,
    },
    {
        id = "mplus_timed", cat = "season", name = "限时稳健", icon = "Interface\\Icons\\Spell_Holy_BorrowedTime",
        unit = "次", thresholds = { 1, 8, 20, 45, 80 },
        titles = { "初次限时", "稳健钥匙手", "车队常青树", "限时大师", "零失误传奇" },
        desc = "累计大秘境限时通关次数",
        eval = function(c) return (c.season and c.season.runsTimed) or 0 end,
    },
    {
        id = "mplus_key", cat = "season", name = "层数极限", icon = "Interface\\Icons\\INV_Misc_Key_14",
        unit = "层", thresholds = { 4, 7, 10, 12, 15 },
        titles = { "低层初探", "中层破冰", "十层低保王", "十二层破限", "十五层苍穹" },
        desc = "个人最高通关大秘境层数",
        eval = function(c) return (c.season and c.season.highestKey) or 0 end,
    },
    {
        id = "raid_prog", cat = "season", name = "团本开荒", icon = "Interface\\Icons\\Achievement_Boss_LichKing",
        unit = "首领", thresholds = { 1, 4, 8, 16, 30 },
        titles = { "初踏团本", "攻坚先锋", "全通老兵", "百战开荒手", "史诗指挥官" },
        desc = "本季团本首领击败进度",
        eval = CountRaidBossKills,
    },
    {
        id = "delve_partner", cat = "season", name = "地下堡旅人", icon = "Interface\\Icons\\INV_Misc_Lantern_01",
        unit = "级", thresholds = { 10, 25, 40, 60, 80 },
        titles = { "地底微光", "寻幽行者", "孤勇探洞者", "深渊挚友", "地下堡传奇" },
        desc = "地下堡伙伴等级成长历程",
        eval = function(c) return (c.season and c.season.delves and c.season.delves.companionLevel) or 0 end,
    },
    {
        id = "vault_diligence", cat = "season", name = "宏伟宝库", icon = "Interface\\Icons\\INV_Misc_TreasureChest04C",
        unit = "格", thresholds = { 1, 3, 6, 9, 18 },
        titles = { "初次开箱", "三选一稳健", "六格勤勉", "本周九格全满", "宝库满勤王" },
        desc = "本周解锁低保格数 + 历史领取次数",
        eval = function(c)
            local u = (c.vault and c.vault.unlockedCount) or 0
            local cl = (c.vault and c.vault.claims and #c.vault.claims) or 0
            return u + cl * 3
        end,
    },

    -- Category 2: 藏品怨念 (6)
    {
        id = "mounts_col", cat = "collect", name = "万骥图鉴", icon = "Interface\\Icons\\Ability_Mount_RidingHorse",
        unit = "匹", thresholds = { 50, 150, 300, 500, 750 },
        titles = { "初试鞍马", "轻骑游侠", "策马奔腾", "皇家御马官", "万骥之主" },
        desc = "战网坐骑收藏总数",
        eval = function(c) return (c.collections and c.collections.mounts) or 0 end,
    },
    {
        id = "transmog_col", cat = "collect", name = "百变衣柜", icon = "Interface\\Icons\\INV_Chest_Cloth_17",
        unit = "件", thresholds = { 500, 1500, 4000, 8000, 15000 },
        titles = { "初入幻化", "霓裳行者", "穿搭达人", "皇家裁缝", "幻化大宗师" },
        desc = "战网已解锁幻化外观件数",
        eval = function(c) return (c.collections and c.collections.transmog) or 0 end,
    },
    {
        id = "pets_col", cat = "collect", name = "萌宠同行", icon = "Interface\\Icons\\INV_Box_PetCarrier_01",
        unit = "只", thresholds = { 25, 100, 300, 600, 1000 },
        titles = { "宠伴初遇", "驯宠学徒", "百宠收集家", "生态博物家", "万宠之王" },
        desc = "战斗宠物收藏总数",
        eval = function(c) return (c.collections and c.collections.pets) or 0 end,
    },
    {
        id = "toys_col", cat = "collect", name = "奇珍玩具", icon = "Interface\\Icons\\INV_Misc_Toy_07",
        unit = "件", thresholds = { 20, 60, 150, 300, 500 },
        titles = { "童心初动", "杂耍旅人", "百宝行囊", "玩具大亨", "奇珍魔术师" },
        desc = "玩具箱已学会玩具数量",
        eval = function(c) return (c.collections and c.collections.toys) or 0 end,
    },
    {
        id = "grudge_runs", cat = "collect", name = "怨念执着", icon = "Interface\\Icons\\Ability_Mount_Undeadhorse",
        unit = "次", thresholds = { 5, 25, 60, 120, 250 },
        titles = { "初试运气", "执着刷本", "铁人毅力", "百年怨念", "天道酬勤" },
        desc = "怨念账本累计真实刷本次数（含历史官方击杀）",
        eval = function(_, snapshot) return GetGrudgeSum(snapshot).totalRuns or 0 end,
    },
    {
        id = "grudge_won", cat = "collect", name = "圆梦时刻", icon = "Interface\\Icons\\INV_Misc_Gem_Diamond_02",
        unit = "项", thresholds = { 1, 2, 4, 7, 12 },
        titles = { "初次圆梦", "双喜临门", "欧气常伴", "稀有收割者", "命运宠儿" },
        desc = "怨念账本成功圆梦出货项数",
        eval = function(_, snapshot) return GetGrudgeSum(snapshot).wonCount or 0 end,
    },

    -- Category 3: 探索伟业 (6)
    {
        id = "ach_points", cat = "explore", name = "丰碑成就", icon = "Interface\\Icons\\Achievement_General_StayClassy",
        unit = "点", thresholds = { 5000, 10000, 18000, 28000, 40000 },
        titles = { "初刻碑文", "万点行者", "功勋卓著", "史诗丰碑", "传世大满贯" },
        desc = "暴雪账号总成就点数",
        eval = function(c) return (c.explore and c.explore.totalPoints) or 0 end,
    },
    {
        id = "world_explore", cat = "explore", name = "山河制霸", icon = "Interface\\Icons\\INV_Misc_Map02",
        unit = "图", thresholds = { 20, 80, 180, 320, 500 },
        titles = { "步履初启", "巡游四方", "制图名家", "山河无遗", "艾泽全境通" },
        desc = "全图探索成就点亮数量",
        eval = function(c) return (c.explore and c.explore.exploreDone) or 0 end,
    },
    {
        id = "feats_strength", cat = "explore", name = "光辉事迹", icon = "Interface\\Icons\\Achievement_FeatsOfStrength_Gladiator_08",
        unit = "项", thresholds = { 5, 15, 35, 65, 110 },
        titles = { "初获光辉", "时代见证", "荣耀勋章", "绝版藏家", "不朽传奇" },
        desc = "暴雪官方光辉事迹总数",
        eval = function(c) return (c.explore and c.explore.featCount) or 0 end,
    },
    {
        id = "titles_owned", cat = "explore", name = "千面头衔", icon = "Interface\\Icons\\INV_Scroll_11",
        unit = "个", thresholds = { 10, 30, 65, 120, 200 },
        titles = { "初具名号", "闻名一方", "爵位等身", "荣耀加冕", "千面王者" },
        desc = "角色已拥有头衔数量",
        eval = function(c) return (c.explore and c.explore.titleCount) or 0 end,
    },
    {
        id = "renown_max", cat = "explore", name = "名望满级", icon = "Interface\\Icons\\INV_Tabard_A_01",
        unit = "阵营", thresholds = { 1, 2, 4, 6, 8 },
        titles = { "初结盟约", "名扬双邦", "四海敬仰", "诸邦柱石", "全阵营至交" },
        desc = "当前资料片主要阵营名望满级数量",
        eval = CountMaxRenown,
    },
    {
        id = "exalted_rep", cat = "explore", name = "崇拜声望", icon = "Interface\\Icons\\Achievement_Reputation_08",
        unit = "阵营", thresholds = { 5, 20, 45, 80, 120 },
        titles = { "声名鹊起", "名动诸族", "四海崇敬", "外交宗师", "万邦来朝" },
        desc = "按战团声望崇拜成就统计",
        eval = function()
            local progress = AT.Life.GetExaltedProgress()
            return progress and progress.count or 0
        end,
    },

    -- Category 4: 财富生活 (6)
    {
        id = "char_gold", cat = "life", name = "随身金库", icon = "Interface\\Icons\\INV_Misc_Coin_02",
        unit = "万金", thresholds = { 1, 10, 50, 200, 500 },
        titles = { "囊有余钱", "十万富商", "五十万巨贾", "双百万财阀", "地精大亨" },
        desc = "角色当前随身金币（万金）",
        eval = function(c) return math.floor(((c.gold and c.gold.current) or 0) / 100000000) end,
    },
    {
        id = "quests_done", cat = "life", name = "任务宗师", icon = "Interface\\Icons\\INV_Misc_Book_09",
        unit = "个", thresholds = { 200, 800, 2000, 4500, 8000 },
        titles = { "热心旅人", "任务达人", "艾泽侠客", "博学者", "任务大宗师" },
        desc = "暴雪官方生涯完成任务总数",
        eval = function(c) return (c.life and c.life.stats and c.life.stats.quests) or 0 end,
    },
    {
        id = "played_hours", cat = "life", name = "岁月同行", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
        unit = "小时", thresholds = { 24, 100, 300, 800, 2000 },
        titles = { "初度昼夜", "百时相伴", "三百长歌", "八百岁月", "两千史诗" },
        desc = "角色累计在线冒险时长（对齐 /played）",
        eval = function(c)
            local sec = (AT.Life and AT.Life.GetLivePlayedSeconds and AT.Life.GetLivePlayedSeconds(c)) or (c.meta.playedTotal or 0)
            return math.floor(sec / 3600)
        end,
    },
    {
        id = "hearthstone_cnt", cat = "life", name = "炉石归客", icon = "Interface\\Icons\\INV_Misc_Rune_01",
        unit = "次", thresholds = { 10, 50, 150, 400, 1000 },
        titles = { "初燃炉火", "旅店常客", "归心似箭", "时空旅者", "炉火不灭" },
        desc = "暴雪官方统计使用炉石归家次数",
        eval = function(c) return (c.life and c.life.stats and c.life.stats.hearthstones) or 0 end,
    },
    {
        id = "journal_notes", cat = "life", name = "旅途墨客", icon = "Interface\\Icons\\INV_Feather_06",
        unit = "篇", thresholds = { 1, 5, 15, 35, 70 },
        titles = { "落笔初记", "手账小札", "游记作者", "编年史官", "艾泽大文豪" },
        desc = "在手账中亲笔写下的旅途随笔篇数",
        eval = function(c) return (c.life and c.life.notes and #c.life.notes) or 0 end,
    },
    {
        id = "trading_post", cat = "life", name = "商栈满勤", icon = "Interface\\Icons\\INV_Misc_Coin_17",
        unit = "点", thresholds = { 200, 400, 600, 800, 1000 },
        titles = { "初访商栈", "活跃旅者", "进度过半", "满额在望", "本月商栈满勤" },
        desc = "本月旅行者日志商栈进度",
        eval = function(c) return (c.vault and c.vault.perks and c.vault.perks.points) or 0 end,
    },

    -- Category 5: 战团荣耀 (6)
    {
        id = "wb_chars", cat = "warband", name = "战团家族", icon = "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend",
        unit = "人", thresholds = { 1, 2, 4, 7, 12 },
        titles = { "孤狼启程", "双星并耀", "四人小队", "七雄齐聚", "十二全职业" },
        desc = "已建档战团角色数量",
        eval = function(_, snapshot) return GetWbSum(snapshot).charCount or 1 end,
    },
    {
        id = "wb_gold", cat = "warband", name = "战团合库", icon = "Interface\\Icons\\INV_Misc_Bag_CoreFelclothBag",
        unit = "万金", thresholds = { 5, 25, 100, 300, 1000 },
        titles = { "家族起步", "家业渐丰", "百万战团", "三百万财团", "千万豪门" },
        desc = "全战团角色随身 + 战团银行总金币（万金）",
        eval = function(_, snapshot) return math.floor((GetWbSum(snapshot).totalGold or 0) / 100000000) end,
    },
    {
        id = "wb_played", cat = "warband", name = "薪火长河", icon = "Interface\\Icons\\Spell_Holy_MindVision",
        unit = "小时", thresholds = { 50, 200, 600, 1500, 3500 },
        titles = { "初聚微光", "双百同途", "六百春秋", "千五长卷", "三千五史诗" },
        desc = "全战团累计冒险总时长",
        eval = function(_, snapshot) return math.floor((GetWbSum(snapshot).totalPlayed or 0) / 3600) end,
    },
    {
        id = "allies_met", cat = "warband", name = "故人重逢", icon = "Interface\\Icons\\Spell_Holy_PrayerOfSpirit",
        unit = "位", thresholds = { 3, 12, 30, 60, 120 },
        titles = { "初次并肩", "渐识同道", "四海皆友", "黄金车友", "艾泽知己满天下" },
        desc = "跨战团同行过的副本战友人数",
        eval = function()
            return (AT.Companions and AT.Companions.GetCount and AT.Companions.GetCount()) or 0
        end,
    },
    {
        id = "studio_outfits", cat = "warband", name = "衣柜设计师", icon = "Interface\\Icons\\INV_Helm_Cloth_RaidMage_O_01",
        unit = "套", thresholds = { 1, 3, 6, 12, 20 },
        titles = { "初试穿搭", "三套常换", "风格多变", "时尚总监", "幻化艺术馆" },
        desc = "在 3D 幻化试衣间保存的整套搭配方案数",
        eval = function()
            return (AT.root and AT.root.savedOutfits and #AT.root.savedOutfits) or 0
        end,
    },
    {
        id = "mirror_snaps", cat = "warband", name = "时光留影", icon = "Interface\\Icons\\INV_Misc_Spyglass_03",
        unit = "帧", thresholds = { 1, 3, 6, 12, 24 },
        titles = { "初次定格", "成长三帧", "赛季留痕", "时光典藏", "岁月全记录" },
        desc = "赛季装等时光镜累计抓拍的装备快照数",
        eval = function(c) return (c.snapshots and #c.snapshots) or 0 end,
    },
}

function Stamps.FormatValue(ev, value)
    if ev.id == "exalted_rep" then return AT.Life.FormatExaltedCount() end
    return AT.FormatNumber(value or ev.value)
end

local function EvaluateTier(line, c, snapshot)
    local val = 0
    if type(line.eval) == "function" then
        local ok, res = pcall(line.eval, c, snapshot)
        if ok and type(res) == "number" then val = math.max(0, math.floor(res)) end
    end
    local tier = 0
    for t = 1, 5 do
        if val >= line.thresholds[t] then
            tier = t
        end
    end
    return val, tier
end

local function EvaluateLine(line, c, snapshot)
    local val, tier = EvaluateTier(line, c, snapshot)
    local desc = line.desc
    if line.id == "exalted_rep" then
        local progress = AT.Life.GetExaltedProgress()
        if not progress then
            desc = "等待同步战团声望成就"
        elseif progress.exact then
            desc = string.format("战团声望成就进度 %d/%d", val, progress.goal)
        else
            desc = "战团成就已确认的最低数量"
        end
    end
    local nextTarget = tier < 5 and line.thresholds[tier + 1] or line.thresholds[5]
    local prevFloor = tier > 0 and line.thresholds[tier] or 0
    local pctToNext = 100
    if tier < 5 then
        local span = math.max(1, nextTarget - prevFloor)
        pctToNext = math.max(0, math.min(100, math.floor(((val - prevFloor) / span) * 100 + 0.5)))
    end
    return {
        id = line.id,
        cat = line.cat,
        name = line.name,
        icon = line.icon,
        unit = line.unit,
        desc = desc,
        thresholds = line.thresholds,
        titles = line.titles,
        value = val,
        tier = tier,
        tierName = tier > 0 and Stamps.TIER_NAMES[tier] or "未解锁",
        currentTitle = tier > 0 and line.titles[tier] or "待点亮",
        nextTarget = nextTarget,
        nextTitle = tier < 5 and line.titles[tier + 1] or line.titles[5],
        pctToNext = pctToNext,
        color = Stamps.TIER_COLORS[tier] or Stamps.TIER_COLORS[0],
    }
end

function Stamps.GetSummary(char, catFilter)
    local c = char or AT.GetCharacter()
    if not c then return { items = {}, earnedStars = 0, maxStars = 150, unlockedLines = 0, totalLines = #Stamps.LINES, equipped = {}, rankTitle = "艾泽初行者", rankColor = { 0.72, 0.68, 0.60 } } end
    c.stamps = c.stamps or { equipped = {}, notifiedTiers = {} }
    c.stamps.equipped = c.stamps.equipped or {}

    local allItems = {}
    local byID = {}
    local earnedStars = 0
    local unlockedLines = 0
    local legendaryCount = 0
    local snapshot = {}

    for _, line in ipairs(Stamps.LINES) do
        local ev = EvaluateLine(line, c, snapshot)
        earnedStars = earnedStars + ev.tier
        if ev.tier > 0 then unlockedLines = unlockedLines + 1 end
        if ev.tier >= 5 then legendaryCount = legendaryCount + 1 end
        byID[ev.id] = ev
        if not catFilter or catFilter == "all" or ev.cat == catFilter then
            table.insert(allItems, ev)
        end
    end

    -- Auto-pick up to 3 highest-tier seals if player hasn't manually equipped any yet
    local equippedList = {}
    if #c.stamps.equipped > 0 then
        for _, sid in ipairs(c.stamps.equipped) do
            if byID[sid] and byID[sid].tier > 0 then
                table.insert(equippedList, byID[sid])
            end
        end
    end
    if #equippedList == 0 then
        local sorted = {}
        for _, line in ipairs(Stamps.LINES) do
            local ev = byID[line.id]
            if ev.tier > 0 then table.insert(sorted, ev) end
        end
        table.sort(sorted, function(a, b)
            if a.tier ~= b.tier then return a.tier > b.tier end
            return a.value > b.value
        end)
        for i = 1, math.min(3, #sorted) do
            table.insert(equippedList, sorted[i])
        end
    end

    local rank = Stamps.COLLECTOR_RANKS[1]
    local nextRank = Stamps.COLLECTOR_RANKS[2]
    for i, r in ipairs(Stamps.COLLECTOR_RANKS) do
        if earnedStars >= r.minStars then
            rank = r
            nextRank = Stamps.COLLECTOR_RANKS[i + 1]
        end
    end

    return {
        items = allItems,
        byID = byID,
        earnedStars = earnedStars,
        maxStars = #Stamps.LINES * 5,
        unlockedLines = unlockedLines,
        totalLines = #Stamps.LINES,
        legendaryCount = legendaryCount,
        equipped = equippedList,
        rankTitle = rank.title,
        rankColor = rank.color,
        nextRankTitle = nextRank and nextRank.title or "已臻化境",
        nextRankStars = nextRank and nextRank.minStars or (#Stamps.LINES * 5),
    }
end

function Stamps.IsEquipped(char, stampID)
    local c = char or AT.GetCharacter()
    if not c or not c.stamps or not c.stamps.equipped then return false end
    for _, sid in ipairs(c.stamps.equipped) do
        if sid == stampID then return true end
    end
    return false
end

function Stamps.ToggleEquip(stampID)
    local c = AT.GetCharacter()
    if not c then return false, "无角色存档" end
    c.stamps = c.stamps or { equipped = {}, notifiedTiers = {} }
    c.stamps.equipped = c.stamps.equipped or {}

    for i, sid in ipairs(c.stamps.equipped) do
        if sid == stampID then
            table.remove(c.stamps.equipped, i)
            return true, "已从 3D 封面取下印章"
        end
    end
    local sum = Stamps.GetSummary(c)
    local ev = sum.byID and sum.byID[stampID]
    if not ev or ev.tier <= 0 then
        return false, "该印章尚未点亮 1 阶，暂无法佩戴"
    end
    if #c.stamps.equipped >= 3 then
        table.remove(c.stamps.equipped, 1)
    end
    table.insert(c.stamps.equipped, stampID)
    return true, string.format("已佩戴「%s · %s」至行者小传 3D 封面", ev.name, ev.currentTitle)
end

function Stamps.CheckTierUps(lightOnly, onlyLine)
    local c = AT.char
    if not c then return end
    c.stamps = c.stamps or { equipped = {}, notifiedTiers = {} }
    c.stamps.notifiedTiers = c.stamps.notifiedTiers or {}
    local tiers = c.stamps.notifiedTiers
    local isFirstSeed = next(tiers) == nil
    -- A new character may log out before opening the journal. Seed the
    -- deferred lines quietly when their first complete results finally land.
    if lightOnly and isFirstSeed then c.stamps.pendingJournalSeed = true end
    local snapshot = {}
    for _, line in ipairs(Stamps.LINES) do
        local deferred = line.cat == "collect" or line.cat == "explore"
            or line.id == "quests_done" or line.id == "hearthstone_cnt"
        if (not onlyLine or onlyLine == line.id) and not (lightOnly and deferred) then
            local value, tier = EvaluateTier(line, c, snapshot)
            local prev = tiers[line.id] or 0
            -- Replacing the per-character panel count is a correction, not
            -- an award. Seed this line on the first confirmed account read.
            if line.id == "exalted_rep" and not c.stamps.exaltedSynced and AT.Life.GetExaltedProgress() then
                c.stamps.exaltedSynced = true
                tiers[line.id], prev = tier, tier
            end
            if tier > prev then tiers[line.id] = tier end
            if tier > prev and not isFirstSeed and not (deferred and c.stamps.pendingJournalSeed) then
                local tierName, title = Stamps.TIER_NAMES[tier], line.titles[tier]
                local display = Stamps.FormatValue(line, value)
                AT.AddTimeline("explore",
                    string.format("火漆印章晋阶：%s（%s · %s）", line.name, tierName, title),
                    string.format("当前实绩：%s %s", display, line.unit), false)
                if AT.HUD and AT.HUD.ShowBanner then
                    AT.HUD.ShowBanner(
                        string.format("火漆印章晋阶 · %s", tierName),
                        string.format("「%s」解锁 %s 称号（%s %s）", line.name, title, display, line.unit),
                        "gold")
                end
            end
        end
    end
    if not lightOnly and not onlyLine then c.stamps.pendingJournalSeed = nil end
end

function Stamps.ShareToGuild(ev)
    if not ev or ev.tier <= 0 then return false end
    local msg = string.format("[ForeverTale] 亮出一枚 %s 火漆印章：「%s · %s」（%s %s）",
        ev.tierName, ev.name, ev.currentTitle, Stamps.FormatValue(ev), ev.unit)
    if type(IsInGuild) == "function" and IsInGuild() and type(SendChatMessage) == "function" then
        pcall(SendChatMessage, msg, "GUILD")
        AT.Print("已将火漆印章分享至公会频道。")
        return true
    elseif type(ChatEdit_InsertLink) == "function" then
        pcall(ChatEdit_InsertLink, msg)
        AT.Print("未加入公会，已将分享文本插入聊天输入框。")
        return true
    end
    AT.Print(msg)
    return false
end

-- Auto-narrated daily travel chronicle for Hero Codex 3D Cover (100% genuine facts)
function Stamps.BuildDailyStory(char, summary)
    local c = char or AT.GetCharacter()
    if not c then return "欢迎翻开艾泽拉斯永恒手账，每一次出征与收集都将铭刻于此。" end
    local parts = {}
    local lv = c.meta.level or 1
    local ilvl = c.meta.ilvl or 0
    local score = (c.season and c.season.score) or 0
    local played = AT.Life and AT.Life.GetLivePlayedSeconds and AT.Life.GetLivePlayedSeconds(c) or (c.meta.playedTotal or 0)
    local mounts = (c.collections and c.collections.mounts) or 0
    local transmog = (c.collections and c.collections.transmog) or 0
    local expDone = (c.explore and c.explore.exploreDone) or 0
    local st = summary or Stamps.GetSummary(c)
    local runs = st.byID.grudge_runs.value
    local won = st.byID.grudge_won.value

    if AT.IsMaxLevel(c) and score > 0 then
        table.insert(parts, string.format("身披 %d 装等战甲，本季大秘境已斩获 %s 分。", ilvl, AT.FormatNumber(score)))
    elseif AT.IsMaxLevel(c) then
        table.insert(parts, string.format("已臻 %d 级满级（装等 %d），随时可踏上新赛季秘境与团本征途。", lv, ilvl))
    else
        table.insert(parts, string.format("正以 %d 级（装等 %d）穿行艾泽拉斯，累计冒险 %s。", lv, ilvl, AT.FormatDuration(played)))
    end

    if mounts > 0 or transmog > 0 then
        table.insert(parts, string.format("行囊与藏阁已收录 %s 匹坐骑、%s 件幻化外观，探索点亮 %d 张地图。",
            AT.FormatNumber(mounts), AT.FormatNumber(transmog), expDone))
    end

    if runs > 0 then
        table.insert(parts, string.format("怨念账本累计执着冲锋 %d 次（已圆梦 %d 项），并点亮 %d/%d 颗火漆星阶（%s）。",
            runs, won, st.earnedStars, st.maxStars, st.rankTitle))
    else
        table.insert(parts, string.format("目前已点亮 %d/%d 颗火漆印章星阶，荣膺「%s」。",
            st.earnedStars, st.maxStars, st.rankTitle))
    end
    return table.concat(parts, "")
end
