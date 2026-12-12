-- Replay the addon's real event handlers. No WoW client or player files required.
local AC, now, zone, level, money, xp = {}, 10000, "Forest", 4, nil, 350
local messages, timers, sent, shots = {}, {}, {}, 0
local tick
time, date, GetTime = function() return now end, os.date, function() return now end
CreateFrame = function() return { SetScript = function() end, RegisterEvent = function() end } end
GetBuildInfo = function() return "1.60.1", "1", "", 16001 end
UnitGUID = function() return "Player-A" end
UnitName = function() return "A" end
UnitLevel = function() return level end
GetMoney = function() return money end
UnitXP = function() return xp end
UnitXPMax = function() return 400 end
GetRealZoneText = function() return zone end
C_Map = { GetBestMapForUnit = function() return zone == "Forest" and 1 or 2 end }
C_Timer = {
    NewTicker = function(_, fn) tick = fn end,
    After = function(_, fn) timers[#timers + 1] = fn end,
}
SlashCmdList = {}
IsInGuild, IsInGroup = function() return false end, function() return true end
SendChatMessage = function(_, channel) sent[#sent+1] = channel end
Screenshot = function() shots = shots + 1 end
issecretvalue = function(v) return v == "restricted" end
for _, file in ipairs({"Core/Core", "Core/Insights", "Systems/Tracker", "UI/Alerts", "Tools/Commands"}) do
    assert(loadfile("addon/ForeverTale/" .. file .. ".lua"))("ForeverTale", AC)
end
AC.Print = function(msg) messages[#messages+1] = msg end
local function emit(event, ...)
    for _, fn in ipairs(assert(AC.handlers[event], event)) do fn(...) end
end
local slash = SlashCmdList.FOREVERTALE

assert(AC.SafeNumber(0/0, 12) == 12 and AC.SafeNumber(math.huge, 12) == 12)
assert(not AC.ReadCounter("restricted") and not AC.ReadCounter(-1) and not AC.ReadCounter(1.2))
assert(AC.ReadCounter(0) == 0)
emit("PLAYER_LOGIN")
local db = AC.db
assert(not AC.GetSetting("guildAnnounce"))
emit("TIME_PLAYED_MSG", 1200, 220)
now = now + 7
zone = "Lake"
emit("ZONE_CHANGED_NEW_AREA")
emit("ZONE_CHANGED")
assert(db.zoneSessions[1].activeSeconds == 7)
now = now + 5
level = 5
emit("PLAYER_LEVEL_UP", level)
emit("PLAYER_LEVEL_UP", level)
assert(#db.levelHistory == 1 and db.levelHistory[1].levelPlayedSec == 232)
assert(db.zoneSessions[2].activeSeconds == 5)
now = now + 3
emit("TIME_PLAYED_MSG", 1214, 234) -- previous level, delayed
assert(AC.state.pendingLevelUp)
emit("TIME_PLAYED_MSG", 1215, 3)
emit("TIME_PLAYED_MSG", -1, 0)
emit("TIME_PLAYED_MSG", 5, 9)
emit("TIME_PLAYED_MSG", "restricted", 0)
assert(db.levelHistory[1].totalPlayedSec == 1212 and db.summary.totalPlayedSec == 1215)
tick()
assert(db.summary.levelZoneSeconds.Lake == 3 and AC.state.session.activeSeconds == 15)

xp = nil
emit("PLAYER_XP_UPDATE", "player")
xp = 18
emit("PLAYER_XP_UPDATE", "player")
assert(AC.state.sessionXpGained == 68)
money = 500
emit("PLAYER_MONEY") -- first readable balance, not a receipt
assert(#db.goldLedger == 0 and db.summary.lastMoney == 500)
money = nil
emit("PLAYER_MONEY")
assert(#db.goldLedger == 0 and db.summary.lastMoney == 500)
money = 515
emit("PLAYER_MONEY")
money = 490
emit("PLAYER_MONEY")
assert(#db.goldLedger == 2 and db.goldLedger[1].deltaCopper == 15 and db.goldLedger[2].deltaCopper == -25)
emit("QUEST_TURNED_IN", 111, 10, 0)
emit("QUEST_TURNED_IN", 111, 10, 0)
emit("QUEST_TURNED_IN", 0, 0, 0)
money = 491
emit("PLAYER_MONEY")
assert(db.summary.totalQuests == 1 and db.goldLedger[3].category == "other")
emit("QUEST_TURNED_IN", 222, 10, 42)
money = 533
emit("PLAYER_MONEY")
assert(db.goldLedger[4].questId == 222 and db.goldLedger[4].mapId == 2 and db.questEvents[2].mapId == 2)
money = 0
emit("PLAYER_MONEY")
assert(AC.state.sessionGoldDelta == -500)
AC.RollupGoldLedger(db, now)
assert(db.goldLedger[4].mapId == 2 and db.goldLedger[4].questId == 222)

slash("prune confirm")
assert(#db.goldLedger == 5)
slash("prune 1")
slash("prune cancel")
slash("prune confirm")
assert(#db.goldLedger == 5)
slash("prune 1")
now = now + 61
slash("prune confirm")
assert(#db.goldLedger == 5)
slash("prune 1")
slash("prune confirm")
assert(#db.goldLedger == 1 and #db.questEvents == 1 and #db.zoneSessions == 1)
assert(db.summary.rolledUpGold.totalIn == 58 and db.summary.rolledUpGold.totalOut == 25)
assert(db.summary.zoneTimeTotals["m:1"].s == 7)
assert(db.summary.totalQuests == 2 and #db.levelHistory == 1)

slash("announce invalid")
assert(not AC.GetSetting("guildAnnounce"))
AC.Alerts.BroadcastToGuild("preview", true, "GUILD")
assert(#sent == 0) -- no silent fallback to party
AC.Alerts.BroadcastToGuild("requested", true, "PARTY")
assert(sent[1] == "PARTY")
IsInGuild = function() return true end
slash("announce on")
AC.SetSetting("autoScreenshot", true)
AC.TryAutoScreenshot("level_up")
slash("quiet on")
timers[#timers]()
assert(shots == 0 and AC.GetSetting("autoScreenshot") and AC.GetSetting("guildAnnounce"))
assert(not AC.Alerts.BroadcastToGuild("hidden", false))
slash("quiet off")
assert(AC.Alerts.BroadcastToGuild("enabled", false) and sent[2] == "GUILD")
emit("PLAYER_LOGOUT")
assert(db.zoneSessions[2].activeSeconds == 64 and db.sessions[1].activeSeconds == 76)
AC.InitDB()
assert(AC.GetSetting("guildAnnounce"))
print("tracker: events, counters, retention and automatic actions passed")

-- Note IDs survive compaction, reloading, edits, and merged collision remaps.
assert(loadfile("addon/ForeverTale/Systems/DeepData.lua"))("ForeverTale", AC)
db.milestones = {
    { ty = "custom_note", t = 1000, n = "old" },
    { ty = "custom_note", t = 1001, n = "a" },
    { ty = "custom_note", t = 1001, n = "b" },
    { ty = "custom_note", t = 1002, n = "remapped", id = 70, noteKey = "1002:5" },
}
db.nextEventId = 1
AC.InitDB()
local notes = db.milestones
assert(notes[1].id == 71 and notes[1].noteKey == "1000:0")
assert(notes[2].id ~= notes[3].id and not notes[2].noteKey and not notes[3].noteKey)
local fresh = AC.AddMilestone("custom_note", "new note")
assert(fresh.id == 74)
assert(AC.EditCustomNote(fresh.id, "  edited  ", "new note"))
assert(not AC.EditCustomNote(fresh.id, "stale", "new note"))
assert(AC.SetFeaturedQuote(fresh.id))
AC.CompactCharacterSchemaV8(db, now)
assert(notes[5].n == "edited" and notes[5].editedAt == now and notes[5].id == fresh.id)
assert(not AC.DeleteCustomNote(fresh.id, fresh.occurredAt, "new note"))
assert(AC.DeleteCustomNote(fresh.id, fresh.occurredAt, "edited"))
assert(db.deletedNotes[now .. ":74"] == now and not db.summary.featuredQuoteId)
assert(AC.DeleteCustomNote(70) and db.deletedNotes["1002:5"] == now)
assert(AC.DeleteCustomNote(71) and db.deletedNotes["1000:0"] == now)
assert(not AC.DeleteCustomNote(99, 1001, "a") and #notes == 2)
print("notes: legacy migration, edits, pinning and deletion history passed")
