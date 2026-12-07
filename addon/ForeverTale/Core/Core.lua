-- ForeverTale: Core Runtime, Secret-Value Safety Layer & SavedVariables Schema (v0.8.0)
-- Engineered for zero taint, minimal GC pressure, and WoW Forever 1.60.1 compatibility.

local ADDON_NAME, AC = ...
_G.ForeverTale = AC
_G.AzerothChronicle = AC

AC.ADDON_NAME = ADDON_NAME
AC.BRAND_ZH = "ForeverTale"
AC.BRAND_EN = "ForeverTale"
AC.VERSION = "1.6.2"
AC.SCHEMA_VERSION = 7
AC.MEDIA_PATH = "Interface\\AddOns\\" .. (ADDON_NAME or "ForeverTale") .. "\\Media\\"
AC.LOGO_TEXTURE = AC.MEDIA_PATH .. "Logo.tga"

-- Community & Feedback URLs (single source of truth; NGA slot reserved for upcoming post URL)
AC.COMMUNITY_LINKS = {
    curseforge = "https://wow.curseforge.com/projects/1844755",
    github     = "https://github.com/Tigerioo/ForeverTale/issues",
    repo       = "https://github.com/Tigerioo/ForeverTale",
    nga        = "",
}

-- Default passthrough locale table (overridden by Locales.lua right after load)
AC.L = setmetatable({}, {
    __index = function(_, key)
        return type(key) == "string" and key or tostring(key or "")
    end,
})

-- ============================================================================
-- 1. Secret Value & API Safety Helpers (WoW Forever 1.60.1 / 12.x Engine)
-- ============================================================================

function AC.IsSecret(v)
    if v == nil then
        return false
    end
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, v)
        return (not ok) or (secret == true)
    end
    return false
end

function AC.IsSafeValue(v)
    return not AC.IsSecret(v)
end

function AC.Readable(v)
    if AC.IsSecret(v) then
        return nil
    end
    return v
end

local function ReturnIfOk(ok, ...)
    if ok then
        return ...
    end
    return nil
end

function AC.SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    return ReturnIfOk(pcall(fn, ...))
end

function AC.SafeString(v, fallback)
    if not AC.IsSafeValue(v) then
        return fallback or ""
    end
    if type(v) == "string" then
        return v
    elseif type(v) == "number" then
        return tostring(v)
    end
    return fallback or ""
end

function AC.SafeNumber(v, fallback)
    if not AC.IsSafeValue(v) then
        return fallback or 0
    end
    if type(v) == "number" and v == v and v < math.huge and v > -math.huge then
        return v
    end
    local n = tonumber(v)
    return n or (fallback or 0)
end

function AC.SafeBool(v)
    if AC.IsSafeValue(v) and type(v) == "boolean" then
        return v
    end
    return nil
end

function AC.Now()
    return time()
end

function AC.DateKey(ts)
    return date("%Y-%m-%d", ts or time())
end

