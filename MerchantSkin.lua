-- Questing Gate - LITA x Blizzard vendor (merchant) window reskin (1.6.2).
-- Frame art only. We hide decorative Blizzard chrome (portrait, nine-slice,
-- background, baked footer borders, and the stock title text) and draw our
-- marble, gold, and crest around MerchantFrame. Item buttons, repair,
-- buyback, money, page buttons, and Vendor.lua automation stay as they are.
-- Combat-safe: HookScript / hooksecurefunc only; never replace Show; never
-- write fields onto Blizzard frames; Hide / SetPoint only out of combat.
--
-- 1.7.1: gated off. QG.VENDOR_SKIN_ALLOWED is false and the setting is
-- hidden, so MerchantFrame stays 100% stock (including Classic demon-
-- trainer grimoires, which reuse this frame). The code is kept so the
-- reskin can return later. skinWanted() is the only on-switch.
local _, QG = ...

local function skinWanted()
    return QG.VENDOR_SKIN_ALLOWED and QG:Get("vendorSkin")
end

local wrap, applied
local hidden = {}
local hookedShow = {}       -- local, not a key on the Blizzard frame
local savedPoints = {}
local tabSkin = {}
local merchantDirty = false
local hookedFrame, updateHooked

-- Chrome padding around the stock MerchantFrame (UI pixels). Tight 1.6.0
-- values (-18 / 28 / -16) left the gold edge on the money box and let the
-- corner gems sit on the item columns. These give the native 336x447-ish
-- layout (and the older 384x512 layout) breathing room, and leave a rail
-- under the frame for our restyled tabs.
local PAD_L, PAD_R, PAD_T, PAD_B = 52, 52, 48, 62

-- Decorative only. Never hide Inset, MerchantItemN, repair, buyback item,
-- money, page buttons, or the tab *buttons* themselves.
local DECOR_NAMES = {
    "MerchantFramePortrait",
    "MerchantPortraitTexture",
    "MerchantFrameBg",
    "MerchantFrameTitleBg",
    "MerchantFrameNineSlice",
    "MerchantNameText",            -- stock yellow title (the 1.6.1 double name)
    "MerchantFrameTitleText",
    "MerchantFrameBottomLeftBorder",
    "MerchantFrameBottomRightBorder",
    "MerchantMoneyInset",
    "MerchantExtraCurrencyInset",
    "MerchantExtraCurrencyBg",
    "BuybackFrameTopLeft",
    "BuybackFrameTopRight",
    "BuybackFrameBotLeft",
    "BuybackFrameBotRight",
}

local function inCombat()
    return InCombatLockdown and InCombatLockdown()
end

local function hideDecor(f)
    if not f or not f.Hide then return end
    if hidden[f] then
        -- Re-assert: Blizzard may have Shown it again.
        if inCombat() then
            if f.SetAlpha then pcall(f.SetAlpha, f, 0) end
        else
            pcall(f.Hide, f)
            if f.SetAlpha then pcall(f.SetAlpha, f, 0) end
        end
        return
    end
    hidden[f] = { shown = f.IsShown and f:IsShown() or true, alpha = (f.GetAlpha and f:GetAlpha()) or 1 }
    if not hookedShow[f] and hooksecurefunc and f.Show then
        hookedShow[f] = true
        hooksecurefunc(f, "Show", function(self)
            if not applied or not skinWanted() then return end
            if inCombat() then
                if self.SetAlpha then self:SetAlpha(0) end
                return
            end
            self:Hide()
            if self.SetAlpha then self:SetAlpha(0) end
        end)
    end
    if inCombat() then
        if f.SetAlpha then pcall(f.SetAlpha, f, 0) end
        merchantDirty = true
        return
    end
    f:Hide()
    if f.SetAlpha then pcall(f.SetAlpha, f, 0) end
end

local function tryDecor(obj)
    if type(obj) == "table" or type(obj) == "userdata" then hideDecor(obj) end
end

local function hideNamedTextures(f)
    if not f or not f.GetRegions then return end
    local ok, regions = pcall(function() return { f:GetRegions() } end)
    if not ok or type(regions) ~= "table" then return end
    for _, r in ipairs(regions) do
        local tex = r and r.GetTexture and r:GetTexture()
        if type(tex) == "string" then
            local u = tex:lower():gsub("\\", "/")
            if u:find("ui%-merchant", 1, false) or u:find("merchantframe", 1, true)
                or u:find("ui%-buyback", 1, false) or u:find("/buyback", 1, true) then
                hideDecor(r)
            end
        end
    end
end

