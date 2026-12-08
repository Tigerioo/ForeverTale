-- ForeverTale: Zero-BackdropTemplate Material, Lighting & Hardware-Mask Surface Engine
-- Replaces 9-texture BackdropTemplate WHITE8x8 boxes with 2–6 direct GPU gradient/bevel textures:
--   * 55–65% fewer C++ Texture Regions across the entire UI
--   * Directional overhead lighting (SetGradient + 1px warm specular catchlight)
--   * 0-KB Feathered Gaussian Drop Shadows via GlowHalo.tga 4-quadrant corners + 4 gradient edges
--   * Hardware Circular Masking (CreateMaskTexture + TempPortraitAlphaMask) for all Wax Seals & Medallions
--   * 100% backwards-compatible SetBackdropColor / SetBackdropBorderColor methods + live Dual-Theme hot-recoloring!

local _, AC = ...
if not AC then return end

local Surface = {}
AC.Surface = Surface

local MEDIA = AC.MEDIA_PATH or "Interface\\AddOns\\ForeverTale\\Media\\"
local MASK_CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local HALO_TEX = MEDIA .. "GlowHalo.tga"
local WAX_TEX  = MEDIA .. "WaxSealRing.tga"

-- Weak-keyed registry of skinned frames so theme switching updates everything live with 0 leaks
local skinnedRegistry = setmetatable({}, { __mode = "k" })

-- Reusable ColorMixin scratch pair (0-byte GC on gradient updates!)
local colorMin, colorMax = nil, nil
local function GetColorPair(r1, g1, b1, a1, r2, g2, b2, a2)
    if type(CreateColor) ~= "function" then
        return nil, nil
    end
    if not colorMin then
        colorMin = CreateColor(r1, g1, b1, a1 or 1)
        colorMax = CreateColor(r2, g2, b2, a2 or 1)
        return colorMin, colorMax
    end
    if type(colorMin.SetRGBA) == "function" then
        colorMin:SetRGBA(r1, g1, b1, a1 or 1)
        colorMax:SetRGBA(r2, g2, b2, a2 or 1)
        return colorMin, colorMax
    end
    return CreateColor(r1, g1, b1, a1 or 1), CreateColor(r2, g2, b2, a2 or 1)
end

local function Clamp01(v)
    if v < 0 then return 0 elseif v > 1 then return 1 end
    return v
end

-- ============================================================================
-- 1. Cross-Engine GPU Gradient Primitives (1.60.1 / 12.x + Classic 1.15.8)
-- ============================================================================

-- Top -> Bottom vertical gradient (note: WoW SetGradient("VERTICAL", min=BOTTOM, max=TOP))
function Surface.SetVerticalGradient(tex, tr, tg, tb, ta, br, bg, bb, ba)
    if not tex then return end
    ta = ta or 1
    ba = ba or 1
    if type(tex.SetColorTexture) == "function" then
        tex:SetColorTexture(1, 1, 1, 1)
    elseif type(tex.SetTexture) == "function" then
        tex:SetTexture("Interface\\Buttons\\WHITE8x8")
    end
    if type(tex.SetGradient) == "function" and type(CreateColor) == "function" then
        local cBot, cTop = GetColorPair(br, bg, bb, ba, tr, tg, tb, ta)
        if cBot and cTop then
            local ok = pcall(tex.SetGradient, tex, "VERTICAL", cBot, cTop)
            if ok then return end
        end
    end
    if type(tex.SetGradientAlpha) == "function" then
        local ok = pcall(tex.SetGradientAlpha, tex, "VERTICAL", br, bg, bb, ba, tr, tg, tb, ta)
        if ok then return end
    end
    if type(tex.SetColorTexture) == "function" then
        tex:SetColorTexture((tr + br) * 0.5, (tg + bg) * 0.5, (tb + bb) * 0.5, (ta + ba) * 0.5)
    end
end

