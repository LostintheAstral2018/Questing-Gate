-- Questing Gate 2.0.8 (Week 23): auto-equip better gear (optional, off until
-- you turn it on). When a NEW item lands in your bags and it is an upgrade by
-- the same measure the reward picker uses (your class and talent tree's stat
-- weights), Questing Gate puts it on and tells you, with /qg undo to swap
-- back. It never acts in combat (it waits), never while dead, never touches
-- an item you have worn before (so taking something off is respected), never
-- binds a bind-on-equip item unless you allow it (and even then the game's
-- own "this will bind" question is yours to answer), and only swaps a weapon
-- for the same kind you already hold.
local _, QG = ...
local AE = {}
QG.AutoEquip = AE

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end
local function on() return QG:Get("autoEquip") and true or false end
local function inCombat() return InCombatLockdown and InCombatLockdown() and true or false end
local function dead() return UnitIsDeadOrGhost and QG.SV(UnitIsDeadOrGhost("player")) and true or false end

local NBAGS = 4
local known = nil        -- [link] = count in bags at the last look
local worn = {}          -- [itemID] = true: you have worn it (we never put it back on for you)
local pending = {}       -- links waiting for combat to end
local lastSwap = nil     -- { new, old, slot }
local awaitingInfo, attempt = {}, nil
local queueScan
local function restoreWorn()
    local c = rawget(_G, "QuestingGateCharDB")
    if type(c) ~= "table" then return end
    c.autoEquipWorn = type(c.autoEquipWorn) == "table" and c.autoEquipWorn or {}
    worn = c.autoEquipWorn
end
AE._state = function() return { known = known, worn = worn, pending = pending, lastSwap = lastSwap } end

local function itemID(link)
    if type(link) ~= "string" then return nil end
    return tonumber(link:match("item:(%d+)"))
end

local function numSlots(bag)
    local f = (C_Container and C_Container.GetContainerNumSlots) or rawget(_G, "GetContainerNumSlots")
    if not f then return 0 end
    local ok, n = pcall(f, bag)
    return (ok and tonumber(plain(n))) or 0
end
local function bagLink(bag, slot)
    local f = (C_Container and C_Container.GetContainerItemLink) or rawget(_G, "GetContainerItemLink")
    if not f then return nil end
    local ok, l = pcall(f, bag, slot)
    l = ok and plain(l) or nil
    return type(l) == "string" and l or nil
end
local function wornLink(slot)
    local f = rawget(_G, "GetInventoryItemLink")
    if not f then return nil end
    local ok, l = pcall(f, "player", slot)
    l = ok and plain(l) or nil
    return type(l) == "string" and l or nil
end

local function bagCounts()
    local t, where = {}, {}
    for bag = 0, NBAGS do
        for slot = 1, numSlots(bag) do
            local l = bagLink(bag, slot)
            if l then t[l] = (t[l] or 0) + 1; where[l] = where[l] or { bag, slot } end
        end
    end
    return t, where
end

local function noteWorn()
    restoreWorn()
    for slot = 1, 19 do
        local id = itemID(wornLink(slot))
        if id then worn[id] = true end
    end
end

local function info(link)
    local fn = (C_Item and C_Item.GetItemInfo) or rawget(_G, "GetItemInfo")
    if not fn then return nil end
    local ok, name, _, quality, ilvl, minLevel, _, _, _, equipLoc, _, _, classID, subID, bindType = pcall(fn, link)
    if not ok or not plain(name) then return nil end
    local sfn = (C_Item and C_Item.GetItemStats) or rawget(_G, "GetItemStats")
    local stats
    if sfn then local ok2, st = pcall(sfn, link); if ok2 and type(st) == "table" then stats = st end end
    return { name = plain(name), ilvl = tonumber(plain(ilvl)) or 0, equipLoc = plain(equipLoc), classID = tonumber(plain(classID)),
             subID = tonumber(plain(subID)), bindType = tonumber(plain(bindType)) or 0, stats = stats, quality = tonumber(plain(quality)) }
end

local function usable(link)
    local f = (C_Item and C_Item.IsUsableItem) or rawget(_G, "IsUsableItem")
    if not f then return true end
    local ok, u = pcall(f, link)
    if not ok then return false end
    u = plain(u)
    return u and true or false
end

local function equippable(link)
    local f = (C_Item and C_Item.IsEquippableItem) or rawget(_G, "IsEquippableItem")
    if not f then return true end
    local ok, e = pcall(f, link)
    return ok and plain(e) and true or false
end

