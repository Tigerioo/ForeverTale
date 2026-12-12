-- ForeverTale: Context-Aware "Next Best Action" Brain (Pure Lightweight Recommender)
-- Evaluates current zone, player level, gold, near-complete zone explore (1-3 left),
-- level-fit un-cleared dungeon, >= 85% sprint wax seal / heritage point, and Hunter
-- unlearned pet skill / rare beast in current zone.
-- Zero CLEU, zero taint, zero idle OnUpdate, epoch-memoized & zero-closure dispatch.

local _, AC = ...
local L = AC.L

local NA = {}
AC.NextAction = NA

local recCache = {
    key = nil,
    at = 0,
    list = nil,
}

function NA.InvalidateCache()
    recCache.key = nil
    recCache.list = nil
end

local function CanonicalZone(z)
    if type(z) ~= "string" or z == "" then return "" end
    if AC.AtlasData and AC.AtlasData.ResolveCanonicalKey then
        return AC.AtlasData.ResolveCanonicalKey(z) or z
    end
    return z
end

local function LocalizeZone(zKey)
    if type(zKey) ~= "string" or zKey == "" then return "" end
    if AC.IsEnglish and AC.IsEnglish() and AC.Heritage and AC.Heritage.EN_ZONE_ALIAS then
        for en, zh in pairs(AC.Heritage.EN_ZONE_ALIAS) do
            if zh == zKey then return en end
        end
    end
    return L[zKey] or zKey
end

local function LookupZoneExploreSafe(zoneKey, charKey, leg)
    if not zoneKey or zoneKey == "" then return nil end
    if AC.Heritage and AC.Heritage.GetExploreByZone then
        local hit = AC.Heritage.GetExploreByZone(zoneKey)
        if hit then return hit end
    end
    local canon = CanonicalZone(zoneKey)
    if leg and type(leg.challenges) == "table" then
        for _, ch in ipairs(leg.challenges) do
            if ch.isZoneExplore and ch.zoneKey and (ch.zoneKey == zoneKey or CanonicalZone(ch.zoneKey) == canon) then
                return ch
            end
        end
    end
    return nil
end

