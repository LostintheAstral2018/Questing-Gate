-- Questing Gate - Available / objective / turn-in marks on our quest-log map
-- and on the minimap. 2.0.0-beta.12 uses our original painted icons
-- (slay, loot, interact, explore, talk, gold "!" / "?", silver "!" for
-- low-level, midnight-blue "!" for repeatable), resolved by NativeArt.lua
-- with a native GossipFrame / QuestPOI fallback. One icon per objective
-- area, a subtle native-blob outline with the fill off, bigger map and
-- Hide list, all kept from beta.11. Clustering only ever sees our pins,
-- never anyone else's (RareScanner etc.).
local _, QG = ...

QG.MapIcons = QG.MapIcons or {}
local MI = QG.MapIcons
-- 2.0.0-beta.11: "!" and "?" sit above the few objective POI so givers
-- stay visible. (beta.10 buried available under a swarm of dots.)
-- RefreshLog uses this table for both draw order and SetFrameLevel.
MI.PIN_RANK = { spawn = 6, cluster = 8, available = 14, turnin = 16 }

local GOLD = QG.COLORS.gold
local GOLD_TEXT = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
local TRIVIAL = QG.COLORS.trivial  -- metallic silver, never grey

local logPins, mmPins = {}, {}
local logHost, mmHost

local function hostLog()
    if logHost and logHost.GetFrameLevel then return logHost end
    local M = QG.LogMap
    if not M or not M.GetArt then return nil end
    local art, layer = M:GetArt()
    if not layer then return nil end
    logHost = CreateFrame("Frame", "QuestingGateDBPins", layer)
    logHost:SetAllPoints(art or layer)
    -- Host is a full-map frame above the tiles; it must not eat mouse.
    if QG.PassMouse then QG.PassMouse(logHost) end
    if art and art.GetFrameStrata and logHost.SetFrameStrata then
        logHost:SetFrameStrata(art:GetFrameStrata() or "HIGH")
    end
    -- Above the LitaInset gold-trim frame (inset + 30) so hover hits
    -- the pin buttons, not a decorative sibling.
    local base = (layer.GetFrameLevel and layer:GetFrameLevel()) or 10
    logHost:SetFrameLevel(base + 40)
    return logHost
end

function MI:SyncLogHost(art, w, h)
    local host = hostLog()
    if not host or not art then return host end
    if w and h and w > 0 and host.SetSize then host:SetSize(w, h) end
    if host.ClearAllPoints then host:ClearAllPoints() end
    if host.SetAllPoints then host:SetAllPoints(art) end
    if QG.PassMouse then QG.PassMouse(host) end
    if art.GetFrameStrata and host.SetFrameStrata then
        host:SetFrameStrata(art:GetFrameStrata() or "HIGH")
    end
    return host
end

-- 1.7.3: every mark is square, gold-rimmed qpins for "!" / "?", a tight
-- solid qdot for objective spawns (no hollow ring), and a numbered "!"
-- for the leftover cluster path (never the qcluster blob). Sizes here
-- are overwritten by applyLook with the real (integer, square) size.

-- Per-quest pin colors (default OFF). Never overrides metallic-silver trivial.
local function tintForQuest(p)
    if not QG.PinColorForQuest then return 1, 1, 1 end
    local id = p.qgQuest or (p.qgEntry and p.qgEntry.questId)
    local r, g, b = QG.PinColorForQuest(id)
    if r then return r, g, b end
    return 1, 1, 1
end

-- qmarks.tga: 16 original LITA cells (see tools/make_qmarks.py). Art is
-- already gold / silver / teal / amber / ruby, so vertex colour is white
-- unless the per-quest-color switch is on.
local QMARKS_U = 1 / 16
local QUEST_CELL = {
    complete = 0, available = 1,
    complete_trivial = 2, available_trivial = 3,
    complete_repeatable = 4, available_repeatable = 5,
    complete_event = 6, available_event = 7,
    complete_pvp = 8, available_pvp = 9,
}
local OBJ_CELL = { slay = 10, loot = 11, object = 12, event = 13, talk = 14, interact = 15 }

local function qmarksCoord(i)
    i = tonumber(i) or 0
    return i * QMARKS_U, (i + 1) * QMARKS_U, 0, 1
end

local function useQmarks(p, cell)
    p.icon:SetTexture(QG.MEDIA .. "qmarks")
    p.icon:SetTexCoord(qmarksCoord(cell))
    -- The sheet is already gold / silver LITA art. A vertex tint on a
    -- gold glyph pulls every colour toward yellow-green, which is why
    -- the beta.7 harness looked all-green. The per-quest colour lives
    -- on a white glow ring behind the icon, so the type glyph stays
    -- readable and the ring is the true quest colour.
    p.icon:SetVertexColor(1, 1, 1, 1)
    QG.SafeSetText(p.num, "")
    p.num:SetTextColor(1, 1, 1)
end

local function nativeSet(p, kind, pinStyle, iconKind)
    local src
    if QG.NativeArt and QG.NativeArt.Set and p.icon then
        src = QG.NativeArt.Set(p.icon, kind, pinStyle, iconKind)
    end
    p._qgNativeSrc = src
    -- Native gold/silver art is already the right colour. Vertex is
    -- white so the game's texture shows as-is; applyLook may apply a
    -- subtle per-quest tint on objective dots, or ice-silver on
    -- trivial "!" (never grey).
    if p.icon and p.icon.SetVertexColor then
        p.icon:SetVertexColor(1, 1, 1, 1)
    end
    if p.num and QG.SafeSetText then QG.SafeSetText(p.num, "") end
    return src
end

local function styleAvailable(p, trivial, pinStyle)
    local style = pinStyle
    if not style then
        if trivial then style = "available_trivial" else style = "available" end
    end
    if trivial and style == "available" then style = "available_trivial" end
    nativeSet(p, "available", style, nil)
    -- 2.0.0-beta.12: our unavailable (silver "!") and gold "!" art is
    -- already the right metal. A vertex tint would muddy the paint.
    if p.icon and p.icon.SetVertexColor then
        p.icon:SetVertexColor(1, 1, 1, 1)
    end
end

local function styleTurnin(p, pinStyle)
    local style = pinStyle or "complete"
    nativeSet(p, "turnin", style, nil)
end

local function styleSpawn(p, iconKind)
    local kind = iconKind or (p.qgEntry and p.qgEntry.iconKind) or "slay"
    p._qgIconKind = kind
    nativeSet(p, "spawn", nil, kind)
end

local function styleCluster(p, n)
    -- Leftover path (Cluster no longer emits kind=cluster after 1.6.2).
    -- A native "!" plus a count, never a custom blob.
    nativeSet(p, "available", "available", nil)
    if p.num and QG.SafeSetText then
        QG.SafeSetText(p.num, n and n > 1 and tostring(n) or "")
    end
    if p.num and p.num.SetTextColor then p.num:SetTextColor(1, 1, 1) end
end

local KIND_CELL = { daily = 0, holiday = 1, pvp = 2, dungeon = 3, item = 4, repeatable = 5 }
local KIND_LABEL = { daily = "Daily", holiday = "Holiday", pvp = "PvP", dungeon = "Dungeon", item = "Item-started", repeatable = "Repeatable" }

local function clamp(v, lo, hi)
    v = tonumber(v)
    if not v then return lo end
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function pix(n)
    n = tonumber(n) or 0
    if n >= 0 then return math.floor(n + 0.5) end
    return math.ceil(n - 0.5)
end

-- Snap a point offset to the nearest whole pixel of `region`'s scale,
-- so the glyph stays sharp and on-center at every UI scale.
local function snapOff(region, x, y)
    local s = 1
    if region and region.GetEffectiveScale then
        s = region:GetEffectiveScale() or 1
    end
    if not s or s == 0 then s = 1 end
    return pix(x * s) / s, pix(y * s) / s
end

-- 1.7.4: per-type size multiplier. Defaults are 1, so 1.7.3 sizes stay.
-- 2.0.0-beta.4: objective-type multipliers (Questie Icon Options relatives)
-- stack on mapPinSizeSpawn. Available/turn-in sliders stay at default 1
-- so the 1.7.4 C15 test is unchanged.
local OBJ_SIZE_KEY = {
    slay = "mapPinSizeSlay", loot = "mapPinSizeLoot", object = "mapPinSizeObject",
    event = "mapPinSizeEvent", talk = "mapPinSizeTalk", interact = "mapPinSizeInteract",
    escort = "mapPinSizeEvent", explore = "mapPinSizeEvent", deliver = "mapPinSizeEvent",
    drop = "mapPinSizeLoot", buy = "mapPinSizeLoot",
}
local OBJ_SIZE_DEFAULT = {
    slay = 1.25, loot = 1.37, object = 1.37, event = 1.44, talk = 1.35, interact = 1.37,
    escort = 1.44, explore = 1.44, deliver = 1.44, drop = 1.37, buy = 1.37,
}

local function typeSizeMul(kind, forMinimap, iconKind)
    if forMinimap then
        return clamp(QG:Get("mapPinSizeMinimap"), 0.5, 2.0)
    end
    if kind == "turnin" then
        return clamp(QG:Get("mapPinSizeTurnin"), 0.5, 2.0)
    end
    if kind == "spawn" or OBJ_SIZE_KEY[kind] then
        local spawn = clamp(QG:Get("mapPinSizeSpawn"), 0.5, 2.0)
        local ik = iconKind or kind
        local key = OBJ_SIZE_KEY[ik]
        local rel = 1
        if key then
            rel = QG:Get(key)
            if rel == nil then rel = OBJ_SIZE_DEFAULT[ik] or 1 end
            rel = clamp(rel, 0.5, 2.0)
        end
        return spawn * rel
    end
    return clamp(QG:Get("mapPinSizeAvailable"), 0.5, 2.0)
end

local function playerMapPosition(mapID)
    if not (C_Map and C_Map.GetPlayerMapPosition) then return end
    local ok, pos = QG.SV(pcall(C_Map and C_Map.GetPlayerMapPosition, mapID, "player"))
    if not ok or not pos then return end
    local px, py
    if pos.GetXY then
        local ok2, a, b = pcall(pos.GetXY, pos)
        if ok2 then px, py = a, b end
    else
        px, py = pos.x, pos.y
    end
    if QG.Plain then px, py = QG.Plain(px), QG.Plain(py) end
    return tonumber(px), tonumber(py)
end

local function fadeAtPlayerPosition(x, y, px, py)
    if not px or not py then return 1 end
    local dx, dy = (tonumber(x) or 0) - px, (tonumber(y) or 0) - py
    local d = math.sqrt(dx * dx + dy * dy)
    if d >= 0.08 then return 1 end
    return 0.2 + 0.8 * (d / 0.08)
end

-- Fade marks sitting on the player arrow (C15, default off).
local function pinFadePlayerPosition(mapID)
    if QG:Get("mapFadeNearPlayer") then return playerMapPosition(mapID) end
end
MI.PinFadePlayerPosition = pinFadePlayerPosition
MI.FadeAtPlayerPosition = fadeAtPlayerPosition

local function nearFadeMul(mapID, x, y)
    return fadeAtPlayerPosition(x, y, pinFadePlayerPosition(mapID))
end

-- Size and fade from settings. Pins are square and integer-sized.
-- fadeMul (optional) is an extra 0-1 multiplier (near-player fade).
local function basePinLook()
    return clamp(QG:Get("mapPinSize"), 0.7, 1.5), clamp(QG:Get("mapPinFade"), 0.15, 1)
end
MI.BasePinLook = basePinLook

