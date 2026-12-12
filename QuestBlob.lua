--[[
    Questing Gate — native quest-area blobs on our quest-log map.

    The built-in Map & Quest Log (the L key, not the minimap) paints a
    filled blue quest-area with QuestPOIFrame / the Blob widget:
    SetMapID, DrawNone, DrawBlob, and the UI-QuestBlob-Inside / Outside
    textures, same as QuestBlobPinMixin:OnLoad. We create our own frame
    of that type, parented to our map art — we never steal or hook
    WorldMapFrame, WorldMapBlobFrame, or anyone else's pin.

    2.0.0-beta.11: the fill is turned all the way down (SetFillAlpha 0)
    so only a subtle native outline remains. If this client has no
    QuestPOIFrame / Blob widget, or we cannot bind it with SetMapID,
    we leave the map without an invented area (beta.5's rotated bars
    were the stray blue lines; a filled fallback was the blue blob
    Scott saw in beta.10).
]]

local QG = QuestingGate
local QB = {}
QG.QuestBlob = QB

local FILL_TEX = "Interface\\WorldMap\\UI-QuestBlob-Inside"
local BORDER_TEX = "Interface\\WorldMap\\UI-QuestBlob-Outside"

-- Alphas are 0–255 on the C++ widget (QuestBlobPinMixin:OnLoad uses
-- fill 128 / border 192). 2.0.0-beta.11 drops the fill so the
-- translucent blue blob is gone, and softens the outline.
local FILL_ALPHA = 0
local BORDER_ALPHA = 110
local BORDER_SCALAR = 1.0

local tries, failed, frame, kind = 0, false, nil, nil

local function configure(f)
    if not f then return false end
    if not (f.DrawBlob and f.DrawNone and f.SetMapID) then return false end
    if f.SetFillTexture then pcall(f.SetFillTexture, f, FILL_TEX) end
    if f.SetBorderTexture then pcall(f.SetBorderTexture, f, BORDER_TEX) end
    if f.SetFillAlpha then pcall(f.SetFillAlpha, f, FILL_ALPHA) end
    if f.SetBorderAlpha then pcall(f.SetBorderAlpha, f, BORDER_ALPHA) end
    if f.SetBorderScalar then pcall(f.SetBorderScalar, f, BORDER_SCALAR) end
    if f.EnableSmoothing then pcall(f.EnableSmoothing, f, true) end
    if f.EnableMerging then pcall(f.EnableMerging, f, true) end
    if f.EnableMouse then pcall(f.EnableMouse, f, false) end
    if f.EnableMouseClicks then pcall(f.EnableMouseClicks, f, false) end
    return true
end

local function tryOne(ctor)
    local ok, f = pcall(ctor)
    if not ok or type(f) ~= "table" and type(f) ~= "userdata" then
        return nil
    end
    -- Some CreateFrame stubs return a table without widget methods.
    if not configure(f) then
        if f.Hide then pcall(f.Hide, f) end
        return nil
    end
    return f
end

local function loadProviders()
    -- The C++ QuestPOIFrame type is part of the client; the XML template
    -- lives in Blizzard_SharedMapDataProviders. Loading that addon is
    -- optional and must not open the world map.
    if C_AddOns and C_AddOns.LoadAddOn then
        pcall(C_AddOns and C_AddOns.LoadAddOn, "Blizzard_SharedMapDataProviders")
    elseif LoadAddOn then
        pcall(LoadAddOn, "Blizzard_SharedMapDataProviders")
    end
end

local function acquire(parent)
    if frame and configure(frame) then
        if parent and frame.SetParent then pcall(frame.SetParent, frame, parent) end
        return frame, kind
    end
    if failed then return nil end
    tries = tries + 1
    if tries == 1 then loadProviders() end
    if tries > 6 then
        failed = true
        return nil
    end

    local parentName = "QuestingGateQuestBlob"
    local attempts = {
        function() return CreateFrame("QuestPOIFrame", parentName, parent) end,
        function() return CreateFrame("Blob", parentName, parent) end,
        function()
            loadProviders()
            return CreateFrame("QuestPOIFrame", parentName, parent, "QuestBlobPinTemplate")
        end,
        -- Anonymous, in case the named frame was left in a bad state.
        function() return CreateFrame("QuestPOIFrame", nil, parent) end,
        function() return CreateFrame("Blob", nil, parent) end,
    }
    for _, ctor in ipairs(attempts) do
        local f = tryOne(ctor)
        if f then
            frame, kind = f, "native"
            QB.api = "QuestPOIFrame/Blob:SetMapID+DrawBlob"
            return frame, kind
        end
    end
    return nil
end

