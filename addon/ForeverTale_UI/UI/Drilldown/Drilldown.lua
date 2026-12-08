-- ForeverTale: Unified 3-Level Drill-Down Router & Armory Deep Views (v1.4.0)
-- Provides breadcrumb navigation stack (Level 1 -> Level 2 -> Level 3) inside the main panel
-- plus lazy-loaded Armory drill-downs: Mounts, Wardrobe (Collected + Missing + DressUp),
-- Classic Transmog Sets Radar, Pets, Toys, and Per-Slot Lv.1-60 Gear Lineage.

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local Drill = {}
AC.Drill = Drill

local CONTENT_W = 854
local BODY_H = 556
Drill.CONTENT_W = CONTENT_W
Drill.BODY_H = BODY_H

local hostFrame = nil
local onVisibilityChange = nil
local getSelectedCharKey = nil
local setSelectedCharKey = nil
local stack = {}          -- { { route, params, label }, ... }
local registry = {}       -- [routeKey] = builder(bodyHost, helpers) -> viewFrame
local builtViews = {}     -- [routeKey] = viewFrame
local activeView = nil

local function GetC()
    return AC.Charts
end

local function ClearPool(pool)
    if not pool then return end
    for i = 1, #pool do
        pool[i]:Hide()
    end
end

local function AddSectionHeader(parent, titleText, hintText, titleColor)
    local t = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    t:SetPoint("TOPLEFT", 12, -10)
    t:SetText(titleText or "")
    local tc = titleColor or GetC().COLORS.textWarm
    t:SetTextColor(tc[1], tc[2], tc[3])

    local h = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    h:SetPoint("TOPRIGHT", -12, -12)
    h:SetText(hintText or "")
    h:SetTextColor(0.58, 0.53, 0.45)
    return t, h
end

local function FormatDate(ts)
    if not ts or ts <= 0 then return "--" end
    return date("%m-%d %H:%M", ts)
end

local function FormatShortDay(ts)
    if not ts or ts <= 0 then return "--" end
    return date("%Y-%m-%d", ts)
end

-- Shared helpers passed to every registered drill-down view builder
Drill.Helpers = {
    CONTENT_W = CONTENT_W,
    BODY_H = BODY_H,
    GetC = GetC,
    ClearPool = ClearPool,
    AddSectionHeader = AddSectionHeader,
    FormatDate = FormatDate,
    FormatShortDay = FormatShortDay,
    GetCharKey = function()
        return (getSelectedCharKey and getSelectedCharKey()) or AC.charKey
    end,
    SetCharKey = function(k)
        if setSelectedCharKey then setSelectedCharKey(k) end
    end,
}

function Drill.RegisterView(routeKey, builderFn)
    registry[routeKey] = builderFn
end

function Drill.SetRightAction(label, fn, isGold)
    if not hostFrame or not hostFrame.rightBtn then return end
    local btn = hostFrame.rightBtn
    if not label or not fn then
        btn:Hide()
        return
    end
    btn.label:SetText(label)
    local w = math.max(76, math.min(160, (btn.label:GetStringWidth() or 72) + 22))
    btn:SetWidth(w)
    btn:SetScript("OnClick", fn)
    btn:SetActive(isGold == true)
    btn:Show()
end

function Drill.Attach(parentFrame, opts)
    opts = opts or {}
    onVisibilityChange = opts.onVisibilityChange
    getSelectedCharKey = opts.getCharKey
    setSelectedCharKey = opts.setCharKey

    local C = GetC()
    local f = CreateFrame("Frame", nil, parentFrame)
    f:SetAllPoints(parentFrame)
    f:Hide()

    -- Top Breadcrumb Bar (h = 34)
    local bar = C.CreateCard(f, CONTENT_W, 34, C.COLORS.borderGold)
    bar:SetPoint("TOPLEFT", 0, 0)

    local backBtn = C.CreatePillButton(bar, L["< 返回"], 64, 24, function()
        Drill.Pop()
    end)
    backBtn:SetPoint("LEFT", 8, 0)
    f.backBtn = backBtn

    f.crumbBtns = {}
    f.crumbSeps = {}
    for i = 1, 4 do
        local cb = CreateFrame("Button", nil, bar)
        cb:SetHeight(24)
        cb.txt = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cb.txt:SetPoint("LEFT", 0, 0)
        cb.txt:SetJustifyH("LEFT")
        cb:Hide()
        f.crumbBtns[i] = cb

        local sep = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sep:SetText(" > ")
        sep:SetTextColor(0.56, 0.50, 0.42)
        sep:Hide()
        f.crumbSeps[i] = sep
    end

    local rightBtn = C.CreatePillButton(bar, "", 96, 24, function() end)
    rightBtn:SetPoint("RIGHT", -8, 0)
    rightBtn:Hide()
    f.rightBtn = rightBtn

    local body = CreateFrame("Frame", nil, f)
    body:SetPoint("TOPLEFT", 0, -40)
    body:SetSize(CONTENT_W, BODY_H)
    f.body = body

    hostFrame = f
    return f
end

function Drill.IsActive()
    return hostFrame ~= nil and #stack > 0
end

