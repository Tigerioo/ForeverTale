-- ForeverTale: Native C++ GPU AnimationGroup Micro-Motion System
-- 100% engine-thread driven (60/120/144Hz), 0 Lua CPU, 0 idle OnUpdate, 0 GC!
-- Automatically respects user's "reducedMotion" accessibility setting.

local _, AC = ...
if not AC then return end

local Motion = {}
AC.Motion = Motion

local function IsReduced()
    return AC.Theme and AC.Theme.IsReducedMotion and AC.Theme.IsReducedMotion()
end

-- ============================================================================
-- 1. Smooth Panel Reveal (0.14s Alpha 0->1 + subtle 8px vertical settle)
-- ============================================================================
function Motion.AttachReveal(frame, dy, duration)
    if not frame or type(frame.CreateAnimationGroup) ~= "function" then return nil end
    if frame._ftRevealAG then return frame._ftRevealAG end
    local ok, ag = pcall(frame.CreateAnimationGroup, frame)
    if not ok or type(ag) ~= "table" or type(ag.CreateAnimation) ~= "function" then return nil end
    local dur = duration or 0.14

    local a = ag:CreateAnimation("Alpha")
    if a then
        a:SetFromAlpha(0.05)
        a:SetToAlpha(1.0)
        a:SetDuration(dur)
        if type(a.SetSmoothing) == "function" then a:SetSmoothing("OUT") end
    end
    if dy and dy ~= 0 then
        local tr = ag:CreateAnimation("Translation")
        if tr then
            tr:SetOffset(0, dy)
            tr:SetDuration(dur)
            if type(tr.SetSmoothing) == "function" then tr:SetSmoothing("OUT") end
        end
    end
    frame._ftRevealAG = ag
    return ag
end

function Motion.PlayReveal(frame, dy, duration)
    if not frame then return end
    if IsReduced() then
        frame:SetAlpha(1)
        return
    end
    local ag = frame._ftRevealAG or Motion.AttachReveal(frame, dy or 8, duration or 0.14)
    if ag and type(ag.Play) == "function" then
        if type(ag.Stop) == "function" then ag:Stop() end
        pcall(ag.Play, ag)
    end
end

-- ============================================================================
-- 2. Smooth Specular Hover Glow (Engine-Safe Alpha, Never Clobbers Gradients!)
-- ============================================================================
function Motion.AttachHoverGlow(frame, r, g, b, maxAlpha)
    if not frame or frame._ftHoverGlow then return frame and frame._ftHoverGlow end
    local peak = tonumber(maxAlpha) or 0.14
    if peak < 0.02 then peak = 0.02 elseif peak > 0.35 then peak = 0.35 end

    local glow = frame:CreateTexture(nil, "OVERLAY", nil, 3)
    glow:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
    glow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
    -- Use direct tinted ColorTexture + BLEND + peak-clamped Alpha (never SetVerticalGradient + SetAlpha(1),
    -- which resets vertex alpha to 1.0 solid white in WoW 1.60.1 / 10.x+ engines!)
    glow:SetColorTexture(r or 1.0, g or 0.88, b or 0.48, 1.0)
    if type(glow.SetBlendMode) == "function" then pcall(glow.SetBlendMode, glow, "BLEND") end
    glow:SetAlpha(0)
    glow:Hide()
    frame._ftHoverGlow = glow
    frame._ftHoverPeak = peak

    if type(glow.CreateAnimationGroup) == "function" then
        local okIn, agIn = pcall(glow.CreateAnimationGroup, glow)
        if okIn and type(agIn) == "table" and type(agIn.CreateAnimation) == "function" then
            local a = agIn:CreateAnimation("Alpha")
            if type(a) == "table" then
                a:SetFromAlpha(0)
                a:SetToAlpha(peak)
                a:SetDuration(0.11)
                if type(a.SetSmoothing) == "function" then a:SetSmoothing("OUT") end
            end
            if type(agIn.SetScript) == "function" then
                agIn:SetScript("OnPlay", function() glow:Show() end)
                agIn:SetScript("OnFinished", function() glow:SetAlpha(peak); glow:Show() end)
            end
            frame._ftHoverIn = agIn
        end
        local okOut, agOut = pcall(glow.CreateAnimationGroup, glow)
        if okOut and type(agOut) == "table" and type(agOut.CreateAnimation) == "function" then
            local a = agOut:CreateAnimation("Alpha")
            if type(a) == "table" then
                a:SetFromAlpha(peak)
                a:SetToAlpha(0)
                a:SetDuration(0.14)
                if type(a.SetSmoothing) == "function" then a:SetSmoothing("OUT") end
            end
            if type(agOut.SetScript) == "function" then
                agOut:SetScript("OnFinished", function() glow:SetAlpha(0); glow:Hide() end)
            end
            frame._ftHoverOut = agOut
        end
    end

    if type(frame.HookScript) == "function" then
        pcall(frame.HookScript, frame, "OnHide", function(self)
            if self._ftHoverIn then self._ftHoverIn:Stop() end
            if self._ftHoverOut then self._ftHoverOut:Stop() end
            if self._ftHoverGlow then
                self._ftHoverGlow:SetAlpha(0)
                self._ftHoverGlow:Hide()
            end
        end)
    end

    return glow
