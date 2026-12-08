-- ForeverTale: Interactive 3D Transmog & Outfit Studio View + Searchable Per-Slot Picker
-- Renders the 14-slot clickable 3D DressUp stage, Set Templates & Saved Outfits drawer, and floating picker.

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local Studio = AC.OutfitStudio
local VV = AC.VisualViews
local CONTENT_W = VV.CONTENT_W
local CONTENT_H = VV.CONTENT_H
local ClearPool = VV.ClearPool

local function GetC()
    return AC.Charts
end

-- ============================================================================
local function ShowSaveOutfitDialog(defaultName, slots, onSaved)
    local C = GetC()
    if not AC.studioSaveDialog then
        local d = CreateFrame("Frame", "ForeverTaleStudioSaveDialog", UIParent)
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
        title:SetText(L["★ 保存整套幻化方案"])
        title:SetTextColor(0.96, 0.82, 0.46)

        local closeX = C.CreatePillButton(d, "×", 24, 24, function() d:Hide() end)
        closeX:SetPoint("TOPRIGHT", -12, -12)

        d.summaryTxt = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.summaryTxt:SetPoint("TOPLEFT", 16, -40)
        d.summaryTxt:SetTextColor(0.56, 0.88, 0.84)

        local eb = CreateFrame("EditBox", nil, d)
        eb:SetPoint("TOPLEFT", 16, -64)
        eb:SetSize(360, 28)
        eb:SetAutoFocus(false)
        eb:SetFontObject(GameFontHighlight)
        eb:SetTextInsets(10, 10, 0, 0)
        eb:SetMaxLetters(40)
        C.ApplyBox(eb, { 0.04, 0.036, 0.030, 0.98 }, { 0.56, 0.44, 0.24, 0.92 }, 1)
        d.nameBox = eb

        local function DoSave()
            local nm = eb:GetText()
            local saved, err = Studio.SaveOutfit(nm, d._slots, nil)
            if saved then
                if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_save") end
                AC.Print(string.format(L["已保存幻化方案「%s」（全战网共享，可随时一键换装）。"], saved.name))
                d:Hide()
                if d._onSaved then d._onSaved(saved) end
            elseif err then
                AC.Print(err)
            end
        end

        eb:SetScript("OnEnterPressed", DoSave)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)

        local saveBtn = C.CreatePillButton(d, L["★ 确认保存方案"], 136, 28, DoSave, true)
        saveBtn:SetPoint("BOTTOMRIGHT", -16, 14)

        local cancelBtn = C.CreatePillButton(d, L["取消"], 76, 28, function() d:Hide() end)
        cancelBtn:SetPoint("RIGHT", saveBtn, "LEFT", -8, 0)

        AC.studioSaveDialog = d
    end

    local d = AC.studioSaveDialog
    d._slots = slots
    d._onSaved = onSaved
    local tot, col = Studio.CountOutfitCollection(slots)
    d.summaryTxt:SetText(string.format(L["当前方案包含 %d 件装备（其中已收藏 %d 件）· 命名后即可永久保存："], tot, col))
    d.nameBox:SetText(defaultName or "")
    d:Show()
    if d.Raise then d:Raise() end
    d.nameBox:SetFocus()
    d.nameBox:HighlightText()
end

