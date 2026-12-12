-- ForeverTale: Classic Data-Table Secondary Views (Catalog Search, Level Slices, Gold Ledger, Wardrobe, Official Stats)
-- Mounted inside left-sidebar secondary sub-tabs across Journey, Armory, Life Saga, Treasury, and Heritage.

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local VV = AC.VisualViews
local MEDIA = "Interface\\AddOns\\ForeverTale\\Media\\"
local CONTENT_W = VV.CONTENT_W
local CONTENT_H = VV.CONTENT_H
local ClearPool = VV.ClearPool
local FormatShortDate = VV.FormatShortDate
local AddCardHeader = VV.AddCardHeader

local function GetC()
    return AC.Charts
end

local Classic = {}
AC.ClassicViews = Classic

local catalogFilter = "nearby"
local catalogSearch = ""
local selectedChallengeId = nil
local journeyTopMode = "chart"
local armorySubTab = "codex"
local armoryCatFilter = "weapon"
local selectedArmoryCatId = nil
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
    local nudgeBtn = CreateFrame("Button", nil, v)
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

    local tabletBackBtn = C.CreatePillButton(v, L["< 传承星盘"], 88, 24, function()
        if AC.OpenTab then AC.OpenTab("achievements", "heritage") end
    end, true)
    tabletBackBtn:SetPoint("TOPLEFT", fx + 6, -40)
    v.tabletBackBtn = tabletBackBtn

    local searchBox = CreateFrame("EditBox", nil, v)
    searchBox:SetSize(150, 24)
    searchBox:SetPoint("TOPRIGHT", -142, -40)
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

    local pillarsBtn = C.CreatePillButton(v, L["板块全景 >"], 78, 24, function()
        if AC.Drill then AC.Drill.Push("heritage_pillars", {}, L["65传承与43探索"]) end
    end, true)
    pillarsBtn:SetPoint("TOPRIGHT", -58, -40)

    local rescanBtn = C.CreatePillButton(v, L["刷新"], 52, 24, function()
        if AC.Heritage then
            AC.Heritage.ScanAll()
            v:Refresh()
        end
    end)
    rescanBtn:SetPoint("TOPRIGHT", 0, -40)

    -- Master-Detail Split (468 + 12 + 374 = 854, h = 528 => 72 + 528 = 600)
    local listCard = C.CreateCard(v, 468, 528)
    listCard:SetPoint("TOPLEFT", 0, -72)
    v.listTitle, v.listHint = AddCardHeader(listCard, L["传承点 --/--"], "", C.COLORS.textGold)
    v.listScroll = C.CreateScrollArea(listCard, 448, 484)
    v.listScroll:SetPoint("TOPLEFT", 10, -34)
    v.listPool = {}

    local detCard = C.CreateCard(v, 374, 528, C.COLORS.borderGold)
    detCard:SetPoint("TOPLEFT", 480, -72)

    v.detIcon = detCard:CreateTexture(nil, "ARTWORK")
    v.detIcon:SetSize(34, 34)
    v.detIcon:SetPoint("TOPLEFT", 14, -14)
    v.detIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    v.detTitle = detCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.detTitle:SetPoint("TOPLEFT", 56, -13)
    v.detTitle:SetWidth(304)
    v.detTitle:SetJustifyH("LEFT")
    v.detTitle:SetWordWrap(false)
    v.detTitle:SetTextColor(0.96, 0.82, 0.45)

    v.detCat = detCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.detCat:SetPoint("TOPLEFT", 56, -34)
    v.detCat:SetTextColor(0.54, 0.88, 0.82)

    v.detDesc = detCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.detDesc:SetPoint("TOPLEFT", 14, -56)
    v.detDesc:SetWidth(346)
    v.detDesc:SetJustifyH("LEFT")
    v.detDesc:SetTextColor(0.78, 0.74, 0.66)

    v.detBar = C.CreateHorizontalBarRow(detCard, 346, false)
    v.detBar:SetPoint("TOPLEFT", 14, -92)

    v.pinBtn = C.CreatePillButton(detCard, L["★ 钉选到屏幕"], 346, 30, function()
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

    v.critScroll = C.CreateScrollArea(detCard, 350, 324)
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
                row.txt:SetText("|cFF6EE39B★|r " .. it.text)
                row.txt:SetTextColor(0.60, 0.72, 0.60)
            else
                row.txt:SetText("|cFFF2CC73○|r " .. it.text)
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
        if self.listTitle and data.summary then
            local ls = data.summary
            if (ls.legacyPointsTotal or 0) > 0 then
                self.listTitle:SetText(string.format(L["传承点 %d/%d · 探索 %d/%d 图"],
                    ls.legacyPointsCompleted or 0, ls.legacyPointsTotal,
                    ls.zoneExploreCompleted or 0, ls.zoneExploreTotal or 0))
            else
                self.listTitle:SetText(string.format(L["传承总览 %d/%d"], ls.completed or 0, ls.total or 0))
            end
        end
        if self.listHint then
            self.listHint:SetText(string.format(L["显示 %d 项"], #list))
        end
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
                btn = CreateFrame("Button", nil, self.listScroll.content)
                btn:SetSize(432, 44)
                C.ApplyBox(btn, { 0.10, 0.088, 0.076, 0.90 }, { 0.30, 0.24, 0.17, 0.65 }, 1)

                btn.icon = btn:CreateTexture(nil, "ARTWORK")
                btn.icon:SetSize(26, 26)
                btn.icon:SetPoint("LEFT", 7, 0)
                btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

                btn.title = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                btn.title:SetPoint("TOPLEFT", 40, -6)
                btn.title:SetWidth(302)
                btn.title:SetJustifyH("LEFT")
                btn.title:SetWordWrap(false)

                btn.pctTxt = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                btn.pctTxt:SetPoint("TOPRIGHT", -8, -6)

                btn.track = btn:CreateTexture(nil, "BACKGROUND")
                btn.track:SetPoint("BOTTOMLEFT", 40, 8)
                btn.track:SetSize(384, 7)
                btn.track:SetColorTexture(0.18, 0.14, 0.09, 0.92)

                btn.fill = btn:CreateTexture(nil, "ARTWORK")
                btn.fill:SetPoint("TOPLEFT", btn.track, "TOPLEFT", 0, 0)
                btn.fill:SetSize(2, 7)
                if AC.Surface and AC.Surface.SetHorizontalGradient then
                    AC.Surface.SetHorizontalGradient(btn.fill, 0.72, 0.52, 0.16, 0.96, 0.98, 0.82, 0.36, 1.0)
                else
                    btn.fill:SetColorTexture(0.92, 0.74, 0.30, 0.96)
                end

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
            btn.fill:SetWidth(math.max(3, math.floor(384 * math.max(0.02, math.min(1, ch.pct / 100)))))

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


-- ----------------------------------------------------------------------------
-- VIEW 2: 足迹与航旅 (Leveling Curve + Zone Footprints + Flight Routes)
-- ----------------------------------------------------------------------------
local function BuildJourneyView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- Top Card (h = 200): Leveling Time Curve OR Detailed Level Log Toggle
    local topCard = C.CreateCard(v, CONTENT_W, 200)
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

    v.lvChart = C.CreateVerticalBarChart(topCard, CONTENT_W - 24, 156)
    v.lvChart:SetPoint("TOPLEFT", 12, -34)
    v.lvChart:SetOnBarClick(function(barData)
        local lv = barData and (barData.level or tonumber(tostring(barData.label or ""):match("(%d+)")))
        if lv and AC.Drill then
            AC.Drill.Push("level_slice", { level = lv }, string.format(L["Lv.%d 成长切片"], lv))
        end
    end)

    v.lvScroll = C.CreateScrollArea(topCard, CONTENT_W - 20, 156)
    v.lvScroll:SetPoint("TOPLEFT", 10, -34)
    v.lvPool = {}

    -- Bottom Left (w = 468, h = 388): Visited Zones & Exploration
    local zCard = C.CreateCard(v, 468, 388)
    zCard:SetPoint("TOPLEFT", 0, -212)
    _, v.zHint = AddCardHeader(zCard, L["地图停留足迹"], L["点击看单图档案"])
    v.zoneScroll = C.CreateScrollArea(zCard, 448, 344)
    v.zoneScroll:SetPoint("TOPLEFT", 10, -34)
    v.zonePool = {}

    -- Bottom Right (w = 374, h = 388): Flight Master Log (468 + 12 + 374 = 854, 212 + 388 = 600)
    local flCard = C.CreateCard(v, 374, 388, C.COLORS.borderGold)
    flCard:SetPoint("TOPLEFT", 480, -212)
    _, v.flHint = AddCardHeader(flCard, L["鸟点航旅档案"], "", C.COLORS.textBlue)
    local flAllBtn = C.CreatePillButton(flCard, L["完整流水 >"], 72, 20, function()
        if AC.Drill then AC.Drill.Push("flight_log", {}, L["完整航旅档案"]) end
    end)
    flAllBtn:SetPoint("TOPRIGHT", -10, -7)
    v.flHint:ClearAllPoints()
    v.flHint:SetPoint("RIGHT", flAllBtn, "LEFT", -8, 0)

    v.flSummary = flCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.flSummary:SetPoint("TOPLEFT", 12, -34)
    v.flSummary:SetWidth(350)
    v.flSummary:SetJustifyH("LEFT")
    v.flSummary:SetTextColor(0.86, 0.82, 0.72)

    v.flScroll = C.CreateScrollArea(flCard, 354, 314)
    v.flScroll:SetPoint("TOPLEFT", 10, -64)
    v.flPool = {}

    function v:Refresh()
        local lj = AC.Analytics.GetLevelJourney(AC.GetSelectedCharKey(), 1, 60)
        local zf = AC.Analytics.GetZonesAndFlights(AC.GetSelectedCharKey())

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
                    row = CreateFrame("Button", nil, self.lvScroll.content)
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
                row.right:SetText(L["耗时 "] .. AC.FormatDuration(item.durationSec) .. " >")
                local sliceLv = math.max(1, (item.level or 2) - 1)
                row:SetScript("OnClick", function()
                    if AC.Drill then AC.Drill.Push("level_slice", { level = sliceLv }, string.format(L["Lv.%d 成长切片"], sliceLv)) end
                end)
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
                bar = C.CreateHorizontalBarRow(self.zoneScroll.content, 432, false)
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
            local targetZone, targetMapId = z.zone, z.mapId
            bar:SetScript("OnClick", function()
                if AC.Drill then
                    AC.Drill.Push("zone_dossier", { zone = targetZone, mapId = targetMapId }, targetZone)
                elseif exp then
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
                row = CreateFrame("Frame", nil, self.flScroll.content)
                row:SetSize(338, 36)
                C.ApplyBox(row, { 0.10, 0.088, 0.076, 0.85 }, { 0.28, 0.23, 0.16, 0.60 }, 1)
                row.top = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.top:SetPoint("TOPLEFT", 8, -5)
                row.top:SetWidth(322)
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
                empty:SetSize(338, 36)
                empty.top = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                empty.top:SetPoint("TOPLEFT", 4, -4)
                empty.top:SetWidth(326)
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
-- VIEW 4: 财富账本 (Gold KPIs + Category Breakdown + Biggest Expenses)
-- ----------------------------------------------------------------------------
local function BuildGoldView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    v.kpis = {
        bal = C.CreateKPICard(v, 206, 66, L["当前余额"], C.COLORS.textGold, C.COLORS.borderGold),
        inc = C.CreateKPICard(v, 206, 66, L["记录期收入"], C.COLORS.textTeal),
        exp = C.CreateKPICard(v, 206, 66, L["记录期支出"], C.COLORS.textRed),
        net = C.CreateKPICard(v, 206, 66, L["记录期净收支"], C.COLORS.textGreen),
    }
    v.kpis.bal:SetPoint("TOPLEFT", 0, 0)
    v.kpis.inc:SetPoint("TOPLEFT", 216, 0)
    v.kpis.exp:SetPoint("TOPLEFT", 432, 0)
    v.kpis.net:SetPoint("TOPLEFT", 648, 0)

    -- Left (442 x 522): Category Breakdown + Official Blizzard Wealth Structure
    local goldLeftMode = "ledger" -- "ledger" | "official"
    local catCard = C.CreateCard(v, 442, 522)
    catCard:SetPoint("TOPLEFT", 0, -78)
    v.catTitle, v.catHint = AddCardHeader(catCard, L["收支来源分类"], "")
    v.catHint:ClearAllPoints()
    v.catHint:SetPoint("TOPLEFT", 12, -26)

    v.goldModeBtns = {}
    local gmLedger = C.CreatePillButton(catCard, L["收支归因"], 68, 20, function()
        goldLeftMode = "ledger"
        v:Refresh()
    end)
    gmLedger:SetPoint("TOPRIGHT", -82, -7)
    local gmOfficial = C.CreatePillButton(catCard, L["官方财富"], 68, 20, function()
        goldLeftMode = "official"
        v:Refresh()
    end)
    gmOfficial:SetPoint("TOPRIGHT", -10, -7)
    v.goldModeBtns.ledger, v.goldModeBtns.official = gmLedger, gmOfficial

    v.catScroll = C.CreateScrollArea(catCard, 422, 466)
    v.catScroll:SetPoint("TOPLEFT", 10, -46)
    v.catPool = {}

    -- Official Blizzard Lifetime Wealth Structure sub-panel (nested cleanly inside Gold!)
    local offWealthPanel = CreateFrame("Frame", nil, catCard)
    offWealthPanel:SetPoint("TOPLEFT", 0, -46)
    offWealthPanel:SetSize(442, 472)
    offWealthPanel:Hide()
    v.offWealthPanel = offWealthPanel

    v.offWealthBars = {}
    for i = 1, 4 do
        local bar = C.CreateHorizontalBarRow(offWealthPanel, 418, false)
        bar:SetPoint("TOPLEFT", 12, -4 - (i - 1) * 44)
        v.offWealthBars[i] = bar
    end
    local owDiv = offWealthPanel:CreateTexture(nil, "ARTWORK")
    owDiv:SetPoint("TOPLEFT", 12, -186)
    owDiv:SetPoint("TOPRIGHT", -12, -186)
    owDiv:SetHeight(1)
    owDiv:SetColorTexture(0.32, 0.26, 0.18, 0.70)

    v.offWealthKVs = {}
    local owCoords = {
        { 12, -200 }, { 226, -200 },
        { 12, -296 }, { 226, -296 },
    }
    for i = 1, 4 do
        local box = CreateFrame("Frame", nil, offWealthPanel)
        box:SetSize(204, 84)
        box:SetPoint("TOPLEFT", owCoords[i][1], owCoords[i][2])
        C.ApplyBox(box, { 0.075, 0.068, 0.058, 0.96 }, { 0.26, 0.21, 0.15, 0.85 }, 1)
        box.k = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        box.k:SetPoint("TOPLEFT", 10, -12)
        box.k:SetWidth(184)
        box.k:SetJustifyH("LEFT")
        box.k:SetWordWrap(false)
        box.k:SetTextColor(0.58, 0.53, 0.45)
        box.v = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        box.v:SetPoint("BOTTOMLEFT", 10, 14)
        box.v:SetWidth(184)
        box.v:SetJustifyH("LEFT")
        box.v:SetWordWrap(false)
        box.v:SetTextColor(0.95, 0.82, 0.48)
        v.offWealthKVs[i] = box
    end

    -- Right Top (400 x 255): Balance by Level Chart
    local balCard = C.CreateCard(v, 400, 255)
    balCard:SetPoint("TOPLEFT", 454, -78)
    AddCardHeader(balCard, L["各等级资产走势 (G)"], "")
    v.balChart = C.CreateVerticalBarChart(balCard, 378, 210)
    v.balChart:SetPoint("TOPLEFT", 10, -34)
    v.balChart:SetOnBarClick(function(barData)
        local lv = barData and (barData.level or tonumber(tostring(barData.label or ""):match("(%d+)")))
        if lv and AC.Drill then
            AC.Drill.Push("gold_ledger", { level = lv, category = "all", direction = "all" }, string.format(L["Lv.%d 金币流水"], lv))
        end
    end)

    -- Right Bottom (400 x 255): Biggest Expenses
    local expCard = C.CreateCard(v, 400, 255)
    expCard:SetPoint("TOPLEFT", 454, -345)
    AddCardHeader(expCard, L["大额支出记录 TOP 8"], "")
    v.expScroll = C.CreateScrollArea(expCard, 380, 210)
    v.expScroll:SetPoint("TOPLEFT", 10, -34)
    v.expPool = {}

    v.kpis.bal:SetClickable(function()
        if AC.Drill then AC.Drill.Push("gold_ledger", { category = "all", direction = "all", resetLevel = true }, L["全部金币流水"]) end
    end, L["点击查看保留明细 >"])
    v.kpis.inc:SetClickable(function()
        if AC.Drill then AC.Drill.Push("gold_ledger", { category = "all", direction = "in", resetLevel = true }, L["全部收入流水"]) end
    end, L["点击查看收入明细与排行 >"])
    v.kpis.exp:SetClickable(function()
        if AC.Drill then AC.Drill.Push("gold_ledger", { category = "all", direction = "out", resetLevel = true }, L["全部支出流水"]) end
    end, L["点击查看支出明细与大额开销 >"])
    v.kpis.net:SetClickable(function()
        if AC.Drill then AC.Drill.Push("gold_ledger", { category = "all", direction = "all", resetLevel = true }, L["全部金币流水"]) end
    end, L["点击查看保留明细 >"])

    function v:Refresh()
        local key = AC.GetSelectedCharKey()
        local ga = AC.Analytics.GetGoldReport(key, (AC.UIState.goldArchive or {})[key])
        local scope = ga.hasArchive and (ga.detailsOnly and L["仅明细"] or
            (ga.archiveUnverified and L["含旧归档 · 仅供参考"] or L["含归档"]))
        self.kpis.bal:SetData(ga.balanceKnown and AC.FormatMoney(ga.currentCopper) or L["未知"], ga.richestDay and (L["净收入最高日 "] .. ga.richestDay) or L["稳步积累中"])
        self.kpis.inc:SetData("+" .. AC.FormatMoney(ga.totalIn), scope or L["任务/拾取/售卖等"])
        self.kpis.exp:SetData("-" .. AC.FormatMoney(ga.totalOut), scope or L["修理/训练/飞行等"])
        self.kpis.net:SetData(AC.FormatSignedMoney(ga.netCopper), scope or (ga.netCopper or 0) >= 0 and L["收支盈余"] or L["重金投入"])

        self.goldModeBtns.ledger:SetActive(goldLeftMode == "ledger")
        self.goldModeBtns.official:SetActive(goldLeftMode == "official")
        self.catScroll:SetShown(goldLeftMode == "ledger")
        self.offWealthPanel:SetShown(goldLeftMode == "official")

        if goldLeftMode == "official" then
            self.catTitle:SetText(L["暴雪官方财富结构"])
            local ins = (AC.Profile and AC.Profile.GetCareerInsights) and AC.Profile.GetCareerInsights(AC.GetSelectedCharKey(), "daily") or {}
            self.catHint:SetText(L["累计获取 "] .. AC.FormatMoney(ins.goldTotal or 0))
            local wRows = ins.wealthRows or {}
            local maxW = math.max(1, (wRows[1] and wRows[1].copper) or 1)
            for i = 1, 4 do
                local wr = wRows[i]
                local bar = self.offWealthBars[i]
                if wr then
                    bar:SetRow(wr.label,
                        string.format("%s (%d%%)", AC.FormatMoney(wr.copper or 0), wr.pct or 0),
                        (wr.copper or 0) / maxW, wr.accent)
                    bar:Show()
                else
                    bar:Hide()
                end
            end
            local kvData = {
                { L["最高随身金币"], AC.FormatMoney(ins.goldMaxHeld or 0), true },
                { L["平均每日赚金"], AC.FormatMoney(ins.goldAvgDay or 0) .. L[" / 天"], true },
                { L["拍卖行交易"],   string.format(L["卖 %d · 买 %d"], ins.ahSold or 0, ins.ahBought or 0), false },
                { L["旅行与邮费"],   string.format(L["车 %s / 邮 %s"], AC.FormatMoney(ins.goldTravel or 0), AC.FormatMoney(ins.goldMail or 0)), false },
            }
            for i = 1, 4 do
                local box = self.offWealthKVs[i]
                box.k:SetText(kvData[i][1])
                box.v:SetText(kvData[i][2])
                if kvData[i][3] then
                    box.v:SetTextColor(0.95, 0.80, 0.45)
                else
                    box.v:SetTextColor(0.88, 0.85, 0.78)
                end
            end
        else
            self.catTitle:SetText(L["收支来源分类"])
            ClearPool(self.catPool)
            local gy = 0
            local maxAmt = 1
            for _, c in ipairs(ga.categories or {}) do
                maxAmt = math.max(maxAmt, c.income or 0, c.expense or 0)
            end
            self.catHint:SetText(string.format(L["%d 个分类 · 点击查流水"], #(ga.categories or {})))
            for idx, c in ipairs(ga.categories or {}) do
                local bar = self.catPool[idx]
                if not bar then
                    bar = C.CreateHorizontalBarRow(self.catScroll.content, 406, false)
                    self.catPool[idx] = bar
                end
                bar:ClearAllPoints()
                bar:SetPoint("TOPLEFT", 0, -gy)
                local net = (c.income or 0) - (c.expense or 0)
                bar:SetRow(c.label or c.category or L["其他"], AC.FormatSignedMoney(net),
                    math.max(c.income or 0, c.expense or 0) / maxAmt, net >= 0 and "teal" or "red",
                    nil, c.label,
                    { L["收入：+"] .. AC.FormatMoney(c.income or 0), L["支出：-"] .. AC.FormatMoney(c.expense or 0) })
                local catKey, catLbl = c.category or "other", c.label or L["其他"]
                bar:SetScript("OnClick", function()
                    if AC.Drill then
                        AC.Drill.Push("gold_ledger", { category = catKey, direction = "all", resetLevel = true }, catLbl)
                    end
                end)
                bar:Show()
                gy = gy + 33
            end
            self.catScroll:SetContentHeight(math.max(10, gy))
        end

        self.balChart:SetData(ga.levelBars or {}, "g", L["冒险途中自动记录资产快照"])

        ClearPool(self.expPool)
        local ey = 0
        for idx, e in ipairs(ga.biggestExpenses or {}) do
            local row = self.expPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.expScroll.content)
                row:SetSize(364, 24)
                row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.left:SetPoint("LEFT", 4, 0)
                row.left:SetWidth(262)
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

    -- Top 4 KPI Cards (206 x 64 across 854px!)
    v.kpis = {
        weapon  = C.CreateKPICard(v, 206, 64, L["武器外观收录"], C.COLORS.textGold, C.COLORS.borderGold),
        armor   = C.CreateKPICard(v, 206, 64, L["护甲外观收录"], C.COLORS.textTeal),
        owned   = C.CreateKPICard(v, 206, 64, L["已收录实得装备"], C.COLORS.textWarm),
        bestWep = C.CreateKPICard(v, 206, 64, L["最久陪伴武器"], C.COLORS.textGreen),
    }
    v.kpis.weapon:SetPoint("TOPLEFT", 0, 0)
    v.kpis.armor:SetPoint("TOPLEFT", 216, 0)
    v.kpis.owned:SetPoint("TOPLEFT", 432, 0)
    v.kpis.bestWep:SetPoint("TOPLEFT", 648, 0)

    -- Sub-tab & Filter Row (y = -72, h = 26) — Collections moved cleanly to its own top-level "藏品" tab!
    local armoryHostMode = "wardrobe" -- "wardrobe" | "collections"
    v.subBtns = {}
    local subDefs = {
        { key = "codex",    label = L["外观图鉴"],   w = 82 },
        { key = "lifetime", label = L["传家宝寿命"], w = 90 },
        { key = "history",  label = L["换装进化史"], w = 90 },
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

    -- Sub Panel 1: Codex (Left 334 + Right 508 = 854, h = 496 => 104 + 496 = 600)
    local pCodex = CreateFrame("Frame", nil, v)
    pCodex:SetPoint("TOPLEFT", 0, -104)
    pCodex:SetSize(CONTENT_W, 496)

    local catCard = C.CreateCard(pCodex, 334, 496)
    catCard:SetPoint("TOPLEFT", 0, 0)
    _, v.catHint = AddCardHeader(catCard, L["装备分类图鉴"], L["点击查看已收集"])
    v.catScroll = C.CreateScrollArea(catCard, 314, 450)
    v.catScroll:SetPoint("TOPLEFT", 10, -34)
    v.catPool = {}

    local itemCard = C.CreateCard(pCodex, 508, 496, C.COLORS.borderGold)
    itemCard:SetPoint("TOPLEFT", 346, 0)
    v.itemTitle, v.itemHint = AddCardHeader(itemCard, L["已收录外观清单"], "", C.COLORS.textGold)
    v.itemTitle:SetWidth(290)
    v.itemTitle:SetJustifyH("LEFT")
    v.itemTitle:SetWordWrap(false)
    v.codexDeepBtn = C.CreatePillButton(itemCard, L["深挖未收集 >"], 86, 20, function()
        if selectedArmoryCatId and AC.Drill then
            AC.Drill.Push("wardrobe_cat", { catId = selectedArmoryCatId, mode = "all" }, L["衣柜外观深挖"])
        end
    end, true)
    v.codexDeepBtn:SetPoint("TOPRIGHT", -10, -7)
    v.itemHint:ClearAllPoints()
    v.itemHint:SetPoint("RIGHT", v.codexDeepBtn, "LEFT", -8, 0)
    v.itemScroll = C.CreateScrollArea(itemCard, 488, 450)
    v.itemScroll:SetPoint("TOPLEFT", 10, -34)
    v.itemPool = {}

    -- Sub Panel 2: Lifetime Ranking
    local pLife = CreateFrame("Frame", nil, v)
    pLife:SetPoint("TOPLEFT", 0, -104)
    pLife:SetSize(CONTENT_W, 496)
    local lifeCard = C.CreateCard(pLife, CONTENT_W, 496, C.COLORS.borderGold)
    lifeCard:SetPoint("TOPLEFT", 0, 0)
    _, v.lifeHint = AddCardHeader(lifeCard, L["陪你走过最久的装备（传家宝排行）"], L["在线穿戴实时累计"], C.COLORS.textGold)
    v.lifeScroll = C.CreateScrollArea(lifeCard, CONTENT_W - 20, 450)
    v.lifeScroll:SetPoint("TOPLEFT", 10, -34)
    v.lifePool = {}

    -- Sub Panel 3: Swap Evolution Timeline
    local pHist = CreateFrame("Frame", nil, v)
    pHist:SetPoint("TOPLEFT", 0, -104)
    pHist:SetSize(CONTENT_W, 496)
    local histCard = C.CreateCard(pHist, CONTENT_W, 496)
    histCard:SetPoint("TOPLEFT", 0, 0)
    _, v.histHint = AddCardHeader(histCard, L["1–60 级武器与蓝紫装换装进化史"], L["按时间倒序"])
    v.histScroll = C.CreateScrollArea(histCard, CONTENT_W - 20, 450)
    v.histScroll:SetPoint("TOPLEFT", 10, -34)
    v.histPool = {}

    -- Sub Panel 4: Mounts / Pets / Toys Collections (3 x 276 across 854px!)
    local pCol = CreateFrame("Frame", nil, v)
    pCol:SetPoint("TOPLEFT", 0, -104)
    pCol:SetSize(CONTENT_W, 496)

    v.colKpis = {
        mounts = C.CreateKPICard(pCol, 276, 64, L["坐骑收藏"], C.COLORS.textGold, C.COLORS.borderGold),
        pets   = C.CreateKPICard(pCol, 276, 64, L["小宠物收藏"], C.COLORS.textTeal),
        toys   = C.CreateKPICard(pCol, 276, 64, L["玩具箱收藏"], C.COLORS.textBlue),
    }
    v.colKpis.mounts:SetPoint("TOPLEFT", 0, 0)
    v.colKpis.pets:SetPoint("TOPLEFT", 289, 0)
    v.colKpis.toys:SetPoint("TOPLEFT", 578, 0)

    v.colKpis.mounts:SetClickable(function()
        if AC.Drill then AC.Drill.Push("mounts", { filter = "all" }, L["坐骑图鉴"]) end
    end, L["点击下钻坐骑来源拆解、未收集列表与一键召唤 >"])
    v.colKpis.pets:SetClickable(function()
        if AC.Drill then AC.Drill.Push("pets", {}, L["小宠物生态"]) end
    end, L["点击下钻 10 大宠物家族与一键召唤 >"])
    v.colKpis.toys:SetClickable(function()
        if AC.Drill then AC.Drill.Push("toys", {}, L["玩具箱图鉴"]) end
    end, L["点击下钻完整玩具箱检索 >"])

    v.kpis.weapon:SetClickable(function()
        if AC.Drill then
            if selectedArmoryCatId then
                AC.Drill.Push("wardrobe_cat", { catId = selectedArmoryCatId, mode = "all" }, L["衣柜外观深挖"])
            else
                AC.Drill.Push("transmog_sets", {}, L["经典套装雷达"])
            end
        end
    end, L["点击下钻衣柜已收集/未收集明细与暴雪试衣间 >"])
    v.kpis.armor:SetClickable(function()
        if AC.Drill then AC.Drill.Push("transmog_sets", {}, L["经典套装雷达"]) end
    end, L["点击查看经典套装收集进度与缺件雷达 >"])
    v.kpis.owned:SetClickable(function()
        if AC.Drill then AC.Drill.Push("slot_lineage", { slotId = nil }, L["全身装备进化链"]) end
    end, L["点击查看全部实得装备进化链与试穿 >"])
    v.kpis.bestWep:SetClickable(function()
        if AC.Drill then AC.Drill.Push("slot_lineage", { slotId = 16 }, L["主手武器进化链"]) end
    end, L["点击查看主手武器 1–60 级换装进化链 >"])

    local colCard = C.CreateCard(pCol, CONTENT_W, 520)
    colCard:SetPoint("TOPLEFT", 0, -76)
    _, v.colHint = AddCardHeader(colCard, L["已收藏坐骑 / 小宠物 / 玩具箱清单"], L["跟随战网账号永久保存"])
    v.colScroll = C.CreateScrollArea(colCard, CONTENT_W - 20, 476)
    v.colScroll:SetPoint("TOPLEFT", 10, -34)
    v.colPool = {}

    v.subPanels = { codex = pCodex, lifetime = pLife, history = pHist, collections = pCol }
    v.pCol = pCol

    function v:SetViewMode(mode)
        if mode == "collections" then
            armoryHostMode = "collections"
            armorySubTab = "collections"
            pCol:ClearAllPoints()
            pCol:SetPoint("TOPLEFT", 0, 0)
            pCol:SetSize(CONTENT_W, CONTENT_H)
        else
            armoryHostMode = "wardrobe"
            if armorySubTab == "collections" then
                armorySubTab = "codex"
            end
        end
    end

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
                    local codexSub
                    if rec.originType == "baseline" then
                        codexSub = string.format(L["自 Lv.%d 起建档追踪"], rec.firstLevel or 1)
                    elseif rec.originType == "loot" then
                        codexSub = string.format(L["Lv.%d 入手于 %s"], rec.firstLevel or 1, rec.firstZone or L["艾泽拉斯"])
                    else
                        codexSub = string.format(L["Lv.%d 披挂于 %s"], rec.firstLevel or 1, rec.firstZone or L["艾泽拉斯"])
                    end
                    table.insert(list, {
                        itemId = rec.itemId,
                        name = rec.name,
                        link = rec.link,
                        icon = rec.icon,
                        quality = rec.quality,
                        subText = codexSub,
                    })
                end
            end
        end

        self.itemHint:SetText(L["悬停看属性"])
        local iy = 0
        for idx, it in ipairs(list) do
            local row = self.itemPool[idx]
            if not row then
                row = CreateFrame("Button", nil, self.itemScroll.content)
                row:SetSize(472, 34)
                C.ApplyBox(row, { 0.10, 0.088, 0.075, 0.88 }, { 0.30, 0.24, 0.16, 0.65 }, 1)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(22, 22)
                row.icon:SetPoint("LEFT", 7, 0)
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.name:SetPoint("TOPLEFT", 35, -5)
                row.name:SetWidth(424)
                row.name:SetJustifyH("LEFT")
                row.name:SetWordWrap(false)
                row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.sub:SetPoint("TOPLEFT", 35, -19)
                row.sub:SetWidth(424)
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
                ShowGearTooltip(s, it.link, { L["★ ForeverTale · 兵器谱已收录"] })
            end)
            row:SetScript("OnLeave", function(s)
                s:SetBackdropBorderColor(0.30, 0.24, 0.16, 0.65)
                if GameTooltip then GameTooltip:Hide() end
            end)
            local itemLinkSnap = it.link
            row:SetScript("OnClick", function()
                if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() and itemLinkSnap and itemLinkSnap ~= "" and AC.DeepData then
                    AC.DeepData.TryInsertChatLink(itemLinkSnap)
                elseif AC.DeepData and itemLinkSnap and itemLinkSnap ~= "" then
                    AC.DeepData.TryDressUp(itemLinkSnap, 0)
                end
            end)
            row:Show()
            iy = iy + 38
        end
        if #list == 0 then
            local empty = self.itemPool[1]
            if not empty then
                empty = CreateFrame("Frame", nil, self.itemScroll.content)
                empty:SetSize(472, 42)
                empty.name = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                empty.name:SetPoint("TOPLEFT", 8, -8)
                empty.name:SetWidth(454)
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
        local data = AC.Armory.GetSummary(AC.GetSelectedCharKey())

        local wPct = data.weaponTotal > 0 and math.floor((data.weaponCollected / data.weaponTotal) * 100 + 0.5) or 0
        local aPct = data.armorTotal > 0 and math.floor((data.armorCollected / data.armorTotal) * 100 + 0.5) or 0
        self.kpis.weapon:SetData(
            data.weaponTotal > 0 and string.format("%d / %d", data.weaponCollected, data.weaponTotal) or "--",
            string.format(L["武器收集率 %d%%"], wPct)
        )
        if data.armorTotal > 0 then
            self.kpis.armor:SetData(
                string.format("%d / %d", data.armorCollected, data.armorTotal),
                string.format(L["护甲收集率 %d%%"], aPct)
            )
        else
            local armorOwned = 0
            for _, rec in ipairs(data.lifetimeList or {}) do
                if not rec.isWeapon then armorOwned = armorOwned + 1 end
            end
            self.kpis.armor:SetData(
                string.format(L["%d 件实穿"], armorOwned),
                L["随身护甲建档统计"]
            )
        end
        local qc = data.qualityCounts or {}
        self.kpis.owned:SetData(
            string.format(L["%d 件"], data.totalOwned or 0),
            string.format(L["紫%d · 蓝%d · 绿%d"], qc[4] or 0, qc[3] or 0, qc[2] or 0)
        )
        if data.topWeapon then
            self.kpis.bestWep:SetData(
                data.topWeapon.name or L["武器"],
                string.format(L["%s · 斩 %d"], AC.FormatShortDuration(data.topWeapon.equippedSec or 0), data.topWeapon.killsWith or 0)
            )
        else
            self.kpis.bestWep:SetData(L["记录中"], L["装备武器后自动累计"])
        end

        local isColOnly = (armoryHostMode == "collections")
        for _, kc in pairs(self.kpis) do kc:SetShown(not isColOnly) end
        for k, b in pairs(self.subBtns) do
            b:SetShown(not isColOnly)
            b:SetActive(k == armorySubTab)
        end
        for k, p in pairs(self.subPanels) do p:SetShown(k == armorySubTab) end
        self.filterBar:SetShown((not isColOnly) and (armorySubTab == "codex"))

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
                    row = C.CreateHorizontalBarRow(self.catScroll.content, 298, false)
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
                    row = CreateFrame("Button", nil, self.lifeScroll.content)
                    row:SetSize(CONTENT_W - 36, 44)
                    C.ApplyBox(row, { 0.10, 0.088, 0.075, 0.88 }, { 0.30, 0.24, 0.16, 0.62 }, 1)
                    row.icon = row:CreateTexture(nil, "ARTWORK")
                    row.icon:SetSize(26, 26)
                    row.icon:SetPoint("LEFT", 8, 0)
                    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.name:SetPoint("TOPLEFT", 42, -6)
                    row.name:SetWidth(340)
                    row.name:SetJustifyH("LEFT")
                    row.name:SetWordWrap(false)
                    row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.sub:SetPoint("TOPLEFT", 42, -25)
                    row.sub:SetWidth(360)
                    row.sub:SetJustifyH("LEFT")
                    row.sub:SetWordWrap(false)
                    row.sub:SetTextColor(0.62, 0.58, 0.50)
                    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.right:SetPoint("TOPRIGHT", -10, -7)
                    row.right:SetTextColor(0.95, 0.80, 0.42)
                    row.right2 = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.right2:SetPoint("BOTTOMRIGHT", -10, 7)
                    row.right2:SetTextColor(0.50, 0.88, 0.82)
                    self.lifePool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -ly)
                row.icon:SetTexture(rec.icon or "Interface\\Icons\\INV_Sword_04")
                local r, g, b = AC.Armory.GetQualityColor(rec.quality)
                local slotLbl = (rec.equipType and rec.equipType ~= "") and L[rec.equipType] or (AC.Armory.GetSlotLabel and AC.Armory.GetSlotLabel(rec.slotName, rec.slotId) or (rec.slotName or ""))
                local isWornNow = data.isLive and AC.Armory.IsItemEquipped and AC.Armory.IsItemEquipped(rec.itemId)
                local wornTag = isWornNow and ("  |cFF4ADE80" .. L["佩戴中"] .. "|r") or ""
                row.name:SetText(string.format("%d. %s  [%s]%s", idx, rec.name or L["装备"], slotLbl, wornTag))
                row.name:SetTextColor(r, g, b)

                local minLv = rec.minLevel or rec.firstLevel or 1
                local maxLv = rec.maxLevel or rec.firstLevel or 1
                local originSub, originTip
                if rec.originType == "baseline" then
                    originSub = string.format(L["建档时已在身（自 Lv.%d 起追踪） · 伴随 Lv.%d–%d"],
                        rec.firstLevel or minLv, minLv, maxLv)
                    originTip = string.format(L["建档追踪起点：Lv.%d（安装插件前已佩戴）"], rec.firstLevel or minLv)
                elseif rec.originType == "loot" then
                    originSub = string.format(L["Lv.%d 入手于 %s · 伴随等级 Lv.%d–%d"],
                        rec.firstLevel or minLv, rec.firstZone or L["艾泽拉斯"], minLv, maxLv)
                    originTip = string.format(L["入手地点：Lv.%d · %s"], rec.firstLevel or minLv, rec.firstZone or L["艾泽拉斯"])
                else
                    originSub = string.format(L["Lv.%d 披挂于 %s · 伴随等级 Lv.%d–%d"],
                        rec.firstLevel or minLv, rec.firstZone or L["艾泽拉斯"], minLv, maxLv)
                    originTip = string.format(L["首次佩戴：Lv.%d · %s"], rec.firstLevel or minLv, rec.firstZone or L["艾泽拉斯"])
                end
                row.sub:SetText(originSub)
                row.right:SetText(L["陪伴 "] .. AC.FormatDuration(rec.equippedSec or 0))
                row.right2:SetText(string.format(L["并肩击败 %d 敌手"], rec.killsWith or 0))
                row:SetScript("OnEnter", function(s)
                    s:SetBackdropBorderColor(0.86, 0.68, 0.30, 0.95)
                    ShowGearTooltip(s, rec.link, {
                        string.format(L["★ 陪伴时长：%s · 并肩击败 %d 敌手"], AC.FormatDuration(rec.equippedSec or 0), rec.killsWith or 0),
                        originTip,
                    })
                end)
                row:SetScript("OnLeave", function(s)
                    s:SetBackdropBorderColor(0.30, 0.24, 0.16, 0.62)
                    if GameTooltip then GameTooltip:Hide() end
                end)
                local targetSlotId = rec.slotId
                local targetSlotName = slotLbl
                row:SetScript("OnClick", function()
                    if AC.Drill then
                        AC.Drill.Push("slot_lineage", { slotId = targetSlotId }, targetSlotName .. L["进化链"])
                    end
                end)
                row:Show()
                ly = ly + 48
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
                    row = CreateFrame("Button", nil, self.histScroll.content)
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
                row.top:SetText(h.unequipped and string.format(L["[%s] 卸下 %s"], slotLbl, h.prevName or "")
                    or string.format(L["[%s] 换上 %s"], slotLbl, h.name or L["新装备"]))
                row.top:SetTextColor(r, g, b)
                local prevDesc = (not h.unequipped and h.prevName and h.prevName ~= "")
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
                local targetSlotId = h.slotId
                local targetSlotName = slotLbl
                row:SetScript("OnClick", function()
                    if AC.Drill then
                        AC.Drill.Push("slot_lineage", { slotId = targetSlotId }, targetSlotName .. L["进化链"])
                    end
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
            local prof = AC.Profile and AC.Profile.GetSummary(AC.GetSelectedCharKey()) or nil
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
                    row = CreateFrame("Frame", nil, self.colScroll.content)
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
-- VIEW 5: 生涯档案 (v1.1.0 — Azeroth Life Chronicle, 30-Boss Wall, Rep/Prof & Stats)
-- ----------------------------------------------------------------------------
-- Profile / Boss Wall / Companions / Reputation view lives in UI/Views/ClassicProfileView.lua
Classic.InspectChallengeInCatalog = InspectChallengeInCatalog
Classic.BuildCatalogView = BuildCatalogView
Classic.BuildJourneyView = BuildJourneyView
Classic.BuildGoldView = BuildGoldView
Classic.BuildArmoryView = BuildArmoryView
