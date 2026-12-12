-- ForeverTale: Main Window Shell, 2-Level Accordion Sidebar Navigation & View Router (1080 x 680)
-- Clean shell only (~560 lines): delegates modals to UI/Dialogs/Dialogs.lua and views to UI/Views/*.lua.

local AC = _G.ForeverTale
if not AC then return end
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
    journey      = "atlas",
    dungeons     = "bosses",
    pvp          = "world",
    armory       = "studio",
    collections  = "museum",
    hunterpets   = "stables",
    gold         = "vault",
    achievements = "stamps",
}
-- Share lazy views cleanly across MECE 10-item sidebar (zero duplicate frames/RAM!)
local function ResolveViewKey(tabKey, subKey)
    if tabKey == "dungeons" then
        local sk = subKey or activeSubTabs.dungeons or "bosses"
        if sk == "dungeon_map" then return "dungeon_map" end
        return "records"
    elseif tabKey == "reputation" then
        return "records"
    elseif tabKey == "collections" then
        return "armory"
    elseif tabKey == "achievements" then
        local sk = subKey or activeSubTabs.achievements or "stamps"
        if sk == "heritage" then return "catalog" end
        if sk == "life" or sk == "allstats" then return "records" end
        return "stamps"
    end
    return tabKey
end

local selectedCharKey = nil
local views = {}
local viewBuilders = nil
local navButtons = {}
local subNavButtons = {}
local navDividers = {}
local navTreeDefs = nil
local charDropdown = nil
local idleCleanSeq = 0

-- Shell summary & sidebar-badge memo cache (avoids redundant Stamps/Profile/Analytics rebuilds on pure tab switches!)
local shellCache = {
    valid = false,
    charKey = nil,
    locale = nil,
    epoch = nil,
    at = 0,
    selClass = "",
    hasAlts = false,
    badges = {},
    lastNavTab = nil,
    lastNavSub = nil,
    lastNavClass = nil,
    lastNavLocale = nil,
}

function AC.InvalidateShellCache()
    shellCache.valid = false
    for _, vw in pairs(views) do
        if type(vw) == "table" then
            vw._ftStampEpoch = nil
        end
    end
end

local function EnsureView(tabKey, subKey)
    local vKey = ResolveViewKey(tabKey, subKey)
    if views[vKey] then return views[vKey] end
    local builder = viewBuilders and viewBuilders[vKey]
    if type(builder) ~= "function" then return nil end
    local vw = builder()
    if vw then
        vw:Hide()
        views[vKey] = vw
    end
    return vw
end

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
        local dd = CreateFrame("Frame", nil, AC.uiFrame)
        dd:SetFrameStrata("DIALOG")
        dd:SetWidth(208)
        dd:Hide()
        C.ApplyBox(dd, { 0.06, 0.052, 0.045, 0.98 }, C.COLORS.borderGold, 1, { role = "hero", keepDark = true, shadow = true, shadowSpread = 9 })
        dd.list = C.CreateScrollArea(dd, 196, math.min(10, #chars) * 38)
        dd.list:SetPoint("TOPLEFT", 6, -6)
        dd.pool = {}
        charDropdown = dd
    end
    if charDropdown:IsShown() then
        charDropdown:Hide()
        return
    end

    ClearPool(charDropdown.pool)
    local y = 0
    for idx, ch in ipairs(chars) do
        local btn = charDropdown.pool[idx]
        if not btn then
            btn = CreateFrame("Button", nil, charDropdown.list.content)
            btn:SetSize(184, 36)
            btn.hl = btn:CreateTexture(nil, "BACKGROUND")
            btn.hl:SetAllPoints(btn)
            btn.hl:SetColorTexture(0.28, 0.21, 0.11, 0.85)
            btn.hl:Hide()
            btn.name = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            btn.name:SetPoint("TOPLEFT", 6, -3)
            btn.sub = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            btn.sub:SetPoint("TOPLEFT", 6, -18)
            btn.sub:SetTextColor(0.76, 0.72, 0.65)
            for _, fs in ipairs({btn.name, btn.sub}) do
                fs:SetWidth(172)
                fs:SetJustifyH("LEFT")
                fs:SetWordWrap(false)
            end
            btn:SetScript("OnEnter", function(s) s.hl:Show() end)
            btn:SetScript("OnLeave", function(s) s.hl:Hide() end)
            charDropdown.pool[idx] = btn
        end
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", 0, -y)
        local cr, cg, cb = AC.GetClassColorRGB(ch.classToken)
        btn.name:SetText(ch.name .. (ch.isLive and L[" (当前)"] or ""))
        btn.name:SetTextColor(cr, cg, cb)
        btn.sub:SetText(string.format("Lv.%d %s  ·  %s", ch.level, ch.className, ch.realm or ""))
        btn:SetScript("OnClick", function()
            selectedCharKey = ch.guid; AC.SetSelectedCharKey(ch.guid)
            charDropdown:Hide()
            AC.RefreshUI()
        end)
        btn:Show()
        y = y + 38
    end
    charDropdown.list:SetContentHeight(y)
    charDropdown.list:ResetScroll()
    charDropdown:SetHeight(charDropdown.list:GetHeight() + 12)
    charDropdown:ClearAllPoints()
    charDropdown:SetPoint("TOPLEFT", anchorBtn, "BOTTOMLEFT", 0, -4)
    charDropdown:Show()
end

-- Scale the whole journal uniformly. Individual text and hit targets retain
-- their layout on small displays, ultrawide screens and after UI scale changes.
function AC.ApplyJournalScale()
    local f = AC.uiFrame
    if not f then return end
    local scale = AC.Theme.JournalScale(UIParent:GetWidth(), UIParent:GetHeight())
    f:SetScale(scale)
end

AC.RegisterEvent("UI_SCALE_CHANGED", AC.ApplyJournalScale)
AC.RegisterEvent("DISPLAY_SIZE_CHANGED", AC.ApplyJournalScale)

local function CreateMainPanel()
    if AC.uiFrame then
        return AC.uiFrame
    end
    local C = GetC()

    local f = CreateFrame("Frame", "ForeverTaleMainFrame", UIParent)
    f:SetSize(PANEL_W, PANEL_H)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 16)
    f:SetFrameStrata("MEDIUM")
    if type(f.SetToplevel) == "function" then
        f:SetToplevel(true)
    end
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
    C.ApplyBox(f, C.COLORS.panelBg, C.COLORS.borderGold, 2, { role = "hero", themeRole = "shell", grain = true, shadow = true, shadowSpread = 14, shadowAlpha = 0.52 })
    C.AddGoldCorners(f, 16, 2)

    -- Journal navigation
    local sidebar = CreateFrame("Frame", nil, f)
    sidebar._keepDarkStage = true
    sidebar:SetPoint("TOPLEFT", 2, -2)
    sidebar:SetPoint("BOTTOMLEFT", 2, 2)
    sidebar:SetWidth(SIDEBAR_W)
    C.ApplyBox(sidebar, { 0.086, 0.072, 0.058, 0.995 }, { 0.44, 0.34, 0.20, 0.72 }, 1, { keepDark = true, grain = true })

    local brandIcon = sidebar:CreateTexture(nil, "ARTWORK")
    brandIcon:SetSize(26, 26)
    brandIcon:SetPoint("TOPLEFT", 10, -10)
    brandIcon:SetTexture(AC.LOGO_TEXTURE)
    brandIcon:SetTexCoord(0.02, 0.98, 0.02, 0.98)

    local brand = sidebar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(brand, "Title") end
    brand:SetPoint("LEFT", brandIcon, "RIGHT", 6, 0)
    brand:SetText(L["ForeverTale"])
    brand:SetTextColor(0.97, 0.84, 0.46)
    f.brandText = brand

    local verLogBtn = CreateFrame("Button", nil, sidebar)
    verLogBtn:SetSize(SIDEBAR_W - 24, 18)
    verLogBtn:SetPoint("TOPLEFT", 14, -36)

    f.rankSubText = verLogBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.rankSubText:SetPoint("LEFT", 0, 0)
    f.rankSubText:SetWidth(76)
    f.rankSubText:SetJustifyH("LEFT")
    f.rankSubText:SetWordWrap(false)
    f.rankSubText:SetTextColor(0.60, 0.54, 0.45)

    f.changelogLink = verLogBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.changelogLink:SetPoint("RIGHT", 0, 0)
    f.changelogLink:SetText(L["更新日志 >"])
    f.changelogLink:SetTextColor(0.88, 0.74, 0.38)

    verLogBtn:SetScript("OnEnter", function(self)
        f.rankSubText:SetTextColor(0.92, 0.84, 0.68)
        f.changelogLink:SetTextColor(1.0, 0.88, 0.48)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
            GameTooltip:SetText(L["查看 ForeverTale 更新日志"], 0.96, 0.80, 0.42)
            GameTooltip:AddLine(L["点击查阅历代版本新增功能与改进记录"], 0.80, 0.76, 0.68, true)
            GameTooltip:Show()
        end
    end)
    verLogBtn:SetScript("OnLeave", function()
        f.rankSubText:SetTextColor(0.60, 0.54, 0.45)
        f.changelogLink:SetTextColor(0.88, 0.74, 0.38)
        if GameTooltip then GameTooltip:Hide() end
    end)
    verLogBtn:SetScript("OnClick", function()
        if AC.ShowChangelog then AC.ShowChangelog(false) end
    end)

    -- Character Box with Hardware Circular Masked Official Blizzard Class Crest!
    local charBtn = CreateFrame("Button", nil, sidebar)
    charBtn:SetSize(SIDEBAR_W - 22, 54)
    charBtn:SetPoint("TOPLEFT", 11, -56)
    C.ApplyBox(charBtn, { 0.125, 0.104, 0.082, 0.98 }, { 0.62, 0.48, 0.25, 0.88 }, 1, { keepDark = true })

    local crestRing = charBtn:CreateTexture(nil, "OVERLAY", nil, 2)
    crestRing:SetSize(34, 34)
    crestRing:SetPoint("LEFT", 8, 0)
    crestRing:SetTexture(AC.MEDIA_PATH .. "WaxSealRing.tga")
    crestRing:SetVertexColor(0.94, 0.76, 0.34, 0.96)
    f.charCrestRing = crestRing

    local crestTex = charBtn:CreateTexture(nil, "ARTWORK", nil, 1)
    crestTex:SetSize(24, 24)
    crestTex:SetPoint("CENTER", crestRing, "CENTER", 0, 0)
    if AC.Surface and AC.Surface.ApplyCircleMask then
        AC.Surface.ApplyCircleMask(charBtn, crestTex)
    end
    f.charCrestTex = crestTex

    f.charNameText = charBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(f.charNameText, "Section") end
    f.charNameText:SetPoint("TOPLEFT", 48, -9)
    f.charNameText:SetWidth(114)
    f.charNameText:SetJustifyH("LEFT")
    f.charNameText:SetWordWrap(false)

    f.charArrow = charBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.charArrow:SetPoint("TOPRIGHT", -10, -10)
    f.charArrow:SetText("v")
    f.charArrow:SetTextColor(0.92, 0.76, 0.38)

    f.charMetaText = charBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(f.charMetaText, "Micro") end
    f.charMetaText:SetPoint("TOPLEFT", 48, -31)
    f.charMetaText:SetWidth(122)
    f.charMetaText:SetJustifyH("LEFT")
    f.charMetaText:SetWordWrap(false)
    f.charMetaText:SetTextColor(0.76, 0.66, 0.52)

    charBtn:SetScript("OnClick", function(s) ToggleCharacterDropdown(s) end)

    -- Golden 10-Item MECE Whole-Game Navigation Tree (3 groups with hairline dividers, max 2 levels, zero scroll!)
    navTreeDefs = {
        -- Group 1: Adventure & Combat
        { key = "overview",     labelKey = "总览", icon = AC.LOGO_TEXTURE },
        { key = "journey",      labelKey = "旅程", icon = "Interface\\Icons\\INV_Misc_Map_01", children = {
            { key = "atlas",   labelKey = "足迹地图" },
            { key = "classic", labelKey = "升级与航旅" },
        } },
        { key = "dungeons",     labelKey = "副本", icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01", children = {
            { key = "bosses",      labelKey = "首领墙" },
            { key = "dungeon_map", labelKey = "副本分布图" },
            { key = "companions",  labelKey = "战友录" },
        } },
        { key = "pvp",          labelKey = "PvP",  icon = "Interface\\Icons\\INV_Sword_04", children = {
            { key = "world", labelKey = "野外" },
            { key = "bg",    labelKey = "战场" },
            { key = "duel",  labelKey = "插旗" },
        } },
        -- Group 2: Gear, Collections & Economy
        { key = "armory",       labelKey = "装备", icon = "Interface\\Icons\\INV_Chest_Plate06", dividerBefore = true, children = {
            { key = "studio",   labelKey = "试衣间" },
            { key = "mirror",   labelKey = "等级快照" },
            { key = "lineage",  labelKey = "武器谱系" },
            { key = "wardrobe", labelKey = "外观衣柜" },
        } },
        { key = "collections",  labelKey = "藏品", icon = "Interface\\Icons\\Ability_Mount_RidingHorse", children = {
            { key = "museum",      labelKey = "坐骑" },
            { key = "collections", labelKey = "宠物与玩具" },
        } },
        { key = "hunterpets",   labelKey = "宠物", icon = "Interface\\Icons\\Ability_Hunter_BeastTaming", onlyClass = "HUNTER", children = {
            { key = "stables",  labelKey = "我的兽栏" },
            { key = "codex",    labelKey = "稀有图鉴" },
            { key = "skills",   labelKey = "技能抓捕" },
            { key = "families", labelKey = "家族百科" },
        } },
        { key = "reputation",   labelKey = "声望", icon = "Interface\\Icons\\Achievement_Reputation_01" },
        { key = "gold",         labelKey = "金币", icon = "Interface\\Icons\\INV_Misc_Coin_02", children = {
            { key = "vault",   labelKey = "资产总览" },
            { key = "classic", labelKey = "流水与目标" },
        } },
        -- Group 3: Achievements & Warband
        { key = "achievements", labelKey = "成就", icon = "Interface\\Icons\\Achievement_General", dividerBefore = true, children = {
            { key = "stamps",   labelKey = "火漆印章" },
            { key = "heritage", labelKey = "无限传承" },
            { key = "life",     labelKey = "生活统计" },
        } },
        { key = "family",       labelKey = "战团", icon = "Interface\\Icons\\INV_Banner_03" },
    }
    navDividers = {}
    for _, nd in ipairs(navTreeDefs) do
        if nd.dividerBefore then
            local div = sidebar:CreateTexture(nil, "ARTWORK")
            div:SetSize(SIDEBAR_W - 28, 1)
            if AC.Surface and AC.Surface.SetHorizontalGradient then
                AC.Surface.SetHorizontalGradient(div, 0.72, 0.56, 0.28, 0.04, 0.72, 0.56, 0.28, 0.45)
            else
                div:SetColorTexture(0.48, 0.38, 0.24, 0.42)
            end
            navDividers[nd.key] = div
        end
        local nb = CreateFrame("Button", nil, sidebar)
        nb:SetSize(SIDEBAR_W - 20, 28)
        C.ApplyBox(nb, { 0.08, 0.07, 0.06, 0.0 }, { 0.30, 0.24, 0.16, 0.0 }, 1, { role = "row", keepDark = true })

        nb.bar = nb:CreateTexture(nil, "OVERLAY")
        nb.bar:SetPoint("LEFT", 0, 0)
        nb.bar:SetSize(3, 18)
        if AC.Surface and AC.Surface.SetVerticalGradient then
            AC.Surface.SetVerticalGradient(nb.bar, 1.0, 0.95, 0.72, 1.0, 0.92, 0.70, 0.24, 1.0)
        else
            nb.bar:SetColorTexture(0.95, 0.78, 0.38, 1)
        end
        nb.bar:Hide()

        nb.icon = nb:CreateTexture(nil, "ARTWORK")
        nb.icon:SetSize(17, 17)
        nb.icon:SetPoint("LEFT", 9, 0)
        nb.icon:SetTexture(nd.icon)
        nb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        nb.labelKey = nd.labelKey
        nb.label = nb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(nb.label, "Body") end
        nb.label:SetPoint("LEFT", nb.icon, "RIGHT", 8, 0)
        nb.label:SetWidth(100)
        nb.label:SetJustifyH("LEFT")
        nb.label:SetWordWrap(false)
        nb.label:SetText(L[nd.labelKey])
        nb.label:SetTextColor(0.85, 0.81, 0.73)

        local hasChildren = nd.children and #nd.children > 0
        if hasChildren then
            nb.chev = nb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nb.chev:SetPoint("RIGHT", -8, 0)
            nb.chev:SetText(">")
            nb.chev:SetTextColor(0.56, 0.50, 0.42)
        end

        nb.badge = nb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(nb.badge, "Micro") end
        nb.badge:SetPoint("RIGHT", hasChildren and -20 or -10, 0)
        nb.badge:SetJustifyH("RIGHT")
        nb.badge:SetTextColor(0.60, 0.54, 0.44)
        nb.badge:SetText("")

        nb:SetScript("OnEnter", function(s)
            if activeTab ~= nd.key then
                if s._ftSurface and s._ftSurface.body and AC.Surface and AC.Surface.SetHorizontalGradient then
                    AC.Surface.SetHorizontalGradient(s._ftSurface.body, 0.88, 0.70, 0.30, 0.16, 0.88, 0.70, 0.30, 0.01)
                    s._ftSurface.body:Show()
                end
                s.label:SetTextColor(0.97, 0.89, 0.72)
            end
        end)
        nb:SetScript("OnLeave", function(s)
            if activeTab ~= nd.key then
                if s._ftSurface and s._ftSurface.body then s._ftSurface.body:Hide() end
                s.label:SetTextColor(0.85, 0.81, 0.73)
            end
        end)
        nb:SetScript("OnClick", function()
            if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_tab") end
            AC.OpenTab(nd.key, activeSubTabs[nd.key])
        end)
        navButtons[nd.key] = nb

        if nd.children then
            subNavButtons[nd.key] = {}
            for _, ch in ipairs(nd.children) do
                local sb = CreateFrame("Button", nil, sidebar)
                sb:SetSize(SIDEBAR_W - 32, 22)
                C.ApplyBox(sb, { 0.07, 0.062, 0.052, 0.0 }, { 0.34, 0.27, 0.16, 0.0 }, 1, { role = "row", keepDark = true })

                sb.dot = sb:CreateTexture(nil, "OVERLAY")
                sb.dot:SetPoint("LEFT", 7, 0)
                sb.dot:SetSize(4, 4)
                sb.dot:SetColorTexture(0.56, 0.50, 0.42, 0.80)

                sb.labelKey = ch.labelKey
                sb.subKey = ch.key
                sb.label = sb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                if AC.Theme and AC.Theme.ApplyFont then AC.Theme.ApplyFont(sb.label, "Caption") end
                sb.label:SetPoint("LEFT", 18, 0)
                sb.label:SetWidth(SIDEBAR_W - 56)
                sb.label:SetJustifyH("LEFT")
                sb.label:SetWordWrap(false)
                sb.label:SetText(L[ch.labelKey])
                sb.label:SetTextColor(0.76, 0.73, 0.65)

                local pKey, cKey = nd.key, ch.key
                sb:SetScript("OnEnter", function(s)
                    if not (activeTab == pKey and activeSubTabs[pKey] == cKey) then
                        if s._ftSurface and s._ftSurface.body and AC.Surface and AC.Surface.SetHorizontalGradient then
                            AC.Surface.SetHorizontalGradient(s._ftSurface.body, 0.88, 0.70, 0.30, 0.14, 0.88, 0.70, 0.30, 0.01)
                            s._ftSurface.body:Show()
                        end
                        s.label:SetTextColor(0.95, 0.86, 0.66)
                    end
                end)
                sb:SetScript("OnLeave", function(s)
                    if not (activeTab == pKey and activeSubTabs[pKey] == cKey) then
                        if s._ftSurface and s._ftSurface.body then s._ftSurface.body:Hide() end
                        s.label:SetTextColor(0.76, 0.73, 0.65)
                    end
                end)
                sb:SetScript("OnClick", function()
                    if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_tab") end
                    AC.OpenTab(pKey, cKey)
                end)
                sb:Hide()
                table.insert(subNavButtons[nd.key], sb)
            end
        end
    end

    local quiet = C.CreatePillButton(sidebar, "", SIDEBAR_W - 22, 26, function()
        AC.Alerts.SetQuietMode(not AC.GetSetting("quietMode"))
    end)
    quiet:SetPoint("BOTTOMLEFT", 11, 94)
    quiet:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["勿扰模式"])
        GameTooltip:AddLine(L["继续记录，暂停提醒、音效、自动截图和公会播报。关闭后恢复原设置。"], 0.86, 0.84, 0.78, true)
        GameTooltip:Show()
    end)
    quiet:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    f.quietBtn = quiet

    -- Bottom Sidebar: Travel Postcard + Quick Note + Settings
    local posterBtn = C.CreatePillButton(sidebar, L["★ 旅行手账"], SIDEBAR_W - 22, 34, function()
        if AC.ShowPoster then
            AC.ShowPoster(selectedCharKey)
        end
    end, true)
    posterBtn:SetPoint("BOTTOMLEFT", 11, 52)
    f.posterBtn = posterBtn

    local halfBtnW = math.floor((SIDEBAR_W - 22 - 6) * 0.5)
    local noteBtn = C.CreatePillButton(sidebar, L["随笔"], halfBtnW, 26, function()
        if selectedCharKey and selectedCharKey ~= AC.charKey then
            AC.Drill.Push("chronicle_archive", { filter = "note" }, L["完整编年史档案"])
        else
            AC.Dialogs.ShowNote()
        end
    end)
    noteBtn:SetSize(halfBtnW, 26)
    noteBtn:SetPoint("BOTTOMLEFT", 11, 18)
    f.noteBtn = noteBtn

    local cfgBtn = C.CreatePillButton(sidebar, L["设置"], halfBtnW, 26, function()
        if AC.OpenSettings then AC.OpenSettings() end
    end)
    cfgBtn:SetSize(halfBtnW, 26)
    cfgBtn:SetPoint("LEFT", noteBtn, "RIGHT", 6, 0)
    f.cfgBtn = cfgBtn

    -- Header: fixed columns keep English labels and long playtimes separate.
    local topStrip = C.CreateCard(f, CONTENT_W - 210, 44)
    topStrip:SetPoint("TOPLEFT", CONTENT_X, -12)
    local function column(x, w, token)
        local cell = CreateFrame("Button", nil, topStrip)
        cell:SetPoint("TOPLEFT", x, -1)
        cell:SetSize(w, 42)
        if x > 0 then
            local sep = cell:CreateTexture(nil, "ARTWORK")
            sep:SetSize(1, 24)
            sep:SetPoint("LEFT", 0, 0)
            sep:SetColorTexture(0.76, 0.72, 0.65, 0.22)
        end
        local caption = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        local value = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        AC.Theme.ApplyFont(caption, "Micro", "textSub")
        AC.Theme.ApplyFont(value, "Section", token)
        for _, fs in ipairs({ caption, value }) do
            fs:SetWidth(w - 20)
            fs:SetJustifyH("LEFT")
            fs:SetWordWrap(false)
        end
        caption:SetPoint("TOPLEFT", 12, -5)
        value:SetPoint("BOTTOMLEFT", 12, 5)
        local hl = cell:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(cell)
        hl:SetColorTexture(0.60, 0.85, 0.92, 0.09)
        cell.caption = caption
        return cell, value
    end
    f.playedCell, f.statPlayed = column(0, 181, "textGold")
    f.zoneCell, f.statFootprint = column(181, 172, "textPrimary")
    f.legacyCell, f.statLegacy = column(353, 153, "textGreen")
    f.sourceCell, f.statSource = column(506, 138, "textTeal")
    f.playedCell:SetScript("OnClick", function() AC.OpenTab("journey", "classic") end)
    f.zoneCell:SetScript("OnClick", function() AC.OpenTab("journey", "atlas") end)
    f.sourceCell:SetScript("OnClick", AC.ShowSources)
    f.sourceCell:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L["数据来源"])
        GameTooltip:AddLine(L["查看官方读数、本地累计和更新时间。"], 0.84, 0.82, 0.75)
        GameTooltip:Show()
    end)
    f.sourceCell:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    local legacyStatBtn = f.legacyCell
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

    local closeBtn = C.CreatePillButton(f, "×", 26, 26, function()
        f:Hide()
    end)
    closeBtn:SetSize(26, 26)
    closeBtn:SetPoint("TOPRIGHT", -12, -21)

    local helpBtn = C.CreatePillButton(f, "?", 26, 26, function()
        AC.Dialogs.ShowOnboarding(1)
    end)
    helpBtn:SetSize(26, 26)
    helpBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)

    local feedbackBtn = C.CreatePillButton(f, L["反馈"], 50, 26, function()
        if AC.ShowFeedbackDialog then AC.ShowFeedbackDialog() end
    end)
    feedbackBtn:SetSize(64, 26)
    feedbackBtn:SetPoint("RIGHT", helpBtn, "LEFT", -6, 0)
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
    f.feedbackBtn = feedbackBtn

    local searchBtn = C.CreatePillButton(f, L["搜索"], 54, 26, function()
        if AC.QuickSearch and AC.QuickSearch.Toggle then
            AC.QuickSearch.Toggle()
        end
    end, true)
    searchBtn:SetSize(54, 26)
    searchBtn:SetPoint("RIGHT", feedbackBtn, "LEFT", -6, 0)
    searchBtn:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(0.98, 0.82, 0.38, 1)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(L["全局快速检索 (Ctrl+K / Ctrl+F)"], 0.98, 0.84, 0.46)
            GameTooltip:AddLine(L["一键搜索地图、549 处探索点、34 座副本、传承、火漆印章、任务链、猎宠、战友与宿敌；右键或 Shift+Enter 直接道路导航！"], 0.84, 0.80, 0.72, true)
            GameTooltip:Show()
        end
    end)
    searchBtn:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.88, 0.68, 0.30, 0.95)
        if GameTooltip then GameTooltip:Hide() end
    end)
    f.searchBtn = searchBtn

    -- Content Host (below top strip)
    local contentHost = CreateFrame("Frame", nil, f)
    contentHost:SetPoint("TOPLEFT", CONTENT_X, -66)
    contentHost:SetSize(CONTENT_W, CONTENT_H)

    local vvCtx = {
        getCharKey = function() return selectedCharKey or AC.charKey end,
        setCharKey = function(k) selectedCharKey = k; AC.SetSelectedCharKey(k) end,
    }
    local VV = AC.VisualViews
    -- Lazy tab builders: each view (and its 3D model viewports) is only instantiated on first visit!
    viewBuilders = {
        overview = function()
            return VV.BuildHeroCodexView(contentHost, vvCtx)
        end,
        journey = function()
            return (VV and VV.BuildAtlasJourneyView)
                and VV.BuildAtlasJourneyView(contentHost, vvCtx, AC.ClassicViews.BuildJourneyView)
                or AC.ClassicViews.BuildJourneyView(contentHost)
        end,
        armory = function()
            return (VV and VV.BuildArmoryAndMirrorView)
                and VV.BuildArmoryAndMirrorView(contentHost, vvCtx, AC.ClassicViews.BuildArmoryView)
                or AC.ClassicViews.BuildArmoryView(contentHost)
        end,
        stamps = function()
            return (VV and VV.BuildLifeStampsView)
                and VV.BuildLifeStampsView(contentHost, vvCtx)
                or AC.ClassicViews.BuildProfileView(contentHost)
        end,
        records = function()
            return AC.ClassicViews.BuildProfileView(contentHost)
        end,
        dungeon_map = function()
            return (VV and VV.BuildDungeonAtlasView)
                and VV.BuildDungeonAtlasView(contentHost, vvCtx)
                or AC.ClassicViews.BuildProfileView(contentHost)
        end,
        pvp = function()
            return (VV and VV.BuildPvPView)
                and VV.BuildPvPView(contentHost, vvCtx)
                or AC.ClassicViews.BuildProfileView(contentHost)
        end,
        hunterpets = function()
            if AC.EnsureHunterPetsLoaded then AC.EnsureHunterPetsLoaded() end
            return (VV and VV.BuildHunterPetsView)
                and VV.BuildHunterPetsView(contentHost, vvCtx)
                or nil
        end,
        gold = function()
            return (VV and VV.BuildTreasuryVaultView)
                and VV.BuildTreasuryVaultView(contentHost, vvCtx, AC.ClassicViews.BuildGoldView)
                or AC.ClassicViews.BuildGoldView(contentHost)
        end,
        catalog = function()
            return (VV and VV.BuildHeritageStoneTabletView)
                and VV.BuildHeritageStoneTabletView(contentHost, vvCtx, AC.ClassicViews.BuildCatalogView)
                or AC.ClassicViews.BuildCatalogView(contentHost)
        end,
        family = function()
            return VV.BuildCampfireWarbandView(contentHost, vvCtx)
        end,
    }

    if AC.Drill and AC.Drill.Attach then
        AC.Drill.Attach(contentHost, {
            getCharKey = function() return selectedCharKey or AC.charKey end,
            setCharKey = function(k) selectedCharKey = k; AC.SetSelectedCharKey(k) end,
            onVisibilityChange = function(drillActive)
                if drillActive then
                    for _, vw in pairs(views) do vw:Hide() end
                else
                    local activeVKey = ResolveViewKey(activeTab, activeSubTabs[activeTab])
                    local activeVw = EnsureView(activeTab, activeSubTabs[activeTab])
                    for key, vw in pairs(views) do
                        if key ~= activeVKey then vw:Hide() end
                    end
                    if activeVw then
                        activeVw:Show()
                        if activeVw.Refresh then activeVw:Refresh() end
                    end
                end
            end,
        })
    end

    f:SetScript("OnShow", function(self)
        idleCleanSeq = idleCleanSeq + 1
        if AC.Motion and AC.Motion.PlayReveal then AC.Motion.PlayReveal(self, 8, 0.14) end
        if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_open") end
    end)

    -- Reclaim heavy browsing caches (transmog catalogs, collection scans, stamp eval) 30s after closing UI
    f:SetScript("OnHide", function()
        if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_close") end
        if charDropdown then charDropdown:Hide() end
        idleCleanSeq = idleCleanSeq + 1
        local mySeq = idleCleanSeq
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(30, function()
                if mySeq ~= idleCleanSeq then return end
                if AC.uiFrame and AC.uiFrame:IsShown() then return end
                if AC.OutfitStudio and AC.OutfitStudio.InvalidateCache then
                    AC.OutfitStudio.InvalidateCache()
                end
                if AC.DeepData and AC.DeepData.InvalidateCollectionCaches then
                    AC.DeepData.InvalidateCollectionCaches()
                end
                if AC.Stamps and AC.Stamps.InvalidateCache then
                    AC.Stamps.InvalidateCache()
                end
                if AC.Armory and AC.Armory.InvalidateDetailsCache then
                    AC.Armory.InvalidateDetailsCache()
                end
                AC.InvalidateShellCache()
            end)
        end
    end)

    -- Combat-safe zero-taint hierarchical ESC close & Ctrl+K / Ctrl+F QuickSearch shortcut (0 UISpecialFrames!)
    if AC.EnableSafeEscapeClose then
        AC.EnableSafeEscapeClose(f, function(self)
            if AC.QuickSearch and AC.QuickSearch.IsShown and AC.QuickSearch.IsShown() then
                AC.QuickSearch.Hide()
                return
            end
            if AC.Dialogs and AC.Dialogs.CloseTopmost and AC.Dialogs.CloseTopmost() then
                return
            end
            if charDropdown and charDropdown:IsShown() then
                charDropdown:Hide()
                return
            end
            if AC.Drill and AC.Drill.HandleEscape and AC.Drill.HandleEscape() then
                return
            elseif AC.Drill and AC.Drill.IsActive and AC.Drill.IsActive() then
                AC.Drill.Pop()
                return
            end
            self:Hide()
        end, {
            onKeyDown = function(_, key)
                if (key == "K" or key == "F") and type(IsControlKeyDown) == "function" and IsControlKeyDown() then
                    if AC.QuickSearch and AC.QuickSearch.Open then
                        AC.QuickSearch.Open()
                        return true
                    end
                end
                return false
            end,
        })
    end

    f:Hide()
    AC.uiFrame = f
    AC.ApplyJournalScale()
    return f
end

local function UpdateShellVisuals(tabOnly)
    if not AC.uiFrame then return end
    local curLocale = (AC.IsEnglish and AC.IsEnglish()) and "en" or "zh"
    local curEpoch = (AC.GetEpoch and AC.GetEpoch("all")) or nil
    local now = (AC.Now and AC.Now()) or 0

    local dataFresh = shellCache.valid
        and shellCache.charKey == selectedCharKey
        and shellCache.locale == curLocale
        and ((curEpoch ~= nil and shellCache.epoch == curEpoch)
            or (curEpoch == nil and (now - (shellCache.at or 0)) < (tabOnly and 15 or 5)))

    local dataChanged = not dataFresh
    if dataChanged then
        local f = AC.uiFrame
        local quiet = AC.GetSetting("quietMode")
        f.quietBtn.label:SetText(quiet and L["勿扰模式 · 已开启"] or L["勿扰模式 · 已关闭"])
        f.quietBtn:SetActive(quiet)
        f.playedCell.caption:SetText(L["累计时长"])
        f.zoneCell.caption:SetText(L["足迹与航旅"])
        f.legacyCell.caption:SetText(L["战团传承"])
        f.sourceCell.caption:SetText(L["数据来源"] .. "  >")
        local sourceText, token = L["未加载"], "textGold"
        if AC.SourceStatus and AC.Profile and AC.Profile.GetSourceReport then
            sourceText, token = AC.SourceStatus(AC.Profile.GetSourceReport(selectedCharKey))
        end
        AC.Theme.ApplyFont(f.statSource, "Section", token)
        f.statSource:SetText(sourceText)
        if AC.uiFrame.brandText then AC.uiFrame.brandText:SetText(L["ForeverTale"]) end
        if AC.uiFrame.posterBtn and AC.uiFrame.posterBtn.label then AC.uiFrame.posterBtn.label:SetText(L["★ 旅行手账"]) end
        if AC.uiFrame.noteBtn and AC.uiFrame.noteBtn.label then AC.uiFrame.noteBtn.label:SetText(selectedCharKey == AC.charKey and L["随笔"] or L["读随笔"]) end
        if AC.uiFrame.cfgBtn and AC.uiFrame.cfgBtn.label then AC.uiFrame.cfgBtn.label:SetText(L["设置"]) end
        if AC.uiFrame.feedbackBtn and AC.uiFrame.feedbackBtn.label then AC.uiFrame.feedbackBtn.label:SetText(L["反馈"]) end
        if AC.uiFrame.searchBtn and AC.uiFrame.searchBtn.label then AC.uiFrame.searchBtn.label:SetText(L["搜索"]) end

        local chars = AC.Analytics.ListCharacters()
        local hasAlts = #chars >= 2
        shellCache.hasAlts = hasAlts
        AC.uiFrame.charArrow:SetShown(hasAlts)
        -- v2.0: 群英族谱 always visible (displays C-key Paperdoll + Raid CDs + Professions even for 1 char!)
        if navButtons.family then
            navButtons.family:Show()
        end

        local ov = AC.Analytics.GetOverview(selectedCharKey)
        if ov and ov.meta then
            local cr, cg, cb = AC.GetClassColorRGB(ov.meta.classToken)
            if AC.uiFrame.charCrestTex and AC.Theme and AC.Theme.ApplyClassCrest then
                AC.Theme.ApplyClassCrest(AC.uiFrame.charCrestTex, ov.meta.classToken)
            end
            if AC.uiFrame.charCrestRing then
                AC.uiFrame.charCrestRing:SetVertexColor(cr, cg, cb, 0.96)
            end
            AC.uiFrame.charNameText:SetText(ov.meta.name or L["艾泽拉斯旅人"])
            AC.uiFrame.charNameText:SetTextColor(cr, cg, cb)
            local playedStr = AC.FormatPlayTime(ov.totalPlayedSec or 0)
            AC.uiFrame.charMetaText:SetText(string.format("Lv.%d %s · %s",
                ov.level or 1, ov.meta.className or "", ov.meta.realm or ""))
            AC.uiFrame.rankSubText:SetText("v" .. AC.VERSION)
            AC.uiFrame.statPlayed:SetText(playedStr)
            AC.uiFrame.statFootprint:SetText(string.format(L["%d 图 · %d 航次"], ov.zonesVisited or 0, ov.totalFlights or 0))
        end

        local leg = AC.Analytics.GetAccountLegacyProgress("all")
        if leg and leg.summary then
            local s = leg.summary
            local legStr
            if (s.legacyPointsTotal or 0) > 0 then
                legStr = string.format(L["传承点 %d/%d"], s.legacyPointsCompleted or 0, s.legacyPointsTotal)
            elseif (s.total or 0) > 0 then
                legStr = string.format(L["传承 %d/%d"], s.completed or 0, s.total)
            else
                legStr = (s.completed or 0) > 0 and string.format(L["传承 %d"], s.completed) or "—"
            end
            AC.uiFrame.statLegacy:SetText(legStr)
        end

        -- Lightweight sidebar micro-badges (reuse module table -> 0 garbage!)
        local badges = shellCache.badges
        for k in pairs(badges) do badges[k] = nil end
        if #chars > 1 then
            badges.family = tostring(#chars)
        end
        local selDb = select(1, AC.Analytics.GetCharacterDB(selectedCharKey))
        if selDb and selDb.serverProfile and selDb.serverProfile.collections then
            local c = selDb.serverProfile.collections
            local colSum = ((c.mounts and c.mounts.collected) or 0) + ((c.pets and c.pets.collected) or 0) + ((c.toys and c.toys.collected) or 0)
            if colSum > 0 then badges.collections = tostring(colSum) end
        end
        if AC.Profile and AC.Profile.GetCareerInsights then
            local ins = AC.Profile.GetCareerInsights(selectedCharKey, "daily")
            if ins and (ins.bossTotal or 0) > 0 then
                badges.dungeons = string.format("%d/%d", ins.bossCleared or 0, ins.bossTotal)
            end
        end
        if AC.PvP and AC.PvP.GetSummary then
            local pvpSum = AC.PvP.GetSummary(selectedCharKey)
            if pvpSum and (pvpSum.lifetimeHK or 0) > 0 then
                badges.pvp = tostring(pvpSum.lifetimeHK)
            end
        end
        if AC.Stamps and AC.Stamps.EvaluateAll then
            local stEval = AC.Stamps.EvaluateAll(selectedCharKey)
            if stEval and (stEval.total or 0) > 0 then
                badges.achievements = string.format("%d/%d", stEval.unlocked or 0, stEval.total)
            end
        end

        local selClass = (ov and ov.meta and ov.meta.classToken) or ""
        if selClass == "" and AC.IsCharacterHunter and AC.IsCharacterHunter(selectedCharKey) then
            selClass = "HUNTER"
        end
        if selClass == "HUNTER" then
            if AC.EnsureHunterPetsLoaded then AC.EnsureHunterPetsLoaded() end
            if AC.HunterPets and AC.HunterPets.GetSummary then
                local hpSum = AC.HunterPets.GetSummary(selectedCharKey)
                if hpSum then
                    if (hpSum.tamedNotableCount or 0) > 0 then
                        badges.hunterpets = string.format("%d/%d", hpSum.tamedNotableCount, hpSum.totalNotable or 49)
                    elseif (hpSum.activeAndStabled or 0) > 0 then
                        badges.hunterpets = tostring(hpSum.activeAndStabled)
                    end
                end
            end
        end

        shellCache.selClass = selClass
        shellCache.charKey = selectedCharKey
        shellCache.locale = curLocale
        shellCache.epoch = curEpoch
        shellCache.at = now
        shellCache.valid = true
    end

    local selClass = shellCache.selClass or ""
    if activeTab == "hunterpets" and selClass ~= "HUNTER" then
        activeTab = "overview"
    end

    local curSub = activeSubTabs[activeTab]
    if (not dataChanged)
        and shellCache.lastNavTab == activeTab
        and shellCache.lastNavSub == curSub
        and shellCache.lastNavClass == selClass
        and shellCache.lastNavLocale == curLocale then
        return
    end

    shellCache.lastNavTab = activeTab
    shellCache.lastNavSub = curSub
    shellCache.lastNavClass = selClass
    shellCache.lastNavLocale = curLocale

    local badges = shellCache.badges
    local navY = -114
    for _, nd in ipairs(navTreeDefs or {}) do
        local key = nd.key
        local visible = (not nd.onlyClass) or (selClass == nd.onlyClass)
        local div = navDividers[key]
        local nb = navButtons[key]
        local subs = subNavButtons[key]
        if not visible then
            if div then div:Hide() end
            if nb then nb:Hide() end
            if subs then
                for _, sb in ipairs(subs) do sb:Hide() end
            end
        else
            if div then
                div:ClearAllPoints()
                div:SetPoint("TOPLEFT", 14, navY - 3)
                div:Show()
                navY = navY - 8
            end
            if nb then
                nb:Show()
                nb:ClearAllPoints()
                nb:SetPoint("TOPLEFT", 10, navY)
                if nb.labelKey and nb.label then
                    nb.label:SetText(L[nb.labelKey])
                end
                if nb.badge then
                    nb.badge:SetText(badges[key] or "")
                end
                local isAct = (key == activeTab)
                if isAct then
                    if nb._ftSurface and nb._ftSurface.body and AC.Surface and AC.Surface.SetHorizontalGradient then
                        AC.Surface.SetHorizontalGradient(nb._ftSurface.body, 0.92, 0.72, 0.30, 0.25, 0.92, 0.72, 0.30, 0.02)
                        nb._ftSurface.body:Show()
                    end
                    nb.bar:Show()
                    nb.label:SetTextColor(0.99, 0.91, 0.68)
                    if nb.badge then nb.badge:SetTextColor(0.94, 0.80, 0.44) end
                    if nb.chev then
                        nb.chev:SetText("v")
                        nb.chev:SetTextColor(0.96, 0.80, 0.42)
                    end
                else
                    if nb._ftSurface and nb._ftSurface.body then nb._ftSurface.body:Hide() end
                    nb.bar:Hide()
                    nb.label:SetTextColor(0.85, 0.81, 0.73)
                    if nb.badge then nb.badge:SetTextColor(0.71, 0.68, 0.60) end
                    if nb.chev then
                        nb.chev:SetText(">")
                        nb.chev:SetTextColor(0.56, 0.50, 0.42)
                    end
                end
                navY = navY - 29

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
                                if sb._ftSurface and sb._ftSurface.body and AC.Surface and AC.Surface.SetHorizontalGradient then
                                    AC.Surface.SetHorizontalGradient(sb._ftSurface.body, 0.88, 0.68, 0.28, 0.20, 0.88, 0.68, 0.28, 0.01)
                                    sb._ftSurface.body:Show()
                                end
                                sb.dot:SetColorTexture(0.98, 0.82, 0.40, 1.0)
                                sb.label:SetTextColor(0.99, 0.90, 0.64)
                            else
                                if sb._ftSurface and sb._ftSurface.body then sb._ftSurface.body:Hide() end
                                sb.dot:SetColorTexture(0.50, 0.44, 0.36, 0.75)
                                sb.label:SetTextColor(0.76, 0.73, 0.65)
                            end
                            sb:Show()
                            navY = navY - 23
                        else
                            sb:Hide()
                        end
                    end
                    if isAct then
                        navY = navY - 3
                    end
                end
            end
        end
    end
end

local function SyncActiveSubMode(tabKey, vw)
    if not vw or not vw.SetSubMode then return end
    if tabKey == "reputation" then
        vw:SetSubMode("reprof", true)
    elseif tabKey == "achievements" then
        local sk = activeSubTabs.achievements or "stamps"
        if sk == "life" or sk == "allstats" then
            vw:SetSubMode(sk, true)
        elseif sk == "heritage" then
            vw:SetSubMode("tablet", true)
        end
    elseif activeSubTabs[tabKey] then
        vw:SetSubMode(activeSubTabs[tabKey], true)
    end
end

local function RebindHiddenViewModels(vw, charKey)
    if not vw then return end
    local _, isLive = AC.Analytics.GetCharacterDB(charKey)
    if isLive and vw.heroModel and not vw.heroModel._unitBound and type(vw.heroModel.SetUnit) == "function" then
        if vw.offlineCrest then vw.offlineCrest:Hide() end
        vw.heroModel:Show()
        pcall(vw.heroModel.SetUnit, vw.heroModel, "player")
        vw.heroModel._unitBound = true
        if vw.heroModel.ResetCamera then vw.heroModel:ResetCamera(0.22, 1.0) end
    end
    if isLive and vw.altLiveModel and not vw.altLiveModel._unitBound
        and not (vw.offlineCrest and vw.offlineCrest.IsShown and vw.offlineCrest:IsShown())
        and type(vw.altLiveModel.SetUnit) == "function" then
        vw.altLiveModel:Show()
        pcall(vw.altLiveModel.SetUnit, vw.altLiveModel, "player")
        vw.altLiveModel._unitBound = true
    end
    if isLive and vw.studioView and vw.studioView.IsShown and vw.studioView:IsShown()
        and vw.studioView.studioModel and not vw.studioView.studioModel._unitBound
        and type(vw.studioView.studioModel.SetUnit) == "function" then
        vw.studioView.studioModel:Show()
        pcall(vw.studioView.studioModel.SetUnit, vw.studioView.studioModel, "player")
        vw.studioView.studioModel._unitBound = true
    end
end

function AC.RefreshUI(isHeartbeat, tabOnly)
    if not AC.uiFrame or not AC.uiFrame:IsShown() then
        return
    end
    if not selectedCharKey then
        selectedCharKey = AC.charKey; AC.SetSelectedCharKey(AC.charKey)
    end
    UpdateShellVisuals(tabOnly or isHeartbeat)
    if AC.Drill and AC.Drill.IsActive and AC.Drill.IsActive() then
        for _, vw in pairs(views) do vw:Hide() end
        AC.Drill.Refresh()
        return
    end
    local curSub = activeSubTabs[activeTab]
    local activeVKey = ResolveViewKey(activeTab, curSub)
    local activeVw = EnsureView(activeTab, curSub)
    for key, vw in pairs(views) do
        if key ~= activeVKey then
            vw:Hide()
        end
    end
    if activeVw then
        local curLocale = (AC.IsEnglish and AC.IsEnglish()) and "en" or "zh"
        local curEpoch = (AC.GetEpoch and AC.GetEpoch("all")) or nil
        local wasHidden = not activeVw:IsShown()
        local stampMatch = (tabOnly or isHeartbeat)
            and curEpoch ~= nil
            and activeVw._ftStampEpoch == curEpoch
            and activeVw._ftStampTab == activeTab
            and activeVw._ftStampSub == curSub
            and activeVw._ftStampChar == selectedCharKey
            and activeVw._ftStampLocale == curLocale

        if not stampMatch then
            SyncActiveSubMode(activeTab, activeVw)
        end
        if wasHidden then
            activeVw:Show()
        end
        if stampMatch then
            if wasHidden then
                RebindHiddenViewModels(activeVw, selectedCharKey)
            end
        elseif activeVw.Refresh then
            activeVw:Refresh(isHeartbeat)
            activeVw._ftStampEpoch = curEpoch
            activeVw._ftStampTab = activeTab
            activeVw._ftStampSub = curSub
            activeVw._ftStampChar = selectedCharKey
            activeVw._ftStampLocale = curLocale
        end
    end
end

local VALID_TABS = {
    overview = true, journey = true, dungeons = true, pvp = true,
    armory = true, collections = true, hunterpets = true, reputation = true, gold = true,
    achievements = true, family = true,
}

function AC.OpenTab(tabKey, subKey, stampId)
    if AC.Drill and AC.Drill.Clear then
        AC.Drill.Clear(true)
    end
    if tabKey == "footprint" or tabKey == "zones" or tabKey == "atlas" then
        subKey = subKey or "atlas"
        tabKey = "journey"
    elseif tabKey == "leveling" or tabKey == "chronicle" then
        subKey = subKey or "classic"
        tabKey = "journey"
    elseif tabKey == "catalog" or tabKey == "heritage" or tabKey == "legacy" or tabKey == "heritage_home" then
        local wantClassicCatalog = (subKey == "classic")
        tabKey = "achievements"
        subKey = "heritage"
        activeTab = tabKey
        activeSubTabs.achievements = "heritage"
        local wasShown = (AC.uiFrame and AC.uiFrame:IsShown()) == true
        local f = CreateMainPanel()
        if not selectedCharKey then
            selectedCharKey = AC.charKey; AC.SetSelectedCharKey(AC.charKey)
        end
        local vw = EnsureView("achievements", "heritage")
        if vw and vw.SetSubMode then
            vw:SetSubMode(wantClassicCatalog and "classic" or "tablet", true)
        end
        if wantClassicCatalog and vw then
            vw._ftStampEpoch = nil
        end
        f:Show()
        AC.RefreshUI(false, wasShown and not wantClassicCatalog)
        if wantClassicCatalog and vw and vw.SetSubMode then
            vw:SetSubMode("classic", false)
            vw._ftStampEpoch = nil
        end
        if not AC.GetSetting("onboardingDone") then
            AC.Dialogs.ShowOnboarding(1)
        end
        return
    elseif tabKey == "hunterpets" or tabKey == "hunterpet" or tabKey == "hunter" or tabKey == "pet" or tabKey == "stables" or tabKey == "beastskills" or tabKey == "petcodex" then
        if tabKey == "stables" then subKey = subKey or "stables"
        elseif tabKey == "beastskills" then subKey = subKey or "skills"
        elseif tabKey == "petcodex" then subKey = subKey or "codex"
        end
        tabKey = "hunterpets"
    elseif tabKey == "mounts" or tabKey == "pets" or tabKey == "toys" or tabKey == "museum" then
        subKey = (tabKey == "pets" or tabKey == "toys") and "collections" or "museum"
        tabKey = "collections"
    elseif tabKey == "gear" or tabKey == "weapons" or tabKey == "lineage" or tabKey == "studio" or tabKey == "dress" or tabKey == "transmog" or tabKey == "mirror" then
        if tabKey == "studio" or tabKey == "dress" or tabKey == "transmog" then
            subKey = subKey or "studio"
        elseif tabKey == "lineage" or tabKey == "weapons" then
            subKey = subKey or "lineage"
        elseif tabKey == "mirror" then
            subKey = subKey or "mirror"
        end
        tabKey = "armory"
    elseif tabKey == "armory" and (subKey == "museum" or subKey == "mounts" or subKey == "collections") then
        tabKey = "collections"
        subKey = (subKey == "collections") and "collections" or "museum"
    elseif tabKey == "dmap" or tabKey == "dungeon_map" or tabKey == "dungeonmap" then
        subKey = "dungeon_map"
        tabKey = "dungeons"
    elseif tabKey == "bosses" or tabKey == "boss" or tabKey == "dungeon" then
        subKey = subKey or "bosses"
        tabKey = "dungeons"
    elseif tabKey == "companions" or tabKey == "allies" or tabKey == "ally" or tabKey == "party" or tabKey == "teammates" or tabKey == "friends" then
        subKey = "companions"
        tabKey = "dungeons"
    elseif tabKey == "rivals" or tabKey == "rival" or tabKey == "nemesis" then
        subKey = "world"
        tabKey = "pvp"
    elseif tabKey == "bg" or tabKey == "battleground" or tabKey == "battlegrounds" then
        subKey = "bg"
        tabKey = "pvp"
    elseif tabKey == "duel" or tabKey == "duels" then
        subKey = "duel"
        tabKey = "pvp"
    elseif tabKey == "stamps" or tabKey == "stamp" or tabKey == "seals" then
        tabKey = "achievements"
        subKey = "stamps"
    elseif tabKey == "profile" then
        if subKey == "reprof" or subKey == "classic" then
            tabKey = "reputation"
            subKey = nil
        elseif subKey == "life" or subKey == "allstats" then
            tabKey = "achievements"
            subKey = "life"
        elseif subKey == "bosses" or subKey == "companions" then
            tabKey = "dungeons"
        elseif subKey == "rivals" then
            tabKey = "pvp"
            subKey = nil
        else
            tabKey = "achievements"
            subKey = "stamps"
        end
    elseif tabKey == "life" or tabKey == "allstats" or tabKey == "stats" or tabKey == "career" then
        tabKey = "achievements"
        subKey = "life"
    elseif tabKey == "rep" or tabKey == "professions" then
        tabKey = "reputation"
        subKey = nil
    elseif tabKey == "wealth" then
        tabKey = "gold"
    elseif tabKey == "alts" or tabKey == "characters" or tabKey == "warband" then
        tabKey = "family"
    elseif tabKey == "notes" or tabKey == "more" then
        tabKey = "overview"
    end
    if not VALID_TABS[tabKey] then
        tabKey = "overview"
    end
    activeTab = tabKey
    if subKey and activeSubTabs[tabKey] ~= nil then
        activeSubTabs[tabKey] = subKey
    end
    local wasShown = (AC.uiFrame and AC.uiFrame:IsShown()) == true
    local f = CreateMainPanel()
    if not selectedCharKey then
        selectedCharKey = AC.charKey; AC.SetSelectedCharKey(AC.charKey)
    end
    if tabKey == "hunterpets" then
        local isHunter = AC.IsCharacterHunter and AC.IsCharacterHunter(selectedCharKey)
        if not isHunter then
            local foundHunter = nil
            for _, ch in ipairs((AC.Analytics and AC.Analytics.ListCharacters and AC.Analytics.ListCharacters()) or {}) do
                if ch.classToken == "HUNTER" then
                    foundHunter = ch.guid
                    break
                end
            end
            if foundHunter then
                selectedCharKey = foundHunter
                AC.SetSelectedCharKey(foundHunter)
            else
                AC.Print(L["猎人宠物图谱为猎人专属模块，登录或切换至猎人角色后将自动在左侧主菜单显示。"])
                tabKey = "overview"
                activeTab = "overview"
            end
        end
        if tabKey == "hunterpets" and AC.EnsureHunterPetsLoaded and not AC.EnsureHunterPetsLoaded() then
            AC.Print(L["未能加载猎人宠物图谱子插件（ForeverTale_Pets），请在插件列表勾选启用并重载界面。"])
            tabKey = "overview"
            activeTab = "overview"
        end
    end
    local view = EnsureView(tabKey, activeSubTabs[tabKey])
    if stampId and view and tabKey == "achievements" and activeSubTabs[tabKey] == "stamps" then
        -- A HUD notification always belongs to the logged-in character, even
        -- when the player was inspecting an alt. Bypass the same-tab cache once.
        selectedCharKey = AC.charKey
        AC.SetSelectedCharKey(AC.charKey)
        view.focusStampId, view._ftStampEpoch = stampId, nil
    end
    f:Show()
    AC.RefreshUI(false, wasShown)
    if not AC.GetSetting("onboardingDone") then
        AC.Dialogs.ShowOnboarding(1)
    end
end

function AC.SetSubTabState(tabKey, subKey)
    if tabKey and subKey and activeSubTabs[tabKey] ~= nil then
        activeSubTabs[tabKey] = subKey
        local vKey = ResolveViewKey(tabKey, subKey)
        local vw = views[vKey]
        if vw then
            vw._ftStampTab = tabKey
            vw._ftStampSub = subKey
        end
        UpdateShellVisuals(true)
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

AC._uiLoaded = true
