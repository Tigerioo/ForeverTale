-- ForeverTale: Great Vault Objective Ledger, Trading Post, Seasonal Currencies & Cashflow Analytics
-- L1: C_WeeklyRewards, C_PerksActivities, C_CurrencyInfo, GetMoney / Warband Bank
-- L2: Read-only post-hook on C_WeeklyRewards.ClaimReward + context-attributed PLAYER_MONEY ledger
-- L3: Vault Gear Pick Rate, Average ilvl Gain, Net Savings Rate, Raid/M+ Gold Burn Rate (g/h)

local _, AT = ...
local L = AT.L

local Vault = {}
AT.Vault = Vault

local TRACK_RAID = (Enum and Enum.WeeklyRewardChestThresholdType and Enum.WeeklyRewardChestThresholdType.Raid) or 3
local TRACK_MPLUS = (Enum and Enum.WeeklyRewardChestThresholdType and Enum.WeeklyRewardChestThresholdType.Activities) or 1
local TRACK_WORLD = (Enum and Enum.WeeklyRewardChestThresholdType and Enum.WeeklyRewardChestThresholdType.World) or 6
local TRACK_WORLD_ALT = 4 -- Fallback enum value in some 11.x builds

local TRADER_TENDER_ID = 2032
local hookInstalled = false

