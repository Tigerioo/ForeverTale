-- luajit -joff scripts/test_retail_currency.lua [extracted AddOns directory]
local source = arg[1] and (arg[1] .. "/ForeverTale") or "addon/ForeverTale-Retail"
local AT, queue = {}, {}
time, date = os.time, os.date
C_Timer = { After = function(_, fn) queue[#queue + 1] = fn end }
local function tick()
    local batch = queue
    queue = {}
    for _, fn in ipairs(batch) do fn() end
end
local function drain(check)
    for _ = 1, 100 do
        if #queue == 0 then return end
        tick()
        check()
    end
    error("currency scan did not settle")
end

local size, quantity, queries = 200, 1, 0
C_CurrencyInfo = {
    GetCurrencyInfo = function() return { quantity = quantity } end,
    GetCurrencyListSize = function() return size end,
    GetCurrencyListInfo = function(i)
        queries = queries + 1
        return { name = "C" .. i, isHeader = i == 1, quantity = quantity,
                 maxQuantity = 500, maxWeeklyQuantity = 100, quantityEarnedThisWeek = 67,
                 useTotalEarnedForMaxQty = i == 200, totalEarned = 430 }
    end,
}
C_WeeklyRewards = { GetActivities = function() return {{type = 1, progress = 3, threshold = 2}} end }
function GetMoney() return 12345 end
for _, name in ipairs({"Core/Core", "Systems/VaultAndGold"}) do
    assert(loadfile(source .. "/" .. name .. ".lua"))("ForeverTale", AT)
end
local old = {{name = "cached"}}
AT.char = {vault = {currencies = old}, gold = {}}
local vault = AT.char.vault
AT.Vault.RefreshL1()
assert(vault.unlockedCount == 1 and AT.char.gold.current == 12345 and vault.tender == 1)
assert(queries == 0 and vault.currencies == old)
tick()
assert(queries > 0 and queries < 120 and vault.currencies == old)

-- Simulate multiple updates with a different quantity halfway through the scan.
for n = 2, 20 do
    quantity = n
    AT.Vault.RefreshL1()
end
drain(function()
    if vault.currencies == old then return end
    assert(#vault.currencies == 199, "partial snapshot or missing cap")
    for i, row in ipairs(vault.currencies) do
        assert(row.name == "C" .. (i+1) and row.quantity == 20, "stale or mixed values")
    end
end)
assert(vault.currencies ~= old and queries <= 240, "updates lost or not coalesced")
assert(vault.currencies[1].progress == 67 and vault.currencies[1].maxQuantity == 100)
assert(vault.currencies[199].progress == 430 and vault.currencies[199].maxQuantity == 500)
local saved = vault.currencies
local read = C_CurrencyInfo.GetCurrencyListInfo
C_CurrencyInfo.GetCurrencyListInfo = function(i) if i ~= 135 then return read(i) end end
C_WeeklyRewards.GetActivities = function() return {} end
AT.Vault.RefreshL1()
drain(function() assert(vault.currencies == saved) end)
assert(vault.unlockedCount == 1)
C_CurrencyInfo.GetCurrencyListInfo = read
for _, n in ipairs({0, 1}) do -- empty and header-only lists
    size = n
    AT.Vault.RefreshL1()
    drain(function() assert(vault.currencies == saved) end)
end
print("[PASS] Retail currencies are batched, coalesced and published atomically")
