-- Azeroth Chronicle: In-Game Hero Chronicle Poster Card (v0.5.0)
-- Native replacement for Web PNG poster export: museum-grade double-gold-bordered showcase card
-- with one-click Clean Screenshot mode (hides buttons for 0.35s and calls native Screenshot()).

local _, AC = ...

local CARD_W, CARD_H = 548, 582
local posterFrame = nil

local function BuildPosterFrame()
    if posterFrame then
        return posterFrame
    end
    local C = AC.Charts

    local f = CreateFrame("Frame", "AzerothChroniclePosterFrame", UIParent,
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
    emblem:SetText("★  AZEROTH CHRONICLE · 艾泽拉斯无限服冒险史诗  ★")
    emblem:SetTextColor(0.78, 0.65, 0.40)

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

    -- Middle Showcase: Left Glowing Ring + Right 6 Stat Tiles
    f.ring = C.CreateCircularProgressRing(inner, 118)
    f.ring:SetPoint("TOPLEFT", 28, -104)

    f.ringSub = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.ringSub:SetPoint("TOP", f.ring, "BOTTOM", 0, -6)
    f.ringSub:SetTextColor(0.68, 0.62, 0.52)

    local statDefs = {
        { key = "legacy",  title = "★ 传承总进度", color = C.COLORS.textGold, border = C.COLORS.borderGold },
        { key = "explore", title = "区域探索制霸", color = C.COLORS.textTeal },
        { key = "sprint",  title = "冲刺 >=75%",  color = C.COLORS.textGreen },
        { key = "played",  title = "总冒险时长",   color = C.COLORS.textWarm },
        { key = "flights", title = "飞行航次",     color = C.COLORS.textBlue },
        { key = "gold",    title = "当前财富",     color = C.COLORS.textGold },
    }
    f.tiles = {}
    for i, def in ipairs(statDefs) do
        local col = (i - 1) % 3
        local row = math.floor((i - 1) / 3)
        local tile = C.CreateKPICard(inner, 110, 66, def.title, def.color, def.border)
        tile:SetPoint("TOPLEFT", 168 + col * 116, -100 - row * 74)
        f.tiles[def.key] = tile
    end

    -- Top 3 Favorite Zones Section
    local zTitle = inner:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    zTitle:SetPoint("TOPLEFT", 24, -264)
    zTitle:SetText("艾泽拉斯最深足迹 TOP 3")
    zTitle:SetTextColor(0.92, 0.78, 0.48)

    f.zoneBars = {}
    for i = 1, 3 do
        local bar = C.CreateHorizontalBarRow(inner, 482, false)
        bar:SetPoint("TOPLEFT", 24, -288 - (i - 1) * 34)
        f.zoneBars[i] = bar
    end

    -- Career Highlight & Quote Box
    local quoteBox = C.CreateCard(inner, 482, 88, C.COLORS.borderGold)
    quoteBox:SetPoint("TOPLEFT", 24, -404)
    f.hlLine1 = quoteBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.hlLine1:SetPoint("TOPLEFT", 14, -12)
    f.hlLine1:SetWidth(446)
    f.hlLine1:SetJustifyH("LEFT")
    f.hlLine1:SetWordWrap(false)
    f.hlLine1:SetTextColor(0.96, 0.84, 0.50)

    f.hlLine2 = quoteBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.hlLine2:SetPoint("TOPLEFT", 14, -36)
    f.hlLine2:SetWidth(446)
    f.hlLine2:SetJustifyH("LEFT")
    f.hlLine2:SetTextColor(0.84, 0.80, 0.72)

    f.hlLine3 = quoteBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.hlLine3:SetPoint("BOTTOMLEFT", 14, 10)
    f.hlLine3:SetTextColor(0.56, 0.50, 0.42)

    -- Footer Stamp
    f.footer = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.footer:SetPoint("BOTTOM", 0, 14)
    f.footer:SetTextColor(0.60, 0.54, 0.44)

    -- Floating Action Bar BELOW the Poster Card (automatically hidden during clean screenshot!)
    local bar = CreateFrame("Frame", nil, f)
    bar:SetSize(320, 38)
    bar:SetPoint("TOP", f, "BOTTOM", 0, -10)

    local shotBtn = C.CreatePillButton(bar, "纯净一键截图留影", 174, 34, function()
        if type(Screenshot) ~= "function" then
            AC.Print("当前客户端未开放 Screenshot 接口，请使用系统快捷键截屏。")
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
                AC.Print("|cFF4ADE80史诗战报已纯净留影！|r 请在魔兽安装目录的 Screenshots 文件夹查看分享。")
            end)
        end)
    end, true)
    shotBtn:SetPoint("LEFT", 12, 0)

    local closeBtn = C.CreatePillButton(bar, "关闭卡片", 104, 34, function()
        f:Hide()
    end)
    closeBtn:SetPoint("LEFT", shotBtn, "RIGHT", 14, 0)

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

    local cr, cg, cb = AC.GetClassColorRGB(ov.meta.classToken)
    f.heroName:SetText(ov.meta.name or "艾泽拉斯冒险者")
    f.heroName:SetTextColor(cr, cg, cb)
    f.heroSub:SetText(string.format("Lv.%d %s %s · %s",
        ov.level, ov.meta.race or "", ov.meta.className or "", ls.heritageRank))

    local ringCenter = ls.total > 0 and string.format("%d/%d", ls.completed, ls.total) or string.format("%d项", ls.completed)
    f.ring:SetProgress(ov.level, ls.pct, ringCenter, string.format("传承 %d%%", ls.pct))
    f.ringSub:SetText(string.format("Lv.%d · %s", ov.level, ov.meta.realm or "无限服"))

    local legText = ls.total > 0 and string.format("%d / %d", ls.completed, ls.total) or string.format("%d 项", ls.completed)
    f.tiles.legacy:SetData(legText, string.format("总完成率 %d%%", ls.pct))
    local expText = ls.exploreTotal > 0 and string.format("%d / %d", ls.exploreCompleted, ls.exploreTotal) or "--"
    f.tiles.explore:SetData(expText, "艾泽拉斯大地图")
    f.tiles.sprint:SetData(string.format("%d 项", ls.sprintCount or 0), "顺路即可点亮")
    f.tiles.played:SetData(string.format("%.1f h", (ov.totalPlayedSec or 0) / 3600), string.format("%d 张地图", ov.zonesVisited))
    f.tiles.flights:SetData(string.format("%d 次", ov.totalFlights), AC.FormatShortDuration(ov.totalFlightSeconds))
    f.tiles.gold:SetData(AC.FormatMoney(ov.moneyCopper), string.format("任务 %d", ov.totalQuests))

    local maxZ = (ov.topZones[1] and ov.topZones[1].activeSec) or 1
    local accents = { "gold", "teal", "blue" }
    for i = 1, 3 do
        local z = ov.topZones[i]
        local bar = f.zoneBars[i]
        if z then
            bar:SetRow(
                string.format("%d. %s", i, z.zone),
                string.format("%s · %d 任务", AC.FormatDuration(z.activeSec), z.quests),
                z.activeSec / math.max(1, maxZ),
                accents[i]
            )
            bar:Show()
        else
            bar:Hide()
        end
    end

    -- Highlight: find latest Heritage unlock + latest custom note
    local latestHeritage, latestNote = nil, nil
    local db = select(1, AC.Analytics.GetCharacterDB(charKey))
    if db then
        for i = #(db.milestones or {}), 1, -1 do
            local m = db.milestones[i]
            if not latestNote and m.type == "custom_note" then
                latestNote = m
            end
            if not latestHeritage and (m.type == "heritage_explore" or m.type == "heritage_challenge" or m.type == "achievement") then
                latestHeritage = m
            end
            if latestNote and latestHeritage then break end
        end
    end

    local hl1 = "★ 代表传承：" .. (latestHeritage and (latestHeritage.title or "") or "正在书写无限服传承篇章")
    f.hlLine1:SetText(hl1)
    if latestNote then
        f.hlLine2:SetText("“" .. (latestNote.title or "") .. "”")
        f.hlLine3:SetText(string.format("—— 随笔留念于 Lv.%d · %s", latestNote.level or 1, latestNote.zone or ""))
    else
        f.hlLine2:SetText("“每一步踏过的地图与点亮的传承，都是只属于自己的艾泽拉斯编年史。”")
        f.hlLine3:SetText("提示：在「随笔与设置」页写入你的心情，将自动展示于战报卡片")
    end

    f.footer:SetText(string.format("艾泽拉斯行纪 v%s · 生成于 %s · 魔兽世界无限服", AC.VERSION, date("%Y-%m-%d %H:%M")))
    f.actionBar:Show()
    f:Show()
end
