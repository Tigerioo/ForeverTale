-- Azeroth Chronicle: Heritage-First 928x588 Dark-Gold Companion Workbench (v0.6.0)
-- Centered 100% around WoW Forever Legacy Challenges:
--   1. 传承总览 (Default Landing: Heritage Ring, Category Bar Chart, Current Zone Radar, Sprint Top 3)
--   2. 传承图鉴 (Interactive Encyclopedia: Search, Filters, Full Criteria Checklist, HUD Focus Pin)
--   3. 战网家族谱 (Cross-Character Battle.net Contributions & Account-Wide Unlock Timeline)
--   4. 成长编年史 (Leveling Pace Bar Chart & Slice Table)
--   5. 足迹与航旅 (Flight Routes + Zone Footprints enriched with Live Exploration Heritage Badges)
--   6. 财富与随笔 (Gold Breakdown + Inline Heritage Diary + Maintenance Tools)
-- Lazy-built on first open, zero CLEU, zero taint, zero unsupported Chinese glyphs.

local _, AC = ...

local MEDIA = "Interface\\AddOns\\AzerothChronicle\\Media\\"
local PANEL_W, PANEL_H = 928, 588
local SIDEBAR_W = 202
local CONTENT_X = SIDEBAR_W + 12
local CONTENT_W = PANEL_W - CONTENT_X - 14 -- 700

local activeTab = "heritage_home"
local selectedCharKey = nil
local catalogFilter = "all"
local catalogSearch = ""
local selectedChallengeId = nil
local chronicleRange = { from = 1, to = 60, key = "all" }
local notesFilter = "all"

local MILESTONE_ICONS = {
    level_up           = "Interface\\Icons\\Spell_Holy_BlessedRecovery",
    boss_kill          = "Interface\\Icons\\INV_Sword_04",
    nemesis_revenge    = "Interface\\Icons\\INV_Sword_04",
    quest_count        = "Interface\\Icons\\Achievement_General",
    flight_count       = "Interface\\Icons\\Ability_Mount_Gryphon_01",
    heritage_explore   = "Interface\\Icons\\INV_Misc_Map_01",
    heritage_challenge = "Interface\\Icons\\Achievement_General",
    wealth             = "Interface\\Icons\\INV_Misc_Coin_02",
    gear_breakthrough  = "Interface\\Icons\\INV_Chest_Plate06",
    first_mount        = "Interface\\Icons\\Ability_Mount_RidingHorse",
    achievement        = "Interface\\Icons\\Achievement_General",
    custom_note        = "Interface\\Icons\\INV_Misc_Note_01",
}

local function GetC()
    return AC.Charts
end

local function FormatShortDate(ts)
    if not ts or ts <= 0 then return "--" end
    return date("%m-%d %H:%M", ts)
end

local function ClearPool(pool)
    if not pool then return end
    for i = 1, #pool do
        pool[i]:Hide()
    end
end

local function AddCardHeader(card, title, rightHint, titleColor)
    local t = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    t:SetPoint("TOPLEFT", 12, -10)
    t:SetText(title)
    local tc = titleColor or { 0.92, 0.78, 0.48 }
    t:SetTextColor(tc[1], tc[2], tc[3])

    local r = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r:SetPoint("TOPRIGHT", -12, -11)
    r:SetText(rightHint or "")
    r:SetTextColor(0.56, 0.51, 0.43)
    return t, r
end

-- ============================================================================
-- 1. Utility Modals: Quick Note Dialog & Export Markdown Dialog
-- ============================================================================

local function ShowNoteDialog()
    local C = GetC()
    if not AC.noteDialog then
        local d = CreateFrame("Frame", "AzerothChronicleNoteDialog", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(420, 132)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
        d:SetFrameStrata("DIALOG")
        d:EnableMouse(true)
        d:SetMovable(true)
        d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart", d.StartMoving)
        d:SetScript("OnDragStop", d.StopMovingOrSizing)
        C.ApplyBox(d, C.COLORS.panelBg, C.COLORS.borderGold, 2)
        C.AddGoldCorners(d, 10, 2)

        local title = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 16, -12)
        title:SetText("记录传承随笔（自动绑定当前等级与地图）")
        title:SetTextColor(0.95, 0.80, 0.45)

        local eb = CreateFrame("EditBox", nil, d, BackdropTemplateMixin and "BackdropTemplate" or nil)
        eb:SetSize(388, 30)
        eb:SetPoint("TOPLEFT", 16, -42)
        eb:SetAutoFocus(true)
        eb:SetFontObject(GameFontHighlight)
        eb:SetTextInsets(8, 8, 0, 0)
        eb:SetMaxLetters(140)
        C.ApplyBox(eb, { 0.04, 0.04, 0.04, 0.98 }, { 0.48, 0.38, 0.22, 0.85 }, 1)

        local function Submit()
            local text = (eb:GetText() or ""):match("^%s*(.-)%s*$")
            if text ~= "" then
                AC.AddMilestone("custom_note", text, { author = "player" }, false)
                AC.Print("已写入传承随笔：|cFFFFE8A3" .. text .. "|r")
                if AC.RefreshUI then AC.RefreshUI() end
            end
            eb:SetText("")
            d:Hide()
        end

        eb:SetScript("OnEnterPressed", Submit)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)

        local saveBtn = C.CreatePillButton(d, "保存随笔", 104, 28, Submit, true)
        saveBtn:SetPoint("BOTTOMRIGHT", -16, 14)

        local cancelBtn = C.CreatePillButton(d, "取消", 76, 28, function() d:Hide() end)
        cancelBtn:SetPoint("RIGHT", saveBtn, "LEFT", -8, 0)

        d.editBox = eb
        AC.noteDialog = d
    end
    AC.noteDialog.editBox:SetText("")
    AC.noteDialog:Show()
    AC.noteDialog.editBox:SetFocus()
end

local function ShowExportDialog()
    local C = GetC()
    if not AC.exportDialog then
        local d = CreateFrame("Frame", "AzerothChronicleExportDialog", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(560, 400)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
        d:SetFrameStrata("DIALOG")
        d:EnableMouse(true)
        d:SetMovable(true)
        d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart", d.StartMoving)
        d:SetScript("OnDragStop", d.StopMovingOrSizing)
        C.ApplyBox(d, C.COLORS.panelBg, C.COLORS.borderGold, 2)
        C.AddGoldCorners(d, 12, 2)

        local title = d:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 18, -14)
        title:SetText("导出无限服传承档案（Ctrl+C / Cmd+C 复制）")
        title:SetTextColor(0.95, 0.80, 0.45)

        local sf = CreateFrame("ScrollFrame", "AzerothChronicleExportScroll", d, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", 16, -44)
        sf:SetPoint("BOTTOMRIGHT", -36, 48)

        local eb = CreateFrame("EditBox", nil, sf)
        eb:SetMultiLine(true)
        eb:SetFontObject(GameFontHighlightSmall)
        eb:SetWidth(496)
        eb:SetAutoFocus(false)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)
        sf:SetScrollChild(eb)

        local closeBtn = C.CreatePillButton(d, "关闭", 86, 26, function() d:Hide() end)
        closeBtn:SetPoint("BOTTOMRIGHT", -16, 12)

        d.editBox = eb
        AC.exportDialog = d
    end

    local text = AC.Analytics and AC.Analytics.BuildMarkdownRecap(selectedCharKey) or ""
    AC.exportDialog.editBox:SetText(text)
    AC.exportDialog:Show()
    AC.exportDialog.editBox:SetFocus()
    AC.exportDialog.editBox:HighlightText()
end

function AC.OpenQuickNoteDialog()
    ShowNoteDialog()
end

function AC.OpenExportDialog()
    ShowExportDialog()
end

-- ============================================================================
-- 2. Main Workbench Views (6 Heritage-Centric Views)
-- ============================================================================

local views = {}
local navButtons = {}
local charDropdown = nil

local function InspectChallengeInCatalog(challengeId)
    selectedChallengeId = challengeId
    AC.OpenTab("catalog")
end

