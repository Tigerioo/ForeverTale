-- ForeverTale: Spacious 1080x660 Living 3D Codex Shell & 2-Level Collapsible Accordion Sidebar
-- Build-Once + Refresh-In-Place architecture — zero frame leaks, zero missing glyphs, zero clutter.

local _, AT = ...
local L = AT.L

local UI = {}
AT.UI = UI

local mainFrame = nil
local chapterBuilders = {}
local chapterPanels = {}
local drillBuilders = {}
local drillPanels = {}
local navButtons = {}
local subNavButtons = {}
local charDropdown = nil
local notePopup = nil
local grudgePopup = nil
local pinPopup = nil
local textInputPopup = nil

UI.CHECK_TEX = "Interface\\RaidFrame\\ReadyCheck-Ready"
UI.CHECK_ICON = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12:0:0|t"
UI.CROSS_TEX = "Interface\\RaidFrame\\ReadyCheck-NotReady"

-- 7 Chapters with 2-Level Collapsible Sub-Pages (all sub-tabs live cleanly in left accordion!)
UI.NAV_ITEMS = {
    { key = "overview", icon = "★", label = L["行者小传"], subs = nil },
    {
        key = "season", icon = "◆", label = L["赛季征途"], defaultSub = "mplus",
        subs = {
            { key = "mplus",  label = "大秘境轨迹" },
            { key = "raid",   label = "团本与地下堡" },
            { key = "pvp",    label = "评级 PvP" },
            { key = "allies", label = "故人重逢录" },
        },
    },
    {
        key = "vault", icon = "◆", label = L["低保与金簿"], defaultSub = "vault_main",
        subs = {
            { key = "vault_main",  label = "宝库与现金流" },
            { key = "gold_ledger", label = "金币收支流水", drill = "gold_ledger" },
            { key = "gold_wealth", label = "生涯财富总账", drill = "gold_ledger", drillParams = { mode = "wealth" } },
        },
    },
    {
        key = "wonders", icon = "★", label = L["藏品与怨念"], defaultSub = "hub",
        subs = {
            { key = "hub",            label = "藏品与怨念" },
            { key = "studio",         label = "3D 幻化试衣间" },
            { key = "museum",         label = "3D 坐骑展馆" },
            { key = "mirror",         label = "装等时光镜" },
            { key = "transmog_radar", label = "套装差件雷达", drill = "transmog" },
        },
    },
    {
        key = "life", icon = "◆", label = L["艾泽浮生录"], defaultSub = "stamps",
        subs = {
            { key = "stamps",       label = "五阶火漆印章" },
            { key = "renown_life",  label = "名望与作息" },
            { key = "encyclopedia", label = "生涯趣味百科", drill = "life_stats" },
        },
    },
    {
        key = "explore", icon = "◎", label = L["探索与成就"], defaultSub = "atlas",
        subs = {
            { key = "atlas",       label = "实景热力地图" },
            { key = "achieve_hub", label = "探索雷达与成就" },
            { key = "honors",      label = "荣誉墙与头衔", drill = "explore_honors" },
        },
    },
    { key = "warband", icon = "◆", label = L["战团族谱"], tag = "warband", subs = nil },
}

local NAV_BY_KEY = {}
for _, item in ipairs(UI.NAV_ITEMS) do
    NAV_BY_KEY[item.key] = item
end

function UI.RegisterChapter(key, builderFn)
    chapterBuilders[key] = builderFn
end

function UI.RegisterDrilldown(key, builderFn)
    drillBuilders[key] = builderFn
end

-- Unified Breadcrumb Top Bar for Level-2 / Level-3 Drilldown Views (matches parent width: 702 x 32)
function UI.CreateBreadcrumbBar(parent, onBack)
    local Charts = AT.Charts
    local barW = (parent and parent.GetWidth and parent:GetWidth()) or 702
    if barW < 500 or barW > 854 then barW = 702 end
    local bar = Charts.CreateCard(parent, barW, 32, Charts.COLORS.borderGold)
    bar:SetPoint("TOPLEFT", 0, 0)
    bar:SetBackdropColor(0.13, 0.10, 0.06, 0.96)

    bar.backBtn = Charts.CreatePillButton(bar, "< 返回", 62, 22, function()
        if onBack then onBack() else UI.CloseDrilldown() end
    end, true)
    bar.backBtn:SetPoint("LEFT", 6, 0)

    bar.path = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    bar.path:SetPoint("LEFT", bar.backBtn, "RIGHT", 10, 0)
    bar.path:SetWidth(math.max(280, barW - 360))
    bar.path:SetJustifyH("LEFT")
    bar.path:SetWordWrap(false)
    bar.path:SetTextColor(0.96, 0.82, 0.46)

    bar.right = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.right:SetPoint("RIGHT", -10, 0)
    bar.right:SetWidth(272)
    bar.right:SetJustifyH("RIGHT")
    bar.right:SetWordWrap(false)
    bar.right:SetTextColor(0.45, 0.89, 0.85)

    function bar:SetBreadcrumb(parentName, pageName, rightStr)
        self.path:SetText(string.format("|cFF9C8F78%s  >  |r%s", parentName or "", pageName or ""))
        self.right:SetText(rightStr or "")
    end
    return bar
end

-- Clean Top Status Strip inside a chapter (854 x 32)
function UI.CreateTopStrip(parent)
    local Charts = AT.Charts
    local bar = Charts.CreateCard(parent, 854, 32, Charts.COLORS.borderGold)
    bar:SetPoint("TOPLEFT", 0, 0)

    bar.left = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    bar.left:SetPoint("LEFT", 12, 0)
    bar.left:SetWidth(300)
    bar.left:SetJustifyH("LEFT")
    bar.left:SetWordWrap(false)
    bar.left:SetTextColor(0.96, 0.80, 0.42)

    bar.mid = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    bar.mid:SetPoint("CENTER", 8, 0)
    bar.mid:SetWidth(270)
    bar.mid:SetJustifyH("CENTER")
    bar.mid:SetWordWrap(false)
    bar.mid:SetTextColor(0.45, 0.89, 0.85)

    bar.right = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    bar.right:SetPoint("RIGHT", -12, 0)
    bar.right:SetWidth(250)
    bar.right:SetJustifyH("RIGHT")
    bar.right:SetWordWrap(false)
    bar.right:SetTextColor(0.45, 0.90, 0.61)

    function bar:SetTexts(l, m, r)
        self.left:SetText(l or "")
        self.mid:SetText(m or "")
        self.right:SetText(r or "")
    end
    return bar
end

-- Clean Card Header (title + optional right-side subtle hint)
function UI.AddCardHeader(card, titleText, rightText)
    local hdr = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hdr:SetPoint("TOPLEFT", 10, -8)
    hdr:SetText(titleText or "")
    hdr:SetTextColor(0.94, 0.80, 0.48)
    card.hdrTitle = hdr
    if rightText and rightText ~= "" then
        local hint = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hint:SetPoint("TOPRIGHT", -10, -9)
        hint:SetText(rightText)
        hint:SetTextColor(0.60, 0.54, 0.46)
        card.hdrRight = hint
    end
    return hdr
