-- ForeverTale: View 03 — Time Mirror Snapshots, Weapon Evolution Lineage & 3D Mount Museum (兵器与藏品)

local _, AC = ...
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
-- VIEW 03 + 08: 兵器与藏品「时光试衣镜 (等级快照) + 3D 藏品展馆 & 武器进化谱系」(854 x 600)
-- ============================================================================
function VV.BuildArmoryAndMirrorView(parent, ctx, legacyFallbackBuilder)
    local C = GetC()
    local Atlas = AC.AtlasData
    local Snap = AC.LevelSnapshots
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    local subMode = "mirror" -- "mirror" | "studio" | "lineage" | "museum" | "wardrobe"
    local selectedSnapLv = nil
    local compareWithLive = false
    local playTicker = nil

    local mountFilter = "all"
    local mountPage = 1
    local selectedMountId = nil
    local lineageSlotId = 16 -- 0 means "All slots"
    local selectedLineageItemId = nil

    local function StopPlayback()
        if playTicker and type(playTicker.Cancel) == "function" then
            pcall(playTicker.Cancel, playTicker)
        end
        playTicker = nil
        if v.playBtn and v.playBtn.label then
            v.playBtn.label:SetText(L["> 播放变装"])
            v.playBtn:SetActive(false)
        end
    end

    -- ------------------------------------------------------------------------
    -- SUB-VIEW A: 时光试衣镜 (Full 854 x 600 — sub-tabs live in left sidebar!)
    -- ------------------------------------------------------------------------
    local mirrorHost = CreateFrame("Frame", nil, v)
    mirrorHost:SetPoint("TOPLEFT", 0, 0)
    mirrorHost:SetSize(CONTENT_W, CONTENT_H)

    -- Top Scrubber Card (854 x 78)
    local scrub = C.CreateCard(mirrorHost, CONTENT_W, 78, C.COLORS.borderGold)
    scrub:SetPoint("TOPLEFT", 0, 0)
    C.ApplyBox(scrub, { 0.105, 0.088, 0.066, 0.96 }, C.COLORS.borderGold, 1)

    v.scrubMeta = scrub:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.scrubMeta:SetPoint("TOPLEFT", 14, -12)
    v.scrubMeta:SetWidth(440)
    v.scrubMeta:SetJustifyH("LEFT")
    v.scrubMeta:SetWordWrap(false)
    v.scrubMeta:SetTextColor(0.88, 0.80, 0.64)

    local captureNowBtn = C.CreatePillButton(scrub, L["立即抓拍本级"], 96, 22, function()
        if Snap and Snap.Capture then
            local s = Snap.Capture(nil, "manual", false)
            if s then
                selectedSnapLv = s.level
                if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_save") end
                AC.Print(string.format(L["已定格 Lv.%d 全身装备快照（%d 件装备，均装等 %.1f）。"],
                    s.level, s.slotCount or 0, s.avgIlvl or 0))
                v:Refresh()
            end
        end
    end, true)
    captureNowBtn:SetPoint("TOPRIGHT", -12, -8)

    v.nextLvBtn = C.CreatePillButton(scrub, L["下一级 >"], 66, 22, function()
        StopPlayback()
        if v._snapLevels and #v._snapLevels > 0 then
            for i, lv in ipairs(v._snapLevels) do
                if lv == selectedSnapLv and i < #v._snapLevels then
                    selectedSnapLv = v._snapLevels[i + 1]
                    v:Refresh()
                    return
                end
            end
        end
    end)
    v.nextLvBtn:SetPoint("RIGHT", captureNowBtn, "LEFT", -6, 0)

    v.playBtn = C.CreatePillButton(scrub, L["> 播放变装"], 88, 22, function()
        if playTicker then
            StopPlayback()
            return
        end
        local lvs = v._snapLevels or {}
        if #lvs < 2 or not (C_Timer and type(C_Timer.NewTicker) == "function") then
            AC.Print(L["至少需要 2 个不同等级的快照才能播放成长变装回放。"])
            return
        end
        local curIdx = 1
        selectedSnapLv = lvs[1]
        v:Refresh()
        v.playBtn.label:SetText(L["|| 停止回放"])
        v.playBtn:SetActive(true)
        playTicker = C_Timer.NewTicker(1.3, function()
            if not mirrorHost:IsShown() or not AC.uiFrame or not AC.uiFrame:IsShown() then
                StopPlayback()
                return
            end
            curIdx = curIdx + 1
            if curIdx > #lvs then
                StopPlayback()
                return
            end
            selectedSnapLv = lvs[curIdx]
            v:Refresh()
        end)
    end, true)
    v.playBtn:SetPoint("RIGHT", v.nextLvBtn, "LEFT", -6, 0)

    v.prevLvBtn = C.CreatePillButton(scrub, L["< 上一级"], 70, 22, function()
        StopPlayback()
        if v._snapLevels and #v._snapLevels > 0 then
            for i, lv in ipairs(v._snapLevels) do
                if lv == selectedSnapLv and i > 1 then
                    selectedSnapLv = v._snapLevels[i - 1]
                    v:Refresh()
                    return
                end
            end
        end
    end)
    v.prevLvBtn:SetPoint("RIGHT", v.playBtn, "LEFT", -6, 0)

    local railLine = scrub:CreateTexture(nil, "ARTWORK")
    railLine:SetPoint("BOTTOMLEFT", 22, 19)
    railLine:SetPoint("BOTTOMRIGHT", -22, 19)
    railLine:SetHeight(2)
    railLine:SetColorTexture(0.55, 0.44, 0.24, 0.55)
    v.beadPool = {}

    -- Left Paperdoll + HUGE Live 3D DressUpModel Card (544 x 510)
    local pdCard = C.CreateCard(mirrorHost, 544, 510, C.COLORS.borderGold)
    pdCard:SetPoint("TOPLEFT", 0, -90)

    v.pdHeader = pdCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.pdHeader:SetPoint("TOPLEFT", 14, -11)
    v.pdHeader:SetTextColor(0.95, 0.80, 0.46)

    v.pdIlvlBadge = pdCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    v.pdIlvlBadge:SetPoint("TOPRIGHT", -14, -11)
    v.pdIlvlBadge:SetTextColor(0.54, 0.90, 0.86)

    v.mirrorSlots = {}
    for i, def in ipairs(Snap.LEFT_SLOTS) do
        local sb = VV.CreatePaperdollSlot(pdCard, 44)
        sb:SetPoint("TOPLEFT", 12, -40 - (i - 1) * 51)
        v.mirrorSlots[def.id] = sb
    end
    for i, def in ipairs(Snap.RIGHT_SLOTS) do
        local sb = VV.CreatePaperdollSlot(pdCard, 44)
        sb:SetPoint("TOPRIGHT", -12, -40 - (i - 1) * 51)
        v.mirrorSlots[def.id] = sb
    end
    for i, def in ipairs(Snap.WEAPON_SLOTS) do
        local sb = VV.CreatePaperdollSlot(pdCard, 44)
        sb:SetPoint("BOTTOMLEFT", 194 + (i - 1) * 56, 12)
        v.mirrorSlots[def.id] = sb
    end

    local stageBox = CreateFrame("Frame", nil, pdCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    stageBox:SetPoint("TOPLEFT", 66, -40)
    stageBox:SetSize(412, 402)
    C.ApplyBox(stageBox, { 0.045, 0.040, 0.036, 0.96 }, { 0.38, 0.30, 0.19, 0.68 }, 1)

    local mHalo = stageBox:CreateTexture(nil, "BACKGROUND")
    mHalo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
    mHalo:SetSize(310, 310)
    mHalo:SetPoint("CENTER", 0, 8)
    mHalo:SetVertexColor(0.92, 0.72, 0.30, 0.22)

    v.mirrorModel = VV.CreateRotatableModel(stageBox, 400, 368, "DressUpModel")
    v.mirrorModel:SetPoint("CENTER", 0, -2)

    v.mirrorLvTag = stageBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    v.mirrorLvTag:SetPoint("TOPLEFT", 10, -8)
    v.mirrorLvTag:SetTextColor(0.98, 0.86, 0.54)

    local mRot = stageBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    mRot:SetPoint("TOPRIGHT", -10, -9)
    mRot:SetText(L["拖动 360° · 滚轮缩放"])
    mRot:SetTextColor(0.62, 0.56, 0.46)

    v.mirrorSourceNote = stageBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.mirrorSourceNote:SetPoint("BOTTOM", 0, 8)
    v.mirrorSourceNote:SetTextColor(0.56, 0.86, 0.82)

    -- Right Panel (298 x 510): Level Slice Dossier + Upgrade Diff
    local statCard = C.CreateCard(mirrorHost, 298, 144, C.COLORS.borderSubtle)
    statCard:SetPoint("TOPLEFT", 556, -90)

    v.sliceTitle = statCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.sliceTitle:SetPoint("TOPLEFT", 12, -10)
    v.sliceTitle:SetTextColor(0.95, 0.80, 0.46)

    v.sliceBoxes = {}
    local sLabels = { "平均装等", "最大生命", "当时身价", "品质构成" }
    for i = 1, 4 do
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        local sb = CreateFrame("Frame", nil, statCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        sb:SetSize(133, 48)
        sb:SetPoint("TOPLEFT", 12 + col * 141, -34 - row * 54)
        C.ApplyBox(sb, { 0.055, 0.048, 0.040, 0.92 }, { 0.32, 0.26, 0.18, 0.65 }, 1)
        local lb = sb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lb:SetPoint("TOPLEFT", 8, -6)
        lb:SetText(L[sLabels[i]])
        lb:SetTextColor(0.58, 0.52, 0.44)
        local vl = sb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        vl:SetPoint("BOTTOMLEFT", 8, 7)
        vl:SetWidth(118)
        vl:SetJustifyH("LEFT")
        vl:SetWordWrap(false)
        vl:SetTextColor(0.96, 0.84, 0.52)
        v.sliceBoxes[i] = vl
    end

    local diffCard = C.CreateCard(mirrorHost, 298, 354, C.COLORS.borderSubtle)
    diffCard:SetPoint("TOPLEFT", 556, -246)

    v.diffTitle = diffCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.diffTitle:SetPoint("TOPLEFT", 12, -10)
    v.diffTitle:SetText(L["本阶段焕新换装"])
    v.diffTitle:SetTextColor(0.95, 0.80, 0.46)

    v.diffMeta = diffCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.diffMeta:SetPoint("TOPRIGHT", -12, -11)
    v.diffMeta:SetTextColor(0.54, 0.88, 0.84)

    v.diffScroll = C.CreateScrollArea(diffCard, 274, 238)
    v.diffScroll:SetPoint("TOPLEFT", 12, -34)
    v.diffPool = {}

    v.posterSnapBtn = C.CreatePillButton(diffCard, L["★ 导出成长手账卡片"], 274, 28, function()
        if AC.ShowPoster then AC.ShowPoster(ctx.getCharKey()) end
    end, true)
    v.posterSnapBtn:SetPoint("BOTTOMLEFT", 12, 44)
    v.posterSnapBtn:SetWidth(274)

    v.diffLiveBtn = C.CreatePillButton(diffCard, L["高亮与当前装备差异"], 274, 26, function()
        compareWithLive = not compareWithLive
        v:Refresh()
    end)
    v.diffLiveBtn:SetPoint("BOTTOMLEFT", 12, 12)
    v.diffLiveBtn:SetWidth(274)

    -- ------------------------------------------------------------------------
    -- SUB-VIEW B: 全新独立整页「武器与装备进化谱系」(Full 854 x 600!)
    -- ------------------------------------------------------------------------
    local lineageHost = CreateFrame("Frame", nil, v)
    lineageHost:SetPoint("TOPLEFT", 0, 0)
    lineageHost:SetSize(CONTENT_W, CONTENT_H)
    lineageHost:Hide()

    local linSlotDefs = {
        { id = 16, label = "主手武器" },
        { id = 17, label = "副手/盾牌" },
        { id = 18, label = "远程武器" },
        { id = 5,  label = "胸甲" },
        { id = 1,  label = "头盔" },
        { id = 3,  label = "护肩" },
        { id = 13, label = "饰品" },
        { id = 0,  label = "全部神兵" },
    }
    local linSlotBtns = {}
    local linBtnArr = {}
    for _, sd in ipairs(linSlotDefs) do
        local sid = sd.id
        local sb = C.CreatePillButton(lineageHost, L[sd.label], 72, 24, function()
            lineageSlotId = sid
            selectedLineageItemId = nil
            v:Refresh()
        end, sid == 16)
        linSlotBtns[sid] = sb
        table.insert(linBtnArr, sb)
    end
    VV.LayoutPillRow(linBtnArr, 0, 0, 6)

    -- Hero 4-KPI Summary Strip (854 x 68)
    v.linKpis = {}
    local lkDefs = {
        { lbl = "历经换代",     w = 190, gold = true },
        { lbl = "装等跨越",     w = 190, gold = false },
        { lbl = "一生挚爱传家宝", w = 234, gold = true },
        { lbl = "当前佩戴神兵", w = 204, gold = false },
    }
    local lkx = 0
    for i, kd in ipairs(lkDefs) do
        local kc = C.CreateCard(lineageHost, kd.w, 68, kd.gold and C.COLORS.borderGold or C.COLORS.borderSubtle)
        kc:SetPoint("TOPLEFT", lkx, -32)
        kc.lbl = kc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        kc.lbl:SetPoint("TOPLEFT", 11, -8)
        kc.lbl:SetText(L[kd.lbl])
        kc.lbl:SetTextColor(0.62, 0.56, 0.46)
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
        v.linKpis[i] = kc
        lkx = lkx + kd.w + 12
    end

    -- Left Scrollable 1->60 Evolution Chronicle (536 x 488)
    local linListCard = C.CreateCard(lineageHost, 536, 488, C.COLORS.borderGold)
    linListCard:SetPoint("TOPLEFT", 0, -112)

    v.linTitle = linListCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.linTitle:SetPoint("TOPLEFT", 14, -11)
    v.linTitle:SetTextColor(0.96, 0.82, 0.46)

    v.linHint = linListCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.linHint:SetPoint("TOPRIGHT", -14, -12)
    v.linHint:SetText(L["按服役等级由古至今排布 · 点击右侧 3D 试穿"])
    v.linHint:SetTextColor(0.58, 0.54, 0.46)

    v.linScroll = C.CreateScrollArea(linListCard, 514, 444)
    v.linScroll:SetPoint("TOPLEFT", 11, -34)
    v.linCardPool = {}
    v.linEmpty = nil

    -- Right Live 3D Weapon Showcase & Biography (306 x 488)
    local linStageCard = C.CreateCard(lineageHost, 306, 488, C.COLORS.borderGold)
    linStageCard:SetPoint("TOPLEFT", 548, -112)
    C.ApplyBox(linStageCard, { 0.058, 0.050, 0.042, 0.98 }, C.COLORS.borderGold, 1)

    local wHalo = linStageCard:CreateTexture(nil, "BACKGROUND")
    wHalo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
    wHalo:SetSize(240, 240)
    wHalo:SetPoint("TOP", 0, -16)
    wHalo:SetVertexColor(0.92, 0.72, 0.30, 0.24)

    v.linModel = VV.CreateRotatableModel(linStageCard, 286, 266, "DressUpModel")
    v.linModel:SetPoint("TOP", 0, -12)

    local wRot = linStageCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    wRot:SetPoint("TOPRIGHT", -12, -10)
    wRot:SetText(L["3D 手持试穿 · 拖动旋转"])
    wRot:SetTextColor(0.72, 0.64, 0.50)

    v.linBioName = linStageCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.linBioName:SetPoint("TOPLEFT", 14, -286)
    v.linBioName:SetWidth(278)
    v.linBioName:SetJustifyH("LEFT")
    v.linBioName:SetWordWrap(false)

    v.linBioSub = linStageCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.linBioSub:SetPoint("TOPLEFT", 14, -310)
    v.linBioSub:SetWidth(278)
    v.linBioSub:SetJustifyH("LEFT")
    v.linBioSub:SetTextColor(0.56, 0.90, 0.86)

    v.linBioStats = linStageCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.linBioStats:SetPoint("TOPLEFT", 14, -334)
    v.linBioStats:SetWidth(278)
    v.linBioStats:SetJustifyH("LEFT")
    v.linBioStats:SetSpacing(5)
    v.linBioStats:SetTextColor(0.84, 0.78, 0.66)

    v.linJumpMirrorBtn = C.CreatePillButton(linStageCard, L["★ 去时光试衣镜看当级全身穿搭 >"], 278, 28, function()
        if v._selectedLinItem and AC.OpenLevelSnapshotView then
            AC.OpenLevelSnapshotView(v._selectedLinItem.firstLevel or 1)
        end
    end, true)
    v.linJumpMirrorBtn:SetPoint("BOTTOMLEFT", 14, 14)
    v.linJumpMirrorBtn:SetWidth(278)

    -- ------------------------------------------------------------------------
    -- SUB-VIEW C: 全页 3D 坐骑展馆 (Full 854 x 600 — spacious 4x4 grid + giant 3D pedestal!)
    -- ------------------------------------------------------------------------
    local museumHost = CreateFrame("Frame", nil, v)
    museumHost:SetPoint("TOPLEFT", 0, 0)
    museumHost:SetSize(CONTENT_W, CONTENT_H)
    museumHost:Hide()

    local galCard = C.CreateCard(museumHost, 506, 600, C.COLORS.borderSubtle)
    galCard:SetPoint("TOPLEFT", 0, 0)

    v.galTitle = galCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    v.galTitle:SetPoint("TOPLEFT", 14, -12)
    v.galTitle:SetText(L["藏品图鉴墙 · 亮金已收 / 暗钢未收"])
    v.galTitle:SetTextColor(0.95, 0.80, 0.46)

    v.galCount = galCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.galCount:SetPoint("TOPRIGHT", -14, -13)
    v.galCount:SetTextColor(0.62, 0.56, 0.46)

    local mFilterBtns = {}
    local mfAll  = C.CreatePillButton(galCard, L["全部"],   52, 22, function() mountFilter = "all";     mountPage = 1; v:Refresh() end)
    local mfOwn  = C.CreatePillButton(galCard, L["已收藏"], 64, 22, function() mountFilter = "owned";   mountPage = 1; v:Refresh() end)
    local mfUn   = C.CreatePillButton(galCard, L["未收集"], 64, 22, function() mountFilter = "unowned"; mountPage = 1; v:Refresh() end)
    mFilterBtns.all, mFilterBtns.owned, mFilterBtns.unowned = mfAll, mfOwn, mfUn
    VV.LayoutPillRow({ mfAll, mfOwn, mfUn }, 14, -36, 6)

    v.galPageTxt = galCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.galPageTxt:SetPoint("TOPRIGHT", -76, -41)
    v.galPageTxt:SetTextColor(0.66, 0.60, 0.50)

    local prevP = C.CreatePillButton(galCard, "<", 24, 22, function()
        if mountPage > 1 then mountPage = mountPage - 1; v:Refresh() end
    end)
    prevP:SetPoint("TOPRIGHT", -42, -36)
    local nextP = C.CreatePillButton(galCard, ">", 24, 22, function()
        mountPage = mountPage + 1
        v:Refresh()
    end)
    nextP:SetPoint("TOPRIGHT", -14, -36)

    -- 4 x 4 Spacious Medallion Grid (16 mounts per page! 114 x 122 each!)
    v.mountSlots = {}
    for idx = 1, 16 do
        local col = (idx - 1) % 4
        local row = math.floor((idx - 1) / 4)
        local mb = CreateFrame("Button", nil, galCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        mb:SetSize(114, 122)
        mb:SetPoint("TOPLEFT", 14 + col * 121, -70 - row * 130)
        C.ApplyBox(mb, { 0.08, 0.072, 0.064, 0.94 }, { 0.34, 0.28, 0.20, 0.72 }, 1)

        mb.ico = mb:CreateTexture(nil, "ARTWORK")
        mb.ico:SetSize(56, 56)
        mb.ico:SetPoint("TOP", 0, -14)
        mb.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        mb.name = mb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        mb.name:SetPoint("BOTTOM", 0, 12)
        mb.name:SetWidth(104)
        mb.name:SetJustifyH("CENTER")
        mb.name:SetWordWrap(true)
        mb.name:SetMaxLines(2)

        v.mountSlots[idx] = mb
    end

    local showCard = C.CreateCard(museumHost, 336, 600, C.COLORS.borderGold)
    showCard:SetPoint("TOPLEFT", 518, 0)
    C.ApplyBox(showCard, { 0.055, 0.048, 0.042, 0.98 }, C.COLORS.borderGold, 1)

    local sHalo = showCard:CreateTexture(nil, "BACKGROUND")
    sHalo:SetTexture(Atlas and Atlas.HALO_TEXTURE or "Interface\\Buttons\\WHITE8x8")
    sHalo:SetSize(280, 280)
    sHalo:SetPoint("TOP", 0, -40)
    sHalo:SetVertexColor(0.92, 0.72, 0.30, 0.24)

    v.mountModel = VV.CreateRotatableModel(showCard, 316, 376, "PlayerModel")
    v.mountModel:SetPoint("TOP", 0, -14)

    local sRot = showCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sRot:SetPoint("TOPRIGHT", -12, -10)
    sRot:SetText(L["360° 观赏 · 滚轮缩放"])
    sRot:SetTextColor(0.76, 0.68, 0.52)

    v.mountName = showCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.mountName:SetPoint("TOPLEFT", 14, -400)
    v.mountName:SetWidth(308)
    v.mountName:SetJustifyH("LEFT")
    v.mountName:SetWordWrap(false)
    v.mountName:SetTextColor(0.45, 0.75, 1.0)

    v.mountDesc = showCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.mountDesc:SetPoint("TOPLEFT", 14, -426)
    v.mountDesc:SetWidth(308)
    v.mountDesc:SetJustifyH("LEFT")
    v.mountDesc:SetSpacing(4)
    v.mountDesc:SetTextColor(0.76, 0.70, 0.58)

    v.summonBtn = C.CreatePillButton(showCard, L["★ 一键召唤坐骑"], 308, 30, function()
        if v._selectedMount and v._selectedMount.isCollected and AC.DeepData and AC.DeepData.SummonMount then
            AC.DeepData.SummonMount(v._selectedMount.mountID or v._selectedMount.id)
        else
            AC.Print(L["尚未收藏该坐骑，快去踏上征程收集吧！"])
        end
    end, true)
    v.summonBtn:SetPoint("BOTTOMLEFT", 14, 52)
    v.summonBtn:SetWidth(308)

    v.mountDrillBtn = C.CreatePillButton(showCard, L["全部坐骑来源与分布分析 >"], 308, 28, function()
        if AC.Drill then AC.Drill.Push("mounts", {}, L["坐骑图鉴分析"]) end
    end)
    v.mountDrillBtn:SetPoint("BOTTOMLEFT", 14, 14)
    v.mountDrillBtn:SetWidth(308)

    -- SUB-VIEW E: 独立「自由幻化试衣间」(Full 854 x 600 — lazily constructed on first visit!)
    local studioHost = CreateFrame("Frame", nil, v)
    studioHost:SetPoint("TOPLEFT", 0, 0)
    studioHost:SetSize(CONTENT_W, CONTENT_H)
    studioHost:Hide()

    -- SUB-VIEW D: 百兵衣柜 & 套装雷达 (Full 854 x 600 — lazily constructed on first visit!)
    local classicHost = CreateFrame("Frame", nil, v)
    classicHost:SetPoint("TOPLEFT", 0, 0)
    classicHost:SetSize(CONTENT_W, CONTENT_H)
    classicHost:Hide()

    local function ResetModelBindings(self)
        if self.mirrorModel then self.mirrorModel._unitBound = false; self.mirrorModel._snapSig = nil; self.mirrorModel:Hide() end
        if self.linModel then self.linModel._unitBound = false; self.linModel._shownLinKey = nil; self.linModel:Hide() end
        if self.mountModel then self.mountModel._shownDispId = nil; self.mountModel:Hide() end
        if self.studioView and self.studioView.studioModel then
            self.studioView.studioModel._unitBound = false
            self.studioView.studioModel._appliedSig = nil
            self.studioView.studioModel:Hide()
        end
    end

    v:SetScript("OnHide", function(self)
        StopPlayback()
        ResetModelBindings(self)
        if AC.studioPickerDialog and AC.studioPickerDialog:IsShown() then AC.studioPickerDialog:Hide() end
    end)

    function v:SetSubMode(mode, skipRefresh)
        StopPlayback()
        if mode == "classic" then mode = "wardrobe" end
        if mode == "mounts" then mode = "museum" end
        if mode == "pets_toys" then mode = "collections" end
        if mode ~= "mirror" and mode ~= "studio" and mode ~= "lineage" and mode ~= "museum" and mode ~= "wardrobe" and mode ~= "collections" then
            mode = "mirror"
        end
        subMode = mode
        if not skipRefresh then
            self:Refresh()
        end
    end

    function v:OpenAtLevel(targetLv)
        StopPlayback()
        subMode = "mirror"
        if AC.SetSubTabState then AC.SetSubTabState("armory", "mirror") end
        selectedSnapLv = tonumber(targetLv) or selectedSnapLv
        self:Refresh()
    end

    function v:Refresh(isHeartbeat)
        local isClassicHost = (subMode == "wardrobe" or subMode == "collections")
        mirrorHost:SetShown(subMode == "mirror")
        studioHost:SetShown(subMode == "studio")
        lineageHost:SetShown(subMode == "lineage")
        museumHost:SetShown(subMode == "museum")
        classicHost:SetShown(isClassicHost)

        if subMode ~= "mirror" and self.mirrorModel then
            self.mirrorModel._unitBound = false; self.mirrorModel._snapSig = nil; self.mirrorModel:Hide()
        end
        if subMode ~= "studio" then
            if self.studioView and self.studioView.studioModel then
                self.studioView.studioModel._unitBound = false
                self.studioView.studioModel._appliedSig = nil
                self.studioView.studioModel:Hide()
            end
            if AC.studioPickerDialog and AC.studioPickerDialog:IsShown() then AC.studioPickerDialog:Hide() end
        end
        if subMode ~= "lineage" and self.linModel then
            self.linModel._unitBound = false; self.linModel._shownLinKey = nil; self.linModel:Hide()
        end
        if subMode ~= "museum" and self.mountModel then
            self.mountModel._shownDispId = nil; self.mountModel:Hide()
        end

        if subMode == "studio" then
            if not self.studioView and VV.BuildOutfitStudioView then
                self.studioView = VV.BuildOutfitStudioView(studioHost, ctx)
            end
            if self.studioView and self.studioView.Refresh then self.studioView:Refresh(isHeartbeat) end
            return
        end

        local charKey = ctx.getCharKey()
        local db, isLive = AC.Analytics.GetCharacterDB(charKey)

        if subMode == "wardrobe" or subMode == "collections" then
            if not self.legacyView and type(legacyFallbackBuilder) == "function" then
                self.legacyView = legacyFallbackBuilder(classicHost)
            end
            if self.legacyView and self.legacyView.SetViewMode then
                self.legacyView:SetViewMode(subMode == "collections" and "collections" or "wardrobe")
            end
            if self.legacyView and self.legacyView.Refresh then self.legacyView:Refresh() end
            return
        end

        if subMode == "mirror" then
            -- If current level live snapshot previously had 0 avgIlvl (pre-fix), silently refresh it once!
            if isLive and Snap and Snap.Capture then
                local curLv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 1)
                local existingCur = db and db.levelSnapshots and db.levelSnapshots[curLv]
                if not existingCur or ((existingCur.slotCount or 0) > 0 and (existingCur.avgIlvl or 0) == 0) then
                    Snap.Capture(curLv, "ilvl_heal", false)
                end
            end

            local snap, levels, snapMap = Snap.GetSnapshot(charKey, selectedSnapLv)
            self._snapLevels = levels or {}
            if snap then selectedSnapLv = snap.level end

            ClearPool(self.beadPool)
            local displayLvs = {}
            if #self._snapLevels <= 10 then
                for _, lv in ipairs(self._snapLevels) do table.insert(displayLvs, lv) end
            else
                local picked = {}
                local function addLv(lv)
                    if lv and not picked[lv] then picked[lv] = true; table.insert(displayLvs, lv) end
                end
                addLv(self._snapLevels[1])
                addLv(selectedSnapLv)
                addLv(self._snapLevels[#self._snapLevels])
                local step = math.max(1, math.floor(#self._snapLevels / 8))
                for i = 1, #self._snapLevels, step do
                    if #displayLvs >= 10 then break end
                    addLv(self._snapLevels[i])
                end
                table.sort(displayLvs)
            end

            local nBeads = math.max(1, #displayLvs)
            for i, lv in ipairs(displayLvs) do
                local bb = self.beadPool[i]
                if not bb then
                    bb = CreateFrame("Button", nil, scrub, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    bb:SetSize(58, 22)
                    bb.lbl = bb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    bb.lbl:SetPoint("CENTER", 0, 0)
                    self.beadPool[i] = bb
                end
                local bx = (nBeads == 1) and 427 or (44 + (i - 1) * (766 / (nBeads - 1)))
                bb:ClearAllPoints()
                bb:SetPoint("CENTER", scrub, "BOTTOMLEFT", bx, 19)
                local isSel = (lv == selectedSnapLv)
                local sObj = snapMap[lv]
                if isSel then
                    C.ApplyBox(bb, { 0.82, 0.62, 0.22, 1.0 }, { 1.0, 0.92, 0.64, 1.0 }, 1)
                    bb.lbl:SetText("★ Lv." .. tostring(lv))
                    bb.lbl:SetTextColor(0.08, 0.06, 0.03)
                else
                    C.ApplyBox(bb, { 0.13, 0.11, 0.08, 0.96 }, { 0.56, 0.44, 0.24, 0.85 }, 1)
                    bb.lbl:SetText("Lv." .. tostring(lv))
                    bb.lbl:SetTextColor(sObj and sObj.source == "backfill" and 0.66 or 0.92,
                        sObj and sObj.source == "backfill" and 0.62 or 0.82,
                        sObj and sObj.source == "backfill" and 0.54 or 0.56)
                end
                local targetLv = lv
                bb:SetScript("OnClick", function()
                    StopPlayback()
                    selectedSnapLv = targetLv
                    v:Refresh()
                end)
                bb:Show()
            end

            if not snap then
                self.scrubMeta:SetText(L["暂无等级快照 — 点击右上角「立即抓拍本级」定格此刻全身行头"])
                self.mirrorModel:Hide()
                return
            end

            local diff = Snap.GetDiff(charKey, snap.level, nil)
            local liveSnap = isLive and snapMap[self._snapLevels[#self._snapLevels]] or nil
            local liveDiff = (compareWithLive and liveSnap and liveSnap.level ~= snap.level)
                and Snap.GetDiff(charKey, snap.level, liveSnap.level) or nil

            self.scrubMeta:SetText(string.format(L["定格 |cFFFAE0A0Lv.%d|r · 拍摄于 %s（%s）· 累计 %s · 已存档 %d 级"],
                snap.level, FormatShortDate(snap.ts), snap.zone or L["艾泽拉斯"], AC.FormatPlayTime(snap.playedSec or 0), #self._snapLevels))
            self.pdHeader:SetText(string.format(L["Lv.%d 全身装备与 3D 实时试穿（%d 件）"], snap.level, snap.slotCount or 0))
            self.pdIlvlBadge:SetText(string.format(L["装等 %.1f"], snap.avgIlvl or 0))
            self.mirrorLvTag:SetText(string.format("%s · Lv.%d", (db and db.meta and db.meta.name) or "", snap.level))
            self.mirrorSourceNote:SetText(snap.source == "backfill"
                and L["* 由历史换装履历回溯（新升级将自动完整抓拍 19 槽）"]
                or L["100% 原装实时定格快照（支持 Shift-点击发链接）"])

            for _, def in ipairs(Snap.ALL_SLOTS) do
                local btn = self.mirrorSlots[def.id]
                if btn then
                    local item = snap.slots and snap.slots[def.id]
                    local ch = diff.changedBySlot and diff.changedBySlot[def.id]
                    local hlDiff = (liveDiff and liveDiff.changedBySlot and liveDiff.changedBySlot[def.id] ~= nil) or false
                    local hint = nil
                    if ch then
                        hint = ch.oldItem
                            and string.format(L["本阶段换装：自【%s】升级而来"], ch.oldItem.name or "")
                            or L["本阶段新佩戴装备"]
                    end
                    btn:SetSlotItem(def.id, L[def.short or def.name], item, ch ~= nil, hint, hlDiff)
                end
            end

            self.mirrorModel:Show()
            Snap.ApplyToDressUpModel(self.mirrorModel, snap, isLive)

            self.sliceTitle:SetText(diff.prevLevel and string.format(L["Lv.%d 定格档案（vs Lv.%d）"], snap.level, diff.prevLevel) or string.format(L["Lv.%d 定格档案"], snap.level))
            local ilvlStr = string.format("%.1f", snap.avgIlvl or 0)
            if (diff.ilvlDelta or 0) > 0 then ilvlStr = ilvlStr .. string.format(" |cFF5CE892+%.1f|r", diff.ilvlDelta) end
            local hpStr = (snap.maxHp or 0) > 0 and tostring(snap.maxHp) or "--"
            if (diff.hpDelta or 0) > 0 then hpStr = hpStr .. string.format(" |cFF5CE892+%d|r", diff.hpDelta) end
            local qc = snap.qualityCounts or {}
            local qParts = {}
            if (qc[5] or 0) > 0 then table.insert(qParts, string.format("|cFFFF8000%d橙|r", qc[5])) end
            if (qc[4] or 0) > 0 then table.insert(qParts, string.format("|cFFA335EE%d紫|r", qc[4])) end
            if (qc[3] or 0) > 0 then table.insert(qParts, string.format("|cFF4DA6FF%d蓝|r", qc[3])) end
            if (qc[2] or 0) > 0 then table.insert(qParts, string.format("|cFF3CE678%d绿|r", qc[2])) end
            self.sliceBoxes[1]:SetText(ilvlStr)
            self.sliceBoxes[2]:SetText(hpStr)
            self.sliceBoxes[3]:SetText((snap.goldCopper or 0) > 0 and AC.FormatMoney(snap.goldCopper) or "--")
            self.sliceBoxes[4]:SetText(#qParts > 0 and table.concat(qParts, " ") or L["成长中"])

            self.diffMeta:SetText(string.format(L["变更 %d 件"], #(diff.changes or {})))
            self.diffLiveBtn:SetActive(compareWithLive)
            ClearPool(self.diffPool)
            local dy = 0
            if #(diff.changes or {}) == 0 then
                local row = self.diffPool[1]
                if not row then
                    row = CreateFrame("Frame", nil, self.diffScroll.content)
                    row:SetSize(256, 54)
                    row.txt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.txt:SetPoint("TOPLEFT", 4, -6)
                    row.txt:SetWidth(248)
                    row.txt:SetJustifyH("LEFT")
                    row.txt:SetSpacing(3)
                    row.txt:SetTextColor(0.64, 0.58, 0.49)
                    self.diffPool[1] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, 0)
                row.txt:SetText(diff.prevLevel
                    and L["与上一存档等级相比无同槽换装变更（下次升级将自动对比全部 19 槽）"]
                    or L["这是最早定格的里程碑快照，升级后将自动对比每级焕新换装！"])
                row:Show()
                dy = 58
            else
                for idx, ch in ipairs(diff.changes) do
                    local row = self.diffPool[idx]
                    if not row then
                        row = CreateFrame("Frame", nil, self.diffScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                        row:SetSize(258, 42)
                        C.ApplyBox(row, { 0.065, 0.058, 0.050, 0.92 }, { 0.24, 0.50, 0.48, 0.65 }, 1)
                        row.top = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        row.top:SetPoint("TOPLEFT", 8, -5)
                        row.top:SetWidth(242)
                        row.top:SetJustifyH("LEFT")
                        row.top:SetWordWrap(false)
                        row.bot = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        row.bot:SetPoint("TOPLEFT", 8, -22)
                        row.bot:SetWidth(242)
                        row.bot:SetJustifyH("LEFT")
                        row.bot:SetWordWrap(false)
                        self.diffPool[idx] = row
                    end
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", 0, -dy)
                    local _, _, _, qHex = AC.Armory.GetQualityColor(ch.newItem and ch.newItem.quality or 1)
                    row.top:SetText(string.format("|cFF968A76[%s]|r %s%s|r", ch.slotName, qHex, ch.newItem and ch.newItem.name or ""))
                    row.bot:SetText(ch.oldItem and (L["旧："] .. (ch.oldItem.name or "")) or L["旧：空槽位"])
                    row.bot:SetTextColor(0.56, 0.52, 0.46)
                    row:Show()
                    dy = dy + 46
                end
            end
            self.diffScroll:SetContentHeight(math.max(10, dy))
            return
        end

        -- --------------------------------------------------------------------
        -- SUB-VIEW B: 全新独立整页「武器与装备进化谱系」(Full 854 x 600!)
        -- --------------------------------------------------------------------
        if subMode == "lineage" then
            for sid, sb in pairs(linSlotBtns) do sb:SetActive(lineageSlotId == sid) end
            local reqSlot = (lineageSlotId and lineageSlotId ~= 0) and lineageSlotId or nil
            local lin = (AC.DeepData and AC.DeepData.GetSlotLineage and AC.DeepData.GetSlotLineage(charKey, reqSlot))
                or { slotName = L["主手武器"], items = {}, totalGenerations = 0, minIlvl = 0, maxIlvl = 0, totalKills = 0, totalSec = 0 }
            local items = lin.items or {}

            -- 4 Hero KPI Summary Cards
            self.linKpis[1].val:SetText(string.format(L["%d 代神兵更迭"], lin.totalGenerations or #items))
            self.linKpis[1].sub:SetText(string.format(L["累计征战 %s · 斩敌 %d"], AC.FormatPlayTime(lin.totalSec or 0), lin.totalKills or 0))

            if (lin.maxIlvl or 0) > 0 then
                self.linKpis[2].val:SetText(string.format("iLvl %d -> %d", lin.minIlvl or 0, lin.maxIlvl or 0))
                local jump = math.max(0, (lin.maxIlvl or 0) - (lin.minIlvl or 0))
                self.linKpis[2].sub:SetText(jump > 0 and string.format(L["累计装等跨越 +%d"], jump) or L["当前为该栏位起点装等"])
            else
                self.linKpis[2].val:SetText(L["持续记录中"])
                self.linKpis[2].sub:SetText(L["换装升级后自动计算装等跃升"])
            end

            if lin.heirloomItem then
                local hr, hg, hb = AC.Armory.GetQualityColor(lin.heirloomItem.quality or 1)
                self.linKpis[3].val:SetText(lin.heirloomItem.name or "")
                self.linKpis[3].val:SetTextColor(hr, hg, hb)
                self.linKpis[3].sub:SetText(string.format(L["陪伴 %s · 击杀 %d 敌"], AC.FormatPlayTime(lin.heirloomItem.wornSec or 0), lin.heirloomItem.killsWith or 0))
            else
                self.linKpis[3].val:SetText("--")
                self.linKpis[3].val:SetTextColor(0.68, 0.62, 0.52)
                self.linKpis[3].sub:SetText(L["暂未产生传家之宝"])
            end

            if lin.currentItem then
                local cr, cg, cb = AC.Armory.GetQualityColor(lin.currentItem.quality or 1)
                self.linKpis[4].val:SetText(lin.currentItem.name or "")
                self.linKpis[4].val:SetTextColor(cr, cg, cb)
                self.linKpis[4].sub:SetText(string.format("Lv.%d+ · %s", lin.currentItem.firstLevel or 1,
                    (lin.currentItem.itemLevel or 0) > 0 and ("iLvl " .. tostring(lin.currentItem.itemLevel)) or (lin.currentItem.slotName or "")))
            else
                self.linKpis[4].val:SetText("--")
                self.linKpis[4].val:SetTextColor(0.68, 0.62, 0.52)
                self.linKpis[4].sub:SetText(L["该栏位当前空置"])
            end

            self.linTitle:SetText(string.format(L["%s · Lv.1 -> Lv.60 全程进化谱系（%d 代）"], lin.slotName or L["主手武器"], #items))

            -- Determine selected item for 3D weapon pedestal
            local sel = nil
            if selectedLineageItemId then
                for _, it in ipairs(items) do
                    if it.itemId == selectedLineageItemId then sel = it; break end
                end
            end
            if not sel then
                sel = lin.currentItem or items[#items]
                selectedLineageItemId = sel and sel.itemId or nil
            end
            self._selectedLinItem = sel

            ClearPool(self.linCardPool)
            if self.linEmpty then self.linEmpty:Hide() end

            local ly = 0
            if #items == 0 then
                if not self.linEmpty then
                    local ef = CreateFrame("Frame", nil, self.linScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    ef:SetSize(496, 120)
                    C.ApplyBox(ef, { 0.068, 0.060, 0.050, 0.94 }, { 0.42, 0.34, 0.22, 0.65 }, 1)
                    ef.t1 = ef:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    ef.t1:SetPoint("TOP", 0, -28)
                    ef.t1:SetTextColor(0.95, 0.80, 0.46)
                    ef.t2 = ef:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    ef.t2:SetPoint("TOP", 0, -54)
                    ef.t2:SetWidth(452)
                    ef.t2:SetJustifyH("CENTER")
                    ef.t2:SetSpacing(4)
                    ef.t2:SetTextColor(0.72, 0.66, 0.56)
                    self.linEmpty = ef
                end
                self.linEmpty:ClearAllPoints()
                self.linEmpty:SetPoint("TOPLEFT", 0, -10)
                self.linEmpty.t1:SetText(string.format(L["暂未记录「%s」换装履历"], lin.slotName or L["主手武器"]))
                self.linEmpty.t2:SetText(L["每次装备新武器或升级自动抓拍快照后，你一路走来的历代神兵都会按年代在此串联成卷。\n点击顶部栏位标签可浏览其他部位，或切至「全部神兵」俯瞰全身进化史。"])
                self.linEmpty:Show()
                ly = 140
            else
                for idx, it in ipairs(items) do
                    local card = self.linCardPool[idx]
                    if not card then
                        card = CreateFrame("Button", nil, self.linScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                        card:SetSize(498, 70)
                        card:RegisterForClicks("LeftButtonUp")

                        -- Vertical timeline spine + generation orb on left (0..38)
                        card.spineTop = card:CreateTexture(nil, "BACKGROUND")
                        card.spineTop:SetSize(2, 35)
                        card.spineTop:SetPoint("TOP", card, "TOPLEFT", 18, 0)
                        card.spineTop:SetColorTexture(0.66, 0.52, 0.26, 0.68)

                        card.spineBot = card:CreateTexture(nil, "BACKGROUND")
                        card.spineBot:SetSize(2, 42)
                        card.spineBot:SetPoint("BOTTOM", card, "BOTTOMLEFT", 18, -8)
                        card.spineBot:SetColorTexture(0.66, 0.52, 0.26, 0.68)

                        card.orb = card:CreateTexture(nil, "ARTWORK")
                        card.orb:SetTexture(Atlas and Atlas.WAX_TEXTURE or "Interface\\Buttons\\WHITE8x8")
                        card.orb:SetSize(28, 28)
                        card.orb:SetPoint("LEFT", 4, 0)

                        card.genTxt = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        card.genTxt:SetPoint("CENTER", card.orb, "CENTER", 0, 0)

                        -- Inner framed weapon card (38..498 = 460px wide!)
                        card.box = CreateFrame("Frame", nil, card, BackdropTemplateMixin and "BackdropTemplate" or nil)
                        card.box:SetPoint("TOPLEFT", 38, 0)
                        card.box:SetSize(460, 68)

                        card.ico = card.box:CreateTexture(nil, "ARTWORK")
                        card.ico:SetSize(44, 44)
                        card.ico:SetPoint("LEFT", 10, 0)
                        card.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)

                        card.name = card.box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                        card.name:SetPoint("TOPLEFT", 64, -9)
                        card.name:SetWidth(270)
                        card.name:SetJustifyH("LEFT")
                        card.name:SetWordWrap(false)

                        card.badge = card.box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        card.badge:SetPoint("TOPRIGHT", -10, -10)

                        card.meta = card.box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        card.meta:SetPoint("TOPLEFT", 64, -29)
                        card.meta:SetWidth(384)
                        card.meta:SetJustifyH("LEFT")
                        card.meta:SetWordWrap(false)
                        card.meta:SetTextColor(0.82, 0.76, 0.64)

                        card.foot = card.box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        card.foot:SetPoint("BOTTOMLEFT", 64, 9)
                        card.foot:SetWidth(384)
                        card.foot:SetJustifyH("LEFT")
                        card.foot:SetWordWrap(false)
                        card.foot:SetTextColor(0.56, 0.86, 0.82)

                        self.linCardPool[idx] = card
                    end

                    card:ClearAllPoints()
                    card:SetPoint("TOPLEFT", 0, -ly)
                    card.spineTop:SetShown(idx > 1)
                    card.spineBot:SetShown(idx < #items)

                    local qr, qg, qb = AC.Armory.GetQualityColor(it.quality or 1)
                    local isSel = (sel and sel.itemId == it.itemId)
                    card.orb:SetVertexColor(it.isEquipped and 0.96 or (isSel and 0.34 or qr),
                        it.isEquipped and 0.78 or (isSel and 0.86 or qg),
                        it.isEquipped and 0.28 or (isSel and 0.82 or qb), 0.96)
                    card.genTxt:SetText("#" .. tostring(it.generation or idx))
                    card.genTxt:SetTextColor(0.08, 0.06, 0.03)

                    if isSel then
                        C.ApplyBox(card.box, { 0.14, 0.115, 0.075, 0.98 }, { 1.0, 0.88, 0.50, 1.0 }, 1)
                    elseif it.isEquipped then
                        C.ApplyBox(card.box, { 0.10, 0.092, 0.068, 0.96 }, { 0.92, 0.74, 0.32, 0.90 }, 1)
                    else
                        C.ApplyBox(card.box, { 0.070, 0.062, 0.052, 0.94 }, { qr * 0.75, qg * 0.75, qb * 0.75, 0.62 }, 1)
                    end

                    card.ico:SetTexture(it.icon or "Interface\\Icons\\INV_Sword_04")
                    card.name:SetText(it.name or "")
                    card.name:SetTextColor(qr, qg, qb)

                    if it.isEquipped then
                        card.badge:SetText("|cFFF8D264★ " .. L["当前佩戴"] .. "|r")
                    elseif it.isHeirloom then
                        card.badge:SetText("|cFF68EB9A★ " .. L["一生挚爱"] .. "|r")
                    elseif (it.ilvlDelta or 0) > 0 then
                        card.badge:SetText(string.format("|cFF5CE892+%d iLvl|r", it.ilvlDelta))
                    else
                        card.badge:SetText("|cFF8A8070" .. (it.slotName or "") .. "|r")
                    end

                    local lvSpan = (it.lastLevel and it.lastLevel > (it.firstLevel or 1))
                        and string.format("Lv.%d -> Lv.%d", it.firstLevel or 1, it.lastLevel)
                        or string.format("Lv.%d", it.firstLevel or 1)
                    local ilvlTxt = (it.itemLevel or 0) > 0 and string.format("iLvl %d", it.itemLevel) or L["经典装备"]
                    local slotPrefix = (not reqSlot and it.slotName and it.slotName ~= "") and ("[" .. it.slotName .. "] ") or ""
                    card.meta:SetText(string.format("%s%s · %s · %s", slotPrefix, lvSpan, ilvlTxt,
                        (it.originZone and it.originZone ~= "") and it.originZone or L["艾泽拉斯"]))

                    local wornStr = AC.FormatPlayTime(it.wornSec or 0)
                    card.foot:SetText(string.format(L["陪伴 %s · 击杀 %d 敌 · 初见 %s"],
                        wornStr, it.killsWith or 0, FormatShortDate(it.firstSeenAt)))

                    local itRef = it
                    card:SetScript("OnClick", function()
                        if IsShiftKeyDown and IsShiftKeyDown() and itRef.link and itRef.link ~= "" and ChatEdit_InsertLink then
                            ChatEdit_InsertLink(itRef.link)
                            return
                        end
                        selectedLineageItemId = itRef.itemId
                        v:Refresh()
                    end)
                    card:SetScript("OnEnter", function(self)
                        if GameTooltip then
                            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                            if itRef.link and itRef.link ~= "" then
                                pcall(GameTooltip.SetHyperlink, GameTooltip, itRef.link)
                                GameTooltip:AddLine(" ")
                            else
                                GameTooltip:SetText(itRef.name or "", qr, qg, qb)
                            end
                            GameTooltip:AddLine(string.format(L["第 %d 代服役 · %s · 陪伴 %s · 击杀 %d 敌"],
                                itRef.generation or idx, lvSpan, wornStr, itRef.killsWith or 0), 0.56, 0.90, 0.86)
                            GameTooltip:AddLine(L["左键在右侧 3D 手持试穿 · Shift-点击发送聊天链接"], 0.96, 0.84, 0.48)
                            GameTooltip:Show()
                        end
                    end)
                    card:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
                    card:Show()
                    ly = ly + 78
                end
            end
            self.linScroll:SetContentHeight(math.max(10, ly))

            -- Right Live 3D Weapon Showcase & Biography
            if sel then
                local sr, sg, sb = AC.Armory.GetQualityColor(sel.quality or 1)
                self.linBioName:SetText(sel.name or "")
                self.linBioName:SetTextColor(sr, sg, sb)
                local roleBadge = sel.isEquipped and L["当前佩戴中"] or (sel.isHeirloom and L["陪伴最久传家宝"] or string.format(L["第 %d 代服役"], sel.generation or 1))
                self.linBioSub:SetText(string.format("%s · %s · Lv.%d%s",
                    sel.slotName or lin.slotName or L["主手武器"], roleBadge, sel.firstLevel or 1,
                    (sel.lastLevel and sel.lastLevel > (sel.firstLevel or 1)) and ("-" .. tostring(sel.lastLevel)) or ""))

                local bioLines = {
                    string.format(L["装等规格：%s%s"],
                        (sel.itemLevel or 0) > 0 and ("iLvl " .. tostring(sel.itemLevel)) or L["待查询"],
                        (sel.ilvlDelta or 0) > 0 and string.format(L["（较上代 +%d）"], sel.ilvlDelta) or ""),
                    string.format(L["陪伴时长：%s · 并肩斩敌 %d 次"], AC.FormatPlayTime(sel.wornSec or 0), sel.killsWith or 0),
                    string.format(L["初遇坐标：%s · %s"], (sel.originZone and sel.originZone ~= "") and sel.originZone or L["艾泽拉斯"], FormatShortDate(sel.firstSeenAt)),
                    L["提示：悬停左侧任意武器卡片可看暴雪原生属性 Tooltip"],
                }
                self.linBioStats:SetText(table.concat(bioLines, "\n"))
                self.linJumpMirrorBtn:Show()

                self.linModel:Show()
                local linKey = tostring(charKey or "") .. ":" .. tostring(sel.itemId or 0)
                if self.linModel._shownLinKey ~= linKey or not self.linModel._unitBound then
                    self.linModel._shownLinKey = linKey
                    if isLive and type(self.linModel.SetUnit) == "function" and not self.linModel._unitBound then
                        pcall(self.linModel.SetUnit, self.linModel, "player")
                        self.linModel._unitBound = true
                        self.linModel:ResetCamera(0.35, 1.0)
                    end
                    if type(self.linModel.TryOn) == "function" then
                        local arg = (sel.link and sel.link ~= "") and sel.link or sel.itemId
                        if arg then pcall(self.linModel.TryOn, self.linModel, arg) end
                    end
                end
            else
                self.linModel:Hide()
                self.linBioName:SetText(L["神兵展台虚位以待"])
                self.linBioName:SetTextColor(0.86, 0.78, 0.62)
                self.linBioSub:SetText(L["装备武器后即可在此 3D 试穿与回溯"])
                self.linBioStats:SetText(L["每当你更换一把更好的主手、盾牌或远程武器，ForeverTale 都会自动记录它的陪伴时长、斩敌数与装等跃升。"])
                self.linJumpMirrorBtn:Hide()
            end
            return
        end

        -- --------------------------------------------------------------------
        -- SUB-VIEW C: 全页 3D 坐骑展馆 (4x4 = 16 mounts per page + giant 3D pedestal!)
        -- --------------------------------------------------------------------
        for k, fb in pairs(mFilterBtns) do fb:SetActive(mountFilter == k) end

        local mData = (AC.DeepData and AC.DeepData.GetMountsDeep and AC.DeepData.GetMountsDeep(false)) or { items = {}, collected = 0, total = 0 }
        local filtered = {}
        for _, m in ipairs(mData.items or {}) do
            if mountFilter == "all"
                or (mountFilter == "owned" and m.isCollected)
                or (mountFilter == "unowned" and not m.isCollected) then
                table.insert(filtered, m)
            end
        end
        if #filtered == 0 and db and db.serverProfile and db.serverProfile.collections and db.serverProfile.collections.mounts then
            for _, mi in ipairs(db.serverProfile.collections.mounts.items or {}) do
                table.insert(filtered, {
                    id = mi.id, mountID = mi.id, name = mi.name, icon = mi.icon, isCollected = true,
                    sourceText = L["已收藏坐骑"], creatureDisplayID = 0,
                })
            end
        end

        self.galCount:SetText(string.format(L["%d / %d 坐骑"], mData.collected or 0, mData.total or #filtered))
        local maxPages = math.max(1, math.ceil(#filtered / 16))
        if mountPage > maxPages then mountPage = maxPages end
        self.galPageTxt:SetText(string.format("%d / %d", mountPage, maxPages))

        local selMount = nil
        for _, m in ipairs(filtered) do
            if (m.mountID or m.id) == selectedMountId then selMount = m; break end
        end
        if not selMount and filtered[1] then
            selMount = filtered[1]
            selectedMountId = selMount.mountID or selMount.id
        end

        local startIdx = (mountPage - 1) * 16
        for i = 1, 16 do
            local mb = self.mountSlots[i]
            local m = filtered[startIdx + i]
            if m then
                mb.ico:SetTexture(m.icon or "Interface\\Icons\\Ability_Mount_RidingHorse")
                if type(mb.ico.SetDesaturated) == "function" then
                    mb.ico:SetDesaturated(not m.isCollected)
                end
                mb.ico:SetAlpha(m.isCollected and 1.0 or 0.42)
                mb.name:SetText(m.name or "")
                local mid = m.mountID or m.id
                local isSel = (selMount and mid == (selMount.mountID or selMount.id))
                if isSel then
                    mb:SetBackdropBorderColor(1.0, 0.90, 0.56, 1.0)
                    mb:SetBackdropColor(0.24, 0.18, 0.08, 0.96)
                    mb.name:SetTextColor(1.0, 0.93, 0.72)
                elseif m.isCollected then
                    mb:SetBackdropBorderColor(0.86, 0.68, 0.30, 0.88)
                    mb:SetBackdropColor(0.14, 0.11, 0.07, 0.94)
                    mb.name:SetTextColor(0.95, 0.86, 0.64)
                else
                    mb:SetBackdropBorderColor(0.28, 0.25, 0.20, 0.60)
                    mb:SetBackdropColor(0.06, 0.055, 0.048, 0.86)
                    mb.name:SetTextColor(0.50, 0.46, 0.40)
                end
                mb:SetScript("OnClick", function()
                    selectedMountId = mid
                    v:Refresh()
                end)
                mb:Show()
            else
                mb:Hide()
            end
        end

        self._selectedMount = selMount
        if selMount then
            self.mountName:SetText(selMount.name or "")
            self.mountName:SetTextColor(selMount.isCollected and 0.46 or 0.62, selMount.isCollected and 0.78 or 0.58, selMount.isCollected and 1.0 or 0.52)
            local src = (selMount.sourceText and selMount.sourceText ~= "") and selMount.sourceText or (selMount.sourceKey or L["艾泽拉斯坐骑藏品"])
            self.mountDesc:SetText(string.format("%s\n%s", selMount.isCollected and L["状态：|cFF74EB9B已收藏|r"] or L["状态：|cFF9E927E未收藏|r"], src))
            self.summonBtn:SetShown(selMount.isCollected == true)

            local dispId = selMount.creatureDisplayID or 0
            if dispId == 0 and C_MountJournal and type(C_MountJournal.GetMountInfoExtraByID) == "function" then
                local okE, cDisp = pcall(C_MountJournal.GetMountInfoExtraByID, selMount.mountID or selMount.id)
                if okE and type(cDisp) == "number" then dispId = cDisp end
            end
            if dispId > 0 and type(self.mountModel.SetDisplayInfo) == "function" then
                self.mountModel:Show()
                if self.mountModel._shownDispId ~= dispId then
                    self.mountModel._shownDispId = dispId
                    pcall(self.mountModel.SetDisplayInfo, self.mountModel, dispId)
                    self.mountModel:ResetCamera(0.45, 1.0)
                end
            else
                self.mountModel._shownDispId = nil
                self.mountModel:Hide()
            end
        else
            self.mountModel:Hide()
            self.mountName:SetText(L["暂无可展示坐骑"])
            self.mountDesc:SetText(L["收集坐骑后即可在此 360° 3D 观赏并一键召唤"])
            self.summonBtn:Hide()
        end
    end

    return v
end

-- ============================================================================
-- MODAL: 印章进阶档案（点击任意印章展开 I -> V 阶完整进化阶梯 + 佩戴/晒公会）
