-- ForeverTale: Slash Commands (/ft, /forevertale) & Retail 12.0 Safe Event Hub
-- Zero COMBAT_LOG_EVENT_UNFILTERED. Deferred safe Housing probe on ADDON_LOADED("Blizzard_HousingDashboard").

local _, AT = ...
local L = AT.L

local eventFrame = CreateFrame("Frame", "ForeverTaleEventFrame")
local heartbeatTicker = nil

local function RefreshAllL1()
    AT.RefreshBasicMeta()
    if AT.Season and AT.Season.RefreshL1 then pcall(AT.Season.RefreshL1) end
    if AT.Vault and AT.Vault.RefreshL1 then pcall(AT.Vault.RefreshL1) end
    if AT.Grudge and AT.Grudge.RefreshCollectionsL1 then pcall(AT.Grudge.RefreshCollectionsL1) end
    if AT.Life and AT.Life.RefreshL1 then pcall(AT.Life.RefreshL1) end
    if AT.Warband and AT.Warband.SyncCurrentCharacterDetails then pcall(AT.Warband.SyncCurrentCharacterDetails) end
    if AT.Stamps and AT.Stamps.CheckTierUps then pcall(AT.Stamps.CheckTierUps) end
    AT.ScheduleRefresh()
end

local function OnPlayerLogin()
    AT.InitDB()
    if AT.Vault and AT.Vault.InstallHooks then AT.Vault.InstallHooks() end
    if AT.Grudge and AT.Grudge.EnsureDefaults then AT.Grudge.EnsureDefaults() end

    RefreshAllL1()

    if AT.OutfitStudio and AT.OutfitStudio.MaybeAutoSnapshot then
        pcall(AT.OutfitStudio.MaybeAutoSnapshot, "登录建档")
    end
    if AT.Companions and AT.Companions.OnRosterChanged then
        pcall(AT.Companions.OnRosterChanged)
    end

    if AT.HUD then
        pcall(AT.HUD.Build)
        pcall(AT.HUD.BuildMinimapButton)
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

    AT.Print(string.format("v%s 已就绪 · 输入 |cFF6DE2D8/at|r 打开艾泽拉斯永恒手账（/ft studio 直达 3D 试衣间）。", AT.VERSION))
end

local EVENTS = {
    "PLAYER_LOGIN",
    "PLAYER_ENTERING_WORLD",
    "ADDON_LOADED",
    "GROUP_ROSTER_UPDATE",
    "CHALLENGE_MODE_COMPLETED",
    "MYTHIC_PLUS_CURRENT_AFFIX_UPDATE",
    "ENCOUNTER_START",
    "ENCOUNTER_END",
    "UPDATE_INSTANCE_INFO",
    "WEEKLY_REWARDS_UPDATE",
    "WEEKLY_REWARDS_SHOW",
    "WEEKLY_REWARDS_HIDE",
    "PERKS_ACTIVITIES_UPDATED",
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
    "ACHIEVEMENT_EARNED",
    "TIME_PLAYED_MSG",
    "SCENARIO_COMPLETED",
    "PLAYER_DEAD",
    "PLAYER_LEVEL_UP",
    "PLAYER_EQUIPMENT_CHANGED",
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
        RefreshAllL1()
        if AT.Season and AT.Season.CheckDelveState then AT.Season.CheckDelveState() end
        if AT.Companions and AT.Companions.OnRosterChanged then AT.Companions.OnRosterChanged() end
    elseif event == "GROUP_ROSTER_UPDATE" then
        if AT.Companions and AT.Companions.OnRosterChanged then AT.Companions.OnRosterChanged() end
    elseif event == "CHALLENGE_MODE_COMPLETED" then
        if AT.Season then AT.Season.OnChallengeModeCompleted() end
        if AT.Stamps and AT.Stamps.CheckTierUps then pcall(AT.Stamps.CheckTierUps) end
    elseif event == "MYTHIC_PLUS_CURRENT_AFFIX_UPDATE" or event == "UPDATE_INSTANCE_INFO" then
        if AT.Season then AT.Season.RefreshL1(); AT.ScheduleRefresh() end
    elseif event == "ENCOUNTER_START" then
        if AT.Season then AT.Season.OnEncounterStart(...) end
    elseif event == "ENCOUNTER_END" then
        if AT.Season then AT.Season.OnEncounterEnd(...) end
    elseif event == "WEEKLY_REWARDS_UPDATE" or event == "PERKS_ACTIVITIES_UPDATED" or event == "CURRENCY_DISPLAY_UPDATE" then
        if AT.Vault then AT.Vault.RefreshL1(); AT.ScheduleRefresh() end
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
        if AT.Grudge then
            AT.Grudge.InvalidateCaches()
            AT.Grudge.OnMountAdded(...)
        end
        if AT.Stamps and AT.Stamps.CheckTierUps then pcall(AT.Stamps.CheckTierUps) end
    elseif event == "PET_JOURNAL_LIST_UPDATE" or event == "TOYS_UPDATED" or event == "TRANSMOG_COLLECTION_UPDATED" then
        if AT.Grudge then
            AT.Grudge.InvalidateCaches()
            AT.Grudge.RefreshCollectionsL1()
        end
        if AT.OutfitStudio and AT.OutfitStudio.InvalidateCache then
            AT.OutfitStudio.InvalidateCache()
        end
        AT.ScheduleRefresh()
    elseif event == "CHAT_MSG_LOOT" then
        local msg = select(1, ...)
        if AT.Vault then AT.Vault.OnLootMessage(msg) end
        if AT.Grudge then AT.Grudge.OnLootMessage(msg) end
    elseif event == "ACHIEVEMENT_EARNED" then
        if AT.Life then
            AT.Life.InvalidateAchievementCache()
            AT.Life.OnAchievementEarned(...)
        end
        if AT.Stamps and AT.Stamps.CheckTierUps then pcall(AT.Stamps.CheckTierUps) end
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
    elseif event == "PLAYER_LEVEL_UP" or event == "PLAYER_EQUIPMENT_CHANGED" or event == "SKILL_LINES_CHANGED" then
        AT.RefreshBasicMeta()
        if AT.Warband and AT.Warband.SyncCurrentCharacterDetails then AT.Warband.SyncCurrentCharacterDetails() end
        if AT.Season then AT.Season.RecordWeeklySnapshot() end
        if AT.OutfitStudio and AT.OutfitStudio.MaybeAutoSnapshot then
            pcall(AT.OutfitStudio.MaybeAutoSnapshot, event == "PLAYER_LEVEL_UP" and "升级留影" or "装等变化")
        end
        AT.ScheduleRefresh()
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
    elseif cmd == "grudge" or cmd == "wonders" then
        if rest and rest ~= "" then
            local sub, arg = rest:match("^(%S+)%s*(.-)$")
            if sub == "add" and arg ~= "" and AT.Grudge then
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
    elseif cmd == "refresh" then
        RefreshAllL1()
        AT.Print("已刷新角色与赛季数据。")
    elseif cmd == "settings" or cmd == "config" then
        if AT.Settings then AT.Settings.Open() end
    else
        AT.Print("命令一览：/ft | /ft studio（3D试衣间）| /ft museum（3D坐骑馆）| /ft mirror（时光镜）| /ft snap | /ft stamps（火漆印章）| /ft atlas（实景地图）| /ft allies（故人重逢）| /ft grudge [add 名称] | /ft warband | /ft card | /ft changelog | /ft audit | /ft settings")
    end
end
