-- Questing Gate - World quality-of-life (1.4.0).
-- Each feature is its own Settings switch. Behaviour is ours, using the game's
-- public APIs; we never copy Leatrix or Questie code.
local _, QG = ...

local function cvar(name)
    if not GetCVar then return nil end
    local ok, v = pcall(GetCVar, name)
    if ok then return v end
    return nil
end

local cvarDirty = false
local worldReady = false
local function setCvar(name, value)
    if not SetCVar then return end
    -- 1.6.3: never SetCVar at login / loading screen, and never in combat.
    -- Some clients refuse every SetCVar in combat (and possibly at load)
    -- and surface it as the blocked-action popup. Defer to
    -- PLAYER_ENTERING_WORLD + 1s, out of combat only.
    -- CVars we set (none typically "protected" on retail/classic:
    -- cameraDistanceMaxZoomFactor, cameraDistanceMaxFactor,
    -- showTutorials, tutorialsEnabled, Sound_EnableErrorSpeech)
    -- are still withheld until then, in case Forever treats any as
    -- Blizzard-only during the login sequence.
    if not worldReady or (InCombatLockdown and InCombatLockdown()) then
        cvarDirty = true
        return
    end
    pcall(SetCVar, name, value)
end

------------------------------------------------------------------------
-- Hide red error spam (default on)
------------------------------------------------------------------------
-- 1.6.3: never UnregisterEvent / RegisterEvent on Blizzard's UIErrorsFrame.
-- That is a login-time blocked-action candidate. We fade the frame with
-- SetAlpha (not protected) and HookScript OnEvent to Clear the text.
local function applyErrorSpam(on)
    local f = UIErrorsFrame
    if not f then return end
    if f.SetAlpha then pcall(f.SetAlpha, f, on and 0 or 1) end
    if not f._qgErrHooked and f.HookScript then
        f._qgErrHooked = true
        f:HookScript("OnEvent", function(self, event)
            if event == "UI_ERROR_MESSAGE" and QG:Get("hideErrorSpam") then
                if self.Clear then pcall(self.Clear, self) end
            end
        end)
    end
end

------------------------------------------------------------------------
-- Faster auto-loot (default on): when autoloot would fire, take every slot
-- at once instead of waiting on the loot-frame animation.
------------------------------------------------------------------------
QG:RegisterEvent("LOOT_READY", function(autoloot)
    if not QG:Get("fasterLoot") then return end
    local want = autoloot and true or false
    if not want then
        local v = cvar("autoLootDefault")
        want = (v == "1" or v == 1)
        if IsModifiedClick then
            local ok, flipped = pcall(IsModifiedClick, "AUTOLOOTTOGGLE")
            if ok and flipped then want = not want end
        end
    end
    if not want then return end
    local n = GetNumLootItems and GetNumLootItems() or 0
    for i = 1, n do
        if LootSlot then pcall(LootSlot, i) end
    end
end)

------------------------------------------------------------------------
-- Max camera zoom-out (default on). We raise the factor; we do not force
-- a zoom. The original CVar is restored when the switch is turned off.
------------------------------------------------------------------------
local savedCam
local function applyCamera(on)
    if savedCam == nil then
        savedCam = cvar("cameraDistanceMaxZoomFactor") or cvar("cameraDistanceMaxFactor")
    end
    if on then
        setCvar("cameraDistanceMaxZoomFactor", "4")
        setCvar("cameraDistanceMaxFactor", "4")
    elseif savedCam ~= nil then
        setCvar("cameraDistanceMaxZoomFactor", savedCam)
        setCvar("cameraDistanceMaxFactor", savedCam)
    end
end

