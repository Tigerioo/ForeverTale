-- ForeverTale: View 05 — Goblin Treasury Balance Scale & Mount Dream Fund Vault (地精宝库)

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local VV = AC.VisualViews
local CONTENT_W = VV.CONTENT_W
local CONTENT_H = VV.CONTENT_H
local ClearPool = VV.ClearPool
local FormatShortDate = VV.FormatShortDate

local function GetC()
    return AC.Charts
end

-- VIEW 05: 地精宝库「金库盈亏天平 & 坐骑梦想储蓄箱」(Spacious 854 x 600)
-- ============================================================================
function VV.BuildTreasuryVaultView(parent, ctx, legacyFallbackBuilder)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local subMode = "vault" -- "vault" | "classic"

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
        { lbl = "当前金库总资产", w = 324, goldBorder = true },
        { lbl = "生涯资产巅峰",   w = 253, goldBorder = false },
        { lbl = "战网家族合库",   w = 253, goldBorder = false },
    }
    local kx = 0
    for i, kd in ipairs(kpiDefs) do
        local kc = C.CreateCard(vaultHost, kd.w, 78, kd.goldBorder and C.COLORS.borderGold or C.COLORS.borderSubtle)
        kc:SetPoint("TOPLEFT", kx, 0)
        kc.lbl = kc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        kc.lbl:SetPoint("TOPLEFT", 14, -11)
        kc.lbl:SetText(L[kd.lbl])
        kc.lbl:SetTextColor(0.66, 0.60, 0.50)
        kc.right = kc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        kc.right:SetPoint("TOPRIGHT", -14, -11)
        kc.right:SetTextColor(0.46, 0.92, 0.64)
        kc.val = kc:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        kc.val:SetPoint("BOTTOMLEFT", 14, 15)
        kc.val:SetTextColor(0.99, 0.88, 0.56)
        v.vaultKpis[i] = kc
        kx = kx + kd.w + 12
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
    scHead:SetText(L["地精盈亏平衡天平 · 全程归因"])
    scHead:SetTextColor(0.95, 0.80, 0.46)

    local scLink = CreateFrame("Button", nil, scaleCard)
    scLink:SetSize(114, 20)
    scLink:SetPoint("TOPRIGHT", -14, -10)
    local scLinkTxt = scLink:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    scLinkTxt:SetPoint("RIGHT", 0, 0)
    scLinkTxt:SetText(L["查看明细流水 >"])
    scLinkTxt:SetTextColor(0.54, 0.88, 0.84)
    scLink:SetScript("OnClick", function()
        if AC.Drill then AC.Drill.Push("gold_ledger", {}, L["金币收支流水"]) end
    end)

    v.scaleCanvas = CreateFrame("Frame", nil, scaleCard)
    v.scaleCanvas:SetPoint("TOPLEFT", 14, -40)
    v.scaleCanvas:SetSize(482, 114)
    v.scaleLines = {}

    v.panInLbl = v.scaleCanvas:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.panInLbl:SetTextColor(0.99, 0.88, 0.56)
    v.panOutLbl = v.scaleCanvas:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.panOutLbl:SetTextColor(0.98, 0.56, 0.52)

    v.netBadge = CreateFrame("Frame", nil, v.scaleCanvas)
    v.netBadge:SetSize(220, 22)
    v.netBadge:SetPoint("BOTTOM", 0, 4)
    C.ApplyBox(v.netBadge, { 0.08, 0.16, 0.11, 0.94 }, { 0.34, 0.84, 0.54, 0.82 }, 1)
    v.netBadgeTxt = v.netBadge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.netBadgeTxt:SetPoint("CENTER", 0, 0)

    v.inRows, v.outRows = {}, {}
    for _, spec in ipairs({
        { x = 14,  title = "赚钱引擎", col = { 0.96, 0.82, 0.44 }, barCol = { 0.92, 0.72, 0.28 }, dst = v.inRows },
        { x = 260, title = "吞金黑洞", col = { 0.96, 0.56, 0.52 }, barCol = { 0.86, 0.36, 0.34 }, dst = v.outRows },
    }) do
        local box = CreateFrame("Frame", nil, scaleCard)
        box:SetSize(236, 138)
        box:SetPoint("BOTTOMLEFT", spec.x, 12)
        C.ApplyBox(box, { 0.055, 0.048, 0.042, 0.92 }, { 0.32, 0.26, 0.18, 0.65 }, 1)
        local hd = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        hd:SetPoint("TOPLEFT", 10, -8)
        hd:SetText(L[spec.title])
        hd:SetTextColor(spec.col[1], spec.col[2], spec.col[3])
        for r = 1, 3 do
            local nm = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nm:SetPoint("TOPLEFT", 10, -32 - (r - 1) * 34)
            nm:SetTextColor(0.82, 0.76, 0.66)
            local vl = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            vl:SetPoint("TOPRIGHT", -10, -32 - (r - 1) * 34)
            vl:SetTextColor(spec.col[1], spec.col[2], spec.col[3])
            local trk = box:CreateTexture(nil, "ARTWORK")
            trk:SetPoint("TOPLEFT", 10, -50 - (r - 1) * 34)
            trk:SetSize(216, 6)
            trk:SetColorTexture(0.16, 0.14, 0.11, 0.95)
            local fl = box:CreateTexture(nil, "OVERLAY")
            fl:SetPoint("LEFT", trk, "LEFT", 0, 0)
            fl:SetHeight(6)
            fl:SetColorTexture(spec.barCol[1], spec.barCol[2], spec.barCol[3], 0.95)
            spec.dst[r] = { nm = nm, vl = vl, fl = fl }
        end
    end

    -- Middle Right (332 x 326): Mount Dream Fund Chest
    local chestCard = C.CreateCard(vaultHost, 332, 326, C.COLORS.borderGold)
    chestCard:SetPoint("TOPLEFT", 522, -90)

    local chHead = chestCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    chHead:SetPoint("TOPLEFT", 14, -11)
    chHead:SetText(L["梦想基金宝箱"])
    chHead:SetTextColor(0.96, 0.82, 0.46)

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
    v.dreamTitle:SetTextColor(0.98, 0.86, 0.56)

    v.dreamSub = chestHero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.dreamSub:SetPoint("TOPLEFT", 64, -36)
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
    v.nextDream:SetTextColor(0.72, 0.66, 0.54)

    -- Bottom Split (544 + 298 x 172): 14-Day Gold Curve + Single-Trade Hall of Fame
    local curveCard = C.CreateCard(vaultHost, 544, 172, C.COLORS.borderSubtle)
    curveCard:SetPoint("TOPLEFT", 0, -428)
    local cvHead = curveCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    cvHead:SetPoint("TOPLEFT", 14, -11)
    cvHead:SetText(L["近期金库资产走势曲线"])
    cvHead:SetTextColor(0.95, 0.80, 0.46)
    v.curveCanvas = CreateFrame("Frame", nil, curveCard)
    v.curveCanvas:SetPoint("TOPLEFT", 14, -36)
    v.curveCanvas:SetSize(516, 122)
    v.curveLines = {}
    v.curveAreaCols = {}
    v.curveYLabels = {}
    for gi, frac in ipairs({ 0, 0.5, 1.0 }) do
        local gy = 14 + math.floor(frac * 94)
        local gl = v.curveCanvas:CreateTexture(nil, "BACKGROUND")
        gl:SetPoint("BOTTOMLEFT", v.curveCanvas, "BOTTOMLEFT", 46, gy)
        gl:SetSize(464, 1)
        gl:SetColorTexture(0.66, 0.54, 0.30, gi == 1 and 0.46 or 0.18)
        local yl = v.curveCanvas:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(yl, "Micro", "textMuted") end
        yl:SetPoint("RIGHT", gl, "LEFT", -4, 0)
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

    local hofCard = C.CreateCard(vaultHost, 298, 172, C.COLORS.borderSubtle)
    hofCard:SetPoint("TOPLEFT", 556, -428)
    local hofHead = hofCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hofHead:SetPoint("TOPLEFT", 14, -11)
    hofHead:SetText(L["单笔之最"])
    hofHead:SetTextColor(0.95, 0.80, 0.46)

    v.hofIn = hofCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.hofIn:SetPoint("TOPLEFT", 14, -48)
    v.hofIn:SetWidth(270)
    v.hofIn:SetJustifyH("LEFT")
    v.hofIn:SetSpacing(3)
    v.hofIn:SetTextColor(0.95, 0.84, 0.52)

    v.hofOut = hofCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.hofOut:SetPoint("TOPLEFT", 14, -104)
    v.hofOut:SetWidth(270)
    v.hofOut:SetJustifyH("LEFT")
    v.hofOut:SetSpacing(3)
    v.hofOut:SetTextColor(0.96, 0.58, 0.54)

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
        local db = select(1, AC.Analytics.GetCharacterDB(charKey))
        local ov = AC.Analytics.GetOverview(charKey) or {}
        local ga = AC.Analytics.GetGoldAnalytics and AC.Analytics.GetGoldAnalytics(charKey) or {}
        local deep = AC.DeepData and AC.DeepData.GetGoldLedgerDeep and AC.DeepData.GetGoldLedgerDeep(charKey) or {}

        local curCopper = ov.moneyCopper or (db and db.summary and db.summary.lastMoney) or 0
        local peakCopper = math.max(curCopper, (db and db.summary and db.summary.peakMoneyCopper) or 0)
        local wb = (AC.Analytics.GetWarbandGoldSummary and AC.Analytics.GetWarbandGoldSummary()) or nil
        local familyCopper = (wb and wb.totalCopper) or 0
        local charCount = (wb and wb.charCount) or 0

        local richM = AC.FormatRichMoney or AC.FormatMoney
        self.vaultKpis[1].val:SetText(richM(curCopper, false))
        self.vaultKpis[1].right:SetText(string.format(L["净收支 %s"], (deep.net or 0) >= 0 and ("+" .. richM(deep.net or 0, true)) or ("-" .. richM(math.abs(deep.net or 0), true))))
        self.vaultKpis[2].val:SetText(richM(peakCopper, false))
        self.vaultKpis[2].right:SetText(string.format("Lv.%d", ov.level or 1))
        self.vaultKpis[3].val:SetText(richM(familyCopper, false))
        self.vaultKpis[3].right:SetText(string.format(L["%d 名角色 · 明细"], charCount))

        -- Draw Dynamic Tilted Balance Scale inside roomy 482 x 114 canvas!
        local totIn = math.max(0, deep.totalIn or ga.totalIn or 0)
        local totOut = math.max(0, deep.totalOut or ga.totalOut or 0)
        local diffRatio = (totIn + totOut > 0) and ((totIn - totOut) / (totIn + totOut)) or 0
        local tilt = math.max(-14, math.min(14, diffRatio * 18))

        ClearPool(self.scaleLines)
        local li = 1
        local cx = 241
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, cx, 32, cx, 84, 3, 0.80, 0.62, 0.25, 0.95)
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, cx - 34, 32, cx + 34, 32, 4, 0.72, 0.54, 0.20, 0.95)
        local lx, ly = 96, 80 - tilt
        local rx, ry = 386, 80 + tilt
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, lx, ly, rx, ry, 3, 0.96, 0.80, 0.40, 0.98)
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, lx, ly, lx - 24, ly - 26, 1.5, 0.76, 0.60, 0.26, 0.85)
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, lx, ly, lx + 24, ly - 26, 1.5, 0.76, 0.60, 0.26, 0.85)
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, lx - 32, ly - 26, lx + 32, ly - 26, 4, 0.94, 0.74, 0.30, 0.96)
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, rx, ry, rx - 24, ry - 26, 1.5, 0.70, 0.36, 0.34, 0.85)
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, rx, ry, rx + 24, ry - 26, 1.5, 0.70, 0.36, 0.34, 0.85)
        li = VV.DrawSegment(self.scaleCanvas, self.scaleLines, li, rx - 32, ry - 26, rx + 32, ry - 26, 4, 0.82, 0.32, 0.30, 0.96)

        self.panInLbl:ClearAllPoints()
        self.panInLbl:SetPoint("BOTTOM", self.scaleCanvas, "BOTTOMLEFT", lx, ly + 5)
        self.panInLbl:SetText("+" .. AC.FormatMoney(totIn))
        self.panOutLbl:ClearAllPoints()
        self.panOutLbl:SetPoint("BOTTOM", self.scaleCanvas, "BOTTOMLEFT", rx, ry + 5)
        self.panOutLbl:SetText("-" .. AC.FormatMoney(totOut))

        local net = totIn - totOut
        local saveRate = totIn > 0 and math.floor((net / totIn) * 100 + 0.5) or 0
        self.netBadgeTxt:SetText(net >= 0
            and string.format(L["净盈余 +%s（储蓄率 %d%%）"], AC.FormatMoney(net), math.max(0, saveRate))
            or string.format(L["阶段净支出 -%s"], AC.FormatMoney(math.abs(net))))
        self.netBadgeTxt:SetTextColor(net >= 0 and 0.54 or 0.98, net >= 0 and 0.96 or 0.56, net >= 0 and 0.68 or 0.52)
        -- Auto-fit green/red pill width to text so it NEVER overflows its border!
        local bw = math.max(180, math.min(340, math.ceil((self.netBadgeTxt:GetStringWidth() or 180) + 26)))
        self.netBadge:SetWidth(bw)

        local inMap, outMap = {}, {}
        for _, gl in ipairs((db and db.goldLedger) or {}) do
            local d = gl.deltaCopper or 0
            local cat = gl.category or "other"
            if d > 0 then inMap[cat] = (inMap[cat] or 0) + d
            elseif d < 0 then outMap[cat] = (outMap[cat] or 0) + math.abs(d) end
        end
        local function top3(mp)
            local arr = {}
            for k, val in pairs(mp) do table.insert(arr, { k = k, v = val }) end
            table.sort(arr, function(a, b) return a.v > b.v end)
            return arr
        end
        local topIn, topOut = top3(inMap), top3(outMap)
        for i = 1, 3 do
            local rIn, rOut = self.inRows[i], self.outRows[i]
            local dIn, dOut = topIn[i], topOut[i]
            if dIn then
                rIn.nm:SetText(AC.Analytics.GetGoldCategoryLabel(dIn.k))
                rIn.vl:SetText("+" .. AC.FormatMoney(dIn.v))
                rIn.fl:SetWidth(math.max(4, math.floor(216 * (dIn.v / math.max(1, topIn[1].v)))))
            else
                rIn.nm:SetText("--"); rIn.vl:SetText(""); rIn.fl:SetWidth(2)
            end
            if dOut then
                rOut.nm:SetText(AC.Analytics.GetGoldCategoryLabel(dOut.k))
                rOut.vl:SetText("-" .. AC.FormatMoney(dOut.v))
                rOut.fl:SetWidth(math.max(4, math.floor(216 * (dOut.v / math.max(1, topOut[1].v)))))
            else
                rOut.nm:SetText("--"); rOut.vl:SetText(""); rOut.fl:SetWidth(2)
            end
        end

        local lv = ov.level or 1
        local targetG = (lv < 40 and curCopper < 100 * 10000) and 100 or 1000
        local targetCopper = targetG * 10000
        local pct = math.min(100, (curCopper / targetCopper) * 100)
        self.dreamTitle:SetText(targetG == 100 and L["40 级小马圆梦计划"] or L["60 级千金马圆梦计划"])
        self.dreamSub:SetText(string.format(L["目标：%d 金（骑术与战马）"], targetG))
        self.dreamPct:SetText(string.format(L["已攒 %s (%.0f%%)"], richM(curCopper, true), pct))
        self.dreamGap:SetText(curCopper >= targetCopper and L["已达标！"] or (L["还差 "] .. richM(targetCopper - curCopper, true)))
        self.dreamFill:SetWidth(math.max(4, math.floor(300 * pct / 100)))

        if curCopper >= targetCopper then
            self.dreamEta:SetText(L["恭喜！你的金库已经足够支付坐骑与骑术费用，随时可以出发圆梦！"])
        else
            local nowTs = AC.Now()
            local weekNet = 0
            for _, gl in ipairs((db and db.goldLedger) or {}) do
                local t = gl.recordedAt or gl.ts or 0
                if t >= (nowTs - 7 * 86400) then
                    weekNet = weekNet + (gl.deltaCopper or 0)
                end
            end
            local avgDaily = math.floor(math.max(0, weekNet) / 7)
            if avgDaily > 500 then
                local days = math.ceil((targetCopper - curCopper) / avgDaily)
                self.dreamEta:SetText(string.format(L["按近期日均净赚 %s，预计约 |cFFFAE09A%d 天|r 即可实现坐骑梦想！"], AC.FormatMoney(avgDaily), days))
            else
                self.dreamEta:SetText(L["持续记录拍卖行出货与任务赏金后，将自动为你推算圆梦倒计时。"])
            end
        end
        self.nextDream:SetText(targetG == 100
            and string.format(L["下一愿望：60 级千金马基金（%.1f%%）"], math.min(100, (curCopper / (1000 * 10000)) * 100))
            or L["可在「流水与目标」查看明细与愿望单"])

        ClearPool(self.curveLines)
        ClearPool(self.curveAreaCols)
        if self.curvePeakHalo then self.curvePeakHalo:Hide() end
        if self.curvePeakDot then self.curvePeakDot:Hide() end
        local raw = (db and db.goldLedger) or {}
        local pts = {}
        local nPts = math.min(18, #raw)
        if nPts >= 2 then
            local step = math.max(1, math.floor(#raw / nPts))
            local minB, maxB = nil, nil
            for i = 1, #raw, step do
                local b = raw[i].balanceCopper or 0
                table.insert(pts, b)
                if not minB or b < minB then minB = b end
                if not maxB or b > maxB then maxB = b end
            end
            local span = math.max(1, (maxB or 1) - (minB or 0))
            if self.curveYLabels then
                self.curveYLabels[1]:SetText(richM(minB or 0, true))
                self.curveYLabels[2]:SetText(richM(math.floor(((minB or 0) + (maxB or 0)) * 0.5), true))
                self.curveYLabels[3]:SetText(richM(maxB or 0, true))
            end
            local ci = 1
            local colIdx = 0
            local plotX0, plotW = 50, 456
            local lastX, lastY = plotX0, 14
            for i = 1, #pts - 1 do
                local x1 = plotX0 + (i - 1) * (plotW / math.max(1, #pts - 1))
                local y1 = 14 + ((pts[i] - minB) / span) * 94
                local x2 = plotX0 + i * (plotW / math.max(1, #pts - 1))
                local y2 = 14 + ((pts[i + 1] - minB) / span) * 94
                -- GPU Vertical Area-Gradient Column Fill under sparkline!
                colIdx = colIdx + 1
                local col = self.curveAreaCols[colIdx]
                if not col then
                    col = self.curveCanvas:CreateTexture(nil, "BACKGROUND", nil, 1)
                    self.curveAreaCols[colIdx] = col
                end
                local midH = math.max(2, ((y1 + y2) * 0.5) - 14)
                col:ClearAllPoints()
                col:SetPoint("BOTTOMLEFT", self.curveCanvas, "BOTTOMLEFT", x1, 14)
                col:SetSize(math.max(2, (x2 - x1) + 1), midH)
                if AC.Surface and AC.Surface.SetVerticalGradient then
                    AC.Surface.SetVerticalGradient(col, 0.97, 0.79, 0.30, 0.28, 0.97, 0.79, 0.30, 0.01)
                else
                    col:SetColorTexture(0.97, 0.79, 0.30, 0.14)
                end
                col:Show()
                ci = VV.DrawSegment(self.curveCanvas, self.curveLines, ci, x1, y1, x2, y2, 2.4, 0.98, 0.82, 0.36, 0.98)
                lastX, lastY = x2, y2
            end
            if self.curvePeakHalo and self.curvePeakDot then
                self.curvePeakHalo:ClearAllPoints()
                self.curvePeakHalo:SetPoint("CENTER", self.curveCanvas, "BOTTOMLEFT", lastX, lastY)
                self.curvePeakHalo:Show()
                self.curvePeakDot:ClearAllPoints()
                self.curvePeakDot:SetPoint("CENTER", self.curveCanvas, "BOTTOMLEFT", lastX, lastY)
                self.curvePeakDot:Show()
            end
        else
            if self.curveYLabels then
                self.curveYLabels[1]:SetText("0")
                self.curveYLabels[2]:SetText("")
                self.curveYLabels[3]:SetText("")
            end
            VV.DrawSegment(self.curveCanvas, self.curveLines, 1, 50, 52, 506, 52, 2, 0.45, 0.38, 0.25, 0.55)
        end

        local bIn = deep.topIn and deep.topIn[1]
        local bOut = deep.topOut and deep.topOut[1]
        local inSrc = bIn and ((bIn.category == "quest" and type(bIn.questTitle) == "string" and bIn.questTitle ~= "")
            and bIn.questTitle or AC.Analytics.GetGoldCategoryLabel(bIn.category)) or ""
        self.hofIn:SetText(bIn and string.format(L["最豪入账：+%s\n%s · Lv.%d"], AC.FormatMoney(bIn.deltaCopper), inSrc, bIn.level or 1) or L["最豪入账：暂无记录"])
        self.hofOut:SetText(bOut and string.format(L["最肉痛支出：-%s\n%s · Lv.%d"], AC.FormatMoney(math.abs(bOut.deltaCopper)), AC.Analytics.GetGoldCategoryLabel(bOut.category), bOut.level or 1) or L["最肉痛支出：暂无记录"])
    end

    return v
end
