-- Azeroth Chronicle: Combat-Safe 3-Tier Companion Ceremony & Event Alert System (v0.3.0)
--   * Tier 1: Level-Up & Boss First-Kill Ceremony Modal (deferred in combat, pops 1.5s after combat ends)
--   * Tier 2: Milestone Banners (Nemesis Revenge / Wealth / Gear Breakthrough / Quest Milestones, 8s countdown, hover-pause, 0 idle OnUpdate)
--   * Tier 3: Subtle Micro-Pills docked above Option B Companion Card HUD (with anti-spam cooldown)
--   * Zero taint, zero protected API calls, built-in /ac test preview suite.

local _, AC = ...
local L = AC.L

local Alerts = {}
AC.Alerts = Alerts

local MEDIA = "Interface\\AddOns\\ForeverTale\\Media\\"

local ceremonyQueue = {}
local bannerQueue = {}
local pillCooldowns = {}
local activeCeremony = nil
local activeBanner = nil
local pillTimer = nil
local combatDeferredTimer = nil

local function ApplyBox(frame, bg, border, edgeSize)
    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            tile = false,
            edgeSize = edgeSize or 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 0.96)
        frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 0.90)
    end
end

local function AddGoldCorners(parent, len, color)
    len = len or 12
    local thick = 2
    local c = color or { 0.94, 0.78, 0.42, 0.98 }
    local specs = {
        { "TOPLEFT", 0, 0, len, thick }, { "TOPLEFT", 0, 0, thick, len },
        { "TOPRIGHT", 0, 0, len, thick }, { "TOPRIGHT", 0, 0, thick, len },
        { "BOTTOMLEFT", 0, 0, len, thick }, { "BOTTOMLEFT", 0, 0, thick, len },
        { "BOTTOMRIGHT", 0, 0, len, thick }, { "BOTTOMRIGHT", 0, 0, thick, len },
    }
    parent._corners = {}
    for _, s in ipairs(specs) do
        local t = parent:CreateTexture(nil, "OVERLAY")
        t:SetPoint(s[1], parent, s[1], s[2], s[3])
        t:SetSize(s[4], s[5])
        t:SetColorTexture(c[1], c[2], c[3], c[4])
        table.insert(parent._corners, t)
    end
end

local function CreateActionBtn(parent, label, w, h, primary, onClick)
    local btn = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    btn:SetSize(w, h)
    if primary then
        ApplyBox(btn, { 0.85, 0.65, 0.24, 1 }, { 0.98, 0.84, 0.46, 1 }, 1)
    else
        ApplyBox(btn, { 0.14, 0.12, 0.10, 0.96 }, { 0.68, 0.54, 0.28, 0.90 }, 1)
    end
    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.label:SetPoint("CENTER", 0, 0)
    btn.label:SetText(label)
    if primary then
        btn.label:SetTextColor(0.10, 0.08, 0.04)
    else
        btn.label:SetTextColor(0.93, 0.85, 0.66)
    end
    btn:SetScript("OnEnter", function(self)
        if primary then
            self:SetBackdropColor(0.95, 0.76, 0.34, 1)
        else
            self:SetBackdropColor(0.24, 0.19, 0.12, 1)
            self:SetBackdropBorderColor(0.96, 0.78, 0.36, 1)
        end
    end)
    btn:SetScript("OnLeave", function(self)
        if primary then
            self:SetBackdropColor(0.85, 0.65, 0.24, 1)
        else
            self:SetBackdropColor(0.14, 0.12, 0.10, 0.96)
            self:SetBackdropBorderColor(0.68, 0.54, 0.28, 0.90)
        end
    end)
    btn:SetScript("OnClick", onClick)
    return btn
end

local function PlayAudioCue(cueKey, opts)
    if AC.Audio and AC.Audio.Play then
        AC.Audio.Play(cueKey, opts)
    end
end

local function ResolvePillAudioCue(key)
    if type(key) ~= "string" then return nil end
    if key == "armory_unlock" or key == "transmog_unlock" or key == "test_pill" then
        return "wardrobe_unlock"
    elseif key == "sprint_90" then
        return "sprint_90"
    elseif key:find("reunion", 1, true) then
        return "companion_reunion"
    elseif key:find("explore", 1, true) then
        return "explore_radar"
    end
    return nil
end

local function IsInCombatNow()
    return AC.SafeBool(AC.SafeCall(InCombatLockdown)) == true
end

-- ============================================================================
-- Tier 3: Top-Center Companion Pill (impossible to miss, click-through, auto-stacks below banners!)
-- ============================================================================

local function AnchorPillTopCenter(p)
    if not p then return end
    p:ClearAllPoints()
    if Alerts.bannerFrame and Alerts.bannerFrame:IsShown() then
        p:SetPoint("TOP", Alerts.bannerFrame, "BOTTOM", 0, -10)
    elseif Alerts.rivalBanner and Alerts.rivalBanner:IsShown() then
        p:SetPoint("TOP", Alerts.rivalBanner, "BOTTOM", 0, -10)
    else
        p:SetPoint("TOP", UIParent, "TOP", 0, -192)
    end
end

