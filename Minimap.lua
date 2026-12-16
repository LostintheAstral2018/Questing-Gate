-- Questing Gate - Minimap: LITA x Blizzard minimap skin (1.1.6).
-- Pure overlay. Our art is laid on top and the game's own chrome is only faded
-- to alpha 0 (never hidden, re-textured or re-parented), so switching the skin
-- off in settings puts every original piece back exactly. Every Blizzard frame
-- is looked up defensively: anything the client doesn't have is skipped.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
local _, QG = ...
local MM = {}
QG.MinimapSkin = MM

local function inCombat()
    return QG._inCombat or (InCombatLockdown and InCombatLockdown())
end


-- "A.B.C" -> _G.A.B.C, or nil (never errors)
local function G(path)
    local o = _G
    for part in string.gmatch(path, "[^%.]+") do
        if type(o) ~= "table" then return nil end
        o = rawget(o, part) or o[part]
    end
    return o
end
local function first(...)
    for i = 1, select("#", ...) do
        local o = G((select(i, ...)))
        if type(o) == "table" then return o end
    end
end
local function kind(o) return type(o) == "table" and o.GetObjectType and o:GetObjectType() end
local function canReanchor(frame)
    return type(frame) == "table" and frame.ClearAllPoints and frame.SetPoint
        and frame.GetScale and frame.GetFrameLevel and (not frame.IsProtected or not frame:IsProtected())
end

-- faded regions remember their alpha so the switch can restore them
local faded = {}
local function fade(r)
    if type(r) ~= "table" or not r.SetAlpha or faded[r] then return end
    faded[r] = r.GetAlpha and r:GetAlpha() or 1
    r:SetAlpha(0)
end
local function fadeTexture(r) if kind(r) == "Texture" then fade(r) end end
local stockRim = { "MinimapBorder", "MinimapCompassTexture", "MinimapCompassTextureUnderlay", "MinimapNorthTag", "Minimap.Border" }
local function fadeStockRim()
    for _, name in ipairs(stockRim) do
        local region = G(name)
        if faded[region] then
            if not region.GetAlpha or QG.SV(region:GetAlpha()) ~= 0 then region:SetAlpha(0) end
        else
            fadeTexture(region)
        end
    end
end
local function fadeRegions(f, keep)
    if type(f) ~= "table" or not f.GetRegions then return end
    for _, r in ipairs({ f:GetRegions() }) do
        if kind(r) == "Texture" and r ~= keep then fade(r) end
    end
end
local raised = {}
local function raise(f, level)
    -- SetFrameLevel on a Blizzard minimap button is skipped in combat.
    -- Out of combat it is typically allowed; we still pcall it.
    if not canReanchor(f) or not f.SetFrameLevel or raised[f] then return end
    if inCombat() then return end
    local cur = f:GetFrameLevel()
    if cur < level then raised[f] = cur; pcall(f.SetFrameLevel, f, level) end
end

local skins = {}          -- every overlay frame we made (shown/hidden by the switch)
local built, active = false, false
local pendingApply, buildFailed = false, false
local function visible(frame)
    if not frame then return true end
    if frame.IsVisible then return frame:IsVisible() end
    return not frame.IsShown or frame:IsShown()
end
local function syncVisibility(o)
    o:SetShown(active and visible(G("Minimap")) and visible(o.qgAnchor or o.qgBackdropOf))
end
local ring, coords
local buttonLayers = {}
local strataRank = { BACKGROUND=1, LOW=2, MEDIUM=3, HIGH=4, DIALOG=5, FULLSCREEN=6, FULLSCREEN_DIALOG=7, TOOLTIP=8 }
local function fitRingLayer(minimap)
    local strata = minimap.GetFrameStrata and minimap:GetFrameStrata()
    local level = (minimap.GetFrameLevel and minimap:GetFrameLevel() or 1) + 5
    local changed = false
    if strata and ring:GetFrameStrata() ~= strata then
        ring:SetFrameStrata(strata)
        changed = true
    end
    if ring:GetFrameLevel() ~= level then
        ring:SetFrameLevel(level)
        changed = true
    end
    return changed
end

function MM.RaiseButton(b)
    if not active or not ring or not canReanchor(b) then return end
    if inCombat() then MM.QueueLayout(); return end
    if not buttonLayers[b] then
        buttonLayers[b] = { level = raised[b] or b:GetFrameLevel(), strata = b:GetFrameStrata() }
    end
    local rs, bs = ring:GetFrameStrata(), b:GetFrameStrata()
    if (strataRank[bs] or 0) < (strataRank[rs] or 0) then b:SetFrameStrata(rs) end
    if b:GetFrameStrata() == rs and b:GetFrameLevel() <= ring:GetFrameLevel() + 3 then
        b:SetFrameLevel(ring:GetFrameLevel() + 4)
    end
end
local function fitOverlayLayer(o)
    local b = o.qgAnchor
    if not b or not b.GetFrameLevel then return end
    o:SetFrameStrata(b:GetFrameStrata())
    o:SetFrameLevel(b:GetFrameLevel() + (o.qgLevelAbove or 3))
