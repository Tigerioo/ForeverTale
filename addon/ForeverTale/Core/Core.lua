-- ForeverTale: Core Runtime, Secret-Value Safety Layer & SavedVariables Schema (v0.8.0)
-- Engineered for zero taint, minimal GC pressure, and WoW Forever 1.60.1 compatibility.

local ADDON_NAME, AC = ...
_G.ForeverTale = AC
_G.AzerothChronicle = AC

AC.ADDON_NAME = ADDON_NAME
AC.BRAND_ZH = "ForeverTale"
AC.BRAND_EN = "ForeverTale"
AC.VERSION = "1.7.2"
AC.DISPLAY_VERSION = AC.VERSION
AC.SCHEMA_VERSION = 8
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
    local n = tonumber(v)
    if n and n == n and n < math.huge and n > -math.huge then return n end
    return fallback or 0
end

-- Event counters must distinguish a legitimate zero from a failed/protected read.
function AC.ReadCounter(v)
    local n = AC.SafeNumber(v, -1)
    if n >= 0 and n == math.floor(n) then return n end
    return nil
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

-- Crisp Blizzard native inline coin icons (0 KB, ~45% narrower than Chinese text -> eliminates card truncation!)
local COIN_GOLD   = "|TInterface\\MoneyFrame\\UI-GoldIcon:11:11:1:0|t"
local COIN_SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:11:11:1:0|t"
local COIN_COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:11:11:1:0|t"

function AC.FormatRichMoney(copper, compact)
    copper = math.floor(copper or 0)
    local sign = copper < 0 and "-" or ""
    local absCopper = math.abs(copper)
    local g = math.floor(absCopper / 10000)
    local s = math.floor((absCopper % 10000) / 100)
    local c = absCopper % 100
    if g > 0 then
        if compact then
            if g >= 1000 or s == 0 then
                return string.format("%s%d%s", sign, g, COIN_GOLD)
            end
            return string.format("%s%d%s %d%s", sign, g, COIN_GOLD, s, COIN_SILVER)
        end
        if s > 0 and c > 0 then
            return string.format("%s%d%s %d%s %d%s", sign, g, COIN_GOLD, s, COIN_SILVER, c, COIN_COPPER)
        elseif s > 0 then
            return string.format("%s%d%s %d%s", sign, g, COIN_GOLD, s, COIN_SILVER)
        elseif c > 0 then
            return string.format("%s%d%s %d%s", sign, g, COIN_GOLD, c, COIN_COPPER)
        else
            return string.format("%s%d%s", sign, g, COIN_GOLD)
        end
    elseif s > 0 then
        if compact or c == 0 then
            return string.format("%s%d%s", sign, s, COIN_SILVER)
        end
        return string.format("%s%d%s %d%s", sign, s, COIN_SILVER, c, COIN_COPPER)
    else
        return string.format("%s%d%s", sign, c, COIN_COPPER)
    end
end

function AC.FormatSignedRichMoney(copper, compact)
    copper = math.floor(copper or 0)
    if copper > 0 then
        return "+" .. AC.FormatRichMoney(copper, compact)
    end
    return AC.FormatRichMoney(copper, compact)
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
    guildAnnounce = false,    -- Explicit opt-in on new installs. Keep existing choices.
    quietMode = false,        -- Pause automatic interruptions without rewriting individual preferences.
    showUpdatePopup = true,   -- Show once-per-version What's New popup after login
    itemTooltipHistory = true,-- Show gear acquisition time & companionship stats in item tooltips
    beastTooltipHint = true,  -- Hunter-only wild beast tooltip: unlearned pet skills & notable rare codex hints
    navRouteLines = true,     -- Draw road-following navigation polylines on WorldMap & Minimap
    navWorldPins = true,      -- Show read-only unexplored fog pins on WorldMap (click to navigate)
    navExternalBridge = true, -- Auto-bridge to Polestar / Shortest Path Forever public API when installed
    lastSeenChangelogVersion = "",
    onboardingDone = false,   -- 3-step first-open guide
    uiTheme = "obsidian",
    journalScale = 1,
    adviceMode = "auto",      -- auto | explore | dungeon | goal | off
    posterMasked = false,     -- Omit identity, free text and money on the postcard itself.
    posterNotes = "featured", -- featured | latest | off
    reducedMotion = false,    -- Disable GPU micro-animations when true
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
    if type(ForeverTaleDB) == "table" and type(ForeverTaleDB.settings) == "table" and ForeverTaleDB.settings[key] ~= nil then
        return ForeverTaleDB.settings[key]
    end
    return DEFAULT_SETTINGS[key]
end

function AC.SetSetting(key, val)
    if not AC.storageError and type(ForeverTaleDB) == "table" and type(ForeverTaleDB.settings) == "table" then
        ForeverTaleDB.settings[key] = val
        if key == "autoScreenshot" then
            ForeverTaleDB.settings.autoScreenshotOnLevelUp = val == true
        elseif key == "autoScreenshotOnLevelUp" then
            ForeverTaleDB.settings.autoScreenshot = val == true
        end
        if key == "locale" and AC.MarkDirty then
            AC.MarkDirty("meta")
        end
    end
end

-- ============================================================================
-- 3a. Dirty-Epoch Reactive Cache Bus (Zero-Allocation Epoch Tracking)
-- ============================================================================

AC.Epochs = {
    all = 1,
    gold = 1,
    xp = 1,
    zone = 1,
    gear = 1,
    profile = 1,
    heritage = 1,
    stamps = 1,
    pvp = 1,
    meta = 1,
}

function AC.GetEpoch(domain)
    if not domain then
        return AC.Epochs.all or 1
    end
    return AC.Epochs[domain] or AC.Epochs.all or 1
end

function AC.MarkDirty(...)
    local n = select("#", ...)
    local bumpedAll = false
    if n == 0 then
        AC.Epochs.all = (AC.Epochs.all or 1) + 1
        return AC.Epochs.all
    end
    for i = 1, n do
        local d = select(i, ...)
        if type(d) == "string" and d ~= "" then
            AC.Epochs[d] = (AC.Epochs[d] or 1) + 1
            if d == "all" then
                bumpedAll = true
            end
        end
    end
    if not bumpedAll then
        AC.Epochs.all = (AC.Epochs.all or 1) + 1
    end
    return AC.Epochs.all
end

local function MarkAllDomainsDirty()
    AC.MarkDirty("gold", "xp", "zone", "gear", "profile", "heritage", "stamps", "pvp", "meta", "all")
end

-- ============================================================================
-- 3a-2. Schema v8 Compact Row Metatables & Lossless Rollup / Deduplication
-- ============================================================================

local GOLD_ROLLUP_MAX_ROWS = 400
local GOLD_ROLLUP_MAX_AGE_SEC = 90 * 86400
local ZONE_ROLLUP_MAX_ROWS = 300
local SESSION_ROLLUP_MAX_ROWS = 5

local GOLD_ROW_MT = {
    __index = function(t, k)
        if k == "recordedAt" or k == "ts" then return rawget(t, "t") or 0
        elseif k == "deltaCopper" or k == "delta" then return rawget(t, "d") or 0
        elseif k == "balanceCopper" then return rawget(t, "b") or 0
        elseif k == "category" then return rawget(t, "c") or "other"
        elseif k == "level" then return rawget(t, "l") or 1
        elseif k == "zone" then return rawget(t, "z") or ""
        elseif k == "mapId" then return rawget(t, "m") or 0
        elseif k == "id" then return rawget(t, "id") or rawget(t, "t") or 0
        elseif k == "questId" then return rawget(t, "qid")
        elseif k == "questTitle" then return rawget(t, "qt")
        elseif k == "xpReward" then return rawget(t, "xp")
        elseif k == "acceptedAt" then return rawget(t, "at")
        end
        return nil
    end,
}

local ZONE_ROW_MT = {
    __index = function(t, k)
        if k == "mapId" then return rawget(t, "m") or 0
        elseif k == "zone" then return rawget(t, "z") or ""
        elseif k == "level" then return rawget(t, "l") or 1
        elseif k == "activeSeconds" then return rawget(t, "s") or 0
        elseif k == "visits" then return rawget(t, "v") or 1
        elseif k == "enteredAt" then return rawget(t, "a") or 0
        elseif k == "leftAt" then return rawget(t, "b") or rawget(t, "a") or 0
        elseif k == "subzone" then return rawget(t, "sz") or ""
        elseif k == "sessionId" then return rawget(t, "sid") or ""
        elseif k == "id" then return rawget(t, "id") or rawget(t, "a") or 0
        end
        return nil
    end,
}

local QUEST_ROW_MT = {
    __index = function(t, k)
        if k == "questId" then return rawget(t, "q") or 0
        elseif k == "title" then return rawget(t, "n") or ""
        elseif k == "level" then return rawget(t, "l") or 1
        elseif k == "mapId" then return rawget(t, "m") or 0
        elseif k == "zone" then return rawget(t, "z") or ""
        elseif k == "turnedInAt" then return rawget(t, "t") or 0
        elseif k == "acceptedAt" then return rawget(t, "a") or rawget(t, "t") or 0
        elseif k == "xpReward" then return rawget(t, "x") or 0
        elseif k == "copperReward" then return rawget(t, "c") or 0
        elseif k == "id" then return rawget(t, "id") or rawget(t, "q") or 0
        end
        return nil
    end,
}

local DEATH_ROW_MT = {
    __index = function(t, k)
        if k == "level" then return rawget(t, "l") or 1
        elseif k == "mapId" then return rawget(t, "m") or 0
        elseif k == "zone" then return rawget(t, "z") or ""
        elseif k == "subzone" then return rawget(t, "sz") or rawget(t, "z") or ""
        elseif k == "x" then return rawget(t, "x")
        elseif k == "y" then return rawget(t, "y")
        elseif k == "inInstance" then return rawget(t, "i") == true
        elseif k == "diedAt" then return rawget(t, "t") or 0
        elseif k == "killerName" then return rawget(t, "k") or ""
        elseif k == "killingSpell" then return rawget(t, "sp") or ""
        elseif k == "damageAmount" then return rawget(t, "dm") or 0
        elseif k == "id" then return rawget(t, "id") or rawget(t, "t") or 0
        end
        return nil
    end,
}