-- Left -> Right horizontal gradient (min=LEFT, max=RIGHT)
function Surface.SetHorizontalGradient(tex, lr, lg, lb, la, rr, rg, rb, ra)
    if not tex then return end
    la = la or 1
    ra = ra or 1
    if type(tex.SetColorTexture) == "function" then
        tex:SetColorTexture(1, 1, 1, 1)
    elseif type(tex.SetTexture) == "function" then
        tex:SetTexture("Interface\\Buttons\\WHITE8x8")
    end
    if type(tex.SetGradient) == "function" and type(CreateColor) == "function" then
        local cLeft, cRight = GetColorPair(lr, lg, lb, la, rr, rg, rb, ra)
        if cLeft and cRight then
            local ok = pcall(tex.SetGradient, tex, "HORIZONTAL", cLeft, cRight)
            if ok then return end
        end
    end
    if type(tex.SetGradientAlpha) == "function" then
        local ok = pcall(tex.SetGradientAlpha, tex, "HORIZONTAL", lr, lg, lb, la, rr, rg, rb, ra)
        if ok then return end
    end
    if type(tex.SetColorTexture) == "function" then
        tex:SetColorTexture((lr + rr) * 0.5, (lg + rg) * 0.5, (lb + rb) * 0.5, (la + ra) * 0.5)
    end
end

-- ============================================================================
-- 2. Hardware Circular Masking Helper (Zero Square Corners!)
-- ============================================================================
function Surface.ApplyCircleMask(parent, tex)
    if not (parent and tex) then return nil end
    if tex._ftCircleMask then return tex._ftCircleMask end
    if type(parent.CreateMaskTexture) == "function" and type(tex.AddMaskTexture) == "function" then
        local ok, mask = pcall(parent.CreateMaskTexture, parent)
        if ok and type(mask) == "table" and type(mask.SetAllPoints) == "function" then
            mask:SetAllPoints(tex)
            pcall(mask.SetTexture, mask, MASK_CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            pcall(tex.AddMaskTexture, tex, mask)
            tex._ftCircleMask = mask
            return mask
        end
    end
    return nil
end

-- ============================================================================
-- 3. 0-KB Feathered Gaussian Outer Drop Shadow (GlowHalo 4 Quadrants + 4 Edges)
-- ============================================================================
function Surface.AddDropShadow(frame, spread, alpha)
    if not frame or frame._ftShadow then return frame and frame._ftShadow end
    spread = spread or 12
    alpha = alpha or 0.46
    local sh = CreateFrame("Frame", nil, frame)
    sh:SetPoint("TOPLEFT", frame, "TOPLEFT", -spread, spread)
    sh:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", spread, -spread)
    local lv = (type(frame.GetFrameLevel) == "function" and frame:GetFrameLevel()) or 2
    if type(sh.SetFrameLevel) == "function" then
        sh:SetFrameLevel(math.max(0, lv - 1))
    end
    if type(sh.EnableMouse) == "function" then sh:EnableMouse(false) end

    -- 4 Feathered Edges (pure GPU SetGradient)
    local top = sh:CreateTexture(nil, "BACKGROUND", nil, -8)
    top:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, spread)
    top:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", 0, 0)
    Surface.SetVerticalGradient(top, 0, 0, 0, 0, 0, 0, 0, alpha * 0.72)

    local bot = sh:CreateTexture(nil, "BACKGROUND", nil, -8)
    bot:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, 0)
    bot:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, -spread)
    Surface.SetVerticalGradient(bot, 0, 0, 0, alpha, 0, 0, 0, 0)

    local left = sh:CreateTexture(nil, "BACKGROUND", nil, -8)
    left:SetPoint("TOPLEFT", frame, "TOPLEFT", -spread, 0)
    left:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 0, 0)
    Surface.SetHorizontalGradient(left, 0, 0, 0, 0, 0, 0, 0, alpha * 0.82)

    local right = sh:CreateTexture(nil, "BACKGROUND", nil, -8)
    right:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", spread, 0)
    Surface.SetHorizontalGradient(right, 0, 0, 0, alpha * 0.82, 0, 0, 0, 0)

    -- 4 Rounded Gaussian Corners (cropped quadrants of existing GlowHalo.tga tinted black -> 0 KB!)
    local corners = {
        { "TOPLEFT",     "TOPLEFT",     -spread,  spread, 0.0, 0.5, 0.0, 0.5, alpha * 0.78 },
        { "TOPRIGHT",    "TOPRIGHT",     spread,  spread, 0.5, 1.0, 0.0, 0.5, alpha * 0.78 },
        { "BOTTOMLEFT",  "BOTTOMLEFT",  -spread, -spread, 0.0, 0.5, 0.5, 1.0, alpha * 0.95 },
        { "BOTTOMRIGHT", "BOTTOMRIGHT",  spread, -spread, 0.5, 1.0, 0.5, 1.0, alpha * 0.95 },
    }
    for i = 1, 4 do
        local c = corners[i]
        local t = sh:CreateTexture(nil, "BACKGROUND", nil, -8)
        t:SetSize(spread, spread)
        t:SetPoint(c[1], frame, c[2], c[3], c[4])
        t:SetTexture(HALO_TEX)
        t:SetTexCoord(c[5], c[6], c[7], c[8])
        t:SetVertexColor(0, 0, 0, c[9])
    end

    frame._ftShadow = sh
    return sh
