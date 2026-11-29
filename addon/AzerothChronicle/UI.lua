-- Azeroth Chronicle: 900x560 Full In-Game Dark-Gold Companion Dashboard (v0.5.0)
-- 100% native WoW Lua UI: Left Sidebar + Battle.net Account Character Switcher + 7 Full Views + Native Charts.
-- Lazy-built on first open (zero idle overhead), zero taint, zero CLEU.

local _, AC = ...

local MEDIA = "Interface\\AddOns\\AzerothChronicle\\Media\\"
local PANEL_W, PANEL_H = 928, 588
local SIDEBAR_W = 202
local CONTENT_X = SIDEBAR_W + 12
local CONTENT_W = PANEL_W - CONTENT_X - 14 -- 700

local activeTab = "overview"
local selectedCharKey = nil
local legacyFilter = "all"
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
        title:SetText("记录成长随笔（自动绑定当前等级与地图）")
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
                AC.Print("已写入成长随笔：|cFFFFE8A3" .. text .. "|r")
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
        title:SetText("导出艾泽拉斯行纪复盘（Ctrl+C / Cmd+C 复制）")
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
-- 2. Main Panel View Builders (Lazy Constructed)
-- ============================================================================

local views = {}
local navButtons = {}
local charDropdown = nil

local function ClearPool(pool)
    if not pool then return end
    for i = 1, #pool do
        pool[i]:Hide()
    end
end

-- Helper: Section Header inside a card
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

