-- ForeverTale: View 01 — Hero Codex 3D Living Cover (行者小传)

local AC = _G.ForeverTale
if not AC then return end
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
-- VIEW 01: 首页「行者小传 · 活体 3D 手账封面」(Spacious 854 x 600)
-- ============================================================================
function VV.BuildHeroCodexView(parent, ctx)
    local C = GetC()
    local Atlas = AC.AtlasData
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- Left Column (278 x 600): Illuminated Museum 3D Character Pedestal (stays rich dark in BOTH skins!)
    local ped = CreateFrame("Frame", nil, v)
    ped:SetSize(278, CONTENT_H)
    ped:SetPoint("TOPLEFT", 0, 0)
    ped._keepDarkStage = true
    C.ApplyBox(ped, { 0.068, 0.058, 0.048, 0.99 }, C.COLORS.borderGold, 1, { role = "hero", keepDark = true, grain = true })
    C.AddGoldCorners(ped, 12, 1)

    v.classPill = ped:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(v.classPill, "Caption") end
    v.classPill:SetPoint("TOPLEFT", 12, -11)
    v.classPill:SetWidth(164)
    v.classPill:SetJustifyH("LEFT")
    v.classPill:SetWordWrap(false)
    v.classPill:SetTextColor(0.96, 0.82, 0.46)

    local rotHint = ped:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(rotHint, "Micro") end
    rotHint:SetPoint("TOPRIGHT", -12, -11)
    rotHint:SetText(L["拖动旋转"])
    rotHint:SetTextColor(0.68, 0.62, 0.52)

    local stageFrame = CreateFrame("Frame", nil, ped)
    stageFrame:SetSize(268, 356)
    stageFrame:SetPoint("TOP", 0, -28)
    stageFrame._keepDarkStage = true
    if type(stageFrame.SetClipsChildren) == "function" then stageFrame:SetClipsChildren(true) end

    v.heroModel = VV.CreateRotatableModel(stageFrame, 264, 352, "PlayerModel")
    v.heroModel:SetPoint("CENTER", 0, 0)
    VV.DecorateModelStage(stageFrame, v.heroModel, { withBottomScrim = true, scrimHeight = 46, floorOffset = 10 })

    v.offlineCrest = ped:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.offlineCrest:SetPoint("CENTER", v.heroModel, "CENTER", 0, 10)
    v.offlineCrest:SetWidth(232)
    v.offlineCrest:SetJustifyH("CENTER")
    v.offlineCrest:SetTextColor(0.86, 0.72, 0.44)
    v.offlineCrest:Hide()

    v.heroName = ped:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(v.heroName, "Title") end
    v.heroName:SetPoint("TOP", stageFrame, "BOTTOM", 0, -2)
    v.heroName:SetTextColor(0.98, 0.90, 0.66)

    v.heroEpithet = ped:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(v.heroEpithet, "Caption") end
    v.heroEpithet:SetPoint("TOP", v.heroName, "BOTTOM", 0, -4)
    v.heroEpithet:SetWidth(256)
    v.heroEpithet:SetJustifyH("CENTER")
    v.heroEpithet:SetWordWrap(false)
    v.heroEpithet:SetTextColor(0.92, 0.76, 0.42)

    local sealLbl = ped:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(sealLbl, "Micro") end
    sealLbl:SetPoint("TOP", v.heroEpithet, "BOTTOM", 0, -10)
    sealLbl:SetText(L["佩戴印章"])
    sealLbl:SetTextColor(0.62, 0.56, 0.46)

    -- 3 Hardware-Circular-Masked Wearable Wax-Seal Medallion Slots (82 x 74 each across 278px!)
    v.coverSeals = {}
    for i = 1, 3 do
        local sb = CreateFrame("Button", nil, ped)
        sb:SetSize(82, 74)
        sb:SetPoint("TOPLEFT", 11 + (i - 1) * 87, -456)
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
    microDiv:SetPoint("BOTTOMLEFT", 14, 42)
    microDiv:SetPoint("BOTTOMRIGHT", -14, 42)
    microDiv:SetHeight(1)
    microDiv:SetColorTexture(0.56, 0.44, 0.24, 0.42)

    v.microStats = ped:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(v.microStats, "Micro") end
    v.microStats:SetPoint("BOTTOM", 0, 14)
    v.microStats:SetWidth(258)
    v.microStats:SetJustifyH("CENTER")
    v.microStats:SetWordWrap(false)
    v.microStats:SetTextColor(0.86, 0.78, 0.62)

    -- Right Column (564px wide, exact 600px vertical budget: 148 + 8 + 222 + 8 + 36 + 8 + 170 = 600!)
    -- Right Top (564 x 148): Auto-Narrated Living Travel Scroll + Latest Note
    local storyCard = CreateFrame("Frame", nil, v)
    storyCard:SetSize(564, 148)
    storyCard:SetPoint("TOPLEFT", 290, 0)
    C.ApplyBox(storyCard, { 0.125, 0.104, 0.078, 0.98 }, C.COLORS.borderGold, 1)

    local storyTitle = storyCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    storyTitle:SetPoint("TOPLEFT", 14, -10)
    storyTitle:SetText(L["今日旅途手记 · 活体编年史"])
    storyTitle:SetTextColor(0.96, 0.82, 0.46)

    local storySub = storyCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    storySub:SetPoint("TOPRIGHT", -14, -11)
    storySub:SetText((type(date) == "function") and date("%Y-%m-%d") or "")
    storySub:SetTextColor(0.58, 0.52, 0.44)

    v.storyText = storyCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    v.storyText:SetPoint("TOPLEFT", 14, -32)
    v.storyText:SetWidth(536)
    v.storyText:SetJustifyH("LEFT")
    v.storyText:SetSpacing(4)
    v.storyText:SetTextColor(0.93, 0.88, 0.77)

    local noteBar = CreateFrame("Frame", nil, storyCard)
    noteBar:SetPoint("BOTTOMLEFT", 12, 10)
    noteBar:SetSize(540, 34)
    C.ApplyBox(noteBar, { 0.055, 0.048, 0.040, 0.92 }, { 0.36, 0.28, 0.18, 0.65 }, 1)

    local noteAccent = noteBar:CreateTexture(nil, "OVERLAY")
    noteAccent:SetPoint("TOPLEFT", 1, -1)
    noteAccent:SetPoint("BOTTOMLEFT", 1, 1)
    noteAccent:SetWidth(3)
    noteAccent:SetColorTexture(0.86, 0.66, 0.28, 0.95)

    v.latestNote = noteBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.latestNote:SetPoint("LEFT", 12, 0)
    v.latestNote:SetWidth(404)
    v.latestNote:SetJustifyH("LEFT")
    v.latestNote:SetWordWrap(false)
    v.latestNote:SetTextColor(0.80, 0.73, 0.60)

    local exportBtn = C.CreatePillButton(noteBar, L["★ 纪念手账"], 98, 24, function()
        if AC.ShowPoster then AC.ShowPoster(ctx.getCharKey()) end
    end, true)
    exportBtn:SetPoint("RIGHT", -8, 0)

    -- Right Middle (564 x 222): Lv.1 -> Lv.60 Horizontal Illustrated Adventure Scroll
    local ribCard = C.CreateCard(v, 564, 222, C.COLORS.borderSubtle)
    ribCard:SetPoint("TOPLEFT", 290, -156)

    local ribTitle = ribCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ribTitle:SetPoint("TOPLEFT", 14, -10)
    ribTitle:SetText(L["Lv.1 -> Lv.60 史诗成长长卷轴"])
    ribTitle:SetTextColor(0.94, 0.80, 0.46)

    local ribHint = ribCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ribHint:SetPoint("TOPRIGHT", -14, -11)
    ribHint:SetText(L["点击节点查看快照"])
    ribHint:SetTextColor(0.50, 0.88, 0.84)

    v.ribbonStage = CreateFrame("Frame", nil, ribCard)
    v.ribbonStage:SetPoint("TOPLEFT", 14, -32)
    v.ribbonStage:SetSize(536, 142)
    v.ribbonLines = {}
    v.ribbonNodes = {}

    v.nowCallout = v.ribbonStage:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    v.nowCallout:SetPoint("TOP", 0, -2)
    v.nowCallout:SetTextColor(0.98, 0.88, 0.56)

    v.tickLeft = CreateFrame("Button", nil, ribCard)
    v.tickLeft:SetSize(262, 30)
    v.tickLeft:SetPoint("BOTTOMLEFT", 14, 10)
    C.ApplyBox(v.tickLeft, { 0.075, 0.066, 0.056, 0.94 }, { 0.36, 0.29, 0.19, 0.72 }, 1)
    v.tickLeftTxt = v.tickLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.tickLeftTxt:SetPoint("LEFT", 10, 0)
    v.tickLeftTxt:SetWidth(242)
    v.tickLeftTxt:SetJustifyH("LEFT")
    v.tickLeftTxt:SetWordWrap(false)
    v.tickLeft:SetScript("OnClick", function()
        if AC.Drill then AC.Drill.Push("chronicle", {}, L["完整编年史档案"]) end
    end)

    v.tickRight = CreateFrame("Button", nil, ribCard)
    v.tickRight:SetSize(262, 30)
    v.tickRight:SetPoint("BOTTOMRIGHT", -14, 10)
    C.ApplyBox(v.tickRight, { 0.062, 0.095, 0.092, 0.94 }, { 0.26, 0.58, 0.55, 0.78 }, 1)
    v.tickRightTxt = v.tickRight:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.tickRightTxt:SetPoint("LEFT", 10, 0)
    v.tickRightTxt:SetWidth(242)
    v.tickRightTxt:SetJustifyH("LEFT")
    v.tickRightTxt:SetWordWrap(false)
    v.tickRight:SetScript("OnClick", function()
        if AC.OpenTab then AC.OpenTab("journey") end
    end)

    -- Context-Aware "Next Best Action" 1-Line Clickable Bar (564 x 36, y = -386..-422, ZERO overlap!)
    local naBar = CreateFrame("Button", nil, v)
    naBar:SetSize(564, 36)
    naBar:SetPoint("TOPLEFT", 290, -386)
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

    -- Right Bottom (564 x 170): 3 Spacious Medallion Doors (180 x 170 each!)
    v.doors = {}
    local doorSpecs = {
        { title = "人生火漆印章", go = "印章簿 >",   tab = "achievements", sub = "stamps", accent = { 0.94, 0.78, 0.42 } },
        { title = "双大陆探索",   go = "地图册 >",   tab = "journey",      sub = "atlas",  accent = { 0.48, 0.90, 0.86 } },
        { title = "时光试衣镜",   go = "装备快照 >", tab = "armory",       sub = "mirror", accent = { 0.58, 0.78, 1.00 } },
    }
    for i, ds in ipairs(doorSpecs) do
        local dc = CreateFrame("Button", nil, v)
        dc:SetSize(180, 170)
        dc:SetPoint("TOPLEFT", 290 + (i - 1) * 192, -430)
        C.ApplyBox(dc, { 0.095, 0.082, 0.068, 0.96 }, { 0.44, 0.35, 0.22, 0.80 }, 1)

        dc.head = dc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        dc.head:SetPoint("TOPLEFT", 12, -12)
        dc.head:SetText(L[ds.title])
        dc.head:SetTextColor(ds.accent[1], ds.accent[2], ds.accent[3])

        dc.go = dc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dc.go:SetPoint("TOPRIGHT", -10, -13)
        dc.go:SetText(L[ds.go])
        dc.go:SetTextColor(0.58, 0.52, 0.44)

        dc.big = dc:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        dc.big:SetPoint("TOPLEFT", 12, -48)
        dc.big:SetTextColor(0.99, 0.93, 0.76)

        dc.mid = dc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dc.mid:SetPoint("TOPLEFT", 12, -96)
        dc.mid:SetWidth(156)
        dc.mid:SetJustifyH("LEFT")
        dc.mid:SetSpacing(3)
        dc.mid:SetTextColor(0.52, 0.88, 0.84)

        dc.foot = dc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dc.foot:SetPoint("BOTTOMLEFT", 12, 12)
        dc.foot:SetWidth(156)
        dc.foot:SetJustifyH("LEFT")
        dc.foot:SetWordWrap(false)
        dc.foot:SetTextColor(0.64, 0.58, 0.49)

        dc:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(0.96, 0.78, 0.36, 1) end)
        dc:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(0.44, 0.35, 0.22, 0.80) end)
        dc:SetScript("OnClick", function()
            if ds.tab == "armory" and AC.OpenLevelSnapshotView then
                AC.OpenLevelSnapshotView()
            elseif AC.OpenTab then
                AC.OpenTab(ds.tab, ds.sub)
            end
        end)
        v.doors[i] = dc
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
                self.offlineCrest:Hide()
                self.heroModel:Show()
                pcall(self.heroModel.SetUnit, self.heroModel, "player")
                self.heroModel._unitBound = true
                self.heroModel:ResetCamera(0.22, 1.0)
            end
            return
        end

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
            self.offlineCrest:Hide()
            self.heroModel:Show()
            if not self.heroModel._unitBound then
                pcall(self.heroModel.SetUnit, self.heroModel, "player")
                self.heroModel._unitBound = true
                self.heroModel:ResetCamera(0.22, 1.0)
            end
        else
            self.heroModel._unitBound = false
            self.heroModel:Hide()
            self.offlineCrest:SetText(string.format("%s\n|cFFA89A82Lv.%d %s|r\n|cFF786E5E%s|r",
                meta.name or "", curLv, meta.className or "", L["（离线角色 · 请登录该角色观赏 3D）"]))
            self.offlineCrest:Show()
        end

        local equipped, eval = {}, { unlocked = 0, total = 45, stamps = {} }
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
            local cr, cg, cb = AC.GetClassColorRGB(ov.meta and ov.meta.classToken)
            self.heroModel:SetStageAuraColor(cr, cg, cb, 0.24)
        end
        local richM = AC.FormatRichMoney and AC.FormatRichMoney(ov.moneyCopper or 0, true) or ""
        self.microStats:SetText(string.format(L["任务 %d · 击杀 %d · %s"],
            ov.totalQuests or 0, ov.totalKills or 0, richM))

        if AC.Stamps and AC.Stamps.BuildDailyNarrative then
            self.storyText:SetText(AC.Stamps.BuildDailyNarrative(charKey))
        end
        local noteStr = L["暂无随笔 · 可点左下「记随笔」记录"]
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
        local curZone = (AC.GetPlayerMapInfo and select(2, AC.GetPlayerMapInfo())) or topZone
        self.nowCallout:SetText(string.format(L["★ 当前 Lv.%d · 本级已历 %s · %s"], curLv, AC.FormatPlayTime(ov.levelPlayedSec or 0), curZone))

        local snapLevels = (AC.LevelSnapshots and select(1, AC.LevelSnapshots.GetAllSnapshots(charKey))) or {}
        local snapSet = {}
        for _, slv in ipairs(snapLevels) do snapSet[slv] = true end

        local anchors = {}
        local function addAnchor(lv, label, state)
            table.insert(anchors, { lv = lv, label = label, state = state, hasSnap = snapSet[lv] == true })
        end
        addAnchor(1, L["初入艾泽"], curLv > 1 and "done" or "current")
        local mid1 = math.max(2, math.min(18, math.floor(curLv * 0.45)))
        local mid2 = math.max(mid1 + 1, math.min(curLv - 1, math.floor(curLv * 0.8)))
        if curLv >= 6 then addAnchor(mid1, L["初出茅庐"], "done") else addAnchor(10, L["初出茅庐"], "future") end
        if curLv >= 14 and mid2 > mid1 then addAnchor(mid2, L["崭露头角"], "done") else addAnchor(25, L["崭露头角"], "future") end
        if curLv > 1 and curLv < 60 then
            addAnchor(curLv, L["正在书写"], "current")
        end
        if curLv < 40 then addAnchor(40, L["小马圆梦"], "future") elseif curLv >= 40 and curLv < 60 then addAnchor(40, L["铁骑加身"], "done") end
        addAnchor(60, L["传奇加冕"], curLv >= 60 and "current" or "future")
        while #anchors > 6 do table.remove(anchors, 2) end

        local coords = {}
        local nNodes = #anchors
        for i, a in ipairs(anchors) do
            local x = 36 + (i - 1) * (464 / math.max(1, nNodes - 1))
            local wave = (i % 2 == 0) and 78 or 52
            if a.state == "current" then wave = 68 end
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
                node:SetSize(78, 66)
                node.halo = node:CreateTexture(nil, "BACKGROUND")
                node.halo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                node.halo:SetPoint("CENTER", 0, 12)
                node.dot = node:CreateTexture(nil, "ARTWORK")
                node.dot:SetTexture(Atlas and Atlas.DOT_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                node.dot:SetPoint("CENTER", 0, 12)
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
            node:SetPoint("CENTER", self.ribbonStage, "BOTTOMLEFT", coords[i].x, coords[i].y - 12)
            node.num:SetText(tostring(a.lv))
            node.lbl:SetText(a.label)

            if a.state == "current" then
                node.halo:SetSize(52, 52)
                node.halo:SetVertexColor(0.98, 0.80, 0.36, 0.65)
                node.halo:Show()
                node.dot:SetSize(30, 30)
                node.dot:SetVertexColor(0.98, 0.82, 0.38, 1)
                node.num:SetTextColor(0.10, 0.08, 0.04)
                node.lbl:SetTextColor(0.99, 0.89, 0.62)
            elseif a.state == "done" then
                node.halo:Hide()
                node.dot:SetSize(24, 24)
                node.dot:SetVertexColor(0.76, 0.56, 0.20, 0.96)
                node.num:SetTextColor(0.98, 0.92, 0.78)
                node.lbl:SetTextColor(0.84, 0.76, 0.62)
            else
                node.halo:Hide()
                node.dot:SetSize(22, 22)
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
                    GameTooltip:AddLine(a.hasSnap and L["已有装备快照 — 点击进入「时光试衣镜」"] or L["点击打开「时光试衣镜」浏览等级成长"], 0.52, 0.92, 0.86)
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
            self.tickRightTxt:SetText(string.format(L["探索 %s · 差 %d 处制霸 ›"], near1.zoneName or near1.name, rem))
        else
            self.tickRightTxt:SetText(L["探索双大陆 43 处秘境 ›"])
        end

        -- Refresh Context-Aware #1 "Next Best Action" Bar
        if self.nextActionBar then
            local topRec = (AC.NextAction and AC.NextAction.GetTopAction)
                and AC.NextAction.GetTopAction(charKey) or nil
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

        local secTag = ((eval.secretUnlocked or 0) > 0) and string.format(" |cFFFF6E6E+%d|r", eval.secretUnlocked) or ""
        self.doors[1].big:SetText(string.format("%d |cFF8A7E6A/ %d|r", eval.unlocked or 0, eval.total or 58) .. secTag)
        local nextSeal = nil
        for _, s in ipairs(eval.stamps or {}) do
            if not s.isMaxed and not s.isSecret and (not nextSeal or (s.pct or 0) > (nextSeal.pct or 0)) then
                nextSeal = s
            end
        end
        local cr = eval.collectorRank or { title = L["初入艾泽集邮客"], hex = "|cFFD49664" }
        self.doors[1].mid:SetText(nextSeal and string.format(L["冲刺：%s %d%%"], nextSeal.nextName or nextSeal.name, nextSeal.pct or 0) or L["全印章传世圆满！"])
        self.doors[1].foot:SetText(string.format("%s★ %d/%d · %d%s|r",
            cr.hex or "|cFFF8D264", eval.earnedStars or 0, eval.totalStars or 277, eval.score or 0, L["分"]))

        local legSum = hp.summary or {}
        self.doors[2].big:SetText(string.format("%d |cFF8A7E6A/ %d|r", legSum.zoneExploreCompleted or 0, legSum.zoneExploreTotal or 43))
        self.doors[2].mid:SetText(string.format(L["差 1-3 处可制霸：%d 图"], #(hp.nearZones or {})))
        self.doors[2].foot:SetText(string.format(L["%d 航次 · 踏足 %d 图"], ov.totalFlights or 0, ov.zonesVisited or 0))

        self.doors[3].big:SetText(string.format("%d |cFF8A7E6A%s|r", #snapLevels, L["级定格"]))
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