local function questIdsOnMap(mapID, extra, selected, onlyThese)
    local seen, list = {}, {}
    local function add(id)
        id = tonumber(id)
        if not id or id <= 0 or seen[id] then return end
        if QG.QuestTurnInConfirmed and QG.QuestTurnInConfirmed(id) then return end
        local tracked = QG.Data and QG.Data.IsQuestTracked
        if QG:Get("mapHideUntracked") and tracked and not tracked(id) then return end
        seen[id] = true
        list[#list + 1] = id
    end
    if type(extra) == "table" then
        for _, id in ipairs(extra) do add(id) end
    end
    add(selected)
    if not onlyThese and C_QuestLog and C_QuestLog.GetQuestsOnMap and mapID then
        local ok, rows = pcall(C_QuestLog and C_QuestLog.GetQuestsOnMap, mapID)
        if ok and type(rows) == "table" then
            for _, q in ipairs(rows) do
                if type(q) == "table" then
                    add(q.questID or q.questId or q.QuestID)
                end
            end
        end
    end
    return list, seen
end

function QB:Hide()
    if QG.NativeAreas then QG.NativeAreas:Cancel() end
    if frame and frame.DrawNone then pcall(frame.DrawNone, frame) end
    if frame and frame.Hide then pcall(frame.Hide, frame) end
    self.usedNative = false
    self.questIDs = nil
end

-- Bind our QuestPOIFrame / Blob to `art`, SetMapID, and DrawBlob for
-- every in-log / native-map quest. Returns true when the native widget
-- is painting (caller should skip the hull fallback).
-- onlyThese (beta.33): paint just questIDs + selected (active-quest mode)
function QB:Refresh(host, art, mapID, questIDs, selected, onlyThese)
    self.usedNative = false
    self.api = self.api or nil
    self.drawn = 0
    if not QG:Get("mapAreaPolygons") then
        self:Hide()
        return false
    end
    if not host or not art or not mapID then
        self:Hide()
        return false
    end
    local blob = acquire(host)
    if not blob then
        self:Hide()
        return false
    end

    if blob.ClearAllPoints then blob:ClearAllPoints() end
    if blob.SetAllPoints then
        pcall(blob.SetAllPoints, blob, art)
    elseif blob.SetPoint and blob.SetSize then
        local w, h = art.GetSize and art:GetSize()
        if w and h and w > 0 then
            pcall(blob.SetSize, blob, w, h)
            pcall(blob.SetPoint, blob, "TOPLEFT", art, "TOPLEFT", 0, 0)
        end
    end
    -- beta.33.3: the exact rect the tiles were drawn into
    local w, h
    if QG.LogMap and QG.LogMap.GetArtRect then local _, rw, rh = QG.LogMap:GetArtRect(); w, h = rw, rh end
    if (not w or w == 0) and art.GetSize then w, h = art:GetSize() end
    if blob.SetSize and w and h and w > 0 then pcall(blob.SetSize, blob, w, h) end
    if blob.SetFrameLevel and host.GetFrameLevel then
        pcall(blob.SetFrameLevel, blob, host:GetFrameLevel())
    end

    local okMap = pcall(blob.SetMapID, blob, mapID)
    if not okMap then
        self:Hide()
        return false
    end
    if blob.GetMapID then
        local okGet, got = pcall(blob.GetMapID, blob)
        if okGet and got ~= nil and tonumber(got) and tonumber(got) ~= tonumber(mapID) then
            -- Bound to a different map; do not paint the wrong areas.
            self:Hide()
            return false
        end
    end

    pcall(blob.DrawNone, blob)
    local ids, visible = questIdsOnMap(mapID, questIDs, selected, onlyThese)
    self.questIDs = ids
    if not visible[selected] then selected = nil end
    -- Draw the selected quest last so its fill sits on top when areas overlap.
    local drawn = 0
    for _, id in ipairs(ids) do
        if id ~= selected then
            local ok = pcall(blob.DrawBlob, blob, id, true)
            if ok then drawn = drawn + 1 end
        end
    end
    if selected then
        local ok = pcall(blob.DrawBlob, blob, selected, true)
        if ok then drawn = drawn + 1 end
    end
    if drawn == 0 then
        self:Hide()
        return false
    end
    -- DrawBlob can restore the factory fill on some clients; put our
    -- fill-off / soft-outline back after every paint.
    if blob.SetFillAlpha then pcall(blob.SetFillAlpha, blob, FILL_ALPHA) end
    if blob.SetBorderAlpha then pcall(blob.SetBorderAlpha, blob, BORDER_ALPHA) end
    if blob.SetBorderScalar then pcall(blob.SetBorderScalar, blob, BORDER_SCALAR) end
    if blob.Show then pcall(blob.Show, blob) end
    self.usedNative = true
    self.drawn = drawn
    self.api = "QuestPOIFrame/Blob:SetMapID+DrawBlob"
    return true
end

function QB:UsedNative()
    return self.usedNative and true or false
end

function QB:ApiName()
    return self.api
end

-- Test hook: force the next Refresh to skip a leftover widget.
function QB._resetForTest()
    frame, kind, tries, failed = nil, nil, 0, false
    QB.usedNative, QB.api, QB.drawn = false, nil, 0
end
