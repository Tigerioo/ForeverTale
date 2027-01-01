-- ForeverTale: Core Runtime, Retail 12.0 Secret-Value Safety Layer & SavedVariables Schema
-- Strictly designed for WoW Retail 11.x / 12.x Midnight.
-- Zero COMBAT_LOG_EVENT_UNFILTERED, zero taint, 3-Layer Trustworthy Data Model (L1 / L2 / L3).

local ADDON_NAME, AT = ...
_G.ForeverTale = AT

AT.ADDON_NAME = ADDON_NAME or "ForeverTale"
AT.BRAND_ZH = "艾泽拉斯永恒手账"
AT.BRAND_EN = "ForeverTale"
AT.VERSION = "0.4.5"
AT.SCHEMA_VERSION = 4
AT.MEDIA_PATH = "Interface\\AddOns\\ForeverTale\\Media\\"
AT.LOGO_TEXTURE = AT.MEDIA_PATH .. "Logo.tga"
AT.HALO_TEXTURE = AT.MEDIA_PATH .. "GlowHalo.tga"
AT.WAX_TEXTURE = AT.MEDIA_PATH .. "WaxSealRing.tga"
AT.DOT_TEXTURE = AT.MEDIA_PATH .. "DotSoft.tga"

-- Passthrough locale table (populated by Locales.lua right after Core.lua)
AT.L = setmetatable({}, {
    __index = function(_, key)
        return type(key) == "string" and key or tostring(key or "")
    end,
})

AT.state = {
    initialized = false,
    perf = { scanPeak = 0 },
    sessionStart = 0,
    sessionGoldDelta = 0,
    sessionQuests = 0,
    sessionKills = 0,
    sessionDeaths = 0,
    lastMoney = nil,
    lastScreenshotTs = 0,
    pendingRefresh = false,
    pendingHUDRefresh = false,
    inDelve = false,
    delveDeaths = 0,
    delveStartTs = 0,
    activeEncounter = nil,
    uiContext = {
        auction = false,
        craftingOrder = false,
        merchant = false,
        mail = false,
        vaultOpen = false,
        repairTs = 0,
        questRewardTs = 0,
    },
    selectedCharKey = nil,
    activeTab = "overview",
    activeSubTab = {
        season  = "mplus",
        vault   = "vault_main",
        wonders = "hub",
        life    = "stamps",
        explore = "atlas",
    },
}

-- ============================================================================
-- 1. Retail 12.0 Secret-Value & Safe API Layer
-- ============================================================================

function AT.IsSafeValue(v)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, v)
        return ok and not secret
    end
    return true
end

-- A nil texture or other optional result must not hide later return values.
-- Lua 5.1's table length is undefined across holes, so forward the tuple intact.
local function SafeResults(ok, ...)
    if ok then return ... end
    return nil
end

function AT.SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    return SafeResults(pcall(fn, ...))
end

function AT.SafeString(v, fallback)
    if not AT.IsSafeValue(v) then
        return fallback or ""
    end
    if type(v) == "string" then
        return v
    elseif type(v) == "number" then
        return tostring(v)
    end
    return fallback or ""
end

function AT.SafeNumber(v, fallback)
    if not AT.IsSafeValue(v) then
        return fallback or 0
    end
    if type(v) == "number" and v == v and v < math.huge and v > -math.huge then
        return v
    end
    local n = tonumber(v)
    return n or (fallback or 0)
end

function AT.SafeBool(v)
    if AT.IsSafeValue(v) and type(v) == "boolean" then
        return v
    end
    return nil
end

function AT.SafeUnitFullName(unit)
    if type(UnitName) ~= "function" then
        return ""
    end
    local name, realm = AT.SafeCall(UnitName, unit)
    name = AT.SafeString(name, "")
    realm = AT.SafeString(realm, "")
    if name == "" then
        return ""
    end
    if realm == "" and type(GetNormalizedRealmName) == "function" then
        realm = AT.SafeString(AT.SafeCall(GetNormalizedRealmName), "")
    end
    if realm == "" and type(GetRealmName) == "function" then
        realm = AT.SafeString(AT.SafeCall(GetRealmName), ""):gsub("%s+", "")
    end
    if realm ~= "" then
        return name .. "-" .. realm
    end
    return name
