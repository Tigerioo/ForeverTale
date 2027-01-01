-- ForeverTale: In-Game Changelog & Once-Per-Version Update Popup
-- Displays a dark-gold update popup once per version after login (combat-deferred)
-- and provides a scrollable multi-version history modal (/ft changelog or sidebar link).

local _, AT = ...
local L = AT.L

local Changelog = {}
AT.Changelog = Changelog

Changelog.ENTRIES = {
    {
        version = "0.4.5",
        date = "2027-01-01",
        title = "商栈积分修复与稀有掉落大字提醒",
        items = {
            "修复旅行者日志已完成活动全部显示 +0 的问题。积分缺失时按活动补查，暂时查不到时显示「待同步」。",
            "稀有掉落自动计次后，屏幕上方会显示 8 秒大字提醒。点击「大喊 /y」才会向附近玩家发送，可在设置中单独关闭提醒。",
            "修复大秘境结算漏记和跨赛季统计混入的问题，补充地下堡伙伴等级、名望及评级 PvP 的刷新。",
            "修复赛季货币进度和战团银行余额刷新。读取金币失败时不会记作支出，装备链接未加载时暂缓快照。",
        },
    },
    {
        version = "0.4.4",
        date = "2026-12-19",
        title = "坐骑掉落计次与战团每周 CD",
        items = {
            "在「藏品与怨念」单击坐骑切换右侧战团 CD。角色多时可以翻页，点「查看详情」进入该坐骑的档案。",
            "为阿努雷洛丝、圣所阴郁军马和原型 A.S.M.R. 新增首领自动计次。旧追踪会自动匹配，保留已有次数、掉率与钉选。",
            "按角色、首领和难度核对本周进度。同一副本的不同首领独立显示，同一次击杀只记一次。",
            "首次打开手账会根据本周已保存的本人击杀记录补记。显示「待同步」的小号请登录一次，单有副本锁定不会增加尝试次数。",
        },
    },
    {
        version = "0.4.3",
        date = "2026-12-17",
        title = "崇拜声望跟随战团成就进度",
        items = {
            "修复声望分类折叠或切换角色后，崇拜声望印章数量偏低的问题。已达成 80 个声望崇拜的战团可点亮四阶「外交宗师」。",
            "印章与生活志共用战团数据。能读取进度时显示实际数量，仅能确认已达成的门槛时标注「至少」。",
            "首次打开手账自动校正历史记录。声望变化时单独更新这项进度，无需重新登录或展开声望面板。",
        },
    },
    {
        version = "0.4.2",
        date = "2026-12-13",
        title = "稀有掉落追踪 · 从第一次尝试到入手",
        items = {
            "输入 /ft rarity 打开账本，/ft rarity add 添加坐骑、宠物、玩具或物品。追踪中和已获得分开查看，支持翻页。",
            "按首领击杀或 NPC 拾取来源计次，重复打开同一具尸体会去重。来源不可用时可用 /ft rarity +1 补记钉选目标。",
            "档案显示本次登录、今天、本周和本月的次数。可补录追踪前的总次数，或填写单次掉率估算累计概率。",
            "物品和 NPC 提示框可显示追踪进度。自动计次消息、提示框信息和获得时留影可在设置中开关。",
            "修复队友拾取导致自己被标记为已获得的问题。已获得目标保留当时的次数。",
        },
    },
    {
        version = "0.4.1",
        date = "2026-12-13",
        title = "切换角色更轻快，评分和战团信息更清楚",
        items = {
            "旅伴小卡片将评分与进度条分开显示，升级时也能看清经验百分比。",
            "战团族谱每行显示四个角色。职业、装等、评分和低保分列显示，悬停可查看完整资料。",
            "登录时沿用已保存的手账数据。首次打开手账或卡片后，分批更新藏品、首领历史和成就。可用 /ft refresh 手动刷新。",
            "小地图稍晚加载时会补建按钮。按钮被其他插件收纳后，拖动不会把它拉回地图。",
            "输入 /ft perf 可查看本次登录和分批扫描的耗时。",
        },
    },
    {
        version = "0.4.0",
        date = "2026-12-03",
        title = "「活体 3D 正式服手账」大改版 · 试衣间 / 坐骑展馆 / 时光镜 / 火漆印章 / 实景热力地图",
        items = {
            "【全端品牌统一为 ForeverTale · 艾泽拉斯永恒手账】正式服与怀旧/无限服统一使用 /ft 命令（兼容 /forevertale 与 /at），接入 CurseForge 统一项目 1844755。",
            "【宽敞 1080×660 主壳 + 左侧二级折叠导航】将各模块子页收入左侧折叠目录（赛季征途 / 低保与金簿 / 藏品与怨念 / 艾泽浮生录 / 探索与成就），主画布拓展至 854×600，记忆窗口拖动位置，每页都更通透易读。",
            "【3D 英雄封面 & 每日手账自述】行者小传升级为 360° 可拖转 3D 角色展示台，支持佩戴 3 枚火漆印章，并根据你的赛季与收藏实绩自动撰写当日旅途小记。",
            "【交互式 3D 幻化试衣间（/ft studio）】13 个可视部位 C 键纸娃娃联动嵌入式 3D 模特：点任意部位弹出右侧不挡模特的检索装备库（支持全部/已收/未收/在身筛选），支持隐藏头盔/披风、暴雪经典套装一键试穿与全战网方案永久保存。",
            "【全页 3D 坐骑展馆（/ft museum）& 赛季装等时光镜（/ft mirror）】4×4 坐骑展廊配大尺寸 360° 3D 坐骑展示台，支持搜索、筛选、一键召唤与加入怨念；赛季装等时光镜自动在装等跃升与低保领取时抓拍 16 槽装备与外观，支持换装对比与成长变装回放。",
            "【五阶火漆印章簿（/ft stamps）】正式服专属 30 条进阶线共 150 阶（凡铜→秘银→鎏金→紫晶→传世赤金），涵盖赛季冲层、藏品怨念、探索伟业、财富生活与战团荣耀，支持藏家段位、佩戴到 3D 封面与分享公会。",
            "【实景可缩放热力地图（/ft atlas）& 故人重逢战友录（/ft allies）】原生暴雪地图支持滚轮 100%–300% 缩放、左键拖拽平移与右键还原，切换探索制霸 / 足迹热力 / 野外阵亡热力三重视角；跨战团静默记录大秘境与团本同行战友，隔时再遇自动轻声提醒。",
            "【篝火战团 16 槽 C 键纸娃娃】战团族谱支持在线角色实时 3D 展示与离线小号 16 槽原装装备悬停 Tooltip、双专业图标与本周低保/怨念 CD 一览。",
        },
    },
    {
        version = "0.3.0-beta.1",
        date = "2026-12-03",
        title = "装插件前历史全量直读 · 怨念官方首领击杀 / 生涯财富 / 趣闻百科 / 荣誉墙与头衔库",
        items = {
            "【怨念账本自动同步历史击杀】自动读取暴雪角色统计中的经典团本首领历史击杀次数（如 25人英雄巫妖王、尤格-萨隆、凯尔萨斯等），安装首日即可还原真实刷本次数，跨战团绝不重复累加。",
            "【生涯财富总账】直读建号以来累计获得的任务金币、交易金币、拍卖行成交额与历史单笔最高交易。",
            "【生涯趣味百科】整合角色创建以来的阵亡归因、战斗最高伤害/治疗、战场胜场、复活与落水、饮食与炉石等数十项趣味档案。",
            "【荣誉墙与头衔衣柜】聚合引领潮流/千钧一发、钥石大师/英雄、光辉事迹与经典绝版成就，内置头衔搜索与一键佩戴/卸下。",
        },
    },
    {
        version = "0.2.0-beta.2",
        date = "2026-12-02",
        title = "全模块三级下钻打磨 · 装备图标 / 原生提示框 / 暴雪试衣间与差件雷达",
        items = {
            "【全模块二/三级下钻】坐骑、幻化、战斗宠物、玩具箱、商栈、成就机会榜、大秘境单本、团本首领、金币流水、名望与战团巡检全面支持点击下钻与面包屑返回。",
            "【工艺全面打磨】补齐所有装备与藏品的裁边品质图标、原生暴雪悬停提示框、Shift 发链接与暴雪试衣间预览，修复正式服护甲 1-11 分类统计与中文断字细节。",
            "【纯净手账界面】全面清理无关内部标记与冗长解释语，只保留干净精准的旅途统计。",
        },
    },
    {
        version = "0.1.0-beta.1",
        date = "2026-12-01",
        title = "ForeverTale 正式服旅行手账首发",
        items = {
            "上线正式服专属七大篇章：行者小传、赛季征途、低保与金簿、藏品与怨念、艾泽浮生录、探索与成就、战团族谱。",
            "支持屏幕旅伴小卡片（HUD）、小地图图标、双模式旅行手账卡片与关键时刻自动截图。",
        },
    },
}

