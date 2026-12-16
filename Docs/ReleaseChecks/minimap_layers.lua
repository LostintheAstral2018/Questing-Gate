-- Exercise the actual minimap skin using simulated WoW frame APIs.
local root = ...
local frames, timers, events = {}, {}, {}
local combat, wantSkin = false, true
local writes, protectedWrites = 0, 0
local methods = {}
function methods:SetFrameStrata(value)
    self.strata = value
    if self.native and combat then protectedWrites = protectedWrites + 1 end
end
function methods:GetFrameStrata() return self.strata end
function methods:SetFrameLevel(value)
    self.level = value
    if self.native and combat then protectedWrites = protectedWrites + 1 end
end
function methods:GetFrameLevel() return self.level end
function methods:SetScale(value)
    self.scale = value
    if self.native then
        writes = writes + 1
        if combat then protectedWrites = protectedWrites + 1 end
    end
end
function methods:GetScale() return self.scale end
function methods:GetEffectiveScale() return self.scale end
function methods:SetSize(w, h) self.w, self.h = w, h end
function methods:GetWidth() return self.w end
function methods:GetHeight() return self.h end
function methods:SetPoint(point, relative, otherPoint, x, y)
    self.points[#self.points + 1] = { point, relative, otherPoint, x or 0, y or 0 }
    if self.native then
        writes = writes + 1
        if combat then protectedWrites = protectedWrites + 1 end
    end
end
function methods:GetNumPoints() return #self.points end
function methods:GetPoint(i) return table.unpack(self.points[i or 1]) end
function methods:ClearAllPoints()
    self.points = {}
    if self.native then
        writes = writes + 1
        if combat then protectedWrites = protectedWrites + 1 end
    end
end
function methods:GetCenter() return self.x, self.y end
function methods:GetChildren() return table.unpack(self.children) end
function methods:GetRegions() return table.unpack(self.regions) end
function methods:GetObjectType() return self.kind end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function methods:Hide() self.shown = false end
function methods:Show() self.shown = true end
function methods:SetShown(shown) self.shown = shown end
function methods:SetAlpha(value) self.alpha = value end
function methods:GetAlpha() return self.alpha end
function methods:SetMaskTexture(value)
    self.mask = value
    if combat then protectedWrites = protectedWrites + 1 end
end
function methods:GetMaskTexture() return self.mask end
function methods:SetScript(event, cb) self.scripts[event] = cb end
function methods:HookScript(event, cb)
    local original = self.scripts[event]
    self.scripts[event] = function(...)
        if original then original(...) end
        cb(...)
    end
end
function methods:EnableMouse(enabled) self.mouse = enabled end
function methods:SetAllPoints() end
function methods:SetBlendMode() end
function CreateFrame(kind, name, parent)
    local frame = setmetatable({
        kind = kind, name = name, parent = parent, strata = "LOW", level = 1, scale = 1,
        w = 140, h = 140, x = 500, y = 300, shown = true, alpha = 1,
        children = {}, regions = {}, points = {}, scripts = {},
    }, { __index = methods })
    if name then frames[name] = frame end
    return frame
end

InCombatLockdown = function() return combat end
C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end }
unpack = table.unpack
wipe = function(t) for key in pairs(t) do t[key] = nil end end
UIParent = CreateFrame("Frame")
UIParent:SetSize(900, 600)
Minimap = CreateFrame("Minimap", "Minimap", UIParent)
Minimap.mask = "stock-mask"
Minimap.level = 9
MinimapBorder = CreateFrame("Texture")
MinimapBorder.alpha = 0.8
MinimapCompassTextureUnderlay = CreateFrame("Texture")
MinimapCompassTextureUnderlay.alpha = 0.6
MinimapCluster = { UpdateMinimapConfig = function()
    MinimapCompassTextureUnderlay.alpha = 1
    Minimap.mask = "native-reset"
end }
hooksecurefunc = function(obj,key,post)
    local old = obj[key]
    obj[key] = function(...) old(...);post(...) end
end
local zoom = CreateFrame("Button", nil, Minimap)
zoom:SetSize(24, 24)
zoom:SetPoint("CENTER", Minimap, "RIGHT", -20, 10)
zoom.native = true
Minimap.ZoomIn = zoom
local clickCount = 0
Minimap:SetScript("OnMouseUp", function(frame)
    clickCount = clickCount + 1
    -- The client or another UI component can raise the live map independently.
    frame.level = 34
end)
local qg = { MEDIA = "media/" }
function qg:Get(key) if key == "minimapSkin" then return wantSkin end; return nil end
function qg:On() end
function qg:RegisterEvent(event, handler) events[event] = handler end
function qg.Tex(parent, _, _, file)
    local region = CreateFrame("Texture", nil, parent)
    region.file = file
    return region
end
function qg.SV(...) return ... end
function qg.GuardOnUpdate(_, fn) return fn end
function qg:Print(message) error(message) end

assert(loadfile(root .. "/Minimap.lua"))("QuestingGate", qg)
local function flush()
    local pending = timers
    timers = {}
    for _, cb in ipairs(pending) do cb() end
end
local failures, passed = 0, 0
local function check(value, message)
    if value then passed = passed + 1; return end
    failures = failures + 1
    print("FAIL: " .. message)
end
local skin = qg.MinimapSkin
skin:Apply()
flush()
local ring = assert(frames.QuestingGateMinimapRing)
local function tick() ring.scripts.OnUpdate(ring, 0.05) end
local function ringOnTop() return ring.strata == Minimap.strata and ring.level == Minimap.level + 5 end
check(ringOnTop() and ring.shown and not ring.mouse, "ring starts above the native map without capturing clicks")
check(zoom.level > ring.level and skin.zoom.oin.level > zoom.level, "native zoom and its artwork start above the ring")
check(Minimap.mask == "media/mm_mask" and MinimapBorder.alpha == 0, "custom mask and border applied")
check(MinimapCompassTextureUnderlay.alpha==0, "rotating underlay hidden without a click")
MinimapCluster:UpdateMinimapConfig()
check(Minimap.mask=="media/mm_mask" and MinimapCompassTextureUnderlay.alpha==0,"native reset repaired before first click")
Minimap.scripts.OnMouseUp(Minimap, "LeftButton")
tick()
flush()
check(clickCount == 1, "native minimap click still fires once")
check(ringOnTop() and ring.shown, "skin follows a raised native map")
check(zoom.level > Minimap.level and zoom.level > ring.level and skin.zoom.oin.level > zoom.level, "zoom controls stay above raised map and ring")
Minimap.strata = "HIGH"
tick()
flush()
check(ringOnTop() and zoom.strata == "HIGH" and skin.zoom.oin.strata == "HIGH", "skin and controls also follow native strata changes")
local before = writes
skin.Layout()
check(writes == before, "steady layout leaves native button size and anchors alone")
combat = true
Minimap.level = 40
tick()
flush()
check(protectedWrites == 0, "raising the game minimap during combat does not change its protected controls")
wantSkin = false
skin:Apply()
check(ring.shown and Minimap.mask == "media/mm_mask", "combat delays the whole switch rather than hiding only the custom art")
combat = false
events.PLAYER_REGEN_ENABLED()
flush()
check(not ring.shown and Minimap.mask == "stock-mask" and MinimapBorder.alpha == 0.8, "disabling restores stock mask and original art")
check(zoom.level == 1 and zoom.strata == "LOW" and zoom.scale == 1 and select(3, zoom:GetPoint(1)) == "RIGHT", "disabling restores the original zoom button layer, size, and anchor")
print(string.format("Minimap skin checks: %d passed, %d failed", passed, failures))
assert(failures == 0)
