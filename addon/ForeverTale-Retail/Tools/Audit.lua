-- ForeverTale: Read-Only Retail 11.x/12.x Live Client & Data Consistency Auditor (/ft audit)
-- Zero writes to game state, zero CLEU, saves latest report string to ForeverTaleDB.auditReport.

local _, AT = ...

local Audit = {}
AT.Audit = Audit

local auditModal = nil

local function SafeCheck(name, fn)
    if type(fn) ~= "function" then
        return name .. ": MISSING"
    end
    local ok, a, b, c = pcall(fn)
    if not ok then
        return name .. ": ERROR(" .. tostring(a) .. ")"
    end
    return string.format("%s: OK (%s, %s, %s)", name, tostring(a), tostring(b), tostring(c))
end

function Audit.Run()
    local lines = {}
    local function add(s) table.insert(lines, s) end

    add("=== ForeverTale Retail Client Audit ===")
    add("Addon Version: " .. tostring(AT.VERSION) .. "  |  Schema: v" .. tostring(AT.SCHEMA_VERSION))
    add("Timestamp: " .. date("%Y-%m-%d %H:%M:%S", AT.Now()))

    if type(GetBuildInfo) == "function" then
        local ver, build, dt, toc = AT.SafeCall(GetBuildInfo)
        add(string.format("WoW Client: %s (build %s, date %s, interface %s)", tostring(ver), tostring(build), tostring(dt), tostring(toc)))
    end
    add("Locale: " .. tostring(type(GetLocale) == "function" and GetLocale() or "unknown"))

    local c = AT.char
    if c then
        add(string.format("Character: %s | Lv.%d %s (%s) | iLvl %d (eq %d) | M+ %d",
            tostring(c.charKey), c.meta.level or 0, tostring(c.meta.className), tostring(c.meta.classFile),
            c.meta.ilvl or 0, c.meta.ilvlEquipped or 0, (c.season and c.season.score) or 0))
        add(string.format("Gold: %s | Warband Bank: %s | Played: %s",
            AT.FormatGoldCompact((c.gold and c.gold.current) or 0),
            AT.FormatGoldCompact((AT.root and AT.root.warband and AT.root.warband.bankGold) or 0),
            AT.FormatDuration(AT.Life and AT.Life.GetLivePlayedSeconds and AT.Life.GetLivePlayedSeconds(c) or 0)))
    end

    add("")
    add("--- Retail C_* API Availability ---")
    add(SafeCheck("C_ChallengeMode.GetOverallDungeonScore", C_ChallengeMode and C_ChallengeMode.GetOverallDungeonScore))
    add(SafeCheck("C_WeeklyRewards.GetActivities", C_WeeklyRewards and C_WeeklyRewards.GetActivities))
    add(SafeCheck("C_MountJournal.GetMountIDs", C_MountJournal and function()
        local ids = C_MountJournal.GetMountIDs()
        return type(ids) == "table" and #ids or 0
    end))
    add(SafeCheck("C_TransmogCollection (1..11 / 12..29)", C_TransmogCollection and function()
        local a, w = 0, 0
        for i = 1, 11 do a = a + AT.SafeNumber(AT.SafeCall(C_TransmogCollection.GetCategoryCollectedCount, i), 0) end
        for i = 12, 29 do w = w + AT.SafeNumber(AT.SafeCall(C_TransmogCollection.GetCategoryCollectedCount, i), 0) end
        return "armor=" .. a, "weapon=" .. w, "sum=" .. (a + w)
    end))
    add(SafeCheck("C_TransmogSets.GetAllSets", C_TransmogSets and function()
        local s = C_TransmogSets.GetAllSets()
        return type(s) == "table" and #s or 0
    end))
    add(SafeCheck("C_Map.GetBestMapForUnit('player')", C_Map and function()
        local mid = C_Map.GetBestMapForUnit("player")
        local info = mid and C_Map.GetMapInfo and C_Map.GetMapInfo(mid)
        local layers = mid and C_Map.GetMapArtLayers and C_Map.GetMapArtLayers(mid)
        return mid, info and info.name or "?", type(layers) == "table" and (#layers .. " layers") or "0 layers"
    end))
    add(SafeCheck("GetStatisticsCategoryList", type(GetStatisticsCategoryList) == "function" and function()
        local list = GetStatisticsCategoryList()
        return type(list) == "table" and #list or 0
    end))

    add("")
    add("--- Living 3D Codex Data Summary ---")
    local wb = AT.Warband and AT.Warband.GetRoster and AT.Warband.GetRoster() or {}
    local grudge = AT.Grudge and AT.Grudge.GetSummary and AT.Grudge.GetSummary() or {}
    local stamps = AT.Stamps and AT.Stamps.GetSummary and AT.Stamps.GetSummary(c) or {}
    local allies = AT.Companions and AT.Companions.GetAll and AT.Companions.GetAll() or {}
    local outfits = (AT.root and AT.root.savedOutfits) or {}
    local snaps = (c and c.snapshots) or {}
    local deaths = (c and c.life and c.life.deathCoords) or {}

    add(string.format("Warband Roster: %d chars | Grudge Targets: %d (won %d, total runs %d)",
        #wb, grudge.activeCount or 0, grudge.wonCount or 0, grudge.totalRuns or 0))
    add(string.format("Wax Seals: %d / %d stars | Rank: %s | Equipped: %d",
        stamps.earnedStars or 0, stamps.maxStars or 150, tostring(stamps.rankTitle or "--"), #(stamps.equipped or {})))
    local rep = AT.Life and AT.Life.GetExaltedProgress()
    if rep then
        add(string.format("Warband exalted: %s%d | Achievement %d | Goal %d",
            rep.exact and "" or ">=", rep.count, rep.id, rep.goal))
    end
    add(string.format("Companions: %d allies | Saved Outfits: %d | Gear Snapshots: %d | Death Coords: %d",
        #allies, #outfits, #snaps, #deaths))

    if c and c.collections then
        add(string.format("Collections: Mounts %d/%d | Transmog %d/%d | Pets %d/%d | Toys %d/%d",
            c.collections.mounts or 0, c.collections.mountsTotal or 0,
            c.collections.transmog or 0, c.collections.transmogTotal or 0,
            c.collections.pets or 0, c.collections.petsTotal or 0,
            c.collections.toys or 0, c.collections.toysTotal or 0))
    end

    local report = table.concat(lines, "\n")
    if AT.root then
        AT.root.auditReport = report
    end
    return report
end

function Audit.ShowModal()
    local report = Audit.Run()
    if not auditModal then
        local C = AT.Charts
        local f = CreateFrame("Frame", "ForeverTaleAuditModal", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        f:SetSize(620, 440)
        f:SetPoint("CENTER", 0, 20)
        f:SetFrameStrata("DIALOG")
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:Hide()
        C.ApplyBox(f, C.COLORS.panelBg, C.COLORS.borderGold, 2)
        C.AddGoldCorners(f, 12, 2)

        if UISpecialFrames then
            table.insert(UISpecialFrames, "ForeverTaleAuditModal")
        end

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 14, -12)
        title:SetText("◆ ForeverTale 客户端数据诊断 (/ft audit)")
        title:SetTextColor(0.98, 0.84, 0.46)

        local closeX = C.CreatePillButton(f, "×", 24, 24, function() f:Hide() end)
        closeX:SetPoint("TOPRIGHT", -10, -10)

        local scroll = C.CreateScrollArea(f, 592, 344)
        scroll:SetPoint("TOPLEFT", 14, -44)

        local eb = CreateFrame("EditBox", nil, scroll.content)
        eb:SetPoint("TOPLEFT", 4, -4)
        eb:SetWidth(564)
        eb:SetMultiLine(true)
        eb:SetAutoFocus(false)
        eb:SetFontObject(GameFontHighlightSmall)
        eb:SetScript("OnEscapePressed", function(s) s:ClearFocus() end)
        f.eb = eb
        f.scroll = scroll

        local selBtn = C.CreatePillButton(f, "全选复制 (Ctrl+C)", 128, 26, function()
            eb:SetFocus()
            eb:HighlightText()
        end, true)
        selBtn:SetPoint("BOTTOMLEFT", 14, 14)

        local refBtn = C.CreatePillButton(f, "重新扫描", 86, 26, function()
            local r = Audit.Run()
            eb:SetText(r)
            scroll:SetContentHeight(math.max(360, (#r / 2.2) + 80))
        end)
        refBtn:SetPoint("LEFT", selBtn, "RIGHT", 8, 0)

        local closeBtn = C.CreatePillButton(f, "关闭", 74, 26, function() f:Hide() end)
        closeBtn:SetPoint("BOTTOMRIGHT", -14, 14)

        auditModal = f
    end
    auditModal.eb:SetText(report)
    auditModal.scroll:SetContentHeight(math.max(360, (#report / 2.2) + 80))
    auditModal:Show()
    if auditModal.Raise then auditModal:Raise() end
    auditModal.eb:SetFocus()
    auditModal.eb:HighlightText()
    return report
end
