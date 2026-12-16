-- Questing Gate - client quest glyphs and painted objective icons.
-- Copyright (c) 2026 Lost in the Astral LLC. All rights reserved. See LICENSE.txt.
--
-- 2.0.0-beta.12: map marks use our own original painted icons
-- (media/qicon_*.tga) — slay, loot, interact, explore, talk, gold "!"
-- and "?", a metallic-silver "!" for low-level, and a midnight-blue
-- "!" for repeatable. Scott approved concept v1 and asked for a crisp
-- #000000 outline plus a soft dark halo so gold marks pop on gold
-- terrain, and a deep jewel fill on the talk bubble. These are
-- original LITA paintings. They are not Questie art and they are not
-- a trace of Questie's Icons folder.
--
-- Client quest glyphs take priority. Legacy fallback sources:
--   1. Our painted TGA (Interface\AddOns\QuestingGate\media\qicon_*),
--      tried with SetTexture. Addon files often have no FileID, so we
--      do not treat a GetFileIDFromPath of 0 as "missing".
--   2. C_Texture.GetAtlasInfo-confirmed atlas (SetAtlas).
--   3. GetObjectIconTextureCoords + ObjectIconsAtlas, for givers only.
--   4. GetFileIDFromPath-confirmed file, when that API exists.
--   5. Vanilla-era GossipFrame / QuestFrame files as a last fallback.
-- If none of those succeed, the texture is hidden. We never SetTexture("")
-- or SetTexture(nil), and we never leave a missing-texture box.
--
-- Areas stay on the native QuestPOI blob (QuestBlob.lua), fill off.

local ADDON, QG = ...
QG.NativeArt = QG.NativeArt or {}
local NA = QG.NativeArt

-- 2.0.0-beta.12: Scott asked for bigger marks. Objectives sit around
-- 28-32 on the quest-log and world maps; "!" / "?" sit around 32-36.
-- The minimap is a step smaller. The player's size sliders in Settings
-- still scale these (MapIcons.applyLook / typeSizeMul).
NA.SIZE = {
    available_log = 34, available_world = 36, available_minimap = 22,
    turnin_log    = 34, turnin_world    = 36, turnin_minimap    = 22,
    spawn_log     = 30, spawn_world     = 32, spawn_minimap     = 20,
}

-- Our painted icons. Paths have no file extension (the client finds
-- the .tga). Mapped by NativeArt role. "object" shares interact art;
-- "event" shares explore art. Low-level givers use the silver "!";
-- repeatable givers use the midnight-blue "!". Turn-ins are the gold
-- "?" for every flavour (we did not paint a blue "?" in v2).
local function ourPath(name)
    local media = (QG.MEDIA or ("Interface\\AddOns\\QuestingGate\\media\\"))
    return media .. name
end
NA.OUR = {
    slay                 = ourPath("qicon_slay"),
    loot                 = ourPath("qicon_loot"),
    interact             = ourPath("qicon_interact"),
    object               = ourPath("qicon_interact"),
    explore              = ourPath("qicon_explore"),
    event                = ourPath("qicon_note"),
    escort               = ourPath("qicon_escort"),
    drop                 = ourPath("qicon_enemy_drop"),
    buy                  = ourPath("qicon_buy"),
    deliver              = ourPath("qicon_travel"),
    talk                 = ourPath("qicon_talk"),
    available            = ourPath("qicon_available"),
    available_trivial    = ourPath("qicon_unavailable"),
    available_repeatable = ourPath("qicon_repeatable"),
    available_event      = ourPath("qicon_available"),
    available_pvp        = ourPath("qicon_available"),
    complete             = ourPath("qicon_complete"),
    complete_trivial     = ourPath("qicon_complete"),
    complete_repeatable  = ourPath("qicon_complete"),
    complete_event       = ourPath("qicon_complete"),
    complete_pvp         = ourPath("qicon_complete"),
    objective            = ourPath("qicon_slay"),
}
-- Gold filled circle on Interface\WorldMap\UI-QuestPoi-NumberIcons
-- (8x8 sheet, selected numeric / complete-in background). Confirmed
-- against 3.3.5 FrameXML QuestPOI.lua. Used only when the file is
-- present on this client (GetFileIDFromPath).
NA.POI_NUMBERICONS = "Interface\\WorldMap\\UI-QuestPoi-NumberIcons"
NA.POI_CIRCLE_COORDS = { 0.500, 0.625, 0.375, 0.5 }

