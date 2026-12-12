-- ForeverTale: Level-2 & Level-3 Deep Dossier Views (v1.4.0)
-- Registers Journey, Gold Ledger, Bosses <-> Companions, Rivals, Rep/Prof,
-- Heritage 65-Point Pillars + 43-Zone Atlas, Offline Alt Inspector, and Chronicle Archive.

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L
local Drill = AC.Drill
if not Drill then return end
local CONTENT_W = Drill.CONTENT_W or 854

local function MakeTextRow(pool, idx, parent, w, h)
    local row = pool[idx]
    if not row then
        row = CreateFrame("Button", nil, parent)
        row:SetSize(w, h or 28)
        row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.left:SetPoint("LEFT", 8, 0)
        row.left:SetWidth(math.floor(w * 0.66))
        row.left:SetJustifyH("LEFT")
        row.left:SetWordWrap(false)
        row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.right:SetPoint("RIGHT", -8, 0)
        row.right:SetJustifyH("RIGHT")
        pool[idx] = row
    end
    row:SetScript("OnClick", nil)
    row:SetScript("OnEnter", nil)
    row:SetScript("OnLeave", nil)
    return row
end

-- Reusable 1-line inline Edit Dialog (used for editing custom notes & rival/ally memos)
local function ShowInlineEditDialog(titleText, hintText, initialVal, onSave)
    local C = AC.Charts
    if not AC.inlineEditDialog then
        local d = CreateFrame("Frame", "ForeverTaleInlineEditDialog", UIParent)
        d:SetSize(430, 140)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 70)
        d:SetFrameStrata("DIALOG")
        d:EnableMouse(true)
        d:SetMovable(true)
        d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart", d.StartMoving)
        d:SetScript("OnDragStop", d.StopMovingOrSizing)
        C.ApplyBox(d, C.COLORS.panelBg, C.COLORS.borderGold, 2)
        C.AddGoldCorners(d, 10, 2)

        d.title = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        d.title:SetPoint("TOPLEFT", 16, -12)
        d.title:SetTextColor(0.96, 0.82, 0.45)

        d.hint = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.hint:SetPoint("TOPLEFT", 16, -34)
        d.hint:SetTextColor(0.72, 0.68, 0.60)

        local eb = CreateFrame("EditBox", nil, d, "InputBoxTemplate")
        eb:SetSize(394, 24)
        eb:SetPoint("TOPLEFT", 20, -54)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(140)

        local function Submit()
            local val = eb:GetText() or ""
            d:Hide()
            if d._onSave then d._onSave(val) end
        end
        eb:SetScript("OnEnterPressed", Submit)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)

        local saveBtn = C.CreatePillButton(d, L["保存"], 88, 26, Submit, true)
        saveBtn:SetPoint("BOTTOMRIGHT", -16, 14)
        local cancelBtn = C.CreatePillButton(d, L["取消"], 72, 26, function() d:Hide() end)
        cancelBtn:SetPoint("RIGHT", saveBtn, "LEFT", -8, 0)

        d.editBox = eb
        AC.inlineEditDialog = d
    end
    local d = AC.inlineEditDialog
    d.title:SetText(titleText or "")
    d.hint:SetText(hintText or "")
    d._onSave = onSave
    d.editBox:SetText(initialVal or "")
    d:Show()
    d.editBox:SetFocus()
end

