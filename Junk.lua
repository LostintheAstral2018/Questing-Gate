-- Questing Gate - Smarter junk handling (2.0.4, Week 17).
--   * Mark or unmark junk yourself: Alt+Ctrl-click an item in your bags
--     (or "/qg junk <item or link>"). Marked items are sold with the grey
--     junk at a vendor; unmarked grey items are kept.
--   * A small gold coin symbol on junk in the game's bag windows (an
--     overlay on the slot; the bag windows themselves are never reskinned).
--   * Optional (off by default): when your bags are full, a small Questing
--     Gate panel offers to delete your cheapest junk. Nothing is deleted
--     until you click Delete, never in combat, never quest items, and only
--     items that are junk by the rules above.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local JK = {}
QG.Junk = JK

local POOR = (Enum and Enum.ItemQuality and Enum.ItemQuality.Poor) or 0
local QUEST_CLASS = 12
JK.SNOOZE = 600          -- "Not now": quiet for 10 minutes
JK.PROMPT_GAP = 60       -- at most one prompt a minute
JK.deleted = 0

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end
local function plainNum(v) return tonumber(plain(v)) end
local function inCombat() return InCombatLockdown and InCombatLockdown() and true or false end
local function now() return (GetTime and plainNum(GetTime())) or 0 end

function JK.On() return QG:Get("junkMarks") and true or false end

local function cdb()
    local c = rawget(_G, "QuestingGateCharDB")
    if type(c) ~= "table" then c = {}; _G.QuestingGateCharDB = c end
    c.junkMarked = type(c.junkMarked) == "table" and c.junkMarked or {}
    c.sellJunkExcept = type(c.sellJunkExcept) == "table" and c.sellJunkExcept or {}
    return c
end
JK._cdb = cdb

------------------------------------------------------------------------
-- Items
------------------------------------------------------------------------
function JK.ItemId(v)
    v = plain(v)
    if type(v) == "number" then return v end
    if type(v) ~= "string" then return nil end
    return tonumber(v:match("item:(%d+)")) or tonumber(v:match("^%s*(%d+)%s*$"))
end

local function validItemId(id)
    return type(id) == "number" and id > 0 and id < 2147483648 and id % 1 == 0
end

local function saleExceptionsChanged()
    QG.SafeCall(JK.Refresh)
    QG:Fire("VENDOR_EXCLUSIONS_CHANGED")
end

function JK.SetSaleException(input, keep)
    local id = JK.ItemId(input)
    if not validItemId(id) then return nil end
    local exceptions = cdb().sellJunkExcept
    if (not not exceptions[id]) ~= (not not keep) then
        exceptions[id] = keep and true or nil
        saleExceptionsChanged()
    end
    return id
end

local function itemInfo(id)
    local getInfo = rawget(_G, "GetItemInfo") or (C_Item and C_Item.GetItemInfo)
    if not getInfo or not id then return nil end
    local ok, name, link, q, _, _, _, _, _, _, _, price, classID = pcall(getInfo, id)
    if not ok then return nil end
    return plain(name), plainNum(q), plainNum(price), plainNum(classID), plain(link)
end
JK._itemInfo = itemInfo

