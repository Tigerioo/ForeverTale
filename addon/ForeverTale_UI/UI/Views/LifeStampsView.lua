-- ForeverTale: View 04 — Wax-Seal Mastery 2.0 (66-Seal Classic, Hardcore Compound, Grand Meta-Tree & Secret Feats)

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local VV = AC.VisualViews
local CONTENT_W = VV.CONTENT_W
local CONTENT_H = VV.CONTENT_H
local FormatShortDate = VV.FormatShortDate

local function GetC()
    return AC.Charts
end

local function GetKindBadge(stamp)
    if stamp.isSecret then
        return "|cFFFF6E6E" .. L["隐藏光辉 · +150分"] .. "|r"
    elseif stamp.isMeta then
        return "|cFFF8D264" .. L["史诗总章 · 2.5x积分"] .. "|r"
    elseif stamp.isCompound then
        return "|cFF56E4DC" .. L["硬核复合 · 1.5x积分"] .. "|r"
    end
    return nil
end

-- ============================================================================
-- Clickable Progression & Live Checklist Detail Dossier Modal (512 x 544)
-- ============================================================================
local function ShowStampProgressionDialog(stamp, charKey, onChanged)
    local C = GetC()
    local Atlas = AC.AtlasData
    local Stamps = AC.Stamps
    if not stamp or not C then return end

    if not AC.stampDetailDialog then
        local d = CreateFrame("Frame", "ForeverTaleStampDetailDialog", UIParent)
        d:SetSize(512, 544)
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

        -- Top Hero Header (448 x 102)
        local hero = CreateFrame("Frame", nil, d)
        hero:SetPoint("TOPLEFT", 16, -14)
        hero:SetSize(448, 102)
        C.ApplyBox(hero, { 0.085, 0.074, 0.060, 0.96 }, C.COLORS.borderGold, 1)
        d.hero = hero

        d.halo = hero:CreateTexture(nil, "BACKGROUND")
        d.halo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
        d.halo:SetSize(92, 92)
        d.halo:SetPoint("LEFT", 6, 0)
        if type(d.halo.SetBlendMode) == "function" then pcall(d.halo.SetBlendMode, d.halo, "ADD") end

        d.ico = hero:CreateTexture(nil, "ARTWORK")
        d.ico:SetSize(44, 44)
        d.ico:SetPoint("CENTER", d.halo, "CENTER", 0, 0)
        d.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        if AC.Surface and AC.Surface.ApplyCircleMask then AC.Surface.ApplyCircleMask(hero, d.ico) end

        d.wax = hero:CreateTexture(nil, "OVERLAY", nil, 2)
        d.wax:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")
        d.wax:SetSize(64, 64)
        d.wax:SetPoint("CENTER", d.halo, "CENTER", 0, 0)

        d.seriesTxt = hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.seriesTxt:SetPoint("TOPLEFT", 100, -10)
        d.seriesTxt:SetWidth(338)
        d.seriesTxt:SetJustifyH("LEFT")
        d.seriesTxt:SetWordWrap(false)
        d.seriesTxt:SetTextColor(0.68, 0.62, 0.52)

        d.titleTxt = hero:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        d.titleTxt:SetPoint("TOPLEFT", 100, -26)
        d.titleTxt:SetWidth(338)
        d.titleTxt:SetJustifyH("LEFT")
        d.titleTxt:SetWordWrap(false)

        d.starsTxt = hero:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        d.starsTxt:SetPoint("TOPLEFT", 100, -48)

        d.quoteTxt = hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.quoteTxt:SetPoint("TOPLEFT", 100, -67)
        d.quoteTxt:SetWidth(338)
        d.quoteTxt:SetJustifyH("LEFT")
        d.quoteTxt:SetWordWrap(false)
        d.quoteTxt:SetTextColor(0.84, 0.78, 0.66)

        d.curStatTxt = hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.curStatTxt:SetPoint("BOTTOMLEFT", 100, 7)
        d.curStatTxt:SetWidth(338)
        d.curStatTxt:SetJustifyH("LEFT")
        d.curStatTxt:SetWordWrap(false)
        d.curStatTxt:SetTextColor(0.54, 0.92, 0.86)

        d.ladHead = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        d.ladHead:SetPoint("TOPLEFT", 18, -124)
        d.ladHead:SetTextColor(0.96, 0.82, 0.46)

        d.ladHint = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.ladHint:SetPoint("TOPRIGHT", -18, -125)
        d.ladHint:SetTextColor(0.62, 0.58, 0.50)

        -- 5 Tier Ladder Rows (dynamically sized: 48px tall for standard, 33px compact for compound/meta)
        d.tierRows = {}
        for i = 1, 5 do
            local r = CreateFrame("Frame", nil, d)
            r:SetSize(480, 48)
            r:SetPoint("TOPLEFT", 16, -146 - (i - 1) * 53)
            C.ApplyBox(r, { 0.070, 0.062, 0.052, 0.94 }, { 0.34, 0.28, 0.20, 0.65 }, 1)

            r.orb = r:CreateTexture(nil, "ARTWORK")
            r.orb:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")
            r.orb:SetSize(26, 26)
            r.orb:SetPoint("LEFT", 10, 0)

            r.roman = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.roman:SetPoint("CENTER", r.orb, "CENTER", 0, 0)

            r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            r.name:SetPoint("TOPLEFT", 44, -6)
            r.name:SetWidth(274)
            r.name:SetJustifyH("LEFT")
            r.name:SetWordWrap(false)

            r.tag = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.tag:SetPoint("BOTTOMLEFT", 44, 6)
            r.tag:SetWidth(286)
            r.tag:SetJustifyH("LEFT")
            r.tag:SetWordWrap(false)
            r.tag:SetTextColor(0.74, 0.68, 0.58)

            r.status = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.status:SetPoint("TOPRIGHT", -10, -7)

            r.barTrack = r:CreateTexture(nil, "ARTWORK")
            r.barTrack:SetSize(124, 5)
            r.barTrack:SetPoint("BOTTOMRIGHT", -10, 9)
            r.barTrack:SetColorTexture(0.18, 0.16, 0.13, 0.95)
            r.barFill = r:CreateTexture(nil, "OVERLAY")
            r.barFill:SetPoint("LEFT", r.barTrack, "LEFT", 0, 0)
            r.barFill:SetHeight(5)

            d.tierRows[i] = r
        end

        -- Live Multi-Requirement Checklist Card (shown below compact ladder for Compound & Meta seals!)
        local chk = CreateFrame("Frame", nil, d)
        chk:SetPoint("TOPLEFT", 16, -332)
        chk:SetSize(480, 148)
        C.ApplyBox(chk, { 0.062, 0.058, 0.050, 0.96 }, { 0.48, 0.40, 0.24, 0.85 }, 1)
        d.checkCard = chk

        chk.head = chk:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        chk.head:SetPoint("TOPLEFT", 12, -8)
        chk.head:SetTextColor(0.56, 0.90, 0.86)

        chk.summary = chk:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        chk.summary:SetPoint("TOPRIGHT", -12, -9)
        chk.summary:SetTextColor(0.96, 0.82, 0.46)

        chk.rows = {}
        for ci = 1, 6 do
            local cr = CreateFrame("Button", nil, chk)
            cr:SetSize(456, 19)
            cr:SetPoint("TOPLEFT", 12, -26 - (ci - 1) * 20)

            cr.bg = cr:CreateTexture(nil, "BACKGROUND")
            cr.bg:SetAllPoints(cr)
            cr.bg:SetColorTexture(0.11, 0.10, 0.08, 0.45)

            cr.bullet = cr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            cr.bullet:SetPoint("LEFT", 4, 0)

            cr.label = cr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            cr.label:SetPoint("LEFT", 20, 0)
            cr.label:SetWidth(240)
            cr.label:SetJustifyH("LEFT")
            cr.label:SetWordWrap(false)

            cr.val = cr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            cr.val:SetPoint("RIGHT", -76, 0)
            cr.val:SetWidth(116)
            cr.val:SetJustifyH("RIGHT")
            cr.val:SetWordWrap(false)

            cr.track = cr:CreateTexture(nil, "ARTWORK")
            cr.track:SetSize(64, 5)
            cr.track:SetPoint("RIGHT", -6, 0)
            cr.track:SetColorTexture(0.18, 0.16, 0.13, 0.95)

            cr.fill = cr:CreateTexture(nil, "OVERLAY")
            cr.fill:SetPoint("LEFT", cr.track, "LEFT", 0, 0)
            cr.fill:SetHeight(5)

            chk.rows[ci] = cr
        end

        -- Secret Feat Showcase / Mystery Riddle Card (shown only for kind == "secret")
        local sec = CreateFrame("Frame", nil, d)
        sec:SetPoint("TOPLEFT", 16, -146)
        sec:SetSize(480, 324)
        C.ApplyBox(sec, { 0.11, 0.048, 0.052, 0.96 }, { 0.78, 0.26, 0.28, 0.90 }, 1)
        d.secretCard = sec

        sec.banner = sec:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        sec.banner:SetPoint("TOP", 0, -18)

        sec.body = sec:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        sec.body:SetPoint("TOPLEFT", 24, -52)
        sec.body:SetWidth(432)
        sec.body:SetJustifyH("CENTER")
        sec.body:SetSpacing(6)

        sec.proofRows = {}
        for pi = 1, 4 do
            local pr = sec:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            pr:SetPoint("TOPLEFT", 36, -126 - (pi - 1) * 26)
            pr:SetWidth(408)
            pr:SetJustifyH("CENTER")
            sec.proofRows[pi] = pr
        end

        sec.foot = sec:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sec.foot:SetPoint("BOTTOMLEFT", 24, 18)
        sec.foot:SetWidth(432)
        sec.foot:SetJustifyH("CENTER")
        sec.foot:SetSpacing(4)
        sec.foot:SetTextColor(0.76, 0.68, 0.60)

        d.srcTxt = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.srcTxt:SetPoint("BOTTOMLEFT", 18, 46)
        d.srcTxt:SetWidth(476)
        d.srcTxt:SetJustifyH("LEFT")
        d.srcTxt:SetWordWrap(false)
        d.srcTxt:SetTextColor(0.56, 0.52, 0.44)

        d.equipBtn = C.CreatePillButton(d, L["★ 佩戴至首页封面"], 144, 28, function()
            if not d._stamp or not d._stamp.unlocked then return end
            local eq = Stamps.ToggleEquip(d._charKey, d._stamp.id)
            if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_stamp") end
            if eq and AC.Motion and AC.Motion.PlayStampImpact and d.wax then
                AC.Motion.PlayStampImpact(d.wax)
            end
            AC.Print(eq and string.format(L["已将「%s」火漆印章佩戴至首页封面！"], d._stamp.name)
                or string.format(L["已从首页封面卸下「%s」印章。"], d._stamp.name))
            if d._onChanged then d._onChanged() end
            local freshEval = Stamps.EvaluateAll(d._charKey)
            local fs = freshEval.byId and freshEval.byId[d._stamp.id]
            if fs then ShowStampProgressionDialog(fs, d._charKey, d._onChanged) end
        end, true)
        d.equipBtn:SetPoint("BOTTOMLEFT", 16, 12)

        d.shareBtn = C.CreatePillButton(d, L["晒此印章到公会"], 118, 28, function()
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
        d.halo:SetVertexColor(hc[1], hc[2], hc[3], stamp.rank >= 5 and 0.64 or 0.52)
        d.halo:Show()
        d.wax:SetVertexColor(wc[1], wc[2], wc[3], 0.98)
        if type(d.ico.SetDesaturated) == "function" then d.ico:SetDesaturated(false) end
        d.ico:SetAlpha(1.0)
    else
        d.halo:Hide()
        d.wax:SetVertexColor(stamp.isSecret and 0.34 or 0.22, stamp.isSecret and 0.12 or 0.19, stamp.isSecret and 0.14 or 0.16, 0.92)
        if type(d.ico.SetDesaturated) == "function" then d.ico:SetDesaturated(true) end
        d.ico:SetAlpha(0.38)
    end

    local kBadge = GetKindBadge(stamp)
    local sLine = string.format("%s · %s · %s", stamp.series or "", stamp.cat or "", stamp.rankLabel or "")
    if kBadge then sLine = sLine .. " · " .. kBadge end
    d.seriesTxt:SetText(sLine)
    d.titleTxt:SetText((stamp.hex or "|cFFF8D264") .. (stamp.name or "") .. "|r")

    if stamp.isSecret then
        d.starsTxt:SetText(string.format("%s  |cFFF8D264(%s)|r",
            stamp.starsText or "",
            stamp.unlocked and ("+" .. tostring(stamp.score or 150) .. " " .. L["积分"]) or L["未启封"]))
    else
        d.starsTxt:SetText(string.format("%s  |cFF9E9484(%d / %d)|r  |cFFF8D264+%d / %d %s|r",
            stamp.starsText or "", stamp.tier or 0, stamp.maxTier or 5, stamp.score or 0, stamp.maxScore or 180, L["积分"]))
    end
    d.quoteTxt:SetText("“" .. (stamp.tagline or "") .. "”")

    if stamp.isSecret then
        if stamp.unlocked then
            d.curStatTxt:SetText(string.format(L["★ 隐藏光辉已启封！额外斩获 +%d 印章积分"], stamp.score or 150))
        else
            d.curStatTxt:SetText(L["达成谜语中的隐藏传奇条件后自动解印"])
        end
    elseif stamp.isCompound or stamp.isMeta then
        if stamp.isMaxed then
            d.curStatTxt:SetText(string.format(L["★★★★★ 传世满阶！已斩获 %d 印章积分"], stamp.score or 0))
        else
            d.curStatTxt:SetText(string.format(L["冲刺「%s」：当前达标 %d / %d 项（%d%%）"],
                stamp.nextName or "", stamp.cur or 0, stamp.target or 1, stamp.pct or 0))
        end
    else
        if stamp.isMaxed then
            d.curStatTxt:SetText(string.format(L["当前实绩：%d %s · ★★★★★ 传世满阶！"], stamp.cur or 0, stamp.unit or ""))
        else
            d.curStatTxt:SetText(string.format(L["当前实绩：%d %s · 距「%s」还差 %d"],
                stamp.cur or 0, stamp.unit or "", stamp.nextName or "", stamp.nextRemaining or 0))
        end
    end

    -- Switch body layout by seal archetype
    if stamp.isSecret then
        d.ladHead:SetText(L["秘藏光辉封印档案"])
        d.ladHint:SetText(L["不计普通分母 · 额外加冕"])
        for i = 1, 5 do d.tierRows[i]:Hide() end
        d.checkCard:Hide()
        d.secretCard:Show()

        if stamp.unlocked then
            C.ApplyBox(d.secretCard, { 0.13, 0.060, 0.052, 0.96 }, { 1.00, 0.78, 0.32, 0.96 }, 1)
            d.secretCard.banner:SetText("|cFFFFD464★ " .. L["秘藏光辉事迹 · 已启封"] .. "（+" .. tostring(stamp.score or 150) .. " " .. L["积分"] .. "）★|r")
            d.secretCard.body:SetText("|cFFFFE8B0“" .. (stamp.tagline or "") .. "”|r")
            local checks = stamp.checks or {}
            for pi = 1, 4 do
                local pr = d.secretCard.proofRows[pi]
                local cItem = checks[pi]
                if cItem then
                    pr:SetText(string.format("|cFF68EB9A★ %s：%d / %d %s|r", cItem.label or "", cItem.cur or 0, cItem.target or 1, cItem.unit or ""))
                    pr:Show()
                else
                    pr:Hide()
                end
            end
            d.secretCard.foot:SetText(L["这枚传奇光辉印章可直接佩戴至首页 3D 封面，也可一键分享至公会频道！"])
        else
            C.ApplyBox(d.secretCard, { 0.10, 0.044, 0.048, 0.96 }, { 0.72, 0.24, 0.26, 0.88 }, 1)
            d.secretCard.banner:SetText("|cFFFF7676— " .. L["隐藏光辉封印 · 谜语线索"] .. " —|r")
            local clueTxt = (AC.Guide and AC.Guide.GetStampGuide and AC.Guide.GetStampGuide(stamp)) or stamp.mysteryHint or stamp.tagline or ""
            d.secretCard.body:SetText("|cFFE6D2B8“" .. clueTxt .. "”|r")
            for pi = 1, 4 do d.secretCard.proofRows[pi]:Hide() end
            d.secretCard.foot:SetText(L["隐藏光辉事迹不计入普通印章收集率分母。\n一旦在冒险中达成隐藏条件，将自动破封并永久奖励 +150 印章积分！"])
        end
        d.srcTxt:SetText(stamp.unlocked and (L["数据来源："] .. (stamp.sourceDesc or "")) or L["数据来源：100% 基于暴雪官方统计与真实手账记录自动触发"])
    else
        d.secretCard:Hide()
        local isComplex = (stamp.isCompound or stamp.isMeta)
        d.ladHead:SetText(stamp.isMeta and L["史诗总章进阶树"] or (stamp.isCompound and L["硬核复合进化阶梯"] or L["全阶火漆进化阶梯"]))
        d.ladHint:SetText(string.format(L["共 %d 阶进化路线"], #(stamp.tiers or {})))

        local rowH = isComplex and 33 or 48
        local rowStep = isComplex and 36 or 53
        local startY = isComplex and -144 or -148

        for i = 1, 5 do
            local r = d.tierRows[i]
            local td = stamp.tiers and stamp.tiers[i]
            if td then
                r:SetSize(480, rowH)
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", 16, startY - (i - 1) * rowStep)
                r.orb:SetSize(isComplex and 22 or 26, isComplex and 22 or 26)
                r.orb:SetVertexColor(td.done and td.wax[1] or 0.24, td.done and td.wax[2] or 0.21, td.done and td.wax[3] or 0.18, td.done and 0.98 or 0.82)
                r.roman:SetText(td.roman)
                r.roman:SetTextColor(td.done and 1.0 or 0.62, td.done and 0.96 or 0.56, td.done and 0.84 or 0.48)

                local ptsTag = string.format("|cFFF8D264+%d%s|r", td.points or 0, L["分"])
                if isComplex then
                    r.name:ClearAllPoints()
                    r.name:SetPoint("LEFT", 40, 0)
                    r.name:SetText(string.format("%s%s|r  %s", td.hex or "|cFFF8D264", td.name, ptsTag))
                    r.tag:Hide()
                else
                    r.name:ClearAllPoints()
                    r.name:SetPoint("TOPLEFT", 44, -6)
                    r.name:SetText(string.format("%s%s|r  |cFF9E9484(%d %s)|r  %s", td.hex or "|cFFF8D264", td.name, td.target, stamp.unit or "", ptsTag))
                    r.tag:SetText(td.tagline)
                    r.tag:Show()
                end

                if td.done then
                    C.ApplyBox(r, { 0.088, 0.082, 0.066, 0.96 }, { td.border[1], td.border[2], td.border[3], 0.85 }, 1)
                    r.status:SetText("|cFF68EB9A★ " .. L["已达成"] .. "|r")
                    r.barTrack:Hide()
                    r.barFill:Hide()
                elseif td.isCurrentNext then
                    C.ApplyBox(r, { 0.095, 0.090, 0.072, 0.96 }, { 0.94, 0.78, 0.34, 0.95 }, 1)
                    local stCur = isComplex and (td.cur or 0) or (stamp.cur or 0)
                    local stPct = isComplex and (td.pct or 0) or (stamp.pct or 0)
                    r.status:SetText(string.format("|cFFF8D264%d / %d (%d%%)|r", stCur, td.target or 1, stPct))
                    r.barTrack:Show()
                    r.barFill:SetColorTexture(td.border[1], td.border[2], td.border[3], 0.95)
                    r.barFill:SetWidth(math.max(2, math.floor(124 * stPct / 100)))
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

        -- Populate live multi-requirement checklist for Compound & Meta seals!
        if isComplex and stamp.checks and #stamp.checks > 0 then
            d.checkCard:Show()
            local focusTitle = stamp.isMaxed and L["满阶全条件检核清单"] or string.format(L["当前冲刺「%s」检核清单"], stamp.nextName or stamp.name or "")
            if stamp.isMeta then
                focusTitle = focusTitle .. L["（点击前置可直达）"]
            end
            d.checkCard.head:SetText(focusTitle)
            d.checkCard.summary:SetText(string.format(L["达标 %d / %d 项"], stamp.cur or 0, stamp.target or #stamp.checks))

            local freshEval = stamp.isMeta and Stamps.EvaluateAll(charKey) or nil
            for ci = 1, 6 do
                local cr = d.checkCard.rows[ci]
                local item = stamp.checks[ci]
                if item then
                    cr.bullet:SetText(item.done and "|cFF68EB9A★|r" or "|cFF7A7060·|r")
                    cr.label:SetText(item.label or "")
                    cr.label:SetTextColor(item.done and 0.88 or 0.78, item.done and 0.96 or 0.74, item.done and 0.86 or 0.64)
                    cr.val:SetText(string.format("%d / %d %s", item.cur or 0, item.target or 1, item.unit or ""))
                    if item.done then
                        cr.val:SetTextColor(0.42, 0.92, 0.60)
                        cr.fill:SetColorTexture(0.36, 0.86, 0.56, 0.95)
                        cr.fill:SetWidth(64)
                    else
                        cr.val:SetTextColor(0.96, 0.82, 0.46)
                        cr.fill:SetColorTexture(0.32, 0.84, 0.80, 0.92)
                        cr.fill:SetWidth(math.max(2, math.floor(64 * (item.pct or 0) / 100)))
                    end
                    if item.prereqId and freshEval and freshEval.byId and freshEval.byId[item.prereqId] then
                        local targetSeal = freshEval.byId[item.prereqId]
                        cr:EnableMouse(true)
                        cr:SetScript("OnClick", function()
                            ShowStampProgressionDialog(targetSeal, charKey, onChanged)
                        end)
                        cr:SetScript("OnEnter", function(self) self.bg:SetColorTexture(0.20, 0.17, 0.12, 0.85) end)
                        cr:SetScript("OnLeave", function(self) self.bg:SetColorTexture(0.11, 0.10, 0.08, 0.45) end)
                    else
                        cr:EnableMouse(false)
                        cr:SetScript("OnClick", nil)
                        cr.bg:SetColorTexture(0.11, 0.10, 0.08, 0.45)
                    end
                    cr:Show()
                else
                    cr:Hide()
                end
            end
        else
            d.checkCard:Hide()
        end

        local tip = (AC.Guide and AC.Guide.GetStampGuide) and AC.Guide.GetStampGuide(stamp) or nil
        if tip and tip ~= "" then
            d.srcTxt:SetText("|cFF56E4DC" .. L["攻略："] .. "|r" .. tip)
            d.srcTxt:SetTextColor(0.84, 0.80, 0.72)
        else
            d.srcTxt:SetText(L["数据来源："] .. (stamp.sourceDesc or ""))
            d.srcTxt:SetTextColor(0.56, 0.52, 0.44)
        end
    end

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
-- VIEW 04: 艾泽浮生录「火漆印章 2.0 典藏簿 & 酒馆战友 / 猩红通缉令」(Spacious 854 x 600)
-- ============================================================================
function VV.BuildLifeStampsView(parent, ctx, legacyFallbackBuilder)
    local C = GetC()
    local Atlas = AC.AtlasData
    local Stamps = AC.Stamps
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local subMode = "stamps" -- "stamps" | "classic"
    local stampFilter = "all" -- "all" | "fun" | "journey" | "glory" | "wealth_social" | "sprint" | "challenge" | "meta" | "secret"
    local stampPage = 1
    local selectedStampId = nil
    local visitChar
    v:SetScript("OnHide", function(self)
        visitChar = nil
        if AC.db and AC.db.pendingStampId then self._ftStampEpoch = nil end
    end)

    local function FormatTileCap(s)
        local unit = s.unit or ""
        if #unit <= 6 and unit ~= "" then
            return string.format("%d / %d %s", s.cur or 0, s.target or 1, unit)
        end
        return string.format("%d / %d", s.cur or 0, s.target or 1)
    end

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

    -- Left (518 x 600): 3x3 Spacious Wax-Seal 2.0 Album
    local album = C.CreateCard(stampsHost, 518, 600, C.COLORS.borderGold)
    album:SetPoint("TOPLEFT", 0, 0)

    v.albumTitle = album:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.albumTitle:SetPoint("TOPLEFT", 14, -10)
    v.albumTitle:SetTextColor(0.96, 0.82, 0.46)

    v.collectorBadge = album:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.collectorBadge:SetPoint("TOPRIGHT", -14, -11)
    v.collectorBadge:SetTextColor(0.56, 0.88, 0.84)

    -- Row 1: 6 Classic Theme & Sprint Filter Pills
    local sfBtns = {}
    local sfAll = C.CreatePillButton(album, L["全部"],     50, 20, function() stampFilter = "all";           stampPage = 1; v:Refresh() end)
    local sfFun = C.CreatePillButton(album, L["生活趣味"], 66, 20, function() stampFilter = "fun";           stampPage = 1; v:Refresh() end)
    local sfJrn = C.CreatePillButton(album, L["山河行旅"], 66, 20, function() stampFilter = "journey";       stampPage = 1; v:Refresh() end)
    local sfGlo = C.CreatePillButton(album, L["沙场荣耀"], 66, 20, function() stampFilter = "glory";         stampPage = 1; v:Refresh() end)
    local sfWlt = C.CreatePillButton(album, L["财富江湖"], 66, 20, function() stampFilter = "wealth_social"; stampPage = 1; v:Refresh() end)
    local sfSpr = C.CreatePillButton(album, L["可冲刺"],   56, 20, function() stampFilter = "sprint";        stampPage = 1; v:Refresh() end)
    sfBtns.all, sfBtns.fun, sfBtns.journey, sfBtns.glory, sfBtns.wealth_social, sfBtns.sprint = sfAll, sfFun, sfJrn, sfGlo, sfWlt, sfSpr
    VV.LayoutPillRow({ sfAll, sfFun, sfJrn, sfGlo, sfWlt, sfSpr }, 14, -30, 5)

    -- Row 2: 3 High-Prestige 2.0 Showcase Pills aligned cleanly with the 3x3 columns (158px each!)
    local sfChg = C.CreatePillButton(album, L["★ 硬核试炼"], 158, 21, function() stampFilter = "challenge"; stampPage = 1; v:Refresh() end)
    local sfMet = C.CreatePillButton(album, L["★ 史诗总章"], 158, 21, function() stampFilter = "meta";      stampPage = 1; v:Refresh() end)
    local sfSec = C.CreatePillButton(album, L["★ 隐藏光辉"], 158, 21, function() stampFilter = "secret";    stampPage = 1; v:Refresh() end)
    sfChg:SetPoint("TOPLEFT", 14, -54)
    sfMet:SetPoint("TOPLEFT", 180, -54)
    sfSec:SetPoint("TOPLEFT", 346, -54)
    sfBtns.challenge, sfBtns.meta, sfBtns.secret = sfChg, sfMet, sfSec

    v.sealTiles = {}
    for idx = 1, 9 do
        local col = (idx - 1) % 3
        local row = math.floor((idx - 1) / 3)
        local tl = CreateFrame("Button", nil, album)
        tl:SetSize(158, 150)
        tl:SetPoint("TOPLEFT", 14 + col * 166, -81 - row * 156)
        tl:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        C.ApplyBox(tl, { 0.095, 0.080, 0.064, 0.95 }, { 0.44, 0.35, 0.22, 0.78 }, 1)

        tl.rankTag = tl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tl.rankTag:SetPoint("TOPLEFT", 7, -5)
        tl.rankTag:SetTextColor(0.68, 0.62, 0.52)

        tl.latest = tl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tl.latest:SetPoint("TOPLEFT", 7, -23)
        tl.latest:SetTextColor(1, 0.74, 0.25)
        tl.latest:SetText(L["最新"])

        tl.worn = tl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tl.worn:SetPoint("TOPRIGHT", -7, -5)
        tl.worn:SetTextColor(0.98, 0.84, 0.46)
        tl.worn:Hide()

        tl.halo = tl:CreateTexture(nil, "BACKGROUND")
        tl.halo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
        tl.halo:SetSize(72, 72)
        tl.halo:SetPoint("TOP", 0, -10)
        if type(tl.halo.SetBlendMode) == "function" then pcall(tl.halo.SetBlendMode, tl.halo, "ADD") end

        tl.ico = tl:CreateTexture(nil, "ARTWORK")
        tl.ico:SetSize(34, 34)
        tl.ico:SetPoint("CENTER", tl.halo, "CENTER", 0, 0)
        tl.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        if AC.Surface and AC.Surface.ApplyCircleMask then AC.Surface.ApplyCircleMask(tl, tl.ico) end

        tl.wax = tl:CreateTexture(nil, "OVERLAY", nil, 2)
        tl.wax:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")
        tl.wax:SetSize(50, 50)
        tl.wax:SetPoint("CENTER", tl.halo, "CENTER", 0, 0)

        tl.stars = tl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tl.stars:SetPoint("TOP", tl.wax, "BOTTOM", 0, -3)

        tl.name = tl:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        tl.name:SetPoint("TOP", tl.stars, "BOTTOM", 0, -2)
        tl.name:SetWidth(146)
        tl.name:SetJustifyH("CENTER")
        tl.name:SetWordWrap(false)

        tl.cap = tl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tl.cap:SetPoint("BOTTOM", 0, 15)
        tl.cap:SetWidth(146)
        tl.cap:SetJustifyH("CENTER")
        tl.cap:SetWordWrap(false)

        tl.barTrack = tl:CreateTexture(nil, "ARTWORK")
        tl.barTrack:SetSize(124, 5)
        tl.barTrack:SetPoint("BOTTOM", 0, 6)
        tl.barTrack:SetColorTexture(0.18, 0.16, 0.13, 0.95)
        tl.barFill = tl:CreateTexture(nil, "OVERLAY")
        tl.barFill:SetPoint("LEFT", tl.barTrack, "LEFT", 0, 0)
        tl.barFill:SetHeight(5)
        tl.barFill:SetColorTexture(0.32, 0.88, 0.84, 0.95)

        v.sealTiles[idx] = tl
    end

    local albFoot = album:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    albFoot:SetPoint("BOTTOMLEFT", 14, 12)
    albFoot:SetText(L["左键查看 · 右键佩戴"])
    albFoot:SetTextColor(0.56, 0.84, 0.80)

    local sfRecent = C.CreatePillButton(album, L["最近获得"], 112, 22, function()
        stampFilter, stampPage, selectedStampId = "recent", 1, nil
        v:Refresh()
    end)
    sfRecent:SetPoint("BOTTOMRIGHT", -126, 10)
    sfBtns.recent = sfRecent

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

    -- Right Full-Height Column (324 x 600): Inline Selected Seal Progression Dossier
    -- (Eliminates redundant tavern/wanted tutorial filler; companions & rivals live in Dungeons / PvP!)
    local dos = C.CreateCard(stampsHost, 324, 600, C.COLORS.borderGold)
    dos:SetPoint("TOPLEFT", 530, 0)
    C.ApplyBox(dos, { 0.082, 0.072, 0.062, 0.97 }, C.COLORS.borderGold, 1)
    v.dossier = dos

    -- Hero Header (300 x 88)
    local dHero = CreateFrame("Frame", nil, dos)
    dHero:SetPoint("TOPLEFT", 12, -12)
    dHero:SetSize(300, 88)
    C.ApplyBox(dHero, { 0.062, 0.054, 0.046, 0.96 }, { 0.48, 0.38, 0.22, 0.82 }, 1)
    dos.hero = dHero

    dos.halo = dHero:CreateTexture(nil, "BACKGROUND")
    dos.halo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
    dos.halo:SetSize(68, 68)
    dos.halo:SetPoint("LEFT", 4, 0)
    if type(dos.halo.SetBlendMode) == "function" then pcall(dos.halo.SetBlendMode, dos.halo, "ADD") end

    dos.ico = dHero:CreateTexture(nil, "ARTWORK")
    dos.ico:SetSize(34, 34)
    dos.ico:SetPoint("CENTER", dos.halo, "CENTER", 0, 0)
    dos.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if AC.Surface and AC.Surface.ApplyCircleMask then AC.Surface.ApplyCircleMask(dHero, dos.ico) end

    dos.wax = dHero:CreateTexture(nil, "OVERLAY", nil, 2)
    dos.wax:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")
    dos.wax:SetSize(50, 50)
    dos.wax:SetPoint("CENTER", dos.halo, "CENTER", 0, 0)

    dos.seriesTxt = dHero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dos.seriesTxt:SetPoint("TOPLEFT", 64, -9)
    dos.seriesTxt:SetWidth(226)
    dos.seriesTxt:SetJustifyH("LEFT")
    dos.seriesTxt:SetWordWrap(false)
    dos.seriesTxt:SetTextColor(0.66, 0.60, 0.50)

    dos.titleTxt = dHero:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    dos.titleTxt:SetPoint("TOPLEFT", 64, -25)
    dos.titleTxt:SetWidth(226)
    dos.titleTxt:SetJustifyH("LEFT")
    dos.titleTxt:SetWordWrap(false)

    dos.starsTxt = dHero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dos.starsTxt:SetPoint("TOPLEFT", 64, -48)
    dos.starsTxt:SetWidth(226)
    dos.starsTxt:SetJustifyH("LEFT")
    dos.starsTxt:SetWordWrap(false)

    dos.curStatTxt = dHero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dos.curStatTxt:SetPoint("BOTTOMLEFT", 64, 8)
    dos.curStatTxt:SetWidth(226)
    dos.curStatTxt:SetJustifyH("LEFT")
    dos.curStatTxt:SetWordWrap(false)
    dos.curStatTxt:SetTextColor(0.54, 0.92, 0.86)

    dos.quoteTxt = dos:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dos.quoteTxt:SetPoint("TOPLEFT", 14, -108)
    dos.quoteTxt:SetWidth(296)
    dos.quoteTxt:SetJustifyH("LEFT")
    dos.quoteTxt:SetWordWrap(false)
    dos.quoteTxt:SetTextColor(0.78, 0.72, 0.60)

    dos.ladHead = dos:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    dos.ladHead:SetPoint("TOPLEFT", 14, -130)
    dos.ladHead:SetTextColor(0.96, 0.82, 0.46)

    dos.ladHint = dos:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dos.ladHint:SetPoint("TOPRIGHT", -14, -131)
    dos.ladHint:SetTextColor(0.60, 0.54, 0.46)

    -- 5-Tier Evolution Ladder Rows
    dos.tierRows = {}
    for ti = 1, 5 do
        local r = CreateFrame("Frame", nil, dos)
        r:SetSize(300, 48)
        r:SetPoint("TOPLEFT", 12, -152 - (ti - 1) * 54)
        C.ApplyBox(r, { 0.068, 0.060, 0.052, 0.94 }, { 0.32, 0.26, 0.19, 0.66 }, 1)

        r.orb = r:CreateTexture(nil, "ARTWORK")
        r.orb:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")
        r.orb:SetSize(24, 24)
        r.orb:SetPoint("LEFT", 8, 0)

        r.roman = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.roman:SetPoint("CENTER", r.orb, "CENTER", 0, 0)

        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.name:SetPoint("TOPLEFT", 38, -7)
        r.name:SetWidth(168)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)

        r.tag = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.tag:SetPoint("BOTTOMLEFT", 38, 7)
        r.tag:SetWidth(174)
        r.tag:SetJustifyH("LEFT")
        r.tag:SetWordWrap(false)
        r.tag:SetTextColor(0.66, 0.61, 0.52)

        r.status = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.status:SetPoint("TOPRIGHT", -8, -7)
        r.status:SetJustifyH("RIGHT")

        r.barTrack = r:CreateTexture(nil, "ARTWORK")
        r.barTrack:SetSize(78, 4)
        r.barTrack:SetPoint("BOTTOMRIGHT", -8, 10)
        r.barTrack:SetColorTexture(0.18, 0.16, 0.13, 0.95)
        r.barFill = r:CreateTexture(nil, "OVERLAY")
        r.barFill:SetPoint("LEFT", r.barTrack, "LEFT", 0, 0)
        r.barFill:SetHeight(4)

        dos.tierRows[ti] = r
    end

    -- Compound & Meta Live Requirements Checklist Card
    local dChk = CreateFrame("Frame", nil, dos)
    dChk:SetPoint("TOPLEFT", 12, -326)
    dChk:SetSize(300, 148)
    C.ApplyBox(dChk, { 0.058, 0.054, 0.048, 0.96 }, { 0.44, 0.36, 0.22, 0.82 }, 1)
    dChk:Hide()
    dos.checkCard = dChk

    dChk.head = dChk:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dChk.head:SetPoint("TOPLEFT", 10, -8)
    dChk.head:SetWidth(212)
    dChk.head:SetJustifyH("LEFT")
    dChk.head:SetWordWrap(false)
    dChk.head:SetTextColor(0.56, 0.90, 0.86)

    dChk.summary = dChk:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dChk.summary:SetPoint("TOPRIGHT", -10, -8)
    dChk.summary:SetTextColor(0.96, 0.82, 0.46)

    dChk.rows = {}
    for ci = 1, 6 do
        local cr = CreateFrame("Button", nil, dChk)
        cr:SetSize(280, 19)
        cr:SetPoint("TOPLEFT", 10, -25 - (ci - 1) * 20)

        cr.bg = cr:CreateTexture(nil, "BACKGROUND")
        cr.bg:SetAllPoints(cr)
        cr.bg:SetColorTexture(0.11, 0.10, 0.08, 0.42)

        cr.bullet = cr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cr.bullet:SetPoint("LEFT", 4, 0)

        cr.label = cr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cr.label:SetPoint("LEFT", 18, 0)
        cr.label:SetWidth(164)
        cr.label:SetJustifyH("LEFT")
        cr.label:SetWordWrap(false)

        cr.val = cr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cr.val:SetPoint("RIGHT", -6, 0)
        cr.val:SetWidth(90)
        cr.val:SetJustifyH("RIGHT")
        cr.val:SetWordWrap(false)

        dChk.rows[ci] = cr
    end

    -- Secret Feat Mystery / Proof Card
    local dSec = CreateFrame("Frame", nil, dos)
    dSec:SetPoint("TOPLEFT", 12, -152)
    dSec:SetSize(300, 322)
    C.ApplyBox(dSec, { 0.105, 0.048, 0.050, 0.96 }, { 0.74, 0.26, 0.26, 0.88 }, 1)
    dSec:Hide()
    dos.secretCard = dSec

    dSec.banner = dSec:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    dSec.banner:SetPoint("TOP", 0, -16)

    dSec.body = dSec:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dSec.body:SetPoint("TOPLEFT", 16, -48)
    dSec.body:SetWidth(268)
    dSec.body:SetJustifyH("CENTER")
    dSec.body:SetSpacing(5)

    dSec.proofRows = {}
    for pi = 1, 4 do
        local pr = dSec:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pr:SetPoint("TOPLEFT", 16, -124 - (pi - 1) * 26)
        pr:SetWidth(268)
        pr:SetJustifyH("CENTER")
        dSec.proofRows[pi] = pr
    end

    dSec.foot = dSec:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dSec.foot:SetPoint("BOTTOMLEFT", 16, 16)
    dSec.foot:SetWidth(268)
    dSec.foot:SetJustifyH("CENTER")
    dSec.foot:SetSpacing(4)
    dSec.foot:SetTextColor(0.76, 0.68, 0.60)

    -- Strategy / Source Tip Box
    local tipBox = CreateFrame("Frame", nil, dos)
    tipBox:SetPoint("BOTTOMLEFT", 12, 50)
    tipBox:SetSize(300, 66)
    C.ApplyBox(tipBox, { 0.055, 0.092, 0.090, 0.92 }, { 0.26, 0.60, 0.56, 0.70 }, 1)
    dos.tipTxt = tipBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dos.tipTxt:SetPoint("TOPLEFT", 10, -8)
    dos.tipTxt:SetWidth(280)
    dos.tipTxt:SetJustifyH("LEFT")
    dos.tipTxt:SetSpacing(3)
    dos.tipTxt:SetTextColor(0.82, 0.84, 0.76)

    -- Bottom Action Buttons
    dos.equipBtn = C.CreatePillButton(dos, L["★ 佩戴至首页"], 178, 28, function()
        if not dos._stamp or not dos._stamp.unlocked then return end
        local eq = Stamps.ToggleEquip(dos._charKey, dos._stamp.id)
        if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_stamp") end
        AC.Print(eq and string.format(L["已将「%s」火漆印章佩戴至首页封面！"], dos._stamp.name)
            or string.format(L["已从首页封面卸下「%s」印章。"], dos._stamp.name))
        v:Refresh()
    end, true)
    dos.equipBtn:SetPoint("BOTTOMLEFT", 12, 12)

    dos.shareBtn = C.CreatePillButton(dos, L["晒到公会"], 114, 28, function()
        if dos._stamp and dos._stamp.unlocked and Stamps.ShareStampToChat then
            Stamps.ShareStampToChat(dos._stamp)
        end
    end)
    dos.shareBtn:SetPoint("BOTTOMRIGHT", -12, 12)

    dos.lockedFoot = dos:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dos.lockedFoot:SetPoint("BOTTOM", 0, 20)
    dos.lockedFoot:SetWidth(296)
    dos.lockedFoot:SetJustifyH("CENTER")
    dos.lockedFoot:SetText(L["解锁首阶后可佩戴至首页或分享"])
    dos.lockedFoot:SetTextColor(0.56, 0.52, 0.44)
    dos.lockedFoot:Hide()

    local function RenderDossier(stamp, charKey, evalObj)
        dos._stamp = stamp
        dos._charKey = charKey
        if not stamp then return end

        local wc = stamp.waxRGB or { 0.88, 0.67, 0.24 }
        local hc = stamp.haloRGB or wc
        local bc = stamp.borderRGB or C.COLORS.borderGold
        dos.hero:SetBackdropBorderColor(bc[1], bc[2], bc[3], 0.88)
        dos.ico:SetTexture(stamp.icon)
        if stamp.unlocked then
            dos.halo:SetVertexColor(hc[1], hc[2], hc[3], stamp.rank >= 4 and 0.60 or 0.46)
            dos.halo:Show()
            dos.wax:SetVertexColor(wc[1], wc[2], wc[3], 0.98)
            if type(dos.ico.SetDesaturated) == "function" then dos.ico:SetDesaturated(false) end
            dos.ico:SetAlpha(1.0)
        else
            dos.halo:Hide()
            dos.wax:SetVertexColor(stamp.isSecret and 0.34 or 0.22, stamp.isSecret and 0.12 or 0.19, stamp.isSecret and 0.14 or 0.16, 0.92)
            if type(dos.ico.SetDesaturated) == "function" then dos.ico:SetDesaturated(true) end
            dos.ico:SetAlpha(0.40)
        end

        dos.seriesTxt:SetText(string.format("%s · %s", stamp.series or "", stamp.rankLabel or ""))
        dos.titleTxt:SetText((stamp.hex or "|cFFF8D264") .. (stamp.name or "") .. "|r")
        if stamp.isSecret then
            dos.starsTxt:SetText(string.format("%s  |cFFF8D264(%s)|r",
                stamp.starsText or "",
                stamp.unlocked and ("+" .. tostring(stamp.score or 150) .. L["分"]) or L["未启封"]))
        else
            dos.starsTxt:SetText(string.format("%s  |cFFF8D264+%d / %d%s|r",
                stamp.starsText or "", stamp.score or 0, stamp.maxScore or 180, L["分"]))
        end

        if stamp.isSecret then
            dos.curStatTxt:SetText(stamp.unlocked and L["秘藏光辉已启封"] or L["达成隐藏条件自动解印"])
        elseif stamp.isCompound or stamp.isMeta then
            dos.curStatTxt:SetText(stamp.isMaxed and L["传世满阶"]
                or string.format(L["达标 %d / %d 项 (%d%%)"], stamp.cur or 0, stamp.target or 1, stamp.pct or 0))
        else
            dos.curStatTxt:SetText(stamp.isMaxed
                and string.format("%d %s · %s", stamp.cur or 0, stamp.unit or "", L["传世满阶"])
                or string.format("%d / %d %s", stamp.cur or 0, stamp.target or 1, stamp.unit or ""))
        end
        dos.quoteTxt:SetText("“" .. (stamp.tagline or "") .. "”")

        if stamp.isSecret then
            dos.ladHead:SetText(L["秘藏光辉档案"])
            dos.ladHint:SetText(L["额外加冕"])
            for ti = 1, 5 do dos.tierRows[ti]:Hide() end
            dos.checkCard:Hide()
            dos.secretCard:Show()
            if stamp.unlocked then
                C.ApplyBox(dos.secretCard, { 0.13, 0.060, 0.052, 0.96 }, { 1.00, 0.78, 0.32, 0.96 }, 1)
                dos.secretCard.banner:SetText("|cFFFFD464★ " .. L["秘藏光辉 · 已启封"] .. "|r")
                dos.secretCard.body:SetText("|cFFFFE8B0“" .. (stamp.tagline or "") .. "”|r")
                local checks = stamp.checks or {}
                for pi = 1, 4 do
                    local pr = dos.secretCard.proofRows[pi]
                    local cItem = checks[pi]
                    if cItem then
                        pr:SetText(string.format("|cFF68EB9A✓ %s：%d / %d %s|r", cItem.label or "", cItem.cur or 0, cItem.target or 1, cItem.unit or ""))
                        pr:Show()
                    else
                        pr:Hide()
                    end
                end
                dos.secretCard.foot:SetText(L["已永久收入典藏，可佩戴至首页或分享。"])
            else
                C.ApplyBox(dos.secretCard, { 0.10, 0.044, 0.048, 0.96 }, { 0.72, 0.24, 0.26, 0.88 }, 1)
                dos.secretCard.banner:SetText("|cFFFF7676— " .. L["谜语线索"] .. " —|r")
                local clueTxt = (AC.Guide and AC.Guide.GetStampGuide and AC.Guide.GetStampGuide(stamp)) or stamp.mysteryHint or stamp.tagline or ""
                dos.secretCard.body:SetText("|cFFE6D2B8“" .. clueTxt .. "”|r")
                for pi = 1, 4 do dos.secretCard.proofRows[pi]:Hide() end
                dos.secretCard.foot:SetText(L["不计普通分母，达成自动启封 +150 分。"])
            end
        else
            dos.secretCard:Hide()
            local isComplex = (stamp.isCompound or stamp.isMeta)
            dos.ladHead:SetText(stamp.isMeta and L["史诗总章进阶"] or (stamp.isCompound and L["硬核复合阶梯"] or L["五阶进化阶梯"]))
            dos.ladHint:SetText(string.format(L["%d / %d 阶"], stamp.tier or 0, #(stamp.tiers or {})))

            local rowH = isComplex and 30 or 54
            local rowStep = isComplex and 33 or 60
            for ti = 1, 5 do
                local r = dos.tierRows[ti]
                local td = stamp.tiers and stamp.tiers[ti]
                if td then
                    r:SetSize(300, rowH)
                    r:ClearAllPoints()
                    r:SetPoint("TOPLEFT", 12, -152 - (ti - 1) * rowStep)
                    r.orb:SetSize(isComplex and 20 or 24, isComplex and 20 or 24)
                    r.orb:SetVertexColor(td.done and td.wax[1] or 0.24, td.done and td.wax[2] or 0.21, td.done and td.wax[3] or 0.18, td.done and 0.98 or 0.82)
                    r.roman:SetText(td.roman)
                    r.roman:SetTextColor(td.done and 1.0 or 0.62, td.done and 0.96 or 0.56, td.done and 0.84 or 0.48)

                    if isComplex then
                        r.name:ClearAllPoints()
                        r.name:SetPoint("LEFT", 34, 0)
                        r.name:SetWidth(174)
                        r.name:SetText(string.format("%s%s|r  |cFFF8D264+%d%s|r", td.hex or "|cFFF8D264", td.name, td.points or 0, L["分"]))
                        r.tag:Hide()
                    else
                        r.name:ClearAllPoints()
                        r.name:SetPoint("TOPLEFT", 38, -8)
                        r.name:SetWidth(168)
                        r.name:SetText(string.format("%s%s|r |cFF9E9484(%d)|r", td.hex or "|cFFF8D264", td.name, td.target or 0))
                        r.tag:SetText(td.tagline or "")
                        r.tag:Show()
                    end

                    if td.done then
                        C.ApplyBox(r, { 0.090, 0.082, 0.066, 0.96 }, { td.border[1], td.border[2], td.border[3], 0.82 }, 1)
                        r.status:SetText("|cFF68EB9A✓ " .. L["已达成"] .. "|r")
                        r.barTrack:Hide()
                        r.barFill:Hide()
                    elseif td.isCurrentNext then
                        C.ApplyBox(r, { 0.105, 0.095, 0.074, 0.98 }, { 0.94, 0.78, 0.34, 0.95 }, 1)
                        local stCur = isComplex and (td.cur or 0) or (stamp.cur or 0)
                        local stPct = isComplex and (td.pct or 0) or (stamp.pct or 0)
                        r.status:SetText(string.format("|cFFF8D264%d%%|r", stPct))
                        if isComplex then
                            r.barTrack:Hide()
                            r.barFill:Hide()
                        else
                            r.barTrack:Show()
                            r.barFill:SetColorTexture(td.border[1], td.border[2], td.border[3], 0.95)
                            r.barFill:SetWidth(math.max(2, math.floor(78 * stPct / 100)))
                            r.barFill:Show()
                        end
                    else
                        C.ApplyBox(r, { 0.056, 0.050, 0.044, 0.86 }, { 0.24, 0.21, 0.17, 0.55 }, 1)
                        r.status:SetText(string.format("|cFF787062+%d%s|r", td.points or 0, L["分"]))
                        r.barTrack:Hide()
                        r.barFill:Hide()
                    end
                    r:Show()
                else
                    r:Hide()
                end
            end

            if isComplex and stamp.checks and #stamp.checks > 0 then
                dos.checkCard:Show()
                dos.checkCard.head:SetText(stamp.isMeta and L["前置印章（点击跳转）"] or L["当前阶检核条件"])
                dos.checkCard.summary:SetText(string.format("%d / %d", stamp.cur or 0, stamp.target or #stamp.checks))
                for ci = 1, 6 do
                    local cr = dos.checkCard.rows[ci]
                    local item = stamp.checks[ci]
                    if item then
                        cr.bullet:SetText(item.done and "|cFF68EB9A✓|r" or "|cFF7A7060○|r")
                        cr.label:SetText(item.label or "")
                        cr.label:SetTextColor(item.done and 0.88 or 0.78, item.done and 0.96 or 0.74, item.done and 0.86 or 0.64)
                        cr.val:SetText(string.format("%d / %d", item.cur or 0, item.target or 1))
                        cr.val:SetTextColor(item.done and 0.42 or 0.96, item.done and 0.92 or 0.82, item.done and 0.60 or 0.46)
                        if item.prereqId and evalObj and evalObj.byId and evalObj.byId[item.prereqId] then
                            local targetId = item.prereqId
                            cr:EnableMouse(true)
                            cr:SetScript("OnClick", function()
                                selectedStampId = targetId
                                v:Refresh()
                            end)
                            cr:SetScript("OnEnter", function(s) s.bg:SetColorTexture(0.20, 0.17, 0.12, 0.85) end)
                            cr:SetScript("OnLeave", function(s) s.bg:SetColorTexture(0.11, 0.10, 0.08, 0.42) end)
                        else
                            cr:EnableMouse(false)
                            cr:SetScript("OnClick", nil)
                            cr.bg:SetColorTexture(0.11, 0.10, 0.08, 0.42)
                        end
                        cr:Show()
                    else
                        cr:Hide()
                    end
                end
            else
                dos.checkCard:Hide()
            end
        end

        local tip = (AC.Guide and AC.Guide.GetStampGuide) and AC.Guide.GetStampGuide(stamp) or nil
        if tip and tip ~= "" then
            dos.tipTxt:SetText("|cFF56E4DC" .. L["攻略："] .. "|r" .. tip)
        elseif stamp.sourceDesc and stamp.sourceDesc ~= "" then
            dos.tipTxt:SetText("|cFF9A8E78" .. L["来源："] .. "|r" .. stamp.sourceDesc)
        else
            dos.tipTxt:SetText("")
        end

        if stamp.unlocked then
            dos.equipBtn.label:SetText(stamp.equipped and L["卸下印章"] or L["★ 佩戴至首页"])
            dos.equipBtn:Show()
            dos.shareBtn:Show()
            dos.lockedFoot:Hide()
        else
            dos.equipBtn:Hide()
            dos.shareBtn:Hide()
            dos.lockedFoot:Show()
        end
    end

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

        local charKey = ctx.getCharKey()
        local eval = Stamps and Stamps.EvaluateAll and Stamps.EvaluateAll(charKey)
            or { stamps = {}, unlocked = 0, total = 58, secretUnlocked = 0, secretTotal = 8, earnedStars = 0, totalStars = 277, score = 0 }

        local db = AC.Analytics.GetCharacterDB(charKey)
        local recent = {}
        if db and type(db.recentStampIds) == "table" then
            for _, id in ipairs(db.recentStampIds) do
                local s = eval.byId and eval.byId[id]
                if s and s.unlocked then recent[#recent + 1] = s end
            end
        end
        -- A new award never moves the selection mid-visit. A banner click has
        -- priority over the latest gain, including when another banner is queued.
        local focus = self.focusStampId
        self.focusStampId = nil
        if charKey == AC.charKey and db and db.pendingStampId then
            if not focus and visitChar ~= charKey then focus = db.pendingStampId end
            if focus == db.pendingStampId then db.pendingStampId = nil end
        end
        visitChar = charKey
        if focus and eval.byId and eval.byId[focus] and eval.byId[focus].unlocked then
            stampFilter, selectedStampId = "all", focus
        elseif stampFilter == "recent" and #recent == 0 then
            stampFilter, stampPage, selectedStampId = "all", 1, nil
        end
        sfRecent:SetShown(#recent > 0)
        for fk, fb in pairs(sfBtns) do fb:SetActive(stampFilter == fk) end

        -- Count live unlocks for the 3 prestige pills so players immediately see progress
        local chgDone, chgTot, metDone, metTot = 0, 0, 0, 0
        for _, s in ipairs(eval.stamps or {}) do
            if s.theme == "challenge" then
                chgTot = chgTot + 1
                if s.unlocked then chgDone = chgDone + 1 end
            elseif s.theme == "meta" then
                metTot = metTot + 1
                if s.unlocked then metDone = metDone + 1 end
            end
        end
        sfChg.label:SetText(string.format(L["★ 硬核试炼 (%d/%d)"], chgDone, chgTot))
        sfMet.label:SetText(string.format(L["★ 史诗总章 (%d/%d)"], metDone, metTot))
        sfSec.label:SetText(string.format(L["★ 隐藏光辉 (%d/%d)"], eval.secretUnlocked or 0, eval.secretTotal or 8))

        local filteredStamps = {}
        for _, s in ipairs(eval.stamps or {}) do
            if (stampFilter == "all" and (not s.isSecret or s.unlocked))
                or (stampFilter == "fun" and s.theme == "fun")
                or (stampFilter == "journey" and s.theme == "journey")
                or (stampFilter == "glory" and s.theme == "glory")
                or (stampFilter == "wealth_social" and (s.theme == "wealth" or s.theme == "social"))
                or (stampFilter == "challenge" and s.theme == "challenge")
                or (stampFilter == "meta" and s.theme == "meta")
                or (stampFilter == "secret" and s.theme == "secret")
                or (stampFilter == "sprint" and (not s.isMaxed) and (not s.isSecret)) then
                table.insert(filteredStamps, s)
                if s.id == focus then stampPage = math.ceil(#filteredStamps / 9) end
            end
        end
        if stampFilter == "recent" then
            filteredStamps = recent
        elseif stampFilter == "sprint" then
            table.sort(filteredStamps, function(a, b)
                if (a.pct or 0) ~= (b.pct or 0) then return (a.pct or 0) > (b.pct or 0) end
                if (a.tier or 0) ~= (b.tier or 0) then return (a.tier or 0) > (b.tier or 0) end
                return a.id < b.id
            end)
        end
        local maxPages = math.max(1, math.ceil(#filteredStamps / 9))
        if stampPage > maxPages then stampPage = maxPages end

        local selStamp = (selectedStampId and eval.byId and eval.byId[selectedStampId]) or nil
        if not selStamp then
            selStamp = filteredStamps[(stampPage - 1) * 9 + 1] or filteredStamps[1] or (eval.stamps and eval.stamps[1])
            selectedStampId = selStamp and selStamp.id or nil
        end

        local cr = eval.collectorRank or { title = L["初入艾泽集邮客"], hex = "|cFFD49664" }
        local secSuffix = ((eval.secretUnlocked or 0) > 0)
            and string.format(" |cFFFF6E6E+%d%s|r", eval.secretUnlocked, L["光辉"])
            or ""
        self.albumTitle:SetText(string.format(L["火漆印章簿 · %d / %d 枚"], eval.unlocked or 0, eval.total or 58) .. secSuffix)
        self.collectorBadge:SetText(string.format("%s★ %d/%d · %d%s · %s|r",
            cr.hex or "|cFFF8D264", eval.earnedStars or 0, eval.totalStars or 277, eval.score or 0, L["分"], cr.title or ""))
        self.stampPageLbl:SetText(string.format("%d / %d", stampPage, maxPages))

        local startIdx = (stampPage - 1) * 9
        for i = 1, 9 do
            local tl = self.sealTiles[i]
            local s = filteredStamps[startIdx + i]
            if s then
                local isSelected = (selStamp and s.id == selStamp.id)
                tl.ico:SetTexture(s.icon)
                tl.latest:SetShown(s == recent[1])
                tl.stars:SetText(s.starsText or "")
                tl.name:SetText(s.name)
                if s.unlocked then
                    local wc = s.waxRGB or { 0.88, 0.67, 0.24 }
                    local hc = s.haloRGB or wc
                    local bc = s.borderRGB or { 0.58, 0.46, 0.26 }
                    tl.halo:SetVertexColor(hc[1], hc[2], hc[3], s.rank >= 4 and 0.60 or 0.44)
                    tl.halo:Show()
                    tl.wax:SetVertexColor(wc[1], wc[2], wc[3], 0.98)
                    if type(tl.ico.SetDesaturated) == "function" then tl.ico:SetDesaturated(false) end
                    tl.ico:SetAlpha(1.0)
                    tl.rankTag:SetText((s.hex or "|cFFF8D264") .. (s.rankLabel or "") .. "|r")
                    tl.name:SetTextColor(0.98, 0.90, 0.68)
                    if s.equipped then
                        tl.worn:SetText("|cFFF8D264★ " .. L["佩戴"] .. "|r")
                        tl.worn:Show()
                    elseif s.isSecret then
                        tl.worn:SetText("|cFFFF6E6E+" .. tostring(s.score or 150) .. L["分"] .. "|r")
                        tl.worn:Show()
                    elseif s.isMaxed then
                        tl.worn:SetText("|cFFFFA242" .. L["满阶"] .. "|r")
                        tl.worn:Show()
                    else
                        tl.worn:SetText("|cFFD8C288+" .. tostring(s.score or 0) .. L["分"] .. "|r")
                        tl.worn:Show()
                    end

                    if s.isSecret then
                        tl.cap:SetText("|cFFFF8E78" .. L["秘藏光辉 · 传奇启封"] .. "|r")
                        tl.barTrack:Show()
                        tl.barFill:SetColorTexture(0.96, 0.34, 0.32, 0.96)
                        tl.barFill:SetWidth(124)
                        tl.barFill:Show()
                    elseif s.isMaxed then
                        local maxTxt = (s.isCompound or s.isMeta)
                            and string.format("|cFFFFB866+%d%s · %s|r", s.score or 0, L["分"], L["传世圆满"])
                            or string.format("|cFFFFB866%d · %s|r", s.cur or 0, L["传世圆满"])
                        tl.cap:SetText(maxTxt)
                        tl.barTrack:Show()
                        tl.barFill:SetColorTexture(1.0, 0.68, 0.24, 0.96)
                        tl.barFill:SetWidth(124)
                        tl.barFill:Show()
                    else
                        if s.isCompound or s.isMeta then
                            tl.cap:SetText(string.format(L["达标 %d/%d 项 · %d%%"], s.cur or 0, s.target or 1, s.pct or 0))
                        else
                            tl.cap:SetText(FormatTileCap(s))
                        end
                        tl.cap:SetTextColor(0.80, 0.74, 0.62)
                        tl.barTrack:Show()
                        tl.barFill:SetColorTexture(bc[1], bc[2], bc[3], 0.95)
                        tl.barFill:SetWidth(math.max(3, math.floor(124 * (s.pct or 0) / 100)))
                        tl.barFill:Show()
                    end
                    tl:SetBackdropColor(isSelected and 0.145 or 0.095, isSelected and 0.120 or 0.080, isSelected and 0.082 or 0.064, 0.96)
                    tl:SetBackdropBorderColor(
                        (isSelected or s.equipped) and 0.98 or bc[1],
                        (isSelected or s.equipped) and 0.84 or bc[2],
                        (isSelected or s.equipped) and 0.36 or bc[3],
                        (isSelected or s.equipped) and 1.0 or 0.84
                    )
                else
                    tl.halo:Hide()
                    if s.isSecret then
                        tl.wax:SetVertexColor(0.32, 0.12, 0.14, 0.90)
                        if type(tl.ico.SetDesaturated) == "function" then tl.ico:SetDesaturated(true) end
                        tl.ico:SetAlpha(0.35)
                        tl.rankTag:SetText("|cFFA85454" .. L["隐藏光辉"] .. "|r")
                        tl.name:SetTextColor(0.76, 0.48, 0.48)
                        tl.cap:SetText(L["神秘封印 · 点击看线索"])
                        tl.cap:SetTextColor(0.68, 0.46, 0.46)
                        tl.barTrack:Hide()
                        tl.barFill:Hide()
                        tl.worn:Hide()
                        tl:SetBackdropColor(isSelected and 0.14 or 0.095, isSelected and 0.075 or 0.080, isSelected and 0.072 or 0.064, 0.95)
                        tl:SetBackdropBorderColor(isSelected and 0.96 or 0.46, isSelected and 0.76 or 0.18, isSelected and 0.36 or 0.20, isSelected and 1.0 or 0.70)
                    else
                        tl.wax:SetVertexColor(0.22, 0.19, 0.16, 0.88)
                        if type(tl.ico.SetDesaturated) == "function" then tl.ico:SetDesaturated(true) end
                        tl.ico:SetAlpha(0.35)
                        if s.isMeta then
                            tl.rankTag:SetText("|cFFB89848" .. L["史诗总章"] .. "|r")
                        elseif s.isCompound then
                            tl.rankTag:SetText("|cFF4A9E98" .. L["硬核复合"] .. "|r")
                        else
                            tl.rankTag:SetText("|cFF706658" .. (s.series or "") .. "|r")
                        end
                        tl.name:SetTextColor(0.56, 0.50, 0.42)
                        if s.isCompound or s.isMeta then
                            tl.cap:SetText(string.format(L["达标 %d/%d 项 · %d%%"], s.cur or 0, s.target or 1, s.pct or 0))
                        else
                            tl.cap:SetText(FormatTileCap(s))
                        end
                        tl.cap:SetTextColor(0.52, 0.47, 0.40)
                        tl.barTrack:Show()
                        tl.barFill:SetColorTexture(0.32, 0.84, 0.80, 0.88)
                        tl.barFill:SetWidth(math.max(2, math.floor(124 * (s.pct or 0) / 100)))
                        tl.barFill:Show()
                        tl.worn:Hide()
                        tl:SetBackdropColor(isSelected and 0.135 or 0.095, isSelected and 0.115 or 0.080, isSelected and 0.082 or 0.064, 0.95)
                        tl:SetBackdropBorderColor(
                            isSelected and 0.98 or (s.isMeta and 0.48 or 0.28),
                            isSelected and 0.82 or (s.isMeta and 0.38 or 0.24),
                            isSelected and 0.36 or (s.isMeta and 0.18 or 0.19),
                            isSelected and 1.0 or 0.65
                        )
                    end
                end

                local sRef = s
                tl:SetScript("OnClick", function(_, mouseBtn)
                    if mouseBtn == "RightButton" then
                        if not sRef.unlocked then
                            if sRef.isSecret then
                                AC.Print(L["该隐藏光辉事迹尚未启封，左键点击可查看谜语线索。"])
                            else
                                AC.Print(string.format(L["「%s」尚未启封（当前进度 %d%%）。"], sRef.name, sRef.pct or 0))
                            end
                            return
                        end
                        local eq = Stamps.ToggleEquip(charKey, sRef.id)
                        if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_stamp") end
                        AC.Print(eq and string.format(L["已将「%s」火漆印章佩戴至首页封面！"], sRef.name)
                            or string.format(L["已从首页封面卸下「%s」印章。"], sRef.name))
                        selectedStampId = sRef.id
                        v:Refresh()
                        return
                    end
                    selectedStampId = sRef.id
                    v:Refresh()
                end)
                tl:SetScript("OnEnter", function(self)
                    if GameTooltip then
                        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                        GameTooltip:SetText(string.format("%s · %s (%s)", sRef.name, sRef.rankLabel or "", sRef.series or ""), 0.98, 0.84, 0.46)
                        GameTooltip:AddLine(sRef.starsText .. "  " .. sRef.tagline, 0.88, 0.82, 0.72, true)
                        if sRef.isSecret then
                            if sRef.unlocked then
                                GameTooltip:AddLine(string.format(L["秘藏光辉已启封！额外 +%d 印章积分"], sRef.score or 150), 1.0, 0.54, 0.48)
                            else
                                GameTooltip:AddLine(L["隐藏封印：不计入普通收集率分母，达成奖励 +150 积分"], 0.86, 0.56, 0.56, true)
                            end
                        elseif sRef.isCompound or sRef.isMeta then
                            if sRef.isMaxed then
                                GameTooltip:AddLine(string.format(L["已臻传世满阶！已斩获 +%d 印章积分"], sRef.score or 0), 1.0, 0.72, 0.30)
                            else
                                GameTooltip:AddLine(string.format(L["下一阶「%s」：当前达标 %d / %d 项条件（%d%%）"],
                                    sRef.nextName or "", sRef.cur or 0, sRef.target or 1, sRef.pct or 0), 0.50, 0.92, 0.86)
                            end
                        else
                            if sRef.isMaxed then
                                GameTooltip:AddLine(string.format(L["实绩：%d %s · 已臻满阶传世！（+%d 积分）"], sRef.cur, sRef.unit, sRef.score or 0), 1.0, 0.72, 0.30)
                            else
                                GameTooltip:AddLine(string.format(L["当前 %d / %d %s · 下一阶「%s」（还差 %d）"],
                                    sRef.cur, sRef.target, sRef.unit, sRef.nextName or "", sRef.nextRemaining or 0), 0.50, 0.92, 0.86)
                            end
                        end
                        GameTooltip:AddLine(L["左键查看 · 右键佩戴"], 0.96, 0.84, 0.50)
                        GameTooltip:Show()
                    end
                end)
                tl:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
                tl:Show()
            else
                tl:Hide()
            end
        end

        RenderDossier(selStamp, charKey, eval)
    end

    return v
end
