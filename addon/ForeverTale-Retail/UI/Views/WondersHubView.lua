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
    local title = UI.AddCardHeader(grudgeCard, "稀有掉落")
    VV.FitLine(title, "稀有掉落", 90, 18)
    local pageSize = 5
    p.grudgeShowWon, p.grudgePage = false, 1
    p.cdPage = 1
    local function selectGrudge(t)
        local id = t and t.id
        if p.grudgeSelectedID ~= id then
            p.grudgeSelectedID, p.cdPage = id, 1
        end
    end
    local function showGrudges(won, page)
        p.grudgeShowWon, p.grudgePage = won, page
        p:Refresh(AT.GetCharacter())
    end
    p.grudgeActive = Charts.CreatePillButton(grudgeCard, "追踪中", 86, 22, function()
        showGrudges(false, 1)
    end)
    p.grudgeActive:SetPoint("TOPLEFT", 106, -6)
    p.grudgeWon = Charts.CreatePillButton(grudgeCard, "已获得", 86, 22, function()
        showGrudges(true, 1)
    end)
    p.grudgeWon:SetPoint("TOPLEFT", 198, -6)
    p.grudgePrev = Charts.CreatePillButton(grudgeCard, "<", 24, 22, function()
        showGrudges(p.grudgeShowWon, p.grudgePage - 1)
    end)
    p.grudgePrev:SetPoint("TOPLEFT", 290, -6)
    p.grudgePageTxt = grudgeCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.grudgePageTxt:SetPoint("TOPLEFT", 317, -9)
    p.grudgePageTxt:SetJustifyH("CENTER")
    p.grudgeNext = Charts.CreatePillButton(grudgeCard, ">", 24, 22, function()
        showGrudges(p.grudgeShowWon, p.grudgePage + 1)
    end)
    p.grudgeNext:SetPoint("TOPLEFT", 382, -6)
    local addGrudgeBtn = Charts.CreatePillButton(grudgeCard, "+ 新增追踪", 94, 22, UI.ShowGrudgePopup, true)
    addGrudgeBtn:SetPoint("TOPRIGHT", -10, -6)
    VV.FitLine(addGrudgeBtn.label, "+ 新增追踪", 86, 16)

    p.grudgeRows = {}
    AT.Grudge.ledgerRows = {}
    for i = 1, pageSize do
        local row = CreateFrame("Button", nil, grudgeCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(498, 78)
        row:SetPoint("TOPLEFT", 10, -36 - (i - 1) * 84)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.ico = Charts.CreateIconSlot(row, 42)
        row.ico:SetPoint("TOPLEFT", 10, -10)
        row.ico:EnableMouse(false) -- Let icon clicks and hovers reach the row.

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 60, -9)
        row.name:SetJustifyH("LEFT")

        row.attempts = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.attempts:SetPoint("TOPRIGHT", -10, -9)
        row.attempts:SetJustifyH("RIGHT")
        row.attempts:SetTextColor(0.98, 0.80, 0.36)

        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.sub:SetPoint("TOPLEFT", 60, -29)
        row.sub:SetJustifyH("LEFT")
        row.sub:SetTextColor(0.77, 0.71, 0.61)

        row.btnPlus = Charts.CreatePillButton(row, "+1次", 46, 20, function()
            if not row._target or row._target.won then return end
            AT.Grudge.RecordAttempt(row._target, 0, "manual")
            UI.Refresh()
        end)
        row.btnPlus:SetPoint("BOTTOMLEFT", 60, 7)
        VV.FitLine(row.btnPlus.label, "+1次", 40, 15)

        row.btnPin = Charts.CreatePillButton(row, "钉选HUD", 76, 20, function()
            if not row._target or row._target.won then return end
            local id = row._target.id
            if AT.root.grudge.pinnedId == id then id = nil end
            AT.Grudge.PinTarget(id)
            UI.Refresh()
        end)
        row.btnPin:SetPoint("LEFT", row.btnPlus, "RIGHT", 6, 0)

        row.btnWin = Charts.CreatePillButton(row, "已获得", 62, 20, function()
            if not row._target or row._target.won then return end
            AT.Grudge.MarkWon(row._target)
            UI.Refresh()
        end, true)
        row.btnWin:SetPoint("LEFT", row.btnPin, "RIGHT", 6, 0)
        VV.FitLine(row.btnWin.label, "已获得", 54, 15)

        row.obtained = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.obtained:SetPoint("BOTTOMLEFT", 60, 10)
        row.obtained:SetJustifyH("LEFT")
        row.obtained:SetTextColor(unpack(Charts.COLORS.textGreen))
        row.chance = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.chance:SetPoint("BOTTOMRIGHT", -140, 10)
        row.chance:SetJustifyH("RIGHT")
        row.chance:SetTextColor(unpack(Charts.COLORS.textTeal))

        row.btnDel = Charts.CreatePillButton(row, "移除", 44, 20, function()
            if not row._target then return end
            AT.Grudge.RemoveTarget(row._target.id)
            UI.Refresh()
        end)
        row.btnDel:SetPoint("BOTTOMRIGHT", -10, 7)
        VV.FitLine(row.btnDel.label, "移除", 38, 15)

        row.btnDetail = Charts.CreatePillButton(row, "查看详情", 74, 20, function()
            if not row._target then return end
            selectGrudge(row._target)
            UI.OpenDrilldown("grudge_detail", { target = row._target })
        end)
        row.btnDetail:SetPoint("RIGHT", row.btnDel, "LEFT", -6, 0)
        VV.FitLine(row.btnDetail.label, "查看详情", 66, 15)

        row:SetScript("OnEnter", function(s)
            local t, progress = s._target, s._progress
            if not t or not progress then return end
            s:SetBackdropBorderColor(0.96, 0.80, 0.36, 1)
            local lines = { string.format("累计尝试 %d 次 · 本次登录 %d 次", progress.total, progress.session) }
            lines[#lines + 1] = string.format("今日 %d 次 · 本周 %d 次 · 本月 %d 次", progress.day, progress.week, progress.month)
            if (t.boss or "") ~= "" then lines[#lines + 1] = "首领 " .. t.boss end
            if (t.npcID or 0) > 0 then lines[#lines + 1] = "拾取来源 NPC " .. t.npcID end
            if progress.officialTotal > 0 then
                lines[#lines + 1] = string.format("历史击杀记录 %d 次", progress.officialTotal)
            end
            if progress.rate and progress.chance then
                lines[#lines + 1] = string.format("按每次独立掉率 %s 估算，累计至少获得一次的概率为 %s。",
                    AT.Grudge.FormatPercent(progress.rate), AT.Grudge.FormatPercent(progress.chance))
                lines[#lines + 1] = "该估算不改变下次掉率。"
            end
            lines[#lines + 1] = { "点击选中目标，点「查看详情」查看逐次记录", 0.48, 0.90, 0.86 }
            if (t.itemID or 0) > 0 then
                UI.ShowItemTooltip(s, nil, t.itemID, lines, "ANCHOR_LEFT")
            else
                UI.ShowSimpleTooltip(s, t.name, lines, "ANCHOR_LEFT")
            end
        end)
        row:SetScript("OnLeave", function(s)
            if GameTooltip then GameTooltip:Hide() end
            s:SetBackdropBorderColor(unpack(s._selected and Charts.COLORS.borderBright or Charts.COLORS.borderSubtle))
        end)
        row:SetScript("OnClick", function(s)
            if not s._target then return end
            selectGrudge(s._target)
            p:Refresh(AT.GetCharacter())
        end)
        p.grudgeRows[i] = row
        AT.Grudge.ledgerRows[row] = true
    end
    p.grudgeEmpty = grudgeCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.grudgeEmpty:SetPoint("CENTER", 0, 0)
    p.grudgeEmpty:SetTextColor(0.58, 0.52, 0.44)

    -- Right Top: Weekly Warband CD Check (326 x 288)
    local cdCard = Charts.CreateCard(hubHost, 326, 288, Charts.COLORS.borderSubtle)
    cdCard:SetPoint("TOPLEFT", 528, -126)
    p.cdTitle = UI.AddCardHeader(cdCard, "本周战团 CD")
    p.cdPrev = Charts.CreatePillButton(cdCard, "<", 24, 22, function()
        p.cdPage = p.cdPage - 1
        p:Refresh(AT.GetCharacter())
    end)
    p.cdPrev:SetPoint("TOPRIGHT", -96, -6)
    p.cdPageTxt = cdCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.cdPageTxt:SetPoint("TOPRIGHT", -37, -9)
    p.cdPageTxt:SetJustifyH("CENTER")
    p.cdNext = Charts.CreatePillButton(cdCard, ">", 24, 22, function()
        p.cdPage = p.cdPage + 1
        p:Refresh(AT.GetCharacter())
    end)
    p.cdNext:SetPoint("TOPRIGHT", -10, -6)
    p.cdTarget = cdCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    p.cdTarget:SetPoint("TOPLEFT", 10, -30)
    p.cdTarget:SetJustifyH("LEFT")
    p.cdTarget:SetTextColor(unpack(Charts.COLORS.textTeal))
    p.cdSource = cdCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.cdSource:SetPoint("TOPLEFT", 10, -50)
    p.cdSource:SetJustifyH("LEFT")
    p.cdSource:SetTextColor(unpack(Charts.COLORS.textWarm))
    p.cdEmpty = cdCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.cdEmpty:SetPoint("CENTER", 0, -20)
    p.cdEmpty:SetWidth(290)
    p.cdEmpty:SetTextColor(unpack(Charts.COLORS.textMuted))

    p.cdRows = {}
    for i = 1, 5 do
        local row = Charts.CreateCard(cdCard, 306, 38, Charts.COLORS.borderSubtle)
        row:SetPoint("TOPLEFT", 10, -72 - (i - 1) * 42)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 8, -3)
        row.name:SetJustifyH("LEFT")
        row.status = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.status:SetPoint("TOPRIGHT", -8, -3)
        row.status:SetJustifyH("RIGHT")
        row.cnt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.cnt:SetPoint("BOTTOMRIGHT", -8, 3)
        row.cnt:SetJustifyH("RIGHT")
        row.cnt:SetTextColor(0.96, 0.82, 0.44)
        row.insts = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.insts:SetPoint("BOTTOMLEFT", 8, 3)
        row.insts:SetJustifyH("LEFT")
        row.insts:SetTextColor(0.76, 0.70, 0.60)
        p.cdRows[i] = row
    end

    local function refreshCD(t, states)
        local title, empty, source = "本周战团 CD", "", ""
        if not t then
            empty = "请先在左侧选择一个目标"
        elseif t.won then
            empty = "已获得该藏品，点击「查看详情」回顾记录。"
        elseif (t.npcID or 0) > 0 then
            empty = "按 NPC 拾取计次，无每周副本 CD。"
        elseif not AT.Grudge.TracksWeeklyCD(t) then
            empty = ((t.encounterID or 0) > 0 or (t.boss or "") ~= "") and "该首领未配置每周副本 CD。"
                or "没有自动计次来源。\n可用左侧「+1次」手动记录尝试。"
        else
            source = t.instance or ""
            if (t.boss or "") ~= "" then source = source .. (source ~= "" and " · " or "") .. t.boss end
            local done, available = 0, 0
            for _, entry in ipairs(states) do
                if entry.state == "done" then done = done + 1 end
                if entry.state == "available" then available = available + 1 end
            end
            if #states == 0 then empty = "暂无战团角色记录"
            elseif done == #states then title = title .. " · 全部已刷"
            elseif available > 0 then title = title .. " · 可刷 " .. available
            else title = title .. " · 待同步" end
        end
        VV.FitLine(p.cdTitle, title, 188, 17)
        VV.FitLine(p.cdTarget, t and t.name or "", 306, 17)
        VV.FitLine(p.cdSource, source, 306, 16)
        p.cdEmpty:SetText(empty)
        p.cdEmpty:SetShown(empty ~= "")

        local pages = math.max(1, math.ceil(#states / #p.cdRows))
        p.cdPage = math.max(1, math.min(p.cdPage, pages))
        p.cdPrev:SetShown(p.cdPage > 1)
        p.cdNext:SetShown(p.cdPage < pages)
        VV.FitLine(p.cdPageTxt, pages > 1 and string.format("%d/%d", p.cdPage, pages) or "", 56, 16)
        for i, row in ipairs(p.cdRows) do
            local entry = states[(p.cdPage - 1) * #p.cdRows + i]
            row:SetShown(entry ~= nil)
            if entry then
                local ch = entry.character
                local name = ch.name or ch.charKey
                if (ch.realm or "") ~= "" then name = name .. "-" .. ch.realm end
                VV.FitLine(row.name, name, 174, 15)
                local cc = AT.GetClassColor(ch.classFile)
                row.name:SetTextColor(cc[1], cc[2], cc[3])
                local status, color = ch.isCurrent and "待同步" or "待同步（需登录）", Charts.COLORS.textGold
                if entry.state == "done" then status, color = "已刷", Charts.COLORS.textMuted
                elseif entry.state == "available" then status, color = "可刷", Charts.COLORS.textGreen end
                VV.FitLine(row.status, status, 110, 15)
                row.status:SetTextColor(unpack(color))
                VV.FitLine(row.insts, entry.detail or ch.className or "", 184, 14)
                VV.FitLine(row.cnt, string.format("贡献 %d 次", entry.runs), 100, 14)
            end
        end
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
                string.format("已获得 %d 项 · 平均尝试 %d 次", gr.wonCount or 0, gr.avgAttemptsToWin or 0),
                string.format("累计尝试 %d 次", gr.totalRuns or 0)
            )
            local function pct(a, b) return (b and b > 0) and string.format("收集率 %d%%", math.floor((a / b) * 100 + 0.5)) or "" end
            p.colTiles[1].v:SetText(AT.FormatNumber(col.mounts or 0));   p.colTiles[1].s:SetText(pct(col.mounts or 0, col.mountsTotal or 0))
            p.colTiles[2].v:SetText(AT.FormatNumber(col.transmog or 0)); p.colTiles[2].s:SetText(pct(col.transmog or 0, col.transmogTotal or 0))
            p.colTiles[3].v:SetText(AT.FormatNumber(col.pets or 0));     p.colTiles[3].s:SetText(pct(col.pets or 0, col.petsTotal or 0))
            p.colTiles[4].v:SetText(AT.FormatNumber(col.toys or 0));     p.colTiles[4].s:SetText(pct(col.toys or 0, col.toysTotal or 0))
            local perks = (c.vault and c.vault.perks) or {}
            p.colTiles[5].v:SetText(perks.known == false and "--" or string.format("%d/%d", perks.points or 0, perks.maxPoints or 1000))
            p.colTiles[5].s:SetText("商栈币 " .. AT.FormatNumber((c.vault and c.vault.tender) or 0))

            local g = AT.root.grudge
            local activeList, wonList = {}, {}
            for _, t in ipairs(g.targets) do
                local list = t.won and wonList or activeList
                list[#list + 1] = t
                if t.id == AT.state.revealGrudgeID then
                    p.grudgeShowWon = t.won == true
                    p.grudgePage = math.ceil(#list / pageSize)
                    selectGrudge(t)
                end
            end
            AT.state.revealGrudgeID = nil
            local visible = p.grudgeShowWon and wonList or activeList
            local pages = math.max(1, math.ceil(#visible / pageSize))
            p.grudgePage = math.max(1, math.min(p.grudgePage, pages))
            p.grudgePrev:SetShown(p.grudgePage > 1)
            p.grudgeNext:SetShown(p.grudgePage < pages)
            VV.FitLine(p.grudgePageTxt, string.format("%d/%d", p.grudgePage, pages), 62, 16)
            p.grudgeActive:SetActive(not p.grudgeShowWon)
            p.grudgeWon:SetActive(p.grudgeShowWon)
            VV.FitLine(p.grudgeActive.label, "追踪中 " .. #activeList, 78, 16)
            VV.FitLine(p.grudgeWon.label, "已获得 " .. #wonList, 78, 16)
            p.grudgeEmpty:SetShown(#visible == 0)
            p.grudgeEmpty:SetText(p.grudgeShowWon and "还没有获得记录" or "点击右上角「+ 新增追踪」添加稀有掉落")

            -- Keep selection by ID through refreshes, but never display a target off this page.
            local start = (p.grudgePage - 1) * pageSize
            local selected = visible[start + 1]
            for i = 1, pageSize do
                local t = visible[start + i]
                if t and t.id == p.grudgeSelectedID then selected = t; break end
            end
            selectGrudge(selected)
            local roster
            local wk, states = AT.WeekKey(), {}
            for i, row in ipairs(p.grudgeRows) do
                local t = visible[start + i]
                row._target, row._progress = t, nil
                row._selected = t ~= nil and t == selected
                row:SetShown(t ~= nil)
                if t then
                    row:SetBackdropBorderColor(unpack(row._selected and Charts.COLORS.borderBright or Charts.COLORS.borderSubtle))
                    if row._selected then row:SetBackdropColor(0.20, 0.15, 0.08, 0.98)
                    else row:SetBackdropColor(0.08, 0.07, 0.06, 0.94) end
                    local eff = AT.Grudge.GetEffectiveAttempts(t, true)
                    local progress = AT.Grudge.GetDropProgress(t, eff)
                    row._progress = progress
                    row.ico:SetIcon(AT.Grudge.GetTargetVisual(t), t.won and 5 or 4)
                    local pinned = not t.won and g.pinnedId == t.id
                    VV.FitLine(row.name, (pinned and "★ " or "") .. t.name, 218, 17)
                    VV.FitLine(row.attempts, string.format("累计 %d 次 · 本次 %d", progress.total, progress.session), 200, 17)
                    local sub = { progress.kindLabel, AT.Grudge.GetPersistenceWeeks(t) .. " 周" }
                    if (t.instance or "") ~= "" then sub[#sub + 1] = t.instance end
                    if not t.won and AT.Grudge.TracksWeeklyCD(t) then
                        roster = roster or AT.Warband.GetRoster(true) -- Target-specific progress is computed below.
                        local done = 0
                        for j, ch in ipairs(roster) do
                            local state, detail = AT.Grudge.GetWeeklyCDState(t, ch.charKey, wk)
                            if state == "done" then done = done + 1 end
                            if row._selected then
                                states[j] = { character = ch, state = state, detail = detail, runs = eff.perChar[ch.charKey] or 0 }
                            end
                        end
                        local preset = AT.Grudge.GetPreset(t)
                        local multi = preset and preset.difficulties and (t.difficultyID or 0) == 0
                        sub[#sub + 1] = multi and string.format("本周 %d 次 · 刷完 %d/%d 角色", progress.week, done, #roster)
                            or string.format("本周已刷 %d/%d 角色", done, #roster)
                    elseif (t.npcID or 0) > 0 then
                        sub[#sub + 1] = "拾取来源 NPC " .. t.npcID
                    elseif (t.boss or "") ~= "" then
                        sub[#sub + 1] = t.boss
                    elseif not t.won and (t.encounterID or 0) == 0 then
                        sub[#sub + 1] = "手动补记"
                    end
                    VV.FitLine(row.sub, table.concat(sub, " · "), 428, 16)
                    row.btnPlus:SetShown(not t.won)
                    row.btnPin:SetShown(not t.won)
                    row.btnWin:SetShown(not t.won)
                    row.obtained:SetShown(t.won == true)
                    if t.won then
                        local when = (t.wonAt or 0) > 0 and AT.DateKey(t.wonAt) or ""
                        VV.FitLine(row.obtained, "已获得  " .. when, 196, 16)
                    else
                        row.btnPin:SetActive(pinned)
                        VV.FitLine(row.btnPin.label, pinned and "取消钉选" or "钉选HUD", 68, 15)
                    end
                    local chance = progress.rate and progress.chance
                    VV.FitLine(row.chance, chance and ("至少一次 " .. AT.Grudge.FormatPercent(chance)) or "", 98, 16)
                end
            end
            refreshCD(selected, states)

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