local function RenderBreadcrumbs()
    if not hostFrame then return end
    for i = 1, 4 do
        hostFrame.crumbBtns[i]:Hide()
        hostFrame.crumbSeps[i]:Hide()
    end
    local x = 80
    local maxCrumbs = math.min(4, #stack)
    local startIdx = math.max(1, #stack - maxCrumbs + 1)
    for slot = 1, maxCrumbs do
        local idx = startIdx + slot - 1
        local entry = stack[idx]
        local isLast = (idx == #stack)
        if slot > 1 then
            local sep = hostFrame.crumbSeps[slot]
            sep:ClearAllPoints()
            sep:SetPoint("LEFT", hostFrame.backBtn:GetParent(), "LEFT", x, 0)
            sep:Show()
            x = x + 18
        end
        local cb = hostFrame.crumbBtns[slot]
        cb.txt:SetText(entry.label or entry.route)
        if isLast then
            cb.txt:SetTextColor(0.98, 0.86, 0.50)
        else
            cb.txt:SetTextColor(0.68, 0.64, 0.56)
        end
        local w = math.min(180, math.max(36, (cb.txt:GetStringWidth() or 60) + 4))
        cb:SetSize(w, 24)
        cb:ClearAllPoints()
        cb:SetPoint("LEFT", hostFrame.backBtn:GetParent(), "LEFT", x, 0)
        local jumpTo = idx
        cb:SetScript("OnClick", function()
            if jumpTo < #stack then
                while #stack > jumpTo do
                    table.remove(stack)
                end
                Drill.Refresh()
            end
        end)
        cb:Show()
        x = x + w + 2
    end
end

function Drill.Refresh()
    if not hostFrame then return end
    if #stack == 0 then
        hostFrame:Hide()
        if activeView then activeView:Hide(); activeView = nil end
        if onVisibilityChange then onVisibilityChange(false) end
        return
    end
    local top = stack[#stack]
    local view = builtViews[top.route]
    if not view then
        local builder = registry[top.route]
        if not builder then
            table.remove(stack)
            Drill.Refresh()
            return
        end
        view = builder(hostFrame.body, Drill.Helpers)
        builtViews[top.route] = view
    end

    if activeView and activeView ~= view then
        activeView:Hide()
    end
    activeView = view
    Drill.SetRightAction(nil, nil)
    RenderBreadcrumbs()
    hostFrame:Show()
    view:Show()
    if onVisibilityChange then onVisibilityChange(true) end
    if view.Refresh then
        view:Refresh(top.params or {})
    end
end

function Drill.Push(routeKey, params, label)
    if not hostFrame or not registry[routeKey] then return false end
    -- Prevent duplicate consecutive identical route push
    local top = stack[#stack]
    if top and top.route == routeKey and top.label == label then
        top.params = params or {}
        Drill.Refresh()
        return true
    end
    -- Seed root breadcrumb label from active tab when starting from Level 1
    if #stack == 0 and params and params.rootLabel then
        -- Keep stack clean: root click returns cleanly via Pop()
    end
    table.insert(stack, { route = routeKey, params = params or {}, label = label or routeKey })
    Drill.Refresh()
    return true
end

function Drill.Pop()
    if #stack > 0 then
        table.remove(stack)
    end
    Drill.Refresh()
end

function Drill.HandleEscape()
    if Drill.IsActive() then
        Drill.Pop()
        return true
    end
    return false
end

function Drill.Clear(silent)
    local wasActive = (#stack > 0) or (hostFrame and hostFrame:IsShown()) or (activeView ~= nil)
    stack = {}
    if hostFrame then
        hostFrame:Hide()
    end
    if activeView then
        activeView:Hide()
        activeView = nil
    end
    if not silent and wasActive and onVisibilityChange then
        onVisibilityChange(false)
    end
end

-- ============================================================================
-- VIEW A: 坐骑图鉴分析页 (Mounts Source & Type Breakdown + Filter + Summon)
-- ============================================================================
Drill.RegisterView("mounts", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local filterMode = "all" -- "all" | "collected" | "uncollected" | "drop_missing" | "favorite"
    local sourceKeyFilter = nil

    -- Left Column (w = 240): Source & Move-Type Breakdown
    local leftCard = C.CreateCard(v, 240, H.BODY_H)
    leftCard:SetPoint("TOPLEFT", 0, 0)
    _, v.srcHint = H.AddSectionHeader(leftCard, L["获取来源拆解"], "", C.COLORS.textGold)
    v.srcScroll = C.CreateScrollArea(leftCard, 220, 260)
    v.srcScroll:SetPoint("TOPLEFT", 10, -34)
    v.srcPool = {}

    local div = leftCard:CreateTexture(nil, "ARTWORK")
    div:SetPoint("TOPLEFT", 12, -302)
    div:SetSize(216, 1)
    div:SetColorTexture(0.32, 0.26, 0.18, 0.70)

    local mvHdr = leftCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    mvHdr:SetPoint("TOPLEFT", 12, -312)
    mvHdr:SetText(L["按移动形态分布"])
    mvHdr:SetTextColor(0.56, 0.90, 0.84)
    v.mvBars = {}
    for i = 1, 3 do
        local bar = C.CreateHorizontalBarRow(leftCard, 214, false)
        bar:SetPoint("TOPLEFT", 12, -334 - (i - 1) * 34)
        v.mvBars[i] = bar
    end

    -- Right Column (w = 434): Filter Pills + Interactive Mount List
    local rightCard = C.CreateCard(v, 434, H.BODY_H, C.COLORS.borderGold)
    rightCard:SetPoint("TOPLEFT", 248, 0)
    v.listTitle, v.listHint = H.AddSectionHeader(rightCard, L["坐骑图鉴清单"], "", C.COLORS.textGold)

    local fDefs = {
        { key = "all",          label = L["全部"],     w = 48 },
        { key = "collected",    label = L["已收集"],   w = 58 },
        { key = "uncollected",  label = L["未收集"],   w = 58 },
        { key = "drop_missing", label = L["掉落未得"], w = 68 },
        { key = "favorite",     label = L["偏好"],     w = 48 },
    }
    v.fBtns = {}
    local fx = 10
    for _, fd in ipairs(fDefs) do
        local b = C.CreatePillButton(rightCard, fd.label, fd.w, 22, function()
            filterMode = fd.key
            sourceKeyFilter = nil
            v.listScroll:ResetScroll()
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", fx, -34)
        v.fBtns[fd.key] = b
        fx = fx + fd.w + 4
    end

    v.listScroll = C.CreateScrollArea(rightCard, 414, 382)
    v.listScroll:SetPoint("TOPLEFT", 10, -62)
    v.listPool = {}

    function v:Refresh(params)
        if params and params.filter then filterMode = params.filter end
        local data = AC.DeepData and AC.DeepData.GetMountsDeep(false) or { available = false, items = {}, bySource = {}, byMoveType = {} }
        Drill.SetRightAction(L["重新扫描"], function()
            if AC.DeepData then AC.DeepData.GetMountsDeep(true) end
            v:Refresh()
        end)

        for k, b in pairs(self.fBtns) do b:SetActive(k == filterMode and not sourceKeyFilter) end
        self.srcHint:SetText(string.format("%d / %d", data.collected or 0, data.total or 0))

        H.ClearPool(self.srcPool)
        local sy = 0
        for idx, sr in ipairs(data.bySource or {}) do
            local bar = self.srcPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.srcScroll.content, 206, false)
                self.srcPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -sy)
            local active = (sourceKeyFilter == sr.key)
            bar:SetRow(L[sr.key] or sr.key, string.format("%d/%d", sr.collected, sr.total),
                sr.total > 0 and (sr.collected / sr.total) or 0, active and "teal" or "gold", nil,
                L[sr.key] or sr.key, { string.format(L["已收集 %d / %d (%d%%)"], sr.collected, sr.total, sr.pct or 0) })
            local targetKey = sr.key
            bar:SetScript("OnClick", function()
                sourceKeyFilter = (sourceKeyFilter == targetKey) and nil or targetKey
                v.listScroll:ResetScroll()
                v:Refresh()
            end)
            bar:Show()
            sy = sy + 32
        end
        self.srcScroll:SetContentHeight(math.max(10, sy))

        for i = 1, 3 do
            local mv = data.byMoveType and data.byMoveType[i]
            local bar = self.mvBars[i]
            if mv then
                bar:SetRow(L[mv.key] or mv.key, string.format("%d/%d", mv.collected, mv.total),
                    mv.total > 0 and (mv.collected / mv.total) or 0, "teal")
                bar:Show()
            else
                bar:Hide()
            end
        end

        local filtered = {}
        for _, m in ipairs(data.items or {}) do
            local ok = true
            if sourceKeyFilter then
                ok = (m.sourceKey == sourceKeyFilter)
            elseif filterMode == "collected" then
                ok = m.isCollected
            elseif filterMode == "uncollected" then
                ok = not m.isCollected
            elseif filterMode == "drop_missing" then
                ok = (not m.isCollected) and (m.sourceType == 1)
            elseif filterMode == "favorite" then
                ok = m.isFavorite
            end
            if ok then filtered[#filtered + 1] = m end
        end

        self.listTitle:SetText(sourceKeyFilter and (L["坐骑 · "] .. (L[sourceKeyFilter] or sourceKeyFilter)) or L["坐骑图鉴清单"])
        self.listHint:SetText(string.format(L["显示 %d 匹 · 点击已收集可召唤"], #filtered))

        H.ClearPool(self.listPool)
        local ly = 0
        for idx = 1, math.min(180, #filtered) do
            local m = filtered[idx]
            local row = self.listPool[idx]
            if not row then
                row = CreateFrame("Button", nil, self.listScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(396, 40)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(28, 28)
                row.icon:SetPoint("LEFT", 6, 0)
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.name:SetPoint("TOPLEFT", 42, -6)
                row.name:SetWidth(250)
                row.name:SetJustifyH("LEFT")
                row.name:SetWordWrap(false)
                row.src = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.src:SetPoint("BOTTOMLEFT", 42, 6)
                row.src:SetWidth(260)
                row.src:SetJustifyH("LEFT")
                row.src:SetWordWrap(false)
                row.src:SetTextColor(0.58, 0.54, 0.46)
                row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.tag:SetPoint("RIGHT", -8, 0)
                self.listPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ly)
            if m.isCollected then
                C.ApplyBox(row, { 0.11, 0.10, 0.08, 0.94 }, { 0.56, 0.44, 0.22, 0.80 }, 1)
                row.name:SetTextColor(0.96, 0.88, 0.58)
                row.tag:SetText(L["★ 点击召唤"])
                row.tag:SetTextColor(0.46, 0.92, 0.64)
            else
                C.ApplyBox(row, { 0.08, 0.075, 0.068, 0.88 }, { 0.24, 0.20, 0.15, 0.65 }, 1)
                row.name:SetTextColor(0.68, 0.64, 0.58)
                row.tag:SetText(L["未收集"])
                row.tag:SetTextColor(0.54, 0.50, 0.44)
            end
            row.icon:SetTexture(m.icon)
            row.name:SetText((m.isFavorite and "★ " or "") .. m.name)
            row.src:SetText(m.sourceText ~= "" and m.sourceText or (L[m.sourceKey] or m.sourceKey))

            local snap = m
            local mNav = (not snap.isCollected and AC.Guide and AC.Guide.FindWaypointFromText)
                and AC.Guide.FindWaypointFromText(snap.sourceText, AC.db and AC.db.meta and AC.db.meta.faction) or nil
            if not snap.isCollected and mNav then
                row.tag:SetText(L["右键导航"])
                row.tag:SetTextColor(0.46, 0.92, 0.86)
            end
            if type(row.RegisterForClicks) == "function" then
                row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            end
            row:SetScript("OnEnter", function(s)
                if not GameTooltip then return end
                GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                GameTooltip:AddLine(snap.name, 0.98, 0.86, 0.48)
                GameTooltip:AddLine((L[snap.sourceKey] or snap.sourceKey) .. " · " .. (L[snap.moveKey] or snap.moveKey), 0.50, 0.88, 0.82)
                if snap.sourceText ~= "" then
                    GameTooltip:AddLine(snap.sourceText, 0.90, 0.86, 0.78, true)
                end
                if snap.description ~= "" then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine(snap.description, 0.72, 0.68, 0.60, true)
                end
                if snap.isCollected then
                    GameTooltip:AddLine(L["左键：非战斗下一键召唤坐骑"], 0.46, 0.92, 0.64)
                elseif mNav then
                    GameTooltip:AddLine(string.format(L["右键：一键 3D 导航至「%s」"], mNav.title or ""), 0.46, 0.92, 0.86)
                end
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            row:SetScript("OnClick", function(_, btn)
                if btn == "RightButton" and mNav and AC.Navigator then
                    AC.Navigator.SetWaypoint(mNav.mapId, mNav.x, mNav.y, mNav.title or snap.name, { zoneKey = mNav.zone })
                elseif snap.isCollected and AC.DeepData then
                    AC.DeepData.SummonMount(snap.mountID)
                end
            end)
            row:Show()
            ly = ly + 44
        end
        self.listScroll:SetContentHeight(math.max(10, ly))
    end
    return v
end)

-- ============================================================================
-- VIEW B: 衣柜分类深挖页 (Collected + Missing + Source Filter + DressUp)
-- ============================================================================
Drill.RegisterView("wardrobe_cat", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local activeCatId = nil
    local mode = "all" -- "all" | "collected" | "missing"
    local srcFilter = nil

    local leftCard = C.CreateCard(v, 224, H.BODY_H)
    leftCard:SetPoint("TOPLEFT", 0, 0)
    _, v.srcHint = H.AddSectionHeader(leftCard, L["按出处筛选"], "", C.COLORS.textGold)
    v.srcScroll = C.CreateScrollArea(leftCard, 204, 404)
    v.srcScroll:SetPoint("TOPLEFT", 10, -34)
    v.srcPool = {}

    local rightCard = C.CreateCard(v, 450, H.BODY_H, C.COLORS.borderGold)
    rightCard:SetPoint("TOPLEFT", 232, 0)
    v.title, v.hint = H.AddSectionHeader(rightCard, L["衣柜外观明细"], "", C.COLORS.textGold)

    local mDefs = {
        { key = "all",       label = L["全部"],   w = 54 },
        { key = "collected", label = L["已收集"], w = 64 },
        { key = "missing",   label = L["未收集"], w = 64 },
    }
    v.mBtns = {}
    local mx = 10
    for _, md in ipairs(mDefs) do
        local b = C.CreatePillButton(rightCard, md.label, md.w, 22, function()
            mode = md.key
            v.itemScroll:ResetScroll()
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", mx, -34)
        v.mBtns[md.key] = b
        mx = mx + md.w + 6
    end

    v.itemScroll = C.CreateScrollArea(rightCard, 430, 382)
    v.itemScroll:SetPoint("TOPLEFT", 10, -62)
    v.itemPool = {}

    function v:Refresh(params)
        if params and params.catId then
            if params.catId ~= activeCatId then
                activeCatId = params.catId
                srcFilter = nil
            end
            if params.mode then mode = params.mode end
        end
        local data = (AC.DeepData and activeCatId) and AC.DeepData.GetWardrobeCategoryDeep(activeCatId, false) or nil
        if not data then return end

        Drill.SetRightAction(L["经典套装雷达"], function()
            Drill.Push("transmog_sets", {}, L["经典套装雷达"])
        end)

        for k, b in pairs(self.mBtns) do b:SetActive(k == mode) end
        self.srcHint:SetText(string.format("%d/%d (%d%%)", data.collected, data.total, data.pct))

        H.ClearPool(self.srcPool)
        local sy = 0
        for idx, sr in ipairs(data.bySource or {}) do
            local bar = self.srcPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.srcScroll.content, 190, false)
                self.srcPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -sy)
            local act = (srcFilter == sr.key)
            bar:SetRow(L[sr.key] or sr.key, string.format("%d/%d", sr.collected, sr.total),
                sr.total > 0 and (sr.collected / sr.total) or 0, act and "teal" or "gold")
            local tk = sr.key
            bar:SetScript("OnClick", function()
                srcFilter = (srcFilter == tk) and nil or tk
                v.itemScroll:ResetScroll()
                v:Refresh()
            end)
            bar:Show()
            sy = sy + 32
        end
        self.srcScroll:SetContentHeight(math.max(10, sy))

        local filtered = {}
        for _, it in ipairs(data.items or {}) do
            local okM = (mode == "all") or (mode == "collected" and it.isCollected) or (mode == "missing" and not it.isCollected)
            local okS = (not srcFilter) or (it.sourceKey == srcFilter)
            if okM and okS then filtered[#filtered + 1] = it end
        end
        self.title:SetText((data.catName ~= "" and data.catName or L["衣柜外观"]) .. (srcFilter and (" · " .. (L[srcFilter] or srcFilter)) or ""))
        self.hint:SetText(string.format(L["显示 %d 件 · 点击试穿 / Shift发链接"], #filtered))

        H.ClearPool(self.itemPool)
        local iy = 0
        for idx = 1, math.min(200, #filtered) do
            local it = filtered[idx]
            local row = self.itemPool[idx]
            if not row then
                row = CreateFrame("Button", nil, self.itemScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(412, 34)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(24, 24)
                row.icon:SetPoint("LEFT", 5, 0)
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.name:SetPoint("LEFT", 36, 0)
                row.name:SetWidth(250)
                row.name:SetJustifyH("LEFT")
                row.name:SetWordWrap(false)
                row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.tag:SetPoint("RIGHT", -8, 0)
                self.itemPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -iy)
            if it.isCollected then
                C.ApplyBox(row, { 0.11, 0.10, 0.082, 0.92 }, { 0.48, 0.38, 0.20, 0.72 }, 1)
                row.tag:SetText(L["★ 已收集 · 试穿"])
                row.tag:SetTextColor(0.46, 0.92, 0.64)
            else
                C.ApplyBox(row, { 0.08, 0.075, 0.068, 0.88 }, { 0.24, 0.20, 0.15, 0.62 }, 1)
                row.tag:SetText((L[it.sourceKey] or it.sourceKey) .. " · " .. L["试穿"])
                row.tag:SetTextColor(0.76, 0.70, 0.56)
            end
            row.icon:SetTexture(it.icon)
            local qr, qg, qb = AC.Armory and AC.Armory.GetQualityColor(it.quality) or 0.94, 0.90, 0.80
            row.name:SetText(it.name)
            row.name:SetTextColor(qr, qg, qb)

            local snap = it
            local srcInfo = (not snap.isCollected and AC.Guide and AC.Guide.ResolveItemSource)
                and AC.Guide.ResolveItemSource(snap.sourceId, snap.itemId, snap.sourceType) or nil
            if not snap.isCollected and srcInfo and srcInfo.text and srcInfo.text ~= "" then
                row.tag:SetText(srcInfo.nav and (L["掉落·右键导航"]) or srcInfo.text)
                row.tag:SetTextColor(srcInfo.nav and 0.46 or 0.78, srcInfo.nav and 0.92 or 0.72, srcInfo.nav and 0.86 or 0.58)
            end
            if type(row.RegisterForClicks) == "function" then
                row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            end
            row:SetScript("OnEnter", function(s)
                if not GameTooltip then return end
                GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                if snap.link and snap.link ~= "" then
                    pcall(GameTooltip.SetHyperlink, GameTooltip, snap.link)
                elseif snap.itemId and snap.itemId > 0 then
                    pcall(GameTooltip.SetItemByID, GameTooltip, snap.itemId)
                else
                    GameTooltip:AddLine(snap.name, qr, qg, qb)
                end
                local resolved = srcInfo or (AC.Guide and AC.Guide.ResolveItemSource and AC.Guide.ResolveItemSource(snap.sourceId, snap.itemId, snap.sourceType))
                if resolved and resolved.text and resolved.text ~= "" then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine(L["获取出处："] .. resolved.text, 0.98, 0.86, 0.48, true)
                    if resolved.bossKills ~= nil then
                        GameTooltip:AddLine(string.format(L["首领墙战绩：已击败 ×%d"], resolved.bossKills), 0.50, 0.90, 0.84)
                    end
                    if resolved.nav then
                        GameTooltip:AddLine(string.format(L["右键：一键 3D 导航至「%s」"], resolved.nav.title or ""), 0.46, 0.92, 0.64)
                    end
                end
                GameTooltip:AddLine(L["左键：在暴雪试衣间预览 | Shift+左键：发聊天链接"], 0.48, 0.90, 0.84)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            row:SetScript("OnClick", function(_, btn)
                if btn == "RightButton" then
                    local resolved = srcInfo or (AC.Guide and AC.Guide.ResolveItemSource and AC.Guide.ResolveItemSource(snap.sourceId, snap.itemId, snap.sourceType))
                    if resolved and resolved.nav and AC.Navigator then
                        AC.Navigator.SetWaypoint(resolved.nav.mapId, resolved.nav.x, resolved.nav.y, resolved.nav.title or snap.name, { zoneKey = resolved.nav.zone })
                        return
                    end
                end
                if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() and snap.link ~= "" then
                    AC.DeepData.TryInsertChatLink(snap.link)
                elseif AC.DeepData then
                    AC.DeepData.TryDressUp(snap.link, snap.sourceId)
                end
            end)
            row:Show()
            iy = iy + 38
        end
        self.itemScroll:SetContentHeight(math.max(10, iy))
    end
    return v
end)

-- ============================================================================
-- VIEW C: 经典套装雷达 (Missing 1-2 Pieces First + 3rd-Level Piece Preview)
-- ============================================================================
Drill.RegisterView("transmog_sets", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local selectedSetId = nil
    local leftCard = C.CreateCard(v, 336, H.BODY_H)
    leftCard:SetPoint("TOPLEFT", 0, 0)
    _, v.leftHint = H.AddSectionHeader(leftCard, L["差 1–2 件集齐套装雷达"], "", C.COLORS.textGold)
    v.setScroll = C.CreateScrollArea(leftCard, 316, 404)
    v.setScroll:SetPoint("TOPLEFT", 10, -34)
    v.setPool = {}

    local rightCard = C.CreateCard(v, 338, H.BODY_H, C.COLORS.borderGold)
    rightCard:SetPoint("TOPLEFT", 344, 0)
    v.detTitle, v.detHint = H.AddSectionHeader(rightCard, L["套装部位明细"], "", C.COLORS.textGold)
    v.pieceScroll = C.CreateScrollArea(rightCard, 318, 404)
    v.pieceScroll:SetPoint("TOPLEFT", 10, -34)
    v.piecePool = {}

    function v:Refresh()
        local data = AC.DeepData and AC.DeepData.GetTransmogSetsRadar(false) or { available = false, sets = {} }
        if not data.available or #data.sets == 0 then
            self.leftHint:SetText(L["客户端未开放套装接口"])
            H.ClearPool(self.setPool)
            H.ClearPool(self.piecePool)
            local empty = self.setPool[1]
            if not empty then
                empty = CreateFrame("Frame", nil, self.setScroll.content)
                empty:SetSize(300, 80)
                empty.txt = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                empty.txt:SetPoint("TOPLEFT", 6, -6)
                empty.txt:SetWidth(292)
                empty.txt:SetJustifyH("LEFT")
                empty.txt:SetTextColor(0.68, 0.64, 0.56)
                self.setPool[1] = empty
            end
            empty.txt:SetText(L["当前客户端版本未开放 C_TransmogSets 套装集合接口；你仍可在「百兵图鉴」按部位浏览全部已收集与未收集外观并一键试穿。"])
            empty:Show()
            self.setScroll:SetContentHeight(84)
            return
        end

        Drill.SetRightAction(L["★ 阶段神兵指引"], function()
            Drill.Push("adventure_guide", { tab = "gear" }, L["冒险指引中心"])
        end, true)

        self.leftHint:SetText(string.format(L["近集齐 %d · 已集齐 %d/%d"], data.nearComplete, data.completed, data.total))
        local chosen = nil
        H.ClearPool(self.setPool)
        local sy = 0
        for idx, st in ipairs(data.sets) do
            if st.setID == selectedSetId then chosen = st end
            local bar = self.setPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.setScroll.content, 302, true)
                self.setPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -sy)
            local acc = (st.missing == 0) and "gold" or ((st.missing <= 2 and st.collected > 0) and "teal" or "blue")
            local sub = (st.missing == 0) and L["★ 全套集齐"]
                or ((st.missing <= 2 and st.collected > 0) and string.format(L["★ 仅差 %d 件集齐！"], st.missing) or (st.label ~= "" and st.label or string.format(L["尚缺 %d 件"], st.missing)))
            bar:SetRow(st.name, string.format("%d/%d", st.collected, st.total), st.collected / math.max(1, st.total), acc, sub)
            local sid = st.setID
            bar:SetScript("OnClick", function()
                selectedSetId = sid
                v:Refresh()
            end)
            bar:Show()
            sy = sy + 46
        end
        self.setScroll:SetContentHeight(math.max(10, sy))

        chosen = chosen or data.sets[1]
        if chosen then
            selectedSetId = chosen.setID
            self.detTitle:SetText(chosen.name)
            self.detHint:SetText(string.format("%d / %d", chosen.collected, chosen.total))
            H.ClearPool(self.piecePool)
            local py = 0
            for idx, pc in ipairs(chosen.pieces or {}) do
                local row = self.piecePool[idx]
                if not row then
                    row = CreateFrame("Button", nil, self.pieceScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row:SetSize(304, 34)
                    row.icon = row:CreateTexture(nil, "ARTWORK")
                    row.icon:SetSize(24, 24)
                    row.icon:SetPoint("LEFT", 5, 0)
                    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.name:SetPoint("LEFT", 36, 0)
                    row.name:SetWidth(200)
                    row.name:SetJustifyH("LEFT")
                    row.name:SetWordWrap(false)
                    row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.tag:SetPoint("RIGHT", -8, 0)
                    self.piecePool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -py)
                if pc.collected then
                    C.ApplyBox(row, { 0.10, 0.12, 0.09, 0.92 }, { 0.34, 0.66, 0.44, 0.75 }, 1)
                    row.tag:SetText(L["★ 已收录"])
                    row.tag:SetTextColor(0.46, 0.92, 0.64)
                else
                    C.ApplyBox(row, { 0.12, 0.085, 0.075, 0.92 }, { 0.72, 0.32, 0.24, 0.80 }, 1)
                    row.tag:SetText(L["○ 缺件·试穿"])
                    row.tag:SetTextColor(0.98, 0.56, 0.42)
                end
                row.icon:SetTexture(pc.icon)
                row.name:SetText(pc.name)
                local snap = pc
                local pcSrc = (not snap.collected and AC.Guide and AC.Guide.ResolveItemSource)
                    and AC.Guide.ResolveItemSource(snap.sourceId, snap.itemId, 0) or nil
                if not snap.collected and pcSrc and pcSrc.nav then
                    row.tag:SetText(L["○ 缺件·右键导航"])
                    row.tag:SetTextColor(0.46, 0.92, 0.86)
                end
                if type(row.RegisterForClicks) == "function" then
                    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                end
                row:SetScript("OnEnter", function(s)
                    if not GameTooltip then return end
                    GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                    if snap.link and snap.link ~= "" then
                        pcall(GameTooltip.SetHyperlink, GameTooltip, snap.link)
                    elseif snap.itemId and snap.itemId > 0 then
                        pcall(GameTooltip.SetItemByID, GameTooltip, snap.itemId)
                    else
                        GameTooltip:AddLine(snap.name, 0.98, 0.86, 0.48)
                    end
                    if pcSrc and pcSrc.text and pcSrc.text ~= "" then
                        GameTooltip:AddLine(" ")
                        GameTooltip:AddLine(L["获取出处："] .. pcSrc.text, 0.98, 0.86, 0.48, true)
                        if pcSrc.nav then
                            GameTooltip:AddLine(string.format(L["右键：一键 3D 导航至「%s」"], pcSrc.nav.title or ""), 0.46, 0.92, 0.64)
                        end
                    end
                    GameTooltip:AddLine(L["左键：在暴雪试衣间预览"], 0.48, 0.90, 0.84)
                    GameTooltip:Show()
                end)
                row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
                row:SetScript("OnClick", function(_, btn)
                    if btn == "RightButton" and pcSrc and pcSrc.nav and AC.Navigator then
                        AC.Navigator.SetWaypoint(pcSrc.nav.mapId, pcSrc.nav.x, pcSrc.nav.y, pcSrc.nav.title or snap.name, { zoneKey = pcSrc.nav.zone })
                    elseif AC.DeepData then
                        AC.DeepData.TryDressUp(snap.link, snap.sourceId)
                    end
                end)
                row:Show()
                py = py + 38
            end
            self.pieceScroll:SetContentHeight(math.max(10, py))
        end
    end
    return v
end)

-- ============================================================================
-- VIEW D: 小宠物生态分析页 (10 Families + Filter + One-Click Summon)
-- ============================================================================
Drill.RegisterView("pets", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local filterMode = "all" -- "all" | "owned" | "missing" | "tradeable"
    local famFilter = nil

    local leftCard = C.CreateCard(v, 224, H.BODY_H)
    leftCard:SetPoint("TOPLEFT", 0, 0)
    _, v.famHint = H.AddSectionHeader(leftCard, L["10 大宠物家族"], "", C.COLORS.textTeal)
    v.famScroll = C.CreateScrollArea(leftCard, 204, 404)
    v.famScroll:SetPoint("TOPLEFT", 10, -34)
    v.famPool = {}

    local rightCard = C.CreateCard(v, 450, H.BODY_H, C.COLORS.borderGold)
    rightCard:SetPoint("TOPLEFT", 232, 0)
    v.title, v.hint = H.AddSectionHeader(rightCard, L["小宠物收藏清单"], "", C.COLORS.textGold)

    local fDefs = {
        { key = "all",       label = L["全部"],   w = 50 },
        { key = "owned",     label = L["已拥有"], w = 60 },
        { key = "missing",   label = L["未拥有"], w = 60 },
        { key = "tradeable", label = L["可装笼"], w = 60 },
    }
    v.fBtns = {}
    local fx = 10
    for _, fd in ipairs(fDefs) do
        local b = C.CreatePillButton(rightCard, fd.label, fd.w, 22, function()
            filterMode = fd.key
            famFilter = nil
            v.listScroll:ResetScroll()
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", fx, -34)
        v.fBtns[fd.key] = b
        fx = fx + fd.w + 5
    end

    v.listScroll = C.CreateScrollArea(rightCard, 430, 382)
    v.listScroll:SetPoint("TOPLEFT", 10, -62)
    v.listPool = {}

    function v:Refresh()
        local data = AC.DeepData and AC.DeepData.GetPetsDeep(false) or { available = false, items = {}, byFamily = {} }
        for k, b in pairs(self.fBtns) do b:SetActive(k == filterMode and not famFilter) end
        self.famHint:SetText(string.format("%d / %d", data.owned or 0, data.total or 0))

        H.ClearPool(self.famPool)
        local fy = 0
        for idx, fr in ipairs(data.byFamily or {}) do
            local bar = self.famPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.famScroll.content, 190, false)
                self.famPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -fy)
            local act = (famFilter == fr.key)
            bar:SetRow(L[fr.key] or fr.key, string.format("%d/%d", fr.owned, fr.total),
                fr.total > 0 and (fr.owned / fr.total) or 0, act and "gold" or "teal")
            local fk = fr.key
            bar:SetScript("OnClick", function()
                famFilter = (famFilter == fk) and nil or fk
                v.listScroll:ResetScroll()
                v:Refresh()
            end)
            bar:Show()
            fy = fy + 32
        end
        self.famScroll:SetContentHeight(math.max(10, fy))

        local list = {}
        for _, p in ipairs(data.items or {}) do
            local ok = true
            if famFilter then ok = (p.familyKey == famFilter)
            elseif filterMode == "owned" then ok = p.isOwned
            elseif filterMode == "missing" then ok = not p.isOwned
            elseif filterMode == "tradeable" then ok = p.isOwned and p.isTradeable
            end
            if ok then list[#list + 1] = p end
        end
        self.title:SetText(famFilter and (L["小宠物 · "] .. (L[famFilter] or famFilter)) or L["小宠物收藏清单"])
        self.hint:SetText(string.format(L["显示 %d 只 · 点击已拥有可召唤"], #list))

        H.ClearPool(self.listPool)
        local ly = 0
        for idx = 1, math.min(180, #list) do
            local p = list[idx]
            local row = self.listPool[idx]
            if not row then
                row = CreateFrame("Button", nil, self.listScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(412, 38)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(26, 26)
                row.icon:SetPoint("LEFT", 6, 0)
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.name:SetPoint("TOPLEFT", 40, -5)
                row.name:SetWidth(250)
                row.name:SetJustifyH("LEFT")
                row.name:SetWordWrap(false)
                row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.sub:SetPoint("BOTTOMLEFT", 40, 5)
                row.sub:SetWidth(260)
                row.sub:SetJustifyH("LEFT")
                row.sub:SetWordWrap(false)
                row.sub:SetTextColor(0.58, 0.54, 0.46)
                row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.tag:SetPoint("RIGHT", -8, 0)
                self.listPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ly)
            if p.isOwned then
                C.ApplyBox(row, { 0.095, 0.115, 0.11, 0.92 }, { 0.30, 0.62, 0.56, 0.80 }, 1)
                row.name:SetTextColor(0.56, 0.92, 0.86)
                row.tag:SetText(L["★ 点击召唤"])
                row.tag:SetTextColor(0.46, 0.92, 0.64)
            else
                C.ApplyBox(row, { 0.08, 0.075, 0.068, 0.88 }, { 0.24, 0.20, 0.15, 0.65 }, 1)
                row.name:SetTextColor(0.68, 0.64, 0.58)
                row.tag:SetText(L["未拥有"])
                row.tag:SetTextColor(0.54, 0.50, 0.44)
            end
            row.icon:SetTexture(p.icon)
            row.name:SetText(p.name)
            row.sub:SetText((L[p.familyKey] or p.familyKey) .. (p.sourceText ~= "" and (" · " .. p.sourceText) or ""))
            local snap = p
            row:SetScript("OnClick", function()
                if snap.isOwned and AC.DeepData then AC.DeepData.SummonPet(snap.petID) end
            end)
            row:Show()
            ly = ly + 42
        end
        self.listScroll:SetContentHeight(math.max(10, ly))
    end
    return v
end)

-- ============================================================================
-- VIEW E: 玩具箱检索页 (Owned / Missing + Native Tooltip + Shift-Link)
-- ============================================================================
Drill.RegisterView("toys", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local mode = "all"
    local card = C.CreateCard(v, CONTENT_W, H.BODY_H, C.COLORS.borderGold)
    card:SetPoint("TOPLEFT", 0, 0)
    _, v.hint = H.AddSectionHeader(card, L["玩具箱收藏图鉴"], "", C.COLORS.textBlue)

    local fDefs = {
        { key = "all",     label = L["全部"],   w = 54 },
        { key = "owned",   label = L["已收集"], w = 64 },
        { key = "missing", label = L["未收集"], w = 64 },
    }
    v.fBtns = {}
    local fx = 12
    for _, fd in ipairs(fDefs) do
        local b = C.CreatePillButton(card, fd.label, fd.w, 22, function()
            mode = fd.key
            v.scroll:ResetScroll()
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", fx, -34)
        v.fBtns[fd.key] = b
        fx = fx + fd.w + 6
    end

    v.scroll = C.CreateScrollArea(card, CONTENT_W - 20, 382)
    v.scroll:SetPoint("TOPLEFT", 10, -62)
    v.pool = {}

    function v:Refresh()
        local data = AC.DeepData and AC.DeepData.GetToysDeep(false) or { items = {}, owned = 0, total = 0 }
        for k, b in pairs(self.fBtns) do b:SetActive(k == mode) end
        local list = {}
        for _, t in ipairs(data.items or {}) do
            if mode == "all" or (mode == "owned" and t.isOwned) or (mode == "missing" and not t.isOwned) then
                list[#list + 1] = t
            end
        end
        self.hint:SetText(string.format(L["已收集 %d / %d · 悬停看效果 / Shift发链接"], data.owned or 0, data.total or 0))
        H.ClearPool(self.pool)
        local colW, rowH = 324, 38
        for idx = 1, math.min(200, #list) do
            local t = list[idx]
            local row = self.pool[idx]
            if not row then
                row = CreateFrame("Button", nil, self.scroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(316, 34)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(24, 24)
                row.icon:SetPoint("LEFT", 5, 0)
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.name:SetPoint("LEFT", 35, 0)
                row.name:SetWidth(215)
                row.name:SetJustifyH("LEFT")
                row.name:SetWordWrap(false)
                row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.tag:SetPoint("RIGHT", -8, 0)
                self.pool[idx] = row
            end
            local col = (idx - 1) % 2
            local r = math.floor((idx - 1) / 2)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", col * colW, -r * rowH)
            if t.isOwned then
                C.ApplyBox(row, { 0.095, 0.105, 0.13, 0.92 }, { 0.34, 0.56, 0.84, 0.82 }, 1)
                row.name:SetTextColor(0.76, 0.88, 1.0)
                row.tag:SetText(L["★ 已拥有"])
                row.tag:SetTextColor(0.46, 0.92, 0.64)
            else
                C.ApplyBox(row, { 0.08, 0.075, 0.068, 0.88 }, { 0.24, 0.20, 0.15, 0.62 }, 1)
                row.name:SetTextColor(0.62, 0.58, 0.52)
                row.tag:SetText(L["未收集"])
                row.tag:SetTextColor(0.50, 0.46, 0.40)
            end
            row.icon:SetTexture(t.icon)
            row.name:SetText(t.name)
            local snap = t
            row:SetScript("OnEnter", function(s)
                if not GameTooltip then return end
                GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                if GameTooltip.SetToyByItemID then
                    pcall(GameTooltip.SetToyByItemID, GameTooltip, snap.itemId)
                elseif snap.link ~= "" then
                    pcall(GameTooltip.SetHyperlink, GameTooltip, snap.link)
                end
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            row:SetScript("OnClick", function()
                if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() and snap.link ~= "" then
                    AC.DeepData.TryInsertChatLink(snap.link)
                end
            end)
            row:Show()
        end
        self.scroll:SetContentHeight(math.max(10, math.ceil(math.min(200, #list) / 2) * rowH + 8))
    end
    return v
end)

-- ============================================================================
-- VIEW F: 单栏位 1–60 级装备进化链 (Slot Lineage + DressUp + Tooltip)
-- ============================================================================
Drill.RegisterView("slot_lineage", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local card = C.CreateCard(v, CONTENT_W, H.BODY_H, C.COLORS.borderGold)
    card:SetPoint("TOPLEFT", 0, 0)
    v.title, v.hint = H.AddSectionHeader(card, L["栏位换装进化链"], "", C.COLORS.textGold)
    v.scroll = C.CreateScrollArea(card, CONTENT_W - 20, 404)
    v.scroll:SetPoint("TOPLEFT", 10, -34)
    v.pool = {}

    function v:Refresh(params)
        local data = AC.DeepData and AC.DeepData.GetSlotLineage(H.GetCharKey(), params and params.slotId) or { slotName = "", items = {} }
        self.title:SetText(string.format(L["【%s】1–60 级装备进化链"], data.slotName or L["全部栏位"]))
        self.hint:SetText(string.format(L["共记录 %d 件 · 点击试衣间试穿 / Shift发链接"], #(data.items or {})))

        H.ClearPool(self.pool)
        local y = 0
        for idx, it in ipairs(data.items or {}) do
            local row = self.pool[idx]
            if not row then
                row = CreateFrame("Button", nil, self.scroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(CONTENT_W - 36, 52)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(32, 32)
                row.icon:SetPoint("LEFT", 10, 0)
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                row.name:SetPoint("TOPLEFT", 50, -8)
                row.name:SetWidth(380)
                row.name:SetJustifyH("LEFT")
                row.name:SetWordWrap(false)
                row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.meta:SetPoint("BOTTOMLEFT", 50, 8)
                row.meta:SetWidth(400)
                row.meta:SetJustifyH("LEFT")
                row.meta:SetWordWrap(false)
                row.meta:SetTextColor(0.66, 0.62, 0.54)
                row.right1 = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.right1:SetPoint("TOPRIGHT", -12, -10)
                row.right1:SetTextColor(0.96, 0.84, 0.48)
                row.right2 = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.right2:SetPoint("BOTTOMRIGHT", -12, 9)
                row.right2:SetTextColor(0.50, 0.88, 0.82)
                self.pool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            if it.isEquipped then
                C.ApplyBox(row, { 0.11, 0.13, 0.10, 0.95 }, { 0.42, 0.80, 0.52, 0.88 }, 1)
            else
                C.ApplyBox(row, { 0.10, 0.088, 0.076, 0.92 }, { 0.34, 0.28, 0.20, 0.72 }, 1)
            end
            row.icon:SetTexture(it.icon)
            local qr, qg, qb = AC.Armory and AC.Armory.GetQualityColor(it.quality) or 0.96, 0.90, 0.78
            local eqTag = it.isEquipped and (" |cFF4ADE80[" .. L["佩戴中"] .. "]|r") or ""
            row.name:SetText(string.format("%d. %s%s", idx, it.name, eqTag))
            row.name:SetTextColor(qr, qg, qb)

            local originStr
            if it.originType == "baseline" then
                originStr = string.format(L["建档时已在身（自 Lv.%d 起追踪）"], it.firstLevel or 1)
            elseif it.originType == "loot" then
                originStr = string.format(L["Lv.%d 入手于 %s"], it.firstLevel or 1, it.originZone ~= "" and it.originZone or L["艾泽拉斯"])
            else
                originStr = string.format(L["Lv.%d 披挂于 %s"], it.firstLevel or 1, it.originZone ~= "" and it.originZone or L["艾泽拉斯"])
            end
            row.meta:SetText(string.format("%s · %s Lv.%d–%d", originStr, L["伴随等级"], it.firstLevel or 1, it.lastLevel or it.firstLevel or 1))
            row.right1:SetText(L["陪伴 "] .. AC.FormatShortDuration(it.wornSec or 0))
            row.right2:SetText(string.format(L["并肩击败 %d 敌手"], it.killsWith or 0))

            local snap = it
            row:SetScript("OnEnter", function(s)
                if not GameTooltip then return end
                GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                if snap.link ~= "" then pcall(GameTooltip.SetHyperlink, GameTooltip, snap.link)
                elseif snap.itemId and snap.itemId > 0 then pcall(GameTooltip.SetItemByID, GameTooltip, snap.itemId) end
                GameTooltip:AddLine(L["左键：在暴雪试衣间预览 | Shift+左键：发聊天链接"], 0.48, 0.90, 0.84)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            row:SetScript("OnClick", function()
                if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() and snap.link ~= "" then
                    AC.DeepData.TryInsertChatLink(snap.link)
                elseif AC.DeepData then
                    AC.DeepData.TryDressUp(snap.link, 0)
                end
            end)
            row:Show()
            y = y + 58
        end
        self.scroll:SetContentHeight(math.max(10, y))
    end
    return v
end)
