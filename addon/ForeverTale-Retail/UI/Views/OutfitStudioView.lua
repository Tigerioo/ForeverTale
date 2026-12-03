-- ForeverTale: Interactive 3D Transmog & Outfit Studio View (854 x 600)
-- 13 visible C-key paperdoll slots flanking a live 360-degree DressUpModel,
-- non-obstructive right-docked searchable per-slot picker, C_TransmogSets templates, and Warband saved outfits.

local _, AT = ...
local L = AT.L
local UI = AT.UI
local VV = AT.VisualViews

local function ShowSaveOutfitDialog(defaultName, slots, onSaved)
    local C = AT.Charts
    local Studio = AT.OutfitStudio
    if not AT.studioSaveDialog then
        local d = CreateFrame("Frame", "ForeverTaleStudioSaveDialog", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(392, 162)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
        d:SetFrameStrata("DIALOG")
        d:EnableMouse(true)
        d:SetMovable(true)
        d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart", d.StartMoving)
        d:SetScript("OnDragStop", d.StopMovingOrSizing)
        C.ApplyBox(d, C.COLORS.panelBg, C.COLORS.borderGold, 2)
        C.AddGoldCorners(d, 10, 2)

        local title = d:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetText("★ 保存整套幻化方案")
        title:SetTextColor(0.96, 0.82, 0.46)

        local closeX = C.CreatePillButton(d, "×", 24, 24, function() d:Hide() end)
        closeX:SetPoint("TOPRIGHT", -12, -12)

        d.summaryTxt = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.summaryTxt:SetPoint("TOPLEFT", 16, -40)
        d.summaryTxt:SetTextColor(0.56, 0.88, 0.84)

        local eb = CreateFrame("EditBox", nil, d, BackdropTemplateMixin and "BackdropTemplate" or nil)
        eb:SetPoint("TOPLEFT", 16, -64)
        eb:SetSize(360, 28)
        eb:SetAutoFocus(false)
        eb:SetFontObject(GameFontHighlight)
        eb:SetTextInsets(10, 10, 0, 0)
        eb:SetMaxLetters(40)
        C.ApplyBox(eb, { 0.04, 0.036, 0.030, 0.98 }, { 0.56, 0.44, 0.24, 0.92 }, 1)
        d.nameBox = eb

        local function DoSave()
            local saved, err = Studio.SaveOutfit(eb:GetText(), d._slots, nil)
            if saved then
                AT.Print(string.format("已保存幻化方案「%s」（全战网共享，可随时一键试穿）。", saved.name))
                d:Hide()
                if d._onSaved then d._onSaved(saved) end
            elseif err then
                AT.Print(err)
            end
        end
        eb:SetScript("OnEnterPressed", DoSave)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)

        local saveBtn = C.CreatePillButton(d, "★ 确认保存", 114, 28, DoSave, true)
        saveBtn:SetPoint("BOTTOMRIGHT", -16, 14)

        local cancelBtn = C.CreatePillButton(d, "取消", 72, 28, function() d:Hide() end)
        cancelBtn:SetPoint("RIGHT", saveBtn, "LEFT", -8, 0)

        AT.studioSaveDialog = d
    end

    local d = AT.studioSaveDialog
    d._slots = slots
    d._onSaved = onSaved
    local tot, col = Studio.CountOutfitCollection(slots)
    d.summaryTxt:SetText(string.format("当前包含 %d 件外观（其中已收藏 %d 件）· 全战网永久共享：", tot, col))
    d.nameBox:SetText(defaultName or "")
    d:Show()
    if d.Raise then d:Raise() end
    d.nameBox:SetFocus()
end

