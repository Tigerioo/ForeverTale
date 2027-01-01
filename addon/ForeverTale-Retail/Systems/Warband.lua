-- ForeverTale: Account-Wide Warband Roster & L3 Superlatives Engine
-- Aggregates all logged-in characters in ForeverTaleDB.characters cleanly on login & refresh.

local _, AT = ...
local L = AT.L

local Warband = {}
AT.Warband = Warband

local function PlayedSeconds(c)
    return AT.Life and AT.Life.GetLivePlayedSeconds(c) or (c.meta.playedTotal or 0)
end

-- Stamps and summary labels do not need a sorted roster or per-boss history.
function Warband.GetTotals()
    local bank = (AT.root and AT.root.warband and AT.root.warband.bankGold) or 0
    local count, gold, played = 0, bank, 0
    for _, c in pairs((AT.root and AT.root.characters) or {}) do
        if type(c) == "table" and type(c.meta) == "table" then
            count = count + 1
            gold = gold + ((c.gold and c.gold.current) or 0)
            played = played + PlayedSeconds(c)
        end
    end
    return { charCount = count, bankGold = bank, totalGold = gold, totalPlayed = played }
end

function Warband.GetRoster(skipGrudges)
    local list = {}
    if not AT.root or not AT.root.characters then return list end
    local wk = AT.WeekKey()
    local maxLevel = AT.GetMaxLevel()
    local grudgeSummary = not skipGrudges and AT.Grudge and AT.Grudge.GetSummary()
    local grudgeTargets = not skipGrudges and AT.root.grudge and AT.root.grudge.targets or {}

    for charKey, c in pairs(AT.root.characters) do
        if type(c) == "table" and type(c.meta) == "table" then
            local rCnt, mCnt, wCnt = 0, 0, 0
            local vaultTotal = 0
            if c.vault and c.vault.weekKey == wk then
                if AT.Vault and AT.Vault.GetTrackCounts then
                    rCnt, mCnt, wCnt = AT.Vault.GetTrackCounts(c)
                end
                vaultTotal = c.vault.unlockedCount or (rCnt + mCnt + wCnt)
            end

            local postGrudge = (AT.root.grudge and AT.root.grudge.perCharRuns and AT.root.grudge.perCharRuns[charKey]) or 0
            local grudgeRuns = math.max(postGrudge, (grudgeSummary and grudgeSummary.perCharTotal and grudgeSummary.perCharTotal[charKey]) or 0)
            local cdRemain = 0
            for _, t in ipairs(grudgeTargets) do
                if AT.Grudge.GetWeeklyCDState(t, charKey, wk) == "available" then cdRemain = cdRemain + 1 end
            end

            table.insert(list, {
                charKey = charKey,
                name = c.meta.name or charKey,
                realm = c.meta.realm or "",
                className = c.meta.className or "",
                classFile = c.meta.classFile or "WARRIOR",
                level = c.meta.level or 1,
                ilvl = c.meta.ilvl or 0,
                mplusScore = (c.season and c.season.score) or 0,
                vaultRaid = rCnt,
                vaultMplus = mCnt,
                vaultWorld = wCnt,
                vaultTotal = vaultTotal,
                gold = (c.gold and c.gold.current) or 0,
                playedTotal = PlayedSeconds(c),
                grudgeRuns = grudgeRuns,
                cdRemain = cdRemain,
                lastLoginAt = c.meta.lastLoginAt or 0,
                isCurrent = (charKey == AT.charKey),
                isMax = (c.meta.level or 1) >= maxLevel,
            })
        end
    end

    table.sort(list, function(a, b)
        if a.isCurrent ~= b.isCurrent then return a.isCurrent end
        if a.mplusScore ~= b.mplusScore then return a.mplusScore > b.mplusScore end
        if a.ilvl ~= b.ilvl then return a.ilvl > b.ilvl end
        return a.lastLoginAt > b.lastLoginAt
    end)
    return list
end