function Alerts.NotifyPill(key, iconPath, text, cooldownSec)
    if not AC.GetSetting("alertPill") then
        return
    end
    if not text or text == "" then
        return
    end
    local now = AC.Now()
    if key and cooldownSec and cooldownSec > 0 then
        local last = pillCooldowns[key] or 0
        if (now - last) < cooldownSec then
            return
        end
        pillCooldowns[key] = now
    end

    if not Alerts.pillFrame then
        local p = CreateFrame("Frame", "ForeverTaleCompanionPill", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        p:SetHeight(34)
        p:SetFrameStrata("HIGH")
        p:EnableMouse(false)
        ApplyBox(p, { 0.095, 0.084, 0.068, 0.95 }, { 0.86, 0.68, 0.30, 0.96 }, 1)
        AddGoldCorners(p, 7)

        p.icon = p:CreateTexture(nil, "ARTWORK")
        p.icon:SetSize(20, 20)
        p.icon:SetPoint("LEFT", p, "LEFT", 12, 0)
        p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        p.text = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        p.text:SetPoint("LEFT", p.icon, "RIGHT", 9, 0)
        p.text:SetJustifyH("LEFT")
        p.text:SetWordWrap(false)
        p.text:SetTextColor(0.99, 0.88, 0.56)
        p:Hide()
        Alerts.pillFrame = p
    end

    local p = Alerts.pillFrame
    p.icon:SetTexture(iconPath or AC.LOGO_TEXTURE)
    p.text:SetText(text)
    local strW = (p.text.GetUnboundedStringWidth and p.text:GetUnboundedStringWidth()) or p.text:GetStringWidth() or 180
    local w = math.max(240, math.min(540, math.ceil(strW) + 54))
    p:SetWidth(w)
    AnchorPillTopCenter(p)
    p:SetAlpha(IsInCombatNow() and 0.62 or 0.98)
    p:Show()

    local pillCue = ResolvePillAudioCue(key)
    if pillCue then
        PlayAudioCue(pillCue)
    end

    if pillTimer and pillTimer.Cancel then
        pillTimer:Cancel()
    end
    pillTimer = C_Timer.NewTimer(6.0, function()
        if Alerts.pillFrame then
            Alerts.pillFrame:Hide()
        end
    end)
end

-- ============================================================================
-- Tier 2: Milestone & Ceremonial Unlock Toast (Wax Seals / Heritage / Milestones)
-- Features: 6 rank palettes, circular glowing wax-seal medallion, smooth drop-in
-- + luminous sheen sweep, native fanfare sound, hover-pause, 0 idle OnUpdate!
-- ============================================================================

local BANNER_PALETTES = {
    gold = {
        bg      = { 0.095, 0.084, 0.068, 0.97 },
        border  = { 0.88,  0.68,  0.30,  0.98 },
        corner  = { 1.00,  0.84,  0.44,  1.00 },
        ribbon  = { 0.20,  0.15,  0.07,  0.96 },
        ring    = { 0.98,  0.80,  0.34,  1.00 },
        bar     = { 0.95,  0.74,  0.28 },
        title   = { 1.00,  0.88,  0.54 },
        tag     = { 0.98,  0.82,  0.44 },
        sheen   = { 1.00,  0.92,  0.62 },
    },
    teal = {
        bg      = { 0.056, 0.092, 0.096, 0.97 },
        border  = { 0.28,  0.76,  0.72,  0.98 },
        corner  = { 0.46,  0.94,  0.90,  1.00 },
        ribbon  = { 0.07,  0.18,  0.19,  0.96 },
        ring    = { 0.34,  0.92,  0.88,  1.00 },
        bar     = { 0.30,  0.82,  0.78 },
        title   = { 0.66,  0.98,  0.94 },
        tag     = { 0.48,  0.94,  0.88 },
        sheen   = { 0.70,  1.00,  0.96 },
    },
    bronze = {
        bg      = { 0.105, 0.076, 0.058, 0.97 },
        border  = { 0.80,  0.52,  0.30,  0.96 },
        corner  = { 0.94,  0.66,  0.42,  1.00 },
        ribbon  = { 0.20,  0.12,  0.07,  0.96 },
        ring    = { 0.86,  0.56,  0.32,  1.00 },
        bar     = { 0.86,  0.56,  0.32 },
        title   = { 0.98,  0.80,  0.60 },
        tag     = { 0.94,  0.68,  0.44 },
        sheen   = { 1.00,  0.84,  0.66 },
    },
    silver = {
        bg      = { 0.078, 0.088, 0.105, 0.97 },
        border  = { 0.68,  0.76,  0.86,  0.96 },
        corner  = { 0.88,  0.93,  1.00,  1.00 },
        ribbon  = { 0.13,  0.16,  0.22,  0.96 },
        ring    = { 0.78,  0.86,  0.96,  1.00 },
        bar     = { 0.74,  0.82,  0.94 },
        title   = { 0.92,  0.96,  1.00 },
        tag     = { 0.80,  0.88,  0.98 },
        sheen   = { 0.94,  0.98,  1.00 },
    },
    purple = {
        bg      = { 0.095, 0.060, 0.125, 0.97 },
        border  = { 0.72,  0.44,  0.96,  0.98 },
        corner  = { 0.90,  0.72,  1.00,  1.00 },
        ribbon  = { 0.18,  0.09,  0.26,  0.96 },
        ring    = { 0.80,  0.50,  1.00,  1.00 },
        bar     = { 0.78,  0.48,  0.98 },
        title   = { 0.94,  0.80,  1.00 },
        tag     = { 0.98,  0.82,  0.48 },
        sheen   = { 0.94,  0.78,  1.00 },
    },
    crimson = {
        bg      = { 0.125, 0.048, 0.052, 0.98 },
        border  = { 0.92,  0.30,  0.28,  0.98 },
        corner  = { 1.00,  0.76,  0.38,  1.00 },
        ribbon  = { 0.24,  0.07,  0.08,  0.96 },
        ring    = { 0.98,  0.34,  0.30,  1.00 },
        bar     = { 0.96,  0.36,  0.30 },
        title   = { 1.00,  0.86,  0.64 },
        tag     = { 1.00,  0.52,  0.44 },
        sheen   = { 1.00,  0.72,  0.48 },
    },
}

local function DrainBannerQueue()
    if activeBanner or #bannerQueue == 0 then
        return
    end
    local payload = table.remove(bannerQueue, 1)
    activeBanner = payload

    if not Alerts.bannerFrame then
        local b = CreateFrame("Frame", "ForeverTaleMilestoneBanner", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        b:SetSize(496, 94)
        b:SetPoint("TOP", UIParent, "TOP", 0, -172)
        b:SetFrameStrata("HIGH")
        b:EnableMouse(true)
        if b.SetClipsChildren then b:SetClipsChildren(true) end
        ApplyBox(b, BANNER_PALETTES.gold.bg, BANNER_PALETTES.gold.border, 2)
        AddGoldCorners(b, 12)

        -- Subtle top ceremonial header ribbon (shown in ceremony style)
        local ribbon = CreateFrame("Frame", nil, b, BackdropTemplateMixin and "BackdropTemplate" or nil)
        ribbon:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
        ribbon:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -2)
        ribbon:SetHeight(22)
        ApplyBox(ribbon, BANNER_PALETTES.gold.ribbon, { 0.45, 0.36, 0.22, 0.45 }, 1)
        b.ribbon = ribbon

        b.tagText = ribbon:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.tagText:SetPoint("LEFT", ribbon, "LEFT", 14, 0)
        b.tagText:SetJustifyH("LEFT")
        b.tagText:SetWordWrap(false)

        b.scoreText = ribbon:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.scoreText:SetPoint("RIGHT", ribbon, "RIGHT", -28, 0)
        b.scoreText:SetJustifyH("RIGHT")
        b.scoreText:SetWordWrap(false)

        -- Left Glowing Medallion (circular ring + emblem icon)
        local med = CreateFrame("Frame", nil, b)
        med:SetSize(56, 56)
        med:SetPoint("LEFT", b, "LEFT", 14, -9)
        b.medallion = med

        b.medTrack = med:CreateTexture(nil, "BACKGROUND")
        b.medTrack:SetAllPoints(med)
        b.medTrack:SetTexture(MEDIA .. "RingTrack.tga")

        b.medRingL = med:CreateTexture(nil, "OVERLAY")
        b.medRingL:SetAllPoints(med)
        b.medRingL:SetTexture(MEDIA .. "RingLeftHalfWhite.tga")

        b.medRingR = med:CreateTexture(nil, "OVERLAY")
        b.medRingR:SetAllPoints(med)
        b.medRingR:SetTexture(MEDIA .. "RingRightHalfWhite.tga")

        local iconBox = CreateFrame("Frame", nil, med, BackdropTemplateMixin and "BackdropTemplate" or nil)
        iconBox:SetSize(38, 38)
        iconBox:SetPoint("CENTER", med, "CENTER", 0, 0)
        ApplyBox(iconBox, { 0.12, 0.10, 0.08, 1 }, { 0.82, 0.64, 0.30, 0.90 }, 1)
        b.iconBox = iconBox

        b.icon = iconBox:CreateTexture(nil, "ARTWORK")
        b.icon:SetPoint("TOPLEFT", 2, -2)
        b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        b.title = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        b.title:SetPoint("TOPLEFT", med, "TOPRIGHT", 12, -2)
        b.title:SetPoint("RIGHT", b, "RIGHT", -142, 0)
        b.title:SetJustifyH("LEFT")
        b.title:SetWordWrap(false)

        b.subtitle = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.subtitle:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -5)
        b.subtitle:SetPoint("RIGHT", b, "RIGHT", -142, 0)
        b.subtitle:SetJustifyH("LEFT")
        b.subtitle:SetWordWrap(false)
        b.subtitle:SetTextColor(0.84, 0.80, 0.72)

        b.metaLine = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.metaLine:SetPoint("TOPLEFT", b.subtitle, "BOTTOMLEFT", 0, -4)
        b.metaLine:SetPoint("RIGHT", b, "RIGHT", -142, 0)
        b.metaLine:SetJustifyH("LEFT")
        b.metaLine:SetWordWrap(false)
        b.metaLine:SetTextColor(0.95, 0.82, 0.48)

        -- Luminous entrance sheen flash (sweeps smoothly left -> right on pop!)
        local sheen = b:CreateTexture(nil, "OVERLAY")
        sheen:SetTexture("Interface\\Buttons\\WHITE8x8")
        sheen:SetSize(64, 108)
        sheen:SetPoint("LEFT", b, "LEFT", -70, 0)
        sheen:SetBlendMode("ADD")
        sheen:SetAlpha(0)
        b.sheen = sheen

        local closeBtn = CreateFrame("Button", nil, b)
        closeBtn:SetSize(20, 20)
        closeBtn:SetPoint("TOPRIGHT", b, "TOPRIGHT", -5, -3)
        closeBtn:SetFrameLevel(b:GetFrameLevel() + 5)
        local xTxt = closeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        xTxt:SetPoint("CENTER")
        xTxt:SetText("×")
        xTxt:SetTextColor(0.75, 0.70, 0.62)
        closeBtn:SetScript("OnClick", function()
            Alerts.HideBanner()
        end)

        -- Right action buttons (context-aware: View / Share / Poster / Note)
        b.primaryBtn = CreateActionBtn(b, L["查看"], 56, 22, true, function()
            local p = activeBanner
            Alerts.HideBanner()
            if p and p.openTab and AC.OpenTab then
                AC.OpenTab(p.openTab, p.openSubTab)
            elseif AC.ShowPoster then
                AC.ShowPoster()
            end
        end)
        b.primaryBtn:SetPoint("RIGHT", b, "RIGHT", -16, -9)

        b.secondaryBtn = CreateActionBtn(b, L["晒公会"], 58, 22, false, function()
            local p = activeBanner
            if p and type(p.onShare) == "function" then
                p.onShare()
                Alerts.HideBanner()
            else
                Alerts.HideBanner()
                if AC.OpenQuickNoteDialog then
                    AC.OpenQuickNoteDialog()
                end
            end
        end)
        b.secondaryBtn:SetPoint("RIGHT", b.primaryBtn, "LEFT", -6, 0)

        b.progressBar = CreateFrame("StatusBar", nil, b)
        b.progressBar:SetHeight(3)
        b.progressBar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 2, 2)
        b.progressBar:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
        b.progressBar:SetStatusBarTexture(MEDIA .. "BarGrad.tga")
        b.progressBar:SetMinMaxValues(0, 1)

        b.paused = false
        b:SetScript("OnEnter", function(self) self.paused = true end)
        b:SetScript("OnLeave", function(self) self.paused = false end)
        b:Hide()
        Alerts.bannerFrame = b
    end

    local b = Alerts.bannerFrame
    local isCeremony = (payload.style == "ceremony")
    local pal = BANNER_PALETTES[payload.accent or "gold"] or BANNER_PALETTES.gold
    local ringCol = payload.ringRGB or pal.ring

    b:SetSize(isCeremony and 508 or 468, isCeremony and 98 or 76)
    b:SetBackdropColor(pal.bg[1], pal.bg[2], pal.bg[3], pal.bg[4])
    b:SetBackdropBorderColor(pal.border[1], pal.border[2], pal.border[3], pal.border[4])
    if b._corners then
        for i = 1, #b._corners do
            b._corners[i]:SetColorTexture(pal.corner[1], pal.corner[2], pal.corner[3], pal.corner[4])
        end
    end

    b.medRingL:SetVertexColor(ringCol[1], ringCol[2], ringCol[3], ringCol[4] or 1)
    b.medRingR:SetVertexColor(ringCol[1], ringCol[2], ringCol[3], ringCol[4] or 1)
    b.iconBox:SetBackdropBorderColor(pal.border[1], pal.border[2], pal.border[3], 0.92)
    b.icon:SetTexture(payload.icon or AC.LOGO_TEXTURE)

    if isCeremony then
        b.ribbon:SetBackdropColor(pal.ribbon[1], pal.ribbon[2], pal.ribbon[3], pal.ribbon[4])
        b.ribbon:SetBackdropBorderColor(pal.border[1], pal.border[2], pal.border[3], 0.45)
        b.ribbon:Show()
        b.tagText:SetText(payload.tag or L["★ 荣耀里程碑 ★"])
        b.tagText:SetTextColor(pal.tag[1], pal.tag[2], pal.tag[3])
        b.scoreText:SetText(payload.scoreText or "")
        b.scoreText:SetTextColor(pal.corner[1], pal.corner[2], pal.corner[3])

        b.medallion:ClearAllPoints()
        b.medallion:SetPoint("LEFT", b, "LEFT", 14, -10)
        b.medTrack:Show()
        b.medRingL:Show()
        b.medRingR:Show()
        b.title:ClearAllPoints()
        b.title:SetPoint("TOPLEFT", b.medallion, "TOPRIGHT", 12, -2)
        b.title:SetPoint("RIGHT", b, "RIGHT", -144, 0)
        b.metaLine:SetText(payload.starsText or "")
        b.metaLine:SetShown((payload.starsText or "") ~= "")
    else
        b.ribbon:Hide()
        b.medallion:ClearAllPoints()
        b.medallion:SetPoint("LEFT", b, "LEFT", 12, 1)
        b.medTrack:Hide()
        b.medRingL:Hide()
        b.medRingR:Hide()
        b.title:ClearAllPoints()
        b.title:SetPoint("TOPLEFT", b.medallion, "TOPRIGHT", 10, -8)
        b.title:SetPoint("RIGHT", b, "RIGHT", -144, 0)
        b.metaLine:Hide()
    end

    b.title:SetText(payload.title or L["重要里程碑"])
    b.title:SetTextColor(pal.title[1], pal.title[2], pal.title[3])
    b.subtitle:SetText(payload.subtitle or "")

    -- Configure right-side action buttons cleanly
    local showPrimary, showSecondary = false, false
    if payload.openTab then
        b.primaryBtn.label:SetText(L["查看"])
        b.primaryBtn:SetWidth(54)
        showPrimary = true
    elseif payload.allowPoster then
        b.primaryBtn.label:SetText(L["生成战报"])
        b.primaryBtn:SetWidth(68)
        showPrimary = true
    end
    if type(payload.onShare) == "function" then
        b.secondaryBtn.label:SetText(L["晒公会"])
        b.secondaryBtn:SetWidth(56)
        showSecondary = true
    elseif payload.allowNote then
        b.secondaryBtn.label:SetText(L["记一笔"])
        b.secondaryBtn:SetWidth(52)
        showSecondary = true
    end

    local btnY = isCeremony and -10 or 0
    b.primaryBtn:ClearAllPoints()
    b.primaryBtn:SetPoint("RIGHT", b, "RIGHT", -16, btnY)
    b.primaryBtn:SetShown(showPrimary)
    b.secondaryBtn:ClearAllPoints()
    if showPrimary then
        b.secondaryBtn:SetPoint("RIGHT", b.primaryBtn, "LEFT", -6, 0)
    else
        b.secondaryBtn:SetPoint("RIGHT", b, "RIGHT", -16, btnY)
    end
    b.secondaryBtn:SetShown(showSecondary)

    b.progressBar:SetStatusBarColor(pal.bar[1], pal.bar[2], pal.bar[3], 0.96)
    b.progressBar:SetValue(1)

    -- Play tiered Blizzard native fanfare via unified Audio engine!
    local bannerCue = payload.soundCue
    if not bannerCue then
        if payload.isGrand == true or payload.isSecret == true or payload.accent == "purple" then
            bannerCue = "glory_epic"
        elseif payload.accent == "crimson" and not isCeremony then
            bannerCue = "glory_revenge"
        elseif payload.accent == "crimson" then
            bannerCue = "glory_epic"
        else
            bannerCue = "glory_achieve"
        end
    end
    PlayAudioCue(bannerCue, payload.isTest and { force = true } or nil)

    local duration = payload.duration or (isCeremony and 9.0 or 8.0)
    local remaining = duration
    local age = 0
    local accum = 0
    local targetAlpha = IsInCombatNow() and 0.62 or 1.0
    local baseY = -172
    local cardW = b:GetWidth() or 496

    b.paused = false
    b:ClearAllPoints()
    b:SetPoint("TOP", UIParent, "TOP", 0, baseY + 26)
    b:SetAlpha(0.05)
    b.sheen:SetVertexColor(pal.sheen[1], pal.sheen[2], pal.sheen[3])
    b.sheen:SetAlpha(0)
    b:Show()
    if Alerts.pillFrame and Alerts.pillFrame:IsShown() then
        AnchorPillTopCenter(Alerts.pillFrame)
    end

    -- Temporary animation + countdown OnUpdate (detached immediately on Hide -> 0 idle OnUpdate!)
    b:SetScript("OnUpdate", function(self, elapsed)
        age = age + elapsed
        -- Smooth 0.30s ease-out drop-in + fade-in
        if age <= 0.32 then
            local t = math.min(1, age / 0.30)
            local ease = 1 - ((1 - t) * (1 - t) * (1 - t))
            self:ClearAllPoints()
            self:SetPoint("TOP", UIParent, "TOP", 0, baseY + 26 * (1 - ease))
            self:SetAlpha(targetAlpha * ease)
        elseif not self._settled then
            self._settled = true
            self:ClearAllPoints()
            self:SetPoint("TOP", UIParent, "TOP", 0, baseY)
            self:SetAlpha(targetAlpha)
        end

        -- Luminous diagonal/horizontal sheen sweep from 0.08s -> 0.68s
        if age >= 0.08 and age <= 0.70 then
            local st = (age - 0.08) / 0.60
            local sx = -70 + (cardW + 140) * math.min(1, st)
            local sa = math.sin(math.min(1, st) * math.pi) * (isCeremony and 0.32 or 0.20)
            self.sheen:ClearAllPoints()
            self.sheen:SetPoint("LEFT", self, "LEFT", sx, 0)
            self.sheen:SetAlpha(sa)
        elseif self.sheen:GetAlpha() > 0 then
            self.sheen:SetAlpha(0)
        end

        if self.paused then
            return
        end
        accum = accum + elapsed
        if accum < 0.05 then
            return
        end
        remaining = remaining - accum
        accum = 0
        if remaining <= 0 then
            Alerts.HideBanner()
        else
            self.progressBar:SetValue(remaining / duration)
        end
    end)
    b._settled = false
