-- ForeverTale: Personal Travel Journal & Analytics Companion UI (v0.8.0)
-- Travel-journal-first layout (900x570):
--   * Default Landing: 总览 (Archetype + 4 KPIs + Top Zones + Highlights/Notes Timeline)
--   * Primary Tabs: 总览 / 足迹与航旅 / 宿敌与战友 / 财富账本 / 兵器谱 / 传承档案 / 战网家族 (>=2 alts)
--   * Bottom Actions: ★ 旅行手账 (Poster) / 记随笔 / 设置
-- Zero developer jargon, zero taint, zero unsupported glyphs.

local _, AC = ...
local L = AC.L

local MEDIA = "Interface\\AddOns\\ForeverTale\\Media\\"
local PANEL_W, PANEL_H = 900, 570
local SIDEBAR_W = 192
local CONTENT_X = SIDEBAR_W + 12
local CONTENT_W = PANEL_W - CONTENT_X - 14 -- 682

local activeTab = "overview"
local selectedCharKey = nil
local catalogFilter = "nearby"
local catalogSearch = ""
local selectedChallengeId = nil
local journeyTopMode = "chart" -- "chart" | "rows"
local armorySubTab = "codex"   -- "codex" | "lifetime" | "history" | "collections"
local armoryCatFilter = "weapon" -- "weapon" | "armor" | "all"
local selectedArmoryCatId = nil
local profileSubTab = "life"     -- "life" | "bosses" | "companions" | "rivals" | "reprof" | "allstats"
local profileDeltaMode = "daily" -- "daily" | "level"
local profileBossFilter = "all"  -- "all" | "done" | "todo"
local profileCompFilter = "all"  -- "all" | "dungeon"
local profileRepFilter = "all"   -- "all" | "high" | "exalted"
local profileStatCatIdx = 0      -- 0 = all, 1..N = category index

local MILESTONE_ICONS = {
    level_up           = "Interface\\Icons\\Spell_Holy_BlessedRecovery",
    boss_kill          = "Interface\\Icons\\INV_Sword_04",
    nemesis_revenge    = "Interface\\Icons\\INV_Sword_04",
    quest_count        = "Interface\\Icons\\Achievement_General",
    flight_count       = "Interface\\Icons\\Ability_Mount_Gryphon_01",
    heritage_explore   = "Interface\\Icons\\INV_Misc_Map_01",
    heritage_challenge = "Interface\\Icons\\Achievement_General",
    wealth             = "Interface\\Icons\\INV_Misc_Coin_02",
    gear_breakthrough  = "Interface\\Icons\\INV_Chest_Plate06",
    first_mount        = "Interface\\Icons\\Ability_Mount_RidingHorse",
    achievement        = "Interface\\Icons\\Achievement_General",
    goal_complete      = "Interface\\Icons\\INV_Misc_Coin_02",
    custom_note        = "Interface\\Icons\\INV_Misc_Note_01",
}

local function GetC()
    return AC.Charts
end

local function FormatShortDate(ts)
    if not ts or ts <= 0 then return "--" end
    return date("%m-%d %H:%M", ts)
end

local function ClearPool(pool)
    if not pool then return end
    for i = 1, #pool do
        pool[i]:Hide()
    end
end

local function AddCardHeader(card, title, rightHint, titleColor)
    local t = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    t:SetPoint("TOPLEFT", 12, -10)
    t:SetText(title)
    local tc = titleColor or { 0.92, 0.78, 0.48 }
    t:SetTextColor(tc[1], tc[2], tc[3])

    local r = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r:SetPoint("TOPRIGHT", -12, -11)
    r:SetText(rightHint or "")
    r:SetTextColor(0.56, 0.51, 0.43)
    return t, r
end

-- ============================================================================
-- 1. Utility Modals: Quick Note & Export Recap
-- ============================================================================

local function ShowNoteDialog()
    local C = GetC()
    if not AC.noteDialog then
        local d = CreateFrame("Frame", "ForeverTaleNoteDialog", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(420, 130)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
        d:SetFrameStrata("DIALOG")
        d:EnableMouse(true)
        d:SetMovable(true)
        d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart", d.StartMoving)
        d:SetScript("OnDragStop", d.StopMovingOrSizing)
        C.ApplyBox(d, C.COLORS.panelBg, C.COLORS.borderGold, 2)
        C.AddGoldCorners(d, 10, 2)

        local title = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 16, -12)
        title:SetText(L["记一句随笔"])
        title:SetTextColor(0.95, 0.80, 0.45)

        local eb = CreateFrame("EditBox", nil, d, BackdropTemplateMixin and "BackdropTemplate" or nil)
        eb:SetSize(388, 30)
        eb:SetPoint("TOPLEFT", 16, -40)
        eb:SetAutoFocus(true)
        eb:SetFontObject(GameFontHighlight)
        eb:SetTextInsets(8, 8, 0, 0)
        eb:SetMaxLetters(140)
        C.ApplyBox(eb, { 0.04, 0.04, 0.04, 0.98 }, { 0.48, 0.38, 0.22, 0.85 }, 1)

        local function Submit()
            local text = (eb:GetText() or ""):match("^%s*(.-)%s*$")
            if text ~= "" then
                AC.AddMilestone("custom_note", text, { author = "player" }, false)
                AC.Print(L["已保存随笔：|cFFFFE8A3"] .. text .. "|r")
                if AC.RefreshUI then AC.RefreshUI() end
            end
            eb:SetText("")
            d:Hide()
        end

        eb:SetScript("OnEnterPressed", Submit)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)

        local saveBtn = C.CreatePillButton(d, L["保存"], 96, 28, Submit, true)
        saveBtn:SetPoint("BOTTOMRIGHT", -16, 14)
        local cancelBtn = C.CreatePillButton(d, L["取消"], 74, 28, function() d:Hide() end)
        cancelBtn:SetPoint("RIGHT", saveBtn, "LEFT", -8, 0)

        d.editBox = eb
        AC.noteDialog = d
    end
    AC.noteDialog.editBox:SetText("")
    AC.noteDialog:Show()
    AC.noteDialog.editBox:SetFocus()
end

local function ShowExportDialog()
    local C = GetC()
    if not AC.exportDialog then
        local d = CreateFrame("Frame", "ForeverTaleExportDialog", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(560, 390)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
        d:SetFrameStrata("DIALOG")
        d:EnableMouse(true)
        d:SetMovable(true)
        d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart", d.StartMoving)
        d:SetScript("OnDragStop", d.StopMovingOrSizing)
        C.ApplyBox(d, C.COLORS.panelBg, C.COLORS.borderGold, 2)
        C.AddGoldCorners(d, 12, 2)

        local title = d:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 18, -14)
        title:SetText(L["导出ForeverTale旅行手账（Ctrl+C / Cmd+C 复制）"])
        title:SetTextColor(0.95, 0.80, 0.45)

        local sf = CreateFrame("ScrollFrame", "ForeverTaleExportScroll", d, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", 16, -44)
        sf:SetPoint("BOTTOMRIGHT", -36, 48)

        local eb = CreateFrame("EditBox", nil, sf)
        eb:SetMultiLine(true)
        eb:SetFontObject(GameFontHighlightSmall)
        eb:SetWidth(496)
        eb:SetAutoFocus(false)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)
        sf:SetScrollChild(eb)

        local closeBtn = C.CreatePillButton(d, L["关闭"], 86, 26, function() d:Hide() end)
        closeBtn:SetPoint("BOTTOMRIGHT", -16, 12)

        d.editBox = eb
        AC.exportDialog = d
    end

    local text = AC.Analytics and AC.Analytics.BuildMarkdownRecap(selectedCharKey) or ""
    AC.exportDialog.editBox:SetText(text)
    AC.exportDialog:Show()
    AC.exportDialog.editBox:SetFocus()
    AC.exportDialog.editBox:HighlightText()
end

local function ShowAddRivalDialog()
    local C = GetC()
    if not AC.addRivalDialog then
        local d = CreateFrame("Frame", "ForeverTaleAddRivalDialog", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(420, 186)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 70)
        d:SetFrameStrata("DIALOG")
        d:EnableMouse(true)
        d:SetMovable(true)
        d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart", d.StartMoving)
        d:SetScript("OnDragStop", d.StopMovingOrSizing)
        C.ApplyBox(d, C.COLORS.panelBg, { 0.86, 0.28, 0.24, 0.96 }, 2)
        C.AddGoldCorners(d, 10, 2)

        local title = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 16, -12)
        title:SetText(L["记入江湖恩怨录（敌对阵营宿敌）"])
        title:SetTextColor(0.98, 0.44, 0.38)

        local lbl1 = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl1:SetPoint("TOPLEFT", 16, -38)
        lbl1:SetText(L["敌对玩家名称："])
        lbl1:SetTextColor(0.86, 0.80, 0.68)

        local nameBox = CreateFrame("EditBox", nil, d, "InputBoxTemplate")
        nameBox:SetSize(384, 24)
        nameBox:SetPoint("TOPLEFT", 20, -54)
        nameBox:SetAutoFocus(false)
        nameBox:SetMaxLetters(48)

        local lbl2 = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl2:SetPoint("TOPLEFT", 16, -86)
        lbl2:SetText(L["恩怨备注（选填，例如：荆棘谷守尸偷袭）："])
        lbl2:SetTextColor(0.75, 0.70, 0.60)

        local noteBox = CreateFrame("EditBox", nil, d, "InputBoxTemplate")
        noteBox:SetSize(384, 24)
        noteBox:SetPoint("TOPLEFT", 20, -102)
        noteBox:SetAutoFocus(false)
        noteBox:SetMaxLetters(90)

        local function Submit()
            local rName = (nameBox:GetText() or ""):match("^%s*(.-)%s*$")
            local rNote = (noteBox:GetText() or ""):match("^%s*(.-)%s*$")
            if rName ~= "" and AC.Rivals and AC.Rivals.AddManual then
                AC.Rivals.AddManual(rName, rNote)
            end
            nameBox:SetText("")
            noteBox:SetText("")
            d:Hide()
        end

        nameBox:SetScript("OnEnterPressed", function() noteBox:SetFocus() end)
        nameBox:SetScript("OnEscapePressed", function() d:Hide() end)
        noteBox:SetScript("OnEnterPressed", Submit)
        noteBox:SetScript("OnEscapePressed", function() d:Hide() end)

        local saveBtn = C.CreatePillButton(d, L["记入宿敌"], 92, 26, Submit)
        saveBtn:SetPoint("BOTTOMRIGHT", -16, 14)
        saveBtn:SetActive(true)

        local cancelBtn = C.CreatePillButton(d, L["取消"], 72, 26, function() d:Hide() end)
        cancelBtn:SetPoint("RIGHT", saveBtn, "LEFT", -8, 0)

        d.nameBox = nameBox
        d.noteBox = noteBox
        AC.addRivalDialog = d
    end

    local prefill = ""
    if AC.Rivals and AC.Rivals.IsEnemyPlayerUnit and AC.Rivals.IsEnemyPlayerUnit("target", true) then
        prefill = AC.SafeString(AC.SafeCall(UnitName, "target"), "")
    end
    AC.addRivalDialog.nameBox:SetText(prefill)
    AC.addRivalDialog.noteBox:SetText("")
    AC.addRivalDialog:Show()
    if prefill ~= "" then
        AC.addRivalDialog.noteBox:SetFocus()
    else
        AC.addRivalDialog.nameBox:SetFocus()
    end
end

local function ShowAllyNoteDialog(allyName, currentNote)
    local C = GetC()
    if not AC.allyNoteDialog then
        local d = CreateFrame("Frame", "ForeverTaleAllyNoteDialog", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(420, 140)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 70)
        d:SetFrameStrata("DIALOG")
        d:EnableMouse(true)
        d:SetMovable(true)
        d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart", d.StartMoving)
        d:SetScript("OnDragStop", d.StopMovingOrSizing)
        C.ApplyBox(d, C.COLORS.panelBg, C.COLORS.borderGold, 2)
        C.AddGoldCorners(d, 10, 2)

        d.title = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        d.title:SetPoint("TOPLEFT", 16, -12)
        d.title:SetTextColor(0.56, 0.92, 0.86)

        local hint = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hint:SetPoint("TOPLEFT", 16, -34)
        hint:SetText(L["战友备注（下次重逢提醒时将一并展示，留空即清除）："])
        hint:SetTextColor(0.75, 0.70, 0.60)

        local eb = CreateFrame("EditBox", nil, d, "InputBoxTemplate")
        eb:SetSize(384, 24)
        eb:SetPoint("TOPLEFT", 20, -54)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(90)

        local function Submit()
            if d.targetName and AC.Companions and AC.Companions.SetNote then
                AC.Companions.SetNote(d.targetName, eb:GetText() or "")
            end
            d:Hide()
        end

        eb:SetScript("OnEnterPressed", Submit)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)

        local saveBtn = C.CreatePillButton(d, L["保存备注"], 92, 26, Submit, true)
        saveBtn:SetPoint("BOTTOMRIGHT", -16, 14)

        local cancelBtn = C.CreatePillButton(d, L["取消"], 72, 26, function() d:Hide() end)
        cancelBtn:SetPoint("RIGHT", saveBtn, "LEFT", -8, 0)

        d.noteBox = eb
        AC.allyNoteDialog = d
    end

    local d = AC.allyNoteDialog
    d.targetName = allyName
    d.title:SetText(string.format(L["为战友「%s」添加备注"], allyName or ""))
    d.noteBox:SetText(currentNote or "")
    d:Show()
    d.noteBox:SetFocus()
end
AC.OpenAddRivalDialog = ShowAddRivalDialog

