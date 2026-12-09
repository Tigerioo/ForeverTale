-- ForeverTale: Unified Global Audio & Tactile Sound Engine (Zero external media bloat!)
-- Features:
--   * 4 clean player-facing groups: Glory / Radar & Safety / Subtle Feedback / Journal UI Tactile
--   * 100% Blizzard WoW Forever 1.60.1 native SOUNDKIT cues with exact numeric fallback IDs
--   * 3-layer anti-spam cooldowns (per-cue + per-group + global 80ms floor)
--   * 6-second login grace window so passive login scans stay calm and silent
--   * Combat-aware muting for non-urgent cues (always lets Rival Alert, Lockout Warning & Glory through)
--   * Configurable audio channel ("SFX" | "Master" | "Dialog") with smart Master escalation for urgent alt-tab cues

local _, AC = ...
local L = AC.L

local Audio = {}
AC.Audio = Audio

local LOGIN_GRACE_SEC = 6.0
local GLOBAL_MIN_GAP = 0.08

local loginMono = -999
local lastGlobalPlay = -999
local lastGroupPlay = {}
local lastCuePlay = {}
local previewIdx = 0

local GROUP_SETTING = {
    glory  = "soundGlory",
    radar  = "soundRadar",
    subtle = "soundSubtle",
    ui     = "soundUI",
}

local GROUP_COOLDOWN = {
    glory  = 1.6,
    radar  = 1.8,
    subtle = 1.6,
    ui     = 0.09,
}