function JK.SaleExceptions()
    local entries = {}
    for id, kept in pairs(cdb().sellJunkExcept) do
        if kept and validItemId(id) then
            entries[#entries + 1] = { id = id, name = itemInfo(id) }
        end
    end
    table.sort(entries, function(a, b) return a.id < b.id end)
    return entries
end

-- Is this item junk? Returns true/false and why ("marked", "grey").
function JK.IsJunk(id, quality)
    if not id then return false end
    local c = cdb()
    if c.sellJunkExcept[id] then return false, "kept" end
    if JK.On() and c.junkMarked[id] then return true, "marked" end
    if quality == nil then local _, q = itemInfo(id); quality = q end
    if quality == POOR then return true, "grey" end
    return false
end

-- Mark or unmark one item. Returns the new junk state and a short reason.
function JK.Toggle(input)
    local id = JK.ItemId(input)
    if not id and type(input) == "string" and QG.Sellers and QG.Sellers.Resolve then id = QG.Sellers.Resolve(input) end
    if not id then return nil, "unknown" end
    local name, q, _, classID = itemInfo(id)
    local c = cdb()
    local junk, why = JK.IsJunk(id, q)
    local kept = c.sellJunkExcept[id]
    local label = name or ("item " .. id)
    if junk then
        if why == "marked" then c.junkMarked[id] = nil else c.sellJunkExcept[id] = true end
        if JK.IsJunk(id, q) then c.junkMarked[id] = nil; c.sellJunkExcept[id] = true end
        QG:Print(label .. " is no longer junk: it will not be sold or offered for deletion.")
        if kept ~= c.sellJunkExcept[id] then saleExceptionsChanged() else JK.Refresh() end
        return false, "unmarked"
    end
    if classID == QUEST_CLASS then
        QG:Print(label .. " is a quest item and cannot be marked as junk.")
        return false, "quest"
    end
    c.sellJunkExcept[id] = nil
    if q ~= POOR then c.junkMarked[id] = true end
    QG:Print(label .. " is now junk: sold at the next vendor (Alt+Ctrl-click again to undo).")
    if kept ~= c.sellJunkExcept[id] then saleExceptionsChanged() else JK.Refresh() end
    return true, "marked"
end

function JK.ClearMarks()
    local c = cdb()
    local n = 0
    for _ in pairs(c.junkMarked) do n = n + 1 end
    c.junkMarked = {}
    JK.Refresh()
    return n
end

------------------------------------------------------------------------
-- Bags
------------------------------------------------------------------------
local function numSlots(bag)
    local C = rawget(_G, "C_Container")
    if C and C.GetContainerNumSlots then local ok, n = pcall(C.GetContainerNumSlots, bag); return ok and plainNum(n) or 0 end
    if GetContainerNumSlots then local ok, n = pcall(GetContainerNumSlots, bag); return ok and plainNum(n) or 0 end
    return 0
end
local function slotItem(bag, slot)
    local C = rawget(_G, "C_Container")
    if C and C.GetContainerItemInfo then
        local ok, i = pcall(C.GetContainerItemInfo, bag, slot)
        if ok and type(i) == "table" then
            return plainNum(i.itemID), plainNum(i.stackCount) or 1, plainNum(i.quality), plain(i.isLocked), plain(i.hyperlink)
        end
        return nil
    end
    if GetContainerItemInfo then
        local ok, _, count, locked, quality, _, _, link, _, _, id = pcall(GetContainerItemInfo, bag, slot)
        if ok and (id or link) then return plainNum(id) or JK.ItemId(link), plainNum(count) or 1, plainNum(quality), plain(locked), plain(link) end
    end
    return nil
end
JK._slotItem = slotItem

-- Every junk stack in your bags: { bag, slot, id, count, value, name, why }
function JK.List()
    local out = {}
    local nb = tonumber(rawget(_G, "NUM_BAG_SLOTS")) or 4
    for bag = 0, nb do
        for slot = 1, numSlots(bag) do
            local id, count, quality = slotItem(bag, slot)
            if id then
                local name, q, price, classID = itemInfo(id)
                if quality == nil or quality < 0 then quality = q end
                local junk, why = JK.IsJunk(id, quality)
                if junk and classID ~= QUEST_CLASS then
                    out[#out + 1] = { bag = bag, slot = slot, id = id, count = count or 1,
                                      value = (price or 0) * (count or 1), name = name or ("item " .. id), why = why }
                end
            end
        end
    end
    return out
end

-- The cheapest junk stack (lowest total vendor value; ties: fewest items).
function JK.Cheapest()
    local best
    for _, e in ipairs(JK.List()) do
        if not best or e.value < best.value or (e.value == best.value and e.count < best.count) then best = e end
    end
    return best
end

local function cursorBusy()
    if CursorHasItem then
        local ok, v = pcall(CursorHasItem)
        if ok and plain(v) then return true end
    end
    return false
end

-- Called only from the panel's Delete button (your click).
function JK.DeleteCheapest(expect)
    if not QG:Get("junkDeleteWhenFull") then return false, "off" end
    if inCombat() then QG:Print("not in combat; try again after the fight."); return false, "combat" end
    if cursorBusy() then QG:Print("put down the item on your cursor first."); return false, "cursor" end
    local e = expect or JK.Cheapest()
    if not e then return false, "none" end
    -- the slot must still hold the same junk
    local id, count, _, locked = slotItem(e.bag, e.slot)
    local _, q, _, classID = itemInfo(id)
    if id ~= e.id or count ~= e.count or locked or classID == nil or classID == QUEST_CLASS or not JK.IsJunk(id, q) then
        QG:Print("your bags changed; nothing was deleted.")
        return false, "changed"
    end
    local C = rawget(_G, "C_Container")
    local pick = (C and C.PickupContainerItem) or rawget(_G, "PickupContainerItem")
    local del = rawget(_G, "DeleteCursorItem")
    if not (pick and del and GetCursorInfo and CursorHasItem) then return false, "api" end
    local ok = pcall(pick, e.bag, e.slot)
    if not (ok and cursorBusy()) then return false, "pickup" end
    local got, kind, cursorID = pcall(GetCursorInfo)
    if not got or kind ~= "item" or plainNum(cursorID) ~= e.id then
        QG:Print("the cursor item could not be verified; nothing was deleted.")
        return false, "cursor changed"
    end
    local deleted = pcall(del)
    local checked, held = pcall(CursorHasItem)
    local inspected, remaining = pcall(GetCursorInfo)
    if not deleted or not checked or plain(held) or not inspected or plain(remaining) ~= nil or cursorBusy() or slotItem(e.bag, e.slot) == e.id then
        QG:Print("deletion was not confirmed; check your bags and the item on your cursor.")
        return false, "unconfirmed"
    end
    JK.deleted = JK.deleted + 1
    QG:Print("deleted " .. e.name .. (e.count > 1 and (" x" .. e.count) or "") .. " (" .. ((QG.MoneyText and QG.MoneyText(e.value)) or (e.value .. "c")) .. ") to make room.")
    return true, e
end

------------------------------------------------------------------------
-- Junk symbol on the game's bag slots (an overlay texture; no reskin)
------------------------------------------------------------------------
JK.SYMBOL = "junk"
local function overlay(button)
    local t = button.qgJunk
    if not t then
        t = QG.SafeCreateTexture(button, nil, "OVERLAY", nil, 7)
        t:SetTexture(QG.MEDIA .. JK.SYMBOL)
        t:SetTexCoord(0, 1, 0, 1)
        t:SetSize(14, 14)
        t:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
        button.qgJunk = t
    end
    return t
end

local function frameButtons(frame)
    local out = {}
    if type(frame.Items) == "table" then
        for _, b in ipairs(frame.Items) do out[#out + 1] = b end
    else
        local name = frame.GetName and frame:GetName()
        if name then
            for i = 1, 40 do
                local b = rawget(_G, name .. "Item" .. i)
                if not b then break end
                out[#out + 1] = b
            end
        end
    end
    return out
end

function JK.UpdateFrame(frame)
    if not frame or not frame.GetID then return 0 end
    local show = JK.On() and QG:Get("junkSymbols")
    local bag = plainNum(frame:GetID())
    local n = 0
    for _, b in ipairs(frameButtons(frame)) do
        local slot = b.GetID and plainNum(b:GetID())
        local bagOf = (b.GetBagID and plainNum(b:GetBagID())) or bag
        local on = false
        if show and bagOf and slot then
            local id, _, quality = slotItem(bagOf, slot)
            on = id and JK.IsJunk(id, quality) or false
            if on then local _, _, _, classID = itemInfo(id); if classID == QUEST_CLASS then on = false end end
        end
        if on then overlay(b):Show(); n = n + 1
        elseif b.qgJunk then b.qgJunk:Hide() end
    end
    return n
end

function JK.Refresh()
    local n = 0
    for i = 1, tonumber(rawget(_G, "NUM_CONTAINER_FRAMES")) or 13 do
        local f = rawget(_G, "ContainerFrame" .. i)
        if f and f.IsShown and f:IsShown() then n = n + JK.UpdateFrame(f) end
    end
    local combined = rawget(_G, "ContainerFrameCombinedBags")
    if combined and combined.IsShown and combined:IsShown() then n = n + JK.UpdateFrame(combined) end
    return n
end

------------------------------------------------------------------------
-- Alt+Ctrl-click: mark / unmark (a post-hook: the click itself is unchanged)
------------------------------------------------------------------------
local function altCtrl()
    local a = IsAltKeyDown and IsAltKeyDown()
    local s = IsShiftKeyDown and IsShiftKeyDown()
    local c = IsControlKeyDown and IsControlKeyDown()
    return a and c and not s
end
function JK.OnModifiedClick(link)
    if not JK.On() or not altCtrl() then return false end
    local id = JK.ItemId(link)
    if not id then return false end
    JK.Toggle(id)
    return true
end

-- Tooltip line for items you marked or kept.
function JK.TooltipLine(id)
    if not (JK.On() and QG:Get("junkTooltip")) or not id then return nil end
    local c = cdb()
    if c.sellJunkExcept[id] then return "Kept: protected from junk selling and deletion", "ice" end
    if c.junkMarked[id] then return "Junk (you marked it)  ·  Alt+Ctrl-click to unmark", "gold" end
    return nil
end

------------------------------------------------------------------------
-- Bags full: the delete-cheapest-junk panel (Questing Gate window art)
------------------------------------------------------------------------
local panel
local PANEL_W, PANEL_H = 330, 168
local lastPrompt, snoozeUntil = -1e9, -1e9
local pendingPrompt = false

local function getPanel()
    if panel then return panel end
    local f = CreateFrame("Frame", "QuestingGateJunkPanel", UIParent)
    f:SetSize(PANEL_W, PANEL_H)
    f:SetPoint("TOP", UIParent, "TOP", 0, -170)
    if f.SetFrameStrata then f:SetFrameStrata("DIALOG") end
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f.deco = QG:Decorate(f, { scale = 0.3, title = "Bags full", crest = false, titleFont = "QGLogPlaque",
                              titleColor = QG.COLORS.goldText })
    local fill = QG.SafeCreateTexture(f, nil, "BACKGROUND", nil, -6)
    fill:SetTexture(QG.MEDIA .. ((QG.INSET and QG.INSET.FILL) or "panel_fill"))
    fill:SetPoint("TOPLEFT", 6, -6); fill:SetPoint("BOTTOMRIGHT", -6, 6)
    f.fill = fill
    f.close = QG:LitaClose(f, 20, function() JK.Snooze() end)
    f.close:SetPoint("TOPRIGHT", -10, -10)
    local GT = QG.COLORS.goldText or { 1, 0.82, 0 }
    local ICE = QG.COLORS.trivial or { 0.82, 0.90, 1.00 }
    -- our gold junk coin (the same symbol as in the bags), frameless
    f.icon = QG.SafeCreateTexture(f, nil, "ARTWORK")
    f.icon:SetTexture(QG.MEDIA .. JK.SYMBOL)
    f.icon:SetSize(32, 32); f.icon:SetPoint("TOPLEFT", 22, -50)
    f.what = QG.CreateFontString(f, "OVERLAY", "QGSetLabel")
    f.what:SetPoint("TOPLEFT", 64, -50); f.what:SetWidth(PANEL_W - 64 - 22); f.what:SetJustifyH("LEFT")
    f.what:SetTextColor(1, 1, 1)
    if f.what.SetWordWrap then f.what:SetWordWrap(false) end
    f.worth = QG.CreateFontString(f, "OVERLAY", "QGSetHelp")
    f.worth:SetPoint("TOPLEFT", 64, -68); f.worth:SetWidth(PANEL_W - 64 - 22); f.worth:SetJustifyH("LEFT")
    f.worth:SetTextColor(GT[1], GT[2], GT[3])
    f.note = QG.CreateFontString(f, "OVERLAY", "QGSetHelp")
    f.note:SetPoint("TOPLEFT", 22, -92); f.note:SetWidth(PANEL_W - 44); f.note:SetJustifyH("LEFT")
    f.note:SetTextColor(ICE[1], ICE[2], ICE[3])
    if f.note.SetWordWrap then f.note:SetWordWrap(true) end
    f.del = QG:LitaButton(f, "Delete", 96, 24, function() JK.OnDeleteClick() end, "crimson")
    f.del:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 20)
    f.later = QG:LitaButton(f, "Not now", 96, 24, function() JK.Snooze() end)
    f.later:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 20)
    f:Hide()
    panel = f
    return f
end
JK._getPanel = getPanel

function JK.PanelText(e)
    if not e then return nil end
    local t = {}
    t.what = e.name .. (e.count > 1 and (" x" .. e.count) or "")
    t.worth = (e.value > 0) and ("Sells for " .. ((QG.MoneyText and QG.MoneyText(e.value)) or (e.value .. "c")) .. "  ·  your cheapest junk")
              or "Sells for nothing  ·  your cheapest junk"
    t.note = (e.why == "marked") and "You marked this as junk. Delete it to make room?"
             or "Grey junk. Delete it to make room? Nothing is deleted until you click."
    return t
end

function JK.ShowPanel(e)
    if inCombat() then pendingPrompt = true; return false end
    e = e or JK.Cheapest()
    if not e then return false end
    local f = getPanel()
    local t = JK.PanelText(e)
    f.entry = e
    QG.SafeSetText(f.what, t.what)
    QG.SafeSetText(f.worth, t.worth)
    QG.SafeSetText(f.note, t.note)
    f:Show()
    JK.lines = t
    return true
end

function JK.HidePanel() if panel then panel:Hide() end end

function JK.OnDeleteClick()
    local f = panel
    local ok = JK.DeleteCheapest(f and f.entry)
    JK.HidePanel()
    return ok
end

function JK.Snooze()
    snoozeUntil = now() + JK.SNOOZE
    JK.HidePanel()
end

-- Bags just filled up: offer once (opt-in), never in combat.
function JK.CheckFull(force)
    if not (JK.On() and QG:Get("junkDeleteWhenFull")) then return false end
    local free = QG.Town and QG.Town.FreeSlots and QG.Town.FreeSlots()
    if free == nil then return false end
    if free > 0 then return false end
    local t = now()
    if t < snoozeUntil then return false end                       -- "Not now" always wins
    if not force and t - lastPrompt < JK.PROMPT_GAP then return false end
    if panel and panel:IsShown() then return false end
    if inCombat() then pendingPrompt = true; return false end
    local e = JK.Cheapest()
    if not e then return false end
    lastPrompt = t
    return JK.ShowPanel(e)
end

function JK._reset()
    lastPrompt, snoozeUntil, pendingPrompt = -1e9, -1e9, false
    JK.deleted = 0
    if panel then panel:Hide() end
end
function JK._pending() return pendingPrompt end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
local hookedClick, hookedBags = false, false
function JK.Hook()
    if not hooksecurefunc then return end
    if not hookedClick and type(rawget(_G, "HandleModifiedItemClick")) == "function" then
        hooksecurefunc("HandleModifiedItemClick", function(link) QG.SafeCall(JK.OnModifiedClick, link) end)
        hookedClick = true
    end
    if not hookedBags and type(rawget(_G, "ContainerFrame_Update")) == "function" then
        hooksecurefunc("ContainerFrame_Update", function(frame) QG.SafeCall(JK.UpdateFrame, frame) end)
        hookedBags = true
    end
end
QG:On("LOGIN", JK.Hook)
QG:On("READY", JK.Hook)

QG:RegisterEvent("BAG_UPDATE_DELAYED", function()
    QG.SafeCall(JK.Refresh)
    QG.SafeCall(JK.CheckFull)
end)
QG:RegisterEvent("UI_ERROR_MESSAGE", function(a, b)
    -- "Inventory is full." while looting: offer right away (the message is
    -- the 1st argument on older clients, the 2nd on newer ones)
    local full = rawget(_G, "ERR_INV_FULL")
    if full and (plain(a) == full or plain(b) == full) then QG.SafeCall(JK.CheckFull, true) end
end)
QG:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if pendingPrompt then pendingPrompt = false; QG.SafeCall(JK.CheckFull, true) end
end)
QG:RegisterEvent("PLAYER_REGEN_DISABLED", function()
    -- the panel steps aside in a fight (it comes back after if still full)
    if panel and panel:IsShown() then panel:Hide(); pendingPrompt = true end
end)
QG:On("SETTING_CHANGED", function(key)
    if key == "junkMarks" or key == "junkSymbols" or key == "*" then QG.SafeCall(JK.Refresh) end
    if (key == "junkDeleteWhenFull" or key == "*") and not QG:Get("junkDeleteWhenFull") then JK.HidePanel() end
end)
