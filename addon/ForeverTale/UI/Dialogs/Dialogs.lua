-- ForeverTale: Utility Modals & Interactive Dialogs (Note, Export, Feedback, Rivals, Ally Note, Goal, Onboarding)

local _, AC = ...
local L = AC.L

local VV = AC.VisualViews
local ClearPool = VV.ClearPool
local FormatShortDate = VV.FormatShortDate
local AddCardHeader = VV.AddCardHeader

local function GetC()
    return AC.Charts
end

local Dialogs = {}
AC.Dialogs = Dialogs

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
                if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_save") end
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

    local text = AC.Analytics and AC.Analytics.BuildMarkdownRecap(AC.GetSelectedCharKey()) or ""
    AC.exportDialog.editBox:SetText(text)
    AC.exportDialog:Show()
    AC.exportDialog.editBox:SetFocus()
    AC.exportDialog.editBox:HighlightText()
end

function AC.ShowFeedbackDialog()
    local C = GetC()
    if not AC.feedbackDialog then
        local links = AC.COMMUNITY_LINKS or {}
        local items = {}
        if type(links.nga) == "string" and links.nga ~= "" then
            table.insert(items, {
                badge = "NGA",
                badgeBg = { 0.34, 0.24, 0.08, 0.94 },
                badgeBorder = { 0.94, 0.74, 0.32, 0.95 },
                badgeTxt = { 1.0, 0.86, 0.46 },
                title = L["NGA 玩家社区主帖（中文反馈与许愿）"],
                url = links.nga,
            })
        end
        table.insert(items, {
            badge = "CurseForge",
            badgeBg = { 0.32, 0.14, 0.06, 0.94 },
            badgeBorder = { 0.95, 0.46, 0.24, 0.95 },
            badgeTxt = { 1.0, 0.66, 0.44 },
            title = L["CurseForge 插件主页（下载更新与评论区留言）"],
            url = links.curseforge or "https://wow.curseforge.com/projects/1844755",
        })
        table.insert(items, {
            badge = "GitHub",
            badgeBg = { 0.10, 0.14, 0.20, 0.94 },
            badgeBorder = { 0.44, 0.72, 0.96, 0.95 },
            badgeTxt = { 0.68, 0.88, 1.0 },
            title = L["GitHub Issues（提交 Bug 报告与新功能建议）"],
            url = links.github or "https://github.com/Tigerioo/ForeverTale/issues",
        })

        local rowH = 68
        local dlgH = 114 + #items * rowH + 44
        local d = CreateFrame("Frame", "ForeverTaleFeedbackDialog", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(510, dlgH)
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
        title:SetPoint("TOPLEFT", 18, -14)
        title:SetText(L["ForeverTale · 反馈建议与社区主页"])
        title:SetTextColor(0.96, 0.82, 0.46)

        local closeX = C.CreatePillButton(d, "×", 24, 24, function() d:Hide() end)
        closeX:SetPoint("TOPRIGHT", -12, -12)

        local sub = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sub:SetPoint("TOPLEFT", 18, -40)
        sub:SetWidth(474)
        sub:SetJustifyH("LEFT")
        sub:SetSpacing(3)
        sub:SetTextColor(0.76, 0.72, 0.62)
        sub:SetText(L["你的每一条建议都在塑造 ForeverTale！因魔兽客户端限制无法直接跳转浏览器，点击下方「选中」或链接框后按 Ctrl+C / Cmd+C 即可复制："])

        d.boxes = {}
        local startY = -78
        for i, item in ipairs(items) do
            local card = CreateFrame("Frame", nil, d, BackdropTemplateMixin and "BackdropTemplate" or nil)
            card:SetPoint("TOPLEFT", 16, startY - (i - 1) * rowH)
            card:SetSize(478, 60)
            C.ApplyBox(card, { 0.075, 0.066, 0.056, 0.94 }, { 0.40, 0.33, 0.22, 0.74 }, 1)

            local pill = CreateFrame("Frame", nil, card, BackdropTemplateMixin and "BackdropTemplate" or nil)
            pill:SetPoint("TOPLEFT", 8, -7)
            pill:SetSize(74, 18)
            C.ApplyBox(pill, item.badgeBg, item.badgeBorder, 1)
            local pTxt = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            pTxt:SetPoint("CENTER", 0, 0)
            pTxt:SetText(item.badge)
            pTxt:SetTextColor(item.badgeTxt[1], item.badgeTxt[2], item.badgeTxt[3])

            local lbl = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            lbl:SetPoint("LEFT", pill, "RIGHT", 8, 0)
            lbl:SetText(item.title)
            lbl:SetTextColor(0.92, 0.86, 0.74)

            local eb = CreateFrame("EditBox", nil, card, BackdropTemplateMixin and "BackdropTemplate" or nil)
            eb:SetPoint("BOTTOMLEFT", 8, 7)
            eb:SetSize(386, 24)
            eb:SetAutoFocus(false)
            eb:SetFontObject(GameFontHighlightSmall)
            eb:SetTextInsets(8, 8, 0, 0)
            C.ApplyBox(eb, { 0.035, 0.032, 0.028, 0.98 }, { 0.46, 0.37, 0.22, 0.82 }, 1)
            eb:SetText(item.url)
            eb._origUrl = item.url

            local function SelectUrl()
                eb:SetText(eb._origUrl)
                eb:SetFocus()
                eb:HighlightText()
            end
            eb:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
            eb:SetScript("OnMouseUp", function() SelectUrl() end)
            eb:SetScript("OnTextChanged", function(self, isUser)
                if isUser then
                    self:SetText(self._origUrl)
                    self:HighlightText()
                end
            end)
            eb:SetScript("OnEscapePressed", function() d:Hide() end)

            local copyBtn = C.CreatePillButton(card, L["选中"], 64, 24, function()
                SelectUrl()
                AC.Print(string.format(L["已选中 %s 链接，按 Ctrl+C / Cmd+C 复制并在浏览器打开。"], item.badge))
            end, i == 1)
            copyBtn:SetPoint("BOTTOMRIGHT", -8, 7)
            copyBtn:SetWidth(68)
            d.boxes[i] = eb
        end

        local foot = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        foot:SetPoint("BOTTOMLEFT", 18, 16)
        foot:SetTextColor(0.58, 0.86, 0.82)
        foot:SetText(string.format(L["当前版本：ForeverTale v%s · 输入 /ft feedback 可随时打开"], AC.VERSION))

        local okBtn = C.CreatePillButton(d, L["关闭"], 78, 26, function() d:Hide() end)
        okBtn:SetPoint("BOTTOMRIGHT", -16, 12)

        AC.feedbackDialog = d
    end

    AC.feedbackDialog:Show()
    if AC.feedbackDialog.Raise then AC.feedbackDialog:Raise() end
    if AC.feedbackDialog.boxes and AC.feedbackDialog.boxes[1] then
        local eb1 = AC.feedbackDialog.boxes[1]
        eb1:SetText(eb1._origUrl)
        eb1:SetFocus()
        eb1:HighlightText()
    end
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
        empty.left:SetText(L["还没有已完成的小目标，从攒够 100金 开始吧！"])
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
-- One-Life Mode Modals: Iron Oath Enrollment & Fallen Epitaph Editor
-- ============================================================================

local function ShowOneLifeEnrollDialog()
    local C = GetC()
    if not AC.oneLifeEnrollDialog then
        local d = CreateFrame("Frame", "ForeverTaleOneLifeEnrollDialog", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(486, 434)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 24)
        d:SetFrameStrata("DIALOG")
        d:SetClampedToScreen(true)
        d:EnableMouse(true)
        d:SetMovable(true)
        d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart", d.StartMoving)
        d:SetScript("OnDragStop", d.StopMovingOrSizing)
        C.ApplyBox(d, { 0.068, 0.056, 0.048, 0.99 }, C.COLORS.borderGold, 2)
        C.AddGoldCorners(d, 14, 2)

        local title = d:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 18, -14)
        title:SetText(L["铁血一命誓约书 · Oath of One Life"])
        title:SetTextColor(0.98, 0.82, 0.42)
        d.title = title

        local sub = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sub:SetPoint("TOPLEFT", 18, -36)
        sub:SetWidth(450)
        sub:SetJustifyH("LEFT")
        sub:SetTextColor(0.76, 0.72, 0.64)
        sub:SetText(L["以暴雪战网服务端总死亡数（stat #60 == 0）为不可篡改铁证；阵亡后永久封存入战网英灵殿。"])

        local statusCard = CreateFrame("Frame", nil, d, BackdropTemplateMixin and "BackdropTemplate" or nil)
        statusCard:SetPoint("TOPLEFT", 18, -62)
        statusCard:SetSize(450, 52)
        C.ApplyBox(statusCard, { 0.095, 0.082, 0.066, 0.96 }, { 0.52, 0.42, 0.24, 0.85 }, 1)
        d.statusCard = statusCard

        d.eligTitle = statusCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        d.eligTitle:SetPoint("TOPLEFT", 12, -8)
        d.eligDesc = statusCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        d.eligDesc:SetPoint("TOPLEFT", 12, -28)
        d.eligDesc:SetWidth(426)
        d.eligDesc:SetJustifyH("LEFT")
        d.eligDesc:SetWordWrap(false)

        local affixLbl = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        affixLbl:SetPoint("TOPLEFT", 18, -126)
        affixLbl:SetText(L["可选硬核自强词缀（SSF · 破戒仅降级词缀，不剥夺一命存活资格）"])
        affixLbl:SetTextColor(0.94, 0.80, 0.46)

        local function MakeCheck(y, label)
            local cb = CreateFrame("CheckButton", nil, d, "InterfaceOptionsCheckButtonTemplate")
            cb:SetPoint("TOPLEFT", 18, y)
            if cb.Text then
                cb.Text:SetText("  " .. label)
                cb.Text:SetTextColor(0.92, 0.86, 0.74)
            end
            return cb
        end

        d.cbNoAH = MakeCheck(-148, L["禁拍卖行（No AH · 服务端 #329/#330/#919 双核验）"])
        d.cbNoTrade = MakeCheck(-174, L["禁玩家交易（No Trade · 成交瞬间判定，看框不误判）"])
        d.cbNoMail = MakeCheck(-200, L["禁资助邮件（No Mail · 豁免 NPC/任务邮件，服务端 #1148 核验）"])

        local soloLbl = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        soloLbl:SetPoint("TOPLEFT", 22, -234)
        soloLbl:SetText(L["组队规则（独行侠词缀 · 含 10 秒误组宽限期）："])
        soloLbl:SetTextColor(0.84, 0.78, 0.66)

        d.soloMode = "off"
        d.soloBtns = {}
        local soloOpts = {
            { key = "off",          label = L["允许组队"],         w = 112 },
            { key = "dungeon_only", label = L["野外独狼(可5人本)"], w = 166 },
            { key = "strict_solo",  label = L["纯独狼(禁一切组队)"], w = 156 },
        }
        local function UpdateSoloBtnStyles()
            for _, opt in ipairs(soloOpts) do
                local b = d.soloBtns[opt.key]
                if b then
                    local act = (d.soloMode == opt.key)
                    if act then
                        b:SetBackdropColor(0.78, 0.58, 0.22, 0.96)
                        b:SetBackdropBorderColor(0.98, 0.84, 0.44, 1)
                        b.label:SetTextColor(0.10, 0.08, 0.04)
                    else
                        b:SetBackdropColor(0.12, 0.10, 0.08, 0.95)
                        b:SetBackdropBorderColor(0.42, 0.34, 0.22, 0.80)
                        b.label:SetTextColor(0.84, 0.78, 0.66)
                    end
                end
            end
        end
        local sx = 18
        for _, opt in ipairs(soloOpts) do
            local key = opt.key
            local b = C.CreatePillButton(d, opt.label, opt.w, 26, function()
                d.soloMode = key
                UpdateSoloBtnStyles()
            end)
            b:SetPoint("TOPLEFT", sx, -254)
            d.soloBtns[key] = b
            sx = sx + opt.w + 8
        end
        d.UpdateSoloBtnStyles = UpdateSoloBtnStyles

        local oathLbl = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        oathLbl:SetPoint("TOPLEFT", 18, -294)
        oathLbl:SetText(L["出征宣言（将铭刻于一命档案与不朽证书）："])
        oathLbl:SetTextColor(0.86, 0.80, 0.66)

        local eb = CreateFrame("EditBox", nil, d, BackdropTemplateMixin and "BackdropTemplate" or nil)
        eb:SetSize(450, 30)
        eb:SetPoint("TOPLEFT", 18, -314)
        eb:SetAutoFocus(false)
        eb:SetFontObject(GameFontHighlight)
        eb:SetTextInsets(8, 8, 0, 0)
        eb:SetMaxLetters(90)
        C.ApplyBox(eb, { 0.04, 0.04, 0.04, 0.98 }, { 0.48, 0.38, 0.22, 0.85 }, 1)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)
        d.oathEdit = eb

        d.cbAnnounce = MakeCheck(-352, L["立誓时向公会发送出征宣言（可在设置中随时关闭）"])

        d.btnConfirm = C.CreatePillButton(d, L["落印立誓 · 开启一命"], 172, 32, function()
            if not AC.OneLife then return end
            local ok = AC.OneLife.Enroll({
                oathText = d.oathEdit:GetText(),
                noAH = d.cbNoAH:GetChecked() == true,
                noTrade = d.cbNoTrade:GetChecked() == true,
                noMail = d.cbNoMail:GetChecked() == true,
                soloMode = d.soloMode,
                announce = d.cbAnnounce:GetChecked() == true,
            })
            if ok then
                d:Hide()
            end
        end, true)
        d.btnConfirm:SetPoint("BOTTOMRIGHT", -18, 16)

        local cancelBtn = C.CreatePillButton(d, L["暂缓"], 84, 32, function() d:Hide() end)
        cancelBtn:SetPoint("RIGHT", d.btnConfirm, "LEFT", -10, 0)

        AC.oneLifeEnrollDialog = d
    end

    local d = AC.oneLifeEnrollDialog
    local elig = AC.OneLife and AC.OneLife.GetEligibility and AC.OneLife.GetEligibility() or { eligible = false, reason = L["模块未就绪"] }

    if elig.eligible then
        local isGold = (elig.projectedTier == "gold")
        d.eligTitle:SetText(isGold and L["🥇 符合【黄金全程认证】资格（Lv.1 零死启程）"] or string.format(L["🥈 符合【服务端零死认证】资格（自 Lv.%d 接入）"], elig.level or 1))
        d.eligTitle:SetTextColor(isGold and 1.0 or 0.56, isGold and 0.82 or 0.90, isGold and 0.34 or 0.86)
        d.eligDesc:SetText(elig.reason or "")
        d.eligDesc:SetTextColor(0.76, 0.90, 0.74)
        d.btnConfirm:Enable()
        d.btnConfirm:SetAlpha(1.0)
    else
        d.eligTitle:SetText(L["当前角色暂不可开启一命模式"])
        d.eligTitle:SetTextColor(0.96, 0.44, 0.40)
        d.eligDesc:SetText(elig.reason or "")
        d.eligDesc:SetTextColor(0.86, 0.72, 0.68)
        d.btnConfirm:Disable()
        d.btnConfirm:SetAlpha(0.45)
    end

    d.cbNoAH:SetChecked(false)
    d.cbNoTrade:SetChecked(false)
    d.cbNoMail:SetChecked(false)
    d.cbAnnounce:SetChecked(AC.GetSetting("oneLifeGuildAnnounce") ~= false)
    d.soloMode = "off"
    d.UpdateSoloBtnStyles()
    d.oathEdit:SetText(L["此生仅有一命，不达 60 誓不回头！"])
    d:Show()
