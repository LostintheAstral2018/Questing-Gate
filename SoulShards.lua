-- Questing Gate - Soul-shard cap (2.0.0). Warlocks only.
-- When you carry more soul shards than your chosen limit (default 20),
-- one gentle chat note and a gold tracker line say so. Optional: a
-- "delete extra shards" action that only runs when you press it AND
-- confirm the dialog. Nothing is ever deleted automatically. Hidden
-- entirely for every other class.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local SS = {}
QG.SoulShards = SS

SS.ITEM = 6265            -- Soul Shard
SS.deleted = 0            -- this session (for tests and the readout)

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end

function SS.IsWarlock()
    if not UnitClass then return false end
    local ok, _, file = QG.SV(pcall(UnitClass, "player"))
    file = ok and plain(file)
    return file == "WARLOCK"
end

function SS.Limit()
    local n = math.floor(tonumber(QG:Get("soulShardMax")) or 20)
    if n < 1 then n = 1 end
    return n
end

function SS.Count()
    local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not fn then return 0 end
    local ok, n = pcall(fn, SS.ITEM)
    return (ok and tonumber(plain(n))) or 0
end

function SS.Extra() return math.max(0, SS.Count() - SS.Limit()) end
function SS.On() return SS.IsWarlock() and QG:Get("soulShardCap") and true or false end

local function cdb()
    local c = rawget(_G, "QuestingGateCharDB")
    if type(c) ~= "table" then return {} end
    c.soulShards = type(c.soulShards) == "table" and c.soulShards or {}
    return c.soulShards
end

-- Tracker line while over the limit (right-click hides it until the count changes).
function SS.TrackerLine()
    if not SS.On() then return nil end
    local n, lim = SS.Count(), SS.Limit()
    if n <= lim then return nil end
    if cdb().hiddenAt == n then return nil end
    return "Soul shards: " .. n .. " (your limit is " .. lim .. ")"
end

function SS.Dismiss()
    cdb().hiddenAt = SS.Count()
    if QG.RefreshTracker then QG:RefreshTracker() end
end

-- One chat note each time you go over the limit.
function SS.Check()
    if not SS.On() then return false end
    local d = cdb()
    local n, lim = SS.Count(), SS.Limit()
    local said = false
    if n > lim then
        if not d.warned then
            d.warned = true
            QG:Print("you have " .. n .. " soul shards (your limit is " .. lim .. "). "
                .. (QG:Get("soulShardDelete") and "Click the tracker line or type /qg shards to delete the extra ones." or "You can delete a few, or raise the limit in Settings."))
            said = true
        end
    else
        d.warned = nil
        d.hiddenAt = nil
    end
    if QG.RefreshTracker then QG:RefreshTracker() end
    return said
end