end

function Alerts.HideBanner()
    if Alerts.bannerFrame then
        Alerts.bannerFrame:SetScript("OnUpdate", nil)
        if Alerts.bannerFrame.sheen then Alerts.bannerFrame.sheen:SetAlpha(0) end
        Alerts.bannerFrame:Hide()
    end
    activeBanner = nil
    if Alerts.pillFrame and Alerts.pillFrame:IsShown() then
        AnchorPillTopCenter(Alerts.pillFrame)
    end
    if #bannerQueue > 0 then
        C_Timer.After(0.4, DrainBannerQueue)
    end
end

function Alerts.NotifyBanner(payload)
    if not AC.GetSetting("alertBanner") then
        return
    end
    table.insert(bannerQueue, payload)
    DrainBannerQueue()
end

-- Backward-compatible alias so ShowBanner callers also route to the unified ceremony toast
Alerts.ShowBanner = Alerts.NotifyBanner

-- ============================================================================
-- Tier 1: Combat-Safe Ceremony Confirmation Modal (Level-Up & Boss First-Kill)
-- ============================================================================

local function BuildCeremonyModal()
    if Alerts.ceremonyFrame then
        return Alerts.ceremonyFrame
    end

    local f = CreateFrame("Frame", "ForeverTaleCeremonyModal", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(486, 376)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 52)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetClampedToScreen(true)
    ApplyBox(f, { 0.095, 0.086, 0.075, 0.98 }, { 0.80, 0.62, 0.28, 0.98 }, 2)
    AddGoldCorners(f, 14)

    -- Header bar
    local hdr = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    hdr:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
    hdr:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    hdr:SetHeight(36)
    ApplyBox(hdr, { 0.15, 0.12, 0.09, 0.98 }, { 0.45, 0.36, 0.22, 0.80 }, 1)

    f.headerTitle = hdr:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.headerTitle:SetPoint("CENTER", hdr, "CENTER", 0, 0)
    f.headerTitle:SetTextColor(0.96, 0.82, 0.48)

    -- Glowing circular emblem
    local badge = CreateFrame("Frame", nil, f)
    badge:SetSize(72, 72)
    badge:SetPoint("TOP", hdr, "BOTTOM", 0, -14)
    local ring = badge:CreateTexture(nil, "ARTWORK")
    ring:SetAllPoints(badge)
    ring:SetTexture(MEDIA .. "RingTrack.tga")
    local glow = badge:CreateTexture(nil, "OVERLAY")
    glow:SetAllPoints(badge)
    glow:SetTexture(MEDIA .. "RingLeftHalf.tga")
    local glow2 = badge:CreateTexture(nil, "OVERLAY")
    glow2:SetAllPoints(badge)
    glow2:SetTexture(MEDIA .. "RingRightHalf.tga")

    f.badgeText = badge:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    f.badgeText:SetPoint("CENTER", badge, "CENTER", 0, 0)
    f.badgeText:SetTextColor(0.98, 0.88, 0.58)
    f.badge = badge

    f.titleText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.titleText:SetPoint("TOP", badge, "BOTTOM", 0, -8)
    f.titleText:SetTextColor(0.97, 0.90, 0.74)

    f.subtitleText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.subtitleText:SetPoint("TOP", f.titleText, "BOTTOM", 0, -6)
    f.subtitleText:SetWidth(442)
    f.subtitleText:SetTextColor(0.72, 0.67, 0.58)

    -- 3-Column Mini Stats Strip (shown on level-up)
    f.statsRow = CreateFrame("Frame", nil, f)
    f.statsRow:SetSize(446, 56)
    f.statsRow:SetPoint("TOP", f.subtitleText, "BOTTOM", 0, -14)
    f.statBoxes = {}
    for i = 1, 3 do
        local box = CreateFrame("Frame", nil, f.statsRow, BackdropTemplateMixin and "BackdropTemplate" or nil)
        box:SetSize(142, 54)
        box:SetPoint("LEFT", f.statsRow, "LEFT", (i - 1) * 152, 0)
        ApplyBox(box, { 0.07, 0.065, 0.058, 0.95 }, { 0.34, 0.28, 0.20, 0.80 }, 1)

        local lbl = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("TOP", box, "TOP", 0, -9)
        lbl:SetTextColor(0.64, 0.60, 0.52)

        local val = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        val:SetPoint("BOTTOM", box, "BOTTOM", 0, 10)
        val:SetTextColor(0.95, 0.84, 0.52)

        f.statBoxes[i] = { box = box, label = lbl, value = val }
    end

    -- Real-Data Insight Strip (zero guessed game rules!)
    f.insightBox = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f.insightBox:SetSize(446, 30)
    f.insightBox:SetPoint("TOP", f.statsRow, "BOTTOM", 0, -10)
    ApplyBox(f.insightBox, { 0.14, 0.11, 0.07, 0.92 }, { 0.56, 0.44, 0.24, 0.80 }, 1)
    f.insightText = f.insightBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.insightText:SetPoint("LEFT", f.insightBox, "LEFT", 12, 0)
    f.insightText:SetPoint("RIGHT", f.insightBox, "RIGHT", -12, 0)
    f.insightText:SetJustifyH("LEFT")
    f.insightText:SetWordWrap(false)
    f.insightText:SetTextColor(0.95, 0.82, 0.48)

    -- Optional Mood Input Box
    f.moodInput = CreateFrame("EditBox", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f.moodInput:SetSize(446, 32)
    f.moodInput:SetPoint("BOTTOM", f, "BOTTOM", 0, 56)
    f.moodInput:SetAutoFocus(false)
    f.moodInput:SetFontObject("GameFontHighlightSmall")
    f.moodInput:SetTextInsets(10, 10, 4, 4)
    f.moodInput:SetMaxLetters(140)
    ApplyBox(f.moodInput, { 0.05, 0.045, 0.04, 1 }, { 0.44, 0.36, 0.24, 0.85 }, 1)

    local ph = f.moodInput:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ph:SetPoint("LEFT", f.moodInput, "LEFT", 10, 0)
    ph:SetTextColor(0.50, 0.46, 0.40)
    ph:SetText(L["写一句此刻的心情（选填，将随本级档案永久保存）..."])
    f.moodInput:SetScript("OnTextChanged", function(self)
        ph:SetShown((self:GetText() or "") == "")
    end)

    local function ConfirmArchive()
        local mood = (f.moodInput:GetText() or ""):match("^%s*(.-)%s*$")
        if mood ~= "" and activeCeremony then
            if activeCeremony.milestone and type(activeCeremony.milestone) == "table" then
                activeCeremony.milestone.detail = activeCeremony.milestone.detail or {}
                activeCeremony.milestone.detail.moodNote = mood
            end
            if not activeCeremony.isTest then
                AC.AddMilestone("custom_note", mood, { source = activeCeremony.kind or "ceremony" }, false)
                AC.Print(L["已将此刻心情收入物语：|cFFFFE8A3"] .. mood .. "|r")
            else
                AC.Print(L["（预览模式）已体验心情记录："] .. mood)
            end
        end
        f.moodInput:SetText("")
        f.moodInput:ClearFocus()
        f:Hide()
        activeCeremony = nil
        if #ceremonyQueue > 0 then
            C_Timer.After(0.5, Alerts.TryShowNextCeremony)
        end
    end

    f.moodInput:SetScript("OnEnterPressed", ConfirmArchive)
    f.moodInput:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)

    -- Footer hint & buttons
    local footHint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    footHint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 20, 20)
    footHint:SetTextColor(0.56, 0.52, 0.46)
    footHint:SetText(L["战斗中自动暂存 · 留空点确认即留档"])

    local confirmBtn = CreateActionBtn(f, L["收入物语"], 96, 28, true, ConfirmArchive)
    confirmBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -20, 14)

    local shotBtn = CreateActionBtn(f, L["留影截图"], 86, 28, false, function()
        if type(Screenshot) == "function" then
            pcall(Screenshot)
            AC.Print(L["已留影截图！同步本机时将自动与本次里程碑关联。"])
        end
    end)
    shotBtn:SetPoint("RIGHT", confirmBtn, "LEFT", -8, 0)

    f:Hide()
    Alerts.ceremonyFrame = f
    return f
