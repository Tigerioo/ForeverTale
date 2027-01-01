#!/usr/bin/env luajit
-- ForeverTale Automated Verification Suite (WoW Retail 12.0.1 Midnight Simulation)
-- Tests:
--   1. Static 12.0 compliance scan (zero CLEU, zero InterfaceOptionsCheckButtonTemplate)
--   2. TOC load order under both zhCN and enUS
--   3. Retail 12.0 Secret Values handling + Housing LoadOnDemand safety
--   4. Full L1 / L2 / L3 data pipelines (M+, Raid, Delves, PvP, Vault, Gold, Grudge, Life, Explore, Warband)
--   5. All 7 UI Chapters + 4 Season Subtabs + Dual-Mode Postcards + Dual-State HUD + Settings + Slash Commands

local ADDON_DIR = arg[1] and (arg[1] .. "/ForeverTale") or "addon/ForeverTale-Retail"

local function readAll(path)
    local f = assert(io.open(path, "r"), "Cannot open " .. path)
    local s = f:read("*a")
    f:close()
    return s
end

-- ============================================================================
-- 1. Static Compliance Scan (Retail 12.0 Red Lines)
-- ============================================================================
local tocText = readAll(ADDON_DIR .. "/ForeverTale.toc")
assert(tocText:find("X-Curse-Project-ID: 1844755", 1, true), "Missing CurseForge Project ID 1844755 in ForeverTale.toc!")
assert(tocText:find("SavedVariables: ForeverTaleDB", 1, true), "Missing SavedVariables: ForeverTaleDB in ForeverTale.toc!")
assert(tocText:find("Interface\\AddOns\\ForeverTale\\Media\\Logo.tga", 1, true), "Missing ForeverTale Media Logo path in ForeverTale.toc!")
local luaFiles = {}
for line in tocText:gmatch("[^\r\n]+") do
    local trimmed = line:gsub("^%s+", ""):gsub("%s+$", "")
    if trimmed ~= "" and not trimmed:match("^#") and trimmed:match("%.lua$") then
        local norm = trimmed:gsub("\\", "/")
        table.insert(luaFiles, norm)
    end