end

-- ============================================================================
-- 2. Time, Weekly Reset & Formatting Helpers
-- ============================================================================

function AT.Now()
    return time()
end

function AT.DateKey(ts)
    return date("%Y-%m-%d", ts or time())
end

function AT.MonthKey(ts)
    return date("%Y-%m", ts or time())
end

function AT.WeekKey(ts)
    local now = ts or time()
    if not ts and C_DateAndTime and type(C_DateAndTime.GetSecondsUntilWeeklyReset) == "function" then
        local rem = AT.SafeNumber(AT.SafeCall(C_DateAndTime.GetSecondsUntilWeeklyReset), 0)
        if rem > 0 and rem <= 7 * 86400 then
            local resetTs = now + rem
            local weekStartTs = resetTs - 7 * 86400
            return date("%Y-W%W", weekStartTs + 43200)
        end
    end
    return date("%Y-W%W", now)
end

-- Safely parse Blizzard GetStatistic(id) return values:
-- Handles inline MoneyFrame gold/silver/copper texture strings, formatted integers ("1,234"), and plain text.
function AT.ParseBlizzardStatValue(raw)
    if type(raw) ~= "string" then return nil end
    local trimmed = raw:gsub("^%s+", ""):gsub("%s+$", "")
    if trimmed == "" or trimmed == "--" or trimmed == "0" then
        return nil
    end
    -- Detect Blizzard MoneyFrame inline texture strings (UI-GoldIcon / UI-SilverIcon / UI-CopperIcon)
    if trimmed:find("GoldIcon", 1, true) or trimmed:find("SilverIcon", 1, true) or trimmed:find("CopperIcon", 1, true) then
        local gStr = trimmed:match("([%d,]+)%s*|T[^|]*GoldIcon") or "0"
        local sStr = trimmed:match("([%d,]+)%s*|T[^|]*SilverIcon") or "0"
        local cStr = trimmed:match("([%d,]+)%s*|T[^|]*CopperIcon") or "0"
        local g = tonumber((gStr:gsub(",", ""))) or 0
        local s = tonumber((sStr:gsub(",", ""))) or 0
        local c = tonumber((cStr:gsub(",", ""))) or 0
        local copper = g * 10000 + s * 100 + c
        if copper <= 0 then return nil end
        return { kind = "gold", value = copper, display = AT.FormatGoldCompact(copper) }
    end
    local clean = trimmed:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if clean == "" or clean == "--" then return nil end
    local num = tonumber((clean:gsub(",", "")))
    if num then
        if num <= 0 then return nil end
        return { kind = "number", value = num, display = AT.FormatNumber(num) }
    end
    return { kind = "text", value = 0, display = clean }
end

function AT.TruncateUTF8(str, maxChars)
    if type(str) ~= "string" then return "" end
    if not maxChars or maxChars <= 0 then return "" end
    local len = #str
    if len <= maxChars then return str end
    local i, chars = 1, 0
    while i <= len do
        local b = string.byte(str, i)
        local step = 1
        if b >= 240 then step = 4
        elseif b >= 224 then step = 3
        elseif b >= 192 then step = 2 end
        chars = chars + 1
        if chars > maxChars then
            return str:sub(1, i - 1) .. "..."
        end
        i = i + step
    end
    return str
end

