-- Questing Gate - Guide format QGG2 (illustrated guides hotfix, beta.33.6).
--
-- QGG2 is QGG1 plus a few optional fields. Every QGG1 guide still reads
-- exactly as before; a guide that uses none of the new fields is still
-- written out as QGG1, so older Questing Gate versions can import it.
--
--   QGG2:<adler32>:<header>#<step>;<step>;...
--
-- New header fields:  img (cover picture), side (Alliance / Horde / Any),
--                     race (a playable race name)
-- New step fields:    img  a picture shipped with Questing Gate (by name)
--                     cap  a short caption under the picture
--                     zn   the zone this picture introduces
--                     cl   classes the step is for, e.g. cl=WARRIOR+MAGE
--                     ob   objective numbers this step covers, e.g. ob=1+3
--                     wp   extra waypoints, e.g. wp=1429:0.41:0.66+1429:0.5:0.6
--
-- A shared guide is plain data. Importing never runs anything and never
-- loads a file path from the text: a picture is a name that must match a
-- picture Questing Gate ships (Media/guides). Notes lose any colour, link
-- or texture codes. Anything that does not check out is dropped, and a
-- guide whose steps are broken is refused with the reason.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local GF = {}
QG.GuideFormat = GF

GF.MAX_STEPS = 4000
GF.MAX_TEXT = 200000
GF.NOTE_MAX, GF.TITLE_MAX, GF.CAP_MAX, GF.ZONE_MAX = 80, 40, 60, 40
GF.MAX_WP, GF.MAX_OB = 8, 10
GF.KINDS = { A = 1, C = 1, T = 1, B = 1, H = 1, G = 1, L = 1, F = 1, D = 1, N = 1 }
GF.CLASSES = { WARRIOR = 1, PALADIN = 1, HUNTER = 1, ROGUE = 1, PRIEST = 1, SHAMAN = 1, MAGE = 1, WARLOCK = 1, DRUID = 1 }
GF.SIDES = { Alliance = 1, Horde = 1, Any = 1 }
GF.RACES = { Human = 1, Dwarf = 1, NightElf = 1, Gnome = 1, Orc = 1, Scourge = 1, Tauren = 1, Troll = 1, Skyborne = 1 }
GF.DUNGEONS = {
    rfc = "Ragefire Chasm", wc = "Wailing Caverns", dm = "the Deadmines", sfk = "Shadowfang Keep",
    bfd = "Blackfathom Deeps", stocks = "the Stockade", gnomer = "Gnomeregan", rfk = "Razorfen Kraul",
    sm = "the Scarlet Monastery", rfd = "Razorfen Downs", ulda = "Uldaman", zf = "Zul'Farrak",
    mara = "Maraudon", st = "the Sunken Temple", brd = "Blackrock Depths", brs = "Blackrock Spire",
    dme = "Dire Maul", strat = "Stratholme", scholo = "Scholomance",
}
GF.ADVICE = {
    train = "Train new spells at your class trainer.",
    talent = "Spend your talent points.", talents = "Spend your talent points.",
    hearth = "Your hearthstone is ready here.",
    prof = "Professions: two gathering skills, plus First Aid.",
    gear = "Gear: a town vendor weapon is worth it now.",
    bags = "Bags: two 6-slot bags from the goods vendor.",
    upgrade = "Gear: check the auction house for upgrades.",
    mount = "Level 40: a riding trainer can teach you to ride.",
    boat = "Other continent: take a boat or zeppelin.",
    fly = "Flight master in town: learn the flight path.",
}

