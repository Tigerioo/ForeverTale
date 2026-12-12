-- ForeverTale: View 01 — Hero Codex 3D Living Cover + Warband Quick-Switch Roster (行者小传)

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local VV = AC.VisualViews
local CONTENT_W = VV.CONTENT_W
local CONTENT_H = VV.CONTENT_H
local ClearPool = VV.ClearPool

local ROSTER_H = 60
local BODY_TOP = -(ROSTER_H + 8)       -- -68
local BODY_H   = CONTENT_H - ROSTER_H - 8 -- 532
local MAX_VISIBLE_CARDS = 5

local function GetC()
    return AC.Charts
end

local function FormatCompactGold(copper)
    local c = tonumber(copper) or 0
    if c >= 10000 then
        local g = math.floor(c / 10000)
        if g >= 10000 then
            return string.format("%.1f万金", g / 10000)
        end
        return string.format("%d金", g)
    elseif c >= 100 then
        return string.format("%d银", math.floor(c / 100))
    end
    return string.format("%d铜", math.floor(c))
end

local function FormatCompactGoldEN(copper)
    local c = tonumber(copper) or 0
    if c >= 10000 then
        return string.format("%dg", math.floor(c / 10000))
    elseif c >= 100 then
        return string.format("%ds", math.floor(c / 100))
    end
    return string.format("%dc", math.floor(c))
end

local function FormatRosterGold(copper)
    if AC.IsEnglish and AC.IsEnglish() then
        return FormatCompactGoldEN(copper)
    end
    return FormatCompactGold(copper)
end

