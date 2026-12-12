-- Questing Gate - Target helper and target card (2.0.3, Week 15).
-- For the quest you are on (the tracker's top quest, or the one you
-- picked), a small card shows what the quest needs:
--   * the mob or NPC's model, the objective and your progress
--   * the nearest places it stands, with distance and direction
--   * for loot: the item, how often it drops and from whom (and who sells it)
-- and a "Target" button (also a key binding: Questing Gate > Target quest
-- mob). The button is a secure action button running /targetexact on the
-- closest needed names. It only targets when YOU click it or press the
-- key; Questing Gate never targets anything by itself. The names on the
-- button change only out of combat (the game forbids it in combat); in a
-- fight the button keeps working with the names it had. The card is never
-- shown, hidden or moved in combat either: changes wait for the fight to end.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...

local TG = {}
QG.Target = TG

local GOLD = QG.COLORS.gold
local GOLD_TEXT = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
local ICE = QG.COLORS.trivial or { 0.82, 0.90, 1.00 }

TG.MAX_NAMES = 3          -- names on the button (closest last = tried last, wins)
TG.MAX_NEARBY = 4         -- lines in the card
TG.MAX_SPAWNS = 300       -- spawns looked at per NPC (perf)
TG.TICK = 2.0             -- distance refresh while the card is up
TG.refreshes = 0          -- full refreshes (tests / perf)

BINDING_HEADER_QUESTINGGATE = BINDING_HEADER_QUESTINGGATE or "Questing Gate"
_G["BINDING_NAME_CLICK QuestingGateTargetButton:LeftButton"] = "Target quest mob"