end

-- ============================================================================
-- Unified Native Tooltips, Chat Linking & Dressing Room Engine (Retail 12.0)
-- ============================================================================

function UI.ShowSimpleTooltip(owner, title, lines, anchor)
    if not GameTooltip or not owner then return end
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    if title and title ~= "" then
        GameTooltip:AddLine(title, 0.96, 0.82, 0.44)
    end
    for _, ln in ipairs(lines or {}) do
        if type(ln) == "table" then
            GameTooltip:AddLine(ln[1] or "", ln[2] or 0.88, ln[3] or 0.84, ln[4] or 0.76, true)
        elseif type(ln) == "string" then
            GameTooltip:AddLine(ln, 0.88, 0.84, 0.76, true)
        end
    end
    GameTooltip:Show()
end

function UI.ShowItemTooltip(owner, itemLink, itemID, extraLines, anchor)
    if not GameTooltip or not owner then return end
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    local shown = false
    if type(itemLink) == "string" and itemLink:find("item:", 1, true) then
        shown = pcall(GameTooltip.SetHyperlink, GameTooltip, itemLink)
    end
    if not shown and type(itemID) == "number" and itemID > 0 then
        if C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
            pcall(C_Item.RequestLoadItemDataByID, itemID)
        end
        if type(GameTooltip.SetItemByID) == "function" then
            shown = pcall(GameTooltip.SetItemByID, GameTooltip, itemID)
        end
        if not shown then
            pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. tostring(itemID))
            shown = true
        end
    end
    if extraLines and #extraLines > 0 then
        if shown then GameTooltip:AddLine(" ") end
        for _, ln in ipairs(extraLines) do
            if type(ln) == "table" then
                GameTooltip:AddLine(ln[1] or "", ln[2] or 0.88, ln[3] or 0.84, ln[4] or 0.76, true)
            elseif type(ln) == "string" then
                GameTooltip:AddLine(ln, 0.88, 0.84, 0.76, true)
            end
        end
    end
    GameTooltip:Show()
end

function UI.ShowSpellTooltip(owner, spellID, extraLines, anchor)
    if not GameTooltip or not owner then return end
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    local shown = false
    if type(spellID) == "number" and spellID > 0 then
        if type(GameTooltip.SetSpellByID) == "function" then
            shown = pcall(GameTooltip.SetSpellByID, GameTooltip, spellID)
        elseif type(GameTooltip.SetHyperlink) == "function" then
            shown = pcall(GameTooltip.SetHyperlink, GameTooltip, "spell:" .. tostring(spellID))
        end
    end
    if extraLines and #extraLines > 0 then
        if shown then GameTooltip:AddLine(" ") end
        for _, ln in ipairs(extraLines) do
            if type(ln) == "table" then
                GameTooltip:AddLine(ln[1] or "", ln[2] or 0.88, ln[3] or 0.84, ln[4] or 0.76, true)
            elseif type(ln) == "string" then
                GameTooltip:AddLine(ln, 0.88, 0.84, 0.76, true)
            end
        end
    end
    GameTooltip:Show()
end

function UI.ShowAchievementTooltip(owner, achID, extraLines, anchor)
    if not GameTooltip or not owner then return end
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    local shown = false
    if type(achID) == "number" and achID > 0 then
        local link = type(GetAchievementLink) == "function" and AT.SafeString(AT.SafeCall(GetAchievementLink, achID), "") or ""
        if link ~= "" then
            shown = pcall(GameTooltip.SetHyperlink, GameTooltip, link)
        end
    end
    if extraLines and #extraLines > 0 then
        if shown then GameTooltip:AddLine(" ") end
        for _, ln in ipairs(extraLines) do
            if type(ln) == "table" then
                GameTooltip:AddLine(ln[1] or "", ln[2] or 0.88, ln[3] or 0.84, ln[4] or 0.76, true)
            elseif type(ln) == "string" then
                GameTooltip:AddLine(ln, 0.88, 0.84, 0.76, true)
            end
        end
    end
    GameTooltip:Show()
end

function UI.LinkItem(itemLink, itemID)
    local link = type(itemLink) == "string" and itemLink or ""
    if link == "" and type(itemID) == "number" and itemID > 0 then
        if C_Item and type(C_Item.GetItemInfo) == "function" then
            local _, l = AT.SafeCall(C_Item.GetItemInfo, itemID)
            link = AT.SafeString(l, "")
        elseif type(GetItemInfo) == "function" then
            local _, l = AT.SafeCall(GetItemInfo, itemID)
            link = AT.SafeString(l, "")
        end
    end
    if link ~= "" and type(ChatEdit_InsertLink) == "function" then
        pcall(ChatEdit_InsertLink, link)
        return true
    end
    return false
end

local function BringDressUpToFront()
    if DressUpFrame then
        if DressUpFrame.Show and not DressUpFrame:IsShown() then
            if type(ShowUIPanel) == "function" then
                pcall(ShowUIPanel, DressUpFrame)
            else
                pcall(DressUpFrame.Show, DressUpFrame)
            end
        end
        if DressUpFrame.Raise then
            pcall(DressUpFrame.Raise, DressUpFrame)
        end
    end
end

local function TryOnActor(actor, sourceID, itemLink, itemID)
    if not actor or type(actor.TryOn) ~= "function" then return false end
    local function TryOne(arg)
        local ok, res = pcall(actor.TryOn, actor, arg)
        if not ok then return false end
        return (res == nil) or (res == 0) or (res == true)
    end
    if type(sourceID) == "number" and sourceID > 0 and TryOne(sourceID) then return true end
    if type(itemLink) == "string" and itemLink:find("item:", 1, true) and TryOne(itemLink) then return true end
    if type(itemID) == "number" and itemID > 0 and TryOne("item:" .. tostring(itemID)) then return true end
    return false
end

local function OpenDressUpWindow(fallbackLink, fallbackItemID, fallbackSourceID)
    if type(DressUpFrame_Show) == "function" and DressUpFrame then
        pcall(DressUpFrame_Show, DressUpFrame)
    end
    if not (DressUpFrame and DressUpFrame.IsShown and DressUpFrame:IsShown()) then
        if type(fallbackLink) == "string" and fallbackLink:find("item:", 1, true) and type(DressUpItemLink) == "function" then
            pcall(DressUpItemLink, fallbackLink)
        elseif type(fallbackItemID) == "number" and fallbackItemID > 0 and type(DressUpItemLink) == "function" then
            pcall(DressUpItemLink, "item:" .. tostring(fallbackItemID))
        elseif type(fallbackSourceID) == "number" and fallbackSourceID > 0 and type(DressUpVisual) == "function" then
            pcall(DressUpVisual, fallbackSourceID)
        end
    end
    BringDressUpToFront()
