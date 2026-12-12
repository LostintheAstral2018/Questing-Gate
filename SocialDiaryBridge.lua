-- Questing Gate exports its own observed quest turn-ins through a local,
-- read-only contract. The receiving addon decides which are diary moments.
local _, QG = ...
local LIMIT = 128

local function number(value)
    if QG.IsSecret and QG.IsSecret(value) then return nil end
    if type(value) == "number" and value == value and math.abs(value) < math.huge then return value end
end

local function positiveInteger(value)
    value = number(value)
    if value and value > 0 and value % 1 == 0 then return value end
end

local function character()
    local db = rawget(_G, "QuestingGateCharDB")
    if type(db) == "table" and QG:Get("exportSocialDiary") then return db end
end

local function getLocation(row)
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
    local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
    map = ok and positiveInteger(map)
    if not map then return end
    local success, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not success or (QG.IsSecret and QG.IsSecret(pos)) or not pos or not pos.GetXY then return end
    local valid, x, y = pcall(pos.GetXY, pos)
    x, y = number(x), number(y)
    if valid and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
        row.mapID, row.x, row.y = map, x, y
    end
end

QG:RegisterEvent("QUEST_TURNED_IN", function(questID)
    local db = character()
    questID = positiveInteger(questID)
    local now = db and questID and GetServerTime and positiveInteger(GetServerTime())
    if not now then return end
    local store = db.socialDiaryExportV1
    if type(store) ~= "table" or type(store.rows) ~= "table" then
        store = { rows = {}, serial = 0, started = now }
        db.socialDiaryExportV1 = store
    end
    local rows = store.rows
    local previous = rows[#rows]
    if previous and previous.questID == questID and previous.t == now then return end
    store.serial = (positiveInteger(store.serial) or 0) + 1
    local row = { serial = store.serial, questID = questID, t = now, level = UnitLevel and positiveInteger(UnitLevel("player")) }
    local title = QG.QuestTitle and QG.QuestTitle(questID)
    if type(title) == "string" and #(title) <= 240 and not title:find("[%c|]") then row.title = title end
    getLocation(row)
    rows[#rows + 1] = row
    while #rows > LIMIT do table.remove(rows, 1) end
end)

-- Caller gets fresh values, never a reference into account or character data.
_G.QuestingGateJournalV1 = {
    Read = function(started, after)
        local db = character()
        local store = db and db.socialDiaryExportV1
        if type(store) ~= "table" or type(store.rows) ~= "table" then return nil end
        after = (started == store.started and positiveInteger(after) and after <= store.serial) and after or 0
        local out = {}
        for _, row in ipairs(store.rows) do
            if row.serial > after then
                out[#out + 1] = {
                    serial = row.serial, questID = row.questID, t = row.t, level = row.level,
                    title = row.title, mapID = row.mapID, x = row.x, y = row.y,
                }
            end
        end
        return store.started, store.serial, out
    end,
}
