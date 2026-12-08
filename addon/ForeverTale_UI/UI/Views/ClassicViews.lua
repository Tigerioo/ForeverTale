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
local profileSubTab = "life"
local profileDeltaMode = "daily"
local profileBossFilter = "all"
local profileCompFilter = "all"
local profileRepFilter = "all"
local profileStatCatIdx = 0

function Classic.SetProfileSubTab(key)
    if key then profileSubTab = key end
end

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

    local searchBox = CreateFrame("EditBox", nil, v, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
                btn = CreateFrame("Button", nil, self.listScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
                btn.fill:SetTexture(MEDIA .. "BarGrad.tga")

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
                row = CreateFrame("Frame", nil, self.flScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
        local box = CreateFrame("Frame", nil, offWealthPanel, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
    AddCardHeader(expCard, L["单笔大额开销 TOP 8"], "")
    v.expScroll = C.CreateScrollArea(expCard, 380, 210)
    v.expScroll:SetPoint("TOPLEFT", 10, -34)
    v.expPool = {}

    v.kpis.bal:SetClickable(function()
        if AC.Drill then AC.Drill.Push("gold_ledger", { category = "all", direction = "all", resetLevel = true }, L["全部金币流水"]) end
    end, L["点击查看全部逐笔金币流水 >"])
    v.kpis.inc:SetClickable(function()
        if AC.Drill then AC.Drill.Push("gold_ledger", { category = "all", direction = "in", resetLevel = true }, L["全部收入流水"]) end
    end, L["点击查看收入明细与最大单笔收入 >"])
    v.kpis.exp:SetClickable(function()
        if AC.Drill then AC.Drill.Push("gold_ledger", { category = "all", direction = "out", resetLevel = true }, L["全部支出流水"]) end
    end, L["点击查看支出明细与大额开销 >"])
    v.kpis.net:SetClickable(function()
        if AC.Drill then AC.Drill.Push("gold_ledger", { category = "all", direction = "all", resetLevel = true }, L["全部金币流水"]) end
    end, L["点击下钻逐笔收支账本 >"])

    function v:Refresh()
        local ga = AC.Analytics.GetGoldAnalytics(AC.GetSelectedCharKey())
        self.kpis.bal:SetData(AC.FormatMoney(ga.currentCopper), ga.richestDay and (L["最富日 "] .. ga.richestDay) or L["稳步积累中"])
        self.kpis.inc:SetData("+" .. AC.FormatMoney(ga.totalIn), L["任务/拾取/售卖等"])
        self.kpis.exp:SetData("-" .. AC.FormatMoney(ga.totalOut), L["修理/训练/飞行等"])
        self.kpis.net:SetData(AC.FormatSignedMoney(ga.netCopper), (ga.netCopper or 0) >= 0 and L["收支盈余"] or L["重金投入"])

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
                row = CreateFrame("Button", nil, self.itemScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
                    row = CreateFrame("Button", nil, self.lifeScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
                    row = CreateFrame("Button", nil, self.histScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
                row.top:SetText(string.format(L["[%s] 换上 %s"], slotLbl, h.name or L["新装备"]))
                row.top:SetTextColor(r, g, b)
                local prevDesc = (h.prevName and h.prevName ~= "")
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
                    row = CreateFrame("Frame", nil, self.colScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
local function AttachKPIBadge(kpi)
    local b = CreateFrame("Frame", nil, kpi, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
        if AC.Rivals then AC.Rivals.AddManual() end
    end)
    rTargetBtn:SetPoint("LEFT", 0, 0)
    local rManualBtn = C.CreatePillButton(v.rivalActionBar, L["+ 手动记仇"], 80, 24, function()
        AC.Dialogs.ShowAddRival()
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
        local box = CreateFrame("Frame", nil, wealthCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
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

    local pvpMini = CreateFrame("Frame", nil, profCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
        self.rivalActionBar:SetShown(profileSubTab == "rivals")
        self.compFilterBar:SetShown(profileSubTab == "companions")
        for k, fb in pairs(self.compFilterBtns) do fb:SetActive(k == profileCompFilter) end
        for k, db in pairs(self.deltaBtns) do db:SetActive(k == profileDeltaMode) end

        if profileSubTab == "life" then
            self.wealthHint:SetText("")
            local lifeBarsData = {
                { label = L["累计斩怪"], val = ins.mobsKilled or 0, unit = L[" 只"], accent = "gold" },
                { label = L["食物与饮水"], val = (ins.food or 0) + (ins.healPots or 0), unit = L[" 次"], accent = "teal" },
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
                    row = CreateFrame("Frame", nil, self.lifeScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
                        card = CreateFrame("Button", nil, self.bossScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
                        card.badge = CreateFrame("Frame", nil, card, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
                        { statMap = { [st.id] = st.value }, statSnapshots = ins.statSnapshots }, st.id, profileDeltaMode) or 0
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
                    row = CreateFrame("Frame", nil, self.statScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
            local isSelfChar = (AC.GetSelectedCharKey() == AC.charKey)
            for idx, rv in ipairs(rivalList) do
                local row = self.rivalsPool[idx]
                if not row then
                    row = CreateFrame("Button", nil, self.rivalsScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
                    row.delBtn = CreateFrame("Button", nil, row, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
                    if AC.Rivals and targetRivalName then
                        AC.Rivals.Remove(targetRivalName)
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
                local empty = self.rivalsPool[1]
                if not empty then
                    empty = CreateFrame("Frame", nil, self.rivalsScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
                    self.rivalsPool[1] = empty
                end
                empty:ClearAllPoints()
                empty:SetPoint("TOPLEFT", 0, 0)
                C.ApplyBox(empty, { 0.095, 0.082, 0.072, 0.92 }, { 0.42, 0.26, 0.22, 0.72 }, 1)
                empty.name:SetText(L["江湖暂无宿敌 — 野外被敌对阵营玩家击杀后将自动收入此录"])
                empty.name:SetTextColor(0.96, 0.80, 0.48)
                empty.meta:SetText(L["也可选中敌对玩家点击右上角「+ 记目标」或输入 /ft rival <玩家名> [备注] 手动记仇。\n下次该宿敌出现在附近视野时，将触发全屏猩红高亮脉冲 + 警报横幅 + 提示音！点右上角「预览预警」可立即体验。"])
                if empty.bar then empty.bar:Hide() end
                if empty.score then empty.score:SetText("") end
                if empty.status then empty.status:SetText("") end
                if empty.delBtn then empty.delBtn:Hide() end
                empty:Show()
                ry = 98
            else
                if self.rivalsPool[1] and self.rivalsPool[1].bar then self.rivalsPool[1].bar:Show() end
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
                    row = CreateFrame("Button", nil, self.compScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
                    row.noteBtn = CreateFrame("Button", nil, row, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row.noteBtn:SetSize(24, 22)
                    row.noteBtn:SetPoint("RIGHT", -34, 0)
                    C.ApplyBox(row.noteBtn, { 0.11, 0.13, 0.12, 0.92 }, { 0.34, 0.62, 0.56, 0.80 }, 1)
                    row.noteBtn.txt = row.noteBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.noteBtn.txt:SetPoint("CENTER", 0, 0)
                    row.noteBtn.txt:SetText(L["注"])
                    row.noteBtn.txt:SetTextColor(0.56, 0.92, 0.86)
                    row.delBtn = CreateFrame("Button", nil, row, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
                    empty = CreateFrame("Frame", nil, self.compScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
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

-- ----------------------------------------------------------------------------
-- VIEW 6: 战网家族 (Auto-Shown Only When >= 2 Characters Exist)

Classic.InspectChallengeInCatalog = InspectChallengeInCatalog
Classic.BuildCatalogView = BuildCatalogView
Classic.BuildJourneyView = BuildJourneyView
Classic.BuildGoldView = BuildGoldView
Classic.BuildArmoryView = BuildArmoryView
Classic.BuildProfileView = BuildProfileView
