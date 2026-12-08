-- ForeverTale: Hunter Pet Codex View (我的兽栏 / 稀有图鉴 / 技能抓捕 / 家族百科)
-- Spacious 854 x 600 canvas with rotatable 3D PlayerModel preview, 1-click 3D Compass Arrow navigation,
-- Beast Training skill checklist, Bond Chronicle & Retired Pet Memorial, and 17-Family Encyclopedia.

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

-- Support loading ForeverTale_Pets at Hunter login BEFORE ForeverTale_UI is loaded on demand
AC.VisualViews = AC.VisualViews or {}
local VV = AC.VisualViews
local CONTENT_W = VV.CONTENT_W or 854
local CONTENT_H = VV.CONTENT_H or 600
local function ClearPool(pool)
    if VV.ClearPool then
        return VV.ClearPool(pool)
    end
    if not pool then return end
    for i = 1, #pool do
        if pool[i] and pool[i].Hide then
            pool[i]:Hide()
        end
    end
end
local function FormatShortDate(ts)
    if VV.FormatShortDate then
        return VV.FormatShortDate(ts)
    end
    if not ts or ts <= 0 then return "--" end
    return date("%m-%d %H:%M", ts)
end

local function GetC()
    return AC.Charts
end

local function ApplyCreatureModel(model, opts)
    if not model or type(opts) ~= "table" then return end
    local key = string.format("%s:%s:%s", tostring(opts.useLivePet), tostring(opts.npcId or 0), tostring(opts.displayId or 0))
    if model._ftCreatureKey == key then return end
    model._ftCreatureKey = key

    if type(model.ClearModel) == "function" then
        pcall(model.ClearModel, model)
    end
    local applied = false
    if opts.useLivePet and type(model.SetUnit) == "function"
        and type(UnitExists) == "function" and AC.SafeBool(AC.SafeCall(UnitExists, "pet")) == true then
        local ok = pcall(model.SetUnit, model, "pet")
        if ok then applied = true end
    end
    if not applied and (opts.npcId or 0) > 0 and type(model.SetCreature) == "function" then
        local ok = pcall(model.SetCreature, model, opts.npcId)
        if ok then
            local disp = (type(model.GetDisplayInfo) == "function") and AC.SafeNumber(AC.SafeCall(model.GetDisplayInfo, model), -1) or -1
            if disp ~= 0 then
                applied = true
            end
        end
    end
    if not applied and (opts.displayId or 0) > 0 and type(model.SetDisplayInfo) == "function" then
        pcall(model.SetDisplayInfo, model, opts.displayId)
    end
    if type(model.ResetCamera) == "function" then
        pcall(model.ResetCamera, model, 0.25, 1.0)
    end
end

local function ClearCreatureModel(model)
    if not model then return end
    model._ftCreatureKey = nil
    if type(model.ClearModel) == "function" then
        pcall(model.ClearModel, model)
    end
end

local function FormatModColor(val)
    if val > 1.04 then return "|cFF4ADE80" .. string.format("%.2f", val) .. "|r"
    elseif val < 0.96 then return "|cFF9CA3AF" .. string.format("%.2f", val) .. "|r"
    else return "|cFFF4DC8E" .. string.format("%.2f", val) .. "|r" end
end

local function HappinessText(h)
    if h == 3 then return L["|cFF4ADE80快乐 (125%伤害)|r"]
    elseif h == 2 then return L["|cFFF0CB7E满足 (100%伤害)|r"]
    elseif h == 1 then return L["|cFFF87171不满 (75%伤害)|r"]
    else return "--" end
end

local function HappinessShort(h)
    if h == 3 then return L["|cFF4ADE80快乐|r"]
    elseif h == 2 then return L["|cFFF0CB7E满足|r"]
    elseif h == 1 then return L["|cFFF87171不满|r"]
    else return nil end
end