local function ShowGoalDialog()
    local C = GetC()
    if not AC.goalDialog then
        local d = CreateFrame("Frame", "ForeverTaleGoalDialog", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(468, 390)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
        d:SetFrameStrata("DIALOG")
        d:EnableMouse(true)
        d:SetMovable(true)
        d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart", d.StartMoving)
        d:SetScript("OnDragStop", d.StopMovingOrSizing)
        C.ApplyBox(d, C.COLORS.panelBg, C.COLORS.borderGold, 2)
        C.AddGoldCorners(d, 12, 2)

        local title = d:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -12)
        title:SetText(L["★ 个人小目标（HUD 实时追踪）"])
        title:SetTextColor(0.96, 0.82, 0.45)

        local closeX = C.CreatePillButton(d, "×", 24, 24, function() d:Hide() end)
        closeX:SetPoint("TOPRIGHT", -12, -10)

        -- Active Goal Status Card
        local curBox = C.CreateCard(d, 436, 58, C.COLORS.borderGold)
        curBox:SetPoint("TOPLEFT", 16, -42)
        d.curLine1 = curBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.curLine1:SetPoint("TOPLEFT", 10, -10)
        d.curLine1:SetWidth(272)
        d.curLine1:SetJustifyH("LEFT")
        d.curLine1:SetWordWrap(false)
        d.curLine1:SetTextColor(0.97, 0.86, 0.50)

        d.curLine2 = curBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.curLine2:SetPoint("TOPLEFT", 10, -32)
        d.curLine2:SetWidth(272)
        d.curLine2:SetJustifyH("LEFT")
        d.curLine2:SetWordWrap(false)
        d.curLine2:SetTextColor(0.62, 0.88, 0.82)

        d.toggleBtn = C.CreatePillButton(curBox, L["切回经验"], 72, 24, function()
            if AC.Goals then AC.Goals.ToggleHUDDisplay() end
            ShowGoalDialog()
        end)
        d.toggleBtn:SetPoint("TOPRIGHT", -74, -17)

        d.clearBtn = C.CreatePillButton(curBox, L["取消目标"], 62, 24, function()
            if AC.Goals then AC.Goals.ClearActive() end
            ShowGoalDialog()
        end)
        d.clearBtn:SetPoint("TOPRIGHT", -8, -17)

        -- Quick 1-Click Presets
        local pLbl = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pLbl:SetPoint("TOPLEFT", 16, -110)
        pLbl:SetText(L["一键常用预设："])
        pLbl:SetTextColor(0.75, 0.70, 0.60)

        local presets = {
            { label = L["攒 100g"],  fn = function() AC.Goals.SetGoal("gold", 100, L["攒够 100g"]) end },
            { label = L["攒 1000g"], fn = function() AC.Goals.SetGoal("gold", 1000, L["攒够 1000g"]) end },
            { label = L["净赚 50g"], fn = function() AC.Goals.SetGoal("earn", 50, L["净赚 50g"]) end },
            { label = L["首领 +5"],  fn = function()
                local ins = AC.Profile and AC.Profile.GetCareerInsights(AC.charKey, "daily")
                local tgt = math.min(30, ((ins and ins.bossCleared) or 0) + 5)
                AC.Goals.SetGoal("boss", tgt)
            end },
            { label = L["露营 50次"], fn = function()
                local ins = AC.Profile and AC.Profile.GetCareerInsights(AC.charKey, "daily")
                local cur = (ins and ins.camps) or 0
                local tgt = cur >= 50 and (cur + 25) or 50
                AC.Goals.SetGoal("camp", tgt)
            end },
        }
        local px = 16
        for _, pr in ipairs(presets) do
            local pb = C.CreatePillButton(d, pr.label, 82, 24, function()
                if AC.Goals then pr.fn() end
                ShowGoalDialog()
            end)
            pb:SetPoint("TOPLEFT", px, -128)
            px = px + 88
        end

        -- Custom Goal Builder
        local cLbl = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cLbl:SetPoint("TOPLEFT", 16, -162)
        cLbl:SetText(L["自定义目标："])
        cLbl:SetTextColor(0.75, 0.70, 0.60)

        d.selectedKind = "gold"
        d.kindBtns = {}
        local kinds = {
            { key = "gold",     label = L["持金(G)"], def = "100" },
            { key = "earn",     label = L["净赚(G)"], def = "50" },
            { key = "boss",     label = L["首领墙"],  def = "10" },
            { key = "heritage", label = L["传承数"],  def = "20" },
            { key = "camp",     label = L["露营"],    def = "50" },
            { key = "mobs",     label = L["斩怪"],    def = "5000" },
        }
        local kx = 16
        for _, kd in ipairs(kinds) do
            local kb = C.CreatePillButton(d, kd.label, 68, 22, function()
                d.selectedKind = kd.key
                for k, b in pairs(d.kindBtns) do b:SetActive(k == kd.key) end
                if d.numBox then d.numBox:SetText(kd.def) end
            end)
            kb:SetPoint("TOPLEFT", kx, -180)
            d.kindBtns[kd.key] = kb
            kx = kx + 73
        end
        d.kindBtns.gold:SetActive(true)

        local numLbl = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        numLbl:SetPoint("TOPLEFT", 16, -214)
        numLbl:SetText(L["目标数值："])
        numLbl:SetTextColor(0.70, 0.66, 0.58)

        local numBox = CreateFrame("EditBox", nil, d, BackdropTemplateMixin and "BackdropTemplate" or nil)
        numBox:SetSize(84, 24)
        numBox:SetPoint("LEFT", numLbl, "RIGHT", 6, 0)
        numBox:SetAutoFocus(false)
        numBox:SetNumeric(true)
        numBox:SetFontObject(GameFontHighlightSmall)
        numBox:SetTextInsets(8, 8, 0, 0)
        numBox:SetText("100")
        C.ApplyBox(numBox, { 0.04, 0.04, 0.04, 0.98 }, { 0.48, 0.38, 0.22, 0.85 }, 1)
        d.numBox = numBox

        local nameLbl = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameLbl:SetPoint("LEFT", numBox, "RIGHT", 12, 0)
        nameLbl:SetText(L["名称(选填)："])
        nameLbl:SetTextColor(0.70, 0.66, 0.58)

        local nameBox = CreateFrame("EditBox", nil, d, BackdropTemplateMixin and "BackdropTemplate" or nil)
        nameBox:SetSize(166, 24)
        nameBox:SetPoint("LEFT", nameLbl, "RIGHT", 6, 0)
        nameBox:SetAutoFocus(false)
        nameBox:SetFontObject(GameFontHighlightSmall)
        nameBox:SetTextInsets(8, 8, 0, 0)
        nameBox:SetMaxLetters(40)
        C.ApplyBox(nameBox, { 0.04, 0.04, 0.04, 0.98 }, { 0.48, 0.38, 0.22, 0.85 }, 1)
        d.nameBox = nameBox

        local function SubmitGoal()
            local num = tonumber(numBox:GetText() or "") or 0
            local nm = (nameBox:GetText() or ""):match("^%s*(.-)%s*$")
            if num > 0 and AC.Goals then
                AC.Goals.SetGoal(d.selectedKind, num, nm)
                nameBox:SetText("")
                ShowGoalDialog()
            end
        end
        numBox:SetScript("OnEnterPressed", SubmitGoal)
        nameBox:SetScript("OnEnterPressed", SubmitGoal)
        numBox:SetScript("OnEscapePressed", function() numBox:ClearFocus() end)
        nameBox:SetScript("OnEscapePressed", function() nameBox:ClearFocus() end)

        local pinBtn = C.CreatePillButton(d, L["★ 钉到 HUD"], 120, 26, SubmitGoal, true)
        pinBtn:SetPoint("TOPLEFT", 16, -246)

        local tipTxt = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tipTxt:SetPoint("LEFT", pinBtn, "RIGHT", 10, 0)
        tipTxt:SetText(L["也可输入 /ft goal gold 100 买小马"])
        tipTxt:SetTextColor(0.56, 0.52, 0.44)

        -- Completed Goal History
        local histCard = C.CreateCard(d, 436, 96)
        histCard:SetPoint("BOTTOMLEFT", 16, 14)
        _, d.histHint = AddCardHeader(histCard, L["已达成的历史目标"], "")
        d.histScroll = C.CreateScrollArea(histCard, 416, 56)
        d.histScroll:SetPoint("TOPLEFT", 10, -32)
        d.histPool = {}

        AC.goalDialog = d
    end

    local d = AC.goalDialog
    local prog = AC.Goals and AC.Goals.GetActiveProgress and AC.Goals.GetActiveProgress() or nil
    if prog then
        d.curLine1:SetText(string.format("%s  (%d%%)", prog.line1 or "", prog.pct or 0))
        d.curLine2:SetText(prog.line2 or "")
        d.toggleBtn:Show()
        d.clearBtn:Show()
        if d.toggleBtn.label then
            local showing = AC.Goals.ShouldShowOnHUD and AC.Goals.ShouldShowOnHUD()
            d.toggleBtn.label:SetText(showing and L["切回经验"] or L["显示目标"])
        end
    else
        d.curLine1:SetText(L["当前未设定小目标（HUD 处于默认模式）"])
        d.curLine2:SetText(L["点击下方一键预设或自定义，达成后自动记入高光时间轴"])
        d.toggleBtn:Hide()
        d.clearBtn:Hide()
    end

    local hist = (AC.Goals and AC.Goals.GetHistory and AC.Goals.GetHistory()) or {}
    d.histHint:SetText(string.format(L["共 %d 项"], #hist))
    ClearPool(d.histPool)
    local hy = 0
    for idx = #hist, math.max(1, #hist - 19), -1 do
        local h = hist[idx]
        local slot = (#hist - idx) + 1
        local row = d.histPool[slot]
        if not row then
            row = CreateFrame("Frame", nil, d.histScroll.content)
            row:SetSize(400, 18)
            row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.left:SetPoint("LEFT", 2, 0)
            row.left:SetTextColor(0.95, 0.84, 0.50)
            row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.right:SetPoint("RIGHT", -2, 0)
            row.right:SetTextColor(0.58, 0.54, 0.46)
            d.histPool[slot] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -hy)
        row.left:SetText("★ " .. (h.title or ""))
        row.right:SetText(string.format("Lv.%d · %s", h.completedLevel or 1, FormatShortDate(h.completedAt)))
        row:Show()
        hy = hy + 20
    end
    if #hist == 0 then
        local empty = d.histPool[1]
        if not empty then
            empty = CreateFrame("Frame", nil, d.histScroll.content)
            empty:SetSize(400, 20)
            empty.left = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            empty.left:SetPoint("LEFT", 2, 0)
            empty.left:SetTextColor(0.56, 0.52, 0.44)
            d.histPool[1] = empty
        end
        empty:ClearAllPoints()
        empty:SetPoint("TOPLEFT", 0, 0)
        empty.left:SetText(L["还没有已完成的小目标，从攒够 100g 开始吧！"])
        if empty.right then empty.right:SetText("") end
        empty:Show()
        hy = 22
    end
    d.histScroll:SetContentHeight(math.max(10, hy))
    d:Show()
end

function AC.OpenGoalDialog()
    ShowGoalDialog()
end

function AC.OpenQuickNoteDialog()
    ShowNoteDialog()
end

function AC.OpenExportDialog()
    ShowExportDialog()
end

-- ============================================================================
-- 2. 3-Step First-Run Onboarding Guide
-- ============================================================================

local onboardingSteps = {
    {
        title = "1 / 3 · 静默记录你的艾泽拉斯物语",
        body = "ForeverTale会在后台零卡顿记录你的山河行纪、行囊金簿、兵器谱、\n艾泽浮生录、江湖恩怨录与薪火传承，完全不打扰你专心冒险。",
    },
    {
        title = "2 / 3 · 随手写一句旅途随笔",
        body = "点左下角「记随笔」或聊天框输入 /ft note 即可记下此刻的心情，\n它会与升级、首杀、达成传承一起沉淀为你的专属成长时间轴。",
    },
    {
        title = "3 / 3 · 一键生成旅行手账卡片",
        body = "随时点击左下角「★ 旅行手账」，把你的游玩时长、最深足迹、首领打卡\n与生活彩蛋浓缩成一张暗金手账卡片，一键纯净截图留念或发到公会！",
    },
}

local onboardingOverlay = nil
local onboardingIndex = 1

local function ShowOnboarding(stepIdx)
    if not AC.uiFrame then return end
    local C = GetC()
    if not onboardingOverlay then
        local ov = CreateFrame("Frame", nil, AC.uiFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
        ov:SetAllPoints(AC.uiFrame)
        ov:SetFrameLevel(AC.uiFrame:GetFrameLevel() + 20)
        ov:EnableMouse(true)
        local dim = ov:CreateTexture(nil, "BACKGROUND")
        dim:SetAllPoints(ov)
        dim:SetColorTexture(0, 0, 0, 0.62)

        local box = CreateFrame("Frame", nil, ov, BackdropTemplateMixin and "BackdropTemplate" or nil)
        box:SetSize(440, 208)
        box:SetPoint("CENTER", ov, "CENTER", 0, 12)
        C.ApplyBox(box, { 0.08, 0.07, 0.06, 0.99 }, C.COLORS.borderBright, 2)
        C.AddGoldCorners(box, 14, 2)

        local tag = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tag:SetPoint("TOPLEFT", 18, -14)
        tag:SetText(L["欢迎来到ForeverTale · 旅行手账导览"])
        tag:SetTextColor(0.50, 0.88, 0.82)
        box.tag = tag

        box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        box.title:SetPoint("TOPLEFT", 18, -36)
        box.title:SetTextColor(0.96, 0.82, 0.44)

        box.body = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        box.body:SetPoint("TOPLEFT", 18, -68)
        box.body:SetWidth(404)
        box.body:SetJustifyH("LEFT")
        box.body:SetSpacing(4)
        box.body:SetTextColor(0.90, 0.86, 0.78)

        local skipBtn = C.CreatePillButton(box, L["跳过"], 76, 28, function()
            AC.SetSetting("onboardingDone", true)
            ov:Hide()
        end)
        skipBtn:SetPoint("BOTTOMLEFT", 18, 16)
        box.skipBtn = skipBtn

        box.nextBtn = C.CreatePillButton(box, L["下一步"], 112, 28, function()
            if onboardingIndex < #onboardingSteps then
                ShowOnboarding(onboardingIndex + 1)
            else
                AC.SetSetting("onboardingDone", true)
                ov:Hide()
            end
        end, true)
        box.nextBtn:SetPoint("BOTTOMRIGHT", -18, 16)

        ov.box = box
        onboardingOverlay = ov
    end

    onboardingIndex = stepIdx or 1
    local st = onboardingSteps[onboardingIndex]
    if onboardingOverlay.box.tag then
        onboardingOverlay.box.tag:SetText(L["欢迎来到ForeverTale · 旅行手账导览"])
    end
    if onboardingOverlay.box.skipBtn and onboardingOverlay.box.skipBtn.label then
        onboardingOverlay.box.skipBtn.label:SetText(L["跳过"])
    end
    onboardingOverlay.box.title:SetText(L[st.title])
    onboardingOverlay.box.body:SetText(L[st.body])
    onboardingOverlay.box.nextBtn.label:SetText(onboardingIndex >= #onboardingSteps and L["开始使用"] or L["下一步"])
    onboardingOverlay:Show()
end

-- ============================================================================
-- 3. Views (Default: 传承图鉴 / 我的足迹 / 战网家族 + Optional 更多)
-- ============================================================================

local views = {}
local navButtons = {}
local charDropdown = nil

local function InspectChallengeInCatalog(challengeId, switchFilter)
    selectedChallengeId = challengeId
    if switchFilter then
        catalogFilter = switchFilter
    end
    AC.OpenTab("catalog")
end

-- ----------------------------------------------------------------------------
-- VIEW 1 (DEFAULT HOME): 传承图鉴
-- ----------------------------------------------------------------------------
local function BuildCatalogView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- One-Line Action Recommendation Banner ("现在去哪里")
    local nudgeBtn = CreateFrame("Button", nil, v, BackdropTemplateMixin and "BackdropTemplate" or nil)
    nudgeBtn:SetSize(CONTENT_W, 32)
    nudgeBtn:SetPoint("TOPLEFT", 0, 0)
    C.ApplyBox(nudgeBtn, { 0.14, 0.11, 0.065, 0.96 }, C.COLORS.borderGold, 1)

    local nIcon = nudgeBtn:CreateTexture(nil, "ARTWORK")
    nIcon:SetSize(16, 16)
    nIcon:SetPoint("LEFT", 10, 0)
    nIcon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
    nIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    v.nudgeText = nudgeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.nudgeText:SetPoint("LEFT", nIcon, "RIGHT", 8, 0)
    v.nudgeText:SetWidth(CONTENT_W - 110)
    v.nudgeText:SetJustifyH("LEFT")
    v.nudgeText:SetWordWrap(false)
    v.nudgeText:SetTextColor(0.98, 0.88, 0.56)

    v.nudgeAction = nudgeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.nudgeAction:SetPoint("RIGHT", -10, 0)
    v.nudgeAction:SetText(L["查看详情 >"])
    v.nudgeAction:SetTextColor(0.50, 0.88, 0.82)

    v.nudgeTargetId = nil
    nudgeBtn:SetScript("OnClick", function()
        if v.nudgeTargetId then
            selectedChallengeId = v.nudgeTargetId
            catalogFilter = "all"
            v:Refresh()
        end
    end)

    -- Filter Pills + Live Search Row
    local filterDefs = {
        { key = "nearby",  label = L["适合现在"] },
        { key = "sprint",  label = L["快完成"] },
        { key = "explore", label = L["探索"] },
        { key = "all",     label = L["全部"] },
        { key = "done",    label = L["已完成"] },
    }
    v.filterBtns = {}
    local fx = 0
    for _, fd in ipairs(filterDefs) do
        local bw = (fd.key == "nearby") and 74 or ((fd.key == "sprint" or fd.key == "done") and 62 or 52)
        local b = C.CreatePillButton(v, fd.label, bw, 24, function()
            catalogFilter = fd.key
            v.listScroll:ResetScroll()
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", fx, -40)
        v.filterBtns[fd.key] = b
        fx = fx + bw + 6
    end

    local searchBox = CreateFrame("EditBox", nil, v, BackdropTemplateMixin and "BackdropTemplate" or nil)
    searchBox:SetSize(150, 24)
    searchBox:SetPoint("TOPRIGHT", -142, -40)
    searchBox:SetAutoFocus(false)
    searchBox:SetFontObject(GameFontHighlightSmall)
    searchBox:SetTextInsets(8, 8, 0, 0)
    searchBox:SetMaxLetters(40)
    C.ApplyBox(searchBox, { 0.05, 0.045, 0.04, 0.98 }, { 0.48, 0.38, 0.22, 0.88 }, 1)

    local ph = searchBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ph:SetPoint("LEFT", 8, 0)
    ph:SetText(L["搜索传承名或地名..."])
    ph:SetTextColor(0.48, 0.44, 0.38)

    searchBox:SetScript("OnTextChanged", function(self)
        local txt = self:GetText() or ""
        ph:SetShown(txt == "")
        if txt ~= catalogSearch then
            catalogSearch = txt
            v:Refresh()
        end
    end)
    searchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    searchBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

    local pillarsBtn = C.CreatePillButton(v, L["板块全景 >"], 78, 24, function()
        if AC.Drill then AC.Drill.Push("heritage_pillars", {}, L["65传承与43探索"]) end
    end, true)
    pillarsBtn:SetPoint("TOPRIGHT", -58, -40)

    local rescanBtn = C.CreatePillButton(v, L["刷新"], 52, 24, function()
        if AC.Heritage then
            AC.Heritage.ScanAll()
            v:Refresh()
        end
    end)
    rescanBtn:SetPoint("TOPRIGHT", 0, -40)

    -- Master-Detail Split (h = 418)
    local listCard = C.CreateCard(v, 364, 418)
    listCard:SetPoint("TOPLEFT", 0, -72)
    v.listTitle, v.listHint = AddCardHeader(listCard, L["传承点 --/--"], "", C.COLORS.textGold)
    v.listScroll = C.CreateScrollArea(listCard, 348, 378)
    v.listScroll:SetPoint("TOPLEFT", 8, -32)
    v.listPool = {}

    local detCard = C.CreateCard(v, 310, 418, C.COLORS.borderGold)
    detCard:SetPoint("TOPLEFT", 372, -72)

    v.detIcon = detCard:CreateTexture(nil, "ARTWORK")
    v.detIcon:SetSize(34, 34)
    v.detIcon:SetPoint("TOPLEFT", 14, -14)
    v.detIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    v.detTitle = detCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.detTitle:SetPoint("TOPLEFT", 56, -13)
    v.detTitle:SetWidth(242)
    v.detTitle:SetJustifyH("LEFT")
    v.detTitle:SetWordWrap(false)
    v.detTitle:SetTextColor(0.96, 0.82, 0.45)

    v.detCat = detCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.detCat:SetPoint("TOPLEFT", 56, -34)
    v.detCat:SetTextColor(0.54, 0.88, 0.82)

    v.detDesc = detCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.detDesc:SetPoint("TOPLEFT", 14, -56)
    v.detDesc:SetWidth(282)
    v.detDesc:SetJustifyH("LEFT")
    v.detDesc:SetTextColor(0.78, 0.74, 0.66)

    v.detBar = C.CreateHorizontalBarRow(detCard, 282, false)
    v.detBar:SetPoint("TOPLEFT", 14, -92)

    v.pinBtn = C.CreatePillButton(detCard, L["★ 钉选到屏幕"], 282, 30, function()
        if selectedChallengeId and AC.Heritage then
            AC.Heritage.SetPinnedChallenge(selectedChallengeId)
            v:Refresh()
        end
    end, true)
    v.pinBtn:SetPoint("TOPLEFT", 14, -128)

    local critHdr = detCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    critHdr:SetPoint("TOPLEFT", 14, -168)
    critHdr:SetText(L["还差哪些子项"])
    critHdr:SetTextColor(0.90, 0.78, 0.50)

    v.critScroll = C.CreateScrollArea(detCard, 286, 214)
    v.critScroll:SetPoint("TOPLEFT", 12, -190)
    v.critPool = {}

    function v:RefreshDetail(ch)
        if not ch then
            self.detIcon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
            self.detTitle:SetText(L["选择一项传承"])
            self.detCat:SetText("")
            self.detDesc:SetText(L["点击左侧任意一项，查看还缺哪些地点或条件。"])
            self.detBar:Hide()
            self.pinBtn:Hide()
            ClearPool(self.critPool)
            return
        end

        self.detIcon:SetTexture(ch.icon or "Interface\\Icons\\Achievement_General")
        self.detTitle:SetText(ch.name)
        local statusTxt = ch.completed and (L["已完成"] .. (ch.earnedDate ~= "" and (" · " .. ch.earnedDate) or "")) or L["进行中"]
        self.detCat:SetText(ch.catName .. " · " .. statusTxt)
        self.detDesc:SetText((ch.desc and ch.desc ~= "") and ch.desc or "")

        self.detBar:SetRow(
            ch.completed and L["已完成"] or L["当前进度"],
            string.format("%d / %d (%d%%)", ch.cur, ch.max, ch.pct),
            ch.pct / 100,
            ch.completed and "gold" or (ch.isExplore and "teal" or "blue")
        )
        self.detBar:Show()

        local pinnedId = AC.charDB and AC.charDB.pinnedHeritageId
        if ch.completed then
            self.pinBtn:Hide()
        else
            self.pinBtn:Show()
            if pinnedId == ch.id then
                self.pinBtn.label:SetText(L["★ 已钉选到屏幕（点击取消）"])
            else
                self.pinBtn.label:SetText(L["★ 钉选到屏幕"])
            end
        end

        ClearPool(self.critPool)
        local cy = 0
        local items = {}
        for _, m in ipairs(ch.missing or {}) do
            table.insert(items, { text = m, done = false })
        end
        for _, d in ipairs(ch.doneNames or {}) do
            table.insert(items, { text = d, done = true })
        end
        if #items == 0 then
            table.insert(items, {
                text = ch.completed and L["全部条件均已完成"] or string.format(L["当前进度：%d / %d"], ch.cur, ch.max),
                done = ch.completed,
            })
        end

        for idx, it in ipairs(items) do
            local row = self.critPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.critScroll.content)
                row:SetSize(268, 22)
                row.txt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.txt:SetPoint("LEFT", 4, 0)
                row.txt:SetWidth(262)
                row.txt:SetJustifyH("LEFT")
                row.txt:SetWordWrap(false)
                self.critPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -cy)
            if it.done then
                row.txt:SetText("|cFF6EE39B★|r " .. it.text)
                row.txt:SetTextColor(0.60, 0.72, 0.60)
            else
                row.txt:SetText("|cFFF2CC73○|r " .. it.text)
                row.txt:SetTextColor(0.96, 0.90, 0.76)
            end
            row:Show()
            cy = cy + 23
        end
        self.critScroll:SetContentHeight(math.max(10, cy))
    end

    function v:Refresh()
        for k, b in pairs(self.filterBtns) do
            b:SetActive(k == catalogFilter)
        end

        local msg, target = AC.Heritage and AC.Heritage.GetLoginRecommendation() or nil, nil
        if msg then
            self.nudgeText:SetText(msg)
            self.nudgeTargetId = target and target.id or nil
            self.nudgeAction:SetShown(self.nudgeTargetId ~= nil)
        else
            self.nudgeText:SetText(L["正在加载传承数据，稍候片刻即可查看推荐目标..."])
            self.nudgeTargetId = nil
            self.nudgeAction:Hide()
        end

        local data = AC.Analytics.GetAccountLegacyProgress(catalogFilter, catalogSearch)
        local list = data.challenges or {}
        if self.listTitle and data.summary then
            local ls = data.summary
            if (ls.legacyPointsTotal or 0) > 0 then
                self.listTitle:SetText(string.format(L["传承点 %d/%d · 探索 %d/%d 图"],
                    ls.legacyPointsCompleted or 0, ls.legacyPointsTotal,
                    ls.zoneExploreCompleted or 0, ls.zoneExploreTotal or 0))
            else
                self.listTitle:SetText(string.format(L["传承总览 %d/%d"], ls.completed or 0, ls.total or 0))
            end
        end
        if self.listHint then
            self.listHint:SetText(string.format(L["显示 %d 项"], #list))
        end
        local pinnedId = AC.charDB and AC.charDB.pinnedHeritageId
        local selectedObj = nil

        ClearPool(self.listPool)
        local ly = 0
        for idx = 1, math.min(120, #list) do
            local ch = list[idx]
            if ch.id == selectedChallengeId then
                selectedObj = ch
            end
            local btn = self.listPool[idx]
            if not btn then
                btn = CreateFrame("Button", nil, self.listScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                btn:SetSize(332, 44)
                C.ApplyBox(btn, { 0.10, 0.088, 0.076, 0.90 }, { 0.30, 0.24, 0.17, 0.65 }, 1)

                btn.icon = btn:CreateTexture(nil, "ARTWORK")
                btn.icon:SetSize(26, 26)
                btn.icon:SetPoint("LEFT", 7, 0)
                btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

                btn.title = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                btn.title:SetPoint("TOPLEFT", 40, -6)
                btn.title:SetWidth(202)
                btn.title:SetJustifyH("LEFT")
                btn.title:SetWordWrap(false)

                btn.pctTxt = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                btn.pctTxt:SetPoint("TOPRIGHT", -8, -6)

                btn.track = btn:CreateTexture(nil, "BACKGROUND")
                btn.track:SetPoint("BOTTOMLEFT", 40, 8)
                btn.track:SetSize(284, 7)
                btn.track:SetColorTexture(0.18, 0.14, 0.09, 0.92)

                btn.fill = btn:CreateTexture(nil, "ARTWORK")
                btn.fill:SetPoint("TOPLEFT", btn.track, "TOPLEFT", 0, 0)
                btn.fill:SetSize(2, 7)
                btn.fill:SetTexture(MEDIA .. "BarGrad.tga")

                self.listPool[idx] = btn
            end

            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", 0, -ly)
            btn.icon:SetTexture(ch.icon or "Interface\\Icons\\Achievement_General")

            local tag = ""
            if pinnedId == ch.id then
                tag = L["|cFFFFD100[钉]|r "]
            elseif not ch.completed and ch.proxTag then
                local col = (ch.proxRank == 0) and "7DE0D6" or ((ch.proxRank == 1) and "F2CC73" or "88B5F5")
                tag = "|cFF" .. col .. "[" .. ch.proxTag .. "]|r "
            end
            btn.title:SetText(tag .. ch.name)
            btn.title:SetTextColor(ch.completed and 0.96 or 0.94, ch.completed and 0.84 or 0.90, ch.completed and 0.48 or 0.78)

            btn.pctTxt:SetText(string.format("%d/%d", ch.cur, ch.max))
            btn.pctTxt:SetTextColor(ch.completed and 0.96 or 0.50, ch.completed and 0.80 or 0.88, ch.completed and 0.42 or 0.82)

            local pal = ch.completed and C.BAR_PALETTE.gold or (ch.isExplore and C.BAR_PALETTE.teal or C.BAR_PALETTE.blue)
            btn.fill:SetVertexColor(pal.fill[1], pal.fill[2], pal.fill[3])
            btn.fill:SetWidth(math.max(3, math.floor(284 * math.max(0.02, math.min(1, ch.pct / 100)))))

            if selectedChallengeId == ch.id then
                btn:SetBackdropColor(0.20, 0.15, 0.08, 0.98)
                btn:SetBackdropBorderColor(0.94, 0.76, 0.36, 1.0)
            else
                btn:SetBackdropColor(0.10, 0.088, 0.076, 0.90)
                btn:SetBackdropBorderColor(0.30, 0.24, 0.17, 0.65)
            end

            btn:SetScript("OnClick", function()
                selectedChallengeId = ch.id
                v:Refresh()
            end)
            btn:Show()
            ly = ly + 48
        end
        self.listScroll:SetContentHeight(math.max(10, ly))

        if not selectedObj and #list > 0 then
            selectedObj = list[1]
            selectedChallengeId = selectedObj.id
        end
        self:RefreshDetail(selectedObj)
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 1 (DEFAULT HOME): 总览 (Travel Journal Home)
-- ----------------------------------------------------------------------------
local function BuildOverviewView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- Hero Archetype & Quick Journal Bar (h = 68)
    local heroCard = C.CreateCard(v, CONTENT_W, 68, C.COLORS.borderGold)
    heroCard:SetPoint("TOPLEFT", 0, 0)

    local heroIcon = heroCard:CreateTexture(nil, "ARTWORK")
    heroIcon:SetSize(38, 38)
    heroIcon:SetPoint("TOPLEFT", 12, -15)
    heroIcon:SetTexture(AC.LOGO_TEXTURE)
    heroIcon:SetTexCoord(0.03, 0.97, 0.03, 0.97)

    v.archTitle = heroCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    v.archTitle:SetPoint("TOPLEFT", 58, -13)
    v.archTitle:SetWidth(356)
    v.archTitle:SetJustifyH("LEFT")
    v.archTitle:SetWordWrap(false)
    v.archTitle:SetTextColor(0.97, 0.83, 0.46)

    v.archTraits = heroCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.archTraits:SetPoint("TOPLEFT", 58, -38)
    v.archTraits:SetWidth(356)
    v.archTraits:SetJustifyH("LEFT")
    v.archTraits:SetWordWrap(false)
    v.archTraits:SetTextColor(0.72, 0.67, 0.58)

    local goalQuickBtn = C.CreatePillButton(heroCard, L["+ 设目标"], 80, 28, function()
        ShowGoalDialog()
    end)
    goalQuickBtn:SetPoint("TOPRIGHT", -180, -20)

    local noteQuickBtn = C.CreatePillButton(heroCard, L["+ 记随笔"], 80, 28, function()
        ShowNoteDialog()
    end, true)
    noteQuickBtn:SetPoint("TOPRIGHT", -94, -20)

    local exportQuickBtn = C.CreatePillButton(heroCard, L["导出日志"], 76, 28, function()
        ShowExportDialog()
    end)
    exportQuickBtn:SetPoint("TOPRIGHT", -12, -20)

    -- 4 Core Travel KPI Cards (y = -76, h = 66)
    v.kpis = {
        played  = C.CreateKPICard(v, 164, 66, L["总冒险时长"], C.COLORS.textGold, C.COLORS.borderGold),
        zones   = C.CreateKPICard(v, 164, 66, L["足迹与航旅"], C.COLORS.textTeal),
        quests  = C.CreateKPICard(v, 164, 66, L["任务与征战"], C.COLORS.textWarm),
        wealth  = C.CreateKPICard(v, 164, 66, L["当前财富"],   C.COLORS.textGreen),
    }
    v.kpis.played:SetPoint("TOPLEFT", 0, -76)
    v.kpis.zones:SetPoint("TOPLEFT", 172, -76)
    v.kpis.quests:SetPoint("TOPLEFT", 344, -76)
    v.kpis.wealth:SetPoint("TOPLEFT", 516, -76)

    -- Bottom Left (w = 314, h = 338): Top Zones + Fun Memory Card
    local zCard = C.CreateCard(v, 314, 240)
    zCard:SetPoint("TOPLEFT", 0, -150)
    _, v.zHint = AddCardHeader(zCard, L["最深足迹 TOP 5"], L["点击查看探索"])
    v.zoneBars = {}
    for i = 1, 5 do
        local bar = C.CreateHorizontalBarRow(zCard, 290, false)
        bar:SetPoint("TOPLEFT", 12, -34 - (i - 1) * 38)
        v.zoneBars[i] = bar
    end

    local memCard = C.CreateCard(v, 314, 90, C.COLORS.borderGold)
    memCard:SetPoint("TOPLEFT", 0, -398)
    AddCardHeader(memCard, L["艾泽拉斯生活彩蛋"], L["浮生录 >"], C.COLORS.textGold)
    memCard:EnableMouse(true)
    memCard:SetScript("OnMouseUp", function() AC.OpenTab("profile") end)
    v.memLine1 = memCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.memLine1:SetPoint("TOPLEFT", 12, -34)
    v.memLine1:SetWidth(290)
    v.memLine1:SetJustifyH("LEFT")
    v.memLine1:SetWordWrap(false)
    v.memLine1:SetTextColor(0.92, 0.86, 0.74)

    v.memLine2 = memCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.memLine2:SetPoint("TOPLEFT", 12, -56)
    v.memLine2:SetWidth(290)
    v.memLine2:SetJustifyH("LEFT")
    v.memLine2:SetWordWrap(false)
    v.memLine2:SetTextColor(0.56, 0.88, 0.82)

    -- Bottom Right (w = 360, h = 338): Highlights & Notes Timeline
    local tlCard = C.CreateCard(v, 360, 338)
    tlCard:SetPoint("TOPLEFT", 322, -150)
    _, v.tlHint = AddCardHeader(tlCard, L["旅途高光与随笔"], "")
    local tlArchBtn = C.CreatePillButton(tlCard, L["完整档案 >"], 74, 20, function()
        if AC.Drill then AC.Drill.Push("chronicle_archive", {}, L["编年史档案馆"]) end
    end)
    tlArchBtn:SetPoint("TOPRIGHT", -10, -7)
    v.tlHint:ClearAllPoints()
    v.tlHint:SetPoint("RIGHT", tlArchBtn, "LEFT", -8, 0)
    v.tlScroll = C.CreateScrollArea(tlCard, 340, 292)
    v.tlScroll:SetPoint("TOPLEFT", 10, -34)
    v.tlPool = {}

    function v:Refresh()
        local ov = AC.Analytics.GetOverview(selectedCharKey)
        if not ov then return end

        self.archTitle:SetText(string.format("%s · %s", ov.meta.name or L["艾泽拉斯旅人"], ov.archetypeTitle or L["艾泽拉斯旅人"]))
        local traitParts = {}
        for i = 1, math.min(3, #(ov.traits or {})) do
            local tr = ov.traits[i]
            if type(tr) == "table" and tr.tag then
                table.insert(traitParts, "◆ " .. tr.tag)
            elseif type(tr) == "string" then
                table.insert(traitParts, "◆ " .. tr)
            end
        end
        self.archTraits:SetText(#traitParts > 0 and table.concat(traitParts, "   ") or L["静默记录你的每一步艾泽拉斯物语"])

        self.kpis.played:SetData(string.format("%.1f h", (ov.totalPlayedSec or 0) / 3600),
            string.format(L["Lv.%d · 本级 %s"], ov.level or 1, AC.FormatShortDuration(ov.levelPlayedSec or 0)))
        self.kpis.played:SetTooltip(L["总冒险时长"], {
            L["来源：暴雪官方 /played 累计在线时长"],
            string.format(L["本级已冒险：%s"], AC.FormatDuration(ov.levelPlayedSec or 0)),
        })
        self.kpis.played:SetClickable(function()
            if AC.Drill then AC.Drill.Push("level_slice", { level = ov.level or 1 }, string.format(L["Lv.%d 成长切片"], ov.level or 1)) end
        end, L["点击查看当前等级完整成长切片 >"])

        self.kpis.zones:SetData(string.format(L["%d 张地图"], ov.zonesVisited or 0),
            string.format(L["坐鸟 %d 次 · %s"], ov.totalFlights or 0, AC.FormatShortDuration(ov.totalFlightSeconds or 0)))
        local zeLines = { L["来源：ForeverTale 记录期内野外足迹与航旅"] }
        if (ov.zoneExploreTotal or 0) > 0 then
            table.insert(zeLines, string.format(L["官方单图探索制霸：%d / %d 图"], ov.zoneExploreCompleted or 0, ov.zoneExploreTotal))
        end
        self.kpis.zones:SetTooltip(L["足迹与航旅"], zeLines)
        self.kpis.zones:SetClickable(function()
            if AC.Drill then AC.Drill.Push("flight_log", {}, L["完整航旅档案"]) end
        end, L["点击查看全部飞行航线流水 >"])

        self.kpis.quests:SetData(string.format(L["%d 任务"], ov.totalQuests or 0),
            string.format(L["击败 %d · 阵亡 %d"], ov.totalKills or 0, ov.totalDeaths or 0))
        if ov.hasOfficialStats then
            self.kpis.quests:SetTooltip(L["任务与征战（官方终身口径）"], {
                L["来源：暴雪官方生涯统计（全生命周期，与浮生录一致）"],
                string.format(L["插件记录期内：任务 %d · 经验斩怪 %d · 阵亡 %d"],
                    ov.trackedQuests or 0, ov.trackedKills or 0, ov.trackedDeaths or 0),
            })
        else
            self.kpis.quests:SetTooltip(L["任务与征战（记录期内）"], {
                L["来源：ForeverTale 安装后静默记录（等待官方统计同步）"],
            })
        end
        self.kpis.quests:SetClickable(function()
            AC.OpenTab("profile")
        end, L["点击进入「艾泽浮生录」查看生活志与首领墙 >"])

        local legSub
        if (ov.legacyPointsTotal or 0) > 0 then
            legSub = string.format(L["传承点 %d/%d"], ov.legacyPointsCompleted or 0, ov.legacyPointsTotal)
        elseif (ov.legacyTotal or 0) > 0 then
            legSub = string.format(L["传承 %d/%d"], ov.legacyCompleted or 0, ov.legacyTotal)
        else
            legSub = string.format(L["传承 %d 项"], ov.legacyCompleted or 0)
        end
        self.kpis.wealth:SetData(AC.FormatMoney(ov.moneyCopper or 0), legSub)
        local wealthLines = { L["来源：当前角色背包随身金币"] }
        if (ov.legacyPointsTotal or 0) > 0 then
            table.insert(wealthLines, string.format(L["战网传承点数：%d / %d（与 Y 面板同步）"], ov.legacyPointsCompleted or 0, ov.legacyPointsTotal))
        end
        if (ov.zoneExploreTotal or 0) > 0 then
            table.insert(wealthLines, string.format(L["单图探索制霸：%d / %d 图"], ov.zoneExploreCompleted or 0, ov.zoneExploreTotal))
        end
        self.kpis.wealth:SetTooltip(L["当前财富与传承"], wealthLines)
        self.kpis.wealth:SetClickable(function()
            if AC.Drill then AC.Drill.Push("heritage_pillars", {}, L["65传承与43探索"]) end
        end, L["点击下钻 65 传承板块与 43 图探索雷达 >"])

        -- Top 5 Zones
        local zones = ov.topZones or {}
        local maxSec = (zones[1] and zones[1].activeSec) or 1
        local accents = { "gold", "teal", "blue", "teal", "gold" }
        self.zHint:SetText(string.format(L["共踏足 %d 图"], ov.zonesVisited or 0))
        for i = 1, 5 do
            local z = zones[i]
            local bar = self.zoneBars[i]
            if z then
                bar:SetRow(
                    string.format("%d. %s", i, z.zone),
                    AC.FormatDuration(z.activeSec),
                    z.activeSec / math.max(1, maxSec),
                    accents[i],
                    nil,
                    z.zone,
                    { L["停留时长："] .. AC.FormatDuration(z.activeSec), string.format(L["任务 %d · 阵亡 %d"], z.quests or 0, z.deaths or 0) }
                )
                local targetZone, targetMapId = z.zone, z.mapId
                bar:SetScript("OnClick", function()
                    if AC.Drill then
                        AC.Drill.Push("zone_dossier", { zone = targetZone, mapId = targetMapId }, targetZone)
                    end
                end)
                bar:Show()
            else
                bar:Hide()
            end
        end

        -- Azeroth Life Easter Eggs (from Battle.net server-persisted career statistics)
        local ins = AC.Profile and AC.Profile.GetCareerInsights and AC.Profile.GetCareerInsights(selectedCharKey, "daily") or nil
        if ins and ((ins.mobsKilled or 0) > 0 or (ins.camps or 0) > 0 or (ins.bossTotal or 0) > 0) then
            self.memLine1:SetText(string.format(L["★ 露营 %d · 炉石 %d · 首领 %d/%d"],
                ins.camps or 0, ins.hearth or 0, ins.bossCleared or 0, ins.bossTotal or 0))
            self.memLine2:SetText(string.format(L["◆ 斩怪 %d · 绷带 %d · 溺水 %d · 阵亡 %d"],
                ins.mobsKilled or 0, ins.bandages or 0, ins.drownDeaths or 0, ins.deathsTotal or 0))
        else
            self.memLine1:SetText(L["★ 正在同步战网生涯统计数据..."])
            self.memLine2:SetText(L["◆ 点击进入艾泽浮生录查看生活志与首领墙"])
        end

        -- Highlights & Notes Timeline
        local db = select(1, AC.Analytics.GetCharacterDB(selectedCharKey))
        local allMs = (db and db.milestones) or {}
        local isSelfChar = (selectedCharKey == AC.charKey)
        self.tlHint:SetText(string.format(L["共 %d 条记录"], #allMs))
        ClearPool(self.tlPool)
        local ty = 0
        local idx = 0
        for i = #allMs, math.max(1, #allMs - 39), -1 do
            idx = idx + 1
            local m = allMs[i]
            local row = self.tlPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.tlScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(324, 38)
                C.ApplyBox(row, { 0.10, 0.088, 0.075, 0.85 }, { 0.28, 0.23, 0.16, 0.55 }, 1)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(18, 18)
                row.icon:SetPoint("LEFT", 8, 0)
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.title:SetPoint("TOPLEFT", 32, -5)
                row.title:SetWidth(262)
                row.title:SetJustifyH("LEFT")
                row.title:SetWordWrap(false)
                row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.meta:SetPoint("TOPLEFT", 32, -21)
                row.meta:SetWidth(262)
                row.meta:SetJustifyH("LEFT")
                row.meta:SetWordWrap(false)
                row.meta:SetTextColor(0.58, 0.52, 0.44)
                row.delBtn = CreateFrame("Button", nil, row)
                row.delBtn:SetSize(18, 18)
                row.delBtn:SetPoint("TOPRIGHT", -5, -4)
                row.delBtn.txt = row.delBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.delBtn.txt:SetPoint("CENTER", 0, 0)
                row.delBtn.txt:SetText("×")
                row.delBtn.txt:SetTextColor(0.68, 0.52, 0.46)
                row.delBtn:SetScript("OnEnter", function(s) s.txt:SetTextColor(0.98, 0.42, 0.36) end)
                row.delBtn:SetScript("OnLeave", function(s) s.txt:SetTextColor(0.68, 0.52, 0.46) end)
                self.tlPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ty)
            row.icon:SetTexture(MILESTONE_ICONS[m.type] or MILESTONE_ICONS.achievement)
            local isNote = (m.type == "custom_note")
            row.title:SetText((isNote and "★ " or "") .. (m.title or ""))
            if isNote then
                row.title:SetTextColor(0.97, 0.86, 0.52)
            else
                row.title:SetTextColor(0.92, 0.88, 0.78)
            end
            row.meta:SetText(string.format("Lv.%d · %s · %s", m.level or 1, m.zone or L["艾泽拉斯"], FormatShortDate(m.occurredAt or m.recordedAt)))
            if row.delBtn then
                if isNote and isSelfChar then
                    local nid, nts, ntit = m.id, m.occurredAt, m.title
                    row.delBtn:SetScript("OnClick", function()
                        if AC.DeleteCustomNote then
                            AC.DeleteCustomNote(nid, nts, ntit)
                        end
                    end)
                    row.delBtn:Show()
                else
                    row.delBtn:Hide()
                end
            end
            row:Show()
            ty = ty + 42
        end
        if idx == 0 then
            local emptyRow = self.tlPool[1]
            if not emptyRow then
                emptyRow = CreateFrame("Frame", nil, self.tlScroll.content)
                emptyRow:SetSize(324, 36)
                emptyRow.title = emptyRow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                emptyRow.title:SetPoint("LEFT", 8, 0)
                emptyRow.title:SetTextColor(0.62, 0.58, 0.50)
                self.tlPool[1] = emptyRow
            end
            emptyRow:ClearAllPoints()
            emptyRow:SetPoint("TOPLEFT", 0, 0)
            emptyRow.title:SetText(L["点击上方「+ 记随笔」写下你的第一条艾泽拉斯日记吧！"])
            emptyRow:Show()
            ty = 40
        end
        self.tlScroll:SetContentHeight(math.max(10, ty))
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 2: 足迹与航旅 (Leveling Curve + Zone Footprints + Flight Routes)
-- ----------------------------------------------------------------------------
local function BuildJourneyView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- Top Card (h = 194): Leveling Time Curve OR Detailed Level Log Toggle
    local topCard = C.CreateCard(v, CONTENT_W, 194)
    topCard:SetPoint("TOPLEFT", 0, 0)
    _, v.topHint = AddCardHeader(topCard, L["升级编年史（每级耗时）"], "")

    v.btnChartMode = C.CreatePillButton(topCard, L["耗时柱图"], 74, 22, function()
        journeyTopMode = "chart"
        v:Refresh()
    end)
    v.btnChartMode:SetPoint("TOPRIGHT", -94, -7)

    v.btnRowsMode = C.CreatePillButton(topCard, L["升级明细"], 74, 22, function()
        journeyTopMode = "rows"
        v:Refresh()
    end)
    v.btnRowsMode:SetPoint("TOPRIGHT", -12, -7)

    v.lvChart = C.CreateVerticalBarChart(topCard, CONTENT_W - 24, 150)
    v.lvChart:SetPoint("TOPLEFT", 12, -34)
    v.lvChart:SetOnBarClick(function(barData)
        local lv = barData and (barData.level or tonumber(tostring(barData.label or ""):match("(%d+)")))
        if lv and AC.Drill then
            AC.Drill.Push("level_slice", { level = lv }, string.format(L["Lv.%d 成长切片"], lv))
        end
    end)

    v.lvScroll = C.CreateScrollArea(topCard, CONTENT_W - 20, 150)
    v.lvScroll:SetPoint("TOPLEFT", 10, -34)
    v.lvPool = {}

    -- Bottom Left (w = 376, h = 286): Visited Zones & Exploration
    local zCard = C.CreateCard(v, 376, 286)
    zCard:SetPoint("TOPLEFT", 0, -202)
    _, v.zHint = AddCardHeader(zCard, L["地图停留足迹"], L["点击看单图档案"])
    v.zoneScroll = C.CreateScrollArea(zCard, 356, 242)
    v.zoneScroll:SetPoint("TOPLEFT", 10, -34)
    v.zonePool = {}

    -- Bottom Right (w = 298, h = 286): Flight Master Log
    local flCard = C.CreateCard(v, 298, 286, C.COLORS.borderGold)
    flCard:SetPoint("TOPLEFT", 384, -202)
    _, v.flHint = AddCardHeader(flCard, L["鸟点航旅档案"], "", C.COLORS.textBlue)
    local flAllBtn = C.CreatePillButton(flCard, L["完整流水 >"], 72, 20, function()
        if AC.Drill then AC.Drill.Push("flight_log", {}, L["完整航旅档案"]) end
    end)
    flAllBtn:SetPoint("TOPRIGHT", -10, -7)
    v.flHint:ClearAllPoints()
    v.flHint:SetPoint("RIGHT", flAllBtn, "LEFT", -8, 0)

    v.flSummary = flCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.flSummary:SetPoint("TOPLEFT", 12, -34)
    v.flSummary:SetWidth(274)
    v.flSummary:SetJustifyH("LEFT")
    v.flSummary:SetTextColor(0.86, 0.82, 0.72)

    v.flScroll = C.CreateScrollArea(flCard, 278, 212)
    v.flScroll:SetPoint("TOPLEFT", 10, -64)
    v.flPool = {}

    function v:Refresh()
        local lj = AC.Analytics.GetLevelJourney(selectedCharKey, 1, 60)
        local zf = AC.Analytics.GetZonesAndFlights(selectedCharKey)

        self.btnChartMode:SetActive(journeyTopMode == "chart")
        self.btnRowsMode:SetActive(journeyTopMode == "rows")
        self.lvChart:SetShown(journeyTopMode == "chart")
        self.lvScroll:SetShown(journeyTopMode == "rows")

        if journeyTopMode == "chart" then
            self.lvChart:SetData(lj.bars, "h", L["角色升级后将自动记录每级耗时"])
        else
            ClearPool(self.lvPool)
            local ry = 0
            for i = #lj.rows, 1, -1 do
                local item = lj.rows[i]
                local idx = #lj.rows - i + 1
                local row = self.lvPool[idx]
                if not row then
                    row = CreateFrame("Button", nil, self.lvScroll.content)
                    row:SetSize(CONTENT_W - 36, 24)
                    row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.left:SetPoint("LEFT", 6, 0)
                    row.left:SetWidth(450)
                    row.left:SetJustifyH("LEFT")
                    row.left:SetWordWrap(false)
                    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.right:SetPoint("RIGHT", -6, 0)
                    row.right:SetTextColor(0.66, 0.60, 0.50)
                    self.lvPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -ry)
                row.left:SetText(string.format("|cFFF2CC73Lv.%d|r  %s · %s", item.level, item.zone or "", item.triggerSource or ""))
                row.right:SetText(L["耗时 "] .. AC.FormatDuration(item.durationSec) .. " >")
                local sliceLv = math.max(1, (item.level or 2) - 1)
                row:SetScript("OnClick", function()
                    if AC.Drill then AC.Drill.Push("level_slice", { level = sliceLv }, string.format(L["Lv.%d 成长切片"], sliceLv)) end
                end)
                row:Show()
                ry = ry + 26
            end
            self.lvScroll:SetContentHeight(math.max(10, ry))
        end

        -- Zones
        ClearPool(self.zonePool)
        local zy = 0
        local zones = zf.zones or {}
        local maxSec = (zones[1] and zones[1].activeSec) or 1
        self.zHint:SetText(string.format(L["共 %d 图"], #zones))
        local accents = { "gold", "teal", "blue" }
        for idx, z in ipairs(zones) do
            local bar = self.zonePool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.zoneScroll.content, 340, false)
                self.zonePool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -zy)

            local exp = AC.Heritage and AC.Heritage.GetExploreByZone(z.zone) or nil
            local expTag = ""
            local tipLines = { L["停留时长："] .. AC.FormatDuration(z.activeSec) }
            if exp then
                if exp.completed then
                    expTag = L["  |cFFF2CC73[★ 制霸]|r"]
                else
                    expTag = string.format("  |cFF7DE0D6[%d/%d]|r", exp.cur, exp.max)
                    if #(exp.missing or {}) > 0 then
                        table.insert(tipLines, L["还差："] .. table.concat(exp.missing, "、", 1, math.min(5, #exp.missing)))
                    end
                end
            end

            bar:SetRow(
                string.format("%d. %s%s", idx, z.zone, expTag),
                AC.FormatDuration(z.activeSec),
                z.activeSec / math.max(1, maxSec),
                (exp and exp.completed) and "gold" or accents[((idx - 1) % 3) + 1],
                nil,
                z.zone,
                tipLines
            )
            local targetZone, targetMapId = z.zone, z.mapId
            bar:SetScript("OnClick", function()
                if AC.Drill then
                    AC.Drill.Push("zone_dossier", { zone = targetZone, mapId = targetMapId }, targetZone)
                elseif exp then
                    InspectChallengeInCatalog(exp.id, "explore")
                end
            end)
            bar:Show()
            zy = zy + 33
        end
        self.zoneScroll:SetContentHeight(math.max(10, zy))

        -- Flights
        local fl = zf.flights or { totalFlights = 0, totalSeconds = 0, totalCostCopper = 0, routes = {} }
        self.flHint:SetText(string.format(L["%d 航次"], fl.totalFlights or 0))
        local flCostPart = (fl.totalCostCopper or 0) > 0 and (L[" · 车费 "] .. AC.FormatMoney(fl.totalCostCopper)) or ""
        self.flSummary:SetText(L["累计空中 "] .. AC.FormatDuration(fl.totalSeconds or 0) .. flCostPart)

        ClearPool(self.flPool)
        local fy = 0
        for idx, r in ipairs(fl.routes or {}) do
            local row = self.flPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.flScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(262, 36)
                C.ApplyBox(row, { 0.10, 0.088, 0.076, 0.85 }, { 0.28, 0.23, 0.16, 0.60 }, 1)
                row.top = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.top:SetPoint("TOPLEFT", 8, -5)
                row.top:SetWidth(246)
                row.top:SetJustifyH("LEFT")
                row.top:SetWordWrap(false)
                row.bot = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.bot:SetPoint("TOPLEFT", 8, -20)
                row.bot:SetTextColor(0.62, 0.72, 0.82)
                self.flPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -fy)
            row.top:SetText(r.route)
            row.top:SetTextColor(0.94, 0.88, 0.76)
            local rCost = (r.totalCost or 0) > 0 and (" · " .. AC.FormatMoney(r.totalCost)) or ""
            row.bot:SetText(string.format(L["%d 次 · 累计 %s%s"],
                r.count or 0, AC.FormatShortDuration(r.totalSec or 0), rCost))
            row:Show()
            fy = fy + 40
        end
        if #(fl.routes or {}) == 0 then
            local empty = self.flPool[1]
            if not empty then
                empty = CreateFrame("Frame", nil, self.flScroll.content)
                empty:SetSize(262, 36)
                empty.top = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                empty.top:SetPoint("TOPLEFT", 4, -4)
                empty.top:SetWidth(252)
                empty.top:SetJustifyH("LEFT")
                empty.top:SetTextColor(0.62, 0.58, 0.50)
                self.flPool[1] = empty
            end
            empty:ClearAllPoints()
            empty:SetPoint("TOPLEFT", 0, 0)
            empty.top:SetText(L["乘坐一次狮鹫或双足飞龙后，\n这里将自动记录你的常飞航线与空中时长。"])
            empty:Show()
            fy = 44
        end
        self.flScroll:SetContentHeight(math.max(10, fy))
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 4: 财富账本 (Gold KPIs + Category Breakdown + Biggest Expenses)
-- ----------------------------------------------------------------------------
local function BuildGoldView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    v.kpis = {
        bal = C.CreateKPICard(v, 164, 66, L["当前余额"], C.COLORS.textGold, C.COLORS.borderGold),
        inc = C.CreateKPICard(v, 164, 66, L["记录期收入"], C.COLORS.textTeal),
        exp = C.CreateKPICard(v, 164, 66, L["记录期支出"], C.COLORS.textRed),
        net = C.CreateKPICard(v, 164, 66, L["记录期净收支"], C.COLORS.textGreen),
    }
    v.kpis.bal:SetPoint("TOPLEFT", 0, 0)
    v.kpis.inc:SetPoint("TOPLEFT", 172, 0)
    v.kpis.exp:SetPoint("TOPLEFT", 344, 0)
    v.kpis.net:SetPoint("TOPLEFT", 516, 0)

    -- Left: Category Breakdown
    local catCard = C.CreateCard(v, 356, 414)
    catCard:SetPoint("TOPLEFT", 0, -76)
    _, v.catHint = AddCardHeader(catCard, L["收支来源分类"], "")
    v.catScroll = C.CreateScrollArea(catCard, 336, 368)
    v.catScroll:SetPoint("TOPLEFT", 10, -34)
    v.catPool = {}

    -- Right Top: Balance by Level Chart
    local balCard = C.CreateCard(v, 318, 196)
    balCard:SetPoint("TOPLEFT", 364, -76)
    AddCardHeader(balCard, L["各等级资产走势 (G)"], "")
    v.balChart = C.CreateVerticalBarChart(balCard, 296, 152)
    v.balChart:SetPoint("TOPLEFT", 10, -34)
    v.balChart:SetOnBarClick(function(barData)
        local lv = barData and (barData.level or tonumber(tostring(barData.label or ""):match("(%d+)")))
        if lv and AC.Drill then
            AC.Drill.Push("gold_ledger", { level = lv, category = "all", direction = "all" }, string.format(L["Lv.%d 金币流水"], lv))
        end
    end)

    -- Right Bottom: Biggest Expenses
    local expCard = C.CreateCard(v, 318, 210)
    expCard:SetPoint("TOPLEFT", 364, -280)
    AddCardHeader(expCard, L["单笔大额开销 TOP 8"], "")
    v.expScroll = C.CreateScrollArea(expCard, 298, 166)
    v.expScroll:SetPoint("TOPLEFT", 10, -34)
    v.expPool = {}

    v.kpis.bal:SetClickable(function()
        if AC.Drill then AC.Drill.Push("gold_ledger", { category = "all", direction = "all", resetLevel = true }, L["全部金币流水"]) end
    end, L["点击查看全部逐笔金币流水 >"])
    v.kpis.inc:SetClickable(function()
        if AC.Drill then AC.Drill.Push("gold_ledger", { category = "all", direction = "in", resetLevel = true }, L["全部收入流水"]) end
    end, L["点击查看收入明细与最大单笔收入 >"])
    v.kpis.exp:SetClickable(function()
        if AC.Drill then AC.Drill.Push("gold_ledger", { category = "all", direction = "out", resetLevel = true }, L["全部支出流水"]) end
    end, L["点击查看支出明细与大额开销 >"])
    v.kpis.net:SetClickable(function()
        if AC.Drill then AC.Drill.Push("gold_ledger", { category = "all", direction = "all", resetLevel = true }, L["全部金币流水"]) end
    end, L["点击下钻逐笔收支账本 >"])

    function v:Refresh()
        local ga = AC.Analytics.GetGoldAnalytics(selectedCharKey)
        self.kpis.bal:SetData(AC.FormatMoney(ga.currentCopper), ga.richestDay and (L["最富日 "] .. ga.richestDay) or L["稳步积累中"])
        self.kpis.inc:SetData("+" .. AC.FormatMoney(ga.totalIn), L["任务/拾取/售卖等"])
        self.kpis.exp:SetData("-" .. AC.FormatMoney(ga.totalOut), L["修理/训练/飞行等"])
        self.kpis.net:SetData(AC.FormatSignedMoney(ga.netCopper), (ga.netCopper or 0) >= 0 and L["收支盈余"] or L["重金投入"])

        ClearPool(self.catPool)
        local gy = 0
        local maxAmt = 1
        for _, c in ipairs(ga.categories or {}) do
            maxAmt = math.max(maxAmt, c.income or 0, c.expense or 0)
        end
        self.catHint:SetText(string.format(L["%d 个分类 · 点击查流水"], #(ga.categories or {})))
        for idx, c in ipairs(ga.categories or {}) do
            local bar = self.catPool[idx]
            if not bar then
                bar = C.CreateHorizontalBarRow(self.catScroll.content, 320, false)
                self.catPool[idx] = bar
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, -gy)
            local net = (c.income or 0) - (c.expense or 0)
            bar:SetRow(c.label or c.category or L["其他"], AC.FormatSignedMoney(net),
                math.max(c.income or 0, c.expense or 0) / maxAmt, net >= 0 and "teal" or "red",
                nil, c.label,
                { L["收入：+"] .. AC.FormatMoney(c.income or 0), L["支出：-"] .. AC.FormatMoney(c.expense or 0) })
            local catKey, catLbl = c.category or "other", c.label or L["其他"]
            bar:SetScript("OnClick", function()
                if AC.Drill then
                    AC.Drill.Push("gold_ledger", { category = catKey, direction = "all", resetLevel = true }, catLbl)
                end
            end)
            bar:Show()
            gy = gy + 33
        end
        self.catScroll:SetContentHeight(math.max(10, gy))

        self.balChart:SetData(ga.levelBars or {}, "g", L["冒险途中自动记录资产快照"])

        ClearPool(self.expPool)
        local ey = 0
        for idx, e in ipairs(ga.biggestExpenses or {}) do
            local row = self.expPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.expScroll.content)
                row:SetSize(282, 24)
                row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.left:SetPoint("LEFT", 4, 0)
                row.left:SetWidth(196)
                row.left:SetJustifyH("LEFT")
                row.left:SetWordWrap(false)
                row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.right:SetPoint("RIGHT", -4, 0)
                row.right:SetTextColor(0.96, 0.50, 0.44)
                self.expPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -ey)
            row.left:SetText(string.format("Lv.%d %s · %s", e.level or 1, e.label or L["支出"], e.zone or ""))
            row.right:SetText("-" .. AC.FormatMoney(e.amount or 0))
            row:Show()
            ey = ey + 26
        end
        self.expScroll:SetContentHeight(math.max(10, ey))
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 5: 兵器谱 (Blizzard Transmog Codex + Equipment Lifetime + Evolution)
-- ----------------------------------------------------------------------------
local function ShowGearTooltip(owner, itemLink, extraLines)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local shownLink = false
    if type(itemLink) == "string" and itemLink ~= "" and GameTooltip.SetHyperlink then
        local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, itemLink)
        shownLink = ok
    end
    if not shownLink and extraLines and #extraLines > 0 then
        GameTooltip:AddLine(extraLines[1], 0.96, 0.84, 0.50)
        for i = 2, #extraLines do
            GameTooltip:AddLine(extraLines[i], 0.80, 0.78, 0.72, true)
        end
    elseif shownLink and extraLines and #extraLines > 0 then
        GameTooltip:AddLine(" ")
        for i = 1, #extraLines do
            GameTooltip:AddLine(extraLines[i], 0.94, 0.80, 0.44, true)
        end
    end
    GameTooltip:Show()
end

local function BuildArmoryView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- Top 4 KPI Cards (h = 64)
    v.kpis = {
        weapon  = C.CreateKPICard(v, 164, 64, L["武器外观收录"], C.COLORS.textGold, C.COLORS.borderGold),
        armor   = C.CreateKPICard(v, 164, 64, L["护甲外观收录"], C.COLORS.textTeal),
        owned   = C.CreateKPICard(v, 164, 64, L["已收录实得装备"], C.COLORS.textWarm),
        bestWep = C.CreateKPICard(v, 164, 64, L["最久陪伴武器"], C.COLORS.textGreen),
    }
    v.kpis.weapon:SetPoint("TOPLEFT", 0, 0)
    v.kpis.armor:SetPoint("TOPLEFT", 172, 0)
    v.kpis.owned:SetPoint("TOPLEFT", 344, 0)
    v.kpis.bestWep:SetPoint("TOPLEFT", 516, 0)

    -- Sub-tab & Filter Row (y = -72, h = 26)
    v.subBtns = {}
    local subDefs = {
        { key = "codex",       label = L["百兵图鉴"],   w = 82 },
        { key = "lifetime",    label = L["传家宝寿命"], w = 90 },
        { key = "history",     label = L["换装进化史"], w = 90 },
        { key = "collections", label = L["坐骑与藏品"], w = 90 },
    }
    local sx = 0
    for _, sd in ipairs(subDefs) do
        local b = C.CreatePillButton(v, sd.label, sd.w, 24, function()
            armorySubTab = sd.key
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", sx, -72)
        v.subBtns[sd.key] = b
        sx = sx + sd.w + 6
    end

    -- Category filter pills (only shown in codex sub-tab)
    v.filterBar = CreateFrame("Frame", nil, v)
    v.filterBar:SetSize(280, 24)
    v.filterBar:SetPoint("TOPRIGHT", 0, -72)
    v.filterBtns = {}
    local fDefs = {
        { key = "weapon", label = L["仅武器"], w = 62 },
        { key = "armor",  label = L["仅护甲"], w = 62 },
        { key = "all",    label = L["全部"],   w = 52 },
    }
    local fx = 34
    for _, fd in ipairs(fDefs) do
        local fb = C.CreatePillButton(v.filterBar, fd.label, fd.w, 24, function()
            armoryCatFilter = fd.key
            selectedArmoryCatId = nil
            v:Refresh()
        end)
        fb:SetPoint("LEFT", fx, 0)
        v.filterBtns[fd.key] = fb
        fx = fx + fd.w + 6
    end
    local refBtn = C.CreatePillButton(v.filterBar, L["刷新"], 52, 24, function()
        if AC.Armory then
            AC.Armory.ScanEquippedSlots(false)
            AC.Armory.ScanTransmogCollection(true)
        end
        v:Refresh()
    end)
    refBtn:SetPoint("RIGHT", 0, 0)

    -- Sub Panel 1: Codex (Left Categories + Right Collected Items)
    local pCodex = CreateFrame("Frame", nil, v)
    pCodex:SetPoint("TOPLEFT", 0, -104)
    pCodex:SetSize(CONTENT_W, 386)

    local catCard = C.CreateCard(pCodex, 294, 386)
    catCard:SetPoint("TOPLEFT", 0, 0)
    _, v.catHint = AddCardHeader(catCard, L["装备分类图鉴"], L["点击查看已收集"])
    v.catScroll = C.CreateScrollArea(catCard, 274, 342)
    v.catScroll:SetPoint("TOPLEFT", 10, -34)
    v.catPool = {}

    local itemCard = C.CreateCard(pCodex, 380, 386, C.COLORS.borderGold)
    itemCard:SetPoint("TOPLEFT", 302, 0)
    v.itemTitle, v.itemHint = AddCardHeader(itemCard, L["已收录外观清单"], "", C.COLORS.textGold)
    v.codexDeepBtn = C.CreatePillButton(itemCard, L["深挖未收集 >"], 86, 20, function()
        if selectedArmoryCatId and AC.Drill then
            AC.Drill.Push("wardrobe_cat", { catId = selectedArmoryCatId, mode = "all" }, L["衣柜外观深挖"])
        end
    end, true)
    v.codexDeepBtn:SetPoint("TOPRIGHT", -10, -7)
    v.itemHint:ClearAllPoints()
    v.itemHint:SetPoint("RIGHT", v.codexDeepBtn, "LEFT", -8, 0)
    v.itemScroll = C.CreateScrollArea(itemCard, 360, 342)
    v.itemScroll:SetPoint("TOPLEFT", 10, -34)
    v.itemPool = {}

    -- Sub Panel 2: Lifetime Ranking
    local pLife = CreateFrame("Frame", nil, v)
    pLife:SetPoint("TOPLEFT", 0, -104)
    pLife:SetSize(CONTENT_W, 386)
    local lifeCard = C.CreateCard(pLife, CONTENT_W, 386, C.COLORS.borderGold)
    lifeCard:SetPoint("TOPLEFT", 0, 0)
    _, v.lifeHint = AddCardHeader(lifeCard, L["陪你走过最久的装备（传家宝排行）"], L["在线穿戴实时累计"], C.COLORS.textGold)
    v.lifeScroll = C.CreateScrollArea(lifeCard, CONTENT_W - 20, 342)
    v.lifeScroll:SetPoint("TOPLEFT", 10, -34)
    v.lifePool = {}

    -- Sub Panel 3: Swap Evolution Timeline
    local pHist = CreateFrame("Frame", nil, v)
    pHist:SetPoint("TOPLEFT", 0, -104)
    pHist:SetSize(CONTENT_W, 386)
    local histCard = C.CreateCard(pHist, CONTENT_W, 386)
    histCard:SetPoint("TOPLEFT", 0, 0)
    _, v.histHint = AddCardHeader(histCard, L["1–60 级武器与蓝紫装换装进化史"], L["按时间倒序"])
    v.histScroll = C.CreateScrollArea(histCard, CONTENT_W - 20, 342)
    v.histScroll:SetPoint("TOPLEFT", 10, -34)
    v.histPool = {}

    -- Sub Panel 4: Mounts / Pets / Toys Collections
    local pCol = CreateFrame("Frame", nil, v)
    pCol:SetPoint("TOPLEFT", 0, -104)
    pCol:SetSize(CONTENT_W, 386)

    v.colKpis = {
        mounts = C.CreateKPICard(pCol, 222, 64, L["坐骑收藏"], C.COLORS.textGold, C.COLORS.borderGold),
        pets   = C.CreateKPICard(pCol, 222, 64, L["小宠物收藏"], C.COLORS.textTeal),
        toys   = C.CreateKPICard(pCol, 222, 64, L["玩具箱收藏"], C.COLORS.textBlue),
    }
    v.colKpis.mounts:SetPoint("TOPLEFT", 0, 0)
    v.colKpis.pets:SetPoint("TOPLEFT", 230, 0)
    v.colKpis.toys:SetPoint("TOPLEFT", 460, 0)

    v.colKpis.mounts:SetClickable(function()
        if AC.Drill then AC.Drill.Push("mounts", { filter = "all" }, L["坐骑图鉴"]) end
    end, L["点击下钻坐骑来源拆解、未收集列表与一键召唤 >"])
    v.colKpis.pets:SetClickable(function()
        if AC.Drill then AC.Drill.Push("pets", {}, L["小宠物生态"]) end
    end, L["点击下钻 10 大宠物家族与一键召唤 >"])
    v.colKpis.toys:SetClickable(function()
        if AC.Drill then AC.Drill.Push("toys", {}, L["玩具箱图鉴"]) end
    end, L["点击下钻完整玩具箱检索 >"])

    v.kpis.weapon:SetClickable(function()
        if AC.Drill then
            if selectedArmoryCatId then
                AC.Drill.Push("wardrobe_cat", { catId = selectedArmoryCatId, mode = "all" }, L["衣柜外观深挖"])
            else
                AC.Drill.Push("transmog_sets", {}, L["经典套装雷达"])
            end
        end
    end, L["点击下钻衣柜已收集/未收集明细与暴雪试衣间 >"])
    v.kpis.armor:SetClickable(function()
        if AC.Drill then AC.Drill.Push("transmog_sets", {}, L["经典套装雷达"]) end
    end, L["点击查看经典套装收集进度与缺件雷达 >"])
    v.kpis.owned:SetClickable(function()
        if AC.Drill then AC.Drill.Push("slot_lineage", { slotId = nil }, L["全身装备进化链"]) end
    end, L["点击查看全部实得装备进化链与试穿 >"])
    v.kpis.bestWep:SetClickable(function()
        if AC.Drill then AC.Drill.Push("slot_lineage", { slotId = 16 }, L["主手武器进化链"]) end
    end, L["点击查看主手武器 1–60 级换装进化链 >"])

    local colCard = C.CreateCard(pCol, CONTENT_W, 314)
    colCard:SetPoint("TOPLEFT", 0, -72)
    _, v.colHint = AddCardHeader(colCard, L["已收藏坐骑 / 宠物 / 玩具清单"], L["跟随战网账号永久保存"])
    v.colScroll = C.CreateScrollArea(colCard, CONTENT_W - 20, 270)
    v.colScroll:SetPoint("TOPLEFT", 10, -34)
    v.colPool = {}

    v.subPanels = { codex = pCodex, lifetime = pLife, history = pHist, collections = pCol }

    function v:RefreshCodexDetail(catObj, data)
        ClearPool(self.itemPool)
        if not catObj then
            self.itemTitle:SetText(L["已收录外观清单"])
            self.itemHint:SetText(L["请先点选左侧分类"])
            self.itemScroll:SetContentHeight(10)
            return
        end
        self.itemTitle:SetText(string.format("%s（%d / %d · %d%%）", catObj.name, catObj.collected, catObj.total, catObj.pct))

        local list = {}
        if data.isLive and AC.Armory then
            list = AC.Armory.GetCategoryCollectedItems(catObj.id) or {}
        end
        -- Fallback to personal gearCatalog matching this equipType if transmog source details are empty
        if #list == 0 then
            for _, rec in ipairs(data.lifetimeList or {}) do
                if rec.equipType == catObj.name or rec.slotName == catObj.name then
                    local codexSub
                    if rec.originType == "baseline" then
                        codexSub = string.format(L["自 Lv.%d 起建档追踪"], rec.firstLevel or 1)
                    elseif rec.originType == "loot" then
                        codexSub = string.format(L["Lv.%d 入手于 %s"], rec.firstLevel or 1, rec.firstZone or L["艾泽拉斯"])
                    else
                        codexSub = string.format(L["Lv.%d 披挂于 %s"], rec.firstLevel or 1, rec.firstZone or L["艾泽拉斯"])
                    end
                    table.insert(list, {
                        itemId = rec.itemId,
                        name = rec.name,
                        link = rec.link,
                        icon = rec.icon,
                        quality = rec.quality,
                        subText = codexSub,
                    })
                end
            end
        end

        self.itemHint:SetText(string.format(L["已展示 %d 件 · 悬停看属性"], #list))
        local iy = 0
        for idx, it in ipairs(list) do
            local row = self.itemPool[idx]
            if not row then
                row = CreateFrame("Button", nil, self.itemScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(344, 34)
                C.ApplyBox(row, { 0.10, 0.088, 0.075, 0.88 }, { 0.30, 0.24, 0.16, 0.65 }, 1)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(22, 22)
                row.icon:SetPoint("LEFT", 7, 0)
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.name:SetPoint("TOPLEFT", 35, -5)
                row.name:SetWidth(296)
                row.name:SetJustifyH("LEFT")
                row.name:SetWordWrap(false)
                row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.sub:SetPoint("TOPLEFT", 35, -19)
                row.sub:SetWidth(296)
                row.sub:SetJustifyH("LEFT")
                row.sub:SetWordWrap(false)
                row.sub:SetTextColor(0.58, 0.54, 0.46)
                self.itemPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -iy)
            row.icon:SetTexture(it.icon or "Interface\\Icons\\INV_Sword_04")
            local r, g, b = AC.Armory.GetQualityColor(it.quality)
            row.name:SetText(it.name or L["未知装备"])
            row.name:SetTextColor(r, g, b)
            local subInfo = it.subText
            if not subInfo then
                subInfo = (it.itemLevel and it.itemLevel > 0) and (L["物品等级 "] .. tostring(it.itemLevel)) or L["战网衣柜已解锁"]
            end
            row.sub:SetText(subInfo)
            row:SetScript("OnEnter", function(s)
                s:SetBackdropBorderColor(0.86, 0.68, 0.30, 0.95)
                ShowGearTooltip(s, it.link, { L["★ ForeverTale · 兵器谱已收录"] })
            end)
            row:SetScript("OnLeave", function(s)
                s:SetBackdropBorderColor(0.30, 0.24, 0.16, 0.65)
                if GameTooltip then GameTooltip:Hide() end
            end)
            local itemLinkSnap = it.link
            row:SetScript("OnClick", function()
                if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() and itemLinkSnap and itemLinkSnap ~= "" and AC.DeepData then
                    AC.DeepData.TryInsertChatLink(itemLinkSnap)
                elseif AC.DeepData and itemLinkSnap and itemLinkSnap ~= "" then
                    AC.DeepData.TryDressUp(itemLinkSnap, 0)
                end
            end)
            row:Show()
            iy = iy + 38
        end
        if #list == 0 then
            local empty = self.itemPool[1]
            if not empty then
                empty = CreateFrame("Frame", nil, self.itemScroll.content)
                empty:SetSize(344, 42)
                empty.name = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                empty.name:SetPoint("TOPLEFT", 8, -8)
                empty.name:SetWidth(328)
                empty.name:SetJustifyH("LEFT")
                empty.name:SetTextColor(0.62, 0.58, 0.50)
                self.itemPool[1] = empty
            end
            empty:ClearAllPoints()
            empty:SetPoint("TOPLEFT", 0, 0)
            empty.name:SetText(catObj.collected > 0
                and L["该分类已解锁外观暂未缓存物品明细，稍后点右上角「刷新」即可加载。"]
                or L["该分类尚待解锁第一件外观，冒险途中装备即可自动收录！"])
            if empty.icon then empty.icon:Hide() end
            if empty.sub then empty.sub:SetText("") end
            empty:Show()
            iy = 46
        else
            if self.itemPool[1] and self.itemPool[1].icon then self.itemPool[1].icon:Show() end
        end
        self.itemScroll:SetContentHeight(math.max(10, iy))
    end

    function v:Refresh()
        if not AC.Armory then return end
        local data = AC.Armory.GetSummary(selectedCharKey)

        local wPct = data.weaponTotal > 0 and math.floor((data.weaponCollected / data.weaponTotal) * 100 + 0.5) or 0
        local aPct = data.armorTotal > 0 and math.floor((data.armorCollected / data.armorTotal) * 100 + 0.5) or 0
        self.kpis.weapon:SetData(
            data.weaponTotal > 0 and string.format("%d / %d", data.weaponCollected, data.weaponTotal) or "--",
            string.format(L["武器收集率 %d%%"], wPct)
        )
        if data.armorTotal > 0 then
            self.kpis.armor:SetData(
                string.format("%d / %d", data.armorCollected, data.armorTotal),
                string.format(L["护甲收集率 %d%%"], aPct)
            )
        else
            local armorOwned = 0
            for _, rec in ipairs(data.lifetimeList or {}) do
                if not rec.isWeapon then armorOwned = armorOwned + 1 end
            end
            self.kpis.armor:SetData(
                string.format(L["%d 件实穿"], armorOwned),
                L["随身护甲建档统计"]
            )
        end
        local qc = data.qualityCounts or {}
        self.kpis.owned:SetData(
            string.format(L["%d 件"], data.totalOwned or 0),
            string.format(L["紫%d · 蓝%d · 绿%d"], qc[4] or 0, qc[3] or 0, qc[2] or 0)
        )
        if data.topWeapon then
            self.kpis.bestWep:SetData(
                data.topWeapon.name or L["武器"],
                string.format(L["%s · 斩 %d"], AC.FormatShortDuration(data.topWeapon.equippedSec or 0), data.topWeapon.killsWith or 0)
            )
        else
            self.kpis.bestWep:SetData(L["记录中"], L["装备武器后自动累计"])
        end

        for k, b in pairs(self.subBtns) do b:SetActive(k == armorySubTab) end
        for k, p in pairs(self.subPanels) do p:SetShown(k == armorySubTab) end
        self.filterBar:SetShown(armorySubTab == "codex")

        if armorySubTab == "codex" then
            for k, fb in pairs(self.filterBtns) do fb:SetActive(k == armoryCatFilter) end

            local filteredCats = {}
            for _, cat in ipairs(data.categories or {}) do
                if armoryCatFilter == "all"
                    or (armoryCatFilter == "weapon" and cat.isWeapon)
                    or (armoryCatFilter == "armor" and not cat.isWeapon) then
                    table.insert(filteredCats, cat)
                end
            end

            self.catHint:SetText(string.format(L["%d 类 · 点选查看"], #filteredCats))
            ClearPool(self.catPool)
            local selectedObj = nil
            local cy = 0
            for idx, cat in ipairs(filteredCats) do
                if not selectedArmoryCatId then selectedArmoryCatId = cat.id end
                if cat.id == selectedArmoryCatId then selectedObj = cat end

                local row = self.catPool[idx]
                if not row then
                    row = C.CreateHorizontalBarRow(self.catScroll.content, 258, false)
                    self.catPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -cy)
                local isSel = (cat.id == selectedArmoryCatId)
                local prefix = isSel and "★ " or ""
                row:SetRow(
                    prefix .. cat.name,
                    string.format("%d/%d (%d%%)", cat.collected, cat.total, cat.pct),
                    cat.total > 0 and (cat.collected / cat.total) or 0,
                    isSel and "gold" or (cat.isWeapon and "teal" or "blue")
                )
                row:SetScript("OnClick", function()
                    selectedArmoryCatId = cat.id
                    v:Refresh()
                end)
                row:Show()
                cy = cy + 33
            end
            if not selectedObj and filteredCats[1] then
                selectedObj = filteredCats[1]
                selectedArmoryCatId = selectedObj.id
            end
            self.catScroll:SetContentHeight(math.max(10, cy))
            self:RefreshCodexDetail(selectedObj, data)

        elseif armorySubTab == "lifetime" then
            local list = data.lifetimeList or {}
            self.lifeHint:SetText(string.format(L["共 %d 件装备建档 · 悬停看属性"], #list))
            ClearPool(self.lifePool)
            local ly = 0
            for idx, rec in ipairs(list) do
                local row = self.lifePool[idx]
                if not row then
                    row = CreateFrame("Button", nil, self.lifeScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row:SetSize(CONTENT_W - 36, 44)
                    C.ApplyBox(row, { 0.10, 0.088, 0.075, 0.88 }, { 0.30, 0.24, 0.16, 0.62 }, 1)
                    row.icon = row:CreateTexture(nil, "ARTWORK")
                    row.icon:SetSize(26, 26)
                    row.icon:SetPoint("LEFT", 8, 0)
                    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.name:SetPoint("TOPLEFT", 42, -6)
                    row.name:SetWidth(340)
                    row.name:SetJustifyH("LEFT")
                    row.name:SetWordWrap(false)
                    row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.sub:SetPoint("TOPLEFT", 42, -25)
                    row.sub:SetWidth(360)
                    row.sub:SetJustifyH("LEFT")
                    row.sub:SetWordWrap(false)
                    row.sub:SetTextColor(0.62, 0.58, 0.50)
                    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.right:SetPoint("TOPRIGHT", -10, -7)
                    row.right:SetTextColor(0.95, 0.80, 0.42)
                    row.right2 = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.right2:SetPoint("BOTTOMRIGHT", -10, 7)
                    row.right2:SetTextColor(0.50, 0.88, 0.82)
                    self.lifePool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -ly)
                row.icon:SetTexture(rec.icon or "Interface\\Icons\\INV_Sword_04")
                local r, g, b = AC.Armory.GetQualityColor(rec.quality)
                local slotLbl = (rec.equipType and rec.equipType ~= "") and L[rec.equipType] or (AC.Armory.GetSlotLabel and AC.Armory.GetSlotLabel(rec.slotName, rec.slotId) or (rec.slotName or ""))
                local isWornNow = data.isLive and AC.Armory.IsItemEquipped and AC.Armory.IsItemEquipped(rec.itemId)
                local wornTag = isWornNow and ("  |cFF4ADE80" .. L["佩戴中"] .. "|r") or ""
                row.name:SetText(string.format("%d. %s  [%s]%s", idx, rec.name or L["装备"], slotLbl, wornTag))
                row.name:SetTextColor(r, g, b)

                local minLv = rec.minLevel or rec.firstLevel or 1
                local maxLv = rec.maxLevel or rec.firstLevel or 1
                local originSub, originTip
                if rec.originType == "baseline" then
                    originSub = string.format(L["建档时已在身（自 Lv.%d 起追踪） · 伴随 Lv.%d–%d"],
                        rec.firstLevel or minLv, minLv, maxLv)
                    originTip = string.format(L["建档追踪起点：Lv.%d（安装插件前已佩戴）"], rec.firstLevel or minLv)
                elseif rec.originType == "loot" then
                    originSub = string.format(L["Lv.%d 入手于 %s · 伴随等级 Lv.%d–%d"],
                        rec.firstLevel or minLv, rec.firstZone or L["艾泽拉斯"], minLv, maxLv)
                    originTip = string.format(L["入手地点：Lv.%d · %s"], rec.firstLevel or minLv, rec.firstZone or L["艾泽拉斯"])
                else
                    originSub = string.format(L["Lv.%d 披挂于 %s · 伴随等级 Lv.%d–%d"],
                        rec.firstLevel or minLv, rec.firstZone or L["艾泽拉斯"], minLv, maxLv)
                    originTip = string.format(L["首次佩戴：Lv.%d · %s"], rec.firstLevel or minLv, rec.firstZone or L["艾泽拉斯"])
                end
                row.sub:SetText(originSub)
                row.right:SetText(L["陪伴 "] .. AC.FormatDuration(rec.equippedSec or 0))
                row.right2:SetText(string.format(L["并肩击败 %d 敌手"], rec.killsWith or 0))
                row:SetScript("OnEnter", function(s)
                    s:SetBackdropBorderColor(0.86, 0.68, 0.30, 0.95)
                    ShowGearTooltip(s, rec.link, {
                        string.format(L["★ 陪伴时长：%s · 并肩击败 %d 敌手"], AC.FormatDuration(rec.equippedSec or 0), rec.killsWith or 0),
                        originTip,
                    })
                end)
                row:SetScript("OnLeave", function(s)
                    s:SetBackdropBorderColor(0.30, 0.24, 0.16, 0.62)
                    if GameTooltip then GameTooltip:Hide() end
                end)
                local targetSlotId = rec.slotId
                local targetSlotName = slotLbl
                row:SetScript("OnClick", function()
                    if AC.Drill then
                        AC.Drill.Push("slot_lineage", { slotId = targetSlotId }, targetSlotName .. L["进化链"])
                    end
                end)
                row:Show()
                ly = ly + 48
            end
            self.lifeScroll:SetContentHeight(math.max(10, ly))

        elseif armorySubTab == "history" then
            local hist = data.history or {}
            self.histHint:SetText(string.format(L["共 %d 次换装记录"], #hist))
            ClearPool(self.histPool)
            local hy = 0
            for idx, h in ipairs(hist) do
                local row = self.histPool[idx]
                if not row then
                    row = CreateFrame("Button", nil, self.histScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row:SetSize(CONTENT_W - 36, 40)
                    C.ApplyBox(row, { 0.10, 0.088, 0.075, 0.88 }, { 0.30, 0.24, 0.16, 0.62 }, 1)
                    row.icon = row:CreateTexture(nil, "ARTWORK")
                    row.icon:SetSize(24, 24)
                    row.icon:SetPoint("LEFT", 8, 0)
                    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    row.top = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.top:SetPoint("TOPLEFT", 40, -6)
                    row.top:SetWidth(460)
                    row.top:SetJustifyH("LEFT")
                    row.top:SetWordWrap(false)
                    row.bot = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.bot:SetPoint("TOPLEFT", 40, -22)
                    row.bot:SetWidth(480)
                    row.bot:SetJustifyH("LEFT")
                    row.bot:SetWordWrap(false)
                    row.bot:SetTextColor(0.62, 0.58, 0.50)
                    row.time = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.time:SetPoint("TOPRIGHT", -10, -7)
                    row.time:SetTextColor(0.56, 0.51, 0.44)
                    self.histPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -hy)
                row.icon:SetTexture(h.icon or "Interface\\Icons\\INV_Sword_04")
                local r, g, b = AC.Armory.GetQualityColor(h.quality)
                local slotLbl = (AC.Armory.GetSlotLabel and AC.Armory.GetSlotLabel(h.slotName, h.slotId)) or (h.slotName and L[h.slotName]) or L["装备"]
                row.top:SetText(string.format(L["[%s] 换上 %s"], slotLbl, h.name or L["新装备"]))
                row.top:SetTextColor(r, g, b)
                local prevDesc = (h.prevName and h.prevName ~= "")
                    and string.format(L[" · 告别 %s（曾陪伴 %s）"], h.prevName, AC.FormatShortDuration(h.prevSec or 0))
                    or ""
                row.bot:SetText(string.format("Lv.%d · %s%s", h.level or 1, h.zone or L["艾泽拉斯"], prevDesc))
                row.time:SetText(FormatShortDate(h.occurredAt))
                row:SetScript("OnEnter", function(s)
                    s:SetBackdropBorderColor(0.86, 0.68, 0.30, 0.95)
                    ShowGearTooltip(s, h.link, { string.format(L["换装时刻：Lv.%d · %s"], h.level or 1, h.zone or L["艾泽拉斯"]) })
                end)
                row:SetScript("OnLeave", function(s)
                    s:SetBackdropBorderColor(0.30, 0.24, 0.16, 0.62)
                    if GameTooltip then GameTooltip:Hide() end
                end)
                local targetSlotId = h.slotId
                local targetSlotName = slotLbl
                row:SetScript("OnClick", function()
                    if AC.Drill then
                        AC.Drill.Push("slot_lineage", { slotId = targetSlotId }, targetSlotName .. L["进化链"])
                    end
                end)
                row:Show()
                hy = hy + 44
            end
            if #hist == 0 then
                local empty = self.histPool[1]
                if not empty then
                    empty = CreateFrame("Frame", nil, self.histScroll.content)
                    empty:SetSize(CONTENT_W - 36, 40)
                    empty.top = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    empty.top:SetPoint("TOPLEFT", 8, -10)
                    empty.top:SetWidth(580)
                    empty.top:SetJustifyH("LEFT")
                    empty.top:SetTextColor(0.62, 0.58, 0.50)
                    self.histPool[1] = empty
                end
                empty:ClearAllPoints()
                empty:SetPoint("TOPLEFT", 0, 0)
                empty.top:SetText(L["以后每次更换武器或穿上新的绿/蓝/紫装，这里会自动串联成你的 1–60 级换装进化史！"])
                if empty.icon then empty.icon:Hide() end
                if empty.bot then empty.bot:SetText("") end
                if empty.time then empty.time:SetText("") end
                empty:Show()
                hy = 44
            else
                if self.histPool[1] and self.histPool[1].icon then self.histPool[1].icon:Show() end
            end
            self.histScroll:SetContentHeight(math.max(10, hy))
        elseif armorySubTab == "collections" then
            local prof = AC.Profile and AC.Profile.GetSummary(selectedCharKey) or nil
            local cols = (prof and prof.collections) or {}
            local m = cols.mounts or { available = false, collected = 0, total = 0, items = {} }
            local p = cols.pets   or { available = false, collected = 0, total = 0, items = {} }
            local t = cols.toys   or { available = false, collected = 0, total = 0, items = {} }

            self.colKpis.mounts:SetData(
                m.available and string.format("%d / %d", m.collected, m.total) or L["未开放"],
                m.available and (m.total > 0 and string.format(L["收集率 %d%%"], math.floor((m.collected / m.total) * 100 + 0.5)) or L["战网坐骑"]) or L["当前客户端无坐骑盒"]
            )
            self.colKpis.pets:SetData(
                p.available and string.format("%d / %d", p.collected, p.total) or L["未开放"],
                p.available and (p.total > 0 and string.format(L["收集率 %d%%"], math.floor((p.collected / p.total) * 100 + 0.5)) or L["战网宠物"]) or L["当前客户端无宠物盒"]
            )
            self.colKpis.toys:SetData(
                t.available and string.format("%d / %d", t.collected, t.total) or L["未开放"],
                t.available and (t.total > 0 and string.format(L["收集率 %d%%"], math.floor((t.collected / t.total) * 100 + 0.5)) or L["战网玩具"]) or L["当前客户端无玩具盒"]
            )

            local flat = {}
            for _, it in ipairs(m.items or {}) do
                table.insert(flat, { tag = L["坐骑"], name = it.name, icon = it.icon, color = { 0.96, 0.82, 0.44 } })
            end
            for _, it in ipairs(p.items or {}) do
                table.insert(flat, { tag = L["宠物"], name = it.name, icon = it.icon, color = { 0.48, 0.88, 0.84 } })
            end
            for _, it in ipairs(t.items or {}) do
                table.insert(flat, { tag = L["玩具"], name = it.name, icon = it.icon, color = { 0.55, 0.78, 0.98 } })
            end

            self.colHint:SetText(string.format(L["共展示 %d 项已收藏"], #flat))
            ClearPool(self.colPool)
            local cy = 0
            for idx, it in ipairs(flat) do
                local row = self.colPool[idx]
                if not row then
                    row = CreateFrame("Frame", nil, self.colScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row:SetSize(CONTENT_W - 36, 30)
                    C.ApplyBox(row, { 0.10, 0.088, 0.075, 0.85 }, { 0.28, 0.23, 0.16, 0.55 }, 1)
                    row.icon = row:CreateTexture(nil, "ARTWORK")
                    row.icon:SetSize(20, 20)
                    row.icon:SetPoint("LEFT", 7, 0)
                    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.name:SetPoint("LEFT", 34, 0)
                    row.name:SetWidth(460)
                    row.name:SetJustifyH("LEFT")
                    row.name:SetWordWrap(false)
                    row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.tag:SetPoint("RIGHT", -10, 0)
                    self.colPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -cy)
                row.icon:SetTexture(it.icon or "Interface\\Icons\\Ability_Mount_RidingHorse")
                row.icon:Show()
                row.name:SetText(it.name or "")
                row.name:SetTextColor(0.94, 0.90, 0.80)
                row.tag:SetText("[" .. it.tag .. "]")
                row.tag:SetTextColor(it.color[1], it.color[2], it.color[3])
                row:Show()
                cy = cy + 34
            end
            if #flat == 0 then
                local empty = self.colPool[1]
                if not empty then
                    empty = CreateFrame("Frame", nil, self.colScroll.content)
                    empty:SetSize(CONTENT_W - 36, 36)
                    empty.name = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    empty.name:SetPoint("TOPLEFT", 8, -8)
                    empty.name:SetWidth(580)
                    empty.name:SetJustifyH("LEFT")
                    empty.name:SetTextColor(0.62, 0.58, 0.50)
                    self.colPool[1] = empty
                end
                empty:ClearAllPoints()
                empty:SetPoint("TOPLEFT", 0, 0)
                empty.name:SetText(L["获得第一匹坐骑、小宠物或玩具后，这里将自动收录并随战网账号永久保留。"])
                if empty.icon then empty.icon:Hide() end
                if empty.tag then empty.tag:SetText("") end
                empty:Show()
                cy = 40
            end
            self.colScroll:SetContentHeight(math.max(10, cy))
        end
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 5: 生涯档案 (v1.1.0 — Azeroth Life Chronicle, 30-Boss Wall, Rep/Prof & Stats)
-- ----------------------------------------------------------------------------
local function AttachKPIBadge(kpi)
    local b = CreateFrame("Frame", nil, kpi, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetSize(64, 16)
    b:SetPoint("TOPRIGHT", -6, -6)
    GetC().ApplyBox(b, { 0.10, 0.24, 0.16, 0.90 }, { 0.34, 0.78, 0.50, 0.85 }, 1)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("CENTER", 0, 0)
    b.text:SetTextColor(0.46, 0.92, 0.64)
    local fp, _, ff = b.text:GetFont()
    if fp then b.text:SetFont(fp, 9.5, ff or "") end
    b:Hide()
    kpi.badge = b
    function kpi:SetBadge(txt, isAmber)
        if not txt or txt == "" then
            self.badge:Hide()
            return
        end
        self.badge.text:SetText(txt)
        local w = math.max(38, math.min(76, (self.badge.text:GetStringWidth() or 42) + 12))
        self.badge:SetWidth(w)
        if isAmber then
            self.badge:SetBackdropColor(0.24, 0.19, 0.09, 0.92)
            self.badge:SetBackdropBorderColor(0.84, 0.66, 0.28, 0.85)
            self.badge.text:SetTextColor(0.96, 0.82, 0.46)
        else
            self.badge:SetBackdropColor(0.09, 0.23, 0.15, 0.92)
            self.badge:SetBackdropBorderColor(0.32, 0.78, 0.50, 0.85)
            self.badge.text:SetTextColor(0.46, 0.92, 0.64)
        end
        self.badge:Show()
    end
end

local function BuildProfileView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    v.kpis = {
        k1 = C.CreateKPICard(v, 164, 64, L["累计斩怪"],   C.COLORS.textGold, C.COLORS.borderGold),
        k2 = C.CreateKPICard(v, 164, 64, L["野外生存"],   C.COLORS.textTeal),
        k3 = C.CreateKPICard(v, 164, 64, L["战地补给"],   C.COLORS.textWarm),
        k4 = C.CreateKPICard(v, 164, 64, L["阵亡与副本"], C.COLORS.textRed),
    }
    v.kpis.k1:SetPoint("TOPLEFT", 0, 0)
    v.kpis.k2:SetPoint("TOPLEFT", 172, 0)
    v.kpis.k3:SetPoint("TOPLEFT", 344, 0)
    v.kpis.k4:SetPoint("TOPLEFT", 516, 0)
    AttachKPIBadge(v.kpis.k1)
    AttachKPIBadge(v.kpis.k2)
    AttachKPIBadge(v.kpis.k3)
    AttachKPIBadge(v.kpis.k4)

    -- Primary Sub-Tabs (6 tabs cleanly fitted in 431px with >= 15px gap to every right bar)
    v.subBtns = {}
    local subDefs = {
        { key = "life",       label = L["生活志"],   w = 56 },
        { key = "bosses",     label = L["首领墙"],   w = 82 },
        { key = "companions", label = L["战友"],     w = 68 },
        { key = "rivals",     label = L["恩怨"],     w = 66 },
        { key = "reprof",     label = L["声望专业"], w = 68 },
        { key = "allstats",   label = L["全部"],     w = 76 },
    }
    local sx = 0
    for _, sd in ipairs(subDefs) do
        local b = C.CreatePillButton(v, sd.label, sd.w, 24, function()
            profileSubTab = sd.key
            v:Refresh()
        end)
        b:SetPoint("TOPLEFT", sx, -72)
        v.subBtns[sd.key] = b
        sx = sx + sd.w + 3
    end

    -- Right Bar A: Delta Mode + Refresh (for Life & AllStats)
    v.deltaBar = CreateFrame("Frame", nil, v)
    v.deltaBar:SetSize(210, 24)
    v.deltaBar:SetPoint("TOPRIGHT", 0, -72)
    v.deltaBtns = {}
    local dDaily = C.CreatePillButton(v.deltaBar, L["今日"], 58, 24, function()
        profileDeltaMode = "daily"
        v:Refresh()
    end)
    dDaily:SetPoint("RIGHT", -122, 0)
    v.deltaBtns.daily = dDaily
    local dLevel = C.CreatePillButton(v.deltaBar, L["本级"], 58, 24, function()
        profileDeltaMode = "level"
        v:Refresh()
    end)
    dLevel:SetPoint("RIGHT", -58, 0)
    v.deltaBtns.level = dLevel
    local refBtn1 = C.CreatePillButton(v.deltaBar, L["刷新"], 52, 24, function()
        if AC.Profile then AC.Profile.ScanAll() end
        v:Refresh()
    end)
    refBtn1:SetPoint("RIGHT", 0, 0)

    -- Right Bar B: Boss Wall Filter
    v.bossFilterBar = CreateFrame("Frame", nil, v)
    v.bossFilterBar:SetSize(228, 24)
    v.bossFilterBar:SetPoint("TOPRIGHT", 0, -72)
    v.bossFilterBtns = {}
    local bfDefs = {
        { key = "all",  label = L["全部"],   w = 68 },
        { key = "done", label = L["已通关"], w = 74 },
        { key = "todo", label = L["待征战"], w = 74 },
    }
    local bfx = 0
    for _, bf in ipairs(bfDefs) do
        local fb = C.CreatePillButton(v.bossFilterBar, bf.label, bf.w, 24, function()
            profileBossFilter = bf.key
            v:Refresh()
        end)
        fb:SetPoint("LEFT", bfx, 0)
        v.bossFilterBtns[bf.key] = fb
        bfx = bfx + bf.w + 6
    end

    -- Right Bar C: Reputation Filter + Refresh
    v.repFilterBar = CreateFrame("Frame", nil, v)
    v.repFilterBar:SetSize(236, 24)
    v.repFilterBar:SetPoint("TOPRIGHT", 0, -72)
    v.repFilterBtns = {}
    local rfDefs = {
        { key = "all",     label = L["全部"],   w = 50 },
        { key = "high",    label = L["尊敬+"],  w = 60 },
        { key = "exalted", label = L["崇拜"],   w = 50 },
    }
    local rx = 8
    for _, rf in ipairs(rfDefs) do
        local fb = C.CreatePillButton(v.repFilterBar, rf.label, rf.w, 24, function()
            profileRepFilter = rf.key
            v:Refresh()
        end)
        fb:SetPoint("LEFT", rx, 0)
        v.repFilterBtns[rf.key] = fb
        rx = rx + rf.w + 6
    end
    local refBtn2 = C.CreatePillButton(v.repFilterBar, L["刷新"], 48, 24, function()
        if AC.Profile then AC.Profile.ScanAll() end
        v:Refresh()
    end)
    refBtn2:SetPoint("RIGHT", 0, 0)

    -- Right Bar D: Rivals Actions (+ Target, + Manual, Preview Alert)
    v.rivalActionBar = CreateFrame("Frame", nil, v)
    v.rivalActionBar:SetSize(236, 24)
    v.rivalActionBar:SetPoint("TOPRIGHT", 0, -72)
    local rTargetBtn = C.CreatePillButton(v.rivalActionBar, L["+ 记目标"], 72, 24, function()
        if AC.Rivals then AC.Rivals.AddManual() end
    end)
    rTargetBtn:SetPoint("LEFT", 0, 0)
    local rManualBtn = C.CreatePillButton(v.rivalActionBar, L["+ 手动记仇"], 80, 24, function()
        ShowAddRivalDialog()
    end)
    rManualBtn:SetPoint("LEFT", 76, 0)
    local rTestBtn = C.CreatePillButton(v.rivalActionBar, L["预览预警"], 74, 24, function()
        if AC.Alerts then AC.Alerts.RunTest("rival") end
    end)
    rTestBtn:SetPoint("RIGHT", 0, 0)

    -- Right Bar E: Companions Filter + Reunion Preview
    v.compFilterBar = CreateFrame("Frame", nil, v)
    v.compFilterBar:SetSize(202, 24)
    v.compFilterBar:SetPoint("TOPRIGHT", 0, -72)
    v.compFilterBtns = {}
    local cfDefs = {
        { key = "all",     label = L["全部"],   w = 54 },
        { key = "dungeon", label = L["仅副本"], w = 64 },
    }
    local cfx = 0
    for _, cf in ipairs(cfDefs) do
        local fb = C.CreatePillButton(v.compFilterBar, cf.label, cf.w, 24, function()
            profileCompFilter = cf.key
            v:Refresh()
        end)
        fb:SetPoint("LEFT", cfx, 0)
        v.compFilterBtns[cf.key] = fb
        cfx = cfx + cf.w + 6
    end
    local compTestBtn = C.CreatePillButton(v.compFilterBar, L["预览重逢"], 72, 24, function()
        if AC.Companions and AC.Companions.PreviewReunion then
            AC.Companions.PreviewReunion()
        end
    end)
    compTestBtn:SetPoint("RIGHT", 0, 0)

    -- SUB 1: 生活志 (Left 288px: Wealth Breakdown, Right 386px: Life Details Wall)
    local pLife = CreateFrame("Frame", nil, v)
    pLife:SetPoint("TOPLEFT", 0, -104)
    pLife:SetSize(CONTENT_W, 386)

    local wealthCard = C.CreateCard(pLife, 288, 386)
    wealthCard:SetPoint("TOPLEFT", 0, 0)
    _, v.wealthHint = AddCardHeader(wealthCard, L["官方财富结构"], "", C.COLORS.textGold)
    v.wealthBars = {}
    for i = 1, 4 do
        local bar = C.CreateHorizontalBarRow(wealthCard, 264, false)
        bar:SetPoint("TOPLEFT", 12, -36 - (i - 1) * 42)
        v.wealthBars[i] = bar
    end
    local wDiv = wealthCard:CreateTexture(nil, "ARTWORK")
    wDiv:SetPoint("TOPLEFT", 12, -210)
    wDiv:SetPoint("TOPRIGHT", -12, -210)
    wDiv:SetHeight(1)
    wDiv:SetColorTexture(0.32, 0.26, 0.18, 0.70)

    v.wealthKVs = {}
    local kvCoords = {
        { 12, -222 }, { 148, -222 },
        { 12, -300 }, { 148, -300 },
    }
    for i = 1, 4 do
        local box = CreateFrame("Frame", nil, wealthCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
        box:SetSize(128, 68)
        box:SetPoint("TOPLEFT", kvCoords[i][1], kvCoords[i][2])
        C.ApplyBox(box, { 0.075, 0.068, 0.058, 0.96 }, { 0.26, 0.21, 0.15, 0.85 }, 1)
        box.k = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        box.k:SetPoint("TOPLEFT", 8, -10)
        box.k:SetWidth(112)
        box.k:SetJustifyH("LEFT")
        box.k:SetWordWrap(false)
        box.k:SetTextColor(0.58, 0.53, 0.45)
        box.v = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        box.v:SetPoint("BOTTOMLEFT", 8, 12)
        box.v:SetWidth(112)
        box.v:SetJustifyH("LEFT")
        box.v:SetWordWrap(false)
        box.v:SetTextColor(0.95, 0.82, 0.48)
        v.wealthKVs[i] = box
    end

    local lifeCard = C.CreateCard(pLife, 386, 386, C.COLORS.borderGold)
    lifeCard:SetPoint("TOPLEFT", 296, 0)
    AddCardHeader(lifeCard, L["艾泽拉斯生活细节墙"], L["服务器永久保留"], C.COLORS.textGold)
    v.lifeScroll = C.CreateScrollArea(lifeCard, 366, 342)
    v.lifeScroll:SetPoint("TOPLEFT", 10, -34)
    v.lifePool = {}

    -- SUB 2: 副本首领墙 (30 Official Dungeon & Raid Bosses in 3-Col Grid)
    local pBosses = CreateFrame("Frame", nil, v)
    pBosses:SetPoint("TOPLEFT", 0, -104)
    pBosses:SetSize(CONTENT_W, 386)

    local bossCard = C.CreateCard(pBosses, CONTENT_W, 386, C.COLORS.borderGold)
    bossCard:SetPoint("TOPLEFT", 0, 0)
    AddCardHeader(bossCard, L["艾泽拉斯地下城与团队首领打卡墙（青色边为无限服新本）"], L["战网官方永久记录"], C.COLORS.textGold)
    local bTrack = bossCard:CreateTexture(nil, "BACKGROUND")
    bTrack:SetPoint("TOPLEFT", 12, -32)
    bTrack:SetSize(CONTENT_W - 24, 6)
    bTrack:SetColorTexture(0.16, 0.14, 0.11, 1)
    v.bossProgFill = bossCard:CreateTexture(nil, "ARTWORK")
    v.bossProgFill:SetPoint("TOPLEFT", 12, -32)
    v.bossProgFill:SetSize(1, 6)
    v.bossProgFill:SetColorTexture(0.92, 0.74, 0.32, 1)

    v.bossScroll = C.CreateScrollArea(bossCard, CONTENT_W - 20, 332)
    v.bossScroll:SetPoint("TOPLEFT", 10, -44)
    v.bossPool = {}

    -- SUB 3: 声望与专业 (Left: Reputations, Right: Professions & Official Recipes + Honor)
    local pReprof = CreateFrame("Frame", nil, v)
    pReprof:SetPoint("TOPLEFT", 0, -104)
    pReprof:SetSize(CONTENT_W, 386)

    local repCard = C.CreateCard(pReprof, 354, 386, C.COLORS.borderGold)
    repCard:SetPoint("TOPLEFT", 0, 0)
    _, v.repHint = AddCardHeader(repCard, L["全艾泽拉斯阵营声望谱"], "", C.COLORS.textGold)
    v.repScroll = C.CreateScrollArea(repCard, 334, 342)
    v.repScroll:SetPoint("TOPLEFT", 10, -34)
    v.repPool = {}

    local profCard = C.CreateCard(pReprof, 320, 386)
    profCard:SetPoint("TOPLEFT", 362, 0)
    _, v.profHint = AddCardHeader(profCard, L["专业技能与官方配方"], L["服务器直读配方数"])
    v.profScroll = C.CreateScrollArea(profCard, 300, 252)
    v.profScroll:SetPoint("TOPLEFT", 10, -34)
    v.profPool = {}

    local pvpMini = CreateFrame("Frame", nil, profCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    pvpMini:SetPoint("BOTTOMLEFT", 12, 10)
    pvpMini:SetSize(296, 78)
    C.ApplyBox(pvpMini, { 0.08, 0.072, 0.062, 0.96 }, { 0.42, 0.34, 0.20, 0.85 }, 1)
    v.pvpMiniTitle = pvpMini:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.pvpMiniTitle:SetPoint("TOPLEFT", 10, -8)
    v.pvpMiniTitle:SetTextColor(0.95, 0.80, 0.45)
    v.pvpMiniTitle:SetText(L["荣誉军衔与副业彩蛋"])
    v.pvpMiniLine1 = pvpMini:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.pvpMiniLine1:SetPoint("TOPLEFT", 10, -30)
    v.pvpMiniLine1:SetWidth(276)
    v.pvpMiniLine1:SetJustifyH("LEFT")
    v.pvpMiniLine1:SetWordWrap(false)
    v.pvpMiniLine1:SetTextColor(0.88, 0.84, 0.76)
    v.pvpMiniLine2 = pvpMini:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.pvpMiniLine2:SetPoint("TOPLEFT", 10, -52)
    v.pvpMiniLine2:SetWidth(276)
    v.pvpMiniLine2:SetJustifyH("LEFT")
    v.pvpMiniLine2:SetWordWrap(false)
    v.pvpMiniLine2:SetTextColor(0.56, 0.88, 0.82)

    -- SUB 4: 全部官方统计 (Category Filter + Changed-First Sorting + Delta Highlight)
    local pAll = CreateFrame("Frame", nil, v)
    pAll:SetPoint("TOPLEFT", 0, -104)
    pAll:SetSize(CONTENT_W, 386)

    local statCard = C.CreateCard(pAll, CONTENT_W, 386)
    statCard:SetPoint("TOPLEFT", 0, 0)
    v.statHeaderTitle, v.statHint = AddCardHeader(statCard, L["暴雪官方生涯总计"], "")
    v.statCatBtn = C.CreatePillButton(statCard, L["分类：全部"], 136, 22, function()
        local ins = AC.Profile and AC.Profile.GetCareerInsights(selectedCharKey, profileDeltaMode)
        local nCats = ins and #(ins.categories or {}) or 0
        if nCats > 0 then
            profileStatCatIdx = (profileStatCatIdx + 1) % (nCats + 1)
        else
            profileStatCatIdx = 0
        end
        v:Refresh()
    end)
    v.statCatBtn:SetPoint("TOPRIGHT", -12, -8)
    v.statHint:ClearAllPoints()
    v.statHint:SetPoint("RIGHT", v.statCatBtn, "LEFT", -10, 0)

    v.statScroll = C.CreateScrollArea(statCard, CONTENT_W - 20, 338)
    v.statScroll:SetPoint("TOPLEFT", 10, -38)
    v.statPool = {}

    -- SUB 5: 江湖恩怨录 (Enemy-Faction PvP Rivals Ledger + Full-Screen Proximity Radar)
    local pRivals = CreateFrame("Frame", nil, v)
    pRivals:SetPoint("TOPLEFT", 0, -104)
    pRivals:SetSize(CONTENT_W, 386)

    local rivalsCard = C.CreateCard(pRivals, CONTENT_W, 386, { 0.72, 0.24, 0.22, 0.88 })
    rivalsCard:SetPoint("TOPLEFT", 0, 0)
    _, v.rivalsHint = AddCardHeader(rivalsCard, L["江湖恩怨录 · 敌对阵营宿敌"], L["野外宿敌现身附近时全屏猩红预警"], { 0.98, 0.48, 0.42 })
    v.rivalsScroll = C.CreateScrollArea(rivalsCard, CONTENT_W - 20, 342)
    v.rivalsScroll:SetPoint("TOPLEFT", 10, -34)
    v.rivalsPool = {}

    -- SUB 6: 同行战友录 (Dungeon & Party Companions + Old Friend Reunion History)
    local pCompanions = CreateFrame("Frame", nil, v)
    pCompanions:SetPoint("TOPLEFT", 0, -104)
    pCompanions:SetSize(CONTENT_W, 386)

    local compCard = C.CreateCard(pCompanions, CONTENT_W, 386, { 0.26, 0.62, 0.58, 0.88 })
    compCard:SetPoint("TOPLEFT", 0, 0)
    _, v.compHint = AddCardHeader(compCard, L["同行战友录 · 副本与组队故人"], L["日后再遇自动提醒上次同打副本与时间"], C.COLORS.textTeal)
    v.compScroll = C.CreateScrollArea(compCard, CONTENT_W - 20, 342)
    v.compScroll:SetPoint("TOPLEFT", 10, -34)
    v.compPool = {}

    v.subPanels = { life = pLife, bosses = pBosses, companions = pCompanions, rivals = pRivals, reprof = pReprof, allstats = pAll }

    function v:Refresh()
        if not AC.Profile then return end
        local data = AC.Profile.GetSummary(selectedCharKey)
        local ins = AC.Profile.GetCareerInsights(selectedCharKey, profileDeltaMode)
        local dPrefix = (profileDeltaMode == "level") and L["本级 +"] or L["今日 +"]

        -- Update Sub-tab labels with live counts
        if self.subBtns.bosses and self.subBtns.bosses.label then
            local bTag = (ins.bossTotal or 0) > 0 and string.format(" %d/%d", ins.bossCleared or 0, ins.bossTotal) or ""
            self.subBtns.bosses.label:SetText(L["首领墙"] .. bTag)
        end
        local compSummary = (AC.Companions and AC.Companions.GetList)
            and AC.Companions.GetList(selectedCharKey, profileCompFilter)
            or { list = {}, totalCount = 0, dungeonAllyCount = 0, totalRuns = 0, totalBosses = 0 }
        if self.subBtns.companions and self.subBtns.companions.label then
            self.subBtns.companions.label:SetText(compSummary.totalCount > 0
                and string.format("%s %d", L["战友"], compSummary.totalCount)
                or L["战友"])
        end
        local rivalList, rivalAvenged = {}, 0
        if AC.Rivals and AC.Rivals.GetList then
            rivalList, rivalAvenged = AC.Rivals.GetList(selectedCharKey)
        end
        if self.subBtns.rivals and self.subBtns.rivals.label then
            self.subBtns.rivals.label:SetText(#rivalList > 0
                and string.format("%s %d", L["恩怨"], #rivalList)
                or L["恩怨"])
        end
        if self.subBtns.allstats and self.subBtns.allstats.label then
            self.subBtns.allstats.label:SetText(string.format("%s(%d)", L["全部"], #(ins.statistics or {})))
        end

        -- Contextual Top 4 KPIs (Boss Wall vs Companions vs PvP Rivals vs Career Life)
        if profileSubTab == "bosses" then
            local pct = (ins.bossTotal or 0) > 0 and math.floor(((ins.bossCleared or 0) / ins.bossTotal) * 100 + 0.5) or 0
            self.kpis.k1.title:SetText(L["副本首领通关"])
            self.kpis.k1:SetData(string.format("%d / %d", ins.bossCleared or 0, ins.bossTotal or 0), L["经典 + 无限服新本"])
            self.kpis.k1:SetBadge(string.format("%d%%", pct), false)

            self.kpis.k2.title:SetText(L["5人本进入次数"])
            self.kpis.k2:SetData(string.format(L["%d 次"], ins.dungEnters or 0),
                string.format(L["副本阵亡 %d 次"], ins.dungDeaths or 0))
            self.kpis.k2:SetBadge(nil)

            self.kpis.k3.title:SetText(L["经典老本首领"])
            self.kpis.k3:SetData(string.format("%d / %d", ins.classicCleared or 0, ins.classicTotal or 0),
                L["死矿怒焰到黑龙"])
            self.kpis.k3:SetBadge(nil)

            self.kpis.k4.title:SetText(L["无限服新首领"])
            self.kpis.k4:SetData(string.format("%d / %d", ins.foreverCleared or 0, ins.foreverTotal or 0),
                L["达拉然 / 海加尔等"])
            self.kpis.k4:SetBadge(nil)
        elseif profileSubTab == "rivals" then
            local pendingCnt, totalRevKills = 0, 0
            for _, rv in ipairs(rivalList) do
                totalRevKills = totalRevKills + (rv.kills or 0)
                if (rv.deaths or 0) > 0 and (rv.kills or 0) == 0 then
                    pendingCnt = pendingCnt + 1
                end
            end
            local pvp = data.pvp or {}
            local pvpRankDisp = (pvp.rankName and pvp.rankName ~= "" and pvp.rankName ~= "无军衔" and pvp.rankName ~= "Unranked") and pvp.rankName or L["无军衔"]

            self.kpis.k1.title:SetText(L["江湖宿敌"])
            self.kpis.k1:SetData(string.format(L["%d 人"], #rivalList),
                pendingCnt > 0 and string.format(L["待雪耻 %d 人"], pendingCnt) or L["全屏预警已就绪"])
            self.kpis.k1:SetBadge(AC.GetSetting("alertRivalRadar") and L["雷达开启"] or L["雷达关闭"], not AC.GetSetting("alertRivalRadar"))

            self.kpis.k2.title:SetText(L["狭路雪耻"])
            self.kpis.k2:SetData(string.format(L["%d 次"], totalRevKills),
                string.format(L["已反杀 %d 名（含组队）"], rivalAvenged or 0))
            self.kpis.k2:SetBadge(nil)

            self.kpis.k3.title:SetText(L["终身荣誉击杀"])
            self.kpis.k3:SetData(tostring(pvp.lifetimeHK or 0),
                string.format(L["今日 %d · 昨日 %d"], pvp.todayHK or 0, pvp.yesterdayHK or 0))
            self.kpis.k3:SetBadge(nil)

            self.kpis.k4.title:SetText(L["PvP 军衔"])
            self.kpis.k4:SetData(pvpRankDisp, L["仅野外生效 · 30秒冷却预警"])
            self.kpis.k4:SetBadge(nil)
        elseif profileSubTab == "companions" then
            local reunionOn = AC.GetSetting("alertCompanionReunion") ~= false
            self.kpis.k1.title:SetText(L["同行战友"])
            self.kpis.k1:SetData(string.format(L["%d 人"], compSummary.totalCount or 0),
                string.format(L["副本战友 %d 人"], compSummary.dungeonAllyCount or 0))
            self.kpis.k1:SetBadge(reunionOn and L["重逢提醒开"] or L["提醒关闭"], not reunionOn)

            self.kpis.k2.title:SetText(L["并肩副本"])
            self.kpis.k2:SetData(string.format(L["%d 次"], compSummary.totalRuns or 0),
                string.format(L["共击败 %d 位首领"], compSummary.totalBosses or 0))
            self.kpis.k2:SetBadge(nil)

            local topA = compSummary.topCompanion
            self.kpis.k3.title:SetText(L["最长陪伴"])
            if topA then
                self.kpis.k3:SetData(topA.name or "--",
                    string.format(L["共 %s · %s"], AC.FormatShortDuration(topA.seconds or 0), topA.className ~= "" and topA.className or L["战友"]))
            else
                self.kpis.k3:SetData("--", L["下本或组队后自动建档"])
            end
            self.kpis.k3:SetBadge(nil)

            local latA = compSummary.latestDungeonAlly
            self.kpis.k4.title:SetText(L["最近同行"])
            if latA then
                local refAt = (latA.lastDungeonAt and latA.lastDungeonAt > 0) and latA.lastDungeonAt or (latA.lastSeen or 0)
                local place = (latA.lastDungeon ~= "" and latA.lastDungeon) or (latA.lastZone ~= "" and latA.lastZone) or L["艾泽拉斯"]
                local ago = (AC.Companions and AC.Companions.FormatRelativeAgo) and AC.Companions.FormatRelativeAgo(AC.Now(), refAt) or ""
                self.kpis.k4:SetData(place, string.format("%s · %s", latA.name or "", ago))
            else
                self.kpis.k4:SetData("--", L["跨月再遇自动提醒"])
            end
            self.kpis.k4:SetBadge(nil)
        else
            self.kpis.k1.title:SetText(L["累计斩怪"])
            self.kpis.k1:SetData(tostring(ins.mobsKilled or 0),
                (ins.topMobType ~= "")
                    and string.format(L["最常打: %s"], ins.topMobType)
                    or string.format(L["小动物 %d 只"], ins.critters or 0))
            self.kpis.k1:SetBadge((ins.mobsDelta or 0) > 0 and (dPrefix .. tostring(ins.mobsDelta)) or nil, false)

            self.kpis.k2.title:SetText(L["野外生存"])
            self.kpis.k2:SetData(string.format(L["露营 %d 次"], ins.camps or 0),
                string.format(L["炉石 %d · 坐鸟 %d"], ins.hearth or 0, ins.flights or 0))
            self.kpis.k2:SetBadge((ins.campsDelta or 0) > 0 and (dPrefix .. tostring(ins.campsDelta)) or nil, false)

            self.kpis.k3.title:SetText(L["战地补给"])
            self.kpis.k3:SetData(string.format(L["绷带 %d 卷"], ins.bandages or 0),
                string.format(L["食物 %d · 红药 %d"], ins.food or 0, ins.healPots or 0))
            self.kpis.k3:SetBadge((ins.bandagesDelta or 0) > 0 and (dPrefix .. tostring(ins.bandagesDelta)) or nil, true)

            self.kpis.k4.title:SetText(L["阵亡与副本"])
            self.kpis.k4:SetData(string.format(L["阵亡 %d 次"], ins.deathsTotal or 0),
                string.format(L["溺水 %d · 5人本 %d次"], ins.drownDeaths or 0, ins.dungEnters or 0))
            self.kpis.k4:SetBadge((ins.bossTotal or 0) > 0 and string.format(L["首领 %d/%d"], ins.bossCleared or 0, ins.bossTotal) or nil, true)
        end

        for k, b in pairs(self.subBtns) do b:SetActive(k == profileSubTab) end
        for k, p in pairs(self.subPanels) do p:SetShown(k == profileSubTab) end
        self.deltaBar:SetShown(profileSubTab == "life" or profileSubTab == "allstats")
        self.bossFilterBar:SetShown(profileSubTab == "bosses")
        self.repFilterBar:SetShown(profileSubTab == "reprof")
        self.rivalActionBar:SetShown(profileSubTab == "rivals")
        self.compFilterBar:SetShown(profileSubTab == "companions")
        for k, fb in pairs(self.compFilterBtns) do fb:SetActive(k == profileCompFilter) end
        for k, db in pairs(self.deltaBtns) do db:SetActive(k == profileDeltaMode) end

        if profileSubTab == "life" then
            self.wealthHint:SetText(AC.FormatMoney(ins.goldTotal or 0))
            local maxW = math.max(1, (ins.wealthRows[1] and ins.wealthRows[1].copper) or 1)
            for i = 1, 4 do
                local wr = ins.wealthRows[i]
                local bar = self.wealthBars[i]
                if wr then
                    bar:SetRow(wr.label,
                        string.format("%s (%d%%)", AC.FormatMoney(wr.copper or 0), wr.pct or 0),
                        (wr.copper or 0) / maxW, wr.accent)
                    bar:Show()
                else
                    bar:Hide()
                end
            end
            local function ShortMoney(c)
                c = math.floor(c or 0)
                local g = math.floor(c / 10000)
                local s = math.floor((c % 10000) / 100)
                if g > 0 then return string.format("%dg%ds", g, s) end
                if s > 0 then return string.format("%ds", s) end
                return string.format("%dc", c)
            end
            local kvData = {
                { L["最高随身金币"], AC.FormatMoney(ins.goldMaxHeld or 0), true },
                { L["平均每日赚金"], AC.FormatMoney(ins.goldAvgDay or 0) .. L[" / 天"], true },
                { L["拍卖行交易"],   string.format(L["卖 %d · 买 %d"], ins.ahSold or 0, ins.ahBought or 0), false },
                { L["旅行与邮费"],   string.format(L["车%s / 邮%s"], ShortMoney(ins.goldTravel), ShortMoney(ins.goldMail)), false },
            }
            for i = 1, 4 do
                local box = self.wealthKVs[i]
                box.k:SetText(kvData[i][1])
                box.v:SetText(kvData[i][2])
                if kvData[i][3] then
                    box.v:SetTextColor(0.95, 0.80, 0.45)
                else
                    box.v:SetTextColor(0.88, 0.85, 0.78)
                end
            end

            ClearPool(self.lifePool)
            local ly = 0
            for idx, item in ipairs(ins.lifeWall or {}) do
                local row = self.lifePool[idx]
                if not row then
                    row = CreateFrame("Frame", nil, self.lifeScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row:SetSize(348, 52)
                    row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.title:SetPoint("TOPLEFT", 10, -8)
                    row.title:SetWidth(238)
                    row.title:SetJustifyH("LEFT")
                    row.title:SetWordWrap(false)
                    row.desc = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.desc:SetPoint("TOPLEFT", 10, -28)
                    row.desc:SetWidth(240)
                    row.desc:SetJustifyH("LEFT")
                    row.desc:SetWordWrap(false)
                    row.desc:SetTextColor(0.58, 0.54, 0.46)
                    row.val = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.val:SetPoint("TOPRIGHT", -10, -7)
                    row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.tag:SetPoint("BOTTOMRIGHT", -10, 8)
                    self.lifePool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -ly)
                if item.highlight then
                    C.ApplyBox(row, { 0.12, 0.10, 0.075, 0.96 }, { 0.54, 0.42, 0.22, 0.90 }, 1)
                else
                    C.ApplyBox(row, { 0.085, 0.078, 0.068, 0.92 }, { 0.25, 0.21, 0.15, 0.72 }, 1)
                end
                row.title:SetText(item.title or "")
                row.title:SetTextColor(0.95, 0.91, 0.82)
                row.desc:SetText(item.desc or "")
                row.val:SetText(item.valueText or "")
                if item.accent == "teal" then
                    row.val:SetTextColor(0.45, 0.88, 0.84)
                elseif item.accent == "red" then
                    row.val:SetTextColor(0.94, 0.54, 0.48)
                else
                    row.val:SetTextColor(0.96, 0.82, 0.46)
                end
                if (item.delta or 0) > 0 then
                    row.tag:SetText(dPrefix .. tostring(item.delta))
                    row.tag:SetTextColor(0.46, 0.92, 0.64)
                else
                    row.tag:SetText(item.tagText or "")
                    row.tag:SetTextColor(0.76, 0.68, 0.52)
                end
                row:Show()
                ly = ly + 58
            end
            self.lifeScroll:SetContentHeight(math.max(10, ly))

        elseif profileSubTab == "bosses" then
            local allB = ins.bosses or {}
            local doneCnt = ins.bossCleared or 0
            local todoCnt = math.max(0, #allB - doneCnt)
            if self.bossFilterBtns.all and self.bossFilterBtns.all.label then
                self.bossFilterBtns.all.label:SetText(string.format("%s (%d)", L["全部"], #allB))
            end
            if self.bossFilterBtns.done and self.bossFilterBtns.done.label then
                self.bossFilterBtns.done.label:SetText(string.format("%s (%d)", L["已通关"], doneCnt))
            end
            if self.bossFilterBtns.todo and self.bossFilterBtns.todo.label then
                self.bossFilterBtns.todo.label:SetText(string.format("%s (%d)", L["待征战"], todoCnt))
            end
            for k, fb in pairs(self.bossFilterBtns) do fb:SetActive(k == profileBossFilter) end

            local ratio = (#allB > 0) and (doneCnt / #allB) or 0
            self.bossProgFill:SetWidth(math.max(2, math.floor((CONTENT_W - 24) * ratio)))

            local filtered = {}
            for _, b in ipairs(allB) do
                local isDone = (b.kills or 0) > 0
                if profileBossFilter == "all"
                    or (profileBossFilter == "done" and isDone)
                    or (profileBossFilter == "todo" and not isDone) then
                    table.insert(filtered, b)
                end
            end

            ClearPool(self.bossPool)
            local colW, rowH = 214, 52
            for idx, b in ipairs(filtered) do
                local card = self.bossPool[idx]
                if not card then
                    card = CreateFrame("Button", nil, self.bossScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    card:SetSize(206, 46)
                    card.accentBar = card:CreateTexture(nil, "OVERLAY")
                    card.accentBar:SetPoint("TOPLEFT", 1, -1)
                    card.accentBar:SetPoint("BOTTOMLEFT", 1, 1)
                    card.accentBar:SetWidth(2)
                    card.accentBar:SetColorTexture(0.32, 0.82, 0.78, 0.95)
                    card.name = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.name:SetPoint("TOPLEFT", 8, -7)
                    card.name:SetWidth(142)
                    card.name:SetJustifyH("LEFT")
                    card.name:SetWordWrap(false)
                    card.dung = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.dung:SetPoint("BOTTOMLEFT", 8, 7)
                    card.dung:SetWidth(142)
                    card.dung:SetJustifyH("LEFT")
                    card.dung:SetWordWrap(false)
                    card.badge = CreateFrame("Frame", nil, card, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    card.badge:SetSize(44, 20)
                    card.badge:SetPoint("RIGHT", -7, 0)
                    card.badgeText = card.badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    card.badgeText:SetPoint("CENTER", 0, 0)
                    self.bossPool[idx] = card
                end
                local col = (idx - 1) % 3
                local row = math.floor((idx - 1) / 3)
                card:ClearAllPoints()
                card:SetPoint("TOPLEFT", col * colW, -row * rowH)

                local isDone = (b.kills or 0) > 0
                if isDone then
                    C.ApplyBox(card, { 0.16, 0.125, 0.072, 0.98 }, { 0.82, 0.64, 0.26, 0.96 }, 1)
                    card.name:SetText("★ " .. (b.boss or ""))
                    card.name:SetTextColor(0.98, 0.88, 0.56)
                    card.dung:SetText(b.dungeon or "")
                    card.dung:SetTextColor(0.76, 0.68, 0.50)
                    C.ApplyBox(card.badge, { 0.90, 0.72, 0.30, 1 }, { 0.98, 0.86, 0.54, 1 }, 1)
                    card.badgeText:SetText("×" .. tostring(b.kills))
                    card.badgeText:SetTextColor(0.10, 0.08, 0.04)
                else
                    C.ApplyBox(card, { 0.082, 0.075, 0.066, 0.92 }, { 0.24, 0.20, 0.15, 0.72 }, 1)
                    card.name:SetText(b.boss or "")
                    card.name:SetTextColor(0.60, 0.56, 0.49)
                    card.dung:SetText(b.dungeon or "")
                    card.dung:SetTextColor(0.45, 0.41, 0.36)
                    C.ApplyBox(card.badge, { 0.11, 0.10, 0.088, 0.95 }, { 0.24, 0.20, 0.15, 0.80 }, 1)
                    card.badgeText:SetText(L["未击败"])
                    card.badgeText:SetTextColor(0.48, 0.44, 0.38)
                end
                card.accentBar:SetShown(b.isForever == true)
                local bossNm = b.boss or b.bossName or ""
                card:SetScript("OnClick", function()
                    if AC.Drill and bossNm ~= "" then
                        AC.Drill.Push("boss_dossier", { boss = bossNm }, bossNm)
                    end
                end)
                card:Show()
            end
            local totalRows = math.max(1, math.ceil(#filtered / 3))
            self.bossScroll:SetContentHeight(totalRows * rowH + 8)

        elseif profileSubTab == "reprof" then
            for k, fb in pairs(self.repFilterBtns) do fb:SetActive(k == profileRepFilter) end
            local list = {}
            for _, r in ipairs(data.reputations or {}) do
                if profileRepFilter == "all"
                    or (profileRepFilter == "exalted" and (r.standing or 0) >= 8)
                    or (profileRepFilter == "high" and (r.standing or 0) >= 6) then
                    table.insert(list, r)
                end
            end
            self.repHint:SetText(string.format(L["显示 %d / %d 个阵营"], #list, #(data.reputations or {})))
            ClearPool(self.repPool)
            local ry = 0
            for idx, r in ipairs(list) do
                local bar = self.repPool[idx]
                if not bar then
                    bar = C.CreateHorizontalBarRow(self.repScroll.content, 318, false)
                    self.repPool[idx] = bar
                end
                bar:ClearAllPoints()
                bar:SetPoint("TOPLEFT", 0, -ry)
                local st = r.standing or 4
                local acc = (st >= 8 and "gold") or (st >= 7 and "blue") or (st >= 5 and "teal") or "red"
                local stLabel = (AC.Profile and AC.Profile.GetStandingLabel) and AC.Profile.GetStandingLabel(st) or L[r.standingLabel or "中立"]
                local rightTxt = (st >= 8) and L["★ 崇拜满级"] or string.format("%s %d/%d", stLabel, r.cur or 0, r.max or 1)
                bar:SetRow(string.format("%d. %s", idx, r.name), rightTxt, (r.pct or 0) / 100, acc)
                local repName = r.name
                bar:SetScript("OnClick", function()
                    if AC.Drill and repName then
                        AC.Drill.Push("rep_dossier", { name = repName }, repName)
                    end
                end)
                bar:Show()
                ry = ry + 32
            end
            self.repScroll:SetContentHeight(math.max(10, ry))

            local profs = data.professions or {}
            self.profHint:SetText(string.format(L["已学习 %d 项专业"], #profs))
            ClearPool(self.profPool)
            local py = 0
            for idx, pr in ipairs(profs) do
                local bar = self.profPool[idx]
                if not bar then
                    bar = C.CreateHorizontalBarRow(self.profScroll.content, 284, false)
                    self.profPool[idx] = bar
                end
                bar:ClearAllPoints()
                bar:SetPoint("TOPLEFT", 0, -py)
                local tag = pr.isPrimary and L["[主专业] "] or L["[副专业] "]
                local rTxt = (pr.recipesKnown or 0) > 0 and string.format(L[" · %d配方"], pr.recipesKnown) or ""
                bar:SetRow(tag .. pr.name, string.format("%d/%d%s", pr.rank or 0, pr.maxRank or 75, rTxt),
                    (pr.pct or 0) / 100, pr.isPrimary and "gold" or "teal")
                local profName = pr.name
                bar:SetScript("OnClick", function()
                    if AC.Drill and profName then
                        AC.Drill.Push("prof_dossier", { name = profName }, profName)
                    end
                end)
                bar:Show()
                py = py + 34
            end
            self.profScroll:SetContentHeight(math.max(10, py))

            local pvp = data.pvp or {}
            local pvpRankDisp = (pvp.rankName and pvp.rankName ~= "" and pvp.rankName ~= "无军衔" and pvp.rankName ~= "Unranked") and pvp.rankName or L["无军衔"]
            self.pvpMiniLine1:SetText(string.format(L["军衔：%s  ·  荣誉击杀：%d"], pvpRankDisp, pvp.lifetimeHK or 0))
            self.pvpMiniLine2:SetText(string.format(L["附魔分解 %d 件 (%d 材料)  ·  钓鱼 %d 条"],
                ins.disenchantCount or 0, ins.disenchantMats or 0, ins.fishCaught or 0))

        elseif profileSubTab == "allstats" then
            local cats = ins.categories or {}
            if profileStatCatIdx > #cats then profileStatCatIdx = 0 end
            local activeCat = (profileStatCatIdx > 0) and cats[profileStatCatIdx] or nil
            if self.statCatBtn and self.statCatBtn.label then
                self.statCatBtn.label:SetText(activeCat and (L["分类："] .. activeCat) or L["分类：全部"])
            end
            if self.statHeaderTitle then
                self.statHeaderTitle:SetText(profileDeltaMode == "level"
                    and L["官方生涯总计（绿字 = 本级新增）"]
                    or L["官方生涯总计（绿字 = 今日新增）"])
            end

            local list = {}
            local changedCount = 0
            for idxOrig, st in ipairs(ins.statistics or {}) do
                if not activeCat or st.category == activeCat then
                    local delta = (st.id and AC.Profile.GetStatDelta) and AC.Profile.GetStatDelta(
                        { statMap = { [st.id] = st.value }, statSnapshots = ins.statSnapshots }, st.id, profileDeltaMode) or 0
                    if delta > 0 then changedCount = changedCount + 1 end
                    table.insert(list, { st = st, delta = delta, origIdx = idxOrig })
                end
            end
            -- Float items with new growth right to the top so players immediately see what changed!
            table.sort(list, function(a, b)
                if (a.delta > 0) ~= (b.delta > 0) then
                    return a.delta > b.delta
                end
                return a.origIdx < b.origIdx
            end)

            self.statHint:SetText(changedCount > 0
                and string.format(L["%d 项（%d 项有新增）"], #list, changedCount)
                or string.format(L["共 %d 条记录"], #list))
            ClearPool(self.statPool)
            local sy = 0
            for idx, entry in ipairs(list) do
                local st = entry.st
                local delta = entry.delta
                local row = self.statPool[idx]
                if not row then
                    row = CreateFrame("Frame", nil, self.statScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row:SetSize(CONTENT_W - 36, 24)
                    row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.left:SetPoint("LEFT", 6, 0)
                    row.left:SetWidth(380)
                    row.left:SetJustifyH("LEFT")
                    row.left:SetWordWrap(false)
                    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.right:SetPoint("RIGHT", -8, 0)
                    row.right:SetTextColor(0.95, 0.80, 0.42)
                    self.statPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -sy)
                if delta > 0 then
                    C.ApplyBox(row, { 0.11, 0.13, 0.095, 0.85 }, { 0.30, 0.56, 0.36, 0.65 }, 1)
                elseif row.SetBackdrop then
                    row:SetBackdrop(nil)
                end
                row.left:SetText(string.format("|cFF8C7E66[%s]|r %s", st.category or L["统计"], st.name or ""))
                local isMoney = tostring(st.value or ""):find("MoneyFrame", 1, true) ~= nil
                local dStr = ""
                if delta > 0 then
                    if isMoney then
                        dStr = "  |cFF6EE39B(+" .. AC.FormatMoney(delta) .. ")|r"
                    else
                        dStr = "  |cFF6EE39B(+" .. tostring(delta) .. ")|r"
                    end
                end
                row.right:SetText(tostring(st.value or "") .. dStr)
                row:Show()
                sy = sy + 26
            end
            if #list == 0 then
                local empty = self.statPool[1]
                if not empty then
                    empty = CreateFrame("Frame", nil, self.statScroll.content)
                    empty:SetSize(CONTENT_W - 36, 36)
                    empty.left = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    empty.left:SetPoint("TOPLEFT", 8, -8)
                    empty.left:SetWidth(580)
                    empty.left:SetJustifyH("LEFT")
                    empty.left:SetTextColor(0.62, 0.58, 0.50)
                    self.statPool[1] = empty
                end
                empty:ClearAllPoints()
                empty:SetPoint("TOPLEFT", 0, 0)
                empty.left:SetText(L["当前客户端未开放暴雪成就统计子表，其余全部冒险数据均由ForeverTale静默完整记录。"])
                if empty.right then empty.right:SetText("") end
                empty:Show()
                sy = 40
            end
            self.statScroll:SetContentHeight(math.max(10, sy))

        elseif profileSubTab == "rivals" then
            self.rivalsHint:SetText(#rivalList > 0
                and string.format(L["已记录 %d 名野外敌对 · 仅宿敌/手动盯防触发全屏预警"], #rivalList)
                or L["野外宿敌现身附近时全屏猩红预警"])
            ClearPool(self.rivalsPool)
            local ry = 0
            local isSelfChar = (selectedCharKey == AC.charKey)
            for idx, rv in ipairs(rivalList) do
                local row = self.rivalsPool[idx]
                if not row then
                    row = CreateFrame("Button", nil, self.rivalsScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row:SetSize(CONTENT_W - 36, 54)
                    row.bar = row:CreateTexture(nil, "OVERLAY")
                    row.bar:SetPoint("TOPLEFT", 1, -1)
                    row.bar:SetPoint("BOTTOMLEFT", 1, 1)
                    row.bar:SetWidth(3)
                    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.name:SetPoint("TOPLEFT", 12, -8)
                    row.name:SetWidth(360)
                    row.name:SetJustifyH("LEFT")
                    row.name:SetWordWrap(false)
                    row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.meta:SetPoint("TOPLEFT", 12, -30)
                    row.meta:SetWidth(420)
                    row.meta:SetJustifyH("LEFT")
                    row.meta:SetWordWrap(false)
                    row.meta:SetTextColor(0.66, 0.62, 0.54)
                    row.score = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.score:SetPoint("TOPRIGHT", -42, -8)
                    row.status = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.status:SetPoint("BOTTOMRIGHT", -42, 9)
                    row.delBtn = CreateFrame("Button", nil, row, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row.delBtn:SetSize(22, 22)
                    row.delBtn:SetPoint("RIGHT", -10, 0)
                    C.ApplyBox(row.delBtn, { 0.14, 0.10, 0.09, 0.90 }, { 0.44, 0.24, 0.22, 0.80 }, 1)
                    row.delBtn.txt = row.delBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.delBtn.txt:SetPoint("CENTER", 0, 0)
                    row.delBtn.txt:SetText("×")
                    row.delBtn.txt:SetTextColor(0.88, 0.52, 0.46)
                    self.rivalsPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -ry)
                local kills, deaths = rv.kills or 0, rv.deaths or 0
                local isPending = (deaths > 0 and kills == 0)
                local isAvenged = (deaths > 0 and kills > 0)
                local isManualOnly = (deaths == 0 and rv.manual == true)
                if isPending then
                    C.ApplyBox(row, { 0.13, 0.072, 0.070, 0.95 }, { 0.72, 0.24, 0.22, 0.88 }, 1)
                    row.bar:SetColorTexture(0.96, 0.28, 0.24, 1)
                elseif isAvenged then
                    C.ApplyBox(row, { 0.09, 0.115, 0.088, 0.94 }, { 0.34, 0.68, 0.46, 0.80 }, 1)
                    row.bar:SetColorTexture(0.36, 0.86, 0.56, 1)
                elseif isManualOnly then
                    C.ApplyBox(row, { 0.11, 0.092, 0.072, 0.94 }, { 0.56, 0.42, 0.22, 0.78 }, 1)
                    row.bar:SetColorTexture(0.92, 0.72, 0.32, 1)
                else
                    C.ApplyBox(row, { 0.088, 0.105, 0.102, 0.94 }, { 0.28, 0.56, 0.54, 0.78 }, 1)
                    row.bar:SetColorTexture(0.42, 0.82, 0.78, 1)
                end

                local cr, cg, cb = AC.GetClassColorRGB(rv.classToken)
                local lvStr = (rv.level and rv.level > 0) and ("Lv." .. tostring(rv.level)) or "Lv.??"
                local clsStr = (rv.className and rv.className ~= "") and (" " .. rv.className) or ""
                local guildStr = (rv.guild and rv.guild ~= "") and ("  <" .. rv.guild .. ">") or ""
                row.name:SetText(string.format("%s  |cFF9E9484%s%s%s|r", rv.name or "?", lvStr, clsStr, guildStr))
                row.name:SetTextColor(cr, cg, cb)

                local noteStr = (rv.note and rv.note ~= "") and ("  ·  " .. rv.note) or ""
                row.meta:SetText(string.format(L["最后目击：%s · %s%s"], rv.lastZone or L["艾泽拉斯"], FormatShortDate(rv.lastSeenAt), noteStr))

                row.score:SetText(string.format(L["%d胜 %d负"], kills, deaths))
                if isPending then
                    row.score:SetTextColor(0.98, 0.42, 0.36)
                    row.status:SetText(L["▲ 待雪耻 · 雷达盯防"])
                    row.status:SetTextColor(0.98, 0.48, 0.40)
                elseif isAvenged then
                    row.score:SetTextColor(0.46, 0.92, 0.64)
                    row.status:SetText(L["★ 已雪耻 · 持续预警"])
                    row.status:SetTextColor(0.46, 0.92, 0.64)
                elseif isManualOnly then
                    row.score:SetTextColor(0.96, 0.82, 0.46)
                    row.status:SetText(L["◆ 手动盯防 · 雷达预警"])
                    row.status:SetTextColor(0.92, 0.76, 0.44)
                else
                    row.score:SetTextColor(0.50, 0.90, 0.86)
                    row.status:SetText(L["◆ 野外胜绩 · 仅记账"])
                    row.status:SetTextColor(0.50, 0.86, 0.82)
                end

                row.delBtn:SetShown(isSelfChar)
                local targetRivalName = rv.name
                row.delBtn:SetScript("OnClick", function()
                    if AC.Rivals and targetRivalName then
                        AC.Rivals.Remove(targetRivalName)
                    end
                end)
                row:SetScript("OnClick", function()
                    if AC.Drill and targetRivalName then
                        AC.Drill.Push("rival_dossier", { name = targetRivalName }, targetRivalName)
                    end
                end)
                row:Show()
                ry = ry + 60
            end

            if #rivalList == 0 then
                local empty = self.rivalsPool[1]
                if not empty then
                    empty = CreateFrame("Frame", nil, self.rivalsScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    empty:SetSize(CONTENT_W - 36, 92)
                    empty.name = empty:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    empty.name:SetPoint("TOPLEFT", 14, -14)
                    empty.name:SetWidth(CONTENT_W - 64)
                    empty.name:SetJustifyH("LEFT")
                    empty.meta = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    empty.meta:SetPoint("TOPLEFT", 14, -38)
                    empty.meta:SetWidth(CONTENT_W - 64)
                    empty.meta:SetJustifyH("LEFT")
                    empty.meta:SetTextColor(0.68, 0.64, 0.56)
                    self.rivalsPool[1] = empty
                end
                empty:ClearAllPoints()
                empty:SetPoint("TOPLEFT", 0, 0)
                C.ApplyBox(empty, { 0.095, 0.082, 0.072, 0.92 }, { 0.42, 0.26, 0.22, 0.72 }, 1)
                empty.name:SetText(L["江湖暂无宿敌 — 野外被敌对阵营玩家击杀后将自动收入此录"])
                empty.name:SetTextColor(0.96, 0.80, 0.48)
                empty.meta:SetText(L["也可选中敌对玩家点击右上角「+ 记目标」或输入 /ft rival <玩家名> [备注] 手动记仇。\n下次该宿敌出现在附近视野时，将触发全屏猩红高亮脉冲 + 警报横幅 + 提示音！点右上角「预览预警」可立即体验。"])
                if empty.bar then empty.bar:Hide() end
                if empty.score then empty.score:SetText("") end
                if empty.status then empty.status:SetText("") end
                if empty.delBtn then empty.delBtn:Hide() end
                empty:Show()
                ry = 98
            else
                if self.rivalsPool[1] and self.rivalsPool[1].bar then self.rivalsPool[1].bar:Show() end
            end
            self.rivalsScroll:SetContentHeight(math.max(10, ry))

        elseif profileSubTab == "companions" then
            local compList = compSummary.list or {}
            self.compHint:SetText(#compList > 0
                and string.format(L["显示 %d 位战友 · 悬停查看历史打本明细，日后再遇自动提醒"], #compList)
                or L["日后再遇自动提醒上次同打副本与时间"])
            ClearPool(self.compPool)
            local cy = 0
            local nowTs = AC.Now()
            local isSelfChar = (selectedCharKey == AC.charKey)
            for idx, ally in ipairs(compList) do
                local row = self.compPool[idx]
                if not row then
                    row = CreateFrame("Button", nil, self.compScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row:SetSize(CONTENT_W - 36, 56)
                    row:EnableMouse(true)
                    row.bar = row:CreateTexture(nil, "OVERLAY")
                    row.bar:SetPoint("TOPLEFT", 1, -1)
                    row.bar:SetPoint("BOTTOMLEFT", 1, 1)
                    row.bar:SetWidth(3)
                    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.name:SetPoint("TOPLEFT", 12, -8)
                    row.name:SetWidth(365)
                    row.name:SetJustifyH("LEFT")
                    row.name:SetWordWrap(false)
                    row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.meta:SetPoint("TOPLEFT", 12, -31)
                    row.meta:SetWidth(420)
                    row.meta:SetJustifyH("LEFT")
                    row.meta:SetWordWrap(false)
                    row.meta:SetTextColor(0.66, 0.62, 0.54)
                    row.timeTxt = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row.timeTxt:SetPoint("TOPRIGHT", -66, -8)
                    row.runsTxt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.runsTxt:SetPoint("BOTTOMRIGHT", -66, 10)
                    row.noteBtn = CreateFrame("Button", nil, row, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row.noteBtn:SetSize(24, 22)
                    row.noteBtn:SetPoint("RIGHT", -34, 0)
                    C.ApplyBox(row.noteBtn, { 0.11, 0.13, 0.12, 0.92 }, { 0.34, 0.62, 0.56, 0.80 }, 1)
                    row.noteBtn.txt = row.noteBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.noteBtn.txt:SetPoint("CENTER", 0, 0)
                    row.noteBtn.txt:SetText(L["注"])
                    row.noteBtn.txt:SetTextColor(0.56, 0.92, 0.86)
                    row.delBtn = CreateFrame("Button", nil, row, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    row.delBtn:SetSize(22, 22)
                    row.delBtn:SetPoint("RIGHT", -8, 0)
                    C.ApplyBox(row.delBtn, { 0.14, 0.10, 0.09, 0.90 }, { 0.44, 0.24, 0.22, 0.80 }, 1)
                    row.delBtn.txt = row.delBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.delBtn.txt:SetPoint("CENTER", 0, 0)
                    row.delBtn.txt:SetText("×")
                    row.delBtn.txt:SetTextColor(0.88, 0.52, 0.46)
                    self.compPool[idx] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -cy)

                local hasDung = ally.hasDungeon == true
                if hasDung then
                    C.ApplyBox(row, { 0.09, 0.115, 0.108, 0.94 }, { 0.28, 0.64, 0.58, 0.84 }, 1)
                    row.bar:SetColorTexture(0.36, 0.88, 0.80, 1)
                else
                    C.ApplyBox(row, { 0.105, 0.095, 0.078, 0.92 }, { 0.46, 0.38, 0.24, 0.72 }, 1)
                    row.bar:SetColorTexture(0.88, 0.72, 0.34, 1)
                end

                local cr, cg, cb = AC.GetClassColorRGB(ally.classToken)
                local lvStr = (ally.level and ally.level > 0) and ("Lv." .. tostring(ally.level)) or ""
                local clsStr = (ally.className and ally.className ~= "") and ally.className or ""
                local guildStr = (ally.guild and ally.guild ~= "") and ("<" .. ally.guild .. ">") or ""
                local infoParts = {}
                if lvStr ~= "" then infoParts[#infoParts + 1] = lvStr end
                if clsStr ~= "" then infoParts[#infoParts + 1] = clsStr end
                if guildStr ~= "" then infoParts[#infoParts + 1] = guildStr end
                local infoTail = #infoParts > 0 and ("  |cFF9E9484" .. table.concat(infoParts, " ") .. "|r") or ""
                row.name:SetText((ally.name or "?") .. infoTail)
                row.name:SetTextColor(cr, cg, cb)

                local refAt = (hasDung and (ally.lastDungeonAt or 0) > 0) and ally.lastDungeonAt or (ally.lastSeen or 0)
                local agoStr = (AC.Companions and AC.Companions.FormatRelativeAgo) and AC.Companions.FormatRelativeAgo(nowTs, refAt) or ""
                local noteSuffix = (ally.note and ally.note ~= "") and ("  |cFFF0CB7E· " .. ally.note .. "|r") or ""
                if hasDung then
                    local extraDungs = ""
                    if #(ally.recentDungeons or {}) >= 2 then
                        extraDungs = L[" · 还去过 "] .. table.concat(ally.recentDungeons, "、", 2, math.min(3, #ally.recentDungeons))
                    end
                    row.meta:SetText(string.format(L["上次打本：%s（%s · %s）%s%s"],
                        ally.lastDungeon ~= "" and ally.lastDungeon or L["副本"],
                        FormatShortDate(refAt), agoStr, extraDungs, noteSuffix))
                else
                    local zLabel = (ally.lastZone and ally.lastZone ~= "") and ally.lastZone or L["野外组队"]
                    row.meta:SetText(string.format(L["上次组队：%s（%s · %s）%s"],
                        zLabel, FormatShortDate(refAt), agoStr, noteSuffix))
                end

                row.timeTxt:SetText(L["共 "] .. AC.FormatShortDuration(ally.seconds or 0))
                row.timeTxt:SetTextColor(0.96, 0.84, 0.48)
                if hasDung then
                    local bPart = (ally.bossKillsTogether or 0) > 0
                        and string.format(L[" · %d 首领"], ally.bossKillsTogether) or ""
                    row.runsTxt:SetText(string.format(L["%d 次副本%s"], math.max(1, ally.dungeonRuns or 1), bPart))
                    row.runsTxt:SetTextColor(0.48, 0.90, 0.84)
                else
                    row.runsTxt:SetText(L["野外同行"])
                    row.runsTxt:SetTextColor(0.76, 0.70, 0.56)
                end

                local allySnap = ally
                row:SetScript("OnEnter", function(self)
                    if not GameTooltip then return end
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:AddLine(allySnap.name or "?", cr, cg, cb)
                    GameTooltip:AddDoubleLine(L["累计并肩时长："], AC.FormatDuration(allySnap.seconds or 0), 0.76, 0.72, 0.66, 0.96, 0.84, 0.48)
                    if (allySnap.dungeonRuns or 0) > 0 then
                        GameTooltip:AddDoubleLine(L["共同下本次数："],
                            string.format(L["%d 次（击败 %d 首领）"], allySnap.dungeonRuns or 0, allySnap.bossKillsTogether or 0),
                            0.76, 0.72, 0.66, 0.48, 0.90, 0.84)
                    end
                    if allySnap.note and allySnap.note ~= "" then
                        GameTooltip:AddDoubleLine(L["战友备注："], allySnap.note, 0.76, 0.72, 0.66, 0.98, 0.88, 0.54)
                    end
                    local runs = allySnap.runs or {}
                    if #runs > 0 then
                        GameTooltip:AddLine(" ")
                        GameTooltip:AddLine(L["最近同打副本记录："], 0.92, 0.78, 0.44)
                        for ri = #runs, math.max(1, #runs - 7), -1 do
                            local rr = runs[ri]
                            if rr and rr.dungeon then
                                local rDate = rr.at and rr.at > 0 and date("%Y-%m-%d", rr.at) or "--"
                                local bStr = (rr.bosses or 0) > 0 and string.format(L[" · %d首领"], rr.bosses) or ""
                                GameTooltip:AddDoubleLine(
                                    string.format("%s  %s", rDate, rr.dungeon),
                                    AC.FormatShortDuration(rr.seconds or 0) .. bStr,
                                    0.86, 0.82, 0.74, 0.52, 0.88, 0.82)
                            end
                        end
                    end
                    GameTooltip:Show()
                end)
                row:SetScript("OnLeave", function()
                    if GameTooltip then GameTooltip:Hide() end
                end)

                row.noteBtn:SetShown(isSelfChar)
                row.delBtn:SetShown(isSelfChar)
                local targetName = ally.name
                local curNote = ally.note
                row.noteBtn:SetScript("OnClick", function()
                    ShowAllyNoteDialog(targetName, curNote)
                end)
                row.delBtn:SetScript("OnClick", function()
                    if AC.Companions and targetName then
                        AC.Companions.Remove(targetName)
                    end
                end)
                row:SetScript("OnClick", function()
                    if AC.Drill and targetName then
                        AC.Drill.Push("companion_dossier", { name = targetName }, targetName)
                    end
                end)
                row:Show()
                cy = cy + 62
            end

            if #compList == 0 then
                local empty = self.compPool[1]
                if not empty then
                    empty = CreateFrame("Frame", nil, self.compScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                    empty:SetSize(CONTENT_W - 36, 92)
                    empty.name = empty:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    empty.name:SetPoint("TOPLEFT", 14, -14)
                    empty.name:SetWidth(CONTENT_W - 64)
                    empty.name:SetJustifyH("LEFT")
                    empty.meta = empty:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    empty.meta:SetPoint("TOPLEFT", 14, -38)
                    empty.meta:SetWidth(CONTENT_W - 64)
                    empty.meta:SetJustifyH("LEFT")
                    empty.meta:SetTextColor(0.68, 0.64, 0.56)
                    self.compPool[1] = empty
                end
                empty:ClearAllPoints()
                empty:SetPoint("TOPLEFT", 0, 0)
                C.ApplyBox(empty, { 0.088, 0.10, 0.098, 0.92 }, { 0.28, 0.54, 0.50, 0.72 }, 1)
                empty.name:SetText(profileCompFilter == "dungeon"
                    and L["暂无副本战友记录 — 下次组队进入 5 人本或团本后将自动建档"]
                    or L["暂无同行战友记录 — 组队打本或野外并肩冒险后将自动收录"])
                empty.name:SetTextColor(0.56, 0.92, 0.86)
                empty.meta:SetText(L["下次（隔日或跨月）在副本或小队里再次遇到昔日队友时，ForeverTale 会自动提醒你上次何时与他一起打过哪个副本，还支持跨角色战网记忆！点击右上角「预览重逢」可立即体验。"])
                if empty.bar then empty.bar:Hide() end
                if empty.timeTxt then empty.timeTxt:SetText("") end
                if empty.runsTxt then empty.runsTxt:SetText("") end
                if empty.noteBtn then empty.noteBtn:Hide() end
                if empty.delBtn then empty.delBtn:Hide() end
                empty:SetScript("OnEnter", nil)
                empty:Show()
                cy = 98
            else
                if self.compPool[1] and self.compPool[1].bar then self.compPool[1].bar:Show() end
            end
            self.compScroll:SetContentHeight(math.max(10, cy))
        end
    end

    return v
end

-- ----------------------------------------------------------------------------
-- VIEW 6: 战网家族 (Auto-Shown Only When >= 2 Characters Exist)
-- ----------------------------------------------------------------------------
local function BuildFamilyView(parent)
    local C = GetC()
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints(parent)

    -- Top Banner: Cross-Character Account Career Totals
    local totCard = C.CreateCard(v, CONTENT_W, 64, C.COLORS.borderGold)
    totCard:SetPoint("TOPLEFT", 0, 0)
    AddCardHeader(totCard, L["战网全角色生涯总账"], L["跨角色实时汇总"], C.COLORS.textGold)
    v.totLine1 = totCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.totLine1:SetPoint("TOPLEFT", 12, -32)
    v.totLine1:SetWidth(CONTENT_W - 24)
    v.totLine1:SetJustifyH("LEFT")
    v.totLine1:SetWordWrap(false)
    v.totLine1:SetTextColor(0.95, 0.86, 0.62)
    v.totLine2 = totCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    v.totLine2:SetPoint("TOPLEFT", 12, -48)
    v.totLine2:SetWidth(CONTENT_W - 24)
    v.totLine2:SetJustifyH("LEFT")
    v.totLine2:SetWordWrap(false)
    v.totLine2:SetTextColor(0.56, 0.88, 0.82)

    local famCard = C.CreateCard(v, 274, 418)
    famCard:SetPoint("TOPLEFT", 0, -72)
    AddCardHeader(famCard, L["家族角色档案"], L["点击切换"])
    v.famScroll = C.CreateScrollArea(famCard, 254, 374)
    v.famScroll:SetPoint("TOPLEFT", 10, -34)
    v.famPool = {}

    local ulCard = C.CreateCard(v, 400, 418, C.COLORS.borderGold)
    ulCard:SetPoint("TOPLEFT", 282, -72)
    AddCardHeader(ulCard, L["家族传承达成记录"], "", C.COLORS.textGold)
    v.ulScroll = C.CreateScrollArea(ulCard, 380, 374)
    v.ulScroll:SetPoint("TOPLEFT", 10, -34)
    v.ulPool = {}

    function v:Refresh()
        if AC.Profile and AC.Profile.GetAccountCareerTotals then
            local tot = AC.Profile.GetAccountCareerTotals()
            self.totLine1:SetText(string.format(L["全战网累计：斩怪 %d  ·  露营 %d 次  ·  总赚金 %s  ·  阵亡 %d 次"],
                tot.totalMobs or 0, tot.totalCamps or 0, AC.FormatMoney(tot.totalGold or 0), tot.totalDeaths or 0))
            local sup = {}
            if tot.topSlayer then table.insert(sup, string.format(L["最能打：%s (%d)"], tot.topSlayer.name, tot.topSlayer.val)) end
            if tot.topCamper then table.insert(sup, string.format(L["最爱露营：%s (%d次)"], tot.topCamper.name, tot.topCamper.val)) end
            if tot.topEarner then table.insert(sup, string.format(L["最能赚：%s (%s)"], tot.topEarner.name, AC.FormatMoney(tot.topEarner.val))) end
            self.totLine2:SetText(#sup > 0 and table.concat(sup, "   ·   ") or L["登录更多小号后自动汇总家族之最"])
        end

        local data = AC.Analytics.GetAccountLegacyProgress("all")
        ClearPool(self.famPool)
        local fy = 0
        for idx, fc in ipairs(data.familyContributions or {}) do
            local row = self.famPool[idx]
            if not row then
                row = CreateFrame("Button", nil, self.famScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(240, 56)
                C.ApplyBox(row, { 0.11, 0.095, 0.082, 0.94 }, { 0.36, 0.30, 0.21, 0.78 }, 1)
                row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                row.name:SetPoint("TOPLEFT", 10, -8)
                row.cnt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.cnt:SetPoint("TOPRIGHT", -10, -9)
                row.cnt:SetTextColor(0.95, 0.80, 0.42)
                row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.meta:SetPoint("TOPLEFT", 10, -25)
                row.meta:SetTextColor(0.68, 0.62, 0.52)
                row.items = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.items:SetPoint("TOPLEFT", 10, -39)
                row.items:SetWidth(220)
                row.items:SetJustifyH("LEFT")
                row.items:SetWordWrap(false)
                row.items:SetTextColor(0.50, 0.88, 0.82)
                self.famPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -fy)
            local cr, cg, cb = AC.GetClassColorRGB(fc.classToken)
            row.name:SetText(fc.charName)
            row.name:SetTextColor(cr, cg, cb)
            row.cnt:SetText(string.format(L["%d 项传承"], fc.count))
            row.meta:SetText(string.format("Lv.%d %s · %.1fh", fc.level, fc.className, (fc.playedSec or 0) / 3600))
            row.items:SetText(#(fc.items or {}) > 0 and table.concat(fc.items, "、", 1, math.min(4, #fc.items)) or L["旅途启程中"])
            local targetGuid, targetCharName = fc.guid, fc.charName
            row:SetScript("OnClick", function()
                if AC.Drill then
                    AC.Drill.Push("alt_inspector", { charKey = targetGuid }, (targetCharName or L["角色"]) .. L[" 巡检"])
                else
                    selectedCharKey = targetGuid
                    AC.RefreshUI()
                end
            end)
            row:Show()
            fy = fy + 62
        end
        self.famScroll:SetContentHeight(math.max(10, fy))

        ClearPool(self.ulPool)
        local uy = 0
        for idx, u in ipairs(data.unlockHistory or {}) do
            local row = self.ulPool[idx]
            if not row then
                row = CreateFrame("Frame", nil, self.ulScroll.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
                row:SetSize(364, 36)
                C.ApplyBox(row, { 0.10, 0.088, 0.076, 0.85 }, { 0.28, 0.23, 0.16, 0.60 }, 1)
                row.top = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.top:SetPoint("TOPLEFT", 8, -5)
                row.top:SetWidth(250)
                row.top:SetJustifyH("LEFT")
                row.top:SetWordWrap(false)
                row.time = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.time:SetPoint("TOPRIGHT", -8, -5)
                row.time:SetTextColor(0.56, 0.51, 0.43)
                row.bot = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.bot:SetPoint("TOPLEFT", 8, -20)
                row.bot:SetTextColor(0.68, 0.62, 0.52)
                self.ulPool[idx] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -uy)
            row.top:SetText("|cFFF2CC73★|r " .. u.name)
            row.time:SetText(FormatShortDate(u.unlockedAt))
            local loc = (u.subzone and u.subzone ~= "") and (u.zone .. " · " .. u.subzone) or (u.zone or "")
            row.bot:SetText(string.format("%s (Lv.%d) · %s", u.charName, u.level or 1, loc))
            row:Show()
            uy = uy + 40
        end
        self.ulScroll:SetContentHeight(math.max(10, uy))
    end

    return v
end

-- ============================================================================
-- 4. Character Switcher Dropdown & Shell Frame
-- ============================================================================

local function ToggleCharacterDropdown(anchorBtn)
    local chars = AC.Analytics.ListCharacters()
    if #chars < 2 then return end
    local C = GetC()
    if not charDropdown then
        local dd = CreateFrame("Frame", nil, AC.uiFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
        dd:SetFrameStrata("DIALOG")
        dd:SetWidth(180)
        C.ApplyBox(dd, { 0.06, 0.052, 0.045, 0.98 }, C.COLORS.borderGold, 1)
        dd.pool = {}
        charDropdown = dd
    end
    if charDropdown:IsShown() then
        charDropdown:Hide()
        return
    end

    ClearPool(charDropdown.pool)
    local y = 6
    for idx, ch in ipairs(chars) do
        local btn = charDropdown.pool[idx]
        if not btn then
            btn = CreateFrame("Button", nil, charDropdown)
            btn:SetSize(168, 34)
            btn.hl = btn:CreateTexture(nil, "BACKGROUND")
            btn.hl:SetAllPoints(btn)
            btn.hl:SetColorTexture(0.28, 0.21, 0.11, 0.85)
            btn.hl:Hide()
            btn.name = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            btn.name:SetPoint("TOPLEFT", 6, -3)
            btn.sub = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            btn.sub:SetPoint("TOPLEFT", 6, -18)
            btn.sub:SetTextColor(0.64, 0.58, 0.49)
            btn:SetScript("OnEnter", function(s) s.hl:Show() end)
            btn:SetScript("OnLeave", function(s) s.hl:Hide() end)
            charDropdown.pool[idx] = btn
        end
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", 6, -y)
        local cr, cg, cb = AC.GetClassColorRGB(ch.classToken)
        btn.name:SetText(ch.name .. (ch.isLive and L[" (当前)"] or ""))
        btn.name:SetTextColor(cr, cg, cb)
        btn.sub:SetText(string.format("Lv.%d %s", ch.level, ch.className))
        btn:SetScript("OnClick", function()
            selectedCharKey = ch.guid
            charDropdown:Hide()
            AC.RefreshUI()
        end)
        btn:Show()
        y = y + 36
    end
    charDropdown:SetHeight(math.max(44, y + 4))
    charDropdown:ClearAllPoints()
    charDropdown:SetPoint("TOPLEFT", anchorBtn, "BOTTOMLEFT", 0, -4)
    charDropdown:Show()
end

local PRIMARY_NAV_KEYS = { "overview", "journey", "gold", "armory", "profile", "catalog", "family" }

local function CreateMainPanel()
    if AC.uiFrame then
        return AC.uiFrame
    end
    local C = GetC()

    local f = CreateFrame("Frame", "ForeverTaleMainFrame", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(PANEL_W, PANEL_H)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 16)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local pt, _, relPt, x, y = self:GetPoint()
        if AC.charDB then
            AC.charDB.uiPos = { pt, relPt, math.floor(x + 0.5), math.floor(y + 0.5) }
        end
    end)
    if AC.charDB and AC.charDB.uiPos then
        local p = AC.charDB.uiPos
        f:ClearAllPoints()
        f:SetPoint(p[1] or "CENTER", UIParent, p[2] or "CENTER", p[3] or 0, p[4] or 16)
    end
    C.ApplyBox(f, C.COLORS.panelBg, C.COLORS.borderGold, 2)
    C.AddGoldCorners(f, 16, 2)

    -- Left Sidebar (192px)
    local sidebar = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    sidebar:SetPoint("TOPLEFT", 2, -2)
    sidebar:SetPoint("BOTTOMLEFT", 2, 2)
    sidebar:SetWidth(SIDEBAR_W)
    C.ApplyBox(sidebar, C.COLORS.sidebarBg, { 0.30, 0.24, 0.16, 0.70 }, 1)

    local brandIcon = sidebar:CreateTexture(nil, "ARTWORK")
    brandIcon:SetSize(22, 22)
    brandIcon:SetPoint("TOPLEFT", 11, -12)
    brandIcon:SetTexture(AC.LOGO_TEXTURE)
    brandIcon:SetTexCoord(0.03, 0.97, 0.03, 0.97)

    local brand = sidebar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    brand:SetPoint("LEFT", brandIcon, "RIGHT", 6, 0)
    brand:SetText(L["ForeverTale"])
    brand:SetTextColor(0.96, 0.80, 0.42)
    f.brandText = brand

    local verLogBtn = CreateFrame("Button", nil, sidebar)
    verLogBtn:SetSize(SIDEBAR_W - 24, 18)
    verLogBtn:SetPoint("TOPLEFT", 14, -35)

    f.rankSubText = verLogBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.rankSubText:SetPoint("LEFT", 0, 0)
    f.rankSubText:SetWidth(76)
    f.rankSubText:SetJustifyH("LEFT")
    f.rankSubText:SetWordWrap(false)
    f.rankSubText:SetTextColor(0.58, 0.52, 0.44)

    f.changelogLink = verLogBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.changelogLink:SetPoint("RIGHT", 0, 0)
    f.changelogLink:SetText(L["更新日志 >"])
    f.changelogLink:SetTextColor(0.84, 0.70, 0.36)

    verLogBtn:SetScript("OnEnter", function(self)
        f.rankSubText:SetTextColor(0.92, 0.84, 0.68)
        f.changelogLink:SetTextColor(1.0, 0.86, 0.46)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L["查看 ForeverTale 更新日志"], 0.96, 0.80, 0.42)
            GameTooltip:AddLine(L["点击查阅历代版本新增功能与改进记录"], 0.80, 0.76, 0.68, true)
            GameTooltip:Show()
        end
    end)
    verLogBtn:SetScript("OnLeave", function()
        f.rankSubText:SetTextColor(0.58, 0.52, 0.44)
        f.changelogLink:SetTextColor(0.84, 0.70, 0.36)
        if GameTooltip then GameTooltip:Hide() end
    end)
    verLogBtn:SetScript("OnClick", function()
        if AC.ShowChangelog then AC.ShowChangelog(false) end
    end)

    -- Character Box
    local charBtn = CreateFrame("Button", nil, sidebar, BackdropTemplateMixin and "BackdropTemplate" or nil)
    charBtn:SetSize(SIDEBAR_W - 22, 54)
    charBtn:SetPoint("TOPLEFT", 11, -56)
    C.ApplyBox(charBtn, { 0.10, 0.086, 0.070, 0.96 }, { 0.46, 0.36, 0.20, 0.85 }, 1)

    f.charNameText = charBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.charNameText:SetPoint("TOPLEFT", 10, -9)
    f.charNameText:SetWidth(134)
    f.charNameText:SetJustifyH("LEFT")
    f.charNameText:SetWordWrap(false)

    f.charArrow = charBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.charArrow:SetPoint("TOPRIGHT", -10, -10)
    f.charArrow:SetText("v")
    f.charArrow:SetTextColor(0.92, 0.76, 0.38)

    f.charMetaText = charBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.charMetaText:SetPoint("TOPLEFT", 10, -31)
    f.charMetaText:SetWidth(150)
    f.charMetaText:SetJustifyH("LEFT")
    f.charMetaText:SetWordWrap(false)
    f.charMetaText:SetTextColor(0.76, 0.66, 0.52)

    charBtn:SetScript("OnClick", function(s) ToggleCharacterDropdown(s) end)

    -- Primary Navigation (典籍手卷风: 6 core chapters; 群英族谱 auto-hides when < 2 chars)
    local navDefs = {
        { key = "overview", labelKey = "行者小传",   icon = AC.LOGO_TEXTURE },
        { key = "journey",  labelKey = "山河行纪",   icon = "Interface\\Icons\\INV_Misc_Map_01" },
        { key = "gold",     labelKey = "行囊金簿",   icon = "Interface\\Icons\\INV_Misc_Coin_02" },
        { key = "armory",   labelKey = "兵器谱",     icon = "Interface\\Icons\\INV_Chest_Plate06" },
        { key = "profile",  labelKey = "艾泽浮生录", icon = "Interface\\Icons\\INV_Misc_Note_01" },
        { key = "catalog",  labelKey = "薪火传承",   icon = "Interface\\Icons\\Achievement_General" },
        { key = "family",   labelKey = "群英族谱",   icon = "Interface\\Icons\\INV_Banner_03" },
    }
    for i, nd in ipairs(navDefs) do
        local nb = CreateFrame("Button", nil, sidebar, BackdropTemplateMixin and "BackdropTemplate" or nil)
        nb:SetSize(SIDEBAR_W - 20, 30)
        nb:SetPoint("TOPLEFT", 10, -116 - (i - 1) * 34)
        C.ApplyBox(nb, { 0.08, 0.07, 0.06, 0.0 }, { 0.30, 0.24, 0.16, 0.0 }, 1)

        nb.bar = nb:CreateTexture(nil, "OVERLAY")
        nb.bar:SetPoint("LEFT", 0, 0)
        nb.bar:SetSize(3, 22)
        nb.bar:SetColorTexture(0.95, 0.78, 0.38, 1)
        nb.bar:Hide()

        nb.icon = nb:CreateTexture(nil, "ARTWORK")
        nb.icon:SetSize(16, 16)
        nb.icon:SetPoint("LEFT", 10, 0)
        nb.icon:SetTexture(nd.icon)
        nb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        nb.labelKey = nd.labelKey
        nb.label = nb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        nb.label:SetPoint("LEFT", nb.icon, "RIGHT", 8, 0)
        nb.label:SetText(L[nd.labelKey])
        nb.label:SetTextColor(0.78, 0.72, 0.62)

        nb:SetScript("OnEnter", function(s)
            if activeTab ~= nd.key then
                s:SetBackdropColor(0.14, 0.12, 0.09, 0.85)
                s.label:SetTextColor(0.96, 0.88, 0.70)
            end
        end)
        nb:SetScript("OnLeave", function(s)
            if activeTab ~= nd.key then
                s:SetBackdropColor(0.08, 0.07, 0.06, 0.0)
                s.label:SetTextColor(0.78, 0.72, 0.62)
            end
        end)
        nb:SetScript("OnClick", function()
            AC.OpenTab(nd.key)
        end)
        navButtons[nd.key] = nb
    end

    -- Bottom Sidebar: Travel Postcard + Quick Note + Settings
    local posterBtn = C.CreatePillButton(sidebar, L["★ 旅行手账"], SIDEBAR_W - 22, 34, function()
        if AC.ShowPoster then
            AC.ShowPoster(selectedCharKey)
        end
    end, true)
    posterBtn:SetPoint("BOTTOMLEFT", 11, 52)
    f.posterBtn = posterBtn

    local noteBtn = C.CreatePillButton(sidebar, L["记随笔"], 81, 26, function()
        ShowNoteDialog()
    end)
    noteBtn:SetPoint("BOTTOMLEFT", 11, 18)
    f.noteBtn = noteBtn

    local cfgBtn = C.CreatePillButton(sidebar, L["设置"], 81, 26, function()
        if AC.OpenSettings then AC.OpenSettings() end
    end)
    cfgBtn:SetPoint("LEFT", noteBtn, "RIGHT", 8, 0)
    f.cfgBtn = cfgBtn

    -- Top Headline Strip (Travel Summary + ? Guide + × Close)
    local topStrip = C.CreateCard(f, CONTENT_W - 64, 44, C.COLORS.borderGold)
    topStrip:SetPoint("TOPLEFT", CONTENT_X, -12)

    f.statPlayed = topStrip:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.statPlayed:SetPoint("LEFT", 16, 0)
    f.statPlayed:SetTextColor(0.96, 0.80, 0.42)

    f.statFootprint = topStrip:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.statFootprint:SetPoint("CENTER", 0, 0)
    f.statFootprint:SetTextColor(0.48, 0.88, 0.84)

    local legacyStatBtn = CreateFrame("Button", nil, topStrip)
    legacyStatBtn:SetSize(184, 32)
    legacyStatBtn:SetPoint("RIGHT", -12, 0)
    f.statLegacy = legacyStatBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.statLegacy:SetPoint("RIGHT", 0, 0)
    f.statLegacy:SetTextColor(0.44, 0.89, 0.60)
    legacyStatBtn:SetScript("OnClick", function()
        AC.OpenTab("catalog")
    end)
    legacyStatBtn:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        local leg = AC.Analytics and AC.Analytics.GetAccountLegacyProgress("all") or nil
        local s = leg and leg.summary or nil
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L["薪火传承进度（战网全角色共享）"], 0.96, 0.82, 0.44)
        if s and (s.legacyPointsTotal or 0) > 0 then
            GameTooltip:AddDoubleLine(L["传承点数（对应 Y 面板）："],
                string.format("%d / %d", s.legacyPointsCompleted or 0, s.legacyPointsTotal),
                0.78, 0.75, 0.70, 0.46, 0.92, 0.64)
        end
        if s and (s.zoneExploreTotal or 0) > 0 then
            GameTooltip:AddDoubleLine(L["单图探索制霸："],
                string.format("%d / %d 图", s.zoneExploreCompleted or 0, s.zoneExploreTotal),
                0.78, 0.75, 0.70, 0.50, 0.90, 0.86)
        end
        GameTooltip:AddLine(L["点击打开「薪火传承」查看全部明细与推荐路线"], 0.65, 0.62, 0.56)
        GameTooltip:Show()
    end)
    legacyStatBtn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    local helpBtn = C.CreatePillButton(f, "?", 26, 26, function()
        ShowOnboarding(1)
    end)
    helpBtn:SetPoint("TOPRIGHT", -44, -21)

    local closeBtn = C.CreatePillButton(f, "×", 26, 26, function()
        f:Hide()
    end)
    closeBtn:SetPoint("TOPRIGHT", -12, -21)

    -- Content Host (below top strip)
    local contentHost = CreateFrame("Frame", nil, f)
    contentHost:SetPoint("TOPLEFT", CONTENT_X, -66)
    contentHost:SetSize(CONTENT_W, 492)

    views.overview = BuildOverviewView(contentHost)
    views.journey  = BuildJourneyView(contentHost)
    views.gold     = BuildGoldView(contentHost)
    views.armory   = BuildArmoryView(contentHost)
    views.profile  = BuildProfileView(contentHost)
    views.catalog  = BuildCatalogView(contentHost)
    views.family   = BuildFamilyView(contentHost)

    for _, vw in pairs(views) do
        vw:Hide()
    end

    if AC.Drill and AC.Drill.Attach then
        AC.Drill.Attach(contentHost, {
            getCharKey = function() return selectedCharKey or AC.charKey end,
            setCharKey = function(k) selectedCharKey = k end,
            onVisibilityChange = function(drillActive)
                if drillActive then
                    for _, vw in pairs(views) do vw:Hide() end
                else
                    for key, vw in pairs(views) do
                        if key == activeTab then
                            vw:Show()
                            if vw.Refresh then vw:Refresh() end
                        else
                            vw:Hide()
                        end
                    end
                end
            end,
        })
    end

    f:SetScript("OnHide", function()
        if charDropdown then charDropdown:Hide() end
    end)

    f:Hide()
    AC.uiFrame = f
    return f
end

local function UpdateShellVisuals()
    if not AC.uiFrame then return end
    if AC.uiFrame.brandText then AC.uiFrame.brandText:SetText(L["ForeverTale"]) end
    if AC.uiFrame.posterBtn and AC.uiFrame.posterBtn.label then AC.uiFrame.posterBtn.label:SetText(L["★ 旅行手账"]) end
    if AC.uiFrame.noteBtn and AC.uiFrame.noteBtn.label then AC.uiFrame.noteBtn.label:SetText(L["记随笔"]) end
    if AC.uiFrame.cfgBtn and AC.uiFrame.cfgBtn.label then AC.uiFrame.cfgBtn.label:SetText(L["设置"]) end
    local chars = AC.Analytics.ListCharacters()
    local hasAlts = #chars >= 2
    AC.uiFrame.charArrow:SetShown(hasAlts)
    if navButtons.family then
        navButtons.family:SetShown(hasAlts)
    end
    if not hasAlts and activeTab == "family" then
        activeTab = "overview"
    end

    local ov = AC.Analytics.GetOverview(selectedCharKey)
    if ov and ov.meta then
        local cr, cg, cb = AC.GetClassColorRGB(ov.meta.classToken)
        AC.uiFrame.charNameText:SetText(ov.meta.name or L["艾泽拉斯旅人"])
        AC.uiFrame.charNameText:SetTextColor(cr, cg, cb)
        AC.uiFrame.charMetaText:SetText(string.format("Lv.%d %s · %.1fh",
            ov.level or 1, ov.meta.className or "", (ov.totalPlayedSec or 0) / 3600))
        AC.uiFrame.rankSubText:SetText("v" .. AC.VERSION)
        AC.uiFrame.statPlayed:SetText(string.format("★ Lv.%d · %.1fh", ov.level or 1, (ov.totalPlayedSec or 0) / 3600))
        AC.uiFrame.statFootprint:SetText(string.format(L["◎ %d 图 · %d 航次"], ov.zonesVisited or 0, ov.totalFlights or 0))
    end

    local leg = AC.Analytics.GetAccountLegacyProgress("all")
    if leg and leg.summary then
        local s = leg.summary
        local legStr
        if (s.legacyPointsTotal or 0) > 0 then
            legStr = string.format(L["◆ 传承点 %d/%d"], s.legacyPointsCompleted or 0, s.legacyPointsTotal)
        elseif (s.total or 0) > 0 then
            legStr = string.format(L["◆ 传承 %d/%d"], s.completed or 0, s.total)
        else
            legStr = string.format(L["◆ 传承 %d"], s.completed or 0)
        end
        AC.uiFrame.statLegacy:SetText(legStr)
    end

    for _, key in ipairs(PRIMARY_NAV_KEYS) do
        local nb = navButtons[key]
        if nb then
            if nb.labelKey and nb.label then
                nb.label:SetText(L[nb.labelKey])
            end
            if key == activeTab then
                nb:SetBackdropColor(0.19, 0.14, 0.08, 0.98)
                nb:SetBackdropBorderColor(0.86, 0.66, 0.28, 0.92)
                nb.bar:Show()
                nb.label:SetTextColor(0.99, 0.91, 0.68)
            else
                nb:SetBackdropColor(0.08, 0.07, 0.06, 0.0)
                nb:SetBackdropBorderColor(0.30, 0.24, 0.16, 0.0)
                nb.bar:Hide()
                nb.label:SetTextColor(0.78, 0.72, 0.62)
            end
        end
    end
end

function AC.RefreshUI()
    if not AC.uiFrame or not AC.uiFrame:IsShown() then
        return
    end
    if not selectedCharKey then
        selectedCharKey = AC.charKey
    end
    UpdateShellVisuals()
    if AC.Drill and AC.Drill.IsActive and AC.Drill.IsActive() then
        for _, vw in pairs(views) do vw:Hide() end
        AC.Drill.Refresh()
        return
    end
    for key, vw in pairs(views) do
        if key == activeTab then
            vw:Show()
            if vw.Refresh then
                vw:Refresh()
            end
        else
            vw:Hide()
        end
    end
end

function AC.OpenTab(tabKey)
    if AC.Drill and AC.Drill.Clear then
        AC.Drill.Clear()
    end
    if tabKey == "footprint" or tabKey == "zones" or tabKey == "chronicle" then
        tabKey = "journey"
    elseif tabKey == "heritage" or tabKey == "legacy" or tabKey == "heritage_home" then
        tabKey = "catalog"
    elseif tabKey == "gear" or tabKey == "weapons" then
        tabKey = "armory"
    elseif tabKey == "bosses" or tabKey == "boss" then
        profileSubTab = "bosses"
        tabKey = "profile"
    elseif tabKey == "rivals" or tabKey == "rival" or tabKey == "nemesis" or tabKey == "pvp" then
        profileSubTab = "rivals"
        tabKey = "profile"
    elseif tabKey == "companions" or tabKey == "allies" or tabKey == "ally" or tabKey == "party" or tabKey == "teammates" or tabKey == "friends" then
        profileSubTab = "companions"
        tabKey = "profile"
    elseif tabKey == "career" or tabKey == "rep" then
        tabKey = "profile"
    elseif tabKey == "notes" or tabKey == "more" then
        tabKey = "overview"
    end
    if not views[tabKey] and tabKey ~= "overview" and tabKey ~= "journey"
        and tabKey ~= "gold" and tabKey ~= "armory" and tabKey ~= "profile" and tabKey ~= "catalog" and tabKey ~= "family" then
        tabKey = "overview"
    end
    activeTab = tabKey
    local f = CreateMainPanel()
    if not selectedCharKey then
        selectedCharKey = AC.charKey
    end
    f:Show()
    AC.RefreshUI()
    if not AC.GetSetting("onboardingDone") then
        ShowOnboarding(1)
    end
end

function AC.ToggleUI()
    local f = CreateMainPanel()
    if f:IsShown() then
        f:Hide()
    else
        if not selectedCharKey then
            selectedCharKey = AC.charKey
        end
        f:Show()
        AC.RefreshUI()
        if not AC.GetSetting("onboardingDone") then
            ShowOnboarding(1)
        end
    end
end