local function applyHide()
    local mf = MerchantFrame
    if not mf then return end
    for _, n in ipairs(DECOR_NAMES) do
        tryDecor(_G[n])
    end
    tryDecor(mf.Bg)
    tryDecor(mf.TitleBg)
    tryDecor(mf.NineSlice)
    tryDecor(mf.PortraitContainer)
    if mf.PortraitContainer then
        tryDecor(mf.PortraitContainer.portrait)
        tryDecor(mf.PortraitContainer.Portrait)
    end
    tryDecor(mf.Portrait)
    tryDecor(mf.portrait)
    tryDecor(mf.TitleText)
    tryDecor(mf.TitleContainer)
    if mf.TitleContainer then tryDecor(mf.TitleContainer.TitleText) end
    -- Vanilla / Classic baked art on the frame itself (often unnamed).
    hideNamedTextures(mf)
end

local function restoreHide()
    for f, st in pairs(hidden) do
        if f.SetAlpha then pcall(f.SetAlpha, f, st.alpha or 1) end
        if st.shown and f.Show then pcall(f.Show, f) end
    end
    for k in pairs(hidden) do hidden[k] = nil end
end

local function merchantTitle()
    if QG.SafeUnitName and QG.SafeUnitName("NPC") then
        local n = QG.SafeUnitName("NPC")
        if type(n) == "string" and n ~= "" then return n end
    end
    -- Read the stock title (we hide the font string, but the text is still there).
    local fs = (MerchantFrame and MerchantFrame.TitleText) or _G.MerchantFrameTitleText or _G.MerchantNameText
    if fs and fs.GetText then
        local t = (QG.SafeGetText and QG.SafeGetText(fs)) or nil
        if type(t) == "string" and t ~= "" and t ~= "Merchant Name" then return t end
    end
    return "Vendor"
end

local function savePoints(f)
    if not f or savedPoints[f] or not f.GetNumPoints or not f.GetPoint then return end
    local pts = {}
    for i = 1, (f:GetNumPoints() or 0) do
        pts[i] = { f:GetPoint(i) }
    end
    savedPoints[f] = pts
end

local function restorePoints(f)
    local pts = savedPoints[f]
    if not pts or inCombat() then return end
    if f.ClearAllPoints then f:ClearAllPoints() end
    for _, p in ipairs(pts) do
        if f.SetPoint then pcall(f.SetPoint, f, unpack(p)) end
    end
    savedPoints[f] = nil
end

