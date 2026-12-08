-- ForeverTale: View 02 — Interactive Cartographic Blizzard Atlas 2.1 (山河行纪 · 足迹地图)
-- Clean 3-Zone Cartography Architecture:
--   * Top Control Bar: Region (去哪看) | Lens (看什么) | Locate Me (定位我) — zero duplicate actions
--   * Left Map + 3-Layer Summary Strip: 3:2 native Blizzard map, 8-dir pin-aware collision-free labels,
--     strict lens purity (flight arcs only in Footprint lens), zero floating ocean clutter, zero truncation
--   * Right 2-Card Workbench: Clean Selected-Zone Inspector (header Archive/Pin + compact metric strip +
--     1-click subzone nav list + 2 never-duplicated primary buttons) + Ordered Zone Directory / Leaderboard
--   * Zero idle OnUpdate, zero WorldMapFrame taint, pooled regions, Lua 5.1 safe (<15 upvalues per closure)

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local VV = AC.VisualViews
local CONTENT_W = VV.CONTENT_W
local CONTENT_H = VV.CONTENT_H
local ClearPool = VV.ClearPool

local MAP_W, MAP_H = 582, 392
local BASE_W, BASE_H = MAP_W - 4, MAP_H - 4 -- 578 x 388 = exact 3:2 Blizzard map ratio
local RIGHT_X = MAP_W + 10
local RIGHT_W = CONTENT_W - RIGHT_X -- 262px
local BAR_W = 558

local function GetC()
    return AC.Charts
end

local function GetSkin()
    return AC.Theme and AC.Theme.Get and AC.Theme.Get() or nil
end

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
        return 0.94 + k * 0.06, 0.28 - k * 0.14, 0.24 - k * 0.12
    else
        local k = math.min(1, (t - 0.45) / 0.55)
        return 1.00, 0.14 - k * 0.08, 0.12 - k * 0.04
    end
end

local function SetBarFill(tex, maxW, pct, r1, g1, b1, r2, g2, b2)
    local p = math.max(0, math.min(1, pct or 0))
    if p <= 0.001 then
        tex:SetWidth(1)
        tex:Hide()
        return
    end
    tex:Show()
    local w = math.max(4, math.floor(maxW * p))
    tex:SetWidth(w)
    if AC.Surface and AC.Surface.SetHorizontalGradient then
        AC.Surface.SetHorizontalGradient(tex, r1, g1, b1, 0.95, r2, g2, b2, 0.98)
    else
        tex:SetColorTexture(r2, g2, b2, 0.95)
    end
end

-- Safe width estimation so freshly-set CJK labels never under-report width before layout
local function EstimateTagWidth(fs, text)
    local sw = (fs and fs.GetStringWidth and fs:GetStringWidth()) or 0
    local bytes = type(text) == "string" and #text or 4
    -- UTF-8 CJK char = 3 bytes (~11px), ASCII = 1 byte (~6.5px) -> ~4.2px per byte safe floor
    local est = math.floor(bytes * 4.1)
    return math.max(44, math.ceil(math.max(sw, est) + 12))
end

-- 8-direction pin-aware collision-free label placer (never overlaps other labels OR other zone pins!)
local function CreateTagPlacer(cw, ch, pinObstacles)
    local placed = {}
    local pins = pinObstacles or {}

    local function fits(rx, ry, rw, rh, selfKey)
        if rx < 6 or ry < 30 or (rx + rw) > (cw - 6) or (ry + rh) > (ch - 26) then
            return false
        end
        for _, b in ipairs(placed) do
            if not (rx + rw + 8 < b.x or rx > b.x + b.w + 8 or ry + rh + 6 < b.y or ry > b.y + b.h + 6) then
                return false
            end
        end
        for _, o in ipairs(pins) do
            if o.key ~= selfKey then
                if not (rx + rw + 3 < (o.x - 10) or rx > (o.x + 10) + 3 or ry + rh + 3 < (o.y - 10) or ry > (o.y + 10) + 3) then
                    return false
                end
            end
        end
        return true
    end

    return function(px, py, tw, th, forcePlace, selfKey)
        local candidates = {
            { rx = px + 13,       ry = py - th * 0.5, pt = "LEFT",        rel = "RIGHT",       ox = 4,  oy = 0  },
            { rx = px - 13 - tw,  ry = py - th * 0.5, pt = "RIGHT",       rel = "LEFT",        ox = -4, oy = 0  },
            { rx = px - tw * 0.5, ry = py - 13 - th,  pt = "BOTTOM",      rel = "TOP",         ox = 0,  oy = 4  },
            { rx = px - tw * 0.5, ry = py + 13,       pt = "TOP",         rel = "BOTTOM",      ox = 0,  oy = -4 },
            { rx = px + 10,       ry = py - 10 - th,  pt = "BOTTOMLEFT",  rel = "TOPRIGHT",    ox = 2,  oy = 2  },
            { rx = px - 10 - tw,  ry = py - 10 - th,  pt = "BOTTOMRIGHT", rel = "TOPLEFT",     ox = -2, oy = 2  },
            { rx = px + 10,       ry = py + 10,       pt = "TOPLEFT",     rel = "BOTTOMRIGHT", ox = 2,  oy = -2 },
            { rx = px - 10 - tw,  ry = py + 10,       pt = "TOPRIGHT",    rel = "BOTTOMLEFT",  ox = -2, oy = -2 },
        }
        for _, c in ipairs(candidates) do
            if fits(c.rx, c.ry, tw, th, selfKey) then
                table.insert(placed, { x = c.rx, y = c.ry, w = tw, h = th })
                return c
            end
        end
        if forcePlace then
            -- Try ignoring pin obstacles first, still avoiding existing labels
            for _, c in ipairs(candidates) do
                if c.rx >= 6 and c.ry >= 30 and (c.rx + tw) <= (cw - 6) and (c.ry + th) <= (ch - 26) then
                    local hit = false
                    for _, b in ipairs(placed) do
                        if not (c.rx + tw + 4 < b.x or c.rx > b.x + b.w + 4 or c.ry + th + 3 < b.y or c.ry > b.y + b.h + 3) then
                            hit = true
                            break
                        end
                    end
                    if not hit then
                        table.insert(placed, { x = c.rx, y = c.ry, w = tw, h = th })
                        return c
                    end
                end
            end
            local c = (px + 13 + tw > cw - 8) and candidates[2] or candidates[1]
            table.insert(placed, { x = c.rx, y = c.ry, w = tw, h = th })
            return c
        end
        return nil
    end
end

local function GetPalette()
    local sk = GetSkin()
    return {
        gold  = (sk and sk.textGold)    or { 0.96, 0.82, 0.46 },
        pri   = (sk and sk.textPrimary) or { 0.94, 0.90, 0.82 },
        sub   = (sk and sk.textSub)     or { 0.78, 0.72, 0.62 },
        muted = (sk and sk.textMuted)   or { 0.58, 0.52, 0.44 },
        teal  = (sk and sk.textTeal)    or { 0.42, 0.92, 0.88 },
        red   = (sk and sk.textRed)     or { 0.96, 0.48, 0.44 },
        green = (sk and sk.textGreen)   or { 0.42, 0.92, 0.60 },
    }
end

