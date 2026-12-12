-- ForeverTale: Dedicated Interactive Dungeon World Atlas (副本分布图)
-- Renders all 34 Classic & WoW Forever 1.60.1 Dungeons & Raids on Blizzard's native C_Map
-- World / Eastern Kingdoms / Kalimdor tiles with:
--   * Default Azeroth World Overview (switchable to EK / Kalimdor)
--   * Smooth cursor-centered zoom (100% - 300%), drag panning, right-click reset (0% idle OnUpdate)
--   * Smart Cluster Hubs for overlapping complexes (Blackrock Mountain 5x, Scarlet 2x, Azshara 2x)
--     that automatically fan out into individual pins when zoomed in (>= 170%)
--   * Run-count badges (hidden for 0-run dungeons; gold fit pulse for level-fit un-cleared)
--   * Per-character default with 1-click Warband Total toggle, Raid Lockout status, Top Companions,
--     1-click 3D Road Navigation, and Boss Dossier drill-down.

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

local ICON_DUNGEON = "Interface\\Icons\\Spell_Arcane_PortalStormWind"
local ICON_RAID    = "Interface\\Icons\\INV_Misc_Head_Dragon_01"
local ICON_HUB     = "Interface\\Icons\\INV_Misc_Key_11"

-- Exact 3:2 aspect ratio matching Blizzard's 1002x668 world/continent map art!
local MAP_W = 568
local MAP_H = 382
local BASE_W = MAP_W - 4 -- 564
local BASE_H = MAP_H - 4 -- 378
local RIGHT_W = CONTENT_W - MAP_W - 10 -- 276

-- Named multi-dungeon complexes for crisp cluster titles
local HUB_LABELS = {
    brd = "黑石山", lbrs = "黑石山", ubrs = "黑石山", mc = "黑石山", bwl = "黑石山",
    sm_halls = "血色修道院", sm = "血色修道院",
    blackmaw_hold = "艾萨拉木喉", deep_den_raid = "艾萨拉木喉",
    rfk = "剃刀荆棘谷地", rfd = "剃刀荆棘谷地",
}

local function GetDifficultyColor(fitKey)
    if fitKey == "fit" then
        return 0.46, 0.92, 0.64
    elseif fitKey == "challenge" then
        return 0.98, 0.72, 0.30
    elseif fitKey == "high" then
        return 0.96, 0.44, 0.40
    end
    return 0.64, 0.62, 0.58
end

local function GetCountTierColors(count, isRaid, isFitTodo)
    if count >= 20 then
        -- Mythic ember-purple / blazing gold for veteran farmers
        return { 0.98, 0.72, 0.98 }, { 0.92, 0.50, 0.98 }, { 0.30, 0.10, 0.34, 0.96 }
    elseif count >= 5 then
        -- Bright gold for favorite farm spots
        return { 0.99, 0.86, 0.36 }, { 0.96, 0.78, 0.28 }, { 0.26, 0.19, 0.06, 0.96 }
    elseif count >= 1 then
        -- Emerald / warm gold for cleared dungeons
        if isRaid then
            return { 0.56, 0.92, 0.72 }, { 0.38, 0.84, 0.58 }, { 0.08, 0.22, 0.15, 0.96 }
        end
        return { 0.48, 0.92, 0.68 }, { 0.34, 0.80, 0.56 }, { 0.08, 0.20, 0.14, 0.96 }
    elseif isFitTodo then
        -- Highlighted warm amber pulse for level-fit un-cleared dungeons
        return { 0.99, 0.84, 0.38 }, { 0.96, 0.74, 0.24 }, { 0.28, 0.18, 0.05, 0.96 }
    end
    -- Muted steel for un-cleared out-of-range dungeons
    return { 0.46, 0.44, 0.40 }, { 0.38, 0.36, 0.32 }, { 0.12, 0.11, 0.10, 0.90 }
end

local function GetDungeonDisplayName(item)
    if not item then return "" end
    local isEn = (AC.IsEnglish and AC.IsEnglish()) == true
    if isEn and item.en and item.en ~= "" then return item.en end
    return item.name or ""
end

local function FormatRunBadge(count)
    count = math.floor(tonumber(count) or 0)
    if count <= 0 then return "" end
    if count >= 100 then return "×99+" end
    return "×" .. tostring(count)
end

