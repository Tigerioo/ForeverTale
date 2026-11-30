-- Azeroth Chronicle: Real-Data Growth Insights & Adventurer Archetype Engine
-- 100% deterministic local computation from observed character data (zero guesses, zero external calls).

local _, AC = ...
local L = AC.L

--- Returns (topZoneName, sharePct, totalLevelZoneSec) for the current level's zone map.
function AC.GetTopZoneForMap(zoneMap)
    local bestName, bestSec, total = L["未知区域"], 0, 0
    if type(zoneMap) ~= "table" then
        return bestName, 0, 0
    end
    for zName, sec in pairs(zoneMap) do
        if type(sec) == "number" and sec > 0 then
            total = total + sec
            if sec > bestSec then
                bestSec = sec
                bestName = zName
            end
        end
    end
    local pct = total > 0 and math.floor((bestSec / total) * 100 + 0.5) or 0
    return bestName, pct, total
end

--- Compares a newly completed level's duration against recent history (up to last 5 levels).
--- Returns a concise factual Chinese insight string, or nil if insufficient history.
function AC.BuildLevelComparisonInsight(prevDurationSec, zoneName)
    if not AC.db then
        return nil
    end
    local hist = AC.db.levelHistory or {}
    local n = #hist

    -- Check speed vs recent up to 5 recorded levels (excluding the just-pushed newest level if called after push)
    local sum, cnt = 0, 0
    for i = math.max(1, n - 5), n - 1 do
        local rec = hist[i]
        if rec and (rec.levelPlayedSec or 0) > 60 then
            sum = sum + rec.levelPlayedSec
            cnt = cnt + 1
        end
    end

    if cnt >= 2 and prevDurationSec and prevDurationSec > 60 then
        local avg = sum / cnt
        local diffPct = math.floor(((avg - prevDurationSec) / avg) * 100 + 0.5)
        if diffPct >= 8 then
            return string.format(L["节奏洞察：本级比近 %d 级平均耗时快了 %d%%，升级手感火热！"], cnt, diffPct)
        elseif diffPct <= -15 then
            return string.format(L["节奏洞察：本级比近 %d 级均值慢了 %d%%，这段旅程走得格外从容。"], cnt, math.abs(diffPct))
        end
    end

    -- Fallback factual insight: how many levels were achieved in this zone
    if zoneName and zoneName ~= "" then
        local sameZoneCount = 0
        for _, rec in ipairs(hist) do
            if rec.zone == zoneName then
                sameZoneCount = sameZoneCount + 1
            end
        end
        if sameZoneCount >= 2 then
            return string.format(L["足迹洞察：这已是你第 %d 次在「%s」迎来升级时刻。"], sameZoneCount, zoneName)
        end
    end

    return L["旅途留痕：已为你永久记录本次升级时刻与耗时切片。"]
end

