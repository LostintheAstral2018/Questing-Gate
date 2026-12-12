-- Questing Gate - Zone level ranges (1.4.0).
-- Hand-built from public vanilla / Classic recommended ranges. We do not copy
-- Leatrix or Questie tables. Forever-only zones are omitted until we know them.
-- Keys are Classic uiMapIDs (the same IDs Forever uses for Eastern Kingdoms
-- and Kalimdor; Elwynn is 1429, Westfall is 1436). A name lookup is the
-- fallback if a build uses a different id for the same zone.
local _, QG = ...

-- { min, max } — outdoor questing zones only. Cities, continents, battlegrounds
-- and unknown Forever zones are left out (the map simply shows no range).
local BY_MAP = {
    -- Eastern Kingdoms
    [1426] = { 1, 10 },    -- Dun Morogh
    [1429] = { 1, 10 },    -- Elwynn Forest
    [1420] = { 1, 10 },    -- Tirisfal Glades
    [1436] = { 10, 20 },   -- Westfall
    [1432] = { 10, 20 },   -- Loch Modan
    [1421] = { 10, 20 },   -- Silverpine Forest
    [1433] = { 15, 25 },   -- Redridge Mountains
    [1431] = { 18, 30 },   -- Duskwood
    [1424] = { 20, 30 },   -- Hillsbrad Foothills
    [1437] = { 20, 30 },   -- Wetlands
    [1416] = { 30, 40 },   -- Alterac Mountains
    [1417] = { 30, 40 },   -- Arathi Highlands
    [1434] = { 30, 45 },   -- Stranglethorn Vale
    [1418] = { 35, 45 },   -- Badlands
    [1435] = { 35, 45 },   -- Swamp of Sorrows
    [1425] = { 40, 50 },   -- The Hinterlands
    [1427] = { 43, 50 },   -- Searing Gorge
    [1419] = { 45, 55 },   -- Blasted Lands
    [1428] = { 50, 58 },   -- Burning Steppes
    [1422] = { 50, 58 },   -- Western Plaguelands
    [1423] = { 53, 60 },   -- Eastern Plaguelands
    [1430] = { 55, 60 },   -- Deadwind Pass
    -- Kalimdor
    [1411] = { 1, 10 },    -- Durotar
    [1412] = { 1, 10 },    -- Mulgore
    [1438] = { 1, 10 },    -- Teldrassil
    [1413] = { 10, 25 },   -- The Barrens
    [1439] = { 10, 20 },   -- Darkshore
    [1442] = { 15, 27 },   -- Stonetalon Mountains
    [1440] = { 18, 30 },   -- Ashenvale
    [1441] = { 25, 35 },   -- Thousand Needles
    [1443] = { 30, 40 },   -- Desolace
    [1445] = { 35, 45 },   -- Dustwallow Marsh
    [1444] = { 40, 50 },   -- Feralas
    [1446] = { 40, 50 },   -- Tanaris
    [1447] = { 45, 55 },   -- Azshara
    [1448] = { 48, 55 },   -- Felwood
    [1449] = { 48, 55 },   -- Un'Goro Crater
    [1452] = { 53, 60 },   -- Winterspring
    [1451] = { 55, 60 },   -- Silithus
}

-- Lowercased names, "the " stripped, so a renamed id still resolves.
local BY_NAME = {
    ["dun morogh"] = { 1, 10 },
    ["elwynn forest"] = { 1, 10 },
    ["elwynn"] = { 1, 10 },
    ["tirisfal glades"] = { 1, 10 },
    ["tirisfal"] = { 1, 10 },
    ["westfall"] = { 10, 20 },
    ["loch modan"] = { 10, 20 },
    ["silverpine forest"] = { 10, 20 },
    ["silverpine"] = { 10, 20 },
    ["redridge mountains"] = { 15, 25 },
    ["redridge"] = { 15, 25 },
    ["duskwood"] = { 18, 30 },
    ["hillsbrad foothills"] = { 20, 30 },
    ["hillsbrad"] = { 20, 30 },
    ["wetlands"] = { 20, 30 },
    ["alterac mountains"] = { 30, 40 },
    ["alterac"] = { 30, 40 },
    ["arathi highlands"] = { 30, 40 },
    ["arathi"] = { 30, 40 },
    ["stranglethorn vale"] = { 30, 45 },
    ["stranglethorn"] = { 30, 45 },
    ["northern stranglethorn"] = { 30, 45 },
    ["cape of stranglethorn"] = { 30, 45 },
    ["badlands"] = { 35, 45 },
    ["swamp of sorrows"] = { 35, 45 },
    ["hinterlands"] = { 40, 50 },
    ["searing gorge"] = { 43, 50 },
    ["blasted lands"] = { 45, 55 },
    ["burning steppes"] = { 50, 58 },
    ["western plaguelands"] = { 50, 58 },
    ["eastern plaguelands"] = { 53, 60 },
    ["deadwind pass"] = { 55, 60 },
    ["durotar"] = { 1, 10 },
    ["mulgore"] = { 1, 10 },
    ["teldrassil"] = { 1, 10 },
    ["barrens"] = { 10, 25 },
    ["northern barrens"] = { 10, 20 },
    ["southern barrens"] = { 20, 25 },
    ["darkshore"] = { 10, 20 },
    ["stonetalon mountains"] = { 15, 27 },
    ["stonetalon"] = { 15, 27 },
    ["ashenvale"] = { 18, 30 },
    ["thousand needles"] = { 25, 35 },
    ["desolace"] = { 30, 40 },
    ["dustwallow marsh"] = { 35, 45 },
    ["dustwallow"] = { 35, 45 },
    ["feralas"] = { 40, 50 },
    ["tanaris"] = { 40, 50 },
    ["azshara"] = { 45, 55 },
    ["felwood"] = { 48, 55 },
    ["un'goro crater"] = { 48, 55 },
    ["ungoro crater"] = { 48, 55 },
    ["winterspring"] = { 53, 60 },
    ["silithus"] = { 55, 60 },
}

local function keyName(name)
    if type(name) ~= "string" then return nil end
    name = (QG.Plain and QG.Plain(name)) or (not (QG.IsSecret and QG.IsSecret(name)) and name) or nil
    if type(name) ~= "string" then return nil end
    local k = ((QG.SafeLower and QG.SafeLower(name)) or name:lower()):gsub("^the%s+", ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return k
end

QG.ZoneLevels = {}

function QG.ZoneLevels.ForName(name)
    local k = keyName(name)
    return k and BY_NAME[k] or nil
end

function QG.ZoneLevels.ForMap(id)
    if type(id) == "number" and BY_MAP[id] then return BY_MAP[id] end
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
    if info and info.name then return QG.ZoneLevels.ForName(info.name) end
    return nil
end

function QG.ZoneLevels.Text(range)
    if type(range) ~= "table" or not range[1] or not range[2] then return nil end
    return range[1] .. "-" .. range[2]
end
