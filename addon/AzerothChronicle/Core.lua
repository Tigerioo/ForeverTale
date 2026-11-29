-- Azeroth Chronicle: Core initialization, WoW Forever (1.60.x / 12.x engine) compatibility layer,
-- and Secret Value safety helpers.

local ADDON_NAME, AC = ...
_G.AzerothChronicle = AC

AC.VERSION = "0.2.0"
AC.SCHEMA_VERSION = 1

-- ============================================================================
-- 1. Secret Value & API Safety Helpers (WoW Forever 1.60.x / 12.x Engine)
-- ============================================================================

--- Returns true if a value is safe to inspect/compare/serialize in Lua (not a 12.x Secret Value).
function AC.IsSafeValue(v)
    if v == nil then
        return true
    end
    if issecretvalue and issecretvalue(v) then
        return false
    end
    return true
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
    if type(v) == "number" then
        return v
    end
    local n = tonumber(v)
    return n or (fallback or 0)
end

function AC.Now()
    return time()
end

function AC.DateKey(ts)
    return date("%Y-%m-%d", ts or time())
end

function AC.FormatDuration(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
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

function AC.FormatMoney(copper)
    copper = math.floor(copper or 0)
    local sign = copper < 0 and "-" or ""
    local absCopper = math.abs(copper)
    local g = math.floor(absCopper / 10000)
    local s = math.floor((absCopper % 10000) / 100)
    local c = absCopper % 100
    if g > 0 then
        return string.format("%s%dg %ds", sign, g, s)
    elseif s > 0 then
        return string.format("%s%ds %dc", sign, s, c)
    else
        return string.format("%s%dc", sign, c)
    end
end

function AC.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cFFC89B3C[艾泽拉斯行纪]|r " .. tostring(msg))
end

function AC.GetClassColorRGB(classToken)
    local token = classToken
    if not token then
        local _, ct = UnitClass("player")
        token = AC.SafeString(ct, "")
    end
    if C_ClassColor and C_ClassColor.GetClassColor and token ~= "" then
        local c = C_ClassColor.GetClassColor(token)
        if c then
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
-- 2. Cross-Flavor Compatibility Helpers (Forever 1.60.x / Classic / Retail)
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

function AC.GetPlayerMapInfo()
    local mapID = 0
    if C_Map and C_Map.GetBestMapForUnit then
        local ok, id = pcall(C_Map.GetBestMapForUnit, "player")
        if ok and AC.IsSafeValue(id) and type(id) == "number" then
            mapID = id
        end
    end
    local zone = AC.SafeString(GetRealZoneText and GetRealZoneText() or GetZoneText(), "未知区域")
    if zone == "" then
        zone = "未知区域"
    end
    local subzone = AC.SafeString(GetSubZoneText and GetSubZoneText(), "")
    return mapID, zone, subzone
end

function AC.GetQuestTitleSafe(questID)
    if not questID then
        return "未知任务"
    end
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local ok, title = pcall(C_QuestLog.GetTitleForQuestID, questID)
        if ok and AC.IsSafeValue(title) and type(title) == "string" and title ~= "" then
            return title
        end
    end
    if C_QuestLog and C_QuestLog.GetQuestInfo then
        local ok, title = pcall(C_QuestLog.GetQuestInfo, questID)
        if ok and AC.IsSafeValue(title) and type(title) == "string" and title ~= "" then
            return title
        end
    end
    return "任务 #" .. tostring(questID)
end

function AC.IsPlayerAFK()
    local ok, afk = pcall(UnitIsAFK, "player")
    if ok and AC.IsSafeValue(afk) then
        return afk == true
    end
    return false
end

function AC.ParseNpcIDFromGUID(guid)
    if not AC.IsSafeValue(guid) or type(guid) ~= "string" then
        return 0
    end
    -- Format: Creature-0-xxxx-xxxx-xxxx-NPCID-SpawnUID
    local unitType, _, _, _, _, npcID = strsplit("-", guid)
    if unitType == "Creature" or unitType == "Vehicle" then
        return tonumber(npcID) or 0
    end
    return 0
end

-- ============================================================================
-- 3. SavedVariables Initialization & Character Profile
-- ============================================================================

function AC.InitDB()
    AzerothChronicleDB = AzerothChronicleDB or {}
    AzerothChronicleDB.schemaVersion = AC.SCHEMA_VERSION
    AzerothChronicleDB.addonVersion = AC.VERSION
    AzerothChronicleDB.settings = AzerothChronicleDB.settings or {
        autoScreenshotOnLevelUp = false,
        showLevelUpToast = true,
        trackZoneIntervalSec = 15,
        minimapAngle = 220,
        hudMode = "card",         -- "card" (迷你圆环伴侣块) | "off"
        hudLocked = false,
        hudCombatFade = true,
    }
    if not AzerothChronicleDB.settings.hudMode or AzerothChronicleDB.settings.hudMode == "ribbon" then
        AzerothChronicleDB.settings.hudMode = "card"
    end
    if AzerothChronicleDB.settings.hudCombatFade == nil then
        AzerothChronicleDB.settings.hudCombatFade = true
    end
    if not AzerothChronicleDB.settings.minimapAngle then
        AzerothChronicleDB.settings.minimapAngle = 220
    end
    AzerothChronicleDB.characters = AzerothChronicleDB.characters or {}

    local guid = AC.SafeString(UnitGUID("player"), "")
    local name = AC.SafeString(UnitName("player"), "Unknown")
    local realm = AC.SafeString(GetRealmName(), "UnknownRealm")
    if guid == "" then
        guid = realm .. "-" .. name
    end

    local _, classToken = UnitClass("player")
    local classLocalized = UnitClass("player")
    local raceLocalized = UnitRace("player")
    local faction = UnitFactionGroup("player")

    AC.charKey = guid
    local db = AzerothChronicleDB.characters[guid]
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
                currentLevel = UnitLevel("player") or 1,
                totalPlayedSec = 0,
                levelPlayedSec = 0,
                totalKills = 0,
                totalDeaths = 0,
                totalQuests = 0,
                lastMoney = GetMoney() or 0,
                levelZoneSeconds = {}, -- [zoneName] = seconds for current level (fast in-game UI)
            },
            sessions = {},
            levelHistory = {},
            zoneSessions = {},
            questEvents = {},
            combatStats = {},  -- keyed by "YYYY-MM-DD|level|mapID|npcID|npcName|rank" -> count
            deathRecords = {},
            goldLedger = {},
            milestones = {},
            partyTime = {},    -- keyed by "Name-Realm" -> { seconds = N, lastSeen = ts, sessions = N }
        }
        AzerothChronicleDB.characters[guid] = db
    else
        db.meta.name = name
        db.meta.realm = realm
        db.meta.flavor = AC.GetGameFlavor()
        db.meta.className = AC.SafeString(classLocalized, db.meta.className)
        db.meta.classToken = AC.SafeString(classToken, db.meta.classToken)
        db.meta.faction = AC.SafeString(faction, db.meta.faction)
        db.meta.race = AC.SafeString(raceLocalized, db.meta.race)
        db.partyTime = db.partyTime or {}
        db.summary.levelZoneSeconds = db.summary.levelZoneSeconds or {}
    end

    AC.db = db
    AzerothChronicleCharDB = AzerothChronicleCharDB or {
        activeQuests = {},
        uiPos = nil,
    }
    AC.charDB = AzerothChronicleCharDB
    return db
end

function AC.NextEventId()
    local id = AC.db.nextEventId or 1
    AC.db.nextEventId = id + 1
    return id
end

-- ============================================================================
-- 4. Event Frame Dispatcher
-- ============================================================================

AC.eventFrame = CreateFrame("Frame", "AzerothChronicleEventFrame")
AC.handlers = {}

function AC.RegisterEvent(event, fn)
    if not AC.handlers[event] then
        AC.handlers[event] = {}
        local ok = pcall(AC.eventFrame.RegisterEvent, AC.eventFrame, event)
        if not ok then
            -- Event may not exist in this flavor; skip gracefully.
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
    for _, fn in ipairs(list) do
        local ok, err = pcall(fn, ...)
        if not ok and AC.DEBUG then
            AC.Print("Event error [" .. tostring(event) .. "]: " .. tostring(err))
        end
    end
end)
