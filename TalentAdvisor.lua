-- Questing Gate - Talent advisor (2.0.2, Week 13).
-- Beyond the "you have a point" reminder: a simple suggestion of where a
-- point might go, from a well-trodden leveling path for your class. It
-- follows the tree you already put the most points in. Guide only: this
-- file never learns, previews or spends a talent and never opens the
-- talent window. Setting: talentAdvisor.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local TA = {}
QG.TalentAdvisor = TA

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end
local function plainNum(v) return tonumber(plain(v)) end
local function plainStr(v) v = plain(v); return type(v) == "string" and v ~= "" and v or nil end

-- Leveling paths (Classic talent names, in the order to take them).
TA.PLANS = {
    WARRIOR = { "Improved Heroic Strike", "Deflection", "Tactical Mastery", "Improved Overpower",
        "Anger Management", "Deep Wounds", "Two-Handed Weapon Specialization", "Impale",
        "Sweeping Strikes", "Axe Specialization", "Improved Hamstring", "Mortal Strike",
        "Cruelty", "Unbridled Wrath", "Improved Battle Shout" },
    MAGE = { "Improved Frostbolt", "Elemental Precision", "Ice Shards", "Permafrost", "Piercing Ice",
        "Improved Blizzard", "Cold Snap", "Frost Channeling", "Shatter", "Ice Block",
        "Improved Cone of Cold", "Winter's Chill", "Ice Barrier",
        "Arcane Subtlety", "Arcane Focus", "Improved Arcane Missiles", "Arcane Concentration" },
    PRIEST = { "Spirit Tap", "Improved Shadow Word: Pain", "Shadow Focus", "Mind Flay",
        "Improved Mind Blast", "Shadow Weaving", "Vampiric Embrace", "Shadow Reach", "Darkness",
        "Shadowform", "Wand Specialization", "Improved Power Word: Fortitude", "Meditation" },
    ROGUE = { "Improved Sinister Strike", "Lightning Reflexes", "Precision", "Deflection", "Riposte",
        "Dual Wield Specialization", "Blade Flurry", "Sword Specialization", "Weapon Expertise",
        "Aggression", "Adrenaline Rush", "Malice", "Ruthlessness", "Improved Slice and Dice",
        "Relentless Strikes" },
    HUNTER = { "Improved Aspect of the Hawk", "Endurance Training", "Thick Hide", "Unleashed Fury",
        "Ferocity", "Intimidation", "Bestial Discipline", "Spirit Bond", "Frenzy", "Bestial Wrath",
        "Lethal Shots", "Efficiency", "Aimed Shot" },
    WARLOCK = { "Improved Corruption", "Suppression", "Improved Life Tap", "Improved Drain Soul",
        "Fel Concentration", "Amplify Curse", "Improved Curse of Agony", "Nightfall", "Grim Reach",
        "Siphon Life", "Shadow Mastery", "Dark Pact", "Improved Healthstone", "Demonic Embrace" },
    PALADIN = { "Benediction", "Improved Judgement", "Improved Seal of the Crusader", "Seal of Command",
        "Conviction", "Vindication", "Pursuit of Justice", "Eye for an Eye",
        "Two-Handed Weapon Specialization", "Sanctity Aura", "Vengeance", "Repentance",
        "Divine Strength", "Divine Intellect" },
    SHAMAN = { "Ancestral Knowledge", "Thundering Strikes", "Improved Ghost Wolf",
        "Two-Handed Axes and Maces", "Enhancing Totems", "Flurry", "Elemental Weapons", "Parry",
        "Toughness", "Weapon Mastery", "Stormstrike", "Anticipation" },
    DRUID = { "Ferocity", "Thick Hide", "Sharpened Claws", "Feral Charge", "Feline Swiftness",
        "Predatory Strikes", "Blood Frenzy", "Primal Fury", "Savage Fury", "Faerie Fire (Feral)",
        "Heart of the Wild", "Leader of the Pack", "Feral Instinct", "Improved Shred" },
}

function TA.On() return QG:Get("talentAdvisor") and true or false end

local function classToken()
    if not UnitClass then return nil end
    local ok, _, token = QG.SV(pcall(UnitClass, "player"))
    return ok and plainStr(token) or nil
end