local function applyLook(p, baseW, baseH, fadeMul)
    if not p then return end
    -- Master size slider, then the per-type slider as a ratio against
    -- its factory default, so at default sliders the game's own POI
    -- size (NativeArt.SIZE, passed as baseW) is what you see.
    local sz, baseAlpha = basePinLook()
    local rel = typeSizeMul(p._qgKind, p._qgMinimap, p._qgIconKind)
    local factory = 1
    if p._qgMinimap then
        factory = 1 -- minimap slider default is 1
    elseif p._qgKind == "spawn" then
        factory = (OBJ_SIZE_DEFAULT[p._qgIconKind or "slay"] or 1)
    end
    if factory and factory > 0 then sz = sz * (rel / factory) end
    local fade = baseAlpha * clamp(fadeMul or 1, 0, 1)
    p._qgAlpha = fade
    local side = pix((baseW or baseH or 20) * sz)
    if side < 6 then side = 6 end
    -- Size matches the game's own POI on this map (see NativeArt.SIZE).
    -- No extra pixels for a ring: there is no glow.
    p:SetSize(side, side)
    if p.icon then
        p.icon:ClearAllPoints()
        p.icon:SetSize(side, side)
        p.icon:SetPoint("CENTER")
        p.icon:SetAllPoints(p)
        p.icon:SetAlpha(fade)
        -- 2.0.0-beta.12: our painted icons stay as-painted (vertex white).
        -- A leftover per-quest tint would muddy the swords and bags.
        local src = p._qgNativeSrc
        local ours = type(src) == "string" and src:find("ours:", 1, true)
        if ours or (type(src) == "string" and src:find("portrait:",1,true)) then
            p.icon:SetVertexColor(1, 1, 1, 1)
        elseif p._qgKind == "spawn" and QG:Get("mapPinPerQuestColor") and QG.PinColorForQuest then
            local qr, qg, qb = QG.PinColorForQuest(p.qgQuest or (p.qgEntry and p.qgEntry.questId))
            if qr then
                -- Fallback native gold circle only: 22% toward the quest colour.
                local k = 0.22
                p.icon:SetVertexColor(1 - k + k * qr, 1 - k + k * qg, 1 - k + k * qb, 1)
            end
        end
    end
    if p.num then
        p.num:ClearAllPoints()
        -- On a painted sword or bag, a centre number sits on the art.
        -- A corner count stays readable and does not cover the glyph.
        if p._qgKind == "spawn" then
            p.num:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 1, 2)
            if p.num.SetTextColor then
                -- Metallic gold, not grey, not ivory.
                p.num:SetTextColor(0.83, 0.66, 0.19, 1)
            end
        else
            p.num:SetPoint("CENTER", 0, 0)
        end
        p.num:SetAlpha(fade)
    end
    if p.badge then
        local b = pix(10 * sz)
        if b < 8 then b = 8 end
        p.badge:SetAlpha(fade)
        p.badge:SetSize(b, b)
        p.badge:ClearAllPoints()
        -- Inside the rim, not hanging off the corner.
        p.badge:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 1, 1)
    end
    -- Thick glow rings obscured quest targets. Keep the icon itself clear.
    if p.glow then
        p.glow:Hide()
    end
end