end

function Alerts.TryShowNextCeremony()
    if activeCeremony or #ceremonyQueue == 0 then
        return
    end
    if IsInCombatNow() then
        return
    end

    local payload = table.remove(ceremonyQueue, 1)
    activeCeremony = payload

    local f = BuildCeremonyModal()
    local isLevelUp = (payload.kind == "levelup")

    if payload.isEpic then
        f:SetBackdropBorderColor(1.0, 0.80, 0.28, 1.0)
        f.headerTitle:SetText(L["★ 艾泽拉斯史诗里程碑 · 整十级盛典 ★"])
    elseif isLevelUp then
        f:SetBackdropBorderColor(0.80, 0.62, 0.28, 0.98)
        f.headerTitle:SetText(L["艾泽拉斯成长里程碑 · 升级纪念"])
    else
        f:SetBackdropBorderColor(0.86, 0.48, 0.24, 0.98)
        f.headerTitle:SetText(L["艾泽拉斯荣耀时刻 · 首领首杀纪念"])
    end

    f.badgeText:SetText(payload.badgeText or "★")
    f.titleText:SetText(payload.title or L["成长里程碑"])
    f.subtitleText:SetText(payload.subtitle or "")

    if isLevelUp then
        f:SetHeight(376)
        f.statsRow:Show()
        f.statBoxes[1].label:SetText(payload.stat1Label or L["上一级耗时"])
        f.statBoxes[1].value:SetText(payload.stat1Val or "--")
        f.statBoxes[2].label:SetText(payload.stat2Label or L["主战场地图"])
        f.statBoxes[2].value:SetText(payload.stat2Val or "--")
        f.statBoxes[3].label:SetText(payload.stat3Label or L["本级战绩"])
        f.statBoxes[3].value:SetText(payload.stat3Val or "--")
        if payload.insight and payload.insight ~= "" then
            f.insightBox:Show()
            f.insightText:SetText(payload.insight)
        else
            f.insightBox:Hide()
        end
    else
        f:SetHeight(274)
        f.statsRow:Hide()
        f.insightBox:Hide()
    end

    f.moodInput:SetText("")
    f:Show()
    local cerCue = (payload.isEpic == true or payload.kind == "boss") and "glory_epic" or "glory_achieve"
    PlayAudioCue(cerCue, payload.isTest and { force = true } or nil)