-- ----------------------------------------------------------------------------
-- VIEW 1: 冒险总览 (Overview)
-- ----------------------------------------------------------------------------
local function BuildOverviewView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- Archetype Hero Banner (leaves 34px right for Close button)
    local hero = C.CreateCard(v, CONTENT_W - 34, 58, C.COLORS.borderGold)
    hero:SetPoint("TOPLEFT", 0, 0)
    local hSub = hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hSub:SetPoint("TOPLEFT", 14, -8)
    hSub:SetText("专属无限服冒险画像")
    hSub:SetTextColor(0.62, 0.56, 0.47)

    v.archetypeTitle = hero:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.archetypeTitle:SetPoint("TOPLEFT", 14, -27)
    v.archetypeTitle:SetTextColor(0.96, 0.80, 0.42)

    v.traitsText = hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.traitsText:SetPoint("TOPRIGHT", -14, -30)
    v.traitsText:SetTextColor(0.54, 0.88, 0.82)

    -- 6 KPI Cards Row (6*110 + 5*8 = 700, h = 66 for zero overlap)
    local kpiDefs = {
        { key = "played",  title = "总冒险时长", color = C.COLORS.textWarm },
        { key = "legacy",  title = "★ 传承印记", color = C.COLORS.textGold, border = C.COLORS.borderGold },
        { key = "gold",    title = "当前财富",   color = C.COLORS.textGold },
        { key = "quests",  title = "完成任务",   color = C.COLORS.textTeal },
        { key = "flights", title = "飞行航次",   color = C.COLORS.textBlue },
        { key = "deaths",  title = "阵亡 / 宿敌", color = C.COLORS.textRed },
    }
    v.kpis = {}
    local kw = 110
    local kgap = 8
    for i, def in ipairs(kpiDefs) do
        local k = C.CreateKPICard(v, kw, 66, def.title, def.color, def.border)
        k:SetPoint("TOPLEFT", (i - 1) * (kw + kgap), -68)
        v.kpis[def.key] = k
    end

    -- Middle Row (h = 206): Left Ring (196) + Mid BarChart (296) + Right Milestones (192)
    local ringCard = C.CreateCard(v, 196, 206)
    ringCard:SetPoint("TOPLEFT", 0, -144)
    AddCardHeader(ringCard, "当前等级进度", "")
    v.ring = C.CreateCircularProgressRing(ringCard, 108)
    v.ring:SetPoint("TOP", ringCard, "TOP", 0, -34)

    v.ringLine1 = ringCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.ringLine1:SetPoint("BOTTOM", ringCard, "BOTTOM", 0, 26)
    v.ringLine1:SetTextColor(0.76, 0.70, 0.60)

    v.ringLine2 = ringCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.ringLine2:SetPoint("BOTTOM", ringCard, "BOTTOM", 0, 10)
    v.ringLine2:SetTextColor(0.48, 0.88, 0.82)

    local chartCard = C.CreateCard(v, 296, 206)
    chartCard:SetPoint("TOPLEFT", 204, -144)
    AddCardHeader(chartCard, "升级耗时趋势", "悬停柱体看详情")
    v.levelChart = C.CreateVerticalBarChart(chartCard, 278, 166)
    v.levelChart:SetPoint("TOPLEFT", 8, -32)

    local msCard = C.CreateCard(v, 192, 206)
    msCard:SetPoint("TOPLEFT", 508, -144)
    AddCardHeader(msCard, "高光里程碑", "")
    v.msRows = {}
    for i = 1, 5 do
        local r = CreateFrame("Frame", nil, msCard)
        r:SetSize(172, 30)
        r:SetPoint("TOPLEFT", 10, -34 - (i - 1) * 33)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(16, 16)
        r.icon:SetPoint("TOPLEFT", 0, -2)
        r.title = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.title:SetPoint("TOPLEFT", 22, 0)
        r.title:SetWidth(150)
        r.title:SetJustifyH("LEFT")
        r.title:SetWordWrap(false)
        r.title:SetTextColor(0.92, 0.86, 0.74)
        r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.sub:SetPoint("TOPLEFT", 22, -14)
        r.sub:SetWidth(150)
        r.sub:SetJustifyH("LEFT")
        r.sub:SetWordWrap(false)
        r.sub:SetTextColor(0.55, 0.50, 0.42)
        v.msRows[i] = r
    end

    -- Bottom Row (h = 194): Left Top Zones (346) + Right Legacy Sprint (346)
    local zoneCard = C.CreateCard(v, 346, 194)
    zoneCard:SetPoint("TOPLEFT", 0, -360)
    AddCardHeader(zoneCard, "停留最久地图 TOP 4", "已剔除挂机")
    v.zoneBars = {}
    for i = 1, 4 do
        local bar = C.CreateHorizontalBarRow(zoneCard, 320, false)
        bar:SetPoint("TOPLEFT", 13, -36 - (i - 1) * 37)
        v.zoneBars[i] = bar
    end

    local legCard = C.CreateCard(v, 346, 194, C.COLORS.borderGold)
    legCard:SetPoint("TOPLEFT", 354, -360)
    AddCardHeader(legCard, "★ 传承冲刺雷达 & 战网贡献", "跨角色汇总", C.COLORS.textGold)
    v.legBars = {}
    for i = 1, 2 do
        local bar = C.CreateHorizontalBarRow(legCard, 320, true)
        bar:SetPoint("TOPLEFT", 13, -36 - (i - 1) * 50)
        v.legBars[i] = bar
    end

    local famBox = CreateFrame("Button", nil, legCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    famBox:SetSize(320, 36)
    famBox:SetPoint("BOTTOMLEFT", 13, 12)
    C.ApplyBox(famBox, { 0.14, 0.11, 0.07, 0.95 }, { 0.52, 0.40, 0.20, 0.85 }, 1)
    v.famSummary = famBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.famSummary:SetPoint("LEFT", 10, 0)
    v.famSummary:SetWidth(240)
    v.famSummary:SetJustifyH("LEFT")
    v.famSummary:SetWordWrap(false)
    v.famSummary:SetTextColor(0.95, 0.84, 0.58)
    local goLbl = famBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    goLbl:SetPoint("RIGHT", -10, 0)
    goLbl:SetText("查看家族谱 >")
    goLbl:SetTextColor(0.48, 0.88, 0.82)
    famBox:SetScript("OnClick", function()
        AC.OpenTab("legacy")
    end)

    function v:Refresh()
        local ov = AC.Analytics.GetOverview(selectedCharKey)
        if not ov then return end

        self.archetypeTitle:SetText(ov.archetypeTitle)
        self.traitsText:SetText(table.concat(ov.traits or {}, "  ·  "))

        self.kpis.played:SetData(
            string.format("%.1f h", (ov.totalPlayedSec or 0) / 3600),
            string.format("踏足 %d 张地图", ov.zonesVisited or 0)
        )
        local legVal = ov.legacyTotal > 0
            and string.format("%d / %d", ov.legacyCompleted, ov.legacyTotal)
            or string.format("%d 项", ov.legacyCompleted)
        self.kpis.legacy:SetData(legVal, "无限服传承挑战")
        self.kpis.gold:SetData(AC.FormatMoney(ov.moneyCopper), "当前随身余额")
        self.kpis.quests:SetData(tostring(ov.totalQuests), string.format("击杀 %d", ov.totalKills))
        self.kpis.flights:SetData(string.format("%d 次", ov.totalFlights), AC.FormatShortDuration(ov.totalFlightSeconds))
        self.kpis.deaths:SetData(string.format("%d 次", ov.totalDeaths), ov.nemesisName)

        self.ring:SetProgress(ov.level, ov.xpPct)
        local paceStr = "本级 " .. AC.FormatShortDuration(ov.levelPlayedSec)
        if ov.isLive and AC.GetLiveXPRate then
            local rate, eta = AC.GetLiveXPRate()
            if eta and eta > 0 then
                paceStr = paceStr .. " · 约" .. AC.FormatShortDuration(eta) .. "升级"
            elseif rate and rate > 0 then
                paceStr = paceStr .. string.format(" · %d XP/h", math.floor(rate))
            end
        end
        self.ringLine1:SetText(paceStr)

        if ov.isLive and AC.Heritage then
            local curExp = AC.Heritage.GetCurrentZoneExplore()
            if curExp then
                self.ringLine2:SetText(string.format("%s · %d/%d%s",
                    curExp.zoneKey or curExp.name, curExp.cur, curExp.max, curExp.completed and " (已完成)" or ""))
            else
                local _, z = AC.GetPlayerMapInfo()
                self.ringLine2:SetText("当前位置：" .. (z or ""))
            end
        else
            self.ringLine2:SetText("离线档案：" .. (ov.meta.realm or "无限服"))
        end

        local lj = AC.Analytics.GetLevelJourney(selectedCharKey, 1, 60)
        self.levelChart:SetData(lj.bars, "h", "升级后自动绘制每级耗时柱图")

        for i = 1, 5 do
            local m = ov.recentMilestones[i]
            local row = self.msRows[i]
            if m then
                row.icon:SetTexture(MILESTONE_ICONS[m.type] or MILESTONE_ICONS.achievement)
                row.title:SetText(m.title or "")
                row.sub:SetText(string.format("Lv.%d · %s", m.level or 1, m.zone or ""))
                row:Show()
            else
                row:Hide()
            end
        end

        local maxZoneSec = (ov.topZones[1] and ov.topZones[1].activeSec) or 1
        local accents = { "gold", "teal", "blue", "muted" }
        for i = 1, 4 do
            local z = ov.topZones[i]
            local bar = self.zoneBars[i]
            if z then
                bar:SetRow(
                    z.zone,
                    string.format("%s · %d任务", AC.FormatShortDuration(z.activeSec), z.quests),
                    z.activeSec / math.max(1, maxZoneSec),
                    accents[i],
                    nil,
                    z.zone,
                    {
                        "有效停留：" .. AC.FormatDuration(z.activeSec),
                        string.format("活跃等级：Lv.%d - Lv.%d", z.minLv, z.maxLv),
                        string.format("完成任务：%d | 阵亡：%d", z.quests, z.deaths),
                    }
                )
                bar:Show()
            else
                bar:Hide()
            end
        end

        local leg = AC.Analytics.GetAccountLegacyProgress("all")
        local sprintList = {}
        for _, ch in ipairs(leg.challenges or {}) do
            if not ch.completed and #sprintList < 2 then
                table.insert(sprintList, ch)
            end
        end
        for i = 1, 2 do
            local ch = sprintList[i]
            local bar = self.legBars[i]
            if ch then
                local missStr = (#(ch.missing or {}) > 0)
                    and ("尚缺：" .. table.concat(ch.missing, "、", 1, math.min(3, #ch.missing)))
                    or (ch.catName or "传承挑战")
                bar:SetRow(
                    ch.name,
                    string.format("%d/%d (%d%%)", ch.cur, ch.max, ch.pct),
                    ch.pct / 100,
                    ch.isExplore and "teal" or "gold",
                    missStr,
                    ch.name,
                    {
                        string.format("分类：%s | 进度：%d/%d (%d%%)", ch.catName, ch.cur, ch.max, ch.pct),
                        missStr,
                    }
                )
                bar:Show()
            else
                if i == 1 then
                    bar:SetRow("进入游戏 3 秒后自动扫描传承挑战", "等待数据", 0.05, "muted", "重启加载后可查看顺路探索与冲刺清单")
                    bar:Show()
                else
                    bar:Hide()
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
-- VIEW 2: 传承家族谱 (Legacy Family Tree — WoW Forever Signature)
-- ----------------------------------------------------------------------------
local function BuildLegacyView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local header = v:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", 2, -4)
    header:SetText("★ 战网传承家族谱 & 顺路探索雷达")
    header:SetTextColor(0.96, 0.80, 0.42)

    -- Filter pills
    local filterDefs = {
        { key = "all",     label = "全部" },
        { key = "sprint",  label = "冲刺 >=50%" },
        { key = "explore", label = "区域探索" },
        { key = "done",    label = "已达成" },
    }
    v.filterBtns = {}
    local fx = 280
    for _, fd in ipairs(filterDefs) do
        local bw = (fd.key == "sprint") and 86 or 66
        local b = C.CreatePillButton(v, fd.label, bw, 22, function()
            legacyFilter = fd.key
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", fx, -3)
        v.filterBtns[fd.key] = b
        fx = fx + bw + 6
    end

    local rescanBtn = C.CreatePillButton(v, "重扫", 48, 22, function()
        if AC.Heritage then
            AC.Heritage.ScanAll()
            AC.Print("已重新扫描无限服传承挑战数据。")
            v:Refresh()
        end
    end, true)
    rescanBtn:SetPoint("TOPLEFT", fx + 4, -3)

    -- 4 KPI Cards (4*169 + 3*8 = 700, h = 66)
    v.kpis = {
        total  = C.CreateKPICard(v, 169, 66, "全账号传承总进度", C.COLORS.textGold, C.COLORS.borderGold),
        exp    = C.CreateKPICard(v, 169, 66, "区域探索制霸",     C.COLORS.textTeal),
        chars  = C.CreateKPICard(v, 169, 66, "战网参与角色",     C.COLORS.textBlue),
        unlock = C.CreateKPICard(v, 169, 66, "已刻入传承印记",   C.COLORS.textWarm),
    }
    v.kpis.total:SetPoint("TOPLEFT", 0, -34)
    v.kpis.exp:SetPoint("TOPLEFT", 177, -34)
    v.kpis.chars:SetPoint("TOPLEFT", 354, -34)
    v.kpis.unlock:SetPoint("TOPLEFT", 531, -34)

    -- Left Top: Current Zone Radar (270x148)
    local radarCard = C.CreateCard(v, 270, 148, C.COLORS.borderGold)
    radarCard:SetPoint("TOPLEFT", 0, -110)
    AddCardHeader(radarCard, "当前地图顺路雷达", "", C.COLORS.textTeal)
    v.radarTitle = radarCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.radarTitle:SetPoint("TOPLEFT", 12, -34)
    v.radarTitle:SetWidth(246)
    v.radarTitle:SetJustifyH("LEFT")
    v.radarTitle:SetTextColor(0.96, 0.88, 0.70)

    v.radarBar = C.CreateHorizontalBarRow(radarCard, 246, false)
    v.radarBar:SetPoint("TOPLEFT", 12, -56)

    v.radarMissing = radarCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.radarMissing:SetPoint("TOPLEFT", 12, -92)
    v.radarMissing:SetWidth(246)
    v.radarMissing:SetJustifyH("LEFT")
    v.radarMissing:SetTextColor(0.76, 0.72, 0.64)

    -- Left Bottom: Family Contributions (270x286)
    local famCard = C.CreateCard(v, 270, 286)
    famCard:SetPoint("TOPLEFT", 0, -268)
    AddCardHeader(famCard, "战网角色传承贡献榜", "跨小号汇总")
    v.famScroll = C.CreateScrollArea(famCard, 250, 244)
    v.famScroll:SetPoint("TOPLEFT", 10, -34)
    v.famPool = {}

    -- Right Top: Challenges Scroll List (422x246)
    local chCard = C.CreateCard(v, 422, 246)
    chCard:SetPoint("TOPLEFT", 278, -110)
    _, v.chHint = AddCardHeader(chCard, "传承挑战进度清单", "悬停查看缺漏子区")
    v.chScroll = C.CreateScrollArea(chCard, 402, 204)
    v.chScroll:SetPoint("TOPLEFT", 10, -34)
    v.chPool = {}

    -- Right Bottom: Account-Wide Unlock Timeline (422x188)
    local ulCard = C.CreateCard(v, 422, 188)
    ulCard:SetPoint("TOPLEFT", 278, -366)
    AddCardHeader(ulCard, "全账号传承点亮编年史", "角色 · 等级 · 地点")
    v.ulScroll = C.CreateScrollArea(ulCard, 402, 146)
    v.ulScroll:SetPoint("TOPLEFT", 10, -34)
    v.ulPool = {}

    function v:Refresh()
        for k, b in pairs(self.filterBtns) do
            b:SetActive(k == legacyFilter)
        end

        local data = AC.Analytics.GetAccountLegacyProgress(legacyFilter)
        local s = data.summary

        local totStr = s.total > 0 and string.format("%d / %d", s.completed, s.total) or string.format("%d 项", s.completed)
        local pctStr = s.total > 0 and string.format("总完成率 %.1f%%", (s.completed / s.total) * 100) or "进游戏自动建立完整目录"
        self.kpis.total:SetData(totStr, pctStr)

        local expStr = s.exploreTotal > 0 and string.format("%d / %d", s.exploreCompleted, s.exploreTotal) or "--"
        self.kpis.exp:SetData(expStr, "艾泽拉斯大地图探索")
        self.kpis.chars:SetData(string.format("%d 名", s.familyChars), "已收录战网角色")
        self.kpis.unlock:SetData(string.format("%d 条", s.unlockCount), "含历史成就自动回填")

        -- Current Zone Radar
        local curExp = AC.Heritage and AC.Heritage.GetCurrentZoneExplore() or nil
        if curExp then
            self.radarTitle:SetText(curExp.name)
            self.radarBar:SetRow(
                curExp.completed and "本图已全境制霸" or "探索进度",
                string.format("%d / %d (%d%%)", curExp.cur, curExp.max, curExp.pct),
                curExp.pct / 100,
                curExp.completed and "gold" or "teal"
            )
            self.radarBar:Show()
            if curExp.completed then
                self.radarMissing:SetText("当前地图所有子区域均已点亮，可前往下一区域继续探险！")
            elseif #(curExp.missing or {}) > 0 then
                self.radarMissing:SetText("尚缺子区：" .. table.concat(curExp.missing, "、", 1, math.min(5, #curExp.missing)))
            else
                self.radarMissing:SetText("探索进行中，靠近未开迷雾区域即可自动推进。")
            end
        else
            local _, z = AC.GetPlayerMapInfo()
            self.radarTitle:SetText("当前区域：" .. (z or "未知区域"))
            self.radarBar:Hide()
            self.radarMissing:SetText("当前所在区域（如主城或副本）无对应野外地图探索传承，进入野外练级地图后将自动激活顺路雷达。")
        end

        -- Family Contributions
        ClearPool(self.famPool)
        local fy = 0
        for idx, fc in ipairs(data.familyContributions or {}) do
            local row = self.famPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.famScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(232, 46)
                C.ApplyBox(row, { 0.11, 0.095, 0.082, 0.92 }, { 0.34, 0.28, 0.20, 0.72 }, 1)
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                row.name:SetPoint("TOPLEFT", 8, -6)
                row.cnt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.cnt:SetPoint("TOPRIGHT", -8, -7)
                row.cnt:SetTextColor(0.95, 0.80, 0.42)
                row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.sub:SetPoint("TOPLEFT", 8, -25)
                row.sub:SetWidth(216)
                row.sub:SetJustifyH("LEFT")
                row.sub:SetWordWrap(false)
                row.sub:SetTextColor(0.62, 0.57, 0.49)
                self.famPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -fy)
            local cr, cg, cb = AC.GetClassColorRGB(fc.classToken)
            row.name:SetText(string.format("%s (Lv.%d)", fc.charName, fc.level))
            row.name:SetTextColor(cr, cg, cb)
            row.cnt:SetText(string.format("点亮 %d 项", fc.count))
            local preview = (#(fc.items or {}) > 0) and table.concat(fc.items, "、", 1, math.min(3, #fc.items)) or "尚未记录点亮项"
            row.sub:SetText(preview)
            row:Show()
            fy = fy + 52
        end
        self.famScroll:SetContentHeight(math.max(10, fy))

        -- Challenges list
        ClearPool(self.chPool)
        local cy = 0
        local list = data.challenges or {}
        self.chHint:SetText(string.format("共 %d 项 · 滚轮翻页", #list))
        for idx = 1, math.min(60, #list) do
            local ch = list[idx]
            local bar = self.chPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.chScroll.content, 382, true)
                self.chPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -cy)
            local miss = (#(ch.missing or {}) > 0)
                and ("尚缺：" .. table.concat(ch.missing, "、", 1, math.min(4, #ch.missing)))
                or (ch.completed and ("已达成" .. (ch.earnedDate ~= "" and (" · " .. ch.earnedDate) or "")) or ch.catName)
            local accent = ch.completed and "gold" or (ch.isExplore and "teal" or "blue")
            bar:SetRow(
                string.format("[%s] %s", ch.catName, ch.name),
                string.format("%d/%d (%d%%)", ch.cur, ch.max, ch.pct),
                ch.pct / 100,
                accent,
                miss,
                ch.name,
                {
                    string.format("分类：%s | 完成度：%d/%d (%d%%)", ch.catName, ch.cur, ch.max, ch.pct),
                    miss,
                }
            )
            bar:Show()
            cy = cy + 46
        end
        self.chScroll:SetContentHeight(math.max(10, cy))

        -- Unlock Timeline
        ClearPool(self.ulPool)
        local uy = 0
        local ulist = data.unlockHistory or {}
        for idx = 1, math.min(40, #ulist) do
            local u = ulist[idx]
            local row = self.ulPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.ulScroll.content)
                row:SetSize(382, 26)
                row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.left:SetPoint("LEFT", 2, 0)
                row.left:SetWidth(246)
                row.left:SetJustifyH("LEFT")
                row.left:SetWordWrap(false)
                row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.right:SetPoint("RIGHT", -2, 0)
                row.right:SetJustifyH("RIGHT")
                row.right:SetTextColor(0.58, 0.53, 0.45)
                self.ulPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -uy)
            local tagColor = u.isExplore and "|cFF7DE0D6★|r " or "|cFFF2CC73★|r "
            row.left:SetText(string.format("%s%s  |cFF9E8E75(%s Lv.%d)|r", tagColor, u.name, u.charName, u.level or 1))
            local loc = (u.subzone and u.subzone ~= "") and (u.zone .. "·" .. u.subzone) or (u.zone or "")
            row.right:SetText(loc .. "  " .. FormatShortDate(u.unlockedAt))
            row:Show()
            uy = uy + 26
        end
        if #ulist == 0 then
            local empty = self.ulPool[1]
            if not empty then
                empty = CreateFrame("Frame", nil, self.ulScroll.content)
                empty:SetSize(382, 26)
                empty.left = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                empty.left:SetPoint("LEFT", 4, 0)
                empty.right = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                empty.right:SetPoint("RIGHT", -4, 0)
                self.ulPool[1] = empty
            end
            empty:ClearAllPoints()
            empty:SetPoint("TOPLEFT", 0, -4)
            empty.left:SetText("|cFF968770达成任意传承挑战后，将在此永久记录达成角色、等级与坐标。|r")
            empty.right:SetText("")
            empty:Show()
            uy = 30
        end
        self.ulScroll:SetContentHeight(math.max(10, uy))
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 3: 升级编年史 (Level Chronicle)
-- ----------------------------------------------------------------------------
local function BuildChronicleView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local header = v:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", 2, -4)
    header:SetText("▲ 升级编年史 & 等级段切片分析")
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
        -- Newest level first in table
        for i = #lj.rows, 1, -1 do
            local item = lj.rows[i]
            local idx = #lj.rows - i + 1
            local row = self.rowPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.scroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
                row.src:SetWidth(220)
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
-- VIEW 4: 地图与航旅 (Zones & Flights)
-- ----------------------------------------------------------------------------
local function BuildZonesView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local header = v:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", 2, -4)
    header:SetText("◎ 艾泽拉斯航旅统计 & 地图足迹全览")
    header:SetTextColor(0.54, 0.72, 0.96)

    -- Flight Card (h = 214)
    local flCard = C.CreateCard(v, CONTENT_W, 214)
    flCard:SetPoint("TOPLEFT", 0, -32)
    AddCardHeader(flCard, "狮鹫 / 双足飞龙航旅档案", "起飞到落地自动记录 · 零帧率开销", C.COLORS.textBlue)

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

    -- Zones Table Card (h = 298)
    local zCard = C.CreateCard(v, CONTENT_W, 298)
    zCard:SetPoint("TOPLEFT", 0, -256)
    _, v.zHint = AddCardHeader(zCard, "地图足迹排行榜（剔除 AFK 挂机）", "悬停查看活跃等级段与阵亡次数")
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
            row.left:SetText("|cFF8C7E69下次乘坐狮鹫或双足飞龙落地后，将自动记录起终点航线、耗时与花费。|r")
            row.right:SetText("")
            row:Show()
            fy = 28
        end
        self.flightScroll:SetContentHeight(math.max(10, fy))

        -- Zones list
        ClearPool(self.zonePool)
        local zy = 0
        local zones = zf.zones or {}
        local maxSec = (zones[1] and zones[1].activeSec) or 1
        self.zHint:SetText(string.format("累计踏足 %d 张地图 · 滚轮翻页", #zones))
        local accents = { "gold", "teal", "blue" }
        for idx, z in ipairs(zones) do
            local bar = self.zonePool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.zoneScroll.content, CONTENT_W - 36, false)
                self.zonePool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -zy)
            bar:SetRow(
                string.format("%d. %s  |cFF8E826E(Lv.%d-%d)|r", idx, z.zone, z.minLv, z.maxLv),
                string.format("%s · %d任务 · %d阵亡", AC.FormatDuration(z.activeSec), z.quests, z.deaths),
                z.activeSec / math.max(1, maxSec),
                accents[((idx - 1) % 3) + 1],
                nil,
                z.zone,
                {
                    "有效停留：" .. AC.FormatDuration(z.activeSec),
                    string.format("到访次数：%d | 活跃等级：Lv.%d - Lv.%d", z.visits, z.minLv, z.maxLv),
                    string.format("完成任务：%d | 阵亡：%d", z.quests, z.deaths),
                }
            )
            bar:Show()
            zy = zy + 33
        end
        self.zoneScroll:SetContentHeight(math.max(10, zy))
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 5: 宿敌与战友 (Nemesis & Companions)
-- ----------------------------------------------------------------------------
local function BuildNemesisView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local header = v:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", 2, -4)
    header:SetText("◆ 宿敌复仇榜、黄金搭档与猎杀画像")
    header:SetTextColor(0.92, 0.48, 0.48)

    -- Left Top: Nemesis List (346x264)
    local nemCard = C.CreateCard(v, 346, 264)
    nemCard:SetPoint("TOPLEFT", 0, -32)
    AddCardHeader(nemCard, "最大宿敌 & 复仇进度", "杀你最多的怪物，报仇了吗？", C.COLORS.textRed)
    v.nemScroll = C.CreateScrollArea(nemCard, 326, 222)
    v.nemScroll:SetPoint("TOPLEFT", 10, -34)
    v.nemPool = {}

    -- Left Bottom: Recent Deaths (346x248)
    local dCard = C.CreateCard(v, 346, 248)
    dCard:SetPoint("TOPLEFT", 0, -306)
    AddCardHeader(dCard, "近期阵亡记录", "等级 · 地点 · 凶手")
    v.dScroll = C.CreateScrollArea(dCard, 326, 206)
    v.dScroll:SetPoint("TOPLEFT", 10, -34)
    v.dPool = {}

    -- Right Top: Golden Companions (346x216)
    local compCard = C.CreateCard(v, 346, 216)
    compCard:SetPoint("TOPLEFT", 354, -32)
    AddCardHeader(compCard, "黄金搭档（并肩作战榜）", "同队累计时长", C.COLORS.textTeal)
    v.compScroll = C.CreateScrollArea(compCard, 326, 174)
    v.compScroll:SetPoint("TOPLEFT", 10, -34)
    v.compPool = {}

    -- Right Bottom: Top Hunted Mobs (346x296)
    local huntCard = C.CreateCard(v, 346, 296)
    huntCard:SetPoint("TOPLEFT", 354, -258)
    AddCardHeader(huntCard, "猎杀最多生物 TOP 10", "零 CLEU 经验击杀统计")
    v.huntScroll = C.CreateScrollArea(huntCard, 326, 254)
    v.huntScroll:SetPoint("TOPLEFT", 10, -34)
    v.huntPool = {}

    function v:Refresh()
        local nc = AC.Analytics.GetNemesisAndCompanions(selectedCharKey)

        -- Nemeses
        ClearPool(self.nemPool)
        local ny = 0
        local maxD = (nc.nemeses[1] and nc.nemeses[1].deaths) or 1
        for idx, n in ipairs(nc.nemeses or {}) do
            local bar = self.nemPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.nemScroll.content, 304, true)
                self.nemPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -ny)
            local badge = n.avenged and ("|cFF6EE39B已复仇 x" .. tostring(n.kills) .. "|r") or "|cFFF08080待雪耻|r"
            bar:SetRow(
                n.name,
                string.format("杀你 %d 次 · %s", n.deaths, badge),
                n.deaths / math.max(1, maxD),
                "red",
                string.format("最近交锋：Lv.%d · %s", n.lastLevel, n.lastZone)
            )
            bar:Show()
            ny = ny + 46
        end
        if #(nc.nemeses or {}) == 0 then
            local bar = self.nemPool[1]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.nemScroll.content, 304, true)
                self.nemPool[1] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -4)
            bar:SetRow("目前尚无宿敌记录", "不败之身", 0.05, "teal", "继续保持谨慎走位，艾泽拉斯为你喝彩！")
            bar:Show()
            ny = 46
        end
        self.nemScroll:SetContentHeight(math.max(10, ny))

        -- Recent Deaths
        ClearPool(self.dPool)
        local dy = 0
        for idx, d in ipairs(nc.recentDeaths or {}) do
            local row = self.dPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.dScroll.content)
                row:SetSize(304, 24)
                row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.left:SetPoint("LEFT", 2, 0)
                row.left:SetWidth(200)
                row.left:SetJustifyH("LEFT")
                row.left:SetWordWrap(false)
                row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.right:SetPoint("RIGHT", -2, 0)
                row.right:SetTextColor(0.58, 0.53, 0.45)
                self.dPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -dy)
            row.left:SetText(string.format("|cFFF08080Lv.%d|r %s · %s", d.level or 1, d.zone or "", d.killerName or "未知"))
            row.right:SetText(FormatShortDate(d.diedAt))
            row:Show()
            dy = dy + 24
        end
        self.dScroll:SetContentHeight(math.max(10, dy))

        -- Companions
        ClearPool(self.compPool)
        local cy = 0
        local maxCSec = (nc.companions[1] and nc.companions[1].seconds) or 1
        for idx, cp in ipairs(nc.companions or {}) do
            local bar = self.compPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.compScroll.content, 306, false)
                self.compPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -cy)
            bar:SetRow(
                string.format("%s %s", cp.name, cp.className ~= "" and ("(" .. cp.className .. ")") or ""),
                AC.FormatDuration(cp.seconds),
                cp.seconds / math.max(1, maxCSec),
                "teal"
            )
            bar:Show()
            cy = cy + 32
        end
        if #(nc.companions or {}) == 0 then
            local bar = self.compPool[1]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.compScroll.content, 306, false)
                self.compPool[1] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -4)
            bar:SetRow("暂未记录组队搭档（独行侠模式）", "--", 0.04, "muted")
            bar:Show()
            cy = 34
        end
        self.compScroll:SetContentHeight(math.max(10, cy))

        -- Top Hunted
        ClearPool(self.huntPool)
        local hy = 0
        local maxK = (nc.hunted[1] and nc.hunted[1].kills) or 1
        for idx = 1, math.min(12, #(nc.hunted or {})) do
            local h = nc.hunted[idx]
            local bar = self.huntPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.huntScroll.content, 306, false)
                self.huntPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -hy)
            local rTag = (h.rank == "elite" or h.rank == "rareelite" or h.rank == "worldboss") and " [精英]" or ""
            bar:SetRow(
                string.format("%d. %s%s", idx, h.name, rTag),
                string.format("%d 次", h.kills),
                h.kills / math.max(1, maxK),
                "gold"
            )
            bar:Show()
            hy = hy + 32
        end
        self.huntScroll:SetContentHeight(math.max(10, hy))
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 6: 财富账本 (Gold Ledger)
-- ----------------------------------------------------------------------------
local function BuildGoldView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local header = v:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", 2, -4)
    header:SetText("★ 艾泽拉斯财富账本 & 收支拆解")
    header:SetTextColor(0.96, 0.80, 0.42)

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

    -- Mid Row (h = 228): Left Category Breakdown (370) + Right Biggest Expenses (322)
    local catCard = C.CreateCard(v, 370, 228)
    catCard:SetPoint("TOPLEFT", 0, -110)
    AddCardHeader(catCard, "收支来源拆解", "青=净收入 · 红=净支出")
    v.catScroll = C.CreateScrollArea(catCard, 350, 186)
    v.catScroll:SetPoint("TOPLEFT", 10, -34)
    v.catPool = {}

    local expCard = C.CreateCard(v, 322, 228)
    expCard:SetPoint("TOPLEFT", 378, -110)
    AddCardHeader(expCard, "最大单笔开销 TOP 8", "技能 / 修理 / 飞行 / 拍卖", C.COLORS.textRed)
    v.expScroll = C.CreateScrollArea(expCard, 302, 186)
    v.expScroll:SetPoint("TOPLEFT", 10, -34)
    v.expPool = {}

    -- Bottom Row (h = 206): Net Worth by Level Vertical Chart
    local nwCard = C.CreateCard(v, CONTENT_W, 206)
    nwCard:SetPoint("TOPLEFT", 0, -348)
    AddCardHeader(nwCard, "随等级变化的随身资产快照（金币）", "悬停柱体查看各等级财富")
    v.nwChart = C.CreateVerticalBarChart(nwCard, CONTENT_W - 24, 166)
    v.nwChart:SetPoint("TOPLEFT", 12, -32)

    function v:Refresh()
        local ga = AC.Analytics.GetGoldAnalytics(selectedCharKey)
        self.kpis.bal:SetData(AC.FormatMoney(ga.currentCopper), "当前持有")
        self.kpis.inc:SetData("+" .. AC.FormatMoney(ga.totalIn), "任务/拾取/售卖等")
        self.kpis.exp:SetData("-" .. AC.FormatMoney(ga.totalOut), "修理/飞行/训练等")
        if ga.richestDay then
            self.kpis.rich:SetData("+" .. AC.FormatMoney(ga.richestNet), ga.richestDay)
        else
            self.kpis.rich:SetData("--", "等待更多收支记录")
        end

        -- Categories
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
                bar = C.CreateHorizontalBarRow(self.catScroll.content, 330, false)
                self.catPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -cy)
            local isPos = c.net >= 0
            bar:SetRow(
                string.format("%s  |cFF8C7E69(%d笔)|r", c.label, c.count),
                AC.FormatSignedMoney(c.net),
                math.max(c.income, c.expense) / maxAmt,
                isPos and "teal" or "red",
                nil,
                c.label,
                {
                    "累计收入：+" .. AC.FormatMoney(c.income),
                    "累计支出：-" .. AC.FormatMoney(c.expense),
                    "净额：" .. AC.FormatSignedMoney(c.net),
                }
            )
            bar:Show()
            cy = cy + 32
        end
        self.catScroll:SetContentHeight(math.max(10, cy))

        -- Biggest expenses
        ClearPool(self.expPool)
        local ey = 0
        for idx, ex in ipairs(ga.biggestExpenses or {}) do
            local row = self.expPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.expScroll.content)
                row:SetSize(284, 24)
                row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.left:SetPoint("LEFT", 2, 0)
                row.left:SetWidth(196)
                row.left:SetJustifyH("LEFT")
                row.left:SetWordWrap(false)
                row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.right:SetPoint("RIGHT", -2, 0)
                row.right:SetTextColor(0.92, 0.48, 0.48)
                self.expPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ey)
            row.left:SetText(string.format("%d. %s · Lv.%d %s", idx, ex.label, ex.level, ex.zone))
            row.right:SetText("-" .. AC.FormatMoney(ex.amount))
            row:Show()
            ey = ey + 24
        end
        self.expScroll:SetContentHeight(math.max(10, ey))

        self.nwChart:SetData(ga.levelBars, "g", "随等级推进将自动绘制净资产柱状图")
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 7: 随笔与设置 (Session, Notes & Quick Tools)
-- ----------------------------------------------------------------------------
local function BuildNotesView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local header = v:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", 2, -4)
    header:SetText("★ 成长随笔、本次冒险与快捷维护")
    header:SetTextColor(0.96, 0.80, 0.42)

    -- Top: Inline Quick Note Input Card (h = 92)
    local noteCard = C.CreateCard(v, CONTENT_W, 92, C.COLORS.borderGold)
    noteCard:SetPoint("TOPLEFT", 0, -32)
    AddCardHeader(noteCard, "写一条此刻的艾泽拉斯随笔", "自动刻录当前角色等级、地图与时间戳")

    local eb = CreateFrame("EditBox", nil, noteCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    eb:SetSize(554, 30)
    eb:SetPoint("TOPLEFT", 12, -42)
    eb:SetAutoFocus(false)
    eb:SetFontObject(GameFontHighlight)
    eb:SetTextInsets(8, 8, 0, 0)
    eb:SetMaxLetters(140)
    C.ApplyBox(eb, { 0.04, 0.04, 0.04, 0.98 }, { 0.48, 0.38, 0.22, 0.88 }, 1)

    local function SubmitInlineNote()
        local txt = (eb:GetText() or ""):match("^%s*(.-)%s*$")
        if txt ~= "" then
            AC.AddMilestone("custom_note", txt, { author = "player" }, false)
            AC.Print("已写入成长随笔：|cFFFFE8A3" .. txt .. "|r")
            eb:SetText("")
            eb:ClearFocus()
            AC.RefreshUI()
        end
    end
    eb:SetScript("OnEnterPressed", SubmitInlineNote)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local saveBtn = C.CreatePillButton(noteCard, "刻入行纪", 112, 30, SubmitInlineNote, true)
    saveBtn:SetPoint("LEFT", eb, "RIGHT", 10, 0)

    -- Mid: Live Session Snapshot & Quick Maintenance Tools (h = 104)
    local sesCard = C.CreateCard(v, CONTENT_W, 104)
    sesCard:SetPoint("TOPLEFT", 0, -134)
    AddCardHeader(sesCard, "本次上线实况 & 运维工具", "零 CLEU 内存监控")

    v.sesText = sesCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    v.sesText:SetPoint("TOPLEFT", 12, -34)
    v.sesText:SetWidth(668)
    v.sesText:SetJustifyH("LEFT")
    v.sesText:SetTextColor(0.92, 0.87, 0.76)

    v.perfText = sesCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.perfText:SetPoint("TOPLEFT", 12, -56)
    v.perfText:SetTextColor(0.60, 0.55, 0.46)

    local btnCfg = C.CreatePillButton(sesCard, "暴雪原生设置", 108, 24, function()
        if AC.OpenSettings then AC.OpenSettings() end
    end)
    btnCfg:SetPoint("BOTTOMLEFT", 12, 10)

    local btnHud = C.CreatePillButton(sesCard, "开关伴侣块HUD", 112, 24, function()
        if AC.ToggleHUD then AC.ToggleHUD() end
    end)
    btnHud:SetPoint("LEFT", btnCfg, "RIGHT", 8, 0)

    local btnPrune = C.CreatePillButton(sesCard, "存档流水瘦身", 104, 24, function()
        if AC.PruneSavedVariables then
            local n = AC.PruneSavedVariables(120)
            AC.Print(string.format("已清理 %d 条旧流水，历史汇总与里程碑完整保留。", n))
            v:Refresh()
        end
    end)
    btnPrune:SetPoint("LEFT", btnHud, "RIGHT", 8, 0)

    local btnTest = C.CreatePillButton(sesCard, "预览升级仪式", 104, 24, function()
        if AC.Alerts then AC.Alerts.RunTest("levelup") end
    end)
    btnTest:SetPoint("LEFT", btnPrune, "RIGHT", 8, 0)

    -- Bottom: Filterable Milestones & Notes Feed (h = 302)
    local feedCard = C.CreateCard(v, CONTENT_W, 302)
    feedCard:SetPoint("TOPLEFT", 0, -252)
    AddCardHeader(feedCard, "完整成长里程碑与随笔时间轴", "")

    local fDefs = {
        { key = "all",   label = "全部" },
        { key = "notes", label = "随笔" },
        { key = "hero",  label = "升级/首杀" },
        { key = "leg",   label = "传承/成就" },
    }
    v.nFilterBtns = {}
    local nfx = 240
    for _, fd in ipairs(fDefs) do
        local bw = (fd.key == "hero" or fd.key == "leg") and 78 or 54
        local b = C.CreatePillButton(feedCard, fd.label, bw, 20, function()
            notesFilter = fd.key
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", nfx, -8)
        v.nFilterBtns[fd.key] = b
        nfx = nfx + bw + 6
    end

    v.msScroll = C.CreateScrollArea(feedCard, CONTENT_W - 20, 256)
    v.msScroll:SetPoint("TOPLEFT", 10, -36)
    v.msPool = {}

    function v:Refresh()
        for k, b in pairs(self.nFilterBtns) do
            b:SetActive(k == notesFilter)
        end

        local sSec = (AC.state and AC.state.sessionStart) and math.max(0, AC.Now() - AC.state.sessionStart) or 0
        self.sesText:SetText(string.format(
            "本次在线：%s  |  任务 +%d  |  经验击杀 +%d  |  阵亡 %d  |  净收支 %s",
            AC.FormatDuration(sSec),
            (AC.state and AC.state.sessionQuests) or 0,
            (AC.state and AC.state.sessionKills) or 0,
            (AC.state and AC.state.sessionDeaths) or 0,
            AC.FormatSignedMoney((AC.state and AC.state.sessionGoldDelta) or 0)
        ))

        local perf = AC.GetPerformanceStats()
        self.perfText:SetText(string.format(
            "性能自检：内存 %.1f KB  |  事件调度 %d  |  存档条目 %d  |  CLEU：已禁用（0 战斗帧率损耗）",
            perf.memKB, perf.events, perf.storedRows
        ))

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
                ok = (m.type == "level_up" or m.type == "boss_kill" or m.type == "nemesis_revenge")
            elseif notesFilter == "leg" then
                ok = (m.type == "heritage_explore" or m.type == "heritage_challenge" or m.type == "achievement")
            end
            if ok then
                table.insert(filtered, m)
            end
        end

        ClearPool(self.msPool)
        local my = 0
        for idx = 1, math.min(60, #filtered) do
            local m = filtered[idx]
            local row = self.msPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.msScroll.content)
                row:SetSize(CONTENT_W - 36, 28)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(18, 18)
                row.icon:SetPoint("LEFT", 2, 0)
                row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.title:SetPoint("LEFT", 26, 0)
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
            my = my + 30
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
        dd:SetWidth(180)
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

    -- Left Sidebar (202px wide, native Blizzard icons, zero tofu boxes)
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
    brand:SetText("艾泽拉斯行纪")
    brand:SetTextColor(0.96, 0.80, 0.42)

    local subBrand = sidebar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subBrand:SetPoint("TOPLEFT", 14, -37)
    subBrand:SetWidth(SIDEBAR_W - 24)
    subBrand:SetJustifyH("LEFT")
    subBrand:SetWordWrap(false)
    subBrand:SetText("无限服成长伴侣 · v" .. AC.VERSION)
    subBrand:SetTextColor(0.58, 0.52, 0.44)

    -- Account Character Switcher Box (64px tall, spacious 3 lines)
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

    -- 7 Vertical Navigation Buttons with Crisp Native WoW Icons
    local navDefs = {
        { key = "overview",  label = "冒险总览",   icon = "Interface\\Icons\\INV_Misc_Book_09" },
        { key = "legacy",    label = "传承家族谱", icon = "Interface\\Icons\\Achievement_General", badge = "无限服" },
        { key = "chronicle", label = "升级编年史", icon = "Interface\\Icons\\Spell_Holy_BlessedRecovery" },
        { key = "zones",     label = "地图与航旅", icon = "Interface\\Icons\\INV_Misc_Map_01" },
        { key = "nemesis",   label = "宿敌与战友", icon = "Interface\\Icons\\INV_Sword_04" },
        { key = "gold",      label = "财富账本",   icon = "Interface\\Icons\\INV_Misc_Coin_02" },
        { key = "notes",     label = "随笔与设置", icon = "Interface\\Icons\\INV_Misc_Note_01" },
    }
    for i, nd in ipairs(navDefs) do
        local nb = CreateFrame("Button", nil, sidebar, BackdropTemplateMixin and "BackdropTemplate" or nil)
        nb:SetSize(SIDEBAR_W - 20, 34)
        nb:SetPoint("TOPLEFT", 10, -136 - (i - 1) * 40)
        C.ApplyBox(nb, { 0.08, 0.07, 0.06, 0.0 }, { 0.30, 0.24, 0.16, 0.0 }, 1)

        nb.bar = nb:CreateTexture(nil, "OVERLAY")
        nb.bar:SetPoint("LEFT", 0, 0)
        nb.bar:SetSize(3, 22)
        nb.bar:SetColorTexture(0.95, 0.78, 0.38, 1)
        nb.bar:Hide()

        nb.icon = nb:CreateTexture(nil, "ARTWORK")
        nb.icon:SetSize(15, 15)
        nb.icon:SetPoint("LEFT", 10, 0)
        nb.icon:SetTexture(nd.icon)
        nb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        nb.label = nb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        nb.label:SetPoint("LEFT", nb.icon, "RIGHT", 7, 0)
        nb.label:SetText(nd.label)
        nb.label:SetTextColor(0.78, 0.72, 0.62)

        if nd.badge then
            local bg = CreateFrame("Frame", nil, nb, BackdropTemplateMixin and "BackdropTemplate" or nil)
            bg:SetSize(42, 17)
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

    -- Sidebar Bottom Actions (180px total width)
    local posterBtn = C.CreatePillButton(sidebar, "★ 史诗战报留影", SIDEBAR_W - 22, 32, function()
        if AC.ShowPoster then
            AC.ShowPoster(selectedCharKey)
        end
    end, true)
    posterBtn:SetPoint("BOTTOMLEFT", 11, 70)

    local exportBtn = C.CreatePillButton(sidebar, "导出文本", 86, 26, ShowExportDialog)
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
    footerTxt:SetText("0 CLEU · 本地运行")
    footerTxt:SetTextColor(0.52, 0.48, 0.40)

    -- Close Button (Top Right)
    local closeBtn = C.CreatePillButton(f, "×", 26, 26, function()
        f:Hide()
    end)
    closeBtn:SetPoint("TOPRIGHT", -12, -12)

    -- Right Content Container
    local contentHost = CreateFrame("Frame", nil, f)
    contentHost:SetPoint("TOPLEFT", CONTENT_X, -12)
    contentHost:SetSize(CONTENT_W, PANEL_H - 24)

    views.overview  = BuildOverviewView(contentHost)
    views.legacy    = BuildLegacyView(contentHost)
    views.chronicle = BuildChronicleView(contentHost)
    views.zones     = BuildZonesView(contentHost)
    views.nemesis   = BuildNemesisView(contentHost)
    views.gold      = BuildGoldView(contentHost)
    views.notes     = BuildNotesView(contentHost)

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
            nb.label:SetTextColor(0.76, 0.70, 0.60)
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
    if tabKey == "heritage" then
        tabKey = "legacy"
    end
    if not views[tabKey] and tabKey ~= "overview" and tabKey ~= "legacy"
        and tabKey ~= "chronicle" and tabKey ~= "zones"
        and tabKey ~= "nemesis" and tabKey ~= "gold" and tabKey ~= "notes" then
        tabKey = "overview"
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
