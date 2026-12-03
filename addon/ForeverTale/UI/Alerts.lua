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
    for _, s in ipairs(specs) do
        local t = parent:CreateTexture(nil, "OVERLAY")
        t:SetPoint(s[1], parent, s[1], s[2], s[3])
        t:SetSize(s[4], s[5])
        t:SetColorTexture(c[1], c[2], c[3], c[4])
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

local function PlaySubtleSound()
    if not AC.GetSetting("alertSound") then
        return
    end
    if type(PlaySound) == "function" and SOUNDKIT then
        local id = SOUNDKIT.UI_EPICLOOT_TOAST or SOUNDKIT.IG_QUEST_LIST_COMPLETE or SOUNDKIT.READY_CHECK
        if id then
            pcall(PlaySound, id, "Master")
        end
    end
end

local function IsInCombatNow()
    return AC.SafeBool(AC.SafeCall(InCombatLockdown)) == true
end

-- ============================================================================
-- Tier 3: Subtle Micro-Pill (docked above Option B Companion Card HUD)
-- ============================================================================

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

    local anchor = (AC.hudCard and AC.hudCard:IsShown()) and AC.hudCard or UIParent

    if not Alerts.pillFrame then
        local p = CreateFrame("Frame", "ForeverTaleCompanionPill", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        p:SetHeight(28)
        p:SetFrameStrata("MEDIUM")
        ApplyBox(p, { 0.11, 0.095, 0.075, 0.95 }, { 0.84, 0.66, 0.30, 0.95 }, 1)

        p.icon = p:CreateTexture(nil, "ARTWORK")
        p.icon:SetSize(16, 16)
        p.icon:SetPoint("LEFT", p, "LEFT", 10, 0)
        p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        p.text = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        p.text:SetPoint("LEFT", p.icon, "RIGHT", 7, 0)
        p.text:SetTextColor(0.98, 0.87, 0.56)
        p:Hide()
        Alerts.pillFrame = p
    end

    local p = Alerts.pillFrame
    p.icon:SetTexture(iconPath or AC.LOGO_TEXTURE)
    p.text:SetText(text)
    local w = math.max(180, math.min(360, (p.text:GetStringWidth() or 160) + 42))
    p:SetWidth(w)
    p:ClearAllPoints()
    if anchor == UIParent then
        p:SetPoint("TOP", UIParent, "TOP", 0, -140)
    else
        p:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, 8)
    end
    p:SetAlpha(IsInCombatNow() and 0.45 or 1.0)
    p:Show()

    if pillTimer and pillTimer.Cancel then
        pillTimer:Cancel()
    end
    pillTimer = C_Timer.NewTimer(5.0, function()
        if Alerts.pillFrame then
            Alerts.pillFrame:Hide()
        end
    end)
end

-- ============================================================================
-- Tier 2: Milestone Banner (8s countdown, hover-pause, 0 idle OnUpdate!)
-- ============================================================================

