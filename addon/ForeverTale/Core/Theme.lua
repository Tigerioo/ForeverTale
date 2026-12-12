-- ForeverTale: Unified Design Token System & Semantic Typography
-- Zero extra disk/VRAM assets: leverages Blizzard native client textures/atlases + GPU gradients.
-- The original warm palette, cool slate and low-glare high contrast.

local _, AC = ...
if not AC then return end

local Theme = {}
AC.Theme = Theme

-- ============================================================================
-- 1. Semantic Design Token Table (Obsidian Gold Codex)
-- ============================================================================
Theme.SKINS = {
    obsidian = {
        key = "obsidian",
        isLight = false,
        -- Panel & Surface Gradient Stops (top -> bottom)
        shellTop      = { 0.110, 0.094, 0.078, 0.985 },
        shellBot      = { 0.052, 0.044, 0.036, 0.990 },
        sidebarTop    = { 0.086, 0.072, 0.058, 0.990 },
        sidebarBot    = { 0.046, 0.038, 0.031, 0.995 },
        cardTop       = { 0.132, 0.112, 0.090, 0.980 },
        cardBot       = { 0.084, 0.072, 0.058, 0.985 },
        cardAccentTop = { 0.162, 0.130, 0.090, 0.985 },
        cardAccentBot = { 0.098, 0.078, 0.056, 0.990 },
        subTop        = { 0.092, 0.080, 0.066, 0.970 },
        subBot        = { 0.064, 0.055, 0.046, 0.980 },
        wellTop       = { 0.042, 0.036, 0.030, 0.980 },
        wellBot       = { 0.068, 0.058, 0.048, 0.985 },
        pillTop       = { 0.172, 0.142, 0.106, 0.980 },
        pillBot       = { 0.106, 0.088, 0.066, 0.985 },
        pillHoverTop  = { 0.285, 0.220, 0.125, 1.000 },
        pillHoverBot  = { 0.185, 0.140, 0.078, 1.000 },
        pillActTop    = { 0.305, 0.220, 0.095, 1.000 },
        pillActBot    = { 0.182, 0.126, 0.052, 1.000 },
        -- Borders & Specular Highlights
        borderGold    = { 0.72, 0.56, 0.26, 0.94 },
        borderBright  = { 0.98, 0.82, 0.42, 1.00 },
        borderSubtle  = { 0.36, 0.29, 0.20, 0.82 },
        borderDark    = { 0.20, 0.16, 0.11, 0.92 },
        specular      = { 1.00, 0.94, 0.76, 0.10 },
        specularGold  = { 1.00, 0.92, 0.64, 0.34 },
        divider       = { 0.84, 0.66, 0.32, 0.58 },
        -- Grain Texture Overlay (Blizzard native, 0 KB!)
        grainTexture  = "Interface\\FrameGeneral\\UI-Background-Rock",
        grainAlpha    = 0.08,
        grainTint     = { 0.95, 0.86, 0.70 },
        -- Typography Colors
        textPrimary   = { 0.96, 0.92, 0.82 },
        textGold      = { 0.97, 0.82, 0.45 },
        textSub       = { 0.72, 0.65, 0.54 },
        textMuted     = { 0.71, 0.66, 0.57 },
        textTeal      = { 0.40, 0.90, 0.86 },
        textBlue      = { 0.50, 0.73, 0.98 },
        textGreen     = { 0.42, 0.91, 0.59 },
        textRed       = { 0.95, 0.47, 0.46 },
        textOnAccent  = { 1.00, 0.95, 0.82 },
        textOnPill    = { 0.92, 0.86, 0.72 },
        shadowRGBA    = { 0.00, 0.00, 0.00, 0.90 },
        -- Scroll fade & hover tint
        scrollFadeRGB = { 0.086, 0.074, 0.060 },
        rowHoverLeft  = { 0.92, 0.73, 0.32, 0.22 },
        rowHoverRight = { 0.92, 0.73, 0.32, 0.02 },
        -- Charts Bar Palette (start -> bright end)
        bars = {
            gold  = { c1 = { 0.62, 0.42, 0.11 }, c2 = { 0.97, 0.79, 0.30 }, track = { 0.09, 0.07, 0.05, 0.94 } },
            teal  = { c1 = { 0.09, 0.45, 0.43 }, c2 = { 0.34, 0.92, 0.88 }, track = { 0.05, 0.11, 0.11, 0.94 } },
            blue  = { c1 = { 0.14, 0.32, 0.62 }, c2 = { 0.45, 0.74, 1.00 }, track = { 0.06, 0.09, 0.16, 0.94 } },
            red   = { c1 = { 0.54, 0.16, 0.16 }, c2 = { 0.92, 0.36, 0.34 }, track = { 0.14, 0.06, 0.06, 0.94 } },
            green = { c1 = { 0.16, 0.52, 0.30 }, c2 = { 0.44, 0.92, 0.60 }, track = { 0.06, 0.13, 0.08, 0.94 } },
            muted = { c1 = { 0.36, 0.30, 0.22 }, c2 = { 0.62, 0.53, 0.40 }, track = { 0.10, 0.09, 0.07, 0.94 } },
        },
        -- NextAction Accent Bar
        naBgLeft      = { 0.075, 0.175, 0.168, 0.98 },
        naBgRight     = { 0.068, 0.105, 0.102, 0.98 },
        naBorder      = { 0.30, 0.82, 0.76, 0.85 },
        naGoldLeft    = { 0.210, 0.152, 0.068, 0.98 },
        naGoldRight   = { 0.115, 0.092, 0.062, 0.98 },
        naGoldBorder  = { 0.88, 0.68, 0.30, 0.90 },
    },
}

