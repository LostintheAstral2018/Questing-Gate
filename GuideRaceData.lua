-- Questing Gate illustrated guide coverage for the other Forever races.
-- Reuses our original race starters and faction continuations.
local _, QG = ...
local GF = QG.GuideFormat

local art = {
    [1411]="durotar", [1413]="barrens", [1417]="arathi",
    [1418]="badlands", [1419]="blasted_lands", [1420]="tirisfal",
    [1422]="western_plaguelands", [1423]="eastern_plaguelands", [1424]="hillsbrad",
    [1425]="hinterlands", [1428]="burning_steppes", [1431]="duskwood",
    [1432]="loch_modan", [1433]="redridge", [1434]="stranglethorn",
    [1435]="swamp_of_sorrows", [1436]="westfall", [1437]="wetlands",
    [1440]="ashenvale", [1441]="thousand_needles", [1442]="stonetalon",
    [1443]="desolace", [1444]="feralas", [1445]="dustwallow", [1446]="tanaris",
    [1447]="azshara", [1448]="felwood", [1449]="ungoro", [1451]="silithus",
    [1452]="winterspring",
}
local function addBook(key, name, race, side, starter, chapter, map, skyborne)
    local seal = side == "Alliance" and "seal_alliance" or "seal_horde"
    local entry = {
        key=key, title=name .. " 1-60 " .. side .. " Forever",
        race=race, side=side,
    }
    function entry.build()
        local guide = { key=key, title=entry.title, race=race, side=side, levels="1-60", img=seal, steps={} }
        local function append(steps, label, mapID)
            if not steps or #steps == 0 then return false end
            for i, raw in ipairs(steps) do
                local step, why = GF.CleanStep(raw, true)
                if not step then return false, why end
                if i == 1 then
                    step.zn = label
                    step.img = art[mapID] and "zone_" .. art[mapID] or seal
                end
                step.bookMap = mapID
                step.checkOffer = raw.checkOffer
                guide.steps[#guide.steps + 1] = step
            end
            return true
        end
        local route
        for _, r in ipairs(QG.GuideRoutes) do if r.key == starter then route = r; break end end
        if not route then return nil, "missing starter route" end
        local intro = skyborne or route.base or route.steps
        if not append(intro, chapter, map) then return nil, "invalid starter steps" end
        if skyborne then guide.startMap, guide.startCount = map, #guide.steps end
        local chain = QG.GuideChains[starter]
        if not chain or #chain == 0 then return nil, "missing continuation" end
        for _, blockKey in ipairs(chain) do
            local block = QG.GuideBlocks[blockKey]
            local blockSteps = block and QG.Guide._parseBlock(blockKey)
            if not (block and append(blockSteps, block.town, block.m)) then return nil, "invalid route block " .. blockKey end
        end
        return guide
    end
    QG.GuideBuiltins[#QG.GuideBuiltins + 1] = entry
end

addBook("qg_dwarf", "Dwarf", "Dwarf", "Alliance", "dunmorogh", "Coldridge Valley", 1426)
addBook("qg_gnome", "Gnome", "Gnome", "Alliance", "dunmorogh", "Coldridge Valley", 1426)
addBook("qg_nightelf", "Night Elf", "NightElf", "Alliance", "teldrassil", "Shadowglen", 1438)
addBook("qg_troll", "Troll", "Troll", "Horde", "durotar", "Valley of Trials", 1411)
addBook("qg_tauren", "Tauren", "Tauren", "Horde", "mulgore", "Camp Narache", 1412)
addBook("qg_undead", "Undead", "Scourge", "Horde", "tirisfal", "Deathknell", 1420)

-- Zephras quest IDs and giver/turn-in IDs checked against QuestieDB Forever
-- quest corrections and traces. Coordinates come from the installed provider.
-- Each row is quest, giver, finisher, then whether there is an objective step.
-- Negative entity IDs stand for game objects. Branch order follows recorded
-- quest relations, including both prerequisites where the database needs both.
local commonStart = {
    {92460,251362,251361},
    {92461,251361,251361,true}, {92462,251368,251368,true}, {92463,251368,251368,true},
    {92474,263113,251361,true}, {93552,251363,251363,true},
    {92464,251361,249363}, {92465,249363,249363,true}, {92469,249363,251361},
    {92471,251361,251366}, {92473,257551,257551,true}, {92470,251366,251366,true},
    {92472,251366,251523},
}
local village = {
    {92515,251993,251993,true}, {92553,251905,251905,true},
    {92516,251906,251906,true}, {93319,251906,251906,true},
    {92517,251523,251523,true}, {93036,251523,251904}, {92529,251904,257065},
    {92528,257065,251523,true}, {92550,251523,251523,true},
    {93926,251523,252155}, {93927,252155,251523,true},
}
local alliance = {
    {92701,251523,252383}, {92699,252383,252475}, {92727,253204,-581822,true},
    {92849,-581822,253284}, {92850,253284,253285,true}, {99260,253285,252475},
    {92840,252475,252475,true}, {92834,252475,252475,true}, {92860,252475,252383},
}
local horde = {
    {92579,251523,252383}, {92700,252383,251968}, {93735,251968,256083},
    {93737,256083,256083,true}, {93738,256083,251968}, {93746,251968,251968,true},
    {93740,251968,251968,true}, {92871,251968,252383},
}
local commonEnd = {
    {93320,252383,252378,true}, {92642,252378,252378,true}, {92645,252378,252378,true},
    {92880,252378,252383}, {92881,252383,252476}, {92643,252476,253372,true},
    {92644,253372,252476}, {94568,252476,252476,true}, {92640,252476,252383,true},
    {93065,252383,253844,true}, {92947,253844,253576,true}, {93958,253576,253590,true},
}
-- These two Horde quest records list Tauren, despite being linked to the
-- Windshaper chain. Show them as offers to check; never infer completion.
local checkOffers = {
    [92700]="If Valennia has no quest for you, follow the Horde story offered in Valanaar and check with Ayessa Dawnsinger.",
    [92646]="If Valennia has no quest for you, follow any Horde story quest offered here. Leave only when the game offers the departure.",
}
local travel = {
    [94946]="Take the skycutter to Dalaran.",
    [94947]="Use the Skyborne portal to Stormwind.",
    [95349]="Take the skycutter to Mulgore.",
    [95350]="Continue to Orgrimmar to meet Thrall.",
}
local function skyStart(side)
    local ally = side == "Alliance"
    local steps = {}
    local function add(rows)
        for _, r in ipairs(rows) do
            local q, giver, turnin, objective = unpack(r)
            local check = not ally and checkOffers[q]
            steps[#steps + 1] = { k="A", q=q, n=math.abs(giver), nk=giver < 0 and "object" or "npc", fv=1, checkOffer=check }
            if objective then steps[#steps + 1] = { k="C", q=q, m=2521, fv=1, checkOffer=check } end
            steps[#steps + 1] = { k="T", q=q, n=math.abs(turnin), nk=turnin < 0 and "object" or "npc", fv=1, checkOffer=check, t=travel[q] }
        end
    end
    add(commonStart)
    add(ally and {{93461,251523,251523,true},{92596,251903,251903,true},{94413,251903,251903,true}}
        or {{92514,251523,251523,true},{92595,251902,251902,true},{94411,251902,251902,true}})
    add(village)
    add(ally and alliance or horde)
    add(commonEnd)
    add(ally and {{93835,253590,252475,true},{94369,252475,252476,true},{93089,252476,252475},
                 {94946,252475,259084},{94947,259084,1748}}
        or {{92646,253590,251968,true},{93836,251968,252476,true},{93090,252476,251968},
            {95349,251968,259119},{95350,259119,4949}})
    return steps
end

addBook("qg_skyborne_alliance", "Skyborne", "Skyborne", "Alliance", "elwynn", "Zephras Isle", 2521, skyStart("Alliance"))
addBook("qg_skyborne_horde", "Skyborne", "Skyborne", "Horde", "mulgore", "Zephras Isle", 2521, skyStart("Horde"))