local FLIGHT_ROW_MT = {
    __index = function(t, k)
        if k == "level" then return rawget(t, "l") or 1
        elseif k == "startedAt" then return rawget(t, "s") or 0
        elseif k == "landedAt" then return rawget(t, "e") or 0
        elseif k == "durationSec" then return rawget(t, "d") or 0
        elseif k == "fromMapId" then return rawget(t, "fm") or 0
        elseif k == "fromZone" then return rawget(t, "fz") or ""
        elseif k == "fromSubzone" then return rawget(t, "fs") or rawget(t, "fz") or ""
        elseif k == "fromNode" then return rawget(t, "fn") or rawget(t, "fs") or rawget(t, "fz") or ""
        elseif k == "toMapId" then return rawget(t, "tm") or 0
        elseif k == "toZone" then return rawget(t, "tz") or ""
        elseif k == "toSubzone" then return rawget(t, "ts") or rawget(t, "tz") or ""
        elseif k == "toNode" then return rawget(t, "tn") or rawget(t, "ts") or rawget(t, "tz") or ""
        elseif k == "costCopper" then return rawget(t, "c") or 0
        elseif k == "id" then return rawget(t, "id") or rawget(t, "s") or 0
        end
        return nil
    end,
}

local PARTY_LONG_TO_SHORT = {
    seconds = "s", lastSeen = "l", firstSeen = "f", className = "c", classToken = "ct",
    level = "lv", guild = "g", guid = "id", lastZone = "z", dungeonRuns = "dr",
    bossKillsTogether = "bk", lastDungeon = "ld", lastDungeonAt = "lda",
    lastDungeonKind = "ldk", note = "nt", runs = "r", name = "nm",
}
local PARTY_ROW_MT = {
    __index = function(t, k)
        local sk = PARTY_LONG_TO_SHORT[k]
        if sk then return rawget(t, sk) end
        return nil
    end,
    __newindex = function(t, k, v)
        local sk = PARTY_LONG_TO_SHORT[k]
        if sk then
            rawset(t, sk, v)
        else
            rawset(t, k, v)
        end
    end,
}

local GEAR_LONG_TO_SHORT = {
    itemId = "id", name = "n", quality = "q", itemLevel = "il", slotId = "sl",
    slotName = "sn", equipType = "et", icon = "ic", link = "lk",
    equippedSec = "es", killsWith = "kw", firstLevel = "fl", maxLevel = "ml",
    minLevel = "mn", firstSeenAt = "fs", lastSeenAt = "ls", firstZone = "fz",
    isWeapon = "iw", originType = "ot", originZone = "oz", originSource = "os",
}
local GEAR_ROW_MT = {
    __index = function(t, k)
        local sk = GEAR_LONG_TO_SHORT[k]
        if sk then
            local v = rawget(t, sk)
            if v == nil and k == "minLevel" then return rawget(t, "fl") end
            if v == nil and k == "isWeapon" then return false end
            return v
        end
        return nil
    end,
    __newindex = function(t, k, v)
        local sk = GEAR_LONG_TO_SHORT[k]
        if sk then
            rawset(t, sk, v)
        else
            rawset(t, k, v)
        end
    end,
}

local MILESTONE_LONG_TO_SHORT = {
    level = "l", occurredAt = "t", type = "ty", title = "n",
    mapId = "m", zone = "z", subzone = "sz", detail = "d",
}
local MILESTONE_ROW_MT = {
    __index = function(t, k)
        local sk = MILESTONE_LONG_TO_SHORT[k]
        if sk then
            local v = rawget(t, sk)
            if v == nil and k == "subzone" then return rawget(t, "z") or "" end
            return v
        end
        return nil
    end,
    __newindex = function(t, k, v)
        local sk = MILESTONE_LONG_TO_SHORT[k]
        if sk then
            rawset(t, sk, v)
        else
            rawset(t, k, v)
        end
    end,
}

local HERITAGE_ENTRY_MT = {
    __index = function(t, k)
        if k == "name" then return rawget(t, "n")
        elseif k == "catId" then return rawget(t, "c")
        elseif k == "cur" then return rawget(t, "cur") or 0
        elseif k == "max" then return rawget(t, "max") or 1
        elseif k == "completed" then return rawget(t, "done") == true
        elseif k == "isZoneExplore" then return rawget(t, "ze") == true
        elseif k == "isExploreMeta" then return rawget(t, "em") == true
        elseif k == "isLegacyPoint" then return rawget(t, "ze") ~= true and rawget(t, "em") ~= true
        elseif k == "desc" then return rawget(t, "d") or ""
        elseif k == "icon" then return rawget(t, "i")
        elseif k == "points" then return rawget(t, "p") or 0
        elseif k == "earnedDate" then return rawget(t, "ed") or ""
        elseif k == "criteria" then return rawget(t, "cr")
        elseif k == "doneNames" then return rawget(t, "dn")
        end
        return nil
    end,
}

AC._GOLD_ROW_MT = GOLD_ROW_MT
AC._ZONE_ROW_MT = ZONE_ROW_MT
AC._QUEST_ROW_MT = QUEST_ROW_MT
AC._DEATH_ROW_MT = DEATH_ROW_MT
AC._FLIGHT_ROW_MT = FLIGHT_ROW_MT
AC._PARTY_ROW_MT = PARTY_ROW_MT
AC._GEAR_ROW_MT = GEAR_ROW_MT
AC._MILESTONE_ROW_MT = MILESTONE_ROW_MT
AC._HERITAGE_ENTRY_MT = HERITAGE_ENTRY_MT

function AC.MakeGoldRow(ts, delta, balance, category, level, zone, mapId, questInfo)
    local row = {
        t = ts or AC.Now(),
        d = delta or 0,
        b = balance,
        l = level,
    }
    if category and category ~= "" and category ~= "other" then
        row.c = category
    end
    if zone and zone ~= "" then
        row.z = zone
    end
    if mapId and mapId > 0 then row.m = mapId end
    if questInfo then
        if (questInfo.questId or 0) > 0 then row.qid = questInfo.questId end
        if type(questInfo.questTitle) == "string" and questInfo.questTitle ~= "" then row.qt = questInfo.questTitle end
        if (questInfo.xpReward or 0) > 0 then row.xp = questInfo.xpReward end
        if (questInfo.acceptedAt or 0) > 0 and questInfo.acceptedAt ~= row.t then row.at = questInfo.acceptedAt end
    end
    return setmetatable(row, GOLD_ROW_MT)
end

function AC.MakeZoneRow(mapId, zone, subzone, level, activeSeconds, enteredAt, leftAt, sessionId, visits)
    local row = {
        m = mapId or 0,
        z = zone or "",
        l = level or 1,
        s = activeSeconds or 0,
        a = enteredAt or 0,
        b = leftAt or enteredAt or 0,
    }
    if visits and visits > 1 then row.v = visits end
    if subzone and subzone ~= "" and subzone ~= zone then row.sz = subzone end
    if sessionId and sessionId ~= "" then row.sid = sessionId end
    return setmetatable(row, ZONE_ROW_MT)
end

function AC.MakeQuestRow(questId, title, level, mapId, zone, turnedInAt, acceptedAt, xpReward, copperReward)
    local row = {
        q = questId or 0,
        n = title or "",
        l = level or 1,
        z = zone or "",
        t = turnedInAt or AC.Now(),
    }
    if mapId and mapId > 0 then row.m = mapId end
    if (xpReward or 0) > 0 then row.x = xpReward end
    if (copperReward or 0) > 0 then row.c = copperReward end
    if (acceptedAt or 0) > 0 and acceptedAt ~= row.t then row.a = acceptedAt end
    return setmetatable(row, QUEST_ROW_MT)
end

function AC.MakeDeathRow(level, mapId, zone, subzone, x, y, inInstance, diedAt, killerName, killingSpell, damageAmount)
    local row = {
        l = level or 1,
        m = mapId or 0,
        z = zone or "",
        t = diedAt or AC.Now(),
    }
    if subzone and subzone ~= "" and subzone ~= zone then row.sz = subzone end
    if x ~= nil then row.x = x end
    if y ~= nil then row.y = y end
    if inInstance == true then row.i = true end
    if killerName and killerName ~= "" then row.k = killerName end
    if killingSpell and killingSpell ~= "" then row.sp = killingSpell end
    if (damageAmount or 0) > 0 then row.dm = damageAmount end
    return setmetatable(row, DEATH_ROW_MT)
end

function AC.MakeFlightRow(level, startedAt, landedAt, durationSec, fromMapId, fromZone, fromSubzone, fromNode, toMapId, toZone, toSubzone, toNode, costCopper)
    local row = {
        l = level or 1,
        s = startedAt or 0,
        e = landedAt or 0,
        d = durationSec or 0,
        fm = fromMapId or 0,
        fz = fromZone or "",
        tm = toMapId or 0,
        tz = toZone or "",
    }
    if fromSubzone and fromSubzone ~= "" and fromSubzone ~= fromZone then row.fs = fromSubzone end
    if fromNode and fromNode ~= "" and fromNode ~= fromSubzone and fromNode ~= fromZone then row.fn = fromNode end
    if toSubzone and toSubzone ~= "" and toSubzone ~= toZone then row.ts = toSubzone end
    if toNode and toNode ~= "" and toNode ~= toSubzone and toNode ~= toZone then row.tn = toNode end
    if (costCopper or 0) > 0 then row.c = costCopper end
    return setmetatable(row, FLIGHT_ROW_MT)
end

