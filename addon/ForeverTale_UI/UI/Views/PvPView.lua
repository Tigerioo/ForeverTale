-- ForeverTale: Dedicated 3-Pillar PvP Combat Center (World PvP / Battlegrounds / 1v1 Duels)
-- Spacious 854 x 600 layout, lazily instantiated on first visit, zero idle OnUpdate.

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local VV = AC.VisualViews
local CONTENT_W = VV.CONTENT_W
local CONTENT_H = VV.CONTENT_H
local ClearPool = VV.ClearPool
local FormatShortDate = VV.FormatShortDate
local AddCardHeader = VV.AddCardHeader

local function GetC()
    return AC.Charts
end

local function FormatCompactNum(n)
    n = math.floor(tonumber(n) or 0)
    local absN = math.abs(n)
    if absN >= 1000000 then
        return string.format("%.2fM", n / 1000000)
    elseif absN >= 10000 then
        return string.format("%.1fk", n / 1000)
    elseif absN >= 1000 then
        return string.format("%d,%03d", math.floor(n / 1000), absN % 1000)
    end
    return tostring(n)
end

local function GetClassDisplayName(token, fallbackName)
    if type(fallbackName) == "string" and fallbackName ~= "" then return fallbackName end
    if AC.PvP and AC.PvP.CLASSIC_CLASSES then
        for _, cc in ipairs(AC.PvP.CLASSIC_CLASSES) do
            if cc.token == token then return L[cc.name] or cc.name end
        end
    end
    return token or ""
end

local function ExtractContinentBadge(raw)
    if type(raw) ~= "string" or raw == "" then return nil end
    local paren = raw:match("%((.-)%)")
    local head = raw:match("^%s*([^%(]+)")
    if head then head = head:gsub("%s+$", "") end
    if paren and paren ~= "" and not paren:match("^%d+$") then
        return paren
    end
    if head and head ~= "" and not head:match("^%d+$") then
        return head
    end
    return raw
end

local function AttachKPIBadge(card)
    local C = GetC()
    card.badge = CreateFrame("Frame", nil, card)
    card.badge:SetSize(64, 18)
    card.badge:SetPoint("TOPRIGHT", -8, -8)
    card.badge.text = card.badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.badge.text:SetPoint("CENTER", 0, 0)
    card.badge:Hide()

    function card:SetBadge(text, isWarn)
        if not text or text == "" then
            self.badge:Hide()
            return
        end
        self.badge.text:SetText(text)
        local w = math.max(46, math.min(96, (self.badge.text:GetStringWidth() or 40) + 14))
        self.badge:SetWidth(w)
        if isWarn then
            C.ApplyBox(self.badge, { 0.28, 0.11, 0.09, 0.94 }, { 0.88, 0.34, 0.30, 0.90 }, 1)
            self.badge.text:SetTextColor(1.0, 0.72, 0.68)
        else
            C.ApplyBox(self.badge, { 0.09, 0.22, 0.15, 0.94 }, { 0.30, 0.76, 0.50, 0.88 }, 1)
            self.badge.text:SetTextColor(0.46, 0.92, 0.64)
        end
        self.badge:Show()
    end
end