end

-- ============================================================================
-- 4. Fade-out Ornamental Hairline Divider (2-Half Horizontal Gradient + Center Diamond)
-- ============================================================================
function Surface.CreateDivider(parent, yOffset, inset, withDiamond)
    inset = inset or 12
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetHeight(5)
    if yOffset then
        holder:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, yOffset)
        holder:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -inset, yOffset)
    end
    local Theme = AC.Theme
    local dc = (Theme and Theme.Color("divider")) or { 0.84, 0.66, 0.32, 0.58 }

    local left = holder:CreateTexture(nil, "ARTWORK")
    left:SetPoint("LEFT", holder, "LEFT", 0, 0)
    left:SetPoint("RIGHT", holder, "CENTER", 0, 0)
    left:SetHeight(1)
    Surface.SetHorizontalGradient(left, dc[1], dc[2], dc[3], 0.02, dc[1], dc[2], dc[3], dc[4] or 0.60)

    local right = holder:CreateTexture(nil, "ARTWORK")
    right:SetPoint("LEFT", holder, "CENTER", 0, 0)
    right:SetPoint("RIGHT", holder, "RIGHT", 0, 0)
    right:SetHeight(1)
    Surface.SetHorizontalGradient(right, dc[1], dc[2], dc[3], dc[4] or 0.60, dc[1], dc[2], dc[3], 0.02)

    holder.leftLine = left
    holder.rightLine = right

    if withDiamond ~= false then
        local dia = holder:CreateTexture(nil, "OVERLAY")
        dia:SetSize(4, 4)
        dia:SetPoint("CENTER", holder, "CENTER", 0, 0)
        dia:SetColorTexture(dc[1], dc[2], dc[3], 0.90)
        if type(dia.SetRotation) == "function" then
            pcall(dia.SetRotation, dia, math.pi * 0.25)
        end
        holder.diamond = dia
    end
    return holder
end

-- ============================================================================
-- 5. Sculpted Corner Filigree (4 Thin Beveled Corner Accents instead of 8 Blocky Bars)
-- ============================================================================
function Surface.AddCornerFiligree(parent, len, thick, color)
    len = len or 14
    thick = thick or 2
    local Theme = AC.Theme
    local c = color or (Theme and Theme.Color("borderBright")) or { 0.96, 0.80, 0.40, 0.95 }
    local topA = c[4] or 0.95
    local botC = { c[1] * 0.72, c[2] * 0.68, c[3] * 0.62, topA * 0.82 }
    parent._corners = parent._corners or {}
    local specs = {
        { "TOPLEFT",     2, -2, len, thick, c,    true  }, { "TOPLEFT",     2, -2, thick, len, c,    false },
        { "TOPRIGHT",   -2, -2, len, thick, c,    true  }, { "TOPRIGHT",   -2, -2, thick, len, c,    false },
        { "BOTTOMLEFT",  2,  2, len, thick, botC, true  }, { "BOTTOMLEFT",  2,  2, thick, len, botC, false },
        { "BOTTOMRIGHT",-2,  2, len, thick, botC, true  }, { "BOTTOMRIGHT",-2,  2, thick, len, botC, false },
    }
    for i = 1, #specs do
        local s = specs[i]
        local t = parent._corners[i]
        if not t then
            t = parent:CreateTexture(nil, "OVERLAY", nil, 4)
            parent._corners[i] = t
        end
        t:ClearAllPoints()
        t:SetPoint(s[1], parent, s[1], s[2], s[3])
        t:SetSize(s[4], s[5])
        local col = s[6]
        t:SetColorTexture(col[1], col[2], col[3], col[4] or 0.92)
    end
    return parent._corners
