-- ForeverTale: View 09 — One-Life Mode Dashboard & Account-Wide Hall of the Fallen (854 x 600)
-- Sub-modes:
--   * "dashboard": Current character Iron Oath console, Lv.1->60 milestone axis, SSF vows & Close-Call survival log
--   * "hall":      Account-wide Hall of the Fallen & Immortal Legends with permanent 19-slot final gear inspection

local _, AC = ...
local L = AC.L

local VV = AC.VisualViews
local CONTENT_W = VV.CONTENT_W
local CONTENT_H = VV.CONTENT_H
local ClearPool = VV.ClearPool
local FormatShortDate = VV.FormatShortDate

local function GetC()
    return AC.Charts
end

local function SetPillActive(btn, active)
    if not btn then return end
    if active then
        btn:SetBackdropColor(0.78, 0.58, 0.22, 0.96)
        btn:SetBackdropBorderColor(0.98, 0.84, 0.44, 1)
        if btn.label then btn.label:SetTextColor(0.10, 0.08, 0.04) end
    else
        btn:SetBackdropColor(0.11, 0.095, 0.08, 0.94)
        btn:SetBackdropBorderColor(0.38, 0.31, 0.21, 0.78)
        if btn.label then btn.label:SetTextColor(0.84, 0.78, 0.66) end
    end
end