end

function Alerts.NotifyCeremony(payload)
    if not AC.GetSetting("alertCeremony") then
        return
    end
    table.insert(ceremonyQueue, payload)

    if IsInCombatNow() and not payload.isTest then
        -- Never obstruct combat! Flash subtle Tier 3 receipt and defer until combat ends.
        local label = payload.level and (L["已记下 Lv."] .. tostring(payload.level) .. L[" 纪念，脱战后为你展开"])
            or L["已记下荣耀纪念，脱战后为你展开"]
        Alerts.NotifyPill("combat_defer", AC.LOGO_TEXTURE, label)
        return
    end

    Alerts.TryShowNextCeremony()
end

-- Auto-flush deferred Tier 1 ceremonies 1.5s after leaving combat
AC.RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if #ceremonyQueue == 0 or activeCeremony then
        return
    end
    if combatDeferredTimer and combatDeferredTimer.Cancel then
        combatDeferredTimer:Cancel()
    end
    combatDeferredTimer = C_Timer.NewTimer(1.5, function()
        if not IsInCombatNow() then
            Alerts.TryShowNextCeremony()
        end
    end)
end)

-- ============================================================================
-- Built-in Preview Suite (/ac test levelup | boss | banner | pill)
-- ============================================================================

function Alerts.RunTest(kind)
    kind = (kind or "levelup"):lower()
    local lv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 25)
    local _, zone = AC.GetPlayerMapInfo()

    if kind == "levelup" then
        Alerts.NotifyCeremony({
            kind = "levelup",
            isTest = true,
            level = lv + 1,
            isEpic = ((lv + 1) % 10 == 0),
            title = string.format(L["恭喜晋升 Lv.%d！（预览）"], lv + 1),
            subtitle = string.format(L["%s · 临门一脚：完成任务《ForeverTale测试》"], zone),
            badgeText = tostring(lv + 1),
            stat1Label = string.format(L["Lv.%d 耗时"], lv),
            stat1Val = "2h 18m",
            stat2Label = L["主战场地图"],
            stat2Val = zone .. " (78%)",
            stat3Label = L["本级战绩"],
            stat3Val = L["任务 9 · 击杀 64"],
            insight = L["节奏洞察：本级比近 5 级平均耗时快了 14%，升级手感火热！"],
        })
    elseif kind == "boss" then
        Alerts.NotifyCeremony({
            kind = "boss",
            isTest = true,
            title = L["首领首杀纪念：范克里夫！（预览）"],
            subtitle = L["死亡矿井 · 5 人小队历时 2m 14s 击败"],
            badgeText = "BOSS",
        })
    elseif kind == "banner" then
        Alerts.NotifyBanner({
            icon = "Interface\\Icons\\INV_Sword_04",
            title = L["狭路雪耻：野外反杀宿敌！（预览）"],
            subtitle = L["在荆棘谷反杀敌对宿敌「暗影无痕」 · 当前战绩 1胜 2负"],
            accent = "gold",
            allowNote = true,
        })
    elseif kind == "pill" then
        Alerts.NotifyPill("test_pill", "Interface\\Icons\\Spell_Holy_BlessedRecovery",
            string.format(L["冲刺时刻！距离 Lv.%d 仅剩 10%% · 约 12m"], lv + 1))
    elseif kind == "rival" then
        Alerts.TriggerRivalAlert({
            name = L["暗影无痕"],
            classToken = "ROGUE",
            className = L["潜行者"],
            level = math.min(60, lv + 4),
            guild = L["血色十字军"],
            kills = 0,
            deaths = 2,
            note = L["荆棘谷守尸偷袭"],
        }, true)
    elseif kind == "stamp" or kind == "seal" then
        Alerts.NotifyBanner({
            style = "ceremony",
            isGrand = true,
            tag = L["★ 火漆印章进阶 · IV 阶史诗 ★"],
            scoreText = L["+60 印章分"],
            icon = "Interface\\Icons\\Achievement_Dungeon_GloryoftheRaider",
            title = L["【千锤百炼之刃】· 兵器传家（预览）"],
            subtitle = L["同一把武器陪伴征战超 20 小时、跨越 15 级并斩敌 800 次"],
            starsText = "|cFFA864FF★★★★|r|cFF4A4236☆|r  " .. L["史诗"],
            accent = "purple",
            openTab = "profile",
            openSubTab = "stamps",
            onShare = function()
                AC.Print(L["（预览模式）已体验一键分享火漆印章到公会！"])
            end,
            duration = 9.5,
        })
    elseif kind == "secret" or kind == "feat" then
        Alerts.NotifyBanner({
            style = "ceremony",
            isGrand = true,
            tag = L["★ 秘藏光辉启封 · 隐藏事迹 ★"],
            scoreText = L["+150 印章分"],
            icon = "Interface\\Icons\\INV_Misc_MonsterClaw_03",
            title = L["【艾尔文复仇者】· 隐藏光辉（预览）"],
            subtitle = L["曾被霍格击倒，又亲手将其踩在脚下完成雪耻"],
            starsText = "|cFFFF5A4A★ " .. L["秘藏光辉"] .. "|r",
            accent = "crimson",
            openTab = "profile",
            openSubTab = "stamps",
            onShare = function()
                AC.Print(L["（预览模式）已体验一键分享秘藏光辉事迹！"])
            end,
            duration = 10.0,
        })
    elseif kind == "heritage" or kind == "legacy" then
        Alerts.NotifyBanner({
            style = "ceremony",
            isGrand = true,
            tag = L["★ 薪火传承 · 全图探索制霸 ★"],
            scoreText = L["传承点 24/120"],
            icon = "Interface\\Icons\\INV_Misc_Map_01",
            title = L["【探索西部荒野】（预览）"],
            subtitle = string.format(L["在%s冒险 2h 27m 后完成探索传承"], zone),
            starsText = "◆ " .. L["艾泽拉斯探索"],
            accent = "teal",
            openTab = "catalog",
            openSubTab = "tablet",
            onShare = function()
                AC.Print(L["（预览模式）已体验一键分享薪火传承到公会！"])
            end,
            duration = 9.5,
        })
    elseif kind == "reunion" or kind == "ally" or kind == "companion" then
        if AC.Companions and AC.Companions.PreviewReunion then
            AC.Companions.PreviewReunion()
        end
    else
        AC.Print(L["预览命令：|cFFFFD100/ft test stamp|r | |cFFFFD100secret|r | |cFFFFD100heritage|r | |cFFFFD100levelup|r | |cFFFFD100boss|r | |cFFFFD100banner|r | |cFFFFD100pill|r | |cFFFFD100rival|r | |cFFFFD100reunion|r"])
    end
end

-- ============================================================================
-- Full-Screen Crimson Rival Proximity Alert (Zero Taint, Zero Idle OnUpdate)
-- ============================================================================

local rivalAlertCooldowns = {}

