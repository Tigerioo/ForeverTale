-- ForeverTale (无限物语): Personal Travel Journal & Analytics Companion UI (v0.8.0)
-- Travel-journal-first layout (900x570):
--   * Default Landing: 行纪总览 (Archetype + 4 KPIs + Top Zones + Highlights/Notes Timeline)
--   * Primary Tabs: 行纪总览 / 足迹与航旅 / 宿敌与战友 / 财富账本 / 传承档案 / 战网家族 (>=2 alts)
--   * Bottom Actions: ★ 旅行手账 (Poster) / 记随笔 / 设置
-- Zero developer jargon, zero taint, zero unsupported glyphs.

local _, AC = ...

local MEDIA = "Interface\\AddOns\\ForeverTale\\Media\\"
local PANEL_W, PANEL_H = 900, 570
local SIDEBAR_W = 192
local CONTENT_X = SIDEBAR_W + 12
local CONTENT_W = PANEL_W - CONTENT_X - 14 -- 682

local activeTab = "overview"
local selectedCharKey = nil
local catalogFilter = "nearby"
local catalogSearch = ""
local selectedChallengeId = nil
local journeyTopMode = "chart" -- "chart" | "rows"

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
-- 1. Utility Modals: Quick Note & Export Recap
-- ============================================================================

