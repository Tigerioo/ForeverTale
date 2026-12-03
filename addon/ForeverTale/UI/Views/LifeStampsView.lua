-- ForeverTale: View 04 — 45-Line 5-Tier Evolving Wax-Seal Stamp Book, Tavern Allies & Wanted Poster (艾泽浮生录)

local _, AC = ...
local L = AC.L

local VV = AC.VisualViews
local CONTENT_W = VV.CONTENT_W
local CONTENT_H = VV.CONTENT_H
local ClearPool = VV.ClearPool
local FormatShortDate = VV.FormatShortDate

local function GetC()
    return AC.Charts
end

-- ============================================================================
local function ShowStampProgressionDialog(stamp, charKey, onChanged)
    local C = GetC()
    local Atlas = AC.AtlasData
    local Stamps = AC.Stamps
    if not stamp or not C then return end

    if not AC.stampDetailDialog then
        local d = CreateFrame("Frame", "ForeverTaleStampDetailDialog", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(486, 474)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
        d:SetFrameStrata("DIALOG")
        d:EnableMouse(true)
        d:SetMovable(true)
        d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart", d.StartMoving)
        d:SetScript("OnDragStop", d.StopMovingOrSizing)
        C.ApplyBox(d, C.COLORS.panelBg, C.COLORS.borderGold, 2)
        C.AddGoldCorners(d, 12, 2)

        local closeX = C.CreatePillButton(d, "×", 24, 24, function() d:Hide() end)
        closeX:SetPoint("TOPRIGHT", -12, -12)

        -- Top Hero Header (454 x 106)
        local hero = CreateFrame("Frame", nil, d, BackdropTemplateMixin and "BackdropTemplate" or nil)
        hero:SetPoint("TOPLEFT", 16, -14)
        hero:SetSize(422, 106)
        C.ApplyBox(hero, { 0.085, 0.074, 0.060, 0.96 }, C.COLORS.borderGold, 1)
        d.hero = hero

        d.halo = hero:CreateTexture(nil, "BACKGROUND")
        d.halo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
        d.halo:SetSize(92, 92)
        d.halo:SetPoint("LEFT", 6, 0)

        d.wax = hero:CreateTexture(nil, "ARTWORK")
        d.wax:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")
        d.wax:SetSize(64, 64)
        d.wax:SetPoint("CENTER", d.halo, "CENTER", 0, 0)

        d.ico = hero:CreateTexture(nil, "OVERLAY")
        d.ico:SetSize(32, 32)
        d.ico:SetPoint("CENTER", d.wax, "CENTER", 0, 0)
        d.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        d.seriesTxt = hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.seriesTxt:SetPoint("TOPLEFT", 104, -12)
        d.seriesTxt:SetTextColor(0.68, 0.62, 0.52)

        d.titleTxt = hero:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        d.titleTxt:SetPoint("TOPLEFT", 104, -29)
        d.titleTxt:SetWidth(308)
        d.titleTxt:SetJustifyH("LEFT")
        d.titleTxt:SetWordWrap(false)

        d.starsTxt = hero:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        d.starsTxt:SetPoint("TOPLEFT", 104, -52)

        d.quoteTxt = hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.quoteTxt:SetPoint("TOPLEFT", 104, -71)
        d.quoteTxt:SetWidth(308)
        d.quoteTxt:SetJustifyH("LEFT")
        d.quoteTxt:SetWordWrap(false)
        d.quoteTxt:SetTextColor(0.84, 0.78, 0.66)

        d.curStatTxt = hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.curStatTxt:SetPoint("BOTTOMLEFT", 104, 8)
        d.curStatTxt:SetTextColor(0.54, 0.92, 0.86)

        local ladHead = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        ladHead:SetPoint("TOPLEFT", 18, -129)
        ladHead:SetText(L["全阶火漆进化阶梯"])
        ladHead:SetTextColor(0.96, 0.82, 0.46)

        d.ladHint = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.ladHint:SetPoint("TOPRIGHT", -18, -130)
        d.ladHint:SetTextColor(0.62, 0.58, 0.50)

        -- 5 Tier Ladder Rows (each 454 x 50, spacing 54)
        d.tierRows = {}
        for i = 1, 5 do
            local r = CreateFrame("Frame", nil, d, BackdropTemplateMixin and "BackdropTemplate" or nil)
            r:SetSize(454, 48)
            r:SetPoint("TOPLEFT", 16, -152 - (i - 1) * 53)
            C.ApplyBox(r, { 0.070, 0.062, 0.052, 0.94 }, { 0.34, 0.28, 0.20, 0.65 }, 1)

            r.orb = r:CreateTexture(nil, "ARTWORK")
            r.orb:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")
            r.orb:SetSize(28, 28)
            r.orb:SetPoint("LEFT", 10, 0)

            r.roman = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.roman:SetPoint("CENTER", r.orb, "CENTER", 0, 0)

            r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            r.name:SetPoint("TOPLEFT", 46, -7)
            r.name:SetWidth(240)
            r.name:SetJustifyH("LEFT")
            r.name:SetWordWrap(false)

            r.tag = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.tag:SetPoint("BOTTOMLEFT", 46, 7)
            r.tag:SetWidth(264)
            r.tag:SetJustifyH("LEFT")
            r.tag:SetWordWrap(false)
            r.tag:SetTextColor(0.74, 0.68, 0.58)

            r.status = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.status:SetPoint("TOPRIGHT", -10, -8)

            r.barTrack = r:CreateTexture(nil, "ARTWORK")
            r.barTrack:SetSize(124, 5)
            r.barTrack:SetPoint("BOTTOMRIGHT", -10, 10)
            r.barTrack:SetColorTexture(0.18, 0.16, 0.13, 0.95)
            r.barFill = r:CreateTexture(nil, "OVERLAY")
            r.barFill:SetPoint("LEFT", r.barTrack, "LEFT", 0, 0)
            r.barFill:SetHeight(5)

            d.tierRows[i] = r
        end

        d.srcTxt = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.srcTxt:SetPoint("BOTTOMLEFT", 18, 48)
        d.srcTxt:SetWidth(450)
        d.srcTxt:SetJustifyH("LEFT")
        d.srcTxt:SetWordWrap(false)
        d.srcTxt:SetTextColor(0.56, 0.52, 0.44)

        d.equipBtn = C.CreatePillButton(d, L["★ 佩戴至首页封面"], 140, 28, function()
            if not d._stamp or not d._stamp.unlocked then return end
            local eq = Stamps.ToggleEquip(d._charKey, d._stamp.id)
            AC.Print(eq and string.format(L["已将「%s」火漆印章佩戴至首页封面！"], d._stamp.name)
                or string.format(L["已从首页封面卸下「%s」印章。"], d._stamp.name))
            if d._onChanged then d._onChanged() end
            -- Re-evaluate fresh state to refresh button text cleanly
            local freshEval = Stamps.EvaluateAll(d._charKey)
            for _, fs in ipairs(freshEval.stamps or {}) do
                if fs.id == d._stamp.id then
                    ShowStampProgressionDialog(fs, d._charKey, d._onChanged)
                    return
                end
            end
        end, true)
        d.equipBtn:SetPoint("BOTTOMLEFT", 16, 12)

        d.shareBtn = C.CreatePillButton(d, L["晒此印章到公会"], 114, 28, function()
            if d._stamp and d._stamp.unlocked and Stamps.ShareStampToChat then
                Stamps.ShareStampToChat(d._stamp)
            end
        end)
        d.shareBtn:SetPoint("LEFT", d.equipBtn, "RIGHT", 8, 0)

        local okBtn = C.CreatePillButton(d, L["关闭"], 78, 28, function() d:Hide() end)
        okBtn:SetPoint("BOTTOMRIGHT", -16, 12)

        AC.stampDetailDialog = d
    end

    local d = AC.stampDetailDialog
    d._stamp = stamp
    d._charKey = charKey
    d._onChanged = onChanged

    local wc = stamp.waxRGB or { 0.88, 0.67, 0.24 }
    local hc = stamp.haloRGB or wc
    local bc = stamp.borderRGB or C.COLORS.borderGold
    d.hero:SetBackdropBorderColor(bc[1], bc[2], bc[3], 0.92)
    d.ico:SetTexture(stamp.icon)
    if stamp.unlocked then
        d.halo:SetVertexColor(hc[1], hc[2], hc[3], 0.55)
        d.halo:Show()
        d.wax:SetVertexColor(wc[1], wc[2], wc[3], 0.98)
        if type(d.ico.SetDesaturated) == "function" then d.ico:SetDesaturated(false) end
        d.ico:SetAlpha(1.0)
    else
        d.halo:Hide()
        d.wax:SetVertexColor(0.22, 0.19, 0.16, 0.90)
        if type(d.ico.SetDesaturated) == "function" then d.ico:SetDesaturated(true) end
        d.ico:SetAlpha(0.38)
    end

    d.seriesTxt:SetText(string.format("%s · %s · %s", stamp.series or "", stamp.cat or "", stamp.rankLabel or ""))
    d.titleTxt:SetText((stamp.hex or "|cFFF8D264") .. (stamp.name or "") .. "|r")
    d.starsTxt:SetText(string.format("%s  |cFF9E9484(%d / %d)|r", stamp.starsText or "", stamp.tier or 0, stamp.maxTier or 5))
    d.quoteTxt:SetText("“" .. (stamp.tagline or "") .. "”")
    if stamp.isMaxed then
        d.curStatTxt:SetText(string.format(L["当前实绩：%d %s · ★★★★★ 传世满阶！"], stamp.cur or 0, stamp.unit or ""))
    else
        d.curStatTxt:SetText(string.format(L["当前实绩：%d %s · 距「%s」还差 %d"], stamp.cur or 0, stamp.unit or "", stamp.nextName or "", stamp.nextRemaining or 0))
    end
    d.ladHint:SetText(string.format(L["共 %d 阶进化路线"], #(stamp.tiers or {})))

    for i = 1, 5 do
        local r = d.tierRows[i]
        local td = stamp.tiers and stamp.tiers[i]
        if td then
            r.orb:SetVertexColor(td.done and td.wax[1] or 0.24, td.done and td.wax[2] or 0.21, td.done and td.wax[3] or 0.18, td.done and 0.98 or 0.82)
            r.roman:SetText(td.roman)
            r.roman:SetTextColor(td.done and 1.0 or 0.62, td.done and 0.96 or 0.56, td.done and 0.84 or 0.48)
            r.name:SetText(string.format("%s%s|r  |cFF9E9484(%d %s)|r", td.hex or "|cFFF8D264", td.name, td.target, stamp.unit or ""))
            r.tag:SetText(td.tagline)

            if td.done then
                C.ApplyBox(r, { 0.088, 0.082, 0.066, 0.96 }, { td.border[1], td.border[2], td.border[3], 0.85 }, 1)
                r.status:SetText("|cFF68EB9A★ " .. L["已达成"] .. "|r")
                r.barTrack:Hide()
                r.barFill:Hide()
            elseif td.isCurrentNext then
                C.ApplyBox(r, { 0.095, 0.090, 0.072, 0.96 }, { 0.94, 0.78, 0.34, 0.95 }, 1)
                r.status:SetText(string.format("|cFFF8D264%d / %d (%d%%)|r", stamp.cur or 0, td.target, stamp.pct or 0))
                r.barTrack:Show()
                r.barFill:SetColorTexture(td.border[1], td.border[2], td.border[3], 0.95)
                r.barFill:SetWidth(math.max(2, math.floor(124 * (stamp.pct or 0) / 100)))
                r.barFill:Show()
            else
                C.ApplyBox(r, { 0.055, 0.050, 0.044, 0.86 }, { 0.24, 0.21, 0.17, 0.55 }, 1)
                r.status:SetText("|cFF7A7264" .. td.rankLabel .. "|r")
                r.barTrack:Hide()
                r.barFill:Hide()
            end
            r:Show()
        else
            r:Hide()
        end
    end

    d.srcTxt:SetText(L["数据来源："] .. (stamp.sourceDesc or ""))
    if stamp.unlocked then
        d.equipBtn.label:SetText(stamp.equipped and L["从首页封面卸下"] or L["★ 佩戴至首页封面"])
        d.equipBtn:Show()
        d.shareBtn:Show()
    else
        d.equipBtn:Hide()
        d.shareBtn:Hide()
    end

    d:Show()
    if d.Raise then d:Raise() end
end

AC.ShowStampDetail = ShowStampProgressionDialog

-- ============================================================================
-- VIEW 04: 艾泽浮生录「45 枚多阶人生火漆印章簿 & 酒馆战友 / 猩红通缉令」(Spacious 854 x 600)
-- ============================================================================
function VV.BuildLifeStampsView(parent, ctx, legacyFallbackBuilder)
    local C = GetC()
    local Atlas = AC.AtlasData
    local Stamps = AC.Stamps
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local subMode = "stamps" -- "stamps" | "classic"
    local stampFilter = "all" -- "all" | "fun" | "journey" | "glory" | "wealth_social" | "sprint"
    local stampPage = 1

    local stampsHost = CreateFrame("Frame", nil, v)
    stampsHost:SetPoint("TOPLEFT", 0, 0)
    stampsHost:SetSize(CONTENT_W, CONTENT_H)

    local classicHost = CreateFrame("Frame", nil, v)
    classicHost:SetPoint("TOPLEFT", 0, 0)
    classicHost:SetSize(CONTENT_W, CONTENT_H)
    classicHost:Hide()
    if type(legacyFallbackBuilder) == "function" then
        v.legacyView = legacyFallbackBuilder(classicHost)
    end

    -- Left (518 x 600): 3x3 Spacious 5-Tier Evolving Wax-Seal Life Stamp Book
    local album = C.CreateCard(stampsHost, 518, 600, C.COLORS.borderGold)
    album:SetPoint("TOPLEFT", 0, 0)

    v.albumTitle = album:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.albumTitle:SetPoint("TOPLEFT", 14, -11)
    v.albumTitle:SetTextColor(0.96, 0.82, 0.46)

    v.collectorBadge = album:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.collectorBadge:SetPoint("TOPRIGHT", -14, -12)
    v.collectorBadge:SetTextColor(0.56, 0.88, 0.84)

    -- 6 Compact Theme & Sprint Filter Pills (auto-sized, fits comfortably inside 518px!)
    local sfBtns = {}
    local sfAll = C.CreatePillButton(album, L["全部 45"],  56, 21, function() stampFilter = "all";           stampPage = 1; v:Refresh() end)
    local sfFun = C.CreatePillButton(album, L["生活趣味"], 64, 21, function() stampFilter = "fun";           stampPage = 1; v:Refresh() end)
    local sfJrn = C.CreatePillButton(album, L["山河行旅"], 64, 21, function() stampFilter = "journey";       stampPage = 1; v:Refresh() end)
    local sfGlo = C.CreatePillButton(album, L["沙场荣耀"], 64, 21, function() stampFilter = "glory";         stampPage = 1; v:Refresh() end)
    local sfWlt = C.CreatePillButton(album, L["财富江湖"], 64, 21, function() stampFilter = "wealth_social"; stampPage = 1; v:Refresh() end)
    local sfSpr = C.CreatePillButton(album, L["可冲刺"],   54, 21, function() stampFilter = "sprint";        stampPage = 1; v:Refresh() end)
    sfBtns.all, sfBtns.fun, sfBtns.journey, sfBtns.glory, sfBtns.wealth_social, sfBtns.sprint = sfAll, sfFun, sfJrn, sfGlo, sfWlt, sfSpr
    VV.LayoutPillRow({ sfAll, sfFun, sfJrn, sfGlo, sfWlt, sfSpr }, 14, -34, 5)

    v.sealTiles = {}
    for idx = 1, 9 do
        local col = (idx - 1) % 3
        local row = math.floor((idx - 1) / 3)
        local tl = CreateFrame("Button", nil, album, BackdropTemplateMixin and "BackdropTemplate" or nil)
        tl:SetSize(158, 156)
        tl:SetPoint("TOPLEFT", 14 + col * 166, -64 - row * 164)
        tl:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        C.ApplyBox(tl, { 0.095, 0.080, 0.064, 0.95 }, { 0.44, 0.35, 0.22, 0.78 }, 1)

        tl.rankTag = tl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tl.rankTag:SetPoint("TOPLEFT", 7, -6)
        tl.rankTag:SetTextColor(0.68, 0.62, 0.52)

        tl.worn = tl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tl.worn:SetPoint("TOPRIGHT", -7, -6)
        tl.worn:SetTextColor(0.98, 0.84, 0.46)
        tl.worn:Hide()

        tl.halo = tl:CreateTexture(nil, "BACKGROUND")
        tl.halo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
        tl.halo:SetSize(72, 72)
        tl.halo:SetPoint("TOP", 0, -10)

        tl.wax = tl:CreateTexture(nil, "ARTWORK")
        tl.wax:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")
        tl.wax:SetSize(50, 50)
        tl.wax:SetPoint("TOP", 0, -20)

        tl.ico = tl:CreateTexture(nil, "OVERLAY")
        tl.ico:SetSize(25, 25)
        tl.ico:SetPoint("CENTER", tl.wax, "CENTER", 0, 0)
        tl.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        tl.stars = tl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tl.stars:SetPoint("TOP", tl.wax, "BOTTOM", 0, -3)

        tl.name = tl:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        tl.name:SetPoint("TOP", tl.stars, "BOTTOM", 0, -2)
        tl.name:SetWidth(146)
        tl.name:SetJustifyH("CENTER")
        tl.name:SetWordWrap(false)

        tl.cap = tl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tl.cap:SetPoint("BOTTOM", 0, 16)
        tl.cap:SetWidth(146)
        tl.cap:SetJustifyH("CENTER")
        tl.cap:SetWordWrap(false)

        tl.barTrack = tl:CreateTexture(nil, "ARTWORK")
        tl.barTrack:SetSize(124, 5)
        tl.barTrack:SetPoint("BOTTOM", 0, 7)
        tl.barTrack:SetColorTexture(0.18, 0.16, 0.13, 0.95)
        tl.barFill = tl:CreateTexture(nil, "OVERLAY")
        tl.barFill:SetPoint("LEFT", tl.barTrack, "LEFT", 0, 0)
        tl.barFill:SetHeight(5)
        tl.barFill:SetColorTexture(0.32, 0.88, 0.84, 0.95)

        v.sealTiles[idx] = tl
    end

    local albFoot = album:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    albFoot:SetPoint("BOTTOMLEFT", 14, 12)
    albFoot:SetText(L["左键看全阶进阶档案 · 右键快捷佩戴至首页"])
    albFoot:SetTextColor(0.56, 0.84, 0.80)

    local prevS = C.CreatePillButton(album, "<", 26, 22, function()
        if stampPage > 1 then stampPage = stampPage - 1; v:Refresh() end
    end)
    prevS:SetPoint("BOTTOMRIGHT", -84, 10)
    v.stampPageLbl = album:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.stampPageLbl:SetPoint("BOTTOMRIGHT", -46, 16)
    v.stampPageLbl:SetTextColor(0.92, 0.80, 0.48)
    local nextS = C.CreatePillButton(album, ">", 26, 22, function()
        stampPage = stampPage + 1
        v:Refresh()
    end)
    nextS:SetPoint("BOTTOMRIGHT", -12, 10)

    -- Right Top (324 x 296): Tavern Companions & Reunion Card
    local tavCard = C.CreateCard(stampsHost, 324, 296, C.COLORS.borderGold)
    tavCard:SetPoint("TOPLEFT", 530, 0)

    local tavHead = tavCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tavHead:SetPoint("TOPLEFT", 12, -11)
    tavHead:SetText(L["酒馆同袍 · 副本战友羁绊"])
    tavHead:SetTextColor(0.96, 0.82, 0.46)

    v.tavCount = tavCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.tavCount:SetPoint("TOPRIGHT", -12, -12)
    v.tavCount:SetTextColor(0.58, 0.52, 0.44)

    v.allyHero = CreateFrame("Button", nil, tavCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    v.allyHero:SetPoint("TOPLEFT", 12, -36)
    v.allyHero:SetSize(300, 102)
    C.ApplyBox(v.allyHero, { 0.065, 0.056, 0.048, 0.94 }, { 0.58, 0.46, 0.26, 0.75 }, 1)

    v.allyName = v.allyHero:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.allyName:SetPoint("TOPLEFT", 10, -10)
    v.allyTier = v.allyHero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.allyTier:SetPoint("TOPRIGHT", -10, -12)
    v.allyTier:SetTextColor(0.98, 0.84, 0.46)
    v.allyMeta = v.allyHero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.allyMeta:SetPoint("TOPLEFT", 10, -34)
    v.allyMeta:SetWidth(280)
    v.allyMeta:SetJustifyH("LEFT")
    v.allyMeta:SetTextColor(0.76, 0.70, 0.58)
    v.allyNote = v.allyHero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.allyNote:SetPoint("BOTTOMLEFT", 10, 10)
    v.allyNote:SetWidth(280)
    v.allyNote:SetJustifyH("LEFT")
    v.allyNote:SetWordWrap(false)
    v.allyNote:SetTextColor(0.56, 0.90, 0.86)

    v.allySecond = tavCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.allySecond:SetPoint("TOPLEFT", 14, -150)
    v.allySecond:SetWidth(296)
    v.allySecond:SetJustifyH("LEFT")
    v.allySecond:SetWordWrap(false)
    v.allySecond:SetTextColor(0.76, 0.70, 0.60)

    local reunionBox = CreateFrame("Frame", nil, tavCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    reunionBox:SetPoint("BOTTOMLEFT", 12, 12)
    reunionBox:SetSize(300, 88)
    C.ApplyBox(reunionBox, { 0.06, 0.11, 0.11, 0.92 }, { 0.28, 0.68, 0.64, 0.75 }, 1)
    local rTxt = reunionBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rTxt:SetPoint("TOPLEFT", 10, -10)
    rTxt:SetWidth(280)
    rTxt:SetJustifyH("LEFT")
    rTxt:SetSpacing(4)
    rTxt:SetText(L["|cFFFAE09A跨月老友重逢提醒已开启|r\n再次组队遇到昔日战友时，自动弹窗提醒上次共战的副本与时间！"])
    rTxt:SetTextColor(0.68, 0.94, 0.90)

    -- Right Bottom (324 x 292): Crimson Wanted Poster
    local wantCard = C.CreateCard(stampsHost, 324, 292, { 0.78, 0.28, 0.24, 0.92 })
    wantCard:SetPoint("TOPLEFT", 530, -308)
    C.ApplyBox(wantCard, { 0.125, 0.068, 0.062, 0.96 }, { 0.78, 0.28, 0.24, 0.90 }, 1)

    local wBanner = wantCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    wBanner:SetPoint("TOP", 0, -12)
    wBanner:SetText(L["— 江湖悬赏通缉令 · WANTED —"])
    wBanner:SetTextColor(0.96, 0.58, 0.54)

    v.wantBody = CreateFrame("Button", nil, wantCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    v.wantBody:SetPoint("TOPLEFT", 12, -38)
    v.wantBody:SetSize(300, 152)
    C.ApplyBox(v.wantBody, { 0.065, 0.036, 0.034, 0.94 }, { 0.68, 0.26, 0.24, 0.72 }, 1)

    v.wantTarget = v.wantBody:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.wantTarget:SetPoint("TOPLEFT", 12, -12)
    v.wantTarget:SetWidth(212)
    v.wantTarget:SetJustifyH("LEFT")
    v.wantTarget:SetWordWrap(false)

    v.wantStamp = CreateFrame("Frame", nil, v.wantBody, BackdropTemplateMixin and "BackdropTemplate" or nil)
    v.wantStamp:SetPoint("TOPRIGHT", -10, -10)
    v.wantStamp:SetSize(62, 24)
    C.ApplyBox(v.wantStamp, { 0.36, 0.08, 0.08, 0.90 }, { 0.94, 0.34, 0.32, 0.96 }, 1)
    v.wantStampTxt = v.wantStamp:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.wantStampTxt:SetPoint("CENTER", 0, 0)
    v.wantStampTxt:SetText(L["通缉中"])
    v.wantStampTxt:SetTextColor(1.0, 0.56, 0.54)

    v.wantMeta = v.wantBody:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.wantMeta:SetPoint("TOPLEFT", 12, -40)
    v.wantMeta:SetWidth(276)
    v.wantMeta:SetJustifyH("LEFT")
    v.wantMeta:SetSpacing(3)
    v.wantMeta:SetTextColor(0.84, 0.68, 0.64)

    v.wantNote = v.wantBody:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.wantNote:SetPoint("TOPLEFT", 12, -84)
    v.wantNote:SetWidth(276)
    v.wantNote:SetJustifyH("LEFT")
    v.wantNote:SetSpacing(4)
    v.wantNote:SetTextColor(0.92, 0.80, 0.76)

    v.avengedBar = CreateFrame("Frame", nil, wantCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    v.avengedBar:SetPoint("BOTTOMLEFT", 12, 14)
    v.avengedBar:SetSize(300, 56)
    C.ApplyBox(v.avengedBar, { 0.075, 0.135, 0.095, 0.92 }, { 0.32, 0.78, 0.48, 0.72 }, 1)
    v.avengedTxt = v.avengedBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.avengedTxt:SetPoint("LEFT", 12, 0)
    v.avengedTxt:SetWidth(276)
    v.avengedTxt:SetJustifyH("LEFT")
    v.avengedTxt:SetSpacing(3)
    v.avengedTxt:SetTextColor(0.74, 0.95, 0.80)

    function v:SetSubMode(mode, skipRefresh)
        if mode ~= "stamps" and mode ~= "classic" then mode = "stamps" end
        subMode = mode
        if not skipRefresh then self:Refresh() end
    end

    function v:Refresh()
        stampsHost:SetShown(subMode == "stamps")
        classicHost:SetShown(subMode == "classic")

        if subMode == "classic" then
            if self.legacyView and self.legacyView.Refresh then self.legacyView:Refresh() end
            return
        end

        for fk, fb in pairs(sfBtns) do fb:SetActive(stampFilter == fk) end

        local charKey = ctx.getCharKey()
        local db = select(1, AC.Analytics.GetCharacterDB(charKey))

        local eval = Stamps and Stamps.EvaluateAll and Stamps.EvaluateAll(charKey) or { stamps = {}, unlocked = 0, total = 45, earnedStars = 0, totalStars = 212 }
        local filteredStamps = {}
        for _, s in ipairs(eval.stamps or {}) do
            if stampFilter == "all"
                or (stampFilter == "fun" and s.theme == "fun")
                or (stampFilter == "journey" and s.theme == "journey")
                or (stampFilter == "glory" and s.theme == "glory")
                or (stampFilter == "wealth_social" and (s.theme == "wealth" or s.theme == "social"))
                or (stampFilter == "sprint" and not s.isMaxed) then
                table.insert(filteredStamps, s)
            end
        end
        if stampFilter == "sprint" then
            table.sort(filteredStamps, function(a, b)
                if (a.pct or 0) ~= (b.pct or 0) then return (a.pct or 0) > (b.pct or 0) end
                if (a.tier or 0) ~= (b.tier or 0) then return (a.tier or 0) > (b.tier or 0) end
                return a.id < b.id
            end)
        end
        local maxPages = math.max(1, math.ceil(#filteredStamps / 9))
        if stampPage > maxPages then stampPage = maxPages end

        local cr = eval.collectorRank or { title = L["初入艾泽集邮客"], hex = "|cFFD49664" }
        self.albumTitle:SetText(string.format(L["人生火漆印章簿 · %d / %d 枚"], eval.unlocked or 0, eval.total or 45))
        self.collectorBadge:SetText(string.format("%s★ %d / %d · %s|r", cr.hex or "|cFFF8D264", eval.earnedStars or 0, eval.totalStars or 212, cr.title or ""))
        self.stampPageLbl:SetText(string.format("%d / %d", stampPage, maxPages))

        local startIdx = (stampPage - 1) * 9
        for i = 1, 9 do
            local tl = self.sealTiles[i]
            local s = filteredStamps[startIdx + i]
            if s then
                tl.ico:SetTexture(s.icon)
                tl.stars:SetText(s.starsText or "")
                tl.name:SetText(s.name)
                if s.unlocked then
                    local wc = s.waxRGB or { 0.88, 0.67, 0.24 }
                    local hc = s.haloRGB or wc
                    local bc = s.borderRGB or { 0.58, 0.46, 0.26 }
                    tl.halo:SetVertexColor(hc[1], hc[2], hc[3], s.rank >= 4 and 0.58 or 0.42)
                    tl.halo:Show()
                    tl.wax:SetVertexColor(wc[1], wc[2], wc[3], 0.98)
                    if type(tl.ico.SetDesaturated) == "function" then tl.ico:SetDesaturated(false) end
                    tl.ico:SetAlpha(1.0)
                    tl.rankTag:SetText((s.hex or "|cFFF8D264") .. (s.rankLabel or "") .. "|r")
                    tl.name:SetTextColor(0.98, 0.90, 0.68)
                    if s.equipped then
                        tl.worn:SetText("|cFFF8D264★ " .. L["佩戴"] .. "|r")
                        tl.worn:Show()
                    elseif s.isMaxed then
                        tl.worn:SetText("|cFFFFA242" .. L["满阶"] .. "|r")
                        tl.worn:Show()
                    else
                        tl.worn:Hide()
                    end

                    if s.isMaxed then
                        tl.cap:SetText(string.format("|cFFFFB866%d %s · %s|r", s.cur or 0, s.unit or "", L["传世圆满"]))
                        tl.barTrack:Show()
                        tl.barFill:SetColorTexture(1.0, 0.68, 0.24, 0.96)
                        tl.barFill:SetWidth(124)
                        tl.barFill:Show()
                    else
                        tl.cap:SetText(string.format("%d / %d %s", s.cur or 0, s.target or 1, s.unit or ""))
                        tl.cap:SetTextColor(0.80, 0.74, 0.62)
                        tl.barTrack:Show()
                        tl.barFill:SetColorTexture(bc[1], bc[2], bc[3], 0.95)
                        tl.barFill:SetWidth(math.max(3, math.floor(124 * (s.pct or 0) / 100)))
                        tl.barFill:Show()
                    end
                    tl:SetBackdropBorderColor(s.equipped and 0.98 or bc[1], s.equipped and 0.84 or bc[2], s.equipped and 0.36 or bc[3], s.equipped and 1.0 or 0.82)
                else
                    tl.halo:Hide()
                    tl.wax:SetVertexColor(0.22, 0.19, 0.16, 0.88)
                    if type(tl.ico.SetDesaturated) == "function" then tl.ico:SetDesaturated(true) end
                    tl.ico:SetAlpha(0.35)
                    tl.rankTag:SetText("|cFF706658" .. (s.series or "") .. "|r")
                    tl.name:SetTextColor(0.56, 0.50, 0.42)
                    tl.cap:SetText(string.format("%d / %d %s", s.cur or 0, s.target or 1, s.unit or ""))
                    tl.cap:SetTextColor(0.52, 0.47, 0.40)
                    tl.barTrack:Show()
                    tl.barFill:SetColorTexture(0.32, 0.84, 0.80, 0.88)
                    tl.barFill:SetWidth(math.max(2, math.floor(124 * (s.pct or 0) / 100)))
                    tl.barFill:Show()
                    tl.worn:Hide()
                    tl:SetBackdropBorderColor(0.28, 0.24, 0.19, 0.60)
                end

                local sRef = s
                tl:SetScript("OnClick", function(_, mouseBtn)
                    if mouseBtn == "RightButton" then
                        if not sRef.unlocked then
                            AC.Print(string.format(L["「%s」尚未启封（当前 %d / %d %s）。"], sRef.name, sRef.cur, sRef.target, sRef.unit))
                            return
                        end
                        local eq = Stamps.ToggleEquip(charKey, sRef.id)
                        AC.Print(eq and string.format(L["已将「%s」火漆印章佩戴至首页封面！"], sRef.name)
                            or string.format(L["已从首页封面卸下「%s」印章。"], sRef.name))
                        v:Refresh()
                        return
                    end
                    ShowStampProgressionDialog(sRef, charKey, function() v:Refresh() end)
                end)
                tl:SetScript("OnEnter", function(self)
                    if GameTooltip then
                        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                        GameTooltip:SetText(string.format("%s · %s (%s)", sRef.name, sRef.rankLabel or "", sRef.series or ""), 0.98, 0.84, 0.46)
                        GameTooltip:AddLine(sRef.starsText .. "  " .. sRef.tagline, 0.88, 0.82, 0.72, true)
                        if sRef.isMaxed then
                            GameTooltip:AddLine(string.format(L["实绩：%d %s · 已臻满阶传世！"], sRef.cur, sRef.unit), 1.0, 0.72, 0.30)
                        else
                            GameTooltip:AddLine(string.format(L["当前 %d / %d %s · 下一阶「%s」（还差 %d）"],
                                sRef.cur, sRef.target, sRef.unit, sRef.nextName or "", sRef.nextRemaining or 0), 0.50, 0.92, 0.86)
                        end
                        GameTooltip:AddLine(L["左键查看全阶进阶档案 · 右键快捷佩戴至首页"], 0.96, 0.84, 0.50)
                        GameTooltip:Show()
                    end
                end)
                tl:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
                tl:Show()
            else
                tl:Hide()
            end
        end

        local allies = {}
        for pname, rec in pairs((db and db.partyTime) or {}) do
            local runs = rec.runs and #rec.runs or (rec.encounters or 1)
            table.insert(allies, {
                name = pname,
                className = rec.className or "",
                classToken = rec.classToken or "",
                runs = runs,
                lastAt = rec.lastAt or 0,
                lastDungeon = rec.lastDungeon or rec.lastZone or "",
                note = rec.note or "",
            })
        end
        table.sort(allies, function(a, b)
            if a.runs ~= b.runs then return a.runs > b.runs end
            return a.lastAt > b.lastAt
        end)
        self.tavCount:SetText(string.format(L["%d 位同袍 >"], #allies))
        if allies[1] then
            local a1 = allies[1]
            local cr, cg, cb = AC.GetClassColorRGB(a1.classToken)
            self.allyName:SetText(a1.name)
            self.allyName:SetTextColor(cr, cg, cb)
            self.allyTier:SetText(string.format(L["同行 ×%d"], a1.runs))
            self.allyMeta:SetText(string.format("%s · %s · %s", a1.className, a1.lastDungeon ~= "" and a1.lastDungeon or L["艾泽拉斯"], FormatShortDate(a1.lastAt)))
            self.allyNote:SetText(a1.note ~= "" and ("“" .. a1.note .. "”") or L["点击查看完整战友共战档案 >"])
            self.allyHero:SetScript("OnClick", function()
                if AC.Drill then AC.Drill.Push("companion_dossier", { allyName = a1.name }, a1.name) end
            end)
        else
            self.allyName:SetText(L["酒馆虚位以待"])
            self.allyName:SetTextColor(0.86, 0.78, 0.62)
            self.allyTier:SetText("")
            self.allyMeta:SetText(L["下次组队下本将自动建立同袍羁绊档案"])
            self.allyNote:SetText(L["支持跨角色、跨月重逢自动提醒"])
            self.allyHero:SetScript("OnClick", nil)
        end
        if allies[2] then
            self.allySecond:SetText(string.format(L["更多同袍：%s（×%d）%s"], allies[2].name, allies[2].runs, allies[3] and (" · " .. allies[3].name) or ""))
        else
            self.allySecond:SetText(L["输入 /ft allies 可随时查看全部副本同袍"])
        end

        local activeRivals, avengedRivals = {}, {}
        for _, rv in pairs((db and db.rivals) or {}) do
            if (rv.deaths or 0) > (rv.kills or 0) or rv.manual then
                table.insert(activeRivals, rv)
            elseif (rv.kills or 0) > 0 then
                table.insert(avengedRivals, rv)
            else
                table.insert(activeRivals, rv)
            end
        end
        table.sort(activeRivals, function(a, b) return (a.deaths or 0) > (b.deaths or 0) end)
        local topR = activeRivals[1]
        if topR then
            local cr, cg, cb = AC.GetClassColorRGB(topR.classToken)
            self.wantTarget:SetText(topR.name or "")
            self.wantTarget:SetTextColor(cr, cg, cb)
            self.wantStamp:Show()
            self.wantMeta:SetText(string.format(L["%s · 战绩 %d胜 %d负\n事发地：%s"],
                topR.className or L["敌对玩家"], topR.kills or 0, topR.deaths or 0, topR.lastZone or L["艾泽拉斯"]))
            self.wantNote:SetText((topR.note and topR.note ~= "") and ("“" .. topR.note .. "”") or L["点击查看完整江湖恩怨与雷达设置 >"])
            self.wantBody:SetScript("OnClick", function()
                if AC.Drill then AC.Drill.Push("rival_dossier", { rivalName = topR.name }, topR.name) end
            end)
        else
            self.wantTarget:SetText(L["江湖暂且太平"])
            self.wantTarget:SetTextColor(0.86, 0.72, 0.68)
            self.wantStamp:Hide()
            self.wantMeta:SetText(L["野外 PvP 遭遇偷袭或手记宿敌后自动上榜"])
            self.wantNote:SetText(L["再次在野外遇到悬赏目标将触发全屏红光预警！"])
            self.wantBody:SetScript("OnClick", nil)
        end

        if avengedRivals[1] then
            self.avengedTxt:SetText(string.format(L["[已雪耻] %s（%d胜 %d负）"], avengedRivals[1].name or "", avengedRivals[1].kills or 0, avengedRivals[1].deaths or 0))
        else
            self.avengedTxt:SetText(L["[快意恩仇] 成功反杀悬赏宿敌将在此盖上翠绿雪耻章"])
        end
    end

    return v
end

-- ============================================================================