function VV.BuildHunterPetsView(parent, ctx)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local subMode = "stables" -- "stables" | "codex" | "skills" | "families"
    local stableFilter = "all" -- "all" | "active" | "retired"
    local selectedPetKey = nil

    local codexFilter = "all" -- "all" | "rare" | "fast" | "unique" | "wish" | "tamed"
    local codexFamilyFilter = "all"
    local codexSearch = ""
    local selectedNpcId = 2850 -- Default hero showcase: Broken Tooth (断牙)!

    local skillFilter = "all" -- "all" | "learnable" | "unlearned" | "learned"
    local selectedSkillKey = "claw"

    local hosts = {}
    for _, key in ipairs({ "stables", "codex", "skills", "families" }) do
        local h = CreateFrame("Frame", nil, v)
        h:SetAllPoints(v)
        h:Hide()
        hosts[key] = h
    end

    -- ========================================================================
    -- SUB-VIEW 1: 我的兽栏与羁绊 (stables)
    -- ========================================================================
    local sh = hosts.stables
    v.stKpis = {}
    local stKpiDefs = {
        { lbl = "当前出战宠物", w = 204, gold = true },
        { lbl = "兽栏与退役纪念", w = 204, gold = false },
        { lbl = "已学野兽技能", w = 204, gold = false },
        { lbl = "明星宠图鉴收集", w = 206, gold = true },
    }
    local skx = 0
    for i, kd in ipairs(stKpiDefs) do
        local kc = C.CreateCard(sh, kd.w, 68, kd.gold and C.COLORS.borderGold or C.COLORS.borderSubtle)
        kc:SetPoint("TOPLEFT", skx, 0)
        kc.lbl = kc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        kc.lbl:SetPoint("TOPLEFT", 11, -8)
        kc.lbl:SetText(L[kd.lbl])
        kc.lbl:SetTextColor(0.64, 0.58, 0.48)
        kc.val = kc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        kc.val:SetPoint("TOPLEFT", 11, -26)
        kc.val:SetWidth(kd.w - 22)
        kc.val:SetJustifyH("LEFT")
        kc.val:SetWordWrap(false)
        kc.val:SetTextColor(0.98, 0.86, 0.52)
        kc.sub = kc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        kc.sub:SetPoint("BOTTOMLEFT", 11, 8)
        kc.sub:SetWidth(kd.w - 22)
        kc.sub:SetJustifyH("LEFT")
        kc.sub:SetWordWrap(false)
        kc.sub:SetTextColor(0.56, 0.88, 0.84)
        v.stKpis[i] = kc
        skx = skx + kd.w + 12
    end

    local rosterCard = C.CreateCard(sh, 362, 520, C.COLORS.borderSubtle)
    rosterCard:SetPoint("TOPLEFT", 0, -80)

    local stTitle = rosterCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    stTitle:SetPoint("TOPLEFT", 12, -11)
    stTitle:SetText(L["宠物编年史 · 兽栏与故友"])
    stTitle:SetTextColor(0.96, 0.82, 0.46)

    v.stFilterBtns = {}
    local sfAll = C.CreatePillButton(rosterCard, L["全部"], 52, 20, function() stableFilter = "all"; v:Refresh() end)
    local sfAct = C.CreatePillButton(rosterCard, L["在栏"], 52, 20, function() stableFilter = "active"; v:Refresh() end)
    local sfRet = C.CreatePillButton(rosterCard, L["退役"], 52, 20, function() stableFilter = "retired"; v:Refresh() end)
    v.stFilterBtns.all, v.stFilterBtns.active, v.stFilterBtns.retired = sfAll, sfAct, sfRet
    VV.LayoutPillRow({ sfAll, sfAct, sfRet }, 12, -34, 6)

    local syncHint = rosterCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    syncHint:SetPoint("TOPRIGHT", -12, -38)
    syncHint:SetText(L["访问兽栏自动同步"])
    syncHint:SetTextColor(0.54, 0.50, 0.44)

    v.rosterScroll = C.CreateScrollArea(rosterCard, 340, 448)
    v.rosterScroll:SetPoint("TOPLEFT", 10, -62)
    v.rosterPool = {}
    v.rosterEmpty = rosterCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.rosterEmpty:SetPoint("CENTER", v.rosterScroll, "CENTER", 0, 12)
    v.rosterEmpty:SetWidth(300)
    v.rosterEmpty:SetJustifyH("CENTER")
    v.rosterEmpty:SetSpacing(4)
    v.rosterEmpty:SetTextColor(0.68, 0.62, 0.54)
    v.rosterEmpty:Hide()

    -- Right 3D Pet Stage & Bond Dossier (480 x 520)
    local bondCard = C.CreateCard(sh, 480, 520, C.COLORS.borderGold)
    bondCard:SetPoint("TOPLEFT", 374, -80)
    C.ApplyBox(bondCard, { 0.062, 0.054, 0.046, 0.98 }, C.COLORS.borderGold, 1)

    local stageBox = CreateFrame("Frame", nil, bondCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    stageBox:SetPoint("TOPLEFT", 12, -12)
    stageBox:SetSize(456, 250)
    C.ApplyBox(stageBox, { 0.042, 0.038, 0.034, 0.98 }, { 0.40, 0.32, 0.20, 0.72 }, 1)

    v.bondModel = VV.CreateRotatableModel(stageBox, 430, 198, "PlayerModel")
    v.bondModel:SetPoint("BOTTOM", 0, 10)

    v.bondName = stageBox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.bondName:SetPoint("TOPLEFT", 12, -10)
    v.bondName:SetWidth(300)
    v.bondName:SetJustifyH("LEFT")
    v.bondName:SetWordWrap(false)
    v.bondName:SetTextColor(0.98, 0.86, 0.50)

    v.bondStatus = stageBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.bondStatus:SetPoint("TOPRIGHT", -12, -12)

    v.bondSub = stageBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.bondSub:SetPoint("TOPLEFT", 12, -32)
    v.bondSub:SetWidth(430)
    v.bondSub:SetJustifyH("LEFT")
    v.bondSub:SetWordWrap(false)
    v.bondSub:SetTextColor(0.68, 0.64, 0.56)

    -- 4 Bond Metric Chips (456px wide -> 4 x 108 + 3 x 8 = 456)
    v.bondChips = {}
    local chipDefs = {
        { lbl = "并肩陪伴" },
        { lbl = "共同斩敌" },
        { lbl = "共战首领" },
        { lbl = "攻速 / 快乐" },
    }
    for i, cd in ipairs(chipDefs) do
        local ch = CreateFrame("Frame", nil, bondCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        ch:SetSize(108, 48)
        ch:SetPoint("TOPLEFT", 12 + (i - 1) * 116, -272)
        C.ApplyBox(ch, { 0.085, 0.074, 0.062, 0.94 }, { 0.34, 0.28, 0.19, 0.72 }, 1)
        ch.lbl = ch:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ch.lbl:SetPoint("TOPLEFT", 8, -6)
        ch.lbl:SetText(L[cd.lbl])
        ch.lbl:SetTextColor(0.60, 0.54, 0.46)
        ch.val = ch:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ch.val:SetPoint("BOTTOMLEFT", 8, 7)
        ch.val:SetWidth(94)
        ch.val:SetJustifyH("LEFT")
        ch.val:SetWordWrap(false)
        ch.val:SetTextColor(0.96, 0.86, 0.56)
        v.bondChips[i] = ch
    end

    v.bondDetails = bondCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.bondDetails:SetPoint("TOPLEFT", 14, -332)
    v.bondDetails:SetWidth(452)
    v.bondDetails:SetJustifyH("LEFT")
    v.bondDetails:SetSpacing(5)
    v.bondDetails:SetTextColor(0.84, 0.78, 0.68)

    -- Pet Memo Box + Inline Save
    local memoLbl = bondCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    memoLbl:SetPoint("TOPLEFT", 14, -440)
    memoLbl:SetText(L["宠物专属羁绊随笔（回车保存）："])
    memoLbl:SetTextColor(0.70, 0.64, 0.54)

    local memoBox = CreateFrame("EditBox", nil, bondCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    memoBox:SetPoint("TOPLEFT", 14, -460)
    memoBox:SetSize(372, 26)
    memoBox:SetAutoFocus(false)
    memoBox:SetMaxLetters(120)
    memoBox:SetFontObject("GameFontHighlightSmall")
    memoBox:SetTextInsets(8, 8, 2, 2)
    C.ApplyBox(memoBox, { 0.045, 0.040, 0.036, 0.96 }, { 0.46, 0.36, 0.22, 0.80 }, 1)
    v.memoBox = memoBox

    local function SavePetMemo()
        if selectedPetKey and AC.HunterPets and AC.HunterPets.SetPetNote then
            AC.HunterPets.SetPetNote(ctx.getCharKey(), selectedPetKey, memoBox:GetText() or "")
            memoBox:ClearFocus()
            if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_save") end
            AC.Print(L["已保存宠物羁绊随笔。"])
            v:Refresh()
        end
    end
    memoBox:SetScript("OnEnterPressed", SavePetMemo)
    memoBox:SetScript("OnEscapePressed", function(s) s:ClearFocus() end)

    local memoSaveBtn = C.CreatePillButton(bondCard, L["保存"], 74, 26, SavePetMemo, true)
    memoSaveBtn:SetPoint("LEFT", memoBox, "RIGHT", 8, 0)
    v.memoSaveBtn = memoSaveBtn

    -- ========================================================================
    -- SUB-VIEW 2: 稀有与明星宠 3D 图鉴 (codex)
    -- ========================================================================
    local chHost = hosts.codex
    local cTop = CreateFrame("Frame", nil, chHost)
    cTop:SetPoint("TOPLEFT", 0, 0)
    cTop:SetSize(CONTENT_W, 28)

    v.codexFilterBtns = {}
    local cfDefs = {
        { key = "all",    lbl = L["全部"],     w = 48 },
        { key = "rare",   lbl = L["稀有"],     w = 48 },
        { key = "fast",   lbl = L["极速攻速"], w = 68 },
        { key = "unique", lbl = L["特色外观"], w = 68 },
        { key = "wish",   lbl = L["收藏目标"], w = 68 },
        { key = "tamed",  lbl = L["已驯服"],   w = 56 },
    }
    local cfList = {}
    for _, fd in ipairs(cfDefs) do
        local b = C.CreatePillButton(cTop, fd.lbl, fd.w, 22, function()
            codexFilter = fd.key
            v:Refresh()
        end)
        v.codexFilterBtns[fd.key] = b
        table.insert(cfList, b)
    end
    VV.LayoutPillRow(cfList, 0, -2, 5)

    local cSearch = CreateFrame("EditBox", nil, cTop, BackdropTemplateMixin and "BackdropTemplate" or nil)
    cSearch:SetPoint("RIGHT", 0, 0)
    cSearch:SetSize(136, 22)
    cSearch:SetAutoFocus(false)
    cSearch:SetFontObject("GameFontHighlightSmall")
    cSearch:SetTextInsets(7, 7, 1, 1)
    C.ApplyBox(cSearch, { 0.055, 0.050, 0.044, 0.96 }, { 0.44, 0.35, 0.22, 0.80 }, 1)
    local cPh = cSearch:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cPh:SetPoint("LEFT", 7, 0)
    cPh:SetText(L["搜索名/地图..."])
    cPh:SetTextColor(0.50, 0.46, 0.40)
    cSearch:SetScript("OnTextChanged", function(self)
        codexSearch = (self:GetText() or ""):lower()
        cPh:SetShown(codexSearch == "")
        v:Refresh()
    end)
    cSearch:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    cSearch:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

    v.codexFamChip = C.CreatePillButton(cTop, L["全部家族"], 106, 22, function()
        if codexFamilyFilter ~= "all" then
            codexFamilyFilter = "all"
        else
            subMode = "families"
            if AC.OpenTab then AC.OpenTab("hunterpets", "families") end
            return
        end
        v:Refresh()
    end)
    v.codexFamChip:SetPoint("RIGHT", cSearch, "LEFT", -6, 0)

    local codexGridCard = C.CreateCard(chHost, 514, 566, C.COLORS.borderSubtle)
    codexGridCard:SetPoint("TOPLEFT", 0, -34)

    v.codexScroll = C.CreateScrollArea(codexGridCard, 494, 544)
    v.codexScroll:SetPoint("TOPLEFT", 10, -10)
    v.codexPool = {}

    -- Right 3D Creature Showcase (328 x 566)
    local showCard = C.CreateCard(chHost, 328, 566, C.COLORS.borderGold)
    showCard:SetPoint("TOPLEFT", 526, -34)
    C.ApplyBox(showCard, { 0.060, 0.052, 0.044, 0.98 }, C.COLORS.borderGold, 1)

    local showStage = CreateFrame("Frame", nil, showCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    showStage:SetPoint("TOPLEFT", 12, -12)
    showStage:SetSize(304, 246)
    C.ApplyBox(showStage, { 0.040, 0.036, 0.032, 0.98 }, { 0.38, 0.30, 0.19, 0.72 }, 1)

    v.codexModel = VV.CreateRotatableModel(showStage, 286, 222, "PlayerModel")
    v.codexModel:SetPoint("CENTER", 0, -4)

    local dragTip = showStage:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dragTip:SetPoint("TOPRIGHT", -8, -7)
    dragTip:SetText(L["拖动 360° · 滚轮缩放"])
    dragTip:SetTextColor(0.56, 0.52, 0.44)

    v.showName = showCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.showName:SetPoint("TOPLEFT", 14, -268)
    v.showName:SetWidth(300)
    v.showName:SetJustifyH("LEFT")
    v.showName:SetWordWrap(false)
    v.showName:SetTextColor(0.98, 0.86, 0.50)

    v.showMeta = showCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.showMeta:SetPoint("TOPLEFT", 14, -292)
    v.showMeta:SetWidth(300)
    v.showMeta:SetJustifyH("LEFT")
    v.showMeta:SetWordWrap(false)
    v.showMeta:SetTextColor(0.56, 0.90, 0.86)

    v.showInfo = showCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.showInfo:SetPoint("TOPLEFT", 14, -314)
    v.showInfo:SetSize(300, 168)
    v.showInfo:SetJustifyH("LEFT")
    v.showInfo:SetJustifyV("TOP")
    v.showInfo:SetWordWrap(true)
    v.showInfo:SetSpacing(4)
    v.showInfo:SetTextColor(0.86, 0.80, 0.70)

    v.showNavBtn = C.CreatePillButton(showCard, L["★ 3D 导航前往抓捕"], 304, 30, function()
        local p = v._selectedCodexPet
        if p and p.mapId and p.mapId > 0 and AC.Navigator and AC.Navigator.SetWaypoint then
            local isEn = AC.IsEnglish and AC.IsEnglish()
            local pName = isEn and (p.nameEn or p.nameZh) or (p.nameZh or p.nameEn)
            local zName = isEn and (p.zoneEn or p.zoneZh) or (p.zoneZh or p.zoneEn)
            AC.Navigator.SetWaypoint(p.mapId, p.x or 50, p.y or 50, pName, {
                kind = "hunter_pet",
                zoneKey = zName,
                openMap = false,
            })
        end
    end, true)
    v.showNavBtn:SetPoint("BOTTOMLEFT", 12, 46)
    v.showNavBtn:SetWidth(304)

    v.showWishBtn = C.CreatePillButton(showCard, L["♡ 收藏目标"], 148, 26, function()
        if v._selectedCodexPet and AC.HunterPets then
            AC.HunterPets.ToggleWishlist(ctx.getCharKey(), v._selectedCodexPet.npcId)
            v:Refresh()
        end
    end)
    v.showWishBtn:SetPoint("BOTTOMLEFT", 12, 12)
    v.showWishBtn:SetWidth(148)

    v.showTamedBtn = C.CreatePillButton(showCard, L["✓ 标记已驯服"], 148, 26, function()
        if v._selectedCodexPet and AC.HunterPets then
            AC.HunterPets.ToggleTamedNotable(ctx.getCharKey(), v._selectedCodexPet.npcId)
            v:Refresh()
        end
    end)
    v.showTamedBtn:SetPoint("BOTTOMRIGHT", -12, 12)
    v.showTamedBtn:SetWidth(148)

    -- ========================================================================
    -- SUB-VIEW 3: 技能抓捕指南 (skills)
    -- ========================================================================
    local skHost = hosts.skills
    local skTop = CreateFrame("Frame", nil, skHost)
    skTop:SetPoint("TOPLEFT", 0, 0)
    skTop:SetSize(CONTENT_W, 28)

    v.skFilterBtns = {}
    local skfDefs = {
        { key = "all",       lbl = L["全部技能"],     w = 72 },
        { key = "learnable", lbl = L["当前可学"],     w = 92 },
        { key = "unlearned", lbl = L["未学会"],       w = 64 },
        { key = "learned",   lbl = L["已学会"],       w = 64 },
    }
    local skfList = {}
    for _, fd in ipairs(skfDefs) do
        local b = C.CreatePillButton(skTop, fd.lbl, fd.w, 22, function()
            skillFilter = fd.key
            v:Refresh()
        end)
        v.skFilterBtns[fd.key] = b
        table.insert(skfList, b)
    end
    VV.LayoutPillRow(skfList, 0, -2, 6)

    local skSyncTip = skTop:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    skSyncTip:SetPoint("RIGHT", 0, 0)
    skSyncTip:SetText(L["打开「训练野兽」自动同步 · 点击按钮可一键导航或手动勾选"])
    skSyncTip:SetTextColor(0.60, 0.56, 0.48)

    local skLeftCard = C.CreateCard(skHost, 292, 566, C.COLORS.borderSubtle)
    skLeftCard:SetPoint("TOPLEFT", 0, -34)
    v.skListScroll = C.CreateScrollArea(skLeftCard, 272, 544)
    v.skListScroll:SetPoint("TOPLEFT", 10, -10)
    v.skListPool = {}

    local skRightCard = C.CreateCard(skHost, 550, 566, C.COLORS.borderGold)
    skRightCard:SetPoint("TOPLEFT", 304, -34)

    v.skHeadIco = skRightCard:CreateTexture(nil, "ARTWORK")
    v.skHeadIco:SetSize(30, 30)
    v.skHeadIco:SetPoint("TOPLEFT", 14, -12)
    v.skHeadIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    v.skHeadTitle = skRightCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.skHeadTitle:SetPoint("TOPLEFT", 52, -10)
    v.skHeadTitle:SetWidth(340)
    v.skHeadTitle:SetJustifyH("LEFT")
    v.skHeadTitle:SetWordWrap(false)
    v.skHeadTitle:SetTextColor(0.98, 0.86, 0.50)

    v.skHeadFam = skRightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.skHeadFam:SetPoint("TOPLEFT", 52, -31)
    v.skHeadFam:SetWidth(480)
    v.skHeadFam:SetJustifyH("LEFT")
    v.skHeadFam:SetWordWrap(false)
    v.skHeadFam:SetTextColor(0.56, 0.90, 0.86)

    v.skRankScroll = C.CreateScrollArea(skRightCard, 526, 502)
    v.skRankScroll:SetPoint("TOPLEFT", 12, -54)
    v.skRankPool = {}

    -- ========================================================================
    -- SUB-VIEW 4: 17 大家族属性百科 (families)
    -- ========================================================================
    local famHost = hosts.families
    local famHdr = famHost:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    famHdr:SetPoint("TOPLEFT", 2, -6)
    famHdr:SetText(L["经典 17 大家族修正系数与食性百科（1.00 为基准 · 绿色优势 / 金色标准）"])
    famHdr:SetTextColor(0.84, 0.78, 0.64)

    local famCard = C.CreateCard(famHost, CONTENT_W, 566, C.COLORS.borderSubtle)
    famCard:SetPoint("TOPLEFT", 0, -34)
    v.famScroll = C.CreateScrollArea(famCard, CONTENT_W - 20, 544)
    v.famScroll:SetPoint("TOPLEFT", 10, -10)
    v.famPool = {}

    -- ========================================================================
    -- Mode Switch & Unified Refresh
    -- ========================================================================
    function v:SetSubMode(mode, skipRefresh)
        if mode ~= "stables" and mode ~= "codex" and mode ~= "skills" and mode ~= "families" then
            mode = "stables"
        end
        subMode = mode
        if not skipRefresh then self:Refresh() end
    end

    v:SetScript("OnHide", function(self)
        if self.bondModel then
            self.bondModel._ftCreatureKey = nil
            self.bondModel:Hide()
        end
        if self.codexModel then
            self.codexModel._ftCreatureKey = nil
            self.codexModel:Hide()
        end
    end)

    function v:Refresh()
        for k, h in pairs(hosts) do
            h:SetShown(k == subMode)
        end
        if self.bondModel then
            if subMode ~= "stables" then self.bondModel._ftCreatureKey = nil end
            self.bondModel:SetShown(subMode == "stables")
        end
        if self.codexModel then
            if subMode ~= "codex" then self.codexModel._ftCreatureKey = nil end
            self.codexModel:SetShown(subMode == "codex")
        end

        local charKey = ctx.getCharKey()
        local isLive = (charKey == AC.charKey)
        local isEn = AC.IsEnglish and AC.IsEnglish()
        local d = AC.HunterPetsData
        local sum = (AC.HunterPets and AC.HunterPets.GetSummary and AC.HunterPets.GetSummary(charKey)) or {}
        if not d then return end

        -- --------------------------------------------------------------------
        -- REFRESH 1: STABLES & BOND CHRONICLE
        -- --------------------------------------------------------------------
        if subMode == "stables" then
            for k, b in pairs(self.stFilterBtns) do b:SetActive(stableFilter == k) end
            for i, kd in ipairs(stKpiDefs) do
                if self.stKpis[i] and self.stKpis[i].lbl then self.stKpis[i].lbl:SetText(L[kd.lbl]) end
            end
            for i, cd in ipairs(chipDefs) do
                if self.bondChips[i] and self.bondChips[i].lbl then self.bondChips[i].lbl:SetText(L[cd.lbl]) end
            end

            if sum.activePet then
                self.stKpis[1].val:SetText(sum.activePet.name or "--")
                self.stKpis[1].sub:SetText(string.format("Lv.%d · %s · %s",
                    sum.activePet.level or 1, sum.activePet.family or "", AC.FormatPlayTime(sum.activePet.activeSec or 0)))
            else
                self.stKpis[1].val:SetText(L["当前未召唤"])
                self.stKpis[1].sub:SetText(L["召唤宠物后自动记录羁绊"])
            end
            self.stKpis[2].val:SetText(string.format(L["%d 只在栏"], sum.activeAndStabled or 0))
            self.stKpis[2].sub:SetText(string.format(L["退役纪念堂 %d 只"], sum.retiredCount or 0))
            self.stKpis[3].val:SetText(string.format("%d / %d", sum.learnedCount or 0, sum.totalSkillRanks or 57))
            self.stKpis[3].sub:SetText(L["打开训练野兽自动校验"])
            self.stKpis[4].val:SetText(string.format("%d / %d", sum.tamedNotableCount or 0, sum.totalNotable or 49))
            self.stKpis[4].sub:SetText(string.format(L["无限服新发现 %d 只"], #(sum.discoveries or {})))

            local filtered = {}
            for _, rec in ipairs(sum.roster or {}) do
                if stableFilter == "all"
                    or (stableFilter == "active" and (rec.status == "active" or rec.status == "stabled"))
                    or (stableFilter == "retired" and rec.status == "retired") then
                    table.insert(filtered, rec)
                end
            end

            local selRec = nil
            for _, rec in ipairs(filtered) do
                if rec.key == selectedPetKey then selRec = rec; break end
            end
            if not selRec and filtered[1] then
                selRec = filtered[1]
                selectedPetKey = selRec.key
            end

            ClearPool(self.rosterPool)
            local ry = 0
            self.rosterEmpty:SetShown(#filtered == 0)
            if #filtered == 0 then
                self.rosterEmpty:SetText(L["尚未记录到猎人宠物档案。\n召唤宠物或拜访兽栏管理员后，\n将自动收录陪伴时长、斩敌数与退役纪念！"])
            else
                for idx, rec in ipairs(filtered) do
                    local row = self.rosterPool[idx]
                    if not row then
                        row = CreateFrame("Button", nil, self.rosterScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                        row:SetSize(328, 56)
                        row.ico = row:CreateTexture(nil, "ARTWORK")
                        row.ico:SetSize(34, 34)
                        row.ico:SetPoint("LEFT", 9, 0)
                        row.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                        row.nm = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                        row.nm:SetPoint("TOPLEFT", 50, -8)
                        row.nm:SetWidth(182)
                        row.nm:SetJustifyH("LEFT")
                        row.nm:SetWordWrap(false)
                        row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        row.tag:SetPoint("TOPRIGHT", -10, -10)
                        row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        row.sub:SetPoint("BOTTOMLEFT", 50, 9)
                        row.sub:SetWidth(268)
                        row.sub:SetJustifyH("LEFT")
                        row.sub:SetWordWrap(false)
                        row.sub:SetTextColor(0.68, 0.64, 0.54)
                        self.rosterPool[idx] = row
                    end
                    local isSel = (selRec and rec.key == selRec.key)
                    C.ApplyBox(row,
                        isSel and { 0.17, 0.135, 0.08, 0.98 } or { 0.088, 0.078, 0.066, 0.92 },
                        isSel and { 0.95, 0.78, 0.36, 0.96 } or { 0.34, 0.28, 0.20, 0.72 }, 1)
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", 0, -ry)
                    local famDef = d.GetFamily(rec.familyKey)
                    row.ico:SetTexture(rec.icon or (famDef and famDef.icon) or "Interface\\Icons\\Ability_Hunter_BeastTaming")
                    row.nm:SetText(rec.name or "")
                    row.nm:SetTextColor(rec.status == "active" and 0.99 or 0.92, rec.status == "active" and 0.88 or 0.84, rec.status == "active" and 0.48 or 0.66)
                    local stTag = (rec.status == "active" and L["|cFF4ADE80● 出战中|r"])
                        or (rec.status == "stabled" and L["|cFFF0CB7E◆ 兽栏|r"])
                        or L["|cFF9CA3AF退役纪念|r"]
                    row.tag:SetText(stTag)
                    local famName = isEn and (famDef and famDef.nameEn or rec.family) or (famDef and famDef.nameZh or rec.family)
                    row.sub:SetText(string.format(L["Lv.%d %s · 陪伴 %s · 斩敌 %d"],
                        rec.level or 1, famName or "", AC.FormatPlayTime(rec.activeSec or 0), rec.killsTogether or 0))
                    local rKey = rec.key
                    row:SetScript("OnClick", function()
                        selectedPetKey = rKey
                        v:Refresh()
                    end)
                    row:Show()
                    ry = ry + 62
                end
            end
            self.rosterScroll:SetContentHeight(math.max(10, ry))

            if selRec then
                local famDef = d.GetFamily(selRec.familyKey)
                local famName = isEn and (famDef and famDef.nameEn or selRec.family) or (famDef and famDef.nameZh or selRec.family)
                self.bondName:SetText(selRec.name or "")
                self.bondStatus:SetText((selRec.status == "active" and L["|cFF4ADE80● 当前出战中|r"])
                    or (selRec.status == "stabled" and L["|cFFF0CB7E◆ 休整于兽栏|r"])
                    or L["|cFF9CA3AF★ 退役纪念堂|r"])
                local lvSpan = ((selRec.maxLevel or 0) > (selRec.minLevel or 0))
                    and string.format("Lv.%d -> Lv.%d", selRec.minLevel, selRec.maxLevel)
                    or string.format("Lv.%d", selRec.level or 1)
                self.bondSub:SetText(string.format("%s · %s%s",
                    famName or "", lvSpan,
                    (selRec.loyalty and selRec.loyalty ~= "") and (" · " .. selRec.loyalty) or ""))

                local notable = selRec.npcId and d.NOTABLE_BY_ID[selRec.npcId] or nil
                ApplyCreatureModel(self.bondModel, {
                    useLivePet = (isLive and selRec.status == "active"),
                    npcId = selRec.npcId or (notable and notable.npcId) or 0,
                    displayId = selRec.displayId or (notable and notable.displayId) or 0,
                })

                self.bondChips[1].val:SetText(AC.FormatPlayTime(selRec.activeSec or 0))
                self.bondChips[2].val:SetText(tostring(selRec.killsTogether or 0))
                self.bondChips[3].val:SetText(tostring(selRec.bossKillsTogether or 0))
                local spdStr = (selRec.attackSpeed and selRec.attackSpeed > 0) and string.format("%.1fs", selRec.attackSpeed) or nil
                local hapShort = (selRec.happiness and selRec.happiness > 0) and HappinessShort(selRec.happiness) or nil
                if spdStr and hapShort then
                    self.bondChips[4].val:SetText(spdStr .. " · " .. hapShort)
                else
                    self.bondChips[4].val:SetText(hapShort or spdStr or "--")
                end

                local dietStr = (selRec.diet and selRec.diet ~= "") and selRec.diet or (famDef and (isEn and famDef.dietEn or famDef.dietZh)) or "--"
                local moodExtra = (selRec.happiness and selRec.happiness > 0) and (" · " .. HappinessText(selRec.happiness)) or ""
                local lines = {
                    string.format(L["初遇档案：%s · %s（驯服时 Lv.%d）"],
                        FormatShortDate(selRec.tamedAt or selRec.firstSeenAt),
                        (selRec.tamedZone and selRec.tamedZone ~= "") and selRec.tamedZone or L["艾泽拉斯"],
                        selRec.tamedLevel or selRec.minLevel or selRec.level or 1),
                    string.format(L["食性偏好：%s · 倒下次数：%d"], dietStr, selRec.deaths or 0) .. moodExtra,
                    string.format(L["家族专属：%s"], famDef and (isEn and famDef.skillsEn or famDef.skillsZh) or "--"),
                }
                self.bondDetails:SetText(table.concat(lines, "\n"))
                if not self.memoBox:HasFocus() then
                    self.memoBox:SetText(selRec.note or "")
                end
                self.memoBox:Show()
                self.memoSaveBtn:Show()
            else
                ClearCreatureModel(self.bondModel)
                self.bondName:SetText(L["等待你的第一位野兽伙伴"])
                self.bondStatus:SetText("")
                self.bondSub:SetText(L["驯服或召唤宠物后，将在此点亮 3D 展台与陪伴编年史"])
                self.bondChips[1].val:SetText("--")
                self.bondChips[2].val:SetText("--")
                self.bondChips[3].val:SetText("--")
                self.bondChips[4].val:SetText("--")
                self.bondDetails:SetText(string.format(L["提示：前往左侧「稀有图鉴」可 3D 预览断牙、休玛、幽灵豹等 %d 只明星宠并一键导航抓捕！"], sum.totalNotable or 49))
                self.memoBox:Hide()
                self.memoSaveBtn:Hide()
            end

        -- --------------------------------------------------------------------
        -- REFRESH 2: NOTABLE & RARE PETS 3D CODEX
        -- --------------------------------------------------------------------
        elseif subMode == "codex" then
            for k, b in pairs(self.codexFilterBtns) do b:SetActive(codexFilter == k) end
            if codexFamilyFilter ~= "all" then
                local fDef = d.GetFamily(codexFamilyFilter)
                self.codexFamChip.label:SetText((fDef and (isEn and fDef.nameEn or fDef.nameZh) or codexFamilyFilter) .. " ×")
                self.codexFamChip:SetActive(true)
            else
                self.codexFamChip.label:SetText(L["全部家族"])
                self.codexFamChip:SetActive(false)
            end

            -- Merge static 48 iconic pets + organic WoW Forever discoveries
            local allPets = {}
            for _, p in ipairs(d.NOTABLE_PETS) do
                table.insert(allPets, p)
            end
            for _, disc in ipairs(sum.discoveries or {}) do
                table.insert(allPets, {
                    npcId = disc.npcId,
                    displayId = 0,
                    family = disc.family or "cat",
                    rarity = disc.rarity or "forever",
                    nameZh = disc.name,
                    nameEn = disc.name,
                    level = disc.level or 1,
                    speed = 2.0,
                    mapId = disc.mapId or 0,
                    zoneZh = disc.zone or L["无限服新图"],
                    zoneEn = disc.zone or "WoW Forever",
                    x = disc.x or 50,
                    y = disc.y or 50,
                    tags = { rare = disc.rarity == "rare", unique = true },
                    skillsZh = L["野外实拍收录"],
                    skillsEn = "Live Field Discovery",
                    noteZh = L["你在无限服冒险途中亲眼发现并自动收录的新野兽！"],
                    noteEn = "Wild beast automatically discovered during your WoW Forever travels!",
                    isDiscovery = true,
                })
            end

            local list = {}
            for _, p in ipairs(allPets) do
                local isTamed = sum.tamedNotable and sum.tamedNotable[p.npcId] ~= nil
                local isWish = sum.wishlist and sum.wishlist[p.npcId] == true
                local passFilter = (codexFilter == "all")
                    or (codexFilter == "rare" and (p.rarity == "rare" or (p.tags and p.tags.rare)))
                    or (codexFilter == "fast" and ((p.speed or 2.0) <= 1.3 or (p.tags and p.tags.fast)))
                    or (codexFilter == "unique" and (p.rarity == "unique" or p.isDiscovery or (p.tags and p.tags.unique)))
                    or (codexFilter == "wish" and isWish)
                    or (codexFilter == "tamed" and isTamed)
                local passFam = (codexFamilyFilter == "all") or (p.family == codexFamilyFilter)
                local passSearch = (codexSearch == "")
                    or (p.nameZh and p.nameZh:lower():find(codexSearch, 1, true))
                    or (p.nameEn and p.nameEn:lower():find(codexSearch, 1, true))
                    or (p.zoneZh and p.zoneZh:lower():find(codexSearch, 1, true))
                    or (p.zoneEn and p.zoneEn:lower():find(codexSearch, 1, true))
                if passFilter and passFam and passSearch then
                    table.insert(list, p)
                end
            end

            local selPet = nil
            for _, p in ipairs(list) do
                if p.npcId == selectedNpcId then selPet = p; break end
            end
            if not selPet and list[1] then
                selPet = list[1]
                selectedNpcId = selPet.npcId
            end
            self._selectedCodexPet = selPet

            ClearPool(self.codexPool)
            for idx, p in ipairs(list) do
                local col = (idx - 1) % 2
                local rowIdx = math.floor((idx - 1) / 2)
                local card = self.codexPool[idx]
                if not card then
                    card = CreateFrame("Button", nil, self.codexScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    card:SetSize(236, 62)
                    card.ico = card:CreateTexture(nil, "ARTWORK")
                    card.ico:SetSize(32, 32)
                    card.ico:SetPoint("LEFT", 8, 0)
                    card.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    card.nm = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.nm:SetPoint("TOPLEFT", 46, -8)
                    card.nm:SetWidth(134)
                    card.nm:SetJustifyH("LEFT")
                    card.nm:SetWordWrap(false)
                    card.badge = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.badge:SetPoint("TOPRIGHT", -8, -8)
                    card.sub = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.sub:SetPoint("BOTTOMLEFT", 46, 9)
                    card.sub:SetWidth(182)
                    card.sub:SetJustifyH("LEFT")
                    card.sub:SetWordWrap(false)
                    card.sub:SetTextColor(0.64, 0.60, 0.52)
                    self.codexPool[idx] = card
                end
                local isSel = (selPet and p.npcId == selPet.npcId)
                local isTamed = sum.tamedNotable and sum.tamedNotable[p.npcId] ~= nil
                local isWish = sum.wishlist and sum.wishlist[p.npcId] == true
                local bd = isSel and { 0.98, 0.80, 0.36, 1.0 }
                    or (isTamed and { 0.30, 0.78, 0.50, 0.82 })
                    or (p.isDiscovery and { 0.30, 0.80, 0.76, 0.82 })
                    or { 0.34, 0.28, 0.20, 0.70 }
                C.ApplyBox(card, isSel and { 0.17, 0.135, 0.08, 0.98 } or { 0.088, 0.078, 0.066, 0.92 }, bd, 1)
                card:ClearAllPoints()
                card:SetPoint("TOPLEFT", col * 244, -rowIdx * 68)
                local fDef = d.GetFamily(p.family)
                card.ico:SetTexture(fDef and fDef.icon or "Interface\\Icons\\Ability_Hunter_BeastTaming")
                local pName = isEn and (p.nameEn or p.nameZh) or (p.nameZh or p.nameEn)
                local mark = (isTamed and "|cFF4ADE80★ |r" or (isWish and "|cFFF472B6♡ |r" or ""))
                card.nm:SetText(mark .. pName)
                card.nm:SetTextColor(p.rarity == "rare" and 0.98 or 0.94, p.rarity == "rare" and 0.84 or 0.88, p.rarity == "rare" and 0.44 or 0.74)
                local spdTag = ((p.speed or 2.0) <= 1.2)
                    and string.format(L["|cFF4ADE80%.1f速|r"], p.speed)
                    or (p.isDiscovery and L["|cFF5EECE0新发现|r"]
                        or (p.rarity == "rare" and L["|cFFF0CB7E稀有|r"] or string.format("|cFF9CA3AF%.1f|r", p.speed or 2.0)))
                card.badge:SetText(spdTag)
                local zName = isEn and (p.zoneEn or p.zoneZh) or (p.zoneZh or p.zoneEn)
                local fName = fDef and (isEn and fDef.nameEn or fDef.nameZh) or ""
                card.sub:SetText(string.format("Lv.%d %s · %s", p.level or 1, fName, zName or ""))

                local targetId = p.npcId
                card:SetScript("OnClick", function()
                    selectedNpcId = targetId
                    v:Refresh()
                end)
                card:Show()
            end
            local totalRows = math.ceil(#list / 2)
            self.codexScroll:SetContentHeight(math.max(10, totalRows * 68 + 4))

            if selPet then
                local fDef = d.GetFamily(selPet.family)
                local pName = isEn and (selPet.nameEn or selPet.nameZh) or (selPet.nameZh or selPet.nameEn)
                local zName = isEn and (selPet.zoneEn or selPet.zoneZh) or (selPet.zoneZh or selPet.zoneEn)
                local fName = fDef and (isEn and fDef.nameEn or fDef.nameZh) or ""
                local isTamed = sum.tamedNotable and sum.tamedNotable[selPet.npcId] ~= nil
                local isWish = sum.wishlist and sum.wishlist[selPet.npcId] == true

                ApplyCreatureModel(self.codexModel, {
                    useLivePet = false,
                    npcId = selPet.npcId,
                    displayId = selPet.displayId,
                })
                self.showName:SetText(pName)
                self.showMeta:SetText(string.format(L["%s · Lv.%d · 攻速 %.1f"], fName, selPet.level or 1, selPet.speed or 2.0))

                local skText = isEn and (selPet.skillsEn or selPet.skillsZh) or (selPet.skillsZh or selPet.skillsEn)
                local noteText = isEn and (selPet.noteEn or selPet.noteZh) or (selPet.noteZh or selPet.noteEn)
                local dietText = fDef and (isEn and fDef.dietEn or fDef.dietZh) or "--"
                self.showInfo:SetText(table.concat({
                    string.format(L["刷新位置：%s (%.0f, %.0f)"], zName or "", selPet.x or 50, selPet.y or 50),
                    string.format(L["自带技能：%s"], skText or "--"),
                    string.format(L["食性：%s"], dietText),
                    "",
                    noteText or "",
                }, "\n"))

                self.showWishBtn:Show()
                self.showTamedBtn:Show()
                self.showWishBtn.label:SetText(isWish and L["♥ 已加入目标"] or L["♡ 收藏目标"])
                self.showWishBtn:SetActive(isWish)
                self.showTamedBtn.label:SetText(isTamed and L["★ 已驯服收集"] or L["✓ 标记已驯服"])
                self.showTamedBtn:SetActive(isTamed)
                self.showNavBtn:SetShown((selPet.mapId or 0) > 0)
            else
                ClearCreatureModel(self.codexModel)
                self.showName:SetText(L["未找到匹配的猎宠"])
                self.showMeta:SetText("")
                self.showInfo:SetText(L["尝试切换筛选标签、重置家族筛选或清空搜索关键词。"])
                self.showNavBtn:Hide()
                self.showWishBtn:Hide()
                self.showTamedBtn:Hide()
            end

        -- --------------------------------------------------------------------
        -- REFRESH 3: BEAST TRAINING SKILL GUIDE
        -- --------------------------------------------------------------------
        elseif subMode == "skills" then
            for k, b in pairs(self.skFilterBtns) do b:SetActive(skillFilter == k) end
            local charLv = sum.charLevel or 1
            local learned = sum.learnedSkills or {}

            ClearPool(self.skListPool)
            local sy = 0
            local selSkill = nil
            for idx, sk in ipairs(d.BEAST_SKILLS) do
                if sk.key == selectedSkillKey then selSkill = sk end
                local totalR, doneR, highestR, hasLearnable = 0, 0, 0, false
                for _, r in ipairs(sk.ranks or {}) do
                    if not r.noSource then
                        totalR = totalR + 1
                        if learned[sk.key .. ":" .. tostring(r.rank)] then
                            doneR = doneR + 1
                            if r.rank > highestR then highestR = r.rank end
                        elseif (r.reqLv or 1) <= charLv then
                            hasLearnable = true
                        end
                    end
                end

                local row = self.skListPool[idx]
                if not row then
                    row = CreateFrame("Button", nil, self.skListScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row:SetSize(262, 40)
                    row.ico = row:CreateTexture(nil, "ARTWORK")
                    row.ico:SetSize(24, 24)
                    row.ico:SetPoint("LEFT", 8, 0)
                    row.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    row.nm = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.nm:SetPoint("TOPLEFT", 38, -7)
                    row.nm:SetWidth(130)
                    row.nm:SetJustifyH("LEFT")
                    row.nm:SetWordWrap(false)
                    row.cnt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.cnt:SetPoint("TOPRIGHT", -8, -7)
                    row.trk = row:CreateTexture(nil, "ARTWORK")
                    row.trk:SetPoint("BOTTOMLEFT", 38, 7)
                    row.trk:SetSize(214, 5)
                    row.trk:SetColorTexture(0.16, 0.14, 0.11, 0.95)
                    row.fl = row:CreateTexture(nil, "OVERLAY")
                    row.fl:SetPoint("LEFT", row.trk, "LEFT", 0, 0)
                    row.fl:SetHeight(5)
                    self.skListPool[idx] = row
                end
                local isSel = (sk.key == selectedSkillKey)
                C.ApplyBox(row,
                    isSel and { 0.17, 0.135, 0.08, 0.98 } or { 0.088, 0.078, 0.066, 0.92 },
                    isSel and { 0.95, 0.78, 0.36, 0.96 } or { 0.34, 0.28, 0.20, 0.68 }, 1)
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -sy)
                row.ico:SetTexture(sk.icon)
                row.nm:SetText(isEn and sk.nameEn or sk.nameZh)
                row.nm:SetTextColor(isSel and 0.99 or 0.92, isSel and 0.90 or 0.86, isSel and 0.60 or 0.74)
                local cHex = (doneR >= totalR) and "|cFF4ADE80" or (hasLearnable and "|cFFF0CB7E" or "|cFF9CA3AF")
                row.cnt:SetText(string.format("%s%d/%d|r", cHex, doneR, totalR))
                row.fl:SetWidth(math.max(2, math.floor(214 * (totalR > 0 and (doneR / totalR) or 0))))
                row.fl:SetColorTexture(doneR >= totalR and 0.30 or 0.94, doneR >= totalR and 0.86 or 0.74, doneR >= totalR and 0.56 or 0.28, 0.95)
                local skKey = sk.key
                row:SetScript("OnClick", function()
                    selectedSkillKey = skKey
                    v:Refresh()
                end)
                row:Show()
                sy = sy + 44
            end
            self.skListScroll:SetContentHeight(math.max(10, sy))

            selSkill = selSkill or d.BEAST_SKILLS[1]
            if selSkill then
                self.skHeadIco:SetTexture(selSkill.icon)
                self.skHeadTitle:SetText(isEn and selSkill.nameEn or selSkill.nameZh)
                self.skHeadFam:SetText(L["可学家族："] .. (isEn and selSkill.familiesEn or selSkill.familiesZh))

                ClearPool(self.skRankPool)
                local rky = 0
                local shownIdx = 0
                for _, r in ipairs(selSkill.ranks or {}) do
                    local isNoSource = (r.noSource == true)
                    local isDone = (not isNoSource) and (learned[selSkill.key .. ":" .. tostring(r.rank)] == true)
                    local canLearnNow = (not isNoSource) and (not isDone) and ((r.reqLv or 1) <= charLv)
                    local pass = (skillFilter == "all")
                        or (skillFilter == "learnable" and canLearnNow)
                        or (skillFilter == "unlearned" and (not isDone and not isNoSource))
                        or (skillFilter == "learned" and isDone)
                    if pass then
                        shownIdx = shownIdx + 1
                        local row = self.skRankPool[shownIdx]
                        if not row then
                            row = CreateFrame("Frame", nil, self.skRankScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                            row:SetSize(514, 54)
                            row.title = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                            row.title:SetPoint("TOPLEFT", 10, -8)
                            row.title:SetWidth(332)
                            row.title:SetJustifyH("LEFT")
                            row.title:SetWordWrap(false)
                            row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                            row.sub:SetPoint("BOTTOMLEFT", 10, 9)
                            row.sub:SetWidth(332)
                            row.sub:SetJustifyH("LEFT")
                            row.sub:SetWordWrap(false)
                            row.sub:SetTextColor(0.74, 0.68, 0.58)
                            row.navBtn = C.CreatePillButton(row, L["导航抓宠"], 76, 22, nil, true)
                            row.navBtn:SetPoint("RIGHT", -10, 0)
                            row.markBtn = C.CreatePillButton(row, L["已学"], 74, 22, nil)
                            row.markBtn:SetPoint("RIGHT", row.navBtn, "LEFT", -6, 0)
                            self.skRankPool[shownIdx] = row
                        end
                        local bd = isDone and { 0.30, 0.78, 0.50, 0.78 }
                            or (canLearnNow and { 0.92, 0.74, 0.30, 0.88 } or { 0.32, 0.28, 0.22, 0.62 })
                        C.ApplyBox(row, isDone and { 0.065, 0.115, 0.085, 0.92 } or { 0.088, 0.078, 0.066, 0.94 }, bd, 1)
                        row:ClearAllPoints()
                        row:SetPoint("TOPLEFT", 0, -rky)

                        local stTxt = isNoSource and L["|cFF9CA3AF无野生来源|r"]
                            or (isDone and L["|cFF4ADE80★ 已学会|r"]
                                or (canLearnNow and L["|cFFF0CB7E◆ 当前可抓|r"] or L["|cFF9CA3AF等级未到|r"]))
                        row.title:SetText(string.format(L["等级 %d（需宠 Lv.%d）  %s"], r.rank, r.reqLv or 1, stTxt))
                        if isNoSource then
                            row.sub:SetText(L["经典旧世无野生抓捕来源（跳过直接学习下一级）"])
                            row.markBtn:Hide()
                            row.navBtn:Hide()
                        else
                            local mobNm = isEn and r.mobEn or r.mobZh
                            local zNm = isEn and r.zoneEn or r.zoneZh
                            row.sub:SetText(string.format(L["抓捕：%s (Lv.%d) · %s (%.0f, %.0f)"],
                                mobNm or "", r.mobLv or r.reqLv or 1, zNm or "", r.x or 50, r.y or 50))
                            row.markBtn:Show()
                            row.navBtn:Show()
                            row.markBtn.label:SetText(isDone and L["已学"] or L["标已学"])
                            row.markBtn:SetActive(isDone)
                            local skKeyRef, rankRef = selSkill.key, r.rank
                            row.markBtn:SetScript("OnClick", function()
                                if AC.HunterPets then
                                    AC.HunterPets.ToggleLearnedSkill(charKey, skKeyRef, rankRef)
                                    v:Refresh()
                                end
                            end)
                            local rRef = r
                            local skNameRef = isEn and selSkill.nameEn or selSkill.nameZh
                            row.navBtn:SetScript("OnClick", function()
                                if AC.Navigator and AC.Navigator.SetWaypoint and rRef.mapId then
                                    local label = string.format("%s R%d - %s", skNameRef, rRef.rank, isEn and rRef.mobEn or rRef.mobZh)
                                    AC.Navigator.SetWaypoint(rRef.mapId, rRef.x or 50, rRef.y or 50, label, {
                                        kind = "hunter_skill",
                                        zoneKey = isEn and rRef.zoneEn or rRef.zoneZh,
                                    })
                                end
                            end)
                        end
                        row:Show()
                        rky = rky + 60
                    end
                end
                self.skRankScroll:SetContentHeight(math.max(10, rky))
            end

        -- --------------------------------------------------------------------
        -- REFRESH 4: 17-FAMILY ENCYCLOPEDIA
        -- --------------------------------------------------------------------
        elseif subMode == "families" then
            ClearPool(self.famPool)
            for idx, fam in ipairs(d.FAMILIES) do
                local col = (idx - 1) % 2
                local rowIdx = math.floor((idx - 1) / 2)
                local card = self.famPool[idx]
                if not card then
                    card = CreateFrame("Frame", nil, self.famScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    card:SetSize(404, 118)
                    C.ApplyBox(card, { 0.088, 0.078, 0.066, 0.94 }, { 0.36, 0.30, 0.21, 0.76 }, 1)

                    card.ico = card:CreateTexture(nil, "ARTWORK")
                    card.ico:SetSize(28, 28)
                    card.ico:SetPoint("TOPLEFT", 10, -10)
                    card.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)

                    card.nm = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    card.nm:SetPoint("TOPLEFT", 44, -10)
                    card.nm:SetWidth(136)
                    card.nm:SetJustifyH("LEFT")
                    card.nm:SetWordWrap(false)
                    card.nm:SetTextColor(0.98, 0.86, 0.50)

                    card.role = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.role:SetPoint("TOPRIGHT", -10, -11)
                    card.role:SetWidth(200)
                    card.role:SetJustifyH("RIGHT")
                    card.role:SetWordWrap(false)
                    card.role:SetTextColor(0.54, 0.90, 0.86)

                    card.mods = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.mods:SetPoint("TOPLEFT", 44, -29)
                    card.mods:SetWidth(350)
                    card.mods:SetJustifyH("LEFT")
                    card.mods:SetWordWrap(false)

                    card.diet = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.diet:SetPoint("TOPLEFT", 10, -50)
                    card.diet:SetWidth(384)
                    card.diet:SetJustifyH("LEFT")
                    card.diet:SetWordWrap(false)
                    card.diet:SetTextColor(0.76, 0.70, 0.58)

                    card.tip = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.tip:SetPoint("TOPLEFT", 10, -68)
                    card.tip:SetWidth(298)
                    card.tip:SetJustifyH("LEFT")
                    card.tip:SetWordWrap(true)
                    card.tip:SetTextColor(0.64, 0.60, 0.52)

                    card.jumpBtn = C.CreatePillButton(card, L["查看图鉴 >"], 82, 22, nil)
                    card.jumpBtn:SetPoint("BOTTOMRIGHT", -10, 10)
                    self.famPool[idx] = card
                end
                card:ClearAllPoints()
                card:SetPoint("TOPLEFT", col * 414, -rowIdx * 126)
                card.ico:SetTexture(fam.icon)
                card.nm:SetText(isEn and fam.nameEn or fam.nameZh)
                card.role:SetText(isEn and fam.roleEn or fam.roleZh)
                card.mods:SetText(string.format(L["伤害 %s  ·  护甲 %s  ·  生命 %s"],
                    FormatModColor(fam.dmg), FormatModColor(fam.arm), FormatModColor(fam.hp)))
                card.diet:SetText(string.format(L["食性：%s  ·  技能：%s"],
                    isEn and fam.dietEn or fam.dietZh, isEn and fam.skillsEn or fam.skillsZh))
                card.tip:SetText(isEn and fam.tipEn or fam.tipZh)
                local fKey = fam.key
                card.jumpBtn:SetScript("OnClick", function()
                    codexFamilyFilter = fKey
                    codexFilter = "all"
                    if AC.OpenTab then
                        AC.OpenTab("hunterpets", "codex")
                    else
                        subMode = "codex"
                        v:Refresh()
                    end
                end)
                card:Show()
            end
            local fRows = math.ceil(#d.FAMILIES / 2)
            self.famScroll:SetContentHeight(math.max(10, fRows * 126 + 4))
        end
    end

    return v
end