-- Pictures Questing Gate ships, by name -> texture under media\guides.
-- Width / height are the painted area in texels (the rest is padding).
GF.PICTURES = {}
local PIC_DIR = "Interface\\AddOns\\QuestingGate\\media\\guides\\"
GF.PIC_DIR = PIC_DIR
local ZONES = {
    "northshire", "elwynn", "valley_of_trials", "durotar", "westfall", "loch_modan", "redridge", "duskwood",
    "wetlands", "ashenvale", "hillsbrad", "thousand_needles", "desolace", "stranglethorn", "dustwallow",
    "feralas", "tanaris", "hinterlands", "ungoro", "azshara", "felwood", "blasted_lands", "burning_steppes",
    "western_plaguelands", "eastern_plaguelands", "winterspring", "silithus", "barrens", "stonetalon",
    "arathi", "badlands", "swamp_of_sorrows", "tirisfal",
}
for _, z in ipairs(ZONES) do GF.PICTURES["zone_" .. z] = { file = PIC_DIR .. "zone_" .. z, w = 256, h = 128, kind = "zone" } end
GF.PICTURES.seal_alliance = { file = PIC_DIR .. "seal_alliance", w = 128, h = 128, kind = "seal" }
GF.PICTURES.seal_horde = { file = PIC_DIR .. "seal_horde", w = 128, h = 128, kind = "seal" }
GF.ZONE_KEYS = ZONES

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end