local popupFrame = nil
local historyFrame = nil
local pendingPopupAfterCombat = false

function Changelog.BuildWhatsNewPopup()
    if popupFrame then return popupFrame end
    local C = AT.Charts
    local entry = Changelog.ENTRIES[1]

    local f = CreateFrame("Frame", "ForeverTaleWhatsNewPopup", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(540, 448)
    f:SetPoint("CENTER", 0, 26)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    C.ApplyBox(f, C.COLORS.panelBg, C.COLORS.borderBright, 2)
    C.AddGoldCorners(f, 12, 2)

    if UISpecialFrames then
        table.insert(UISpecialFrames, "ForeverTaleWhatsNewPopup")
    end

    local logo = f:CreateTexture(nil, "ARTWORK")
    logo:SetSize(36, 36)
    logo:SetPoint("TOPLEFT", 16, -14)
    logo:SetTexture(AT.LOGO_TEXTURE)

    local heading = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", logo, "TOPRIGHT", 10, -1)
    heading:SetText(string.format("★ %s v%s 已更新", AT.BRAND_ZH, entry.version))
    heading:SetTextColor(0.98, 0.84, 0.46)

    local sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -4)
    sub:SetWidth(442)
    sub:SetJustifyH("LEFT")
    sub:SetWordWrap(false)
    sub:SetText(entry.title .. "  (" .. entry.date .. ")")
    sub:SetTextColor(0.55, 0.88, 0.84)

    local closeX = C.CreatePillButton(f, "×", 24, 24, function() f:Hide() end)
    closeX:SetPoint("TOPRIGHT", -12, -12)

    local scroll = C.CreateScrollArea(f, 508, 326)
    scroll:SetPoint("TOPLEFT", 16, -62)
    local content = scroll.content

    local y = -6
    for i, itemText in ipairs(entry.items) do
        local row = C.CreateCard(content, 488, 52, C.COLORS.borderSubtle)
        row:SetPoint("TOPLEFT", 2, y)
        row:SetBackdropColor(0.085, 0.074, 0.064, 0.94)

        local txt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        txt:SetPoint("TOPLEFT", 10, -8)
        txt:SetWidth(468)
        txt:SetJustifyH("LEFT")
        txt:SetWordWrap(true)
        txt:SetText(string.format("|cFFF0CB7E%d.|r %s", i, itemText))
        txt:SetTextColor(0.92, 0.88, 0.80)

        local h = math.max(42, (txt:GetStringHeight() or 32) + 16)
        row:SetHeight(h)
        y = y - (h + 6)
    end
    scroll:SetContentHeight(math.abs(y) + 12)

    local btnHistory = C.CreatePillButton(f, "查看全部历史版本", 132, 28, function()
        f:Hide()
        Changelog.ShowHistory()
    end)
    btnHistory:SetPoint("BOTTOMLEFT", 16, 14)

    local btnOpen = C.CreatePillButton(f, "★ 立即打开手账 (/ft)", 152, 28, function()
        f:Hide()
        if AT.UI and AT.UI.Toggle then AT.UI.Toggle(true, "overview") end
    end, true)
    btnOpen:SetPoint("BOTTOMRIGHT", -96, 14)

    local btnOk = C.CreatePillButton(f, "知道了", 72, 28, function() f:Hide() end)
    btnOk:SetPoint("BOTTOMRIGHT", -16, 14)

    popupFrame = f
    return f