-- ============================================================================
-- 1. L1 Server-Direct Sync (Great Vault 9 Slots, Traveler's Log, Currencies)
-- ============================================================================

local function GetRewardItemLevelForActivity(act)
    if not act or not act.id then return 0 end
    if C_WeeklyRewards and type(C_WeeklyRewards.GetExampleRewardItemHyperlinks) == "function" then
        local link = AT.SafeCall(C_WeeklyRewards.GetExampleRewardItemHyperlinks, act.id)
        link = AT.SafeString(link, "")
        if link ~= "" and C_Item and type(C_Item.GetDetailedItemLevelInfo) == "function" then
            local ilvl = AT.SafeNumber(AT.SafeCall(C_Item.GetDetailedItemLevelInfo, link), 0)
            if ilvl > 0 then return ilvl end
        end
    end
    return 0
end

function Vault.RefreshL1()
    if not AT.char then return end
    local v = AT.char.vault
    v.weekKey = AT.WeekKey()

    -- 1A. Great Vault 9-slot matrix (L1)
    if C_WeeklyRewards and type(C_WeeklyRewards.GetActivities) == "function" then
        local acts = AT.SafeCall(C_WeeklyRewards.GetActivities)
        if type(acts) == "table" then
            local slots = { raid = {}, mplus = {}, world = {} }
            local unlocked = 0
            for _, act in ipairs(acts) do
                if type(act) == "table" then
                    local t = AT.SafeNumber(act.type, 0)
                    local bucket = nil
                    if t == TRACK_RAID then bucket = slots.raid
                    elseif t == TRACK_MPLUS then bucket = slots.mplus
                    elseif t == TRACK_WORLD or t == TRACK_WORLD_ALT then bucket = slots.world end
                    if bucket then
                        local prog = AT.SafeNumber(act.progress, 0)
                        local thresh = math.max(1, AT.SafeNumber(act.threshold, 1))
                        local lv = AT.SafeNumber(act.level, 0)
                        local isDone = (prog >= thresh)
                        if isDone then unlocked = unlocked + 1 end
                        local ilvl = isDone and GetRewardItemLevelForActivity(act) or 0
                        table.insert(bucket, {
                            id = AT.SafeNumber(act.id, 0),
                            index = AT.SafeNumber(act.index, #bucket + 1),
                            progress = prog,
                            threshold = thresh,
                            level = lv,
                            unlocked = isDone,
                            ilvl = ilvl,
                        })
                    end
                end
            end
            for _, arr in pairs(slots) do
                table.sort(arr, function(a, b) return (a.index or 0) < (b.index or 0) end)
            end
            v.slots = slots
            v.unlockedCount = unlocked
        end
    end

    -- 1B. Trading Post / Traveler's Log (L1)
    if C_PerksActivities and type(C_PerksActivities.GetPerksActivitiesInfo) == "function" then
        local info = AT.SafeCall(C_PerksActivities.GetPerksActivitiesInfo)
        if type(info) == "table" then
            local curPts = 0
            if type(info.activities) == "table" then
                for _, act in ipairs(info.activities) do
                    if type(act) == "table" and AT.SafeBool(act.completed) then
                        curPts = curPts + AT.SafeNumber(act.contributionAmount, 0)
                    end
                end
            end
            local maxPts = 1000
            if type(info.thresholds) == "table" then
                local hi = 0
                for _, th in ipairs(info.thresholds) do
                    local req = type(th) == "table" and AT.SafeNumber(th.requiredContributionAmount, 0) or 0
                    if req > hi then hi = req end
                end
                if hi > 0 then maxPts = hi end
            end
            v.perks = {
                points = math.min(maxPts, curPts),
                maxPoints = maxPts,
                monthKey = AT.MonthKey(),
            }
        end
    end

    -- 1C. Trader's Tender & Seasonal Capped Currencies (Crests / Valorstones) (L1)
    if C_CurrencyInfo and type(C_CurrencyInfo.GetCurrencyInfo) == "function" then
        local tender = AT.SafeCall(C_CurrencyInfo.GetCurrencyInfo, TRADER_TENDER_ID)
        if type(tender) == "table" then
            v.tender = AT.SafeNumber(tender.quantity, v.tender or 0)
        end
    end
    if C_CurrencyInfo and type(C_CurrencyInfo.GetCurrencyListSize) == "function" and type(C_CurrencyInfo.GetCurrencyListInfo) == "function" then
        local sz = AT.SafeNumber(AT.SafeCall(C_CurrencyInfo.GetCurrencyListSize), 0)
        local seasonal = {}
        for i = 1, math.min(sz, 120) do
            local ci = AT.SafeCall(C_CurrencyInfo.GetCurrencyListInfo, i)
            if type(ci) == "table" and not AT.SafeBool(ci.isHeader) then
                local maxQ = AT.SafeNumber(ci.maxQuantity, 0)
                local totalMax = AT.SafeNumber(ci.maxWeeklyQuantity, 0)
                local useTotal = AT.SafeBool(ci.useTotalEarnedForMaxQty) == true
                if useTotal or (totalMax > 0 and maxQ > 0) then
                    local name = AT.SafeString(ci.name, "")
                    if name ~= "" then
                        table.insert(seasonal, {
                            name = name,
                            quantity = AT.SafeNumber(ci.quantity, 0),
                            totalEarned = AT.SafeNumber(ci.totalEarned, 0),
                            maxQuantity = maxQ > 0 and maxQ or totalMax,
                        })
                    end
                end
            end
        end
        if #seasonal > 0 then
            v.currencies = seasonal
        end
    end

    -- 1D. Gold & Warband Bank Sync (L1)
    if type(GetMoney) == "function" then
        AT.char.gold.current = AT.SafeNumber(AT.SafeCall(GetMoney), AT.char.gold.current or 0)
    end
    if C_Bank and type(C_Bank.FetchDepositedMoney) == "function" and Enum and Enum.BankType and Enum.BankType.Account then
        local wbGold = AT.SafeNumber(AT.SafeCall(C_Bank.FetchDepositedMoney, Enum.BankType.Account), -1)
        if wbGold >= 0 and AT.root and AT.root.warband then
            AT.root.warband.bankGold = wbGold
            AT.root.warband.bankGoldUpdatedAt = AT.Now()
        end
    end
end

-- ============================================================================
-- 2. L2 Great Vault Objective Claim Logger & Scene-Attributed Cashflow
-- ============================================================================

local pendingVaultClaim = nil

function Vault.InstallHooks()
    if hookInstalled then return end
    hookInstalled = true

    -- Read-only post-hook on Great Vault ClaimReward (NEVER blocks hardware action)
    if type(hooksecurefunc) == "function" and C_WeeklyRewards and type(C_WeeklyRewards.ClaimReward) == "function" then
        pcall(hooksecurefunc, C_WeeklyRewards, "ClaimReward", function(rewardID)
            if not AT.char then return end
            pendingVaultClaim = {
                ts = AT.Now(),
                weekKey = AT.WeekKey(),
                rewardID = AT.SafeNumber(rewardID, 0),
                ilvlBefore = AT.char.meta.ilvl or 0,
                logged = false,
            }
            -- Fallback finalize after 2.5s if player chose Merit Tokens instead of an item
            if C_Timer and type(C_Timer.After) == "function" then
                C_Timer.After(2.5, function()
                    if pendingVaultClaim and not pendingVaultClaim.logged then
                        Vault.FinalizeClaim("token", L["功绩奖币"])
                    end
                end)
            end
        end)
    end

    -- Read-only post-hook on RepairAllItems to attribute repair gold cleanly
    if type(hooksecurefunc) == "function" and type(RepairAllItems) == "function" then
        pcall(hooksecurefunc, "RepairAllItems", function()
            AT.state.uiContext.repairTs = AT.Now()
        end)
    end
end

function Vault.OnLootMessage(msg)
    if not pendingVaultClaim or pendingVaultClaim.logged then return end
    if (AT.Now() - (pendingVaultClaim.ts or 0)) > 8 then
        pendingVaultClaim = nil
        return
    end
    msg = AT.SafeString(msg, "")
    local itemLink = msg:match("(|c%x+|Hitem:[^|]+|h%[[^%]]+%]|h|r)")
    if itemLink then
        Vault.FinalizeClaim("item", itemLink)
    end
end

function Vault.FinalizeClaim(rewardType, itemLabel)
    if not AT.char or not pendingVaultClaim or pendingVaultClaim.logged then return end
    pendingVaultClaim.logged = true
    AT.RefreshBasicMeta()

    local ilvlBefore = pendingVaultClaim.ilvlBefore or 0
    local ilvlAfter = AT.char.meta.ilvl or ilvlBefore
    local delta = math.max(0, ilvlAfter - ilvlBefore)
    local itemIlvl = 0
    if rewardType == "item" and C_Item and type(C_Item.GetDetailedItemLevelInfo) == "function" then
        itemIlvl = AT.SafeNumber(AT.SafeCall(C_Item.GetDetailedItemLevelInfo, itemLabel), 0)
    end

    local entry = {
        ts = AT.Now(),
        date = AT.DateKey(),
        weekKey = pendingVaultClaim.weekKey or AT.WeekKey(),
        rewardType = rewardType, -- "item" | "token"
        itemLink = itemLabel or "",
        itemIlvl = itemIlvl,
        ilvlBefore = ilvlBefore,
        ilvlAfter = ilvlAfter,
        ilvlDelta = delta,
        selfNote = "",
    }
    table.insert(AT.char.vault.claims, 1, entry)
    while #AT.char.vault.claims > 40 do
        table.remove(AT.char.vault.claims)
    end

    local photo = (rewardType == "item") and AT.TryAutoScreenshot("autoShotVault") or false
    local title = (rewardType == "item")
        and string.format("◆ 宏伟宝库领取：%s", itemLabel)
        or string.format("◆ 宏伟宝库领取：%s", itemLabel)
    local detail = (rewardType == "item")
        and string.format("宏伟宝库 %s · 实测装等 %d → %d (+%d)", entry.weekKey, ilvlBefore, ilvlAfter, delta)
        or string.format("宏伟宝库 %s · 未选装备（领奖币）", entry.weekKey)
    AT.AddTimeline("vault", title, detail, photo)
    if rewardType == "item" and AT.OutfitStudio and AT.OutfitStudio.MaybeAutoSnapshot then
        pcall(AT.OutfitStudio.MaybeAutoSnapshot, "宏伟宝库升级")
    end
    pendingVaultClaim = nil
    AT.ScheduleRefresh()
end

-- Scene-Attributed Cashflow Logging (PLAYER_MONEY)
function Vault.OnMoneyChanged()
    if not AT.char or type(GetMoney) ~= "function" then return end
    local cur = AT.SafeNumber(AT.SafeCall(GetMoney), 0)
    local prev = AT.state.lastMoney
    AT.state.lastMoney = cur
    AT.char.gold.current = cur

    if prev == nil or cur == prev then return end
    local delta = cur - prev
    AT.state.sessionGoldDelta = (AT.state.sessionGoldDelta or 0) + delta

    local g = AT.char.gold
    local wk = AT.WeekKey()
    if g.weekKey ~= wk then
        g.weekKey = wk
        g.weekDelta = 0
    end
    g.netDelta = (g.netDelta or 0) + delta
    g.weekDelta = (g.weekDelta or 0) + delta

    local ctx = AT.state.uiContext
    local now = AT.Now()
    local category, txLabel = "other", delta > 0 and "其他收入" or "其他支出"

    if delta > 0 then
        if ctx.auction or ctx.mail then
            g.income.auction = (g.income.auction or 0) + delta
            category, txLabel = "auction", ctx.auction and "拍卖行售出" or "邮件收取"
        elseif ctx.craftingOrder then
            g.income.craftingOrders = (g.income.craftingOrders or 0) + delta
            category, txLabel = "craftingOrders", "制造订单佣金"
        elseif (now - (ctx.questRewardTs or 0)) <= 4 then
            g.income.questWorld = (g.income.questWorld or 0) + delta
            category, txLabel = "questWorld", "任务与世界奖励"
        else
            g.income.other = (g.income.other or 0) + delta
        end
    else
        local absD = math.abs(delta)
        if (now - (ctx.repairTs or 0)) <= 4 then
            g.expense.repairConsumables = (g.expense.repairConsumables or 0) + absD
            category, txLabel = "repairConsumables", "装备修理"
        elseif ctx.craftingOrder or ctx.auction then
            g.expense.craftBuy = (g.expense.craftBuy or 0) + absD
            category, txLabel = "craftBuy", ctx.craftingOrder and "制造代工下单" or "拍卖行采购"
        elseif ctx.merchant then
            g.expense.repairConsumables = (g.expense.repairConsumables or 0) + absD
            category, txLabel = "repairConsumables", "商人补给与消耗"
        else
            g.expense.other = (g.expense.other or 0) + absD
        end
    end

    -- Record individual transaction & daily net for Level-2 Cashflow Ledger
    g.txLog = g.txLog or {}
    table.insert(g.txLog, 1, {
        ts = now,
        date = AT.DateKey(now),
        delta = delta,
        category = category,
        label = txLabel,
    })
    while #g.txLog > 120 do table.remove(g.txLog) end

    g.dailyNet = g.dailyNet or {}
    local dk = AT.DateKey(now)
    g.dailyNet[dk] = (g.dailyNet[dk] or 0) + delta

    AT.ScheduleHUDRefresh()
end

-- ============================================================================
-- 3. L3 Deterministic Algorithms (Objective Vault Stats & Gold Burn Rate)
-- ============================================================================

function Vault.GetVaultStats(char)
    char = char or AT.char
    local claims = (char and char.vault and char.vault.claims) or {}
    local total = #claims
    local itemWeeks, tokenWeeks, sumDelta = 0, 0, 0
    for _, c in ipairs(claims) do
        if c.rewardType == "item" then
            itemWeeks = itemWeeks + 1
            sumDelta = sumDelta + (c.ilvlDelta or 0)
        else
            tokenWeeks = tokenWeeks + 1
        end
    end
    local pickRate = total > 0 and (itemWeeks / total * 100) or 0
    local avgDelta = itemWeeks > 0 and (sumDelta / itemWeeks) or 0
    return {
        totalWeeks = total,
        itemWeeks = itemWeeks,
        tokenWeeks = tokenWeeks,
        pickRate = pickRate,
        avgIlvlDelta = avgDelta,
    }
end

function Vault.GetCashflowStats(char)
    char = char or AT.char
    local g = (char and char.gold) or {}
    local inc = g.income or {}
    local exp = g.expense or {}
    local totalIncome = (inc.auction or 0) + (inc.craftingOrders or 0) + (inc.questWorld or 0) + (inc.other or 0)
    local totalExpense = (exp.repairConsumables or 0) + (exp.craftBuy or 0) + (exp.other or 0)
    local net = totalIncome - totalExpense
    local savingsRate = totalIncome > 0 and math.max(0, (net / totalIncome) * 100) or 0

    local instHours = (g.instancedSeconds or 0) / 3600
    local burnRateCopperPerHour = nil
    if (g.instancedSeconds or 0) >= 600 and (exp.repairConsumables or 0) > 0 then
        burnRateCopperPerHour = math.floor((exp.repairConsumables or 0) / math.max(0.17, instHours))
    end
    return {
        totalIncome = totalIncome,
        totalExpense = totalExpense,
        net = net,
        savingsRate = savingsRate,
        burnRateCopperPerHour = burnRateCopperPerHour,
        instancedHours = instHours,
    }
end

function Vault.GetTrackCounts(char)
    char = char or AT.char
    local slots = (char and char.vault and char.vault.slots) or {}
    local function countTrack(arr)
        local n = 0
        for _, sl in ipairs(arr or {}) do
            if sl.unlocked then n = n + 1 end
        end
        return n
    end
    return countTrack(slots.raid), countTrack(slots.mplus), countTrack(slots.world)
end

-- ============================================================================
-- 4. Level-2 Drilldowns: Trading Post Tasks, Cashflow Tx Ledger & Vault Notes
-- ============================================================================

function Vault.GetTradingPostTasks()
    local todo, done = {}, {}
    local curPts, maxPts = 0, 1000
    if C_PerksActivities and type(C_PerksActivities.GetPerksActivitiesInfo) == "function" then
        local info = AT.SafeCall(C_PerksActivities.GetPerksActivitiesInfo)
        if type(info) == "table" then
            if type(info.thresholds) == "table" then
                for _, th in ipairs(info.thresholds) do
                    local req = type(th) == "table" and AT.SafeNumber(th.requiredContributionAmount, 0) or 0
                    if req > maxPts then maxPts = req end
                end
            end
            for _, act in ipairs(info.activities or {}) do
                if type(act) == "table" then
                    local pts = AT.SafeNumber(act.contributionAmount, 0)
                    local completed = AT.SafeBool(act.completed) == true
                    if completed then curPts = curPts + pts end
                    local rec = {
                        id = AT.SafeNumber(act.ID, 0),
                        name = AT.SafeString(act.activityName, "商栈活动"),
                        desc = AT.SafeString(act.description, ""),
                        points = pts,
                        completed = completed,
                        tracked = AT.SafeBool(act.tracked) == true,
                    }
                    if completed then
                        table.insert(done, rec)
                    elseif pts > 0 then
                        table.insert(todo, rec)
                    end
                end
            end
        end
    end
    table.sort(todo, function(a, b)
        if a.points ~= b.points then return a.points > b.points end
        return (a.name or "") < (b.name or "")
    end)
    return {
        points = math.min(maxPts, curPts),
        maxPoints = maxPts,
        remaining = math.max(0, maxPts - curPts),
        todo = todo,
        done = done,
    }
end

function Vault.GetTransactions(char, mode)
    char = char or AT.char
    local list = (char and char.gold and char.gold.txLog) or {}
    local out = {}
    for _, tx in ipairs(list) do
        if mode == "income" then
            if (tx.delta or 0) > 0 then table.insert(out, tx) end
        elseif mode == "expense" then
            if (tx.delta or 0) < 0 then table.insert(out, tx) end
        else
            table.insert(out, tx)
        end
    end
    return out
end

function Vault.GetTopSingleTransactions(char, isIncome, limit)
    char = char or AT.char
    limit = limit or 5
    local list = Vault.GetTransactions(char, isIncome and "income" or "expense")
    table.sort(list, function(a, b)
        return math.abs(a.delta or 0) > math.abs(b.delta or 0)
    end)
    while #list > limit do table.remove(list) end
    return list
end

function Vault.GetDailyNetSeries(char)
    char = char or AT.char
    local daily = (char and char.gold and char.gold.dailyNet) or {}
    local keys = {}
    for k in pairs(daily) do table.insert(keys, k) end
    table.sort(keys)
    local items = {}
    local startIdx = math.max(1, #keys - 7)
    for i = startIdx, #keys do
        local dk = keys[i]
        local copper = daily[dk] or 0
        local goldAbs = math.floor(math.abs(copper) / 10000)
        table.insert(items, {
            label = dk:sub(6), -- MM-DD
            value = math.max(1, goldAbs),
            accent = copper >= 0 and "green" or "red",
            tooltipTitle = dk,
            tooltipLines = { "当日净收支：" .. AT.FormatSignedGoldCompact(copper) },
        })
    end
    return items
end

function Vault.SetClaimNote(char, claimIdx, noteText)
    char = char or AT.char
    if not char or not char.vault or not char.vault.claims then return false end
    local cl = char.vault.claims[claimIdx]
    if not cl then return false end
    cl.selfNote = AT.SafeString(noteText, ""):gsub("^%s+", ""):gsub("%s+$", "")
    AT.ScheduleRefresh()
    return true
end