------------------------------------------------------------------------
-- Skip tutorials and tip pop-ups (default on). Only tutorial-named pop-ups
-- are blocked; confirmations, deletes and other real dialogs are left alone.
------------------------------------------------------------------------
local savedTut, savedTutEnabled, savedTutAlpha, popupHooked
local function applyTutorials(on)
    if on then
        if savedTut == nil then savedTut = cvar("showTutorials") end
        if savedTutEnabled == nil then savedTutEnabled = cvar("tutorialsEnabled") end
        if savedTutAlpha == nil and TutorialFrame and TutorialFrame.GetAlpha then
            local ok, alpha = pcall(TutorialFrame.GetAlpha, TutorialFrame)
            if ok then savedTutAlpha = alpha end
        end
        setCvar("showTutorials", "0")
        setCvar("tutorialsEnabled", "0")
        -- TutorialFrame is not typically protected, but Hide is deferred in
        -- combat so we never take a chance on a Blizzard UI frame.
        if (not worldReady) or (InCombatLockdown and InCombatLockdown()) then
            -- nothing at login or in combat: CVar (once worldReady) is enough;
            -- we'll Hide after PLAYER_ENTERING_WORLD + 1s, out of combat.
            cvarDirty = true
        else
            -- SetAlpha first (not protected). Hide only out of combat after
            -- the world is ready — Hide on a Blizzard frame at login is a
            -- leftover blocked-action candidate.
            if TutorialFrame and TutorialFrame.SetAlpha then pcall(TutorialFrame.SetAlpha, TutorialFrame, 0) end
            if TutorialFrame and TutorialFrame.Hide then pcall(TutorialFrame.Hide, TutorialFrame) end
            if TutorialFrameAlertButton and TutorialFrameAlertButton.Hide then
                pcall(TutorialFrameAlertButton.Hide, TutorialFrameAlertButton)
            end
            if HelpTip and HelpTip.HideAllSystem then pcall(HelpTip.HideAllSystem, HelpTip) end
        end
    else
        if savedTut ~= nil then setCvar("showTutorials", savedTut) end
        if savedTutEnabled ~= nil then setCvar("tutorialsEnabled", savedTutEnabled) end
        if not worldReady or (InCombatLockdown and InCombatLockdown()) then
            if savedTut ~= nil or savedTutEnabled ~= nil or savedTutAlpha ~= nil then cvarDirty = true end
        else
            if savedTutAlpha ~= nil and TutorialFrame and TutorialFrame.SetAlpha then
                pcall(TutorialFrame.SetAlpha, TutorialFrame, savedTutAlpha)
            end
            savedTut, savedTutEnabled, savedTutAlpha = nil, nil, nil
        end
    end
end

-- NEVER replace StaticPopup_Show: that taints every popup in the game and
-- can surface as "QuestingGate has been blocked from an action only
-- available to the Blizzard UI." hooksecurefunc keeps the original clean;
-- we only Hide tutorial-named pop-ups after they appear.
local function isTutorialPopup(which)
    if type(which) ~= "string" then return false end
    local u = which:upper()
    return u:find("TUTORIAL", 1, true) or u:find("HELPTIP", 1, true) or u:find("HELP_TIP", 1, true) or u:find("NPE_", 1, true)
end

local function hookTutorialPopups()
    if popupHooked or not hooksecurefunc or not StaticPopup_Show then return end
    popupHooked = true
    hooksecurefunc("StaticPopup_Show", function(which)
        if not QG:Get("skipTutorials") then return end
        if not isTutorialPopup(which) then return end
        if StaticPopup_Hide then pcall(StaticPopup_Hide, which) end
    end)
end

------------------------------------------------------------------------
-- Hide action-bar gryphons (default OFF). Restores them when turned off.
------------------------------------------------------------------------
local hiddenCaps = {}
local function eachCap(fn)
    for _, name in ipairs({ "MainMenuBarLeftEndCap", "MainMenuBarRightEndCap" }) do
        local f = _G[name]
        if f then fn(f) end
    end
    if MainMenuBar and MainMenuBar.EndCaps then fn(MainMenuBar.EndCaps) end
    if MainMenuBarArtFrame and MainMenuBarArtFrame.LeftEndCap then
        fn(MainMenuBarArtFrame.LeftEndCap)
        if MainMenuBarArtFrame.RightEndCap then fn(MainMenuBarArtFrame.RightEndCap) end
    end