function AT.FormatDuration(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    local s = seconds % 60
    if h >= 100 then
        return string.format("%.1fh", seconds / 3600)
    elseif h > 0 then
        return string.format("%dh %dm", h, m)
    elseif m > 0 then
        return string.format("%dm %ds", m, s)
    else
        return string.format("%ds", s)
    end
end

function AT.FormatShortDuration(sec)
    sec = math.max(0, math.floor(sec or 0))
    local h = math.floor(sec / 3600)
    local m = math.floor((sec % 3600) / 60)
    if h > 0 then
        return string.format("%dh%02dm", h, m)
    elseif m > 0 then
        return string.format("%dm", m)
    else
        return string.format("%ds", sec)
    end
end

function AT.FormatTimerMS(ms)
    local sec = math.max(0, math.floor((ms or 0) / 1000))
    local m = math.floor(sec / 60)
    local s = sec % 60
    return string.format("%02d:%02d", m, s)
end

function AT.FormatNumber(n)
    n = math.floor(tonumber(n) or 0)
    local sign = n < 0 and "-" or ""
    local s = tostring(math.abs(n))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
    return sign .. out
end

function AT.FormatGoldCompact(copper)
    copper = tonumber(copper) or 0
    if copper == 0 then
        return "0g"
    end
    local sign = copper < 0 and "-" or ""
    local g = math.abs(copper) / 10000
    if g >= 1000000 then
        return string.format("%s%.2fMg", sign, g / 1000000)
    elseif g >= 10000 then
        return string.format("%s%.1fk g", sign, g / 1000)
    elseif g >= 1000 then
        return string.format("%s%sg", sign, AT.FormatNumber(math.floor(g)))
    elseif g >= 1 then
        return string.format("%s%dg", sign, math.floor(g))
    else
        local silver = math.floor((math.abs(copper) % 10000) / 100)
        return string.format("%s%ds", sign, silver)
    end
end

function AT.FormatSignedGoldCompact(copper)
    copper = tonumber(copper) or 0
    if copper == 0 then
        return "0g"
    elseif copper > 0 then
        return "+" .. AT.FormatGoldCompact(copper)
    end
    return AT.FormatGoldCompact(copper)
end

AT.CLASS_COLORS = {
    WARRIOR     = { 0.78, 0.61, 0.43 },
    PALADIN     = { 0.96, 0.55, 0.73 },
    HUNTER      = { 0.67, 0.83, 0.45 },
    ROGUE       = { 1.00, 0.96, 0.41 },
    PRIEST      = { 1.00, 1.00, 1.00 },
    DEATHKNIGHT = { 0.77, 0.12, 0.23 },
    SHAMAN      = { 0.00, 0.44, 0.87 },
    MAGE        = { 0.25, 0.78, 0.92 },
    WARLOCK     = { 0.53, 0.53, 0.93 },
    MONK        = { 0.00, 1.00, 0.59 },
    DRUID       = { 1.00, 0.49, 0.04 },
    DEMONHUNTER = { 0.64, 0.19, 0.79 },
    EVOKER      = { 0.20, 0.58, 0.50 },
}

function AT.GetClassColor(classFile)
    if classFile and AT.CLASS_COLORS[classFile] then
        return AT.CLASS_COLORS[classFile]
    end
    return { 0.95, 0.86, 0.68 }
end

-- Retail Capital City uiMapIDs excluded from wilderness zone footprints
AT.CAPITAL_MAP_IDS = {
    [84] = true,   -- Stormwind
    [85] = true,   -- Orgrimmar
    [87] = true,   -- Ironforge
    [88] = true,   -- Thunder Bluff
    [89] = true,   -- Darnassus
    [90] = true,   -- Undercity
    [103] = true,  -- Exodar
    [110] = true,  -- Silvermoon (Classic)
    [111] = true,  -- Shattrath
    [125] = true, [126] = true, -- Dalaran (Northrend)
    [391] = true, [392] = true, [393] = true, [394] = true, -- MoP Shrines
    [622] = true, [624] = true, -- WoD Stormshield / Warspear
    [627] = true, [628] = true, -- Dalaran (Broken Isles)
    [1161] = true, -- Boralus
    [1163] = true, [1164] = true, [1165] = true, -- Dazar'alor
    [1670] = true, [1671] = true, [1672] = true, [1673] = true, -- Oribos
    [2112] = true, -- Valdrakken
    [2339] = true, -- Dornogal
    [2393] = true, -- Silvermoon (12.0 Midnight)
}

function AT.IsCapitalMap(mapID)
    return mapID and AT.CAPITAL_MAP_IDS[mapID] == true
end

function AT.Print(msg)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cFFF0CB7E[ForeverTale]|r " .. tostring(msg or ""))
    end
end

-- ============================================================================
-- 3. Default Settings & Clean Account-Wide SavedVariables Schema
-- ============================================================================

AT.DEFAULT_SETTINGS = {
    hudMode = "card",
    hudLocked = false,
    hudCombatFade = true,
    hudView = "auto", -- "auto" | "season" | "leveling"
    hudPoint = { point = "TOPRIGHT", relPoint = "TOPRIGHT", x = -220, y = -110 },
    alertBanner = true,
    alertSound = true,
    dropTooltips = true,
    dropAttemptMessages = true,
    dropAttemptBanner = true,
    alertExploreRadar = true,
    autoScreenshot = false,
    autoShotGrudge = true,
    autoShotMplusRecord = true,
    autoShotVault = true,
    autoShotExplore = false,
    warModeLightTrack = true,
    alertCompanionReunion = true,
    showUpdatePopup = true,
    autoSeasonSnapshot = true,
    minimapAngle = 215,
    minimapHidden = false,
}

local function CreateCharacterRecord(charKey, name, realm, className, classFile, raceName, faction, level)
    local now = AT.Now()
    return {
        charKey = charKey,
        meta = {
            name = name,
            realm = realm,
            fullName = charKey,
            className = className,
            classFile = classFile,
            raceName = raceName,
            faction = faction,
            level = level or 1,
            ilvl = 0,
            ilvlEquipped = 0,
            createdAt = now,
            firstDayKey = AT.DateKey(now),
            lastLoginAt = now,
            lastWeekKey = AT.WeekKey(now),
            seasonID = 0,
            playedTotal = 0,
            playedLevel = 0,
            playedUpdatedAt = 0,
        },
        season = {
            score = 0,
            runsTotal = 0,
            runsTimed = 0,
            runsThisWeek = 0,
            highestKey = 0,
            highestMapName = "",
            maps = {},
            runLog = {},
            teammates = {},
            weeklySnapshots = {},
            raidLockouts = {},
            raidEncounters = {},
            delves = {
                companionLevel = 0,
                companionName = "",
                completedSinceInstall = 0,
                t11ZeroDeathSinceInstall = 0,
                log = {},
            },
            pvp = {
                honorLevel = 0,
                lifetimeHK = 0,
                brackets = {},
            },
        },
        vault = {
            weekKey = AT.WeekKey(now),
            unlockedCount = 0,
            slots = {},
            claims = {},
            perks = { points = 0, maxPoints = 1000, monthKey = AT.MonthKey(now) },
            tender = 0,
            currencies = {},
        },
        gold = {
            current = 0,
            netDelta = 0,
            weekDelta = 0,
            weekKey = AT.WeekKey(now),
            income = { auction = 0, craftingOrders = 0, questWorld = 0, other = 0 },
            expense = { repairConsumables = 0, craftBuy = 0, other = 0 },
            instancedSeconds = 0,
            txLog = {},
            dailyNet = {},
        },
        armory = {
            slots = {},
            professions = {},
            updatedAt = 0,
        },
        collections = {
            mounts = 0, mountsTotal = 0,
            transmog = 0, transmogTotal = 0,
            pets = 0, petsTotal = 0,
            toys = 0, toysTotal = 0,
            housing = nil,
            housingSyncedAt = 0,
        },
        life = {
            renown = {},
            stats = {
                quests = 0,
                deaths = 0,
                hearthstones = 0,
                critters = 0,
            },
            zones = {},
            hourly = {},
            notes = {},
            timeline = {},
            deathCoords = {},
            warModeSeconds = 0,
            warModeWins = 0,
            warModeLosses = 0,
            leveling = {
                splits = {},
                sessionXp = 0,
                sessionStartTs = now,
            },
        },
        stamps = {
            equipped = {},
            notifiedTiers = {},
        },
        snapshots = {},
        explore = {
            totalPoints = 0,
            titleCount = 0,
            featCount = 0,
            categories = {},
            exploreDone = 0,
            exploreTotal = 0,
            exploreByName = {},
            pinned = {},
            recentUnlocks = {},
        },
    }
end

function AT.InitDB()
    if type(ForeverTaleDB) ~= "table" then
        ForeverTaleDB = {}
    end
    if type(ForeverTaleCharDB) ~= "table" then
        ForeverTaleCharDB = {}
    end

    ForeverTaleDB.schemaVersion = AT.SCHEMA_VERSION
    if type(ForeverTaleDB.settings) ~= "table" then
        ForeverTaleDB.settings = {}
    end
    for k, v in pairs(AT.DEFAULT_SETTINGS) do
        if ForeverTaleDB.settings[k] == nil then
            if type(v) == "table" then
                local copy = {}
                for tk, tv in pairs(v) do copy[tk] = tv end
                ForeverTaleDB.settings[k] = copy
            else
                ForeverTaleDB.settings[k] = v
            end
        end
    end

    if type(ForeverTaleDB.warband) ~= "table" then
        ForeverTaleDB.warband = { bankGold = 0, bankGoldUpdatedAt = 0 }
    end
    if type(ForeverTaleDB.grudge) ~= "table" then
        ForeverTaleDB.grudge = { targets = {}, won = {}, totalRuns = 0, perCharRuns = {}, weeklyCDs = {}, pinnedId = nil }
    end
    if type(ForeverTaleDB.grudge.targets) ~= "table" then ForeverTaleDB.grudge.targets = {} end
    if type(ForeverTaleDB.grudge.won) ~= "table" then ForeverTaleDB.grudge.won = {} end
    if type(ForeverTaleDB.grudge.perCharRuns) ~= "table" then ForeverTaleDB.grudge.perCharRuns = {} end
    if type(ForeverTaleDB.grudge.weeklyCDs) ~= "table" then ForeverTaleDB.grudge.weeklyCDs = {} end
    if type(ForeverTaleDB.grudge.officialKills) ~= "table" then ForeverTaleDB.grudge.officialKills = {} end
    if type(ForeverTaleDB.savedOutfits) ~= "table" then ForeverTaleDB.savedOutfits = {} end
    if type(ForeverTaleDB.companions) ~= "table" then ForeverTaleDB.companions = {} end

    if type(ForeverTaleDB.characters) ~= "table" then
        ForeverTaleDB.characters = {}
    end

    local name = AT.SafeString(AT.SafeCall(UnitName, "player"), "Traveler")
    local realm = AT.SafeString(AT.SafeCall(GetRealmName), "Azeroth")
    local charKey = name .. "-" .. realm
    local className, classFile = AT.SafeCall(UnitClass, "player")
    className = AT.SafeString(className, "Adventurer")
    classFile = AT.SafeString(classFile, "WARRIOR")
    local raceName = AT.SafeString(AT.SafeCall(UnitRace, "player"), "")
    local faction = AT.SafeString(AT.SafeCall(UnitFactionGroup, "player"), "Neutral")
    local level = AT.SafeNumber(AT.SafeCall(UnitLevel, "player"), 1)

    local char = ForeverTaleDB.characters[charKey]
    if type(char) ~= "table" then
        char = CreateCharacterRecord(charKey, name, realm, className, classFile, raceName, faction, level)
        ForeverTaleDB.characters[charKey] = char
    else
        char.meta.name = name
        char.meta.realm = realm
        char.meta.fullName = charKey
        char.meta.className = className
        char.meta.classFile = classFile
        char.meta.raceName = raceName
        char.meta.faction = faction
        char.meta.level = level
        char.meta.lastLoginAt = AT.Now()
        -- Backward-compatible schema migration for v0.1 -> v0.2
        if type(char.gold.txLog) ~= "table" then char.gold.txLog = {} end
        if type(char.gold.dailyNet) ~= "table" then char.gold.dailyNet = {} end
        if type(char.armory) ~= "table" then char.armory = { slots = {}, professions = {}, updatedAt = 0 } end
        if type(char.armory.slots) ~= "table" then char.armory.slots = {} end
        if type(char.armory.professions) ~= "table" then char.armory.professions = {} end
        -- Backward-compatible schema migration for v0.3 -> v0.4
        if type(char.stamps) ~= "table" then char.stamps = { equipped = {}, notifiedTiers = {} } end
        if type(char.stamps.equipped) ~= "table" then char.stamps.equipped = {} end
        if type(char.stamps.notifiedTiers) ~= "table" then char.stamps.notifiedTiers = {} end
        if type(char.snapshots) ~= "table" then char.snapshots = {} end
        if type(char.life.deathCoords) ~= "table" then char.life.deathCoords = {} end
    end

    AT.root = ForeverTaleDB
    AT.charKey = charKey
    AT.char = char
    AT.state.selectedCharKey = charKey
    AT.state.sessionStart = AT.Now()
    AT.state.initialized = true

    -- Sync current ilvl & money immediately
    AT.RefreshBasicMeta()
    return char
end

function AT.GetCharacter(charKey)
    if not AT.root or not AT.root.characters then
        return AT.char
    end
    return AT.root.characters[charKey or AT.state.selectedCharKey or AT.charKey] or AT.char
end

function AT.GetSetting(key)
    if AT.root and AT.root.settings and AT.root.settings[key] ~= nil then
        return AT.root.settings[key]
    end
    return AT.DEFAULT_SETTINGS[key]
end

function AT.SetSetting(key, val)
    if AT.root and AT.root.settings then
        AT.root.settings[key] = val
    end
end

function AT.RefreshBasicMeta()
    if not AT.char then return end
    local lv = AT.SafeNumber(AT.SafeCall(UnitLevel, "player"), AT.char.meta.level or 1)
    if lv > 0 then AT.char.meta.level = lv end
    if type(GetAverageItemLevel) == "function" then
        local avg, eq = AT.SafeCall(GetAverageItemLevel)
        avg = AT.SafeNumber(avg, 0)
        eq = AT.SafeNumber(eq, 0)
        if avg > 0 then AT.char.meta.ilvl = math.floor(avg + 0.5) end
        if eq > 0 then AT.char.meta.ilvlEquipped = math.floor(eq + 0.5) end
    end
    if type(GetMoney) == "function" then
        local money = AT.SafeNumber(AT.SafeCall(GetMoney), -1)
        if money >= 0 then
            AT.char.gold.current = money
            if AT.state.lastMoney == nil then AT.state.lastMoney = money end
        end
    end
    AT.char.meta.lastWeekKey = AT.WeekKey()
end

function AT.GetMaxLevel()
    if type(GetMaxPlayerLevel) == "function" then
        local m = AT.SafeNumber(AT.SafeCall(GetMaxPlayerLevel), 80)
        if m > 0 then return m end
    end
    return 80
end

function AT.IsMaxLevel(char)
    char = char or AT.char
    local lv = (char and char.meta and char.meta.level) or 1
    return lv >= AT.GetMaxLevel()
end

function AT.GetDaysSinceInstall(char)
    char = char or AT.char
    if not char or not char.meta or not char.meta.createdAt then return 1 end
    return math.max(1, math.floor((AT.Now() - char.meta.createdAt) / 86400) + 1)
end

-- ============================================================================
-- 4. Timeline, Notes, Auto-Screenshot & Debounced Refresh
-- ============================================================================

function AT.AddTimeline(kind, title, detail, hasPhoto)
    if not AT.char then return end
    local list = AT.char.life.timeline
    table.insert(list, 1, {
        ts = AT.Now(),
        date = AT.DateKey(),
        kind = kind or "note", -- "grudge" | "mplus" | "vault" | "raid" | "explore" | "note"
        title = title or "",
        detail = detail or "",
        photo = hasPhoto == true,
    })
    while #list > 120 do
        table.remove(list)
    end
    AT.ScheduleRefresh()
end

function AT.AddNote(text)
    if not AT.char then return false end
    text = AT.SafeString(text, ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return false end
    local zone = AT.SafeString(AT.SafeCall(GetRealZoneText), "")
    table.insert(AT.char.life.notes, 1, {
        ts = AT.Now(),
        date = AT.DateKey(),
        zone = zone,
        text = text,
    })
    while #AT.char.life.notes > 80 do
        table.remove(AT.char.life.notes)
    end
    AT.AddTimeline("note", AT.L["[随笔] "] .. text, zone ~= "" and zone or AT.L["艾泽拉斯旅途"], false)
    return true
end

function AT.TryAutoScreenshot(eventSettingKey)
    if not AT.GetSetting("autoScreenshot") then return false end
    if eventSettingKey and not AT.GetSetting(eventSettingKey) then return false end
    local now = AT.Now()
    if (now - (AT.state.lastScreenshotTs or 0)) < 10 then
        return false
    end
    if type(Screenshot) == "function" then
        AT.state.lastScreenshotTs = now
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(0.4, function()
                pcall(Screenshot)
            end)
        else
            pcall(Screenshot)
        end
        return true
    end
    return false
end

-- Long scans share one frame budget. Finish the current pass before running
-- the latest pending request, even if notifications arrive faster than we scan.
local scans, scanOrder = {}, {}
local pumpScheduled = false
local onIdle = {}

function AT.AfterScans(callback)
    if pumpScheduled then onIdle[callback] = true else callback() end
end

local function RunBatch(job, deadline)
    for _ = 1, job.batch do
        if job.step() then
            job.commit()
            AT.ScheduleRefresh()
            return true
        end
        if deadline and GetTimePreciseSec() >= deadline then break end
    end
end

local function PumpScans()
    local start = type(GetTimePreciseSec) == "function" and GetTimePreciseSec()
    local deadline = start and start + 0.0015
    for _ = 1, #scanOrder do
        local key = table.remove(scanOrder, 1)
        local job = scans[key]
        local ok, done = pcall(RunBatch, job, deadline)
        if not ok or done then scans[key] = job.followup end
        if scans[key] then scanOrder[#scanOrder + 1] = key end
        if not ok and type(geterrorhandler) == "function" then geterrorhandler()(done) end
        if deadline and GetTimePreciseSec() >= deadline then break end
    end
    if start then
        AT.state.perf.scanPeak = math.max(AT.state.perf.scanPeak, GetTimePreciseSec() - start)
    end
    pumpScheduled = #scanOrder > 0
    if pumpScheduled then
        C_Timer.After(0, PumpScans)
    else
        local finished = onIdle
        onIdle = {}
        for callback in pairs(finished) do callback() end
    end
end

-- One step may be a single criterion or the next category. The step returns
-- true when the complete result is ready to publish, including empty scans.
function AT.RunSteps(key, batch, step, commit)
    if not C_Timer or type(C_Timer.After) ~= "function" then
        repeat until step()
        commit()
        AT.ScheduleRefresh()
        return
    end
    local job = { batch = batch, step = step, commit = commit }
    if scans[key] then
        scans[key].followup = job
        return
    end
    scanOrder[#scanOrder + 1] = key
    scans[key] = job
    if not pumpScheduled then
        pumpScheduled = true
        C_Timer.After(0, PumpScans)
    end
end

function AT.RunScan(key, count, batch, visit, commit)
    local index = 0
    AT.RunSteps(key, batch, function()
        index = index + 1
        if index <= count then visit(index) end
        return index >= count
    end, commit)
end

function AT.ScheduleRefresh()
    if AT.state.pendingRefresh then return end
    AT.state.pendingRefresh = true
    local function doRefresh()
        AT.state.pendingRefresh = false
        if AT.UI and AT.UI.RefreshIfVisible then
            pcall(AT.UI.RefreshIfVisible)
        end
        if AT.Poster and AT.Poster.RefreshIfVisible then
            pcall(AT.Poster.RefreshIfVisible)
        end
        if AT.HUD and AT.HUD.Refresh then
            pcall(AT.HUD.Refresh)
        end
    end
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0.25, doRefresh)
    else
        doRefresh()
    end
end

function AT.ScheduleHUDRefresh()
    if AT.state.pendingHUDRefresh then return end
    AT.state.pendingHUDRefresh = true
    local function doHUD()
        AT.state.pendingHUDRefresh = false
        if AT.HUD and AT.HUD.Refresh then
            pcall(AT.HUD.Refresh)
        end
    end
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0.2, doHUD)
    else
        doHUD()
    end
end