end

function Motion.SetHoverState(frame, hovered)
    if not frame or not frame._ftHoverGlow then return end
    local glow = frame._ftHoverGlow
    local peak = frame._ftHoverPeak or 0.14
    if IsReduced() then
        if hovered then
            glow:SetAlpha(peak)
            glow:Show()
        else
            glow:SetAlpha(0)
            glow:Hide()
        end
        return
    end
    if hovered then
        if frame._ftHoverOut then frame._ftHoverOut:Stop() end
        glow:Show()
        if frame._ftHoverIn then
            frame._ftHoverIn:Stop()
            pcall(frame._ftHoverIn.Play, frame._ftHoverIn)
        else
            glow:SetAlpha(peak)
        end
    else
        if frame._ftHoverIn then frame._ftHoverIn:Stop() end
        if frame._ftHoverOut and glow:IsShown() then
            frame._ftHoverOut:Stop()
            pcall(frame._ftHoverOut.Play, frame._ftHoverOut)
        else
            glow:SetAlpha(0)
            glow:Hide()
        end
    end
end

-- ============================================================================
-- 3. Luminous Sheen Sweep (Native C++ Translation + Alpha -> Replaces Alerts OnUpdate!)
-- ============================================================================
function Motion.PlaySheenSweep(sheenTex, travelWidth, peakAlpha, duration)
    if not sheenTex then return end
    if IsReduced() then
        sheenTex:SetAlpha(0)
        return
    end
    if type(sheenTex.CreateAnimationGroup) ~= "function" then return end
    local ag = sheenTex._ftSheenAG
    if not ag then
        local ok, g = pcall(sheenTex.CreateAnimationGroup, sheenTex)
        if not ok or type(g) ~= "table" or type(g.CreateAnimation) ~= "function" then return end
        local tr = g:CreateAnimation("Translation")
        local aIn = g:CreateAnimation("Alpha")
        local aOut = g:CreateAnimation("Alpha")
        if type(tr) == "table" and type(aIn) == "table" and type(aOut) == "table" then
            tr:SetOrder(1)
            aIn:SetOrder(1)
            aOut:SetOrder(1)
            if type(tr.SetSmoothing) == "function" then tr:SetSmoothing("IN_OUT") end
            g._tr, g._aIn, g._aOut = tr, aIn, aOut
        end
        if type(g.SetScript) == "function" then
            g:SetScript("OnPlay", function() sheenTex:Show() end)
            g:SetScript("OnFinished", function() sheenTex:SetAlpha(0); sheenTex:Hide() end)
            g:SetScript("OnStop", function() sheenTex:SetAlpha(0); sheenTex:Hide() end)
        end
        sheenTex._ftSheenAG = g
        ag = g
    end
    local dur = duration or 0.62
    local peak = peakAlpha or 0.30
    if ag._tr then
        ag._tr:SetOffset(travelWidth or 580, 0)
        ag._tr:SetDuration(dur)
    end
    if ag._aIn then
        ag._aIn:SetFromAlpha(0)
        ag._aIn:SetToAlpha(peak)
        ag._aIn:SetDuration(dur * 0.42)
    end
    if ag._aOut then
        ag._aOut:SetStartDelay(dur * 0.42)
        ag._aOut:SetFromAlpha(peak)
        ag._aOut:SetToAlpha(0)
        ag._aOut:SetDuration(dur * 0.58)
    end
    ag:Stop()
    sheenTex:SetAlpha(0)
    pcall(ag.Play, ag)
