-- ForeverTale: Chapter 5 — 30-Line 5-Tier Wax-Seal Book & Azeroth Life Chronicle (854x600)
-- Accordion sub-views: "stamps" (五阶火漆印章簿) | "renown_life" (名望与作息)

local _, AT = ...
local L = AT.L
local UI = AT.UI
local VV = AT.VisualViews

UI.RegisterChapter("life", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)
    p.subMode = "stamps"
    p.catFilter = "all"
    p.stampPage = 1
    p.selectedStampID = "mplus_score"

    local stampsHost = CreateFrame("Frame", nil, p); stampsHost:SetAllPoints(p)
    local lifeHost   = CreateFrame("Frame", nil, p); lifeHost:SetAllPoints(p); lifeHost:Hide()

    -- ========================================================================
    -- SUB-VIEW 1: 五阶火漆印章簿 (stamps — 30 lines x 5 tiers = 150 stars)
    -- ========================================================================
    local topBanner = Charts.CreateCard(stampsHost, 854, 66, Charts.COLORS.borderGold)
    topBanner:SetPoint("TOPLEFT", 0, 0)
    topBanner:SetBackdropColor(0.11, 0.09, 0.065, 0.96)

    p.rankTitle = topBanner:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    p.rankTitle:SetPoint("TOPLEFT", 14, -9)
    p.rankTitle:SetTextColor(0.98, 0.84, 0.44)

    p.rankStats = topBanner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.rankStats:SetPoint("TOPRIGHT", -14, -11)
    p.rankStats:SetTextColor(0.48, 0.90, 0.86)

    p.catBtns = {}
    local cx = 12
    for _, cat in ipairs(AT.Stamps.CATEGORIES) do
        local w = cat.key == "all" and 78 or 68
        local b = Charts.CreatePillButton(topBanner, cat.label, w, 22, function()
            p.catFilter = cat.key
            p.stampPage = 1
            p:Refresh(AT.GetCharacter())
        end)
        b:SetPoint("BOTTOMLEFT", cx, 8)
        p.catBtns[cat.key] = b
        cx = cx + w + 5
    end

    p.stPrev = Charts.CreatePillButton(topBanner, "<", 24, 22, function()
        if p.stampPage > 1 then p.stampPage = p.stampPage - 1; p:Refresh(AT.GetCharacter()) end
    end)
    p.stPrev:SetPoint("BOTTOMRIGHT", -72, 8)

    p.stPageTxt = topBanner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.stPageTxt:SetPoint("LEFT", p.stPrev, "RIGHT", 3, 0)
    p.stPageTxt:SetWidth(34)
    p.stPageTxt:SetJustifyH("CENTER")

    p.stNext = Charts.CreatePillButton(topBanner, ">", 24, 22, function()
        p.stampPage = p.stampPage + 1; p:Refresh(AT.GetCharacter())
    end)
    p.stNext:SetPoint("BOTTOMRIGHT", -12, 8)

    -- Left Grid: 4 cols x 3 rows = 12 Wax-Seal Tiles (544 x 526)
    local gridCard = Charts.CreateCard(stampsHost, 544, 526, Charts.COLORS.borderSubtle)
    gridCard:SetPoint("TOPLEFT", 0, -74)

    p.sealTiles = {}
    for i = 1, 12 do
        local col = (i - 1) % 4
        local rowIdx = math.floor((i - 1) / 4)
        local tile = CreateFrame("Button", nil, gridCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        tile:SetSize(124, 158)
        tile:SetPoint("TOPLEFT", 12 + col * 132, -14 - rowIdx * 168)
        Charts.ApplyBox(tile, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)
        tile:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        local ring = tile:CreateTexture(nil, "OVERLAY")
        ring:SetSize(64, 64)
        ring:SetPoint("TOP", 0, -12)
        ring:SetTexture(AT.WAX_TEXTURE)
        tile.ring = ring

        local ico = tile:CreateTexture(nil, "ARTWORK")
        ico:SetSize(38, 38)
        ico:SetPoint("CENTER", ring, "CENTER", 0, 0)
        if ico.SetTexCoord then ico:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        tile.ico = ico

        tile.eqTag = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tile.eqTag:SetPoint("TOPRIGHT", -5, -5)
        tile.eqTag:SetText("封面")
        tile.eqTag:SetTextColor(0.48, 0.94, 0.88)
        tile.eqTag:Hide()

        tile.stars = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tile.stars:SetPoint("TOP", ring, "BOTTOM", 0, -4)

        tile.name = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        tile.name:SetPoint("TOP", tile.stars, "BOTTOM", 0, -3)
        tile.name:SetWidth(114)
        tile.name:SetJustifyH("CENTER")
        tile.name:SetWordWrap(false)

        tile.title = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tile.title:SetPoint("TOP", tile.name, "BOTTOM", 0, -3)
        tile.title:SetWidth(114)
        tile.title:SetJustifyH("CENTER")
        tile.title:SetWordWrap(false)

        tile.val = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tile.val:SetPoint("BOTTOM", 0, 8)
        tile.val:SetTextColor(0.62, 0.56, 0.48)

        tile:SetScript("OnEnter", function(s)
            if not s._ev then return end
            s:SetBackdropBorderColor(1.0, 0.84, 0.36, 1)
            UI.ShowSimpleTooltip(s, string.format("%s · %s（%s）", s._ev.name, s._ev.currentTitle, s._ev.tierName), {
                { s._ev.desc or "", 0.86, 0.82, 0.74 },
                { string.format("当前：%s %s  |  下阶门槛：%s %s", AT.Stamps.FormatValue(s._ev), s._ev.unit, AT.FormatNumber(s._ev.nextTarget), s._ev.unit), 0.48, 0.90, 0.86 },
                { "左键：右侧展开五阶档案  |  右键：快捷佩戴至首页 3D 封面", 0.96, 0.82, 0.44 },
            }, "ANCHOR_RIGHT")
        end)
        tile:SetScript("OnLeave", function(s)
            if GameTooltip then GameTooltip:Hide() end
            local isSel = (s._ev and s._ev.id == p.selectedStampID)
            local colC = isSel and { 0.98, 0.82, 0.36 } or (s._ev and s._ev.color or Charts.COLORS.borderSubtle)
            s:SetBackdropBorderColor(colC[1], colC[2], colC[3], isSel and 1.0 or 0.72)
        end)
        tile:SetScript("OnClick", function(s, btn)
            if not s._ev then return end
            if btn == "RightButton" then
                local _, msg = AT.Stamps.ToggleEquip(s._ev.id)
                if msg then AT.Print(msg) end
                p:Refresh(AT.GetCharacter())
            else
                p.selectedStampID = s._ev.id
                p:Refresh(AT.GetCharacter())
            end
        end)
        p.sealTiles[i] = tile
    end

    -- Right Progression Dossier Card (300 x 526)
    local dosCard = Charts.CreateCard(stampsHost, 300, 526, Charts.COLORS.borderGold)
    dosCard:SetPoint("TOPLEFT", 554, -74)
    Charts.AddGoldCorners(dosCard, 10, 2)

    local dosRing = dosCard:CreateTexture(nil, "OVERLAY")
    dosRing:SetSize(78, 78)
    dosRing:SetPoint("TOP", 0, -18)
    dosRing:SetTexture(AT.WAX_TEXTURE)
    p.dosRing = dosRing

    local dosIco = dosCard:CreateTexture(nil, "ARTWORK")
    dosIco:SetSize(46, 46)
    dosIco:SetPoint("CENTER", dosRing, "CENTER", 0, 0)
    if dosIco.SetTexCoord then dosIco:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    p.dosIco = dosIco

    p.dosName = dosCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    p.dosName:SetPoint("TOP", dosRing, "BOTTOM", 0, -6)
    p.dosName:SetWidth(276)
    p.dosName:SetJustifyH("CENTER")

    p.dosSub = dosCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.dosSub:SetPoint("TOP", p.dosName, "BOTTOM", 0, -4)
    p.dosSub:SetWidth(276)
    p.dosSub:SetJustifyH("CENTER")
    p.dosSub:SetTextColor(0.48, 0.90, 0.86)

    p.dosDesc = dosCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.dosDesc:SetPoint("TOP", p.dosSub, "BOTTOM", 0, -6)
    p.dosDesc:SetWidth(272)
    p.dosDesc:SetJustifyH("CENTER")
    p.dosDesc:SetWordWrap(true)
    p.dosDesc:SetTextColor(0.68, 0.64, 0.54)

    -- 5-Tier Ladder Rows
    p.ladderRows = {}
    for t = 1, 5 do
        local row = Charts.CreateCard(dosCard, 276, 44, Charts.COLORS.borderSubtle)
        row:SetPoint("TOPLEFT", 12, -182 - (t - 1) * 50)

        row.tier = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.tier:SetPoint("TOPLEFT", 10, -7)

        row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.title:SetPoint("BOTTOMLEFT", 10, 7)

        row.req = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.req:SetPoint("RIGHT", -10, 0)
        p.ladderRows[t] = row
    end

    p.btnEquipSeal = Charts.CreatePillButton(dosCard, "★ 佩戴到 3D 封面", 142, 28, function()
        if not p.selectedStampID then return end
        local _, msg = AT.Stamps.ToggleEquip(p.selectedStampID)
        if msg then AT.Print(msg) end
        p:Refresh(AT.GetCharacter())
    end, true)
    p.btnEquipSeal:SetPoint("BOTTOMLEFT", 12, 16)

    p.btnShareSeal = Charts.CreatePillButton(dosCard, "分享至公会", 126, 28, function()
        local sum = AT.Stamps.GetSummary(AT.GetCharacter())
        local ev = sum.byID and sum.byID[p.selectedStampID]
        if ev then AT.Stamps.ShareToGuild(ev) end
    end)
    p.btnShareSeal:SetPoint("BOTTOMRIGHT", -12, 16)

    -- ========================================================================
    -- SUB-VIEW 2: 名望与作息 (renown_life — 854 x 600)
    -- ========================================================================
    p.lifeStrip = UI.CreateTopStrip(lifeHost)

    -- Left: Major Faction Renown Bars (422 x 560)
    local renCard = Charts.CreateCard(lifeHost, 422, 560, Charts.COLORS.borderSubtle)
    renCard:SetPoint("TOPLEFT", 0, -40)
    UI.AddCardHeader(renCard, "当前资料片主要阵营名望", "点击查看奖励 >")

    p.renBars = {}
    for i = 1, 8 do
        local bar = Charts.CreateHorizontalBarRow(renCard, 402, false)
        bar:SetPoint("TOPLEFT", 10, -38 - (i - 1) * 58)
        bar:SetScript("OnClick", function(s)
            if s._renown then UI.OpenDrilldown("life_renown", { renown = s._renown }) end
        end)
        p.renBars[i] = bar
    end
    p.renEmpty = renCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.renEmpty:SetPoint("CENTER", 0, 0)
    p.renEmpty:SetText("当前角色尚未解锁资料片主要阵营名望")
    p.renEmpty:SetTextColor(0.56, 0.50, 0.42)

    -- Right Top: 24h Online Activity Heatmap (422 x 268)
    local heatCard = Charts.CreateCard(lifeHost, 422, 268, Charts.COLORS.borderGold)
    heatCard:SetPoint("TOPLEFT", 432, -40)
    UI.AddCardHeader(heatCard, "在线作息热力图（每 2 小时活跃占比）")

    p.heatCells = {}
    for i = 1, 12 do
        local col = (i - 1) % 6
        local rowIdx = math.floor((i - 1) / 6)
        local cell = CreateFrame("Frame", nil, heatCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        cell:SetSize(61, 66)
        cell:SetPoint("TOPLEFT", 12 + col * 67, -42 - rowIdx * 74)
        Charts.ApplyBox(cell, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)
        cell:EnableMouse(true)

        cell.hr = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        cell.hr:SetPoint("TOP", 0, -12)
        cell.hr:SetText(string.format("%02dh", (i - 1) * 2))

        cell.pct = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cell.pct:SetPoint("BOTTOM", 0, 12)
        cell.pct:SetTextColor(0.64, 0.58, 0.48)

        cell:SetScript("OnEnter", function(s)
            if s._tip then UI.ShowSimpleTooltip(s, s._tipTitle, { s._tip }, "ANCHOR_TOP") end
        end)
        cell:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        p.heatCells[i] = cell
    end

    p.peakTxt = heatCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.peakTxt:SetPoint("BOTTOMLEFT", 12, 16)
    p.peakTxt:SetWidth(398)
    p.peakTxt:SetJustifyH("LEFT")
    p.peakTxt:SetTextColor(0.48, 0.90, 0.86)

    -- Right Bottom: Lifetime Adventure Trivia & War Mode (422 x 282)
    local trivCard = Charts.CreateCard(lifeHost, 422, 282, Charts.COLORS.borderSubtle)
    trivCard:SetPoint("TOPLEFT", 432, -318)
    UI.AddCardHeader(trivCard, "生涯生活趣闻总账")

    local btnEnc = Charts.CreatePillButton(trivCard, "生涯趣味百科 >", 112, 22, function()
        UI.OpenDrilldown("life_stats")
    end, true)
    btnEnc:SetPoint("TOPRIGHT", -10, -6)

    p.trivBoxes = {}
    local trivSpecs = {
        { title = "生涯完成任务", col = Charts.COLORS.textGold },
        { title = "击杀小动物",   col = Charts.COLORS.textGreen },
        { title = "炉石归家次数", col = Charts.COLORS.textTeal },
        { title = "生涯阵亡总计", col = Charts.COLORS.textRed },
    }
    for i, ts in ipairs(trivSpecs) do
        local col = (i - 1) % 2
        local rowIdx = math.floor((i - 1) / 2)
        local box = Charts.CreateCard(trivCard, 196, 76, Charts.COLORS.borderSubtle)
        box:SetPoint("TOPLEFT", 12 + col * 204, -38 - rowIdx * 84)
        box.t = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        box.t:SetPoint("TOPLEFT", 10, -10)
        box.t:SetText(ts.title)
        box.t:SetTextColor(0.66, 0.60, 0.50)
        box.v = box:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        box.v:SetPoint("BOTTOMLEFT", 10, 14)
        box.v:SetTextColor(ts.col[1], ts.col[2], ts.col[3])
        UI.MakeClickable(box, function() UI.OpenDrilldown("life_stats") end)
        p.trivBoxes[i] = box
    end

    p.warModeTxt = trivCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.warModeTxt:SetPoint("BOTTOMLEFT", 14, 18)
    p.warModeTxt:SetWidth(394)
    p.warModeTxt:SetJustifyH("LEFT")
    p.warModeTxt:SetTextColor(0.76, 0.70, 0.60)

    function p:SetSubMode(mode)
        self.subMode = mode or "stamps"
        stampsHost:SetShown(self.subMode == "stamps")
        lifeHost:SetShown(self.subMode == "renown_life")
    end

    function p:Refresh(c)
        c = c or AT.GetCharacter()
        if not c then return end

        if self.subMode == "stamps" then
            local sum = AT.Stamps.GetSummary(c, p.catFilter)
            local rc = sum.rankColor or Charts.COLORS.textGold
            p.rankTitle:SetText(string.format("★ 五阶火漆印章簿 · 藏家段位：%s", sum.rankTitle))
            p.rankTitle:SetTextColor(rc[1], rc[2], rc[3])
            p.rankStats:SetText(string.format("已点亮 %d / %d 星阶 · 解锁 %d/%d 枚 · 传世赤金 %d 枚",
                sum.earnedStars, sum.maxStars, sum.unlockedLines, sum.totalLines, sum.legendaryCount or 0))

            for k, b in pairs(p.catBtns) do VV.SetPillActive(b, k == p.catFilter) end

            local items = sum.items or {}
            local perPage = 12
            local maxPage = math.max(1, math.ceil(#items / perPage))
            p.stampPage = math.max(1, math.min(maxPage, p.stampPage))
            p.stPageTxt:SetText(string.format("%d/%d", p.stampPage, maxPage))

            local selEv = sum.byID and sum.byID[p.selectedStampID]
            if not selEv and #items > 0 then
                selEv = items[1]
                p.selectedStampID = selEv.id
            end

            local startIdx = (p.stampPage - 1) * perPage + 1
            for i = 1, perPage do
                local tile = p.sealTiles[i]
                local ev = items[startIdx + i - 1]
                if ev then
                    tile:Show()
                    tile._ev = ev
                    local tc = ev.color or Charts.COLORS.borderSubtle
                    local isSel = (selEv and ev.id == selEv.id)
                    tile:SetBackdropBorderColor(isSel and 0.98 or tc[1], isSel and 0.82 or tc[2], isSel and 0.36 or tc[3], isSel and 1.0 or 0.72)
                    tile.ring:SetVertexColor(tc[1], tc[2], tc[3], ev.tier > 0 and 0.96 or 0.36)
                    tile.ico:SetTexture(ev.icon or 134400)
                    tile.ico:SetAlpha(ev.tier > 0 and 1.0 or 0.32)
                    if tile.ico.SetDesaturated then pcall(tile.ico.SetDesaturated, tile.ico, ev.tier == 0) end
                    tile.eqTag:SetShown(AT.Stamps.IsEquipped(c, ev.id))

                    local starStr = string.rep("★", ev.tier) .. string.rep("○", 5 - ev.tier)
                    tile.stars:SetText(starStr)
                    tile.stars:SetTextColor(tc[1], tc[2], tc[3])
                    tile.name:SetText(ev.name)
                    tile.name:SetTextColor(ev.tier > 0 and 0.96 or 0.56, ev.tier > 0 and 0.92 or 0.52, ev.tier > 0 and 0.80 or 0.46)
                    tile.title:SetText(ev.currentTitle)
                    tile.title:SetTextColor(tc[1], tc[2], tc[3])
                    VV.FitLine(tile.val, string.format("%s %s", AT.Stamps.FormatValue(ev), ev.unit), 114, 16)
                else
                    tile:Hide()
                end
            end

            if selEv then
                local sc = selEv.color or Charts.COLORS.textGold
                p.dosRing:SetVertexColor(sc[1], sc[2], sc[3], selEv.tier > 0 and 1.0 or 0.40)
                p.dosIco:SetTexture(selEv.icon or 134400)
                p.dosIco:SetAlpha(selEv.tier > 0 and 1.0 or 0.35)
                p.dosName:SetText(string.format("%s · %s", selEv.name, selEv.currentTitle))
                p.dosName:SetTextColor(sc[1], sc[2], sc[3])
                VV.FitLine(p.dosSub, string.format("当前：%s %s（%s）", AT.Stamps.FormatValue(selEv), selEv.unit, selEv.tierName), 276, 18)
                p.dosDesc:SetText(selEv.desc or "")

                for t = 1, 5 do
                    local row = p.ladderRows[t]
                    local unlocked = (selEv.tier >= t)
                    local lc = AT.Stamps.TIER_COLORS[t]
                    row:SetBackdropColor(unlocked and 0.12 or 0.07, unlocked and 0.10 or 0.065, unlocked and 0.07 or 0.055, 0.94)
                    row:SetBackdropBorderColor(unlocked and lc[1] or 0.30, unlocked and lc[2] or 0.25, unlocked and lc[3] or 0.18, unlocked and 0.92 or 0.65)
                    row.tier:SetText(string.format("%d阶 · %s", t, AT.Stamps.TIER_NAMES[t]))
                    row.tier:SetTextColor(lc[1], lc[2], lc[3])
                    row.title:SetText(selEv.titles[t] or "")
                    row.title:SetTextColor(unlocked and 0.96 or 0.56, unlocked and 0.92 or 0.52, unlocked and 0.80 or 0.44)
                    if unlocked then
                        row.req:SetText(UI.CHECK_ICON .. " 已达成")
                        row.req:SetTextColor(0.45, 0.90, 0.61)
                    else
                        row.req:SetText(string.format("门槛 %s %s", AT.FormatNumber(selEv.thresholds[t]), selEv.unit))
                        row.req:SetTextColor(0.64, 0.58, 0.48)
                    end
                end

                local isEq = AT.Stamps.IsEquipped(c, selEv.id)
                if p.btnEquipSeal.label then
                    p.btnEquipSeal.label:SetText(isEq and "取下封面印章" or "★ 佩戴到 3D 封面")
                end
            end

        else
            local lf = c.life or {}
            local st = lf.stats or {}
            local played = AT.Life and AT.Life.GetLivePlayedSeconds and AT.Life.GetLivePlayedSeconds(c) or (c.meta.playedTotal or 0)
            p.lifeStrip:SetTexts(
                "◆ 艾泽浮生录 · 名望与生活志",
                string.format("历险 %s · 炉石 %s 次", AT.FormatDuration(played), AT.FormatNumber(st.hearthstones or 0)),
                string.format("战团崇拜声望 %s 个", AT.Life.FormatExaltedCount())
            )

            local renown = lf.renown or {}
            p.renEmpty:SetShown(#renown == 0)
            local accents = { "green", "gold", "teal", "purple", "blue", "gold", "teal", "green" }
            for i = 1, 8 do
                local bar = p.renBars[i]
                local f = renown[i]
                if f then
                    bar:Show()
                    bar._renown = f
                    bar:SetRow(f.name, string.format("名望 %d / %d", f.level or 0, f.maxLevel or 25),
                        (f.level or 0) / math.max(1, f.maxLevel or 25), accents[i])
                else
                    bar:Hide()
                end
            end

            -- 24h Heatmap
            local hourly = lf.hourly or {}
            local buckets = {}
            local totSec, maxBucket, peakIdx = 0, 1, 1
            for b = 1, 12 do
                local h1 = (b - 1) * 2
                local sec = (hourly[h1] or 0) + (hourly[h1 + 1] or 0)
                buckets[b] = sec
                totSec = totSec + sec
                if sec > maxBucket then maxBucket = sec; peakIdx = b end
            end
            for b = 1, 12 do
                local cell = p.heatCells[b]
                local sec = buckets[b]
                local ratio = totSec > 0 and (sec / maxBucket) or 0
                local share = totSec > 0 and math.floor((sec / totSec) * 100 + 0.5) or 0
                if sec > 0 then
                    cell:SetBackdropColor(0.14 + ratio * 0.42, 0.10 + ratio * 0.28, 0.05, 0.94)
                    cell:SetBackdropBorderColor(0.55 + ratio * 0.43, 0.44 + ratio * 0.36, 0.20, 0.92)
                    cell.hr:SetTextColor(1.0, 0.94, 0.72)
                else
                    cell:SetBackdropColor(0.075, 0.068, 0.06, 0.90)
                    cell:SetBackdropBorderColor(0.28, 0.24, 0.18, 0.70)
                    cell.hr:SetTextColor(0.54, 0.50, 0.44)
                end
                cell.pct:SetText(share > 0 and (share .. "%") or "--")
                cell._tipTitle = string.format("%02d:00 - %02d:00", (b - 1) * 2, ((b * 2) % 24))
                cell._tip = string.format("累计活跃 %s（占比 %d%%）", AT.FormatDuration(sec), share)
            end
            if totSec > 0 then
                p.peakTxt:SetText(string.format("★ 主力活跃时段：%02d:00–%02d:00（累计记录 %s）",
                    (peakIdx - 1) * 2, (peakIdx * 2) % 24, AT.FormatDuration(totSec)))
            else
                p.peakTxt:SetText("挂机/冒险期间每 30 秒静默统计在线作息规律")
            end

            p.trivBoxes[1].v:SetText(AT.FormatNumber(st.quests or 0))
            p.trivBoxes[2].v:SetText(AT.FormatNumber(st.critters or 0))
            p.trivBoxes[3].v:SetText(AT.FormatNumber(st.hearthstones or 0))
            p.trivBoxes[4].v:SetText(AT.FormatNumber(st.deaths or 0))
            p.warModeTxt:SetText(string.format("◆ 野外战争模式活跃：%s  ·  生涯荣誉击杀：%s",
                AT.FormatDuration(lf.warModeSeconds or 0), AT.FormatNumber((c.season and c.season.pvp and c.season.pvp.lifetimeHK) or 0)))
        end
    end

    return p
end)
