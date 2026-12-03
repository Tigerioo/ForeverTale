-- ForeverTale: Cross-Warband Companions & "Old Friend Reunion" (故人重逢)
-- 100% Zero-CLEU: uses GROUP_ROSTER_UPDATE + GetInstanceInfo (excludes BG/Arena).
-- Reminds warmly when re-meeting a teammate after >= 6 hours (even across different Warband alts!),
-- automatically batched into one crisp message if >= 5 old friends join together in a raid.

local _, AT = ...
local L = AT.L

local Companions = {}
AT.Companions = Companions

local REUNION_GAP_SEC = 6 * 3600   -- 6 hours between separate adventures
local REUNION_COOLDOWN = 1800      -- 30 min anti-spam per teammate
local sessionSeen = {}
local lastNotified = {}

local function GetStore()
    if not AT.root then return {} end
    if type(AT.root.companions) ~= "table" then AT.root.companions = {} end
    return AT.root.companions
end

function Companions.FormatTimeAgo(ts)
    if not ts or ts <= 0 then return "不久前" end
    local diff = math.max(0, AT.Now() - ts)
    if diff < 3600 then
        return string.format("%d 分钟前", math.max(1, math.floor(diff / 60)))
    elseif diff < 86400 then
        return string.format("%d 小时前", math.floor(diff / 3600))
    else
        return string.format("%d 天前", math.floor(diff / 86400))
    end
end

