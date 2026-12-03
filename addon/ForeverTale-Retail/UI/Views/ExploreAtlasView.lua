-- ForeverTale: Chapter 6 — Zoomable Native Blizzard Retail Atlas & Achievements Hub (854x600)
-- Accordion sub-views: "atlas" (实景热力地图) | "achieve_hub" (探索雷达与成就)
-- Zero idle OnUpdate (drag-only panning); real C_Map.GetMapArtLayers tiles + 3 lenses (Explore / Footprint / Death).

local _, AT = ...
local L = AT.L
local UI = AT.UI
local VV = AT.VisualViews

UI.RegisterChapter("explore", function(parent)
    local Charts = AT.Charts
    local Atlas = AT.RetailAtlas
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)
    p.subMode = "atlas"
    p.presetKey = "current"
    p.lensMode = "explore" -- "explore" | "footprint" | "death"
    p.zoomZone = nil       -- when non-nil, renders single-zone tiles + exact (x, y) outdoor death coords
    p.selectedZone = nil

    local atlasHost = CreateFrame("Frame", nil, p); atlasHost:SetAllPoints(p)
    local achHost   = CreateFrame("Frame", nil, p); achHost:SetAllPoints(p); achHost:Hide()

    -- ========================================================================
    -- SUB-VIEW 1: 实景可缩放热力地图 (atlas — 854 x 600)
    -- ========================================================================
    local MAP_W, MAP_H = 564, 380
    local BASE_W, BASE_H = MAP_W - 4, MAP_H - 4
    local mapZoom = 1.0
    local panX, panY = 0, 0

    local function ResetTransform()
        mapZoom = 1.0
        panX, panY = 0, 0
    end

    -- Top Control Bar: Continent Presets + 3 Lenses
    p.presetBtns = {}
    local px = 0
    for _, pr in ipairs(Atlas.CONTINENT_PRESETS) do
        local w = pr.key == "world" and 48 or 66
        local b = Charts.CreatePillButton(atlasHost, pr.label, w, 24, function()
            p.presetKey = pr.key
            p.zoomZone = nil
            p.selectedZone = nil
            ResetTransform()
            p:Refresh(AT.GetCharacter())
        end)
        b:SetPoint("TOPLEFT", px, 0)
        p.presetBtns[pr.key] = b
        px = px + w + 4
    end

    local lensSpecs = {
        { key = "explore",   label = "★ 探索制霸", w = 86 },
        { key = "footprint", label = "足迹热力",   w = 72 },
        { key = "death",     label = "野外阵亡",   w = 72 },
    }
    p.lensBtns = {}
    local lx = 854
    for i = #lensSpecs, 1, -1 do
        local ls = lensSpecs[i]
        lx = lx - ls.w
        local b = Charts.CreatePillButton(atlasHost, ls.label, ls.w, 24, function()
            p.lensMode = ls.key
            p:Refresh(AT.GetCharacter())
        end)
        b:SetPoint("TOPLEFT", lx, 0)
        p.lensBtns[ls.key] = b
        lx = lx - 4
    end

    -- Left Top Map Frame (564 x 380)
    local mapFrame = Charts.CreateCard(atlasHost, MAP_W, MAP_H, Charts.COLORS.borderGold)
    mapFrame:SetPoint("TOPLEFT", 0, -32)

    local mapCanvas = CreateFrame("Frame", nil, mapFrame)
    mapCanvas:SetPoint("TOPLEFT", 2, -2)
    mapCanvas:SetSize(BASE_W, BASE_H)
    mapCanvas:EnableMouse(true)
    if type(mapCanvas.EnableMouseWheel) == "function" then mapCanvas:EnableMouseWheel(true) end
    if type(mapCanvas.SetClipsChildren) == "function" then mapCanvas:SetClipsChildren(true) end

    local mapLayer = CreateFrame("Frame", nil, mapCanvas)
    mapLayer:SetPoint("TOPLEFT", mapCanvas, "TOPLEFT", 0, 0)
    mapLayer:SetSize(BASE_W, BASE_H)
    p.mapLayer = mapLayer

    local mapBg = mapLayer:CreateTexture(nil, "BACKGROUND")
    mapBg:SetAllPoints(mapLayer)
    mapBg:SetColorTexture(0.055, 0.050, 0.045, 1.0)

    p.tilePool = {}
    p.zonePool = {}
    p.deathDotPool = {}

    local function ClampPan(lw, lh)
        panX = math.max(0, math.min(math.max(0, lw - BASE_W), panX))
        panY = math.max(0, math.min(math.max(0, lh - BASE_H), panY))
    end

    local function ApplyLayerTransform()
        local lw, lh = BASE_W * mapZoom, BASE_H * mapZoom
        ClampPan(lw, lh)
        mapLayer:SetSize(lw, lh)
        mapLayer:ClearAllPoints()
        mapLayer:SetPoint("TOPLEFT", mapCanvas, "TOPLEFT", -panX, panY)
        if p.zoomBadge then p.zoomBadge:SetText(string.format("%d%%", math.floor(mapZoom * 100 + 0.5))) end
        return lw, lh
    end

    local function SetMapZoom(nextZoom, pivotX, pivotY)
        local oldZoom = mapZoom
        local nz = math.max(1.0, math.min(3.0, tonumber(nextZoom) or 1.0))
        if nz < 1.04 then nz = 1.0 end
        local mx = pivotX or (BASE_W * 0.5)
        local my = pivotY or (BASE_H * 0.5)
        local u = (mx + panX) / math.max(1, BASE_W * oldZoom)
        local vp = (my + panY) / math.max(1, BASE_H * oldZoom)
        mapZoom = nz
        if mapZoom <= 1.001 then
            panX, panY = 0, 0
        else
            panX = u * (BASE_W * mapZoom) - mx
            panY = vp * (BASE_H * mapZoom) - my
        end
        ApplyLayerTransform()
        p:Refresh(AT.GetCharacter())
    end

    mapCanvas:SetScript("OnMouseWheel", function(self, delta)
        local mx, my = BASE_W * 0.5, BASE_H * 0.5
        if type(GetCursorPosition) == "function" and type(self.GetEffectiveScale) == "function"
            and type(self.GetLeft) == "function" and type(self.GetTop) == "function" then
            local cx, cy = GetCursorPosition()
            local sc = self:GetEffectiveScale() or 1
            local lf, tp = self:GetLeft(), self:GetTop()
            if cx and cy and sc > 0 and lf and tp then
                mx = math.max(0, math.min(BASE_W, (cx / sc) - lf))
                my = math.max(0, math.min(BASE_H, tp - (cy / sc)))
            end
        end
        SetMapZoom(mapZoom + ((delta and delta > 0) and 0.35 or -0.35), mx, my)
    end)

    -- Drag-only OnUpdate pan (zero idle CPU!)
    local dragStartX, dragStartY, dragPanX, dragPanY = nil, nil, 0, 0
    local function StopPan()
        dragStartX = nil
        mapCanvas:SetScript("OnUpdate", nil)
    end
    mapCanvas:SetScript("OnMouseDown", function(self, btn)
        if btn == "RightButton" then
            if p.zoomZone then
                p.zoomZone = nil
                ResetTransform()
                p:Refresh(AT.GetCharacter())
            elseif mapZoom > 1.01 then
                SetMapZoom(1.0)
            end
            return
        end
        if btn == "LeftButton" and mapZoom > 1.01 and type(GetCursorPosition) == "function" then
            local cx, cy = GetCursorPosition()
            local sc = (type(self.GetEffectiveScale) == "function" and self:GetEffectiveScale()) or 1
            if cx and cy and sc > 0 then
                dragStartX, dragStartY = cx / sc, cy / sc
                dragPanX, dragPanY = panX, panY
                self:SetScript("OnUpdate", function(s)
                    if not dragStartX then s:SetScript("OnUpdate", nil); return end
                    local ncx, ncy = GetCursorPosition()
                    local nsc = (type(s.GetEffectiveScale) == "function" and s:GetEffectiveScale()) or 1
                    if ncx and ncy and nsc > 0 then
                        panX = dragPanX - ((ncx / nsc) - dragStartX)
                        panY = dragPanY + ((ncy / nsc) - dragStartY)
                        ApplyLayerTransform()
                    end
                end)
            end
        end
    end)
    mapCanvas:SetScript("OnMouseUp", StopPan)
    mapCanvas:SetScript("OnHide", StopPan)

    -- Floating Map Zoom HUD inside mapFrame
    local mapHud = CreateFrame("Frame", nil, mapFrame)
    mapHud:SetPoint("BOTTOMLEFT", 6, 6)
    mapHud:SetPoint("BOTTOMRIGHT", -6, 6)
    mapHud:SetHeight(24)
    mapHud:SetFrameLevel(mapCanvas:GetFrameLevel() + 12)

    p.mapBackBtn = Charts.CreatePillButton(mapHud, "< 返回大陆", 78, 22, function()
        p.zoomZone = nil; ResetTransform(); p:Refresh(AT.GetCharacter())
    end, true)
    p.mapBackBtn:SetPoint("LEFT", 0, 0)
    p.mapBackBtn:Hide()

    p.mapCaption = mapHud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.mapCaption:SetPoint("LEFT", 86, 0)
    p.mapCaption:SetTextColor(0.96, 0.86, 0.56)

    local btnReset = Charts.CreatePillButton(mapHud, "还原", 42, 22, function() SetMapZoom(1.0) end)
    btnReset:SetPoint("RIGHT", 0, 0)
    local btnPlus = Charts.CreatePillButton(mapHud, "+", 22, 22, function() SetMapZoom(mapZoom + 0.4) end)
    btnPlus:SetPoint("RIGHT", btnReset, "LEFT", -4, 0)
    p.zoomBadge = mapHud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.zoomBadge:SetPoint("RIGHT", btnPlus, "LEFT", -6, 0)
    p.zoomBadge:SetText("100%")
    p.zoomBadge:SetTextColor(0.48, 0.90, 0.86)
    local btnMinus = Charts.CreatePillButton(mapHud, "-", 22, 22, function() SetMapZoom(mapZoom - 0.4) end)
    btnMinus:SetPoint("RIGHT", p.zoomBadge, "LEFT", -6, 0)

    -- Left Bottom: 4 Summary Metrics + Map Hint (564 x 178)
    local sumCard = Charts.CreateCard(atlasHost, 564, 178, Charts.COLORS.borderSubtle)
    sumCard:SetPoint("TOPLEFT", 0, -422)
    UI.AddCardHeader(sumCard, "当前大陆地理与足迹概览", "滚轮缩放 100%-300% · 左键拖拽 · 右键还原")

    p.atlasKpis = {}
    local akTitles = { "本大陆已制霸", "探索缺口区域", "留有足迹区域", "已记野外阵亡" }
    local akColors = { Charts.COLORS.textGreen, Charts.COLORS.textGold, Charts.COLORS.textTeal, Charts.COLORS.textRed }
    for i = 1, 4 do
        local box = Charts.CreateCard(sumCard, 130, 74, Charts.COLORS.borderSubtle)
        box:SetPoint("TOPLEFT", 12 + (i - 1) * 137, -36)
        box.t = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        box.t:SetPoint("TOP", 0, -9)
        box.t:SetText(akTitles[i])
        box.t:SetTextColor(0.64, 0.58, 0.48)
        box.v = box:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        box.v:SetPoint("CENTER", 0, -4)
        box.v:SetTextColor(akColors[i][1], akColors[i][2], akColors[i][3])
        p.atlasKpis[i] = box
    end

    p.atlasLegend = sumCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.atlasLegend:SetPoint("BOTTOMLEFT", 12, 16)
    p.atlasLegend:SetWidth(540)
    p.atlasLegend:SetJustifyH("LEFT")
    p.atlasLegend:SetWordWrap(true)
    p.atlasLegend:SetTextColor(0.72, 0.68, 0.58)

    -- Right Column: Selected Zone Dossier (280 x 568)
    local zoneCard = Charts.CreateCard(atlasHost, 280, 568, Charts.COLORS.borderGold)
    zoneCard:SetPoint("TOPLEFT", 574, -32)
    UI.AddCardHeader(zoneCard, "选中区域详情")

    p.zdName = zoneCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    p.zdName:SetPoint("TOPLEFT", 12, -36)
    p.zdName:SetWidth(256)
    p.zdName:SetJustifyH("LEFT")
    p.zdName:SetWordWrap(false)
    p.zdName:SetTextColor(0.98, 0.84, 0.46)

    p.zdStatus = zoneCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.zdStatus:SetPoint("TOPLEFT", 12, -62)
    p.zdStatus:SetWidth(256)
    p.zdStatus:SetJustifyH("LEFT")
    p.zdStatus:SetWordWrap(true)
    p.zdStatus:SetTextColor(0.48, 0.90, 0.86)

    p.zdBtnZoom = Charts.CreatePillButton(zoneCard, "★ 放大单图热力视图", 256, 26, function()
        if p.selectedZone then
            p.zoomZone = p.selectedZone
            ResetTransform()
            p:Refresh(AT.GetCharacter())
        end
    end, true)
    p.zdBtnZoom:SetPoint("TOPLEFT", 12, -108)

    local missHdr = zoneCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    missHdr:SetPoint("TOPLEFT", 12, -148)
    missHdr:SetText("区域探索缺口 / 阵亡记录")
    missHdr:SetTextColor(0.94, 0.80, 0.48)

    p.zdLines = {}
    for i = 1, 12 do
        local ln = zoneCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ln:SetPoint("TOPLEFT", 12, -174 - (i - 1) * 24)
        ln:SetWidth(256)
        ln:SetJustifyH("LEFT")
        ln:SetWordWrap(false)
        ln:SetTextColor(0.86, 0.82, 0.74)
        p.zdLines[i] = ln
    end

    local btnOpp = Charts.CreatePillButton(zoneCard, "★ 即将达成成就机会榜 >", 256, 28, function()
        UI.OpenDrilldown("explore_achieve", { mode = "maps_near" })
    end, true)
    btnOpp:SetPoint("BOTTOMLEFT", 12, 48)

    local btnHonors = Charts.CreatePillButton(zoneCard, "荣誉墙与头衔衣柜 >", 256, 26, function()
        UI.OpenDrilldown("explore_honors")
    end)
    btnHonors:SetPoint("BOTTOMLEFT", 12, 14)

    -- ========================================================================
    -- SUB-VIEW 2: 探索雷达与成就 (achieve_hub — 854 x 600)
    -- ========================================================================
    p.achStrip = UI.CreateTopStrip(achHost)

    p.achKpis = {}
    local akClickFns = {
        function() UI.OpenDrilldown("explore_achieve", { mode = "near_all" }) end,
        function() UI.OpenDrilldown("explore_achieve", { mode = "maps_near" }) end,
        function() UI.SelectTab("explore", "atlas") end,
        function() UI.OpenDrilldown("explore_honors") end,
    }
    for i = 1, 4 do
        local kc = Charts.CreateCard(achHost, 207, 74, Charts.COLORS.borderSubtle)
        kc:SetPoint("TOPLEFT", (i - 1) * 215, -40)
        kc.t = kc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        kc.t:SetPoint("TOPLEFT", 12, -8)
        kc.t:SetTextColor(0.68, 0.62, 0.52)
        kc.v = kc:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        kc.v:SetPoint("TOPLEFT", 12, -26)
        kc.s = kc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        kc.s:SetPoint("BOTTOMLEFT", 12, 8)
        kc.s:SetWidth(184)
        kc.s:SetJustifyH("LEFT")
        kc.s:SetWordWrap(false)
        kc.s:SetTextColor(0.58, 0.52, 0.44)
        UI.MakeClickable(kc, akClickFns[i])
        p.achKpis[i] = kc
    end

    local catCard = Charts.CreateCard(achHost, 456, 478, Charts.COLORS.borderSubtle)
    catCard:SetPoint("TOPLEFT", 0, -122)
    UI.AddCardHeader(catCard, "全成就大类进度", "点击任意分类看缺口 >")

    p.radarBanner = Charts.CreateCard(catCard, 436, 56, Charts.COLORS.borderTeal)
    p.radarBanner:SetPoint("TOPLEFT", 10, -34)
    p.radarBanner:SetBackdropColor(0.08, 0.16, 0.16, 0.92)
    p.radarTxt = p.radarBanner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.radarTxt:SetPoint("TOPLEFT", 10, -8)
    p.radarTxt:SetWidth(416)
    p.radarTxt:SetJustifyH("LEFT")
    p.radarTxt:SetWordWrap(true)
    p.radarTxt:SetTextColor(0.55, 0.94, 0.90)

    p.catBars = {}
    for i = 1, 8 do
        local bar = Charts.CreateHorizontalBarRow(catCard, 436, false)
        bar:SetPoint("TOPLEFT", 10, -100 - (i - 1) * 45)
        bar:SetScript("OnClick", function(s)
            if s._catID then UI.OpenDrilldown("explore_achieve", { mode = "cat", catID = s._catID, catLabel = s._catLabel }) end
        end)
        p.catBars[i] = bar
    end

    local pinCard = Charts.CreateCard(achHost, 388, 478, Charts.COLORS.borderGold)
    pinCard:SetPoint("TOPLEFT", 466, -122)
    UI.AddCardHeader(pinCard, "自定义钉选成就墙")

    local pinAddBtn = Charts.CreatePillButton(pinCard, "+ 钉选成就 ID", 96, 22, UI.ShowPinAchievementPopup, true)
    pinAddBtn:SetPoint("TOPRIGHT", -10, -6)

    p.pinRows = {}
    for i = 1, 7 do
        local row = CreateFrame("Button", nil, pinCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(368, 54)
        row:SetPoint("TOPLEFT", 10, -36 - (i - 1) * 60)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.ico = Charts.CreateIconSlot(row, 36)
        row.ico:SetPoint("LEFT", 8, 0)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.name:SetPoint("TOPLEFT", 52, -8)
        row.name:SetWidth(250)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.sub:SetPoint("BOTTOMLEFT", 52, 8)
        row.sub:SetTextColor(0.48, 0.90, 0.86)

        row.unpin = Charts.CreatePillButton(row, "×", 22, 22, nil)
        row.unpin:SetPoint("RIGHT", -8, 0)

        row:SetScript("OnEnter", function(s)
            if s._achID then UI.ShowAchievementTooltip(s, s._achID, nil, "ANCHOR_LEFT") end
        end)
        row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        p.pinRows[i] = row
    end
    p.pinEmpty = pinCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.pinEmpty:SetPoint("CENTER", 0, 0)
    p.pinEmpty:SetWidth(320)
    p.pinEmpty:SetText("点击右上角「+ 钉选成就 ID」追踪任意关注的成就")
    p.pinEmpty:SetTextColor(0.58, 0.52, 0.44)

    function p:SetSubMode(mode)
        self.subMode = mode or "atlas"
        atlasHost:SetShown(self.subMode == "atlas")
        achHost:SetShown(self.subMode == "achieve_hub")
    end

    local function RenderMapTiles(uiMapID, lw, lh)
        VV.ClearPool(p.tilePool)
        local td = Atlas.GetMapTiles(uiMapID)
        if not td then return false end
        local sx = lw / td.layerWidth
        local sy = lh / td.layerHeight
        local idx = 1
        for r = 1, td.rows do
            for col = 1, td.cols do
                local texFile = td.textures[idx]
                if texFile then
                    local t = p.tilePool[idx]
                    if not t then
                        t = mapLayer:CreateTexture(nil, "BORDER")
                        p.tilePool[idx] = t
                    end
                    local rawW = math.min(td.tileWidth, td.layerWidth - (col - 1) * td.tileWidth)
                    local rawH = math.min(td.tileHeight, td.layerHeight - (r - 1) * td.tileHeight)
                    t:ClearAllPoints()
                    t:SetPoint("TOPLEFT", mapLayer, "TOPLEFT", (col - 1) * td.tileWidth * sx, -(r - 1) * td.tileHeight * sy)
                    t:SetSize(math.max(1, rawW * sx + 0.6), math.max(1, rawH * sy + 0.6))
                    t:SetTexture(texFile)
                    t:Show()
                end
                idx = idx + 1
            end
        end
        return true
    end

    function p:Refresh(c)
        c = c or AT.GetCharacter()
        if not c then return end

        if self.subMode == "atlas" then
            for k, b in pairs(p.presetBtns) do VV.SetPillActive(b, k == p.presetKey) end
            for k, b in pairs(p.lensBtns) do VV.SetPillActive(b, k == p.lensMode) end

            local lw, lh = ApplyLayerTransform()
            local contID, contName = Atlas.ResolveMapID(p.presetKey)
            local activeMapID = (p.zoomZone and p.zoomZone.mapID) or contID
            local activeMapName = (p.zoomZone and p.zoomZone.name) or contName
            p.mapBackBtn:SetShown(p.zoomZone ~= nil)
            p.mapCaption:SetText(string.format("%s · %s", activeMapName,
                p.lensMode == "explore" and "探索制霸视角" or (p.lensMode == "footprint" and "足迹热力视角" or "野外阵亡热力视角")))

            RenderMapTiles(activeMapID, lw, lh)
            VV.ClearPool(p.zonePool)
            VV.ClearPool(p.deathDotPool)

            local zones = Atlas.GetZonesForMap(contID, c)
            local cntExp, cntGap, cntVisited, cntDeaths = 0, 0, 0, 0
            for _, z in ipairs(zones) do
                if z.explored then cntExp = cntExp + 1 elseif z.explore then cntGap = cntGap + 1 end
                if (z.dwellSec or 0) > 0 then cntVisited = cntVisited + 1 end
                cntDeaths = cntDeaths + (z.deaths or 0)
            end
            p.atlasKpis[1].v:SetText(tostring(cntExp))
            p.atlasKpis[2].v:SetText(tostring(cntGap))
            p.atlasKpis[3].v:SetText(tostring(cntVisited))
            p.atlasKpis[4].v:SetText(tostring(cntDeaths))

            if p.lensMode == "explore" then
                p.atlasLegend:SetText("◆ 探索制霸：翠绿区域为已点亮探索成就，琥珀区域存在未点亮子区域；点击任意区域在右侧核对缺口。")
            elseif p.lensMode == "footprint" then
                p.atlasLegend:SetText("◆ 足迹热力：依据每 30 秒非主城野外停留时长渲染暖金至赤红热力，越暖代表你在该地图流连越久。")
            else
                p.atlasLegend:SetText("◆ 野外阵亡：自动记录野外阵亡的精确 (x, y) 坐标；点击进入「放大单图热力视图」可定位具体阵亡热点。")
            end

            if p.zoomZone then
                -- Single-zone view: plot exact outdoor (x, y) death hotspots!
                local deaths = Atlas.GetDeathsForZone(p.zoomZone.mapID, p.zoomZone.name, c)
                for idx, d in ipairs(deaths) do
                    local dot = p.deathDotPool[idx]
                    if not dot then
                        dot = mapLayer:CreateTexture(nil, "OVERLAY")
                        dot:SetTexture(AT.DOT_TEXTURE)
                        p.deathDotPool[idx] = dot
                    end
                    local sz = math.max(18, math.floor(24 * mapZoom))
                    dot:SetSize(sz, sz)
                    dot:ClearAllPoints()
                    dot:SetPoint("CENTER", mapLayer, "TOPLEFT", (d.x or 0.5) * lw, -(d.y or 0.5) * lh)
                    dot:SetVertexColor(0.96, 0.24, 0.24, 0.72)
                    dot:Show()
                end
            else
                -- Continent view: draw interactive zone overlays
                for i, z in ipairs(zones) do
                    local zb = p.zonePool[i]
                    if not zb then
                        zb = CreateFrame("Button", nil, mapLayer, BackdropTemplateMixin and "BackdropTemplate" or nil)
                        Charts.ApplyBox(zb, { 0.1, 0.1, 0.1, 0.25 }, { 0.9, 0.8, 0.4, 0.45 }, 1)
                        zb.lbl = zb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        zb.lbl:SetPoint("CENTER", 0, 0)
                        zb.lbl:SetJustifyH("CENTER")
                        p.zonePool[i] = zb
                    end
                    local x = z.minX * lw
                    local y = -z.minY * lh
                    local zw = math.max(36, (z.maxX - z.minX) * lw)
                    local zh = math.max(22, (z.maxY - z.minY) * lh)
                    zb:ClearAllPoints()
                    zb:SetPoint("TOPLEFT", mapLayer, "TOPLEFT", x, y)
                    zb:SetSize(zw, zh)

                    local r, g, b, a = 0.22, 0.20, 0.16, 0.20
                    local br, bg, bb = 0.55, 0.48, 0.34
                    if p.lensMode == "explore" then
                        if z.explored then
                            r, g, b, a = 0.14, 0.72, 0.44, 0.34
                            br, bg, bb = 0.42, 0.92, 0.62
                        elseif z.explore then
                            r, g, b, a = 0.84, 0.58, 0.16, 0.32
                            br, bg, bb = 0.96, 0.78, 0.34
                        end
                    elseif p.lensMode == "footprint" then
                        if z.footprintHeat > 0 then
                            r, g, b, a = 0.96, 0.68 - z.footprintHeat * 0.42, 0.14, 0.18 + z.footprintHeat * 0.44
                            br, bg, bb = 1.0, 0.78, 0.30
                        end
                    elseif p.lensMode == "death" then
                        if z.deathHeat > 0 then
                            r, g, b, a = 0.92, 0.18, 0.18, 0.22 + z.deathHeat * 0.46
                            br, bg, bb = 1.0, 0.38, 0.38
                        end
                    end
                    local isSel = (p.selectedZone and p.selectedZone.mapID == z.mapID)
                    zb:SetBackdropColor(r, g, b, a)
                    zb:SetBackdropBorderColor(isSel and 1.0 or br, isSel and 0.88 or bg, isSel and 0.40 or bb, isSel and 1.0 or 0.72)
                    zb.lbl:SetText(AT.TruncateUTF8(z.name, 6))
                    zb.lbl:SetTextColor(1.0, 0.95, 0.82)
                    zb:SetScript("OnClick", function()
                        p.selectedZone = z
                        p:Refresh(AT.GetCharacter())
                    end)
                    zb:Show()
                end
            end

            -- Right Zone Dossier
            local sel = p.zoomZone or p.selectedZone or zones[1]
            p.selectedZone = sel
            if sel then
                p.zdName:SetText(sel.name or activeMapName)
                local expTxt = sel.explored and (UI.CHECK_ICON .. " 探索已制霸")
                    or (sel.explore and string.format("探索进度：%d / %d", sel.exploreCur or 0, sel.exploreMax or 1) or "探索状态：未关联成就")
                p.zdStatus:SetText(string.format("%s\n累计足迹：%s · 野外阵亡：%d 次",
                    expTxt, AT.FormatDuration(sel.dwellSec or 0), sel.deaths or 0))
                p.zdBtnZoom:SetShown(p.zoomZone == nil)

                local lines = {}
                if sel.missing and #sel.missing > 0 then
                    table.insert(lines, "|cFFF0CB7E缺失子区域：|r")
                    for _, m in ipairs(sel.missing) do table.insert(lines, "○ " .. m) end
                elseif sel.explored then
                    table.insert(lines, "|cFF73E69A该区域所有探索点均已点亮！|r")
                end
                local dz = Atlas.GetDeathsForZone(sel.mapID, sel.name, c)
                if #dz > 0 then
                    table.insert(lines, "|cFFEB7575近期野外阵亡坐标：|r")
                    for k = 1, math.min(5, #dz) do
                        local d = dz[k]
                        table.insert(lines, string.format("· %s  (%.1f, %.1f)", d.date or "", (d.x or 0) * 100, (d.y or 0) * 100))
                    end
                end
                for i = 1, 12 do
                    local ln = p.zdLines[i]
                    if lines[i] then ln:Show(); ln:SetText(lines[i]) else ln:Hide() end
                end
            else
                p.zdName:SetText(activeMapName)
                p.zdStatus:SetText("当前大陆暂无可拆解的子区域边界数据，可切换上方其他大陆或查看成就机会榜。")
                p.zdBtnZoom:Hide()
                for i = 1, 12 do p.zdLines[i]:Hide() end
            end

        else
            local ex = c.explore or {}
            local expPct = (ex.exploreTotal or 0) > 0 and math.floor(((ex.exploreDone or 0) / ex.exploreTotal) * 100 + 0.5) or 0
            p.achStrip:SetTexts(
                "◎ 探索与成就 · 全图雷达与钉选",
                string.format("总成就 %s 点", AT.FormatNumber(ex.totalPoints or 0)),
                string.format("全图探索 %d / %d (%d%%)", ex.exploreDone or 0, ex.exploreTotal or 0, expPct)
            )

            p.achKpis[1].t:SetText("总成就点数 >")
            p.achKpis[1].v:SetText(AT.FormatNumber(ex.totalPoints or 0)); p.achKpis[1].v:SetTextColor(0.98, 0.82, 0.36)
            p.achKpis[1].s:SetText("点击查看即将达成机会榜")

            p.achKpis[2].t:SetText("全图探索成就 >")
            p.achKpis[2].v:SetText(string.format("%d / %d", ex.exploreDone or 0, ex.exploreTotal or 0)); p.achKpis[2].v:SetTextColor(0.45, 0.90, 0.61)
            p.achKpis[2].s:SetText("点击查看差 1-3 处制霸地图")

            local curRadar = AT.Life and AT.Life.GetCurrentZoneExploration and AT.Life.GetCurrentZoneExploration(c)
            p.achKpis[3].t:SetText("当前地图雷达 >")
            if curRadar then
                local miss = math.max(0, (curRadar.max or 1) - (curRadar.cur or 0))
                local zName = curRadar.zone or curRadar.achName or ""
                p.achKpis[3].v:SetText(curRadar.completed and "已制霸" or ("差 " .. miss .. " 处"))
                p.achKpis[3].v:SetTextColor(curRadar.completed and 0.45 or 0.48, curRadar.completed and 0.90 or 0.90, curRadar.completed and 0.61 or 0.86)
                p.achKpis[3].s:SetText(string.format("%s (%d/%d)", AT.TruncateUTF8(zName, 10), curRadar.cur or 0, curRadar.max or 1))
                if curRadar.completed then
                    p.radarTxt:SetText(string.format("◎ 当前所在地图「%s」已全部点亮！点击前往「实景热力地图」俯瞰全局。", zName))
                else
                    p.radarTxt:SetText(string.format("◎ 当前地图「%s」(%d/%d) 缺失子区域：%s",
                        zName, curRadar.cur or 0, curRadar.max or 1,
                        table.concat(curRadar.missing or {}, "、")))
                end
            else
                p.achKpis[3].v:SetText("实景地图")
                p.achKpis[3].v:SetTextColor(0.48, 0.90, 0.86)
                p.achKpis[3].s:SetText("点击切换至滚轮缩放地图")
                p.radarTxt:SetText("◎ 进入野外大地图后自动播报当前区域未点亮子区域；也可直接点击「实景热力地图」浏览。")
            end

            p.achKpis[4].t:SetText("荣誉墙与头衔 >")
            p.achKpis[4].v:SetText(string.format("%d 伟业 · %d 头衔", ex.featCount or 0, ex.titleCount or 0))
            p.achKpis[4].v:SetTextColor(0.78, 0.56, 0.98)
            p.achKpis[4].s:SetText("点击查看绝版荣誉与一键换头衔")

            local cats = ex.categories or {}
            local catAccents = { "green", "teal", "gold", "blue", "purple", "gold", "teal", "green" }
            for i = 1, 8 do
                local bar = p.catBars[i]
                local cat = cats[i]
                if cat then
                    bar:Show()
                    bar._catID = cat.id
                    bar._catLabel = cat.label
                    bar:SetRow(cat.label, string.format("%d/%d (%d%%)", cat.done or 0, cat.total or 0, cat.pct or 0),
                        (cat.done or 0) / math.max(1, cat.total or 1), catAccents[i])
                else
                    bar:Hide()
                end
            end

            local pinned = ex.pinned or {}
            p.pinEmpty:SetShown(#pinned == 0)
            for i = 1, 7 do
                local row = p.pinRows[i]
                local pn = pinned[i]
                if pn then
                    row:Show()
                    row._achID = pn.id
                    local icon = 236681
                    if type(GetAchievementInfo) == "function" then
                        local _, _, _, _, _, _, _, _, _, ic = AT.SafeCall(GetAchievementInfo, pn.id)
                        if ic and ic ~= 0 then icon = ic end
                    end
                    row.ico:SetIcon(icon, pn.completed and 4 or 3, pn.completed and UI.CHECK_TEX or nil)
                    row.name:SetText(AT.TruncateUTF8(pn.name or ("#" .. tostring(pn.id)), 20))
                    row.sub:SetText(pn.completed and (UI.CHECK_ICON .. " 已达成") or string.format("进度：%d / %d (%d%%)", pn.cur or 0, pn.max or 1, pn.pct or 0))
                    row.unpin:SetScript("OnClick", function()
                        AT.Life.UnpinAchievement(pn.id)
                        UI.Refresh()
                    end)
                else
                    row:Hide()
                end
            end
        end
    end

    return p
end)