end

-- ============================================================================
-- 6. Unified Zero-BackdropTemplate Surface Factory (L0–L3 Physical Elevations)
-- ============================================================================
-- Modes:
--   "card"  / "pill" / "slot" / "well" (opaque default): 3 C++ Textures (outer border + inset vertical gradient + top 1px specular)
--   "hero"  / "hud"  / "translucent"  (directional 4-edge bevel): 6 C++ Textures (4 directional gradient bevel edges + gradient body + top specular) [+ optional Blizzard micro-grain + feathered drop shadow]
--   "row"   (hoverable nav/list row): 2 C++ Textures (horizontal fade hover bg + optional active left pillar)

local function ApplyGradientToBody(surf, r, g, b, a)
    local isLight = AC.Theme and AC.Theme.IsParchment() and not surf.keepDark
    local ar, ag, ab, aa = r, g, b, a or 0.96
    if isLight and not surf.skipThemeAdapt then
        ar, ag, ab, aa = AC.Theme.AdaptSurfaceColor(r, g, b, a or 0.96)
    end
    if aa <= 0.01 then
        if surf.body then surf.body:Hide() end
        if surf.spec then surf.spec:Hide() end
        if surf.outer then surf.outer:Hide() end
        if surf.edges then
            for i = 1, 4 do surf.edges[i]:Hide() end
        end
        return
    end
    if surf.body then surf.body:Show() end
    if surf.outer then surf.outer:Show() end
    if surf.edges then
        for i = 1, 4 do surf.edges[i]:Show() end
    end

    local tr, tg, tb, br, bg, bb
    if surf.role == "well" then
        -- Recessed well: darker top -> subtly lighter bottom
        tr, tg, tb = Clamp01(ar * 0.84), Clamp01(ag * 0.84), Clamp01(ab * 0.84)
        br, bg, bb = Clamp01(ar * 1.12), Clamp01(ag * 1.12), Clamp01(ab * 1.10)
    elseif isLight then
        -- Parchment lit page: brighter cream top -> slightly warmer parchment bottom
        tr, tg, tb = Clamp01(ar * 1.03), Clamp01(ag * 1.03), Clamp01(ab * 1.04)
        br, bg, bb = Clamp01(ar * 0.93), Clamp01(ag * 0.91), Clamp01(ab * 0.87)
    else
        -- Obsidian overhead light: subtly warmer/lit top -> deeper grounded bottom
        tr, tg, tb = Clamp01(ar * 1.24 + 0.012), Clamp01(ag * 1.22 + 0.010), Clamp01(ab * 1.18 + 0.008)
        br, bg, bb = Clamp01(ar * 0.72), Clamp01(ag * 0.72), Clamp01(ab * 0.74)
    end
    Surface.SetVerticalGradient(surf.body, tr, tg, tb, aa, br, bg, bb, aa)

    if surf.spec then
        if aa < 0.15 or surf.role == "well" then
            surf.spec:Hide()
        else
            local sp = (AC.Theme and AC.Theme.Get().specular) or { 1, 0.94, 0.76, 0.20 }
            surf.spec:SetColorTexture(sp[1], sp[2], sp[3], (sp[4] or 0.20) * aa)
            surf.spec:Show()
        end
    end
end