local function bound(bag, slot)
    if not (C_Item and C_Item.IsBound and ItemLocation and ItemLocation.CreateFromBagAndSlot) then return nil end
    local ok, loc = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
    if not ok or not loc then return nil end
    local ok2, b = pcall(C_Item.IsBound, loc)
    if not ok2 then return nil end
    b = plain(b)
    if b == nil then return nil end
    return b and true or false
end

-- Armour you can wear: your type for body slots; cloaks, jewellery and
-- trinkets for anyone. Shields only when you already carry one.
local ANY_ARMOUR = { INVTYPE_CLOAK = true, INVTYPE_NECK = true, INVTYPE_FINGER = true, INVTYPE_TRINKET = true, INVTYPE_HOLDABLE = true }

-- Is this (new) item an upgrade, and for which slot? Returns slot, why, oldLink
-- or nil, reason.
function AE.Check(link, bag, slot)
    if type(link) ~= "string" then return nil, "no item" end
    restoreWorn()
    local id = itemID(link)
    if id and worn[id] then return nil, "you have worn it before" end
    local it = info(link)
    if not it then return nil, "not known yet" end
    local slots = QG.REWARD_SLOTS and QG.REWARD_SLOTS[it.equipLoc or ""]
    if not slots then return nil, "not gear you wear" end
    if not equippable(link) or not usable(link) then return nil, "you can't use it" end
    if it.bindType == 2 and bag and bound(bag, slot) ~= true and not QG:Get("autoEquipBoE") then
        return nil, "binds when equipped"
    end
    local G = QG.GearProfile and QG.GearProfile() or { W = {} }
    local W = G.W
    if it.classID == 4 and not ANY_ARMOUR[it.equipLoc] then
        if it.subID == 6 then
            local cur = wornLink(17); local ci = cur and info(cur)
            if not (ci and ci.classID == 4 and ci.subID == 6) then return nil, "you don't carry a shield" end
        elseif it.subID and it.subID >= 1 and it.subID <= 4 and it.subID ~= G.wantArmor then
            return nil, "not your armour type"
        end
    end
    local mine = QG.GearStatScore and QG.GearStatScore(it.stats, W) or 0
    local best, bestOld, bestWhy, bestGap = nil, nil, nil, nil
    for _, s in ipairs(slots) do
        local cur = wornLink(s)
        if it.classID == 2 or it.equipLoc == "INVTYPE_RANGED" or it.equipLoc == "INVTYPE_RANGEDRIGHT" or it.equipLoc == "INVTYPE_THROWN" then
            -- weapons: only the same kind you already hold in that hand
            local ci = cur and info(cur)
            if ci and ci.equipLoc == it.equipLoc and ci.subID == it.subID and ci.classID == it.classID then
                local theirs = QG.GearStatScore and QG.GearStatScore(ci.stats, W) or 0
                if (mine > 0 or theirs > 0) and mine > theirs then
                    local gap = mine - theirs
                    if not bestGap or gap > bestGap then best, bestOld, bestWhy, bestGap = s, cur, "better stats for you", gap end
                elseif mine == 0 and theirs == 0 and it.ilvl > ci.ilvl then
                    local gap = (it.ilvl - ci.ilvl) / 1000
                    if not bestGap or gap > bestGap then best, bestOld, bestWhy, bestGap = s, cur, "a higher item level", gap end
                end
            end
        elseif not cur then
            best, bestOld, bestWhy, bestGap = s, nil, "an empty slot", math.huge
        else
            local ci = info(cur)
            if not ci then return nil, "your gear is not known yet" end
            local theirs = QG.GearStatScore and QG.GearStatScore(ci.stats, W) or 0
            local gap
            if (mine > 0 or theirs > 0) and mine > theirs then gap = mine - theirs
            elseif mine == 0 and theirs == 0 and it.ilvl > ci.ilvl then gap = (it.ilvl - ci.ilvl) / 1000 end
            if gap and (not bestGap or gap > bestGap) then
                best, bestOld, bestWhy, bestGap = s, cur, (mine > 0 or theirs > 0) and "better stats for you" or "a higher item level", gap
            end
        end
    end
    if not best then return nil, "not an upgrade" end
    return best, bestWhy, bestOld
end

local function equip(link, slot)
    local f = (C_Item and C_Item.EquipItemByName) or rawget(_G, "EquipItemByName")
    if not f then return false end
    return pcall(f, link, slot) and true or false
end

local function say(msg) QG:Print(msg) end