function AC.FormatDuration(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    if seconds >= 86400 then
        local isEn = (AC.IsEnglish and AC.IsEnglish()) == true
        local d = math.floor(seconds / 86400)
        local h = math.floor((seconds % 86400) / 3600)
        if d >= 100 or h == 0 then
            return isEn and string.format("%dd", d) or string.format("%d天", d)
        end
        return isEn and string.format("%dd %dh", d, h) or string.format("%d天%d小时", d, h)
    end
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    local s = seconds % 60
    if h > 0 then
        return string.format("%dh %dm", h, m)
    elseif m > 0 then
        return string.format("%dm %ds", m, s)
    else
        return string.format("%ds", s)
    end
end

function AC.FormatShortDuration(sec)
    sec = math.max(0, math.floor(sec or 0))
    if sec >= 86400 then
        local isEn = (AC.IsEnglish and AC.IsEnglish()) == true
        local d = math.floor(sec / 86400)
        local h = math.floor((sec % 86400) / 3600)
        if d >= 30 or h == 0 then
            return isEn and string.format("%dd", d) or string.format("%d天", d)
        end
        return isEn and string.format("%dd%dh", d, h) or string.format("%d天%dh", d, h)
    end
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

-- Smart playtime formatter for UI stats, cards & badges:
--   < 24h       -> "12.5h"
--   1d .. < 30d -> "3天5h" / "3d 5h" (whole days: "2天" / "2d")
--   30d .. <100 -> "42.5天" / "42.5d" (whole days: "30天" / "30d")
--   >= 100d     -> "160天" / "160d"
function AC.FormatPlayTime(seconds)
    seconds = math.max(0, tonumber(seconds) or 0)
    local hrs = seconds / 3600
    if hrs < 23.95 then
        return string.format("%.1fh", hrs)
    end
    local isEn = (AC.IsEnglish and AC.IsEnglish()) == true
    local roundedHours = math.floor(hrs + 0.5)
    local d = math.floor(roundedHours / 24)
    local h = roundedHours % 24
    if d < 30 then
        if h > 0 then
            return isEn and string.format("%dd %dh", d, h) or string.format("%d天%dh", d, h)
        end
        return isEn and string.format("%dd", d) or string.format("%d天", d)
    end
    local daysTenths = math.floor((seconds / 86400) * 10 + 0.5)
    if daysTenths >= 1000 then
        local wholeDays = math.floor(seconds / 86400 + 0.5)
        return isEn and string.format("%dd", wholeDays) or string.format("%d天", wholeDays)
    end
    if daysTenths % 10 == 0 then
        local wholeDays = math.floor(daysTenths / 10)
        return isEn and string.format("%dd", wholeDays) or string.format("%d天", wholeDays)
    end
    return isEn and string.format("%.1fd", daysTenths / 10) or string.format("%.1f天", daysTenths / 10)
end

function AC.FormatMoney(copper)
    copper = math.floor(copper or 0)
    local sign = copper < 0 and "-" or ""
    local absCopper = math.abs(copper)
    local g = math.floor(absCopper / 10000)
    local s = math.floor((absCopper % 10000) / 100)
    local c = absCopper % 100
    local isEn = (AC.IsEnglish and AC.IsEnglish()) == true
    if isEn then
        if g > 0 then
            if s > 0 and c > 0 then
                return string.format("%s%dg %ds %dc", sign, g, s, c)
            elseif s > 0 then
                return string.format("%s%dg %ds", sign, g, s)
            elseif c > 0 then
                return string.format("%s%dg %dc", sign, g, c)
            else
                return string.format("%s%dg", sign, g)
            end
        elseif s > 0 then
            return c > 0 and string.format("%s%ds %dc", sign, s, c) or string.format("%s%ds", sign, s)
        else
            return string.format("%s%dc", sign, c)
        end
    else
        if g > 0 then
            if s > 0 and c > 0 then
                return string.format("%s%d金%d银%d铜", sign, g, s, c)
            elseif s > 0 then
                return string.format("%s%d金%d银", sign, g, s)
            elseif c > 0 then
                return string.format("%s%d金%d铜", sign, g, c)
            else
                return string.format("%s%d金", sign, g)
            end
        elseif s > 0 then
            return c > 0 and string.format("%s%d银%d铜", sign, s, c) or string.format("%s%d银", sign, s)
        else
            return string.format("%s%d铜", sign, c)
        end
    end
end

function AC.FormatSignedMoney(copper)
    copper = math.floor(copper or 0)
    if copper > 0 then
        return "+" .. AC.FormatMoney(copper)
    end
    return AC.FormatMoney(copper)
end

-- Compact money for tight UI slots (cards/tiles/progress bars): drops copper once >= 10g, silver once >= 1000g
function AC.FormatCompactMoney(copper)
    copper = math.floor(copper or 0)
    local absCopper = math.abs(copper)
    if absCopper < 100000 then
        return AC.FormatMoney(copper)
    end
    local sign = copper < 0 and "-" or ""
    local g = math.floor(absCopper / 10000)
    local s = math.floor((absCopper % 10000) / 100)
    local isEn = (AC.IsEnglish and AC.IsEnglish()) == true
    if g >= 1000 or s == 0 then
        return isEn and string.format("%s%dg", sign, g) or string.format("%s%d金", sign, g)
    end
    return isEn and string.format("%s%dg %ds", sign, g, s) or string.format("%s%d金%d银", sign, g, s)
end

function AC.Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(AC.L["|cFFC89B3C[ForeverTale]|r "] .. tostring(msg))
    end
end

function AC.GetClassColorRGB(classToken)
    local token = classToken
    if not token then
        local _, ct = AC.SafeCall(UnitClass, "player")
        token = AC.SafeString(ct, "")
    end
    if C_ClassColor and C_ClassColor.GetClassColor and token ~= "" then
        local c = AC.SafeCall(C_ClassColor.GetClassColor, token)
        if c and AC.IsSafeValue(c.r) then
            return c.r, c.g, c.b
        end
    end
    if RAID_CLASS_COLORS and token ~= "" and RAID_CLASS_COLORS[token] then
        local c = RAID_CLASS_COLORS[token]
        return c.r, c.g, c.b
    end
    return 0.95, 0.78, 0.35
end

-- ============================================================================
-- 2. Cross-Flavor Compatibility Helpers (Forever 1.60.1 / Classic / Retail)
-- ============================================================================

function AC.GetGameFlavor()
    local _, _, _, tocVersion = GetBuildInfo()
    tocVersion = tocVersion or 0
    if tocVersion >= 16000 and tocVersion < 17000 then
        return "forever"
    elseif tocVersion >= 120000 then
        return "retail"
    elseif tocVersion >= 11000 and tocVersion < 16000 then
        return "classic_era"
    elseif tocVersion >= 40000 and tocVersion < 50000 then
        return "cata"
    elseif tocVersion >= 30000 and tocVersion < 40000 then
        return "wrath"
    end
    return "wow_" .. tostring(tocVersion)
end

function AC.GetRealmSafe()
    local r = AC.SafeString(AC.SafeCall(GetRealmName), "")
    if r == "" then
        r = AC.SafeString(AC.SafeCall(GetNormalizedRealmName), "")
    end
    return r ~= "" and r or AC.L["无限服"]
end

-- WoW Forever 1.60.1 surname-aware & secret-safe unit name reader
function AC.GetUnitFullNameSafe(unit)
    if type(UnitName) ~= "function" then
        return "", ""
    end
    local rawName, rawSecond = AC.SafeCall(UnitName, unit or "player")
    if AC.IsSecret(rawName) or AC.IsSecret(rawSecond) then
        return "", ""
    end
    local name = (type(rawName) == "string") and rawName or ""
    if name == "" or name == UNKNOWNOBJECT then
        return "", ""
    end
    local sep = " "
    if Constants and Constants.CharacterNameSeparatorConsts and type(Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR) == "string"
        and Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR ~= "" then
        sep = Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR
    end
    local sepPos = name:find(sep, 1, true)
    if sepPos and sepPos > 1 then
        return name, name:sub(1, sepPos - 1)
    end
    local second = (type(rawSecond) == "string") and rawSecond or ""
    if second ~= "" then
        -- On WoW Forever 1.60.1, UnitName's 2nd return for same-realm units can be a surname rather than realm
        if AC.GetGameFlavor and AC.GetGameFlavor() == "forever" then
            return name .. sep .. second, name
        end
        return name .. "-" .. second:gsub("[%s%-]", ""), name
    end
    return name, name
end

-- Capital cities excluded from wilderness adventure footprints
AC.CAPITAL_CITY_MAP_IDS = {
    [1453] = true, -- Stormwind City / 暴风城
    [1454] = true, -- Orgrimmar / 奥格瑞玛
    [1455] = true, -- Ironforge / 铁炉堡
    [1456] = true, -- Thunder Bluff / 雷霆崖
    [1457] = true, -- Darnassus / 达纳苏斯
    [1458] = true, -- Undercity / 幽暗城
    [84]   = true, -- Stormwind (Retail ID)
    [85]   = true, -- Orgrimmar (Retail ID)
    [87]   = true, -- Ironforge (Retail ID)
    [88]   = true, -- Thunder Bluff (Retail ID)
    [89]   = true, -- Darnassus (Retail ID)
    [90]   = true, -- Undercity (Retail ID)
    [103]  = true, -- The Exodar / 埃索达
    [110]  = true, -- Silvermoon City / 银月城
    [111]  = true, -- Shattrath City / 沙塔斯城
    [125]  = true, -- Dalaran / 达拉然
    [1947] = true, -- The Exodar (Classic)
    [1954] = true, -- Silvermoon City (Classic)
    [1955] = true, -- Shattrath City (Classic)
}

AC.CAPITAL_CITY_NAMES = {
    ["暴风城"] = true, ["Stormwind City"] = true, ["Stormwind"] = true,
    ["铁炉堡"] = true, ["Ironforge"] = true,
    ["达纳苏斯"] = true, ["Darnassus"] = true,
    ["奥格瑞玛"] = true, ["Orgrimmar"] = true,
    ["幽暗城"] = true, ["Undercity"] = true,
    ["雷霆崖"] = true, ["Thunder Bluff"] = true,
    ["埃索达"] = true, ["The Exodar"] = true,
    ["银月城"] = true, ["Silvermoon City"] = true,
    ["沙塔斯城"] = true, ["Shattrath City"] = true,
    ["达拉然"] = true, ["Dalaran"] = true,
}

function AC.IsCapitalCity(mapId, zoneName)
    if type(mapId) == "number" and mapId > 0 and AC.CAPITAL_CITY_MAP_IDS[mapId] then
        return true
    end
    if type(zoneName) == "string" and zoneName ~= "" then
        if AC.CAPITAL_CITY_NAMES[zoneName] then
            return true
        end
        if C_Map and C_Map.GetMapInfo and type(mapId) == "number" and mapId > 0 then
            local info = AC.SafeCall(C_Map.GetMapInfo, mapId)
            if type(info) == "table" and AC.IsSafeValue(info.name) and AC.CAPITAL_CITY_NAMES[info.name] then
                return true
            end
        end
    end
    return false
end

function AC.ResolveCanonicalZone(mapId, fallbackZone)
    local resolvedId = (type(mapId) == "number" and mapId > 0) and mapId or 0
    local resolvedName = ""
    if resolvedId > 0 and C_Map and C_Map.GetMapInfo then
        local curId = resolvedId
        for _ = 1, 6 do
            local info = AC.SafeCall(C_Map.GetMapInfo, curId)
            if type(info) ~= "table" or not AC.IsSafeValue(info.name) then
                break
            end
            local mt = AC.IsSafeValue(info.mapType) and info.mapType or nil
            local inInst = (type(IsInInstance) == "function") and (AC.SafeBool(AC.SafeCall(IsInInstance)) == true) or false
            -- Climb out of Micro (5) / Orphan (6) indoor sub-maps (and non-instance indoor halls mt==4) to parent Zone (3)
            if (mt == 5 or mt == 6 or (mt == 4 and not inInst)) and AC.IsSafeValue(info.parentMapID) and type(info.parentMapID) == "number" and info.parentMapID > 0 then
                curId = info.parentMapID
            else
                resolvedId = curId
                if type(info.name) == "string" and info.name ~= "" then
                    resolvedName = info.name
                end
                break
            end
        end
    end
    if resolvedName == "" then
        resolvedName = AC.SafeString(fallbackZone, "")
    end
    if resolvedName == "" then
        resolvedName = AC.L["未知区域"]
    end
    return resolvedId, resolvedName
end

function AC.GetPlayerMapInfo()
    local rawMapID = 0
    if C_Map and C_Map.GetBestMapForUnit then
        local id = AC.SafeCall(C_Map.GetBestMapForUnit, "player")
        if AC.IsSafeValue(id) and type(id) == "number" then
            rawMapID = id
        end
    end
    local rawZone = AC.SafeString(AC.SafeCall(GetRealZoneText) or AC.SafeCall(GetZoneText), "")
    local subzone = AC.SafeString(AC.SafeCall(GetSubZoneText), "")
    local mapID, zone = AC.ResolveCanonicalZone(rawMapID, rawZone)

    -- Preserve indoor room name (e.g. "湖畔镇大厅" / "湖畔镇旅店") strictly in subzone
    if zone ~= "" and rawZone ~= "" and rawZone ~= zone then
        subzone = rawZone
    end
    return mapID, zone, subzone
end

-- Safely fetch normalized outdoor map coordinates (0..1, 0..1) via C_Map.GetPlayerMapPosition.
-- Returns nil, nil inside instances where Blizzard restricts player position.
function AC.GetPlayerMapPositionSafe(mapID)
    if not mapID or mapID <= 0 then
        return nil, nil
    end
    if not (C_Map and type(C_Map.GetPlayerMapPosition) == "function") then
        return nil, nil
    end
    local pos = AC.SafeCall(C_Map.GetPlayerMapPosition, mapID, "player")
    if type(pos) ~= "table" or type(pos.GetXY) ~= "function" then
        return nil, nil
    end
    local ok, x, y = pcall(pos.GetXY, pos)
    if not ok or not AC.IsSafeValue(x) or not AC.IsSafeValue(y) then
        return nil, nil
    end
    x = tonumber(x)
    y = tonumber(y)
    if not x or not y or x <= 0 or x > 1 or y <= 0 or y > 1 then
        return nil, nil
    end
    return math.floor(x * 10000 + 0.5) / 10000, math.floor(y * 10000 + 0.5) / 10000
end

function AC.GetQuestTitleSafe(questID)
    if not questID or questID <= 0 then
        return AC.L["未知任务"]
    end
    if AC.charDB and AC.charDB.questTitles and AC.charDB.questTitles[questID] then
        return AC.charDB.questTitles[questID]
    end
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local title = AC.SafeCall(C_QuestLog.GetTitleForQuestID, questID)
        if AC.IsSafeValue(title) and type(title) == "string" and title ~= "" then
            return title
        end
    end
    if C_QuestLog and C_QuestLog.GetQuestInfo then
        local title = AC.SafeCall(C_QuestLog.GetQuestInfo, questID)
        if AC.IsSafeValue(title) and type(title) == "string" and title ~= "" then
            return title
        end
    end
    return AC.L["任务 #"] .. tostring(questID)
end

function AC.IsPlayerAFK()
    return AC.SafeBool(AC.SafeCall(UnitIsAFK, "player")) == true
end

function AC.ParseNpcIDFromGUID(guid)
    if not AC.IsSafeValue(guid) or type(guid) ~= "string" then
        return 0
    end
    local unitType, _, _, _, _, npcID = strsplit("-", guid)
    if unitType == "Creature" or unitType == "Vehicle" then
        return tonumber(npcID) or 0
    end
    return 0
end

-- ============================================================================
-- 3. SavedVariables Initialization & Schema Migration
-- ============================================================================

local DEFAULT_SETTINGS = {
    autoScreenshot = false,          -- Master switch (opt-in, default OFF to respect disk space)
    autoScreenshotOnLevelUp = false, -- Legacy alias kept in sync for backward compatibility
    autoShotLevelUp = true,          -- Capture level-up golden burst
    autoShotBossFirst = true,        -- Capture dungeon/raid final-boss first kill
    autoShotBossAll = false,         -- Capture every dungeon/raid boss kill
    autoShotPvpFirstKill = true,     -- Capture first open-world kill per enemy player (excludes BG/arena/instance)
    autoShotPvpRevenge = true,       -- Capture open-world revenge kill on a tracked rival (excludes BG/arena/instance)
    autoShotHeritage = true,         -- Capture Heritage / zone exploration achievements
    trackZoneIntervalSec = 15,
    showMinimapButton = true,
    minimapAngle = 220,
    hudMode = "card",       -- "card" | "off"
    hudLocked = false,
    hudCombatFade = true,
    hudOpacity = 1.0,       -- Normal non-combat HUD opacity (1.0 / 0.85 / 0.70)
    hudDynamicMode = true,  -- Auto-switch HUD theme & metrics in Dungeon / Raid / Battleground / Flight Taxi
    hudRunSummary = true,   -- Print concise chat recap when leaving Dungeon / Raid / Battleground
    alertCeremony = false,  -- Tier 1: Level-Up & Boss modal (opt-in so casual players aren't interrupted)
    alertBanner = true,     -- Tier 2: Heritage / Milestone celebration banner
    alertPill = true,       -- Tier 3: Login recommendation / Nearby exploration nudge
    alertExploreRadar = true, -- Tier 3: Nearby Exploration Radar when current zone >= 75%
    alertRivalRadar = true,   -- Full-screen crimson highlight when an enemy-faction PvP Rival appears nearby
    alertCompanionReunion = true, -- Warm toast & chat reminder when grouping again with a past dungeon/party teammate
    alertSound = true,        -- Master audio toggle
    soundGlory = true,        -- Group 1: Achievements, Wax Seals, Heritage, Boss First-Kill, Level-Up
    soundRadar = true,        -- Group 2: Rival Alert, Instance Cap Warning, Companion Reunion, Long Flight Landing
    soundSubtle = true,       -- Group 3: Wardrobe +1, Exploration Radar, 90% Sprint, Run Recap
    soundUI = true,           -- Group 4: Journal Book Open/Close, Tab Flip, Wax Seal Stamp, Outfit Try-On, Save
    soundCombatMute = true,   -- Suppress non-urgent audio cues while in combat
    soundChannel = "SFX",     -- "SFX" (respects SFX slider; urgent alerts escalate to Master) | "Master" | "Dialog"
    guildAnnounce = true,     -- Guild chat celebration on level-up / heritage / boss first-kill / goal / rival revenge (20s cooldown)
    showUpdatePopup = true,   -- Show once-per-version What's New popup after login
    itemTooltipHistory = true,-- Show gear acquisition time & companionship stats in item tooltips
    beastTooltipHint = true,  -- Hunter-only wild beast tooltip: unlearned pet skills & notable rare codex hints
    navRouteLines = true,     -- Draw road-following navigation polylines on WorldMap & Minimap
    navExternalBridge = true, -- Auto-bridge to Polestar / Shortest Path Forever public API when installed
    lastSeenChangelogVersion = "",
    onboardingDone = false,   -- 3-step first-open guide
    locale = "auto",        -- "auto" | "zh" | "en"
}

local function DeepCopyTable(src, seen)
    if type(src) ~= "table" then
        return src
    end
    seen = seen or {}
    if seen[src] then
        return seen[src]
    end
    local copy = {}
    seen[src] = copy
    for k, v in pairs(src) do
        copy[DeepCopyTable(k, seen)] = DeepCopyTable(v, seen)
    end
    return copy
end

local function HasAnyKey(tbl)
    return type(tbl) == "table" and next(tbl) ~= nil
end

function AC.GetSetting(key)
    if ForeverTaleDB and ForeverTaleDB.settings and ForeverTaleDB.settings[key] ~= nil then
        return ForeverTaleDB.settings[key]
    end
    return DEFAULT_SETTINGS[key]
end

function AC.SetSetting(key, val)
    if ForeverTaleDB and ForeverTaleDB.settings then
        ForeverTaleDB.settings[key] = val
        if key == "autoScreenshot" then
            ForeverTaleDB.settings.autoScreenshotOnLevelUp = val == true
        elseif key == "autoScreenshotOnLevelUp" then
            ForeverTaleDB.settings.autoScreenshot = val == true
        end
    end
end

-- ============================================================================
-- 3b. Open-World Detection & Unified Auto-Screenshot Scheduler
-- ============================================================================

local AUTO_SHOT_COOLDOWN_SEC = 10
local lastAutoShotMono = -999

local AUTO_SHOT_RULES = {
    level_up       = { setting = "autoShotLevelUp",      delay = 0.4, openWorldOnly = false },
    boss_first     = { setting = "autoShotBossFirst",    delay = 1.0, openWorldOnly = false },
    boss_all       = { setting = "autoShotBossAll",      delay = 1.0, openWorldOnly = false },
    pvp_first_kill = { setting = "autoShotPvpFirstKill", delay = 0.5, openWorldOnly = true  },
    pvp_revenge    = { setting = "autoShotPvpRevenge",   delay = 0.5, openWorldOnly = true  },
    heritage       = { setting = "autoShotHeritage",     delay = 0.8, openWorldOnly = false },
}

local function GetMonoTime()
    if type(GetTime) == "function" then
        return AC.SafeNumber(AC.SafeCall(GetTime), AC.Now())
    end
    return AC.Now()
end

function AC.IsInOpenWorld()
    if type(IsInInstance) == "function" then
        local inInst, instType = AC.SafeCall(IsInInstance)
        if inInst == true or (type(instType) == "string" and instType ~= "" and instType ~= "none") then
            return false
        end
    end
    if type(UnitInBattleground) == "function" then
        local bg = AC.SafeCall(UnitInBattleground, "player")
        if bg ~= nil and bg ~= false then
            return false
        end
    end
    if C_PvP and type(C_PvP.IsBattleground) == "function" then
        local inBg = AC.SafeBool(AC.SafeCall(C_PvP.IsBattleground))
        if inBg == true then
            return false
        end
    end
    return true
end

function AC.ResetAutoScreenshotCooldown()
    lastAutoShotMono = -999
end

function AC.TryAutoScreenshot(kind, opts)
    local rule = AUTO_SHOT_RULES[kind]
    if not rule then
        return false, "unknown_kind"
    end
    if not AC.GetSetting("autoScreenshot") then
        return false, "disabled"
    end
    if not AC.GetSetting(rule.setting) then
        return false, "rule_disabled"
    end
    if rule.openWorldOnly and not AC.IsInOpenWorld() then
        return false, "not_open_world"
    end
    if type(Screenshot) ~= "function" then
        return false, "api_unavailable"
    end

    local nowMono = GetMonoTime()
    if (nowMono - lastAutoShotMono) < AUTO_SHOT_COOLDOWN_SEC then
        return false, "cooldown"
    end
    -- Claim cooldown immediately to prevent duplicate captures on simultaneous events
    lastAutoShotMono = nowMono

    local delay = (opts and opts.delay) or rule.delay or 0.5
    local label = opts and opts.label or nil
    local milestone = opts and opts.milestone or nil

    local function DoCapture()
        local ok = pcall(Screenshot)
        if ok then
            local tag = date("%m%d%y_%H%M%S", AC.Now())
            if milestone and type(milestone) == "table" then
                milestone.detail = milestone.detail or {}
                milestone.detail.screenshotTag = tag
            end
            if label and label ~= "" then
                AC.Print(string.format(AC.L["|cFF4ADE80[自动留影]|r 已定格「%s」（保存于魔兽 Screenshots 目录）"], label))
            end
        end
    end

    if C_Timer and type(C_Timer.After) == "function" and delay > 0 then
        C_Timer.After(delay, DoCapture)
    else
        DoCapture()
    end
    return true, "scheduled"
end

function AC.InitDB()
    -- Seamless in-memory migration if legacy AzerothChronicleDB is loaded alongside ForeverTale
    if (not ForeverTaleDB or not HasAnyKey(ForeverTaleDB.characters))
        and type(_G.AzerothChronicleDB) == "table"
        and HasAnyKey(_G.AzerothChronicleDB.characters) then
        ForeverTaleDB = DeepCopyTable(_G.AzerothChronicleDB)
    end
    if (not ForeverTaleCharDB or not HasAnyKey(ForeverTaleCharDB))
        and type(_G.AzerothChronicleCharDB) == "table"
        and HasAnyKey(_G.AzerothChronicleCharDB) then
        ForeverTaleCharDB = DeepCopyTable(_G.AzerothChronicleCharDB)
    end

    ForeverTaleDB = ForeverTaleDB or {}
    ForeverTaleDB.schemaVersion = AC.SCHEMA_VERSION
    ForeverTaleDB.addonVersion = AC.VERSION
    ForeverTaleDB.settings = ForeverTaleDB.settings or {}
    -- Preserve legacy /ft screenshot opt-in for upgrading players without overwriting explicit choices
    if ForeverTaleDB.settings.autoScreenshot == nil and ForeverTaleDB.settings.autoScreenshotOnLevelUp == true then
        ForeverTaleDB.settings.autoScreenshot = true
    end
    for k, v in pairs(DEFAULT_SETTINGS) do
        if ForeverTaleDB.settings[k] == nil then
            ForeverTaleDB.settings[k] = v
        end
    end
    -- Migrate deprecated "ribbon" mode cleanly to "card"
    if ForeverTaleDB.settings.hudMode == "ribbon" then
        ForeverTaleDB.settings.hudMode = "card"
    end
    ForeverTaleDB.characters = ForeverTaleDB.characters or {}
    ForeverTaleDB.hunterPetDiscoveries = ForeverTaleDB.hunterPetDiscoveries or {}

    local guid = AC.SafeString(AC.SafeCall(UnitGUID, "player"), "")
    local fullName = select(1, AC.GetUnitFullNameSafe("player"))
    local name = (fullName ~= "" and fullName) or AC.SafeString(AC.SafeCall(UnitName, "player"), "Unknown")
    local realm = AC.GetRealmSafe()
    if guid == "" then
        guid = realm .. "-" .. name
    end

    local classLocalized, classToken = AC.SafeCall(UnitClass, "player")
    local raceLocalized = AC.SafeCall(UnitRace, "player")
    local faction = AC.SafeCall(UnitFactionGroup, "player")

    AC.charKey = guid
    local db = ForeverTaleDB.characters[guid]
    if not db then
        db = {
            meta = {
                charGuid = guid,
                name = name,
                realm = realm,
                faction = AC.SafeString(faction, "Neutral"),
                race = AC.SafeString(raceLocalized, ""),
                classToken = AC.SafeString(classToken, ""),
                className = AC.SafeString(classLocalized, ""),
                flavor = AC.GetGameFlavor(),
                createdAt = AC.Now(),
            },
            nextEventId = 1,
            summary = {
                currentLevel = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 1),
                totalPlayedSec = 0,
                levelPlayedSec = 0,
                totalKills = 0,
                totalDeaths = 0,
                totalQuests = 0,
                lastMoney = AC.SafeNumber(AC.SafeCall(GetMoney), 0),
                levelZoneSeconds = {},
                levelQuests = 0,
                levelKills = 0,
                levelDeaths = 0,
                levelGoldDelta = 0,
                highestGoldSeen = AC.SafeNumber(AC.SafeCall(GetMoney), 0),
                highestItemQualitySeen = 0,
                bossFirstKills = {},
                totalFlights = 0,
                totalFlightSeconds = 0,
                legacyTotal = 0,
                legacyCompleted = 0,
                legacyPointsTotal = 0,
                legacyPointsCompleted = 0,
                zoneExploreTotal = 0,
                zoneExploreCompleted = 0,
                restedXP = 0,
                xpCur = 0,
                xpMax = 0,
                isResting = false,
                restedSavedAt = 0,
                lastLogoutAt = 0,
            },
            sessions = {},
            levelHistory = {},
            zoneSessions = {},
            questEvents = {},
            combatStats = {},
            deathRecords = {},
            goldLedger = {},
            milestones = {},
            partyTime = {},
            flightRecords = {},
            legacySnapshot = {},
            legacyUnlocks = {},
            gearCatalog = {},
            gearHistory = {},
            armorySnapshot = {},
            serverProfile = {},
            charSheet = {},
            goals = { active = nil, history = {}, hudDisplay = true },
            rivals = {},
            pvpData = { kills = {}, matches = {}, duels = {}, duelStreak = 0, duelBestStreak = 0 },
            hunterPets = { roster = {}, learnedSkills = {}, tamedNotable = {}, wishlist = {} },
        }
        ForeverTaleDB.characters[guid] = db
    else
        db.meta.name = name
        if (realm ~= "无限服" and realm ~= "WoW Forever") or (db.meta.realm or "") == "" then
            db.meta.realm = realm
        end
        db.meta.flavor = AC.GetGameFlavor()
        db.meta.className = AC.SafeString(classLocalized, db.meta.className)
        db.meta.classToken = AC.SafeString(classToken, db.meta.classToken)
        db.meta.faction = AC.SafeString(faction, db.meta.faction)
        db.meta.race = AC.SafeString(raceLocalized, db.meta.race)

        -- Backfill new v0.4.0+ summary fields safely
        local s = db.summary
        s.levelZoneSeconds = s.levelZoneSeconds or {}
        s.levelQuests = s.levelQuests or 0
        s.levelKills = s.levelKills or 0
        s.levelDeaths = s.levelDeaths or 0
        s.levelGoldDelta = s.levelGoldDelta or 0
        s.highestGoldSeen = s.highestGoldSeen or s.lastMoney or 0
        s.highestItemQualitySeen = s.highestItemQualitySeen or 0
        s.bossFirstKills = s.bossFirstKills or {}
        s.totalFlights = s.totalFlights or 0
        s.totalFlightSeconds = s.totalFlightSeconds or 0
        s.legacyTotal = s.legacyTotal or 0
        s.legacyCompleted = s.legacyCompleted or 0
        s.legacyPointsTotal = s.legacyPointsTotal or 0
        s.legacyPointsCompleted = s.legacyPointsCompleted or 0
        s.zoneExploreTotal = s.zoneExploreTotal or 0
        s.zoneExploreCompleted = s.zoneExploreCompleted or 0
        s.restedXP = s.restedXP or 0
        s.xpCur = s.xpCur or 0
        s.xpMax = s.xpMax or 0
        if s.isResting == nil then s.isResting = false end
        s.restedSavedAt = s.restedSavedAt or 0
        s.lastLogoutAt = s.lastLogoutAt or 0
        db.partyTime = db.partyTime or {}
        db.flightRecords = db.flightRecords or {}
        db.legacySnapshot = db.legacySnapshot or {}
        db.legacyUnlocks = db.legacyUnlocks or {}
        db.gearCatalog = db.gearCatalog or {}
        db.gearHistory = db.gearHistory or {}
        db.armorySnapshot = db.armorySnapshot or {}
        db.serverProfile = db.serverProfile or {}
        db.charSheet = db.charSheet or {}
        db.goals = db.goals or { active = nil, history = {}, hudDisplay = true }
        db.goals.history = db.goals.history or {}
        if db.goals.hudDisplay == nil then db.goals.hudDisplay = true end
        db.rivals = db.rivals or {}
        db.pvpData = db.pvpData or { kills = {}, matches = {}, duels = {}, duelStreak = 0, duelBestStreak = 0 }
        db.pvpData.kills = db.pvpData.kills or {}
        db.pvpData.matches = db.pvpData.matches or {}
        db.pvpData.duels = db.pvpData.duels or {}
        db.hunterPets = db.hunterPets or { roster = {}, learnedSkills = {}, tamedNotable = {}, wishlist = {} }
        db.hunterPets.roster = db.hunterPets.roster or {}
        db.hunterPets.learnedSkills = db.hunterPets.learnedSkills or {}
        db.hunterPets.tamedNotable = db.hunterPets.tamedNotable or {}
        db.hunterPets.wishlist = db.hunterPets.wishlist or {}
    end

    AC.db = db
    ForeverTaleCharDB = ForeverTaleCharDB or {
        activeQuests = {},
        questTitles = {},
        uiPos = nil,
        hudCardPos = nil,
    }
    ForeverTaleCharDB.activeQuests = ForeverTaleCharDB.activeQuests or {}
    ForeverTaleCharDB.questTitles = ForeverTaleCharDB.questTitles or {}
    AC.charDB = ForeverTaleCharDB
    return db
end

function AC.NextEventId()
    local id = AC.db.nextEventId or 1
    AC.db.nextEventId = id + 1
    return id
end

-- ============================================================================
-- 4. Lightweight Event Dispatcher + Telemetry Counter
-- ============================================================================

AC.eventFrame = CreateFrame("Frame", "ForeverTaleEventFrame")
AC.handlers = {}
AC.metrics = {
    eventsDispatched = 0,
    hudRefreshes = 0,
}

function AC.RegisterEvent(event, fn)
    if not AC.handlers[event] then
        AC.handlers[event] = {}
        local ok = pcall(AC.eventFrame.RegisterEvent, AC.eventFrame, event)
        if not ok then
            return false
        end
    end
    table.insert(AC.handlers[event], fn)
    return true
end

AC.eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = AC.handlers[event]
    if not list then
        return
    end
    AC.metrics.eventsDispatched = AC.metrics.eventsDispatched + 1
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok and AC.DEBUG then
            AC.Print("Event error [" .. tostring(event) .. "]: " .. tostring(err))
        end
    end
end)