local function ApplyBevelBorder(surf, r, g, b, a)
    local isLight = AC.Theme and AC.Theme.IsParchment() and not surf.keepDark
    local ar, ag, ab, aa = r, g, b, a or 0.85
    if isLight and not surf.skipThemeAdapt then
        ar, ag, ab, aa = AC.Theme.AdaptBorderColor(r, g, b, a or 0.85)
    end
    if aa <= 0.01 then
        if surf.outer then surf.outer:Hide() end
        if surf.edges then
            for i = 1, 4 do surf.edges[i]:Hide() end
        end
        return
    end
    if surf.edges then
        -- 4-Edge Directional Metallic Bevel: Bright lit top -> gradient sides -> shaded bottom!
        local eTop, eBot, eLeft, eRight = surf.edges[1], surf.edges[2], surf.edges[3], surf.edges[4]
        local topR, topG, topB = Clamp01(ar * 1.26 + 0.04), Clamp01(ag * 1.24 + 0.03), Clamp01(ab * 1.18 + 0.02)
        local botR, botG, botB = Clamp01(ar * 0.54), Clamp01(ag * 0.52), Clamp01(ab * 0.50)
        eTop:SetColorTexture(topR, topG, topB, Clamp01(aa * 1.08))
        eBot:SetColorTexture(botR, botG, botB, Clamp01(aa * 0.92))
        Surface.SetVerticalGradient(eLeft,  topR * 0.92, topG * 0.92, topB * 0.92, aa, botR, botG, botB, aa * 0.90)
        Surface.SetVerticalGradient(eRight, topR * 0.92, topG * 0.92, topB * 0.92, aa, botR, botG, botB, aa * 0.90)
        for i = 1, 4 do surf.edges[i]:Show() end
    elseif surf.outer then
        -- Fast 3-texture card/pill mode: vertical bevel gradient on outer 1px frame!
        local topR, topG, topB = Clamp01(ar * 1.22 + 0.03), Clamp01(ag * 1.20 + 0.02), Clamp01(ab * 1.14 + 0.01)
        local botR, botG, botB = Clamp01(ar * 0.58), Clamp01(ag * 0.56), Clamp01(ab * 0.54)
        Surface.SetVerticalGradient(surf.outer, topR, topG, topB, aa, botR, botG, botB, aa * 0.92)
        surf.outer:Show()
    end
end

local function InstallCompatMethods(frame)
    frame.SetBackdrop = function(self, info)
        if info == nil then
            self:SetBackdropColor(0, 0, 0, 0)
            self:SetBackdropBorderColor(0, 0, 0, 0)
        end
    end
    frame.SetBackdropColor = function(self, r, g, b, a)
        local surf = self._ftSurface
        if not surf then return end
        surf.rawBg = surf.rawBg or {}
        surf.rawBg[1], surf.rawBg[2], surf.rawBg[3], surf.rawBg[4] = r, g, b, a or 0.96
        ApplyGradientToBody(surf, r, g, b, a or 0.96)
    end
    frame.SetBackdropBorderColor = function(self, r, g, b, a)
        local surf = self._ftSurface
        if not surf then return end
        surf.rawBd = surf.rawBd or {}
        surf.rawBd[1], surf.rawBd[2], surf.rawBd[3], surf.rawBd[4] = r, g, b, a or 0.85
        ApplyBevelBorder(surf, r, g, b, a or 0.85)
    end
end