end

function Changelog.ShowWhatsNew()
    local f = Changelog.BuildWhatsNewPopup()
    if AT.root then
        AT.root.lastSeenVersion = AT.VERSION
    end
    f:Show()
    if f.Raise then f:Raise() end
end

function Changelog.MaybeShowOnLogin()
    if not AT.root then return end
    if not AT.GetSetting("showUpdatePopup") then return end
    if AT.root.lastSeenVersion == AT.VERSION then return end
    if type(InCombatLockdown) == "function" and InCombatLockdown() then
        pendingPopupAfterCombat = true
        return
    end
    AT.root.lastSeenVersion = AT.VERSION
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(2.4, function()
            if type(InCombatLockdown) == "function" and InCombatLockdown() then
                pendingPopupAfterCombat = true
                return
            end
            Changelog.ShowWhatsNew()
        end)
    else
        Changelog.ShowWhatsNew()
    end
end

function Changelog.OnCombatEnded()
    if pendingPopupAfterCombat then
        pendingPopupAfterCombat = false
        Changelog.ShowWhatsNew()
    end
end

function Changelog.ShowHistory()
    if not historyFrame then
        local C = AT.Charts
        local f = CreateFrame("Frame", "ForeverTaleChangelogHistory", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        f:SetSize(580, 500)
        f:SetPoint("CENTER", 0, 16)
        f:SetFrameStrata("DIALOG")
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:Hide()
        C.ApplyBox(f, C.COLORS.panelBg, C.COLORS.borderGold, 2)
        C.AddGoldCorners(f, 12, 2)

        if UISpecialFrames then
            table.insert(UISpecialFrames, "ForeverTaleChangelogHistory")
        end

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetText(string.format("◆ %s · 版本更新日志", AT.BRAND_ZH))
        title:SetTextColor(0.98, 0.84, 0.46)

        local closeX = C.CreatePillButton(f, "×", 24, 24, function() f:Hide() end)
        closeX:SetPoint("TOPRIGHT", -12, -12)

        local scroll = C.CreateScrollArea(f, 548, 404)
        scroll:SetPoint("TOPLEFT", 16, -48)
        local content = scroll.content

        local y = -6
        for idx, entry in ipairs(Changelog.ENTRIES) do
            local hdr = C.CreateCard(content, 526, 30, idx == 1 and C.COLORS.borderGold or C.COLORS.borderSubtle)
            hdr:SetPoint("TOPLEFT", 2, y)
            hdr:SetBackdropColor(idx == 1 and 0.16 or 0.10, idx == 1 and 0.12 or 0.085, 0.06, 0.96)

            local ht = hdr:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            ht:SetPoint("LEFT", 10, 0)
            ht:SetWidth(420)
            ht:SetJustifyH("LEFT")
            ht:SetWordWrap(false)
            ht:SetText(string.format("v%s  ·  %s", entry.version, entry.title))
            ht:SetTextColor(idx == 1 and 0.98 or 0.88, idx == 1 and 0.84 or 0.78, idx == 1 and 0.46 or 0.62)

            local hd = hdr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            hd:SetPoint("RIGHT", -10, 0)
            hd:SetText(entry.date)
            hd:SetTextColor(0.56, 0.52, 0.44)
            y = y - 36

            for _, ln in ipairs(entry.items) do
                local t = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                t:SetPoint("TOPLEFT", 14, y)
                t:SetWidth(504)
                t:SetJustifyH("LEFT")
                t:SetWordWrap(true)
                t:SetText("· " .. ln)
                t:SetTextColor(0.88, 0.84, 0.76)
                local h = math.max(18, (t:GetStringHeight() or 18) + 6)
                y = y - h
            end
            y = y - 10
        end
        scroll:SetContentHeight(math.abs(y) + 16)

        local closeBtn = C.CreatePillButton(f, "关闭", 82, 26, function() f:Hide() end, true)
        closeBtn:SetPoint("BOTTOMRIGHT", -16, 14)

        historyFrame = f
    end
    historyFrame:Show()
    if historyFrame.Raise then historyFrame:Raise() end
end