function AC.HydrateCompactDB(db)
    if type(db) ~= "table" then return end
    local gl = db.goldLedger
    if type(gl) == "table" then
        for i = 1, #gl do
            local r = gl[i]
            if type(r) == "table" and rawget(r, "t") ~= nil then
                setmetatable(r, GOLD_ROW_MT)
            end
        end
    end
    local zs = db.zoneSessions
    if type(zs) == "table" then
        for i = 1, #zs do
            local r = zs[i]
            if type(r) == "table" and rawget(r, "s") ~= nil then
                setmetatable(r, ZONE_ROW_MT)
            end
        end
    end
    local qe = db.questEvents
    if type(qe) == "table" then
        for i = 1, #qe do
            local r = qe[i]
            if type(r) == "table" and rawget(r, "q") ~= nil then
                setmetatable(r, QUEST_ROW_MT)
            end
        end
    end
    local dr = db.deathRecords
    if type(dr) == "table" then
        for i = 1, #dr do
            local r = dr[i]
            if type(r) == "table" and rawget(r, "t") ~= nil and rawget(r, "diedAt") == nil then
                setmetatable(r, DEATH_ROW_MT)
            end
        end
    end
    local fl = db.flightRecords
    if type(fl) == "table" then
        for i = 1, #fl do
            local r = fl[i]
            if type(r) == "table" and rawget(r, "d") ~= nil and rawget(r, "durationSec") == nil then
                setmetatable(r, FLIGHT_ROW_MT)
            end
        end
    end
    local pt = db.partyTime
    if type(pt) == "table" then
        for _, r in pairs(pt) do
            if type(r) == "table" and rawget(r, "s") ~= nil and rawget(r, "seconds") == nil then
                setmetatable(r, PARTY_ROW_MT)
            end
        end
    end
    local gc = db.gearCatalog
    if type(gc) == "table" then
        for _, r in pairs(gc) do
            if type(r) == "table" and rawget(r, "n") ~= nil and rawget(r, "name") == nil then
                setmetatable(r, GEAR_ROW_MT)
            end
        end
    end
    local ms = db.milestones
    if type(ms) == "table" then
        for i = 1, #ms do
            local r = ms[i]
            if type(r) == "table" and rawget(r, "ty") ~= nil and rawget(r, "type") == nil then
                setmetatable(r, MILESTONE_ROW_MT)
            end
        end
    end
end

function AC.HydrateAccountHeritage()
    if ForeverTaleDB and type(ForeverTaleDB.accountHeritage) == "table" then
        for _, ae in pairs(ForeverTaleDB.accountHeritage) do
            if type(ae) == "table" and rawget(ae, "n") ~= nil and rawget(ae, "name") == nil then
                setmetatable(ae, HERITAGE_ENTRY_MT)
            end
        end
    end
end

-- Core Heritage classification & Schema v8 accountHeritage deduplication helpers
local CORE_EXPLORE_ZONE_CATS = {
    ["东部王国"] = true, ["Eastern Kingdoms"] = true,
    ["卡利姆多"] = true, ["Kalimdor"] = true,
}
local CORE_EXPLORE_META_CATS = {
    ["探索者"] = true, ["Explorer"] = true,
}
local CORE_EXPLORE_META_NAMES = {
    ["探索艾泽拉斯"] = true, ["探索东部王国"] = true, ["探索卡利姆多"] = true,
    ["Explore Azeroth"] = true, ["Explore Eastern Kingdoms"] = true, ["Explore Kalimdor"] = true,
}
local CORE_ADVENTURE_CATS = {
    ["冒险"] = true, ["Adventures"] = true, ["Adventure"] = true,
}

function AC.ClassifyHeritageEntry(name, catName)
    name = type(name) == "string" and name or ""
    catName = type(catName) == "string" and catName or ""
    if CORE_EXPLORE_META_CATS[catName] or CORE_EXPLORE_META_NAMES[name] then
        return false, true, false
    end
    if CORE_ADVENTURE_CATS[catName] then
        return false, false, true
    end
    if CORE_EXPLORE_ZONE_CATS[catName] or name:find("^探索") or name:find("^Explore ") then
        return true, false, false
    end
    return false, false, true
end

function AC.ExtractZoneFromExploreName(name)
    if type(name) ~= "string" then return nil end
    local zh = name:match("^探索(.+)$")
    if zh and zh ~= "" then return zh end
    local en = name:match("^Explore%s+(.+)$")
    if en and en ~= "" then return en end
    return nil
end

local function InternHeritageCat(catName)
    ForeverTaleDB = ForeverTaleDB or {}
    ForeverTaleDB.accountHeritageCats = ForeverTaleDB.accountHeritageCats or {}
    local cats = ForeverTaleDB.accountHeritageCats
    catName = (type(catName) == "string" and catName ~= "") and catName or AC.L["传承挑战"]
    for i = 1, #cats do
        if cats[i] == catName then
            return i
        end
    end
    local idx = #cats + 1
    cats[idx] = catName
    return idx
end

local function ResolveHeritageCatName(catId, fallback)
    if type(catId) == "number" and ForeverTaleDB and type(ForeverTaleDB.accountHeritageCats) == "table" then
        local nm = ForeverTaleDB.accountHeritageCats[catId]
        if type(nm) == "string" and nm ~= "" then
            return nm
        end
    end
    return fallback or AC.L["传承挑战"]
end

