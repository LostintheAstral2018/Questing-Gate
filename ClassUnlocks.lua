-- Selected class quest lines. Verified against QuestieDB 1.1.4 Forever.
-- These labels describe quest lines. Quest details determine actual rewards.
local _, QG = ...

local lines = {
    {1, "Defense training", {1498, 1505, 1639, 1640, 1665}},
    {1, "Berserker Stance line", {1718, 1719}},
    {1, "Whirlwind weapon", {1792}},
    {2, "Tome of Divinity", {1641, 1642, 1643, 1644, 1645, 1646, 1647, 1648,
        1778, 1779, 1780, 1781, 1783, 1784, 1785, 1786, 1787, 1788, 1789, 1790}},
    {2, "Paladin steed", {94971}},
    {2, "Judgment and Redemption", {7647}},
    {4, "Pet taming and training", {6061, 6062, 6063, 6064, 6081, 6082, 6083, 6084, 6085, 6086, 6087, 6088, 6089,
        6101, 6102, 6103, 94007, 94013, 94050, 94792, 94793, 94863, 94864, 94978, 94979}},
    {8, "Poison training line", {2359, 2360, 2458, 2478, 2607, 2608, 2609}},
    {16, "Priest healing training", {5621, 5624, 5625, 5648, 5650}},
    {16, "Desperate Prayer line", {5634, 5635, 5636, 5637, 5638, 5639, 5640}},
    {16, "Shadowguard line", {5642, 5643, 5680}},
    {16, "Hex of Weakness line", {5652, 5654, 5655, 5656, 5657}},
    {16, "Touch of Weakness line", {5658, 5660, 5661, 5662, 5663}},
    {16, "Elune's Grace line", {5672, 5673, 5674, 5675}},
    {16, "Arcane Feedback line", {5676, 5677, 5678}},
    {64, "Earth totem line", {1516, 1517, 1518, 1519, 1520, 1521, 92466, 92467, 92468, 94373, 94374, 94375, 96243}},
    {64, "Fire totem line", {1522, 1523, 1524, 1525, 1526, 1527, 2983, 2984, 94449, 94465, 94466, 94467, 94468,
        97243, 97244, 97245, 97257, 98517}},
    {64, "Water totem line", {63, 96, 100, 220, 1528, 1529, 1530, 1534, 1535, 1536, 2985, 2986,
        94494, 94495, 94497, 94499, 94500, 94501, 94502, 94503, 94505}},
    {64, "Air totem line", {1531, 1532, 94789}},
    {128, "Class wand line", {1947, 1951, 1952}},
    {256, "Voidwalker binding", {1471, 1504, 1689}},
    {256, "Succubus binding", {1474, 1513, 1739}},
    {256, "Incubus binding", {65597, 65603, 65604}},
    {256, "Felhunter binding", {1758, 1795, 1801, 1802, 1803, 1804, 1805}},
    {256, "Felsteed line", {3631, 4487, 4488, 4489, 4490}},
    {256, "Dreadsteed line", {7631}},
    {1024, "Bear Form line", {5929, 5930, 6001, 6002}},
    {1024, "Aquatic Form line", {28, 29, 30, 31, 272, 5061}},
    {1024, "Lessons Anew", {6121, 6126}},
}

local byQuest = {}
for _, line in ipairs(lines) do
    local classMask, title, ids = line[1], line[2], line[3]
    for _, id in ipairs(ids) do byQuest[id] = { classMask = classMask, title = title } end
end
QG.ClassUnlocks = byQuest
