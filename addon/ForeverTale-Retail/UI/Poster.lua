-- ForeverTale: Dual-Mode Shareable Travel Postcard Window
-- Mode 1: Season Report Card (暗金赛季战报)
-- Mode 2: Veteran Career Card (青金生涯总账)
-- Zero L1/L2/L3 tags, zero overlapping quote lines, Clean Screenshot Mode included.

local _, AT = ...
local L = AT.L

local Poster = {}
AT.Poster = Poster

local frame = nil
local currentMode = "season" -- "season" | "career"
local cleanMode = false

local function BuildFrame()
    if frame then return frame end
    local Charts = AT.Charts

    local f = CreateFrame("Frame", "ForeverTalePostcardFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(526, 496)
    f:SetPoint("CENTER", 0, 20)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    Charts.ApplyBox(f, { 0.055, 0.048, 0.042, 0.99 }, Charts.COLORS.borderBright, 2)
    Charts.AddGoldCorners(f, 14, 2)

    if UISpecialFrames then
        table.insert(UISpecialFrames, "ForeverTalePostcardFrame")
    end

    local inner = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    inner:SetPoint("TOPLEFT", 10, -10)
    inner:SetPoint("BOTTOMRIGHT", -10, 42)
    Charts.ApplyBox(inner, { 0.075, 0.064, 0.052, 0.98 }, Charts.COLORS.borderGold, 1)
    f.inner = inner

    -- Header
    local logo = inner:CreateTexture(nil, "ARTWORK")
    logo:SetSize(42, 42)
    logo:SetPoint("TOPLEFT", 14, -14)
    logo:SetTexture(AT.LOGO_TEXTURE)

    f.emblem = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.emblem:SetPoint("TOPLEFT", logo, "TOPRIGHT", 10, 0)
    f.emblem:SetTextColor(0.84, 0.68, 0.36)

    f.hero = inner:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.hero:SetPoint("TOPLEFT", f.emblem, "BOTTOMLEFT", 0, -2)

    f.sub = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.sub:SetPoint("TOPLEFT", f.hero, "BOTTOMLEFT", 0, -3)
    f.sub:SetTextColor(0.94, 0.79, 0.45)

    f.modeBadge = Charts.CreateCard(inner, 88, 22, Charts.COLORS.borderBright)
    f.modeBadge:SetPoint("TOPRIGHT", -14, -18)
    f.modeBadgeTxt = f.modeBadge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.modeBadgeTxt:SetPoint("CENTER", 0, 0)
    f.modeBadgeTxt:SetTextColor(1, 0.92, 0.70)

    local sep = inner:CreateTexture(nil, "ARTWORK")
    sep:SetPoint("TOPLEFT", 14, -68)
    sep:SetPoint("TOPRIGHT", -14, -68)
    sep:SetHeight(1)
    sep:SetColorTexture(0.60, 0.47, 0.24, 0.55)

    -- Middle: Ring + 6 KPI Tiles (2 rows x 3 cols)
    f.ring = Charts.CreateCircularProgressRing(inner, 102)
    f.ring:SetPoint("TOPLEFT", 16, -82)

    f.tiles = {}
    local tileW, tileH = 114, 54
    for i = 1, 6 do
        local col = (i - 1) % 3
        local row = math.floor((i - 1) / 3)
        local t = Charts.CreateCard(inner, tileW, tileH, i == 1 and Charts.COLORS.borderGold or Charts.COLORS.borderSubtle)
        t:SetPoint("TOPLEFT", 132 + col * (tileW + 7), -80 - row * (tileH + 7))
        t.lbl = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t.lbl:SetPoint("TOPLEFT", 7, -6)
        t.lbl:SetTextColor(0.62, 0.56, 0.48)
        t.val = t:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        t.val:SetPoint("TOPLEFT", 7, -21)
        t.val:SetWidth(tileW - 12)
        t.val:SetJustifyH("LEFT")
        t.val:SetWordWrap(false)
        t.sub = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t.sub:SetPoint("BOTTOMLEFT", 7, 5)
        t.sub:SetWidth(tileW - 12)
        t.sub:SetJustifyH("LEFT")
        t.sub:SetWordWrap(false)
        t.sub:SetTextColor(0.55, 0.50, 0.42)
        f.tiles[i] = t
    end

    -- 2 Highlight Bars
    f.bar1 = Charts.CreateHorizontalBarRow(inner, 476, false)
    f.bar1:SetPoint("TOPLEFT", 15, -206)
    f.bar2 = Charts.CreateHorizontalBarRow(inner, 476, false)
    f.bar2:SetPoint("TOPLEFT", 15, -242)

    -- Quote / Highlight Box (generous height, single-line header + single/double line quote + bottom meta)
    f.quoteBox = Charts.CreateCard(inner, 476, 102, Charts.COLORS.borderGold)
    f.quoteBox:SetPoint("TOPLEFT", 15, -284)

    f.qHl = f.quoteBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.qHl:SetPoint("TOPLEFT", 10, -10)
    f.qHl:SetWidth(456)
    f.qHl:SetJustifyH("LEFT")
    f.qHl:SetWordWrap(false)
    f.qHl:SetTextColor(0.96, 0.84, 0.48)

    f.qNote = f.quoteBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.qNote:SetPoint("TOPLEFT", 10, -34)
    f.qNote:SetWidth(456)
    f.qNote:SetJustifyH("LEFT")
    f.qNote:SetWordWrap(true)
    f.qNote:SetTextColor(0.90, 0.86, 0.78)

    f.qMeta = f.quoteBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.qMeta:SetPoint("BOTTOMLEFT", 10, 9)
    f.qMeta:SetWidth(456)
    f.qMeta:SetJustifyH("LEFT")
    f.qMeta:SetWordWrap(false)
    f.qMeta:SetTextColor(0.56, 0.51, 0.43)

    f.foot = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.foot:SetPoint("BOTTOM", 0, 10)
    f.foot:SetTextColor(0.55, 0.50, 0.42)

    -- Bottom Controls Bar (wider buttons so zero border collision)
    local ctrlBar = CreateFrame("Frame", nil, f)
    ctrlBar:SetPoint("BOTTOMLEFT", 10, 8)
    ctrlBar:SetPoint("BOTTOMRIGHT", -10, 8)
    ctrlBar:SetHeight(28)
    f.ctrlBar = ctrlBar

    f.btnSeason = Charts.CreatePillButton(ctrlBar, L["赛季战报手账"], 114, 24, function()
        currentMode = "season"
        Poster.Refresh()
    end)
    f.btnSeason:SetPoint("LEFT", 0, 0)

    f.btnCareer = Charts.CreatePillButton(ctrlBar, L["艾泽拉斯生涯手账"], 136, 24, function()
        currentMode = "career"
        Poster.Refresh()
    end)
    f.btnCareer:SetPoint("LEFT", f.btnSeason, "RIGHT", 6, 0)

    f.btnClean = Charts.CreatePillButton(ctrlBar, L["纯净截图模式"], 112, 24, function()
        cleanMode = true
        Poster.ApplyCleanMode()
    end, true)
    f.btnClean:SetPoint("RIGHT", -72, 0)

    f.btnClose = Charts.CreatePillButton(ctrlBar, L["关闭"], 66, 24, function()
        f:Hide()
    end)
    f.btnClose:SetPoint("RIGHT", 0, 0)

    f:SetScript("OnMouseUp", function(_, btn)
        if cleanMode and btn == "RightButton" then
            cleanMode = false
            Poster.ApplyCleanMode()
        end
    end)

    frame = f
    return f
end

function Poster.ApplyCleanMode()
    if not frame then return end
    if cleanMode then
        frame.ctrlBar:Hide()
        frame.inner:ClearAllPoints()
        frame.inner:SetPoint("TOPLEFT", 10, -10)
        frame.inner:SetPoint("BOTTOMRIGHT", -10, 10)
        AT.Print("已进入纯净截图模式，右键卡片可恢复按钮。")
    else
        frame.ctrlBar:Show()
        frame.inner:ClearAllPoints()
        frame.inner:SetPoint("TOPLEFT", 10, -10)
        frame.inner:SetPoint("BOTTOMRIGHT", -10, 42)
    end
end

function Poster.RefreshIfVisible()
    if frame and frame:IsShown() then Poster.Refresh() end
end

function Poster.Refresh()
    if not frame then return end
    AT.EnsureJournalData()
    local c = AT.GetCharacter()
    if not c then return end
    local Charts = AT.Charts
    local cc = AT.GetClassColor(c.meta.classFile)
    local archFull = AT.Life and AT.Life.GetPlayerArchetype(c) or L["艾泽拉斯新旅人"]
    local latestNote = (c.life and c.life.notes and c.life.notes[1]) or nil

    frame.hero:SetText(c.meta.name or "")
    frame.hero:SetTextColor(cc[1], cc[2], cc[3])
    frame.btnSeason:SetActive(currentMode == "season")
    frame.btnCareer:SetActive(currentMode == "career")

    if currentMode == "season" then
        frame:SetBackdropBorderColor(0.94, 0.76, 0.36, 1)
        frame.inner:SetBackdropBorderColor(0.62, 0.48, 0.24, 0.92)
        frame.emblem:SetText("★ FOREVERTALE · 赛季战报手账 ★")
        frame.emblem:SetTextColor(0.84, 0.68, 0.36)
        frame.sub:SetText(string.format("Lv.%d %s · %s · %s", c.meta.level or 1, c.meta.className or "", c.meta.realm or "", archFull))
        frame.modeBadgeTxt:SetText("赛季战报")

        local score = (c.season and c.season.score) or 0
        frame.ring:SetTint({ 0.94, 0.76, 0.36 })
        frame.ring:SetProgress(c.meta.level, math.min(100, math.floor(score / 30)), AT.FormatNumber(score), "大秘境评分")

        local timedRate = (c.season.runsTotal or 0) > 0 and (c.season.runsTimed / c.season.runsTotal * 100) or 0
        local pvpBest, pvpLbl = AT.Season.GetHighestPvPRating(c)
        local vStats = AT.Vault.GetVaultStats(c)
        local cf = AT.Vault.GetCashflowStats(c)

        local data = {
            { "当前装等", tostring(c.meta.ilvl or 0), "实装 " .. tostring(c.meta.ilvlEquipped or 0), Charts.COLORS.textGold },
            { "最高限时", (c.season.highestKey or 0) > 0 and ("+" .. c.season.highestKey .. " ★") or "--", c.season.highestMapName ~= "" and c.season.highestMapName or "未通关", Charts.COLORS.textGreen },
            { "赛季限时率", (c.season.runsTotal or 0) > 0 and string.format("%.1f%%", timedRate) or "--", string.format("%d/%d 钥匙", c.season.runsTimed or 0, c.season.runsTotal or 0), Charts.COLORS.textTeal },
            { "团本进度", AT.Season.GetWeeklyRaidSummaryText(c), "本周进度", Charts.COLORS.textPurple },
            { "地下堡/PvP", string.format("%d 堡", c.season.delves.completedSinceInstall or 0), pvpBest > 0 and (pvpLbl .. " " .. pvpBest) or ("伙伴 Lv." .. (c.season.delves.companionLevel or 0)), Charts.COLORS.textGold },
            { "低保记录", vStats.totalWeeks > 0 and string.format("%d/%d 周", vStats.itemWeeks, vStats.totalWeeks) or string.format("本周 %d/9", c.vault.unlockedCount or 0), vStats.itemWeeks > 0 and string.format("均增 +%.1f 装等", vStats.avgIlvlDelta) or "宏伟宝库", Charts.COLORS.textGreen },
        }
        for i = 1, 6 do
            local d = data[i]
            frame.tiles[i].lbl:SetText(d[1])
            frame.tiles[i].val:SetText(d[2])
            frame.tiles[i].val:SetTextColor(d[4][1], d[4][2], d[4][3])
            frame.tiles[i].sub:SetText(d[3])
        end

        local buddies = AT.Season.GetPremadeSynergy(c, 2)
        local b1, b2 = buddies[1], buddies[2]
        if b1 then
            local g1 = b1.winGain and string.format(" (%+.1f%%)", b1.winGain) or ""
            frame.bar1:SetRow("黄金搭档 #1：" .. b1.name, string.format("%d 次 · %.0f%%%s", b1.runs, b1.rate, g1), 1.0, "gold")
        else
            frame.bar1:SetRow("黄金搭档 #1：待与车队并肩通关", "", 0.10, "muted")
        end
        if b2 then
            local g2 = b2.winGain and string.format(" (%+.1f%%)", b2.winGain) or ""
            local ratio = b1 and b1.runs > 0 and (b2.runs / b1.runs) or 0.7
            frame.bar2:SetRow("黄金搭档 #2：" .. b2.name, string.format("%d 次 · %.0f%%%s", b2.runs, b2.rate, g2), ratio, "teal")
        else
            frame.bar2:SetRow("黄金搭档 #2：持续记录中", "", 0.08, "muted")
        end

        local burnTxt = cf.burnRateCopperPerHour and (" · 燃金 " .. AT.FormatGoldCompact(cf.burnRateCopperPerHour) .. "/h") or ""
        local hardest = AT.Season.GetHardestBosses(c, 1)[1]
        local bossTxt = hardest and string.format(" · %s 灭%d把", hardest.name, hardest.kills > 0 and hardest.wipesBeforeFirstKill or hardest.wipes) or ""
        frame.qHl:SetText(string.format("★ 本季战绩：大秘评分 %s · 限时 %d/%d%s%s",
            AT.FormatNumber(score), c.season.runsTimed or 0, c.season.runsTotal or 0, bossTxt, burnTxt))
        frame.qNote:SetText(latestNote and ("“" .. latestNote.text .. "”") or "“记录每一次限时冲层与并肩开荒的难忘瞬间。”")
        frame.qMeta:SetText("—— 留念于 " .. AT.DateKey())
    else
        frame:SetBackdropBorderColor(0.30, 0.80, 0.76, 1)
        frame.inner:SetBackdropBorderColor(0.26, 0.68, 0.64, 0.90)
        frame.emblem:SetText("★ FOREVERTALE · 艾泽拉斯生涯手账 ★")
        frame.emblem:SetTextColor(0.45, 0.90, 0.86)
        local wb = AT.Warband.GetSuperlatives()
        frame.sub:SetText(string.format("Lv.%d %s · %s · 战团 %d 角色", c.meta.level or 1, c.meta.className or "", c.meta.realm or "", wb.charCount))
        frame.modeBadgeTxt:SetText("生涯总账")

        local pts = (c.explore and c.explore.totalPoints) or 0
        frame.ring:SetTint({ 0.34, 0.86, 0.82 })
        frame.ring:SetProgress(c.meta.level, math.min(100, math.floor(pts / 350)), AT.FormatNumber(pts), "成就点数")

        local playedTotal = AT.Life.GetLivePlayedSeconds(c)
        local gs = AT.Grudge.GetSummary()
        local perks = c.vault and c.vault.perks or { points = 0, maxPoints = 1000 }
        local expDone, expTotal = c.explore.exploreDone or 0, c.explore.exploreTotal or 0
        local expPct = expTotal > 0 and math.floor((expDone / expTotal) * 100) or 0

        local data = {
            { "总冒险时长", AT.FormatDuration(playedTotal), string.format("战团 %d 角色", wb.charCount), Charts.COLORS.textGold },
            { "坐骑收藏", tostring(c.collections.mounts or 0) .. " 匹", string.format("圆梦 %d 项", gs.wonCount), Charts.COLORS.textPurple },
            { "幻化与战宠", AT.FormatNumber(c.collections.transmog or 0), string.format("宠%d · 玩%d", c.collections.pets or 0, c.collections.toys or 0), Charts.COLORS.textTeal },
            { "本月商栈", string.format("%d/%d", perks.points or 0, perks.maxPoints or 1000), "商栈币 " .. AT.FormatNumber(c.vault.tender or 0), Charts.COLORS.textGreen },
            { "全图探索", string.format("%d/%d", expDone, expTotal), string.format("探索率 %d%%", expPct), Charts.COLORS.textGold },
            { "随身/战团", AT.FormatGoldCompact(c.gold.current or 0), "战团 " .. AT.FormatGoldCompact(wb.totalGold), Charts.COLORS.textGold },
        }
        for i = 1, 6 do
            local d = data[i]
            frame.tiles[i].lbl:SetText(d[1])
            frame.tiles[i].val:SetText(d[2])
            frame.tiles[i].val:SetTextColor(d[4][1], d[4][2], d[4][3])
            frame.tiles[i].sub:SetText(d[3])
        end

        local zones = AT.Life.GetTopZones(c, 2)
        if zones[1] then
            frame.bar1:SetRow("最深足迹 #1：" .. zones[1].name, AT.FormatDuration(zones[1].sec), 1.0, "teal")
        else
            frame.bar1:SetRow("最深足迹 #1：暂无记录", "", 0.10, "muted")
        end
        if zones[2] then
            local ratio = zones[1] and zones[1].sec > 0 and (zones[2].sec / zones[1].sec) or 0.6
            frame.bar2:SetRow("最深足迹 #2：" .. zones[2].name, AT.FormatDuration(zones[2].sec), ratio, "purple")
        else
            frame.bar2:SetRow("最深足迹 #2：旅途足迹沉淀中", "", 0.08, "muted")
        end

        local st = c.life and c.life.stats or {}
        frame.qHl:SetText(string.format("★ 生涯：任务 %s · 炉石 %s · 小动物 %s · 刷本 %d 次",
            AT.FormatNumber(st.quests or 0), AT.FormatNumber(st.hearthstones or 0),
            AT.FormatNumber(st.critters or 0), gs.totalRuns))
        frame.qNote:SetText(latestNote and ("“" .. latestNote.text .. "”") or "“走过的每一张地图与坚持的每一次刷本，都在这本手账里。”")
        frame.qMeta:SetText("—— 艾泽拉斯永恒手账 · " .. AT.DateKey())
    end

    frame.foot:SetText(string.format("ForeverTale v%s · 艾泽拉斯永恒手账", AT.VERSION))
end

function Poster.Toggle(mode)
    BuildFrame()
    if mode == "season" or mode == "career" then
        currentMode = mode
    end
    if frame:IsShown() and not mode then
        frame:Hide()
    else
        cleanMode = false
        Poster.ApplyCleanMode()
        Poster.Refresh()
        frame:Show()
    end
end
