-- Minimal frame tree for exercising the actual TOC order, scripts and lazy views.
-- This tests routing and state changes, not Blizzard's font or 3D renderer.
local AC, nodes, Frame = {}, {}, {}
local function noop() end
local mt = { __index = function(_, k)
    if Frame[k] then return Frame[k] end
    if k:match("^Set%u") or k:match("^Enable%u") or k:match("^Register%u")
        or k == "ClearAllPoints" or k == "Enable" or k == "Disable" then return noop end
end }
local function make(kind, name, parent, isRegion)
    local f = setmetatable({ kind = kind, name = name, parent = parent, children = {}, regions = {},
        scripts = {}, shown = true }, mt)
    if parent then table.insert(isRegion and parent.regions or parent.children, f) end
    if name then _G[name] = f end
    nodes[#nodes + 1] = f
    return f
end
function CreateFrame(kind, name, parent)
    local f = make(kind, name, parent)
    if kind == "CheckButton" then f.Text = f:CreateFontString() end
    return f
end
function Frame:CreateFontString() return make("FontString", nil, self, true) end
function Frame:CreateTexture() return make("Texture", nil, self, true) end
function Frame:GetChildren() return unpack(self.children) end
function Frame:GetRegions() return unpack(self.regions) end
function Frame:GetObjectType() return self.kind end
function Frame:GetName() return self.name end
function Frame:GetParent() return self.parent end
function Frame:GetFrameLevel() return 1 end
function Frame:SetSize(w, h) self.width, self.height = w, h end
function Frame:SetWidth(w) self.width = w end
function Frame:SetHeight(h) self.height = h end
function Frame:GetWidth() return self.width or 1080 end
function Frame:GetHeight() return self.height or 680 end
function Frame:SetScale(value) self.scale = value end
function Frame:GetScale() return self.scale or 1 end
function Frame:GetEffectiveScale() return self:GetScale() end
function Frame:SetChecked(value) self.checked = value end
function Frame:GetChecked() return self.checked end
function Frame:GetText() return self.text or "" end
function Frame:GetFont() return "Dummy", 12, "" end
function Frame:GetStringWidth() return #self:GetText() * 5 end
function Frame:GetStringHeight() return 14 end
function Frame:GetVerticalScroll() return 0 end
function Frame:GetVerticalScrollRange() return 0 end
function Frame:SetScript(k, fn) self.scripts[k] = fn end
function Frame:GetScript(k) return self.scripts[k] end
function Frame:HookScript(k, fn)
    local initial = self.scripts[k] or noop
    self.scripts[k] = function(...) initial(...); fn(...) end
end
function Frame:Fire(k, ...) return (self.scripts[k] or noop)(self, ...) end
function Frame:SetText(value)
    self.text = tostring(value or "")
    if self.kind == "EditBox" then self:Fire("OnTextChanged", false) end
end
function Frame:Show() if not self.shown then self.shown = true; self:Fire("OnShow") end end
function Frame:Hide() if self.shown then self.shown = false; self:Fire("OnHide") end end
function Frame:SetShown(value) if value then self:Show() else self:Hide() end end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function Frame:Click()
    assert(self:IsVisible() and self.scripts.OnClick, "button must be visible and bound")
    self:Fire("OnClick", "LeftButton")
end
local function find(predicate)
    for _, f in ipairs(nodes) do if f:IsVisible() and predicate(f) then return f end end
end
local function click(label)
    assert(find(function(f) return f.label and f.label.text == label end), label):Click()
end

UIParent = CreateFrame("Frame")
UIParent:SetSize(1024, 660)
StaticPopupDialogs, SlashCmdList, UISpecialFrames = {}, {}, {}
local popup
StaticPopup_Show = function(key, _, _, data)
    popup = function() StaticPopupDialogs[key].OnAccept(nil, data) end
    return true
end
time, date, GetTime = function() return 1700000000 end, os.date, function() return 124 end
GetBuildInfo = function() return "1.60.1", "1", "", 16001 end
GetLocale = function() return "zhCN" end
UnitGUID, UnitName, UnitLevel = function() return "Player-A" end, function() return "A" end, function() return 40 end
local function loadAddon(name, ns)
    local dir = "addon/" .. name .. "/"
    for line in io.lines(dir .. name .. ".toc") do
        local path = line:match("^([^#]+%.lua)%s*$")
        if path then assert(loadfile(dir .. path:gsub("\\", "/")))(name, ns) end
    end
end
loadAddon("ForeverTale", AC)
C_Timer = { After = noop, NewTicker = noop, NewTimer = noop }
AC.eventFrame:Fire("OnEvent", "PLAYER_LOGIN")
assert(AC.db and AC.metrics.eventErrors == 0 and not AC.IsUILoaded())
AC.SetSetting("onboardingDone", true)
AC.OpenSettings()
click("静海")
click("130%")
assert(AC.Theme.GetKey() == "harbor" and AC.GetSetting("journalScale") == 1.3)
click("我的目标")
assert(AC.NextAction.GetTopAction(AC.charKey).kind == "personal_goal")
click("关闭")
click("隐藏全部")
assert(not AC.NextAction.GetTopAction(AC.charKey) and AC.GetSetting("posterNotes") == "off")
AC.settingsPanel:Hide()
assert(not AC.uiFrame)
local lastMessage
AC.Print = function(s) lastMessage = s end
SlashCmdList.FOREVERTALE("version")
assert(lastMessage:find(AC.DISPLAY_VERSION, 1, true) and not AC.IsUILoaded())
-- A missing or partially installed UI must give feedback and allow a retry.
SlashCmdList.FOREVERTALE("sources")
assert(lastMessage:find("ForeverTale_UI") and not AC.uiFrame)
AC._uiLoaded = true
SlashCmdList.FOREVERTALE("sources")
assert(lastMessage:find("界面加载不完整"))
AC._uiLoaded = nil
LoadAddOn = function(name)
    assert(name == "ForeverTale_UI")
    loadAddon(name, {})
    return true
end
for i = 1, 210 do
    AC.db.milestones[i] = { id = i, occurredAt = 1000 + i, title = "Row " .. i,
        type = i % 2 == 0 and "custom_note" or "level_up" }
end
SlashCmdList.FOREVERTALE("sources")
assert(AC.IsUILoaded() and AC.uiFrame:GetScale() < 1 and AC.Drill.IsActive())
SlashCmdList.FOREVERTALE("version")
assert(lastMessage:find("手账与来源页已加载") and lastMessage:find(AC.DISPLAY_VERSION, 1, true))
local alt = { meta = { name = "B", guid = "Player-B" }, summary = { currentLevel = 12 }, milestones = {
    { type = "custom_note", id = 1, title = "Offline", occurredAt = 2000 },
} }
ForeverTaleDB.characters["Player-B"] = alt
AC.Drill.Helpers.SetCharKey("Player-B")
AC.RefreshUI()
assert(find(function(f) return f.text == "离线快照" end))
click("切回当前角色")
assert(AC.Drill.Helpers.GetCharKey() == AC.charKey)
click("刷新官方统计")
AC.Drill.Pop()
local hero = assert(find(function(f) return f.ribbonNodes end))
local level = 0
for _, node in ipairs(hero.ribbonNodes) do
    local n = tonumber(node.num.text)
    assert(n > level)
    level = n
end
assert(level == 60 and hero.archiveBtn:IsVisible())
hero.tickLeft:Click()
local archive = assert(find(function(f) return f.cBtns and f.cBtns.note end))
assert(#archive.pool == 9 and archive.pool[1].title.text == "Row 210")
for i = 1, 23 do archive.next:Click() end
assert(not archive.next:IsVisible() and archive.pool[3].title.text == "Row 1")
archive.cBtns.note:Click()
assert(archive.pool[2].title.text == "Row 208" and not archive.prev:IsVisible())
archive.pool[1].pinBtn:Click()
assert(AC.db.summary.featuredQuoteId == 210)
archive.pool[1].delBtn:Click()
assert(popup and #AC.db.milestones == 210)
popup()
assert(#AC.db.milestones == 209 and archive.pool[1].title.text == "Row 208")
AC.Drill.Helpers.SetCharKey("Player-B")
AC.RefreshUI()
assert(archive.pool[1].title.text == "Offline" and not archive.pool[1].delBtn:IsVisible())
AC.uiFrame.noteBtn:Click()
assert(not AC.noteDialog and archive.pool[1].title.text == "Offline")
AC.uiFrame.sourceCell:Click()
click("切回当前角色")
SlashCmdList.FOREVERTALE("archive")
assert(archive:IsVisible() and archive.pool[1].title.text == "Row 209")
AC.uiFrame.quietBtn:Click()
assert(AC.GetSetting("quietMode") and AC.uiFrame.quietBtn.isActive)
AC.uiFrame.quietBtn:Click()
assert(not AC.GetSetting("quietMode"))
AC.Theme.SetTheme("contrast")
UIParent:SetSize(1920, 1080)
AC.ApplyJournalScale()
assert(AC.uiFrame:GetScale() == 1.3)
-- A zero-kill character must still be able to find and correct an old death.
local rows = AC.db.deathRecords
for i = 1, 56 do
    rows[i] = AC.MakeDeathRow(35, 1, "Valley", "", nil, nil, i == 56, 1000 + i, "Old")
end
rows[54].rivalSource = "other"
SlashCmdList.FOREVERTALE("pvp")
local world = assert(find(function(f) return f.wkDeathsBtn end))
local top = world.wkPool[1]
assert(world.viewDeathsBtn:IsVisible() and #world.wkPool == 5)
assert(top.death == rows[55] and not world.wkPool[2].action:IsVisible())
world.wkScroll.scrollFrame:Fire("OnVerticalScroll", 55 * 46 - 146)
assert(world.wkPool[4].death == rows[1])
world.wkKillsBtn:Click()
assert(world.wkEmpty:IsVisible() and not top:IsVisible())
world.viewDeathsBtn:Click()
top.action:Click()
local dlg = AC.rivalDeathDialog
assert(dlg.death == rows[55] and dlg.nameBox:GetText() == "" and not dlg.undoBtn:IsVisible())
dlg.saveBtn:Click()
assert(dlg:IsVisible() and dlg.error:GetText() ~= "")
world.wkScroll.scrollFrame:Fire("OnVerticalScroll", 46 * 20)
dlg.nameBox:SetText("Rook")
dlg.nameBox:Fire("OnEnterPressed")
assert(not dlg:IsVisible() and rows[55].k == "Rook" and AC.db.rivals.rook.deaths == 1)
assert(not world.viewDeathsBtn:IsVisible() and top.top.text:find("Rook"))
top.action:Click()
assert(dlg.nameBox:GetText() == "Rook" and dlg.undoBtn:IsVisible())
dlg.nameBox:SetText("Shade")
dlg.saveBtn:Click()
assert(not AC.db.rivals.rook and AC.db.rivals.shade.deaths == 1)
top.action:Click()
dlg.undoBtn:Click()
assert(not AC.db.rivals.shade and rows[55].k == "Old" and world.viewDeathsBtn:IsVisible())
top.action:Click()
assert(AC.Dialogs.CloseTopmost() and not dlg:IsVisible())
top.action:Click()
dlg.nameBox:SetText("Reed")
dlg.saveBtn:Click()
popup = nil
world.rivalsPool[1].delBtn:Click()
assert(popup and AC.db.rivals.reed)
alt.deathRecords = { AC.MakeDeathRow(12, 1, "Hill", "", nil, nil, false, 2000) }
AC.Drill.Helpers.SetCharKey("Player-B")
AC.RefreshUI()
popup()
assert(AC.db.rivals.reed)
assert(top.death == alt.deathRecords[1] and not top.action:IsVisible())
AC.Drill.Helpers.SetCharKey(AC.charKey)
AC.RefreshUI()
world.rivalsPool[1].delBtn:Click()
popup()
assert(not AC.db.rivals.reed and top.death.rivalRemoved and top.top.text:find("已移出恩怨录"))
print("journal: world death log, scrolling, roster, confirm, edit and undo passed")
AC.OpenSettings()
AC.settingsPanel:Show()
click("恢复默认外观")
assert(AC.uiFrame:GetScale() == 1 and AC.Theme.GetKey() == "obsidian")
assert(AC.GetSetting("adviceMode") == "off" and AC.GetSetting("posterNotes") == "off")
print("journal: settings, sources, roster, archive, quiet mode and window fitting passed")

-- Sharing always previews the exact guild text, masking never leaks the quote.
AC.settingsPanel:Hide()
AC.SetSetting("posterNotes", "featured")
AC.ShowPoster(AC.charKey)
local poster = ForeverTalePosterFrame
assert(not poster.hlLine2.text:find("Row "))
assert(AC.SetFeaturedQuote(208))
assert(poster.hlLine2.text:find("Row 208"))
poster.privacyBtn:Click()
assert(not poster.shareBtn:IsVisible() and poster.tiles.gold.value.text == "—")
assert(poster.heroName.text ~= "A" and not poster.hlLine2.text:find("Row "))
poster.privacyBtn:Click()
assert(poster.shareBtn:IsVisible() and poster.heroName.text == "A")
local sent
IsInGuild = function() return true end
SendChatMessage = function(msg, channel) sent = { msg, channel } end
popup = nil
poster.shareBtn:Click()
assert(popup and not sent)
local expected = AC.Alerts.BuildShareSummary(AC.charKey)
popup()
assert(sent[1] == expected and sent[2] == "GUILD" and not expected:find("Row "))
assert(not AC.Alerts.BroadcastToGuild("typo", true, "OTHER"))
poster:Hide()
print("postcard: quote visibility, privacy and guild preview passed")

-- Reconstruct a whole outfit for a level with only one swap and no live image.
function Frame:Undress() self.worn = {} end
function Frame:TryOn(ref) self.worn[#self.worn + 1] = ref end
for _, sid in ipairs({1, 5, 7, 8, 10, 11, 12, 16, 17}) do
    AC.db.gearCatalog[sid] = { slotId = sid, itemId = sid, name = "Old", quality = 2,
        firstLevel = 25, maxLevel = sid == 10 and 33 or 36, itemLevel = 28 }
end
AC.db.gearCatalog[100] = { slotId = 10, itemId = 100, name = "New", quality = 3, firstLevel = 34, maxLevel = 36 }
SlashCmdList.FOREVERTALE("snap 34")
local mirror = assert(find(function(f) return f.mirrorSlots and f.captureNowBtn end))
assert(mirror._mirrorLevel == 34 and mirror.pdHeader:GetText():find("历史推算"))
assert(#mirror._snapLevels == 12 and #mirror.mirrorModel.worn == 7)
assert(mirror.mirrorSlots[10]._item.itemId == 100 and mirror.mirrorSlots[5]._item.itemId == 5)
assert(mirror.mirrorSlots[14]._unknown and mirror.diffPool[1].top.text:find("更换"))
assert(mirror.diffTitle.text:find("Lv.33") and mirror.sliceBoxes[2].text == "未知")
mirror.prevLvBtn:Click()
assert(mirror._mirrorLevel == 33 and mirror.diffEmpty:IsVisible())
mirror.nextLvBtn:Click()
assert(not mirror.diffEmpty:IsVisible() and mirror.diffPool[1]:IsVisible())
mirror.nextPageBtn:Click()
assert(mirror._mirrorLevel == 35 and mirror.prevPageBtn:IsVisible())
mirror:OpenAtLevel(22)
assert(not mirror.mirrorModel:IsVisible() and mirror.pdHeader.text:find("22"))
mirror.captureNowBtn:Click()
assert(lastMessage:find("未保存") and not next(AC.db.levelSnapshots))
AC.Drill.Helpers.SetCharKey("Player-B")
AC.RefreshUI()
assert(not mirror.captureNowBtn:IsVisible() and not mirror.mirrorModel:IsVisible())
AC.Drill.Helpers.SetCharKey(AC.charKey)
AC.RefreshUI()
print("mirror: historical sets, slot gaps, level comparison, 3D requests and paging passed")

-- The vault must never display today's level, gross receipts or the selected
-- archive range as evidence of the lifetime balance.
do
    local db = AC.db
    db.summary.lastMoney, db.summary.highestGoldSeen = 800000, 1200000
    db.serverProfile.statMap = { [334] = "1,200,000" }
    db.summary.rolledUpGold = { count = 1, totalIn = 400000, totalOut = 0,
        byCat = { loot = { inc = 400000, cnt = 1 } } }
    db.goldLedger = {
        AC.MakeGoldRow(time() - 100, 1000000, 1200000, "mail", 34, "Port"),
        AC.MakeGoldRow(time() - 80, -400000, 800000, "trainer", 35, "Port"),
    }
    AC.MarkDirty("gold")
    SlashCmdList.FOREVERTALE("gold")
    local vault = assert(find(function(f) return f.vaultKpis end))
    local current, peak = vault.vaultKpis[1], vault.vaultKpis[2]
    assert(peak.val.text == AC.FormatRichMoney(1200000, false))
    assert(peak.right.text:find("Lv.34", 1, true) and peak.right.text:find("官方"))
    assert(current.val.text == AC.FormatRichMoney(800000, false))
    assert(vault.detailBtn.isActive and vault.scaleNote.text:find("仅统计 2 条"))
    assert(vault.panInLbl.text:find("累计收入") and vault.panInLbl.text:find("100金"))
    assert(vault.hofIn.text:find("100金") and vault.hofOut.text:find("40金"))
    assert(vault.dreamEta.text:find("记录不足") and vault.curveEndDot:IsVisible())
    vault.archiveBtn:Click()
    assert(vault.archiveBtn.isActive and vault.scaleNote.text:find("仅作参考"))
    assert(vault.panInLbl.text:find("140金") and vault.hofIn.text:find("100金"))
    assert(peak.val.text == AC.FormatRichMoney(1200000, false))
    vault.budgetBtns[1000]:Click()
    assert(vault.dreamPct.text:find("8.0%%") and vault.dreamGap.text:find("920"))
    alt.summary.lastMoney = 0
    alt.serverProfile = { statMap = { [334] = "20000" } }
    AC.Drill.Helpers.SetCharKey("Player-B")
    AC.RefreshUI()
    assert(not vault.archiveBtn:IsVisible() and vault.dreamEta.text:find("离线"))
    assert(peak.val.text == AC.FormatRichMoney(20000, false) and peak.right.text == "官方")
    assert(current.val.text == AC.FormatRichMoney(0, false))
    AC.Drill.Helpers.SetCharKey(AC.charKey)
    AC.RefreshUI()
    assert(vault.archiveBtn.isActive and vault.panInLbl.text:find("140金"))
    vault.detailBtn:Click()
    vault.inRows[1].button:Click()
    local ledger = assert(find(function(f) return f.dirBtns and f.txPool end))
    assert(ledger.dirBtns["in"].isActive and #ledger.txPool == 1)
    assert(ledger.sumTxt.text:find("100金") and ledger.listTitle.text:find("保留明细"))
    for i = 1, 398 do
        db.goldLedger[#db.goldLedger + 1] = AC.MakeGoldRow(time() - 1000 - i, i, i, "mail", 25, "Port")
    end
    ledger:Refresh()
    assert(#ledger.entries == 399 and #ledger.txPool < 25)
    ledger.txScroll.scrollFrame:Fire("OnVerticalScroll", (399 - 16) * 30)
    assert(ledger.txPool[16].right.text == AC.FormatSignedMoney(398))
    print("treasury UI: peak, archive switch, budget, alt, filters and long ledger passed")
end

-- A single failing handler must be observable and leave later handlers running.
local nextCalled
AC.RegisterEvent("TEST_FAILURE", function() error("private error text") end)
AC.RegisterEvent("TEST_FAILURE", function() nextCalled = true end)
AC.eventFrame:Fire("OnEvent", "TEST_FAILURE")
assert(nextCalled and AC.metrics.eventErrors == 1 and AC.metrics.lastFailedEvent == "TEST_FAILURE")
AC.db.summary.zoneTimeTotals = { ["m:7"] = { m = 7, z = "Forest", s = 90 } }
AC.db.summary.rolledUpSessions = { count = 2, activeSeconds = 120 }
local report, audit = AC.RunClientAudit()
assert(audit.eventErrors == 1 and not report:find("private error text"))
assert(audit.reconciliation.zoneWildSec == 90 and audit.reconciliation.sessionsActiveSec == 120)
assert(not audit.reconciliation.killsOfficial)
-- On a downgrade, login must not change either the schema or user settings.
ForeverTaleDB = { schemaVersion = AC.SCHEMA_VERSION + 1, settings = {}, characters = {} }
AC.eventFrame:Fire("OnEvent", "PLAYER_LOGIN")
assert(AC.storageError and ForeverTaleDB.schemaVersion == AC.SCHEMA_VERSION + 1 and not next(ForeverTaleDB.characters))
SlashCmdList.FOREVERTALE("announce on")
assert(not next(ForeverTaleDB.settings))
ForeverTaleDB = { schemaVersion = 8, characters = { ["Player-A"] = "bad" } }
assert(not AC.InitDB() and AC.storageError and not ForeverTaleDB.addonVersion)
print("integrity: handler diagnostics, rollup totals and save protection passed")
