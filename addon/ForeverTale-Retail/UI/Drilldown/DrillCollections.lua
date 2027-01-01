-- ForeverTale: Level-2 & Level-3 Drilldown Pages for Collections & Grudge
-- Craftsmanship pass:
--   * Cropped quality-bordered item/mount/pet/toy icons on every row & slot card
--   * Native Blizzard GameTooltip (SetHyperlink / SetItemByID / SetSpellByID / SetToyByItemID) everywhere
--   * Working Dressing Room previews (single piece, full transmog set, 3D mount) raised above ForeverTale
--   * Inline search boxes (Mounts / Toys), class filter (Transmog), pagination (Pets), tracking (Trading Post)
--   * Zero missing glyphs (Blizzard native ReadyCheck-Ready texture instead of broken U+2713)

local _, AT = ...
local L = AT.L
local UI = AT.UI

local PET_RARITY_LABELS = {
    [1] = "粗糙", [2] = "普通", [3] = "优秀", [4] = "精良", [5] = "史诗", [6] = "传说",
}
local PET_RARITY_COLORS = {
    [1] = { 0.62, 0.62, 0.62 },
    [2] = { 0.94, 0.92, 0.86 },
    [3] = { 0.14, 0.90, 0.20 },
    [4] = { 0.24, 0.64, 1.00 },
    [5] = { 0.72, 0.36, 0.98 },
    [6] = { 1.00, 0.52, 0.12 },
}

