-- ForeverTale: Unified Design Token System, Dual-Skin Engine & Semantic Typography
-- Zero extra disk/VRAM assets: leverages Blizzard native client textures/atlases + GPU gradients.
-- Supports live hot-switching between "obsidian" (Obsidian Gold Codex) and "parchment" (Classic Parchment Chronicle).

local _, AC = ...
if not AC then return end

local Theme = {}
AC.Theme = Theme

-- ============================================================================
-- 1. Dual-Skin Semantic Design Token Tables (Obsidian Gold & Classic Parchment)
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
        specular      = { 1.00, 0.94, 0.76, 0.20 },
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
        textMuted     = { 0.56, 0.50, 0.42 },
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
    parchment = {
        key = "parchment",
        isLight = true,
        -- Warm Illuminated Parchment Pages + Dark Leather Book Spine Sidebar!
        shellTop      = { 0.925, 0.878, 0.768, 0.990 },
        shellBot      = { 0.835, 0.748, 0.576, 0.995 },
        sidebarTop    = { 0.168, 0.130, 0.092, 0.995 }, -- Leather book-spine stays rich dark!
        sidebarBot    = { 0.110, 0.084, 0.060, 0.995 },
        cardTop       = { 0.958, 0.918, 0.825, 0.985 },
        cardBot       = { 0.906, 0.842, 0.712, 0.990 },
        cardAccentTop = { 0.975, 0.938, 0.855, 0.990 },
        cardAccentBot = { 0.922, 0.858, 0.728, 0.995 },
        subTop        = { 0.918, 0.864, 0.746, 0.980 },
        subBot        = { 0.868, 0.802, 0.668, 0.985 },
        wellTop       = { 0.838, 0.764, 0.608, 0.980 },
        wellBot       = { 0.892, 0.828, 0.692, 0.985 },
        pillTop       = { 0.936, 0.886, 0.768, 0.990 },
        pillBot       = { 0.856, 0.774, 0.608, 0.995 },
        pillHoverTop  = { 0.975, 0.925, 0.805, 1.000 },
        pillHoverBot  = { 0.895, 0.815, 0.648, 1.000 },
        -- Crimson Wax Seal primary accent on Parchment (matching Prototype #2!)
        pillActTop    = { 0.620, 0.175, 0.145, 1.000 },
        pillActBot    = { 0.425, 0.106, 0.086, 1.000 },
        -- Antique Brass Borders & Ivory Specular
        borderGold    = { 0.68, 0.48, 0.18, 0.92 },
        borderBright  = { 0.82, 0.58, 0.20, 1.00 },
        borderSubtle  = { 0.62, 0.48, 0.28, 0.74 },
        borderDark    = { 0.46, 0.34, 0.18, 0.86 },
        specular      = { 1.00, 0.98, 0.92, 0.52 },
        specularGold  = { 1.00, 0.96, 0.86, 0.62 },
        divider       = { 0.64, 0.46, 0.20, 0.65 },
        -- Blizzard Built-in Parchment Tile (0 KB!)
        grainTexture  = "Interface\\Collections\\CollectionsBackgroundTile",
        grainAlpha    = 0.16,
        grainTint     = { 0.88, 0.78, 0.58 },
        -- High-Contrast Sepia & Espresso Ink Colors
        textPrimary   = { 0.17, 0.12, 0.07 },
        textGold      = { 0.49, 0.30, 0.04 },
        textSub       = { 0.35, 0.27, 0.18 },
        textMuted     = { 0.48, 0.39, 0.28 },
        textTeal      = { 0.07, 0.42, 0.39 },
        textBlue      = { 0.12, 0.33, 0.58 },
        textGreen     = { 0.10, 0.43, 0.22 },
        textRed       = { 0.68, 0.16, 0.14 },
        textOnAccent  = { 1.00, 0.96, 0.89 },
        textOnPill    = { 0.24, 0.16, 0.09 },
        shadowRGBA    = { 1.00, 0.97, 0.90, 0.45 },
        scrollFadeRGB = { 0.910, 0.848, 0.720 },
        rowHoverLeft  = { 0.72, 0.52, 0.20, 0.20 },
        rowHoverRight = { 0.72, 0.52, 0.20, 0.02 },
        bars = {
            gold  = { c1 = { 0.66, 0.44, 0.10 }, c2 = { 0.88, 0.64, 0.18 }, track = { 0.78, 0.70, 0.54, 0.92 } },
            teal  = { c1 = { 0.08, 0.44, 0.42 }, c2 = { 0.18, 0.66, 0.62 }, track = { 0.76, 0.72, 0.60, 0.92 } },
            blue  = { c1 = { 0.15, 0.34, 0.62 }, c2 = { 0.28, 0.52, 0.84 }, track = { 0.76, 0.71, 0.60, 0.92 } },
            red   = { c1 = { 0.56, 0.15, 0.14 }, c2 = { 0.78, 0.26, 0.24 }, track = { 0.80, 0.70, 0.58, 0.92 } },
            green = { c1 = { 0.12, 0.46, 0.24 }, c2 = { 0.24, 0.68, 0.38 }, track = { 0.76, 0.72, 0.58, 0.92 } },
            muted = { c1 = { 0.48, 0.40, 0.29 }, c2 = { 0.64, 0.54, 0.40 }, track = { 0.80, 0.73, 0.58, 0.92 } },
        },
        naBgLeft      = { 0.855, 0.925, 0.900, 0.98 },
        naBgRight     = { 0.912, 0.885, 0.798, 0.98 },
        naBorder      = { 0.14, 0.50, 0.46, 0.78 },
        naGoldLeft    = { 0.950, 0.886, 0.735, 0.98 },
        naGoldRight   = { 0.915, 0.848, 0.710, 0.98 },
        naGoldBorder  = { 0.68, 0.48, 0.16, 0.86 },
    },
}