-- Non-obstructive Right-Docked Per-Slot Equipment Picker (Left 3D Model stays 100% VISIBLE!)
local function ShowSlotPicker(slotID, studioCtx)
    local C = AT.Charts
    local Studio = AT.OutfitStudio
    if not AT.studioPickerDialog then
        local d = CreateFrame("Frame", "ForeverTaleStudioPickerDialog", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(440, 560)
        d:SetFrameStrata("DIALOG")
        d:EnableMouse(true)
        d:SetMovable(true)
        d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart", d.StartMoving)
        d:SetScript("OnDragStop", d.StopMovingOrSizing)
        C.ApplyBox(d, C.COLORS.panelBg, C.COLORS.borderGold, 2)
        C.AddGoldCorners(d, 10, 2)

        d.titleTxt = d:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        d.titleTxt:SetPoint("TOPLEFT", 14, -12)
        d.titleTxt:SetTextColor(0.98, 0.84, 0.46)

        local closeX = C.CreatePillButton(d, "×", 24, 24, function() d:Hide() end)
        closeX:SetPoint("TOPRIGHT", -10, -10)

        local clearSlotBtn = C.CreatePillButton(d, "卸下此部位", 82, 24, function()
            if d._ctx and d._ctx.onClearSlot then
                d._ctx.onClearSlot(d._slotID)
                d:RefreshList()
            end
        end)
        clearSlotBtn:SetPoint("RIGHT", closeX, "LEFT", -6, 0)

        local nextSlotBtn = C.CreatePillButton(d, ">", 24, 24, function()
            for i, s in ipairs(Studio.ALL_SLOTS) do
                if s.id == d._slotID then
                    local nxt = Studio.ALL_SLOTS[(i % #Studio.ALL_SLOTS) + 1]
                    d:OpenSlot(nxt.id, d._ctx)
                    return
                end
            end
        end)
        nextSlotBtn:SetPoint("RIGHT", clearSlotBtn, "LEFT", -6, 0)

        local prevSlotBtn = C.CreatePillButton(d, "<", 24, 24, function()
            for i, s in ipairs(Studio.ALL_SLOTS) do
                if s.id == d._slotID then
                    local prv = Studio.ALL_SLOTS[((i - 2) % #Studio.ALL_SLOTS) + 1]
                    d:OpenSlot(prv.id, d._ctx)
                    return
                end
            end
        end)
        prevSlotBtn:SetPoint("RIGHT", nextSlotBtn, "LEFT", -4, 0)

        d._query = ""
        d._filter = "all"
        d._page = 1

        d.searchBox = C.CreateSearchBox(d, 412, 24, "搜索该部位装备名称或套装名...", function(q)
            d._query = q
            d._page = 1
            d:RefreshList()
        end)
        d.searchBox:SetPoint("TOPLEFT", 14, -44)

        local filters = {
            { key = "all",         label = "全部",   w = 56 },
            { key = "collected",   label = "已收藏", w = 64 },
            { key = "uncollected", label = "未收藏", w = 64 },
            { key = "worn",        label = "在身",   w = 56 },
        }
        d.filterBtns = {}
        local fx = 14
        for _, fl in ipairs(filters) do
            local fb = C.CreatePillButton(d, fl.label, fl.w, 22, function()
                d._filter = fl.key
                d._page = 1
                d:RefreshList()
            end)
            fb:SetPoint("TOPLEFT", fx, -76)
            d.filterBtns[fl.key] = fb
            fx = fx + fl.w + 6
        end

        d.prevBtn = C.CreatePillButton(d, "<", 24, 22, function()
            if d._page > 1 then d._page = d._page - 1; d:RefreshList() end
        end)
        d.prevBtn:SetPoint("TOPRIGHT", -74, -76)

        d.pageTxt = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.pageTxt:SetPoint("LEFT", d.prevBtn, "RIGHT", 4, 0)
        d.pageTxt:SetWidth(34)
        d.pageTxt:SetJustifyH("CENTER")

        d.nextBtn = C.CreatePillButton(d, ">", 24, 22, function()
            d._page = d._page + 1; d:RefreshList()
        end)
        d.nextBtn:SetPoint("TOPRIGHT", -14, -76)

        d.rows = {}
        for i = 1, 8 do
            local row = CreateFrame("Button", nil, d, BackdropTemplateMixin and "BackdropTemplate" or nil)
            row:SetSize(412, 50)
            row:SetPoint("TOPLEFT", 14, -108 - (i - 1) * 54)
            C.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, C.COLORS.borderSubtle, 1)

            row.ico = C.CreateIconSlot(row, 36)
            row.ico:SetPoint("LEFT", 7, 0)

            row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            row.name:SetPoint("TOPLEFT", 50, -8)
            row.name:SetWidth(274)
            row.name:SetJustifyH("LEFT")
            row.name:SetWordWrap(false)

            row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.sub:SetPoint("BOTTOMLEFT", 50, 7)
            row.sub:SetWidth(274)
            row.sub:SetJustifyH("LEFT")
            row.sub:SetWordWrap(false)
            row.sub:SetTextColor(0.60, 0.54, 0.46)

            row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.tag:SetPoint("RIGHT", -10, 0)

            row:SetScript("OnEnter", function(s)
                if not s._item then return end
                s:SetBackdropBorderColor(0.98, 0.82, 0.36, 1)
                UI.ShowItemTooltip(s, s._item.link, s._item.itemID, {
                    { "左键：立即穿到左侧 3D 模特身上", 0.48, 0.90, 0.86 },
                }, "ANCHOR_LEFT")
            end)
            row:SetScript("OnLeave", function(s)
                if GameTooltip then GameTooltip:Hide() end
                local isActive = d._ctx and d._ctx.getActiveSlotItem and d._ctx.getActiveSlotItem(d._slotID)
                local match = isActive and s._item and ((s._item.sourceID and s._item.sourceID > 0 and isActive.sourceID == s._item.sourceID) or (s._item.itemID and s._item.itemID > 0 and isActive.itemID == s._item.itemID))
                s:SetBackdropBorderColor(match and 0.96 or 0.34, match and 0.80 or 0.28, match and 0.36 or 0.20, 0.90)
            end)
            row:SetScript("OnClick", function(s)
                if not s._item then return end
                if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                    UI.LinkItem(s._item.link, s._item.itemID)
                    return
                end
                if d._ctx and d._ctx.onPickItem then
                    d._ctx.onPickItem(d._slotID, s._item)
                    d:RefreshList()
                end
            end)
            d.rows[i] = row
        end

        d.emptyTxt = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.emptyTxt:SetPoint("CENTER", 0, -30)
        d.emptyTxt:SetWidth(340)
        d.emptyTxt:SetText("当前筛选条件下暂无该部位外观")
        d.emptyTxt:SetTextColor(0.58, 0.52, 0.44)

        function d:RefreshList()
            local spec = Studio.SLOT_BY_ID[self._slotID]
            local list = Studio.GetSlotItems(self._slotID, self._query, self._filter)
            self.titleTxt:SetText(string.format("◆ 挑选%s外观 (%d)", spec and spec.label or "", #list))
            for k, fb in pairs(self.filterBtns) do
                VV.SetPillActive(fb, k == self._filter)
            end
            local perPage = 8
            local maxPage = math.max(1, math.ceil(#list / perPage))
            self._page = math.max(1, math.min(maxPage, self._page))
            self.pageTxt:SetText(string.format("%d/%d", self._page, maxPage))
            self.emptyTxt:SetShown(#list == 0)

            local activeIt = self._ctx and self._ctx.getActiveSlotItem and self._ctx.getActiveSlotItem(self._slotID)
            local startIdx = (self._page - 1) * perPage + 1
            for i = 1, perPage do
                local row = self.rows[i]
                local it = list[startIdx + i - 1]
                if it then
                    row:Show()
                    row._item = it
                    row.ico:SetIcon(it.icon, it.quality or 3, it.collected and UI.CHECK_TEX or nil, not it.collected)
                    row.name:SetText(AT.TruncateUTF8(it.name or "外观", 22))
                    row.name:SetTextColor(it.collected and 0.96 or 0.72, it.collected and 0.92 or 0.68, it.collected and 0.80 or 0.60)
                    row.sub:SetText(it.worn and "当前角色在身装备" or ((it.sourceText and it.sourceText ~= "") and ("套装：" .. it.sourceText) or (it.collected and "衣柜已收录" or "未收集外观")))
                    local isSelected = activeIt and ((it.sourceID and it.sourceID > 0 and activeIt.sourceID == it.sourceID) or (it.itemID and it.itemID > 0 and activeIt.itemID == it.itemID))
                    row:SetBackdropBorderColor(isSelected and 0.96 or 0.34, isSelected and 0.80 or 0.28, isSelected and 0.36 or 0.20, 0.92)
                    if isSelected then
                        row.tag:SetText("试穿中")
                        row.tag:SetTextColor(0.98, 0.84, 0.40)
                    elseif it.collected then
                        row.tag:SetText(UI.CHECK_ICON .. " 已收")
                        row.tag:SetTextColor(0.45, 0.90, 0.61)
                    else
                        row.tag:SetText("未收")
                        row.tag:SetTextColor(0.58, 0.54, 0.46)
                    end
                else
                    row:Hide()
                end
            end
        end

        function d:OpenSlot(sid, ctx)
            self._slotID = sid
            self._ctx = ctx
            self._page = 1
            self:ClearAllPoints()
            local mf = _G.ForeverTaleMainFrame
            if mf and mf:IsShown() then
                self:SetPoint("TOPRIGHT", mf, "TOPRIGHT", -12, -52)
            else
                self:SetPoint("CENTER", 200, 0)
            end
            self:RefreshList()
            self:Show()
            if self.Raise then self:Raise() end
        end

        AT.studioPickerDialog = d
    end
    AT.studioPickerDialog:OpenSlot(slotID, studioCtx)
end

-- ============================================================================
-- Main Interactive 3D Transmog Studio View Builder (854 x 600)
-- ============================================================================
function VV.BuildOutfitStudioView(parent)
    local C = AT.Charts
    local Studio = AT.OutfitStudio
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    v.slots = {}
    v.hideHelm = false
    v.hideCloak = false
    v.rightMode = "sets" -- "sets" | "saved"
    v.setQuery = ""
    v.setPage = 1
    v.savedPage = 1
    v.selectedSlotID = nil
    v.initializedWorn = false

    -- Left Stage (464 x 600)
    local stage = C.CreateCard(v, 464, 600, C.COLORS.borderGold)
    stage:SetPoint("TOPLEFT", 0, 0)
    C.AddGoldCorners(stage, 12, 2)

    local halo = stage:CreateTexture(nil, "BACKGROUND")
    halo:SetSize(300, 300)
    halo:SetPoint("CENTER", 0, 8)
    halo:SetTexture(AT.HALO_TEXTURE)
    halo:SetVertexColor(0.95, 0.78, 0.36, 0.22)

    local stTitle = stage:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    stTitle:SetPoint("TOPLEFT", 12, -11)
    stTitle:SetText("★ 3D 幻化试衣间")
    stTitle:SetTextColor(0.96, 0.82, 0.46)

    local btnWorn = C.CreatePillButton(stage, "穿回现装", 68, 22, function()
        v.slots = Studio.GetCurrentWornOutfit()
        v:Refresh()
    end)
    local btnStrip = C.CreatePillButton(stage, "脱光重搭", 68, 22, function()
        v.slots = {}
        v:Refresh()
    end)
    local btnHelm = C.CreatePillButton(stage, "藏头", 46, 22, function()
        v.hideHelm = not v.hideHelm
        v:Refresh()
    end)
    local btnCloak = C.CreatePillButton(stage, "藏披风", 54, 22, function()
        v.hideCloak = not v.hideCloak
        v:Refresh()
    end)
    btnCloak:SetPoint("TOPRIGHT", -10, -8)
    btnHelm:SetPoint("RIGHT", btnCloak, "LEFT", -4, 0)
    btnStrip:SetPoint("RIGHT", btnHelm, "LEFT", -4, 0)
    btnWorn:SetPoint("RIGHT", btnStrip, "LEFT", -4, 0)
    v.btnHelm = btnHelm
    v.btnCloak = btnCloak

    -- Center 360-Degree Rotatable DressUpModel (336 x 452)
    local model = VV.CreateRotatableModel(stage, 336, 452, "DressUpModel")
    model:SetPoint("TOP", 0, -40)
    v.model = model

    local studioCtx = {
        getActiveSlotItem = function(sid) return v.slots[sid] end,
        onPickItem = function(sid, item)
            v.slots[sid] = item
            v:Refresh()
        end,
        onClearSlot = function(sid)
            v.slots[sid] = nil
            v:Refresh()
        end,
    }

    -- 13 Clickable Paperdoll Slots flanking the 3D DressUpModel
    v.slotButtons = {}
    for i, sp in ipairs(Studio.LEFT_SLOTS) do
        local b = VV.CreatePaperdollSlot(stage, 44)
        b:SetPoint("TOPLEFT", 12, -48 - (i - 1) * 58)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(_, btn)
            if btn == "RightButton" then
                v.slots[sp.id] = nil
                v:Refresh()
            else
                v.selectedSlotID = sp.id
                v:Refresh()
                ShowSlotPicker(sp.id, studioCtx)
            end
        end)
        v.slotButtons[sp.id] = b
    end
    for i, sp in ipairs(Studio.RIGHT_SLOTS) do
        local b = VV.CreatePaperdollSlot(stage, 44)
        b:SetPoint("TOPRIGHT", -12, -48 - (i - 1) * 66)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(_, btn)
            if btn == "RightButton" then
                v.slots[sp.id] = nil
                v:Refresh()
            else
                v.selectedSlotID = sp.id
                v:Refresh()
                ShowSlotPicker(sp.id, studioCtx)
            end
        end)
        v.slotButtons[sp.id] = b
    end

    v.summaryTxt = stage:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.summaryTxt:SetPoint("BOTTOMLEFT", 12, 48)
    v.summaryTxt:SetWidth(440)
    v.summaryTxt:SetJustifyH("CENTER")
    v.summaryTxt:SetTextColor(0.55, 0.88, 0.84)

    local btnSave = C.CreatePillButton(stage, "★ 保存整套幻化方案", 168, 28, function()
        ShowSaveOutfitDialog("我的搭配 #" .. tostring(#Studio.GetSavedOutfits() + 1), v.slots, function()
            v.rightMode = "saved"
            v:Refresh()
        end)
    end, true)
    btnSave:SetPoint("BOTTOMLEFT", 14, 12)

    local btnBlizz = C.CreatePillButton(stage, "在暴雪试衣间打开", 140, 28, function()
        local arr = {}
        for _, sp in ipairs(Studio.ALL_SLOTS) do
            local it = v.slots[sp.id]
            if it then
                table.insert(arr, { sourceID = it.sourceID, itemLink = it.link, itemID = it.itemID })
            end
        end
        if #arr > 0 then UI.PreviewTransmogSet(0, arr) end
    end)
    btnBlizz:SetPoint("BOTTOMRIGHT", -14, 12)

    -- Right Drawer (380 x 600): Blizzard Set Templates vs Warband Saved Outfits
    local rightCard = C.CreateCard(v, 380, 600, C.COLORS.borderSubtle)
    rightCard:SetPoint("TOPLEFT", 474, 0)

    v.tabSets = C.CreatePillButton(rightCard, "暴雪套装模板", 124, 24, function()
        v.rightMode = "sets"; v:Refresh()
    end, true)
    v.tabSets:SetPoint("TOPLEFT", 10, -10)

    v.tabSaved = C.CreatePillButton(rightCard, "我的方案 (0)", 124, 24, function()
        v.rightMode = "saved"; v:Refresh()
    end)
    v.tabSaved:SetPoint("LEFT", v.tabSets, "RIGHT", 6, 0)

    v.rPrev = C.CreatePillButton(rightCard, "<", 24, 22, function()
        if v.rightMode == "sets" then
            if v.setPage > 1 then v.setPage = v.setPage - 1; v:Refresh() end
        else
            if v.savedPage > 1 then v.savedPage = v.savedPage - 1; v:Refresh() end
        end
    end)
    v.rPrev:SetPoint("TOPRIGHT", -68, -11)

    v.rPageTxt = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.rPageTxt:SetPoint("LEFT", v.rPrev, "RIGHT", 3, 0)
    v.rPageTxt:SetWidth(32)
    v.rPageTxt:SetJustifyH("CENTER")

    v.rNext = C.CreatePillButton(rightCard, ">", 24, 22, function()
        if v.rightMode == "sets" then v.setPage = v.setPage + 1 else v.savedPage = v.savedPage + 1 end
        v:Refresh()
    end)
    v.rNext:SetPoint("TOPRIGHT", -10, -11)

    v.setSearch = C.CreateSearchBox(rightCard, 360, 24, "搜索职业套装名或版本（点击整套试穿）...", function(q)
        v.setQuery = q
        v.setPage = 1
        v:Refresh()
    end)
    v.setSearch:SetPoint("TOPLEFT", 10, -42)

    v.rightRows = {}
    for i = 1, 8 do
        local row = CreateFrame("Button", nil, rightCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(360, 58)
        row:SetPoint("TOPLEFT", 10, -76 - (i - 1) * 64)
        C.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, C.COLORS.borderSubtle, 1)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 10, -8)
        row.name:SetWidth(232)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.sub:SetPoint("BOTTOMLEFT", 10, 8)
        row.sub:SetWidth(240)
        row.sub:SetJustifyH("LEFT")
        row.sub:SetWordWrap(false)
        row.sub:SetTextColor(0.62, 0.56, 0.48)

        row.act1 = C.CreatePillButton(row, "试穿", 48, 22, nil, true)
        row.act1:SetPoint("TOPRIGHT", -8, -8)

        row.act2 = C.CreatePillButton(row, "删", 28, 22, nil)
        row.act2:SetPoint("BOTTOMRIGHT", -8, 6)
        row.act2:Hide()

        row.pct = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.pct:SetPoint("BOTTOMRIGHT", -10, 8)
        row.pct:SetTextColor(0.45, 0.90, 0.61)

        v.rightRows[i] = row
    end

    v.rightEmpty = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.rightEmpty:SetPoint("CENTER", 0, -20)
    v.rightEmpty:SetWidth(310)
    v.rightEmpty:SetTextColor(0.58, 0.52, 0.44)

    function v:Refresh()
        if not self.initializedWorn then
            self.initializedWorn = true
            self.slots = Studio.GetCurrentWornOutfit()
        end

        VV.SetPillActive(self.btnHelm, self.hideHelm)
        VV.SetPillActive(self.btnCloak, self.hideCloak)

        -- Refresh 13 paperdoll slots
        for _, sp in ipairs(Studio.ALL_SLOTS) do
            local btn = self.slotButtons[sp.id]
            local it = self.slots[sp.id]
            if it then
                btn:SetSlotData({
                    equipped = true,
                    icon = it.icon,
                    quality = it.quality or 4,
                    link = it.link,
                    itemID = it.itemID,
                    label = sp.label,
                    extraHint = "左键：换该部位外观  |  右键：卸下",
                })
            else
                btn:SetSlotData({
                    equipped = false,
                    emptyIcon = sp.emptyIcon,
                    label = sp.label,
                    emptyHint = "点击从衣柜挑选" .. sp.label .. "外观",
                })
            end
            btn:SetSelected(self.selectedSlotID == sp.id)
        end

        Studio.ApplyOutfitToModel(self.model, self.slots, { hideHelm = self.hideHelm, hideCloak = self.hideCloak })
        local tot, col = Studio.CountOutfitCollection(self.slots)
        self.summaryTxt:SetText(string.format("已搭 %d 件外观 · 已收藏 %d 件 · 点击任意格子挑选部件，拖拽旋转 3D 模特", tot, col))

        -- Right Drawer
        local savedList = Studio.GetSavedOutfits()
        if self.tabSaved.label then self.tabSaved.label:SetText(string.format("我的方案 (%d)", #savedList)) end
        VV.SetPillActive(self.tabSets, self.rightMode == "sets")
        VV.SetPillActive(self.tabSaved, self.rightMode == "saved")

        local perPage = 8
        if self.rightMode == "sets" then
            self.setSearch:Show()
            local allSets = Studio.GetSetTemplates()
            local q = (self.setQuery or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
            local filtered = {}
            for _, st in ipairs(allSets) do
                if q == "" or ((st.name or "") .. " " .. (st.expName or "") .. " " .. (st.desc or "")):lower():find(q, 1, true) then
                    table.insert(filtered, st)
                end
            end
            local maxPage = math.max(1, math.ceil(#filtered / perPage))
            self.setPage = math.max(1, math.min(maxPage, self.setPage))
            self.rPageTxt:SetText(string.format("%d/%d", self.setPage, maxPage))
            self.rightEmpty:SetText("未找到匹配的幻化套装")
            self.rightEmpty:SetShown(#filtered == 0)

            local startIdx = (self.setPage - 1) * perPage + 1
            for i = 1, perPage do
                local row = self.rightRows[i]
                local st = filtered[startIdx + i - 1]
                if st then
                    row:Show()
                    row.name:SetText(AT.TruncateUTF8(st.name or "", 18))
                    row.name:SetTextColor(st.pct >= 100 and 0.45 or 0.96, st.pct >= 100 and 0.90 or 0.84, st.pct >= 100 and 0.61 or 0.48)
                    row.sub:SetText(string.format("%s · 已收 %d/%d 件", st.expName ~= "" and st.expName or "经典套装", st.collected or 0, st.total or 0))
                    row.pct:Show()
                    row.pct:SetText(string.format("%d%%", st.pct or 0))
                    row.act2:Hide()
                    local function ApplyTemplate()
                        v.slots = Studio.ResolveSetSlots(st.setID)
                        v:Refresh()
                    end
                    row.act1:SetScript("OnClick", ApplyTemplate)
                    row:SetScript("OnClick", ApplyTemplate)
                else
                    row:Hide()
                end
            end
        else
            self.setSearch:Hide()
            local maxPage = math.max(1, math.ceil(#savedList / perPage))
            self.savedPage = math.max(1, math.min(maxPage, self.savedPage))
            self.rPageTxt:SetText(string.format("%d/%d", self.savedPage, maxPage))
            self.rightEmpty:SetText("还没有保存的幻化方案\n搭好后点击左下角「★ 保存整套幻化方案」")
            self.rightEmpty:SetShown(#savedList == 0)

            local startIdx = (self.savedPage - 1) * perPage + 1
            for i = 1, perPage do
                local row = self.rightRows[i]
                local idx = startIdx + i - 1
                local rec = savedList[idx]
                if rec then
                    row:Show()
                    local tCnt, cCnt = Studio.CountOutfitCollection(rec.slots)
                    row.name:SetText("★ " .. AT.TruncateUTF8(rec.name or "未命名方案", 16))
                    row.name:SetTextColor(0.98, 0.86, 0.48)
                    row.sub:SetText(string.format("%d 件（已收 %d）· 由 %s 保存", tCnt, cCnt, rec.savedBy or "战团"))
                    row.pct:Hide()
                    row.act2:Show()
                    row.act1:SetScript("OnClick", function()
                        local copy = {}
                        for k, val in pairs(rec.slots or {}) do copy[k] = val end
                        v.slots = copy
                        v:Refresh()
                    end)
                    row.act2:SetScript("OnClick", function()
                        Studio.DeleteOutfit(idx)
                        v:Refresh()
                    end)
                    row:SetScript("OnClick", function()
                        local copy = {}
                        for k, val in pairs(rec.slots or {}) do copy[k] = val end
                        v.slots = copy
                        v:Refresh()
                    end)
                else
                    row:Hide()
                end
            end
        end
    end

    return v
end