local function BuildRivalAlertFrames()
    if Alerts.rivalVignette and Alerts.rivalBanner then
        return Alerts.rivalVignette, Alerts.rivalBanner
    end

    -- 1. Full-screen pulsing crimson screen-edge glow (click-through, combat-safe!)
    local vig = CreateFrame("Frame", "ForeverTaleRivalVignette", UIParent)
    vig:SetAllPoints(UIParent)
    vig:SetFrameStrata("FULLSCREEN_DIALOG")
    vig:EnableMouse(false)

    local function MakeEdge(pt1, pt2, isHoriz, thick)
        local t = vig:CreateTexture(nil, "OVERLAY")
        t:SetPoint(pt1, vig, pt1, 0, 0)
        t:SetPoint(pt2, vig, pt2, 0, 0)
        if isHoriz then
            t:SetHeight(thick)
        else
            t:SetWidth(thick)
        end
        t:SetTexture("Interface\\Buttons\\WHITE8x8")
        if t.SetBlendMode then t:SetBlendMode("ADD") end
        return t
    end

    -- 3-layer crimson screen-edge vignette (soft outer wash + mid glow + crisp pulse rim)
    local edges = {
        { MakeEdge("TOPLEFT", "TOPRIGHT", true, 92),      0.78, 0.05, 0.06, 0.22 },
        { MakeEdge("BOTTOMLEFT", "BOTTOMRIGHT", true, 92),0.78, 0.05, 0.06, 0.22 },
        { MakeEdge("TOPLEFT", "BOTTOMLEFT", false, 92),   0.78, 0.05, 0.06, 0.22 },
        { MakeEdge("TOPRIGHT", "BOTTOMRIGHT", false, 92), 0.78, 0.05, 0.06, 0.22 },
        { MakeEdge("TOPLEFT", "TOPRIGHT", true, 42),      0.90, 0.09, 0.09, 0.36 },
        { MakeEdge("BOTTOMLEFT", "BOTTOMRIGHT", true, 42),0.90, 0.09, 0.09, 0.36 },
        { MakeEdge("TOPLEFT", "BOTTOMLEFT", false, 42),   0.90, 0.09, 0.09, 0.36 },
        { MakeEdge("TOPRIGHT", "BOTTOMRIGHT", false, 42), 0.90, 0.09, 0.09, 0.36 },
        { MakeEdge("TOPLEFT", "TOPRIGHT", true, 6),       1.00, 0.18, 0.14, 0.96 },
        { MakeEdge("BOTTOMLEFT", "BOTTOMRIGHT", true, 6), 1.00, 0.18, 0.14, 0.96 },
        { MakeEdge("TOPLEFT", "BOTTOMLEFT", false, 6),    1.00, 0.18, 0.14, 0.96 },
        { MakeEdge("TOPRIGHT", "BOTTOMRIGHT", false, 6),  1.00, 0.18, 0.14, 0.96 },
    }
    for _, e in ipairs(edges) do
        e[1]:SetVertexColor(e[2], e[3], e[4], e[5])
    end
    vig.edges = edges
    vig:Hide()
    Alerts.rivalVignette = vig

    -- 2. Top-Center Crimson Dramatic Alert Banner (click-through in combat so it never blocks)
    local b = CreateFrame("Frame", "ForeverTaleRivalBanner", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetSize(536, 86)
    b:SetPoint("TOP", UIParent, "TOP", 0, -104)
    b:SetFrameStrata("FULLSCREEN_DIALOG")
    b:EnableMouse(false)
    ApplyBox(b, { 0.14, 0.035, 0.035, 0.96 }, { 0.96, 0.22, 0.18, 0.98 }, 2)
    AddGoldCorners(b, 14, { 1.0, 0.32, 0.24, 1.0 })

    local iconBox = CreateFrame("Frame", nil, b, BackdropTemplateMixin and "BackdropTemplate" or nil)
    iconBox:SetSize(48, 48)
    iconBox:SetPoint("LEFT", 16, 0)
    ApplyBox(iconBox, { 0.22, 0.05, 0.05, 1 }, { 0.96, 0.26, 0.20, 0.95 }, 1)
    local ico = iconBox:CreateTexture(nil, "ARTWORK")
    ico:SetPoint("TOPLEFT", 2, -2)
    ico:SetPoint("BOTTOMRIGHT", -2, 2)
    ico:SetTexture("Interface\\Icons\\INV_Sword_04")
    ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    b.header = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    b.header:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 14, 2)
    b.header:SetPoint("RIGHT", -16, 0)
    b.header:SetJustifyH("LEFT")
    b.header:SetWordWrap(false)
    b.header:SetTextColor(1.0, 0.34, 0.26)

    b.who = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.who:SetPoint("TOPLEFT", b.header, "BOTTOMLEFT", 0, -5)
    b.who:SetPoint("RIGHT", -16, 0)
    b.who:SetJustifyH("LEFT")
    b.who:SetWordWrap(false)

    b.meta = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.meta:SetPoint("TOPLEFT", b.who, "BOTTOMLEFT", 0, -4)
    b.meta:SetPoint("RIGHT", -16, 0)
    b.meta:SetJustifyH("LEFT")
    b.meta:SetWordWrap(false)
    b.meta:SetTextColor(0.94, 0.84, 0.72)

    b:Hide()
    Alerts.rivalBanner = b
    return vig, b
end

function Alerts.TriggerRivalAlert(rival, isTest)
    if not rival or not rival.name or rival.name == "" then return false end
    if not isTest and not AC.GetSetting("alertRivalRadar") then
        return false
    end

    local key = rival.name:lower()
    local now = AC.Now()
    if not isTest then
        local last = rivalAlertCooldowns[key] or 0
        if (now - last) < 30 then
            return false
        end
        rivalAlertCooldowns[key] = now
    end

    local vig, b = BuildRivalAlertFrames()
    b.header:SetText(isTest and L["◆ 狭路相逢 · 宿敌现身附近！（预览）"] or L["◆ 狭路相逢 · 宿敌现身附近！"])

    local cr, cg, cb = AC.GetClassColorRGB(rival.classToken)
    local lvTxt = (rival.level and rival.level > 0) and ("Lv." .. tostring(rival.level)) or "Lv.??"
    local clsTxt = (rival.className and rival.className ~= "") and (" " .. rival.className) or ""
    local guildTxt = (rival.guild and rival.guild ~= "") and (" · <" .. rival.guild .. ">") or ""
    b.who:SetText(string.format(L["%s（%s%s%s）"], rival.name, lvTxt, clsTxt, guildTxt))
    b.who:SetTextColor(cr, cg, cb)

    local notePart = (rival.note and rival.note ~= "") and (L[" · 备注："] .. rival.note) or ""
    b.meta:SetText(string.format(L["交手战绩：%d胜 %d负%s"], rival.kills or 0, rival.deaths or 0, notePart))

    PlayAudioCue("rival_alert", isTest and { force = true } or nil)

    local duration = 4.6
    local elapsedTotal = 0
    local accum = 0
    vig:SetAlpha(1)
    b:SetAlpha(1)
    vig:Show()
    b:Show()

    -- Throttled 20Hz crimson pulse; immediately detached when alert finishes (0 idle CPU!)
    vig:SetScript("OnUpdate", function(self, elapsed)
        accum = accum + elapsed
        if accum < 0.05 then return end
        elapsedTotal = elapsedTotal + accum
        accum = 0
        if elapsedTotal >= duration then
            self:SetScript("OnUpdate", nil)
            self:Hide()
            b:Hide()
            return
        end
        local pulse = 0.38 + 0.62 * math.abs(math.sin(elapsedTotal * 4.8))
        local fade = (elapsedTotal > (duration - 0.9)) and math.max(0, (duration - elapsedTotal) / 0.9) or 1.0
        self:SetAlpha(pulse * fade)
        b:SetAlpha(fade)
    end)

    return true
end

-- ============================================================================
-- Tasteful Guild / Party Broadcast & 1-Click Share (Zero Spam, Opt-In Auto)
-- ============================================================================

local lastAutoBroadcastAt = 0
local sessionAnnounceHintShown = false

local function SendChatSafe(msg, channel)
    if not msg or msg == "" then return false end
    local sendFn = (C_ChatInfo and type(C_ChatInfo.SendChatMessage) == "function" and C_ChatInfo.SendChatMessage)
        or (type(SendChatMessage) == "function" and SendChatMessage)
    if not sendFn then return false end
    local ok = pcall(sendFn, msg, channel)
    return ok == true
end

function Alerts.BroadcastToGuild(msg, isManual, preferredChannel)
    if not msg or msg == "" then return false end
    local inGuild = (type(IsInGuild) == "function") and (AC.SafeBool(AC.SafeCall(IsInGuild)) == true)
    local inParty = (type(IsInGroup) == "function") and (AC.SafeBool(AC.SafeCall(IsInGroup)) == true)

    if not isManual then
        if not AC.GetSetting("guildAnnounce") or not inGuild then
            return false
        end
        local now = AC.Now()
        if (now - lastAutoBroadcastAt) < 20 then
            return false
        end
        lastAutoBroadcastAt = now
        local sent = SendChatSafe(msg, "GUILD")
        if sent and not sessionAnnounceHintShown then
            sessionAnnounceHintShown = true
            AC.Print(L["已自动向公会报喜（如需关闭可输入 |cFFFFD100/ft announce off|r，或在「设置」中取消勾选）。"])
        end
        return sent
    end

    local ch = (preferredChannel or ""):upper()
    if ch == "PARTY" then
        if inParty then
            return SendChatSafe(msg, "PARTY")
        end
        AC.Print(L["当前未在队伍中，预览内容："] .. msg)
        return false
    end

    if inGuild then
        local sent = SendChatSafe(msg, "GUILD")
        if sent then
            AC.Print(L["已发送至公会频道！"])
        end
        return sent
    elseif inParty then
        local sent = SendChatSafe(msg, "PARTY")
        if sent then
            AC.Print(L["当前未加入公会，已改为发送至小队频道！"])
        end
        return sent
    else
        AC.Print(L["当前未加入公会，预览播报内容："] .. msg)
        return false
    end
