-- ForeverTale: In-Game Travel Journal Postcard (v0.8.0)
-- Museum-grade double-gold-bordered showcase card with one-click Clean Screenshot mode
-- (temporarily hides buttons & main window for 0.35s and invokes native Screenshot()).

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local CARD_W, CARD_H = 608, 586
local posterFrame = nil

local function BuildPosterFrame()
    if posterFrame then
        return posterFrame
    end
    local C = AC.Charts

    local f = CreateFrame("Frame", "ForeverTalePosterFrame", UIParent)
    f:SetSize(CARD_W, CARD_H)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 26)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    C.ApplyBox(f, C.COLORS.panelBg, { 0.90, 0.72, 0.34, 0.98 }, 2, { role = "hero", themeRole = "shell", grain = true, shadow = true, shadowSpread = 16, shadowAlpha = 0.56 })
    C.AddGoldCorners(f, 18, 3)

    -- Inner Museum Hairline Border
    local inner = CreateFrame("Frame", nil, f)
    inner:SetPoint("TOPLEFT", 9, -9)
    inner:SetPoint("BOTTOMRIGHT", -9, 9)
    C.ApplyBox(inner, C.COLORS.cardSubBg, { 0.58, 0.46, 0.24, 0.78 }, 1, { grain = true })

    -- Subtle Official Faction Crest Watermark (0 KB Blizzard native art @ alpha = 0.06!)
    local wm = inner:CreateTexture(nil, "BACKGROUND", nil, 1)
    wm:SetSize(216, 216)
    wm:SetPoint("TOPRIGHT", inner, "TOPRIGHT", -6, -54)
    if AC.Theme and AC.Theme.GetFactionCrestTexture then
        wm:SetTexture(AC.Theme.GetFactionCrestTexture())
    else
        wm:SetTexture("Interface\\TargetingFrame\\UI-PVP-Alliance")
    end
    wm:SetAlpha(0.065)
    f.factionWatermark = wm

    -- Top Banner with Alpha-Cutout Floating Brand Seal (no ugly square frame!)
    local logoTex = inner:CreateTexture(nil, "ARTWORK")
    logoTex:SetSize(46, 46)
    logoTex:SetPoint("TOPLEFT", 22, -18)
    logoTex:SetTexture(AC.LOGO_TEXTURE)
    logoTex:SetTexCoord(0.02, 0.98, 0.02, 0.98)

    local emblem = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(emblem, "Caption", "textGold") end
    emblem:SetPoint("TOP", 0, -14)
    emblem:SetText(L["★  ForeverTale · 艾泽拉斯旅行手账  ★"])
    f.emblem = emblem

    f.heroName = inner:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(f.heroName, "Display") end
    f.heroName:SetPoint("TOP", emblem, "BOTTOM", 0, -7)

    f.heroSub = inner:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(f.heroSub, "Body", "textGold") end
    f.heroSub:SetPoint("TOP", f.heroName, "BOTTOM", 0, -4)

    if AC.Surface and AC.Surface.CreateDivider then
        AC.Surface.CreateDivider(inner, -82, 24, true)
    else
        local div1 = inner:CreateTexture(nil, "ARTWORK")
        div1:SetPoint("TOPLEFT", 24, -84)
        div1:SetPoint("TOPRIGHT", -24, -84)
        div1:SetHeight(1)
        div1:SetColorTexture(0.54, 0.42, 0.22, 0.65)
    end

    -- Middle Showcase: Left Glowing Ring + Right 6 Travel Stat Tiles
    f.ring = C.CreateCircularProgressRing(inner, 118)
    f.ring:SetPoint("TOPLEFT", 28, -104)

    f.ringSub = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.ringSub:SetPoint("TOP", f.ring, "BOTTOM", 0, -6)
    f.ringSub:SetTextColor(0.68, 0.62, 0.52)

    local statDefs = {
        { key = "played", titleKey = "总冒险时长",   color = C.COLORS.textGold, border = C.COLORS.borderGold },
        { key = "mobs",   titleKey = "累计斩怪",     color = C.COLORS.textTeal },
        { key = "camps",  titleKey = "野外露营",     color = C.COLORS.textBlue },
        { key = "bosses", titleKey = "副本首领墙",   color = C.COLORS.textWarm },
        { key = "gold",   titleKey = "生涯总赚金",   color = C.COLORS.textGold },
        { key = "legacy", titleKey = "★ 传承印记",   color = C.COLORS.textGreen },
    }
    f.tiles = {}
    for i, def in ipairs(statDefs) do
        local col = (i - 1) % 3
        local row = math.floor((i - 1) / 3)
        local tile = C.CreateKPICard(inner, 132, 66, L[def.titleKey], def.color, def.border)
        tile.titleKey = def.titleKey
        tile:SetPoint("TOPLEFT", 168 + col * 138, -100 - row * 74)
        f.tiles[def.key] = tile
    end

    -- Top 3 Favorite Zones Section
    local zTitle = inner:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    zTitle:SetPoint("TOPLEFT", 24, -264)
    zTitle:SetText(L["艾泽拉斯最深足迹 TOP 3"])
    zTitle:SetTextColor(0.92, 0.78, 0.48)
    f.zTitle = zTitle

    f.zoneBars = {}
    for i = 1, 3 do
        local bar = C.CreateHorizontalBarRow(inner, 542, false)
        bar:SetPoint("TOPLEFT", 24, -288 - (i - 1) * 34)
        f.zoneBars[i] = bar
    end

    -- Career Highlight & Note Box
    local quoteBox = C.CreateCard(inner, 542, 92, C.COLORS.borderGold)
    quoteBox:SetPoint("TOPLEFT", 24, -404)
    f.hlLine1 = quoteBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.hlLine1:SetPoint("TOPLEFT", 14, -12)
    f.hlLine1:SetWidth(514)
    f.hlLine1:SetJustifyH("LEFT")
    f.hlLine1:SetWordWrap(false)
    f.hlLine1:SetTextColor(0.96, 0.84, 0.50)

    f.hlLine2 = quoteBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.hlLine2:SetPoint("TOPLEFT", 14, -36)
    f.hlLine2:SetWidth(514)
    f.hlLine2:SetJustifyH("LEFT")
    f.hlLine2:SetTextColor(0.86, 0.82, 0.74)

    f.hlLine3 = quoteBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.hlLine3:SetPoint("BOTTOMLEFT", 14, 10)
    f.hlLine3:SetTextColor(0.58, 0.52, 0.44)

    -- Footer Stamp
    f.footer = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.footer:SetPoint("BOTTOM", 0, 14)
    f.footer:SetTextColor(0.60, 0.54, 0.44)

    -- Floating Action Bar BELOW the Poster Card (automatically hidden during clean screenshot)
    local bar = CreateFrame("Frame", nil, f)
    bar:SetSize(440, 38)
    bar:SetPoint("TOP", f, "BOTTOM", 0, -10)

    local shotBtn = C.CreatePillButton(bar, L["纯净截图留念"], 156, 34, function()
        if type(Screenshot) ~= "function" then
            AC.Print(L["当前客户端未开放 Screenshot 接口，请使用系统快捷键截屏。"])
            return
        end
        local mainWasShown = AC.uiFrame and AC.uiFrame:IsShown()
        bar:Hide()
        if mainWasShown then
            AC.uiFrame:Hide()
        end
        C_Timer.After(0.08, function()
            pcall(Screenshot)
            C_Timer.After(0.32, function()
                if posterFrame and posterFrame:IsShown() then
                    bar:Show()
                end
                if mainWasShown and AC.uiFrame then
                    AC.uiFrame:Show()
                end
                AC.Print(L["|cFF4ADE80旅行手账已纯净截图！|r 请在魔兽目录的 Screenshots 文件夹查看分享。"])
            end)
        end)
    end, true)
    shotBtn:SetPoint("LEFT", 12, 0)
    f.shotBtn = shotBtn

    local shareBtn = C.CreatePillButton(bar, L["发到公会"], 124, 34, function()
        if AC.Alerts and AC.Alerts.ShareSummaryToChat then
            AC.Alerts.ShareSummaryToChat("GUILD", f.activeCharKey)
        end
    end)
    shareBtn:SetPoint("LEFT", shotBtn, "RIGHT", 12, 0)
    f.shareBtn = shareBtn

    local closeBtn = C.CreatePillButton(bar, L["关闭卡片"], 104, 34, function()
        f:Hide()
    end)
    closeBtn:SetPoint("LEFT", shareBtn, "RIGHT", 12, 0)
    f.closeBtn = closeBtn

    f.actionBar = bar
    f:Hide()
    posterFrame = f
    return f
