-- Questing Gate - Quest name and progress on mouse-over of units, items and objects.
-- Uses QG.Data only (works with any provider; silent when none is ready).
local _, QG = ...

QG.Tooltips = QG.Tooltips or {}
local T = QG.Tooltips
local GOLD = QG.COLORS.gold

local function npcIdFromGuid(guid)
    return QG.Providers and QG.Providers.NpcIdFromGuid and QG.Providers.NpcIdFromGuid(guid)
end

local function itemIdFromLink(link)
    if type(link) ~= "string" then return nil end
    local id = link:match("item:(%d+)")
    return tonumber(id)
end

local function addLines(tooltip, lines)
    if not tooltip or type(lines) ~= "table" or #lines == 0 then return end
    QG.SafeAddLine(tooltip, " ")
    QG.SafeAddLine(tooltip, QG.NAME, GOLD[1], GOLD[2], GOLD[3])
    for _, L in ipairs(lines) do
        local title = L.name or ""
        if L.role == "start" then
            QG.SafeAddLine(tooltip, "!  " .. QG.AsText(title), GOLD[1], GOLD[2], GOLD[3])
        elseif L.role == "end" then
            QG.SafeAddLine(tooltip, "?  " .. QG.AsText(title), GOLD[1], GOLD[2], GOLD[3])
        else
            QG.SafeAddLine(tooltip, QG.AsText(title), GOLD[1], GOLD[2], GOLD[3])
        end
        if L.text then
            if L.finished then
                QG.SafeAddLine(tooltip, "    " .. QG.AsText(L.text), 0.25, 0.85, 0.35)
            else
                QG.SafeAddLine(tooltip, "    " .. QG.AsText(L.text), 1, 1, 1)
            end
        end
    end
    if tooltip.Show then tooltip:Show() end
end

function T.AnnotateUnit(tooltip, unit)
    if not (QG:Get("mapTooltips") or QG:Get("questObjectSparkle")) or not QG.Data then return end
    unit = unit or (tooltip and tooltip.GetUnit and select(2, tooltip:GetUnit()))
    if not unit and UnitExists and QG.SV(UnitExists("mouseover")) then unit = "mouseover" end
    if not unit then return end
    local guid = (QG.SafeUnitGUID and QG.SafeUnitGUID(unit)) or nil
    local name = (QG.SafeUnitName and QG.SafeUnitName(unit)) or nil
    local id = npcIdFromGuid(guid)
    local lines = QG.Data.TooltipForNpc and QG.Data.TooltipForNpc(id, name) or {}
    if QG:Get("mapTooltips") then addLines(tooltip or GameTooltip, lines) end
    if QG.Sparkle and QG.Sparkle.OnAnnotate then QG.Sparkle.OnAnnotate(tooltip or GameTooltip, lines, "unit") end
    -- recorder: a mouse-over of a needed mob counts as an encounter
    if id and QG:Get("recordOwnData") and QG.Providers.RecordObjective then
        for _, L in ipairs(QG.Data.TooltipForNpc(id, name) or {}) do
            if L.role == "objective" and L.questId then
                QG.Providers.RecordObjective(L.questId, "npc", id, name)
            end
        end
    end
end

-- 2.0.3: "Sold by" line (who sells this item).
function T.SellerLine(tooltip, link)
    local SL = QG.Sellers
    if not (SL and SL.TooltipLine and QG.Data) then return nil end
    if not link and tooltip and tooltip.GetItem then
        local ok, _, l = pcall(tooltip.GetItem, tooltip)
        link = ok and l or nil
    end
    local id = itemIdFromLink(QG.Plain and QG.Plain(link) or link)
    local line = id and SL.TooltipLine(id)
    -- both tooltip callbacks can fire for one tooltip on some clients
    local now = GetTime and QG.Plain(GetTime()) or 0
    if line and T._lastSeller and T._lastSeller[1] == tooltip and T._lastSeller[2] == id and T._lastSeller[3] == now then
        return line
    end
    T._lastSeller = { tooltip, id, now }
    if line and tooltip then
        QG.SafeAddLine(tooltip, line, 1.00, 0.82, 0.00)
        if tooltip.Show then tooltip:Show() end
    end
    return line
end