end

function UI.PreviewAppearance(sourceID, itemLink, itemID)
    OpenDressUpWindow(itemLink, itemID, sourceID)
    local function ApplySingle()
        local actor = DressUpFrame and DressUpFrame.ModelScene and DressUpFrame.ModelScene.GetPlayerActor
            and select(2, pcall(DressUpFrame.ModelScene.GetPlayerActor, DressUpFrame.ModelScene))
        if actor then
            TryOnActor(actor, sourceID, itemLink, itemID)
        elseif type(itemLink) == "string" and itemLink:find("item:", 1, true) and type(DressUpItemLink) == "function" then
            pcall(DressUpItemLink, itemLink)
        elseif type(itemID) == "number" and itemID > 0 and type(DressUpItemLink) == "function" then
            pcall(DressUpItemLink, "item:" .. tostring(itemID))
        elseif type(sourceID) == "number" and sourceID > 0 and type(DressUpVisual) == "function" then
            pcall(DressUpVisual, sourceID)
        end
        BringDressUpToFront()
    end
    ApplySingle()
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0.15, ApplySingle)
    end
end

function UI.PreviewTransmogSet(setID, slots)
    if not slots or #slots == 0 then return false end
    local first = slots[1]
    OpenDressUpWindow(first and first.itemLink, first and first.itemID, first and first.sourceID)

    local function ApplyAllPieces()
        local actor = DressUpFrame and DressUpFrame.ModelScene and DressUpFrame.ModelScene.GetPlayerActor
            and select(2, pcall(DressUpFrame.ModelScene.GetPlayerActor, DressUpFrame.ModelScene))
        if actor then
            if type(actor.Undress) == "function" then pcall(actor.Undress, actor) end
            for _, sl in ipairs(slots) do
                TryOnActor(actor, sl.sourceID, sl.itemLink, sl.itemID)
            end
        else
            for _, sl in ipairs(slots) do
                if sl.itemLink and sl.itemLink:find("item:", 1, true) and type(DressUpItemLink) == "function" then
                    pcall(DressUpItemLink, sl.itemLink)
                elseif sl.itemID and sl.itemID > 0 and type(DressUpItemLink) == "function" then
                    pcall(DressUpItemLink, "item:" .. tostring(sl.itemID))
                elseif sl.sourceID and sl.sourceID > 0 and type(DressUpVisual) == "function" then
                    pcall(DressUpVisual, sl.sourceID)
                end
            end
        end
        BringDressUpToFront()
    end

    ApplyAllPieces()
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0.25, ApplyAllPieces)
    end
    return true
end

function UI.PreviewMount(mountID)
    if not mountID or mountID <= 0 then return false end
    if type(DressUpMount) == "function" then
        pcall(DressUpMount, mountID)
        BringDressUpToFront()
        return true
    end
    return false
end

function UI.MakeClickable(frame, onClick, defaultBorder, tipTitle, tipLines)
    if not frame then return end
    local bd = defaultBorder or AT.Charts.COLORS.borderSubtle
    frame:EnableMouse(true)
    frame:SetScript("OnEnter", function(s)
        if s.SetBackdropBorderColor then
            s:SetBackdropBorderColor(0.95, 0.78, 0.36, 1)
        end
        if s._tipTitle or tipTitle then
            UI.ShowSimpleTooltip(s, s._tipTitle or tipTitle, s._tipLines or tipLines, "ANCHOR_TOP")
        end
    end)
    frame:SetScript("OnLeave", function(s)
        if s.SetBackdropBorderColor then
            local b = s._restBorder or bd
            s:SetBackdropBorderColor(b[1], b[2], b[3], b[4] or 0.85)
        end
        if GameTooltip then GameTooltip:Hide() end
    end)
    frame:SetScript("OnMouseUp", function(s, btn)
        if btn == "LeftButton" and onClick then
            onClick(s)
        end
    end)
end

-- ============================================================================
-- Popups: Text Input, Quick Note, Add Grudge Target, Pin Achievement ID
-- ============================================================================