local function plain(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end
local function plainNum(v) return tonumber(plain(v)) end
local function text(v)
    v = plain(v)
    if v ~= nil and QG.AsText then v = QG.AsText(v) end
    return type(v) == "string" and v ~= "" and v or nil
end
local function inCombat() return InCombatLockdown and InCombatLockdown() and true or false end

function TG.On() return QG:Get("targetHelper") and true or false end

------------------------------------------------------------------------
-- The game's own objective line for one target ("Defias Trapper slain: 3/15").
-- Matched by the target's name, so each objective of a quest gets its own
-- line and its own done/not-done state. Returns text, finished (or nil).
------------------------------------------------------------------------
function TG.GameLine(qid, name)
    if not name or not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return nil end
    local ok, objs = pcall(C_QuestLog.GetQuestObjectives, qid)
    if not ok or type(objs) ~= "table" then return nil end
    local low = name:lower()
    for _, o in ipairs(objs) do
        local t = type(o) == "table" and text(o.text) or nil
        if t and t:lower():find(low, 1, true) then
            return t, plain(o.finished) and true or false
        end
    end
    return nil
end

------------------------------------------------------------------------
-- What the quest needs
------------------------------------------------------------------------
-- { {kind="npc"|"object", id, name, why, item={id,name}, rate, spawns}, ... }
function TG.Needs(qid)
    local D = QG.Data
    local out = {}
    qid = tonumber(qid)
    if not qid or not D or not D.GetQuest then return out end
    local q = D.GetQuest(qid)
    if not q or (D.QuestReadyToTurnIn and D.QuestReadyToTurnIn(qid)) then return out end
    local seen = {}
    local function add(e)
        local k = e.kind .. ":" .. e.id .. ":" .. (e.item and e.item.id or 0)
        if seen[k] then return end
        seen[k] = true
        out[#out + 1] = e
    end
    for _, o in ipairs(q.objectives or {}) do
        local finished, why = false, text(o.text)
        if D.ObjectiveState then
            local ok, _, fin, gameText = pcall(D.ObjectiveState, qid, o)
            if ok then finished = fin and true or false; why = text(gameText) or why end
        end
        -- One quest, several objectives: the game line that names this mob
        -- or item decides (QuestieDB often has no objective text of its own,
        -- and then every objective would read the same first line).
        local function lineFor(name)
            local t, fin = TG.GameLine(qid, name)
            if t then return t, fin end
            return why, finished
        end
        if (o.kind == "extra" or o.kind == "spell" or o.kind == "event") and D.ObjectiveTargets then
            if not finished then
                for _, source in ipairs(D.ObjectiveTargets(o)) do
                    add({kind = source.kind, id = source.id, name = text(source.name) or why or "Quest objective",
                        why = why, item = source.item, spawns = source.spawns or {}})
                end
            end
        elseif o.kind == "npc" then
            for _, nid in ipairs(o.ids or { o.id }) do
                local n = D.GetNpc(nid)
                local nm = n and (text(n.name) or ("NPC " .. nid))
                local w, fin = lineFor(nm)
                if n and not fin then add({ kind = "npc", id = nid, name = nm, why = w, spawns = n.spawns or {} }) end
            end
        elseif o.kind == "object" then
            local ob = D.GetObject(o.id)
            local nm = ob and (text(ob.name) or "an object")
            local w, fin = lineFor(nm)
            if ob and not fin then add({ kind = "object", id = o.id, name = nm, why = w, spawns = ob.spawns or {} }) end
        elseif o.kind == "item" then
            local it = D.GetItem(o.id)
            local nm = it and (text(it.name) or ("Item " .. o.id))
            local w, fin = lineFor(nm)
            if it and not fin then
                local item = { id = o.id, name = nm, vendors = it.vendors or {} }
                for _, nid in ipairs(it.npcDrops or {}) do
                    local n = D.GetNpc(nid)
                    if n then
                        local rate = D.DropRate and D.DropRate(o.id, nid)
                        add({ kind = "npc", id = nid, name = text(n.name) or ("NPC " .. nid), why = w, item = item, rate = rate, spawns = n.spawns or {} })
                    end
                end
                for _, oid in ipairs(it.objectDrops or {}) do
                    local ob = D.GetObject(oid)
                    if ob then add({ kind = "object", id = oid, name = text(ob.name) or "an object", why = w, item = item, spawns = ob.spawns or {} }) end
                end
                if #(it.npcDrops or {}) == 0 and #(it.objectDrops or {}) == 0 and #item.vendors > 0 then
                    out.soldOnly = item   -- bought, not looted: the card points at the sellers
                end
            end
        end
    end
    return out
end

------------------------------------------------------------------------
-- Where you are, and how far each need is
------------------------------------------------------------------------
local function playerSpot()
    local here, px, py
    if C_Map and C_Map.GetBestMapForUnit then
        local ok, m = QG.SV(pcall(C_Map.GetBestMapForUnit, "player"))
        here = ok and plainNum(m) or nil
    end
    if here and C_Map.GetPlayerMapPosition then
        local ok, pos = QG.SV(pcall(C_Map.GetPlayerMapPosition, here, "player"))
        if ok and type(pos) == "table" and pos.GetXY then
            local okX, x, y = pcall(pos.GetXY, pos)
            px, py = okX and plainNum(x) or nil, okX and plainNum(y) or nil
        end
    end
    local RT = QG.Route
    local world = RT and RT.Player and RT.Player() or nil
    return here, px, py, world
end
TG._playerSpot = playerSpot

local DIRS = { "E", "NE", "N", "NW", "W", "SW", "S", "SE" }
function TG.Direction(dx, dy)
    if not dx or not dy or (dx == 0 and dy == 0) then return nil end
    local a = math.atan2(-dy, dx)            -- map y grows downwards
    local i = math.floor((a / (math.pi / 4)) + 0.5) % 8
    return DIRS[i + 1]
end

-- Each need with its nearest spot: e.near = {mapID,x,y}, e.yards, e.dir, e.here (same zone).
function TG.Nearby(needs)
    local here, px, py, world = playerSpot()
    local RT = QG.Route
    local list = {}
    for _, e in ipairs(needs) do
        local best, bd, bestMap, bm
        for i, sp in ipairs(e.spawns or {}) do
            if i > TG.MAX_SPAWNS then break end
            if world and RT and RT.WorldOf then
                local w = RT.WorldOf(sp.mapID, sp.x, sp.y)
                if w and (world.inst == nil or w.inst == nil or world.inst == w.inst) then
                    local d = RT.Dist(world, w)
                    if not bd or d < bd then best, bd = sp, d end
                end
            end
            if here and sp.mapID == here then
                local d2 = (px and py and sp.x and sp.y) and ((sp.x - px) ^ 2 + (sp.y - py) ^ 2) or math.huge
                if not bm or d2 < bm then bestMap, bm = sp, d2 end
            end
        end
        local c = {}
        for k, v in pairs(e) do c[k] = v end
        c.spawns = nil
        c.near = best or bestMap or (e.spawns and e.spawns[1]) or nil
        c.yards = bd and math.floor(bd + 0.5) or nil
        c.here = (c.near and here and c.near.mapID == here) or false
        if c.near and c.here and px and py and c.near.x then
            c.dir = TG.Direction(c.near.x - px, c.near.y - py)
            c.mapDist = math.sqrt((c.near.x - px) ^ 2 + (c.near.y - py) ^ 2)
        end
        if c.near and C_Map and C_Map.GetMapInfo then
            local ok, info = pcall(C_Map.GetMapInfo, c.near.mapID)
            c.zone = ok and type(info) == "table" and text(info.name) or nil
        end
        list[#list + 1] = c
    end
    table.sort(list, function(a, b)
        if (a.yards ~= nil) ~= (b.yards ~= nil) then return a.yards ~= nil end
        if a.yards and b.yards and a.yards ~= b.yards then return a.yards < b.yards end
        if a.here ~= b.here then return a.here end
        if a.mapDist and b.mapDist and a.mapDist ~= b.mapDist then return a.mapDist < b.mapDist end
        if (a.kind == "npc") ~= (b.kind == "npc") then return a.kind == "npc" end
        return (a.name or "") < (b.name or "")
    end)
    return list
end

-- "/targetexact" lines: least close first, so the closest (tried last) wins.
function TG.MacroText(list)
    local names, seen = {}, {}
    for _, e in ipairs(list or {}) do
        if e.kind == "npc" and e.name and not seen[e.name] and not e.name:find("[\r\n]") then
            seen[e.name] = true
            names[#names + 1] = e.name
            if #names >= TG.MAX_NAMES then break end
        end
    end
    if #names == 0 then return nil, names end
    local lines = {}
    for i = #names, 1, -1 do lines[#lines + 1] = "/targetexact " .. names[i] end
    local s = table.concat(lines, "\n")
    while #s > 255 and #lines > 1 do table.remove(lines, 1); s = table.concat(lines, "\n") end
    return s, names
end

function TG.Distance(e)
    if e.yards then
        return e.yards .. " yd" .. (e.dir and (" " .. e.dir) or "")
    end
    if e.here and e.dir then return e.dir end
    if e.here then return "this zone" end
    return e.zone
end

------------------------------------------------------------------------
-- State: the quest, its needs and what the card shows
------------------------------------------------------------------------
TG.state = nil

local function quest()
    local q = QG.ActiveQuest and QG.ActiveQuest()
    return tonumber(q)
end

function TG.Compute(qid)
    qid = qid or quest()
    local s = { qid = qid }
    if not qid then return s end
    local D = QG.Data
    local q = D and D.GetQuest and D.GetQuest(qid)
    s.title = q and text(q.name) or ("Quest " .. qid)
    local needs = TG.Needs(qid)
    s.soldOnly = needs.soldOnly
    s.list = TG.Nearby(needs)
    s.macro, s.names = TG.MacroText(s.list)
    -- the card leads with the closest mob or NPC (what the button targets);
    -- objects follow in the nearby list
    for _, e in ipairs(s.list) do if e.kind == "npc" then s.top = e; break end end
    s.top = s.top or s.list[1]
    -- drop preview: one line per item, best drop rate first
    local drops, seen = {}, {}
    for _, e in ipairs(s.list) do
        if e.item then
            local d = seen[e.item.id]
            if not d then
                d = { id = e.item.id, name = e.item.name, why = e.why, from = {}, vendors = #(e.item.vendors or {}) }
                seen[e.item.id] = d; drops[#drops + 1] = d
            end
            d.from[#d.from + 1] = { name = e.name, rate = e.rate }
        end
    end
    for _, d in ipairs(drops) do
        table.sort(d.from, function(a, b) return (a.rate or -1) > (b.rate or -1) end)
    end
    s.drops = drops
    return s
end

local function dropPercent(rate)
    if type(rate) ~= "number" then return nil end
    if rate >= 10 then return string.format("%.0f%%", rate) end
    if rate >= 1 then return string.format("%.1f%%", rate) end
    return string.format("%.2f%%", rate)
end

local function dropSource(d)
    local f = d.from[1]
    local pct = f and dropPercent(f.rate)
    return f and ((pct and (pct .. " from ") or "from ") .. f.name) or ""
end

function TG.DropLine(d)
    local source = dropSource(d)
    local s = d.name .. (source ~= "" and (": " .. source) or "")
    if #d.from > 1 then s = s .. " +" .. (#d.from - 1) .. " more" end
    if d.vendors > 0 then s = s .. "  ·  also sold" end
    return s
end

local function itemIcon(item)
    if not item then return nil end
    local getIcon = C_Item and C_Item.GetItemIconByID or GetItemIcon
    if getIcon then
        local ok, value = pcall(getIcon, item.id)
        if ok then
            value = plain(value)
            if (type(value) == "number" and value > 0) or (type(value) == "string" and value ~= "") then
                return value
            end
        end
    end
    return QG.MEDIA .. "qicon_loot"
end

------------------------------------------------------------------------
-- Secure button (created and changed only out of combat)
------------------------------------------------------------------------
local worldReady = false
local button, card
local pendingMacro, pendingShow, pendingPlace = nil, nil, false
TG.appliedMacro = nil

local function locked()
    if not worldReady then return true end
    return inCombat()
end
TG._locked = locked

local DEFAULT_POS = { "RIGHT", "RIGHT", -470, 140 }
local function savedPos()
    local db = rawget(_G, "QuestingGateDB")
    local p = type(db) == "table" and type(db.targetCardPos) == "table" and db.targetCardPos or nil
    if p and type(p[1]) == "string" and type(p[2]) == "string" and tonumber(p[3]) and tonumber(p[4]) then return p end
    return DEFAULT_POS
end

-- 2.0.3 art pass: the card wears the Questing Gate gem frame (beveled
-- gold rails, corner pieces, header plaque), a textured #000000 interior,
-- a recessed well for the model and the LITA 3D button. Its size is fixed
-- here and never changes after it is built (and never in combat).
local CARD_W, CARD_H = 400, 382
local DECO_SCALE = 0.3
local PAD_X = 24
local WELL_X, WELL_Y, WELL_W, WELL_H = PAD_X, -81, 112, 101
local COL_X = WELL_X + WELL_W + 17
local BTN_X, BTN_Y = WELL_X + 6, -187
local BTN_H = 26
local LOWER_TOP, LOWER_BOTTOM = 222, 15

local function place()
    if locked() then pendingPlace = true; return false end
    local p = savedPos()
    if card then card:ClearAllPoints(); card:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    if button then
        -- Anchored to UIParent (never to the card) so the card stays an
        -- ordinary frame we may update in combat.
        button:ClearAllPoints()
        local cx, cy = p[3], p[4]
        local ax = (p[1]:find("RIGHT") and -CARD_W) or (p[1]:find("LEFT") and 0) or -CARD_W / 2
        local ay = (p[1]:find("TOP") and 0) or (p[1]:find("BOTTOM") and CARD_H) or CARD_H / 2
        button:SetPoint("TOPLEFT", UIParent, p[2], cx + ax + BTN_X, cy + ay + BTN_Y)
    end
    pendingPlace = false
    return true
end
TG._place = place

local function getButton()
    if button then return button end
    if locked() then return nil end
    local b = CreateFrame("Button", "QuestingGateTargetButton", UIParent, "SecureActionButtonTemplate")
    if b.SetFrameStrata then b:SetFrameStrata("MEDIUM") end
    b:SetFrameLevel(30)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "macro")
    b:SetAttribute("macrotext", "")
    -- the same LITA 3D button as the rest of Questing Gate (gold bevel,
    -- #000000 lacquer face, crisp centred gold label); width fixed once
    -- from the widest label so it never resizes later.
    if QG.PaintLitaButton then
        QG:PaintLitaButton(b, "Target", BTN_H, "black", { "Target", "No target" })
    else
        b:SetSize(WELL_W - 12, BTN_H)
        b.label = QG.CreateFontString(b, "OVERLAY", "QGLogButton")
        b.label:SetPoint("CENTER", 0, 1)
        QG.SafeSetText(b.label, "Target")
    end
    b:SetWidth(WELL_W - 12)
    b:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        QG.SafeTooltipSetText(GameTooltip, "Target quest mob", GOLD[1], GOLD[2], GOLD[3])
        for _, n in ipairs((TG.state and TG.state.names) or {}) do QG.SafeAddLine(GameTooltip, n, 1, 1, 1) end
        QG.SafeAddLine(GameTooltip, "Targets the closest one in sight when you click (or press the key in Key Bindings > Questing Gate).", ICE[1], ICE[2], ICE[3], true)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    b:Hide()
    button = b
    place()
    return b
end
TG._getButton = getButton

-- Change the names on the button (deferred in combat).
function TG.ApplyMacro(macro)
    macro = macro or ""
    if locked() then pendingMacro = macro; return false end
    local b = getButton()
    if not b then pendingMacro = macro; return false end
    if TG.appliedMacro ~= macro then
        b:SetAttribute("macrotext", macro)
        TG.appliedMacro = macro
    end
    pendingMacro = nil
    return true
end

------------------------------------------------------------------------
-- The card (an ordinary frame; shown, hidden and moved out of combat only)
------------------------------------------------------------------------
local function fs(parent, style, r, g, b2)
    local f = QG.CreateFontString(parent, "OVERLAY", style or "QGSetLabel")
    f:SetJustifyH("LEFT")
    if f.SetWordWrap then f:SetWordWrap(false) end
    f:SetTextColor(r or 1, g or 1, b2 or 1)
    return f
end

local function getCard()
    if card then return card end
    local c = CreateFrame("Frame", "QuestingGateTargetCard", UIParent)
    c:SetSize(CARD_W, CARD_H)
    if c.SetFrameStrata then c:SetFrameStrata("MEDIUM") end
    c:SetFrameLevel(20)
    c:SetMovable(true); c:EnableMouse(true); c:RegisterForDrag("LeftButton")
    c:SetClampedToScreen(true)
    c:SetScript("OnDragStart", function(self) if not inCombat() and not QG:Get("targetCardLocked") then self:StartMoving() end end)
    c:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p1, _, p2, x, y = self:GetPoint()
        local db = rawget(_G, "QuestingGateDB")
        if type(db) == "table" and type(p1) == "string" then db.targetCardPos = { p1, p2 or p1, math.floor((x or 0) + 0.5), math.floor((y or 0) + 0.5) } end
        place()
    end)
    -- gem frame + plaque title (the shared Questing Gate window art)
    local deco = QG:Decorate(c, { scale = DECO_SCALE, title = " ", crest = false, titleFont = "QGLogPlaque", titleColor = GOLD_TEXT })
    c.deco = deco
    -- textured dark interior on pure #000000 (our panel_fill grain)
    local fill = QG.SafeCreateTexture(c, nil, "BACKGROUND", nil, -6)
    fill:SetTexture(QG.MEDIA .. "tracker_etched_field")
    fill:SetPoint("TOPLEFT", 20 * DECO_SCALE, -20 * DECO_SCALE)
    fill:SetPoint("BOTTOMRIGHT", -20 * DECO_SCALE, 20 * DECO_SCALE)
    c.fill = fill
    if deco.plaque then
        deco.plaque:SetWidth(CARD_W - 2 * 58)
        if deco.title then deco.title:SetWidth(CARD_W - 2 * 58 - 24) end
    end
    QG.SafeSetText(deco.title, "Quest target")
    c.header = fs(c, "QGFontSection", GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
    c.header:SetPoint("TOPLEFT", PAD_X + 6, -37)
    c.header:SetPoint("BOTTOMRIGHT", c, "TOPRIGHT", -PAD_X - 6, -73)
    c.header:SetWordWrap(true)
    if c.header.SetMaxLines then c.header:SetMaxLines(2) end
    c.header:SetJustifyH("CENTER"); c.header:SetJustifyV("MIDDLE")
    local titleHit = CreateFrame("Frame", nil, c)
    titleHit:SetAllPoints(c.header)
    titleHit:EnableMouse(true)
    titleHit:RegisterForDrag("LeftButton")
    titleHit:SetScript("OnDragStart", function() c:GetScript("OnDragStart")(c) end)
    titleHit:SetScript("OnDragStop", function() c:GetScript("OnDragStop")(c) end)
    titleHit:SetScript("OnEnter", function(self)
        local title = TG.state and TG.state.title
        if not GameTooltip or not title then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        QG.SafeTooltipSetText(GameTooltip, title, GOLD[1], GOLD[2], GOLD[3], true)
        GameTooltip:Show()
    end)
    titleHit:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    local headingRule = QG.GoldDivider and QG:GoldDivider(c, 5)
    if headingRule then
        headingRule:SetPoint("TOPLEFT", PAD_X, -73)
        headingRule:SetPoint("TOPRIGHT", -PAD_X, -73)
    end
    -- close: the shared bronze medal with a gold X
    local close = QG.LitaClose and QG:LitaClose(c, 20, function() TG.Dismiss() end)
    if not close then
        close = CreateFrame("Button", nil, c); close:SetSize(20, 20)
        close:SetScript("OnClick", function() TG.Dismiss() end)
    end
    close:SetPoint("TOPRIGHT", -10, -10)
    c.close = close
    -- model, set into a recessed, beveled well (the game draws the
    -- creature; an object or a missing model leaves the dark well)
    -- the recessed, beveled gold inset (sculpted corner knots) used by
    -- the other Questing Gate panels, at its small size
    local well = QG.LitaInset and QG:LitaInset(c, nil, { cw = 21 }) or CreateFrame("Frame", nil, c)
    well:SetPoint("TOPLEFT", WELL_X, WELL_Y); well:SetSize(WELL_W, WELL_H)
    c.well = well
    local okM, m = pcall(CreateFrame, "PlayerModel", nil, well)
    if okM and m then
        m:SetPoint("TOPLEFT", 6, -6); m:SetPoint("BOTTOMRIGHT", -6, 6)
        c.model = m
    end
    -- Keep the model and secure button fixed. The headline details and
    -- all lower rows scroll in separate lanes so neither crosses the model.
    local function scrollPane(name, x, top, height)
        local scroll = CreateFrame("ScrollFrame", name, c, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", c, "TOPLEFT", x, -top)
        scroll:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -PAD_X - 19, CARD_H - top - height)
        scroll:SetSize(CARD_W - x - PAD_X - 19, height)
        local child = CreateFrame("Frame", nil, scroll)
        child:SetSize(CARD_W - x - PAD_X - 23, 1)
        scroll:SetScrollChild(child)
        if QG.LitaScrollBar then QG:LitaScrollBar(scroll) end
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(self, delta)
            local maxScroll = math.max(0, child:GetHeight() - self:GetHeight())
            local offset = math.max(0, math.min(maxScroll, (self:GetVerticalScroll() or 0) - delta * 30))
            if self.ScrollBar and self.ScrollBar.SetValue then self.ScrollBar:SetValue(offset)
            else self:SetVerticalScroll(offset) end
        end)
        return scroll, child
    end
    c.heroScroll, c.heroChild = scrollPane("QuestingGateTargetHeroScroll", COL_X, 85, 125)
    c.textScroll, c.textChild = scrollPane("QuestingGateTargetTextScroll", PAD_X, LOWER_TOP, CARD_H - LOWER_TOP - LOWER_BOTTOM)
    local lowerRule = QG.GoldDivider and QG:GoldDivider(c, 6)
    if lowerRule then
        lowerRule:SetPoint("TOPLEFT", PAD_X, -218)
        lowerRule:SetPoint("TOPRIGHT", -PAD_X, -218)
    end
    local function textSlot(parent, style, color)
        local label = fs(parent, style, color[1], color[2], color[3])
        label:SetWordWrap(true)
        label:SetJustifyV("TOP")
        if label.SetNonSpaceWrap then label:SetNonSpaceWrap(true) end
        return label
    end
    c.target = textSlot(c.heroChild, "QGFontSection", {1, 1, 1})
    c.why = textSlot(c.heroChild, "QGFontObjective", {1, 1, 1})
    c.whyIcon = QG.SafeCreateTexture(c.heroChild, nil, "ARTWORK")
    c.whyIcon:SetSize(16, 16)
    c.whyIcon:Hide()
    c.where = textSlot(c.heroChild, "QGFontObjective", ICE)
    c.routeIcon = QG.SafeCreateTexture(c.heroChild, nil, "ARTWORK")
    c.routeIcon:SetTexture(QG.MEDIA .. "tracker_route_pin")
    c.routeIcon:SetSize(17, 17)
    c.routeIcon:Hide()
    c.drop = textSlot(c.textChild, "QGFontQuest", GOLD_TEXT)
    c.dropSource = textSlot(c.textChild, "QGSetHelp", ICE)
    c.dropIcon = QG.SafeCreateTexture(c.textChild, nil, "ARTWORK")
    c.dropIcon:SetSize(26, 26)
    c.dropIcon:Hide()
    c.dropDetails = textSlot(c.textChild, "QGSetHelp", ICE)
    c.more = QG:LitaButton(c.textChild, "More", 91, 23, function()
        c.dropsExpanded = not c.dropsExpanded
        TG.DrawDrops(c, TG.state)
        c:LayoutText(false, true)
    end, "black", nil, "QGLogButton")
    c.moreMark = fs(c.more, "QGFontObjective", GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
    c.moreMark:SetPoint("RIGHT", c.more, "RIGHT", -7, 0)
    local rule = QG.GoldDivider and QG:GoldDivider(c.textChild, 6)
    c.rule = rule
    c.nearTitle = textSlot(c.textChild, "QGFontSection", GOLD_TEXT)
    c.near, c.nearDistance = {}, {}
    for i = 1, TG.MAX_NEARBY - 1 do
        c.near[i] = textSlot(c.textChild, "QGSetLabel", {1, 1, 1})
        c.nearDistance[i] = textSlot(c.textChild, "QGSetLabel", ICE)
        c.nearDistance[i]:SetJustifyH("RIGHT")
    end
    local function placeLine(label, child, width, x, y)
        local value = label.GetText and label:GetText() or ""
        if value == "" then label:Hide(); return 0 end
        label:ClearAllPoints()
        label:SetPoint("TOPLEFT", child, "TOPLEFT", x, -y)
        label:SetWidth(width)
        label:SetHeight(0)
        label:Show()
        local height = math.max(14, tonumber(label.GetStringHeight and label:GetStringHeight()) or 14)
        label:SetHeight(height)
        return height
    end
    local function finishScroll(pane, child, height, reset)
        child:SetHeight(math.max(1, height))
        local limit = math.max(0, child:GetHeight() - pane:GetHeight())
        local offset = reset and 0 or math.min(pane:GetVerticalScroll() or 0, limit)
        if pane.ScrollBar and pane.ScrollBar.SetValue then
            pane.ScrollBar:SetValue(offset)
            if pane.ScrollBar.SetShown then pane.ScrollBar:SetShown(limit > 0) end
        else
            pane:SetVerticalScroll(offset)
        end
    end
    function c:LayoutText(reset, lowerOnly)
        if not lowerOnly then
            local width = math.max(50, self.heroScroll:GetWidth() - 4)
            self.heroChild:SetWidth(width)
            local targetH = placeLine(self.target, self.heroChild, width, 0, 1)
            local y = targetH > 0 and targetH + 10 or 1
            local iconInset = self.hasWhyIcon and 22 or 0
            local whyH = placeLine(self.why, self.heroChild, width - iconInset, iconInset, y)
            self.whyIcon:ClearAllPoints()
            self.whyIcon:SetPoint("TOPLEFT", self.heroChild, "TOPLEFT", 0, -y)
            self.whyIcon:SetShown(whyH > 0 and iconInset > 0)
            if whyH > 0 then y = y + whyH + 9 end
            local h = placeLine(self.where, self.heroChild, width - 22, 22, y)
            self.routeIcon:ClearAllPoints()
            self.routeIcon:SetPoint("TOPLEFT", self.heroChild, "TOPLEFT", 0, -y)
            self.routeIcon:SetShown(h > 0)
            finishScroll(self.heroScroll, self.heroChild, y + h + 2, reset)
        end
        local width = math.max(80, self.textScroll:GetWidth() - 4)
        self.textChild:SetWidth(width)
        local y = 2
        local hasDrop = self.drop:GetText() ~= ""
        local hasMore = hasDrop and (self.moreCount or 0) > 0
        local labelWidth = width - 34 - (hasMore and 99 or 0)
        local h = placeLine(self.drop, self.textChild, labelWidth, 34, y + 1)
        local sourceHeight = placeLine(self.dropSource, self.textChild, width - 34, 34, y + math.max(h + 3, hasMore and 25 or 0))
        self.dropIcon:ClearAllPoints()
        self.dropIcon:SetPoint("TOPLEFT", self.textChild, "TOPLEFT", 0, -y)
        self.dropIcon:SetShown(hasDrop)
        self.more:ClearAllPoints()
        self.more:SetPoint("TOPRIGHT", self.textChild, "TOPRIGHT", 0, -y)
        self.more:SetShown(hasMore)
        if hasDrop then
            local sourceBottom = (sourceHeight > 0) and (math.max(h + 3, hasMore and 25 or 0) + sourceHeight) or h
            y = y + math.max(26, sourceBottom) + 5
            local detailHeight = placeLine(self.dropDetails, self.textChild, width - 14, 12, y)
            if detailHeight > 0 then y = y + detailHeight + 7 end
        else
            self.dropDetails:Hide()
        end
        local hasNear = self.nearTitle:GetText() ~= ""
        if self.rule then
            self.rule:ClearAllPoints()
            self.rule:SetPoint("TOPLEFT", self.textChild, "TOPLEFT", 0, -y)
            self.rule:SetPoint("TOPRIGHT", self.textChild, "TOPRIGHT", 0, -y)
            self.rule:SetShown(hasNear and hasDrop)
            if hasNear and hasDrop then y = y + 10 end
        end
        local nearbyHeight = placeLine(self.nearTitle, self.textChild, width, 0, y)
        if nearbyHeight > 0 then y = y + nearbyHeight + 6 end
        for i, label in ipairs(self.near) do
            local distanceWidth = math.min(112, math.floor(width * 0.34))
            local nameHeight = placeLine(label, self.textChild, width - distanceWidth - 20, 8, y)
            local distanceHeight = placeLine(self.nearDistance[i], self.textChild, distanceWidth, width - distanceWidth, y)
            if nameHeight > 0 then y = y + math.max(nameHeight, distanceHeight) + 6 end
        end
        self.textHeight = math.max(1, y)
        finishScroll(self.textScroll, self.textChild, self.textHeight, reset)
    end
    c._qgW, c._qgH = CARD_W, CARD_H
    c:Hide()
    card = c
    return c
end
TG._getCard = getCard

local function setModel(c, e)
    local m = c.model
    if not m then return false end
    local ok = false
    if e and e.kind == "npc" then
        if m.SetCreature then ok = pcall(m.SetCreature, m, e.id) end
        if ok and m.SetCamDistanceScale then pcall(m.SetCamDistanceScale, m, 1.1) end
    end
    if not ok and m.ClearModel then pcall(m.ClearModel, m) end
    c.modelFor = ok and e.id or nil
    return ok
end

function TG.CardLines(s)
    s = s or TG.state
    local out = {}
    if not s or not s.top then return out end
    local t = s.top
    out.header = s.title
    out.target = t.name
    out.why = t.why
    out.where = TG.Distance(t) or ""
    if s.drops[1] then out.drop = (TG.DropLine(s.drops[1])) end
    out.near = {}
    local n = 0
    for i = 1, #s.list do
        local e = s.list[i]
        if e == t then e = nil end
        local d = e and TG.Distance(e)
        if e then
        out.near[#out.near + 1] = e.name .. (e.kind == "object" and " (object)" or "") .. (d and ("  ·  " .. d) or "")
        n = n + 1
        if n >= TG.MAX_NEARBY - 1 then break end
        end
    end
    return out
end

-- Palette for the card's text: white names, metallic gold progress and
-- drops, ice-silver directions. No grey, ivory or parchment.
local HEX_GOLD = "|cffffd100"
local HEX_ICE = string.format("|cff%02x%02x%02x", math.floor(ICE[1] * 255 + 0.5), math.floor(ICE[2] * 255 + 0.5), math.floor(ICE[3] * 255 + 0.5))
TG.HEX_GOLD, TG.HEX_ICE = HEX_GOLD, HEX_ICE

-- "Goretusk Liver: 3/8" -> white label, gold count
function TG.ProgressText(why)
    if type(why) ~= "string" or why == "" then return why or "" end
    local label, count = why:match("^(.-):%s*(%d+%s*/%s*%d+)$")
    if label then return label .. ": " .. HEX_GOLD .. count .. "|r" end
    return why
end

-- "Great Goretusk  ·  SE" -> white name, ice-silver direction / distance
function TG.NearText(line)
    if type(line) ~= "string" or line == "" then return line or "" end
    local name, rest = line:match("^(.-)  ·  (.+)$")
    name = name or line
    local obj = name:match(" %(object%)$")
    if obj then name = name:sub(1, -#obj - 1) end
    local out = name
    if obj then out = out .. HEX_ICE .. " (object)|r" end
    if rest then out = out .. HEX_ICE .. "  ·  " .. rest .. "|r" end
    return out
end

-- Keep the first item's best-source summary visible. Expanding the row
-- adds known alternatives without inventing a rate or an item count.
function TG.DrawDrops(c, state)
    local drops = state and state.drops or {}
    local first = drops[1]
    local details, extraCount = {}, math.max(0, #drops - 1)
    for i, drop in ipairs(drops) do
        extraCount = extraCount + math.max(0, #drop.from - (i == 1 and 1 or 0))
        if c.dropsExpanded then
            if i > 1 and #details < 24 then details[#details + 1] = drop.name end
            for j, source in ipairs(drop.from) do
                if (i > 1 or j > 1) and #details < 24 then
                    local rate = dropPercent(source.rate)
                    details[#details + 1] = "  " .. source.name .. (rate and (" (" .. rate .. ")") or "")
                end
            end
        end
    end
    if c.dropsExpanded and extraCount > #details then
        details[#details + 1] = "+" .. (extraCount - #details) .. " more known entries"
    end
    c.moreCount = extraCount
    if extraCount == 0 then c.dropsExpanded = nil end
    local source = first and dropSource(first) or ""
    if first and first.vendors > 0 then source = source .. (source ~= "" and "  ·  " or "") .. "also sold" end
    QG.SafeSetText(c.drop, first and first.name or "")
    QG.SafeSetText(c.dropSource, source)
    QG.SafeSetText(c.dropDetails, table.concat(details, "\n"))
    local caption = c.dropsExpanded and "Show less" or ("+" .. extraCount .. " more")
    c.more:SetText(caption)
    QG.SafeSetText(c.moreMark, c.dropsExpanded and "▴" or "▾")
    if first then c.dropIcon:SetTexture(itemIcon(first)) end
end

local function draw(s)
    local c = getCard()
    local L = TG.CardLines(s)
    local quest = s and s.qid
    local changed = c.scrollQuest ~= quest
    if changed then c.dropsExpanded = nil end
    QG.SafeSetText(c.header, L.header or "")
    QG.SafeSetText(c.target, L.target or "")
    QG.SafeSetText(c.why, TG.ProgressText(L.why or ""))
    local icon = itemIcon(s and s.top and s.top.item)
    c.hasWhyIcon = icon ~= nil
    if icon then c.whyIcon:SetTexture(icon) end
    QG.SafeSetText(c.where, L.where or "")
    TG.DrawDrops(c, s)
    local anyNear = #(L.near or {}) > 0
    QG.SafeSetText(c.nearTitle, anyNear and "Also nearby" or "")
    for i, label in ipairs(c.near) do
        local line = (L.near or {})[i] or ""
        local name, distance = line:match("^(.-)  ·  (.+)$")
        name = name or line
        QG.SafeSetText(label, name ~= "" and (HEX_GOLD .. "◇|r " .. TG.NearText(name)) or "")
        QG.SafeSetText(c.nearDistance[i], distance or "")
    end
    c:LayoutText(changed)
    c.scrollQuest = quest
    if s and s.top and c.modelFor ~= s.top.id then setModel(c, s.top) end
    if button and button.label then
        -- label only: the button's width was fixed for the wider label
        QG.SafeSetText(button.label, (s and s.names and #s.names > 0) and "Target" or "No target")
    end
    TG.lines = L
    return L
end

------------------------------------------------------------------------
-- Refresh / show / hide
------------------------------------------------------------------------
local function cdb()
    local c = rawget(_G, "QuestingGateCharDB")
    if type(c) ~= "table" then return {} end
    c.target = type(c.target) == "table" and c.target or {}
    return c.target
end

function TG.Wanted(s)
    if not TG.On() or not QG:Get("targetCard") then return false end
    if not s or not s.qid or not s.top then return false end
    if cdb().dismissed == s.qid then return false end
    -- only when something it needs is in this zone (or measurably near)
    return (s.top.here or (s.top.yards and s.top.yards < 1500)) and true or false
end

local ticking = false
local function tick()
    if not ticking then return end
    if card and card:IsShown() then
        TG.Refresh("tick")
        if QG.SafeAfter then QG.SafeAfter(TG.TICK, tick) end
    else
        ticking = false
    end
end

function TG.SetVisible(on)
    if locked() then pendingShow = on and true or false; return false end
    local needsInitialDraw = not card and on and TG.state and TG.state.top
    local c = getCard()
    local b = getButton()
    if needsInitialDraw then draw(TG.state) end
    place()
    if on then
        c:Show(); if b then b:Show() end
        if not ticking and QG.SafeAfter then ticking = true; QG.SafeAfter(TG.TICK, tick) end
    else
        c:Hide(); if b then b:Hide() end
    end
    pendingShow = nil
    return true
end

function TG.Refresh(reason)
    TG.refreshes = TG.refreshes + 1
    local s = TG.Compute()
    TG.state = s
    if TG.On() then TG.ApplyMacro(s.macro or "") end
    local want = TG.Wanted(s) or (TG.forced and s.top ~= nil and TG.On())
    if (want or (card and card:IsShown())) and (card or not locked()) then draw(s) end
    if (card and card:IsShown() or false) ~= (want and true or false) then TG.SetVisible(want) end
    return s
end

function TG.Dismiss()
    local s = TG.state
    if s and s.qid then cdb().dismissed = s.qid end
    TG.forced = nil
    TG.SetVisible(false)
end

-- "/qg target": show or hide the card for the current quest.
function TG.Toggle()
    if inCombat() then QG:Print("the target card waits until the fight is over."); return nil end
    if card and card:IsShown() then TG.Dismiss(); return false end
    cdb().dismissed = nil
    TG.forced = true
    local s = TG.Refresh("slash")
    if not s.top then QG:Print("your quest has nothing to target right now."); TG.forced = nil; return false end
    return true
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
local queued = false
local function queue()
    if queued then return end
    queued = true
    local function go() queued = false; TG.Refresh("event") end
    if QG.SafeAfter then QG.SafeAfter(0.5, go) else go() end
end
TG.Queue = queue

QG:RegisterEvent("PLAYER_ENTERING_WORLD", function()
    local function ready() worldReady = true; queue() end
    if QG.SafeAfter then QG.SafeAfter(2.0, ready) else ready() end
end)
QG:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if pendingMacro ~= nil then TG.ApplyMacro(pendingMacro) end
    if pendingPlace then place() end
    if pendingShow ~= nil then TG.SetVisible(pendingShow) end
    queue()
end)
QG:RegisterEvent("QUEST_LOG_UPDATE", function() if TG.On() then queue() end end)
QG:RegisterEvent("ZONE_CHANGED_NEW_AREA", function() if TG.On() then queue() end end)
QG:On("ACTIVE_QUEST_CHANGED", function()
    local d = cdb()
    if d.dismissed and d.dismissed ~= quest() then d.dismissed = nil end
    TG.forced = nil
    if TG.On() then queue() end
end)
QG:On("DATA_READY", function() if TG.On() then queue() end end)
QG:On("SETTING_CHANGED", function(key)
    if key == "targetHelper" or key == "targetCard" or key == "*" then
        if not TG.On() then TG.ApplyMacro("") end
        queue()
    end
end)

function TG._reset()
    worldReady, pendingMacro, pendingShow, pendingPlace = true, nil, nil, false
    TG.forced, TG.state, TG.refreshes, ticking, queued = nil, nil, 0, false, false
    cdb().dismissed = nil
end
function TG._setWorldReady(v) worldReady = v end
function TG._pending() return pendingMacro, pendingShow, pendingPlace end
