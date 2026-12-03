-- ForeverTale: Main Window Shell, 2-Level Accordion Sidebar Navigation & View Router (1080 x 680)
-- Clean shell only (~560 lines): delegates modals to UI/Dialogs/Dialogs.lua and views to UI/Views/*.lua.

local _, AC = ...
local L = AC.L

local VV = AC.VisualViews
local ClearPool = VV.ClearPool

local PANEL_W, PANEL_H = 1080, 680
local SIDEBAR_W = 200
local CONTENT_X = SIDEBAR_W + 12
local CONTENT_W = PANEL_W - CONTENT_X - 14 -- 854
local CONTENT_H = PANEL_H - 80             -- 600

local activeTab = "overview"
local activeSubTabs = {
    journey = "atlas",
    armory  = "mirror",
    profile = "stamps",
    gold    = "vault",
    catalog = "tablet",
}
local selectedCharKey = nil
local views = {}
local navButtons = {}
local subNavButtons = {}
local navTreeDefs = nil
local charDropdown = nil

local function GetC()
    return AC.Charts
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
            selectedCharKey = ch.guid; AC.SetSelectedCharKey(ch.guid)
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
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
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

    -- Primary + Accordion Secondary Navigation (moves sub-tabs into sidebar, freeing full 854x600 right canvas!)
    navTreeDefs = {
        { key = "overview", labelKey = "行者小传",   icon = AC.LOGO_TEXTURE },
        { key = "journey",  labelKey = "山河行纪",   icon = "Interface\\Icons\\INV_Misc_Map_01", children = {
            { key = "atlas",   labelKey = "双大陆实景地图" },
            { key = "classic", labelKey = "等级切片与列表" },
        } },
        { key = "armory",   labelKey = "兵器与藏品", icon = "Interface\\Icons\\INV_Chest_Plate06", children = {
            { key = "mirror",   labelKey = "时光试衣镜" },
            { key = "studio",   labelKey = "幻化试衣间" },
            { key = "lineage",  labelKey = "武器进化谱系" },
            { key = "museum",   labelKey = "3D 坐骑展馆" },
            { key = "wardrobe", labelKey = "百兵衣柜与套装" },
        } },
        { key = "profile",  labelKey = "艾泽浮生录", icon = "Interface\\Icons\\INV_Misc_Note_01", children = {
            { key = "stamps",  labelKey = "45 枚五阶印章簿" },
            { key = "classic", labelKey = "官方统计与声望" },
        } },
        { key = "gold",     labelKey = "地精宝库",   icon = "Interface\\Icons\\INV_Misc_Coin_02", children = {
            { key = "vault",   labelKey = "盈亏天平与宝箱" },
            { key = "classic", labelKey = "收支流水与目标" },
        } },
        { key = "catalog",  labelKey = "薪火传承",   icon = "Interface\\Icons\\Achievement_General", children = {
            { key = "tablet",  labelKey = "6 大支柱星盘" },
            { key = "classic", labelKey = "传承目录与搜索" },
        } },
        { key = "family",   labelKey = "群英族谱",   icon = "Interface\\Icons\\INV_Banner_03" },
    }
    for _, nd in ipairs(navTreeDefs) do
        local nb = CreateFrame("Button", nil, sidebar, BackdropTemplateMixin and "BackdropTemplate" or nil)
        nb:SetSize(SIDEBAR_W - 20, 30)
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

        if nd.children and #nd.children > 0 then
            nb.chev = nb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nb.chev:SetPoint("RIGHT", -8, 0)
            nb.chev:SetText(">")
            nb.chev:SetTextColor(0.56, 0.50, 0.42)
        end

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
            AC.OpenTab(nd.key, activeSubTabs[nd.key])
        end)
        navButtons[nd.key] = nb

        if nd.children then
            subNavButtons[nd.key] = {}
            for _, ch in ipairs(nd.children) do
                local sb = CreateFrame("Button", nil, sidebar, BackdropTemplateMixin and "BackdropTemplate" or nil)
                sb:SetSize(SIDEBAR_W - 32, 24)
                C.ApplyBox(sb, { 0.07, 0.062, 0.052, 0.0 }, { 0.34, 0.27, 0.16, 0.0 }, 1)

                sb.dot = sb:CreateTexture(nil, "OVERLAY")
                sb.dot:SetPoint("LEFT", 7, 0)
                sb.dot:SetSize(4, 4)
                sb.dot:SetColorTexture(0.56, 0.50, 0.42, 0.80)

                sb.labelKey = ch.labelKey
                sb.subKey = ch.key
                sb.label = sb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                sb.label:SetPoint("LEFT", 18, 0)
                sb.label:SetWidth(SIDEBAR_W - 56)
                sb.label:SetJustifyH("LEFT")
                sb.label:SetWordWrap(false)
                sb.label:SetText(L[ch.labelKey])
                sb.label:SetTextColor(0.68, 0.64, 0.56)

                local pKey, cKey = nd.key, ch.key
                sb:SetScript("OnEnter", function(s)
                    if not (activeTab == pKey and activeSubTabs[pKey] == cKey) then
                        s:SetBackdropColor(0.14, 0.115, 0.085, 0.78)
                        s.label:SetTextColor(0.95, 0.86, 0.66)
                    end
                end)
                sb:SetScript("OnLeave", function(s)
                    if not (activeTab == pKey and activeSubTabs[pKey] == cKey) then
                        s:SetBackdropColor(0.07, 0.062, 0.052, 0.0)
                        s.label:SetTextColor(0.68, 0.64, 0.56)
                    end
                end)
                sb:SetScript("OnClick", function()
                    AC.OpenTab(pKey, cKey)
                end)
                sb:Hide()
                table.insert(subNavButtons[nd.key], sb)
            end
        end
    end

    -- Bottom Sidebar: Travel Postcard + Quick Note + Settings
    local posterBtn = C.CreatePillButton(sidebar, L["★ 旅行手账"], SIDEBAR_W - 22, 34, function()
        if AC.ShowPoster then
            AC.ShowPoster(selectedCharKey)
        end
    end, true)
    posterBtn:SetPoint("BOTTOMLEFT", 11, 52)
    f.posterBtn = posterBtn

    local noteBtn = C.CreatePillButton(sidebar, L["记随笔"], 85, 26, function()
        AC.Dialogs.ShowNote()
    end)
    noteBtn:SetPoint("BOTTOMLEFT", 11, 18)
    f.noteBtn = noteBtn

    local cfgBtn = C.CreatePillButton(sidebar, L["设置"], 85, 26, function()
        if AC.OpenSettings then AC.OpenSettings() end
    end)
    cfgBtn:SetPoint("LEFT", noteBtn, "RIGHT", 8, 0)
    f.cfgBtn = cfgBtn

    -- Top Headline Strip (Travel Summary + Feedback + ? Guide + × Close)
    local topStrip = C.CreateCard(f, CONTENT_W - 122, 44, C.COLORS.borderGold)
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

    local feedbackBtn = C.CreatePillButton(f, L["反馈"], 50, 26, function()
        if AC.ShowFeedbackDialog then AC.ShowFeedbackDialog() end
    end)
    feedbackBtn:SetPoint("TOPRIGHT", -76, -21)
    feedbackBtn:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(0.95, 0.78, 0.36, 1)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(L["反馈建议与社区链接"], 0.98, 0.84, 0.46)
            GameTooltip:AddLine(L["点击复制 CurseForge / GitHub 链接，欢迎提新功能与印章点子！"], 0.84, 0.80, 0.72, true)
            GameTooltip:Show()
        end
    end)
    feedbackBtn:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.42, 0.34, 0.22, 0.75)
        if GameTooltip then GameTooltip:Hide() end
    end)

    local helpBtn = C.CreatePillButton(f, "?", 26, 26, function()
        AC.Dialogs.ShowOnboarding(1)
    end)
    helpBtn:SetPoint("TOPRIGHT", -44, -21)

    local closeBtn = C.CreatePillButton(f, "×", 26, 26, function()
        f:Hide()
    end)
    closeBtn:SetPoint("TOPRIGHT", -12, -21)

    -- Content Host (below top strip)
    local contentHost = CreateFrame("Frame", nil, f)
    contentHost:SetPoint("TOPLEFT", CONTENT_X, -66)
    contentHost:SetSize(CONTENT_W, CONTENT_H)

    local vvCtx = {
        getCharKey = function() return selectedCharKey or AC.charKey end,
        setCharKey = function(k) selectedCharKey = k; AC.SetSelectedCharKey(k) end,
    }
    local VV = AC.VisualViews
    views.overview = VV.BuildHeroCodexView(contentHost, vvCtx)
    views.journey  = (VV and VV.BuildAtlasJourneyView) and VV.BuildAtlasJourneyView(contentHost, vvCtx, AC.ClassicViews.BuildJourneyView) or AC.ClassicViews.BuildJourneyView(contentHost)
    views.armory   = (VV and VV.BuildArmoryAndMirrorView) and VV.BuildArmoryAndMirrorView(contentHost, vvCtx, AC.ClassicViews.BuildArmoryView) or AC.ClassicViews.BuildArmoryView(contentHost)
    views.profile  = (VV and VV.BuildLifeStampsView) and VV.BuildLifeStampsView(contentHost, vvCtx, AC.ClassicViews.BuildProfileView) or AC.ClassicViews.BuildProfileView(contentHost)
    views.gold     = (VV and VV.BuildTreasuryVaultView) and VV.BuildTreasuryVaultView(contentHost, vvCtx, AC.ClassicViews.BuildGoldView) or AC.ClassicViews.BuildGoldView(contentHost)
    views.catalog  = (VV and VV.BuildHeritageStoneTabletView) and VV.BuildHeritageStoneTabletView(contentHost, vvCtx, AC.ClassicViews.BuildCatalogView) or AC.ClassicViews.BuildCatalogView(contentHost)
    views.family   = VV.BuildCampfireWarbandView(contentHost, vvCtx)

    for _, vw in pairs(views) do
        vw:Hide()
    end

    if AC.Drill and AC.Drill.Attach then
        AC.Drill.Attach(contentHost, {
            getCharKey = function() return selectedCharKey or AC.charKey end,
            setCharKey = function(k) selectedCharKey = k; AC.SetSelectedCharKey(k) end,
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
    -- v2.0: 群英族谱 always visible (displays C-key Paperdoll + Raid CDs + Professions even for 1 char!)
    if navButtons.family then
        navButtons.family:Show()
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

    local navY = -116
    for _, nd in ipairs(navTreeDefs or {}) do
        local key = nd.key
        local nb = navButtons[key]
        if nb then
            nb:ClearAllPoints()
            nb:SetPoint("TOPLEFT", 10, navY)
            if nb.labelKey and nb.label then
                nb.label:SetText(L[nb.labelKey])
            end
            local isAct = (key == activeTab)
            if isAct then
                nb:SetBackdropColor(0.19, 0.14, 0.08, 0.98)
                nb:SetBackdropBorderColor(0.86, 0.66, 0.28, 0.92)
                nb.bar:Show()
                nb.label:SetTextColor(0.99, 0.91, 0.68)
                if nb.chev then
                    nb.chev:SetText("v")
                    nb.chev:SetTextColor(0.96, 0.80, 0.42)
                end
            else
                nb:SetBackdropColor(0.08, 0.07, 0.06, 0.0)
                nb:SetBackdropBorderColor(0.30, 0.24, 0.16, 0.0)
                nb.bar:Hide()
                nb.label:SetTextColor(0.78, 0.72, 0.62)
                if nb.chev then
                    nb.chev:SetText(">")
                    nb.chev:SetTextColor(0.56, 0.50, 0.42)
                end
            end
            navY = navY - 33

            local subs = subNavButtons[key]
            if subs then
                for _, sb in ipairs(subs) do
                    if isAct then
                        sb:ClearAllPoints()
                        sb:SetPoint("TOPLEFT", 22, navY)
                        if sb.labelKey and sb.label then
                            sb.label:SetText(L[sb.labelKey])
                        end
                        local isSubAct = (activeSubTabs[key] == sb.subKey)
                        if isSubAct then
                            sb:SetBackdropColor(0.16, 0.13, 0.08, 0.94)
                            sb:SetBackdropBorderColor(0.76, 0.58, 0.26, 0.84)
                            sb.dot:SetColorTexture(0.98, 0.82, 0.40, 1.0)
                            sb.label:SetTextColor(0.99, 0.90, 0.64)
                        else
                            sb:SetBackdropColor(0.07, 0.062, 0.052, 0.0)
                            sb:SetBackdropBorderColor(0.34, 0.27, 0.16, 0.0)
                            sb.dot:SetColorTexture(0.50, 0.44, 0.36, 0.75)
                            sb.label:SetTextColor(0.68, 0.64, 0.56)
                        end
                        sb:Show()
                        navY = navY - 26
                    else
                        sb:Hide()
                    end
                end
                if isAct then
                    navY = navY - 4
                end
            end
        end
    end
end

function AC.RefreshUI()
    if not AC.uiFrame or not AC.uiFrame:IsShown() then
        return
    end
    if not selectedCharKey then
        selectedCharKey = AC.charKey; AC.SetSelectedCharKey(AC.charKey)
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

function AC.OpenTab(tabKey, subKey)
    if AC.Drill and AC.Drill.Clear then
        AC.Drill.Clear()
    end
    if tabKey == "footprint" or tabKey == "zones" or tabKey == "chronicle" then
        tabKey = "journey"
    elseif tabKey == "heritage" or tabKey == "legacy" or tabKey == "heritage_home" then
        tabKey = "catalog"
    elseif tabKey == "gear" or tabKey == "weapons" or tabKey == "lineage" or tabKey == "studio" or tabKey == "dress" or tabKey == "transmog" then
        if tabKey == "studio" or tabKey == "dress" or tabKey == "transmog" then
            subKey = subKey or "studio"
        elseif tabKey == "lineage" or tabKey == "weapons" then
            subKey = subKey or "lineage"
        end
        tabKey = "armory"
    elseif tabKey == "bosses" or tabKey == "boss" then
        if AC.ClassicViews then AC.ClassicViews.SetProfileSubTab("bosses") end
        tabKey = "profile"
    elseif tabKey == "rivals" or tabKey == "rival" or tabKey == "nemesis" or tabKey == "pvp" then
        if AC.ClassicViews then AC.ClassicViews.SetProfileSubTab("rivals") end
        tabKey = "profile"
    elseif tabKey == "companions" or tabKey == "allies" or tabKey == "ally" or tabKey == "party" or tabKey == "teammates" or tabKey == "friends" then
        if AC.ClassicViews then AC.ClassicViews.SetProfileSubTab("companions") end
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
    if subKey and activeSubTabs[tabKey] ~= nil then
        activeSubTabs[tabKey] = subKey
    end
    local f = CreateMainPanel()
    if not selectedCharKey then
        selectedCharKey = AC.charKey; AC.SetSelectedCharKey(AC.charKey)
    end
    local vw = views[tabKey]
    if vw and vw.SetSubMode and activeSubTabs[tabKey] then
        vw:SetSubMode(activeSubTabs[tabKey], true)
    end
    f:Show()
    AC.RefreshUI()
    if not AC.GetSetting("onboardingDone") then
        AC.Dialogs.ShowOnboarding(1)
    end
end

function AC.SetSubTabState(tabKey, subKey)
    if tabKey and subKey and activeSubTabs[tabKey] ~= nil then
        activeSubTabs[tabKey] = subKey
        UpdateShellVisuals()
    end
end

function AC.OpenLevelSnapshotView(targetLevel)
    AC.OpenTab("armory", "mirror")
    if views.armory and views.armory.OpenAtLevel then
        views.armory:OpenAtLevel(targetLevel)
    end
end

function AC.OpenDeathHeatmap(zoneKey)
    AC.OpenTab("journey", "atlas")
    if views.journey and views.journey.SetAtlasLens then
        views.journey:SetAtlasLens("death", zoneKey)
    end
end

function AC.ToggleUI()
    local f = CreateMainPanel()
    if f:IsShown() then
        f:Hide()
    else
        if not selectedCharKey then
            selectedCharKey = AC.charKey; AC.SetSelectedCharKey(AC.charKey)
        end
        f:Show()
        AC.RefreshUI()
        if not AC.GetSetting("onboardingDone") then
            AC.Dialogs.ShowOnboarding(1)
        end
    end
end