local function CreateInputBox(parent, w, h)
    local eb = CreateFrame("EditBox", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    eb:SetSize(w, h)
    eb:SetAutoFocus(false)
    eb:SetFontObject(ChatFontNormal or GameFontHighlight)
    eb:SetTextInsets(8, 8, 4, 4)
    AT.Charts.ApplyBox(eb, { 0.08, 0.07, 0.06, 0.98 }, AT.Charts.COLORS.borderGold, 1)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return eb
end

function UI.ShowTextInputPopup(titleText, initialText, onSubmit)
    if not textInputPopup then
        local Charts = AT.Charts
        local p = CreateFrame("Frame", "ForeverTaleTextInputPopup", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        p:SetSize(390, 134)
        p:SetPoint("CENTER", 0, 60)
        p:SetFrameStrata("FULLSCREEN_DIALOG")
        p:EnableMouse(true)
        Charts.ApplyBox(p, Charts.COLORS.panelBg, Charts.COLORS.borderBright, 2)
        Charts.AddGoldCorners(p, 10, 2)

        p.title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        p.title:SetPoint("TOPLEFT", 14, -12)
        p.title:SetTextColor(0.96, 0.82, 0.46)

        local eb = CreateInputBox(p, 362, 28)
        eb:SetPoint("TOPLEFT", 14, -44)
        eb:SetMaxLetters(100)
        eb:SetScript("OnEscapePressed", function(s) s:ClearFocus(); p:Hide() end)
        p.eb = eb

        local function Submit()
            if p._onSubmit and p._onSubmit(eb:GetText() or "") == false then return end
            p:Hide()
            UI.RefreshIfVisible()
        end
        eb:SetScript("OnEnterPressed", Submit)

        local okBtn = Charts.CreatePillButton(p, "保存", 82, 26, Submit, true)
        okBtn:SetPoint("BOTTOMRIGHT", -90, 14)
        local cBtn = Charts.CreatePillButton(p, "取消", 68, 26, function() p:Hide() end)
        cBtn:SetPoint("BOTTOMRIGHT", -14, 14)
        textInputPopup = p
    end
    textInputPopup.title:SetJustifyH("LEFT")
    AT.VisualViews.FitLine(textInputPopup.title, titleText or "编辑备注", 362, 22)
    textInputPopup._onSubmit = onSubmit
    textInputPopup.eb:SetText(initialText or "")
    textInputPopup:Show()
    textInputPopup.eb:SetFocus()
end

local function ParseDropInteger(text, allowZero)
    if text == "" then return 0 end
    if #text > 9 or not text:match("^%d+$") then return nil end
    local n = tonumber(text)
    if n > 0 or allowZero then return n end
end

function UI.ShowInitialCountPopup(target)
    UI.ShowTextInputPopup("追踪前总次数（与官方历史取较大值）", tostring(target.initialCount or 0), function(text)
        local initial = ParseDropInteger(text:match("^%s*(.-)%s*$"), true)
        if not initial then AT.Print("请填写不超过 9 位的非负整数。"); return false end
        target.initialCount = initial
        AT.ScheduleRefresh()
    end)
end

function UI.ShowDropRatePopup(target)
    local initial = target.dropRate and string.format("%.10f", target.dropRate):gsub("0+$", ""):gsub("%.$", "") or ""
    UI.ShowTextInputPopup("单次掉率（%）· 例 0.5 或 1/200 · 留空清除", initial, function(text)
        local rate, err = AT.Grudge.ParseRate(text)
        if err then AT.Print(err); return false end
        target.dropRate = rate
        AT.ScheduleRefresh()
    end)
end

function UI.ShowNotePopup()
    if not notePopup then
        local Charts = AT.Charts
        local p = CreateFrame("Frame", "ForeverTaleNotePopup", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        p:SetSize(400, 142)
        p:SetPoint("CENTER", 0, 60)
        p:SetFrameStrata("FULLSCREEN_DIALOG")
        p:SetMovable(true)
        p:EnableMouse(true)
        p:RegisterForDrag("LeftButton")
        p:SetScript("OnDragStart", p.StartMoving)
        p:SetScript("OnDragStop", p.StopMovingOrSizing)
        Charts.ApplyBox(p, Charts.COLORS.panelBg, Charts.COLORS.borderBright, 2)
        Charts.AddGoldCorners(p, 10, 2)

        local t = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        t:SetPoint("TOPLEFT", 14, -12)
        t:SetText("◆ 写一条旅途随笔")
        t:SetTextColor(0.96, 0.82, 0.46)

        local eb = CreateInputBox(p, 372, 32)
        eb:SetPoint("TOPLEFT", 14, -44)
        eb:SetMaxLetters(140)
        p.editBox = eb

        local function Submit()
            local txt = eb:GetText() or ""
            if AT.AddNote(txt) then
                AT.Print("已记录随笔：" .. txt)
                eb:SetText("")
                p:Hide()
                UI.RefreshIfVisible()
            end
        end
        eb:SetScript("OnEnterPressed", Submit)

        local okBtn = Charts.CreatePillButton(p, "保存", 86, 26, Submit, true)
        okBtn:SetPoint("BOTTOMRIGHT", -90, 14)
        local cancelBtn = Charts.CreatePillButton(p, "取消", 68, 26, function() p:Hide() end)
        cancelBtn:SetPoint("BOTTOMRIGHT", -14, 14)
        notePopup = p
    end
    notePopup.editBox:SetText("")
    notePopup:Show()
    notePopup.editBox:SetFocus()
end

function UI.ShowGrudgePopup()
    if not grudgePopup then
        local Charts = AT.Charts
        local p = CreateFrame("Frame", "ForeverTaleGrudgePopup", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        local extra = math.max(0, math.ceil(#AT.Grudge.PRESETS / 2) - 4) * 29
        p:SetSize(516, 532 + extra)
        p:SetPoint("CENTER", 0, 40)
        p:SetFrameStrata("FULLSCREEN_DIALOG")
        p:SetMovable(true)
        p:EnableMouse(true)
        p:RegisterForDrag("LeftButton")
        p:SetScript("OnDragStart", p.StartMoving)
        p:SetScript("OnDragStop", p.StopMovingOrSizing)
        Charts.ApplyBox(p, Charts.COLORS.panelBg, Charts.COLORS.borderBright, 2)
        Charts.AddGoldCorners(p, 10, 2)

        local t = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        t:SetPoint("TOPLEFT", 14, -12)
        t:SetText("★ 新增稀有掉落追踪")
        t:SetTextColor(0.96, 0.82, 0.46)

        p:SetClampedToScreen(true)
        local function label(text, x, y)
            local fs = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            fs:SetPoint("TOPLEFT", x, -y)
            fs:SetTextColor(0.86, 0.78, 0.62)
            fs:SetText(text)
            return fs
        end

        label("常见坐骑 · 点击直接追踪", 14, 38)
        local function Error(message)
            p.status:SetTextColor(1, 0.49, 0.36)
            p.status:SetText(message)
        end
        local function Add(spec)
            local target, created = AT.Grudge.AddTarget(spec)
            if not target then return Error(created or "请填写掉落名称或物品 ID。") end
            AT.state.revealGrudgeID = target.id
            AT.Print((created and "已添加追踪 · " or "账本已有该目标 · ") .. target.name)
            p:Hide()
            UI.RefreshIfVisible()
        end

        for i, preset in ipairs(AT.Grudge.PRESETS) do
            local btn = Charts.CreatePillButton(p, preset.name, 238, 24, function() Add(preset) end)
            AT.VisualViews.FitLine(btn.label, preset.name, 228, 17)
            btn:SetPoint("TOPLEFT", 14 + (i - 1) % 2 * 250, -56 - math.floor((i - 1) / 2) * 29)
        end

        label("自定义目标", 14, 187 + extra)
        p.kindButtons = {}
        function p:SelectKind(kind)
            self.kind = kind
            for key, btn in pairs(self.kindButtons) do btn:SetActive(key == kind) end
        end
        for i, pair in ipairs({ {"mount", "坐骑"}, {"pet", "宠物"}, {"toy", "玩具"}, {"item", "物品"} }) do
            local key = pair[1]
            local btn = Charts.CreatePillButton(p, pair[2], 90, 25, function() p:SelectKind(key) end)
            btn:SetPoint("TOPLEFT", 118 + (i - 1) * 98, -181 - extra)
            p.kindButtons[key] = btn
        end

        p.fields = {}
        local function field(title, x, y, width, limit)
            y = y + extra
            local prompt = label(title, x, y)
            prompt:SetJustifyH("LEFT")
            AT.VisualViews.FitLine(prompt, title, width, 16)
            local eb = CreateInputBox(p, width, 25)
            eb:SetPoint("TOPLEFT", x, -y - 18)
            eb:SetMaxLetters(limit)
            table.insert(p.fields, eb)
            return eb
        end
        p.ebName = field("掉落名称或物品链接", 14, 218, 238, 512)
        p.ebItem = field("物品 ID 或链接 · 用于识别本人获得", 264, 218, 238, 512)
        p.ebInst = field("副本名称（选填）", 14, 274, 238, 80)
        p.ebBoss = field("首领全名（有首领 ID 可省略）", 264, 274, 238, 80)
        p.ebEncounter = field("首领 ID（Encounter）", 14, 330, 164, 12)
        p.ebDifficulty = field("副本难度 ID", 190, 330, 112, 12)
        p.ebNPC = field("或填 NPC ID · 拾取计次", 314, 330, 188, 12)
        p.ebRate = field("单次掉率（%）· 例 0.5 或 1/200", 14, 386, 238, 24)
        p.ebInitial = field("已有总次数（与官方历史取较大值）", 264, 386, 238, 12)

        p.status = label("", 14, 444 + extra)
        p.status:SetWidth(488)
        p.status:SetJustifyH("LEFT")
        local function value(box)
            return (box:GetText() or ""):match("^%s*(.-)%s*$")
        end
        local function Submit()
            local name, item = value(p.ebName), value(p.ebItem)
            local fromName = name:match("|Hitem:(%d+)")
            local fromItem = item:match("|Hitem:(%d+)")
            local itemID = ParseDropInteger(fromItem or (item == "" and fromName) or item)
            if not itemID then return Error("请填写正整数物品 ID，或粘贴物品链接。") end
            if fromName and tonumber(fromName) ~= itemID then return Error("名称里的物品链接与物品 ID 不一致。") end
            if fromName then name = name:match("|h%[(.-)%]|h") or "" end
            if name == "" and fromItem then name = item:match("|h%[(.-)%]|h") or "" end
            if name == "" and itemID > 0 then
                name = AT.SafeString(AT.SafeCall(C_Item and C_Item.GetItemNameByID, itemID), "物品 #" .. itemID)
            end
            if name == "" then return Error("请填写掉落名称或物品 ID。") end
            if name:find("|", 1, true) then return Error("请填写纯文字名称或单个物品链接。") end
            local encounter = ParseDropInteger(value(p.ebEncounter))
            local difficulty = ParseDropInteger(value(p.ebDifficulty))
            local npc = ParseDropInteger(value(p.ebNPC))
            if not encounter or not difficulty or not npc then return Error("首领、难度和 NPC 的 ID 请填写正整数，或留空。") end
            local boss = value(p.ebBoss)
            if difficulty > 0 and encounter == 0 and boss == "" then return Error("指定难度时还需要填写首领全名或首领 ID。") end
            local initial = ParseDropInteger(value(p.ebInitial), true)
            if not initial then return Error("已有总次数请填写非负整数，或留空。") end
            Add({
                name = name, kind = p.kind, itemID = itemID, instance = value(p.ebInst), boss = boss,
                encounterID = encounter, difficultyID = difficulty, npcID = npc,
                dropRate = value(p.ebRate), initialCount = initial,
            })
        end
        for i, eb in ipairs(p.fields) do
            eb:SetScript("OnEnterPressed", Submit)
            eb:SetScript("OnTabPressed", function() p.fields[i % #p.fields + 1]:SetFocus() end)
        end
        p.btnAdd = Charts.CreatePillButton(p, "添加追踪", 100, 26, Submit, true)
        p.btnAdd:SetPoint("BOTTOMRIGHT", -94, 14)
        local closeBtn = Charts.CreatePillButton(p, "取消", 68, 26, function() p:Hide() end)
        closeBtn:SetPoint("BOTTOMRIGHT", -14, 14)
        grudgePopup = p
    end
    for _, eb in ipairs(grudgePopup.fields) do eb:SetText("") end
    grudgePopup:SelectKind("item")
    grudgePopup.status:SetTextColor(0.72, 0.82, 0.80)
    grudgePopup.status:SetText("常见坐骑自动匹配来源。其他目标请填写首领或 NPC 拾取来源，留空时需手动补记。")
    grudgePopup:Show()
end

function UI.ShowPinAchievementPopup()
    if not pinPopup then
        local Charts = AT.Charts
        local p = CreateFrame("Frame", "ForeverTalePinAchPopup", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        p:SetSize(360, 134)
        p:SetPoint("CENTER", 0, 60)
        p:SetFrameStrata("FULLSCREEN_DIALOG")
        p:EnableMouse(true)
        Charts.ApplyBox(p, Charts.COLORS.panelBg, Charts.COLORS.borderBright, 2)
        Charts.AddGoldCorners(p, 10, 2)

        local t = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        t:SetPoint("TOPLEFT", 14, -12)
        t:SetText("◎ 输入要钉选的成就 ID")
        t:SetTextColor(0.96, 0.82, 0.46)

        local eb = CreateInputBox(p, 332, 28)
        eb:SetPoint("TOPLEFT", 14, -44)
        p.eb = eb

        local function DoPin()
            local id = tonumber((eb:GetText() or ""):match("(%d+)"))
            if id and AT.Life and AT.Life.PinAchievement(id) then
                AT.Print("已钉选成就 #" .. tostring(id))
                eb:SetText("")
                p:Hide()
                UI.RefreshIfVisible()
            else
                AT.Print("未找到该成就 ID。")
            end
        end
        eb:SetScript("OnEnterPressed", DoPin)

        local okBtn = Charts.CreatePillButton(p, "钉选", 82, 26, DoPin, true)
        okBtn:SetPoint("BOTTOMRIGHT", -90, 14)
        local cBtn = Charts.CreatePillButton(p, "取消", 68, 26, function() p:Hide() end)
        cBtn:SetPoint("BOTTOMRIGHT", -14, 14)
        pinPopup = p
    end
    pinPopup.eb:SetText("")
    pinPopup:Show()
    pinPopup.eb:SetFocus()
end

-- ============================================================================
-- Character Switcher Dropdown & 2-Level Accordion Layout Engine
-- ============================================================================

local function ToggleCharDropdown(anchor)
    local roster = AT.Warband and AT.Warband.GetRoster() or {}
    if #roster <= 1 then return end
    if charDropdown and charDropdown:IsShown() then
        charDropdown:Hide()
        return
    end
    local Charts = AT.Charts
    if not charDropdown then
        local dd = CreateFrame("Frame", "ForeverTaleCharDropdown", mainFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
        dd:SetWidth(206)
        dd:SetFrameStrata("DIALOG")
        dd:EnableMouse(true)
        Charts.ApplyBox(dd, Charts.COLORS.panelBg, Charts.COLORS.borderGold, 1)
        dd.rows = {}
        charDropdown = dd
    end
    charDropdown:ClearAllPoints()
    charDropdown:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
    local maxShow = math.min(10, #roster)
    charDropdown:SetHeight(maxShow * 30 + 10)
    for i = 1, maxShow do
        local ch = roster[i]
        local row = charDropdown.rows[i]
        if not row then
            row = CreateFrame("Button", nil, charDropdown, BackdropTemplateMixin and "BackdropTemplate" or nil)
            row:SetSize(194, 26)
            Charts.ApplyBox(row, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)
            row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.name:SetPoint("LEFT", 8, 0)
            row.name:SetWidth(116)
            row.name:SetJustifyH("LEFT")
            row.name:SetWordWrap(false)
            row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.meta:SetPoint("RIGHT", -8, 0)
            row.meta:SetTextColor(0.62, 0.56, 0.48)
            charDropdown.rows[i] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 6, -5 - (i - 1) * 30)
        local cc = AT.GetClassColor(ch.classFile)
        row.name:SetText((ch.isCurrent and "★ " or "") .. (ch.name or ""))
        row.name:SetTextColor(cc[1], cc[2], cc[3])
        row.meta:SetText(string.format("Lv.%d · %d", ch.level or 1, ch.ilvl or 0))
        local isSel = (ch.charKey == AT.state.selectedCharKey)
        row:SetBackdropBorderColor(isSel and 0.95 or 0.30, isSel and 0.78 or 0.25, isSel and 0.36 or 0.18, 0.90)
        row:SetScript("OnClick", function()
            AT.state.selectedCharKey = ch.charKey
            charDropdown:Hide()
            UI.Refresh()
        end)
        row:Show()
    end
    for i = maxShow + 1, #charDropdown.rows do
        charDropdown.rows[i]:Hide()
    end
    charDropdown:Show()
end

local function ReflowSidebarAccordion()
    local activeTab = AT.state.activeTab or "overview"
    local activeSub = AT.state.activeSubTab and AT.state.activeSubTab[activeTab]
    local activeDrill = AT.state.drilldown and AT.state.drilldown.key

    local y = -132
    for _, item in ipairs(UI.NAV_ITEMS) do
        local btn = navButtons[item.key]
        if btn then
            local active = (item.key == activeTab)
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", 10, y)
            if active then
                btn:SetBackdropColor(0.21, 0.15, 0.08, 0.96)
                btn:SetBackdropBorderColor(0.89, 0.68, 0.28, 0.92)
                btn.lbl:SetTextColor(1.0, 0.94, 0.77)
                btn.bar:Show()
                if btn.arrow then btn.arrow:SetText("▼"); btn.arrow:SetTextColor(0.95, 0.78, 0.36) end
            else
                btn:SetBackdropColor(0.06, 0.05, 0.04, 0.0)
                btn:SetBackdropBorderColor(0, 0, 0, 0)
                btn.lbl:SetTextColor(0.75, 0.69, 0.59)
                btn.bar:Hide()
                if btn.arrow then btn.arrow:SetText(">"); btn.arrow:SetTextColor(0.50, 0.45, 0.38) end
            end
            y = y - 34

            local subs = subNavButtons[item.key]
            if subs then
                for _, sb in ipairs(subs) do
                    if active then
                        sb:ClearAllPoints()
                        sb:SetPoint("TOPLEFT", 20, y)
                        local isSubActive = (sb._drill and activeDrill == sb._drill) or ((not activeDrill) and activeSub == sb._subKey)
                        if isSubActive then
                            sb:SetBackdropColor(0.16, 0.12, 0.07, 0.94)
                            sb:SetBackdropBorderColor(0.84, 0.66, 0.30, 0.85)
                            sb.lbl:SetTextColor(0.98, 0.88, 0.56)
                            sb.dot:SetTextColor(0.98, 0.82, 0.38)
                        else
                            sb:SetBackdropColor(0.05, 0.045, 0.04, 0.0)
                            sb:SetBackdropBorderColor(0, 0, 0, 0)
                            sb.lbl:SetTextColor(0.68, 0.63, 0.54)
                            sb.dot:SetTextColor(0.45, 0.40, 0.34)
                        end
                        sb:Show()
                        y = y - 24
                    else
                        sb:Hide()
                    end
                end
            end
        end
    end
end

-- ============================================================================
-- Main Window Construction (1080 x 660 — 204px Sidebar + 854 x 600 Canvas)
-- ============================================================================

function UI.Build()
    if mainFrame then return mainFrame end
    local Charts = AT.Charts

    local f = CreateFrame("Frame", "ForeverTaleMainFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(1080, 660)
    if AT.root and type(AT.root.uiPos) == "table" and AT.root.uiPos.point then
        f:SetPoint(AT.root.uiPos.point, UIParent, AT.root.uiPos.relPoint or AT.root.uiPos.point, AT.root.uiPos.x or 0, AT.root.uiPos.y or 10)
    else
        f:SetPoint("CENTER", 0, 10)
    end
    f:SetFrameStrata("MEDIUM")
    if f.SetToplevel then f:SetToplevel(true) end
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local pt, _, relPt, x, y = self:GetPoint(1)
        if AT.root and pt then
            AT.root.uiPos = { point = pt, relPoint = relPt or pt, x = math.floor((x or 0) + 0.5), y = math.floor((y or 0) + 0.5) }
        end
    end)
    f:Hide()
    Charts.ApplyBox(f, Charts.COLORS.panelBg, Charts.COLORS.borderGold, 2)
    Charts.AddGoldCorners(f, 14, 2)

    if UISpecialFrames then
        table.insert(UISpecialFrames, "ForeverTaleMainFrame")
    end

    -- Left Sidebar (204 px)
    local sb = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    sb:SetPoint("TOPLEFT", 2, -2)
    sb:SetPoint("BOTTOMLEFT", 2, 2)
    sb:SetWidth(204)
    Charts.ApplyBox(sb, Charts.COLORS.sidebarBg, Charts.COLORS.borderSubtle, 1)

    -- Brand Header + Clickable Version & Changelog Link
    local logo = sb:CreateTexture(nil, "ARTWORK")
    logo:SetSize(38, 38)
    logo:SetPoint("TOPLEFT", 12, -12)
    logo:SetTexture(AT.LOGO_TEXTURE)

    local brand = sb:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    brand:SetPoint("TOPLEFT", logo, "TOPRIGHT", 9, -1)
    brand:SetWidth(136)
    brand:SetJustifyH("LEFT")
    brand:SetWordWrap(false)
    brand:SetText("ForeverTale")
    brand:SetTextColor(0.96, 0.82, 0.48)

    local brandSub = sb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    brandSub:SetPoint("TOPLEFT", brand, "BOTTOMLEFT", 0, -2)
    brandSub:SetWidth(136)
    brandSub:SetJustifyH("LEFT")
    brandSub:SetWordWrap(false)
    brandSub:SetText(L["艾泽拉斯永恒手账"])
    brandSub:SetTextColor(0.64, 0.58, 0.48)

    local verBtn = CreateFrame("Button", nil, sb)
    verBtn:SetSize(136, 14)
    verBtn:SetPoint("TOPLEFT", brandSub, "BOTTOMLEFT", 0, -2)
    verBtn.txt = verBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    verBtn.txt:SetPoint("LEFT", 0, 0)
    verBtn.txt:SetText(string.format("v%s  ·  更新日志 >", AT.VERSION))
    verBtn.txt:SetTextColor(0.48, 0.88, 0.84)
    verBtn:SetScript("OnClick", function()
        if AT.Changelog and AT.Changelog.ShowHistory then AT.Changelog.ShowHistory() end
    end)
    verBtn:SetScript("OnEnter", function(s) s.txt:SetTextColor(1.0, 0.88, 0.46) end)
    verBtn:SetScript("OnLeave", function(s) s.txt:SetTextColor(0.48, 0.88, 0.84) end)

    -- Character Switcher Box
    local cbox = CreateFrame("Button", nil, sb, BackdropTemplateMixin and "BackdropTemplate" or nil)
    cbox:SetSize(184, 54)
    cbox:SetPoint("TOPLEFT", 10, -68)
    Charts.ApplyBox(cbox, { 0.09, 0.075, 0.06, 0.96 }, Charts.COLORS.borderSubtle, 1)
    cbox:SetScript("OnClick", function(s) ToggleCharDropdown(s) end)

    f.charName = cbox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.charName:SetPoint("TOPLEFT", 9, -7)
    f.charName:SetWidth(166)
    f.charName:SetJustifyH("LEFT")
    f.charName:SetWordWrap(false)

    f.charMeta1 = cbox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.charMeta1:SetPoint("TOPLEFT", f.charName, "BOTTOMLEFT", 0, -2)
    f.charMeta1:SetWidth(166)
    f.charMeta1:SetJustifyH("LEFT")
    f.charMeta1:SetWordWrap(false)
    f.charMeta1:SetTextColor(0.70, 0.63, 0.52)

    f.charMeta2 = cbox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.charMeta2:SetPoint("TOPLEFT", f.charMeta1, "BOTTOMLEFT", 0, -2)
    f.charMeta2:SetWidth(166)
    f.charMeta2:SetJustifyH("LEFT")
    f.charMeta2:SetWordWrap(false)
    f.charMeta2:SetTextColor(0.45, 0.89, 0.85)

    -- 2-Level Collapsible Accordion Navigation Buttons
    for _, item in ipairs(UI.NAV_ITEMS) do
        local btn = CreateFrame("Button", nil, sb, BackdropTemplateMixin and "BackdropTemplate" or nil)
        btn:SetSize(184, 30)
        Charts.ApplyBox(btn, { 0.06, 0.05, 0.04, 0.0 }, { 0, 0, 0, 0 }, 1)

        btn.bar = btn:CreateTexture(nil, "OVERLAY")
        btn.bar:SetPoint("LEFT", 0, 0)
        btn.bar:SetSize(3, 22)
        btn.bar:SetColorTexture(0.95, 0.78, 0.38, 1)
        btn.bar:Hide()

        btn.ico = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        btn.ico:SetPoint("LEFT", 10, 0)
        btn.ico:SetText(item.icon)
        btn.ico:SetTextColor(0.84, 0.66, 0.30)

        btn.lbl = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        btn.lbl:SetPoint("LEFT", 28, 0)
        btn.lbl:SetText(item.label)
        btn.lbl:SetTextColor(0.75, 0.69, 0.59)

        if item.subs and #item.subs > 0 then
            btn.arrow = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            btn.arrow:SetPoint("RIGHT", -8, 0)
            btn.arrow:SetText(">")
            btn.arrow:SetTextColor(0.50, 0.45, 0.38)
        elseif item.tag == "warband" then
            local badge = Charts.CreateCard(btn, 40, 16, Charts.COLORS.borderTeal)
            badge:SetPoint("RIGHT", -6, 0)
            badge:SetBackdropColor(0.10, 0.30, 0.28, 0.88)
            btn.badgeTxt = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            btn.badgeTxt:SetPoint("CENTER", 0, 0)
            btn.badgeTxt:SetText("1角色")
            btn.badgeTxt:SetTextColor(0.48, 0.94, 0.89)
        end

        btn:SetScript("OnClick", function()
            UI.SelectTab(item.key)
        end)
        navButtons[item.key] = btn

        if item.subs and #item.subs > 0 then
            subNavButtons[item.key] = {}
            for _, sub in ipairs(item.subs) do
                local sbtn = CreateFrame("Button", nil, sb, BackdropTemplateMixin and "BackdropTemplate" or nil)
                sbtn:SetSize(172, 22)
                Charts.ApplyBox(sbtn, { 0.05, 0.045, 0.04, 0.0 }, { 0, 0, 0, 0 }, 1)
                sbtn._subKey = sub.key
                sbtn._drill = sub.drill

                sbtn.dot = sbtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                sbtn.dot:SetPoint("LEFT", 8, 0)
                sbtn.dot:SetText("·")
                sbtn.dot:SetTextColor(0.45, 0.40, 0.34)

                sbtn.lbl = sbtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                sbtn.lbl:SetPoint("LEFT", 20, 0)
                sbtn.lbl:SetText(sub.label)
                sbtn.lbl:SetTextColor(0.68, 0.63, 0.54)

                sbtn:SetScript("OnClick", function()
                    if sub.drill then
                        AT.state.activeTab = item.key
                        AT.state.activeSubTab[item.key] = sub.key
                        UI.OpenDrilldown(sub.drill, sub.drillParams)
                    else
                        UI.SelectTab(item.key, sub.key)
                    end
                end)
                sbtn:Hide()
                table.insert(subNavButtons[item.key], sbtn)
            end
        end
    end

    -- Sidebar Footer Actions
    local btnPoster = Charts.CreatePillButton(sb, L["★ 生成旅行手账卡片"], 184, 30, function()
        if AT.Poster and AT.Poster.Toggle then AT.Poster.Toggle("season") end
    end, true)
    btnPoster:SetPoint("BOTTOMLEFT", 10, 44)

    local btnNote = Charts.CreatePillButton(sb, L["记随笔"], 89, 26, UI.ShowNotePopup)
    btnNote:SetPoint("BOTTOMLEFT", 10, 12)

    local btnSet = Charts.CreatePillButton(sb, L["设置"], 89, 26, function()
        if AT.Settings and AT.Settings.Open then AT.Settings.Open() end
    end)
    btnSet:SetPoint("BOTTOMLEFT", 105, 12)

    -- Slim Top Header Bar across the right 854px area
    local topHdr = CreateFrame("Frame", nil, f)
    topHdr:SetPoint("TOPLEFT", 216, -10)
    topHdr:SetSize(854, 26)

    f.headerTitle = topHdr:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.headerTitle:SetPoint("LEFT", 2, 0)
    f.headerTitle:SetTextColor(0.96, 0.82, 0.46)

    local closeBtn = Charts.CreatePillButton(topHdr, "×", 24, 22, function() f:Hide() end)
    closeBtn:SetPoint("RIGHT", 0, 0)

    local quickStudio = Charts.CreatePillButton(topHdr, "★ 3D 试衣间", 84, 22, function()
        UI.SelectTab("wonders", "studio")
    end)
    quickStudio:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)

    local quickSnap = Charts.CreatePillButton(topHdr, "装等留影", 70, 22, function()
        if AT.OutfitStudio and AT.OutfitStudio.CaptureSnapshot then
            local snap = AT.OutfitStudio.CaptureSnapshot("手动留影", true)
            if snap then
                AT.Print(string.format("已为装等时光镜留影：装等 %d · 评分 %s。", snap.ilvl or 0, AT.FormatNumber(snap.score or 0)))
                UI.SelectTab("wonders", "mirror")
            end
        end
    end)
    quickSnap:SetPoint("RIGHT", quickStudio, "LEFT", -6, 0)

    local quickLog = Charts.CreatePillButton(topHdr, "更新日志", 68, 22, function()
        if AT.Changelog and AT.Changelog.ShowHistory then AT.Changelog.ShowHistory() end
    end)
    quickLog:SetPoint("RIGHT", quickSnap, "LEFT", -6, 0)

    -- Spacious 854 x 600 Content Canvas
    local contentHost = CreateFrame("Frame", nil, f)
    contentHost:SetPoint("TOPLEFT", 216, -44)
    contentHost:SetSize(854, 600)
    f.contentHost = contentHost

    -- Centered Archival Dossier Host (702 x 578 inside subtle framed sheet) for all 16 Level-2/3 Drilldowns
    local drillFrame = Charts.CreateCard(contentHost, 734, 598, Charts.COLORS.borderSubtle)
    drillFrame:SetPoint("CENTER", contentHost, "CENTER", 0, 0)
    drillFrame:SetBackdropColor(0.055, 0.048, 0.042, 0.94)
    drillFrame:Hide()
    f.drillFrame = drillFrame

    local drillHost = CreateFrame("Frame", nil, drillFrame)
    drillHost:SetPoint("CENTER", drillFrame, "CENTER", 0, 0)
    drillHost:SetSize(702, 578)
    f.drillHost = drillHost

    mainFrame = f
    return f
end

function UI.SelectTab(tabKey, subKey)
    if not mainFrame then UI.Build() end
    AT.EnsureJournalData()
    tabKey = tabKey or "overview"
    AT.state.activeTab = tabKey
    AT.state.drilldown = nil
    AT.state.activeSubTab = AT.state.activeSubTab or {}
    if subKey then
        AT.state.activeSubTab[tabKey] = subKey
    elseif not AT.state.activeSubTab[tabKey] then
        local spec = NAV_BY_KEY[tabKey]
        if spec and spec.defaultSub then
            AT.state.activeSubTab[tabKey] = spec.defaultSub
        end
    end

    if charDropdown then charDropdown:Hide() end
    if mainFrame.drillFrame then mainFrame.drillFrame:Hide() end
    for _, dp in pairs(drillPanels) do dp:Hide() end
    for k, panel in pairs(chapterPanels) do
        panel:SetShown(k == tabKey)
    end

    if not chapterPanels[tabKey] and chapterBuilders[tabKey] then
        chapterPanels[tabKey] = chapterBuilders[tabKey](mainFrame.contentHost)
    end
    local panel = chapterPanels[tabKey]
    if panel then
        if panel.SetSubMode and AT.state.activeSubTab[tabKey] then
            panel:SetSubMode(AT.state.activeSubTab[tabKey])
        end
        panel:Show()
    end

    ReflowSidebarAccordion()
    UI.Refresh()
end

function UI.OpenDrilldown(viewKey, params)
    if not mainFrame then UI.Build() end
    if not drillBuilders[viewKey] then return end
    AT.state.drilldown = { key = viewKey, params = params or {} }
    if charDropdown then charDropdown:Hide() end

    for _, panel in pairs(chapterPanels) do panel:Hide() end
    for k, dp in pairs(drillPanels) do
        if k ~= viewKey then dp:Hide() end
    end
    if mainFrame.drillFrame then mainFrame.drillFrame:Show() end
    if not drillPanels[viewKey] then
        drillPanels[viewKey] = drillBuilders[viewKey](mainFrame.drillHost or mainFrame.contentHost)
    end
    drillPanels[viewKey]:Show()
    ReflowSidebarAccordion()
    UI.Refresh()
end

function UI.CloseDrilldown()
    if not AT.state.drilldown then return end
    AT.state.drilldown = nil
    if mainFrame and mainFrame.drillFrame then mainFrame.drillFrame:Hide() end
    for _, dp in pairs(drillPanels) do dp:Hide() end
    local tab = AT.state.activeTab or "overview"
    local spec = NAV_BY_KEY[tab]
    local curSub = AT.state.activeSubTab and AT.state.activeSubTab[tab]
    if spec and spec.subs and curSub then
        for _, s in ipairs(spec.subs) do
            if s.key == curSub and s.drill then
                AT.state.activeSubTab[tab] = spec.defaultSub
                break
            end
        end
    end
    UI.SelectTab(tab)
end

function UI.Refresh()
    if not mainFrame then return end
    local c = AT.GetCharacter()
    if not c then return end

    local cc = AT.GetClassColor(c.meta.classFile)
    local wb = AT.Warband and AT.Warband.GetTotals() or { charCount = 1 }
    mainFrame.charName:SetText((c.meta.name or "") .. (wb.charCount > 1 and "  ▼" or ""))
    mainFrame.charName:SetTextColor(cc[1], cc[2], cc[3])
    mainFrame.charMeta1:SetText(string.format("Lv.%d %s · %s", c.meta.level or 1, c.meta.className or "", c.meta.realm or ""))
    mainFrame.charMeta2:SetText(string.format("装等 %d · 评分 %s", c.meta.ilvl or 0, AT.FormatNumber((c.season and c.season.score) or 0)))

    if navButtons.warband and navButtons.warband.badgeTxt then
        navButtons.warband.badgeTxt:SetText(string.format("%d角色", wb.charCount or 1))
    end

    local tabSpec = NAV_BY_KEY[AT.state.activeTab or "overview"]
    local subName = ""
    if tabSpec and tabSpec.subs then
        local curSub = AT.state.activeSubTab and AT.state.activeSubTab[tabSpec.key]
        local curDrill = AT.state.drilldown and AT.state.drilldown.key
        for _, s in ipairs(tabSpec.subs) do
            if (curDrill and s.drill == curDrill) or ((not curDrill) and s.key == curSub) then
                subName = "  >  " .. s.label
                break
            end
        end
    end
    mainFrame.headerTitle:SetText((tabSpec and (tabSpec.icon .. " " .. tabSpec.label) or "★ 行者小传") .. subName)

    ReflowSidebarAccordion()

    local dd = AT.state.drilldown
    if dd and drillPanels[dd.key] and drillPanels[dd.key].Refresh then
        drillPanels[dd.key]:Refresh(c, dd.params or {})
        return
    end

    local panel = chapterPanels[AT.state.activeTab]
    if panel and panel.Refresh then
        if panel.SetSubMode and AT.state.activeSubTab and AT.state.activeSubTab[AT.state.activeTab] then
            panel:SetSubMode(AT.state.activeSubTab[AT.state.activeTab])
        end
        panel:Refresh(c)
    end
end

function UI.RefreshIfVisible()
    if mainFrame and mainFrame:IsShown() then
        UI.Refresh()
    end
end

function UI.Toggle(forceShow, tabKey, subKey)
    if not mainFrame then UI.Build() end
    if tabKey then
        UI.SelectTab(tabKey, subKey)
        mainFrame:Show()
        return
    end
    if forceShow or not mainFrame:IsShown() then
        UI.SelectTab(AT.state.activeTab or "overview")
        mainFrame:Show()
    else
        mainFrame:Hide()
    end
end
