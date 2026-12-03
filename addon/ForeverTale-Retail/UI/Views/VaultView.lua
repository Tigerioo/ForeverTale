-- ForeverTale: Chapter 3 — Great Vault Matrix & Gold Cashflow (低保与金簿 · 854x600)
-- Spacious 3x3 Great Vault matrix, interactive cashflow attribution bars, objective claim log with item icons.

local _, AT = ...
local L = AT.L
local UI = AT.UI

UI.RegisterChapter("vault", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)

    p.topStrip = UI.CreateTopStrip(p)

    -- 4 Clickable KPI Cards (4 x 207 + 3 x 8 = 852)
    p.kpis = {}
    local kpiClicks = {
        nil,
        nil,
        function() UI.OpenDrilldown("gold_ledger") end,
        function() UI.OpenDrilldown("gold_ledger", { mode = "wealth" }) end,
    }
    for i = 1, 4 do
        local kc = Charts.CreateCard(p, 207, 78, Charts.COLORS.borderSubtle)
        kc:SetPoint("TOPLEFT", (i - 1) * 215, -40)
        kc.title = kc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        kc.title:SetPoint("TOPLEFT", 12, -8)
        kc.title:SetTextColor(0.68, 0.62, 0.52)

        kc.val = kc:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        kc.val:SetPoint("TOPLEFT", 12, -26)

        kc.sub = kc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        kc.sub:SetPoint("BOTTOMLEFT", 12, 8)
        kc.sub:SetWidth(184)
        kc.sub:SetJustifyH("LEFT")
        kc.sub:SetWordWrap(false)
        kc.sub:SetTextColor(0.58, 0.52, 0.44)
        if kpiClicks[i] then UI.MakeClickable(kc, kpiClicks[i]) end
        p.kpis[i] = kc
    end

    -- Left Top: Weekly Great Vault 3x3 Matrix (496 x 226)
    local vCard = Charts.CreateCard(p, 496, 226, Charts.COLORS.borderGold)
    vCard:SetPoint("TOPLEFT", 0, -126)
    UI.AddCardHeader(vCard, "本周宏伟宝库 9 格状态", "周四开奖")

    local tracks = {
        { key = "raid",  label = "团队副本" },
        { key = "mplus", label = "大秘境" },
        { key = "world", label = "地下堡与世界" },
    }
    p.vaultCells = {}
    for rIdx, tr in ipairs(tracks) do
        local lbl = vCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lbl:SetPoint("TOPLEFT", 12, -52 - (rIdx - 1) * 60)
        lbl:SetWidth(88)
        lbl:SetJustifyH("LEFT")
        lbl:SetText(tr.label)
        lbl:SetTextColor(0.90, 0.84, 0.72)

        p.vaultCells[tr.key] = {}
        for cIdx = 1, 3 do
            local cell = CreateFrame("Frame", nil, vCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
            cell:SetSize(120, 50)
            cell:SetPoint("TOPLEFT", 104 + (cIdx - 1) * 128, -36 - (rIdx - 1) * 60)
            Charts.ApplyBox(cell, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

            cell.top = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            cell.top:SetPoint("TOP", 0, -8)

            cell.bot = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            cell.bot:SetPoint("BOTTOM", 0, 8)
            cell.bot:SetTextColor(0.62, 0.56, 0.48)
            p.vaultCells[tr.key][cIdx] = cell
        end
    end

    -- Left Bottom: Seasonal Cashflow Attribution Bars (496 x 240)
    local cfCard = Charts.CreateCard(p, 496, 240, Charts.COLORS.borderSubtle)
    cfCard:SetPoint("TOPLEFT", 0, -360)
    UI.AddCardHeader(cfCard, "赛季现金流归因", "点击查看逐笔流水 >")

    p.cfBars = {}
    for i = 1, 5 do
        local bar = Charts.CreateHorizontalBarRow(cfCard, 476, false)
        bar:SetPoint("TOPLEFT", 10, -34 - (i - 1) * 39)
        bar:SetScript("OnClick", function() UI.OpenDrilldown("gold_ledger") end)
        p.cfBars[i] = bar
    end

    -- Right Column: Objective Vault Claim Log + Quick Wealth Links (348 x 474)
    local logCard = Charts.CreateCard(p, 348, 474, Charts.COLORS.borderSubtle)
    logCard:SetPoint("TOPLEFT", 506, -126)
    UI.AddCardHeader(logCard, "低保领取实录")

    p.claimSummary = logCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.claimSummary:SetPoint("TOPLEFT", 12, -32)
    p.claimSummary:SetWidth(324)
    p.claimSummary:SetJustifyH("LEFT")
    p.claimSummary:SetWordWrap(false)
    p.claimSummary:SetTextColor(0.48, 0.90, 0.86)

    p.claimRows = {}
    for i = 1, 6 do
        local row = CreateFrame("Button", nil, logCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(326, 54)
        row:SetPoint("TOPLEFT", 11, -56 - (i - 1) * 60)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        row.ico = Charts.CreateIconSlot(row, 36)
        row.ico:SetPoint("LEFT", 8, 0)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.name:SetPoint("TOPLEFT", 52, -8)
        row.name:SetWidth(262)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.sub:SetPoint("BOTTOMLEFT", 52, 8)
        row.sub:SetWidth(262)
        row.sub:SetJustifyH("LEFT")
        row.sub:SetWordWrap(false)
        row.sub:SetTextColor(0.62, 0.56, 0.48)

        row:SetScript("OnEnter", function(s)
            if not s._claim then return end
            s:SetBackdropBorderColor(0.96, 0.80, 0.36, 1)
            if s._claim.rewardType == "item" and s._claim.itemLink and s._claim.itemLink:find("item:", 1, true) then
                UI.ShowItemTooltip(s, s._claim.itemLink, s._itemID, {
                    { "点击添加本周低保随笔备注", 0.48, 0.90, 0.86 },
                }, "ANCHOR_LEFT")
            end
        end)
        row:SetScript("OnLeave", function(s)
            if GameTooltip then GameTooltip:Hide() end
            s:SetBackdropBorderColor(0.34, 0.28, 0.20, 0.78)
        end)
        row:SetScript("OnClick", function(s)
            if s._claimIdx then
                UI.ShowTextInputPopup("编辑低保领取备注", s._claim.selfNote or "", function(txt)
                    AT.Vault.SetClaimNote(AT.GetCharacter(), s._claimIdx, txt)
                end)
            end
        end)
        p.claimRows[i] = row
    end

    p.claimEmpty = logCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.claimEmpty:SetPoint("CENTER", 0, -10)
    p.claimEmpty:SetWidth(290)
    p.claimEmpty:SetText("周四在宏伟宝库领取奖励时，自动记录实领装备图标、装等提升与奖币记录。")
    p.claimEmpty:SetTextColor(0.56, 0.50, 0.42)

    local btnLedger = Charts.CreatePillButton(logCard, "金币收支流水 >", 156, 28, function()
        UI.OpenDrilldown("gold_ledger")
    end, true)
    btnLedger:SetPoint("BOTTOMLEFT", 11, 14)

    local btnWealth = Charts.CreatePillButton(logCard, "生涯财富总账 >", 158, 28, function()
        UI.OpenDrilldown("gold_ledger", { mode = "wealth" })
    end)
    btnWealth:SetPoint("BOTTOMRIGHT", -11, 14)

    function p:Refresh(c)
        c = c or AT.GetCharacter()
        if not c then return end
        local v = c.vault or {}
        local g = c.gold or {}
        local wb = AT.Warband and AT.Warband.GetSuperlatives and AT.Warband.GetSuperlatives() or { totalGold = 0 }
        local cs = AT.Vault and AT.Vault.GetVaultStats and AT.Vault.GetVaultStats(c) or {}
        local cf = AT.Vault and AT.Vault.GetCashflowStats and AT.Vault.GetCashflowStats(c) or {}
        local rCnt, mCnt, wCnt = 0, 0, 0
        if AT.Vault and AT.Vault.GetTrackCounts then rCnt, mCnt, wCnt = AT.Vault.GetTrackCounts(c) end

        p.topStrip:SetTexts(
            "◆ 低保与金簿 · 宏伟宝库与现金流",
            string.format("本周解锁 %d / 9 格", v.unlockedCount or 0),
            string.format("随身 %s · 战团 %s", AT.FormatGoldCompact(g.current or 0), AT.FormatGoldCompact(wb.totalGold or 0))
        )

        p.kpis[1].title:SetText("本周宝库解锁")
        p.kpis[1].val:SetText(string.format("%d / 9 格", v.unlockedCount or 0))
        p.kpis[1].val:SetTextColor(0.45, 0.90, 0.61)
        p.kpis[1].sub:SetText(string.format("团本 %d · 大秘 %d · 地下堡 %d", rCnt, mCnt, wCnt))

        p.kpis[2].title:SetText("低保装备采纳率")
        p.kpis[2].val:SetText((cs.totalWeeks or 0) > 0 and string.format("%d%%", math.floor((cs.pickRate or 0) + 0.5)) or "--")
        p.kpis[2].val:SetTextColor(0.78, 0.56, 0.98)
        p.kpis[2].sub:SetText((cs.totalWeeks or 0) > 0 and string.format("装备 %d 周 · 奖币 %d 周", cs.itemWeeks or 0, cs.tokenWeeks or 0) or "等待周四开奖留档")

        p.kpis[3].title:SetText("建档净收支 >")
        p.kpis[3].val:SetText(AT.FormatSignedGoldCompact(cf.net or 0))
        p.kpis[3].val:SetTextColor((cf.net or 0) >= 0 and 0.45 or 0.92, (cf.net or 0) >= 0 and 0.90 or 0.46, (cf.net or 0) >= 0 and 0.61 or 0.46)
        p.kpis[3].sub:SetText(string.format("本周 %s · 点击看明细", AT.FormatSignedGoldCompact(g.weekDelta or 0)))

        local ltStats = AT.Life and AT.Life.GetLifetimeChronicleStats and AT.Life.GetLifetimeChronicleStats() or nil
        local peakDisp = (ltStats and ltStats.peakGold and ltStats.peakGold.display)
            or (ltStats and ltStats.lootedGold and ltStats.lootedGold.display)
            or AT.FormatGoldCompact(wb.totalGold or 0)
        p.kpis[4].title:SetText("生涯财富总账 >")
        p.kpis[4].val:SetText(peakDisp)
        p.kpis[4].val:SetTextColor(0.98, 0.80, 0.34)
        p.kpis[4].sub:SetText("建号以来任务/交易/拍卖总览")

        -- 3x3 Great Vault Matrix
        local slots = v.slots or {}
        for _, tr in ipairs(tracks) do
            local arr = slots[tr.key] or {}
            for i = 1, 3 do
                local cell = p.vaultCells[tr.key][i]
                local sl = arr[i]
                if sl and sl.unlocked then
                    cell:SetBackdropColor(0.11, 0.22, 0.16, 0.95)
                    cell:SetBackdropBorderColor(0.42, 0.88, 0.60, 0.95)
                    cell.top:SetText(UI.CHECK_ICON .. (sl.ilvl and sl.ilvl > 0 and (" " .. tostring(sl.ilvl) .. " 装等") or " 已解锁"))
                    cell.top:SetTextColor(0.55, 0.96, 0.72)
                    cell.bot:SetText(string.format("%d / %d", sl.progress or sl.threshold or 1, sl.threshold or 1))
                else
                    cell:SetBackdropColor(0.08, 0.07, 0.06, 0.92)
                    cell:SetBackdropBorderColor(0.32, 0.26, 0.20, 0.78)
                    cell.top:SetText("未解锁")
                    cell.top:SetTextColor(0.60, 0.55, 0.46)
                    local prog = sl and sl.progress or 0
                    local thr = sl and sl.threshold or (i == 1 and 2 or (i == 2 and 4 or 8))
                    cell.bot:SetText(string.format("%d / %d", prog, thr))
                end
            end
        end

        -- Cashflow Attribution Bars
        local inc = g.income or {}
        local exp = g.expense or {}
        local rows = {
            { "▲ 拍卖行与邮件收入", inc.auction or 0, "green", true },
            { "▲ 制造订单佣金收入", inc.craftingOrders or 0, "teal", true },
            { "▲ 任务与世界活动收入", inc.questWorld or 0, "blue", true },
            { "▼ 制造代工与拍卖支出", exp.craftBuy or 0, "purple", false },
            { "▼ 修装、合剂与副本消耗", exp.repairConsumables or 0, "red", false },
        }
        local maxVal = 1
        for _, r in ipairs(rows) do if r[2] > maxVal then maxVal = r[2] end end
        for i, r in ipairs(rows) do
            local valStr = (r[4] and "+" or "-") .. AT.FormatGoldCompact(r[2])
            p.cfBars[i]:SetRow(r[1], valStr, r[2] / maxVal, r[3])
        end

        -- Claim Log
        local claims = v.claims or {}
        p.claimSummary:SetText(string.format("实录统计：选装备 %d 周 · 领奖币 %d 周 · 均增 +%.1f 装等",
            cs.itemWeeks or 0, cs.tokenWeeks or 0, cs.avgIlvlDelta or 0))
        p.claimEmpty:SetShown(#claims == 0)
        for i = 1, 6 do
            local row = p.claimRows[i]
            local cl = claims[i]
            if cl then
                row:Show()
                row._claim = cl
                row._claimIdx = i
                local itemID = tonumber((cl.itemLink or ""):match("item:(%d+)")) or 0
                row._itemID = itemID
                local icon = cl.rewardType == "item" and 134400 or 133784
                if itemID > 0 and C_Item and type(C_Item.GetItemInfoInstant) == "function" then
                    local _, _, _, _, instIcon = AT.SafeCall(C_Item.GetItemInfoInstant, itemID)
                    if instIcon and instIcon ~= 0 then icon = instIcon end
                end
                row.ico:SetIcon(icon, cl.rewardType == "item" and 4 or 3)
                local dispName = (cl.itemLink or ""):match("%[(.-)%]") or cl.itemLink or "功绩奖币"
                row.name:SetText(string.format("%s · %s", cl.weekKey or "", AT.TruncateUTF8(dispName, 18)))
                row.name:SetTextColor(cl.rewardType == "item" and 0.86 or 0.96, cl.rewardType == "item" and 0.62 or 0.82, cl.rewardType == "item" and 1.0 or 0.44)
                local note = (cl.selfNote and cl.selfNote ~= "") and (" · " .. cl.selfNote) or ""
                row.sub:SetText(cl.rewardType == "item"
                    and string.format("装等 %d → %d (+%d)%s", cl.ilvlBefore or 0, cl.ilvlAfter or 0, cl.ilvlDelta or 0, note)
                    or ("领取功绩奖币" .. note))
            else
                row:Hide()
            end
        end
    end

    return p
end)