-- ============================================================================
-- DRILLDOWN 1: 坐骑图鉴分析 (mounts)
-- ============================================================================
UI.RegisterDrilldown("mounts", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)
    p.filterMode = "drop_unowned" -- "drop_unowned" | "owned" | "fav" | "source"
    p.sourceFilter = nil
    p.searchQuery = ""
    p.page = 1
    p.selectedMount = nil

    p.crumb = UI.CreateBreadcrumbBar(p)

    -- Left Column: 6 Source Breakdown Bars + 3 Movement Mode Tiles
    local leftCard = Charts.CreateCard(p, 294, 536, Charts.COLORS.borderSubtle)
    leftCard:SetPoint("TOPLEFT", 0, -40)
    UI.AddCardHeader(leftCard, "按获取来源拆解", "点击筛选")

    p.srcBars = {}
    for i = 1, 6 do
        local row = Charts.CreateHorizontalBarRow(leftCard, 274, false)
        row:SetPoint("TOPLEFT", 10, -38 - (i - 1) * 46)
        row:SetScript("OnClick", function(s)
            if s._sourceKey then
                p.filterMode = "source"
                p.sourceFilter = s._sourceKey
                p.page = 1
                p.selectedMount = nil
                p:Refresh(AT.GetCharacter())
            end
        end)
        p.srcBars[i] = row
    end

    p.resetSrcBtn = Charts.CreatePillButton(leftCard, "显示全部来源", 96, 20, function()
        p.filterMode = "drop_unowned"
        p.sourceFilter = nil
        p.page = 1
        p.selectedMount = nil
        p:Refresh(AT.GetCharacter())
    end)
    p.resetSrcBtn:SetPoint("TOPRIGHT", -10, -320)
    p.resetSrcBtn:Hide()

    local mHdr = leftCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    mHdr:SetPoint("TOPLEFT", 10, -352)
    mHdr:SetText("已收集坐骑移动形态")
    mHdr:SetTextColor(0.94, 0.80, 0.48)

    p.moveBoxes = {}
    local mTitles = { "驭空术飞行", "地面坐骑", "水下/两栖" }
    local mColors = { Charts.COLORS.textTeal, Charts.COLORS.textGold, Charts.COLORS.textBlue }
    for i = 1, 3 do
        local mb = Charts.CreateCard(leftCard, 86, 72, Charts.COLORS.borderSubtle)
        mb:SetPoint("TOPLEFT", 10 + (i - 1) * 94, -378)
        mb.t = mb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        mb.t:SetPoint("TOP", 0, -8)
        mb.t:SetText(mTitles[i])
        mb.t:SetTextColor(0.62, 0.56, 0.48)
        mb.v = mb:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        mb.v:SetPoint("CENTER", 0, -1)
        mb.v:SetTextColor(mColors[i][1], mColors[i][2], mColors[i][3])
        mb.s = mb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        mb.s:SetPoint("BOTTOM", 0, 6)
        mb.s:SetTextColor(0.56, 0.50, 0.42)
        p.moveBoxes[i] = mb
    end

    p.mountTip = leftCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.mountTip:SetPoint("BOTTOMLEFT", 10, 14)
    p.mountTip:SetWidth(274)
    p.mountTip:SetJustifyH("LEFT")
    p.mountTip:SetWordWrap(true)
    p.mountTip:SetText("悬停任意坐骑查看原生技能说明；选中后支持直接召唤、3D 试衣间赏鉴或一键加入怨念账本。")
    p.mountTip:SetTextColor(0.56, 0.50, 0.42)

    -- Right Column: Search + Filter Pills + Paginated Mount List + Level-3 Action Drawer
    local rightCard = Charts.CreateCard(p, 400, 536, Charts.COLORS.borderGold)
    rightCard:SetPoint("TOPLEFT", 302, -40)

    p.fDrop = Charts.CreatePillButton(rightCard, "未收·掉落", 76, 22, function()
        p.filterMode = "drop_unowned"; p.sourceFilter = nil; p.page = 1; p.selectedMount = nil; p:Refresh(AT.GetCharacter())
    end)
    p.fDrop:SetPoint("TOPLEFT", 10, -10)

    p.fOwned = Charts.CreatePillButton(rightCard, "已收集", 58, 22, function()
        p.filterMode = "owned"; p.sourceFilter = nil; p.page = 1; p.selectedMount = nil; p:Refresh(AT.GetCharacter())
    end)
    p.fOwned:SetPoint("LEFT", p.fDrop, "RIGHT", 4, 0)

    p.fFav = Charts.CreatePillButton(rightCard, "偏好", 46, 22, function()
        p.filterMode = "fav"; p.sourceFilter = nil; p.page = 1; p.selectedMount = nil; p:Refresh(AT.GetCharacter())
    end)
    p.fFav:SetPoint("LEFT", p.fOwned, "RIGHT", 4, 0)

    p.searchBox = Charts.CreateSearchBox(rightCard, 108, 22, "搜索坐骑...", function(txt)
        p.searchQuery = txt
        p.page = 1
        p.selectedMount = nil
        p:Refresh(AT.GetCharacter())
    end)
    p.searchBox:SetPoint("LEFT", p.fFav, "RIGHT", 6, 0)

    p.prevBtn = Charts.CreatePillButton(rightCard, "<", 22, 22, function()
        if p.page > 1 then p.page = p.page - 1; p:Refresh(AT.GetCharacter()) end
    end)
    p.prevBtn:SetPoint("TOPRIGHT", -60, -10)
    p.pageTxt = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.pageTxt:SetPoint("LEFT", p.prevBtn, "RIGHT", 2, 0)
    p.pageTxt:SetWidth(30)
    p.pageTxt:SetJustifyH("CENTER")
    p.nextBtn = Charts.CreatePillButton(rightCard, ">", 22, 22, function()
        p.page = p.page + 1; p:Refresh(AT.GetCharacter())
    end)
    p.nextBtn:SetPoint("TOPRIGHT", -8, -10)

    p.mRows = {}
    for i = 1, 6 do
        local row = CreateFrame("Button", nil, rightCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(380, 48)
        row:SetPoint("TOPLEFT", 10, -40 - (i - 1) * 53)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.icoSlot = Charts.CreateIconSlot(row, 34)
        row.icoSlot:SetPoint("LEFT", 7, 0)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 48, -7)
        row.name:SetWidth(246)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.src = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.src:SetPoint("BOTTOMLEFT", 48, 6)
        row.src:SetWidth(246)
        row.src:SetJustifyH("LEFT")
        row.src:SetWordWrap(false)
        row.src:SetTextColor(0.62, 0.56, 0.48)

        row.actBtn = Charts.CreatePillButton(row, "+怨念", 68, 22, function()
            if not row._mount then return end
            if row._mount.owned then
                AT.Grudge.SummonMount(row._mount.mountID)
            else
                AT.Grudge.TrackMountAsGrudge(row._mount)
                AT.Print("已加入怨念账本：" .. row._mount.name)
                p:Refresh(AT.GetCharacter())
            end
        end)
        row.actBtn:SetPoint("RIGHT", -8, 0)

        row:SetScript("OnEnter", function(s)
            if not s._mount then return end
            s:SetBackdropBorderColor(0.95, 0.78, 0.36, 1)
            local m = s._mount
            local extra = {
                { m.owned and "状态：已收集" or "状态：尚未收集", m.owned and 0.43 or 0.96, m.owned and 0.90 or 0.80, m.owned and 0.60 or 0.42 },
            }
            if m.sourceText and m.sourceText ~= "" then
                table.insert(extra, { "出处：" .. m.sourceText, 0.84, 0.78, 0.68 })
            end
            table.insert(extra, { "左键：查看详情  |  Ctrl+左键：3D 试衣间预览", 0.45, 0.89, 0.85 })
            UI.ShowSpellTooltip(s, m.spellID, extra, "ANCHOR_RIGHT")
        end)
        row:SetScript("OnLeave", function(s)
            if GameTooltip then GameTooltip:Hide() end
            local isSel = p.selectedMount and s._mount and p.selectedMount.mountID == s._mount.mountID
            s:SetBackdropBorderColor(isSel and 0.95 or 0.34, isSel and 0.77 or 0.28, isSel and 0.36 or 0.20, 0.92)
        end)
        row:SetScript("OnClick", function(s)
            if not s._mount then return end
            if type(IsControlKeyDown) == "function" and IsControlKeyDown() then
                UI.PreviewMount(s._mount.mountID)
                return
            end
            if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                AT.Grudge.LinkMount(s._mount.spellID)
                return
            end
            p.selectedMount = s._mount
            p:Refresh(AT.GetCharacter())
        end)
        p.mRows[i] = row
    end

    p.emptyTxt = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.emptyTxt:SetPoint("CENTER", 0, 60)
    p.emptyTxt:SetText("当前筛选条件下暂无匹配坐骑")
    p.emptyTxt:SetTextColor(0.58, 0.52, 0.44)

    -- Level-3 Selected Mount Action Drawer
    local l3 = Charts.CreateCard(rightCard, 380, 156, Charts.COLORS.borderBright)
    l3:SetPoint("BOTTOMLEFT", 10, 10)
    l3:SetBackdropColor(0.11, 0.09, 0.07, 0.98)

    p.l3Ico = Charts.CreateIconSlot(l3, 42)
    p.l3Ico:SetPoint("TOPLEFT", 10, -10)

    p.l3Title = l3:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    p.l3Title:SetPoint("TOPLEFT", 60, -11)
    p.l3Title:SetWidth(232)
    p.l3Title:SetJustifyH("LEFT")
    p.l3Title:SetWordWrap(false)
    p.l3Title:SetTextColor(1, 0.87, 0.54)

    p.l3Status = l3:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.l3Status:SetPoint("TOPRIGHT", -10, -12)
    p.l3Status:SetTextColor(0.45, 0.90, 0.61)

    p.l3Src = l3:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.l3Src:SetPoint("TOPLEFT", 60, -32)
    p.l3Src:SetWidth(310)
    p.l3Src:SetJustifyH("LEFT")
    p.l3Src:SetWordWrap(false)
    p.l3Src:SetTextColor(0.48, 0.88, 0.84)

    p.l3Desc = l3:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.l3Desc:SetPoint("TOPLEFT", 10, -58)
    p.l3Desc:SetWidth(360)
    p.l3Desc:SetJustifyH("LEFT")
    p.l3Desc:SetWordWrap(true)
    p.l3Desc:SetTextColor(0.80, 0.75, 0.66)

    p.l3BtnMain = Charts.CreatePillButton(l3, "★ 加入怨念账本", 132, 26, function()
        if not p.selectedMount then return end
        if p.selectedMount.owned then
            AT.Grudge.SummonMount(p.selectedMount.mountID)
        else
            AT.Grudge.TrackMountAsGrudge(p.selectedMount)
            AT.Print("已加入怨念账本：" .. p.selectedMount.name)
            p:Refresh(AT.GetCharacter())
        end
    end, true)
    p.l3BtnMain:SetPoint("BOTTOMLEFT", 10, 10)

    p.l3BtnPreview = Charts.CreatePillButton(l3, "试衣间预览", 102, 26, function()
        if p.selectedMount then
            if not UI.PreviewMount(p.selectedMount.mountID) then
                AT.Print("当前场景暂不支持打开坐骑试衣间。")
            end
        end
    end)
    p.l3BtnPreview:SetPoint("LEFT", p.l3BtnMain, "RIGHT", 6, 0)

    p.l3BtnLink = Charts.CreatePillButton(l3, "发聊天链接", 102, 26, function()
        if p.selectedMount then AT.Grudge.LinkMount(p.selectedMount.spellID) end
    end)
    p.l3BtnLink:SetPoint("LEFT", p.l3BtnPreview, "RIGHT", 6, 0)

    function p:Refresh()
        local data = AT.Grudge.GetMountBreakdown()
        local pct = data.total > 0 and (data.owned / data.total * 100) or 0
        self.crumb:SetBreadcrumb("藏品与怨念", "坐骑图鉴分析",
            string.format("已收集 %d / %d (%.1f%%)", data.owned, data.total, pct))

        for i = 1, 6 do
            local sb = data.sources[i]
            local row = self.srcBars[i]
            if sb then
                row._sourceKey = sb.key
                local spct = sb.total > 0 and math.floor((sb.owned / sb.total) * 100) or 0
                local prefix = (self.filterMode == "source" and self.sourceFilter == sb.key) and "★ " or ""
                row:SetRow(prefix .. sb.label, string.format("%d/%d (%d%%)", sb.owned, sb.total, spct),
                    sb.owned / math.max(1, sb.total), sb.accent, nil,
                    sb.label, { string.format("已收集 %d / %d (%d%%)", sb.owned, sb.total, spct), "点击右侧按该来源筛选坐骑" })
                row:Show()
            else
                row:Hide()
            end
        end

        local totOwned = math.max(1, data.owned)
        local moves = { data.movement.flying, data.movement.ground, data.movement.aquatic }
        for i = 1, 3 do
            self.moveBoxes[i].v:SetText(tostring(moves[i] or 0))
            self.moveBoxes[i].s:SetText(string.format("占比 %d%%", math.floor(((moves[i] or 0) / totOwned) * 100)))
        end

        self.resetSrcBtn:SetShown(self.filterMode == "source")
        self.fDrop:SetActive(self.filterMode == "drop_unowned")
        self.fOwned:SetActive(self.filterMode == "owned")
        self.fFav:SetActive(self.filterMode == "fav")

        local q = (self.searchQuery or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        local filtered = {}
        for _, m in ipairs(data.items) do
            local match = false
            if q ~= "" then
                local nmL = (m.name or ""):lower()
                local srcL = (m.sourceText or ""):lower()
                match = (nmL:find(q, 1, true) ~= nil) or (srcL:find(q, 1, true) ~= nil)
            elseif self.filterMode == "drop_unowned" then
                match = (not m.owned) and (m.sourceKey == "drop")
            elseif self.filterMode == "owned" then
                match = m.owned
            elseif self.filterMode == "fav" then
                match = m.owned and m.favorite
            elseif self.filterMode == "source" then
                match = (m.sourceKey == self.sourceFilter)
            end
            if match then table.insert(filtered, m) end
        end

        local perPage = 6
        local maxPage = math.max(1, math.ceil(#filtered / perPage))
        if self.page > maxPage then self.page = maxPage end
        self.pageTxt:SetText(string.format("%d/%d", self.page, maxPage))
        self.emptyTxt:SetShown(#filtered == 0)

        local startIdx = (self.page - 1) * perPage + 1
        if not self.selectedMount and filtered[startIdx] then
            self.selectedMount = filtered[startIdx]
        end

        for i = 1, perPage do
            local row = self.mRows[i]
            local m = filtered[startIdx + i - 1]
            if m then
                row._mount = m
                local isSel = self.selectedMount and self.selectedMount.mountID == m.mountID
                row:SetBackdropColor(isSel and 0.18 or 0.08, isSel and 0.13 or 0.07, isSel and 0.07 or 0.06, 0.96)
                row:SetBackdropBorderColor(isSel and 0.95 or 0.34, isSel and 0.77 or 0.28, isSel and 0.36 or 0.20, 0.92)
                row.icoSlot:SetIcon(m.icon, m.owned and 4 or 3, m.owned and UI.CHECK_TEX or nil, false)
                row.name:SetText((m.favorite and "★ " or "") .. m.name)
                row.name:SetTextColor(isSel and 1 or (m.owned and 0.94 or 0.85), isSel and 0.87 or 0.88, isSel and 0.54 or 0.78)
                row.src:SetText(m.sourceText ~= "" and m.sourceText or "魔兽世界坐骑藏品")
                if m.owned then
                    row.actBtn.label:SetText("召唤")
                    row.actBtn:SetActive(false)
                elseif AT.Grudge.IsMountTracked(m.mountID, m.name) then
                    row.actBtn.label:SetText("追踪中")
                    row.actBtn:SetActive(true)
                else
                    row.actBtn.label:SetText("+怨念")
                    row.actBtn:SetActive(false)
                end
                row:Show()
            else
                row._mount = nil
                row:Hide()
            end
        end

        local sel = self.selectedMount
        if sel then
            self.l3Ico:SetIcon(sel.icon, sel.owned and 4 or 3, sel.owned and UI.CHECK_TEX or nil, false)
            self.l3Title:SetText("★ " .. sel.name)
            self.l3Status:SetText(sel.owned and (UI.CHECK_ICON .. " 已收集") or (AT.Grudge.IsMountTracked(sel.mountID, sel.name) and "追踪中" or "未收集"))
            self.l3Status:SetTextColor(sel.owned and 0.45 or 0.95, sel.owned and 0.90 or 0.80, sel.owned and 0.61 or 0.42)
            self.l3Src:SetText(sel.sourceText ~= "" and ("出处：" .. AT.TruncateUTF8(sel.sourceText, 24)) or "出处：详见暴雪坐骑日志")
            self.l3Desc:SetText(sel.desc ~= "" and AT.TruncateUTF8(sel.desc, 62) or "点击下方「试衣间预览」可在 3D 模型中赏鉴该坐骑。")
            self.l3BtnMain.label:SetText(sel.owned and "★ 召唤坐骑" or "★ 加入怨念账本")
        else
            self.l3Ico:SetIcon(132261, 1, nil, true)
            self.l3Title:SetText("点击上方坐骑查看详情")
            self.l3Status:SetText("")
            self.l3Src:SetText("")
            self.l3Desc:SetText("支持查看获取出处、3D 试衣间预览、已收集一键召唤或一键加入怨念账本。")
        end
    end

    return p
end)

-- ============================================================================
-- DRILLDOWN 2: 幻化衣橱与「差 1-2 件集齐」套装雷达 (transmog)
-- ============================================================================
UI.RegisterDrilldown("transmog", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)
    p.subMode = "near" -- "near" | "armor" | "weapons" | "allsets"
    p.onlyMyClass = false
    p.page = 1
    p.selectedSet = nil

    p.crumb = UI.CreateBreadcrumbBar(p)

    local tabs = {
        { key = "near",    lbl = "★ 差1-2件套装", w = 118 },
        { key = "armor",   lbl = "护甲部位收集",  w = 100 },
        { key = "weapons", lbl = "武器外观收集",  w = 100 },
        { key = "allsets", lbl = "全部套装",      w = 82 },
    }
    p.tabBtns = {}
    local tx = 0
    for _, tb in ipairs(tabs) do
        local b = Charts.CreatePillButton(p, tb.lbl, tb.w, 24, function()
            p.subMode = tb.key; p.page = 1; p.selectedSet = nil; p:Refresh(AT.GetCharacter())
        end)
        b:SetPoint("TOPLEFT", tx, -40)
        tx = tx + tb.w + 6
        p.tabBtns[tb.key] = b
    end

    p.classToggle = Charts.CreatePillButton(p, "全部护甲类型", 116, 24, function()
        p.onlyMyClass = not p.onlyMyClass
        p.page = 1
        p.selectedSet = nil
        p:Refresh(AT.GetCharacter())
    end)
    p.classToggle:SetPoint("TOPRIGHT", 0, -40)

    -- Sets Split View (for "near" and "allsets")
    local setView = CreateFrame("Frame", nil, p)
    setView:SetPoint("TOPLEFT", 0, -72)
    setView:SetSize(702, 504)
    p.setView = setView

    local sLeft = Charts.CreateCard(setView, 344, 504, Charts.COLORS.borderSubtle)
    sLeft:SetPoint("TOPLEFT", 0, 0)
    UI.AddCardHeader(sLeft, "幻化套装列表（点击核对缺件）")

    p.sPrev = Charts.CreatePillButton(sLeft, "<", 24, 20, function()
        if p.page > 1 then p.page = p.page - 1; p:Refresh(AT.GetCharacter()) end
    end)
    p.sPrev:SetPoint("TOPRIGHT", -62, -7)
    p.sPageTxt = sLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.sPageTxt:SetPoint("LEFT", p.sPrev, "RIGHT", 4, 0)
    p.sPageTxt:SetWidth(28)
    p.sPageTxt:SetJustifyH("CENTER")
    p.sNext = Charts.CreatePillButton(sLeft, ">", 24, 20, function()
        p.page = p.page + 1; p:Refresh(AT.GetCharacter())
    end)
    p.sNext:SetPoint("TOPRIGHT", -8, -7)

    p.setRows = {}
    for i = 1, 7 do
        local row = CreateFrame("Button", nil, sLeft, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(324, 56)
        row:SetPoint("TOPLEFT", 10, -36 - (i - 1) * 62)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 9, -8)
        row.name:SetWidth(232)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.sub:SetPoint("BOTTOMLEFT", 9, 8)
        row.sub:SetWidth(232)
        row.sub:SetJustifyH("LEFT")
        row.sub:SetWordWrap(false)
        row.sub:SetTextColor(0.62, 0.56, 0.48)
        row.cnt = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.cnt:SetPoint("TOPRIGHT", -9, -8)
        row.miss = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.miss:SetPoint("BOTTOMRIGHT", -9, 8)
        row:SetScript("OnEnter", function(s)
            if s._set then s:SetBackdropBorderColor(0.95, 0.78, 0.36, 1) end
        end)
        row:SetScript("OnLeave", function(s)
            local isSel = p.selectedSet and s._set and p.selectedSet.setID == s._set.setID
            s:SetBackdropBorderColor(isSel and 0.95 or 0.34, isSel and 0.77 or 0.28, isSel and 0.36 or 0.20, 0.92)
        end)
        row:SetScript("OnClick", function(s)
            if s._set then p.selectedSet = s._set; p:Refresh(AT.GetCharacter()) end
        end)
        p.setRows[i] = row
    end

    p.setEmpty = sLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.setEmpty:SetPoint("CENTER", 0, 0)
    p.setEmpty:SetWidth(280)
    p.setEmpty:SetText("当前筛选下暂无套装，可切换「全部护甲类型」或「全部套装」查看。")
    p.setEmpty:SetTextColor(0.58, 0.52, 0.44)

    -- Right: Level-3 Slot Checklist with REAL Cropped Equipment Icons + Native Tooltips + Dressing Room
    local sRight = Charts.CreateCard(setView, 350, 504, Charts.COLORS.borderGold)
    sRight:SetPoint("TOPLEFT", 352, 0)
    p.sDetailTitle = UI.AddCardHeader(sRight, "套装部位核对清单")

    p.slotItems = {}
    for i = 1, 10 do
        local col = (i - 1) % 2
        local r = math.floor((i - 1) / 2)
        local sb = CreateFrame("Button", nil, sRight, BackdropTemplateMixin and "BackdropTemplate" or nil)
        sb:SetSize(161, 48)
        sb:SetPoint("TOPLEFT", 10 + col * 169, -36 - r * 54)
        Charts.ApplyBox(sb, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        sb.icoSlot = Charts.CreateIconSlot(sb, 34)
        sb.icoSlot:SetPoint("LEFT", 7, 0)

        sb.t = sb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sb.t:SetPoint("TOPLEFT", 47, -7)
        sb.t:SetWidth(108)
        sb.t:SetJustifyH("LEFT")
        sb.t:SetWordWrap(false)

        sb.s = sb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sb.s:SetPoint("BOTTOMLEFT", 47, 7)
        sb.s:SetWidth(108)
        sb.s:SetJustifyH("LEFT")
        sb.s:SetWordWrap(false)

        sb:SetScript("OnClick", function(s)
            if not s._slot then return end
            if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                UI.LinkItem(s._slot.itemLink, s._slot.itemID)
                return
            end
            UI.PreviewAppearance(s._slot.sourceID, s._slot.itemLink, s._slot.itemID)
        end)
        sb:SetScript("OnEnter", function(s)
            if not s._slot then return end
            s:SetBackdropBorderColor(0.98, 0.82, 0.40, 1)
            local sl = s._slot
            local extra = {
                { sl.collected and (UI.CHECK_ICON .. " 已收集该部件外观") or "○ 尚未收集（套装缺件）",
                  sl.collected and 0.43 or 0.96, sl.collected and 0.90 or 0.80, sl.collected and 0.60 or 0.40 },
            }
            if sl.sourceHint and sl.sourceHint ~= "" then
                table.insert(extra, { "获取方式：" .. sl.sourceHint, 0.84, 0.78, 0.68 })
            end
            table.insert(extra, { "左键：试衣间试穿单件  |  Shift+左键：发聊天链接", 0.45, 0.89, 0.85 })
            UI.ShowItemTooltip(s, sl.itemLink, sl.itemID, extra, "ANCHOR_RIGHT")
        end)
        sb:SetScript("OnLeave", function(s)
            if GameTooltip then GameTooltip:Hide() end
            local sl = s._slot
            if sl and sl.collected then
                s:SetBackdropBorderColor(0.32, 0.72, 0.46, 0.72)
            elseif sl then
                s:SetBackdropBorderColor(0.95, 0.76, 0.32, 0.95)
            else
                s:SetBackdropBorderColor(0.34, 0.28, 0.20, 0.78)
            end
        end)
        p.slotItems[i] = sb
    end

    p.setProgBar = Charts.CreateHorizontalBarRow(sRight, 330, false)
    p.setProgBar:SetPoint("TOPLEFT", 10, -320)

    p.setHint = sRight:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.setHint:SetPoint("TOPLEFT", 10, -366)
    p.setHint:SetWidth(330)
    p.setHint:SetJustifyH("LEFT")
    p.setHint:SetWordWrap(true)
    p.setHint:SetText("悬停装备图标查看暴雪原装属性；左键单件试穿，Shift+左键发送链接，或点击下方一键试穿整套。")
    p.setHint:SetTextColor(0.58, 0.52, 0.44)

    p.btnDress = Charts.CreatePillButton(sRight, "★ 试衣间预览整套", 160, 28, function()
        if p.selectedSet then
            local ok = AT.Grudge.PreviewSetInDressingRoom(p.selectedSet.setID)
            if not ok then
                AT.Print("未能加载该套装部件，请稍后再试。")
            end
        end
    end, true)
    p.btnDress:SetPoint("BOTTOMLEFT", 10, 12)

    p.btnTrackSet = Charts.CreatePillButton(sRight, "缺件加入怨念追踪", 160, 28, function()
        if p.selectedSet then
            AT.Grudge.AddTarget({
                name = p.selectedSet.name .. " 缺件",
                instance = p.selectedSet.label ~= "" and p.selectedSet.label or "幻化套装",
            })
            AT.Print("已将套装缺件加入怨念账本：" .. p.selectedSet.name)
        end
    end)
    p.btnTrackSet:SetPoint("BOTTOMRIGHT", -10, 12)

    -- Categories Bar View (for "armor" and "weapons") with slot icons!
    local catView = Charts.CreateCard(p, 702, 504, Charts.COLORS.borderGold)
    catView:SetPoint("TOPLEFT", 0, -72)
    catView:Hide()
    p.catView = catView
    p.catHdr = UI.AddCardHeader(catView, "部位外观收集率")

    p.catRows = {}
    for i = 1, 18 do
        local col = (i - 1) % 2
        local r = math.floor((i - 1) / 2)
        local wrap = CreateFrame("Frame", nil, catView)
        wrap:SetSize(330, 40)
        wrap:SetPoint("TOPLEFT", 10 + col * 348, -36 - r * 50)
        wrap.ico = Charts.CreateIconSlot(wrap, 28)
        wrap.ico:SetPoint("LEFT", 0, 2)
        wrap.bar = Charts.CreateHorizontalBarRow(wrap, 294, false)
        wrap.bar:SetPoint("LEFT", 36, 0)
        p.catRows[i] = wrap
    end

    function p:Refresh(c)
        local data = AT.Grudge.GetTransmogBreakdown()
        local displayTotal = data.totalCollected
        if displayTotal == 0 and c and c.collections then
            displayTotal = c.collections.transmog or 0
        end
        self.crumb:SetBreadcrumb("藏品与怨念", "幻化衣橱与套装雷达",
            string.format("已收 %s 外观 · 完整 %d 套", AT.FormatNumber(displayTotal), data.completeSetCount))
        for k, b in pairs(self.tabBtns) do b:SetActive(k == self.subMode) end

        local isSets = (self.subMode == "near" or self.subMode == "allsets")
        self.classToggle:SetShown(isSets)
        self.classToggle:SetActive(self.onlyMyClass)
        self.classToggle.label:SetText(self.onlyMyClass and "★ 仅看本职业" or "全部护甲类型")

        self.setView:SetShown(isSets)
        self.catView:SetShown(not isSets)

        if isSets then
            local srcList = self.subMode == "near" and data.nearSets or data.allSets
            local list = {}
            for _, st in ipairs(srcList) do
                if (not self.onlyMyClass) or st.matchesClass then
                    table.insert(list, st)
                end
            end
            local perPage = 7
            local maxPage = math.max(1, math.ceil(#list / perPage))
            if self.page > maxPage then self.page = maxPage end
            self.sPageTxt:SetText(string.format("%d/%d", self.page, maxPage))
            self.setEmpty:SetShown(#list == 0)

            local startIdx = (self.page - 1) * perPage + 1
            if not self.selectedSet and list[startIdx] then self.selectedSet = list[startIdx] end

            for i = 1, perPage do
                local row = self.setRows[i]
                local st = list[startIdx + i - 1]
                if st then
                    row._set = st
                    local isSel = self.selectedSet and self.selectedSet.setID == st.setID
                    row:SetBackdropColor(isSel and 0.18 or 0.08, isSel and 0.13 or 0.07, isSel and 0.07 or 0.06, 0.96)
                    row:SetBackdropBorderColor(isSel and 0.95 or 0.34, isSel and 0.77 or 0.28, isSel and 0.36 or 0.20, 0.92)
                    row.name:SetText((st.missing == 1 and "★ " or "") .. st.name)
                    row.name:SetTextColor(isSel and 1 or 0.94, isSel and 0.87 or 0.88, isSel and 0.54 or 0.78)
                    row.sub:SetText((st.label ~= "" and st.label or "职业套装") .. (st.desc ~= "" and (" · " .. st.desc) or ""))
                    row.cnt:SetText(string.format("%d / %d", st.collected, st.total))
                    row.cnt:SetTextColor(st.missing == 0 and 0.43 or 0.95, st.missing == 0 and 0.90 or 0.82, st.missing == 0 and 0.60 or 0.45)
                    row.miss:SetText(st.missing == 0 and (UI.CHECK_ICON .. " 已集齐") or string.format("差 %d 件 >", st.missing))
                    row.miss:SetTextColor(st.missing == 1 and 0.96 or 0.62, st.missing == 1 and 0.78 or 0.56, st.missing == 1 and 0.32 or 0.48)
                    row:Show()
                else
                    row._set = nil
                    row:Hide()
                end
            end

            local sel = self.selectedSet
            if sel then
                self.sDetailTitle:SetText(string.format("%s (%d/%d)", AT.TruncateUTF8(sel.name, 13), sel.collected, sel.total))
                local slots = AT.Grudge.GetSetSlotDetails(sel.setID)
                for i = 1, 10 do
                    local sb = self.slotItems[i]
                    local sl = slots[i]
                    if sl then
                        sb._slot = sl
                        local qc = Charts.QUALITY_COLORS[sl.quality] or { 0.86, 0.82, 0.72 }
                        if sl.collected then
                            sb:SetBackdropColor(0.08, 0.13, 0.09, 0.94)
                            sb:SetBackdropBorderColor(0.32, 0.72, 0.46, 0.72)
                            sb.icoSlot:SetIcon(sl.icon, sl.quality, UI.CHECK_TEX, false)
                            sb.t:SetText(sl.slotName)
                            sb.t:SetTextColor(0.55, 0.92, 0.68)
                            sb.s:SetText(sl.itemName ~= "" and AT.TruncateUTF8(sl.itemName, 9) or "已收集")
                            sb.s:SetTextColor(qc[1], qc[2], qc[3])
                        else
                            sb:SetBackdropColor(0.20, 0.14, 0.06, 0.96)
                            sb:SetBackdropBorderColor(0.95, 0.76, 0.32, 0.95)
                            sb.icoSlot:SetIcon(sl.icon, sl.quality, nil, false)
                            sb.t:SetText("○ " .. sl.slotName .. " (缺)")
                            sb.t:SetTextColor(1, 0.86, 0.50)
                            sb.s:SetText(sl.itemName ~= "" and AT.TruncateUTF8(sl.itemName, 9) or "点击试穿")
                            sb.s:SetTextColor(qc[1], qc[2], qc[3])
                        end
                        sb:Show()
                    else
                        sb._slot = nil
                        sb:Hide()
                    end
                end
                self.setProgBar:SetRow("整套收集完成度", string.format("%d%%", sel.pct), sel.collected / math.max(1, sel.total), sel.missing == 0 and "green" or "gold")
                self.setProgBar:Show()
            else
                for i = 1, 10 do self.slotItems[i]:Hide() end
                self.setProgBar:Hide()
            end
        else
            local list = self.subMode == "armor" and data.armor or data.weapons
            self.catHdr:SetText(self.subMode == "armor"
                and string.format("护甲部位收集率（共 %d 个部位）", #list)
                or string.format("武器大类收集率（共 %d 个武器类别）", #list))
            for i = 1, 18 do
                local item = list[i]
                local wrap = self.catRows[i]
                if item then
                    wrap.ico:SetIcon(item.icon, item.pct >= 50 and 4 or 3, nil, false)
                    wrap.bar:SetRow(item.name, string.format("%d / %d (%d%%)", item.owned, item.total, item.pct),
                        item.owned / math.max(1, item.total), i <= 4 and "gold" or "teal", nil,
                        item.name, { string.format("已收集 %d / %d 件外观（%d%%）", item.owned, item.total, item.pct) })
                    wrap:Show()
                else
                    wrap:Hide()
                end
            end
        end
    end

    return p
end)

-- ============================================================================
-- DRILLDOWN 3: 战宠生态分析 (pets)
-- ============================================================================
UI.RegisterDrilldown("pets", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)
    p.familyFilter = 0
    p.petFilter = "all" -- "all" | "lv25" | "trade"
    p.page = 1

    p.crumb = UI.CreateBreadcrumbBar(p)

    local kw = 169
    p.k1 = Charts.CreateKPICard(p, kw, 62, "已收集战宠", Charts.COLORS.textGold, Charts.COLORS.borderGold)
    p.k1:SetPoint("TOPLEFT", 0, -40)
    p.k2 = Charts.CreateKPICard(p, kw, 62, "满级 25 级", Charts.COLORS.textGreen)
    p.k2:SetPoint("LEFT", p.k1, "RIGHT", 8, 0)
    p.k3 = Charts.CreateKPICard(p, kw, 62, "精良蓝宠", Charts.COLORS.textBlue)
    p.k3:SetPoint("LEFT", p.k2, "RIGHT", 8, 0)
    p.k4 = Charts.CreateKPICard(p, kw, 62, "可装笼交易", Charts.COLORS.textPurple)
    p.k4:SetPoint("LEFT", p.k3, "RIGHT", 8, 0)

    local leftCard = Charts.CreateCard(p, 326, 466, Charts.COLORS.borderSubtle)
    leftCard:SetPoint("TOPLEFT", 0, -110)
    UI.AddCardHeader(leftCard, "10 大宠物家族分布", "点击筛选")

    p.famBars = {}
    local fAccents = { "gold", "teal", "purple", "blue", "green", "gold", "teal", "purple", "blue", "green" }
    for i = 1, 10 do
        local row = Charts.CreateHorizontalBarRow(leftCard, 304, false)
        row:SetPoint("TOPLEFT", 10, -36 - (i - 1) * 41)
        row.accent = fAccents[i]
        row:SetScript("OnClick", function(s)
            p.familyFilter = (p.familyFilter == s._famID) and 0 or (s._famID or 0)
            p.page = 1
            p:Refresh(AT.GetCharacter())
        end)
        p.famBars[i] = row
    end

    local rightCard = Charts.CreateCard(p, 368, 466, Charts.COLORS.borderGold)
    rightCard:SetPoint("TOPLEFT", 334, -110)

    p.pfAll = Charts.CreatePillButton(rightCard, "全部", 52, 20, function() p.petFilter = "all"; p.page = 1; p:Refresh(AT.GetCharacter()) end)
    p.pfAll:SetPoint("TOPLEFT", 10, -9)
    p.pf25 = Charts.CreatePillButton(rightCard, "满级25", 64, 20, function() p.petFilter = "lv25"; p.page = 1; p:Refresh(AT.GetCharacter()) end)
    p.pf25:SetPoint("LEFT", p.pfAll, "RIGHT", 5, 0)
    p.pfTr = Charts.CreatePillButton(rightCard, "可交易", 64, 20, function() p.petFilter = "trade"; p.page = 1; p:Refresh(AT.GetCharacter()) end)
    p.pfTr:SetPoint("LEFT", p.pf25, "RIGHT", 5, 0)

    p.prevBtn = Charts.CreatePillButton(rightCard, "<", 22, 20, function() if p.page > 1 then p.page = p.page - 1; p:Refresh(AT.GetCharacter()) end end)
    p.prevBtn:SetPoint("TOPRIGHT", -60, -9)
    p.pageTxt = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.pageTxt:SetPoint("LEFT", p.prevBtn, "RIGHT", 2, 0)
    p.pageTxt:SetWidth(30)
    p.pageTxt:SetJustifyH("CENTER")
    p.nextBtn = Charts.CreatePillButton(rightCard, ">", 22, 20, function() p.page = p.page + 1; p:Refresh(AT.GetCharacter()) end)
    p.nextBtn:SetPoint("TOPRIGHT", -8, -9)

    p.petRows = {}
    for i = 1, 9 do
        local row = CreateFrame("Button", nil, rightCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(348, 42)
        row:SetPoint("TOPLEFT", 10, -36 - (i - 1) * 47)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.icoSlot = Charts.CreateIconSlot(row, 30)
        row.icoSlot:SetPoint("LEFT", 6, 0)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 44, -6)
        row.name:SetWidth(190)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.sub:SetPoint("BOTTOMLEFT", 44, 5)
        row.sub:SetWidth(200)
        row.sub:SetJustifyH("LEFT")
        row.sub:SetWordWrap(false)
        row.sub:SetTextColor(0.62, 0.56, 0.48)

        row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.meta:SetPoint("RIGHT", -9, 0)
        row.meta:SetJustifyH("RIGHT")

        row:SetScript("OnEnter", function(s)
            if not s._pet then return end
            s:SetBackdropBorderColor(0.95, 0.78, 0.36, 1)
            local pt = s._pet
            local lines = {
                { string.format("家族：%s · 等级 Lv.%d · 品质：%s", pt.familyLabel, pt.level, PET_RARITY_LABELS[pt.rarity] or "普通"), 0.92, 0.88, 0.78 },
            }
            if (pt.maxHealth or 0) > 0 then
                table.insert(lines, { string.format("生命 %d · 攻击 %d · 速度 %d", pt.maxHealth, pt.power or 0, pt.speed or 0), 0.45, 0.90, 0.61 })
            end
            if pt.tradeable then
                table.insert(lines, { "可装笼上拍卖行交易", 0.78, 0.56, 0.98 })
            end
            if pt.sourceText and pt.sourceText ~= "" then
                table.insert(lines, { "出处：" .. pt.sourceText, 0.78, 0.72, 0.62 })
            end
            table.insert(lines, { "左键：召唤战宠  |  Shift+左键：发聊天链接", 0.45, 0.89, 0.85 })
            UI.ShowSimpleTooltip(s, pt.name, lines, "ANCHOR_RIGHT")
        end)
        row:SetScript("OnLeave", function(s)
            s:SetBackdropBorderColor(0.34, 0.28, 0.20, 0.78)
            if GameTooltip then GameTooltip:Hide() end
        end)
        row:SetScript("OnClick", function(s)
            if not s._pet or not s._pet.petID then return end
            if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                if C_PetJournal and type(C_PetJournal.GetBattlePetLink) == "function" then
                    local link = AT.SafeString(AT.SafeCall(C_PetJournal.GetBattlePetLink, s._pet.petID), "")
                    if link ~= "" and type(ChatEdit_InsertLink) == "function" then
                        pcall(ChatEdit_InsertLink, link)
                    end
                end
                return
            end
            if C_PetJournal and type(C_PetJournal.SummonPetByGUID) == "function" then
                pcall(C_PetJournal.SummonPetByGUID, s._pet.petID)
            end
        end)
        p.petRows[i] = row
    end

    p.petEmpty = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.petEmpty:SetPoint("CENTER", 0, 0)
    p.petEmpty:SetWidth(280)
    p.petEmpty:SetText("当前条件下暂无战宠（打开一次宠物手册后自动同步完整列表）")
    p.petEmpty:SetTextColor(0.58, 0.52, 0.44)

    function p:Refresh()
        local data = AT.Grudge.GetPetBreakdown()
        self.crumb:SetBreadcrumb("藏品与怨念", "战宠生态分析", string.format("共 %d 只战宠 · 满级 %d 只", data.totalOwned, data.maxLevel25))
        self.k1:SetData(tostring(data.totalOwned), "已拥有战宠总数")
        self.k2:SetData(tostring(data.maxLevel25), data.totalOwned > 0 and string.format("占比 %d%%", math.floor(data.maxLevel25 / data.totalOwned * 100)) or "--")
        self.k3:SetData(tostring(data.rareBlue), data.totalOwned > 0 and string.format("占比 %d%%", math.floor(data.rareBlue / data.totalOwned * 100)) or "--")
        self.k4:SetData(tostring(data.tradeable), "可装笼上拍卖行")

        self.pfAll:SetActive(self.petFilter == "all")
        self.pf25:SetActive(self.petFilter == "lv25")
        self.pfTr:SetActive(self.petFilter == "trade")

        local maxFam = math.max(1, data.families[1] and data.families[1].count or 1)
        for i = 1, 10 do
            local fm = data.families[i]
            local row = self.famBars[i]
            if fm then
                row._famID = fm.id
                local pre = (self.familyFilter == fm.id) and "★ " or ""
                row:SetRow(pre .. fm.label, string.format("%d 只", fm.count), fm.count / maxFam, row.accent)
                row:Show()
            else
                row:Hide()
            end
        end

        local filtered = {}
        for _, pet in ipairs(data.items) do
            local ok = (self.familyFilter == 0 or pet.petType == self.familyFilter)
            if ok and self.petFilter == "lv25" then ok = (pet.level >= 25) end
            if ok and self.petFilter == "trade" then ok = (pet.tradeable == true) end
            if ok then table.insert(filtered, pet) end
        end

        local perPage = 9
        local maxPage = math.max(1, math.ceil(#filtered / perPage))
        if self.page > maxPage then self.page = maxPage end
        self.pageTxt:SetText(string.format("%d/%d", self.page, maxPage))
        self.petEmpty:SetShown(#filtered == 0)

        local startIdx = (self.page - 1) * perPage + 1
        for i = 1, perPage do
            local row = self.petRows[i]
            local pet = filtered[startIdx + i - 1]
            if pet then
                row._pet = pet
                row.icoSlot:SetIcon(pet.icon, pet.rarity >= 4 and 3 or (pet.rarity == 3 and 2 or 1), pet.level >= 25 and UI.CHECK_TEX or nil, false)
                local rc = PET_RARITY_COLORS[pet.rarity] or { 0.92, 0.88, 0.78 }
                row.name:SetText((pet.favorite and "★ " or "") .. pet.name)
                row.name:SetTextColor(rc[1], rc[2], rc[3])
                row.sub:SetText(string.format("%s%s", pet.familyLabel,
                    (pet.maxHealth or 0) > 0 and string.format(" · 血%d 攻%d 速%d", pet.maxHealth, pet.power or 0, pet.speed or 0) or ""))
                row.meta:SetText(string.format("Lv.%d%s", pet.level, pet.tradeable and "\n|cFFC890FA可交易|r" or ""))
                row.meta:SetTextColor(pet.level >= 25 and 0.45 or 0.88, pet.level >= 25 and 0.90 or 0.80, pet.level >= 25 and 0.61 or 0.56)
                row:Show()
            else
                row._pet = nil
                row:Hide()
            end
        end
    end

    return p
end)

-- ============================================================================
-- DRILLDOWN 4: 商栈本月冲分清单 (tradingpost)
-- ============================================================================
UI.RegisterDrilldown("tradingpost", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)

    p.crumb = UI.CreateBreadcrumbBar(p)

    p.progCard = Charts.CreateCard(p, 702, 54, Charts.COLORS.borderGold)
    p.progCard:SetPoint("TOPLEFT", 0, -40)
    p.progBar = Charts.CreateHorizontalBarRow(p.progCard, 680, false)
    p.progBar:SetPoint("TOPLEFT", 10, -12)

    local leftCard = Charts.CreateCard(p, 412, 474, Charts.COLORS.borderGold)
    leftCard:SetPoint("TOPLEFT", 0, -102)
    UI.AddCardHeader(leftCard, "高分待完成活动（按点数从高到低）", "可追踪")

    p.todoRows = {}
    for i = 1, 8 do
        local row = CreateFrame("Button", nil, leftCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(392, 48)
        row:SetPoint("TOPLEFT", 10, -36 - (i - 1) * 53)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 10, -7)
        row.name:SetWidth(266)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.desc = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.desc:SetPoint("BOTTOMLEFT", 10, 6)
        row.desc:SetWidth(266)
        row.desc:SetJustifyH("LEFT")
        row.desc:SetWordWrap(false)
        row.desc:SetTextColor(0.62, 0.56, 0.48)

        row.pts = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.pts:SetPoint("TOPRIGHT", -68, -8)
        row.pts:SetTextColor(0.45, 0.90, 0.61)

        row.trkBtn = Charts.CreatePillButton(row, "追踪", 52, 22, function()
            if not row._act or not C_PerksActivities then return end
            if row._act.tracked and type(C_PerksActivities.RemoveTrackedPerksActivity) == "function" then
                pcall(C_PerksActivities.RemoveTrackedPerksActivity, row._act.id)
            elseif type(C_PerksActivities.AddTrackedPerksActivity) == "function" then
                pcall(C_PerksActivities.AddTrackedPerksActivity, row._act.id)
            end
            p:Refresh(AT.GetCharacter())
        end)
        row.trkBtn:SetPoint("RIGHT", -8, 0)

        row:SetScript("OnEnter", function(s)
            if not s._act then return end
            s:SetBackdropBorderColor(0.95, 0.78, 0.36, 1)
            UI.ShowSimpleTooltip(s, s._act.name, {
                { string.format("奖励点数：+%d 点", s._act.points), 0.45, 0.90, 0.61 },
                s._act.desc ~= "" and s._act.desc or "在游戏内完成对应旅行者日志活动",
            }, "ANCHOR_RIGHT")
        end)
        row:SetScript("OnLeave", function(s)
            s:SetBackdropBorderColor(0.34, 0.28, 0.20, 0.78)
            if GameTooltip then GameTooltip:Hide() end
        end)
        p.todoRows[i] = row
    end

    p.todoEmpty = leftCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.todoEmpty:SetPoint("CENTER", 0, 0)
    p.todoEmpty:SetWidth(300)
    p.todoEmpty:SetText("本月商栈已无剩余高分待办，或尚未加载旅行者日志")
    p.todoEmpty:SetTextColor(0.58, 0.52, 0.44)

    local rightCard = Charts.CreateCard(p, 282, 474, Charts.COLORS.borderSubtle)
    rightCard:SetPoint("TOPLEFT", 420, -102)
    UI.AddCardHeader(rightCard, "本月已完成活动")
    p.doneRows = {}
    for i = 1, 9 do
        local row = Charts.CreateCard(rightCard, 262, 40, Charts.COLORS.borderSubtle)
        row:SetPoint("TOPLEFT", 10, -36 - (i - 1) * 46)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.name:SetPoint("LEFT", 10, 0)
        row.name:SetWidth(196)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.name:SetTextColor(0.55, 0.88, 0.68)
        row.pts = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.pts:SetPoint("RIGHT", -10, 0)
        row.pts:SetTextColor(0.95, 0.80, 0.45)
        p.doneRows[i] = row
    end
    p.doneEmpty = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.doneEmpty:SetPoint("CENTER", 0, 0)
    p.doneEmpty:SetWidth(220)
    p.doneEmpty:SetText("本月尚未完成商栈活动")
    p.doneEmpty:SetTextColor(0.58, 0.52, 0.44)

    function p:Refresh(c)
        local tp = AT.Vault.GetTradingPostTasks()
        self.crumb:SetBreadcrumb("藏品与怨念", "本月商栈冲分清单",
            string.format("商栈币 %s 枚", AT.FormatNumber((c.vault and c.vault.tender) or 0)))
        self.progBar:SetRow(
            not tp.known and "等待旅行者日志数据" or tp.remaining > 0 and string.format("本月旅行者日志进度（距满额还差 %d 点）", tp.remaining) or "★ 本月旅行者日志已达成满额！",
            not tp.known and "--" or string.format("%d / %d", tp.points, tp.maxPoints),
            tp.points / math.max(1, tp.maxPoints),
            tp.remaining == 0 and "green" or "teal"
        )

        self.todoEmpty:SetShown(#tp.todo == 0)
        for i = 1, 8 do
            local row = self.todoRows[i]
            local act = tp.todo[i]
            if act then
                row._act = act
                row.name:SetText(act.name)
                row.desc:SetText(act.desc ~= "" and act.desc or "完成对应活动获取点数")
                row.pts:SetText(act.points > 0 and string.format("+%d", act.points) or "待同步")
                row.trkBtn.label:SetText(act.tracked and "已追" or "追踪")
                row.trkBtn:SetActive(act.tracked)
                row:Show()
            else
                row._act = nil
                row:Hide()
            end
        end
        self.doneEmpty:SetShown(#tp.done == 0)
        for i = 1, 9 do
            local row = self.doneRows[i]
            local act = tp.done[i]
            if act then
                row.name:SetText(UI.CHECK_ICON .. " " .. act.name)
                row.pts:SetText(act.points > 0 and string.format("+%d", act.points) or "待同步")
                row:Show()
            else
                row:Hide()
            end
        end
    end

    return p
end)

-- ============================================================================
-- DRILLDOWN 5: 单目标怨念刷本档案 (grudge_detail)
-- ============================================================================
UI.RegisterDrilldown("grudge_detail", function(parent)
    local Charts = AT.Charts
    local FitLine = AT.VisualViews.FitLine
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)

    p.crumb = UI.CreateBreadcrumbBar(p)
    p.btnAddRun = Charts.CreatePillButton(p.crumb, "+1次", 52, 22, function()
        if p._target and not p._target.won then
            AT.Grudge.RecordAttempt(p._target, 0, "manual")
            p:Refresh(AT.GetCharacter(), { target = p._target })
        end
    end)
    p.btnAddRun:SetPoint("RIGHT", -72, 0)

    p.btnMarkWon = Charts.CreatePillButton(p.crumb, "已圆梦", 60, 22, function()
        if p._target and not p._target.won then
            AT.Grudge.MarkWon(p._target)
            p:Refresh(AT.GetCharacter(), { target = p._target })
        end
    end, true)
    p.btnMarkWon:SetPoint("RIGHT", -6, 0)

    p.crumb.right:ClearAllPoints()
    p.crumb.right:SetPoint("RIGHT", p.btnAddRun, "LEFT", -8, 0)
    p.crumb.right:SetWidth(160)

    -- Target Hero Banner with REAL Mount/Item Icon + Native Tooltip + 3D Preview
    p.hero = CreateFrame("Button", nil, p, BackdropTemplateMixin and "BackdropTemplate" or nil)
    p.hero:SetSize(702, 58)
    p.hero:SetPoint("TOPLEFT", 0, -40)
    Charts.ApplyBox(p.hero, { 0.11, 0.09, 0.07, 0.96 }, Charts.COLORS.borderGold, 1)

    p.heroIco = Charts.CreateIconSlot(p.hero, 42)
    p.heroIco:SetPoint("LEFT", 10, 0)

    p.heroName = p.hero:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    p.heroName:SetPoint("TOPLEFT", 62, -10)
    p.heroName:SetJustifyH("LEFT")
    p.heroName:SetTextColor(1, 0.87, 0.54)

    p.heroSub = p.hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.heroSub:SetPoint("BOTTOMLEFT", 62, 10)
    p.heroSub:SetJustifyH("LEFT")
    p.heroSub:SetTextColor(0.66, 0.60, 0.52)

    p.heroPreviewBtn = Charts.CreatePillButton(p.hero, "试衣间预览", 96, 24, function()
        if p._target and p._target.mountID and p._target.mountID > 0 then
            UI.PreviewMount(p._target.mountID)
        end
    end)
    p.heroPreviewBtn:SetPoint("RIGHT", -12, 0)

    p.hero:SetScript("OnEnter", function(s)
        if not p._target then return end
        local _, spID, itID = AT.Grudge.GetTargetVisual(p._target)
        if spID > 0 then
            UI.ShowSpellTooltip(s, spID, nil, "ANCHOR_BOTTOM")
        elseif itID > 0 then
            UI.ShowItemTooltip(s, nil, itID, nil, "ANCHOR_BOTTOM")
        end
    end)
    p.hero:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

    local kw = 169
    p.k1 = Charts.CreateKPICard(p, kw, 72, "累计尝试", Charts.COLORS.textGold, Charts.COLORS.borderGold)
    p.k1:SetPoint("TOPLEFT", 0, -106)
    p.k2 = Charts.CreateKPICard(p, kw, 72, "本次登录", Charts.COLORS.textTeal)
    p.k2:SetPoint("LEFT", p.k1, "RIGHT", 8, 0)
    p.k3 = Charts.CreateKPICard(p, kw, 72, "累计首领战斗时间", Charts.COLORS.textPurple)
    p.k3:SetPoint("LEFT", p.k2, "RIGHT", 8, 0)
    p.k4 = Charts.CreateKPICard(p, kw, 72, "本周战团 CD", Charts.COLORS.textGreen)
    p.k4:SetPoint("LEFT", p.k3, "RIGHT", 8, 0)

    local function setMetric(card, value, sub)
        FitLine(card.value, value, kw - 18, 19)
        FitLine(card.sub, sub, kw - 18, 16)
    end

    local odds = Charts.CreateCard(p, 702, 70, Charts.COLORS.borderTeal)
    odds:SetPoint("TOPLEFT", 0, -186)
    local function oddsField(x, y, color)
        local text = odds:CreateFontString(nil, "OVERLAY", y == 12 and "GameFontNormal" or "GameFontHighlightSmall")
        text:SetPoint("TOPLEFT", x, -y)
        text:SetJustifyH("LEFT")
        text:SetTextColor(unpack(color))
        return text
    end
    p.dropRate = oddsField(12, 12, Charts.COLORS.textGold)
    p.dropChance = oddsField(190, 12, Charts.COLORS.textTeal)
    p.dropDry = oddsField(412, 12, Charts.COLORS.textWarm)
    p.dropHint = oddsField(12, 40, Charts.COLORS.textMuted)
    p.btnRate = Charts.CreatePillButton(odds, "设置掉率", 90, 26, function()
        if p._target then UI.ShowDropRatePopup(p._target) end
    end)
    p.btnRate:SetPoint("TOPRIGHT", -12, -6)
    p.btnInitial = Charts.CreatePillButton(odds, "补录历史", 90, 26, function()
        if p._target then UI.ShowInitialCountPopup(p._target) end
    end)
    p.btnInitial:SetPoint("BOTTOMRIGHT", -12, 6)

    local leftCard = Charts.CreateCard(p, 356, 312, Charts.COLORS.borderGold)
    leftCard:SetPoint("TOPLEFT", 0, -264)
    UI.AddCardHeader(leftCard, "最近尝试记录")
    p.histRows = {}
    for i = 1, 8 do
        local row = Charts.CreateCard(leftCard, 336, 29, Charts.COLORS.borderSubtle)
        row:SetPoint("TOPLEFT", 10, -34 - (i - 1) * 33)
        row.l = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.l:SetPoint("LEFT", 10, 0)
        row.l:SetJustifyH("LEFT")
        row.r = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.r:SetPoint("RIGHT", -10, 0)
        row.r:SetJustifyH("RIGHT")
        row.r:SetTextColor(0.62, 0.56, 0.48)
        p.histRows[i] = row
    end
    p.histEmpty = leftCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.histEmpty:SetPoint("CENTER", 0, 0)
    p.histEmpty:SetWidth(280)
    p.histEmpty:SetTextColor(0.58, 0.52, 0.44)

    local rightCard = Charts.CreateCard(p, 338, 312, Charts.COLORS.borderSubtle)
    rightCard:SetPoint("TOPLEFT", 364, -264)
    UI.AddCardHeader(rightCard, "战团角色贡献排行")
    p.periodTotals = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.periodTotals:SetPoint("TOPLEFT", 10, -33)
    p.periodTotals:SetJustifyH("LEFT")
    p.periodTotals:SetTextColor(unpack(Charts.COLORS.textTeal))
    p.charBars = {}
    for i = 1, 6 do
        local row = Charts.CreateHorizontalBarRow(rightCard, 316, false)
        row:SetPoint("TOPLEFT", 10, -64 - (i - 1) * 41)
        p.charBars[i] = row
    end
    p.charEmpty = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.charEmpty:SetPoint("CENTER", 0, 0)
    p.charEmpty:SetWidth(260)
    p.charEmpty:SetText("尚无角色尝试记录")
    p.charEmpty:SetTextColor(0.58, 0.52, 0.44)

    local methods = { manual = "手动", boss = "首领", npc = "拾取", recovered = "补回" }
    function p:Refresh(_, params)
        local target = params and params.target
        if not target then return end
        self._target = target
        local eff = AT.Grudge.GetEffectiveAttempts(target)
        local progress = AT.Grudge.GetDropProgress(target, eff)
        local wks = AT.Grudge.GetPersistenceWeeks(target)
        local ico = AT.Grudge.GetTargetVisual(target)
        local isNPC = (target.npcID or 0) > 0
        local isBoss = not isNPC and ((target.encounterID or 0) > 0 or (target.boss or "") ~= "")
        local hasInstance = AT.Grudge.TracksWeeklyCD(target)

        self.crumb:SetBreadcrumb("藏品与怨念", "怨念档案",
            target.won and "★ 已圆梦" or "正在追踪")
        self.btnAddRun:SetShown(not target.won)
        self.btnMarkWon:SetShown(not target.won)

        self.heroIco:SetIcon(ico, target.won and 5 or 4, target.won and UI.CHECK_TEX or nil, false)
        FitLine(self.heroName, target.name or "", 520, 20)
        local source = progress.kindLabel or "物品"
        if (target.instance or "") ~= "" then source = source .. " · " .. target.instance end
        if (target.boss or "") ~= "" then source = source .. " · " .. target.boss end
        if isNPC then source = source .. " · NPC " .. target.npcID end
        FitLine(self.heroSub, source, 520, 16)
        self.heroPreviewBtn:SetShown((target.mountID or 0) > 0)

        setMetric(self.k1, AT.FormatNumber(progress.total) .. " 次",
            (target.initialCount or 0) > 0 and string.format("追踪前 %d · 手账 %d", target.initialCount, eff.postInstallTotal)
                or eff.officialTotal > 0
                and string.format("官方 %d · 手账 %d", eff.officialTotal, eff.postInstallTotal)
                or "战团手账记录")
        setMetric(self.k2, AT.FormatNumber(progress.session) .. " 次", isBoss
            and ("首领战斗 " .. AT.FormatDuration(progress.sessionSec)) or AT.charKey)
        self.k3.title:SetText(isBoss and "累计首领战斗时间" or "最近尝试")
        local last = (target.lastAttemptTs or 0) > 0 and AT.DateKey(target.lastAttemptTs) or "--"
        setMetric(self.k3, isBoss and AT.FormatDuration(target.totalFarmSec or 0) or last,
            string.format("累计尝试 %d 周", wks))
        self.k4.title:SetText(hasInstance and "本周已刷完" or "计次方式")
        if hasInstance then
            local done, total, available, unknown = AT.Grudge.GetWeeklyWarbandCDStatus(target)
            setMetric(self.k4, string.format("%d / %d 角色", done, total), string.format("可刷 %d · 待同步 %d", available, unknown))
        else
            setMetric(self.k4, isNPC and "NPC 拾取" or isBoss and "首领击杀" or "手动补记",
                isNPC and ("NPC " .. target.npcID) or isBoss and (target.won and "追踪已结束" or "按首领记录") or "无自动计次来源")
        end
        FitLine(self.periodTotals, string.format("手账记录  今日 %d · 本周 %d · 本月 %d",
            progress.day or 0, progress.week or 0, progress.month or 0), 316, 17)

        local percent = AT.Grudge.FormatPercent
        local known = progress.rate and progress.chance and progress.dry
        FitLine(self.dropRate, "单次掉率  " .. (known and percent(progress.rate) or "未设置"), 168, 19)
        FitLine(self.dropChance, "至少掉落一次  " .. (known and percent(progress.chance) or "--"), 212, 19)
        FitLine(self.dropDry, "一直未出  " .. (known and percent(progress.dry) or "--"), 176, 19)
        FitLine(self.dropHint, known
            and string.format("按 %s 次独立尝试、固定掉率估算。理论概率不影响下次掉率，也不代表保底。", AT.FormatNumber(progress.total))
            or "设置单次掉率后可估算累计概率。掉率未知时可留空，尝试次数照常记录。", 574, 17)

        -- Show post-install detailed runs; if none yet, show transparent Blizzard official kill breakdown!
        local hist = target.history or {}
        local offDetails = eff.officialDetails or {}
        local showOfficial = (#hist == 0 and #offDetails > 0)
        leftCard.hdrTitle:SetText(showOfficial and "官方首领击杀统计" or "最近尝试记录")
        self.histEmpty:SetText(target.won and "已获得该藏品，暂无逐次尝试记录。"
            or isNPC and "从指定 NPC 拾取时自动记录，也可用「+1次」手动补记。"
            or isBoss and "击杀匹配的首领时自动记录，也可用「+1次」手动补记。"
            or "点击右上角「+1次」手动记录尝试。")
        self.histEmpty:SetShown(#hist == 0 and #offDetails == 0)
        for i, row in ipairs(self.histRows) do
            if showOfficial then
                local od = offDetails[i]
                if od then
                    FitLine(row.l, od.name or "", 168, 18)
                    FitLine(row.r, string.format("%s · %d 次", od.charKey, od.count), 140, 18)
                    row:Show()
                else
                    row:Hide()
                end
            else
                local h = hist[i]
                if h then
                    local method = methods[h.source] or "旧记录"
                    FitLine(row.l, method .. " · " .. (h.charKey or ""), 168, 18)
                    local elapsed = (h.durationSec or 0) > 0 and (" · " .. AT.FormatShortDuration(h.durationSec)) or ""
                    FitLine(row.r, (h.date or "") .. elapsed, 140, 18)
                    row:Show()
                else
                    row:Hide()
                end
            end
        end

        local list = {}
        local maxR = 1
        for ck, cnt in pairs(eff.perChar or {}) do
            if cnt > maxR then maxR = cnt end
            table.insert(list, { ck = ck, cnt = cnt })
        end
        table.sort(list, function(a, b) return a.cnt > b.cnt end)
        self.charEmpty:SetShown(#list == 0)
        for i = 1, 6 do
            local it = list[i]
            if it then
                self.charBars[i]:SetRow(it.ck, string.format("%d 次", it.cnt), it.cnt / maxR, i == 1 and "gold" or "teal")
                FitLine(self.charBars[i].leftText, it.ck, 202, 14)
                self.charBars[i]:Show()
            else
                self.charBars[i]:Hide()
            end
        end
    end

    return p
end)

-- ============================================================================
-- DRILLDOWN 5B: 玩具箱检索 (toys)
-- ============================================================================
UI.RegisterDrilldown("toys", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)
    p.onlyOwned = true
    p.searchQuery = ""
    p.page = 1

    p.crumb = UI.CreateBreadcrumbBar(p)

    p.bOwned = Charts.CreatePillButton(p, "已收集玩具", 96, 24, function() p.onlyOwned = true; p.page = 1; p:Refresh(AT.GetCharacter()) end)
    p.bOwned:SetPoint("TOPLEFT", 0, -40)
    p.bMiss = Charts.CreatePillButton(p, "未收集玩具", 96, 24, function() p.onlyOwned = false; p.page = 1; p:Refresh(AT.GetCharacter()) end)
    p.bMiss:SetPoint("LEFT", p.bOwned, "RIGHT", 6, 0)

    p.searchBox = Charts.CreateSearchBox(p, 160, 24, "搜索玩具名称...", function(txt)
        p.searchQuery = txt
        p.page = 1
        p:Refresh(AT.GetCharacter())
    end)
    p.searchBox:SetPoint("LEFT", p.bMiss, "RIGHT", 10, 0)

    p.prevBtn = Charts.CreatePillButton(p, "<", 24, 24, function() if p.page > 1 then p.page = p.page - 1; p:Refresh(AT.GetCharacter()) end end)
    p.prevBtn:SetPoint("TOPRIGHT", -64, -40)
    p.pageTxt = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.pageTxt:SetPoint("LEFT", p.prevBtn, "RIGHT", 4, 0)
    p.pageTxt:SetWidth(30)
    p.pageTxt:SetJustifyH("CENTER")
    p.nextBtn = Charts.CreatePillButton(p, ">", 24, 24, function() p.page = p.page + 1; p:Refresh(AT.GetCharacter()) end)
    p.nextBtn:SetPoint("TOPRIGHT", 0, -40)

    local card = Charts.CreateCard(p, 702, 504, Charts.COLORS.borderGold)
    card:SetPoint("TOPLEFT", 0, -72)
    p.rows = {}
    for i = 1, 16 do
        local col = (i - 1) % 2
        local r = math.floor((i - 1) / 2)
        local row = CreateFrame("Button", nil, card, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(336, 52)
        row:SetPoint("TOPLEFT", 10 + col * 346, -12 - r * 60)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.icoSlot = Charts.CreateIconSlot(row, 34)
        row.icoSlot:SetPoint("LEFT", 8, 0)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("LEFT", 50, 0)
        row.name:SetWidth(220)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.tag:SetPoint("RIGHT", -9, 0)

        row:SetScript("OnEnter", function(s)
            if not s._itemID or s._itemID <= 0 then return end
            s:SetBackdropBorderColor(0.95, 0.78, 0.36, 1)
            if GameTooltip then
                GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                if GameTooltip.SetToyByItemID then
                    pcall(GameTooltip.SetToyByItemID, GameTooltip, s._itemID)
                else
                    UI.ShowItemTooltip(s, nil, s._itemID, nil, "ANCHOR_RIGHT")
                    return
                end
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("Shift+左键：发送玩具聊天链接", 0.45, 0.89, 0.85)
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function(s)
            s:SetBackdropBorderColor(0.34, 0.28, 0.20, 0.78)
            if GameTooltip then GameTooltip:Hide() end
        end)
        row:SetScript("OnClick", function(s)
            if not s._itemID or s._itemID <= 0 then return end
            if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                if C_ToyBox and type(C_ToyBox.GetToyLink) == "function" then
                    local link = AT.SafeString(AT.SafeCall(C_ToyBox.GetToyLink, s._itemID), "")
                    if link ~= "" and type(ChatEdit_InsertLink) == "function" then
                        pcall(ChatEdit_InsertLink, link)
                        return
                    end
                end
                UI.LinkItem(nil, s._itemID)
            end
        end)
        p.rows[i] = row
    end
    p.emptyTxt = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.emptyTxt:SetPoint("CENTER", 0, 0)
    p.emptyTxt:SetWidth(420)
    p.emptyTxt:SetText("当前筛选下暂无玩具（如未显示完整列表，打开一次游戏内玩具箱即可同步）")
    p.emptyTxt:SetTextColor(0.58, 0.52, 0.44)

    function p:Refresh(c)
        self.bOwned:SetActive(self.onlyOwned)
        self.bMiss:SetActive(not self.onlyOwned)
        local q = (self.searchQuery or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        local list = {}
        if C_ToyBox and type(C_ToyBox.GetNumFilteredToys) == "function" and type(C_ToyBox.GetToyFromIndex) == "function" then
            local n = AT.SafeNumber(AT.SafeCall(C_ToyBox.GetNumFilteredToys), 0)
            for idx = 1, math.min(n, 1000) do
                local itemID = AT.SafeNumber(AT.SafeCall(C_ToyBox.GetToyFromIndex, idx), 0)
                if itemID > 0 then
                    local owned = type(PlayerHasToy) == "function" and (AT.SafeBool(AT.SafeCall(PlayerHasToy, itemID)) == true)
                    if owned == self.onlyOwned then
                        local _, toyName, icon, isFav = AT.SafeCall(C_ToyBox.GetToyInfo, itemID)
                        toyName = AT.SafeString(toyName, "")
                        if toyName ~= "" and (q == "" or toyName:lower():find(q, 1, true)) then
                            table.insert(list, { itemID = itemID, name = toyName, icon = icon, fav = AT.SafeBool(isFav) == true, owned = owned })
                        end
                    end
                end
            end
        end
        self.crumb:SetBreadcrumb("藏品与怨念", "玩具箱图鉴",
            string.format("已收集 %d / %d", (c.collections and c.collections.toys) or 0, (c.collections and c.collections.toysTotal) or 0))
        local perPage = 16
        local maxPage = math.max(1, math.ceil(#list / perPage))
        if self.page > maxPage then self.page = maxPage end
        self.pageTxt:SetText(string.format("%d/%d", self.page, maxPage))
        self.emptyTxt:SetShown(#list == 0)
        local startIdx = (self.page - 1) * perPage + 1
        for i = 1, perPage do
            local row = self.rows[i]
            local t = list[startIdx + i - 1]
            if t then
                row._itemID = t.itemID
                row.icoSlot:SetIcon(t.icon, t.owned and 3 or 1, t.owned and UI.CHECK_TEX or nil, not t.owned)
                row.name:SetText((t.fav and "★ " or "") .. t.name)
                row.tag:SetText(t.owned and "已拥有" or "未收集")
                row.tag:SetTextColor(t.owned and 0.43 or 0.62, t.owned and 0.90 or 0.56, t.owned and 0.60 or 0.48)
                row:Show()
            else
                row._itemID = nil
                row:Hide()
            end
        end
    end

    return p
end)
