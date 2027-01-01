-- ForeverTale: Slash Commands (/ft, /forevertale) & Retail 12.0 Safe Event Hub
-- Zero COMBAT_LOG_EVENT_UNFILTERED. Deferred safe Housing probe on ADDON_LOADED("Blizzard_HousingDashboard").

local _, AT = ...
local L = AT.L

local eventFrame = CreateFrame("Frame", "ForeverTaleEventFrame")
local heartbeatTicker = nil

-- A character switch starts a fresh Lua session. Keep the saved journal
-- until the player actually views it, even if login fires collection events.
local pending = {}
local enteredWorld, scheduled, journalRequested = false, false, false
local journalKeys = { mounts = true, pets = true, toys = true, transmog = true, boss = true, life = true, reputation = true }

-- Session-only timings. The game's loading screen, other addons and time
-- waiting for the next timer are deliberately outside these measurements.
local perf = AT.state.perf
local clock = type(GetTimePreciseSec) == "function" and GetTimePreciseSec

local function CheckJournalStamps()
    if AT.Stamps then pcall(AT.Stamps.CheckTierUps) end
end

local function CheckReputationStamp()
    if AT.Stamps then pcall(AT.Stamps.CheckTierUps, false, "exalted_rep") end
end

local function FlushRefresh()
    local start = clock and not perf.firstRefresh and clock()
    local dirty = pending
    pending, scheduled = {}, false
    local world = dirty.full or dirty.world
    local journal = dirty.full or dirty.journal
    if dirty.housing and AT.Grudge then pcall(AT.Grudge.SafeProbeHousing) end
    if dirty.companion and AT.Season and not (world or dirty.season) then pcall(AT.Season.RefreshCompanion) end
    if world or dirty.gear then AT.RefreshBasicMeta() end
    if (world or dirty.vault) and AT.Vault then pcall(AT.Vault.RefreshL1) end
    if (world or dirty.lockouts) and AT.Season then AT.Season.RequestLockouts() end
    if (world or dirty.season) and AT.Season then
        pcall(AT.Season.RefreshL1, dirty.instanceInfo) -- includes the weekly snapshot
    elseif dirty.gear and AT.Season then
        pcall(AT.Season.RecordWeeklySnapshot)
    end
    if (dirty.instanceInfo or dirty.lockouts) and not (world or dirty.season) and AT.Season then
        pcall(AT.Season.RefreshLockouts, dirty.instanceInfo)
    end
    if world or dirty.gear then
        -- Capturing a new snapshot already reads all equipped items.
        local captured
        if (dirty.login or dirty.gear) and AT.OutfitStudio then
            local ok, snap = pcall(AT.OutfitStudio.MaybeAutoSnapshot, dirty.login and "登录建档" or "装等变化")
            captured = ok and snap
        end
        if not captured and AT.Warband then pcall(AT.Warband.SyncCurrentCharacterDetails) end
    end
    if (dirty.world or dirty.roster) and AT.Companions then pcall(AT.Companions.OnRosterChanged) end
    if (journal or dirty.transmog) and AT.OutfitStudio then AT.OutfitStudio.InvalidateCache() end
    if AT.Grudge then
        if journal then AT.Grudge.RecoverWeeklyKills() end
        if journal or dirty.mounts or dirty.pets or dirty.toys or dirty.transmog then
            pcall(AT.Grudge.RefreshCollectionsL1, journal and { full = true } or dirty)
        end
        if journal or dirty.boss then pcall(AT.Grudge.SyncOfficialBossKills) end
    end
    if journal or dirty.life then
        if AT.Life then pcall(AT.Life.RefreshL1) end
    elseif AT.Life then
        if dirty.reputation then
            pcall(AT.Life.RefreshExalted)
            if AT.Life.RefreshRenown then pcall(AT.Life.RefreshRenown) end
        end
        if world and journalRequested then pcall(AT.Life.RefreshPinnedAchievements) end
    end
    if AT.Stamps then
        if journal or dirty.life or dirty.mounts or dirty.pets or dirty.toys or dirty.transmog or dirty.boss then
            AT.AfterScans(CheckJournalStamps)
        else
            if dirty.reputation then AT.AfterScans(CheckReputationStamp) end
            if world or dirty.gear or dirty.season or dirty.vault then
                pcall(AT.Stamps.CheckTierUps, true)
            end
        end
    end
    AT.ScheduleRefresh()
    if start then perf.firstRefresh = clock() - start end