end

function Alerts.BuildShareSummary(charKey)
    local ov = AC.Analytics and AC.Analytics.GetOverview and AC.Analytics.GetOverview(charKey) or nil
    local leg = AC.Analytics and AC.Analytics.GetAccountLegacyProgress and AC.Analytics.GetAccountLegacyProgress("all") or nil
    local ins = AC.Profile and AC.Profile.GetCareerInsights and AC.Profile.GetCareerInsights(charKey, "daily") or nil
    if not ov then return nil end

    local name = (ov.meta and ov.meta.name) or L["艾泽拉斯旅人"]
    local cls = (ov.meta and ov.meta.className) or ""
    local playedStr = AC.FormatPlayTime(ov.totalPlayedSec or 0)
    local mobs = (ins and (ins.mobsKilled or 0) > 0) and ins.mobsKilled or (ov.totalKills or 0)
    local camps = (ins and ins.camps) or 0
    local bClr = (ins and ins.bossCleared) or 0
    local bTot = (ins and ins.bossTotal) or 0
    local ls = leg and leg.summary or nil
    local hDone = (ls and ls.completed) or 0
    local hTot = (ls and ls.total) or 0

    local parts = {}
    table.insert(parts, string.format(L["斩怪 %d"], mobs))
    if camps > 0 then
        table.insert(parts, string.format(L["露营 %d 次"], camps))
    end
    if bTot > 0 then
        table.insert(parts, string.format(L["副本首领 %d/%d"], bClr, bTot))
    end
    if hTot > 0 then
        table.insert(parts, string.format(L["传承 %d/%d"], hDone, hTot))
    end
    return string.format(L["[ForeverTale] %s Lv.%d %s · 冒险 %s | %s"],
        name, ov.level or 1, cls, playedStr, table.concat(parts, " · "))
end

function Alerts.ShareSummaryToChat(channel, charKey)
    local msg = Alerts.BuildShareSummary(charKey)
    if not msg then
        AC.Print(L["旅途数据尚未初始化。"])
        return false
    end
    return Alerts.BroadcastToGuild(msg, true, channel)
end

-- ============================================================================
-- One-Life Mode: Low-HP Heartbeat Pulse + Fallen / Immortal Ceremony Modals
-- ============================================================================