-- L3 Warband Superlatives & Account Totals
function Warband.GetSuperlatives()
    local roster = Warband.GetRoster()
    local totalGold = (AT.root and AT.root.warband and AT.root.warband.bankGold) or 0
    local totalPlayed = 0
    local totalVaultUnlocked, totalVaultMax = 0, 0
    local totalGrudgeRemain = 0

    local topPusher, topVault, topFarmer = nil, nil, nil
    for _, ch in ipairs(roster) do
        totalGold = totalGold + (ch.gold or 0)
        totalPlayed = totalPlayed + (ch.playedTotal or 0)
        totalGrudgeRemain = totalGrudgeRemain + (ch.cdRemain or 0)
        if ch.isMax then
            totalVaultUnlocked = totalVaultUnlocked + (ch.vaultTotal or 0)
            totalVaultMax = totalVaultMax + 9
        end
        if not topPusher or ch.mplusScore > topPusher.mplusScore or (ch.mplusScore == topPusher.mplusScore and ch.ilvl > topPusher.ilvl) then
            topPusher = ch
        end
        if not topVault or ch.vaultTotal > topVault.vaultTotal then
            topVault = ch
        end
        if not topFarmer or ch.grudgeRuns > topFarmer.grudgeRuns then
            topFarmer = ch
        end
    end

    return {
        roster = roster,
        charCount = #roster,
        totalGold = totalGold,
        bankGold = (AT.root and AT.root.warband and AT.root.warband.bankGold) or 0,
        totalPlayed = totalPlayed,
        totalVaultUnlocked = totalVaultUnlocked,
        totalVaultMax = totalVaultMax,
        totalVaultRemain = math.max(0, totalVaultMax - totalVaultUnlocked),
        totalGrudgeRemain = totalGrudgeRemain,
        topPusher = topPusher,
        topVault = topVault,
        topFarmer = topFarmer,
    }
end

-- ============================================================================
-- Zero-Relog Alt Inspection Snapshot (16 Equipped Slots + Professions)
-- ============================================================================

