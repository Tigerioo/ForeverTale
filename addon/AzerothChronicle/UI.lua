-- Azeroth Chronicle: Player-First 900x570 Heritage Companion UI (v0.7.0)
-- Action-oriented design:
--   * Default Landing: 传承图鉴 ("适合现在" proximity sort + live search + full checklist + 1-click HUD pin)
--   * Primary Tabs (2-3): 传承图鉴 / 我的足迹 / 战网家族 (auto-shown only when >= 2 characters)
--   * Top Strip: Only 3 headline numbers (传承 / 探索 / 快完成)
--   * Secondary "更多" Drawer: 随笔 / 升级记录 / 金币简报
--   * 3-Step First-Run Onboarding Guide (accessible anytime via "?")
-- Zero developer jargon, unified terminology ("传承" & "图鉴"), zero taint, zero unsupported glyphs.

local _, AC = ...

local MEDIA = "Interface\\AddOns\\AzerothChronicle\\Media\\"
local PANEL_W, PANEL_H = 900, 570
local SIDEBAR_W = 192
local CONTENT_X = SIDEBAR_W + 12
local CONTENT_W = PANEL_W - CONTENT_X - 14 -- 682

local activeTab = "catalog"
local selectedCharKey = nil
local catalogFilter = "nearby"
local catalogSearch = ""
local selectedChallengeId = nil
local moreSubTab = "notes"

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
        local d = CreateFrame("Frame", "AzerothChronicleNoteDialog", UIParent,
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
        local d = CreateFrame("Frame", "AzerothChronicleExportDialog", UIParent,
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
        title:SetText("导出传承记录（Ctrl+C / Cmd+C 复制）")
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
-- 2. 3-Step First-Run Onboarding Guide
-- ============================================================================

local onboardingSteps = {
    {
        title = "1 / 3 · 打开即看「适合现在」与搜索",
        body = "图鉴首页默认按离你最近、最适合你当前等级的传承排序。\n在顶部搜索框输入任何传承名或地名（比如「灯塔」），立刻就能查到还缺哪几处。",
    },
    {
        title = "2 / 3 · 一键「钉选到屏幕」边玩边追",
        body = "点选左侧任意一项未完成的传承，再点右侧的「★ 钉选到屏幕」，\n屏幕小卡片就会实时显示它的进度，练级路上不用反复打开面板。",
    },
    {
        title = "3 / 3 · 达成传承，一键分享战报",
        body = "每次点亮新传承时，屏幕上方会弹出荣耀横幅，直接点「生成战报」\n就能一键纯净截图保存，方便发公会群、NGA 或小红书留念！",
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
        tag:SetText("欢迎使用无限服传承助手 · 新手引导")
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
-- VIEW 2: 我的足迹 (Current Map Radar + Category Progress + Explored Zones)
-- ----------------------------------------------------------------------------
local function BuildFootprintView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- Top Row (h = 198): Left Current Map Card (278) + Right Category Chart (396)
    local mapCard = C.CreateCard(v, 278, 198, C.COLORS.borderGold)
    mapCard:SetPoint("TOPLEFT", 0, 0)
    v.ringTitle = AddCardHeader(mapCard, "当前地图探索", "", C.COLORS.textTeal)

    v.ring = C.CreateCircularProgressRing(mapCard, 102)
    v.ring:SetPoint("TOPLEFT", 14, -40)

    v.mapName = mapCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.mapName:SetPoint("TOPLEFT", 128, -42)
    v.mapName:SetWidth(138)
    v.mapName:SetJustifyH("LEFT")
    v.mapName:SetWordWrap(false)
    v.mapName:SetTextColor(0.96, 0.88, 0.70)

    v.mapMissing = mapCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.mapMissing:SetPoint("TOPLEFT", 128, -64)
    v.mapMissing:SetWidth(138)
    v.mapMissing:SetJustifyH("LEFT")
    v.mapMissing:SetTextColor(0.76, 0.72, 0.64)

    v.mapBtn = C.CreatePillButton(mapCard, "在图鉴中查看", 136, 24, function()
        if v.curMapId then
            InspectChallengeInCatalog(v.curMapId, "explore")
        else
            AC.OpenTab("catalog")
        end
    end, true)
    v.mapBtn:SetPoint("BOTTOMRIGHT", -12, 12)

    local catCard = C.CreateCard(v, 396, 198)
    catCard:SetPoint("TOPLEFT", 286, 0)
    AddCardHeader(catCard, "各分类传承进度 (%)", "")
    v.catChart = C.CreateVerticalBarChart(catCard, 376, 158)
    v.catChart:SetPoint("TOPLEFT", 10, -32)

    -- Bottom Row (h = 282): Visited Zones & Exploration Progress
    local zCard = C.CreateCard(v, CONTENT_W, 282)
    zCard:SetPoint("TOPLEFT", 0, -208)
    _, v.zHint = AddCardHeader(zCard, "我的地图探索足迹", "点击地图直达图鉴")
    v.zoneScroll = C.CreateScrollArea(zCard, CONTENT_W - 20, 240)
    v.zoneScroll:SetPoint("TOPLEFT", 10, -34)
    v.zonePool = {}

    function v:Refresh()
        local ov = AC.Analytics.GetOverview(selectedCharKey)
        local leg = AC.Analytics.GetAccountLegacyProgress("all")
        local zf = AC.Analytics.GetZonesAndFlights(selectedCharKey)
        if not ov or not leg then return end

        local curExp = (ov.isLive and AC.Heritage) and AC.Heritage.GetCurrentZoneExplore() or nil
        if curExp then
            self.curMapId = curExp.id
            self.ringTitle:SetText("当前地图探索")
            self.ring:SetProgress(ov.level, curExp.pct, string.format("%d/%d", curExp.cur, curExp.max), string.format("%d%%", curExp.pct))
            self.mapName:SetText(curExp.name)
            if curExp.completed then
                self.mapMissing:SetText("本图已全部探索完成！")
            elseif #(curExp.missing or {}) > 0 then
                self.mapMissing:SetText("还差：\n" .. table.concat(curExp.missing, "\n", 1, math.min(4, #curExp.missing)))
            else
                self.mapMissing:SetText("继续探索未开迷雾区域即可推进。")
            end
        else
            self.curMapId = nil
            local ls = leg.summary
            self.ringTitle:SetText("总传承进度")
            local cTxt = ls.total > 0 and string.format("%d/%d", ls.completed, ls.total) or string.format("%d项", ls.completed)
            self.ring:SetProgress(ov.level, ls.pct, cTxt, string.format("%d%%", ls.pct))
            local _, z = AC.GetPlayerMapInfo()
            self.mapName:SetText(z or "主城 / 室内")
            self.mapMissing:SetText("进入野外地图后，这里会自动显示还缺哪些探索区域。")
        end

        self.catChart:SetData(leg.categoryBars, "%", "等待传承数据加载")

        ClearPool(self.zonePool)
        local zy = 0
        local zones = zf.zones or {}
        local maxSec = (zones[1] and zones[1].activeSec) or 1
        self.zHint:SetText(string.format("已踏足 %d 张地图", #zones))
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
            local tipLines = { "停留时长：" .. AC.FormatDuration(z.activeSec) }
            if exp then
                if exp.completed then
                    expTag = "  |cFFF2CC73[★ 已完成]|r"
                else
                    expTag = string.format("  |cFF7DE0D6[探索 %d/%d]|r", exp.cur, exp.max)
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
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 3: 战网家族 (Auto-Shown Only When >= 2 Characters Exist)
-- ----------------------------------------------------------------------------
local function BuildFamilyView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local famCard = C.CreateCard(v, 274, 490)
    famCard:SetPoint("TOPLEFT", 0, 0)
    AddCardHeader(famCard, "角色传承贡献", "点击切换")
    v.famScroll = C.CreateScrollArea(famCard, 254, 446)
    v.famScroll:SetPoint("TOPLEFT", 10, -34)
    v.famPool = {}

    local ulCard = C.CreateCard(v, 400, 490, C.COLORS.borderGold)
    ulCard:SetPoint("TOPLEFT", 282, 0)
    AddCardHeader(ulCard, "传承达成记录", "", C.COLORS.textGold)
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
            row.cnt:SetText(string.format("%d 项", fc.count))
            row.meta:SetText(string.format("Lv.%d %s · %.1fh", fc.level, fc.className, (fc.playedSec or 0) / 3600))
            row.items:SetText(#(fc.items or {}) > 0 and table.concat(fc.items, "、", 1, math.min(4, #fc.items)) or "暂无记录")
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

-- ----------------------------------------------------------------------------
-- SECONDARY VIEW (via "更多" button): 随笔 / 升级记录 / 金币简报
-- ----------------------------------------------------------------------------
local function BuildMoreView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local subDefs = {
        { key = "notes",     label = "随笔与里程碑" },
        { key = "chronicle", label = "升级记录" },
        { key = "gold",      label = "金币简报" },
    }
    v.subBtns = {}
    local sx = 0
    for _, sd in ipairs(subDefs) do
        local bw = (sd.key == "notes") and 104 or 82
        local b = C.CreatePillButton(v, sd.label, bw, 24, function()
            moreSubTab = sd.key
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", sx, 0)
        v.subBtns[sd.key] = b
        sx = sx + bw + 8
    end

    -- Sub 1: Notes & Milestones
    local pNotes = CreateFrame("Frame", nil, v)
    pNotes:SetPoint("TOPLEFT", 0, -34)
    pNotes:SetSize(CONTENT_W, 456)

    local noteCard = C.CreateCard(pNotes, CONTENT_W, 76, C.COLORS.borderGold)
    noteCard:SetPoint("TOPLEFT", 0, 0)
    AddCardHeader(noteCard, "记一句此刻的心情", "")
    local eb = CreateFrame("EditBox", nil, noteCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    eb:SetSize(554, 28)
    eb:SetPoint("TOPLEFT", 12, -34)
    eb:SetAutoFocus(false)
    eb:SetFontObject(GameFontHighlightSmall)
    eb:SetTextInsets(8, 8, 0, 0)
    eb:SetMaxLetters(140)
    C.ApplyBox(eb, { 0.04, 0.04, 0.04, 0.98 }, { 0.48, 0.38, 0.22, 0.88 }, 1)

    local function SubmitNote()
        local txt = (eb:GetText() or ""):match("^%s*(.-)%s*$")
        if txt ~= "" then
            AC.AddMilestone("custom_note", txt, { author = "player" }, false)
            AC.Print("已保存随笔：|cFFFFE8A3" .. txt .. "|r")
            eb:SetText("")
            eb:ClearFocus()
            v:Refresh()
        end
    end
    eb:SetScript("OnEnterPressed", SubmitNote)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    local saveBtn = C.CreatePillButton(noteCard, "保存", 96, 28, SubmitNote, true)
    saveBtn:SetPoint("LEFT", eb, "RIGHT", 8, 0)

    local feedCard = C.CreateCard(pNotes, CONTENT_W, 370)
    feedCard:SetPoint("TOPLEFT", 0, -86)
    AddCardHeader(feedCard, "随笔与成长记录", "")
    v.msScroll = C.CreateScrollArea(feedCard, CONTENT_W - 20, 326)
    v.msScroll:SetPoint("TOPLEFT", 10, -34)
    v.msPool = {}

    -- Sub 2: Leveling Chronicle
    local pChron = CreateFrame("Frame", nil, v)
    pChron:SetPoint("TOPLEFT", 0, -34)
    pChron:SetSize(CONTENT_W, 456)
    local cChartCard = C.CreateCard(pChron, CONTENT_W, 204)
    cChartCard:SetPoint("TOPLEFT", 0, 0)
    AddCardHeader(cChartCard, "每级耗时（小时）", "")
    v.lvChart = C.CreateVerticalBarChart(cChartCard, CONTENT_W - 24, 162)
    v.lvChart:SetPoint("TOPLEFT", 12, -32)

    local cTblCard = C.CreateCard(pChron, CONTENT_W, 242)
    cTblCard:SetPoint("TOPLEFT", 0, -214)
    AddCardHeader(cTblCard, "升级记录", "")
    v.lvScroll = C.CreateScrollArea(cTblCard, CONTENT_W - 20, 198)
    v.lvScroll:SetPoint("TOPLEFT", 10, -34)
    v.lvPool = {}

    -- Sub 3: Gold Summary
    local pGold = CreateFrame("Frame", nil, v)
    pGold:SetPoint("TOPLEFT", 0, -34)
    pGold:SetSize(CONTENT_W, 456)
    v.gkpis = {
        bal = C.CreateKPICard(pGold, 222, 66, "当前金币", C.COLORS.textGold, C.COLORS.borderGold),
        inc = C.CreateKPICard(pGold, 222, 66, "累计收入", C.COLORS.textTeal),
        exp = C.CreateKPICard(pGold, 222, 66, "累计支出", C.COLORS.textRed),
    }
    v.gkpis.bal:SetPoint("TOPLEFT", 0, 0)
    v.gkpis.inc:SetPoint("TOPLEFT", 230, 0)
    v.gkpis.exp:SetPoint("TOPLEFT", 460, 0)

    local gCard = C.CreateCard(pGold, CONTENT_W, 380)
    gCard:SetPoint("TOPLEFT", 0, -76)
    AddCardHeader(gCard, "金币收支来源", "")
    v.gScroll = C.CreateScrollArea(gCard, CONTENT_W - 20, 336)
    v.gScroll:SetPoint("TOPLEFT", 10, -34)
    v.gPool = {}

    v.subPanels = { notes = pNotes, chronicle = pChron, gold = pGold }

    function v:Refresh()
        for k, b in pairs(self.subBtns) do b:SetActive(k == moreSubTab) end
        for k, p in pairs(self.subPanels) do p:SetShown(k == moreSubTab) end

        if moreSubTab == "notes" then
            local db = select(1, AC.Analytics.GetCharacterDB(selectedCharKey))
            local allMs = (db and db.milestones) or {}
            ClearPool(self.msPool)
            local my = 0
            local idx = 0
            for i = #allMs, math.max(1, #allMs - 59), -1 do
                idx = idx + 1
                local m = allMs[i]
                local row = self.msPool[idx]
                if not row then
                    row = CreateFrame("Frame", nil, self.msScroll.content)
                    row:SetSize(CONTENT_W - 36, 26)
                    row.icon = row:CreateTexture(nil, "ARTWORK")
                    row.icon:SetSize(16, 16)
                    row.icon:SetPoint("LEFT", 2, 0)
                    row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.title:SetPoint("LEFT", 24, 0)
                    row.title:SetWidth(410)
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
                row.title:SetTextColor(0.92, 0.88, 0.78)
                row.meta:SetText(string.format("Lv.%d · %s · %s", m.level or 1, m.zone or "", FormatShortDate(m.recordedAt)))
                row:Show()
                my = my + 28
            end
            self.msScroll:SetContentHeight(math.max(10, my))
        elseif moreSubTab == "chronicle" then
            local lj = AC.Analytics.GetLevelJourney(selectedCharKey, 1, 60)
            self.lvChart:SetData(lj.bars, "h", "升级后自动记录耗时")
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
                    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.right:SetPoint("RIGHT", -6, 0)
                    row.right:SetTextColor(0.66, 0.60, 0.50)
                    self.lvPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -ry)
                row.left:SetText(string.format("|cFFF2CC73Lv.%d|r  %s · %s", item.level, item.zone, item.triggerSource))
                row.right:SetText("耗时 " .. AC.FormatDuration(item.durationSec))
                row:Show()
                ry = ry + 26
            end
            self.lvScroll:SetContentHeight(math.max(10, ry))
        elseif moreSubTab == "gold" then
            local ga = AC.Analytics.GetGoldAnalytics(selectedCharKey)
            self.gkpis.bal:SetData(AC.FormatMoney(ga.currentCopper), "")
            self.gkpis.inc:SetData("+" .. AC.FormatMoney(ga.totalIn), "")
            self.gkpis.exp:SetData("-" .. AC.FormatMoney(ga.totalOut), "")
            ClearPool(self.gPool)
            local gy = 0
            local maxAmt = 1
            for _, c in ipairs(ga.categories or {}) do
                maxAmt = math.max(maxAmt, c.income, c.expense)
            end
            for idx, c in ipairs(ga.categories or {}) do
                local bar = self.gPool[idx]
                if not bar then
                    bar = C.CreateHorizontalBarRow(self.gScroll.content, CONTENT_W - 36, false)
                    self.gPool[idx] = bar
                end
                bar:ClearAllPoints()
                bar:SetPoint("TOPLEFT", 0, -gy)
                bar:SetRow(c.label, AC.FormatSignedMoney(c.net), math.max(c.income, c.expense) / maxAmt, c.net >= 0 and "teal" or "red")
                bar:Show()
                gy = gy + 32
            end
            self.gScroll:SetContentHeight(math.max(10, gy))
        end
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

    -- Left Sidebar (192px)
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
    brand:SetText("无限服传承助手")
    brand:SetTextColor(0.96, 0.80, 0.42)

    f.rankSubText = sidebar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.rankSubText:SetPoint("TOPLEFT", 14, -37)
    f.rankSubText:SetWidth(SIDEBAR_W - 24)
    f.rankSubText:SetJustifyH("LEFT")
    f.rankSubText:SetWordWrap(false)
    f.rankSubText:SetTextColor(0.58, 0.52, 0.44)

    -- Character Box
    local charBtn = CreateFrame("Button", nil, sidebar, BackdropTemplateMixin and "BackdropTemplate" or nil)
    charBtn:SetSize(SIDEBAR_W - 22, 56)
    charBtn:SetPoint("TOPLEFT", 11, -58)
    C.ApplyBox(charBtn, { 0.10, 0.086, 0.070, 0.96 }, { 0.46, 0.36, 0.20, 0.85 }, 1)

    f.charNameText = charBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.charNameText:SetPoint("TOPLEFT", 10, -10)
    f.charNameText:SetWidth(134)
    f.charNameText:SetJustifyH("LEFT")
    f.charNameText:SetWordWrap(false)

    f.charArrow = charBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.charArrow:SetPoint("TOPRIGHT", -10, -11)
    f.charArrow:SetText("v")
    f.charArrow:SetTextColor(0.92, 0.76, 0.38)

    f.charMetaText = charBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.charMetaText:SetPoint("TOPLEFT", 10, -32)
    f.charMetaText:SetWidth(150)
    f.charMetaText:SetJustifyH("LEFT")
    f.charMetaText:SetWordWrap(false)
    f.charMetaText:SetTextColor(0.76, 0.66, 0.52)

    charBtn:SetScript("OnClick", function(s) ToggleCharacterDropdown(s) end)

    -- Primary Navigation (3 clean tabs; 战网家族 auto-hides when < 2 characters!)
    local navDefs = {
        { key = "catalog",   label = "传承图鉴", icon = "Interface\\Icons\\INV_Misc_Book_09" },
        { key = "footprint", label = "我的足迹", icon = "Interface\\Icons\\INV_Misc_Map_01" },
        { key = "family",    label = "战网家族", icon = "Interface\\Icons\\INV_Banner_03" },
    }
    for i, nd in ipairs(navDefs) do
        local nb = CreateFrame("Button", nil, sidebar, BackdropTemplateMixin and "BackdropTemplate" or nil)
        nb:SetSize(SIDEBAR_W - 20, 38)
        nb:SetPoint("TOPLEFT", 10, -132 - (i - 1) * 46)
        C.ApplyBox(nb, { 0.08, 0.07, 0.06, 0.0 }, { 0.30, 0.24, 0.16, 0.0 }, 1)

        nb.bar = nb:CreateTexture(nil, "OVERLAY")
        nb.bar:SetPoint("LEFT", 0, 0)
        nb.bar:SetSize(3, 24)
        nb.bar:SetColorTexture(0.95, 0.78, 0.38, 1)
        nb.bar:Hide()

        nb.icon = nb:CreateTexture(nil, "ARTWORK")
        nb.icon:SetSize(17, 17)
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

    -- Bottom Sidebar: Share Poster + More + Settings (zero dev jargon!)
    local posterBtn = C.CreatePillButton(sidebar, "★ 生成战报", SIDEBAR_W - 22, 34, function()
        if AC.ShowPoster then
            AC.ShowPoster(selectedCharKey)
        end
    end, true)
    posterBtn:SetPoint("BOTTOMLEFT", 11, 52)

    local moreBtn = C.CreatePillButton(sidebar, "更多", 81, 26, function()
        AC.OpenTab("more")
    end)
    moreBtn:SetPoint("BOTTOMLEFT", 11, 18)
    navButtons["more"] = moreBtn

    local cfgBtn = C.CreatePillButton(sidebar, "设置", 81, 26, function()
        if AC.OpenSettings then AC.OpenSettings() end
    end)
    cfgBtn:SetPoint("LEFT", moreBtn, "RIGHT", 8, 0)

    -- Top Headline Strip (ONLY 3 Numbers + ? Guide + × Close)
    local topStrip = C.CreateCard(f, CONTENT_W - 64, 44, C.COLORS.borderGold)
    topStrip:SetPoint("TOPLEFT", CONTENT_X, -12)

    f.statLegacy = topStrip:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.statLegacy:SetPoint("LEFT", 18, 0)
    f.statLegacy:SetTextColor(0.96, 0.80, 0.42)

    f.statExplore = topStrip:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.statExplore:SetPoint("CENTER", -10, 0)
    f.statExplore:SetTextColor(0.48, 0.88, 0.84)

    local sprintStatBtn = CreateFrame("Button", nil, topStrip)
    sprintStatBtn:SetSize(160, 32)
    sprintStatBtn:SetPoint("RIGHT", -12, 0)
    f.statSprint = sprintStatBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.statSprint:SetPoint("RIGHT", 0, 0)
    f.statSprint:SetTextColor(0.44, 0.89, 0.60)
    sprintStatBtn:SetScript("OnClick", function()
        catalogFilter = "sprint"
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

    views.catalog   = BuildCatalogView(contentHost)
    views.footprint = BuildFootprintView(contentHost)
    views.family    = BuildFamilyView(contentHost)
    views.more      = BuildMoreView(contentHost)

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
        activeTab = "catalog"
    end

    local db, isLive = AC.Analytics.GetCharacterDB(selectedCharKey)
    if db and db.meta then
        local cr, cg, cb = AC.GetClassColorRGB(db.meta.classToken)
        AC.uiFrame.charNameText:SetText(db.meta.name or "冒险者")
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

    local leg = AC.Analytics.GetAccountLegacyProgress("all")
    if leg and leg.summary then
        local s = leg.summary
        AC.uiFrame.rankSubText:SetText(string.format("%s · v%s", s.heritageRank, AC.VERSION))
        local legStr = s.total > 0 and string.format("★ 传承 %d/%d", s.completed, s.total) or string.format("★ 传承 %d", s.completed)
        local expStr = s.exploreTotal > 0 and string.format("◎ 探索 %d/%d", s.exploreCompleted, s.exploreTotal) or "◎ 探索 --"
        AC.uiFrame.statLegacy:SetText(legStr)
        AC.uiFrame.statExplore:SetText(expStr)
        AC.uiFrame.statSprint:SetText(string.format("▲ 快完成 %d 项", s.sprintCount or 0))
    end

    for _, key in ipairs({ "catalog", "footprint", "family" }) do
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
    if navButtons.more and navButtons.more.SetActive then
        navButtons.more:SetActive(activeTab == "more")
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
    if tabKey == "overview" or tabKey == "heritage_home" or tabKey == "heritage" or tabKey == "legacy" then
        tabKey = "catalog"
    elseif tabKey == "zones" then
        tabKey = "footprint"
    elseif tabKey == "chronicle" or tabKey == "gold" or tabKey == "notes" or tabKey == "wealth_notes" then
        moreSubTab = (tabKey == "chronicle" and "chronicle") or (tabKey == "gold" and "gold") or "notes"
        tabKey = "more"
    end
    if tabKey ~= "catalog" and tabKey ~= "footprint" and tabKey ~= "family" and tabKey ~= "more" then
        tabKey = "catalog"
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