-- Build spatially clustered pins (< 1.7x zoom merges overlapping complexes; >= 1.7x fans them out!)
local function BuildDisplayNodes(items, viewMode, cw, ch, mapZoom, Atlas)
    local raw = {}
    for _, it in ipairs(items or {}) do
        if viewMode == "WORLD" or it.cont == viewMode then
            local nx, ny = 0.5, 0.5
            if Atlas and Atlas.ProjectPointToView then
                nx, ny = Atlas.ProjectPointToView(it.mapId, it.x, it.y, viewMode, it.zone)
            end
            raw[#raw + 1] = {
                item = it,
                nx = nx,
                ny = ny,
                px = nx * cw,
                py = ny * ch,
            }
        end
    end

    -- When zoomed >= 1.7x, fan out co-located dungeons cleanly in a small ring so every dungeon is directly clickable
    if mapZoom >= 1.7 then
        local groups = {}
        for _, r in ipairs(raw) do
            local placed = false
            for _, g in ipairs(groups) do
                local dx = r.px - g.cx
                local dy = r.py - g.cy
                if (dx * dx + dy * dy) <= (18 * 18) then
                    g.members[#g.members + 1] = r
                    placed = true
                    break
                end
            end
            if not placed then
                groups[#groups + 1] = { cx = r.px, cy = r.py, members = { r } }
            end
        end

        local nodes = {}
        for _, g in ipairs(groups) do
            local mCount = #g.members
            if mCount == 1 then
                local r = g.members[1]
                nodes[#nodes + 1] = {
                    isCluster = false,
                    key = r.item.key,
                    px = r.px,
                    py = r.py,
                    members = { r.item },
                    primary = r.item,
                    totalCount = r.item.count or 0,
                    clearedCount = (r.item.count or 0) > 0 and 1 or 0,
                    hasRaid = r.item.isRaid,
                    hasForever = r.item.isForever,
                    hasFitTodo = (r.item.fitKey == "fit" and (r.item.count or 0) == 0),
                }
            else
                local radius = (mCount >= 4) and 22 or 16
                for i, r in ipairs(g.members) do
                    local ang = ((i - 1) / mCount) * (math.pi * 2) - (math.pi * 0.5)
                    local fx = math.max(18, math.min(cw - 18, g.cx + math.cos(ang) * radius))
                    local fy = math.max(18, math.min(ch - 18, g.cy + math.sin(ang) * radius))
                    nodes[#nodes + 1] = {
                        isCluster = false,
                        key = r.item.key,
                        px = fx,
                        py = fy,
                        members = { r.item },
                        primary = r.item,
                        totalCount = r.item.count or 0,
                        clearedCount = (r.item.count or 0) > 0 and 1 or 0,
                        hasRaid = r.item.isRaid,
                        hasForever = r.item.isForever,
                        hasFitTodo = (r.item.fitKey == "fit" and (r.item.count or 0) == 0),
                    }
                end
            end
        end
        return nodes
    end

    -- Default / panoramic view: merge nearby/overlapping dungeons into clean Cluster Hubs
    local threshold = (viewMode == "WORLD") and 22 or 26
    local thrSq = threshold * threshold
    local clusters = {}
    for _, r in ipairs(raw) do
        local hubTag = HUB_LABELS[r.item.key]
        local hit = nil
        for _, cl in ipairs(clusters) do
            if hubTag and cl.hubTag == hubTag then
                hit = cl
                break
            end
            local dx = r.px - cl.px
            local dy = r.py - cl.py
            if (dx * dx + dy * dy) <= thrSq then
                hit = cl
                break
            end
        end
        if hit then
            local n = #hit.members + 1
            hit.px = (hit.px * (n - 1) + r.px) / n
            hit.py = (hit.py * (n - 1) + r.py) / n
            hit.members[n] = r.item
            if hubTag and not hit.hubTag then hit.hubTag = hubTag end
        else
            clusters[#clusters + 1] = {
                px = r.px,
                py = r.py,
                hubTag = hubTag,
                members = { r.item },
            }
        end
    end

    local nodes = {}
    for _, cl in ipairs(clusters) do
        table.sort(cl.members, function(a, b)
            if (a.minLv or 99) ~= (b.minLv or 99) then return (a.minLv or 99) < (b.minLv or 99) end
            return (a.idx or 0) < (b.idx or 0)
        end)
        local tot, clr = 0, 0
        local hasRaid, hasForever, hasFitTodo = false, false, false
        for _, it in ipairs(cl.members) do
            tot = tot + (it.count or 0)
            if (it.count or 0) > 0 then clr = clr + 1 end
            if it.isRaid then hasRaid = true end
            if it.isForever then hasForever = true end
            if it.fitKey == "fit" and (it.count or 0) == 0 then hasFitTodo = true end
        end
        local isCluster = (#cl.members > 1)
        local title = isCluster
            and (cl.hubTag and L[cl.hubTag] or (L[cl.members[1].zone] or cl.members[1].zone or ""))
            or GetDungeonDisplayName(cl.members[1])
        nodes[#nodes + 1] = {
            isCluster = isCluster,
            key = isCluster and ("hub:" .. cl.members[1].key) or cl.members[1].key,
            title = title,
            px = cl.px,
            py = cl.py,
            members = cl.members,
            primary = cl.members[1],
            totalCount = tot,
            clearedCount = clr,
            hasRaid = hasRaid,
            hasForever = hasForever,
            hasFitTodo = hasFitTodo,
        }
    end
    return nodes
end

function VV.BuildDungeonAtlasView(parent, ctx)
    local C = GetC()
    local Atlas = AC.AtlasData
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local st = {
        viewMode = "WORLD",    -- Default: Azeroth World Overview ("WORLD" | "EK" | "KAL")
        filterMode = "all",    -- "all" | "fit" | "dungeon" | "raid" | "forever" | "todo"
        warbandMode = false,   -- Default: current selected character; toggleable to Warband Total
        selectedKey = nil,     -- Selected dungeon key (nil = continent summary overview)
        selectedHub = nil,     -- Array of dungeon keys when clicking a cluster hub
        mapZoom = 1.0,
        panX = 0,
        panY = 0,
        curCw = BASE_W,
        curCh = BASE_H,
        dragStartX = nil,
        dragStartY = nil,
        dragPanX = 0,
        dragPanY = 0,
    }

    local ui = {}
    local fn = {}
    v.mapTiles = {}
    v.pinPool = {}
    v.topPool = {}
    v.fitPool = {}
    v.hubBtnPool = {}
    v.compPool = {}
    v.charBdPool = {}

    function fn.ResetMapTransform()
        st.mapZoom = 1.0
        st.panX = 0
        st.panY = 0
    end

    function fn.ClampPan()
        local maxPanX = math.max(0, st.curCw - BASE_W)
        local maxPanY = math.max(0, st.curCh - BASE_H)
        st.panX = math.max(0, math.min(maxPanX, st.panX))
        st.panY = math.max(0, math.min(maxPanY, st.panY))
    end

    function fn.ApplyPan()
        fn.ClampPan()
        ui.mapLayer:ClearAllPoints()
        ui.mapLayer:SetPoint("TOPLEFT", ui.mapCanvas, "TOPLEFT", -st.panX, st.panY)
        if ui.zoomLbl then
            ui.zoomLbl:SetText(string.format("%d%%", math.floor(st.mapZoom * 100 + 0.5)))
        end
    end

    function fn.SetMapZoom(newZoom, anchorX, anchorY)
        local oldZoom = st.mapZoom
        local targetZoom = math.max(1.0, math.min(3.0, newZoom or 1.0))
        if math.abs(targetZoom - oldZoom) < 0.01 then return end
        local ax = anchorX or (BASE_W * 0.5)
        local ay = anchorY or (BASE_H * 0.5)
        local fracX = (st.panX + ax) / math.max(1, st.curCw)
        local fracY = (st.panY + ay) / math.max(1, st.curCh)
        st.mapZoom = targetZoom
        st.curCw = math.floor(BASE_W * st.mapZoom + 0.5)
        st.curCh = math.floor(BASE_H * st.mapZoom + 0.5)
        st.panX = fracX * st.curCw - ax
        st.panY = fracY * st.curCh - ay
        fn.ClampPan()
        v:Refresh()
    end

    function fn.FocusOnDungeon(item)
        if not item then return end
        st.selectedKey = item.key
        st.selectedHub = nil
        if st.viewMode ~= "WORLD" and st.viewMode ~= item.cont then
            st.viewMode = item.cont
            fn.ResetMapTransform()
        end
        -- Gently zoom in when focusing from sidebar if currently at 100%
        if Atlas and Atlas.ProjectPointToView then
            local nx, ny = Atlas.ProjectPointToView(item.mapId, item.x, item.y, st.viewMode, item.zone)
            if st.mapZoom < 1.85 then
                st.mapZoom = 1.85
                st.curCw = math.floor(BASE_W * st.mapZoom + 0.5)
                st.curCh = math.floor(BASE_H * st.mapZoom + 0.5)
            end
            st.panX = nx * st.curCw - BASE_W * 0.5
            st.panY = ny * st.curCh - BASE_H * 0.5
            fn.ClampPan()
        end
        if AC.Audio and AC.Audio.Play then AC.Audio.Play("subtle_ping") end
        v:Refresh()
    end

    -- ========================================================================
    -- TOP TOOLBAR (Region | Filters | Character vs Warband Total)
    -- ========================================================================
    ui.contBtns = {}
    local bWORLD = C.CreatePillButton(v, L["全景"],     48, 24, function() fn.ResetMapTransform(); st.viewMode = "WORLD"; v:Refresh() end)
    local bEK    = C.CreatePillButton(v, L["东部王国"], 68, 24, function() fn.ResetMapTransform(); st.viewMode = "EK";    v:Refresh() end)
    local bKAL   = C.CreatePillButton(v, L["卡利姆多"], 68, 24, function() fn.ResetMapTransform(); st.viewMode = "KAL";   v:Refresh() end)
    ui.contBtns.WORLD, ui.contBtns.EK, ui.contBtns.KAL = bWORLD, bEK, bKAL
    local nextX = VV.LayoutPillRow({ bWORLD, bEK, bKAL }, 0, 0, 4)

    local sep1 = v:CreateTexture(nil, "ARTWORK")
    sep1:SetPoint("TOPLEFT", nextX + 5, -4)
    sep1:SetSize(1, 16)
    sep1:SetColorTexture(0.56, 0.45, 0.26, 0.48)

    ui.filterBtns = {}
    local fDefs = {
        { key = "all",     label = L["全部"],     w = 46 },
        { key = "fit",     label = L["★ 适龄"],   w = 64 },
        { key = "dungeon", label = L["5人本"],    w = 52 },
        { key = "raid",    label = L["团本"],     w = 46 },
        { key = "forever", label = L["无限新本"], w = 68 },
        { key = "todo",    label = L["未通"],     w = 46 },
    }
    local fBtns = {}
    for _, fd in ipairs(fDefs) do
        local fk = fd.key
        local btn = C.CreatePillButton(v, fd.label, fd.w, 24, function()
            st.filterMode = fk
            v:Refresh()
        end)
        ui.filterBtns[fk] = btn
        fBtns[#fBtns + 1] = btn
    end
    VV.LayoutPillRow(fBtns, nextX + 12, 0, 4)

    -- Right-aligned Per-Character vs Warband Total toggle pill
    ui.warbandBtn = C.CreatePillButton(v, L["当前角色"], 92, 24, function()
        st.warbandMode = not st.warbandMode
        if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_tab") end
        v:Refresh()
    end)
    ui.warbandBtn:SetPoint("TOPRIGHT", 0, 0)

    -- ========================================================================
    -- LEFT TOP: INTERACTIVE BLIZZARD NATIVE MAP CANVAS (568 x 382, exact 3:2)
    -- ========================================================================
    local mapFrame = C.CreateCard(v, MAP_W, MAP_H, C.COLORS.borderGold, { keepDark = true })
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

    ui.fallbackBg = ui.mapLayer:CreateTexture(nil, "BACKGROUND", nil, -2)
    ui.fallbackBg:SetAllPoints(ui.mapLayer)
    if AC.Surface and AC.Surface.SetVerticalGradient then
        AC.Surface.SetVerticalGradient(ui.fallbackBg, 0.08, 0.13, 0.18, 1.0, 0.04, 0.07, 0.11, 1.0)
    else
        ui.fallbackBg:SetColorTexture(0.06, 0.10, 0.14, 1.0)
    end

    -- Floating Zoom Controls (- / 100% / + / Reset)
    local zoomBar = CreateFrame("Frame", nil, mapFrame)
    zoomBar:SetSize(124, 22)
    zoomBar:SetPoint("BOTTOMRIGHT", -8, 8)
    zoomBar:SetFrameLevel(40)
    C.ApplyBox(zoomBar, { 0.06, 0.052, 0.044, 0.90 }, { 0.56, 0.44, 0.22, 0.72 }, 1, { keepDark = true })

    local zOut = CreateFrame("Button", nil, zoomBar)
    zOut:SetSize(22, 20); zOut:SetPoint("LEFT", 2, 0)
    local zOutT = zOut:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    zOutT:SetPoint("CENTER", 0, 0); zOutT:SetText("-"); zOutT:SetTextColor(0.92, 0.80, 0.48)
    zOut:SetScript("OnClick", function() fn.SetMapZoom(st.mapZoom - 0.4) end)

    ui.zoomLbl = zoomBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.zoomLbl:SetPoint("CENTER", -10, 0)
    ui.zoomLbl:SetText("100%")
    ui.zoomLbl:SetTextColor(0.86, 0.80, 0.68)

    local zIn = CreateFrame("Button", nil, zoomBar)
    zIn:SetSize(22, 20); zIn:SetPoint("RIGHT", -26, 0)
    local zInT = zIn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    zInT:SetPoint("CENTER", 0, 0); zInT:SetText("+"); zInT:SetTextColor(0.92, 0.80, 0.48)
    zIn:SetScript("OnClick", function() fn.SetMapZoom(st.mapZoom + 0.4) end)

    local zRst = CreateFrame("Button", nil, zoomBar)
    zRst:SetSize(24, 20); zRst:SetPoint("RIGHT", -2, 0)
    local zRstT = zRst:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    zRstT:SetPoint("CENTER", 0, 0); zRstT:SetText("1:1"); zRstT:SetTextColor(0.54, 0.88, 0.84)
    zRst:SetScript("OnClick", function()
        fn.ResetMapTransform()
        st.viewMode = "WORLD"
        v:Refresh()
    end)

    -- Drag-only OnUpdate & mouse wheel zoom (0% idle CPU!)
    local function StopDrag()
        st.dragStartX = nil
        ui.mapCanvas:SetScript("OnUpdate", nil)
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
        fn.SetMapZoom(st.mapZoom + ((delta and delta > 0) and 0.38 or -0.38), mx, my)
    end)
    ui.mapCanvas:SetScript("OnMouseDown", function(self, btn)
        if btn == "RightButton" then
            if st.mapZoom > 1.02 then
                fn.ResetMapTransform()
                v:Refresh()
            elseif st.viewMode ~= "WORLD" then
                st.viewMode = "WORLD"
                fn.ResetMapTransform()
                v:Refresh()
            elseif st.selectedKey then
                st.selectedKey = nil
                st.selectedHub = nil
                v:Refresh()
            end
            return
        end
        if btn == "LeftButton" and st.mapZoom > 1.02 and type(GetCursorPosition) == "function" then
            local cx, cy = GetCursorPosition()
            local sc = (type(self.GetEffectiveScale) == "function" and self:GetEffectiveScale()) or 1
            if cx and cy and sc > 0 then
                st.dragStartX, st.dragStartY = cx / sc, cy / sc
                st.dragPanX, st.dragPanY = st.panX, st.panY
                self:SetScript("OnUpdate", function(s)
                    if not st.dragStartX then s:SetScript("OnUpdate", nil); return end
                    local nx, ny = GetCursorPosition()
                    local esc = (type(s.GetEffectiveScale) == "function" and s:GetEffectiveScale()) or 1
                    if nx and ny and esc > 0 then
                        st.panX = st.dragPanX - ((nx / esc) - st.dragStartX)
                        st.panY = st.dragPanY + ((ny / esc) - st.dragStartY)
                        fn.ApplyPan()
                    end
                end)
            end
        end
    end)
    ui.mapCanvas:SetScript("OnMouseUp", StopDrag)
    v:SetScript("OnHide", StopDrag)

    -- ========================================================================
    -- LEFT BOTTOM: LEGEND + CONQUEST PROGRESS + 3 INTERACTIVE SUMMARY CARDS (568 x 176)
    -- ========================================================================
    local botCard = C.CreateCard(v, MAP_W, 176, C.COLORS.borderSubtle)
    botCard:SetPoint("TOPLEFT", 0, -(MAP_H + 42))

    ui.legendTxt = botCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.legendTxt:SetPoint("TOPLEFT", 12, -11)
    ui.legendTxt:SetWidth(MAP_W - 24)
    ui.legendTxt:SetJustifyH("LEFT")
    ui.legendTxt:SetWordWrap(false)
    ui.legendTxt:SetTextColor(0.72, 0.67, 0.58)
    ui.legendTxt:SetText(L["蓝徽 5人本 · 龙头 团本 · ★ 无限新本 · 金环 适龄未通 · 角标 累计次数"])

    ui.progTitle = botCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ui.progTitle:SetPoint("TOPLEFT", 12, -33)
    ui.progTitle:SetTextColor(0.96, 0.82, 0.46)

    ui.progRight = botCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.progRight:SetPoint("TOPRIGHT", -12, -34)
    ui.progRight:SetTextColor(0.54, 0.88, 0.84)

    local pTrack = CreateFrame("Frame", nil, botCard)
    pTrack:SetPoint("TOPLEFT", 12, -55)
    pTrack:SetSize(MAP_W - 24, 10)
    C.ApplyBox(pTrack, { 0.055, 0.048, 0.040, 0.96 }, { 0.42, 0.34, 0.20, 0.72 }, 1, { role = "well" })
    ui.progFill = pTrack:CreateTexture(nil, "ARTWORK")
    ui.progFill:SetPoint("LEFT", 2, 0)
    ui.progFill:SetHeight(6)
    if AC.Surface and AC.Surface.SetHorizontalGradient then
        AC.Surface.SetHorizontalGradient(ui.progFill, 0.62, 0.46, 0.14, 0.98, 0.98, 0.82, 0.34, 1.0)
    else
        ui.progFill:SetColorTexture(0.92, 0.76, 0.30, 0.96)
    end

    -- 3 symmetric interactive summary tiles (176 x 84 each)
    ui.statTiles = {}
    local tileDefs = {
        { key = "ek",  label = L["东部王国副本"], onClick = function() fn.ResetMapTransform(); st.viewMode = "EK"; v:Refresh() end },
        { key = "kal", label = L["卡利姆多副本"], onClick = function() fn.ResetMapTransform(); st.viewMode = "KAL"; v:Refresh() end },
        { key = "fit", label = L["当前适龄待通"], onClick = function() st.filterMode = (st.filterMode == "fit") and "all" or "fit"; v:Refresh() end },
    }
    for i, td in ipairs(tileDefs) do
        local tb = CreateFrame("Button", nil, botCard)
        tb:SetSize(176, 86)
        tb:SetPoint("TOPLEFT", 12 + (i - 1) * 184, -76)
        C.ApplyBox(tb, { 0.075, 0.066, 0.056, 0.95 }, { 0.34, 0.28, 0.18, 0.75 }, 1)
        tb.lbl = tb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tb.lbl:SetPoint("TOPLEFT", 10, -9)
        tb.lbl:SetText(td.label)
        tb.lbl:SetTextColor(0.68, 0.63, 0.54)
        tb.val = tb:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        tb.val:SetPoint("TOPLEFT", 10, -30)
        tb.val:SetTextColor(0.98, 0.86, 0.52)
        tb.sub = tb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tb.sub:SetPoint("BOTTOMLEFT", 10, 10)
        tb.sub:SetWidth(156)
        tb.sub:SetJustifyH("LEFT")
        tb.sub:SetWordWrap(false)
        tb.sub:SetTextColor(0.54, 0.86, 0.82)
        tb:SetScript("OnClick", td.onClick)
        tb:SetScript("OnEnter", function(s) s:SetBackdropBorderColor(0.92, 0.76, 0.34, 0.96) end)
        tb:SetScript("OnLeave", function(s) s:SetBackdropBorderColor(0.34, 0.28, 0.18, 0.75) end)
        ui.statTiles[td.key] = tb
    end

    -- ========================================================================
    -- RIGHT COLUMN: OVERVIEW (TOP RUNS + FIT RECS) OR SELECTED DUNGEON DOSSIER (276 x 566)
    -- ========================================================================
    local rightCard = C.CreateCard(v, RIGHT_W, CONTENT_H - 34, C.COLORS.borderSubtle)
    rightCard:SetPoint("TOPLEFT", MAP_W + 10, -34)

    -- Mode A: Overview Pane (when no dungeon is selected)
    ui.overviewPane = CreateFrame("Frame", nil, rightCard)
    ui.overviewPane:SetAllPoints(rightCard)

    ui.ovHead = ui.overviewPane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ui.ovHead:SetPoint("TOPLEFT", 12, -12)
    ui.ovHead:SetText(L["常刷副本排行 TOP 6"])
    ui.ovHead:SetTextColor(0.96, 0.82, 0.46)

    ui.ovHint = ui.overviewPane:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.ovHint:SetPoint("TOPLEFT", 12, -30)
    ui.ovHint:SetText(L["点击地图图标或下方榜单查看与导航"])
    ui.ovHint:SetTextColor(0.60, 0.56, 0.48)

    ui.topListHost = CreateFrame("Frame", nil, ui.overviewPane)
    ui.topListHost:SetPoint("TOPLEFT", 10, -50)
    ui.topListHost:SetSize(RIGHT_W - 20, 232)

    ui.topEmpty = ui.topListHost:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.topEmpty:SetPoint("TOPLEFT", 4, -10)
    ui.topEmpty:SetWidth(RIGHT_W - 28)
    ui.topEmpty:SetJustifyH("LEFT")
    ui.topEmpty:SetSpacing(4)
    ui.topEmpty:SetTextColor(0.62, 0.58, 0.50)
    ui.topEmpty:Hide()

    local rDiv = ui.overviewPane:CreateTexture(nil, "ARTWORK")
    rDiv:SetPoint("TOPLEFT", 12, -290)
    rDiv:SetSize(RIGHT_W - 24, 1)
    rDiv:SetColorTexture(0.56, 0.46, 0.24, 0.35)

    ui.fitHead = ui.overviewPane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ui.fitHead:SetPoint("TOPLEFT", 12, -302)
    ui.fitHead:SetText(L["当前适龄推荐"])
    ui.fitHead:SetTextColor(0.52, 0.90, 0.84)

    ui.fitScroll = C.CreateScrollArea(ui.overviewPane, RIGHT_W - 16, 230)
    ui.fitScroll:SetPoint("TOPLEFT", 8, -326)

    -- Mode B: Selected Dungeon / Cluster Hub Dossier Pane
    ui.detailPane = CreateFrame("Frame", nil, rightCard)
    ui.detailPane:SetAllPoints(rightCard)
    ui.detailPane:Hide()

    ui.backBtn = C.CreatePillButton(ui.detailPane, L["< 返回总览"], 82, 22, function()
        st.selectedKey = nil
        st.selectedHub = nil
        v:Refresh()
    end)
    ui.backBtn:SetPoint("TOPLEFT", 10, -10)

    ui.detailContTag = ui.detailPane:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.detailContTag:SetPoint("TOPRIGHT", -12, -14)
    ui.detailContTag:SetTextColor(0.62, 0.58, 0.50)

    -- Cluster Hub Switcher Strip (shown only when a multi-dungeon complex like Blackrock Mountain is clicked)
    ui.hubStrip = CreateFrame("Frame", nil, ui.detailPane)
    ui.hubStrip:SetPoint("TOPLEFT", 10, -38)
    ui.hubStrip:SetSize(RIGHT_W - 20, 50)
    ui.hubStrip:Hide()

    ui.detailBody = CreateFrame("Frame", nil, ui.detailPane)
    ui.detailBody:SetPoint("TOPLEFT", 10, -40)
    ui.detailBody:SetPoint("BOTTOMRIGHT", -10, 48)

    local heroBox = CreateFrame("Frame", nil, ui.detailBody)
    heroBox:SetPoint("TOPLEFT", 0, 0)
    heroBox:SetSize(RIGHT_W - 20, 64)
    C.ApplyBox(heroBox, { 0.08, 0.068, 0.052, 0.96 }, C.COLORS.borderGold, 1)

    ui.detIco = heroBox:CreateTexture(nil, "ARTWORK")
    ui.detIco:SetSize(38, 38)
    ui.detIco:SetPoint("LEFT", 10, 0)
    ui.detIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if AC.Surface and AC.Surface.ApplyCircleMask then AC.Surface.ApplyCircleMask(heroBox, ui.detIco) end

    ui.detName = heroBox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    ui.detName:SetPoint("TOPLEFT", 56, -10)
    ui.detName:SetWidth(RIGHT_W - 82)
    ui.detName:SetJustifyH("LEFT")
    ui.detName:SetWordWrap(false)
    ui.detName:SetTextColor(0.99, 0.88, 0.56)

    ui.detMeta = heroBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.detMeta:SetPoint("TOPLEFT", 56, -34)
    ui.detMeta:SetWidth(RIGHT_W - 82)
    ui.detMeta:SetJustifyH("LEFT")
    ui.detMeta:SetWordWrap(false)
    ui.detMeta:SetTextColor(0.74, 0.69, 0.60)

    -- Run Count Showcase Card
    local countBox = CreateFrame("Frame", nil, ui.detailBody)
    countBox:SetPoint("TOPLEFT", 0, -72)
    countBox:SetSize(RIGHT_W - 20, 74)
    C.ApplyBox(countBox, { 0.062, 0.072, 0.068, 0.95 }, { 0.34, 0.68, 0.58, 0.72 }, 1)

    ui.detCountLbl = countBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.detCountLbl:SetPoint("TOPLEFT", 10, -9)
    ui.detCountLbl:SetTextColor(0.66, 0.76, 0.72)

    ui.detCountVal = countBox:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    ui.detCountVal:SetPoint("TOPRIGHT", -10, -8)
    ui.detCountVal:SetTextColor(0.99, 0.86, 0.44)

    ui.detCountSub = countBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.detCountSub:SetPoint("BOTTOMLEFT", 10, 9)
    ui.detCountSub:SetWidth(RIGHT_W - 40)
    ui.detCountSub:SetJustifyH("LEFT")
    ui.detCountSub:SetWordWrap(true)
    ui.detCountSub:SetTextColor(0.76, 0.74, 0.66)

    -- Lockout / Boss / Companions / Tip scrollable info block
    ui.detInfoScroll = C.CreateScrollArea(ui.detailBody, RIGHT_W - 18, 286)
    ui.detInfoScroll:SetPoint("TOPLEFT", 0, -154)

    ui.detBossTxt = ui.detInfoScroll.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.detBossTxt:SetPoint("TOPLEFT", 2, -2)
    ui.detBossTxt:SetWidth(RIGHT_W - 36)
    ui.detBossTxt:SetJustifyH("LEFT")
    ui.detBossTxt:SetSpacing(3)

    ui.detTipTxt = ui.detInfoScroll.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.detTipTxt:SetWidth(RIGHT_W - 36)
    ui.detTipTxt:SetJustifyH("LEFT")
    ui.detTipTxt:SetSpacing(3)
    ui.detTipTxt:SetTextColor(0.78, 0.74, 0.64)

    ui.detExtraHost = CreateFrame("Frame", nil, ui.detInfoScroll.content)
    ui.detExtraHost:SetWidth(RIGHT_W - 36)

    -- Bottom Dual Action Buttons (3D Road Nav + Boss Dossier Drilldown)
    ui.navBtn = C.CreatePillButton(ui.detailPane, L["一键导航入口"], 124, 28, function()
        if v._selectedItem and AC.Navigator and AC.Navigator.SetWaypoint then
            local it = v._selectedItem
            local mid = (Atlas and Atlas.CLASSIC_ZONE_MAP_IDS and Atlas.CLASSIC_ZONE_MAP_IDS[it.zone]) or it.mapId
            AC.Navigator.SetWaypoint(mid, it.x, it.y, GetDungeonDisplayName(it), { zoneKey = it.zone })
            if AC.Audio and AC.Audio.Play then AC.Audio.Play("subtle_ping") end
        end
    end, true)
    ui.navBtn:SetPoint("BOTTOMLEFT", 10, 12)

    ui.dossierBtn = C.CreatePillButton(ui.detailPane, L["首领档案 >"], 124, 28, function()
        if v._selectedItem and AC.Drill and AC.Drill.Push then
            local it = v._selectedItem
            AC.Drill.Push("boss_dossier", { boss = it.boss, dungeon = it.name }, GetDungeonDisplayName(it))
        end
    end)
    ui.dossierBtn:SetPoint("BOTTOMRIGHT", -10, 12)

    -- ========================================================================
    -- PIN CREATION & RENDERING
    -- ========================================================================
    local function GetOrCreatePin(idx)
        local p = v.pinPool[idx]
        if p then return p end
        p = CreateFrame("Button", nil, ui.mapLayer)
        p:SetSize(26, 26)
        p:SetFrameLevel(20)

        p.halo = p:CreateTexture(nil, "BACKGROUND", nil, -1)
        p.halo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
        if type(p.halo.SetBlendMode) == "function" then p.halo:SetBlendMode("ADD") end
        p.halo:SetSize(42, 42)
        p.halo:SetPoint("CENTER", 0, 0)
        p.halo:Hide()

        p.ring = p:CreateTexture(nil, "BORDER")
        p.ring:SetTexture(Atlas and Atlas.RING_TEXTURE or "Interface\\Buttons\\WHITE8x8")
        p.ring:SetSize(28, 28)
        p.ring:SetPoint("CENTER", 0, 0)

        p.ico = p:CreateTexture(nil, "ARTWORK")
        p.ico:SetSize(20, 20)
        p.ico:SetPoint("CENTER", 0, 0)
        p.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        if AC.Surface and AC.Surface.ApplyCircleMask then AC.Surface.ApplyCircleMask(p, p.ico) end

        -- Run-count pill badge (top-right corner; hidden for 0-run non-fit dungeons per user spec!)
        p.badge = CreateFrame("Frame", nil, p)
        p.badge:SetSize(24, 14)
        p.badge:SetPoint("CENTER", p, "TOPRIGHT", 2, 1)
        p.badge:SetFrameLevel(26)
        p.badgeBg = p.badge:CreateTexture(nil, "BACKGROUND")
        p.badgeBg:SetAllPoints(p.badge)
        p.badgeTxt = p.badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        p.badgeTxt:SetPoint("CENTER", 0, 0)
        if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(p.badgeTxt, "Micro") end
        p.badge:Hide()

        -- Forever Original Star marker (bottom-left corner)
        p.star = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        p.star:SetPoint("CENTER", p, "BOTTOMLEFT", 1, 1)
        p.star:SetText("★")
        p.star:SetTextColor(0.46, 0.92, 0.88)
        p.star:Hide()

        -- Compact label underneath (shown on hubs, selected pins, or zoomed views) with dark shadow for crisp contrast
        p.lbl = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        p.lbl:SetPoint("TOP", p, "BOTTOM", 0, -2)
        p.lbl:SetTextColor(0.99, 0.94, 0.80)
        if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(p.lbl, "Micro") end
        if type(p.lbl.SetShadowColor) == "function" then p.lbl:SetShadowColor(0, 0, 0, 0.96) end
        if type(p.lbl.SetShadowOffset) == "function" then p.lbl:SetShadowOffset(1, -1) end
        p.lbl:Hide()

        v.pinPool[idx] = p
        return p
    end

    local function ShowNodeTooltip(owner, node, warbandMode)
        if not GameTooltip then return end
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        if node.isCluster then
            GameTooltip:AddLine(string.format(L["%s · %d 座副本群"], node.title or "", #node.members), 0.99, 0.86, 0.44)
            if node.totalCount > 0 then
                GameTooltip:AddLine(string.format(L["群内合计打本：%d 次（已征服 %d / %d）"],
                    node.totalCount, node.clearedCount, #node.members), 0.54, 0.90, 0.84)
            else
                GameTooltip:AddLine(L["尚未踏足此副本群"], 0.66, 0.62, 0.56)
            end
            GameTooltip:AddLine(" ")
            for _, it in ipairs(node.members) do
                local dr, dg, db = GetDifficultyColor(it.fitKey)
                local tag = it.isForever and " ★" or ""
                local rightStr = (it.count > 0) and string.format(L["%d 次"], it.count) or L["未通"]
                GameTooltip:AddDoubleLine(
                    string.format("%s (%s)%s", GetDungeonDisplayName(it), it.lvRangeText, tag),
                    rightStr,
                    dr, dg, db,
                    it.count > 0 and 0.98 or 0.56, it.count > 0 and 0.84 or 0.54, it.count > 0 and 0.42 or 0.50
                )
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["点击在右侧逐一查看 · 滚轮放大可展开独立标记"], 0.50, 0.88, 0.82)
        else
            local it = node.primary
            local dr, dg, db = GetDifficultyColor(it.fitKey)
            local title = GetDungeonDisplayName(it) .. (it.isForever and " ★" or "")
            GameTooltip:AddLine(title, 0.99, 0.86, 0.44)
            GameTooltip:AddDoubleLine(
                string.format("%s (%.1f, %.1f)", L[it.zone] or it.zone or "", it.x or 0, it.y or 0),
                it.lvRangeText,
                0.76, 0.72, 0.64, dr, dg, db
            )
            if it.count > 0 then
                local modeTag = warbandMode and L["战网全角色合计"] or L["当前角色累计"]
                GameTooltip:AddDoubleLine(modeTag, string.format(L["%d 次"], it.count), 0.54, 0.90, 0.84, 0.99, 0.86, 0.44)
                if it.totalSec > 0 then
                    GameTooltip:AddDoubleLine(L["累计在本次时长"], AC.FormatShortDuration(it.totalSec), 0.72, 0.68, 0.60, 0.88, 0.84, 0.74)
                end
                if it.lastAt > 0 then
                    GameTooltip:AddDoubleLine(L["最近一次打本"], FormatShortDate(it.lastAt), 0.72, 0.68, 0.60, 0.88, 0.84, 0.74)
                end
            else
                GameTooltip:AddLine(it.fitKey == "fit" and L["★ 当前等级正适合挑战！"] or L["尚未通关此副本"], dr, dg, db)
            end
            if it.lockout then
                GameTooltip:AddLine(string.format(L["本周团本进度：%d / %d 首领"],
                    it.lockout.encounterProgress or 0, it.lockout.numEncounters or 0), 0.98, 0.56, 0.48)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["点击查看详细档案与导航入口"], 0.50, 0.88, 0.82)
        end
        GameTooltip:Show()
    end

    -- ========================================================================
    -- MAIN REFRESH
    -- ========================================================================
    function v:Refresh()
        local charKey = ctx.getCharKey()
        local data = (AC.DeepData and AC.DeepData.GetDungeonAtlasData)
            and AC.DeepData.GetDungeonAtlasData(charKey, st.warbandMode) or nil
        if not data then return end

        -- Sync toolbar states
        for k, b in pairs(ui.contBtns) do b:SetActive(st.viewMode == k) end
        for k, b in pairs(ui.filterBtns) do b:SetActive(st.filterMode == k) end
        ui.warbandBtn:SetActive(st.warbandMode)
        if ui.warbandBtn.label then
            ui.warbandBtn.label:SetText(st.warbandMode
                and string.format(L["战网合计(%d)"], data.charCount or 1)
                or L["当前角色"])
        end

        -- Filter items
        local byKey = {}
        local filtered = {}
        for _, it in ipairs(data.items or {}) do
            byKey[it.key] = it
            local ok = true
            if st.filterMode == "fit" then
                ok = (it.fitKey == "fit")
            elseif st.filterMode == "dungeon" then
                ok = (not it.isRaid)
            elseif st.filterMode == "raid" then
                ok = (it.isRaid == true)
            elseif st.filterMode == "forever" then
                ok = (it.isForever == true)
            elseif st.filterMode == "todo" then
                ok = ((it.count or 0) == 0)
            end
            if ok then
                filtered[#filtered + 1] = it
            end
        end

        -- Resize map layer & render native Blizzard tiles
        st.curCw = math.floor(BASE_W * st.mapZoom + 0.5)
        st.curCh = math.floor(BASE_H * st.mapZoom + 0.5)
        ui.mapLayer:SetSize(st.curCw, st.curCh)
        if Atlas and Atlas.RenderBlizzardMapTiles then
            Atlas.RenderBlizzardMapTiles(ui.mapLayer, st.viewMode, v.mapTiles, ui.fallbackBg, nil, st.curCw, st.curCh)
        end
        fn.ApplyPan()

        -- Build clustered / fanned display nodes & render pins
        local nodes = BuildDisplayNodes(filtered, st.viewMode, st.curCw, st.curCh, st.mapZoom, Atlas)
        ClearPool(v.pinPool)

        for idx, node in ipairs(nodes) do
            local p = GetOrCreatePin(idx)
            local isSel = false
            if st.selectedKey then
                for _, m in ipairs(node.members) do
                    if m.key == st.selectedKey then isSel = true; break end
                end
            end

            local sz = node.isCluster and 28 or (node.hasRaid and 26 or 24)
            if isSel then sz = sz + 4 end
            p:SetSize(sz, sz)
            p.ring:SetSize(sz + 4, sz + 4)
            p.ico:SetSize(sz - 6, sz - 6)
            p:ClearAllPoints()
            p:SetPoint("CENTER", ui.mapLayer, "TOPLEFT", node.px, -node.py)
            p:SetFrameLevel(isSel and 32 or (node.isCluster and 26 or 22))

            local tex = node.isCluster and ICON_HUB or (node.hasRaid and ICON_RAID or ICON_DUNGEON)
            p.ico:SetTexture(tex)

            local fgCol, ringCol, bgCol = GetCountTierColors(node.totalCount, node.hasRaid, node.hasFitTodo)
            if node.totalCount > 0 or node.hasFitTodo or isSel then
                p.ico:SetAlpha(1.0)
                if type(p.ico.SetDesaturated) == "function" then p.ico:SetDesaturated(false) end
            else
                p.ico:SetAlpha(0.58)
                if type(p.ico.SetDesaturated) == "function" then p.ico:SetDesaturated(true) end
            end

            if isSel then
                p.ring:SetVertexColor(1.0, 0.92, 0.48, 1.0)
                p.halo:SetVertexColor(1.0, 0.84, 0.32, 0.65)
                p.halo:SetSize(sz + 22, sz + 22)
                p.halo:Show()
            elseif node.hasFitTodo then
                p.ring:SetVertexColor(ringCol[1], ringCol[2], ringCol[3], 1.0)
                p.halo:SetVertexColor(0.98, 0.78, 0.24, 0.45)
                p.halo:SetSize(sz + 18, sz + 18)
                p.halo:Show()
            elseif node.totalCount >= 5 then
                p.ring:SetVertexColor(ringCol[1], ringCol[2], ringCol[3], 1.0)
                p.halo:SetVertexColor(ringCol[1], ringCol[2], ringCol[3], 0.32)
                p.halo:SetSize(sz + 14, sz + 14)
                p.halo:Show()
            else
                p.ring:SetVertexColor(ringCol[1], ringCol[2], ringCol[3], 0.88)
                p.halo:Hide()
            end

            -- Run-count badge rule (per user spec: NEVER show "0" badge on un-cleared dungeons!)
            if node.totalCount > 0 then
                local txt = FormatRunBadge(node.totalCount)
                p.badgeTxt:SetText(txt)
                p.badgeTxt:SetTextColor(fgCol[1], fgCol[2], fgCol[3])
                p.badgeBg:SetColorTexture(bgCol[1], bgCol[2], bgCol[3], bgCol[4] or 0.94)
                local bw = math.max(20, math.floor((p.badgeTxt:GetStringWidth() or 14) + 8))
                p.badge:SetSize(bw, 14)
                p.badge:Show()
            elseif node.hasFitTodo then
                p.badgeTxt:SetText(L["适"])
                p.badgeTxt:SetTextColor(0.99, 0.88, 0.42)
                p.badgeBg:SetColorTexture(0.28, 0.18, 0.05, 0.96)
                p.badge:SetSize(16, 14)
                p.badge:Show()
            else
                p.badge:Hide()
            end

            p.star:SetShown(node.hasForever)

            -- Clean smart labels: show on clusters, selected pins, or zoomed >= 1.4x
            if isSel or node.isCluster or st.mapZoom >= 1.4 then
                local labelTxt = node.isCluster
                    and string.format("%s(%d)", node.title or "", #node.members)
                    or GetDungeonDisplayName(node.primary)
                p.lbl:SetText(labelTxt)
                p.lbl:SetTextColor(isSel and 1.0 or 0.92, isSel and 0.92 or 0.86, isSel and 0.56 or 0.72)
                p.lbl:Show()
            else
                p.lbl:Hide()
            end

            local nodeRef = node
            p:SetScript("OnEnter", function(s)
                ShowNodeTooltip(s, nodeRef, st.warbandMode)
            end)
            p:SetScript("OnLeave", function()
                if GameTooltip then GameTooltip:Hide() end
            end)
            p:SetScript("OnClick", function()
                if nodeRef.isCluster then
                    local keys = {}
                    for _, m in ipairs(nodeRef.members) do keys[#keys + 1] = m.key end
                    st.selectedHub = keys
                    -- Keep existing selection if already inside this hub; else select highest-count or first
                    local keep = false
                    for _, k in ipairs(keys) do
                        if k == st.selectedKey then keep = true; break end
                    end
                    if not keep then st.selectedKey = keys[1] end
                else
                    st.selectedHub = nil
                    st.selectedKey = nodeRef.primary.key
                end
                if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_tab") end
                v:Refresh()
            end)
            p:Show()
        end

        -- Bottom summary progress bar & 3 interactive tiles
        local t = data.totals
        local vTot, vClr, vRuns, vLabel
        if st.viewMode == "EK" then
            vTot, vClr, vRuns, vLabel = t.ekTotal, t.ekCleared, t.ekRuns, L["东部王国"]
        elseif st.viewMode == "KAL" then
            vTot, vClr, vRuns, vLabel = t.kalTotal, t.kalCleared, t.kalRuns, L["卡利姆多"]
        else
            vTot, vClr, vRuns, vLabel = t.all, t.cleared, t.runs, L["艾泽拉斯全景"]
        end
        local pct = (vTot > 0) and math.floor((vClr / vTot) * 100 + 0.5) or 0
        ui.progTitle:SetText(string.format(L["%s · 已征服 %d / %d 座 (%d%%)"], vLabel, vClr, vTot, pct))
        ui.progRight:SetText(string.format(L["累计打本 %d 次"], vRuns))
        ui.progFill:SetWidth(math.max(2, math.floor((MAP_W - 28) * math.min(1, pct / 100))))

        ui.statTiles.ek.val:SetText(string.format("%d / %d", t.ekCleared, t.ekTotal))
        ui.statTiles.ek.sub:SetText(string.format(L["累计 %d 次 · 查看 >"], t.ekRuns))
        ui.statTiles.kal.val:SetText(string.format("%d / %d", t.kalCleared, t.kalTotal))
        ui.statTiles.kal.sub:SetText(string.format(L["累计 %d 次 · 查看 >"], t.kalRuns))
        ui.statTiles.fit.val:SetText(string.format(L["%d 座待通"], t.fitTodo))
        ui.statTiles.fit.sub:SetText(string.format(L["Lv.%d 适龄 · 筛选 >"], data.playerLv or 1))

        -- ====================================================================
        -- RIGHT COLUMN: DETAIL DOSSIER OR OVERVIEW LIST
        -- ====================================================================
        local selItem = st.selectedKey and byKey[st.selectedKey] or nil
        v._selectedItem = selItem

        if selItem then
            ui.overviewPane:Hide()
            ui.detailPane:Show()
            ui.detailContTag:SetText((selItem.cont == "KAL") and L["卡利姆多"] or L["东部王国"])

            -- Hub switcher strip (if user clicked a cluster like Blackrock Mountain)
            ClearPool(v.hubBtnPool)
            if st.selectedHub and #st.selectedHub > 1 then
                ui.hubStrip:Show()
                local hx, hy = 0, 0
                for i, hk in ipairs(st.selectedHub) do
                    local hit = byKey[hk]
                    if hit then
                        local b = v.hubBtnPool[i]
                        local lbl = GetDungeonDisplayName(hit)
                        if (hit.count or 0) > 0 then lbl = lbl .. " ×" .. tostring(hit.count) end
                        local bw = math.min(124, math.max(66, #lbl * 4 + 20))
                        if hx + bw > (RIGHT_W - 20) and hx > 0 then
                            hx = 0
                            hy = hy + 24
                        end
                        if not b then
                            b = C.CreatePillButton(ui.hubStrip, lbl, bw, 20, function() end)
                            v.hubBtnPool[i] = b
                        end
                        b:SetSize(bw, 20)
                        if b.label then b.label:SetText(lbl) end
                        b:ClearAllPoints()
                        b:SetPoint("TOPLEFT", hx, -hy)
                        b:SetActive(hk == selItem.key)
                        local targetK = hk
                        b:SetScript("OnClick", function()
                            st.selectedKey = targetK
                            v:Refresh()
                        end)
                        b:Show()
                        hx = hx + bw + 4
                    end
                end
                local stripH = hy + 24
                ui.hubStrip:SetHeight(stripH)
                ui.detailBody:ClearAllPoints()
                ui.detailBody:SetPoint("TOPLEFT", 10, -(40 + stripH + 6))
                ui.detailBody:SetPoint("BOTTOMRIGHT", -10, 48)
            else
                ui.hubStrip:Hide()
                ui.detailBody:ClearAllPoints()
                ui.detailBody:SetPoint("TOPLEFT", 10, -40)
                ui.detailBody:SetPoint("BOTTOMRIGHT", -10, 48)
            end

            ui.detIco:SetTexture(selItem.isRaid and ICON_RAID or ICON_DUNGEON)
            ui.detName:SetText(GetDungeonDisplayName(selItem) .. (selItem.isForever and " ★" or ""))
            local dr, dg, db = GetDifficultyColor(selItem.fitKey)
            ui.detMeta:SetText(string.format("%s (%.1f, %.1f) · %s",
                L[selItem.zone] or selItem.zone or "", selItem.x or 0, selItem.y or 0, selItem.lvRangeText))
            ui.detMeta:SetTextColor(dr, dg, db)

            ui.detCountLbl:SetText(st.warbandMode and L["战网全角色累计次数"] or L["当前角色累计打本"])
            if selItem.count > 0 then
                ui.detCountVal:SetText(string.format(L["%d 次"], selItem.count))
                ui.detCountVal:SetTextColor(0.99, 0.86, 0.44)
                local parts = {}
                if selItem.officialKills > 0 then parts[#parts + 1] = string.format(L["尾王击杀 %d"], selItem.officialKills) end
                if selItem.localEntries > 0 then parts[#parts + 1] = string.format(L["进本 %d"], selItem.localEntries) end
                if selItem.totalSec > 0 then parts[#parts + 1] = L["耗时 "] .. AC.FormatShortDuration(selItem.totalSec) end
                if selItem.lastAt > 0 then parts[#parts + 1] = L["最近 "] .. FormatShortDate(selItem.lastAt) end
                ui.detCountSub:SetText(#parts > 0 and table.concat(parts, " · ") or L["已由探地者传承点亮记录"])
            else
                ui.detCountVal:SetText(L["未通"])
                ui.detCountVal:SetTextColor(0.58, 0.54, 0.48)
                ui.detCountSub:SetText(selItem.fitKey == "fit"
                    and L["正值当前角色推荐等级，快喊上队友出发吧！"]
                    or L["暂未留下该副本的征战记录。"])
            end

            -- Info block: Boss, Raid Lockout, Tip, Warband Character Breakdown & Top Companions
            local lines = {
                string.format(L["|cFFF2CF7E最终首领：|r%s"], L[selItem.boss] or selItem.boss or "-"),
            }
            if selItem.isRaid then
                if selItem.lockout then
                    lines[#lines + 1] = string.format(L["|cFFF87171本周团本 CD：|r已击杀 %d / %d 首领"],
                        selItem.lockout.encounterProgress or 0, selItem.lockout.numEncounters or 0)
                else
                    lines[#lines + 1] = L["|cFF4ADE80本周团本 CD：|r尚未锁定，可挑战"]
                end
            end
            if selItem.isForever then
                lines[#lines + 1] = L["|cFF5EECE0无限服原创副本|r · 计入探地者/征服者传承"]
            end
            ui.detBossTxt:SetText(table.concat(lines, "\n"))

            local yOff = (ui.detBossTxt:GetStringHeight() or 20) + 12
            ui.detTipTxt:ClearAllPoints()
            ui.detTipTxt:SetPoint("TOPLEFT", 2, -yOff)
            ui.detTipTxt:SetText(L[selItem.tip] or selItem.tip or "")
            yOff = yOff + (ui.detTipTxt:GetStringHeight() or 30) + 12

            ClearPool(v.charBdPool)
            ClearPool(v.compPool)
            ui.detExtraHost:ClearAllPoints()
            ui.detExtraHost:SetPoint("TOPLEFT", 0, -yOff)
            local ey = 0

            if st.warbandMode and #(selItem.charBreakdown or {}) > 0 then
                for i, cb in ipairs(selItem.charBreakdown) do
                    if i > 5 then break end
                    local r = v.charBdPool[i]
                    if not r then
                        r = CreateFrame("Frame", nil, ui.detExtraHost)
                        r:SetSize(RIGHT_W - 38, 22)
                        C.ApplyBox(r, { 0.08, 0.072, 0.062, 0.90 }, { 0.30, 0.25, 0.18, 0.65 }, 1)
                        r.nm = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        r.nm:SetPoint("LEFT", 8, 0)
                        r.cnt = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        r.cnt:SetPoint("RIGHT", -8, 0)
                        v.charBdPool[i] = r
                    end
                    r:ClearAllPoints()
                    r:SetPoint("TOPLEFT", 0, -ey)
                    local cr, cg, cbl = AC.GetClassColorRGB(cb.classToken)
                    r.nm:SetText(string.format("%s (Lv.%d)", cb.name or "", cb.level or 1))
                    r.nm:SetTextColor(cr, cg, cbl)
                    r.cnt:SetText(string.format(L["%d 次"], cb.count or 0))
                    r.cnt:SetTextColor(0.98, 0.86, 0.46)
                    r:Show()
                    ey = ey + 26
                end
            elseif #(selItem.companions or {}) > 0 then
                for i, cp in ipairs(selItem.companions) do
                    if i > 4 then break end
                    local r = v.compPool[i]
                    if not r then
                        r = CreateFrame("Frame", nil, ui.detExtraHost)
                        r:SetSize(RIGHT_W - 38, 22)
                        C.ApplyBox(r, { 0.072, 0.086, 0.094, 0.90 }, { 0.24, 0.42, 0.50, 0.65 }, 1)
                        r.nm = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        r.nm:SetPoint("LEFT", 8, 0)
                        r.cnt = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        r.cnt:SetPoint("RIGHT", -8, 0)
                        v.compPool[i] = r
                    end
                    r:ClearAllPoints()
                    r:SetPoint("TOPLEFT", 0, -ey)
                    local cr, cg, cbl = AC.GetClassColorRGB(cp.classToken)
                    r.nm:SetText(string.format(L["同行战友：%s"], cp.name or ""))
                    r.nm:SetTextColor(cr, cg, cbl)
                    r.cnt:SetText(string.format(L["同打 %d 次"], cp.runs or 1))
                    r.cnt:SetTextColor(0.54, 0.88, 0.84)
                    r:Show()
                    ey = ey + 26
                end
            end
            ui.detExtraHost:SetHeight(math.max(4, ey))
            ui.detInfoScroll:SetContentHeight(math.max(10, yOff + ey + 8))
        else
            ui.detailPane:Hide()
            ui.overviewPane:Show()

            -- Top 6 Most-Run Dungeons in current continent/world view
            local ranked = {}
            for _, it in ipairs(data.items or {}) do
                if (st.viewMode == "WORLD" or it.cont == st.viewMode) and (it.count or 0) > 0 then
                    ranked[#ranked + 1] = it
                end
            end
            table.sort(ranked, function(a, b)
                if a.count ~= b.count then return a.count > b.count end
                return (a.minLv or 0) > (b.minLv or 0)
            end)

            ClearPool(v.topPool)
            if #ranked == 0 then
                ui.topEmpty:SetText(L["当前视角下还没有通关记录。\n击败副本尾王或离开副本后，将自动记录打本次数并在地图亮起金色角标！"])
                ui.topEmpty:Show()
            else
                ui.topEmpty:Hide()
                local maxCnt = math.max(1, ranked[1].count or 1)
                for i = 1, math.min(6, #ranked) do
                    local it = ranked[i]
                    local row = v.topPool[i]
                    if not row then
                        row = CreateFrame("Button", nil, ui.topListHost)
                        row:SetSize(RIGHT_W - 20, 34)
                        C.ApplyBox(row, { 0.08, 0.07, 0.058, 0.94 }, { 0.30, 0.25, 0.17, 0.72 }, 1)
                        row.nm = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        row.nm:SetPoint("TOPLEFT", 8, -6)
                        row.nm:SetWidth(RIGHT_W - 84)
                        row.nm:SetJustifyH("LEFT")
                        row.nm:SetWordWrap(false)
                        row.cnt = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                        row.cnt:SetPoint("TOPRIGHT", -8, -5)
                        row.trk = row:CreateTexture(nil, "ARTWORK")
                        row.trk:SetPoint("BOTTOMLEFT", 8, 6)
                        row.trk:SetSize(RIGHT_W - 36, 5)
                        row.trk:SetColorTexture(0.16, 0.14, 0.11, 0.95)
                        row.fl = row:CreateTexture(nil, "OVERLAY")
                        row.fl:SetPoint("LEFT", row.trk, "LEFT", 0, 0)
                        row.fl:SetHeight(5)
                        v.topPool[i] = row
                    end
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", 0, -(i - 1) * 38)
                    row.nm:SetText(string.format("%d. %s%s", i, GetDungeonDisplayName(it), it.isForever and " ★" or ""))
                    row.nm:SetTextColor(0.95, 0.90, 0.78)
                    row.cnt:SetText(string.format("×%d", it.count))
                    local fgCol = GetCountTierColors(it.count, it.isRaid, false)
                    row.cnt:SetTextColor(fgCol[1], fgCol[2], fgCol[3])
                    row.fl:SetWidth(math.max(4, math.floor((RIGHT_W - 36) * ((it.count or 0) / maxCnt))))
                    row.fl:SetColorTexture(fgCol[1], fgCol[2], fgCol[3], 0.92)
                    local itemRef = it
                    row:SetScript("OnClick", function() fn.FocusOnDungeon(itemRef) end)
                    row:SetScript("OnEnter", function(s) s:SetBackdropBorderColor(0.94, 0.78, 0.36, 0.96) end)
                    row:SetScript("OnLeave", function(s) s:SetBackdropBorderColor(0.30, 0.25, 0.17, 0.72) end)
                    row:Show()
                end
            end

            -- Level-Fit Recommendations (un-cleared first!)
            local fitList = {}
            for _, it in ipairs(data.items or {}) do
                if it.fitKey == "fit" or it.fitKey == "challenge" then
                    fitList[#fitList + 1] = it
                end
            end
            table.sort(fitList, function(a, b)
                local aTodo = (a.count or 0) == 0 and 1 or 0
                local bTodo = (b.count or 0) == 0 and 1 or 0
                if aTodo ~= bTodo then return aTodo > bTodo end
                if (a.fitKey == "fit") ~= (b.fitKey == "fit") then return a.fitKey == "fit" end
                return (a.minLv or 99) < (b.minLv or 99)
            end)

            ui.fitHead:SetText(string.format(L["Lv.%d 适龄副本推荐"], data.playerLv or 1))
            ClearPool(v.fitPool)
            local fy = 0
            for i, it in ipairs(fitList) do
                if i > 10 then break end
                local row = v.fitPool[i]
                if not row then
                    row = CreateFrame("Button", nil, ui.fitScroll.content)
                    row:SetSize(RIGHT_W - 32, 42)
                    C.ApplyBox(row, { 0.075, 0.072, 0.062, 0.92 }, { 0.28, 0.24, 0.18, 0.68 }, 1)
                    row.nm = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.nm:SetPoint("TOPLEFT", 8, -6)
                    row.nm:SetWidth(RIGHT_W - 92)
                    row.nm:SetJustifyH("LEFT")
                    row.nm:SetWordWrap(false)
                    row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(row.sub, "Micro") end
                    row.sub:SetPoint("BOTTOMLEFT", 8, 6)
                    row.sub:SetWidth(RIGHT_W - 92)
                    row.sub:SetJustifyH("LEFT")
                    row.sub:SetWordWrap(false)
                    row.sub:SetTextColor(0.62, 0.58, 0.50)
                    row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.tag:SetPoint("RIGHT", -8, 0)
                    v.fitPool[i] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -fy)
                row.nm:SetText(GetDungeonDisplayName(it) .. (it.isForever and " ★" or ""))
                row.nm:SetTextColor(0.95, 0.90, 0.78)
                row.sub:SetText(string.format("%s · %s", L[it.zone] or it.zone or "", it.lvRangeText))
                if (it.count or 0) > 0 then
                    row.tag:SetText(string.format("×%d", it.count))
                    row.tag:SetTextColor(0.48, 0.92, 0.68)
                else
                    row.tag:SetText(L["未通"])
                    row.tag:SetTextColor(0.98, 0.80, 0.36)
                end
                local itemRef = it
                row:SetScript("OnClick", function() fn.FocusOnDungeon(itemRef) end)
                row:SetScript("OnEnter", function(s) s:SetBackdropBorderColor(0.92, 0.76, 0.34, 0.95) end)
                row:SetScript("OnLeave", function(s) s:SetBackdropBorderColor(0.28, 0.24, 0.18, 0.68) end)
                row:Show()
                fy = fy + 46
            end
            ui.fitScroll:SetContentHeight(math.max(10, fy))
        end
    end

    return v
end
