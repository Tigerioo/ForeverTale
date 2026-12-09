-- ForeverTale: In-Game Travel Journal Postcard (v0.8.0)
-- Museum-grade double-gold-bordered showcase card with one-click Clean Screenshot mode
-- (temporarily hides buttons & main window for 0.35s and invokes native Screenshot()).

local _, AC = ...
local L = AC.L

local CARD_W, CARD_H = 548, 586
local posterFrame = nil

local function BuildPosterFrame()
    if posterFrame then
        return posterFrame
    end
    local C = AC.Charts

    local f = CreateFrame("Frame", "ForeverTalePosterFrame", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(CARD_W, CARD_H)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 26)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    C.ApplyBox(f, { 0.055, 0.048, 0.042, 0.99 }, { 0.88, 0.68, 0.30, 0.98 }, 2)
    C.AddGoldCorners(f, 18, 3)

    -- Inner Museum Hairline Border
    local inner = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    inner:SetPoint("TOPLEFT", 9, -9)
    inner:SetPoint("BOTTOMRIGHT", -9, 9)
    C.ApplyBox(inner, { 0.068, 0.058, 0.050, 0.96 }, { 0.48, 0.38, 0.21, 0.78 }, 1)

    -- Top Banner with Custom Brand Seal
    local logoSeal = CreateFrame("Frame", nil, inner, BackdropTemplateMixin and "BackdropTemplate" or nil)
    logoSeal:SetSize(42, 42)
    logoSeal:SetPoint("TOPLEFT", 24, -22)
    C.ApplyBox(logoSeal, { 0.08, 0.07, 0.06, 1 }, { 0.84, 0.66, 0.28, 0.92 }, 1)
    local logoTex = logoSeal:CreateTexture(nil, "ARTWORK")
    logoTex:SetPoint("TOPLEFT", 2, -2)
    logoTex:SetPoint("BOTTOMRIGHT", -2, 2)
    logoTex:SetTexture(AC.LOGO_TEXTURE)
    logoTex:SetTexCoord(0.03, 0.97, 0.03, 0.97)

    local emblem = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    emblem:SetPoint("TOP", 0, -14)
    emblem:SetText(L["★  ForeverTale · 艾泽拉斯旅行手账  ★"])
    emblem:SetTextColor(0.78, 0.65, 0.40)
    f.emblem = emblem

    f.heroName = inner:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    f.heroName:SetPoint("TOP", emblem, "BOTTOM", 0, -8)

    f.heroSub = inner:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.heroSub:SetPoint("TOP", f.heroName, "BOTTOM", 0, -5)
    f.heroSub:SetTextColor(0.95, 0.78, 0.42)

    local div1 = inner:CreateTexture(nil, "ARTWORK")
    div1:SetPoint("TOPLEFT", 24, -84)
    div1:SetPoint("TOPRIGHT", -24, -84)
    div1:SetHeight(1)
    div1:SetColorTexture(0.54, 0.42, 0.22, 0.65)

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
        local tile = C.CreateKPICard(inner, 110, 66, L[def.titleKey], def.color, def.border)
        tile.titleKey = def.titleKey
        tile:SetPoint("TOPLEFT", 168 + col * 116, -100 - row * 74)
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
        local bar = C.CreateHorizontalBarRow(inner, 482, false)
        bar:SetPoint("TOPLEFT", 24, -288 - (i - 1) * 34)
        f.zoneBars[i] = bar
    end

    -- Career Highlight & Note Box
    local quoteBox = C.CreateCard(inner, 482, 92, C.COLORS.borderGold)
    quoteBox:SetPoint("TOPLEFT", 24, -404)
    f.hlLine1 = quoteBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.hlLine1:SetPoint("TOPLEFT", 14, -12)
    f.hlLine1:SetWidth(454)
    f.hlLine1:SetJustifyH("LEFT")
    f.hlLine1:SetWordWrap(false)
    f.hlLine1:SetTextColor(0.96, 0.84, 0.50)

    f.hlLine2 = quoteBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.hlLine2:SetPoint("TOPLEFT", 14, -36)
    f.hlLine2:SetWidth(454)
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
        f.tiles.gold:SetData(AC.FormatMoney(ins.goldTotal),
            L["当前 "] .. AC.FormatMoney(ov.moneyCopper or 0))
    else
        f.tiles.gold:SetData(AC.FormatMoney(ov.moneyCopper or 0),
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
        and string.format(L["探索 %d/%d 图"], zeDone, zeTotal)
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
end

-- ============================================================================
-- One-Life Mode 3-Skin Keepsake Poster (Iron Oath / Immortal Crown / Memorial)
-- ============================================================================

local oneLifePosterFrame = nil

local OL_POSTER_SKINS = {
    alive = {
        outerBg = { 0.085, 0.042, 0.042, 0.99 },
        outerBorder = { 0.88, 0.56, 0.24, 0.98 },
        innerBg = { 0.072, 0.046, 0.044, 0.96 },
        innerBorder = { 0.62, 0.32, 0.20, 0.80 },
        emblem = "★  ForeverTale · 铁血一命行军志  ★",
        emblemColor = { 0.98, 0.72, 0.42 },
    },
    immortal = {
        outerBg = { 0.075, 0.062, 0.036, 0.99 },
        outerBorder = { 1.00, 0.82, 0.34, 0.99 },
        innerBg = { 0.082, 0.068, 0.044, 0.96 },
        innerBorder = { 0.84, 0.66, 0.24, 0.85 },
        emblem = "★  ForeverTale · 不朽 60 传奇证书  ★",
        emblemColor = { 1.00, 0.88, 0.46 },
    },
    fallen = {
        outerBg = { 0.055, 0.058, 0.066, 0.99 },
        outerBorder = { 0.72, 0.76, 0.82, 0.96 },
        innerBg = { 0.064, 0.064, 0.072, 0.96 },
        innerBorder = { 0.46, 0.48, 0.54, 0.80 },
        emblem = "★  ForeverTale · 英灵殿墓志铭  ★",
        emblemColor = { 0.80, 0.84, 0.90 },
    },
}

local function BuildOneLifePosterFrame()
    if oneLifePosterFrame then
        return oneLifePosterFrame
    end
    local C = AC.Charts
    local f = CreateFrame("Frame", "ForeverTaleOneLifePosterFrame", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(CARD_W, 598)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 22)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    C.ApplyBox(f, OL_POSTER_SKINS.alive.outerBg, OL_POSTER_SKINS.alive.outerBorder, 2)
    C.AddGoldCorners(f, 18, 3)

    local inner = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    inner:SetPoint("TOPLEFT", 9, -9)
    inner:SetPoint("BOTTOMRIGHT", -9, 9)
    C.ApplyBox(inner, OL_POSTER_SKINS.alive.innerBg, OL_POSTER_SKINS.alive.innerBorder, 1)
    f.inner = inner

    local logoSeal = CreateFrame("Frame", nil, inner, BackdropTemplateMixin and "BackdropTemplate" or nil)
    logoSeal:SetSize(42, 42)
    logoSeal:SetPoint("TOPLEFT", 24, -22)
    C.ApplyBox(logoSeal, { 0.08, 0.07, 0.06, 1 }, { 0.84, 0.66, 0.28, 0.92 }, 1)
    local logoTex = logoSeal:CreateTexture(nil, "ARTWORK")
    logoTex:SetPoint("TOPLEFT", 2, -2)
    logoTex:SetPoint("BOTTOMRIGHT", -2, 2)
    logoTex:SetTexture(AC.LOGO_TEXTURE)
    logoTex:SetTexCoord(0.03, 0.97, 0.03, 0.97)

    f.emblem = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.emblem:SetPoint("TOP", 0, -14)

    f.heroName = inner:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    f.heroName:SetPoint("TOP", f.emblem, "BOTTOM", 0, -8)

    f.heroSub = inner:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.heroSub:SetPoint("TOP", f.heroName, "BOTTOM", 0, -5)
    f.heroSub:SetTextColor(0.95, 0.80, 0.48)

    local div1 = inner:CreateTexture(nil, "ARTWORK")
    div1:SetPoint("TOPLEFT", 24, -84)
    div1:SetPoint("TOPRIGHT", -24, -84)
    div1:SetHeight(1)
    div1:SetColorTexture(0.54, 0.46, 0.36, 0.65)

    f.ring = C.CreateCircularProgressRing(inner, 118)
    f.ring:SetPoint("TOPLEFT", 28, -104)

    f.ringSub = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.ringSub:SetPoint("TOP", f.ring, "BOTTOM", 0, -6)
    f.ringSub:SetTextColor(0.76, 0.72, 0.64)

    local statDefs = {
        { key = "survived", titleKey = "零死存活时长", color = C.COLORS.textGold, border = C.COLORS.borderGold },
        { key = "kills",    titleKey = "累计斩怪",     color = C.COLORS.textTeal },
        { key = "quests",   titleKey = "完成任务",     color = C.COLORS.textBlue },
        { key = "escapes",  titleKey = "鬼门关生还",   color = C.COLORS.textWarm },
        { key = "coverage", titleKey = "全程在线覆盖", color = C.COLORS.textGreen },
        { key = "affixes",  titleKey = "铁血词缀",     color = C.COLORS.textGold },
    }
    f.tiles = {}
    for i, def in ipairs(statDefs) do
        local col = (i - 1) % 3
        local row = math.floor((i - 1) / 3)
        local tile = C.CreateKPICard(inner, 110, 66, L[def.titleKey], def.color, def.border)
        tile.titleKey = def.titleKey
        tile:SetPoint("TOPLEFT", 168 + col * 116, -100 - row * 74)
        f.tiles[def.key] = tile
    end

    -- Middle Section: Top 3 Zones OR Fallen Forensics
    f.midTitle = inner:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.midTitle:SetPoint("TOPLEFT", 24, -264)
    f.midTitle:SetTextColor(0.92, 0.78, 0.48)

    f.zoneBars = {}
    for i = 1, 3 do
        local bar = C.CreateHorizontalBarRow(inner, 482, false)
        bar:SetPoint("TOPLEFT", 24, -288 - (i - 1) * 34)
        f.zoneBars[i] = bar
    end

    f.forensicsBox = C.CreateCard(inner, 482, 102, { 0.68, 0.34, 0.32, 0.85 })
    f.forensicsBox:SetPoint("TOPLEFT", 24, -288)
    f.forensicsText = f.forensicsBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.forensicsText:SetPoint("TOPLEFT", 14, -12)
    f.forensicsText:SetWidth(454)
    f.forensicsText:SetJustifyH("LEFT")
    f.forensicsText:SetSpacing(5)
    f.forensicsText:SetTextColor(0.96, 0.86, 0.84)
    f.forensicsBox:Hide()

    -- Bottom Quote / Oath / Epitaph Box
    local quoteBox = C.CreateCard(inner, 482, 98, C.COLORS.borderGold)
    quoteBox:SetPoint("TOPLEFT", 24, -408)
    f.quoteHead = quoteBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.quoteHead:SetPoint("TOPLEFT", 14, -12)
    f.quoteHead:SetWidth(454)
    f.quoteHead:SetJustifyH("LEFT")
    f.quoteHead:SetWordWrap(false)
    f.quoteHead:SetTextColor(0.96, 0.84, 0.50)

    f.quoteBody = quoteBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.quoteBody:SetPoint("TOPLEFT", 14, -36)
    f.quoteBody:SetWidth(454)
    f.quoteBody:SetJustifyH("LEFT")
    f.quoteBody:SetSpacing(3)
    f.quoteBody:SetTextColor(0.88, 0.84, 0.76)

    f.quoteMeta = quoteBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.quoteMeta:SetPoint("BOTTOMLEFT", 14, 10)
    f.quoteMeta:SetTextColor(0.62, 0.58, 0.50)

    f.footer = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.footer:SetPoint("BOTTOM", 0, 14)
    f.footer:SetTextColor(0.62, 0.58, 0.52)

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
        if mainWasShown then AC.uiFrame:Hide() end
        C_Timer.After(0.08, function()
            pcall(Screenshot)
            C_Timer.After(0.32, function()
                if oneLifePosterFrame and oneLifePosterFrame:IsShown() then bar:Show() end
                if mainWasShown and AC.uiFrame then AC.uiFrame:Show() end
                AC.Print(L["|cFF4ADE80一命手账卡已纯净截图！|r 请在魔兽目录的 Screenshots 文件夹查看分享。"])
            end)
        end)
    end, true)
    shotBtn:SetPoint("LEFT", 12, 0)

    local shareBtn = C.CreatePillButton(bar, L["发到公会"], 124, 34, function()
        local entry = f._entry
        if not entry or not AC.Alerts or not AC.Alerts.BroadcastToGuild then return end
        local stLabel = AC.OneLife and AC.OneLife.GetStatusLabel(entry.status) or ""
        local tierLabel = AC.OneLife and AC.OneLife.GetTrustLabel(entry.trustTier) or ""
        local msg = string.format(
            L["[ForeverTale · 一命] %s Lv.%d %s（%s · %s）| 存活 %s · 斩怪 %d · 鬼门关 %d 次"],
            entry.name or "", entry.maxLevel or 1, entry.className or "",
            stLabel, tierLabel,
            AC.FormatPlayTime(entry.survivedPlayedSec or 0),
            entry.kills or 0, entry.closeCallCount or 0
        )
        AC.Alerts.BroadcastToGuild(msg, true, "GUILD")
    end)
    shareBtn:SetPoint("LEFT", shotBtn, "RIGHT", 12, 0)

    local closeBtn = C.CreatePillButton(bar, L["关闭卡片"], 104, 34, function() f:Hide() end)
    closeBtn:SetPoint("LEFT", shareBtn, "RIGHT", 12, 0)

    f.actionBar = bar
    f:Hide()
    oneLifePosterFrame = f
    return f