-- 2.0.4: junk mark and stock-watch lines (one each per tooltip).
function T.JunkStockLines(tooltip, link)
    if not link and tooltip and tooltip.GetItem then
        local ok, _, l = pcall(tooltip.GetItem, tooltip)
        link = ok and l or nil
    end
    local id = itemIdFromLink(QG.Plain and QG.Plain(link) or link)
    if not id then return nil end
    local now = GetTime and QG.Plain(GetTime()) or 0
    if T._lastJS and T._lastJS[1] == tooltip and T._lastJS[2] == id and T._lastJS[3] == now then return T._lastJS[4] end
    local out = {}
    local jl, tone = QG.Junk and QG.Junk.TooltipLine and QG.Junk.TooltipLine(id)
    if jl then
        out[#out + 1] = jl
        if tone == "ice" then QG.SafeAddLine(tooltip, jl, 0.82, 0.90, 1.00) else QG.SafeAddLine(tooltip, jl, 1.00, 0.82, 0.00) end
    end
    local sl = QG.Stock and QG.Stock.TooltipLine and QG.Stock.TooltipLine(id)
    if sl then out[#out + 1] = sl; QG.SafeAddLine(tooltip, sl, 0.82, 0.90, 1.00) end
    if #out > 0 and tooltip and tooltip.Show then tooltip:Show() end
    T._lastJS = { tooltip, id, now, out }
    return out
end

function T.AnnotateItem(tooltip, link)
    QG.SafeCall(T.SellerLine, tooltip or GameTooltip, link)
    QG.SafeCall(T.JunkStockLines, tooltip or GameTooltip, link)
    if not (QG:Get("mapTooltips") or QG:Get("questObjectSparkle")) or not QG.Data then return end
    if not link and tooltip and tooltip.GetItem then
        local _, l = tooltip:GetItem()
        link = l
    end
    local id = itemIdFromLink(link)
    local name
    if id and GetItemInfo then name = GetItemInfo(id) end
    local lines = QG.Data.TooltipForItem and QG.Data.TooltipForItem(id, name) or {}
    if QG:Get("mapTooltips") then addLines(tooltip or GameTooltip, lines) end
    if QG.Sparkle and QG.Sparkle.OnAnnotate then QG.Sparkle.OnAnnotate(tooltip or GameTooltip, lines, "item") end
end

function T.AnnotateObject(tooltip, name, id)
    if not (QG:Get("mapTooltips") or QG:Get("questObjectSparkle")) or not QG.Data then return end
    if not name and tooltip and tooltip.GetName then
        -- first left-side line is usually the object name
    end
    if not name and tooltip and tooltip.GetRegions then
        local regions = { tooltip:GetRegions() }
        for _, r in ipairs(regions) do
            if r and r.GetObjectType and r:GetObjectType() == "FontString" and r.GetText then
                local t = (QG.SafeGetText and QG.SafeGetText(r)) or nil
                if t and t ~= "" and not t:match("^|") then name = t; break end
            end
        end
    end
    local lines = QG.Data.TooltipForObject and QG.Data.TooltipForObject(id, name) or {}
    if QG:Get("mapTooltips") then addLines(tooltip or GameTooltip, lines) end
    if QG.Sparkle and QG.Sparkle.OnAnnotate then QG.Sparkle.OnAnnotate(tooltip or GameTooltip, lines, "object") end
end

local hooked = false
local function hookAll()
    if hooked then return end
    hooked = true
    -- Modern tooltip callback (present on some clients, including possibly Forever)
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Unit, function(tt)
            T.AnnotateUnit(tt)
        end)
        pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tt)
            T.AnnotateItem(tt)
        end)
        if Enum.TooltipDataType.Object then
            pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Object, function(tt)
                T.AnnotateObject(tt)
            end)
        end
    end
    -- Classic / Forever hooks
    if GameTooltip and GameTooltip.HookScript then
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", function(tt)
            T.AnnotateUnit(tt)
        end)
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", function(tt)
            T.AnnotateItem(tt)
        end)
        -- objects often have neither unit nor item: on show, if we can name them
        pcall(GameTooltip.HookScript, GameTooltip, "OnShow", function(tt)
            if not (QG:Get("mapTooltips") or QG:Get("questObjectSparkle")) then return end
            local hasUnit = tt.GetUnit and select(2, tt:GetUnit())
            local hasItem = tt.GetItem and select(2, tt:GetItem())
            if hasUnit or hasItem then return end
            T.AnnotateObject(tt)
        end)
    end
end

QG:On("LOGIN", hookAll)
QG:On("READY", hookAll)