-- ============================================================================
-- 2. Unified Theme Accessors (Obsidian Gold Codex)
-- ============================================================================
-- Inherit semantic colors (class, quality, gains/losses) without recoloring them.
local function AddSkin(key, tokens)
    tokens.key = key
    Theme.SKINS[key] = setmetatable(tokens, { __index = Theme.SKINS.obsidian })
end

AddSkin("harbor", {
    textPrimary = { 0.92, 0.95, 0.97 }, textSub = { 0.72, 0.81, 0.85 },
    textMuted = { 0.65, 0.74, 0.80 }, textGold = { 0.98, 0.84, 0.59 },
    textTeal = { 0.51, 0.89, 0.84 }, textOnPill = { 0.87, 0.92, 0.95 },
    textOnAccent = { 0.95, 1.00, 0.98 },
    pillTop = { 0.105, 0.175, 0.215, 1 }, pillHoverTop = { 0.14, 0.26, 0.30, 1 },
    pillActTop = { 0.095, 0.29, 0.30, 1 },
    borderBright = { 0.48, 0.84, 0.80, 1 }, borderSubtle = { 0.28, 0.40, 0.46, 0.85 },
    scrollFadeRGB = { 0.06, 0.095, 0.13 }, specular = { 0.75, 0.94, 1, 0.08 },
    grainAlpha = 0.035, grainTint = { 0.65, 0.82, 0.90 },
})
AddSkin("contrast", {
    textPrimary = { 1, 1, 1 }, textSub = { 0.93, 0.93, 0.94 },
    textMuted = { 0.84, 0.85, 0.87 }, textGold = { 1, 0.88, 0.48 },
    textOnPill = { 1, 1, 1 }, textOnAccent = { 1, 1, 1 },
    pillTop = { 0.045, 0.05, 0.065, 1 }, pillHoverTop = { 0.17, 0.19, 0.24, 1 },
    pillActTop = { 0.24, 0.19, 0.075, 1 },
    borderBright = { 1, 0.90, 0.55, 1 }, borderSubtle = { 0.54, 0.56, 0.60, 1 },
    scrollFadeRGB = { 0.025, 0.026, 0.03 }, specular = { 1, 1, 1, 0 }, grainAlpha = 0,
})

local listeners = {}

function Theme.GetKey()
    local key = AC.GetSetting("uiTheme")
    return Theme.SKINS[key] and key or "obsidian"
end

function Theme.Get()
    return Theme.SKINS[Theme.GetKey()]
end

function Theme.IsParchment()
    return false
end

-- UIParent dimensions already include the player's global UI scale.
function Theme.JournalScale(width, height)
    local requested = AC.SafeNumber(AC.GetSetting("journalScale"), 1)
    if requested < 0.8 or requested > 1.3 then requested = 1 end
    if width <= 32 or height <= 32 then return requested end
    return math.min(requested, (width - 24) / 1080, (height - 32) / 680)
end

function Theme.IsReducedMotion()
    return AC.GetSetting and AC.GetSetting("reducedMotion") == true
end

function Theme.Color(tokenName)
    local sk = Theme.Get()
    return sk[tokenName] or sk.textPrimary
end