end

function AT.RequestRefresh(key)
    if key == "full" or key == "journal" then
        journalRequested = true
    elseif not journalRequested and journalKeys[key] then
        -- First open will read the latest state for all of these at once.
        return
    end
    pending[key] = true
    if not enteredWorld or scheduled then return end
    scheduled = true
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0.25, FlushRefresh)
    else
        FlushRefresh()
    end
end

function AT.EnsureJournalData()
    if not journalRequested then AT.RequestRefresh("journal") end
end

local function OnPlayerLogin()
    local start = clock and clock()
    if not AT.InitDB() then return end
    if start then perf.init = clock() - start end
    if AT.HUD then pcall(AT.HUD.BuildMinimapButton) end
    if AT.Vault and AT.Vault.InstallHooks then AT.Vault.InstallHooks() end
    if AT.Grudge and AT.Grudge.EnsureDefaults then AT.Grudge.EnsureDefaults() end
    if AT.Grudge then AT.SafeCall(AT.Grudge.InstallDropTooltips) end

    pending.login = true

    if AT.HUD then
        pcall(AT.HUD.Build)
    end
    if AT.Settings then
        pcall(AT.Settings.Build)
    end

    -- Request /played silently once on login
    if type(RequestTimePlayed) == "function" then
        pcall(RequestTimePlayed)
    end

    -- Start 30s lightweight heartbeat for non-capital wilderness footprints & 24h heatmap
    if not heartbeatTicker and C_Timer and type(C_Timer.NewTicker) == "function" then
        heartbeatTicker = C_Timer.NewTicker(30, function()
            if AT.Life and AT.Life.OnHeartbeat then
                pcall(AT.Life.OnHeartbeat, 30)
            end
            if AT.Season and AT.Season.CheckDelveState then
                pcall(AT.Season.CheckDelveState)
            end
            AT.ScheduleHUDRefresh()
        end)
    end

    if AT.Changelog and AT.Changelog.MaybeShowOnLogin then
        pcall(AT.Changelog.MaybeShowOnLogin)
    end

    AT.Print(string.format("v%s 已就绪 · 输入 |cFF6DE2D8/ft|r 打开艾泽拉斯永恒手账（/ft studio 直达 3D 试衣间）。", AT.VERSION))
    if start then perf.login = clock() - start end
end

