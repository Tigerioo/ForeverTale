-- ForeverTale: View 06 — 6-Pillar 65-Point Heritage Monument & 30-Boss Trophy Wall (薪火传承)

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

-- ============================================================================
-- VIEW 06: 薪火传承「6 大支柱真实图标徽章墙 & 30 首领战利品墙」(Spacious 854 x 600)
-- ============================================================================
function VV.BuildHeritageStoneTabletView(parent, ctx, legacyFallbackBuilder)
    local C = GetC()
    local Atlas = AC.AtlasData
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local subMode = "tablet" -- "tablet" | "classic"
    local selectedPillarKey = nil -- nil => All 65 Real-Icon Medallion Grid; non-nil => Named Badge Cards for that Pillar!
    local selectedStoneId = nil

    local tabletHost = CreateFrame("Frame", nil, v)
    tabletHost:SetPoint("TOPLEFT", 0, 0)
    tabletHost:SetSize(CONTENT_W, CONTENT_H)

    local catalogHost = CreateFrame("Frame", nil, v)
    catalogHost:SetPoint("TOPLEFT", 0, 0)
    catalogHost:SetSize(CONTENT_W, CONTENT_H)
    catalogHost:Hide()
    if type(legacyFallbackBuilder) == "function" then
        v.legacyView = legacyFallbackBuilder(catalogHost)
        if v.legacyView and v.legacyView.tabletBackBtn then
            v.legacyView.tabletBackBtn:SetScript("OnClick", function()
                subMode = "tablet"
                selectedPillarKey = nil
                v:Refresh()
            end)
        end
    end

    -- Top 6 Master Heritage Pillars (exact 65-point rollup! 135 x 68 each across 854px)
    v.pillarCards = {}
    for i = 1, 6 do
        local pc = CreateFrame("Button", nil, tabletHost, BackdropTemplateMixin and "BackdropTemplate" or nil)
        pc:SetSize(135, 68)
        pc:SetPoint("TOPLEFT", (i - 1) * 143.8, 0)
        C.ApplyBox(pc, { 0.095, 0.082, 0.068, 0.94 }, { 0.36, 0.30, 0.21, 0.78 }, 1)

        pc.name = pc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pc.name:SetPoint("TOP", 0, -9)
        pc.name:SetWidth(124)
        pc.name:SetJustifyH("CENTER")
        pc.name:SetWordWrap(false)
        pc.name:SetTextColor(0.86, 0.80, 0.66)

        pc.val = pc:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        pc.val:SetPoint("CENTER", 0, -2)
        pc.val:SetTextColor(0.96, 0.82, 0.46)

        pc.trk = pc:CreateTexture(nil, "ARTWORK")
        pc.trk:SetPoint("BOTTOMLEFT", 10, 9)
        pc.trk:SetSize(115, 5)
        pc.trk:SetColorTexture(0.18, 0.15, 0.12, 0.95)
        pc.fl = pc:CreateTexture(nil, "OVERLAY")
        pc.fl:SetPoint("LEFT", pc.trk, "LEFT", 0, 0)
        pc.fl:SetHeight(5)
        pc.fl:SetColorTexture(0.94, 0.76, 0.30, 0.95)

        v.pillarCards[i] = pc
    end

    -- Main Left (524 x 520): Real-Icon 65 Medallion Matrix OR Named Pillar Badge Cards
    local stoneCard = C.CreateCard(tabletHost, 524, 520, C.COLORS.borderGold)
    stoneCard:SetPoint("TOPLEFT", 0, -80)
    C.ApplyBox(stoneCard, { 0.082, 0.072, 0.062, 0.97 }, C.COLORS.borderGold, 1)

    v.stoneTitle = stoneCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.stoneTitle:SetPoint("TOPLEFT", 14, -12)
    v.stoneTitle:SetWidth(350)
    v.stoneTitle:SetJustifyH("LEFT")
    v.stoneTitle:SetWordWrap(false)
    v.stoneTitle:SetTextColor(0.96, 0.82, 0.46)

    v.openCatalogBtn = C.CreatePillButton(stoneCard, L["目录搜索 >"], 86, 22, function()
        subMode = "classic"
        v:Refresh()
    end, true)
    v.openCatalogBtn:SetPoint("TOPRIGHT", -12, -9)

    v.openGuideBtn = C.CreatePillButton(stoneCard, L["★ 推荐攻略"], 86, 22, function()
        if AC.Drill then AC.Drill.Push("adventure_guide", { tab = "heritage" }, L["冒险指引中心"]) end
    end)
    v.openGuideBtn:SetPoint("RIGHT", v.openCatalogBtn, "LEFT", -6, 0)

    v.resetPillarBtn = C.CreatePillButton(stoneCard, L["< 全部 65 徽章"], 108, 22, function()
        selectedPillarKey = nil
        v:Refresh()
    end)
    v.resetPillarBtn:SetPoint("RIGHT", v.openGuideBtn, "LEFT", -6, 0)
    v.resetPillarBtn:Hide()

    v.sHint = stoneCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.sHint:SetPoint("RIGHT", v.openGuideBtn, "LEFT", -8, 0)
    v.sHint:SetText(L["点上方支柱展开"])
    v.sHint:SetTextColor(0.54, 0.88, 0.84)

    -- Mode A: 65 Real Blizzard Achievement Icon Medallions (13 cols x 5 rows = 65!)
    local matrixBox = CreateFrame("Frame", nil, stoneCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    matrixBox:SetPoint("TOPLEFT", 12, -38)
    matrixBox:SetSize(500, 392)
    C.ApplyBox(matrixBox, { 0.042, 0.038, 0.035, 0.96 }, { 0.42, 0.34, 0.22, 0.65 }, 1)

    v.stonePool = {}
    for idx = 1, 65 do
        local col = (idx - 1) % 13
        local row = math.floor((idx - 1) / 13)
        local st = CreateFrame("Button", nil, matrixBox)
        st:SetSize(33, 33)
        st:SetPoint("TOPLEFT", 13 + col * 36.8, -22 - row * 74)

        st.halo = st:CreateTexture(nil, "BACKGROUND")
        st.halo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
        st.halo:SetSize(48, 48)
        st.halo:SetPoint("CENTER", 0, 0)

        st.disc = st:CreateTexture(nil, "ARTWORK")
        st.disc:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")
        st.disc:SetAllPoints(st)

        st.ico = st:CreateTexture(nil, "OVERLAY")
        st.ico:SetSize(20, 20)
        st.ico:SetPoint("CENTER", 0, 0)
        st.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        st.pctLbl = st:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        st.pctLbl:SetPoint("TOP", st, "BOTTOM", 0, -2)
        st.pctLbl:SetWidth(36)
        st.pctLbl:SetJustifyH("CENTER")
        st.pctLbl:SetWordWrap(false)

        v.stonePool[idx] = st
    end

    -- Mode B: Spacious Named Badge Cards when a Pillar is selected (2-column scrollable gallery!)
    local pillarScroll = C.CreateScrollArea(stoneCard, 500, 392)
    pillarScroll:SetPoint("TOPLEFT", 12, -38)
    pillarScroll:Hide()
    v.pillarBadgePool = {}

    v.legendTxt = stoneCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.legendTxt:SetPoint("TOPLEFT", 14, -440)
    v.legendTxt:SetWidth(496)
    v.legendTxt:SetJustifyH("LEFT")
    v.legendTxt:SetTextColor(0.78, 0.72, 0.60)

    local sepNote = CreateFrame("Button", nil, stoneCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    sepNote:SetPoint("BOTTOMLEFT", 12, 12)
    sepNote:SetSize(500, 36)
    C.ApplyBox(sepNote, { 0.09, 0.08, 0.065, 0.92 }, { 0.44, 0.36, 0.22, 0.68 }, 1)
    v.sepNoteTxt = sepNote:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.sepNoteTxt:SetPoint("LEFT", 12, 0)
    v.sepNoteTxt:SetWidth(476)
    v.sepNoteTxt:SetJustifyH("LEFT")
    v.sepNoteTxt:SetWordWrap(false)
    sepNote:SetScript("OnClick", function()
        if AC.OpenTab then AC.OpenTab("journey", "atlas") end
    end)

    -- Right Top (318 x 260): Selected Heritage Medallion Dossier
    local plaque = C.CreateCard(tabletHost, 318, 260, { 0.30, 0.76, 0.72, 0.85 })
    plaque:SetPoint("TOPLEFT", 536, -80)

    v.plqDisc = plaque:CreateTexture(nil, "ARTWORK")
    v.plqDisc:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")
    v.plqDisc:SetSize(44, 44)
    v.plqDisc:SetPoint("TOPLEFT", 12, -12)

    v.plqIco = plaque:CreateTexture(nil, "OVERLAY")
    v.plqIco:SetSize(24, 24)
    v.plqIco:SetPoint("CENTER", v.plqDisc, "CENTER", 0, 0)
    v.plqIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    v.plqName = plaque:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.plqName:SetPoint("TOPLEFT", 64, -12)
    v.plqName:SetWidth(242)
    v.plqName:SetJustifyH("LEFT")
    v.plqName:SetWordWrap(false)
    v.plqName:SetTextColor(0.56, 0.94, 0.90)

    v.plqSub = plaque:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.plqSub:SetPoint("TOPLEFT", 64, -34)
    v.plqSub:SetWidth(242)
    v.plqSub:SetJustifyH("LEFT")
    v.plqSub:SetWordWrap(false)
    v.plqSub:SetTextColor(0.68, 0.62, 0.52)

    v.plqCrit = plaque:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.plqCrit:SetPoint("TOPLEFT", 14, -66)
    v.plqCrit:SetWidth(290)
    v.plqCrit:SetJustifyH("LEFT")
    v.plqCrit:SetSpacing(4)
    v.plqCrit:SetTextColor(0.86, 0.80, 0.68)

    v.plqPinBtn = C.CreatePillButton(plaque, L["★ 钉选此传承目标至旅伴 HUD"], 290, 28, function()
        if v._selectedStone and v._selectedStone.id and AC.PinChallenge then
            AC.PinChallenge(v._selectedStone.id)
            AC.Print(string.format(L["已将「%s」钉选至旅伴 HUD"], v._selectedStone.name or ""))
        end
    end, true)
    v.plqPinBtn:SetPoint("BOTTOMLEFT", 14, 12)
    v.plqPinBtn:SetWidth(290)

    -- Right Bottom (318 x 248): Classic 30-Boss Trophy Medallion Wall (5 x 2)
    local bossCard = C.CreateCard(tabletHost, 318, 248, C.COLORS.borderSubtle)
    bossCard:SetPoint("TOPLEFT", 536, -352)

    local bHead = bossCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    bHead:SetPoint("TOPLEFT", 12, -10)
    bHead:SetText(L["经典首领战利品墙"])
    bHead:SetTextColor(0.95, 0.80, 0.46)

    v.bossCount = bossCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.bossCount:SetPoint("TOPRIGHT", -12, -11)
    v.bossCount:SetTextColor(0.56, 0.88, 0.84)

    v.bossMedals = {}
    for i = 1, 10 do
        local col = (i - 1) % 5
        local row = math.floor((i - 1) / 5)
        local bm = CreateFrame("Button", nil, bossCard)
        bm:SetSize(56, 76)
        bm:SetPoint("TOPLEFT", 14 + col * 59, -38 - row * 84)

        bm.wax = bm:CreateTexture(nil, "ARTWORK")
        bm.wax:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")
        bm.wax:SetSize(44, 44)
        bm.wax:SetPoint("TOP", 0, 0)

        bm.ico = bm:CreateTexture(nil, "OVERLAY")
        bm.ico:SetSize(22, 22)
        bm.ico:SetPoint("CENTER", bm.wax, "CENTER", 0, 0)
        bm.ico:SetTexture("Interface\\Icons\\INV_Misc_Head_Dragon_01")
        bm.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        bm.cnt = bm:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bm.cnt:SetPoint("TOPRIGHT", bm.wax, "TOPRIGHT", 4, 2)
        bm.cnt:SetTextColor(1.0, 0.88, 0.46)

        bm.nm = bm:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bm.nm:SetPoint("BOTTOM", 0, 4)
        bm.nm:SetWidth(56)
        bm.nm:SetJustifyH("CENTER")
        bm.nm:SetWordWrap(false)

        v.bossMedals[i] = bm
    end

    local bFoot = bossCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bFoot:SetPoint("BOTTOM", 0, 8)
    bFoot:SetText(L["点击首领徽章查看首杀记录与共战同袍"])
    bFoot:SetTextColor(0.56, 0.50, 0.42)

    local function ShowPlaque(ch)
        v._selectedStone = ch
        if not ch then
            v.plqName:SetText(L["点击左侧传承徽章"])
            v.plqSub:SetText(L["查看详细达成条件并一键钉选 HUD"])
            v.plqCrit:SetText("")
            v.plqIco:SetTexture("Interface\\Icons\\Achievement_General")
            v.plqPinBtn:Hide()
            return
        end
        v.plqName:SetText(ch.name or "")
        local pLabel = ch.masterPillar and L[ch.masterPillar] or (ch.catName or L["传承"])
        v.plqSub:SetText(string.format("%s · %s · %d%% (%d/%d)", pLabel, ch.catName or "", ch.pct or 0, ch.cur or 0, ch.max or 1))
        v.plqIco:SetTexture(ch.icon or "Interface\\Icons\\Achievement_General")
        if ch.completed then
            v.plqDisc:SetVertexColor(0.96, 0.80, 0.34, 1)
            v.plqName:SetTextColor(0.98, 0.86, 0.52)
        elseif (ch.pct or 0) >= 50 then
            v.plqDisc:SetVertexColor(0.26, 0.82, 0.78, 1)
            v.plqName:SetTextColor(0.56, 0.94, 0.90)
        else
            v.plqDisc:SetVertexColor(0.45, 0.38, 0.28, 0.92)
            v.plqName:SetTextColor(0.90, 0.84, 0.70)
        end

        local lines = {}
        if ch.desc and ch.desc ~= "" then
            table.insert(lines, "|cFFB8AA92" .. ch.desc .. "|r")
        end
        if ch.id and type(GetAchievementNumCriteria) == "function" and type(GetAchievementCriteriaInfo) == "function" then
            local num = AC.SafeNumber(AC.SafeCall(GetAchievementNumCriteria, ch.id), 0)
            for ci = 1, math.min(5, num) do
                local cName, _, completed = AC.SafeCall(GetAchievementCriteriaInfo, ch.id, ci)
                if type(cName) == "string" and cName ~= "" then
                    table.insert(lines, completed and ("|cFF78EBAA+ " .. cName .. "|r") or ("|cFFD4C6AA◎ " .. cName .. "|r"))
                end
            end
        end
        if #lines == 0 then
            table.insert(lines, L["达成对应挑战条件后自动点亮此传承石"])
        end
        v.plqCrit:SetText(table.concat(lines, "\n"))
        v.plqPinBtn:SetShown(ch.id ~= nil and not ch.completed)
    end

    function v:SetSubMode(mode, skipRefresh)
        if mode == "catalog" then mode = "classic" end
        if mode ~= "tablet" and mode ~= "classic" then mode = "tablet" end
        subMode = mode
        if subMode == "tablet" then selectedPillarKey = nil end
        if not skipRefresh then self:Refresh() end
    end

    function v:Refresh()
        tabletHost:SetShown(subMode == "tablet")
        catalogHost:SetShown(subMode == "classic")

        if subMode == "classic" then
            if self.legacyView and self.legacyView.Refresh then self.legacyView:Refresh() end
            return
        end

        local charKey = ctx.getCharKey()
        local hp = (AC.DeepData and AC.DeepData.GetHeritagePillars and AC.DeepData.GetHeritagePillars()) or { pillars = {}, summary = {} }
        local pillars = hp.pillars or {}
        local legSum = hp.summary or {}

        -- 1. Top 6 Master Pillars (exact 65-point rollup!)
        local activePillarObj = nil
        for i = 1, 6 do
            local pc = self.pillarCards[i]
            local pl = pillars[i]
            if pl then
                pc.name:SetText(pl.name or "")
                pc.val:SetText(string.format("%d |cFF786E5C/ %d|r", pl.completed or 0, pl.total or 0))
                pc.fl:SetWidth(math.max(2, math.floor(115 * (pl.pct or 0) / 100)))
                local isSel = (selectedPillarKey == pl.key)
                if isSel then activePillarObj = pl end
                pc:SetBackdropBorderColor(isSel and 0.98 or 0.36, isSel and 0.82 or 0.30, isSel and 0.36 or 0.21, isSel and 1.0 or 0.78)
                pc:SetBackdropColor(isSel and 0.16 or 0.095, isSel and 0.13 or 0.082, isSel and 0.075 or 0.068, 0.96)
                local pKey = pl.key
                pc:SetScript("OnClick", function()
                    selectedPillarKey = (selectedPillarKey == pKey) and nil or pKey
                    v:Refresh()
                end)
                pc:Show()
            else
                pc:Hide()
            end
        end

        -- Flatten all 65 stones
        local allStones = {}
        local nLit, nSprint, nWip, nDark = 0, 0, 0, 0
        for _, pl in ipairs(pillars) do
            for _, ch in ipairs(pl.items or {}) do
                table.insert(allStones, ch)
                if ch.completed then nLit = nLit + 1
                elseif (ch.pct or 0) >= 50 then nSprint = nSprint + 1
                elseif (ch.pct or 0) > 0 then nWip = nWip + 1
                else nDark = nDark + 1 end
            end
        end

        local displayList = activePillarObj and (activePillarObj.items or {}) or allStones
        local selStone = nil
        for _, ch in ipairs(displayList) do
            if ch.id == selectedStoneId then selStone = ch; break end
        end
        if not selStone then
            for _, ch in ipairs(displayList) do if (not ch.completed) and (ch.pct or 0) >= 50 then selStone = ch; break end end
            selStone = selStone or displayList[1]
            selectedStoneId = selStone and selStone.id or nil
        end

        local lpTotal = (legSum.legacyPointsTotal or 0) > 0 and legSum.legacyPointsTotal or #allStones
        local lpDone = legSum.legacyPointsCompleted or nLit

        self.legendTxt:SetText(string.format(L["|cFFF5CA62★ 已点亮 %d|r   |cFF4EE3D4◎ 冲刺≥50%% %d|r   |cFFB89452· 进行中 %d|r   |cFF686054· 未启封 %d|r"],
            nLit, nSprint, nWip, nDark))
        self.sepNoteTxt:SetText(string.format(L["独立探索进度：|cFF7EECE043 区域探索 (%d / %d 图)|r · 不计入 65 点   |cFFF5D384去地图册 >|r"],
            legSum.zoneExploreCompleted or 0, legSum.zoneExploreTotal or 43))

        if activePillarObj then
            -- Mode B: Spacious Named Badge Cards for selected Pillar!
            self.stoneTitle:SetText(string.format(L["%s · %d / %d 项传承徽章"], activePillarObj.name, activePillarObj.completed or 0, activePillarObj.total or 0))
            self.resetPillarBtn:Show()
            self.sHint:Hide()
            matrixBox:Hide()
            pillarScroll:Show()

            ClearPool(self.pillarBadgePool)
            local items = activePillarObj.items or {}
            local rows = math.ceil(#items / 2)
            for idx, ch in ipairs(items) do
                local col = (idx - 1) % 2
                local row = math.floor((idx - 1) / 2)
                local card = self.pillarBadgePool[idx]
                if not card then
                    card = CreateFrame("Button", nil, pillarScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    card:SetSize(236, 56)
                    card.wax = card:CreateTexture(nil, "ARTWORK")
                    card.wax:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                    card.wax:SetSize(38, 38)
                    card.wax:SetPoint("LEFT", 8, 0)
                    card.ico = card:CreateTexture(nil, "OVERLAY")
                    card.ico:SetSize(22, 22)
                    card.ico:SetPoint("CENTER", card.wax, "CENTER", 0, 0)
                    card.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    card.nm = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.nm:SetPoint("TOPLEFT", 52, -8)
                    card.nm:SetWidth(174)
                    card.nm:SetJustifyH("LEFT")
                    card.nm:SetWordWrap(false)
                    card.sub = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.sub:SetPoint("TOPLEFT", 52, -24)
                    card.sub:SetWidth(174)
                    card.sub:SetJustifyH("LEFT")
                    card.sub:SetWordWrap(false)
                    card.trk = card:CreateTexture(nil, "ARTWORK")
                    card.trk:SetPoint("BOTTOMLEFT", 52, 8)
                    card.trk:SetSize(174, 5)
                    card.trk:SetColorTexture(0.16, 0.14, 0.11, 0.95)
                    card.fl = card:CreateTexture(nil, "OVERLAY")
                    card.fl:SetPoint("LEFT", card.trk, "LEFT", 0, 0)
                    card.fl:SetHeight(5)
                    self.pillarBadgePool[idx] = card
                end
                card:ClearAllPoints()
                card:SetPoint("TOPLEFT", col * 246, -row * 62)

                local isSel = (selStone and ch.id == selStone.id)
                local done = ch.completed == true
                local sprint = (not done) and (ch.pct or 0) >= 50
                C.ApplyBox(card, isSel and { 0.14, 0.12, 0.08, 0.96 } or { 0.075, 0.068, 0.058, 0.92 },
                    isSel and { 0.98, 0.82, 0.36, 1 } or (done and { 0.84, 0.66, 0.26, 0.85 } or (sprint and { 0.28, 0.78, 0.74, 0.85 } or { 0.30, 0.26, 0.20, 0.65 })), 1)

                card.ico:SetTexture(ch.icon or "Interface\\Icons\\Achievement_General")
                if type(card.ico.SetDesaturated) == "function" then card.ico:SetDesaturated((not done) and (ch.pct or 0) == 0) end
                card.ico:SetAlpha((done or (ch.pct or 0) > 0) and 1.0 or 0.42)
                card.wax:SetVertexColor(done and 0.96 or (sprint and 0.24 or 0.26), done and 0.78 or (sprint and 0.76 or 0.22), done and 0.30 or (sprint and 0.72 or 0.18), 0.96)
                card.nm:SetText((done and "|cFFF6D47D★ |r" or "") .. (ch.name or ""))
                card.nm:SetTextColor(done and 0.99 or (sprint and 0.62 or 0.88), done and 0.90 or (sprint and 0.96 or 0.82), done and 0.62 or (sprint and 0.92 or 0.70))
                card.sub:SetText(string.format("%s · %d/%d (%d%%)", ch.catName or "", ch.cur or 0, ch.max or 1, ch.pct or 0))
                card.sub:SetTextColor(0.64, 0.58, 0.49)
                card.fl:SetWidth(math.max(2, math.floor(174 * math.min(100, ch.pct or 0) / 100)))
                card.fl:SetColorTexture(done and 0.95 or (sprint and 0.30 or 0.66), done and 0.78 or (sprint and 0.88 or 0.54), done and 0.32 or (sprint and 0.84 or 0.28), 0.96)

                local chRef = ch
                card:SetScript("OnClick", function()
                    selectedStoneId = chRef.id
                    v:Refresh()
                end)
                card:Show()
            end
            pillarScroll:SetContentHeight(math.max(10, rows * 62 + 8))
        else
            -- Mode A: 65 Real Blizzard Achievement Icon Medallions!
            self.stoneTitle:SetText(string.format(L["无限服 · %d 枚真实图标传承徽章（%d / %d）"], lpTotal, lpDone, lpTotal))
            self.resetPillarBtn:Hide()
            self.sHint:Show()
            pillarScroll:Hide()
            matrixBox:Show()

            for idx = 1, 65 do
                local st = self.stonePool[idx]
                local ch = allStones[idx]
                if ch then
                    local isSel = (selStone and ch.id == selStone.id)
                    local done = ch.completed == true
                    local sprint = (not done) and (ch.pct or 0) >= 50
                    local started = (not done) and (ch.pct or 0) > 0

                    st.ico:SetTexture(ch.icon or "Interface\\Icons\\Achievement_General")
                    st.ico:Show()
                    if type(st.ico.SetDesaturated) == "function" then
                        st.ico:SetDesaturated(not (done or sprint or started))
                    end
                    st.ico:SetAlpha(done and 1.0 or (sprint and 0.96 or (started and 0.80 or 0.34)))

                    if done then
                        st.halo:SetVertexColor(0.98, 0.82, 0.36, isSel and 0.90 or 0.58)
                        st.halo:Show()
                        st.disc:SetVertexColor(0.96, 0.78, 0.30, 1.0)
                        st.pctLbl:SetText("★")
                        st.pctLbl:SetTextColor(0.98, 0.84, 0.42)
                    elseif sprint then
                        st.halo:SetVertexColor(0.28, 0.92, 0.86, isSel and 0.92 or 0.56)
                        st.halo:Show()
                        st.disc:SetVertexColor(0.22, 0.74, 0.70, 1.0)
                        st.pctLbl:SetText(tostring(ch.pct or 0) .. "%")
                        st.pctLbl:SetTextColor(0.54, 0.96, 0.90)
                    elseif started then
                        st.halo:Hide()
                        st.disc:SetVertexColor(0.54, 0.42, 0.24, 0.94)
                        st.pctLbl:SetText(tostring(ch.pct or 0) .. "%")
                        st.pctLbl:SetTextColor(0.76, 0.66, 0.46)
                    else
                        st.halo:Hide()
                        st.disc:SetVertexColor(0.20, 0.18, 0.15, 0.86)
                        st.pctLbl:SetText("")
                    end
                    if isSel then
                        st.halo:SetSize(52, 52)
                        st.halo:Show()
                    else
                        st.halo:SetSize(44, 44)
                    end

                    local chRef = ch
                    st:SetScript("OnClick", function()
                        selectedStoneId = chRef.id
                        v:Refresh()
                    end)
                    st:SetScript("OnEnter", function(s)
                        if GameTooltip then
                            GameTooltip:SetOwner(s, "ANCHOR_TOP")
                            GameTooltip:SetText(chRef.name or "", 0.98, 0.84, 0.46)
                            local pNm = chRef.masterPillar and L[chRef.masterPillar] or ""
                            GameTooltip:AddLine(string.format("%s · %s · %d%% (%d/%d)", pNm, chRef.catName or "", chRef.pct or 0, chRef.cur or 0, chRef.max or 1), 0.54, 0.92, 0.86)
                            if chRef.desc and chRef.desc ~= "" then
                                GameTooltip:AddLine(chRef.desc, 0.84, 0.80, 0.72, true)
                            end
                            GameTooltip:Show()
                        end
                    end)
                    st:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
                    st:Show()
                else
                    st.halo:Hide()
                    st.ico:Hide()
                    st.pctLbl:SetText("")
                    st.disc:SetVertexColor(0.12, 0.11, 0.10, 0.45)
                    st:SetScript("OnClick", nil)
                    st:SetScript("OnEnter", nil)
                    st:Show()
                end
            end
        end

        ShowPlaque(selStone)

        -- 3. Classic 30-Boss Trophy Wall Preview
        local ins = (AC.Profile and AC.Profile.GetCareerInsights) and AC.Profile.GetCareerInsights(charKey, "daily") or {}
        local bosses = {}
        local slainCnt = 0
        for _, b in ipairs(ins.bosses or {}) do
            table.insert(bosses, b)
            if (b.kills or 0) > 0 then slainCnt = slainCnt + 1 end
        end
        table.sort(bosses, function(a, b)
            local ak, bk = a.kills or 0, b.kills or 0
            if (ak > 0) ~= (bk > 0) then return ak > 0 end
            if ak ~= bk then return ak > bk end
            return (a.boss or "") < (b.boss or "")
        end)
        self.bossCount:SetText(string.format(L["已征服 %d / %d >"], slainCnt, math.max(30, #bosses)))

        for i = 1, 10 do
            local bm = self.bossMedals[i]
            local b = bosses[i]
            if b then
                local slain = (b.kills or 0) > 0
                local bName = b.boss or b.bossName or ""
                bm.nm:SetText(bName)
                if slain then
                    bm.wax:SetVertexColor(0.84, 0.30, 0.26, 0.98)
                    if type(bm.ico.SetDesaturated) == "function" then bm.ico:SetDesaturated(false) end
                    bm.ico:SetAlpha(1.0)
                    bm.cnt:SetText("x" .. tostring(b.kills))
                    bm.cnt:Show()
                    bm.nm:SetTextColor(0.98, 0.88, 0.64)
                else
                    bm.wax:SetVertexColor(0.18, 0.16, 0.14, 0.85)
                    if type(bm.ico.SetDesaturated) == "function" then bm.ico:SetDesaturated(true) end
                    bm.ico:SetAlpha(0.32)
                    bm.cnt:Hide()
                    bm.nm:SetTextColor(0.50, 0.46, 0.40)
                end
                local bRef = b
                bm:SetScript("OnClick", function()
                    if AC.Drill then AC.Drill.Push("boss_dossier", { bossName = bRef.boss or bRef.bossName }, bRef.boss or bRef.bossName) end
                end)
                bm:SetScript("OnEnter", function(s)
                    if GameTooltip then
                        GameTooltip:SetOwner(s, "ANCHOR_TOP")
                        GameTooltip:SetText(bName, 0.98, 0.84, 0.46)
                        GameTooltip:AddLine(string.format("%s · %s", bRef.dungeon or "", slain and string.format(L["已击杀 %d 次"], bRef.kills) or L["尚未征服"]), 0.84, 0.80, 0.72)
                        GameTooltip:AddLine(L["点击查看首领档案与共战同袍"], 0.50, 0.90, 0.86)
                        GameTooltip:Show()
                    end
                end)
                bm:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
                bm:Show()
            else
                bm:Hide()
            end
        end
    end

    return v
end

-- ============================================================================
