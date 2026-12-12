-- ForeverTale: View 05 — Goblin Treasury Balance Scale & Mount Dream Fund Vault (地精宝库)

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local VV = AC.VisualViews
local CONTENT_W = VV.CONTENT_W
local CONTENT_H = VV.CONTENT_H
local ClearPool = VV.ClearPool

local function GetC()
    return AC.Charts
end

local function LimitLine(label, width, alignment)
    label:SetWidth(width)
    label:SetJustifyH(alignment or "LEFT")
    label:SetWordWrap(false)
end

local function ShowDetails(owner, title, ...)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:SetText(title, 0.98, 0.86, 0.56)
    for i = 1, select("#", ...) do
        local line = select(i, ...)
        if line and line ~= "" then GameTooltip:AddLine(line, 0.84, 0.80, 0.72, true) end
    end
    GameTooltip:Show()
end

local function HideDetails()
    if GameTooltip then GameTooltip:Hide() end
end

local function FormatEntry(title, entry, sign)
    if not entry or (entry.amount or 0) <= 0 then return title .. "   " .. L["暂无记录"] end
    local detail = { entry.label or AC.Analytics.GetGoldCategoryLabel(entry.category) }
    if (entry.level or 0) > 0 then detail[#detail + 1] = "Lv." .. entry.level end
    if (entry.recordedAt or 0) > 0 then detail[#detail + 1] = date("%Y-%m-%d %H:%M", entry.recordedAt) end
    return title .. "   " .. sign .. AC.FormatMoney(entry.amount) .. "\n|cFFC3B59B" .. table.concat(detail, " · ") .. "|r"
end

local function RenderRanking(rows, categories, field, total)
    -- Sort a copy: analytics caches this list for the ledger and other panels.
    local ranked = {}
    for _, category in ipairs(categories) do
        if (category[field] or 0) > 0 then ranked[#ranked + 1] = category end
    end
    table.sort(ranked, function(a, b)
        if a[field] ~= b[field] then return a[field] > b[field] end
        return (a.category or "") < (b.category or "")
    end)
    for i, row in ipairs(rows) do
        local category = ranked[i]
        row.button:SetShown(category ~= nil)
        row.button.category = category and category.category
        row.button.direction = field == "income" and "in" or "out"
        row.track:SetShown(category ~= nil)
        row.fl:SetShown(category ~= nil)
        if category then
            local amount = category[field]
            row.nm:SetText(category.label or AC.Analytics.GetGoldCategoryLabel(category.category))
            row.vl:SetText(AC.FormatSignedMoney(field == "income" and amount or -amount))
            row.fl:SetWidth(math.max(1, math.min(216, 216 * amount / math.max(1, total))))
        else
            row.nm:SetText(i == 1 and L["暂无记录"] or "")
            row.vl:SetText("")
        end
    end
end

-- VIEW 05: 地精宝库「金库盈亏天平 & 坐骑梦想储蓄箱」(Spacious 854 x 600)
-- ============================================================================
function VV.BuildTreasuryVaultView(parent, ctx, legacyFallbackBuilder)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local subMode = "vault" -- "vault" | "classic"
    local budgetChar, budgetGold

    local vaultHost = CreateFrame("Frame", nil, v)
    vaultHost:SetPoint("TOPLEFT", 0, 0)
    vaultHost:SetSize(CONTENT_W, CONTENT_H)

    local ledgerHost = CreateFrame("Frame", nil, v)
    ledgerHost:SetPoint("TOPLEFT", 0, 0)
    ledgerHost:SetSize(CONTENT_W, CONTENT_H)
    ledgerHost:Hide()
    if type(legacyFallbackBuilder) == "function" then
        v.legacyView = legacyFallbackBuilder(ledgerHost)
    end

    -- Top 3 Vault Treasure KPI Cards (854 x 78)
    v.vaultKpis = {}
    local kpiDefs = {
        { lbl = L["当前余额"], w = 292, goldBorder = true },
        { lbl = L["历史最高随身金币"], w = 280, goldBorder = false },
        { lbl = L["战网家族合库"], w = 258, goldBorder = false },
    }
    local kx = 0
    for i, kd in ipairs(kpiDefs) do
        local kc = C.CreateCard(vaultHost, kd.w, 78, kd.goldBorder and C.COLORS.borderGold or C.COLORS.borderSubtle)
        kc:SetPoint("TOPLEFT", kx, 0)
        kc.lbl = kc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        kc.lbl:SetPoint("TOPLEFT", 14, -11)
        kc.lbl:SetText(kd.lbl)
        kc.lbl:SetTextColor(0.78, 0.72, 0.60)
        LimitLine(kc.lbl, i == 1 and 126 or 115)
        kc.right = kc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        kc.right:SetPoint("TOPRIGHT", -14, -11)
        kc.right:SetTextColor(0.54, 0.90, 0.82)
        LimitLine(kc.right, kd.w - (i == 1 and 160 or 149), "RIGHT")
        kc.val = kc:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        kc.val:SetPoint("BOTTOMLEFT", 14, 15)
        kc.val:SetTextColor(0.99, 0.88, 0.56)
        LimitLine(kc.val, kd.w - 28)
        v.vaultKpis[i] = kc
        kx = kx + kd.w + 12
    end

    for i = 1, 2 do
        local card = v.vaultKpis[i]
        card:EnableMouse(true)
        card:SetScript("OnEnter", function(s) ShowDetails(s, s.lbl:GetText(), s.val:GetText(), s.detail) end)
        card:SetScript("OnLeave", HideDetails)
    end

    -- Card 3 ("战网家族合库"): hover for per-character gold breakdown, click to open Warband tab
    local famCard = v.vaultKpis[3]
    if famCard then
        famCard:EnableMouse(true)
        famCard:SetScript("OnEnter", function(s)
            s:SetBackdropBorderColor(0.94, 0.78, 0.36, 0.96)
            if GameTooltip and AC.Analytics and AC.Analytics.AppendWarbandGoldTooltip then
                GameTooltip:SetOwner(s, "ANCHOR_BOTTOM")
                GameTooltip:ClearLines()
                AC.Analytics.AppendWarbandGoldTooltip(GameTooltip, nil, {
                    maxRows = 15,
                    showPct = true,
                    footerHint = L["点击前往战团总览 · 各角色登录一次自动同步随身金币"],
                })
                GameTooltip:Show()
            end
        end)
        famCard:SetScript("OnLeave", function(s)
            local b = C.COLORS.borderSubtle
            s:SetBackdropBorderColor(b[1], b[2], b[3], b[4] or 1)
            if GameTooltip then GameTooltip:Hide() end
        end)
        famCard:SetScript("OnMouseUp", function(_, btn)
            if btn == "LeftButton" and AC.OpenTab then
                AC.OpenTab("family")
            end
        end)
    end

    -- Middle Left (510 x 326): Illustrated Tilted Brass RPG Balance Scale (ZERO text collision!)
    local scaleCard = C.CreateCard(vaultHost, 510, 326, C.COLORS.borderSubtle)
    scaleCard:SetPoint("TOPLEFT", 0, -90)

    local scHead = scaleCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    scHead:SetPoint("TOPLEFT", 14, -11)
    v.scaleTitle = scHead
    LimitLine(scHead, 172)
    scHead:SetTextColor(0.95, 0.80, 0.46)

    -- Remember the visible scope separately for each character this session.
    AC.UIState.goldArchive = AC.UIState.goldArchive or {}
    local scope = AC.UIState.goldArchive
    v.detailBtn = C.CreatePillButton(scaleCard, L["仅明细"], 80, 20, function()
        scope[ctx.getCharKey()] = false
        v:Refresh()
    end)
    v.archiveBtn = C.CreatePillButton(scaleCard, L["含归档"], 80, 20, function()
        scope[ctx.getCharKey()] = true
        v:Refresh()
    end)
    v.archiveBtn:SetPoint("TOPRIGHT", -134, -7)
    v.detailBtn:SetPoint("RIGHT", v.archiveBtn, "LEFT", -5, 0)

    v.scaleNote = scaleCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.scaleNote:SetPoint("TOPLEFT", 14, -30)
    LimitLine(v.scaleNote, 482)
    scaleCard:EnableMouse(true)
    scaleCard:SetScript("OnEnter", function(s)
        ShowDetails(s, scHead:GetText(), v.scaleCounts, v.scaleWarning,
            v.panInLbl:GetText(), v.panOutLbl:GetText(), v.netBadgeTxt:GetText())
    end)
    scaleCard:SetScript("OnLeave", HideDetails)
    local scLink = CreateFrame("Button", nil, scaleCard)
    scLink:SetSize(114, 20)
    scLink:SetPoint("TOPRIGHT", -14, -10)
    local scLinkTxt = scLink:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    scLinkTxt:SetPoint("RIGHT", 0, 0)
    scLinkTxt:SetText(L["查看明细流水 >"])
    scLinkTxt:SetTextColor(0.54, 0.88, 0.84)
    scLink:SetScript("OnClick", function()
        if AC.Drill then AC.Drill.Push("gold_ledger", { category = "all", direction = "all", resetLevel = true }, L["金币收支流水"]) end
    end)

    v.scaleCanvas = CreateFrame("Frame", nil, scaleCard)
    v.scaleCanvas:SetPoint("TOPLEFT", 14, -52)
    v.scaleCanvas:SetSize(482, 118)
    v.scaleLines = {}

    v.panInLbl = v.scaleCanvas:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.panInLbl:SetPoint("TOPLEFT", 0, 0)
    LimitLine(v.panInLbl, 236, "CENTER")
    v.panInLbl:SetTextColor(0.99, 0.88, 0.56)
    v.panOutLbl = v.scaleCanvas:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.panOutLbl:SetPoint("TOPRIGHT", 0, 0)
    LimitLine(v.panOutLbl, 236, "CENTER")
    v.panOutLbl:SetTextColor(0.98, 0.56, 0.52)

    v.netBadge = CreateFrame("Frame", nil, v.scaleCanvas)
    v.netBadge:SetSize(220, 22)
    v.netBadge:SetPoint("BOTTOM", 0, 4)
    C.ApplyBox(v.netBadge, { 0.08, 0.16, 0.11, 0.94 }, { 0.34, 0.84, 0.54, 0.82 }, 1)
    v.netBadgeTxt = v.netBadge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.netBadgeTxt:SetPoint("CENTER", 0, 0)

    v.inRows, v.outRows = {}, {}
    for _, spec in ipairs({
        { x = 14,  title = L["累计收入分类"], col = { 0.96, 0.82, 0.44 }, barCol = { 0.92, 0.72, 0.28 }, dst = v.inRows },
        { x = 260, title = L["累计支出分类"], col = { 0.96, 0.56, 0.52 }, barCol = { 0.86, 0.36, 0.34 }, dst = v.outRows },
    }) do
        local box = CreateFrame("Frame", nil, scaleCard)
        box:SetSize(236, 138)
        box:SetPoint("BOTTOMLEFT", spec.x, 12)
        C.ApplyBox(box, { 0.055, 0.048, 0.042, 0.92 }, { 0.32, 0.26, 0.18, 0.65 }, 1)
        local hd = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        hd:SetPoint("TOPLEFT", 10, -8)
        hd:SetText(spec.title .. " · TOP 3")
        hd:SetTextColor(spec.col[1], spec.col[2], spec.col[3])
        for r = 1, 3 do
            local nm = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nm:SetPoint("TOPLEFT", 10, -32 - (r - 1) * 34)
            LimitLine(nm, 93)
            nm:SetTextColor(0.82, 0.76, 0.66)
            local vl = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            vl:SetPoint("TOPRIGHT", -10, -32 - (r - 1) * 34)
            LimitLine(vl, 120, "RIGHT")
            vl:SetTextColor(spec.col[1], spec.col[2], spec.col[3])
            local trk = box:CreateTexture(nil, "ARTWORK")
            trk:SetPoint("TOPLEFT", 10, -50 - (r - 1) * 34)
            trk:SetSize(216, 6)
            trk:SetColorTexture(0.16, 0.14, 0.11, 0.95)
            local fl = box:CreateTexture(nil, "OVERLAY")
            fl:SetPoint("LEFT", trk, "LEFT", 0, 0)
            fl:SetHeight(6)
            fl:SetColorTexture(spec.barCol[1], spec.barCol[2], spec.barCol[3], 0.95)
            local button = CreateFrame("Button", nil, box)
            button:SetPoint("TOPLEFT", 8, -28 - (r - 1) * 34)
            button:SetSize(220, 32)
            button:SetScript("OnEnter", function(s)
                ShowDetails(s, nm:GetText(), vl:GetText(), v.scaleCounts, v.scaleWarning, L["查看明细流水 >"])
            end)
            button:SetScript("OnLeave", HideDetails)
            button:SetScript("OnClick", function(s)
                if not AC.Drill or not s.category then return end
                AC.Drill.Push("gold_ledger", {
                    category = s.category == "flight" and "taxi" or s.category,
                    direction = s.direction, resetLevel = true,
                }, nm:GetText())
            end)
            spec.dst[r] = { nm = nm, vl = vl, fl = fl, track = trk, button = button }
        end
    end

    -- Middle Right (332 x 326): Mount Dream Fund Chest
    local chestCard = C.CreateCard(vaultHost, 332, 326, C.COLORS.borderGold)
    chestCard:SetPoint("TOPLEFT", 522, -90)

    local chHead = chestCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    chHead:SetPoint("TOPLEFT", 14, -11)
    chHead:SetText(L["梦想基金宝箱"])
    chHead:SetTextColor(0.96, 0.82, 0.46)

    -- The two budgets are optional planning references, not purchase or price data.
    v.budgetBtns = {}
    for _, gold in ipairs({ 1000, 100 }) do
        local button = C.CreatePillButton(chestCard, AC.FormatMoney(gold * 10000), 66, 21, function()
            budgetGold = gold
            v:Refresh()
        end)
        if gold == 1000 then button:SetPoint("TOPRIGHT", -14, -8)
        else button:SetPoint("RIGHT", v.budgetBtns[1000], "LEFT", -5, 0) end
        v.budgetBtns[gold] = button
    end

    local chestHero = CreateFrame("Frame", nil, chestCard)
    chestHero:SetPoint("TOPLEFT", 14, -38)
    chestHero:SetSize(304, 66)
    C.ApplyBox(chestHero, { 0.07, 0.058, 0.044, 0.94 }, { 0.64, 0.48, 0.22, 0.78 }, 1)

    local chIco = chestHero:CreateTexture(nil, "ARTWORK")
    chIco:SetSize(42, 42)
    chIco:SetPoint("LEFT", 11, 0)
    chIco:SetTexture("Interface\\Icons\\Ability_Mount_RidingHorse")
    chIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if AC.Surface and AC.Surface.ApplyCircleMask then AC.Surface.ApplyCircleMask(chestHero, chIco) end

    v.dreamTitle = chestHero:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.dreamTitle:SetPoint("TOPLEFT", 64, -12)
    LimitLine(v.dreamTitle, 230)
    v.dreamTitle:SetTextColor(0.98, 0.86, 0.56)

    v.dreamSub = chestHero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.dreamSub:SetPoint("TOPLEFT", 64, -36)
    LimitLine(v.dreamSub, 230)
    v.dreamSub:SetTextColor(0.70, 0.64, 0.54)

    v.dreamPct = chestCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.dreamPct:SetPoint("TOPLEFT", 14, -122)
    v.dreamPct:SetWidth(164)
    v.dreamPct:SetJustifyH("LEFT")
    v.dreamPct:SetWordWrap(false)
    v.dreamPct:SetTextColor(0.96, 0.84, 0.50)

    v.dreamGap = chestCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.dreamGap:SetPoint("TOPRIGHT", -14, -122)
    v.dreamGap:SetWidth(134)
    v.dreamGap:SetJustifyH("RIGHT")
    v.dreamGap:SetWordWrap(false)
    v.dreamGap:SetTextColor(0.64, 0.58, 0.49)

    local chTrack = CreateFrame("Frame", nil, chestCard)
    chTrack:SetPoint("TOPLEFT", 14, -142)
    chTrack:SetSize(304, 14)
    C.ApplyBox(chTrack, { 0.055, 0.048, 0.038, 0.96 }, { 0.56, 0.44, 0.22, 0.78 }, 1, { role = "well" })
    v.dreamFill = chTrack:CreateTexture(nil, "ARTWORK")
    v.dreamFill:SetPoint("LEFT", 2, 0)
    v.dreamFill:SetHeight(10)
    if AC.Surface and AC.Surface.SetHorizontalGradient then
        AC.Surface.SetHorizontalGradient(v.dreamFill, 0.66, 0.46, 0.12, 0.98, 0.99, 0.84, 0.36, 1.0)
    else
        v.dreamFill:SetColorTexture(0.94, 0.76, 0.30, 0.96)
    end
    local dreamCap = chTrack:CreateTexture(nil, "OVERLAY")
    dreamCap:SetSize(3, 10)
    dreamCap:SetPoint("TOPRIGHT", v.dreamFill, "TOPRIGHT", 0, 0)
    if type(dreamCap.SetBlendMode) == "function" then pcall(dreamCap.SetBlendMode, dreamCap, "ADD") end
    dreamCap:SetColorTexture(1, 0.97, 0.86, 0.82)

    local etaBox = CreateFrame("Frame", nil, chestCard)
    etaBox:SetPoint("TOPLEFT", 14, -172)
    etaBox:SetSize(304, 72)
    C.ApplyBox(etaBox, { 0.055, 0.11, 0.11, 0.92 }, { 0.28, 0.66, 0.62, 0.72 }, 1)
    v.dreamEta = etaBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.dreamEta:SetPoint("TOPLEFT", 11, -11)
    v.dreamEta:SetWidth(282)
    v.dreamEta:SetJustifyH("LEFT")
    v.dreamEta:SetSpacing(4)
    v.dreamEta:SetTextColor(0.66, 0.94, 0.90)

    v.nextDream = chestCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.nextDream:SetPoint("BOTTOMLEFT", 14, 18)
    v.nextDream:SetWidth(304)
    v.nextDream:SetJustifyH("LEFT")
    v.nextDream:SetSpacing(3)
    v.nextDream:SetTextColor(0.76, 0.70, 0.60)
    v.nextDream:SetText(L["预算仅供参考，实际价格和购买条件以游戏内为准。"])

    -- Chronological balance samples and observed ledger extremes.
    local curveCard = C.CreateCard(vaultHost, 544, 172, C.COLORS.borderSubtle)
    curveCard:SetPoint("TOPLEFT", 0, -428)
    local cvHead = curveCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    cvHead:SetPoint("TOPLEFT", 14, -11)
    cvHead:SetText(L["余额走势 · 按记录先后"])
    LimitLine(cvHead, 266)
    v.curveHint = curveCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.curveHint:SetPoint("TOPRIGHT", -14, -12)
    LimitLine(v.curveHint, 246, "RIGHT")
    v.curveHint:SetTextColor(0.72, 0.80, 0.76)
    cvHead:SetTextColor(0.95, 0.80, 0.46)
    v.curveCanvas = CreateFrame("Frame", nil, curveCard)
    v.curveCanvas:SetPoint("TOPLEFT", 14, -36)
    v.curveCanvas:SetSize(516, 122)
    v.curveLines = {}
    v.curveAreaCols = {}
    local plotX, plotWidth = 104, 402
    v.curveEmpty = v.curveCanvas:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.curveEmpty:SetPoint("CENTER", 0, 0)
    v.curveEmpty:SetText(L["暂无余额记录"])
    v.curveEmpty:SetTextColor(0.78, 0.72, 0.62)
    v.curveYLabels, v.curveGrid = {}, {}
    for gi, frac in ipairs({ 0, 0.5, 1.0 }) do
        local gy = 14 + math.floor(frac * 94)
        local gl = v.curveCanvas:CreateTexture(nil, "BACKGROUND")
        gl:SetPoint("BOTTOMLEFT", v.curveCanvas, "BOTTOMLEFT", plotX, gy)
        gl:SetSize(plotWidth, 1)
        v.curveGrid[gi] = gl
        gl:SetColorTexture(0.66, 0.54, 0.30, gi == 1 and 0.46 or 0.18)
        local yl = v.curveCanvas:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(yl, "Micro", "textMuted") end
        yl:SetPoint("RIGHT", gl, "LEFT", -6, 0)
        LimitLine(yl, plotX - 6, "RIGHT")
        v.curveYLabels[gi] = yl
    end
    v.curvePeakHalo = v.curveCanvas:CreateTexture(nil, "OVERLAY", nil, 3)
    v.curvePeakHalo:SetSize(20, 20)
    v.curvePeakHalo:SetTexture(AC.MEDIA_PATH .. "GlowHalo.tga")
    if type(v.curvePeakHalo.SetBlendMode) == "function" then pcall(v.curvePeakHalo.SetBlendMode, v.curvePeakHalo, "ADD") end
    v.curvePeakHalo:SetVertexColor(1.0, 0.86, 0.36, 0.65)
    v.curvePeakHalo:Hide()
    v.curvePeakDot = v.curveCanvas:CreateTexture(nil, "OVERLAY", nil, 4)
    v.curvePeakDot:SetSize(8, 8)
    v.curvePeakDot:SetTexture(AC.MEDIA_PATH .. "DotSoft.tga")
    v.curvePeakDot:SetVertexColor(1.0, 0.96, 0.78, 1.0)
    v.curvePeakDot:Hide()

    v.curveEndDot = v.curveCanvas:CreateTexture(nil, "OVERLAY", nil, 4)
    v.curveEndDot:SetSize(9, 9)
    v.curveEndDot:SetTexture(AC.MEDIA_PATH .. "DotSoft.tga")
    v.curveEndDot:SetVertexColor(0.36, 0.94, 0.88, 1)
    v.curveEndDot:Hide()

    local hofCard = C.CreateCard(vaultHost, 298, 172, C.COLORS.borderSubtle)
    hofCard:SetPoint("TOPLEFT", 556, -428)
    local hofHead = hofCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hofHead:SetPoint("TOPLEFT", 14, -11)
    v.hofNote = hofCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.hofNote:SetPoint("TOPLEFT", 14, -126)
    v.hofNote:SetWidth(270)
    v.hofNote:SetJustifyH("LEFT")
    v.hofNote:SetSpacing(2)
    v.hofNote:SetTextColor(0.74, 0.70, 0.62)
    v.hofNote:SetText(L["短时间内的同类收支可能合并，旧归档可能缺少明细。"])
    hofCard:EnableMouse(true)
    hofCard:SetScript("OnEnter", function(s)
        ShowDetails(s, hofHead:GetText(), v.hofIn:GetText(), v.hofOut:GetText(), v.hofNote:GetText())
    end)
    hofCard:SetScript("OnLeave", HideDetails)
    hofHead:SetTextColor(0.95, 0.80, 0.46)

    v.hofIn = hofCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.hofIn:SetPoint("TOPLEFT", 14, -35)
    v.hofIn:SetMaxLines(2)
    v.hofIn:SetWidth(270)
    v.hofIn:SetJustifyH("LEFT")
    v.hofIn:SetSpacing(3)
    v.hofIn:SetTextColor(0.95, 0.84, 0.52)

    v.hofOut = hofCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.hofOut:SetPoint("TOPLEFT", 14, -81)
    v.hofOut:SetMaxLines(2)
    v.hofOut:SetWidth(270)
    v.hofOut:SetJustifyH("LEFT")
    v.hofOut:SetSpacing(3)
    v.hofOut:SetTextColor(0.96, 0.58, 0.54)

    local function RenderBalances(ga, current)
        local peak = ga.peakCopper
        local at = ga.peakAt or 0
        local level = (ga.peakLevel or 0) > 0 and ("Lv." .. ga.peakLevel) or nil
        local currentCard, peakCard, familyCard = v.vaultKpis[1], v.vaultKpis[2], v.vaultKpis[3]
        currentCard.lbl:SetText(ga.balanceLive and L["当前余额"] or L["随身金币 · 上次记录"])
        currentCard.val:SetText(ga.balanceKnown and AC.FormatRichMoney(current, false) or L["未知"])
        local gap = ga.balanceKnown and peak and peak - current
        currentCard.detail = gap and (gap > 0 and string.format(L["距峰值 %s"], AC.FormatMoney(gap)) or L["与峰值持平"]) or ""
        currentCard.right:SetText(currentCard.detail)
        peakCard.val:SetText(peak and AC.FormatRichMoney(peak, false) or L["未知"])
        local tags = {}
        if ga.peakOfficial then tags[#tags + 1] = L["官方"] end
        if level then tags[#tags + 1] = level end
        if at > 0 then tags[#tags + 1] = date("%m-%d", at) end
        peakCard.right:SetText(table.concat(tags, " · "))
        if at > 0 then tags[#tags] = date("%Y-%m-%d %H:%M", at) end
        peakCard.detail = table.concat(tags, " · ")
        if peak then
            local source = ga.peakOfficial and L["金额与官方最大金币数量一致。"] or L["取自该角色已记录的最高余额。"]
            peakCard.detail = source .. (#tags > 0 and ("\n" .. peakCard.detail) or "")
        end

        local wb = AC.Analytics.GetWarbandGoldSummary()
        familyCard.val:SetText(AC.FormatRichMoney(wb.totalCopper, false))
        familyCard.right:SetText(string.format(L["%d 名角色 · 明细"], wb.charCount))
    end

    local function RenderBudget(charKey, level, ga, live)
        local current, weekNet = ga.currentCopper, ga.weekNet
        if budgetChar ~= charKey then budgetChar, budgetGold = charKey, nil end
        local gold = budgetGold or (level <= 40 and 100 or 1000)
        for amount, btn in pairs(v.budgetBtns) do btn:SetActive(gold == amount) end
        local target = gold * 10000
        local gap = math.max(0, target - current)
        local fraction = math.min(1, current / target)
        -- Truncate so even a one-copper gap never rounds up to a completed goal.
        local pct = math.min(100, math.floor(current * 1000 / target) / 10)
        v.dreamTitle:SetText(gold == 100 and L["40 级小马圆梦计划"] or L["60 级千金马圆梦计划"])
        v.dreamSub:SetText(string.format(L["参考预算 %s · 骑术与坐骑"], AC.FormatMoney(target)))
        if not ga.balanceKnown then
            v.dreamPct:SetText(L["暂无余额记录"])
            v.dreamGap:SetText("")
            v.dreamFill:Hide()
            dreamCap:Hide()
            v.dreamEta:SetText(L["暂无余额记录"])
            return
        end
        v.dreamPct:SetText(string.format(L["已攒 %s (%.1f%%)"], AC.FormatRichMoney(current, false), pct))
        if v.dreamPct.IsTruncated and v.dreamPct:IsTruncated() then
            v.dreamPct:SetText(string.format("%.1f%%", pct))
        end
        v.dreamGap:SetText(gap == 0 and L["已达标！"] or (L["还差 "] .. AC.FormatRichMoney(gap, false)))
        v.dreamFill:SetShown(fraction > 0)
        dreamCap:SetShown(fraction > 0)
        if fraction > 0 then v.dreamFill:SetWidth(math.max(1, 300 * fraction)) end

        if gap == 0 then
            v.dreamEta:SetText(L["随身余额已达到参考预算。"])
        elseif not live then
            v.dreamEta:SetText(L["此角色当前离线。请登录该角色更新数据。"])
        elseif weekNet == nil then
            v.dreamEta:SetText(L["近 7 天记录不足，暂不估算达标时间。"])
        elseif weekNet <= 0 then
            v.dreamEta:SetText(string.format(L["近 7 天净收支 %s，余额未增长，暂不估算达标时间。"], AC.FormatSignedMoney(weekNet)))
        else
            local days = math.ceil(gap * 7 / weekNet)
            v.dreamEta:SetText(string.format(L["近 7 天净增 %s，按此速度约 %d 天达到预算。"], AC.FormatMoney(weekNet), days))
        end
    end

    local function RenderCurve(points)
        ClearPool(v.curveLines)
        ClearPool(v.curveAreaCols)
        v.curvePeakHalo:Hide()
        v.curvePeakDot:Hide()
        v.curveEndDot:Hide()
        local n = #points
        v.curveEmpty:SetShown(n == 0)
        v.curveHint:SetText("")
        for i, label in ipairs(v.curveYLabels) do
            label:SetText("")
            v.curveGrid[i]:Hide()
        end
        if n == 0 then return end

        -- The analytics layer already preserves both endpoints and extrema.
        local low, high, peakIndex = points[1], points[1], 1
        for i = 2, n do
            low = math.min(low, points[i])
            if points[i] >= high then high, peakIndex = points[i], i end
        end
        local span = high - low
        local function MarkAxis(i, balance)
            v.curveGrid[i]:Show()
            v.curveYLabels[i]:SetText(AC.FormatRichMoney(balance, false))
        end
        if span > 0 then
            MarkAxis(1, low)
            MarkAxis(3, high)
        end
        if span ~= 1 then MarkAxis(2, math.floor((high + low) / 2)) end

        local function Point(index)
            local x = plotX + (n > 1 and (index - 1) * plotWidth / (n - 1) or plotWidth / 2)
            local y = 14 + (span > 0 and (points[index] - low) * 94 / span or 47)
            return x, y
        end
        for i = 1, n - 1 do
            local x1, y1 = Point(i)
            local x2, y2 = Point(i + 1)
            local col = v.curveAreaCols[i]
            if not col then
                col = v.curveCanvas:CreateTexture(nil, "BACKGROUND", nil, 1)
                v.curveAreaCols[i] = col
                if AC.Surface and AC.Surface.SetVerticalGradient then
                    AC.Surface.SetVerticalGradient(col, 0.97, 0.79, 0.30, 0.24, 0.97, 0.79, 0.30, 0.01)
                else
                    col:SetColorTexture(0.97, 0.79, 0.30, 0.14)
                end
            end
            col:ClearAllPoints()
            col:SetPoint("BOTTOMLEFT", v.curveCanvas, "BOTTOMLEFT", x1, 14)
            col:SetSize(x2 - x1, math.max(1, math.min(y1, y2) - 14))
            col:Show()
            VV.DrawSegment(v.curveCanvas, v.curveLines, i, x1, y1, x2, y2, 2.4, 0.98, 0.82, 0.36, 0.98)
        end
        local function MarkPoint(dot, index)
            local x, y = Point(index)
            dot:ClearAllPoints()
            dot:SetPoint("CENTER", v.curveCanvas, "BOTTOMLEFT", x, y)
            dot:Show()
        end
        MarkPoint(v.curvePeakHalo, peakIndex)
        MarkPoint(v.curvePeakDot, peakIndex)
        if peakIndex ~= n then
            MarkPoint(v.curveEndDot, n)
            v.curveHint:SetText(L["金色为最高点 · 青色为末点"])
        else
            v.curveHint:SetText(n == 1 and L["仅有一条余额记录"] or L["末点也是最高点"])
        end
    end

    function v:SetSubMode(mode, skipRefresh)
        if mode == "ledger" then mode = "classic" end
        if mode ~= "vault" and mode ~= "classic" then mode = "vault" end
        subMode = mode
        if not skipRefresh then self:Refresh() end
    end

    function v:Refresh()
        vaultHost:SetShown(subMode == "vault")
        ledgerHost:SetShown(subMode == "classic")

        if subMode == "classic" then
            if self.legacyView and self.legacyView.Refresh then self.legacyView:Refresh() end
            return
        end

        local charKey = ctx.getCharKey()
        local ga = AC.Analytics.GetGoldReport(charKey, scope[charKey])
        self.detailBtn:SetShown(ga.hasArchive == true)
        self.archiveBtn:SetShown(ga.hasArchive == true)
        self.detailBtn:SetActive(ga.detailsOnly)
        self.archiveBtn:SetActive(not ga.detailsOnly)
        local db, live = AC.Analytics.GetCharacterDB(charKey)
        local level = (db and db.summary and db.summary.currentLevel) or 1
        if live then level = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), level) end
        local current = ga.currentCopper or 0
        RenderBalances(ga, current)

        local totIn, totOut = ga.totalIn or 0, ga.totalOut or 0
        local net = ga.netCopper or (totIn - totOut)
        self.scaleCounts = string.format(L["保留明细 %d 条 · 已归档 %d 条"], ga.detailCount or 0, ga.archivedCount or 0)
        self.scaleWarning = nil
        if ga.archiveUnverified and not ga.hasArchive then
            self.scaleWarning = L["部分流水可能重叠，收支合计仅作参考。"]
        elseif ga.archiveUnverified then
            self.scaleWarning = ga.detailsOnly and string.format(L["仅统计 %d 条保留明细，已排除可能重复的旧归档。"], ga.detailCount)
                or L["旧归档可能含重复记录，累计收支仅作参考。当前与峰值按余额计算。"]
        end
        self.scaleTitle:SetText(L["收支合计"])
        hofHead:SetText(ga.hasArchive and not ga.detailsOnly and L["流水之最 · 含归档"] or L["明细流水之最"])
        self.scaleNote:SetText(self.scaleWarning or self.scaleCounts)
        if self.scaleWarning then self.scaleNote:SetTextColor(0.98, 0.72, 0.44)
        else self.scaleNote:SetTextColor(0.76, 0.70, 0.60) end

        local diffRatio = (totIn + totOut > 0) and ((totIn - totOut) / (totIn + totOut)) or 0
        local tilt = math.max(-14, math.min(14, diffRatio * 18))

        ClearPool(self.scaleLines)
        local li = 1
        local cx = 241
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, cx, 32, cx, 84, 3, 0.80, 0.62, 0.25, 0.95)
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, cx - 34, 32, cx + 34, 32, 4, 0.72, 0.54, 0.20, 0.95)
        local lx, ly = 118, 80 - tilt
        local rx, ry = 364, 80 + tilt
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, lx, ly, rx, ry, 3, 0.96, 0.80, 0.40, 0.98)
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, lx, ly, lx - 24, ly - 26, 1.5, 0.76, 0.60, 0.26, 0.85)
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, lx, ly, lx + 24, ly - 26, 1.5, 0.76, 0.60, 0.26, 0.85)
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, lx - 32, ly - 26, lx + 32, ly - 26, 4, 0.94, 0.74, 0.30, 0.96)
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, rx, ry, rx - 24, ry - 26, 1.5, 0.70, 0.36, 0.34, 0.85)
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, rx, ry, rx + 24, ry - 26, 1.5, 0.70, 0.36, 0.34, 0.85)
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, rx - 32, ry - 26, rx + 32, ry - 26, 4, 0.82, 0.32, 0.30, 0.96)

        self.panInLbl:SetText(L["累计收入"] .. "  " .. AC.FormatSignedMoney(totIn))
        self.panOutLbl:SetText(L["累计支出"] .. "  " .. AC.FormatSignedMoney(-totOut))
        self.netBadgeTxt:SetText(L["记录期净收支"] .. "  " .. AC.FormatSignedMoney(net))
        if net >= 0 then
            self.netBadgeTxt:SetTextColor(0.54, 0.96, 0.68)
            self.netBadge:SetBackdropColor(0.08, 0.16, 0.11, 0.94)
            self.netBadge:SetBackdropBorderColor(0.34, 0.84, 0.54, 0.82)
        else
            self.netBadgeTxt:SetTextColor(0.98, 0.64, 0.58)
            self.netBadge:SetBackdropColor(0.18, 0.08, 0.07, 0.94)
            self.netBadge:SetBackdropBorderColor(0.84, 0.38, 0.34, 0.82)
        end
        self.netBadge:SetWidth(math.max(180, math.min(460, math.ceil(self.netBadgeTxt:GetStringWidth() + 26))))
        RenderRanking(self.inRows, ga.categories or {}, "income", totIn)
        RenderRanking(self.outRows, ga.categories or {}, "expense", totOut)
        RenderBudget(charKey, level, ga, live)
        RenderCurve(ga.curve or {})
        self.hofIn:SetText(FormatEntry(L["最大入账"], ga.largestIn, "+"))
        self.hofOut:SetText(FormatEntry(L["最大支出"], ga.largestOut, "-"))
    end

    return v
end