local function SplitPipe(str)
    local out = {}
    if type(str) ~= "string" or str == "" then
        return out
    end
    local start = 1
    local len = #str
    while start <= len do
        local pos = str:find("|", start, true)
        if not pos then
            out[#out + 1] = str:sub(start)
            break
        end
        out[#out + 1] = str:sub(start, pos - 1)
        start = pos + 1
    end
    return out
end

local function BuildCriteriaPipe(doneNames, missing)
    local list, seen = {}, {}
    if type(doneNames) == "table" then
        for i = 1, #doneNames do
            local s = doneNames[i]
            if type(s) == "string" and s ~= "" and not seen[s] then
                seen[s] = true
                list[#list + 1] = s
            end
        end
    end
    if type(missing) == "table" then
        for i = 1, #missing do
            local s = missing[i]
            if type(s) == "string" and s ~= "" and not seen[s] then
                seen[s] = true
                list[#list + 1] = s
            end
        end
    end
    if #list > 0 then
        return table.concat(list, "|")
    end
    return nil
end

local function EncodeExploreState(ae, completed, cur, doneNames)
    if completed then
        return true
    end
    cur = tonumber(cur) or 0
    if cur <= 0 then
        return nil
    end
    if type(doneNames) == "table" and #doneNames > 0 then
        local idxMap = {}
        if ae and type(ae.criteria) == "string" and ae.criteria ~= "" then
            local crit = SplitPipe(ae.criteria)
            for i = 1, #crit do
                idxMap[crit[i]] = i
            end
        end
        local parts = {}
        for i = 1, #doneNames do
            local dn = doneNames[i]
            if type(dn) == "string" and dn ~= "" then
                parts[#parts + 1] = tostring(idxMap[dn] or dn)
            end
        end
        if #parts > 0 then
            return tostring(cur) .. ":" .. table.concat(parts, ",")
        end
    end
    return cur
end

local function DecodeExploreState(ae, stateVal)
    local maxVal = (ae and tonumber(ae.max)) or 1
    local rawCrit = ae and (ae.criteria or rawget(ae, "cr")) or nil
    local crit = (type(rawCrit) == "string" and rawCrit ~= "") and SplitPipe(rawCrit) or {}
    if stateVal == true then
        local done = {}
        for i = 1, #crit do done[i] = crit[i] end
        return true, maxVal, maxVal, 100, done, {}
    end
    if stateVal == nil or stateVal == false or stateVal == 0 then
        local miss = {}
        for i = 1, #crit do miss[i] = crit[i] end
        return false, 0, maxVal, 0, {}, miss
    end
    local cur = 0
    local doneSet = {}
    local done = {}
    if type(stateVal) == "number" then
        cur = stateVal
    elseif type(stateVal) == "string" then
        local curStr, listStr = stateVal:match("^(%d+):(.*)$")
        cur = tonumber(curStr) or tonumber(stateVal) or 0
        if listStr and listStr ~= "" then
            for tok in (listStr .. ","):gmatch("(.-),") do
                if tok ~= "" then
                    local idx = tonumber(tok)
                    local nm = (idx and crit[idx]) or tok
                    if nm and nm ~= "" and not doneSet[nm] then
                        doneSet[nm] = true
                        done[#done + 1] = nm
                    end
                end
            end
        end
    elseif type(stateVal) == "table" then
        cur = tonumber(stateVal.cur) or 0
        for _, dn in ipairs(stateVal.done or stateVal.doneNames or {}) do
            if type(dn) == "string" and dn ~= "" and not doneSet[dn] then
                doneSet[dn] = true
                done[#done + 1] = dn
            end
        end
    end
    local miss = {}
    for i = 1, #crit do
        if not doneSet[crit[i]] then
            miss[#miss + 1] = crit[i]
        end
    end
    local pct = (maxVal > 0) and math.min(100, math.floor((cur / maxVal) * 100 + 0.5)) or 0
    return (cur >= maxVal and maxVal > 0), cur, maxVal, pct, done, miss
end

function AC.UpsertAccountHeritage(entry, charDB)
    if type(entry) ~= "table" or not entry.id then return end
    ForeverTaleDB = ForeverTaleDB or {}
    ForeverTaleDB.accountHeritage = ForeverTaleDB.accountHeritage or {}
    local ah = ForeverTaleDB.accountHeritage
    local id = entry.id
    local nameStr = entry.name or ""
    local catName = entry.catName or ResolveHeritageCatName(entry.catId, AC.L["传承挑战"])
    local isZ, isM, isLP = AC.ClassifyHeritageEntry(nameStr, catName)
    local catIdx = InternHeritageCat(catName)

    local ae = ah[id]
    if not ae then
        ae = setmetatable({
            n = nameStr,
            c = catIdx,
        }, HERITAGE_ENTRY_MT)
        if (entry.max or 1) ~= 1 then ae.max = entry.max end
        if isZ then
            ae.ze = true
        elseif isM then
            ae.em = true
        else
            if (entry.cur or 0) > 0 then ae.cur = entry.cur end
            if entry.completed == true then ae.done = true end
            if type(entry.earnedDate) == "string" and entry.earnedDate ~= "" then ae.ed = entry.earnedDate end
        end
        if (entry.points or 0) > 0 then ae.p = entry.points end
        local icon = entry.icon
        if icon and icon ~= "" and icon ~= 134269 and icon ~= "Interface\\Icons\\Achievement_General" and icon ~= "Interface\\Icons\\INV_Misc_Book_09" then
            ae.i = icon
        end
        local desc = entry.desc
        if type(desc) == "string" and desc ~= "" and not (isZ and desc:find("揭示世界地图上所有被遮挡的区域", 1, true)) then
            ae.d = desc
        end
        local critPipe = BuildCriteriaPipe(entry.doneNames, entry.missing)
        if critPipe then
            ae.cr = critPipe
        end
        if isLP and not entry.completed and type(entry.doneNames) == "table" and #entry.doneNames > 0 then
            ae.dn = table.concat(entry.doneNames, "|")
        end
        ah[id] = ae
    else
        if rawget(ae, "n") ~= nil and getmetatable(ae) ~= HERITAGE_ENTRY_MT then
            setmetatable(ae, HERITAGE_ENTRY_MT)
        end
        local isShort = (rawget(ae, "n") ~= nil)
        if nameStr ~= "" and (not ae.name or ae.name == "") then
            if isShort then ae.n = nameStr else ae.name = nameStr end
        end
        if not ae.catId then
            if isShort then ae.c = catIdx else ae.catId = catIdx end
        end
        if (entry.max or 1) > (ae.max or 1) then ae.max = entry.max end
        if not ae.criteria then
            local critPipe = BuildCriteriaPipe(entry.doneNames, entry.missing)
            if critPipe then
                if isShort then ae.cr = critPipe else ae.criteria = critPipe end
            end
        end
        if isLP then
            if entry.completed == true then
                if isShort then
                    ae.done = true
                    ae.cur = ae.max
                    ae.dn = nil
                else
                    ae.completed = true
                    ae.cur = ae.max
                    ae.doneNames = nil
                end
            elseif not ae.completed and (entry.cur or 0) > (ae.cur or 0) then
                ae.cur = entry.cur
                if type(entry.doneNames) == "table" and #entry.doneNames > 0 then
                    local dn = table.concat(entry.doneNames, "|")
                    if isShort then ae.dn = dn else ae.doneNames = dn end
                end
            end
            if type(entry.earnedDate) == "string" and entry.earnedDate ~= "" and (not ae.earnedDate or ae.earnedDate == "") then
                if isShort then ae.ed = entry.earnedDate else ae.earnedDate = entry.earnedDate end
            end
        end
    end

    if charDB and (isZ or isM) then
        local enc = EncodeExploreState(ae, entry.completed == true, entry.cur, entry.doneNames)
        if enc ~= nil then
            charDB.exploreState = charDB.exploreState or {}
            local prev = charDB.exploreState[id]
            if prev ~= true then
                if enc == true then
                    charDB.exploreState[id] = true
                else
                    local _, prevCur = DecodeExploreState(ae, prev)
                    if (entry.cur or 0) >= prevCur then
                        charDB.exploreState[id] = enc
                    end
                end
            end
        end
    end
end

function AC.ExpandHeritageEntry(id, ae, charExploreState)
    if type(ae) ~= "table" then return nil end
    if rawget(ae, "n") ~= nil and getmetatable(ae) ~= HERITAGE_ENTRY_MT then
        setmetatable(ae, HERITAGE_ENTRY_MT)
    end
    local nameStr = ae.name or (AC.L["传承 #"] .. tostring(id))
    local catName = ae.catName or ResolveHeritageCatName(ae.catId, AC.L["传承挑战"])
    local isZ = (ae.isZoneExplore == true)
    local isM = (ae.isExploreMeta == true)
    local isLP = (ae.isLegacyPoint == true) or (not isZ and not isM)
    local isExplore = isZ or isM
    local zoneKey = isZ and (ae.zoneKey or AC.ExtractZoneFromExploreName(nameStr) or "") or ""
    local maxVal = tonumber(ae.max) or 1
    local completed, curVal, pct, doneNames, missing

    if isExplore then
        local st = charExploreState and charExploreState[id] or nil
        completed, curVal, maxVal, pct, doneNames, missing = DecodeExploreState(ae, st)
    else
        completed = (ae.completed == true)
        curVal = completed and maxVal or (tonumber(ae.cur) or 0)
        pct = completed and 100 or (maxVal > 0 and math.floor((curVal / maxVal) * 100 + 0.5) or 0)
        local crit = (type(ae.criteria) == "string" and ae.criteria ~= "") and SplitPipe(ae.criteria) or {}
        if completed then
            doneNames = crit
            missing = {}
        else
            doneNames = (type(ae.doneNames) == "string" and ae.doneNames ~= "") and SplitPipe(ae.doneNames) or {}
            local doneSet = {}
            for i = 1, #doneNames do doneSet[doneNames[i]] = true end
            missing = {}
            for i = 1, #crit do
                if not doneSet[crit[i]] then
                    missing[#missing + 1] = crit[i]
                end
            end
        end
    end

    local defaultIcon = isExplore and 134269 or "Interface\\Icons\\Achievement_General"
    return {
        id = id,
        catId = ae.catId or 0,
        catName = catName,
        name = nameStr,
        desc = ae.desc or "",
        icon = ae.icon or defaultIcon,
        points = ae.points or 0,
        completed = completed,
        cur = curVal,
        max = maxVal,
        pct = pct,
        isExplore = isExplore,
        isZoneExplore = isZ,
        isExploreMeta = isM,
        isLegacyPoint = isLP,
        zoneKey = zoneKey,
        missing = missing,
        doneNames = doneNames,
        earnedDate = ae.earnedDate or "",
    }
end

-- A balance is a point in time. Never infer it from cumulative income or net
-- flow, and never turn a missing value into the compact row's default zero.
function AC.GoldRowBalance(row)
    return AC.ReadCounter(rawget(row, "b") or rawget(row, "balanceCopper") or rawget(row, "balance"))
end

function AC.GoldRowTime(row)
    local ts = tonumber(rawget(row, "t") or rawget(row, "recordedAt") or rawget(row, "ts"))
    return ts and ts > 0 and ts <= 253402300799 and ts or 0
end

-- Merged saves can arrive out of order. Keep simultaneous events in their
-- original order, without modifying the selected character when viewing it.
function AC.ChronologicalGoldRows(rows)
    for i = 2, #rows do
        if AC.GoldRowTime(rows[i]) < AC.GoldRowTime(rows[i - 1]) then
            local order, sorted = {}, {}
            for j = 1, #rows do order[j] = j end
            table.sort(order, function(a, b)
                local ta, tb = AC.GoldRowTime(rows[a]), AC.GoldRowTime(rows[b])
                if ta == tb then return a < b end
                return ta < tb
            end)
            for j, index in ipairs(order) do sorted[j] = rows[index] end
            return sorted
        end
    end
    return rows
end

-- Two versions of a ledger entry can coexist after a legacy device merge.
-- Require a repeated ending balance AND a confirmed starting balance. A
-- timestamp and an amount alone cannot identify two payments in one second.
local function SamePayment(a, b, before)
    local at = AC.GoldRowTime(a)
    if at == 0 or at ~= AC.GoldRowTime(b) then return false end
    local amount = a.d or a.deltaCopper or a.delta
    local balance = AC.GoldRowBalance(a)
    if not amount or amount == 0 or amount ~= (b.d or b.deltaCopper or b.delta)
        or not balance or balance ~= AC.GoldRowBalance(b) or not before or before + amount ~= balance then
        return false
    end
    local ma, mb = a.m or a.mapId or 0, b.m or b.mapId or 0
    return (a.c or a.category or "other") == (b.c or b.category or "other")
        and (a.l or a.level) == (b.l or b.level)
        and (a.z or a.zone or "") == (b.z or b.zone or "")
        and (ma == mb or ma == 0 or mb == 0)
        and (a.qid or a.questId or 0) == (b.qid or b.questId or 0)
end

function AC.GoldHistory(rows)
    local sorted = AC.ChronologicalGoldRows(rows)
    local result
    for i = 3, #sorted do
        local list = result or sorted
        local last = result and #result or i - 1
        local a, b = list[last], sorted[i]
        if AC.GoldRowTime(a) == AC.GoldRowTime(b) and SamePayment(a, b, AC.GoldRowBalance(list[last - 1])) then
            if not result then
                result = {}
                for j = 1, last do result[j] = sorted[j] end
            end
            if (a.m or a.mapId or 0) == 0 and (b.m or b.mapId or 0) > 0 then result[last] = b end
        elseif result then
            result[#result + 1] = b
        end
    end
    return result or sorted
end

-- A legacy sync could store both a verbose and compact copy of a death.
-- Leave undated, conflicting and manually edited records alone.
local function RemoveDuplicateDeaths(rows)
    local seen, write = {}, 0
    for _, row in ipairs(rows) do
        local stamp = row.diedAt
        local prior = stamp and seen[stamp]
        if not prior or row.level ~= prior.level or row.mapId ~= prior.mapId
            or row.zone ~= prior.zone or row.subzone ~= prior.subzone
            or row.x ~= prior.x or row.y ~= prior.y or row.inInstance ~= prior.inInstance
            or row.killerName ~= prior.killerName or row.killingSpell ~= prior.killingSpell
            or row.damageAmount ~= prior.damageAmount or row.rivalSource or row.rivalUpdatedAt or row.rivalKey then
            write = write + 1
            rows[write] = row
            if (stamp or 0) > 0 and not row.rivalSource and not row.rivalUpdatedAt and not row.rivalKey then
                seen[stamp] = row
            end
        end
    end
    for i = #rows, write + 1, -1 do rows[i] = nil end
end

function AC.GetGoldRollup(db)
    local ru = db and db.summary and db.summary.rolledUpGold
    if type(ru) ~= "table" or not next(ru) then ru = db and db.rolledUpGold end
    if type(ru) == "table" then return ru end
end

function AC.GoldBucketTotals(bucket)
    if type(bucket) == "number" then
        -- Some older clients retained only the net amount by category.
        return math.max(bucket, 0), math.max(-bucket, 0), 0, true
    end
    if type(bucket) ~= "table" then return 0, 0, 0, true end
    local inc = tonumber(bucket.inc or bucket.income or bucket["in"] or bucket.incomeCopper or bucket.totalIncome or bucket.totalIn)
    local exp = tonumber(bucket.exp or bucket.expense or bucket.out or bucket.expenseCopper or bucket.totalExpense or bucket.totalOut)
    local n = tonumber(bucket.cnt or bucket.count) or 0
    local net = tonumber(bucket.net)
    if not inc and not exp and net then return math.max(net, 0), math.max(-net, 0), n, true end
    return inc or 0, math.abs(exp or 0), n, false
end

function AC.GoldCutoff(ru)
    return ru and tonumber(ru.cutoffTs or ru.beforeTs or ru.lastTs) or 0
end

function AC.GoldEntryAmount(row)
    return math.abs(tonumber(row.a or row.amount or row.d or row.deltaCopper or row.delta) or 0)
end

function AC.GoldRollupTotals(ru)
    if not ru then return 0, 0, 0, false end
    local income, expense, count, uncertain = 0, 0, 0, ru.unverified == true
    local cats = ru.byCat or ru.byCategory or {}
    for _, bucket in pairs(cats) do
        local inc, exp, n, partial = AC.GoldBucketTotals(bucket)
        if partial then uncertain = true end
        income, expense, count = income + inc, expense + exp, count + n
    end
    local totalIn = tonumber(ru.totalIn or ru.totalIncome or ru.income) or income
    local totalOut = math.abs(tonumber(ru.totalOut or ru.totalExpense or ru.expense) or expense)
    local rows = tonumber(ru.count or ru.rowsRolled) or count
    local inconsistent = next(cats) and (totalIn ~= income or totalOut ~= expense or rows ~= count)
    income, expense, count = totalIn, totalOut, rows
    local missingCutoff = AC.GoldCutoff(ru) <= 0 and (count > 0 or income > 0 or expense > 0)
    return income, expense, count, uncertain or inconsistent or missingCutoff
end

-- Only a new high may inherit the live level/time. For ties, recover the
-- earliest observation from history, keeping its level and timestamp together.
function AC.NoteGoldPeak(s, value, level, at, historical)
    local amount = AC.ReadCounter(value)
    local best = AC.ReadCounter(s.highestGoldSeen)
    if not amount or (best and amount < best) then return end
    level, at = AC.ReadCounter(level), AC.ReadCounter(at)
    if level and (level < 1 or level > 255) then level = nil end
    if at and (at == 0 or at > 253402300799) then at = nil end
    if amount == best then
        if not historical then return end
        if at ~= s.highestGoldAt then
            if not at or (s.highestGoldAt and at > s.highestGoldAt) then return end
        elseif not level or (s.highestGoldLevel and level >= s.highestGoldLevel) then
            return
        end
    end
    s.highestGoldSeen, s.highestGoldLevel, s.highestGoldAt = amount, level, at
end

function AC.GetRecordedGoldPeak(db)
    local peak, s = {}, db.summary or {}
    AC.NoteGoldPeak(peak, s.highestGoldSeen, s.highestGoldLevel, s.highestGoldAt)
    AC.NoteGoldPeak(peak, s.peakMoneyCopper)
    AC.NoteGoldPeak(peak, s.lastMoney)
    local ru = AC.GetGoldRollup(db)
    for level, value in pairs(ru and ru.byLevel or {}) do
        AC.NoteGoldPeak(peak, value, level, nil, true)
    end
    for _, row in ipairs(db.goldLedger or {}) do
        AC.NoteGoldPeak(peak, AC.GoldRowBalance(row), row.l or rawget(row, "level"), AC.GoldRowTime(row), true)
    end
    for level, snap in pairs(db.levelSnapshots or {}) do
        if type(snap) == "table" and snap.source == "live" then
            AC.NoteGoldPeak(peak, snap.goldCopper, snap.level or level, snap.ts, true)
        end
    end
    return peak
end

function AC.RecoverGoldPeak(db)
    local peak = AC.GetRecordedGoldPeak(db)
    local s = db.summary
    s.highestGoldSeen = peak.highestGoldSeen
    s.highestGoldLevel = peak.highestGoldLevel
    s.highestGoldAt = peak.highestGoldAt
end

-- Gold Ledger Rollup: folds rows beyond recent 400 (or >90d) into db.summary.rolledUpGold
-- The retained window preserves the timestamp and ending balance of every entry.
function AC.RollupGoldLedger(db, now, keepLast)
    if type(db) ~= "table" or type(db.goldLedger) ~= "table" then return 0 end
    local raw = AC.GoldHistory(db.goldLedger)
    if #raw == 0 then return 0 end
    db.summary = db.summary or {}
    AC.RecoverGoldPeak(db)
    now = now or AC.Now()
    local latestTs = AC.GoldRowTime(raw[#raw])
    local refTs = math.max(now, latestTs)
    local ageCutoff = refTs - GOLD_ROLLUP_MAX_AGE_SEC
    local minKeepIdx = math.max(1, #raw - GOLD_ROLLUP_MAX_ROWS + 1)
    -- Keep at least the latest 50 rows even for returning players whose rows are >90d old
    local maxAgeRollupEnd = math.max(0, #raw - 50)

    local rollupEnd = minKeepIdx - 1
    for i = rollupEnd + 1, maxAgeRollupEnd do
        local g = raw[i]
        local ts = AC.GoldRowTime(g)
        if ts > 0 and ts < ageCutoff then
            rollupEnd = i
        else
            break
        end
    end

    -- A confirmed manual prune has an exact preview. Leave retained rows untouched.
    if keepLast then rollupEnd = math.max(0, #raw - keepLast) end
    local rolled = 0
    if rollupEnd > 0 then
        local ru = AC.GetGoldRollup(db) or {}
        local uncertain
        ru.totalIn, ru.totalOut, ru.count, uncertain = AC.GoldRollupTotals(ru)
        ru.cutoffTs = AC.GoldCutoff(ru)
        ru.totalIncome, ru.totalExpense, ru.income, ru.expense, ru.rowsRolled = nil, nil, nil, nil, nil
        if uncertain or AC.GoldRowTime(raw[1]) < (ru.cutoffTs or 0) then ru.unverified = true end
        db.summary.rolledUpGold, db.rolledUpGold = ru, nil
        ru.byCat, ru.byCategory = ru.byCat or ru.byCategory or {}, nil
        for cat, bucket in pairs(ru.byCat) do
            local bc = type(bucket) == "table" and bucket or {}
            bc.inc, bc.exp, bc.cnt = AC.GoldBucketTotals(bucket)
            bc.net = bc.inc - bc.exp
            bc.income, bc.expense, bc.count = nil, nil, nil
            ru.byCat[cat] = bc
        end
        ru.byLevel = ru.byLevel or {}
        ru.dayNet = ru.dayNet or {}
        ru.topExpenses = ru.topExpenses or {}

        local expPool = {}
        for i = 1, #ru.topExpenses do
            expPool[#expPool + 1] = ru.topExpenses[i]
        end

        for i = 1, rollupEnd do
            local g = raw[i]
            local d = g.d or g.deltaCopper or g.delta or 0
            local cat = g.c or g.category or "other"
            local ts = AC.GoldRowTime(g)
            local lv = g.l or rawget(g, "level")
            local bal = AC.GoldRowBalance(g)
            local zn = g.z or g.zone or ""

            ru.count = (ru.count or 0) + 1
            ru.cutoffTs = math.max(ru.cutoffTs or 0, ts)
            local bc = ru.byCat[cat]
            if not bc then
                bc = { inc = 0, exp = 0, net = 0, cnt = 0 }
                ru.byCat[cat] = bc
            end
            bc.cnt = bc.cnt + 1
            bc.net = bc.net + d
            if d >= 0 then
                ru.totalIn = (ru.totalIn or 0) + d
                bc.inc = bc.inc + d
                local top = ru.topIncome
                if d > (top and AC.GoldEntryAmount(top) or 0) then
                    ru.topIncome = { c = cat, a = d, l = lv, z = zn, t = ts }
                end
            else
                local a = -d
                ru.totalOut = (ru.totalOut or 0) + a
                bc.exp = bc.exp + a
                if a > (ru.maxSingleExpense or 0) then
                    ru.maxSingleExpense = a
                end
                expPool[#expPool + 1] = { c = cat, a = a, l = lv, z = zn, t = ts }
            end

            local dk = (ts > 0) and AC.DateKey(ts) or AC.L["未知日期"]
            ru.dayNet[dk] = (ru.dayNet[dk] or 0) + d
            if bal ~= nil and lv then
                ru.byLevel[lv] = bal
            end
            rolled = rolled + 1
        end

        table.sort(expPool, function(a, b) return AC.GoldEntryAmount(a) > AC.GoldEntryAmount(b) end)
        local top8 = {}
        for i = 1, math.min(8, #expPool) do
            top8[i] = expPool[i]
        end
        ru.topExpenses = top8
    end

    if keepLast then
        local retained = {}
        for i = rollupEnd + 1, #raw do retained[#retained + 1] = raw[i] end
        db.goldLedger = retained
        return rolled
    end

    -- Short keys save space without combining separate recorded transactions.
    local kept = {}
    for i = rollupEnd + 1, #raw do
        local g = raw[i]
        local ts = AC.GoldRowTime(g)
        local d = g.d or g.deltaCopper or g.delta or 0
        local bal = AC.GoldRowBalance(g)
        local cat = g.c or g.category or "other"
        local lv = g.l or rawget(g, "level")
        local zn = g.z or g.zone or ""
        local mid = g.m or g.mapId or 0
        local qid = g.qid or g.questId
        local qt = g.qt or g.questTitle
        local xp = g.xp or g.xpReward
        local at = g.at or g.acceptedAt

        local qInfo = (qid or qt or xp or at) and {
            questId = qid, questTitle = qt, xpReward = xp, acceptedAt = at,
        } or nil
        kept[#kept + 1] = AC.MakeGoldRow(ts, d, bal, cat, lv, zn, mid, qInfo)
    end

    db.goldLedger = kept
    return rolled
end

-- Lossless Zone Sessions Coalescing + >300 Row Rollup into db.summary.zoneTimeTotals
function AC.RollupZoneSessions(db, activeSessionId, keepLast)
    if type(db) ~= "table" or type(db.zoneSessions) ~= "table" then return 0 end
    local raw = db.zoneSessions
    if #raw == 0 then return 0 end
    db.summary = db.summary or {}

    local coalesced = {}
    local byKey = {}
    for i = 1, #raw do
        local z = raw[i]
        local mid = z.m or z.mapId or 0
        local zn = z.z or z.zone or ""
        local lv = z.l or z.level or 1
        local sec = z.s or z.activeSeconds or 0
        local ea = z.a or z.enteredAt or 0
        local la = z.b or z.leftAt or ea
        local vis = z.v or z.visits or 1
        local sid = z.sid or z.sessionId or ""

        if keepLast then
            coalesced[#coalesced + 1] = z
        elseif activeSessionId and activeSessionId ~= "" and sid == activeSessionId then
            coalesced[#coalesced + 1] = AC.MakeZoneRow(mid, zn, z.sz or z.subzone, lv, sec, ea, la, sid, vis)
        else
            local key = tostring(mid) .. "|" .. zn .. "|" .. tostring(lv)
            local row = byKey[key]
            if not row then
                row = AC.MakeZoneRow(mid, zn, nil, lv, sec, ea, la, nil, vis)
                byKey[key] = row
                coalesced[#coalesced + 1] = row
            else
                row.s = (row.s or 0) + sec
                row.v = (row.v or 1) + vis
                if ea > 0 and ((row.a or 0) == 0 or ea < row.a) then row.a = ea end
                if la > (row.b or 0) then row.b = la end
            end
        end
    end

    local rolled = 0
    local limit = keepLast or ZONE_ROLLUP_MAX_ROWS
    if #coalesced > limit then
        local excess = #coalesced - limit
        local ztt = db.summary.zoneTimeTotals
        if type(ztt) ~= "table" then
            ztt = {}
            db.summary.zoneTimeTotals = ztt
        end
        for i = 1, excess do
            local r = coalesced[i]
            local mid = r.m or r.mapId or 0
            local zn = r.z or r.zone or ""
            local lv = r.l or r.level or 1
            local sec = r.s or r.activeSeconds or 0
            local vis = r.v or r.visits or 1
            local zKey = (mid > 0) and ("m:" .. tostring(mid)) or ("n:" .. zn)
            local bucket = ztt[zKey]
            if not bucket then
                bucket = { m = mid, z = zn, s = 0, v = 0, lo = lv, hi = lv }
                ztt[zKey] = bucket
            end
            bucket.s = (bucket.s or 0) + sec
            bucket.v = (bucket.v or 0) + vis
            if lv < (bucket.lo or 999) then bucket.lo = lv end
            if lv > (bucket.hi or 0) then bucket.hi = lv end
            local first, last = r.a or r.enteredAt or 0, r.b or r.leftAt or 0
            if first > 0 and ((bucket.a or 0) == 0 or first < bucket.a) then bucket.a = first end
            if last > (bucket.b or 0) then bucket.b = last end
            rolled = rolled + 1
        end
        local kept = {}
        for i = excess + 1, #coalesced do
            kept[#kept + 1] = coalesced[i]
        end
        coalesced = kept
    end

    db.zoneSessions = coalesced
    return rolled
end

function AC.CompactCharacterSchemaV8(db, now)
    if type(db) ~= "table" then return end
    now = now or AC.Now()
    db.summary = db.summary or {}

    -- 1. Deduplicate legacySnapshot into ForeverTaleDB.accountHeritage + compact per-char exploreState
    if type(db.legacySnapshot) == "table" and next(db.legacySnapshot) ~= nil then
        for _, entry in pairs(db.legacySnapshot) do
            if type(entry) == "table" and entry.id then
                AC.UpsertAccountHeritage(entry, db)
            end
        end
    end
    db.legacySnapshot = nil

    -- 2. Lossless Gold Ledger rollup + compact short keys
    AC.RollupGoldLedger(db, now)

    -- 3. Lossless Zone Sessions coalescing + >300 rollup into summary.zoneTimeTotals
    AC.RollupZoneSessions(db)

    -- 4. Rollup old sessions (>3) into summary.rolledUpSessions and strip zero defaults
    if type(db.sessions) == "table" and #db.sessions > 0 then
        local keepSessions = 3
        if #db.sessions > keepSessions then
            local excess = #db.sessions - keepSessions
            local rs = db.summary.rolledUpSessions
            if type(rs) ~= "table" then
                rs = { count = 0, activeSeconds = 0, afkSeconds = 0 }
                db.summary.rolledUpSessions = rs
            end
            for i = 1, excess do
                local s = db.sessions[i]
                rs.count = (rs.count or 0) + 1
                rs.activeSeconds = (rs.activeSeconds or 0) + (s.activeSeconds or 0)
                rs.afkSeconds = (rs.afkSeconds or 0) + (s.afkSeconds or 0)
            end
            local kept = {}
            for i = excess + 1, #db.sessions do
                kept[#kept + 1] = db.sessions[i]
            end
            db.sessions = kept
        end
        for i = 1, #db.sessions do
            local s = db.sessions[i]
            if type(s) == "table" then
                if (s.afkSeconds or 0) == 0 then s.afkSeconds = nil end
                if (s.xpGained or 0) == 0 then s.xpGained = nil end
                if (s.copperDelta or 0) == 0 then s.copperDelta = nil end
            end
        end
    end

    -- 5. Compact questEvents to short keys with transparent compat metatable
    if type(db.questEvents) == "table" and #db.questEvents > 0 then
        local qe = {}
        for i = 1, #db.questEvents do
            local q = db.questEvents[i]
            if type(q) == "table" then
                if rawget(q, "q") ~= nil then
                    qe[#qe + 1] = setmetatable(q, QUEST_ROW_MT)
                else
                    qe[#qe + 1] = AC.MakeQuestRow(
                        q.questId, q.title, q.level, q.mapId, q.zone,
                        q.turnedInAt, q.acceptedAt, q.xpReward, q.copperReward
                    )
                end
            end
        end
        db.questEvents = qe
    end

    -- 6. Compact deathRecords & flightRecords with transparent compat metatables
    if type(db.deathRecords) == "table" and #db.deathRecords > 0 then
        local dr = {}
        for i = 1, #db.deathRecords do
            local d = db.deathRecords[i]
            if type(d) == "table" then
                if rawget(d, "t") ~= nil and rawget(d, "diedAt") == nil then
                    dr[#dr + 1] = setmetatable(d, DEATH_ROW_MT)
                else
                    local row = AC.MakeDeathRow(
                        d.level, d.mapId, d.zone, d.subzone, d.x, d.y,
                        d.inInstance, d.diedAt, d.killerName, d.killingSpell, d.damageAmount
                    )
                    row.rivalSource, row.rivalKey, row.rivalHint = d.rivalSource, d.rivalKey, d.rivalHint
                    row.rivalUpdatedAt, row.rivalRemoved = d.rivalUpdatedAt, d.rivalRemoved
                    row.rivalOriginalSource, row.rivalOriginalKiller = d.rivalOriginalSource, d.rivalOriginalKiller
                    dr[#dr + 1] = row
                end
            end
        end
        db.deathRecords = dr
    end
    if type(db.flightRecords) == "table" and #db.flightRecords > 0 then
        local fl = {}
        for i = 1, #db.flightRecords do
            local f = db.flightRecords[i]
            if type(f) == "table" then
                if rawget(f, "d") ~= nil and rawget(f, "durationSec") == nil then
                    fl[#fl + 1] = setmetatable(f, FLIGHT_ROW_MT)
                else
                    fl[#fl + 1] = AC.MakeFlightRow(
                        f.level, f.startedAt, f.landedAt, f.durationSec,
                        f.fromMapId, f.fromZone, f.fromSubzone, f.fromNode,
                        f.toMapId, f.toZone, f.toSubzone, f.toNode, f.costCopper
                    )
                end
            end
        end
        db.flightRecords = fl
    end

    -- 7. Compact partyTime, gearCatalog, milestones with transparent read/write compat metatables
    if type(db.partyTime) == "table" then
        for pk, pr in pairs(db.partyTime) do
            if type(pr) == "table" then
                if rawget(pr, "s") ~= nil and rawget(pr, "seconds") == nil then
                    setmetatable(pr, PARTY_ROW_MT)
                else
                    local nr = {}
                    local secs = pr.seconds or 0
                    nr.s = secs
                    if (pr.lastSeen or 0) > 0 then nr.l = pr.lastSeen end
                    if pr.firstSeen and pr.lastSeen and (pr.lastSeen - pr.firstSeen) > (secs + 60) then nr.f = pr.firstSeen end
                    if pr.className and pr.className ~= "" then nr.c = pr.className end
                    if pr.classToken and pr.classToken ~= "" then nr.ct = pr.classToken end
                    if (pr.level or 0) > 0 then nr.lv = pr.level end
                    if pr.guild and pr.guild ~= "" then nr.g = pr.guild end
                    if pr.guid and pr.guid ~= "" then nr.id = pr.guid end
                    if pr.lastZone and pr.lastZone ~= "" then nr.z = pr.lastZone end
                    if (pr.dungeonRuns or 0) > 0 then nr.dr = pr.dungeonRuns end
                    if (pr.bossKillsTogether or 0) > 0 then nr.bk = pr.bossKillsTogether end
                    if pr.lastDungeon and pr.lastDungeon ~= "" then nr.ld = pr.lastDungeon end
                    if (pr.lastDungeonAt or 0) > 0 then nr.lda = pr.lastDungeonAt end
                    if pr.lastDungeonKind and pr.lastDungeonKind ~= "" then nr.ldk = pr.lastDungeonKind end
                    if pr.note and pr.note ~= "" then nr.nt = pr.note end
                    if type(pr.runs) == "table" and #pr.runs > 0 then nr.r = pr.runs end
                    if pr.name and pr.name ~= "" and pr.name ~= pk then nr.nm = pr.name end
                    db.partyTime[pk] = setmetatable(nr, PARTY_ROW_MT)
                end
            end
        end
    end

    if type(db.gearCatalog) == "table" then
        for k, g in pairs(db.gearCatalog) do
            if type(g) == "table" then
                if rawget(g, "n") ~= nil and rawget(g, "name") == nil then
                    setmetatable(g, GEAR_ROW_MT)
                else
                    local nr = {}
                    for lk, sk in pairs(GEAR_LONG_TO_SHORT) do
                        local fv = g[lk]
                        if fv ~= nil and fv ~= "" then
                            local skip = false
                            if lk == "isWeapon" and fv == false then skip = true
                            elseif (lk == "killsWith" or lk == "equippedSec") and fv == 0 then skip = true
                            elseif lk == "minLevel" and fv == g.firstLevel then skip = true
                            end
                            if not skip then nr[sk] = fv end
                        end
                    end
                    for fk, fv in pairs(g) do
                        if not GEAR_LONG_TO_SHORT[fk] and fv ~= nil and fv ~= "" then
                            nr[fk] = fv
                        end
                    end
                    db.gearCatalog[k] = setmetatable(nr, GEAR_ROW_MT)
                end
            end
        end
    end

    if type(db.milestones) == "table" then
        for i = 1, #db.milestones do
            local m = db.milestones[i]
            if type(m) == "table" then
                if rawget(m, "ty") ~= nil and rawget(m, "type") == nil then
                    setmetatable(m, MILESTONE_ROW_MT)
                else
                    local nr = {
                        l = m.level,
                        t = m.occurredAt,
                        ty = m.type,
                        n = m.title,
                        m = m.mapId,
                        z = m.zone,
                    }
                    if m.subzone and m.subzone ~= "" and m.subzone ~= m.zone then nr.sz = m.subzone end
                    if type(m.detail) == "table" and next(m.detail) ~= nil then nr.d = m.detail end
                    if m.type == "custom_note" then
                        nr.id, nr.noteKey, nr.editedAt = m.id, m.noteKey, m.editedAt
                    end
                    db.milestones[i] = setmetatable(nr, MILESTONE_ROW_MT)
                end
            end
        end
    end

    -- 8. Fold historical combatStats date/level prefix into 0|0|mapId|npcId|name|rank
    if type(db.combatStats) == "table" and next(db.combatStats) ~= nil then
        local folded = {}
        local changed = false
        for k, cnt in pairs(db.combatStats) do
            if type(k) == "string" then
                local dPart, lPart, mid, nid, nm, rk = k:match("([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|(.*)")
                if nm and (dPart ~= "0" or lPart ~= "0") then
                    local fk = "0|0|" .. (mid or "0") .. "|" .. (nid or "0") .. "|" .. nm .. "|" .. (rk or "normal")
                    folded[fk] = (folded[fk] or 0) + (tonumber(cnt) or 0)
                    changed = true
                else
                    folded[k] = (folded[k] or 0) + (tonumber(cnt) or 0)
                end
            end
        end
        if changed then
            db.combatStats = folded
        end
    end
end

function AC.MigrateDBToV8()
    if not ForeverTaleDB or type(ForeverTaleDB.characters) ~= "table" then
        return false
    end
    local now = AC.Now()
    local prevSchema = tonumber(ForeverTaleDB.schemaVersion) or 0
    ForeverTaleDB.accountHeritage = ForeverTaleDB.accountHeritage or {}
    ForeverTaleDB.accountHeritageCats = ForeverTaleDB.accountHeritageCats or {}
    AC.HydrateAccountHeritage()

    for _, cdb in pairs(ForeverTaleDB.characters) do
        if type(cdb) == "table" then
            local needsCompact = (prevSchema < AC.SCHEMA_VERSION)
                or (type(cdb.legacySnapshot) == "table" and next(cdb.legacySnapshot) ~= nil)
                or (type(cdb.goldLedger) == "table" and #cdb.goldLedger > GOLD_ROLLUP_MAX_ROWS)
                or (type(cdb.zoneSessions) == "table" and #cdb.zoneSessions > ZONE_ROLLUP_MAX_ROWS)
                or (type(cdb.sessions) == "table" and #cdb.sessions > 20)
            if needsCompact then
                AC.CompactCharacterSchemaV8(cdb, now)
            else
                AC.HydrateCompactDB(cdb)
                if type(cdb.goldLedger) == "table" then cdb.goldLedger = AC.GoldHistory(cdb.goldLedger) end
            end
            if type(cdb.deathRecords) == "table" then RemoveDuplicateDeaths(cdb.deathRecords) end
        end
    end
    ForeverTaleDB.schemaVersion = AC.SCHEMA_VERSION
    return true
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
        if AC.IsSecret(inInst) or AC.IsSecret(instType) then return false end
        if inInst == true or (type(instType) == "string" and instType ~= "" and instType ~= "none") then
            return false
        end
    end
    if type(UnitInBattleground) == "function" then
        local bg = AC.SafeCall(UnitInBattleground, "player")
        if AC.IsSecret(bg) or (bg ~= nil and bg ~= false and bg ~= 0) then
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
    if AC.GetSetting("quietMode") or AC.GetSetting("autoScreenshot") ~= true then
        return false, "disabled"
    end
    if AC.GetSetting(rule.setting) ~= true then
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
        if AC.GetSetting("quietMode") or AC.GetSetting("autoScreenshot") ~= true
            or AC.GetSetting(rule.setting) ~= true or (rule.openWorldOnly and not AC.IsInOpenWorld()) then
            return
        end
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

-- Validate before the first login handler starts timers or migrates anything.
-- In particular, never silently downgrade a save made by a newer addon.
local function StorageError()
    local invalid = AC.L["存档结构异常，已暂停记录。请备份存档并检查文件。"]
    local account = ForeverTaleDB
    if (account ~= nil and type(account) ~= "table")
        or (ForeverTaleCharDB ~= nil and type(ForeverTaleCharDB) ~= "table") then return invalid end
    if account and account.characters ~= nil and type(account.characters) ~= "table" then return invalid end
    local function checkVersion(db)
        if not db or db.schemaVersion == nil then return end
        local version = AC.ReadCounter(db.schemaVersion)
        if not version then return invalid end
        if version > AC.SCHEMA_VERSION then
            return AC.L["存档来自较新版本，已暂停记录。请更新 ForeverTale 后重载界面。"]
        end
    end
    local err = checkVersion(account)
    if err then return err end
    if not (account and HasAnyKey(account.characters)) and type(AzerothChronicleDB) == "table"
        and HasAnyKey(AzerothChronicleDB.characters) then
        account = AzerothChronicleDB
        err = checkVersion(account)
        if err then return err end
    end
    if not account then return end
    for _, db in pairs(account.characters or {}) do
        if type(db) ~= "table" or type(db.meta) ~= "table" or type(db.summary) ~= "table" then return invalid end
        for _, key in ipairs({ "sessions", "milestones", "goldLedger", "zoneSessions", "levelHistory",
            "flightRecords", "questEvents", "deathRecords", "serverProfile", "deletedNotes" }) do
            if db[key] ~= nil and type(db[key]) ~= "table" then return invalid end
        end
    end
end

function AC.InitDB()
    AC.storageError = StorageError()
    if AC.storageError then return nil end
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
    local prevSchema = tonumber(ForeverTaleDB.schemaVersion) or 0
    ForeverTaleDB.addonVersion = AC.VERSION
    if type(ForeverTaleDB.settings) ~= "table" then ForeverTaleDB.settings = {} end
    -- Preserve legacy /ft screenshot opt-in for upgrading players without overwriting explicit choices
    if ForeverTaleDB.settings.autoScreenshot == nil and ForeverTaleDB.settings.autoScreenshotOnLevelUp == true then
        ForeverTaleDB.settings.autoScreenshot = true
    end
    for k, v in pairs(DEFAULT_SETTINGS) do
        if type(ForeverTaleDB.settings[k]) ~= type(v) then
            ForeverTaleDB.settings[k] = v
        end
    end
    -- Migrate deprecated "ribbon" mode cleanly to "card"
    if ForeverTaleDB.settings.hudMode == "ribbon" then
        ForeverTaleDB.settings.hudMode = "card"
    end
    -- Load on-demand English locale pack if saved preference or client locale is English
    if AC.IsEnglish and AC.IsEnglish() and AC.EnsureEnglishLocaleLoaded then
        AC.EnsureEnglishLocaleLoaded(true)
    end
    ForeverTaleDB.characters = ForeverTaleDB.characters or {}
    ForeverTaleDB.hunterPetDiscoveries = ForeverTaleDB.hunterPetDiscoveries or {}
    ForeverTaleDB.accountHeritage = ForeverTaleDB.accountHeritage or {}
    ForeverTaleDB.accountHeritageCats = ForeverTaleDB.accountHeritageCats or {}

    -- Automatic idempotent Schema v8 migration & compact-row hydration across ALL characters
    ForeverTaleDB.schemaVersion = prevSchema
    AC.MigrateDBToV8()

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
        local openingMoney = AC.ReadCounter(AC.SafeCall(GetMoney))
        local openingLevel = AC.ReadCounter(AC.SafeCall(UnitLevel, "player"))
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
                lastMoney = openingMoney,
                levelZoneSeconds = {},
                levelQuests = 0,
                levelKills = 0,
                levelDeaths = 0,
                levelGoldDelta = 0,
                highestGoldSeen = openingMoney,
                highestGoldLevel = openingMoney and openingLevel,
                highestGoldAt = openingMoney and AC.Now(),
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
            dungeonStats = {},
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
        s.highestGoldSeen = s.highestGoldSeen or s.lastMoney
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
        db.dungeonStats = db.dungeonStats or {}
    end

    AC.db = db
    -- Old journals could drop note IDs during compaction. Never guess which of
    -- several undifferentiated notes from the same second a remote deletion meant.
    local missing, nextId = {}, AC.ReadCounter(db.nextEventId) or 1
    for _, m in ipairs(db.milestones or {}) do
        if m.type == "custom_note" then
            local id = AC.ReadCounter(m.id)
            if id and id > 0 then
                nextId = math.max(nextId, id + 1)
            else
                local ts = m.occurredAt or 0
                missing[ts] = (missing[ts] or 0) + 1
            end
        end
    end
    db.nextEventId = math.max(1, nextId)
    if next(missing) then
        for _, m in ipairs(db.milestones) do
            if m.type == "custom_note" and (AC.ReadCounter(m.id) or 0) == 0 then
                m.id = AC.NextEventId()
                local ts = m.occurredAt or 0
                if ts > 0 and missing[ts] == 1 then m.noteKey = m.noteKey or (ts .. ":0") end
            end
        end
    end
    ForeverTaleCharDB = ForeverTaleCharDB or {
        activeQuests = {},
        questTitles = {},
        uiPos = nil,
        hudCardPos = nil,
    }
    ForeverTaleCharDB.activeQuests = ForeverTaleCharDB.activeQuests or {}
    ForeverTaleCharDB.questTitles = ForeverTaleCharDB.questTitles or {}
    AC.charDB = ForeverTaleCharDB
    MarkAllDomainsDirty()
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
    eventErrors = 0,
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
    if event == "PLAYER_LOGIN" then
        AC.storageError = StorageError()
        if AC.storageError then AC.Print(AC.storageError) end
    end
    if AC.storageError then return end
    local list = AC.handlers[event]
    if not list then
        return
    end
    AC.metrics.eventsDispatched = AC.metrics.eventsDispatched + 1
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok then
            -- Bounded diagnostics. Never persist the event arguments or error text.
            AC.metrics.eventErrors = AC.metrics.eventErrors + 1
            AC.metrics.lastFailedEvent = event
            AC.metrics.lastFailureAt = AC.Now()
            if AC.DEBUG then AC.Print("Event error [" .. event .. "]: " .. AC.SafeString(err, "?")) end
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
-- 4b. Combat-Safe Frame-Budget Coroutine / Step Scheduler (<= 2ms/frame, 0 Idle OnUpdate)
-- ============================================================================

local slicedJobs = {}
local slicedJobScheduled = false
local slicedJobPumping = false
local slicedJobRepump = false
local slicedCompletedCount = 0
local currentSliceStartMs = 0
local currentSliceBudgetMs = 1.8
local inSlicedCoroutine = false

local function NowMs()
    if type(debugprofilestop) == "function" then
        local ok, ms = pcall(debugprofilestop)
        if ok and type(ms) == "number" then
            return ms
        end
    end
    if type(GetTime) == "function" then
        local ok, sec = pcall(GetTime)
        if ok and type(sec) == "number" then
            return sec * 1000
        end
    end
    if os and type(os.clock) == "function" then
        return os.clock() * 1000
    end
    return 0
end

local function IsInCombatSafe()
    if type(InCombatLockdown) == "function" then
        return AC.SafeBool(AC.SafeCall(InCombatLockdown)) == true
    end
    return false
end

function AC.YieldIfOverBudget(budgetMs)
    if not inSlicedCoroutine then
        return false
    end
    if IsInCombatSafe() then
        coroutine.yield("combat")
        return true
    end
    local limit = budgetMs or currentSliceBudgetMs or 1.8
    if (NowMs() - currentSliceStartMs) >= limit then
        coroutine.yield("budget")
        return true
    end
    return false
end

local ScheduleSlicedPump

local function RunOneSlice()
    if IsInCombatSafe() then
        return false -- paused until PLAYER_REGEN_ENABLED
    end
    if #slicedJobs == 0 then
        return false
    end

    currentSliceStartMs = NowMs()
    local ranAny = false
    while #slicedJobs > 0 do
        if IsInCombatSafe() then
            return false
        end
        local job = slicedJobs[1]
        local budget = math.min(2.0, job.budgetMs or 1.8)
        currentSliceBudgetMs = budget
        if ranAny and (NowMs() - currentSliceStartMs) >= budget then
            break
        end
        ranAny = true

        if job.coro then
            inSlicedCoroutine = true
            local ok, res = coroutine.resume(job.coro)
            inSlicedCoroutine = false
            local dead = (not ok) or (coroutine.status(job.coro) == "dead")
            if not ok and AC.DEBUG then
                AC.Print("SlicedJob error [" .. tostring(job.name) .. "]: " .. tostring(res))
            end
            if dead then
                table.remove(slicedJobs, 1)
                slicedCompletedCount = slicedCompletedCount + 1
                if type(job.onDone) == "function" then
                    pcall(job.onDone, ok)
                end
            elseif res == "combat" or res == "budget" or (NowMs() - currentSliceStartMs) >= budget then
                break
            end
        elseif job.steps then
            local stepFn = job.steps[job.stepIdx]
            if type(stepFn) == "function" then
                job.stepIdx = job.stepIdx + 1
                local ok, res = pcall(stepFn)
                if not ok and AC.DEBUG then
                    AC.Print("SlicedStep error [" .. tostring(job.name) .. "]: " .. tostring(res))
                end
                if res == "yield" then
                    break
                end
            else
                job.stepIdx = job.stepIdx + 1
            end
            if job.stepIdx > #job.steps then
                table.remove(slicedJobs, 1)
                slicedCompletedCount = slicedCompletedCount + 1
                if type(job.onDone) == "function" then
                    pcall(job.onDone, true)
                end
            elseif (NowMs() - currentSliceStartMs) >= budget then
                break
            end
        else
            table.remove(slicedJobs, 1)
        end
    end

    return (#slicedJobs > 0) and (not IsInCombatSafe())
end

local function PumpSlicedJobs()
    slicedJobScheduled = false
    if slicedJobPumping then
        slicedJobRepump = true
        return
    end
    slicedJobPumping = true
    local guard = 0
    while true do
        slicedJobRepump = false
        local more = RunOneSlice()
        if more then
            ScheduleSlicedPump()
        end
        guard = guard + 1
        if (not slicedJobRepump) or guard >= 512 then
            break
        end
    end
    slicedJobPumping = false
end

ScheduleSlicedPump = function()
    if slicedJobScheduled or #slicedJobs == 0 or IsInCombatSafe() then
        return
    end
    slicedJobScheduled = true
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0, PumpSlicedJobs)
    else
        PumpSlicedJobs()
    end
end

function AC.RunSlicedJob(name, task, opts)
    opts = opts or {}
    if opts.replace and name then
        for i = #slicedJobs, 1, -1 do
            if slicedJobs[i].name == name then
                table.remove(slicedJobs, i)
            end
        end
    end
    local job = {
        name = name or "job",
        budgetMs = math.min(2.0, tonumber(opts.budgetMs) or 1.8),
        onDone = opts.onDone,
    }
    if type(task) == "function" then
        job.coro = coroutine.create(task)
    elseif type(task) == "table" then
        job.steps = task
        job.stepIdx = 1
    else
        return false
    end
    slicedJobs[#slicedJobs + 1] = job
    ScheduleSlicedPump()
    return true
end

function AC.GetSlicedJobStatus()
    return {
        activeCount = #slicedJobs,
        pausedForCombat = (#slicedJobs > 0) and IsInCombatSafe(),
        completedCount = slicedCompletedCount,
    }
end

AC.RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if #slicedJobs > 0 then
        ScheduleSlicedPump()
    end
end)

-- Ordered Login Init Pipeline: Heritage Scan -> Profile Chunked Scans -> Stamps Baseline Seed
-- Eliminates the login race (Stamps previously seeded at 4.5s before Profile scanned at 5.0s!)
function AC.RunLoginPipeline()
    if not AC.db then
        return false
    end
    return AC.RunSlicedJob("login_pipeline", function()
        -- Stage 1: Heritage Scan (chunked across frames, <= 1.8ms/frame)
        local heritageOk = false
        if AC.Heritage then
            if AC.Heritage.ScanAllInCoroutine then
                heritageOk = AC.Heritage.ScanAllInCoroutine()
            elseif AC.Heritage.ScanAll then
                heritageOk = AC.Heritage.ScanAll()
            end
        end
        AC.YieldIfOverBudget()

        -- Stage 2: Profile Scans (each stage chunked across frames, <= 1.8ms/frame)
        if AC.Profile then
            if AC.Profile.ScanAllInCoroutine then
                AC.Profile.ScanAllInCoroutine()
            elseif AC.Profile.ScanAll then
                AC.Profile.ScanAll()
            end
        end
        AC.YieldIfOverBudget()

        -- Stage 3: Stamps Baseline Seed (STRICTLY AFTER Heritage + Profile complete!)
        if AC.Stamps and AC.Stamps.CheckTierUps then
            AC.Stamps.CheckTierUps(true)
        end

        -- Post-pipeline login recommendation & live UI refresh
        if heritageOk and AC.Heritage and AC.Heritage.EmitLoginRecommendation then
            if C_Timer and type(C_Timer.After) == "function" then
                C_Timer.After(0.6, AC.Heritage.EmitLoginRecommendation)
            else
                AC.Heritage.EmitLoginRecommendation()
            end
        end
        if AC.RefreshUI and AC.uiFrame and AC.uiFrame:IsShown() then
            AC.RefreshUI(true)
        end
    end, { budgetMs = 1.8, replace = true })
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

-- ============================================================================
-- 6. Zero-Taint Combat-Safe ESC Hierarchical Close Helper (0 UISpecialFrames!)
-- ============================================================================
-- Lives in kernel Core so HUD Quick Menu ESC works BEFORE ForeverTale_UI loads.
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
