-- ForeverTale: View 02 — Interactive Zoomable Blizzard Atlas & Whole-Zone Heatmaps (山河行纪)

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

-- ============================================================================
-- VIEW 02: 山河行纪「暴雪原生真实地图册 · 滚轮缩放 & 全区域热力图」(Spacious 854 x 600)
-- ============================================================================
function VV.BuildAtlasJourneyView(parent, ctx, legacyFallbackBuilder)
    local C = GetC()
    local Atlas = AC.AtlasData
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local subMode = "atlas" -- "atlas" | "classic" (switched via left 2-level sidebar!)
    local viewMode = (Atlas and Atlas.GetPlayerContinent and Atlas.GetPlayerContinent()) or "EK" -- "EK" | "KAL" | "WORLD"
    local lensMode = "explore" -- "explore" | "footprint" (Quest & Time Heatmap) | "death" (Death Heatmap)
    local zoomZoneKey = nil -- when non-nil, renders Blizzard single-zone real map with exact (x, y) death points!
    local selectedZoneKey = nil

    -- Map zoom & pan state (1.0x .. 3.0x; ZERO idle OnUpdate — drag script removed on MouseUp/Hide!)
    local MAP_W, MAP_H = 582, 388
    local BASE_W, BASE_H = MAP_W - 4, MAP_H - 4
    local mapZoom = 1.0
    local panX, panY = 0, 0

    local atlasHost = CreateFrame("Frame", nil, v)
    atlasHost:SetPoint("TOPLEFT", 0, 0)
    atlasHost:SetSize(CONTENT_W, CONTENT_H)

    local classicHost = CreateFrame("Frame", nil, v)
    classicHost:SetPoint("TOPLEFT", 0, 0)
    classicHost:SetSize(CONTENT_W, CONTENT_H)
    classicHost:Hide()
    if type(legacyFallbackBuilder) == "function" then
        v.legacyView = legacyFallbackBuilder(classicHost)
    end

    local function ResetMapTransform()
        mapZoom = 1.0
        panX, panY = 0, 0
    end

    -- Top Control Strip inside atlasHost (auto-sized non-overlapping pills!)
    local contBtns = {}
    local bEK    = C.CreatePillButton(atlasHost, L["东部王国"], 74, 25, function() zoomZoneKey = nil; ResetMapTransform(); viewMode = "EK";    selectedZoneKey = nil; v:Refresh() end)
    local bKAL   = C.CreatePillButton(atlasHost, L["卡利姆多"], 74, 25, function() zoomZoneKey = nil; ResetMapTransform(); viewMode = "KAL";   selectedZoneKey = nil; v:Refresh() end)
    local bWORLD = C.CreatePillButton(atlasHost, L["全景"],     52, 25, function() zoomZoneKey = nil; ResetMapTransform(); viewMode = "WORLD"; selectedZoneKey = nil; v:Refresh() end)
    contBtns.EK, contBtns.KAL, contBtns.WORLD = bEK, bKAL, bWORLD

    local bExpLens   = C.CreatePillButton(atlasHost, L["★ 探索制霸"],       92,  25, function() zoomZoneKey = nil; ResetMapTransform(); lensMode = "explore";   v:Refresh() end, true)
    local bFpLens    = C.CreatePillButton(atlasHost, L["任务 & 足迹热力"],  116, 25, function() zoomZoneKey = nil; ResetMapTransform(); lensMode = "footprint"; v:Refresh() end)
    local bDeathLens = C.CreatePillButton(atlasHost, L["死亡修罗场"],       88,  25, function() zoomZoneKey = nil; ResetMapTransform(); lensMode = "death";     v:Refresh() end)

    local nextX = VV.LayoutPillRow({ bEK, bKAL, bWORLD }, 0, 0, 5)
    VV.LayoutPillRow({ bExpLens, bFpLens, bDeathLens }, nextX + 10, 0, 5)

    local expNavBtn = C.CreatePillButton(atlasHost, L["★ 顺路探索导航"], 114, 25, function()
        if AC.Navigator and AC.Navigator.StartExplorationChain then
            AC.Navigator.StartExplorationChain(zoomZoneKey or selectedZoneKey)
        end
    end, true)
    expNavBtn:SetPoint("TOPRIGHT", 0, 0)

    local zoomTip = atlasHost:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    zoomTip:SetPoint("RIGHT", expNavBtn, "LEFT", -8, 0)
    zoomTip:SetText(L["滚轮缩放 · 拖拽"])
    zoomTip:SetTextColor(0.58, 0.54, 0.46)

    -- Left Top (582 x 388 = exact 3:2 ratio matching Blizzard 1002x668 World Map tiles!)
    local mapFrame = C.CreateCard(atlasHost, MAP_W, MAP_H, C.COLORS.borderGold)
    mapFrame:SetPoint("TOPLEFT", 0, -34)

    local mapCanvas = CreateFrame("Frame", nil, mapFrame)
    mapCanvas:SetPoint("TOPLEFT", 2, -2)
    mapCanvas:SetSize(BASE_W, BASE_H)
    mapCanvas:EnableMouse(true)
    if type(mapCanvas.EnableMouseWheel) == "function" then
        mapCanvas:EnableMouseWheel(true)
    end
    if type(mapCanvas.SetClipsChildren) == "function" then
        mapCanvas:SetClipsChildren(true)
    end

    -- Zoomable & pannable world layer inside clipped mapCanvas
    local mapLayer = CreateFrame("Frame", nil, mapCanvas)
    mapLayer:SetPoint("TOPLEFT", mapCanvas, "TOPLEFT", 0, 0)
    mapLayer:SetSize(BASE_W, BASE_H)
    v.mapLayer = mapLayer

    local fallbackBg = mapLayer:CreateTexture(nil, "BACKGROUND")
    fallbackBg:SetAllPoints(mapLayer)
    fallbackBg:SetTexture(Atlas and Atlas.MAP_TEXTURE or "Interface\\Buttons\\WHITE8x8")

    v.mapTiles = {}
    v.heatPool = {}
    v.arcDots = {}
    v.pinPool = {}
    v.deathDotPool = {}

    local function ClampPan(lw, lh)
        local maxX = math.max(0, lw - BASE_W)
        local maxY = math.max(0, lh - BASE_H)
        panX = math.max(0, math.min(maxX, panX))
        panY = math.max(0, math.min(maxY, panY))
    end

    local function ApplyLayerTransform()
        local lw = BASE_W * mapZoom
        local lh = BASE_H * mapZoom
        ClampPan(lw, lh)
        mapLayer:SetSize(lw, lh)
        mapLayer:ClearAllPoints()
        mapLayer:SetPoint("TOPLEFT", mapCanvas, "TOPLEFT", -panX, panY)
        if v.zoomPctBtn and v.zoomPctBtn.label then
            v.zoomPctBtn.label:SetText(string.format("%d%%", math.floor(mapZoom * 100 + 0.5)))
        end
        return lw, lh
    end

    local function SetMapZoom(nextZoom, pivotX, pivotY, skipRefresh)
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
        if not skipRefresh then
            v:Refresh()
        end
    end

    -- Mouse wheel cursor-centered zoom (1.0x .. 3.0x)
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
        local step = (delta and delta > 0) and 0.35 or -0.35
        SetMapZoom(mapZoom + step, mx, my, false)
    end)

    -- Left-drag panning when zoomed in (drag-only OnUpdate, cleared immediately on MouseUp/Hide!)
    local dragStartX, dragStartY, dragPanX, dragPanY = nil, nil, 0, 0
    local function StopMapDrag()
        dragStartX = nil
        mapCanvas:SetScript("OnUpdate", nil)
    end
    mapCanvas:SetScript("OnMouseDown", function(self, btn)
        if btn == "RightButton" then
            if mapZoom > 1.01 then
                SetMapZoom(1.0, nil, nil, false)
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
                    local nx, ny = GetCursorPosition()
                    local es = (type(s.GetEffectiveScale) == "function" and s:GetEffectiveScale()) or 1
                    if nx and ny and es > 0 then
                        local dx = (nx / es) - dragStartX
                        local dy = (ny / es) - dragStartY
                        panX = dragPanX - dx
                        panY = dragPanY + dy
                        ApplyLayerTransform()
                    end
                end)
            end
        end
    end)
    mapCanvas:SetScript("OnMouseUp", StopMapDrag)
    v:SetScript("OnHide", StopMapDrag)

    -- Floating Zoom HUD Controls (Top-Right of viewport: - | 100% | +)
    local zoomOutBtn = C.CreatePillButton(mapCanvas, "-", 24, 22, function()
        SetMapZoom(mapZoom - 0.35, BASE_W * 0.5, BASE_H * 0.5, false)
    end)
    zoomOutBtn:SetPoint("TOPRIGHT", -76, -8)
    zoomOutBtn:SetFrameLevel(35)

    v.zoomPctBtn = C.CreatePillButton(mapCanvas, "100%", 44, 22, function()
        SetMapZoom(1.0, BASE_W * 0.5, BASE_H * 0.5, false)
    end)
    v.zoomPctBtn:SetPoint("TOPRIGHT", -32, -8)
    v.zoomPctBtn:SetFrameLevel(35)

    local zoomInBtn = C.CreatePillButton(mapCanvas, "+", 24, 22, function()
        SetMapZoom(mapZoom + 0.35, BASE_W * 0.5, BASE_H * 0.5, false)
    end)
    zoomInBtn:SetPoint("TOPRIGHT", -8, -8)
    zoomInBtn:SetFrameLevel(35)

    -- Floating "< 返回大陆" pill + single-zone heatmap note (visible only when zoomed into a single zone)
    local backContBtn = C.CreatePillButton(mapCanvas, L["< 返回大陆地图"], 116, 24, function()
        zoomZoneKey = nil
        ResetMapTransform()
        v:Refresh()
    end, true)
    backContBtn:SetPoint("TOPLEFT", 10, -10)
    backContBtn:SetFrameLevel(35)
    backContBtn:Hide()

    local zoomFooter = CreateFrame("Frame", nil, mapCanvas, BackdropTemplateMixin and "BackdropTemplate" or nil)
    zoomFooter:SetPoint("BOTTOMLEFT", 10, 8)
    zoomFooter:SetPoint("BOTTOMRIGHT", -10, 8)
    zoomFooter:SetHeight(24)
    zoomFooter:SetFrameLevel(35)
    C.ApplyBox(zoomFooter, { 0.05, 0.04, 0.036, 0.88 }, { 0.78, 0.30, 0.24, 0.82 }, 1)
    local zoomFooterTxt = zoomFooter:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    zoomFooterTxt:SetPoint("CENTER", 0, 0)
    zoomFooterTxt:SetWidth(540)
    zoomFooterTxt:SetJustifyH("CENTER")
    zoomFooterTxt:SetWordWrap(false)
    zoomFooterTxt:SetTextColor(0.96, 0.80, 0.72)
    zoomFooter:Hide()

    -- Left Bottom (582 x 168): Dedicated Clean Legend + Continent Summary + Top Flight Routes
    local legCard = C.CreateCard(atlasHost, MAP_W, 168, C.COLORS.borderSubtle)
    legCard:SetPoint("TOPLEFT", 0, -(MAP_H + 44))

    v.lensBanner = legCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.lensBanner:SetPoint("TOPLEFT", 12, -10)
    v.lensBanner:SetWidth(432)
    v.lensBanner:SetJustifyH("LEFT")
    v.lensBanner:SetWordWrap(false)
    v.lensBanner:SetTextColor(0.96, 0.82, 0.46)

    v.mapAuthenticity = legCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.mapAuthenticity:SetPoint("TOPRIGHT", -12, -11)
    v.mapAuthenticity:SetTextColor(0.56, 0.88, 0.84)

    v.legLine = legCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.legLine:SetPoint("TOPLEFT", 12, -34)
    v.legLine:SetWidth(558)
    v.legLine:SetJustifyH("LEFT")
    v.legLine:SetTextColor(0.84, 0.78, 0.66)

    -- Continent explore progress bar
    local pTrack = CreateFrame("Frame", nil, legCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    pTrack:SetPoint("TOPLEFT", 12, -58)
    pTrack:SetSize(558, 12)
    C.ApplyBox(pTrack, { 0.08, 0.07, 0.055, 0.96 }, { 0.44, 0.36, 0.22, 0.72 }, 1)
    v.contBarFill = pTrack:CreateTexture(nil, "OVERLAY")
    v.contBarFill:SetPoint("LEFT", 2, 0)
    v.contBarFill:SetHeight(8)
    v.contBarFill:SetColorTexture(0.94, 0.76, 0.30, 0.95)

    v.contStatLine = legCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.contStatLine:SetPoint("TOPLEFT", 12, -78)
    v.contStatLine:SetWidth(558)
    v.contStatLine:SetJustifyH("LEFT")
    v.contStatLine:SetTextColor(0.76, 0.70, 0.58)

    local flDiv = legCard:CreateTexture(nil, "ARTWORK")
    flDiv:SetPoint("TOPLEFT", 12, -102)
    flDiv:SetSize(558, 1)
    flDiv:SetColorTexture(0.42, 0.34, 0.20, 0.34)

    v.topRoutesTxt = legCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.topRoutesTxt:SetPoint("TOPLEFT", 12, -112)
    v.topRoutesTxt:SetWidth(558)
    v.topRoutesTxt:SetJustifyH("LEFT")
    v.topRoutesTxt:SetSpacing(3)
    v.topRoutesTxt:SetTextColor(0.78, 0.72, 0.62)

    -- Right Full-Height Column (260 x 566 under control strip): Selected Zone Travel Postcard + Dynamic TOP Radar
    local pc = C.CreateCard(atlasHost, 260, 336, C.COLORS.borderGold)
    pc:SetPoint("TOPLEFT", MAP_W + 12, -34)
    C.ApplyBox(pc, { 0.095, 0.080, 0.062, 0.97 }, C.COLORS.borderGold, 1)

    v.pcTitle = pc:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.pcTitle:SetPoint("TOPLEFT", 12, -11)
    v.pcTitle:SetWidth(236)
    v.pcTitle:SetJustifyH("LEFT")
    v.pcTitle:SetWordWrap(false)
    v.pcTitle:SetTextColor(0.98, 0.86, 0.56)

    v.pcSub = pc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.pcSub:SetPoint("TOPLEFT", 12, -33)
    v.pcSub:SetWidth(236)
    v.pcSub:SetJustifyH("LEFT")
    v.pcSub:SetWordWrap(false)
    v.pcSub:SetTextColor(0.54, 0.90, 0.86)

    -- Clear 2-metric truth boxes (Blizzard Official Explore vs ForeverTale Tracked Time)
    v.pcBoxExplore = CreateFrame("Frame", nil, pc, BackdropTemplateMixin and "BackdropTemplate" or nil)
    v.pcBoxExplore:SetPoint("TOPLEFT", 12, -56)
    v.pcBoxExplore:SetSize(114, 48)
    C.ApplyBox(v.pcBoxExplore, { 0.055, 0.048, 0.040, 0.92 }, { 0.38, 0.30, 0.19, 0.70 }, 1)
    local peL = v.pcBoxExplore:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    peL:SetPoint("TOPLEFT", 7, -6); peL:SetText(L["官方探索"]); peL:SetTextColor(0.58, 0.52, 0.44)
    v.pcLblLeft = peL
    v.pcValExplore = v.pcBoxExplore:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.pcValExplore:SetPoint("BOTTOMLEFT", 7, 7); v.pcValExplore:SetTextColor(0.96, 0.84, 0.52)

    v.pcBoxTime = CreateFrame("Frame", nil, pc, BackdropTemplateMixin and "BackdropTemplate" or nil)
    v.pcBoxTime:SetPoint("TOPRIGHT", -12, -56)
    v.pcBoxTime:SetSize(114, 48)
    C.ApplyBox(v.pcBoxTime, { 0.055, 0.048, 0.040, 0.92 }, { 0.38, 0.30, 0.19, 0.70 }, 1)
    local ptL = v.pcBoxTime:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ptL:SetPoint("TOPLEFT", 7, -6); ptL:SetText(L["停留时长"]); ptL:SetTextColor(0.58, 0.52, 0.44)
    v.pcLblRight = ptL
    v.pcValTime = v.pcBoxTime:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.pcValTime:SetPoint("BOTTOMLEFT", 7, 7); v.pcValTime:SetTextColor(0.54, 0.90, 0.86)

    v.pcExpHead = pc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.pcExpHead:SetPoint("TOPLEFT", 12, -114)
    v.pcExpHead:SetTextColor(0.94, 0.80, 0.46)

    v.pcSubzones = pc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.pcSubzones:SetPoint("TOPLEFT", 12, -134)
    v.pcSubzones:SetWidth(236)
    v.pcSubzones:SetJustifyH("LEFT")
    v.pcSubzones:SetSpacing(4)
    v.pcSubzones:SetTextColor(0.84, 0.78, 0.66)

    v.pcPinBtn = C.CreatePillButton(pc, L["★ 钉选探索到 HUD"], 236, 26, function()
        if not v._selectedPin then return end
        if lensMode == "death" then
            if zoomZoneKey == v._selectedPin.key then
                zoomZoneKey = nil
            else
                zoomZoneKey = v._selectedPin.key
            end
            ResetMapTransform()
            v:Refresh()
            return
        end
        if v._selectedPin.exploreId and AC.PinChallenge then
            AC.PinChallenge(v._selectedPin.exploreId)
            AC.Print(string.format(L["已将「%s」探索目标钉选至旅伴 HUD"], v._selectedPin.name))
        end
    end, true)
    v.pcPinBtn:SetPoint("BOTTOMLEFT", 12, 42)
    v.pcPinBtn:SetWidth(236)

    v.pcDossierBtn = C.CreatePillButton(pc, L["查看该区域完整档案 >"], 236, 24, function()
        if v._selectedPin and AC.Drill then
            AC.Drill.Push("zone_dossier", { zoneName = v._selectedPin.key }, v._selectedPin.name)
        end
    end)
    v.pcDossierBtn:SetPoint("BOTTOMLEFT", 12, 12)
    v.pcDossierBtn:SetWidth(236)

    -- Right Bottom (260 x 220): Dynamic Radar ("差 1-3 处制霸" / "任务热力 TOP" / "生涯修罗场 TOP")
    local radarCard = C.CreateCard(atlasHost, 260, 220, { 0.28, 0.70, 0.66, 0.80 })
    radarCard:SetPoint("TOPLEFT", MAP_W + 12, -380)
    v.radarCard = radarCard

    local rdHead = radarCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    rdHead:SetPoint("TOPLEFT", 12, -10)
    rdHead:SetText(L["◎ 差 1-3 处制霸速查榜"])
    rdHead:SetTextColor(0.52, 0.94, 0.88)
    v.rdHead = rdHead

    v.radarScroll = C.CreateScrollArea(radarCard, 240, 178)
    v.radarScroll:SetPoint("TOPLEFT", 10, -32)
    v.radarPool = {}

    local function UpdatePostcard(pin, charKey)
        v._selectedPin = pin
        if not pin then
            v.pcTitle:SetText(L["点击地图任意光点"])
            v.pcSub:SetText(L["查看区域探索进度与足迹明细"])
            v.pcLblLeft:SetText(L["官方探索"])
            v.pcLblRight:SetText(L["停留时长"])
            v.pcValExplore:SetText("--")
            v.pcValTime:SetText("--")
            v.pcExpHead:SetText(L["子区域探索"])
            v.pcSubzones:SetText(L["选择地图上任意区域光点即可查看详情"])
            v.pcPinBtn:Hide()
            return
        end

        local lvTag = pin.isForever and L[" · 无限服新图"] or string.format(" (Lv.%d-%d)", pin.minLv or 1, pin.maxLv or 60)
        v.pcTitle:SetText(pin.name .. "|cFF9E907A" .. lvTag .. "|r")

        -- Death Heatmap Postcard Mode!
        if lensMode == "death" then
            local zd = Atlas and Atlas.GetZoneDeaths and Atlas.GetZoneDeaths(charKey, pin.key) or { total = pin.deaths or 0, records = {}, points = {} }
            local dTotal = math.max(pin.deaths or 0, zd.total or 0)
            v.pcLblLeft:SetText(L["区域累计阵亡"])
            v.pcLblRight:SetText(L["含精确坐标"])
            v.pcValExplore:SetText(string.format(L["%d 次"], dTotal))
            v.pcValExplore:SetTextColor(dTotal > 0 and 0.98 or 0.46, dTotal > 0 and 0.44 or 0.92, dTotal > 0 and 0.38 or 0.62)
            v.pcValTime:SetText(string.format(L["%d 处"], zd.withCoords or 0))
            v.pcValTime:SetTextColor(0.96, 0.78, 0.46)

            if dTotal == 0 then
                v.pcSub:SetText("|cFF68EB9A" .. L["★ 无伤通关这片土地！"] .. "|r")
                v.pcExpHead:SetText(L["荒野生存记录"])
                v.pcSubzones:SetText(L["你在这张地图上保持着零阵亡完美战绩！\n今后如在野外遭遇意外，插件将自动记录精确坐标并在单图上点亮猩红热力点。"])
            else
                local topSub = (zd.topSubzone and zd.topSubzone ~= "") and zd.topSubzone or pin.name
                v.pcSub:SetText(string.format("|cFFF67268" .. L["高危地段：%s（%d 次）"] .. "|r", topSub, zd.topSubzoneCount or dTotal))
                v.pcExpHead:SetText(L["最近阵亡回放"])
                local lines = {}
                for i = 1, math.min(5, #(zd.records or {})) do
                    local r = zd.records[i]
                    local dt = (r.diedAt and r.diedAt > 0 and type(date) == "function") and date("%m-%d", r.diedAt) or "--"
                    local coordTag = (type(r.x) == "number" and type(r.y) == "number")
                        and string.format(" (%.0f,%.0f)", r.x * 100, r.y * 100) or ""
                    table.insert(lines, string.format("|cFFF59A8E· Lv.%d|r %s · %s|cFF8E8272%s|r",
                        r.level or 1, dt, r.subzone or pin.name, coordTag))
                end
                if #lines == 0 then
                    table.insert(lines, string.format(L["累计在此区域阵亡 %d 次。今后野外阵亡将自动记录精确坐标。"], dTotal))
                end
                v.pcSubzones:SetText(table.concat(lines, "\n"))
            end

            local canZoom = (pin.mapId and pin.mapId > 0) or (zd.mapId and zd.mapId > 0)
            v.pcPinBtn.label:SetText(zoomZoneKey == pin.key and L["< 返回大陆全景图"] or L["查看单图死亡热力点 >"])
            v.pcPinBtn:SetShown(canZoom == true)
            return
        end

        -- Explore & Quest/Footprint Postcard Modes
        v.pcValExplore:SetTextColor(0.96, 0.84, 0.52)
        v.pcValTime:SetTextColor(0.54, 0.90, 0.86)
        if lensMode == "footprint" then
            v.pcLblLeft:SetText(L["完成任务"])
            v.pcLblRight:SetText(L["停留时长"])
            v.pcValExplore:SetText(string.format(L["%d 项"], pin.quests or 0))
            v.pcSub:SetText(((pin.quests or 0) > 0 or (pin.activeSeconds or 0) >= 60)
                and string.format(L["完成 %d 任 · 阵亡 %d 次"], pin.quests or 0, pin.deaths or 0)
                or L["暂无任务或停留记录"])
        else
            v.pcLblLeft:SetText(L["官方探索"])
            v.pcLblRight:SetText(L["停留时长"])
            v.pcValExplore:SetText((pin.exploreMax or 0) > 0 and string.format("%d / %d", pin.exploreCur or 0, pin.exploreMax) or "--")
            v.pcSub:SetText(pin.exploreDone and L["★ 已 100% 探索制霸"]
                or (pin.isNear and string.format(L["◎ 仅差 %d 处即可全图制霸！"], pin.exploreMissing)
                    or L["可钉选至 HUD 引导探索"]))
        end

        if (pin.activeSeconds or 0) >= 60 then
            v.pcValTime:SetText(AC.FormatPlayTime(pin.activeSeconds))
        elseif (pin.exploreCur or 0) > 0 then
            v.pcValTime:SetText(L["已有足迹"])
        else
            v.pcValTime:SetText(L["尚未记录"])
        end

        local lines = {}
        if pin.exploreId and type(GetAchievementNumCriteria) == "function" and type(GetAchievementCriteriaInfo) == "function" then
            local num = AC.SafeNumber(AC.SafeCall(GetAchievementNumCriteria, pin.exploreId), 0)
            local missList, doneList = {}, {}
            for ci = 1, num do
                local cName, _, completed = AC.SafeCall(GetAchievementCriteriaInfo, pin.exploreId, ci)
                if type(cName) == "string" and cName ~= "" then
                    if completed then
                        table.insert(doneList, cName)
                    else
                        table.insert(missList, cName)
                    end
                end
            end
            if #missList > 0 then
                table.insert(lines, "|cFF5EECE0" .. L["尚缺未探索："] .. "|r")
                for i = 1, math.min(4, #missList) do
                    table.insert(lines, "  |cFF8AF5EB◎ " .. missList[i] .. "|r")
                end
                if #missList > 4 then
                    table.insert(lines, string.format("  |cFF7A8C8A... (+%d)|r", #missList - 4))
                end
            else
                table.insert(lines, "|cFF78EBAA" .. L["该区域全部子地点均已点亮！"] .. "|r")
            end
            if #doneList > 0 and #lines < 6 then
                table.insert(lines, "|cFF9E927E" .. string.format(L["已探索 %d 处（如 %s）"], #doneList, doneList[1]) .. "|r")
            end
        else
            table.insert(lines, L["该区域暂无子探索成就，记录你在当地的停留时长、任务与阵亡记忆。"])
        end
        v.pcExpHead:SetText(pin.isNear and string.format(L["尚缺子区域（差 %d 处）"], pin.exploreMissing) or L["子区域探索明细"])
        v.pcSubzones:SetText(table.concat(lines, "\n"))
        v.pcPinBtn.label:SetText(L["★ 钉选探索到 HUD"])
        v.pcPinBtn:SetShown(pin.exploreId ~= nil and not pin.exploreDone)
    end

    -- Thermal color palettes for true whole-zone area heatmaps
    local function GetFootprintThermalRGB(t)
        if t <= 0.35 then
            local k = t / 0.35
            return 0.94 + k * 0.04, 0.78 - k * 0.16, 0.24 - k * 0.10
        elseif t <= 0.70 then
            local k = (t - 0.35) / 0.35
            return 0.98 + k * 0.02, 0.62 - k * 0.22, 0.14 - k * 0.04
        else
            local k = math.min(1, (t - 0.70) / 0.30)
            return 1.00, 0.40 - k * 0.20, 0.10 - k * 0.02
        end
    end

    local function GetDeathThermalRGB(t)
        if t <= 0.45 then
            local k = t / 0.45
            return 0.92 + k * 0.06, 0.28 - k * 0.14, 0.24 - k * 0.12
        else
            local k = math.min(1, (t - 0.45) / 0.55)
            return 0.98 + k * 0.02, 0.14 - k * 0.08, 0.12 - k * 0.04
        end
    end

    local function AcquireHeatTex(idx)
        local tex = v.heatPool[idx]
        if not tex then
            tex = mapLayer:CreateTexture(nil, "BORDER")
            v.heatPool[idx] = tex
        end
        tex:ClearAllPoints()
        tex:SetTexCoord(0, 1, 0, 1)
        if type(tex.SetBlendMode) == "function" then
            tex:SetBlendMode("BLEND")
        end
        return tex
    end

    function v:SetSubMode(mode, skipRefresh)
        if mode ~= "atlas" and mode ~= "classic" then mode = "atlas" end
        subMode = mode
        if not skipRefresh then self:Refresh() end
    end

    function v:SetMapZoom(nextZoom)
        SetMapZoom(nextZoom, BASE_W * 0.5, BASE_H * 0.5, false)
    end

    function v:GetMapZoom()
        return mapZoom
    end

    function v:Refresh()
        local isClassic = (subMode == "classic")
        for k, b in pairs(contBtns) do b:SetActive((not isClassic) and (zoomZoneKey == nil) and (viewMode == k)) end
        bExpLens:SetActive((not isClassic) and (lensMode == "explore"))
        bFpLens:SetActive((not isClassic) and (lensMode == "footprint"))
        bDeathLens:SetActive((not isClassic) and (lensMode == "death"))

        if isClassic then
            StopMapDrag()
            atlasHost:Hide()
            classicHost:Show()
            if self.legacyView and self.legacyView.Refresh then self.legacyView:Refresh() end
            return
        end
        classicHost:Hide()
        atlasHost:Show()

        local charKey = ctx.getCharKey()
        local pins, arcs, stats = {}, {}, { total = 0, done = 0, near = 0, visited = 0, maxHeat = 1, maxDeaths = 1 }
        if Atlas and Atlas.BuildPins then
            pins, arcs, stats = Atlas.BuildPins(charKey, viewMode, lensMode)
        end

        -- Select default pin
        local selPin = nil
        local targetKey = zoomZoneKey or selectedZoneKey
        for _, p in ipairs(pins) do
            if p.key == targetKey then selPin = p; break end
        end
        if not selPin and pins[1] then
            selPin = pins[1]
            selectedZoneKey = selPin.key
        end

        local cw, ch = ApplyLayerTransform()
        local contName = (viewMode == "EK" and L["东部王国"]) or (viewMode == "KAL" and L["卡利姆多"]) or L["艾泽拉斯全景"]
        local viewMapID = (viewMode == "EK" and Atlas and Atlas.MAP_IDS.EK)
            or (viewMode == "KAL" and Atlas and Atlas.MAP_IDS.KAL)
            or (Atlas and Atlas.MAP_IDS.WORLD) or 947
        ClearPool(self.deathDotPool)
        ClearPool(self.heatPool)
        local heatIdx = 0

        -- ====================================================================
        -- SINGLE-ZONE DEATH HEATMAP ZOOM MODE (Exact Blizzard Zone Map + GIS Additive Density Glow!)
        -- ====================================================================
        if zoomZoneKey and lensMode == "death" then
            local zd = Atlas and Atlas.GetZoneDeaths and Atlas.GetZoneDeaths(charKey, zoomZoneKey) or { key = zoomZoneKey, name = zoomZoneKey, total = 0, points = {}, records = {} }
            local zMapId = (selPin and selPin.mapId) or zd.mapId or (Atlas and Atlas.ResolveZoneMapID and Atlas.ResolveZoneMapID(zoomZoneKey, charKey))
            local usingLiveTiles = false
            if Atlas and Atlas.RenderBlizzardMapTiles and zMapId and zMapId > 0 then
                usingLiveTiles = Atlas.RenderBlizzardMapTiles(mapLayer, viewMode, self.mapTiles, fallbackBg, zMapId, cw, ch)
            end
            ClearPool(self.arcDots)
            ClearPool(self.pinPool)
            backContBtn:Show()
            zoomFooter:Show()

            local pts = zd.points or {}
            if #pts > 0 then
                zoomFooterTxt:SetText(string.format(L["%s · 已标出 %d 处野外精确阵亡热力点（滚轮可放大 · 悬停红点看详情）"], zd.name or zoomZoneKey, #pts))
            elseif (zd.total or 0) > 0 then
                zoomFooterTxt:SetText(string.format(L["%s 已记录 %d 次历史阵亡（旧记录无坐标，今后野外阵亡将自动在此标出精确红点）"], zd.name or zoomZoneKey, zd.total))
            else
                zoomFooterTxt:SetText(string.format(L["%s 当前保持零阵亡完美纪录！今后野外阵亡将自动在此标出精确红点"], zd.name or zoomZoneKey))
            end

            -- Render 3-layer GIS additive thermal density hotspots at exact (x, y) coordinates!
            for idx, pt in ipairs(pts) do
                local px, py = pt.x * cw, pt.y * ch
                -- Outer wide thermal plume (ADD blend fuses clustered deaths into blazing hotspots!)
                heatIdx = heatIdx + 1
                local hOuter = AcquireHeatTex(heatIdx)
                hOuter:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                hOuter:SetSize(112 * mapZoom, 112 * mapZoom)
                hOuter:SetPoint("CENTER", mapLayer, "TOPLEFT", px, -py)
                if type(hOuter.SetBlendMode) == "function" then hOuter:SetBlendMode("ADD") end
                hOuter:SetVertexColor(0.96, 0.16, 0.12, 0.42)
                hOuter:Show()

                -- Mid blazing core
                heatIdx = heatIdx + 1
                local hMid = AcquireHeatTex(heatIdx)
                hMid:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                hMid:SetSize(56 * mapZoom, 56 * mapZoom)
                hMid:SetPoint("CENTER", mapLayer, "TOPLEFT", px, -py)
                if type(hMid.SetBlendMode) == "function" then hMid:SetBlendMode("ADD") end
                hMid:SetVertexColor(1.0, 0.42, 0.16, 0.56)
                hMid:Show()

                local dp = self.deathDotPool[idx]
                if not dp then
                    dp = CreateFrame("Button", nil, mapLayer)
                    dp:SetSize(22, 22)
                    dp.halo = dp:CreateTexture(nil, "BACKGROUND")
                    dp.halo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                    dp.halo:SetSize(34, 34)
                    dp.halo:SetPoint("CENTER", 0, 0)
                    dp.core = dp:CreateTexture(nil, "ARTWORK")
                    dp.core:SetTexture(Atlas and Atlas.DOT_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                    dp.core:SetSize(10, 10)
                    dp.core:SetPoint("CENTER", 0, 0)
                    self.deathDotPool[idx] = dp
                end
                dp:ClearAllPoints()
                dp:SetPoint("CENTER", mapLayer, "TOPLEFT", px, -py)
                dp:SetFrameLevel(22)
                dp.halo:SetVertexColor(1.0, 0.28, 0.18, 0.72)
                dp.core:SetVertexColor(1.0, 0.78, 0.48, 1.0)
                local ptRef = pt
                dp:SetScript("OnEnter", function(s)
                    if GameTooltip then
                        GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                        GameTooltip:SetText(string.format(L["阵亡坐标 (%.1f, %.1f)"], ptRef.x * 100, ptRef.y * 100), 1.0, 0.44, 0.38)
                        local dt = (ptRef.diedAt and ptRef.diedAt > 0 and type(date) == "function") and date("%Y-%m-%d %H:%M", ptRef.diedAt) or "--"
                        GameTooltip:AddLine(string.format(L["等级：Lv.%d · 地段：%s"], ptRef.level or 1, ptRef.subzone or zd.name or ""), 0.92, 0.86, 0.74)
                        GameTooltip:AddLine(L["时间："] .. dt, 0.70, 0.66, 0.58)
                        GameTooltip:Show()
                    end
                end)
                dp:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
                dp:Show()
            end

            self.lensBanner:SetText((zd.name or zoomZoneKey) .. " · " .. L["单图死亡热力显微镜（野外精确坐标）"])
            self.legLine:SetText(L["|cFFF65248● 猩红热云|r 多处相邻阵亡自动叠加热度   ·   支持滚轮放大看精确地形地段"])
            self.mapAuthenticity:SetText(usingLiveTiles and L["暴雪原版单图实景"] or L["手绘底图"])
            local pctC = (zd.total or 0) > 0 and ((zd.withCoords or 0) / zd.total) or 0
            self.contBarFill:SetColorTexture(0.92, 0.32, 0.26, 0.95)
            self.contBarFill:SetWidth(math.max(4, math.floor(554 * pctC)))
            self.contStatLine:SetText(string.format(L["本图累计阵亡：|cFFF67268%d 次|r   ·   含精确坐标：|cFFFAE09A%d 处|r   ·   最致命地段：|cFFF6B09A%s|r"],
                zd.total or 0, zd.withCoords or 0, (zd.topSubzone and zd.topSubzone ~= "") and zd.topSubzone or L["无"]))
            self.topRoutesTxt:SetText(L["点击地图左上角「< 返回大陆地图」可退回双大陆全景，或在右侧切换区域。"])
        else
            -- ====================================================================
            -- CONTINENT / WORLD VIEW (3 LENSES + WHOLE-ZONE GEOGRAPHIC HEATMAP!)
            -- ====================================================================
            backContBtn:Hide()
            zoomFooter:Hide()

            local usingLiveTiles = false
            if Atlas and Atlas.RenderBlizzardMapTiles then
                usingLiveTiles = Atlas.RenderBlizzardMapTiles(mapLayer, viewMode, self.mapTiles, fallbackBg, nil, cw, ch)
            end

            self.mapAuthenticity:SetText(usingLiveTiles and L["暴雪原版实景地图"] or L["手绘双大陆底图"])

            if lensMode == "explore" then
                self.lensBanner:SetText(contName .. " · " .. L["探索制霸视图（暴雪官方实时进度）"])
                self.legLine:SetText(L["|cFFF5C85C★ 金星|r 已100%制霸    |cFF4EE3D4◎ 青色区域|r 差1-3处可收尾    |cFF6EE796◆ 绿点|r 无限服新图    |cFFA4967E● 暗点|r 探索中"])
                local pctDone = (stats.total > 0) and (stats.done / stats.total) or 0
                self.contBarFill:SetColorTexture(0.94, 0.76, 0.30, 0.95)
                self.contBarFill:SetWidth(math.max(4, math.floor(554 * pctDone)))
                self.contStatLine:SetText(string.format(L["%s探索制霸：|cFFFAE09A%d / %d 图|r (%.0f%%)   ·   差 1-3 处可收尾：|cFF5EECE0%d 图|r"],
                    contName, stats.done or 0, stats.total or 0, pctDone * 100, stats.near or 0))
            elseif lensMode == "footprint" then
                self.lensBanner:SetText(contName .. " · " .. L["任务与足迹热力图"])
                self.legLine:SetText(L["|cFFF5C85C● 浅金|r -> |cFFFF8E24● 炽橙|r -> |cFFFF381A● 烈焰红|r 全区域热力着色    |cFFF0CC78···|r 狮鹫航线"])
                local pctVis = (stats.total > 0) and math.min(1, (stats.visited or 0) / stats.total) or 0
                self.contBarFill:SetColorTexture(0.96, 0.72, 0.24, 0.95)
                self.contBarFill:SetWidth(math.max(4, math.floor(554 * pctVis)))
                self.contStatLine:SetText(string.format(L["%s足迹统计：完成任务 |cFFFAE09A%d 项|r   ·   野外停留 |cFF5EECE0%s|r   ·   踏足 |cFFF4D386%d 图|r"],
                    contName, stats.totalQuests or 0, AC.FormatPlayTime(stats.totalActiveSec or 0), stats.visited or 0))
            else
                local dr = stats.deathReport or {}
                self.lensBanner:SetText(contName .. " · " .. L["死亡修罗场热力图（阵亡越惨越红）"])
                self.legLine:SetText(L["|cFFE8483C● 暗红|r -> |cFFFF1E1E● 炽红全境染色|r 阵亡频次越高越炽烈    |cFF68EB9A● 翠绿|r 无伤通过"])
                local pctDead = math.min(1, (stats.deadZones or 0) / math.max(1, stats.visited or 1))
                self.contBarFill:SetColorTexture(0.92, 0.30, 0.24, 0.95)
                self.contBarFill:SetWidth(math.max(4, math.floor(554 * pctDead)))
                self.contStatLine:SetText(string.format(L["%s累计阵亡：|cFFF67268%d 次|r（波及 %d 张图）   ·   全生涯含精确坐标：|cFFFAE09A%d 处|r   ·   副本阵亡：%d 次"],
                    contName, stats.totalDeaths or 0, stats.deadZones or 0, dr.coordDeaths or 0, dr.instanceDeaths or 0))
            end

            local fl = AC.DeepData and AC.DeepData.GetFlightLog and AC.DeepData.GetFlightLog(charKey) or {}
            local routeStrs = {}
            for i = 1, math.min(2, #(fl.routes or {})) do
                local r = fl.routes[i]
                table.insert(routeStrs, string.format("%s (%d次)", r.route or "", r.count or 0))
            end
            if lensMode == "death" then
                self.topRoutesTxt:SetText(L["点选热力区域后，可在右侧打开单图死亡热力坐标定位。"])
            else
                self.topRoutesTxt:SetText(string.format(L["累计航行：|cFFF4D386%d 次|r   ·   最常航线：%s"],
                    fl.totalFlights or 0, #routeStrs > 0 and table.concat(routeStrs, "  |  ") or L["暂无记录"]))
            end

            -- ================================================================
            -- WHOLE-ZONE GEOGRAPHIC AREA HEATMAP LAYER (Blizzard Silhouettes + Area Thermal Wash!)
            -- ================================================================
            local maxHeat = math.max(1, stats.maxHeat or 1)
            local maxDeaths = math.max(1, stats.maxDeaths or 1)
            for _, p in ipairs(pins) do
                local intensity, hr, hg, hb = nil, 0, 0, 0
                if lensMode == "footprint" and (p.heatScore or 0) > 0 then
                    intensity = 0.26 + 0.74 * math.sqrt(math.max(0, (p.heatScore or 0) / maxHeat))
                    hr, hg, hb = GetFootprintThermalRGB(intensity)
                elseif lensMode == "death" and (p.deaths or 0) > 0 then
                    intensity = 0.30 + 0.70 * math.sqrt(math.max(0, (p.deaths or 0) / maxDeaths))
                    hr, hg, hb = GetDeathThermalRGB(intensity)
                elseif lensMode == "explore" and p.isNear then
                    intensity = 0.36
                    hr, hg, hb = 0.22, 0.88, 0.84
                elseif lensMode == "explore" and p.exploreDone then
                    intensity = 0.20
                    hr, hg, hb = 0.94, 0.76, 0.28
                end

                if intensity then
                    local hl = Atlas and Atlas.GetZoneHighlight and Atlas.GetZoneHighlight(viewMapID, p.x, p.y, p.minX, p.maxX, p.minY, p.maxY)
                    if hl then
                        -- Pass 1: Exact Blizzard geographic zone silhouette base dye
                        heatIdx = heatIdx + 1
                        local t1 = AcquireHeatTex(heatIdx)
                        if hl.fileDataID and hl.fileDataID > 0 then
                            t1:SetTexture(hl.fileDataID)
                            t1:SetTexCoord(0, hl.texPctX, 0, hl.texPctY)
                        elseif hl.atlasID and hl.atlasID ~= "" and type(t1.SetAtlas) == "function" then
                            t1:SetAtlas(hl.atlasID, false)
                        end
                        t1:SetSize(hl.texX * cw, hl.texY * ch)
                        t1:SetPoint("TOPLEFT", mapLayer, "TOPLEFT", hl.offX * cw, -hl.offY * ch)
                        t1:SetVertexColor(hr, hg, hb, (lensMode == "explore") and (0.16 + intensity * 0.20) or (0.38 + intensity * 0.40))
                        t1:Show()

                        -- Pass 2: Additive silhouette radiance for dramatic whole-zone thermal heat!
                        if lensMode ~= "explore" then
                            heatIdx = heatIdx + 1
                            local t2 = AcquireHeatTex(heatIdx)
                            if hl.fileDataID and hl.fileDataID > 0 then
                                t2:SetTexture(hl.fileDataID)
                                t2:SetTexCoord(0, hl.texPctX, 0, hl.texPctY)
                            elseif hl.atlasID and hl.atlasID ~= "" and type(t2.SetAtlas) == "function" then
                                t2:SetAtlas(hl.atlasID, false)
                            end
                            t2:SetSize(hl.texX * cw, hl.texY * ch)
                            t2:SetPoint("TOPLEFT", mapLayer, "TOPLEFT", hl.offX * cw, -hl.offY * ch)
                            if type(t2.SetBlendMode) == "function" then t2:SetBlendMode("ADD") end
                            t2:SetVertexColor(hr, hg, hb, 0.28 + intensity * 0.44)
                            t2:Show()
                        end
                    end

                    -- Guaranteed full-zone bounding-rect thermal wash (primary for custom zones / WORLD / fallback, subtle core boost when silhouette exists)
                    local rw = math.max((viewMode == "WORLD" and 54 or 94) * mapZoom, ((p.maxX or (p.x + 0.06)) - (p.minX or (p.x - 0.06))) * cw * 1.32)
                    local rh = math.max((viewMode == "WORLD" and 54 or 94) * mapZoom, ((p.maxY or (p.y + 0.07)) - (p.minY or (p.y - 0.07))) * ch * 1.32)
                    local px, py = p.x * cw, p.y * ch
                    if not hl then
                        heatIdx = heatIdx + 1
                        local f1 = AcquireHeatTex(heatIdx)
                        f1:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                        f1:SetSize(rw, rh)
                        f1:SetPoint("CENTER", mapLayer, "TOPLEFT", px, -py)
                        f1:SetVertexColor(hr, hg, hb, (lensMode == "explore") and (0.18 + intensity * 0.16) or (0.44 + intensity * 0.36))
                        f1:Show()
                    end
                    if lensMode ~= "explore" then
                        heatIdx = heatIdx + 1
                        local f2 = AcquireHeatTex(heatIdx)
                        f2:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                        f2:SetSize(rw * (hl and 0.72 or 0.78), rh * (hl and 0.72 or 0.78))
                        f2:SetPoint("CENTER", mapLayer, "TOPLEFT", px, -py)
                        if type(f2.SetBlendMode) == "function" then f2:SetBlendMode("ADD") end
                        f2:SetVertexColor(hr, hg, hb, hl and (0.16 + intensity * 0.24) or (0.32 + intensity * 0.42))
                        f2:Show()
                    end
                end
            end

            -- Draw Curved Flight Arcs (in footprint/quest heatmap mode)
            ClearPool(self.arcDots)
            if lensMode == "footprint" and Atlas and Atlas.DrawFlightArcTopLeft then
                local used = 0
                for _, a in ipairs(arcs) do
                    local x1, y1 = a.x1 * cw, a.y1 * ch
                    local x2, y2 = a.x2 * cw, a.y2 * ch
                    used = Atlas.DrawFlightArcTopLeft(mapLayer, self.arcDots, used, x1, y1, x2, y2,
                        a.sameCont and 0.96 or 0.36, a.sameCont and 0.80 or 0.88, a.sameCont and 0.38 or 0.84, 0.85, 14)
                end
            end

            -- Render Pins with Smart 2D Bounding-Box Label Collision Rejection + Proportional Heat Halos!
            ClearPool(self.pinPool)
            local placedTags = {}
            local function canPlaceTag(rx, ry, rw, rh)
                if rx < 4 or ry < 4 or (rx + rw) > (cw - 4) or (ry + rh) > (ch - 4) then
                    return false
                end
                for _, b in ipairs(placedTags) do
                    if not (rx + rw + 4 < b.x or rx > b.x + b.w + 4 or ry + rh + 3 < b.y or ry > b.y + b.h + 3) then
                        return false
                    end
                end
                table.insert(placedTags, { x = rx, y = ry, w = rw, h = rh })
                return true
            end

            -- Reserve selected pin's tag box FIRST so it ALWAYS displays cleanly!
            local ordered = {}
            if selPin then table.insert(ordered, selPin) end
            for _, p in ipairs(pins) do
                if not selPin or p.key ~= selPin.key then table.insert(ordered, p) end
            end

            local maxTags = math.floor(8 * mapZoom)
            local tagsShown = 0
            for i, p in ipairs(ordered) do
                local pb = self.pinPool[i]
                if not pb then
                    pb = CreateFrame("Button", nil, mapLayer)
                    pb:SetSize(22, 22)
                    pb.halo = pb:CreateTexture(nil, "BACKGROUND")
                    pb.halo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                    pb.halo:SetPoint("CENTER", 0, 0)
                    pb.orb = pb:CreateTexture(nil, "ARTWORK")
                    pb.orb:SetTexture(Atlas and Atlas.DOT_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                    pb.orb:SetPoint("CENTER", 0, 0)
                    pb.tagBg = CreateFrame("Frame", nil, pb, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    pb.tagBg:SetHeight(17)
                    pb.tagBg:SetPoint("LEFT", pb, "RIGHT", 0, 0)
                    C.ApplyBox(pb.tagBg, { 0.04, 0.036, 0.030, 0.90 }, { 0.62, 0.48, 0.24, 0.80 }, 1)
                    pb.tag = pb.tagBg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    pb.tag:SetPoint("CENTER", 0, 0)
                    self.pinPool[i] = pb
                end

                local px, py = p.x * cw, p.y * ch
                pb:ClearAllPoints()
                pb:SetPoint("CENTER", mapLayer, "TOPLEFT", px, -py)

                local isSel = (selPin and p.key == selPin.key)
                pb:SetFrameLevel(isSel and 25 or ((lensMode == "death" and (p.deaths or 0) > 0) and 19 or (p.isNear and 18 or 12)))

                local hrs = (p.activeSeconds or 0) / 3600
                local heatRatio = math.sqrt(math.max(0, (p.heatScore or 0) / maxHeat))
                local deathRatio = math.sqrt(math.max(0, (p.deaths or 0) / maxDeaths))

                local orbSize = isSel and 16 or 10
                if lensMode == "footprint" and (p.heatScore or 0) > 0 then
                    orbSize = isSel and 16 or math.floor(10 + heatRatio * 7)
                elseif lensMode == "death" and (p.deaths or 0) > 0 then
                    orbSize = isSel and 16 or math.floor(10 + deathRatio * 8)
                elseif p.isNear then
                    orbSize = isSel and 16 or 13
                end
                pb.orb:SetSize(orbSize, orbSize)

                if lensMode == "death" then
                    if (p.deaths or 0) > 0 then
                        local hSize = math.floor(30 + deathRatio * 48)
                        pb.halo:SetSize(hSize, hSize)
                        pb.halo:SetVertexColor(0.96, 0.22, 0.18, isSel and 0.86 or (0.42 + deathRatio * 0.40))
                        pb.halo:Show()
                        pb.orb:SetVertexColor(1.0, isSel and 0.62 or 0.36, 0.30, 1)
                        pb.tagBg:SetBackdropBorderColor(isSel and 1.0 or 0.90, isSel and 0.56 or 0.32, 0.28, 0.96)
                        pb.tag:SetTextColor(1.0, 0.78, 0.72)
                    elseif p.state == "safe" then
                        pb.halo:SetSize(isSel and 32 or 20, isSel and 32 or 20)
                        pb.halo:SetVertexColor(0.32, 0.88, 0.56, isSel and 0.62 or 0.28)
                        pb.halo:Show()
                        pb.orb:SetVertexColor(0.40, 0.92, 0.60, 0.92)
                        pb.tagBg:SetBackdropBorderColor(0.34, 0.78, 0.52, 0.82)
                        pb.tag:SetTextColor(0.72, 0.96, 0.80)
                    else
                        pb.halo:Hide()
                        pb.orb:SetVertexColor(0.46, 0.42, 0.36, 0.65)
                        pb.tagBg:SetBackdropBorderColor(0.34, 0.30, 0.24, 0.55)
                        pb.tag:SetTextColor(0.68, 0.62, 0.54)
                    end
                elseif lensMode == "footprint" and (p.heatScore or 0) > 0 then
                    local hSize = math.floor(28 + heatRatio * 46)
                    pb.halo:SetSize(hSize, hSize)
                    pb.halo:SetVertexColor(0.98, 0.72, 0.22, isSel and 0.86 or (0.36 + heatRatio * 0.44))
                    pb.halo:Show()
                    pb.orb:SetVertexColor(1.0, isSel and 0.94 or 0.82, isSel and 0.58 or 0.34, 1)
                    pb.tagBg:SetBackdropBorderColor(isSel and 1.0 or 0.88, isSel and 0.86 or 0.68, 0.32, 0.92)
                    pb.tag:SetTextColor(1.0, 0.92, 0.68)
                elseif isSel then
                    pb.halo:SetSize(40, 40)
                    pb.halo:SetVertexColor(0.98, 0.84, 0.36, 0.80)
                    pb.halo:Show()
                    pb.orb:SetVertexColor(1.0, 0.92, 0.56, 1)
                    pb.tagBg:SetBackdropBorderColor(1.0, 0.86, 0.46, 1)
                    pb.tag:SetTextColor(1.0, 0.95, 0.76)
                elseif p.state == "near" then
                    pb.halo:SetSize(30, 30)
                    pb.halo:SetVertexColor(0.28, 0.92, 0.86, 0.65)
                    pb.halo:Show()
                    pb.orb:SetVertexColor(0.36, 0.94, 0.88, 1)
                    pb.tagBg:SetBackdropBorderColor(0.32, 0.84, 0.80, 0.92)
                    pb.tag:SetTextColor(0.66, 0.98, 0.94)
                elseif p.state == "done" then
                    pb.halo:SetSize(24, 24)
                    pb.halo:SetVertexColor(0.96, 0.80, 0.34, 0.50)
                    pb.halo:Show()
                    pb.orb:SetVertexColor(0.98, 0.84, 0.40, 1)
                    pb.tagBg:SetBackdropBorderColor(0.86, 0.68, 0.30, 0.85)
                    pb.tag:SetTextColor(0.98, 0.88, 0.60)
                elseif p.state == "forever" then
                    pb.halo:SetSize(24, 24)
                    pb.halo:SetVertexColor(0.42, 0.92, 0.56, 0.48)
                    pb.halo:Show()
                    pb.orb:SetVertexColor(0.46, 0.94, 0.60, 1)
                    pb.tagBg:SetBackdropBorderColor(0.42, 0.86, 0.56, 0.85)
                    pb.tag:SetTextColor(0.68, 0.98, 0.76)
                else
                    pb.halo:Hide()
                    pb.orb:SetVertexColor(0.56, 0.50, 0.42, 0.80)
                    pb.tagBg:SetBackdropBorderColor(0.36, 0.31, 0.24, 0.60)
                    pb.tag:SetTextColor(0.74, 0.68, 0.58)
                end

                -- Build compact label & place ONLY if non-overlapping (max 8 clean labels on map)
                local lbl = p.name
                if lensMode == "explore" and p.isNear then
                    lbl = string.format("%s 差%d", p.name, p.exploreMissing)
                elseif lensMode == "explore" and p.state == "done" then
                    lbl = p.name .. " ★"
                elseif lensMode == "footprint" then
                    if (p.quests or 0) > 0 then
                        lbl = string.format(L["%s %d任"], p.name, p.quests)
                    elseif hrs >= 0.1 then
                        lbl = string.format("%s %s", p.name, AC.FormatPlayTime(p.activeSeconds or 0))
                    end
                elseif lensMode == "death" and (p.deaths or 0) > 0 then
                    lbl = string.format(L["%s %d亡"], p.name, p.deaths)
                end
                pb.tag:SetText(lbl)
                local tw = math.max(46, math.ceil((pb.tag:GetStringWidth() or 46) + 12))
                pb.tagBg:SetWidth(tw)

                local placeLeft = (px + 12 + tw > cw - 6)
                local tx = placeLeft and (px - 12 - tw) or (px + 11)
                local ty = py - 9
                local wantTag = isSel or (tagsShown < maxTags and (
                    (lensMode == "death" and (p.deaths or 0) > 0)
                    or (lensMode == "footprint" and ((p.quests or 0) > 0 or hrs >= 0.5))
                    or (lensMode == "explore" and (p.isNear or p.state == "done" or p.isForever))
                ))
                if wantTag and (isSel or canPlaceTag(tx, ty, tw, 18)) then
                    if isSel then table.insert(placedTags, { x = tx, y = ty, w = tw, h = 18 }) end
                    pb.tagBg:ClearAllPoints()
                    if placeLeft then
                        pb.tagBg:SetPoint("RIGHT", pb, "LEFT", 0, 0)
                    else
                        pb.tagBg:SetPoint("LEFT", pb, "RIGHT", 0, 0)
                    end
                    pb.tagBg:Show()
                    tagsShown = tagsShown + 1
                else
                    pb.tagBg:Hide()
                end

                local pinRef = p
                pb:SetScript("OnClick", function()
                    if lensMode == "death" and selectedZoneKey == pinRef.key and pinRef.mapId and pinRef.mapId > 0 then
                        zoomZoneKey = pinRef.key
                        ResetMapTransform()
                    else
                        selectedZoneKey = pinRef.key
                    end
                    v:Refresh()
                end)
                pb:SetScript("OnEnter", function(s)
                    if GameTooltip then
                        GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                        GameTooltip:SetText(pinRef.name, 0.98, 0.84, 0.46)
                        if lensMode == "death" then
                            GameTooltip:AddLine(string.format(L["区域阵亡：%d 次 · 精确坐标点：%d 处"], pinRef.deaths or 0, pinRef.coordDeathCount or 0),
                                (pinRef.deaths or 0) > 0 and 0.98 or 0.48, (pinRef.deaths or 0) > 0 and 0.46 or 0.92, (pinRef.deaths or 0) > 0 and 0.40 or 0.64)
                            if pinRef.topSubzone and pinRef.topSubzone ~= "" then
                                GameTooltip:AddLine(string.format(L["最高危地段：%s（%d 次）"], pinRef.topSubzone, pinRef.topSubzoneCount or 1), 0.96, 0.78, 0.54)
                            end
                            GameTooltip:AddLine(L["点击选中，再次点击放大查看单图死亡热力点"], 0.62, 0.58, 0.50)
                        else
                            if (pinRef.exploreMax or 0) > 0 then
                                GameTooltip:AddLine(string.format(L["官方探索：%d / %d%s"], pinRef.exploreCur or 0, pinRef.exploreMax,
                                    pinRef.exploreDone and L["（已制霸）"] or string.format(L["（差 %d 处）"], pinRef.exploreMissing or 0)), 0.54, 0.92, 0.86)
                            end
                            if (pinRef.activeSeconds or 0) >= 60 or (pinRef.quests or 0) > 0 then
                                GameTooltip:AddLine(string.format(L["插件记录停留：%s · 任务 %d · 阵亡 %d"], AC.FormatPlayTime(pinRef.activeSeconds or 0), pinRef.quests or 0, pinRef.deaths or 0), 0.86, 0.80, 0.68)
                            end
                            GameTooltip:AddLine(L["点击固定到右侧旅行明信片"], 0.62, 0.58, 0.50)
                        end
                        GameTooltip:Show()
                    end
                end)
                pb:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
                pb:Show()
            end
        end

        UpdatePostcard(selPin, charKey)

        -- Populate Right Bottom Dynamic TOP List based on active Lens!
        ClearPool(self.radarPool)
        local listItems = {}
        local emptyMsg = ""
        if lensMode == "death" then
            self.rdHead:SetText(L["● 生涯修罗场 TOP 榜"])
            self.rdHead:SetTextColor(0.98, 0.50, 0.44)
            self.radarCard:SetBackdropBorderColor(0.78, 0.30, 0.26, 0.85)
            local dr = stats.deathReport or {}
            for _, z in ipairs(dr.topZones or {}) do
                table.insert(listItems, {
                    key = z.key,
                    name = z.name,
                    badge = string.format(L["%d 次亡"], z.total or 0),
                    canZoom = (z.mapId and z.mapId > 0),
                    theme = "red",
                })
            end
            emptyMsg = L["全艾泽拉斯至今保持零阵亡！不愧是硬核荒野生存大师！"]
        elseif lensMode == "footprint" then
            self.rdHead:SetText(L["★ 任务 & 练级热力 TOP 榜"])
            self.rdHead:SetTextColor(0.98, 0.84, 0.46)
            self.radarCard:SetBackdropBorderColor(0.78, 0.60, 0.24, 0.85)
            for _, p in ipairs(pins) do
                if (p.heatScore or 0) > 0 then
                    table.insert(listItems, {
                        key = p.key,
                        name = p.name,
                        badge = string.format(L["%d任 · %s"], p.quests or 0, AC.FormatPlayTime(p.activeSeconds or 0)),
                        theme = "gold",
                    })
                end
            end
            emptyMsg = L["装插件后继续跑图与交任务，这里会自动绘出你的升级热力主战场！"]
        else
            self.rdHead:SetText(L["◎ 差 1-3 处制霸速查榜"])
            self.rdHead:SetTextColor(0.52, 0.94, 0.88)
            self.radarCard:SetBackdropBorderColor(0.28, 0.70, 0.66, 0.80)
            local nearList = {}
            for _, p in ipairs(pins) do
                if p.isNear then table.insert(nearList, p) end
            end
            table.sort(nearList, function(a, b)
                if a.exploreMissing ~= b.exploreMissing then return a.exploreMissing < b.exploreMissing end
                return a.name < b.name
            end)
            for _, np in ipairs(nearList) do
                table.insert(listItems, {
                    key = np.key,
                    name = np.name,
                    badge = string.format(L["%d/%d 差%d"], np.exploreCur or 0, np.exploreMax or 0, np.exploreMissing or 0),
                    theme = "teal",
                })
            end
            emptyMsg = L["当前大陆暂无差 1-3 处即可制霸的地图，试试切换到另一块大陆看看！"]
        end

        local ry = 0
        if self.radarEmpty then self.radarEmpty:Hide() end
        if #listItems == 0 then
            if not self.radarEmpty then
                local empty = CreateFrame("Frame", nil, self.radarScroll.content)
                empty:SetSize(226, 56)
                empty.t = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                empty.t:SetPoint("TOPLEFT", 4, -6)
                empty.t:SetWidth(218)
                empty.t:SetJustifyH("LEFT")
                empty.t:SetSpacing(3)
                empty.t:SetTextColor(0.64, 0.58, 0.49)
                self.radarEmpty = empty
            end
            self.radarEmpty:ClearAllPoints()
            self.radarEmpty:SetPoint("TOPLEFT", 0, 0)
            self.radarEmpty.t:SetText(emptyMsg)
            self.radarEmpty:Show()
            ry = 58
        else
            for idx = 1, math.min(14, #listItems) do
                local item = listItems[idx]
                local row = self.radarPool[idx]
                if not row then
                    row = CreateFrame("Button", nil, self.radarScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row:SetSize(226, 30)
                    row.nm = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.nm:SetPoint("LEFT", 8, 0)
                    row.nm:SetWidth(128)
                    row.nm:SetJustifyH("LEFT")
                    row.nm:SetWordWrap(false)
                    row.cnt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.cnt:SetPoint("RIGHT", -8, 0)
                    self.radarPool[idx] = row
                end
                local isSel = (selPin and item.key == selPin.key) or (zoomZoneKey == item.key)
                if item.theme == "red" then
                    C.ApplyBox(row, isSel and { 0.24, 0.08, 0.08, 0.96 } or { 0.11, 0.055, 0.055, 0.92 },
                        isSel and { 0.96, 0.42, 0.36, 1.0 } or { 0.62, 0.24, 0.22, 0.72 }, 1)
                    row.cnt:SetTextColor(0.98, 0.52, 0.46)
                elseif item.theme == "gold" then
                    C.ApplyBox(row, isSel and { 0.22, 0.16, 0.07, 0.96 } or { 0.095, 0.08, 0.055, 0.92 },
                        isSel and { 0.98, 0.80, 0.36, 1.0 } or { 0.58, 0.46, 0.22, 0.72 }, 1)
                    row.cnt:SetTextColor(0.96, 0.82, 0.46)
                else
                    C.ApplyBox(row, isSel and { 0.12, 0.22, 0.21, 0.96 } or { 0.065, 0.085, 0.082, 0.92 },
                        isSel and { 0.42, 0.94, 0.88, 1.0 } or { 0.24, 0.56, 0.52, 0.70 }, 1)
                    row.cnt:SetTextColor(0.46, 0.94, 0.88)
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -ry)
                row.nm:SetText(item.name)
                row.nm:SetTextColor(isSel and 1.0 or 0.92, isSel and 0.95 or 0.88, isSel and 0.72 or 0.78)
                row.cnt:SetText(item.badge)
                local itemRef = item
                row:SetScript("OnClick", function()
                    selectedZoneKey = itemRef.key
                    if lensMode == "death" and itemRef.canZoom then
                        zoomZoneKey = itemRef.key
                        ResetMapTransform()
                    end
                    v:Refresh()
                end)
                row:Show()
                ry = ry + 34
            end
        end
        self.radarScroll:SetContentHeight(math.max(10, ry))
    end

    function v:SetAtlasLens(nextLens, nextZoomZone)
        subMode = "atlas"
        if AC.SetSubTabState then AC.SetSubTabState("journey", "atlas") end
        if nextLens == "explore" or nextLens == "footprint" or nextLens == "death" then
            lensMode = nextLens
        end
        zoomZoneKey = nextZoomZone
        ResetMapTransform()
        if nextZoomZone then selectedZoneKey = nextZoomZone end
        self:Refresh()
    end

    return v
end