Warband.GEAR_SLOTS = {
    { id = 1,  label = "头部",  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Head" },
    { id = 2,  label = "颈部",  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Neck" },
    { id = 3,  label = "肩部",  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Shoulder" },
    { id = 15, label = "披风",  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Chest" },
    { id = 5,  label = "胸部",  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Chest" },
    { id = 9,  label = "护腕",  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Wrists" },
    { id = 10, label = "手套",  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Hands" },
    { id = 6,  label = "腰带",  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Waist" },
    { id = 7,  label = "腿部",  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Legs" },
    { id = 8,  label = "脚部",  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Feet" },
    { id = 11, label = "戒指1", emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Finger" },
    { id = 12, label = "戒指2", emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Finger" },
    { id = 13, label = "饰品1", emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket" },
    { id = 14, label = "饰品2", emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket" },
    { id = 16, label = "主手",  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-MainHand" },
    { id = 17, label = "副手",  emptyIcon = "Interface\\PaperDoll\\UI-PaperDoll-Slot-SecondaryHand" },
}

function Warband.SyncCurrentCharacterDetails()
    if not AT.char then return end
    AT.char.armory = AT.char.armory or { slots = {}, professions = {}, updatedAt = 0 }

    local complete = true
    AT.state.pendingGear = {}
    -- 1. 16 Equipped Gear Slots (link + itemID + real icon + detailed ilvl + quality)
    if type(GetInventoryItemLink) == "function" then
        local slots = {}
        for _, sp in ipairs(Warband.GEAR_SLOTS) do
            local link = AT.SafeString(AT.SafeCall(GetInventoryItemLink, "player", sp.id), "")
            local equipped = AT.SafeNumber(AT.SafeCall(GetInventoryItemID, "player", sp.id), 0)
            if link == "" and equipped > 0 then
                complete = false
                AT.state.pendingGear[equipped] = true
            elseif link ~= "" then
                local itemName = link:match("%[(.-)%]") or ""
                local itemID = tonumber(link:match("item:(%d+)")) or 0
                local icon = 0
                local ilvl = 0
                local quality = 1

                if type(GetInventoryItemTexture) == "function" then
                    local tex = AT.SafeCall(GetInventoryItemTexture, "player", sp.id)
                    if tex and tex ~= 0 then icon = tex end
                end
                if C_Item and type(C_Item.GetItemInfoInstant) == "function" then
                    local iid, _, _, _, instIcon = AT.SafeCall(C_Item.GetItemInfoInstant, link)
                    if itemID == 0 then itemID = AT.SafeNumber(iid, 0) end
                    if icon == 0 and instIcon and instIcon ~= 0 then icon = instIcon end
                end
                if C_Item and type(C_Item.GetDetailedItemLevelInfo) == "function" then
                    ilvl = AT.SafeNumber(AT.SafeCall(C_Item.GetDetailedItemLevelInfo, link), 0)
                end
                if C_Item and type(C_Item.GetItemInfo) == "function" then
                    local nm, _, q = AT.SafeCall(C_Item.GetItemInfo, link)
                    if AT.SafeString(nm, "") ~= "" then itemName = AT.SafeString(nm, itemName) end
                    quality = AT.SafeNumber(q, 1)
                elseif type(GetItemInfo) == "function" then
                    local nm, _, q = AT.SafeCall(GetItemInfo, link)
                    if AT.SafeString(nm, "") ~= "" then itemName = AT.SafeString(nm, itemName) end
                    quality = AT.SafeNumber(q, 1)
                end
                if type(GetInventoryItemQuality) == "function" and quality <= 1 then
                    quality = AT.SafeNumber(AT.SafeCall(GetInventoryItemQuality, "player", sp.id), quality)
                end

                if ilvl == 0 and itemID > 0 then
                    AT.state.pendingGear[itemID] = true
                    local prior = AT.char.armory.slots and AT.char.armory.slots[sp.id]
                    if prior and prior.link == link then ilvl = prior.ilvl or 0 end
                end
                slots[sp.id] = {
                    slotID = sp.id,
                    label = sp.label,
                    name = itemName,
                    link = link,
                    itemID = itemID,
                    icon = icon,
                    ilvl = ilvl,
                    quality = quality,
                }
            end
        end
        if complete then AT.char.armory.slots = slots end
    end

    -- 2. Primary Professions (with real profession icons)
    if type(GetProfessions) == "function" and type(GetProfessionInfo) == "function" then
        local p1, p2 = AT.SafeCall(GetProfessions)
        local profs = {}
        for _, pidx in ipairs({ p1 or false, p2 or false }) do
            if type(pidx) == "number" and pidx > 0 then
                local pname, picon, skillLv, maxLv = AT.SafeCall(GetProfessionInfo, pidx)
                pname = AT.SafeString(pname, "")
                if pname ~= "" then
                    table.insert(profs, {
                        name = pname,
                        icon = picon or 134400,
                        level = AT.SafeNumber(skillLv, 0),
                        maxLevel = math.max(1, AT.SafeNumber(maxLv, 100)),
                    })
                end
            end
        end
        AT.char.armory.professions = profs
    end
    if complete then AT.char.armory.updatedAt = AT.Now() end
    return complete
end

function Warband.GetCharacterInspection(charKey)
    local c = AT.GetCharacter(charKey)
    if not c then return nil end
    -- Always keep current logged-in character's gear icons/links fresh
    if c.charKey == AT.charKey then
        Warband.SyncCurrentCharacterDetails()
    end
    local slots = {}
    local savedSlots = (c.armory and c.armory.slots) or {}
    for _, sp in ipairs(Warband.GEAR_SLOTS) do
        local s = savedSlots[sp.id]
        local icon = s and s.icon or 0
        local itemID = s and s.itemID or 0
        local link = s and s.link or ""
        if link ~= "" then
            if itemID == 0 then itemID = tonumber(link:match("item:(%d+)")) or 0 end
            if icon == 0 and C_Item and type(C_Item.GetItemInfoInstant) == "function" then
                local _, _, _, _, instIcon = AT.SafeCall(C_Item.GetItemInfoInstant, link)
                if instIcon and instIcon ~= 0 then icon = instIcon end
            end
        end
        table.insert(slots, {
            slotID = sp.id,
            label = sp.label,
            name = s and s.name or "未装备",
            link = link,
            itemID = itemID,
            icon = icon ~= 0 and icon or sp.emptyIcon,
            equipped = (link ~= ""),
            ilvl = s and s.ilvl or 0,
            quality = s and s.quality or 0,
        })
    end
    local wk = AT.WeekKey()
    local grudgeCDs = {}
    for _, t in ipairs((AT.root and AT.root.grudge and AT.root.grudge.targets) or {}) do
        local state = AT.Grudge.GetWeeklyCDState(t, c.charKey, wk)
        if state then
            table.insert(grudgeCDs, { name = t.name, instance = t.instance, locked = state == "done", state = state })
        end
    end
    return {
        char = c,
        slots = slots,
        professions = (c.armory and c.armory.professions) or {},
        grudgeCDs = grudgeCDs,
    }
end
