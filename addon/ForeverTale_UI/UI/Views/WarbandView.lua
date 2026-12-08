-- ForeverTale: View 07 — Campfire Warband Roster & Classic 19-Slot C-Key Alt Paperdoll (群英族谱)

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

-- VIEW 07: 群英族谱「营火点将台 & 经典 C 键纸娃娃小号巡检」(Spacious 854 x 600)
-- ============================================================================
function VV.BuildCampfireWarbandView(parent, ctx)
    local C = GetC()
    local Atlas = AC.AtlasData
    local Snap = AC.LevelSnapshots
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local inspectedCharKey = nil
    local rosterOffset = 0
    local sortMode = "default" -- "default" | "rested" | "level" | "gold"

    -- Compact Warband Totals + Sort & Pager Strip at top (y = 0, h = 24)
    local sortBar = CreateFrame("Frame", nil, v)
    sortBar:SetPoint("TOPLEFT", 0, 0)
    sortBar:SetSize(CONTENT_W, 24)

    local summaryHit = CreateFrame("Frame", nil, sortBar)
    summaryHit:SetHeight(22)
    summaryHit:EnableMouse(true)
    local sortTitle = summaryHit:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sortTitle:SetPoint("LEFT", summaryHit, "LEFT", 2, 0)
    sortTitle:SetPoint("RIGHT", summaryHit, "RIGHT", -2, 0)
    sortTitle:SetJustifyH("LEFT")
    sortTitle:SetWordWrap(false)
    sortTitle:SetText(L["战团点将台 · 自动实时推算离线双倍经验"])
    sortTitle:SetTextColor(0.84, 0.76, 0.60)
    v.warbandSummary = sortTitle
    v.summaryHit = summaryHit
    summaryHit:SetScript("OnEnter", function(s)
        if GameTooltip and AC.Analytics and AC.Analytics.AppendWarbandGoldTooltip then
            GameTooltip:SetOwner(s, "ANCHOR_BOTTOMLEFT")
            GameTooltip:ClearLines()
            AC.Analytics.AppendWarbandGoldTooltip(GameTooltip, nil, {
                maxRows = 15,
                showPct = true,
            })
            GameTooltip:Show()
        end
    end)
    summaryHit:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    v.sortBtns = {}
    local sbDef  = C.CreatePillButton(sortBar, L["默认排序"], 68, 22, function() sortMode = "default"; rosterOffset = 0; v:Refresh() end)
    local sbRes  = C.CreatePillButton(sortBar, L["双倍最多"], 68, 22, function() sortMode = "rested";  rosterOffset = 0; v:Refresh() end)
    local sbLv   = C.CreatePillButton(sortBar, L["等级最高"], 68, 22, function() sortMode = "level";   rosterOffset = 0; v:Refresh() end)
    local sbGold = C.CreatePillButton(sortBar, L["金币最多"], 68, 22, function() sortMode = "gold";    rosterOffset = 0; v:Refresh() end)
    v.sortBtns.default, v.sortBtns.rested, v.sortBtns.level, v.sortBtns.gold = sbDef, sbRes, sbLv, sbGold
    sbGold:SetPoint("RIGHT", 0, 0)
    sbLv:SetPoint("RIGHT", sbGold, "LEFT", -5, 0)
    sbRes:SetPoint("RIGHT", sbLv, "LEFT", -5, 0)
    sbDef:SetPoint("RIGHT", sbRes, "LEFT", -5, 0)

    v.btnNextPage = C.CreatePillButton(sortBar, ">", 22, 22, function()
        rosterOffset = rosterOffset + 1
        v:Refresh()
    end)
    v.btnPrevPage = C.CreatePillButton(sortBar, "<", 22, 22, function()
        rosterOffset = math.max(0, rosterOffset - 1)
        v:Refresh()
    end)
    v.btnNextPage:SetPoint("RIGHT", sbDef, "LEFT", -8, 0)
    v.btnPrevPage:SetPoint("RIGHT", v.btnNextPage, "LEFT", -4, 0)
    v.btnPrevPage:Hide()
    v.btnNextPage:Hide()
    v.sbDef = sbDef
    summaryHit:SetPoint("LEFT", sortBar, "LEFT", 0, 0)
    summaryHit:SetPoint("RIGHT", sbDef, "LEFT", -8, 0)

    -- Top Campfire Alt Roster Strip (3 spacious 276 x 76 cards, with live Rested XP bar!)
    v.rosterBtns = {}
    for i = 1, 3 do
        local rb = CreateFrame("Button", nil, v)
        rb:SetSize(276, 76)
        rb:SetPoint("TOPLEFT", (i - 1) * 289, -28)
        C.ApplyBox(rb, { 0.095, 0.082, 0.068, 0.95 }, { 0.36, 0.30, 0.21, 0.78 }, 1)

        rb.name = rb:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        rb.name:SetPoint("TOPLEFT", 12, -8)
        rb.lv = rb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rb.lv:SetPoint("TOPRIGHT", -12, -9)
        rb.lv:SetTextColor(0.76, 0.70, 0.58)
        rb.rested = rb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rb.rested:SetPoint("TOPLEFT", 12, -29)
        rb.rested:SetWidth(252)
        rb.rested:SetJustifyH("LEFT")
        rb.rested:SetWordWrap(false)
        rb.rested:SetTextColor(0.46, 0.78, 1.0)
        rb.meta = rb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rb.meta:SetPoint("BOTTOMLEFT", 12, 9)
        rb.meta:SetWidth(174)
        rb.meta:SetJustifyH("LEFT")
        rb.meta:SetWordWrap(false)
        rb.meta:SetTextColor(0.66, 0.60, 0.50)
        rb.cds = rb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rb.cds:SetPoint("BOTTOMRIGHT", -12, 9)
        rb.cds:SetTextColor(0.52, 0.90, 0.66)

        v.rosterBtns[i] = rb
    end

    -- Main Left (524 x 488): Classic C-Key 19-Slot Paperdoll (Live 3D for online char!)
    local pdCard = C.CreateCard(v, 524, 488, C.COLORS.borderGold)
    pdCard:SetPoint("TOPLEFT", 0, -112)

    v.pdTitle = pdCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.pdTitle:SetPoint("TOPLEFT", 12, -11)
    v.pdTitle:SetText(L["全身 19 槽装备巡检"])
    v.pdTitle:SetTextColor(0.95, 0.80, 0.46)

    v.pdIlvl = pdCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.pdIlvl:SetPoint("TOPRIGHT", -12, -12)
    v.pdIlvl:SetTextColor(0.56, 0.90, 0.86)

    v.altSlots = {}
    for i, def in ipairs(Snap.LEFT_SLOTS) do
        local sb = VV.CreatePaperdollSlot(pdCard, 40)
        sb:SetPoint("TOPLEFT", 12, -36 - (i - 1) * 48)
        v.altSlots[def.id] = sb
    end
    for i, def in ipairs(Snap.RIGHT_SLOTS) do
        local sb = VV.CreatePaperdollSlot(pdCard, 40)
        sb:SetPoint("TOPRIGHT", -12, -36 - (i - 1) * 48)
        v.altSlots[def.id] = sb
    end
    for i, def in ipairs(Snap.WEAPON_SLOTS) do
        local sb = VV.CreatePaperdollSlot(pdCard, 42)
        sb:SetPoint("BOTTOMLEFT", 184 + (i - 1) * 56, 12)
        v.altSlots[def.id] = sb
    end

    local ctr = CreateFrame("Frame", nil, pdCard)
    ctr._keepDarkStage = true
    ctr:SetPoint("TOPLEFT", 62, -36)
    ctr:SetSize(400, 384)
    C.ApplyBox(ctr, { 0.052, 0.048, 0.044, 0.96 }, { 0.36, 0.29, 0.20, 0.65 }, 1, { keepDark = true })

    v.ctrHalo = ctr:CreateTexture(nil, "BACKGROUND")
    v.ctrHalo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
    v.ctrHalo:SetSize(270, 270)
    v.ctrHalo:SetPoint("CENTER", 0, 4)
    if type(v.ctrHalo.SetBlendMode) == "function" then pcall(v.ctrHalo.SetBlendMode, v.ctrHalo, "ADD") end

    -- Live 3D Model when inspecting online character!
    v.altLiveModel = VV.CreateRotatableModel(ctr, 376, 286, "PlayerModel")
    v.altLiveModel:SetPoint("CENTER", 0, -4)
    v.altLiveModel:Hide()

    v.ctrClassIco = ctr:CreateTexture(nil, "ARTWORK")
    v.ctrClassIco:SetSize(68, 68)
    v.ctrClassIco:SetPoint("CENTER", 0, 14)
    v.ctrClassIco:SetTexture("Interface\\Icons\\INV_Banner_03")
    v.ctrClassIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if AC.Surface and AC.Surface.ApplyCircleMask then AC.Surface.ApplyCircleMask(ctr, v.ctrClassIco) end

    v.ctrWax = ctr:CreateTexture(nil, "OVERLAY", nil, 2)
    v.ctrWax:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")
    v.ctrWax:SetSize(102, 102)
    v.ctrWax:SetPoint("CENTER", 0, 14)

    v.ctrName = ctr:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.ctrName:SetPoint("TOP", 0, -12)

    v.ctrSub = ctr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.ctrSub:SetPoint("TOP", v.ctrName, "BOTTOM", 0, -4)
    v.ctrSub:SetTextColor(0.70, 0.64, 0.54)

    v.ctrSummary = ctr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.ctrSummary:SetPoint("BOTTOM", 0, 14)
    v.ctrSummary:SetWidth(368)
    v.ctrSummary:SetJustifyH("CENTER")
    v.ctrSummary:SetSpacing(3)
    v.ctrSummary:SetTextColor(0.86, 0.80, 0.66)

    -- Main Right (318 x 488): Weekly Raid CD Seals + Dual Professions + Global Switch
    local cdCard = C.CreateCard(v, 318, 252, C.COLORS.borderSubtle)
    cdCard:SetPoint("TOPLEFT", 536, -112)

    local cdHead = cdCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    cdHead:SetPoint("TOPLEFT", 12, -11)
    cdHead:SetText(L["本周团本 CD 印章"])
    cdHead:SetTextColor(0.95, 0.80, 0.46)

    v.cdScroll = C.CreateScrollArea(cdCard, 294, 206)
    v.cdScroll:SetPoint("TOPLEFT", 12, -36)
    v.cdPool = {}

    local profCard = C.CreateCard(v, 318, 224, C.COLORS.borderSubtle)
    profCard:SetPoint("TOPLEFT", 536, -376)

    local prHead = profCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    prHead:SetPoint("TOPLEFT", 12, -11)
    prHead:SetText(L["双专业大师进度"])
    prHead:SetTextColor(0.95, 0.80, 0.46)

    v.profRows = {}
    for i = 1, 2 do
        local nm = profCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        nm:SetPoint("TOPLEFT", 12, -40 - (i - 1) * 56)
        nm:SetTextColor(0.88, 0.82, 0.68)
        local rk = profCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        rk:SetPoint("TOPRIGHT", -12, -40 - (i - 1) * 56)
        rk:SetTextColor(0.96, 0.82, 0.46)
        local trk = profCard:CreateTexture(nil, "ARTWORK")
        trk:SetPoint("TOPLEFT", 12, -62 - (i - 1) * 56)
        trk:SetSize(294, 8)
        trk:SetColorTexture(0.16, 0.14, 0.11, 0.95)
        local fl = profCard:CreateTexture(nil, "OVERLAY")
        fl:SetPoint("LEFT", trk, "LEFT", 0, 0)
        fl:SetHeight(8)
        fl:SetColorTexture(i == 1 and 0.94 or 0.30, i == 1 and 0.76 or 0.86, i == 1 and 0.30 or 0.82, 0.96)
        v.profRows[i] = { nm = nm, rk = rk, fl = fl }
    end

    v.switchBtn = C.CreatePillButton(profCard, L["切换主面板全局视角到此角色 >"], 294, 30, function()
        if inspectedCharKey and ctx.setCharKey then
            ctx.setCharKey(inspectedCharKey)
            AC.RefreshUI()
        end
    end, true)
    v.switchBtn:SetPoint("BOTTOMLEFT", 12, 14)
    v.switchBtn:SetWidth(294)

    v:SetScript("OnHide", function(self)
        if self.altLiveModel then self.altLiveModel:Hide() end
    end)

    function v:Refresh()
        for k, b in pairs(self.sortBtns or {}) do b:SetActive(sortMode == k) end
        local chars = AC.Analytics.ListCharacters()
        local wbSummary = AC.Analytics.GetWarbandGoldSummary and AC.Analytics.GetWarbandGoldSummary() or nil
        if self.warbandSummary and wbSummary then
            self.warbandSummary:SetText(string.format(
                L["战网总资产 |cFFF8D670%s|r · %s · %d 角色"],
                AC.FormatCompactMoney(wbSummary.totalCopper or 0),
                AC.FormatPlayTime(wbSummary.totalPlayedSec or 0),
                wbSummary.charCount or #chars
            ))
        end
        if sortMode == "rested" then
            table.sort(chars, function(a, b)
                local ar, br = a.restedPct or 0, b.restedPct or 0
                if ar ~= br then return ar > br end
                if a.level ~= b.level then return (a.level or 1) > (b.level or 1) end
                return (a.name or "") < (b.name or "")
            end)
        elseif sortMode == "level" then
            table.sort(chars, function(a, b)
                if (a.level or 1) ~= (b.level or 1) then return (a.level or 1) > (b.level or 1) end
                return (a.totalPlayedSec or 0) > (b.totalPlayedSec or 0)
            end)
        elseif sortMode == "gold" then
            table.sort(chars, function(a, b)
                if (a.moneyCopper or 0) ~= (b.moneyCopper or 0) then return (a.moneyCopper or 0) > (b.moneyCopper or 0) end
                if (a.level or 1) ~= (b.level or 1) then return (a.level or 1) > (b.level or 1) end
                return (a.name or "") < (b.name or "")
            end)
        end
        local maxOffset = math.max(0, #chars - 3)
        if rosterOffset > maxOffset then rosterOffset = maxOffset end
        if rosterOffset < 0 then rosterOffset = 0 end
        local showPager = (#chars > 3)
        if self.btnPrevPage and self.btnNextPage then
            self.btnPrevPage:SetShown(showPager)
            self.btnNextPage:SetShown(showPager)
            if showPager then
                self.btnPrevPage:SetAlpha(rosterOffset > 0 and 1.0 or 0.42)
                self.btnNextPage:SetAlpha(rosterOffset < maxOffset and 1.0 or 0.42)
            end
        end
        if self.summaryHit and self.sbDef then
            self.summaryHit:ClearAllPoints()
            self.summaryHit:SetPoint("LEFT", sortBar, "LEFT", 0, 0)
            self.summaryHit:SetPoint("RIGHT", showPager and self.btnPrevPage or self.sbDef, "LEFT", -8, 0)
        end
        if not inspectedCharKey then
            inspectedCharKey = ctx.getCharKey() or (chars[1] and chars[1].guid)
        end
        local found = false
        for _, ch in ipairs(chars) do if ch.guid == inspectedCharKey then found = true; break end end
        if not found and chars[1] then inspectedCharKey = chars[1].guid end

        local function FormatRestedBadge(rested)
            if not rested then return "" end
            if rested.isMaxLevel then
                return L["|cFFF0C96D已满级 · 专攻团本与传承|r"]
            elseif rested.isCapped then
                return L["|cFF4ADE80★ 双倍经验已满 (150%) · 推荐上线！|r"]
            elseif (rested.pct or 0) > 0 then
                local locTag = rested.isResting and L["旅店休整中"] or L["野外缓积"]
                return string.format(L["|cFF60A5FA双倍 +%d%%|r · %s"], rested.pct, locTag)
            else
                return rested.isResting and L["|cFF94A3B8旅店休整中（双倍蓄能）|r"] or L["|cFF7C7466暂无双倍经验|r"]
            end
        end

        for i = 1, 3 do
            local rb = self.rosterBtns[i]
            local ch = chars[rosterOffset + i]
            if ch then
                local cr, cg, cb = AC.GetClassColorRGB(ch.classToken)
                local isSel = (ch.guid == inspectedCharKey)
                rb.name:SetText(ch.name .. (isSel and " ★" or ""))
                rb.name:SetTextColor(cr, cg, cb)
                rb.lv:SetText(string.format("Lv.%d %s", ch.level or 1, ch.isLive and L["·在线"] or ""))
                rb.rested:SetText(FormatRestedBadge(ch.rested))
                rb.meta:SetText(string.format("%s · %s", AC.FormatPlayTime(ch.totalPlayedSec or 0), AC.FormatCompactMoney(ch.moneyCopper or 0)))

                local db = select(1, AC.Analytics.GetCharacterDB(ch.guid))
                local locks = (db and db.charSheet and db.charSheet.lockouts) or {}
                local activeLocks = 0
                for _, lk in ipairs(locks) do
                    if (lk.expiresAt or 0) > AC.Now() or lk.locked then activeLocks = activeLocks + 1 end
                end
                rb.cds:SetText(activeLocks > 0 and string.format(L["|cFFFF8C84%d 团本锁定|r"], activeLocks) or L["|cFF78EEAA团本全空闲|r"])
                rb:SetBackdropBorderColor(isSel and 0.96 or 0.36, isSel and 0.80 or 0.30, isSel and 0.36 or 0.21, isSel and 1.0 or 0.78)
                local targetGuid = ch.guid
                rb:SetScript("OnClick", function()
                    inspectedCharKey = targetGuid
                    v:Refresh()
                end)
                rb:Show()
            else
                rb:Hide()
            end
        end

        if not inspectedCharKey then return end
        local db, isLive = AC.Analytics.GetCharacterDB(inspectedCharKey)
        local meta = (db and db.meta) or {}
        local sheet = (db and db.charSheet) or {}
        if isLive and AC.DeepData and AC.DeepData.CaptureCharSheet then
            sheet = AC.DeepData.CaptureCharSheet() or sheet
        end
        local snap = (AC.LevelSnapshots and select(1, AC.LevelSnapshots.GetSnapshot(inspectedCharKey, nil))) or nil

        local cr, cg, cb = AC.GetClassColorRGB(meta.classToken)
        self.ctrHalo:SetVertexColor(cr, cg, cb, 0.26)
        self.ctrName:SetText(string.format("%s · %s%s", meta.name or "", meta.race or "", meta.className or ""))
        self.ctrName:SetTextColor(cr, cg, cb)
        self.ctrSub:SetText(string.format("Lv.%d · %s · %s",
            (db and db.summary and db.summary.currentLevel) or 1,
            meta.realm or L["无限服"],
            isLive and L["当前在线"] or L["离线缓存"]))

        if isLive and type(self.altLiveModel.SetUnit) == "function" then
            self.ctrWax:Hide()
            self.ctrClassIco:Hide()
            if not self.altLiveModel:IsShown() then self.altLiveModel:Show() end
            if not self.altLiveModel._unitBound then
                pcall(self.altLiveModel.SetUnit, self.altLiveModel, "player")
                self.altLiveModel._unitBound = true
                self.altLiveModel:ResetCamera(0.22, 1.0)
            end
        else
            self.altLiveModel._unitBound = false
            self.altLiveModel:Hide()
            self.ctrWax:SetVertexColor(cr * 0.85, cg * 0.85, cb * 0.85, 0.92)
            self.ctrWax:Show()
            self.ctrClassIco:Show()
        end

        -- Read real equipment from BOTH sheet.equipment (17 slots) and latest LevelSnapshot (19 slots incl. shirt/tabard!)
        local ilvlSum, ilvlCnt, epicCnt, rareCnt = 0, 0, 0, 0
        local slotSource = (snap and snap.slots) or {}
        local sheetBySlot = {}
        for _, it in ipairs(sheet.equipment or sheet.items or {}) do
            if it.slotId then sheetBySlot[it.slotId] = it end
        end

        for _, def in ipairs(Snap.ALL_SLOTS) do
            local btn = self.altSlots[def.id]
            local raw = sheetBySlot[def.id] or slotSource[def.id]
            if raw then
                local itemObj = {
                    slotId = def.id,
                    link = raw.link,
                    name = raw.name,
                    quality = raw.quality or 1,
                    ilvl = raw.itemLevel or raw.ilvl or 0,
                    icon = raw.icon,
                }
                if (itemObj.quality or 0) >= 4 then epicCnt = epicCnt + 1
                elseif (itemObj.quality or 0) == 3 then rareCnt = rareCnt + 1 end
                if def.id ~= 4 and def.id ~= 19 and (itemObj.ilvl or 0) > 0 then
                    ilvlSum = ilvlSum + itemObj.ilvl
                    ilvlCnt = ilvlCnt + 1
                end
                btn:SetSlotItem(def.id, L[def.short or def.name], itemObj, false, nil, false)
            else
                btn:SetSlotItem(def.id, L[def.short or def.name], nil, false, nil, false)
            end
        end

        local avgIlvl = (ilvlCnt > 0) and (ilvlSum / ilvlCnt) or (sheet.avgItemLevel or sheet.avgIlvl or 0)
        self.pdIlvl:SetText(string.format(L["装等 %.1f"], avgIlvl))
        local selRested = AC.Analytics.ProjectRestedXP and AC.Analytics.ProjectRestedXP(db, isLive, AC.Now()) or nil
        local restedLine = ""
        if selRested and not selRested.isMaxLevel and (selRested.pct or 0) > 0 then
            restedLine = selRested.isCapped
                and L[" · |cFF4ADE80双倍 150%(满)|r"]
                or string.format(L[" · |cFF60A5FA双倍 +%d%%|r"], selRested.pct)
        end
        self.ctrSummary:SetText(string.format(L["紫装 |cFFA335EE%d|r 件 · 蓝装 |cFF4DA6FF%d|r 件 · 均装等 |cFFFAE09A%.1f|r\n资产 %s%s"],
            epicCnt, rareCnt, avgIlvl, AC.FormatMoney((db and db.summary and db.summary.lastMoney) or 0), restedLine))

        ClearPool(self.cdPool)
        local locks = (sheet and sheet.lockouts) or {}
        local cy = 0
        if #locks == 0 then
            local empty = self.cdPool[1]
            if not empty then
                empty = CreateFrame("Frame", nil, self.cdScroll.content)
                empty:SetSize(278, 68)
                empty.t = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                empty.t:SetPoint("TOPLEFT", 10, -12)
                empty.t:SetWidth(258)
                empty.t:SetJustifyH("LEFT")
                empty.t:SetSpacing(4)
                self.cdPool[1] = empty
            end
            C.ApplyBox(empty, { 0.065, 0.125, 0.085, 0.90 }, { 0.30, 0.72, 0.46, 0.72 }, 1)
            empty:ClearAllPoints()
            empty:SetPoint("TOPLEFT", 0, 0)
            empty.t:SetText(L["|cFF82F5AA本周所有团本 CD 全空闲|r\n熔火之心 / 黑翼之巢 / 奥妮克希亚均可直接进本！"])
            empty:Show()
            cy = 74
        else
            for idx, lk in ipairs(locks) do
                local row = self.cdPool[idx]
                if not row then
                    row = CreateFrame("Frame", nil, self.cdScroll.content)
                    row:SetSize(278, 46)
                    row.nm = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.nm:SetPoint("TOPLEFT", 10, -7)
                    row.nm:SetWidth(196)
                    row.nm:SetJustifyH("LEFT")
                    row.nm:SetWordWrap(false)
                    row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.sub:SetPoint("BOTTOMLEFT", 10, 7)
                    row.sub:SetTextColor(0.62, 0.56, 0.48)
                    row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.tag:SetPoint("RIGHT", -10, 0)
                    self.cdPool[idx] = row
                end
                local active = (lk.expiresAt or 0) > AC.Now() or lk.locked
                C.ApplyBox(row, active and { 0.14, 0.06, 0.055, 0.94 } or { 0.065, 0.12, 0.085, 0.90 },
                    active and { 0.80, 0.32, 0.28, 0.78 } or { 0.30, 0.72, 0.46, 0.72 }, 1)
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -cy)
                row.nm:SetText(lk.name or L["团队副本"])
                row.nm:SetTextColor(0.95, 0.88, 0.72)
                row.sub:SetText(string.format(L["进度 %d/%d"], lk.encounterProgress or lk.defeated or 0, lk.numEncounters or 0))
                row.tag:SetText(active and L["|cFFFF8F88已锁定|r"] or L["|cFF82F5AA可打|r"])
                row:Show()
                cy = cy + 50
            end
        end
        self.cdScroll:SetContentHeight(math.max(10, cy))

        local profs = (db and db.serverProfile and db.serverProfile.professions) or {}
        for i = 1, 2 do
            local pr = profs[i]
            local ui = self.profRows[i]
            if pr then
                local rk = pr.rank or 0
                local mx = math.max(1, pr.maxRank or 300)
                ui.nm:SetText(pr.name or L["专业"])
                ui.rk:SetText(string.format("%d / %d%s", rk, mx, rk >= 300 and " ★" or ""))
                ui.fl:SetWidth(math.max(4, math.floor(294 * math.min(1, rk / mx))))
            else
                ui.nm:SetText(i == 1 and L["尚未学习主专业"] or L["第二专业空位"])
                ui.rk:SetText("--")
                ui.fl:SetWidth(2)
            end
        end
    end

    v:SetScript("OnHide", function(self)
        if self.altLiveModel then
            self.altLiveModel._unitBound = false
            self.altLiveModel:Hide()
        end
    end)

    return v
end