function VV.BuildOneLifeView(parent, ctx)
    local C = GetC()
    local Snap = AC.LevelSnapshots
    local Atlas = AC.AtlasData
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local subMode = "dashboard" -- "dashboard" | "hall"
    local hallFilter = "all"    -- "all" | "immortal" | "alive" | "fallen"
    local hallSort = "recent"   -- "recent" | "level"
    local selectedHallGuid = nil

    -- ========================================================================
    -- SUB-VIEW 1: 铁血行记 (Dashboard)
    -- ========================================================================
    local dash = CreateFrame("Frame", nil, v)
    dash:SetAllPoints(v)
    v.dash = dash

    -- Top Hero Banner (854 x 134)
    local topCard = C.CreateCard(dash, CONTENT_W, 134, C.COLORS.borderGold)
    topCard:SetPoint("TOPLEFT", 0, 0)
    C.ApplyBox(topCard, { 0.095, 0.068, 0.056, 0.96 }, C.COLORS.borderGold, 1)
    dash.topCard = topCard

    local crestBox = CreateFrame("Frame", nil, topCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    crestBox:SetSize(52, 52)
    crestBox:SetPoint("TOPLEFT", 16, -16)
    C.ApplyBox(crestBox, { 0.14, 0.09, 0.06, 1 }, C.COLORS.borderGold, 1)
    dash.crestIcon = crestBox:CreateTexture(nil, "ARTWORK")
    dash.crestIcon:SetPoint("TOPLEFT", 3, -3)
    dash.crestIcon:SetPoint("BOTTOMRIGHT", -3, 3)
    dash.crestIcon:SetTexture("Interface\\Icons\\Ability_Warrior_ShieldWall")
    dash.crestIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    dash.crestBox = crestBox

    dash.titleText = topCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    dash.titleText:SetPoint("TOPLEFT", crestBox, "TOPRIGHT", 14, -1)
    dash.titleText:SetWidth(520)
    dash.titleText:SetJustifyH("LEFT")
    dash.titleText:SetWordWrap(false)

    dash.subText = topCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    dash.subText:SetPoint("TOPLEFT", dash.titleText, "BOTTOMLEFT", 0, -6)
    dash.subText:SetWidth(540)
    dash.subText:SetJustifyH("LEFT")
    dash.subText:SetWordWrap(false)
    dash.subText:SetTextColor(0.88, 0.82, 0.70)

    dash.oathLine = topCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dash.oathLine:SetPoint("TOPLEFT", 16, -80)
    dash.oathLine:SetWidth(610)
    dash.oathLine:SetJustifyH("LEFT")
    dash.oathLine:SetWordWrap(false)
    dash.oathLine:SetTextColor(0.94, 0.80, 0.48)

    dash.metaLine = topCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dash.metaLine:SetPoint("BOTTOMLEFT", 16, 12)
    dash.metaLine:SetWidth(640)
    dash.metaLine:SetJustifyH("LEFT")
    dash.metaLine:SetWordWrap(false)
    dash.metaLine:SetTextColor(0.66, 0.62, 0.54)

    dash.primaryBtn = C.CreatePillButton(topCard, L["立誓开启一命"], 154, 32, function()
        local chKey = ctx.getCharKey()
        local st = AC.OneLife and AC.OneLife.GetStatus(chKey) or "none"
        if st == "none" then
            if AC.Dialogs and AC.Dialogs.ShowOneLifeEnroll then
                AC.Dialogs.ShowOneLifeEnroll()
            end
        else
            if AC.ShowOneLifePoster then
                AC.ShowOneLifePoster(chKey)
            end
        end
    end, true)
    dash.primaryBtn:SetPoint("TOPRIGHT", -16, -16)

    dash.secondaryBtn = C.CreatePillButton(topCard, L["瞻仰英灵殿"], 154, 26, function()
        local chKey = ctx.getCharKey()
        local ol = AC.OneLife and AC.OneLife.GetData(chKey)
        if ol and (ol.status == "fallen" or ol.status == "fallen_immortal") and AC.Dialogs and AC.Dialogs.ShowOneLifeEpitaph then
            local cur = (ol.fallen and ol.fallen.epitaph) or ""
            AC.Dialogs.ShowOneLifeEpitaph(chKey, cur, function() v:Refresh() end)
        else
            v:SetSubMode("hall", false)
        end
    end)
    dash.secondaryBtn:SetPoint("TOPRIGHT", -16, -56)

    dash.tertiaryBtn = C.CreatePillButton(topCard, L["刷新校验"], 154, 24, function()
        if AC.Profile and AC.Profile.ScanNativeStatistics then
            AC.Profile.ScanNativeStatistics()
        end
        if AC.OneLife and AC.OneLife.VerifyWithServerStats then
            AC.OneLife.VerifyWithServerStats()
        end
        v:Refresh()
    end)
    dash.tertiaryBtn:SetPoint("TOPRIGHT", -16, -90)

    -- Enrolled Container (shown when status ~= "none")
    local enrolledBox = CreateFrame("Frame", nil, dash)
    enrolledBox:SetPoint("TOPLEFT", 0, -146)
    enrolledBox:SetSize(CONTENT_W, CONTENT_H - 146) -- 454
    dash.enrolledBox = enrolledBox

    -- Middle Left (536 x 110): Lv.10..60 Milestone Axis
    local msCard = C.CreateCard(enrolledBox, 536, 110, C.COLORS.borderSubtle)
    msCard:SetPoint("TOPLEFT", 0, 0)
    VV.AddCardHeader(msCard, L["铁血晋升轴 · 六大十级里程碑"], L["零死亡冲刺 Lv.60"])

    local axisLine = msCard:CreateTexture(nil, "ARTWORK")
    axisLine:SetPoint("TOPLEFT", 44, -56)
    axisLine:SetSize(448, 3)
    axisLine:SetColorTexture(0.36, 0.30, 0.22, 0.72)

    enrolledBox.msNodes = {}
    for i, mLv in ipairs(AC.OneLife and AC.OneLife.MILESTONE_LEVELS or { 10, 20, 30, 40, 50, 60 }) do
        local node = CreateFrame("Frame", nil, msCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        node:SetSize(44, 44)
        node:SetPoint("TOPLEFT", 22 + (i - 1) * 88, -36)
        C.ApplyBox(node, { 0.08, 0.072, 0.062, 0.96 }, { 0.36, 0.30, 0.22, 0.80 }, 1)
        node.lvText = node:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        node.lvText:SetPoint("CENTER", 0, 4)
        node.lvText:SetText("Lv." .. tostring(mLv))
        node.subText = node:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        node.subText:SetPoint("BOTTOM", 0, 4)
        node.subText:SetTextColor(0.62, 0.58, 0.50)
        node.targetLv = mLv
        enrolledBox.msNodes[i] = node
    end

    -- Middle Right (306 x 110): SSF Affixes Status Panel
    local afCard = C.CreateCard(enrolledBox, 306, 110, C.COLORS.borderSubtle)
    afCard:SetPoint("TOPLEFT", 548, 0)
    VV.AddCardHeader(afCard, L["自强词缀状态（SSF）"], L["分层降级"])
    enrolledBox.affixBody = afCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    enrolledBox.affixBody:SetPoint("TOPLEFT", 12, -34)
    enrolledBox.affixBody:SetWidth(282)
    enrolledBox.affixBody:SetJustifyH("LEFT")
    enrolledBox.affixBody:SetSpacing(5)
    enrolledBox.affixBody:SetTextColor(0.86, 0.80, 0.68)

    -- Bottom Left (536 x 332): Fallen Forensics (conditional) + Close Calls Scroll
    local ccCard = C.CreateCard(enrolledBox, 536, 332, C.COLORS.borderSubtle)
    ccCard:SetPoint("TOPLEFT", 0, -122)
    enrolledBox.ccHeader, enrolledBox.ccHint = VV.AddCardHeader(ccCard, L["鬼门关 · 丝血逃生录（战斗最低血量 <= 15%）"], "")

    enrolledBox.fallenCard = CreateFrame("Frame", nil, ccCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    enrolledBox.fallenCard:SetPoint("TOPLEFT", 12, -34)
    enrolledBox.fallenCard:SetSize(512, 92)
    C.ApplyBox(enrolledBox.fallenCard, { 0.13, 0.055, 0.058, 0.94 }, { 0.76, 0.34, 0.32, 0.88 }, 1)
    enrolledBox.fallenText = enrolledBox.fallenCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    enrolledBox.fallenText:SetPoint("TOPLEFT", 12, -10)
    enrolledBox.fallenText:SetWidth(488)
    enrolledBox.fallenText:SetJustifyH("LEFT")
    enrolledBox.fallenText:SetSpacing(4)
    enrolledBox.fallenText:SetTextColor(0.96, 0.86, 0.84)
    enrolledBox.fallenCard:Hide()

    enrolledBox.ccScroll = C.CreateScrollArea(ccCard, 512, 286)
    enrolledBox.ccScroll:SetPoint("TOPLEFT", 12, -36)
    enrolledBox.ccPool = {}
    enrolledBox.ccEmpty = ccCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    enrolledBox.ccEmpty:SetPoint("CENTER", enrolledBox.ccScroll, "CENTER", 0, 0)
    enrolledBox.ccEmpty:SetWidth(440)
    enrolledBox.ccEmpty:SetJustifyH("CENTER")
    enrolledBox.ccEmpty:SetTextColor(0.62, 0.58, 0.50)

    -- Bottom Right (306 x 332): Telemetry KPIs & Safe Preview Controls
    local statCard = C.CreateCard(enrolledBox, 306, 332, C.COLORS.borderSubtle)
    statCard:SetPoint("TOPLEFT", 548, -122)
    VV.AddCardHeader(statCard, L["一命核心指标"], L["服务端锚定"])

    enrolledBox.kpiText = statCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    enrolledBox.kpiText:SetPoint("TOPLEFT", 14, -38)
    enrolledBox.kpiText:SetWidth(278)
    enrolledBox.kpiText:SetJustifyH("LEFT")
    enrolledBox.kpiText:SetSpacing(7)
    enrolledBox.kpiText:SetTextColor(0.90, 0.84, 0.72)

    local divR = statCard:CreateTexture(nil, "ARTWORK")
    divR:SetPoint("TOPLEFT", 14, -206)
    divR:SetPoint("TOPRIGHT", -14, -206)
    divR:SetHeight(1)
    divR:SetColorTexture(0.42, 0.34, 0.22, 0.50)

    local prevLbl = statCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    prevLbl:SetPoint("TOPLEFT", 14, -216)
    prevLbl:SetText(L["仪式与预警安全预览（不改存档）："])
    prevLbl:SetTextColor(0.74, 0.68, 0.58)

    local pBtn1 = C.CreatePillButton(statCard, L["低血脉冲"], 86, 26, function()
        if AC.OneLife then AC.OneLife.RunTest("lowhp") end
    end)
    pBtn1:SetPoint("TOPLEFT", 14, -240)

    local pBtn2 = C.CreatePillButton(statCard, L["鬼门关"], 86, 26, function()
        if AC.OneLife then AC.OneLife.RunTest("closecall") end
    end)
    pBtn2:SetPoint("LEFT", pBtn1, "RIGHT", 8, 0)

    local pBtn3 = C.CreatePillButton(statCard, L["英灵仪式"], 86, 26, function()
        if AC.OneLife then AC.OneLife.RunTest("fallen") end
    end)
    pBtn3:SetPoint("LEFT", pBtn2, "RIGHT", 8, 0)

    local pBtn4 = C.CreatePillButton(statCard, L["预览 60 级不朽加冕"], 178, 26, function()
        if AC.OneLife then AC.OneLife.RunTest("immortal") end
    end)
    pBtn4:SetPoint("TOPLEFT", 14, -276)

    local pBtn5 = C.CreatePillButton(statCard, L["英灵殿 >"], 92, 26, function()
        v:SetSubMode("hall", false)
    end)
    pBtn5:SetPoint("LEFT", pBtn4, "RIGHT", 8, 0)

    -- Unenrolled Container (shown when status == "none")
    local unBox = CreateFrame("Frame", nil, dash)
    unBox:SetPoint("TOPLEFT", 0, -146)
    unBox:SetSize(CONTENT_W, CONTENT_H - 146)
    dash.unBox = unBox

    local ruleCard = C.CreateCard(unBox, CONTENT_W, 212, C.COLORS.borderGold)
    ruleCard:SetPoint("TOPLEFT", 0, 0)
    VV.AddCardHeader(ruleCard, L["ForeverTale 一命模式 · 为什么独一无二？"], L["零 CLEU · 战网服务端铁证"])

    local pillarDefs = {
        {
            title = L["1. 战网服务端 0 死铁证"],
            body = L["直连暴雪服务端生涯统计（stat #60 总死亡、#329/#330 拍卖行、#1148 邮箱收金）。卸插件、删本地存档、换电脑皆无法洗白；支持 Lv.1 黄金全程认证与中途 0 死追认。"],
            color = { 0.98, 0.82, 0.40 },
        },
        {
            title = L["2. 濒危心跳与鬼门关档案"],
            body = L["战斗中血量跌破 25% 触发点击穿透式暗红心跳脉冲与警示音；残血 <= 15% 绝境脱战后自动记入「鬼门关丝血逃生录」，把每一次心跳瞬间写进手账。"],
            color = { 0.96, 0.44, 0.40 },
        },
        {
            title = L["3. 永久战网英灵殿与墓志铭"],
            body = L["若不幸陨落，自动法医还原死因、定格 19 槽最终穿装、截取临终遗言并永久封存入战网「英灵殿」。哪怕删号重练同名第 II 代，前世记忆与墓碑仍永不消逝！"],
            color = { 0.56, 0.90, 0.86 },
        },
    }
    for i, pd in ipairs(pillarDefs) do
        local pc = CreateFrame("Frame", nil, ruleCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        pc:SetSize(268, 160)
        pc:SetPoint("TOPLEFT", 14 + (i - 1) * 279, -38)
        C.ApplyBox(pc, { 0.075, 0.068, 0.060, 0.94 }, { 0.38, 0.31, 0.22, 0.72 }, 1)
        local pt = pc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        pt:SetPoint("TOPLEFT", 12, -12)
        pt:SetText(pd.title)
        pt:SetTextColor(pd.color[1], pd.color[2], pd.color[3])
        local pb = pc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pb:SetPoint("TOPLEFT", 12, -36)
        pb:SetWidth(244)
        pb:SetJustifyH("LEFT")
        pb:SetSpacing(4)
        pb:SetText(pd.body)
        pb:SetTextColor(0.84, 0.80, 0.72)
    end

    local guideCard = C.CreateCard(unBox, CONTENT_W, 230, C.COLORS.borderSubtle)
    guideCard:SetPoint("TOPLEFT", 0, -224)
    VV.AddCardHeader(guideCard, L["当前角色历史无死档案与启程指引"], L["纯粹一命认证"])

    unBox.charSummary = guideCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    unBox.charSummary:SetPoint("TOPLEFT", 16, -42)
    unBox.charSummary:SetWidth(822)
    unBox.charSummary:SetJustifyH("LEFT")
    unBox.charSummary:SetSpacing(6)
    unBox.charSummary:SetTextColor(0.90, 0.85, 0.74)

    unBox.btnPreviewLowHp = C.CreatePillButton(guideCard, L["试看低血脉冲"], 122, 30, function()
        if AC.OneLife then AC.OneLife.RunTest("lowhp") end
    end)
    unBox.btnPreviewLowHp:SetPoint("BOTTOMLEFT", 16, 18)

    unBox.btnPreviewFallen = C.CreatePillButton(guideCard, L["试看英灵悼念仪式"], 148, 30, function()
        if AC.OneLife then AC.OneLife.RunTest("fallen") end
    end)
    unBox.btnPreviewFallen:SetPoint("LEFT", unBox.btnPreviewLowHp, "RIGHT", 10, 0)

    unBox.btnPreviewImmortal = C.CreatePillButton(guideCard, L["试看 60 级不朽加冕"], 156, 30, function()
        if AC.OneLife then AC.OneLife.RunTest("immortal") end
    end)
    unBox.btnPreviewImmortal:SetPoint("LEFT", unBox.btnPreviewFallen, "RIGHT", 10, 0)

    unBox.btnOpenHall = C.CreatePillButton(guideCard, L["前往战网英灵殿 >"], 154, 30, function()
        v:SetSubMode("hall", false)
    end, true)
    unBox.btnOpenHall:SetPoint("BOTTOMRIGHT", -16, 18)

    -- ========================================================================
    -- SUB-VIEW 2: 战网英灵殿与不朽殿堂 (Hall of the Fallen)
    -- ========================================================================
    local hall = CreateFrame("Frame", nil, v)
    hall:SetAllPoints(v)
    hall:Hide()
    v.hall = hall

    local hBar = CreateFrame("Frame", nil, hall)
    hBar:SetPoint("TOPLEFT", 0, 0)
    hBar:SetSize(CONTENT_W, 26)

    hall.summaryText = hBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hall.summaryText:SetPoint("LEFT", 2, 0)
    hall.summaryText:SetWidth(430)
    hall.summaryText:SetJustifyH("LEFT")
    hall.summaryText:SetWordWrap(false)
    hall.summaryText:SetTextColor(0.86, 0.78, 0.62)

    hall.filterBtns = {}
    local filterDefs = {
        { key = "all",      label = L["全部"],     w = 54 },
        { key = "immortal", label = L["不朽 60"],  w = 66 },
        { key = "alive",    label = L["征途中"],   w = 60 },
        { key = "fallen",   label = L["英灵墓碑"], w = 72 },
    }
    local btnSort = C.CreatePillButton(hBar, L["按时间"], 66, 22, function()
        hallSort = (hallSort == "recent") and "level" or "recent"
        v:Refresh()
    end)
    btnSort:SetPoint("RIGHT", 0, 0)
    hall.btnSort = btnSort

    local prevAnchor = btnSort
    for i = #filterDefs, 1, -1 do
        local fd = filterDefs[i]
        local key = fd.key
        local fb = C.CreatePillButton(hBar, fd.label, fd.w, 22, function()
            hallFilter = key
            v:Refresh()
        end)
        fb:SetPoint("RIGHT", prevAnchor, "LEFT", -6, 0)
        hall.filterBtns[key] = fb
        prevAnchor = fb
    end

    -- Left Roster List (308 x 564)
    local listCard = C.CreateCard(hall, 308, 564, C.COLORS.borderSubtle)
    listCard:SetPoint("TOPLEFT", 0, -34)
    hall.listScroll = C.CreateScrollArea(listCard, 286, 544)
    hall.listScroll:SetPoint("TOPLEFT", 10, -10)
    hall.listPool = {}
    hall.listEmpty = listCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hall.listEmpty:SetPoint("CENTER", 0, 0)
    hall.listEmpty:SetWidth(256)
    hall.listEmpty:SetJustifyH("CENTER")
    hall.listEmpty:SetTextColor(0.62, 0.58, 0.50)

    -- Right Memorial & 19-Slot Paperdoll Inspector (534 x 564)
    local detCard = C.CreateCard(hall, 534, 564, C.COLORS.borderGold)
    detCard:SetPoint("TOPLEFT", 320, -34)
    hall.detCard = detCard

    hall.detEmpty = detCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hall.detEmpty:SetPoint("CENTER", 0, 12)
    hall.detEmpty:SetWidth(420)
    hall.detEmpty:SetJustifyH("CENTER")
    hall.detEmpty:SetTextColor(0.70, 0.64, 0.54)
    hall.detEmpty:SetText(L["战网英灵殿尚虚席以待。\n开启你的第一位 Lv.1 一命勇士，无论登顶 60 或壮烈陨落，他的传奇都将永刻于此！"])

    local detInner = CreateFrame("Frame", nil, detCard)
    detInner:SetAllPoints(detCard)
    hall.detInner = detInner

    hall.detName = detInner:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    hall.detName:SetPoint("TOPLEFT", 16, -14)
    hall.detName:SetWidth(330)
    hall.detName:SetJustifyH("LEFT")
    hall.detName:SetWordWrap(false)

    hall.detMeta = detInner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hall.detMeta:SetPoint("TOPLEFT", 16, -38)
    hall.detMeta:SetWidth(340)
    hall.detMeta:SetJustifyH("LEFT")
    hall.detMeta:SetWordWrap(false)
    hall.detMeta:SetTextColor(0.86, 0.78, 0.62)

    hall.detQuote = detInner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hall.detQuote:SetPoint("TOPLEFT", 16, -58)
    hall.detQuote:SetWidth(502)
    hall.detQuote:SetJustifyH("LEFT")
    hall.detQuote:SetSpacing(3)
    hall.detQuote:SetTextColor(0.92, 0.86, 0.76)

    hall.btnDetPoster = C.CreatePillButton(detInner, L["★ 纪念明信片"], 114, 26, function()
        if hall._activeEntry and AC.ShowOneLifePoster then
            AC.ShowOneLifePoster(hall._activeEntry)
        end
    end, true)
    hall.btnDetPoster:SetPoint("TOPRIGHT", -14, -14)

    hall.btnDetEpitaph = C.CreatePillButton(detInner, L["改墓志铭"], 78, 26, function()
        local e = hall._activeEntry
        if e and (e.status == "fallen" or e.status == "fallen_immortal") and AC.Dialogs and AC.Dialogs.ShowOneLifeEpitaph then
            local cur = (e.deathInfo and e.deathInfo.epitaph) or ""
            AC.Dialogs.ShowOneLifeEpitaph(e.charGuid, cur, function() v:Refresh() end)
        end
    end)
    hall.btnDetEpitaph:SetPoint("RIGHT", hall.btnDetPoster, "LEFT", -6, 0)

    -- 19-Slot Classic Paperdoll inside Hall Detail (510 x 436 at y = -116)
    local pd = CreateFrame("Frame", nil, detInner, BackdropTemplateMixin and "BackdropTemplate" or nil)
    pd:SetPoint("TOPLEFT", 12, -118)
    pd:SetSize(510, 434)
    C.ApplyBox(pd, { 0.055, 0.050, 0.046, 0.96 }, { 0.36, 0.30, 0.22, 0.72 }, 1)

    hall.pdTitle = pd:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hall.pdTitle:SetPoint("TOPLEFT", 12, -10)
    hall.pdTitle:SetText(L["最终定格 19 槽装备（删号亦永存 · 悬停看原装属性）"])
    hall.pdTitle:SetTextColor(0.94, 0.80, 0.46)

    hall.pdIlvl = pd:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hall.pdIlvl:SetPoint("TOPRIGHT", -12, -11)
    hall.pdIlvl:SetTextColor(0.56, 0.90, 0.86)

    hall.slots = {}
    if Snap then
        for i, def in ipairs(Snap.LEFT_SLOTS) do
            local sb = VV.CreatePaperdollSlot(pd, 38)
            sb:SetPoint("TOPLEFT", 12, -34 - (i - 1) * 44)
            hall.slots[def.id] = sb
        end
        for i, def in ipairs(Snap.RIGHT_SLOTS) do
            local sb = VV.CreatePaperdollSlot(pd, 38)
            sb:SetPoint("TOPRIGHT", -12, -34 - (i - 1) * 44)
            hall.slots[def.id] = sb
        end
        for i, def in ipairs(Snap.WEAPON_SLOTS) do
            local sb = VV.CreatePaperdollSlot(pd, 40)
            sb:SetPoint("BOTTOMLEFT", 176 + (i - 1) * 56, 10)
            hall.slots[def.id] = sb
        end
    end

    local ctr = CreateFrame("Frame", nil, pd, BackdropTemplateMixin and "BackdropTemplate" or nil)
    ctr:SetPoint("TOPLEFT", 58, -34)
    ctr:SetSize(394, 340)
    C.ApplyBox(ctr, { 0.048, 0.044, 0.042, 0.95 }, { 0.32, 0.27, 0.20, 0.58 }, 1)

    hall.ctrHalo = ctr:CreateTexture(nil, "BACKGROUND")
    hall.ctrHalo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
    hall.ctrHalo:SetSize(220, 220)
    hall.ctrHalo:SetPoint("CENTER", 0, 22)

    hall.ctrBadge = ctr:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    hall.ctrBadge:SetPoint("TOP", 0, -28)

    hall.ctrStatus = ctr:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hall.ctrStatus:SetPoint("TOP", hall.ctrBadge, "BOTTOM", 0, -8)

    hall.ctrStats = ctr:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    hall.ctrStats:SetPoint("TOPLEFT", 20, -112)
    hall.ctrStats:SetWidth(354)
    hall.ctrStats:SetJustifyH("LEFT")
    hall.ctrStats:SetSpacing(6)
    hall.ctrStats:SetTextColor(0.88, 0.84, 0.74)

    -- ========================================================================
    -- Refresh Logic
    -- ========================================================================
    function v:SetSubMode(mode, silent)
        subMode = (mode == "hall") and "hall" or "dashboard"
        dash:SetShown(subMode == "dashboard")
        hall:SetShown(subMode == "hall")
        if not silent then
            if AC.SetSubTabState then AC.SetSubTabState("onelife", subMode) end
            v:Refresh()
        end
    end

    local function RefreshDashboard()
        local chKey = ctx.getCharKey()
        local ol, db, isLive = AC.OneLife and AC.OneLife.GetData(chKey)
        local st = (ol and ol.enabled and ol.status) or "none"
        local m = (db and db.meta) or {}
        local s = (db and db.summary) or {}
        local lv = isLive and AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), s.currentLevel or 1) or (s.currentLevel or 1)

        if st == "none" then
            enrolledBox:Hide()
            unBox:Show()

            local elig = isLive and AC.OneLife and AC.OneLife.GetEligibility() or nil
            dash.crestIcon:SetTexture("Interface\\Icons\\Ability_Warrior_ShieldWall")
            dash.crestBox:SetBackdropBorderColor(0.68, 0.56, 0.30, 0.90)

            if isLive and elig then
                if elig.eligible then
                    dash.titleText:SetText(L["该角色符合【一命模式】启誓资格！"])
                    dash.titleText:SetTextColor(0.46, 0.94, 0.62)
                    dash.subText:SetText(elig.reason or "")
                    dash.oathLine:SetText(string.format(L["预计认证规格：%s · 服务端总死亡数：%d 次"],
                        AC.OneLife.GetTrustLabel(elig.projectedTier), elig.serverDeaths or 0))
                    dash.primaryBtn:Enable()
                    dash.primaryBtn:SetAlpha(1.0)
                    dash.primaryBtn.label:SetText(L["落印立誓 · 开启一命"])
                else
                    dash.titleText:SetText(string.format(L["%s · 普通冒险模式（未开启一命）"], m.name or L["当前角色"]))
                    dash.titleText:SetTextColor(0.95, 0.80, 0.44)
                    dash.subText:SetText(elig.reason or "")
                    dash.oathLine:SetText(L["提示：为保证一命金印含金量，已有死亡记录的老角色不可开启一命；新建 Lv.1 小号将自动提醒启誓。"])
                    dash.primaryBtn:Disable()
                    dash.primaryBtn:SetAlpha(0.42)
                    dash.primaryBtn.label:SetText(L["已有阵亡不可启誓"])
                end
            else
                dash.titleText:SetText(string.format(L["%s · 离线角色（未开启一命）"], m.name or ""))
                dash.titleText:SetTextColor(0.84, 0.78, 0.66)
                dash.subText:SetText(L["请登录该角色或新建 Lv.1 角色后再开启一命誓约。"])
                dash.oathLine:SetText(L["你可以点击右侧前往「战网英灵殿」查看全账号一命勇士档案。"])
                dash.primaryBtn:Disable()
                dash.primaryBtn:SetAlpha(0.42)
                dash.primaryBtn.label:SetText(L["仅限当前在线角色"])
            end

            dash.metaLine:SetText(string.format(L["角色：Lv.%d %s %s · 累计游玩 %s"],
                lv, m.race or "", m.className or "", AC.FormatPlayTime(s.totalPlayedSec or 0)))
            dash.secondaryBtn.label:SetText(L["瞻仰英灵殿"])
            dash.tertiaryBtn:Show()

            -- Compute historical deaths & warband hall count for old character card
            local offDeaths = (db and db.serverProfile and db.serverProfile.statMap and AC.Profile and AC.Profile.ParseLeadNumber)
                and AC.Profile.ParseLeadNumber(db.serverProfile.statMap[60]) or 0
            local totDeaths = math.max(offDeaths, s.totalDeaths or 0, #(db and db.deathRecords or {}))
            local hallEntries = AC.OneLife and AC.OneLife.ListHallEntries("all", "recent") or {}
            unBox.charSummary:SetText(string.format(
                L["当前查看角色：%s（Lv.%d %s）\n• 历史累计阵亡：%d 次（服务端 stat #60：%d 次）\n• 当前战网已收录一命勇士 / 英灵：%d 位\n\n如何体验一命模式？\n1) 在角色选择界面新建一名 Lv.1 角色登录无限服，插件会自动轻声提示开启【黄金全程认证】；\n2) 若你已有从未死过（stat #60 == 0）的练级小号，登录后点上方「落印立誓」即可追认开启【服务端零死认证】；\n3) 想先提前体验视觉与音效？点击下方按钮即可安全预览（绝不修改任何存档）！"],
                m.name or L["角色"], lv, m.className or "", totDeaths, offDeaths, #hallEntries
            ))
            return
        end

        -- Enrolled view (alive / immortal / fallen / fallen_immortal)
        unBox:Hide()
        enrolledBox:Show()

        local isFallen = (st == "fallen" or st == "fallen_immortal")
        local isImmortal = (st == "immortal" or st == "fallen_immortal")
        local cov, curPlayed = AC.OneLife.ComputeCoverage(ol, db, isLive)
        local genStr = ((ol.generation or 1) > 1) and string.format(L[" · 第 %d 代"], ol.generation) or ""

        if isFallen then
            dash.crestIcon:SetTexture("Interface\\Icons\\INV_Misc_Bone_Skull_02")
            dash.crestBox:SetBackdropBorderColor(0.76, 0.78, 0.84, 0.94)
            dash.titleText:SetText(string.format("%s%s · %s", m.name or "", genStr, AC.OneLife.GetStatusLabel(st)))
            dash.titleText:SetTextColor(0.92, 0.44, 0.40)
            dash.primaryBtn.label:SetText(L["★ 英灵悼念卡"])
            dash.secondaryBtn.label:SetText(L["改写墓志铭"])
        elseif isImmortal then
            dash.crestIcon:SetTexture("Interface\\Icons\\Spell_Holy_ChampionsBond")
            dash.crestBox:SetBackdropBorderColor(1.0, 0.84, 0.34, 1.0)
            dash.titleText:SetText(string.format("%s%s · %s", m.name or "", genStr, AC.OneLife.GetStatusLabel(st)))
            dash.titleText:SetTextColor(1.0, 0.86, 0.38)
            dash.primaryBtn.label:SetText(L["★ 不朽证书卡"])
            dash.secondaryBtn.label:SetText(L["瞻仰英灵殿"])
        else
            dash.crestIcon:SetTexture("Interface\\Icons\\Ability_Warrior_ShieldWall")
            dash.crestBox:SetBackdropBorderColor(0.96, 0.54, 0.24, 0.96)
            dash.titleText:SetText(string.format("%s%s · %s", m.name or "", genStr, AC.OneLife.GetStatusLabel(st)))
            dash.titleText:SetTextColor(0.98, 0.78, 0.40)
            dash.primaryBtn.label:SetText(L["★ 铁血行军卡"])
            dash.secondaryBtn.label:SetText(L["瞻仰英灵殿"])
        end
        dash.primaryBtn:Enable()
        dash.primaryBtn:SetAlpha(1.0)
        dash.tertiaryBtn:SetShown(isLive and not isFallen)

        local dispLv = (ol.fallen and ol.fallen.level) or lv
        dash.subText:SetText(string.format("Lv.%d %s %s  ·  %s  ·  %s %s",
            dispLv, m.race or "", m.className or "",
            AC.OneLife.GetTrustLabel(ol.trustTier),
            isFallen and L["生前存活"] or L["零死存活"],
            AC.FormatPlayTime(curPlayed)))
        dash.oathLine:SetText(string.format(L["出征誓言：「%s」"], ol.oathText or L["此生仅有一命，不达 60 誓不回头！"]))

        local verStr = (ol.serverVerifiedAt and ol.serverVerifiedAt > 0)
            and (L["最近服务端 0 死核验："] .. FormatShortDate(ol.serverVerifiedAt))
            or L["等待服务端核验"]
        dash.metaLine:SetText(string.format(L["启誓时间：%s（自 Lv.%d） · 全程覆盖率 %d%% · %s"],
            date("%Y-%m-%d", ol.enrolledAt or AC.Now()), ol.enrolledLevel or 1, cov, verStr))

        -- Milestone Nodes
        for _, node in ipairs(enrolledBox.msNodes) do
            local mLv = node.targetLv
            local reached = dispLv >= mLv
            local rec = ol.milestones and ol.milestones[mLv]
            if reached then
                node:SetBackdropColor(0.24, 0.17, 0.08, 0.96)
                node:SetBackdropBorderColor(0.98, 0.80, 0.34, 0.98)
                node.lvText:SetTextColor(1.0, 0.88, 0.48)
                node.subText:SetText(rec and date("%m/%d", rec.at) or L["达成"])
                node.subText:SetTextColor(0.50, 0.92, 0.64)
            else
                node:SetBackdropColor(0.075, 0.068, 0.060, 0.94)
                node:SetBackdropBorderColor(0.30, 0.26, 0.20, 0.72)
                node.lvText:SetTextColor(0.56, 0.52, 0.46)
                node.subText:SetText(string.format("-%d", math.max(1, mLv - dispLv)))
                node.subText:SetTextColor(0.46, 0.42, 0.36)
            end
        end

        -- Affixes Summary
        local afItems = AC.OneLife.GetAffixLabels(ol.affixes, ol.affixViolations)
        if #afItems == 0 then
            enrolledBox.affixBody:SetText(L["• 标准一命挑战（未附加额外自强词缀）\n• 核心红线：战网服务端 stat #60 == 0\n• 满级 Lv.60 后永久锁定不朽徽章！"])
        else
            local lines = {}
            for _, it in ipairs(afItems) do
                if it.broken then
                    table.insert(lines, string.format("|cFFF87171✖ %s|r |cFF9CA3AF(Lv.%d 破戒)|r", it.label, (it.violation and it.violation.level) or 1))
                else
                    table.insert(lines, string.format("|cFF4ADE80● %s|r |cFF9CA3AF(完好)|r", it.label))
                end
            end
            enrolledBox.affixBody:SetText(table.concat(lines, "\n"))
        end

        -- Fallen Forensics + Close Calls Scroll
        local calls = ol.closeCalls or {}
        enrolledBox.ccHint:SetText(string.format(L["累计 %d 次"], #calls))
        if isFallen and ol.fallen then
            local fd = ol.fallen
            local coordStr = (fd.x and fd.y) and string.format(" (%.1f, %.1f)", fd.x * 100, fd.y * 100) or ""
            local lw = (fd.lastWords and fd.lastWords ~= "") and string.format(L["\n临终遗言：「%s」"], fd.lastWords) or ""
            local ep = (fd.epitaph and fd.epitaph ~= "") and string.format(L["\n墓志铭：「%s」"], fd.epitaph) or ""
            enrolledBox.fallenText:SetText(string.format(
                L["|cFFF87171陨落现场|r：%s%s · Lv.%d · %s\n致命原因：%s%s%s"],
                fd.zone or L["未知区域"], coordStr, fd.level or dispLv,
                FormatShortDate(fd.at), fd.cause or L["力竭陨落"], lw, ep
            ))
            enrolledBox.fallenCard:Show()
            enrolledBox.ccScroll:ClearAllPoints()
            enrolledBox.ccScroll:SetPoint("TOPLEFT", 12, -134)
            enrolledBox.ccScroll:SetHeight(186)
        else
            enrolledBox.fallenCard:Hide()
            enrolledBox.ccScroll:ClearAllPoints()
            enrolledBox.ccScroll:SetPoint("TOPLEFT", 12, -36)
            enrolledBox.ccScroll:SetHeight(286)
        end

        ClearPool(enrolledBox.ccPool)
        if #calls == 0 then
            enrolledBox.ccEmpty:SetText(L["尚未踏入鬼门关——稳扎稳打！\n战斗中血量跌破 15% 并最终活着脱战后，将自动记入此处。"])
            enrolledBox.ccEmpty:Show()
            enrolledBox.ccScroll.child:SetHeight(120)
        else
            enrolledBox.ccEmpty:Hide()
            local y = 0
            local idx = 0
            for i = #calls, 1, -1 do
                idx = idx + 1
                local rec = calls[i]
                local row = enrolledBox.ccPool[idx]
                if not row then
                    row = CreateFrame("Frame", nil, enrolledBox.ccScroll.child, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row:SetSize(490, 44)
                    row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                    row.title:SetPoint("TOPLEFT", 10, -6)
                    row.title:SetWidth(360)
                    row.title:SetJustifyH("LEFT")
                    row.title:SetWordWrap(false)
                    row.hp = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.hp:SetPoint("TOPRIGHT", -10, -6)
                    row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.sub:SetPoint("BOTTOMLEFT", 10, 6)
                    row.sub:SetWidth(470)
                    row.sub:SetJustifyH("LEFT")
                    row.sub:SetWordWrap(false)
                    row.sub:SetTextColor(0.68, 0.64, 0.56)
                    enrolledBox.ccPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -y)
                local isMiracle = rec.miracle == true
                C.ApplyBox(row,
                    isMiracle and { 0.16, 0.06, 0.06, 0.94 } or { 0.095, 0.082, 0.068, 0.92 },
                    isMiracle and { 0.94, 0.34, 0.28, 0.90 } or { 0.38, 0.32, 0.22, 0.72 }, 1)
                local mobTxt = (rec.mob and rec.mob ~= "") and (L["激战 "] .. rec.mob) or L["野外生死一线"]
                row.title:SetText(string.format("%s#%d · Lv.%d %s · %s",
                    isMiracle and L["[极限] "] or "", i, rec.level or 1, rec.zone or "", mobTxt))
                row.title:SetTextColor(isMiracle and 1.0 or 0.95, isMiracle and 0.68 or 0.86, isMiracle and 0.52 or 0.66)
                row.hp:SetText(string.format("%.1f%% HP", rec.minHpPct or 0))
                row.hp:SetTextColor(isMiracle and 1.0 or 0.98, isMiracle and 0.34 or 0.64, isMiracle and 0.30 or 0.34)
                row.sub:SetText(string.format("%s%s", FormatShortDate(rec.at),
                    (rec.subzone and rec.subzone ~= "") and (" · " .. rec.subzone) or ""))
                row:Show()
                y = y + 48
            end
            enrolledBox.ccScroll.child:SetHeight(math.max(120, y + 6))
        end

        -- Right Telemetry KPIs
        local miracles = 0
        for _, rec in ipairs(calls) do
            if rec.miracle then miracles = miracles + 1 end
        end
        local sigOk = AC.OneLife.VerifyIntegritySig(ol, chKey)
        enrolledBox.kpiText:SetText(string.format(
            L["• 零死存活时长：|cFFFFD100%s|r\n• 全程在线覆盖：|cFF4ADE80%d%%|r\n• 鬼门关生还：|cFFF87171%d 次|r（极限 <=5%%：%d 次）\n• 累计斩怪 / 任务：%d / %d\n• 家族世代：第 %d 代\n• 存档完整性：%s"],
            AC.FormatPlayTime(curPlayed),
            cov,
            #calls, miracles,
            s.totalKills or 0, s.totalQuests or 0,
            ol.generation or 1,
            sigOk and L["|cFF4ADE80校验通过|r"] or L["|cFFF59E0B检测到外部变更|r"]
        ))
    end

    local function RefreshHall()
        local allEntries = AC.OneLife and AC.OneLife.ListHallEntries("all", hallSort) or {}
        local immCnt, aliveCnt, fallenCnt = 0, 0, 0
        for _, e in ipairs(allEntries) do
            if e.status == "immortal" then immCnt = immCnt + 1
            elseif e.status == "alive" then aliveCnt = aliveCnt + 1
            elseif e.status == "fallen_immortal" then immCnt = immCnt + 1; fallenCnt = fallenCnt + 1
            elseif e.status == "fallen" then fallenCnt = fallenCnt + 1 end
        end
        hall.summaryText:SetText(string.format(L["战网英灵殿 · 共 %d 位勇士（不朽 %d · 征途 %d · 英灵 %d）"],
            #allEntries, immCnt, aliveCnt, fallenCnt))

        for k, fb in pairs(hall.filterBtns) do
            SetPillActive(fb, k == hallFilter)
        end
        hall.btnSort.label:SetText(hallSort == "recent" and L["按时间"] or L["按等级"])

        local entries = AC.OneLife and AC.OneLife.ListHallEntries(hallFilter, hallSort) or {}
        ClearPool(hall.listPool)

        local activeEntry = nil
        for _, e in ipairs(entries) do
            if e.charGuid == selectedHallGuid then
                activeEntry = e
                break
            end
        end
        if not activeEntry and #entries > 0 then
            activeEntry = entries[1]
            selectedHallGuid = activeEntry.charGuid
        end

        if #entries == 0 then
            hall.listEmpty:SetText(L["当前筛选下暂无一命勇士档案。"])
            hall.listEmpty:Show()
            hall.listScroll.child:SetHeight(120)
            hall.detEmpty:Show()
            hall.detInner:Hide()
            hall._activeEntry = nil
            return
        end
        hall.listEmpty:Hide()
        hall.detEmpty:Hide()
        hall.detInner:Show()

        local y = 0
        for idx, e in ipairs(entries) do
            local btn = hall.listPool[idx]
            if not btn then
                btn = CreateFrame("Button", nil, hall.listScroll.child, BackdropTemplateMixin and "BackdropTemplate" or nil)
                btn:SetSize(268, 56)
                btn.name = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                btn.name:SetPoint("TOPLEFT", 10, -7)
                btn.name:SetWidth(174)
                btn.name:SetJustifyH("LEFT")
                btn.name:SetWordWrap(false)
                btn.lv = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                btn.lv:SetPoint("TOPRIGHT", -10, -8)
                btn.sub = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                btn.sub:SetPoint("TOPLEFT", 10, -25)
                btn.sub:SetWidth(248)
                btn.sub:SetJustifyH("LEFT")
                btn.sub:SetWordWrap(false)
                btn.sub:SetTextColor(0.76, 0.72, 0.62)
                btn.foot = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                btn.foot:SetPoint("BOTTOMLEFT", 10, 6)
                btn.foot:SetWidth(248)
                btn.foot:SetJustifyH("LEFT")
                btn.foot:SetWordWrap(false)
                btn.foot:SetTextColor(0.58, 0.54, 0.46)
                hall.listPool[idx] = btn
            end
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", 0, -y)
            local isSel = (activeEntry and e.charGuid == activeEntry.charGuid)
            local isF = (e.status == "fallen" or e.status == "fallen_immortal")
            local isIm = (e.status == "immortal" or e.status == "fallen_immortal")
            C.ApplyBox(btn,
                isSel and { 0.17, 0.135, 0.088, 0.98 } or { 0.082, 0.074, 0.064, 0.92 },
                isSel and { 0.96, 0.78, 0.36, 0.96 } or (isF and { 0.44, 0.36, 0.38, 0.72 } or { 0.34, 0.28, 0.20, 0.68 }),
                1)
            local cr, cg, cb = AC.GetClassColorRGB(e.classToken)
            local genS = ((e.generation or 1) > 1) and (" #" .. tostring(e.generation)) or ""
            btn.name:SetText((e.name or L["无名英雄"]) .. genS)
            btn.name:SetTextColor(cr, cg, cb)
            local tagTxt = isF and L["英灵"] or (isIm and L["不朽"] or L["存活"])
            btn.lv:SetText(string.format("Lv.%d · %s", e.maxLevel or 1, tagTxt))
            btn.lv:SetTextColor(isF and 0.88 or (isIm and 1.0 or 0.46), isF and 0.46 or (isIm and 0.84 or 0.92), isF and 0.44 or (isIm and 0.34 or 0.62))
            btn.sub:SetText(string.format("%s · %s · %s",
                e.className or "", AC.FormatPlayTime(e.survivedPlayedSec or 0),
                AC.OneLife.GetTrustLabel(e.trustTier)))
            if isF and e.deathInfo then
                btn.foot:SetText(string.format("%s · %s", e.deathInfo.zone or "", e.deathInfo.cause or ""))
            else
                btn.foot:SetText(string.format(L["斩怪 %d · 鬼门关 %d 次"], e.kills or 0, e.closeCallCount or 0))
            end
            local guidCopy = e.charGuid
            btn:SetScript("OnClick", function()
                selectedHallGuid = guidCopy
                v:Refresh()
            end)
            btn:Show()
            y = y + 60
        end
        hall.listScroll.child:SetHeight(math.max(120, y + 6))

        -- Render Selected Detail & 19-Slot Final Paperdoll
        hall._activeEntry = activeEntry
        local e = activeEntry
        local isF = (e.status == "fallen" or e.status == "fallen_immortal")
        local isIm = (e.status == "immortal" or e.status == "fallen_immortal")
        local cr, cg, cb = AC.GetClassColorRGB(e.classToken)
        local genS = ((e.generation or 1) > 1) and string.format(L[" · 第 %d 代"], e.generation) or ""

        hall.detName:SetText((e.name or L["无名英雄"]) .. genS)
        hall.detName:SetTextColor(cr, cg, cb)
        hall.detMeta:SetText(string.format("Lv.%d %s %s · %s · %s",
            e.maxLevel or 1, e.race or "", e.className or "",
            AC.OneLife.GetStatusLabel(e.status), AC.OneLife.GetTrustLabel(e.trustTier)))
        hall.btnDetEpitaph:SetShown(isF)

        if isF and e.deathInfo then
            local d = e.deathInfo
            local coordS = (d.x and d.y) and string.format(" (%.1f, %.1f)", d.x * 100, d.y * 100) or ""
            local extra = (d.epitaph and d.epitaph ~= "") and (L["墓志铭：「"] .. d.epitaph .. "」")
                or ((d.lastWords and d.lastWords ~= "") and (L["遗言：「"] .. d.lastWords .. "」") or L["可点右上角刻录墓志铭"])
            hall.detQuote:SetText(string.format(L["陨落：%s%s · %s\n%s"],
                d.zone or L["艾泽拉斯"], coordS, d.cause or L["力竭陨落"], extra))
            hall.ctrHalo:SetVertexColor(0.68, 0.72, 0.80, 0.22)
            hall.ctrBadge:SetText("R.I.P  Lv." .. tostring(e.maxLevel or 1))
            hall.ctrBadge:SetTextColor(0.86, 0.50, 0.48)
        elseif isIm then
            hall.detQuote:SetText(string.format(L["不朽誓言：「%s」\n于 %s 零死亡登顶 Lv.%d！"],
                e.oathText or "", date("%Y-%m-%d", e.endedAt or AC.Now()), e.maxLevel or 60))
            hall.ctrHalo:SetVertexColor(1.0, 0.82, 0.30, 0.28)
            hall.ctrBadge:SetText("★ Lv." .. tostring(e.maxLevel or 60))
            hall.ctrBadge:SetTextColor(1.0, 0.86, 0.38)
        else
            hall.detQuote:SetText(string.format(L["出征誓言：「%s」\n自 %s 起零死征战中"],
                e.oathText or "", date("%Y-%m-%d", e.enrolledAt or AC.Now())))
            hall.ctrHalo:SetVertexColor(0.96, 0.56, 0.26, 0.24)
            hall.ctrBadge:SetText("Lv." .. tostring(e.maxLevel or 1))
            hall.ctrBadge:SetTextColor(0.98, 0.80, 0.42)
        end
        hall.ctrStatus:SetText(AC.OneLife.GetStatusLabel(e.status) .. " · " .. AC.OneLife.GetTrustLabel(e.trustTier))
        hall.ctrStatus:SetTextColor(0.86, 0.80, 0.66)

        local afItems = AC.OneLife.GetAffixLabels(e.affixes, e.affixViolations)
        local afParts = {}
        for _, it in ipairs(afItems) do
            table.insert(afParts, it.broken and ("|cFFF87171" .. it.label .. "(破)|r") or ("|cFF4ADE80" .. it.label .. "|r"))
        end
        local afStr = (#afParts > 0) and table.concat(afParts, " · ") or L["标准一命"]
        local topZNames = {}
        for _, z in ipairs(e.topZones or {}) do
            if z.zone then table.insert(topZNames, z.zone) end
        end
        local tzStr = (#topZNames > 0) and table.concat(topZNames, " / ") or L["暂无记录"]
        local heirStr = (e.heirloomName and e.heirloomName ~= "") and e.heirloomName or L["暂无"]

        hall.ctrStats:SetText(string.format(
            L["存活时长：%s（覆盖率 %d%%）\n累计斩怪：%d · 完成任务：%d\n鬼门关生还：%d 次\n最深足迹：%s\n挚爱兵器：%s\n自强词缀：%s"],
            AC.FormatPlayTime(e.survivedPlayedSec or 0), e.coveragePct or 100,
            e.kills or 0, e.quests or 0,
            e.closeCallCount or 0,
            tzStr, heirStr, afStr
        ))

        -- Populate 19-slot final gear snapshot
        local snap = e.finalGearSnapshot
        local slotsMap = (type(snap) == "table" and type(snap.slots) == "table") and snap.slots or {}
        local avgIlvl = (type(snap) == "table" and tonumber(snap.avgIlvl)) or 0
        hall.pdIlvl:SetText(avgIlvl > 0 and string.format(L["均装等 %.1f"], avgIlvl) or L["无快照"])
        if Snap then
            for _, def in ipairs(Snap.ALL_SLOTS) do
                local btn = hall.slots[def.id]
                if btn then
                    local item = slotsMap[def.id] or slotsMap[tostring(def.id)]
                    btn:SetSlotItem(def.id, L[def.short or def.name], item, false, nil, false)
                end
            end
        end
    end

    function v:Refresh()
        if subMode == "hall" then
            RefreshHall()
        else
            RefreshDashboard()
        end
    end

    return v
end