function Surface.Skin(frame, bg, border, edgeSize, opts)
    if not frame then return nil end
    opts = opts or {}
    local role = opts.role or "card"
    local keepDark = opts.keepDark == true
    local es = math.max(1, math.floor(edgeSize or 1))
    local alpha = (bg and bg[4]) or 0.96
    local useFourEdges = (role == "hero" or role == "hud" or opts.fourEdges == true or (alpha > 0.02 and alpha < 0.92))

    local surf = frame._ftSurface
    if type(surf) ~= "table" then
        surf = {
            role = role,
            keepDark = keepDark,
            edgeSize = es,
            skipThemeAdapt = opts.skipThemeAdapt == true,
            themeRole = opts.themeRole,
        }
        frame._ftSurface = surf
        if keepDark then frame._keepDarkStage = true end

        if role == "row" then
            -- Ultra-lean 2-texture hoverable row!
            local body = frame:CreateTexture(nil, "BACKGROUND", nil, -2)
            body:SetAllPoints(frame)
            surf.body = body
        elseif useFourEdges then
            -- 4-Edge Directional Bevel + Gradient Body + Specular (6 textures total, 0 alpha bleed!)
            local body = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
            body:SetPoint("TOPLEFT", frame, "TOPLEFT", es, -es)
            body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -es, es)
            surf.body = body

            local eTop = frame:CreateTexture(nil, "BORDER", nil, 1)
            eTop:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
            eTop:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
            eTop:SetHeight(es)

            local eBot = frame:CreateTexture(nil, "BORDER", nil, 1)
            eBot:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
            eBot:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
            eBot:SetHeight(es)

            local eLeft = frame:CreateTexture(nil, "BORDER", nil, 1)
            eLeft:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -es)
            eLeft:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, es)
            eLeft:SetWidth(es)

            local eRight = frame:CreateTexture(nil, "BORDER", nil, 1)
            eRight:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -es)
            eRight:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, es)
            eRight:SetWidth(es)

            surf.edges = { eTop, eBot, eLeft, eRight }

            local spec = frame:CreateTexture(nil, "BORDER", nil, 2)
            spec:SetPoint("TOPLEFT", frame, "TOPLEFT", es, -es)
            spec:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -es, -es)
            spec:SetHeight(1)
            if type(spec.SetBlendMode) == "function" then
                pcall(spec.SetBlendMode, spec, "ADD")
            end
            surf.spec = spec
        else
            -- Ultra-lean 3-texture opaque card/pill/slot (67% fewer textures than BackdropTemplate!)
            local outer = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
            outer:SetAllPoints(frame)
            surf.outer = outer

            local body = frame:CreateTexture(nil, "BACKGROUND", nil, -3)
            body:SetPoint("TOPLEFT", frame, "TOPLEFT", es, -es)
            body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -es, es)
            surf.body = body

            local spec = frame:CreateTexture(nil, "BACKGROUND", nil, -2)
            spec:SetPoint("TOPLEFT", frame, "TOPLEFT", es, -es)
            spec:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -es, -es)
            spec:SetHeight(1)
            if type(spec.SetBlendMode) == "function" then
                pcall(spec.SetBlendMode, spec, "ADD")
            end
            surf.spec = spec
        end

        -- Optional Blizzard Native Micro-Grain Overlay (UI-Background-Rock / CollectionsBackgroundTile, 0 KB!)
        if opts.grain then
            local gr = frame:CreateTexture(nil, "BACKGROUND", nil, -2)
            gr:SetPoint("TOPLEFT", frame, "TOPLEFT", es, -es)
            gr:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -es, es)
            local sk = AC.Theme and AC.Theme.Get() or nil
            local gTex = (sk and not keepDark and sk.grainTexture) or "Interface\\FrameGeneral\\UI-Background-Rock"
            local gAlp = (sk and not keepDark and sk.grainAlpha) or 0.08
            local gCol = (sk and not keepDark and sk.grainTint) or { 0.95, 0.86, 0.70 }
            pcall(gr.SetTexture, gr, gTex, "REPEAT", "REPEAT")
            if type(gr.SetHorizTile) == "function" then pcall(gr.SetHorizTile, gr, true) end
            if type(gr.SetVertTile) == "function" then pcall(gr.SetVertTile, gr, true) end
            gr:SetVertexColor(gCol[1], gCol[2], gCol[3], gAlp)
            surf.grain = gr
        end

        if opts.shadow then
            Surface.AddDropShadow(frame, opts.shadowSpread or 12, opts.shadowAlpha or 0.46)
        end

        InstallCompatMethods(frame)
        skinnedRegistry[frame] = surf
    else
        if keepDark then
            surf.keepDark = true
            frame._keepDarkStage = true
        end
        if opts.themeRole then surf.themeRole = opts.themeRole end
        if opts.skipThemeAdapt ~= nil then surf.skipThemeAdapt = opts.skipThemeAdapt == true end
    end

    if bg then
        frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 0.96)
    end
    if border then
        frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 0.85)
    end
    return surf
end

