-- ForeverTale (无限物语): Personal Travel Journal & Analytics Companion UI (v0.8.0)
-- Travel-journal-first layout (900x570):
--   * Default Landing: 总览 (Archetype + 4 KPIs + Top Zones + Highlights/Notes Timeline)
--   * Primary Tabs: 总览 / 足迹与航旅 / 宿敌与战友 / 财富账本 / 兵器谱 / 传承档案 / 战网家族 (>=2 alts)
--   * Bottom Actions: ★ 旅行手账 (Poster) / 记随笔 / 设置
-- Zero developer jargon, zero taint, zero unsupported glyphs.

local _, AC = ...
local L = AC.L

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
local armorySubTab = "codex"   -- "codex" | "lifetime" | "history" | "collections"
local armoryCatFilter = "weapon" -- "weapon" | "armor" | "all"
local selectedArmoryCatId = nil
local profileSubTab = "rep"    -- "rep" | "prof" | "pvp"
local profileRepFilter = "all" -- "all" | "exalted" | "high"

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
        title:SetText(L["记一句随笔"])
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
                AC.Print(L["已保存随笔：|cFFFFE8A3"] .. text .. "|r")
                if AC.RefreshUI then AC.RefreshUI() end
            end
            eb:SetText("")
            d:Hide()
        end

        eb:SetScript("OnEnterPressed", Submit)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)

        local saveBtn = C.CreatePillButton(d, L["保存"], 96, 28, Submit, true)
        saveBtn:SetPoint("BOTTOMRIGHT", -16, 14)
        local cancelBtn = C.CreatePillButton(d, L["取消"], 74, 28, function() d:Hide() end)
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
        title:SetText(L["导出无限物语旅行日志（Ctrl+C / Cmd+C 复制）"])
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

        local closeBtn = C.CreatePillButton(d, L["关闭"], 86, 26, function() d:Hide() end)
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
        tag:SetText(L["欢迎来到无限物语 · 旅行日志导览"])
        tag:SetTextColor(0.50, 0.88, 0.82)
        box.tag = tag

        box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        box.title:SetPoint("TOPLEFT", 18, -36)
        box.title:SetTextColor(0.96, 0.82, 0.44)

        box.body = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        box.body:SetPoint("TOPLEFT", 18, -68)
        box.body:SetWidth(404)
        box.body:SetJustifyH("LEFT")
        box.body:SetSpacing(4)
        box.body:SetTextColor(0.90, 0.86, 0.78)

        local skipBtn = C.CreatePillButton(box, L["跳过"], 76, 28, function()
            AC.SetSetting("onboardingDone", true)
            ov:Hide()
        end)
        skipBtn:SetPoint("BOTTOMLEFT", 18, 16)
        box.skipBtn = skipBtn

        box.nextBtn = C.CreatePillButton(box, L["下一步"], 112, 28, function()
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
    if onboardingOverlay.box.tag then
        onboardingOverlay.box.tag:SetText(L["欢迎来到无限物语 · 旅行日志导览"])
    end
    if onboardingOverlay.box.skipBtn and onboardingOverlay.box.skipBtn.label then
        onboardingOverlay.box.skipBtn.label:SetText(L["跳过"])
    end
    onboardingOverlay.box.title:SetText(L[st.title])
    onboardingOverlay.box.body:SetText(L[st.body])
    onboardingOverlay.box.nextBtn.label:SetText(onboardingIndex >= #onboardingSteps and L["开始使用"] or L["下一步"])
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
    v.nudgeAction:SetText(L["查看详情 >"])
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
        { key = "nearby",  label = L["适合现在"] },
        { key = "sprint",  label = L["快完成"] },
        { key = "explore", label = L["探索"] },
        { key = "all",     label = L["全部"] },
        { key = "done",    label = L["已完成"] },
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
    ph:SetText(L["搜索传承名或地名..."])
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

    local rescanBtn = C.CreatePillButton(v, L["刷新"], 58, 24, function()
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

    v.pinBtn = C.CreatePillButton(detCard, L["★ 钉选到屏幕"], 282, 30, function()
        if selectedChallengeId and AC.Heritage then
            AC.Heritage.SetPinnedChallenge(selectedChallengeId)
            v:Refresh()
        end
    end, true)
    v.pinBtn:SetPoint("TOPLEFT", 14, -128)

    local critHdr = detCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    critHdr:SetPoint("TOPLEFT", 14, -168)
    critHdr:SetText(L["还差哪些子项"])
    critHdr:SetTextColor(0.90, 0.78, 0.50)

    v.critScroll = C.CreateScrollArea(detCard, 286, 214)
    v.critScroll:SetPoint("TOPLEFT", 12, -190)
    v.critPool = {}

    function v:RefreshDetail(ch)
        if not ch then
            self.detIcon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
            self.detTitle:SetText(L["选择一项传承"])
            self.detCat:SetText("")
            self.detDesc:SetText(L["点击左侧任意一项，查看还缺哪些地点或条件。"])
            self.detBar:Hide()
            self.pinBtn:Hide()
            ClearPool(self.critPool)
            return
        end

        self.detIcon:SetTexture(ch.icon or "Interface\\Icons\\Achievement_General")
        self.detTitle:SetText(ch.name)
        local statusTxt = ch.completed and (L["已完成"] .. (ch.earnedDate ~= "" and (" · " .. ch.earnedDate) or "")) or L["进行中"]
        self.detCat:SetText(ch.catName .. " · " .. statusTxt)
        self.detDesc:SetText((ch.desc and ch.desc ~= "") and ch.desc or "")

        self.detBar:SetRow(
            ch.completed and L["已完成"] or L["当前进度"],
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
                self.pinBtn.label:SetText(L["★ 已钉选到屏幕（点击取消）"])
            else
                self.pinBtn.label:SetText(L["★ 钉选到屏幕"])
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
                text = ch.completed and L["全部条件均已完成"] or string.format(L["当前进度：%d / %d"], ch.cur, ch.max),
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
                row.txt:SetText(L["|cFF6EE39B[已完成]|r "] .. it.text)
                row.txt:SetTextColor(0.60, 0.70, 0.60)
            else
                row.txt:SetText(L["|cFFF2CC73[还差]|r "] .. it.text)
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
            self.nudgeText:SetText(L["正在加载传承数据，稍候片刻即可查看推荐目标..."])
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
                tag = L["|cFFFFD100[钉]|r "]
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
-- VIEW 1 (DEFAULT HOME): 总览 (Travel Journal Home)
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

    local noteQuickBtn = C.CreatePillButton(heroCard, L["+ 记随笔"], 92, 28, function()
        ShowNoteDialog()
    end, true)
    noteQuickBtn:SetPoint("TOPRIGHT", -108, -20)

    local exportQuickBtn = C.CreatePillButton(heroCard, L["导出日志"], 90, 28, function()
        ShowExportDialog()
    end)
    exportQuickBtn:SetPoint("TOPRIGHT", -12, -20)

    -- 4 Core Travel KPI Cards (y = -76, h = 66)
    v.kpis = {
        played  = C.CreateKPICard(v, 164, 66, L["总冒险时长"], C.COLORS.textGold, C.COLORS.borderGold),
        zones   = C.CreateKPICard(v, 164, 66, L["足迹与航旅"], C.COLORS.textTeal),
        quests  = C.CreateKPICard(v, 164, 66, L["任务与征战"], C.COLORS.textWarm),
        wealth  = C.CreateKPICard(v, 164, 66, L["当前财富"],   C.COLORS.textGreen),
    }
    v.kpis.played:SetPoint("TOPLEFT", 0, -76)
    v.kpis.zones:SetPoint("TOPLEFT", 172, -76)
    v.kpis.quests:SetPoint("TOPLEFT", 344, -76)
    v.kpis.wealth:SetPoint("TOPLEFT", 516, -76)

    -- Bottom Left (w = 314, h = 338): Top Zones + Fun Memory Card
    local zCard = C.CreateCard(v, 314, 240)
    zCard:SetPoint("TOPLEFT", 0, -150)
    _, v.zHint = AddCardHeader(zCard, L["最深足迹 TOP 5"], L["点击查看探索"])
    v.zoneBars = {}
    for i = 1, 5 do
        local bar = C.CreateHorizontalBarRow(zCard, 290, false)
        bar:SetPoint("TOPLEFT", 12, -34 - (i - 1) * 38)
        v.zoneBars[i] = bar
    end

    local memCard = C.CreateCard(v, 314, 90, C.COLORS.borderGold)
    memCard:SetPoint("TOPLEFT", 0, -398)
    AddCardHeader(memCard, L["旅途趣味档案"], "", C.COLORS.textGold)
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
    _, v.tlHint = AddCardHeader(tlCard, L["旅途高光与随笔"], L["按时间倒序"])
    v.tlScroll = C.CreateScrollArea(tlCard, 340, 292)
    v.tlScroll:SetPoint("TOPLEFT", 10, -34)
    v.tlPool = {}

    function v:Refresh()
        local ov = AC.Analytics.GetOverview(selectedCharKey)
        local nc = AC.Analytics.GetNemesisAndCompanions(selectedCharKey)
        if not ov then return end

        self.archTitle:SetText(string.format("%s · %s", ov.meta.name or L["艾泽拉斯旅人"], ov.archetypeTitle or L["艾泽拉斯旅人"]))
        local traitParts = {}
        for i = 1, math.min(3, #(ov.traits or {})) do
            local tr = ov.traits[i]
            if type(tr) == "table" and tr.tag then
                table.insert(traitParts, "◆ " .. tr.tag)
            elseif type(tr) == "string" then
                table.insert(traitParts, "◆ " .. tr)
            end
        end
        self.archTraits:SetText(#traitParts > 0 and table.concat(traitParts, "   ") or L["静默记录你的每一步艾泽拉斯物语"])

        self.kpis.played:SetData(string.format("%.1f h", (ov.totalPlayedSec or 0) / 3600),
            string.format(L["Lv.%d · 本级 %s"], ov.level or 1, AC.FormatShortDuration(ov.levelPlayedSec or 0)))
        self.kpis.zones:SetData(string.format(L["%d 张地图"], ov.zonesVisited or 0),
            string.format(L["坐鸟 %d 次 · %s"], ov.totalFlights or 0, AC.FormatShortDuration(ov.totalFlightSeconds or 0)))
        self.kpis.quests:SetData(string.format(L["%d 任务"], ov.totalQuests or 0),
            string.format(L["击败 %d · 阵亡 %d"], ov.totalKills or 0, ov.totalDeaths or 0))
        local legSub = (ov.legacyTotal or 0) > 0
            and string.format(L["传承 %d/%d"], ov.legacyCompleted or 0, ov.legacyTotal)
            or string.format(L["传承 %d 项"], ov.legacyCompleted or 0)
        self.kpis.wealth:SetData(AC.FormatMoney(ov.moneyCopper or 0), legSub)

        -- Top 5 Zones
        local zones = ov.topZones or {}
        local maxSec = (zones[1] and zones[1].activeSec) or 1
        local accents = { "gold", "teal", "blue", "teal", "gold" }
        self.zHint:SetText(string.format(L["共踏足 %d 图"], ov.zonesVisited or 0))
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
                    { L["停留时长："] .. AC.FormatDuration(z.activeSec), string.format(L["任务 %d · 阵亡 %d"], z.quests or 0, z.deaths or 0) }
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
            local rev = topNem.avenged and (L["已反杀"] .. tostring(topNem.kills or 0)) or L["未复仇"]
            self.memLine1:SetText(string.format(L["◆ 宿敌：%s（亡%d · %s）"], topNem.name, topNem.deaths or 0, rev))
        else
            self.memLine1:SetText(L["◆ 宿敌：尚无阵亡记录，稳健旅人！"])
        end
        if topComp then
            self.memLine2:SetText(string.format(L["★ 战友：%s（同行 %s）"], topComp.name, AC.FormatDuration(topComp.seconds or 0)))
        else
            self.memLine2:SetText(L["★ 战友：组队冒险后自动记录"])
        end

        -- Highlights & Notes Timeline
        local db = select(1, AC.Analytics.GetCharacterDB(selectedCharKey))
        local allMs = (db and db.milestones) or {}
        self.tlHint:SetText(string.format(L["共 %d 条记录"], #allMs))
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
            row.meta:SetText(string.format("Lv.%d · %s · %s", m.level or 1, m.zone or L["艾泽拉斯"], FormatShortDate(m.occurredAt or m.recordedAt)))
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
            emptyRow.title:SetText(L["点击上方「+ 记随笔」写下你的第一条艾泽拉斯日记吧！"])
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
    _, v.topHint = AddCardHeader(topCard, L["升级编年史（每级耗时）"], "")

    v.btnChartMode = C.CreatePillButton(topCard, L["耗时柱图"], 74, 22, function()
        journeyTopMode = "chart"
        v:Refresh()
    end)
    v.btnChartMode:SetPoint("TOPRIGHT", -94, -7)

    v.btnRowsMode = C.CreatePillButton(topCard, L["升级明细"], 74, 22, function()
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
    _, v.zHint = AddCardHeader(zCard, L["地图停留足迹"], L["点击直达探索"])
    v.zoneScroll = C.CreateScrollArea(zCard, 356, 242)
    v.zoneScroll:SetPoint("TOPLEFT", 10, -34)
    v.zonePool = {}

    -- Bottom Right (w = 298, h = 286): Flight Master Log
    local flCard = C.CreateCard(v, 298, 286, C.COLORS.borderGold)
    flCard:SetPoint("TOPLEFT", 384, -202)
    _, v.flHint = AddCardHeader(flCard, L["鸟点航旅档案"], "", C.COLORS.textBlue)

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
            self.lvChart:SetData(lj.bars, "h", L["角色升级后将自动记录每级耗时"])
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
                row.right:SetText(L["耗时 "] .. AC.FormatDuration(item.durationSec))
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
        self.zHint:SetText(string.format(L["共 %d 图"], #zones))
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
            local tipLines = { L["停留时长："] .. AC.FormatDuration(z.activeSec) }
            if exp then
                if exp.completed then
                    expTag = L["  |cFFF2CC73[★ 制霸]|r"]
                else
                    expTag = string.format("  |cFF7DE0D6[%d/%d]|r", exp.cur, exp.max)
                    if #(exp.missing or {}) > 0 then
                        table.insert(tipLines, L["还差："] .. table.concat(exp.missing, "、", 1, math.min(5, #exp.missing)))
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
        self.flHint:SetText(string.format(L["%d 航次"], fl.totalFlights or 0))
        local flCostPart = (fl.totalCostCopper or 0) > 0 and (L[" · 车费 "] .. AC.FormatMoney(fl.totalCostCopper)) or ""
        self.flSummary:SetText(L["累计空中 "] .. AC.FormatDuration(fl.totalSeconds or 0) .. flCostPart)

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
            row.bot:SetText(string.format(L["%d 次 · 累计 %s%s"],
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
            empty.top:SetText(L["乘坐一次狮鹫或双足飞龙后，\n这里将自动记录你的常飞航线与空中时长。"])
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
    _, v.nemHint = AddCardHeader(nemCard, L["宿敌复仇录"], "", C.COLORS.textRed)
    v.nemScroll = C.CreateScrollArea(nemCard, 316, 196)
    v.nemScroll:SetPoint("TOPLEFT", 10, -34)
    v.nemPool = {}

    -- Top Right: Party Companions
    local compCard = C.CreateCard(v, 338, 240)
    compCard:SetPoint("TOPLEFT", 344, 0)
    _, v.compHint = AddCardHeader(compCard, L["黄金同行战友"], "", C.COLORS.textTeal)
    v.compScroll = C.CreateScrollArea(compCard, 318, 196)
    v.compScroll:SetPoint("TOPLEFT", 10, -34)
    v.compPool = {}

    -- Bottom Left: Most Hunted Mobs
    local huntCard = C.CreateCard(v, 336, 242)
    huntCard:SetPoint("TOPLEFT", 0, -248)
    _, v.huntHint = AddCardHeader(huntCard, L["狩猎统计 TOP"], "")
    v.huntScroll = C.CreateScrollArea(huntCard, 316, 198)
    v.huntScroll:SetPoint("TOPLEFT", 10, -34)
    v.huntPool = {}

    -- Bottom Right: Recent Deaths
    local deathCard = C.CreateCard(v, 338, 242)
    deathCard:SetPoint("TOPLEFT", 344, -248)
    _, v.deathHint = AddCardHeader(deathCard, L["近期阵亡回顾"], "")
    v.deathScroll = C.CreateScrollArea(deathCard, 318, 198)
    v.deathScroll:SetPoint("TOPLEFT", 10, -34)
    v.deathPool = {}

    function v:Refresh()
        local nc = AC.Analytics.GetNemesisAndCompanions(selectedCharKey)

        -- Nemeses
        local nemeses = nc.nemeses or {}
        self.nemHint:SetText(string.format(L["%d 位宿敌"], #nemeses))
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
                row.status:SetText(string.format(L["★ 已反杀 %d"], n.kills or 0))
                row.status:SetTextColor(0.45, 0.90, 0.62)
            else
                row.status:SetText(L["◆ 尚未复仇"])
                row.status:SetTextColor(0.96, 0.52, 0.44)
            end
            row.bot:SetText(string.format(L["让你阵亡 %d 次 · 出没于 %s (Lv.%d)"], n.deaths or 0, n.lastZone or L["未知"], n.lastLevel or 1))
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
            empty.top:SetText(L["尚无宿敌记录，保持无伤神话！"])
            empty:Show()
            ny = 36
        end
        self.nemScroll:SetContentHeight(math.max(10, ny))

        -- Companions
        local comps = nc.companions or {}
        self.compHint:SetText(string.format(L["%d 位伙伴"], #comps))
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
            if empty.t then empty.t:SetText(L["与好友组队下本或做任务后，这里会自动累计同行时长。"]) end
            empty:Show()
            cy = 44
        end
        self.compScroll:SetContentHeight(math.max(10, cy))

        -- Top Hunted
        local hunted = nc.hunted or {}
        self.huntHint:SetText(string.format(L["%d 种目标"], #hunted))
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
            bar:SetRow(string.format("%d. %s", idx, h.name), string.format(L["%d 次"], h.kills or 0),
                (h.kills or 0) / math.max(1, maxKills), "gold")
            bar:Show()
            hy = hy + 31
        end
        self.huntScroll:SetContentHeight(math.max(10, hy))

        -- Recent Deaths
        local deaths = nc.recentDeaths or {}
        self.deathHint:SetText(string.format(L["近 %d 次"], #deaths))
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
                d.level or 1, d.killerName or L["未知敌人"], d.zone or ""))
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
        bal = C.CreateKPICard(v, 164, 66, L["当前余额"], C.COLORS.textGold, C.COLORS.borderGold),
        inc = C.CreateKPICard(v, 164, 66, L["累计收入"], C.COLORS.textTeal),
        exp = C.CreateKPICard(v, 164, 66, L["累计支出"], C.COLORS.textRed),
        net = C.CreateKPICard(v, 164, 66, L["旅途净收支"], C.COLORS.textGreen),
    }
    v.kpis.bal:SetPoint("TOPLEFT", 0, 0)
    v.kpis.inc:SetPoint("TOPLEFT", 172, 0)
    v.kpis.exp:SetPoint("TOPLEFT", 344, 0)
    v.kpis.net:SetPoint("TOPLEFT", 516, 0)

    -- Left: Category Breakdown
    local catCard = C.CreateCard(v, 356, 414)
    catCard:SetPoint("TOPLEFT", 0, -76)
    _, v.catHint = AddCardHeader(catCard, L["收支来源分类"], "")
    v.catScroll = C.CreateScrollArea(catCard, 336, 368)
    v.catScroll:SetPoint("TOPLEFT", 10, -34)
    v.catPool = {}

    -- Right Top: Balance by Level Chart
    local balCard = C.CreateCard(v, 318, 196)
    balCard:SetPoint("TOPLEFT", 364, -76)
    AddCardHeader(balCard, L["各等级资产走势 (G)"], "")
    v.balChart = C.CreateVerticalBarChart(balCard, 296, 152)
    v.balChart:SetPoint("TOPLEFT", 10, -34)

    -- Right Bottom: Biggest Expenses
    local expCard = C.CreateCard(v, 318, 210)
    expCard:SetPoint("TOPLEFT", 364, -280)
    AddCardHeader(expCard, L["单笔大额开销 TOP 8"], "")
    v.expScroll = C.CreateScrollArea(expCard, 298, 166)
    v.expScroll:SetPoint("TOPLEFT", 10, -34)
    v.expPool = {}

    function v:Refresh()
        local ga = AC.Analytics.GetGoldAnalytics(selectedCharKey)
        self.kpis.bal:SetData(AC.FormatMoney(ga.currentCopper), ga.richestDay and (L["最富日 "] .. ga.richestDay) or L["稳步积累中"])
        self.kpis.inc:SetData("+" .. AC.FormatMoney(ga.totalIn), L["任务/拾取/售卖等"])
        self.kpis.exp:SetData("-" .. AC.FormatMoney(ga.totalOut), L["修理/训练/飞行等"])
        self.kpis.net:SetData(AC.FormatSignedMoney(ga.netCopper), (ga.netCopper or 0) >= 0 and L["收支盈余"] or L["重金投入"])

        ClearPool(self.catPool)
        local gy = 0
        local maxAmt = 1
        for _, c in ipairs(ga.categories or {}) do
            maxAmt = math.max(maxAmt, c.income or 0, c.expense or 0)
        end
        self.catHint:SetText(string.format(L["%d 个分类"], #(ga.categories or {})))
        for idx, c in ipairs(ga.categories or {}) do
            local bar = self.catPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.catScroll.content, 320, false)
                self.catPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -gy)
            local net = (c.income or 0) - (c.expense or 0)
            bar:SetRow(c.label or c.category or L["其他"], AC.FormatSignedMoney(net),
                math.max(c.income or 0, c.expense or 0) / maxAmt, net >= 0 and "teal" or "red",
                nil, c.label,
                { L["收入：+"] .. AC.FormatMoney(c.income or 0), L["支出：-"] .. AC.FormatMoney(c.expense or 0) })
            bar:Show()
            gy = gy + 33
        end
        self.catScroll:SetContentHeight(math.max(10, gy))

        self.balChart:SetData(ga.levelBars or {}, "g", L["冒险途中自动记录资产快照"])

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
            row.left:SetText(string.format("Lv.%d %s · %s", e.level or 1, e.label or L["支出"], e.zone or ""))
            row.right:SetText("-" .. AC.FormatMoney(e.amount or 0))
            row:Show()
            ey = ey + 26
        end
        self.expScroll:SetContentHeight(math.max(10, ey))
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 5: 兵器谱 (Blizzard Transmog Codex + Equipment Lifetime + Evolution)
-- ----------------------------------------------------------------------------
local function ShowGearTooltip(owner, itemLink, extraLines)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local shownLink = false
    if type(itemLink) == "string" and itemLink ~= "" and GameTooltip.SetHyperlink then
        local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, itemLink)
        shownLink = ok
    end
    if not shownLink and extraLines and #extraLines > 0 then
        GameTooltip:AddLine(extraLines[1], 0.96, 0.84, 0.50)
        for i = 2, #extraLines do
            GameTooltip:AddLine(extraLines[i], 0.80, 0.78, 0.72, true)
        end
    elseif shownLink and extraLines and #extraLines > 0 then
        GameTooltip:AddLine(" ")
        for i = 1, #extraLines do
            GameTooltip:AddLine(extraLines[i], 0.94, 0.80, 0.44, true)
        end
    end
    GameTooltip:Show()
end

local function BuildArmoryView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- Top 4 KPI Cards (h = 64)
    v.kpis = {
        weapon  = C.CreateKPICard(v, 164, 64, L["武器外观收录"], C.COLORS.textGold, C.COLORS.borderGold),
        armor   = C.CreateKPICard(v, 164, 64, L["护甲外观收录"], C.COLORS.textTeal),
        owned   = C.CreateKPICard(v, 164, 64, L["已收录实得装备"], C.COLORS.textWarm),
        bestWep = C.CreateKPICard(v, 164, 64, L["最久陪伴武器"], C.COLORS.textGreen),
    }
    v.kpis.weapon:SetPoint("TOPLEFT", 0, 0)
    v.kpis.armor:SetPoint("TOPLEFT", 172, 0)
    v.kpis.owned:SetPoint("TOPLEFT", 344, 0)
    v.kpis.bestWep:SetPoint("TOPLEFT", 516, 0)

    -- Sub-tab & Filter Row (y = -72, h = 26)
    v.subBtns = {}
    local subDefs = {
        { key = "codex",       label = L["百兵图鉴"],   w = 82 },
        { key = "lifetime",    label = L["传家宝寿命"], w = 90 },
        { key = "history",     label = L["换装进化史"], w = 90 },
        { key = "collections", label = L["坐骑与藏品"], w = 90 },
    }
    local sx = 0
    for _, sd in ipairs(subDefs) do
        local b = C.CreatePillButton(v, sd.label, sd.w, 24, function()
            armorySubTab = sd.key
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", sx, -72)
        v.subBtns[sd.key] = b
        sx = sx + sd.w + 6
    end

    -- Category filter pills (only shown in codex sub-tab)
    v.filterBar = CreateFrame("Frame", nil, v)
    v.filterBar:SetSize(280, 24)
    v.filterBar:SetPoint("TOPRIGHT", 0, -72)
    v.filterBtns = {}
    local fDefs = {
        { key = "weapon", label = L["仅武器"], w = 62 },
        { key = "armor",  label = L["仅护甲"], w = 62 },
        { key = "all",    label = L["全部"],   w = 52 },
    }
    local fx = 34
    for _, fd in ipairs(fDefs) do
        local fb = C.CreatePillButton(v.filterBar, fd.label, fd.w, 24, function()
            armoryCatFilter = fd.key
            selectedArmoryCatId = nil
            v:Refresh()
        end)
        fb:SetPoint("LEFT", fx, 0)
        v.filterBtns[fd.key] = fb
        fx = fx + fd.w + 6
    end
    local refBtn = C.CreatePillButton(v.filterBar, L["刷新"], 52, 24, function()
        if AC.Armory then
            AC.Armory.ScanEquippedSlots(false)
            AC.Armory.ScanTransmogCollection(true)
        end
        v:Refresh()
    end)
    refBtn:SetPoint("RIGHT", 0, 0)

    -- Sub Panel 1: Codex (Left Categories + Right Collected Items)
    local pCodex = CreateFrame("Frame", nil, v)
    pCodex:SetPoint("TOPLEFT", 0, -104)
    pCodex:SetSize(CONTENT_W, 386)

    local catCard = C.CreateCard(pCodex, 294, 386)
    catCard:SetPoint("TOPLEFT", 0, 0)
    _, v.catHint = AddCardHeader(catCard, L["装备分类图鉴"], L["点击查看已收集"])
    v.catScroll = C.CreateScrollArea(catCard, 274, 342)
    v.catScroll:SetPoint("TOPLEFT", 10, -34)
    v.catPool = {}

    local itemCard = C.CreateCard(pCodex, 380, 386, C.COLORS.borderGold)
    itemCard:SetPoint("TOPLEFT", 302, 0)
    v.itemTitle, v.itemHint = AddCardHeader(itemCard, L["已收录外观清单"], L["悬停查看装备属性"], C.COLORS.textGold)
    v.itemScroll = C.CreateScrollArea(itemCard, 360, 342)
    v.itemScroll:SetPoint("TOPLEFT", 10, -34)
    v.itemPool = {}

    -- Sub Panel 2: Lifetime Ranking
    local pLife = CreateFrame("Frame", nil, v)
    pLife:SetPoint("TOPLEFT", 0, -104)
    pLife:SetSize(CONTENT_W, 386)
    local lifeCard = C.CreateCard(pLife, CONTENT_W, 386, C.COLORS.borderGold)
    lifeCard:SetPoint("TOPLEFT", 0, 0)
    _, v.lifeHint = AddCardHeader(lifeCard, L["陪你走过最久的装备（传家宝排行）"], L["自动剔除挂机时间"], C.COLORS.textGold)
    v.lifeScroll = C.CreateScrollArea(lifeCard, CONTENT_W - 20, 342)
    v.lifeScroll:SetPoint("TOPLEFT", 10, -34)
    v.lifePool = {}

    -- Sub Panel 3: Swap Evolution Timeline
    local pHist = CreateFrame("Frame", nil, v)
    pHist:SetPoint("TOPLEFT", 0, -104)
    pHist:SetSize(CONTENT_W, 386)
    local histCard = C.CreateCard(pHist, CONTENT_W, 386)
    histCard:SetPoint("TOPLEFT", 0, 0)
    _, v.histHint = AddCardHeader(histCard, L["1–60 级武器与蓝紫装换装进化史"], L["按时间倒序"])
    v.histScroll = C.CreateScrollArea(histCard, CONTENT_W - 20, 342)
    v.histScroll:SetPoint("TOPLEFT", 10, -34)
    v.histPool = {}

    -- Sub Panel 4: Mounts / Pets / Toys Collections
    local pCol = CreateFrame("Frame", nil, v)
    pCol:SetPoint("TOPLEFT", 0, -104)
    pCol:SetSize(CONTENT_W, 386)

    v.colKpis = {
        mounts = C.CreateKPICard(pCol, 222, 64, L["坐骑收藏"], C.COLORS.textGold, C.COLORS.borderGold),
        pets   = C.CreateKPICard(pCol, 222, 64, L["小宠物收藏"], C.COLORS.textTeal),
        toys   = C.CreateKPICard(pCol, 222, 64, L["玩具箱收藏"], C.COLORS.textBlue),
    }
    v.colKpis.mounts:SetPoint("TOPLEFT", 0, 0)
    v.colKpis.pets:SetPoint("TOPLEFT", 230, 0)
    v.colKpis.toys:SetPoint("TOPLEFT", 460, 0)

    local colCard = C.CreateCard(pCol, CONTENT_W, 314)
    colCard:SetPoint("TOPLEFT", 0, -72)
    _, v.colHint = AddCardHeader(colCard, L["已收藏坐骑 / 宠物 / 玩具清单"], L["跟随战网账号永久保存"])
    v.colScroll = C.CreateScrollArea(colCard, CONTENT_W - 20, 270)
    v.colScroll:SetPoint("TOPLEFT", 10, -34)
    v.colPool = {}

    v.subPanels = { codex = pCodex, lifetime = pLife, history = pHist, collections = pCol }

    function v:RefreshCodexDetail(catObj, data)
        ClearPool(self.itemPool)
        if not catObj then
            self.itemTitle:SetText(L["已收录外观清单"])
            self.itemHint:SetText(L["请先点选左侧分类"])
            self.itemScroll:SetContentHeight(10)
            return
        end
        self.itemTitle:SetText(string.format("%s（%d / %d · %d%%）", catObj.name, catObj.collected, catObj.total, catObj.pct))

        local list = {}
        if data.isLive and AC.Armory then
            list = AC.Armory.GetCategoryCollectedItems(catObj.id) or {}
        end
        -- Fallback to personal gearCatalog matching this equipType if transmog source details are empty
        if #list == 0 then
            for _, rec in ipairs(data.lifetimeList or {}) do
                if rec.equipType == catObj.name or rec.slotName == catObj.name then
                    table.insert(list, {
                        itemId = rec.itemId,
                        name = rec.name,
                        link = rec.link,
                        icon = rec.icon,
                        quality = rec.quality,
                        subText = string.format(L["Lv.%d 入手于 %s"], rec.firstLevel or 1, rec.firstZone or L["艾泽拉斯"]),
                    })
                end
            end
        end

        self.itemHint:SetText(string.format(L["已展示 %d 件 · 悬停看属性"], #list))
        local iy = 0
        for idx, it in ipairs(list) do
            local row = self.itemPool[idx]
            if not row then
                row = CreateFrame("Button", nil, self.itemScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(344, 34)
                C.ApplyBox(row, { 0.10, 0.088, 0.075, 0.88 }, { 0.30, 0.24, 0.16, 0.65 }, 1)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(22, 22)
                row.icon:SetPoint("LEFT", 7, 0)
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.name:SetPoint("TOPLEFT", 35, -5)
                row.name:SetWidth(296)
                row.name:SetJustifyH("LEFT")
                row.name:SetWordWrap(false)
                row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.sub:SetPoint("TOPLEFT", 35, -19)
                row.sub:SetWidth(296)
                row.sub:SetJustifyH("LEFT")
                row.sub:SetWordWrap(false)
                row.sub:SetTextColor(0.58, 0.54, 0.46)
                self.itemPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -iy)
            row.icon:SetTexture(it.icon or "Interface\\Icons\\INV_Sword_04")
            local r, g, b = AC.Armory.GetQualityColor(it.quality)
            row.name:SetText(it.name or L["未知装备"])
            row.name:SetTextColor(r, g, b)
            local subInfo = it.subText
            if not subInfo then
                subInfo = (it.itemLevel and it.itemLevel > 0) and (L["物品等级 "] .. tostring(it.itemLevel)) or L["战网衣柜已解锁"]
            end
            row.sub:SetText(subInfo)
            row:SetScript("OnEnter", function(s)
                s:SetBackdropBorderColor(0.86, 0.68, 0.30, 0.95)
                ShowGearTooltip(s, it.link, { L["★ 无限物语 · 兵器谱已收录"] })
            end)
            row:SetScript("OnLeave", function(s)
                s:SetBackdropBorderColor(0.30, 0.24, 0.16, 0.65)
                if GameTooltip then GameTooltip:Hide() end
            end)
            row:Show()
            iy = iy + 38
        end
        if #list == 0 then
            local empty = self.itemPool[1]
            if not empty then
                empty = CreateFrame("Frame", nil, self.itemScroll.content)
                empty:SetSize(344, 42)
                empty.name = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                empty.name:SetPoint("TOPLEFT", 8, -8)
                empty.name:SetWidth(328)
                empty.name:SetJustifyH("LEFT")
                empty.name:SetTextColor(0.62, 0.58, 0.50)
                self.itemPool[1] = empty
            end
            empty:ClearAllPoints()
            empty:SetPoint("TOPLEFT", 0, 0)
            empty.name:SetText(catObj.collected > 0
                and L["该分类已解锁外观暂未缓存物品明细，稍后点右上角「刷新」即可加载。"]
                or L["该分类尚待解锁第一件外观，冒险途中装备即可自动收录！"])
            if empty.icon then empty.icon:Hide() end
            if empty.sub then empty.sub:SetText("") end
            empty:Show()
            iy = 46
        else
            if self.itemPool[1] and self.itemPool[1].icon then self.itemPool[1].icon:Show() end
        end
        self.itemScroll:SetContentHeight(math.max(10, iy))
    end

    function v:Refresh()
        if not AC.Armory then return end
        local data = AC.Armory.GetSummary(selectedCharKey)

        local wPct = data.weaponTotal > 0 and math.floor((data.weaponCollected / data.weaponTotal) * 100 + 0.5) or 0
        local aPct = data.armorTotal > 0 and math.floor((data.armorCollected / data.armorTotal) * 100 + 0.5) or 0
        self.kpis.weapon:SetData(
            data.weaponTotal > 0 and string.format("%d / %d", data.weaponCollected, data.weaponTotal) or "--",
            string.format(L["武器收集率 %d%%"], wPct)
        )
        self.kpis.armor:SetData(
            data.armorTotal > 0 and string.format("%d / %d", data.armorCollected, data.armorTotal) or "--",
            string.format(L["护甲收集率 %d%%"], aPct)
        )
        local qc = data.qualityCounts or {}
        self.kpis.owned:SetData(
            string.format(L["%d 件"], data.totalOwned or 0),
            string.format(L["紫%d · 蓝%d · 绿%d"], qc[4] or 0, qc[3] or 0, qc[2] or 0)
        )
        if data.topWeapon then
            self.kpis.bestWep:SetData(
                data.topWeapon.name or L["武器"],
                string.format(L["陪伴 %s · 斩%d"], AC.FormatShortDuration(data.topWeapon.equippedSec or 0), data.topWeapon.killsWith or 0)
            )
        else
            self.kpis.bestWep:SetData(L["记录中"], L["装备武器后自动累计"])
        end

        for k, b in pairs(self.subBtns) do b:SetActive(k == armorySubTab) end
        for k, p in pairs(self.subPanels) do p:SetShown(k == armorySubTab) end
        self.filterBar:SetShown(armorySubTab == "codex")

        if armorySubTab == "codex" then
            for k, fb in pairs(self.filterBtns) do fb:SetActive(k == armoryCatFilter) end

            local filteredCats = {}
            for _, cat in ipairs(data.categories or {}) do
                if armoryCatFilter == "all"
                    or (armoryCatFilter == "weapon" and cat.isWeapon)
                    or (armoryCatFilter == "armor" and not cat.isWeapon) then
                    table.insert(filteredCats, cat)
                end
            end

            self.catHint:SetText(string.format(L["%d 类 · 点选查看"], #filteredCats))
            ClearPool(self.catPool)
            local selectedObj = nil
            local cy = 0
            for idx, cat in ipairs(filteredCats) do
                if not selectedArmoryCatId then selectedArmoryCatId = cat.id end
                if cat.id == selectedArmoryCatId then selectedObj = cat end

                local row = self.catPool[idx]
                if not row then
                    row = C.CreateHorizontalBarRow(self.catScroll.content, 258, false)
                    self.catPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -cy)
                local isSel = (cat.id == selectedArmoryCatId)
                local prefix = isSel and "★ " or ""
                row:SetRow(
                    prefix .. cat.name,
                    string.format("%d/%d (%d%%)", cat.collected, cat.total, cat.pct),
                    cat.total > 0 and (cat.collected / cat.total) or 0,
                    isSel and "gold" or (cat.isWeapon and "teal" or "blue")
                )
                row:SetScript("OnClick", function()
                    selectedArmoryCatId = cat.id
                    v:Refresh()
                end)
                row:Show()
                cy = cy + 33
            end
            if not selectedObj and filteredCats[1] then
                selectedObj = filteredCats[1]
                selectedArmoryCatId = selectedObj.id
            end
            self.catScroll:SetContentHeight(math.max(10, cy))
            self:RefreshCodexDetail(selectedObj, data)

        elseif armorySubTab == "lifetime" then
            local list = data.lifetimeList or {}
            self.lifeHint:SetText(string.format(L["共 %d 件装备建档 · 悬停看属性"], #list))
            ClearPool(self.lifePool)
            local ly = 0
            for idx, rec in ipairs(list) do
                local row = self.lifePool[idx]
                if not row then
                    row = CreateFrame("Button", nil, self.lifeScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row:SetSize(CONTENT_W - 36, 40)
                    C.ApplyBox(row, { 0.10, 0.088, 0.075, 0.88 }, { 0.30, 0.24, 0.16, 0.62 }, 1)
                    row.icon = row:CreateTexture(nil, "ARTWORK")
                    row.icon:SetSize(26, 26)
                    row.icon:SetPoint("LEFT", 8, 0)
                    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.name:SetPoint("TOPLEFT", 42, -5)
                    row.name:SetWidth(340)
                    row.name:SetJustifyH("LEFT")
                    row.name:SetWordWrap(false)
                    row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.sub:SetPoint("TOPLEFT", 42, -23)
                    row.sub:SetWidth(360)
                    row.sub:SetJustifyH("LEFT")
                    row.sub:SetWordWrap(false)
                    row.sub:SetTextColor(0.62, 0.58, 0.50)
                    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.right:SetPoint("TOPRIGHT", -10, -7)
                    row.right:SetTextColor(0.95, 0.80, 0.42)
                    row.right2 = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.right2:SetPoint("BOTTOMRIGHT", -10, 6)
                    row.right2:SetTextColor(0.50, 0.88, 0.82)
                    self.lifePool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -ly)
                row.icon:SetTexture(rec.icon or "Interface\\Icons\\INV_Sword_04")
                local r, g, b = AC.Armory.GetQualityColor(rec.quality)
                local slotLbl = (rec.equipType and rec.equipType ~= "") and L[rec.equipType] or (AC.Armory.GetSlotLabel and AC.Armory.GetSlotLabel(rec.slotName, rec.slotId) or (rec.slotName or ""))
                row.name:SetText(string.format("%d. %s  [%s]", idx, rec.name or L["装备"], slotLbl))
                row.name:SetTextColor(r, g, b)
                row.sub:SetText(string.format(L["Lv.%d 入手于 %s · 伴随等级 Lv.%d–%d"],
                    rec.firstLevel or 1, rec.firstZone or L["艾泽拉斯"], rec.minLevel or rec.firstLevel or 1, rec.maxLevel or rec.firstLevel or 1))
                row.right:SetText(L["陪伴 "] .. AC.FormatDuration(rec.equippedSec or 0))
                row.right2:SetText(string.format(L["并肩击败 %d 敌手"], rec.killsWith or 0))
                row:SetScript("OnEnter", function(s)
                    s:SetBackdropBorderColor(0.86, 0.68, 0.30, 0.95)
                    ShowGearTooltip(s, rec.link, {
                        string.format(L["★ 陪伴时长：%s · 并肩击败 %d 敌手"], AC.FormatDuration(rec.equippedSec or 0), rec.killsWith or 0),
                        string.format(L["首次佩戴：Lv.%d · %s"], rec.firstLevel or 1, rec.firstZone or L["艾泽拉斯"]),
                    })
                end)
                row:SetScript("OnLeave", function(s)
                    s:SetBackdropBorderColor(0.30, 0.24, 0.16, 0.62)
                    if GameTooltip then GameTooltip:Hide() end
                end)
                row:Show()
                ly = ly + 44
            end
            self.lifeScroll:SetContentHeight(math.max(10, ly))

        elseif armorySubTab == "history" then
            local hist = data.history or {}
            self.histHint:SetText(string.format(L["共 %d 次换装记录"], #hist))
            ClearPool(self.histPool)
            local hy = 0
            for idx, h in ipairs(hist) do
                local row = self.histPool[idx]
                if not row then
                    row = CreateFrame("Button", nil, self.histScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row:SetSize(CONTENT_W - 36, 40)
                    C.ApplyBox(row, { 0.10, 0.088, 0.075, 0.88 }, { 0.30, 0.24, 0.16, 0.62 }, 1)
                    row.icon = row:CreateTexture(nil, "ARTWORK")
                    row.icon:SetSize(24, 24)
                    row.icon:SetPoint("LEFT", 8, 0)
                    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    row.top = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.top:SetPoint("TOPLEFT", 40, -6)
                    row.top:SetWidth(460)
                    row.top:SetJustifyH("LEFT")
                    row.top:SetWordWrap(false)
                    row.bot = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.bot:SetPoint("TOPLEFT", 40, -22)
                    row.bot:SetWidth(480)
                    row.bot:SetJustifyH("LEFT")
                    row.bot:SetWordWrap(false)
                    row.bot:SetTextColor(0.62, 0.58, 0.50)
                    row.time = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.time:SetPoint("TOPRIGHT", -10, -7)
                    row.time:SetTextColor(0.56, 0.51, 0.44)
                    self.histPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -hy)
                row.icon:SetTexture(h.icon or "Interface\\Icons\\INV_Sword_04")
                local r, g, b = AC.Armory.GetQualityColor(h.quality)
                local slotLbl = (AC.Armory.GetSlotLabel and AC.Armory.GetSlotLabel(h.slotName, h.slotId)) or (h.slotName and L[h.slotName]) or L["装备"]
                row.top:SetText(string.format(L["[%s] 换上 %s"], slotLbl, h.name or L["新装备"]))
                row.top:SetTextColor(r, g, b)
                local prevDesc = (h.prevName and h.prevName ~= "")
                    and string.format(L[" · 告别 %s（曾陪伴 %s）"], h.prevName, AC.FormatShortDuration(h.prevSec or 0))
                    or ""
                row.bot:SetText(string.format("Lv.%d · %s%s", h.level or 1, h.zone or L["艾泽拉斯"], prevDesc))
                row.time:SetText(FormatShortDate(h.occurredAt))
                row:SetScript("OnEnter", function(s)
                    s:SetBackdropBorderColor(0.86, 0.68, 0.30, 0.95)
                    ShowGearTooltip(s, h.link, { string.format(L["换装时刻：Lv.%d · %s"], h.level or 1, h.zone or L["艾泽拉斯"]) })
                end)
                row:SetScript("OnLeave", function(s)
                    s:SetBackdropBorderColor(0.30, 0.24, 0.16, 0.62)
                    if GameTooltip then GameTooltip:Hide() end
                end)
                row:Show()
                hy = hy + 44
            end
            if #hist == 0 then
                local empty = self.histPool[1]
                if not empty then
                    empty = CreateFrame("Frame", nil, self.histScroll.content)
                    empty:SetSize(CONTENT_W - 36, 40)
                    empty.top = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    empty.top:SetPoint("TOPLEFT", 8, -10)
                    empty.top:SetWidth(580)
                    empty.top:SetJustifyH("LEFT")
                    empty.top:SetTextColor(0.62, 0.58, 0.50)
                    self.histPool[1] = empty
                end
                empty:ClearAllPoints()
                empty:SetPoint("TOPLEFT", 0, 0)
                empty.top:SetText(L["以后每次更换武器或穿上新的绿/蓝/紫装，这里会自动串联成你的 1–60 级换装进化史！"])
                if empty.icon then empty.icon:Hide() end
                if empty.bot then empty.bot:SetText("") end
                if empty.time then empty.time:SetText("") end
                empty:Show()
                hy = 44
            else
                if self.histPool[1] and self.histPool[1].icon then self.histPool[1].icon:Show() end
            end
            self.histScroll:SetContentHeight(math.max(10, hy))
        elseif armorySubTab == "collections" then
            local prof = AC.Profile and AC.Profile.GetSummary(selectedCharKey) or nil
            local cols = (prof and prof.collections) or {}
            local m = cols.mounts or { available = false, collected = 0, total = 0, items = {} }
            local p = cols.pets   or { available = false, collected = 0, total = 0, items = {} }
            local t = cols.toys   or { available = false, collected = 0, total = 0, items = {} }

            self.colKpis.mounts:SetData(
                m.available and string.format("%d / %d", m.collected, m.total) or L["未开放"],
                m.available and (m.total > 0 and string.format(L["收集率 %d%%"], math.floor((m.collected / m.total) * 100 + 0.5)) or L["战网坐骑"]) or L["当前客户端无坐骑盒"]
            )
            self.colKpis.pets:SetData(
                p.available and string.format("%d / %d", p.collected, p.total) or L["未开放"],
                p.available and (p.total > 0 and string.format(L["收集率 %d%%"], math.floor((p.collected / p.total) * 100 + 0.5)) or L["战网宠物"]) or L["当前客户端无宠物盒"]
            )
            self.colKpis.toys:SetData(
                t.available and string.format("%d / %d", t.collected, t.total) or L["未开放"],
                t.available and (t.total > 0 and string.format(L["收集率 %d%%"], math.floor((t.collected / t.total) * 100 + 0.5)) or L["战网玩具"]) or L["当前客户端无玩具盒"]
            )

            local flat = {}
            for _, it in ipairs(m.items or {}) do
                table.insert(flat, { tag = L["坐骑"], name = it.name, icon = it.icon, color = { 0.96, 0.82, 0.44 } })
            end
            for _, it in ipairs(p.items or {}) do
                table.insert(flat, { tag = L["宠物"], name = it.name, icon = it.icon, color = { 0.48, 0.88, 0.84 } })
            end
            for _, it in ipairs(t.items or {}) do
                table.insert(flat, { tag = L["玩具"], name = it.name, icon = it.icon, color = { 0.55, 0.78, 0.98 } })
            end

            self.colHint:SetText(string.format(L["共展示 %d 项已收藏"], #flat))
            ClearPool(self.colPool)
            local cy = 0
            for idx, it in ipairs(flat) do
                local row = self.colPool[idx]
                if not row then
                    row = CreateFrame("Frame", nil, self.colScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row:SetSize(CONTENT_W - 36, 30)
                    C.ApplyBox(row, { 0.10, 0.088, 0.075, 0.85 }, { 0.28, 0.23, 0.16, 0.55 }, 1)
                    row.icon = row:CreateTexture(nil, "ARTWORK")
                    row.icon:SetSize(20, 20)
                    row.icon:SetPoint("LEFT", 7, 0)
                    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.name:SetPoint("LEFT", 34, 0)
                    row.name:SetWidth(460)
                    row.name:SetJustifyH("LEFT")
                    row.name:SetWordWrap(false)
                    row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.tag:SetPoint("RIGHT", -10, 0)
                    self.colPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -cy)
                row.icon:SetTexture(it.icon or "Interface\\Icons\\Ability_Mount_RidingHorse")
                row.icon:Show()
                row.name:SetText(it.name or "")
                row.name:SetTextColor(0.94, 0.90, 0.80)
                row.tag:SetText("[" .. it.tag .. "]")
                row.tag:SetTextColor(it.color[1], it.color[2], it.color[3])
                row:Show()
                cy = cy + 34
            end
            if #flat == 0 then
                local empty = self.colPool[1]
                if not empty then
                    empty = CreateFrame("Frame", nil, self.colScroll.content)
                    empty:SetSize(CONTENT_W - 36, 36)
                    empty.name = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    empty.name:SetPoint("TOPLEFT", 8, -8)
                    empty.name:SetWidth(580)
                    empty.name:SetJustifyH("LEFT")
                    empty.name:SetTextColor(0.62, 0.58, 0.50)
                    self.colPool[1] = empty
                end
                empty:ClearAllPoints()
                empty:SetPoint("TOPLEFT", 0, 0)
                empty.name:SetText(L["获得第一匹坐骑、小宠物或玩具后，这里将自动收录并随战网账号永久保留。"])
                if empty.icon then empty.icon:Hide() end
                if empty.tag then empty.tag:SetText("") end
                empty:Show()
                cy = 40
            end
            self.colScroll:SetContentHeight(math.max(10, cy))
        end
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 6: 生涯档案 (Reputations + Professions & Recipes + PvP & Native Stats)
-- ----------------------------------------------------------------------------
local function BuildProfileView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    v.kpis = {
        quests = C.CreateKPICard(v, 164, 64, L["历史完成任务"], C.COLORS.textGold, C.COLORS.borderGold),
        reps   = C.CreateKPICard(v, 164, 64, L["阵营声望人脉"], C.COLORS.textTeal),
        profs  = C.CreateKPICard(v, 164, 64, L["专业与配方"],   C.COLORS.textWarm),
        pvp    = C.CreateKPICard(v, 164, 64, L["荣誉与军衔"],   C.COLORS.textRed),
    }
    v.kpis.quests:SetPoint("TOPLEFT", 0, 0)
    v.kpis.reps:SetPoint("TOPLEFT", 172, 0)
    v.kpis.profs:SetPoint("TOPLEFT", 344, 0)
    v.kpis.pvp:SetPoint("TOPLEFT", 516, 0)

    v.subBtns = {}
    local subDefs = {
        { key = "rep",  label = L["声望人脉"], w = 90 },
        { key = "prof", label = L["专业配方"], w = 90 },
        { key = "pvp",  label = L["荣誉生涯"], w = 90 },
    }
    local sx = 0
    for _, sd in ipairs(subDefs) do
        local b = C.CreatePillButton(v, sd.label, sd.w, 24, function()
            profileSubTab = sd.key
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", sx, -72)
        v.subBtns[sd.key] = b
        sx = sx + sd.w + 8
    end

    -- Reputation filter bar
    v.repFilterBar = CreateFrame("Frame", nil, v)
    v.repFilterBar:SetSize(270, 24)
    v.repFilterBar:SetPoint("TOPRIGHT", 0, -72)
    v.repFilterBtns = {}
    local rfDefs = {
        { key = "all",     label = L["全部"],   w = 54 },
        { key = "high",    label = L["尊敬+"],  w = 64 },
        { key = "exalted", label = L["崇拜"],   w = 54 },
    }
    local rx = 30
    for _, rf in ipairs(rfDefs) do
        local fb = C.CreatePillButton(v.repFilterBar, rf.label, rf.w, 24, function()
            profileRepFilter = rf.key
            v:Refresh()
        end)
        fb:SetPoint("LEFT", rx, 0)
        v.repFilterBtns[rf.key] = fb
        rx = rx + rf.w + 6
    end
    local refBtn = C.CreatePillButton(v.repFilterBar, L["刷新"], 52, 24, function()
        if AC.Profile then AC.Profile.ScanAll() end
        v:Refresh()
    end)
    refBtn:SetPoint("RIGHT", 0, 0)

    -- Sub 1: Reputations
    local pRep = CreateFrame("Frame", nil, v)
    pRep:SetPoint("TOPLEFT", 0, -104)
    pRep:SetSize(CONTENT_W, 386)
    local repCard = C.CreateCard(pRep, CONTENT_W, 386, C.COLORS.borderGold)
    repCard:SetPoint("TOPLEFT", 0, 0)
    _, v.repHint = AddCardHeader(repCard, L["全艾泽拉斯阵营声望谱"], L["跟随战网服务器同步"], C.COLORS.textGold)
    v.repScroll = C.CreateScrollArea(repCard, CONTENT_W - 20, 342)
    v.repScroll:SetPoint("TOPLEFT", 10, -34)
    v.repPool = {}

    -- Sub 2: Professions & Recipes
    local pProf = CreateFrame("Frame", nil, v)
    pProf:SetPoint("TOPLEFT", 0, -104)
    pProf:SetSize(CONTENT_W, 386)
    local profCard = C.CreateCard(pProf, CONTENT_W, 386)
    profCard:SetPoint("TOPLEFT", 0, 0)
    _, v.profHint = AddCardHeader(profCard, L["主副专业技能与已掌握配方"], L["打开专业窗口即自动缓存配方数"])
    v.profScroll = C.CreateScrollArea(profCard, CONTENT_W - 20, 342)
    v.profScroll:SetPoint("TOPLEFT", 10, -34)
    v.profPool = {}

    -- Sub 3: PvP & Official Career Statistics
    local pPvp = CreateFrame("Frame", nil, v)
    pPvp:SetPoint("TOPLEFT", 0, -104)
    pPvp:SetSize(CONTENT_W, 386)

    local pvpTop = C.CreateCard(pPvp, CONTENT_W, 92, C.COLORS.borderGold)
    pvpTop:SetPoint("TOPLEFT", 0, 0)
    AddCardHeader(pvpTop, L["战场与荣誉生涯"], L["服务器永久记录"], C.COLORS.textGold)
    v.pvpLine1 = pvpTop:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.pvpLine1:SetPoint("TOPLEFT", 14, -36)
    v.pvpLine1:SetTextColor(0.96, 0.84, 0.48)
    v.pvpLine2 = pvpTop:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.pvpLine2:SetPoint("TOPLEFT", 14, -64)
    v.pvpLine2:SetTextColor(0.76, 0.72, 0.64)

    local statCard = C.CreateCard(pPvp, CONTENT_W, 286)
    statCard:SetPoint("TOPLEFT", 0, -100)
    _, v.statHint = AddCardHeader(statCard, L["暴雪内置生涯统计"], "")
    v.statScroll = C.CreateScrollArea(statCard, CONTENT_W - 20, 242)
    v.statScroll:SetPoint("TOPLEFT", 10, -34)
    v.statPool = {}

    v.subPanels = { rep = pRep, prof = pProf, pvp = pPvp }

    function v:Refresh()
        if not AC.Profile then return end
        local data = AC.Profile.GetSummary(selectedCharKey)
        local ov = AC.Analytics.GetOverview(selectedCharKey)

        local totalQ = math.max(data.completedQuestsTotal or 0, (ov and ov.trackedQuests) or 0)
        self.kpis.quests:SetData(string.format(L["%d 个"], totalQ),
            string.format(L["插件详记 %d 个"], (ov and ov.trackedQuests) or 0))
        self.kpis.reps:SetData(string.format(L["%d 阵营"], #(data.reputations or {})),
            string.format(L["崇拜 %d · 崇敬 %d"], data.exaltedCount or 0, data.reveredCount or 0))

        local totalRecipes = 0
        for _, pr in ipairs(data.professions or {}) do
            totalRecipes = totalRecipes + (pr.recipesKnown or 0)
        end
        self.kpis.profs:SetData(string.format(L["%d 项专业"], #(data.professions or {})),
            totalRecipes > 0 and string.format(L["已录 %d 张配方"], totalRecipes) or L["打开专业页统计配方"])

        local pvp = data.pvp or {}
        local pvpRankDisp = (pvp.rankName and pvp.rankName ~= "" and pvp.rankName ~= "无军衔") and pvp.rankName or L["无军衔"]
        self.kpis.pvp:SetData(string.format(L["%d 击杀"], pvp.lifetimeHK or 0), pvpRankDisp)

        for k, b in pairs(self.subBtns) do b:SetActive(k == profileSubTab) end
        for k, p in pairs(self.subPanels) do p:SetShown(k == profileSubTab) end
        self.repFilterBar:SetShown(profileSubTab == "rep")

        if profileSubTab == "rep" then
            for k, fb in pairs(self.repFilterBtns) do fb:SetActive(k == profileRepFilter) end
            local list = {}
            for _, r in ipairs(data.reputations or {}) do
                if profileRepFilter == "all"
                    or (profileRepFilter == "exalted" and (r.standing or 0) >= 8)
                    or (profileRepFilter == "high" and (r.standing or 0) >= 6) then
                    table.insert(list, r)
                end
            end
            self.repHint:SetText(string.format(L["显示 %d / %d 个阵营"], #list, #(data.reputations or {})))
            ClearPool(self.repPool)
            local ry = 0
            for idx, r in ipairs(list) do
                local bar = self.repPool[idx]
                if not bar then
                    bar = C.CreateHorizontalBarRow(self.repScroll.content, CONTENT_W - 36, false)
                    self.repPool[idx] = bar
                end
                bar:ClearAllPoints()
                bar:SetPoint("TOPLEFT", 0, -ry)
                local st = r.standing or 4
                local acc = (st >= 8 and "gold") or (st >= 7 and "blue") or (st >= 5 and "teal") or "red"
                local stLabel = (AC.Profile and AC.Profile.GetStandingLabel) and AC.Profile.GetStandingLabel(st) or L[r.standingLabel or "中立"]
                local rightTxt = (st >= 8) and L["★ 崇拜满级"] or string.format("%s %d/%d (%d%%)", stLabel, r.cur or 0, r.max or 1, r.pct or 0)
                bar:SetRow(string.format("%d. %s", idx, r.name), rightTxt, (r.pct or 0) / 100, acc)
                bar:Show()
                ry = ry + 32
            end
            self.repScroll:SetContentHeight(math.max(10, ry))

        elseif profileSubTab == "prof" then
            local profs = data.professions or {}
            self.profHint:SetText(string.format(L["已学习 %d 项专业"], #profs))
            ClearPool(self.profPool)
            local py = 0
            for idx, pr in ipairs(profs) do
                local bar = self.profPool[idx]
                if not bar then
                    bar = C.CreateHorizontalBarRow(self.profScroll.content, CONTENT_W - 36, false)
                    self.profPool[idx] = bar
                end
                bar:ClearAllPoints()
                bar:SetPoint("TOPLEFT", 0, -py)
                local tag = pr.isPrimary and L["[主专业] "] or L["[副专业] "]
                local rTxt = (pr.recipesKnown or 0) > 0 and string.format(L[" · 已学 %d 配方"], pr.recipesKnown) or ""
                bar:SetRow(tag .. pr.name, string.format("%d / %d%s", pr.rank or 0, pr.maxRank or 75, rTxt),
                    (pr.pct or 0) / 100, pr.isPrimary and "gold" or "teal")
                bar:Show()
                py = py + 36
            end
            self.profScroll:SetContentHeight(math.max(10, py))

        elseif profileSubTab == "pvp" then
            self.pvpLine1:SetText(string.format(L["当前军衔：%s%s   ·   终身荣誉击杀：%d"],
                pvpRankDisp,
                (pvp.rankNumber or 0) > 0 and (" (R" .. tostring(pvp.rankNumber) .. ")") or "",
                pvp.lifetimeHK or 0))
            self.pvpLine2:SetText(string.format(L["军衔进度：%d%%   ·   战网历史总完成任务：%d 个"],
                pvp.rankProgress or 0, totalQ))

            local stats = data.statistics or {}
            self.statHint:SetText(#stats > 0 and string.format(L["已读取 %d 项官方统计"], #stats) or L["当前版本未开放内置统计表"])
            ClearPool(self.statPool)
            local sy = 0
            for idx, st in ipairs(stats) do
                local row = self.statPool[idx]
                if not row then
                    row = CreateFrame("Frame", nil, self.statScroll.content)
                    row:SetSize(CONTENT_W - 36, 24)
                    row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.left:SetPoint("LEFT", 6, 0)
                    row.left:SetWidth(460)
                    row.left:SetJustifyH("LEFT")
                    row.left:SetWordWrap(false)
                    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.right:SetPoint("RIGHT", -8, 0)
                    row.right:SetTextColor(0.95, 0.80, 0.42)
                    self.statPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -sy)
                row.left:SetText(string.format("|cFF8C7E66[%s]|r %s", st.category or L["统计"], st.name or ""))
                row.right:SetText(tostring(st.value or ""))
                row:Show()
                sy = sy + 26
            end
            if #stats == 0 then
                local empty = self.statPool[1]
                if not empty then
                    empty = CreateFrame("Frame", nil, self.statScroll.content)
                    empty:SetSize(CONTENT_W - 36, 36)
                    empty.left = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    empty.left:SetPoint("TOPLEFT", 8, -8)
                    empty.left:SetWidth(580)
                    empty.left:SetJustifyH("LEFT")
                    empty.left:SetTextColor(0.62, 0.58, 0.50)
                    self.statPool[1] = empty
                end
                empty:ClearAllPoints()
                empty:SetPoint("TOPLEFT", 0, 0)
                empty.left:SetText(L["当前客户端未开放暴雪成就统计子表，其余全部冒险数据均由无限物语静默完整记录。"])
                if empty.right then empty.right:SetText("") end
                empty:Show()
                sy = 40
            end
            self.statScroll:SetContentHeight(math.max(10, sy))
        end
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
    AddCardHeader(famCard, L["家族角色档案"], L["点击切换"])
    v.famScroll = C.CreateScrollArea(famCard, 254, 446)
    v.famScroll:SetPoint("TOPLEFT", 10, -34)
    v.famPool = {}

    local ulCard = C.CreateCard(v, 400, 490, C.COLORS.borderGold)
    ulCard:SetPoint("TOPLEFT", 282, 0)
    AddCardHeader(ulCard, L["家族传承达成记录"], "", C.COLORS.textGold)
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
            row.cnt:SetText(string.format(L["%d 项传承"], fc.count))
            row.meta:SetText(string.format("Lv.%d %s · %.1fh", fc.level, fc.className, (fc.playedSec or 0) / 3600))
            row.items:SetText(#(fc.items or {}) > 0 and table.concat(fc.items, "、", 1, math.min(4, #fc.items)) or L["旅途启程中"])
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
        btn.name:SetText(ch.name .. (ch.isLive and L[" (当前)"] or ""))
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

local PRIMARY_NAV_KEYS = { "overview", "journey", "nemesis", "gold", "armory", "profile", "catalog", "family" }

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
    brand:SetText(L["无限物语"])
    brand:SetTextColor(0.96, 0.80, 0.42)
    f.brandText = brand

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

    -- Primary Navigation (8 clean chapters; 战网家族 auto-hides when < 2 chars)
    local navDefs = {
        { key = "overview", labelKey = "总览",       icon = "Interface\\Icons\\INV_Misc_Book_09" },
        { key = "journey",  labelKey = "足迹与航旅", icon = "Interface\\Icons\\INV_Misc_Map_01" },
        { key = "nemesis",  labelKey = "宿敌与战友", icon = "Interface\\Icons\\INV_Sword_04" },
        { key = "gold",     labelKey = "财富账本",   icon = "Interface\\Icons\\INV_Misc_Coin_02" },
        { key = "armory",   labelKey = "兵器谱",     icon = "Interface\\Icons\\INV_Chest_Plate06" },
        { key = "profile",  labelKey = "生涯档案",   icon = "Interface\\Icons\\INV_Misc_Note_01" },
        { key = "catalog",  labelKey = "传承档案",   icon = "Interface\\Icons\\Achievement_General" },
        { key = "family",   labelKey = "战网家族",   icon = "Interface\\Icons\\INV_Banner_03" },
    }
    for i, nd in ipairs(navDefs) do
        local nb = CreateFrame("Button", nil, sidebar, BackdropTemplateMixin and "BackdropTemplate" or nil)
        nb:SetSize(SIDEBAR_W - 20, 30)
        nb:SetPoint("TOPLEFT", 10, -116 - (i - 1) * 34)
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

        nb.labelKey = nd.labelKey
        nb.label = nb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        nb.label:SetPoint("LEFT", nb.icon, "RIGHT", 8, 0)
        nb.label:SetText(L[nd.labelKey])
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
    local posterBtn = C.CreatePillButton(sidebar, L["★ 旅行手账"], SIDEBAR_W - 22, 34, function()
        if AC.ShowPoster then
            AC.ShowPoster(selectedCharKey)
        end
    end, true)
    posterBtn:SetPoint("BOTTOMLEFT", 11, 52)
    f.posterBtn = posterBtn

    local noteBtn = C.CreatePillButton(sidebar, L["记随笔"], 81, 26, function()
        ShowNoteDialog()
    end)
    noteBtn:SetPoint("BOTTOMLEFT", 11, 18)
    f.noteBtn = noteBtn

    local cfgBtn = C.CreatePillButton(sidebar, L["设置"], 81, 26, function()
        if AC.OpenSettings then AC.OpenSettings() end
    end)
    cfgBtn:SetPoint("LEFT", noteBtn, "RIGHT", 8, 0)
    f.cfgBtn = cfgBtn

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
    views.armory   = BuildArmoryView(contentHost)
    views.profile  = BuildProfileView(contentHost)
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
    if AC.uiFrame.brandText then AC.uiFrame.brandText:SetText(L["无限物语"]) end
    if AC.uiFrame.posterBtn and AC.uiFrame.posterBtn.label then AC.uiFrame.posterBtn.label:SetText(L["★ 旅行手账"]) end
    if AC.uiFrame.noteBtn and AC.uiFrame.noteBtn.label then AC.uiFrame.noteBtn.label:SetText(L["记随笔"]) end
    if AC.uiFrame.cfgBtn and AC.uiFrame.cfgBtn.label then AC.uiFrame.cfgBtn.label:SetText(L["设置"]) end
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
        AC.uiFrame.charNameText:SetText(ov.meta.name or L["艾泽拉斯旅人"])
        AC.uiFrame.charNameText:SetTextColor(cr, cg, cb)
        AC.uiFrame.charMetaText:SetText(string.format("Lv.%d %s · %.1fh",
            ov.level or 1, ov.meta.className or "", (ov.totalPlayedSec or 0) / 3600))
        AC.uiFrame.rankSubText:SetText(string.format("ForeverTale · v%s", AC.VERSION))
        AC.uiFrame.statPlayed:SetText(string.format("★ Lv.%d · %.1fh", ov.level or 1, (ov.totalPlayedSec or 0) / 3600))
        AC.uiFrame.statFootprint:SetText(string.format(L["◎ %d 图 · %d 航次"], ov.zonesVisited or 0, ov.totalFlights or 0))
    end

    local leg = AC.Analytics.GetAccountLegacyProgress("all")
    if leg and leg.summary then
        local s = leg.summary
        local legStr = s.total > 0 and string.format(L["◆ 传承 %d/%d"], s.completed, s.total) or string.format(L["◆ 传承 %d"], s.completed)
        AC.uiFrame.statLegacy:SetText(legStr)
    end

    for _, key in ipairs(PRIMARY_NAV_KEYS) do
        local nb = navButtons[key]
        if nb then
            if nb.labelKey and nb.label then
                nb.label:SetText(L[nb.labelKey])
            end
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
    elseif tabKey == "gear" or tabKey == "weapons" then
        tabKey = "armory"
    elseif tabKey == "career" or tabKey == "rep" or tabKey == "pvp" then
        tabKey = "profile"
    elseif tabKey == "notes" or tabKey == "more" then
        tabKey = "overview"
    end
    if not views[tabKey] and tabKey ~= "overview" and tabKey ~= "journey" and tabKey ~= "nemesis"
        and tabKey ~= "gold" and tabKey ~= "armory" and tabKey ~= "profile" and tabKey ~= "catalog" and tabKey ~= "family" then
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