-- Pop-up Per-Slot Equipment Picker (Anchored over right side so Left 3D Model stays 100% VISIBLE!)
local function ShowSlotEquipmentPicker(slotId, studioCtx)
    local C = GetC()
    local VV = AC.VisualViews
    if not AC.studioPickerDialog then
        local d = CreateFrame("Frame", "ForeverTaleStudioPickerDialog", UIParent)
        d:SetSize(468, 560)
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

        local unequipBtn = C.CreatePillButton(d, L["卸下此部位"], 82, 24, function()
            if d._ctx and d._ctx.onClearSlot then
                d._ctx.onClearSlot(d._slotId)
                d:RefreshList()
            end
        end)
        unequipBtn:SetPoint("RIGHT", closeX, "LEFT", -6, 0)

        local nextSlotBtn = C.CreatePillButton(d, ">", 24, 24, function()
            if not d._slotId then return end
            for i, s in ipairs(Studio.ALL_SLOTS) do
                if s.id == d._slotId then
                    local nxt = Studio.ALL_SLOTS[(i % #Studio.ALL_SLOTS) + 1]
                    d:OpenSlot(nxt.id, d._ctx)
                    return
                end
            end
        end)
        nextSlotBtn:SetPoint("RIGHT", unequipBtn, "LEFT", -6, 0)

        local prevSlotBtn = C.CreatePillButton(d, "<", 24, 24, function()
            if not d._slotId then return end
            for i, s in ipairs(Studio.ALL_SLOTS) do
                if s.id == d._slotId then
                    local prv = Studio.ALL_SLOTS[((i - 2) % #Studio.ALL_SLOTS) + 1]
                    d:OpenSlot(prv.id, d._ctx)
                    return
                end
            end
        end)
        prevSlotBtn:SetPoint("RIGHT", nextSlotBtn, "LEFT", -4, 0)

        -- Search EditBox row (y = -42)
        local sb = CreateFrame("EditBox", nil, d)
        sb:SetPoint("TOPLEFT", 14, -42)
        sb:SetSize(374, 26)
        sb:SetAutoFocus(false)
        sb:SetFontObject(GameFontHighlightSmall)
        sb:SetTextInsets(10, 10, 0, 0)
        C.ApplyBox(sb, { 0.04, 0.036, 0.030, 0.98 }, { 0.56, 0.44, 0.24, 0.90 }, 1)
        d.searchBox = sb

        local placeholder = sb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        placeholder:SetPoint("LEFT", 10, 0)
        placeholder:SetText(L["输入装备名称、副本或关键词即时搜索..."])
        placeholder:SetTextColor(0.48, 0.44, 0.38)
        d.placeholder = placeholder

        local clearBtn = C.CreatePillButton(d, L["清空"], 58, 26, function()
            sb:SetText("")
            d._query = ""
            d._page = 1
            d:RefreshList()
        end)
        clearBtn:SetPoint("LEFT", sb, "RIGHT", 8, 0)

        local pickerSearchSeq = 0
        sb:SetScript("OnTextChanged", function(self)
            local txt = self:GetText() or ""
            placeholder:SetShown(txt == "")
            d._query = txt
            d._page = 1
            pickerSearchSeq = pickerSearchSeq + 1
            local mySeq = pickerSearchSeq
            if C_Timer and type(C_Timer.After) == "function" then
                C_Timer.After(0.18, function()
                    if mySeq == pickerSearchSeq and d:IsShown() then
                        d:RefreshList()
                    end
                end)
            else
                d:RefreshList()
            end
        end)
        sb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        sb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

        -- Filter Pills Row (y = -74)
        d.filterBtns = {}
        local fAll = C.CreatePillButton(d, L["全部"],   50, 22, function() d._filter = "all";         d._page = 1; d:RefreshList() end)
        local fCol = C.CreatePillButton(d, L["已收藏"], 62, 22, function() d._filter = "collected";   d._page = 1; d:RefreshList() end)
        local fUnc = C.CreatePillButton(d, L["未收藏"], 62, 22, function() d._filter = "uncollected"; d._page = 1; d:RefreshList() end)
        local fWrn = C.CreatePillButton(d, L["曾佩戴"], 62, 22, function() d._filter = "worn";        d._page = 1; d:RefreshList() end)
        d.filterBtns.all, d.filterBtns.collected, d.filterBtns.uncollected, d.filterBtns.worn = fAll, fCol, fUnc, fWrn
        VV.LayoutPillRow({ fAll, fCol, fUnc, fWrn }, 14, -74, 5)

        d.countTxt = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.countTxt:SetPoint("TOPRIGHT", -14, -79)
        d.countTxt:SetTextColor(0.56, 0.88, 0.84)

        -- Dynamic Weapon Sub-Type Row (y = -102, visible only for weapon slots 16/17/18!)
        d.subCatRow = CreateFrame("Frame", nil, d)
        d.subCatRow:SetPoint("TOPLEFT", 14, -102)
        d.subCatRow:SetSize(440, 24)
        d.subCatPool = {}

        -- Scrollable 2-Column Visual Equipment Grid (24 items per page)
        d.gridScroll = C.CreateScrollArea(d, 444, 404)
        d.gridScroll:SetPoint("TOPLEFT", 12, -104)
        d.itemPool = {}
        d.emptyFrame = nil

        -- Footer Pagination + Done Button
        local prevP = C.CreatePillButton(d, L["< 上一页"], 76, 24, function()
            if (d._page or 1) > 1 then
                d._page = d._page - 1
                d:RefreshList()
            end
        end)
        prevP:SetPoint("BOTTOMLEFT", 14, 12)

        d.pageTxt = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.pageTxt:SetPoint("LEFT", prevP, "RIGHT", 12, 0)
        d.pageTxt:SetTextColor(0.95, 0.82, 0.48)

        local nextP = C.CreatePillButton(d, L["下一页 >"], 76, 24, function()
            if (d._page or 1) < (d._maxPages or 1) then
                d._page = (d._page or 1) + 1
                d:RefreshList()
            end
        end)
        nextP:SetPoint("LEFT", d.pageTxt, "RIGHT", 12, 0)

        local doneBtn = C.CreatePillButton(d, L["完成试穿"], 92, 24, function() d:Hide() end, true)
        doneBtn:SetPoint("BOTTOMRIGHT", -14, 12)

        function d:RefreshList()
            if not self._slotId then return end
            for fk, fb in pairs(self.filterBtns) do fb:SetActive(self._filter == fk) end

            -- Render dynamic weapon sub-categories if applicable
            ClearPool(self.subCatPool)
            local subCats = Studio.GetSlotSubCategories(self._slotId)
            if #subCats > 0 then
                self.subCatRow:Show()
                self.gridScroll:ClearAllPoints()
                self.gridScroll:SetPoint("TOPLEFT", 12, -130)
                self.gridScroll:SetSize(444, 378)

                local pills = { { id = 0, name = L["全部类型"] } }
                for _, sc in ipairs(subCats) do
                    if #pills < 7 then table.insert(pills, sc) end
                end
                local sx = 0
                for idx, sc in ipairs(pills) do
                    local pb = self.subCatPool[idx]
                    if not pb then
                        pb = C.CreatePillButton(self.subCatRow, sc.name, 58, 21, function() end)
                        self.subCatPool[idx] = pb
                    end
                    pb.label:SetText(sc.name)
                    local w = math.max(46, math.min(76, math.ceil((pb.label:GetStringWidth() or 40) + 16)))
                    pb:SetSize(w, 21)
                    pb:ClearAllPoints()
                    pb:SetPoint("TOPLEFT", sx, 0)
                    pb:SetActive((self._subCatId or 0) == sc.id)
                    local cid = sc.id
                    pb:SetScript("OnClick", function()
                        self._subCatId = cid
                        self._page = 1
                        self:RefreshList()
                    end)
                    pb:Show()
                    sx = sx + w + 4
                end
            else
                self.subCatRow:Hide()
                self.gridScroll:ClearAllPoints()
                self.gridScroll:SetPoint("TOPLEFT", 12, -104)
                self.gridScroll:SetSize(444, 404)
            end

            local results, totalInSlot = Studio.SearchSlotItems(self._slotId, {
                query = self._query,
                filter = self._filter,
                subCatId = self._subCatId,
                charKey = self._ctx and self._ctx.getCharKey and self._ctx.getCharKey() or nil,
            })
            self.countTxt:SetText(string.format(L["匹配 %d / %d 件"], #results, totalInSlot))

            local perPage = 24
            local maxPages = math.max(1, math.ceil(#results / perPage))
            self._maxPages = maxPages
            if (self._page or 1) > maxPages then self._page = maxPages end
            self.pageTxt:SetText(string.format("%d / %d", self._page or 1, maxPages))

            ClearPool(self.itemPool)
            if self.emptyFrame then self.emptyFrame:Hide() end

            local curEquipped = self._ctx and self._ctx.getCurrentSlotItem and self._ctx.getCurrentSlotItem(self._slotId) or nil
            local curIid = curEquipped and curEquipped.itemId or 0
            local curSid = curEquipped and curEquipped.sourceId or 0

            if #results == 0 then
                if not self.emptyFrame then
                    local ef = CreateFrame("Frame", nil, self.gridScroll.content)
                    ef:SetSize(418, 96)
                    C.ApplyBox(ef, { 0.065, 0.058, 0.050, 0.92 }, { 0.36, 0.30, 0.20, 0.65 }, 1)
                    ef.txt = ef:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    ef.txt:SetPoint("CENTER", 0, 0)
                    ef.txt:SetWidth(388)
                    ef.txt:SetJustifyH("CENTER")
                    ef.txt:SetSpacing(4)
                    ef.txt:SetTextColor(0.72, 0.66, 0.56)
                    self.emptyFrame = ef
                end
                self.emptyFrame:ClearAllPoints()
                self.emptyFrame:SetPoint("TOPLEFT", 2, -10)
                self.emptyFrame.txt:SetText(L["没有找到符合条件的该部位装备。\n试试清空搜索词，或切换到「全部」查看全部可试穿外观！"])
                self.emptyFrame:Show()
                self.gridScroll:SetContentHeight(116)
                return
            end

            local startIdx = ((self._page or 1) - 1) * perPage
            local shown = math.min(perPage, #results - startIdx)
            local rows = math.ceil(shown / 2)
            for idx = 1, shown do
                local it = results[startIdx + idx]
                local col = (idx - 1) % 2
                local row = math.floor((idx - 1) / 2)
                local card = self.itemPool[idx]
                if not card then
                    card = CreateFrame("Button", nil, self.gridScroll.content)
                    card:SetSize(208, 52)
                    card.ico = card:CreateTexture(nil, "ARTWORK")
                    card.ico:SetSize(36, 36)
                    card.ico:SetPoint("LEFT", 7, 0)
                    card.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)

                    card.name = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.name:SetPoint("TOPLEFT", 50, -8)
                    card.name:SetWidth(150)
                    card.name:SetJustifyH("LEFT")
                    card.name:SetWordWrap(false)

                    card.sub = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.sub:SetPoint("BOTTOMLEFT", 50, 8)
                    card.sub:SetWidth(150)
                    card.sub:SetJustifyH("LEFT")
                    card.sub:SetWordWrap(false)

                    self.itemPool[idx] = card
                end

                card:ClearAllPoints()
                card:SetPoint("TOPLEFT", 2 + col * 214, -2 - row * 57)

                local qr, qg, qb = AC.Armory.GetQualityColor(it.quality or 1)
                local isActive = (curSid > 0 and it.sourceId == curSid) or (curIid > 0 and it.itemId == curIid)
                if isActive then
                    C.ApplyBox(card, { 0.18, 0.14, 0.075, 0.98 }, { 1.0, 0.88, 0.46, 1.0 }, 1)
                elseif it.isCollected then
                    C.ApplyBox(card, { 0.085, 0.076, 0.062, 0.95 }, { qr * 0.78, qg * 0.78, qb * 0.78, 0.72 }, 1)
                else
                    C.ApplyBox(card, { 0.058, 0.054, 0.048, 0.90 }, { 0.28, 0.25, 0.20, 0.58 }, 1)
                end

                card.ico:SetTexture(it.icon or "Interface\\Icons\\INV_Sword_04")
                if type(card.ico.SetDesaturated) == "function" then
                    card.ico:SetDesaturated(not it.isCollected)
                end
                card.ico:SetAlpha(it.isCollected and 1.0 or 0.64)
                card.name:SetText(it.name or "")
                card.name:SetTextColor(qr, qg, qb)

                if isActive then
                    card.sub:SetText("|cFFF8D264★ " .. L["当前试穿中"] .. "|r")
                elseif it.wasWorn then
                    card.sub:SetText("|cFF68EB9A★ " .. L["曾佩戴"] .. "|r · " .. (it.catName or ""))
                elseif it.isCollected then
                    card.sub:SetText("|cFF74EB9B" .. L["已收藏"] .. "|r · " .. (it.sourceKey or ""))
                else
                    card.sub:SetText("|cFF8C8274" .. L["未收藏"] .. " · " .. (it.sourceKey or "") .. "|r")
                end

                local itRef = it
                card:SetScript("OnClick", function()
                    if IsShiftKeyDown and IsShiftKeyDown() and itRef.link and itRef.link ~= "" and AC.DeepData and AC.DeepData.TryInsertChatLink then
                        AC.DeepData.TryInsertChatLink(itRef.link)
                        return
                    end
                    if self._ctx and self._ctx.onPickItem then
                        self._ctx.onPickItem(self._slotId, itRef)
                        self:RefreshList()
                    end
                end)
                card:SetScript("OnEnter", function(s)
                    if GameTooltip then
                        GameTooltip:SetOwner(s, "ANCHOR_LEFT")
                        local okT = false
                        if itRef.link and itRef.link ~= "" then
                            okT = pcall(GameTooltip.SetHyperlink, GameTooltip, itRef.link)
                        elseif type(itRef.itemId) == "number" and itRef.itemId > 0 and type(GameTooltip.SetItemByID) == "function" then
                            okT = pcall(GameTooltip.SetItemByID, GameTooltip, itRef.itemId)
                        end
                        if not okT then
                            GameTooltip:SetText(itRef.name or "", qr, qg, qb)
                        end
                        GameTooltip:AddLine(" ")
                        GameTooltip:AddLine(L["左键立即放入该格子并在左侧 3D 实时试穿"], 0.54, 0.92, 0.86)
                        GameTooltip:Show()
                    end
                end)
                card:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
                card:Show()
            end
            self.gridScroll:SetContentHeight(math.max(10, rows * 57 + 6))
        end

        function d:OpenSlot(targetSlotId, ctxObj)
            self._slotId = targetSlotId
            self._ctx = ctxObj
            self._filter = self._filter or "all"
            self._subCatId = 0
            self._page = 1
            local sDef = Studio.SLOT_BY_ID[targetSlotId]
            local sName = sDef and L[sDef.short or sDef.name] or L["装备"]
            self.titleTxt:SetText(string.format(L["为「%s」挑选试穿装备"], sName))

            -- Anchor cleanly over the right side of ForeverTale so the 3D character on the left remains 100% VISIBLE!
            self:ClearAllPoints()
            if AC.uiFrame and AC.uiFrame:IsShown() then
                self:SetPoint("TOPRIGHT", AC.uiFrame, "TOPRIGHT", -10, -66)
            else
                self:SetPoint("CENTER", UIParent, "CENTER", 140, 0)
            end
            self:Show()
            if self.Raise then self:Raise() end
            self:RefreshList()
            if self._ctx and self._ctx.onSlotHighlighted then
                self._ctx.onSlotHighlighted(targetSlotId)
            end
        end

        d:SetScript("OnHide", function(self)
            if self._ctx and self._ctx.onSlotHighlighted then
                self._ctx.onSlotHighlighted(nil)
            end
        end)

        AC.studioPickerDialog = d
    end

    AC.studioPickerDialog:OpenSlot(slotId, studioCtx)
end

-- ============================================================================
-- 7. Main View Builder: VV.BuildOutfitStudioView(parent, ctx) — Full 854 x 600!
-- ============================================================================
local VV = AC.VisualViews
if VV then
    function VV.BuildOutfitStudioView(parent, ctx)
        local C = GetC()
        local Atlas = AC.AtlasData
        local v = CreateFrame("Frame", nil, parent)
        v:SetAllPoints(parent)

        local outfitSlots = {} -- [slotId] = itemObj
        local initialized = false
        local currentLabel = L["角色当前穿搭"]
        local activePickerSlot = nil
        local hideHead = false
        local hideCloak = false

        local drawerTab = "templates" -- "templates" | "saved"
        local tplSource = "sets" -- "sets" | "snapshots" | "near"
        local tplQuery = ""
        local tplPage = 1

        -- ====================================================================
        -- LEFT (502 x 600): Giant Interactive 3D DressUp Stage + 14 Clickable Slots
        -- ====================================================================
        local stageCard = C.CreateCard(v, 502, CONTENT_H, C.COLORS.borderGold)
        stageCard:SetPoint("TOPLEFT", 0, 0)
        C.ApplyBox(stageCard, { 0.058, 0.050, 0.042, 0.98 }, C.COLORS.borderGold, 1)

        local stHead = stageCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        stHead:SetPoint("TOPLEFT", 14, -11)
        stHead:SetText(L["★ 自由幻化试衣间"])
        stHead:SetTextColor(0.98, 0.84, 0.46)

        v.outfitBadge = stageCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        v.outfitBadge:SetPoint("TOPRIGHT", -14, -12)
        v.outfitBadge:SetTextColor(0.56, 0.90, 0.86)

        local bSyncCur = C.CreatePillButton(stageCard, L["同步当前穿搭"], 96, 23, function()
            outfitSlots = Studio.ReadCurrentPlayerOutfit(ctx.getCharKey())
            currentLabel = L["角色当前穿搭"]
            v:RefreshStageOnly()
        end)
        local bStrip = C.CreatePillButton(stageCard, L["全部脱下"], 74, 23, function()
            outfitSlots = {}
            currentLabel = L["空白搭配"]
            v:RefreshStageOnly()
        end)
        local bSaveSet = C.CreatePillButton(stageCard, L["★ 保存整套穿搭"], 114, 23, function()
            local defName = currentLabel ~= L["空白搭配"] and currentLabel ~= L["角色当前穿搭"]
                and (currentLabel .. L[" · 自定"]) or string.format(L["我的幻化 #%d"], #Studio.ListSavedOutfits() + 1)
            ShowSaveOutfitDialog(defName, outfitSlots, function(saved)
                currentLabel = saved.name
                drawerTab = "saved"
                v.activeLookLbl:SetText(L["当前搭配："] .. (currentLabel or L["自定义穿搭"]))
                v:RefreshDrawerOnly()
            end)
        end, true)
        VV.LayoutPillRow({ bSyncCur, bStrip, bSaveSet }, 14, -34, 8)

        -- Central 3D Stage Box (374 x 456)
        local stageBox = CreateFrame("Frame", nil, stageCard)
        stageBox:SetPoint("TOPLEFT", 64, -68)
        stageBox:SetSize(374, 456)
        C.ApplyBox(stageBox, { 0.042, 0.038, 0.034, 0.97 }, { 0.42, 0.34, 0.21, 0.72 }, 1, { keepDark = true })

        local halo = stageBox:CreateTexture(nil, "BACKGROUND")
        halo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
        halo:SetSize(310, 310)
        halo:SetPoint("CENTER", 0, 8)
        halo:SetVertexColor(0.92, 0.72, 0.30, 0.24)

        v.studioModel = VV.CreateRotatableModel(stageBox, 362, 412, "DressUpModel")
        v.studioModel:SetPoint("CENTER", 0, -2)

        v.activeLookLbl = stageBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        v.activeLookLbl:SetPoint("TOPLEFT", 10, -8)
        v.activeLookLbl:SetWidth(220)
        v.activeLookLbl:SetJustifyH("LEFT")
        v.activeLookLbl:SetWordWrap(false)
        v.activeLookLbl:SetTextColor(0.98, 0.86, 0.54)

        local rotTip = stageBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rotTip:SetPoint("TOPRIGHT", -10, -8)
        rotTip:SetText(L["拖动 360° · 滚轮缩放"])
        rotTip:SetTextColor(0.62, 0.56, 0.46)

        local slotTip = stageBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        slotTip:SetPoint("BOTTOM", 0, 8)
        slotTip:SetText(L["左键点任意部位选装备 · 右键清空单件"])
        slotTip:SetTextColor(0.56, 0.86, 0.82)

        -- Picker interaction context
        local pickerCtx = {
            getCharKey = function() return ctx.getCharKey() end,
            getCurrentSlotItem = function(sid) return outfitSlots[sid] end,
            onPickItem = function(sid, item)
                local cloned = Studio.CloneSlotItem(item, sid)
                outfitSlots[sid] = cloned
                -- Equipping a 2H weapon clears off-hand cleanly to prevent clipping
                if sid == 16 and cloned.isTwoHand then
                    outfitSlots[17] = nil
                end
                v:RefreshStageOnly(sid, cloned)
            end,
            onClearSlot = function(sid)
                outfitSlots[sid] = nil
                v:RefreshStageOnly()
            end,
            onSlotHighlighted = function(sid)
                activePickerSlot = sid
                v:RefreshSlotFramesOnly()
            end,
        }

        -- Build all 14 Clickable Paperdoll Slots (Left 7 + Right 4 + Bottom 3)
        v.slotBtns = {}
        local function CreateStudioSlot(def, anchorParent, point, x, y)
            local btn = VV.CreatePaperdollSlot(anchorParent, 44)
            btn:SetPoint(point, x, y)
            btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            local sid = def.id
            local sLabel = L[def.short or def.name]
            btn:SetScript("OnClick", function(self, mouseBtn)
                if mouseBtn == "RightButton" then
                    outfitSlots[sid] = nil
                    v:RefreshStageOnly()
                    if AC.studioPickerDialog and AC.studioPickerDialog:IsShown() and AC.studioPickerDialog._slotId == sid then
                        AC.studioPickerDialog:RefreshList()
                    end
                    return
                end
                if IsShiftKeyDown and IsShiftKeyDown() and self._item and self._item.link and self._item.link ~= "" and AC.DeepData and AC.DeepData.TryInsertChatLink then
                    AC.DeepData.TryInsertChatLink(self._item.link)
                    return
                end
                ShowSlotEquipmentPicker(sid, pickerCtx)
            end)
            btn:SetScript("OnEnter", function(self)
                if AC.Motion and AC.Motion.SetHoverState then AC.Motion.SetHoverState(self, true) end
                if GameTooltip then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    if self._item then
                        local okT = false
                        if type(self._item.link) == "string" and self._item.link ~= "" then
                            okT = pcall(GameTooltip.SetHyperlink, GameTooltip, self._item.link)
                        elseif type(self._item.itemId) == "number" and self._item.itemId > 0 and type(GameTooltip.SetItemByID) == "function" then
                            okT = pcall(GameTooltip.SetItemByID, GameTooltip, self._item.itemId)
                        end
                        if not okT then
                            GameTooltip:SetText(self._item.name or sLabel, 0.96, 0.82, 0.46)
                        end
                        GameTooltip:AddLine(" ")
                    else
                        GameTooltip:SetText(sLabel, 0.96, 0.82, 0.46)
                    end
                    GameTooltip:AddLine(L["左键弹出装备库搜索替换 · 右键卸下此部位"], 0.54, 0.92, 0.86)
                    GameTooltip:Show()
                end
            end)
            btn:SetScript("OnLeave", function(self)
                if AC.Motion and AC.Motion.SetHoverState then AC.Motion.SetHoverState(self, false) end
                if GameTooltip then GameTooltip:Hide() end
            end)
            v.slotBtns[sid] = btn
        end

        for i, def in ipairs(Studio.LEFT_SLOTS) do
            CreateStudioSlot(def, stageCard, "TOPLEFT", 12, -70 - (i - 1) * 63)
        end
        for i, def in ipairs(Studio.RIGHT_SLOTS) do
            CreateStudioSlot(def, stageCard, "TOPRIGHT", -12, -70 - (i - 1) * 63)
        end
        for i, def in ipairs(Studio.WEAPON_SLOTS) do
            CreateStudioSlot(def, stageCard, "BOTTOMLEFT", 171 + (i - 1) * 58, 16)
        end

        -- Two quick hide toggles beneath the right 4 armor slots!
        v.hideHeadBtn = C.CreatePillButton(stageCard, L["隐头"], 44, 24, function()
            hideHead = not hideHead
            v:RefreshStageOnly()
        end)
        v.hideHeadBtn:SetPoint("TOPRIGHT", -12, -338)
        v.hideHeadBtn:SetWidth(44)

        v.hideCloakBtn = C.CreatePillButton(stageCard, L["隐披"], 44, 24, function()
            hideCloak = not hideCloak
            v:RefreshStageOnly()
        end)
        v.hideCloakBtn:SetPoint("TOPRIGHT", -12, -370)
        v.hideCloakBtn:SetWidth(44)

        -- ====================================================================
        -- RIGHT (340 x 600): Dual Drawer — 1-Click Set Templates & Saved Outfits
        -- ====================================================================
        local drawer = C.CreateCard(v, 340, CONTENT_H, C.COLORS.borderGold)
        drawer:SetPoint("TOPLEFT", 514, 0)

        local bTabTpl = C.CreatePillButton(drawer, L["★ 套装模板"], 114, 25, function()
            drawerTab = "templates"
            v:RefreshDrawerOnly()
        end, true)
        local bTabSav = C.CreatePillButton(drawer, L["我的穿搭方案"], 136, 25, function()
            drawerTab = "saved"
            v:RefreshDrawerOnly()
        end)
        VV.LayoutPillRow({ bTabTpl, bTabSav }, 12, -12, 8)
        v.bTabTpl, v.bTabSav = bTabTpl, bTabSav

        -- Drawer Host A: Set Templates (1-Click Try-On!)
        local tplHost = CreateFrame("Frame", nil, drawer)
        tplHost:SetPoint("TOPLEFT", 12, -44)
        tplHost:SetSize(316, 544)

        local tsSets = C.CreatePillButton(tplHost, L["经典套装"], 78, 22, function() tplSource = "sets";      tplPage = 1; v:RefreshDrawerOnly() end)
        local tsSnap = C.CreatePillButton(tplHost, L["历史快照"], 78, 22, function() tplSource = "snapshots"; tplPage = 1; v:RefreshDrawerOnly() end)
        local tsNear = C.CreatePillButton(tplHost, L["已收/近齐"], 82, 22, function() tplSource = "near";      tplPage = 1; v:RefreshDrawerOnly() end)
        VV.LayoutPillRow({ tsSets, tsSnap, tsNear }, 0, 0, 6)
        local tplSrcBtns = { sets = tsSets, snapshots = tsSnap, near = tsNear }

        local tSearch = CreateFrame("EditBox", nil, tplHost)
        tSearch:SetPoint("TOPLEFT", 0, -30)
        tSearch:SetSize(262, 24)
        tSearch:SetAutoFocus(false)
        tSearch:SetFontObject(GameFontHighlightSmall)
        tSearch:SetTextInsets(8, 8, 0, 0)
        C.ApplyBox(tSearch, { 0.04, 0.036, 0.030, 0.98 }, { 0.48, 0.38, 0.22, 0.85 }, 1)

        local tPlace = tSearch:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tPlace:SetPoint("LEFT", 8, 0)
        tPlace:SetText(L["搜索套装名称一键试衣..."])
        tPlace:SetTextColor(0.48, 0.44, 0.38)

        local tClear = C.CreatePillButton(tplHost, L["清空"], 48, 24, function()
            tSearch:SetText("")
            tplQuery = ""
            tplPage = 1
            v:RefreshDrawerOnly()
        end)
        tClear:SetPoint("LEFT", tSearch, "RIGHT", 6, 0)

        local tplSearchSeq = 0
        tSearch:SetScript("OnTextChanged", function(self)
            local tx = self:GetText() or ""
            tPlace:SetShown(tx == "")
            tplQuery = tx
            tplPage = 1
            tplSearchSeq = tplSearchSeq + 1
            local mySeq = tplSearchSeq
            if C_Timer and type(C_Timer.After) == "function" then
                C_Timer.After(0.18, function()
                    if mySeq == tplSearchSeq and v:IsShown() then
                        v:RefreshDrawerOnly()
                    end
                end)
            else
                v:RefreshDrawerOnly()
            end
        end)
        tSearch:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        tSearch:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

        v.tplScroll = C.CreateScrollArea(tplHost, 316, 444)
        v.tplScroll:SetPoint("TOPLEFT", 0, -62)
        v.tplPool = {}
        v.tplEmpty = nil

        local tplPrev = C.CreatePillButton(tplHost, "<", 26, 22, function()
            if tplPage > 1 then tplPage = tplPage - 1; v:RefreshDrawerOnly() end
        end)
        tplPrev:SetPoint("BOTTOMLEFT", 0, 6)
        v.tplPageTxt = tplHost:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        v.tplPageTxt:SetPoint("LEFT", tplPrev, "RIGHT", 10, 0)
        v.tplPageTxt:SetTextColor(0.92, 0.80, 0.48)
        local tplNext = C.CreatePillButton(tplHost, ">", 26, 22, function()
            if tplPage < (v._tplMaxPages or 1) then tplPage = tplPage + 1; v:RefreshDrawerOnly() end
        end)
        tplNext:SetPoint("LEFT", v.tplPageTxt, "RIGHT", 10, 0)

        v.tplTotalTxt = tplHost:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        v.tplTotalTxt:SetPoint("BOTTOMRIGHT", 0, 11)
        v.tplTotalTxt:SetTextColor(0.62, 0.58, 0.50)

        -- Drawer Host B: Saved Custom Outfits
        local savHost = CreateFrame("Frame", nil, drawer)
        savHost:SetPoint("TOPLEFT", 12, -44)
        savHost:SetSize(316, 544)
        savHost:Hide()

        local savCta = C.CreatePillButton(savHost, L["★ 将当前试衣间搭配保存为新方案"], 316, 28, function()
            local defName = string.format(L["我的幻化 #%d"], #Studio.ListSavedOutfits() + 1)
            ShowSaveOutfitDialog(defName, outfitSlots, function(saved)
                currentLabel = saved.name
                v:Refresh()
            end)
        end, true)
        savCta:SetPoint("TOPLEFT", 0, 0)
        savCta:SetWidth(316)

        local savHint = savHost:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        savHint:SetPoint("TOPLEFT", 2, -34)
        savHint:SetWidth(312)
        savHint:SetJustifyH("LEFT")
        savHint:SetText(L["战网全角色共享 · 点「换上」立即穿到 3D 模特，可随时微调覆盖"])
        savHint:SetTextColor(0.62, 0.58, 0.50)

        v.savScroll = C.CreateScrollArea(savHost, 316, 484)
        v.savScroll:SetPoint("TOPLEFT", 0, -56)
        v.savPool = {}
        v.savEmpty = nil

        function v:RefreshSlotFramesOnly()
            for _, def in ipairs(Studio.ALL_SLOTS) do
                local btn = self.slotBtns[def.id]
                if btn then
                    local it = outfitSlots[def.id]
                    local isSel = (activePickerSlot == def.id)
                    btn:SetSlotItem(def.id, L[def.short or def.name], it, false, nil, isSel)
                    if (def.id == 1 and hideHead) or (def.id == 15 and hideCloak) then
                        btn.icon:SetAlpha(0.28)
                    else
                        btn.icon:SetAlpha(1.0)
                    end
                end
            end
        end

        function v:OpenSlotPicker(slotId)
            ShowSlotEquipmentPicker(slotId, pickerCtx)
        end

        function v:ApplyTemplate(tpl)
            if not tpl or type(tpl.slots) ~= "table" then return end
            outfitSlots = {}
            for sid, it in pairs(tpl.slots) do
                outfitSlots[sid] = Studio.CloneSlotItem(it, sid)
            end
            currentLabel = tpl.name or L["套装试穿"]
            self:Refresh()
        end

        function v:GetCurrentSlots()
            return outfitSlots
        end

        function v:RefreshStageOnly(changedSlotId, changedItem)
            self:RefreshSlotFramesOnly()
            self.hideHeadBtn:SetActive(hideHead)
            self.hideCloakBtn:SetActive(hideCloak)

            local totPieces, colPieces = Studio.CountOutfitCollection(outfitSlots)
            self.outfitBadge:SetText(string.format(L["已搭 %d/14 件 · 已收 %d 件"], totPieces, colPieces))
            self.activeLookLbl:SetText(L["当前搭配："] .. (currentLabel or L["自定义穿搭"]))

            if not self.studioModel:IsShown() then
                self.studioModel:Show()
            end
            if changedSlotId and Studio.ApplySingleSlotToModel then
                Studio.ApplySingleSlotToModel(self.studioModel, changedSlotId, changedItem, outfitSlots, hideHead, hideCloak)
                if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_equip") end
            else
                Studio.ApplyOutfitToModel(self.studioModel, outfitSlots, hideHead, hideCloak)
            end
        end

        function v:RefreshDrawerOnly()
            local charKey = ctx.getCharKey()
            local savedList = Studio.ListSavedOutfits()
            self.bTabTpl:SetActive(drawerTab == "templates")
            self.bTabSav:SetActive(drawerTab == "saved")
            self.bTabSav.label:SetText(string.format(L["我的穿搭 (%d)"], #savedList))
            tplHost:SetShown(drawerTab == "templates")
            savHost:SetShown(drawerTab == "saved")

            if drawerTab == "templates" then
                for k, btn in pairs(tplSrcBtns) do btn:SetActive(tplSource == k) end
                local sets, snaps = Studio.GetSetTemplates(charKey, false)
                local rawList = (tplSource == "snapshots") and snaps or sets
                local q = (tplQuery or ""):match("^%s*(.-)%s*$"):lower()
                local filtered = {}
                for _, t in ipairs(rawList) do
                    local okSrc = (tplSource ~= "near") or ((t.collected or 0) > 0 and (t.missing or 0) <= 3)
                    local okQ = (q == "") or ((t.name or ""):lower():find(q, 1, true) ~= nil) or ((t.label or ""):lower():find(q, 1, true) ~= nil)
                    if okSrc and okQ then
                        filtered[#filtered + 1] = t
                    end
                end

                local perPage = 10
                local maxPages = math.max(1, math.ceil(#filtered / perPage))
                self._tplMaxPages = maxPages
                if tplPage > maxPages then tplPage = maxPages end
                self.tplPageTxt:SetText(string.format("%d / %d", tplPage, maxPages))
                self.tplTotalTxt:SetText(string.format(L["共 %d 套模板"], #filtered))

                ClearPool(self.tplPool)
                if self.tplEmpty then self.tplEmpty:Hide() end

                if #filtered == 0 then
                    if not self.tplEmpty then
                        local ef = CreateFrame("Frame", nil, self.tplScroll.content)
                        ef:SetSize(294, 108)
                        C.ApplyBox(ef, { 0.065, 0.058, 0.050, 0.92 }, { 0.36, 0.30, 0.20, 0.65 }, 1)
                        ef.txt = ef:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        ef.txt:SetPoint("CENTER", 0, 0)
                        ef.txt:SetWidth(272)
                        ef.txt:SetJustifyH("CENTER")
                        ef.txt:SetSpacing(4)
                        ef.txt:SetTextColor(0.72, 0.66, 0.56)
                        self.tplEmpty = ef
                    end
                    self.tplEmpty:ClearAllPoints()
                    self.tplEmpty:SetPoint("TOPLEFT", 0, -8)
                    self.tplEmpty.txt:SetText(tplSource == "sets"
                        and L["当前条件下暂无匹配套装模板。\n可切换至「历史快照」一键载入你的 Lv.1-60 成长穿搭！"]
                        or L["暂无匹配模板，试试切换上方分类或清空搜索关键词。"])
                    self.tplEmpty:Show()
                    self.tplScroll:SetContentHeight(124)
                else
                    local startIdx = (tplPage - 1) * perPage
                    local shown = math.min(perPage, #filtered - startIdx)
                    local ty = 0
                    for idx = 1, shown do
                        local tpl = filtered[startIdx + idx]
                        local card = self.tplPool[idx]
                        if not card then
                            card = CreateFrame("Frame", nil, self.tplScroll.content)
                            card:SetSize(294, 82)
                            C.ApplyBox(card, { 0.075, 0.066, 0.055, 0.94 }, { 0.44, 0.35, 0.22, 0.72 }, 1)

                            card.nm = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                            card.nm:SetPoint("TOPLEFT", 9, -8)
                            card.nm:SetWidth(198)
                            card.nm:SetJustifyH("LEFT")
                            card.nm:SetWordWrap(false)
                            card.nm:SetTextColor(0.98, 0.86, 0.54)

                            card.stat = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                            card.stat:SetPoint("TOPRIGHT", -9, -9)
                            card.stat:SetTextColor(0.56, 0.90, 0.84)

                            card.sub = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                            card.sub:SetPoint("TOPLEFT", 9, -27)
                            card.sub:SetWidth(276)
                            card.sub:SetJustifyH("LEFT")
                            card.sub:SetWordWrap(false)
                            card.sub:SetTextColor(0.64, 0.58, 0.48)

                            card.icons = {}
                            for k = 1, 7 do
                                local ib = CreateFrame("Button", nil, card)
                                ib:SetSize(22, 22)
                                ib:SetPoint("BOTTOMLEFT", 9 + (k - 1) * 26, 9)
                                ib.tex = ib:CreateTexture(nil, "ARTWORK")
                                ib.tex:SetAllPoints(ib)
                                ib.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                                card.icons[k] = ib
                            end

                            card.tryBtn = C.CreatePillButton(card, L["一键试衣"], 76, 24, function() end, true)
                            card.tryBtn:SetPoint("BOTTOMRIGHT", -9, 8)
                            self.tplPool[idx] = card
                        end

                        card:ClearAllPoints()
                        card:SetPoint("TOPLEFT", 0, -ty)
                        card.nm:SetText(tpl.name or "")
                        card.stat:SetText(string.format("%d / %d", tpl.collected or 0, tpl.total or 0))
                        card.sub:SetText(tpl.label or L["经典套装"])
                        card:SetBackdropBorderColor(currentLabel == tpl.name and 0.98 or 0.44, currentLabel == tpl.name and 0.84 or 0.35, currentLabel == tpl.name and 0.38 or 0.22, currentLabel == tpl.name and 1.0 or 0.72)

                        local pcs = tpl.pieces or {}
                        for k = 1, 7 do
                            local ib = card.icons[k]
                            local pc = pcs[k]
                            if pc then
                                ib.tex:SetTexture(pc.icon or "Interface\\Icons\\INV_Chest_Plate06")
                                if type(ib.tex.SetDesaturated) == "function" then
                                    ib.tex:SetDesaturated(not pc.isCollected)
                                end
                                ib.tex:SetAlpha(pc.isCollected and 1.0 or 0.48)
                                local pcRef = pc
                                ib:SetScript("OnEnter", function(s)
                                    if GameTooltip then
                                        GameTooltip:SetOwner(s, "ANCHOR_LEFT")
                                        if pcRef.link and pcRef.link ~= "" then
                                            local okH = pcall(GameTooltip.SetHyperlink, GameTooltip, pcRef.link)
                                            if not okH then GameTooltip:SetText(pcRef.name or "", 0.96, 0.84, 0.50) end
                                        else
                                            GameTooltip:SetText(pcRef.name or "", 0.96, 0.84, 0.50)
                                        end
                                        GameTooltip:Show()
                                    end
                                end)
                                ib:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
                                ib:Show()
                            else
                                ib:Hide()
                            end
                        end

                        local tplRef = tpl
                        card.tryBtn:SetScript("OnClick", function()
                            v:ApplyTemplate(tplRef)
                            AC.Print(string.format(L["已一键换上模板「%s」，点击左侧任意部位可继续自由混搭！"], tplRef.name or ""))
                        end)
                        card:Show()
                        ty = ty + 88
                    end
                    self.tplScroll:SetContentHeight(math.max(10, ty))
                end
            else
                -- Render Saved Custom Outfits
                ClearPool(self.savPool)
                if self.savEmpty then self.savEmpty:Hide() end

                if #savedList == 0 then
                    if not self.savEmpty then
                        local ef = CreateFrame("Frame", nil, self.savScroll.content)
                        ef:SetSize(294, 118)
                        C.ApplyBox(ef, { 0.065, 0.058, 0.050, 0.92 }, { 0.36, 0.30, 0.20, 0.65 }, 1)
                        ef.txt = ef:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        ef.txt:SetPoint("CENTER", 0, 0)
                        ef.txt:SetWidth(272)
                        ef.txt:SetJustifyH("CENTER")
                        ef.txt:SetSpacing(4)
                        ef.txt:SetTextColor(0.72, 0.66, 0.56)
                        self.savEmpty = ef
                    end
                    self.savEmpty:ClearAllPoints()
                    self.savEmpty:SetPoint("TOPLEFT", 0, -10)
                    self.savEmpty.txt:SetText(L["尚未保存任何自定义幻化方案。\n在左侧逐部位挑选装备或先套用经典套装微调，\n满意后点上方「★ 保存」永久收藏！"])
                    self.savEmpty:Show()
                    self.savScroll:SetContentHeight(134)
                else
                    local sy = 0
                    for idx, rec in ipairs(savedList) do
                        local card = self.savPool[idx]
                        if not card then
                            card = CreateFrame("Frame", nil, self.savScroll.content)
                            card:SetSize(294, 88)
                            C.ApplyBox(card, { 0.078, 0.068, 0.056, 0.95 }, { 0.48, 0.38, 0.22, 0.78 }, 1)

                            card.nm = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                            card.nm:SetPoint("TOPLEFT", 9, -8)
                            card.nm:SetWidth(196)
                            card.nm:SetJustifyH("LEFT")
                            card.nm:SetWordWrap(false)
                            card.nm:SetTextColor(0.98, 0.86, 0.54)

                            card.meta = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                            card.meta:SetPoint("TOPRIGHT", -9, -9)
                            card.meta:SetTextColor(0.56, 0.90, 0.84)

                            card.icons = {}
                            for k = 1, 6 do
                                local ib = CreateFrame("Button", nil, card)
                                ib:SetSize(22, 22)
                                ib:SetPoint("TOPLEFT", 9 + (k - 1) * 26, -30)
                                ib.tex = ib:CreateTexture(nil, "ARTWORK")
                                ib.tex:SetAllPoints(ib)
                                ib.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                                card.icons[k] = ib
                            end

                            card.loadBtn = C.CreatePillButton(card, L["一键换上"], 74, 22, function() end, true)
                            card.loadBtn:SetPoint("BOTTOMLEFT", 9, 8)
                            card.ovBtn = C.CreatePillButton(card, L["覆盖更新"], 68, 22, function() end)
                            card.ovBtn:SetPoint("LEFT", card.loadBtn, "RIGHT", 6, 0)
                            card.delBtn = C.CreatePillButton(card, L["删除"], 46, 22, function() end)
                            card.delBtn:SetPoint("BOTTOMRIGHT", -9, 8)

                            self.savPool[idx] = card
                        end

                        card:ClearAllPoints()
                        card:SetPoint("TOPLEFT", 0, -sy)
                        local tot, col = Studio.CountOutfitCollection(rec.slots)
                        card.nm:SetText(rec.name or "")
                        card.meta:SetText(string.format(L["%d件 · 已收%d"], tot, col))

                        local iconItems = {}
                        for _, sid in ipairs({ 1, 3, 5, 7, 16, 17, 15, 10, 6, 8 }) do
                            if rec.slots and rec.slots[sid] then
                                table.insert(iconItems, rec.slots[sid])
                            end
                        end
                        for k = 1, 6 do
                            local ib = card.icons[k]
                            local it = iconItems[k]
                            if it then
                                ib.tex:SetTexture(it.icon or "Interface\\Icons\\INV_Chest_Plate06")
                                local itRef = it
                                ib:SetScript("OnEnter", function(s)
                                    if GameTooltip then
                                        GameTooltip:SetOwner(s, "ANCHOR_LEFT")
                                        if itRef.link and itRef.link ~= "" then
                                            local okH = pcall(GameTooltip.SetHyperlink, GameTooltip, itRef.link)
                                            if not okH then GameTooltip:SetText(itRef.name or "", 0.96, 0.84, 0.50) end
                                        else
                                            GameTooltip:SetText(itRef.name or "", 0.96, 0.84, 0.50)
                                        end
                                        GameTooltip:Show()
                                    end
                                end)
                                ib:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
                                ib:Show()
                            else
                                ib:Hide()
                            end
                        end

                        local recRef = rec
                        card.loadBtn:SetScript("OnClick", function()
                            v:ApplyTemplate(recRef)
                            AC.Print(string.format(L["已换上已存幻化方案「%s」。"], recRef.name or ""))
                        end)
                        card.ovBtn:SetScript("OnClick", function()
                            local okO, err = Studio.SaveOutfit(recRef.name, outfitSlots, recRef.id)
                            if okO then
                                AC.Print(string.format(L["已用当前试衣间搭配覆盖更新「%s」。"], recRef.name or ""))
                                v:RefreshDrawerOnly()
                            elseif err then
                                AC.Print(err)
                            end
                        end)
                        card.delBtn:SetScript("OnClick", function()
                            Studio.DeleteOutfit(recRef.id)
                            AC.Print(string.format(L["已删除幻化方案「%s」。"], recRef.name or ""))
                            v:RefreshDrawerOnly()
                        end)
                        card:Show()
                        sy = sy + 94
                    end
                    self.savScroll:SetContentHeight(math.max(10, sy))
                end
            end
        end

        function v:Refresh(isHeartbeat)
            local charKey = ctx.getCharKey()
            -- Heartbeat 15s ticker never alters Transmog Studio state: skip completely for 0 CPU & 0 3D flicker!
            if isHeartbeat and initialized and self._lastCharKey == charKey
                and self.studioModel and self.studioModel._unitBound and self.studioModel:IsShown() then
                return
            end
            self._lastCharKey = charKey
            if not initialized then
                initialized = true
                outfitSlots = Studio.ReadCurrentPlayerOutfit(charKey)
            end
            self:RefreshStageOnly()
            self:RefreshDrawerOnly()
        end

        v:SetScript("OnHide", function(self)
            if self.studioModel then
                self.studioModel._unitBound = false
                self.studioModel._appliedSig = nil
                self.studioModel:Hide()
            end
            if AC.studioPickerDialog and AC.studioPickerDialog:IsShown() then
                AC.studioPickerDialog:Hide()
            end
        end)

        return v
    end
end