local function DrainBannerQueue()
    if activeBanner or #bannerQueue == 0 then
        return
    end
    local payload = table.remove(bannerQueue, 1)
    activeBanner = payload

    if not Alerts.bannerFrame then
        local b = CreateFrame("Frame", "ForeverTaleMilestoneBanner", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        b:SetSize(468, 76)
        b:SetPoint("TOP", UIParent, "TOP", 0, -112)
        b:SetFrameStrata("HIGH")
        b:EnableMouse(true)
        ApplyBox(b, { 0.095, 0.086, 0.075, 0.96 }, { 0.78, 0.60, 0.28, 0.95 }, 1)
        AddGoldCorners(b, 10)

        local iconBox = CreateFrame("Frame", nil, b, BackdropTemplateMixin and "BackdropTemplate" or nil)
        iconBox:SetSize(44, 44)
        iconBox:SetPoint("LEFT", b, "LEFT", 14, 2)
        ApplyBox(iconBox, { 0.14, 0.11, 0.08, 1 }, { 0.82, 0.64, 0.30, 0.90 }, 1)
        b.iconBox = iconBox

        b.icon = iconBox:CreateTexture(nil, "ARTWORK")
        b.icon:SetPoint("TOPLEFT", 2, -2)
        b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        b.title = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        b.title:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 12, -2)
        b.title:SetPoint("RIGHT", b, "RIGHT", -148, 0)
        b.title:SetJustifyH("LEFT")
        b.title:SetWordWrap(false)

        b.subtitle = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.subtitle:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -6)
        b.subtitle:SetPoint("RIGHT", b, "RIGHT", -148, 0)
        b.subtitle:SetJustifyH("LEFT")
        b.subtitle:SetWordWrap(false)
        b.subtitle:SetTextColor(0.82, 0.78, 0.70)

        local closeBtn = CreateFrame("Button", nil, b)
        closeBtn:SetSize(20, 20)
        closeBtn:SetPoint("TOPRIGHT", b, "TOPRIGHT", -6, -6)
        local xTxt = closeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        xTxt:SetPoint("CENTER")
        xTxt:SetText("×")
        xTxt:SetTextColor(0.70, 0.65, 0.58)
        closeBtn:SetScript("OnClick", function()
            Alerts.HideBanner()
        end)

        b.posterBtn = CreateActionBtn(b, L["生成战报"], 68, 22, true, function()
            Alerts.HideBanner()
            if AC.ShowPoster then
                AC.ShowPoster()
            end
        end)
        b.posterBtn:SetPoint("RIGHT", b, "RIGHT", -22, 0)

        b.noteBtn = CreateActionBtn(b, L["记一笔"], 52, 22, false, function()
            Alerts.HideBanner()
            if AC.OpenQuickNoteDialog then
                AC.OpenQuickNoteDialog()
            end
        end)
        b.noteBtn:SetPoint("RIGHT", b.posterBtn, "LEFT", -6, 0)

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
    local isTeal = (payload.accent == "teal")
    local borderCol = isTeal and { 0.26, 0.68, 0.64, 0.95 } or { 0.82, 0.64, 0.30, 0.95 }
    local barCol = isTeal and { 0.28, 0.72, 0.68 } or { 0.92, 0.70, 0.26 }
    local titleCol = isTeal and { 0.56, 0.92, 0.88 } or { 0.96, 0.82, 0.48 }

    b:SetBackdropBorderColor(borderCol[1], borderCol[2], borderCol[3], borderCol[4])
    b.icon:SetTexture(payload.icon or AC.LOGO_TEXTURE)
    b.title:SetText(payload.title or L["重要里程碑"])
    b.title:SetTextColor(titleCol[1], titleCol[2], titleCol[3])
    b.subtitle:SetText(payload.subtitle or "")
    b.posterBtn:SetShown(payload.allowPoster == true)
    b.noteBtn:ClearAllPoints()
    if payload.allowPoster then
        b.noteBtn:SetPoint("RIGHT", b.posterBtn, "LEFT", -6, 0)
    else
        b.noteBtn:SetPoint("RIGHT", b, "RIGHT", -22, 0)
    end
    b.noteBtn:SetShown(payload.allowNote == true)
    b.progressBar:SetStatusBarColor(barCol[1], barCol[2], barCol[3], 0.95)
    b.progressBar:SetValue(1)

    local duration = payload.duration or 8.0
    local remaining = duration
    local accum = 0
    b.paused = false
    b:SetAlpha(IsInCombatNow() and 0.55 or 1.0)
    b:Show()

    -- Attach throttled 20Hz OnUpdate ONLY while banner is visible; detached immediately on hide!
    b:SetScript("OnUpdate", function(self, elapsed)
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
end

function Alerts.HideBanner()
    if Alerts.bannerFrame then
        Alerts.bannerFrame:SetScript("OnUpdate", nil)
        Alerts.bannerFrame:Hide()
    end
    activeBanner = nil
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
    PlaySubtleSound()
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
    elseif kind == "reunion" or kind == "ally" or kind == "companion" then
        if AC.Companions and AC.Companions.PreviewReunion then
            AC.Companions.PreviewReunion()
        end
    else
        AC.Print(L["预览命令：|cFFFFD100/ft test levelup|r | |cFFFFD100boss|r | |cFFFFD100banner|r | |cFFFFD100pill|r | |cFFFFD100rival|r | |cFFFFD100reunion|r"])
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

    if AC.GetSetting("alertSound") and type(PlaySound) == "function" and SOUNDKIT then
        local sid = SOUNDKIT.RAID_WARNING or SOUNDKIT.ALARM_CLOCK_WARNING_3 or SOUNDKIT.UI_EPICLOOT_TOAST
        if sid then pcall(PlaySound, sid, "Master") end
    end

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
    local hrs = (ov.totalPlayedSec or 0) / 3600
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
    return string.format(L["[ForeverTale] %s Lv.%d %s · 冒险 %.1fh | %s"],
        name, ov.level or 1, cls, hrs, table.concat(parts, " · "))
end

function Alerts.ShareSummaryToChat(channel, charKey)
    local msg = Alerts.BuildShareSummary(charKey)
    if not msg then
        AC.Print(L["旅途数据尚未初始化。"])
        return false
    end
    return Alerts.BroadcastToGuild(msg, true, channel)
end