-- ============================================================================
-- VIEW 01: 首页「行者小传 · 战团角色速切 + 活体 3D 手账封面」(854 x 600)
-- ============================================================================
function VV.BuildHeroCodexView(parent, ctx)
    local C = GetC()
    local Atlas = AC.AtlasData
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- ========================================================================
    -- TOP FULL-WIDTH WARBAND QUICK-SWITCH ROSTER STRIP (854 x 60)
    -- Displays up to 5 character cards side-by-side; wheel/arrows page >5 alts!
    -- ========================================================================
    local rosterStrip = CreateFrame("Frame", nil, v)
    rosterStrip:SetSize(CONTENT_W, ROSTER_H)
    rosterStrip:SetPoint("TOPLEFT", 0, 0)
    C.ApplyBox(rosterStrip, { 0.068, 0.058, 0.048, 0.98 }, C.COLORS.borderSubtle, 1, { role = "card", keepDark = true })
    if type(rosterStrip.EnableMouseWheel) == "function" then
        rosterStrip:EnableMouseWheel(true)
    end
    v.rosterStrip = rosterStrip
    v.rosterCards = {}
    v._rosterOffset = 0
    v._rosterChars = {}

    local prevRosterBtn = C.CreatePillButton(rosterStrip, "<", 20, 48, function()
        if v._rosterOffset > 0 then
            v._rosterOffset = v._rosterOffset - 1
            if v.RefreshRosterStrip then v:RefreshRosterStrip(ctx.getCharKey()) end
        end
    end)
    prevRosterBtn:SetSize(20, 48)
    prevRosterBtn:SetPoint("LEFT", 5, 0)
    prevRosterBtn:Hide()
    v.prevRosterBtn = prevRosterBtn

    local nextRosterBtn = C.CreatePillButton(rosterStrip, ">", 20, 48, function()
        local maxOff = math.max(0, #(v._rosterChars or {}) - MAX_VISIBLE_CARDS)
        if v._rosterOffset < maxOff then
            v._rosterOffset = v._rosterOffset + 1
            if v.RefreshRosterStrip then v:RefreshRosterStrip(ctx.getCharKey()) end
        end
    end)
    nextRosterBtn:SetSize(20, 48)
    nextRosterBtn:SetPoint("RIGHT", -5, 0)
    nextRosterBtn:Hide()
    v.nextRosterBtn = nextRosterBtn

    -- Compact Warband Summary Pill on the right when < 5 characters (balances strip nicely!)
    local wbMini = CreateFrame("Button", nil, rosterStrip)
    wbMini:SetSize(166, 48)
    wbMini:SetPoint("RIGHT", -7, 0)
    C.ApplyBox(wbMini, { 0.088, 0.076, 0.060, 0.90 }, { 0.44, 0.35, 0.22, 0.65 }, 1, { keepDark = true })
    wbMini.title = wbMini:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    wbMini.title:SetPoint("TOPLEFT", 10, -8)
    wbMini.title:SetTextColor(0.96, 0.82, 0.46)
    wbMini.sub = wbMini:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    wbMini.sub:SetPoint("BOTTOMLEFT", 10, 8)
    wbMini.sub:SetWidth(146)
    wbMini.sub:SetJustifyH("LEFT")
    wbMini.sub:SetWordWrap(false)
    wbMini.sub:SetTextColor(0.70, 0.64, 0.54)
    wbMini:SetScript("OnEnter", function(s) s:SetBackdropBorderColor(0.96, 0.80, 0.36, 0.95) end)
    wbMini:SetScript("OnLeave", function(s) s:SetBackdropBorderColor(0.44, 0.35, 0.22, 0.65) end)
    wbMini:SetScript("OnClick", function()
        if AC.OpenTab then AC.OpenTab("family") end
    end)
    wbMini:Hide()
    v.wbMini = wbMini

    rosterStrip:SetScript("OnMouseWheel", function(_, delta)
        local maxOff = math.max(0, #(v._rosterChars or {}) - MAX_VISIBLE_CARDS)
        if maxOff <= 0 then return end
        local step = (delta and delta > 0) and -1 or 1
        local nextOff = math.max(0, math.min(maxOff, (v._rosterOffset or 0) + step))
        if nextOff ~= v._rosterOffset then
            v._rosterOffset = nextOff
            if v.RefreshRosterStrip then v:RefreshRosterStrip(ctx.getCharKey()) end
        end
    end)

    -- ========================================================================
    -- LEFT COLUMN (278 x 532): Illuminated Museum 3D Character Pedestal
    -- ========================================================================
    local ped = CreateFrame("Frame", nil, v)
    ped:SetSize(278, BODY_H)
    ped:SetPoint("TOPLEFT", 0, BODY_TOP)
    ped._keepDarkStage = true
    C.ApplyBox(ped, { 0.068, 0.058, 0.048, 0.99 }, C.COLORS.borderGold, 1, { role = "hero", keepDark = true, grain = true })
    C.AddGoldCorners(ped, 12, 1)

    v.classPill = ped:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(v.classPill, "Caption") end
    v.classPill:SetPoint("TOPLEFT", 12, -10)
    v.classPill:SetWidth(166)
    v.classPill:SetJustifyH("LEFT")
    v.classPill:SetWordWrap(false)
    v.classPill:SetTextColor(0.96, 0.82, 0.46)

    local rotHint = ped:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(rotHint, "Micro") end
    rotHint:SetPoint("TOPRIGHT", -12, -10)
    rotHint:SetText(L["拖动旋转"])
    rotHint:SetTextColor(0.68, 0.62, 0.52)
    v.rotHint = rotHint

    local stageFrame = CreateFrame("Frame", nil, ped)
    stageFrame:SetSize(268, 314)
    stageFrame:SetPoint("TOP", 0, -25)
    stageFrame._keepDarkStage = true
    if type(stageFrame.SetClipsChildren) == "function" then stageFrame:SetClipsChildren(true) end

    v.heroModel = VV.CreateRotatableModel(stageFrame, 264, 310, "PlayerModel")
    v.heroModel:SetPoint("CENTER", 0, 0)
    VV.DecorateModelStage(stageFrame, v.heroModel, { withBottomScrim = true, scrimHeight = 42, floorOffset = 8 })

    -- Upgraded Offline Alt Showcase Panel (shown when viewing an offline alt instead of empty void!)
    local offlinePanel = CreateFrame("Frame", nil, stageFrame)
    offlinePanel:SetAllPoints(stageFrame)
    offlinePanel:Hide()
    offlinePanel.glow = offlinePanel:CreateTexture(nil, "BACKGROUND")
    offlinePanel.glow:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
    offlinePanel.glow:SetSize(148, 148)
    offlinePanel.glow:SetPoint("TOP", 0, -24)
    if type(offlinePanel.glow.SetBlendMode) == "function" then offlinePanel.glow:SetBlendMode("ADD") end
    offlinePanel.ring = offlinePanel:CreateTexture(nil, "OVERLAY")
    offlinePanel.ring:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")
    offlinePanel.ring:SetSize(84, 84)
    offlinePanel.ring:SetPoint("TOP", 0, -56)
    offlinePanel.crest = offlinePanel:CreateTexture(nil, "ARTWORK")
    offlinePanel.crest:SetSize(56, 56)
    offlinePanel.crest:SetPoint("CENTER", offlinePanel.ring, "CENTER", 0, 0)
    if AC.Surface and AC.Surface.ApplyCircleMask then
        AC.Surface.ApplyCircleMask(offlinePanel, offlinePanel.crest)
    end
    offlinePanel.badge = offlinePanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    offlinePanel.badge:SetPoint("TOP", offlinePanel.ring, "BOTTOM", 0, -10)
    offlinePanel.badge:SetTextColor(0.76, 0.70, 0.58)
    offlinePanel.summary = offlinePanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    offlinePanel.summary:SetPoint("TOP", offlinePanel.badge, "BOTTOM", 0, -10)
    offlinePanel.summary:SetWidth(232)
    offlinePanel.summary:SetJustifyH("CENTER")
    offlinePanel.summary:SetSpacing(4)
    offlinePanel.summary:SetTextColor(0.88, 0.84, 0.74)
    offlinePanel.inspectBtn = C.CreatePillButton(offlinePanel, L["巡检全身装备与 CD >"], 172, 24, function()
        local ck = ctx.getCharKey()
        local ov = AC.Analytics and AC.Analytics.GetOverview and AC.Analytics.GetOverview(ck)
        local nm = (ov and ov.meta and ov.meta.name) or L["战团档案"]
        if AC.Drill then
            AC.Drill.Push("alt_inspector", { charKey = ck }, nm)
        end
    end)
    offlinePanel.inspectBtn:SetPoint("BOTTOM", 0, 26)
    v.offlinePanel = offlinePanel

    v.heroName = ped:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(v.heroName, "Title") end
    v.heroName:SetPoint("TOP", stageFrame, "BOTTOM", 0, -2)
    v.heroName:SetTextColor(0.98, 0.90, 0.66)

    v.heroEpithet = ped:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(v.heroEpithet, "Caption") end
    v.heroEpithet:SetPoint("TOP", v.heroName, "BOTTOM", 0, -3)
    v.heroEpithet:SetWidth(256)
    v.heroEpithet:SetJustifyH("CENTER")
    v.heroEpithet:SetWordWrap(false)
    v.heroEpithet:SetTextColor(0.92, 0.76, 0.42)

    local sealLbl = ped:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(sealLbl, "Micro") end
    sealLbl:SetPoint("TOP", v.heroEpithet, "BOTTOM", 0, -7)
    sealLbl:SetText(L["佩戴印章"])
    sealLbl:SetTextColor(0.62, 0.56, 0.46)

    -- 3 Hardware-Circular-Masked Wearable Wax-Seal Medallion Slots (82 x 74 each!)
    v.coverSeals = {}
    for i = 1, 3 do
        local sb = CreateFrame("Button", nil, ped)
        sb:SetSize(82, 74)
        sb:SetPoint("TOPLEFT", 11 + (i - 1) * 87, -403)
        C.ApplyBox(sb, { 0.105, 0.090, 0.072, 0.96 }, { 0.48, 0.38, 0.22, 0.78 }, 1, { keepDark = true })
        if AC.Motion and AC.Motion.AttachHoverGlow then AC.Motion.AttachHoverGlow(sb, 1.0, 0.88, 0.46, 0.16) end

        if AC.Surface and AC.Surface.CreateMedallion then
            sb.med = AC.Surface.CreateMedallion(sb, 38, { withHalo = true })
            sb.med:SetPoint("TOP", 0, -4)
            sb.ring = sb.med.ring
            sb.ico  = sb.med.icon
        else
            sb.ring = sb:CreateTexture(nil, "OVERLAY")
            sb.ring:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")
            sb.ring:SetSize(36, 36)
            sb.ring:SetPoint("TOP", 0, -4)
            sb.ico = sb:CreateTexture(nil, "ARTWORK")
            sb.ico:SetSize(24, 24)
            sb.ico:SetPoint("CENTER", sb.ring, "CENTER", 0, 0)
            sb.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end

        if AC.Surface and AC.Surface.CreateStarRow then
            sb.starRow = AC.Surface.CreateStarRow(sb, 5, 9, 1)
            sb.starRow:SetPoint("TOP", sb.med or sb.ring, "BOTTOM", 0, -2)
        end
        sb.stars = sb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sb.stars:SetPoint("TOP", sb.med or sb.ring, "BOTTOM", 0, -1)
        if sb.starRow then sb.stars:Hide() end

        sb.txt = sb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(sb.txt, "Micro") end
        sb.txt:SetPoint("BOTTOM", 0, 4)
        sb.txt:SetWidth(78)
        sb.txt:SetJustifyH("CENTER")
        sb.txt:SetWordWrap(false)
        sb.txt:SetTextColor(0.94, 0.86, 0.68)

        sb:SetScript("OnClick", function(self)
            if self._stamp and AC.ShowStampDetail then
                AC.ShowStampDetail(self._stamp, ctx.getCharKey(), function() v:Refresh(false, true) end)
            elseif AC.OpenTab then
                AC.OpenTab("achievements", "stamps")
            end
        end)
        sb:SetScript("OnEnter", function(self)
            self:SetBackdropBorderColor(0.98, 0.82, 0.40, 1)
            if AC.Motion and AC.Motion.SetHoverState then AC.Motion.SetHoverState(self, true) end
            if GameTooltip and self._stamp then
                local st = self._stamp
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(string.format("%s · %s", st.name, st.rankLabel or ""), 0.98, 0.84, 0.46)
                GameTooltip:AddLine((st.starsText or "") .. "  " .. (st.tagline or ""), 0.85, 0.82, 0.75, true)
                GameTooltip:AddLine(string.format("%d %s", st.cur or 0, st.unit or ""), 0.48, 0.90, 0.84)
                GameTooltip:AddLine(L["点击查看全阶进阶档案与更换佩戴"], 0.62, 0.58, 0.50)
                GameTooltip:Show()
            end
        end)
        sb:SetScript("OnLeave", function(self)
            local bc = self._borderRGB or { 0.48, 0.38, 0.22 }
            self:SetBackdropBorderColor(bc[1], bc[2], bc[3], 0.82)
            if AC.Motion and AC.Motion.SetHoverState then AC.Motion.SetHoverState(self, false) end
            if GameTooltip then GameTooltip:Hide() end
        end)
        v.coverSeals[i] = sb
    end

    local microDiv = ped:CreateTexture(nil, "ARTWORK")
    microDiv:SetPoint("BOTTOMLEFT", 14, 38)
    microDiv:SetPoint("BOTTOMRIGHT", -14, 38)
    microDiv:SetHeight(1)
    microDiv:SetColorTexture(0.56, 0.44, 0.24, 0.42)

    v.microStats = ped:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(v.microStats, "Micro") end
    v.microStats:SetPoint("BOTTOM", 0, 12)
    v.microStats:SetWidth(258)
    v.microStats:SetJustifyH("CENTER")
    v.microStats:SetWordWrap(false)
    v.microStats:SetTextColor(0.86, 0.78, 0.62)

    -- ========================================================================
    -- RIGHT COLUMN (564 x 532 exact: 132 + 8 + 194 + 8 + 34 + 8 + 148 = 532!)
    -- ========================================================================
    -- Right Top (564 x 132): Auto-Narrated Living Travel Scroll + Latest Note
    local storyCard = CreateFrame("Frame", nil, v)
    storyCard:SetSize(564, 132)
    storyCard:SetPoint("TOPLEFT", 290, BODY_TOP)
    C.ApplyBox(storyCard, { 0.125, 0.104, 0.078, 0.98 }, C.COLORS.borderGold, 1)

    local storyTitle = storyCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    storyTitle:SetPoint("TOPLEFT", 14, -9)
    storyTitle:SetText(L["今日旅途手记 · 活体编年史"])
    storyTitle:SetTextColor(0.96, 0.82, 0.46)

    local storySub = storyCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    storySub:SetPoint("TOPRIGHT", -14, -10)
    storySub:SetText((type(date) == "function") and date("%Y-%m-%d") or "")
    storySub:SetTextColor(0.58, 0.52, 0.44)

    v.storyText = storyCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    v.storyText:SetPoint("TOPLEFT", 14, -29)
    v.storyText:SetSize(536, 58)
    v.storyText:SetJustifyV("TOP")
    local readStory = CreateFrame("Frame", nil, storyCard)
    readStory:SetPoint("TOPLEFT", 14, -29)
    readStory:SetSize(536, 58)
    readStory:EnableMouse(true)
    readStory:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(v.storyText:GetText() or "", 0.96, 0.89, 0.76, 1, true)
        GameTooltip:Show()
    end)
    readStory:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    v.storyText:SetJustifyH("LEFT")
    v.storyText:SetSpacing(3)
    v.storyText:SetTextColor(0.93, 0.88, 0.77)

    local noteBar = CreateFrame("Button", nil, storyCard)
    noteBar:SetScript("OnClick", function()
        AC.Drill.Push("chronicle_archive", { filter = "note" }, L["完整编年史档案"])
    end)
    noteBar:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(0.88, 0.72, 0.44, 1)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["随笔档案 >"])
        GameTooltip:AddLine(v.latestNote:GetText() or "", 0.96, 0.89, 0.76, true)
        GameTooltip:Show()
    end)
    noteBar:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.36, 0.28, 0.18, 0.65)
        if GameTooltip then GameTooltip:Hide() end
    end)
    noteBar:SetPoint("BOTTOMLEFT", 12, 8)
    noteBar:SetSize(540, 30)
    C.ApplyBox(noteBar, { 0.055, 0.048, 0.040, 0.92 }, { 0.36, 0.28, 0.18, 0.65 }, 1)

    local noteAccent = noteBar:CreateTexture(nil, "OVERLAY")
    noteAccent:SetPoint("TOPLEFT", 1, -1)
    noteAccent:SetPoint("BOTTOMLEFT", 1, 1)
    noteAccent:SetWidth(3)
    noteAccent:SetColorTexture(0.86, 0.66, 0.28, 0.95)

    v.latestNote = noteBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.latestNote:SetPoint("LEFT", 12, 0)
    v.latestNote:SetWidth(384)
    v.latestNote:SetJustifyH("LEFT")
    v.latestNote:SetWordWrap(false)
    v.latestNote:SetTextColor(0.80, 0.73, 0.60)

    local exportBtn = C.CreatePillButton(noteBar, L["★ 纪念手账"], 98, 22, function()
        if AC.ShowPoster then AC.ShowPoster(ctx.getCharKey()) end
    end, true)
    exportBtn:SetPoint("RIGHT", -6, 0)

    -- Right Middle (564 x 194): Lv.1 -> Lv.60 Horizontal Illustrated Adventure Scroll
    local ribCard = C.CreateCard(v, 564, 194, C.COLORS.borderSubtle)
    ribCard:SetPoint("TOPLEFT", 290, BODY_TOP - 140)

    local ribTitle = ribCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ribTitle:SetPoint("TOPLEFT", 14, -9)
    ribTitle:SetText(L["Lv.1 -> Lv.60 史诗成长长卷轴"])
    ribTitle:SetTextColor(0.94, 0.80, 0.46)

    local ribHint = ribCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ribHint:SetPoint("TOPRIGHT", -14, -10)
    ribHint:SetText(L["点击节点查看快照"])
    ribHint:SetTextColor(0.50, 0.88, 0.84)

    v.ribbonStage = CreateFrame("Frame", nil, ribCard)
    v.ribbonStage:SetPoint("TOPLEFT", 14, -28)
    v.ribbonStage:SetSize(536, 122)
    v.ribbonLines = {}
    v.ribbonNodes = {}

    v.nowCallout = v.ribbonStage:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    v.nowCallout:SetPoint("TOP", 0, -1)
    v.nowCallout:SetTextColor(0.98, 0.88, 0.56)

    v.tickLeft = CreateFrame("Button", nil, ribCard)
    v.tickLeft:SetSize(262, 28)
    v.tickLeft:SetPoint("BOTTOMLEFT", 14, 8)
    C.ApplyBox(v.tickLeft, { 0.075, 0.066, 0.056, 0.94 }, { 0.36, 0.29, 0.19, 0.72 }, 1)
    v.tickLeftTxt = v.tickLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.tickLeftTxt:SetPoint("LEFT", 10, 0)
    v.tickLeftTxt:SetWidth(242)
    v.tickLeftTxt:SetJustifyH("LEFT")
    v.tickLeftTxt:SetWordWrap(false)
    v.tickLeft:SetScript("OnClick", function()
        if AC.Drill then AC.Drill.Push("chronicle_archive", {}, L["完整编年史档案"]) end
    end)

    v.tickRight = CreateFrame("Button", nil, ribCard)
    v.tickRight:SetSize(262, 28)
    v.tickRight:SetPoint("BOTTOMRIGHT", -14, 8)
    C.ApplyBox(v.tickRight, { 0.062, 0.095, 0.092, 0.94 }, { 0.26, 0.58, 0.55, 0.78 }, 1)
    v.tickRightTxt = v.tickRight:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.tickRightTxt:SetPoint("LEFT", 10, 0)
    v.tickRightTxt:SetWidth(242)
    v.tickRightTxt:SetJustifyH("LEFT")
    v.tickRightTxt:SetWordWrap(false)
    v.tickRight:SetScript("OnClick", function()
        if AC.OpenTab then AC.OpenTab("journey") end
    end)

    -- Context-Aware "Next Best Action" 1-Line Clickable Bar (564 x 34)
    local naBar = CreateFrame("Button", nil, v)
    naBar:SetSize(564, 34)
    naBar:SetPoint("TOPLEFT", 290, BODY_TOP - 342)
    if type(naBar.RegisterForClicks) == "function" then
        naBar:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    end
    C.ApplyBox(naBar, { 0.068, 0.102, 0.098, 0.96 }, { 0.32, 0.74, 0.68, 0.88 }, 1)

    naBar.stripe = naBar:CreateTexture(nil, "OVERLAY")
    naBar.stripe:SetPoint("TOPLEFT", 1, -1)
    naBar.stripe:SetPoint("BOTTOMLEFT", 1, 1)
    naBar.stripe:SetWidth(3)
    naBar.stripe:SetColorTexture(0.36, 0.92, 0.84, 0.98)

    naBar.pill = CreateFrame("Frame", nil, naBar)
    naBar.pill:SetSize(68, 20)
    naBar.pill:SetPoint("LEFT", 10, 0)
    C.ApplyBox(naBar.pill, { 0.10, 0.18, 0.17, 0.96 }, { 0.34, 0.78, 0.72, 0.90 }, 1)
    naBar.pillTxt = naBar.pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    naBar.pillTxt:SetPoint("CENTER", 0, 0)
    naBar.pillTxt:SetTextColor(0.52, 0.96, 0.88)

    naBar.title = naBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    naBar.title:SetPoint("LEFT", 86, 0)
    naBar.title:SetWidth(374)
    naBar.title:SetJustifyH("LEFT")
    naBar.title:SetWordWrap(false)
    naBar.title:SetTextColor(0.96, 0.92, 0.80)

    naBar.cta = naBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    naBar.cta:SetPoint("RIGHT", -12, 0)
    naBar.cta:SetJustifyH("RIGHT")
    naBar.cta:SetTextColor(0.46, 0.94, 0.86)

    naBar:SetScript("OnEnter", function(self)
        local rec = self._rec
        self:SetBackdropBorderColor(0.98, 0.82, 0.38, 1.0)
        if GameTooltip and rec then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("★ " .. (rec.badge or L["下一步建议"]) .. " · " .. (rec.title or ""), 0.98, 0.86, 0.48)
            if rec.detail and rec.detail ~= "" then
                GameTooltip:AddLine(rec.detail, 0.86, 0.82, 0.74, true)
            end
            if rec.canNav then
                GameTooltip:AddLine(L["左键：立即开启道路导航 | 右键：打开详情档案"], 0.46, 0.94, 0.64)
            else
                GameTooltip:AddLine(L["左键：立即前往查看详情"], 0.46, 0.94, 0.86)
            end
            GameTooltip:Show()
        end
    end)
    naBar:SetScript("OnLeave", function(self)
        local isTeal = (self._rec and self._rec.accent == "teal")
        if isTeal then
            self:SetBackdropBorderColor(0.32, 0.74, 0.68, 0.88)
        else
            self:SetBackdropBorderColor(0.76, 0.60, 0.26, 0.90)
        end
        if GameTooltip then GameTooltip:Hide() end
    end)
    naBar:SetScript("OnClick", function(self, btn)
        if self._rec and AC.NextAction and AC.NextAction.Execute then
            AC.NextAction.Execute(self._rec, btn == "RightButton")
        end
    end)
    v.nextActionBar = naBar
    v.archiveBtn = C.CreatePillButton(v, L["完整编年史档案"], 278, 34, function()
        AC.Drill.Push("chronicle_archive", {}, L["完整编年史档案"])
    end)
    v.archiveBtn:SetPoint("TOPLEFT", 290, BODY_TOP - 342)
    v.sourceBtn = C.CreatePillButton(v, L["数据来源"], 278, 34, AC.ShowSources)
    v.sourceBtn:SetPoint("TOPLEFT", 576, BODY_TOP - 342)

    -- Right Bottom (564 x 148): 3 Spacious Medallion Doors (180 x 148 each!)
    v.doors = {}
    local doorSpecs = {
        { title = "人生火漆印章", go = "印章簿 >",   tab = "achievements", sub = "stamps", accent = { 0.94, 0.78, 0.42 } },
        { title = "双大陆探索",   go = "地图册 >",   tab = "journey",      sub = "atlas",  accent = { 0.48, 0.90, 0.86 } },
        { title = "时光试衣镜",   go = "装备快照 >", tab = "armory",       sub = "mirror", accent = { 0.58, 0.78, 1.00 } },
    }
    for i, ds in ipairs(doorSpecs) do
        local dc = CreateFrame("Button", nil, v)
        dc:SetSize(180, 148)
        dc:SetPoint("TOPLEFT", 290 + (i - 1) * 192, BODY_TOP - 384)
        C.ApplyBox(dc, { 0.095, 0.082, 0.068, 0.96 }, { 0.44, 0.35, 0.22, 0.80 }, 1)

        dc.head = dc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        dc.head:SetPoint("TOPLEFT", 12, -10)
        dc.head:SetWidth(138)
        dc.head:SetJustifyH("LEFT")
        dc.head:SetWordWrap(false)
        dc.head:SetText(L[ds.title])
        dc.head:SetTextColor(ds.accent[1], ds.accent[2], ds.accent[3])

        dc.go = dc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dc.go:SetPoint("TOPRIGHT", -10, -11)
        dc.go:SetText(">")
        dc.go:SetTextColor(0.58, 0.52, 0.44)

        dc.big = dc:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        dc.big:SetPoint("TOPLEFT", 12, -40)
        AC.Theme.ApplyFont(dc.big, "Display", "textPrimary")
        dc.big:SetWidth(156)
        dc.big:SetJustifyH("LEFT")
        dc.big:SetWordWrap(false)
        local track = dc:CreateTexture(nil, "ARTWORK")
        track:SetPoint("TOPLEFT", 12, -70)
        track:SetSize(156, 3)
        track:SetColorTexture(0.65, 0.65, 0.65, 0.2)
        local fill = dc:CreateTexture(nil, "OVERLAY")
        fill:SetPoint("TOPLEFT", track)
        fill:SetColorTexture(ds.accent[1], ds.accent[2], ds.accent[3], 0.85)
        function dc:SetProgress(n, total)
            local ratio = total and total > 0 and math.min(1, (n or 0) / total) or 0
            fill:SetSize(math.max(1, 156 * ratio), 3)
            fill:SetShown(ratio > 0)
        end

        dc.mid = dc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dc.mid:SetPoint("TOPLEFT", 12, -82)
        dc.mid:SetSize(156, 36)
        dc.mid:SetJustifyV("TOP")
        dc.mid:SetJustifyH("LEFT")
        dc.mid:SetSpacing(3)
        dc.mid:SetTextColor(0.52, 0.88, 0.84)

        dc.foot = dc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dc.foot:SetPoint("BOTTOMLEFT", 12, 10)
        dc.foot:SetWidth(156)
        dc.foot:SetJustifyH("LEFT")
        dc.foot:SetWordWrap(false)
        dc.foot:SetTextColor(0.64, 0.58, 0.49)

        dc:SetScript("OnEnter", function(self)
            self:SetBackdropBorderColor(0.96, 0.78, 0.36, 1)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L[ds.title] .. "  ·  " .. L[ds.go])
            for _, line in ipairs({ self.big, self.mid, self.foot }) do
                GameTooltip:AddLine(line:GetText() or "", 0.9, 0.86, 0.77, true)
            end
            GameTooltip:Show()
        end)
        dc:SetScript("OnLeave", function(self)
            self:SetBackdropBorderColor(0.44, 0.35, 0.22, 0.80)
            if GameTooltip then GameTooltip:Hide() end
        end)
        dc:SetScript("OnClick", function()
            if ds.tab == "armory" and AC.OpenLevelSnapshotView then
                AC.OpenLevelSnapshotView()
            elseif AC.OpenTab then
                AC.OpenTab(ds.tab, ds.sub)
            end
        end)
        v.doors[i] = dc
    end

    -- ========================================================================
    -- WARBAND ROSTER STRIP RENDERER (Fast Pooled Cards + Instant Switch!)
    -- ========================================================================
    function v:RefreshRosterStrip(selectedKey)
        local chars = (AC.Analytics and AC.Analytics.ListCharacters and AC.Analytics.ListCharacters()) or {}
        self._rosterChars = chars
        local total = #chars

        -- Auto-scroll so the selected character is visible when > 5 alts
        local maxOff = math.max(0, total - MAX_VISIBLE_CARDS)
        if self._rosterOffset > maxOff then self._rosterOffset = maxOff end
        if self._rosterOffset < 0 then self._rosterOffset = 0 end
        if maxOff > 0 and selectedKey and self._lastRosterSelection ~= selectedKey then
            for idx, ch in ipairs(chars) do
                if ch.guid == selectedKey then
                    if idx <= self._rosterOffset then
                        self._rosterOffset = idx - 1
                    elseif idx > self._rosterOffset + MAX_VISIBLE_CARDS then
                        self._rosterOffset = idx - MAX_VISIBLE_CARDS
                    end
                    break
                end
            end
        end

        self._lastRosterSelection = selectedKey
        local needPager = total > MAX_VISIBLE_CARDS
        self.prevRosterBtn:SetShown(needPager)
        self.nextRosterBtn:SetShown(needPager)
        if needPager then
            self.prevRosterBtn:SetAlpha(self._rosterOffset > 0 and 1.0 or 0.35)
            self.nextRosterBtn:SetAlpha(self._rosterOffset < maxOff and 1.0 or 0.35)
        end

        local visibleCount = math.min(total, MAX_VISIBLE_CARDS)
        local gap = 6
        local startX, cardW
        if needPager then
            startX = 29
            cardW = 154 -- 5*154 + 4*6 = 794 inside 796px between arrows
            self.wbMini:Hide()
        elseif visibleCount == 5 then
            startX = 7
            cardW = 163 -- 5*163 + 4*6 = 839 inside 840px
            self.wbMini:Hide()
        elseif visibleCount == 4 then
            startX = 7
            cardW = 205 -- 4*205 + 3*6 = 838 inside 840px
            self.wbMini:Hide()
        else
            -- 1..3 characters: crisp 210px cards on the left + compact Warband Summary card on the right!
            startX = 7
            cardW = 210
            local totCopper, totPlayed = 0, 0
            for _, ch in ipairs(chars) do
                totCopper = totCopper + (ch.moneyCopper or 0)
                totPlayed = totPlayed + (ch.totalPlayedSec or 0)
            end
            self.wbMini.title:SetText(string.format(L["战团总览（%d 角色）>"], total))
            self.wbMini.sub:SetText(string.format("%s · %s", FormatRosterGold(totCopper), AC.FormatPlayTime(totPlayed)))
            self.wbMini:Show()
        end

        ClearPool(self.rosterCards)
        for slot = 1, visibleCount do
            local ch = chars[self._rosterOffset + slot]
            if not ch then break end
            local card = self.rosterCards[slot]
            if not card then
                card = CreateFrame("Button", nil, self.rosterStrip)
                card:SetHeight(48)
                if type(card.RegisterForClicks) == "function" then
                    card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                end
                C.ApplyBox(card, { 0.088, 0.076, 0.062, 0.96 }, { 0.38, 0.31, 0.21, 0.80 }, 1, { keepDark = true })

                card.topBar = card:CreateTexture(nil, "OVERLAY")
                card.topBar:SetPoint("TOPLEFT", 1, -1)
                card.topBar:SetPoint("TOPRIGHT", -1, -1)
                card.topBar:SetHeight(2)
                card.topBar:SetColorTexture(0.98, 0.82, 0.36, 0.98)

                card.ring = card:CreateTexture(nil, "OVERLAY")
                card.ring:SetSize(32, 32)
                card.ring:SetPoint("LEFT", 7, 1)
                card.ring:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")

                card.crest = card:CreateTexture(nil, "ARTWORK")
                card.crest:SetSize(22, 22)
                card.crest:SetPoint("CENTER", card.ring, "CENTER", 0, 0)
                if AC.Surface and AC.Surface.ApplyCircleMask then
                    AC.Surface.ApplyCircleMask(card, card.crest)
                end

                card.liveDot = card:CreateTexture(nil, "OVERLAY", nil, 3)
                card.liveDot:SetSize(9, 9)
                card.liveDot:SetPoint("BOTTOMRIGHT", card.ring, "BOTTOMRIGHT", 1, -1)
                card.liveDot:SetTexture(Atlas and Atlas.DOT_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                card.liveDot:SetVertexColor(0.32, 0.96, 0.56, 1.0)

                card.name = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(card.name, "Caption") end
                card.name:SetPoint("TOPLEFT", 44, -7)
                card.name:SetJustifyH("LEFT")
                card.name:SetWordWrap(false)

                card.lv = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(card.lv, "Micro") end
                card.lv:SetPoint("TOPRIGHT", -7, -8)
                card.lv:SetJustifyH("RIGHT")

                card.meta = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(card.meta, "Micro") end
                card.meta:SetPoint("TOPLEFT", 44, -25)
                card.meta:SetJustifyH("LEFT")
                card.meta:SetWordWrap(false)

                card.restTrack = card:CreateTexture(nil, "ARTWORK")
                card.restTrack:SetPoint("BOTTOMLEFT", 3, 2)
                card.restTrack:SetPoint("BOTTOMRIGHT", -3, 2)
                card.restTrack:SetHeight(2)
                card.restTrack:SetColorTexture(0.18, 0.16, 0.13, 0.70)

                card.restFill = card:CreateTexture(nil, "OVERLAY")
                card.restFill:SetPoint("BOTTOMLEFT", 3, 2)
                card.restFill:SetHeight(2)

                self.rosterCards[slot] = card
            end

            card:SetWidth(cardW)
            card:ClearAllPoints()
            card:SetPoint("LEFT", self.rosterStrip, "LEFT", startX + (slot - 1) * (cardW + gap), 0)
            card.name:SetWidth(math.max(54, cardW - 84))
            card.meta:SetWidth(math.max(70, cardW - 50))

            local isSel = (ch.guid == selectedKey)
            local cr, cg, cb = AC.GetClassColorRGB(ch.classToken)
            card._isSel = isSel
            card._classRGB = { cr, cg, cb }

            if AC.Theme and AC.Theme.ApplyClassCrest then
                AC.Theme.ApplyClassCrest(card.crest, ch.classToken)
            end
            card.ring:SetVertexColor(cr, cg, cb, isSel and 1.0 or 0.82)
            card.liveDot:SetShown(ch.isLive == true)
            card.topBar:SetShown(isSel)

            if isSel then
                card:SetBackdropColor(0.195, 0.148, 0.082, 0.99)
                card:SetBackdropBorderColor(0.98, 0.82, 0.38, 1.0)
            else
                card:SetBackdropColor(0.088, 0.076, 0.062, 0.96)
                card:SetBackdropBorderColor(0.38, 0.31, 0.21, 0.78)
            end

            card.name:SetText(ch.name)
            card.name:SetTextColor(cr, cg, cb)
            card.lv:SetText("Lv." .. tostring(ch.level or 1))
            card.lv:SetTextColor(isSel and 0.99 or 0.88, isSel and 0.88 or 0.78, isSel and 0.50 or 0.54)

            -- Line 2: Gold + Rested XP (for < Lv.60) or Gold + Playtime (for Lv.60!)
            local goldStr = FormatRosterGold(ch.moneyCopper or 0)
            local rPct = math.floor((ch.restedPct or 0) + 0.5)
            local isMaxLv = (ch.level or 1) >= 60
            local innerBarW = math.max(10, cardW - 6)
            if isMaxLv then
                card.meta:SetText(string.format("%s · %s", goldStr, AC.FormatPlayTime(ch.totalPlayedSec or 0)))
                card.meta:SetTextColor(0.78, 0.72, 0.60)
                card.restFill:SetWidth(innerBarW)
                card.restFill:SetColorTexture(0.92, 0.74, 0.30, isSel and 0.85 or 0.42)
                card.restFill:Show()
            elseif rPct >= 145 then
                card.meta:SetText(string.format("%s · |cFF58B8FF%s|r", goldStr, L["双倍满"]))
                card.meta:SetTextColor(0.84, 0.78, 0.64)
                card.restFill:SetWidth(innerBarW)
                card.restFill:SetColorTexture(0.36, 0.74, 1.0, 0.95)
                card.restFill:Show()
            elseif rPct > 0 then
                card.meta:SetText(string.format("%s · |cFF68B6F0%s%d%%|r", goldStr, L["双倍"], rPct))
                card.meta:SetTextColor(0.78, 0.72, 0.60)
                card.restFill:SetWidth(math.max(3, math.floor(innerBarW * math.min(1, rPct / 150))))
                card.restFill:SetColorTexture(0.32, 0.66, 0.96, 0.88)
                card.restFill:Show()
            else
                card.meta:SetText(string.format("%s · %s", goldStr, AC.FormatPlayTime(ch.totalPlayedSec or 0)))
                card.meta:SetTextColor(0.72, 0.66, 0.56)
                card.restFill:Hide()
            end

            local chRef = ch
            card:SetScript("OnEnter", function(s)
                if not s._isSel then
                    s:SetBackdropBorderColor(s._classRGB[1], s._classRGB[2], s._classRGB[3], 0.96)
                    s:SetBackdropColor(0.135, 0.114, 0.084, 0.98)
                end
                if GameTooltip then
                    GameTooltip:SetOwner(s, "ANCHOR_BOTTOM")
                    local liveTag = chRef.isLive and (" |cFF4ADE80[" .. L["当前在线"] .. "]|r") or ""
                    GameTooltip:SetText(string.format("%s · Lv.%d %s%s", chRef.name, chRef.level or 1, chRef.className or "", liveTag),
                        s._classRGB[1], s._classRGB[2], s._classRGB[3])
                    GameTooltip:AddLine(string.format(L["累计时长：%s  ·  当前金币：%s"],
                        AC.FormatPlayTime(chRef.totalPlayedSec or 0), AC.FormatMoney and AC.FormatMoney(chRef.moneyCopper or 0) or goldStr), 0.92, 0.86, 0.74)
                    if (chRef.level or 1) < 60 then
                        local rp = math.floor((chRef.restedPct or 0) + 0.5)
                        GameTooltip:AddLine(string.format(L["离线双倍经验：%d%% / 150%%%s"], rp, rp >= 145 and L["（已满，适合上线刷本！）"] or ""),
                            0.44, 0.78, 1.0)
                    end
                    if AC.DeepData and AC.DeepData.GetAltDossier then
                        local dos = AC.DeepData.GetAltDossier(chRef.guid)
                        if dos then
                            if (dos.avgItemLevel or 0) > 0 then
                                GameTooltip:AddLine(string.format(L["缓存装备：%d 件（均装 %.1f） · 团本 CD：%d 个"],
                                    #(dos.equipment or {}), dos.avgItemLevel or 0, #(dos.lockouts or {})), 0.80, 0.76, 0.68)
                            end
                            if dos.bags and (dos.bags.total or 0) > 0 then
                                GameTooltip:AddLine(string.format(L["背包空位：%d / %d"], dos.bags.free or 0, dos.bags.total or 0), 0.66, 0.88, 0.82)
                            end
                        end
                    end
                    GameTooltip:AddLine(L["左键：切换查看此角色  ·  右键：巡检全身装备与 CD"], 0.58, 0.90, 0.84)
                    GameTooltip:Show()
                end
            end)
            card:SetScript("OnLeave", function(s)
                if not s._isSel then
                    s:SetBackdropBorderColor(0.38, 0.31, 0.21, 0.78)
                    s:SetBackdropColor(0.088, 0.076, 0.062, 0.96)
                end
                if GameTooltip then GameTooltip:Hide() end
            end)
            card:SetScript("OnClick", function(_, btn)
                if btn == "RightButton" then
                    if AC.Drill then
                        AC.Drill.Push("alt_inspector", { charKey = chRef.guid }, chRef.name)
                    end
                    return
                end
                if chRef.guid ~= ctx.getCharKey() then
                    if ctx.setCharKey then
                        ctx.setCharKey(chRef.guid)
                    elseif AC.SetSelectedCharKey then
                        AC.SetSelectedCharKey(chRef.guid)
                    end
                    if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_tab") end
                    if AC.RefreshUI then
                        AC.RefreshUI()
                    else
                        self:Refresh(false, true)
                    end
                end
            end)
            card:Show()
        end
    end

    v:SetScript("OnHide", function(self)
        if self.heroModel then
            self.heroModel._unitBound = false
            self.heroModel:Hide()
        end
    end)

    function v:Refresh(isHeartbeat, force)
        local charKey = ctx.getCharKey()
        local curLocale = (AC.IsEnglish and AC.IsEnglish()) and "en" or "zh"
        local curEpoch = (AC.GetEpoch and AC.GetEpoch("all")) or nil
        local now = (AC.Now and AC.Now()) or 0

        if (not force) and self._renderedOnce
            and self._lastCharKey == charKey
            and self._lastLocale == curLocale
            and ((curEpoch ~= nil and self._lastEpoch == curEpoch)
                or (isHeartbeat == true and curEpoch == nil and (now - (self._lastAt or 0)) < 15)) then
            local _, isLiveFast = AC.Analytics.GetCharacterDB(charKey)
            if isLiveFast and self.heroModel and not self.heroModel._unitBound and type(self.heroModel.SetUnit) == "function" then
                self.offlinePanel:Hide()
                self.heroModel:Show()
                pcall(self.heroModel.SetUnit, self.heroModel, "player")
                self.heroModel._unitBound = true
                self.heroModel:ResetCamera(0.22, 1.0)
            end
            return
        end

        -- Always keep the top Warband quick-switch strip synced!
        self:RefreshRosterStrip(charKey)

        local db, isLive = AC.Analytics.GetCharacterDB(charKey)
        local ov = AC.Analytics.GetOverview(charKey) or {}
        local meta = ov.meta or {}
        local curLv = ov.level or 1

        local cr, cg, cb = AC.GetClassColorRGB(meta.classToken)
        self.classPill:SetText(string.format("Lv.%d · %s%s", curLv, meta.race or "", meta.className or ""))
        self.classPill:SetTextColor(cr, cg, cb)
        self.heroName:SetText(meta.name or L["艾泽拉斯旅人"])
        self.heroName:SetTextColor(cr, cg, cb)

        if isLive and type(self.heroModel.SetUnit) == "function" then
            self.offlinePanel:Hide()
            self.rotHint:Show()
            self.heroModel:Show()
            if not self.heroModel._unitBound then
                pcall(self.heroModel.SetUnit, self.heroModel, "player")
                self.heroModel._unitBound = true
                self.heroModel:ResetCamera(0.22, 1.0)
            end
        else
            self.heroModel._unitBound = false
            self.heroModel:Hide()
            self.rotHint:Hide()
            if AC.Theme and AC.Theme.ApplyClassCrest then
                AC.Theme.ApplyClassCrest(self.offlinePanel.crest, meta.classToken)
            end
            self.offlinePanel.ring:SetVertexColor(cr, cg, cb, 0.96)
            self.offlinePanel.glow:SetVertexColor(cr, cg, cb, 0.34)
            self.offlinePanel.badge:SetText(L["离线战团角色档案"])
            local dos = AC.DeepData and AC.DeepData.GetAltDossier and AC.DeepData.GetAltDossier(charKey)
            local rested = AC.Analytics and AC.Analytics.ProjectRestedXP and AC.Analytics.ProjectRestedXP(db, false, now)
            local lines = {
                string.format(L["累计冒险：%s"], AC.FormatPlayTime(ov.totalPlayedSec or 0)),
            }
            if curLv < 60 and rested then
                table.insert(lines, string.format(L["离线双倍经验：|cFF58B8FF%d%% / 150%%|r"], math.floor((rested.pct or 0) + 0.5)))
            end
            if dos and (dos.avgItemLevel or 0) > 0 then
                table.insert(lines, string.format(L["已缓存 %d 件装备 · 均装 %.1f"], #(dos.equipment or {}), dos.avgItemLevel or 0))
            end
            self.offlinePanel.summary:SetText(table.concat(lines, "\n"))
            self.offlinePanel:Show()
        end

        local equipped, eval = {}, { unlocked = 0, stamps = {} }
        if AC.Stamps then
            equipped, eval = AC.Stamps.GetEquippedForCover(charKey)
        end
        local topZone = (ov.topZones and ov.topZones[1] and ov.topZones[1].zone) or L["艾泽拉斯"]
        local sealEpithet = (equipped[1] and equipped[1].name) or L["艾泽旅者"]
        self.heroEpithet:SetText(string.format("《%s · %s》", topZone, sealEpithet))

        for i = 1, 3 do
            local sb = self.coverSeals[i]
            local st = equipped[i]
            sb._stamp = st
            if st then
                local wc = st.waxRGB or { 0.94, 0.76, 0.30 }
                local bc = st.borderRGB or { 0.64, 0.50, 0.28 }
                sb._borderRGB = bc
                sb:SetBackdropBorderColor(bc[1], bc[2], bc[3], 0.88)
                if sb.med and sb.med.SetMedallion then
                    sb.med:SetMedallion(st.icon, wc[1], wc[2], wc[3], 0.34, false)
                else
                    sb.ring:SetVertexColor(wc[1], wc[2], wc[3], 0.98)
                    sb.ico:SetTexture(st.icon)
                end
                sb.ico:Show()
                if sb.starRow and sb.starRow.SetStars then
                    sb.starRow:SetStars(st.tier or 1, st.maxTier or 5, wc[1], wc[2], wc[3])
                else
                    sb.stars:SetText(st.starsText or "")
                end
                sb.txt:SetText(st.name)
                sb.txt:SetTextColor(0.98, 0.90, 0.70)
            else
                sb._borderRGB = { 0.42, 0.34, 0.22 }
                sb:SetBackdropBorderColor(0.42, 0.34, 0.22, 0.72)
                if sb.med and sb.med.SetMedallion then
                    sb.med:SetMedallion("Interface\\Icons\\INV_Misc_QuestionMark", 0.36, 0.32, 0.26, 0, true)
                else
                    sb.ring:SetVertexColor(0.26, 0.22, 0.18, 0.72)
                    sb.ico:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
                end
                sb.ico:Show()
                if sb.starRow and sb.starRow.SetStars then
                    sb.starRow:SetStars(0, 5)
                else
                    sb.stars:SetText("|cFF4A4236★★★★★|r")
                end
                sb.txt:SetText(L["待解锁"])
                sb.txt:SetTextColor(0.52, 0.47, 0.40)
            end
        end

        if self.heroModel and self.heroModel.SetStageAuraColor then
            self.heroModel:SetStageAuraColor(cr, cg, cb, 0.24)
        end
        local richM = AC.FormatRichMoney and AC.FormatRichMoney(ov.moneyCopper or 0, true) or ""
        self.microStats:SetText(string.format(L["任务 %d · 击杀 %d · %s"],
            ov.totalQuests or 0, ov.totalKills or 0, richM))

        if AC.Stamps and AC.Stamps.BuildDailyNarrative then
            self.storyText:SetText(AC.Stamps.BuildDailyNarrative(charKey))
        end
        local noteStr = isLive and L["暂无随笔 · 点击左下角「随笔」记录"] or L["随笔档案 >"]
        for i = #((db and db.milestones) or {}), 1, -1 do
            local m = db.milestones[i]
            if m.type == "custom_note" and m.title and m.title ~= "" then
                noteStr = string.format("“%s” — %s", m.title, date("%m-%d", m.occurredAt or 0))
                break
            end
        end
        self.latestNote:SetText(noteStr)

        ClearPool(self.ribbonLines)
        ClearPool(self.ribbonNodes)
        local curZone = (isLive and AC.GetPlayerMapInfo and select(2, AC.GetPlayerMapInfo())) or topZone
        self.nowCallout:SetText(string.format(L["★ 当前 Lv.%d · 本级已历 %s · %s"], curLv, AC.FormatPlayTime(ov.levelPlayedSec or 0), curZone))

        local snapLevels, snapMap = {}, {}
        if AC.LevelSnapshots then snapLevels, snapMap = AC.LevelSnapshots.GetAllSnapshots(charKey) end
        local anchors, seen = {}, {}
        local function addAnchor(lv, label)
            if seen[lv] then return end
            seen[lv] = true
            local state = lv == curLv and "current" or (lv < curLv and "done" or "future")
            local snap = snapMap[lv]
            anchors[#anchors + 1] = { lv = lv, label = label, state = state, hasSnap = snap ~= nil,
                backfill = snap and snap.source == "backfill" }
        end
        addAnchor(curLv, L["正在书写"])
        addAnchor(1, L["初入艾泽"])
        addAnchor(60, L["传奇加冕"])
        -- Keep the ribbon ordered. Prefer real records spread across the journey.
        for _, threshold in ipairs({ 10, 25, 40 }) do
            local best
            for _, lv in ipairs(snapLevels) do
                if not seen[lv] and lv < curLv and (not best or math.abs(lv - threshold) < math.abs(best - threshold)) then
                    best = lv
                end
            end
            if best then
                addAnchor(best, snapMap[best].source == "backfill" and L["装备回溯"] or L["装备快照"])
            elseif threshold > curLv then
                addAnchor(threshold, L["待抵达"])
            end
        end
        table.sort(anchors, function(a, b) return a.lv < b.lv end)

        local coords = {}
        local nNodes = #anchors
        for i, a in ipairs(anchors) do
            local x = 36 + (i - 1) * (464 / math.max(1, nNodes - 1))
            local wave = (i % 2 == 0) and 68 or 44
            if a.state == "current" then wave = 58 end
            coords[i] = { x = x, y = wave }
        end

        local lIdx = 1
        for i = 1, nNodes - 1 do
            local a, b = coords[i], coords[i + 1]
            local isDoneSeg = (anchors[i].state == "done")
            local r, g, bl, al = isDoneSeg and 0.94 or 0.36, isDoneSeg and 0.76 or 0.31, isDoneSeg and 0.34 or 0.24, isDoneSeg and 0.92 or 0.55
            lIdx = VV.DrawSegment(self.ribbonStage, self.ribbonLines, lIdx, a.x, a.y, b.x, b.y, isDoneSeg and 3 or 2, r, g, bl, al)
        end

        for i, a in ipairs(anchors) do
            local node = self.ribbonNodes[i]
            if not node then
                node = CreateFrame("Button", nil, self.ribbonStage)
                node:SetSize(78, 62)
                node.halo = node:CreateTexture(nil, "BACKGROUND")
                node.halo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                if type(node.halo.SetBlendMode) == "function" then node.halo:SetBlendMode("ADD") end
                node.halo:SetPoint("CENTER", 0, 11)
                node.dot = node:CreateTexture(nil, "ARTWORK")
                node.dot:SetTexture(Atlas and Atlas.DOT_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                node.dot:SetPoint("CENTER", 0, 11)
                node.num = node:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                node.num:SetPoint("CENTER", node.dot, "CENTER", 0, 0)
                node.lbl = node:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                node.lbl:SetPoint("BOTTOM", 0, 0)
                node.lbl:SetWidth(78)
                node.lbl:SetJustifyH("CENTER")
                node.lbl:SetWordWrap(false)
                self.ribbonNodes[i] = node
            end
            node:ClearAllPoints()
            node:SetPoint("CENTER", self.ribbonStage, "BOTTOMLEFT", coords[i].x, coords[i].y - 11)
            node.num:SetText(tostring(a.lv))
            node.lbl:SetText(a.label)

            if a.state == "current" then
                node.halo:SetSize(50, 50)
                node.halo:SetVertexColor(0.98, 0.80, 0.36, 0.65)
                node.halo:Show()
                node.dot:SetSize(28, 28)
                node.dot:SetVertexColor(0.98, 0.82, 0.38, 1)
                node.num:SetTextColor(0.10, 0.08, 0.04)
                node.lbl:SetTextColor(0.99, 0.89, 0.62)
            elseif a.state == "done" then
                node.halo:Hide()
                node.dot:SetSize(22, 22)
                node.dot:SetVertexColor(0.76, 0.56, 0.20, 0.96)
                node.num:SetTextColor(0.98, 0.92, 0.78)
                node.lbl:SetTextColor(0.84, 0.76, 0.62)
            else
                node.halo:Hide()
                node.dot:SetSize(20, 20)
                node.dot:SetVertexColor(0.24, 0.21, 0.17, 0.92)
                node.num:SetTextColor(0.56, 0.50, 0.42)
                node.lbl:SetTextColor(0.48, 0.44, 0.38)
            end

            local targetLv = a.lv
            node:SetScript("OnClick", function()
                if AC.OpenLevelSnapshotView then
                    AC.OpenLevelSnapshotView(targetLv)
                end
            end)
            node:SetScript("OnEnter", function(s)
                if GameTooltip then
                    GameTooltip:SetOwner(s, "ANCHOR_TOP")
                    GameTooltip:SetText(string.format("Lv.%d · %s", targetLv, a.label), 0.96, 0.82, 0.44)
                    local hint = a.backfill and L["根据当时留存的装备记录还原，部分部位可能缺失。"]
                        or (a.hasSnap and L["已有装备快照 — 点击进入「时光试衣镜」"] or L["此等级暂无快照，点击浏览其他等级。"])
                    GameTooltip:AddLine(hint, 0.52, 0.92, 0.86, true)
                    GameTooltip:Show()
                end
            end)
            node:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            node:Show()
        end

        local latestHl = L["记录你的下一个高光时刻"]
        for i = #((db and db.milestones) or {}), 1, -1 do
            local m = db.milestones[i]
            if m.type ~= "custom_note" and m.title then
                latestHl = m.title
                break
            end
        end
        self.tickLeftTxt:SetText("|cFFF2CE76★|r " .. latestHl)

        local hp = AC.DeepData and AC.DeepData.GetHeritagePillars and AC.DeepData.GetHeritagePillars() or {}
        local near1 = hp.nearZones and hp.nearZones[1]
        if near1 then
            local rem = math.max(1, (near1.max or 1) - (near1.cur or 0))
            self.tickRightTxt:SetText(string.format(L["探索 %s · 差 %d 处制霸 >"], near1.zoneName or near1.name, rem))
        else
            self.tickRightTxt:SetText(L["打开双大陆探索地图 >"])
        end

        -- Refresh Context-Aware #1 "Next Best Action" Bar
        if self.nextActionBar then
            local topRec = (AC.NextAction and AC.NextAction.GetTopAction)
                and AC.NextAction.GetTopAction(charKey) or nil
            self.archiveBtn:SetShown(not topRec)
            self.sourceBtn:SetShown(not topRec)
            self.nextActionBar._rec = topRec
            if topRec then
                local isTeal = (topRec.accent == "teal")
                if isTeal then
                    C.ApplyBox(self.nextActionBar, { 0.068, 0.102, 0.098, 0.96 }, { 0.32, 0.74, 0.68, 0.88 }, 1)
                    self.nextActionBar.stripe:SetColorTexture(0.36, 0.92, 0.84, 0.98)
                    C.ApplyBox(self.nextActionBar.pill, { 0.10, 0.18, 0.17, 0.96 }, { 0.34, 0.78, 0.72, 0.90 }, 1)
                    self.nextActionBar.pillTxt:SetTextColor(0.52, 0.96, 0.88)
                    self.nextActionBar.cta:SetTextColor(0.46, 0.94, 0.86)
                else
                    C.ApplyBox(self.nextActionBar, { 0.120, 0.096, 0.064, 0.96 }, { 0.76, 0.60, 0.26, 0.90 }, 1)
                    self.nextActionBar.stripe:SetColorTexture(0.95, 0.78, 0.36, 0.98)
                    C.ApplyBox(self.nextActionBar.pill, { 0.20, 0.15, 0.07, 0.96 }, { 0.86, 0.66, 0.28, 0.92 }, 1)
                    self.nextActionBar.pillTxt:SetTextColor(0.99, 0.88, 0.54)
                    self.nextActionBar.cta:SetTextColor(0.98, 0.84, 0.44)
                end
                self.nextActionBar.pillTxt:SetText(topRec.badge or L["下一步建议"])
                self.nextActionBar.title:SetText(topRec.title or "")
                self.nextActionBar.cta:SetText(topRec.ctaLabel or L["立即前往 >"])
                self.nextActionBar:Show()
            else
                self.nextActionBar:Hide()
            end
        end

        local function progressText(n, total)
            if not total or total <= 0 then return "—" end
            return string.format("%d |cFFB0A89B/ %d|r", n or 0, total)
        end
        self.doors[1]:SetProgress(eval.unlocked, eval.total)
        local secTag = ((eval.secretUnlocked or 0) > 0) and string.format(" |cFFFF6E6E+%d|r", eval.secretUnlocked) or ""
        self.doors[1].big:SetText(progressText(eval.unlocked, eval.total) .. secTag)
        local nextSeal = nil
        for _, s in ipairs(eval.stamps or {}) do
            if not s.isMaxed and not s.isSecret and (not nextSeal or (s.pct or 0) > (nextSeal.pct or 0)) then
                nextSeal = s
            end
        end
        local crRank = eval.collectorRank or { title = L["初入艾泽集邮客"], hex = "|cFFD49664" }
        self.doors[1].mid:SetText(nextSeal and string.format(L["冲刺：%s %d%%"], nextSeal.nextName or nextSeal.name, nextSeal.pct or 0) or ((eval.total or 0) > 0 and L["全印章传世圆满！"] or "—"))
        self.doors[1].foot:SetText((eval.totalStars or 0) > 0 and string.format("%s★ %d/%d · %d%s|r",
            crRank.hex or "|cFFF8D264", eval.earnedStars or 0, eval.totalStars, eval.score or 0, L["分"]) or "—")

        local legSum = hp.summary or {}
        self.doors[2]:SetProgress(legSum.zoneExploreCompleted, legSum.zoneExploreTotal)
        self.doors[2].big:SetText(progressText(legSum.zoneExploreCompleted, legSum.zoneExploreTotal))
        self.doors[2].mid:SetText(string.format(L["差 1-3 处可制霸：%d 图"], #(hp.nearZones or {})))
        self.doors[2].foot:SetText(string.format(L["%d 航次 · 踏足 %d 图"], ov.totalFlights or 0, ov.zonesVisited or 0))

        self.doors[3]:SetProgress(#snapLevels, curLv)
        self.doors[3].big:SetText(string.format("%d |cFFB0A89B%s|r", #snapLevels, L["级定格"]))
        self.doors[3].mid:SetText(L["3D 还原每级全身穿搭"])
        self.doors[3].foot:SetText(L["支持 1->60 变装回放"])

        self._renderedOnce = true
        self._lastCharKey = charKey
        self._lastLocale = curLocale
        self._lastEpoch = curEpoch
        self._lastAt = now
    end

    return v
end
