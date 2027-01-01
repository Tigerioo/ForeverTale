-- ForeverTale: Level-2 & Level-3 Drilldown Pages for Explore/Achievements, Warband Inspector,
-- Season (Dungeon / Teammate / Raid Boss), Gold Ledger, Renown & Full Chronicle.
-- Craftsmanship pass: real cropped icons, native Blizzard tooltips, Ctrl-click Dressing Room,
-- Shift-click chat linking, pagination, and zero missing glyphs.

local _, AT = ...
local L = AT.L
local UI = AT.UI

-- ============================================================================
-- DRILLDOWN 6: 探索与成就「即将达成机会榜」+ 三级条件核对 (explore_achieve)
-- ============================================================================
UI.RegisterDrilldown("explore_achieve", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)
    p.mode = "near_all" -- "near_all" | "maps_near" | "cat"
    p.catID = 0
    p.catLabel = ""
    p.page = 1
    p.selectedID = nil

    p.crumb = UI.CreateBreadcrumbBar(p)

    p.btnNear = Charts.CreatePillButton(p, "★ 即将达成 (≥60%)", 134, 24, function()
        p.mode = "near_all"; p.page = 1; p.selectedID = nil; p:Refresh(AT.GetCharacter())
    end)
    p.btnNear:SetPoint("TOPLEFT", 0, -40)

    p.btnMaps = Charts.CreatePillButton(p, "◎ 差1-3处制霸地图", 134, 24, function()
        p.mode = "maps_near"; p.page = 1; p.selectedID = nil; p:Refresh(AT.GetCharacter())
    end)
    p.btnMaps:SetPoint("LEFT", p.btnNear, "RIGHT", 6, 0)

    p.btnCat = Charts.CreatePillButton(p, "当前分类", 104, 24, function()
        p.mode = "cat"; p.page = 1; p.selectedID = nil; p:Refresh(AT.GetCharacter())
    end)
    p.btnCat:SetPoint("LEFT", p.btnMaps, "RIGHT", 6, 0)

    -- Left: Level-2 Achievement List with Real Achievement Icons & Native Tooltips
    local leftCard = Charts.CreateCard(p, 350, 504, Charts.COLORS.borderSubtle)
    leftCard:SetPoint("TOPLEFT", 0, -72)
    UI.AddCardHeader(leftCard, "点击查看逐条缺口")

    p.prevBtn = Charts.CreatePillButton(leftCard, "<", 24, 20, function()
        if p.page > 1 then p.page = p.page - 1; p:Refresh(AT.GetCharacter()) end
    end)
    p.prevBtn:SetPoint("TOPRIGHT", -62, -7)
    p.pageTxt = leftCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.pageTxt:SetPoint("LEFT", p.prevBtn, "RIGHT", 4, 0)
    p.pageTxt:SetWidth(28)
    p.pageTxt:SetJustifyH("CENTER")
    p.nextBtn = Charts.CreatePillButton(leftCard, ">", 24, 20, function()
        p.page = p.page + 1; p:Refresh(AT.GetCharacter())
    end)
    p.nextBtn:SetPoint("TOPRIGHT", -8, -7)

    p.rows = {}
    for i = 1, 7 do
        local row = CreateFrame("Button", nil, leftCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(330, 56)
        row:SetPoint("TOPLEFT", 10, -36 - (i - 1) * 62)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.icoSlot = Charts.CreateIconSlot(row, 34)
        row.icoSlot:SetPoint("LEFT", 8, 0)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 48, -8)
        row.name:SetWidth(214)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.sub:SetPoint("BOTTOMLEFT", 48, 8)
        row.sub:SetWidth(214)
        row.sub:SetJustifyH("LEFT")
        row.sub:SetWordWrap(false)
        row.sub:SetTextColor(0.62, 0.56, 0.48)

        row.pct = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.pct:SetPoint("TOPRIGHT", -9, -8)
        row.frac = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.frac:SetPoint("BOTTOMRIGHT", -9, 8)
        row.frac:SetTextColor(0.68, 0.62, 0.52)

        row:SetScript("OnEnter", function(s)
            if not s._achID then return end
            s:SetBackdropBorderColor(0.95, 0.78, 0.36, 1)
            UI.ShowAchievementTooltip(s, s._achID, {
                { "左键：右侧核对缺口  |  Shift+左键：发聊天链接", 0.45, 0.89, 0.85 },
            }, "ANCHOR_RIGHT")
        end)
        row:SetScript("OnLeave", function(s)
            if GameTooltip then GameTooltip:Hide() end
            local isSel = (p.selectedID == s._achID)
            s:SetBackdropBorderColor(isSel and 0.95 or 0.34, isSel and 0.77 or 0.28, isSel and 0.36 or 0.20, 0.92)
        end)
        row:SetScript("OnClick", function(s)
            if not s._achID then return end
            if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                AT.Life.LinkAchievement(s._achID)
                return
            end
            p.selectedID = s._achID
            p:Refresh(AT.GetCharacter())
        end)
        p.rows[i] = row
    end

    p.emptyTxt = leftCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.emptyTxt:SetPoint("CENTER", 0, 0)
    p.emptyTxt:SetWidth(290)
    p.emptyTxt:SetText("当前条件下暂无未完成的即将达成项")
    p.emptyTxt:SetTextColor(0.58, 0.52, 0.44)

    -- Right: Level-3 Criteria Checklist Drawer
    local rightCard = Charts.CreateCard(p, 344, 504, Charts.COLORS.borderGold)
    rightCard:SetPoint("TOPLEFT", 358, -72)

    p.rIco = Charts.CreateIconSlot(rightCard, 28)
    p.rIco:SetPoint("TOPLEFT", 10, -8)

    p.rTitle = rightCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    p.rTitle:SetPoint("LEFT", p.rIco, "RIGHT", 8, 0)
    p.rTitle:SetWidth(232)
    p.rTitle:SetJustifyH("LEFT")
    p.rTitle:SetWordWrap(false)
    p.rTitle:SetTextColor(0.96, 0.82, 0.46)

    p.rPts = rightCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    p.rPts:SetPoint("TOPRIGHT", -10, -14)
    p.rPts:SetTextColor(0.95, 0.80, 0.45)

    p.rProg = Charts.CreateHorizontalBarRow(rightCard, 324, false)
    p.rProg:SetPoint("TOPLEFT", 10, -42)

    p.critBoxes = {}
    for i = 1, 14 do
        local col = (i - 1) % 2
        local r = math.floor((i - 1) / 2)
        local cb = CreateFrame("Button", nil, rightCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        cb:SetSize(158, 34)
        cb:SetPoint("TOPLEFT", 10 + col * 166, -78 - r * 39)
        Charts.ApplyBox(cb, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)
        cb.txt = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cb.txt:SetPoint("LEFT", 7, 0)
        cb.txt:SetWidth(144)
        cb.txt:SetJustifyH("LEFT")
        cb.txt:SetWordWrap(false)
        cb:SetScript("OnEnter", function(s)
            if s._crit then
                UI.ShowSimpleTooltip(s, s._crit.desc, {
                    { s._crit.done and (UI.CHECK_ICON .. " 已达成") or "○ 尚未完成",
                      s._crit.done and 0.43 or 0.96, s._crit.done and 0.90 or 0.80, s._crit.done and 0.60 or 0.40 },
                    (s._crit.reqQty and s._crit.reqQty > 1)
                        and string.format("进度：%d / %d", s._crit.qty or 0, s._crit.reqQty) or nil,
                }, "ANCHOR_RIGHT")
            end
        end)
        cb:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        p.critBoxes[i] = cb
    end

    p.rDesc = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.rDesc:SetPoint("BOTTOMLEFT", 10, 48)
    p.rDesc:SetWidth(324)
    p.rDesc:SetJustifyH("LEFT")
    p.rDesc:SetWordWrap(true)
    p.rDesc:SetTextColor(0.68, 0.63, 0.54)

    p.btnPinWall = Charts.CreatePillButton(rightCard, "★ 钉选追踪", 102, 26, function()
        if p.selectedID and AT.Life.PinAchievement(p.selectedID) then
            AT.Print("已加入钉选成就墙 #" .. tostring(p.selectedID))
        end
    end, true)
    p.btnPinWall:SetPoint("BOTTOMLEFT", 10, 12)

    p.btnOpenUI = Charts.CreatePillButton(rightCard, "系统成就页", 102, 26, function()
        if p.selectedID then AT.Life.OpenAchievementInUI(p.selectedID) end
    end)
    p.btnOpenUI:SetPoint("LEFT", p.btnPinWall, "RIGHT", 8, 0)

    p.btnLinkAch = Charts.CreatePillButton(rightCard, "发送链接", 96, 26, function()
        if p.selectedID then AT.Life.LinkAchievement(p.selectedID) end
    end)
    p.btnLinkAch:SetPoint("BOTTOMRIGHT", -10, 12)

    function p:Refresh(c, params)
        if params and params._init then
            self.mode = params.mode or "near_all"
            self.catID = params.catID or 0
            self.catLabel = params.catLabel or ""
            self.page = 1
            self.selectedID = params.achID or nil
            params._init = false
        end

        self.btnCat:SetShown(self.catID and self.catID > 0)
        if self.catLabel ~= "" then self.btnCat.label:SetText(AT.TruncateUTF8(self.catLabel, 6)) end
        self.btnNear:SetActive(self.mode == "near_all")
        self.btnMaps:SetActive(self.mode == "maps_near")
        self.btnCat:SetActive(self.mode == "cat")

        local list = {}
        local pageName = "即将达成机会榜"
        if self.mode == "maps_near" then
            list = AT.Life.GetNearCompleteExplorationMaps(c, 3)
            if #list == 0 then list = AT.Life.GetNearCompleteExplorationMaps(c, 99) end
            pageName = "全图探索缺口雷达"
        elseif self.mode == "cat" and self.catID > 0 then
            list = AT.Life.GetNearCompleteAchievements(self.catID, 1)
            pageName = self.catLabel ~= "" and (self.catLabel .. " · 即将达成") or "成就分类深挖"
        else
            list = AT.Life.GetNearCompleteAchievements(nil, 60)
        end

        self.crumb:SetBreadcrumb("探索与成就", pageName, string.format("共 %d 项可冲刺", #list))

        local perPage = 7
        local maxPage = math.max(1, math.ceil(#list / perPage))
        if self.page > maxPage then self.page = maxPage end
        self.pageTxt:SetText(string.format("%d/%d", self.page, maxPage))
        self.emptyTxt:SetShown(#list == 0)

        local startIdx = (self.page - 1) * perPage + 1
        if not self.selectedID and list[startIdx] then self.selectedID = list[startIdx].id end

        for i = 1, perPage do
            local row = self.rows[i]
            local it = list[startIdx + i - 1]
            if it then
                row._achID = it.id
                local isSel = (self.selectedID == it.id)
                row:SetBackdropColor(isSel and 0.18 or 0.08, isSel and 0.13 or 0.07, isSel and 0.07 or 0.06, 0.96)
                row:SetBackdropBorderColor(isSel and 0.95 or 0.34, isSel and 0.77 or 0.28, isSel and 0.36 or 0.20, 0.92)
                row.icoSlot:SetIcon(it.icon or 236681, (it.pct or 0) >= 80 and 4 or 3, nil, false)
                row.name:SetText(it.name or "")
                row.name:SetTextColor(isSel and 1 or 0.94, isSel and 0.87 or 0.88, isSel and 0.54 or 0.78)
                local rem = math.max(0, (it.max or 1) - (it.cur or 0))
                row.sub:SetText(string.format("%s · 尚差 %d", it.catLabel or "成就", rem))
                row.pct:SetText(string.format("%d%%", it.pct or 0))
                row.pct:SetTextColor((it.pct or 0) >= 80 and 0.43 or 0.95, (it.pct or 0) >= 80 and 0.90 or 0.82, (it.pct or 0) >= 80 and 0.60 or 0.45)
                row.frac:SetText(string.format("%d/%d >", it.cur or 0, it.max or 1))
                row:Show()
            else
                row._achID = nil
                row:Hide()
            end
        end

        local det = self.selectedID and AT.Life.GetAchievementDetails(self.selectedID) or nil
        if det then
            self.rIco:SetIcon(det.icon, det.completed and 4 or 3, det.completed and UI.CHECK_TEX or nil, false)
            self.rIco:Show()
            self.rTitle:SetText(AT.TruncateUTF8(det.name, 13))
            self.rPts:SetText(det.points > 0 and (det.points .. " 点") or "")
            self.rProg:SetRow(string.format("完成进度 (%d/%d)", det.cur, det.max), string.format("%d%%", det.pct),
                det.cur / math.max(1, det.max), det.pct >= 80 and "teal" or "gold")
            self.rProg:Show()
            self.rDesc:SetText(AT.TruncateUTF8(det.desc or "", 58))
            for i = 1, 14 do
                local cb = self.critBoxes[i]
                local cr = det.criteria[i]
                if cr then
                    cb._crit = cr
                    local suffix = (cr.reqQty and cr.reqQty > 1) and string.format(" (%d/%d)", cr.qty or 0, cr.reqQty) or ""
                    if cr.done then
                        cb:SetBackdropColor(0.08, 0.14, 0.10, 0.92)
                        cb:SetBackdropBorderColor(0.30, 0.68, 0.44, 0.65)
                        cb.txt:SetText(UI.CHECK_ICON .. " " .. cr.desc .. suffix)
                        cb.txt:SetTextColor(0.45, 0.90, 0.60)
                    else
                        cb:SetBackdropColor(0.20, 0.14, 0.06, 0.96)
                        cb:SetBackdropBorderColor(0.95, 0.76, 0.32, 0.92)
                        cb.txt:SetText("○ " .. cr.desc .. suffix)
                        cb.txt:SetTextColor(1, 0.87, 0.52)
                    end
                    cb:Show()
                else
                    cb._crit = nil
                    cb:Hide()
                end
            end
        else
            self.rIco:Hide()
            self.rTitle:SetText("点击左侧条目核对子条件")
            self.rPts:SetText("")
            self.rProg:Hide()
            self.rDesc:SetText("")
            for i = 1, 14 do self.critBoxes[i]:Hide() end
        end
    end

    return p
end)

-- ============================================================================
-- DRILLDOWN 7: 战团小号免重登深度巡检 (warband_inspect)
-- ============================================================================
UI.RegisterDrilldown("warband_inspect", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)

    p.crumb = UI.CreateBreadcrumbBar(p)
    p.switchBtn = Charts.CreatePillButton(p.crumb, "切换为主视角", 96, 22, function()
        if p._charKey then
            AT.state.selectedCharKey = p._charKey
            UI.SelectTab("overview")
        end
    end, true)
    p.switchBtn:SetPoint("RIGHT", -8, 0)
    p.crumb.right:ClearAllPoints()
    p.crumb.right:SetPoint("RIGHT", p.switchBtn, "LEFT", -8, 0)
    p.crumb.right:SetWidth(160)

    -- Left: 16 Equipped Gear Slots with REAL Cropped Equipment Icons + Quality Borders + Native Tooltips
    local leftCard = Charts.CreateCard(p, 412, 536, Charts.COLORS.borderGold)
    leftCard:SetPoint("TOPLEFT", 0, -40)
    p.gearHdr = UI.AddCardHeader(leftCard, "全身 16 部位实装", "悬停看属性 · Ctrl试穿")

    p.gearRows = {}
    for i = 1, 16 do
        local col = (i - 1) % 2
        local r = math.floor((i - 1) / 2)
        local g = CreateFrame("Button", nil, leftCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        g:SetSize(192, 53)
        g:SetPoint("TOPLEFT", 10 + col * 198, -36 - r * 60)
        Charts.ApplyBox(g, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        g.icoSlot = Charts.CreateIconSlot(g, 36)
        g.icoSlot:SetPoint("LEFT", 7, 0)

        g.slot = g:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        g.slot:SetPoint("TOPLEFT", 50, -7)
        g.slot:SetTextColor(0.62, 0.56, 0.48)

        g.ilvl = g:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        g.ilvl:SetPoint("TOPRIGHT", -7, -6)
        g.ilvl:SetTextColor(0.95, 0.80, 0.45)

        g.name = g:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        g.name:SetPoint("BOTTOMLEFT", 50, 7)
        g.name:SetWidth(135)
        g.name:SetJustifyH("LEFT")
        g.name:SetWordWrap(false)

        g:SetScript("OnEnter", function(s)
            if not s._slot or not s._slot.equipped then return end
            s:SetBackdropBorderColor(0.98, 0.82, 0.40, 1)
            UI.ShowItemTooltip(s, s._slot.link, s._slot.itemID, {
                { "Ctrl+左键：试衣间试穿  |  Shift+左键：发聊天链接", 0.45, 0.89, 0.85 },
            }, "ANCHOR_RIGHT")
        end)
        g:SetScript("OnLeave", function(s)
            s:SetBackdropBorderColor(0.34, 0.28, 0.20, 0.78)
            if GameTooltip then GameTooltip:Hide() end
        end)
        g:SetScript("OnClick", function(s)
            if not s._slot or not s._slot.equipped then return end
            if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                UI.LinkItem(s._slot.link, s._slot.itemID)
            elseif type(IsControlKeyDown) == "function" and IsControlKeyDown() then
                UI.PreviewAppearance(0, s._slot.link, s._slot.itemID)
            end
        end)
        p.gearRows[i] = g
    end

    -- Right: Professions (with icons!) + Currencies + Weekly Grudge CDs
    local rightCard = Charts.CreateCard(p, 282, 536, Charts.COLORS.borderSubtle)
    rightCard:SetPoint("TOPLEFT", 420, -40)
    UI.AddCardHeader(rightCard, "专业技能")

    p.profRows = {}
    for i = 1, 2 do
        local wrap = CreateFrame("Frame", nil, rightCard)
        wrap:SetSize(262, 36)
        wrap:SetPoint("TOPLEFT", 10, -36 - (i - 1) * 46)
        wrap.ico = Charts.CreateIconSlot(wrap, 30)
        wrap.ico:SetPoint("LEFT", 0, 2)
        wrap.bar = Charts.CreateHorizontalBarRow(wrap, 224, false)
        wrap.bar:SetPoint("LEFT", 38, 0)
        p.profRows[i] = wrap
    end
    p.profEmpty = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.profEmpty:SetPoint("TOPLEFT", 12, -52)
    p.profEmpty:SetText("登录该角色后自动缓存双专业技能")
    p.profEmpty:SetTextColor(0.58, 0.52, 0.44)

    local cHdr = rightCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    cHdr:SetPoint("TOPLEFT", 10, -142)
    cHdr:SetText("资产与赛季货币")
    cHdr:SetTextColor(0.94, 0.80, 0.48)

    p.currRows = {}
    for i = 1, 4 do
        local cr = Charts.CreateCard(rightCard, 260, 32, Charts.COLORS.borderSubtle)
        cr:SetPoint("TOPLEFT", 10, -168 - (i - 1) * 38)
        cr.l = cr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cr.l:SetPoint("LEFT", 9, 0)
        cr.r = cr:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        cr.r:SetPoint("RIGHT", -9, 0)
        p.currRows[i] = cr
    end

    local cdHdr = rightCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    cdHdr:SetPoint("TOPLEFT", 10, -334)
    cdHdr:SetText("本周怨念可刷 CD")
    cdHdr:SetTextColor(0.94, 0.80, 0.48)

    p.cdRows = {}
    for i = 1, 4 do
        local cr = Charts.CreateCard(rightCard, 260, 34, Charts.COLORS.borderSubtle)
        cr:SetPoint("TOPLEFT", 10, -360 - (i - 1) * 40)
        cr.l = cr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cr.l:SetPoint("LEFT", 9, 0)
        cr.l:SetWidth(180)
        cr.l:SetJustifyH("LEFT")
        cr.l:SetWordWrap(false)
        cr.r = cr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cr.r:SetPoint("RIGHT", -9, 0)
        p.cdRows[i] = cr
    end

    function p:Refresh(_, params)
        local ck = (params and params.charKey) or AT.state.selectedCharKey or AT.charKey
        self._charKey = ck
        local info = AT.Warband.GetCharacterInspection(ck)
        if not info then return end
        local ch = info.char

        self.crumb:SetBreadcrumb("战团族谱",
            string.format("小号巡检：%s (Lv.%d %s)", ch.meta.name or "", ch.meta.level or 1, ch.meta.className or ""),
            string.format("实装 %d", ch.meta.ilvl or 0))

        for i = 1, 16 do
            local g = self.gearRows[i]
            local sl = info.slots[i]
            g._slot = sl
            g.icoSlot:SetIcon(sl.icon, sl.equipped and sl.quality or 0, nil, not sl.equipped)
            g.slot:SetText(sl.label)
            g.ilvl:SetText(sl.ilvl > 0 and tostring(sl.ilvl) or "--")
            g.name:SetText(AT.TruncateUTF8(sl.name, 10))
            local qc = Charts.QUALITY_COLORS[sl.quality] or { 0.62, 0.58, 0.50 }
            g.name:SetTextColor(qc[1], qc[2], qc[3])
        end

        local profs = info.professions or {}
        self.profEmpty:SetShown(#profs == 0)
        for i = 1, 2 do
            local pf = profs[i]
            if pf then
                self.profRows[i].ico:SetIcon(pf.icon or 134400, 3, nil, false)
                self.profRows[i].bar:SetRow(pf.name, string.format("%d / %d", pf.level, pf.maxLevel),
                    pf.level / math.max(1, pf.maxLevel), i == 1 and "gold" or "teal")
                self.profRows[i]:Show()
            else
                self.profRows[i]:Hide()
            end
        end

        local crest = ch.vault and ch.vault.currencies and ch.vault.currencies[1]
        local currList = {
            { "随身金币", AT.FormatGoldCompact((ch.gold and ch.gold.current) or 0), { 0.95, 0.80, 0.45 } },
            { "大秘境评分", AT.FormatNumber((ch.season and ch.season.score) or 0), { 0.43, 0.90, 0.60 } },
            { "商栈币", AT.FormatNumber((ch.vault and ch.vault.tender) or 0) .. " 枚", { 0.45, 0.89, 0.85 } },
            { crest and AT.TruncateUTF8(crest.name, 6) or "赛季纹章", crest and (crest.progress or -1) >= 0 and string.format("%d/%d", crest.progress, crest.maxQuantity or 0) or "--", { 0.78, 0.56, 0.98 } },
        }
        for i = 1, 4 do
            self.currRows[i].l:SetText(currList[i][1])
            self.currRows[i].r:SetText(currList[i][2])
            self.currRows[i].r:SetTextColor(currList[i][3][1], currList[i][3][2], currList[i][3][3])
        end

        for i = 1, 4 do
            local cr = self.cdRows[i]
            local cd = info.grudgeCDs[i]
            if cd then
                cr.l:SetText(cd.instance .. " · " .. cd.name)
                cr.r:SetText(cd.state == "unknown" and "待同步" or cd.locked and (UI.CHECK_ICON .. " 已刷") or "○ 可刷")
                cr.r:SetTextColor(cd.locked and 0.43 or 0.95, cd.locked and 0.90 or 0.80, cd.locked and 0.60 or 0.45)
                cr:Show()
            else
                cr:Hide()
            end
        end
    end

    return p
end)

-- ============================================================================
-- DRILLDOWN 8: 大秘境单本编年史 (season_dungeon)
-- ============================================================================
UI.RegisterDrilldown("season_dungeon", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)

    p.crumb = UI.CreateBreadcrumbBar(p)

    local kw = 169
    p.k1 = Charts.CreateKPICard(p, kw, 62, "最高限时层数", Charts.COLORS.textGold, Charts.COLORS.borderGold)
    p.k1:SetPoint("TOPLEFT", 0, -40)
    p.k2 = Charts.CreateKPICard(p, kw, 62, "单本评分", Charts.COLORS.textTeal)
    p.k2:SetPoint("LEFT", p.k1, "RIGHT", 8, 0)
    p.k3 = Charts.CreateKPICard(p, kw, 62, "本图限时率", Charts.COLORS.textGreen)
    p.k3:SetPoint("LEFT", p.k2, "RIGHT", 8, 0)
    p.k4 = Charts.CreateKPICard(p, kw, 62, "最快耗时", Charts.COLORS.textPurple)
    p.k4:SetPoint("LEFT", p.k3, "RIGHT", 8, 0)

    local leftCard = Charts.CreateCard(p, 412, 466, Charts.COLORS.borderGold)
    leftCard:SetPoint("TOPLEFT", 0, -110)
    UI.AddCardHeader(leftCard, "本图大秘境通关流水", "悬停看阵容")
    p.runRows = {}
    for i = 1, 8 do
        local row = CreateFrame("Button", nil, leftCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(392, 46)
        row:SetPoint("TOPLEFT", 10, -36 - (i - 1) * 52)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)
        row.t = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.t:SetPoint("TOPLEFT", 9, -7)
        row.s = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.s:SetPoint("BOTTOMLEFT", 9, 6)
        row.s:SetWidth(290)
        row.s:SetJustifyH("LEFT")
        row.s:SetWordWrap(false)
        row.s:SetTextColor(0.62, 0.56, 0.48)
        row.r = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.r:SetPoint("RIGHT", -9, 0)
        row:SetScript("OnEnter", function(s)
            if not s._run then return end
            s:SetBackdropBorderColor(0.95, 0.78, 0.36, 1)
            local r = s._run
            local lines = {
                string.format("耗时：%s · %s", AT.FormatShortDuration(r.durationSec or 0), r.onTime and "限时通关" or "超时完成"),
                "日期：" .. (r.date or r.weekKey or ""),
            }
            if #(r.party or {}) > 0 then
                table.insert(lines, "同队阵容：" .. table.concat(r.party, "、"))
            end
            UI.ShowSimpleTooltip(s, string.format("+%d %s", r.level or 0, r.mapName or ""), lines, "ANCHOR_RIGHT")
        end)
        row:SetScript("OnLeave", function(s)
            s:SetBackdropBorderColor(0.34, 0.28, 0.20, 0.78)
            if GameTooltip then GameTooltip:Hide() end
        end)
        p.runRows[i] = row
    end
    p.runEmpty = leftCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.runEmpty:SetPoint("CENTER", 0, 0)
    p.runEmpty:SetText("通关该地下城后将自动留存逐场流水与车队阵容")
    p.runEmpty:SetTextColor(0.58, 0.52, 0.44)

    local rightCard = Charts.CreateCard(p, 282, 466, Charts.COLORS.borderSubtle)
    rightCard:SetPoint("TOPLEFT", 420, -110)
    UI.AddCardHeader(rightCard, "本图最佳拍档")
    p.partBars = {}
    for i = 1, 5 do
        local row = Charts.CreateHorizontalBarRow(rightCard, 260, false)
        row:SetPoint("TOPLEFT", 10, -38 - (i - 1) * 52)
        p.partBars[i] = row
    end
    p.partEmpty = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.partEmpty:SetPoint("CENTER", 0, 0)
    p.partEmpty:SetWidth(220)
    p.partEmpty:SetText("通关该本后自动统计最默契车队拍档")
    p.partEmpty:SetTextColor(0.58, 0.52, 0.44)

    function p:Refresh(c, params)
        local mapID = params and params.mapID
        local ch = AT.Season.GetDungeonChronicle(c, mapID)
        if not ch or not ch.map then return end
        local m = ch.map
        local rate = (m.runsTotal or 0) > 0 and (m.runsTimed / m.runsTotal * 100) or 0
        self.crumb:SetBreadcrumb("赛季征途", "单本编年史：" .. (m.name or ""), string.format("%d 分", m.bestScore or 0))
        self.k1:SetData((m.bestLevel or 0) > 0 and ("+" .. m.bestLevel) or "--", m.bestOnTime and "已限时" or "未限时")
        self.k2:SetData(tostring(m.bestScore or 0), "当前最高计分")
        self.k3:SetData((m.runsTotal or 0) > 0 and string.format("%.1f%%", rate) or "--", string.format("%d / %d 限时", m.runsTimed or 0, m.runsTotal or 0))
        self.k4:SetData((m.bestDurationSec or 0) > 0 and AT.FormatShortDuration(m.bestDurationSec) or "--", (m.timeLimit or 0) > 0 and ("限时 " .. AT.FormatShortDuration(m.timeLimit)) or "")

        self.runEmpty:SetShown(#ch.runs == 0)
        for i = 1, 8 do
            local row = self.runRows[i]
            local r = ch.runs[i]
            if r then
                row._run = r
                local st = r.onTime and string.format("+%d 限时 +%d", r.level, math.max(1, r.upgrade or 1)) or string.format("+%d 超时", r.level)
                row.t:SetText(string.format("%s · %s", st, AT.FormatShortDuration(r.durationSec or 0)))
                row.t:SetTextColor(r.onTime and 0.43 or 0.92, r.onTime and 0.90 or 0.48, r.onTime and 0.60 or 0.46)
                row.s:SetText(#(r.party or {}) > 0 and ("队友：" .. table.concat(r.party, "、")) or (r.weekKey or ""))
                row.r:SetText((r.scoreGain or 0) > 0 and ("+" .. r.scoreGain .. " 分") or "")
                row.r:SetTextColor(0.95, 0.80, 0.45)
                row:Show()
            else
                row._run = nil
                row:Hide()
            end
        end

        local maxP = math.max(1, ch.topPartners[1] and ch.topPartners[1].runs or 1)
        self.partEmpty:SetShown(#ch.topPartners == 0)
        for i = 1, 5 do
            local pt = ch.topPartners[i]
            if pt then
                local pr = math.floor((pt.timed / math.max(1, pt.runs)) * 100)
                self.partBars[i]:SetRow(pt.name, string.format("%d场 · %d%%", pt.runs, pr), pt.runs / maxP, i == 1 and "gold" or "teal")
                self.partBars[i]:Show()
            else
                self.partBars[i]:Hide()
            end
        end
    end

    return p
end)

-- ============================================================================
-- DRILLDOWN 9: 车队战友档案 (season_buddy)
-- ============================================================================
UI.RegisterDrilldown("season_buddy", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)

    p.crumb = UI.CreateBreadcrumbBar(p)
    p.editNoteBtn = Charts.CreatePillButton(p.crumb, "编辑私人备注", 96, 22, function()
        if not p._buddyName then return end
        UI.ShowTextInputPopup("编辑战友备注：" .. p._buddyName, p._buddyNote or "", function(txt)
            AT.Season.SetTeammateNote(AT.GetCharacter(), p._buddyName, txt)
        end)
    end, true)
    p.editNoteBtn:SetPoint("RIGHT", -8, 0)
    p.crumb.right:ClearAllPoints()
    p.crumb.right:SetPoint("RIGHT", p.editNoteBtn, "LEFT", -8, 0)
    p.crumb.right:SetWidth(160)

    local kw = 169
    p.k1 = Charts.CreateKPICard(p, kw, 62, "并肩通关场次", Charts.COLORS.textGold, Charts.COLORS.borderGold)
    p.k1:SetPoint("TOPLEFT", 0, -40)
    p.k2 = Charts.CreateKPICard(p, kw, 62, "合作限时率", Charts.COLORS.textGreen)
    p.k2:SetPoint("LEFT", p.k1, "RIGHT", 8, 0)
    p.k3 = Charts.CreateKPICard(p, kw, 62, "最高同行层数", Charts.COLORS.textTeal)
    p.k3:SetPoint("LEFT", p.k2, "RIGHT", 8, 0)
    p.k4 = Charts.CreateKPICard(p, kw, 62, "累计并肩时长", Charts.COLORS.textPurple)
    p.k4:SetPoint("LEFT", p.k3, "RIGHT", 8, 0)

    local leftCard = Charts.CreateCard(p, 356, 466, Charts.COLORS.borderGold)
    leftCard:SetPoint("TOPLEFT", 0, -110)
    UI.AddCardHeader(leftCard, "各地下城合作胜率")
    p.mapBars = {}
    for i = 1, 8 do
        local row = Charts.CreateHorizontalBarRow(leftCard, 334, false)
        row:SetPoint("TOPLEFT", 10, -38 - (i - 1) * 48)
        p.mapBars[i] = row
    end
    p.mapEmpty = leftCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.mapEmpty:SetPoint("CENTER", 0, 0)
    p.mapEmpty:SetWidth(260)
    p.mapEmpty:SetText("同队通关大秘境后自动统计各本合作胜率")
    p.mapEmpty:SetTextColor(0.58, 0.52, 0.44)

    local rightCard = Charts.CreateCard(p, 338, 466, Charts.COLORS.borderSubtle)
    rightCard:SetPoint("TOPLEFT", 364, -110)
    UI.AddCardHeader(rightCard, "共同战绩与私人备注")
    p.noteBox = Charts.CreateCard(rightCard, 318, 48, Charts.COLORS.borderTeal)
    p.noteBox:SetPoint("TOPLEFT", 10, -36)
    p.noteTxt = p.noteBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.noteTxt:SetPoint("LEFT", 9, 0)
    p.noteTxt:SetWidth(300)
    p.noteTxt:SetJustifyH("LEFT")
    p.noteTxt:SetTextColor(0.52, 0.92, 0.88)

    p.runRows = {}
    for i = 1, 7 do
        local row = Charts.CreateCard(rightCard, 318, 44, Charts.COLORS.borderSubtle)
        row:SetPoint("TOPLEFT", 10, -94 - (i - 1) * 50)
        row.l = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.l:SetPoint("LEFT", 9, 0)
        row.r = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.r:SetPoint("RIGHT", -9, 0)
        p.runRows[i] = row
    end
    p.runEmpty = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.runEmpty:SetPoint("CENTER", 0, -40)
    p.runEmpty:SetWidth(260)
    p.runEmpty:SetText("暂无逐场同队流水记录")
    p.runEmpty:SetTextColor(0.58, 0.52, 0.44)

    function p:Refresh(c, params)
        local nm = params and params.name
        if not nm then return end
        self._buddyName = nm
        local d = AT.Season.GetTeammateDossier(c, nm)
        if not d then return end
        self._buddyNote = d.note or ""
        local tm = d.tm or { runs = #d.runs, timed = 0, highestKey = 0, durationSec = 0 }
        local rate = (tm.runs or 0) > 0 and ((tm.timed or 0) / tm.runs * 100) or 0

        self.crumb:SetBreadcrumb("赛季征途", "战友档案：" .. nm,
            d.winGain and string.format("胜率增益 %+.1f%%", d.winGain) or "")
        self.k1:SetData(tostring(tm.runs or 0) .. " 场", string.format("限时 %d 场", tm.timed or 0))
        self.k2:SetData(string.format("%.1f%%", rate), d.winGain and string.format("较全局 %+.1f%%", d.winGain) or "满 5 场算增益")
        self.k3:SetData((tm.highestKey or 0) > 0 and ("+" .. tm.highestKey) or "--", "共同最高层")
        self.k4:SetData(AT.FormatDuration(tm.durationSec or 0), "累计同行时长")

        self.noteTxt:SetText(d.note ~= "" and ("★ 备注：" .. d.note) or "暂无备注，点击右上角「编辑私人备注」添加。")

        self.mapEmpty:SetShown(#d.mapList == 0)
        for i = 1, 8 do
            local bm = d.mapList[i]
            if bm then
                local r = bm.timed / math.max(1, bm.runs)
                self.mapBars[i]:SetRow(bm.name, string.format("%d/%d (%.0f%%)", bm.timed, bm.runs, r * 100), r, r >= 0.8 and "green" or "gold")
                self.mapBars[i]:Show()
            else
                self.mapBars[i]:Hide()
            end
        end
        self.runEmpty:SetShown(#d.runs == 0)
        for i = 1, 7 do
            local row = self.runRows[i]
            local run = d.runs[i]
            if run then
                row.l:SetText(string.format("+%d %s", run.level or 0, run.mapName or ""))
                row.r:SetText(run.onTime and ("限时 · " .. AT.FormatShortDuration(run.durationSec or 0)) or "超时")
                row.r:SetTextColor(run.onTime and 0.43 or 0.92, run.onTime and 0.90 or 0.48, run.onTime and 0.60 or 0.46)
                row:Show()
            else
                row:Hide()
            end
        end
    end

    return p
end)

-- ============================================================================
-- DRILLDOWN 10: 团本 Boss 开荒详情 (season_boss)
-- ============================================================================
UI.RegisterDrilldown("season_boss", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)

    p.crumb = UI.CreateBreadcrumbBar(p)

    local kw = 169
    p.k1 = Charts.CreateKPICard(p, kw, 62, "累计开荒把数", Charts.COLORS.textGold, Charts.COLORS.borderGold)
    p.k1:SetPoint("TOPLEFT", 0, -40)
    p.k2 = Charts.CreateKPICard(p, kw, 62, "总击杀次数", Charts.COLORS.textGreen)
    p.k2:SetPoint("LEFT", p.k1, "RIGHT", 8, 0)
    p.k3 = Charts.CreateKPICard(p, kw, 62, "首杀前灭团", Charts.COLORS.textPurple)
    p.k3:SetPoint("LEFT", p.k2, "RIGHT", 8, 0)
    p.k4 = Charts.CreateKPICard(p, kw, 62, "开荒总耗时", Charts.COLORS.textTeal)
    p.k4:SetPoint("LEFT", p.k3, "RIGHT", 8, 0)

    local card = Charts.CreateCard(p, 702, 466, Charts.COLORS.borderGold)
    card:SetPoint("TOPLEFT", 0, -110)
    p.hdr = UI.AddCardHeader(card, "逐把开荒耗时曲线", "绿=击杀 · 紫=灭团")
    p.chart = Charts.CreateVerticalBarChart(card, 678, 178)
    p.chart:SetPoint("TOPLEFT", 12, -36)

    local logHdr = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    logHdr:SetPoint("TOPLEFT", 12, -228)
    logHdr:SetText("近期逐把尝试记录")
    logHdr:SetTextColor(0.94, 0.80, 0.48)

    p.pullRows = {}
    for i = 1, 8 do
        local col = (i - 1) % 2
        local r = math.floor((i - 1) / 2)
        local pr = Charts.CreateCard(card, 334, 42, Charts.COLORS.borderSubtle)
        pr:SetPoint("TOPLEFT", 12 + col * 344, -254 - r * 48)
        pr.l = pr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pr.l:SetPoint("LEFT", 10, 0)
        pr.r = pr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pr.r:SetPoint("RIGHT", -10, 0)
        pr.r:SetTextColor(0.62, 0.56, 0.48)
        p.pullRows[i] = pr
    end

    function p:Refresh(_, params)
        local b = params and params.boss
        if not b then return end
        self.crumb:SetBreadcrumb("赛季征途", "开荒详情：" .. (b.name or ""), (b.instanceName or "") .. " · " .. (b.diffShort or ""))
        local wipesCount = (b.kills or 0) > 0 and (b.wipesBeforeFirstKill or 0) or (b.wipes or 0)
        self.k1:SetData(tostring(b.pulls or 0) .. " 把", b.instanceName or "")
        self.k2:SetData(tostring(b.kills or 0) .. " 次", (b.kills or 0) > 0 and "已击杀" or "开荒中")
        self.k3:SetData(tostring(wipesCount) .. " 把", (b.kills or 0) > 0 and "至首杀灭团数" or "当前累计灭团")
        self.k4:SetData(AT.FormatDuration(b.totalPullSec or 0), "战斗累计投入")

        local phList = b.pullHistory or {}
        local series = {}
        for idx, ph in ipairs(phList) do
            table.insert(series, {
                label = "#" .. idx,
                value = math.max(1, math.floor((ph.durationSec or 0) / 60 * 10) / 10),
                accent = ph.win and "green" or "purple",
                tooltipTitle = string.format("第 %d 把 (%s)", idx, ph.win and "击杀" or "灭团"),
                tooltipLines = { "耗时：" .. AT.FormatDuration(ph.durationSec or 0), "日期：" .. (ph.date or "") },
            })
        end
        self.chart:SetData(series, "m", "尚无逐把尝试记录", false)

        for i = 1, 8 do
            local row = self.pullRows[i]
            local idx = #phList - i + 1
            local ph = idx >= 1 and phList[idx] or nil
            if ph then
                row.l:SetText(string.format("第 %d 把 · %s", idx, ph.win and (UI.CHECK_ICON .. " 击杀") or "灭团"))
                row.l:SetTextColor(ph.win and 0.43 or 0.80, ph.win and 0.90 or 0.62, ph.win and 0.60 or 0.96)
                row.r:SetText(string.format("%s · %s", AT.FormatShortDuration(ph.durationSec or 0), ph.date or ""))
                row:Show()
            else
                row:Hide()
            end
        end
    end

    return p
end)

-- ============================================================================
-- DRILLDOWN 11: 金币逐笔流水账本 & 生涯历史财富 (gold_ledger)
-- ============================================================================
UI.RegisterDrilldown("gold_ledger", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)
    p.mode = "all" -- "all" | "income" | "expense" | "wealth"
    p.page = 1

    p.crumb = UI.CreateBreadcrumbBar(p)

    p.bAll = Charts.CreatePillButton(p, "全部流水", 84, 24, function() p.mode = "all"; p.page = 1; p:Refresh(AT.GetCharacter()) end)
    p.bAll:SetPoint("TOPLEFT", 0, -40)
    p.bInc = Charts.CreatePillButton(p, "仅看收入", 84, 24, function() p.mode = "income"; p.page = 1; p:Refresh(AT.GetCharacter()) end)
    p.bInc:SetPoint("LEFT", p.bAll, "RIGHT", 6, 0)
    p.bExp = Charts.CreatePillButton(p, "仅看支出", 84, 24, function() p.mode = "expense"; p.page = 1; p:Refresh(AT.GetCharacter()) end)
    p.bExp:SetPoint("LEFT", p.bInc, "RIGHT", 6, 0)
    p.bWealth = Charts.CreatePillButton(p, "★ 生涯历史财富", 118, 24, function() p.mode = "wealth"; p.page = 1; p:Refresh(AT.GetCharacter()) end)
    p.bWealth:SetPoint("LEFT", p.bExp, "RIGHT", 6, 0)

    -- Standard Transaction View (for all / income / expense)
    local txView = CreateFrame("Frame", nil, p)
    txView:SetPoint("TOPLEFT", 0, -72)
    txView:SetSize(702, 504)
    p.txView = txView

    local leftCard = Charts.CreateCard(txView, 386, 504, Charts.COLORS.borderGold)
    leftCard:SetPoint("TOPLEFT", 0, 0)
    UI.AddCardHeader(leftCard, "近期金币收支明细")

    p.prevBtn = Charts.CreatePillButton(leftCard, "<", 24, 20, function() if p.page > 1 then p.page = p.page - 1; p:Refresh(AT.GetCharacter()) end end)
    p.prevBtn:SetPoint("TOPRIGHT", -62, -7)
    p.pageTxt = leftCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.pageTxt:SetPoint("LEFT", p.prevBtn, "RIGHT", 4, 0)
    p.pageTxt:SetWidth(28)
    p.pageTxt:SetJustifyH("CENTER")
    p.nextBtn = Charts.CreatePillButton(leftCard, ">", 24, 20, function() p.page = p.page + 1; p:Refresh(AT.GetCharacter()) end)
    p.nextBtn:SetPoint("TOPRIGHT", -8, -7)

    p.txRows = {}
    for i = 1, 10 do
        local row = Charts.CreateCard(leftCard, 366, 38, Charts.COLORS.borderSubtle)
        row:SetPoint("TOPLEFT", 10, -34 - (i - 1) * 44)
        row.l = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.l:SetPoint("LEFT", 10, 0)
        row.l:SetWidth(240)
        row.l:SetJustifyH("LEFT")
        row.l:SetWordWrap(false)
        row.r = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.r:SetPoint("RIGHT", -10, 0)
        p.txRows[i] = row
    end
    p.txEmpty = leftCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.txEmpty:SetPoint("CENTER", 0, 0)
    p.txEmpty:SetWidth(310)
    p.txEmpty:SetText("暂无装后逐笔流水；可切至上方「★ 生涯历史财富」查看建号以来的全部历史经济账")
    p.txEmpty:SetTextColor(0.58, 0.52, 0.44)

    local rightCard = Charts.CreateCard(txView, 308, 504, Charts.COLORS.borderSubtle)
    rightCard:SetPoint("TOPLEFT", 394, 0)
    UI.AddCardHeader(rightCard, "近期每日净收支走势（绿盈 / 红亏）")
    p.dayChart = Charts.CreateVerticalBarChart(rightCard, 288, 160)
    p.dayChart:SetPoint("TOPLEFT", 10, -34)

    local topHdr = rightCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    topHdr:SetPoint("TOPLEFT", 10, -210)
    topHdr:SetText("单笔最大收入 / 支出 TOP")
    topHdr:SetTextColor(0.94, 0.80, 0.48)

    p.topRows = {}
    for i = 1, 6 do
        local row = Charts.CreateCard(rightCard, 288, 36, Charts.COLORS.borderSubtle)
        row:SetPoint("TOPLEFT", 10, -238 - (i - 1) * 42)
        row.l = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.l:SetPoint("LEFT", 9, 0)
        row.r = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.r:SetPoint("RIGHT", -9, 0)
        p.topRows[i] = row
    end
    p.topEmpty = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.topEmpty:SetPoint("TOP", 0, -310)
    p.topEmpty:SetWidth(250)
    p.topEmpty:SetText("产生金币收支后自动汇总单笔 TOP 榜")
    p.topEmpty:SetTextColor(0.58, 0.52, 0.44)

    -- Day-1 Blizzard Lifetime Wealth View (mode == "wealth")
    local wealthView = Charts.CreateCard(p, 702, 504, Charts.COLORS.borderGold)
    wealthView:SetPoint("TOPLEFT", 0, -72)
    wealthView:Hide()
    p.wealthView = wealthView
    UI.AddCardHeader(wealthView, "建号以来生涯历史财富总账（直读暴雪角色生涯统计）")

    p.wPrev = Charts.CreatePillButton(wealthView, "<", 24, 20, function() if p.page > 1 then p.page = p.page - 1; p:Refresh(AT.GetCharacter()) end end)
    p.wPrev:SetPoint("TOPRIGHT", -62, -7)
    p.wPageTxt = wealthView:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.wPageTxt:SetPoint("LEFT", p.wPrev, "RIGHT", 4, 0)
    p.wPageTxt:SetWidth(28)
    p.wPageTxt:SetJustifyH("CENTER")
    p.wNext = Charts.CreatePillButton(wealthView, ">", 24, 20, function() p.page = p.page + 1; p:Refresh(AT.GetCharacter()) end)
    p.wNext:SetPoint("TOPRIGHT", -8, -7)

    p.wealthBars = {}
    for i = 1, 14 do
        local col = (i - 1) % 2
        local r = math.floor((i - 1) / 2)
        local row = Charts.CreateHorizontalBarRow(wealthView, 330, false)
        row:SetPoint("TOPLEFT", 12 + col * 346, -38 - r * 64)
        p.wealthBars[i] = row
    end
    p.wealthEmpty = wealthView:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.wealthEmpty:SetPoint("CENTER", 0, 0)
    p.wealthEmpty:SetText("当前角色暂无暴雪生涯财富记录")
    p.wealthEmpty:SetTextColor(0.58, 0.52, 0.44)

    function p:Refresh(c, params)
        if params and params._init then
            self.mode = params.mode or "all"
            self.page = 1
            params._init = false
        end
        self.crumb:SetBreadcrumb("低保与金簿", self.mode == "wealth" and "生涯历史财富总账" or "金币逐笔流水账本",
            "随身 " .. AT.FormatGoldCompact((c.gold and c.gold.current) or 0))
        self.bAll:SetActive(self.mode == "all")
        self.bInc:SetActive(self.mode == "income")
        self.bExp:SetActive(self.mode == "expense")
        self.bWealth:SetActive(self.mode == "wealth")

        local isWealth = (self.mode == "wealth")
        self.txView:SetShown(not isWealth)
        self.wealthView:SetShown(isWealth)

        if isWealth then
            local stats = AT.Life.GetLifetimeChronicleStats()
            local list = stats.wealth or {}
            local perPage = 14
            local maxPage = math.max(1, math.ceil(#list / perPage))
            if self.page > maxPage then self.page = maxPage end
            self.wPageTxt:SetText(string.format("%d/%d", self.page, maxPage))
            self.wealthEmpty:SetShown(#list == 0)
            local maxV = math.max(1, (list[1] and list[1].value) or 1)
            local startIdx = (self.page - 1) * perPage + 1
            for i = 1, perPage do
                local it = list[startIdx + i - 1]
                if it then
                    local ratio = it.value > 0 and (it.value / maxV) or 0.15
                    self.wealthBars[i]:SetRow(AT.TruncateUTF8(it.name, 14), it.display, ratio,
                        it.kind == "gold" and "gold" or "teal", nil,
                        it.name, { "暴雪生涯统计值：" .. it.display, "分类：" .. (it.catLabel ~= "" and it.catLabel or "财富") })
                    self.wealthBars[i]:Show()
                else
                    self.wealthBars[i]:Hide()
                end
            end
            return
        end

        local txs = AT.Vault.GetTransactions(c, self.mode)
        local perPage = 10
        local maxPage = math.max(1, math.ceil(#txs / perPage))
        if self.page > maxPage then self.page = maxPage end
        self.pageTxt:SetText(string.format("%d/%d", self.page, maxPage))
        self.txEmpty:SetShown(#txs == 0)

        local startIdx = (self.page - 1) * perPage + 1
        for i = 1, perPage do
            local row = self.txRows[i]
            local tx = txs[startIdx + i - 1]
            if tx then
                row.l:SetText(string.format("%s · %s", (tx.date or ""):sub(6), tx.label or ""))
                row.r:SetText(AT.FormatSignedGoldCompact(tx.delta or 0))
                row.r:SetTextColor((tx.delta or 0) >= 0 and 0.43 or 0.94, (tx.delta or 0) >= 0 and 0.90 or 0.48, (tx.delta or 0) >= 0 and 0.60 or 0.46)
                row:Show()
            else
                row:Hide()
            end
        end

        self.dayChart:SetData(AT.Vault.GetDailyNetSeries(c), "g", "收支累计后绘制每日走势", true)

        local topInc = AT.Vault.GetTopSingleTransactions(c, true, 3)
        local topExp = AT.Vault.GetTopSingleTransactions(c, false, 3)
        local combined = {}
        for _, t in ipairs(topInc) do table.insert(combined, t) end
        for _, t in ipairs(topExp) do table.insert(combined, t) end
        self.topEmpty:SetShown(#combined == 0)
        for i = 1, 6 do
            local row = self.topRows[i]
            local tx = combined[i]
            if tx then
                row.l:SetText(string.format("%s · %s", (tx.date or ""):sub(6), tx.label or ""))
                row.r:SetText(AT.FormatSignedGoldCompact(tx.delta or 0))
                row.r:SetTextColor((tx.delta or 0) >= 0 and 0.43 or 0.94, (tx.delta or 0) >= 0 and 0.90 or 0.48, (tx.delta or 0) >= 0 and 0.60 or 0.46)
                row:Show()
            else
                row:Hide()
            end
        end
    end

    return p
end)

-- ============================================================================
-- DRILLDOWN 12: 名望下级奖励预告 (life_renown)
-- ============================================================================
UI.RegisterDrilldown("life_renown", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)

    p.crumb = UI.CreateBreadcrumbBar(p)
    local card = Charts.CreateCard(p, 702, 536, Charts.COLORS.borderGold)
    card:SetPoint("TOPLEFT", 0, -40)
    p.bar = Charts.CreateHorizontalBarRow(card, 678, false)
    p.bar:SetPoint("TOPLEFT", 12, -16)

    local hdr = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hdr:SetPoint("TOPLEFT", 12, -62)
    hdr:SetText("即将解锁的名望奖励阶梯（悬停看详细说明）")
    hdr:SetTextColor(0.94, 0.80, 0.48)

    p.rwRows = {}
    for i = 1, 6 do
        local row = CreateFrame("Button", nil, card, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(678, 60)
        row:SetPoint("TOPLEFT", 12, -90 - (i - 1) * 68)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.icoSlot = Charts.CreateIconSlot(row, 38)
        row.icoSlot:SetPoint("LEFT", 10, 0)

        row.lv = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.lv:SetPoint("TOPLEFT", 58, -10)
        row.lv:SetTextColor(0.95, 0.80, 0.45)

        row.desc = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.desc:SetPoint("BOTTOMLEFT", 58, 10)
        row.desc:SetWidth(606)
        row.desc:SetJustifyH("LEFT")
        row.desc:SetWordWrap(false)

        row:SetScript("OnEnter", function(s)
            if not s._rw then return end
            s:SetBackdropBorderColor(0.95, 0.78, 0.36, 1)
            UI.ShowSimpleTooltip(s, string.format("名望 %d 级奖励", s._rw.level), {
                { s._rw.summary, 0.96, 0.88, 0.72 },
                (s._rw.desc and s._rw.desc ~= "") and s._rw.desc or nil,
            }, "ANCHOR_RIGHT")
        end)
        row:SetScript("OnLeave", function(s)
            s:SetBackdropBorderColor(0.34, 0.28, 0.20, 0.78)
            if GameTooltip then GameTooltip:Hide() end
        end)
        p.rwRows[i] = row
    end
    p.rwEmpty = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.rwEmpty:SetPoint("CENTER", 0, 0)
    p.rwEmpty:SetText("该阵营名望已满级，后续可继续获取巅峰宝箱！")
    p.rwEmpty:SetTextColor(0.45, 0.90, 0.61)

    function p:Refresh(_, params)
        local r = params and params.renown
        if not r then return end
        self.crumb:SetBreadcrumb("艾泽浮生录", "名望奖励：" .. (r.name or ""), string.format("名望 %d / %d", r.level or 0, r.maxLevel or 25))
        self.bar:SetRow(r.name, string.format("名望 %d / %d", r.level or 0, r.maxLevel or 25),
            (r.level or 0) / math.max(1, r.maxLevel or 25), r.isMax and "green" or "gold")
        local upcoming = AT.Life.GetRenownUpcomingRewards(r.id, r.level, r.maxLevel)
        self.rwEmpty:SetShown(#upcoming == 0)
        for i = 1, 6 do
            local row = self.rwRows[i]
            local u = upcoming[i]
            if u then
                row._rw = u
                row.icoSlot:SetIcon(u.icon, i == 1 and 4 or 3, nil, false)
                row.lv:SetText(string.format("名望 %d 级%s", u.level, i == 1 and " · 下级解锁" or ""))
                row.desc:SetText(u.summary)
                row:Show()
            else
                row._rw = nil
                row:Hide()
            end
        end
    end

    return p
end)

-- ============================================================================
-- DRILLDOWN 13: 完整编年史档案与随笔检索 (life_timeline)
-- ============================================================================
UI.RegisterDrilldown("life_timeline", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)
    p.kindFilter = "all"
    p.page = 1

    p.crumb = UI.CreateBreadcrumbBar(p)

    local filters = {
        { key = "all",     lbl = "全部" },
        { key = "grudge",  lbl = "怨念圆梦" },
        { key = "mplus",   lbl = "大秘境" },
        { key = "vault",   lbl = "宏伟宝库" },
        { key = "explore", lbl = "探索成就" },
        { key = "note",    lbl = "旅途随笔" },
    }
    p.fBtns = {}
    local fx = 0
    for _, f in ipairs(filters) do
        local b = Charts.CreatePillButton(p, f.lbl, 76, 24, function()
            p.kindFilter = f.key; p.page = 1; p:Refresh(AT.GetCharacter())
        end)
        b:SetPoint("TOPLEFT", fx, -40)
        fx = fx + 82
        p.fBtns[f.key] = b
    end

    p.prevBtn = Charts.CreatePillButton(p, "<", 24, 24, function()
        if p.page > 1 then p.page = p.page - 1; p:Refresh(AT.GetCharacter()) end
    end)
    p.prevBtn:SetPoint("TOPRIGHT", -64, -40)
    p.pageTxt = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.pageTxt:SetPoint("LEFT", p.prevBtn, "RIGHT", 4, 0)
    p.pageTxt:SetWidth(30)
    p.pageTxt:SetJustifyH("CENTER")
    p.nextBtn = Charts.CreatePillButton(p, ">", 24, 24, function()
        p.page = p.page + 1; p:Refresh(AT.GetCharacter())
    end)
    p.nextBtn:SetPoint("TOPRIGHT", 0, -40)

    local kindColors = {
        grudge  = { 0.75, 0.48, 0.96 },
        mplus   = { 0.94, 0.74, 0.32 },
        vault   = { 0.43, 0.89, 0.60 },
        raid    = { 0.92, 0.46, 0.46 },
        explore = { 0.30, 0.84, 0.80 },
        note    = { 0.48, 0.88, 0.84 },
    }

    local card = Charts.CreateCard(p, 702, 504, Charts.COLORS.borderGold)
    card:SetPoint("TOPLEFT", 0, -72)
    p.rows = {}
    for i = 1, 8 do
        local row = CreateFrame("Button", nil, card, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(682, 52)
        row:SetPoint("TOPLEFT", 10, -12 - (i - 1) * 60)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.bar = row:CreateTexture(nil, "OVERLAY")
        row.bar:SetPoint("TOPLEFT", 0, 0)
        row.bar:SetPoint("BOTTOMLEFT", 0, 0)
        row.bar:SetWidth(3)

        row.t = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.t:SetPoint("TOPLEFT", 12, -8)
        row.t:SetWidth(550)
        row.t:SetJustifyH("LEFT")
        row.t:SetWordWrap(false)

        row.d = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.d:SetPoint("BOTTOMLEFT", 12, 7)
        row.d:SetWidth(550)
        row.d:SetJustifyH("LEFT")
        row.d:SetWordWrap(false)
        row.d:SetTextColor(0.62, 0.56, 0.48)

        row.date = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.date:SetPoint("TOPRIGHT", -10, -9)
        row.date:SetTextColor(0.56, 0.50, 0.42)

        row:SetScript("OnEnter", function(s)
            if not s._ev then return end
            s:SetBackdropBorderColor(0.95, 0.78, 0.36, 1)
            UI.ShowSimpleTooltip(s, s._ev.title or "", {
                s._ev.detail ~= "" and s._ev.detail or nil,
                s._ev.date ~= "" and ("时间：" .. s._ev.date) or nil,
            }, "ANCHOR_RIGHT")
        end)
        row:SetScript("OnLeave", function(s)
            s:SetBackdropBorderColor(0.34, 0.28, 0.20, 0.78)
            if GameTooltip then GameTooltip:Hide() end
        end)
        p.rows[i] = row
    end
    p.emptyTxt = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.emptyTxt:SetPoint("CENTER", 0, 0)
    p.emptyTxt:SetWidth(360)
    p.emptyTxt:SetText("该分类下暂无记录，可点击左下角「记随笔」写下第一条旅途印象")
    p.emptyTxt:SetTextColor(0.58, 0.52, 0.44)

    function p:Refresh(c)
        for k, b in pairs(self.fBtns) do b:SetActive(k == self.kindFilter) end
        local all = (c.life and c.life.timeline) or {}
        local list = {}
        for _, ev in ipairs(all) do
            if self.kindFilter == "all" or ev.kind == self.kindFilter then
                table.insert(list, ev)
            end
        end
        self.crumb:SetBreadcrumb("行者小传", "完整编年史档案", string.format("共 %d 条记录", #list))
        local perPage = 8
        local maxPage = math.max(1, math.ceil(#list / perPage))
        if self.page > maxPage then self.page = maxPage end
        self.pageTxt:SetText(string.format("%d/%d", self.page, maxPage))
        self.emptyTxt:SetShown(#list == 0)
        local startIdx = (self.page - 1) * perPage + 1
        for i = 1, perPage do
            local row = self.rows[i]
            local ev = list[startIdx + i - 1]
            if ev then
                row._ev = ev
                local kc = kindColors[ev.kind] or { 0.94, 0.74, 0.32 }
                row.bar:SetColorTexture(kc[1], kc[2], kc[3], 1)
                row.t:SetText(ev.title or "")
                row.d:SetText(ev.detail or "")
                row.date:SetText(ev.date or "")
                row:Show()
            else
                row._ev = nil
                row:Hide()
            end
        end
    end

    return p
end)

-- ============================================================================
-- DRILLDOWN 14: 生涯趣味百科 (life_stats) — 奇葩死法 / 战斗与战场 / 世界与生活
-- ============================================================================
UI.RegisterDrilldown("life_stats", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)
    p.subMode = "deaths" -- "deaths" | "combat" | "world" | "wealth"
    p.searchQuery = ""
    p.page = 1

    p.crumb = UI.CreateBreadcrumbBar(p)

    local tabs = {
        { key = "deaths", lbl = "奇葩死法榜", w = 94 },
        { key = "combat", lbl = "战斗与战场", w = 94 },
        { key = "world",  lbl = "世界与生活", w = 94 },
        { key = "wealth", lbl = "历史经济账", w = 94 },
    }
    p.tabBtns = {}
    local tx = 0
    for _, tb in ipairs(tabs) do
        local b = Charts.CreatePillButton(p, tb.lbl, tb.w, 24, function()
            p.subMode = tb.key; p.page = 1; p:Refresh(AT.GetCharacter())
        end)
        b:SetPoint("TOPLEFT", tx, -40)
        tx = tx + tb.w + 6
        p.tabBtns[tb.key] = b
    end

    p.searchBox = Charts.CreateSearchBox(p, 150, 24, "搜索统计项...", function(txt)
        p.searchQuery = txt; p.page = 1; p:Refresh(AT.GetCharacter())
    end)
    p.searchBox:SetPoint("LEFT", tx + 4, 0)
    p.searchBox:ClearAllPoints()
    p.searchBox:SetPoint("TOPLEFT", tx + 4, -40)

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
    p.hdr = UI.AddCardHeader(card, "暴雪生涯统计百科（建号以来完整留档）")

    p.bars = {}
    for i = 1, 14 do
        local col = (i - 1) % 2
        local r = math.floor((i - 1) / 2)
        local row = Charts.CreateHorizontalBarRow(card, 330, false)
        row:SetPoint("TOPLEFT", 12 + col * 346, -38 - r * 64)
        p.bars[i] = row
    end
    p.emptyTxt = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.emptyTxt:SetPoint("CENTER", 0, 0)
    p.emptyTxt:SetText("当前分类或关键词下暂无非零生涯记录")
    p.emptyTxt:SetTextColor(0.58, 0.52, 0.44)

    function p:Refresh(_, params)
        if params and params._init then
            self.subMode = params.subMode or "deaths"
            self.page = 1
            params._init = false
        end
        for k, b in pairs(self.tabBtns) do b:SetActive(k == self.subMode) end
        local data = AT.Life.GetLifetimeChronicleStats()
        local rawList = data[self.subMode] or {}
        local q = (self.searchQuery or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        local list = {}
        for _, it in ipairs(rawList) do
            if q == "" or (it.name or ""):lower():find(q, 1, true) or (it.catLabel or ""):lower():find(q, 1, true) then
                table.insert(list, it)
            end
        end

        local modeNames = { deaths = "奇葩死法榜", combat = "战斗与战场", world = "世界与生活", wealth = "历史经济账" }
        local modeAccents = { deaths = "red", combat = "purple", world = "teal", wealth = "gold" }
        self.crumb:SetBreadcrumb("艾泽浮生录", "生涯趣味百科 · " .. (modeNames[self.subMode] or ""),
            string.format("已收录 %d 项真实记录", #list))

        local perPage = 14
        local maxPage = math.max(1, math.ceil(#list / perPage))
        if self.page > maxPage then self.page = maxPage end
        self.pageTxt:SetText(string.format("%d/%d", self.page, maxPage))
        self.emptyTxt:SetShown(#list == 0)

        local maxV = math.max(1, (list[1] and list[1].value) or 1)
        local startIdx = (self.page - 1) * perPage + 1
        for i = 1, perPage do
            local it = list[startIdx + i - 1]
            if it then
                local ratio = it.value > 0 and (it.value / maxV) or 0.20
                self.bars[i]:SetRow(AT.TruncateUTF8(it.name, 14), it.display, ratio,
                    i <= 2 and "gold" or (modeAccents[self.subMode] or "teal"), nil,
                    it.name, { "暴雪官方生涯记录：" .. it.display, "所属分类：" .. (it.catLabel ~= "" and it.catLabel or "综合") })
                self.bars[i]:Show()
            else
                self.bars[i]:Hide()
            end
        end
    end

    return p
end)

-- ============================================================================
-- DRILLDOWN 15: 伟业荣誉墙与头衔收藏柜 (explore_honors)
-- ============================================================================
UI.RegisterDrilldown("explore_honors", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)
    p.subMode = "seasonal" -- "seasonal" | "feats" | "legacy" | "titles"
    p.searchQuery = ""
    p.page = 1

    p.crumb = UI.CreateBreadcrumbBar(p)

    local tabs = {
        { key = "seasonal", lbl = "★ 赛季荣耀", w = 96 },
        { key = "feats",    lbl = "光辉伟业",   w = 84 },
        { key = "legacy",   lbl = "绝版纪念",   w = 84 },
        { key = "titles",   lbl = "头衔收藏柜", w = 94 },
    }
    p.tabBtns = {}
    local tx = 0
    for _, tb in ipairs(tabs) do
        local b = Charts.CreatePillButton(p, tb.lbl, tb.w, 24, function()
            p.subMode = tb.key; p.page = 1; p:Refresh(AT.GetCharacter())
        end)
        b:SetPoint("TOPLEFT", tx, -40)
        tx = tx + tb.w + 6
        p.tabBtns[tb.key] = b
    end

    p.searchBox = Charts.CreateSearchBox(p, 166, 24, "搜索伟业或头衔...", function(txt)
        p.searchQuery = txt; p.page = 1; p:Refresh(AT.GetCharacter())
    end)
    p.searchBox:SetPoint("TOPLEFT", tx + 4, -40)

    p.prevBtn = Charts.CreatePillButton(p, "<", 24, 24, function() if p.page > 1 then p.page = p.page - 1; p:Refresh(AT.GetCharacter()) end end)
    p.prevBtn:SetPoint("TOPRIGHT", -64, -40)
    p.pageTxt = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.pageTxt:SetPoint("LEFT", p.prevBtn, "RIGHT", 4, 0)
    p.pageTxt:SetWidth(30)
    p.pageTxt:SetJustifyH("CENTER")
    p.nextBtn = Charts.CreatePillButton(p, ">", 24, 24, function() p.page = p.page + 1; p:Refresh(AT.GetCharacter()) end)
    p.nextBtn:SetPoint("TOPRIGHT", 0, -40)

    -- Achievement Cards Panel (for seasonal / feats / legacy)
    local achCard = Charts.CreateCard(p, 702, 504, Charts.COLORS.borderGold)
    achCard:SetPoint("TOPLEFT", 0, -72)
    p.achCard = achCard

    p.achRows = {}
    for i = 1, 14 do
        local col = (i - 1) % 2
        local r = math.floor((i - 1) / 2)
        local row = CreateFrame("Button", nil, achCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(336, 62)
        row:SetPoint("TOPLEFT", 10 + col * 346, -12 - r * 69)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.icoSlot = Charts.CreateIconSlot(row, 38)
        row.icoSlot:SetPoint("LEFT", 8, 0)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 54, -9)
        row.name:SetWidth(206)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.date = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.date:SetPoint("TOPRIGHT", -8, -10)
        row.date:SetTextColor(0.95, 0.80, 0.45)

        row.desc = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.desc:SetPoint("BOTTOMLEFT", 54, 9)
        row.desc:SetWidth(272)
        row.desc:SetJustifyH("LEFT")
        row.desc:SetWordWrap(false)
        row.desc:SetTextColor(0.62, 0.56, 0.48)

        row:SetScript("OnEnter", function(s)
            if not s._ach then return end
            s:SetBackdropBorderColor(0.96, 0.80, 0.36, 1)
            UI.ShowAchievementTooltip(s, s._ach.id, {
                s._ach.dateStr ~= "" and ("达成日期：" .. s._ach.dateStr) or nil,
                { "左键：打开系统成就页  |  Shift+左键：发聊天链接", 0.45, 0.89, 0.85 },
            }, "ANCHOR_RIGHT")
        end)
        row:SetScript("OnLeave", function(s)
            s:SetBackdropBorderColor(0.34, 0.28, 0.20, 0.78)
            if GameTooltip then GameTooltip:Hide() end
        end)
        row:SetScript("OnClick", function(s)
            if not s._ach then return end
            if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                AT.Life.LinkAchievement(s._ach.id)
            else
                AT.Life.OpenAchievementInUI(s._ach.id)
            end
        end)
        p.achRows[i] = row
    end
    p.achEmpty = achCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.achEmpty:SetPoint("CENTER", 0, 0)
    p.achEmpty:SetWidth(360)
    p.achEmpty:SetText("当前分类下暂无已获得成就，可切换「光辉伟业」「绝版纪念」或「头衔收藏柜」查看")
    p.achEmpty:SetTextColor(0.58, 0.52, 0.44)

    -- Titles Closet Panel (mode == "titles")
    local titleCard = Charts.CreateCard(p, 702, 504, Charts.COLORS.borderGold)
    titleCard:SetPoint("TOPLEFT", 0, -72)
    titleCard:Hide()
    p.titleCard = titleCard

    p.titleRows = {}
    for i = 1, 16 do
        local col = (i - 1) % 2
        local r = math.floor((i - 1) / 2)
        local row = Charts.CreateCard(titleCard, 336, 52, Charts.COLORS.borderSubtle)
        row:SetPoint("TOPLEFT", 10 + col * 346, -12 - r * 60)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 10, -8)
        row.name:SetWidth(246)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.preview = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.preview:SetPoint("BOTTOMLEFT", 10, 7)
        row.preview:SetWidth(246)
        row.preview:SetJustifyH("LEFT")
        row.preview:SetWordWrap(false)
        row.preview:SetTextColor(0.62, 0.56, 0.48)

        row.eqBtn = Charts.CreatePillButton(row, "佩戴", 56, 24, function()
            if not row._title then return end
            if row._title.active then
                AT.Life.EquipTitle(0)
            else
                AT.Life.EquipTitle(row._title.id)
            end
            p:Refresh(AT.GetCharacter())
        end)
        row.eqBtn:SetPoint("RIGHT", -8, 0)
        p.titleRows[i] = row
    end
    p.titleEmpty = titleCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.titleEmpty:SetPoint("CENTER", 0, 0)
    p.titleEmpty:SetText("当前搜索条件下暂无已解锁头衔")
    p.titleEmpty:SetTextColor(0.58, 0.52, 0.44)

    function p:Refresh(_, params)
        if params and params._init then
            self.subMode = params.subMode or "seasonal"
            self.page = 1
            params._init = false
        end
        for k, b in pairs(self.tabBtns) do b:SetActive(k == self.subMode) end

        local isTitles = (self.subMode == "titles")
        self.achCard:SetShown(not isTitles)
        self.titleCard:SetShown(isTitles)

        local q = (self.searchQuery or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")

        if isTitles then
            local td = AT.Life.GetEarnedTitles()
            local list = {}
            for _, it in ipairs(td.items) do
                if q == "" or it.name:lower():find(q, 1, true) or it.preview:lower():find(q, 1, true) then
                    table.insert(list, it)
                end
            end
            self.crumb:SetBreadcrumb("探索与成就", "头衔收藏柜", string.format("已解锁 %d 个头衔", td.total))
            local perPage = 16
            local maxPage = math.max(1, math.ceil(#list / perPage))
            if self.page > maxPage then self.page = maxPage end
            self.pageTxt:SetText(string.format("%d/%d", self.page, maxPage))
            self.titleEmpty:SetShown(#list == 0)
            local startIdx = (self.page - 1) * perPage + 1
            for i = 1, perPage do
                local row = self.titleRows[i]
                local it = list[startIdx + i - 1]
                if it then
                    row._title = it
                    row:SetBackdropBorderColor(it.active and 0.95 or 0.34, it.active and 0.78 or 0.28, it.active and 0.36 or 0.20, 0.90)
                    row.name:SetText((it.active and (UI.CHECK_ICON .. " ") or "") .. it.name)
                    row.name:SetTextColor(it.active and 1 or 0.94, it.active and 0.87 or 0.88, it.active and 0.54 or 0.78)
                    row.preview:SetText("效果：" .. it.preview)
                    row.eqBtn.label:SetText(it.active and "卸下" or "佩戴")
                    row.eqBtn:SetActive(it.active)
                    row:Show()
                else
                    row._title = nil
                    row:Hide()
                end
            end
            return
        end

        local hw = AT.Life.GetHonorWall()
        local rawList = hw[self.subMode] or {}
        local list = {}
        for _, it in ipairs(rawList) do
            if q == "" or it.name:lower():find(q, 1, true) or it.desc:lower():find(q, 1, true) then
                table.insert(list, it)
            end
        end
        local labels = { seasonal = "历代赛季荣耀（引领潮流/千钧一发/钥石大师）", feats = "光辉伟业荣誉墙", legacy = "绝版历史纪念" }
        self.crumb:SetBreadcrumb("探索与成就", labels[self.subMode] or "伟业荣誉墙",
            string.format("已达成 %d 项", #rawList))

        local perPage = 14
        local maxPage = math.max(1, math.ceil(#list / perPage))
        if self.page > maxPage then self.page = maxPage end
        self.pageTxt:SetText(string.format("%d/%d", self.page, maxPage))
        self.achEmpty:SetShown(#list == 0)

        local startIdx = (self.page - 1) * perPage + 1
        for i = 1, perPage do
            local row = self.achRows[i]
            local it = list[startIdx + i - 1]
            if it then
                row._ach = it
                row.icoSlot:SetIcon(it.icon, self.subMode == "seasonal" and 5 or 4, UI.CHECK_TEX, false)
                row.name:SetText(it.name)
                row.name:SetTextColor(1, 0.90, 0.62)
                row.date:SetText(it.dateStr ~= "" and it.dateStr or "")
                row.desc:SetText(it.desc ~= "" and it.desc or (it.catLabel ~= "" and it.catLabel or "光辉纪念"))
                row:Show()
            else
                row._ach = nil
                row:Hide()
            end
        end
    end

    return p
end)