--- Computes the character's Nemesis Grudge Leaderboard (sorted by deaths caused, with revenge kills).
function AC.GetNemesisLeaderboard(limit)
    limit = limit or 6
    if not AC.db then
        return {}
    end
    local byKiller = {}
    for _, dr in ipairs(AC.db.deathRecords or {}) do
        local k = dr.killerName
        if k and k ~= "" and k ~= L["环境 / 未知敌人"] then
            local rec = byKiller[k]
            if not rec then
                rec = { name = k, deaths = 0, lastZone = dr.zone or "", lastLevel = dr.level or 1, revenge = 0 }
                byKiller[k] = rec
            end
            rec.deaths = rec.deaths + 1
            rec.lastZone = dr.zone or rec.lastZone
            rec.lastLevel = dr.level or rec.lastLevel
        end
    end

    -- Aggregate revenge kills from combatStats (key: date|lv|mapId|npcId|npcName|rank)
    for compositeKey, cnt in pairs(AC.db.combatStats or {}) do
        local _, _, _, _, npcName = strsplit("|", compositeKey)
        if npcName and byKiller[npcName] then
            byKiller[npcName].revenge = byKiller[npcName].revenge + (cnt or 0)
        end
    end

    local arr = {}
    for _, rec in pairs(byKiller) do
        table.insert(arr, rec)
    end
    table.sort(arr, function(a, b)
        if a.deaths ~= b.deaths then
            return a.deaths > b.deaths
        end
        return a.revenge > b.revenge
    end)

    local out = {}
    for i = 1, math.min(limit, #arr) do
        out[i] = arr[i]
    end
    return out
end

--- Computes real, data-grounded Adventurer Archetype & trait badges for the character.
function AC.ComputeAdventurerProfile()
    if not AC.db then
        return { title = L["初入艾泽拉斯"], traits = {} }
    end
    local s = AC.db.summary
    local totalQuests = s.totalQuests or 0
    local totalKills = s.totalKills or 0
    local totalDeaths = s.totalDeaths or 0
    local uniqueZones = 0
    local seenZ = {}
    for _, zs in ipairs(AC.db.zoneSessions or {}) do
        if zs.zone and not seenZ[zs.zone] then
            seenZ[zs.zone] = true
            uniqueZones = uniqueZones + 1
        end
    end

    -- Gold economy mix
    local ahIncome, questIncome, repairSpend = 0, 0, 0
    for _, gl in ipairs(AC.db.goldLedger or {}) do
        local d = gl.deltaCopper or 0
        if d > 0 then
            if gl.category == "ah" then ahIncome = ahIncome + d
            elseif gl.category == "quest" then questIncome = questIncome + d end
        elseif d < 0 and gl.category == "repair" then
            repairSpend = repairSpend + math.abs(d)
        end
    end

    local nemesis = AC.GetNemesisLeaderboard(5)
    local avengedCount = 0
    for _, n in ipairs(nemesis) do
        if n.revenge > 0 then
            avengedCount = avengedCount + 1
        end
    end

    local traits = {}
    -- 1. Playstyle trait
    if totalQuests >= 20 and totalQuests * 8 >= totalKills then
        table.insert(traits, { tag = L["细品剧情派"], desc = string.format(L["已完成 %d 个任务"], totalQuests) })
    elseif totalKills >= 100 then
        table.insert(traits, { tag = L["野外猎手"], desc = string.format(L["累计经验击杀 %d 怪"], totalKills) })
    else
        table.insert(traits, { tag = L["启程冒险者"], desc = string.format(L["当前踏足 %d 张地图"], math.max(1, uniqueZones)) })
    end

    -- 2. Resilience / Grudge trait
    if totalDeaths == 0 and (s.totalPlayedSec or 0) >= 3600 then
        table.insert(traits, { tag = L["铁血不灭"], desc = L["记录期内保持零阵亡"] })
    elseif avengedCount > 0 then
        table.insert(traits, { tag = L["恩怨必报"], desc = string.format(L["已成功复仇 %d 个宿敌"], avengedCount) })
    elseif totalDeaths > 0 then
        table.insert(traits, { tag = L["越挫越勇"], desc = string.format(L["历经 %d 次阵亡仍在前行"], totalDeaths) })
    end

    -- 3. Economy / Explorer trait
    if ahIncome > questIncome and ahIncome >= 100000 then
        table.insert(traits, { tag = L["地精商贩"], desc = L["拍卖行是核心财富引擎"] })
    elseif repairSpend >= 50000 then
        table.insert(traits, { tag = L["铁匠铺VIP"], desc = L["修装累计花费 "] .. AC.FormatMoney(repairSpend) })
    elseif uniqueZones >= 5 then
        table.insert(traits, { tag = L["艾泽拉斯行者"], desc = string.format(L["已留下 %d 张地图足迹"], uniqueZones) })
    end

    local title = (traits[1] and traits[1].tag) or L["艾泽拉斯行者"]
    if traits[2] then
        title = title .. " · " .. traits[2].tag
    end

    return {
        title = title,
        uniqueZones = uniqueZones,
        traits = traits,
    }
end