end
local belowCrest = 12
local ours = {}           -- our own FontStrings (never mistaken for the game's readout)

------------------------------------------------------------------------
-- 2.0.0-beta.16: we no longer draw a coordinate plaque, and we never
-- hide, move, or restyle Forever's native coordinates under the minimap.
-- They stay visible exactly as the game shows them. The helpers below
-- still exist so a leftover hook from an older session is not a Lua
-- error, but they no longer change the native readout's alpha or points.
------------------------------------------------------------------------
local native                   -- { fs = FontString, points = {...}, alpha = n }
local nativeZoneText
local nativeMode = "game"      -- "game" | "hidden" | "moved"
local NATIVE_NAMES = { "MinimapCoordinatesText", "MinimapCoordsText", "MinimapCoordinates", "MiniMapCoordinates",
    "MinimapCoords", "MinimapCluster.Coordinates", "MinimapCluster.CoordinatesText", "MinimapCluster.Coords",
    "Minimap.Coordinates", "Minimap.CoordinatesText", "Minimap.Coords", "MinimapCluster.CoordinatesFrame" }

local function isCoordText(t)
    if type(t) ~= "string" or t == "" then return false end
    t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return t:match("^%s*%d+%.?%d*%s*,%s*%d+%.?%d*%s*$") ~= nil
end
local function fsIn(f, depth, wantText)
    if type(f) ~= "table" or depth < 0 then return end
    if kind(f) == "FontString" then
        if not ours[f] and (not wantText or isCoordText((QG.SafeGetText and QG.SafeGetText(f)) or "")) then return f end
        return
    end
    if f.GetRegions then
        for _, r in ipairs({ f:GetRegions() }) do
            if kind(r) == "FontString" and not ours[r] and (not wantText or isCoordText((QG.SafeGetText and QG.SafeGetText(r)) or "")) then return r end
        end
    end
    if f.GetChildren then
        for _, c in ipairs({ f:GetChildren() }) do
            local skip = false
            for _, o in ipairs(skins) do if o == c then skip = true; break end end
            if not skip then local hit = fsIn(c, depth - 1, wantText); if hit then return hit end end
        end
    end
end
local function findNative()
    for _, n in ipairs(NATIVE_NAMES) do
        local o = G(n)
        local fs = o and fsIn(o, 2, false)
        if fs then return fs end
    end
    for _, n in ipairs({ "Minimap", "MinimapCluster", "MinimapBackdrop" }) do
        local fs = fsIn(G(n), 4, true)
        if fs then return fs end
    end
end
local function savePoints(fs)
    local pts = {}
    if fs.GetNumPoints and fs.GetPoint then
        for i = 1, fs:GetNumPoints() do pts[i] = { fs:GetPoint(i) } end
    end
    return pts
end
local function centerZoneText(button)
    if nativeZoneText then return end
    local fs = first("MinimapZoneText", "MinimapCluster.ZoneTextButton.Text")
    if kind(fs) ~= "FontString" and button.GetRegions then
        for _, region in ipairs({ button:GetRegions() }) do
            if kind(region) == "FontString" then fs = region; break end
        end
    end
    if kind(fs) ~= "FontString" or not fs.GetJustifyH or not fs.SetJustifyH then return end
    local points = savePoints(fs)
    if #points == 0 then return end
    nativeZoneText = { text = fs, points = points, justify = fs:GetJustifyH() }
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", button, "LEFT", 6, 1)
    fs:SetPoint("RIGHT", button, "RIGHT", -6, 1)
    fs:SetJustifyH("CENTER")
end

local function setNativeMode(mode)
    -- 2.0.0-beta.16: never hide or move the native readout. "hidden"
    -- is ignored so a leftover caller cannot cover Forever's coordinates.
    if mode == "hidden" then mode = "game" end
    nativeMode = mode
end
local function wantedNativeMode()
    -- Always leave the game's readout alone.
    return "game"
end
local function adoptNative()
    -- Read-only. We never hide, hook, or restyle the game's readout.
    if native then return true end
    local fs = findNative()
    if not fs then return false end
    native = { fs = fs, points = savePoints(fs), alpha = fs.GetAlpha and fs:GetAlpha() or 1 }
    nativeMode = "game"
    return true
end
MM.FindNativeCoords = function() adoptNative(); return native and native.fs end

local function overlay(anchor, levelAbove)
    -- 1.6.3: never parent an overlay to a Blizzard minimap button.
    -- Parent UIParent and SetPoint to the anchor so we follow without
    -- being a child of a (possibly protected) frame.
    local o = CreateFrame("Frame", nil, UIParent)
    if anchor and anchor.GetFrameStrata and o.SetFrameStrata then
        o:SetFrameStrata(anchor:GetFrameStrata())
    end
    o:SetFrameLevel((anchor and anchor.GetFrameLevel and anchor:GetFrameLevel() or 1) + (levelAbove or 3))
    if o.EnableMouse then o:EnableMouse(false) end
    o.qgAnchor = anchor
    o.qgLevelAbove = levelAbove or 3
    if anchor and anchor.HookScript then
        anchor:HookScript("OnShow", function() syncVisibility(o) end)
        anchor:HookScript("OnHide", function() syncVisibility(o) end)
    end
    table.insert(skins, o)
    return o
end

-- A LITA round button laid over a Blizzard button (zoom, tracking).
-- file = 2-cell (normal|pressed) sheet; row picks the row for 2-row sheets.
local function roundSkin(btn, file, rows, row)
    if type(btn) ~= "table" or not btn.GetWidth then return end
    fadeRegions(btn)
    local o = overlay(btn, 3)
    o:SetPoint("CENTER", btn, "CENTER", 0, 0)
    local s = math.max(16, math.min(btn:GetWidth() or 24, btn:GetHeight() or 24))
    o:SetSize(s * 1.1, s * 1.1)
    local v1, v2 = (row or 0) / (rows or 1), ((row or 0) + 1) / (rows or 1)
    local n = QG.Tex(o, "ARTWORK", 0, file, 0, 0.5, v1, v2); n:SetAllPoints()
    local p = QG.Tex(o, "ARTWORK", 1, file, 0.5, 1, v1, v2); p:SetAllPoints(); p:Hide()
    local hl = QG.Tex(o, "OVERLAY", 0, "glow_round"); hl:SetBlendMode("ADD")
    hl:SetPoint("CENTER"); hl:SetSize(s * 1.5, s * 1.5); hl:Hide()
    o.n, o.p, o.hl = n, p, hl
    if btn.HookScript then
        btn:HookScript("OnMouseDown", function() if active then n:Hide(); p:Show() end end)
        btn:HookScript("OnMouseUp", function() n:Show(); p:Hide() end)
        btn:HookScript("OnEnter", function() if active then hl:Show() end end)
        btn:HookScript("OnLeave", function() hl:Hide(); n:Show(); p:Hide() end)
    end
    -- beta.33: follow the button's on-screen size after MM.Layout scales it
    function o.fit()
        local bw = math.max(btn:GetWidth() or 24, btn:GetHeight() or 24)
        local be = btn.GetEffectiveScale and btn:GetEffectiveScale() or 1
        local oe = o.GetEffectiveScale and o:GetEffectiveScale() or 1
        local px = bw * be / oe
        o:SetSize(px * 1.1, px * 1.1)
        hl:SetSize(px * 1.5, px * 1.5)
    end
    function o.sync()
        local on = not btn.IsEnabled or btn:IsEnabled()
        o:SetAlpha((on == false or on == 0) and 0.45 or 1)
        syncVisibility(o)
    end
    o.sync()
    return o
end

local function syncZoom()
    local z = MM.zoom
    if z.oin then z.oin.sync() end
    if z.oout then z.oout.sync() end
end

local function queueZoomSync()
    if C_Timer and C_Timer.After then C_Timer.After(0, syncZoom) else syncZoom() end
end

local function discoverZoom()
    local z = MM.zoom or {}
    MM.zoom = z
    if not z.zin then
        z.zin = first("Minimap.ZoomIn", "MinimapZoomIn")
        if z.zin then
            z.oin = roundSkin(z.zin, "mm_zoom", 2, 0)
            if z.zin.HookScript then z.zin:HookScript("OnClick", queueZoomSync) end
        end
    end
    if not z.zout then
        z.zout = first("Minimap.ZoomOut", "MinimapZoomOut")
        if z.zout then
            z.oout = roundSkin(z.zout, "mm_zoom", 2, 1)
            if z.zout.HookScript then z.zout:HookScript("OnClick", queueZoomSync) end
        end
    end
    return z
end

-- Carved three-part caption behind the game's own zone name and clock.
local function plaquePlate(parent, h)
    local p = CreateFrame("Frame", nil, UIParent)
    p:SetHeight(h)
    if parent and parent.GetFrameStrata and p.SetFrameStrata then
        p:SetFrameStrata(parent:GetFrameStrata())
    end
    if p.EnableMouse then p:EnableMouse(false) end
    -- 1.1.9: both ends are the SAME left end (texels 0..56, curl + ornament), the right
    -- one mirrored, so they match exactly; the middle is the plain stretch 56..496.
    local capW = math.floor(h * 56 / 88 + 0.5)
    local bg = QG.SafeCreateTexture(p, nil, "BACKGROUND", nil, -6)
    local inset = math.floor(capW * 0.45 + 0.5)
    bg:SetPoint("TOPLEFT", inset, -math.floor(h * 13 / 88 + 0.5)); bg:SetPoint("BOTTOMRIGHT", -inset, math.floor(h * 8 / 88 + 0.5))
    bg:SetColorTexture(0, 0, 0, 1)
    local g = QG:Gloss(p, 0.7, "BACKGROUND", 2); g:ClearAllPoints(); g:SetAllPoints(bg)
    local function part(u0, u1)
        return QG.Tex(p, "ARTWORK", 0, "plaque", u0 / 1024, u1 / 1024, 0, 88 / 128)
    end
    local L, M, R = part(0, 56), part(56, 496), part(56, 0)      -- R: u runs backwards = mirror
    L:SetPoint("TOPLEFT"); L:SetPoint("BOTTOMLEFT"); L:SetWidth(capW)
    R:SetPoint("TOPRIGHT"); R:SetPoint("BOTTOMRIGHT"); R:SetWidth(capW)
    M:SetPoint("TOPLEFT", L, "TOPRIGHT"); M:SetPoint("BOTTOMRIGHT", R, "BOTTOMLEFT")
    p.capL, p.capR = L, R
    table.insert(skins, p)
    return p
end

local function screenCenter(f)
    if not f or not f.GetCenter then return end
    local x, y = f:GetCenter()
    if not x then return end
    local s = f.GetEffectiveScale and f:GetEffectiveScale() or 1
    return x * s, y * s
end

local function whiteText(fs)
    if kind(fs) ~= "FontString" then return end
    fs:SetTextColor(1, 1, 1)
    if not fs.qgHooked and hooksecurefunc then
        fs.qgHooked = true
        local busy
        hooksecurefunc(fs, "SetTextColor", function(self)
            if active and not busy then busy = true; self:SetTextColor(1, 1, 1); busy = false end
        end)
    end
end

local MASK_STOCK = "Textures\\MinimapMask"
local originalMask, maskSaved
function MM.ApplyMask(on)
    local Minimap = G("Minimap")
    if type(Minimap) ~= "table" or not Minimap.SetMaskTexture then return false end
    if inCombat() then return false end
    if on and not maskSaved then
        local ok, value = false, nil
        if Minimap.GetMaskTexture then ok, value = pcall(Minimap.GetMaskTexture, Minimap) end
        originalMask = (ok and value) or MASK_STOCK
        maskSaved = true
    end
    if not on and not maskSaved then return true end
    local ok = pcall(Minimap.SetMaskTexture, Minimap, on and (QG.MEDIA .. "mm_mask") or originalMask)
    if ok and not on then maskSaved, originalMask = nil, nil end
    MM.masked = ok and on or false
    return ok
end

------------------------------------------------------------------------
-- Forever resets the mask and both compass textures in UpdateMinimapConfig.
-- Reconcile after that write, including a change to rotating mode.
local hookedCluster
local function restoreSkin()
    if not active then return end
    if inCombat() then MM.maskDirty = true; MM.QueueLayout(); return end
    fadeStockRim()
    MM.ApplyMask(true)
    MM.QueueLayout()
end
local function watchConfig()
    local cluster = G("MinimapCluster")
    if cluster and cluster ~= hookedCluster and hooksecurefunc and type(cluster.UpdateMinimapConfig) == "function"
        and pcall(hooksecurefunc, cluster, "UpdateMinimapConfig", restoreSkin) then
        hookedCluster = cluster
    end
end
local function build()
    local Minimap = G("Minimap")
    if type(Minimap) ~= "table" or not Minimap.GetWidth then return false end
    built = true
    local W = Minimap:GetWidth() or 140
    if W < 40 then W = 140 end

    -- 1. the ring: gold bead, glossy #000000 lacquer band, gold studs, four jewels
    fadeStockRim()
    -- 1.6.3: parent the ring to UIParent, follow the minimap by
    -- SetPoint (relativeTo = Minimap). We are not a child of Minimap,
    -- so moving / showing the minimap cannot taint a protected parent.
    ring = CreateFrame("Frame", "QuestingGateMinimapRing", UIParent)
    -- beta.33: +5 so our minimap quest icons (+2/+3) sit under the ring
    fitRingLayer(Minimap)
    ring:SetPoint("CENTER", Minimap, "CENTER", 0, 0)
    local RS = W * 512 / 458                       -- ring hole r=229 of 256 sits on the terrain edge
    ring:SetSize(RS, RS)
    if ring.EnableMouse then ring:EnableMouse(false) end
    table.insert(skins, ring)
    local rt = QG.Tex(ring, "ARTWORK", 0, "approved_minimap_ring"); rt:SetAllPoints()

    -- beta.33: a true round mask for the map terrain, the same size as the
    -- ring's opening, so no square corner shows past the ring when the
    -- minimap rotates. The game's own mask comes back when the skin is off.
    MM.ApplyMask(true)

    -- north marker: rides the outer rim (follows the compass if "Rotate Minimap" is on)
    local north = QG.Tex(ring, "OVERLAY", 2, "mm_north")
    local NS = math.floor(W * 0.15 + 0.5)
    north:SetSize(NS, NS)
    local NR = RS / 2 * 0.985
    -- ring is parented to UIParent. SetPoint on the north marker (a
    -- texture of our own frame) is always safe; the combat gate is a
    -- leftover belt-and-braces check.
    local function placeNorth(a)
        if InCombatLockdown and InCombatLockdown() then return end
        local geo = MM.geo
        if geo then geo.northAngle = a; NR = geo.RS / 2 * 0.985 end
        local x, y = -math.sin(a) * NR, math.cos(a) * NR
        if geo and geo.zoneBottom and math.abs(x) < geo.zoneHalfWidth then
            y = math.min(y, geo.zoneBottom - north:GetHeight() / 2 - 2)
        end
        north:ClearAllPoints()
        north:SetPoint("CENTER", ring, "CENTER", x, y)
    end
    placeNorth(0)
    local acc, rotating, scanAcc = 0, false, 19
    ring:SetScript("OnUpdate", QG.GuardOnUpdate("Minimap.lua:310", function(_, el)
        acc = acc + (el or 0)
        if acc < 0.05 then return end
        acc = 0
        if MM.geo then
            local ms = Minimap:GetEffectiveScale() or 1
            local ps = UIParent:GetEffectiveScale() or 1
            -- The game's live minimap may change drawing layers after we build
            -- the skin. The rim can remain visible while the map covers the
            -- inset compass and the inner halves of the controls.
            if fitRingLayer(Minimap)
                or MM.geo.W ~= math.max(1, math.min(Minimap:GetWidth(), Minimap:GetHeight()))
                or MM.geo.scale ~= ms / ps then
                MM.QueueLayout()
            end
        end
        for _, o in ipairs(skins) do syncVisibility(o) end
        scanAcc = scanAcc + 1
        if scanAcc >= 20 then
            scanAcc = 0
            -- Discover late addon buttons and restore their intended top layer.
            MM.QueueLayout()
        end
        local rot = GetCVar and GetCVar("rotateMinimap") == "1"
        if rot then
            local f = GetPlayerFacing and QG.SV(GetPlayerFacing())
            if f then placeNorth(-f) end
            rotating = true
        elseif rotating then placeNorth(0); rotating = false end
    end))

    -- Set a small gem into the rim. The clickable rosette stays among the buttons.
    local clasp = QG.Tex(ring, "OVERLAY", 3, "approved_minimap_clasp")
    clasp:SetSize(W * 0.10, W * 0.10)
    clasp:SetPoint("CENTER", ring, "BOTTOM", 0, (RS - W) / 2 + 6)
    MM.geo = { W = W, RS = RS, ring = ring, clasp = clasp, north = north, placeNorth = placeNorth }
    if Minimap.HookScript then
        Minimap:HookScript("OnSizeChanged", function() MM.QueueLayout() end)
        Minimap:HookScript("OnShow", function()
            for _, o in ipairs(skins) do syncVisibility(o) end
            restoreSkin()
        end)
        Minimap:HookScript("OnHide", function() for _, o in ipairs(skins) do o:Hide() end end)
    end

    -- 2. zone name plate (top bar) + white zone/clock text
    local bar = first("MinimapCluster.BorderTop", "MinimapBorderTop")
    local zbtn = first("MinimapCluster.ZoneTextButton", "MinimapZoneTextButton")
    MM.zoneButton = canReanchor(zbtn) and zbtn or nil
    if bar or zbtn then
        local host = (bar and bar.GetParent and bar:GetParent()) or (zbtn and zbtn:GetParent()) or Minimap
        local bh = (bar and bar.GetHeight and bar:GetHeight()) or (zbtn and zbtn:GetHeight()) or 20
        local p
        if MM.zoneButton then
            p = CreateFrame("Frame", nil, UIParent)
            if p.EnableMouse then p:EnableMouse(false) end
            local ribbon = QG.Tex(p, "ARTWORK", 0, "mm_atlas_zone")
            ribbon:SetAllPoints()
            table.insert(skins, p)
        else
            p = plaquePlate(host, math.max(20, bh))
        end
        -- above the game's bar art, below the zone name / clock / tracking / calendar buttons
        local lvl = (host.GetFrameLevel and host:GetFrameLevel() or 1) + 1
        local lowest
        for _, b in pairs({ zbtn, G("TimeManagerClockButton"), G("GameTimeFrame"), first("MinimapCluster.Tracking", "MinimapCluster.TrackingFrame") }) do
            if type(b) == "table" and b.GetFrameLevel then local l = b:GetFrameLevel(); if not lowest or l < lowest then lowest = l end end
        end
        if lowest then lvl = math.max(1, math.min(lvl, lowest - 1)) end
        p:SetFrameLevel(lvl)
        -- beta.33: the plate sat above the zone name on Forever (empty bar).
        -- Keep it in the lowest strata so the game's zone text, clock and
        -- buttons always draw over it.
        if p.SetFrameStrata then p:SetFrameStrata("BACKGROUND") end
        if bar and kind(bar) ~= "Texture" then
            for _, c in ipairs({ bar:GetChildren() }) do                    -- nested art frames (not buttons)
                if kind(c) == "Frame" then fadeRegions(c) end
            end
        end
        if bar then
            if kind(bar) == "Texture" then fade(bar) else fadeRegions(bar) end
        end
        if MM.zoneButton then
            -- Keep the native label, click and highlight. Its background
            -- can be a region on the button rather than on the border.
            fadeRegions(zbtn, zbtn.GetHighlightTexture and zbtn:GetHighlightTexture())
            -- A separate plaque follows the live zone label.
            p.qgBackdropOf = zbtn
            p:SetPoint("TOPLEFT", zbtn, "TOPLEFT", -15, 8)
            p:SetPoint("BOTTOMRIGHT", zbtn, "BOTTOMRIGHT", 15, -8)
        elseif bar and bar.GetWidth and (bar:GetWidth() or 0) > 30 then
            p:SetPoint("TOPLEFT", bar, "TOPLEFT", -5, 1)
            p:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 5, -3)
        elseif zbtn then
            p:SetPoint("TOPLEFT", zbtn, "TOPLEFT", -8, 4)
            p:SetPoint("BOTTOMRIGHT", zbtn, "BOTTOMRIGHT", 8, -4)
        end
        if p.SetClampedToScreen then p:SetClampedToScreen(true) end
    end
    -- 1.1.8: the zone name keeps the game's PvP colour (contested / sanctuary / hostile)
    local clock = G("TimeManagerClockButton")
    if clock then
        whiteText(G("TimeManagerClockTicker") or clock.Ticker)
        local cb = clock.GetRegions and select(1, clock:GetRegions())
        if kind(cb) == "Texture" and clock:GetWidth() and clock:GetWidth() > 40 then fade(cb) end
        if canReanchor(clock) then
            local plate = plaquePlate(clock, math.max(20, clock:GetHeight() or 20))
            plate.qgBackdropOf = clock
            plate:SetFrameStrata("BACKGROUND")
            plate:SetPoint("TOPLEFT", clock, "TOPLEFT", -4, 2)
            plate:SetPoint("BOTTOMRIGHT", clock, "BOTTOMRIGHT", 4, -2)
        end
    end

    -- 3. zoom buttons (shown on hover by the game; ours ride along)
    discoverZoom()
    if hooksecurefunc and Minimap.SetZoom then hooksecurefunc(Minimap, "SetZoom", queueZoomSync) end

    -- 4. tracking: modern magnifier button -> LITA gold magnifier; old-style icon -> keep icon, gold bezel
    local tmod = first("MinimapCluster.Tracking", "MinimapCluster.TrackingFrame")
    if tmod then
        fadeTexture(tmod.Background)
        local tb = tmod.Button or tmod
        if tb.GetObjectType then MM.trackSkin = roundSkin(tb, "mm_track", 1, 0) end
    else
        local told = first("MiniMapTracking", "MiniMapTrackingFrame")
        local icon = first("MiniMapTrackingIcon")
        if told then
            fadeTexture(first("MiniMapTrackingBorder")); fadeTexture(first("MiniMapTrackingBackground"))
            -- beta.33: no gold bezel (icons are frameless); the button
            -- is placed on the ring with the others by MM.Layout.
            raise(told, ring:GetFrameLevel() + 2)
        end
    end

    -- 5. mail: old-style round mail button gets the gold bezel
    local mail = first("MiniMapMailFrame", "MinimapCluster.IndicatorFrame.MailFrame")
    local mborder = first("MiniMapMailBorder")
    if mail and mborder then
        fadeTexture(mborder)
        raise(mail, ring:GetFrameLevel() + 2)
    end

    -- Placement may move the native calendar, but its art and date stay native.

    -- 7. No coordinate plaque. Forever already shows coordinates under
    -- the minimap; a second plate was covering them.
    if coords then
        if coords.Hide then coords:Hide() end
        coords = nil
    end
    return true
