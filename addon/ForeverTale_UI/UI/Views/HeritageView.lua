-- ForeverTale: View 06 — Categorized Heritage Achievement Codex (无限传承)
-- Replaces unlabeled monochrome dot-matrix with a 7-tab categorized, searchable named-card codex
-- and a full-height live criteria + strategy dossier panel (854 x 600).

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

-- ============================================================================
-- VIEW 06: 无限传承「分类成就图鉴 & 达成攻略档案」(Spacious 854 x 600)
-- ============================================================================
function VV.BuildHeritageStoneTabletView(parent, ctx, legacyFallbackBuilder)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local subMode = "tablet"       -- "tablet" | "classic"
    local selectedPillarKey = "all" -- "all" | pillar.key
    local statusFilter = "all"     -- "all" | "active" | "done" | "locked"
    local searchQuery = ""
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
                selectedPillarKey = "all"
                v:Refresh()
            end)
        end
    end

    -- ========================================================================
    -- 1. Top 7-Tab Category Strip ("全部传承" + 6 Master Pillars across 854px)
    --    7 x 116px + 6 x 7px = 854px exact!
    -- ========================================================================
    v.pillarCards = {}
    for i = 1, 7 do
        local pc = CreateFrame("Button", nil, tabletHost, BackdropTemplateMixin and "BackdropTemplate" or nil)
        pc:SetSize(116, 64)
        pc:SetPoint("TOPLEFT", (i - 1) * 123, 0)
        C.ApplyBox(pc, { 0.088, 0.076, 0.064, 0.95 }, { 0.34, 0.28, 0.20, 0.76 }, 1)

        pc.topAccent = pc:CreateTexture(nil, "OVERLAY")
        pc.topAccent:SetPoint("TOPLEFT", 1, -1)
        pc.topAccent:SetPoint("TOPRIGHT", -1, -1)
        pc.topAccent:SetHeight(2)
        pc.topAccent:SetColorTexture(0.96, 0.80, 0.36, 0.96)
        pc.topAccent:Hide()

        pc.name = pc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pc.name:SetPoint("TOP", 0, -9)
        pc.name:SetWidth(108)
        pc.name:SetJustifyH("CENTER")
        pc.name:SetWordWrap(false)
        pc.name:SetTextColor(0.86, 0.80, 0.66)

        pc.val = pc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        pc.val:SetPoint("CENTER", 0, -1)
        pc.val:SetTextColor(0.96, 0.82, 0.46)

        pc.trk = pc:CreateTexture(nil, "ARTWORK")
        pc.trk:SetPoint("BOTTOMLEFT", 8, 8)
        pc.trk:SetSize(100, 4)
        pc.trk:SetColorTexture(0.16, 0.14, 0.11, 0.95)
        pc.fl = pc:CreateTexture(nil, "OVERLAY")
        pc.fl:SetPoint("LEFT", pc.trk, "LEFT", 0, 0)
        pc.fl:SetHeight(4)
        pc.fl:SetColorTexture(0.94, 0.76, 0.30, 0.95)

        pc:SetScript("OnEnter", function(s)
            if not s._active then
                s:SetBackdropBorderColor(0.68, 0.56, 0.30, 0.90)
                s:SetBackdropColor(0.125, 0.106, 0.082, 0.96)
            end
        end)
        pc:SetScript("OnLeave", function(s)
            if not s._active then
                s:SetBackdropBorderColor(0.34, 0.28, 0.20, 0.76)
                s:SetBackdropColor(0.088, 0.076, 0.064, 0.95)
            end
        end)

        v.pillarCards[i] = pc
    end

    -- ========================================================================
    -- 2. Main Left (524 x 524): Categorized Named Achievement Codex
    -- ========================================================================
    local codexCard = C.CreateCard(tabletHost, 524, 524, C.COLORS.borderGold)
    codexCard:SetPoint("TOPLEFT", 0, -76)
    C.ApplyBox(codexCard, { 0.078, 0.068, 0.058, 0.97 }, C.COLORS.borderGold, 1)

    -- Clean Single-Row Toolbar: 4 Status Filters (left) + Search Box + Guide Pill (right)
    local statusDefs = {
        { key = "all",    label = L["全部"],   w = 48 },
        { key = "active", label = L["进行中"], w = 56 },
        { key = "done",   label = L["已完成"], w = 56 },
        { key = "locked", label = L["未开始"], w = 56 },
    }
    v.statusBtns = {}
    local sx = 12
    for _, sd in ipairs(statusDefs) do
        local b = C.CreatePillButton(codexCard, sd.label, sd.w, 22, function()
            statusFilter = sd.key
            if v.codexScroll and v.codexScroll.ResetScroll then v.codexScroll:ResetScroll() end
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", sx, -10)
        v.statusBtns[sd.key] = b
        sx = sx + sd.w + 5
    end

    v.openGuideBtn = C.CreatePillButton(codexCard, L["攻略"], 50, 22, function()
        if AC.Drill then AC.Drill.Push("adventure_guide", { tab = "heritage" }, L["冒险指引中心"]) end
    end, true)
    v.openGuideBtn:SetPoint("TOPRIGHT", -12, -10)

    local searchBox = CreateFrame("EditBox", nil, codexCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    searchBox:SetSize(188, 22)
    searchBox:SetPoint("RIGHT", v.openGuideBtn, "LEFT", -6, 0)
    searchBox:SetAutoFocus(false)
    searchBox:SetFontObject(GameFontHighlightSmall)
    searchBox:SetTextInsets(8, 20, 0, 0)
    searchBox:SetMaxLetters(32)
    C.ApplyBox(searchBox, { 0.048, 0.043, 0.038, 0.98 }, { 0.44, 0.35, 0.21, 0.85 }, 1)
    v.searchBox = searchBox

    local searchPh = searchBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    searchPh:SetPoint("LEFT", 8, 0)
    searchPh:SetText(L["搜索传承名称..."])
    searchPh:SetTextColor(0.48, 0.44, 0.38)

    local clearBtn = CreateFrame("Button", nil, searchBox)
    clearBtn:SetSize(16, 16)
    clearBtn:SetPoint("RIGHT", -3, 0)
    local clearTxt = clearBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    clearTxt:SetPoint("CENTER", 0, 0)
    clearTxt:SetText("×")
    clearTxt:SetTextColor(0.68, 0.62, 0.52)
    clearBtn:Hide()
    clearBtn:SetScript("OnClick", function()
        searchBox:SetText("")
        searchBox:ClearFocus()
    end)

    searchBox:SetScript("OnTextChanged", function(self)
        local txt = self:GetText() or ""
        searchPh:SetShown(txt == "")
        clearBtn:SetShown(txt ~= "")
        if txt ~= searchQuery then
            searchQuery = txt
            if v.codexScroll and v.codexScroll.ResetScroll then v.codexScroll:ResetScroll() end
            v:Refresh()
        end
    end)
    searchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    searchBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

    local toolDiv = codexCard:CreateTexture(nil, "ARTWORK")
    toolDiv:SetPoint("TOPLEFT", 12, -39)
    toolDiv:SetPoint("TOPRIGHT", -12, -39)
    toolDiv:SetHeight(1)
    toolDiv:SetColorTexture(0.42, 0.34, 0.20, 0.38)

    -- Scrollable Grouped Named Achievement Cards (504 x 472)
    v.codexScroll = C.CreateScrollArea(codexCard, 504, 472)
    v.codexScroll:SetPoint("TOPLEFT", 10, -44)
    v.sectionPool = {}
    v.badgeCardPool = {}
    v.emptyNotice = v.codexScroll.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.emptyNotice:SetPoint("TOP", 0, -48)
    v.emptyNotice:SetWidth(420)
    v.emptyNotice:SetJustifyH("CENTER")
    v.emptyNotice:SetTextColor(0.60, 0.55, 0.46)
    v.emptyNotice:Hide()

    -- ========================================================================
    -- 3. Main Right (318 x 524): Full-Height Selected Achievement Dossier
    -- ========================================================================
    local plaque = C.CreateCard(tabletHost, 318, 524, { 0.32, 0.72, 0.68, 0.85 })
    plaque:SetPoint("TOPLEFT", 536, -76)
    C.ApplyBox(plaque, { 0.082, 0.072, 0.062, 0.97 }, { 0.36, 0.68, 0.64, 0.82 }, 1)

    v.plqIcoFrame = CreateFrame("Frame", nil, plaque, BackdropTemplateMixin and "BackdropTemplate" or nil)
    v.plqIcoFrame:SetSize(46, 46)
    v.plqIcoFrame:SetPoint("TOPLEFT", 14, -14)
    C.ApplyBox(v.plqIcoFrame, { 0.05, 0.045, 0.04, 1 }, C.COLORS.borderGold, 1)

    v.plqIco = v.plqIcoFrame:CreateTexture(nil, "ARTWORK")
    v.plqIco:SetSize(38, 38)
    v.plqIco:SetPoint("CENTER", 0, 0)
    v.plqIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    v.plqName = plaque:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.plqName:SetPoint("TOPLEFT", 68, -14)
    v.plqName:SetWidth(236)
    v.plqName:SetJustifyH("LEFT")
    v.plqName:SetWordWrap(false)
    v.plqName:SetTextColor(0.98, 0.86, 0.52)

    v.plqSub = plaque:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.plqSub:SetPoint("TOPLEFT", 68, -38)
    v.plqSub:SetWidth(236)
    v.plqSub:SetJustifyH("LEFT")
    v.plqSub:SetWordWrap(false)
    v.plqSub:SetTextColor(0.66, 0.60, 0.50)

    v.plqBar = C.CreateHorizontalBarRow(plaque, 290, false)
    v.plqBar:SetPoint("TOPLEFT", 14, -72)

    v.plqDesc = plaque:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.plqDesc:SetPoint("TOPLEFT", 14, -110)
    v.plqDesc:SetWidth(290)
    v.plqDesc:SetJustifyH("LEFT")
    v.plqDesc:SetSpacing(3)
    v.plqDesc:SetTextColor(0.86, 0.81, 0.70)

    local dDiv = plaque:CreateTexture(nil, "ARTWORK")
    dDiv:SetPoint("TOPLEFT", 14, -156)
    dDiv:SetPoint("TOPRIGHT", -14, -156)
    dDiv:SetHeight(1)
    dDiv:SetColorTexture(0.42, 0.34, 0.20, 0.42)

    local critHdr = plaque:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    critHdr:SetPoint("TOPLEFT", 14, -165)
    critHdr:SetText(L["达成条件"])
    critHdr:SetTextColor(0.94, 0.80, 0.46)

    v.plqCritCount = plaque:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.plqCritCount:SetPoint("TOPRIGHT", -14, -166)
    v.plqCritCount:SetTextColor(0.56, 0.88, 0.84)

    v.plqCritScroll = C.CreateScrollArea(plaque, 294, 134)
    v.plqCritScroll:SetPoint("TOPLEFT", 12, -186)
    v.plqCritPool = {}

    -- Actionable Strategy / Guide Card (replaces dead void and redundant boss wall!)
    local guideBox = CreateFrame("Frame", nil, plaque, BackdropTemplateMixin and "BackdropTemplate" or nil)
    guideBox:SetPoint("TOPLEFT", 12, -330)
    guideBox:SetSize(294, 138)
    C.ApplyBox(guideBox, { 0.055, 0.095, 0.092, 0.94 }, { 0.26, 0.62, 0.58, 0.76 }, 1)

    v.plqGuideHead = guideBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.plqGuideHead:SetPoint("TOPLEFT", 11, -10)
    v.plqGuideHead:SetText(L["攻略建议"])
    v.plqGuideHead:SetTextColor(0.56, 0.94, 0.88)

    v.plqGuideLv = guideBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.plqGuideLv:SetPoint("TOPRIGHT", -11, -11)
    v.plqGuideLv:SetTextColor(0.96, 0.82, 0.46)

    v.plqGuideBody = guideBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.plqGuideBody:SetPoint("TOPLEFT", 11, -32)
    v.plqGuideBody:SetWidth(272)
    v.plqGuideBody:SetJustifyH("LEFT")
    v.plqGuideBody:SetSpacing(4)
    v.plqGuideBody:SetTextColor(0.84, 0.82, 0.74)

    -- Bottom Action Buttons (Pin to HUD + Optional Waypoint / Link)
    v.plqPinBtn = C.CreatePillButton(plaque, L["★ 钉选至 HUD"], 294, 30, function()
        local ch = v._selectedStone
        if ch and ch.id and AC.Heritage and AC.Heritage.SetPinnedChallenge then
            AC.Heritage.SetPinnedChallenge(ch.id)
            v:Refresh()
        elseif ch and ch.id and AC.PinChallenge then
            AC.PinChallenge(ch.id)
            AC.Print(string.format(L["已将「%s」钉选至旅伴 HUD"], ch.name or ""))
            v:Refresh()
        end
    end, true)
    v.plqPinBtn:SetPoint("BOTTOMLEFT", 12, 12)

    v.plqActionBtn = C.CreatePillButton(plaque, L["一键导航"], 104, 30, nil)
    v.plqActionBtn:SetPoint("BOTTOMRIGHT", -12, 12)
    v.plqActionBtn:Hide()

    local function ShowPlaque(ch)
        v._selectedStone = ch
        ClearPool(v.plqCritPool)

        if not ch then
            v.plqIco:SetTexture("Interface\\Icons\\Achievement_General")
            v.plqIcoFrame:SetBackdropBorderColor(0.42, 0.34, 0.22, 0.78)
            v.plqName:SetText(L["选择一项传承"])
            v.plqSub:SetText("")
            v.plqBar:Hide()
            v.plqDesc:SetText(L["点击左侧任意传承条目查看详情。"])
            v.plqCritCount:SetText("")
            v.plqGuideHead:SetText(L["攻略建议"])
            v.plqGuideLv:SetText("")
            v.plqGuideBody:SetText("")
            v.plqPinBtn:Hide()
            v.plqActionBtn:Hide()
            return
        end

        local done = ch.completed == true
        local sprint = (not done) and (ch.pct or 0) >= 50
        v.plqIco:SetTexture(ch.icon or "Interface\\Icons\\Achievement_General")
        if type(v.plqIco.SetDesaturated) == "function" then
            v.plqIco:SetDesaturated(false)
        end
        if done then
            v.plqIcoFrame:SetBackdropBorderColor(0.96, 0.78, 0.32, 1.0)
            v.plqName:SetTextColor(0.99, 0.88, 0.56)
        elseif sprint then
            v.plqIcoFrame:SetBackdropBorderColor(0.30, 0.84, 0.80, 1.0)
            v.plqName:SetTextColor(0.58, 0.95, 0.90)
        else
            v.plqIcoFrame:SetBackdropBorderColor(0.52, 0.42, 0.26, 0.90)
            v.plqName:SetTextColor(0.94, 0.88, 0.74)
        end

        v.plqName:SetText(ch.name or "")
        local pLabel = ch.masterPillar and L[ch.masterPillar] or ""
        local catLabel = (ch.catName and ch.catName ~= "" and ch.catName ~= pLabel) and ch.catName or ""
        local stateHex = done and ("|cFF68EB9A" .. L["已完成"] .. "|r")
            or (sprint and ("|cFF4EE3D4" .. L["冲刺中"] .. "|r")
                or ((ch.pct or 0) > 0 and ("|cFFF2C86A" .. L["进行中"] .. "|r")
                    or ("|cFF8E8474" .. L["未开始"] .. "|r")))
        local metaParts = {}
        if pLabel ~= "" then metaParts[#metaParts + 1] = pLabel end
        if catLabel ~= "" then metaParts[#metaParts + 1] = catLabel end
        metaParts[#metaParts + 1] = stateHex
        v.plqSub:SetText(table.concat(metaParts, " · "))

        v.plqBar:SetRow(
            done and L["已完成"] or L["当前进度"],
            string.format("%d / %d (%d%%)", ch.cur or 0, ch.max or 1, ch.pct or 0),
            math.min(1, math.max(0, (ch.pct or 0) / 100)),
            done and "gold" or (sprint and "teal" or "blue")
        )
        v.plqBar:Show()
        v.plqDesc:SetText((ch.desc and ch.desc ~= "") and ch.desc or "")

        -- Populate Live Criteria Checklist
        local crits = {}
        if ch.id and type(GetAchievementNumCriteria) == "function" and type(GetAchievementCriteriaInfo) == "function" then
            local num = AC.SafeNumber(AC.SafeCall(GetAchievementNumCriteria, ch.id), 0)
            for ci = 1, num do
                local cName, _, completed, qty, reqQty, _, _, _, _, _, qtyStr = AC.SafeCall(GetAchievementCriteriaInfo, ch.id, ci)
                if type(cName) == "string" and cName ~= "" then
                    local extra = ""
                    if (not completed) and type(reqQty) == "number" and reqQty > 1 then
                        extra = string.format(" (%d/%d)", tonumber(qty) or 0, reqQty)
                    elseif (not completed) and type(qtyStr) == "string" and qtyStr ~= "" and qtyStr:find("/") then
                        extra = " (" .. qtyStr .. ")"
                    end
                    crits[#crits + 1] = { text = cName .. extra, done = completed == true }
                end
            end
        end
        if #crits == 0 then
            for _, m in ipairs(ch.missing or {}) do
                crits[#crits + 1] = { text = m, done = false }
            end
            for _, d in ipairs(ch.doneNames or {}) do
                crits[#crits + 1] = { text = d, done = true }
            end
        end
        if #crits == 0 then
            crits[1] = {
                text = done and L["全部条件均已完成"] or ((ch.desc and ch.desc ~= "") and ch.desc or string.format(L["当前进度：%d / %d"], ch.cur or 0, ch.max or 1)),
                done = done,
            }
        end

        local cDone = 0
        for _, it in ipairs(crits) do if it.done then cDone = cDone + 1 end end
        v.plqCritCount:SetText(string.format("%d / %d", cDone, #crits))

        local cy = 0
        for idx, it in ipairs(crits) do
            local row = v.plqCritPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, v.plqCritScroll.content)
                row:SetSize(276, 20)
                row.mark = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.mark:SetPoint("LEFT", 2, 0)
                row.txt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.txt:SetPoint("LEFT", 18, 0)
                row.txt:SetWidth(256)
                row.txt:SetJustifyH("LEFT")
                row.txt:SetWordWrap(false)
                v.plqCritPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -cy)
            row.mark:SetText(it.done and "|cFF68EB9A✓|r" or "|cFF786E5C○|r")
            row.txt:SetText(it.text)
            if it.done then
                row.txt:SetTextColor(0.58, 0.90, 0.68)
            else
                row.txt:SetTextColor(0.84, 0.79, 0.68)
            end
            row:Show()
            cy = cy + 21
        end
        v.plqCritScroll:SetContentHeight(math.max(10, cy))

        -- Populate Actionable Guide Box
        local gd = (AC.Guide and AC.Guide.GetHeritageGuide) and AC.Guide.GetHeritageGuide(ch) or nil
        v.plqGuideHead:SetText(L["攻略建议"])
        v.plqGuideLv:SetText((gd and gd.lv and gd.lv ~= "") and gd.lv or "")
        if gd and gd.tip and gd.tip ~= "" then
            v.plqGuideBody:SetText(gd.tip)
        elseif done then
            v.plqGuideBody:SetText(L["该项传承已永久点亮，进度在战网全角色间共享。"])
        else
            v.plqGuideBody:SetText((ch.desc and ch.desc ~= "") and ch.desc or L["达成上方条件后自动点亮此传承点数。"])
        end

        -- Bottom Actions: Pin to HUD + Optional Waypoint / Link
        local hasSecondary = false
        if gd and gd.nav and gd.nav.mapId and AC.Navigator and not done then
            hasSecondary = true
            v.plqActionBtn.label:SetText(L["★ 一键导航"])
            local nv = gd.nav
            v.plqActionBtn:SetScript("OnClick", function()
                AC.Navigator.SetWaypoint(nv.mapId, nv.x, nv.y, L[nv.title] or nv.title or ch.name)
            end)
            v.plqActionBtn:Show()
        elseif done and type(GetAchievementLink) == "function" then
            hasSecondary = true
            v.plqActionBtn.label:SetText(L["发成就链接"])
            local chId = ch.id
            v.plqActionBtn:SetScript("OnClick", function()
                local lnk = AC.SafeString(AC.SafeCall(GetAchievementLink, chId), "")
                if lnk ~= "" and AC.DeepData then AC.DeepData.TryInsertChatLink(lnk) end
            end)
            v.plqActionBtn:Show()
        else
            v.plqActionBtn:Hide()
        end

        if not done and ch.id then
            local pinned = (AC.charDB and AC.charDB.pinnedHeritageId == ch.id)
            v.plqPinBtn.label:SetText(pinned and L["取消 HUD 钉选"] or L["★ 钉选至 HUD"])
            v.plqPinBtn:SetWidth(hasSecondary and 182 or 294)
            v.plqPinBtn:Show()
        else
            v.plqPinBtn:Hide()
            if hasSecondary then
                v.plqActionBtn:SetWidth(294)
            end
        end
        if hasSecondary and not done and ch.id then
            v.plqActionBtn:SetWidth(104)
        end
    end

    function v:SetSubMode(mode, skipRefresh)
        if mode == "catalog" then mode = "classic" end
        if mode ~= "tablet" and mode ~= "classic" then mode = "tablet" end
        subMode = mode
        if subMode == "tablet" then selectedPillarKey = "all" end
        if not skipRefresh then self:Refresh() end
    end

    local function MatchesFilters(ch, qLower)
        local done = ch.completed == true
        local pct = ch.pct or 0
        if statusFilter == "done" and not done then return false end
        if statusFilter == "active" and (done or pct <= 0) then return false end
        if statusFilter == "locked" and (done or pct > 0) then return false end
        if qLower ~= "" then
            local hay = ((ch.name or "") .. " " .. (ch.catName or "") .. " " .. (ch.desc or "")):lower()
            if not hay:find(qLower, 1, true) then return false end
        end
        return true
    end

    function v:Refresh()
        tabletHost:SetShown(subMode == "tablet")
        catalogHost:SetShown(subMode == "classic")

        if subMode == "classic" then
            if self.legacyView and self.legacyView.Refresh then self.legacyView:Refresh() end
            return
        end

        local hp = (AC.DeepData and AC.DeepData.GetHeritagePillars and AC.DeepData.GetHeritagePillars()) or { pillars = {}, summary = {} }
        local pillars = hp.pillars or {}
        local legSum = hp.summary or {}

        local totalAll, doneAll = 0, 0
        for _, pl in ipairs(pillars) do
            totalAll = totalAll + (pl.total or #(pl.items or {}))
            doneAll = doneAll + (pl.completed or 0)
        end
        local lpTotal = (legSum.legacyPointsTotal or 0) > 0 and legSum.legacyPointsTotal or totalAll
        local lpDone = (legSum.legacyPointsCompleted or 0) > 0 and legSum.legacyPointsCompleted or doneAll

        -- 1. Update Top 7 Category Tabs ("全部传承" + 6 Pillars)
        local tabDefs = {
            {
                key = "all",
                name = L["全部传承"],
                completed = lpDone,
                total = lpTotal,
                pct = lpTotal > 0 and math.floor((lpDone / lpTotal) * 100 + 0.5) or 0,
            },
        }
        for i = 1, math.min(6, #pillars) do
            tabDefs[#tabDefs + 1] = pillars[i]
        end

        local activePillarObj = nil
        for i = 1, 7 do
            local pc = self.pillarCards[i]
            local td = tabDefs[i]
            if td then
                local isSel = (selectedPillarKey == td.key)
                if isSel and td.key ~= "all" then activePillarObj = td end
                pc._active = isSel
                pc.name:SetText(td.name or "")
                pc.name:SetTextColor(isSel and 0.99 or 0.84, isSel and 0.88 or 0.78, isSel and 0.56 or 0.64)
                pc.val:SetText(string.format("%d |cFF786E5C/ %d|r", td.completed or 0, td.total or 0))
                pc.fl:SetWidth(math.max(2, math.floor(100 * math.min(100, td.pct or 0) / 100)))
                pc.fl:SetColorTexture(isSel and 0.98 or 0.82, isSel and 0.80 or 0.66, isSel and 0.34 or 0.28, 0.96)
                pc.topAccent:SetShown(isSel)
                pc:SetBackdropBorderColor(isSel and 0.96 or 0.34, isSel and 0.80 or 0.28, isSel and 0.34 or 0.20, isSel and 1.0 or 0.76)
                pc:SetBackdropColor(isSel and 0.16 or 0.088, isSel and 0.13 or 0.076, isSel and 0.076 or 0.064, 0.96)
                local targetKey = td.key
                pc:SetScript("OnClick", function()
                    if selectedPillarKey ~= targetKey then
                        selectedPillarKey = targetKey
                        if v.codexScroll and v.codexScroll.ResetScroll then v.codexScroll:ResetScroll() end
                        v:Refresh()
                    end
                end)
                pc:Show()
            else
                pc:Hide()
            end
        end

        for k, sb in pairs(self.statusBtns) do
            sb:SetActive(statusFilter == k)
        end

        -- 2. Build Grouped Sections of Named Achievement Cards
        local qLower = (searchQuery or ""):lower():match("^%s*(.-)%s*$")
        local sections = {}
        local flatVisible = {}

        if selectedPillarKey == "all" then
            for _, pl in ipairs(pillars) do
                local matched = {}
                local mDone = 0
                for _, ch in ipairs(pl.items or {}) do
                    if MatchesFilters(ch, qLower) then
                        matched[#matched + 1] = ch
                        flatVisible[#flatVisible + 1] = ch
                        if ch.completed then mDone = mDone + 1 end
                    end
                end
                if #matched > 0 then
                    sections[#sections + 1] = {
                        title = pl.name or "",
                        countText = (statusFilter == "all" and qLower == "")
                            and string.format("%d / %d", pl.completed or 0, pl.total or #matched)
                            or string.format("%d / %d", mDone, #matched),
                        items = matched,
                        showHeader = true,
                    }
                end
            end
        elseif activePillarObj then
            local matched = {}
            for _, ch in ipairs(activePillarObj.items or {}) do
                if MatchesFilters(ch, qLower) then
                    matched[#matched + 1] = ch
                    flatVisible[#flatVisible + 1] = ch
                end
            end
            -- Sub-group large pillars (> 6 items) cleanly by Blizzard sub-category (class / profession)
            local subOrder, subMap = {}, {}
            for _, ch in ipairs(matched) do
                local sk = (ch.catName and ch.catName ~= "") and ch.catName or (activePillarObj.name or "")
                if not subMap[sk] then
                    subMap[sk] = { title = sk, done = 0, items = {} }
                    subOrder[#subOrder + 1] = sk
                end
                subMap[sk].items[#subMap[sk].items + 1] = ch
                if ch.completed then subMap[sk].done = subMap[sk].done + 1 end
            end
            if #matched > 6 and #subOrder >= 2 then
                for _, sk in ipairs(subOrder) do
                    local sg = subMap[sk]
                    sections[#sections + 1] = {
                        title = sg.title,
                        countText = string.format("%d / %d", sg.done, #sg.items),
                        items = sg.items,
                        showHeader = true,
                    }
                end
            elseif #matched > 0 then
                sections[1] = {
                    title = activePillarObj.name or "",
                    countText = string.format("%d / %d", activePillarObj.completed or 0, activePillarObj.total or #matched),
                    items = matched,
                    showHeader = false,
                }
            end
        end

        -- Resolve active selection cleanly
        local selStone = nil
        for _, ch in ipairs(flatVisible) do
            if ch.id == selectedStoneId then selStone = ch; break end
        end
        if not selStone then
            for _, ch in ipairs(flatVisible) do
                if (not ch.completed) and (ch.pct or 0) >= 50 then selStone = ch; break end
            end
            selStone = selStone or flatVisible[1]
            selectedStoneId = selStone and selStone.id or nil
        end

        -- 3. Render Grouped 2-Column Named Achievement Cards
        ClearPool(self.sectionPool)
        ClearPool(self.badgeCardPool)

        local y = 2
        local secIdx, cardIdx = 0, 0
        for _, sec in ipairs(sections) do
            if sec.showHeader then
                secIdx = secIdx + 1
                local hdr = self.sectionPool[secIdx]
                if not hdr then
                    hdr = CreateFrame("Frame", nil, self.codexScroll.content)
                    hdr:SetSize(484, 24)
                    hdr.dot = hdr:CreateTexture(nil, "ARTWORK")
                    hdr.dot:SetSize(3, 12)
                    hdr.dot:SetPoint("LEFT", 2, 0)
                    hdr.dot:SetColorTexture(0.95, 0.78, 0.36, 0.95)
                    hdr.title = hdr:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    hdr.title:SetPoint("LEFT", 10, 0)
                    hdr.title:SetTextColor(0.96, 0.82, 0.46)
                    hdr.cnt = hdr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    hdr.cnt:SetPoint("RIGHT", -2, 0)
                    hdr.cnt:SetTextColor(0.62, 0.56, 0.46)
                    hdr.line = hdr:CreateTexture(nil, "ARTWORK")
                    hdr.line:SetPoint("BOTTOMLEFT", 0, 0)
                    hdr.line:SetPoint("BOTTOMRIGHT", 0, 0)
                    hdr.line:SetHeight(1)
                    hdr.line:SetColorTexture(0.42, 0.34, 0.20, 0.32)
                    self.sectionPool[secIdx] = hdr
                end
                hdr:ClearAllPoints()
                hdr:SetPoint("TOPLEFT", 0, -y)
                hdr.title:SetText(sec.title)
                hdr.cnt:SetText(sec.countText)
                hdr:Show()
                y = y + 29
            end

            local items = sec.items or {}
            local rows = math.ceil(#items / 2)
            for i, ch in ipairs(items) do
                cardIdx = cardIdx + 1
                local col = (i - 1) % 2
                local row = math.floor((i - 1) / 2)
                local card = self.badgeCardPool[cardIdx]
                if not card then
                    card = CreateFrame("Button", nil, self.codexScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    card:SetSize(238, 56)

                    card.icoFrame = CreateFrame("Frame", nil, card, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    card.icoFrame:SetSize(36, 36)
                    card.icoFrame:SetPoint("LEFT", 9, 0)
                    C.ApplyBox(card.icoFrame, { 0.05, 0.045, 0.04, 1 }, { 0.36, 0.30, 0.22, 0.85 }, 1)

                    card.ico = card.icoFrame:CreateTexture(nil, "ARTWORK")
                    card.ico:SetSize(30, 30)
                    card.ico:SetPoint("CENTER", 0, 0)
                    card.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)

                    card.nm = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.nm:SetPoint("TOPLEFT", 52, -8)
                    card.nm:SetWidth(142)
                    card.nm:SetJustifyH("LEFT")
                    card.nm:SetWordWrap(false)

                    card.pct = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.pct:SetPoint("TOPRIGHT", -8, -8)
                    card.pct:SetJustifyH("RIGHT")

                    card.sub = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.sub:SetPoint("TOPLEFT", 52, -24)
                    card.sub:SetWidth(178)
                    card.sub:SetJustifyH("LEFT")
                    card.sub:SetWordWrap(false)

                    card.trk = card:CreateTexture(nil, "ARTWORK")
                    card.trk:SetPoint("BOTTOMLEFT", 52, 8)
                    card.trk:SetSize(178, 4)
                    card.trk:SetColorTexture(0.15, 0.135, 0.11, 0.96)
                    card.fl = card:CreateTexture(nil, "OVERLAY")
                    card.fl:SetPoint("LEFT", card.trk, "LEFT", 0, 0)
                    card.fl:SetHeight(4)

                    self.badgeCardPool[cardIdx] = card
                end

                card:ClearAllPoints()
                card:SetPoint("TOPLEFT", col * 246, -(y + row * 62))

                local isSel = (selStone and ch.id == selStone.id)
                local done = ch.completed == true
                local sprint = (not done) and (ch.pct or 0) >= 50
                local started = (not done) and (ch.pct or 0) > 0

                local bgCol = isSel and { 0.15, 0.125, 0.080, 0.98 }
                    or (done and { 0.115, 0.098, 0.068, 0.95 } or { 0.072, 0.064, 0.056, 0.92 })
                local bdCol = isSel and { 0.98, 0.82, 0.36, 1.0 }
                    or (done and { 0.82, 0.64, 0.26, 0.86 }
                        or (sprint and { 0.28, 0.78, 0.74, 0.86 } or { 0.28, 0.24, 0.19, 0.68 }))
                C.ApplyBox(card, bgCol, bdCol, 1)

                card.ico:SetTexture(ch.icon or "Interface\\Icons\\Achievement_General")
                if type(card.ico.SetDesaturated) == "function" then
                    card.ico:SetDesaturated((not done) and (not sprint) and (not started))
                end
                card.ico:SetAlpha(done and 1.0 or (sprint and 0.96 or (started and 0.88 or 0.52)))
                card.icoFrame:SetBackdropBorderColor(
                    done and 0.94 or (sprint and 0.30 or 0.36),
                    done and 0.76 or (sprint and 0.82 or 0.30),
                    done and 0.30 or (sprint and 0.78 or 0.22),
                    0.92
                )

                card.nm:SetText(ch.name or "")
                card.nm:SetTextColor(
                    done and 0.99 or (sprint and 0.62 or 0.90),
                    done and 0.90 or (sprint and 0.96 or 0.85),
                    done and 0.60 or (sprint and 0.92 or 0.74)
                )

                if done then
                    card.pct:SetText("|cFFF6D47D★|r")
                elseif sprint then
                    card.pct:SetText(string.format("|cFF4EE3D4%d%%|r", ch.pct or 0))
                elseif started then
                    card.pct:SetText(string.format("|cFFE2BA64%d%%|r", ch.pct or 0))
                else
                    card.pct:SetText(string.format("|cFF6A6254%d/%d|r", ch.cur or 0, ch.max or 1))
                end

                local subLabel
                if selectedPillarKey == "all" then
                    subLabel = (ch.catName and ch.catName ~= "")
                        and string.format("%s · %d/%d", ch.catName, ch.cur or 0, ch.max or 1)
                        or (ch.desc or "")
                else
                    subLabel = (ch.desc and ch.desc ~= "") and ch.desc or string.format("%d / %d", ch.cur or 0, ch.max or 1)
                end
                card.sub:SetText(subLabel)
                card.sub:SetTextColor(0.62, 0.57, 0.48)

                local fillW = math.floor(178 * math.min(100, ch.pct or 0) / 100)
                if fillW > 0 then
                    card.fl:SetWidth(math.max(3, fillW))
                    card.fl:SetColorTexture(
                        done and 0.95 or (sprint and 0.30 or 0.74),
                        done and 0.78 or (sprint and 0.88 or 0.58),
                        done and 0.32 or (sprint and 0.84 or 0.28),
                        0.96
                    )
                    card.fl:Show()
                else
                    card.fl:Hide()
                end

                local chRef = ch
                card:SetScript("OnClick", function()
                    selectedStoneId = chRef.id
                    v:Refresh()
                end)
                card:SetScript("OnEnter", function(s)
                    if not (selStone and chRef.id == selStone.id) then
                        s:SetBackdropBorderColor(0.76, 0.62, 0.32, 0.94)
                    end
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
                card:SetScript("OnLeave", function(s)
                    if not (selStone and chRef.id == selStone.id) then
                        s:SetBackdropBorderColor(bdCol[1], bdCol[2], bdCol[3], bdCol[4])
                    end
                    if GameTooltip then GameTooltip:Hide() end
                end)
                card:Show()
            end
            y = y + rows * 62 + 8
        end

        if #flatVisible == 0 then
            self.emptyNotice:SetText(qLower ~= "" and L["未找到匹配的传承条目，请尝试其他关键词。"] or L["当前筛选条件下暂无传承条目。"])
            self.emptyNotice:Show()
            self.codexScroll:SetContentHeight(100)
        else
            self.emptyNotice:Hide()
            self.codexScroll:SetContentHeight(math.max(10, y + 4))
        end

        ShowPlaque(selStone)
    end

    return v
end