-- ----------------------------------------------------------------------------
-- VIEW 1 (DEFAULT): ★ 传承总览 (Heritage Command Center)
-- ----------------------------------------------------------------------------
local function BuildHeritageHomeView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- Top Heritage Rank & Focus Hero Banner (666x58)
    local hero = C.CreateCard(v, CONTENT_W - 34, 58, C.COLORS.borderGold)
    hero:SetPoint("TOPLEFT", 0, 0)
    local hSub = hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hSub:SetPoint("TOPLEFT", 14, -8)
    hSub:SetText("魔兽世界无限服 · 专属传承指挥台")
    hSub:SetTextColor(0.62, 0.56, 0.47)

    v.rankTitle = hero:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.rankTitle:SetPoint("TOPLEFT", 14, -27)
    v.rankTitle:SetTextColor(0.96, 0.80, 0.42)

    v.focusPill = hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.focusPill:SetPoint("TOPRIGHT", -14, -30)
    v.focusPill:SetWidth(340)
    v.focusPill:SetJustifyH("RIGHT")
    v.focusPill:SetWordWrap(false)
    v.focusPill:SetTextColor(0.50, 0.88, 0.82)

    -- 6 Heritage-First KPI Cards (6*110 + 5*8 = 700, h = 66)
    local kpiDefs = {
        { key = "total",   title = "★ 传承总进度", color = C.COLORS.textGold, border = C.COLORS.borderGold },
        { key = "explore", title = "区域探索制霸", color = C.COLORS.textTeal },
        { key = "sprint",  title = "冲刺 >=75%",  color = C.COLORS.textGreen },
        { key = "family",  title = "战网家族角色", color = C.COLORS.textBlue },
        { key = "played",  title = "本角色时长",   color = C.COLORS.textWarm },
        { key = "wealth",  title = "航旅 / 财富",  color = C.COLORS.textGold },
    }
    v.kpis = {}
    for i, def in ipairs(kpiDefs) do
        local k = C.CreateKPICard(v, 110, 66, def.title, def.color, def.border)
        k:SetPoint("TOPLEFT", (i - 1) * 118, -68)
        v.kpis[def.key] = k
    end

    -- Middle Row (h = 206): Left Heritage Ring (196) + Mid Category Chart (296) + Right Current Zone Radar (192)
    local ringCard = C.CreateCard(v, 196, 206, C.COLORS.borderGold)
    ringCard:SetPoint("TOPLEFT", 0, -144)
    v.ringHeader = AddCardHeader(ringCard, "全服传承进度", "")
    v.ring = C.CreateCircularProgressRing(ringCard, 108)
    v.ring:SetPoint("TOP", ringCard, "TOP", 0, -34)

    v.ringLine1 = ringCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.ringLine1:SetPoint("BOTTOM", ringCard, "BOTTOM", 0, 26)
    v.ringLine1:SetWidth(180)
    v.ringLine1:SetJustifyH("CENTER")
    v.ringLine1:SetWordWrap(false)
    v.ringLine1:SetTextColor(0.84, 0.78, 0.66)

    v.ringLine2 = ringCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.ringLine2:SetPoint("BOTTOM", ringCard, "BOTTOM", 0, 10)
    v.ringLine2:SetWidth(180)
    v.ringLine2:SetJustifyH("CENTER")
    v.ringLine2:SetWordWrap(false)
    v.ringLine2:SetTextColor(0.50, 0.88, 0.82)

    local chartCard = C.CreateCard(v, 296, 206)
    chartCard:SetPoint("TOPLEFT", 204, -144)
    AddCardHeader(chartCard, "各分类传承完成率 (%)", "悬停查看分类明细")
    v.catChart = C.CreateVerticalBarChart(chartCard, 278, 166)
    v.catChart:SetPoint("TOPLEFT", 8, -32)

    local radarCard = C.CreateCard(v, 192, 206)
    radarCard:SetPoint("TOPLEFT", 508, -144)
    AddCardHeader(radarCard, "当前地图探索雷达", "", C.COLORS.textTeal)
    v.radarZone = radarCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.radarZone:SetPoint("TOPLEFT", 10, -34)
    v.radarZone:SetWidth(172)
    v.radarZone:SetJustifyH("LEFT")
    v.radarZone:SetWordWrap(false)
    v.radarZone:SetTextColor(0.96, 0.88, 0.70)

    v.radarPct = radarCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.radarPct:SetPoint("TOPLEFT", 10, -52)
    v.radarPct:SetTextColor(0.50, 0.88, 0.82)

    v.radarBody = radarCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.radarBody:SetPoint("TOPLEFT", 10, -72)
    v.radarBody:SetWidth(172)
    v.radarBody:SetJustifyH("LEFT")
    v.radarBody:SetTextColor(0.76, 0.71, 0.62)

    local openCatBtn = C.CreatePillButton(radarCard, "打开完整传承图鉴 >", 172, 24, function()
        AC.OpenTab("catalog")
    end, true)
    openCatBtn:SetPoint("BOTTOM", 0, 10)

    -- Bottom Row (h = 194): Left Sprint Top 3 (346) + Right Recent Unlocks & Family (346)
    local sprintCard = C.CreateCard(v, 346, 194, C.COLORS.borderGold)
    sprintCard:SetPoint("TOPLEFT", 0, -360)
    AddCardHeader(sprintCard, "★ 最易顺路点亮 TOP 3", "点击条目查看子项", C.COLORS.textGold)
    v.sprintBars = {}
    for i = 1, 3 do
        local bar = C.CreateHorizontalBarRow(sprintCard, 320, true)
        bar:SetPoint("TOPLEFT", 13, -34 - (i - 1) * 51)
        v.sprintBars[i] = bar
    end

    local unlockCard = C.CreateCard(v, 346, 194)
    unlockCard:SetPoint("TOPLEFT", 354, -360)
    AddCardHeader(unlockCard, "最近点亮的传承印记", "跨角色汇总")
    v.unlockRows = {}
    for i = 1, 4 do
        local r = CreateFrame("Frame", nil, unlockCard)
        r:SetSize(320, 26)
        r:SetPoint("TOPLEFT", 13, -34 - (i - 1) * 27)
        r.left = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.left:SetPoint("LEFT", 0, 0)
        r.left:SetWidth(205)
        r.left:SetJustifyH("LEFT")
        r.left:SetWordWrap(false)
        r.right = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.right:SetPoint("RIGHT", 0, 0)
        r.right:SetTextColor(0.58, 0.53, 0.45)
        v.unlockRows[i] = r
    end

    local famBox = CreateFrame("Button", nil, unlockCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    famBox:SetSize(320, 34)
    famBox:SetPoint("BOTTOMLEFT", 13, 12)
    C.ApplyBox(famBox, { 0.14, 0.11, 0.07, 0.95 }, { 0.52, 0.40, 0.20, 0.85 }, 1)
    v.famSummary = famBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.famSummary:SetPoint("LEFT", 10, 0)
    v.famSummary:SetWidth(235)
    v.famSummary:SetJustifyH("LEFT")
    v.famSummary:SetWordWrap(false)
    v.famSummary:SetTextColor(0.95, 0.84, 0.58)
    local goFam = famBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    goFam:SetPoint("RIGHT", -10, 0)
    goFam:SetText("战网家族谱 >")
    goFam:SetTextColor(0.50, 0.88, 0.82)
    famBox:SetScript("OnClick", function()
        AC.OpenTab("family")
    end)

    function v:Refresh()
        local ov = AC.Analytics.GetOverview(selectedCharKey)
        local leg = AC.Analytics.GetAccountLegacyProgress("all")
        if not ov or not leg then return end
        local ls = leg.summary

        self.rankTitle:SetText(string.format("%s · %s", ls.heritageRank, ov.archetypeTitle))

        local pinned = AC.Heritage and AC.Heritage.GetPinnedChallenge() or nil
        if pinned then
            self.focusPill:SetText(string.format("★ 钉选追踪：%s (%d/%d · %d%%)", pinned.name, pinned.cur, pinned.max, pinned.pct))
        else
            local curExp = AC.Heritage and AC.Heritage.GetCurrentZoneExplore() or nil
            if curExp and not curExp.completed then
                self.focusPill:SetText(string.format("当前探索：%s (%d/%d)", curExp.name, curExp.cur, curExp.max))
            else
                self.focusPill:SetText(string.format("全服进度：%d / %d (%d%%)", ls.completed, ls.total, ls.pct))
            end
        end

        local totVal = ls.total > 0 and string.format("%d / %d", ls.completed, ls.total) or string.format("%d 项", ls.completed)
        self.kpis.total:SetData(totVal, string.format("总完成率 %d%%", ls.pct))
        local expVal = ls.exploreTotal > 0 and string.format("%d / %d", ls.exploreCompleted, ls.exploreTotal) or "--"
        self.kpis.explore:SetData(expVal, "艾泽拉斯大地图")
        self.kpis.sprint:SetData(string.format("%d 项", ls.sprintCount or 0), "顺路即可点亮")
        self.kpis.family:SetData(string.format("%d 名", ls.familyChars), string.format("已刻入 %d 条", ls.unlockCount))
        self.kpis.played:SetData(string.format("%.1f h", (ov.totalPlayedSec or 0) / 3600), string.format("Lv.%d · %d任务", ov.level, ov.totalQuests))
        self.kpis.wealth:SetData(AC.FormatMoney(ov.moneyCopper), string.format("飞行 %d 次", ov.totalFlights))

        -- Glowing Ring: prioritize pinned -> unfinished current zone explore -> total Heritage progress
        local curExp = (ov.isLive and AC.Heritage) and AC.Heritage.GetCurrentZoneExplore() or nil
        if pinned and not pinned.completed then
            self.ringHeader:SetText("钉选传承进度")
            self.ring:SetProgress(ov.level, pinned.pct, string.format("%d/%d", pinned.cur, pinned.max), string.format("%d%%", pinned.pct))
            self.ringLine1:SetText(pinned.name)
            self.ringLine2:SetText(string.format("Lv.%d (%d%%) · %s", ov.level, ov.xpPct, pinned.catName))
        elseif curExp and not curExp.completed then
            self.ringHeader:SetText("当前地图探索")
            self.ring:SetProgress(ov.level, curExp.pct, string.format("%d/%d", curExp.cur, curExp.max), string.format("%d%%", curExp.pct))
            self.ringLine1:SetText(curExp.name)
            self.ringLine2:SetText(string.format("Lv.%d (%d%%) · 差%d处", ov.level, ov.xpPct, math.max(0, curExp.max - curExp.cur)))
        else
            self.ringHeader:SetText("全服传承总进度")
            local centerTxt = ls.total > 0 and string.format("%d/%d", ls.completed, ls.total) or string.format("%d项", ls.completed)
            self.ring:SetProgress(ov.level, ls.pct, centerTxt, string.format("%d%%", ls.pct))
            self.ringLine1:SetText(string.format("Lv.%d (%d%%) · 本级 %s", ov.level, ov.xpPct, AC.FormatShortDuration(ov.levelPlayedSec)))
            self.ringLine2:SetText(ls.heritageRank)
        end

        -- Category Completion Vertical Bar Chart
        self.catChart:SetData(leg.categoryBars, "%", "进游戏 3 秒后自动扫描传承分类")

        -- Right Current Zone Radar Card
        if curExp then
            self.radarZone:SetText(curExp.name)
            self.radarPct:SetText(string.format("进度：%d / %d (%d%%)", curExp.cur, curExp.max, curExp.pct))
            if curExp.completed then
                self.radarBody:SetText("本图所有探索子区均已全部点亮！打开图鉴可挑选下一项顺路冲刺目标。")
            elseif #(curExp.missing or {}) > 0 then
                self.radarBody:SetText("尚缺子区：\n• " .. table.concat(curExp.missing, "\n• ", 1, math.min(5, #curExp.missing)))
            else
                self.radarBody:SetText("探索进行中，前往未开迷雾区域即可自动推进。")
            end
        else
            local _, z = AC.GetPlayerMapInfo()
            self.radarZone:SetText("当前：" .. (z or "未知区域"))
            self.radarPct:SetText("无对应野外探索传承")
            self.radarBody:SetText("主城或副本内不触发野外探索雷达；踏入野外大地图时将自动切换为顺路收尾清单。")
        end

        -- Bottom Left: Sprint Top 3 (Clickable -> opens detail in Catalog!)
        local sprints = {}
        for _, ch in ipairs(leg.challenges or {}) do
            if not ch.completed and #sprints < 3 then
                table.insert(sprints, ch)
            end
        end
        for i = 1, 3 do
            local ch = sprints[i]
            local bar = self.sprintBars[i]
            if ch then
                local miss = (#(ch.missing or {}) > 0)
                    and ("尚缺：" .. table.concat(ch.missing, "、", 1, math.min(3, #ch.missing)))
                    or (ch.catName .. (ch.desc ~= "" and (" · " .. ch.desc) or ""))
                bar:SetRow(
                    string.format("[%s] %s", ch.catName, ch.name),
                    string.format("%d/%d (%d%%)", ch.cur, ch.max, ch.pct),
                    ch.pct / 100,
                    ch.isExplore and "teal" or "gold",
                    miss,
                    ch.name .. "（点击查看全部子项）",
                    {
                        string.format("分类：%s | 进度：%d/%d (%d%%)", ch.catName, ch.cur, ch.max, ch.pct),
                        miss,
                    }
                )
                bar:SetScript("OnClick", function()
                    InspectChallengeInCatalog(ch.id)
                end)
                bar:Show()
            else
                bar:Hide()
            end
        end

        -- Bottom Right: Latest Unlocks + Family Summary
        local ulist = leg.unlockHistory or {}
        for i = 1, 4 do
            local u = ulist[i]
            local row = self.unlockRows[i]
            if u then
                local tag = u.isExplore and "|cFF7DE0D6★|r " or "|cFFF2CC73★|r "
                row.left:SetText(string.format("%s%s  |cFF9E8E75(%s)|r", tag, u.name, u.charName))
                row.right:SetText(string.format("Lv.%d · %s", u.level or 1, u.zone or ""))
                row:Show()
            else
                if i == 1 then
                    row.left:SetText("|cFF8C7E69点亮首个传承挑战后将在此永久刻录。|r")
                    row.right:SetText("")
                    row:Show()
                else
                    row:Hide()
                end
            end
        end

        local famParts = {}
        for i = 1, math.min(3, #(leg.familyContributions or {})) do
            local fc = leg.familyContributions[i]
            table.insert(famParts, string.format("%s(%d)", fc.charName, fc.count))
        end
        self.famSummary:SetText("战网家族：" .. (#famParts > 0 and table.concat(famParts, " · ") or "暂无记录"))
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 2: ★ 传承图鉴 (Interactive Heritage Encyclopedia + Detail Inspector + Pin)
-- ----------------------------------------------------------------------------
local function BuildCatalogView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local header = v:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", 2, -4)
    header:SetText("★ 无限服传承图鉴 & 焦点追踪")
    header:SetTextColor(0.96, 0.80, 0.42)

    -- Search EditBox (live filter by challenge name, category, or missing subzone!)
    local searchBox = CreateFrame("EditBox", nil, v, BackdropTemplateMixin and "BackdropTemplate" or nil)
    searchBox:SetSize(196, 24)
    searchBox:SetPoint("TOPLEFT", 252, -3)
    searchBox:SetAutoFocus(false)
    searchBox:SetFontObject(GameFontHighlightSmall)
    searchBox:SetTextInsets(8, 22, 0, 0)
    searchBox:SetMaxLetters(40)
    C.ApplyBox(searchBox, { 0.05, 0.045, 0.04, 0.98 }, { 0.48, 0.38, 0.22, 0.88 }, 1)

    local ph = searchBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ph:SetPoint("LEFT", 8, 0)
    ph:SetText("搜索传承名/地名/灯塔...")
    ph:SetTextColor(0.46, 0.42, 0.36)

    searchBox:SetScript("OnTextChanged", function(self)
        local txt = self:GetText() or ""
        ph:SetShown(txt == "")
        if txt ~= catalogSearch then
            catalogSearch = txt
            v:Refresh()
        end
    end)
    searchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    searchBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

    local rescanBtn = C.CreatePillButton(v, "重新扫描", 76, 24, function()
        if AC.Heritage then
            AC.Heritage.ScanAll()
            AC.Print("已重新扫描无限服全部传承挑战。")
            v:Refresh()
        end
    end, true)
    rescanBtn:SetPoint("LEFT", searchBox, "RIGHT", 8, 0)

    -- Filter Pills Row
    local filterDefs = {
        { key = "all",        label = "全部" },
        { key = "sprint",     label = "冲刺 >=50%" },
        { key = "explore",    label = "区域探索" },
        { key = "unfinished", label = "待完成" },
        { key = "done",       label = "已达成" },
    }
    v.filterBtns = {}
    local fx = 0
    for _, fd in ipairs(filterDefs) do
        local bw = (fd.key == "sprint") and 88 or 68
        local b = C.CreatePillButton(v, fd.label, bw, 22, function()
            catalogFilter = fd.key
            v.listScroll:ResetScroll()
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", fx, -34)
        v.filterBtns[fd.key] = b
        fx = fx + bw + 6
    end

    v.countBadge = v:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.countBadge:SetPoint("TOPRIGHT", -4, -39)
    v.countBadge:SetTextColor(0.68, 0.62, 0.52)

    -- Left Master List (372 x 490)
    local listCard = C.CreateCard(v, 372, 490)
    listCard:SetPoint("TOPLEFT", 0, -64)
    v.listScroll = C.CreateScrollArea(listCard, 356, 474)
    v.listScroll:SetPoint("TOPLEFT", 8, -8)
    v.listPool = {}

    -- Right Detail Inspector (320 x 490)
    local detCard = C.CreateCard(v, 320, 490, C.COLORS.borderGold)
    detCard:SetPoint("TOPLEFT", 380, -64)

    v.detIcon = detCard:CreateTexture(nil, "ARTWORK")
    v.detIcon:SetSize(34, 34)
    v.detIcon:SetPoint("TOPLEFT", 14, -14)
    v.detIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    v.detTitle = detCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.detTitle:SetPoint("TOPLEFT", 56, -13)
    v.detTitle:SetWidth(250)
    v.detTitle:SetJustifyH("LEFT")
    v.detTitle:SetWordWrap(false)
    v.detTitle:SetTextColor(0.96, 0.82, 0.45)

    v.detCat = detCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.detCat:SetPoint("TOPLEFT", 56, -34)
    v.detCat:SetTextColor(0.54, 0.88, 0.82)

    v.detDesc = detCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.detDesc:SetPoint("TOPLEFT", 14, -58)
    v.detDesc:SetWidth(292)
    v.detDesc:SetJustifyH("LEFT")
    v.detDesc:SetTextColor(0.78, 0.74, 0.66)

    v.detBar = C.CreateHorizontalBarRow(detCard, 292, false)
    v.detBar:SetPoint("TOPLEFT", 14, -96)

    v.pinBtn = C.CreatePillButton(detCard, "★ 钉选至伴侣块 HUD 实时追踪", 292, 28, function()
        if selectedChallengeId and AC.Heritage then
            AC.Heritage.SetPinnedChallenge(selectedChallengeId)
            v:Refresh()
        end
    end, true)
    v.pinBtn:SetPoint("TOPLEFT", 14, -132)

    local critHdr = detCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    critHdr:SetPoint("TOPLEFT", 14, -172)
    critHdr:SetText("子项达成明细（金=尚缺 · 绿=已点亮）")
    critHdr:SetTextColor(0.88, 0.76, 0.50)

    v.critScroll = C.CreateScrollArea(detCard, 296, 284)
    v.critScroll:SetPoint("TOPLEFT", 12, -194)
    v.critPool = {}

    function v:RefreshDetail(ch)
        if not ch then
            self.detIcon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
            self.detTitle:SetText("请选择左侧传承项")
            self.detCat:SetText("")
            self.detDesc:SetText("点击左侧任意传承挑战，即可查看完整缺漏子区域清单，并可一键钉选至伴侣块 HUD。")
            self.detBar:Hide()
            self.pinBtn:Hide()
            ClearPool(self.critPool)
            return
        end

        self.detIcon:SetTexture(ch.icon or "Interface\\Icons\\Achievement_General")
        self.detTitle:SetText(ch.name)
        local statusTxt = ch.completed and ("已达成" .. (ch.earnedDate ~= "" and (" · " .. ch.earnedDate) or "")) or "进行中"
        self.detCat:SetText(string.format("分类：%s  ·  %s", ch.catName, statusTxt))
        self.detDesc:SetText((ch.desc and ch.desc ~= "") and ch.desc or "魔兽世界无限服传承挑战项目。")

        self.detBar:SetRow(
            ch.completed and "已完成全部要求" or "当前完成进度",
            string.format("%d / %d (%d%%)", ch.cur, ch.max, ch.pct),
            ch.pct / 100,
            ch.completed and "gold" or (ch.isExplore and "teal" or "blue")
        )
        self.detBar:Show()

        local pinnedId = AC.charDB and AC.charDB.pinnedHeritageId
        if ch.completed then
            self.pinBtn:Hide()
        else
            self.pinBtn:Show()
            if pinnedId == ch.id then
                self.pinBtn.label:SetText("★ 已钉选于 HUD（点击取消钉选）")
            else
                self.pinBtn.label:SetText("★ 钉选至伴侣块 HUD 实时追踪")
            end
        end

        -- Render full checklist: Missing first (gold/teal), then Done (green)
        ClearPool(self.critPool)
        local cy = 0
        local items = {}
        for _, m in ipairs(ch.missing or {}) do
            table.insert(items, { text = m, done = false })
        end
        for _, d in ipairs(ch.doneNames or {}) do
            table.insert(items, { text = d, done = true })
        end
        if #items == 0 then
            table.insert(items, {
                text = ch.completed and "全部条件均已满足" or string.format("数值型目标：当前进度 %d / %d", ch.cur, ch.max),
                done = ch.completed,
            })
        end

        for idx, it in ipairs(items) do
            local row = self.critPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.critScroll.content)
                row:SetSize(278, 22)
                row.txt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.txt:SetPoint("LEFT", 4, 0)
                row.txt:SetWidth(272)
                row.txt:SetJustifyH("LEFT")
                row.txt:SetWordWrap(false)
                self.critPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -cy)
            if it.done then
                row.txt:SetText("|cFF6EE39B[已点亮]|r " .. it.text)
                row.txt:SetTextColor(0.62, 0.72, 0.62)
            else
                row.txt:SetText("|cFFF2CC73[尚缺]|r " .. it.text)
                row.txt:SetTextColor(0.96, 0.90, 0.76)
            end
            row:Show()
            cy = cy + 23
        end
        self.critScroll:SetContentHeight(math.max(10, cy))
    end

    function v:Refresh()
        for k, b in pairs(self.filterBtns) do
            b:SetActive(k == catalogFilter)
        end

        local data = AC.Analytics.GetAccountLegacyProgress(catalogFilter, catalogSearch)
        local list = data.challenges or {}
        self.countBadge:SetText(string.format("匹配 %d / 总计 %d 项", #list, data.summary.total))

        local pinnedId = AC.charDB and AC.charDB.pinnedHeritageId
        local selectedObj = nil

        ClearPool(self.listPool)
        local ly = 0
        for idx = 1, math.min(120, #list) do
            local ch = list[idx]
            if ch.id == selectedChallengeId then
                selectedObj = ch
            end
            local btn = self.listPool[idx]
            if not btn then
                btn = CreateFrame("Button", nil, self.listScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                btn:SetSize(340, 44)
                C.ApplyBox(btn, { 0.10, 0.088, 0.076, 0.90 }, { 0.30, 0.24, 0.17, 0.65 }, 1)

                btn.icon = btn:CreateTexture(nil, "ARTWORK")
                btn.icon:SetSize(26, 26)
                btn.icon:SetPoint("LEFT", 7, 0)
                btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

                btn.title = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                btn.title:SetPoint("TOPLEFT", 40, -6)
                btn.title:SetWidth(210)
                btn.title:SetJustifyH("LEFT")
                btn.title:SetWordWrap(false)

                btn.pctTxt = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                btn.pctTxt:SetPoint("TOPRIGHT", -8, -6)

                btn.track = btn:CreateTexture(nil, "BACKGROUND")
                btn.track:SetPoint("BOTTOMLEFT", 40, 8)
                btn.track:SetSize(292, 7)
                btn.track:SetColorTexture(0.18, 0.14, 0.09, 0.92)

                btn.fill = btn:CreateTexture(nil, "ARTWORK")
                btn.fill:SetPoint("TOPLEFT", btn.track, "TOPLEFT", 0, 0)
                btn.fill:SetSize(2, 7)
                btn.fill:SetTexture(MEDIA .. "BarGrad.tga")

                self.listPool[idx] = btn
            end

            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", 0, -ly)
            btn.icon:SetTexture(ch.icon or "Interface\\Icons\\Achievement_General")

            local pinTag = (pinnedId == ch.id) and "|cFFFFD100[钉]|r " or ""
            btn.title:SetText(string.format("%s%s  |cFF8C7E69[%s]|r", pinTag, ch.name, ch.catName))
            btn.title:SetTextColor(ch.completed and 0.96 or 0.94, ch.completed and 0.84 or 0.90, ch.completed and 0.48 or 0.78)

            btn.pctTxt:SetText(string.format("%d/%d (%d%%)", ch.cur, ch.max, ch.pct))
            btn.pctTxt:SetTextColor(ch.completed and 0.96 or 0.50, ch.completed and 0.80 or 0.88, ch.completed and 0.42 or 0.82)

            local pal = ch.completed and C.BAR_PALETTE.gold or (ch.isExplore and C.BAR_PALETTE.teal or C.BAR_PALETTE.blue)
            btn.fill:SetVertexColor(pal.fill[1], pal.fill[2], pal.fill[3])
            btn.fill:SetWidth(math.max(3, math.floor(292 * math.max(0.02, math.min(1, ch.pct / 100)))))

            local isSel = (selectedChallengeId == ch.id)
            if isSel then
                btn:SetBackdropColor(0.20, 0.15, 0.08, 0.98)
                btn:SetBackdropBorderColor(0.94, 0.76, 0.36, 1.0)
            else
                btn:SetBackdropColor(0.10, 0.088, 0.076, 0.90)
                btn:SetBackdropBorderColor(0.30, 0.24, 0.17, 0.65)
            end

            btn:SetScript("OnClick", function()
                selectedChallengeId = ch.id
                v:Refresh()
            end)
            btn:Show()
            ly = ly + 48
        end
        self.listScroll:SetContentHeight(math.max(10, ly))

        if not selectedObj and #list > 0 then
            selectedObj = list[1]
            selectedChallengeId = selectedObj.id
        end
        self:RefreshDetail(selectedObj)
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 3: ◎ 战网传承家族谱 (Account-Wide Heritage Family Tree)
-- ----------------------------------------------------------------------------
local function BuildFamilyView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local header = v:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", 2, -4)
    header:SetText("★ 战网跨角色传承家族谱")
    header:SetTextColor(0.96, 0.80, 0.42)

    v.kpis = {
        total  = C.CreateKPICard(v, 169, 66, "全账号传承总进度", C.COLORS.textGold, C.COLORS.borderGold),
        exp    = C.CreateKPICard(v, 169, 66, "区域探索制霸",     C.COLORS.textTeal),
        chars  = C.CreateKPICard(v, 169, 66, "战网参与角色",     C.COLORS.textBlue),
        unlock = C.CreateKPICard(v, 169, 66, "已刻入传承编年史", C.COLORS.textWarm),
    }
    v.kpis.total:SetPoint("TOPLEFT", 0, -34)
    v.kpis.exp:SetPoint("TOPLEFT", 177, -34)
    v.kpis.chars:SetPoint("TOPLEFT", 354, -34)
    v.kpis.unlock:SetPoint("TOPLEFT", 531, -34)

    -- Left: Family Contributions (282x444)
    local famCard = C.CreateCard(v, 282, 444)
    famCard:SetPoint("TOPLEFT", 0, -110)
    AddCardHeader(famCard, "家族成员贡献榜", "点击角色可切换档案")
    v.famScroll = C.CreateScrollArea(famCard, 262, 400)
    v.famScroll:SetPoint("TOPLEFT", 10, -34)
    v.famPool = {}

    -- Right: Account-Wide Unlock History Timeline (410x444)
    local ulCard = C.CreateCard(v, 410, 444, C.COLORS.borderGold)
    ulCard:SetPoint("TOPLEFT", 290, -110)
    AddCardHeader(ulCard, "全账号传承点亮编年史", "精确记录角色 · 等级 · 地点 · 时间", C.COLORS.textGold)
    v.ulScroll = C.CreateScrollArea(ulCard, 390, 400)
    v.ulScroll:SetPoint("TOPLEFT", 10, -34)
    v.ulPool = {}

    function v:Refresh()
        local data = AC.Analytics.GetAccountLegacyProgress("all")
        local s = data.summary
        local totStr = s.total > 0 and string.format("%d / %d", s.completed, s.total) or string.format("%d 项", s.completed)
        self.kpis.total:SetData(totStr, string.format("阶位：%s", s.heritageRank))
        local expStr = s.exploreTotal > 0 and string.format("%d / %d", s.exploreCompleted, s.exploreTotal) or "--"
        self.kpis.exp:SetData(expStr, "艾泽拉斯大地图")
        self.kpis.chars:SetData(string.format("%d 名", s.familyChars), "同战网角色汇总")
        self.kpis.unlock:SetData(string.format("%d 条", s.unlockCount), "含历史成就自动回填")

        ClearPool(self.famPool)
        local fy = 0
        for idx, fc in ipairs(data.familyContributions or {}) do
            local row = self.famPool[idx]
            if not row then
                row = CreateFrame("Button", nil, self.famScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(248, 58)
                C.ApplyBox(row, { 0.11, 0.095, 0.082, 0.94 }, { 0.36, 0.30, 0.21, 0.78 }, 1)
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                row.name:SetPoint("TOPLEFT", 10, -8)
                row.cnt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.cnt:SetPoint("TOPRIGHT", -10, -9)
                row.cnt:SetTextColor(0.95, 0.80, 0.42)
                row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.meta:SetPoint("TOPLEFT", 10, -25)
                row.meta:SetTextColor(0.68, 0.62, 0.52)
                row.items = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.items:SetPoint("TOPLEFT", 10, -40)
                row.items:SetWidth(228)
                row.items:SetJustifyH("LEFT")
                row.items:SetWordWrap(false)
                row.items:SetTextColor(0.50, 0.88, 0.82)
                self.famPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -fy)
            local cr, cg, cb = AC.GetClassColorRGB(fc.classToken)
            row.name:SetText(fc.charName)
            row.name:SetTextColor(cr, cg, cb)
            row.cnt:SetText(string.format("点亮 %d 项", fc.count))
            row.meta:SetText(string.format("Lv.%d %s · %.1fh", fc.level, fc.className, (fc.playedSec or 0) / 3600))
            row.items:SetText(#(fc.items or {}) > 0 and table.concat(fc.items, "、", 1, math.min(4, #fc.items)) or "尚未点亮新印记")
            row:SetScript("OnClick", function()
                selectedCharKey = fc.guid
                AC.RefreshUI()
            end)
            row:Show()
            fy = fy + 64
        end
        self.famScroll:SetContentHeight(math.max(10, fy))

        ClearPool(self.ulPool)
        local uy = 0
        local ulist = data.unlockHistory or {}
        for idx = 1, math.min(60, #ulist) do
            local u = ulist[idx]
            local row = self.ulPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.ulScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(374, 36)
                C.ApplyBox(row, { 0.10, 0.088, 0.076, 0.85 }, { 0.28, 0.23, 0.16, 0.60 }, 1)
                row.top = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.top:SetPoint("TOPLEFT", 8, -5)
                row.top:SetWidth(260)
                row.top:SetJustifyH("LEFT")
                row.top:SetWordWrap(false)
                row.time = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.time:SetPoint("TOPRIGHT", -8, -5)
                row.time:SetTextColor(0.56, 0.51, 0.43)
                row.bot = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.bot:SetPoint("TOPLEFT", 8, -20)
                row.bot:SetTextColor(0.68, 0.62, 0.52)
                self.ulPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -uy)
            local tag = u.isExplore and "|cFF7DE0D6★|r " or "|cFFF2CC73★|r "
            row.top:SetText(tag .. u.name .. "  |cFF8C7E69[" .. (u.catName or "传承") .. "]|r")
            row.time:SetText(FormatShortDate(u.unlockedAt))
            local loc = (u.subzone and u.subzone ~= "") and (u.zone .. " · " .. u.subzone) or (u.zone or "")
            row.bot:SetText(string.format("%s (Lv.%d %s) · %s", u.charName, u.level or 1, u.className or "", loc))
            row:Show()
            uy = uy + 40
        end
        self.ulScroll:SetContentHeight(math.max(10, uy))
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 4: ▲ 成长编年史 (Leveling Journey)
-- ----------------------------------------------------------------------------
local function BuildChronicleView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local header = v:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", 2, -4)
    header:SetText("▲ 成长编年史 & 等级段耗时切片")
    header:SetTextColor(0.96, 0.80, 0.42)

    local ranges = {
        { key = "all",   label = "全部 Lv.1-60", from = 1,  to = 60 },
        { key = "1_20",  label = "Lv.1-20",      from = 1,  to = 20 },
        { key = "21_40", label = "Lv.21-40",     from = 21, to = 40 },
        { key = "41_60", label = "Lv.41-60",     from = 41, to = 60 },
    }
    v.rangeBtns = {}
    local rx = 300
    for _, rg in ipairs(ranges) do
        local bw = (rg.key == "all") and 94 or 72
        local b = C.CreatePillButton(v, rg.label, bw, 22, function()
            chronicleRange = { from = rg.from, to = rg.to, key = rg.key }
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", rx, -3)
        v.rangeBtns[rg.key] = b
        rx = rx + bw + 6
    end

    v.kpis = {
        cnt  = C.CreateKPICard(v, 169, 66, "阶段升级记录", C.COLORS.textWarm),
        tot  = C.CreateKPICard(v, 169, 66, "阶段总耗时",   C.COLORS.textGold),
        avg  = C.CreateKPICard(v, 169, 66, "平均每级耗时", C.COLORS.textTeal),
        fast = C.CreateKPICard(v, 169, 66, "最快 / 最慢",  C.COLORS.textBlue),
    }
    v.kpis.cnt:SetPoint("TOPLEFT", 0, -34)
    v.kpis.tot:SetPoint("TOPLEFT", 177, -34)
    v.kpis.avg:SetPoint("TOPLEFT", 354, -34)
    v.kpis.fast:SetPoint("TOPLEFT", 531, -34)

    local chartCard = C.CreateCard(v, CONTENT_W, 198)
    chartCard:SetPoint("TOPLEFT", 0, -110)
    AddCardHeader(chartCard, "每级升级耗时柱状图（小时）", "金柱=已完成 · 青柱=当前进行中")
    v.chart = C.CreateVerticalBarChart(chartCard, CONTENT_W - 24, 158)
    v.chart:SetPoint("TOPLEFT", 12, -32)

    local tblCard = C.CreateCard(v, CONTENT_W, 236)
    tblCard:SetPoint("TOPLEFT", 0, -318)
    AddCardHeader(tblCard, "升级记录详情表", "等级 · 上一级耗时 · 累计时长 · 地点 · 升级来源")
    v.scroll = C.CreateScrollArea(tblCard, CONTENT_W - 20, 194)
    v.scroll:SetPoint("TOPLEFT", 10, -34)
    v.rowPool = {}

    function v:Refresh()
        for k, b in pairs(self.rangeBtns) do
            b:SetActive(k == chronicleRange.key)
        end

        local lj = AC.Analytics.GetLevelJourney(selectedCharKey, chronicleRange.from, chronicleRange.to)
        self.kpis.cnt:SetData(string.format("%d 级", lj.count), string.format("Lv.%d - Lv.%d", chronicleRange.from, chronicleRange.to))
        self.kpis.tot:SetData(AC.FormatDuration(lj.totalSec), "已记录升级累计")
        self.kpis.avg:SetData(lj.avgSec > 0 and AC.FormatDuration(lj.avgSec) or "--", "单级平均耗时")
        if lj.fastest then
            self.kpis.fast:SetData(
                string.format("Lv.%d (%s)", lj.fastest.level, AC.FormatShortDuration(lj.fastest.durationSec)),
                lj.slowest and string.format("最慢 Lv.%d (%s)", lj.slowest.level, AC.FormatShortDuration(lj.slowest.durationSec)) or ""
            )
        else
            self.kpis.fast:SetData("--", "等待更多升级记录")
        end

        self.chart:SetData(lj.bars, "h", "该等级段暂无升级数据")

        ClearPool(self.rowPool)
        local ry = 0
        for i = #lj.rows, 1, -1 do
            local item = lj.rows[i]
            local idx = #lj.rows - i + 1
            local row = self.rowPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.scroll.content)
                row:SetSize(CONTENT_W - 36, 26)
                row.bg = row:CreateTexture(nil, "BACKGROUND")
                row.bg:SetAllPoints(row)
                row.lv = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                row.lv:SetPoint("LEFT", 8, 0)
                row.lv:SetWidth(60)
                row.lv:SetJustifyH("LEFT")
                row.dur = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.dur:SetPoint("LEFT", 74, 0)
                row.dur:SetWidth(94)
                row.dur:SetJustifyH("LEFT")
                row.tot = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.tot:SetPoint("LEFT", 174, 0)
                row.tot:SetWidth(94)
                row.tot:SetJustifyH("LEFT")
                row.tot:SetTextColor(0.68, 0.62, 0.52)
                row.zone = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.zone:SetPoint("LEFT", 274, 0)
                row.zone:SetWidth(148)
                row.zone:SetJustifyH("LEFT")
                row.zone:SetWordWrap(false)
                row.src = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.src:SetPoint("LEFT", 428, 0)
                row.src:SetWidth(226)
                row.src:SetJustifyH("LEFT")
                row.src:SetWordWrap(false)
                row.src:SetTextColor(0.76, 0.72, 0.64)
                self.rowPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ry)
            row.bg:SetColorTexture(0.14, 0.12, 0.10, (idx % 2 == 0) and 0.45 or 0.18)
            row.lv:SetText("Lv." .. tostring(item.level))
            row.lv:SetTextColor(0.95, 0.80, 0.42)
            row.dur:SetText(AC.FormatDuration(item.durationSec))
            row.tot:SetText(AC.FormatDuration(item.totalPlayedSec))
            row.zone:SetText(item.zone)
            row.src:SetText(item.triggerSource)
            row:Show()
            ry = ry + 28
        end
        self.scroll:SetContentHeight(math.max(10, ry))
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 5: ◎ 足迹与航旅 (Zones enriched with Exploration Heritage Badges + Flights)
-- ----------------------------------------------------------------------------
local function BuildZonesView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local header = v:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", 2, -4)
    header:SetText("◎ 地图探索足迹 & 艾泽拉斯航旅")
    header:SetTextColor(0.54, 0.72, 0.96)

    -- Flight Card (h = 214)
    local flCard = C.CreateCard(v, CONTENT_W, 214)
    flCard:SetPoint("TOPLEFT", 0, -32)
    AddCardHeader(flCard, "狮鹫 / 双足飞龙航旅统计", "起飞到落地自动记录 · 零帧率开销", C.COLORS.textBlue)

    v.fkpis = {
        cnt   = C.CreateKPICard(flCard, 162, 64, "累计飞行航次", C.COLORS.textBlue),
        dur   = C.CreateKPICard(flCard, 162, 64, "累计飞行时长", C.COLORS.textWarm),
        cost  = C.CreateKPICard(flCard, 162, 64, "累计飞行花费", C.COLORS.textGold),
        route = C.CreateKPICard(flCard, 174, 64, "最常航线",     C.COLORS.textTeal),
    }
    v.fkpis.cnt:SetPoint("TOPLEFT", 10, -34)
    v.fkpis.dur:SetPoint("TOPLEFT", 178, -34)
    v.fkpis.cost:SetPoint("TOPLEFT", 346, -34)
    v.fkpis.route:SetPoint("TOPLEFT", 514, -34)

    v.flightScroll = C.CreateScrollArea(flCard, CONTENT_W - 20, 100)
    v.flightScroll:SetPoint("TOPLEFT", 10, -106)
    v.flightPool = {}

    -- Zones Table Card with live Heritage Exploration badge on every zone! (h = 298)
    local zCard = C.CreateCard(v, CONTENT_W, 298, C.COLORS.borderGold)
    zCard:SetPoint("TOPLEFT", 0, -256)
    _, v.zHint = AddCardHeader(zCard, "地图足迹 & 探索传承进度（点击跳转图鉴）", "已剔除 AFK 挂机")
    v.zoneScroll = C.CreateScrollArea(zCard, CONTENT_W - 20, 256)
    v.zoneScroll:SetPoint("TOPLEFT", 10, -34)
    v.zonePool = {}

    function v:Refresh()
        local zf = AC.Analytics.GetZonesAndFlights(selectedCharKey)
        local fl = zf.flights

        self.fkpis.cnt:SetData(string.format("%d 次", fl.totalFlights), "鸟点起降次数")
        self.fkpis.dur:SetData(AC.FormatDuration(fl.totalSeconds), "空中旅途总计")
        self.fkpis.cost:SetData(AC.FormatMoney(fl.totalCostCopper), "已统计路费")
        self.fkpis.route:SetData(fl.topRoute, fl.routes[1] and string.format("共飞 %d 次", fl.routes[1].count) or "")

        ClearPool(self.flightPool)
        local fy = 0
        for idx, r in ipairs(fl.routes or {}) do
            local row = self.flightPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.flightScroll.content)
                row:SetSize(CONTENT_W - 36, 22)
                row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.left:SetPoint("LEFT", 4, 0)
                row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.right:SetPoint("RIGHT", -4, 0)
                row.right:SetTextColor(0.64, 0.59, 0.50)
                self.flightPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -fy)
            row.left:SetText(string.format("|cFF88B5F5%d.|r %s", idx, r.route))
            row.right:SetText(string.format("%d 次 · 均 %s · 共 %s", r.count, AC.FormatShortDuration(r.avgSec), AC.FormatMoney(r.totalCost)))
            row:Show()
            fy = fy + 24
        end
        if #(fl.routes or {}) == 0 then
            local row = self.flightPool[1]
            if not row then
                row = CreateFrame("Frame", nil, self.flightScroll.content)
                row:SetSize(CONTENT_W - 36, 22)
                row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.left:SetPoint("LEFT", 4, 0)
                row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.right:SetPoint("RIGHT", -4, 0)
                self.flightPool[1] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -6)
            row.left:SetText("|cFF8C7E69下次乘坐狮鹫或双足飞龙落地后，将自动记录航线、耗时与花费。|r")
            row.right:SetText("")
            row:Show()
            fy = 28
        end
        self.flightScroll:SetContentHeight(math.max(10, fy))

        ClearPool(self.zonePool)
        local zy = 0
        local zones = zf.zones or {}
        local maxSec = (zones[1] and zones[1].activeSec) or 1
        self.zHint:SetText(string.format("踏足 %d 张地图 · 自动联动传承探索状态", #zones))
        local accents = { "gold", "teal", "blue" }
        for idx, z in ipairs(zones) do
            local bar = self.zonePool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.zoneScroll.content, CONTENT_W - 36, false)
                self.zonePool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -zy)

            local exp = AC.Heritage and AC.Heritage.GetExploreByZone(z.zone) or nil
            local expTag = ""
            local tipLines = {
                "有效停留：" .. AC.FormatDuration(z.activeSec),
                string.format("活跃等级：Lv.%d - Lv.%d | 完成任务：%d", z.minLv, z.maxLv, z.quests),
            }
            if exp then
                if exp.completed then
                    expTag = "  |cFFF2CC73[★ 已制霸]|r"
                    table.insert(tipLines, "传承探索：已完成全图探索制霸")
                else
                    expTag = string.format("  |cFF7DE0D6[探索 %d/%d]|r", exp.cur, exp.max)
                    if #(exp.missing or {}) > 0 then
                        table.insert(tipLines, "尚缺子区：" .. table.concat(exp.missing, "、", 1, math.min(5, #exp.missing)))
                    end
                    table.insert(tipLines, "点击该行直达传承图鉴查看全部子区")
                end
            end

            bar:SetRow(
                string.format("%d. %s%s", idx, z.zone, expTag),
                string.format("%s · %d任务", AC.FormatDuration(z.activeSec), z.quests),
                z.activeSec / math.max(1, maxSec),
                (exp and exp.completed) and "gold" or accents[((idx - 1) % 3) + 1],
                nil,
                z.zone,
                tipLines
            )
            bar:SetScript("OnClick", function()
                if exp then
                    InspectChallengeInCatalog(exp.id)
                end
            end)
            bar:Show()
            zy = zy + 33
        end
        self.zoneScroll:SetContentHeight(math.max(10, zy))
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 6: ★ 财富与随笔 (Gold Breakdown + Inline Heritage Diary & Tools)
-- ----------------------------------------------------------------------------
local function BuildWealthNotesView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local header = v:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", 2, -4)
    header:SetText("★ 财富账本、传承随笔与快捷维护")
    header:SetTextColor(0.96, 0.80, 0.42)

    -- 4 Wealth KPI Cards (h = 66)
    v.kpis = {
        bal  = C.CreateKPICard(v, 169, 66, "当前随身余额", C.COLORS.textGold, C.COLORS.borderGold),
        inc  = C.CreateKPICard(v, 169, 66, "记账累计收入", C.COLORS.textTeal),
        exp  = C.CreateKPICard(v, 169, 66, "记账累计支出", C.COLORS.textRed),
        rich = C.CreateKPICard(v, 169, 66, "最富有一日",   C.COLORS.textWarm),
    }
    v.kpis.bal:SetPoint("TOPLEFT", 0, -34)
    v.kpis.inc:SetPoint("TOPLEFT", 177, -34)
    v.kpis.exp:SetPoint("TOPLEFT", 354, -34)
    v.kpis.rich:SetPoint("TOPLEFT", 531, -34)

    -- Mid Row (h = 192): Left Gold Category Breakdown (346) + Right Diary Input & Tools (346)
    local catCard = C.CreateCard(v, 346, 192)
    catCard:SetPoint("TOPLEFT", 0, -110)
    AddCardHeader(catCard, "金币收支来源拆解", "青=净收入 · 红=净支出")
    v.catScroll = C.CreateScrollArea(catCard, 326, 150)
    v.catScroll:SetPoint("TOPLEFT", 10, -34)
    v.catPool = {}

    local toolCard = C.CreateCard(v, 346, 192, C.COLORS.borderGold)
    toolCard:SetPoint("TOPLEFT", 354, -110)
    AddCardHeader(toolCard, "记录传承随笔 & 快捷维护", "")

    local eb = CreateFrame("EditBox", nil, toolCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    eb:SetSize(236, 28)
    eb:SetPoint("TOPLEFT", 12, -38)
    eb:SetAutoFocus(false)
    eb:SetFontObject(GameFontHighlightSmall)
    eb:SetTextInsets(8, 8, 0, 0)
    eb:SetMaxLetters(140)
    C.ApplyBox(eb, { 0.04, 0.04, 0.04, 0.98 }, { 0.48, 0.38, 0.22, 0.88 }, 1)

    local function SubmitInlineNote()
        local txt = (eb:GetText() or ""):match("^%s*(.-)%s*$")
        if txt ~= "" then
            AC.AddMilestone("custom_note", txt, { author = "player" }, false)
            AC.Print("已写入传承随笔：|cFFFFE8A3" .. txt .. "|r")
            eb:SetText("")
            eb:ClearFocus()
            AC.RefreshUI()
        end
    end
    eb:SetScript("OnEnterPressed", SubmitInlineNote)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local saveBtn = C.CreatePillButton(toolCard, "刻入行纪", 80, 28, SubmitInlineNote, true)
    saveBtn:SetPoint("LEFT", eb, "RIGHT", 6, 0)

    v.perfText = toolCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.perfText:SetPoint("TOPLEFT", 12, -76)
    v.perfText:SetWidth(322)
    v.perfText:SetJustifyH("LEFT")
    v.perfText:SetTextColor(0.64, 0.59, 0.50)

    local b1 = C.CreatePillButton(toolCard, "暴雪原生设置", 156, 26, function()
        if AC.OpenSettings then AC.OpenSettings() end
    end)
    b1:SetPoint("TOPLEFT", 12, -116)

    local b2 = C.CreatePillButton(toolCard, "开关伴侣块 HUD", 156, 26, function()
        if AC.ToggleHUD then AC.ToggleHUD() end
    end)
    b2:SetPoint("LEFT", b1, "RIGHT", 10, 0)

    local b3 = C.CreatePillButton(toolCard, "清理旧流水瘦身", 156, 26, function()
        if AC.PruneSavedVariables then
            local n = AC.PruneSavedVariables(120)
            AC.Print(string.format("已清理 %d 条旧流水，传承与里程碑完整保留。", n))
            v:Refresh()
        end
    end)
    b3:SetPoint("TOPLEFT", 12, -150)

    local b4 = C.CreatePillButton(toolCard, "预览升级仪式", 156, 26, function()
        if AC.Alerts then AC.Alerts.RunTest("levelup") end
    end)
    b4:SetPoint("LEFT", b3, "RIGHT", 10, 0)

    -- Bottom: Filterable Heritage Milestones & Notes Feed (h = 242)
    local feedCard = C.CreateCard(v, CONTENT_W, 242)
    feedCard:SetPoint("TOPLEFT", 0, -312)
    AddCardHeader(feedCard, "传承里程碑与随笔编年史", "")

    local fDefs = {
        { key = "all",   label = "全部" },
        { key = "leg",   label = "传承/成就" },
        { key = "notes", label = "随笔" },
        { key = "hero",  label = "升级记录" },
    }
    v.nFilterBtns = {}
    local nfx = 240
    for _, fd in ipairs(fDefs) do
        local bw = (fd.key == "leg" or fd.key == "hero") and 78 or 54
        local b = C.CreatePillButton(feedCard, fd.label, bw, 20, function()
            notesFilter = fd.key
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", nfx, -8)
        v.nFilterBtns[fd.key] = b
        nfx = nfx + bw + 6
    end

    v.msScroll = C.CreateScrollArea(feedCard, CONTENT_W - 20, 198)
    v.msScroll:SetPoint("TOPLEFT", 10, -36)
    v.msPool = {}

    function v:Refresh()
        for k, b in pairs(self.nFilterBtns) do
            b:SetActive(k == notesFilter)
        end

        local ga = AC.Analytics.GetGoldAnalytics(selectedCharKey)
        self.kpis.bal:SetData(AC.FormatMoney(ga.currentCopper), "当前持有")
        self.kpis.inc:SetData("+" .. AC.FormatMoney(ga.totalIn), "任务/拾取/售卖")
        self.kpis.exp:SetData("-" .. AC.FormatMoney(ga.totalOut), "修理/飞行/训练")
        if ga.richestDay then
            self.kpis.rich:SetData("+" .. AC.FormatMoney(ga.richestNet), ga.richestDay)
        else
            self.kpis.rich:SetData("--", "等待更多记录")
        end

        ClearPool(self.catPool)
        local cy = 0
        local maxAmt = 1
        for _, c in ipairs(ga.categories or {}) do
            local m = math.max(c.income, c.expense)
            if m > maxAmt then maxAmt = m end
        end
        for idx, c in ipairs(ga.categories or {}) do
            local bar = self.catPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.catScroll.content, 310, false)
                self.catPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -cy)
            bar:SetRow(
                string.format("%s (%d笔)", c.label, c.count),
                AC.FormatSignedMoney(c.net),
                math.max(c.income, c.expense) / maxAmt,
                c.net >= 0 and "teal" or "red",
                nil,
                c.label,
                {
                    "累计收入：+" .. AC.FormatMoney(c.income),
                    "累计支出：-" .. AC.FormatMoney(c.expense),
                }
            )
            bar:Show()
            cy = cy + 32
        end
        self.catScroll:SetContentHeight(math.max(10, cy))

        local perf = AC.GetPerformanceStats()
        self.perfText:SetText(string.format("实时性能：内存 %.1f KB · 存档 %d 条 · 0 CLEU 战斗零卡顿", perf.memKB, perf.storedRows))

        local db = select(1, AC.Analytics.GetCharacterDB(selectedCharKey))
        local allMs = (db and db.milestones) or {}
        local filtered = {}
        for i = #allMs, 1, -1 do
            local m = allMs[i]
            local ok = false
            if notesFilter == "all" then
                ok = true
            elseif notesFilter == "notes" then
                ok = (m.type == "custom_note")
            elseif notesFilter == "hero" then
                ok = (m.type == "level_up" or m.type == "boss_kill")
            elseif notesFilter == "leg" then
                ok = (m.type == "heritage_explore" or m.type == "heritage_challenge" or m.type == "achievement")
            end
            if ok then table.insert(filtered, m) end
        end

        ClearPool(self.msPool)
        local my = 0
        for idx = 1, math.min(60, #filtered) do
            local m = filtered[idx]
            local row = self.msPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.msScroll.content)
                row:SetSize(CONTENT_W - 36, 26)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(16, 16)
                row.icon:SetPoint("LEFT", 2, 0)
                row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.title:SetPoint("LEFT", 24, 0)
                row.title:SetWidth(420)
                row.title:SetJustifyH("LEFT")
                row.title:SetWordWrap(false)
                row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.meta:SetPoint("RIGHT", -4, 0)
                row.meta:SetTextColor(0.58, 0.53, 0.45)
                self.msPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -my)
            row.icon:SetTexture(MILESTONE_ICONS[m.type] or MILESTONE_ICONS.achievement)
            row.title:SetText(m.title or "")
            if m.type == "custom_note" then
                row.title:SetTextColor(0.98, 0.88, 0.56)
            elseif m.type == "heritage_explore" or m.type == "heritage_challenge" or m.type == "achievement" then
                row.title:SetTextColor(0.52, 0.90, 0.84)
            else
                row.title:SetTextColor(0.92, 0.87, 0.78)
            end
            row.meta:SetText(string.format("Lv.%d · %s · %s", m.level or 1, m.zone or "", FormatShortDate(m.recordedAt)))
            row:Show()
            my = my + 28
        end
        self.msScroll:SetContentHeight(math.max(10, my))
    end

    return v
end

-- ============================================================================
-- 3. Character Switcher Dropdown & Shell Frame Construction
-- ============================================================================

local function ToggleCharacterDropdown(anchorBtn)
    local C = GetC()
    if not charDropdown then
        local dd = CreateFrame("Frame", nil, AC.uiFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
        dd:SetFrameStrata("DIALOG")
        dd:SetWidth(190)
        C.ApplyBox(dd, { 0.06, 0.052, 0.045, 0.98 }, C.COLORS.borderGold, 1)
        dd.pool = {}
        charDropdown = dd
    end
    if charDropdown:IsShown() then
        charDropdown:Hide()
        return
    end

    local chars = AC.Analytics.ListCharacters()
    ClearPool(charDropdown.pool)
    local y = 6
    for idx, ch in ipairs(chars) do
        local btn = charDropdown.pool[idx]
        if not btn then
            btn = CreateFrame("Button", nil, charDropdown)
            btn:SetSize(178, 34)
            btn.hl = btn:CreateTexture(nil, "BACKGROUND")
            btn.hl:SetAllPoints(btn)
            btn.hl:SetColorTexture(0.28, 0.21, 0.11, 0.85)
            btn.hl:Hide()
            btn.name = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            btn.name:SetPoint("TOPLEFT", 6, -3)
            btn.sub = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            btn.sub:SetPoint("TOPLEFT", 6, -18)
            btn.sub:SetTextColor(0.64, 0.58, 0.49)
            btn:SetScript("OnEnter", function(s) s.hl:Show() end)
            btn:SetScript("OnLeave", function(s) s.hl:Hide() end)
            charDropdown.pool[idx] = btn
        end
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", 6, -y)
        local cr, cg, cb = AC.GetClassColorRGB(ch.classToken)
        btn.name:SetText(ch.name .. (ch.isLive and " (当前)" or ""))
        btn.name:SetTextColor(cr, cg, cb)
        btn.sub:SetText(string.format("Lv.%d %s · %.1fh", ch.level, ch.className, (ch.totalPlayedSec or 0) / 3600))
        btn:SetScript("OnClick", function()
            selectedCharKey = ch.guid
            charDropdown:Hide()
            AC.RefreshUI()
        end)
        btn:Show()
        y = y + 36
    end
    charDropdown:SetHeight(math.max(44, y + 4))
    charDropdown:ClearAllPoints()
    charDropdown:SetPoint("TOPLEFT", anchorBtn, "BOTTOMLEFT", 0, -4)
    charDropdown:Show()
end

local function CreateMainPanel()
    if AC.uiFrame then
        return AC.uiFrame
    end
    local C = GetC()

    local f = CreateFrame("Frame", "AzerothChronicleMainFrame", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(PANEL_W, PANEL_H)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 16)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local pt, _, relPt, x, y = self:GetPoint()
        if AC.charDB then
            AC.charDB.uiPos = { pt, relPt, math.floor(x + 0.5), math.floor(y + 0.5) }
        end
    end)
    if AC.charDB and AC.charDB.uiPos then
        local p = AC.charDB.uiPos
        f:ClearAllPoints()
        f:SetPoint(p[1] or "CENTER", UIParent, p[2] or "CENTER", p[3] or 0, p[4] or 16)
    end
    C.ApplyBox(f, C.COLORS.panelBg, C.COLORS.borderGold, 2)
    C.AddGoldCorners(f, 16, 2)

    -- Left Sidebar (202px wide, Heritage-First 6 Views)
    local sidebar = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    sidebar:SetPoint("TOPLEFT", 2, -2)
    sidebar:SetPoint("BOTTOMLEFT", 2, 2)
    sidebar:SetWidth(SIDEBAR_W)
    C.ApplyBox(sidebar, C.COLORS.sidebarBg, { 0.30, 0.24, 0.16, 0.70 }, 1)

    local brandIcon = sidebar:CreateTexture(nil, "ARTWORK")
    brandIcon:SetSize(18, 18)
    brandIcon:SetPoint("TOPLEFT", 12, -14)
    brandIcon:SetTexture("Interface\\Icons\\Achievement_General")
    brandIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local brand = sidebar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    brand:SetPoint("LEFT", brandIcon, "RIGHT", 6, 0)
    brand:SetText("艾泽拉斯行纪")
    brand:SetTextColor(0.96, 0.80, 0.42)

    local subBrand = sidebar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subBrand:SetPoint("TOPLEFT", 14, -37)
    subBrand:SetWidth(SIDEBAR_W - 24)
    subBrand:SetJustifyH("LEFT")
    subBrand:SetWordWrap(false)
    subBrand:SetText("无限服传承助手 · v" .. AC.VERSION)
    subBrand:SetTextColor(0.58, 0.52, 0.44)

    -- Account Character Switcher Box
    local charBtn = CreateFrame("Button", nil, sidebar, BackdropTemplateMixin and "BackdropTemplate" or nil)
    charBtn:SetSize(SIDEBAR_W - 22, 64)
    charBtn:SetPoint("TOPLEFT", 11, -58)
    C.ApplyBox(charBtn, { 0.10, 0.086, 0.070, 0.96 }, { 0.46, 0.36, 0.20, 0.85 }, 1)

    local cLbl = charBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cLbl:SetPoint("TOPLEFT", 9, -7)
    cLbl:SetText("当前角色（点击切换）")
    cLbl:SetTextColor(0.60, 0.54, 0.45)

    f.charNameText = charBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.charNameText:SetPoint("TOPLEFT", 9, -25)
    f.charNameText:SetWidth(142)
    f.charNameText:SetJustifyH("LEFT")
    f.charNameText:SetWordWrap(false)

    local arrow = charBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    arrow:SetPoint("TOPRIGHT", -9, -26)
    arrow:SetText("v")
    arrow:SetTextColor(0.92, 0.76, 0.38)

    f.charMetaText = charBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.charMetaText:SetPoint("TOPLEFT", 9, -44)
    f.charMetaText:SetWidth(162)
    f.charMetaText:SetJustifyH("LEFT")
    f.charMetaText:SetWordWrap(false)
    f.charMetaText:SetTextColor(0.76, 0.66, 0.52)

    charBtn:SetScript("OnEnter", function(s) s:SetBackdropBorderColor(0.94, 0.76, 0.36, 1) end)
    charBtn:SetScript("OnLeave", function(s) s:SetBackdropBorderColor(0.46, 0.36, 0.20, 0.85) end)
    charBtn:SetScript("OnClick", function(s) ToggleCharacterDropdown(s) end)

    -- 6 Heritage-First Navigation Items
    local navDefs = {
        { key = "heritage_home", label = "传承总览",   icon = "Interface\\Icons\\Achievement_General", badge = "核心" },
        { key = "catalog",       label = "传承图鉴",   icon = "Interface\\Icons\\INV_Misc_Book_09",    badge = "图鉴" },
        { key = "family",        label = "战网家族谱", icon = "Interface\\Icons\\INV_Banner_03" },
        { key = "chronicle",     label = "成长编年史", icon = "Interface\\Icons\\Spell_Holy_BlessedRecovery" },
        { key = "zones",         label = "足迹与航旅", icon = "Interface\\Icons\\INV_Misc_Map_01" },
        { key = "wealth_notes",  label = "财富与随笔", icon = "Interface\\Icons\\INV_Misc_Coin_02" },
    }
    for i, nd in ipairs(navDefs) do
        local nb = CreateFrame("Button", nil, sidebar, BackdropTemplateMixin and "BackdropTemplate" or nil)
        nb:SetSize(SIDEBAR_W - 20, 36)
        nb:SetPoint("TOPLEFT", 10, -138 - (i - 1) * 44)
        C.ApplyBox(nb, { 0.08, 0.07, 0.06, 0.0 }, { 0.30, 0.24, 0.16, 0.0 }, 1)

        nb.bar = nb:CreateTexture(nil, "OVERLAY")
        nb.bar:SetPoint("LEFT", 0, 0)
        nb.bar:SetSize(3, 24)
        nb.bar:SetColorTexture(0.95, 0.78, 0.38, 1)
        nb.bar:Hide()

        nb.icon = nb:CreateTexture(nil, "ARTWORK")
        nb.icon:SetSize(16, 16)
        nb.icon:SetPoint("LEFT", 10, 0)
        nb.icon:SetTexture(nd.icon)
        nb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        nb.label = nb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        nb.label:SetPoint("LEFT", nb.icon, "RIGHT", 8, 0)
        nb.label:SetText(nd.label)
        nb.label:SetTextColor(0.78, 0.72, 0.62)

        if nd.badge then
            local bg = CreateFrame("Frame", nil, nb, BackdropTemplateMixin and "BackdropTemplate" or nil)
            bg:SetSize(36, 17)
            bg:SetPoint("RIGHT", -6, 0)
            C.ApplyBox(bg, { 0.26, 0.19, 0.08, 0.95 }, { 0.76, 0.58, 0.24, 0.9 }, 1)
            local bt = bg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            bt:SetPoint("CENTER", 0, 0)
            bt:SetText(nd.badge)
            bt:SetTextColor(0.96, 0.80, 0.42)
        end

        nb:SetScript("OnEnter", function(s)
            if activeTab ~= nd.key then
                s:SetBackdropColor(0.14, 0.12, 0.09, 0.85)
                s.label:SetTextColor(0.96, 0.88, 0.70)
            end
        end)
        nb:SetScript("OnLeave", function(s)
            if activeTab ~= nd.key then
                s:SetBackdropColor(0.08, 0.07, 0.06, 0.0)
                s.label:SetTextColor(0.78, 0.72, 0.62)
            end
        end)
        nb:SetScript("OnClick", function()
            AC.OpenTab(nd.key)
        end)
        navButtons[nd.key] = nb
    end

    -- Sidebar Bottom Actions
    local posterBtn = C.CreatePillButton(sidebar, "★ 传承战报留影", SIDEBAR_W - 22, 32, function()
        if AC.ShowPoster then
            AC.ShowPoster(selectedCharKey)
        end
    end, true)
    posterBtn:SetPoint("BOTTOMLEFT", 11, 70)

    local exportBtn = C.CreatePillButton(sidebar, "导出档案", 86, 26, ShowExportDialog)
    exportBtn:SetPoint("BOTTOMLEFT", 11, 38)

    local cfgBtn = C.CreatePillButton(sidebar, "插件设置", 86, 26, function()
        if AC.OpenSettings then AC.OpenSettings() end
    end)
    cfgBtn:SetPoint("LEFT", exportBtn, "RIGHT", 8, 0)

    local dot = sidebar:CreateTexture(nil, "ARTWORK")
    dot:SetSize(8, 8)
    dot:SetPoint("BOTTOMLEFT", 12, 13)
    dot:SetTexture(MEDIA .. "DotGreen.tga")

    local footerTxt = sidebar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    footerTxt:SetPoint("LEFT", dot, "RIGHT", 6, 0)
    footerTxt:SetText("0 CLEU · 传承核心引擎")
    footerTxt:SetTextColor(0.52, 0.48, 0.40)

    -- Close Button
    local closeBtn = C.CreatePillButton(f, "×", 26, 26, function()
        f:Hide()
    end)
    closeBtn:SetPoint("TOPRIGHT", -12, -12)

    -- Right Content Host
    local contentHost = CreateFrame("Frame", nil, f)
    contentHost:SetPoint("TOPLEFT", CONTENT_X, -12)
    contentHost:SetSize(CONTENT_W, PANEL_H - 24)

    views.heritage_home = BuildHeritageHomeView(contentHost)
    views.catalog       = BuildCatalogView(contentHost)
    views.family        = BuildFamilyView(contentHost)
    views.chronicle     = BuildChronicleView(contentHost)
    views.zones         = BuildZonesView(contentHost)
    views.wealth_notes  = BuildWealthNotesView(contentHost)

    for _, vw in pairs(views) do
        vw:Hide()
    end

    f:SetScript("OnHide", function()
        if charDropdown then charDropdown:Hide() end
    end)

    f:Hide()
    AC.uiFrame = f
    return f
end

local function UpdateSidebarVisuals()
    if not AC.uiFrame then return end
    local db, isLive = AC.Analytics.GetCharacterDB(selectedCharKey)
    if db and db.meta then
        local cr, cg, cb = AC.GetClassColorRGB(db.meta.classToken)
        AC.uiFrame.charNameText:SetText(db.meta.name or "未知角色")
        AC.uiFrame.charNameText:SetTextColor(cr, cg, cb)
        local lv = (db.summary and db.summary.currentLevel) or 1
        local played = (db.summary and db.summary.totalPlayedSec) or 0
        if isLive then
            lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), lv)
            if AC.GetLivePlayedSeconds then
                played = select(1, AC.GetLivePlayedSeconds())
            end
        end
        AC.uiFrame.charMetaText:SetText(string.format("Lv.%d %s · %.1fh", lv, db.meta.className or "", played / 3600))
    end

    for key, nb in pairs(navButtons) do
        if key == activeTab then
            nb:SetBackdropColor(0.19, 0.14, 0.08, 0.98)
            nb:SetBackdropBorderColor(0.86, 0.66, 0.28, 0.92)
            nb.bar:Show()
            nb.label:SetTextColor(0.99, 0.91, 0.68)
        else
            nb:SetBackdropColor(0.08, 0.07, 0.06, 0.0)
            nb:SetBackdropBorderColor(0.30, 0.24, 0.16, 0.0)
            nb.bar:Hide()
            nb.label:SetTextColor(0.78, 0.72, 0.62)
        end
    end
end

function AC.RefreshUI()
    if not AC.uiFrame or not AC.uiFrame:IsShown() then
        return
    end
    if not selectedCharKey then
        selectedCharKey = AC.charKey
    end
    UpdateSidebarVisuals()
    for key, vw in pairs(views) do
        if key == activeTab then
            vw:Show()
            if vw.Refresh then
                vw:Refresh()
            end
        else
            vw:Hide()
        end
    end
end

function AC.OpenTab(tabKey)
    if tabKey == "overview" then
        tabKey = "heritage_home"
    elseif tabKey == "heritage" or tabKey == "legacy" then
        tabKey = "catalog"
    elseif tabKey == "gold" or tabKey == "notes" then
        tabKey = "wealth_notes"
    end
    if tabKey ~= "heritage_home" and tabKey ~= "catalog" and tabKey ~= "family"
        and tabKey ~= "chronicle" and tabKey ~= "zones" and tabKey ~= "wealth_notes" then
        tabKey = "heritage_home"
    end
    activeTab = tabKey
    local f = CreateMainPanel()
    if not selectedCharKey then
        selectedCharKey = AC.charKey
    end
    f:Show()
    AC.RefreshUI()
end

function AC.ToggleUI()
    local f = CreateMainPanel()
    if f:IsShown() then
        f:Hide()
    else
        if not selectedCharKey then
            selectedCharKey = AC.charKey
        end
        f:Show()
        AC.RefreshUI()
    end
end