function VV.BuildPvPView(parent, ctx)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local subMode = "world" -- "world" | "bg" | "duel"
    local worldChartMode = "class" -- "class" | "zone"
    local bgLogMode = "matches" -- "matches" | "kills"
    local bgFilter = "all" -- "all" | "wsg" | "ab" | "av" | "arena" | "won"
    local duelFilter = "all" -- "all" | "won" | "lost"

    -- ========================================================================
    -- Shared Top 4 Contextual KPI Cards (206 x 68 each across 854px!)
    -- ========================================================================
    v.kpis = {
        k1 = C.CreateKPICard(v, 206, 68, L["终身荣誉击杀"], C.COLORS.textGold, C.COLORS.borderGold),
        k2 = C.CreateKPICard(v, 206, 68, L["PvP 生涯 K/D"], C.COLORS.textRed),
        k3 = C.CreateKPICard(v, 206, 68, L["军衔与本周荣誉"], C.COLORS.textTeal),
        k4 = C.CreateKPICard(v, 206, 68, L["野外宿敌雷达"], C.COLORS.textWarm),
    }
    v.kpis.k1:SetPoint("TOPLEFT", 0, 0)
    v.kpis.k2:SetPoint("TOPLEFT", 216, 0)
    v.kpis.k3:SetPoint("TOPLEFT", 432, 0)
    v.kpis.k4:SetPoint("TOPLEFT", 648, 0)
    AttachKPIBadge(v.kpis.k1)
    AttachKPIBadge(v.kpis.k2)
    AttachKPIBadge(v.kpis.k3)
    AttachKPIBadge(v.kpis.k4)

    -- ========================================================================
    -- SUB-VIEW 1: 野外 PvP (江湖恩怨录 + 暴雪官方野外战报 + 野外击杀流水)
    -- ========================================================================
    local worldHost = CreateFrame("Frame", nil, v)
    worldHost:SetPoint("TOPLEFT", 0, -78)
    worldHost:SetSize(CONTENT_W, CONTENT_H - 78)

    -- Left (462 x 522): Rivals Ledger & Proximity Radar
    local rivalsCard = C.CreateCard(worldHost, 462, 522, { 0.72, 0.24, 0.22, 0.88 })
    rivalsCard:SetPoint("TOPLEFT", 0, 0)
    _, v.rivalsHint = AddCardHeader(rivalsCard, L["江湖恩怨录 · 野外宿敌"], "", { 0.98, 0.48, 0.42 })
    v.rivalsHint:ClearAllPoints()
    v.rivalsHint:SetPoint("TOPLEFT", 12, -26)

    local rTestBtn = C.CreatePillButton(rivalsCard, L["预览预警"], 68, 20, function()
        if AC.Alerts then AC.Alerts.RunTest("rival") end
    end)
    rTestBtn:SetPoint("TOPRIGHT", -10, -7)
    local rManualBtn = C.CreatePillButton(rivalsCard, L["+ 记仇"], 60, 20, function()
        if AC.Dialogs and AC.Dialogs.ShowAddRival then AC.Dialogs.ShowAddRival() end
    end)
    rManualBtn:SetPoint("RIGHT", rTestBtn, "LEFT", -5, 0)
    local rTargetBtn = C.CreatePillButton(rivalsCard, L["+ 记目标"], 68, 20, function()
        if AC.Rivals then AC.Rivals.AddManual() end
    end, true)
    rTargetBtn:SetPoint("RIGHT", rManualBtn, "LEFT", -5, 0)

    v.rivalsScroll = C.CreateScrollArea(rivalsCard, 442, 464)
    v.rivalsScroll:SetPoint("TOPLEFT", 10, -46)
    v.rivalsPool = {}
    v.rivalsEmpty = v.rivalsScroll.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.rivalsEmpty:SetPoint("TOPLEFT", 10, -10)
    v.rivalsEmpty:SetWidth(404)
    v.rivalsEmpty:SetJustifyH("LEFT")
    v.rivalsEmpty:SetSpacing(4)
    v.rivalsEmpty:SetTextColor(0.68, 0.64, 0.56)
    v.rivalsEmpty:Hide()
    v.rManualBtn, v.rTargetBtn = rManualBtn, rTargetBtn

    -- Right Top (380 x 144): Official Blizzard World PvP Report (Compact 2x2 Grid)
    local offCard = C.CreateCard(worldHost, 380, 144, C.COLORS.borderGold)
    offCard:SetPoint("TOPLEFT", 474, 0)
    AddCardHeader(offCard, L["暴雪官方野外战报"], L["服务器永久记录"], C.COLORS.textGold)

    v.worldTiles = {}
    local tileCoords = {
        { 12, -34 }, { 196, -34 },
        { 12, -86 }, { 196, -86 },
    }
    for i = 1, 4 do
        local box = CreateFrame("Frame", nil, offCard)
        box:SetSize(172, 46)
        box:SetPoint("TOPLEFT", tileCoords[i][1], tileCoords[i][2])
        C.ApplyBox(box, { 0.08, 0.070, 0.060, 0.96 }, { 0.30, 0.24, 0.16, 0.80 }, 1)
        box.k = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        box.k:SetPoint("TOPLEFT", 10, -6)
        box.k:SetWidth(152)
        box.k:SetJustifyH("LEFT")
        box.k:SetWordWrap(false)
        box.k:SetTextColor(0.62, 0.56, 0.48)
        box.v = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        box.v:SetPoint("BOTTOMLEFT", 10, 7)
        box.v:SetWidth(152)
        box.v:SetJustifyH("LEFT")
        box.v:SetWordWrap(false)
        v.worldTiles[i] = box
    end

    -- Right Middle (380 x 172): World PvP Class Distribution Donut Pie Chart + Hot Zones Switcher
    local distCard = C.CreateCard(worldHost, 380, 172, C.COLORS.borderSubtle)
    distCard:SetPoint("TOPLEFT", 474, -152)
    v.distTitle = AddCardHeader(distCard, L["野外击杀职业分布"], "", C.COLORS.textTeal)

    v.distZoneBtn = C.CreatePillButton(distCard, L["热门地图"], 64, 20, function()
        worldChartMode = "zone"
        v:Refresh()
    end)
    v.distZoneBtn:SetPoint("TOPRIGHT", -10, -7)
    v.distClassBtn = C.CreatePillButton(distCard, L["职业饼图"], 64, 20, function()
        worldChartMode = "class"
        v:Refresh()
    end)
    v.distClassBtn:SetPoint("RIGHT", v.distZoneBtn, "LEFT", -4, 0)

    -- Sub-panel A: Anti-Aliased Class-Color Donut Chart + Interactive Class Legend
    v.classChartHost = CreateFrame("Frame", nil, distCard)
    v.classChartHost:SetPoint("TOPLEFT", 0, -32)
    v.classChartHost:SetSize(380, 136)

    v.classDonut = C.CreateDonutChart(v.classChartHost, 114)
    v.classDonut:SetPoint("TOPLEFT", 16, -10)

    v.classLegendScroll = C.CreateScrollArea(v.classChartHost, 232, 122)
    v.classLegendScroll:SetPoint("TOPLEFT", 140, -6)
    v.classLegendPool = {}
    v.classEmpty = v.classLegendScroll.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.classEmpty:SetPoint("TOPLEFT", 4, -12)
    v.classEmpty:SetWidth(206)
    v.classEmpty:SetJustifyH("LEFT")
    v.classEmpty:SetSpacing(4)
    v.classEmpty:SetTextColor(0.64, 0.60, 0.52)
    v.classEmpty:Hide()

    -- Sub-panel B: Hot World PvP Zones Bar Breakdown
    v.zoneChartHost = CreateFrame("Frame", nil, distCard)
    v.zoneChartHost:SetPoint("TOPLEFT", 0, -32)
    v.zoneChartHost:SetSize(380, 136)
    v.zoneChartHost:Hide()

    v.worldZoneScroll = C.CreateScrollArea(v.zoneChartHost, 360, 122)
    v.worldZoneScroll:SetPoint("TOPLEFT", 10, -6)
    v.worldZonePool = {}
    v.worldZoneEmpty = v.worldZoneScroll.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.worldZoneEmpty:SetPoint("TOPLEFT", 6, -10)
    v.worldZoneEmpty:SetWidth(332)
    v.worldZoneEmpty:SetJustifyH("LEFT")
    v.worldZoneEmpty:SetSpacing(4)
    v.worldZoneEmpty:SetTextColor(0.64, 0.60, 0.52)
    v.worldZoneEmpty:Hide()

    -- Right Bottom (380 x 190): Recent World Honor Kills Feed
    local wkCard = C.CreateCard(worldHost, 380, 190)
    wkCard:SetPoint("TOPLEFT", 474, -332)
    _, v.wkHint = AddCardHeader(wkCard, L["野外荣誉击杀流水"], "")
    v.wkScroll = C.CreateScrollArea(wkCard, 360, 146)
    v.wkScroll:SetPoint("TOPLEFT", 10, -34)
    v.wkPool = {}
    v.wkEmpty = v.wkScroll.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.wkEmpty:SetPoint("TOPLEFT", 6, -6)
    v.wkEmpty:SetWidth(332)
    v.wkEmpty:SetJustifyH("LEFT")
    v.wkEmpty:SetSpacing(4)
    v.wkEmpty:SetTextColor(0.66, 0.62, 0.54)
    v.wkEmpty:Hide()

    -- ========================================================================
    -- SUB-VIEW 2: 战场 (三大经典战场阵地卡 + 战场日志 & 战场击杀流水)
    -- ========================================================================
    local bgHost = CreateFrame("Frame", nil, v)
    bgHost:SetPoint("TOPLEFT", 0, -78)
    bgHost:SetSize(CONTENT_W, CONTENT_H - 78)
    bgHost:Hide()

    v.bgCardsUI = {}
    for i = 1, 3 do
        local bc = CreateFrame("Button", nil, bgHost)
        bc:SetSize(276, 146)
        bc:SetPoint("TOPLEFT", (i - 1) * 289, 0)
        C.ApplyBox(bc, { 0.095, 0.082, 0.070, 0.96 }, { 0.42, 0.34, 0.22, 0.80 }, 1)

        bc.ico = bc:CreateTexture(nil, "ARTWORK")
        bc.ico:SetSize(30, 30)
        bc.ico:SetPoint("TOPLEFT", 12, -12)
        bc.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        bc.name = bc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        bc.name:SetPoint("TOPLEFT", 50, -11)
        bc.name:SetTextColor(0.98, 0.86, 0.52)

        bc.wl = bc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bc.wl:SetPoint("TOPLEFT", 50, -29)
        bc.wl:SetTextColor(0.56, 0.90, 0.84)

        bc.stats = bc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bc.stats:SetPoint("TOPLEFT", 12, -52)
        bc.stats:SetWidth(252)
        bc.stats:SetJustifyH("LEFT")
        bc.stats:SetWordWrap(false)
        bc.stats:SetTextColor(0.84, 0.78, 0.68)

        bc.repLbl = bc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bc.repLbl:SetPoint("TOPLEFT", 12, -76)
        bc.repLbl:SetWidth(160)
        bc.repLbl:SetJustifyH("LEFT")
        bc.repLbl:SetWordWrap(false)
        bc.repLbl:SetTextColor(0.76, 0.70, 0.58)

        bc.repVal = bc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bc.repVal:SetPoint("TOPRIGHT", -12, -76)
        bc.repVal:SetTextColor(0.94, 0.80, 0.44)

        bc.trk = bc:CreateTexture(nil, "ARTWORK")
        bc.trk:SetPoint("TOPLEFT", 12, -96)
        bc.trk:SetSize(252, 7)
        bc.trk:SetColorTexture(0.16, 0.14, 0.11, 0.96)
        bc.fl = bc:CreateTexture(nil, "OVERLAY")
        bc.fl:SetPoint("LEFT", bc.trk, "LEFT", 0, 0)
        bc.fl:SetHeight(7)
        bc.fl:SetColorTexture(0.88, 0.34, 0.30, 0.95)

        bc.mastery = bc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bc.mastery:SetPoint("BOTTOMLEFT", 12, 12)
        bc.mastery:SetWidth(252)
        bc.mastery:SetJustifyH("LEFT")
        bc.mastery:SetWordWrap(false)
        bc.mastery:SetTextColor(0.62, 0.58, 0.50)

        v.bgCardsUI[i] = bc
    end

    local bgLogCard = C.CreateCard(bgHost, CONTENT_W, 364, C.COLORS.borderSubtle)
    bgLogCard:SetPoint("TOPLEFT", 0, -158)

    v.bgModeBtns = {}
    local bmMatch = C.CreatePillButton(bgLogCard, L["战场历史战报"], 96, 22, function() bgLogMode = "matches"; v:Refresh() end)
    bmMatch:SetPoint("TOPLEFT", 12, -10)
    local bmKills = C.CreatePillButton(bgLogCard, L["战场击杀流水"], 96, 22, function() bgLogMode = "kills"; v:Refresh() end)
    bmKills:SetPoint("LEFT", bmMatch, "RIGHT", 6, 0)
    v.bgModeBtns.matches, v.bgModeBtns.kills = bmMatch, bmKills

    v.bgFilterBtns = {}
    local bgFDefs = {
        { key = "all",   label = L["全部"],   w = 48 },
        { key = "wsg",   label = L["战歌"],   w = 48 },
        { key = "ab",    label = L["阿拉希"], w = 58 },
        { key = "av",    label = L["奥山"],   w = 48 },
        { key = "arena", label = L["竞技场"], w = 58 },
        { key = "won",   label = L["仅胜场"], w = 58 },
    }
    local bfx = 0
    for i = #bgFDefs, 1, -1 do
        local fd = bgFDefs[i]
        local fb = C.CreatePillButton(bgLogCard, fd.label, fd.w, 22, function()
            bgFilter = fd.key
            v:Refresh()
        end)
        fb:SetPoint("TOPRIGHT", -12 - bfx, -10)
        bfx = bfx + fd.w + 5
        v.bgFilterBtns[fd.key] = fb
    end

    v.bgLogScroll = C.CreateScrollArea(bgLogCard, CONTENT_W - 20, 312)
    v.bgLogScroll:SetPoint("TOPLEFT", 10, -42)
    v.bgMatchPool = {}
    v.bgKillPool = {}
    v.bgLogEmpty = v.bgLogScroll.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.bgLogEmpty:SetPoint("TOPLEFT", 12, -14)
    v.bgLogEmpty:SetWidth(CONTENT_W - 64)
    v.bgLogEmpty:SetJustifyH("LEFT")
    v.bgLogEmpty:SetSpacing(4)
    v.bgLogEmpty:SetTextColor(0.66, 0.62, 0.54)
    v.bgLogEmpty:Hide()

    -- ========================================================================
    -- SUB-VIEW 3: 插旗 (全职业胜率榜 + 最近插旗切磋流水)
    -- ========================================================================
    local duelHost = CreateFrame("Frame", nil, v)
    duelHost:SetPoint("TOPLEFT", 0, -78)
    duelHost:SetSize(CONTENT_W, CONTENT_H - 78)
    duelHost:Hide()

    -- Left (380 x 522): 9-Class Matchup Win-Rate Board
    local classCard = C.CreateCard(duelHost, 380, 522, C.COLORS.borderGold)
    classCard:SetPoint("TOPLEFT", 0, 0)
    AddCardHeader(classCard, L["全职业插旗胜率榜"], L["9 大经典职业"], C.COLORS.textGold)

    v.duelClassBars = {}
    for i = 1, 9 do
        local row = CreateFrame("Frame", nil, classCard)
        row:SetSize(356, 46)
        row:SetPoint("TOPLEFT", 12, -38 - (i - 1) * 52)
        C.ApplyBox(row, { 0.075, 0.068, 0.058, 0.94 }, { 0.28, 0.23, 0.16, 0.72 }, 1)

        row.cls = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.cls:SetPoint("TOPLEFT", 10, -7)
        row.stat = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.stat:SetPoint("TOPRIGHT", -10, -8)
        row.trk = row:CreateTexture(nil, "ARTWORK")
        row.trk:SetPoint("BOTTOMLEFT", 10, 9)
        row.trk:SetSize(336, 7)
        row.trk:SetColorTexture(0.16, 0.14, 0.11, 0.96)
        row.fl = row:CreateTexture(nil, "OVERLAY")
        row.fl:SetPoint("LEFT", row.trk, "LEFT", 0, 0)
        row.fl:SetHeight(7)

        v.duelClassBars[i] = row
    end

    -- Right (462 x 522): Duel Match Log
    local duelCard = C.CreateCard(duelHost, 462, 522)
    duelCard:SetPoint("TOPLEFT", 392, 0)
    _, v.duelHint = AddCardHeader(duelCard, L["插旗切磋流水"], "")
    v.duelHint:ClearAllPoints()
    v.duelHint:SetPoint("TOPLEFT", 12, -26)

    v.duelFilterBtns = {}
    local dfDefs = {
        { key = "all",  label = L["全部"],   w = 50 },
        { key = "won",  label = L["仅胜场"], w = 60 },
        { key = "lost", label = L["仅败场"], w = 60 },
    }
    local dfx = 0
    for i = #dfDefs, 1, -1 do
        local fd = dfDefs[i]
        local fb = C.CreatePillButton(duelCard, fd.label, fd.w, 20, function()
            duelFilter = fd.key
            v:Refresh()
        end)
        fb:SetPoint("TOPRIGHT", -10 - dfx, -7)
        dfx = dfx + fd.w + 5
        v.duelFilterBtns[fd.key] = fb
    end

    v.duelScroll = C.CreateScrollArea(duelCard, 442, 464)
    v.duelScroll:SetPoint("TOPLEFT", 10, -46)
    v.duelPool = {}
    v.duelEmpty = v.duelScroll.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.duelEmpty:SetPoint("TOPLEFT", 10, -10)
    v.duelEmpty:SetWidth(404)
    v.duelEmpty:SetJustifyH("LEFT")
    v.duelEmpty:SetSpacing(4)
    v.duelEmpty:SetTextColor(0.68, 0.64, 0.56)
    v.duelEmpty:Hide()

    function v:SetSubMode(mode, skipRefresh)
        if mode == "rivals" then mode = "world" end
        if mode ~= "world" and mode ~= "bg" and mode ~= "duel" then
            mode = "world"
        end
        subMode = mode
        if not skipRefresh then self:Refresh() end
    end

    function v:Refresh()
        if not AC.PvP or not AC.PvP.GetSummary then return end
        local charKey = ctx.getCharKey()
        local isSelfChar = (charKey == AC.charKey)
        local d = AC.PvP.GetSummary(charKey)

        worldHost:SetShown(subMode == "world")
        bgHost:SetShown(subMode == "bg")
        duelHost:SetShown(subMode == "duel")

        -- 1. Contextual Top 4 KPIs
        if subMode == "world" then
            self.kpis.k1.title:SetText(L["终身荣誉击杀"])
            self.kpis.k1:SetData(tostring(d.lifetimeHK or 0),
                string.format(L["野外 %d · 战场 %d"], d.worldHK or 0, d.bgHK or 0))
            self.kpis.k1:SetBadge((d.todayHK or 0) > 0 and string.format(L["今日 +%d"], d.todayHK) or nil, false)

            self.kpis.k2.title:SetText(L["PvP 生涯 K/D"])
            self.kpis.k2:SetData(d.kdText or "--",
                string.format(L["被玩家击杀 %d 次"], d.pvpDeaths or 0))
            self.kpis.k2:SetBadge(ExtractContinentBadge(d.topContinent), false)

            self.kpis.k3.title:SetText(L["军衔与本周荣誉"])
            self.kpis.k3:SetData(d.rankName or L["无军衔"],
                string.format(L["本周 %d杀 · +%s 荣誉"], d.thisWeekHK or 0, FormatCompactNum(d.thisWeekHonor or 0)))
            self.kpis.k3:SetBadge((d.rankProgress or 0) > 0 and string.format("%d%%", d.rankProgress) or nil, false)

            local radarOn = AC.GetSetting("alertRivalRadar") ~= false
            self.kpis.k4.title:SetText(L["野外宿敌雷达"])
            self.kpis.k4:SetData(string.format(L["%d 人"], #(d.rivals or {})),
                (d.pendingRivals or 0) > 0 and string.format(L["待雪耻 %d 人 · 已复仇 %d"], d.pendingRivals, d.rivalAvenged or 0)
                or L["狭路相逢全屏猩红预警"])
            self.kpis.k4:SetBadge(radarOn and L["雷达开启"] or L["雷达关闭"], not radarOn)

        elseif subMode == "bg" then
            self.kpis.k1.title:SetText(L["战场场次与胜率"])
            self.kpis.k1:SetData(string.format(L["%d 场 · %d%%"], d.bgTotalMatches or 0, d.bgWinRate or 0),
                string.format(L["%d胜 %d负"], d.bgWins or 0, d.bgLosses or 0))
            self.kpis.k1:SetBadge((d.bgWinRate or 0) >= 50 and (d.bgTotalMatches or 0) > 0 and L["胜率领跑"] or nil, false)

            self.kpis.k2.title:SetText(L["战场人头 / 荣誉击杀"])
            self.kpis.k2:SetData(string.format("%d / %d", d.bgTotalKB or 0, d.bgTotalHK or 0),
                string.format(L["已记录战场击杀 %d 次"], #(d.bgKills or {})))
            self.kpis.k2:SetBadge(nil)

            self.kpis.k3.title:SetText(L["战场累计荣誉"])
            self.kpis.k3:SetData("+" .. FormatCompactNum(d.bgTotalHonor or 0),
                string.format(L["本周荣誉 +%s"], FormatCompactNum(d.thisWeekHonor or 0)))
            self.kpis.k3:SetBadge(nil)

            self.kpis.k4.title:SetText(L["单场巅峰数据"])
            if (d.bgMaxHeal or 0) > (d.bgMaxDmg or 0) and (d.bgMaxHeal or 0) > 0 then
                self.kpis.k4:SetData(L["治疗 "] .. FormatCompactNum(d.bgMaxHeal), d.bgMaxHealName or L["战场"])
            elseif (d.bgMaxDmg or 0) > 0 then
                self.kpis.k4:SetData(L["伤害 "] .. FormatCompactNum(d.bgMaxDmg), d.bgMaxDmgName or L["战场"])
            else
                self.kpis.k4:SetData("--", L["打完一场战场自动留档"])
            end
            self.kpis.k4:SetBadge(nil)

        else -- duel
            self.kpis.k1.title:SetText(L["插旗总场次"])
            self.kpis.k1:SetData(string.format(L["%d 场"], d.duelTotal or 0),
                string.format(L["胜率 %d%%"], d.duelWinRate or 0))
            self.kpis.k1:SetBadge((d.duelTotal or 0) > 0 and string.format("%d%%", d.duelWinRate or 0) or nil, (d.duelWinRate or 0) < 50)

            self.kpis.k2.title:SetText(L["插旗胜负战绩"])
            self.kpis.k2:SetData(string.format(L["%d胜 · %d负"], d.duelWins or 0, d.duelLosses or 0),
                L["主城门口与野外 1v1 切磋"])
            self.kpis.k2:SetBadge(nil)

            self.kpis.k3.title:SetText(L["最长连胜纪录"])
            self.kpis.k3:SetData(string.format(L["%d 连胜"], d.duelBestStreak or 0),
                string.format(L["当前连胜 %d 场"], d.duelStreak or 0))
            self.kpis.k3:SetBadge((d.duelStreak or 0) >= 3 and L["手感火热"] or nil, false)

            self.kpis.k4.title:SetText(L["克制 / 苦主职业"])
            if d.bestDuelClass then
                local subTxt = (d.worstDuelClass and d.worstDuelClass.token ~= d.bestDuelClass.token)
                    and string.format(L["苦主：%s (%d%%)"], d.worstDuelClass.name, d.worstDuelClass.winRate)
                    or string.format(L["%d胜 %d负"], d.bestDuelClass.wins, d.bestDuelClass.losses)
                self.kpis.k4:SetData(string.format(L["最擅打 %s (%d%%)"], d.bestDuelClass.name, d.bestDuelClass.winRate), subTxt)
            else
                self.kpis.k4:SetData("--", L["切磋几场自动算出职业克制"])
            end
            self.kpis.k4:SetBadge(nil)
        end

        -- ====================================================================
        -- RENDER SUB-VIEW 1: 野外 PvP
        -- ====================================================================
        if subMode == "world" then
            local rivals = d.rivals or {}
            self.rivalsHint:SetText(#rivals > 0
                and string.format(L["已追踪 %d 名野外宿敌"], #rivals)
                or "")

            self.rManualBtn:SetShown(isSelfChar)
            self.rTargetBtn:SetShown(isSelfChar)
            ClearPool(self.rivalsPool)
            self.rivalsEmpty:Hide()
            local ry = 0
            for idx, rv in ipairs(rivals) do
                local row = self.rivalsPool[idx]
                if not row then
                    row = CreateFrame("Frame", nil, self.rivalsScroll.content)
                    row:SetSize(424, 50)
                    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.name:SetPoint("TOPLEFT", 10, -7)
                    row.name:SetWidth(240)
                    row.name:SetJustifyH("LEFT")
                    row.name:SetWordWrap(false)
                    row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.sub:SetPoint("BOTTOMLEFT", 10, 7)
                    row.sub:SetWidth(286)
                    row.sub:SetJustifyH("LEFT")
                    row.sub:SetWordWrap(false)
                    row.sub:SetTextColor(0.66, 0.62, 0.54)
                    row.score = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.score:SetPoint("TOPRIGHT", -34, -8)
                    row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.tag:SetPoint("BOTTOMRIGHT", -34, 7)
                    row.delBtn = C.CreatePillButton(row, "×", 20, 20, nil)
                    row.delBtn:SetPoint("RIGHT", -8, 0)
                    self.rivalsPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -ry)
                local pending = ((rv.deaths or 0) > 0 and (rv.kills or 0) == 0)
                C.ApplyBox(row,
                    pending and { 0.16, 0.065, 0.06, 0.94 } or { 0.085, 0.078, 0.068, 0.92 },
                    pending and { 0.78, 0.28, 0.24, 0.88 } or { 0.30, 0.24, 0.16, 0.72 }, 1)
                local cr, cg, cb = AC.GetClassColorRGB(rv.classToken)
                local lvTxt = (rv.level and rv.level > 0) and ("Lv." .. tostring(rv.level)) or "Lv.??"
                local clsTxt = (rv.className and rv.className ~= "") and (" " .. rv.className) or ""
                row.name:SetText(string.format("%s  |cFF9C907C(%s%s)|r", rv.name or "", lvTxt, clsTxt))
                row.name:SetTextColor(cr, cg, cb)
                local noteStr = (rv.note and rv.note ~= "") and (" · " .. rv.note) or ""
                row.sub:SetText(string.format("%s · %s%s", rv.lastZone or L["艾泽拉斯"], FormatShortDate(rv.lastSeenAt), noteStr))
                row.score:SetText(string.format(L["%d胜 %d负"], rv.kills or 0, rv.deaths or 0))
                row.score:SetTextColor((rv.kills or 0) >= (rv.deaths or 0) and 0.46 or 0.96, (rv.kills or 0) >= (rv.deaths or 0) and 0.92 or 0.48, (rv.kills or 0) >= (rv.deaths or 0) and 0.64 or 0.44)
                row.tag:SetText(pending and L["待雪耻"] or (rv.manual and L["盯防中"] or L["已交锋"]))
                row.tag:SetTextColor(pending and 0.98 or 0.72, pending and 0.46 or 0.76, pending and 0.42 or 0.68)
                row.delBtn:SetShown(isSelfChar)
                local rName = rv.name
                row.delBtn:SetScript("OnClick", function()
                    if AC.Rivals and rName then AC.Rivals.Remove(rName) end
                end)
                row:Show()
                ry = ry + 54
            end
            if #rivals == 0 then
                self.rivalsEmpty:SetText(L["暂无野外宿敌记录。\n野外遇袭/反杀将自动建档，或选中目标点右上「+ 记目标」。"])
                self.rivalsEmpty:Show()
                ry = 72
            end
            self.rivalsScroll:SetContentHeight(math.max(10, ry))

            -- Right Top: Official Blizzard World PvP Stats + Hot Zones
            local tileVals = {
                { L["世界荣誉消灭"],     tostring(d.worldHK or 0),                                   { 0.96, 0.82, 0.44 } },
                { L["被敌对阵营消灭"],   tostring(d.pvpDeaths or 0),                                 { 0.96, 0.48, 0.44 } },
                { L["最常杀敌大陆"],     d.topContinent or L["暂无记录"],                             { 0.48, 0.90, 0.86 } },
                { L["昨日 / 上周击杀"],  string.format("%d / %d", d.yesterdayHK or 0, d.lastWeekHK or 0), { 0.88, 0.84, 0.76 } },
            }
            for i = 1, 4 do
                local t = self.worldTiles[i]
                t.k:SetText(tileVals[i][1])
                t.v:SetText(tileVals[i][2])
                t.v:SetTextColor(tileVals[i][3][1], tileVals[i][3][2], tileVals[i][3][3])
            end
            -- Right Middle: World PvP Class Distribution Donut Chart / Hot Zones Switcher
            self.distClassBtn:SetActive(worldChartMode == "class")
            self.distZoneBtn:SetActive(worldChartMode == "zone")
            self.classChartHost:SetShown(worldChartMode == "class")
            self.zoneChartHost:SetShown(worldChartMode == "zone")

            if worldChartMode == "class" then
                self.distTitle:SetText(L["野外击杀职业分布"])
                local wClasses = d.worldClasses or {}
                local totalClsKills = 0
                for _, wc in ipairs(wClasses) do totalClsKills = totalClsKills + (wc.count or 0) end

                local slices = {}
                for _, wc in ipairs(wClasses) do
                    local cr, cg, cb = AC.GetClassColorRGB(wc.token)
                    table.insert(slices, {
                        value = wc.count or 0,
                        r = cr, g = cg, b = cb,
                        token = wc.token,
                        label = GetClassDisplayName(wc.token),
                    })
                end

                if totalClsKills > 0 then
                    local topSlice = slices[1]
                    local mainTxt = string.format(L["%d 杀"], totalClsKills)
                    local subTxt = (#slices == 1 and topSlice)
                        and (topSlice.label .. " 100%")
                        or string.format(L["%d 个职业"], #slices)
                    local mainRGB = (#slices == 1 and topSlice) and { topSlice.r, topSlice.g, topSlice.b } or { 0.98, 0.84, 0.46 }
                    self.classDonut:SetData(slices, mainTxt, subTxt, mainRGB)
                else
                    self.classDonut:SetData({}, "--", L["待收录职业"], { 0.62, 0.56, 0.48 })
                end

                ClearPool(self.classLegendPool)
                self.classEmpty:Hide()
                local cy = 0
                local donutRef = self.classDonut
                for idx, sl in ipairs(slices) do
                    local row = self.classLegendPool[idx]
                    if not row then
                        row = CreateFrame("Button", nil, self.classLegendScroll.content)
                        row:SetSize(214, 21)
                        row.bg = row:CreateTexture(nil, "BACKGROUND")
                        row.bg:SetAllPoints(row)
                        row.bg:SetColorTexture(0.96, 0.82, 0.44, 0.0)
                        row.swatch = row:CreateTexture(nil, "ARTWORK")
                        row.swatch:SetSize(8, 8)
                        row.swatch:SetPoint("LEFT", 5, 0)
                        row.nm = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        row.nm:SetPoint("LEFT", 18, 0)
                        row.nm:SetWidth(94)
                        row.nm:SetJustifyH("LEFT")
                        row.nm:SetWordWrap(false)
                        row.stat = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        row.stat:SetPoint("RIGHT", -5, 0)
                        row.stat:SetJustifyH("RIGHT")
                        self.classLegendPool[idx] = row
                    end
                    local pct = math.floor(((sl.value or 0) / math.max(1, totalClsKills)) * 100 + 0.5)
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", 0, -cy)
                    row.swatch:SetColorTexture(sl.r, sl.g, sl.b, 1.0)
                    row.nm:SetText(sl.label)
                    row.nm:SetTextColor(sl.r, sl.g, sl.b)
                    row.stat:SetText(string.format(L["%d杀 · %d%%"], sl.value or 0, pct))
                    row.stat:SetTextColor(0.84, 0.80, 0.72)

                    local slRef, pctRef = sl, pct
                    row:SetScript("OnEnter", function(s)
                        s.bg:SetColorTexture(slRef.r, slRef.g, slRef.b, 0.14)
                        donutRef:SetCenterText(slRef.label, string.format(L["%d杀 · %d%%"], slRef.value or 0, pctRef), slRef.r, slRef.g, slRef.b)
                    end)
                    row:SetScript("OnLeave", function(s)
                        s.bg:SetColorTexture(0.96, 0.82, 0.44, 0.0)
                        donutRef:RestoreCenter()
                    end)
                    row:Show()
                    cy = cy + 23
                end
                if #slices == 0 then
                    self.classEmpty:SetText(L["野外击杀敌对玩家后，自动按职业着色绘制环形分布图（盗贼 / 法师 / 战士…）。\n\n悬停任意职业可高亮占比。"])
                    self.classEmpty:Show()
                    cy = 84
                end
                self.classLegendScroll:SetContentHeight(math.max(10, cy))
            else
                self.distTitle:SetText(L["野外热门交战地图"])
                ClearPool(self.worldZonePool)
                self.worldZoneEmpty:Hide()
                local wz = d.worldZones or {}
                local maxZ = (wz[1] and wz[1].count) or 1
                local zy = 0
                for idx, z in ipairs(wz) do
                    if idx > 10 then break end
                    local bar = self.worldZonePool[idx]
                    if not bar then
                        bar = C.CreateHorizontalBarRow(self.worldZoneScroll.content, 344, false)
                        self.worldZonePool[idx] = bar
                    end
                    bar:ClearAllPoints()
                    bar:SetPoint("TOPLEFT", 0, -zy)
                    bar:SetRow(string.format("%d. %s", idx, z.zone), string.format(L["%d 次交锋"], z.count),
                        (z.count or 0) / math.max(1, maxZ), idx == 1 and "red" or "gold")
                    bar:Show()
                    zy = zy + 29
                end
                if #wz == 0 then
                    self.worldZoneEmpty:SetText(d.topContinent
                        and string.format(L["官方主战大陆：%s（野外击杀后自动统计具体地图排行）"], d.topContinent)
                        or L["野外击杀敌对玩家后，将自动绘制热门交战地图排行。"])
                    self.worldZoneEmpty:Show()
                    zy = 54
                end
                self.worldZoneScroll:SetContentHeight(math.max(10, zy))
            end

            -- Right Bottom: Recent World Honor Kills Feed (42px tall rows -> zero text overlap!)
            local wKills = d.worldKills or {}
            self.wkHint:SetText(string.format(L["%d 条实时记录"], #wKills))
            ClearPool(self.wkPool)
            self.wkEmpty:Hide()
            local wy = 0
            for idx, kl in ipairs(wKills) do
                if idx > 40 then break end
                local row = self.wkPool[idx]
                if not row then
                    row = CreateFrame("Frame", nil, self.wkScroll.content)
                    row:SetSize(344, 42)
                    C.ApplyBox(row, { 0.085, 0.076, 0.066, 0.90 }, { 0.28, 0.22, 0.16, 0.65 }, 1)
                    row.top = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.top:SetPoint("TOPLEFT", 10, -6)
                    row.top:SetWidth(244)
                    row.top:SetJustifyH("LEFT")
                    row.top:SetWordWrap(false)
                    row.bot = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.bot:SetPoint("BOTTOMLEFT", 10, 6)
                    row.bot:SetWidth(244)
                    row.bot:SetJustifyH("LEFT")
                    row.bot:SetWordWrap(false)
                    row.bot:SetTextColor(0.60, 0.56, 0.48)
                    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.right:SetPoint("RIGHT", -10, 0)
                    row.right:SetTextColor(0.96, 0.80, 0.44)
                    self.wkPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -wy)
                local cr, cg, cb = AC.GetClassColorRGB(kl.classToken)
                local vName = kl.victimName or L["敌对阵营玩家"]
                local clsDisp = GetClassDisplayName(kl.classToken, kl.className)
                local vTag = ""
                if (kl.victimLevel or 0) > 0 and clsDisp ~= "" then
                    vTag = string.format(" · Lv.%d %s", kl.victimLevel, clsDisp)
                elseif clsDisp ~= "" then
                    vTag = " · " .. clsDisp
                elseif (kl.victimLevel or 0) > 0 then
                    vTag = string.format(" · Lv.%d", kl.victimLevel)
                end
                row.top:SetText(string.format(L["击败 %s"], vName) .. vTag)
                row.top:SetTextColor(cr, cg, cb)
                local guildPart = (kl.victimGuild and kl.victimGuild ~= "") and (" <" .. kl.victimGuild .. ">") or ""
                row.bot:SetText(string.format("%s · %s%s", kl.zone or L["艾泽拉斯"], FormatShortDate(kl.ts), guildPart))
                row.right:SetText((kl.honor or 0) > 0 and string.format(L["+%d 荣誉"], kl.honor) or L["荣誉击杀"])
                row:Show()
                wy = wy + 46
            end
            if #wKills == 0 then
                if (d.worldHK or 0) > 0 then
                    self.wkEmpty:SetText(string.format(L["尚无实时明细（官方累计 %d 次世界荣誉击杀）"], d.worldHK))
                else
                    self.wkEmpty:SetText(L["暂无野外荣誉击杀明细"])
                end
                self.wkEmpty:Show()
                wy = 42
            end
            self.wkScroll:SetContentHeight(math.max(10, wy))
            return
        end

        -- ====================================================================
        -- RENDER SUB-VIEW 2: 战场 (三大经典战场阵地卡 + 历史战报 / 战场击杀)
        -- ====================================================================
        if subMode == "bg" then
            for i = 1, 3 do
                local ui = self.bgCardsUI[i]
                local c = d.bgCards and d.bgCards[i]
                if c then
                    ui.ico:SetTexture(c.icon)
                    ui.name:SetText(c.name)
                    if (c.matches or 0) > 0 then
                        ui.wl:SetText(string.format(L["%d 场 · %d胜%d负 (%d%%)"], c.matches, c.wins, c.losses, c.winRate))
                    else
                        ui.wl:SetText(L["尚无完整出战记录"])
                    end
                    ui.stats:SetText(string.format(L["人头 %d · 荣誉击杀 %d · 荣誉 +%s"], c.kb or 0, c.hk or 0, FormatCompactNum(c.honor or 0)))
                    ui.repLbl:SetText(c.repName or "")
                    ui.repVal:SetText(string.format("%s (%d%%)", c.repLabel or "", c.repPct or 0))
                    ui.fl:SetWidth(math.max(2, math.floor(252 * math.min(1, (c.repPct or 0) / 100))))
                    local mPct = (c.masteryMax or 42000) > 0 and math.floor(((c.masteryCur or 0) / (c.masteryMax or 42000)) * 100) or 0
                    ui.mastery:SetText(c.masteryDone and L["★ 传承「主宰」已达成"] or string.format(L["传承主宰：%d / %d (%d%%)"], c.masteryCur or 0, c.masteryMax or 42000, mPct))

                    local isSel = (bgFilter == c.key)
                    ui:SetBackdropBorderColor(isSel and 0.96 or 0.42, isSel and 0.78 or 0.34, isSel and 0.34 or 0.22, isSel and 1.0 or 0.80)
                    local bKey = c.key
                    ui:SetScript("OnClick", function()
                        bgFilter = (bgFilter == bKey) and "all" or bKey
                        v:Refresh()
                    end)
                end
            end

            for k, b in pairs(self.bgModeBtns) do b:SetActive(bgLogMode == k) end
            for k, b in pairs(self.bgFilterBtns) do
                b:SetShown(not (bgLogMode == "kills" and k == "won"))
                b:SetActive(bgFilter == k)
            end

            ClearPool(self.bgMatchPool)
            ClearPool(self.bgKillPool)
            self.bgLogEmpty:Hide()
            local by = 0
            if bgLogMode == "matches" then
                local list = {}
                for _, m in ipairs(d.matches or {}) do
                    if bgFilter == "all"
                        or (bgFilter == "won" and m.won == true)
                        or (m.bgKey == bgFilter) then
                        table.insert(list, m)
                    end
                end
                for idx, m in ipairs(list) do
                    local row = self.bgMatchPool[idx]
                    if not row then
                        row = CreateFrame("Frame", nil, self.bgLogScroll.content)
                        row:SetSize(CONTENT_W - 38, 44)
                        row.badge = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                        row.badge:SetPoint("LEFT", 10, 0)
                        row.badge:SetWidth(46)
                        row.badge:SetJustifyH("CENTER")
                        row.title = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                        row.title:SetPoint("TOPLEFT", 64, -6)
                        row.title:SetWidth(280)
                        row.title:SetJustifyH("LEFT")
                        row.title:SetWordWrap(false)
                        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        row.sub:SetPoint("BOTTOMLEFT", 64, 6)
                        row.sub:SetWidth(340)
                        row.sub:SetJustifyH("LEFT")
                        row.sub:SetWordWrap(false)
                        row.sub:SetTextColor(0.62, 0.58, 0.50)
                        row.kda = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        row.kda:SetPoint("TOPRIGHT", -12, -7)
                        row.kda:SetTextColor(0.96, 0.84, 0.50)
                        row.perf = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        row.perf:SetPoint("BOTTOMRIGHT", -12, 6)
                        row.perf:SetTextColor(0.54, 0.88, 0.84)
                        self.bgMatchPool[idx] = row
                    end
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", 0, -by)
                    local bBg = (m.won == true) and { 0.075, 0.14, 0.095, 0.94 } or ((m.won == false) and { 0.15, 0.07, 0.065, 0.94 } or { 0.09, 0.082, 0.072, 0.92 })
                    local bBd = (m.won == true) and { 0.30, 0.76, 0.48, 0.80 } or ((m.won == false) and { 0.78, 0.30, 0.26, 0.80 } or { 0.34, 0.28, 0.20, 0.72 })
                    C.ApplyBox(row, bBg, bBd, 1)
                    if m.won == true then
                        row.badge:SetText(L["胜利"])
                        row.badge:SetTextColor(0.46, 0.92, 0.64)
                    elseif m.won == false then
                        row.badge:SetText(L["败北"])
                        row.badge:SetTextColor(0.98, 0.46, 0.42)
                    else
                        row.badge:SetText(L["出战"])
                        row.badge:SetTextColor(0.84, 0.76, 0.58)
                    end
                    row.title:SetText(m.name or L["战场"])
                    row.title:SetTextColor(0.96, 0.90, 0.76)
                    row.sub:SetText(string.format(L["%s · 耗时 %s"], FormatShortDate(m.ts), AC.FormatShortDuration(m.elapsedSec or 0)))
                    row.kda:SetText(string.format(L["人头 %d · 荣誉击杀 %d · 阵亡 %d"], m.kb or 0, m.hk or 0, m.deaths or 0))
                    local metric = ((m.healing or 0) > (m.damage or 0) and (m.healing or 0) > 0)
                        and (L["治疗 "] .. FormatCompactNum(m.healing))
                        or (L["伤害 "] .. FormatCompactNum(m.damage or 0))
                    row.perf:SetText(string.format(L["荣誉 +%s · %s"], FormatCompactNum(m.honor or 0), metric))
                    row:Show()
                    by = by + 48
                end
                if #list == 0 then
                    self.bgLogEmpty:SetText(L["尚未记录到符合条件的战场出战档案。\n今后打完战歌峡谷、阿拉希盆地、奥特兰克山谷或竞技场后，胜负、人头、荣誉与伤害治疗将自动永久归档！"])
                    self.bgLogEmpty:Show()
                    by = 66
                end
            else -- BG kills feed
                local list = {}
                for _, kl in ipairs(d.bgKills or {}) do
                    if bgFilter == "all" or bgFilter == "won" or (kl.bgKey == bgFilter) then
                        table.insert(list, kl)
                    end
                end
                for idx, kl in ipairs(list) do
                    if idx > 80 then break end
                    local row = self.bgKillPool[idx]
                    if not row then
                        row = CreateFrame("Frame", nil, self.bgLogScroll.content)
                        row:SetSize(CONTENT_W - 38, 34)
                        row.badge = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        row.badge:SetPoint("LEFT", 10, 0)
                        row.badge:SetWidth(100)
                        row.badge:SetJustifyH("LEFT")
                        row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        row.title:SetPoint("LEFT", 116, 0)
                        row.title:SetWidth(360)
                        row.title:SetJustifyH("LEFT")
                        row.kda = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        row.kda:SetPoint("RIGHT", -12, 0)
                        row.kda:SetTextColor(0.96, 0.80, 0.44)
                        self.bgKillPool[idx] = row
                    end
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", 0, -by)
                    C.ApplyBox(row, { 0.088, 0.076, 0.072, 0.92 }, { 0.34, 0.24, 0.22, 0.70 }, 1)
                    row.badge:SetText("[" .. (kl.zone or L["战场"]) .. "]")
                    row.badge:SetTextColor(0.98, 0.54, 0.48)
                    local cr, cg, cb = AC.GetClassColorRGB(kl.classToken)
                    row.title:SetText(string.format(L["击败 %s  ·  Lv.%d  ·  %s"], kl.victimName or L["敌对阵营玩家"], kl.level or 1, FormatShortDate(kl.ts)))
                    row.title:SetTextColor(cr, cg, cb)
                    row.kda:SetText((kl.honor or 0) > 0 and string.format(L["+%d 荣誉"], kl.honor) or L["战场荣誉击杀"])
                    row:Show()
                    by = by + 38
                end
                if #list == 0 then
                    self.bgLogEmpty:SetText(L["进入阿拉希盆地、战歌峡谷或奥特兰克山谷击败敌对玩家后，每一笔荣誉击杀都将自动记入此处！"])
                    self.bgLogEmpty:Show()
                    by = 62
                end
            end
            self.bgLogScroll:SetContentHeight(math.max(10, by))
            return
        end

        -- ====================================================================
        -- RENDER SUB-VIEW 3: 插旗 (9 大经典职业胜率榜 + 插旗切磋流水)
        -- ====================================================================
        for i = 1, 9 do
            local row = self.duelClassBars[i]
            local cm = d.duelClasses and d.duelClasses[i]
            if cm then
                local cr, cg, cb = AC.GetClassColorRGB(cm.token)
                row.cls:SetText(cm.name or cm.token)
                row.cls:SetTextColor(cr, cg, cb)
                if (cm.total or 0) > 0 then
                    row.stat:SetText(string.format(L["%d胜 %d负 · %d%%"], cm.wins, cm.losses, cm.winRate))
                    row.stat:SetTextColor(cm.winRate >= 50 and 0.46 or 0.96, cm.winRate >= 50 and 0.92 or 0.50, cm.winRate >= 50 and 0.64 or 0.44)
                    row.fl:SetWidth(math.max(4, math.floor(336 * (cm.winRate / 100))))
                    row.fl:SetColorTexture(cr, cg, cb, 0.92)
                else
                    row.stat:SetText(L["尚未切磋"])
                    row.stat:SetTextColor(0.50, 0.46, 0.40)
                    row.fl:SetWidth(2)
                    row.fl:SetColorTexture(0.28, 0.24, 0.18, 0.50)
                end
                row:Show()
            else
                row:Hide()
            end
        end

        for k, b in pairs(self.duelFilterBtns) do b:SetActive(duelFilter == k) end
        local dList = {}
        for _, dl in ipairs(d.duels or {}) do
            if duelFilter == "all"
                or (duelFilter == "won" and dl.won == true)
                or (duelFilter == "lost" and dl.won == false) then
                table.insert(dList, dl)
            end
        end
        self.duelHint:SetText(string.format(L["共 %d 场切磋记录"], #dList))
        ClearPool(self.duelPool)
        self.duelEmpty:Hide()
        local dy = 0
        for idx, dl in ipairs(dList) do
            if idx > 80 then break end
            local row = self.duelPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.duelScroll.content)
                row:SetSize(424, 42)
                row.badge = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                row.badge:SetPoint("LEFT", 10, 0)
                row.badge:SetWidth(36)
                row.badge:SetJustifyH("CENTER")
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                row.name:SetPoint("TOPLEFT", 52, -6)
                row.name:SetWidth(240)
                row.name:SetJustifyH("LEFT")
                row.name:SetWordWrap(false)
                row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.sub:SetPoint("BOTTOMLEFT", 52, 6)
                row.sub:SetWidth(260)
                row.sub:SetJustifyH("LEFT")
                row.sub:SetWordWrap(false)
                row.sub:SetTextColor(0.62, 0.58, 0.50)
                row.dt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.dt:SetPoint("RIGHT", -10, 0)
                row.dt:SetTextColor(0.68, 0.64, 0.54)
                self.duelPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -dy)
            C.ApplyBox(row,
                dl.won and { 0.075, 0.14, 0.095, 0.94 } or { 0.15, 0.07, 0.065, 0.94 },
                dl.won and { 0.30, 0.76, 0.48, 0.80 } or { 0.78, 0.30, 0.26, 0.80 }, 1)
            row.badge:SetText(dl.won and L["胜"] or L["负"])
            row.badge:SetTextColor(dl.won and 0.46 or 0.98, dl.won and 0.92 or 0.46, dl.won and 0.64 or 0.42)
            local cr, cg, cb = AC.GetClassColorRGB(dl.classToken)
            local clsTag = (dl.className and dl.className ~= "") and ("  ·  " .. dl.className) or ""
            row.name:SetText((dl.opponent or L["冒险者"]) .. clsTag)
            row.name:SetTextColor(cr, cg, cb)
            row.sub:SetText(string.format("%s · Lv.%d", dl.zone or L["艾泽拉斯"], dl.level or 1))
            row.dt:SetText(FormatShortDate(dl.ts))
            row:Show()
            dy = dy + 46
        end
        if #dList == 0 then
            self.duelEmpty:SetText(L["尚未记录插旗切磋战绩。\n在暴风城、铁炉堡、奥格瑞玛门口或野外完成任意 1v1 决斗，胜负、对手职业与连胜都将自动归档！"])
            self.duelEmpty:Show()
            dy = 68
        end
        self.duelScroll:SetContentHeight(math.max(10, dy))
    end

    return v
end
