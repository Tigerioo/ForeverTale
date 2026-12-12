-- ForeverTale: On-Demand UI Sub-Addon Loader & Transparent Auto-Load Proxies
-- Keeps the always-resident kernel ultra-lean while playing with /ft closed (0 KB main-window UI RAM).
-- On first invocation of any UI entry point (e.g., /ft, HUD click, QuickSearch, Changelog, Postcard),
-- automatically loads `ForeverTale_UI` via C_AddOns.LoadAddOn / LoadAddOn and dispatches seamlessly.

local _, AC = ...

local UI_ADDON_NAME = "ForeverTale_UI"

function AC.IsUILoaded()
    return AC._uiLoaded == true
end

function AC.EnsureUILoaded()
    if AC._uiLoaded == true then
        return true
    end

    local isLoaded = false
    if C_AddOns and type(C_AddOns.IsAddOnLoaded) == "function" then
        local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, UI_ADDON_NAME)
        isLoaded = ok and loaded == true
    elseif type(IsAddOnLoaded) == "function" then
        local ok, loaded = pcall(IsAddOnLoaded, UI_ADDON_NAME)
        isLoaded = ok and loaded == true
    end

    if not isLoaded then
        if C_AddOns and type(C_AddOns.LoadAddOn) == "function" then
            pcall(C_AddOns.LoadAddOn, UI_ADDON_NAME)
        elseif type(LoadAddOn) == "function" then
            pcall(LoadAddOn, UI_ADDON_NAME)
        end
    end

    if AC._uiLoaded == true or (AC.Charts ~= nil and AC.VisualViews ~= nil and AC.VisualViews.CreateRotatableModel ~= nil) then
        AC._uiLoaded = true
        return true
    end
    return false
end

-- Helper to install a recursion-safe auto-loading proxy on AC[fnName]
local function InstallUIProxy(fnName)
    local stub
    stub = function(...)
        local interactive = fnName == "ToggleUI" or fnName == "OpenTab" or fnName == "ShowSources"
        if not AC.EnsureUILoaded() then
            if interactive then AC.Print(AC.L["无法加载 ForeverTale_UI，请检查插件是否启用并重启游戏客户端。"]) end
            return nil
        end
        local realFn = AC[fnName]
        if type(realFn) == "function" and realFn ~= stub then
            return realFn(...)
        end
        if interactive then AC.Print(AC.L["界面加载不完整，请重启游戏客户端。"]) end
        return nil
    end
    AC[fnName] = stub
end

local UI_ENTRY_POINTS = {
    "ToggleUI",
    "OpenTab",
    "ShowPoster",
    "OpenQuickNoteDialog",
    "OpenGoalDialog",
    "OpenExportDialog",
    "ShowChangelog",
    "ToggleChangelog",
    "ShowFeedbackDialog",
    "ShowQuickSearch",
    "ToggleQuickSearch",
    "ShowAuditDialog",
    "ShowSources",
    "RunClientAudit",
    "OpenDeathHeatmap",
    "OpenLevelSnapshotView",
    "OpenAddRivalDialog",
    "ShowStampDetail",
}

for i = 1, #UI_ENTRY_POINTS do
    InstallUIProxy(UI_ENTRY_POINTS[i])
end

-- Lightweight QuickSearch proxy table (overwritten by real AC.QuickSearch when ForeverTale_UI loads)
local qsProxy = {}
local function ForwardQS(methodName, ...)
    if not AC.EnsureUILoaded() then
        return nil
    end
    local realQS = AC.QuickSearch
    if type(realQS) == "table" and realQS ~= qsProxy and type(realQS[methodName]) == "function" then
        return realQS[methodName](...)
    end
    return nil
end

function qsProxy.Open(initialQuery) return ForwardQS("Open", initialQuery) end
function qsProxy.Show(initialQuery) return ForwardQS("Show", initialQuery) end
function qsProxy.Toggle(initialQuery) return ForwardQS("Toggle", initialQuery) end
function qsProxy.Search(query, opts) return ForwardQS("Search", query, opts) or {} end
function qsProxy.Query(query, opts) return ForwardQS("Query", query, opts) or {} end
function qsProxy.ExecuteOpen(item) return ForwardQS("ExecuteOpen", item) end
function qsProxy.ExecuteNav(item) return ForwardQS("ExecuteNav", item) end
function qsProxy.Hide() end
function qsProxy.Close() end
function qsProxy.InvalidateIndex() end
function qsProxy.IsShown() return false end

AC.QuickSearch = qsProxy

-- Lightweight once-per-version Update Popup guard in kernel:
-- Only triggers AC.EnsureUILoaded() when showUpdatePopup == true AND lastSeenChangelogVersion ~= AC.VERSION
-- AND player is out of combat! On normal logins (already seen), ForeverTale_UI is NEVER loaded.
local pendingUpdatePopupAfterCombat = false

local function CheckAndShowUpdatePopupProxy()
    if not AC.GetSetting or AC.GetSetting("quietMode") or not AC.GetSetting("showUpdatePopup") then
        return false, "disabled"
    end
    local seen = AC.GetSetting("lastSeenChangelogVersion")
    if seen == AC.VERSION then
        return false, "already_seen"
    end
    if type(InCombatLockdown) == "function" and AC.SafeBool(AC.SafeCall(InCombatLockdown)) == true then
        pendingUpdatePopupAfterCombat = true
        return false, "deferred_combat"
    end
    if not AC.EnsureUILoaded() then
        return false, "ui_unavailable"
    end
    if type(AC.CheckAndShowUpdatePopup) == "function" and AC.CheckAndShowUpdatePopup ~= CheckAndShowUpdatePopupProxy then
        return AC.CheckAndShowUpdatePopup()
    end
    return false, "ui_unavailable"
end

AC.CheckAndShowUpdatePopup = CheckAndShowUpdatePopupProxy

if AC.RegisterEvent then
    AC.RegisterEvent("PLAYER_LOGIN", function()
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(4.0, function()
                if AC.CheckAndShowUpdatePopup then
                    AC.CheckAndShowUpdatePopup()
                end
            end)
        end
    end)

    AC.RegisterEvent("PLAYER_REGEN_ENABLED", function()
        if pendingUpdatePopupAfterCombat then
            pendingUpdatePopupAfterCombat = false
            if C_Timer and type(C_Timer.After) == "function" then
                C_Timer.After(1.2, function()
                    if AC.CheckAndShowUpdatePopup then
                        AC.CheckAndShowUpdatePopup()
                    end
                end)
            elseif AC.CheckAndShowUpdatePopup then
                AC.CheckAndShowUpdatePopup()
            end
        end
    end)
end