-- A successful call only requests a swap. Confirm the actual inventory first.
local function confirmAttempt()
    local a = attempt
    if not a or itemID(wornLink(a.slot)) ~= itemID(a.new) then return false end
    attempt = nil
    noteWorn()
    if a.undo then
        lastSwap = nil
        say("put " .. a.new .. " back on.")
    else
        lastSwap = { new = a.new, old = a.old, slot = a.slot }
        say("put on " .. a.new .. " (" .. a.why .. ")" .. (a.old and (", in place of " .. a.old) or "") .. ". Type /qg undo to swap back.")
    end
    return true
end
local function requestEquip(a)
    attempt = a
    if not equip(a.new, a.slot) then attempt = nil; return false end
    if confirmAttempt() or (attempt ~= a and itemID(wornLink(a.slot)) == itemID(a.new)) then return true end
    -- Keep the record briefly for asynchronous equipment events and bind dialogs.
    -- Expiry never reports success and never retries a rejected request automatically.
    if QG.SafeAfter then QG.SafeAfter(5, function()
        if attempt ~= a then return end
        if not confirmAttempt() then attempt = nil end
        if queueScan then queueScan() end
    end) end
    return false
end

function AE.TryEquip(link, bag, slot)
    if not on() then return false end
    if inCombat() then pending[link] = true; return false end
    if dead() then return false end
    if attempt then pending[link] = true; return false end
    local s, why, old = AE.Check(link, bag, slot)
    if not s then
        if why == "not known yet" or why == "your gear is not known yet" then awaitingInfo[link] = true else awaitingInfo[link] = nil end
        return false
    end
    awaitingInfo[link] = nil
    return requestEquip({ new = link, old = old, slot = s, why = why })
end

-- Look for new items in your bags (ones whose count went up).
function AE.Scan()
    local now, where = bagCounts()
    if not known then known = now; noteWorn(); return 0 end
    local n = 0
    for l, c in pairs(now) do
        if c > (known[l] or 0) or awaitingInfo[l] or pending[l] then
            pending[l] = nil
            local w = where[l]
            if AE.TryEquip(l, w and w[1], w and w[2]) then n = n + 1 end
        end
    end
    for l in pairs(awaitingInfo) do if not now[l] then awaitingInfo[l] = nil end end
    for l in pairs(pending) do if not now[l] then pending[l] = nil end end
    known = bagCounts()
    return n
end

function AE.Undo()
    if not lastSwap then say("nothing to undo: Questing Gate hasn't put anything on for you this session.") return false end
    if inCombat() then say("after the fight: gear can't be changed in combat.") return false end
    if attempt then say("wait for the current equipment change to finish."); return false end
    local L = lastSwap
    if itemID(wornLink(L.slot)) ~= itemID(L.new) then
        lastSwap = nil
        say("that slot changed since the last swap; nothing was changed.")
        return false
    end
    if not L.old then
        say("that slot was empty before. Take " .. L.new .. " off in your character window if you don't want it.")
        lastSwap = nil
        return false
    end
    local ok = requestEquip({new = L.old, old = L.new, slot = L.slot, undo = true})
    if ok then known = bagCounts(); return true end
    if not attempt then say("couldn't put " .. L.old .. " back on.") end
    return false
end

local scanQueued = false
queueScan = function()
    if scanQueued then return end
    scanQueued = true
    local function run() scanQueued = false; if on() or not known then AE.Scan() end end
    if QG.SafeAfter then QG.SafeAfter(0.5, run) else run() end
end

QG:RegisterEvent("PLAYER_ENTERING_WORLD", function() known = nil; pending = {}; awaitingInfo = {}; attempt = nil; lastSwap = nil; noteWorn(); queueScan() end)
QG:RegisterEvent("BAG_UPDATE_DELAYED", function() queueScan() end)
QG:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function()
    confirmAttempt(); noteWorn()
    if not attempt and next(pending) then queueScan() end
end)
QG:RegisterEvent("GET_ITEM_INFO_RECEIVED", function()
    if on() and next(awaitingInfo) then queueScan() end
end)
QG:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if not next(pending) then return end
    local list = {}
    for l in pairs(pending) do list[#list + 1] = l end
    pending = {}
    local _, where = bagCounts()
    for _, l in ipairs(list) do
        local w = where[l]
        if w then AE.TryEquip(l, w[1], w[2]) end
    end
    known = bagCounts()
end)
QG:On("SETTING_CHANGED", function(key)
    if key == "autoEquip" or key == "*" then known = bagCounts(); noteWorn() end
end)

function AE._reset() known = nil; worn = {}; restoreWorn(); pending = {}; awaitingInfo = {}; attempt = nil; lastSwap = nil; scanQueued = false end
