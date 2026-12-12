-- Questing Gate - Vendor (1.2.0): sell junk, repair, skip vendor confirmations.
-- Every call is guarded so it works on the WoW Forever client (Interface 16001) with
-- either C_Container or the legacy bag API, and with or without guild-bank repair.
local _, QG = ...

local merchantOpen = false
local merchantVisit = 0
local function paused() return QG:Get("shiftPause") and IsShiftKeyDown and IsShiftKeyDown() end

-- money text: the game's coin icons when available, else "1g 2s 3c"
local function money(c)
    c = math.floor(c or 0)
    if GetCoinTextureString then return GetCoinTextureString(c) end
    local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local t = {}
    if g > 0 then t[#t + 1] = g .. "g" end
    if s > 0 then t[#t + 1] = s .. "s" end
    if k > 0 or #t == 0 then t[#t + 1] = k .. "c" end
    return table.concat(t, " ")
end
QG.MoneyText = money

-- bag API (C_Container first, legacy globals second)
local function numSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
    if GetContainerNumSlots then return GetContainerNumSlots(bag) or 0 end
    return 0
end
local function slotInfo(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local i = C_Container.GetContainerItemInfo(bag, slot)
        if i then return i.itemID, i.stackCount or 1, i.quality, i.hasNoValue, i.isLocked, i.hyperlink end
        return nil
    end
    if GetContainerItemInfo then
        local _, count, locked, quality, _, _, link, _, noValue, id = GetContainerItemInfo(bag, slot)
        if id or link then return id, count or 1, quality, noValue, locked, link end
    end
    return nil
end
local function useSlot(bag, slot)
    if C_Container and C_Container.UseContainerItem then C_Container.UseContainerItem(bag, slot)
    elseif UseContainerItem then UseContainerItem(bag, slot) end
end
local function itemQualityPrice(id, link)
    local getInfo = GetItemInfo or (C_Item and C_Item.GetItemInfo)
    if not getInfo then return nil, nil end
    local _, _, q, _, _, _, _, _, _, _, price = getInfo(id or link)
    return q, price
end

local POOR = (Enum and Enum.ItemQuality and Enum.ItemQuality.Poor) or 0
local LAST_BAG = (NUM_BAG_SLOTS or 4)

-- Revalidate the current slot at the instant of sale; a queued slot is not an item identity.
local function sellable(bag, slot, expected)
    local id, count, quality, noValue, locked, link = slotInfo(bag, slot)
    if not id or (expected and (id ~= expected.id or (expected.link and link ~= expected.link))) then return nil end
    local q, price = itemQualityPrice(id, link)
    if quality == nil or quality < 0 then quality = q end
    local except = QuestingGateCharDB and QuestingGateCharDB.sellJunkExcept
    if except and except[id] then return nil end
    local junk = quality == POOR
    if QG.Junk and QG.Junk.IsJunk then junk = QG.Junk.IsJunk(id, quality) and true or false end
    if not junk or noValue or locked or (price or 0) <= 0 then return nil end
    return { bag = bag, slot = slot, id = id, link = link, value = price * (count or 1) }
end
local function findJunk()
    local out = {}
    for bag = 0, LAST_BAG do
        for slot = 1, numSlots(bag) do
            local e = sellable(bag, slot)
            if e then out[#out + 1] = e end
        end
    end
    return out
end
QG.FindJunk = findJunk

local function ownRepair(cost)
    if (GetMoney and GetMoney() or 0) >= cost then
        RepairAllItems()
        QG:Print("repaired your gear for " .. money(cost) .. ".")
    else
        QG:Print("not enough gold to repair (" .. money(cost) .. " needed).")
    end
end

local function repair(visit)
    if visit ~= merchantVisit or paused() or not QG:Get("vendorRepair") or not merchantOpen then return end
    if not (CanMerchantRepair and CanMerchantRepair()) or not GetRepairAllCost or not RepairAllItems then return end
    local cost, can = GetRepairAllCost()
    if not can or not cost or cost <= 0 then return end
    -- guild funds first (only where the client has guild-bank repairs and you may use them)
    if QG:Get("vendorRepairGuild") and IsInGuild and IsInGuild() and CanGuildBankRepair and CanGuildBankRepair() then
        local limit = GetGuildBankWithdrawMoney and GetGuildBankWithdrawMoney() or 0
        if limit == -1 or limit >= cost then
            RepairAllItems(true)
            local function check()
                if visit ~= merchantVisit or not merchantOpen or paused() or not QG:Get("vendorRepair") then return end
                local left = GetRepairAllCost()
                if left and left > 0 then ownRepair(left)          -- guild bank couldn't cover it
                else QG:Print("repaired your gear for " .. money(cost) .. " (guild funds).") end
            end
            if C_Timer and C_Timer.After then C_Timer.After(0.6, check) else check() end
            return
        end
    end
    ownRepair(cost)
end

-- sells in small batches (the server drops rapid-fire sells), then repairs
local function sellJunk(done, visit)
    local list = findJunk()
    if #list == 0 then return done() end
    local total, n, i = 0, 0, 1
    local function batch()
        if visit ~= merchantVisit or not merchantOpen or paused() or not QG:Get("vendorSellJunk") then return end
        for _ = 1, 10 do
            local e = list[i]
            if not e then break end
            i = i + 1
            local current = sellable(e.bag, e.slot, e)
            if current then useSlot(current.bag, current.slot); total = total + current.value; n = n + 1 end
        end
        if list[i] and C_Timer and C_Timer.After then
            C_Timer.After(0.25, batch)
        else
            if n > 0 then QG:Print("requested sale of " .. n .. " junk item" .. (n == 1 and "" or "s") .. " (listed value " .. money(total) .. ").") end
            done()
        end
    end
    batch()
end

QG:RegisterEvent("MERCHANT_SHOW", function()
    merchantVisit = merchantVisit + 1
    local visit = merchantVisit
    merchantOpen = true
    if paused() then return end
    local function after()
        local function run() repair(visit) end
        if C_Timer and C_Timer.After then C_Timer.After(0.3, run) else run() end
    end
    if QG:Get("vendorSellJunk") then sellJunk(after, visit) else after() end
end)
QG:RegisterEvent("MERCHANT_CLOSED", function() merchantOpen = false; merchantVisit = merchantVisit + 1 end)

-- Vendor confirmation pop-ups that only ask "are you sure?" about something you just
-- clicked at the vendor. Expensive-purchase warnings stay (a misclick guard).
QG.VENDOR_POPUPS = {
    CONFIRM_MERCHANT_TRADE_TIMER_REMOVAL = true,   -- selling an item still tradeable with your group
    CONFIRM_PURCHASE_NONREFUNDABLE_ITEM = true,    -- "this purchase can't be refunded"
    CONFIRM_PURCHASE_TOKEN_ITEM = true,            -- buying with tokens / currency
    CONFIRM_REFUND_TOKEN_ITEM = true,              -- selling back a refundable purchase
    CONFIRM_REFUND_MAX_HONOR = true, CONFIRM_REFUND_MAX_ARENA_POINTS = true, CONFIRM_REFUND_MAX_HONOR_AND_ARENA = true,
}
local function confirmVisible(which)
    if not StaticPopup_FindVisible then return end
    local dlg = StaticPopup_FindVisible(which)
    if not dlg then return end
    local b = dlg.button1 or (dlg.GetName and _G[dlg:GetName() .. "Button1"])
    if b and b.Click and (not b.IsEnabled or b:IsEnabled()) then b:Click() end
end
if hooksecurefunc and StaticPopup_Show then
    hooksecurefunc("StaticPopup_Show", function(which)
        if not merchantOpen or not QG:Get("vendorSkipConfirm") or not QG.VENDOR_POPUPS[which] then return end
        local ok, err = pcall(confirmVisible, which)
        -- Silent: record once, never re-throw (that spammed "Lua Taint").
        if not ok and QG.RecordDebugError then QG.RecordDebugError(err, "", "vendor") end
    end)
end