end

-- MainMenuBar and its end caps can be protected in combat. Hide/Show on
-- them mid-fight is forbidden. Out of combat we Hide as before; in combat
-- we only SetAlpha (not protected) and finish the Hide after combat ends.
local gryphonsDirty = false
local function applyGryphons(on)
    local defer = (not worldReady) or (InCombatLockdown and InCombatLockdown())
    if on then
        eachCap(function(f)
            if f.IsShown and f:IsShown() then hiddenCaps[f] = true end
            if defer then
                if f.SetAlpha then pcall(f.SetAlpha, f, 0) end
                gryphonsDirty = true
            else
                if f.Hide then pcall(f.Hide, f) end
            end
        end)
    else
        for f in pairs(hiddenCaps) do
            if defer then
                if f.SetAlpha then pcall(f.SetAlpha, f, 1) end
                gryphonsDirty = true
            else
                if f.Show then pcall(f.Show, f) end
                if f.SetAlpha then pcall(f.SetAlpha, f, 1) end
            end
        end
        if not defer then wipe(hiddenCaps) end
    end
end

------------------------------------------------------------------------
-- Mute annoying sounds (default OFF). Turns off error speech ("I can't do
-- that yet"). We do not mute weather or music — those file IDs vary by
-- client, and guessing them could silence the wrong thing.
------------------------------------------------------------------------
local savedSpeech
local function applyMute(on)
    if savedSpeech == nil then savedSpeech = cvar("Sound_EnableErrorSpeech") end
    if on then
        setCvar("Sound_EnableErrorSpeech", "0")
    elseif savedSpeech ~= nil then
        setCvar("Sound_EnableErrorSpeech", savedSpeech)
    end
end

------------------------------------------------------------------------
-- Apply / restore every switch. Called after PLAYER_ENTERING_WORLD + 1s
-- (out of combat) and when a setting changes once the world is ready.
------------------------------------------------------------------------
local function applyAll()
    applyErrorSpam(QG:Get("hideErrorSpam"))
    applyCamera(QG:Get("maxCameraZoom"))
    applyTutorials(QG:Get("skipTutorials"))
    applyGryphons(QG:Get("hideGryphons"))
    applyMute(QG:Get("muteAnnoyances"))
    hookTutorialPopups()
end

QG.QoL = {
    Apply = applyAll,
    ApplyErrorSpam = applyErrorSpam,
    ApplyCamera = applyCamera,
    ApplyTutorials = applyTutorials,
    ApplyGryphons = applyGryphons,
    ApplyMute = applyMute,
}

-- 1.6.3: do not apply (SetCVar / Hide TutorialFrame / Hide gryphons)
-- at LOGIN. Wait for PLAYER_ENTERING_WORLD + 1 second, out of combat.
-- hookTutorialPopups is hooksecurefunc only and is safe; applyAll will
-- install it once worldReady is set.
local function goWorldReady()
    if InCombatLockdown and InCombatLockdown() then
        cvarDirty = true
        return
    end
    worldReady = true
    applyAll()
end

QG:On("SETTING_CHANGED", function(key)
    if key == "*" or key == "hideErrorSpam" or key == "maxCameraZoom"
        or key == "skipTutorials" or key == "hideGryphons" or key == "muteAnnoyances" then
        if worldReady then applyAll() else cvarDirty = true end
    end
end)
QG:RegisterEvent("PLAYER_ENTERING_WORLD", function()
    if C_Timer and C_Timer.After then
        C_Timer.After(1, goWorldReady)
    else
        goWorldReady()
    end
end)
QG:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if not worldReady then
        -- PEW may have fired during combat; become ready now.
        goWorldReady()
        return
    end
    if QG:Get("skipTutorials") then applyTutorials(true) end
    if gryphonsDirty then
        gryphonsDirty = false
        applyGryphons(QG:Get("hideGryphons"))
    end
    if cvarDirty then
        cvarDirty = false
        applyAll()
    end
end)