local EVENTS = {
    "PLAYER_LOGIN",
    "PLAYER_ENTERING_WORLD",
    "ADDON_LOADED",
    "GROUP_ROSTER_UPDATE",
    "CHALLENGE_MODE_COMPLETED",
    "CHALLENGE_MODE_MAPS_UPDATE",
    "MYTHIC_PLUS_NEW_WEEKLY_RECORD",
    "PVP_RATED_STATS_UPDATE",
    "PVP_REWARDS_UPDATE",
    "MAJOR_FACTION_RENOWN_LEVEL_CHANGED",
    "MAJOR_FACTION_UNLOCKED",
    "ACCOUNT_MONEY",
    "WEEKLY_REWARDS_ITEM_CHANGED",
    "HOUSING_STORAGE_UPDATED",
    "HOUSING_STORAGE_ENTRY_UPDATED",
    "MYTHIC_PLUS_CURRENT_AFFIX_UPDATE",
    "ENCOUNTER_START",
    "ENCOUNTER_END",
    "BOSS_KILL",
    "UPDATE_INSTANCE_INFO",
    "WEEKLY_REWARDS_UPDATE",
    "WEEKLY_REWARDS_SHOW",
    "WEEKLY_REWARDS_HIDE",
    "PERKS_ACTIVITIES_UPDATED",
    "PERKS_ACTIVITY_COMPLETED",
    "CURRENCY_DISPLAY_UPDATE",
    "PLAYER_MONEY",
    "AUCTION_HOUSE_SHOW",
    "AUCTION_HOUSE_CLOSED",
    "CRAFTINGORDERS_SHOW_CUSTOMER",
    "CRAFTINGORDERS_HIDE_CUSTOMER",
    "MERCHANT_SHOW",
    "MERCHANT_CLOSED",
    "MAIL_SHOW",
    "MAIL_CLOSED",
    "QUEST_TURNED_IN",
    "NEW_MOUNT_ADDED",
    "PET_JOURNAL_LIST_UPDATE",
    "TOYS_UPDATED",
    "TRANSMOG_COLLECTION_UPDATED",
    "CHAT_MSG_LOOT",
    "ENCOUNTER_LOOT_RECEIVED",
    "LOOT_READY",
    "LOOT_OPENED",
    "ACHIEVEMENT_EARNED",
    "UPDATE_FACTION",
    "FACTION_STANDING_CHANGED",
    "TIME_PLAYED_MSG",
    "SCENARIO_COMPLETED",
    "PLAYER_DEAD",
    "PLAYER_LEVEL_UP",
    "PLAYER_EQUIPMENT_CHANGED",
    "ITEM_DATA_LOAD_RESULT",
    "PLAYER_AVG_ITEM_LEVEL_UPDATE",
    "SKILL_LINES_CHANGED",
    "ZONE_CHANGED_NEW_AREA",
    "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED",
}

