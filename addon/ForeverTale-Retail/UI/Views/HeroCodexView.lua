-- ForeverTale: Chapter 1 — Hero Codex 3D Cover (行者小传 · 854x600)
-- Left: 360-degree rotatable 3D PlayerModel pedestal + 3 wearable Wax-Seal medallions.
-- Right: Auto-narrated daily travel chronicle, 4 clickable KPIs, weekly snapshot, top zones & timeline.

local _, AT = ...
local L = AT.L
local UI = AT.UI
local VV = AT.VisualViews

UI.RegisterChapter("overview", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)

    -- ========================================================================
    -- LEFT COLUMN: 3D Hero Pedestal + 3 Wearable Wax-Seal Medallions (278x600)
    -- ========================================================================
    local stage = Charts.CreateCard(p, 278, 600, Charts.COLORS.borderGold)
    stage:SetPoint("TOPLEFT", 0, 0)
    Charts.AddGoldCorners(stage, 12, 2)

    local halo = stage:CreateTexture(nil, "BACKGROUND")
    halo:SetSize(258, 258)
    halo:SetPoint("TOP", 0, -54)
    halo:SetTexture(AT.HALO_TEXTURE)
    halo:SetVertexColor(0.95, 0.78, 0.36, 0.30)
    p.halo = halo

    p.heroName = stage:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    p.heroName:SetPoint("TOP", 0, -12)
    p.heroName:SetWidth(258)
    p.heroName:SetJustifyH("CENTER")
    p.heroName:SetWordWrap(false)

    p.heroTitle = stage:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.heroTitle:SetPoint("TOP", p.heroName, "BOTTOM", 0, -4)
    p.heroTitle:SetWidth(258)
    p.heroTitle:SetJustifyH("CENTER")
    p.heroTitle:SetWordWrap(false)
    p.heroTitle:SetTextColor(0.96, 0.80, 0.42)

    p.heroSub = stage:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.heroSub:SetPoint("TOP", p.heroTitle, "BOTTOM", 0, -3)
    p.heroSub:SetWidth(258)
    p.heroSub:SetJustifyH("CENTER")
    p.heroSub:SetWordWrap(false)
    p.heroSub:SetTextColor(0.62, 0.56, 0.48)

    -- 360-degree rotatable 3D PlayerModel (active for online char)
    local model = VV.CreateRotatableModel(stage, 256, 316, "PlayerModel")
    model:SetPoint("TOP", 0, -68)
    p.model = model

    local rotHint = stage:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rotHint:SetPoint("TOP", model, "BOTTOM", 0, -2)
    rotHint:SetText("左键拖拽旋转 · 滚轮缩放 · 右键重置")
    rotHint:SetTextColor(0.52, 0.48, 0.40)
    p.rotHint = rotHint

    -- Offline Alt Wax-Seal Crest Fallback (when inspecting an alt char)
    local offlineBox = CreateFrame("Frame", nil, stage)
    offlineBox:SetSize(256, 316)
    offlineBox:SetPoint("TOP", 0, -68)
    offlineBox:Hide()
    p.offlineBox = offlineBox

    local offRing = offlineBox:CreateTexture(nil, "ARTWORK")
    offRing:SetSize(136, 136)
    offRing:SetPoint("CENTER", 0, 26)
    offRing:SetTexture(AT.WAX_TEXTURE)
    offRing:SetVertexColor(0.95, 0.78, 0.36, 0.90)
    offlineBox.ring = offRing

    offlineBox.clsTxt = offlineBox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    offlineBox.clsTxt:SetPoint("CENTER", offRing, "CENTER", 0, 0)
    offlineBox.clsTxt:SetTextColor(1.0, 0.92, 0.68)

    offlineBox.hint = offlineBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    offlineBox.hint:SetPoint("TOP", offRing, "BOTTOM", 0, -16)
    offlineBox.hint:SetWidth(220)
    offlineBox.hint:SetJustifyH("CENTER")
    offlineBox.hint:SetWordWrap(true)
    offlineBox.hint:SetText("离线战团角色档案\n登录该角色即可查看实时 3D 形象")
    offlineBox.hint:SetTextColor(0.64, 0.58, 0.48)

    -- 3 Wearable Wax-Seal Medallion Slots
    local sealHdr = stage:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sealHdr:SetPoint("TOPLEFT", 12, -412)
    sealHdr:SetText("★ 封面佩戴火漆印章（点击更换）")
    sealHdr:SetTextColor(0.94, 0.80, 0.48)

    p.sealSlots = {}
    for i = 1, 3 do
        local slot = CreateFrame("Button", nil, stage, BackdropTemplateMixin and "BackdropTemplate" or nil)
        slot:SetSize(80, 94)
        slot:SetPoint("TOPLEFT", 12 + (i - 1) * 87, -432)
        Charts.ApplyBox(slot, { 0.08, 0.07, 0.058, 0.94 }, Charts.COLORS.borderSubtle, 1)

        local ring = slot:CreateTexture(nil, "OVERLAY")
        ring:SetSize(52, 52)
        ring:SetPoint("TOP", 0, -7)
        ring:SetTexture(AT.WAX_TEXTURE)
        slot.ring = ring

        local ico = slot:CreateTexture(nil, "ARTWORK")
        ico:SetSize(32, 32)
        ico:SetPoint("CENTER", ring, "CENTER", 0, 0)
        if ico.SetTexCoord then ico:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        slot.ico = ico

        slot.name = slot:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        slot.name:SetPoint("BOTTOM", 0, 18)
        slot.name:SetWidth(74)
        slot.name:SetJustifyH("CENTER")
        slot.name:SetWordWrap(false)

        slot.tier = slot:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        slot.tier:SetPoint("BOTTOM", 0, 5)
        slot.tier:SetWidth(74)
        slot.tier:SetJustifyH("CENTER")
        slot.tier:SetWordWrap(false)

        slot:SetScript("OnClick", function()
            UI.SelectTab("life", "stamps")
        end)
        slot:SetScript("OnEnter", function(s)
            s:SetBackdropBorderColor(0.98, 0.82, 0.36, 1)
            local ev = s._seal
            if ev then
                UI.ShowSimpleTooltip(s, string.format("%s · %s（%s）", ev.name, ev.currentTitle, ev.tierName), {
                    { ev.desc or "", 0.86, 0.82, 0.74 },
                    { string.format("当前实绩：%s %s", AT.FormatNumber(ev.value), ev.unit), 0.48, 0.90, 0.86 },
                    { "点击前往「五阶火漆印章簿」更换封面印章", 0.96, 0.82, 0.46 },
                }, "ANCHOR_RIGHT")
            else
                UI.ShowSimpleTooltip(s, "空余封面印章位", {
                    { "点击前往「五阶火漆印章簿」挑选最多 3 枚印章佩戴", 0.76, 0.72, 0.64 },
                }, "ANCHOR_RIGHT")
            end
        end)
        slot:SetScript("OnLeave", function(s)
            if GameTooltip then GameTooltip:Hide() end
            local col = s._borderCol or Charts.COLORS.borderSubtle
            s:SetBackdropBorderColor(col[1], col[2], col[3], 0.86)
        end)
        p.sealSlots[i] = slot
    end

    -- Pedestal Bottom Actions
    local btnStudio = Charts.CreatePillButton(stage, "★ 3D 幻化试衣间", 124, 28, function()
        UI.SelectTab("wonders", "studio")
    end, true)
    btnStudio:SetPoint("BOTTOMLEFT", 12, 16)

    local btnCard = Charts.CreatePillButton(stage, "生成手账卡片", 122, 28, function()
        if AT.Poster and AT.Poster.Toggle then AT.Poster.Toggle("season") end
    end)
    btnCard:SetPoint("BOTTOMRIGHT", -12, 16)

    -- ========================================================================
    -- RIGHT COLUMN: Auto-Narrated Story, 4 KPIs, Weekly & Timeline (564x600)
    -- ========================================================================
    local RX = 290

    -- 1. Daily Auto-Narrated Chronicle Scroll (564x96)
    local storyCard = Charts.CreateCard(p, 564, 96, Charts.COLORS.borderGold)
    storyCard:SetPoint("TOPLEFT", RX, 0)
    storyCard:SetBackdropColor(0.11, 0.09, 0.065, 0.96)
    UI.AddCardHeader(storyCard, "★ 今日旅途手记")

    p.rankBadge = storyCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.rankBadge:SetPoint("TOPRIGHT", -12, -10)
    p.rankBadge:SetTextColor(0.48, 0.90, 0.86)

    p.storyText = storyCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    p.storyText:SetPoint("TOPLEFT", 12, -30)
    p.storyText:SetWidth(540)
    p.storyText:SetJustifyH("LEFT")
    p.storyText:SetWordWrap(true)
    p.storyText:SetTextColor(0.92, 0.88, 0.78)

    -- 2. 4 Clickable KPI Cards (4 x 135, gap 8 => 564)
    p.kpis = {}
    local kpiTargets = {
        function() UI.SelectTab("season", "mplus") end,
        function() UI.SelectTab("vault", "vault_main") end,
        function() UI.SelectTab("wonders", "hub") end,
        function() UI.OpenDrilldown("gold_ledger") end,
    }
    for i = 1, 4 do
        local kc = Charts.CreateCard(p, 135, 84, Charts.COLORS.borderSubtle)
        kc:SetPoint("TOPLEFT", RX + (i - 1) * 143, -104)
        kc.title = kc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        kc.title:SetPoint("TOPLEFT", 10, -8)
        kc.title:SetWidth(115)
        kc.title:SetJustifyH("LEFT")
        kc.title:SetWordWrap(false)
        kc.title:SetTextColor(0.68, 0.62, 0.52)

        kc.val = kc:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        kc.val:SetPoint("TOPLEFT", 10, -28)
        kc.val:SetWidth(115)
        kc.val:SetJustifyH("LEFT")
        kc.val:SetWordWrap(false)

        kc.sub = kc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        kc.sub:SetPoint("BOTTOMLEFT", 10, 8)
        kc.sub:SetWidth(115)
        kc.sub:SetJustifyH("LEFT")
        kc.sub:SetWordWrap(false)
        kc.sub:SetTextColor(0.60, 0.55, 0.46)

        UI.MakeClickable(kc, kpiTargets[i])
        p.kpis[i] = kc
    end

    -- 3. Middle Row: Weekly Snapshot (278x194) + Top Wilderness Footprints (278x194)
    local wkCard = Charts.CreateCard(p, 278, 194, Charts.COLORS.borderSubtle)
    wkCard:SetPoint("TOPLEFT", RX, -196)
    UI.AddCardHeader(wkCard, "本周赛季速览", "周四刷新")
    p.wkRows = {}
    for i = 1, 5 do
        local row = CreateFrame("Button", nil, wkCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(258, 28)
        row:SetPoint("TOPLEFT", 10, -32 - (i - 1) * 31)
        Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.92 }, Charts.COLORS.borderSubtle, 1)
        row.k = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.k:SetPoint("LEFT", 8, 0)
        row.k:SetTextColor(0.76, 0.70, 0.60)
        row.v = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.v:SetPoint("RIGHT", -8, 0)
        p.wkRows[i] = row
    end

    local znCard = Charts.CreateCard(p, 278, 194, Charts.COLORS.borderSubtle)
    znCard:SetPoint("TOPLEFT", RX + 286, -196)
    UI.AddCardHeader(znCard, "常驻野外足迹", "点击看地图 >")
    p.znBars = {}
    for i = 1, 4 do
        local r = Charts.CreateHorizontalBarRow(znCard, 258, false)
        r:SetPoint("TOPLEFT", 10, -34 - (i - 1) * 36)
        r:SetScript("OnClick", function() UI.SelectTab("explore", "atlas") end)
        p.znBars[i] = r
    end
    p.znEmpty = znCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.znEmpty:SetPoint("CENTER", 0, -10)
    p.znEmpty:SetWidth(240)
    p.znEmpty:SetText("前往非主城野外地图将自动记录足迹")
    p.znEmpty:SetTextColor(0.56, 0.50, 0.42)

    -- 4. Bottom Row: Highlights & Notes Timeline (564x202)
    local tlCard = Charts.CreateCard(p, 564, 202, Charts.COLORS.borderSubtle)
    tlCard:SetPoint("TOPLEFT", RX, -398)
    UI.AddCardHeader(tlCard, "旅途高光与随笔时间轴")

    local addNoteBtn = Charts.CreatePillButton(tlCard, "+ 记随笔", 70, 20, UI.ShowNotePopup, true)
    addNoteBtn:SetPoint("TOPRIGHT", -94, -6)

    local allChronBtn = Charts.CreatePillButton(tlCard, "全部档案 >", 78, 20, function()
        UI.OpenDrilldown("life_timeline")
    end)
    allChronBtn:SetPoint("TOPRIGHT", -10, -6)

    p.tlRows = {}
    for i = 1, 6 do
        local row = CreateFrame("Frame", nil, tlCard)
        row:SetSize(544, 25)
        row:SetPoint("TOPLEFT", 10, -34 - (i - 1) * 27)
        row.dt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.dt:SetPoint("LEFT", 0, 0)
        row.dt:SetWidth(74)
        row.dt:SetJustifyH("LEFT")
        row.dt:SetTextColor(0.56, 0.50, 0.42)

        row.txt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.txt:SetPoint("LEFT", 78, 0)
        row.txt:SetWidth(466)
        row.txt:SetJustifyH("LEFT")
        row.txt:SetWordWrap(false)
        row.txt:SetTextColor(0.90, 0.86, 0.78)
        p.tlRows[i] = row
    end
    p.tlEmpty = tlCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.tlEmpty:SetPoint("CENTER", 0, -10)
    p.tlEmpty:SetText("大秘境新高、宝库领奖、怨念圆梦、火漆晋阶与随笔都将自动铭刻于此")
    p.tlEmpty:SetTextColor(0.56, 0.50, 0.42)

    local lastModelChar = nil

    function p:Refresh(c)
        c = c or AT.GetCharacter()
        if not c then return end
        local cc = AT.GetClassColor(c.meta.classFile)
        local arch = AT.Life and AT.Life.GetArchetype and AT.Life.GetArchetype(c) or { title = "艾泽拉斯旅人" }
        local played = AT.Life and AT.Life.GetLivePlayedSeconds and AT.Life.GetLivePlayedSeconds(c) or (c.meta.playedTotal or 0)
        local stamps = AT.Stamps and AT.Stamps.GetSummary and AT.Stamps.GetSummary(c) or { earnedStars = 0, maxStars = 150, rankTitle = "艾泽初行者", equipped = {} }
        local gr = AT.Grudge and AT.Grudge.GetSummary and AT.Grudge.GetSummary() or {}
        local cf = AT.Vault and AT.Vault.GetCashflowStats and AT.Vault.GetCashflowStats(c) or {}
        local wb = AT.Warband and AT.Warband.GetSuperlatives and AT.Warband.GetSuperlatives() or { charCount = 1, totalGold = 0 }

        -- Left 3D Pedestal
        p.halo:SetVertexColor(cc[1], cc[2], cc[3], 0.28)
        p.heroName:SetText(c.meta.name or "")
        p.heroName:SetTextColor(cc[1], cc[2], cc[3])
        p.heroTitle:SetText("★ " .. (arch.title or "艾泽拉斯旅人"))
        p.heroSub:SetText(string.format("Lv.%d %s · 装等 %d · %s", c.meta.level or 1, c.meta.className or "", c.meta.ilvl or 0, c.meta.realm or ""))

        local isSelf = (c.charKey == AT.charKey)
        if isSelf then
            p.offlineBox:Hide()
            p.model:Show()
            p.rotHint:Show()
            if lastModelChar ~= c.charKey then
                lastModelChar = c.charKey
                if type(p.model.SetUnit) == "function" then
                    pcall(p.model.SetUnit, p.model, "player")
                end
                p.model:ResetCamera(0.24, 1.0)
            end
        else
            p.model:Hide()
            p.rotHint:Hide()
            p.offlineBox:Show()
            p.offlineBox.ring:SetVertexColor(cc[1], cc[2], cc[3], 0.88)
            p.offlineBox.clsTxt:SetText(c.meta.className or "旅人")
            p.offlineBox.clsTxt:SetTextColor(cc[1], cc[2], cc[3])
        end

        -- 3 Wearable Wax-Seal Medallions
        for i = 1, 3 do
            local slot = p.sealSlots[i]
            local ev = stamps.equipped and stamps.equipped[i]
            slot._seal = ev
            if ev then
                local sc = ev.color or Charts.COLORS.textGold
                slot._borderCol = sc
                slot:SetBackdropBorderColor(sc[1], sc[2], sc[3], 0.90)
                slot.ring:SetVertexColor(sc[1], sc[2], sc[3], 0.96)
                slot.ico:SetTexture(ev.icon or 134400)
                slot.ico:SetAlpha(1.0)
                slot.name:SetText(AT.TruncateUTF8(ev.name, 5))
                slot.name:SetTextColor(0.96, 0.92, 0.82)
                slot.tier:SetText(ev.tierName)
                slot.tier:SetTextColor(sc[1], sc[2], sc[3])
            else
                slot._borderCol = Charts.COLORS.borderSubtle
                slot:SetBackdropBorderColor(0.34, 0.28, 0.20, 0.72)
                slot.ring:SetVertexColor(0.42, 0.38, 0.32, 0.45)
                slot.ico:SetTexture(134400)
                slot.ico:SetAlpha(0.25)
                slot.name:SetText("待佩戴")
                slot.name:SetTextColor(0.52, 0.48, 0.40)
                slot.tier:SetText("点击选择")
                slot.tier:SetTextColor(0.46, 0.42, 0.36)
            end
        end

        -- Auto-Narrated Story
        p.rankBadge:SetText(string.format("%s · 火漆 %d/%d · 历险 %s",
            stamps.rankTitle, stamps.earnedStars or 0, stamps.maxStars or 150, AT.FormatDuration(played)))
        p.storyText:SetText(AT.Stamps and AT.Stamps.BuildDailyStory and AT.Stamps.BuildDailyStory(c) or "")

        -- 4 Clickable KPIs
        local score = (c.season and c.season.score) or 0
        local highest = (c.season and c.season.highestKey) or 0
        p.kpis[1].title:SetText("大秘境评分 >")
        p.kpis[1].val:SetText(AT.FormatNumber(score))
        p.kpis[1].val:SetTextColor(0.98, 0.82, 0.38)
        p.kpis[1].sub:SetText(highest > 0 and string.format("最高 +%d · 限时 %d次", highest, c.season.runsTimed or 0) or "装等 " .. tostring(c.meta.ilvl or 0))

        local vCnt = (c.vault and c.vault.unlockedCount) or 0
        local pPts = (c.vault and c.vault.perks and c.vault.perks.points) or 0
        p.kpis[2].title:SetText("宏伟宝库 & 商栈 >")
        p.kpis[2].val:SetText(string.format("%d / 9 格", vCnt))
        p.kpis[2].val:SetTextColor(0.45, 0.90, 0.61)
        p.kpis[2].sub:SetText(string.format("商栈 %d / %d", pPts, (c.vault and c.vault.perks and c.vault.perks.maxPoints) or 1000))

        local mounts = (c.collections and c.collections.mounts) or 0
        local tmog = (c.collections and c.collections.transmog) or 0
        p.kpis[3].title:SetText("藏品与怨念 >")
        p.kpis[3].val:SetText(string.format("%s 坐骑", AT.FormatNumber(mounts)))
        p.kpis[3].val:SetTextColor(0.78, 0.56, 0.98)
        p.kpis[3].sub:SetText(string.format("幻化 %s · 怨念 %d次", AT.FormatNumber(tmog), gr.totalRuns or 0))

        p.kpis[4].title:SetText("金库与战团财富 >")
        p.kpis[4].val:SetText(AT.FormatGoldCompact((c.gold and c.gold.current) or 0))
        p.kpis[4].val:SetTextColor(0.98, 0.80, 0.34)
        p.kpis[4].sub:SetText(string.format("战团合库 %s", AT.FormatGoldCompact(wb.totalGold or 0)))

        -- Weekly Snapshot
        local alliesCnt = AT.Companions and AT.Companions.GetCount and AT.Companions.GetCount() or 0
        local wkItems = {
            { "本周大秘境次数", string.format("%d 次", (c.season and c.season.runsThisWeek) or 0), Charts.COLORS.textTeal, function() UI.SelectTab("season", "mplus") end },
            { "宏伟宝库解锁", string.format("%d / 9 格", vCnt), Charts.COLORS.textGreen, function() UI.SelectTab("vault", "vault_main") end },
            { "怨念账本统计", string.format("累计 %d 次 · 圆梦 %d", gr.totalRuns or 0, gr.wonCount or 0), Charts.COLORS.textPurple, function() UI.SelectTab("wonders", "hub") end },
            { "同行战友与战团", string.format("%d 位战友 · %d 角色", alliesCnt, wb.charCount or 1), Charts.COLORS.textGold, function() UI.SelectTab("season", "allies") end },
            { "建档净收支", AT.FormatSignedGoldCompact(cf.net or 0), (cf.net or 0) >= 0 and Charts.COLORS.textGreen or Charts.COLORS.textRed, function() UI.OpenDrilldown("gold_ledger") end },
        }
        for i, wi in ipairs(wkItems) do
            local r = p.wkRows[i]
            r.k:SetText(wi[1])
            r.v:SetText(wi[2])
            r.v:SetTextColor(wi[3][1], wi[3][2], wi[3][3])
            r:SetScript("OnClick", wi[4])
        end

        -- Top Wilderness Zones
        local zlist = AT.Life and AT.Life.GetTopZones and AT.Life.GetTopZones(c, 4) or {}
        p.znEmpty:SetShown(#zlist == 0)
        local maxZ = (#zlist > 0 and math.max(1, zlist[1].seconds or 1)) or 1
        for i = 1, 4 do
            local bar = p.znBars[i]
            local z = zlist[i]
            if z then
                bar:Show()
                bar:SetRow(z.name, AT.FormatDuration(z.seconds or 0), (z.seconds or 0) / maxZ, i == 1 and "gold" or "teal")
            else
                bar:Hide()
            end
        end

        -- Timeline
        local tl = (c.life and c.life.timeline) or {}
        p.tlEmpty:SetShown(#tl == 0)
        for i = 1, 6 do
            local row = p.tlRows[i]
            local it = tl[i]
            if it then
                row:Show()
                row.dt:SetText(it.date or "")
                local txt = (it.title or "") .. ((it.detail and it.detail ~= "") and (" — " .. it.detail) or "")
                row.txt:SetText(AT.TruncateUTF8(txt, 58))
            else
                row:Hide()
            end
        end
    end

    return p
end)
