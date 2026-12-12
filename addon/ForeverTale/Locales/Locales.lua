-- ForeverTale: Lightweight Internationalization Kernel (enUS / zhCN / zhTW)
-- Auto-detects client locale via GetLocale(); supports live override via /ft lang [auto|zh|en].
-- The 3,700+ key English table lives in the LoadOnDemand sub-addon `ForeverTale_LocaleEN`
-- so zhCN/zhTW clients spend 0 KB RAM on English strings unless `/ft lang en` is activated.
-- Zero taint, zero runtime allocation overhead, 100% WoW-legal APIs.

local _, AC = ...

local enTable = {}
local enLoaded = false
local enLoadAttempted = false
local cachedClientIsEnglish = nil

local function DetectClientIsEnglish()
    if cachedClientIsEnglish ~= nil then
        return cachedClientIsEnglish
    end
    local isEn = false
    if type(GetLocale) == "function" then
        local ok, loc = pcall(GetLocale)
        if ok and type(loc) == "string" then
            if loc ~= "zhCN" and loc ~= "zhTW" then
                isEn = true
            end
        end
    end
    cachedClientIsEnglish = isEn
    return isEn
end

AC.Locale = {
    EN = enTable,
}

function AC.RegisterEnglishTable(tbl)
    if type(tbl) ~= "table" then
        return false
    end
    enTable = tbl
    enLoaded = true
    enLoadAttempted = true
    AC.Locale.EN = tbl
    return true
end

function AC.IsEnglishLocaleLoaded()
    return enLoaded == true
end

function AC.EnsureEnglishLocaleLoaded(force)
    if enLoaded then
        return true
    end
    if enLoadAttempted and not force then
        return false
    end
    enLoadAttempted = true

    local isLoaded = false
    if C_AddOns and type(C_AddOns.IsAddOnLoaded) == "function" then
        local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, "ForeverTale_LocaleEN")
        isLoaded = ok and loaded == true
    elseif type(IsAddOnLoaded) == "function" then
        local ok, loaded = pcall(IsAddOnLoaded, "ForeverTale_LocaleEN")
        isLoaded = ok and loaded == true
    end

    if not isLoaded then
        if C_AddOns and type(C_AddOns.LoadAddOn) == "function" then
            pcall(C_AddOns.LoadAddOn, "ForeverTale_LocaleEN")
        elseif type(LoadAddOn) == "function" then
            pcall(LoadAddOn, "ForeverTale_LocaleEN")
        end
    end

    return enLoaded == true
end

function AC.GetLocaleMode()
    local s = type(ForeverTaleDB) == "table" and ForeverTaleDB.settings
    local mode = (type(s) == "table" and s.locale) or (AC.GetSetting and AC.GetSetting("locale")) or "auto"
    if mode ~= "zh" and mode ~= "en" then
        return "auto"
    end
    return mode
end

function AC.IsEnglish()
    local s = type(ForeverTaleDB) == "table" and ForeverTaleDB.settings
    local mode = type(s) == "table" and s.locale or nil
    if mode == "en" then
        return true
    elseif mode == "zh" then
        return false
    end
    if cachedClientIsEnglish == nil then
        return DetectClientIsEnglish()
    end
    return cachedClientIsEnglish
end

function AC.SetLocaleOverride(mode)
    mode = (mode or "auto"):lower()
    if mode == "cn" or mode == "zhcn" or mode == "zh_cn" or mode == "zhtw" or mode == "中文" then
        mode = "zh"
    elseif mode == "enus" or mode == "en_us" or mode == "eng" or mode == "english" then
        mode = "en"
    end
    if mode ~= "auto" and mode ~= "zh" and mode ~= "en" then
        return false
    end
    if AC.SetSetting then
        AC.SetSetting("locale", mode)
    end
    if AC.IsEnglish() then
        AC.EnsureEnglishLocaleLoaded(true)
    end
    if AC.Stamps and AC.Stamps.InvalidateCache then
        AC.Stamps.InvalidateCache()
    end
    if AC.InvalidateShellCache then
        AC.InvalidateShellCache()
    end
    if AC.QuickSearch and AC.QuickSearch.InvalidateIndex then
        AC.QuickSearch.InvalidateIndex()
    end
    if AC.RefreshHUD then
        AC.RefreshHUD()
    end
    if AC.RefreshUI and AC.uiFrame and AC.uiFrame.IsShown and AC.uiFrame:IsShown() then
        AC.RefreshUI()
    end
    return true
end

AC.L = setmetatable({}, {
    __index = function(_, key)
        if type(key) ~= "string" then
            return tostring(key or "")
        end
        local s = type(ForeverTaleDB) == "table" and ForeverTaleDB.settings
        local mode = type(s) == "table" and s.locale or nil
        local isEn = (mode == "en")
            or (mode ~= "zh" and (cachedClientIsEnglish ~= nil and cachedClientIsEnglish or DetectClientIsEnglish()))
        if isEn then
            if not enLoaded and not enLoadAttempted then
                AC.EnsureEnglishLocaleLoaded()
            end
            return enTable[key] or key
        end
        return key
    end,
})

-- On English clients, load ForeverTale_LocaleEN eagerly so UI/system strings are ready immediately.
-- On zhCN/zhTW clients, skip completely (0 KB RAM until/unless user runs /ft lang en).
if DetectClientIsEnglish() then
    AC.EnsureEnglishLocaleLoaded()
end