local function BuildLowHpPulseFrame()
    if Alerts.lowHpVignette then
        return Alerts.lowHpVignette, Alerts.lowHpBadge
    end

    local vig = CreateFrame("Frame", "ForeverTaleOneLifePulse", UIParent)
    vig:SetAllPoints(UIParent)
    vig:SetFrameStrata("FULLSCREEN")
    vig:EnableMouse(false)

    local function MakeEdge(p1, p2, horizontal, thick)
        local t = vig:CreateTexture(nil, "BACKGROUND")
        t:SetTexture("Interface\\Buttons\\WHITE8x8")
        t:SetPoint(p1, vig, p1, 0, 0)
        t:SetPoint(p2, vig, p2, 0, 0)
        if horizontal then t:SetHeight(thick) else t:SetWidth(thick) end
        return t
    end

    local edges = {
        { MakeEdge("TOPLEFT", "TOPRIGHT", true, 68),      0.72, 0.04, 0.06, 0.24 },
        { MakeEdge("BOTTOMLEFT", "BOTTOMRIGHT", true, 68),0.72, 0.04, 0.06, 0.24 },
        { MakeEdge("TOPLEFT", "BOTTOMLEFT", false, 68),   0.72, 0.04, 0.06, 0.24 },
        { MakeEdge("TOPRIGHT", "BOTTOMRIGHT", false, 68), 0.72, 0.04, 0.06, 0.24 },
        { MakeEdge("TOPLEFT", "TOPRIGHT", true, 22),      0.92, 0.10, 0.10, 0.42 },
        { MakeEdge("BOTTOMLEFT", "BOTTOMRIGHT", true, 22),0.92, 0.10, 0.10, 0.42 },
        { MakeEdge("TOPLEFT", "BOTTOMLEFT", false, 22),   0.92, 0.10, 0.10, 0.42 },
        { MakeEdge("TOPRIGHT", "BOTTOMRIGHT", false, 22), 0.92, 0.10, 0.10, 0.42 },
    }
    for _, e in ipairs(edges) do
        e[1]:SetVertexColor(e[2], e[3], e[4], e[5])
    end
    vig:Hide()
    Alerts.lowHpVignette = vig

    local badge = CreateFrame("Frame", "ForeverTaleOneLifeLowHpBadge", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    badge:SetSize(272, 34)
    badge:SetPoint("TOP", UIParent, "TOP", 0, -148)
    badge:SetFrameStrata("FULLSCREEN_DIALOG")
    badge:EnableMouse(false)
    ApplyBox(badge, { 0.16, 0.035, 0.04, 0.94 }, { 0.96, 0.24, 0.20, 0.96 }, 1)
    AddGoldCorners(badge, 7, { 1.0, 0.34, 0.28, 0.95 })

    badge.text = badge:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    badge.text:SetPoint("CENTER", 0, 0)
    badge.text:SetTextColor(1.0, 0.84, 0.78)
    badge:Hide()
    Alerts.lowHpBadge = badge

    return vig, badge
end

function Alerts.TriggerLowHpPulse(hpPct, isTest)
    local vig, badge = BuildLowHpPulseFrame()
    local pct = tonumber(hpPct) or 15.0
    local prefix = isTest and L["[预览] "] or ""
    badge.text:SetText(string.format(L["%s⚠ 一命濒危 · 生命值 %.1f%%"], prefix, pct))

    local duration = 2.6
    local elapsedTotal = 0
    local accum = 0
    vig:SetAlpha(1)
    badge:SetAlpha(1)
    vig:Show()
    badge:Show()

    vig:SetScript("OnUpdate", function(self, elapsed)
        accum = accum + elapsed
        if accum < 0.05 then return end
        elapsedTotal = elapsedTotal + accum
        accum = 0
        if elapsedTotal >= duration then
            self:SetScript("OnUpdate", nil)
            self:Hide()
            badge:Hide()
            return
        end
        local pulse = 0.35 + 0.65 * math.abs(math.sin(elapsedTotal * 6.0))
        local fade = (elapsedTotal > (duration - 0.7)) and math.max(0, (duration - elapsedTotal) / 0.7) or 1.0
        self:SetAlpha(pulse * fade)
        badge:SetAlpha(fade)
    end)
end

local function BuildOneLifeCeremonyModal()
    if Alerts.oneLifeModal then
        return Alerts.oneLifeModal
    end
    local f = CreateFrame("Frame", "ForeverTaleOneLifeCeremonyModal", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(486, 360)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 36)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    ApplyBox(f, { 0.06, 0.052, 0.050, 0.98 }, { 0.78, 0.66, 0.42, 0.96 }, 2)
    AddGoldCorners(f, 16)

    f.emblem = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.emblem:SetPoint("TOP", 0, -16)

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    f.title:SetPoint("TOP", f.emblem, "BOTTOM", 0, -8)

    f.heroLine = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.heroLine:SetPoint("TOP", f.title, "BOTTOM", 0, -6)

    local div = f:CreateTexture(nil, "ARTWORK")
    div:SetPoint("TOPLEFT", 24, -92)
    div:SetPoint("TOPRIGHT", -24, -92)
    div:SetHeight(1)
    div:SetColorTexture(0.55, 0.48, 0.36, 0.55)
    f.div = div

    local detailBox = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    detailBox:SetPoint("TOPLEFT", 24, -104)
    detailBox:SetSize(438, 176)
    ApplyBox(detailBox, { 0.085, 0.078, 0.072, 0.94 }, { 0.42, 0.36, 0.28, 0.75 }, 1)
    f.detailBox = detailBox

    f.statRow = detailBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.statRow:SetPoint("TOPLEFT", 14, -14)
    f.statRow:SetWidth(410)
    f.statRow:SetJustifyH("LEFT")

    f.causeText = detailBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.causeText:SetPoint("TOPLEFT", 14, -44)
    f.causeText:SetWidth(410)
    f.causeText:SetJustifyH("LEFT")
    f.causeText:SetSpacing(4)

    f.wordsText = detailBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.wordsText:SetPoint("TOPLEFT", 14, -98)
    f.wordsText:SetWidth(410)
    f.wordsText:SetJustifyH("LEFT")
    f.wordsText:SetSpacing(3)
    f.wordsText:SetTextColor(0.84, 0.78, 0.66)

    f.hintText = detailBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.hintText:SetPoint("BOTTOMLEFT", 14, 12)
    f.hintText:SetWidth(410)
    f.hintText:SetJustifyH("LEFT")
    f.hintText:SetTextColor(0.60, 0.56, 0.50)

    f.btnPoster = CreateActionBtn(f, L["生成纪念明信片"], 136, 30, true, function()
        if f._entry and AC.ShowOneLifePoster then
            AC.ShowOneLifePoster(f._entry)
        end
    end)
    f.btnPoster:SetPoint("BOTTOMLEFT", 24, 20)

    f.btnSecondary = CreateActionBtn(f, L["写墓志铭"], 96, 30, false, function()
        if f._isFallen and f._entry and not f._entry.isPreview and AC.Dialogs and AC.Dialogs.ShowOneLifeEpitaph then
            local cur = (f._entry.deathInfo and f._entry.deathInfo.epitaph) or ""
            AC.Dialogs.ShowOneLifeEpitaph(f._entry.charGuid, cur, function(newText)
                if f._entry and f._entry.deathInfo then
                    f._entry.deathInfo.epitaph = newText
                end
                f.wordsText:SetText(string.format(L["墓志铭：「%s」"], newText))
            end)
        elseif AC.OpenTab then
            f:Hide()
            AC.OpenTab("onelife", "hall")
        end
    end)
    f.btnSecondary:SetPoint("LEFT", f.btnPoster, "RIGHT", 10, 0)

    f.btnHall = CreateActionBtn(f, L["英灵殿"], 86, 30, false, function()
        f:Hide()
        if AC.OpenTab then AC.OpenTab("onelife", "hall") end
    end)
    f.btnHall:SetPoint("LEFT", f.btnSecondary, "RIGHT", 10, 0)

    f.btnClose = CreateActionBtn(f, L["关闭"], 82, 30, false, function()
        f:Hide()
    end)
    f.btnClose:SetPoint("BOTTOMRIGHT", -24, 20)

    f:Hide()
    Alerts.oneLifeModal = f
    return f
end

function Alerts.NotifyOneLifeFallen(hallEntry, isPreview)
    if type(hallEntry) ~= "table" then return end
    local f = BuildOneLifeCeremonyModal()
    f._entry = hallEntry
    f._isFallen = true

    ApplyBox(f, { 0.068, 0.052, 0.056, 0.99 }, { 0.72, 0.74, 0.80, 0.94 }, 2)
    if f._corners then
        for _, c in ipairs(f._corners) do c:SetColorTexture(0.84, 0.30, 0.28, 0.95) end
    end

    local previewTag = isPreview and L["（预览模式 · 不改存档）"] or ""
    f.emblem:SetText(L["★  ForeverTale · 一命英灵悼念仪式  ★"] .. previewTag)
    f.emblem:SetTextColor(0.76, 0.78, 0.84)

    local wasImmortal = (hallEntry.status == "fallen_immortal")
    f.title:SetText(wasImmortal and L["不朽英灵 · 传奇落幕"] or L["英灵陨落 · 一命长眠"])
    f.title:SetTextColor(0.94, 0.42, 0.38)

    local cr, cg, cb = AC.GetClassColorRGB(hallEntry.classToken)
    local genTag = ((hallEntry.generation or 1) > 1) and string.format(L[" · 第 %d 代"], hallEntry.generation) or ""
    f.heroLine:SetText(string.format("%s%s  |  Lv.%d %s  |  %s",
        hallEntry.name or L["无名英雄"], genTag, hallEntry.maxLevel or 1,
        hallEntry.className or "",
        AC.OneLife and AC.OneLife.GetTrustLabel(hallEntry.trustTier) or ""))
    f.heroLine:SetTextColor(cr, cg, cb)

    local d = hallEntry.deathInfo or {}
    local coordStr = (d.x and d.y) and string.format(" (%.1f, %.1f)", d.x * 100, d.y * 100) or ""
    f.statRow:SetText(string.format(L["存活时长：%s  ·  斩怪 %d  ·  鬼门关 %d 次"],
        AC.FormatPlayTime(hallEntry.survivedPlayedSec or 0),
        hallEntry.kills or 0,
        hallEntry.closeCallCount or 0))
    f.statRow:SetTextColor(0.92, 0.84, 0.66)

    f.causeText:SetText(string.format(L["陨落之地：%s%s\n致命原因：%s"],
        d.zone or L["艾泽拉斯"], coordStr, d.cause or L["力竭陨落"]))
    f.causeText:SetTextColor(0.96, 0.88, 0.84)

    local quoteLines = {}
    if d.lastWords and d.lastWords ~= "" then
        table.insert(quoteLines, string.format(L["临终遗言：「%s」"], d.lastWords))
    end
    if d.epitaph and d.epitaph ~= "" then
        table.insert(quoteLines, string.format(L["墓志铭：「%s」"], d.epitaph))
    elseif #quoteLines == 0 then
        table.insert(quoteLines, L["临终未留遗言，可点击下方「写墓志铭」刻下纪念语。"])
    end
    f.wordsText:SetText(table.concat(quoteLines, "\n"))

    f.hintText:SetText(L["完整 19 槽最终装备与生平已永久封存入战网「英灵殿」，即便删号重练亦永不丢失。"])
    f.btnPoster.label:SetText(L["生成英灵悼念卡"])
    f.btnSecondary.label:SetText(isPreview and L["查看英灵殿"] or L["写墓志铭"])
    f.btnHall:Show()
    f.btnClose.label:SetText(L["致敬关闭"])
    f:Show()
end

function Alerts.NotifyOneLifeImmortal(hallEntry, isPreview)
    if type(hallEntry) ~= "table" then return end
    local f = BuildOneLifeCeremonyModal()
    f._entry = hallEntry
    f._isFallen = false

    ApplyBox(f, { 0.085, 0.068, 0.040, 0.99 }, { 0.98, 0.80, 0.34, 0.98 }, 2)
    if f._corners then
        for _, c in ipairs(f._corners) do c:SetColorTexture(1.0, 0.84, 0.36, 1.0) end
    end

    local previewTag = isPreview and L["（预览模式 · 不改存档）"] or ""
    f.emblem:SetText(L["★  ForeverTale · 不朽传奇加冕仪式  ★"] .. previewTag)
    f.emblem:SetTextColor(0.98, 0.84, 0.44)

    f.title:SetText(string.format(L["一命登顶 Lv.%d · 永恒不朽！"], hallEntry.maxLevel or 60))
    f.title:SetTextColor(1.0, 0.86, 0.38)

    local cr, cg, cb = AC.GetClassColorRGB(hallEntry.classToken)
    f.heroLine:SetText(string.format("%s  |  %s  |  %s",
        hallEntry.name or L["传奇行者"],
        hallEntry.className or "",
        AC.OneLife and AC.OneLife.GetTrustLabel(hallEntry.trustTier) or ""))
    f.heroLine:SetTextColor(cr, cg, cb)

    f.statRow:SetText(string.format(L["零死登顶耗时：%s  ·  全程覆盖率 %d%%"],
        AC.FormatPlayTime(hallEntry.survivedPlayedSec or 0),
        hallEntry.coveragePct or 100))
    f.statRow:SetTextColor(0.54, 0.96, 0.72)

    local affixItems = AC.OneLife and AC.OneLife.GetAffixLabels(hallEntry.affixes, hallEntry.affixViolations) or {}
    local pureParts = {}
    for _, it in ipairs(affixItems) do
        if not it.broken then table.insert(pureParts, it.label) end
    end
    local affixLine = (#pureParts > 0) and table.concat(pureParts, " · ") or L["标准一命挑战"]
    f.causeText:SetText(string.format(L["斩怪 %d · 任务 %d · 闯过 %d 次鬼门关\n保持完好词缀：%s"],
        hallEntry.kills or 0, hallEntry.quests or 0, hallEntry.closeCallCount or 0, affixLine))
    f.causeText:SetTextColor(0.96, 0.90, 0.78)

    f.wordsText:SetText(string.format(L["出征誓言：「%s」"], hallEntry.oathText or L["此生仅有一命，不达 60 誓不回头！"]))
    f.hintText:SetText(L["你的传奇已永久镌刻入战网「不朽殿堂」，即使满级后继续团本开荒，60 级不朽金印亦永存！"])
    f.btnPoster.label:SetText(L["生成不朽证书"])
    f.btnSecondary.label:SetText(L["英灵殿堂"])
    f.btnHall:Hide()
    f.btnClose.label:SetText(L["收下荣光"])
    f:Show()
end