-- Atlas names first, in preference order. Confirmed at runtime.
local ATLAS = {
    available            = { "QuestNormal", "Quest-Normal", "QuestAvailable" },
    available_repeatable = { "QuestDaily", "QuestRepeatable", "Quest-Daily" },
    available_event      = { "QuestNormal", "Quest-Normal" },
    available_pvp        = { "QuestNormal", "Quest-Normal" },
    available_trivial    = { "QuestNormal", "Quest-Normal" },
    complete             = { "QuestTurnin", "Quest-Turnin-Icon", "QuestTurnin" },
    complete_repeatable  = { "QuestRepeatableTurnin", "QuestDailyTurnin", "QuestTurnin" },
    complete_event       = { "QuestTurnin", "Quest-Turnin-Icon" },
    complete_pvp         = { "QuestTurnin", "Quest-Turnin-Icon" },
    complete_trivial     = { "QuestTurnin", "Quest-Turnin-Icon" },
    -- No "Quest-Objective-Dot" / "QuestObjective": those atlases are a
    -- small gold pip with lots of padding, which is what painted the
    -- tiny yellow dots in beta.10. The gold QuestPOI circle is applied
    -- from UI-QuestPoi-NumberIcons (see resolve) before any atlas.
    objective            = { "QuestPOINumeric", "QuestPoi-QuestNumber", "QuestPOI-Default" },
    talk                 = { "Gossip-GossipIcon", "quest-campfire-complete" },
}

-- Names passed to GetObjectIconTextureCoords (ObjectIconsAtlas).
local OBJECT_ICON = {
    available            = { "QuestNormal", "QuestAvailable" },
    available_repeatable = { "QuestDaily", "QuestRepeatable" },
    available_event      = { "QuestNormal" },
    available_pvp        = { "QuestNormal" },
    available_trivial    = { "QuestNormal" },
    complete             = { "QuestTurnin", "QuestComplete" },
    complete_repeatable  = { "QuestRepeatableTurnin", "QuestDailyTurnin", "QuestTurnin" },
    complete_event       = { "QuestTurnin" },
    complete_pvp         = { "QuestTurnin" },
    complete_trivial     = { "QuestTurnin" },
    -- Minimap pips; skipped for objectives (padded, looks like a tiny
    -- yellow dot). resolve() does not walk ObjectIconsAtlas for this role.
    objective            = { },
    talk                 = { "Speak", "Gossip" },
}

-- Last-resort files that have existed since vanilla (or very early
-- classic). Tried only after atlas and ObjectIconsAtlas, and after a
-- GetFileIDFromPath check when that API is present. GossipFrame "!"
-- and "?" are the game's original quest marks.
local FILES = {
    available            = {
        "Interface\\GossipFrame\\AvailableQuestIcon",
    },
    available_repeatable = {
        "Interface\\GossipFrame\\DailyQuestIcon",
        "Interface\\GossipFrame\\AvailableQuestIcon",
    },
    available_event      = { "Interface\\GossipFrame\\AvailableQuestIcon" },
    available_pvp        = { "Interface\\GossipFrame\\AvailableQuestIcon" },
    available_trivial    = { "Interface\\GossipFrame\\AvailableQuestIcon" },
    complete             = {
        "Interface\\GossipFrame\\ActiveQuestIcon",
    },
    complete_repeatable  = {
        "Interface\\GossipFrame\\DailyActiveQuestIcon",
        "Interface\\GossipFrame\\ActiveQuestIcon",
    },
    complete_event       = { "Interface\\GossipFrame\\ActiveQuestIcon" },
    complete_pvp         = { "Interface\\GossipFrame\\ActiveQuestIcon" },
    complete_trivial     = { "Interface\\GossipFrame\\ActiveQuestIcon" },
    objective            = {
        "Interface\\WorldMap\\UI-QuestPoi-NumberIcons",
        "Interface\\WorldMap\\UI-WorldMap-QuestIcon",
    },
    talk                 = {
        "Interface\\GossipFrame\\GossipGossipIcon",
        "Interface\\GossipFrame\\ChatIcqGossipIcon",
    },
}