function Theme.RegisterListener(fn)
    if type(fn) == "function" then
        listeners[#listeners + 1] = fn
    end
end

-- Many legacy views pass explicit leather colors. Only remap the neutral
-- ground and rule lines. Colored status wells and item quality rims stay intact.
function Theme.AdaptSurfaceColor(r, g, b, a)
    local key = Theme.GetKey()
    if r >= g and g >= b and r - b <= 0.16 and r <= 0.30 then
        if key == "harbor" then return g * 0.66, g + 0.018, g * 1.18 + 0.036, a end
        if key == "contrast" then return g * 0.32, g * 0.34, g * 0.40, a end
    end
    return r, g, b, a
end

function Theme.AdaptBorderColor(r, g, b, a)
    if r >= g and g >= b and r < 0.75 then
        local key = Theme.GetKey()
        if key == "harbor" then return g * 0.78, g + 0.06, g + 0.13, a * 0.88 end
        if key == "contrast" then return 0.57, 0.59, 0.63, a end
    end
    return r, g, b, a
end

function Theme.SyncChartsPalette()
    local C = AC.Charts
    if not C then return end
    local sk = Theme.Get()
    if C.COLORS then
        C.COLORS.panelBg      = sk.shellTop
        C.COLORS.sidebarBg    = sk.sidebarTop
        C.COLORS.cardBg       = sk.cardTop
        C.COLORS.cardSubBg    = sk.subTop
        C.COLORS.borderGold   = sk.borderGold
        C.COLORS.borderBright = sk.borderBright
        C.COLORS.borderSubtle = sk.borderSubtle
        C.COLORS.borderMuted  = sk.borderSubtle
        C.COLORS.textGold     = sk.textGold
        C.COLORS.textWarm     = sk.textPrimary
        C.COLORS.textMuted    = sk.textMuted
        C.COLORS.textTeal     = sk.textTeal
        C.COLORS.textBlue     = sk.textBlue
        C.COLORS.textRed      = sk.textRed
        C.COLORS.textGreen    = sk.textGreen
    end
    if C.BAR_PALETTE and sk.bars then
        for k, b in pairs(sk.bars) do
            C.BAR_PALETTE[k] = C.BAR_PALETTE[k] or {}
            C.BAR_PALETTE[k].fill  = b.c2
            C.BAR_PALETTE[k].start = b.c1
            C.BAR_PALETTE[k].track = b.track
        end
    end
end

function Theme.SetTheme(key)
    if not Theme.SKINS[key] then return false end
    AC.SetSetting("uiTheme", key)
    Theme.SyncChartsPalette()
    Theme.RefreshFonts()
    if AC.Surface then AC.Surface.ApplyThemeToAll() end
    for _, fn in ipairs(listeners) do fn() end
    AC.MarkDirty("meta")
    if AC.RefreshUI then AC.RefreshUI() end
    return true
end

function Theme.ToggleTheme()
    local nextKey = ({ obsidian = "harbor", harbor = "contrast", contrast = "obsidian" })[Theme.GetKey()]
    Theme.SetTheme(nextKey)
    return nextKey
end

-- ============================================================================
-- 3. 6-Level Semantic Typography Scale (CreateFont + Calibrated Shadows)
-- ============================================================================
Theme.FONTS = {}

local FONT_SPECS = {
    Display = { base = "GameFontNormalHuge",    size = 19, flags = "" },
    Title   = { base = "GameFontNormalLarge",   size = 15, flags = "" },
    KPI     = { base = "GameFontNormalLarge",   size = 17, flags = "" },
    Section = { base = "GameFontNormal",        size = 13, flags = "" },
    Body    = { base = "GameFontHighlight",     size = 12, flags = "" },
    Caption = { base = "GameFontHighlightSmall",size = 11, flags = "" },
    Micro   = { base = "GameFontHighlightSmall",size = 10, flags = "" },
}

local function BuildFontObjects()
    if type(CreateFont) ~= "function" then
        return
    end
    local sk = Theme.Get()
    local sh = sk.shadowRGBA or { 0, 0, 0, 0.88 }
    for role, spec in pairs(FONT_SPECS) do
        local name = "ForeverTaleFont_" .. role
        local fo = _G[name] or CreateFont(name)
        if fo then
            local baseObj = _G[spec.base]
            if baseObj and type(fo.CopyFontObject) == "function" then
                pcall(fo.CopyFontObject, fo, baseObj)
            end
            if type(fo.GetFont) == "function" and type(fo.SetFont) == "function" then
                local fp, _, ff = fo:GetFont()
                if fp and fp ~= "" then
                    pcall(fo.SetFont, fo, fp, spec.size, spec.flags ~= "" and spec.flags or (ff or ""))
                end
            end
            if type(fo.SetShadowColor) == "function" then
                pcall(fo.SetShadowColor, fo, sh[1], sh[2], sh[3], sh[4])
            end
            if type(fo.SetShadowOffset) == "function" then
                pcall(fo.SetShadowOffset, fo, 1, -1)
            end
            Theme.FONTS[role] = fo
        end
    end
end

function Theme.RefreshFonts()
    if not next(Theme.FONTS) then
        BuildFontObjects()
        return
    end
    local sk = Theme.Get()
    local sh = sk.shadowRGBA or { 0, 0, 0, 0.88 }
    for _, fo in pairs(Theme.FONTS) do
        if type(fo.SetShadowColor) == "function" then
            pcall(fo.SetShadowColor, fo, sh[1], sh[2], sh[3], sh[4])
        end
    end
end

function Theme.GetFont(role)
    if not next(Theme.FONTS) then
        BuildFontObjects()
    end
    return Theme.FONTS[role] or _G[(FONT_SPECS[role] and FONT_SPECS[role].base) or "GameFontHighlightSmall"]
end

function Theme.ApplyFont(fs, role, colorToken)
    if not fs then return fs end
    local fo = Theme.GetFont(role or "Caption")
    if fo and type(fs.SetFontObject) == "function" then
        pcall(fs.SetFontObject, fs, fo)
    end
    if colorToken then
        local c = Theme.Color(colorToken)
        if c and type(fs.SetTextColor) == "function" then
            fs:SetTextColor(c[1], c[2], c[3])
        end
        fs._ftColorToken = colorToken
    end
    return fs
end

-- ============================================================================
-- 4. Dual-Tier Native Blizzard Atlas & Classic Asset Resolver (O(1) Cached!)
-- ============================================================================
local atlasSupportCache = {}

function Theme.HasAtlas(atlasName)
    if type(atlasName) ~= "string" or atlasName == "" then return false end
    local cached = atlasSupportCache[atlasName]
    if cached ~= nil then return cached end
    local ok = false
    if C_Texture and type(C_Texture.GetAtlasInfo) == "function" then
        local info = AC.SafeCall(C_Texture.GetAtlasInfo, atlasName)
        ok = (type(info) == "table")
    end
    atlasSupportCache[atlasName] = ok
    return ok
end

function Theme.ApplyAtlasOrFallback(tex, atlasName, fallbackPath, coords)
    if not tex then return false end
    if atlasName and Theme.HasAtlas(atlasName) and type(tex.SetAtlas) == "function" then
        local ok = pcall(tex.SetAtlas, tex, atlasName, false)
        if ok then return true end
    end
    if fallbackPath and type(tex.SetTexture) == "function" then
        tex:SetTexture(fallbackPath)
        if coords and type(tex.SetTexCoord) == "function" then
            tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
        end
    end
    return false
end

-- Official Blizzard Class Icon Atlas Coordinates (Interface\Glues\CharacterCreate\UI-CharacterCreate-Classes)
Theme.CLASS_TEX_COORDS = {
    WARRIOR     = { 0.00, 0.25, 0.00, 0.25 },
    MAGE        = { 0.25, 0.50, 0.00, 0.25 },
    ROGUE       = { 0.50, 0.75, 0.00, 0.25 },
    DRUID       = { 0.75, 1.00, 0.00, 0.25 },
    HUNTER      = { 0.00, 0.25, 0.25, 0.50 },
    SHAMAN      = { 0.25, 0.50, 0.25, 0.50 },
    PRIEST      = { 0.50, 0.75, 0.25, 0.50 },
    WARLOCK     = { 0.75, 1.00, 0.25, 0.50 },
    PALADIN     = { 0.00, 0.25, 0.50, 0.75 },
    DEATHKNIGHT = { 0.25, 0.50, 0.50, 0.75 },
}

function Theme.ApplyClassCrest(tex, classToken)
    if not tex then return end
    local tc = Theme.CLASS_TEX_COORDS[classToken or ""]
    if tc then
        tex:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        -- Slight 5% inner crop to remove sheet margin bleed
        local pad = 0.015
        tex:SetTexCoord(tc[1] + pad, tc[2] - pad, tc[3] + pad, tc[4] - pad)
    else
        tex:SetTexture(AC.LOGO_TEXTURE)
        tex:SetTexCoord(0.05, 0.95, 0.05, 0.95)
    end
end

function Theme.GetFactionCrestTexture()
    local fac = AC.SafeString(AC.SafeCall(UnitFactionGroup, "player"), "")
    if fac == "Horde" then
        return "Interface\\TargetingFrame\\UI-PVP-Horde"
    end
    return "Interface\\TargetingFrame\\UI-PVP-Alliance"
end

-- Initialize semantic fonts early (safe if fonts not ready yet; refreshed on PLAYER_LOGIN)
BuildFontObjects()
if AC.RegisterEvent then
    AC.RegisterEvent("PLAYER_LOGIN", function()
        Theme.GetKey()
        BuildFontObjects()
        Theme.SyncChartsPalette()
    end)
end