-- Complete Global Cue Catalog (all SoundKit names verified against WoW Forever 1.60.1 + Classic fallbacks)
local CUES = {
    -- Group 1: Glory & Achievements
    glory_epic = {
        group = "glory",
        kits = { "UI_LEGENDARY_LOOT_TOAST", "UI_EPICLOOT_TOAST", "LEVELUP", "IG_QUEST_LIST_COMPLETE" },
        fallbackId = 888,
        cooldown = 2.0,
        combatPass = true,
        labelKey = "史诗荣耀（隐藏光辉 / V阶传世 / 尾王首杀）",
    },
    glory_achieve = {
        group = "glory",
        kits = { "UI_EPICLOOT_TOAST", "ACHIEVEMENT_MENU_OPEN", "IG_QUEST_LIST_COMPLETE" },
        fallbackId = 878,
        cooldown = 2.0,
        combatPass = true,
        labelKey = "成就解锁（火漆印章 / 薪火传承 / 目标达成）",
    },
    glory_revenge = {
        group = "glory",
        kits = { "PVP_THROUGH_QUEUE", "READY_CHECK", "IG_QUEST_LIST_COMPLETE" },
        fallbackId = 8960,
        cooldown = 3.0,
        combatPass = true,
        labelKey = "野外复仇雪耻",
    },
    onelife_oath = {
        group = "glory",
        kits = { "ACHIEVEMENT_MENU_OPEN", "UI_EPICLOOT_TOAST", "IG_QUEST_LIST_COMPLETE" },
        fallbackId = 878,
        cooldown = 2.0,
        combatPass = true,
        labelKey = "一命誓约落印",
    },
    onelife_fallen = {
        group = "glory",
        kits = { "RAID_BOSS_EMOTE_WARNING", "ALARM_CLOCK_WARNING_3", "RAID_WARNING" },
        fallbackId = 12197,
        cooldown = 3.0,
        combatPass = true,
        urgentMaster = true,
        labelKey = "一命英灵陨落钟声",
    },

    -- Group 2: Radar & Safety (Urgent alt-tab & danger awareness)
    onelife_heartbeat = {
        group = "radar",
        kits = { "ALARM_CLOCK_WARNING_3", "RAID_WARNING" },
        fallbackId = 8959,
        cooldown = 8.0,
        combatPass = true,
        urgentMaster = true,
        labelKey = "一命低血量濒危心跳",
    },
    onelife_closecall = {
        group = "glory",
        kits = { "READY_CHECK", "IG_QUEST_LIST_COMPLETE" },
        fallbackId = 8960,
        cooldown = 3.0,
        combatPass = true,
        labelKey = "一命鬼门关丝血生还",
    },
    rival_alert = {
        group = "radar",
        kits = { "RAID_WARNING", "ALARM_CLOCK_WARNING_3" },
        fallbackId = 8959,
        cooldown = 10.0,
        combatPass = true,
        urgentMaster = true,
        labelKey = "宿敌狭路相逢警报",
    },
    lockout_warn = {
        group = "radar",
        kits = { "RAID_BOSS_EMOTE_WARNING", "READY_CHECK" },
        fallbackId = 12197,
        cooldown = 15.0,
        combatPass = true,
        labelKey = "5本/小时爆本预警",
    },
    companion_reunion = {
        group = "radar",
        kits = { "TELL_MESSAGE", "READY_CHECK" },
        fallbackId = 3081,
        cooldown = 6.0,
        combatPass = false,
        skipDuringLogin = true,
        labelKey = "故人重逢提醒",
    },
    flight_landing = {
        group = "radar",
        kits = { "READY_CHECK", "MAP_PING" },
        fallbackId = 8960,
        cooldown = 20.0,
        combatPass = false,
        urgentMaster = true,
        labelKey = "长途航旅即将落地提醒",
    },

    -- Group 3: Subtle Adventure Feedback
    wardrobe_unlock = {
        group = "subtle",
        kits = { "TELL_MESSAGE", "IG_MAINMENU_OPTION_CHECKBOX_ON" },
        fallbackId = 3081,
        cooldown = 1.8,
        combatPass = false,
        skipDuringLogin = true,
        labelKey = "兵器/外观 +1 收录",
    },
    explore_radar = {
        group = "subtle",
        kits = { "MAP_PING", "IG_QUEST_LOG_OPEN" },
        fallbackId = 3175,
        cooldown = 8.0,
        combatPass = false,
        skipDuringLogin = true,
        labelKey = "顺路探索雷达提醒",
    },
    sprint_90 = {
        group = "subtle",
        kits = { "IG_QUEST_LIST_COMPLETE", "MAP_PING" },
        fallbackId = 878,
        cooldown = 10.0,
        combatPass = false,
        skipDuringLogin = true,
        labelKey = "90% 升级冲刺提醒",
    },
    run_summary = {
        group = "subtle",
        kits = { "IG_ABILITY_PAGE_TURN", "IG_QUEST_LOG_OPEN" },
        fallbackId = 836,
        cooldown = 3.0,
        combatPass = false,
        skipDuringLogin = true,
        labelKey = "离本战报小结",
    },

    -- Group 4: Journal UI Tactile Feedback
    ui_open = {
        group = "ui",
        kits = { "IG_QUEST_LOG_OPEN" },
        fallbackId = 844,
        cooldown = 0.25,
        combatPass = false,
        labelKey = "翻开旅行手账",
    },
    ui_close = {
        group = "ui",
        kits = { "IG_QUEST_LOG_CLOSE" },
        fallbackId = 845,
        cooldown = 0.25,
        combatPass = false,
        labelKey = "合上旅行手账",
    },
    ui_tab = {
        group = "ui",
        kits = { "IG_ABILITY_PAGE_TURN", "IG_MAINMENU_OPTION_CHECKBOX_ON" },
        fallbackId = 836,
        cooldown = 0.10,
        combatPass = false,
        labelKey = "手账翻页切换",
    },
    ui_stamp = {
        group = "ui",
        kits = { "IG_QUEST_LIST_OPEN", "IG_MAINMENU_OPTION_CHECKBOX_ON" },
        fallbackId = 875,
        cooldown = 0.20,
        combatPass = false,
        labelKey = "盖印佩戴火漆印章",
    },
    ui_equip = {
        group = "ui",
        kits = { "IG_CHARACTER_INFO_TAB", "IG_MAINMENU_OPTION_CHECKBOX_ON" },
        fallbackId = 841,
        cooldown = 0.12,
        combatPass = false,
        labelKey = "试衣间换装试穿",
    },
    ui_save = {
        group = "ui",
        kits = { "IG_MAINMENU_OPTION_CHECKBOX_ON" },
        fallbackId = 856,
        cooldown = 0.20,
        combatPass = false,
        labelKey = "保存随笔 / 方案 / 快照",
    },
}
Audio.CUES = CUES

local PREVIEW_ORDER = { "glory_achieve", "glory_epic", "rival_alert", "flight_landing", "wardrobe_unlock", "ui_open" }