local function ComputeCandidates(charKey)
    charKey = charKey or (AC.GetSelectedCharKey and AC.GetSelectedCharKey()) or AC.charKey
    local db, isLive
    if AC.Analytics and AC.Analytics.GetCharacterDB then
        db, isLive = AC.Analytics.GetCharacterDB(charKey)
    else
        db, isLive = AC.db, true
    end
    local meta = (db and db.meta) or {}
    local summary = (db and db.summary) or {}

    local playerLv = summary.currentLevel or 1
    local copper = summary.lastMoney or 0
    local curMapId, curZone = 0, ""
    if isLive then
        if type(UnitLevel) == "function" then
            playerLv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), playerLv)
        end
        if type(GetMoney) == "function" then
            copper = AC.SafeNumber(AC.SafeCall(GetMoney), copper)
        end
        if AC.GetPlayerMapInfo then
            curMapId, curZone = AC.GetPlayerMapInfo()
        end
    end
    if (not curZone or curZone == "") and AC.Analytics and AC.Analytics.GetOverview then
        local ov = AC.Analytics.GetOverview(charKey)
        if ov and ov.topZones and ov.topZones[1] then
            curZone = ov.topZones[1].zone or ""
        end
    end
    playerLv = math.max(1, playerLv or 1)
    curMapId = tonumber(curMapId) or 0
    local curZoneCanon = CanonicalZone(curZone)
    local classToken = meta.classToken or ""
    if isLive and classToken == "" and type(UnitClass) == "function" then
        local _, tok = AC.SafeCall(UnitClass, "player")
        classToken = AC.SafeString(tok, "")
    end

    local isEn = (AC.IsEnglish and AC.IsEnglish()) == true
    local leg = (AC.Analytics and AC.Analytics.GetAccountLegacyProgress)
        and AC.Analytics.GetAccountLegacyProgress("all") or nil

    local cands = {}
    local function push(rec)
        cands[#cands + 1] = rec
    end

    -- ------------------------------------------------------------------------
    -- 1. Current Zone Near-Complete Exploration (1..3 missing spots!)
    -- ------------------------------------------------------------------------
    local curExplore = LookupZoneExploreSafe(curZone, charKey, leg)
    if curExplore and not curExplore.completed and (curExplore.max or 0) > 0 then
        local rem = math.max(0, (curExplore.max or 0) - (curExplore.cur or 0))
        local missing = curExplore.missing or {}
        if rem == 0 and #missing > 0 then rem = #missing end
        local zDisp = LocalizeZone(curExplore.zoneKey or curZone)
        local targets = (AC.Navigator and AC.Navigator.GetZoneExplorationTargets)
            and AC.Navigator.GetZoneExplorationTargets(curExplore.zoneKey or curZone, charKey) or nil
        local nxt = targets and targets[1] or nil
        local spot = (nxt and nxt.subzone) or missing[1] or ""

        if rem >= 1 and rem <= 3 then
            local score = 99 - (rem - 1) * 2
            local title = (spot ~= "")
                and string.format(L["%s 探索仅剩 %d 处 · 下一站「%s」"], zDisp, rem, spot)
                or string.format(L["%s 探索仅剩 %d 处即可全图制霸！"], zDisp, rem)
            local shortTitle = (spot ~= "")
                and string.format(L["%s 差%d处(%s)"], zDisp, rem, spot)
                or string.format(L["%s 探索差%d处"], zDisp, rem)
            push({
                kind = "explore_near",
                score = score,
                accent = "teal",
                badge = L["顺路制霸"],
                title = title,
                shortTitle = shortTitle,
                detail = string.format(L["当前地图探索进度 %d/%d（%d%%），点击立即开启 3D 道路连跑导航！"],
                    curExplore.cur or 0, curExplore.max or 1, curExplore.pct or 0),
                ctaLabel = L["一键导航 >"],
                canNav = true,
                zoneKey = curExplore.zoneKey or curZone,
                mapId = nxt and nxt.mapId or curMapId,
                x = nxt and nxt.x or nil,
                y = nxt and nxt.y or nil,
                subzone = spot,
                achId = curExplore.id,
            })
        elseif rem >= 4 then
            push({
                kind = "explore_zone",
                score = 66,
                accent = "teal",
                badge = L["顺路探索"],
                title = (spot ~= "")
                    and string.format(L["顺路探索 %s（%d/%d · 下一站「%s」）"], zDisp, curExplore.cur or 0, curExplore.max or 1, spot)
                    or string.format(L["继续探索 %s（当前 %d/%d）"], zDisp, curExplore.cur or 0, curExplore.max or 1),
                shortTitle = string.format(L["探索 %s %d/%d"], zDisp, curExplore.cur or 0, curExplore.max or 1),
                detail = L["点击自动规划由近到远的道路探索路线。"],
                ctaLabel = L["顺路导航 >"],
                canNav = true,
                zoneKey = curExplore.zoneKey or curZone,
                mapId = nxt and nxt.mapId or curMapId,
                x = nxt and nxt.x or nil,
                y = nxt and nxt.y or nil,
                subzone = spot,
                achId = curExplore.id,
            })
        end
    end

    -- ------------------------------------------------------------------------
    -- 2. Other Near-Complete Exploration Zone (1..2 missing spots, adjacent boosted)
    -- ------------------------------------------------------------------------
    if leg and type(leg.challenges) == "table" then
        local bestOther, bestOtherScore = nil, -1
        for _, ch in ipairs(leg.challenges) do
            if ch.isZoneExplore and not ch.completed and (ch.max or 0) > 0 then
                local zk = ch.zoneKey or ""
                if zk ~= "" and CanonicalZone(zk) ~= curZoneCanon then
                    local rem = math.max(0, (ch.max or 0) - (ch.cur or 0))
                    if rem >= 1 and rem <= 2 then
                        local prox = (AC.Heritage and AC.Heritage.GetZoneProximity)
                            and select(1, AC.Heritage.GetZoneProximity(curZone, zk, playerLv)) or 4
                        local sc = 88 - rem * 2 + (prox == 1 and 5 or (prox == 2 and 2 or 0))
                        if sc > bestOtherScore then
                            bestOtherScore = sc
                            bestOther = { ch = ch, rem = rem, prox = prox }
                        end
                    end
                end
            end
        end
        if bestOther then
            local ch = bestOther.ch
            local zDisp = LocalizeZone(ch.zoneKey)
            local spot = (ch.missing and ch.missing[1]) or ""
            push({
                kind = "explore_sprint",
                score = bestOtherScore,
                accent = "teal",
                badge = L["探索冲刺"],
                title = (spot ~= "")
                    and string.format(L["%s 仅差 %d 处制霸（缺「%s」）"], zDisp, bestOther.rem, spot)
                    or string.format(L["%s 仅差 %d 处即可全图制霸"], zDisp, bestOther.rem),
                shortTitle = string.format(L["%s 探索差%d处"], zDisp, bestOther.rem),
                detail = string.format(L["该区域已完成 %d/%d（%d%%），顺路跑完即可点亮地图探索制霸！"],
                    ch.cur or 0, ch.max or 1, ch.pct or 0),
                ctaLabel = L["一键导航 >"],
                canNav = true,
                zoneKey = ch.zoneKey,
                subzone = spot,
                achId = ch.id,
            })
        end
    end

    -- ------------------------------------------------------------------------
    -- 3. Hunter Unlearned Pet Skill or Untamed Notable Rare in Current Zone
    -- ------------------------------------------------------------------------
    if classToken == "HUNTER" and AC.HunterPetsData and AC.HunterPets and AC.HunterPets.GetSummary then
        local hpSum = AC.HunterPets.GetSummary(charKey)
        local learned = (hpSum and hpSum.learnedSkills) or {}
        local tamed = (hpSum and hpSum.tamedNotable) or {}

        -- 3a. Unlearned beast training skill in current zone matching player level
        local foundSkill = nil
        for _, sk in ipairs(AC.HunterPetsData.BEAST_SKILLS or AC.HunterPetsData.SKILLS or {}) do
            for _, rk in ipairs(sk.ranks or {}) do
                if not rk.noSource and (rk.reqLv or 1) <= playerLv then
                    local id = tostring(sk.key) .. ":" .. tostring(rk.rank)
                    local sameZone = (curMapId > 0 and rk.mapId == curMapId)
                        or (curZoneCanon ~= "" and rk.zoneZh and CanonicalZone(rk.zoneZh) == curZoneCanon)
                    if sameZone and not learned[id] then
                        if not foundSkill or (rk.rank or 0) > (foundSkill.rk.rank or 0) then
                            foundSkill = { sk = sk, rk = rk }
                        end
                    end
                end
            end
        end
        if foundSkill then
            local sk, rk = foundSkill.sk, foundSkill.rk
            local skName = isEn and (sk.nameEn or sk.nameZh) or sk.nameZh
            local mobName = isEn and (rk.mobEn or rk.mobZh) or rk.mobZh
            push({
                kind = "hunter_skill",
                score = 95,
                accent = "gold",
                badge = L["猎宠技能"],
                title = string.format(L["本图可学「%s Lv.%d」（驯服 %s）"], skName, rk.rank or 1, mobName),
                shortTitle = string.format(L["可学 %s R%d"], skName, rk.rank or 1),
                detail = string.format(L["驯服本图野兽「%s」(Lv.%d) 即可掌握宠物技能 %s（等级 %d）。"],
                    mobName, rk.mobLv or rk.reqLv or 1, skName, rk.rank or 1),
                ctaLabel = L["导航抓捕 >"],
                canNav = (rk.mapId and rk.mapId > 0) == true,
                mapId = rk.mapId,
                x = rk.x,
                y = rk.y,
                zoneKey = rk.zoneZh,
                navTitle = mobName,
                openTab = "hunterpets",
                openSub = "skills",
            })
        end

        -- 3b. Untamed notable rare pet in current zone matching player level
        local foundRare = nil
        for _, p in ipairs(AC.HunterPetsData.NOTABLE_PETS or {}) do
            if (p.level or 1) <= playerLv and not tamed[p.npcId] then
                local sameZone = (curMapId > 0 and p.mapId == curMapId)
                    or (curZoneCanon ~= "" and p.zoneZh and CanonicalZone(p.zoneZh) == curZoneCanon)
                if sameZone then
                    if not foundRare or (p.speed or 2.0) < (foundRare.speed or 2.0) then
                        foundRare = p
                    end
                end
            end
        end
        if foundRare then
            local pName = isEn and (foundRare.nameEn or foundRare.nameZh) or foundRare.nameZh
            push({
                kind = "hunter_rare",
                score = 92,
                accent = "gold",
                badge = L["稀有猎宠"],
                title = string.format(L["本图明星宠「%s」(Lv.%d · %.1fs) 尚未收集"], pName, foundRare.level or 1, foundRare.speed or 2.0),
                shortTitle = string.format(L["明星宠 %s"], pName),
                detail = isEn and (foundRare.noteEn or "") or (foundRare.noteZh or ""),
                ctaLabel = L["导航蹲点 >"],
                canNav = (foundRare.mapId and foundRare.mapId > 0) == true,
                mapId = foundRare.mapId,
                x = foundRare.x,
                y = foundRare.y,
                zoneKey = foundRare.zoneZh,
                navTitle = pName,
                openTab = "hunterpets",
                openSub = "codex",
            })
        end
    end

    -- ------------------------------------------------------------------------
    -- 4. Level-Fit Un-cleared Dungeon / Raid
    -- ------------------------------------------------------------------------
    local clearedDungeons = {}
    if AC.Profile and AC.Profile.GetCareerInsights then
        local ins = AC.Profile.GetCareerInsights(charKey, "daily")
        for _, b in ipairs((ins and ins.bosses) or {}) do
            if (b.kills or 0) > 0 and b.dungeon and b.dungeon ~= "" then
                clearedDungeons[b.dungeon] = true
            end
        end
    end
    local bestDung, bestDungScore = nil, -1
    for _, dg in ipairs((AC.Guide and AC.Guide.DUNGEON_GUIDES) or {}) do
        if not clearedDungeons[dg.name] then
            local fit = (AC.Guide and AC.Guide.EvaluateDungeonFit)
                and AC.Guide.EvaluateDungeonFit(dg.minLv, dg.maxLv, dg.isRaid, playerLv) or "high"
            if fit == "fit" then
                local midLv = ((dg.minLv or playerLv) + (dg.maxLv or playerLv)) * 0.5
                local lvDiff = math.abs(playerLv - midLv)
                local prox = (AC.Heritage and AC.Heritage.GetZoneProximity)
                    and select(1, AC.Heritage.GetZoneProximity(curZone, dg.zone, playerLv)) or 4
                local sc = 87 - lvDiff * 0.6 + (dg.isForever and 3 or 0)
                    + (prox == 0 and 6 or (prox == 1 and 3 or 0))
                if sc > bestDungScore then
                    bestDungScore = sc
                    bestDung = dg
                end
            end
        end
    end
    if bestDung then
        local dDisp = isEn and (bestDung.en or bestDung.name) or bestDung.name
        local bDisp = L[bestDung.boss] or bestDung.boss or ""
        local lvStr = bestDung.isRaid and L["Lv.60 团本"]
            or string.format("Lv.%d-%d", bestDung.minLv or 1, bestDung.maxLv or 60)
        push({
            kind = "dungeon_fit",
            score = bestDungScore,
            accent = "teal",
            badge = L["适级副本"],
            title = string.format(L["未通适级本：%s（%s · 尾王 %s）"], dDisp, lvStr, bDisp),
            shortTitle = string.format(L["适级未通：%s"], dDisp),
            detail = L[bestDung.tip] or bestDung.tip or "",
            ctaLabel = L["导航前往 >"],
            canNav = (bestDung.mapId and bestDung.mapId > 0) == true,
            mapId = bestDung.mapId,
            x = bestDung.x,
            y = bestDung.y,
            zoneKey = bestDung.zone,
            navTitle = dDisp,
            bossName = bestDung.boss,
            openTab = "dungeons",
            openSub = "bosses",
        })
    end

    -- ------------------------------------------------------------------------
    -- 5. >= 85% Sprint Heritage Challenge (Non-Explore Legacy Point)
    -- ------------------------------------------------------------------------
    if leg and type(leg.challenges) == "table" then
        local bestH = nil
        for _, ch in ipairs(leg.challenges) do
            if ch.isLegacyPoint and not ch.completed and (ch.pct or 0) >= 85 then
                if not bestH or (ch.pct or 0) > (bestH.pct or 0) then
                    bestH = ch
                end
            end
        end
        if bestH then
            local gd = (AC.Guide and AC.Guide.GetHeritageGuide) and AC.Guide.GetHeritageGuide(bestH) or nil
            local nav = gd and gd.nav or nil
            push({
                kind = "heritage_sprint",
                score = 86 + math.min(5, ((bestH.pct or 85) - 85) * 0.35),
                accent = "gold",
                badge = L["传承冲刺"],
                title = string.format(L["传承点冲刺：「%s」%d/%d（%d%%）"],
                    bestH.name or "", bestH.cur or 0, bestH.max or 1, bestH.pct or 0),
                shortTitle = string.format(L["传承 %s %d%%"], bestH.name or "", bestH.pct or 0),
                detail = (gd and gd.tip) or bestH.desc or "",
                ctaLabel = (nav and nav.mapId) and L["一键导航 >"] or L["查看攻略 >"],
                canNav = (nav ~= nil and nav.mapId ~= nil and nav.mapId > 0),
                achId = bestH.id,
                mapId = nav and nav.mapId or nil,
                x = nav and nav.x or nil,
                y = nav and nav.y or nil,
                navTitle = (nav and nav.title) or bestH.name,
                openTab = "achievements",
                openSub = "heritage",
            })
        end
    end

    -- ------------------------------------------------------------------------
    -- 6. >= 85% Sprint Wax Seal
    -- ------------------------------------------------------------------------
    if AC.Stamps and AC.Stamps.EvaluateAll then
        local stEval = AC.Stamps.EvaluateAll(charKey)
        local bestSeal = nil
        for _, st in ipairs((stEval and stEval.stamps) or {}) do
            if not st.isMaxed and not st.isSecret and (st.pct or 0) >= 85 then
                if not bestSeal or (st.pct or 0) > (bestSeal.pct or 0) then
                    bestSeal = st
                end
            end
        end
        if bestSeal then
            local sName = bestSeal.nextName or bestSeal.name or ""
            push({
                kind = "stamp_sprint",
                score = 84 + math.min(5, ((bestSeal.pct or 85) - 85) * 0.35),
                accent = "gold",
                badge = L["印章冲刺"],
                title = string.format(L["火漆冲刺：「%s」已达 %d%%"], sName, bestSeal.pct or 0),
                shortTitle = string.format(L["火漆 %s %d%%"], sName, bestSeal.pct or 0),
                detail = (AC.Guide and AC.Guide.GetStampGuide and AC.Guide.GetStampGuide(bestSeal)) or bestSeal.tagline or "",
                ctaLabel = L["查看印章 >"],
                canNav = false,
                stampRef = bestSeal,
                openTab = "achievements",
                openSub = "stamps",
            })
        end
    end

    -- ------------------------------------------------------------------------
    -- 7. Level / Gold Mount Readiness & Level-Fit Key Quest Chain
    -- ------------------------------------------------------------------------
    if playerLv >= 34 and playerLv <= 42 and copper < 1000000 then
        local needG = math.ceil((1000000 - copper) / 10000)
        push({
            kind = "gold_mount",
            score = 78,
            accent = "gold",
            badge = L["坐骑筹备"],
            title = string.format(L["Lv.%d 小马基金：距 100g 还差 %dg"], playerLv, needG),
            shortTitle = string.format(L["小马基金差 %dg"], needG),
            detail = L["40 级骑术与坐骑共需约 100g，点击打开资产账本或设定攒金目标。"],
            ctaLabel = L["查看账本 >"],
            canNav = false,
            openTab = "gold",
            openSub = "vault",
        })
    elseif playerLv >= 55 and playerLv <= 60 and copper < 10000000 then
        local pct = math.floor((copper / 10000000) * 100)
        local needG = math.ceil((10000000 - copper) / 10000)
        push({
            kind = "gold_mount",
            score = 75,
            accent = "gold",
            badge = L["千金战马"],
            title = string.format(L["千金马储蓄进度 %d%%（还差 %dg）"], pct, needG),
            shortTitle = string.format(L["千金马 %d%%"], pct),
            detail = L["点击打开行囊金簿追踪收支曲线或一键设定攒金目标。"],
            ctaLabel = L["查看账本 >"],
            canNav = false,
            openTab = "gold",
            openSub = "vault",
        })
    end

    if AC.Guide and AC.Guide.GetQuestChains then
        local chains = AC.Guide.GetQuestChains(charKey, "all")
        for _, ch in ipairs(chains or {}) do
            if (ch.status == "active" or ch.status == "available")
                and playerLv >= (ch.minLv or 1) and playerLv <= ((ch.minLv or 1) + 12) then
                local st = ch.nextStep or (ch.steps and ch.steps[1]) or nil
                push({
                    kind = "quest_chain",
                    score = (ch.status == "active") and 81 or 76,
                    accent = "gold",
                    badge = L["必做任务"],
                    title = string.format(L["%s · %s"], ch.name or "", ch.reward or ""),
                    shortTitle = ch.name or "",
                    detail = st and string.format(L["下一步：%s（%s）"], st.name or "", st.npc or "") or (ch.reward or ""),
                    ctaLabel = (st and st.mapId) and L["导航接取 >"] or L["查看任务 >"],
                    canNav = (st ~= nil and st.mapId ~= nil and st.mapId > 0),
                    mapId = st and st.mapId or nil,
                    x = st and st.x or nil,
                    y = st and st.y or nil,
                    navTitle = (st and st.name) or ch.name,
                    openTab = "dungeons",
                    openSub = "bosses",
                    openGuideTab = "quests",
                })
                break
            end
        end
    end

    -- ------------------------------------------------------------------------
    -- 7B. Warband Alt Rested XP Cap Alert (>= 140% offline rested XP ready)
    -- ------------------------------------------------------------------------
    if ForeverTaleDB and type(ForeverTaleDB.characters) == "table"
        and AC.Analytics and AC.Analytics.ProjectRestedXP then
        local bestAlt, bestPct, bestLv = nil, 0, 1
        for k, altDb in pairs(ForeverTaleDB.characters) do
            if k ~= charKey and type(altDb) == "table" then
                local altLv = (altDb.summary and altDb.summary.currentLevel) or 1
                if altLv < 60 then
                    local rested = AC.Analytics.ProjectRestedXP(altDb, false)
                    local rPct = rested and tonumber(rested.pct) or 0
                    if rPct >= 140 and (rPct > bestPct or (rPct == bestPct and altLv > bestLv)) then
                        bestAlt = altDb
                        bestPct = rPct
                        bestLv = altLv
                    end
                end
            end
        end
        if bestAlt and bestAlt.meta and bestAlt.meta.name then
            local altName = bestAlt.meta.name
            local pctInt = math.floor(bestPct + 0.5)
            push({
                kind = "alt_rested_full",
                score = (pctInt >= 150) and 82 or 77,
                accent = "teal",
                badge = L["双倍满溢"],
                title = string.format(L["小号「%s」(Lv.%d) 离线双倍已达 %d%%"], altName, bestLv, pctInt),
                shortTitle = string.format(L["%s 双倍 %d%%"], altName, pctInt),
                detail = L["双倍经验上限 150%，切号清一波怪或任务可享受双倍经验收益，避免继续溢出。"],
                ctaLabel = L["查看战团 >"],
                canNav = false,
                openTab = "warband",
            })
        end
    end

    -- ------------------------------------------------------------------------
    -- 8. Universal Fallback (guarantees #1 recommendation is always non-empty)
    -- ------------------------------------------------------------------------
    if #cands == 0 then
        push({
            kind = "discover",
            score = 50,
            accent = "gold",
            badge = L["冒险建议"],
            title = L["打开全局快速检索，一键定位副本、探索点与火漆印章"],
            shortTitle = L["全局快速检索"],
            detail = L["输入 /ft find 或按 Ctrl+K 即可秒搜艾泽拉斯全部足迹与攻略。"],
            ctaLabel = L["打开检索 >"],
            canNav = false,
            openQuickSearch = true,
        })
    end

    table.sort(cands, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return (a.kind or "") < (b.kind or "")
    end)
    return cands
end

function NA.GetRecommendations(charKey, maxN)
    charKey = charKey or (AC.GetSelectedCharKey and AC.GetSelectedCharKey()) or AC.charKey
    local mode = AC.GetSetting("adviceMode")
    if mode == "off" or charKey ~= AC.charKey then return {} end
    if mode == "goal" then
        local prog = AC.Goals.GetActiveProgress()
        return { {
            kind = "personal_goal", accent = "teal", badge = L["我的目标"],
            title = prog and (prog.title .. "  ·  " .. prog.line2) or L["为这段旅程设定一个目标"],
            shortTitle = prog and prog.title or L["我的目标"],
            detail = prog and prog.line3, ctaLabel = L["管理目标 >"], canNav = false,
        } }
    end
    maxN = maxN or 3

    local curEpoch = (AC.GetEpoch and AC.GetEpoch("all")) or nil
    local now = (AC.Now and AC.Now()) or 0
    local isEn = (AC.IsEnglish and AC.IsEnglish()) == true
    local curZone = ""
    if AC.GetPlayerMapInfo then
        local _, zn = AC.GetPlayerMapInfo()
        curZone = zn or ""
    end
    local liveLv = (type(UnitLevel) == "function") and AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), 0) or 0
    local cacheKey = tostring(charKey or "") .. "|" .. tostring(curZone) .. "|" .. tostring(liveLv) .. "|"
        .. (isEn and "en" or "zh") .. "|" .. tostring(curEpoch or 0) .. "|"
        .. (AC.HunterPetsData and "1" or "0")

    local all
    if recCache.list and recCache.key == cacheKey
        and ((curEpoch ~= nil) or (now - (recCache.at or 0)) < 10) then
        all = recCache.list
    else
        all = ComputeCandidates(charKey)
        recCache.key = cacheKey
        recCache.at = now
        recCache.list = all
    end

    -- Favor the chosen activity when it has a candidate. Never mutate the cache.
    local out, favored = {}, nil
    if mode == "explore" or mode == "dungeon" then
        for _, rec in ipairs(all) do
            if rec.kind:find(mode .. "_", 1, true) == 1 then
                favored = rec
                out[1] = rec
                break
            end
        end
    end
    for _, rec in ipairs(all) do
        if #out >= maxN then break end
        if rec ~= favored then out[#out + 1] = rec end
    end
    return out
end

function NA.GetTopAction(charKey)
    local recs = NA.GetRecommendations(charKey, 1)
    return recs and recs[1] or nil
end

function NA.Execute(rec, preferOpen)
    if type(rec) ~= "table" then
        rec = NA.GetTopAction()
    end
    if type(rec) ~= "table" then return false end

    if rec.kind == "personal_goal" then
        AC.OpenGoalDialog()
        return true
    end
    if rec.openQuickSearch and AC.QuickSearch and AC.QuickSearch.Open then
        AC.QuickSearch.Open()
        return true
    end

    -- Prefer direct navigation for spatial recommendations unless caller asked to inspect dossier
    if (not preferOpen) and rec.canNav and AC.Navigator then
        if (rec.kind == "explore_near" or rec.kind == "explore_sprint" or rec.kind == "explore_zone")
            and rec.zoneKey and rec.zoneKey ~= "" and AC.Navigator.StartExplorationChain then
            local ok = AC.Navigator.StartExplorationChain(rec.zoneKey, { openMap = false })
            if ok then return true end
        end
        if rec.mapId and rec.mapId > 0 and rec.x and rec.y then
            AC.Navigator.SetWaypoint(rec.mapId, rec.x, rec.y, rec.navTitle or rec.title, {
                zoneKey = rec.zoneKey,
                subzone = rec.subzone,
                achId = rec.achId,
                kind = (rec.kind == "explore_near" or rec.kind == "explore_sprint") and "explore_chain" or "manual",
            })
            return true
        end
    end

    -- Fallback / Dossier open path
    local charKey = (AC.GetSelectedCharKey and AC.GetSelectedCharKey()) or AC.charKey
    if rec.stampRef then
        if AC.OpenTab then AC.OpenTab("achievements", "stamps") end
        if AC.ShowStampDetail then AC.ShowStampDetail(rec.stampRef, charKey) end
        return true
    elseif rec.achId and rec.kind == "heritage_sprint" then
        if AC.OpenTab then AC.OpenTab("achievements", "heritage") end
        if AC.Drill and AC.Drill.Push then AC.Drill.Push("heritage_detail", { id = rec.achId }, rec.title) end
        return true
    elseif rec.bossName and rec.kind == "dungeon_fit" then
        if AC.OpenTab then AC.OpenTab("dungeons", "bosses") end
        if AC.Drill and AC.Drill.Push then AC.Drill.Push("boss_dossier", { boss = rec.bossName }, rec.navTitle or rec.title) end
        return true
    elseif rec.openGuideTab then
        if AC.OpenTab then AC.OpenTab("dungeons", "bosses") end
        if AC.Drill and AC.Drill.Push then AC.Drill.Push("adventure_guide", { tab = rec.openGuideTab }, L["冒险指引中心"]) end
        return true
    elseif rec.zoneKey and rec.zoneKey ~= "" and (rec.kind == "explore_near" or rec.kind == "explore_sprint" or rec.kind == "explore_zone") then
        if AC.OpenTab then AC.OpenTab("journey", "atlas") end
        if AC.Drill and AC.Drill.Push then AC.Drill.Push("zone_dossier", { zone = rec.zoneKey, mapId = rec.mapId }, LocalizeZone(rec.zoneKey)) end
        return true
    elseif rec.openTab and AC.OpenTab then
        AC.OpenTab(rec.openTab, rec.openSub)
        return true
    end
    return false
end