-- ============================================================================
-- 2. Active Theme State & Live Hot-Switch Listeners
-- ============================================================================
local activeKey = "obsidian"
local listeners = {}

function Theme.GetKey()
    local saved = AC.GetSetting and AC.GetSetting("uiTheme") or nil
    if saved and Theme.SKINS[saved] then
        activeKey = saved
    end
    return activeKey
end

function Theme.Get()
    return Theme.SKINS[Theme.GetKey()] or Theme.SKINS.obsidian
end

function Theme.IsParchment()
    return Theme.GetKey() == "parchment"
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

-- Map light-on-dark colors to crisp high-contrast ink when Parchment theme is active
function Theme.AdaptTextColor(r, g, b)
    if not Theme.IsParchment() then
        return r, g, b
    end
    r = r or 0.9
    g = g or 0.85
    b = b or 0.75
    local lum = 0.299 * r + 0.587 * g + 0.114 * b
    if lum < 0.46 then
        return r, g, b
    end
    -- Detect hue family so semantic colors stay meaningful on warm parchment!
    if g > r + 0.14 and b > r + 0.12 then
        -- Cyan / Teal -> Deep Jade Teal
        return 0.06, 0.42, 0.39
    elseif g > r + 0.16 and g > b + 0.10 then
        -- Bright Green -> Forest Emerald
        return 0.09, 0.43, 0.21
    elseif b > r + 0.14 and b > g + 0.05 then
        -- Sky Blue -> Cobalt Ink
        return 0.11, 0.32, 0.58
    elseif r > g + 0.22 and r > b + 0.22 then
        -- Coral Red -> Deep Crimson Ink
        return 0.68, 0.15, 0.14
    elseif r > b + 0.22 and g > b + 0.12 then
        -- Warm Gold -> Antique Burnished Gold Ink
        return 0.48, 0.29, 0.04
    elseif lum >= 0.76 then
        -- Bright Cream / White -> Deep Espresso Ink
        return 0.17, 0.12, 0.07
    else
        -- Muted Stone -> Warm Sepia Ink
        return 0.38, 0.30, 0.20
    end
end

-- Map dark-card RGB fills to warm parchment equivalents when Parchment theme is active
function Theme.AdaptSurfaceColor(r, g, b, a)
    if not Theme.IsParchment() then
        return r, g, b, a
    end
    r = r or 0.09
    g = g or 0.08
    b = b or 0.07
    a = a or 0.95
    if a <= 0.02 then
        return r, g, b, a
    end
    local lum = 0.299 * r + 0.587 * g + 0.114 * b
    if lum > 0.48 then
        return r, g, b, a
    end
    -- Accent tint detection on dark cards (teal / crimson / green / purple / dark gold)
    if g > r + 0.025 and b > r + 0.020 then
        return 0.85, 0.91, 0.88, math.min(0.98, a)
    elseif r > g + 0.040 and r > b + 0.040 then
        return 0.93, 0.84, 0.80, math.min(0.98, a)
    elseif g > r + 0.025 and g > b + 0.015 then
        return 0.86, 0.92, 0.84, math.min(0.98, a)
    elseif lum < 0.068 then
        -- Recessed well
        return 0.855, 0.788, 0.642, math.min(0.98, a)
    elseif lum < 0.105 then
        -- Standard card
        return 0.935, 0.884, 0.772, math.min(0.98, a)
    else
        -- Elevated / highlighted card
        return 0.962, 0.920, 0.822, math.min(0.99, a)
    end
end

function Theme.AdaptBorderColor(r, g, b, a)
    if not Theme.IsParchment() then
        return r, g, b, a
    end
    r = r or 0.5
    g = g or 0.4
    b = b or 0.24
    a = a or 0.85
    if a <= 0.02 then return r, g, b, a end
    if g > r + 0.15 and b > r + 0.12 then
        return 0.14, 0.50, 0.46, math.min(0.90, a)
    elseif r > g + 0.20 and r > b + 0.20 then
        return 0.66, 0.20, 0.18, math.min(0.92, a)
    elseif r > 0.72 and g > 0.56 then
        return 0.68, 0.48, 0.18, math.min(0.95, a)
    else
        return 0.60, 0.46, 0.26, math.min(0.82, a)
    end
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

function Theme.SetTheme(themeKey, silent)
    local key = Theme.SKINS[themeKey] and themeKey or "obsidian"
    activeKey = key
    if AC.SetSetting then
        AC.SetSetting("uiTheme", key)
    end
    Theme.SyncChartsPalette()
    Theme.RefreshFonts()
    if AC.Surface and AC.Surface.ApplyThemeToAll then
        AC.Surface.ApplyThemeToAll()
    end
    for i = 1, #listeners do
        pcall(listeners[i], key)
    end
    if AC.InvalidateShellCache then AC.InvalidateShellCache() end
    if AC.RefreshUI and AC.uiFrame and AC.uiFrame.IsShown and AC.uiFrame:IsShown() then
        pcall(AC.RefreshUI, true)
    end
    if AC.RefreshHUD then pcall(AC.RefreshHUD) end
    if not silent and AC.Print then
        local L = AC.L
        local lbl = (key == "parchment") and L["经典羊皮手账"] or L["黑曜鎏金典籍"]
        AC.Print(string.format(L["界面皮肤已实时切换为「|cFFF0CB7E%s|r」。"], lbl))
    end
end

function Theme.ToggleTheme()
    local nextKey = Theme.IsParchment() and "obsidian" or "parchment"
    Theme.SetTheme(nextKey, false)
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