for _, ev in ipairs(EVENTS) do
    pcall(eventFrame.RegisterEvent, eventFrame, ev)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        OnPlayerLogin()
        return
    end
    if not AT.state.initialized then return end

    if event == "ADDON_LOADED" then
        local loadedName = AT.SafeString(select(1, ...), "")
        if loadedName == "Blizzard_HousingDashboard" and AT.Grudge and AT.Grudge.SafeProbeHousing then
            if C_Timer and type(C_Timer.After) == "function" then
                C_Timer.After(1.0, AT.Grudge.SafeProbeHousing)
            else
                AT.Grudge.SafeProbeHousing()
            end
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        local start = clock and not enteredWorld and clock()
        -- Some UIs create Minimap after PLAYER_LOGIN. Never reposition a
        -- button that's already been picked up by a minimap manager.
        if not enteredWorld and AT.HUD then pcall(AT.HUD.BuildMinimapButton) end
        if not enteredWorld then
            if C_MythicPlus then AT.SafeCall(C_MythicPlus.RequestMapInfo) end
            AT.SafeCall(RequestRatedInfo)
        end
        enteredWorld = true
        AT.RequestRefresh("world")
        if AT.Season and AT.Season.CheckDelveState then AT.Season.CheckDelveState() end
        if start then perf.world = clock() - start end
    elseif event == "GROUP_ROSTER_UPDATE" then
        AT.RequestRefresh("roster")
    elseif event == "CHALLENGE_MODE_COMPLETED" then
        if AT.Season then AT.Season.OnChallengeModeCompleted() end
        if AT.Stamps then pcall(AT.Stamps.CheckTierUps, true) end
    elseif event == "UPDATE_INSTANCE_INFO" then
        AT.RequestRefresh("instanceInfo")
    elseif event == "MYTHIC_PLUS_CURRENT_AFFIX_UPDATE" or event == "CHALLENGE_MODE_MAPS_UPDATE"
        or event == "MYTHIC_PLUS_NEW_WEEKLY_RECORD" or event == "PVP_RATED_STATS_UPDATE" or event == "PVP_REWARDS_UPDATE" then
        AT.RequestRefresh("season")
    elseif event == "BOSS_KILL" then
        if AT.Season then AT.Season.OnBossKill(...) end
    elseif event == "ENCOUNTER_START" then
        if AT.Season then AT.Season.OnEncounterStart(...) end
    elseif event == "ENCOUNTER_END" then
        if AT.Season then AT.Season.OnEncounterEnd(...) end
    elseif event == "ACCOUNT_MONEY" or event == "WEEKLY_REWARDS_ITEM_CHANGED"
        or event == "WEEKLY_REWARDS_UPDATE" or event == "PERKS_ACTIVITIES_UPDATED"
        or event == "PERKS_ACTIVITY_COMPLETED" or event == "CURRENCY_DISPLAY_UPDATE" then
        AT.RequestRefresh("vault")
    elseif event == "WEEKLY_REWARDS_SHOW" then
        AT.state.uiContext.vaultOpen = true
        if AT.Vault then AT.Vault.RefreshL1() end
    elseif event == "WEEKLY_REWARDS_HIDE" then
        AT.state.uiContext.vaultOpen = false
    elseif event == "PLAYER_MONEY" then
        if AT.Vault then AT.Vault.OnMoneyChanged() end
    elseif event == "AUCTION_HOUSE_SHOW" then
        AT.state.uiContext.auction = true
    elseif event == "AUCTION_HOUSE_CLOSED" then
        AT.state.uiContext.auction = false
    elseif event == "CRAFTINGORDERS_SHOW_CUSTOMER" then
        AT.state.uiContext.craftingOrder = true
    elseif event == "CRAFTINGORDERS_HIDE_CUSTOMER" then
        AT.state.uiContext.craftingOrder = false
    elseif event == "MERCHANT_SHOW" then
        AT.state.uiContext.merchant = true
    elseif event == "MERCHANT_CLOSED" then
        AT.state.uiContext.merchant = false
    elseif event == "MAIL_SHOW" then
        AT.state.uiContext.mail = true
    elseif event == "MAIL_CLOSED" then
        AT.state.uiContext.mail = false
    elseif event == "QUEST_TURNED_IN" then
        AT.state.sessionQuests = (AT.state.sessionQuests or 0) + 1
        AT.state.uiContext.questRewardTs = AT.Now()
        AT.ScheduleHUDRefresh()
    elseif event == "NEW_MOUNT_ADDED" then
        if AT.Grudge then AT.Grudge.OnMountAdded(...) end
        AT.RequestRefresh("mounts")
    elseif event == "PET_JOURNAL_LIST_UPDATE" then
        AT.RequestRefresh("pets")
    elseif event == "TOYS_UPDATED" then
        AT.RequestRefresh("toys")
    elseif event == "TRANSMOG_COLLECTION_UPDATED" then
        AT.RequestRefresh("transmog")
    elseif event == "CHAT_MSG_LOOT" then
        local msg, sender = ...
        local senderGUID = select(12, ...)
        if AT.Vault then AT.Vault.OnLootMessage(msg) end
        if AT.Grudge then AT.Grudge.OnLootMessage(msg, sender, senderGUID) end
    elseif event == "ENCOUNTER_LOOT_RECEIVED" then
        local _, itemID, _, _, playerName = ...
        if AT.Grudge and AT.Grudge.IsPlayerLootRecipient(playerName) then AT.Grudge.OnPersonalLoot(itemID) end
    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        if AT.Grudge and AT.Grudge.OnLootReady then AT.Grudge.OnLootReady() end
    elseif event == "HOUSING_STORAGE_UPDATED" or event == "HOUSING_STORAGE_ENTRY_UPDATED" then
        AT.RequestRefresh("housing")
    elseif event == "MAJOR_FACTION_RENOWN_LEVEL_CHANGED" or event == "MAJOR_FACTION_UNLOCKED" then
        AT.RequestRefresh("reputation")
        AT.RequestRefresh("companion")
    elseif event == "UPDATE_FACTION" or event == "FACTION_STANDING_CHANGED" then
        AT.RequestRefresh("reputation")
    elseif event == "ACHIEVEMENT_EARNED" then
        if AT.Life then
            AT.Life.InvalidateAchievementCache()
            AT.Life.OnAchievementEarned(...)
        end
    elseif event == "TIME_PLAYED_MSG" then
        if AT.Life then AT.Life.OnPlayedTime(...) end
    elseif event == "SCENARIO_COMPLETED" then
        if AT.Season then AT.Season.OnScenarioCompleted() end
    elseif event == "PLAYER_DEAD" then
        AT.state.sessionDeaths = (AT.state.sessionDeaths or 0) + 1
        if AT.Season then AT.Season.OnDelveDeath() end
        if AT.RetailAtlas and AT.RetailAtlas.RecordOutdoorDeath then
            pcall(AT.RetailAtlas.RecordOutdoorDeath)
        end
    elseif event == "ITEM_DATA_LOAD_RESULT" then
        local id, success = ...
        if AT.SafeBool(success) and AT.state.pendingGear and AT.state.pendingGear[AT.SafeNumber(id, 0)] then
            AT.RequestRefresh("gear")
        end
    elseif event == "PLAYER_AVG_ITEM_LEVEL_UPDATE" or event == "PLAYER_LEVEL_UP" or event == "PLAYER_EQUIPMENT_CHANGED" or event == "SKILL_LINES_CHANGED" then
        AT.RequestRefresh("gear")
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        if AT.Season then AT.Season.CheckDelveState() end
        AT.ScheduleHUDRefresh()
    elseif event == "PLAYER_REGEN_DISABLED" then
        if AT.HUD then AT.HUD.SetCombatFade(true) end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if AT.HUD then AT.HUD.SetCombatFade(false) end
        if AT.Changelog and AT.Changelog.OnCombatEnded then AT.Changelog.OnCombatEnded() end
    end