------------------------------------------------------------------------
-- Delete extra shards: button press + confirmation only.
------------------------------------------------------------------------
local function slots()
    local out = {}
    local nb = tonumber(rawget(_G, "NUM_BAG_SLOTS")) or 4
    for bag = nb, 0, -1 do
        local n = 0
        if C_Container and C_Container.GetContainerNumSlots then
            local ok, v = pcall(C_Container.GetContainerNumSlots, bag); n = ok and tonumber(plain(v)) or 0
        elseif GetContainerNumSlots then
            local ok, v = pcall(GetContainerNumSlots, bag); n = ok and tonumber(plain(v)) or 0
        end
        for slot = n, 1, -1 do
            local id
            if C_Container and C_Container.GetContainerItemID then
                local ok, v = pcall(C_Container.GetContainerItemID, bag, slot); id = ok and tonumber(plain(v))
            elseif GetContainerItemID then
                local ok, v = pcall(GetContainerItemID, bag, slot); id = ok and tonumber(plain(v))
            end
            if id == SS.ITEM then out[#out + 1] = { bag, slot } end
        end
    end
    return out
end

local function slotState(bag, slot)
    local f = (C_Container and C_Container.GetContainerItemInfo) or GetContainerItemInfo
    if not f then return nil end
    if C_Container and C_Container.GetContainerItemInfo then
        local ok, v = pcall(f, bag, slot)
        if ok and type(v) == "table" then return tonumber(plain(v.itemID)), tonumber(plain(v.stackCount)), plain(v.isLocked) end
    else
        local ok, _, count, locked, _, _, _, link, _, _, id = pcall(f, bag, slot)
        if ok then return tonumber(plain(id)) or (type(plain(link)) == "string" and tonumber(link:match("item:(%d+)"))), tonumber(plain(count)), plain(locked) end
    end
end

local function cursorBusy()
    if CursorHasItem then
        local ok, v = pcall(CursorHasItem)
        if ok and plain(v) then return true end
    end
    return false
end

-- Called only from the confirmation dialog's Accept button.
function SS.DeleteExtra()
    if not (SS.IsWarlock() and QG:Get("soulShardDelete")) then return 0 end
    if InCombatLockdown and InCombatLockdown() then
        QG:Print("not in combat; try again after the fight.")
        return 0
    end
    if cursorBusy() then
        QG:Print("put down the item on your cursor first.")
        return 0
    end
    local extra = SS.Extra()
    if extra <= 0 then return 0 end
    local pick = (C_Container and C_Container.PickupContainerItem) or PickupContainerItem
    if not (pick and DeleteCursorItem and GetCursorInfo and CursorHasItem) then return 0 end
    local done = 0
    for _, s in ipairs(slots()) do
        if done >= extra or cursorBusy() then break end
        local id, count, locked = slotState(s[1], s[2])
        -- Never remove more than the confirmed excess, even on a stacking client.
        if id == SS.ITEM and count and count > 0 and not locked and count <= extra - done then
            local ok = pcall(pick, s[1], s[2])
            if not (ok and cursorBusy()) then break end
            local got, kind, cursorID = pcall(GetCursorInfo)
            if not got or kind ~= "item" or tonumber(plain(cursorID)) ~= SS.ITEM then break end
            local deleted = pcall(DeleteCursorItem)
            local checked, held = pcall(CursorHasItem)
            local inspected, remaining = pcall(GetCursorInfo)
            if not deleted or not checked or plain(held) or not inspected or plain(remaining) ~= nil or cursorBusy() or slotState(s[1], s[2]) == SS.ITEM then
                QG:Print("shard deletion was not confirmed; check the item on your cursor before trying again.")
                break
            end
            done = done + count
        end
    end
    SS.deleted = SS.deleted + done
    if done > 0 then
        QG:Print("deleted " .. done .. " soul shard" .. (done == 1 and "" or "s") .. ".")
    end
    return done
end

local POPUP = "QUESTINGGATE_DELETE_SHARDS"
local function ensurePopup()
    if not StaticPopupDialogs or StaticPopupDialogs[POPUP] then return end
    StaticPopupDialogs[POPUP] = {
        text = "Delete %d extra soul shard(s)? You keep %d.",
        button1 = DELETE or "Delete",
        button2 = CANCEL or "Cancel",
        OnAccept = function() SS.DeleteExtra() end,
        timeout = 0,
        whileDead = false,
        hideOnEscape = true,
        showAlert = true,
        preferredIndex = 3,
    }
end

-- The one-click action: always asks first.
function SS.ConfirmDelete()
    if not SS.IsWarlock() then return false end
    if not QG:Get("soulShardDelete") then
        QG:Print("turn on \"Delete extra soul shards button\" in Settings to tidy up with one click.")
        return false
    end
    local extra = SS.Extra()
    if extra <= 0 then
        QG:Print("you have " .. SS.Count() .. " soul shards, within your limit of " .. SS.Limit() .. ".")
        return false
    end
    ensurePopup()
    if StaticPopup_Show then StaticPopup_Show(POPUP, extra, SS.Limit()) end
    return true
end

function SS.Slash()
    if not SS.IsWarlock() then QG:Print("soul shards are for warlocks only."); return end
    if SS.Extra() > 0 and QG:Get("soulShardDelete") then SS.ConfirmDelete(); return end
    QG:Print("soul shards: " .. SS.Count() .. ", your limit is " .. SS.Limit() .. ".")
end

------------------------------------------------------------------------
-- Events (warlocks only; nothing registered work for anyone else)
------------------------------------------------------------------------
local pending = false
local function queue()
    if pending or not SS.On() then return end
    pending = true
    local function go() pending = false; SS.Check() end
    if QG.SafeAfter then QG.SafeAfter(1.0, go) else go() end
end
SS.Queue = queue
QG:RegisterEvent("BAG_UPDATE_DELAYED", queue)
QG:On("LOGIN", function() if SS.On() then queue() end end)
QG:On("SETTING_CHANGED", function(key)
    if key == "soulShardCap" or key == "soulShardMax" or key == "soulShardDelete" or key == "*" then
        if QG.RefreshTracker then QG:RefreshTracker() end
        if (key == "soulShardMax" or key == "soulShardCap") and SS.IsWarlock() then cdb().warned = nil; queue() end
    end
end)
function SS._reset() pending = false; SS.deleted = 0; local d = cdb(); d.warned, d.hiddenAt = nil, nil end