-- ============================================================================
-- VIEW 02: 山河行纪「艾泽拉斯交互式实景足迹地图 2.1」(854 x 600)
-- ============================================================================
function VV.BuildAtlasJourneyView(parent, ctx, legacyFallbackBuilder)
    local C = GetC()
    local Atlas = AC.AtlasData
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- Consolidated state, widget, and helper tables (strictly < 15 Lua 5.1 upvalues per closure)
    local st = {
        subMode = "atlas", -- "atlas" | "classic"
        viewMode = (Atlas and Atlas.GetPlayerContinent and Atlas.GetPlayerContinent()) or "EK", -- "EK" | "KAL" | "WORLD"
        lensMode = "explore", -- "explore" | "footprint" | "death"
        exploreListFilter = "near", -- "near" | "all"
        zoomZoneKey = nil,
        selectedZoneKey = nil,
        selectedDeathIdx = nil,
        showFlightArcs = true, -- Only rendered in Footprint lens!
        labelDensity = "smart", -- "smart" | "minimal" | "all"
        showExploredPins = true,
        showSweepRoute = true,
        mapZoom = 1.0,
        panX = 0,
        panY = 0,
        curViewMapID = (Atlas and Atlas.MAP_IDS and Atlas.MAP_IDS.EK) or 1415,
        curCw = BASE_W,
        curCh = BASE_H,
        curPinsByKey = {},
        curSubPinsByName = {},
        curDeathPinsByIdx = {},
        coordDefaultText = "",
        dragStartX = nil,
        dragStartY = nil,
        dragPanX = 0,
        dragPanY = 0,
        isMouseOverCanvas = false,
        coordAccum = 0,
    }
    local ui = {}
    local fn = {}

    ui.atlasHost = CreateFrame("Frame", nil, v)
    ui.atlasHost:SetPoint("TOPLEFT", 0, 0)
    ui.atlasHost:SetSize(CONTENT_W, CONTENT_H)

    ui.classicHost = CreateFrame("Frame", nil, v)
    ui.classicHost:SetPoint("TOPLEFT", 0, 0)
    ui.classicHost:SetSize(CONTENT_W, CONTENT_H)
    ui.classicHost:Hide()
    if type(legacyFallbackBuilder) == "function" then
        v.legacyView = legacyFallbackBuilder(ui.classicHost)
    end

    function fn.ResetMapTransform()
        st.mapZoom = 1.0
        st.panX, st.panY = 0, 0
    end

    -- ========================================================================
    -- ZONE A: CLEAN 3-GROUP TOP TOOLBAR (Region | Lens | Locate Me)
    -- ========================================================================
    ui.contBtns = {}
    local bEK    = C.CreatePillButton(ui.atlasHost, L["东部王国"], 72, 25, function() st.zoomZoneKey = nil; st.selectedDeathIdx = nil; fn.ResetMapTransform(); st.viewMode = "EK";    st.selectedZoneKey = nil; v:Refresh() end)
    local bKAL   = C.CreatePillButton(ui.atlasHost, L["卡利姆多"], 72, 25, function() st.zoomZoneKey = nil; st.selectedDeathIdx = nil; fn.ResetMapTransform(); st.viewMode = "KAL";   st.selectedZoneKey = nil; v:Refresh() end)
    local bWORLD = C.CreatePillButton(ui.atlasHost, L["全景"],     50, 25, function() st.zoomZoneKey = nil; st.selectedDeathIdx = nil; fn.ResetMapTransform(); st.viewMode = "WORLD"; st.selectedZoneKey = nil; v:Refresh() end)
    ui.contBtns.EK, ui.contBtns.KAL, ui.contBtns.WORLD = bEK, bKAL, bWORLD

    local nextX = VV.LayoutPillRow({ bEK, bKAL, bWORLD }, 0, 0, 5)

    local barSep = ui.atlasHost:CreateTexture(nil, "ARTWORK")
    barSep:SetPoint("TOPLEFT", nextX + 6, -4)
    barSep:SetSize(1, 17)
    barSep:SetColorTexture(0.56, 0.45, 0.26, 0.50)

    ui.bExpLens   = C.CreatePillButton(ui.atlasHost, L["★ 探索制霸"], 88, 25, function() st.selectedDeathIdx = nil; st.lensMode = "explore";   v:Refresh() end, true)
    ui.bFpLens    = C.CreatePillButton(ui.atlasHost, L["足迹热力"],   76, 25, function() st.selectedDeathIdx = nil; st.lensMode = "footprint"; v:Refresh() end)
    ui.bDeathLens = C.CreatePillButton(ui.atlasHost, L["死亡修罗场"], 84, 25, function() st.selectedDeathIdx = nil; st.lensMode = "death";     v:Refresh() end)
    VV.LayoutPillRow({ ui.bExpLens, ui.bFpLens, ui.bDeathLens }, nextX + 16, 0, 5)

    ui.locateBtn = C.CreatePillButton(ui.atlasHost, L["◎ 定位我"], 84, 25, function()
        local pInfo = Atlas and Atlas.GetPlayerPositionOnMap and Atlas.GetPlayerPositionOnMap(nil)
        if not pInfo or not pInfo.curZoneKey or pInfo.curZoneKey == "" then
            AC.Print(L["当前位于副本或无法获取野外坐标。"])
            return
        end
        local cont = pInfo.curCont or (Atlas.GetPlayerContinent and Atlas.GetPlayerContinent()) or "EK"
        local curKey = pInfo.curZoneKey
        local mid = Atlas.ResolveZoneMapID and Atlas.ResolveZoneMapID(curKey, ctx.getCharKey()) or pInfo.curMapId
        if st.zoomZoneKey == curKey then
            fn.ResetMapTransform()
        elseif st.selectedZoneKey == curKey and st.viewMode == cont and mid and mid > 0 then
            st.zoomZoneKey = curKey
            fn.ResetMapTransform()
        else
            st.viewMode = cont
            st.zoomZoneKey = nil
            st.selectedZoneKey = curKey
            fn.ResetMapTransform()
        end
        if AC.Audio and AC.Audio.Play then AC.Audio.Play("subtle_ping") end
        v:Refresh()
    end)
    ui.locateBtn:SetPoint("TOPRIGHT", 0, 0)

    -- ========================================================================
    -- ZONE B (TOP): INTERACTIVE BLIZZARD MAP CANVAS (582 x 392, exact 3:2)
    -- ========================================================================
    local mapFrame = C.CreateCard(ui.atlasHost, MAP_W, MAP_H, C.COLORS.borderGold, { keepDark = true })
    mapFrame:SetPoint("TOPLEFT", 0, -34)

    ui.mapCanvas = CreateFrame("Frame", nil, mapFrame)
    ui.mapCanvas:SetPoint("TOPLEFT", 2, -2)
    ui.mapCanvas:SetSize(BASE_W, BASE_H)
    ui.mapCanvas:EnableMouse(true)
    if type(ui.mapCanvas.EnableMouseWheel) == "function" then ui.mapCanvas:EnableMouseWheel(true) end
    if type(ui.mapCanvas.SetClipsChildren) == "function" then ui.mapCanvas:SetClipsChildren(true) end

    ui.mapLayer = CreateFrame("Frame", nil, ui.mapCanvas)
    ui.mapLayer:SetPoint("TOPLEFT", ui.mapCanvas, "TOPLEFT", 0, 0)
    ui.mapLayer:SetSize(BASE_W, BASE_H)
    v.mapLayer = ui.mapLayer

    ui.fallbackBg = ui.mapLayer:CreateTexture(nil, "BACKGROUND", nil, -2)
    ui.fallbackBg:SetAllPoints(ui.mapLayer)
    if AC.Surface and AC.Surface.SetVerticalGradient then
        AC.Surface.SetVerticalGradient(ui.fallbackBg, 0.08, 0.13, 0.18, 1.0, 0.04, 0.07, 0.11, 1.0)
    else
        ui.fallbackBg:SetColorTexture(0.06, 0.10, 0.14, 1.0)
    end

    -- Hover & Selection overlays (ALWAYS ADD blend -> zero black rectangles!)
    ui.hoverHlTex = ui.mapLayer:CreateTexture(nil, "BORDER", nil, 4)
    if type(ui.hoverHlTex.SetBlendMode) == "function" then ui.hoverHlTex:SetBlendMode("ADD") end
    ui.hoverHlTex:Hide()

    ui.hoverRing = ui.mapLayer:CreateTexture(nil, "ARTWORK", nil, 5)
    ui.hoverRing:SetTexture(Atlas and Atlas.RING_TEXTURE or "Interface\\Buttons\\WHITE8x8")
    if type(ui.hoverRing.SetBlendMode) == "function" then ui.hoverRing:SetBlendMode("ADD") end
    ui.hoverRing:Hide()

    ui.selRing = ui.mapLayer:CreateTexture(nil, "ARTWORK", nil, 4)
    ui.selRing:SetTexture(Atlas and Atlas.RING_TEXTURE or "Interface\\Buttons\\WHITE8x8")
    if type(ui.selRing.SetBlendMode) == "function" then ui.selRing:SetBlendMode("ADD") end
    ui.selRing:Hide()

    -- Live "You Are Here" Player Marker
    local pm = CreateFrame("Frame", nil, ui.mapLayer)
    pm:SetSize(22, 22)
    pm:SetFrameLevel(29)
    pm:EnableMouse(true)
    pm.halo = pm:CreateTexture(nil, "BACKGROUND")
    pm.halo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
    pm.halo:SetSize(30, 30)
    pm.halo:SetPoint("CENTER", 0, 0)
    if type(pm.halo.SetBlendMode) == "function" then pm.halo:SetBlendMode("ADD") end
    pm.halo:SetVertexColor(0.28, 0.96, 0.62, 0.65)
    pm.ring = pm:CreateTexture(nil, "BORDER")
    pm.ring:SetTexture(Atlas and Atlas.RING_TEXTURE or "Interface\\Buttons\\WHITE8x8")
    pm.ring:SetSize(18, 18)
    pm.ring:SetPoint("CENTER", 0, 0)
    if type(pm.ring.SetBlendMode) == "function" then pm.ring:SetBlendMode("ADD") end
    pm.ring:SetVertexColor(0.42, 0.98, 0.72, 0.88)
    pm.arrow = pm:CreateTexture(nil, "OVERLAY")
    pm.arrow:SetTexture((Atlas and (Atlas.ARROW_TEXTURE or Atlas.DOT_TEXTURE)) or "Interface\\Buttons\\WHITE8x8")
    pm.arrow:SetSize(15, 15)
    pm.arrow:SetPoint("CENTER", 0, 0)
    pm.arrow:SetVertexColor(0.98, 0.96, 0.72, 1.0)
    pm:Hide()
    ui.playerMarker = pm

    v.mapTiles = {}
    v.heatPool = {}
    v.arcDots = {}
    v.pinPool = {}
    v.subPinPool = {}
    v.deathDotPool = {}
    v.subRowPool = {}
    v.radarPool = {}

    function fn.ClearHoverFeedback()
        ui.hoverHlTex:Hide()
        ui.hoverRing:Hide()
    end

    function fn.ShowZoneHoverFeedback(pin)
        if not pin or st.zoomZoneKey then
            fn.ClearHoverFeedback()
            return
        end
        local px, py = pin.x * st.curCw, pin.y * st.curCh
        ui.hoverRing:ClearAllPoints()
        ui.hoverRing:SetSize(32, 32)
        ui.hoverRing:SetPoint("CENTER", ui.mapLayer, "TOPLEFT", px, -py)
        if st.lensMode == "death" and (pin.deaths or 0) > 0 then
            ui.hoverRing:SetVertexColor(1.0, 0.42, 0.34, 0.95)
        elseif pin.isNear then
            ui.hoverRing:SetVertexColor(0.38, 0.98, 0.92, 0.95)
        else
            ui.hoverRing:SetVertexColor(1.0, 0.88, 0.42, 0.95)
        end
        ui.hoverRing:Show()

        if (st.viewMode == "EK" or st.viewMode == "KAL") and Atlas and Atlas.GetZoneHighlight then
            local hl = Atlas.GetZoneHighlight(st.curViewMapID, pin.x, pin.y, pin.minX, pin.maxX, pin.minY, pin.maxY)
            if hl then
                ui.hoverHlTex:ClearAllPoints()
                ui.hoverHlTex:SetTexCoord(0, 1, 0, 1)
                if hl.fileDataID and hl.fileDataID > 0 then
                    ui.hoverHlTex:SetTexture(hl.fileDataID)
                    ui.hoverHlTex:SetTexCoord(0, hl.texPctX, 0, hl.texPctY)
                elseif hl.atlasID and hl.atlasID ~= "" and type(ui.hoverHlTex.SetAtlas) == "function" then
                    ui.hoverHlTex:SetAtlas(hl.atlasID, false)
                end
                ui.hoverHlTex:SetSize(hl.texX * st.curCw, hl.texY * st.curCh)
                ui.hoverHlTex:SetPoint("TOPLEFT", ui.mapLayer, "TOPLEFT", hl.offX * st.curCw, -hl.offY * st.curCh)
                if type(ui.hoverHlTex.SetBlendMode) == "function" then ui.hoverHlTex:SetBlendMode("ADD") end
                if st.lensMode == "death" and (pin.deaths or 0) > 0 then
                    ui.hoverHlTex:SetVertexColor(1.0, 0.32, 0.24, 0.52)
                elseif pin.isNear then
                    ui.hoverHlTex:SetVertexColor(0.32, 0.96, 0.90, 0.48)
                else
                    ui.hoverHlTex:SetVertexColor(1.0, 0.84, 0.36, 0.48)
                end
                ui.hoverHlTex:Show()
            else
                ui.hoverHlTex:Hide()
            end
        else
            ui.hoverHlTex:Hide()
        end
    end

    function fn.ShowSubPinHoverFeedback(subName)
        local sp = subName and st.curSubPinsByName[subName] or nil
        if not sp or not sp._px or not sp._py then
            ui.hoverRing:Hide()
            return
        end
        ui.hoverRing:ClearAllPoints()
        ui.hoverRing:SetSize(28, 28)
        ui.hoverRing:SetPoint("CENTER", ui.mapLayer, "TOPLEFT", sp._px, -sp._py)
        ui.hoverRing:SetVertexColor(1.0, 0.88, 0.38, 0.98)
        ui.hoverRing:Show()
    end

    function fn.ShowDeathPinHoverFeedback(dIdx)
        local dp = dIdx and st.curDeathPinsByIdx[dIdx] or nil
        if not dp or not dp._px or not dp._py then
            ui.hoverRing:Hide()
            return
        end
        ui.hoverRing:ClearAllPoints()
        ui.hoverRing:SetSize(32, 32)
        ui.hoverRing:SetPoint("CENTER", ui.mapLayer, "TOPLEFT", dp._px, -dp._py)
        ui.hoverRing:SetVertexColor(1.0, 0.42, 0.32, 0.98)
        ui.hoverRing:Show()
    end

    function fn.ApplyLayerTransform()
        local lw = BASE_W * st.mapZoom
        local lh = BASE_H * st.mapZoom
        local maxX = math.max(0, lw - BASE_W)
        local maxY = math.max(0, lh - BASE_H)
        st.panX = math.max(0, math.min(maxX, st.panX))
        st.panY = math.max(0, math.min(maxY, st.panY))
        ui.mapLayer:SetSize(lw, lh)
        ui.mapLayer:ClearAllPoints()
        ui.mapLayer:SetPoint("TOPLEFT", ui.mapCanvas, "TOPLEFT", -st.panX, st.panY)
        st.curCw, st.curCh = lw, lh
        if v.zoomPctBtn and v.zoomPctBtn.label then
            v.zoomPctBtn.label:SetText(string.format("%d%%", math.floor(st.mapZoom * 100 + 0.5)))
        end
        return lw, lh
    end

    function fn.SetMapZoom(nextZoom, pivotX, pivotY, skipRefresh)
        local oldZoom = st.mapZoom
        local nz = math.max(1.0, math.min(3.0, tonumber(nextZoom) or 1.0))
        if nz < 1.04 then nz = 1.0 end
        local mx = pivotX or (BASE_W * 0.5)
        local my = pivotY or (BASE_H * 0.5)
        local u = (mx + st.panX) / math.max(1, BASE_W * oldZoom)
        local vp = (my + st.panY) / math.max(1, BASE_H * oldZoom)
        st.mapZoom = nz
        if st.mapZoom <= 1.001 then
            st.panX, st.panY = 0, 0
        else
            st.panX = u * (BASE_W * st.mapZoom) - mx
            st.panY = vp * (BASE_H * st.mapZoom) - my
        end
        fn.ApplyLayerTransform()
        if not skipRefresh then v:Refresh() end
    end

    -- Minimal, unobtrusive in-map controls (Zoom pill top-right; Breadcrumb ONLY in single-zone view!)
    local zoomOutBtn = C.CreatePillButton(ui.mapCanvas, "-", 22, 21, function() fn.SetMapZoom(st.mapZoom - 0.35, BASE_W * 0.5, BASE_H * 0.5, false) end)
    zoomOutBtn:SetPoint("TOPRIGHT", -72, -8)
    zoomOutBtn:SetFrameLevel(36)

    v.zoomPctBtn = C.CreatePillButton(ui.mapCanvas, "100%", 42, 21, function() fn.SetMapZoom(1.0, BASE_W * 0.5, BASE_H * 0.5, false) end)
    v.zoomPctBtn:SetPoint("TOPRIGHT", -30, -8)
    v.zoomPctBtn:SetFrameLevel(36)

    local zoomInBtn = C.CreatePillButton(ui.mapCanvas, "+", 22, 21, function() fn.SetMapZoom(st.mapZoom + 0.35, BASE_W * 0.5, BASE_H * 0.5, false) end)
    zoomInBtn:SetPoint("TOPRIGHT", -8, -8)
    zoomInBtn:SetFrameLevel(36)

    ui.backContBtn = C.CreatePillButton(ui.mapCanvas, L["< 返回大陆"], 92, 23, function()
        st.zoomZoneKey = nil
        st.selectedDeathIdx = nil
        fn.ResetMapTransform()
        v:Refresh()
    end, true)
    ui.backContBtn:SetPoint("TOPLEFT", 8, -8)
    ui.backContBtn:SetFrameLevel(36)
    ui.backContBtn:Hide()

    ui.zoneTitlePill = CreateFrame("Frame", nil, ui.mapCanvas)
    ui.zoneTitlePill:SetPoint("LEFT", ui.backContBtn, "RIGHT", 6, 0)
    ui.zoneTitlePill:SetHeight(23)
    ui.zoneTitlePill:SetFrameLevel(36)
    C.ApplyBox(ui.zoneTitlePill, { 0.055, 0.048, 0.040, 0.88 }, { 0.72, 0.56, 0.26, 0.78 }, 1, { keepDark = true })
    ui.zoneTitleTxt = ui.zoneTitlePill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.zoneTitleTxt:SetPoint("CENTER", 0, 0)
    ui.zoneTitleTxt:SetTextColor(0.99, 0.90, 0.64)
    ui.zoneTitlePill:Hide()

    ui.coordPill = CreateFrame("Frame", nil, ui.mapCanvas)
    ui.coordPill:SetPoint("BOTTOMLEFT", 8, 8)
    ui.coordPill:SetHeight(21)
    ui.coordPill:SetFrameLevel(36)
    C.ApplyBox(ui.coordPill, { 0.05, 0.044, 0.036, 0.82 }, { 0.56, 0.46, 0.26, 0.68 }, 1, { keepDark = true })
    ui.coordTxt = ui.coordPill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.coordTxt:SetPoint("CENTER", 0, 0)
    ui.coordTxt:SetTextColor(0.88, 0.84, 0.72)
    ui.coordPill:Hide()

    function fn.UpdateCoordPillText(txt)
        ui.coordTxt:SetText(txt)
        ui.coordPill:SetWidth(math.min(BASE_W - 20, math.max(120, math.ceil((ui.coordTxt:GetStringWidth() or 140) + 18))))
    end

    function fn.SyncCanvasOnUpdate()
        if st.dragStartX or (st.isMouseOverCanvas and st.zoomZoneKey ~= nil) then
            ui.mapCanvas:SetScript("OnUpdate", function(s, elapsed)
                if st.dragStartX and type(GetCursorPosition) == "function" then
                    local nx, ny = GetCursorPosition()
                    local es = (type(s.GetEffectiveScale) == "function" and s:GetEffectiveScale()) or 1
                    if nx and ny and es > 0 then
                        st.panX = st.dragPanX - ((nx / es) - st.dragStartX)
                        st.panY = st.dragPanY + ((ny / es) - st.dragStartY)
                        fn.ApplyLayerTransform()
                    end
                    return
                end
                if st.isMouseOverCanvas and st.zoomZoneKey ~= nil then
                    st.coordAccum = st.coordAccum + (elapsed or 0)
                    if st.coordAccum < 0.08 then return end
                    st.coordAccum = 0
                    if type(GetCursorPosition) == "function" and type(s.GetEffectiveScale) == "function"
                        and type(s.GetLeft) == "function" and type(s.GetTop) == "function" then
                        local cx, cy = GetCursorPosition()
                        local es = s:GetEffectiveScale() or 1
                        local lf, tp = s:GetLeft(), s:GetTop()
                        if cx and cy and es > 0 and lf and tp then
                            local mx = (cx / es) - lf
                            local my = tp - (cy / es)
                            if mx >= 0 and mx <= BASE_W and my >= 0 and my <= BASE_H then
                                local gx = ((mx + st.panX) / math.max(1, st.curCw)) * 100
                                local gy = ((my + st.panY) / math.max(1, st.curCh)) * 100
                                fn.UpdateCoordPillText(string.format("|cFF5EECE0(%.1f, %.1f)|r  %s", gx, gy, st.coordDefaultText))
                            end
                        end
                    end
                    return
                end
                s:SetScript("OnUpdate", nil)
            end)
        else
            ui.mapCanvas:SetScript("OnUpdate", nil)
        end
    end

    function fn.StopMapInteractions()
        st.dragStartX = nil
        st.isMouseOverCanvas = false
        ui.mapCanvas:SetScript("OnUpdate", nil)
        fn.ClearHoverFeedback()
    end

    function fn.HandleMapRightClick()
        if st.mapZoom > 1.01 then
            fn.SetMapZoom(1.0, nil, nil, false)
        elseif st.zoomZoneKey then
            st.zoomZoneKey = nil
            st.selectedDeathIdx = nil
            fn.ResetMapTransform()
            if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_tab") end
            v:Refresh()
        elseif st.viewMode ~= "WORLD" then
            st.viewMode = "WORLD"
            fn.ResetMapTransform()
            if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_tab") end
            v:Refresh()
        end
    end

    ui.mapCanvas:SetScript("OnMouseWheel", function(self, delta)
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
        fn.SetMapZoom(st.mapZoom + ((delta and delta > 0) and 0.35 or -0.35), mx, my, false)
    end)
    ui.mapCanvas:SetScript("OnEnter", function() st.isMouseOverCanvas = true; fn.SyncCanvasOnUpdate() end)
    ui.mapCanvas:SetScript("OnLeave", function()
        st.isMouseOverCanvas = false
        if st.zoomZoneKey and st.coordDefaultText ~= "" then fn.UpdateCoordPillText(st.coordDefaultText) end
        fn.SyncCanvasOnUpdate()
    end)
    ui.mapCanvas:SetScript("OnMouseDown", function(self, btn)
        if btn == "RightButton" then fn.HandleMapRightClick(); return end
        if btn == "LeftButton" and st.mapZoom > 1.01 and type(GetCursorPosition) == "function" then
            local cx, cy = GetCursorPosition()
            local sc = (type(self.GetEffectiveScale) == "function" and self:GetEffectiveScale()) or 1
            if cx and cy and sc > 0 then
                st.dragStartX, st.dragStartY = cx / sc, cy / sc
                st.dragPanX, st.dragPanY = st.panX, st.panY
                fn.SyncCanvasOnUpdate()
            end
        end
    end)
    ui.mapCanvas:SetScript("OnMouseUp", function() st.dragStartX = nil; fn.SyncCanvasOnUpdate() end)
    v:SetScript("OnHide", fn.StopMapInteractions)

    -- ========================================================================
    -- ZONE B (BOTTOM): 3-LAYER ORDERLY SUMMARY STRIP (582 x 166, ZERO TRUNCATION!)
    --   Row 1: Legend (Left) + Relevant Layer Toggles (Right)
    --   Row 2: Progress Label + Full-Width Bar
    --   Row 3: 3 Spacious Symmetric Metric Cards (Label + Big Value + Micro-Caption)
    -- ========================================================================
    local legCard = C.CreateCard(ui.atlasHost, MAP_W, 166, C.COLORS.borderSubtle)
    legCard:SetPoint("TOPLEFT", 0, -(MAP_H + 42))

    v.legLine = legCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.legLine:SetPoint("TOPLEFT", 12, -13)
    v.legLine:SetWidth(366)
    v.legLine:SetJustifyH("LEFT")
    v.legLine:SetWordWrap(false)

    ui.togArcBtn = C.CreatePillButton(legCard, L["航线: 开"], 66, 21, function() st.showFlightArcs = not st.showFlightArcs; v:Refresh() end)
    ui.togLblBtn = C.CreatePillButton(legCard, L["标签: 智能"], 76, 21, function()
        if st.labelDensity == "smart" then st.labelDensity = "minimal"
        elseif st.labelDensity == "minimal" then st.labelDensity = "all"
        else st.labelDensity = "smart" end
        v:Refresh()
    end)
    ui.togExploredBtn = C.CreatePillButton(legCard, L["已探点: 开"], 76, 21, function() st.showExploredPins = not st.showExploredPins; v:Refresh() end)
    ui.togRouteBtn    = C.CreatePillButton(legCard, L["开雾线: 开"], 76, 21, function() st.showSweepRoute = not st.showSweepRoute; v:Refresh() end)
    ui.openWowMapBtn  = C.CreatePillButton(legCard, L["打开大地图"], 74, 21, function()
        local zMap = v._currentSingleMapId or (v._selectedPin and v._selectedPin.mapId)
        if zMap and zMap > 0 and AC.Navigator and AC.Navigator.OpenTargetMap then
            AC.Navigator.OpenTargetMap(zMap)
        end
    end)

    ui.togLblBtn:SetPoint("TOPRIGHT", -12, -9)
    ui.togArcBtn:SetPoint("RIGHT", ui.togLblBtn, "LEFT", -5, 0)
    ui.openWowMapBtn:SetPoint("TOPRIGHT", -12, -9)
    ui.togRouteBtn:SetPoint("RIGHT", ui.openWowMapBtn, "LEFT", -5, 0)
    ui.togExploredBtn:SetPoint("RIGHT", ui.togRouteBtn, "LEFT", -5, 0)

    local legDiv = legCard:CreateTexture(nil, "ARTWORK")
    legDiv:SetPoint("TOPLEFT", 12, -36)
    legDiv:SetSize(558, 1)
    legDiv:SetColorTexture(0.46, 0.36, 0.22, 0.30)

    v.lensBanner = legCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.lensBanner:SetPoint("TOPLEFT", 12, -43)
    v.lensBanner:SetWidth(360)
    v.lensBanner:SetJustifyH("LEFT")
    v.lensBanner:SetWordWrap(false)

    v.contBarPct = legCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.contBarPct:SetPoint("TOPRIGHT", -12, -43)
    v.contBarPct:SetJustifyH("RIGHT")

    local pTrack = CreateFrame("Frame", nil, legCard)
    pTrack:SetPoint("TOPLEFT", 12, -60)
    pTrack:SetSize(BAR_W, 7)
    C.ApplyBox(pTrack, { 0.08, 0.07, 0.055, 0.94 }, { 0.44, 0.36, 0.22, 0.65 }, 1)
    v.contBarFill = pTrack:CreateTexture(nil, "OVERLAY")
    v.contBarFill:SetPoint("LEFT", 1, 0)
    v.contBarFill:SetHeight(5)
    v.contBarFill:SetColorTexture(0.94, 0.76, 0.30, 0.95)

    v.statWells = {}
    for i = 1, 3 do
        local well = CreateFrame("Frame", nil, legCard)
        well:SetSize(180, 76)
        well:SetPoint("TOPLEFT", 12 + (i - 1) * 189, -76)
        C.ApplyBox(well, { 0.06, 0.052, 0.044, 0.90 }, { 0.36, 0.29, 0.19, 0.62 }, 1, { role = "well" })

        well.lbl = well:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        well.lbl:SetPoint("TOPLEFT", 10, -8)
        well.lbl:SetWidth(160)
        well.lbl:SetJustifyH("LEFT")
        well.lbl:SetWordWrap(false)

        well.val = well:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        well.val:SetPoint("TOPLEFT", 10, -28)
        well.val:SetWidth(160)
        well.val:SetJustifyH("LEFT")
        well.val:SetWordWrap(false)

        well.sub = well:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        well.sub:SetPoint("BOTTOMLEFT", 10, 8)
        well.sub:SetWidth(160)
        well.sub:SetJustifyH("LEFT")
        well.sub:SetWordWrap(false)

        v.statWells[i] = well
    end

    -- ========================================================================
    -- ZONE C (TOP): CLEAN SELECTED-ZONE INSPECTOR (262 x 346)
    --   Header: Zone Name | [钉选] [档案 >]
    --   Compact Metrics Strip + Thin Progress Bar
    --   Generous Scrollable Sub-Zone / Death List
    --   Single 2-Button Action Row (NEVER duplicated!)
    -- ========================================================================
    local pc = C.CreateCard(ui.atlasHost, RIGHT_W, 346, C.COLORS.borderGold)
    pc:SetPoint("TOPLEFT", RIGHT_X, -34)

    v.pcTitle = pc:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.pcTitle:SetPoint("TOPLEFT", 12, -11)
    v.pcTitle:SetWidth(148)
    v.pcTitle:SetJustifyH("LEFT")
    v.pcTitle:SetWordWrap(false)

    v.pcDossierBtn = C.CreatePillButton(pc, L["档案 >"], 52, 20, function()
        if v._selectedPin and AC.Drill then
            AC.Drill.Push("zone_dossier", { zone = v._selectedPin.key, mapId = v._selectedPin.mapId }, v._selectedPin.name)
        end
    end)
    v.pcDossierBtn:SetPoint("TOPRIGHT", -10, -10)
    v.pcDossierBtn:SetWidth(52)

    v.pcPinBtn = C.CreatePillButton(pc, L["钉选"], 42, 20, function()
        if not v._selectedPin or not v._selectedPin.exploreId then return end
        if AC.Heritage and AC.Heritage.SetPinnedChallenge then
            AC.Heritage.SetPinnedChallenge(v._selectedPin.exploreId)
            v:Refresh()
        elseif AC.PinChallenge then
            AC.PinChallenge(v._selectedPin.exploreId)
            AC.Print(string.format(L["已将「%s」探索目标钉选至旅伴 HUD"], v._selectedPin.name))
            v:Refresh()
        end
    end)
    v.pcPinBtn:SetPoint("RIGHT", v.pcDossierBtn, "LEFT", -4, 0)
    v.pcPinBtn:SetWidth(42)

    local pcMetaStrip = CreateFrame("Frame", nil, pc)
    pcMetaStrip:SetPoint("TOPLEFT", 12, -36)
    pcMetaStrip:SetSize(RIGHT_W - 24, 24)
    C.ApplyBox(pcMetaStrip, { 0.055, 0.048, 0.040, 0.92 }, { 0.36, 0.29, 0.19, 0.65 }, 1, { role = "well" })

    v.pcMetaLeft = pcMetaStrip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.pcMetaLeft:SetPoint("LEFT", 8, 0)
    v.pcMetaLeft:SetWidth(134)
    v.pcMetaLeft:SetJustifyH("LEFT")
    v.pcMetaLeft:SetWordWrap(false)

    v.pcMetaRight = pcMetaStrip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.pcMetaRight:SetPoint("RIGHT", -8, 0)
    v.pcMetaRight:SetJustifyH("RIGHT")

    local pcBarTrack = CreateFrame("Frame", nil, pc)
    pcBarTrack:SetPoint("TOPLEFT", 12, -64)
    pcBarTrack:SetSize(RIGHT_W - 24, 5)
    C.ApplyBox(pcBarTrack, { 0.07, 0.06, 0.05, 0.90 }, { 0.34, 0.28, 0.18, 0.55 }, 1)
    v.pcBarFill = pcBarTrack:CreateTexture(nil, "OVERLAY")
    v.pcBarFill:SetPoint("LEFT", 1, 0)
    v.pcBarFill:SetHeight(3)

    v.pcListHead = pc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.pcListHead:SetPoint("TOPLEFT", 12, -76)
    v.pcListHead:SetWidth(166)
    v.pcListHead:SetJustifyH("LEFT")
    v.pcListHead:SetWordWrap(false)

    v.pcListHint = pc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.pcListHint:SetPoint("TOPRIGHT", -12, -77)
    v.pcListHint:SetJustifyH("RIGHT")

    v.subScroll = C.CreateScrollArea(pc, RIGHT_W - 20, 206)
    v.subScroll:SetPoint("TOPLEFT", 10, -95)

    local btnHalfW = 116
    v.pcEnterBtn = C.CreatePillButton(pc, L["进入实景单图"], btnHalfW, 26, function()
        if not v._selectedPin then return end
        if st.zoomZoneKey == v._selectedPin.key then
            st.zoomZoneKey = nil
        else
            local zMid = v._selectedPin.mapId or (Atlas and Atlas.ResolveZoneMapID and Atlas.ResolveZoneMapID(v._selectedPin.key, ctx.getCharKey()))
            if zMid and zMid > 0 then
                st.zoomZoneKey = v._selectedPin.key
            else
                AC.Print(L["该区域暂不支持单图实景视图。"])
                return
            end
        end
        st.selectedDeathIdx = nil
        fn.ResetMapTransform()
        if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_tab") end
        v:Refresh()
    end, true)
    v.pcEnterBtn:SetPoint("BOTTOMLEFT", 12, 11)
    v.pcEnterBtn:SetWidth(btnHalfW)

    v.pcActionBtn = C.CreatePillButton(pc, L["★ 顺路开雾"], btnHalfW, 26, function()
        if not v._selectedPin then return end
        if st.lensMode ~= "death" and (v._selectedPin.exploreMissing or 0) > 0 and AC.Navigator and AC.Navigator.StartExplorationChain then
            AC.Navigator.StartExplorationChain(v._selectedPin.key)
            v:Refresh()
        elseif v._selectedPin.mapId and v._selectedPin.mapId > 0 and AC.Navigator and AC.Navigator.OpenTargetMap then
            AC.Navigator.OpenTargetMap(v._selectedPin.mapId)
        end
    end, true)
    v.pcActionBtn:SetPoint("BOTTOMRIGHT", -12, 11)
    v.pcActionBtn:SetWidth(btnHalfW)

    -- ========================================================================
    -- ZONE C (BOTTOM): ORDERED ZONE DIRECTORY / LEADERBOARD (262 x 212)
    -- ========================================================================
    v.radarCard = C.CreateCard(ui.atlasHost, RIGHT_W, 212, { 0.28, 0.70, 0.66, 0.80 })
    v.radarCard:SetPoint("TOPLEFT", RIGHT_X, -388)

    v.rdHead = v.radarCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.rdHead:SetPoint("TOPLEFT", 12, -10)
    v.rdHead:SetWidth(190)
    v.rdHead:SetJustifyH("LEFT")
    v.rdHead:SetWordWrap(false)

    v.rdCount = v.radarCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.rdCount:SetPoint("TOPRIGHT", -12, -11)
    v.rdCount:SetJustifyH("RIGHT")

    -- 2 clean filter pills visible in Explore lens ("差1-3处" | "全部图")
    ui.rdNearBtn = C.CreatePillButton(v.radarCard, L["差1-3处"], 64, 20, function() st.exploreListFilter = "near"; v:Refresh() end)
    ui.rdNearBtn:SetPoint("TOPLEFT", 10, -8)
    ui.rdAllBtn  = C.CreatePillButton(v.radarCard, L["全部区域"], 66, 20, function() st.exploreListFilter = "all";  v:Refresh() end)
    ui.rdAllBtn:SetPoint("LEFT", ui.rdNearBtn, "RIGHT", 5, 0)

    v.radarScroll = C.CreateScrollArea(v.radarCard, RIGHT_W - 20, 170)
    v.radarScroll:SetPoint("TOPLEFT", 10, -33)

    -- ========================================================================
    -- CORE HELPERS ON fn TABLE
    -- ========================================================================
    function fn.AcquireHeatTex(idx, blendMode)
        local tex = v.heatPool[idx]
        if not tex then
            tex = ui.mapLayer:CreateTexture(nil, "BORDER", nil, 1)
            v.heatPool[idx] = tex
        end
        tex:ClearAllPoints()
        tex:SetTexCoord(0, 1, 0, 1)
        if type(tex.SetBlendMode) == "function" then
            tex:SetBlendMode(blendMode or "ADD")
        end
        return tex
    end

    function fn.SetStatWell(idx, lbl, val, sub, valRGB, pal)
        local w = v.statWells[idx]
        if not w then return end
        w.lbl:SetText(lbl or "")
        w.val:SetText(val or "--")
        w.sub:SetText(sub or "")
        local c = valRGB or pal.pri
        w.val:SetTextColor(c[1], c[2], c[3])
    end

    function fn.NavigateToSubzone(entry, zoneName)
        if not entry or not entry.mapId or entry.mapId <= 0 or not entry.x or not entry.y then
            AC.Print(L["无法解析该子区域的精确坐标。"])
            return
        end
        if AC.Navigator and AC.Navigator.SetWaypoint then
            local wantOpenMap = (type(IsShiftKeyDown) == "function" and IsShiftKeyDown() == true)
            AC.Navigator.SetWaypoint(entry.mapId, entry.x, entry.y, entry.name, {
                kind = "explore_chain",
                zoneKey = entry.zoneKey or zoneName or "",
                subzone = entry.name,
                achId = entry.achId,
                openMap = wantOpenMap,
            })
            v:Refresh()
        end
    end

    function fn.RenderPlayerMarker(targetMapID, cw, ch)
        local pInfo = Atlas and Atlas.GetPlayerPositionOnMap and Atlas.GetPlayerPositionOnMap(targetMapID)
        if pInfo and pInfo.x and pInfo.y then
            local px, py = pInfo.x * cw, pInfo.y * ch
            ui.playerMarker:ClearAllPoints()
            ui.playerMarker:SetPoint("CENTER", ui.mapLayer, "TOPLEFT", px, -py)
            if type(ui.playerMarker.arrow.SetRotation) == "function" then
                ui.playerMarker.arrow:SetRotation(pInfo.facing or 0)
            end
            ui.playerMarker:SetScript("OnEnter", function(s)
                if GameTooltip then
                    GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                    GameTooltip:SetText(L["你当前在这里"], 0.44, 0.98, 0.68)
                    GameTooltip:AddLine(string.format("%s (%.1f, %.1f)", pInfo.curZoneName or "", pInfo.x * 100, pInfo.y * 100), 0.94, 0.88, 0.72)
                    if not st.zoomZoneKey and pInfo.curZoneKey and pInfo.curZoneKey ~= "" then
                        GameTooltip:AddLine(L["左键：直接进入当前区域实景单图"], 0.56, 0.92, 0.86)
                    end
                    GameTooltip:Show()
                end
            end)
            ui.playerMarker:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            ui.playerMarker:SetScript("OnMouseDown", function(_, btn)
                if btn == "RightButton" then
                    fn.HandleMapRightClick()
                elseif btn == "LeftButton" and not st.zoomZoneKey and pInfo.curZoneKey and pInfo.curZoneKey ~= "" then
                    local mid = Atlas.ResolveZoneMapID and Atlas.ResolveZoneMapID(pInfo.curZoneKey, ctx.getCharKey()) or pInfo.curMapId
                    if mid and mid > 0 then
                        if pInfo.curCont then st.viewMode = pInfo.curCont end
                        st.selectedZoneKey = pInfo.curZoneKey
                        st.zoomZoneKey = pInfo.curZoneKey
                        st.selectedDeathIdx = nil
                        fn.ResetMapTransform()
                        if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_tab") end
                        v:Refresh()
                    end
                end
            end)
            ui.playerMarker:Show()
            return pInfo
        end
        ui.playerMarker:Hide()
        return pInfo
    end

    -- ========================================================================
    -- RIGHT INSPECTOR UPDATER (Zero Truncation, Zero Duplicate Buttons!)
    -- ========================================================================
    function fn.UpdatePostcard(pin, charKey, subInfo, deathInfo)
        v._selectedPin = pin
        local pal = GetPalette()

        v.pcTitle:SetTextColor(pal.gold[1], pal.gold[2], pal.gold[3])
        v.pcListHead:SetTextColor(pal.gold[1], pal.gold[2], pal.gold[3])
        v.pcListHint:SetTextColor(pal.muted[1], pal.muted[2], pal.muted[3])

        ClearPool(v.subRowPool)
        if v.subEmptyFrame then v.subEmptyFrame:Hide() end

        if not pin then
            v.pcTitle:SetText(L["点击地图任意区域"])
            v.pcMetaLeft:SetText(L["选择区域查看明细"])
            v.pcMetaLeft:SetTextColor(pal.sub[1], pal.sub[2], pal.sub[3])
            v.pcMetaRight:SetText("")
            v.pcListHead:SetText(L["子区域明细"])
            v.pcListHint:SetText("")
            v.pcEnterBtn:Hide()
            v.pcActionBtn:Hide()
            v.pcPinBtn:Hide()
            v.pcDossierBtn:Hide()
            SetBarFill(v.pcBarFill, RIGHT_W - 26, 0, 0.62, 0.42, 0.12, 0.96, 0.78, 0.32)
            return
        end

        v.pcTitle:SetText(pin.name)
        v.pcEnterBtn:Show()
        v.pcActionBtn:Show()
        v.pcDossierBtn:Show()

        local canZoom = (pin.mapId and pin.mapId > 0) or (deathInfo and deathInfo.mapId and deathInfo.mapId > 0)
        v.pcEnterBtn.label:SetText(st.zoomZoneKey == pin.key and L["< 返回大陆"] or L["进入实景单图"])
        v.pcEnterBtn:SetEnabled(canZoom == true)
        v.pcEnterBtn:SetAlpha(canZoom and 1.0 or 0.45)

        local lvTag = pin.isForever and L["无限新图"] or string.format("Lv.%d-%d", pin.minLv or 1, pin.maxLv or 60)
        local activeNav = AC.db and AC.db.activeNav or nil
        local rowW = RIGHT_W - 34 -- 228px
        local sy = 0

        local function ShowSubEmpty(msg)
            if not v.subEmptyFrame then
                local ef = CreateFrame("Frame", nil, v.subScroll.content)
                ef:SetSize(rowW, 84)
                ef.t = ef:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                ef.t:SetPoint("TOPLEFT", 4, -6)
                ef.t:SetWidth(rowW - 8)
                ef.t:SetJustifyH("LEFT")
                ef.t:SetSpacing(3)
                v.subEmptyFrame = ef
            end
            v.subEmptyFrame:ClearAllPoints()
            v.subEmptyFrame:SetPoint("TOPLEFT", 0, 0)
            v.subEmptyFrame.t:SetTextColor(pal.sub[1], pal.sub[2], pal.sub[3])
            v.subEmptyFrame.t:SetText(msg)
            v.subEmptyFrame:Show()
            sy = 86
        end

        local function AcquireSubRow(idx)
            local row = v.subRowPool[idx]
            if not row then
                row = CreateFrame("Button", nil, v.subScroll.content)
                row:SetSize(rowW, 25)
                row.dot = row:CreateTexture(nil, "ARTWORK")
                row.dot:SetTexture(Atlas and Atlas.DOT_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                row.dot:SetSize(7, 7)
                row.dot:SetPoint("LEFT", 7, 0)
                row.nm = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.nm:SetPoint("LEFT", 18, 0)
                row.nm:SetWidth(128)
                row.nm:SetJustifyH("LEFT")
                row.nm:SetWordWrap(false)
                row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.meta:SetPoint("RIGHT", -7, 0)
                row.meta:SetJustifyH("RIGHT")
                v.subRowPool[idx] = row
            end
            row:SetScript("OnEnter", nil)
            row:SetScript("OnLeave", nil)
            row:SetScript("OnClick", nil)
            return row
        end

        -- DEATH LENS INSPECTOR
        if st.lensMode == "death" then
            v.pcPinBtn:Hide()
            v.pcTitle:SetWidth(182)
            local zd = deathInfo or (Atlas and Atlas.GetZoneDeaths and Atlas.GetZoneDeaths(charKey, pin.key)) or { total = pin.deaths or 0, records = {}, points = {} }
            local dTotal = math.max(pin.deaths or 0, zd.total or 0)
            v.pcMetaLeft:SetText(string.format("%s · %s", lvTag, string.format(L["阵亡 %d 次"], dTotal)))
            local cL = (dTotal > 0) and pal.red or pal.green
            v.pcMetaLeft:SetTextColor(cL[1], cL[2], cL[3])
            v.pcMetaRight:SetText(string.format(L["坐标 %d 处"], zd.withCoords or 0))
            v.pcMetaRight:SetTextColor(pal.gold[1], pal.gold[2], pal.gold[3])

            local pctC = (dTotal > 0) and ((zd.withCoords or 0) / dTotal) or 0
            SetBarFill(v.pcBarFill, RIGHT_W - 26, pctC, 0.56, 0.16, 0.14, 0.96, 0.34, 0.28)

            if dTotal == 0 then
                v.pcListHead:SetText(L["★ 无伤通关区域"])
                v.pcListHead:SetTextColor(pal.green[1], pal.green[2], pal.green[3])
                v.pcListHint:SetText("0")
                ShowSubEmpty(L["你在这张地图上保持着零阵亡战绩。今后野外阵亡会自动记录精确坐标并在单图点亮热云。"])
            else
                local recs = zd.records or {}
                v.pcListHead:SetText(string.format(L["阵亡记录 (%d)"], #recs))
                v.pcListHint:SetText(L["点即定位"])
                if #recs == 0 then
                    ShowSubEmpty(string.format(L["累计在此区域阵亡 %d 次。今后野外阵亡将自动记录精确坐标。"], dTotal))
                else
                    for idx = 1, math.min(25, #recs) do
                        local r = recs[idx]
                        local row = AcquireSubRow(idx)
                        local hasCoord = (type(r.x) == "number" and type(r.y) == "number" and r.x > 0 and r.y > 0)
                        local isSelDeath = (st.selectedDeathIdx == idx)
                        local bg = isSelDeath and { 0.26, 0.09, 0.08, 0.96 } or { 0.10, 0.055, 0.052, 0.88 }
                        local bd = isSelDeath and { 0.98, 0.44, 0.36, 1.0 } or { 0.54, 0.23, 0.21, 0.62 }
                        C.ApplyBox(row, bg, bd, 1, { keepDark = true })
                        row:ClearAllPoints()
                        row:SetPoint("TOPLEFT", 0, -sy)
                        row.dot:SetVertexColor(hasCoord and 1.0 or 0.70, hasCoord and 0.34 or 0.40, hasCoord and 0.28 or 0.36, 1.0)
                        row.nm:SetText(string.format("Lv.%d %s", r.level or 1, r.subzone or pin.name))
                        row.nm:SetTextColor(pal.pri[1], pal.pri[2], pal.pri[3])
                        local dt = (r.diedAt and r.diedAt > 0 and type(date) == "function") and date("%m-%d", r.diedAt) or "--"
                        row.meta:SetText(hasCoord and string.format("%.0f,%.0f", r.x * 100, r.y * 100) or dt)
                        local mCol = hasCoord and pal.red or pal.muted
                        row.meta:SetTextColor(mCol[1], mCol[2], mCol[3])

                        local recRef, idxRef = r, idx
                        row:SetScript("OnEnter", function(s)
                            if st.zoomZoneKey == pin.key and hasCoord then fn.ShowDeathPinHoverFeedback(idxRef) end
                            if GameTooltip then
                                GameTooltip:SetOwner(s, "ANCHOR_LEFT")
                                GameTooltip:SetText(string.format("Lv.%d · %s", recRef.level or 1, recRef.subzone or pin.name), 1.0, 0.46, 0.38)
                                local fullDt = (recRef.diedAt and recRef.diedAt > 0 and type(date) == "function") and date("%Y-%m-%d %H:%M", recRef.diedAt) or "--"
                                GameTooltip:AddLine(L["时间："] .. fullDt, 0.80, 0.74, 0.64)
                                if hasCoord then
                                    GameTooltip:AddLine(string.format(L["精确坐标：(%.1f, %.1f)"], recRef.x * 100, recRef.y * 100), 0.96, 0.82, 0.48)
                                    GameTooltip:AddLine(L["点击进入单图定位 · Shift+点击导航故地"], 0.56, 0.92, 0.86)
                                end
                                GameTooltip:Show()
                            end
                        end)
                        row:SetScript("OnLeave", function() ui.hoverRing:Hide(); if GameTooltip then GameTooltip:Hide() end end)
                        row:SetScript("OnClick", function()
                            st.selectedDeathIdx = idxRef
                            if hasCoord and type(IsShiftKeyDown) == "function" and IsShiftKeyDown() and AC.Navigator and AC.Navigator.SetWaypoint then
                                local zMid = pin.mapId or zd.mapId
                                if zMid and zMid > 0 then
                                    AC.Navigator.SetWaypoint(zMid, recRef.x * 100, recRef.y * 100, (recRef.subzone or pin.name) .. L[" (阵亡点)"], { kind = "manual", zoneKey = pin.key })
                                end
                            elseif canZoom and st.zoomZoneKey ~= pin.key then
                                st.zoomZoneKey = pin.key
                                fn.ResetMapTransform()
                            end
                            v:Refresh()
                        end)
                        row:Show()
                        sy = sy + 28
                    end
                end
            end

            v.pcActionBtn.label:SetText(L["打开大地图"])
            v.subScroll:SetContentHeight(math.max(10, sy))
            return
        end

        -- EXPLORE & FOOTPRINT LENS INSPECTOR
        local si = subInfo or (Atlas and Atlas.GetZoneSubzones and Atlas.GetZoneSubzones(pin.key, pin.mapId, pin.exploreId, charKey))
            or { missing = {}, done = {}, cur = pin.exploreCur or 0, total = pin.exploreMax or 0, completed = pin.exploreDone }

        local canPin = (pin.exploreId ~= nil and not si.completed)
        v.pcPinBtn:SetShown(canPin)
        v.pcTitle:SetWidth(canPin and 138 or 182)
        if canPin then
            local isPinned = (AC.charDB and AC.charDB.pinnedHeritageId == pin.exploreId)
            v.pcPinBtn.label:SetText(isPinned and L["已钉"] or L["钉选"])
            v.pcPinBtn:SetActive(isPinned == true)
        end

        local timeStr = ((pin.activeSeconds or 0) >= 60) and AC.FormatPlayTime(pin.activeSeconds) or L["未停留"]
        if st.lensMode == "footprint" then
            v.pcMetaLeft:SetText(string.format("%s · %s", lvTag, string.format(L["%d任"], pin.quests or 0)))
            v.pcMetaLeft:SetTextColor(pal.gold[1], pal.gold[2], pal.gold[3])
            v.pcMetaRight:SetText(timeStr)
            v.pcMetaRight:SetTextColor(((pin.activeSeconds or 0) >= 60) and pal.teal[1] or pal.muted[1],
                ((pin.activeSeconds or 0) >= 60) and pal.teal[2] or pal.muted[2],
                ((pin.activeSeconds or 0) >= 60) and pal.teal[3] or pal.muted[3])
        else
            local expText = (si.total or 0) > 0 and string.format(L["探索 %d/%d"], si.cur or 0, si.total or 0) or L["无探索成就"]
            v.pcMetaLeft:SetText(lvTag .. " · " .. expText)
            local cExp = si.completed and pal.green or (pin.isNear and pal.teal or pal.gold)
            v.pcMetaLeft:SetTextColor(cExp[1], cExp[2], cExp[3])
            v.pcMetaRight:SetText(timeStr)
            v.pcMetaRight:SetTextColor(((pin.activeSeconds or 0) >= 60) and pal.sub[1] or pal.muted[1],
                ((pin.activeSeconds or 0) >= 60) and pal.sub[2] or pal.muted[2],
                ((pin.activeSeconds or 0) >= 60) and pal.sub[3] or pal.muted[3])
        end

        local expPct = (si.total or 0) > 0 and ((si.cur or 0) / si.total) or 0
        if si.completed then
            SetBarFill(v.pcBarFill, RIGHT_W - 26, 1.0, 0.24, 0.68, 0.36, 0.46, 0.96, 0.62)
        elseif pin.isNear then
            SetBarFill(v.pcBarFill, RIGHT_W - 26, expPct, 0.14, 0.56, 0.54, 0.34, 0.95, 0.90)
        else
            SetBarFill(v.pcBarFill, RIGHT_W - 26, expPct, 0.62, 0.42, 0.12, 0.96, 0.78, 0.32)
        end

        local missList = si.missing or {}
        local doneList = si.done or {}
        local rowIdx = 0

        if #missList > 0 then
            v.pcListHead:SetText(string.format(L["尚缺迷雾 (%d)"], #missList))
            v.pcListHint:SetText(L["点即导航"])
            for _, entry in ipairs(missList) do
                rowIdx = rowIdx + 1
                local row = AcquireSubRow(rowIdx)
                local isNavActive = (activeNav ~= nil and activeNav.mapId == entry.mapId and activeNav.subzone == entry.name)
                local bg = isNavActive and { 0.24, 0.18, 0.07, 0.96 } or { 0.06, 0.11, 0.11, 0.90 }
                local bd = isNavActive and { 1.0, 0.82, 0.34, 1.0 } or { 0.24, 0.64, 0.60, 0.70 }
                C.ApplyBox(row, bg, bd, 1, { keepDark = true })
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -sy)

                if isNavActive then
                    row.dot:SetVertexColor(1.0, 0.84, 0.30, 1.0)
                    row.nm:SetTextColor(1.0, 0.92, 0.56)
                    row.meta:SetText(L["导航中"])
                    row.meta:SetTextColor(1.0, 0.84, 0.32)
                else
                    row.dot:SetVertexColor(0.32, 0.94, 0.88, 1.0)
                    row.nm:SetTextColor(pal.pri[1], pal.pri[2], pal.pri[3])
                    row.meta:SetText((entry.x and entry.y) and string.format("%.0f,%.0f >", entry.x, entry.y) or L["导航 >"])
                    row.meta:SetTextColor(pal.teal[1], pal.teal[2], pal.teal[3])
                end
                row.nm:SetText(entry.name)

                local entryRef = entry
                row:SetScript("OnEnter", function(s)
                    fn.ShowSubPinHoverFeedback(entryRef.name)
                    if GameTooltip then
                        GameTooltip:SetOwner(s, "ANCHOR_LEFT")
                        GameTooltip:SetText(entryRef.name, 0.44, 0.96, 0.92)
                        if entryRef.x and entryRef.y then
                            GameTooltip:AddLine(string.format(L["暴雪 DB2 坐标：(%.1f, %.1f)"], entryRef.x, entryRef.y), 0.94, 0.84, 0.56)
                        end
                        if entryRef.approxYards then
                            GameTooltip:AddLine(string.format(L["距当前位置约 %d 码"], entryRef.approxYards), 0.68, 0.96, 0.76)
                        end
                        GameTooltip:AddLine(L["左键：立即开启道路导航 · Shift+左键：同步打开大地图"], 0.74, 0.70, 0.62)
                        GameTooltip:Show()
                    end
                end)
                row:SetScript("OnLeave", function() ui.hoverRing:Hide(); if GameTooltip then GameTooltip:Hide() end end)
                row:SetScript("OnClick", function() fn.NavigateToSubzone(entryRef, pin.name) end)
                row:Show()
                sy = sy + 28
            end
        end

        if #doneList > 0 then
            if #missList == 0 then
                v.pcListHead:SetText(string.format(L["已全部探索 (%d)"], #doneList))
                v.pcListHead:SetTextColor(pal.green[1], pal.green[2], pal.green[3])
                v.pcListHint:SetText("100%")
            end
            for _, entry in ipairs(doneList) do
                rowIdx = rowIdx + 1
                local row = AcquireSubRow(rowIdx)
                C.ApplyBox(row, { 0.08, 0.072, 0.060, 0.76 }, { 0.34, 0.29, 0.20, 0.46 }, 1, { keepDark = true })
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -sy)
                row.dot:SetVertexColor(0.46, 0.88, 0.56, 0.88)
                row.nm:SetText(entry.name)
                row.nm:SetTextColor(pal.sub[1], pal.sub[2], pal.sub[3])
                row.meta:SetText((entry.x and entry.y) and string.format("%.0f,%.0f", entry.x, entry.y) or L["已探索"])
                row.meta:SetTextColor(pal.muted[1], pal.muted[2], pal.muted[3])

                local entryRef = entry
                row:SetScript("OnEnter", function(s)
                    fn.ShowSubPinHoverFeedback(entryRef.name)
                    if GameTooltip then
                        GameTooltip:SetOwner(s, "ANCHOR_LEFT")
                        GameTooltip:SetText(entryRef.name .. " " .. L["(已探索)"], 0.56, 0.94, 0.66)
                        if entryRef.x and entryRef.y then
                            GameTooltip:AddLine(string.format(L["坐标：(%.1f, %.1f) · 点击可导航前往"], entryRef.x, entryRef.y), 0.78, 0.74, 0.64)
                        end
                        GameTooltip:Show()
                    end
                end)
                row:SetScript("OnLeave", function() ui.hoverRing:Hide(); if GameTooltip then GameTooltip:Hide() end end)
                row:SetScript("OnClick", function() fn.NavigateToSubzone(entryRef, pin.name) end)
                row:Show()
                sy = sy + 27
            end
        elseif #missList == 0 then
            v.pcListHead:SetText(L["区域足迹备注"])
            v.pcListHint:SetText("")
            ShowSubEmpty(L["该区域无子探索成就，自动记录停留时长、任务与阵亡。点击下方「进入实景单图」可浏览高清地图。"])
        end

        v.subScroll:SetContentHeight(math.max(10, sy))
        v.pcActionBtn.label:SetText(#missList > 0 and L["★ 顺路开雾"] or L["打开大地图"])
    end

    -- ========================================================================
    -- SUB-RENDERER: SINGLE-ZONE REAL BLIZZARD MAP (ALL 3 LENSES!)
    -- ========================================================================
    function fn.RenderSingleZone(charKey, selPin, contName, cw, ch, pal)
        local zKey = st.zoomZoneKey
        local zName = (selPin and selPin.name) or L[zKey] or zKey
        local zMapId = (selPin and selPin.mapId) or (Atlas and Atlas.ResolveZoneMapID and Atlas.ResolveZoneMapID(zKey, charKey)) or 0
        v._currentSingleMapId = zMapId

        if Atlas and Atlas.RenderBlizzardMapTiles and zMapId > 0 then
            Atlas.RenderBlizzardMapTiles(ui.mapLayer, st.viewMode, v.mapTiles, ui.fallbackBg, zMapId, cw, ch)
        end

        ui.backContBtn.label:SetText("< " .. contName)
        ui.backContBtn:SetWidth(math.max(92, math.ceil((ui.backContBtn.label:GetStringWidth() or 80) + 18)))
        ui.backContBtn:Show()
        local lvStr = (selPin and selPin.isForever) and L["无限新图"] or (selPin and string.format("Lv.%d-%d", selPin.minLv or 1, selPin.maxLv or 60) or "")
        ui.zoneTitleTxt:SetText(lvStr ~= "" and (zName .. "  |cFFB8A88A" .. lvStr .. "|r") or zName)
        ui.zoneTitlePill:SetWidth(math.max(90, math.ceil((ui.zoneTitleTxt:GetStringWidth() or 90) + 20)))
        ui.zoneTitlePill:Show()

        ui.togArcBtn:Hide()
        ui.togLblBtn:Hide()
        ui.openWowMapBtn:Show()

        local pInfo = fn.RenderPlayerMarker(zMapId, cw, ch)
        local heatIdx = 0

        if st.lensMode == "death" then
            ui.togExploredBtn:Hide()
            ui.togRouteBtn:Hide()
            local zd = Atlas and Atlas.GetZoneDeaths and Atlas.GetZoneDeaths(charKey, zKey) or { key = zKey, name = zName, total = 0, points = {}, records = {} }
            local pts = zd.points or {}

            st.coordDefaultText = (#pts > 0)
                and string.format(L["%d 处精确阵亡点 · 右键返回"], #pts)
                or L["暂无精确坐标 · 右键返回大陆"]
            fn.UpdateCoordPillText(st.coordDefaultText)
            ui.coordPill:Show()

            for idx, pt in ipairs(pts) do
                local px, py = pt.x * cw, pt.y * ch
                heatIdx = heatIdx + 1
                local hOuter = fn.AcquireHeatTex(heatIdx, "ADD")
                hOuter:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                hOuter:SetSize(96 * st.mapZoom, 96 * st.mapZoom)
                hOuter:SetPoint("CENTER", ui.mapLayer, "TOPLEFT", px, -py)
                hOuter:SetVertexColor(0.96, 0.16, 0.12, 0.40)
                hOuter:Show()

                heatIdx = heatIdx + 1
                local hMid = fn.AcquireHeatTex(heatIdx, "ADD")
                hMid:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                hMid:SetSize(48 * st.mapZoom, 48 * st.mapZoom)
                hMid:SetPoint("CENTER", ui.mapLayer, "TOPLEFT", px, -py)
                hMid:SetVertexColor(1.0, 0.42, 0.16, 0.54)
                hMid:Show()

                local dp = v.deathDotPool[idx]
                if not dp then
                    dp = CreateFrame("Button", nil, ui.mapLayer)
                    dp:SetSize(22, 22)
                    dp:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                    dp.halo = dp:CreateTexture(nil, "BACKGROUND")
                    dp.halo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                    if type(dp.halo.SetBlendMode) == "function" then dp.halo:SetBlendMode("ADD") end
                    dp.halo:SetSize(30, 30)
                    dp.halo:SetPoint("CENTER", 0, 0)
                    dp.core = dp:CreateTexture(nil, "ARTWORK")
                    dp.core:SetTexture(Atlas and Atlas.DOT_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                    dp.core:SetSize(10, 10)
                    dp.core:SetPoint("CENTER", 0, 0)
                    v.deathDotPool[idx] = dp
                end
                dp._px, dp._py = px, py
                st.curDeathPinsByIdx[idx] = dp
                dp:ClearAllPoints()
                dp:SetPoint("CENTER", ui.mapLayer, "TOPLEFT", px, -py)
                local isSelD = (st.selectedDeathIdx == idx)
                dp:SetFrameLevel(isSelD and 26 or 22)
                dp.halo:SetVertexColor(1.0, isSelD and 0.62 or 0.28, 0.18, isSelD and 0.95 or 0.72)
                dp.core:SetVertexColor(1.0, isSelD and 0.94 or 0.76, isSelD and 0.56 or 0.46, 1.0)
                if isSelD then
                    ui.selRing:ClearAllPoints()
                    ui.selRing:SetSize(28, 28)
                    ui.selRing:SetPoint("CENTER", ui.mapLayer, "TOPLEFT", px, -py)
                    ui.selRing:SetVertexColor(1.0, 0.74, 0.34, 0.96)
                    ui.selRing:Show()
                end
                local ptRef, idxRef = pt, idx
                dp:SetScript("OnEnter", function(s)
                    if GameTooltip then
                        GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                        GameTooltip:SetText(string.format(L["阵亡坐标 (%.1f, %.1f)"], ptRef.x * 100, ptRef.y * 100), 1.0, 0.44, 0.38)
                        local dt = (ptRef.diedAt and ptRef.diedAt > 0 and type(date) == "function") and date("%Y-%m-%d %H:%M", ptRef.diedAt) or "--"
                        GameTooltip:AddLine(string.format(L["等级：Lv.%d · 地段：%s"], ptRef.level or 1, ptRef.subzone or zName), 0.92, 0.86, 0.74)
                        GameTooltip:AddLine(L["时间："] .. dt, 0.70, 0.66, 0.58)
                        GameTooltip:AddLine(L["Shift+点击：开启导航重返此地"], 0.56, 0.92, 0.86)
                        GameTooltip:Show()
                    end
                end)
                dp:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
                dp:SetScript("OnClick", function(_, btn)
                    if btn == "RightButton" then fn.HandleMapRightClick(); return end
                    st.selectedDeathIdx = idxRef
                    if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() and zMapId > 0 and AC.Navigator and AC.Navigator.SetWaypoint then
                        AC.Navigator.SetWaypoint(zMapId, ptRef.x * 100, ptRef.y * 100, (ptRef.subzone or zName) .. L[" (阵亡点)"], { kind = "manual", zoneKey = zKey })
                    end
                    v:Refresh()
                end)
                dp:Show()
            end

            v.legLine:SetText(L["|cFFF65248● 猩红热云|r 阵亡热区   |cFF44F298● 箭头|r 你在这里   右键地图返回"])
            v.lensBanner:SetText(zName .. " · " .. L["单图阵亡热力"])
            local pctC = (zd.total or 0) > 0 and ((zd.withCoords or 0) / zd.total) or 0
            SetBarFill(v.contBarFill, BAR_W - 2, pctC, 0.56, 0.14, 0.14, 0.96, 0.34, 0.28)
            v.contBarPct:SetText(string.format(L["坐标覆盖 %.0f%%"], pctC * 100))
            fn.SetStatWell(1, L["本图累计阵亡"], string.format(L["%d 次"], zd.total or 0),
                string.format(L["含精确坐标 %d 处"], zd.withCoords or 0), (zd.total or 0) > 0 and pal.red or pal.green, pal)
            fn.SetStatWell(2, L["最高危地段"], (zd.topSubzone and zd.topSubzone ~= "") and zd.topSubzone or L["无"],
                L["点击右侧记录定位"], pal.gold, pal)
            fn.SetStatWell(3, L["地图快捷操作"], L["Shift+点红点"], L["导航重返 · 右键返回"], pal.teal, pal)
            return nil, zd
        end

        -- EXPLORE / FOOTPRINT SINGLE-ZONE MAP
        ui.togExploredBtn.label:SetText(st.showExploredPins and L["已探点: 开"] or L["已探点: 关"])
        ui.togExploredBtn:SetActive(st.showExploredPins)
        ui.togExploredBtn:Show()
        ui.togRouteBtn.label:SetText(st.showSweepRoute and L["开雾线: 开"] or L["开雾线: 关"])
        ui.togRouteBtn:SetActive(st.showSweepRoute)
        ui.togRouteBtn:Show()

        local si = Atlas and Atlas.GetZoneSubzones and Atlas.GetZoneSubzones(zKey, zMapId, selPin and selPin.exploreId, charKey)
            or { missing = {}, done = {}, cur = 0, total = 0, completed = false }
        local missList = si.missing or {}
        local doneList = si.done or {}
        local activeNav = AC.db and AC.db.activeNav or nil

        st.coordDefaultText = (#missList > 0)
            and string.format(L["差 %d 处迷雾 · 点击青点导航 · 右键返回"], #missList)
            or L["已全部探索 · 右键返回大陆"]
        fn.UpdateCoordPillText(st.coordDefaultText)
        ui.coordPill:Show()

        if st.showSweepRoute and #missList >= 1 and Atlas and Atlas.BuildOptimalExploreOrder and Atlas.DrawDottedLineTopLeft then
            local startX = (pInfo and pInfo.curMapId == zMapId and pInfo.x) and (pInfo.x * 100) or nil
            local startY = (pInfo and pInfo.curMapId == zMapId and pInfo.y) and (pInfo.y * 100) or nil
            local routeOrder = Atlas.BuildOptimalExploreOrder(missList, startX, startY)
            local usedDots = 0
            if startX and startY and routeOrder[1] then
                usedDots = Atlas.DrawDottedLineTopLeft(ui.mapLayer, v.arcDots, usedDots,
                    (startX / 100) * cw, (startY / 100) * ch,
                    (routeOrder[1].x / 100) * cw, (routeOrder[1].y / 100) * ch,
                    0.44, 0.98, 0.72, 0.82, 10, 3.6)
            end
            for rIdx = 1, #routeOrder - 1 do
                local a, b = routeOrder[rIdx], routeOrder[rIdx + 1]
                usedDots = Atlas.DrawDottedLineTopLeft(ui.mapLayer, v.arcDots, usedDots,
                    (a.x / 100) * cw, (a.y / 100) * ch,
                    (b.x / 100) * cw, (b.y / 100) * ch,
                    0.36, 0.92, 0.88, 0.68, 11, 3.2)
            end
        end

        if st.lensMode == "footprint" and Atlas and Atlas.GetZoneDeaths then
            local zd = Atlas.GetZoneDeaths(charKey, zKey)
            for _, pt in ipairs(zd and zd.points or {}) do
                heatIdx = heatIdx + 1
                local dh = fn.AcquireHeatTex(heatIdx, "ADD")
                dh:SetTexture(Atlas.HALO_TEXTURE)
                dh:SetSize(40 * st.mapZoom, 40 * st.mapZoom)
                dh:SetPoint("CENTER", ui.mapLayer, "TOPLEFT", pt.x * cw, -pt.y * ch)
                dh:SetVertexColor(0.96, 0.24, 0.18, 0.30)
                dh:Show()
            end
        end

        -- Build pin obstacle table for collision-free sub-zone labels
        local subObstacles = {}
        for _, entry in ipairs(missList) do
            if entry.x and entry.y then
                table.insert(subObstacles, { key = entry.name, x = (entry.x / 100) * cw, y = (entry.y / 100) * ch })
            end
        end
        local placeTag = CreateTagPlacer(cw, ch, subObstacles)

        local spIdx = 0
        local function RenderSubPin(entry, isMissing)
            if not (entry and type(entry.x) == "number" and type(entry.y) == "number") then return end
            spIdx = spIdx + 1
            local sp = v.subPinPool[spIdx]
            if not sp then
                sp = CreateFrame("Button", nil, ui.mapLayer)
                sp:SetSize(20, 20)
                sp:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                sp.halo = sp:CreateTexture(nil, "BACKGROUND")
                sp.halo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                if type(sp.halo.SetBlendMode) == "function" then sp.halo:SetBlendMode("ADD") end
                sp.halo:SetPoint("CENTER", 0, 0)
                sp.ring = sp:CreateTexture(nil, "BORDER")
                sp.ring:SetTexture(Atlas and Atlas.RING_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                if type(sp.ring.SetBlendMode) == "function" then sp.ring:SetBlendMode("ADD") end
                sp.ring:SetPoint("CENTER", 0, 0)
                sp.orb = sp:CreateTexture(nil, "ARTWORK")
                sp.orb:SetTexture(Atlas and Atlas.DOT_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                sp.orb:SetPoint("CENTER", 0, 0)
                sp.tagBg = CreateFrame("Frame", nil, sp)
                sp.tagBg:SetHeight(16)
                C.ApplyBox(sp.tagBg, { 0.04, 0.036, 0.030, 0.80 }, { 0.30, 0.78, 0.74, 0.72 }, 1, { keepDark = true })
                sp.tag = sp.tagBg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                sp.tag:SetPoint("CENTER", 0, 0)
                v.subPinPool[spIdx] = sp
            end

            local px, py = (entry.x / 100) * cw, (entry.y / 100) * ch
            sp._px, sp._py = px, py
            st.curSubPinsByName[entry.name] = sp
            sp:ClearAllPoints()
            sp:SetPoint("CENTER", ui.mapLayer, "TOPLEFT", px, -py)

            local isNavActive = (activeNav ~= nil and activeNav.mapId == entry.mapId and activeNav.subzone == entry.name)
            if isNavActive then
                sp:SetFrameLevel(27)
                sp.halo:SetSize(34, 34)
                sp.halo:SetVertexColor(1.0, 0.80, 0.24, 0.82)
                sp.halo:Show()
                sp.ring:SetSize(22, 22)
                sp.ring:SetVertexColor(1.0, 0.88, 0.36, 1.0)
                sp.ring:Show()
                sp.orb:SetSize(11, 11)
                sp.orb:SetVertexColor(1.0, 0.94, 0.56, 1.0)
                sp.tagBg:SetBackdropColor(0.06, 0.05, 0.035, 0.92)
                sp.tagBg:SetBackdropBorderColor(1.0, 0.82, 0.34, 1.0)
                sp.tag:SetTextColor(1.0, 0.94, 0.66)
                sp.tag:SetText("★ " .. entry.name)
            elseif isMissing then
                sp:SetFrameLevel(22)
                sp.halo:SetSize(26, 26)
                sp.halo:SetVertexColor(0.24, 0.94, 0.88, 0.60)
                sp.halo:Show()
                sp.ring:SetSize(15, 15)
                sp.ring:SetVertexColor(0.38, 0.98, 0.92, 0.80)
                sp.ring:Show()
                sp.orb:SetSize(9, 9)
                sp.orb:SetVertexColor(0.46, 0.98, 0.94, 1.0)
                sp.tagBg:SetBackdropColor(0.04, 0.05, 0.05, 0.78)
                sp.tagBg:SetBackdropBorderColor(0.28, 0.78, 0.74, 0.72)
                sp.tag:SetTextColor(0.76, 0.98, 0.96)
                sp.tag:SetText(entry.name)
            else
                sp:SetFrameLevel(15)
                sp.halo:Hide()
                sp.ring:Hide()
                sp.orb:SetSize(7, 7)
                sp.orb:SetVertexColor(0.56, 0.92, 0.64, 0.75)
                sp.tag:SetText(entry.name)
            end

            if isNavActive or isMissing then
                local tw = EstimateTagWidth(sp.tag, sp.tag:GetText())
                sp.tagBg:SetWidth(tw)
                local placed = placeTag(px, py, tw, 17, isNavActive, entry.name)
                if placed then
                    sp.tagBg:ClearAllPoints()
                    sp.tagBg:SetPoint(placed.pt, sp, placed.rel, placed.ox, placed.oy)
                    sp.tagBg:Show()
                else
                    sp.tagBg:Hide()
                end
            else
                sp.tagBg:Hide()
            end

            local entryRef = entry
            sp:SetScript("OnEnter", function(s)
                fn.ShowSubPinHoverFeedback(entryRef.name)
                if GameTooltip then
                    GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                    GameTooltip:SetText(entryRef.name, isMissing and 0.44 or 0.56, isMissing and 0.96 or 0.94, isMissing and 0.92 or 0.66)
                    GameTooltip:AddLine(string.format(L["状态：%s  ·  坐标 (%.1f, %.1f)"],
                        isMissing and L["未探索迷雾"] or L["已探索"], entryRef.x, entryRef.y), 0.92, 0.86, 0.72)
                    if entryRef.approxYards then
                        GameTooltip:AddLine(string.format(L["距你约 %d 码"], entryRef.approxYards), 0.62, 0.96, 0.76)
                    end
                    GameTooltip:AddLine(L["左键：立即开启道路导航 · Shift+左键：打开大地图"], 0.66, 0.88, 0.84)
                    GameTooltip:Show()
                end
            end)
            sp:SetScript("OnLeave", function() ui.hoverRing:Hide(); if GameTooltip then GameTooltip:Hide() end end)
            sp:SetScript("OnClick", function(_, btn)
                if btn == "RightButton" then fn.HandleMapRightClick(); return end
                fn.NavigateToSubzone(entryRef, zName)
            end)
            sp:Show()
        end

        for _, entry in ipairs(missList) do
            if activeNav and activeNav.mapId == entry.mapId and activeNav.subzone == entry.name then
                RenderSubPin(entry, true)
            end
        end
        for _, entry in ipairs(missList) do
            if not (activeNav and activeNav.mapId == entry.mapId and activeNav.subzone == entry.name) then
                RenderSubPin(entry, true)
            end
        end
        if st.showExploredPins then
            for _, entry in ipairs(doneList) do
                RenderSubPin(entry, false)
            end
        end

        local pctDone = (si.total or 0) > 0 and ((si.cur or 0) / si.total) or 0
        v.legLine:SetText(L["|cFF3EECE2● 青点|r 未探索   |cFFFFD854★ 金标|r 导航中   |cFF74DC8C● 绿点|r 已探索"])
        v.lensBanner:SetText(zName .. " · " .. L["单图探索实景"])
        if si.completed then
            SetBarFill(v.contBarFill, BAR_W - 2, 1.0, 0.24, 0.68, 0.36, 0.46, 0.96, 0.62)
        else
            SetBarFill(v.contBarFill, BAR_W - 2, pctDone, 0.14, 0.56, 0.54, 0.36, 0.96, 0.90)
        end
        v.contBarPct:SetText((si.total or 0) > 0 and string.format("%d / %d · %.0f%%", si.cur or 0, si.total or 0, pctDone * 100) or "--")
        fn.SetStatWell(1, L["本图官方探索"], (si.total or 0) > 0 and string.format("%d / %d", si.cur or 0, si.total or 0) or "--",
            si.completed and L["★ 已全图制霸"] or string.format(L["还差 %d 处迷雾"], #missList),
            si.completed and pal.green or pal.teal, pal)
        fn.SetStatWell(2, L["任务与停留"], string.format(L["%d任 · %s"], (selPin and selPin.quests) or 0,
            AC.FormatPlayTime((selPin and selPin.activeSeconds) or 0)), L["本图冒险足迹"], pal.gold, pal)
        fn.SetStatWell(3, L["本图阵亡记录"], string.format(L["%d 次"], (selPin and selPin.deaths) or 0),
            L["右键地图返回大陆"], ((selPin and selPin.deaths or 0) > 0) and pal.red or pal.green, pal)
        return si, nil
    end

    -- ========================================================================
    -- SUB-RENDERER: CONTINENT (EK / KAL) & WORLD (全景) MAP
    -- ========================================================================
    function fn.RenderContinentMap(charKey, pins, arcs, stats, selPin, contName, viewMapID, cw, ch, pal)
        v._currentSingleMapId = nil
        ui.backContBtn:Hide()
        ui.zoneTitlePill:Hide()
        ui.coordPill:Hide()

        ui.togExploredBtn:Hide()
        ui.togRouteBtn:Hide()
        ui.openWowMapBtn:Hide()
        ui.togLblBtn.label:SetText(st.labelDensity == "all" and L["标签: 全部"] or (st.labelDensity == "minimal" and L["标签: 精简"] or L["标签: 智能"]))
        ui.togLblBtn:SetActive(st.labelDensity == "all")
        ui.togLblBtn:Show()
        -- Strict Lens Purity: Flight arcs toggle ONLY in Footprint lens!
        ui.togArcBtn.label:SetText(st.showFlightArcs and L["航线: 开"] or L["航线: 关"])
        ui.togArcBtn:SetActive(st.showFlightArcs)
        ui.togArcBtn:SetShown(st.lensMode == "footprint")

        if Atlas and Atlas.RenderBlizzardMapTiles then
            Atlas.RenderBlizzardMapTiles(ui.mapLayer, st.viewMode, v.mapTiles, ui.fallbackBg, nil, cw, ch)
        end

        local pInfo = fn.RenderPlayerMarker(viewMapID, cw, ch)
        local fl = AC.DeepData and AC.DeepData.GetFlightLog and AC.DeepData.GetFlightLog(charKey) or {}
        local topRoute = fl.routes and fl.routes[1] or nil

        if st.lensMode == "explore" then
            v.legLine:SetText(L["|cFFF5C85C★ 金点|r 已制霸   |cFF4EE3D4◎ 青点|r 差1-3处   |cFF6EE796◆ 绿点|r 无限新图   |cFFA4967E● 暗点|r 探索中"])
            v.lensBanner:SetText(contName .. " · " .. L["探索进度"])
            local pctDone = (stats.total > 0) and (stats.done / stats.total) or 0
            SetBarFill(v.contBarFill, BAR_W - 2, pctDone, 0.62, 0.42, 0.12, 0.96, 0.78, 0.30)
            v.contBarPct:SetText(string.format(L["%d / %d 图 · %.0f%%"], stats.done or 0, stats.total or 0, pctDone * 100))
            fn.SetStatWell(1, L["已 100% 制霸"], string.format(L["%d / %d 图"], stats.done or 0, stats.total or 0),
                L["全图探索达成"], pal.gold, pal)
            fn.SetStatWell(2, L["差 1-3 处收尾"], string.format(L["%d 张地图"], stats.near or 0),
                (stats.near or 0) > 0 and L["点击右侧速通开雾"] or L["可切换全部区域浏览"], pal.teal, pal)
            fn.SetStatWell(3, L["当前所在位置"], (pInfo and pInfo.curZoneName ~= "") and pInfo.curZoneName or L["副本 / 未知"],
                L["点右上「定位我」直达"], pal.green, pal)
        elseif st.lensMode == "footprint" then
            v.legLine:SetText(L["|cFFF5C85C● 浅金|r -> |cFFFF8E24● 炽橙|r -> |cFFFF381A● 烈焰红|r 区域热度   |cFFF0CC78···|r 狮鹫航线"])
            v.lensBanner:SetText(contName .. " · " .. L["足迹覆盖率"])
            local pctVis = (stats.total > 0) and math.min(1, (stats.visited or 0) / stats.total) or 0
            SetBarFill(v.contBarFill, BAR_W - 2, pctVis, 0.74, 0.44, 0.12, 0.98, 0.66, 0.22)
            v.contBarPct:SetText(string.format(L["踏足 %d 图 · %.0f%%"], stats.visited or 0, pctVis * 100))
            fn.SetStatWell(1, L["完成任务总数"], string.format(L["%d 项"], stats.totalQuests or 0),
                string.format(L["踏足 %d 张地图"], stats.visited or 0), pal.gold, pal)
            fn.SetStatWell(2, L["野外累计停留"], AC.FormatPlayTime(stats.totalActiveSec or 0),
                string.format(L["累计航行 %d 次"], fl.totalFlights or 0), pal.teal, pal)
            fn.SetStatWell(3, L["最常飞行航线"], (topRoute and topRoute.route) or L["暂无记录"],
                topRoute and string.format(L["共飞 %d 次"], topRoute.count or 0) or L["坐鸟后自动统计"], pal.pri, pal)
        else
            local dr = stats.deathReport or {}
            v.legLine:SetText(L["|cFFE8483C● 暗红|r -> |cFFFF2420● 炽红|r 阵亡热区   |cFF68EB9A● 翠绿|r 无伤通过"])
            v.lensBanner:SetText(contName .. " · " .. L["死亡分布"])
            local pctDead = math.min(1, (stats.deadZones or 0) / math.max(1, stats.visited or 1))
            SetBarFill(v.contBarFill, BAR_W - 2, pctDead, 0.56, 0.14, 0.14, 0.96, 0.30, 0.24)
            v.contBarPct:SetText(string.format(L["%d / %d 图有阵亡"], stats.deadZones or 0, math.max(1, stats.visited or 0)))
            fn.SetStatWell(1, L["本视图累计阵亡"], string.format(L["%d 次"], stats.totalDeaths or 0),
                string.format(L["分布在 %d 张地图"], stats.deadZones or 0), pal.red, pal)
            fn.SetStatWell(2, L["全生涯坐标点"], string.format(L["%d 处"], dr.coordDeaths or 0),
                L["进单图查看红点热云"], pal.gold, pal)
            fn.SetStatWell(3, L["副本阵亡统计"], string.format(L["%d 次"], dr.instanceDeaths or 0),
                L["地下城与团本累计"], pal.sub, pal)
        end

        -- ADDITIVE GEOGRAPHIC SILHOUETTE & THERMAL LAYER (ZERO BLACK RECTANGLES!)
        local heatIdx = 0
        local maxHeat = math.max(1, stats.maxHeat or 1)
        local maxDeaths = math.max(1, stats.maxDeaths or 1)
        local useZoneSilhouettes = (st.viewMode == "EK" or st.viewMode == "KAL")
        local seenHighlightIDs = {}

        for _, p in ipairs(pins) do
            local intensity, hr, hg, hb = nil, 0, 0, 0
            if st.lensMode == "footprint" and (p.heatScore or 0) > 0 then
                intensity = 0.22 + 0.78 * math.sqrt(math.max(0, (p.heatScore or 0) / maxHeat))
                hr, hg, hb = GetFootprintThermalRGB(intensity)
            elseif st.lensMode == "death" and (p.deaths or 0) > 0 then
                intensity = 0.26 + 0.74 * math.sqrt(math.max(0, (p.deaths or 0) / maxDeaths))
                hr, hg, hb = GetDeathThermalRGB(intensity)
            elseif st.lensMode == "explore" and p.isNear then
                intensity = 0.42
                hr, hg, hb = 0.20, 0.90, 0.86
            elseif st.lensMode == "explore" and p.exploreDone then
                intensity = 0.24
                hr, hg, hb = 0.96, 0.78, 0.28
            end

            if intensity then
                local hl = nil
                if useZoneSilhouettes and Atlas and Atlas.GetZoneHighlight then
                    hl = Atlas.GetZoneHighlight(viewMapID, p.x, p.y, p.minX, p.maxX, p.minY, p.maxY)
                end
                local hlKey = hl and ((hl.fileDataID and hl.fileDataID > 0 and ("f:" .. hl.fileDataID))
                    or (hl.atlasID and hl.atlasID ~= "" and ("a:" .. hl.atlasID))) or nil
                if hl and hlKey and not seenHighlightIDs[hlKey] then
                    seenHighlightIDs[hlKey] = true
                    heatIdx = heatIdx + 1
                    local tAdd = fn.AcquireHeatTex(heatIdx, "ADD")
                    if hl.fileDataID and hl.fileDataID > 0 then
                        tAdd:SetTexture(hl.fileDataID)
                        tAdd:SetTexCoord(0, hl.texPctX, 0, hl.texPctY)
                    elseif hl.atlasID and hl.atlasID ~= "" and type(tAdd.SetAtlas) == "function" then
                        tAdd:SetAtlas(hl.atlasID, false)
                    end
                    tAdd:SetSize(hl.texX * cw, hl.texY * ch)
                    tAdd:SetPoint("TOPLEFT", ui.mapLayer, "TOPLEFT", hl.offX * cw, -hl.offY * ch)
                    local alpha = (st.lensMode == "explore") and (0.18 + intensity * 0.20) or (0.26 + intensity * 0.38)
                    tAdd:SetVertexColor(hr, hg, hb, alpha)
                    tAdd:Show()
                end

                local rw = math.max((st.viewMode == "WORLD" and 42 or 62) * st.mapZoom, ((p.maxX or (p.x + 0.05)) - (p.minX or (p.x - 0.05))) * cw * 0.88)
                local rh = math.max((st.viewMode == "WORLD" and 42 or 62) * st.mapZoom, ((p.maxY or (p.y + 0.06)) - (p.minY or (p.y - 0.06))) * ch * 0.88)
                if (not hl) or st.lensMode ~= "explore" then
                    heatIdx = heatIdx + 1
                    local fGlow = fn.AcquireHeatTex(heatIdx, "ADD")
                    fGlow:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                    local scaleMul = hl and 0.58 or 0.78
                    fGlow:SetSize(rw * scaleMul, rh * scaleMul)
                    fGlow:SetPoint("CENTER", ui.mapLayer, "TOPLEFT", p.x * cw, -p.y * ch)
                    local gAlpha = (st.lensMode == "explore") and (0.18 + intensity * 0.14)
                        or (hl and (0.16 + intensity * 0.18) or (0.28 + intensity * 0.30))
                    fGlow:SetVertexColor(hr, hg, hb, gAlpha)
                    fGlow:Show()
                end
            end
        end

        -- Strict Lens Purity: Soft Curved Flight Arcs ONLY in Footprint lens!
        if st.showFlightArcs and st.lensMode == "footprint" and Atlas and Atlas.DrawFlightArcTopLeft then
            local used = 0
            local maxCnt = 1
            for _, a in ipairs(arcs) do
                if (a.count or 1) > maxCnt then maxCnt = a.count end
            end
            for _, a in ipairs(arcs) do
                local wRatio = (a.count or 1) / maxCnt
                local dotSz = 2.6 + wRatio * 1.6
                local arcAlpha = 0.40 + wRatio * 0.28
                used = Atlas.DrawFlightArcTopLeft(ui.mapLayer, v.arcDots, used, a.x1 * cw, a.y1 * ch, a.x2 * cw, a.y2 * ch,
                    a.sameCont and 0.98 or 0.38, a.sameCont and 0.82 or 0.92, a.sameCont and 0.38 or 0.88, arcAlpha, 16, dotSz)
            end
        end

        -- Priority-Ordered Pins & 8-Direction Pin-Aware Collision-Free Labels!
        local ordered = {}
        local rest = {}
        for _, p in ipairs(pins) do
            if selPin and p.key == selPin.key then
                table.insert(ordered, p)
            else
                table.insert(rest, p)
            end
        end
        table.sort(rest, function(a, b)
            if st.lensMode == "death" then
                if (a.deaths or 0) ~= (b.deaths or 0) then return (a.deaths or 0) > (b.deaths or 0) end
            elseif st.lensMode == "footprint" then
                if (a.heatScore or 0) ~= (b.heatScore or 0) then return (a.heatScore or 0) > (b.heatScore or 0) end
            else
                if (a.isNear and 1 or 0) ~= (b.isNear and 1 or 0) then return a.isNear end
                if a.isNear and b.isNear and a.exploreMissing ~= b.exploreMissing then
                    return a.exploreMissing < b.exploreMissing
                end
                if (a.exploreDone and 1 or 0) ~= (b.exploreDone and 1 or 0) then return a.exploreDone end
            end
            return (a.name or "") < (b.name or "")
        end)
        for _, p in ipairs(rest) do table.insert(ordered, p) end

        -- Pre-register EVERY pin coordinate as an obstacle so labels NEVER cover other zone dots!
        local pinObstacles = {}
        for _, p in ipairs(ordered) do
            table.insert(pinObstacles, { key = p.key, x = p.x * cw, y = p.y * ch })
        end
        local placeTag = CreateTagPlacer(cw, ch, pinObstacles)

        local maxTags = (st.labelDensity == "all") and math.floor(20 * st.mapZoom)
            or ((st.labelDensity == "minimal") and 1 or math.floor(6 * st.mapZoom))
        local tagsShown = 0

        for i, p in ipairs(ordered) do
            local pb = v.pinPool[i]
            if not pb then
                pb = CreateFrame("Button", nil, ui.mapLayer)
                pb:SetSize(22, 22)
                pb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                pb.halo = pb:CreateTexture(nil, "BACKGROUND")
                pb.halo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                if type(pb.halo.SetBlendMode) == "function" then pb.halo:SetBlendMode("ADD") end
                pb.halo:SetPoint("CENTER", 0, 0)
                pb.orb = pb:CreateTexture(nil, "ARTWORK")
                pb.orb:SetTexture(Atlas and Atlas.DOT_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                pb.orb:SetPoint("CENTER", 0, 0)
                pb.tagBg = CreateFrame("Frame", nil, pb)
                pb.tagBg:SetHeight(16)
                C.ApplyBox(pb.tagBg, { 0.045, 0.040, 0.034, 0.78 }, { 0.56, 0.44, 0.24, 0.52 }, 1, { keepDark = true })
                pb.tag = pb.tagBg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                pb.tag:SetPoint("CENTER", 0, 0)
                v.pinPool[i] = pb
            end

            local px, py = p.x * cw, p.y * ch
            pb:ClearAllPoints()
            pb:SetPoint("CENTER", ui.mapLayer, "TOPLEFT", px, -py)

            local isSel = (selPin and p.key == selPin.key)
            pb:SetFrameLevel(isSel and 25 or ((st.lensMode == "death" and (p.deaths or 0) > 0) and 19 or (p.isNear and 18 or 12)))

            if isSel then
                ui.selRing:ClearAllPoints()
                ui.selRing:SetSize(26, 26)
                ui.selRing:SetPoint("CENTER", ui.mapLayer, "TOPLEFT", px, -py)
                ui.selRing:SetVertexColor(1.0, 0.86, 0.40, 0.96)
                ui.selRing:Show()
            end

            local hrs = (p.activeSeconds or 0) / 3600
            local heatRatio = math.sqrt(math.max(0, (p.heatScore or 0) / maxHeat))
            local deathRatio = math.sqrt(math.max(0, (p.deaths or 0) / maxDeaths))

            local orbSize = isSel and 12 or 8
            if st.lensMode == "footprint" and (p.heatScore or 0) > 0 then
                orbSize = isSel and 12 or math.floor(8 + heatRatio * 5)
            elseif st.lensMode == "death" and (p.deaths or 0) > 0 then
                orbSize = isSel and 12 or math.floor(8 + deathRatio * 6)
            elseif p.isNear then
                orbSize = isSel and 12 or 10
            end
            pb.orb:SetSize(orbSize, orbSize)

            -- Visual Hierarchy: Selected pin gets crisp gold bordered pill; unselected labels stay quiet & breathable
            local tagBgA = isSel and 0.92 or 0.72
            if st.lensMode == "death" then
                if (p.deaths or 0) > 0 then
                    local hSize = math.floor(22 + deathRatio * 26)
                    pb.halo:SetSize(hSize, hSize)
                    pb.halo:SetVertexColor(0.98, 0.22, 0.16, isSel and 0.78 or (0.34 + deathRatio * 0.30))
                    pb.halo:Show()
                    pb.orb:SetVertexColor(1.0, isSel and 0.64 or 0.36, 0.30, 1)
                    pb.tagBg:SetBackdropColor(0.09, 0.04, 0.04, tagBgA)
                    pb.tagBg:SetBackdropBorderColor(isSel and 1.0 or 0.78, isSel and 0.56 or 0.28, 0.26, isSel and 0.96 or 0.58)
                    pb.tag:SetTextColor(1.0, 0.82, 0.76)
                elseif p.state == "safe" then
                    pb.halo:Hide()
                    pb.orb:SetVertexColor(0.40, 0.92, 0.60, 0.88)
                    pb.tagBg:SetBackdropColor(0.04, 0.07, 0.05, tagBgA)
                    pb.tagBg:SetBackdropBorderColor(0.34, 0.78, 0.52, isSel and 0.92 or 0.50)
                    pb.tag:SetTextColor(0.74, 0.96, 0.82)
                else
                    pb.halo:Hide()
                    pb.orb:SetVertexColor(0.48, 0.44, 0.38, 0.58)
                    pb.tagBg:SetBackdropColor(0.05, 0.045, 0.04, tagBgA)
                    pb.tagBg:SetBackdropBorderColor(0.42, 0.36, 0.26, isSel and 0.88 or 0.42)
                    pb.tag:SetTextColor(0.74, 0.68, 0.58)
                end
            elseif st.lensMode == "footprint" and (p.heatScore or 0) > 0 then
                local hSize = math.floor(20 + heatRatio * 26)
                pb.halo:SetSize(hSize, hSize)
                pb.halo:SetVertexColor(0.98, 0.70, 0.20, isSel and 0.76 or (0.30 + heatRatio * 0.32))
                pb.halo:Show()
                pb.orb:SetVertexColor(1.0, isSel and 0.94 or 0.82, isSel and 0.58 or 0.34, 1)
                pb.tagBg:SetBackdropColor(0.07, 0.055, 0.035, tagBgA)
                pb.tagBg:SetBackdropBorderColor(isSel and 1.0 or 0.76, isSel and 0.84 or 0.58, 0.26, isSel and 0.96 or 0.52)
                pb.tag:SetTextColor(1.0, 0.92, 0.72)
            elseif isSel then
                pb.halo:SetSize(28, 28)
                pb.halo:SetVertexColor(0.98, 0.84, 0.36, 0.74)
                pb.halo:Show()
                pb.orb:SetVertexColor(1.0, 0.92, 0.56, 1)
                pb.tagBg:SetBackdropColor(0.08, 0.065, 0.04, 0.94)
                pb.tagBg:SetBackdropBorderColor(1.0, 0.86, 0.46, 0.98)
                pb.tag:SetTextColor(1.0, 0.95, 0.78)
            elseif p.state == "near" then
                pb.halo:SetSize(24, 24)
                pb.halo:SetVertexColor(0.24, 0.94, 0.88, 0.60)
                pb.halo:Show()
                pb.orb:SetVertexColor(0.36, 0.96, 0.90, 1)
                pb.tagBg:SetBackdropColor(0.04, 0.07, 0.07, 0.76)
                pb.tagBg:SetBackdropBorderColor(0.28, 0.80, 0.76, 0.68)
                pb.tag:SetTextColor(0.72, 0.99, 0.96)
            elseif p.state == "done" then
                pb.halo:SetSize(18, 18)
                pb.halo:SetVertexColor(0.96, 0.80, 0.34, 0.42)
                pb.halo:Show()
                pb.orb:SetVertexColor(0.98, 0.84, 0.40, 1)
                pb.tagBg:SetBackdropColor(0.06, 0.05, 0.035, 0.72)
                pb.tagBg:SetBackdropBorderColor(0.76, 0.60, 0.28, 0.52)
                pb.tag:SetTextColor(0.96, 0.86, 0.62)
            elseif p.state == "forever" then
                pb.halo:SetSize(18, 18)
                pb.halo:SetVertexColor(0.42, 0.92, 0.56, 0.40)
                pb.halo:Show()
                pb.orb:SetVertexColor(0.46, 0.94, 0.60, 1)
                pb.tagBg:SetBackdropColor(0.04, 0.06, 0.045, 0.72)
                pb.tagBg:SetBackdropBorderColor(0.38, 0.76, 0.48, 0.52)
                pb.tag:SetTextColor(0.72, 0.96, 0.78)
            else
                pb.halo:Hide()
                pb.orb:SetVertexColor(0.58, 0.52, 0.44, 0.68)
                pb.tagBg:SetBackdropColor(0.05, 0.045, 0.038, 0.70)
                pb.tagBg:SetBackdropBorderColor(0.36, 0.31, 0.24, 0.44)
                pb.tag:SetTextColor(0.76, 0.70, 0.60)
            end

            local lbl = p.name
            if st.lensMode == "explore" and p.isNear then
                lbl = string.format(L["%s 差%d"], p.name, p.exploreMissing)
            elseif st.lensMode == "explore" and p.state == "done" then
                lbl = p.name .. " ★"
            elseif st.lensMode == "footprint" then
                if (p.quests or 0) > 0 then
                    lbl = string.format(L["%s %d任"], p.name, p.quests)
                elseif hrs >= 0.1 then
                    lbl = string.format("%s %s", p.name, AC.FormatPlayTime(p.activeSeconds or 0))
                end
            elseif st.lensMode == "death" and (p.deaths or 0) > 0 then
                lbl = string.format(L["%s %d亡"], p.name, p.deaths)
            end
            pb.tag:SetText(lbl)
            local tw = EstimateTagWidth(pb.tag, lbl)
            pb.tagBg:SetWidth(tw)

            local wantTag = isSel or (tagsShown < maxTags and (
                st.labelDensity == "all"
                or (st.lensMode == "death" and (p.deaths or 0) > 0)
                or (st.lensMode == "footprint" and ((p.quests or 0) > 0 or hrs >= 0.4))
                or (st.lensMode == "explore" and (p.isNear or p.state == "done"))
            ))
            local placed = wantTag and placeTag(px, py, tw, 17, isSel, p.key) or nil
            if placed then
                pb.tagBg:ClearAllPoints()
                pb.tagBg:SetPoint(placed.pt, pb, placed.rel, placed.ox, placed.oy)
                pb.tagBg:Show()
                tagsShown = tagsShown + 1
            else
                pb.tagBg:Hide()
            end

            local pinRef = p
            pb:SetScript("OnClick", function(_, btn)
                if btn == "RightButton" then fn.HandleMapRightClick(); return end
                if st.selectedZoneKey == pinRef.key and pinRef.mapId and pinRef.mapId > 0 then
                    if st.viewMode == "WORLD" and pinRef.cont then st.viewMode = pinRef.cont end
                    st.zoomZoneKey = pinRef.key
                    st.selectedDeathIdx = nil
                    fn.ResetMapTransform()
                else
                    st.selectedZoneKey = pinRef.key
                end
                if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_tab") end
                v:Refresh()
            end)
            pb:SetScript("OnEnter", function(s)
                fn.ShowZoneHoverFeedback(pinRef)
                if GameTooltip then
                    GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                    local lvTxt = pinRef.isForever and L["无限服新图"] or string.format("Lv.%d-%d", pinRef.minLv or 1, pinRef.maxLv or 60)
                    GameTooltip:SetText(string.format("%s  (%s)", pinRef.name, lvTxt), 0.98, 0.84, 0.46)
                    if (pinRef.exploreMax or 0) > 0 then
                        GameTooltip:AddLine(string.format(L["官方探索：%d / %d%s"], pinRef.exploreCur or 0, pinRef.exploreMax,
                            pinRef.exploreDone and L["（已制霸）"] or string.format(L["（差 %d 处）"], pinRef.exploreMissing or 0)), 0.54, 0.92, 0.86)
                    end
                    if (pinRef.activeSeconds or 0) >= 60 or (pinRef.quests or 0) > 0 or (pinRef.deaths or 0) > 0 then
                        GameTooltip:AddLine(string.format(L["足迹记录：停留 %s · 任务 %d · 阵亡 %d"],
                            AC.FormatPlayTime(pinRef.activeSeconds or 0), pinRef.quests or 0, pinRef.deaths or 0), 0.88, 0.82, 0.70)
                    end
                    if st.lensMode == "death" and pinRef.topSubzone and pinRef.topSubzone ~= "" then
                        GameTooltip:AddLine(string.format(L["最高危地段：%s（%d 次）"], pinRef.topSubzone, pinRef.topSubzoneCount or 1), 0.98, 0.54, 0.46)
                    end
                    GameTooltip:AddLine(isSel and L["再次点击：进入本区域高清实景单图 >"] or L["左键选中 · 再次点击进入单图实景"], 0.64, 0.84, 0.80)
                    GameTooltip:Show()
                end
            end)
            pb:SetScript("OnLeave", function() fn.ClearHoverFeedback(); if GameTooltip then GameTooltip:Hide() end end)
            pb:Show()
        end
    end

    -- ========================================================================
    -- SUB-RENDERER: RIGHT BOTTOM ORDERED ZONE DIRECTORY / LEADERBOARD
    -- ========================================================================
    function fn.RenderRadarList(pins, stats, selPin, pal)
        ClearPool(v.radarPool)
        local listItems = {}
        local emptyMsg = ""

        local isExplore = (st.lensMode == "explore")
        ui.rdNearBtn:SetShown(isExplore)
        ui.rdAllBtn:SetShown(isExplore)
        v.rdHead:SetShown(not isExplore)

        if st.lensMode == "death" then
            v.rdHead:SetText(L["● 阵亡修罗榜"])
            v.rdHead:SetTextColor(pal.red[1], pal.red[2], pal.red[3])
            v.radarCard:SetBackdropBorderColor(0.78, 0.30, 0.26, 0.85)
            local dr = stats.deathReport or {}
            local topMax = (dr.topZones and dr.topZones[1] and dr.topZones[1].total) or 1
            for _, z in ipairs(dr.topZones or {}) do
                local fb = Atlas and Atlas.ZONE_COORDS and Atlas.ZONE_COORDS[z.key]
                table.insert(listItems, {
                    key = z.key, name = z.name, cont = fb and fb.c or nil,
                    badge = string.format(L["%d 次亡"], z.total or 0),
                    ratio = math.min(1, (z.total or 0) / math.max(1, topMax)),
                    canZoom = (z.mapId and z.mapId > 0), theme = "red",
                })
            end
            emptyMsg = L["全艾泽拉斯至今保持零阵亡！不愧是硬核荒野生存大师！"]
        elseif st.lensMode == "footprint" then
            v.rdHead:SetText(L["★ 足迹热力榜"])
            v.rdHead:SetTextColor(pal.gold[1], pal.gold[2], pal.gold[3])
            v.radarCard:SetBackdropBorderColor(0.78, 0.60, 0.24, 0.85)
            local topH = math.max(1, stats.maxHeat or 1)
            local sortedFp = {}
            for _, p in ipairs(pins) do
                if (p.heatScore or 0) > 0 then table.insert(sortedFp, p) end
            end
            table.sort(sortedFp, function(a, b) return (a.heatScore or 0) > (b.heatScore or 0) end)
            for _, p in ipairs(sortedFp) do
                table.insert(listItems, {
                    key = p.key, name = p.name, cont = p.cont,
                    badge = string.format(L["%d任 · %s"], p.quests or 0, AC.FormatPlayTime(p.activeSeconds or 0)),
                    ratio = math.min(1, (p.heatScore or 0) / topH),
                    canZoom = (p.mapId and p.mapId > 0), theme = "gold",
                })
            end
            emptyMsg = L["装插件后继续跑图与交任务，这里会自动绘出你的升级热力主战场！"]
        else
            ui.rdNearBtn:SetActive(st.exploreListFilter == "near")
            ui.rdAllBtn:SetActive(st.exploreListFilter == "all")
            v.radarCard:SetBackdropBorderColor(0.28, 0.70, 0.66, 0.80)

            if st.exploreListFilter == "near" then
                local nearList = {}
                for _, p in ipairs(pins) do
                    if p.isNear then table.insert(nearList, p) end
                end
                table.sort(nearList, function(a, b)
                    if a.exploreMissing ~= b.exploreMissing then return a.exploreMissing < b.exploreMissing end
                    return (a.exploreCur or 0) > (b.exploreCur or 0)
                end)
                for _, np in ipairs(nearList) do
                    table.insert(listItems, {
                        key = np.key, name = np.name, cont = np.cont,
                        badge = string.format(L["%d/%d 差%d"], np.exploreCur or 0, np.exploreMax or 0, np.exploreMissing or 0),
                        ratio = (np.exploreMax or 0) > 0 and ((np.exploreCur or 0) / np.exploreMax) or 0.8,
                        canZoom = (np.mapId and np.mapId > 0), theme = "teal",
                    })
                end
                emptyMsg = L["当前视图暂无差 1-3 处收尾的地图，点击上方「全部区域」可浏览全部进度。"]
            else
                local allList = {}
                for _, p in ipairs(pins) do
                    if (p.exploreMax or 0) > 0 then table.insert(allList, p) end
                end
                table.sort(allList, function(a, b)
                    local pa = (a.exploreMax > 0) and ((a.exploreCur or 0) / a.exploreMax) or 0
                    local pb = (b.exploreMax > 0) and ((b.exploreCur or 0) / b.exploreMax) or 0
                    if pa ~= pb then return pa > pb end
                    return (a.name or "") < (b.name or "")
                end)
                for _, ap in ipairs(allList) do
                    local pct = (ap.exploreMax > 0) and ((ap.exploreCur or 0) / ap.exploreMax) or 0
                    local theme = ap.exploreDone and "gold" or (ap.isNear and "teal" or "muted")
                    local badge = ap.exploreDone and L["★ 已制霸"]
                        or string.format("%d/%d", ap.exploreCur or 0, ap.exploreMax or 0)
                    table.insert(listItems, {
                        key = ap.key, name = ap.name, cont = ap.cont,
                        badge = badge, ratio = pct,
                        canZoom = (ap.mapId and ap.mapId > 0), theme = theme,
                    })
                end
                emptyMsg = L["当前视图暂无探索区域数据。"]
            end
        end

        v.rdCount:SetText(#listItems > 0 and string.format("%d", #listItems) or "")
        local ry = 0
        local rRowW = RIGHT_W - 34
        if v.radarEmpty then v.radarEmpty:Hide() end

        if #listItems == 0 then
            if not v.radarEmpty then
                local empty = CreateFrame("Frame", nil, v.radarScroll.content)
                empty:SetSize(rRowW, 56)
                empty.t = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                empty.t:SetPoint("TOPLEFT", 4, -6)
                empty.t:SetWidth(rRowW - 8)
                empty.t:SetJustifyH("LEFT")
                empty.t:SetSpacing(3)
                v.radarEmpty = empty
            end
            v.radarEmpty:ClearAllPoints()
            v.radarEmpty:SetPoint("TOPLEFT", 0, 0)
            v.radarEmpty.t:SetTextColor(pal.sub[1], pal.sub[2], pal.sub[3])
            v.radarEmpty.t:SetText(emptyMsg)
            v.radarEmpty:Show()
            ry = 58
        else
            for idx = 1, math.min(48, #listItems) do
                local item = listItems[idx]
                local row = v.radarPool[idx]
                if not row then
                    row = CreateFrame("Button", nil, v.radarScroll.content)
                    row:SetSize(rRowW, 26)
                    row.barFill = row:CreateTexture(nil, "ARTWORK", nil, -1)
                    row.barFill:SetPoint("TOPLEFT", 1, -1)
                    row.barFill:SetPoint("BOTTOMLEFT", 1, 1)
                    row.nm = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.nm:SetPoint("LEFT", 8, 0)
                    row.nm:SetWidth(124)
                    row.nm:SetJustifyH("LEFT")
                    row.nm:SetWordWrap(false)
                    row.cnt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.cnt:SetPoint("RIGHT", -8, 0)
                    v.radarPool[idx] = row
                end
                local isSel = (selPin and item.key == selPin.key) or (st.zoomZoneKey == item.key)
                local fillRatio = item.ratio or 0
                if fillRatio > 0.01 then
                    row.barFill:SetWidth(math.max(4, math.floor((rRowW - 2) * fillRatio)))
                    row.barFill:Show()
                else
                    row.barFill:Hide()
                end

                if item.theme == "red" then
                    C.ApplyBox(row, isSel and { 0.24, 0.08, 0.08, 0.96 } or { 0.11, 0.055, 0.055, 0.90 },
                        isSel and { 0.96, 0.42, 0.36, 1.0 } or { 0.62, 0.24, 0.22, 0.65 }, 1, { keepDark = true })
                    row.barFill:SetColorTexture(0.90, 0.24, 0.20, 0.20)
                    row.cnt:SetTextColor(pal.red[1], pal.red[2], pal.red[3])
                elseif item.theme == "gold" then
                    C.ApplyBox(row, isSel and { 0.22, 0.16, 0.07, 0.96 } or { 0.095, 0.08, 0.055, 0.90 },
                        isSel and { 0.98, 0.80, 0.36, 1.0 } or { 0.58, 0.46, 0.22, 0.65 }, 1, { keepDark = true })
                    row.barFill:SetColorTexture(0.94, 0.72, 0.24, 0.18)
                    row.cnt:SetTextColor(pal.gold[1], pal.gold[2], pal.gold[3])
                elseif item.theme == "teal" then
                    C.ApplyBox(row, isSel and { 0.12, 0.22, 0.21, 0.96 } or { 0.065, 0.085, 0.082, 0.90 },
                        isSel and { 0.42, 0.94, 0.88, 1.0 } or { 0.24, 0.56, 0.52, 0.65 }, 1, { keepDark = true })
                    row.barFill:SetColorTexture(0.22, 0.86, 0.80, 0.16)
                    row.cnt:SetTextColor(pal.teal[1], pal.teal[2], pal.teal[3])
                else
                    C.ApplyBox(row, isSel and { 0.18, 0.14, 0.08, 0.95 } or { 0.075, 0.068, 0.058, 0.84 },
                        isSel and { 0.92, 0.76, 0.36, 0.96 } or { 0.34, 0.29, 0.20, 0.52 }, 1, { keepDark = true })
                    row.barFill:SetColorTexture(0.76, 0.64, 0.38, 0.14)
                    row.cnt:SetTextColor(pal.muted[1], pal.muted[2], pal.muted[3])
                end

                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -ry)
                row.nm:SetText(item.name)
                if isSel then
                    row.nm:SetTextColor(1.0, 0.96, 0.74)
                else
                    row.nm:SetTextColor(pal.pri[1], pal.pri[2], pal.pri[3])
                end
                row.cnt:SetText(item.badge)

                local itemRef = item
                row:SetScript("OnEnter", function()
                    local mappedPin = st.curPinsByKey[itemRef.key]
                    if mappedPin then fn.ShowZoneHoverFeedback(mappedPin) end
                end)
                row:SetScript("OnLeave", fn.ClearHoverFeedback)
                row:SetScript("OnClick", function()
                    if not st.curPinsByKey[itemRef.key] and itemRef.cont and itemRef.cont ~= st.viewMode then
                        st.viewMode = itemRef.cont
                        st.zoomZoneKey = nil
                        st.selectedZoneKey = itemRef.key
                        fn.ResetMapTransform()
                    elseif st.selectedZoneKey == itemRef.key and itemRef.canZoom then
                        if st.viewMode == "WORLD" and itemRef.cont then st.viewMode = itemRef.cont end
                        st.zoomZoneKey = itemRef.key
                        st.selectedDeathIdx = nil
                        fn.ResetMapTransform()
                    else
                        st.selectedZoneKey = itemRef.key
                        if st.zoomZoneKey and st.zoomZoneKey ~= itemRef.key and itemRef.canZoom then
                            st.zoomZoneKey = itemRef.key
                            st.selectedDeathIdx = nil
                            fn.ResetMapTransform()
                        end
                    end
                    if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_tab") end
                    v:Refresh()
                end)
                row:Show()
                ry = ry + 29
            end
        end
        v.radarScroll:SetContentHeight(math.max(10, ry))
    end

    -- ========================================================================
    -- PUBLIC API METHODS (100% Backwards-Compatible!)
    -- ========================================================================
    function v:SetSubMode(mode, skipRefresh)
        if mode ~= "atlas" and mode ~= "classic" then mode = "atlas" end
        st.subMode = mode
        if not skipRefresh then self:Refresh() end
    end

    function v:SetMapZoom(nextZoom)
        fn.SetMapZoom(nextZoom, BASE_W * 0.5, BASE_H * 0.5, false)
    end

    function v:GetMapZoom()
        return st.mapZoom
    end

    function v:SetAtlasLens(nextLens, nextZoomZone)
        st.subMode = "atlas"
        if AC.SetSubTabState then AC.SetSubTabState("journey", "atlas") end
        if nextLens == "explore" or nextLens == "footprint" or nextLens == "death" then
            st.lensMode = nextLens
        end
        if nextZoomZone then
            local canon = Atlas and Atlas.ResolveCanonicalKey and Atlas.ResolveCanonicalKey(nextZoomZone) or nextZoomZone
            local fb = Atlas and Atlas.ZONE_COORDS and Atlas.ZONE_COORDS[canon]
            if fb and fb.c then st.viewMode = fb.c end
            st.zoomZoneKey = canon
            st.selectedZoneKey = canon
        else
            st.zoomZoneKey = nil
        end
        st.selectedDeathIdx = nil
        fn.ResetMapTransform()
        self:Refresh()
    end

    function v:Refresh()
        local isClassic = (st.subMode == "classic")
        for k, b in pairs(ui.contBtns) do b:SetActive((not isClassic) and (st.zoomZoneKey == nil) and (st.viewMode == k)) end
        ui.bExpLens:SetActive((not isClassic) and (st.lensMode == "explore"))
        ui.bFpLens:SetActive((not isClassic) and (st.lensMode == "footprint"))
        ui.bDeathLens:SetActive((not isClassic) and (st.lensMode == "death"))

        if isClassic then
            fn.StopMapInteractions()
            ui.atlasHost:Hide()
            ui.classicHost:Show()
            if self.legacyView and self.legacyView.Refresh then self.legacyView:Refresh() end
            return
        end
        ui.classicHost:Hide()
        ui.atlasHost:Show()

        local pal = GetPalette()
        self.lensBanner:SetTextColor(pal.gold[1], pal.gold[2], pal.gold[3])
        self.legLine:SetTextColor(pal.sub[1], pal.sub[2], pal.sub[3])
        self.contBarPct:SetTextColor(pal.gold[1], pal.gold[2], pal.gold[3])
        self.rdCount:SetTextColor(pal.muted[1], pal.muted[2], pal.muted[3])
        for i = 1, 3 do
            self.statWells[i].lbl:SetTextColor(pal.muted[1], pal.muted[2], pal.muted[3])
            self.statWells[i].val:SetTextColor(pal.pri[1], pal.pri[2], pal.pri[3])
            self.statWells[i].sub:SetTextColor(pal.muted[1], pal.muted[2], pal.muted[3])
        end

        local charKey = ctx.getCharKey()
        local pins, arcs, stats = {}, {}, { total = 0, done = 0, near = 0, visited = 0, maxHeat = 1, maxDeaths = 1 }
        if Atlas and Atlas.BuildPins then
            pins, arcs, stats = Atlas.BuildPins(charKey, st.viewMode, st.lensMode)
        end

        st.curPinsByKey = {}
        for _, p in ipairs(pins) do st.curPinsByKey[p.key] = p end

        local selPin = nil
        local targetKey = st.zoomZoneKey or st.selectedZoneKey
        if targetKey then selPin = st.curPinsByKey[targetKey] end
        if not selPin then
            -- Smart default selection: prefer near-complete or highest-activity zone over an untouched 0/10 zone!
            local best = nil
            for _, p in ipairs(pins) do
                if st.lensMode == "death" then
                    if not best or (p.deaths or 0) > (best.deaths or 0) then best = p end
                elseif st.lensMode == "footprint" then
                    if not best or (p.heatScore or 0) > (best.heatScore or 0) then best = p end
                else
                    local scP = (p.isNear and 10000 or 0) + (p.exploreDone and 500 or 0) + (p.exploreCur or 0) * 10
                    local scB = best and ((best.isNear and 10000 or 0) + (best.exploreDone and 500 or 0) + (best.exploreCur or 0) * 10) or -1
                    if scP > scB then best = p end
                end
            end
            selPin = best or pins[1]
            if selPin then st.selectedZoneKey = selPin.key end
        end

        local cw, ch = fn.ApplyLayerTransform()
        local contName = (st.viewMode == "EK" and L["东部王国"]) or (st.viewMode == "KAL" and L["卡利姆多"]) or L["艾泽拉斯全景"]
        local viewMapID = (st.viewMode == "EK" and Atlas and Atlas.MAP_IDS.EK)
            or (st.viewMode == "KAL" and Atlas and Atlas.MAP_IDS.KAL)
            or (Atlas and Atlas.MAP_IDS.WORLD) or 947
        st.curViewMapID = viewMapID

        fn.ClearHoverFeedback()
        ui.selRing:Hide()
        ClearPool(self.deathDotPool)
        ClearPool(self.subPinPool)
        ClearPool(self.heatPool)
        ClearPool(self.arcDots)
        ClearPool(self.pinPool)
        st.curSubPinsByName = {}
        st.curDeathPinsByIdx = {}

        local selSubInfo, selDeathInfo = nil, nil
        if st.zoomZoneKey then
            selSubInfo, selDeathInfo = fn.RenderSingleZone(charKey, selPin, contName, cw, ch, pal)
        else
            fn.RenderContinentMap(charKey, pins, arcs, stats, selPin, contName, viewMapID, cw, ch, pal)
        end

        fn.UpdatePostcard(selPin, charKey, selSubInfo, selDeathInfo)
        fn.RenderRadarList(pins, stats, selPin, pal)
    end

    return v
end
