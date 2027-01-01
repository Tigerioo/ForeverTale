-- ForeverTale: Chapter 2 — Season Journey & Cross-Warband Companions (赛季征途 · 854x600)
-- Accordion sub-views: "mplus" (大秘境轨迹) | "raid" (团本与地下堡) | "pvp" (评级 PvP) | "allies" (故人重逢录)

local _, AT = ...
local L = AT.L
local UI = AT.UI
local VV = AT.VisualViews

UI.RegisterChapter("season", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)
    p.subMode = "mplus"
    p.allyQuery = ""
    p.allyPage = 1
    p.selectedAlly = nil

    p.topStrip = UI.CreateTopStrip(p)

    local mplusHost  = CreateFrame("Frame", nil, p); mplusHost:SetPoint("TOPLEFT", 0, -40);  mplusHost:SetSize(854, 560)
    local raidHost   = CreateFrame("Frame", nil, p); raidHost:SetPoint("TOPLEFT", 0, -40);   raidHost:SetSize(854, 560); raidHost:Hide()
    local pvpHost    = CreateFrame("Frame", nil, p); pvpHost:SetPoint("TOPLEFT", 0, -40);    pvpHost:SetSize(854, 560); pvpHost:Hide()
    local alliesHost = CreateFrame("Frame", nil, p); alliesHost:SetPoint("TOPLEFT", 0, -40); alliesHost:SetSize(854, 560); alliesHost:Hide()

    -- ========================================================================
    -- SUB-VIEW 1: 大秘境轨迹 (mplus)
    -- ========================================================================
    local dungCard = Charts.CreateCard(mplusHost, 476, 560, Charts.COLORS.borderSubtle)
    dungCard:SetPoint("TOPLEFT", 0, 0)
    UI.AddCardHeader(dungCard, "本季 8 地下城最高战绩与提分短板", "点击单本查看详情 >")

    p.dungRows = {}
    for i = 1, 8 do
        local row = CreateFrame("Button", nil, dungCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(456, 56)
        row:SetPoint("TOPLEFT", 10, -34 - (i - 1) * 60)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.ico = Charts.CreateIconSlot(row, 38)
        row.ico:SetPoint("LEFT", 8, 0)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 54, -9)
        row.name:SetWidth(240)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.sub:SetPoint("BOTTOMLEFT", 54, 9)
        row.sub:SetWidth(270)
        row.sub:SetJustifyH("LEFT")
        row.sub:SetWordWrap(false)
        row.sub:SetTextColor(0.62, 0.56, 0.48)

        row.lv = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        row.lv:SetPoint("TOPRIGHT", -12, -8)

        row.sc = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.sc:SetPoint("BOTTOMRIGHT", -12, 9)
        row.sc:SetTextColor(0.48, 0.90, 0.86)

        row:SetScript("OnEnter", function(s)
            if not s._mapID then return end
            s:SetBackdropBorderColor(0.96, 0.80, 0.36, 1)
            UI.ShowSimpleTooltip(s, s._mapName or "地下城", {
                { "点击进入单本战绩、最佳路线与队友历史", 0.48, 0.90, 0.86 },
            }, "ANCHOR_RIGHT")
        end)
        row:SetScript("OnLeave", function(s)
            if GameTooltip then GameTooltip:Hide() end
            s:SetBackdropBorderColor(0.34, 0.28, 0.20, 0.78)
        end)
        row:SetScript("OnClick", function(s)
            if s._mapID then UI.OpenDrilldown("season_dungeon", { mapID = s._mapID }) end
        end)
        p.dungRows[i] = row
    end
    p.dungEmpty = dungCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.dungEmpty:SetPoint("CENTER", 0, 0)
    p.dungEmpty:SetText("完成任意大秘境后将自动呈现 8 地下城评分与短板建议")
    p.dungEmpty:SetTextColor(0.56, 0.50, 0.42)

    p.upgradeBanner = dungCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.upgradeBanner:SetPoint("BOTTOMLEFT", 12, 10)
    p.upgradeBanner:SetWidth(452)
    p.upgradeBanner:SetJustifyH("LEFT")
    p.upgradeBanner:SetWordWrap(false)
    p.upgradeBanner:SetTextColor(0.96, 0.82, 0.44)

    -- Right Top: Weekly Score Climb + Lucky/Curse Map (368x236)
    local chartCard = Charts.CreateCard(mplusHost, 368, 236, Charts.COLORS.borderSubtle)
    chartCard:SetPoint("TOPLEFT", 486, 0)
    UI.AddCardHeader(chartCard, "周度评分爬坡趋势")

    p.weekChart = Charts.CreateVerticalBarChart(chartCard, 348, 152, 8)
    p.weekChart:SetPoint("TOPLEFT", 10, -34)

    p.luckyTxt = chartCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.luckyTxt:SetPoint("BOTTOMLEFT", 12, 12)
    p.luckyTxt:SetWidth(344)
    p.luckyTxt:SetJustifyH("LEFT")
    p.luckyTxt:SetWordWrap(false)
    p.luckyTxt:SetTextColor(0.45, 0.90, 0.61)

    -- Right Bottom: Golden Premade Synergy TOP 5 (368x314)
    local tmCard = Charts.CreateCard(mplusHost, 368, 314, Charts.COLORS.borderGold)
    tmCard:SetPoint("TOPLEFT", 486, -246)
    UI.AddCardHeader(tmCard, "黄金车队默契榜 TOP 5")

    local toAlliesBtn = Charts.CreatePillButton(tmCard, "全部战友 >", 78, 20, function()
        UI.SelectTab("season", "allies")
    end)
    toAlliesBtn:SetPoint("TOPRIGHT", -10, -6)

    p.tmRows = {}
    for i = 1, 5 do
        local row = CreateFrame("Button", nil, tmCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(348, 46)
        row:SetPoint("TOPLEFT", 10, -36 - (i - 1) * 52)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 10, -7)
        row.name:SetWidth(210)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.sub:SetPoint("BOTTOMLEFT", 10, 7)
        row.sub:SetWidth(230)
        row.sub:SetJustifyH("LEFT")
        row.sub:SetWordWrap(false)
        row.sub:SetTextColor(0.62, 0.56, 0.48)

        row.stat = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.stat:SetPoint("RIGHT", -10, 0)
        row.stat:SetTextColor(0.45, 0.90, 0.61)

        row:SetScript("OnClick", function(s)
            if s._tmName then UI.OpenDrilldown("season_buddy", { name = s._tmName }) end
        end)
        p.tmRows[i] = row
    end
    p.tmEmpty = tmCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.tmEmpty:SetPoint("CENTER", 0, -10)
    p.tmEmpty:SetWidth(310)
    p.tmEmpty:SetText("与固定队友通关大秘境后，自动统计胜率与最高层数")
    p.tmEmpty:SetTextColor(0.56, 0.50, 0.42)

    -- ========================================================================
    -- SUB-VIEW 2: 团本开荒 & 地下堡 (raid)
    -- ========================================================================
    local raidCard = Charts.CreateCard(raidHost, 466, 560, Charts.COLORS.borderSubtle)
    raidCard:SetPoint("TOPLEFT", 0, 0)
    UI.AddCardHeader(raidCard, "团队副本开荒韧性与本周 CD", "点击查看灭团曲线 >")

    p.raidRows = {}
    for i = 1, 9 do
        local row = CreateFrame("Button", nil, raidCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(446, 50)
        row:SetPoint("TOPLEFT", 10, -34 - (i - 1) * 55)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 10, -8)
        row.name:SetWidth(310)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.sub:SetPoint("BOTTOMLEFT", 10, 8)
        row.sub:SetWidth(330)
        row.sub:SetJustifyH("LEFT")
        row.sub:SetWordWrap(false)
        row.sub:SetTextColor(0.62, 0.56, 0.48)

        row.val = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.val:SetPoint("RIGHT", -10, 0)

        row:SetScript("OnClick", function(s)
            if s._bossRec then UI.OpenDrilldown("season_boss", { boss = s._bossRec }) end
        end)
        p.raidRows[i] = row
    end
    p.raidEmpty = raidCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.raidEmpty:SetPoint("CENTER", 0, 0)
    p.raidEmpty:SetWidth(380)
    p.raidEmpty:SetText("本周进入团队副本后，自动同步首领 CD 与开荒尝试记录")
    p.raidEmpty:SetTextColor(0.56, 0.50, 0.42)

    local delveCard = Charts.CreateCard(raidHost, 378, 560, Charts.COLORS.borderGold)
    delveCard:SetPoint("TOPLEFT", 476, 0)
    UI.AddCardHeader(delveCard, "地下堡冒险与伙伴档案")

    p.delvePartner = delveCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    p.delvePartner:SetPoint("TOPLEFT", 14, -40)
    p.delvePartner:SetTextColor(0.98, 0.82, 0.44)

    p.delveMeta = delveCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.delveMeta:SetPoint("TOPLEFT", 14, -68)
    p.delveMeta:SetWidth(350)
    p.delveMeta:SetJustifyH("LEFT")
    p.delveMeta:SetWordWrap(true)
    p.delveMeta:SetTextColor(0.66, 0.60, 0.52)

    p.delveRows = {}
    for i = 1, 8 do
        local row = Charts.CreateCard(delveCard, 354, 46, Charts.COLORS.borderSubtle)
        row:SetPoint("TOPLEFT", 12, -108 - (i - 1) * 52)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 10, -7)
        row.name:SetWidth(230)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.sub:SetPoint("BOTTOMLEFT", 10, 7)
        row.sub:SetTextColor(0.60, 0.54, 0.46)
        row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.tag:SetPoint("RIGHT", -10, 0)
        p.delveRows[i] = row
    end
    p.delveEmpty = delveCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.delveEmpty:SetPoint("CENTER", 0, -40)
    p.delveEmpty:SetWidth(320)
    p.delveEmpty:SetText("通关任意地下堡后将自动记录耗时与无伤挑战成绩")
    p.delveEmpty:SetTextColor(0.56, 0.50, 0.42)

    -- ========================================================================
    -- SUB-VIEW 3: 评级 PvP (pvp)
    -- ========================================================================
    p.pvpCards = {}
    for i = 1, 5 do
        local col = (i - 1) % 3
        local rowIdx = math.floor((i - 1) / 3)
        local card = Charts.CreateCard(pvpHost, 278, 174, Charts.COLORS.borderGold)
        card:SetPoint("TOPLEFT", col * 288, -rowIdx * 186)

        card.title = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        card.title:SetPoint("TOPLEFT", 14, -14)
        card.title:SetTextColor(0.96, 0.82, 0.44)

        card.rating = card:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        card.rating:SetPoint("CENTER", 0, 8)
        card.rating:SetTextColor(0.48, 0.90, 0.86)

        card.wl = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        card.wl:SetPoint("BOTTOM", 0, 34)
        card.wl:SetTextColor(0.90, 0.86, 0.76)

        card.sub = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        card.sub:SetPoint("BOTTOM", 0, 14)
        card.sub:SetTextColor(0.62, 0.56, 0.48)
        p.pvpCards[i] = card
    end

    local pvpHonorCard = Charts.CreateCard(pvpHost, 278, 174, Charts.COLORS.borderSubtle)
    pvpHonorCard:SetPoint("TOPLEFT", 2 * 288, -186)
    UI.AddCardHeader(pvpHonorCard, "生涯荣誉总览")
    p.pvpHonorLv = pvpHonorCard:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    p.pvpHonorLv:SetPoint("CENTER", 0, 10)
    p.pvpHonorLv:SetTextColor(0.98, 0.78, 0.34)
    p.pvpHonorHK = pvpHonorCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    p.pvpHonorHK:SetPoint("BOTTOM", 0, 24)
    p.pvpHonorHK:SetTextColor(0.86, 0.82, 0.74)

    -- ========================================================================
    -- SUB-VIEW 4: 故人重逢 · 跨战团同行战友录 (allies)
    -- ========================================================================
    local allyLeft = Charts.CreateCard(alliesHost, 526, 560, Charts.COLORS.borderSubtle)
    allyLeft:SetPoint("TOPLEFT", 0, 0)
    UI.AddCardHeader(allyLeft, "跨战团同行战友录（隔 6 小时再遇自动提醒）")

    p.allySearch = Charts.CreateSearchBox(allyLeft, 196, 22, "搜索战友名/副本/备注...", function(q)
        p.allyQuery = q
        p.allyPage = 1
        p:Refresh(AT.GetCharacter())
    end)
    p.allySearch:SetPoint("TOPLEFT", 10, -34)

    p.allyPrev = Charts.CreatePillButton(allyLeft, "<", 24, 22, function()
        if p.allyPage > 1 then p.allyPage = p.allyPage - 1; p:Refresh(AT.GetCharacter()) end
    end)
    p.allyPrev:SetPoint("TOPRIGHT", -66, -34)

    p.allyPageTxt = allyLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.allyPageTxt:SetPoint("LEFT", p.allyPrev, "RIGHT", 4, 0)
    p.allyPageTxt:SetWidth(30)
    p.allyPageTxt:SetJustifyH("CENTER")

    p.allyNext = Charts.CreatePillButton(allyLeft, ">", 24, 22, function()
        p.allyPage = p.allyPage + 1; p:Refresh(AT.GetCharacter())
    end)
    p.allyNext:SetPoint("TOPRIGHT", -10, -34)

    p.allyRows = {}
    for i = 1, 8 do
        local row = CreateFrame("Button", nil, allyLeft, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(506, 54)
        row:SetPoint("TOPLEFT", 10, -64 - (i - 1) * 60)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 10, -8)
        row.name:SetWidth(270)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.sub:SetPoint("BOTTOMLEFT", 10, 8)
        row.sub:SetWidth(330)
        row.sub:SetJustifyH("LEFT")
        row.sub:SetWordWrap(false)
        row.sub:SetTextColor(0.62, 0.56, 0.48)

        row.runs = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.runs:SetPoint("TOPRIGHT", -10, -8)
        row.runs:SetTextColor(0.96, 0.80, 0.40)

        row.ago = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.ago:SetPoint("BOTTOMRIGHT", -10, 8)
        row.ago:SetTextColor(0.48, 0.90, 0.86)

        row:SetScript("OnClick", function(s)
            if s._ally then
                p.selectedAlly = s._ally.fullName
                p:Refresh(AT.GetCharacter())
            end
        end)
        p.allyRows[i] = row
    end
    p.allyEmpty = allyLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.allyEmpty:SetPoint("CENTER", 0, -20)
    p.allyEmpty:SetWidth(420)
    p.allyEmpty:SetText("与队友组队通关地下城、大秘境或团本后，将自动静默建档；\n日后换任何战团小号再次同队，都会轻声提醒「故人重逢」。")
    p.allyEmpty:SetTextColor(0.58, 0.52, 0.44)

    -- Right Companion Dossier Card (318x560)
    local allyRight = Charts.CreateCard(alliesHost, 318, 560, Charts.COLORS.borderGold)
    allyRight:SetPoint("TOPLEFT", 536, 0)
    UI.AddCardHeader(allyRight, "战友同行档案")

    p.adName = allyRight:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    p.adName:SetPoint("TOPLEFT", 14, -38)
    p.adName:SetWidth(290)
    p.adName:SetJustifyH("LEFT")
    p.adName:SetWordWrap(false)

    p.adMeta = allyRight:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.adMeta:SetPoint("TOPLEFT", 14, -64)
    p.adMeta:SetWidth(290)
    p.adMeta:SetJustifyH("LEFT")
    p.adMeta:SetWordWrap(true)
    p.adMeta:SetTextColor(0.70, 0.64, 0.54)

    p.adNote = allyRight:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.adNote:SetPoint("TOPLEFT", 14, -120)
    p.adNote:SetWidth(290)
    p.adNote:SetJustifyH("LEFT")
    p.adNote:SetWordWrap(true)
    p.adNote:SetTextColor(0.96, 0.84, 0.48)

    p.adEditBtn = Charts.CreatePillButton(allyRight, "编辑战友备注", 118, 26, function()
        local all = AT.Companions and AT.Companions.GetAll() or {}
        for _, r in ipairs(all) do
            if r.fullName == p.selectedAlly then
                UI.ShowTextInputPopup("为 " .. r.name .. " 写一句备注", r.note or "", function(txt)
                    AT.Companions.SetNote(r.fullName, txt)
                end)
                break
            end
        end
    end, true)
    p.adEditBtn:SetPoint("TOPLEFT", 14, -162)

    local instHdr = allyRight:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    instHdr:SetPoint("TOPLEFT", 14, -206)
    instHdr:SetText("共同征战过的副本")
    instHdr:SetTextColor(0.94, 0.80, 0.48)

    p.adInstRows = {}
    for i = 1, 9 do
        local ln = allyRight:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ln:SetPoint("TOPLEFT", 14, -234 - (i - 1) * 28)
        ln:SetWidth(290)
        ln:SetJustifyH("LEFT")
        ln:SetWordWrap(false)
        ln:SetTextColor(0.86, 0.82, 0.74)
        p.adInstRows[i] = ln
    end

    function p:SetSubMode(mode)
        self.subMode = mode or "mplus"
        mplusHost:SetShown(self.subMode == "mplus")
        raidHost:SetShown(self.subMode == "raid")
        pvpHost:SetShown(self.subMode == "pvp")
        alliesHost:SetShown(self.subMode == "allies")
    end

    function p:Refresh(c)
        c = c or AT.GetCharacter()
        if not c then return end
        local s = c.season or {}
        local timedRate = (s.runsTotal or 0) > 0 and math.floor(((s.runsTimed or 0) / s.runsTotal) * 100 + 0.5) or 0
        p.topStrip:SetTexts(
            string.format("◆ 赛季征途 · 评分 %s", AT.FormatNumber(s.score or 0)),
            string.format("限时 %d/%d (%d%%) · 最高 +%d", s.runsTimed or 0, s.runsTotal or 0, timedRate, s.highestKey or 0),
            string.format("本周 %d 次 · 装等 %d", s.runsThisWeek or 0, c.meta.ilvl or 0)
        )

        if p.subMode == "mplus" then
            local maps = AT.Season and AT.Season.GetSortedMaps and AT.Season.GetSortedMaps(c) or {}
            p.dungEmpty:SetShown(#maps == 0)
            for i = 1, 8 do
                local row = p.dungRows[i]
                local m = maps[i]
                if m then
                    row:Show()
                    row._mapID = m.mapID
                    row._mapName = m.name
                    row.ico:SetIcon(m.texture or 525134, (m.bestLevel or 0) >= 10 and 4 or ((m.bestLevel or 0) >= 6 and 3 or 2))
                    row.name:SetText(AT.TruncateUTF8(m.name or "", 18))
                    row.sub:SetText(string.format("累计 %d 次 · 限时 %d 次 · 最佳 %s",
                        m.runsTotal or 0, m.runsTimed or 0, (m.bestDurationSec or 0) > 0 and AT.FormatTimerMS(m.bestDurationSec * 1000) or "--"))
                    row.lv:SetText((m.bestLevel or 0) > 0 and string.format("+%d", m.bestLevel) or "--")
                    row.lv:SetTextColor(m.bestOnTime and 0.45 or 0.92, m.bestOnTime and 0.90 or 0.62, m.bestOnTime and 0.61 or 0.36)
                    row.sc:SetText(string.format("%s 分", AT.FormatNumber(m.bestScore or 0)))
                else
                    row:Hide()
                end
            end

            local sugg = AT.Season and AT.Season.GetUpgradeSuggestions and AT.Season.GetUpgradeSuggestions(c) or {}
            if #sugg > 0 then
                local parts = {}
                for _, sg in ipairs(sugg) do
                    table.insert(parts, string.format("%s +%d(约+%d分)", AT.TruncateUTF8(sg.name, 8), sg.targetLevel, sg.estGain))
                end
                p.upgradeBanner:SetText("★ 短板提分建议：" .. table.concat(parts, "  ·  "))
            else
                p.upgradeBanner:SetText("")
            end

            local snaps = s.weeklySnapshots or {}
            local chartItems = {}
            local startIdx = math.max(1, #snaps - 7)
            for idx = startIdx, #snaps do
                local sn = snaps[idx]
                table.insert(chartItems, {
                    label = (sn.weekKey or ""):gsub("^%d+%-", ""),
                    value = math.max(1, sn.score or 0),
                    accent = idx == #snaps and "gold" or "teal",
                    tooltipTitle = sn.weekKey or "本周",
                    tooltipLines = { string.format("评分 %s · 装等 %d", AT.FormatNumber(sn.score or 0), sn.ilvl or 0) },
                })
            end
            p.weekChart:SetData(chartItems)

            local lucky, curse = AT.Season and AT.Season.GetLuckyAndCurse and AT.Season.GetLuckyAndCurse(c)
            if lucky then
                local txt = string.format("★ 福地本：%s (%d%%限时)", AT.TruncateUTF8(lucky.name, 10), math.floor(lucky.rate + 0.5))
                if curse then
                    txt = txt .. string.format("  ·  克星本：%s (%d%%)", AT.TruncateUTF8(curse.name, 8), math.floor(curse.rate + 0.5))
                end
                p.luckyTxt:SetText(txt)
            else
                p.luckyTxt:SetText("单本打满 3 次后自动识别福地本与克星本")
            end

            local premade = AT.Season and AT.Season.GetPremadeSynergy and AT.Season.GetPremadeSynergy(c, 5) or {}
            p.tmEmpty:SetShown(#premade == 0)
            for i = 1, 5 do
                local row = p.tmRows[i]
                local tm = premade[i]
                if tm then
                    row:Show()
                    row._tmName = tm.name
                    local cc = AT.GetClassColor(tm.classFile)
                    row.name:SetText(tm.name or "")
                    row.name:SetTextColor(cc[1], cc[2], cc[3])
                    row.sub:SetText(string.format("同打 %d 次 · 最高 +%d", tm.runs or 0, tm.highestKey or 0))
                    row.stat:SetText(string.format("%d%% 限时", math.floor((tm.timedRate or 0) + 0.5)))
                else
                    row:Hide()
                end
            end

        elseif p.subMode == "raid" then
            local encList = {}
            for k, rec in pairs(s.raidEncounters or {}) do
                table.insert(encList, { key = k, rec = rec })
            end
            table.sort(encList, function(a, b) return (a.rec.lastTs or 0) > (b.rec.lastTs or 0) end)
            local lockouts = s.raidLockouts or {}
            local display = {}
            for _, lk in ipairs(lockouts) do
                table.insert(display, {
                    name = string.format("%s (%s)", lk.name or "团本", lk.difficultyName or ""),
                    sub = lk.locked and "本周进度已锁定" or "本周可攻略",
                    val = string.format("%d / %d", lk.defeated or 0, lk.total or 0),
                    valCol = Charts.COLORS.textGold,
                })
            end
            for _, e in ipairs(encList) do
                table.insert(display, {
                    bossRec = e.rec,
                    name = string.format("%s · %s", e.rec.bossName or "首领", e.rec.instanceName or ""),
                    sub = string.format("累计尝试 %d 次 · 击杀 %d 次", e.rec.pulls or 0, e.rec.kills or 0),
                    val = (e.rec.kills or 0) > 0 and "已击杀 >" or "开荒中 >",
                    valCol = (e.rec.kills or 0) > 0 and Charts.COLORS.textGreen or Charts.COLORS.textTeal,
                })
            end
            p.raidEmpty:SetShown(#display == 0)
            for i = 1, 9 do
                local row = p.raidRows[i]
                local d = display[i]
                if d then
                    row:Show()
                    row._bossRec = d.bossRec
                    row.name:SetText(AT.TruncateUTF8(d.name, 26))
                    row.sub:SetText(d.sub)
                    row.val:SetText(d.val)
                    row.val:SetTextColor(d.valCol[1], d.valCol[2], d.valCol[3])
                else
                    row:Hide()
                end
            end

            local dv = s.delves or {}
            p.delvePartner:SetText(string.format("%s · Lv.%d",
                (dv.companionName and dv.companionName ~= "") and dv.companionName or "地下堡伙伴", dv.companionLevel or 0))
            p.delveMeta:SetText(string.format("建档以来累计通关 %d 次地下堡（其中零阵亡通关 %d 次）",
                dv.completedSinceInstall or 0, dv.t11ZeroDeathSinceInstall or 0))
            local dlog = dv.log or {}
            p.delveEmpty:SetShown(#dlog == 0)
            for i = 1, 8 do
                local row = p.delveRows[i]
                local it = dlog[i]
                if it then
                    row:Show()
                    row.name:SetText(AT.TruncateUTF8(it.zone or "地下堡", 18))
                    row.sub:SetText(string.format("%s · 耗时 %s", VV.FormatShortDate(it.ts), AT.FormatDuration(it.durationSec or 0)))
                    row.tag:SetText(it.zeroDeath and (UI.CHECK_ICON .. " 零阵亡") or string.format("阵亡 %d 次", it.deaths or 0))
                    row.tag:SetTextColor(it.zeroDeath and 0.45 or 0.92, it.zeroDeath and 0.90 or 0.50, it.zeroDeath and 0.61 or 0.46)
                else
                    row:Hide()
                end
            end

        elseif p.subMode == "pvp" then
            local pv = s.pvp or {}
            local specs = {
                { key = "shuffle", label = "单排轮斗" },
                { key = "blitz",   label = "评级战场闪电战" },
                { key = "2v2",     label = "2v2 竞技场" },
                { key = "3v3",     label = "3v3 竞技场" },
                { key = "rbg",     label = "评级战场" },
            }
            for i, sp in ipairs(specs) do
                local card = p.pvpCards[i]
                local b = pv.brackets and pv.brackets[sp.key]
                card.title:SetText("◆ " .. sp.label)
                if b and ((b.rating or 0) > 0 or (b.played or 0) > 0) then
                    card.rating:SetText(AT.FormatNumber(b.rating or 0))
                    local wr = (b.played or 0) > 0 and math.floor(((b.won or 0) / b.played) * 100 + 0.5) or 0
                    card.wl:SetText(string.format("%d 胜 / %d 场（胜率 %d%%）", b.won or 0, b.played or 0, wr))
                    card.sub:SetText(string.format("本周 %d 胜 / %d 场", b.weeklyWon or 0, b.weeklyPlayed or 0))
                else
                    card.rating:SetText("0")
                    card.wl:SetText("本季尚未定级")
                    card.sub:SetText("参与任意一场评级赛即可点亮")
                end
            end
            p.pvpHonorLv:SetText("荣誉等级 " .. tostring(pv.honorLevel or 0))
            p.pvpHonorHK:SetText("生涯荣誉击杀：" .. AT.FormatNumber(pv.lifetimeHK or 0))

        elseif p.subMode == "allies" then
            local list = AT.Companions and AT.Companions.GetAll and AT.Companions.GetAll(p.allyQuery) or {}
            local perPage = 8
            local maxPage = math.max(1, math.ceil(#list / perPage))
            p.allyPage = math.max(1, math.min(maxPage, p.allyPage))
            p.allyPageTxt:SetText(string.format("%d/%d", p.allyPage, maxPage))
            p.allyEmpty:SetShown(#list == 0)

            local selectedRec = nil
            for _, r in ipairs(list) do
                if r.fullName == p.selectedAlly then selectedRec = r; break end
            end
            if not selectedRec and #list > 0 then
                selectedRec = list[1]
                p.selectedAlly = selectedRec.fullName
            end

            local startIdx = (p.allyPage - 1) * perPage + 1
            for i = 1, perPage do
                local row = p.allyRows[i]
                local r = list[startIdx + i - 1]
                if r then
                    row:Show()
                    row._ally = r
                    local cc = AT.GetClassColor(r.classFile)
                    local isSel = (selectedRec and r.fullName == selectedRec.fullName)
                    row:SetBackdropBorderColor(isSel and 0.96 or 0.34, isSel and 0.80 or 0.28, isSel and 0.36 or 0.20, 0.92)
                    local reTag = (r.reunionCount or 0) > 0 and string.format("  |cFF48E5DC[重逢×%d]|r", r.reunionCount) or ""
                    row.name:SetText((r.name or "") .. (r.realm ~= "" and ("-" .. r.realm) or "") .. reTag)
                    row.name:SetTextColor(cc[1], cc[2], cc[3])
                    local noteStr = (r.note and r.note ~= "") and (" · 备注：" .. AT.TruncateUTF8(r.note, 14)) or ""
                    row.sub:SetText(string.format("上次同游：%s（与 %s）%s", r.lastInstance or "艾泽拉斯", r.lastMyChar or "本号", noteStr))
                    row.runs:SetText(string.format("同行 %d 次", r.runs or 1))
                    row.ago:SetText(AT.Companions.FormatTimeAgo(r.lastTogetherTs))
                else
                    row:Hide()
                end
            end

            if selectedRec then
                local cc = AT.GetClassColor(selectedRec.classFile)
                p.adName:SetText(selectedRec.name .. (selectedRec.realm ~= "" and (" - " .. selectedRec.realm) or ""))
                p.adName:SetTextColor(cc[1], cc[2], cc[3])
                p.adMeta:SetText(string.format("职业：%s · 累计同行 %d 次 · 重逢 %d 次\n初遇：%s · 最近：%s",
                    selectedRec.className or "旅人", selectedRec.runs or 1, selectedRec.reunionCount or 0,
                    VV.FormatShortDate(selectedRec.firstSeenTs), AT.Companions.FormatTimeAgo(selectedRec.lastTogetherTs)))
                p.adNote:SetText((selectedRec.note and selectedRec.note ~= "") and ("★ 备注：" .. selectedRec.note) or "暂无战友备注，点击下方按钮记录印象")
                p.adEditBtn:Show()

                local instPairs = {}
                for nm, cnt in pairs(selectedRec.instances or {}) do
                    table.insert(instPairs, { name = nm, count = cnt })
                end
                table.sort(instPairs, function(a, b) return a.count > b.count end)
                for i = 1, 9 do
                    local ln = p.adInstRows[i]
                    local ip = instPairs[i]
                    if ip then
                        ln:Show()
                        ln:SetText(string.format("◆ %s  —  %d 次", AT.TruncateUTF8(ip.name, 18), ip.count))
                    else
                        ln:Hide()
                    end
                end
            else
                p.adName:SetText("选择一位战友")
                p.adName:SetTextColor(0.68, 0.62, 0.52)
                p.adMeta:SetText("组队下本后自动记录所有并肩队友。")
                p.adNote:SetText("")
                p.adEditBtn:Hide()
                for i = 1, 9 do p.adInstRows[i]:Hide() end
            end
        end
    end

    return p
end)