function GF.Clean(s, max)
    if type(s) ~= "string" then return nil end
    s = s:gsub("|", ""):gsub("[%c]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    max = max or GF.NOTE_MAX
    if #s > max then
        s = s:sub(1, max)
        -- never leave half of a multi-byte (UTF-8) letter at the end
        local n = #s
        local i = n
        while i > 0 and i > n - 4 do
            local c = s:byte(i)
            if c < 0x80 then break end
            if c >= 0xC0 then
                local need = c >= 0xF0 and 4 or c >= 0xE0 and 3 or 2
                if n - i + 1 < need then s = s:sub(1, i - 1) end
                break
            end
            i = i - 1
        end
    end
    return s ~= "" and s or nil
end

local function enc(s)
    return (tostring(s):gsub("[^%w%.'!?()%-]", function(c) return string.format("%%%02X", c:byte()) end))
end
local function dec(s)
    return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end
GF._enc, GF._dec = enc, dec

function GF.Sum(s)
    local a, b = 1, 0
    local n, i = #s, 1
    while i <= n do
        local j = math.min(n, i + 3999)
        local bytes = { s:byte(i, j) }
        for k = 1, #bytes do
            a = (a + bytes[k]) % 65521
            b = (b + a) % 65521
        end
        i = j + 1
    end
    return string.format("%08x", b * 65536 + a)
end

------------------------------------------------------------------------
-- Fields
------------------------------------------------------------------------
local FIELDS = {
    q = { "int", 1, 999999 }, n = { "int", 1, 99999999 }, m = { "int", 1, 99999 }, lv = { "int", 1, 80 },
    x = { "frac" }, y = { "frac" }, hx = { "frac" }, hy = { "frac" }, ml = { "int", 1, 80 },
    u = { "flag" }, fv = { "flag" },
    nk = { "enum", { npc = 1, object = 1 } }, w = { "pat", "^[pse]+$" },
    dg = { "dungeon" }, adv = { "adv" },
    t = { "text" }, to = { "text" }, town = { "text" },
    -- QGG2
    img = { "pic" }, cap = { "text", 60 }, zn = { "text", 40 },
    cl = { "classes" }, ob = { "obs" }, wp = { "wps" }, ot = { "texts", 48 },
}
GF.FIELDS = FIELDS
GF.NEW = { img = 1, cap = 1, zn = 1, cl = 1, ob = 1, wp = 1, ot = 1 }
GF.TEXT = { t = 1, to = 1, town = 1, cap = 1, zn = 1 }
local ORDER1 = { "q", "n", "nk", "m", "x", "y", "hx", "hy", "lv", "ml", "u", "fv", "w", "dg", "to", "town", "t", "adv" }
local ORDER2 = { "q", "n", "nk", "m", "x", "y", "hx", "hy", "lv", "ml", "u", "fv", "w", "dg", "to", "town", "t", "adv",
                 "img", "cap", "zn", "cl", "ob", "wp", "ot" }
GF.ORDER1, GF.ORDER2 = ORDER1, ORDER2

local function knownAdvice(k)
    if GF.ADVICE[k] then return true end
    local GD = QG.Guide
    return GD and GD.ADVICE and GD.ADVICE[k] ~= nil or false
end
local function knownDungeon(k)
    if GF.DUNGEONS[k] then return true end
    local DG = QG.Dungeons
    for _, g in ipairs((DG and DG.LIST) or {}) do if g.key == k then return true end end
    return false
end

local function frac(raw)
    local v = tonumber(raw)
    if v and v >= 0 and v <= 1 then return math.floor(v * 10000 + 0.5) / 10000 end
end

-- value (text or table) -> checked value, or nil (dropped)
local function check(key, raw)
    local f = FIELDS[key]
    if not f or raw == nil then return nil end
    local kind = f[1]
    if kind == "int" then
        local v = tonumber(raw)
        if v and v == math.floor(v) and v >= f[2] and v <= f[3] then return v end
    elseif kind == "frac" then
        return frac(raw)
    elseif kind == "flag" then
        if raw == "1" or raw == 1 or raw == true then return 1 end
    elseif kind == "enum" then
        if type(raw) == "string" and f[2][raw] then return raw end
    elseif kind == "pat" then
        if type(raw) == "string" and #raw <= 3 and raw:match(f[2]) then return raw end
    elseif kind == "dungeon" then
        if type(raw) == "string" and knownDungeon(raw) then return raw end
    elseif kind == "adv" then
        if type(raw) == "table" then raw = table.concat(raw, "+") end
        local out = {}
        for w in tostring(raw):gmatch("[^+]+") do if knownAdvice(w) and #out < 4 then out[#out + 1] = w end end
        if #out > 0 then return out end
    elseif kind == "text" then
        return GF.Clean(type(raw) == "string" and raw or nil, f[2] or GF.NOTE_MAX)
    elseif kind == "pic" then
        if type(raw) == "string" and #raw <= 32 and raw:match("^[%l%d_]+$") and GF.PICTURES[raw] then return raw end
    elseif kind == "classes" then
        if type(raw) == "table" then raw = table.concat(raw, "+") end
        if type(raw) ~= "string" or #raw > 120 then return nil end
        local out, seen = {}, {}
        for w in raw:gmatch("[^+]+") do
            w = w:upper()
            if GF.CLASSES[w] and not seen[w] then seen[w] = true; out[#out + 1] = w end
        end
        if #out > 0 then return out end
        return false            -- given, but no class we know: the step is broken
    elseif kind == "obs" then
        if type(raw) == "table" then raw = table.concat(raw, "+") end
        if type(raw) ~= "string" and type(raw) ~= "number" then return nil end
        local out, seen = {}, {}
        for w in tostring(raw):gmatch("[^+]+") do
            local v = tonumber(w)
            if v and v == math.floor(v) and v >= 1 and v <= GF.MAX_OB and not seen[v] then seen[v] = true; out[#out + 1] = v end
        end
        if #out > 0 then return out end
    elseif kind == "texts" then
        -- objective names for the checkboxes: plain text or "a+b" (each %-encoded)
        local list = {}
        if type(raw) == "table" then
            for _, w in ipairs(raw) do list[#list + 1] = w end
        elseif type(raw) == "string" and #raw <= 1200 then
            for w in raw:gmatch("[^+]+") do list[#list + 1] = dec(w) end
        else
            return nil
        end
        local out = {}
        for _, w in ipairs(list) do
            local c = GF.Clean(type(w) == "string" and w or nil, f[2])
            if c and #out < GF.MAX_OB then out[#out + 1] = c end
        end
        if #out > 0 then return out end
    elseif kind == "wps" then
        local list = {}
        if type(raw) == "table" then
            for _, p in ipairs(raw) do
                if type(p) == "table" then list[#list + 1] = (p.m or p[1] or "") .. ":" .. (p.x or p[2] or "") .. ":" .. (p.y or p[3] or "") end
            end
        elseif type(raw) == "string" and #raw <= 400 then
            for w in raw:gmatch("[^+]+") do list[#list + 1] = w end
        else
            return nil
        end
        local out = {}
        for _, w in ipairs(list) do
            local m, x, y = tostring(w):match("^(%d+):([%d%.]+):([%d%.]+)$")
            m, x, y = tonumber(m), frac(x), frac(y)
            if m and m >= 1 and m <= 99999 and x and y and #out < GF.MAX_WP then out[#out + 1] = { m = m, x = x, y = y } end
        end
        if #out > 0 then return out end
    end
    return nil
end
GF._check = check

local function complete(s)
    local k = s.k
    if k == "A" or k == "T" then return s.q ~= nil and s.n ~= nil end
    if k == "C" then return s.q ~= nil end
    if k == "B" or k == "H" then return s.n ~= nil end
    if k == "G" then return s.m ~= nil end
    if k == "L" then return s.lv ~= nil end
    if k == "F" then return s.n ~= nil or s.m ~= nil end
    if k == "D" then return s.dg ~= nil end
    if k == "N" then return s.t ~= nil or s.img ~= nil end
    return false
end
GF._complete = complete

-- A clean copy of a step: known fields only. nil if it is not a step;
-- false + reason if it is broken.
function GF.CleanStep(st, allowNew)
    if type(st) ~= "table" or not GF.KINDS[st.k] then return nil, "not a guide step" end
    local s = { k = st.k, cg = true }
    for _, key in ipairs(allowNew == false and ORDER1 or ORDER2) do
        local v = st[key]
        if v ~= nil then
            local c = check(key, v)
            if c == false then return nil, "lists no class we know" end
            if c ~= nil then s[key] = c end
        end
    end
    if not complete(s) then return nil, "is missing what it needs (" .. s.k .. ")" end
    return s
end

local function usesNew(g)
    if g.img or g.side or g.race then return true end
    for _, s in ipairs(g.steps or {}) do
        for key in pairs(GF.NEW) do if s[key] ~= nil then return true end end
    end
    return false
end
GF.UsesNew = usesNew

local function fmtNum(v)
    if type(v) == "number" and v ~= math.floor(v) then
        local t = string.format("%.4f", v):gsub("0+$", ""):gsub("%.$", "")
        return t
    end
    return tostring(v)
end

local function stepText(s, order)
    local parts = { s.k }
    for _, key in ipairs(order) do
        local v = s[key]
        if v ~= nil then
            if key == "adv" or key == "cl" or key == "ob" then v = table.concat(v, "+")
            elseif key == "wp" then
                local pts = {}
                for i, p in ipairs(v) do pts[i] = p.m .. ":" .. fmtNum(p.x) .. ":" .. fmtNum(p.y) end
                v = table.concat(pts, "+")
            elseif key == "ot" then
                local e = {}
                for i, w in ipairs(v) do e[i] = enc(w) end
                v = table.concat(e, "+")
            elseif GF.TEXT[key] then v = enc(v)
            else v = fmtNum(v) end
            parts[#parts + 1] = key .. "=" .. tostring(v)
        end
    end
    return table.concat(parts, ",")
end

-- guide -> share text. QGG1 when nothing new is used (older versions read it).
function GF.Export(g, force2)
    if type(g) ~= "table" then return nil end
    local v2 = force2 or usesNew(g)
    local head = "title=" .. enc(g.title or "My guide") .. ",levels=" .. enc(g.levels or "") .. ",author=" .. enc(g.author or "")
    if v2 then
        if g.side then head = head .. ",side=" .. enc(g.side) end
        if g.race then head = head .. ",race=" .. enc(g.race) end
        if g.img then head = head .. ",img=" .. enc(g.img) end
    end
    local st = {}
    for i, s in ipairs(g.steps or {}) do st[i] = stepText(s, v2 and ORDER2 or ORDER1) end
    local payload = head .. "#" .. table.concat(st, ";")
    return (v2 and "QGG2:" or "QGG1:") .. GF.Sum(payload) .. ":" .. payload
end

-- text -> guide, or nil and the reason (plain words). Reads QGG1 and QGG2.
function GF.Import(text)
    text = plain(text)
    if type(text) ~= "string" or text == "" then return nil, "nothing to import." end
    if #text > GF.MAX_TEXT + 64 then return nil, "that text is too long to be a guide." end
    text = text:gsub("%s+", "")
    local ver, sum, payload = text:match("^QGG([12]):(%x%x%x%x%x%x%x%x):(.+)$")
    if not ver then return nil, "that is not a Questing Gate guide (it should start with QGG1: or QGG2:)." end
    if GF.Sum(payload) ~= sum:lower() then return nil, "the guide text is incomplete or was changed (copy all of it, then paste again)." end
    local head, body = payload:match("^([^#]*)#(.*)$")
    if not head then return nil, "the guide text is missing its steps." end
    local v2 = ver == "2"
    local g = { steps = {}, format = v2 and 2 or 1 }
    for key, v in head:gmatch("(%a+)=([^,]*)") do
        if key == "title" then g.title = GF.Clean(dec(v), GF.TITLE_MAX)
        elseif key == "levels" then g.levels = GF.Clean(dec(v), 12)
        elseif key == "author" then g.author = GF.Clean(dec(v), 24)
        elseif v2 and key == "side" then v = dec(v); if GF.SIDES[v] then g.side = v end
        elseif v2 and key == "race" then v = dec(v); if GF.RACES[v] then g.race = v end
        elseif v2 and key == "img" then g.img = check("img", dec(v)) end
    end
    g.title = g.title or "Imported guide"
    if g.levels and not g.levels:match("^%d+%-?%d*$") then g.levels = nil end
    local n = 0
    for chunk in body:gmatch("[^;]+") do
        n = n + 1
        if n > GF.MAX_STEPS then return nil, "a guide can hold at most " .. GF.MAX_STEPS .. " steps." end
        local k = chunk:match("^(%a)")
        if not (k and GF.KINDS[k] and (#chunk == 1 or chunk:sub(2, 2) == ",")) then return nil, "step " .. n .. " is not a guide step." end
        local raw = { k = k }
        for key, v in chunk:gmatch(",(%a+)=([^,]*)") do
            if FIELDS[key] and (v2 or not GF.NEW[key]) then
                if GF.TEXT[key] then v = dec(v) end
                raw[key] = v
            end
        end
        local s, why = GF.CleanStep(raw, v2)
        if not s then return nil, "step " .. n .. " " .. tostring(why) .. "." end
        g.steps[n] = s
    end
    if n == 0 then return nil, "the guide has no steps." end
    return g
end

------------------------------------------------------------------------
-- Reading a guide
------------------------------------------------------------------------
-- Does this step apply to a player of this class (token, e.g. "MAGE")?
function GF.ForClass(s, class)
    if not (s and s.cl) then return true end
    if type(class) ~= "string" then return true end   -- unknown class: show everything
    for _, c in ipairs(s.cl) do if c == class then return true end end
    return false
end

-- The step's places: its own spot, the quieter spot, then extra waypoints.
function GF.Points(s)
    local out = {}
    if not s then return out end
    local function add(m, x, y, tag)
        if not (m and x and y) then return end
        for _, p in ipairs(out) do if p.m == m and math.abs(p.x - x) < 0.002 and math.abs(p.y - y) < 0.002 then return end end
        if #out < GF.MAX_WP + 2 then out[#out + 1] = { m = m, x = x, y = y, tag = tag } end
    end
    add(s.m, s.x, s.y, "main")
    add(s.m, s.hx, s.hy, "quiet")
    for _, p in ipairs(s.wp or {}) do add(p.m, p.x, p.y, "extra") end
    return out
end

function GF.Picture(name)
    return name and GF.PICTURES[name] or nil
end