-- ObjectIconsAtlas / ObjectIcons file paths, tried with texcoords.
local ATLAS_FILES = {
    "Interface\\Minimap\\ObjectIconsAtlas",
    "Interface\\Minimap\\ObjectIcons",
}

local function okp(fn, ...)
    if type(fn) ~= "function" then return false end
    local result = { pcall(fn, ...) }
    if not result[1] then return false end
    return true, unpack(result, 2)
end

local function atlasInfo(name)
    if not (C_Texture and C_Texture.GetAtlasInfo) then return nil end
    local ok, info = pcall(C_Texture.GetAtlasInfo, name)
    if not ok or info == nil or info == false then return nil end
    if type(info) == "table" then
        local w = info.width or info.w or info.cx
        local h = info.height or info.h or info.cy
        local file = info.filename or info.file or info.atlas
        if (not w or w == 0) and (not h or h == 0) and not file then
            -- An empty table from a stub is not a real atlas.
            local empty = true
            for _ in pairs(info) do empty = false; break end
            if empty then return nil end
        end
        return info
    end
    -- Some clients return width, height, ... as multiple values.
    if tonumber(info) and tonumber(info) > 0 then return { width = tonumber(info) } end
    return nil
end

local function fileExists(path)
    if type(path) ~= "string" or path == "" then return false end
    if GetFileIDFromPath then
        local ok, id = pcall(GetFileIDFromPath, path)
        if ok and id and id ~= 0 then return true end
        -- If the API exists and says no, do not use this path.
        if ok and (not id or id == 0) then return false end
    end
    if C_Texture and C_Texture.GetFileIDFromPath then
        local ok, id = pcall(C_Texture.GetFileIDFromPath, path)
        if ok and id and id ~= 0 then return true end
        if ok and (not id or id == 0) then return false end
    end
    -- No file-id API: only the caller decides whether a vanilla-era
    -- path is safe to try. We do not guess at newer files.
    return nil
end

local function textureShows(tex)
    if not tex then return false end
    if tex.GetAtlas then
        local ok, a = pcall(tex.GetAtlas, tex)
        if ok and type(a) == "string" and a ~= "" then return true end
    end
    if tex.GetTexture then
        local ok, t = pcall(tex.GetTexture, tex)
        if ok and t ~= nil and t ~= "" and t ~= 0 then return true end
    end
    -- Only clients without either getter need the successful-Set fallback.
    -- An available getter reporting an empty texture is an actual miss.
    return not tex.GetTexture and not tex.GetAtlas
end

local function hideTex(tex)
    if not tex then return end
    -- Never SetTexture("") or SetTexture(nil): Forever throws a usage
    -- error (same class of bug as SetHighlightTexture(nil)). Just hide.
    if tex.Hide then pcall(tex.Hide, tex) end
end

-- Addon-shipped art. GetFileIDFromPath often returns 0 for
-- Interface\AddOns paths, which is not "the file is missing".
-- Try SetTexture, reset texcoords to the full image, and fall
-- through on failure. Never SetTexture("") or SetTexture(nil).
local function tryOurFile(tex, path)
    if type(path) ~= "string" or path == "" then return false end
    if not (tex and tex.SetTexture) then return false end
    if not pcall(tex.SetTexture, tex, path) then return false end
    if tex.SetTexCoord then pcall(tex.SetTexCoord, tex, 0, 1, 0, 1) end
    if textureShows(tex) then
        return true, "ours:" .. path
    end
    return false
end

local function tryAtlas(tex, name)
    if not (tex and tex.SetAtlas and type(name) == "string") then return false end
    if not atlasInfo(name) then return false end
    -- Second argument false: we size the frame ourselves.
    local ok = pcall(tex.SetAtlas, tex, name, false)
    if not ok then return false end
    if textureShows(tex) then return true, "atlas:" .. name end
    return false
end

