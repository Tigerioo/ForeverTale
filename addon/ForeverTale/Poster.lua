-- ForeverTale (无限物语): In-Game Travel Journal Postcard (v0.8.0)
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

    -- Top Banner
    local emblem = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    emblem:SetPoint("TOP", 0, -14)
    emblem:SetText(L["★  无限物语 · 艾泽拉斯旅行手账  ★"])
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
        { key = "played",  titleKey = "总冒险时长",   color = C.COLORS.textGold, border = C.COLORS.borderGold },
        { key = "zones",   titleKey = "踏足地图",     color = C.COLORS.textTeal },
        { key = "flights", titleKey = "鸟点航旅",     color = C.COLORS.textBlue },
        { key = "quests",  titleKey = "任务与征战",   color = C.COLORS.textWarm },
        { key = "gold",    titleKey = "当前财富",     color = C.COLORS.textGold },
        { key = "legacy",  titleKey = "★ 传承印记",   color = C.COLORS.textGreen },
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
    bar:SetSize(320, 38)
    bar:SetPoint("TOP", f, "BOTTOM", 0, -10)

    local shotBtn = C.CreatePillButton(bar, L["纯净截图留念"], 174, 34, function()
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

    local closeBtn = C.CreatePillButton(bar, L["关闭卡片"], 104, 34, function()
        f:Hide()
    end)
    closeBtn:SetPoint("LEFT", shotBtn, "RIGHT", 14, 0)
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
    local nc = AC.Analytics.GetNemesisAndCompanions(charKey)
    if not ov or not leg then
        return
    end
    local ls = leg.summary

    if f.emblem then f.emblem:SetText(L["★  无限物语 · 艾泽拉斯旅行手账  ★"]) end
    if f.zTitle then f.zTitle:SetText(L["艾泽拉斯最深足迹 TOP 3"]) end
    if f.shotBtn and f.shotBtn.label then f.shotBtn.label:SetText(L["纯净截图留念"]) end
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
    f.ring:SetProgress(ov.level, lvPct, string.format("Lv.%d", ov.level), string.format(L["旅途 %d%%"], lvPct))
    f.ringSub:SetText(string.format("%s · %s", ov.meta.realm or L["无限服"], ls.heritageRank or ""))

    f.tiles.played:SetData(string.format("%.1f h", (ov.totalPlayedSec or 0) / 3600),
        L["本级 "] .. AC.FormatShortDuration(ov.levelPlayedSec or 0))
    f.tiles.zones:SetData(string.format(L["%d 张"], ov.zonesVisited or 0),
        ls.exploreTotal > 0 and string.format(L["制霸 %d/%d"], ls.exploreCompleted, ls.exploreTotal) or L["艾泽拉斯足迹"])
    f.tiles.flights:SetData(string.format(L["%d 次"], ov.totalFlights or 0),
        L["空中 "] .. AC.FormatShortDuration(ov.totalFlightSeconds or 0))
    f.tiles.quests:SetData(string.format(L["%d 任务"], ov.totalQuests or 0),
        string.format(L["击败 %d · 阵亡 %d"], ov.totalKills or 0, ov.totalDeaths or 0))
    f.tiles.gold:SetData(AC.FormatMoney(ov.moneyCopper or 0),
        ov.nemesisDeaths > 0 and (L["宿敌："] .. ov.nemesisName) or L["无伤旅途"])
    local legText = ls.total > 0 and string.format("%d / %d", ls.completed, ls.total) or string.format(L["%d 项"], ls.completed)
    f.tiles.legacy:SetData(legText, string.format(L["完成率 %d%%"], ls.pct or 0))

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

    -- Highlight: travel memory (top companion / top nemesis / latest milestone) + latest custom note
    local latestNote, latestMilestone = nil, nil
    local db = select(1, AC.Analytics.GetCharacterDB(charKey))
    if db then
        for i = #(db.milestones or {}), 1, -1 do
            local m = db.milestones[i]
            if not latestNote and m.type == "custom_note" then
                latestNote = m
            elseif not latestMilestone and m.type ~= "custom_note" then
                latestMilestone = m
            end
            if latestNote and latestMilestone then break end
        end
    end

    local topComp = nc and nc.companions and nc.companions[1] or nil
    local topNem = nc and nc.nemeses and nc.nemeses[1] or nil
    local hl1
    if topComp then
        hl1 = string.format(L["★ 黄金同行：%s（并肩 %s）"], topComp.name, AC.FormatDuration(topComp.seconds))
    elseif topNem then
        hl1 = string.format(L["◆ 头号宿敌：%s（阵亡 %d 次 · %s）"],
            topNem.name, topNem.deaths, topNem.avenged and (L["已反杀"] .. topNem.kills .. L["次"]) or L["待复仇"])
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

    f.footer:SetText(string.format(L["无限物语 ForeverTale v%s · 生成于 %s · 魔兽世界无限服"], AC.VERSION, date("%Y-%m-%d %H:%M")))
    f.actionBar:Show()
    f:Show()
end