function AC.GetPerformanceStats()
    local memKB = 0
    if type(UpdateAddOnMemoryUsage) == "function" and type(GetAddOnMemoryUsage) == "function" then
        pcall(UpdateAddOnMemoryUsage)
        local kb = AC.SafeCall(GetAddOnMemoryUsage, AC.ADDON_NAME)
        memKB = AC.SafeNumber(kb, 0)
    end
    local dbRows = 0
    if AC.db then
        dbRows = #(AC.db.sessions or {})
            + #(AC.db.levelHistory or {})
            + #(AC.db.zoneSessions or {})
            + #(AC.db.questEvents or {})
            + #(AC.db.deathRecords or {})
            + #(AC.db.goldLedger or {})
            + #(AC.db.milestones or {})
            + #(AC.db.flightRecords or {})
    end
    return {
        memKB = memKB,
        events = AC.metrics.eventsDispatched,
        hudRefreshes = AC.metrics.hudRefreshes,
        storedRows = dbRows,
    }
end

-- ============================================================================
-- 5. On-Demand Sub-Addon Loader (ForeverTale_Pets: Strictly Hunter-Only LoD)
-- ============================================================================

function AC.IsCharacterHunter(charKey)
    if AC.HunterPets and AC.HunterPets.IsCharacterHunter then
        return AC.HunterPets.IsCharacterHunter(charKey)
    end
    local db, isLive
    if AC.Analytics and AC.Analytics.GetCharacterDB then
        db, isLive = AC.Analytics.GetCharacterDB(charKey)
    else
        db, isLive = AC.db, (not charKey or charKey == AC.charKey)
    end
    if isLive and type(UnitClass) == "function" then
        local _, token = AC.SafeCall(UnitClass, "player")
        if AC.IsSafeValue(token) and type(token) == "string" then
            return token == "HUNTER"
        end
    end
    return (db and db.meta and db.meta.classToken == "HUNTER") == true
end

function AC.EnsureHunterPetsLoaded()
    if AC.HunterPets and AC.HunterPetsData and AC.VisualViews and AC.VisualViews.BuildHunterPetsView then
        return true
    end
    local isLoaded = false
    if C_AddOns and type(C_AddOns.IsAddOnLoaded) == "function" then
        local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, "ForeverTale_Pets")
        isLoaded = ok and loaded == true
    elseif type(IsAddOnLoaded) == "function" then
        local ok, loaded = pcall(IsAddOnLoaded, "ForeverTale_Pets")
        isLoaded = ok and loaded == true
    end
    if not isLoaded then
        if C_AddOns and type(C_AddOns.LoadAddOn) == "function" then
            pcall(C_AddOns.LoadAddOn, "ForeverTale_Pets")
        elseif type(LoadAddOn) == "function" then
            pcall(LoadAddOn, "ForeverTale_Pets")
        end
    end
    return (AC.HunterPets ~= nil and AC.HunterPetsData ~= nil)
end
