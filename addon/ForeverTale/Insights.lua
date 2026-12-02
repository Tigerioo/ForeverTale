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
