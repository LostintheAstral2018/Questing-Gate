-- One lookup for existing item tools. Actions run only from their own buttons.
local _, QG = ...
local Assistant = {}
QG.ItemAssistant = Assistant

local function itemID(value)
    local id = tonumber(QG.Plain(value))
    if id and id > 0 and id < 2147483648 and id % 1 == 0 then return id end
end

local function nonempty(value)
    value = QG.Plain(value)
    if type(value) == "string" and value ~= "" then return value end
end

local function resolve(query)
    query = nonempty(query)
    query = query and query:match("^%s*(.-)%s*$")
    if not query or query == "" then return nil, "Enter an item name, ID or link." end
    if #query > 512 then return nil, "Enter one item at a time." end
    local number = query:match("^(%d+)$") or query:match("^item:(%d+):?[%d:%-]*$")
        or query:match("|Hitem:(%d+)[:|]")
    if number then
        local id = itemID(number)
        if id then return id end
        return nil, "That item ID is invalid."
    end

    local provider = QG.Providers and QG.Providers.Active()
    local ids = provider and provider.IdsByName and provider:IdsByName("Item", query)
    local id
    for _, value in ipairs(ids or {}) do
        local candidate = itemID(value)
        if candidate and id and id ~= candidate then
            return nil, "Several items have that name. Use the item ID or link."
        end
        id = candidate or id
    end
    if id then return id end

    local getInfo = GetItemInfo or (C_Item and C_Item.GetItemInfo)
    if getInfo then
        local ok, name, link = pcall(getInfo, query)
        if ok and nonempty(name) and name:lower() == query:lower() then
            local cached = nonempty(link)
            id = cached and itemID(cached:match("|Hitem:(%d+)[:|]"))
            if id then return id end
        end
    end
    return nil, "Item not found. Try its exact name, ID or link."
end

function Assistant.Lookup(query)
    local id, err = resolve(query)
    if not id then return nil, err end

    local D = QG.Data
    local item = D and D.GetItem and D.GetItem(id)
    local name, quality
    if QG.Junk and QG.Junk._itemInfo then name, quality = QG.Junk._itemInfo(id) end
    name = nonempty(name) or (item and nonempty(item.name))
    if not name then return nil, "Item details are unavailable. Check the ID or try again after the item loads." end
    local _, junkReason
    if QG.Junk and QG.Junk.IsJunk then _, junkReason = QG.Junk.IsJunk(id, quality) end
    local leftover, leftoverReason
    if QG.Leftover and QG.Leftover.IsLeftover then leftover, leftoverReason = QG.Leftover.IsLeftover(id) end

    local activeQuest
    local function active(quest)
        return quest and D and D.InLog and D.InLog(quest)
    end
    local starts = item and itemID(item.startQuest)
    if active(starts) then activeQuest = starts end
    if not activeQuest and D and D.indexed and D.itemUses then
        for _, quest in ipairs(D.itemUses[id] or {}) do
            if active(quest) then activeQuest = quest; break end
        end
    end

    local sellers
    if QG.Sellers and QG.Sellers.On() then sellers = QG.Sellers.Vendors(id) end
    local watched = QG.Stock and QG.Stock.IsWatched(id)
    return {
        id = id, name = name, activeQuest = activeQuest, starts = starts,
        indexReady = D and D.indexed and D.itemUses ~= nil,
        junkReason = junkReason,
        leftover = leftover and leftoverReason or nil,
        sellers = sellers, watched = watched,
        stockLine = watched and QG.Stock.TooltipLine(id) or nil,
        stockEnabled = QG.Stock and QG.Stock.On(),
    }
end