end


------------------------------------------------------------------------
-- 2.0.0-beta.33: every minimap button sits on the ring at one size,
-- evenly spaced, never on top of each other, the north marker, the
-- 6 o'clock medallion or the coordinates. Buttons keep the order they
-- already had around the map (drag our own button to reorder it).
-- Out of combat only; switching the skin off puts every button back.
------------------------------------------------------------------------
local moved = {}             -- btn -> { points, scale }
local layoutPending = false
local SKIP_NAMES = {
    MinimapZoneTextButton = true, MinimapZoomIn = true, MinimapZoomOut = true,
    MiniMapInstanceDifficulty = true, GuildInstanceDifficulty = true, MinimapBackdrop = true,
    MinimapCompassTexture = true, QuestingGateMinimapRing = true,
}
-- textures that draw a box or ring around an icon (LibDBIcon and the
-- game's own minimap buttons). File IDs are the same art on new clients.
local FRAME_ART = { [136430] = true, [136467] = true, [136477] = true }
local function isFrameArt(r)
    if kind(r) ~= "Texture" or not r.GetTexture then return false end
    local ok, f = pcall(r.GetTexture, r)
    if not ok or f == nil then return false end
    if QG.IsSecret and QG.IsSecret(f) then return false end
    if type(f) == "number" then return FRAME_ART[f] or false end
    if type(f) ~= "string" then return false end
    f = f:lower()
    return (f:find("border", 1, true) or f:find("background", 1, true) or f:find("quickslot", 1, true)
        or f:find("backdrop", 1, true) or f:find("trackingborder", 1, true)) and true or false
end
local function unframe(btn)
    if not btn.GetRegions then return end
    for _, r in ipairs({ btn:GetRegions() }) do
        if isFrameArt(r) then fade(r) end
    end
end

local function isOurs(f)
    for _, o in ipairs(skins) do if o == f then return true end end
    return false
end

local discoveryOrder, discoverySerial = setmetatable({}, {__mode="k"}), 0
local function candidates(Minimap)
    local list, seen, rail = {}, {}, {}
    local function add(b, order)
        if not canReanchor(b) or seen[b] or not b.GetCenter or not b.IsShown then return end
        seen[b] = true
        if not b:IsShown() or isOurs(b) or b == MM.zoneButton then return end
        local zoom = MM.zoom
        if zoom and (b == zoom.zin or b == zoom.zout) then return end
        local n = b.GetName and b:GetName()
        if n and SKIP_NAMES[n] then return end
        local w, h = b:GetWidth() or 0, b:GetHeight() or 0
        local maxWidth = order == 4 and 80 or 48
        if w < 12 or h < 12 or w > maxWidth or h > 48 then return end
        if not discoveryOrder[b] then discoverySerial = discoverySerial + 1; discoveryOrder[b] = discoverySerial end
        list[#list + 1] = b
        rail[b] = order
    end
    -- Native utilities lead the rail. Other add-ons may use remaining slots.
    local tmod = first("MinimapCluster.Tracking", "MinimapCluster.TrackingFrame")
    add(tmod and (tmod.Button or tmod) or first("MiniMapTracking", "MiniMapTrackingFrame"), 1)
    add(first("MiniMapMailFrame", "MinimapCluster.IndicatorFrame.MailFrame"), 2)
    add(G("GameTimeFrame"), 3)
    add(G("TimeManagerClockButton"), 4)
    add(first("MiniMapBattlefieldFrame", "MiniMapLFGFrame", "LFGMinimapFrame", "QueueStatusMinimapButton"))
    add(first("MiniMapWorldMapButton"))
    local angle = (tonumber(QG:Get("minimapButtonAngle")) or 45) % 360
    -- A saved drag still lets the player reorder the rosette.
    add(G("QuestingGateMinimapButton"), angle == 45 and 5 or 1 + angle / 90)
    add(G("QuestingGateMinimapMarks"))
    -- Keep previously managed overflow buttons discoverable beyond the ring.
    local zoom = MM.zoom
    for b in pairs(moved) do
        -- Zoom already has reserved slots. Unnamed native buttons cannot be
        -- excluded by the name filter above.
        if not zoom or (b ~= zoom.zin and b ~= zoom.zout) then add(b) end
    end
    -- other addons' buttons (LibDBIcon and friends) parked around the map
    local mx, my = screenCenter(Minimap)
    local lim = (MM.geo.RS / 2 + 45) * (Minimap:GetEffectiveScale() or 1)
    for _, host in ipairs({ Minimap, G("MinimapBackdrop") or false, G("MinimapCluster") }) do
        if type(host) == "table" and host.GetChildren then
            for _, c in ipairs({ host:GetChildren() }) do
                if kind(c) == "Button" or (kind(c) == "Frame" and c.IsMouseEnabled and c:IsMouseEnabled()) then
                    local n = c.GetName and c:GetName() or ""
                    local named = n ~= "" and (n:find("^LibDBIcon") or n:find("[Mm]inimap[Bb]ut") or n:find("[Mm]ini[Mm]ap[Bb]tn") or n:find("_MinimapButton"))
                    if named then
                        local cx, cy = screenCenter(c)
                        if mx and cx and math.sqrt((cx - mx) ^ 2 + (cy - my) ^ 2) < lim then add(c) end
                    end
                end
            end
        end
    end
    return list, rail
end

-- clockwise from 12 o'clock, in degrees
local function clockAngle(Minimap, b)
    if b == G("QuestingGateMinimapButton") then
        return (tonumber(QG:Get("minimapButtonAngle")) or 45) % 360
    end
    if moved[b] and moved[b].angle then return moved[b].angle end
    local mx, my = screenCenter(Minimap)
    local bx, by = screenCenter(b)
    if not mx or not bx then return 0 end
    return math.deg(math.atan2(bx - mx, by - my)) % 360
end

-- Use the left side of the rim first. Leave the right center for zoom
-- and keep the compass and native coordinate readout clear.
local function slots()
    return { 333, 305, 270, 235, 207, 38, 142, 61, 119 }
end
MM.Slots = slots

-- Keep full-sized controls. Only slots whose square hit areas fit are used;
-- remaining controls form a visible grid beside the minimap, not tiny icons.
function MM.ButtonPositions(count, width, px, leftSpace, rightSpace, bottomSpace, topSpace, sizes, reserved)
    local radius = width * 512 / 458 / 2 * 0.945
    local occupied, result = {}, { placed = 0 }
    for _, rect in ipairs(reserved or {}) do occupied[#occupied + 1] = rect end
    local function fits(x, y, w, h)
        local hw, hh = w / 2, h / 2
        if (leftSpace and x - hw < -leftSpace + 4) or (rightSpace and x + hw > rightSpace - 4)
            or (bottomSpace and y - hh < -bottomSpace + 4) or (topSpace and y + hh > topSpace - 4) then
            return false
        end
        for _, rect in ipairs(occupied) do
            if math.abs(x - rect.x) < hw + rect.w / 2 + 4
                and math.abs(y - rect.y) < hh + rect.h / 2 + 4 then return false end
        end
        return true
    end
    local function occupy(x, y, w, h)
        local rect = { x = x, y = y, w = w, h = h }
        occupied[#occupied + 1] = rect
        return rect
    end

    -- Keep the native zoom pair together. Other buttons can leave the rim.
    local zoomY = (px + 5) / 2
    local zoomX = math.sqrt(math.max(0, radius * radius - zoomY * zoomY))
    if rightSpace then zoomX = math.min(zoomX, rightSpace - px / 2 - 4) end
    local pairHeight = 2 * px + 5
    local midY = 0
    if topSpace then midY = math.min(midY, topSpace - pairHeight / 2 - 4) end
    if bottomSpace then midY = math.max(midY, -bottomSpace + pairHeight / 2 + 4) end
    result.zoom = {}
    for _, shift in ipairs({ 0, -px - 4, px + 4 }) do
        local y = midY + shift
        if fits(zoomX, y, px, pairHeight) then
            result.zoom = { occupy(zoomX, y + zoomY, px, px), occupy(zoomX, y - zoomY, px, px) }
            break
        end
    end

    local rim = {}
    for _, deg in ipairs(slots()) do
        local angle = math.rad(deg)
        rim[#rim + 1] = { x = math.sin(angle) * radius, y = math.cos(angle) * radius }
    end
    local stride = px + 4
    local side = (rightSpace or 0) > (leftSpace or 0) and 1 or -1
    local available = math.max(leftSpace or 0, rightSpace or 0)
    local top = math.min(width / 2, (topSpace or width) - 4)
    local bottom = math.max(-width / 2, -(bottomSpace or width) + 4)
    for i = 1, count do
        local size = sizes and sizes[i]
        local w, h = size and size.w or px, size and size.h or px
        for _, slot in ipairs(rim) do
            if fits(slot.x, slot.y, w, h) then
                result[i] = occupy(slot.x, slot.y, w, h)
                break
            end
        end
        if not result[i] then
            for x = radius + 8 + w / 2, available - w / 2 - 4, stride do
                for y = top - h / 2, bottom + h / 2, -stride do
                    if fits(side * x, y, w, h) then
                        result[i] = occupy(side * x, y, w, h)
                        result[i].overflow = true
                        break
                    end
                end
                if result[i] then break end
            end
        end
        if result[i] then result.placed = result.placed + 1 else result[i] = false end
    end
    return result
end

local function placeAt(Minimap, b, x, y, px)
    MM.RaiseButton(b)
    if not moved[b] then
        local pts = {}
        if b.GetNumPoints then for i = 1, b:GetNumPoints() do pts[i] = { b:GetPoint(i) } end end
        moved[b] = { points = pts, scale = b.GetScale and b:GetScale() or 1, angle = clockAngle(Minimap, b) }
    end
    local ms = Minimap:GetEffectiveScale() or 1
    if px then
        local bw = math.max(b:GetWidth() or px, b:GetHeight() or px)
        local cur = b.GetEffectiveScale and b:GetEffectiveScale() or 1
        local sc = (b:GetScale() or 1) * (px * ms) / (bw * cur)
        if b.SetScale and math.abs((b:GetScale() or 1) - sc) > 0.0001 then
            pcall(b.SetScale, b, sc)
        end
    end
    local be = b.GetEffectiveScale and b:GetEffectiveScale() or 1
    x, y = x * ms / be, y * ms / be
    if b.GetNumPoints and b.GetPoint and b:GetNumPoints() == 1 then
        local point, relative, relativePoint, oldX, oldY = QG.SV(b:GetPoint(1))
        if point == "CENTER" and relative == Minimap and relativePoint == "CENTER"
            and math.abs((oldX or 0) - x) < 0.01 and math.abs((oldY or 0) - y) < 0.01 then
            return
        end
    end
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function placeOn(Minimap, b, deg, px)
    local r, a = MM.geo.RS / 2 * 0.945, math.rad(deg)
    placeAt(Minimap, b, math.sin(a)*r, math.cos(a)*r, px)
end

function MM.IsActive() return active end

function MM.Layout()
    layoutPending = false
    if not active or not MM.geo then return end
    if inCombat() then layoutPending = true; return end
    local Minimap = G("Minimap")
    if type(Minimap) ~= "table" or not Minimap.GetCenter then return end
    -- Reconcile stock art when the client replaces or restores a rim texture.
    fadeStockRim()
    if MM.maskDirty then
        MM.ApplyMask(true)
    end
    MM.maskDirty = nil
    fitRingLayer(Minimap)
    local geo = MM.geo
    geo.W = math.max(1, math.min(Minimap:GetWidth(), Minimap:GetHeight()))
    geo.RS = geo.W * 512 / 458
    geo.scale = (Minimap:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    ring:SetScale(geo.scale)
    ring:SetSize(geo.RS, geo.RS)
    geo.clasp:SetSize(geo.W * 0.10, geo.W * 0.10)
    geo.clasp:ClearAllPoints()
    geo.clasp:SetPoint("CENTER", ring, "BOTTOM", 0, (geo.RS - geo.W) / 2 + 6)
    geo.north:SetSize(math.floor(geo.W * 0.15 + 0.5), math.floor(geo.W * 0.15 + 0.5))
    local px = math.max(22, math.floor(geo.W * 0.16 + 0.5))
    local z = discoverZoom()
    local list, rail = candidates(Minimap)
    local ang = {}
    for _, b in ipairs(list) do ang[b] = clockAngle(Minimap, b) end
    table.sort(list, function(p, q)
        local pr, qr = rail[p] or 6, rail[q] or 6
        if pr ~= qr then return pr < qr end
        if ang[p] == ang[q] then return discoveryOrder[p] < discoveryOrder[q] end
        return ang[p] < ang[q]
    end)
    local center, centerY = Minimap:GetCenter()
    local ms = Minimap:GetEffectiveScale() or 1
    local us = UIParent:GetEffectiveScale() or 1
    local screenWidth = UIParent.GetWidth and UIParent:GetWidth() * us / ms or 0
    local leftSpace = center or 0
    local screenHeight = UIParent.GetHeight and UIParent:GetHeight() * us / ms or 0
    local topSpace = screenHeight - (centerY or 0)
    local zoneButton = MM.zoneButton
    geo.zoneBottom, geo.zoneHalfWidth = nil, nil
    if canReanchor(zoneButton) and center and centerY and zoneButton:IsShown() then
        local scale = (zoneButton:GetEffectiveScale() or 1) / ms
        local halfH = (zoneButton:GetHeight() or 20) * scale / 2
        local y = math.min(geo.RS / 2 + halfH, topSpace - halfH - 6)
        placeAt(Minimap, zoneButton, 0, y)
        centerZoneText(zoneButton)
        geo.zoneBottom = y - halfH - 5
        geo.zoneHalfWidth = ((zoneButton:GetWidth() or geo.W) * scale) / 2 + geo.W * 0.08
    end
    geo.placeNorth(geo.northAngle or 0)
    local clock = G("TimeManagerClockButton")
    local sizes, reserved = {}, {}
    if center and centerY then
        local function reserve(obj, extra)
            if not obj or not visible(obj) or not obj.GetRect then return end
            local ok, x, y, w, h = QG.SV(pcall(obj.GetRect, obj))
            if not ok or not x or not y or not w or not h or w <= 0 or h <= 0 then return end
            local scale = (obj.GetEffectiveScale and obj:GetEffectiveScale() or ms) / ms
            reserved[#reserved + 1] = {
                x = (x + w / 2) * scale - center, y = (y + h / 2) * scale - centerY,
                w = w * scale + extra, h = h * scale + extra,
            }
        end
        reserve(zoneButton, geo.W * 0.16)
        reserve(geo.north, 4)
        reserve(MM.FindNativeCoords(), 4)
    end
    for i, button in ipairs(list) do
        if button == clock then
            local scale = button:GetEffectiveScale() / ms
            sizes[i] = { w = button:GetWidth() * scale, h = button:GetHeight() * scale }
        end
    end
    local positions = MM.ButtonPositions(#list, geo.W, px, leftSpace, screenWidth - leftSpace, centerY, topSpace, sizes, reserved)
    MM.overflowUnplaced = #list - positions.placed
    for i, b in ipairs(list) do
        if positions[i] and not b.qgMinimapDragging then
            local size = px
            if b == G("TimeManagerClockButton") then
                size = nil   -- preserve the real clock's readable text width
            elseif b ~= G("GameTimeFrame") then
                unframe(b)
            end
            placeAt(Minimap, b, positions[i].x, positions[i].y, size)
        elseif not positions[i] and not b.qgMinimapDragging and moved[b] and #moved[b].points > 0 then
            -- Screen capacity exhausted: leave excess native/addon controls
            -- at their original anchors, never hide or shrink them.
            local st = moved[b]
            if b.SetScale then b:SetScale(st.scale or 1) end
            b:ClearAllPoints()
            for _, pt in ipairs(st.points) do b:SetPoint(unpack(pt)) end
        end
    end
    if positions.zoom[1] then
        if canReanchor(z.zin) then placeAt(Minimap, z.zin, positions.zoom[1].x, positions.zoom[1].y, px) end
        if canReanchor(z.zout) then placeAt(Minimap, z.zout, positions.zoom[2].x, positions.zoom[2].y, px) end
    end
    if z.oin and z.oin.fit then z.oin.fit() end
    if z.oout and z.oout.fit then z.oout.fit() end
    if MM.trackSkin and MM.trackSkin.fit then MM.trackSkin.fit() end
    MM.laidOut = list
    -- Native coordinate readout is owned by the game; leave its anchors alone.
    for _, o in ipairs(skins) do fitOverlayLayer(o); syncVisibility(o) end
end

function MM.QueueLayout()
    if layoutPending == "queued" then return end
    layoutPending = "queued"
    if C_Timer and C_Timer.After then C_Timer.After(0.2, MM.Layout) else MM.Layout() end
end

local function unlayout()
    if inCombat() then return end
    for b, st in pairs(moved) do
        if b.SetScale then pcall(b.SetScale, b, st.scale or 1) end
        b:ClearAllPoints()
        if #st.points > 0 then
            for _, pt in ipairs(st.points) do pcall(b.SetPoint, b, unpack(pt)) end
        end
    end
    wipe(moved)
    for b, st in pairs(buttonLayers) do
        b:SetFrameStrata(st.strata)
        b:SetFrameLevel(st.level)
    end
    wipe(buttonLayers)
    if nativeZoneText then
        local fs = nativeZoneText.text
        fs:ClearAllPoints()
        for _, point in ipairs(nativeZoneText.points) do pcall(fs.SetPoint, fs, unpack(point)) end
        fs:SetJustifyH(nativeZoneText.justify)
        nativeZoneText = nil
    end
    if native and native.movedBy and native.fs then
        native.fs:ClearAllPoints()
        for _, pt in ipairs(native.points or {}) do pcall(native.fs.SetPoint, native.fs, unpack(pt)) end
        native.movedBy = nil
        nativeMode = "game"
    end
end
MM.Unlayout = unlayout

QG:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if pendingApply then MM:Apply()
    elseif layoutPending == true then MM.QueueLayout() end
end)

local function setShown(on)
    for _, o in ipairs(skins) do
        if on then syncVisibility(o) else o:Hide() end
    end
    if coords then coords:Hide() end
end

function MM:Apply()
    local want = QG:Get("minimapSkin")
    if inCombat() then
        pendingApply = true
        return
    end
    pendingApply = false
    if want then
        if buildFailed then return end
        if not built then
            local ok, err = pcall(build)
            if not ok or err == false then
                active = false
                buildFailed = not ok
                setShown(false)
                MM.ApplyMask(false)
                for r, a in pairs(faded) do pcall(r.SetAlpha, r, a) end
                for f, lv in pairs(raised) do pcall(f.SetFrameLevel, f, lv) end
                if not ok then QG:Print("minimap skin skipped (" .. tostring(err) .. "); reload after resolving the error.") end
                return
            end
        else
            MM.ApplyMask(true)
            for r in pairs(faded) do pcall(r.SetAlpha, r, 0) end
            for f, lv in pairs(raised) do if ring then pcall(f.SetFrameLevel, f, ring:GetFrameLevel() + 2) end end
        end
        active = true
        watchConfig()
        fadeStockRim()
        setShown(true)
        MM.QueueLayout()
        -- addons that create their minimap button late
        if C_Timer and C_Timer.After then C_Timer.After(3, MM.QueueLayout); C_Timer.After(10, MM.QueueLayout) end
        for _, n in ipairs({ "TimeManagerClockTicker" }) do
            local fs = G(n); if kind(fs) == "FontString" then fs:SetTextColor(1, 1, 1) end
        end
    elseif built then
        active = false
        unlayout()
        MM.ApplyMask(false)
        setShown(false)
        for r, a in pairs(faded) do pcall(r.SetAlpha, r, a) end
        for f, lv in pairs(raised) do pcall(f.SetFrameLevel, f, lv) end
        if Minimap_Update then pcall(Minimap_Update) end      -- game re-colours the zone name
    end
end

QG:RegisterEvent("PLAYER_ENTERING_WORLD", function()
    if active then watchConfig(); restoreSkin()
    elseif not built and QG:Get("minimapSkin") then MM:Apply() end
end)
QG:On("LOGIN", function()
    if C_Timer then C_Timer.After(0.5, function() MM:Apply() end) else MM:Apply() end
end)
QG:On("SETTING_CHANGED", function(key)
    if key == "minimapSkin" or key == "*" then MM:Apply() end
end)

QG:RegisterEvent("UI_SCALE_CHANGED", function() MM.QueueLayout() end)
QG:RegisterEvent("DISPLAY_SIZE_CHANGED", function() MM.QueueLayout() end)
