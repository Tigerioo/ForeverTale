-- ForeverTale: Classic Life Saga & Official Server Profile View (Extracted from UI/Views/ClassicViews.lua)
-- Houses Azeroth Life Stats, 34-Boss Dungeon Guide Wall, Dungeon Companions, Reputations & Professions, and Full Official Stats.

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local VV = AC.VisualViews
local CONTENT_W = VV.CONTENT_W
local ClearPool = VV.ClearPool
local FormatShortDate = VV.FormatShortDate
local AddCardHeader = VV.AddCardHeader

local function GetC()
    return AC.Charts
end

local Classic = AC.ClassicViews
if not Classic then
    Classic = {}
    AC.ClassicViews = Classic
end

local profileSubTab = "life"
local profileDeltaMode = "daily"
local profileBossFilter = "all"
local profileCompFilter = "all"
local profileRepFilter = "all"
local profileStatCatIdx = 0

function Classic.SetProfileSubTab(key)
    if key then profileSubTab = key end
end

local function AttachKPIBadge(kpi)
    local b = CreateFrame("Frame", nil, kpi)
    b:SetSize(64, 16)
    b:SetPoint("TOPRIGHT", -6, -6)
    GetC().ApplyBox(b, { 0.10, 0.24, 0.16, 0.90 }, { 0.34, 0.78, 0.50, 0.85 }, 1)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("CENTER", 0, 0)
    b.text:SetTextColor(0.46, 0.92, 0.64)
    local fp, _, ff = b.text:GetFont()
    if fp then b.text:SetFont(fp, 9.5, ff or "") end
    b:Hide()
    kpi.badge = b
    function kpi:SetBadge(txt, isAmber)
        if not txt or txt == "" then
            self.badge:Hide()
            return
        end
        self.badge.text:SetText(txt)
        local w = math.max(38, math.min(76, (self.badge.text:GetStringWidth() or 42) + 12))
        self.badge:SetWidth(w)
        if isAmber then
            self.badge:SetBackdropColor(0.24, 0.19, 0.09, 0.92)
            self.badge:SetBackdropBorderColor(0.84, 0.66, 0.28, 0.85)
            self.badge.text:SetTextColor(0.96, 0.82, 0.46)
        else
            self.badge:SetBackdropColor(0.09, 0.23, 0.15, 0.92)
            self.badge:SetBackdropBorderColor(0.32, 0.78, 0.50, 0.85)
            self.badge.text:SetTextColor(0.46, 0.92, 0.64)
        end
        self.badge:Show()
    end
end

local function CanEditRivals()
    return AC.charKey ~= nil and AC.GetSelectedCharKey() == AC.charKey
end