end

-- ============================================================================
-- 4. Infinite Zero-CPU Breathing Halo (WorldMap Destination Beacon / Rival Pulse)
-- ============================================================================
function Motion.AttachBreathGlow(region, minAlpha, maxAlpha, period, scaleFactor)
    if not region or type(region.CreateAnimationGroup) ~= "function" then return nil end
    if region._ftBreathAG then return region._ftBreathAG end
    local ok, ag = pcall(region.CreateAnimationGroup, region)
    if not ok or type(ag) ~= "table" or type(ag.CreateAnimation) ~= "function" then return nil end
    if type(ag.SetLooping) == "function" then
        pcall(ag.SetLooping, ag, "BOUNCE")
    end
    local a = ag:CreateAnimation("Alpha")
    if type(a) == "table" then
        a:SetFromAlpha(minAlpha or 0.35)
        a:SetToAlpha(maxAlpha or 0.92)
        a:SetDuration(period or 1.15)
        if type(a.SetSmoothing) == "function" then a:SetSmoothing("IN_OUT") end
    end
    if scaleFactor and scaleFactor ~= 1 then
        local sc = ag:CreateAnimation("Scale")
        if type(sc) == "table" then
            if type(sc.SetScaleFrom) == "function" then
                pcall(sc.SetScaleFrom, sc, 1, 1)
                pcall(sc.SetScaleTo, sc, scaleFactor, scaleFactor)
            elseif type(sc.SetScale) == "function" then
                pcall(sc.SetScale, sc, scaleFactor, scaleFactor)
            end
            sc:SetDuration(period or 1.15)
            if type(sc.SetSmoothing) == "function" then sc:SetSmoothing("IN_OUT") end
        end
    end
    region._ftBreathAG = ag
    return ag
end

local breathing = setmetatable({}, { __mode = "k" })

function Motion.SyncBreathing()
    for region, ag in pairs(breathing) do
        if IsReduced() then
            ag:Stop()
        elseif not ag:IsPlaying() then
            ag:Play()
        end
    end
end

function Motion.SetBreathActive(region, active, minAlpha, maxAlpha, period, scaleFactor)
    if not region then return end
    if active then
        breathing[region] = region._ftBreathAG or Motion.AttachBreathGlow(region, minAlpha, maxAlpha, period, scaleFactor)
    else
        breathing[region] = nil
    end
    if not active or IsReduced() then
        if region._ftBreathAG and type(region._ftBreathAG.Stop) == "function" then
            region._ftBreathAG:Stop()
        end
        return
    end
    local ag = breathing[region]
    if ag and type(ag.IsPlaying) == "function" and not ag:IsPlaying() then
        pcall(ag.Play, ag)
    end
end

-- ============================================================================
-- 5. Wax-Seal Stamp Impact (1.30x -> 1.0x Tactile Slam)
-- ============================================================================
function Motion.PlayStampImpact(region)
    if not region or IsReduced() or type(region.CreateAnimationGroup) ~= "function" then return end
    local ag = region._ftStampAG
    if not ag then
        local ok, g = pcall(region.CreateAnimationGroup, region)
        if not ok or type(g) ~= "table" or type(g.CreateAnimation) ~= "function" then return end
        local sc = g:CreateAnimation("Scale")
        if type(sc) == "table" then
            if type(sc.SetScaleFrom) == "function" then
                pcall(sc.SetScaleFrom, sc, 1.30, 1.30)
                pcall(sc.SetScaleTo, sc, 1.0, 1.0)
            elseif type(sc.SetScale) == "function" then
                pcall(sc.SetScale, sc, 0.77, 0.77)
            end
            sc:SetDuration(0.20)
            if type(sc.SetSmoothing) == "function" then sc:SetSmoothing("OUT") end
        end
        local a = g:CreateAnimation("Alpha")
        if type(a) == "table" then
            a:SetFromAlpha(0.45)
            a:SetToAlpha(1.0)
            a:SetDuration(0.18)
            if type(a.SetSmoothing) == "function" then a:SetSmoothing("OUT") end
        end
        region._ftStampAG = g
        ag = g
    end
    ag:Stop()
    pcall(ag.Play, ag)
end