-- ============================================================================
-- 7. Hardware Circular Masked Medallion Factory (Zero Square Icon Bleed!)
-- ============================================================================
-- Used across HeroCodex, LifeStamps (66 seals), Heritage (65 crests), Warband, Alerts, Poster!
function Surface.CreateMedallion(parent, size, opts)
    opts = opts or {}
    size = size or 42
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(size, size)

    -- Optional radial glow halo behind medallion (ADD blend)
    if opts.withHalo ~= false then
        local halo = holder:CreateTexture(nil, "BACKGROUND", nil, -1)
        local hsz = math.floor(size * 1.48)
        halo:SetSize(hsz, hsz)
        halo:SetPoint("CENTER", holder, "CENTER", 0, 0)
        halo:SetTexture(HALO_TEX)
        if type(halo.SetBlendMode) == "function" then pcall(halo.SetBlendMode, halo, "ADD") end
        halo:SetVertexColor(0.96, 0.78, 0.32, 0.28)
        holder.halo = halo
    end

    -- Recessed dark circular backing well
    local well = holder:CreateTexture(nil, "BACKGROUND", nil, 0)
    local iconSz = math.max(12, math.floor(size * 0.68))
    well:SetSize(iconSz + 2, iconSz + 2)
    well:SetPoint("CENTER", holder, "CENTER", 0, 0)
    well:SetColorTexture(0.05, 0.04, 0.03, 0.96)
    Surface.ApplyCircleMask(holder, well)
    holder.well = well

    -- Hardware circular masked icon (TempPortraitAlphaMask!)
    local icon = holder:CreateTexture(nil, "ARTWORK", nil, 1)
    icon:SetSize(iconSz, iconSz)
    icon:SetPoint("CENTER", holder, "CENTER", 0, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    Surface.ApplyCircleMask(holder, icon)
    holder.icon = icon

    -- Sculpted Hollow Metallic/Wax Bezel Ring (overlays icon outer rim cleanly!)
    local ring = holder:CreateTexture(nil, "OVERLAY", nil, 2)
    ring:SetAllPoints(holder)
    ring:SetTexture(WAX_TEX)
    ring:SetVertexColor(0.95, 0.78, 0.34, 1.0)
    holder.ring = ring

    function holder:SetMedallion(iconPath, r, g, b, haloAlpha, desat)
        if iconPath then
            self.icon:SetTexture(iconPath)
        end
        if type(self.icon.SetDesaturated) == "function" then
            self.icon:SetDesaturated(desat == true)
        end
        self.icon:SetVertexColor(desat and 0.55 or 1, desat and 0.55 or 1, desat and 0.55 or 1, desat and 0.65 or 1)
        if r and g and b then
            self.ring:SetVertexColor(r, g, b, desat and 0.45 or 1.0)
            if self.halo then
                if haloAlpha and haloAlpha > 0 and not desat then
                    self.halo:SetVertexColor(r, g, b, haloAlpha)
                    self.halo:Show()
                else
                    self.halo:Hide()
                end
            end
        end
    end

    return holder
end

-- ============================================================================
-- 8. Crisp Native Gold Star Row (Replaces Monochrome Text "★★★☆☆"!)
-- ============================================================================
function Surface.CreateStarRow(parent, maxStars, starSize, gap)
    maxStars = maxStars or 5
    starSize = starSize or 11
    gap = gap or 2
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(maxStars * starSize + math.max(0, maxStars - 1) * gap, starSize)
    holder.stars = {}
    for i = 1, maxStars do
        local st = holder:CreateTexture(nil, "OVERLAY", nil, 3)
        st:SetSize(starSize, starSize)
        st:SetPoint("LEFT", holder, "LEFT", (i - 1) * (starSize + gap), 0)
        st:SetTexture("Interface\\COMMON\\ReputationStar")
        st:SetTexCoord(0.0, 0.5, 0.0, 0.5)
        holder.stars[i] = st
    end
    function holder:SetStars(litCount, totalCount, r, g, b)
        litCount = tonumber(litCount) or 0
        totalCount = math.min(maxStars, tonumber(totalCount) or maxStars)
        local w = totalCount * starSize + math.max(0, totalCount - 1) * gap
        self:SetWidth(math.max(starSize, w))
        for i = 1, maxStars do
            local st = self.stars[i]
            if i <= totalCount then
                st:Show()
                if i <= litCount then
                    st:SetTexCoord(0.0, 0.5, 0.0, 0.5)
                    st:SetVertexColor(r or 1.0, g or 0.85, b or 0.36, 1.0)
                else
                    st:SetTexCoord(0.5, 1.0, 0.0, 0.5)
                    st:SetVertexColor(0.55, 0.50, 0.42, 0.36)
                end
            else
                st:Hide()
            end
        end
    end
    return holder
end

-- ============================================================================
-- 9. Live Dual-Theme Hot-Retheming Engine (0 Cost on Default Obsidian!)
-- ============================================================================
function Surface.RethemeFontStrings(rootFrame)
    if type(rootFrame) ~= "table" or rootFrame._keepDarkStage then return end
    local isLight = AC.Theme and AC.Theme.IsParchment()
    if type(rootFrame.GetRegions) == "function" then
        local regs = { rootFrame:GetRegions() }
        for i = 1, #regs do
            local reg = regs[i]
            if type(reg) == "table" and type(reg.GetObjectType) == "function" and reg:GetObjectType() == "FontString" then
                if not reg._ftKeepColor then
                    if reg._ftColorToken and AC.Theme then
                        local c = AC.Theme.Color(reg._ftColorToken)
                        if c then reg:SetTextColor(c[1], c[2], c[3]) end
                    elseif type(reg.GetTextColor) == "function" then
                        if not reg._ftOrigRGB then
                            local r, g, b = reg:GetTextColor()
                            if type(r) == "number" and type(g) == "number" and type(b) == "number" then
                                reg._ftOrigRGB = { r, g, b }
                            end
                        end
                        local orig = reg._ftOrigRGB
                        if orig then
                            if isLight then
                                local ar, ag, ab = AC.Theme.AdaptTextColor(orig[1], orig[2], orig[3])
                                reg:SetTextColor(ar, ag, ab)
                            else
                                reg:SetTextColor(orig[1], orig[2], orig[3])
                            end
                        end
                    end
                end
            end
        end
    end
    if type(rootFrame.GetChildren) == "function" then
        local kids = { rootFrame:GetChildren() }
        for i = 1, #kids do
            if type(kids[i]) == "table" and not kids[i]._keepDarkStage then
                Surface.RethemeFontStrings(kids[i])
            end
        end
    end
end

function Surface.ApplyThemeToAll()
    local sk = AC.Theme and AC.Theme.Get()
    if not sk then return end
    for frame, surf in pairs(skinnedRegistry) do
        if surf.grain then
            local gTex = (not surf.keepDark and sk.grainTexture) or "Interface\\FrameGeneral\\UI-Background-Rock"
            local gAlp = (not surf.keepDark and sk.grainAlpha) or 0.08
            local gCol = (not surf.keepDark and sk.grainTint) or { 0.95, 0.86, 0.70 }
            pcall(surf.grain.SetTexture, surf.grain, gTex, "REPEAT", "REPEAT")
            surf.grain:SetVertexColor(gCol[1], gCol[2], gCol[3], gAlp)
        end
        if surf.themeRole == "shell" and not surf.keepDark then
            surf.rawBg = { sk.shellTop[1], sk.shellTop[2], sk.shellTop[3], sk.shellTop[4] }
            surf.rawBd = { sk.borderGold[1], sk.borderGold[2], sk.borderGold[3], sk.borderGold[4] }
            ApplyGradientToBody(surf, surf.rawBg[1], surf.rawBg[2], surf.rawBg[3], surf.rawBg[4])
            ApplyBevelBorder(surf, surf.rawBd[1], surf.rawBd[2], surf.rawBd[3], surf.rawBd[4])
        else
            if surf.rawBg then
                ApplyGradientToBody(surf, surf.rawBg[1], surf.rawBg[2], surf.rawBg[3], surf.rawBg[4])
            end
            if surf.rawBd then
                ApplyBevelBorder(surf, surf.rawBd[1], surf.rawBd[2], surf.rawBd[3], surf.rawBd[4])
            end
        end
    end
    if AC.uiFrame then Surface.RethemeFontStrings(AC.uiFrame) end
    if AC.quickSearchFrame then Surface.RethemeFontStrings(AC.quickSearchFrame) end
    if _G.ForeverTalePosterFrame then Surface.RethemeFontStrings(_G.ForeverTalePosterFrame) end
end