------------------------------------------------------------------------
-- Read the talent trees (read-only API calls)
------------------------------------------------------------------------
function TA.Read()
    local tabs = {}
    local nt = rawget(_G, "GetNumTalentTabs")
    local ni, ti, gi, gp = rawget(_G, "GetNumTalents"), rawget(_G, "GetTalentTabInfo"),
        rawget(_G, "GetTalentInfo"), rawget(_G, "GetTalentPrereqs")
    if not (nt and ni and gi) then return tabs end
    local ok, n = pcall(nt)
    n = ok and plainNum(n) or 0
    for t = 1, math.min(n, 5) do
        local tab = { index = t, talents = {}, spent = 0, at = {} }
        if ti then
            local okT, a, b = pcall(ti, t)
            -- Classic: name, icon, points, background. Some clients: id, name, ...
            tab.name = okT and (plainStr(type(a) == "string" and a or b)) or nil
        end
        local okN, cnt = pcall(ni, t)
        cnt = okN and plainNum(cnt) or 0
        for i = 1, math.min(cnt, 40) do
            local okI, name, _, tier, col, rank, maxRank = pcall(gi, t, i)
            name, tier, col, rank, maxRank = okI and plainStr(name), plainNum(tier), plainNum(col), plainNum(rank), plainNum(maxRank)
            if name and tier and col and rank and maxRank then
                local tal = { tab = t, index = i, name = name, tier = tier, col = col, rank = rank, max = maxRank }
                if gp then
                    local okP, pt, pc = pcall(gp, t, i)
                    pt, pc = okP and plainNum(pt), plainNum(pc)
                    if pt and pc then tal.req = { tier = pt, col = pc } end
                end
                tab.talents[#tab.talents + 1] = tal
                tab.at[tier .. ":" .. col] = tal
                tab.spent = tab.spent + rank
            end
        end
        tabs[#tabs + 1] = tab
    end
    return tabs
end

-- Can one more point go into tal right now (given plan-so-far ranks)?
local function canTake(tab, tal, plus)
    local rank = tal.rank + (plus[tal] or 0)
    if rank >= tal.max then return false end
    local spent = tab.spent
    for t2, p in pairs(plus) do if t2.tab == tab.index then spent = spent + p end end
    if spent < (tal.tier - 1) * 5 then return false end
    if tal.req then
        local r = tab.at[tal.req.tier .. ":" .. tal.req.col]
        if r and (r.rank + (plus[r] or 0)) < r.max then return false end
    end
    return true
end

local function mainTab(tabs)
    local best
    for _, tab in ipairs(tabs) do
        if tab.spent > 0 and (not best or tab.spent > best.spent) then best = tab end
    end
    return best
end

-- Next n points: { {name, tree, rank, max, tab, index}, ... } (rank is after the point).
function TA.Suggest(n, tabs, class)
    n = math.max(0, math.min(tonumber(n) or 1, 61))
    tabs = tabs or TA.Read()
    class = class or classToken()
    local out = {}
    if n == 0 or #tabs == 0 then return out end
    local byName = {}
    for _, tab in ipairs(tabs) do
        for _, tal in ipairs(tab.talents) do
            byName[tal.name] = byName[tal.name] or {}
            table.insert(byName[tal.name], tal)
        end
    end
    -- Plan order, but talents in the tree you already favor come first.
    local main = mainTab(tabs)
    local order, rest = {}, {}
    for _, name in ipairs(TA.PLANS[class or ""] or {}) do
        for _, tal in ipairs(byName[name] or {}) do
            if not main or tal.tab == main.index then order[#order + 1] = tal else rest[#rest + 1] = tal end
        end
    end
    for _, tal in ipairs(rest) do order[#order + 1] = tal end
    local plus = {}
    local function take(tal)
        plus[tal] = (plus[tal] or 0) + 1
        out[#out + 1] = { name = tal.name, tree = tabs[tal.tab].name, rank = tal.rank + plus[tal],
            max = tal.max, tab = tal.tab, index = tal.index }
    end
    while #out < n do
        local picked
        for _, tal in ipairs(order) do
            if canTake(tabs[tal.tab], tal, plus) then picked = tal; break end
        end
        if not picked then
            -- Fallback: lowest tier open talent in your main tree (or the first tree).
            local tab = mainTab(tabs) or tabs[1]
            local cands = {}
            for _, t2 in ipairs({ tab }) do
                for _, tal in ipairs(t2.talents) do if canTake(t2, tal, plus) then cands[#cands + 1] = tal end end
            end
            if #cands == 0 then
                for _, t2 in ipairs(tabs) do
                    for _, tal in ipairs(t2.talents) do if canTake(t2, tal, plus) then cands[#cands + 1] = tal end end
                end
            end
            table.sort(cands, function(a, b)
                if a.tier ~= b.tier then return a.tier < b.tier end
                if a.tab ~= b.tab then return a.tab < b.tab end
                return a.col < b.col
            end)
            picked = cands[1]
        end
        if not picked then break end
        take(picked)
    end
    return out
end

-- "Deflection (Arms 2/5), Tactical Mastery (Arms 1/5)" — repeated picks merged.
function TA.Format(list, maxItems)
    local merged, idx = {}, {}
    for _, s in ipairs(list) do
        local k = s.tab .. ":" .. s.index
        if idx[k] then merged[idx[k]].rank = s.rank
        else merged[#merged + 1] = { name = s.name, tree = s.tree, rank = s.rank, max = s.max }; idx[k] = #merged end
    end
    local parts = {}
    for i, m in ipairs(merged) do
        if maxItems and i > maxItems then parts[#parts + 1] = "+" .. (#merged - maxItems) .. " more"; break end
        parts[#parts + 1] = m.name .. " (" .. (m.tree and (m.tree .. " ") or "") .. m.rank .. "/" .. m.max .. ")"
    end
    return table.concat(parts, ", ")
end

-- Short text for the reminder: nil when off or nothing to suggest.
function TA.SuggestText(n)
    if not TA.On() then return nil end
    local ok, list = pcall(TA.Suggest, n)
    if not ok or type(list) ~= "table" or #list == 0 then return nil end
    return "Suggested: " .. TA.Format(list, 3) .. "."
end

-- "/qg talents"
function TA.Report()
    local R = QG.TalentReminder
    local n = R and R.Unspent and R.Unspent() or 0
    if n <= 0 then QG:Print("no unspent talent points right now."); return nil end
    local list = TA.Suggest(n)
    if #list == 0 then QG:Print("no talent suggestion for this character yet."); return nil end
    local text = "for your " .. n .. " point" .. (n == 1 and "" or "s") .. ": " .. TA.Format(list) .. ". A guide only; you choose."
    QG:Print(text)
    return text
end