local function BuildProfileView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    v.kpis = {
        k1 = C.CreateKPICard(v, 206, 64, L["累计斩怪"],   C.COLORS.textGold, C.COLORS.borderGold),
        k2 = C.CreateKPICard(v, 206, 64, L["野外生存"],   C.COLORS.textTeal),
        k3 = C.CreateKPICard(v, 206, 64, L["战地补给"],   C.COLORS.textWarm),
        k4 = C.CreateKPICard(v, 206, 64, L["阵亡与副本"], C.COLORS.textRed),
    }
    v.kpis.k1:SetPoint("TOPLEFT", 0, 0)
    v.kpis.k2:SetPoint("TOPLEFT", 216, 0)
    v.kpis.k3:SetPoint("TOPLEFT", 432, 0)
    v.kpis.k4:SetPoint("TOPLEFT", 648, 0)
    AttachKPIBadge(v.kpis.k1)
    AttachKPIBadge(v.kpis.k2)
    AttachKPIBadge(v.kpis.k3)
    AttachKPIBadge(v.kpis.k4)

    -- Left Section Title + Inline Switcher for Achievements > Life Stats (生活细节墙 | 官方全统计)
    v.subBtns = {}
    v.sectionTitle = v:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.sectionTitle:SetPoint("TOPLEFT", 2, -77)
    v.sectionTitle:SetWidth(380)
    v.sectionTitle:SetJustifyH("LEFT")
    v.sectionTitle:SetWordWrap(false)
    v.sectionTitle:SetTextColor(0.98, 0.84, 0.46)

    v.statsSwitchBar = CreateFrame("Frame", nil, v)
    v.statsSwitchBar:SetSize(210, 24)
    v.statsSwitchBar:SetPoint("TOPLEFT", 0, -72)
    v.statsSwitchBtns = {}
    local sbLife = C.CreatePillButton(v.statsSwitchBar, L["生活细节墙"], 92, 24, function()
        profileSubTab = "life"
        v:Refresh()
    end)
    sbLife:SetPoint("LEFT", 0, 0)
    local sbAll = C.CreatePillButton(v.statsSwitchBar, L["暴雪官方统计"], 104, 24, function()
        profileSubTab = "allstats"
        v:Refresh()
    end)
    sbAll:SetPoint("LEFT", 98, 0)
    v.statsSwitchBtns.life = sbLife
    v.statsSwitchBtns.allstats = sbAll
    v.statsSwitchBar:Hide()

    -- Right Bar A: Delta Mode + Refresh (for Life & AllStats)
    v.deltaBar = CreateFrame("Frame", nil, v)
    v.deltaBar:SetSize(210, 24)
    v.deltaBar:SetPoint("TOPRIGHT", 0, -72)
    v.deltaBtns = {}
    local dDaily = C.CreatePillButton(v.deltaBar, L["今日"], 58, 24, function()
        profileDeltaMode = "daily"
        v:Refresh()
    end)
    dDaily:SetPoint("RIGHT", -122, 0)
    v.deltaBtns.daily = dDaily
    local dLevel = C.CreatePillButton(v.deltaBar, L["本级"], 58, 24, function()
        profileDeltaMode = "level"
        v:Refresh()
    end)
    dLevel:SetPoint("RIGHT", -58, 0)
    v.deltaBtns.level = dLevel
    local refBtn1 = C.CreatePillButton(v.deltaBar, L["刷新"], 52, 24, function()
        if AC.Profile then AC.Profile.ScanAll() end
        v:Refresh()
    end)
    refBtn1:SetPoint("RIGHT", 0, 0)

    -- Right Bar B: Boss Wall Filter (chained right-to-left so dynamic pill widths NEVER collide!)
    v.bossFilterBar = CreateFrame("Frame", nil, v)
    v.bossFilterBar:SetSize(610, 24)
    v.bossFilterBar:SetPoint("TOPRIGHT", 0, -72)
    v.bossFilterBtns = {}
    local bossGuideBtn = C.CreatePillButton(v.bossFilterBar, L["★ 任务指引"], 82, 24, function()
        if AC.Drill then AC.Drill.Push("adventure_guide", { tab = "quests" }, L["冒险指引中心"]) end
    end, true)
    bossGuideBtn:SetPoint("RIGHT", 0, 0)

    local bfDefs = {
        { key = "todo",    label = L["待征战"],     w = 68 },
        { key = "done",    label = L["已通关"],     w = 68 },
        { key = "forever", label = L["无限新本"],   w = 84 },
        { key = "all",     label = L["全部"],       w = 62 },
        { key = "fit",     label = L["★ 当前适龄"], w = 92, accent = true },
    }
    local prevAnchor = bossGuideBtn
    for i, bf in ipairs(bfDefs) do
        local fb = C.CreatePillButton(v.bossFilterBar, bf.label, bf.w, 24, function()
            profileBossFilter = bf.key
            if v.bossScroll and v.bossScroll.ResetScroll then v.bossScroll:ResetScroll() end
            v:Refresh()
        end, bf.accent)
        fb._minW = bf.w
        fb:SetPoint("RIGHT", prevAnchor, "LEFT", i == 1 and -8 or -5, 0)
        v.bossFilterBtns[bf.key] = fb
        prevAnchor = fb
    end

    -- Right Bar C: Reputation Filter + Refresh
    v.repFilterBar = CreateFrame("Frame", nil, v)
    v.repFilterBar:SetSize(236, 24)
    v.repFilterBar:SetPoint("TOPRIGHT", 0, -72)
    v.repFilterBtns = {}
    local rfDefs = {
        { key = "all",     label = L["全部"],   w = 50 },
        { key = "high",    label = L["尊敬+"],  w = 60 },
        { key = "exalted", label = L["崇拜"],   w = 50 },
    }
    local rx = 8
    for _, rf in ipairs(rfDefs) do
        local fb = C.CreatePillButton(v.repFilterBar, rf.label, rf.w, 24, function()
            profileRepFilter = rf.key
            v:Refresh()
        end)
        fb:SetPoint("LEFT", rx, 0)
        v.repFilterBtns[rf.key] = fb
        rx = rx + rf.w + 6
    end
    local refBtn2 = C.CreatePillButton(v.repFilterBar, L["刷新"], 48, 24, function()
        if AC.Profile then AC.Profile.ScanAll() end
        v:Refresh()
    end)
    refBtn2:SetPoint("RIGHT", 0, 0)

    -- Right Bar D: Rivals Actions (+ Target, + Manual, Preview Alert)
    v.rivalActionBar = CreateFrame("Frame", nil, v)
    v.rivalActionBar:SetSize(236, 24)
    v.rivalActionBar:SetPoint("TOPRIGHT", 0, -72)
    local rTargetBtn = C.CreatePillButton(v.rivalActionBar, L["+ 记目标"], 72, 24, function()
        if CanEditRivals() and AC.Rivals then AC.Rivals.AddManual() end
    end)
    rTargetBtn:SetPoint("LEFT", 0, 0)
    local rManualBtn = C.CreatePillButton(v.rivalActionBar, L["+ 手动记仇"], 80, 24, function()
        if CanEditRivals() and AC.Dialogs and AC.Dialogs.ShowAddRival then AC.Dialogs.ShowAddRival() end
    end)
    rManualBtn:SetPoint("LEFT", 76, 0)
    local rTestBtn = C.CreatePillButton(v.rivalActionBar, L["预览预警"], 74, 24, function()
        if AC.Alerts then AC.Alerts.RunTest("rival") end
    end)
    rTestBtn:SetPoint("RIGHT", 0, 0)

    -- Right Bar E: Companions Filter + Reunion Preview
    v.compFilterBar = CreateFrame("Frame", nil, v)
    v.compFilterBar:SetSize(202, 24)
    v.compFilterBar:SetPoint("TOPRIGHT", 0, -72)
    v.compFilterBtns = {}
    local cfDefs = {
        { key = "all",     label = L["全部"],   w = 54 },
        { key = "dungeon", label = L["仅副本"], w = 64 },
    }
    local cfx = 0
    for _, cf in ipairs(cfDefs) do
        local fb = C.CreatePillButton(v.compFilterBar, cf.label, cf.w, 24, function()
            profileCompFilter = cf.key
            v:Refresh()
        end)
        fb:SetPoint("LEFT", cfx, 0)
        v.compFilterBtns[cf.key] = fb
        cfx = cfx + cf.w + 6
    end
    local compTestBtn = C.CreatePillButton(v.compFilterBar, L["预览重逢"], 72, 24, function()
        if AC.Companions and AC.Companions.PreviewReunion then
            AC.Companions.PreviewReunion()
        end
    end)
    compTestBtn:SetPoint("RIGHT", 0, 0)

    -- SUB 1: 生活志 (Left 344px + Right 498px = 854, h = 496 => 104 + 496 = 600)
    local pLife = CreateFrame("Frame", nil, v)
    pLife:SetPoint("TOPLEFT", 0, -104)
    pLife:SetSize(CONTENT_W, 496)

    local wealthCard = C.CreateCard(pLife, 344, 496)
    wealthCard:SetPoint("TOPLEFT", 0, 0)
    local wTitle
    wTitle, v.wealthHint = AddCardHeader(wealthCard, L["生涯生存与战斗概览"], "", C.COLORS.textGold)
    wTitle:SetWidth(280)
    wTitle:SetJustifyH("LEFT")
    wTitle:SetWordWrap(false)
    v.wealthBars = {}
    for i = 1, 4 do
        local bar = C.CreateHorizontalBarRow(wealthCard, 320, false)
        bar:SetPoint("TOPLEFT", 12, -38 - (i - 1) * 44)
        v.wealthBars[i] = bar
    end
    local wDiv = wealthCard:CreateTexture(nil, "ARTWORK")
    wDiv:SetPoint("TOPLEFT", 12, -220)
    wDiv:SetPoint("TOPRIGHT", -12, -220)
    wDiv:SetHeight(1)
    wDiv:SetColorTexture(0.32, 0.26, 0.18, 0.70)

    v.wealthKVs = {}
    local kvCoords = {
        { 12, -236 }, { 176, -236 },
        { 12, -332 }, { 176, -332 },
    }
    for i = 1, 4 do
        local box = CreateFrame("Frame", nil, wealthCard)
        box:SetSize(156, 84)
        box:SetPoint("TOPLEFT", kvCoords[i][1], kvCoords[i][2])
        C.ApplyBox(box, { 0.075, 0.068, 0.058, 0.96 }, { 0.26, 0.21, 0.15, 0.85 }, 1)
        box.k = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        box.k:SetPoint("TOPLEFT", 10, -12)
        box.k:SetWidth(136)
        box.k:SetJustifyH("LEFT")
        box.k:SetWordWrap(false)
        box.k:SetTextColor(0.58, 0.53, 0.45)
        box.v = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        box.v:SetPoint("BOTTOMLEFT", 10, 14)
        box.v:SetWidth(136)
        box.v:SetJustifyH("LEFT")
        box.v:SetWordWrap(false)
        box.v:SetTextColor(0.95, 0.82, 0.48)
        v.wealthKVs[i] = box
    end

    local lifeCard = C.CreateCard(pLife, 498, 496, C.COLORS.borderGold)
    lifeCard:SetPoint("TOPLEFT", 356, 0)
    AddCardHeader(lifeCard, L["艾泽拉斯生活细节墙"], L["服务器永久保留"], C.COLORS.textGold)
    v.lifeScroll = C.CreateScrollArea(lifeCard, 478, 450)
    v.lifeScroll:SetPoint("TOPLEFT", 10, -34)
    v.lifePool = {}

    -- SUB 2: 副本首领墙 (34 Official Dungeon & Raid Bosses in full-width 3-Col Grid)
    local pBosses = CreateFrame("Frame", nil, v)
    pBosses:SetPoint("TOPLEFT", 0, -104)
    pBosses:SetSize(CONTENT_W, 496)

    local bossCard = C.CreateCard(pBosses, CONTENT_W, 496, C.COLORS.borderGold)
    bossCard:SetPoint("TOPLEFT", 0, 0)
    AddCardHeader(bossCard, L["按推荐等级分层"], L["绿字 = 当前适龄 · 青条 = 无限新本 · 点击看攻略"], C.COLORS.textGold)
    local bTrack = bossCard:CreateTexture(nil, "BACKGROUND")
    bTrack:SetPoint("TOPLEFT", 12, -32)
    bTrack:SetSize(CONTENT_W - 24, 6)
    bTrack:SetColorTexture(0.16, 0.14, 0.11, 1)
    v.bossProgFill = bossCard:CreateTexture(nil, "ARTWORK")
    v.bossProgFill:SetPoint("TOPLEFT", 12, -32)
    v.bossProgFill:SetSize(1, 6)
    v.bossProgFill:SetColorTexture(0.92, 0.74, 0.32, 1)

    v.bossScroll = C.CreateScrollArea(bossCard, CONTENT_W - 20, 442)
    v.bossScroll:SetPoint("TOPLEFT", 10, -44)
    v.bossTierPool = {}
    v.bossPool = {}
    v.bossEmpty = v.bossScroll.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.bossEmpty:SetPoint("TOP", 0, -48)
    v.bossEmpty:SetWidth(520)
    v.bossEmpty:SetJustifyH("CENTER")
    v.bossEmpty:SetTextColor(0.62, 0.56, 0.48)
    v.bossEmpty:Hide()

    -- SUB 3: 声望与专业 (Left 452 + Right 390 = 854, h = 496)
    local pReprof = CreateFrame("Frame", nil, v)
    pReprof:SetPoint("TOPLEFT", 0, -104)
    pReprof:SetSize(CONTENT_W, 496)

    local repCard = C.CreateCard(pReprof, 452, 496, C.COLORS.borderGold)
    repCard:SetPoint("TOPLEFT", 0, 0)
    _, v.repHint = AddCardHeader(repCard, L["全艾泽拉斯阵营声望谱"], "", C.COLORS.textGold)
    v.repScroll = C.CreateScrollArea(repCard, 432, 450)
    v.repScroll:SetPoint("TOPLEFT", 10, -34)
    v.repPool = {}

    local profCard = C.CreateCard(pReprof, 390, 496)
    profCard:SetPoint("TOPLEFT", 464, 0)
    _, v.profHint = AddCardHeader(profCard, L["专业技能与官方配方"], L["服务器直读配方数"])
    v.profScroll = C.CreateScrollArea(profCard, 370, 356)
    v.profScroll:SetPoint("TOPLEFT", 10, -34)
    v.profPool = {}

    local pvpMini = CreateFrame("Frame", nil, profCard)
    pvpMini:SetPoint("BOTTOMLEFT", 12, 12)
    pvpMini:SetSize(366, 82)
    C.ApplyBox(pvpMini, { 0.08, 0.072, 0.062, 0.96 }, { 0.42, 0.34, 0.20, 0.85 }, 1)
    v.pvpMiniTitle = pvpMini:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.pvpMiniTitle:SetPoint("TOPLEFT", 10, -8)
    v.pvpMiniTitle:SetTextColor(0.95, 0.80, 0.45)
    v.pvpMiniTitle:SetText(L["副业采集与分解"])
    v.pvpMiniLine1 = pvpMini:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.pvpMiniLine1:SetPoint("TOPLEFT", 10, -32)
    v.pvpMiniLine1:SetWidth(346)
    v.pvpMiniLine1:SetJustifyH("LEFT")
    v.pvpMiniLine1:SetWordWrap(false)
    v.pvpMiniLine1:SetTextColor(0.88, 0.84, 0.76)
    v.pvpMiniLine2 = pvpMini:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.pvpMiniLine2:SetPoint("TOPLEFT", 10, -54)
    v.pvpMiniLine2:SetWidth(346)
    v.pvpMiniLine2:SetJustifyH("LEFT")
    v.pvpMiniLine2:SetWordWrap(false)
    v.pvpMiniLine2:SetTextColor(0.56, 0.88, 0.82)

    -- SUB 4: 全部官方统计
    local pAll = CreateFrame("Frame", nil, v)
    pAll:SetPoint("TOPLEFT", 0, -104)
    pAll:SetSize(CONTENT_W, 496)

    local statCard = C.CreateCard(pAll, CONTENT_W, 496)
    statCard:SetPoint("TOPLEFT", 0, 0)
    v.statHeaderTitle, v.statHint = AddCardHeader(statCard, L["暴雪官方生涯总计"], "")
    v.statCatBtn = C.CreatePillButton(statCard, L["分类：全部"], 136, 22, function()
        local ins = AC.Profile and AC.Profile.GetCareerInsights(AC.GetSelectedCharKey(), profileDeltaMode)
        local nCats = ins and #(ins.categories or {}) or 0
        if nCats > 0 then
            profileStatCatIdx = (profileStatCatIdx + 1) % (nCats + 1)
        else
            profileStatCatIdx = 0
        end
        v:Refresh()
    end)
    v.statCatBtn:SetPoint("TOPRIGHT", -12, -8)
    v.statHint:ClearAllPoints()
    v.statHint:SetPoint("RIGHT", v.statCatBtn, "LEFT", -10, 0)

    v.statScroll = C.CreateScrollArea(statCard, CONTENT_W - 20, 448)
    v.statScroll:SetPoint("TOPLEFT", 10, -38)
    v.statPool = {}

    -- SUB 5: 江湖恩怨录
    local pRivals = CreateFrame("Frame", nil, v)
    pRivals:SetPoint("TOPLEFT", 0, -104)
    pRivals:SetSize(CONTENT_W, 496)

    local rivalsCard = C.CreateCard(pRivals, CONTENT_W, 496, { 0.72, 0.24, 0.22, 0.88 })
    rivalsCard:SetPoint("TOPLEFT", 0, 0)
    _, v.rivalsHint = AddCardHeader(rivalsCard, L["江湖恩怨录 · 敌对阵营宿敌"], "", { 0.98, 0.48, 0.42 })
    v.rivalsScroll = C.CreateScrollArea(rivalsCard, CONTENT_W - 20, 450)
    v.rivalsScroll:SetPoint("TOPLEFT", 10, -34)
    v.rivalsPool = {}

    -- SUB 6: 同行战友录
    local pCompanions = CreateFrame("Frame", nil, v)
    pCompanions:SetPoint("TOPLEFT", 0, -104)
    pCompanions:SetSize(CONTENT_W, 496)

    local compCard = C.CreateCard(pCompanions, CONTENT_W, 496, { 0.26, 0.62, 0.58, 0.88 })
    compCard:SetPoint("TOPLEFT", 0, 0)
    _, v.compHint = AddCardHeader(compCard, L["同行战友录 · 副本与组队故人"], "", C.COLORS.textTeal)
    v.compScroll = C.CreateScrollArea(compCard, CONTENT_W - 20, 450)
    v.compScroll:SetPoint("TOPLEFT", 10, -34)
    v.compPool = {}

    v.subPanels = { life = pLife, bosses = pBosses, companions = pCompanions, rivals = pRivals, reprof = pReprof, allstats = pAll }

    function v:SetSubMode(mode, skipRefresh)
        if mode and v.subPanels[mode] then
            profileSubTab = mode
        end
        if not skipRefresh then
            self:Refresh()
        end
    end

    function v:Refresh()
        if not AC.Profile then return end
        local data = AC.Profile.GetSummary(AC.GetSelectedCharKey())
        local ins = AC.Profile.GetCareerInsights(AC.GetSelectedCharKey(), profileDeltaMode)
        local dPrefix = (profileDeltaMode == "level") and L["本级 +"] or L["今日 +"]

        local compSummary = (AC.Companions and AC.Companions.GetList)
            and AC.Companions.GetList(AC.GetSelectedCharKey(), profileCompFilter)
            or { list = {}, totalCount = 0, dungeonAllyCount = 0, totalRuns = 0, totalBosses = 0 }
        local rivalList, rivalAvenged = {}, 0
        if AC.Rivals and AC.Rivals.GetList then
            rivalList, rivalAvenged = AC.Rivals.GetList(AC.GetSelectedCharKey())
        end
        local isStatsTab = (profileSubTab == "life" or profileSubTab == "allstats")
        if self.statsSwitchBar then
            self.statsSwitchBar:SetShown(isStatsTab)
            if self.statsSwitchBtns.life then self.statsSwitchBtns.life:SetActive(profileSubTab == "life") end
            if self.statsSwitchBtns.allstats then self.statsSwitchBtns.allstats:SetActive(profileSubTab == "allstats") end
        end
        if self.sectionTitle then
            self.sectionTitle:SetShown(not isStatsTab)
            if profileSubTab == "bosses" then
                self.sectionTitle:SetWidth(240)
                self.sectionTitle:SetText(string.format(L["◆ 副本指南 (Lv.%d)"], ins.playerLevel or 1))
            elseif profileSubTab == "companions" then
                self.sectionTitle:SetWidth(380)
                self.sectionTitle:SetText(compSummary.totalCount > 0
                    and string.format(L["◆ 同行副本战友录 (%d)"], compSummary.totalCount)
                    or L["◆ 同行副本战友录"])
            elseif profileSubTab == "rivals" then
                self.sectionTitle:SetWidth(380)
                self.sectionTitle:SetText(#rivalList > 0
                    and string.format(L["◆ PvP 江湖恩怨录 (%d)"], #rivalList)
                    or L["◆ PvP 江湖恩怨录"])
            elseif profileSubTab == "reprof" then
                self.sectionTitle:SetWidth(380)
                self.sectionTitle:SetText(L["◆ 阵营声望与商业专业"])
            end
        end

        -- Contextual Top 4 KPIs (Boss Wall + Lockout Window | Companions | PvP Rivals | Reputation & Professions | Career Life)
        if self.kpis.k3 and self.kpis.k3.SetClickable then
            self.kpis.k3:SetClickable(nil)
        end
        if profileSubTab == "bosses" then
            local pct = (ins.bossTotal or 0) > 0 and math.floor(((ins.bossCleared or 0) / ins.bossTotal) * 100 + 0.5) or 0
            self.kpis.k1.title:SetText(L["副本首领通关"])
            self.kpis.k1:SetData(string.format("%d / %d", ins.bossCleared or 0, ins.bossTotal or 0),
                string.format(L["经典 %d/%d · 新本 %d/%d"], ins.classicCleared or 0, ins.classicTotal or 0, ins.foreverCleared or 0, ins.foreverTotal or 0))
            self.kpis.k1:SetBadge(string.format("%d%%", pct), false)

            local win = (AC.LiveScene and AC.LiveScene.GetInstanceWindow) and AC.LiveScene.GetInstanceWindow() or nil
            self.kpis.k2.title:SetText(L["爆本窗口"])
            if win then
                self.kpis.k2:SetData(string.format("%d/%d · %d/%d", win.inHour, win.maxHour, win.inDay, win.maxDay),
                    string.format(L["5人本 %d次 · 阵亡 %d次"], ins.dungEnters or 0, ins.dungDeaths or 0))
                if win.isLocked then
                    self.kpis.k2:SetBadge(L["等 "] .. AC.FormatShortDuration(win.waitSec), true)
                elseif win.isWarning then
                    self.kpis.k2:SetBadge(L["剩1席"], true)
                else
                    self.kpis.k2:SetBadge(L["安全"], false)
                end
            else
                self.kpis.k2:SetData(string.format(L["%d 次"], ins.dungEnters or 0),
                    string.format(L["副本阵亡 %d 次"], ins.dungDeaths or 0))
                self.kpis.k2:SetBadge(nil)
            end

            local pLv = ins.playerLevel or 1
            local fitCnt = ins.fitBossCount or 0
            local fitTodo = ins.fitTodoCount or 0
            local samples = ins.fitSampleNames or {}
            self.kpis.k3.title:SetText(string.format(L["当前 Lv.%d 适龄"], pLv))
            if fitCnt > 0 then
                self.kpis.k3:SetData(string.format(L["%d 项推荐"], fitCnt),
                    #samples > 0 and table.concat(samples, " · ") or L["点击筛选当前适龄副本"])
                self.kpis.k3:SetBadge(fitTodo > 0 and string.format(L["待通 %d"], fitTodo) or L["已全通"], fitTodo > 0)
                if self.kpis.k3.SetClickable then
                    self.kpis.k3:SetClickable(function()
                        profileBossFilter = (profileBossFilter == "fit") and "all" or "fit"
                        if v.bossScroll and v.bossScroll.ResetScroll then v.bossScroll:ResetScroll() end
                        v:Refresh()
                    end, L["点击一键筛选当前等级适龄副本"])
                end
            else
                self.kpis.k3:SetData(L["Lv.13 起步"], L["首座副本：领主大厅 / 怒焰裂谷"])
                self.kpis.k3:SetBadge(nil)
            end

            self.kpis.k4.title:SetText(L["无限服新首领"])
            self.kpis.k4:SetData(string.format("%d / %d", ins.foreverCleared or 0, ins.foreverTotal or 0),
                L["9 座新 5 人本 + 2 团本"])
            self.kpis.k4:SetBadge(nil)
        elseif profileSubTab == "reprof" then
            local reps = data.reputations or {}
            local exaltedCnt, reveredCnt = 0, 0
            for _, r in ipairs(reps) do
                if (r.standing or 0) >= 8 then exaltedCnt = exaltedCnt + 1
                elseif (r.standing or 0) >= 7 then reveredCnt = reveredCnt + 1 end
            end
            local profs = data.professions or {}
            local primaryNames, totalRecipes = {}, 0
            for _, pr in ipairs(profs) do
                totalRecipes = totalRecipes + (pr.recipesKnown or 0)
                if pr.isPrimary then
                    table.insert(primaryNames, string.format("%s %d", pr.name or "", pr.rank or 0))
                end
            end

            self.kpis.k1.title:SetText(L["阵营声望建档"])
            self.kpis.k1:SetData(string.format(L["%d 阵营"], #reps),
                string.format(L["崇拜 %d · 崇敬 %d"], exaltedCnt, reveredCnt))
            self.kpis.k1:SetBadge(nil)

            self.kpis.k2.title:SetText(L["崇拜满级"])
            self.kpis.k2:SetData(string.format(L["%d 个"], exaltedCnt), L["声望崇拜最高荣耀"])
            self.kpis.k2:SetBadge(exaltedCnt > 0 and "★" or nil, true)

            self.kpis.k3.title:SetText(L["商业专业"])
            self.kpis.k3:SetData(string.format(L["%d 项技能"], #profs),
                #primaryNames > 0 and table.concat(primaryNames, " · ") or L["主副商业技能追踪"])
            self.kpis.k3:SetBadge(nil)

            self.kpis.k4.title:SetText(L["配方与副业"])
            self.kpis.k4:SetData(string.format(L["%d 配方"], totalRecipes),
                string.format(L["分解 %d · 钓鱼 %d"], ins.disenchantCount or 0, ins.fishCaught or 0))
            self.kpis.k4:SetBadge(nil)
        elseif profileSubTab == "rivals" then
            local pendingCnt, totalRevKills = 0, 0
            for _, rv in ipairs(rivalList) do
                totalRevKills = totalRevKills + (rv.kills or 0)
                if (rv.deaths or 0) > 0 and (rv.kills or 0) == 0 then
                    pendingCnt = pendingCnt + 1
                end
            end
            local pvp = data.pvp or {}
            local pvpRankDisp = (pvp.rankName and pvp.rankName ~= "" and pvp.rankName ~= "无军衔" and pvp.rankName ~= "Unranked") and pvp.rankName or L["无军衔"]

            self.kpis.k1.title:SetText(L["江湖宿敌"])
            self.kpis.k1:SetData(string.format(L["%d 人"], #rivalList),
                pendingCnt > 0 and string.format(L["待雪耻 %d 人"], pendingCnt) or L["全屏预警已就绪"])
            self.kpis.k1:SetBadge(AC.GetSetting("alertRivalRadar") and L["雷达开启"] or L["雷达关闭"], not AC.GetSetting("alertRivalRadar"))

            self.kpis.k2.title:SetText(L["狭路雪耻"])
            self.kpis.k2:SetData(string.format(L["%d 次"], totalRevKills),
                string.format(L["已反杀 %d 名（含组队）"], rivalAvenged or 0))
            self.kpis.k2:SetBadge(nil)

            self.kpis.k3.title:SetText(L["终身荣誉击杀"])
            self.kpis.k3:SetData(tostring(pvp.lifetimeHK or 0),
                string.format(L["今日 %d · 昨日 %d"], pvp.todayHK or 0, pvp.yesterdayHK or 0))
            self.kpis.k3:SetBadge(nil)

            self.kpis.k4.title:SetText(L["PvP 军衔"])
            self.kpis.k4:SetData(pvpRankDisp, L["仅野外生效 · 30秒冷却预警"])
            self.kpis.k4:SetBadge(nil)
        elseif profileSubTab == "companions" then
            local reunionOn = AC.GetSetting("alertCompanionReunion") ~= false
            self.kpis.k1.title:SetText(L["同行战友"])
            self.kpis.k1:SetData(string.format(L["%d 人"], compSummary.totalCount or 0),
                string.format(L["副本战友 %d 人"], compSummary.dungeonAllyCount or 0))
            self.kpis.k1:SetBadge(reunionOn and L["重逢提醒开"] or L["提醒关闭"], not reunionOn)

            self.kpis.k2.title:SetText(L["并肩副本"])
            self.kpis.k2:SetData(string.format(L["%d 次"], compSummary.totalRuns or 0),
                string.format(L["共击败 %d 位首领"], compSummary.totalBosses or 0))
            self.kpis.k2:SetBadge(nil)

            local topA = compSummary.topCompanion
            self.kpis.k3.title:SetText(L["最长陪伴"])
            if topA then
                self.kpis.k3:SetData(topA.name or "--",
                    string.format(L["共 %s · %s"], AC.FormatShortDuration(topA.seconds or 0), topA.className ~= "" and topA.className or L["战友"]))
            else
                self.kpis.k3:SetData("--", L["下本或组队后自动建档"])
            end
            self.kpis.k3:SetBadge(nil)

            local latA = compSummary.latestDungeonAlly
            self.kpis.k4.title:SetText(L["最近同行"])
            if latA then
                local refAt = (latA.lastDungeonAt and latA.lastDungeonAt > 0) and latA.lastDungeonAt or (latA.lastSeen or 0)
                local place = (latA.lastDungeon ~= "" and latA.lastDungeon) or (latA.lastZone ~= "" and latA.lastZone) or L["艾泽拉斯"]
                local ago = (AC.Companions and AC.Companions.FormatRelativeAgo) and AC.Companions.FormatRelativeAgo(AC.Now(), refAt) or ""
                self.kpis.k4:SetData(place, string.format("%s · %s", latA.name or "", ago))
            else
                self.kpis.k4:SetData("--", L["跨月再遇自动提醒"])
            end
            self.kpis.k4:SetBadge(nil)
        else
            self.kpis.k1.title:SetText(L["累计斩怪"])
            self.kpis.k1:SetData(tostring(ins.mobsKilled or 0),
                (ins.topMobType ~= "")
                    and string.format(L["最常打: %s"], ins.topMobType)
                    or string.format(L["小动物 %d 只"], ins.critters or 0))
            self.kpis.k1:SetBadge((ins.mobsDelta or 0) > 0 and (dPrefix .. tostring(ins.mobsDelta)) or nil, false)

            self.kpis.k2.title:SetText(L["野外生存"])
            self.kpis.k2:SetData(string.format(L["露营 %d 次"], ins.camps or 0),
                string.format(L["炉石 %d · 坐鸟 %d"], ins.hearth or 0, ins.flights or 0))
            self.kpis.k2:SetBadge((ins.campsDelta or 0) > 0 and (dPrefix .. tostring(ins.campsDelta)) or nil, false)

            self.kpis.k3.title:SetText(L["战地补给"])
            self.kpis.k3:SetData(string.format(L["绷带 %d 卷"], ins.bandages or 0),
                string.format(L["食物 %d · 红药 %d"], ins.food or 0, ins.healPots or 0))
            self.kpis.k3:SetBadge((ins.bandagesDelta or 0) > 0 and (dPrefix .. tostring(ins.bandagesDelta)) or nil, true)

            self.kpis.k4.title:SetText(L["阵亡与副本"])
            self.kpis.k4:SetData(string.format(L["阵亡 %d 次"], ins.deathsTotal or 0),
                string.format(L["溺水 %d · 5人本 %d次"], ins.drownDeaths or 0, ins.dungEnters or 0))
            self.kpis.k4:SetBadge((ins.bossTotal or 0) > 0 and string.format(L["首领 %d/%d"], ins.bossCleared or 0, ins.bossTotal) or nil, true)
        end

        for k, b in pairs(self.subBtns) do b:SetActive(k == profileSubTab) end
        for k, p in pairs(self.subPanels) do p:SetShown(k == profileSubTab) end
        self.deltaBar:SetShown(profileSubTab == "life" or profileSubTab == "allstats")
        self.bossFilterBar:SetShown(profileSubTab == "bosses")
        self.repFilterBar:SetShown(profileSubTab == "reprof")
        self.rivalActionBar:SetShown(profileSubTab == "rivals" and CanEditRivals())
        self.compFilterBar:SetShown(profileSubTab == "companions")
        for k, fb in pairs(self.compFilterBtns) do fb:SetActive(k == profileCompFilter) end
        for k, db in pairs(self.deltaBtns) do db:SetActive(k == profileDeltaMode) end

        if profileSubTab == "life" then
            self.wealthHint:SetText("")
            local lifeBarsData = {
                { label = L["累计斩怪"], val = ins.mobsKilled or 0, unit = L[" 只"], accent = "gold" },
                { label = L["食物与饮水"], val = (ins.food or 0) + (ins.drinks or 0), unit = L[" 次"], accent = "teal" },
                { label = L["绷带与露营"], val = (ins.bandages or 0) + (ins.camps or 0), unit = L[" 次"], accent = "blue" },
                { label = L["冒险阵亡"], val = ins.deathsTotal or 0, unit = L[" 次"], accent = "red" },
            }
            local maxB = 1
            for _, lb in ipairs(lifeBarsData) do maxB = math.max(maxB, lb.val or 0) end
            for i = 1, 4 do
                local lb = lifeBarsData[i]
                local bar = self.wealthBars[i]
                bar:SetRow(lb.label, tostring(lb.val) .. lb.unit, math.min(1, (lb.val or 0) / maxB), lb.accent)
                bar:Show()
            end
            local kvData = {
                { L["最常斩杀生物"], (ins.topMobType and ins.topMobType ~= "") and ins.topMobType or L["统计中"], true },
                { L["炉石与航旅"],   string.format(L["炉石 %d · 坐鸟 %d"], ins.hearth or 0, ins.flights or 0), false },
                { L["小动物与溺水"], string.format(L["小动物 %d · 溺水 %d"], ins.critters or 0, ins.drownDeaths or 0), false },
                { L["副本与首领"],   string.format(L["5人本 %d · 首领 %d"], ins.dungEnters or 0, ins.bossCleared or 0), true },
            }
            for i = 1, 4 do
                local box = self.wealthKVs[i]
                box.k:SetText(kvData[i][1])
                box.v:SetText(kvData[i][2])
                if kvData[i][3] then
                    box.v:SetTextColor(0.95, 0.80, 0.45)
                else
                    box.v:SetTextColor(0.88, 0.85, 0.78)
                end
            end

            ClearPool(self.lifePool)
            local ly = 0
            for idx, item in ipairs(ins.lifeWall or {}) do
                local row = self.lifePool[idx]
                if not row then
                    row = CreateFrame("Frame", nil, self.lifeScroll.content)
                    row:SetSize(460, 52)
                    row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.title:SetPoint("TOPLEFT", 10, -8)
                    row.title:SetWidth(330)
                    row.title:SetJustifyH("LEFT")
                    row.title:SetWordWrap(false)
                    row.desc = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.desc:SetPoint("TOPLEFT", 10, -28)
                    row.desc:SetWidth(330)
                    row.desc:SetJustifyH("LEFT")
                    row.desc:SetWordWrap(false)
                    row.desc:SetTextColor(0.58, 0.54, 0.46)
                    row.val = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.val:SetPoint("TOPRIGHT", -10, -7)
                    row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.tag:SetPoint("BOTTOMRIGHT", -10, 8)
                    self.lifePool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -ly)
                if item.highlight then
                    C.ApplyBox(row, { 0.12, 0.10, 0.075, 0.96 }, { 0.54, 0.42, 0.22, 0.90 }, 1)
                else
                    C.ApplyBox(row, { 0.085, 0.078, 0.068, 0.92 }, { 0.25, 0.21, 0.15, 0.72 }, 1)
                end
                row.title:SetText(item.title or "")
                row.title:SetTextColor(0.95, 0.91, 0.82)
                row.desc:SetText(item.desc or "")
                row.val:SetText(item.valueText or "")
                if item.accent == "teal" then
                    row.val:SetTextColor(0.45, 0.88, 0.84)
                elseif item.accent == "red" then
                    row.val:SetTextColor(0.94, 0.54, 0.48)
                else
                    row.val:SetTextColor(0.96, 0.82, 0.46)
                end
                if (item.delta or 0) > 0 then
                    row.tag:SetText(dPrefix .. tostring(item.delta))
                    row.tag:SetTextColor(0.46, 0.92, 0.64)
                else
                    row.tag:SetText(item.tagText or "")
                    row.tag:SetTextColor(0.76, 0.68, 0.52)
                end
                row:Show()
                ly = ly + 58
            end
            self.lifeScroll:SetContentHeight(math.max(10, ly))

        elseif profileSubTab == "bosses" then
            local allB = ins.bosses or {}
            local doneCnt = ins.bossCleared or 0
            local todoCnt = math.max(0, #allB - doneCnt)
            local fCnt = ins.foreverTotal or 0
            local fitCnt = ins.fitBossCount or 0
            local pLv = ins.playerLevel or 1

            local function SetBossFilterLabel(btn, text)
                if not btn or not btn.label then return end
                btn.label:SetText(text)
                local mw = (btn.label.GetStringWidth and btn.label:GetStringWidth()) or 0
                local nextW = math.max(btn._minW or 60, (mw > 0 and mw < 220) and math.ceil(mw + 16) or (btn._minW or 60))
                btn:SetWidth(nextW)
            end
            SetBossFilterLabel(self.bossFilterBtns.fit,     string.format("%s (%d)", L["★ 当前适龄"], fitCnt))
            SetBossFilterLabel(self.bossFilterBtns.all,     string.format("%s (%d)", L["全部"], #allB))
            SetBossFilterLabel(self.bossFilterBtns.forever, string.format("%s (%d)", L["无限新本"], fCnt))
            SetBossFilterLabel(self.bossFilterBtns.done,    string.format("%s (%d)", L["已通关"], doneCnt))
            SetBossFilterLabel(self.bossFilterBtns.todo,    string.format("%s (%d)", L["待征战"], todoCnt))
            for k, fb in pairs(self.bossFilterBtns) do fb:SetActive(k == profileBossFilter) end

            local ratio = (#allB > 0) and (doneCnt / #allB) or 0
            self.bossProgFill:SetWidth(math.max(2, math.floor((CONTENT_W - 24) * ratio)))

            local filtered = {}
            for _, b in ipairs(allB) do
                local isDone = (b.kills or 0) > 0
                if profileBossFilter == "all"
                    or (profileBossFilter == "fit" and b.fitKey == "fit")
                    or (profileBossFilter == "forever" and b.isForever == true)
                    or (profileBossFilter == "done" and isDone)
                    or (profileBossFilter == "todo" and not isDone) then
                    table.insert(filtered, b)
                end
            end

            -- Group chronologically by Level Tier (or single "Current Fit" group in fit mode)
            local groups = {}
            if profileBossFilter == "fit" then
                if #filtered > 0 then
                    local fDone = 0
                    for _, b in ipairs(filtered) do if (b.kills or 0) > 0 then fDone = fDone + 1 end end
                    groups[1] = {
                        title = string.format(L["当前 Lv.%d 适龄推荐副本"], pLv),
                        hasFit = true,
                        done = fDone,
                        items = filtered,
                    }
                end
            else
                local tierDefs = (AC.Guide and AC.Guide.DUNGEON_TIERS) or {
                    { key = "t1", labelKey = "Lv.13–32 · 启程地下城" },
                    { key = "t2", labelKey = "Lv.28–46 · 进阶地下城" },
                    { key = "t3", labelKey = "Lv.41–55 · 高阶地下城" },
                    { key = "t4", labelKey = "Lv.54–60 · 满级五人本" },
                    { key = "t5", labelKey = "Lv.60 · 史诗团队副本" },
                }
                local byTier = {}
                for _, b in ipairs(filtered) do
                    local tk = b.tierKey or "t4"
                    if not byTier[tk] then byTier[tk] = {} end
                    table.insert(byTier[tk], b)
                end
                for _, td in ipairs(tierDefs) do
                    local arr = byTier[td.key]
                    if arr and #arr > 0 then
                        local gDone, gFit = 0, false
                        for _, b in ipairs(arr) do
                            if (b.kills or 0) > 0 then gDone = gDone + 1 end
                            if b.fitKey == "fit" then gFit = true end
                        end
                        groups[#groups + 1] = {
                            title = L[td.labelKey] or td.labelKey,
                            hasFit = gFit,
                            done = gDone,
                            items = arr,
                        }
                    end
                end
            end

            ClearPool(self.bossTierPool)
            ClearPool(self.bossPool)

            local colW, rowH = 273, 62
            local y = 2
            local tierIdx, cardIdx = 0, 0

            for _, grp in ipairs(groups) do
                tierIdx = tierIdx + 1
                local hdr = self.bossTierPool[tierIdx]
                if not hdr then
                    hdr = CreateFrame("Frame", nil, self.bossScroll.content)
                    hdr:SetSize(809, 24)
                    hdr.bar = hdr:CreateTexture(nil, "ARTWORK")
                    hdr.bar:SetSize(3, 12)
                    hdr.bar:SetPoint("LEFT", 2, 0)
                    hdr.title = hdr:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    hdr.title:SetPoint("LEFT", 10, 0)
                    hdr.fitTag = hdr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    hdr.fitTag:SetPoint("LEFT", hdr.title, "RIGHT", 10, 0)
                    hdr.fitTag:SetTextColor(0.42, 0.95, 0.64)
                    hdr.cnt = hdr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    hdr.cnt:SetPoint("RIGHT", -2, 0)
                    hdr.cnt:SetTextColor(0.62, 0.56, 0.46)
                    hdr.line = hdr:CreateTexture(nil, "ARTWORK")
                    hdr.line:SetPoint("BOTTOMLEFT", 0, 0)
                    hdr.line:SetPoint("BOTTOMRIGHT", 0, 0)
                    hdr.line:SetHeight(1)
                    hdr.line:SetColorTexture(0.42, 0.34, 0.20, 0.34)
                    self.bossTierPool[tierIdx] = hdr
                end
                hdr:ClearAllPoints()
                hdr:SetPoint("TOPLEFT", 0, -y)
                hdr.bar:SetColorTexture(grp.hasFit and 0.36 or 0.94, grp.hasFit and 0.90 or 0.76, grp.hasFit and 0.58 or 0.32, 0.95)
                hdr.title:SetText(grp.title)
                hdr.title:SetTextColor(grp.hasFit and 0.56 or 0.96, grp.hasFit and 0.96 or 0.82, grp.hasFit and 0.72 or 0.46)
                if grp.hasFit and profileBossFilter ~= "fit" then
                    hdr.fitTag:SetText(string.format(L["★ 当前 Lv.%d 适龄段"], pLv))
                    hdr.fitTag:Show()
                else
                    hdr.fitTag:Hide()
                end
                hdr.cnt:SetText(string.format(L["已通关 %d / %d"], grp.done, #grp.items))
                hdr:Show()
                y = y + 29

                local items = grp.items
                local rows = math.ceil(#items / 3)
                for i, b in ipairs(items) do
                    cardIdx = cardIdx + 1
                    local card = self.bossPool[cardIdx]
                    if not card then
                        card = CreateFrame("Button", nil, self.bossScroll.content)
                        card:SetSize(263, 56)
                        card.accentBar = card:CreateTexture(nil, "OVERLAY")
                        card.accentBar:SetPoint("TOPLEFT", 1, -1)
                        card.accentBar:SetPoint("BOTTOMLEFT", 1, 1)
                        card.accentBar:SetWidth(3)
                        card.dung = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                        card.dung:SetPoint("TOPLEFT", 10, -8)
                        card.dung:SetWidth(164)
                        card.dung:SetJustifyH("LEFT")
                        card.dung:SetWordWrap(false)
                        card.lv = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        card.lv:SetPoint("TOPRIGHT", -8, -9)
                        card.lv:SetJustifyH("RIGHT")
                        card.name = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        card.name:SetPoint("BOTTOMLEFT", 10, 9)
                        card.name:SetWidth(194)
                        card.name:SetJustifyH("LEFT")
                        card.name:SetWordWrap(false)
                        card.badge = CreateFrame("Frame", nil, card)
                        card.badge:SetSize(44, 18)
                        card.badge:SetPoint("BOTTOMRIGHT", -8, 7)
                        card.badgeText = card.badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        card.badgeText:SetPoint("CENTER", 0, 0)
                        self.bossPool[cardIdx] = card
                    end

                    local col = (i - 1) % 3
                    local row = math.floor((i - 1) / 3)
                    card:ClearAllPoints()
                    card:SetPoint("TOPLEFT", col * colW, -(y + row * rowH))

                    local isDone = (b.kills or 0) > 0
                    local isFit = (b.fitKey == "fit")
                    local dungName = (b.dungeon and b.dungeon ~= "") and b.dungeon or (b.boss or "")
                    local bossSub = (b.zone and b.zone ~= "")
                        and string.format("%s · %s", b.boss or "", L[b.zone] or b.zone)
                        or (b.boss or "")

                    local cardBg, cardBd
                    if isDone then
                        cardBg = { 0.145, 0.115, 0.068, 0.98 }
                        cardBd = { 0.84, 0.66, 0.28, 0.96 }
                        card.dung:SetText("★ " .. dungName)
                        card.dung:SetTextColor(0.99, 0.89, 0.56)
                        card.name:SetText(bossSub)
                        card.name:SetTextColor(0.76, 0.69, 0.54)
                        C.ApplyBox(card.badge, { 0.90, 0.72, 0.30, 1 }, { 0.98, 0.86, 0.54, 1 }, 1)
                        card.badgeText:SetText("×" .. tostring(b.kills))
                        card.badgeText:SetTextColor(0.10, 0.08, 0.04)
                    elseif isFit then
                        cardBg = { 0.072, 0.125, 0.098, 0.96 }
                        cardBd = { 0.32, 0.78, 0.52, 0.92 }
                        card.dung:SetText(dungName)
                        card.dung:SetTextColor(0.92, 0.98, 0.90)
                        card.name:SetText(bossSub)
                        card.name:SetTextColor(0.68, 0.82, 0.72)
                        C.ApplyBox(card.badge, { 0.11, 0.28, 0.18, 0.96 }, { 0.36, 0.86, 0.56, 0.94 }, 1)
                        card.badgeText:SetText(L["推荐"])
                        card.badgeText:SetTextColor(0.46, 0.96, 0.68)
                    else
                        cardBg = { 0.080, 0.073, 0.064, 0.92 }
                        cardBd = b.isForever and { 0.24, 0.52, 0.50, 0.78 } or { 0.25, 0.21, 0.16, 0.72 }
                        card.dung:SetText(dungName)
                        card.dung:SetTextColor(0.76, 0.72, 0.64)
                        card.name:SetText(bossSub)
                        card.name:SetTextColor(0.52, 0.48, 0.42)
                        if b.isForever then
                            C.ApplyBox(card.badge, { 0.07, 0.16, 0.16, 0.95 }, { 0.26, 0.66, 0.62, 0.85 }, 1)
                            card.badgeText:SetText(L["新本"])
                            card.badgeText:SetTextColor(0.48, 0.90, 0.86)
                        else
                            C.ApplyBox(card.badge, { 0.11, 0.10, 0.088, 0.95 }, { 0.24, 0.20, 0.15, 0.78 }, 1)
                            card.badgeText:SetText(L["未通"])
                            card.badgeText:SetTextColor(0.50, 0.46, 0.40)
                        end
                    end
                    C.ApplyBox(card, cardBg, cardBd, 1)

                    -- Color-coded Level Badge (Blizzard difficulty color language!)
                    card.lv:SetText(b.lvRangeText or "")
                    if b.fitKey == "fit" then
                        card.lv:SetTextColor(0.44, 0.96, 0.66)
                    elseif b.fitKey == "challenge" then
                        card.lv:SetTextColor(0.96, 0.78, 0.36)
                    elseif b.fitKey == "high" then
                        card.lv:SetTextColor(0.94, 0.50, 0.46)
                    else
                        card.lv:SetTextColor(0.56, 0.52, 0.46)
                    end

                    if b.isForever then
                        card.accentBar:SetColorTexture(0.30, 0.84, 0.80, 0.96)
                        card.accentBar:Show()
                    elseif isFit and not isDone then
                        card.accentBar:SetColorTexture(0.36, 0.90, 0.58, 0.96)
                        card.accentBar:Show()
                    else
                        card.accentBar:Hide()
                    end

                    local bRef = b
                    local bossNm = b.boss or b.bossName or ""
                    local origBd = cardBd
                    card:SetScript("OnClick", function()
                        if AC.Drill and bossNm ~= "" then
                            AC.Drill.Push("boss_dossier", { boss = bossNm }, bossNm)
                        end
                    end)
                    card:SetScript("OnEnter", function(s)
                        s:SetBackdropBorderColor(0.96, 0.80, 0.38, 1.0)
                        if GameTooltip then
                            GameTooltip:SetOwner(s, "ANCHOR_TOP")
                            local fTag = bRef.isForever and (" |cFF4EE3D4[" .. L["无限新本"] .. "]|r") or ""
                            GameTooltip:SetText(string.format("%s  |cFF9E9484(%s)|r%s", dungName, bRef.lvRangeText or "", fTag), 0.98, 0.86, 0.50)
                            local coordStr = (bRef.x and bRef.y) and string.format(" (%.0f, %.0f)", bRef.x, bRef.y) or ""
                            GameTooltip:AddLine(string.format(L["首领：%s  ·  入口：%s%s"], bossNm, (bRef.zone and bRef.zone ~= "") and (L[bRef.zone] or bRef.zone) or L["艾泽拉斯"], coordStr), 0.86, 0.82, 0.74)
                            if bRef.fitKey == "fit" then
                                GameTooltip:AddLine(string.format(L["★ 当前 Lv.%d 正适合攻略此副本"], pLv), 0.44, 0.96, 0.66)
                            elseif bRef.fitKey == "challenge" then
                                GameTooltip:AddLine(string.format(L["△ 略高于当前 Lv.%d，组满队可冲刺挑战"], pLv), 0.96, 0.78, 0.36)
                            elseif bRef.fitKey == "high" then
                                GameTooltip:AddLine(string.format(L["建议等级高于当前 Lv.%d"], pLv), 0.94, 0.52, 0.48)
                            else
                                GameTooltip:AddLine(string.format(L["已超出推荐等级（当前 Lv.%d）"], pLv), 0.62, 0.58, 0.52)
                            end
                            if bRef.tip and bRef.tip ~= "" then
                                GameTooltip:AddLine(bRef.tip, 0.78, 0.76, 0.68, true)
                            end
                            GameTooltip:AddLine(L["点击查看首领档案、前置任务与 3D 导航"], 0.52, 0.90, 0.86)
                            GameTooltip:Show()
                        end
                    end)
                    card:SetScript("OnLeave", function(s)
                        s:SetBackdropBorderColor(origBd[1], origBd[2], origBd[3], origBd[4])
                        if GameTooltip then GameTooltip:Hide() end
                    end)
                    card:Show()
                end
                y = y + rows * rowH + 10
            end

            if #filtered == 0 then
                self.bossEmpty:SetText(profileBossFilter == "fit"
                    and string.format(L["当前 Lv.%d 暂无适龄副本，可切至「全部」浏览各等级段副本指南。"], pLv)
                    or L["当前筛选条件下暂无副本记录。"])
                self.bossEmpty:Show()
                self.bossScroll:SetContentHeight(100)
            else
                self.bossEmpty:Hide()
                self.bossScroll:SetContentHeight(math.max(10, y + 6))
            end

        elseif profileSubTab == "reprof" then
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
                    bar = C.CreateHorizontalBarRow(self.repScroll.content, 414, false)
                    self.repPool[idx] = bar
                end
                bar:ClearAllPoints()
                bar:SetPoint("TOPLEFT", 0, -ry)
                local st = r.standing or 4
                local acc = (st >= 8 and "gold") or (st >= 7 and "blue") or (st >= 5 and "teal") or "red"
                local stLabel = (AC.Profile and AC.Profile.GetStandingLabel) and AC.Profile.GetStandingLabel(st) or L[r.standingLabel or "中立"]
                local rightTxt = (st >= 8) and L["★ 崇拜满级"] or string.format("%s %d/%d", stLabel, r.cur or 0, r.max or 1)
                bar:SetRow(string.format("%d. %s", idx, r.name), rightTxt, (r.pct or 0) / 100, acc)
                local repName = r.name
                bar:SetScript("OnClick", function()
                    if AC.Drill and repName then
                        AC.Drill.Push("rep_dossier", { name = repName }, repName)
                    end
                end)
                bar:Show()
                ry = ry + 32
            end
            self.repScroll:SetContentHeight(math.max(10, ry))

            local profs = data.professions or {}
            local profRecipeSum = 0
            self.profHint:SetText(string.format(L["已学习 %d 项专业"], #profs))
            ClearPool(self.profPool)
            local py = 0
            for idx, pr in ipairs(profs) do
                profRecipeSum = profRecipeSum + (pr.recipesKnown or 0)
                local bar = self.profPool[idx]
                if not bar then
                    bar = C.CreateHorizontalBarRow(self.profScroll.content, 352, false)
                    self.profPool[idx] = bar
                end
                bar:ClearAllPoints()
                bar:SetPoint("TOPLEFT", 0, -py)
                local tag = pr.isPrimary and L["[主专业] "] or L["[副专业] "]
                local rTxt = (pr.recipesKnown or 0) > 0 and string.format(L[" · %d配方"], pr.recipesKnown) or ""
                bar:SetRow(tag .. pr.name, string.format("%d/%d%s", pr.rank or 0, pr.maxRank or 75, rTxt),
                    (pr.pct or 0) / 100, pr.isPrimary and "gold" or "teal")
                local profName = pr.name
                bar:SetScript("OnClick", function()
                    if AC.Drill and profName then
                        AC.Drill.Push("prof_dossier", { name = profName }, profName)
                    end
                end)
                bar:Show()
                py = py + 34
            end
            self.profScroll:SetContentHeight(math.max(10, py))

            self.pvpMiniLine1:SetText(string.format(L["附魔分解：%d 件（产 %d 材料）"],
                ins.disenchantCount or 0, ins.disenchantMats or 0))
            self.pvpMiniLine2:SetText(string.format(L["钓鱼收获：%d 条 · 配方总计 %d 个"],
                ins.fishCaught or 0, profRecipeSum))

        elseif profileSubTab == "allstats" then
            local cats = ins.categories or {}
            if profileStatCatIdx > #cats then profileStatCatIdx = 0 end
            local activeCat = (profileStatCatIdx > 0) and cats[profileStatCatIdx] or nil
            if self.statCatBtn and self.statCatBtn.label then
                self.statCatBtn.label:SetText(activeCat and (L["分类："] .. activeCat) or L["分类：全部"])
            end
            if self.statHeaderTitle then
                self.statHeaderTitle:SetText(profileDeltaMode == "level"
                    and L["官方生涯总计（绿字 = 本级新增）"]
                    or L["官方生涯总计（绿字 = 今日新增）"])
            end

            local list = {}
            local changedCount = 0
            for idxOrig, st in ipairs(ins.statistics or {}) do
                if not activeCat or st.category == activeCat then
                    local delta = (st.id and AC.Profile.GetStatDelta) and AC.Profile.GetStatDelta(
                        { statMap = { [st.id] = st.value }, statSnapshots = ins.statSnapshots }, st.id, profileDeltaMode, ins.playerLevel) or 0
                    if delta > 0 then changedCount = changedCount + 1 end
                    table.insert(list, { st = st, delta = delta, origIdx = idxOrig })
                end
            end
            -- Float items with new growth right to the top so players immediately see what changed!
            table.sort(list, function(a, b)
                if (a.delta > 0) ~= (b.delta > 0) then
                    return a.delta > b.delta
                end
                return a.origIdx < b.origIdx
            end)

            self.statHint:SetText(changedCount > 0
                and string.format(L["%d 项（%d 项有新增）"], #list, changedCount)
                or string.format(L["共 %d 条记录"], #list))
            ClearPool(self.statPool)
            local sy = 0
            for idx, entry in ipairs(list) do
                local st = entry.st
                local delta = entry.delta
                local row = self.statPool[idx]
                if not row then
                    row = CreateFrame("Frame", nil, self.statScroll.content)
                    row:SetSize(CONTENT_W - 36, 24)
                    row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.left:SetPoint("LEFT", 6, 0)
                    row.left:SetWidth(540)
                    row.left:SetJustifyH("LEFT")
                    row.left:SetWordWrap(false)
                    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.right:SetPoint("RIGHT", -8, 0)
                    row.right:SetTextColor(0.95, 0.80, 0.42)
                    self.statPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -sy)
                if delta > 0 then
                    C.ApplyBox(row, { 0.11, 0.13, 0.095, 0.85 }, { 0.30, 0.56, 0.36, 0.65 }, 1)
                elseif row.SetBackdrop then
                    row:SetBackdrop(nil)
                end
                row.left:SetText(string.format("|cFF8C7E66[%s]|r %s", st.category or L["统计"], st.name or ""))
                local isMoney = tostring(st.value or ""):find("MoneyFrame", 1, true) ~= nil
                local dStr = ""
                if delta > 0 then
                    if isMoney then
                        dStr = "  |cFF6EE39B(+" .. AC.FormatMoney(delta) .. ")|r"
                    else
                        dStr = "  |cFF6EE39B(+" .. tostring(delta) .. ")|r"
                    end
                end
                row.right:SetText(tostring(st.value or "") .. dStr)
                row:Show()
                sy = sy + 26
            end
            if #list == 0 then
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
                empty.left:SetText(L["当前客户端未开放暴雪成就统计子表，其余全部冒险数据均由ForeverTale静默完整记录。"])
                if empty.right then empty.right:SetText("") end
                empty:Show()
                sy = 40
            end
            self.statScroll:SetContentHeight(math.max(10, sy))

        elseif profileSubTab == "rivals" then
            self.rivalsHint:SetText(#rivalList > 0
                and string.format(L["已记录 %d 名野外敌对 · 仅宿敌/手动盯防触发全屏预警"], #rivalList)
                or L["野外宿敌现身附近时全屏猩红预警"])
            ClearPool(self.rivalsPool)
            local ry = 0
            local isSelfChar = CanEditRivals()
            for idx, rv in ipairs(rivalList) do
                local row = self.rivalsPool[idx]
                if not row then
                    row = CreateFrame("Button", nil, self.rivalsScroll.content)
                    row:SetSize(CONTENT_W - 36, 54)
                    row.bar = row:CreateTexture(nil, "OVERLAY")
                    row.bar:SetPoint("TOPLEFT", 1, -1)
                    row.bar:SetPoint("BOTTOMLEFT", 1, 1)
                    row.bar:SetWidth(3)
                    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.name:SetPoint("TOPLEFT", 12, -8)
                    row.name:SetWidth(360)
                    row.name:SetJustifyH("LEFT")
                    row.name:SetWordWrap(false)
                    row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.meta:SetPoint("TOPLEFT", 12, -30)
                    row.meta:SetWidth(420)
                    row.meta:SetJustifyH("LEFT")
                    row.meta:SetWordWrap(false)
                    row.meta:SetTextColor(0.66, 0.62, 0.54)
                    row.score = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.score:SetPoint("TOPRIGHT", -42, -8)
                    row.status = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.status:SetPoint("BOTTOMRIGHT", -42, 9)
                    row.delBtn = CreateFrame("Button", nil, row)
                    row.delBtn:SetSize(22, 22)
                    row.delBtn:SetPoint("RIGHT", -10, 0)
                    C.ApplyBox(row.delBtn, { 0.14, 0.10, 0.09, 0.90 }, { 0.44, 0.24, 0.22, 0.80 }, 1)
                    row.delBtn.txt = row.delBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.delBtn.txt:SetPoint("CENTER", 0, 0)
                    row.delBtn.txt:SetText("×")
                    row.delBtn.txt:SetTextColor(0.88, 0.52, 0.46)
                    self.rivalsPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -ry)
                local kills, deaths = rv.kills or 0, rv.deaths or 0
                local isPending = (deaths > 0 and kills == 0)
                local isAvenged = (deaths > 0 and kills > 0)
                local isManualOnly = (deaths == 0 and rv.manual == true)
                if isPending then
                    C.ApplyBox(row, { 0.13, 0.072, 0.070, 0.95 }, { 0.72, 0.24, 0.22, 0.88 }, 1)
                    row.bar:SetColorTexture(0.96, 0.28, 0.24, 1)
                elseif isAvenged then
                    C.ApplyBox(row, { 0.09, 0.115, 0.088, 0.94 }, { 0.34, 0.68, 0.46, 0.80 }, 1)
                    row.bar:SetColorTexture(0.36, 0.86, 0.56, 1)
                elseif isManualOnly then
                    C.ApplyBox(row, { 0.11, 0.092, 0.072, 0.94 }, { 0.56, 0.42, 0.22, 0.78 }, 1)
                    row.bar:SetColorTexture(0.92, 0.72, 0.32, 1)
                else
                    C.ApplyBox(row, { 0.088, 0.105, 0.102, 0.94 }, { 0.28, 0.56, 0.54, 0.78 }, 1)
                    row.bar:SetColorTexture(0.42, 0.82, 0.78, 1)
                end

                local cr, cg, cb = AC.GetClassColorRGB(rv.classToken)
                local lvStr = (rv.level and rv.level > 0) and ("Lv." .. tostring(rv.level)) or "Lv.??"
                local clsStr = (rv.className and rv.className ~= "") and (" " .. rv.className) or ""
                local guildStr = (rv.guild and rv.guild ~= "") and ("  <" .. rv.guild .. ">") or ""
                row.name:SetText(string.format("%s  |cFF9E9484%s%s%s|r", rv.name or "?", lvStr, clsStr, guildStr))
                row.name:SetTextColor(cr, cg, cb)

                local noteStr = (rv.note and rv.note ~= "") and ("  ·  " .. rv.note) or ""
                row.meta:SetText(string.format(L["最后目击：%s · %s%s"], rv.lastZone or L["艾泽拉斯"], FormatShortDate(rv.lastSeenAt), noteStr))

                row.score:SetText(string.format(L["%d胜 %d负"], kills, deaths))
                if isPending then
                    row.score:SetTextColor(0.98, 0.42, 0.36)
                    row.status:SetText(L["▲ 待雪耻 · 雷达盯防"])
                    row.status:SetTextColor(0.98, 0.48, 0.40)
                elseif isAvenged then
                    row.score:SetTextColor(0.46, 0.92, 0.64)
                    row.status:SetText(L["★ 已雪耻 · 持续预警"])
                    row.status:SetTextColor(0.46, 0.92, 0.64)
                elseif isManualOnly then
                    row.score:SetTextColor(0.96, 0.82, 0.46)
                    row.status:SetText(L["◆ 手动盯防 · 雷达预警"])
                    row.status:SetTextColor(0.92, 0.76, 0.44)
                else
                    row.score:SetTextColor(0.50, 0.90, 0.86)
                    row.status:SetText(L["◆ 野外胜绩 · 仅记账"])
                    row.status:SetTextColor(0.50, 0.86, 0.82)
                end

                row.delBtn:SetShown(isSelfChar)
                local targetRivalName = rv.name
                row.delBtn:SetScript("OnClick", function()
                    if isSelfChar and CanEditRivals() then
                        AC.Dialogs.ConfirmRemoveRival(rv)
                    end
                end)
                row:SetScript("OnClick", function()
                    if AC.Drill and targetRivalName then
                        AC.Drill.Push("rival_dossier", { name = targetRivalName }, targetRivalName)
                    end
                end)
                row:Show()
                ry = ry + 60
            end

            if #rivalList == 0 then
                local empty = self.rivalsEmpty
                if not empty then
                    empty = CreateFrame("Frame", nil, self.rivalsScroll.content)
                    empty:SetSize(CONTENT_W - 36, 92)
                    empty.name = empty:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    empty.name:SetPoint("TOPLEFT", 14, -14)
                    empty.name:SetWidth(CONTENT_W - 64)
                    empty.name:SetJustifyH("LEFT")
                    empty.meta = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    empty.meta:SetPoint("TOPLEFT", 14, -38)
                    empty.meta:SetWidth(CONTENT_W - 64)
                    empty.meta:SetJustifyH("LEFT")
                    empty.meta:SetTextColor(0.68, 0.64, 0.56)
                    self.rivalsEmpty = empty
                end
                empty:ClearAllPoints()
                empty:SetPoint("TOPLEFT", 0, 0)
                C.ApplyBox(empty, { 0.095, 0.082, 0.072, 0.92 }, { 0.42, 0.26, 0.22, 0.72 }, 1)
                empty.name:SetText(L["尚无已识别的野外宿敌"])
                empty.name:SetTextColor(0.96, 0.80, 0.48)
                empty.meta:SetSpacing(4)
                empty.meta:SetText(L["在「PvP → 野外」查看非副本阵亡记录。"] .. " " .. L["旧记录中的名字不一定属于玩家。"]
                    .. "\n" .. (isSelfChar and L["如果知道是谁击杀了你，可在阵亡记录中确认对手。"] or L["登录该角色后可手动确认对手。"]))
                empty:Show()
                ry = 98
            elseif self.rivalsEmpty then
                self.rivalsEmpty:Hide()
            end
            self.rivalsScroll:SetContentHeight(math.max(10, ry))

        elseif profileSubTab == "companions" then
            local compList = compSummary.list or {}
            self.compHint:SetText(#compList > 0
                and string.format(L["显示 %d 位战友 · 悬停查看历史打本明细，日后再遇自动提醒"], #compList)
                or L["日后再遇自动提醒上次同打副本与时间"])
            ClearPool(self.compPool)
            local cy = 0
            local nowTs = AC.Now()
            local isSelfChar = (AC.GetSelectedCharKey() == AC.charKey)
            for idx, ally in ipairs(compList) do
                local row = self.compPool[idx]
                if not row then
                    row = CreateFrame("Button", nil, self.compScroll.content)
                    row:SetSize(CONTENT_W - 36, 56)
                    row:EnableMouse(true)
                    row.bar = row:CreateTexture(nil, "OVERLAY")
                    row.bar:SetPoint("TOPLEFT", 1, -1)
                    row.bar:SetPoint("BOTTOMLEFT", 1, 1)
                    row.bar:SetWidth(3)
                    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.name:SetPoint("TOPLEFT", 12, -8)
                    row.name:SetWidth(365)
                    row.name:SetJustifyH("LEFT")
                    row.name:SetWordWrap(false)
                    row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.meta:SetPoint("TOPLEFT", 12, -31)
                    row.meta:SetWidth(420)
                    row.meta:SetJustifyH("LEFT")
                    row.meta:SetWordWrap(false)
                    row.meta:SetTextColor(0.66, 0.62, 0.54)
                    row.timeTxt = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.timeTxt:SetPoint("TOPRIGHT", -66, -8)
                    row.runsTxt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.runsTxt:SetPoint("BOTTOMRIGHT", -66, 10)
                    row.noteBtn = CreateFrame("Button", nil, row)
                    row.noteBtn:SetSize(24, 22)
                    row.noteBtn:SetPoint("RIGHT", -34, 0)
                    C.ApplyBox(row.noteBtn, { 0.11, 0.13, 0.12, 0.92 }, { 0.34, 0.62, 0.56, 0.80 }, 1)
                    row.noteBtn.txt = row.noteBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.noteBtn.txt:SetPoint("CENTER", 0, 0)
                    row.noteBtn.txt:SetText(L["注"])
                    row.noteBtn.txt:SetTextColor(0.56, 0.92, 0.86)
                    row.delBtn = CreateFrame("Button", nil, row)
                    row.delBtn:SetSize(22, 22)
                    row.delBtn:SetPoint("RIGHT", -8, 0)
                    C.ApplyBox(row.delBtn, { 0.14, 0.10, 0.09, 0.90 }, { 0.44, 0.24, 0.22, 0.80 }, 1)
                    row.delBtn.txt = row.delBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.delBtn.txt:SetPoint("CENTER", 0, 0)
                    row.delBtn.txt:SetText("×")
                    row.delBtn.txt:SetTextColor(0.88, 0.52, 0.46)
                    self.compPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -cy)

                local hasDung = ally.hasDungeon == true
                if hasDung then
                    C.ApplyBox(row, { 0.09, 0.115, 0.108, 0.94 }, { 0.28, 0.64, 0.58, 0.84 }, 1)
                    row.bar:SetColorTexture(0.36, 0.88, 0.80, 1)
                else
                    C.ApplyBox(row, { 0.105, 0.095, 0.078, 0.92 }, { 0.46, 0.38, 0.24, 0.72 }, 1)
                    row.bar:SetColorTexture(0.88, 0.72, 0.34, 1)
                end

                local cr, cg, cb = AC.GetClassColorRGB(ally.classToken)
                local lvStr = (ally.level and ally.level > 0) and ("Lv." .. tostring(ally.level)) or ""
                local clsStr = (ally.className and ally.className ~= "") and ally.className or ""
                local guildStr = (ally.guild and ally.guild ~= "") and ("<" .. ally.guild .. ">") or ""
                local infoParts = {}
                if lvStr ~= "" then infoParts[#infoParts + 1] = lvStr end
                if clsStr ~= "" then infoParts[#infoParts + 1] = clsStr end
                if guildStr ~= "" then infoParts[#infoParts + 1] = guildStr end
                local infoTail = #infoParts > 0 and ("  |cFF9E9484" .. table.concat(infoParts, " ") .. "|r") or ""
                row.name:SetText((ally.name or "?") .. infoTail)
                row.name:SetTextColor(cr, cg, cb)

                local refAt = (hasDung and (ally.lastDungeonAt or 0) > 0) and ally.lastDungeonAt or (ally.lastSeen or 0)
                local agoStr = (AC.Companions and AC.Companions.FormatRelativeAgo) and AC.Companions.FormatRelativeAgo(nowTs, refAt) or ""
                local noteSuffix = (ally.note and ally.note ~= "") and ("  |cFFF0CB7E· " .. ally.note .. "|r") or ""
                if hasDung then
                    local extraDungs = ""
                    if #(ally.recentDungeons or {}) >= 2 then
                        extraDungs = L[" · 还去过 "] .. table.concat(ally.recentDungeons, "、", 2, math.min(3, #ally.recentDungeons))
                    end
                    row.meta:SetText(string.format(L["上次打本：%s（%s · %s）%s%s"],
                        ally.lastDungeon ~= "" and ally.lastDungeon or L["副本"],
                        FormatShortDate(refAt), agoStr, extraDungs, noteSuffix))
                else
                    local zLabel = (ally.lastZone and ally.lastZone ~= "") and ally.lastZone or L["野外组队"]
                    row.meta:SetText(string.format(L["上次组队：%s（%s · %s）%s"],
                        zLabel, FormatShortDate(refAt), agoStr, noteSuffix))
                end

                row.timeTxt:SetText(L["共 "] .. AC.FormatShortDuration(ally.seconds or 0))
                row.timeTxt:SetTextColor(0.96, 0.84, 0.48)
                if hasDung then
                    local bPart = (ally.bossKillsTogether or 0) > 0
                        and string.format(L[" · %d 首领"], ally.bossKillsTogether) or ""
                    row.runsTxt:SetText(string.format(L["%d 次副本%s"], math.max(1, ally.dungeonRuns or 1), bPart))
                    row.runsTxt:SetTextColor(0.48, 0.90, 0.84)
                else
                    row.runsTxt:SetText(L["野外同行"])
                    row.runsTxt:SetTextColor(0.76, 0.70, 0.56)
                end

                local allySnap = ally
                row:SetScript("OnEnter", function(self)
                    if not GameTooltip then return end
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:AddLine(allySnap.name or "?", cr, cg, cb)
                    GameTooltip:AddDoubleLine(L["累计并肩时长："], AC.FormatDuration(allySnap.seconds or 0), 0.76, 0.72, 0.66, 0.96, 0.84, 0.48)
                    if (allySnap.dungeonRuns or 0) > 0 then
                        GameTooltip:AddDoubleLine(L["共同下本次数："],
                            string.format(L["%d 次（击败 %d 首领）"], allySnap.dungeonRuns or 0, allySnap.bossKillsTogether or 0),
                            0.76, 0.72, 0.66, 0.48, 0.90, 0.84)
                    end
                    if allySnap.note and allySnap.note ~= "" then
                        GameTooltip:AddDoubleLine(L["战友备注："], allySnap.note, 0.76, 0.72, 0.66, 0.98, 0.88, 0.54)
                    end
                    local runs = allySnap.runs or {}
                    if #runs > 0 then
                        GameTooltip:AddLine(" ")
                        GameTooltip:AddLine(L["最近同打副本记录："], 0.92, 0.78, 0.44)
                        for ri = #runs, math.max(1, #runs - 7), -1 do
                            local rr = runs[ri]
                            if rr and rr.dungeon then
                                local rDate = rr.at and rr.at > 0 and date("%Y-%m-%d", rr.at) or "--"
                                local bStr = (rr.bosses or 0) > 0 and string.format(L[" · %d首领"], rr.bosses) or ""
                                GameTooltip:AddDoubleLine(
                                    string.format("%s  %s", rDate, rr.dungeon),
                                    AC.FormatShortDuration(rr.seconds or 0) .. bStr,
                                    0.86, 0.82, 0.74, 0.52, 0.88, 0.82)
                            end
                        end
                    end
                    GameTooltip:Show()
                end)
                row:SetScript("OnLeave", function()
                    if GameTooltip then GameTooltip:Hide() end
                end)

                row.noteBtn:SetShown(isSelfChar)
                row.delBtn:SetShown(isSelfChar)
                local targetName = ally.name
                local curNote = ally.note
                row.noteBtn:SetScript("OnClick", function()
                    AC.Dialogs.ShowAllyNote(targetName, curNote)
                end)
                row.delBtn:SetScript("OnClick", function()
                    if AC.Companions and targetName then
                        AC.Companions.Remove(targetName)
                    end
                end)
                row:SetScript("OnClick", function()
                    if AC.Drill and targetName then
                        AC.Drill.Push("companion_dossier", { name = targetName }, targetName)
                    end
                end)
                row:Show()
                cy = cy + 62
            end

            if #compList == 0 then
                local empty = self.compPool[1]
                if not empty then
                    empty = CreateFrame("Frame", nil, self.compScroll.content)
                    empty:SetSize(CONTENT_W - 36, 92)
                    empty.name = empty:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    empty.name:SetPoint("TOPLEFT", 14, -14)
                    empty.name:SetWidth(CONTENT_W - 64)
                    empty.name:SetJustifyH("LEFT")
                    empty.meta = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    empty.meta:SetPoint("TOPLEFT", 14, -38)
                    empty.meta:SetWidth(CONTENT_W - 64)
                    empty.meta:SetJustifyH("LEFT")
                    empty.meta:SetTextColor(0.68, 0.64, 0.56)
                    self.compPool[1] = empty
                end
                empty:ClearAllPoints()
                empty:SetPoint("TOPLEFT", 0, 0)
                C.ApplyBox(empty, { 0.088, 0.10, 0.098, 0.92 }, { 0.28, 0.54, 0.50, 0.72 }, 1)
                empty.name:SetText(profileCompFilter == "dungeon"
                    and L["暂无副本战友记录 — 下次组队进入 5 人本或团本后将自动建档"]
                    or L["暂无同行战友记录 — 组队打本或野外并肩冒险后将自动收录"])
                empty.name:SetTextColor(0.56, 0.92, 0.86)
                empty.meta:SetText(L["下次（隔日或跨月）在副本或小队里再次遇到昔日队友时，ForeverTale 会自动提醒你上次何时与他一起打过哪个副本，还支持跨角色战网记忆！点击右上角「预览重逢」可立即体验。"])
                if empty.bar then empty.bar:Hide() end
                if empty.timeTxt then empty.timeTxt:SetText("") end
                if empty.runsTxt then empty.runsTxt:SetText("") end
                if empty.noteBtn then empty.noteBtn:Hide() end
                if empty.delBtn then empty.delBtn:Hide() end
                empty:SetScript("OnEnter", nil)
                empty:Show()
                cy = 98
            else
                if self.compPool[1] and self.compPool[1].bar then self.compPool[1].bar:Show() end
            end
            self.compScroll:SetContentHeight(math.max(10, cy))
        end
    end

    return v
end

Classic.BuildProfileView = BuildProfileView