end
assert(#luaFiles >= 24, "Expected at least 24 4-layer Lua files in ForeverTale.toc, got " .. #luaFiles)

local BANNED_GLYPHS = { "✦", "⚔", "◈", "❖", "⚑", "▾", "•", "📌", "⌂", "✎", "📷", "✓" }
local BANNED_UI_JARGON = {
    '"L1"', '"L2"', '"L3"', "L1+L2", "L1+L3", "L2+L3", "L1 ", "L2 ", "L3 ",
    "catID=97", "O(1)", "零战斗污染", "安全延迟探针", "绝不编造", "零主观臆测", "C_MajorFactions",
}
local function IsPlayerUIFile(fn)
    if fn:match("^UI/") and fn ~= "UI/Widgets/Charts.lua" then return true end
    if fn == "Core/Changelog.lua" then return true end
    return false
end

for _, fn in ipairs(luaFiles) do
    local src = readAll(ADDON_DIR .. "/" .. fn)
    local codeOnly = src:gsub("%-%-[^\r\n]*", "")
    assert(not src:lower():find("azerothtale", 1, true), "LEGACY BRAND REMNANT found in " .. fn)
    assert(not codeOnly:find("COMBAT_LOG_EVENT_UNFILTERED", 1, true),
        "12.0 VIOLATION: COMBAT_LOG_EVENT_UNFILTERED found in " .. fn)
    assert(not codeOnly:find("InterfaceOptionsCheckButtonTemplate", 1, true),
        "12.0 VIOLATION: Removed InterfaceOptionsCheckButtonTemplate used in " .. fn)
    for _, glyph in ipairs(BANNED_GLYPHS) do
        assert(not codeOnly:find(glyph, 1, true),
            "FONT GLYPH BUG: WoW Chinese missing glyph '" .. glyph .. "' found in " .. fn)
    end
    if IsPlayerUIFile(fn) then
        for _, bad in ipairs(BANNED_UI_JARGON) do
            assert(not codeOnly:find(bad, 1, true),
                "UI CLUTTER VIOLATION: Dev jargon '" .. bad .. "' found in " .. fn)
        end
    end
end
print("[PASS] Static Retail 12.0 + UI cleanliness scan (" .. #luaFiles .. " Lua modules, 0 CLEU, 0 missing glyphs, 0 dev jargon)")

-- ============================================================================
-- 2. Mock WoW Retail 12.0.1 Midnight Environment Builder
-- ============================================================================
local function runFullSimulation(localeStr)
    local housingCalledCount = 0
    local housingLoaded = false
    local screenshotCount = 0
    local registeredEvents = {}
    local eventHandlers = {}
    local secureHooks = {}
    local currentMoney = 14200000000 -- 1.42M gold in copper
    local currentMapID = 2395        -- Eversong Woods (non-capital)
    local currentZone = "永歌森林"
    local currentIlvl = 665
    local playerLevel = 90
    local currentCharName = "陌上星痕"
    local currentClassName, currentClassFile = "圣骑士", "PALADIN"

    local SECRET_SENTINEL = {}

    local warbandPanel, wondersPanel, dropPanel, lifePanel, tradingPanel
    local function makeWidget(wType, name, parent)
        local w = {
            _type = wType, _name = name, _parent = parent,
            _shown = true, _alpha = 1, _scripts = {}, _text = "",
            _w = 100, _h = 100, _checked = false, _scroll = 0, _level = 1,
        }
        function w:SetSize(a, b) self._w = a; self._h = b end
        function w:SetWidth(a) self._w = a end
        function w:SetHeight(b) self._h = b end
        function w:GetHeight() return self._h end
        function w:GetWidth() return self._w end
        function w:SetPoint(...) self._point = {...} end
        function w:SetAllPoints() end
        function w:ClearAllPoints() end
        function w:SetBackdrop() end
        function w:SetBackdropColor() end
        function w:SetBackdropBorderColor() end
        function w:SetColorTexture() end
        function w:SetTexture() end
        function w:SetTexCoord() end
        function w:SetDesaturated() end
        function w:SetVertexColor() end
        function w:SetRotation() end
        function w:SetClipsChildren() end
        function w:SetClampedToScreen() end
        function w:SetToplevel() end
        function w:SetMovable() end
        function w:EnableMouse() end
        function w:EnableMouseWheel() end
        function w:RegisterForDrag() end
        function w:RegisterForClicks() end
        function w:StartMoving() end
        function w:StopMovingOrSizing() end
        function w:GetPoint() return "TOPRIGHT", nil, "TOPRIGHT", -220, -110 end
        function w:GetCenter() return 500, 500 end
        function w:GetEffectiveScale() return 1 end
        function w:SetFrameStrata(s) self._strata = s end
        function w:GetFrameStrata() return self._strata or "MEDIUM" end
        function w:Raise() self._raised = (self._raised or 0) + 1 end
        function w:SetFrameLevel(l) self._level = l end
        function w:GetFrameLevel() return self._level end
        function w:Show() self._shown = true end
        function w:Hide() self._shown = false end
        function w:IsShown() return self._shown end
        function w:SetShown(v) self._shown = v == true end
        function w:SetAlpha(a) self._alpha = a end
        function w:SetText(t) self._text = tostring(t or "") end
        function w:GetText() return self._text end
        function w:SetTextColor() end
        function w:SetJustifyH() end
        function w:SetWordWrap() end
        function w:SetAutoFocus() end
        function w:SetFontObject() end
        function w:SetTextInsets() end
        function w:SetMaxLetters() end
        function w:SetFocus() end
        function w:ClearFocus() end
        function w:SetMultiLine() end
        function w:HighlightText() end
        -- Approximate a wide replacement UI font. Measure natural glyph
        -- widths, not the hard limit set on the visible string.
        function w:GetFont() return "mock", self._fontSize or 18, "" end
        function w:SetFont(_, size) self._fontSize = size end
        function w:GetStringWidth()
            local width = 0
            for glyph in self._text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
                width = width + (#glyph > 1 and 1 or 0.65)
            end
            return width * (self._fontSize or 18)
        end
        function w:GetStringHeight() return self._fontSize or 18 end
        function w:GetLeft() return 100 end
        function w:GetTop() return 600 end
        function w:SetUnit(u) self._unit = u end
        function w:SetDisplayInfo(id) self._displayID = id end
        function w:Undress() self._undressed = (self._undressed or 0) + 1 end
        function w:TryOn(arg) self._tryOnCount = (self._tryOnCount or 0) + 1; return true end
        function w:SetFacing(f) self._facingVal = f end
        function w:SetCamDistanceScale(s) self._camScale = s end
        function w:SetChecked(v) self._checked = v == true end
        function w:GetChecked() return self._checked end
        function w:Enable() end
        function w:Disable() end
        function w:SetScrollChild(ch) self._child = ch end
        function w:SetVerticalScroll(v) self._scroll = v end
        function w:GetVerticalScroll() return self._scroll end
        function w:CreateTexture() return makeWidget("Texture", nil, self) end
        function w:CreateFontString() return makeWidget("FontString", nil, self) end
        function w:RegisterEvent(ev)
            registeredEvents[ev] = true
        end
        function w:SetScript(ev, fn)
            self._scripts[ev] = fn
            if ev == "OnEvent" then table.insert(eventHandlers, { frame = self, fn = fn }) end
        end
        return w
    end

    -- Reset fresh WoW globals
    _G.ForeverTaleDB = nil
    _G.ForeverTaleCharDB = nil
    _G.ForeverTale = nil
    _G.BackdropTemplateMixin = {}
    _G.UIParent = makeWidget("Frame", "UIParent")
    _G.Minimap = makeWidget("Frame", "Minimap")
    _G.UISpecialFrames = {}
    _G.SlashCmdList = {}
    _G.DEFAULT_CHAT_FRAME = { AddMessage = function() end }
    local tooltipState = { itemByID = 0, hyperlink = 0, spellByID = 0 }
    _G.GameTooltip = {
        SetOwner = function() end, ClearLines = function() end,
        AddLine = function() end, AddDoubleLine = function() end,
        SetHyperlink = function(_, link) tooltipState.hyperlink = tooltipState.hyperlink + 1 end,
        SetItemByID = function(_, id) tooltipState.itemByID = tooltipState.itemByID + 1 end,
        SetSpellByID = function(_, id) tooltipState.spellByID = tooltipState.spellByID + 1 end,
        SetToyByItemID = function() end,
        Show = function() end, Hide = function() end,
    }
    local dressUpState = { visualCalls = 0, mountCalls = 0, undressed = 0, tryOnCalls = 0, raised = 0 }
    local mockActor = {
        Undress = function() dressUpState.undressed = dressUpState.undressed + 1 end,
        TryOn = function(_, arg) dressUpState.tryOnCalls = dressUpState.tryOnCalls + 1; return 0 end,
    }
    _G.DressUpFrame = {
        _shown = false,
        IsShown = function(s) return s._shown end,
        Show = function(s) s._shown = true end,
        Raise = function() dressUpState.raised = dressUpState.raised + 1 end,
        ModelScene = { GetPlayerActor = function() return mockActor end },
    }
    _G.DressUpFrame_Show = function(f) if f then f._shown = true end end
    _G.DressUpVisual = function() dressUpState.visualCalls = dressUpState.visualCalls + 1; _G.DressUpFrame._shown = true; return true end
    _G.DressUpMount = function() dressUpState.mountCalls = dressUpState.mountCalls + 1; _G.DressUpFrame._shown = true; return true end
    _G.ShowUIPanel = function(f) if f then f._shown = true end end
    _G.INVTYPE_HEAD = "头部"; _G.INVTYPE_SHOULDER = "肩部"; _G.INVTYPE_CHEST = "胸部"
    _G.INVTYPE_WAIST = "腰部"; _G.INVTYPE_LEGS = "腿部"
    _G.SOUNDKIT = { UI_BONUS_LOOT_ROLL_END = 1 }
    _G.PlaySound = function() end
    _G.CreateFrame = function(wType, name, parent, tmpl)
        assert(tmpl ~= "InterfaceOptionsCheckButtonTemplate", "Removed 12.0 template instantiated!")
        local w = makeWidget(wType, name, parent)
        if parent and parent.rosterOffset then warbandPanel = parent end
        if parent and parent.selectedStampID then lifePanel = parent end
        if parent and parent.progBar and parent.todoRows == nil then tradingPanel = parent end
        if parent and parent.mmFilter then wondersPanel = parent end
        if parent and parent.btnRate then dropPanel = parent end
        if type(name) == "string" and name ~= "" then _G[name] = w end
        return w
    end
    _G.GetLocale = function() return localeStr end
    _G.time = os.time
    _G.date = os.date
    _G.issecretvalue = function(v) return v == SECRET_SENTINEL end
    _G.GetBuildInfo = function() return "12.0.1", "60123", "Dec 01 2026", 120001 end
    _G.InCombatLockdown = function() return false end
    _G.IsInGuild = function() return false end
    local mockParty = {}
    _G.IsInGroup = function() return #mockParty > 0 end
    _G.IsInRaid = function() return false end
    _G.GetNumGroupMembers = function() return #mockParty end
    _G.UnitExists = function(u)
        if u == "player" then return true end
        local idx = tonumber(tostring(u):match("^party(%d+)$"))
        return idx ~= nil and mockParty[idx] ~= nil
    end
    _G.UnitIsUnit = function(a, b) return a == b end
    _G.UnitIsPlayer = function() return true end
    _G.UnitName = function(u)
        local idx = tonumber(tostring(u or ""):match("^party(%d+)$"))
        if idx and mockParty[idx] then return mockParty[idx].name, mockParty[idx].realm end
        return currentCharName, "白银之手"
    end
    _G.GetRealmName = function() return "白银之手" end
    _G.GetNormalizedRealmName = function() return "白银之手" end
    _G.UnitClass = function(u)
        local idx = tonumber(tostring(u or ""):match("^party(%d+)$"))
        if idx and mockParty[idx] then return mockParty[idx].clsName, mockParty[idx].clsFile, 1 end
        return currentClassName, currentClassFile, 2
    end
    _G.UnitRace = function() return "血精灵" end
    _G.UnitFactionGroup = function() return "Alliance" end
    _G.UnitLevel = function() return playerLevel end
    _G.GetMaxPlayerLevel = function() return 90 end
    _G.UnitXP = function() return 72000 end
    _G.UnitXPMax = function() return 100000 end
    _G.GetAverageItemLevel = function() return currentIlvl, currentIlvl - 2 end
    _G.GetMoney = function() return currentMoney end
    _G.GetRealZoneText = function() return currentZone end
    _G.GetInstanceInfo = function() return currentZone, "none" end
    _G.Screenshot = function() screenshotCount = screenshotCount + 1 end
    _G.RequestTimePlayed = function() end
    _G.IsShiftKeyDown = function() return false end
    _G.GetCursorPosition = function() return 600, 600 end
    _G.RepairAllItems = function()
        if secureHooks.RepairAllItems then secureHooks.RepairAllItems() end
    end
    _G.hooksecurefunc = function(tblOrName, fnNameOrCb, cb)
        if type(tblOrName) == "string" then
            secureHooks[tblOrName] = fnNameOrCb
        elseif type(tblOrName) == "table" then
            local orig = tblOrName[fnNameOrCb]
            tblOrName[fnNameOrCb] = function(...)
                local r = orig and orig(...)
                cb(...)
                return r
            end
        end
    end

    local pendingTimers = {}
    local function flushTimers()
        local copy = pendingTimers
        pendingTimers = {}
        for _, fn in ipairs(copy) do fn() end
    end
    _G.C_Timer = {
        After = function(delay, fn)
            if (delay or 0) >= 1.5 then
                table.insert(pendingTimers, fn)
            else
                fn()
            end
        end,
        NewTicker = function() return { Cancel = function() end } end,
    }
    _G.C_DateAndTime = {
        GetSecondsUntilWeeklyReset = function() return 3 * 86400 end,
    }
    _G.C_Map = {
        GetBestMapForUnit = function() return currentMapID end,
        GetMapInfo = function(id)
            if id == 2395 then return { mapID = 2395, name = "永歌森林", mapType = 3, parentMapID = 2274 } end
            if id == 2393 then return { mapID = 2393, name = "银月城", mapType = 3, parentMapID = 2274 } end
            if id == 2274 then return { mapID = 2274, name = "卡兹阿加", mapType = 2, parentMapID = 947 } end
            if id == 1978 then return { mapID = 1978, name = "巨龙群岛", mapType = 2, parentMapID = 947 } end
            if id == 13 then return { mapID = 13, name = "东部王国", mapType = 2, parentMapID = 947 } end
            if id == 12 then return { mapID = 12, name = "卡利姆多", mapType = 2, parentMapID = 947 } end
            return { mapID = id, name = "艾泽拉斯", mapType = 1, parentMapID = 0 }
        end,
        GetMapArtLayers = function()
            return { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } }
        end,
        GetMapArtLayerTextures = function()
            local t = {}
            for i = 1, 12 do t[i] = 500000 + i end
            return t
        end,
        GetMapChildrenInfo = function(pid)
            return {
                { mapID = 2395, name = "永歌森林", mapType = 3 },
                { mapID = 2396, name = "祖阿曼",   mapType = 3 },
            }
        end,
        GetMapRectOnMap = function(cid)
            if cid == 2395 then return 0.15, 0.45, 0.20, 0.50 end
            return 0.50, 0.80, 0.25, 0.55
        end,
        GetPlayerMapPosition = function()
            return { GetXY = function() return 0.42, 0.63 end }
        end,
    }
    _G.Enum = {
        WeeklyRewardChestThresholdType = { Activities = 1, Raid = 3, World = 6 },
        BankType = { Account = 2 },
    }
    _G.C_Bank = {
        FetchDepositedMoney = function() return 7600000000 end, -- 760k in warband bank
    }
    _G.C_AddOns = {
        IsAddOnLoaded = function(n) return n == "Blizzard_HousingDashboard" and housingLoaded end,
    }
    _G.C_HousingCatalog = {
        GetDecorTotalOwnedCount = function()
            housingCalledCount = housingCalledCount + 1
            return 164
        end,
    }
    _G.C_ChallengeMode = {
        GetOverallDungeonScore = function() return 2845 end,
        GetMapTable = function() return { 501, 502, 503, 504, 505, 506, 507, 508 } end,
        GetMapUIInfo = function(id)
            local names = {
                [501]="永歌密室", [502]="太阳之井庭院", [503]="银月尖塔", [504]="祖阿曼暗廊",
                [505]="虚空裂隙", [506]="魔导师平台", [507]="幽魂圣殿", [508]="影月墓地",
            }
            return names[id] or ("Map" .. id), id, 1800
        end,
        GetCompletionInfo = function()
            return 501, 13, 1574000, true, 2, false, 2817, 2845, true, false, 10, true, {
                { name = "老铁盾-白银之手", classID = 1, classFile = "WARRIOR" },
                { name = "月影牧光-安苏", classID = 5, classFile = "PRIEST" },
                { name = "星落冰法-白银之手", classID = 8, classFile = "MAGE" },
                { name = "橘猫德鲁伊-罗宁", classID = 11, classFile = "DRUID" },
            }
        end,
    }
    _G.C_MythicPlus = {
        GetCurrentSeason = function() return 17 end,
        GetRunHistory = function(_, _, seasonOnly)
            if not seasonOnly then return {} end
            local h = {}
            for i = 1, 44 do
                local mid = 501 + ((i - 1) % 8)
                -- Make 501 100% timed (Lucky), 507 40% timed (Curse: 2/5 timed)
                local ok = true
                if mid == 507 and i >= 23 then ok = false end
                if mid == 508 and i >= 40 then ok = false end
                table.insert(h, { mapChallengeModeID = mid, level = 12, thisWeek = i <= 8, completed = ok, runScore = 355 })
            end
            return h
        end,
        GetSeasonBestForMap = function(id)
            local scores = { [501]=372, [502]=364, [503]=358, [504]=356, [505]=351, [506]=349, [507]=348, [508]=347 }
            local lvs = { [501]=13, [502]=12, [503]=12, [504]=12, [505]=11, [506]=11, [507]=11, [508]=11 }
            return {
                level = lvs[id] or 11, durationSec = 1520, dungeonScore = scores[id] or 347,
                members = { { name = "老铁盾-白银之手", classID = 1, specID = 73 } },
            }, nil
        end,
    }
    _G.GetNumSavedInstances = function() return 2 end
    _G.GetSavedInstanceInfo = function(i)
        if i == 1 then return "虚空圣殿", 1, 300000, 16, true, false, 0, true, 20, "史诗", 8, 3 end
        return "冰冠堡垒", 2, 300000, 15, true, false, 0, true, 25, "英雄", 12, 12
    end
    _G.C_DelvesUI = {
        HasActiveDelve = function() return false end,
        GetCompanionInfoForActivePlayer = function() return 42 end,
        GetFactionForCompanion = function(id) if id == 42 then return 777 end end,
    }
    _G.UnitHonorLevel = function() return 88 end
    _G.GetPVPLifetimeStats = function() return 14280 end
    _G.GetPersonalRatedInfo = function(bracket)
        if bracket == 7 then return 1920, 1980, 1920, 64, 38 end
        if bracket == 9 then return 1650, 1650, 1650, 22, 14 end
        return 0, 0, 0, 0, 0
    end
    _G.C_WeeklyRewards = {
        GetActivities = function()
            return {
                { id = 1, type = 3, index = 1, progress = 2, threshold = 2, level = 16 },
                { id = 2, type = 3, index = 2, progress = 4, threshold = 4, level = 15 },
                { id = 3, type = 3, index = 3, progress = 3, threshold = 6, level = 0 },
                { id = 4, type = 1, index = 1, progress = 1, threshold = 1, level = 13 },
                { id = 5, type = 1, index = 2, progress = 4, threshold = 4, level = 12 },
                { id = 6, type = 1, index = 3, progress = 8, threshold = 8, level = 10 },
                { id = 7, type = 6, index = 1, progress = 2, threshold = 2, level = 11 },
                { id = 8, type = 6, index = 2, progress = 4, threshold = 4, level = 0 },
                { id = 9, type = 6, index = 3, progress = 4, threshold = 8, level = 0 },
            }
        end,
        GetExampleRewardItemHyperlinks = function(id) return "|cffa335ee|Hitem:20000" .. id .. "::::::::90|h[低保]|h|r" end,
        ClaimReward = function() end,
    }
    _G.C_Item = {
        GetDetailedItemLevelInfo = function() return 678 end,
    }
    _G.C_PerksActivities = {
        GetPerksActivitiesInfo = function()
            return {
                activities = { { completed = true, thresholdContributionAmount = 850 } },
                thresholds = { { requiredContributionAmount = 1000 } },
            }
        end,
    }
    _G.C_CurrencyInfo = {
        GetCurrencyInfo = function(id)
            if id == 2032 then return { quantity = 9185 } end
            return { quantity = 0 }
        end,
        GetCurrencyListSize = function() return 1 end,
        GetCurrencyListInfo = function()
            return { name = "鎏金纹章", quantity = 120, totalEarned = 540, maxQuantity = 630, useTotalEarnedForMaxQty = true, isHeader = false }
        end,
    }
    _G.C_MountJournal = {
        GetMountIDs = function() return { 1, 2, 3, 304, 363 } end,
        GetMountInfoByID = function(mid)
            local st = (mid == 304 or mid == 363) and 1 or 3
            return "Mount" .. mid, 10000 + mid, 134400, false, true, st, mid == 1, false, nil, false, (mid <= 3), mid, true
        end,
        GetMountInfoExtraByID = function(mid)
            return 88000 + mid, "史诗坐骑描述", "冰冠堡垒 · 巫妖王掉落", false, 402
        end,
        SummonByID = function() end,
    }
    _G.C_Item = {
        RequestLoadItemDataByID = function() end,
        GetDetailedItemLevelInfo = function() return 665 end,
        GetItemInfoInstant = function(itemOrLink)
            local id = type(itemOrLink) == "number" and itemOrLink or (tonumber(tostring(itemOrLink):match("item:(%d+)")) or 220101)
            local eqs = { "INVTYPE_HEAD", "INVTYPE_SHOULDER", "INVTYPE_CHEST", "INVTYPE_WAIST", "INVTYPE_LEGS" }
            return id, "护甲", "皮甲", eqs[((id - 1) % #eqs) + 1], 456789
        end,
        GetItemInfo = function(itemOrLink)
            return "虚空装备", "|cffa335ee|Hitem:220101::::::::90|h[虚空装备]|h|r", 4
        end,
    }
    _G.C_TransmogCollection = {
        -- Mirror REAL Retail 12.0: GetCategoryInfo(1..11) returns nil for armor categories!
        GetCategoryInfo = function(c)
            if c <= 11 then return nil end
            if c <= 20 then return "武器大类" .. c, true end
            return nil
        end,
        GetCategoryCollectedCount = function(c) return c <= 20 and 742 or 0 end,
        GetCategoryTotal = function(c) return c <= 20 and 1900 or 0 end,
        GetCategoryAppearances = function(c)
            return {
                { visualID = 1000 + c, isCollected = true, isHideVisual = false },
                { visualID = 2000 + c, isCollected = false, isHideVisual = false },
            }
        end,
        GetAllAppearanceSources = function(vid) return { 101 } end,
        GetSourceInfo = function(srcID)
            local invTypes = { 2, 4, 6, 7, 8 } -- Retail 1-indexed invType
            return {
                sourceID = srcID,
                invType = invTypes[((srcID - 1) % #invTypes) + 1],
                name = "虚空护甲部件#" .. srcID,
                itemID = 220000 + srcID,
                quality = 4,
                sourceType = 1,
            }
        end,
        GetAppearanceSourceInfo = function(srcID)
            -- Retail 11.x/12.x returns: category, visualID, canHaveIllusion, icon, isCollected, itemLink, transmogLink, sourceType
            return 1, srcID, false, 456789, (srcID < 105), "|cffa335ee|Hitem:220001::::::::90|h[虚空护甲部件#" .. srcID .. "]|h|r", "", 1
        end,
    }
    _G.C_TransmogSets = {
        GetAllSets = function()
            return {
                { setID = 9001, name = "虚空行者战甲", label = "至暗之夜 S1", description = "史诗" },
                { setID = 9002, name = "统御圣所套装", label = "暗影国度", description = "英雄" },
            }
        end,
        GetSetPrimaryAppearances = function(sid)
            return {
                { appearanceID = 101, collected = true },
                { appearanceID = 102, collected = true },
                { appearanceID = 103, collected = true },
                { appearanceID = 104, collected = true },
                { appearanceID = 105, collected = false }, -- missing 1 piece!
            }
        end,
    }
    _G.C_PetJournal = {
        GetNumPets = function() return 4, 3 end,
        GetPetInfoByIndex = function(i)
            return "pet" .. i, 100 + i, i <= 3, nil, i == 1 and 25 or 10, i == 1, false, "战宠#" .. i, 134400, i, 0, "", "", false, true, true, false, true
        end,
        GetPetStats = function() return 1500, 1500, 300, 280, 4 end,
    }
    _G.C_ToyBox = {
        GetNumLearnedDisplayedToys = function() return 618 end,
        GetNumTotalDisplayedToys = function() return 960 end,
        GetNumFilteredToys = function() return 3 end,
        GetToyFromIndex = function(i) return 50000 + i end,
        GetToyInfo = function(id) return id, "趣味玩具#" .. id, 134400, id == 50001 end,
    }
    _G.PlayerHasToy = function(id) return id <= 50002 end
    _G.DressUpItemLink = function() end
    _G.GetInventoryItemLink = function(_, slot)
        return "|cffa335ee|Hitem:2100" .. slot .. "::::::::90|h[虚空装备" .. slot .. "]|h|r"
    end
    _G.GetInventoryItemTexture = function(_, slot) return 300000 + slot end
    _G.GetInventoryItemQuality = function() return 4 end
    _G.GetItemInfo = function(link) return "虚空装备", link, 4 end
    _G.GetProfessions = function() return 1, 2 end
    _G.GetProfessionInfo = function(idx)
        return idx == 1 and "剥皮" or "制皮", 134400, idx == 1 and 82 or 68, 100
    end
    _G.GetAchievementLink = function(id) return "|cffffff00|Hachievement:" .. id .. "|h[成就]|h|r" end
    _G.ChatEdit_InsertLink = function() end
    _G.C_MajorFactions = {
        GetMajorFactionIDs = function() return { 2600, 2601 } end,
        GetMajorFactionData = function(id)
            if id == 777 then return { name = "布莱恩·铜须", renownLevel = 64 } end
            if id == 2600 then return { name = "银月议会", renownLevel = 25, expansionID = 11 } end
            return { name = "阿曼尼盟约", renownLevel = 21, expansionID = 11 }
        end,
        GetRenownLevels = function() local t = {}; for i = 1, 25 do t[i] = { level = i } end; return t end,
        GetRenownRewardsForLevel = function(_, lv) return { { name = "名望" .. lv .. "奖励坐骑" } } end,
        HasMaximumRenown = function(id) return id == 2600 end,
    }
    -- Only 18 exalted rows are visible. The account has earned 80 and is at 84/90.
    _G.C_Reputation = {
        GetNumFactions = function() return 18 end,
        GetFactionDataByIndex = function(i)
            if i <= 18 then return { factionID = i, reaction = 8, isHeader = false } end
        end,
    }
    _G.GetStatisticsCategoryList = function() return { 140, 122, 141, 133, 14807, 15062 } end
    _G.GetStatistic = function(id)
        if id == 12865 then return "84 / 90" end
        if id == 98 then return "4,820" end
        if id == 60 then return "1,346" end
        if id == 108 then return "842" end
        if id == 353 then return "1,248" end
        if id == 328 then return "450,120|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t 50|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t" end
        if id == 334 then return "2,850,000|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t" end
        if id == 114 then return "142" end
        if id == 115 then return "18" end
        if id == 4688 then return "27" end -- 25H Lich King
        if id == 4686 then return "9" end  -- 10N Lich King (must NOT count for Invincible!)
        if id == 839 then return "312" end -- Battlegrounds won
        return "0"
    end
    local equippedTitle = 1
    _G.GetNumTitles = function() return 3 end
    _G.IsTitleKnown = function(i) return i <= 2 end
    _G.GetTitleName = function(i) return i == 1 and "大领主 %s" or "%s，艾泽拉斯的勇士" end
    _G.GetCurrentTitle = function() return equippedTitle end
    _G.SetCurrentTitle = function(id) equippedTitle = id end

    _G.GetTotalAchievementPoints = function() return 24580 end
    _G.GetCategoryNumAchievements = function(catID)
        if catID == 97 then return 2, 1 end
        if catID == 81 then return 2, 2 end
        if catID == 15234 then return 1, 1 end
        if catID == 140 then return 2, 0 end
        if catID == 122 then return 2, 0 end
        if catID == 141 then return 1, 0 end
        if catID == 133 then return 1, 0 end
        if catID == 15062 then return 2, 0 end
        return 100, 72
    end
    _G.GetCategoryList = function() return { 97, 81, 15234 } end
    _G.GetCategoryInfo = function(cid)
        if cid == 97 then return "探索", -1 end
        if cid == 81 then return "光辉事迹", -1 end
        if cid == 15234 then return "绝版", -1 end
        if cid == 140 then return "财富", 130 end
        if cid == 122 then return "死亡", -1 end
        if cid == 141 then return "战斗", 130 end
        if cid == 133 then return "任务", 130 end
        if cid == 14807 then return "地下城与团队副本", -1 end
        if cid == 15062 then return "巫妖王之怒团队副本", 14807 end
        return "综合", -1
    end
    _G.GetAchievementInfo = function(catOrId, idx)
        if not idx and (catOrId == 12864 or catOrId == 12865) then
            local goal = catOrId == 12864 and 80 or 90
            local label = localeStr == "zhCN" and "个声望崇拜" or " Exalted Reputations"
            return catOrId, goal .. label, 10, goal == 80
        end
        if catOrId == 97 then
            if idx == 1 then return 9001, "探索永歌森林", 10, false, 0, 0, 0, "探索全部区域", 0, 236681 end
            if idx == 2 then return 9002, "探索祖阿曼", 10, true, 11, 20, 26, "已探索", 0, 236681 end
        elseif catOrId == 81 then
            if idx == 1 then return 81001, "引领潮流：虚空之喉", 0, true, 11, 15, 26, "在下一团队副本开放前击败英雄难度首领", 0, 236681 end
            if idx == 2 then return 81002, "至暗之夜钥石大师：第一赛季", 0, true, 10, 28, 26, "大秘境评分达到 2000", 0, 236681 end
        elseif catOrId == 15234 then
            if idx == 1 then return 82001, "老兵纪念", 0, true, 5, 1, 20, "绝版纪念成就", 0, 236681 end
        elseif catOrId == 140 then
            if idx == 1 then return 328, "累计拾取的金币", 0, false end
            if idx == 2 then return 334, "曾经拥有过的最多金币", 0, false end
        elseif catOrId == 122 then
            if idx == 1 then return 114, "坠落死亡次数", 0, false end
            if idx == 2 then return 115, "溺水死亡次数", 0, false end
        elseif catOrId == 141 then
            if idx == 1 then return 839, "战场获胜次数", 0, false end
        elseif catOrId == 133 then
            if idx == 1 then return 98, "完成的任务总数", 0, false end
        elseif catOrId == 15062 then
            if idx == 1 then return 4688, "巫妖王击杀次数（英雄25人）", 0, false end
            if idx == 2 then return 4686, "巫妖王击杀次数（普通10人）", 0, false end
        end
        if idx == 1 then return 9001, "探索永歌森林", 10, false, 0, 0, 0, "探索", 0, 236681 end
        if idx == 2 then return 9002, "探索祖阿曼", 10, true, 11, 20, 26, "探索", 0, 236681 end
        if catOrId == 40001 then return 40001, "钥石传奇：至暗之夜 S1", 20, false, 0, 0, 0, "3000分", 0, 236681 end
        return nil
    end
    _G.GetAchievementNumCriteria = function(achID)
        if achID == 12864 or achID == 12865 then return 0 end
        return achID == 9001 and 2 or 1
    end
    _G.GetAchievementCriteriaInfo = function(achID, ci)
        if achID == 12864 or achID == 12865 then return nil end
        if achID == 9001 and ci == 1 then return "永歌林地", 0, true, 1, 1 end
        if achID == 9001 and ci == 2 then return "日怒塔", 0, false, 0, 1 end
        return "评分", 0, false, 2845, 3000
    end
    _G.C_PvP = { IsWarModeDesired = function() return true end }
    _G.Settings = {
        RegisterCanvasLayoutCategory = function(panel, name) return { ID = name, panel = panel } end,
        RegisterAddOnCategory = function() end,
        OpenToCategory = function() end,
    }

    -- Load every Lua file in exact TOC order passing ("ForeverTale", sharedAT)
    local sharedAT = {}
    for _, fn in ipairs(luaFiles) do
        local chunk, err = loadfile(ADDON_DIR .. "/" .. fn)
        assert(chunk, "Load error in " .. fn .. ": " .. tostring(err))
        chunk("ForeverTale", sharedAT)
    end
    local AT = _G.ForeverTale
    assert(AT == sharedAT, "Global ForeverTale table mismatch")

    local function fire(ev, ...)
        for _, h in ipairs(eventHandlers) do
            h.fn(h.frame, ev, ...)
        end
    end

    -- Fire PLAYER_LOGIN
    fire("PLAYER_LOGIN")
    assert(AT.state.initialized == true, "Failed to initialize on PLAYER_LOGIN")
    assert(housingCalledCount == 0, "CRITICAL 12.0 BUG: C_HousingCatalog was called on PLAYER_LOGIN!")

    fire("PLAYER_ENTERING_WORLD", true, false)
    assert(AT.char.collections.mountsTotal == 0, "login performed a full collections scan")
    AT.EnsureJournalData()
    -- Verify L1 day-1 state
    assert(AT.FormatGoldCompact(0) == "0g" and AT.FormatSignedGoldCompact(0) == "0g", "Zero gold formatting failed")
    assert(AT.char.season.score == 2845, "Expected M+ score 2845")
    assert(AT.char.vault.unlockedCount == 7 or AT.char.vault.unlockedCount == 6, "Unexpected vault count: " .. tostring(AT.char.vault.unlockedCount))
    assert(AT.char.vault.perks.points == 850, "Expected Traveler's Log 850")
    assert(AT.char.vault.tender == 9185, "Expected Trader's Tender 9185")
    do
        local original = C_PerksActivities.GetPerksActivitiesInfo
        local info = { activePerksMonth = 32, thresholds = {{requiredContributionAmount=1000}},
            activities = {
                {completed=true, thresholdContributionAmount=800, contributionAmount=1},
                {completed=false, thresholdContributionAmount=250},
            } }
        C_PerksActivities.GetPerksActivitiesInfo = function() return info end
        fire("PERKS_ACTIVITIES_UPDATED")
        assert(AT.char.vault.perks.points == 800)
        local tp = AT.Vault.GetTradingPostTasks()
        assert(tp.remaining == 200 and tp.todo[1].points == 250 and #tp.done == 1)
        info.activities[2].completed = true
        fire("PERKS_ACTIVITY_COMPLETED", 42)
        assert(AT.char.vault.perks.points == 1000 and AT.char.vault.tender == 9185)
        tp = AT.Vault.GetTradingPostTasks()
        assert(tp.remaining == 0 and #tp.done == 2 and #tp.todo == 0)
        info.activities = {}
        assert(AT.Vault.GetTradingPostTasks().points == 1000)
        info.activePerksMonth = 33
        assert(not AT.Vault.GetTradingPostTasks().known)
        info.thresholds = {{requiredContributionAmount=750}}
        info.activities = {{completed=false, thresholdContributionAmount=150}}
        tp = AT.Vault.GetTradingPostTasks()
        assert(tp.known and tp.points == 0 and tp.remaining == 750)
        C_PerksActivities.GetPerksActivitiesInfo = original
        AT.Vault.RefreshL1()
    end
    assert(AT.char.collections.mounts == 3, "Expected 3 owned mounts")
    assert(AT.char.collections.housing == nil, "Housing must remain nil before Blizzard_HousingDashboard loads")

    -- Verify Day-1 Cold-Start Honesty
    local seriesDay1, chartModeDay1 = AT.Season.GetChartSeries(AT.char)
    assert(chartModeDay1 == "maps" and #seriesDay1 == 8, "Day-1 chart must honestly show 8-dungeon L1 distribution")
    local buddiesDay1, isL1Day1 = AT.Season.GetPremadeSynergy(AT.char, 5)
    assert(isL1Day1 == true and #buddiesDay1 >= 1, "Day-1 premade must fall back cleanly to L1 GetSeasonBestForMap")

    -- Verify Safe 12.0 Housing Deferred Probe ONLY after Blizzard_HousingDashboard loads
    housingLoaded = true
    fire("ADDON_LOADED", "Blizzard_HousingDashboard")
    assert(housingCalledCount == 1 and AT.char.collections.housing == 164, "Safe deferred housing probe failed")

    do
        local c = AT.char
        assert(c.season.runsTotal == 44 and c.season.delves.companionLevel == 64)
        local getFaction = C_MajorFactions.GetMajorFactionData
        C_MajorFactions.GetMajorFactionData = function(id)
            local d = getFaction(id)
            if id == 777 then d.renownLevel = 65 end
            if id == 2601 then d.maxLevel, d.renownLevel = 40, 22 end
            return d
        end
        fire("MAJOR_FACTION_RENOWN_LEVEL_CHANGED", 2601, 22, 21)
        assert(c.season.delves.companionLevel == 65 and c.life.renown[2].maxLevel == 40 and c.life.renown[2].level == 22)
        C_MajorFactions.GetMajorFactionData = getFaction
        fire("HOUSING_STORAGE_UPDATED")
        assert(housingCalledCount == 2)
        local bank = C_Bank.FetchDepositedMoney
        C_Bank.FetchDepositedMoney = function() return 0 end
        fire("ACCOUNT_MONEY")
        assert(AT.root.warband.bankGold == 0)
        C_Bank.FetchDepositedMoney = bank
        local money, before = GetMoney, c.gold.current
        GetMoney = function() return nil end
        fire("PLAYER_MONEY")
        AT.RefreshBasicMeta()
        assert(c.gold.current == before and AT.state.lastMoney == before)
        GetMoney = money
        local pets, toys = C_PetJournal.GetNumPets, C_ToyBox.GetNumLearnedDisplayedToys
        C_PetJournal.GetNumPets = function() return 4, nil end
        C_ToyBox.GetNumLearnedDisplayedToys = function() end
        fire("PET_JOURNAL_LIST_UPDATE")
        fire("TOYS_UPDATED")
        assert(c.collections.pets == 3 and c.collections.toys == 618)
        C_PetJournal.GetNumPets, C_ToyBox.GetNumLearnedDisplayedToys = pets, toys
        local rated = GetPersonalRatedInfo
        GetPersonalRatedInfo = function() return 1653, 1800, 1660, 10, 6 end
        fire("PVP_RATED_STATS_UPDATE")
        assert(c.season.pvp.brackets.shuffle.rating == 1653)
        GetPersonalRatedInfo = rated
        local hist, best = C_MythicPlus.GetRunHistory, C_MythicPlus.GetSeasonBestForMap
        C_MythicPlus.GetRunHistory = function() return {} end
        C_MythicPlus.GetSeasonBestForMap = function() end
        fire("CHALLENGE_MODE_MAPS_UPDATE")
        assert(c.season.runsTotal == 44 and c.season.maps[501].bestLevel == 13)
        C_MythicPlus.GetRunHistory, C_MythicPlus.GetSeasonBestForMap = hist, best
        local link, professions = GetInventoryItemLink, GetProfessions
        GetInventoryItemID = function(_, slot) if slot == 1 then return 21001 end end
        GetInventoryItemLink = function(_, slot) if slot ~= 1 then return link("player",slot) end end
        GetProfessions = function() return nil, 2 end
        local prior = c.armory.slots
        assert(not AT.OutfitStudio.CaptureSnapshot("pending", true))
        assert(c.armory.slots == prior and c.armory.professions[1].name == "制皮")
        GetInventoryItemLink, GetProfessions = link, professions
        fire("ITEM_DATA_LOAD_RESULT", 21001, true)
        assert(c.armory.slots ~= prior and c.armory.slots[1].itemID == 21001)
        GetInventoryItemID = nil
    end

    -- Verify 12.0 Secret Values Safety
    assert(AT.IsSafeValue(SECRET_SENTINEL) == false, "Secret sentinel not detected")
    assert(AT.SafeString(SECRET_SENTINEL, "safe") == "safe", "SafeString did not guard secret value")
    assert(AT.SafeNumber(SECRET_SENTINEL, 42) == 42, "SafeNumber did not guard secret value")
    fire("ENCOUNTER_START", SECRET_SENTINEL, SECRET_SENTINEL, 16)
    fire("ENCOUNTER_END", SECRET_SENTINEL, SECRET_SENTINEL, 16, 20, SECRET_SENTINEL)

    -- Verify L2 -> L3 M+ Premade Synergy Unlock (>= 5 runs together)
    AT.SetSetting("autoScreenshot", true)
    local oldCompletion = C_ChallengeMode.GetCompletionInfo
    C_ChallengeMode.GetCompletionInfo = nil
    C_ChallengeMode.GetChallengeCompletionInfo = function()
        local _,_,_,_,_,_,_,_,_,_,_,_,members = oldCompletion()
        return {mapChallengeModeID=501, level=13, time=1574000, onTime=true,
            keystoneUpgradeLevels=2, practiceRun=false, oldOverallDungeonScore=2817,
            newOverallDungeonScore=2845, isMapRecord=true, members=members}
    end
    fire("CHALLENGE_MODE_COMPLETED")
    local latest = AT.char.season.runLog[1]
    assert(latest.durationSec == 1574 and latest.scoreGain == 28 and #latest.party == 4)
    C_ChallengeMode.GetCompletionInfo, C_ChallengeMode.GetChallengeCompletionInfo = oldCompletion, nil
    for _ = 1, 5 do
        fire("CHALLENGE_MODE_COMPLETED")
    end
    local buddiesL3, isL1After = AT.Season.GetPremadeSynergy(AT.char, 5)
    assert(isL1After == false and buddiesL3[1].runs == 6, "L2 premade accumulation failed")
    assert(buddiesL3[1].winGain ~= nil and buddiesL3[1].winGain > 0, "L3 premade win-rate gain failed")

    -- Verify L3 Lucky/Curse & Upgrade Suggestions
    local lucky, curse = AT.Season.GetLuckyAndCurse(AT.char)
    assert(lucky and lucky.mapID == 501, "Expected 501 as Lucky Map")
    assert(curse and curse.mapID == 507, "Expected 507 as Curse Map")
    local ups = AT.Season.GetUpgradeSuggestions(AT.char)
    assert(#ups == 2 and ups[1].mapID == 508, "Expected lowest-score map 508 as top upgrade suggestion")

    -- Verify L2 Raid Progression Resilience (4 wipes -> first kill)
    for _ = 1, 4 do
        fire("ENCOUNTER_START", 3003, "虚空领主", 16)
        fire("ENCOUNTER_END", 3003, "虚空领主", 16, 20, 0)
    end
    fire("ENCOUNTER_START", 3003, "虚空领主", 16)
    fire("ENCOUNTER_END", 3003, "虚空领主", 16, 20, 1)
    local hardest = AT.Season.GetHardestBosses(AT.char, 1)
    assert(#hardest == 1 and hardest[1].wipesBeforeFirstKill == 4 and hardest[1].kills == 1, "Raid wipe resilience failed")

    -- Verify L2 Vault Claim Objective Hook (both Item Claim & Token Fallback) + L3 Pick Rate
    C_WeeklyRewards.ClaimReward(4)
    currentIlvl = 668
    fire("CHAT_MSG_LOOT", "你获得了物品：|cffa335ee|Hitem:221001::::::::90|h[虚空织光护肩]|h|r。")
    flushTimers() -- Must be safe no-op since item claim already finalized!
    -- Now simulate a second week picking Merit Tokens (no item loot -> 2.5s fallback fires)
    C_WeeklyRewards.ClaimReward(99)
    flushTimers()
    local vs = AT.Vault.GetVaultStats(AT.char)
    assert(vs.totalWeeks == 2 and vs.itemWeeks == 1 and vs.tokenWeeks == 1 and vs.avgIlvlDelta == 3 and vs.pickRate == 50,
        "Objective Vault claim hook failed: " .. tostring(vs.itemWeeks) .. "/" .. tostring(vs.totalWeeks))

    -- Verify L2 Scene-Attributed Cashflow & L3 Burn Rate
    fire("AUCTION_HOUSE_SHOW")
    currentMoney = currentMoney + 5100000000 -- +510k g
    fire("PLAYER_MONEY")
    fire("AUCTION_HOUSE_CLOSED")
    RepairAllItems()
    currentMoney = currentMoney - 18000000 -- -1,800g repair
    fire("PLAYER_MONEY")
    local cf = AT.Vault.GetCashflowStats(AT.char)
    assert(AT.char.gold.income.auction == 5100000000, "Auction income attribution failed")
    assert(AT.char.gold.expense.repairConsumables == 18000000, "Repair expense attribution failed")
    assert(cf.burnRateCopperPerHour ~= nil and cf.burnRateCopperPerHour > 0, "L3 burn rate calculation failed")

    -- Verify L2/L3 Cross-Warband Grudge Tracker (Boss kill + Mount drop -> Won + Avg attempts)
    fire("ENCOUNTER_START", 1106, "巫妖王", 6)
    fire("ENCOUNTER_END", 1106, "巫妖王", 6, 25, 1)
    fire("NEW_MOUNT_ADDED", 363)
    local gs = AT.Grudge.GetSummary()
    assert(gs.wonCount == 1 and gs.avgAttemptsToWin == 28, "27 previous kills + one new attempt expected: got " .. tostring(gs.avgAttemptsToWin))

    -- Verify Capital City Filter & 24h Heatmap
    currentMapID = 2393; currentZone = "银月城" -- Midnight capital -> MUST be excluded from wilderness zones
    AT.Life.OnHeartbeat(30)
    assert(AT.char.life.zones["银月城"] == nil, "Capital city Silvermoon (2393) leaked into wilderness footprints!")
    currentMapID = 2395; currentZone = "永歌森林"
    AT.Life.OnHeartbeat(30)
    assert(AT.char.life.zones["永歌森林"] == 30, "Wilderness zone footprint failed")
    local ze = AT.Life.GetCurrentZoneExploration(AT.char)
    assert(ze and ze.cur == 1 and ze.max == 2 and ze.missing[1] == "日怒塔", "Current-zone exploration radar failed")
    assert(AT.Life.PinAchievement(40001) == true, "Pin achievement failed")

    -- Verify Weekly Snapshot progression unlock when >= 2 weeks accumulated
    table.insert(AT.char.season.weeklySnapshots, 1, { weekKey = "2026-W47", ts = os.time() - 7 * 86400, score = 2410, ilvl = 658, gold = 12000000000, vaultUnlocked = 6 })
    local seriesW2, chartModeW2 = AT.Season.GetChartSeries(AT.char)
    assert(chartModeW2 == "weekly" and #seriesW2 == 2, "Weekly progression chart did not unlock at >= 2 weeks")

    -- Verify Warband Multi-Alt Roster + L3 Superlatives
    AT.root.characters["逐风箭影-白银之手"] = {
        charKey = "逐风箭影-白银之手",
        meta = { name = "逐风箭影", realm = "白银之手", className = "猎人", classFile = "HUNTER", level = 90, ilvl = 654, playedTotal = 1234800, lastLoginAt = os.time() - 3600 },
        season = { score = 2210 },
        vault = { weekKey = AT.WeekKey(), unlockedCount = 4, slots = { raid = {}, mplus = { { unlocked = true }, { unlocked = true } }, world = { { unlocked = true }, { unlocked = true } } } },
        gold = { current = 4100000000 },
    }
    AT.root.grudge.perCharRuns["逐风箭影-白银之手"] = 112
    local wb = AT.Warband.GetSuperlatives()
    assert(wb.charCount == 2 and wb.topPusher.name == "陌上星痕" and wb.topFarmer.name == "逐风箭影", "Warband L3 superlatives failed")
    assert(wb.totalGold > 20000000000, "Warband combined gold calculation failed")

    -- Full UI, Accordion Sub-Views & 16-Drilldown Render Stress Test
    assert(_G.SLASH_FOREVERTALE1 == "/ft" and _G.SLASH_FOREVERTALE2 == "/forevertale" and _G.SLASH_FOREVERTALE3 == "/at", "Slash commands /ft, /forevertale, /at mismatch!")
    SlashCmdList["FOREVERTALE"]("")
    for _, nav in ipairs(AT.UI.NAV_ITEMS) do
        AT.UI.SelectTab(nav.key)
        if nav.subs then
            for _, sub in ipairs(nav.subs) do
                if sub.drill then
                    AT.UI.OpenDrilldown(sub.drill, sub.drillParams)
                    AT.UI.CloseDrilldown()
                else
                    AT.UI.SelectTab(nav.key, sub.key)
                end
            end
        end
    end

    -- Verify v0.4.0 Living 3D Systems!
    -- A. 3D Transmog Studio + Saved Outfits + Season Gear Time Mirror
    local headItems = AT.OutfitStudio.GetSlotItems(1, "", "all")
    assert(#headItems >= 2, "3D Studio head slot items scan failed")
    local setTemplates = AT.OutfitStudio.GetSetTemplates()
    assert(#setTemplates >= 2, "3D Studio set templates failed")
    local resolvedSet = AT.OutfitStudio.ResolveSetSlots(9001)
    local resCnt = 0
    for _ in pairs(resolvedSet) do resCnt = resCnt + 1 end
    assert(resCnt >= 4, "3D Studio ResolveSetSlots(9001) failed: got " .. tostring(resCnt))
    local wornOutfit = AT.OutfitStudio.GetCurrentWornOutfit()
    local savedOut = AT.OutfitStudio.SaveOutfit("至暗之夜圣光套", wornOutfit)
    assert(savedOut and #AT.OutfitStudio.GetSavedOutfits() == 1, "Saved Outfits CRUD failed")
    currentIlvl = 678
    local snap2 = AT.OutfitStudio.MaybeAutoSnapshot("装等跃升")
    local snaps = AT.OutfitStudio.GetSnapshots(AT.char)
    assert(#snaps >= 2 and snap2 ~= nil, "Season Gear Time Mirror auto-snapshot on +5 ilvl jump failed")

    -- B. 30-Line 5-Tier Wax-Seal Book (150 max stars) + 3D Cover Equip
    local stSum = AT.Stamps.GetSummary(AT.char)
    assert(stSum.totalLines == 30 and stSum.maxStars == 150 and stSum.earnedStars > 0,
        "Wax-Seal Book 30-line 150-star summary failed: " .. tostring(stSum.earnedStars))
    local okEq = AT.Stamps.ToggleEquip("mplus_score")
    assert(okEq == true and AT.Stamps.IsEquipped(AT.char, "mplus_score"), "Wax-Seal cover equip failed")
    local dailyStory = AT.Stamps.BuildDailyStory(AT.char)
    assert(type(dailyStory) == "string" and #dailyStory > 20, "Auto-narrated Hero Codex story failed")

    -- C. Cross-Warband Companions & Old Friend Reunion (>= 6h gap!)
    mockParty = { { name = "星落冰法", realm = "安苏", clsName = "法师", clsFile = "MAGE" } }
    fire("GROUP_ROSTER_UPDATE")
    assert(AT.Companions.GetCount() == 1, "Companion initial capture failed")
    local allyKey = "星落冰法-安苏"
    AT.root.companions[allyKey].lastTogetherTs = os.time() - 8 * 3600 -- 8 hours ago
    AT.root.companions[allyKey].lastMyChar = "逐风箭影"
    mockParty = {}
    fire("GROUP_ROSTER_UPDATE") -- leave group -> clears sessionSeen
    mockParty = { { name = "星落冰法", realm = "安苏", clsName = "法师", clsFile = "MAGE" } }
    fire("GROUP_ROSTER_UPDATE") -- rejoin 8h later -> triggers cross-alt reunion!
    assert(AT.root.companions[allyKey].reunionCount == 1 and AT.root.companions[allyKey].runs == 2,
        "Cross-Warband Old Friend Reunion trigger failed")
    AT.Companions.SetNote(allyKey, "神仙冰法")
    assert(AT.root.companions[allyKey].note == "神仙冰法", "Companion note save failed")

    -- D. Zoomable Native Retail Atlas & Outdoor Death Coords
    fire("PLAYER_DEAD")
    local deathList = AT.RetailAtlas.GetDeathsForZone(2395, "永歌森林", AT.char)
    assert(#deathList >= 1 and deathList[1].x > 0.4, "Outdoor death coordinate recording failed")
    local tiles = AT.RetailAtlas.GetMapTiles(2274)
    assert(tiles and #tiles.textures == 12, "Retail C_Map art tiles fetch failed")
    local atlasZones = AT.RetailAtlas.GetZonesForMap(2274, AT.char)
    assert(#atlasZones == 2, "Retail Atlas child zone rects failed")

    -- E. Mount Museum 3D displayID check
    local mb = AT.Grudge.GetMountBreakdown(true)
    assert(mb.owned == 3 and mb.total == 5 and mb.items[1].displayID > 88000, "Mount breakdown + 3D displayID failed")

    -- F. Changelog & /at audit
    AT.Changelog.ShowWhatsNew()
    AT.Changelog.ShowHistory()
    local auditReport = AT.Audit.ShowModal()
    assert(type(auditReport) == "string" and auditReport:find("ForeverTale Retail Client Audit", 1, true), "/at audit report failed")
    local tb = AT.Grudge.GetTransmogBreakdown(true)
    assert(#tb.nearSets == 2 and #tb.armor == 11 and #tb.weapons == 9, "Transmog armor(1..11 nil GetCategoryInfo) & weapon breakdown failed")
    assert(tb.totalCollected == AT.char.collections.transmog, "Transmog Level-2 total must match Level-1 total exactly!")
    local tSlots = AT.Grudge.GetSetSlotDetails(9001)
    assert(#tSlots == 5 and tSlots[1].collected == false and tSlots[1].icon == 456789 and tSlots[1].itemID > 0 and tSlots[1].slotName ~= "部件 #1",
        "Transmog Level-3 GetSetSlotDetails (GetItemInfoInstant + GetSourceInfo + icon) failed")
    -- Verify Dressing Room full-set preview + Mount 3D preview + Fallback ItemTooltip!
    AT.Grudge.PreviewSetInDressingRoom(9001)
    assert(dressUpState.undressed >= 1 and dressUpState.tryOnCalls >= 5 and dressUpState.raised >= 1,
        "Dressing Room full-set TryOn + Raise failed")
    AT.UI.PreviewMount(363)
    assert(dressUpState.mountCalls == 1, "Dressing Room Mount 3D preview failed")
    AT.UI.ShowItemTooltip(_G.UIParent, "", 220105, { { "test", 1, 1, 1 } })
    assert(tooltipState.itemByID >= 1, "Fallback GameTooltip:SetItemByID failed")
    assert(_G.ForeverTaleMainFrame:GetFrameStrata() == "MEDIUM", "Main frame strata must be MEDIUM so DressUpFrame opens in front!")
    assert(AT.TruncateUTF8("塞塔里斯神庙极速冲层", 5) == "塞塔里斯神...", "UTF-8 truncation failed")
    assert(AT.TruncateUTF8("短名", 5) == "短名", "UTF-8 short string no-op failed")
    local pb = AT.Grudge.GetPetBreakdown(true)
    assert(pb.totalOwned == 3 and pb.maxLevel25 == 1 and pb.rareBlue == 3, "Pet breakdown failed")

    AT.UI.OpenDrilldown("mounts")
    AT.UI.OpenDrilldown("transmog")
    AT.UI.OpenDrilldown("pets")
    AT.UI.OpenDrilldown("toys")
    do
        local original = C_PerksActivities
        local info = { activePerksMonth = 70, activities = {} }
        for i = 1, 9 do info.activities[i] = { ID=i, activityName="活动"..i, completed=true, thresholdContributionAmount=0 } end
        info.activities[10] = {ID=10, activityName="待办", completed=false}
        C_PerksActivities = {
            GetPerksActivitiesInfo = function() return info end,
            GetPerksActivityInfo = function(id) return { ID=id, thresholdContributionAmount=id == 1 and 200 or 100 } end,
        }
        AT.UI.OpenDrilldown("tradingpost")
        assert(tradingPanel and tradingPanel.doneRows)
        tradingPanel:Refresh(AT.char)
        assert(AT.char.vault.perks.points == 1000 and tradingPanel.todoRows[1].pts:GetText() == "+100")
        for i=1,9 do assert(tradingPanel.doneRows[i].pts:GetText() == (i == 1 and "+200" or "+100")) end
        C_PerksActivities.GetPerksActivityInfo = nil
        tradingPanel:Refresh(AT.char)
        assert(tradingPanel.doneRows[1].pts:GetText() == "+200")
        info.activePerksMonth = 71
        info.activities[10].thresholdContributionAmount = 100
        tradingPanel:Refresh(AT.char)
        assert(not AT.char.vault.perks.known and tradingPanel.doneRows[1].pts:GetText() == "待同步")
        C_PerksActivities = original
        AT.Vault.RefreshL1()
    end
    AT.UI.OpenDrilldown("grudge_detail", { target = AT.root.grudge.targets[1] })
    AT.UI.OpenDrilldown("explore_achieve", { _init = true, mode = "near_all" })
    AT.UI.OpenDrilldown("explore_achieve", { _init = true, mode = "maps_near" })
    AT.UI.OpenDrilldown("warband_inspect", { charKey = AT.charKey })
    AT.UI.OpenDrilldown("season_dungeon", { mapID = 501 })
    AT.UI.OpenDrilldown("season_buddy", { name = "老铁盾-白银之手" })
    AT.UI.OpenDrilldown("season_boss", { boss = hardest[1] })
    AT.UI.OpenDrilldown("gold_ledger", { _init = true, mode = "all" })
    AT.UI.OpenDrilldown("gold_ledger", { _init = true, mode = "wealth" })
    AT.UI.OpenDrilldown("life_renown", { renown = AT.char.life.renown[2] })
    AT.UI.OpenDrilldown("life_timeline")
    AT.UI.OpenDrilldown("life_stats", { _init = true, subMode = "deaths" })
    AT.UI.OpenDrilldown("life_stats", { _init = true, subMode = "combat" })
    AT.UI.OpenDrilldown("life_stats", { _init = true, subMode = "wealth" })
    AT.UI.OpenDrilldown("explore_honors", { _init = true, subMode = "seasonal" })
    AT.UI.OpenDrilldown("explore_honors", { _init = true, subMode = "feats" })
    AT.UI.OpenDrilldown("explore_honors", { _init = true, subMode = "legacy" })
    AT.UI.OpenDrilldown("explore_honors", { _init = true, subMode = "titles" })
    AT.UI.CloseDrilldown()

    -- Verify ALL 4 Day-1 Blizzard Historical Treasure Engines!
    -- 1. Safe Blizzard gold texture parser (450,120g 50s -> 4,501,205,000 copper, zero texture digit corruption!)
    local parsedGold = AT.ParseBlizzardStatValue("450,120|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t 50|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t")
    assert(parsedGold and parsedGold.kind == "gold" and parsedGold.value == 4501205000, "Blizzard inline gold stat parser failed")
    -- 2. Official historical raid boss kills for Invincible (25H = 27 ONLY, excluding 10N = 9!)
    local invTarget = AT.root.grudge.targets[1]
    AT.Grudge.SyncOfficialBossKills()
    local invEff = AT.Grudge.GetEffectiveAttempts(invTarget)
    assert(invEff.officialTotal == 27 and invEff.total >= 27, "Day-1 official 25H Lich King kill sync failed: got " .. tostring(invEff.officialTotal))
    -- 3. Lifetime Wealth + Deaths + Combat + World Encyclopedia
    local lStats = AT.Life.GetLifetimeChronicleStats(true)
    assert(#lStats.wealth == 2 and #lStats.deaths == 2 and #lStats.combat == 1 and #lStats.world == 1
        and lStats.peakGold and lStats.peakGold.value == 28500000000,
        "Day-1 Lifetime Encyclopedia stats failed")
    -- 4. Honor Wall (AOTC / KSM / Feats / Legacy) + Title Closet Equip
    local hWall = AT.Life.GetHonorWall(true)
    assert(#hWall.seasonal == 2 and #hWall.feats == 2 and #hWall.legacy == 1, "Honor Wall (AOTC/KSM/Feats/Legacy) failed")
    local tCloset = AT.Life.GetEarnedTitles()
    assert(tCloset.total == 2 and tCloset.items[1].active == true, "Earned Titles Closet failed")
    AT.Life.EquipTitle(2)
    assert(equippedTitle == 2, "EquipTitle failed")

    -- Verify Zero-Relog 16-Slot Alt Equipment & Professions Snapshot (with real icons & itemIDs!)
    local insp = AT.Warband.GetCharacterInspection(AT.charKey)
    assert(insp and #insp.slots == 16 and insp.slots[1].equipped and insp.slots[1].icon == 300001 and insp.slots[1].itemID > 0
        and #insp.professions == 2 and insp.professions[1].name == "剥皮" and insp.professions[1].icon == 134400,
        "Zero-relog Warband gear/profession icons & snapshot failed")

    SlashCmdList["FOREVERTALE"]("season")
    SlashCmdList["FOREVERTALE"]("allies")
    SlashCmdList["FOREVERTALE"]("vault")
    SlashCmdList["FOREVERTALE"]("studio")
    SlashCmdList["FOREVERTALE"]("museum")
    SlashCmdList["FOREVERTALE"]("mirror")
    SlashCmdList["FOREVERTALE"]("snap 手动测试")
    SlashCmdList["FOREVERTALE"]("stamps")
    do
        local view = assert(lifePanel)
        view.catBtns.explore._scripts.OnClick()
        local exalted
        for _, tile in ipairs(view.sealTiles) do
            if tile:IsShown() and tile._ev.id == "exalted_rep" then exalted = tile; break end
        end
        assert(exalted, "exalted reputation stamp missing from exploration")
        exalted._scripts.OnClick(exalted, "LeftButton")
        assert(exalted._ev.value == 84 and exalted._ev.tier == 4 and exalted._ev.currentTitle == "外交宗师",
            "exalted stamp expected 84/90 from the achievement, got " .. tostring(exalted._ev.value))
        assert(exalted.val:GetText() == "84 阵营" and view.dosSub:GetText():find("84 阵营", 1, true))
        assert(view.dosName:GetText():find("外交宗师", 1, true) and view.ladderRows[4].req:GetText():find("已达成"))
    end
    SlashCmdList["FOREVERTALE"]("atlas")
    SlashCmdList["FOREVERTALE"]("grudge add 星光云端翔龙")
    SlashCmdList["FOREVERTALE"]("grudge")
    SlashCmdList["FOREVERTALE"]("life")
    assert(lifePanel.lifeStrip.right:GetText():match("%d+") == "84", "life view disagrees with the exalted stamp")
    SlashCmdList["FOREVERTALE"]("explore")
    SlashCmdList["FOREVERTALE"]("warband")
    SlashCmdList["FOREVERTALE"]("changelog")
    SlashCmdList["FOREVERTALE"]("audit")
    SlashCmdList["FOREVERTALE"]("note 今晚终于限时 +13！")
    SlashCmdList["FOREVERTALE"]("card")
    SlashCmdList["FOREVERTALE"]("card career")
    AT.UI.ShowNotePopup()
    AT.UI.ShowGrudgePopup()
    AT.UI.ShowPinAchievementPopup()
    AT.UI.ShowTextInputPopup("测试备注", "主力防战", function() end)
    AT.Settings.Open()
    if _G.ForeverTaleHUD and _G.ForeverTaleHUD._scripts.OnEnter then
        _G.ForeverTaleHUD._scripts.OnEnter(_G.ForeverTaleHUD)
        _G.ForeverTaleHUD._scripts.OnLeave(_G.ForeverTaleHUD)
    end
    AT.HUD.SetCombatFade(true)
    AT.HUD.SetCombatFade(false)
    AT.SetSetting("hudView", "leveling")
    AT.HUD.Refresh()
    AT.SetSetting("hudView", "auto")
    AT.HUD.Refresh()

    -- Recreate the reported 3,010 score, item level 326, and eight-character
    -- roster. Use a wide font and check both the first and last visible page.
    local function assertFits(label)
        assert(label:GetStringWidth() <= label:GetWidth(), "clipped: " .. label:GetText())
    end
    local hud = assert(_G.ForeverTaleHUD)
    AT.SetSetting("hudView", "season")
    AT.char.meta.ilvl, AT.char.season.score = 326, 3010
    AT.char.meta.className = "猎人"
    AT.char.vault.unlockedCount = 0
    AT.HUD.Refresh()
    assert(hud.metricValue:GetText() == "3,010" and hud.metricLabel:GetText() == "M+ 评分")
    assertFits(hud.metricValue)
    assertFits(hud.metricLabel)
    assert(hud.progress:IsShown() and hud.progress:GetWidth() == 72)
    AT.char.season.score = 0
    AT.HUD.Refresh()
    assert(not hud.progress:IsShown() and hud.metricValue:GetText() == "0")
    AT.SetSetting("hudView", "leveling")
    AT.HUD.Refresh()
    assert(hud.metricValue:GetText():match("%%$") and hud.metricLabel:GetText() == "Lv.90")
    AT.char.season.score = 3010
    for i = 1, 6 do
        local key = "秘境探险家" .. i
        AT.root.characters[key] = {
            charKey = key, meta = { name = key, realm = "死亡之翼", classFile = "DEMONHUNTER",
                level = 90, className = localeStr == "enUS" and "Demon Hunter" or "恶魔猎手", ilvl = 326 },
            season = { score = 12345 }, gold = { current = 0 },
            vault = { weekKey = AT.WeekKey(), unlockedCount = 9, slots = {} },
        }
    end
    local panel = assert(warbandPanel)
    local cards = panel.rosterCards
    panel:Refresh(AT.char)
    assert(#cards == 4 and cards[1].score:GetText() == "M+ 3,010")
    assert(not panel.rPrev:IsShown() and panel.rNext:IsShown())
    assert(cards[1].ilvl:GetText() == "装等 326" and cards[1].vault:GetText() == "低保 0/9")
    local seen = {}
    for page = 1, 5 do
        for _, card in ipairs(cards) do
            seen[card.character.charKey] = true
            for _, field in ipairs({"name", "level", "class", "ilvl", "score", "vault"}) do assertFits(card[field]) end
            assert(card.name:GetWidth() + card.level:GetWidth() + 24 <= card:GetWidth())
            assert(card.class:GetWidth() + card.ilvl:GetWidth() + 24 <= card:GetWidth())
            assert(card.score:GetWidth() + card.vault:GetWidth() + 24 <= card:GetWidth())
            assert(card._point[2] + card:GetWidth() <= 854 - 34)
        end
        panel.rNext._scripts.OnClick()
    end
    local count = 0
    for _ in pairs(seen) do count = count + 1 end
    assert(count == 8 and panel.rosterOffset == 5)
    assert(panel.rPrev:IsShown() and not panel.rNext:IsShown())
    cards[4]._scripts.OnEnter(cards[4])
    cards[4]._scripts.OnLeave(cards[4])
    cards[4]._scripts.OnClick(cards[4])
    assert(panel.inspectedKey == cards[4].character.charKey)
    for i = 1, 6 do panel.rPrev._scripts.OnClick() end
    assert(panel.rosterOffset == 1 and cards[1].character.isCurrent)
    assert(not panel.rPrev:IsShown() and panel.rNext:IsShown())
    for _, line in ipairs(panel.statLines) do assertFits(line) end
    print("[PASS] HUD score, wide font, warband fields, paging and selection")

    -- Exercise the same callbacks used by the popup, list and detail sheet.
    local command = SlashCmdList.FOREVERTALE
    for i = 1, 8 do AT.Grudge.AddTarget({ id = "manual_" .. i, name = "手记" .. i }) end
    command("rarity add")
    local popup = assert(_G.ForeverTaleGrudgePopup)
    local function click(button) button._scripts.OnClick(button, "LeftButton") end
    local targets = AT.root.grudge.targets
    local before = #targets
    click(popup.kindButtons.pet)
    popup.ebName:SetText("|cffa335ee|Hitem:998771:0:0:0|h[测试小宠物]|h|r")
    popup.ebItem:SetText("1234")
    click(popup.btnAdd)
    assert(popup:IsShown() and #targets == before, "accepted conflicting item IDs")
    popup.ebItem:SetText("")
    popup.ebNPC:SetText("271802")
    popup.ebBoss:SetText("Boss")
    click(popup.btnAdd)
    assert(popup:IsShown() and #targets == before, "accepted two counting methods")
    popup.ebBoss:SetText("")
    popup.ebInitial:SetText("1")
    popup.ebRate:SetText("101%")
    click(popup.btnAdd)
    assert(popup:IsShown() and #targets == before, "accepted invalid rate")
    popup.ebRate:SetText("1/2")
    click(popup.btnAdd)
    assert(not popup:IsShown() and #targets == before + 1)
    local added = targets[#targets]
    assert(added.name == "测试小宠物" and added.itemID == 998771 and added.kind == "pet" and added.npcID == 271802)
    local list = assert(wondersPanel)
    assert(list.cdTarget:GetText() == added.name and list.cdEmpty:GetText():find("NPC"))
    assert(not list.cdRows[1]:IsShown() and not list.cdNext:IsShown())
    local page = list.grudgePage
    assert(page > 1 and list.grudgePrev:IsShown() and not list.grudgeShowWon)
    click(list.grudgePrev)
    assert(list.grudgePage == page - 1 and list.grudgeNext:IsShown())
    click(list.grudgeNext)
    local function findRow()
        for _, row in ipairs(list.grudgeRows) do if row._target == added then return row end end
        error("new target missing from selected page")
    end
    local row = findRow()
    click(row)
    assert(row._selected and list.cdTarget:GetText() == row._target.name)
    click(row.btnPin)
    assert(AT.Grudge.GetPinnedTarget() == added)
    command("rarity +1")
    local progress = AT.Grudge.GetDropProgress(added)
    assert(progress.total == 2 and progress.session == 1 and progress.chance == 75)
    row._scripts.OnEnter(row)
    row._scripts.OnLeave(row)
    click(row.btnPin)
    assert(not AT.Grudge.GetPinnedTarget())
    click(row.btnDetail)
    assert(dropPanel._target == added and dropPanel.dropChance:GetText():find("75%", 1, true))
    assert(dropPanel.periodTotals:GetText():find("今日 1") and dropPanel.k2.value:GetText():find("1 次"))
    click(dropPanel.btnRate)
    local ratePopup = _G.ForeverTaleTextInputPopup
    local function enterRate(rate)
        ratePopup.eb:SetText(rate)
        ratePopup.eb._scripts.OnEnterPressed(ratePopup.eb)
    end
    enterRate("1/0")
    assert(ratePopup:IsShown() and added.dropRate == 50)
    enterRate("1/200")
    assert(not ratePopup:IsShown() and added.dropRate == 0.5 and dropPanel.dropRate:GetText():find("0.5%", 1, true))
    click(dropPanel.btnRate)
    enterRate("")
    assert(not added.dropRate and dropPanel.dropRate:GetText():find("未设置"))
    click(dropPanel.btnInitial)
    enterRate("-2")
    assert(ratePopup:IsShown() and added.initialCount == 1)
    enterRate("87")
    assert(not ratePopup:IsShown() and AT.Grudge.GetDropProgress(added).total == 88)
    assert(AT.Grudge.GetDropProgress(added).session == 1)
    AT.UI.CloseDrilldown()
    click(findRow().btnWin)
    click(list.grudgeWon)
    assert(list.grudgeShowWon and added.won and not findRow().btnPlus:IsShown())
    assert(list.cdEmpty:GetText():find("已获得") and not list.cdRows[1]:IsShown())
    command("rarity add")
    popup.ebItem:SetText("998771")
    click(popup.btnAdd)
    assert(#targets == before + 1 and list.grudgeShowWon and findRow()._target == added)
    click(list.grudgeActive)
    assert(not list.grudgeShowWon)
    print("[PASS] Rare drop form, paging, pinned attempts, odds, completed targets and deduplication")

    -- Different bosses in the same raid must display their own CD and attempts.
    local function checkCDPanel()
        local g = AT.root.grudge
        local savedTargets, savedCDs = g.targets, g.weeklyCDs
        g.targets, g.weeklyCDs = {}, {}
        local first = AT.Grudge.AddTarget({ name = "仇怨的缰绳" })
        local second = AT.Grudge.AddTarget({ name = "圣所阴郁军马", initialCount = 1200, dropRate = "1%" })
        assert(first.instance == "统御圣所" and second.instance == first.instance and first.boss ~= second.boss)
        second.perChar[AT.charKey] = 22
        local manual = AT.Grudge.AddTarget({ name = "无来源测试" })
        -- The reported warband has 11 characters, more than two full pages.
        for i = 1, 3 do
            local key = "团本追踪者" .. i
            AT.root.characters[key] = { charKey = key, meta = { name = key, realm = "燃烧军团" } }
        end
        for key in pairs(AT.root.characters) do
            g.weeklyCDs[key] = { weekKey = AT.WeekKey(), targets = { [first.id] = { [16] = "locked" } } }
        end
        g.weeklyCDs[AT.charKey].targets[second.id] = { [14] = "open", [15] = "kill", [16] = "locked" }
        click(list.grudgeActive)
        local rows, cd = list.grudgeRows, list.cdRows
        assert(rows[1]._selected and list.cdTitle:GetText():find("全部已刷"))
        assert(rows[1].sub:GetText():find("11/11") and rows[2].sub:GetText():find("0/11"))
        click(rows[2])
        rows[2]._scripts.OnLeave(rows[2])
        assert(not AT.state.drilldown and rows[2]._selected and not rows[1]._selected)
        assert(list.cdTarget:GetText() == second.name and list.cdSource:GetText():find(second.boss))
        assert(cd[1].cnt:GetText() == "贡献 22 次" and cd[1].status:GetText() == "可刷")
        assert(cd[1].insts:GetText() == "已刷 英雄、史诗" and cd[2].status:GetText():find("待同步"))
        assert(rows[2].chance:GetText():find(">99.99%", 1, true))
        assertFits(rows[2].chance)
        assertFits(rows[2].btnDetail.label)
        assertFits(cd[2].status)
        click(list.cdNext)
        assert(list.cdPage == 2 and list.cdPrev:IsShown() and list.cdNext:IsShown())
        click(list.cdNext)
        list:Refresh(AT.char)
        assert(list.cdPage == 3 and list.cdPrev:IsShown() and not list.cdNext:IsShown())
        assert(cd[1]:IsShown() and not cd[2]:IsShown() and list.cdTarget:GetText() == second.name)
        click(list.cdPrev)
        click(list.cdPrev)
        for _, lock in pairs(g.weeklyCDs) do
            lock.targets[second.id] = { [17] = "locked", [14] = "locked", [15] = "locked", [16] = "locked" }
        end
        list:Refresh(AT.char)
        assert(rows[2]._selected and list.cdTitle:GetText():find("全部已刷") and cd[1].status:GetText() == "已刷")
        assertFits(cd[1].insts)
        click(list.cdNext)
        click(rows[3])
        assert(list.cdPage == 1 and list.cdTarget:GetText() == manual.name)
        assert(list.cdEmpty:GetText():find("没有自动计次来源") and not cd[1]:IsShown())
        click(rows[2].btnDetail)
        assert(dropPanel._target == second)
        AT.UI.CloseDrilldown()
        assert(rows[2]._selected and list.cdTarget:GetText() == second.name)
        click(rows[2].btnDel)
        assert(rows[1]._selected and list.cdTarget:GetText() == first.name)
        g.targets, g.weeklyCDs = savedTargets, savedCDs
        for i = 1, 3 do AT.root.characters["团本追踪者" .. i] = nil end
    end
    checkCDPanel()
    print("[PASS] Selected drop, difficulty details, weekly CD paging, refresh, manual and completed targets")

    do
        AT.HUD.ClearDropNotices()
        local sent, previous = {}, C_ChatInfo
        C_ChatInfo = { SendChatMessage = function(msg, channel)
            sent[#sent+1] = { msg, channel }
        end }
        local t = {name="测试坐骑", id="drop-test"}
        AT.SetSetting("dropAttemptMessages", false)
        AT.SetSetting("dropAttemptBanner", true)
        AT.Grudge.RecordAttempt(t, 0, "boss")
        local f = ForeverTaleDropNotice
        assert(f:IsShown() and f.title:GetText() == t.name and #sent == 0)
        AT.Grudge.RecordAttempt(t, 0, "npc")
        assert(f.counts:GetText():find("累计 2 次"))
        AT.HUD.ShowDropNotice({name="第二件"}, "累计 10 次")
        f.yell._scripts.OnClick()
        f.yell._scripts.OnClick()
        assert(#sent == 1 and sent[1][2] == "YELL" and sent[1][1]:find("测试坐骑"))
        flushTimers()
        assert(f:IsShown() and f.title:GetText() == "第二件" and f.yell:IsShown())
        flushTimers()
        assert(not f:IsShown() and #sent == 1)
        AT.Grudge.RecordAttempt(t, 0, "manual")
        assert(not f:IsShown())
        AT.SetSetting("dropAttemptBanner", false)
        AT.Grudge.RecordAttempt(t, 0, "boss")
        assert(not f:IsShown() and #sent == 1)
        C_ChatInfo = previous
    end
    print(string.format("[PASS] Full Retail 12.0.1 + 14-Drilldown simulation passed for locale=%s", localeStr))
end

runFullSimulation("zhCN")
runFullSimulation("enUS")
print("=== ALL FOREVERTALE RETAIL 12.0 VERIFICATION CHECKS PASSED ===")