end

function AC.ShowPoster(charKey)
    if not AC.Analytics then
        return
    end
    local f = BuildPosterFrame()
    local ov = AC.Analytics.GetOverview(charKey)
    local leg = AC.Analytics.GetAccountLegacyProgress("all")
    if not ov or not leg then
        return
    end
    local ls = leg.summary

    f.activeCharKey = charKey
    if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_open") end
    if f.emblem then f.emblem:SetText(L["★  ForeverTale · 艾泽拉斯旅行手账  ★"]) end
    if f.zTitle then f.zTitle:SetText(L["艾泽拉斯最深足迹 TOP 3"]) end
    if f.shotBtn and f.shotBtn.label then f.shotBtn.label:SetText(L["纯净截图留念"]) end
    if f.shareBtn and f.shareBtn.label then f.shareBtn.label:SetText(L["发到公会"]) end
    if f.closeBtn and f.closeBtn.label then f.closeBtn.label:SetText(L["关闭卡片"]) end
    for _, tile in pairs(f.tiles) do
        if tile.titleKey and tile.title then
            tile.title:SetText(L[tile.titleKey])
        end
    end

    local cr, cg, cb = AC.GetClassColorRGB(ov.meta.classToken)
    f.heroName:SetText(ov.meta.name or L["艾泽拉斯旅人"])
    f.heroName:SetTextColor(cr, cg, cb)
    f.heroSub:SetText(string.format("Lv.%d %s %s · %s",
        ov.level, ov.meta.race or "", ov.meta.className or "", ov.archetypeTitle or L["艾泽拉斯旅人"]))

    local lvPct = math.min(100, math.floor(((ov.level or 1) / 60) * 100 + 0.5))
    f.ring:SetProgress(ov.level, lvPct, string.format("Lv.%d", ov.level), string.format("Lv.%d / 60", ov.level or 1))
    f.ringSub:SetText(string.format("%s · %s", ov.meta.realm or L["无限服"], ls.heritageRank or ""))

    local ins = AC.Profile and AC.Profile.GetCareerInsights and AC.Profile.GetCareerInsights(charKey, "daily") or nil

    local richMoney = AC.FormatRichMoney or AC.FormatCompactMoney
    f.tiles.played:SetData(AC.FormatPlayTime(ov.totalPlayedSec or 0),
        L["本级 "] .. AC.FormatShortDuration(ov.levelPlayedSec or 0))
    local mobCnt = ov.totalKills or 0
    f.tiles.mobs:SetData(tostring(mobCnt),
        (ins and (ins.critters or 0) > 0) and string.format(L["小动物 %d 只"], ins.critters) or string.format(L["踏足 %d 图"], ov.zonesVisited or 0))
    if ins and ((ins.camps or 0) > 0 or (ins.hearth or 0) > 0) then
        f.tiles.camps:SetData(string.format(L["%d 次"], ins.camps or 0),
            string.format(L["炉石 %d · 鸟 %d"], ins.hearth or 0, math.max(ins.flights or 0, ov.totalFlights or 0)))
    else
        f.tiles.camps:SetData(string.format(L["%d 次"], ov.totalFlights or 0),
            L["空中 "] .. AC.FormatShortDuration(ov.totalFlightSeconds or 0))
    end
    local qCnt = ov.totalQuests or 0
    local dCnt = ov.totalDeaths or 0
    if ins and (ins.bossTotal or 0) > 0 then
        f.tiles.bosses:SetData(string.format("%d / %d", ins.bossCleared or 0, ins.bossTotal),
            string.format(L["%d 任务"], qCnt))
    else
        f.tiles.bosses:SetData(string.format(L["%d 任务"], qCnt),
            string.format(L["击败 %d · 阵亡 %d"], mobCnt, dCnt))
    end
    if ins and (ins.goldTotal or 0) > 0 then
        f.tiles.gold:SetData(richMoney(ins.goldTotal, true),
            L["当前 "] .. richMoney(ov.moneyCopper or 0, true))
    else
        f.tiles.gold:SetData(richMoney(ov.moneyCopper or 0, true),
            L["踏足地图 "] .. tostring(ov.zonesVisited or 0))
    end
    local lpTotal = ls.legacyPointsTotal or 0
    local lpDone = ls.legacyPointsCompleted or 0
    local zeTotal = ls.zoneExploreTotal or 0
    local zeDone = ls.zoneExploreCompleted or 0
    local legText = (lpTotal > 0)
        and string.format("%d / %d", lpDone, lpTotal)
        or (ls.total > 0 and string.format("%d / %d", ls.completed, ls.total) or string.format(L["%d 项"], ls.completed))
    local legSub = (zeTotal > 0)
        and string.format(L["探索 %d/%d"], zeDone, zeTotal)
        or string.format(L["完成率 %d%%"], ls.pct or 0)
    f.tiles.legacy:SetData(legText, legSub)

    local maxZ = (ov.topZones[1] and ov.topZones[1].activeSec) or 1
    local accents = { "gold", "teal", "blue" }
    for i = 1, 3 do
        local z = ov.topZones[i]
        local bar = f.zoneBars[i]
        if z then
            bar:SetRow(
                string.format("%d. %s", i, z.zone),
                string.format(L["%s · %d 任务"], AC.FormatDuration(z.activeSec), z.quests or 0),
                z.activeSec / math.max(1, maxZ),
                accents[i]
            )
            bar:Show()
        else
            bar:Hide()
        end
    end

    -- Highlight: travel memory + featured custom note (if pinned in Chronicle Archive) or latest custom note
    local latestNote, featuredNote, latestMilestone = nil, nil, nil
    local db = select(1, AC.Analytics.GetCharacterDB(charKey))
    local featuredId = db and db.summary and db.summary.featuredQuoteId or nil
    if db then
        for i = #(db.milestones or {}), 1, -1 do
            local m = db.milestones[i]
            if m.type == "custom_note" then
                if featuredId and m.id == featuredId then
                    featuredNote = m
                end
                if not latestNote then
                    latestNote = m
                end
            elseif not latestMilestone then
                latestMilestone = m
            end
            if latestMilestone and latestNote and (not featuredId or featuredNote) then break end
        end
    end
    latestNote = featuredNote or latestNote

    local hl1
    if ins and ins.easterEggLine and ins.easterEggLine ~= "" then
        hl1 = ins.easterEggLine
    elseif latestMilestone then
        hl1 = L["★ 最近高光："] .. (latestMilestone.title or "")
    else
        hl1 = L["★ 正在书写属于自己的无限服旅途物语"]
    end
    f.hlLine1:SetText(hl1)

    if latestNote then
        f.hlLine2:SetText("“" .. (latestNote.title or "") .. "”")
        f.hlLine3:SetText(string.format(L["—— 旅途随笔留念于 Lv.%d · %s"], latestNote.level or 1, latestNote.zone or ""))
    else
        f.hlLine2:SetText(L["“每一张踏足的地图、每一次起落与随笔，都是只属于自己的艾泽拉斯物语。”"])
        f.hlLine3:SetText(L["提示：输入 /ft note 写一句此刻的心情，将自动印在旅行手账卡片上"])
    end

    f.footer:SetText(string.format(L["ForeverTale v%s · 生成于 %s · 魔兽世界无限服"], AC.VERSION, date("%Y-%m-%d %H:%M")))
    f.actionBar:Show()
    f:Show()
    if AC.Motion and AC.Motion.PlayReveal then AC.Motion.PlayReveal(f, 10, 0.16) end
    if AC.Surface and AC.Surface.RethemeFontStrings then AC.Surface.RethemeFontStrings(f) end
end