local window
local function build()
    local W, H = 626, 418
    local f = CreateFrame("Frame", "QuestingGateItemAssistant", UIParent)
    f:SetSize(W, H)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    QG:Decorate(f, {scale = 0.32, title = "Item assistant", crest = false,
        titleFont = "QGLogPlaque", titleColor = QG.COLORS.goldText})
    local close = QG:LitaClose(f, 20, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", -12, -10)

    local function label(parent, font, text, x, y, width)
        local fs = QG:Label(parent, text or "", font)
        fs:SetPoint("TOPLEFT", x, y)
        fs:SetWidth(width)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
        return fs
    end

    label(f, "QGSetLabel", "Item name, ID or link", 28, -47, 410)
    local input = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    input:SetPoint("TOPLEFT", 34, -73)
    input:SetSize(424, 24)
    input:SetAutoFocus(false)
    input:SetMaxLetters(512)
    QG.SafeSetFontObject(input, "QGSetLabel")
    QG:LitaInputSkin(input)

    local body = QG:LitaWell(f)
    body:SetPoint("TOPLEFT", 24, -131)
    body:SetPoint("BOTTOMRIGHT", -24, 44)
    local name = label(body, "QGLogPlaque", "", 15, -11, 540)
    name:SetWordWrap(false)
    local function row(title, y)
        local heading = label(body, "QGSetLabel", title, 15, y, 376)
        heading:SetTextColor(unpack(QG.COLORS.goldText))
        return label(body, "QGSetHelp", "", 15, y - 18, 376)
    end
    local quest = row("Quest use", -47)
    local vendor = row("Vendors and stock", -115)
    local bags = row("Junk sales", -190)
    local status = label(f, "QGSetHelp", "", 28, -106, 565)
    local current

    local function lookup()
        input:ClearFocus()
        local result, err = Assistant.Lookup(QG.SafeGetText(input))
        current = result
        body:SetShown(result ~= nil)
        QG.SafeSetText(status, err or "")
        if not result then return end
        local questTitle = result.activeQuest and (QG.QuestTitle(result.activeQuest) or ("Quest " .. result.activeQuest))
        QG.SafeSetText(name, result.name .. "  ·  " .. result.id)
        QG.SafeSetText(quest, questTitle and ("In your log: " .. questTitle)
            or result.starts and ("Starts: " .. (QG.QuestTitle(result.starts) or ("quest " .. result.starts)))
            or not result.indexReady and "Quest links are unavailable until the quest index is ready."
            or result.leftover == "abandoned" and "Related quests were dropped or completed. Check before discarding."
            or result.leftover and "Related quests are recorded as finished."
            or "No active quest use found in the available data.")
        local sellers = result.sellers
        local vendorLine = sellers and #sellers > 0 and ("Known seller: " .. sellers[1].name)
            or sellers and "No seller found in the available data."
            or "Vendor lookup is turned off."
        local stockLine = result.stockLine or (result.watched and "Stock watch is paused."
            or result.stockEnabled and "Stock watch: off for this item." or "Stock watch is turned off.")
        QG.SafeSetText(vendor, vendorLine .. "\n" .. stockLine)
        local junk = result.junkReason
        QG.SafeSetText(bags, junk == "kept" and "Protected from automatic junk sales."
            or junk == "marked" and "You marked this item as junk."
            or junk == "grey" and "The addon treats this grey item as junk."
            or "No junk mark or sale exception recorded.")
        body.openQuest:SetEnabled(result.activeQuest ~= nil and QG.OpenQuestLog ~= nil)
        body.showVendors:SetEnabled(sellers ~= nil and #sellers > 0)
        body.watch:SetText(result.watched and "Stop watching" or "Watch stock")
        body.watch:SetEnabled(result.stockEnabled == true or result.watched == true)
        body.keep:SetEnabled(QG.Junk ~= nil and junk ~= "kept")
    end

    local function action(key, title, y, run)
        local button = QG:LitaButton(body, title, 146, 25, function()
            if current then run(current) end
        end)
        button:SetPoint("TOPRIGHT", -14, y)
        body[key] = button
    end
    action("openQuest", "Open active quest", -48, function(item)
        if not (QG.Data and QG.Data.InLog and QG.Data.InLog(item.activeQuest)) then lookup(); return end
        if QG:OpenQuestLog(item.activeQuest) then f:Hide()
        else QG.SafeSetText(status, "The Quest Log could not open.") end
    end)
    action("showVendors", "Mark vendors", -110, function(item)
        if QG.Sellers.Show(item.id) then f:Hide()
        else lookup() end
    end)
    action("watch", "Stop watching", -141, function(item)
        if QG.Stock.IsWatched(item.id) == item.watched then
            if item.watched then QG.Stock.Unwatch(item.id)
            elseif QG.Stock.On() then QG.Stock.Watch(item.id) end
        end
        lookup()
    end)
    action("keep", "Keep from sale", -191, function(item)
        QG.Junk.SetSaleException(item.id, true)
        lookup()
    end)

    local search = QG:LitaButton(f, "Look up item", 128, 25, lookup, "purple")
    search:SetPoint("TOPRIGHT", -25, -72)
    input:SetScript("OnEnterPressed", lookup)
    input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    input:SetScript("OnTextChanged", function()
        current = nil
        body:Hide()
        QG.SafeSetText(status, "")
    end)
    label(f, "QGSetHelp", "Sale exceptions can be removed in Settings → Exclusions.", 28, -386, 570)
    f:SetScript("OnShow", function(self)
        self:SetScale(math.max(0.1, math.min(1, (UIParent:GetWidth() - 36) / W, (UIParent:GetHeight() - 36) / H)))
    end)
    f:SetScript("OnHide", function() input:ClearFocus() end)
    if UISpecialFrames then table.insert(UISpecialFrames, "QuestingGateItemAssistant") end
    body:Hide()
    f:Hide()
    f.query, f.lookup = input, lookup
    return f
end

function Assistant.Open(query)
    if not window then window = build() end
    window:Show()
    if window.Raise then window:Raise() end
    if nonempty(query) then window.query:SetText(query) end
    if nonempty(QG.SafeGetText(window.query)) then window.lookup() end
    return window
end