end

function AC.ShowOneLifePoster(entryOrGuid)
    local entry = nil
    if type(entryOrGuid) == "table" then
        entry = entryOrGuid
    elseif AC.OneLife and AC.OneLife.GetHallEntry then
        entry = AC.OneLife.GetHallEntry(entryOrGuid or AC.charKey)
    end
    if not entry then
        AC.Print(L["该角色尚未开启一命模式，无法生成一命纪念卡。"])
        return
    end

    local f = BuildOneLifePosterFrame()
    f._entry = entry
    if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_open") end

    local st = entry.status or "alive"
    local isFallen = (st == "fallen" or st == "fallen_immortal")
    local isImmortal = (st == "immortal" or st == "fallen_immortal")
    local skinKey = isFallen and "fallen" or (isImmortal and "immortal" or "alive")
    local skin = OL_POSTER_SKINS[skinKey] or OL_POSTER_SKINS.alive

    f:SetBackdropColor(skin.outerBg[1], skin.outerBg[2], skin.outerBg[3], skin.outerBg[4])
    f:SetBackdropBorderColor(skin.outerBorder[1], skin.outerBorder[2], skin.outerBorder[3], skin.outerBorder[4])
    f.inner:SetBackdropColor(skin.innerBg[1], skin.innerBg[2], skin.innerBg[3], skin.innerBg[4])
    f.inner:SetBackdropBorderColor(skin.innerBorder[1], skin.innerBorder[2], skin.innerBorder[3], skin.innerBorder[4])

    f.emblem:SetText(L[skin.emblem])
    f.emblem:SetTextColor(skin.emblemColor[1], skin.emblemColor[2], skin.emblemColor[3])

    local cr, cg, cb = AC.GetClassColorRGB(entry.classToken)
    local genStr = ((entry.generation or 1) > 1) and string.format(L[" · 第 %d 代"], entry.generation) or ""
    f.heroName:SetText((entry.name or L["无名英雄"]) .. genStr)
    f.heroName:SetTextColor(cr, cg, cb)

    local trustLbl = AC.OneLife and AC.OneLife.GetTrustLabel(entry.trustTier) or ""
    local statusLbl = AC.OneLife and AC.OneLife.GetStatusLabel(st) or ""
    f.heroSub:SetText(string.format("Lv.%d %s %s · %s · %s",
        entry.maxLevel or 1, entry.race or "", entry.className or "", statusLbl, trustLbl))

    local lv = entry.maxLevel or 1
    local lvPct = math.min(100, math.floor((lv / 60) * 100 + 0.5))
    local ringCenter = isFallen and ("R.I.P") or (isImmortal and "Lv.60" or ("Lv." .. tostring(lv)))
    local ringSubTxt = isFallen and string.format("Lv.%d", lv) or (isImmortal and L["不朽传奇"] or string.format("Lv.%d / 60", lv))
    f.ring:SetProgress(lv, lvPct, ringCenter, ringSubTxt)
    f.ringSub:SetText(string.format("%s · %s", entry.realm or L["无限服"], trustLbl))

    f.tiles.survived:SetData(AC.FormatPlayTime(entry.survivedPlayedSec or 0),
        isFallen and L["生前总时长"] or L["零死存活"])
    f.tiles.kills:SetData(tostring(entry.kills or 0), L["魔物斩首"])
    f.tiles.quests:SetData(tostring(entry.quests or 0), L["旅途委托"])
    f.tiles.escapes:SetData(string.format(L["%d 次"], entry.closeCallCount or 0), L["残血 <=15%"])
    f.tiles.coverage:SetData(string.format("%d%%", entry.coveragePct or 100), L["插件在线率"])

    local affixItems = AC.OneLife and AC.OneLife.GetAffixLabels(entry.affixes, entry.affixViolations) or {}
    local intact, totalA = 0, #affixItems
    for _, it in ipairs(affixItems) do
        if not it.broken then intact = intact + 1 end
    end
    local affixVal = (totalA == 0) and L["标准一命"] or string.format("%d / %d", intact, totalA)
    local affixSub = (totalA == 0) and L["无额外词缀"] or ((intact == totalA) and L["全部完好"] or L["部分破戒"])
    f.tiles.affixes:SetData(affixVal, affixSub)

    if isFallen then
        f.midTitle:SetText(L["陨落档案 · 致命现场还原"])
        for i = 1, 3 do f.zoneBars[i]:Hide() end
        local d = entry.deathInfo or {}
        local coordStr = (d.x and d.y) and string.format(" (%.1f, %.1f)", d.x * 100, d.y * 100) or ""
        local heirPart = (entry.heirloomName and entry.heirloomName ~= "") and string.format(L["\n生前挚爱兵器：%s"], entry.heirloomName) or ""
        f.forensicsText:SetText(string.format(L["陨落地点：%s%s\n致命原因：%s%s"],
            d.zone or L["艾泽拉斯"], coordStr, d.cause or L["力竭陨落"], heirPart))
        f.forensicsBox:Show()

        f.quoteHead:SetText(L["★ 临终遗言与墓志铭"])
        local lines = {}
        if d.lastWords and d.lastWords ~= "" then
            table.insert(lines, string.format(L["临终遗言：「%s」"], d.lastWords))
        end
        if d.epitaph and d.epitaph ~= "" then
            table.insert(lines, string.format(L["墓志铭：「%s」"], d.epitaph))
        elseif #lines == 0 then
            table.insert(lines, L["“英灵长眠艾泽拉斯，但他们的脚步永远留在旅行手账中。”"])
        end
        f.quoteBody:SetText(table.concat(lines, "\n"))
        f.quoteMeta:SetText(string.format(L["陨落于 %s · 服务端战网 0 死铁证体系"], date("%Y-%m-%d %H:%M", entry.endedAt or AC.Now())))
    else
        f.midTitle:SetText(L["一命征途最深足迹 TOP 3"])
        f.forensicsBox:Hide()
        local tz = entry.topZones or {}
        local maxS = (tz[1] and tz[1].sec) or 1
        local accents = { "gold", "teal", "blue" }
        for i = 1, 3 do
            local z = tz[i]
            if z then
                f.zoneBars[i]:SetRow(string.format("%d. %s", i, z.zone), AC.FormatDuration(z.sec or 0), (z.sec or 0) / math.max(1, maxS), accents[i])
                f.zoneBars[i]:Show()
            else
                f.zoneBars[i]:Hide()
            end
        end
        f.quoteHead:SetText(isImmortal and L["★ 不朽加冕宣言"] or L["★ 铁血出征誓言"])
        f.quoteBody:SetText("“" .. (entry.oathText ~= "" and entry.oathText or L["此生仅有一命，不达 60 誓不回头！"]) .. "”")
        f.quoteMeta:SetText(string.format(L["启誓于 %s · 战网服务端 stat#60 == 0 实时锚定"], date("%Y-%m-%d", entry.enrolledAt or AC.Now())))
    end

    f.footer:SetText(string.format(L["ForeverTale v%s · 一命模式 · 生成于 %s"], AC.VERSION, date("%Y-%m-%d %H:%M")))
    f.actionBar:Show()
    f:Show()
end