local function applyTexCoord(tex, a, b, c, d, e, f, g, h)
    if not (tex and tex.SetTexCoord) then return end
    if g ~= nil then
        pcall(tex.SetTexCoord, tex, a, b, c, d, e, f, g, h)
    elseif d ~= nil then
        pcall(tex.SetTexCoord, tex, a, b, c, d)
    end
end

local function tryObjectIcon(tex, name)
    if type(name) ~= "string" or name == "" then return false end
    local fn = GetObjectIconTextureCoords
    if type(fn) ~= "function" then return false end
    local ok, a, b, c, d, e, f, g, h = pcall(fn, name)
    if not ok or a == nil then return false end
    for _, path in ipairs(ATLAS_FILES) do
        local exists = fileExists(path)
        -- If the coords API returned values, the atlas is on this client;
        -- try the modern path first even without a file-id API.
        if exists ~= false then
            if tex.SetTexture and pcall(tex.SetTexture, tex, path) then
                applyTexCoord(tex, a, b, c, d, e, f, g, h)
                if textureShows(tex) then
                    return true, "objecticon:" .. name .. "@" .. path
                end
            end
        end
    end
    return false
end

local function tryFile(tex, path, requireId, coords)
    if type(path) ~= "string" or path == "" then return false end
    local exists = fileExists(path)
    if exists == false then return false end
    if requireId and exists ~= true then return false end
    if not (tex and tex.SetTexture) then return false end
    if not pcall(tex.SetTexture, tex, path) then return false end
    if coords and type(coords) == "table" and #coords >= 4 then
        applyTexCoord(tex, coords[1], coords[2], coords[3], coords[4])
    elseif tex.SetTexCoord then
        pcall(tex.SetTexCoord, tex, 0, 1, 0, 1)
    end
    if textureShows(tex) then
        local tag = "file:" .. path
        if coords then tag = tag .. "#poi-circle" end
        return true, tag
    end
    return false
end

local function roleOf(kind, pinStyle, iconKind)
    if kind == "available" then
        return pinStyle or "available"
    end
    if kind == "turnin" or kind == "complete" then
        local s = pinStyle or "complete"
        if s == "turnin" then s = "complete" end
        return s
    end
    if kind == "spawn" or kind == "objective" then
        local ik = iconKind or "slay"
        if ik == "object" then return "interact" end
        if ik == "npc" or ik == "monster" or ik == "killcredit" then
            return "slay"
        end
        if NA.OUR[ik] then return ik end
        return "slay"
    end
    if kind == "talk" then return "talk" end
    if NA.OUR[kind] then return kind end
    return kind or "slay"
end

local FILE_COORDS = {
    ["Interface\\WorldMap\\UI-QuestPoi-NumberIcons"] = NA.POI_CIRCLE_COORDS,
}
local FILE_REQUIRE_ID = {
    ["Interface\\WorldMap\\UI-QuestPoi-NumberIcons"] = true,
}