local function ShowNoteDialog()
    local C = GetC()
    if not AC.noteDialog then
        local d = CreateFrame("Frame", "ForeverTaleNoteDialog", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(420, 130)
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
        title:SetText("记一句随笔")
        title:SetTextColor(0.95, 0.80, 0.45)

        local eb = CreateFrame("EditBox", nil, d, BackdropTemplateMixin and "BackdropTemplate" or nil)
        eb:SetSize(388, 30)
        eb:SetPoint("TOPLEFT", 16, -40)
        eb:SetAutoFocus(true)
        eb:SetFontObject(GameFontHighlight)
        eb:SetTextInsets(8, 8, 0, 0)
        eb:SetMaxLetters(140)
        C.ApplyBox(eb, { 0.04, 0.04, 0.04, 0.98 }, { 0.48, 0.38, 0.22, 0.85 }, 1)

        local function Submit()
            local text = (eb:GetText() or ""):match("^%s*(.-)%s*$")
            if text ~= "" then
                AC.AddMilestone("custom_note", text, { author = "player" }, false)
                AC.Print("已保存随笔：|cFFFFE8A3" .. text .. "|r")
                if AC.RefreshUI then AC.RefreshUI() end
            end
            eb:SetText("")
            d:Hide()
        end

        eb:SetScript("OnEnterPressed", Submit)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)

        local saveBtn = C.CreatePillButton(d, "保存", 96, 28, Submit, true)
        saveBtn:SetPoint("BOTTOMRIGHT", -16, 14)
        local cancelBtn = C.CreatePillButton(d, "取消", 74, 28, function() d:Hide() end)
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
        local d = CreateFrame("Frame", "ForeverTaleExportDialog", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(560, 390)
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
        title:SetText("导出无限物语旅行日志（Ctrl+C / Cmd+C 复制）")
        title:SetTextColor(0.95, 0.80, 0.45)

        local sf = CreateFrame("ScrollFrame", "ForeverTaleExportScroll", d, "UIPanelScrollFrameTemplate")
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
-- 2. 3-Step First-Run Onboarding Guide
-- ============================================================================

local onboardingSteps = {
    {
        title = "1 / 3 · 静默记录你的艾泽拉斯物语",
        body = "无限物语会在后台零卡顿记录你的每级耗时、地图足迹、鸟点航旅、\n宿敌与战友、财富收支以及传承进度，完全不打扰你专心冒险。",
    },
    {
        title = "2 / 3 · 随手写一句旅途随笔",
        body = "点左下角「记随笔」或聊天框输入 /ft note 即可记下此刻的心情，\n它会与升级、首杀、达成传承一起沉淀为你的专属成长时间轴。",
    },
    {
        title = "3 / 3 · 一键生成旅行手账卡片",
        body = "随时点击左下角「★ 旅行手账」，把你的游玩时长、最深足迹、宿敌战友\n与最新随笔浓缩成一张暗金手账卡片，一键纯净截图留念或分享！",
    },
}

local onboardingOverlay = nil
local onboardingIndex = 1

local function ShowOnboarding(stepIdx)
    if not AC.uiFrame then return end
    local C = GetC()
    if not onboardingOverlay then
        local ov = CreateFrame("Frame", nil, AC.uiFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
        ov:SetAllPoints(AC.uiFrame)
        ov:SetFrameLevel(AC.uiFrame:GetFrameLevel() + 20)
        ov:EnableMouse(true)
        local dim = ov:CreateTexture(nil, "BACKGROUND")
        dim:SetAllPoints(ov)
        dim:SetColorTexture(0, 0, 0, 0.62)

        local box = CreateFrame("Frame", nil, ov, BackdropTemplateMixin and "BackdropTemplate" or nil)
        box:SetSize(440, 208)
        box:SetPoint("CENTER", ov, "CENTER", 0, 12)
        C.ApplyBox(box, { 0.08, 0.07, 0.06, 0.99 }, C.COLORS.borderBright, 2)
        C.AddGoldCorners(box, 14, 2)

        local tag = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tag:SetPoint("TOPLEFT", 18, -14)
        tag:SetText("欢迎来到无限物语 · 旅行日志导览")
        tag:SetTextColor(0.50, 0.88, 0.82)

        box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        box.title:SetPoint("TOPLEFT", 18, -36)
        box.title:SetTextColor(0.96, 0.82, 0.44)

        box.body = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        box.body:SetPoint("TOPLEFT", 18, -68)
        box.body:SetWidth(404)
        box.body:SetJustifyH("LEFT")
        box.body:SetSpacing(4)
        box.body:SetTextColor(0.90, 0.86, 0.78)

        local skipBtn = C.CreatePillButton(box, "跳过", 76, 28, function()
            AC.SetSetting("onboardingDone", true)
            ov:Hide()
        end)
        skipBtn:SetPoint("BOTTOMLEFT", 18, 16)

        box.nextBtn = C.CreatePillButton(box, "下一步", 112, 28, function()
            if onboardingIndex < #onboardingSteps then
                ShowOnboarding(onboardingIndex + 1)
            else
                AC.SetSetting("onboardingDone", true)
                ov:Hide()
            end
        end, true)
        box.nextBtn:SetPoint("BOTTOMRIGHT", -18, 16)

        ov.box = box
        onboardingOverlay = ov
    end

    onboardingIndex = stepIdx or 1
    local st = onboardingSteps[onboardingIndex]
    onboardingOverlay.box.title:SetText(st.title)
    onboardingOverlay.box.body:SetText(st.body)
    onboardingOverlay.box.nextBtn.label:SetText(onboardingIndex >= #onboardingSteps and "开始使用" or "下一步")
    onboardingOverlay:Show()
end

-- ============================================================================
-- 3. Views (Default: 传承图鉴 / 我的足迹 / 战网家族 + Optional 更多)
-- ============================================================================

local views = {}
local navButtons = {}
local charDropdown = nil

local function InspectChallengeInCatalog(challengeId, switchFilter)
    selectedChallengeId = challengeId
    if switchFilter then
        catalogFilter = switchFilter
    end
    AC.OpenTab("catalog")
end

-- ----------------------------------------------------------------------------
-- VIEW 1 (DEFAULT HOME): 传承图鉴
-- ----------------------------------------------------------------------------
local function BuildCatalogView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- One-Line Action Recommendation Banner ("现在去哪里")
    local nudgeBtn = CreateFrame("Button", nil, v, BackdropTemplateMixin and "BackdropTemplate" or nil)
    nudgeBtn:SetSize(CONTENT_W, 32)
    nudgeBtn:SetPoint("TOPLEFT", 0, 0)
    C.ApplyBox(nudgeBtn, { 0.14, 0.11, 0.065, 0.96 }, C.COLORS.borderGold, 1)

    local nIcon = nudgeBtn:CreateTexture(nil, "ARTWORK")
    nIcon:SetSize(16, 16)
    nIcon:SetPoint("LEFT", 10, 0)
    nIcon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
    nIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    v.nudgeText = nudgeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.nudgeText:SetPoint("LEFT", nIcon, "RIGHT", 8, 0)
    v.nudgeText:SetWidth(CONTENT_W - 110)
    v.nudgeText:SetJustifyH("LEFT")
    v.nudgeText:SetWordWrap(false)
    v.nudgeText:SetTextColor(0.98, 0.88, 0.56)

    v.nudgeAction = nudgeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.nudgeAction:SetPoint("RIGHT", -10, 0)
    v.nudgeAction:SetText("查看详情 >")
    v.nudgeAction:SetTextColor(0.50, 0.88, 0.82)

    v.nudgeTargetId = nil
    nudgeBtn:SetScript("OnClick", function()
        if v.nudgeTargetId then
            selectedChallengeId = v.nudgeTargetId
            catalogFilter = "all"
            v:Refresh()
        end
    end)

    -- Filter Pills + Live Search Row
    local filterDefs = {
        { key = "nearby",  label = "适合现在" },
        { key = "sprint",  label = "快完成" },
        { key = "explore", label = "探索" },
        { key = "all",     label = "全部" },
        { key = "done",    label = "已完成" },
    }
    v.filterBtns = {}
    local fx = 0
    for _, fd in ipairs(filterDefs) do
        local bw = (fd.key == "nearby") and 74 or ((fd.key == "sprint" or fd.key == "done") and 62 or 52)
        local b = C.CreatePillButton(v, fd.label, bw, 24, function()
            catalogFilter = fd.key
            v.listScroll:ResetScroll()
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", fx, -40)
        v.filterBtns[fd.key] = b
        fx = fx + bw + 6
    end

    local searchBox = CreateFrame("EditBox", nil, v, BackdropTemplateMixin and "BackdropTemplate" or nil)
    searchBox:SetSize(224, 24)
    searchBox:SetPoint("TOPRIGHT", -66, -40)
    searchBox:SetAutoFocus(false)
    searchBox:SetFontObject(GameFontHighlightSmall)
    searchBox:SetTextInsets(8, 8, 0, 0)
    searchBox:SetMaxLetters(40)
    C.ApplyBox(searchBox, { 0.05, 0.045, 0.04, 0.98 }, { 0.48, 0.38, 0.22, 0.88 }, 1)

    local ph = searchBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ph:SetPoint("LEFT", 8, 0)
    ph:SetText("搜索传承名或地名...")
    ph:SetTextColor(0.48, 0.44, 0.38)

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

    local rescanBtn = C.CreatePillButton(v, "刷新", 58, 24, function()
        if AC.Heritage then
            AC.Heritage.ScanAll()
            v:Refresh()
        end
    end)
    rescanBtn:SetPoint("TOPRIGHT", 0, -40)

    -- Master-Detail Split (h = 418)
    local listCard = C.CreateCard(v, 364, 418)
    listCard:SetPoint("TOPLEFT", 0, -72)
    v.listScroll = C.CreateScrollArea(listCard, 348, 402)
    v.listScroll:SetPoint("TOPLEFT", 8, -8)
    v.listPool = {}

    local detCard = C.CreateCard(v, 310, 418, C.COLORS.borderGold)
    detCard:SetPoint("TOPLEFT", 372, -72)

    v.detIcon = detCard:CreateTexture(nil, "ARTWORK")
    v.detIcon:SetSize(34, 34)
    v.detIcon:SetPoint("TOPLEFT", 14, -14)
    v.detIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    v.detTitle = detCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.detTitle:SetPoint("TOPLEFT", 56, -13)
    v.detTitle:SetWidth(242)
    v.detTitle:SetJustifyH("LEFT")
    v.detTitle:SetWordWrap(false)
    v.detTitle:SetTextColor(0.96, 0.82, 0.45)

    v.detCat = detCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.detCat:SetPoint("TOPLEFT", 56, -34)
    v.detCat:SetTextColor(0.54, 0.88, 0.82)

    v.detDesc = detCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.detDesc:SetPoint("TOPLEFT", 14, -56)
    v.detDesc:SetWidth(282)
    v.detDesc:SetJustifyH("LEFT")
    v.detDesc:SetTextColor(0.78, 0.74, 0.66)

    v.detBar = C.CreateHorizontalBarRow(detCard, 282, false)
    v.detBar:SetPoint("TOPLEFT", 14, -92)

    v.pinBtn = C.CreatePillButton(detCard, "★ 钉选到屏幕", 282, 30, function()
        if selectedChallengeId and AC.Heritage then
            AC.Heritage.SetPinnedChallenge(selectedChallengeId)
            v:Refresh()
        end
    end, true)
    v.pinBtn:SetPoint("TOPLEFT", 14, -128)

    local critHdr = detCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    critHdr:SetPoint("TOPLEFT", 14, -168)
    critHdr:SetText("还差哪些子项")
    critHdr:SetTextColor(0.90, 0.78, 0.50)

    v.critScroll = C.CreateScrollArea(detCard, 286, 214)
    v.critScroll:SetPoint("TOPLEFT", 12, -190)
    v.critPool = {}

    function v:RefreshDetail(ch)
        if not ch then
            self.detIcon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
            self.detTitle:SetText("选择一项传承")
            self.detCat:SetText("")
            self.detDesc:SetText("点击左侧任意一项，查看还缺哪些地点或条件。")
            self.detBar:Hide()
            self.pinBtn:Hide()
            ClearPool(self.critPool)
            return
        end

        self.detIcon:SetTexture(ch.icon or "Interface\\Icons\\Achievement_General")
        self.detTitle:SetText(ch.name)
        local statusTxt = ch.completed and ("已完成" .. (ch.earnedDate ~= "" and (" · " .. ch.earnedDate) or "")) or "进行中"
        self.detCat:SetText(ch.catName .. " · " .. statusTxt)
        self.detDesc:SetText((ch.desc and ch.desc ~= "") and ch.desc or "")

        self.detBar:SetRow(
            ch.completed and "已完成" or "当前进度",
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
                self.pinBtn.label:SetText("★ 已钉选到屏幕（点击取消）")
            else
                self.pinBtn.label:SetText("★ 钉选到屏幕")
            end
        end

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
                text = ch.completed and "全部条件均已完成" or string.format("当前进度：%d / %d", ch.cur, ch.max),
                done = ch.completed,
            })
        end

        for idx, it in ipairs(items) do
            local row = self.critPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.critScroll.content)
                row:SetSize(268, 22)
                row.txt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.txt:SetPoint("LEFT", 4, 0)
                row.txt:SetWidth(262)
                row.txt:SetJustifyH("LEFT")
                row.txt:SetWordWrap(false)
                self.critPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -cy)
            if it.done then
                row.txt:SetText("|cFF6EE39B[已完成]|r " .. it.text)
                row.txt:SetTextColor(0.60, 0.70, 0.60)
            else
                row.txt:SetText("|cFFF2CC73[还差]|r " .. it.text)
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

        local msg, target = AC.Heritage and AC.Heritage.GetLoginRecommendation() or nil, nil
        if msg then
            self.nudgeText:SetText(msg)
            self.nudgeTargetId = target and target.id or nil
            self.nudgeAction:SetShown(self.nudgeTargetId ~= nil)
        else
            self.nudgeText:SetText("正在加载传承数据，稍候片刻即可查看推荐目标...")
            self.nudgeTargetId = nil
            self.nudgeAction:Hide()
        end

        local data = AC.Analytics.GetAccountLegacyProgress(catalogFilter, catalogSearch)
        local list = data.challenges or {}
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
                btn:SetSize(332, 44)
                C.ApplyBox(btn, { 0.10, 0.088, 0.076, 0.90 }, { 0.30, 0.24, 0.17, 0.65 }, 1)

                btn.icon = btn:CreateTexture(nil, "ARTWORK")
                btn.icon:SetSize(26, 26)
                btn.icon:SetPoint("LEFT", 7, 0)
                btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

                btn.title = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                btn.title:SetPoint("TOPLEFT", 40, -6)
                btn.title:SetWidth(202)
                btn.title:SetJustifyH("LEFT")
                btn.title:SetWordWrap(false)

                btn.pctTxt = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                btn.pctTxt:SetPoint("TOPRIGHT", -8, -6)

                btn.track = btn:CreateTexture(nil, "BACKGROUND")
                btn.track:SetPoint("BOTTOMLEFT", 40, 8)
                btn.track:SetSize(284, 7)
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

            local tag = ""
            if pinnedId == ch.id then
                tag = "|cFFFFD100[钉]|r "
            elseif not ch.completed and ch.proxTag then
                local col = (ch.proxRank == 0) and "7DE0D6" or ((ch.proxRank == 1) and "F2CC73" or "88B5F5")
                tag = "|cFF" .. col .. "[" .. ch.proxTag .. "]|r "
            end
            btn.title:SetText(tag .. ch.name)
            btn.title:SetTextColor(ch.completed and 0.96 or 0.94, ch.completed and 0.84 or 0.90, ch.completed and 0.48 or 0.78)

            btn.pctTxt:SetText(string.format("%d/%d", ch.cur, ch.max))
            btn.pctTxt:SetTextColor(ch.completed and 0.96 or 0.50, ch.completed and 0.80 or 0.88, ch.completed and 0.42 or 0.82)

            local pal = ch.completed and C.BAR_PALETTE.gold or (ch.isExplore and C.BAR_PALETTE.teal or C.BAR_PALETTE.blue)
            btn.fill:SetVertexColor(pal.fill[1], pal.fill[2], pal.fill[3])
            btn.fill:SetWidth(math.max(3, math.floor(284 * math.max(0.02, math.min(1, ch.pct / 100)))))

            if selectedChallengeId == ch.id then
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
-- VIEW 1 (DEFAULT HOME): 行纪总览 (Travel Journal Home)
-- ----------------------------------------------------------------------------
local function BuildOverviewView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- Hero Archetype & Quick Journal Bar (h = 68)
    local heroCard = C.CreateCard(v, CONTENT_W, 68, C.COLORS.borderGold)
    heroCard:SetPoint("TOPLEFT", 0, 0)

    local heroIcon = heroCard:CreateTexture(nil, "ARTWORK")
    heroIcon:SetSize(34, 34)
    heroIcon:SetPoint("TOPLEFT", 14, -17)
    heroIcon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
    heroIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    v.archTitle = heroCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.archTitle:SetPoint("TOPLEFT", 58, -13)
    v.archTitle:SetWidth(416)
    v.archTitle:SetJustifyH("LEFT")
    v.archTitle:SetWordWrap(false)
    v.archTitle:SetTextColor(0.97, 0.83, 0.46)

    v.archTraits = heroCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.archTraits:SetPoint("TOPLEFT", 58, -38)
    v.archTraits:SetWidth(416)
    v.archTraits:SetJustifyH("LEFT")
    v.archTraits:SetWordWrap(false)
    v.archTraits:SetTextColor(0.72, 0.67, 0.58)

    local noteQuickBtn = C.CreatePillButton(heroCard, "+ 记随笔", 92, 28, function()
        ShowNoteDialog()
    end, true)
    noteQuickBtn:SetPoint("TOPRIGHT", -108, -20)

    local exportQuickBtn = C.CreatePillButton(heroCard, "导出日志", 90, 28, function()
        ShowExportDialog()
    end)
    exportQuickBtn:SetPoint("TOPRIGHT", -12, -20)

    -- 4 Core Travel KPI Cards (y = -76, h = 66)
    v.kpis = {
        played  = C.CreateKPICard(v, 164, 66, "总冒险时长", C.COLORS.textGold, C.COLORS.borderGold),
        zones   = C.CreateKPICard(v, 164, 66, "足迹与航旅", C.COLORS.textTeal),
        quests  = C.CreateKPICard(v, 164, 66, "任务与征战", C.COLORS.textWarm),
        wealth  = C.CreateKPICard(v, 164, 66, "当前财富",   C.COLORS.textGreen),
    }
    v.kpis.played:SetPoint("TOPLEFT", 0, -76)
    v.kpis.zones:SetPoint("TOPLEFT", 172, -76)
    v.kpis.quests:SetPoint("TOPLEFT", 344, -76)
    v.kpis.wealth:SetPoint("TOPLEFT", 516, -76)

    -- Bottom Left (w = 314, h = 338): Top Zones + Fun Memory Card
    local zCard = C.CreateCard(v, 314, 240)
    zCard:SetPoint("TOPLEFT", 0, -150)
    _, v.zHint = AddCardHeader(zCard, "最深足迹 TOP 5", "点击查看探索")
    v.zoneBars = {}
    for i = 1, 5 do
        local bar = C.CreateHorizontalBarRow(zCard, 290, false)
        bar:SetPoint("TOPLEFT", 12, -34 - (i - 1) * 38)
        v.zoneBars[i] = bar
    end

    local memCard = C.CreateCard(v, 314, 90, C.COLORS.borderGold)
    memCard:SetPoint("TOPLEFT", 0, -398)
    AddCardHeader(memCard, "旅途趣味档案", "", C.COLORS.textGold)
    v.memLine1 = memCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.memLine1:SetPoint("TOPLEFT", 12, -34)
    v.memLine1:SetWidth(290)
    v.memLine1:SetJustifyH("LEFT")
    v.memLine1:SetWordWrap(false)
    v.memLine1:SetTextColor(0.92, 0.86, 0.74)

    v.memLine2 = memCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.memLine2:SetPoint("TOPLEFT", 12, -56)
    v.memLine2:SetWidth(290)
    v.memLine2:SetJustifyH("LEFT")
    v.memLine2:SetWordWrap(false)
    v.memLine2:SetTextColor(0.56, 0.88, 0.82)

    -- Bottom Right (w = 360, h = 338): Highlights & Notes Timeline
    local tlCard = C.CreateCard(v, 360, 338)
    tlCard:SetPoint("TOPLEFT", 322, -150)
    _, v.tlHint = AddCardHeader(tlCard, "旅途高光与随笔", "按时间倒序")
    v.tlScroll = C.CreateScrollArea(tlCard, 340, 292)
    v.tlScroll:SetPoint("TOPLEFT", 10, -34)
    v.tlPool = {}

    function v:Refresh()
        local ov = AC.Analytics.GetOverview(selectedCharKey)
        local nc = AC.Analytics.GetNemesisAndCompanions(selectedCharKey)
        if not ov then return end

        self.archTitle:SetText(string.format("%s · %s", ov.meta.name or "艾泽拉斯旅人", ov.archetypeTitle or "艾泽拉斯旅人"))
        local traitParts = {}
        for i = 1, math.min(3, #(ov.traits or {})) do
            local tr = ov.traits[i]
            if type(tr) == "table" and tr.tag then
                table.insert(traitParts, "◆ " .. tr.tag)
            elseif type(tr) == "string" then
                table.insert(traitParts, "◆ " .. tr)
            end
        end
        self.archTraits:SetText(#traitParts > 0 and table.concat(traitParts, "   ") or "静默记录你的每一步艾泽拉斯物语")

        self.kpis.played:SetData(string.format("%.1f h", (ov.totalPlayedSec or 0) / 3600),
            string.format("Lv.%d · 本级 %s", ov.level or 1, AC.FormatShortDuration(ov.levelPlayedSec or 0)))
        self.kpis.zones:SetData(string.format("%d 张地图", ov.zonesVisited or 0),
            string.format("坐鸟 %d 次 · %s", ov.totalFlights or 0, AC.FormatShortDuration(ov.totalFlightSeconds or 0)))
        self.kpis.quests:SetData(string.format("%d 任务", ov.totalQuests or 0),
            string.format("击败 %d · 阵亡 %d", ov.totalKills or 0, ov.totalDeaths or 0))
        local legSub = (ov.legacyTotal or 0) > 0
            and string.format("传承 %d/%d", ov.legacyCompleted or 0, ov.legacyTotal)
            or string.format("传承 %d 项", ov.legacyCompleted or 0)
        self.kpis.wealth:SetData(AC.FormatMoney(ov.moneyCopper or 0), legSub)

        -- Top 5 Zones
        local zones = ov.topZones or {}
        local maxSec = (zones[1] and zones[1].activeSec) or 1
        local accents = { "gold", "teal", "blue", "teal", "gold" }
        self.zHint:SetText(string.format("共踏足 %d 图", ov.zonesVisited or 0))
        for i = 1, 5 do
            local z = zones[i]
            local bar = self.zoneBars[i]
            if z then
                local exp = AC.Heritage and AC.Heritage.GetExploreByZone(z.zone) or nil
                bar:SetRow(
                    string.format("%d. %s", i, z.zone),
                    AC.FormatDuration(z.activeSec),
                    z.activeSec / math.max(1, maxSec),
                    accents[i],
                    nil,
                    z.zone,
                    { "停留时长：" .. AC.FormatDuration(z.activeSec), string.format("任务 %d · 阵亡 %d", z.quests or 0, z.deaths or 0) }
                )
                bar:SetScript("OnClick", function()
                    if exp then
                        InspectChallengeInCatalog(exp.id, "explore")
                    else
                        AC.OpenTab("journey")
                    end
                end)
                bar:Show()
            else
                bar:Hide()
            end
        end

        -- Fun Memory Lines
        local topNem = nc and nc.nemeses and nc.nemeses[1] or nil
        local topComp = nc and nc.companions and nc.companions[1] or nil
        if topNem then
            local rev = topNem.avenged and ("已反杀" .. tostring(topNem.kills or 0)) or "未复仇"
            self.memLine1:SetText(string.format("◆ 宿敌：%s（亡%d · %s）", topNem.name, topNem.deaths or 0, rev))
        else
            self.memLine1:SetText("◆ 宿敌：尚无阵亡记录，稳健旅人！")
        end
        if topComp then
            self.memLine2:SetText(string.format("★ 战友：%s（同行 %s）", topComp.name, AC.FormatDuration(topComp.seconds or 0)))
        else
            self.memLine2:SetText("★ 战友：组队冒险后自动记录")
        end

        -- Highlights & Notes Timeline
        local db = select(1, AC.Analytics.GetCharacterDB(selectedCharKey))
        local allMs = (db and db.milestones) or {}
        self.tlHint:SetText(string.format("共 %d 条记录", #allMs))
        ClearPool(self.tlPool)
        local ty = 0
        local idx = 0
        for i = #allMs, math.max(1, #allMs - 39), -1 do
            idx = idx + 1
            local m = allMs[i]
            local row = self.tlPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.tlScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(324, 38)
                C.ApplyBox(row, { 0.10, 0.088, 0.075, 0.85 }, { 0.28, 0.23, 0.16, 0.55 }, 1)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(18, 18)
                row.icon:SetPoint("LEFT", 8, 0)
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.title:SetPoint("TOPLEFT", 32, -5)
                row.title:SetWidth(284)
                row.title:SetJustifyH("LEFT")
                row.title:SetWordWrap(false)
                row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.meta:SetPoint("TOPLEFT", 32, -21)
                row.meta:SetWidth(284)
                row.meta:SetJustifyH("LEFT")
                row.meta:SetWordWrap(false)
                row.meta:SetTextColor(0.58, 0.52, 0.44)
                self.tlPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ty)
            row.icon:SetTexture(MILESTONE_ICONS[m.type] or MILESTONE_ICONS.achievement)
            local isNote = (m.type == "custom_note")
            row.title:SetText((isNote and "★ " or "") .. (m.title or ""))
            if isNote then
                row.title:SetTextColor(0.97, 0.86, 0.52)
            else
                row.title:SetTextColor(0.92, 0.88, 0.78)
            end
            row.meta:SetText(string.format("Lv.%d · %s · %s", m.level or 1, m.zone or "艾泽拉斯", FormatShortDate(m.occurredAt or m.recordedAt)))
            row:Show()
            ty = ty + 42
        end
        if idx == 0 then
            local emptyRow = self.tlPool[1]
            if not emptyRow then
                emptyRow = CreateFrame("Frame", nil, self.tlScroll.content)
                emptyRow:SetSize(324, 36)
                emptyRow.title = emptyRow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                emptyRow.title:SetPoint("LEFT", 8, 0)
                emptyRow.title:SetTextColor(0.62, 0.58, 0.50)
                self.tlPool[1] = emptyRow
            end
            emptyRow:ClearAllPoints()
            emptyRow:SetPoint("TOPLEFT", 0, 0)
            emptyRow.title:SetText("点击上方「+ 记随笔」写下你的第一条艾泽拉斯日记吧！")
            emptyRow:Show()
            ty = 40
        end
        self.tlScroll:SetContentHeight(math.max(10, ty))
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 2: 足迹与航旅 (Leveling Curve + Zone Footprints + Flight Routes)
-- ----------------------------------------------------------------------------
local function BuildJourneyView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- Top Card (h = 194): Leveling Time Curve OR Detailed Level Log Toggle
    local topCard = C.CreateCard(v, CONTENT_W, 194)
    topCard:SetPoint("TOPLEFT", 0, 0)
    _, v.topHint = AddCardHeader(topCard, "升级编年史（每级耗时）", "")

    v.btnChartMode = C.CreatePillButton(topCard, "耗时柱图", 74, 22, function()
        journeyTopMode = "chart"
        v:Refresh()
    end)
    v.btnChartMode:SetPoint("TOPRIGHT", -94, -7)

    v.btnRowsMode = C.CreatePillButton(topCard, "升级明细", 74, 22, function()
        journeyTopMode = "rows"
        v:Refresh()
    end)
    v.btnRowsMode:SetPoint("TOPRIGHT", -12, -7)

    v.lvChart = C.CreateVerticalBarChart(topCard, CONTENT_W - 24, 150)
    v.lvChart:SetPoint("TOPLEFT", 12, -34)

    v.lvScroll = C.CreateScrollArea(topCard, CONTENT_W - 20, 150)
    v.lvScroll:SetPoint("TOPLEFT", 10, -34)
    v.lvPool = {}

    -- Bottom Left (w = 376, h = 286): Visited Zones & Exploration
    local zCard = C.CreateCard(v, 376, 286)
    zCard:SetPoint("TOPLEFT", 0, -202)
    _, v.zHint = AddCardHeader(zCard, "地图停留足迹", "点击直达探索")
    v.zoneScroll = C.CreateScrollArea(zCard, 356, 242)
    v.zoneScroll:SetPoint("TOPLEFT", 10, -34)
    v.zonePool = {}

    -- Bottom Right (w = 298, h = 286): Flight Master Log
    local flCard = C.CreateCard(v, 298, 286, C.COLORS.borderGold)
    flCard:SetPoint("TOPLEFT", 384, -202)
    _, v.flHint = AddCardHeader(flCard, "鸟点航旅档案", "", C.COLORS.textBlue)

    v.flSummary = flCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.flSummary:SetPoint("TOPLEFT", 12, -34)
    v.flSummary:SetWidth(274)
    v.flSummary:SetJustifyH("LEFT")
    v.flSummary:SetTextColor(0.86, 0.82, 0.72)

    v.flScroll = C.CreateScrollArea(flCard, 278, 212)
    v.flScroll:SetPoint("TOPLEFT", 10, -64)
    v.flPool = {}

    function v:Refresh()
        local lj = AC.Analytics.GetLevelJourney(selectedCharKey, 1, 60)
        local zf = AC.Analytics.GetZonesAndFlights(selectedCharKey)

        self.btnChartMode:SetActive(journeyTopMode == "chart")
        self.btnRowsMode:SetActive(journeyTopMode == "rows")
        self.lvChart:SetShown(journeyTopMode == "chart")
        self.lvScroll:SetShown(journeyTopMode == "rows")

        if journeyTopMode == "chart" then
            self.lvChart:SetData(lj.bars, "h", "角色升级后将自动记录每级耗时")
        else
            ClearPool(self.lvPool)
            local ry = 0
            for i = #lj.rows, 1, -1 do
                local item = lj.rows[i]
                local idx = #lj.rows - i + 1
                local row = self.lvPool[idx]
                if not row then
                    row = CreateFrame("Frame", nil, self.lvScroll.content)
                    row:SetSize(CONTENT_W - 36, 24)
                    row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.left:SetPoint("LEFT", 6, 0)
                    row.left:SetWidth(450)
                    row.left:SetJustifyH("LEFT")
                    row.left:SetWordWrap(false)
                    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.right:SetPoint("RIGHT", -6, 0)
                    row.right:SetTextColor(0.66, 0.60, 0.50)
                    self.lvPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -ry)
                row.left:SetText(string.format("|cFFF2CC73Lv.%d|r  %s · %s", item.level, item.zone or "", item.triggerSource or ""))
                row.right:SetText("耗时 " .. AC.FormatDuration(item.durationSec))
                row:Show()
                ry = ry + 26
            end
            self.lvScroll:SetContentHeight(math.max(10, ry))
        end

        -- Zones
        ClearPool(self.zonePool)
        local zy = 0
        local zones = zf.zones or {}
        local maxSec = (zones[1] and zones[1].activeSec) or 1
        self.zHint:SetText(string.format("共 %d 图", #zones))
        local accents = { "gold", "teal", "blue" }
        for idx, z in ipairs(zones) do
            local bar = self.zonePool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.zoneScroll.content, 340, false)
                self.zonePool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -zy)

            local exp = AC.Heritage and AC.Heritage.GetExploreByZone(z.zone) or nil
            local expTag = ""
            local tipLines = { "停留时长：" .. AC.FormatDuration(z.activeSec) }
            if exp then
                if exp.completed then
                    expTag = "  |cFFF2CC73[★ 制霸]|r"
                else
                    expTag = string.format("  |cFF7DE0D6[%d/%d]|r", exp.cur, exp.max)
                    if #(exp.missing or {}) > 0 then
                        table.insert(tipLines, "还差：" .. table.concat(exp.missing, "、", 1, math.min(5, #exp.missing)))
                    end
                end
            end

            bar:SetRow(
                string.format("%d. %s%s", idx, z.zone, expTag),
                AC.FormatDuration(z.activeSec),
                z.activeSec / math.max(1, maxSec),
                (exp and exp.completed) and "gold" or accents[((idx - 1) % 3) + 1],
                nil,
                z.zone,
                tipLines
            )
            bar:SetScript("OnClick", function()
                if exp then
                    InspectChallengeInCatalog(exp.id, "explore")
                end
            end)
            bar:Show()
            zy = zy + 33
        end
        self.zoneScroll:SetContentHeight(math.max(10, zy))

        -- Flights
        local fl = zf.flights or { totalFlights = 0, totalSeconds = 0, totalCostCopper = 0, routes = {} }
        self.flHint:SetText(string.format("%d 航次", fl.totalFlights or 0))
        local flCostPart = (fl.totalCostCopper or 0) > 0 and (" · 车费 " .. AC.FormatMoney(fl.totalCostCopper)) or ""
        self.flSummary:SetText("累计空中 " .. AC.FormatDuration(fl.totalSeconds or 0) .. flCostPart)

        ClearPool(self.flPool)
        local fy = 0
        for idx, r in ipairs(fl.routes or {}) do
            local row = self.flPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.flScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(262, 36)
                C.ApplyBox(row, { 0.10, 0.088, 0.076, 0.85 }, { 0.28, 0.23, 0.16, 0.60 }, 1)
                row.top = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.top:SetPoint("TOPLEFT", 8, -5)
                row.top:SetWidth(246)
                row.top:SetJustifyH("LEFT")
                row.top:SetWordWrap(false)
                row.bot = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.bot:SetPoint("TOPLEFT", 8, -20)
                row.bot:SetTextColor(0.62, 0.72, 0.82)
                self.flPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -fy)
            row.top:SetText(r.route)
            row.top:SetTextColor(0.94, 0.88, 0.76)
            local rCost = (r.totalCost or 0) > 0 and (" · " .. AC.FormatMoney(r.totalCost)) or ""
            row.bot:SetText(string.format("%d 次 · 累计 %s%s",
                r.count or 0, AC.FormatShortDuration(r.totalSec or 0), rCost))
            row:Show()
            fy = fy + 40
        end
        if #(fl.routes or {}) == 0 then
            local empty = self.flPool[1]
            if not empty then
                empty = CreateFrame("Frame", nil, self.flScroll.content)
                empty:SetSize(262, 36)
                empty.top = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                empty.top:SetPoint("TOPLEFT", 4, -4)
                empty.top:SetWidth(252)
                empty.top:SetJustifyH("LEFT")
                empty.top:SetTextColor(0.62, 0.58, 0.50)
                self.flPool[1] = empty
            end
            empty:ClearAllPoints()
            empty:SetPoint("TOPLEFT", 0, 0)
            empty.top:SetText("乘坐一次狮鹫或双足飞龙后，\n这里将自动记录你的常飞航线与空中时长。")
            empty:Show()
            fy = 44
        end
        self.flScroll:SetContentHeight(math.max(10, fy))
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 3: 宿敌与战友 (Nemeses, Party Companions, Top Hunted, Recent Deaths)
-- ----------------------------------------------------------------------------
local function BuildNemesisView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- Top Left: Nemesis List
    local nemCard = C.CreateCard(v, 336, 240, C.COLORS.borderGold)
    nemCard:SetPoint("TOPLEFT", 0, 0)
    _, v.nemHint = AddCardHeader(nemCard, "宿敌复仇录", "", C.COLORS.textRed)
    v.nemScroll = C.CreateScrollArea(nemCard, 316, 196)
    v.nemScroll:SetPoint("TOPLEFT", 10, -34)
    v.nemPool = {}

    -- Top Right: Party Companions
    local compCard = C.CreateCard(v, 338, 240)
    compCard:SetPoint("TOPLEFT", 344, 0)
    _, v.compHint = AddCardHeader(compCard, "黄金同行战友", "", C.COLORS.textTeal)
    v.compScroll = C.CreateScrollArea(compCard, 318, 196)
    v.compScroll:SetPoint("TOPLEFT", 10, -34)
    v.compPool = {}

    -- Bottom Left: Most Hunted Mobs
    local huntCard = C.CreateCard(v, 336, 242)
    huntCard:SetPoint("TOPLEFT", 0, -248)
    _, v.huntHint = AddCardHeader(huntCard, "狩猎统计 TOP", "")
    v.huntScroll = C.CreateScrollArea(huntCard, 316, 198)
    v.huntScroll:SetPoint("TOPLEFT", 10, -34)
    v.huntPool = {}

    -- Bottom Right: Recent Deaths
    local deathCard = C.CreateCard(v, 338, 242)
    deathCard:SetPoint("TOPLEFT", 344, -248)
    _, v.deathHint = AddCardHeader(deathCard, "近期阵亡回顾", "")
    v.deathScroll = C.CreateScrollArea(deathCard, 318, 198)
    v.deathScroll:SetPoint("TOPLEFT", 10, -34)
    v.deathPool = {}

    function v:Refresh()
        local nc = AC.Analytics.GetNemesisAndCompanions(selectedCharKey)

        -- Nemeses
        local nemeses = nc.nemeses or {}
        self.nemHint:SetText(string.format("%d 位宿敌", #nemeses))
        ClearPool(self.nemPool)
        local ny = 0
        for idx, n in ipairs(nemeses) do
            local row = self.nemPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.nemScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(300, 36)
                C.ApplyBox(row, { 0.11, 0.088, 0.078, 0.88 }, { 0.34, 0.22, 0.18, 0.65 }, 1)
                row.top = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.top:SetPoint("TOPLEFT", 8, -5)
                row.top:SetWidth(204)
                row.top:SetJustifyH("LEFT")
                row.top:SetWordWrap(false)
                row.status = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.status:SetPoint("TOPRIGHT", -8, -5)
                row.bot = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.bot:SetPoint("TOPLEFT", 8, -20)
                row.bot:SetTextColor(0.64, 0.58, 0.50)
                self.nemPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ny)
            row.top:SetText(string.format("%d. %s", idx, n.name))
            row.top:SetTextColor(0.96, 0.88, 0.78)
            if n.avenged then
                row.status:SetText(string.format("★ 已反杀 %d", n.kills or 0))
                row.status:SetTextColor(0.45, 0.90, 0.62)
            else
                row.status:SetText("◆ 尚未复仇")
                row.status:SetTextColor(0.96, 0.52, 0.44)
            end
            row.bot:SetText(string.format("让你阵亡 %d 次 · 出没于 %s (Lv.%d)", n.deaths or 0, n.lastZone or "未知", n.lastLevel or 1))
            row:Show()
            ny = ny + 40
        end
        if #nemeses == 0 then
            local empty = self.nemPool[1]
            if not empty then
                empty = CreateFrame("Frame", nil, self.nemScroll.content)
                empty:SetSize(300, 32)
                empty.top = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                empty.top:SetPoint("LEFT", 6, 0)
                empty.top:SetTextColor(0.62, 0.58, 0.50)
                self.nemPool[1] = empty
            end
            empty:ClearAllPoints()
            empty:SetPoint("TOPLEFT", 0, 0)
            empty.top:SetText("尚无宿敌记录，保持无伤神话！")
            empty:Show()
            ny = 36
        end
        self.nemScroll:SetContentHeight(math.max(10, ny))

        -- Companions
        local comps = nc.companions or {}
        self.compHint:SetText(string.format("%d 位伙伴", #comps))
        ClearPool(self.compPool)
        local cy = 0
        local maxCompSec = (comps[1] and comps[1].seconds) or 1
        for idx, cp in ipairs(comps) do
            local bar = self.compPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.compScroll.content, 302, false)
                self.compPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -cy)
            local label = (cp.className and cp.className ~= "") and (cp.name .. " · " .. cp.className) or cp.name
            bar:SetRow(string.format("%d. %s", idx, label), AC.FormatDuration(cp.seconds or 0),
                (cp.seconds or 0) / math.max(1, maxCompSec), "teal")
            bar:Show()
            cy = cy + 32
        end
        if #comps == 0 then
            local empty = self.compPool[1]
            if not empty then
                empty = CreateFrame("Frame", nil, self.compScroll.content)
                empty:SetSize(296, 40)
                empty.t = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                empty.t:SetPoint("TOPLEFT", 6, -4)
                empty.t:SetWidth(284)
                empty.t:SetJustifyH("LEFT")
                empty.t:SetTextColor(0.62, 0.58, 0.50)
                self.compPool[1] = empty
            end
            empty:ClearAllPoints()
            empty:SetPoint("TOPLEFT", 0, 0)
            if empty.t then empty.t:SetText("与好友组队下本或做任务后，这里会自动累计同行时长。") end
            empty:Show()
            cy = 44
        end
        self.compScroll:SetContentHeight(math.max(10, cy))

        -- Top Hunted
        local hunted = nc.hunted or {}
        self.huntHint:SetText(string.format("%d 种目标", #hunted))
        ClearPool(self.huntPool)
        local hy = 0
        local maxKills = (hunted[1] and hunted[1].kills) or 1
        for idx = 1, math.min(20, #hunted) do
            local h = hunted[idx]
            local bar = self.huntPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.huntScroll.content, 300, false)
                self.huntPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -hy)
            bar:SetRow(string.format("%d. %s", idx, h.name), string.format("%d 次", h.kills or 0),
                (h.kills or 0) / math.max(1, maxKills), "gold")
            bar:Show()
            hy = hy + 31
        end
        self.huntScroll:SetContentHeight(math.max(10, hy))

        -- Recent Deaths
        local deaths = nc.recentDeaths or {}
        self.deathHint:SetText(string.format("近 %d 次", #deaths))
        ClearPool(self.deathPool)
        local dy = 0
        for idx, d in ipairs(deaths) do
            local row = self.deathPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.deathScroll.content)
                row:SetSize(302, 26)
                row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.left:SetPoint("LEFT", 4, 0)
                row.left:SetWidth(216)
                row.left:SetJustifyH("LEFT")
                row.left:SetWordWrap(false)
                row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.right:SetPoint("RIGHT", -4, 0)
                row.right:SetTextColor(0.56, 0.51, 0.44)
                self.deathPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -dy)
            row.left:SetText(string.format("|cFFF87171Lv.%d|r %s · %s",
                d.level or 1, d.killerName or "未知敌人", d.zone or ""))
            row.right:SetText(FormatShortDate(d.diedAt or d.recordedAt))
            row:Show()
            dy = dy + 28
        end
        self.deathScroll:SetContentHeight(math.max(10, dy))
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 4: 财富账本 (Gold KPIs + Category Breakdown + Biggest Expenses)
-- ----------------------------------------------------------------------------
local function BuildGoldView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    v.kpis = {
        bal = C.CreateKPICard(v, 164, 66, "当前余额", C.COLORS.textGold, C.COLORS.borderGold),
        inc = C.CreateKPICard(v, 164, 66, "累计收入", C.COLORS.textTeal),
        exp = C.CreateKPICard(v, 164, 66, "累计支出", C.COLORS.textRed),
        net = C.CreateKPICard(v, 164, 66, "旅途净收支", C.COLORS.textGreen),
    }
    v.kpis.bal:SetPoint("TOPLEFT", 0, 0)
    v.kpis.inc:SetPoint("TOPLEFT", 172, 0)
    v.kpis.exp:SetPoint("TOPLEFT", 344, 0)
    v.kpis.net:SetPoint("TOPLEFT", 516, 0)

    -- Left: Category Breakdown
    local catCard = C.CreateCard(v, 356, 414)
    catCard:SetPoint("TOPLEFT", 0, -76)
    _, v.catHint = AddCardHeader(catCard, "收支来源分类", "")
    v.catScroll = C.CreateScrollArea(catCard, 336, 368)
    v.catScroll:SetPoint("TOPLEFT", 10, -34)
    v.catPool = {}

    -- Right Top: Balance by Level Chart
    local balCard = C.CreateCard(v, 318, 196)
    balCard:SetPoint("TOPLEFT", 364, -76)
    AddCardHeader(balCard, "各等级资产走势 (G)", "")
    v.balChart = C.CreateVerticalBarChart(balCard, 296, 152)
    v.balChart:SetPoint("TOPLEFT", 10, -34)

    -- Right Bottom: Biggest Expenses
    local expCard = C.CreateCard(v, 318, 210)
    expCard:SetPoint("TOPLEFT", 364, -280)
    AddCardHeader(expCard, "单笔大额开销 TOP 8", "")
    v.expScroll = C.CreateScrollArea(expCard, 298, 166)
    v.expScroll:SetPoint("TOPLEFT", 10, -34)
    v.expPool = {}

    function v:Refresh()
        local ga = AC.Analytics.GetGoldAnalytics(selectedCharKey)
        self.kpis.bal:SetData(AC.FormatMoney(ga.currentCopper), ga.richestDay and ("最富日 " .. ga.richestDay) or "稳步积累中")
        self.kpis.inc:SetData("+" .. AC.FormatMoney(ga.totalIn), "任务/拾取/售卖等")
        self.kpis.exp:SetData("-" .. AC.FormatMoney(ga.totalOut), "修理/训练/飞行等")
        self.kpis.net:SetData(AC.FormatSignedMoney(ga.netCopper), (ga.netCopper or 0) >= 0 and "收支盈余" or "重金投入")

        ClearPool(self.catPool)
        local gy = 0
        local maxAmt = 1
        for _, c in ipairs(ga.categories or {}) do
            maxAmt = math.max(maxAmt, c.income or 0, c.expense or 0)
        end
        self.catHint:SetText(string.format("%d 个分类", #(ga.categories or {})))
        for idx, c in ipairs(ga.categories or {}) do
            local bar = self.catPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.catScroll.content, 320, false)
                self.catPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -gy)
            local net = (c.income or 0) - (c.expense or 0)
            bar:SetRow(c.label or c.category or "其他", AC.FormatSignedMoney(net),
                math.max(c.income or 0, c.expense or 0) / maxAmt, net >= 0 and "teal" or "red",
                nil, c.label,
                { "收入：+" .. AC.FormatMoney(c.income or 0), "支出：-" .. AC.FormatMoney(c.expense or 0) })
            bar:Show()
            gy = gy + 33
        end
        self.catScroll:SetContentHeight(math.max(10, gy))

        self.balChart:SetData(ga.levelBars or {}, "g", "冒险途中自动记录资产快照")

        ClearPool(self.expPool)
        local ey = 0
        for idx, e in ipairs(ga.biggestExpenses or {}) do
            local row = self.expPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.expScroll.content)
                row:SetSize(282, 24)
                row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.left:SetPoint("LEFT", 4, 0)
                row.left:SetWidth(196)
                row.left:SetJustifyH("LEFT")
                row.left:SetWordWrap(false)
                row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.right:SetPoint("RIGHT", -4, 0)
                row.right:SetTextColor(0.96, 0.50, 0.44)
                self.expPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ey)
            row.left:SetText(string.format("Lv.%d %s · %s", e.level or 1, e.label or "支出", e.zone or ""))
            row.right:SetText("-" .. AC.FormatMoney(e.amount or 0))
            row:Show()
            ey = ey + 26
        end
        self.expScroll:SetContentHeight(math.max(10, ey))
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 6: 战网家族 (Auto-Shown Only When >= 2 Characters Exist)
-- ----------------------------------------------------------------------------
local function BuildFamilyView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local famCard = C.CreateCard(v, 274, 490)
    famCard:SetPoint("TOPLEFT", 0, 0)
    AddCardHeader(famCard, "家族角色档案", "点击切换")
    v.famScroll = C.CreateScrollArea(famCard, 254, 446)
    v.famScroll:SetPoint("TOPLEFT", 10, -34)
    v.famPool = {}

    local ulCard = C.CreateCard(v, 400, 490, C.COLORS.borderGold)
    ulCard:SetPoint("TOPLEFT", 282, 0)
    AddCardHeader(ulCard, "家族传承达成记录", "", C.COLORS.textGold)
    v.ulScroll = C.CreateScrollArea(ulCard, 380, 446)
    v.ulScroll:SetPoint("TOPLEFT", 10, -34)
    v.ulPool = {}

    function v:Refresh()
        local data = AC.Analytics.GetAccountLegacyProgress("all")
        ClearPool(self.famPool)
        local fy = 0
        for idx, fc in ipairs(data.familyContributions or {}) do
            local row = self.famPool[idx]
            if not row then
                row = CreateFrame("Button", nil, self.famScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(240, 56)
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
                row.items:SetPoint("TOPLEFT", 10, -39)
                row.items:SetWidth(220)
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
            row.cnt:SetText(string.format("%d 项传承", fc.count))
            row.meta:SetText(string.format("Lv.%d %s · %.1fh", fc.level, fc.className, (fc.playedSec or 0) / 3600))
            row.items:SetText(#(fc.items or {}) > 0 and table.concat(fc.items, "、", 1, math.min(4, #fc.items)) or "旅途启程中")
            row:SetScript("OnClick", function()
                selectedCharKey = fc.guid
                AC.RefreshUI()
            end)
            row:Show()
            fy = fy + 62
        end
        self.famScroll:SetContentHeight(math.max(10, fy))

        ClearPool(self.ulPool)
        local uy = 0
        for idx, u in ipairs(data.unlockHistory or {}) do
            local row = self.ulPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.ulScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(364, 36)
                C.ApplyBox(row, { 0.10, 0.088, 0.076, 0.85 }, { 0.28, 0.23, 0.16, 0.60 }, 1)
                row.top = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.top:SetPoint("TOPLEFT", 8, -5)
                row.top:SetWidth(250)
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
            row.top:SetText("|cFFF2CC73★|r " .. u.name)
            row.time:SetText(FormatShortDate(u.unlockedAt))
            local loc = (u.subzone and u.subzone ~= "") and (u.zone .. " · " .. u.subzone) or (u.zone or "")
            row.bot:SetText(string.format("%s (Lv.%d) · %s", u.charName, u.level or 1, loc))
            row:Show()
            uy = uy + 40
        end
        self.ulScroll:SetContentHeight(math.max(10, uy))
    end

    return v
end

-- ============================================================================
-- 4. Character Switcher Dropdown & Shell Frame
-- ============================================================================

local function ToggleCharacterDropdown(anchorBtn)
    local chars = AC.Analytics.ListCharacters()
    if #chars < 2 then return end
    local C = GetC()
    if not charDropdown then
        local dd = CreateFrame("Frame", nil, AC.uiFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
        dd:SetFrameStrata("DIALOG")
        dd:SetWidth(180)
        C.ApplyBox(dd, { 0.06, 0.052, 0.045, 0.98 }, C.COLORS.borderGold, 1)
        dd.pool = {}
        charDropdown = dd
    end
    if charDropdown:IsShown() then
        charDropdown:Hide()
        return
    end

    ClearPool(charDropdown.pool)
    local y = 6
    for idx, ch in ipairs(chars) do
        local btn = charDropdown.pool[idx]
        if not btn then
            btn = CreateFrame("Button", nil, charDropdown)
            btn:SetSize(168, 34)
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
        btn.sub:SetText(string.format("Lv.%d %s", ch.level, ch.className))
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

local PRIMARY_NAV_KEYS = { "overview", "journey", "nemesis", "gold", "catalog", "family" }

local function CreateMainPanel()
    if AC.uiFrame then
        return AC.uiFrame
    end
    local C = GetC()

    local f = CreateFrame("Frame", "ForeverTaleMainFrame", UIParent,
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

    -- Left Sidebar (192px)
    local sidebar = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    sidebar:SetPoint("TOPLEFT", 2, -2)
    sidebar:SetPoint("BOTTOMLEFT", 2, 2)
    sidebar:SetWidth(SIDEBAR_W)
    C.ApplyBox(sidebar, C.COLORS.sidebarBg, { 0.30, 0.24, 0.16, 0.70 }, 1)

    local brandIcon = sidebar:CreateTexture(nil, "ARTWORK")
    brandIcon:SetSize(18, 18)
    brandIcon:SetPoint("TOPLEFT", 12, -14)
    brandIcon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
    brandIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local brand = sidebar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    brand:SetPoint("LEFT", brandIcon, "RIGHT", 6, 0)
    brand:SetText("无限物语")
    brand:SetTextColor(0.96, 0.80, 0.42)

    f.rankSubText = sidebar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.rankSubText:SetPoint("TOPLEFT", 14, -37)
    f.rankSubText:SetWidth(SIDEBAR_W - 24)
    f.rankSubText:SetJustifyH("LEFT")
    f.rankSubText:SetWordWrap(false)
    f.rankSubText:SetTextColor(0.58, 0.52, 0.44)

    -- Character Box
    local charBtn = CreateFrame("Button", nil, sidebar, BackdropTemplateMixin and "BackdropTemplate" or nil)
    charBtn:SetSize(SIDEBAR_W - 22, 54)
    charBtn:SetPoint("TOPLEFT", 11, -56)
    C.ApplyBox(charBtn, { 0.10, 0.086, 0.070, 0.96 }, { 0.46, 0.36, 0.20, 0.85 }, 1)

    f.charNameText = charBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.charNameText:SetPoint("TOPLEFT", 10, -9)
    f.charNameText:SetWidth(134)
    f.charNameText:SetJustifyH("LEFT")
    f.charNameText:SetWordWrap(false)

    f.charArrow = charBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.charArrow:SetPoint("TOPRIGHT", -10, -10)
    f.charArrow:SetText("v")
    f.charArrow:SetTextColor(0.92, 0.76, 0.38)

    f.charMetaText = charBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.charMetaText:SetPoint("TOPLEFT", 10, -31)
    f.charMetaText:SetWidth(150)
    f.charMetaText:SetJustifyH("LEFT")
    f.charMetaText:SetWordWrap(false)
    f.charMetaText:SetTextColor(0.76, 0.66, 0.52)

    charBtn:SetScript("OnClick", function(s) ToggleCharacterDropdown(s) end)

    -- Primary Navigation (6 clean travel journal chapters; 战网家族 auto-hides when < 2 chars)
    local navDefs = {
        { key = "overview", label = "行纪总览",   icon = "Interface\\Icons\\INV_Misc_Book_09" },
        { key = "journey",  label = "足迹与航旅", icon = "Interface\\Icons\\INV_Misc_Map_01" },
        { key = "nemesis",  label = "宿敌与战友", icon = "Interface\\Icons\\INV_Sword_04" },
        { key = "gold",     label = "财富账本",   icon = "Interface\\Icons\\INV_Misc_Coin_02" },
        { key = "catalog",  label = "传承档案",   icon = "Interface\\Icons\\Achievement_General" },
        { key = "family",   label = "战网家族",   icon = "Interface\\Icons\\INV_Banner_03" },
    }
    for i, nd in ipairs(navDefs) do
        local nb = CreateFrame("Button", nil, sidebar, BackdropTemplateMixin and "BackdropTemplate" or nil)
        nb:SetSize(SIDEBAR_W - 20, 34)
        nb:SetPoint("TOPLEFT", 10, -122 - (i - 1) * 40)
        C.ApplyBox(nb, { 0.08, 0.07, 0.06, 0.0 }, { 0.30, 0.24, 0.16, 0.0 }, 1)

        nb.bar = nb:CreateTexture(nil, "OVERLAY")
        nb.bar:SetPoint("LEFT", 0, 0)
        nb.bar:SetSize(3, 22)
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

    -- Bottom Sidebar: Travel Postcard + Quick Note + Settings
    local posterBtn = C.CreatePillButton(sidebar, "★ 旅行手账", SIDEBAR_W - 22, 34, function()
        if AC.ShowPoster then
            AC.ShowPoster(selectedCharKey)
        end
    end, true)
    posterBtn:SetPoint("BOTTOMLEFT", 11, 52)

    local noteBtn = C.CreatePillButton(sidebar, "记随笔", 81, 26, function()
        ShowNoteDialog()
    end)
    noteBtn:SetPoint("BOTTOMLEFT", 11, 18)

    local cfgBtn = C.CreatePillButton(sidebar, "设置", 81, 26, function()
        if AC.OpenSettings then AC.OpenSettings() end
    end)
    cfgBtn:SetPoint("LEFT", noteBtn, "RIGHT", 8, 0)

    -- Top Headline Strip (Travel Summary + ? Guide + × Close)
    local topStrip = C.CreateCard(f, CONTENT_W - 64, 44, C.COLORS.borderGold)
    topStrip:SetPoint("TOPLEFT", CONTENT_X, -12)

    f.statPlayed = topStrip:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.statPlayed:SetPoint("LEFT", 16, 0)
    f.statPlayed:SetTextColor(0.96, 0.80, 0.42)

    f.statFootprint = topStrip:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.statFootprint:SetPoint("CENTER", 0, 0)
    f.statFootprint:SetTextColor(0.48, 0.88, 0.84)

    local legacyStatBtn = CreateFrame("Button", nil, topStrip)
    legacyStatBtn:SetSize(164, 32)
    legacyStatBtn:SetPoint("RIGHT", -12, 0)
    f.statLegacy = legacyStatBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.statLegacy:SetPoint("RIGHT", 0, 0)
    f.statLegacy:SetTextColor(0.44, 0.89, 0.60)
    legacyStatBtn:SetScript("OnClick", function()
        AC.OpenTab("catalog")
    end)

    local helpBtn = C.CreatePillButton(f, "?", 26, 26, function()
        ShowOnboarding(1)
    end)
    helpBtn:SetPoint("TOPRIGHT", -44, -21)

    local closeBtn = C.CreatePillButton(f, "×", 26, 26, function()
        f:Hide()
    end)
    closeBtn:SetPoint("TOPRIGHT", -12, -21)

    -- Content Host (below top strip)
    local contentHost = CreateFrame("Frame", nil, f)
    contentHost:SetPoint("TOPLEFT", CONTENT_X, -66)
    contentHost:SetSize(CONTENT_W, 492)

    views.overview = BuildOverviewView(contentHost)
    views.journey  = BuildJourneyView(contentHost)
    views.nemesis  = BuildNemesisView(contentHost)
    views.gold     = BuildGoldView(contentHost)
    views.catalog  = BuildCatalogView(contentHost)
    views.family   = BuildFamilyView(contentHost)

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

local function UpdateShellVisuals()
    if not AC.uiFrame then return end
    local chars = AC.Analytics.ListCharacters()
    local hasAlts = #chars >= 2
    AC.uiFrame.charArrow:SetShown(hasAlts)
    if navButtons.family then
        navButtons.family:SetShown(hasAlts)
    end
    if not hasAlts and activeTab == "family" then
        activeTab = "overview"
    end

    local ov = AC.Analytics.GetOverview(selectedCharKey)
    if ov and ov.meta then
        local cr, cg, cb = AC.GetClassColorRGB(ov.meta.classToken)
        AC.uiFrame.charNameText:SetText(ov.meta.name or "艾泽拉斯旅人")
        AC.uiFrame.charNameText:SetTextColor(cr, cg, cb)
        AC.uiFrame.charMetaText:SetText(string.format("Lv.%d %s · %.1fh",
            ov.level or 1, ov.meta.className or "", (ov.totalPlayedSec or 0) / 3600))
        AC.uiFrame.rankSubText:SetText(string.format("ForeverTale · v%s", AC.VERSION))
        AC.uiFrame.statPlayed:SetText(string.format("★ Lv.%d · %.1fh", ov.level or 1, (ov.totalPlayedSec or 0) / 3600))
        AC.uiFrame.statFootprint:SetText(string.format("◎ %d 图 · %d 航次", ov.zonesVisited or 0, ov.totalFlights or 0))
    end

    local leg = AC.Analytics.GetAccountLegacyProgress("all")
    if leg and leg.summary then
        local s = leg.summary
        local legStr = s.total > 0 and string.format("◆ 传承 %d/%d", s.completed, s.total) or string.format("◆ 传承 %d", s.completed)
        AC.uiFrame.statLegacy:SetText(legStr)
    end

    for _, key in ipairs(PRIMARY_NAV_KEYS) do
        local nb = navButtons[key]
        if nb then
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
end

function AC.RefreshUI()
    if not AC.uiFrame or not AC.uiFrame:IsShown() then
        return
    end
    if not selectedCharKey then
        selectedCharKey = AC.charKey
    end
    UpdateShellVisuals()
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
    if tabKey == "footprint" or tabKey == "zones" or tabKey == "chronicle" then
        tabKey = "journey"
    elseif tabKey == "heritage" or tabKey == "legacy" or tabKey == "heritage_home" then
        tabKey = "catalog"
    elseif tabKey == "notes" or tabKey == "more" then
        tabKey = "overview"
    end
    if not views[tabKey] and tabKey ~= "overview" and tabKey ~= "journey" and tabKey ~= "nemesis"
        and tabKey ~= "gold" and tabKey ~= "catalog" and tabKey ~= "family" then
        tabKey = "overview"
    end
    activeTab = tabKey
    local f = CreateMainPanel()
    if not selectedCharKey then
        selectedCharKey = AC.charKey
    end
    f:Show()
    AC.RefreshUI()
    if not AC.GetSetting("onboardingDone") then
        ShowOnboarding(1)
    end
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
        if not AC.GetSetting("onboardingDone") then
            ShowOnboarding(1)
        end
    end
end