end

local function ShowOneLifeEpitaphDialog(guid, currentText, onSaved)
    local C = GetC()
    if not AC.oneLifeEpitaphDialog then
        local d = CreateFrame("Frame", "ForeverTaleOneLifeEpitaphDialog", UIParent,
            BackdropTemplateMixin and "BackdropTemplate" or nil)
        d:SetSize(440, 142)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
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
        title:SetText(L["镌刻英灵墓志铭（将印在英灵殿与悼念明信片上）"])
        title:SetTextColor(0.95, 0.80, 0.45)

        local eb = CreateFrame("EditBox", nil, d, BackdropTemplateMixin and "BackdropTemplate" or nil)
        eb:SetSize(408, 30)
        eb:SetPoint("TOPLEFT", 16, -42)
        eb:SetAutoFocus(true)
        eb:SetFontObject(GameFontHighlight)
        eb:SetTextInsets(8, 8, 0, 0)
        eb:SetMaxLetters(140)
        C.ApplyBox(eb, { 0.04, 0.04, 0.04, 0.98 }, { 0.48, 0.38, 0.22, 0.85 }, 1)

        local function Submit()
            local text = (eb:GetText() or ""):match("^%s*(.-)%s*$") or ""
            if AC.OneLife and AC.OneLife.SetEpitaph then
                AC.OneLife.SetEpitaph(d._guid, text)
            end
            if type(d._onSaved) == "function" then
                d._onSaved(text)
            end
            d:Hide()
        end
        eb:SetScript("OnEnterPressed", Submit)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)

        local saveBtn = C.CreatePillButton(d, L["刻录墓志铭"], 108, 28, Submit, true)
        saveBtn:SetPoint("BOTTOMRIGHT", -16, 14)
        local cancelBtn = C.CreatePillButton(d, L["取消"], 74, 28, function() d:Hide() end)
        cancelBtn:SetPoint("RIGHT", saveBtn, "LEFT", -8, 0)

        d.editBox = eb
        AC.oneLifeEpitaphDialog = d
    end
    local d = AC.oneLifeEpitaphDialog
    d._guid = guid or AC.charKey
    d._onSaved = onSaved
    d.editBox:SetText(currentText or "")
    d:Show()
    d.editBox:SetFocus()
end

Dialogs.ShowNote = ShowNoteDialog
Dialogs.ShowExport = ShowExportDialog
Dialogs.ShowFeedback = AC.ShowFeedbackDialog
Dialogs.ShowAddRival = ShowAddRivalDialog
Dialogs.ShowAllyNote = ShowAllyNoteDialog
Dialogs.ShowGoal = ShowGoalDialog
Dialogs.ShowOnboarding = ShowOnboarding
Dialogs.ShowOneLifeEnroll = ShowOneLifeEnrollDialog
Dialogs.ShowOneLifeEpitaph = ShowOneLifeEpitaphDialog

AC.OpenOneLifeEnrollDialog = ShowOneLifeEnrollDialog
AC.OpenOneLifeEpitaphDialog = ShowOneLifeEpitaphDialog