------------------------------------------------------------------------
-- Tabs: keep the Blizzard buttons (clicks, PanelTemplates) and only restyle.
------------------------------------------------------------------------
local function fadeTabStock(tab, skin)
    skin = skin or (tabSkin[tab] or {})
    skin.stock = skin.stock or {}
    local function fade(t)
        if not t or not t.SetAlpha then return end
        if skin.bg and t == skin.bg then return end
        if skin.stock[t] == nil then skin.stock[t] = (t.GetAlpha and t:GetAlpha()) or 1 end
        pcall(t.SetAlpha, t, 0)
    end
    local name = tab.GetName and tab:GetName()
    if name then
        local suffixes = {
            "Left", "Middle", "Right",
            "LeftDisabled", "MiddleDisabled", "RightDisabled",
            "LeftActive", "MiddleActive", "RightActive",
            "LeftHighlight", "MiddleHighlight", "RightHighlight",
        }
        for _, s in ipairs(suffixes) do fade(_G[name .. s]) end
    end
    if tab.GetRegions then
        local ok, regs = pcall(function() return { tab:GetRegions() } end)
        if ok and type(regs) == "table" then
            for _, r in ipairs(regs) do
                -- Fade textures only; leave the FontString (the tab's label).
                if r and r.GetObjectType and r:GetObjectType() == "Texture" then fade(r) end
            end
        end
    end
    return skin
end

local function tabSelected(tab)
    if not tab then return false end
    if MerchantFrame and MerchantFrame.selectedTab and tab.GetID then
        return MerchantFrame.selectedTab == tab:GetID()
    end
    return tab == _G.MerchantFrameTab1
end

local function paintTab(tab)
    local skin = tabSkin[tab]
    if not skin then return end
    fadeTabStock(tab, tabSkin[tab])
    local on = tabSelected(tab)
    if skin.bg and skin.bg.SetTexture then
        skin.bg:SetTexture(QG.MEDIA .. (on and "btn_purple" or "btn_black"))
        if skin.bg.SetTexCoord then skin.bg:SetTexCoord(0, 1, QG.BTN_V0 or 0, QG.BTN_V1 or (48 / 128)) end
        if skin.bg.SetAlpha then skin.bg:SetAlpha(1) end
        if skin.bg.Show then skin.bg:Show() end
    end
    local fs = skin.label or (tab.GetFontString and tab:GetFontString()) or (tab.Text)
    if fs and fs.SetTextColor then
        if on then fs:SetTextColor(1, 1, 1)
        else
            local g = QG.COLORS and QG.COLORS.gold or { 0.91, 0.77, 0.43 }
            fs:SetTextColor(g[1], g[2], g[3])
        end
    end
end

local function styleTab(tab)
    if not tab or tabSkin[tab] then
        if tab and tabSkin[tab] then paintTab(tab) end
        return
    end
    local stock = fadeTabStock(tab, {})
    -- Texture on the tab itself at BACKGROUND, behind the stock label.
    -- A child frame would paint over the label (the 1.6.2 preview bug).
    local bg = QG.SafeCreateTexture(tab, nil, "BACKGROUND")
    bg:SetAllPoints()
    QG.SafeSetDrawLayer(bg, "BACKGROUND", -8)
    local fs = (tab.GetFontString and tab:GetFontString()) or tab.Text
    if not fs and tab.GetName then fs = _G[tab:GetName() .. "Text"] end
    if not fs then
        fs = QG.CreateFontString(tab, "OVERLAY", "QGSetButton")
        fs:SetPoint("CENTER")
        if tab.GetText then QG.SafeSetText(fs, (QG.SafeGetText and QG.SafeGetText(tab)) or "") end
    end
    QG.SafeSetDrawLayer(fs, "OVERLAY", 7)
    if fs.SetAlpha then fs:SetAlpha(1) end
    if fs.Show then fs:Show() end
    stock.bg, stock.label = bg, fs
    tabSkin[tab] = stock
    paintTab(tab)
    if tab.HookScript then
        pcall(tab.HookScript, tab, "OnShow", function() paintTab(tab) end)
        pcall(tab.HookScript, tab, "OnEnable", function() paintTab(tab) end)
        pcall(tab.HookScript, tab, "OnDisable", function() paintTab(tab) end)
    end
end

local function placeTabs()
    if inCombat() or not wrap then return end
    local t1, t2 = _G.MerchantFrameTab1, _G.MerchantFrameTab2
    if not t1 then return end
    savePoints(t1)
    if t2 then savePoints(t2) end
    styleTab(t1)
    if t2 then styleTab(t2) end
    -- Sit on the bottom gold rail, left-aligned, fully inside our wrap.
    t1:ClearAllPoints()
    t1:SetPoint("BOTTOMLEFT", wrap, "BOTTOMLEFT", 36, 10)
    if t1.SetHeight then t1:SetHeight(28) end
    if t1.SetWidth then
        local w = 90
        if t1.GetFontString and (not QG.IsSecret or not QG.IsSecret(t1.GetText and t1:GetText())) then
            local fs = t1:GetFontString()
            if fs and fs.GetStringWidth then w = math.max(90, (fs:GetStringWidth() or 70) + 28) end
        end
        t1:SetWidth(w)
    end
    if t2 then
        t2:ClearAllPoints()
        t2:SetPoint("LEFT", t1, "RIGHT", 6, 0)
        if t2.SetHeight then t2:SetHeight(28) end
        if t2.SetWidth then
            local w = 90
            if t2.GetFontString and (not QG.IsSecret or not QG.IsSecret(t2.GetText and t2:GetText())) then
                local fs = t2:GetFontString()
                if fs and fs.GetStringWidth then w = math.max(90, (fs:GetStringWidth() or 70) + 28) end
            end
            t2:SetWidth(w)
        end
    end
    paintTab(t1)
    if t2 then paintTab(t2) end
end

local function restoreTabStock(tab, skin)
    if skin and skin.stock then
        for tex, a in pairs(skin.stock) do
            if tex and tex.SetAlpha then pcall(tex.SetAlpha, tex, a) end
        end
    end
end

local function unstyleTabs()
    if inCombat() then return end
    for tab, skin in pairs(tabSkin) do
        if skin.ov and skin.ov.Hide then skin.ov:Hide() end
        if skin.bg and skin.bg.Hide then skin.bg:Hide() end
        restoreTabStock(tab, skin)
        restorePoints(tab)
    end
end

local function showTabSkins(on)
    for _, skin in pairs(tabSkin) do
        if skin.ov then
            if on then skin.ov:Show() else skin.ov:Hide() end
        end
        if skin.bg then
            if on then skin.bg:Show() else skin.bg:Hide() end
        end
    end
end

------------------------------------------------------------------------
local function build()
    if wrap then return wrap end
    local mf = MerchantFrame
    if not mf then return end
    -- Parent to UIParent, not MerchantFrame: MerchantFrame may clip children,
    -- which is what cut the corner gems off in 1.6.1.
    wrap = CreateFrame("Frame", "QuestingGateMerchantSkin", UIParent)
    wrap:SetFrameStrata(mf.GetFrameStrata and mf:GetFrameStrata() or "MEDIUM")
    local mfLevel = mf.GetFrameLevel and mf:GetFrameLevel() or 2
    wrap:SetFrameLevel(math.max(0, mfLevel - 1))
    wrap:SetPoint("TOPLEFT", mf, "TOPLEFT", -PAD_L, PAD_T)
    wrap:SetPoint("BOTTOMRIGHT", mf, "BOTTOMRIGHT", PAD_R, -PAD_B)
    wrap:EnableMouse(false)
    if wrap.SetClipsChildren then wrap:SetClipsChildren(false) end
    QG:Decorate(wrap, { scale = 0.36, title = merchantTitle(), crestSize = 72, titleColor = { 1, 1, 1 } })
    if wrap.qgDeco then
        local d = wrap.qgDeco
        if d.bg and d.bg.SetDrawLayer then QG.SafeSetDrawLayer(d.bg, "BACKGROUND", -8) end
        -- Bottom gem would sit on the tabs; raise it onto the rail above them.
        if d.gem and d.gem.ClearAllPoints then
            d.gem:ClearAllPoints()
            d.gem:SetPoint("BOTTOM", wrap, "BOTTOM", 0, 36)
        end
    end
    return wrap
end

local function apply()
    local mf = MerchantFrame
    if not mf then return end
    if inCombat() then
        merchantDirty = true
        return
    end
    merchantDirty = false
    if not skinWanted() then
        if applied then
            applied = false
            restoreHide()
            if wrap then wrap:Hide() end
            unstyleTabs()
            showTabSkins(false)
            for f in pairs(savedPoints) do restorePoints(f) end
        end
        return
    end
    build()
    if not wrap then return end
    wrap:Show()
    local mfLevel = mf.GetFrameLevel and mf:GetFrameLevel() or 2
    wrap:SetFrameLevel(math.max(0, mfLevel - 1))
    wrap:ClearAllPoints()
    wrap:SetPoint("TOPLEFT", mf, "TOPLEFT", -PAD_L, PAD_T)
    wrap:SetPoint("BOTTOMRIGHT", mf, "BOTTOMRIGHT", PAD_R, -PAD_B)
    applyHide()
    if wrap.qgDeco and wrap.qgDeco.title and wrap.qgDeco.title.SetText then
        QG.SafeSetText(wrap.qgDeco.title, merchantTitle() or "Vendor")
    end
    placeTabs()
    showTabSkins(true)
    applied = true
end

function QG:ApplyVendorSkin()
    apply()
end

local function hook()
    local mf = MerchantFrame
    if not mf or hookedFrame then return end
    hookedFrame = true
    if mf.HookScript then
        pcall(mf.HookScript, mf, "OnShow", function() apply() end)
        pcall(mf.HookScript, mf, "OnHide", function()
            if wrap then wrap:Hide() end
        end)
    end
    if hooksecurefunc and MerchantFrame_Update and not updateHooked then
        updateHooked = true
        hooksecurefunc("MerchantFrame_Update", function()
            if applied and skinWanted() then
                applyHide()
                if wrap and wrap.qgDeco and wrap.qgDeco.title then
                    QG.SafeSetText(wrap.qgDeco.title, merchantTitle() or "Vendor")
                end
                if MerchantFrameTab1 then paintTab(MerchantFrameTab1) end
                if MerchantFrameTab2 then paintTab(MerchantFrameTab2) end
            end
        end)
    end
end

QG:RegisterEvent("MERCHANT_SHOW", function()
    hook()
    apply()
end)
QG:RegisterEvent("MERCHANT_UPDATE", function()
    if applied and skinWanted() and not inCombat() then
        applyHide()
        if wrap and wrap.qgDeco and wrap.qgDeco.title then
            QG.SafeSetText(wrap.qgDeco.title, merchantTitle() or "Vendor")
        end
        if MerchantFrameTab1 then paintTab(MerchantFrameTab1) end
        if MerchantFrameTab2 then paintTab(MerchantFrameTab2) end
    end
end)
QG:RegisterEvent("PLAYER_ENTERING_WORLD", hook)
QG:On("READY", hook)
QG:On("SETTING_CHANGED", function(key)
    if key == "vendorSkin" or key == "*" then apply() end
end)
QG:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if merchantDirty then hook(); apply() end
end)