-- Refer to the player's installed artwork only. Keep the bundled glyph
-- whenever the client cannot positively identify a texture.
local objectiveFile = {
    slay="Ability_DualWield", loot="INV_Misc_Bag_10", interact="INV_Misc_Key_03",
    explore="INV_Misc_Map_01", event="INV_Scroll_03", escort="Ability_Rogue_Sprint",
    drop="INV_Misc_Bag_09", buy="INV_Misc_Coin_01", deliver="INV_Letter_15",
    talk="INV_Letter_01",
}
local confirmed = {}
local function resolve(tex, role)
    role = role or "slay"
    -- Prefer the client glyphs at native resolution. Preserve the distinct
    -- silver low-level marks and fall back when an atlas is absent.
    if role ~= "available_trivial" and role ~= "complete_trivial" then
        for _, name in ipairs(ATLAS[role] or {}) do
            local ok, src = tryAtlas(tex, name)
            if ok then return src end
        end
    end
    if role == "objective" then
        local ok, src = tryFile(tex, NA.POI_NUMBERICONS, true, NA.POI_CIRCLE_COORDS)
        if ok then return src end
    end
    local file = objectiveFile[role]
    if file and SetPortraitToTexture then
        local path = "Interface\\Icons\\" .. file
        if confirmed[file] == nil then confirmed[file] = fileExists(path) == true end
        if confirmed[file] then
            if tex.SetTexCoord then tex:SetTexCoord(0,1,0,1) end
            local ok, result = pcall(SetPortraitToTexture,tex,path)
            if ok and result ~= false and textureShows(tex) then return "portrait:" .. file end
        end
    end
    -- Painted fallback for clients without verified artwork.
    local ours = NA.OUR[role]
    if ours then
        local ok, src = tryOurFile(tex, ours)
        if ok then return src end
    end
    -- Fallbacks: native QuestPOI / GossipFrame, same order as beta.11.
    -- Objective marks: the gold QuestPOI circle, never a padded
    -- atlas or ObjectIconsAtlas pip (those were the tiny yellow dots).
    if (role == "objective" or role == "slay" or role == "loot"
        or role == "interact" or role == "explore" or role == "event")
        and NA.POI_NUMBERICONS then
        local path = NA.POI_NUMBERICONS
        local ok, src = tryFile(tex, path, true, NA.POI_CIRCLE_COORDS)
        if ok then return src end
    end

    -- Available and turn-in may use ObjectIconsAtlas. Objectives do not
    -- (those cells are padded minimap pips).
    if role ~= "objective" then
        local objNames = OBJECT_ICON[role]
        if objNames then
            for _, name in ipairs(objNames) do
                local ok, src = tryObjectIcon(tex, name)
                if ok then return src end
            end
        end
    end
    local files = FILES[role] or FILES.objective
    -- Prefer a confirmed file-id when the API exists; still allow the
    -- vanilla GossipFrame fallbacks when it does not (Forever-classic
    -- has had these since 1.x). NumberIcons requires a file-id because
    -- it is WotLK+ art, not a vanilla-era path.
    for _, path in ipairs(files) do
        local requireId = FILE_REQUIRE_ID[path] and true or false
        local coords = FILE_COORDS[path]
        local ok, src = tryFile(tex, path, requireId, coords)
        if ok then return src end
    end
    return nil
end

-- Apply the game's art to `tex`. Returns the source string, or nil
-- if nothing could be resolved (the texture is then hidden).
function NA.Set(tex, kind, pinStyle, iconKind)
    if not tex then return nil end
    local role = kind == "numbered" and "objective" or roleOf(kind, pinStyle, iconKind)
    -- Normalise aliases the style functions pass.
    if role == "turnin" then role = "complete" end
    if role == "turnin_repeatable" then role = "complete_repeatable" end
    if role == "turnin_trivial" then role = "complete_trivial" end
    if role == "turnin_event" then role = "complete_event" end
    if role == "turnin_pvp" then role = "complete_pvp" end
    -- Keep a role we have painted art (or a native fallback table) for.
    -- Do not collapse slay/loot/explore/talk back to "objective".
    if not NA.OUR[role] and not ATLAS[role] and not FILES[role] then
        if kind == "available" then role = "available"
        elseif kind == "turnin" or kind == "complete" then role = "complete"
        elseif kind == "spawn" then
            role = roleOf("spawn", nil, iconKind)
        else
            role = "slay"
        end
    end
    local src = resolve(tex, role)
    if src then
        if tex.Show then pcall(tex.Show, tex) end
        return src
    end
    hideTex(tex)
    return nil
end

-- Pixel size for a mark on this surface, matching the game's own POI.
function NA.Size(kind, surface)
    surface = surface or "log"
    local key
    if kind == "turnin" or kind == "complete" then
        key = "turnin_" .. surface
    elseif kind == "available" or kind == "cluster" then
        key = "available_" .. surface
    else
        key = "spawn_" .. surface
    end
    return NA.SIZE[key] or NA.SIZE.spawn_log
end

-- A short catalogue for QA / the seal report: which atlases and files
-- we will try, in order. Does not include Questie art.
function NA.Catalogue()
    return {
        atlases = ATLAS,
        objectIcons = OBJECT_ICON,
        files = FILES,
        ours = NA.OUR,
        atlasFiles = ATLAS_FILES,
        sizes = NA.SIZE,
    }
end

-- Expose helpers for the harness (and for MapIcons to report a source).
NA.AtlasInfo = atlasInfo
NA.RoleOf = roleOf
