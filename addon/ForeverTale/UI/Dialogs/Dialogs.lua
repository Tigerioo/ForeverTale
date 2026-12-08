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
-- 0. Zero-Taint Combat-Safe ESC Hierarchical Close Helper (0 UISpecialFrames!)
-- ============================================================================
-- NEVER touches UISpecialFrames. Uses OnKeyDown + SetPropagateKeyboardInput ONLY
-- while out of combat, and automatically suspends keyboard capture on combat start.

local safeEscFrames = {}
local safeEscEventsHooked = false

local function IsInCombatLockdownSafe()
    return type(InCombatLockdown) == "function"
        and AC.SafeBool(AC.SafeCall(InCombatLockdown)) == true
end

local function SafeHookScript(frame, eventName, handler)
    if not frame then return end
    if type(frame.HookScript) == "function" then
        local ok = pcall(frame.HookScript, frame, eventName, handler)
        if ok then return end
    end
    local prev = type(frame.GetScript) == "function" and frame:GetScript(eventName) or nil
    if type(frame.SetScript) == "function" then
        frame:SetScript(eventName, function(self, ...)
            if prev then prev(self, ...) end
            handler(self, ...)
        end)
    end
end

local function SyncFrameKeyboardCapture(frame, shouldEnable)
    if not frame or IsInCombatLockdownSafe() then
        if frame and not shouldEnable then
            frame._safeEscActive = false
        end
        return
    end
    frame._safeEscNeedsRestore = false
    if shouldEnable then
        if type(frame.EnableKeyboard) == "function" then
            pcall(frame.EnableKeyboard, frame, true)
        end
        if type(frame.SetPropagateKeyboardInput) == "function" then
            pcall(frame.SetPropagateKeyboardInput, frame, true)
        end
        frame._safeEscActive = true
    else
        if type(frame.SetPropagateKeyboardInput) == "function" then
            pcall(frame.SetPropagateKeyboardInput, frame, true)
        end
        if type(frame.EnableKeyboard) == "function" then
            pcall(frame.EnableKeyboard, frame, false)
        end
        frame._safeEscActive = false
    end
end

-- Always restore SetPropagateKeyboardInput(true) at rest after consuming a single key
-- so entering combat while the frame remains open can NEVER swallow player WASD/spell hotkeys!
local function RestorePropagateAtRest(frame)
    if not frame or not frame._safeEscNeedsRestore then return end
    if IsInCombatLockdownSafe() then return end
    frame._safeEscNeedsRestore = false
    if type(frame.SetPropagateKeyboardInput) == "function" then
        pcall(frame.SetPropagateKeyboardInput, frame, true)
    end
end

local function ConsumeKeyAndRestoreAtRest(frame)
    if not frame or IsInCombatLockdownSafe() then return end
    if type(frame.SetPropagateKeyboardInput) == "function" then
        pcall(frame.SetPropagateKeyboardInput, frame, false)
    end
    frame._safeEscNeedsRestore = true
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0, function()
            RestorePropagateAtRest(frame)
        end)
    end
end

local function EnsureSafeEscEvents()
    if safeEscEventsHooked or not AC.RegisterEvent then return end
    safeEscEventsHooked = true
    AC.RegisterEvent("PLAYER_REGEN_DISABLED", function()
        for i = 1, #safeEscFrames do
            local f = safeEscFrames[i]
            if f then
                SyncFrameKeyboardCapture(f, false)
                f._safeEscActive = false
            end
        end
    end)
    AC.RegisterEvent("PLAYER_REGEN_ENABLED", function()
        if IsInCombatLockdownSafe() then return end
        for i = 1, #safeEscFrames do
            local f = safeEscFrames[i]
            if f then
                if f.IsShown and f:IsShown() then
                    SyncFrameKeyboardCapture(f, true)
                else
                    SyncFrameKeyboardCapture(f, false)
                end
            end
        end
    end)
end

function AC.EnableSafeEscapeClose(frame, onEscape, opts)
    if not frame then return frame end
    opts = opts or {}
    EnsureSafeEscEvents()

    local escapeFn = type(onEscape) == "function" and onEscape or function(self) self:Hide() end
    local customKeyFn = type(opts.onKeyDown) == "function" and opts.onKeyDown or nil

    if not frame._safeEscRegistered then
        frame._safeEscRegistered = true
        safeEscFrames[#safeEscFrames + 1] = frame
        SafeHookScript(frame, "OnShow", function(self)
            SyncFrameKeyboardCapture(self, true)
        end)
        SafeHookScript(frame, "OnHide", function(self)
            SyncFrameKeyboardCapture(self, false)
        end)
        SafeHookScript(frame, "OnKeyUp", function(self)
            RestorePropagateAtRest(self)
        end)
    end

    frame._safeEscHandler = escapeFn
    frame._safeEscKeyHandler = customKeyFn

    if type(frame.SetScript) == "function" then
        frame:SetScript("OnKeyDown", function(self, key)
            -- Strict combat guard: NEVER call protected SetPropagateKeyboardInput in combat!
            if IsInCombatLockdownSafe() then
                return
            end
            if key == "ESCAPE" then
                ConsumeKeyAndRestoreAtRest(self)
                if self._safeEscHandler then
                    self._safeEscHandler(self)
                end
                return
            end
            if self._safeEscKeyHandler and self._safeEscKeyHandler(self, key) == true then
                ConsumeKeyAndRestoreAtRest(self)
                return
            end
            self._safeEscNeedsRestore = false
            if type(self.SetPropagateKeyboardInput) == "function" then
                pcall(self.SetPropagateKeyboardInput, self, true)
            end
        end)
    end

    if frame.IsShown and frame:IsShown() then
        SyncFrameKeyboardCapture(frame, true)
    end
    return frame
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
        AC.EnableSafeEscapeClose(d, function() d:Hide() end)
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
        AC.EnableSafeEscapeClose(d, function() d:Hide() end)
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

        AC.EnableSafeEscapeClose(d, function() d:Hide() end)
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
        AC.EnableSafeEscapeClose(d, function() d:Hide() end)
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
        AC.EnableSafeEscapeClose(d, function() d:Hide() end)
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

        AC.EnableSafeEscapeClose(d, function() d:Hide() end)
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
        AC.EnableSafeEscapeClose(ov, function()
            AC.SetSetting("onboardingDone", true)
            ov:Hide()
        end)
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


function Dialogs.CloseTopmost()
    local order = {
        AC.noteDialog,
        AC.addRivalDialog,
        AC.allyNoteDialog,
        AC.goalDialog,
        AC.feedbackDialog,
        AC.exportDialog,
        onboardingOverlay,
    }
    for i = 1, #order do
        local f = order[i]
        if f and f.IsShown and f:IsShown() then
            if f == onboardingOverlay then
                AC.SetSetting("onboardingDone", true)
            end
            f:Hide()
            return true
        end
    end
    return false
end

Dialogs.ShowNote = ShowNoteDialog
Dialogs.ShowExport = ShowExportDialog
Dialogs.ShowFeedback = AC.ShowFeedbackDialog
Dialogs.ShowAddRival = ShowAddRivalDialog
Dialogs.ShowAllyNote = ShowAllyNoteDialog
Dialogs.ShowGoal = ShowGoalDialog
Dialogs.ShowOnboarding = ShowOnboarding