function Companions.OnRosterChanged()
    if not AT.state.initialized or not AT.char then return end
    if type(IsInGroup) ~= "function" or not IsInGroup() then
        sessionSeen = {}
        return
    end
    local instName, instType = "", "none"
    if type(GetInstanceInfo) == "function" then
        local nm, it = AT.SafeCall(GetInstanceInfo)
        instName = AT.SafeString(nm, "")
        instType = AT.SafeString(it, "none")
    end
    -- Strictly exclude Battlegrounds and Arenas so random PvP lobbies don't pollute allies
    if instType == "pvp" or instType == "arena" then return end
    if instName == "" then
        instName = AT.SafeString(AT.SafeCall(GetRealZoneText), "艾泽拉斯")
    end

    local isRaid = type(IsInRaid) == "function" and IsInRaid()
    local prefix = isRaid and "raid" or "party"
    local count = type(GetNumGroupMembers) == "function" and AT.SafeNumber(AT.SafeCall(GetNumGroupMembers), 0) or 0
    if count <= 0 then return end

    local store = GetStore()
    local myFull = AT.SafeUnitFullName("player")
    local myShort = AT.char.meta.name or ""
    local now = AT.Now()
    local reunions = {}

    for i = 1, count do
        local unit = prefix .. tostring(i)
        if type(UnitExists) == "function" and UnitExists(unit) and (type(UnitIsUnit) ~= "function" or not UnitIsUnit(unit, "player")) then
            if type(UnitIsPlayer) ~= "function" or UnitIsPlayer(unit) then
                local full = AT.SafeUnitFullName(unit)
                if full ~= "" and full ~= myFull then
                    local shortName = full:match("^([^%-]+)") or full
                    local realm = full:match("%-(.+)$") or ""
                    local clsName, clsFile = AT.SafeCall(UnitClass, unit)
                    clsName = AT.SafeString(clsName, "")
                    clsFile = AT.SafeString(clsFile, "WARRIOR")

                    local rec = store[full]
                    if not rec then
                        rec = {
                            fullName = full,
                            name = shortName,
                            realm = realm,
                            className = clsName,
                            classFile = clsFile,
                            firstSeenTs = now,
                            lastTogetherTs = now,
                            lastInstance = instName,
                            lastMyChar = myShort,
                            runs = 1,
                            reunionCount = 0,
                            instances = { [instName] = 1 },
                            note = "",
                        }
                        store[full] = rec
                        sessionSeen[full] = true
                    else
                        if clsName ~= "" then rec.className = clsName end
                        if clsFile ~= "" then rec.classFile = clsFile end
                        if not sessionSeen[full] then
                            sessionSeen[full] = true
                            local gap = now - (rec.lastTogetherTs or 0)
                            if gap >= REUNION_GAP_SEC then
                                local prevInst = rec.lastInstance or "艾泽拉斯"
                                local prevTs = rec.lastTogetherTs or now
                                local prevChar = rec.lastMyChar or ""
                                rec.runs = (rec.runs or 1) + 1
                                rec.reunionCount = (rec.reunionCount or 0) + 1
                                rec.instances = rec.instances or {}
                                rec.instances[instName] = (rec.instances[instName] or 0) + 1
                                if (now - (lastNotified[full] or 0)) >= REUNION_COOLDOWN then
                                    lastNotified[full] = now
                                    table.insert(reunions, {
                                        rec = rec,
                                        prevInst = prevInst,
                                        prevTs = prevTs,
                                        prevChar = prevChar,
                                        crossAlt = (prevChar ~= "" and prevChar ~= myShort),
                                    })
                                end
                            end
                            rec.lastTogetherTs = now
                            rec.lastInstance = instName
                            rec.lastMyChar = myShort
                        end
                    end
                end
            end
        end
    end

    if #reunions > 0 and AT.GetSetting("alertCompanionReunion") then
        if #reunions >= 5 then
            local names = {}
            for k = 1, math.min(3, #reunions) do
                table.insert(names, reunions[k].rec.name)
            end
            local msg = string.format("故人重逢：本队有 %d 位昔日并肩战友（%s 等）再次同游 %s！",
                #reunions, table.concat(names, "、"), instName)
            AT.Print(msg)
            if AT.HUD and AT.HUD.ShowBanner then
                AT.HUD.ShowBanner("故人重逢 · 熟人集结", msg, "teal")
            end
        else
            for _, r in ipairs(reunions) do
                local altTag = r.crossAlt and string.format("（曾与你的小号 %s 同行）", r.prevChar) or ""
                local msg = string.format("故人重逢：与 %s%s 再度相逢！上次 %s 曾并肩征战「%s」（累计同行 %d 次）",
                    r.rec.name, altTag, Companions.FormatTimeAgo(r.prevTs), r.prevInst, r.rec.runs or 2)
                AT.Print(msg)
                if AT.HUD and AT.HUD.ShowBanner and #reunions <= 2 then
                    AT.HUD.ShowBanner("故人重逢 · " .. r.rec.name,
                        string.format("上次 %s 同游「%s」· 第 %d 次并肩", Companions.FormatTimeAgo(r.prevTs), r.prevInst, r.rec.runs or 2),
                        "teal")
                end
            end
        end
        AT.ScheduleRefresh()
    end
end

function Companions.GetCount()
    local n = 0
    for _ in pairs(GetStore()) do n = n + 1 end
    return n
end

function Companions.GetAll(query)
    local store = GetStore()
    local q = (query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local list = {}
    for _, rec in pairs(store) do
        if type(rec) == "table" and rec.name then
            if q == "" then
                table.insert(list, rec)
            else
                local hay = ((rec.name or "") .. " " .. (rec.realm or "") .. " " .. (rec.lastInstance or "") .. " " .. (rec.note or "")):lower()
                if hay:find(q, 1, true) then
                    table.insert(list, rec)
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if (a.runs or 0) ~= (b.runs or 0) then return (a.runs or 0) > (b.runs or 0) end
        return (a.lastTogetherTs or 0) > (b.lastTogetherTs or 0)
    end)
    return list
end

function Companions.SetNote(fullName, note)
    local store = GetStore()
    if store[fullName] then
        store[fullName].note = AT.SafeString(note, ""):gsub("^%s+", ""):gsub("%s+$", "")
        return true
    end
    return false
end

function Companions.GetStats()
    local all = Companions.GetAll()
    local totalReunions, topAlly = 0, nil
    for _, r in ipairs(all) do
        totalReunions = totalReunions + (r.reunionCount or 0)
        if not topAlly or (r.runs or 0) > (topAlly.runs or 0) then
            topAlly = r
        end
    end
    return {
        totalAllies = #all,
        totalReunions = totalReunions,
        topAlly = topAlly,
    }
end