-- Nudge overlapping marks from *different* givers a few pixels apart
-- so two nearby "!" don't sit on top of each other (Questie-like fan).
-- Same-giver collapse has already run; we never merge different NPCs.
local function spreadOverlapping(pins)
    local marks = {}
    for _, p in ipairs(pins) do
        if p.kind == "available" or p.kind == "turnin" or p.kind == "spawn" then
            marks[#marks + 1] = p
        end
    end
    if #marks < 2 then return pins end
    local used, thresh = {}, 0.014
    local t2 = thresh * thresh
    for i = 1, #marks do
        if not used[i] then
            local g = { i }
            used[i] = true
            for j = i + 1, #marks do
                if not used[j] then
                    local dx = (marks[i].x or 0) - (marks[j].x or 0)
                    local dy = (marks[i].y or 0) - (marks[j].y or 0)
                    -- also cluster with any already in the group
                    local close = (dx * dx + dy * dy) <= t2
                    if not close then
                        for k = 2, #g do
                            local m = marks[g[k]]
                            dx = (m.x or 0) - (marks[j].x or 0)
                            dy = (m.y or 0) - (marks[j].y or 0)
                            if dx * dx + dy * dy <= t2 then close = true; break end
                        end
                    end
                    if close then
                        g[#g + 1] = j
                        used[j] = true
                    end
                end
            end
            if #g > 1 then
                -- beta.33.3: nudge each mark a little from ITS OWN spot
                -- (at most 0.6% of the map) so touching marks stay
                -- readable. The old rule re-laid a whole chain of nearby
                -- givers on a ring around their middle, which could move a
                -- "!" several percent away from its NPC in a busy town.
                local r = 0.006
                for k = 1, #g do
                    local m = marks[g[k]]
                    m.trueX, m.trueY = m.trueX or m.x, m.trueY or m.y
                    local ang = (k - 1) * (2 * math.pi / #g) - math.pi / 2
                    m.x = m.trueX + math.cos(ang) * r
                    m.y = m.trueY + math.sin(ang) * r
                end
            end
        end
    end
    return pins
end

local function styleBadge(p, kind)
    if not p.badge then return end
    local i = kind and KIND_CELL[kind]
    if not QG:Get("mapTypeIcons") or i == nil then
        p.badge:Hide()
        return
    end
    local u = 0.125
    p.badge:SetTexture(QG.MEDIA .. "qtypes")
    p.badge:SetTexCoord(i * u, (i + 1) * u, 0, 1)
    p.badge:Show()
end

local function plainStr(n)
    if n == nil then return nil end
    if QG.IsSecret and QG.IsSecret(n) then return nil end
    n = (QG.Plain and QG.Plain(n)) or n
    if type(n) ~= "string" or n == "" then return nil end
    return n
end

local function entityName(e)
    if not e then return nil end
    if e.entityKind == "npc" and e.entityId and QG.Data and QG.Data.GetNpc then
        local n = QG.Data.GetNpc(e.entityId)
        local s = n and plainStr(n.name)
        if s then return s end
    end
    if e.entityKind == "object" and e.entityId and QG.Data and QG.Data.GetObject then
        local n = QG.Data.GetObject(e.entityId)
        local s = n and plainStr(n.name)
        if s then return s end
    end
    if e.npcId and QG.Data and QG.Data.GetNpc then
        local n = QG.Data.GetNpc(e.npcId)
        local s = n and plainStr(n.name)
        if s then return s end
    end
    return plainStr(e.entityName) or plainStr(e.giverName)
end

local function questLabel(m)
    local qid = m and (m.questId or (type(m) == "number" and m) or m.id)
    local q = qid and QG.Data and QG.Data.GetQuest and QG.Data.GetQuest(qid)
    local name = (m and type(m) == "table" and m.name) or (q and q.name)
    if (not plainStr(name)) and qid and C_QuestLog and C_QuestLog.GetTitleForQuestID then
        name = C_QuestLog.GetTitleForQuestID(qid)
    end
    name = QG.AsText(plainStr(name) or (qid and ("Quest " .. tostring(qid))) or "Quest")
    local level = (m and type(m) == "table" and m.level) or (q and q.level)
    level = tonumber(level)
    if level and level > 0 then
        return "[" .. tostring(level) .. "] " .. name, q, qid
    end
    return name, q, qid
end

local function memberFactionOk(m)
    if not m then return true end
    if QG.Data and QG.Data.FactionOkForPin then
        return QG.Data.FactionOkForPin(m)
    end
    return true
end

local function uniqueMembers(members)
    local uniq, order = {}, {}
    for _, m in ipairs(members or {}) do
        if memberFactionOk(m) then
            local qid = m.questId or (type(m) == "number" and m)
            if qid then
                if not uniq[qid] then uniq[qid] = m; order[#order + 1] = m end
            else
                order[#order + 1] = m
            end
        end
    end
    return order
end

-- 2.0.1: quests new in WoW Forever (not in the classic quest database)
local function isForeverNew(m)
    if not QG:Get("markForeverQuests") then return false end
    local qid = type(m) == "table" and (m.questId or m.id) or nil
    local D = QG.Data
    return qid and D and D.IsNewToForever and D.IsNewToForever(qid) or false
end
QG.MapIsForeverNew = isForeverNew

local function tooltipFor(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local e = self.qgEntry
    if not e then GameTooltip:Hide() return end
    local members = e.members or { e }
    local order = uniqueMembers(members)
    if #order == 0 then order = { e } end

    local function titleColor(m)
        if m and m.trivial and TRIVIAL then return TRIVIAL[1], TRIVIAL[2], TRIVIAL[3] end
        return GOLD[1], GOLD[2], GOLD[3]
    end

    if e.kind == "available" or e.hub then
        local giver = entityName(e)
        -- A hub of several NPCs: try to name the first, then "and others".
        if e.hub and #order > 1 then
            local names, seen = {}, {}
            for _, m in ipairs(order) do
                local n = entityName(m)
                if n and not seen[n] then seen[n] = true; names[#names + 1] = n end
                if #names >= 3 then break end
            end
            if #names == 1 then giver = names[1]
            elseif #names > 1 then giver = names[1] .. " and " .. tostring(#names - 1) .. " others"
            end
        end
        local n = e.count or #order
        if n > 1 or #order > 1 then
            local head
            if e.hub then
                head = (giver and (giver .. "  ·  ") or "") .. tostring(n) .. " quests"
            else
                head = (giver and (giver .. "  ·  ") or "") .. tostring(n) .. " available quests"
            end
            QG.SafeTooltipSetText(GameTooltip, head, GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
            local shown = 0
            for _, m in ipairs(order) do
                if shown >= 12 then
                    QG.SafeAddLine(GameTooltip, "... and " .. (#order - shown) .. " more", 1, 1, 1)
                    break
                end
                local mark = (m.kind == "turnin") and "?  " or "!  "
                local extra = ""
                if m.kind == "turnin" then extra = "  (ready to turn in)"
                elseif isForeverNew(m) then extra = "  (new in Forever)" end
                local r, g, b = titleColor(m)
                QG.SafeAddLine(GameTooltip, mark .. questLabel(m) .. extra, r, g, b)
                shown = shown + 1
            end
            QG.SafeAddLine(GameTooltip, "Left-click to open in the quest log.", 1, 1, 1)
        else
            local m = order[1] or e
            if giver then
                QG.SafeTooltipSetText(GameTooltip, giver, GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
                local r, g, b = titleColor(m)
                QG.SafeAddLine(GameTooltip, "!  " .. questLabel(m), r, g, b)
            else
                local r, g, b = titleColor(m)
                QG.SafeTooltipSetText(GameTooltip, questLabel(m), r, g, b)
            end
            QG.SafeAddLine(GameTooltip, "Available quest", GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
            if isForeverNew(m) then
                QG.SafeAddLine(GameTooltip, "New in WoW Forever", GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
            end
            QG.SafeAddLine(GameTooltip, "Left-click to open details.", 1, 1, 1)
        end
    elseif e.kind == "turnin" then
        local giver = entityName(e)
        local m = order[1] or e
        if giver then
            QG.SafeTooltipSetText(GameTooltip, giver, GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
            QG.SafeAddLine(GameTooltip, "?  " .. questLabel(m), GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
        else
            QG.SafeTooltipSetText(GameTooltip, questLabel(m), GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
        end
        QG.SafeAddLine(GameTooltip, "Ready to turn in", GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
        QG.SafeAddLine(GameTooltip, "Left-click to open in the quest log.", 1, 1, 1)
    else
        -- Objective / spawn marks. One line per distinct quest+objective
        -- ("[level] Name / progress"), so a combined Defias camp lists
        -- every quest that shares this NPC type and area.
        local function spawnOrder(list)
            local seen, rows = {}, {}
            for _, m in ipairs(list or {}) do
                local qid = m.questId or (type(m) == "number" and m)
                local key = tostring(qid or "") .. ":" .. tostring(m.text or m.entityId or m.npcId or "")
                if not seen[key] then
                    seen[key] = true
                    rows[#rows + 1] = m
                end
            end
            return rows
        end
        local rows = spawnOrder(members)
        if #rows == 0 then rows = { e } end
        local KIND_WORD = {
            slay = "Kill", loot = "Pick up", interact = "Interact",
            object = "Interact", explore = "Explore", event = "Quest event",
            talk = "Talk", escort = "Escort", drop = "Loot from enemies",
            buy = "Buy", deliver = "Deliver",
        }
        local function kindWord(m)
            local k = (m and (m.iconKind or m.entityKind)) or "slay"
            return KIND_WORD[k] or nil
        end
        local mixedKinds = false
        do
            local seen, n = {}, 0
            for _, m in ipairs(rows) do
                local w = kindWord(m) or "Kill"
                if not seen[w] then seen[w] = true; n = n + 1 end
            end
            mixedKinds = n > 1
        end
        local function spawnLine(m)
            local title = questLabel(m)
            local text = m and m.text
            if text and QG.AsText(text) ~= "" then
                title = title .. " / " .. QG.AsText(text)
            end
            -- When the area mixes types, prefix each row so the
            -- tooltip lists every kind, not just the drawn icon.
            if mixedKinds then
                local w = kindWord(m)
                if w then title = w .. "  ·  " .. title end
            end
            return title
        end
        if #rows > 1 then
            local names, seenN = {}, {}
            for _, m in ipairs(rows) do
                local n = entityName(m)
                -- entityName already Plains; still never use a secret as a key.
                n = plainStr(n)
                if n and not seenN[n] then
                    seenN[n] = true
                    names[#names + 1] = n
                end
                if #names >= 3 then break end
            end
            local head
            if e.areaHub then
                head = "Objectives in this area"
            elseif #names == 1 then
                head = names[1]
            elseif #names > 1 then
                head = names[1] .. " and " .. tostring(#names - 1) .. " others"
            else
                head = tostring(#rows) .. " quests"
            end
            QG.SafeTooltipSetText(GameTooltip, head, GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
            local shown = 0
            for _, m in ipairs(rows) do
                if shown >= 12 then
                    QG.SafeAddLine(GameTooltip, "... and " .. (#rows - shown) .. " more", 1, 1, 1)
                    break
                end
                local r, g, b = titleColor(m)
                QG.SafeAddLine(GameTooltip, spawnLine(m), r, g, b)
                shown = shown + 1
            end
            QG.SafeAddLine(GameTooltip, "Left-click to open in the quest log.", 1, 1, 1)
        else
            local who = entityName(e)
            local m = rows[1] or e
            local title = spawnLine(m)
            QG.SafeTooltipSetText(GameTooltip, title, GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
            who = plainStr(who) or (QG.AsText and QG.AsText(who)) or nil
            if who and who ~= "" then
                QG.SafeAddLine(GameTooltip, who, 1, 1, 1)
            end
            QG.SafeAddLine(GameTooltip, "Left-click to open in the quest log.", 1, 1, 1)
        end
    end
    -- quest-type label, next-in-chain, drop rates
    local qid = e.questId or (e.members and e.members[1] and e.members[1].questId)
    if e.edge then
        QG.SafeAddLine(GameTooltip, "Just off this map", GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
    end
    if e.qkind and KIND_LABEL[e.qkind] then
        QG.SafeAddLine(GameTooltip, KIND_LABEL[e.qkind] .. " quest", GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
    end
    if QG:Get("mapChainTooltip") and qid and QG.Data and QG.Data.NextQuests then
        local nexts = QG.Data.NextQuests(qid)
        for _, n in ipairs(nexts or {}) do
            QG.SafeAddLine(GameTooltip, "Next: " .. (n.name or ("Quest " .. tostring(n.id))), 1, 1, 1)
        end
    end
    if QG:Get("mapDropRates") and QG.Data and QG.Data.FormatDropRate then
        local itemId = e.itemId or (e.entityKind == "item" and e.entityId)
        local npcId = e.npcId or (e.entityKind == "npc" and e.entityId)
        if itemId and npcId then
            local s = QG.Data.FormatDropRate(itemId, npcId)
            if s then QG.SafeAddLine(GameTooltip, "Drop rate: " .. s, 1, 1, 1) end
        end
    end
    QG.SafeAddLine(GameTooltip, "Right-click or Shift-click: set a waypoint (an on-screen arrow, or TomTom if it is installed).", 1, 1, 1)
    GameTooltip:Show()
end

local function acquire(pool, i, parent, forMinimap)
    local p = pool[i]
    if not p then
        p = CreateFrame("Button", nil, parent)
        p:SetFrameStrata(forMinimap and "MEDIUM" or (parent.GetFrameStrata and parent:GetFrameStrata()) or "MEDIUM")
        p.icon = QG.SafeCreateTexture(p, nil, "ARTWORK")
        p.icon:SetAllPoints()
        p.num = QG.CreateFontString(p, "OVERLAY", "QGFontPinSmall")
        if not p.num then p.num = QG.CreateFontString(p, "OVERLAY", "QGFontPin") end
        p.num:SetPoint("CENTER", 0, 0)
        p.num:SetTextColor(1, 1, 1)
        p.badge = QG.SafeCreateTexture(p, nil, "OVERLAY")
        p.badge:SetSize(10, 10)
        p.badge:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 1, 1)
        p.badge:Hide()
        p.glow = QG.SafeCreateTexture(p, nil, "BACKGROUND")
        p.glow:SetPoint("CENTER")
        p.glow:SetTexture(QG.MEDIA .. "qpins")
        p.glow:SetTexCoord(0.75, 1, 0, 1)
        if p.glow.SetBlendMode then p.glow:SetBlendMode("ADD") end
        p.glow:Hide()
        if QG.ReceiveMouse then QG.ReceiveMouse(p) else p:EnableMouse(true) end
        p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        p:SetScript("OnEnter", tooltipFor)
        p:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        p:SetScript("OnClick", function(self, button)
            local e = self.qgEntry
            if not e then return end
            -- Right-click, and Shift-click, set OUR waypoint (on-screen
            -- arrow). When TomTom is installed, Way.Set hands the point
            -- off to it as well.
            local shift = IsShiftKeyDown and IsShiftKeyDown()
            if button == "RightButton" or (button == "LeftButton" and shift) then
                if QG.Way and QG.Way.SetFromEntry then
                    QG.Way.SetFromEntry(e)
                elseif QG.TomTom and QG.TomTom.SendEntry then
                    QG.TomTom.SendEntry(e)
                end
                return
            end
            local members = e.members or { e }
            local ids, seen = {}, {}
            local function add(v)
                local id = v
                if type(v) == "table" then id = v.questId or v.id end
                id = tonumber(id)
                if id and not seen[id] then
                    seen[id] = true
                    ids[#ids + 1] = id
                end
            end
            for _, m in ipairs(members) do add(m) end
            add(e.questId)
            if type(e.quests) == "table" then
                for _, q in ipairs(e.quests) do add(q) end
            end
            local qid = ids[1]
            if not qid then return end
            local map = self._qgStandaloneMap and QG.LogMap
            if map and map.SelectQuestInMap and map:SelectQuestInMap(qid) then return end
            if QG.OpenQuestLog then
                QG:OpenQuestLog(qid, { members = ids, keepMap = self._qgStandaloneMap == false and not forMinimap })
            end
        end)
        pool[i] = p
    end
    p:SetParent(parent)
    p:Show()
    return p
end

local function hideFrom(pool, from)
    for i = from, #pool do if pool[i] then pool[i]:Hide() end end
end

-- Continent / world / cosmic. Same rule ObjectivePins already uses.
local function isContinentMap(mapID)
    if not (C_Map and C_Map.GetMapInfo) then return false end
    local ok, info = pcall(C_Map and C_Map.GetMapInfo, mapID)
    if not ok or type(info) ~= "table" or not info.mapType then return false end
    local cap = 2
    if Enum and Enum.UIMapType and Enum.UIMapType.Continent then
        cap = Enum.UIMapType.Continent
    end
    return info.mapType <= cap
end

local function hideOnContinent(mapID)
    return QG:Get("mapHideOnContinent") and isContinentMap(mapID)
end
MI.HideOnContinent = hideOnContinent

-- Best-effort "is this pin in an explored tile?" Conservative: if we
-- cannot tell, we leave the pin (never starve the map).
local function isExploredAt(mapID, x, y)
    if QG:Get("revealUnexplored") then return true end
    if not QG:Get("mapHideUnexplored") then return true end
    if not (C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures) then
        return true
    end
    local ok, list = pcall(C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures, mapID)
    if not ok or type(list) ~= "table" or #list == 0 then return true end
    x, y = tonumber(x) or 0, tonumber(y) or 0
    local anyRect = false
    for _, t in ipairs(list) do
        if type(t) == "table" then
            local x1 = t.left or t.minX or t.x
            local y1 = t.top or t.minY or t.y
            local x2 = t.right or t.maxX
            local y2 = t.bottom or t.maxY
            if x1 and y1 and t.width and t.height and not x2 then
                x2 = x1 + t.width
                y2 = y1 + t.height
            end
            if x1 and y1 and x2 and y2 then
                -- If values look like 0-100, normalise; if they look like
                -- pixels (> 2), we cannot place them reliably — skip.
                if x1 > 1.5 or x2 > 1.5 or y1 > 1.5 or y2 > 1.5 then
                    if x1 <= 100 and x2 <= 100 then
                        x1, x2, y1, y2 = x1 / 100, x2 / 100, y1 / 100, y2 / 100
                    else
                        -- unknown space; do not hide on this rect
                    end
                end
                if x2 and x2 <= 1.5 then
                    anyRect = true
                    local loX, hiX = math.min(x1, x2), math.max(x1, x2)
                    local loY, hiY = math.min(y1, y2), math.max(y1, y2)
                    if x >= loX and x <= hiX and y >= loY and y <= hiY then
                        return true
                    end
                end
            end
        end
    end
    -- We saw interpretable rects and the pin was in none of them.
    if anyRect then return false end
    return true
end

local function applyIconCap(pins)
    local cap = (QG.Perf and QG.Perf.IconCap and QG.Perf.IconCap()) or tonumber(QG:Get("mapIconCap")) or 0
    if cap <= 0 or #pins <= cap then return pins end
    -- Keep in-log objectives and turn-ins when a cap is set; drop surplus available "!" first.
    local rank = { turnin = 1, spawn = 2, cluster = 3, available = 4 }
    local copy = {}
    for i = 1, #pins do copy[i] = pins[i] end
    table.sort(copy, function(a, b)
        local ra, rb = rank[a.kind] or 5, rank[b.kind] or 5
        if ra ~= rb then return ra < rb end
        return (tonumber(a.questId) or 0) < (tonumber(b.questId) or 0)
    end)
    local out = {}
    for i = 1, cap do out[i] = copy[i] end
    return out
end

-- 2.0.0-beta.31: cache collect() so the 0.5s minimap ticker (and a
-- simultaneous DATA_PINS_DIRTY / world-map refresh) does not walk
-- AvailablePins, Cluster and Merge on every tick when the log and
-- the map have not changed. Callers may sort the returned table or
-- set _emphasized / _dimmed; those mutations are cleared on a hit.
local collectCache, minimapCollectCache = {}, {}
local mapRenderRevision = 0

local function mapSettingsStamp()
    local s = 0
    local function flag(key, n)
        local v = QG:Get(key)
        if v and v ~= 0 then s = s + n end
    end
    flag("mapAvailableIcons", 1)
    flag("mapObjectiveSpawns", 2)
    flag("mapTurnInIcons", 4)
    flag("mapHideOnContinent", 8)
    flag("mapHideUnexplored", 16)
    flag("revealUnexplored", 32)
    flag("mapNativePOI", 64)
    flag("mapHideUntracked", 128)
    flag("mapEdgeIcons", 256)
    flag("mapShowTrivial", 512)
    flag("mapLevelFilter", 1024)
    flag("mapClusterIcons", 2048)
    s = s + (tonumber(QG:Get("mapAvailablePerQuest")) or 0) * 10007
    s = s + (tonumber(QG:Get("mapObjectivePerQuest")) or 0) * 100003
    -- 2.0.0: performance density changes the marks too
    local dens = { low = 1, normal = 2, high = 3 }
    s = s + (dens[QG:Get("perfMarkDensity")] or 2) * 1000003
    local lvl = 0
    if UnitLevel then
        local ok, v = QG.SV(pcall(UnitLevel, "player"))
        if ok and type(v) == "number" then lvl = v end
    end
    return s, lvl
end

local function collectSig(mapID)
    local n, acc, watches = 0, 0, nil
    if QG.Data and QG.Data.LogStamp then
        n, acc, watches = QG.Data.LogStamp(QG:Get("mapHideUntracked"))
        n, acc = tonumber(n) or 0, tonumber(acc) or 0
    end
    local ss, lvl = mapSettingsStamp()
    local idx = (QG.Data and QG.Data.indexed) and ((QG.Data.buildGen or 0) + 1) or 0
    return string.format("%d:%d:%d:%d:%d:%d", mapID or 0, n, acc, ss, lvl, idx)
        .. ":" .. tostring(tonumber(QG:Get("mapIconCap")) or 0) .. ":" .. mapRenderRevision
        .. ":" .. (watches or "")
end

local function collectCompute(mapID, minimap)
    if not mapID or not QG.Data or not QG.Data.IsReady() then return {} end
    local hideContinent = hideOnContinent(mapID)
    local pins = {}
    -- Filter source maps before clustering or capping. At that point a
    -- sibling pin can't affect a valid same-zone marker's location.
    local minimapRoots = minimap and {} or nil
    if not hideContinent then
        for _, p in ipairs(QG.Data.AvailablePins(mapID, minimapRoots)) do pins[#pins + 1] = p end
        for _, p in ipairs(QG.Data.TurnInPins(mapID, minimapRoots)) do pins[#pins + 1] = p end
    end
    -- ObjectivePins already returns {} on continents.
    for _, p in ipairs(QG.Data.ObjectivePins(mapID, minimapRoots)) do pins[#pins + 1] = p end
    if QG:Get("mapHideUnexplored") and not QG:Get("revealUnexplored") then
        local kept = {}
        for _, p in ipairs(pins) do
            if isExploredAt(mapID, p.x, p.y) then kept[#kept + 1] = p end
        end
        pins = kept
    end
    -- Same-giver collapse (Cluster) for "!" / "?". Objective spawns
    -- become one native icon per geographic area (MergeObjectiveAreas,
    -- ~12% of the map, average-linkage (centroid distance), across quests), then a cap
    -- of a few areas per quest. Combined tooltip lists what's there.
    -- Zones do not merge different nearby givers into a numbered hub.
    -- Continents still use one mark per town so EK is readable.
    local clustered = QG.Data.Cluster(pins)
    if QG.Data.MergeObjectiveAreas then
        clustered = QG.Data.MergeObjectiveAreas(clustered, QG.AREA_DIST or 0.12)
    end
    if QG.Data.CapSpawnsPerQuest then
        local cap = (QG.Perf and QG.Perf.ObjectivePerQuest and QG.Perf.ObjectivePerQuest())
            or tonumber(QG:Get("mapObjectivePerQuest")) or (QG.OBJECTIVE_PER_QUEST or 4)
        clustered = QG.Data.CapSpawnsPerQuest(clustered, cap)
    end
    if isContinentMap(mapID) then
        local r = (QG.CONTINENT_HUB_DIST or 0.038)
        if QG.Data.MergeHubs then clustered = QG.Data.MergeHubs(clustered, r) end
        return applyIconCap(clustered)
    end
    -- Edge marks after merge, cap and spread so they stay on the border
    -- and are not absorbed into an area blob or dropped by the cap.
    local result = applyIconCap(spreadOverlapping(clustered))
    if not minimap and QG:Get("mapEdgeIcons") and QG.Data.EdgePins then
        for _, p in ipairs(QG.Data.EdgePins(mapID) or {}) do
            result[#result + 1] = p
        end
    end
    return result
end

local function collect(mapID, minimap, signature)
    local cache = minimap and minimapCollectCache or collectCache
    if not mapID or not QG.Data or not QG.Data.IsReady or not QG.Data.IsReady() then
        cache.mapID, cache.sig, cache.pins = nil, nil, nil
        return {}
    end
    local sig = signature or collectSig(mapID)
    if cache.mapID == mapID and cache.sig == sig and cache.pins then
        if QG._perf then QG._perf.collectHit = (QG._perf.collectHit or 0) + 1 end
        for _, e in ipairs(cache.pins) do
            e._emphasized = nil
            e._dimmed = nil
        end
        return cache.pins
    end
    if QG._perf then QG._perf.collectMiss = (QG._perf.collectMiss or 0) + 1 end
    local pins = collectCompute(mapID, minimap)
    cache.mapID, cache.sig, cache.pins = mapID, sig, pins
    return pins
end


-- A mark belongs to the focused quest if its questId matches, or any
-- clustered member does. Selecting a quest emphasizes those marks and
-- dims the others; every in-log objective stays on the map.

------------------------------------------------------------------------
-- Area polygons: native QuestPOIFrame blob when the client has one;
-- otherwise a filled scanline hull of the spawn cluster. Original
-- drawing (not Questie textures or code).
------------------------------------------------------------------------
local areaTex, areaUsed = {}, 0

local function hideAreas()
    for i = 1, #areaTex do
        if areaTex[i] then areaTex[i]:Hide() end
    end
    areaUsed = 0
end

local function nextArea(host)
    areaUsed = areaUsed + 1
    local t = areaTex[areaUsed]
    if not t then
        t = QG.SafeCreateTexture(host, nil, "ARTWORK", nil, -4)
        areaTex[areaUsed] = t
    end
    if t.SetParent then t:SetParent(host) end
    t:ClearAllPoints()
    t:Show()
    return t
end

-- Filled fallback for when the native QuestPOIFrame / Blob widget is
-- missing. Axis-aligned horizontal scanlines: a real filled area, no
-- SetRotation. The beta.5 path (a faint glow disc plus rotated line
-- textures) painted only stray thin blue segments when rotation failed
-- or the fill was too faint on the parchment.
local function paintStrip(host, x1, x2, y, thick, r, g, b, a, sublevel)
    local w = (x2 or 0) - (x1 or 0)
    if not w or w < 0.75 then return end
    local t = nextArea(host)
    if t.SetDrawLayer then QG.SafeSetDrawLayer(t, "ARTWORK", sublevel or -6) end
    if t.SetColorTexture then
        t:SetColorTexture(r, g, b, a)
    elseif t.SetTexture then
        t:SetTexture(QG.MEDIA .. "glow_round")
        if t.SetVertexColor then t:SetVertexColor(r, g, b, a) end
    end
    t:SetSize(w, thick)
    t:SetPoint("CENTER", host, "TOPLEFT", (x1 + x2) / 2, -y)
end

-- Push vertices out from the centroid so a nearly-collinear cluster
-- still paints a visible blob, not a sliver that reads as a line.
local function inflatePts(pts, minR, pad)
    minR = minR or 22
    pad = pad or 8
    local cx, cy, n = 0, 0, #pts
    if n < 1 then return pts end
    for i = 1, n do cx, cy = cx + pts[i].x, cy + pts[i].y end
    cx, cy = cx / n, cy / n
    for i = 1, n do
        local p = pts[i]
        local dx, dy = p.x - cx, p.y - cy
        local r = math.sqrt(dx * dx + dy * dy)
        if r < 1 then
            local ang = (i / n) * 6.283185307179586
            p.x = cx + minR * math.cos(ang)
            p.y = cy + minR * math.sin(ang)
        else
            local want = math.max(minR, r + pad)
            p.x = cx + dx / r * want
            p.y = cy + dy / r * want
        end
    end
    return pts
end

-- Public so QA can count strips for a known hull without a live client.
function MI.ScanlineSpans(pts, step)
    step = step or 2
    if not pts or #pts < 3 then return {} end
    local miny, maxy = 1e9, -1e9
    local n = #pts
    for i = 1, n do
        if pts[i].y < miny then miny = pts[i].y end
        if pts[i].y > maxy then maxy = pts[i].y end
    end
    miny, maxy = math.floor(miny), math.ceil(maxy)
    if maxy - miny > 420 then step = math.max(step, 3) end
    local spans = {}
    for y = miny, maxy, step do
        local xs = {}
        for i = 1, n do
            local a, b = pts[i], pts[(i % n) + 1]
            local y1, y2 = a.y, b.y
            if (y1 <= y and y2 > y) or (y2 <= y and y1 > y) then
                local dy = y2 - y1
                if dy == 0 then dy = 1 end
                xs[#xs + 1] = a.x + (y - y1) / dy * (b.x - a.x)
            end
        end
        table.sort(xs)
        for i = 1, #xs - 1, 2 do
            local x1, x2 = xs[i], xs[i + 1]
            if x2 - x1 >= 1 then
                spans[#spans + 1] = { x1 = x1, x2 = x2, y = y, h = step + 0.4 }
            end
        end
    end
    return spans
end

local function drawArea(host, art, hull, zm)
    if not host or not art or not hull or #hull < 3 then return 0 end
    local w, h = art:GetSize()
    if not w or w == 0 then return 0 end
    zm = zm or 1
    local pts, cx, cy = {}, 0, 0
    for i = 1, #hull do
        local px = (hull[i].x or 0) * w
        local py = (hull[i].y or 0) * h
        pts[i] = { x = px, y = py }
        cx, cy = cx + px, cy + py
    end
    pts = inflatePts(pts, 22 * zm, 8 * zm)
    -- Native-like filled blue (not a gold disc and not rotated strokes).
    local spans = MI.ScanlineSpans(pts, 2)
    for _, s in ipairs(spans) do
        paintStrip(host, s.x1, s.x2, s.y, s.h, 0.18, 0.46, 0.95, 0.42, -6)
    end
    -- A slightly darker rim, still axis-aligned (dots along each edge).
    local n = #pts
    for i = 1, n do
        local a, b = pts[i], pts[(i % n) + 1]
        local dx, dy = b.x - a.x, b.y - a.y
        local len = math.sqrt(dx * dx + dy * dy)
        if len >= 2 then
            local steps = math.max(2, math.floor(len / 4))
            for k = 0, steps do
                local t = k / steps
                local x, y = a.x + dx * t, a.y + dy * t
                paintStrip(host, x - 1.6, x + 1.6, y, 3.2, 0.35, 0.65, 1.00, 0.70, -5)
            end
        end
    end
    return #spans
end

local function hullFor(e)
    if not QG:Get("mapAreaPolygons") then return nil end
    -- Areas are for slay / event packs (a "kill zone" or "do this here").
    -- A single loot node does not get a polygon.
    local ik = e.iconKind or e.entityKind
    if ik and ik ~= "slay" and ik ~= "event" and ik ~= "npc" and ik ~= "monster" then
        return nil
    end
    local pts = {}
    if type(e.members) == "table" then
        for _, m in ipairs(e.members) do
            if m.x and m.y then pts[#pts + 1] = { x = m.x, y = m.y } end
        end
    end
    if #pts < 3 then return nil end
    if QG.Data and QG.Data.ConvexHull then return QG.Data.ConvexHull(pts) end
    return pts
end

local function pinBelongsTo(e, questID)
    if not questID or not e then return true end
    if e.questId == questID then return true end
    if type(e.members) == "table" then
        for _, m in ipairs(e.members) do
            if m.questId == questID then return true end
        end
    end
    -- An available mark at a giver who also starts this quest.
    if type(e.quests) == "table" then
        for _, q in ipairs(e.quests) do
            if q == questID or (type(q) == "table" and q.id == questID) then return true end
        end
    end
    return false
end

-- 2.0.0-beta.33: "active quest only". Objective icons and quest areas
-- show for one quest at a time: the one open in the Quest Log, else the
-- last one you clicked (log or tracker), else the top tracked quest.
-- Available "!" and turn-in "?" marks always show; RareScanner icons are
-- drawn by Compat and are never filtered here.
local function inLog(id)
    if not id then return false end
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local ok, i = pcall(C_QuestLog.GetLogIndexForQuestID, id)
        if ok then return (tonumber(i) or 0) > 0 end
    end
    if GetQuestLogIndexByID then
        local ok, i = pcall(GetQuestLogIndexByID, id)
        if ok then return (tonumber(i) or 0) > 0 end
    end
    return true
end
function QG.SetActiveQuest(id)
    id = tonumber(id)
    if QG._activeQuest == id then return end
    QG._activeQuest = id
    QG:Fire("ACTIVE_QUEST_CHANGED", id)
end
local function questLeftLog(id)
    if id and id == QG._activeQuest then QG.SetActiveQuest(nil) end
end
QG:RegisterEvent("QUEST_REMOVED", questLeftLog)
QG:RegisterEvent("QUEST_TURNED_IN", questLeftLog)

function QG.ActiveQuest()
    local s = QG.GetSelectedQuest and QG.GetSelectedQuest()
    if s then return s end
    local a = QG._activeQuest
    if a and inLog(a) then return a end
    if QG._trackerTopQuest and inLog(QG._trackerTopQuest) then return QG._trackerTopQuest end
    -- tracker off: first watched quest in the log, else the first quest
    local ids = QG.QuestLogIds and QG.QuestLogIds() or {}
    for _, id in ipairs(ids) do
        if C_QuestLog and C_QuestLog.GetQuestWatchType then
            local ok, w = pcall(C_QuestLog.GetQuestWatchType, id)
            if ok and w ~= nil then return id end
        elseif IsQuestWatched and GetQuestLogIndexByID then
            local ok, i = pcall(GetQuestLogIndexByID, id)
            if ok and i and i > 0 then
                local ok2, w = pcall(IsQuestWatched, i)
                if ok2 and w then return id end
            end
        end
    end
    return ids[1]
end
local function canvasSelection()
    local map = QG.LogMap
    if map and map.host == "map" then
        return map.GetSelectedQuestInMap and map:GetSelectedQuestInMap()
    end
    return QG.GetSelectedQuest and QG.GetSelectedQuest()
end

-- L and M begin with the same current quest. A deliberate map-only
-- selection takes precedence while that surface owns the shared canvas.
function MI.ActiveMapQuest(selected)
    local focus = selected or canvasSelection()
    if focus and inLog(focus) then return focus end
    local explicit = QG._activeQuest
    if explicit and inLog(explicit) then return explicit end
    if C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID then
        local ok, id = pcall(C_SuperTrack.GetSuperTrackedQuestID)
        if ok and QG.Plain then id = QG.Plain(id) end
        if ok and type(id) == "number" and id > 0 and inLog(id) then return id end
    end
    local top = QG._trackerTopQuest
    if top and inLog(top) then return top end
    local ids = QG.QuestLogIds and QG.QuestLogIds() or {}
    local isTracked = QG.Data and QG.Data.IsQuestTracked
    if isTracked then
        for _, id in ipairs(ids) do if isTracked(id) then return id end end
    end
    return ids[1]
end
local function activeOnly()
    return not QG:Get("mapShowAllQuests")
end
MI.ActiveOnly = activeOnly
local function visiblePins(pins, active)
    if not activeOnly() then return pins end
    local out = {}
    for _, e in ipairs(pins) do
        if e.kind == "available" or e.kind == "turnin" or (active and pinBelongsTo(e, active)) then
            out[#out + 1] = e
        end
    end
    return out
end
MI.VisiblePins = visiblePins

-- Size scale with the map art: continent vs a zoomed zone share the same
-- art widget today (SetMap swaps tiles, there is no continuous canvas
-- zoom). Multiplying by art width still tracks a future canvas scale and
-- any UI-scale change of the quest log.
local function zoomMul(art)
    -- Hold the scale at 1 so NativeArt.SIZE is what you see on the
    -- quest-log map (34 / 34 / 30 at default sliders). A very small
    -- canvas is the only case that shrinks further.
    local w = art and art.GetWidth and art:GetWidth()
    w = tonumber(w) or 0
    if w > 0 and w < 280 then
        return math.max(0.85, w / 280)
    end
    return 1
end

local function logWindowShown()
    -- 2.0.0: the one map canvas may sit in the L window or the M window
    if QG.MapCanvasShown then return QG.MapCanvasShown() end
    local w = QG.QuestLogFrame or _G.QuestingGateQuestLog or _G.QuestingGateLog
    if w and w.IsShown then
        local ok, shown = pcall(w.IsShown, w)
        if ok then return shown and true or false end
    end
    return false
end

local lastLog = { mapID = nil, sig = nil, selected = nil, built = false }

local function sameQuestSet(a, b)
    if not a or not b then return a == b end
    for id in pairs(a) do if not b[id] then return false end end
    for id in pairs(b) do if not a[id] then return false end end
    return true
end

function MI:RefreshLog(force)
    -- Skip the full pin rebuild (and the perf counter) when the L
    -- window is closed. Hide leftover pins / RareScanner mirrors
    -- cheaply; do not call RequestRareRefresh (that used to walk
    -- RS on every dirty tick with the window shut).
    local M = QG.LogMap
    if not logWindowShown() or (M and M.IsArtReady and not M:IsArtReady()) then
        hideFrom(logPins, 1)
        if hideAreas then hideAreas() end
        if QG.Compat and QG.Compat.HideRarePins then
            pcall(QG.Compat.HideRarePins, QG.Compat)
        end
        lastLog.built = false
        self.nativeAreaQuestIDs, self.nativeAreaMapID = nil, nil
        if QG._perf then QG._perf.logSkip = (QG._perf.logSkip or 0) + 1 end
        return
    end
    if not M or not M.GetArt then hideFrom(logPins, 1); hideAreas() return end
    local art, w, h
    if M.GetArtRect then
        art, w, h = M:GetArtRect()
    else
        art = M:GetArt()
        if art and art.GetSize then w, h = art:GetSize() end
    end
    local mapID = M.GetMapID and M:GetMapID()
    if not art or not mapID then hideFrom(logPins, 1) return end
    if (not w or w == 0 or not h or h == 0) and art.GetSize then
        w, h = art:GetSize()
    end
    if not w or w == 0 then hideFrom(logPins, 1); lastLog.built = false; return end
    local host = (MI.SyncLogHost and MI:SyncLogHost(art, w, h)) or hostLog()
    if not host then hideFrom(logPins, 1); lastLog.built = false; return end
    local selected = canvasSelection()
    local sig = collectSig(mapID)
    -- Native POI rows can arrive or move while quest log progress stays
    -- the same. Repaint the blob and area pins when the snapshot changes.
    local nativePOIStamp = M.nativePOIStamp
    local activeNow = MI.ActiveMapQuest(selected)
    -- beta.33.3: pins are placed in pixels from the art's corner, so a
    -- new art size (zoom, the M window, a resized log) or a new host must
    -- re-place them. Skipping here left every mark at its old spot.
    local geo = string.format("%d:%d:%s", math.floor(w + 0.5), math.floor(h + 0.5), tostring(M.host))
    if not force and lastLog.built and lastLog.mapID == mapID and lastLog.sig == sig
        and lastLog.selected == selected and lastLog.active == activeNow and lastLog.geo == geo
        and lastLog.nativePOIStamp == nativePOIStamp then
        if QG._perf then QG._perf.logSkip = (QG._perf.logSkip or 0) + 1 end
        return
    end
    if QG._perf then QG._perf.log = (QG._perf.log or 0) + 1 end
    local active = activeNow
    local pins = MI:CollectForCanvas(mapID, active, sig)
    -- Always draw every in-log (tracked) objective and every available /
    -- turn-in mark. Selecting a quest emphasizes its marks and dims the
    -- others; it must not hide them (Scott, beta.4: details open, the
    -- map went almost empty except two misclassified talk bubbles).
    if selected then
        for _, e in ipairs(pins) do
            local mine = pinBelongsTo(e, selected)
            e._emphasized = mine
            e._dimmed = not mine
        end
    end
    -- In-log objective marks sit clearly above available "!" marks;
    -- turn-ins stay on top. (beta.5 overwrote a +8 available level with
    -- rank.available=3 and left spawn at +1, so slay/loot sat under a
    -- pile of "!" and disappeared.)
    local rank = { spawn = 6, cluster = 8, available = 14, turnin = 16 }
    MI.PIN_RANK = rank
    table.sort(pins, function(a, b)
        return (rank[a.kind] or 2) < (rank[b.kind] or 2)
    end)
    local zm = zoomMul(art)
    -- Areas first, under the icons. Prefer the native quest blob
    -- (QuestPOIFrame:SetMapID + DrawBlob). Hulls are a filled fallback
    -- only, when that widget is missing or will not bind to this map.
    hideAreas()
    local qids, seenQ = {}, {}
    local function takeQ(id)
        id = tonumber(id)
        if id and id > 0 and not seenQ[id] then
            seenQ[id] = true
            qids[#qids + 1] = id
        end
    end
    for _, e in ipairs(activeOnly() and {} or pins) do
        if e.kind == "spawn" or e.kind == "turnin" then
            takeQ(e.questId)
            if type(e.members) == "table" then
                for _, m in ipairs(e.members) do takeQ(m.questId) end
            end
        end
    end
    takeQ(active)
    local nativeOk = false
    if QG.QuestBlob and QG.QuestBlob.Refresh then
        nativeOk = QG.QuestBlob:Refresh(host, art, mapID, qids, active, activeOnly()) and true or false
    end
    MI.usedNativeBlob = nativeOk
    if nativeOk and QG:Get("mapObjectiveSpawns") and QG.NativeAreas then
        local point = M.nativeActiveObjective
        if point and (point.q ~= active or point.mapID ~= mapID) then point = nil end
        pins = QG.NativeAreas:Apply(host, art, mapID, QG.QuestBlob.questIDs or qids, pins,
            collectCache.sig, selected, nativePOIStamp, point)
        if QG:Get("mapHideUnexplored") and not QG:Get("revealUnexplored") then
            local explored = {}
            for _,e in ipairs(pins) do
                if not e.nativeArea or isExploredAt(mapID,e.x,e.y) then explored[#explored+1]=e end
            end
            pins = explored
        end
        if selected then
            for _,e in ipairs(pins) do
                e._emphasized = pinBelongsTo(e, selected)
                e._dimmed = not e._emphasized
            end
        end
    elseif QG.NativeAreas then QG.NativeAreas:Cancel() end
    -- No convex-hull fallback. The game's questPOI blob is the shaded
    -- area; if this client has no QuestPOIFrame we leave the map without
    -- invented outlines (beta.5's rotated bars were the stray blue lines).
    local hostLevel = (host.GetFrameLevel and host:GetFrameLevel()) or 10
    local areaQuestIDs
    for i, e in ipairs(pins) do
        if e.nativeArea then
            areaQuestIDs = areaQuestIDs or {}
            if e.nativeAreaQuestIDs then
                for id in pairs(e.nativeAreaQuestIDs) do areaQuestIDs[id] = true end
            else
                if e.questId then areaQuestIDs[e.questId] = true end
                for _, member in ipairs(e.members or {}) do
                    if member.questId then areaQuestIDs[member.questId] = true end
                end
            end
        end
        local p = acquire(logPins, i, host, false)
        p.qgEntry, p.qgQuest, p.qgDB = e, e.questId, true
        p._qgStandaloneMap = M.host == "map"
        p._qgKind, p._qgMinimap = e.kind, false
        local nf = nearFadeMul(mapID, e.x, e.y)
        local emp = e._emphasized and 1.22 or 1
        -- Dim other quests, but keep in-log objective marks readable
        -- (0.48 made slay/loot nearly disappear under the "!").
        -- 2.0.0-beta.33.1: "!" and "?" marks are never dimmed or faded;
        -- only other quests' objective marks step back a little.
        if e.kind == "available" or e.kind == "turnin" then
            nf = 1
        elseif e._dimmed then
            nf = nf * 0.82
        end
        if e.kind == "available" then
            styleAvailable(p, e.trivial, e.pinStyle); styleBadge(p, e.qkind)
            -- A count badge only when several different quests share a
            -- giver or a town hub (helpful).
            if e.count and e.count > 1 then
                if QG.EnsureFont then QG.EnsureFont(p.num) end
                QG.SafeSetText(p.num, tostring(e.count))
                if p.num.SetTextColor then p.num:SetTextColor(1, 1, 1, 1) end
            elseif p.num and QG.SafeSetText then
                QG.SafeSetText(p.num, "")
            end
            -- Quest-log map: the game's own POI sizes (NativeArt.SIZE).
            -- typeSizeMul still applies the player's size sliders; at
            -- default 1.0 the "!" / "?" are 34 and objectives are 30.
            local sa = (QG.NativeArt and QG.NativeArt.Size and QG.NativeArt.Size("available", "log")) or 34
            applyLook(p, sa * zm * emp, sa * zm * emp, nf)
        elseif e.kind == "turnin" then
            styleTurnin(p, e.pinStyle); styleBadge(p, nil)
            if e.count and e.count > 1 then QG.SafeSetText(p.num, tostring(e.count)) end
            local st = (QG.NativeArt and QG.NativeArt.Size and QG.NativeArt.Size("turnin", "log")) or 34
            applyLook(p, st * zm * emp, st * zm * emp, nf)
        elseif e.kind == "cluster" then
            -- leftover path (should not be produced after 1.6.2 Cluster)
            styleCluster(p, e.count); styleBadge(p, nil)
            local sc = (QG.NativeArt and QG.NativeArt.Size and QG.NativeArt.Size("available", "log")) or 20
            applyLook(p, sc * zm, sc * zm, nf)
        else
            styleSpawn(p, e.iconKind or e.entityKind); styleBadge(p, nil)
            -- A grouped objective count is not a route stop number.
            if e.count and e.count > 1 then
                if QG.EnsureFont then QG.EnsureFont(p.num) end
                QG.SafeSetText(p.num, "×" .. e.count)
                if p.num.SetTextColor then p.num:SetTextColor(0, 0, 0, 1) end
            elseif p.num and QG.SafeSetText then
                QG.SafeSetText(p.num, "")
            end
            local ss = (QG.NativeArt and QG.NativeArt.Size and QG.NativeArt.Size("spawn", "log")) or 30
            applyLook(p, ss * zm * emp, ss * zm * emp, nf)
        end
        p:ClearAllPoints()
        -- Same rect the map tiles were drawn into (GetArtRect), so a
        -- giver at (0.56, 0.47) sits on Sentinel Hill, not out at sea.
        local ox, oy = snapOff(art, (e.x or 0) * w, -(e.y or 0) * h)
        p:SetPoint("CENTER", art, "TOPLEFT", ox, oy)
        -- One frame-level write, never overwritten by a lower rank.
        -- Above the inset gold-trim frame (parent inset + 30).
        p:SetFrameLevel(hostLevel + (rank[e.kind] or 5))
        if art.GetFrameStrata and p.SetFrameStrata then
            p:SetFrameStrata(art:GetFrameStrata() or "HIGH")
        end
        if QG.ReceiveMouse then QG.ReceiveMouse(p) end
    end
    hideFrom(logPins, #pins + 1)
    MI.logCount = #pins
    lastLog.mapID, lastLog.sig, lastLog.selected, lastLog.built = mapID, sig, selected, true
    lastLog.active = activeNow
    lastLog.geo = geo
    lastLog.nativePOIStamp = nativePOIStamp
    local areaMapID = areaQuestIDs and mapID
    local areaChanged = areaMapID ~= self.nativeAreaMapID or not sameQuestSet(areaQuestIDs, self.nativeAreaQuestIDs)
    self.nativeAreaMapID, self.nativeAreaQuestIDs = areaMapID, areaQuestIDs
    -- Reconcile the underlying game points only after the centered pins are rendered.
    if (force or areaChanged) and M.RefreshPins then M:RefreshPins(true) end
    if QG.Compat and QG.Compat.RaiseForeignMapPins then QG.Compat:RaiseForeignMapPins() end
    if QG.Compat and QG.Compat.RequestRareRefresh then
        pcall(QG.Compat.RequestRareRefresh, QG.Compat)
    elseif QG.Compat and QG.Compat.RefreshRarePins then
        pcall(QG.Compat.RefreshRarePins, QG.Compat)
    end
end

------------------------------------------------------------------------
-- Minimap
------------------------------------------------------------------------
local YARDS = { [0] = 233, [1] = 200, [2] = 166, [3] = 133, [4] = 100, [5] = 66 }

local function viewRadius()
    if C_Minimap and C_Minimap.GetViewRadius then
        local r = QG.SV(C_Minimap.GetViewRadius())
        if type(r) == "number" and r > 0 then return r end
    end
    local z = Minimap and Minimap.GetZoom and QG.SV(Minimap:GetZoom()) or 0
    return YARDS[z] or 150
end

local function world(map, x, y)
    if C_Map and C_Map.GetWorldPosFromMapPos then
        local c, w = QG.Providers.Project and nil, nil
        -- use the API directly
        local continent, pos
        if CreateVector2D then
            local ok, a, b = pcall(C_Map and C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
            if ok then continent, pos = a, b end
        end
        if not pos then
            local ok, a, b = pcall(C_Map and C_Map.GetWorldPosFromMapPos, map, { x = x, y = y })
            if ok then continent, pos = a, b end
        end
        if pos then
            local wx, wy = pos.x, pos.y
            if pos.GetXY then wx, wy = pos:GetXY() end
            if wx then return continent, wx, wy end
        end
    end
    return nil -- Unknown world coordinates must not be treated as yard distances.
end

-- Screen-space rect of a region, in UIParent coordinates. Read-only: safe in combat.
local function mmRect(region)
    if not region then return end
    local l, b, w, h
    if region.GetRect then l, b, w, h = region:GetRect() end
    if not l then
        l = region.GetLeft and region:GetLeft()
        local t = region.GetTop and region:GetTop()
        if not l or not t then return end
        w, h = region:GetWidth(), region:GetHeight()
        b = t - h
    end
    local rs = (region.GetEffectiveScale and region:GetEffectiveScale()) or 1
    local ps = (UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
    if ps <= 0 then return end
    local scale = rs / ps
    return l * scale, b * scale, w * scale, h * scale
end

-- 2.0.0-beta.33: everything that is the same for every pin this frame
-- (player map + world position, zoom scale, facing, minimap rect) is
-- read once per frame, not once per pin. That makes it cheap enough to
-- re-place the pins every frame while you move or turn (no stutter).
local mmCtx, mmCtxStamp = {}, nil
local function frameStamp()
    if GetTime then return GetTime() end
    return nil
end
local function playerMinimapMap()
    return C_Map and C_Map.GetBestMapForUnit and QG.SV(C_Map.GetBestMapForUnit("player"))
end
local function mmContext(pMap, ux, uy)
    local stamp = frameStamp()
    if stamp and mmCtxStamp == stamp and mmCtx.ok ~= nil then return mmCtx end
    mmCtxStamp = stamp
    local c = mmCtx
    c.ok = false
    local Minimap = _G.Minimap
    if not Minimap or not Minimap.GetWidth then return c end
    pMap = pMap or playerMinimapMap()
    if not pMap then return c end
    if not ux or not uy then ux, uy = playerMapPosition(pMap) end
    if not ux or not uy then return c end
    local _, pwx, pwy = world(pMap, ux, uy)
    c.pMap, c.ux, c.uy, c.pwx, c.pwy = pMap, ux, uy, pwx, pwy
    c.fallback = not (type(pwx) == "number" and type(pwy) == "number")
    c.mapWidth, c.mapHeight = nil, nil
    if c.fallback then
        if not (C_Map and C_Map.GetMapWorldSize) then return c end
        local ok, w, h = pcall(C_Map.GetMapWorldSize, pMap)
        if not ok or type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then return c end
        c.mapWidth, c.mapHeight = w, h
    end
    c.uiScale = (Minimap:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    c.half = math.min(Minimap:GetWidth() or 140, Minimap:GetHeight() or 140) * c.uiScale / 2
    c.scale = c.half / viewRadius()
    c.rot = false
    if GetCVar and GetCVar("rotateMinimap") == "1" and GetPlayerFacing then
        local f = QG.SV(GetPlayerFacing()) or 0
        c.rot, c.cos, c.sin = true, math.cos(f), math.sin(f)
    end
    c.l, c.b, c.w, c.h = mmRect(Minimap)
    c.ok = true
    return c
end
MI.MinimapContext = mmContext
function MI.InvalidateMinimapContext() mmCtxStamp = nil; mmCtx.ok = nil end

local function mmPlace(p, mapID, x, y, c)
    if not c.ok then p:Hide() return false end
    local Minimap = _G.Minimap
    -- project onto the player's map (cached on the pin: the pin's spot
    -- never moves, only the player does)
    local wc = p._qgWorld
    if not wc or wc.sourceMap ~= mapID or wc.sourceX ~= x or wc.sourceY ~= y
        or wc.playerMap ~= c.pMap or wc.fallback ~= c.fallback then
        wc = { sourceMap = mapID, sourceX = x, sourceY = y, playerMap = c.pMap, fallback = c.fallback }
        local mx2, my2 = x, y
        if mapID ~= c.pMap then
            local sameZone = QG.Data and QG.Data.MapsShareMinimapZone
            mx2, my2 = nil, nil
            if sameZone and sameZone(mapID, c.pMap) then
                mx2, my2 = QG.Providers.Project(mapID, x, y, c.pMap)
            end
        end
        if not mx2 then
            wc.none = true
        else
            local _, iwx, iwy = world(c.pMap, mx2, my2)
            wc.x, wc.y, wc.wx, wc.wy = mx2, my2, iwx, iwy
        end
        p._qgWorld = wc
    end
    if wc.none then p:Hide() return false end
    local east, north
    if c.fallback then
        east, north = (wc.x - c.ux) * c.mapWidth, (c.uy - wc.y) * c.mapHeight
    else
        if type(wc.wx) ~= "number" or type(wc.wy) ~= "number" then p._qgWorld = nil; p:Hide(); return false end
        east, north = c.pwy - wc.wy, wc.wx - c.pwx
    end
    local half = c.half
    local mx, my = east * c.scale, north * c.scale
    -- rotate with the minimap if that option is on
    if c.rot then
        mx, my = mx * c.cos + my * c.sin, -mx * c.sin + my * c.cos
    end
    local dist = math.sqrt(mx * mx + my * my)
    -- beta.33: the whole icon stays inside the round map, never over the
    -- ring (hide rather than clamp: edge clutter fights RareScanner)
    local pinScale = (p.GetEffectiveScale and p:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local pr = ((p.GetWidth and p:GetWidth()) or 16) * pinScale * 0.5
    if dist + pr > half - 2 then
        p:Hide()
        return false
    end
    mx, my = snapOff(UIParent, mx, my)
    local l, b, w, h = c.l, c.b, c.w, c.h
    if not l then
        -- Fall back to a relative point only when we are not in combat and
        -- the minimap is not treated as protected; otherwise hide this tick.
        if InCombatLockdown and InCombatLockdown() then p:Hide() return false end
        p:ClearAllPoints()
        p:SetPoint("CENTER", Minimap, "CENTER", mx / pinScale, my / pinScale)
        p:Show()
        return true
    end
    p:ClearAllPoints()
    local px, py = snapOff(UIParent, l + w / 2 + mx, b + h / 2 + my)
    p:SetPoint("CENTER", UIParent, "BOTTOMLEFT", px / pinScale, py / pinScale)
    p:Show()
    return true
end

-- Cursor over the minimap -> map coordinates on the player's map (the
-- inverse of mmPlace). Used by the quest-area tooltip. nil when the
-- cursor is outside the round map.
function MI.MinimapCursorToMap()
    local c = mmContext()
    if not c.ok or not c.l or not GetCursorPosition then return nil end
    local cx, cy = GetCursorPosition()
    local s = (UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
    if not cx or s == 0 then return nil end
    cx, cy = cx / s, cy / s
    local mx, my = cx - (c.l + c.w / 2), cy - (c.b + c.h / 2)
    if math.sqrt(mx * mx + my * my) > c.half then return nil end
    if c.rot then
        mx, my = mx * c.cos - my * c.sin, mx * c.sin + my * c.cos
    end
    local east, north = mx / c.scale, my / c.scale
    if c.fallback then
        return c.pMap, c.ux + east / c.mapWidth, c.uy - north / c.mapHeight
    end
    local wx, wy = c.pwx + north, c.pwy - east
    if C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D then
        local cont = select(1, world(c.pMap, c.ux, c.uy))
        local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, cont, CreateVector2D(wx, wy), c.pMap)
        if ok and pos then
            local x, y
            if pos.GetXY then x, y = pos:GetXY() else x, y = pos.x, pos.y end
            if x then return c.pMap, x, y end
        end
    end
    return nil
end

-- 2.0.0-beta.33: smooth minimap pins. The full rebuild stays on the
-- 0.5s ticker; while you are moving, turning or zooming, the pins that
-- already exist are re-placed every frame (~60 Hz cap), using the
-- per-frame context above. Standing still costs one speed/facing read.
function MI.MinimapVisible()
    local mm = _G.Minimap
    if not mm then return false end
    local fn = mm.IsVisible or mm.IsShown
    if not fn then return false end
    local ok, shown = pcall(fn, mm)
    return ok and shown and true or false
end

local lastMM = { mapID = nil, sig = nil, posK = nil, built = false }
local moverAcc, lastFacing, lastZoom, lastPX, lastPY = 0, nil, nil, nil, nil
-- Forever draws its own yellow question marks. QuestPOIs is a minimap
-- filter, not a quest ID or a stable tracking index. Borrow it only while
-- a QG turn-in fits inside the minimap. Never change other tracking rows.
local setTurnInVisible
do
    local visible, owned, busy, manual, exiting = false, false, false, false, false

    local function reconcile()
        local api = C_Minimap
        local id = Enum and Enum.MinimapTrackingFilter and Enum.MinimapTrackingFilter.QuestPOIs
        if not id or not api or not api.GetNumTrackingTypes or not api.GetTrackingFilter
            or not api.GetTrackingInfo or not api.SetTracking then return end
        for i = 1, api.GetNumTrackingTypes() do
            local row = api.GetTrackingFilter(i)
            if row and QG.SV(row.filterID) == id then
                local info = api.GetTrackingInfo(i)
                local active = info and QG.SV(info.active)
                if type(active) ~= "boolean" then return end
                if owned and active then
                    -- An external change wins for the rest of this session.
                    owned, manual = false, true
                elseif visible and active then
                    api.SetTracking(i, false)
                    owned = true
                elseif not visible and owned then
                    api.SetTracking(i, true)
                    owned = false
                end
                return
            end
        end
    end

    local function sync()
        if busy or manual or (not visible and not owned) then return end
        if InCombatLockdown and InCombatLockdown() then return end
        busy = true
        pcall(reconcile)
        busy = false
    end

    setTurnInVisible = function(value)
        if exiting or visible == value then return end
        visible = value
        sync()
    end
    QG:RegisterEvent("MINIMAP_UPDATE_TRACKING", sync)
    QG:RegisterEvent("PLAYER_REGEN_ENABLED", sync)
    QG:RegisterEvent("PLAYER_LOGOUT", function()
        exiting, visible = true, false
        sync()
    end)
end
local function clearMinimapZone()
    setTurnInVisible(false)
    hideFrom(mmPins, 1)
    MI.mmCount, lastMM.built, mmCtxStamp = 0, false, nil
    lastPX, lastPY = nil, nil
end
local function moverTick(_, el)
    moverAcc = moverAcc + (el or 0)
    if moverAcc < 0.016 then return end
    moverAcc = 0
    local n = MI.mmCount or 0
    if not QG:Get("mapMinimapIcons") or not MI.MinimapVisible() then
        if n > 0 then clearMinimapZone() end
        return
    end
    if n == 0 then return end
    local m = playerMinimapMap()
    if m ~= lastMM.mapID then
        -- Never reproject the old zone's cache, even before the next
        -- paced rebuild or when movement refresh is currently paused.
        clearMinimapZone()
        return
    end
    if QG.Perf and QG.Perf.MinimapTickAllowed and not QG.Perf.MinimapTickAllowed() then return end
    local moving = false
    if GetUnitSpeed then
        local ok, sp = QG.SV(pcall(GetUnitSpeed, "player"))
        if ok and type(sp) == "number" and sp > 0 then moving = true end
    end
    local f = GetPlayerFacing and QG.SV(GetPlayerFacing())
    local rot = GetCVar and GetCVar("rotateMinimap") == "1"
    if rot and f and lastFacing and math.abs(f - lastFacing) > 0.0005 then moving = true end
    lastFacing = f
    local z = _G.Minimap and _G.Minimap.GetZoom and QG.SV(_G.Minimap:GetZoom())
    if z ~= lastZoom then moving = true; lastZoom = z end
    -- knockbacks, taxis and boats move you with speed 0 on some clients
    local x, y
    if not moving and m and C_Map and C_Map.GetPlayerMapPosition then
        x, y = playerMapPosition(m)
        if not x or not y then clearMinimapZone(); return end
        if x ~= lastPX or y ~= lastPY then moving = lastPX ~= nil; lastPX, lastPY = x, y end
    end
    if not moving then return end
    mmCtxStamp = nil
    if QG._perf then QG._perf.mmFast = (QG._perf.mmFast or 0) + 1 end
    local context = mmContext(m, x, y)
    if not context.ok then clearMinimapZone(); return end
    local mapID = context.pMap
    local turnInVisible = false
    for i = 1, n do
        local p = mmPins[i]
        local e = p and p.qgEntry
        if e and not e.edge and mmPlace(p, e.mapID or mapID, e.x, e.y, context)
            and e.kind == "turnin" then turnInVisible = true end
    end
    setTurnInVisible(turnInVisible)
end
function MI.StartMinimapMover(host)
    if host and host.SetScript and not host._qgMover then
        host._qgMover = true
        host:SetScript("OnUpdate", QG.GuardOnUpdate("MapIcons.lua:1619", moverTick))
    end
end
MI.MinimapMoverTick = moverTick

local function hostMM()
    local Minimap = _G.Minimap
    if not Minimap or not Minimap.GetWidth then return nil end
    -- 1.6.2: never parent to Minimap. Minimap / MinimapCluster can be
    -- protected, and SetParent / SetPoint / Show on a child of a protected
    -- frame (this ran on a 0.15s ticker, including in combat) is a leading
    -- leftover candidate for the blocked-action popup that 1.6.1 did not
    -- cover. The host lives on UIParent; pins follow the map's screen position.
    if mmHost then
        if mmHost.GetParent and mmHost:GetParent() == Minimap then
            if not (InCombatLockdown and InCombatLockdown()) then
                mmHost:SetParent(UIParent)
            end
        end
        return mmHost
    end
    if InCombatLockdown and InCombatLockdown() then return nil end
    mmHost = CreateFrame("Frame", "QuestingGateMinimapPins", UIParent)
    -- beta.33: same strata as the map, one step above it and below our
    -- gold ring (ring is Minimap level + 5), so no icon draws over the ring.
    local strata = (Minimap.GetFrameStrata and Minimap:GetFrameStrata()) or "LOW"
    mmHost:SetFrameStrata(strata)
    local base = Minimap.GetFrameLevel and Minimap:GetFrameLevel() or 1
    mmHost:SetFrameLevel(base + 2)
    if mmHost.EnableMouse then mmHost:EnableMouse(false) end
    MI.StartMinimapMover(mmHost)
    if Minimap.HookScript then
        Minimap:HookScript("OnSizeChanged", function()
            lastMM.posK = nil
            MI.InvalidateMinimapContext()
        end)
    end
    return mmHost
end

function MI:RefreshMinimap()
    mmCtxStamp = nil
    if not QG:Get("mapMinimapIcons") then
        clearMinimapZone()
        return
    end
    local host = hostMM()
    if not host or not QG.Data or not QG.Data.IsReady() then
        clearMinimapZone()
        return
    end
    -- Stop work when the game minimap is not visible (the pin host
    -- lives on UIParent, so IsShown on the host is not enough).
    local mm = _G.Minimap
    if mm then
        local vis = true
        if mm.IsVisible then
            local ok, v = pcall(mm.IsVisible, mm)
            if ok then vis = v and true or false end
        elseif mm.IsShown then
            local ok, v = pcall(mm.IsShown, mm)
            if ok then vis = v and true or false end
        end
        if not vis then
            clearMinimapZone()
            return
        end
    end
    local mapID = playerMinimapMap()
    if not mapID or mapID ~= lastMM.mapID then clearMinimapZone() end
    if not mapID then return end
    local px, py = playerMapPosition(mapID)
    if not px or not py then
        if lastMM.built then clearMinimapZone() end
        return
    end
    local posK = math.floor(px * 500 + 0.5) * 1000 + math.floor(py * 500 + 0.5)
    local active = QG.ActiveQuest()
    local pinSignature = collectSig(mapID)
    local sig = pinSignature .. ":" .. tostring(activeOnly() and active or "all")
    local reuse = lastMM.built and lastMM.mapID == mapID and lastMM.sig == sig
    if reuse and lastMM.posK == posK then
        if QG._perf then QG._perf.mmSkip = (QG._perf.mmSkip or 0) + 1 end
        return
    end
    -- A player coordinate can arrive before there is usable world
    -- geometry. Keep this placement unbuilt so the next ticker can recover.
    local context = mmContext(mapID, px, py)
    if not context.ok then clearMinimapZone(); return end
    if not QG:Get("mapFadeNearPlayer") then px, py = nil, nil end
    local turnInVisible = false
    if reuse then
        -- Same pin list; the player moved. Re-place and update near-fade
        -- without walking the database or restyling icons.
        if QG._perf then QG._perf.mmPos = (QG._perf.mmPos or 0) + 1 end
        local baseAlpha = clamp(QG:Get("mapPinFade"), 0.15, 1)
        for i = 1, MI.mmCount or 0 do
            local p = mmPins[i]
            local e = p and p.qgEntry
            if p and e and not e.edge then
                local alpha = baseAlpha * fadeAtPlayerPosition(e.x, e.y, px, py)
                if p._qgAlpha ~= alpha then
                    if p.icon then p.icon:SetAlpha(alpha) end
                    if p.num then p.num:SetAlpha(alpha) end
                    if p.badge then p.badge:SetAlpha(alpha) end
                    p._qgAlpha = alpha
                end
                if mmPlace(p, e.mapID or mapID, e.x, e.y, context) and e.kind == "turnin" then
                    turnInVisible = true
                end
            end
        end
        setTurnInVisible(turnInVisible)
        lastMM.posK = posK
        return
    end
    if QG._perf then QG._perf.mm = (QG._perf.mm or 0) + 1 end
    local pins = visiblePins(collect(mapID, true, pinSignature), active)
    local i = 0
    for _, e in ipairs(pins) do
        -- Edge marks are for the open map only; on the minimap they
        -- fight RareScanner and Forever's own ring. Hide rather than clamp.
        if e.edge then
            -- skip
        else
        -- skip raw spawn swarms on the minimap when clustered already; show ! ? cluster and a few dots
        i = i + 1
        local p = acquire(mmPins, i, host, true)
        p.qgEntry, p.qgQuest, p.qgDB = e, e.questId, true
        p._qgKind, p._qgMinimap = e.kind, true
        local nf = fadeAtPlayerPosition(e.x, e.y, px, py)
        if e.kind == "available" then
            styleAvailable(p, e.trivial, e.pinStyle); styleBadge(p, e.qkind)
            if e.count and e.count > 1 then QG.SafeSetText(p.num, tostring(e.count)) end
            local sa = (QG.NativeArt and QG.NativeArt.Size and QG.NativeArt.Size("available", "minimap")) or 20
            applyLook(p, sa, sa, nf)
        elseif e.kind == "turnin" then
            styleTurnin(p, e.pinStyle); styleBadge(p, nil)
            if e.count and e.count > 1 then QG.SafeSetText(p.num, tostring(e.count)) end
            local st = (QG.NativeArt and QG.NativeArt.Size and QG.NativeArt.Size("turnin", "minimap")) or 20
            applyLook(p, st, st, nf)
        elseif e.kind == "cluster" then
            styleCluster(p, e.count); styleBadge(p, nil)
            local sc = (QG.NativeArt and QG.NativeArt.Size and QG.NativeArt.Size("available", "minimap")) or 20
            applyLook(p, sc, sc, nf)
        else
            styleSpawn(p, e.iconKind); styleBadge(p, nil)
            local ss = (QG.NativeArt and QG.NativeArt.Size and QG.NativeArt.Size("spawn", "minimap")) or 18
            applyLook(p, ss, ss, nf)
        end
        if not mmPlace(p, e.mapID or mapID, e.x, e.y, context) then
            -- hidden; keep the frame for the pool
        else
            if e.kind == "turnin" then turnInVisible = true end
            p:SetFrameLevel(host:GetFrameLevel() + 1)
        end
        end -- not e.edge
    end
    hideFrom(mmPins, i + 1)
    MI.mmCount = i
    setTurnInVisible(turnInVisible)
    lastMM.mapID, lastMM.sig, lastMM.posK, lastMM.built = mapID, sig, posK, true
    if QG.Compat and QG.Compat.RaiseForeignMinimap then QG.Compat:RaiseForeignMinimap() end
end

function MI:Refresh()
    self:RefreshLog()
    self:RefreshMinimap()
end
-- Test / Services hooks (1.7.4).
MI.IsContinentMap = isContinentMap
MI.IsExploredAt = isExploredAt
MI.ApplyIconCap = applyIconCap
MI.ApplyLook = applyLook
MI.AcquirePin = acquire
MI.TooltipFor = tooltipFor
MI.StyleAvailable = styleAvailable
MI.StyleTurnin = styleTurnin
MI.StyleSpawn = styleSpawn
MI.StyleBadge = styleBadge
function MI.MinimapHost()
    return hostMM()
end
function MI.PlaceOnMinimap(p, mapID, x, y)
    return mmPlace(p, mapID, x, y, mmContext())
end

MI.DrawArea = drawArea
MI.InflatePts = inflatePts
MI.TypeSizeMul = typeSizeMul


local acc = 0
local function mmInterval() return (QG.Perf and QG.Perf.MinimapInterval and QG.Perf.MinimapInterval()) or 0.50 end
local function onTick(el)
    if not QG:Get("mapMinimapIcons") then return end
    acc = acc + (el or 0)
    if acc < mmInterval() then return end
    acc = 0
    if QG.Perf and QG.Perf.MinimapTickAllowed and not QG.Perf.MinimapTickAllowed() then return end
    MI:RefreshMinimap()
end

-- 2.0.0: the pace comes from the Performance preset (Balanced = 0.5s,
-- as before); the "while moving" switch can skip ticks while you run.
local mmTicker, mmFallback
local function mmTick()
    if not QG:Get("mapMinimapIcons") then return end
    if QG.Perf and QG.Perf.MinimapTickAllowed and not QG.Perf.MinimapTickAllowed() then return end
    MI:RefreshMinimap()
end
function MI.RestartMinimapTicker()
    if not MI._tickerArmed then return end
    if C_Timer and C_Timer.NewTicker then
        if mmTicker and mmTicker.Cancel then mmTicker:Cancel() end
        mmTicker = C_Timer.NewTicker(mmInterval(), QG.GuardTicker("MapIcons.lua:1820", mmTick))
        MI.mmTickerInterval = mmInterval()
    end
end
QG:On("READY", function()
    -- ticker for minimap placement as you move
    MI._tickerArmed = true
    if C_Timer and C_Timer.NewTicker then
        MI.RestartMinimapTicker()
    elseif (mmHost or _G.Minimap) and not mmFallback then
        mmFallback = CreateFrame("Frame")
        mmFallback:SetScript("OnUpdate", QG.GuardOnUpdate("MapIcons.lua:1831", function(_, el) onTick(el) end))
    end
end)

local function minimapZoneChanged()
    if playerMinimapMap() ~= lastMM.mapID then clearMinimapZone() end
    if QG.Services and QG.Services.ClearMinimapZone then QG.Services.ClearMinimapZone() end
end
QG:RegisterEvent("ZONE_CHANGED_NEW_AREA", minimapZoneChanged)
QG:RegisterEvent("PLAYER_ENTERING_WORLD", minimapZoneChanged)
QG:On("LOG_MAP_CHANGED", function() MI:RefreshLog() end)
local function refreshCanvas()
    local map = QG.LogMap
    if not logWindowShown() then return end
    if map and map.RefreshPins then map:RefreshPins() else MI:RefreshLog() end
end
QG:On("ACTIVE_QUEST_CHANGED", function()
    refreshCanvas()
    if QG:Get("mapMinimapIcons") then MI:RefreshMinimap() end
    if QG.MapWorld and QG.MapWorld.Queue then QG.MapWorld:Queue() end
end)
QG:On("LOG_PINS_REFRESHED", function() MI:RefreshLog() end)
QG:On("NATIVE_AREAS_READY", function() MI:RefreshLog(true) end)
if C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID then
    QG:RegisterEvent("SUPER_TRACKING_CHANGED", refreshCanvas)
end
QG:On("DATA_READY", function()
    mapRenderRevision = mapRenderRevision + 1
    if logWindowShown() then refreshCanvas() else MI:RefreshLog() end
    MI:RefreshMinimap()
end)
QG:On("DATA_PINS_DIRTY", function()
    -- Provider already batches requests. Paint when that update lands.
    refreshCanvas()
    if QG:Get("mapMinimapIcons") then MI:RefreshMinimap() end
end)
QG:On("SETTING_CHANGED", function(key)
    if key == "*" or (type(key) == "string" and key:find("^map")) or key == "recordOwnData" or key == "suppressQuestieUI" then
        -- Include appearance changes even when the player is standing still.
        mapRenderRevision = mapRenderRevision + 1
        if key == "*" or key == "mapHideUntracked" or key == "mapShowAllQuests"
            or key == "mapObjectiveSpawns" or key == "mapTurnInIcons"
            or key == "mapPinSize" or key == "mapPinFade" or key == "mapPinSizeSpawn" or key == "mapPinSizeTurnin"
            or key == "mapFadeNearPlayer" or key == "mapHideOnContinent" then
            refreshCanvas()
            MI:RefreshMinimap()
        else
            MI:Refresh()
        end
        if QG.MapWorld and QG.MapWorld.Queue then QG.MapWorld:Queue() end
    end
end)

-- Test / QA hooks. CollectForMap is the same pin list the log canvas
-- draws (clustered, focused). CountPinsByKind is used by the density
-- sweep. RenderPinTooltip walks the tooltip path without a hover.
function MI:CollectForCanvas(mapID, active, signature)
    return visiblePins(collect(mapID, false, signature), active)
end

function MI:CollectForMap(mapID, selectedQuest)
    local pins = visiblePins(collect(mapID), QG.ActiveQuest())
    -- Same rule as RefreshLog: selecting a quest emphasizes its marks
    -- and dims the others; it never removes them.
    if selectedQuest then
        for _, e in ipairs(pins) do
            local mine = pinBelongsTo(e, selectedQuest)
            e._emphasized = mine
            e._dimmed = not mine
        end
    end
    return pins
end

function MI:CountPinsByKind(mapID, selectedQuest)
    local pins = self:CollectForMap(mapID, selectedQuest)
    local n = { total = #pins, spawn = 0, available = 0, turnin = 0, other = 0, byQuest = {} }
    for _, e in ipairs(pins) do
        if e.kind == "spawn" then n.spawn = n.spawn + 1
        elseif e.kind == "available" then n.available = n.available + 1
        elseif e.kind == "turnin" then n.turnin = n.turnin + 1
        else n.other = n.other + 1 end
        -- One map mark counts once per quest, even if members repeat it.
        local seen = {}
        local function add(qid)
            if qid and not seen[qid] then
                seen[qid] = true
                n.byQuest[qid] = (n.byQuest[qid] or 0) + 1
            end
        end
        add(e.questId)
        if type(e.members) == "table" then
            for _, m in ipairs(e.members) do add(m.questId) end
        end
        if type(e.quests) == "table" then
            for _, q in ipairs(e.quests) do
                add(type(q) == "table" and q.id or q)
            end
        end
    end
    return n, pins
end

function MI:RenderPinTooltip(entry)
    if not entry then return end
    local fake = { qgEntry = entry, qgQuest = entry.questId, qgDB = true, _qgKind = entry.kind }
    return tooltipFor(fake)
end

function MI:HullFor(entry)
    return hullFor(entry)
end