-- ============================================================================
-- 1. 山河行纪 -> 单级成长复盘档案 (Level Slice)
-- ============================================================================
Drill.RegisterView("level_slice", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local bodyH = H.BODY_H or 556
    local kpiW = 206
    v.kpis = {
        dur   = C.CreateKPICard(v, kpiW, 64, L["本级耗时"], C.COLORS.textGold, C.COLORS.borderGold),
        quest = C.CreateKPICard(v, kpiW, 64, L["本级任务与阵亡"], C.COLORS.textTeal),
        gold  = C.CreateKPICard(v, kpiW, 64, L["本级金币净收支"], C.COLORS.textGreen),
        gear  = C.CreateKPICard(v, kpiW, 64, L["本级换装与航次"], C.COLORS.textWarm),
    }
    v.kpis.dur:SetPoint("TOPLEFT", 0, 0)
    v.kpis.quest:SetPoint("TOPLEFT", 216, 0)
    v.kpis.gold:SetPoint("TOPLEFT", 432, 0)
    v.kpis.gear:SetPoint("TOPLEFT", 648, 0)

    local zCardW = 356
    local evCardW = CONTENT_W - zCardW - 10
    local colH = bodyH - 72
    local zCard = C.CreateCard(v, zCardW, colH)
    zCard:SetPoint("TOPLEFT", 0, -72)
    _, v.zHint = H.AddSectionHeader(zCard, L["本级地图停留分布"], "", C.COLORS.textGold)
    v.zScroll = C.CreateScrollArea(zCard, zCardW - 20, colH - 44)
    v.zScroll:SetPoint("TOPLEFT", 10, -34)
    v.zPool = {}

    local evCard = C.CreateCard(v, evCardW, colH, C.COLORS.borderGold)
    evCard:SetPoint("TOPLEFT", zCardW + 10, -72)
    _, v.evHint = H.AddSectionHeader(evCard, L["本级任务 / 换装 / 里程碑流水"], "", C.COLORS.textTeal)
    v.evScroll = C.CreateScrollArea(evCard, evCardW - 20, colH - 44)
    v.evScroll:SetPoint("TOPLEFT", 10, -34)
    v.evPool = {}

    function v:Refresh(params)
        local lv = (params and params.level) or 1
        local d = AC.DeepData and AC.DeepData.GetLevelSlice(H.GetCharKey(), lv) or nil
        if not d then return end

        local vsTxt = d.isCurrent and L["当前进行中"]
            or (d.avgRecentSec > 0 and string.format(L["近5级均值 %s"], AC.FormatShortDuration(d.avgRecentSec))
                or (d.triggerSource ~= "" and d.triggerSource or L["已完成该级"]))
        self.kpis.dur:SetData(AC.FormatDuration(d.durationSec or 0), vsTxt)
        self.kpis.quest:SetData(string.format(L["%d 任务"], #d.quests),
            string.format(L["阵亡 %d 次 · 高光 %d"], #d.deaths, #d.milestones))
        self.kpis.gold:SetData(AC.FormatSignedMoney(d.goldNet or 0),
            string.format(L["%d 笔流水 · 点击查明细"], d.goldTx or 0))
        self.kpis.gold:SetClickable(function()
            Drill.Push("gold_ledger", { level = lv, category = "all" }, string.format(L["Lv.%d 金币流水"], lv))
        end)
        self.kpis.gear:SetData(string.format(L["%d 次换装"], #d.gear),
            string.format(L["坐鸟 %d 次"], #d.flights))

        -- Left: Zones in this level (percentage denominator uses true total duration so rows always reconcile!)
        local untracked = (d.untrackedSec or 0)
        local hasGap = (untracked >= 120 and (d.durationSec or 0) > 0)
        local denom = math.max(d.durationSec or 0, d.totalZoneSec or 0, 1)
        if hasGap then
            self.zHint:SetText(string.format(L["%d 处 · 已记 %s"], #d.zones, AC.FormatShortDuration(d.totalZoneSec or 0)))
        else
            self.zHint:SetText(string.format(L["共 %d 处"], #d.zones))
        end
        H.ClearPool(self.zPool)
        local zy = 0
        local maxZ = math.max((d.zones[1] and d.zones[1].seconds) or 1, hasGap and untracked or 1)
        local rowCount = 0
        for idx, zr in ipairs(d.zones) do
            rowCount = rowCount + 1
            local bar = self.zPool[rowCount]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.zScroll.content, 322, false)
                self.zPool[rowCount] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -zy)
            local pct = math.floor((zr.seconds / denom) * 100 + 0.5)
            bar:SetRow(zr.zone, string.format("%s (%d%%)", AC.FormatShortDuration(zr.seconds), pct),
                zr.seconds / math.max(1, maxZ), idx == 1 and "gold" or "teal")
            local targetZone = zr.zone
            bar:SetScript("OnClick", function()
                Drill.Push("zone_dossier", { zone = targetZone }, targetZone)
            end)
            bar:Show()
            zy = zy + 32
        end
        if hasGap then
            rowCount = rowCount + 1
            local bar = self.zPool[rowCount]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.zScroll.content, 322, false)
                self.zPool[rowCount] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -zy)
            local gapPct = math.floor((untracked / denom) * 100 + 0.5)
            bar:SetRow(
                L["其他 / 未归档时段"],
                string.format("%s (%d%%)", AC.FormatShortDuration(untracked), gapPct),
                untracked / math.max(1, maxZ),
                "muted",
                nil,
                L["未归档在线时长"],
                {
                    string.format(L["本级官方总耗时（/played）：%s"], AC.FormatDuration(d.durationSec or 0)),
                    string.format(L["已记录地图明细合计：%s"], AC.FormatDuration(d.totalZoneSec or 0)),
                    L["差额通常来自装插件前、跨设备未同步或版本切换期间未落盘地图明细的在线时长。"],
                }
            )
            bar:SetScript("OnClick", nil)
            bar:Show()
            zy = zy + 32
        end
        self.zScroll:SetContentHeight(math.max(10, zy))

        -- Right: Combined chronological stream (Milestones + Gear + Quests + Deaths)
        local stream = {}
        for _, m in ipairs(d.milestones) do
            stream[#stream + 1] = { ts = m.occurredAt or 0, tag = L["[高光]"], color = { 0.96, 0.82, 0.44 }, text = m.title or "", right = H.FormatDate(m.occurredAt) }
        end
        for _, g in ipairs(d.gear) do
            local at = g.occurredAt or g.equippedAt or 0
            local text = g.unequipped and string.format(L["[%s] 卸下 %s"], g.slotName or "", g.prevName or "")
                or ((g.name or "?") .. " (" .. (g.slotName or "") .. ")")
            stream[#stream + 1] = { ts = at, tag = L["[换装]"], color = { 0.48, 0.88, 0.96 }, text = text, right = H.FormatDate(at) }
        end
        for _, q in ipairs(d.quests) do
            stream[#stream + 1] = { ts = q.turnedInAt or 0, tag = L["[任务]"], color = { 0.50, 0.90, 0.64 }, text = q.title or "", right = q.zone or "" }
        end
        for _, dr in ipairs(d.deaths) do
            stream[#stream + 1] = { ts = dr.diedAt or 0, tag = L["[阵亡]"], color = { 0.96, 0.44, 0.40 }, text = dr.zone or L["艾泽拉斯"], right = H.FormatDate(dr.diedAt) }
        end
        table.sort(stream, function(a, b) return a.ts > b.ts end)

        self.evHint:SetText(string.format(L["共 %d 条事件"], #stream))
        H.ClearPool(self.evPool)
        local ey = 0
        for idx = 1, math.min(120, #stream) do
            local ev = stream[idx]
            local row = MakeTextRow(self.evPool, idx, self.evScroll.content, 454, 24)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ey)
            C.ApplyBox(row, { 0.095, 0.088, 0.076, 0.82 }, { 0.24, 0.20, 0.15, 0.55 }, 1)
            row.left:SetText(ev.tag .. " " .. ev.text)
            row.left:SetTextColor(ev.color[1], ev.color[2], ev.color[3])
            row.right:SetText(ev.right)
            row.right:SetTextColor(0.58, 0.54, 0.46)
            row:Show()
            ey = ey + 26
        end
        self.evScroll:SetContentHeight(math.max(10, ey))
    end
    return v
end)

-- ============================================================================
-- 2. 山河行纪 -> 单图旅行档案 (Zone Dossier + Explore Criteria + Pin HUD)
-- ============================================================================
Drill.RegisterView("zone_dossier", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local W = H.CONTENT_W or 854
    local BH = H.BODY_H or 556
    local kpiW = math.floor((W - 30) / 4) -- 206px x 4 + 30px gaps = 854px

    v.kpis = {
        time   = C.CreateKPICard(v, kpiW, 64, L["累计停留"], C.COLORS.textGold, C.COLORS.borderGold),
        span   = C.CreateKPICard(v, kpiW, 64, L["踏足等级区间"], C.COLORS.textTeal),
        act    = C.CreateKPICard(v, kpiW, 64, L["本图任务与阵亡"], C.COLORS.textWarm),
        exp    = C.CreateKPICard(v, kpiW, 64, L["官方单图探索"], C.COLORS.textGreen),
    }
    v.kpis.time:SetPoint("TOPLEFT", 0, 0)
    v.kpis.span:SetPoint("TOPLEFT", kpiW + 10, 0)
    v.kpis.act:SetPoint("TOPLEFT", (kpiW + 10) * 2, 0)
    v.kpis.exp:SetPoint("TOPLEFT", (kpiW + 10) * 3, 0)

    local bodyH = BH - 74
    local leftW = 376
    local rightW = W - leftW - 10

    local leftCard = C.CreateCard(v, leftW, bodyH, C.COLORS.borderGold)
    leftCard:SetPoint("TOPLEFT", 0, -74)
    _, v.expHint = H.AddSectionHeader(leftCard, L["探索地点清单"], "", C.COLORS.textGold)
    v.expScroll = C.CreateScrollArea(leftCard, leftW - 20, bodyH - 44)
    v.expScroll:SetPoint("TOPLEFT", 10, -34)
    v.expPool = {}
    v.expEmpty = leftCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.expEmpty:SetPoint("TOPLEFT", 16, -48)
    v.expEmpty:SetWidth(leftW - 32)
    v.expEmpty:SetJustifyH("LEFT")
    v.expEmpty:SetTextColor(0.62, 0.58, 0.50)
    v.expEmpty:Hide()

    local rightCard = C.CreateCard(v, rightW, bodyH)
    rightCard:SetPoint("TOPLEFT", leftW + 10, -74)
    _, v.logHint = H.AddSectionHeader(rightCard, L["本图任务 / 掉落装备 / 航线"], "", C.COLORS.textTeal)
    v.logScroll = C.CreateScrollArea(rightCard, rightW - 20, bodyH - 44)
    v.logScroll:SetPoint("TOPLEFT", 10, -34)
    v.logPool = {}
    v.logEmpty = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.logEmpty:SetPoint("TOPLEFT", 16, -48)
    v.logEmpty:SetWidth(rightW - 32)
    v.logEmpty:SetJustifyH("LEFT")
    v.logEmpty:SetTextColor(0.62, 0.58, 0.50)
    v.logEmpty:Hide()

    function v:Refresh(params)
        local zoneArg = params and (params.zone or params.zoneName)
        local d = AC.DeepData and AC.DeepData.GetZoneDossier(H.GetCharKey(), zoneArg, params and params.mapId) or nil
        if not d then return end

        self.kpis.time:SetData(AC.FormatDuration(d.totalSec or 0), string.format(L["到访 %d 次"], d.visits or 0))
        local spanTxt = (d.minLv > 0) and string.format("Lv.%d - %d", d.minLv, math.max(d.minLv, d.maxLv)) or "--"
        self.kpis.span:SetData(spanTxt, d.firstAt > 0 and (L["首访 "] .. H.FormatShortDay(d.firstAt)) or L["暂无记录"])
        self.kpis.act:SetData(string.format(L["%d 任务"], #d.quests),
            string.format(L["阵亡 %d · 航次 %d"], #d.deaths, #d.flights))

        local ex = d.explore
        if ex then
            self.kpis.exp:SetData(ex.completed and L["★ 全图制霸"] or string.format("%d / %d (%d%%)", ex.cur, ex.max, ex.pct),
                ex.completed and L["已完成该图探索"] or string.format(L["还差 %d 处未探索"], math.max(0, ex.max - ex.cur)))
            if not ex.completed and AC.Navigator and AC.Navigator.StartExplorationChain then
                local zArg = d.zone
                Drill.SetRightAction(L["★ 顺路探索导航"], function()
                    AC.Navigator.StartExplorationChain(zArg)
                    v:Refresh(params)
                end, true)
            elseif not ex.completed and AC.Heritage and AC.Heritage.SetPinnedChallenge then
                local pinned = (AC.charDB and AC.charDB.pinnedHeritageId == ex.id)
                Drill.SetRightAction(pinned and L["取消 HUD 钉选"] or L["★ 钉选探索到 HUD"], function()
                    AC.Heritage.SetPinnedChallenge(ex.id)
                    v:Refresh(params)
                end, not pinned)
            end
        else
            self.kpis.exp:SetData("--", L["无对应单图探索成就"])
        end

        H.ClearPool(self.expPool)
        local ey = 0
        if ex then
            local list = {}
            for idxM, m in ipairs(ex.missing or {}) do list[#list + 1] = { name = m, done = false, mIdx = idxM } end
            for _, dn in ipairs(ex.doneNames or {}) do list[#list + 1] = { name = dn, done = true } end
            self.expHint:SetText(ex.completed and string.format("%d / %d", ex.cur, ex.max) or string.format(L["%d/%d · 点未探索插标"], ex.cur, ex.max))
            local zMapId = d.mapId or (AC.AtlasData and AC.AtlasData.ResolveZoneMapID and AC.AtlasData.ResolveZoneMapID(d.zone, H.GetCharKey()))
            for idx, item in ipairs(list) do
                local row = MakeTextRow(self.expPool, idx, self.expScroll.content, leftW - 34, 24)
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -ey)
                row.left:SetText((item.done and "|cFF6EE39B★|r " or "|cFFF2CC73◎|r ") .. item.name)
                row.left:SetTextColor(item.done and 0.62 or 0.96, item.done and 0.74 or 0.90, item.done and 0.62 or 0.76)
                if item.done then
                    row.right:SetText(L["已探索"])
                    row.right:SetTextColor(0.46, 0.86, 0.58)
                    row:SetScript("OnClick", nil)
                else
                    local rMid, rx, ry, prec = nil, nil, nil, "none"
                    if AC.Navigator and AC.Navigator.ResolveExploreCoord then
                        rMid, rx, ry, prec = AC.Navigator.ResolveExploreCoord(d.zone, item.name, zMapId, item.mIdx)
                    end
                    if rMid and rMid > 0 then
                        row.right:SetText(prec == "exact" and string.format("(%.0f,%.0f) %s", rx, ry, L["导航"]) or L["迷雾导航"])
                        row.right:SetTextColor(0.46, 0.92, 0.86)
                        local subNm, zoneNm, achId = item.name, d.zone, ex.id
                        row:SetScript("OnClick", function()
                            if AC.Navigator then
                                AC.Navigator.SetWaypoint(rMid, rx, ry, subNm, { zoneKey = zoneNm, subzone = subNm, achId = achId })
                            end
                        end)
                    else
                        row.right:SetText(L["待前往"])
                        row.right:SetTextColor(0.92, 0.76, 0.40)
                        row:SetScript("OnClick", nil)
                    end
                end
                row:Show()
                ey = ey + 26
            end
            self.expEmpty:SetShown(#list == 0)
            if #list == 0 then self.expEmpty:SetText(L["暂无可展示的探索子区域。"]) end
        else
            self.expHint:SetText("--")
            self.expEmpty:SetText(L["该区域无独立官方探索成就，仅记录停留时长、任务、掉落与航线足迹。"])
            self.expEmpty:Show()
        end
        self.expScroll:SetContentHeight(math.max(10, ey))

        local logs = {}
        for _, g in ipairs(d.gearFound) do
            logs[#logs + 1] = { tag = L["[装备]"], col = { 0.48, 0.88, 0.96 }, text = g.name or "?", right = "Lv." .. tostring(g.firstLevel or 1) }
        end
        for _, q in ipairs(d.quests) do
            logs[#logs + 1] = { tag = L["[任务]"], col = { 0.50, 0.90, 0.64 }, text = q.title or "", right = "Lv." .. tostring(q.level or 1) }
        end
        for _, fl in ipairs(d.flights) do
            logs[#logs + 1] = { tag = L["[航线]"], col = { 0.96, 0.82, 0.44 }, text = (fl.fromZone or "?") .. " -> " .. (fl.toZone or "?"), right = AC.FormatShortDuration(fl.durationSec or 0) }
        end
        for _, dr in ipairs(d.deaths) do
            logs[#logs + 1] = { tag = L["[阵亡]"], col = { 0.96, 0.44, 0.40 }, text = dr.subzone ~= "" and dr.subzone or d.zone, right = H.FormatDate(dr.diedAt) }
        end
        self.logHint:SetText(string.format(L["共 %d 条"], #logs))
        H.ClearPool(self.logPool)
        local ly = 0
        for idx = 1, math.min(120, #logs) do
            local lg = logs[idx]
            local row = MakeTextRow(self.logPool, idx, self.logScroll.content, rightW - 34, 24)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ly)
            C.ApplyBox(row, { 0.095, 0.088, 0.076, 0.82 }, { 0.24, 0.20, 0.15, 0.55 }, 1)
            row.left:SetText(lg.tag .. " " .. lg.text)
            row.left:SetTextColor(lg.col[1], lg.col[2], lg.col[3])
            row.right:SetText(lg.right)
            row.right:SetTextColor(0.58, 0.54, 0.46)
            row:Show()
            ly = ly + 26
        end
        self.logEmpty:SetShown(#logs == 0)
        if #logs == 0 then self.logEmpty:SetText(L["装插件后在该区域交任务、获得装备、乘坐航线或阵亡时，都会自动归档到这里。"]) end
        self.logScroll:SetContentHeight(math.max(10, ly))
    end
    return v
end)

-- ============================================================================
-- 3. 山河行纪 -> 完整航旅流水 (Flight Log)
-- ============================================================================
Drill.RegisterView("flight_log", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local leftCard = C.CreateCard(v, 286, H.BODY_H)
    leftCard:SetPoint("TOPLEFT", 0, 0)
    _, v.rHint = H.AddSectionHeader(leftCard, L["常飞航线 TOP 榜"], "", C.COLORS.textGold)
    v.rScroll = C.CreateScrollArea(leftCard, 266, 404)
    v.rScroll:SetPoint("TOPLEFT", 10, -34)
    v.rPool = {}

    local rightCard = C.CreateCard(v, 388, H.BODY_H, C.COLORS.borderGold)
    rightCard:SetPoint("TOPLEFT", 294, 0)
    _, v.fHint = H.AddSectionHeader(rightCard, L["全部飞行流水"], "", C.COLORS.textTeal)
    v.fScroll = C.CreateScrollArea(rightCard, 368, 404)
    v.fScroll:SetPoint("TOPLEFT", 10, -34)
    v.fPool = {}

    function v:Refresh()
        local d = AC.DeepData and AC.DeepData.GetFlightLog(H.GetCharKey()) or { routes = {}, flights = {}, totalFlights = 0, totalSeconds = 0, totalCostCopper = 0 }
        self.rHint:SetText(string.format(L["%d 条航线"], #d.routes))
        self.fHint:SetText(string.format(L["共 %d 次 · 空中 %s · 路费 %s"],
            d.totalFlights, AC.FormatShortDuration(d.totalSeconds), AC.FormatMoney(d.totalCostCopper)))

        H.ClearPool(self.rPool)
        local ry = 0
        local maxR = (d.routes[1] and d.routes[1].count) or 1
        for idx, rt in ipairs(d.routes) do
            local bar = self.rPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.rScroll.content, 252, false)
                self.rPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -ry)
            bar:SetRow(rt.route, string.format(L["%d次 · %s"], rt.count, AC.FormatShortDuration(rt.seconds)),
                rt.count / math.max(1, maxR), idx == 1 and "gold" or "teal")
            bar:Show()
            ry = ry + 32
        end
        self.rScroll:SetContentHeight(math.max(10, ry))

        H.ClearPool(self.fPool)
        local fy = 0
        for idx = 1, math.min(150, #d.flights) do
            local fl = d.flights[idx]
            local row = MakeTextRow(self.fPool, idx, self.fScroll.content, 354, 24)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -fy)
            C.ApplyBox(row, { 0.095, 0.088, 0.076, 0.82 }, { 0.24, 0.20, 0.15, 0.55 }, 1)
            row.left:SetText(string.format("Lv.%d  %s -> %s", fl.level or 1, fl.fromZone or "?", fl.toZone or "?"))
            row.left:SetTextColor(0.92, 0.88, 0.78)
            local costPart = (fl.costCopper or 0) > 0 and (" · " .. AC.FormatMoney(fl.costCopper)) or ""
            row.right:SetText(AC.FormatShortDuration(fl.durationSec or 0) .. costPart)
            row.right:SetTextColor(0.50, 0.88, 0.82)
            row:Show()
            fy = fy + 26
        end
        self.fScroll:SetContentHeight(math.max(10, fy))
    end
    return v
end)

-- ============================================================================
-- 4. 行囊金簿 -> 逐笔金币流水账本 (Gold Ledger Deep + Top In/Out)
-- ============================================================================
Drill.RegisterView("gold_ledger", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local catFilter = "all"
    local dirFilter = "all"
    local lvFilter = nil

    local topBar = C.CreateCard(v, CONTENT_W, 34)
    topBar:SetPoint("TOPLEFT", 0, 0)
    local dDefs = {
        { key = "all", label = L["全部收支"], w = 68 },
        { key = "in",  label = L["仅收入"],   w = 58 },
        { key = "out", label = L["仅支出"],   w = 58 },
    }
    v.dirBtns = {}
    local dx = 8
    for _, dd in ipairs(dDefs) do
        local b = C.CreatePillButton(topBar, dd.label, dd.w, 22, function()
            dirFilter = dd.key
            v:Refresh()
        end)
        b:SetPoint("LEFT", dx, 0)
        v.dirBtns[dd.key] = b
        dx = dx + dd.w + 5
    end
    v.sumTxt = topBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.sumTxt:SetPoint("RIGHT", -12, 0)
    v.sumTxt:SetTextColor(0.96, 0.84, 0.48)

    local bodyH = math.max(410, (H.BODY_H or 556) - 42)
    local leftW = math.floor(CONTENT_W * 0.61)
    local rightW = CONTENT_W - leftW - 10

    local leftCard = C.CreateCard(v, leftW, bodyH, C.COLORS.borderGold)
    leftCard:SetPoint("TOPLEFT", 0, -42)
    v.listTitle, v.listHint = H.AddSectionHeader(leftCard, L["保留流水明细"], "", C.COLORS.textGold)
    v.txScroll = C.CreateScrollArea(leftCard, leftW - 20, bodyH - 44)
    v.txScroll:SetPoint("TOPLEFT", 10, -34)
    v.txPool = {}

    local rightCard = C.CreateCard(v, rightW, bodyH)
    rightCard:SetPoint("TOPLEFT", leftW + 10, -42)
    _, v.topHint = H.AddSectionHeader(rightCard, L["明细收支排行"], "", C.COLORS.textTeal)
    v.topScroll = C.CreateScrollArea(rightCard, rightW - 20, bodyH - 44)
    v.topScroll:SetPoint("TOPLEFT", 10, -34)
    v.topPool = {}

    local function ShowLedgerTooltip(owner, gl)
        if not GameTooltip or not gl then return end
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        local delta = gl.deltaCopper or 0
        local balance = AC.GoldRowBalance(gl)
        local cl = AC.Analytics.GetGoldCategoryLabel(gl.category)
        local dtStr = (gl.recordedAt and gl.recordedAt > 0 and type(date) == "function")
            and date("%Y-%m-%d %H:%M", gl.recordedAt) or H.FormatDate(gl.recordedAt)

        if gl.category == "quest" and (gl.questId or 0) > 0 then
            local qLink = string.format("quest:%d:%d", gl.questId, gl.level or 1)
            pcall(GameTooltip.SetHyperlink, GameTooltip, qLink)
            local lines = (type(GameTooltip.NumLines) == "function") and (GameTooltip:NumLines() or 0) or 0
            if lines > 0 then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(L["— ForeverTale 任务流水档案 —"], 0.96, 0.82, 0.46)
            else
                local qName = (type(gl.questTitle) == "string" and gl.questTitle ~= "")
                    and gl.questTitle or (L["任务 #"] .. tostring(gl.questId))
                GameTooltip:SetText(qName, 1.0, 0.86, 0.42)
            end
            GameTooltip:AddDoubleLine(L["任务 ID："], "#" .. tostring(gl.questId), 0.72, 0.68, 0.60, 0.56, 0.90, 0.86)
            GameTooltip:AddDoubleLine(L["完成等级与地点："], string.format("Lv.%d · %s", gl.level or 1, gl.zone or "--"), 0.72, 0.68, 0.60, 0.92, 0.88, 0.78)
            if (gl.xpReward or 0) > 0 then
                GameTooltip:AddDoubleLine(L["任务经验奖励："], string.format("+%d XP", gl.xpReward), 0.72, 0.68, 0.60, 0.72, 0.62, 1.0)
            end
            GameTooltip:AddDoubleLine(L["任务赏金入账："], AC.FormatSignedMoney(delta), 0.72, 0.68, 0.60, 0.46, 0.92, 0.60)
            if (gl.acceptedAt or 0) > 0 and (gl.recordedAt or 0) > gl.acceptedAt then
                local dur = gl.recordedAt - gl.acceptedAt
                if dur >= 10 and dur <= 86400 * 7 then
                    GameTooltip:AddDoubleLine(L["接取至交付耗时："], AC.FormatDuration(dur), 0.72, 0.68, 0.60, 0.86, 0.82, 0.72)
                end
            end
            GameTooltip:AddDoubleLine(L["交任务时间："], dtStr, 0.72, 0.68, 0.60, 0.82, 0.78, 0.68)
            if balance then
                GameTooltip:AddDoubleLine(L["交易后随身资产："], AC.FormatMoney(balance), 0.72, 0.68, 0.60, 0.96, 0.84, 0.46)
            end
            GameTooltip:AddLine(L["Shift-点击可发送任务链接到聊天框"], 0.56, 0.86, 0.82)
        else
            GameTooltip:SetText(cl, 0.96, 0.82, 0.46)
            if gl.category == "quest" and type(gl.questTitle) == "string" and gl.questTitle ~= "" then
                GameTooltip:AddDoubleLine(L["对应任务："], gl.questTitle, 0.72, 0.68, 0.60, 1.0, 0.88, 0.52)
            end
            GameTooltip:AddDoubleLine(L["发生等级与地点："], string.format("Lv.%d · %s", gl.level or 1, gl.zone or "--"), 0.72, 0.68, 0.60, 0.92, 0.88, 0.78)
            GameTooltip:AddDoubleLine(L["收支金额："], AC.FormatSignedMoney(delta), 0.72, 0.68, 0.60,
                delta >= 0 and 0.46 or 0.96, delta >= 0 and 0.92 or 0.44, delta >= 0 and 0.60 or 0.40)
            if balance then
                GameTooltip:AddDoubleLine(L["交易后随身资产："], AC.FormatMoney(balance), 0.72, 0.68, 0.60, 0.96, 0.84, 0.46)
            end
            GameTooltip:AddDoubleLine(L["记录时间："], dtStr, 0.72, 0.68, 0.60, 0.82, 0.78, 0.68)
            if gl.category == "quest" then
                GameTooltip:AddLine(L["提示：旧版历史记录未匹配到任务 ID，今后每次交任务都会自动绑定精确任务 ID 与详情。"], 0.62, 0.58, 0.50, true)
            end
        end
        GameTooltip:Show()
    end

    local function BindLedgerRowScripts(row, gl, baseBorder)
        local glRef = gl
        row:SetScript("OnEnter", function(self)
            self:SetBackdropBorderColor(0.95, 0.78, 0.36, 0.98)
            ShowLedgerTooltip(self, glRef)
        end)
        row:SetScript("OnLeave", function(self)
            self:SetBackdropBorderColor(baseBorder[1], baseBorder[2], baseBorder[3], baseBorder[4])
            if GameTooltip then GameTooltip:Hide() end
        end)
        row:SetScript("OnClick", function()
            if glRef and (glRef.questId or 0) > 0 and type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                local qName = (type(glRef.questTitle) == "string" and glRef.questTitle ~= "")
                    and glRef.questTitle or (L["任务 #"] .. tostring(glRef.questId))
                local chatLink = string.format("|cffffff00|Hquest:%d:%d|h[%s]|h|r", glRef.questId, glRef.level or 1, qName)
                if type(ChatEdit_InsertLink) == "function" then
                    ChatEdit_InsertLink(chatLink)
                end
            end
        end)
    end

    -- A long ledger can contain 400 or more entries. Only keep frames for
    -- visible rows, and keep the totals and the scrollable results in sync.
    function v:DrawEntries(offset)
        H.ClearPool(self.txPool)
        local rowW = leftW - 36
        local first = math.max(0, math.floor((offset or 0) / 30))
        for index = first + 1, math.min(#self.entries, first + math.ceil((bodyH - 44) / 30) + 1) do
            local gl = self.entries[index]
            local idx, ty = index - first, (index - 1) * 30
            local row = MakeTextRow(self.txPool, idx, self.txScroll.content, rowW, 28)
            row.left:SetWidth(math.floor(rowW * 0.74))
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ty)
            local delta = gl.deltaCopper or 0
            local bCol = (gl.category == "quest" and (gl.questId or 0) > 0)
                and { 0.42, 0.34, 0.18, 0.72 } or { 0.24, 0.20, 0.15, 0.55 }
            C.ApplyBox(row, { 0.095, 0.088, 0.076, 0.88 }, bCol, 1)
            local cl = AC.Analytics.GetGoldCategoryLabel(gl.category)
            local hasQ = (gl.category == "quest" and type(gl.questTitle) == "string" and gl.questTitle ~= "" and gl.questTitle ~= L["未知任务"])
            if hasQ then
                row.left:SetText(string.format("|cFFF6D686[%s]|r %s  |cFF9E9484Lv.%d %s · %s|r",
                    L["任务"], gl.questTitle, gl.level or 1, gl.zone or "", H.FormatDate(gl.recordedAt)))
            elseif gl.category == "quest" and (gl.questId or 0) > 0 then
                row.left:SetText(string.format("|cFFF6D686[%s #%d]|r  |cFF9E9484Lv.%d %s · %s|r",
                    L["任务"], gl.questId, gl.level or 1, gl.zone or "", H.FormatDate(gl.recordedAt)))
            else
                row.left:SetText(string.format("[%s] Lv.%d %s · %s", cl, gl.level or 1, gl.zone or "", H.FormatDate(gl.recordedAt)))
            end
            row.left:SetTextColor(0.88, 0.84, 0.76)
            row.right:SetText(AC.FormatSignedMoney(delta))
            row.right:SetTextColor(delta >= 0 and 0.46 or 0.96, delta >= 0 and 0.92 or 0.44, delta >= 0 and 0.60 or 0.40)
            BindLedgerRowScripts(row, gl, bCol)
            row:Show()
            if GameTooltip and GameTooltip:IsOwned(row) then ShowLedgerTooltip(row, gl) end
        end
    end
    v.txScroll.scrollFrame:HookScript("OnVerticalScroll", function(_, offset)
        if v.entries then v:DrawEntries(offset) end
    end)

    function v:Refresh(params)
        if params then
            if params.category ~= nil then catFilter = params.category end
            if params.direction ~= nil then dirFilter = params.direction end
            if params.level ~= nil then lvFilter = params.level else if params.resetLevel then lvFilter = nil end end
        end
        for k, b in pairs(self.dirBtns) do b:SetActive(k == dirFilter) end

        if catFilter ~= "all" or lvFilter then
            Drill.SetRightAction(L["清除筛选"], function()
                catFilter = "all"
                lvFilter = nil
                v:Refresh()
            end)
        end

        local d = AC.DeepData and AC.DeepData.GetGoldLedgerDeep(H.GetCharKey(), {
            category = catFilter, direction = dirFilter, level = lvFilter,
        }) or { rows = {}, topIn = {}, topOut = {}, totalIn = 0, totalOut = 0, net = 0 }

        local catLabel = (catFilter == "all") and L["全部分类"] or AC.Analytics.GetGoldCategoryLabel(catFilter)
        local lvPart = lvFilter and string.format(" · Lv.%d", lvFilter) or ""
        self.listTitle:SetText(L["保留明细 · "] .. catLabel .. lvPart)
        self.listHint:SetText(string.format(L["%d 条记录 · 悬停看详情"], #d.rows))
        self.sumTxt:SetText(string.format(L["入 %s · 出 %s · 净 %s"],
            AC.FormatMoney(d.totalIn), AC.FormatMoney(d.totalOut), AC.FormatSignedMoney(d.net)))

        self.entries = d.rows
        self.txScroll:SetContentHeight(math.max(10, #self.entries * 30))
        local filter = table.concat({H.GetCharKey() or "", catFilter, dirFilter, lvFilter or 0}, "|")
        if self.filter ~= filter then self.txScroll:ResetScroll() end
        self.filter = filter
        self:DrawEntries(self.txScroll.scrollFrame:GetVerticalScroll())

        local topList = (dirFilter == "out") and d.topOut or ((dirFilter == "in") and d.topIn or nil)
        if not topList then
            topList = {}
            for i = 1, math.min(4, #d.topIn) do topList[#topList + 1] = d.topIn[i] end
            for i = 1, math.min(4, #d.topOut) do topList[#topList + 1] = d.topOut[i] end
        end
        H.ClearPool(self.topPool)
        local topRowW = rightW - 36
        local py = 0
        for idx, gl in ipairs(topList) do
            local row = MakeTextRow(self.topPool, idx, self.topScroll.content, topRowW, 34)
            row.left:SetWidth(math.floor(topRowW * 0.62))
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -py)
            local delta = gl.deltaCopper or 0
            local bCol = { 0.34, 0.28, 0.18, 0.65 }
            C.ApplyBox(row, { 0.095, 0.088, 0.076, 0.88 }, bCol, 1)
            local hasQ = (gl.category == "quest" and type(gl.questTitle) == "string" and gl.questTitle ~= "" and gl.questTitle ~= L["未知任务"])
            row.left:SetText(hasQ and (L["任务："] .. gl.questTitle) or (AC.Analytics.GetGoldCategoryLabel(gl.category) .. " · " .. (gl.zone or "")))
            row.left:SetTextColor(0.90, 0.86, 0.78)
            row.right:SetText(AC.FormatSignedMoney(delta))
            row.right:SetTextColor(delta >= 0 and 0.46 or 0.96, delta >= 0 and 0.92 or 0.44, delta >= 0 and 0.60 or 0.40)
            BindLedgerRowScripts(row, gl, bCol)
            row:Show()
            py = py + 38
        end
        self.topScroll:SetContentHeight(math.max(10, py))
    end
    return v
end)

-- ============================================================================
-- 5. 艾泽浮生录 -> 单首领讨伐档案 (Boss Dossier <-> Companions Bidirectional!)
-- ============================================================================
Drill.RegisterView("boss_dossier", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local hero = C.CreateCard(v, CONTENT_W, 66, C.COLORS.borderGold)
    hero:SetPoint("TOPLEFT", 0, 0)
    v.bTitle = hero:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.bTitle:SetPoint("TOPLEFT", 14, -12)
    v.bTitle:SetTextColor(0.98, 0.86, 0.48)
    v.bSub = hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.bSub:SetPoint("TOPLEFT", 14, -38)
    v.bSub:SetTextColor(0.68, 0.64, 0.56)
    v.bKills = hero:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.bKills:SetPoint("RIGHT", -16, 0)
    v.bKills:SetTextColor(0.46, 0.92, 0.64)

    local guideCard = C.CreateCard(v, CONTENT_W, 56, { 0.26, 0.62, 0.58, 0.82 })
    guideCard:SetPoint("TOPLEFT", 0, -72)
    v.gBadge = guideCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.gBadge:SetPoint("TOPLEFT", 12, -8)
    v.gBadge:SetTextColor(0.50, 0.92, 0.86)
    v.gTip = guideCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.gTip:SetPoint("TOPLEFT", 12, -26)
    v.gTip:SetWidth(CONTENT_W - 140)
    v.gTip:SetJustifyH("LEFT")
    v.gTip:SetWordWrap(true)
    v.gTip:SetTextColor(0.84, 0.80, 0.72)
    v.gNavBtn = C.CreatePillButton(guideCard, L["★ 导航去副本"], 108, 24, function() end, true)
    v.gNavBtn:SetPoint("RIGHT", -12, 0)
    v.gNavBtn:Hide()

    local bodyH = H.BODY_H or 556
    local leftW = math.floor((CONTENT_W - 10) / 2)
    local rightW = CONTENT_W - leftW - 10
    local colH = bodyH - 134

    local leftCard = C.CreateCard(v, leftW, colH)
    leftCard:SetPoint("TOPLEFT", 0, -134)
    _, v.eHint = H.AddSectionHeader(leftCard, L["副本任务链 & 讨伐流水"], "", C.COLORS.textGold)
    v.eScroll = C.CreateScrollArea(leftCard, leftW - 20, colH - 44)
    v.eScroll:SetPoint("TOPLEFT", 10, -34)
    v.ePool = {}
    v.eEmpty = v.eScroll.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.eEmpty:SetPoint("TOPLEFT", 8, -10)
    v.eEmpty:SetWidth(leftW - 44)
    v.eEmpty:SetJustifyH("LEFT")
    v.eEmpty:SetWordWrap(true)
    v.eEmpty:SetSpacing(4)
    v.eEmpty:SetTextColor(0.62, 0.58, 0.50)
    v.eEmpty:Hide()

    local rightCard = C.CreateCard(v, rightW, colH, { 0.26, 0.62, 0.58, 0.88 })
    rightCard:SetPoint("TOPLEFT", leftW + 10, -134)
    _, v.aHint = H.AddSectionHeader(rightCard, L["并肩战友"], "", C.COLORS.textTeal)
    v.aScroll = C.CreateScrollArea(rightCard, rightW - 20, colH - 44)
    v.aScroll:SetPoint("TOPLEFT", 10, -34)
    v.aPool = {}
    v.aEmpty = v.aScroll.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.aEmpty:SetPoint("TOPLEFT", 8, -10)
    v.aEmpty:SetWidth(rightW - 44)
    v.aEmpty:SetJustifyH("LEFT")
    v.aEmpty:SetWordWrap(true)
    v.aEmpty:SetSpacing(4)
    v.aEmpty:SetTextColor(0.62, 0.58, 0.50)
    v.aEmpty:Hide()

    function v:Refresh(params)
        local d = AC.DeepData and AC.DeepData.GetBossDossier(H.GetCharKey(), params and params.boss) or nil
        if not d then return end

        local badge = d.isForever and (" |cFF4EE3D4[" .. L["无限服原创首领"] .. "]|r") or ""
        self.bTitle:SetText(d.boss .. badge)
        self.bSub:SetText(string.format(L["所属副本：%s  ·  官方统计与本地记录双向合并"], d.dungeon or L["未知副本"]))
        self.bKills:SetText((d.kills or 0) > 0 and string.format(L["累计击败 ×%d"], d.kills) or L["尚未击败"])
        self.bKills:SetTextColor((d.kills or 0) > 0 and 0.46 or 0.72, (d.kills or 0) > 0 and 0.92 or 0.68, (d.kills or 0) > 0 and 0.64 or 0.58)

        -- Dungeon Entrance & Strategy Guide + 1-Click 3D Waypoint
        local dg = AC.Guide and AC.Guide.FindDungeonGuide and (AC.Guide.FindDungeonGuide(d.dungeon) or AC.Guide.FindDungeonGuide(d.boss)) or nil
        if dg then
            local lvSafe = (dg.lv or ""):gsub("\226\128\147", "-")
            self.gBadge:SetText(string.format(L["副本指引 · 推荐 %s · %s (%.1f, %.1f)"], lvSafe, L[dg.zone] or dg.zone or "", dg.x or 50, dg.y or 50))
            self.gTip:SetText(L[dg.tip] or dg.tip or "")
            local navMap = dg.mapId
            if (not navMap or navMap == 0) and AC.AtlasData and AC.AtlasData.ResolveZoneMapID then
                navMap = AC.AtlasData.ResolveZoneMapID(dg.zone) or 0
            end
            if navMap and navMap > 0 and AC.Navigator then
                self.gNavBtn:SetScript("OnClick", function()
                    AC.Navigator.SetWaypoint(navMap, dg.x, dg.y, L[dg.name] or dg.name, { zoneKey = dg.zone })
                end)
                self.gNavBtn:Show()
            else
                self.gNavBtn:Hide()
            end
        else
            self.gBadge:SetText(L["副本指引"])
            self.gTip:SetText(L["通关该副本首领将自动留存战斗时长、战友与掉落实绩。"])
            self.gNavBtn:Hide()
        end

        if (d.kills or 0) == 0 and AC.Goals and AC.Goals.SetGoal then
            Drill.SetRightAction(L["★ 设为首领目标"], function()
                local ins = AC.Profile and AC.Profile.GetCareerInsights(AC.charKey, "daily")
                local tgt = ((ins and ins.bossCleared) or 0) + 1
                AC.Goals.SetGoal("boss", tgt, L["攻克 "] .. d.boss)
            end, true)
        end

        -- Combine Dungeon Quest Chains (live IsQuestFlaggedCompleted) + Encounter History
        local chains = (AC.Guide and AC.Guide.GetQuestChains and d.dungeon and d.dungeon ~= "")
            and AC.Guide.GetQuestChains(H.GetCharKey(), nil, d.dungeon) or {}
        self.eHint:SetText(string.format(L["%d 项任务 · %d 次讨伐"], #chains, #d.encounters))
        H.ClearPool(self.ePool)
        self.eEmpty:Hide()
        local rowW = leftW - 36
        local ey, poolIdx = 0, 0
        for _, ch in ipairs(chains) do
            poolIdx = poolIdx + 1
            local row = MakeTextRow(self.ePool, poolIdx, self.eScroll.content, rowW, 30)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ey)
            local doneAll = (ch.status == "done")
            C.ApplyBox(row,
                doneAll and { 0.08, 0.13, 0.095, 0.92 } or { 0.09, 0.11, 0.12, 0.94 },
                doneAll and { 0.30, 0.72, 0.46, 0.75 } or { 0.30, 0.72, 0.68, 0.85 }, 1)
            row.left:SetText((doneAll and "|cFF4ADE80★|r " or "|cFF56E4DC[任务]|r ") .. ch.name)
            row.left:SetTextColor(doneAll and 0.64 or 0.94, doneAll and 0.88 or 0.92, doneAll and 0.70 or 0.82)
            local nxt = ch.nextStep
            if doneAll then
                row.right:SetText(L["已完成"])
                row.right:SetTextColor(0.46, 0.92, 0.64)
                row:SetScript("OnClick", nil)
            elseif nxt and nxt.mapId and AC.Navigator then
                row.right:SetText(string.format("%d/%d · %s", ch.doneCnt, ch.totalSteps, L["导航"]))
                row.right:SetTextColor(0.48, 0.92, 0.86)
                row:SetScript("OnClick", function()
                    AC.Navigator.SetWaypoint(nxt.mapId, nxt.x, nxt.y, nxt.name)
                end)
            else
                row.right:SetText(string.format("%d/%d", ch.doneCnt, ch.totalSteps))
                row.right:SetTextColor(0.84, 0.76, 0.56)
                row:SetScript("OnClick", nil)
            end
            row:Show()
            ey = ey + 33
        end
        for _, m in ipairs(d.encounters) do
            poolIdx = poolIdx + 1
            local row = MakeTextRow(self.ePool, poolIdx, self.eScroll.content, rowW, 28)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ey)
            C.ApplyBox(row, { 0.10, 0.09, 0.075, 0.88 }, { 0.36, 0.28, 0.18, 0.65 }, 1)
            local det = m.detail or {}
            local dur = (det.durationSec or 0) > 0 and AC.FormatShortDuration(det.durationSec) or "--"
            row.left:SetText(string.format("%s Lv.%d · %d人 · %s",
                det.firstKill and "★ " or "", m.level or 1, det.groupSize or 5, dur))
            row.left:SetTextColor(det.firstKill and 0.98 or 0.88, det.firstKill and 0.86 or 0.84, det.firstKill and 0.48 or 0.76)
            row.right:SetText(H.FormatDate(m.occurredAt))
            row.right:SetTextColor(0.58, 0.54, 0.46)
            row:SetScript("OnClick", nil)
            row:Show()
            ey = ey + 30
        end
        if poolIdx == 0 then
            self.eEmpty:SetText(d.kills > 0 and L["该首领击杀来自暴雪官方历史统计，装插件后再次击败将记录耗时与战友。"] or L["暂未击杀记录，通关后将自动留存战斗时长与队伍人数。"])
            self.eEmpty:Show()
            ey = 64
        end
        self.eScroll:SetContentHeight(math.max(10, ey))

        self.aHint:SetText(string.format(L["%d 位战友 · 点击查档案"], #d.allies))
        H.ClearPool(self.aPool)
        self.aEmpty:Hide()
        local aRowW = rightW - 36
        local ay = 0
        for idx, al in ipairs(d.allies) do
            local row = MakeTextRow(self.aPool, idx, self.aScroll.content, aRowW, 34)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ay)
            C.ApplyBox(row, { 0.09, 0.115, 0.108, 0.92 }, { 0.28, 0.62, 0.56, 0.80 }, 1)
            local cr, cg, cb = AC.GetClassColorRGB(al.classToken)
            row.left:SetText(al.name .. (al.className ~= "" and ("  |cFF9E9484" .. al.className .. "|r") or ""))
            row.left:SetTextColor(cr, cg, cb)
            row.right:SetText(string.format(L["同打 %d 次 >"], al.runs))
            row.right:SetTextColor(0.50, 0.90, 0.84)
            local targetAlly = al.name
            row:SetScript("OnClick", function()
                Drill.Push("companion_dossier", { name = targetAlly }, targetAlly)
            end)
            row:Show()
            ay = ay + 38
        end
        if #d.allies == 0 then
            self.aEmpty:SetText(L["暂无关联战友记录，下次组队打该副本后将自动双向关联。"])
            self.aEmpty:Show()
            ay = 64
        end
        self.aScroll:SetContentHeight(math.max(10, ay))
    end
    return v
end)

-- ============================================================================
-- 6. 艾泽浮生录 -> 战友完整同行档案 (Companion Dossier)
-- ============================================================================
Drill.RegisterView("companion_dossier", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local hero = C.CreateCard(v, CONTENT_W, 66, { 0.26, 0.62, 0.58, 0.92 })
    hero:SetPoint("TOPLEFT", 0, 0)
    v.cName = hero:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.cName:SetPoint("TOPLEFT", 14, -12)
    v.cMeta = hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.cMeta:SetPoint("TOPLEFT", 14, -38)
    v.cMeta:SetTextColor(0.72, 0.68, 0.60)
    v.cStat = hero:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.cStat:SetPoint("RIGHT", -16, 0)
    v.cStat:SetTextColor(0.96, 0.84, 0.48)

    local bodyH = H.BODY_H or 556
    local leftW = 356
    local rightW = CONTENT_W - leftW - 10
    local colH = bodyH - 74

    local leftCard = C.CreateCard(v, leftW, colH)
    leftCard:SetPoint("TOPLEFT", 0, -74)
    _, v.dHint = H.AddSectionHeader(leftCard, L["并肩副本分布 & 跨角色记忆"], "", C.COLORS.textGold)
    v.dScroll = C.CreateScrollArea(leftCard, leftW - 20, colH - 44)
    v.dScroll:SetPoint("TOPLEFT", 10, -34)
    v.dPool = {}

    local rightCard = C.CreateCard(v, rightW, colH, C.COLORS.borderGold)
    rightCard:SetPoint("TOPLEFT", leftW + 10, -74)
    _, v.rHint = H.AddSectionHeader(rightCard, L["历次同打副本完整流水"], "", C.COLORS.textTeal)
    v.rScroll = C.CreateScrollArea(rightCard, rightW - 20, colH - 44)
    v.rScroll:SetPoint("TOPLEFT", 10, -34)
    v.rPool = {}

    function v:Refresh(params)
        local d = AC.DeepData and AC.DeepData.GetCompanionDossier(H.GetCharKey(), params and params.name) or nil
        if not d then return end

        local cr, cg, cb = AC.GetClassColorRGB(d.classToken)
        self.cName:SetText(d.name .. (d.guild ~= "" and ("  |cFF9E9484<" .. d.guild .. ">|r") or ""))
        self.cName:SetTextColor(cr, cg, cb)
        local noteTxt = d.note ~= "" and (" · " .. L["备注："] .. d.note) or ""
        self.cMeta:SetText(string.format("Lv.%s %s · %s %s%s",
            d.level > 0 and tostring(d.level) or "??", d.className or "", L["初遇"], H.FormatShortDay(d.firstSeen), noteTxt))
        self.cStat:SetText(string.format(L["共 %s · %d 次副本 · %d 首领"],
            AC.FormatShortDuration(d.seconds), d.dungeonRuns, d.bossKillsTogether))

        if H.GetCharKey() == AC.charKey then
            Drill.SetRightAction(L["编辑战友备注"], function()
                ShowInlineEditDialog(string.format(L["为战友「%s」添加备注"], d.name),
                    L["战友备注（下次重逢提醒时将一并展示，留空即清除）："], d.note, function(txt)
                        if AC.Companions then AC.Companions.SetNote(d.name, txt) end
                        v:Refresh(params)
                    end)
            end, true)
        end

        H.ClearPool(self.dPool)
        local dy = 0
        local maxD = (d.byDungeon[1] and d.byDungeon[1].count) or 1
        for idx, dm in ipairs(d.byDungeon) do
            local bar = self.dPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.dScroll.content, 322, false)
                self.dPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -dy)
            bar:SetRow(dm.dungeon, string.format(L["%d次 · %s"], dm.count, AC.FormatShortDuration(dm.seconds)),
                dm.count / math.max(1, maxD), idx == 1 and "gold" or "teal")
            bar:Show()
            dy = dy + 32
        end
        for idx, alt in ipairs(d.altShared or {}) do
            local row = MakeTextRow(self.dPool, #d.byDungeon + idx, self.dScroll.content, 322, 24)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -dy - 6)
            C.ApplyBox(row, { 0.10, 0.09, 0.075, 0.88 }, { 0.56, 0.44, 0.22, 0.72 }, 1)
            row.left:SetText(string.format(L["小号「%s」同行"], alt.charName))
            row.left:SetTextColor(0.96, 0.84, 0.48)
            row.right:SetText(AC.FormatShortDuration(alt.seconds))
            row.right:SetTextColor(0.50, 0.90, 0.84)
            row:Show()
            dy = dy + 30
        end
        self.dScroll:SetContentHeight(math.max(10, dy))

        self.rHint:SetText(string.format(L["共 %d 次记录"], #d.runs))
        H.ClearPool(self.rPool)
        local ry = 0
        for idx, r in ipairs(d.runs) do
            local row = MakeTextRow(self.rPool, idx, self.rScroll.content, 454, 30)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ry)
            C.ApplyBox(row, { 0.095, 0.105, 0.10, 0.88 }, { 0.26, 0.54, 0.50, 0.65 }, 1)
            local bStr = (r.bosses or 0) > 0 and string.format(L[" · %d首领"], r.bosses) or ""
            row.left:SetText(string.format("%s  %s%s", H.FormatShortDay(r.at), r.dungeon or L["未知副本"], bStr))
            row.left:SetTextColor(0.92, 0.88, 0.78)
            row.right:SetText(AC.FormatShortDuration(r.seconds or 0))
            row.right:SetTextColor(0.50, 0.90, 0.84)
            row:Show()
            ry = ry + 34
        end
        self.rScroll:SetContentHeight(math.max(10, ry))
    end
    return v
end)

-- ============================================================================
-- 7. 艾泽浮生录 -> 宿敌交手档案 (Rival Dossier)
-- ============================================================================
Drill.RegisterView("rival_dossier", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local card = C.CreateCard(v, CONTENT_W, H.BODY_H, { 0.78, 0.26, 0.24, 0.90 })
    card:SetPoint("TOPLEFT", 0, 0)
    v.nameTxt = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.nameTxt:SetPoint("TOPLEFT", 16, -16)
    v.metaTxt = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.metaTxt:SetPoint("TOPLEFT", 16, -42)
    v.metaTxt:SetTextColor(0.72, 0.68, 0.60)
    v.scoreTxt = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.scoreTxt:SetPoint("TOPRIGHT", -16, -16)
    v.radarTxt = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.radarTxt:SetPoint("TOPRIGHT", -16, -42)

    v.scroll = C.CreateScrollArea(card, CONTENT_W - 24, 360)
    v.scroll:SetPoint("TOPLEFT", 12, -74)
    v.pool = {}

    function v:Refresh(params)
        local d = AC.DeepData and AC.DeepData.GetRivalDossier(H.GetCharKey(), params and params.name) or nil
        if not d then return end
        local rv = d.rival
        local cr, cg, cb = AC.GetClassColorRGB(rv.classToken)
        self.nameTxt:SetText(rv.name .. (rv.guild ~= "" and ("  |cFF9E9484<" .. rv.guild .. ">|r") or ""))
        self.nameTxt:SetTextColor(cr, cg, cb)
        self.metaTxt:SetText(string.format(L["最后目击：%s · %s · 备注：%s"],
            rv.lastZone or L["艾泽拉斯"], H.FormatDate(rv.lastSeenAt), rv.note ~= "" and rv.note or L["暂无"]))
        self.scoreTxt:SetText(string.format(L["%d胜 %d负"], rv.kills or 0, rv.deaths or 0))
        self.scoreTxt:SetTextColor((rv.deaths or 0) > (rv.kills or 0) and 0.98 or 0.46, (rv.deaths or 0) > (rv.kills or 0) and 0.42 or 0.92, (rv.deaths or 0) > (rv.kills or 0) and 0.36 or 0.64)
        self.radarTxt:SetText(d.radarEligible and L["★ 野外全屏猩红预警：已激活"] or L["◆ 仅野外胜绩记账（点右上角可设为重点盯防）"])
        self.radarTxt:SetTextColor(d.radarEligible and 0.98 or 0.66, d.radarEligible and 0.48 or 0.84, d.radarEligible and 0.42 or 0.80)

        if H.GetCharKey() == AC.charKey then
            Drill.SetRightAction(L["编辑备注 / 盯防"], function()
                ShowInlineEditDialog(string.format(L["编辑宿敌「%s」备注"], rv.name),
                    L["填写备注并自动开启野外全屏雷达盯防："], rv.note or "", function(txt)
                        rv.note = (txt or ""):match("^%s*(.-)%s*$") or ""
                        rv.manual = true
                        v:Refresh(params)
                    end)
            end, true)
        end

        H.ClearPool(self.pool)
        local y = 0
        for idx, m in ipairs(d.events or {}) do
            local row = MakeTextRow(self.pool, idx, self.scroll.content, CONTENT_W - 40, 28)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            C.ApplyBox(row, { 0.10, 0.115, 0.09, 0.88 }, { 0.34, 0.66, 0.44, 0.72 }, 1)
            row.left:SetText("★ " .. (m.title or ""))
            row.left:SetTextColor(0.46, 0.92, 0.64)
            row.right:SetText((m.zone or "") .. " · " .. H.FormatDate(m.occurredAt))
            row.right:SetTextColor(0.64, 0.60, 0.52)
            row:Show()
            y = y + 32
        end
        self.scroll:SetContentHeight(math.max(10, y))
    end
    return v
end)

-- ============================================================================
-- 8. 艾泽浮生录 -> 声望 & 专业冲刺页 (Rep / Prof Dossier)
-- ============================================================================
Drill.RegisterView("rep_dossier", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local card = C.CreateCard(v, CONTENT_W, H.BODY_H, C.COLORS.borderGold)
    card:SetPoint("TOPLEFT", 0, 0)
    v.title = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.title:SetPoint("TOPLEFT", 16, -16)
    v.title:SetTextColor(0.96, 0.82, 0.45)
    v.bar = C.CreateHorizontalBarRow(card, CONTENT_W - 36, true)
    v.bar:SetPoint("TOPLEFT", 18, -54)
    v.info = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    v.info:SetPoint("TOPLEFT", 18, -114)
    v.info:SetWidth(CONTENT_W - 36)
    v.info:SetJustifyH("LEFT")
    v.info:SetTextColor(0.86, 0.82, 0.74)
    v.linkBtn = C.CreatePillButton(card, "", 240, 28, function() end, true)
    v.linkBtn:SetPoint("TOPLEFT", 18, -166)
    v.linkBtn:Hide()

    function v:Refresh(params)
        local d = AC.DeepData and AC.DeepData.GetReputationDossier(H.GetCharKey(), params and params.name) or nil
        if not d then return end
        self.title:SetText(d.rep.name .. " · " .. d.standingLabel)
        local ratio = (d.standing >= 8) and 1 or ((d.rep.cur or 0) / math.max(1, d.rep.max or 1))
        self.bar:SetRow(d.standingLabel,
            d.standing >= 8 and L["★ 崇拜满级"] or string.format("%d / %d", d.rep.cur or 0, d.rep.max or 1),
            ratio, d.standing >= 8 and "gold" or "teal",
            d.standing >= 8 and L["已达成最高阵营声望"] or string.format(L["距下一阶段还差 %d 点 · 距崇拜累计还差 %d 点"], d.toNext, d.toExalted))
        if d.linkedHeritage then
            self.info:SetText(string.format(L["★ 该阵营关联无限服 65 传承点挑战：「%s」（当前进度 %d/%d）"],
                d.linkedHeritage.name, d.linkedHeritage.cur, d.linkedHeritage.max))
            self.linkBtn.label:SetText(L["查看关联传承挑战 >"])
            local lh = d.linkedHeritage
            self.linkBtn:SetScript("OnClick", function()
                Drill.Push("heritage_detail", { id = lh.id }, lh.name)
            end)
            self.linkBtn:Show()
        else
            self.info:SetText(L["持续完成该阵营任务、副本声望或物资捐献可稳步冲刺崇拜。"])
            self.linkBtn:Hide()
        end
    end
    return v
end)

Drill.RegisterView("prof_dossier", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local card = C.CreateCard(v, CONTENT_W, H.BODY_H, C.COLORS.borderGold)
    card:SetPoint("TOPLEFT", 0, 0)
    v.title = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.title:SetPoint("TOPLEFT", 16, -16)
    v.title:SetTextColor(0.96, 0.82, 0.45)
    v.bar = C.CreateHorizontalBarRow(card, CONTENT_W - 36, true)
    v.bar:SetPoint("TOPLEFT", 18, -54)
    v.scroll = C.CreateScrollArea(card, CONTENT_W - 24, 320)
    v.scroll:SetPoint("TOPLEFT", 12, -112)
    v.pool = {}

    function v:Refresh(params)
        local d = AC.DeepData and AC.DeepData.GetProfessionDossier(H.GetCharKey(), params and params.name) or nil
        if not d then return end
        local pr = d.prof
        self.title:SetText(pr.name .. string.format("  (%d / %d)", pr.rank or 0, pr.maxRank or 300))
        local rTxt = (pr.recipesKnown or 0) > 0 and string.format(L["官方已学配方：%d 张"], pr.recipesKnown) or L["专业技能进度"]
        self.bar:SetRow(rTxt, d.to300 > 0 and string.format(L["距 300 满级差 %d 点"], d.to300) or L["★ 已达 300 宗师"],
            math.min(1, (pr.rank or 0) / 300), pr.isPrimary and "gold" or "teal")
        H.ClearPool(self.pool)
        local y = 0
        for idx, ch in ipairs(d.linkedChallenges or {}) do
            local row = MakeTextRow(self.pool, idx, self.scroll.content, CONTENT_W - 40, 32)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            C.ApplyBox(row, { 0.10, 0.09, 0.075, 0.90 }, { 0.44, 0.36, 0.20, 0.72 }, 1)
            row.left:SetText((ch.completed and "★ " or "○ ") .. ch.name)
            row.left:SetTextColor(ch.completed and 0.96 or 0.90, ch.completed and 0.84 or 0.86, ch.completed and 0.46 or 0.78)
            row.right:SetText(string.format("%d/%d >", ch.cur, ch.max))
            row.right:SetTextColor(0.50, 0.90, 0.84)
            local cid, cname = ch.id, ch.name
            row:SetScript("OnClick", function()
                Drill.Push("heritage_detail", { id = cid }, cname)
            end)
            row:Show()
            y = y + 36
        end
        self.scroll:SetContentHeight(math.max(10, y))
    end
    return v
end)

-- ============================================================================
-- 9. 薪火传承 -> 65 传承点 6 大板块 & 43 单图探索地图册 + 三级单项明细
-- ============================================================================
Drill.RegisterView("heritage_pillars", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local zoneTab = "near" -- "near" | "ek" | "kal"
    local selectedPillar = nil

    local leftCard = C.CreateCard(v, 316, H.BODY_H, C.COLORS.borderGold)
    leftCard:SetPoint("TOPLEFT", 0, 0)
    _, v.pHint = H.AddSectionHeader(leftCard, L["65 传承点 · 板块拆解"], "", C.COLORS.textGold)
    v.pScroll = C.CreateScrollArea(leftCard, 296, 404)
    v.pScroll:SetPoint("TOPLEFT", 10, -34)
    v.pPool = {}

    local rightCard = C.CreateCard(v, 358, H.BODY_H)
    rightCard:SetPoint("TOPLEFT", 324, 0)
    v.rTitle, v.rHint = H.AddSectionHeader(rightCard, L["43 单图探索雷达"], "", C.COLORS.textTeal)

    local zDefs = {
        { key = "near", label = L["差1-3处"], w = 68 },
        { key = "ek",   label = L["东部王国"], w = 72 },
        { key = "kal",  label = L["卡利姆多"], w = 72 },
    }
    v.zBtns = {}
    local zx = 10
    for _, zd in ipairs(zDefs) do
        local b = C.CreatePillButton(rightCard, zd.label, zd.w, 22, function()
            selectedPillar = nil
            zoneTab = zd.key
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", zx, -34)
        v.zBtns[zd.key] = b
        zx = zx + zd.w + 5
    end

    v.rScroll = C.CreateScrollArea(rightCard, 338, 382)
    v.rScroll:SetPoint("TOPLEFT", 10, -62)
    v.rPool = {}

    function v:Refresh(params)
        if params and params.zoneTab then zoneTab = params.zoneTab end
        local d = AC.DeepData and AC.DeepData.GetHeritagePillars() or { pillars = {}, ekZones = {}, kalZones = {}, nearZones = {}, summary = {} }
        local ls = d.summary or {}
        self.pHint:SetText(string.format("%d / %d", ls.legacyPointsCompleted or 0, ls.legacyPointsTotal or 65))

        for k, b in pairs(self.zBtns) do b:SetActive((not selectedPillar) and k == zoneTab) end

        H.ClearPool(self.pPool)
        local py = 0
        for idx, pm in ipairs(d.pillars) do
            local bar = self.pPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.pScroll.content, 282, false)
                self.pPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -py)
            local act = (selectedPillar == pm.name)
            bar:SetRow(pm.name, string.format("%d / %d (%d%%)", pm.completed, pm.total, pm.pct),
                pm.total > 0 and (pm.completed / pm.total) or 0, act and "teal" or "gold")
            local pName = pm.name
            bar:SetScript("OnClick", function()
                selectedPillar = (selectedPillar == pName) and nil or pName
                v:Refresh()
            end)
            bar:Show()
            py = py + 34
        end
        self.pScroll:SetContentHeight(math.max(10, py))

        local list = {}
        if selectedPillar then
            self.rTitle:SetText(L["传承板块 · "] .. selectedPillar)
            for _, pm in ipairs(d.pillars) do
                if pm.name == selectedPillar then list = pm.items or {}; break end
            end
        elseif zoneTab == "ek" then
            self.rTitle:SetText(string.format(L["东部王国探索 (%d图)"], #d.ekZones))
            list = d.ekZones
        elseif zoneTab == "kal" then
            self.rTitle:SetText(string.format(L["卡利姆多探索 (%d图)"], #d.kalZones))
            list = d.kalZones
        else
            self.rTitle:SetText(L["差 1–3 处即制霸的地图"])
            list = d.nearZones
        end
        self.rHint:SetText(string.format(L["共 %d 项"], #list))

        H.ClearPool(self.rPool)
        local ry = 0
        for idx, ch in ipairs(list) do
            local row = MakeTextRow(self.rPool, idx, self.rScroll.content, 324, 30)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ry)
            C.ApplyBox(row, ch.completed and { 0.11, 0.12, 0.085, 0.90 } or { 0.09, 0.085, 0.075, 0.88 },
                ch.completed and { 0.72, 0.58, 0.24, 0.80 } or { 0.28, 0.24, 0.18, 0.65 }, 1)
            row.left:SetText((ch.completed and "★ " or "○ ") .. ch.name)
            row.left:SetTextColor(ch.completed and 0.96 or 0.92, ch.completed and 0.84 or 0.88, ch.completed and 0.46 or 0.78)
            row.right:SetText(string.format("%d/%d >", ch.cur, ch.max))
            row.right:SetTextColor(ch.completed and 0.46 or 0.50, ch.completed and 0.92 or 0.88, ch.completed and 0.64 or 0.84)
            local cid, cname = ch.id, ch.name
            row:SetScript("OnClick", function()
                Drill.Push("heritage_detail", { id = cid }, cname)
            end)
            row:Show()
            ry = ry + 34
        end
        self.rScroll:SetContentHeight(math.max(10, ry))
    end
    return v
end)

Drill.RegisterView("heritage_detail", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local card = C.CreateCard(v, CONTENT_W, H.BODY_H, C.COLORS.borderGold)
    card:SetPoint("TOPLEFT", 0, 0)
    v.icon = card:CreateTexture(nil, "ARTWORK")
    v.icon:SetSize(38, 38)
    v.icon:SetPoint("TOPLEFT", 16, -14)
    v.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    v.title = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.title:SetPoint("TOPLEFT", 64, -14)
    v.title:SetTextColor(0.98, 0.86, 0.48)
    v.desc = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.desc:SetPoint("TOPLEFT", 64, -36)
    v.desc:SetWidth(CONTENT_W - 84)
    v.desc:SetJustifyH("LEFT")
    v.desc:SetTextColor(0.76, 0.72, 0.64)

    v.bar = C.CreateHorizontalBarRow(card, CONTENT_W - 36, false)
    v.bar:SetPoint("TOPLEFT", 18, -64)

    -- In-Context Heritage Strategy & Navigation Guide Card
    local gBox = CreateFrame("Frame", nil, card)
    gBox:SetSize(CONTENT_W - 36, 54)
    gBox:SetPoint("TOPLEFT", 18, -98)
    C.ApplyBox(gBox, { 0.11, 0.095, 0.064, 0.95 }, { 0.68, 0.54, 0.24, 0.85 }, 1)
    v.gHdr = gBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.gHdr:SetPoint("TOPLEFT", 10, -7)
    v.gHdr:SetTextColor(0.98, 0.84, 0.44)
    v.gTip = gBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.gTip:SetPoint("TOPLEFT", 10, -23)
    v.gTip:SetWidth(CONTENT_W - 168)
    v.gTip:SetJustifyH("LEFT")
    v.gTip:SetWordWrap(true)
    v.gTip:SetTextColor(0.86, 0.82, 0.74)
    v.gNavBtn = C.CreatePillButton(gBox, L["★ 一键导航"], 98, 24, function() end, true)
    v.gNavBtn:SetPoint("RIGHT", -10, 0)
    v.gNavBtn:Hide()

    v.scroll = C.CreateScrollArea(card, CONTENT_W - 24, 282)
    v.scroll:SetPoint("TOPLEFT", 12, -160)
    v.pool = {}

    function v:Refresh(params)
        local leg = AC.Analytics and AC.Analytics.GetAccountLegacyProgress("all") or nil
        local ch = nil
        if leg and params and params.id then
            for _, item in ipairs(leg.challenges or {}) do
                if item.id == params.id then ch = item; break end
            end
        end
        if not ch then return end

        self.icon:SetTexture(ch.icon or "Interface\\Icons\\Achievement_General")
        self.title:SetText(ch.name .. (ch.catName ~= "" and ("  |cFF80DBD2[" .. ch.catName .. "]|r") or ""))
        self.desc:SetText(ch.desc or "")
        self.bar:SetRow(ch.completed and L["已完成"] or L["当前进度"],
            string.format("%d / %d (%d%%)", ch.cur, ch.max, ch.pct),
            ch.pct / 100, ch.completed and "gold" or "teal")

        local gd = AC.Guide and AC.Guide.GetHeritageGuide and AC.Guide.GetHeritageGuide(ch) or nil
        if gd then
            self.gHdr:SetText(string.format(L["★ 达成攻略指引（推荐：%s）"], gd.lv or L["任意"]))
            self.gTip:SetText(gd.tip or "")
            if gd.isExplore and not ch.completed and AC.Navigator and AC.Navigator.StartExplorationChain then
                self.gNavBtn.label:SetText(L["★ 顺路连跑"])
                local zKey = gd.zoneKey or ch.zoneKey
                self.gNavBtn:SetScript("OnClick", function()
                    AC.Navigator.StartExplorationChain(zKey)
                end)
                self.gNavBtn:Show()
            elseif gd.nav and gd.nav.mapId and AC.Navigator then
                self.gNavBtn.label:SetText(L["★ 一键导航"])
                local nv = gd.nav
                self.gNavBtn:SetScript("OnClick", function()
                    AC.Navigator.SetWaypoint(nv.mapId, nv.x, nv.y, L[nv.title] or nv.title or ch.name)
                end)
                self.gNavBtn:Show()
            else
                self.gNavBtn:Hide()
            end
        else
            self.gHdr:SetText(L["★ 达成攻略指引"])
            self.gTip:SetText(ch.desc or "")
            self.gNavBtn:Hide()
        end

        if not ch.completed and AC.Heritage and AC.Heritage.SetPinnedChallenge then
            local pinned = (AC.charDB and AC.charDB.pinnedHeritageId == ch.id)
            Drill.SetRightAction(pinned and L["取消 HUD 钉选"] or L["★ 钉选到屏幕"], function()
                AC.Heritage.SetPinnedChallenge(ch.id)
                v:Refresh(params)
            end, not pinned)
        elseif type(GetAchievementLink) == "function" then
            Drill.SetRightAction(L["发成就链接"], function()
                local lnk = AC.SafeString(AC.SafeCall(GetAchievementLink, ch.id), "")
                if lnk ~= "" and AC.DeepData then AC.DeepData.TryInsertChatLink(lnk) end
            end)
        end

        local items = {}
        for idxM, m in ipairs(ch.missing or {}) do items[#items + 1] = { txt = m, done = false, mIdx = idxM } end
        for _, dn in ipairs(ch.doneNames or {}) do items[#items + 1] = { txt = dn, done = true } end
        H.ClearPool(self.pool)
        local y = 0
        local zMapId = (ch.isZoneExplore and AC.AtlasData and AC.AtlasData.ResolveZoneMapID)
            and AC.AtlasData.ResolveZoneMapID(ch.zoneKey or ch.name) or nil
        for idx, it in ipairs(items) do
            local row = MakeTextRow(self.pool, idx, self.scroll.content, CONTENT_W - 40, 24)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            row.left:SetText((it.done and "|cFF6EE39B★|r " or "|cFFF2CC73○|r ") .. it.txt)
            row.left:SetTextColor(it.done and 0.62 or 0.96, it.done and 0.74 or 0.90, it.done and 0.62 or 0.76)
            if not it.done and ch.isZoneExplore and AC.Navigator and AC.Navigator.ResolveExploreCoord then
                local rMid, rx, ry, prec = AC.Navigator.ResolveExploreCoord(ch.zoneKey, it.txt, zMapId, it.mIdx)
                if rMid and rMid > 0 then
                    row.right:SetText(prec == "exact" and string.format("(%.0f,%.0f) %s", rx, ry, L["导航"]) or L["迷雾导航"])
                    row.right:SetTextColor(0.46, 0.92, 0.86)
                    local subNm, zKey, aid = it.txt, ch.zoneKey, ch.id
                    row:SetScript("OnClick", function()
                        AC.Navigator.SetWaypoint(rMid, rx, ry, subNm, { zoneKey = zKey, subzone = subNm, achId = aid })
                    end)
                else
                    row.right:SetText(L["待完成"])
                    row.right:SetTextColor(0.92, 0.76, 0.40)
                    row:SetScript("OnClick", nil)
                end
            elseif not it.done and AC.Guide and AC.Guide.FindDungeonGuide and AC.Navigator then
                local dg = AC.Guide.FindDungeonGuide(it.txt)
                if dg and dg.mapId then
                    row.right:SetText(L["导航去副本"])
                    row.right:SetTextColor(0.46, 0.92, 0.86)
                    row:SetScript("OnClick", function()
                        AC.Navigator.SetWaypoint(dg.mapId, dg.x, dg.y, L[dg.name] or dg.name, { zoneKey = dg.zone })
                    end)
                else
                    row.right:SetText(L["待完成"])
                    row.right:SetTextColor(0.92, 0.76, 0.40)
                    row:SetScript("OnClick", nil)
                end
            else
                row.right:SetText(it.done and L["已达成"] or L["待完成"])
                row.right:SetTextColor(it.done and 0.46 or 0.92, it.done and 0.88 or 0.76, it.done and 0.60 or 0.40)
                row:SetScript("OnClick", nil)
            end
            row:Show()
            y = y + 25
        end
        self.scroll:SetContentHeight(math.max(10, y))
    end
    return v
end)

-- ============================================================================
-- 10. 群英族谱 -> 战网小号全身巡检档案 (Offline Alt Gear + Raid Lockouts!)
-- ============================================================================
Drill.RegisterView("alt_inspector", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    v.kpis = {
        info = C.CreateKPICard(v, 164, 64, L["角色概况"], C.COLORS.textGold, C.COLORS.borderGold),
        gold = C.CreateKPICard(v, 164, 64, L["随身资产与背包"], C.COLORS.textGreen),
        lock = C.CreateKPICard(v, 164, 64, L["本周团本进度 CD"], C.COLORS.textTeal),
        prof = C.CreateKPICard(v, 164, 64, L["专业与生涯"], C.COLORS.textWarm),
    }
    v.kpis.info:SetPoint("TOPLEFT", 0, 0)
    v.kpis.gold:SetPoint("TOPLEFT", 172, 0)
    v.kpis.lock:SetPoint("TOPLEFT", 344, 0)
    v.kpis.prof:SetPoint("TOPLEFT", 516, 0)

    local eqCard = C.CreateCard(v, 412, 380, C.COLORS.borderGold)
    eqCard:SetPoint("TOPLEFT", 0, -72)
    _, v.eqHint = H.AddSectionHeader(eqCard, L["全身实装清单（悬停看暴雪原装属性）"], "", C.COLORS.textGold)
    v.eqScroll = C.CreateScrollArea(eqCard, 392, 336)
    v.eqScroll:SetPoint("TOPLEFT", 10, -34)
    v.eqPool = {}

    local sideCard = C.CreateCard(v, 262, 380)
    sideCard:SetPoint("TOPLEFT", 420, -72)
    _, v.sideHint = H.AddSectionHeader(sideCard, L["本周团本 CD & 专业技能"], "", C.COLORS.textTeal)
    v.sideScroll = C.CreateScrollArea(sideCard, 242, 336)
    v.sideScroll:SetPoint("TOPLEFT", 10, -34)
    v.sidePool = {}

    function v:Refresh(params)
        local ck = (params and params.charKey) or H.GetCharKey()
        local d = AC.DeepData and AC.DeepData.GetAltDossier(ck) or nil
        if not d then return end

        Drill.SetRightAction(L["切换主面板到此角色"], function()
            H.SetCharKey(ck)
            Drill.Clear()
            if AC.OpenTab then AC.OpenTab("overview") end
        end, true)

        self.kpis.info:SetData(string.format("Lv.%d %s", d.level, d.meta.className or ""),
            string.format(L["累计 %s · 均装 %.1f"], AC.FormatPlayTime(d.totalPlayedSec or 0), d.avgItemLevel or 0))
        local bagSub = (d.bags.total or 0) > 0 and string.format(L["背包空位 %d / %d"], d.bags.free or 0, d.bags.total) or L["下次登录自动记录背包"]
        self.kpis.gold:SetData(AC.FormatMoney(d.moneyCopper or 0), bagSub)
        self.kpis.lock:SetData(string.format(L["%d 个锁定"], #d.lockouts),
            #d.lockouts > 0 and L["已自动过滤过期 CD"] or L["本周团本全部可打"])
        self.kpis.prof:SetData(string.format(L["%d 项专业"], #d.professions),
            string.format(L["%d 任务 · %d 斩怪"], d.quests or 0, d.kills or 0))

        self.eqHint:SetText(string.format(L["已缓存 %d 件"], #d.equipment))
        H.ClearPool(self.eqPool)
        local ey = 0
        for idx, eq in ipairs(d.equipment) do
            local row = self.eqPool[idx]
            if not row then
                row = CreateFrame("Button", nil, self.eqScroll.content)
                row:SetSize(378, 30)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(22, 22)
                row.icon:SetPoint("LEFT", 5, 0)
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.slot = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.slot:SetPoint("LEFT", 33, 0)
                row.slot:SetWidth(42)
                row.slot:SetJustifyH("LEFT")
                row.slot:SetTextColor(0.58, 0.54, 0.46)
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.name:SetPoint("LEFT", 76, 0)
                row.name:SetWidth(246)
                row.name:SetJustifyH("LEFT")
                row.name:SetWordWrap(false)
                row.ilvl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.ilvl:SetPoint("RIGHT", -8, 0)
                row.ilvl:SetTextColor(0.92, 0.78, 0.44)
                self.eqPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ey)
            C.ApplyBox(row, { 0.095, 0.088, 0.076, 0.86 }, { 0.26, 0.22, 0.16, 0.62 }, 1)
            row.icon:SetTexture(eq.icon)
            row.slot:SetText(L[eq.slotName] or eq.slotName)
            local qr, qg, qb = AC.Armory and AC.Armory.GetQualityColor(eq.quality) or 0.96, 0.92, 0.82
            row.name:SetText(eq.name)
            row.name:SetTextColor(qr, qg, qb)
            row.ilvl:SetText((eq.itemLevel or 0) > 0 and ("i" .. tostring(eq.itemLevel)) or "")
            local snap = eq
            row:SetScript("OnEnter", function(s)
                if not GameTooltip then return end
                GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                if snap.link and snap.link ~= "" then
                    pcall(GameTooltip.SetHyperlink, GameTooltip, snap.link)
                elseif snap.itemId and snap.itemId > 0 then
                    pcall(GameTooltip.SetItemByID, GameTooltip, snap.itemId)
                end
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
            ey = ey + 33
        end
        if #d.equipment == 0 then
            local row = MakeTextRow(self.eqPool, 1, self.eqScroll.content, 378, 42)
            row:SetPoint("TOPLEFT", 0, 0)
            row.left:SetText(L["请登录一次该角色，系统将自动静默快照全身 17 件实装与团本 CD。"])
            row.left:SetTextColor(0.62, 0.58, 0.50)
            row.right:SetText("")
            row:Show()
            ey = 44
        end
        self.eqScroll:SetContentHeight(math.max(10, ey))

        -- Right: Active Raid Lockouts + Professions
        H.ClearPool(self.sidePool)
        local sy, sIdx = 0, 0
        for _, lk in ipairs(d.lockouts) do
            sIdx = sIdx + 1
            local row = MakeTextRow(self.sidePool, sIdx, self.sideScroll.content, 228, 32)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -sy)
            C.ApplyBox(row, { 0.12, 0.085, 0.075, 0.90 }, { 0.72, 0.34, 0.24, 0.78 }, 1)
            row.left:SetText(string.format("%s (%d/%d)", lk.name, lk.encounterProgress, lk.numEncounters))
            row.left:SetTextColor(0.98, 0.74, 0.48)
            row.right:SetText(AC.FormatShortDuration(lk.remainingSec))
            row.right:SetTextColor(0.76, 0.72, 0.64)
            row:Show()
            sy = sy + 36
        end
        for _, pr in ipairs(d.professions) do
            sIdx = sIdx + 1
            local row = MakeTextRow(self.sidePool, sIdx, self.sideScroll.content, 228, 28)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -sy)
            C.ApplyBox(row, { 0.095, 0.105, 0.10, 0.88 }, { 0.28, 0.54, 0.50, 0.65 }, 1)
            row.left:SetText((pr.isPrimary and L["[主] "] or L["[副] "]) .. pr.name)
            row.left:SetTextColor(0.92, 0.88, 0.78)
            row.right:SetText(string.format("%d/%d", pr.rank or 0, pr.maxRank or 300))
            row.right:SetTextColor(0.50, 0.90, 0.84)
            row:Show()
            sy = sy + 32
        end
        self.sideScroll:SetContentHeight(math.max(10, sy))
    end
    return v
end)

-- ============================================================================
-- 11. 行者小传 -> 完整编年史档案馆 (Chronicle Archive + Edit & Pin Quote)
-- ============================================================================
Drill.RegisterView("chronicle_archive", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local catFilter = "all"
    local searchText = ""
    local page, perPage = 1, 9
    local function changePage(target)
        page = target
        v.scroll:ResetScroll()
        v:Refresh()
    end

    if StaticPopupDialogs then
        StaticPopupDialogs.FOREVERTALE_DELETE_NOTE = {
            text = L["确定删除这条随笔？此操作无法撤销。"] .. "\n\n%s",
            button1 = L["删除"], button2 = CANCEL or L["取消"],
            OnAccept = function(_, d)
                if d and d.charKey == AC.charKey and H.GetCharKey() == d.charKey then
                    AC.DeleteCustomNote(d.id, d.occurredAt, d.title)
                end
            end,
            timeout = 60, whileDead = true, hideOnEscape = true,
        }
    end

    local topBar = C.CreateCard(v, CONTENT_W, 34)
    topBar:SetPoint("TOPLEFT", 0, 0)

    local cDefs = {
        { key = "all",      label = L["全部"],   w = 78 },
        { key = "note",     label = L["随笔"],   w = 78 },
        { key = "level",    label = L["升级"],   w = 78 },
        { key = "boss",     label = L["首领"],   w = 78 },
        { key = "heritage", label = L["传承"],   w = 78 },
        { key = "wealth",   label = L["财富"],   w = 78 },
        { key = "pvp",      label = L["雪耻"],   w = 78 },
    }
    v.cBtns = {}
    local cx = 8
    for _, cd in ipairs(cDefs) do
        local b = C.CreatePillButton(topBar, cd.label, cd.w, 22, function()
            catFilter = cd.key
            changePage(1)
        end)
        b:SetWidth(cd.w)
        b:SetPoint("LEFT", cx, 0)
        v.cBtns[cd.key] = b
        cx = cx + cd.w + 4
    end

    local sb = CreateFrame("EditBox", nil, topBar)
    sb:SetSize(210, 22)
    sb:SetPoint("RIGHT", -8, 0)
    sb:SetAutoFocus(false)
    sb:SetFontObject(GameFontHighlightSmall)
    sb:SetTextInsets(6, 6, 0, 0)
    C.ApplyBox(sb, { 0.05, 0.045, 0.04, 0.98 }, { 0.48, 0.38, 0.22, 0.85 }, 1)
    local ph = sb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ph:SetPoint("LEFT", 6, 0)
    ph:SetText(L["搜索关键字或地名..."])
    ph:SetTextColor(0.48, 0.44, 0.38)
    sb:SetScript("OnTextChanged", function(self)
        local txt = self:GetText() or ""
        ph:SetShown(txt == "")
        if txt ~= searchText then
            searchText = txt
            changePage(1)
        end
    end)
    sb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    sb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

    local listCard = C.CreateCard(v, CONTENT_W, H.BODY_H - 42, C.COLORS.borderGold)
    listCard:SetPoint("TOPLEFT", 0, -42)
    _, v.hint = H.AddSectionHeader(listCard, L["完整旅途编年史档案馆"], "", C.COLORS.textGold)
    v.scroll = C.CreateScrollArea(listCard, CONTENT_W - 20, 426)
    v.scroll:SetPoint("TOPLEFT", 10, -34)
    v.pool = {}

    v.prev = C.CreatePillButton(listCard, L["< 上一页"], 92, 26, function() changePage(page - 1) end)
    v.prev:SetPoint("BOTTOMLEFT", 12, 12)
    v.next = C.CreatePillButton(listCard, L["下一页 >"], 92, 26, function() changePage(page + 1) end)
    v.next:SetPoint("BOTTOMRIGHT", -12, 12)
    v.position = listCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    v.position:SetPoint("BOTTOM", 0, 18)
    v.empty = listCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    v.empty:SetPoint("CENTER")
    v.empty:SetText(L["暂无匹配记录，可更换分类或清空搜索。"])

    function v:Refresh(params)
        if params and self.params ~= params then
            self.params = params
            catFilter = self.cBtns[params.filter] and params.filter or "all"
            page, searchText = 1, ""
            sb:SetText("")
            self.scroll:ResetScroll()
        elseif self.charKey ~= H.GetCharKey() then
            page = 1
            self.scroll:ResetScroll()
        end
        self.charKey = H.GetCharKey()
        local isSelf = (H.GetCharKey() == AC.charKey)
        if isSelf then
            Drill.SetRightAction(L["+ 记随笔"], function()
                if AC.OpenQuickNoteDialog then AC.OpenQuickNoteDialog() end
            end, true)
        end
        for k, b in pairs(self.cBtns) do b:SetActive(k == catFilter) end

        local d = AC.DeepData and AC.DeepData.GetChronicleArchive(H.GetCharKey(), catFilter, searchText) or { rows = {}, featuredQuoteId = nil }
        self.hint:SetText(isSelf and string.format(L["共 %d 条记录 · 随笔可编辑并一键设为手账卡片金句"], #d.rows)
            or L["离线角色 · 仅供阅读"])
        local pages = math.max(1, math.ceil(#d.rows / perPage))
        page = math.max(1, math.min(page, pages))
        local offset = (page - 1) * perPage
        self.prev:SetShown(page > 1)
        self.next:SetShown(page < pages)
        self.empty:SetShown(#d.rows == 0)
        self.position:SetText(#d.rows > 0 and string.format("%d – %d  /  %d", offset + 1, math.min(#d.rows, offset + perPage), #d.rows) or "")

        H.ClearPool(self.pool)
        local y = 0
        for idx = 1, math.min(perPage, #d.rows - offset) do
            local m = d.rows[offset + idx]
            local row = self.pool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.scroll.content)
                row:SetSize(CONTENT_W - 36, 42)
                row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.title:SetPoint("TOPLEFT", 10, -6)
                row:EnableMouse(true)
                row:SetScript("OnEnter", function(r)
                    if not GameTooltip then return end
                    GameTooltip:SetOwner(r, "ANCHOR_TOP")
                    GameTooltip:SetText(r.title:GetText(), 1, 0.91, 0.74, 1, true)
                    GameTooltip:AddLine(r.meta:GetText(), 0.76, 0.8, 0.84, true)
                    GameTooltip:Show()
                end)
                row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
                row.title:SetJustifyH("LEFT")
                row.title:SetWordWrap(false)
                row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.meta:SetPoint("BOTTOMLEFT", 10, 6)
                row.meta:SetTextColor(0.58, 0.54, 0.46)
                row.pinBtn = C.CreatePillButton(row, L["设为金句"], 106, 24, function() end)
                row.pinBtn:SetPoint("RIGHT", -142, 0)
                row.editBtn = C.CreatePillButton(row, L["编辑"], 62, 24, function() end)
                row.editBtn:SetPoint("RIGHT", -76, 0)
                row.delBtn = C.CreatePillButton(row, L["删除"], 62, 24, function() end)
                row.delBtn:SetPoint("RIGHT", -10, 0)
                self.pool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            local isNote = (m.type == "custom_note")
            local isFeatured = isNote and d.featuredQuoteId and (d.featuredQuoteId == m.id)
            C.ApplyBox(row, isFeatured and { 0.14, 0.115, 0.068, 0.95 } or { 0.095, 0.088, 0.076, 0.88 },
                isFeatured and C.COLORS.borderGold or { 0.26, 0.22, 0.16, 0.62 }, 1)
            row.title:SetText((isFeatured and "|cFFFFD100★|r " or "") .. (m.title or ""))
            row.title:SetTextColor(isNote and 0.98 or 0.92, isNote and 0.88 or 0.88, isNote and 0.56 or 0.78)
            row.meta:SetText(string.format("Lv.%d · %s · %s", m.level or 1, m.zone or L["艾泽拉斯"], m.occurredAt and date("%Y-%m-%d %H:%M", m.occurredAt) or "—"))

            local showActions = isSelf and isNote
            row.title:SetWidth(showActions and 544 or 794)
            row.pinBtn:SetShown(showActions)
            row.editBtn:SetShown(showActions)
            row.delBtn:SetShown(showActions)
            if showActions then
                local mId, mTitle, mAt = m.id, m.title, m.occurredAt
                row.pinBtn.label:SetText(isFeatured and L["★ 已置顶"] or L["设为金句"])
                row.pinBtn:SetActive(isFeatured)
                row.pinBtn:SetScript("OnClick", function()
                    AC.SetFeaturedQuote(mId)
                end)
                row.editBtn:SetScript("OnClick", function()
                    ShowInlineEditDialog(L["编辑旅途随笔"], L["修改随笔正文（回车保存）："], mTitle, function(txt)
                        if H.GetCharKey() == AC.charKey then AC.EditCustomNote(mId, txt, mTitle) end
                    end)
                end)
                row.delBtn:SetScript("OnClick", function()
                    if StaticPopupDialogs and StaticPopup_Show then
                        StaticPopup_Show("FOREVERTALE_DELETE_NOTE", mTitle, nil, {
                            charKey = AC.charKey, id = mId, occurredAt = mAt, title = mTitle,
                        })
                    end
                end)
            end
            row:Show()
            y = y + 46
        end
        self.scroll:SetContentHeight(math.max(10, y))
    end
    return v
end)

-- ============================================================================
-- 12. 冒险指引中心 (必做任务链实时进度 / 阶段神兵推荐 / 最易拿传承点)
-- ============================================================================
Drill.RegisterView("adventure_guide", function(parent, H)
    local C = H.GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local tabMode = "quests" -- "quests" | "gear" | "heritage"
    local qCatFilter = "all" -- "all" | "class" | "dungeon" | "raid"

    v.tabBtns = {}
    local tDefs = {
        { key = "quests",   label = L["必做任务链"],   w = 104 },
        { key = "gear",     label = L["阶段神兵推荐"], w = 112 },
        { key = "heritage", label = L["最易拿传承点"], w = 112 },
    }
    local tx = 0
    for _, td in ipairs(tDefs) do
        local tb = C.CreatePillButton(v, td.label, td.w, 26, function()
            tabMode = td.key
            v:Refresh()
        end)
        tb:SetPoint("TOPLEFT", tx, 0)
        v.tabBtns[td.key] = tb
        tx = tx + td.w + 6
    end

    v.qFilterBtns = {}
    local qfDefs = {
        { key = "all",     label = L["全部"],   w = 48 },
        { key = "class",   label = L["职业"],   w = 48 },
        { key = "dungeon", label = L["副本"],   w = 48 },
        { key = "raid",    label = L["门任务"], w = 62 },
    }
    local qfx = 0
    for i = #qfDefs, 1, -1 do
        local fd = qfDefs[i]
        local fb = C.CreatePillButton(v, fd.label, fd.w, 22, function()
            qCatFilter = fd.key
            v:Refresh()
        end)
        fb:SetPoint("TOPRIGHT", -qfx, -2)
        qfx = qfx + fd.w + 5
        v.qFilterBtns[fd.key] = fb
    end

    local bodyCard = C.CreateCard(v, CONTENT_W, H.BODY_H - 34, C.COLORS.borderGold)
    bodyCard:SetPoint("TOPLEFT", 0, -34)
    v.bodyTitle, v.bodyHint = H.AddSectionHeader(bodyCard, L["必做任务链实时进度"], "", C.COLORS.textGold)
    v.scroll = C.CreateScrollArea(bodyCard, CONTENT_W - 20, H.BODY_H - 76)
    v.scroll:SetPoint("TOPLEFT", 10, -34)
    v.qPool, v.gPool, v.hPool = {}, {}, {}

    function v:Refresh(params)
        if params and params.tab then
            tabMode = params.tab
        end
        for k, b in pairs(self.tabBtns) do b:SetActive(k == tabMode) end
        for k, b in pairs(self.qFilterBtns) do
            b:SetShown(tabMode == "quests")
            b:SetActive(k == qCatFilter)
        end

        if AC.Navigator and AC.Navigator.StartExplorationChain then
            Drill.SetRightAction(L["★ 当前图顺路探索"], function()
                AC.Navigator.StartExplorationChain()
            end, true)
        end

        H.ClearPool(self.qPool)
        H.ClearPool(self.gPool)
        H.ClearPool(self.hPool)
        local ck = H.GetCharKey()
        local y = 0

        if tabMode == "quests" then
            local list = AC.Guide and AC.Guide.GetQuestChains and AC.Guide.GetQuestChains(ck, qCatFilter) or {}
            self.bodyTitle:SetText(L["必做任务链实时进度（原生校验完成状态）"])
            self.bodyHint:SetText(string.format(L["共 %d 条精选任务链"], #list))
            for idx, ch in ipairs(list) do
                local row = self.qPool[idx]
                if not row then
                    row = CreateFrame("Frame", nil, self.scroll.content)
                    row:SetSize(CONTENT_W - 36, 58)
                    row.title = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.title:SetPoint("TOPLEFT", 10, -7)
                    row.title:SetWidth(420)
                    row.title:SetJustifyH("LEFT")
                    row.title:SetWordWrap(false)
                    row.reward = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.reward:SetPoint("TOPLEFT", 10, -25)
                    row.reward:SetWidth(460)
                    row.reward:SetJustifyH("LEFT")
                    row.reward:SetWordWrap(false)
                    row.reward:SetTextColor(0.94, 0.80, 0.44)
                    row.step = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.step:SetPoint("BOTTOMLEFT", 10, 6)
                    row.step:SetWidth(460)
                    row.step:SetJustifyH("LEFT")
                    row.step:SetWordWrap(false)
                    row.step:SetTextColor(0.64, 0.78, 0.76)
                    row.status = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.status:SetPoint("TOPRIGHT", -10, -8)
                    row.navBtn = C.CreatePillButton(row, L["导航接取"], 76, 22, function() end, true)
                    row.navBtn:SetPoint("BOTTOMRIGHT", -10, 7)
                    self.qPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -y)
                local done = (ch.status == "done")
                local active = (ch.status == "active")
                C.ApplyBox(row,
                    done and { 0.08, 0.13, 0.095, 0.92 } or (active and { 0.10, 0.12, 0.14, 0.96 } or { 0.09, 0.082, 0.070, 0.92 }),
                    done and { 0.30, 0.76, 0.48, 0.75 } or (active and { 0.36, 0.84, 0.80, 0.92 } or { 0.36, 0.28, 0.20, 0.76 }), 1)
                row.title:SetText(string.format("%s  |cFF9E9484(Lv.%s)|r", ch.name, ch.recLv or ""))
                row.title:SetTextColor(done and 0.56 or 0.98, done and 0.90 or 0.92, done and 0.66 or 0.78)
                row.reward:SetText(L["奖励："] .. (ch.reward or ""))
                local stLabel = done and L["★ 已完成"] or (active and L["◆ 进行中"] or (ch.status == "locked" and L["等级未到"] or L["○ 可接取"]))
                row.status:SetText(string.format("%s (%d/%d)", stLabel, ch.doneCnt or 0, ch.totalSteps or 1))
                row.status:SetTextColor(done and 0.46 or (active and 0.48 or 0.94), done and 0.92 or (active and 0.90 or 0.78), done and 0.64 or (active and 0.86 or 0.44))
                local nxt = ch.nextStep
                if not done and nxt then
                    row.step:SetText(string.format(L["下一步：%s · %s"], nxt.name or "", nxt.npc or ""))
                    if nxt.mapId and AC.Navigator then
                        row.navBtn:SetScript("OnClick", function()
                            AC.Navigator.SetWaypoint(nxt.mapId, nxt.x, nxt.y, nxt.name)
                        end)
                        row.navBtn:Show()
                    else
                        row.navBtn:Hide()
                    end
                else
                    row.step:SetText(L["该精选任务链已全部达成！"])
                    row.navBtn:Hide()
                end
                row:Show()
                y = y + 62
            end

        elseif tabMode == "gear" then
            local list = AC.Guide and AC.Guide.GetGearMilestones and AC.Guide.GetGearMilestones(ck) or {}
            self.bodyTitle:SetText(L["阶段必拿神兵 & 核心蓝装指引（按当前职业自动筛选）"])
            self.bodyHint:SetText(string.format(L["共 %d 件阶段里程碑"], #list))
            for idx, gm in ipairs(list) do
                local row = self.gPool[idx]
                if not row then
                    row = CreateFrame("Frame", nil, self.scroll.content)
                    row:SetSize(CONTENT_W - 36, 54)
                    row.title = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.title:SetPoint("TOPLEFT", 10, -7)
                    row.title:SetWidth(400)
                    row.title:SetJustifyH("LEFT")
                    row.title:SetWordWrap(false)
                    row.src = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.src:SetPoint("TOPLEFT", 10, -24)
                    row.src:SetWidth(450)
                    row.src:SetJustifyH("LEFT")
                    row.src:SetWordWrap(false)
                    row.src:SetTextColor(0.50, 0.88, 0.84)
                    row.tip = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.tip:SetPoint("BOTTOMLEFT", 10, 6)
                    row.tip:SetWidth(470)
                    row.tip:SetJustifyH("LEFT")
                    row.tip:SetWordWrap(false)
                    row.tip:SetTextColor(0.76, 0.72, 0.64)
                    row.badge = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.badge:SetPoint("TOPRIGHT", -10, -8)
                    row.navBtn = C.CreatePillButton(row, L["导航去刷"], 76, 22, function() end, true)
                    row.navBtn:SetPoint("BOTTOMRIGHT", -10, 6)
                    self.gPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -y)
                C.ApplyBox(row,
                    gm.owned and { 0.08, 0.13, 0.095, 0.92 } or (gm.inBand and { 0.14, 0.11, 0.068, 0.96 } or { 0.088, 0.080, 0.070, 0.90 }),
                    gm.owned and { 0.30, 0.76, 0.48, 0.75 } or (gm.inBand and C.COLORS.borderGold or { 0.30, 0.24, 0.18, 0.72 }), 1)
                row.title:SetText(string.format("%s  |cFF9E9484(%s)|r", gm.name, gm.lvText or ""))
                row.title:SetTextColor(gm.owned and 0.56 or (gm.inBand and 0.98 or 0.86), gm.owned and 0.90 or (gm.inBand and 0.86 or 0.82), gm.owned and 0.66 or (gm.inBand and 0.48 or 0.74))
                row.src:SetText(L["来源："] .. (gm.source or ""))
                row.tip:SetText(gm.tip or "")
                row.badge:SetText(gm.owned and L["★ 已入手"] or (gm.inBand and L["★ 当前推荐"] or gm.lvText))
                row.badge:SetTextColor(gm.owned and 0.46 or (gm.inBand and 0.98 or 0.68), gm.owned and 0.92 or (gm.inBand and 0.84 or 0.64), gm.owned and 0.64 or (gm.inBand and 0.44 or 0.56))
                if gm.nav and gm.nav.mapId and AC.Navigator then
                    local nv = gm.nav
                    row.navBtn:SetScript("OnClick", function()
                        AC.Navigator.SetWaypoint(nv.mapId, nv.x, nv.y, nv.title or gm.name, { zoneKey = nv.zone })
                    end)
                    row.navBtn:Show()
                else
                    row.navBtn:Hide()
                end
                row:Show()
                y = y + 58
            end

        else -- heritage top recommendations
            local list = AC.Guide and AC.Guide.GetRecommendedHeritage and AC.Guide.GetRecommendedHeritage(ck, 10) or {}
            self.bodyTitle:SetText(L["当下最易拿的薪火传承点 TOP 推荐"])
            self.bodyHint:SetText(string.format(L["结合当前职业、专业与进度精选 %d 项"], #list))
            for idx, rec in ipairs(list) do
                local ch = rec.ch
                local gd = rec.guide or {}
                local row = self.hPool[idx]
                if not row then
                    row = CreateFrame("Button", nil, self.scroll.content)
                    row:SetSize(CONTENT_W - 36, 54)
                    row.ico = row:CreateTexture(nil, "ARTWORK")
                    row.ico:SetSize(30, 30)
                    row.ico:SetPoint("LEFT", 10, 0)
                    row.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    row.title = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.title:SetPoint("TOPLEFT", 48, -7)
                    row.title:SetWidth(380)
                    row.title:SetJustifyH("LEFT")
                    row.title:SetWordWrap(false)
                    row.tip = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.tip:SetPoint("BOTTOMLEFT", 48, 7)
                    row.tip:SetWidth(430)
                    row.tip:SetJustifyH("LEFT")
                    row.tip:SetWordWrap(false)
                    row.tip:SetTextColor(0.76, 0.72, 0.64)
                    row.prog = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.prog:SetPoint("TOPRIGHT", -10, -8)
                    row.prog:SetTextColor(0.50, 0.92, 0.86)
                    row.navBtn = C.CreatePillButton(row, L["查看攻略 >"], 78, 22, function() end)
                    row.navBtn:SetPoint("BOTTOMRIGHT", -10, 6)
                    self.hPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -y)
                C.ApplyBox(row, { 0.095, 0.086, 0.072, 0.94 }, { 0.44, 0.36, 0.22, 0.80 }, 1)
                row.ico:SetTexture(ch.icon or "Interface\\Icons\\Achievement_General")
                row.title:SetText(string.format("%s  |cFF50E3D4[%s]|r", ch.name or "", rec.reason or ""))
                row.title:SetTextColor(0.98, 0.86, 0.48)
                row.tip:SetText(gd.tip or ch.desc or "")
                row.prog:SetText(string.format("%d / %d (%d%%)", ch.cur or 0, ch.max or 1, ch.pct or 0))
                local cid, cname = ch.id, ch.name
                local openDet = function()
                    Drill.Push("heritage_detail", { id = cid }, cname)
                end
                row:SetScript("OnClick", openDet)
                row.navBtn:SetScript("OnClick", openDet)
                row:Show()
                y = y + 58
            end
        end
        self.scroll:SetContentHeight(math.max(10, y))
    end
    return v
end)

-- ============================================================================
-- 13. Data sources. Keep this in the original 1.7.0 load list for live reloads.
-- ============================================================================
do
    -- The report is built from the same per-character values as the journal.
    -- Opening it does not run a scan or invent timestamps for an old save.
    local statusKeys = {
        ready = "读取完成", partial = "部分可用", unsupported = "客户端不支持",
        failed = "本次读取失败", unscanned = "尚未读取",
    }
    local sourceKeys = { official = "官方读数", cached = "上次有效值", tracked = "本地记录" }
    local metrics = {
        { "quests", "完成任务" }, { "kills", "击杀" }, { "deaths", "阵亡" },
    }

    function AC.SourceStatus(report)
        if not report.isLive then return L["离线快照"], "textSub" end
        if report.pending then return L["等待刷新"], "textBlue" end
        local key = statusKeys[report.status] or statusKeys.unscanned
        return L[key], report.status == "ready" and "textTeal" or "textGold"
    end

    function AC.ShowSources()
        if not AC.uiFrame or not AC.uiFrame:IsShown() then AC.OpenTab("overview") end
        return Drill.Push("sources", {}, L["数据来源"])
    end

    local function label(parent, x, y, w, role, color, align)
        local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        AC.Theme.ApplyFont(fs, role, color)
        fs:SetPoint("TOPLEFT", x, -y)
        fs:SetWidth(w)
        fs:SetJustifyH(align or "LEFT")
        fs:SetWordWrap(false)
        return fs
    end

    local function stamp(ts)
        return (ts and ts > 0) and date("%Y-%m-%d %H:%M", ts) or L["无时间记录"]
    end

    Drill.RegisterView("sources", function(parent, H)
        local C, W = H.GetC(), H.CONTENT_W
        local v = CreateFrame("Frame", nil, parent)
        v:SetAllPoints(parent)
        local header = C.CreateCard(v, W, 96)
        header:SetPoint("TOPLEFT", 0, 0)
        local title = label(header, 20, 15, 520, "Display", "textPrimary")
        local status = label(header, 550, 17, 282, "Title", "textTeal", "RIGHT")
        local timeLine = label(header, 20, 44, 812, "Body", "textSub")
        local counts = label(header, 20, 66, 812, "Body", "textSub")

        local tableCard = C.CreateCard(v, W, 232)
        tableCard:SetPoint("TOPLEFT", 0, -106)
        local fields = {
            { 20, 118, "生涯统计" }, { 142, 93, "手账显示", "RIGHT" }, { 250, 100, "官方数值", "RIGHT" },
            { 366, 98, "本地累计", "RIGHT" }, { 506, 136, "采用来源" }, { 650, 180, "官方读取时间", "RIGHT" },
        }
        local headers, rows = {}, {}
        for i, field in ipairs(fields) do
            headers[i] = label(tableCard, field[1], 16, field[2], "Caption", "textSub", field[4])
        end
        for index = 1, #metrics do
            local y = 39 + (index - 1) * 62
            local rule = tableCard:CreateTexture(nil, "ARTWORK")
            rule:SetPoint("TOPLEFT", 18, -y)
            rule:SetSize(W - 36, 1)
            rule:SetColorTexture(0.64, 0.65, 0.64, 0.20)
            local row = {}
            for i, field in ipairs(fields) do
                row[i] = label(tableCard, field[1], y + (i == 2 and 20 or 23), field[2],
                    i == 2 and "KPI" or "Section", i == 2 and "textGold" or "textPrimary", field[4])
            end
            rows[index] = row
        end

        local extra = C.CreateCard(v, W, 108)
        extra:SetPoint("TOPLEFT", 0, -348)
        local clocks = {}
        for i = 1, 2 do
            local x = 20 + (i - 1) * 416
            clocks[i] = {
                head = label(extra, x, 14, 388, "Caption", "textSub"),
                value = label(extra, x, 36, 388, "KPI", "textPrimary"),
                detail = label(extra, x, 70, 388, "Body", "textSub"),
            }
        end
        local help = label(v, 14, 473, 646, "Body", "textSub")
        help:SetWordWrap(true)
        help:SetSpacing(5)
        local audit = C.CreatePillButton(v, "", 152, 30, function() AC.ShowAuditDialog() end)
        audit:SetPoint("TOPRIGHT", -12, -478)

        local function refresh()
            local key = H.GetCharKey()
            local report = AC.Profile.GetSourceReport(key)
            if not report.isLive or report.pending then return end
            local function redraw()
                if v:IsVisible() and H.GetCharKey() == key then
                    AC.InvalidateShellCache()
                    AC.RefreshUI()
                end
            end
            AC.Profile.SyncNativeStatsIfDirty(true, redraw)
            redraw()
        end

        function v:Refresh()
            local key = H.GetCharKey()
            local db, live = AC.Analytics.GetCharacterDB(key)
            if not db then return end
            local report = AC.Profile.GetSourceReport(key)
            local summary = db.summary or {}
            local state, color = AC.SourceStatus(report)
            title:SetText((db.meta.name or "") .. "   /   " .. L["数据来源"])
            AC.Theme.ApplyFont(status, "Title", color)
            status:SetText(state)
            timeLine:SetText(string.format(L["上次尝试  %s     ·     最近成功读取  %s"], stamp(report.attemptedAt), stamp(report.updatedAt)))
            counts:SetText(live and string.format(L["最近一次扫描读取 %d 项，保留历史值 %d 项。"], report.received, report.retained)
                or L["此角色当前离线。请登录该角色更新数据。"])
            if live and not report.pending then
                Drill.SetRightAction(L["刷新官方统计"], refresh, true)
            elseif live then
                counts:SetText(L["刷新已排队，战斗结束后会继续。"])
            else
                Drill.SetRightAction(L["切回当前角色"], function()
                    H.SetCharKey(AC.charKey)
                    AC.RefreshUI()
                end)
            end

            for i, field in ipairs(fields) do headers[i]:SetText(L[field[3]]) end
            for i, def in ipairs(metrics) do
                local metric, row = report.metrics[def[1]], rows[i]
                row[1]:SetText(L[def[2]] .. "  #" .. metric.id)
                local known = metric.official ~= nil or metric.trackedKnown
                row[2]:SetText(known and tostring(metric.value) or "—")
                row[3]:SetText(metric.official ~= nil and tostring(metric.official) or "—")
                row[4]:SetText(metric.trackedKnown and tostring(metric.tracked) or "—")
                row[5]:SetText(known and L[sourceKeys[metric.source]] or "—")
                AC.Theme.ApplyFont(row[5], "Section", metric.source == "official" and "textTeal" or "textGold")
                row[6]:SetText(metric.official ~= nil and stamp(metric.updatedAt) or "—")
            end
            local verified = live and AC.state.playedAnchor and AC.state.playedAnchor.official
            clocks[1].head:SetText(verified and L["累计时长 · /played 校准"] or (live and L["累计时长 · 本地推算"] or L["累计时长 · 离线快照"]))
            local played = live and AC.GetLivePlayedSeconds() or summary.totalPlayedSec
            clocks[1].value:SetText(played and AC.FormatDuration(played) or "—")
            clocks[1].detail:SetText(L["上次校准  "] .. stamp(summary.playedVerifiedAt))
            local current = live and AC.state.lastMoney ~= nil and not AC.state.moneyReadFailed
            clocks[2].head:SetText(current and L["随身金币 · 客户端余额"] or L["随身金币 · 上次记录"])
            local moneyKnown = current or (summary.moneyVerifiedAt or 0) > 0 or (summary.lastMoney or 0) > 0
            clocks[2].value:SetText(moneyKnown and AC.FormatMoney(summary.lastMoney or 0) or "—")
            clocks[2].detail:SetText(L["上次读取  "] .. stamp(summary.moneyVerifiedAt))
            help:SetText(L["官方统计包含安装前的生涯记录。缺读时沿用上次有效值，无历史值才用本地记录。\n本地击杀主要来自经验消息，范围可能不同。横线表示暂无数据，0 表示读到了零。"])
            if live and AC.metrics.eventErrors > 0 then
                help:SetText(string.format(L["本次登录有 %d 次事件处理异常，最近一次为 %s。部分记录可能缺失，可查看客户端审计。"],
                    AC.metrics.eventErrors, AC.metrics.lastFailedEvent))
            end
            audit.label:SetText(L["审计当前客户端"])
        end
        return v
    end)
end
