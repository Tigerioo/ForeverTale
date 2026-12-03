-- ForeverTale: Chapter 7 — Campfire Warband & Classic C-Key 16-Slot Alt Paperdoll (854x600)
-- Top clickable Warband roster strip + Live 3D PlayerModel (online) / Wax Seal Crest (offline) +
-- 16-Slot C-Key Paperdoll with native GameTooltip, Ctrl-click Dressing Room & Shift-click chat linking.

local _, AT = ...
local L = AT.L
local UI = AT.UI
local VV = AT.VisualViews

UI.RegisterChapter("warband", function(parent)
    local Charts = AT.Charts
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)
    p.inspectedKey = nil
    p.rosterOffset = 1

    p.topStrip = UI.CreateTopStrip(p)

    -- Top Campfire Roster Strip (854 x 86)
    local rosterBar = Charts.CreateCard(p, 854, 86, Charts.COLORS.borderGold)
    rosterBar:SetPoint("TOPLEFT", 0, -40)

    p.rPrev = Charts.CreatePillButton(rosterBar, "<", 22, 66, function()
        if p.rosterOffset > 1 then p.rosterOffset = p.rosterOffset - 1; p:Refresh(AT.GetCharacter()) end
    end)
    p.rPrev:SetPoint("LEFT", 6, 0)

    p.rNext = Charts.CreatePillButton(rosterBar, ">", 22, 66, function()
        p.rosterOffset = p.rosterOffset + 1; p:Refresh(AT.GetCharacter())
    end)
    p.rNext:SetPoint("RIGHT", -6, 0)

    p.rosterCards = {}
    for i = 1, 5 do
        local rc = CreateFrame("Button", nil, rosterBar, BackdropTemplateMixin and "BackdropTemplate" or nil)
        rc:SetSize(152, 68)
        rc:SetPoint("LEFT", 34 + (i - 1) * 158, 0)
        Charts.ApplyBox(rc, { 0.08, 0.07, 0.06, 0.94 }, Charts.COLORS.borderSubtle, 1)

        rc.name = rc:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        rc.name:SetPoint("TOPLEFT", 9, -8)
        rc.name:SetWidth(134)
        rc.name:SetJustifyH("LEFT")
        rc.name:SetWordWrap(false)

        rc.sub1 = rc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rc.sub1:SetPoint("TOPLEFT", 9, -27)
        rc.sub1:SetWidth(134)
        rc.sub1:SetJustifyH("LEFT")
        rc.sub1:SetWordWrap(false)
        rc.sub1:SetTextColor(0.66, 0.60, 0.50)

        rc.sub2 = rc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rc.sub2:SetPoint("BOTTOMLEFT", 9, 8)
        rc.sub2:SetWidth(134)
        rc.sub2:SetJustifyH("LEFT")
        rc.sub2:SetWordWrap(false)
        rc.sub2:SetTextColor(0.48, 0.90, 0.86)

        rc:SetScript("OnClick", function(s)
            if s._charKey then
                p.inspectedKey = s._charKey
                p:Refresh(AT.GetCharacter())
            end
        end)
        p.rosterCards[i] = rc
    end

    -- Left: Classic C-Key 16-Slot Equipment Paperdoll + Live 3D / Offline Crest (526 x 466)
    local paperdoll = Charts.CreateCard(p, 526, 466, Charts.COLORS.borderSubtle)
    paperdoll:SetPoint("TOPLEFT", 0, -134)
    Charts.AddGoldCorners(paperdoll, 10, 2)

    local halo = paperdoll:CreateTexture(nil, "BACKGROUND")
    halo:SetSize(280, 280)
    halo:SetPoint("CENTER", 0, 12)
    halo:SetTexture(AT.HALO_TEXTURE)
    halo:SetVertexColor(0.95, 0.78, 0.36, 0.24)
    p.halo = halo

    p.pdTitle = paperdoll:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    p.pdTitle:SetPoint("TOP", 0, -12)

    p.pdSub = paperdoll:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.pdSub:SetPoint("TOP", p.pdTitle, "BOTTOM", 0, -3)
    p.pdSub:SetTextColor(0.68, 0.62, 0.52)

    p.pdModel = VV.CreateRotatableModel(paperdoll, 376, 372, "PlayerModel")
    p.pdModel:SetPoint("CENTER", 0, -6)

    p.pdOffline = CreateFrame("Frame", nil, paperdoll)
    p.pdOffline:SetSize(376, 372)
    p.pdOffline:SetPoint("CENTER", 0, -6)
    p.pdOffline:Hide()

    local offRing = p.pdOffline:CreateTexture(nil, "ARTWORK")
    offRing:SetSize(148, 148)
    offRing:SetPoint("CENTER", 0, 24)
    offRing:SetTexture(AT.WAX_TEXTURE)
    p.pdOffline.ring = offRing

    p.pdOffline.clsTxt = p.pdOffline:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    p.pdOffline.clsTxt:SetPoint("CENTER", offRing, "CENTER", 0, 0)

    p.pdOffline.ilvlTxt = p.pdOffline:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    p.pdOffline.ilvlTxt:SetPoint("TOP", offRing, "BOTTOM", 0, -14)
    p.pdOffline.ilvlTxt:SetTextColor(0.98, 0.84, 0.46)

    p.pdOffline.hint = p.pdOffline:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.pdOffline.hint:SetPoint("TOP", p.pdOffline.ilvlTxt, "BOTTOM", 0, -8)
    p.pdOffline.hint:SetText("离线战团角色 · 悬停两侧 16 槽直查全身原装属性")
    p.pdOffline.hint:SetTextColor(0.58, 0.54, 0.46)

    -- 16 C-Key Paperdoll Slots (8 Left + 8 Right)
    p.slotBtns = {}
    local gearSpecs = AT.Warband.GEAR_SLOTS
    for i = 1, 8 do
        local sp = gearSpecs[i]
        local b = VV.CreatePaperdollSlot(paperdoll, 44)
        b:SetPoint("TOPLEFT", 12, -26 - (i - 1) * 53)
        b:SetScript("OnClick", function(s)
            local d = s._data
            if not d or not d.equipped then return end
            if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                UI.LinkItem(d.link, d.itemID)
            elseif type(IsControlKeyDown) == "function" and IsControlKeyDown() then
                UI.PreviewAppearance(0, d.link, d.itemID)
            end
        end)
        p.slotBtns[sp.id] = b
    end
    for i = 9, 16 do
        local sp = gearSpecs[i]
        local b = VV.CreatePaperdollSlot(paperdoll, 44)
        b:SetPoint("TOPRIGHT", -12, -26 - (i - 9) * 53)
        b:SetScript("OnClick", function(s)
            local d = s._data
            if not d or not d.equipped then return end
            if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                UI.LinkItem(d.link, d.itemID)
            elseif type(IsControlKeyDown) == "function" and IsControlKeyDown() then
                UI.PreviewAppearance(0, d.link, d.itemID)
            end
        end)
        p.slotBtns[sp.id] = b
    end

    local pdHint = paperdoll:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pdHint:SetPoint("BOTTOM", 0, 8)
    pdHint:SetText("悬停装备查看原装 Tooltip · Ctrl+左键试衣间 · Shift+左键发链接")
    pdHint:SetTextColor(0.56, 0.50, 0.42)

    -- Right Column: Character Weekly Dossier, Professions, Grudge CDs & Superlatives (318 x 466)
    local rightCard = Charts.CreateCard(p, 318, 466, Charts.COLORS.borderGold)
    rightCard:SetPoint("TOPLEFT", 536, -134)
    UI.AddCardHeader(rightCard, "角色档案与周常巡检")

    p.btnSwitchView = Charts.CreatePillButton(rightCard, "★ 切换为全局视角", 142, 26, function()
        if p.inspectedKey then
            AT.state.selectedCharKey = p.inspectedKey
            AT.Print("已将手账全局视角切换为：" .. p.inspectedKey)
            UI.Refresh()
        end
    end, true)
    p.btnSwitchView:SetPoint("TOPLEFT", 12, -34)

    p.btnFullInspect = Charts.CreatePillButton(rightCard, "列表详情 >", 142, 26, function()
        if p.inspectedKey then UI.OpenDrilldown("warband_inspect", { charKey = p.inspectedKey }) end
    end)
    p.btnFullInspect:SetPoint("TOPRIGHT", -12, -34)

    p.statLines = {}
    for i = 1, 4 do
        local ln = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ln:SetPoint("TOPLEFT", 14, -72 - (i - 1) * 20)
        ln:SetWidth(290)
        ln:SetJustifyH("LEFT")
        ln:SetTextColor(0.88, 0.84, 0.74)
        p.statLines[i] = ln
    end

    -- Dual Professions with icons
    local profHdr = rightCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    profHdr:SetPoint("TOPLEFT", 14, -160)
    profHdr:SetText("主专业技能")
    profHdr:SetTextColor(0.94, 0.80, 0.48)

    p.profRows = {}
    for i = 1, 2 do
        local row = Charts.CreateCard(rightCard, 294, 38, Charts.COLORS.borderSubtle)
        row:SetPoint("TOPLEFT", 12, -184 - (i - 1) * 44)
        row.ico = Charts.CreateIconSlot(row, 28)
        row.ico:SetPoint("LEFT", 6, 0)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.name:SetPoint("LEFT", 42, 0)
        row.lv = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.lv:SetPoint("RIGHT", -10, 0)
        row.lv:SetTextColor(0.48, 0.90, 0.86)
        p.profRows[i] = row
    end

    -- Weekly Grudge CDs
    local cdHdr = rightCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    cdHdr:SetPoint("TOPLEFT", 14, -278)
    cdHdr:SetText("本周怨念追踪副本 CD")
    cdHdr:SetTextColor(0.94, 0.80, 0.48)

    p.cdLines = {}
    for i = 1, 4 do
        local ln = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ln:SetPoint("TOPLEFT", 14, -302 - (i - 1) * 19)
        ln:SetWidth(290)
        ln:SetJustifyH("LEFT")
        ln:SetWordWrap(false)
        p.cdLines[i] = ln
    end

    -- Bottom Warband Family Superlatives Box
    local supBox = Charts.CreateCard(rightCard, 294, 72, Charts.COLORS.borderSubtle)
    supBox:SetPoint("BOTTOMLEFT", 12, 12)
    p.supTxt = supBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.supTxt:SetPoint("TOPLEFT", 10, -8)
    p.supTxt:SetWidth(274)
    p.supTxt:SetJustifyH("LEFT")
    p.supTxt:SetWordWrap(true)
    p.supTxt:SetTextColor(0.76, 0.72, 0.62)

    local last3DKey = nil

    function p:Refresh(c)
        c = c or AT.GetCharacter()
        local wb = AT.Warband and AT.Warband.GetSuperlatives and AT.Warband.GetSuperlatives() or { roster = {}, charCount = 1, totalGold = 0, totalPlayed = 0 }
        local roster = wb.roster or {}

        p.topStrip:SetTexts(
            string.format("◆ 战团族谱 · 已建档 %d 角色", wb.charCount or 1),
            string.format("战团总时长 %s · 合库 %s", AT.FormatDuration(wb.totalPlayed or 0), AT.FormatGoldCompact(wb.totalGold or 0)),
            string.format("本周全团低保 %d / %d 格", wb.totalVaultUnlocked or 0, wb.totalVaultMax or 0)
        )

        if not p.inspectedKey then
            p.inspectedKey = (c and c.charKey) or AT.charKey
        end
        local maxOffset = math.max(1, #roster - 4)
        p.rosterOffset = math.max(1, math.min(maxOffset, p.rosterOffset))

        for i = 1, 5 do
            local rc = p.rosterCards[i]
            local ch = roster[p.rosterOffset + i - 1]
            if ch then
                rc:Show()
                rc._charKey = ch.charKey
                local cc = AT.GetClassColor(ch.classFile)
                local isSel = (ch.charKey == p.inspectedKey)
                rc:SetBackdropColor(isSel and 0.16 or 0.08, isSel and 0.12 or 0.07, isSel and 0.07 or 0.06, 0.95)
                rc:SetBackdropBorderColor(isSel and 0.98 or 0.34, isSel and 0.80 or 0.28, isSel and 0.36 or 0.20, 0.94)
                rc.name:SetText((ch.isCurrent and "★ " or "") .. (ch.name or ""))
                rc.name:SetTextColor(cc[1], cc[2], cc[3])
                rc.sub1:SetText(string.format("Lv.%d %s · 装等 %d", ch.level or 1, ch.className or "", ch.ilvl or 0))
                rc.sub2:SetText(string.format("M+ %s · 低保 %d/9", AT.FormatNumber(ch.mplusScore or 0), ch.vaultTotal or 0))
            else
                rc:Hide()
            end
        end

        local insp = AT.Warband.GetCharacterInspection(p.inspectedKey)
        if not insp or not insp.char then return end
        local tc = insp.char
        local cc = AT.GetClassColor(tc.meta.classFile)

        p.halo:SetVertexColor(cc[1], cc[2], cc[3], 0.26)
        p.pdTitle:SetText(tc.meta.name or "")
        p.pdTitle:SetTextColor(cc[1], cc[2], cc[3])
        p.pdSub:SetText(string.format("Lv.%d %s · %s · 装等 %d",
            tc.meta.level or 1, tc.meta.className or "", tc.meta.realm or "", tc.meta.ilvl or 0))

        local isOnline = (tc.charKey == AT.charKey)
        if isOnline then
            p.pdOffline:Hide()
            p.pdModel:Show()
            if last3DKey ~= tc.charKey then
                last3DKey = tc.charKey
                if type(p.pdModel.SetUnit) == "function" then pcall(p.pdModel.SetUnit, p.pdModel, "player") end
                p.pdModel:ResetCamera(0.22, 1.0)
            end
        else
            p.pdModel:Hide()
            p.pdOffline:Show()
            p.pdOffline.ring:SetVertexColor(cc[1], cc[2], cc[3], 0.92)
            p.pdOffline.clsTxt:SetText(tc.meta.className or "战团")
            p.pdOffline.clsTxt:SetTextColor(cc[1], cc[2], cc[3])
            p.pdOffline.ilvlTxt:SetText(string.format("装等 %d · 评分 %s", tc.meta.ilvl or 0, AT.FormatNumber((tc.season and tc.season.score) or 0)))
        end

        -- Populate 16 C-Key Paperdoll Slots
        for _, sl in ipairs(insp.slots or {}) do
            local b = p.slotBtns[sl.slotID]
            if b then
                b:SetSlotData({
                    equipped = sl.equipped,
                    icon = sl.icon,
                    emptyIcon = sl.icon,
                    quality = sl.quality,
                    ilvl = sl.ilvl,
                    link = sl.link,
                    itemID = sl.itemID,
                    label = sl.label,
                    extraHint = "Ctrl+左键：试衣间预览  |  Shift+左键：发聊天链接",
                })
            end
        end

        -- Right Dossier Details
        local rCnt, mCnt, wCnt = 0, 0, 0
        if AT.Vault and AT.Vault.GetTrackCounts then rCnt, mCnt, wCnt = AT.Vault.GetTrackCounts(tc) end
        local played = AT.Life and AT.Life.GetLivePlayedSeconds and AT.Life.GetLivePlayedSeconds(tc) or (tc.meta.playedTotal or 0)
        p.statLines[1]:SetText(string.format("◆ 大秘境评分：%s（最高 +%d）", AT.FormatNumber((tc.season and tc.season.score) or 0), (tc.season and tc.season.highestKey) or 0))
        p.statLines[2]:SetText(string.format("◆ 本周低保：%d / 9 格（团%d · 秘%d · 堡%d）", rCnt + mCnt + wCnt, rCnt, mCnt, wCnt))
        p.statLines[3]:SetText(string.format("◆ 随身金币：%s  ·  装等 %d", AT.FormatGoldCompact((tc.gold and tc.gold.current) or 0), tc.meta.ilvl or 0))
        p.statLines[4]:SetText(string.format("◆ 累计冒险时长：%s", AT.FormatDuration(played)))

        local profs = insp.professions or {}
        for i = 1, 2 do
            local row = p.profRows[i]
            local pr = profs[i]
            if pr then
                row:Show()
                row.ico:SetIcon(pr.icon, 3)
                row.name:SetText(pr.name)
                row.lv:SetText(string.format("%d / %d", pr.level or 0, pr.maxLevel or 100))
            else
                row:Show()
                row.ico:SetIcon(134400, 1, nil, true)
                row.name:SetText("未学习专业")
                row.lv:SetText("--")
            end
        end

        local cds = insp.grudgeCDs or {}
        for i = 1, 4 do
            local ln = p.cdLines[i]
            local cd = cds[i]
            if cd then
                ln:Show()
                ln:SetText(string.format("%s %s（%s）", cd.locked and UI.CHECK_ICON or "○", AT.TruncateUTF8(cd.name, 10), cd.instance))
                ln:SetTextColor(cd.locked and 0.45 or 0.92, cd.locked and 0.90 or 0.84, cd.locked and 0.61 or 0.64)
            elseif i == 1 then
                ln:Show()
                ln:SetText("当前无活跃怨念追踪副本")
                ln:SetTextColor(0.56, 0.50, 0.42)
            else
                ln:Hide()
            end
        end

        local topP = wb.topPusher and wb.topPusher.name or "--"
        local topV = wb.topVault and wb.topVault.name or "--"
        local topF = wb.topFarmer and wb.topFarmer.name or "--"
        p.supTxt:SetText(string.format("★ 家族之最\n冲层车头：%s  ·  低保全勤：%s\n怨念劳模：%s  ·  剩余怨念 CD：%d 次",
            topP, topV, topF, wb.totalGrudgeRemain or 0))
    end

    return p
end)