local function GetMono()
    if type(GetTime) == "function" then
        return AC.SafeNumber(AC.SafeCall(GetTime), AC.Now())
    end
    return AC.Now()
end

local function IsInCombatNow()
    return type(InCombatLockdown) == "function" and AC.SafeBool(AC.SafeCall(InCombatLockdown)) == true
end

local function ResolveSoundKitId(cue)
    if SOUNDKIT and type(cue.kits) == "table" then
        for i = 1, #cue.kits do
            local id = SOUNDKIT[cue.kits[i]]
            if type(id) == "number" and id > 0 then
                return id
            end
        end
    end
    return cue.fallbackId
end

function Audio.GetChannel(cue)
    local ch = AC.GetSetting and AC.GetSetting("soundChannel") or "SFX"
    if ch ~= "SFX" and ch ~= "Master" and ch ~= "Dialog" then
        ch = "SFX"
    end
    -- Urgent safety & long-flight alt-tab cues escalate from SFX -> Master so they are never missed
    if cue and cue.urgentMaster and ch == "SFX" then
        return "Master"
    end
    return ch
end

function Audio.SetChannel(channel)
    local norm = type(channel) == "string" and channel:lower() or ""
    local resolved = nil
    if norm == "sfx" then
        resolved = "SFX"
    elseif norm == "master" then
        resolved = "Master"
    elseif norm == "dialog" then
        resolved = "Dialog"
    end
    if not resolved then
        return false
    end
    if AC.SetSetting then
        AC.SetSetting("soundChannel", resolved)
    end
    return true, resolved
end

-- Central single exit point for every sound across ForeverTale.
-- opts: { force = bool, channel = string }
function Audio.Play(cueKey, opts)
    local cue = CUES[cueKey]
    if not cue then
        return false, "unknown_cue"
    end
    local force = (opts and opts.force == true)
    if not force then
        if AC.GetSetting and AC.GetSetting("alertSound") == false then
            return false, "master_muted"
        end
        local grpKey = GROUP_SETTING[cue.group]
        if grpKey and AC.GetSetting and AC.GetSetting(grpKey) == false then
            return false, "group_muted"
        end
        if cue.combatPass ~= true and (AC.GetSetting and AC.GetSetting("soundCombatMute") ~= false) and IsInCombatNow() then
            return false, "combat_muted"
        end
    end

    local now = GetMono()
    if not force then
        if cue.skipDuringLogin and loginMono > 0 and (now - loginMono) < LOGIN_GRACE_SEC then
            return false, "login_grace"
        end
        if (now - lastGlobalPlay) < GLOBAL_MIN_GAP then
            return false, "global_throttle"
        end
        local grpCd = GROUP_COOLDOWN[cue.group] or 0
        if grpCd > 0 and (now - (lastGroupPlay[cue.group] or -999)) < grpCd then
            return false, "group_cooldown"
        end
        local cueCd = cue.cooldown or 0
        if cueCd > 0 and (now - (lastCuePlay[cueKey] or -999)) < cueCd then
            return false, "cue_cooldown"
        end
    end

    local soundId = ResolveSoundKitId(cue)
    if not soundId or type(PlaySound) ~= "function" then
        return false, "api_unavailable"
    end

    local channel = (opts and opts.channel) or Audio.GetChannel(cue)
    local ok = pcall(PlaySound, soundId, channel)
    if ok then
        lastGlobalPlay = now
        lastGroupPlay[cue.group] = now
        lastCuePlay[cueKey] = now
        return true, soundId, channel
    end
    return false, "play_error"
end

function Audio.PreviewCycle()
    previewIdx = (previewIdx % #PREVIEW_ORDER) + 1
    local cueKey = PREVIEW_ORDER[previewIdx]
    local cue = CUES[cueKey]
    local ok, _, ch = Audio.Play(cueKey, { force = true })
    if ok and cue then
        AC.Print(string.format(L["试听音效：%s（通道：%s）"], L[cue.labelKey] or cueKey, ch or "SFX"))
    end
    return cueKey
end

function Audio.ResetCooldownsForTest()
    loginMono = -999
    lastGlobalPlay = -999
    lastGroupPlay = {}
    lastCuePlay = {}
end

AC.RegisterEvent("PLAYER_LOGIN", function()
    loginMono = GetMono()
end)