end)

-- ============================================================================
-- Slash Commands: /ft, /forevertale (plus silent /at alias)
-- ============================================================================

SLASH_FOREVERTALE1 = "/ft"
SLASH_FOREVERTALE2 = "/forevertale"
SLASH_FOREVERTALE3 = "/at"

SlashCmdList["FOREVERTALE"] = function(rawMsg)
    local msg = (rawMsg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local cmd, rest = msg:match("^(%S+)%s*(.-)$")
    cmd = cmd and cmd:lower() or ""

    if cmd == "" or cmd == "ui" or cmd == "open" then
        if AT.UI then AT.UI.Toggle() end
    elseif cmd == "season" or cmd == "mplus" then
        if AT.UI then AT.UI.Toggle(true, "season", "mplus") end
    elseif cmd == "allies" or cmd == "companions" then
        if AT.UI then AT.UI.Toggle(true, "season", "allies") end
    elseif cmd == "vault" or cmd == "gold" then
        if AT.UI then AT.UI.Toggle(true, "vault", "vault_main") end
    elseif cmd == "studio" or cmd == "transmog" then
        if AT.UI then AT.UI.Toggle(true, "wonders", "studio") end
    elseif cmd == "museum" or cmd == "mounts" then
        if AT.UI then AT.UI.Toggle(true, "wonders", "museum") end
    elseif cmd == "mirror" then
        if AT.UI then AT.UI.Toggle(true, "wonders", "mirror") end
    elseif cmd == "snap" then
        if AT.OutfitStudio and AT.OutfitStudio.CaptureSnapshot then
            local snap = AT.OutfitStudio.CaptureSnapshot(rest ~= "" and rest or "手动留影", true)
            if snap then
                AT.Print(string.format("已为赛季装等时光镜留影（装等 %d）。", snap.ilvl or 0))
            end
        end
        if AT.UI then AT.UI.Toggle(true, "wonders", "mirror") end
    elseif cmd == "grudge" or cmd == "wonders" or cmd == "rarity" then
        if rest and rest ~= "" then
            local sub, arg = rest:match("^(%S+)%s*(.-)$")
            if sub == "add" and arg == "" then
                AT.UI.Toggle(true, "wonders", "hub")
                AT.UI.ShowGrudgePopup()
                return
            elseif sub == "+1" then
                local target = AT.Grudge.GetPinnedTarget()
                if not target then AT.Print("请先在 /ft rarity 钉选一个追踪目标。"); return end
                AT.Grudge.RecordAttempt(target, 0, "manual")
                AT.Print(string.format("「%s」已补记 1 次，累计 %d 次。", target.name, AT.Grudge.GetDropProgress(target).total))
                return
            elseif sub == "add" and arg ~= "" and AT.Grudge then
                AT.Grudge.AddTarget({ name = arg })
                AT.Print("已添加怨念追踪：" .. arg)
                return
            end
        end
        if AT.UI then AT.UI.Toggle(true, "wonders", "hub") end
    elseif cmd == "stamps" or cmd == "seals" then
        if AT.UI then AT.UI.Toggle(true, "life", "stamps") end
    elseif cmd == "life" then
        if AT.UI then AT.UI.Toggle(true, "life", "renown_life") end
    elseif cmd == "atlas" or cmd == "map" then
        if AT.UI then AT.UI.Toggle(true, "explore", "atlas") end
    elseif cmd == "explore" then
        if AT.UI then AT.UI.Toggle(true, "explore", "achieve_hub") end
    elseif cmd == "warband" or cmd == "wb" then
        if AT.UI then AT.UI.Toggle(true, "warband") end
    elseif cmd == "card" or cmd == "poster" then
        if AT.Poster then AT.Poster.Toggle(rest == "career" and "career" or "season") end
    elseif cmd == "changelog" or cmd == "log" then
        if AT.Changelog and AT.Changelog.ShowHistory then AT.Changelog.ShowHistory() end
    elseif cmd == "audit" then
        if AT.Audit and AT.Audit.ShowModal then AT.Audit.ShowModal() end
    elseif cmd == "note" then
        if rest and rest ~= "" then
            if AT.AddNote(rest) then AT.Print("已记录旅途随笔：" .. rest) end
        elseif AT.UI then
            AT.UI.ShowNotePopup()
        end
    elseif cmd == "pin" and rest ~= "" then
        local id = tonumber(rest:match("(%d+)"))
        if id and AT.Life and AT.Life.PinAchievement(id) then
            AT.Print("已钉选追踪成就 #" .. tostring(id))
        else
            AT.Print("用法：/ft pin <成就ID>")
        end
    elseif cmd == "hud" then
        local mode = (AT.GetSetting("hudMode") == "off") and "card" or "off"
        AT.SetSetting("hudMode", mode)
        if AT.HUD then AT.HUD.Refresh() end
        AT.Print("旅伴小卡片已" .. (mode == "off" and "隐藏" or "显示"))
    elseif cmd == "perf" then
        local function ms(seconds)
            return seconds and string.format("%.2f ms", seconds * 1000) or "--"
        end
        AT.Print(string.format("正式服 v%s · 本次登录处理 %s（含存档初始化 %s）· 首次进世界处理 %s",
            AT.VERSION, ms(perf.login), ms(perf.init), ms(perf.world)))
        AT.Print(string.format("首次刷新 %s · 单批扫描峰值 %s · 手账详细扫描%s",
            ms(perf.firstRefresh), ms(clock and perf.scanPeak), journalRequested and "已请求" or "未请求"))
    elseif cmd == "refresh" then
        AT.RequestRefresh("full")
        AT.Print("正在刷新角色与赛季数据。")
    elseif cmd == "settings" or cmd == "config" then
        if AT.Settings then AT.Settings.Open() end
    else
        AT.Print("命令一览：/ft | /ft studio（3D试衣间）| /ft museum（3D坐骑馆）| /ft mirror（时光镜）| /ft snap | /ft stamps（火漆印章）| /ft atlas（实景地图）| /ft allies（故人重逢）| /ft rarity [add 或 +1]（稀有掉落）| /ft warband | /ft card | /ft changelog | /ft audit | /ft perf | /ft refresh | /ft settings")
    end
end
