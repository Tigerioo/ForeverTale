-- ForeverTale: Chapter 4 — Wonders Hub, 3D Transmog Studio, 3D Mount Museum & Season Time Mirror (854x600)
-- Accordion sub-views: "hub" (藏品与怨念) | "studio" (3D幻化试衣间) | "museum" (3D坐骑展馆) | "mirror" (装等时光镜)

local _, AT = ...
local L = AT.L
local UI = AT.UI
local VV = AT.VisualViews

UI.RegisterChapter("wonders", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)
    p.subMode = "hub"

    -- Mount Museum state
    p.mmFilter = "all" -- "all" | "owned" | "unowned" | "fav"
    p.mmQuery = ""
    p.mmPage = 1
    p.mmSelected = nil

    -- Season Time Mirror state
    p.snapIdx = 1
    p.replaying = false
    p.replayTicker = nil

    local hubHost    = CreateFrame("Frame", nil, p); hubHost:SetAllPoints(p)
    local studioHost = CreateFrame("Frame", nil, p); studioHost:SetAllPoints(p); studioHost:Hide()
    local museumHost = CreateFrame("Frame", nil, p); museumHost:SetAllPoints(p); museumHost:Hide()
    local mirrorHost = CreateFrame("Frame", nil, p); mirrorHost:SetAllPoints(p); mirrorHost:Hide()

    -- ========================================================================
    -- SUB-VIEW 1: 藏品与怨念总览 (hub)
    -- ========================================================================
    p.hubStrip = UI.CreateTopStrip(hubHost)

    local colSpecs = {
        { key = "mounts",       title = "坐骑收藏 >",   col = Charts.COLORS.textPurple, drill = "mounts" },
        { key = "transmog",     title = "幻化外观 >",   col = Charts.COLORS.textTeal,   drill = "transmog" },
        { key = "pets",         title = "战斗宠物 >",   col = Charts.COLORS.textGreen,  drill = "pets" },
        { key = "toys",         title = "玩具箱 >",     col = Charts.COLORS.textBlue,   drill = "toys" },
        { key = "trading_post", title = "本月商栈 >",   col = Charts.COLORS.textGold,   drill = "tradingpost" },
    }
    p.colTiles = {}
    for i, cs in ipairs(colSpecs) do
        local tile = Charts.CreateCard(hubHost, 164, 78, Charts.COLORS.borderSubtle)
        tile:SetPoint("TOPLEFT", (i - 1) * 172, -40)
        tile.t = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tile.t:SetPoint("TOP", 0, -9)
        tile.t:SetText(cs.title)
        tile.t:SetTextColor(0.72, 0.66, 0.56)

        tile.v = tile:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        tile.v:SetPoint("CENTER", 0, 1)
        tile.v:SetTextColor(cs.col[1], cs.col[2], cs.col[3])

        tile.s = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tile.s:SetPoint("BOTTOM", 0, 8)
        tile.s:SetTextColor(0.58, 0.52, 0.44)

        UI.MakeClickable(tile, function() UI.OpenDrilldown(cs.drill) end)
        p.colTiles[i] = tile
    end

    -- Left: Rare Drop Grudge Ledger (518 x 474)
    local grudgeCard = Charts.CreateCard(hubHost, 518, 474, Charts.COLORS.borderGold)
    grudgeCard:SetPoint("TOPLEFT", 0, -126)
    UI.AddCardHeader(grudgeCard, "稀有掉落「怨念账本」")

    local addGrudgeBtn = Charts.CreatePillButton(grudgeCard, "+ 新增追踪", 84, 22, UI.ShowGrudgePopup, true)
    addGrudgeBtn:SetPoint("TOPRIGHT", -10, -6)

    p.grudgeRows = {}
    for i = 1, 5 do
        local row = CreateFrame("Button", nil, grudgeCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(498, 78)
        row:SetPoint("TOPLEFT", 10, -36 - (i - 1) * 84)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.ico = Charts.CreateIconSlot(row, 42)
        row.ico:SetPoint("TOPLEFT", 10, -10)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 60, -9)
        row.name:SetWidth(272)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.attempts = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.attempts:SetPoint("TOPRIGHT", -10, -9)
        row.attempts:SetTextColor(0.98, 0.80, 0.36)

        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.sub:SetPoint("TOPLEFT", 60, -29)
        row.sub:SetWidth(426)
        row.sub:SetJustifyH("LEFT")
        row.sub:SetWordWrap(false)
        row.sub:SetTextColor(0.64, 0.58, 0.48)

        row.btnPlus = Charts.CreatePillButton(row, "+1次", 46, 20, nil)
        row.btnPlus:SetPoint("BOTTOMLEFT", 60, 7)

        row.btnPin = Charts.CreatePillButton(row, "钉选HUD", 64, 20, nil)
        row.btnPin:SetPoint("LEFT", row.btnPlus, "RIGHT", 6, 0)

        row.btnWin = Charts.CreatePillButton(row, "圆梦!", 52, 20, nil, true)
        row.btnWin:SetPoint("LEFT", row.btnPin, "RIGHT", 6, 0)

        row.btnDel = Charts.CreatePillButton(row, "移除", 44, 20, nil)
        row.btnDel:SetPoint("BOTTOMRIGHT", -10, 7)

        row:SetScript("OnEnter", function(s)
            if not s._target then return end
            s:SetBackdropBorderColor(0.96, 0.80, 0.36, 1)
            if s._target.itemID and s._target.itemID > 0 then
                UI.ShowItemTooltip(s, nil, s._target.itemID, {
                    { "点击查看跨战团角色刷本拆解与历史击杀来源", 0.48, 0.90, 0.86 },
                }, "ANCHOR_RIGHT")
            end
        end)
        row:SetScript("OnLeave", function(s)
            if GameTooltip then GameTooltip:Hide() end
            s:SetBackdropBorderColor(0.34, 0.28, 0.20, 0.78)
        end)
        row:SetScript("OnClick", function(s)
            if s._target then UI.OpenDrilldown("grudge_detail", { target = s._target }) end
        end)
        p.grudgeRows[i] = row
    end
    p.grudgeEmpty = grudgeCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.grudgeEmpty:SetPoint("CENTER", 0, 0)
    p.grudgeEmpty:SetText("点击右上角「+ 新增追踪」添加心仪的坐骑或稀有掉落")
    p.grudgeEmpty:SetTextColor(0.58, 0.52, 0.44)

    -- Right Top: Weekly Warband CD Check (326 x 288)
    local cdCard = Charts.CreateCard(hubHost, 326, 288, Charts.COLORS.borderSubtle)
    cdCard:SetPoint("TOPLEFT", 528, -126)
    UI.AddCardHeader(cdCard, "本周战团可刷 CD 提醒")

    p.cdRows = {}
    for i = 1, 5 do
        local row = Charts.CreateCard(cdCard, 306, 44, Charts.COLORS.borderSubtle)
        row:SetPoint("TOPLEFT", 10, -34 - (i - 1) * 49)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 8, -6)
        row.cnt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.cnt:SetPoint("TOPRIGHT", -8, -7)
        row.cnt:SetTextColor(0.96, 0.82, 0.44)
        row.insts = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.insts:SetPoint("BOTTOMLEFT", 8, 6)
        row.insts:SetWidth(290)
        row.insts:SetJustifyH("LEFT")
        row.insts:SetWordWrap(false)
        row.insts:SetTextColor(0.62, 0.56, 0.48)
        p.cdRows[i] = row
    end

    -- Right Bottom: 3D Visual Studios Quick Entry Card (326 x 176)
    local quickCard = Charts.CreateCard(hubHost, 326, 176, Charts.COLORS.borderGold)
    quickCard:SetPoint("TOPLEFT", 528, -424)
    UI.AddCardHeader(quickCard, "★ 3D 藏品体验馆")

    local qBtns = {
        { label = "★ 3D 幻化试衣间 — 自由混搭与保存方案 >", sub = "studio", accent = true },
        { label = "★ 全页 3D 坐骑展馆 — 360° 赏鉴与召唤 >", sub = "museum", accent = false },
        { label = "◆ 赛季装等时光镜 — 装备快照与变装回放 >", sub = "mirror", accent = false },
    }
    for i, qb in ipairs(qBtns) do
        local b = Charts.CreatePillButton(quickCard, qb.label, 306, 36, function()
            UI.SelectTab("wonders", qb.sub)
        end, qb.accent)
        b:SetPoint("TOPLEFT", 10, -38 - (i - 1) * 44)
    end

    -- ========================================================================
    -- SUB-VIEW 3: 全页 3D 坐骑展馆 (museum — 854 x 600)
    -- ========================================================================
    local mmLeft = Charts.CreateCard(museumHost, 524, 600, Charts.COLORS.borderSubtle)
    mmLeft:SetPoint("TOPLEFT", 0, 0)

    local mmFilters = {
        { key = "all",     label = "全部",   w = 48 },
        { key = "owned",   label = "已收集", w = 58 },
        { key = "unowned", label = "未收集", w = 58 },
        { key = "fav",     label = "偏好",   w = 48 },
    }
    p.mmFilterBtns = {}
    local mfx = 10
    for _, fl in ipairs(mmFilters) do
        local fb = Charts.CreatePillButton(mmLeft, fl.label, fl.w, 22, function()
            p.mmFilter = fl.key; p.mmPage = 1; p:Refresh(AT.GetCharacter())
        end)
        fb:SetPoint("TOPLEFT", mfx, -10)
        p.mmFilterBtns[fl.key] = fb
        mfx = mfx + fl.w + 5
    end

    p.mmSearch = Charts.CreateSearchBox(mmLeft, 186, 22, "搜索坐骑名/出处...", function(q)
        p.mmQuery = q; p.mmPage = 1; p:Refresh(AT.GetCharacter())
    end)
    p.mmSearch:SetPoint("TOPLEFT", mfx + 4, -10)

    p.mmPrev = Charts.CreatePillButton(mmLeft, "<", 24, 22, function()
        if p.mmPage > 1 then p.mmPage = p.mmPage - 1; p:Refresh(AT.GetCharacter()) end
    end)
    p.mmPrev:SetPoint("TOPRIGHT", -74, -10)

    p.mmPageTxt = mmLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.mmPageTxt:SetPoint("LEFT", p.mmPrev, "RIGHT", 3, 0)
    p.mmPageTxt:SetWidth(36)
    p.mmPageTxt:SetJustifyH("CENTER")

    p.mmNext = Charts.CreatePillButton(mmLeft, ">", 24, 22, function()
        p.mmPage = p.mmPage + 1; p:Refresh(AT.GetCharacter())
    end)
    p.mmNext:SetPoint("TOPRIGHT", -10, -10)

    -- 4 x 4 Gallery Grid (16 tiles per page, 122 x 130 each)
    p.mmTiles = {}
    for i = 1, 16 do
        local col = (i - 1) % 4
        local rowIdx = math.floor((i - 1) / 4)
        local tile = CreateFrame("Button", nil, mmLeft, BackdropTemplateMixin and "BackdropTemplate" or nil)
        tile:SetSize(121, 131)
        tile:SetPoint("TOPLEFT", 10 + col * 127, -42 - rowIdx * 138)
        Charts.ApplyBox(tile, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        tile.ico = Charts.CreateIconSlot(tile, 54)
        tile.ico:SetPoint("TOP", 0, -14)

        tile.fav = tile:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        tile.fav:SetPoint("TOPRIGHT", -6, -5)
        tile.fav:SetText("★")
        tile.fav:SetTextColor(0.98, 0.80, 0.30)
        tile.fav:Hide()

        tile.name = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tile.name:SetPoint("TOP", tile.ico, "BOTTOM", 0, -8)
        tile.name:SetWidth(110)
        tile.name:SetJustifyH("CENTER")
        tile.name:SetWordWrap(true)

        tile.status = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tile.status:SetPoint("BOTTOM", 0, 7)

        tile:SetScript("OnEnter", function(s)
            if not s._mount then return end
            s:SetBackdropBorderColor(0.98, 0.82, 0.36, 1)
            UI.ShowSpellTooltip(s, s._mount.spellID, {
                { "左键：在右侧 3D 展台赏鉴", 0.48, 0.90, 0.86 },
            }, "ANCHOR_RIGHT")
        end)
        tile:SetScript("OnLeave", function(s)
            if GameTooltip then GameTooltip:Hide() end
            local isSel = (p.mmSelected and s._mount and p.mmSelected.mountID == s._mount.mountID)
            s:SetBackdropBorderColor(isSel and 0.96 or 0.34, isSel and 0.80 or 0.28, isSel and 0.36 or 0.20, 0.92)
        end)
        tile:SetScript("OnClick", function(s)
            if not s._mount then return end
            if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                AT.Grudge.LinkMount(s._mount.spellID)
                return
            end
            p.mmSelected = s._mount
            p:Refresh(AT.GetCharacter())
        end)
        p.mmTiles[i] = tile
    end
    p.mmEmpty = mmLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.mmEmpty:SetPoint("CENTER", 0, 0)
    p.mmEmpty:SetText("未找到符合条件的坐骑")
    p.mmEmpty:SetTextColor(0.58, 0.52, 0.44)

    -- Right: 360-Degree Rotatable 3D Mount Pedestal (320 x 600)
    local mmRight = Charts.CreateCard(museumHost, 320, 600, Charts.COLORS.borderGold)
    mmRight:SetPoint("TOPLEFT", 534, 0)
    Charts.AddGoldCorners(mmRight, 12, 2)

    local mmHalo = mmRight:CreateTexture(nil, "BACKGROUND")
    mmHalo:SetSize(280, 280)
    mmHalo:SetPoint("TOP", 0, -50)
    mmHalo:SetTexture(AT.HALO_TEXTURE)
    mmHalo:SetVertexColor(0.72, 0.44, 0.96, 0.24)

    p.mmTitle = mmRight:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    p.mmTitle:SetPoint("TOP", 0, -14)
    p.mmTitle:SetWidth(296)
    p.mmTitle:SetJustifyH("CENTER")
    p.mmTitle:SetWordWrap(false)
    p.mmTitle:SetTextColor(0.98, 0.84, 0.46)

    p.mmModel = VV.CreateRotatableModel(mmRight, 296, 332, "PlayerModel")
    p.mmModel:SetPoint("TOP", 0, -40)

    local mmRot = mmRight:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    mmRot:SetPoint("TOP", p.mmModel, "BOTTOM", 0, -2)
    mmRot:SetText("左键 360° 拖转坐骑 · 滚轮缩放 · 右键复位")
    mmRot:SetTextColor(0.52, 0.48, 0.40)

    p.mmSource = mmRight:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.mmSource:SetPoint("TOPLEFT", 14, -396)
    p.mmSource:SetWidth(292)
    p.mmSource:SetJustifyH("LEFT")
    p.mmSource:SetWordWrap(true)
    p.mmSource:SetTextColor(0.48, 0.90, 0.86)

    p.mmDesc = mmRight:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.mmDesc:SetPoint("TOPLEFT", 14, -448)
    p.mmDesc:SetWidth(292)
    p.mmDesc:SetJustifyH("LEFT")
    p.mmDesc:SetWordWrap(true)
    p.mmDesc:SetTextColor(0.76, 0.72, 0.64)

    p.mmBtnMain = Charts.CreatePillButton(mmRight, "★ 召唤坐骑", 140, 28, function()
        local m = p.mmSelected
        if not m then return end
        if m.owned then
            AT.Grudge.SummonMount(m.mountID)
        else
            AT.Grudge.TrackMountAsGrudge(m)
            AT.Print("已加入怨念账本：" .. (m.name or ""))
            p:Refresh(AT.GetCharacter())
        end
    end, true)
    p.mmBtnMain:SetPoint("BOTTOMLEFT", 14, 48)

    p.mmBtnDress = Charts.CreatePillButton(mmRight, "暴雪试衣间", 140, 28, function()
        if p.mmSelected then UI.PreviewMount(p.mmSelected.mountID) end
    end)
    p.mmBtnDress:SetPoint("BOTTOMRIGHT", -14, 48)

    local mmBtnAnal = Charts.CreatePillButton(mmRight, "按来源拆解与统计分析 >", 292, 26, function()
        UI.OpenDrilldown("mounts")
    end)
    mmBtnAnal:SetPoint("BOTTOM", 0, 14)

    local lastDisplayedMountID = nil

    -- ========================================================================
    -- SUB-VIEW 4: 赛季装等时光镜 (mirror — 854 x 600)
    -- ========================================================================
    local mirTop = Charts.CreateCard(mirrorHost, 854, 62, Charts.COLORS.borderGold)
    mirTop:SetPoint("TOPLEFT", 0, 0)

    p.mirPrev = Charts.CreatePillButton(mirTop, "< 更早", 58, 26, function()
        local snaps = AT.OutfitStudio.GetSnapshots(AT.GetCharacter())
        if p.snapIdx < #snaps then p.snapIdx = p.snapIdx + 1; p:Refresh(AT.GetCharacter()) end
    end)
    p.mirPrev:SetPoint("LEFT", 10, 0)

    p.mirNext = Charts.CreatePillButton(mirTop, "更新 >", 58, 26, function()
        if p.snapIdx > 1 then p.snapIdx = p.snapIdx - 1; p:Refresh(AT.GetCharacter()) end
    end)
    p.mirNext:SetPoint("LEFT", p.mirPrev, "RIGHT", 6, 0)

    p.mirLabel = mirTop:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    p.mirLabel:SetPoint("LEFT", p.mirNext, "RIGHT", 14, 7)
    p.mirLabel:SetWidth(420)
    p.mirLabel:SetJustifyH("LEFT")
    p.mirLabel:SetWordWrap(false)
    p.mirLabel:SetTextColor(0.98, 0.84, 0.46)

    p.mirSub = mirTop:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.mirSub:SetPoint("TOPLEFT", p.mirLabel, "BOTTOMLEFT", 0, -4)
    p.mirSub:SetWidth(420)
    p.mirSub:SetJustifyH("LEFT")
    p.mirSub:SetWordWrap(false)
    p.mirSub:SetTextColor(0.55, 0.88, 0.84)

    local function StopReplay()
        p.replaying = false
        if p.replayTicker and p.replayTicker.Cancel then
            pcall(p.replayTicker.Cancel, p.replayTicker)
        end
        p.replayTicker = nil
        if p.mirReplayBtn and p.mirReplayBtn.label then
            p.mirReplayBtn.label:SetText("> 播放变装回放")
        end
    end
    mirrorHost:SetScript("OnHide", StopReplay)

    p.mirSnapBtn = Charts.CreatePillButton(mirTop, "★ 立即留影", 92, 26, function()
        StopReplay()
        local snap = AT.OutfitStudio.CaptureSnapshot("手动留影", true)
        if snap then
            p.snapIdx = 1
            AT.Print(string.format("已留存装备时光快照：装等 %d。", snap.ilvl or 0))
            p:Refresh(AT.GetCharacter())
        end
    end, true)
    p.mirSnapBtn:SetPoint("RIGHT", -10, 0)

    p.mirReplayBtn = Charts.CreatePillButton(mirTop, "> 播放变装回放", 112, 26, function()
        if p.replaying then
            StopReplay()
            return
        end
        local snaps = AT.OutfitStudio.GetSnapshots(AT.GetCharacter())
        if #snaps < 2 then
            AT.Print("至少需要 2 帧快照才能播放变装回放。")
            return
        end
        p.replaying = true
        p.snapIdx = #snaps
        if p.mirReplayBtn.label then p.mirReplayBtn.label:SetText("× 停止回放") end
        p:Refresh(AT.GetCharacter())
        if C_Timer and type(C_Timer.NewTicker) == "function" then
            p.replayTicker = C_Timer.NewTicker(1.4, function()
                if not p.replaying then return end
                if p.snapIdx > 1 then
                    p.snapIdx = p.snapIdx - 1
                    p:Refresh(AT.GetCharacter())
                else
                    StopReplay()
                end
            end)
        end
    end)
    p.mirReplayBtn:SetPoint("RIGHT", p.mirSnapBtn, "LEFT", -8, 0)

    -- Left: 16-Slot C-Key Paperdoll + 3D DressUpModel (506 x 528)
    local mirStage = Charts.CreateCard(mirrorHost, 506, 528, Charts.COLORS.borderSubtle)
    mirStage:SetPoint("TOPLEFT", 0, -72)

    p.mirModel = VV.CreateRotatableModel(mirStage, 376, 474, "DressUpModel")
    p.mirModel:SetPoint("CENTER", 0, 8)

    p.mirSlots = {}
    local gearSlots = AT.Warband.GEAR_SLOTS
    for i = 1, 8 do
        local sp = gearSlots[i]
        local b = VV.CreatePaperdollSlot(mirStage, 44)
        b:SetPoint("TOPLEFT", 12, -26 - (i - 1) * 58)
        p.mirSlots[sp.id] = b
    end
    for i = 9, 16 do
        local sp = gearSlots[i]
        local b = VV.CreatePaperdollSlot(mirStage, 44)
        b:SetPoint("TOPRIGHT", -12, -26 - (i - 9) * 58)
        p.mirSlots[sp.id] = b
    end

    p.mirHint = mirStage:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.mirHint:SetPoint("BOTTOM", 0, 10)
    p.mirHint:SetText("绿标「新」代表相比上一帧新换上的升级部位 · 悬停查看当时装备属性")
    p.mirHint:SetTextColor(0.56, 0.52, 0.44)

    -- Right: Upgrade Diff List (338 x 528)
    local mirDiffCard = Charts.CreateCard(mirrorHost, 338, 528, Charts.COLORS.borderGold)
    mirDiffCard:SetPoint("TOPLEFT", 516, -72)
    UI.AddCardHeader(mirDiffCard, "本帧换装升级清单")

    p.mirDiffRows = {}
    for i = 1, 8 do
        local row = CreateFrame("Button", nil, mirDiffCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(318, 54)
        row:SetPoint("TOPLEFT", 10, -34 - (i - 1) * 60)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.ico = Charts.CreateIconSlot(row, 36)
        row.ico:SetPoint("LEFT", 8, 0)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.name:SetPoint("TOPLEFT", 52, -8)
        row.name:SetWidth(206)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.sub:SetPoint("BOTTOMLEFT", 52, 8)
        row.sub:SetWidth(206)
        row.sub:SetJustifyH("LEFT")
        row.sub:SetWordWrap(false)
        row.sub:SetTextColor(0.60, 0.54, 0.46)

        row.delta = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.delta:SetPoint("RIGHT", -10, 0)
        row.delta:SetTextColor(0.45, 0.90, 0.61)

        row:SetScript("OnEnter", function(s)
            if s._diff then UI.ShowItemTooltip(s, s._diff.link, s._diff.itemID, nil, "ANCHOR_LEFT") end
        end)
        row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        p.mirDiffRows[i] = row
    end
    p.mirDiffEmpty = mirDiffCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.mirDiffEmpty:SetPoint("CENTER", 0, 0)
    p.mirDiffEmpty:SetWidth(280)
    p.mirDiffEmpty:SetText("这是该角色的第一帧装备快照\n后续装等跃升 +5 或低保升级时将自动抓拍并高亮换装部位")
    p.mirDiffEmpty:SetTextColor(0.58, 0.52, 0.44)

    -- ========================================================================
    -- Mode Switching & Refresh
    -- ========================================================================
    function p:SetSubMode(mode)
        self.subMode = mode or "hub"
        hubHost:SetShown(self.subMode == "hub")
        studioHost:SetShown(self.subMode == "studio")
        museumHost:SetShown(self.subMode == "museum")
        mirrorHost:SetShown(self.subMode == "mirror")
        if self.subMode ~= "mirror" then StopReplay() end
        if self.subMode == "studio" and not self.studioView then
            self.studioView = VV.BuildOutfitStudioView(studioHost)
        end
    end

    function p:Refresh(c)
        c = c or AT.GetCharacter()
        if not c then return end

        if self.subMode == "studio" then
            if not self.studioView then self.studioView = VV.BuildOutfitStudioView(studioHost) end
            self.studioView:Refresh()
            return
        end

        if self.subMode == "hub" then
            local col = c.collections or {}
            local gr = AT.Grudge and AT.Grudge.GetSummary and AT.Grudge.GetSummary() or {}
            p.hubStrip:SetTexts(
                "★ 藏品与怨念 · 全战团收藏阁",
                string.format("已圆梦 %d 项 · 均刷 %d 次", gr.wonCount or 0, gr.avgAttemptsToWin or 0),
                string.format("累计刷本 %d 次", gr.totalRuns or 0)
            )
            local function pct(a, b) return (b and b > 0) and string.format("收集率 %d%%", math.floor((a / b) * 100 + 0.5)) or "" end
            p.colTiles[1].v:SetText(AT.FormatNumber(col.mounts or 0));   p.colTiles[1].s:SetText(pct(col.mounts or 0, col.mountsTotal or 0))
            p.colTiles[2].v:SetText(AT.FormatNumber(col.transmog or 0)); p.colTiles[2].s:SetText(pct(col.transmog or 0, col.transmogTotal or 0))
            p.colTiles[3].v:SetText(AT.FormatNumber(col.pets or 0));     p.colTiles[3].s:SetText(pct(col.pets or 0, col.petsTotal or 0))
            p.colTiles[4].v:SetText(AT.FormatNumber(col.toys or 0));     p.colTiles[4].s:SetText(pct(col.toys or 0, col.toysTotal or 0))
            local perks = (c.vault and c.vault.perks) or {}
            p.colTiles[5].v:SetText(string.format("%d/%d", perks.points or 0, perks.maxPoints or 1000))
            p.colTiles[5].s:SetText("商栈币 " .. AT.FormatNumber((c.vault and c.vault.tender) or 0))

            local targets = (AT.root and AT.root.grudge and AT.root.grudge.targets) or {}
            local activeList = {}
            for _, t in ipairs(targets) do
                if not t.won then table.insert(activeList, t) end
            end
            p.grudgeEmpty:SetShown(#activeList == 0)
            for i = 1, 5 do
                local row = p.grudgeRows[i]
                local t = activeList[i]
                if t then
                    row:Show()
                    row._target = t
                    local icon = 134400
                    if t.itemID and t.itemID > 0 and C_Item and type(C_Item.GetItemInfoInstant) == "function" then
                        local _, _, _, _, ic = AT.SafeCall(C_Item.GetItemInfoInstant, t.itemID)
                        if ic and ic ~= 0 then icon = ic end
                    end
                    row.ico:SetIcon(icon, 4)
                    local effTbl = AT.Grudge.GetEffectiveAttempts(t)
                    local eff = (type(effTbl) == "table" and effTbl.total) or (t.attempts or 0)
                    local offKills = (type(effTbl) == "table" and effTbl.officialTotal) or 0
                    local wks = AT.Grudge.GetPersistenceWeeks and AT.Grudge.GetPersistenceWeeks(t) or 0
                    local wbRoster = AT.Warband and AT.Warband.GetRoster and AT.Warband.GetRoster() or {}
                    local wkKey = AT.WeekKey()
                    local doneCD, totalCD = 0, math.max(1, #wbRoster)
                    for _, ch in ipairs(wbRoster) do
                        local cdi = AT.root.grudge.weeklyCDs and AT.root.grudge.weeklyCDs[ch.charKey]
                        if cdi and cdi.weekKey == wkKey and cdi.instances and t.instance ~= "" and cdi.instances[t.instance] then
                            doneCD = doneCD + 1
                        end
                    end
                    row.name:SetText(AT.TruncateUTF8(t.name .. (t.instance ~= "" and ("（" .. t.instance .. "）") or ""), 24))
                    row.attempts:SetText(string.format("已刷 %d 次 · %d 周", eff, wks))
                    local histTag = (offKills and offKills > 0) and string.format(" · 含历史击杀 %d", offKills) or ""
                    local isPinned = AT.root.grudge.pinnedId == t.id
                    row.sub:SetText(string.format("本周战团 CD：%d/%d 已刷%s%s", doneCD, totalCD, histTag, isPinned and " · ★已钉选HUD" or ""))
                    row.btnPlus:SetScript("OnClick", function() AT.Grudge.RecordAttempt(t, 0); UI.Refresh() end)
                    row.btnPin:SetScript("OnClick", function() AT.Grudge.PinTarget(isPinned and nil or t.id); UI.Refresh() end)
                    row.btnWin:SetScript("OnClick", function() AT.Grudge.MarkWon(t); UI.Refresh() end)
                    row.btnDel:SetScript("OnClick", function() AT.Grudge.RemoveTarget(t.id); UI.Refresh() end)
                else
                    row:Hide()
                end
            end

            local roster = AT.Warband and AT.Warband.GetRoster and AT.Warband.GetRoster() or {}
            local wk = AT.WeekKey()
            for i = 1, 5 do
                local row = p.cdRows[i]
                local ch = roster[i]
                if ch then
                    row:Show()
                    local cc = AT.GetClassColor(ch.classFile)
                    row.name:SetText(string.format("%s（%s）", ch.name or "", ch.className or ""))
                    row.name:SetTextColor(cc[1], cc[2], cc[3])
                    row.cnt:SetText(string.format("贡献 %d 次 · 剩 %d CD", ch.grudgeRuns or 0, ch.cdRemain or 0))
                    local cdInfo = AT.root.grudge.weeklyCDs and AT.root.grudge.weeklyCDs[ch.charKey]
                    local tags = {}
                    for k = 1, math.min(3, #activeList) do
                        local t = activeList[k]
                        local locked = cdInfo and cdInfo.weekKey == wk and cdInfo.instances and cdInfo.instances[t.instance]
                        table.insert(tags, (locked and UI.CHECK_ICON or "○") .. AT.TruncateUTF8(t.instance ~= "" and t.instance or t.name, 5))
                    end
                    row.insts:SetText(#tags > 0 and table.concat(tags, "  ") or "暂无追踪副本")
                else
                    row:Hide()
                end
            end

        elseif self.subMode == "museum" then
            for k, fb in pairs(p.mmFilterBtns) do VV.SetPillActive(fb, k == p.mmFilter) end
            local bd = AT.Grudge and AT.Grudge.GetMountBreakdown and AT.Grudge.GetMountBreakdown() or { items = {} }
            local q = (p.mmQuery or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
            local filtered = {}
            for _, m in ipairs(bd.items or {}) do
                local ok = true
                if p.mmFilter == "owned" then ok = m.owned == true
                elseif p.mmFilter == "unowned" then ok = not m.owned
                elseif p.mmFilter == "fav" then ok = m.favorite == true end
                if ok and (q == "" or ((m.name or "") .. " " .. (m.sourceText or "")):lower():find(q, 1, true)) then
                    table.insert(filtered, m)
                end
            end
            local perPage = 16
            local maxPage = math.max(1, math.ceil(#filtered / perPage))
            p.mmPage = math.max(1, math.min(maxPage, p.mmPage))
            p.mmPageTxt:SetText(string.format("%d/%d", p.mmPage, maxPage))
            p.mmEmpty:SetShown(#filtered == 0)

            if (not p.mmSelected) and #filtered > 0 then
                p.mmSelected = filtered[1]
            end

            local startIdx = (p.mmPage - 1) * perPage + 1
            for i = 1, perPage do
                local tile = p.mmTiles[i]
                local m = filtered[startIdx + i - 1]
                if m then
                    tile:Show()
                    tile._mount = m
                    tile.ico:SetIcon(m.icon, m.owned and 4 or 2, m.owned and UI.CHECK_TEX or nil, not m.owned)
                    tile.fav:SetShown(m.favorite == true)
                    tile.name:SetText(AT.TruncateUTF8(m.name or "", 10))
                    tile.name:SetTextColor(m.owned and 0.96 or 0.66, m.owned and 0.90 or 0.62, m.owned and 0.76 or 0.56)
                    tile.status:SetText(m.owned and "已收录" or "未收集")
                    tile.status:SetTextColor(m.owned and 0.45 or 0.56, m.owned and 0.90 or 0.50, m.owned and 0.61 or 0.44)
                    local isSel = (p.mmSelected and p.mmSelected.mountID == m.mountID)
                    tile:SetBackdropBorderColor(isSel and 0.98 or 0.34, isSel and 0.80 or 0.28, isSel and 0.34 or 0.20, 0.94)
                else
                    tile:Hide()
                end
            end

            local sel = p.mmSelected
            if sel then
                p.mmTitle:SetText(sel.name or "坐骑赏鉴")
                p.mmSource:SetText("获取来源：" .. ((sel.sourceText and sel.sourceText ~= "") and AT.TruncateUTF8(sel.sourceText, 64) or "坐骑图鉴收录"))
                p.mmDesc:SetText(AT.TruncateUTF8(sel.desc or "", 92))
                if p.mmBtnMain.label then
                    if sel.owned then
                        p.mmBtnMain.label:SetText("★ 召唤坐骑")
                    elseif AT.Grudge.IsMountTracked(sel.mountID, sel.name) then
                        p.mmBtnMain.label:SetText("已在怨念账本")
                    else
                        p.mmBtnMain.label:SetText("+ 加入怨念追踪")
                    end
                end
                if lastDisplayedMountID ~= sel.mountID then
                    lastDisplayedMountID = sel.mountID
                    if sel.displayID and sel.displayID > 0 and type(p.mmModel.SetDisplayInfo) == "function" then
                        pcall(p.mmModel.SetDisplayInfo, p.mmModel, sel.displayID)
                        p.mmModel:ResetCamera(0.45, 1.15)
                    end
                end
            else
                p.mmTitle:SetText("3D 坐骑展馆")
                p.mmSource:SetText("点击左侧任意坐骑卡片即可在展台 360° 赏鉴")
                p.mmDesc:SetText("")
            end

        elseif self.subMode == "mirror" then
            local snaps = AT.OutfitStudio.GetSnapshots(c)
            if #snaps == 0 and c.charKey == AT.charKey then
                AT.OutfitStudio.CaptureSnapshot("首次留影", true)
                snaps = AT.OutfitStudio.GetSnapshots(c)
            end
            if #snaps == 0 then
                p.mirLabel:SetText("暂无装等时光快照")
                p.mirSub:SetText("登录该角色后将自动抓拍装备快照，也可点击右侧「★ 立即留影」")
                p.mirDiffEmpty:Show()
                for i = 1, 8 do p.mirDiffRows[i]:Hide() end
                return
            end
            p.snapIdx = math.max(1, math.min(#snaps, p.snapIdx))
            local cur = snaps[p.snapIdx]
            local prev = snaps[p.snapIdx + 1]
            local changedMap, diffList = AT.OutfitStudio.DiffSnapshots(cur, prev)

            p.mirLabel:SetText(string.format("快照 #%d/%d · %s · 装等 %d（%s）",
                #snaps - p.snapIdx + 1, #snaps, cur.date or "", cur.ilvl or 0, cur.reason or "留影"))
            local ilvlGain = prev and ((cur.ilvl or 0) - (prev.ilvl or 0)) or 0
            p.mirSub:SetText(string.format("Lv.%d · 评分 %s · %s%s",
                cur.level or c.meta.level or 1, AT.FormatNumber(cur.score or 0), cur.zone ~= "" and cur.zone or "艾泽拉斯",
                ilvlGain > 0 and string.format(" · 较上帧 +%d 装等", ilvlGain) or ""))

            for _, sp in ipairs(AT.Warband.GEAR_SLOTS) do
                local btn = p.mirSlots[sp.id]
                local sl = cur.slots and cur.slots[sp.id]
                if sl then
                    btn:SetSlotData({
                        equipped = true,
                        icon = sl.icon,
                        quality = sl.quality or 3,
                        ilvl = sl.ilvl or 0,
                        link = sl.link,
                        itemID = sl.itemID,
                        label = sp.label,
                        isNew = changedMap[sp.id] == true,
                    })
                else
                    btn:SetSlotData({ equipped = false, emptyIcon = sp.emptyIcon, label = sp.label })
                end
            end
            AT.OutfitStudio.ApplyOutfitToModel(p.mirModel, cur.slots, {})

            p.mirDiffEmpty:SetShown(#diffList == 0)
            for i = 1, 8 do
                local row = p.mirDiffRows[i]
                local df = diffList[i]
                if df then
                    row:Show()
                    row._diff = df
                    row.ico:SetIcon(df.icon, df.quality or 4)
                    row.name:SetText(string.format("[%s] %s", df.label, AT.TruncateUTF8(df.name, 14)))
                    row.sub:SetText("替换：" .. AT.TruncateUTF8(df.oldName or "空槽", 18))
                    row.delta:SetText(df.delta > 0 and string.format("+%d", df.delta) or tostring(df.ilvl or ""))
                else
                    row:Hide()
                end
            end
        end
    end

    return p
end)
