-- Questing Gate - Art: gem-set frame (gold filigree rails, jewel corners,
-- bottom gem, gold plaque, LITA rosette crest) with the game's own
-- interior widgets and dark-stone / parchment fills, so our windows
-- look like Blizzard built them into Forever. LITA colour is only a
-- subtle accent. We never reskin the game's own windows from here.
local _, QG = ...
local M = QG.MEDIA

-- The game's own art, by path. These files live in the client; we do not
-- ship or extract them. A missing path draws nothing, and the black
-- underlay still fills the area.
QG.BLIZZ = {
    DIALOG_BG    = "Interface\\DialogFrame\\UI-DialogBox-Background",
    DIALOG_EDGE  = "Interface\\DialogFrame\\UI-DialogBox-Border",
    QUEST_BG     = "Interface\\QuestFrame\\QuestBG",
    BTN_UP       = "Interface\\Buttons\\UI-Panel-Button-Up",
    BTN_DOWN     = "Interface\\Buttons\\UI-Panel-Button-Down",
    BTN_HI       = "Interface\\Buttons\\UI-Panel-Button-Highlight",
    BTN_DIS      = "Interface\\Buttons\\UI-Panel-Button-Disabled",
    CLOSE_UP     = "Interface\\Buttons\\UI-Panel-MinimizeButton-Up",
    CLOSE_DOWN   = "Interface\\Buttons\\UI-Panel-MinimizeButton-Down",
    CLOSE_HI     = "Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight",
    CHECK_UP     = "Interface\\Buttons\\UI-CheckBox-Up",
    CHECK_DOWN   = "Interface\\Buttons\\UI-CheckBox-Down",
    CHECK_HI     = "Interface\\Buttons\\UI-CheckBox-Highlight",
    CHECK_ON     = "Interface\\Buttons\\UI-CheckBox-Check",
    PLUS_UP      = "Interface\\Buttons\\UI-PlusButton-UP",
    PLUS_DOWN    = "Interface\\Buttons\\UI-PlusButton-DOWN",
    MINUS_UP     = "Interface\\Buttons\\UI-MinusButton-UP",
    MINUS_DOWN   = "Interface\\Buttons\\UI-MinusButton-DOWN",
    SLIDER_BG    = "Interface\\Buttons\\UI-SliderBar-Background",
    SLIDER_EDGE  = "Interface\\Buttons\\UI-SliderBar-Border",
    SLIDER_THUMB = "Interface\\Buttons\\UI-SliderBar-Button-Horizontal",
    SCROLL_UP    = "Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Up",
    SCROLL_DOWN  = "Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up",
    SCROLL_KNOB  = "Interface\\Buttons\\UI-ScrollBar-Knob",
}
-- 9-slice kit cut from the approved frame art. All offsets are in source-art
-- pixels relative to the outer edge of the gold rails; "scale" converts to UI units.
local function piece(f, layer, sub, file, w, h, texW, texH)
    local t = QG.SafeCreateTexture(f, nil, layer, nil, sub)
    t:SetTexture(M .. file)
    t:SetTexCoord(0, w / texW, 0, h / texH)
    return t
end

-- opts: scale (default 0.4), title (string), crest (bool, default true), alpha
function QG:Decorate(f, opts)
    opts = opts or {}
    local s = opts.scale or 0.4
    local d = { scale = s }
    f.qgDeco = d

    -- Interior fill: the game's dark-stone dialog background, sitting
    -- on a pure-black (#000000) underlay. Gem-set rails, corner gems,
    -- bottom gem, plaque and crest are unchanged below.
    -- Sublevels must be -8..7 (Forever throws otherwise). beta.19 used
    -- BACKGROUND -9 for the black underlay, which aborted Tracker LOGIN
    -- and QuestLog:build() ("CreateTexture(): Sublevel must be between
    -- -8 and 7"). Fill is -8, stone is -7, so the underlay stays under
    -- the stone — same stacking, legal sublevels.
    d.bgFill = QG.SafeCreateTexture(f, nil, "BACKGROUND", nil, -8)
    d.bgFill:SetColorTexture(0, 0, 0, 1)
    d.bgFill:SetPoint("TOPLEFT", 20 * s, -20 * s)
    d.bgFill:SetPoint("BOTTOMRIGHT", -20 * s, 20 * s)
    d.bgFill:SetAlpha(opts.alpha or 1)
    d.bg = QG.SafeCreateTexture(f, nil, "BACKGROUND", nil, -7)
    d.bg:SetTexture((QG.BLIZZ and QG.BLIZZ.DIALOG_BG) or "Interface\\DialogFrame\\UI-DialogBox-Background")
    d.bg:SetPoint("TOPLEFT", 20 * s, -20 * s)
    d.bg:SetPoint("BOTTOMRIGHT", -20 * s, 20 * s)
    d.bg:SetAlpha(opts.alpha or 1)
    if d.bg.SetHorizTile then pcall(d.bg.SetHorizTile, d.bg, true) end
    if d.bg.SetVertTile then pcall(d.bg.SetVertTile, d.bg, true) end

    d.top = piece(f, "BORDER", 0, "edge_top", 64, 64, 64, 64)
    d.top:SetPoint("TOPLEFT", 160 * s, 21 * s)
    d.top:SetPoint("TOPRIGHT", -159 * s, 21 * s)
    d.top:SetHeight(64 * s)
    d.bottom = piece(f, "BORDER", 0, "edge_bottom", 64, 64, 64, 64)
    d.bottom:SetPoint("BOTTOMLEFT", 160 * s, -21 * s)
    d.bottom:SetPoint("BOTTOMRIGHT", -159 * s, -21 * s)
    d.bottom:SetHeight(64 * s)
    d.left = piece(f, "BORDER", 0, "edge_left", 64, 64, 64, 64)
    d.left:SetPoint("TOPLEFT", -20 * s, -157 * s)
    d.left:SetPoint("BOTTOMLEFT", -20 * s, 157 * s)
    d.left:SetWidth(64 * s)
    d.right = piece(f, "BORDER", 0, "edge_right", 64, 64, 64, 64)
    d.right:SetPoint("TOPRIGHT", 21 * s, -157 * s)
    d.right:SetPoint("BOTTOMRIGHT", 21 * s, 157 * s)
    d.right:SetWidth(64 * s)

    local cs = 192 * s
    local function corner(file, point, x, y)
        local t = piece(f, "ARTWORK", 0, file, 192, 192, 256, 256)
        t:SetSize(cs, cs)
        t:SetPoint(point, f, point, x * s, y * s)
        return t
    end
    d.tl = corner("corner_tl", "TOPLEFT", -18, 21)
    d.tr = corner("corner_tr", "TOPRIGHT", 19, 21)
    d.bl = corner("corner_bl", "BOTTOMLEFT", -18, -21)
    d.br = corner("corner_br", "BOTTOMRIGHT", 19, -21)

    d.gem = piece(f, "ARTWORK", 1, "gem_bottom", 132, 68, 256, 128)
    d.gem:SetSize(132 * s, 68 * s)
    d.gem:SetPoint("BOTTOM", f, "BOTTOM", 0, -22 * s)

    -- Round gold medallion with the LITA rosette, set into the top rail like a seal:
    -- its centre sits on the rail line. The plaque moves down just enough that the
    -- medallion only overlaps the plaque's top ornament, never the title text.
    local size, railC = opts.crestSize or 88, -11 * s
    d.drop = 0
    if opts.crest ~= false then
        local visBottom = railC - size * 123 / 256   -- lowest jewel stud
        d.drop = math.max(0, math.floor((-33 * s) - (visBottom + 6) + 0.5))
    end
    if opts.title then
        d.plaque = piece(f, "ARTWORK", 2, "plaque", 552, 88, 1024, 128)
        d.plaque:SetSize(552 * s, 88 * s)
        d.plaque:SetPoint("TOP", f, "TOP", 0, -33 * s - d.drop)
        local text = QG.CreateFontString(f, "OVERLAY", opts.titleFont or "QGFontPlaque")
        QG.SafeSetDrawLayer(text, "OVERLAY", 7)    -- above the medallion
        text:SetPoint("CENTER", d.plaque, "CENTER", 0, 0)
        text:SetSize(552 * s - 40 * s, 88 * s)     -- full plaque height: never clipped
        text:SetJustifyH("CENTER")
        text:SetJustifyV("MIDDLE")
        text:SetWordWrap(false)
        local tc = opts.titleColor or QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
        text:SetTextColor(tc[1], tc[2], tc[3])
        -- Engraved-metal depth, the same 1-pixel drop the game's gold titles use.
        if text.SetShadowColor then
            text:SetShadowColor(0, 0, 0, 1)
            if text.SetShadowOffset then text:SetShadowOffset(1, -1) end
        end
        QG.SafeSetText(text, opts.title)
        d.title = text
    end
    if opts.crest ~= false then
        local t = QG.SafeCreateTexture(f, nil, "OVERLAY", nil, 6)   -- above frame art, below title
        t:SetTexture(QG.MEDIA .. "crest")
        t:SetTexCoord(0, 1, 0, 1)
        t:SetSize(size, size)
        t:SetPoint("CENTER", f, "TOP", 0, railC)
        d.crest = t
        if f.SetClipsChildren then f:SetClipsChildren(false) end
        -- keep the whole medallion on screen when pushed to the top edge
        if f.SetClampRectInsets then f:SetClampRectInsets(0, 0, math.ceil(railC + size / 2), 0) end
    end
    return d
end

-- Scalable font objects. Everything that uses them resizes live with "Text size".
local FONT_SIZES = {
    QGFontPlaque = 16, QGFontQuest = 15, QGFontObjective = 13.5,
    QGFontHeader = 19, QGFontLabel = 15.5, QGFontHelp = 13.5, QGFontButton = 12,
    QGFontTitle = 20, QGFontSection = 17, QGFontButtonSmall = 10,
    -- quest log, 1.1.9: native Blizzard quest log sizes (fallbacks; the real face and size
    -- are read from the game's own font objects below, so they follow the client)
    QGLogQuest = 12, QGLogObjective = 10, QGLogHelp = 10, QGLogTitle = 18, QGLogSection = 13,
    QGLogButton = 12, QGLogButtonSmall = 10, QGLogButtonBig = 12, QGLogCount = 12,
    QGLogItem = 12, QGLogItemSub = 10, QGLogHint = 10, QGLogPlaque = 18,
    QGLogBody = 13,
    QGFontCoords = 15,          -- minimap coordinates + calendar date (white, outlined)
    QGFontPin = 13, QGFontPinSmall = 10,   -- 1.1.9: quest numbers on map pins / list badges
    -- 1.2.0 settings: native Interface Options sizes
    QGSetHeader = 16, QGSetLabel = 12, QGSetHelp = 10, QGSetButton = 12,
}
-- 1.1.9: the quest log copies face + size from the stock font objects the native
-- quest log / world map use; we only recolour. (Plaque title stays fixed decoration.)
local NATIVE = {
    QGLogQuest = "GameFontNormal",              -- quest titles, zone headers, labels
    QGLogObjective = "GameFontHighlightSmall",  -- list objectives / status lines
    QGLogBody = "QuestFont",                    -- details description + objectives
    QGLogSection = "GameFontNormal",            -- "Quest Objectives" / "Description" / "Rewards": native size, smaller than the title
    QGLogTitle = "QuestTitleFont",              -- details quest title
    QGLogHelp = "GameFontHighlightSmall", QGLogHint = "GameFontHighlightSmall",
    QGLogButton = "GameFontNormal", QGLogButtonBig = "GameFontNormal", QGLogButtonSmall = "GameFontNormalSmall",
    QGLogCount = "GameFontHighlight", QGLogItem = "GameFontHighlight", QGLogItemSub = "GameFontHighlightSmall",
    -- settings (1.2.0), like the game's own options pages
    QGSetHeader = "GameFontNormalLarge", QGSetLabel = "GameFontNormal", QGSetHelp = "GameFontHighlightSmall",
    QGSetButton = "GameFontNormal",
}
-- Button, pill, tab and plaque-section labels use a thin OUTLINE so
-- the gold text is crisp (no blurry double-emboss from a native
-- shadow plus ours). Sizes stay at FONT_SIZES (12 / 10), not the
-- native GameFontNormal face size, which was crowding the 3D bevel.
local FONT_FLAGS = {
    QGFontCoords = "OUTLINE", QGFontPin = "OUTLINE", QGFontPinSmall = "OUTLINE",
    QGFontButton = "OUTLINE", QGFontButtonSmall = "OUTLINE",
    QGLogButton = "OUTLINE", QGLogButtonSmall = "OUTLINE", QGLogButtonBig = "OUTLINE",
    QGSetButton = "OUTLINE", QGLogSection = "OUTLINE",
    QGLogPlaque = "OUTLINE", QGFontPlaque = "OUTLINE",
}
-- 2.0.0-beta.32 "clearer text": the native small fonts are ~10px, which
-- read soft and cramped on the dark sheets. These floors apply after the
-- native size is copied, so the quest log and settings help lines are
-- never smaller than this (before Text size scaling).
local MIN_SIZE = {
    QGLogQuest = 12.5, QGLogObjective = 11.5, QGLogHelp = 11.5, QGLogHint = 11,
    QGLogItemSub = 11, QGSetHelp = 11.5, QGSetLabel = 12.5, QGLogBody = 13,
    QGFontObjective = 13.5, QGFontHelp = 13.5,
}
local FIXED = { QGFontPlaque = true, QGLogPlaque = true, QGFontCoords = true, QGFontPin = true, QGFontPinSmall = true }
-- Stock inherits used by QG.CreateFontString. Custom QG* names are never
-- passed as the CreateFontString template: if their SetFont failed, Forever
-- would create a FontString with no face and SetText would throw.
local STOCK = {
    QGFontPlaque = "GameFontNormal", QGFontQuest = "GameFontNormal",
    QGFontObjective = "GameFontHighlightSmall", QGFontHeader = "GameFontNormalLarge",
    QGFontLabel = "GameFontNormal", QGFontHelp = "GameFontHighlightSmall",
    QGFontButton = "GameFontNormal", QGFontTitle = "GameFontNormalLarge",
    QGFontSection = "GameFontNormalLarge", QGFontButtonSmall = "GameFontNormalSmall",
    QGFontCoords = "GameFontHighlight", QGFontPin = "GameFontNormal",
    QGFontPinSmall = "GameFontNormalSmall",
}
QG.FONT_INHERIT = {}
for k, v in pairs(NATIVE) do QG.FONT_INHERIT[k] = v end
for k, v in pairs(STOCK) do
    if not QG.FONT_INHERIT[k] then QG.FONT_INHERIT[k] = v end
end

local function baseFileAndFlags()
    local file, flags
    if GameFontNormal and GameFontNormal.GetFont then
        local f, _, fl = GameFontNormal:GetFont()
        if type(f) == "string" and f ~= "" then file, flags = f, fl end
    end
    file = file or (QG.DefaultFontFile and QG.DefaultFontFile()) or "Fonts\\FRIZQT__.TTF"
    return file, flags
end

local function setFont(f, name, k)
    if not f then return end
    local file, baseFlags = baseFileAndFlags()
    local size, flags = FONT_SIZES[name] or 12, FONT_FLAGS[name] or baseFlags
    local nat = NATIVE[name] and _G[NATIVE[name]]
    if nat and nat.GetFont then
        local nf, ns, nfl = nat:GetFont()
        -- Always take the native face. For outlined button / plaque
        -- labels, keep our own size and OUTLINE — copying the native
        -- size and flags made the text too large and blurry on the
        -- 3D bevel.
        if nf and nf ~= "" then file = nf end
        if not FONT_FLAGS[name] then
            if ns and ns > 0 then size = ns end
            flags = nfl or flags or ""
        end
    end
    size = math.max(tonumber(size) or 12, MIN_SIZE[name] or 0)
    -- Whole-pixel sizes render crisper than fractional ones.
    local sz = math.max(8, math.floor((tonumber(size) or 12) * (k or 1) + 0.5))
    -- SafeSetFont checks the return, tries fallbacks and a rounded size,
    -- and never leaves a Font without a face if GameFontNormal is usable.
    local ok
    if QG.SafeSetFont then
        ok = QG.SafeSetFont(f, file, sz, (flags and flags ~= "") and flags or nil)
    elseif flags and flags ~= "" then
        ok = pcall(f.SetFont, f, file, sz, flags)
    else
        ok = pcall(f.SetFont, f, file, sz)
    end
    if (not ok or (QG.FontHasFace and not QG.FontHasFace(f))) and GameFontNormal and f.SetFontObject then
        pcall(f.SetFontObject, f, GameFontNormal)
    end
end
for name in pairs(FONT_SIZES) do
    local f = _G[name]
    if not f and CreateFont then f = CreateFont(name) end
    -- Forever may not register CreateFont into _G; we always do, so a
    -- later SetFontObject("QGFontObjective") can find it.
    if f and not _G[name] then _G[name] = f end
    if f then
        setFont(f, name, 1)
        if f.SetShadowColor then f:SetShadowColor(0, 0, 0, 1) end
        if f.SetShadowOffset then f:SetShadowOffset(1, -1) end
    end
end
QG.NATIVE_FONTS = NATIVE
function QG:ApplyTextScale()
    local k = self:Get("textScale") or 1
    for name in pairs(FONT_SIZES) do
        if not FIXED[name] then setFont(_G[name], name, k) end
    end
    self:Fire("TEXT_SCALED")
end

-- Compact mode: same top (rail, jeweled corners, plaque, crest); the bottom rail
-- and bottom corner gems move up to sit just under the header. Corners are
-- trimmed to their outer 96 source pixels so top and bottom pieces meet cleanly.
QG.COMPACT_HEIGHT_SRC = 151   -- legacy (pre-beta.33); see QG.CompactHeight
-- 2.0.0-beta.33: the collapsed bar is sized to the title row. Plaque top
-- (33 src px under the rail, plus the medallion drop) + plaque (88) +
-- the bottom rail's visible lip (43) + 8 units of air, so the bottom
-- rail and corner arms sit fully below "Questing Gate  18/40".
QG.COMPACT_PAD = 8
function QG.CompactHeight(d)
    if not d or not d.scale then return 96 end
    return math.ceil((33 + 88 + 43) * d.scale + (d.drop or 0) + QG.COMPACT_PAD)
end
function QG:SetDecoCompact(f, compact)
    local d = f.qgDeco
    if not d then return end
    local s = d.scale
    local cut = 192
    if compact then
        -- tall enough that top and bottom corner pieces meet with no gap
        local h = QG.CompactHeight(d)
        cut = math.min(192, math.max(96, math.ceil((h / s + 42) / 2) + 1))
    end
    d.left:SetShown(not compact)
    d.right:SetShown(not compact)
    for _, c in ipairs({ d.tl, d.tr }) do
        c:SetHeight(cut * s)
        c:SetTexCoord(0, 192 / 256, 0, cut / 256)
    end
    for _, c in ipairs({ d.bl, d.br }) do
        c:SetHeight(cut * s)
        c:SetTexCoord(0, 192 / 256, (192 - cut) / 256, 192 / 256)
    end
end

-- A plain white label in the game's font.
function QG:Label(parent, text, template, r, g, b)
    local fs = QG.CreateFontString(parent, "OVERLAY", template or "GameFontHighlight")
    QG.SafeSetText(fs, text or "")
    fs:SetTextColor(r or 1, g or 1, b or 1)
    fs:SetJustifyH("LEFT")
    return fs
end

-- Settings row (1.2.0): the LITA gold check box, a white label and a one-line-or-more
-- help text in the native options sizes. The whole row is the click target.
-- :SetRowWidth(w) re-wraps it for the column it sits in.
-- 2.0.0-beta.32: Blizzard-native row highlight. The game's own soft
-- quest-title glow (the bar the stock quest log uses), tinted gold and
-- added on top, instead of a flat web-style colour wash. Falls back to
-- the old wash only if the client lacks the file.
local NATIVE_HL = "Interface\\QuestFrame\\UI-QuestTitleHighlight"
function QG.NativeHighlight(t, alpha, r, g, b)
    if not t then return t end
    local ok, res = false, nil
    if t.SetTexture then ok, res = pcall(t.SetTexture, t, NATIVE_HL) end
    if ok and res ~= false then
        if t.SetTexCoord then t:SetTexCoord(0, 1, 0, 1) end
        if t.SetBlendMode then t:SetBlendMode("ADD") end
        if t.SetVertexColor then t:SetVertexColor(r or 1, g or 0.82, b or 0.32, alpha or 0.70) end
    else
        local c = QG.COLORS and QG.COLORS.gold or { 1, 0.82, 0.32 }
        if t.SetColorTexture then t:SetColorTexture(c[1], c[2], c[3], (alpha or 0.7) * 0.18) end
    end
    return t
end

function QG:Toggle(parent, label, help, key, getter, setter)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(300, 30)
    local box = QG:LitaCheck(b, 20)
    box:SetPoint("TOPLEFT", 0, 1)
    box:EnableMouse(false)
    local fs = QG:Label(b, label, "QGSetLabel")
    fs:SetPoint("TOPLEFT", 26, -2)
    local hs = QG:Label(b, help or "", "QGSetHelp", 1, 1, 1)
    hs:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -2)
    b.fs, b.hs, b.box = fs, hs, box
    function b:SetRowWidth(w)
        self:SetWidth(w); fs:SetWidth(w - 28); hs:SetWidth(w - 28)
    end
    b:SetRowWidth(300)
    function b:FitHeight()
        self:SetHeight(math.max(20, fs:GetStringHeight() + 2 + ((help or "") ~= "" and (hs:GetStringHeight() + 2) or 0)) + 2)
        return self:GetHeight()
    end
    local hl = QG.SafeCreateTexture(b, nil, "HIGHLIGHT")
    hl:SetAllPoints(); QG.NativeHighlight(hl, 0.55)
    b.key = key
    local get = getter or function() return QG:Get(key) end
    local set = setter or function(v) QG:Set(key, v) end
    function b:Refresh() box:SetChecked(get() and true or false) end
    b:SetScript("OnClick", function(self)
        set(not get())
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        self:Refresh()
    end)
    b:Refresh()
    return b
end

-- Gold-trimmed slider. fmt(value) returns the label text.
function QG:Slider(parent, key, minV, maxV, step, fmt)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(300, 40)
    local label = QG:Label(holder, "", "QGSetLabel")
    label:SetPoint("TOPLEFT", 0, 0)
    local sl = CreateFrame("Slider", nil, holder, "BackdropTemplate")
    sl:SetOrientation("HORIZONTAL")
    sl:SetSize(260, 12)
    sl:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 2, -6)
    sl:SetBackdrop({
        bgFile = (QG.BLIZZ and QG.BLIZZ.SLIDER_BG) or "Interface\\Buttons\\UI-SliderBar-Background",
        edgeFile = (QG.BLIZZ and QG.BLIZZ.SLIDER_EDGE) or "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, edgeSize = 8, tileSize = 8,
        insets = { left = 3, right = 3, top = 6, bottom = 6 },
    })
    sl:SetBackdropColor(0, 0, 0, 1)
    sl:SetBackdropBorderColor(1, 1, 1, 1)
    sl:SetThumbTexture((QG.BLIZZ and QG.BLIZZ.SLIDER_THUMB) or "Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    local th = sl:GetThumbTexture()
    -- Gold sheen, never grey.
    if th and th.SetVertexColor then th:SetVertexColor(1, 0.86, 0.35) end
    sl:SetMinMaxValues(minV, maxV)
    sl:SetValueStep(step)
    sl:SetObeyStepOnDrag(true)
    local function update(v) QG.SafeSetText(label, fmt(v)) end
    sl:SetScript("OnValueChanged", function(_, v, userInput)
        v = math.floor(v / step + 0.5) * step
        update(v)
        if userInput then QG:Set(key, v) end
    end)
    function holder:Refresh()
        local v = QG:Get(key) or 1
        sl:SetValue(v); update(v)
    end
    function holder:SetRowWidth(w) self:SetWidth(w); sl:SetWidth(math.max(120, w - 30)) end
    function holder:FitHeight()
        self:SetHeight(label:GetStringHeight() + 24)
        return self:GetHeight()
    end
    holder:Refresh()
    return holder
end

-- Black button with gold outline and white text.
function QG:Button(parent, text, w, onClick, danger)
    -- Our own 3D raised-bevel button (LitaButton). danger uses the
    -- crimson sheet; the label is dim gold when disabled, never grey.
    local b = QG:LitaButton(parent, text, w or 120, 24, onClick, danger and "crimson" or "black", nil, "QGSetButton")
    return b
end

local function gradient(t, top, bottom)
    t:SetColorTexture(1, 1, 1, 1)
    local ok = CreateColor and pcall(t.SetGradient, t, "VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], 1), CreateColor(top[1], top[2], top[3], 1))
    if not ok then t:SetColorTexture((top[1] + bottom[1]) / 2, (top[2] + bottom[2]) / 2, (top[3] + bottom[3]) / 2, 1) end
end
QG.Gradient = gradient


------------------------------------------------------------------------
-- LITA x Blizzard widget kit (1.1.4). The game's own panel-button build
-- (bevelled metal rim, inset fill, additive highlight glow, pressed state),
-- recoloured: shiny gold rims, #000000 lacquer or deep jewel fills, white labels.
-- Every texture lives in media\ (32-bit TGA, power-of-two sizes).
------------------------------------------------------------------------
local BTN_COLORS = { black = true, blue = true, purple = true, crimson = true }

local function tex(f, layer, sub, file, l, r, t, b)
    local x = QG.SafeCreateTexture(f, nil, layer or "ARTWORK", nil, sub or 0)
    x:SetTexture(QG.MEDIA .. file)
    x:SetTexCoord(l or 0, r or 1, t or 0, b or 1)
    return x
end
QG.Tex = tex

-- Additive obsidian shine (gloss.tga) across a frame's face. Never lifts the black.
function QG:Gloss(f, alpha, layer, sub)
    local g = tex(f, layer or "ARTWORK", sub or 7, "gloss")
    g:SetBlendMode("ADD")
    g:SetAlpha(alpha or 1)
    g:SetAllPoints()
    return g
end

-- Horizontal three-slice from a sheet: caps of `cap` texels shown `capW` wide.
local function threeSlice(f, layer, sub, file, v1, v2, cap, texW, capW)
    capW = math.floor((capW or cap) + 0.5)          -- whole units: no hairline seam between slices
    local L = tex(f, layer, sub, file, 0, cap / texW, v1, v2)
    local M = tex(f, layer, sub, file, cap / texW, 1 - cap / texW, v1, v2)
    local R = tex(f, layer, sub, file, 1 - cap / texW, 1, v1, v2)
    L:SetPoint("TOPLEFT"); L:SetPoint("BOTTOMLEFT"); L:SetWidth(capW)
    R:SetPoint("TOPRIGHT"); R:SetPoint("BOTTOMRIGHT"); R:SetWidth(capW)
    M:SetPoint("TOPLEFT", L, "TOPRIGHT"); M:SetPoint("BOTTOMRIGHT", R, "BOTTOMLEFT")
    return { L, M, R }
end
QG.ThreeSlice = threeSlice
local function showParts(parts, on) for _, p in ipairs(parts) do p:SetShown(on) end end

------------------------------------------------------------------------
-- Inner frames (2.0.0-beta.28). These sheets are the approved Guild
-- Gate alpha.28 3D set, dropped in under the QG.INSET contract.
-- Only the numbers in QG.INSET need a look if a later sheet changes
-- its cap. The outer gem frame, crest and rails are unchanged.
--
--   inset, inset_silver   256x256, cap 96, displayed at 32 (20 on short frames)
--   panel_well            128x128, cap 16, displayed at 8
--   panel_fill            256x256, stretched (custom TGAs do not wrap)
--   panel_header          256x32,  cap 48, displayed at 20, height 26
--   gold_divider          256x8,   height 6
--
-- Sublevels stay in -8..7 (Forever). We never copy a ClampSublevel(-9).
------------------------------------------------------------------------
QG.INSET = {
    SHEET        = 256,
    CAP          = 96,
    CW           = 32,
    CW_SMALL     = 20,
    PAD          = 11,
    PAD_SMALL    = 8,
    WELL_SHEET   = 128,
    WELL_CAP     = 16,
    WELL_CW      = 8,
    WELL_PAD     = 3,
    FILL         = "panel_fill",
    HEADER       = "panel_header",
    HEADER_SHEET = 256,
    HEADER_CAP   = 48,
    HEADER_CW    = 20,
    HEADER_H     = 26,
    DIVIDER      = "gold_divider",
    DIVIDER_H    = 6,
    PILL         = "pill",
    PILL_CAP     = 24,
    TAB          = "tab_plate",
    TAB_CAP      = 28,
    SHORT_W      = 200,
    SHORT_H      = 110,
}

local function insetSheet(file)
    if file == "inset" or file == "inset_silver" then
        return QG.INSET.SHEET
    elseif file == "panel_well" then
        return QG.INSET.WELL_SHEET or 128
    end
    return 64
end

local function noSnap(x)
    if x and x.SetSnapToPixelGrid then pcall(x.SetSnapToPixelGrid, x, false) end
    if x and x.SetTexelSnappingBias then pcall(x.SetTexelSnappingBias, x, 0) end
    return x
end

function QG:NineSlice(f, file, cw, cap, layer, sub)
    cap = cap or 12
    cw = cw or 12
    local sheet = insetSheet(file)
    local c = cap / sheet
    local parts = {}
    local function p(l, r, t, b)
        local x = noSnap(tex(f, layer or "BORDER", sub or 0, file, l, r, t, b))
        parts[#parts + 1] = x
        return x
    end
    local tl, tr = p(0, c, 0, c), p(1 - c, 1, 0, c)
    local bl, br = p(0, c, 1 - c, 1), p(1 - c, 1, 1 - c, 1)
    for _, x in ipairs({ tl, tr, bl, br }) do x:SetSize(cw, cw) end
    tl:SetPoint("TOPLEFT"); tr:SetPoint("TOPRIGHT")
    bl:SetPoint("BOTTOMLEFT"); br:SetPoint("BOTTOMRIGHT")
    local top = p(c, 1 - c, 0, c)
    top:SetPoint("TOPLEFT", tl, "TOPRIGHT"); top:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
    local bot = p(c, 1 - c, 1 - c, 1)
    bot:SetPoint("TOPLEFT", bl, "TOPRIGHT"); bot:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
    local lef = p(0, c, c, 1 - c)
    lef:SetPoint("TOPLEFT", tl, "BOTTOMLEFT"); lef:SetPoint("BOTTOMRIGHT", bl, "TOPRIGHT")
    local rig = p(1 - c, 1, c, 1 - c)
    rig:SetPoint("TOPLEFT", tr, "BOTTOMLEFT"); rig:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
    return parts
end

local function paintFill(f, pad, subBg, subFill)
    -- Exact #000000 underlay, then our leather/stone grain. Custom TGAs
    -- do not wrap with SetHorizTile, so we stretch panel_fill. If the
    -- file is missing we fall back to the game's tiled DialogBox stone.
    local bg = QG.SafeCreateTexture(f, nil, "BACKGROUND", nil, subBg or -7)
    bg:SetPoint("TOPLEFT", pad, -pad)
    bg:SetPoint("BOTTOMRIGHT", -pad, pad)
    bg:SetColorTexture(0, 0, 0, 1)
    local fill = QG.SafeCreateTexture(f, nil, "BACKGROUND", nil, subFill or -6)
    fill:SetPoint("TOPLEFT", pad, -pad)
    fill:SetPoint("BOTTOMRIGHT", -pad, pad)
    local used = false
    if fill.SetTexture then
        used = pcall(fill.SetTexture, fill, QG.MEDIA .. QG.INSET.FILL) and true or false
    end
    if not used then
        fill:SetTexture((QG.BLIZZ and QG.BLIZZ.DIALOG_BG) or "Interface\\DialogFrame\\UI-DialogBox-Background")
        if fill.SetHorizTile then pcall(fill.SetHorizTile, fill, true) end
        if fill.SetVertTile then pcall(fill.SetVertTile, fill, true) end
    end
    return bg, fill
end

-- Paint a recessed game panel onto an existing frame: leather fill,
-- beveled gold lip, sculpted corner pieces. A second call is a no-op.
-- The decorative border never eats mouse. The frame itself is left
-- clickable (menus) unless the caller PassMouse's it (LitaInset does).
function QG:PaintInset(f, opts)
    if type(f) ~= "table" or not f.CreateTexture then return f end
    if f._qgInset then return f end
    f._qgInset = true
    opts = opts or {}
    local IN = QG.INSET
    local cw = opts.cw or IN.CW
    if not opts.cw and f.GetWidth and f.GetHeight then
        local w, h = f:GetWidth() or 0, f:GetHeight() or 0
        if (w > 0 and w < (IN.SHORT_W or 200)) or (h > 0 and h < (IN.SHORT_H or 110)) then
            cw = IN.CW_SMALL
        end
    end
    local pad = (cw < IN.CW) and IN.PAD_SMALL or IN.PAD
    local bg, fill = paintFill(f, pad, -7, -6)
    f.bg, f.stone, f.qgInsetBg, f.qgInsetStone = bg, fill, bg, fill
    local border = CreateFrame("Frame", nil, f)
    border:SetAllPoints(f)
    if QG.PassMouse then QG.PassMouse(border) end
    if border.SetFrameLevel and f.GetFrameLevel then
        pcall(border.SetFrameLevel, border, (f:GetFrameLevel() or 1) + 30)
    end
    QG:NineSlice(border, "inset", cw, IN.CAP, "OVERLAY", 0)
    f.border, f.qgInsetBorder, f._qgInsetCw = border, border, cw
    return f
end

-- 2.0.0: where a title or first row may start inside a PaintInset panel
-- so it sits clear of the corner knots (corner size + 6 px).
function QG.InsetTitleX(f)
    return ((f and f._qgInsetCw) or 20) + 6
end

-- Create a recessed inner-frame panel. glossAlpha is ignored (a gloss
-- on the gold lip was one of the things that read as a website stroke).
-- PassMouse is always applied so L-window map pins keep hover and click.
function QG:LitaInset(parent, _glossAlpha, opts)
    local f = CreateFrame("Frame", nil, parent)
    QG:PaintInset(f, opts)
    if QG.PassMouse then
        QG.PassMouse(f)
        if f.border then QG.PassMouse(f.border) end
    end
    return f
end

-- A quieter recessed well: thin dark-bronze rim, no chunky gold lip.
-- Used for picture slots and trays so we do not stack a gold frame
-- inside a gold frame.
function QG:PaintWell(f)
    if type(f) ~= "table" or not f.CreateTexture then return f end
    if f._qgWell or f._qgInset then return f end
    f._qgWell = true
    local IN = QG.INSET
    local pad = IN.WELL_PAD
    local bg, fill = paintFill(f, pad, -7, -6)
    f.qgWellBg, f.qgWellFill = bg, fill
    local border = CreateFrame("Frame", nil, f)
    border:SetAllPoints(f)
    if QG.PassMouse then QG.PassMouse(border) end
    if border.SetFrameLevel and f.GetFrameLevel then
        pcall(border.SetFrameLevel, border, (f:GetFrameLevel() or 1) + 20)
    end
    QG:NineSlice(border, "panel_well", IN.WELL_CW, IN.WELL_CAP, "OVERLAY", 0)
    f.qgWellBorder = border
    return f
end

function QG:LitaWell(parent)
    local f = CreateFrame("Frame", nil, parent)
    if QG.PassMouse then QG.PassMouse(f) end
    QG:PaintWell(f)
    return f
end

-- Engraved dark-metal header plaque (three-slice). Gold titles sit on
-- the dark face; the ends fade gold-to-dark.
function QG:HeaderStrip(parent, height)
    local IN = QG.INSET
    height = height or IN.HEADER_H
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(height)
    if QG.PassMouse then QG.PassMouse(f) end
    threeSlice(f, "ARTWORK", 0, IN.HEADER, 0, 1, IN.HEADER_CAP, IN.HEADER_SHEET, IN.HEADER_CW)
    return f
end

-- Fading gold divider: a short raised metal rule whose ends fall off
-- to transparent, used inside a panel instead of a 1px hairline.
function QG:GoldDivider(parent, height)
    local IN = QG.INSET
    height = height or IN.DIVIDER_H
    local t = tex(parent, "ARTWORK", 1, IN.DIVIDER)
    if t.SetHeight then t:SetHeight(height) end
    return t
end

local function tip(self)
    if self.tip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); self.tip(GameTooltip); GameTooltip:Show() end
end
local function untip() GameTooltip:Hide() end

-- Raised 3D panel button from our own btn_* sheets (256x128: normal on
-- the top row, pressed on the bottom). Not the game's UI-Panel-Button
-- art — those sheets can be swapped for a later heavier set without a
-- code change (same cap 24, same v-coords). Gold GameFontNormal label.
-- Disabled look is dim gold, never grey. color picks black / blue /
-- purple / crimson (the rim stays gold; the glow and jewel fill change).
QG.BTN_V0, QG.BTN_V1 = 7 / 128, 38 / 128

function QG:LitaButton(parent, text, w, h, onClick, color, glyph, small)
    color = (color == "blue" or color == "purple" or color == "crimson") and color or "black"
    h = h or 22
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w or 100, h)
    local file = "btn_" .. color
    -- The painted face sits on rows 10..35 of each 48-row strip; the rest is
    -- soft shadow. Sample a tight band around the face so it fills the
    -- button height (beta.33: buttons read as thin bars with text spilling
    -- over the edges). Caps keep the art's aspect (24 x 31 texels).
    local capW = math.max(8, math.floor(h * 24 / 31 + 0.5))
    b.normal = threeSlice(b, "BACKGROUND", 0, file, QG.BTN_V0, QG.BTN_V1, 24, 256, capW)
    b.pushed = threeSlice(b, "BACKGROUND", 1, file, QG.BTN_V0 + 0.5, QG.BTN_V1 + 0.5, 24, 256, capW)
    showParts(b.pushed, false)
    b.off = threeSlice(b, "BACKGROUND", 2, "btn_black", QG.BTN_V0, QG.BTN_V1, 24, 256, capW)
    for i = 1, #b.off do
        if b.off[i].SetVertexColor then pcall(b.off[i].SetVertexColor, b.off[i], 0.62, 0.52, 0.34) end
    end
    showParts(b.off, false)
    if b.SetHighlightTexture then
        b:SetHighlightTexture(QG.MEDIA .. "btn_glow_" .. color)
        local hi = b.GetHighlightTexture and b:GetHighlightTexture()
        if hi then
            if hi.SetAllPoints then hi:SetAllPoints() end
            if hi.SetBlendMode then hi:SetBlendMode("ADD") end
            if hi.SetTexCoord then hi:SetTexCoord(0, 1, 12 / 64, 52 / 64) end
        end
        b.hl = hi
    end
    local GOLD = QG.COLORS.gold
    local GT = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
    -- Native-sized gold label (12 / 10), thin #000000 outline, no
    -- native-shadow emboss. Optically centred on the 3D face (FACE_Y)
    -- and shifted (1, -1) when pressed.
    local FACE_Y = 1
    local fs = QG.CreateFontString(b, "OVERLAY", (type(small) == "string" and small) or (small and "QGFontButtonSmall") or "QGLogButton")
    fs:SetTextColor(GT[1], GT[2], GT[3]); fs:SetWordWrap(false)
    if fs.SetMaxLines then pcall(fs.SetMaxLines, fs, 1) end
    if fs.SetJustifyV then pcall(fs.SetJustifyV, fs, "MIDDLE") end
    if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 1) end
    if fs.SetShadowOffset then fs:SetShadowOffset(1, -1) end
    b.label = fs
    function b:SetText(t) QG.SafeSetText(fs, t or "") end
    function b:GetText() return fs:GetText() end
    QG.SafeSetText(fs, text or "")
    local fx, fy = 0, FACE_Y
    fs:SetPoint("CENTER", fx, fy)
    b._capW = capW
    b._minW = w or 64
    if glyph then
        local gsz = math.floor(h * 0.46 + 0.5)
        local g = QG.SafeCreateTexture(b, nil, "OVERLAY")
        g:SetTexture(QG.MEDIA .. "glyphs")
        if glyph == "left" then g:SetTexCoord(0, 0.25, 0, 1) else g:SetTexCoord(0.25, 0.5, 0, 1) end
        g:SetSize(gsz, gsz)
        if g.SetVertexColor then g:SetVertexColor(GOLD[1], GOLD[2], GOLD[3]) end
        b.glyph = g
        local function place(dx, dy)
            g:ClearAllPoints()
            if (text or "") == "" then g:SetPoint("CENTER", dx, dy)
            elseif glyph == "left" then g:SetPoint("RIGHT", fs, "LEFT", -4, 0)
            else g:SetPoint("LEFT", fs, "RIGHT", 4, 0) end
        end
        b.placeGlyph = place
        place(0, 0)
        if (text or "") ~= "" then
            local shift = (gsz + 4) / 2
            fx = glyph == "left" and shift or -shift
            fs:ClearAllPoints(); fs:SetPoint("CENTER", fx, fy)
        end
    end
    local function fittedWidth()
        local sw = (fs.GetStringWidth and fs:GetStringWidth()) or 0
        if not sw or sw < 1 then
            local t = (fs.GetText and fs:GetText()) or (text or "")
            sw = #t * 6.5
        end
        local extra = 0
        if b.glyph and ((fs.GetText and fs:GetText()) or text or "") ~= "" then
            extra = (b.glyph:GetWidth() or 0) + 4
        end
        -- the outer ~40% of each cap is the rounded bevel; text may use the rest
        return math.max(b._minW or 56, math.floor(sw + 2 * math.ceil(capW * 0.6) + 10 + extra + 0.5))
    end
    function b:FitLabel(minW)
        if minW then self._minW = minW end
        local want = fittedWidth()
        self:SetWidth(want)
        return want
    end
    -- Grow to fit the label inside the bevel; never shrink a button
    -- the caller deliberately made wider.
    b:SetWidth(fittedWidth())
    if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end
    local function press(on)
        showParts(b.normal, not on); showParts(b.pushed, on)
        fs:ClearAllPoints(); fs:SetPoint("CENTER", fx + (on and 1 or 0), fy - (on and 1 or 0))
        if b.glyph and (text or "") == "" then b.placeGlyph(on and 1 or 0, on and -1 or 0) end
    end
    b:SetScript("OnMouseDown", function(self) if self:IsEnabled() then press(true) end end)
    b:SetScript("OnMouseUp", function(self) if self:IsEnabled() then press(false) end end)
    b:SetScript("OnHide", function(self) if self:IsEnabled() then press(false) end end)
    local function dim(on)
        showParts(b.normal, not on); showParts(b.pushed, false); showParts(b.off, on)
        if b.hl and b.hl.SetAlpha then b.hl:SetAlpha(on and 0 or 1) end
        if on then fs:SetTextColor(GT[1] * 0.6, GT[2] * 0.6, GT[3] * 0.6)
        else fs:SetTextColor(GT[1], GT[2], GT[3]) end
        if b.glyph then b.glyph:SetAlpha(on and 0.45 or 1) end
    end
    b:SetScript("OnDisable", function() dim(true) end)
    b:SetScript("OnEnable", function() dim(false) end)
    b:SetScript("OnEnter", tip)
    b:SetScript("OnLeave", untip)
    b:SetScript("OnClick", onClick)
    function b:SetActive(on)
        self.active = on
        if on then self:LockHighlight() else self:UnlockHighlight() end
    end
    return b
end

-- 2.0.3: the same LITA 3D button art painted onto a button we did not
-- create through LitaButton (the target card's SecureActionButtonTemplate
-- button). Only textures, a label and visual press/hover scripts: no
-- secure attributes are touched here. Call it out of combat, once. The
-- width is fixed from the widest label it will ever show, so a later
-- label change never resizes a protected frame.
function QG:PaintLitaButton(b, text, h, color, labels, small)
    if type(b) ~= "table" or b._qgLita then return b end
    b._qgLita = true
    color = (color == "blue" or color == "purple" or color == "crimson") and color or "black"
    h = h or 24
    local file = "btn_" .. color
    local capW = math.max(8, math.floor(h * 24 / 31 + 0.5))
    b.normal = threeSlice(b, "BACKGROUND", 0, file, QG.BTN_V0, QG.BTN_V1, 24, 256, capW)
    b.pushed = threeSlice(b, "BACKGROUND", 1, file, QG.BTN_V0 + 0.5, QG.BTN_V1 + 0.5, 24, 256, capW)
    showParts(b.pushed, false)
    if b.SetHighlightTexture then
        b:SetHighlightTexture(QG.MEDIA .. "btn_glow_" .. color)
        local hi = b.GetHighlightTexture and b:GetHighlightTexture()
        if hi then
            if hi.SetAllPoints then hi:SetAllPoints() end
            if hi.SetBlendMode then hi:SetBlendMode("ADD") end
            if hi.SetTexCoord then hi:SetTexCoord(0, 1, 12 / 64, 52 / 64) end
        end
        b.hl = hi
    end
    local GT = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
    local fs = QG.CreateFontString(b, "OVERLAY", (small and "QGFontButtonSmall") or "QGLogButton")
    fs:SetTextColor(GT[1], GT[2], GT[3]); fs:SetWordWrap(false)
    if fs.SetMaxLines then pcall(fs.SetMaxLines, fs, 1) end
    if fs.SetJustifyH then pcall(fs.SetJustifyH, fs, "CENTER") end
    if fs.SetJustifyV then pcall(fs.SetJustifyV, fs, "MIDDLE") end
    if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 1) end
    if fs.SetShadowOffset then fs:SetShadowOffset(1, -1) end
    fs:SetPoint("CENTER", 0, 1)
    b.label = fs
    b._capW = capW
    -- widest label decides the width, once
    local widest = 0
    for _, t in ipairs(labels or { text or "" }) do
        QG.SafeSetText(fs, t)
        local sw = (fs.GetStringWidth and fs:GetStringWidth()) or 0
        if not sw or sw < 1 then sw = #t * 6.5 end
        if sw > widest then widest = sw end
    end
    QG.SafeSetText(fs, text or "")
    local w = math.max(64, math.floor(widest + 2 * math.ceil(capW * 0.6) + 10 + 0.5))
    b:SetSize(w, h)
    b._qgFixedW = w
    local function press(on)
        showParts(b.normal, not on); showParts(b.pushed, on)
        fs:ClearAllPoints(); fs:SetPoint("CENTER", on and 1 or 0, on and 0 or 1)
    end
    local hook = b.HookScript or b.SetScript
    hook(b, "OnMouseDown", function() press(true) end)
    hook(b, "OnMouseUp", function() press(false) end)
    hook(b, "OnHide", function() press(false) end)
    return b
end

-- 2.0.3: fit one line of text into maxW by stepping its own font size
-- down (never the shared font object), so long names stay whole and crisp.
function QG.FitText(fs, maxW, minSize)
    if not fs or not fs.GetFont or not fs.SetFont then return end
    local file, size, flags = fs:GetFont()
    if not file then return end
    fs._qgBaseSize = fs._qgBaseSize or size or 12
    size = fs._qgBaseSize
    pcall(fs.SetFont, fs, file, size, flags)
    local sw = fs.GetStringWidth and fs:GetStringWidth() or 0
    minSize = minSize or 10
    while sw and maxW and sw > maxW and size > minSize do
        size = size - 0.5
        pcall(fs.SetFont, fs, file, size, flags)
        sw = fs:GetStringWidth() or 0
    end
    return size
end

-- 1.1.9: one width rule for every quest log text button (toolbar and zone headers):
-- label plus 13 units each side, never narrower than 64.
function QG.LogButtonWidth(b)
    -- Label plus the 3D cap on each end plus inner padding, so the
    -- text sits on the button face and never crowds the bevel.
    local w = (b.label and b.label.GetStringWidth and b.label:GetStringWidth()) or 50
    if not w or w < 1 then
        local t = (b.GetText and b:GetText()) or ""
        w = #t * 6.5
    end
    local cap = math.ceil(((b._capW) or 12) * 0.6)
    local pad = 6
    local extra = 0
    if b.glyph and b.glyph.GetWidth then
        extra = (b.glyph:GetWidth() or 0) + 4
    end
    return math.max(64, math.floor(w + 2 * cap + 2 * pad + extra + 0.5))
end

-- Sets a button state texture from a sheet region (Normal/Pushed/Highlight/Disabled/Checked).
local function stateTex(b, setter, getter, file, l, r, t, bt, add)
    if not b[setter] then return end
    b[setter](b, QG.MEDIA .. file)
    local x = b[getter] and b[getter](b)
    if x then
        x:SetTexCoord(l, r, t, bt)
        if x.SetAllPoints then x:SetAllPoints() end
        if add then x:SetBlendMode("ADD") end
    end
    return x
end
QG.StateTex = stateTex

local function stateBlizz(b, setter, getter, path, add)
    if not b[setter] then return end
    b[setter](b, path)
    local x = b[getter] and b[getter](b)
    if x then
        if x.SetTexCoord then x:SetTexCoord(0, 1, 0, 1) end
        if add and x.SetBlendMode then x:SetBlendMode("ADD") end
    end
    return x
end

-- Close control: our own 3D bronze medal with a gold X (close.tga,
-- 128x64, left normal, right pressed). The outer gem frame, crest
-- and rails stay unchanged. We do not use the secure UIPanelCloseButton
-- template, and we do not reskin the game's own windows.
function QG:LitaClose(parent, size, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size or 28, size or 28)
    stateTex(b, "SetNormalTexture", "GetNormalTexture", "close", 0, 0.5, 0, 1)
    stateTex(b, "SetPushedTexture", "GetPushedTexture", "close", 0.5, 1, 0, 1)
    stateTex(b, "SetHighlightTexture", "GetHighlightTexture", "glow_round", 0, 1, 0, 1, true)
    b:SetScript("OnClick", onClick)
    b.tip = function(tt) QG.SafeTooltipSetText(tt, CLOSE or "Close", 1, 1, 1) end
    b:SetScript("OnEnter", tip); b:SetScript("OnLeave", untip)
    return b
end

-- Help control: the matching 3D bronze medal with a gold question
-- mark (help.tga, 128x64, left normal, right pressed).
function QG:LitaHelp(parent, size, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size or 28, size or 28)
    stateTex(b, "SetNormalTexture", "GetNormalTexture", "help", 0, 0.5, 0, 1)
    stateTex(b, "SetPushedTexture", "GetPushedTexture", "help", 0.5, 1, 0, 1)
    stateTex(b, "SetHighlightTexture", "GetHighlightTexture", "glow_round", 0, 1, 0, 1, true)
    if onClick then b:SetScript("OnClick", onClick) end
    b.tip = function(tt)
        QG.SafeTooltipSetText(tt, HELP_LABEL or "Help", 1, 1, 1)
    end
    b:SetScript("OnEnter", tip); b:SetScript("OnLeave", untip)
    return b
end

-- Raised bronze tab plate (tab_plate.tga, 256x128: top selected,
-- bottom unselected, cap 28). Used by Browse (Search / This zone /
-- By faction). :SetActive toggles the two states.
function QG:LitaTab(parent, text, w, h, onClick, font)
    h = h or 26
    w = w or 100
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    local IN = QG.INSET
    local capW = math.max(10, math.floor(h / 2 + 0.5))
    b._tabOn  = threeSlice(b, "BACKGROUND", 1, IN.TAB or "tab_plate", 0, 0.5, IN.TAB_CAP or 28, 256, capW)
    b._tabOff = threeSlice(b, "BACKGROUND", 0, IN.TAB or "tab_plate", 0.5, 1, IN.TAB_CAP or 28, 256, capW)
    showParts(b._tabOn, false)
    local GT = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
    local GOLD = QG.COLORS.gold
    local FACE_Y = 1
    local fs = QG.CreateFontString(b, "OVERLAY", font or "QGSetButton")
    fs:SetWordWrap(false)
    if fs.SetMaxLines then pcall(fs.SetMaxLines, fs, 1) end
    if fs.SetJustifyV then pcall(fs.SetJustifyV, fs, "MIDDLE") end
    if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 1) end
    if fs.SetShadowOffset then fs:SetShadowOffset(1, -1) end
    fs:SetPoint("CENTER", 0, FACE_Y)
    b.label = fs
    b._capW = capW
    b._minW = w
    function b:SetText(s) QG.SafeSetText(fs, s or "") end
    function b:GetText() return fs:GetText() end
    QG.SafeSetText(fs, text or "")
    local function tabFitted()
        local sw = (fs.GetStringWidth and fs:GetStringWidth()) or 0
        if not sw or sw < 1 then
            local t = (fs.GetText and fs:GetText()) or (text or "")
            sw = #t * 6.5
        end
        return math.max(b._minW or 64, math.floor(sw + 2 * capW + 12 + 0.5))
    end
    function b:FitLabel(minW)
        if minW then self._minW = minW end
        local want = tabFitted()
        self:SetWidth(want)
        return want
    end
    b:SetWidth(tabFitted())
    function b:SetActive(on)
        self.active = on and true or false
        showParts(self._tabOn, self.active)
        showParts(self._tabOff, not self.active)
        if self.active then
            fs:SetTextColor(GT[1], GT[2], GT[3])
        else
            fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        end
    end
    b:SetActive(false)
    b:SetScript("OnEnter", function(self)
        fs:SetTextColor(GT[1], GT[2], GT[3])
        tip(self)
    end)
    b:SetScript("OnLeave", function(self)
        if self.active then
            fs:SetTextColor(GT[1], GT[2], GT[3])
        else
            fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        end
        untip()
    end)
    b:SetScript("OnClick", onClick)
    return b
end

-- Filter pill (pill.tga, 256x64: top unselected, bottom selected, cap 24).
-- A gold underline marks the selected pill; hover brightens the label.
function QG:LitaPill(parent, text, onClick, font)
    local b = CreateFrame("Button", nil, parent)
    local GT = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
    local GOLD = QG.COLORS.gold
    -- 10pt native-small, thin outline, width = text + 2*cap + 2*pad
    -- so four short pills fit the 310-wide list without crushing
    -- the label into the bevel.
    local FACE_Y = 1
    local fs = QG.CreateFontString(b, "OVERLAY", font or "QGLogButtonSmall")
    fs:SetWordWrap(false)
    if fs.SetMaxLines then pcall(fs.SetMaxLines, fs, 1) end
    if fs.SetJustifyV then pcall(fs.SetJustifyV, fs, "MIDDLE") end
    if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 1) end
    if fs.SetShadowOffset then fs:SetShadowOffset(1, -1) end
    QG.SafeSetText(fs, text or "")
    local IN = QG.INSET
    local capW = 13
    local PAD = 4
    local function pillWidth()
        local sw = (fs.GetStringWidth and fs:GetStringWidth()) or 0
        if not sw or sw < 1 then
            local t = (fs.GetText and fs:GetText()) or (text or "")
            sw = #t * 5.5
        end
        return math.max(48, math.floor(sw + 2 * capW + 2 * PAD + 0.5))
    end
    local w = pillWidth()
    b:SetSize(w, 26)
    fs:SetPoint("CENTER", 0, FACE_Y)
    b.label = fs
    b._capW = capW
    b._fittedW = w
    b._pillOff = threeSlice(b, "BACKGROUND", 0, IN.PILL or "pill", 0, 0.5, IN.PILL_CAP or 24, 256, capW)
    b._pillOn  = threeSlice(b, "BACKGROUND", 1, IN.PILL or "pill", 0.5, 1, IN.PILL_CAP or 24, 256, capW)
    showParts(b._pillOn, false)
    -- 2.0.0-beta.32: the active-tab underline is the gilt divider art
    -- (bevelled, with a soft end fade), not a flat 2px colour bar.
    local rule = tex(b, "ARTWORK", 2, (IN and IN.DIVIDER) or "gold_divider")
    rule:SetHeight(4)
    rule:SetPoint("BOTTOMLEFT", 4, 2)
    rule:SetPoint("BOTTOMRIGHT", -4, 2)
    rule:Hide()
    b.rule = rule
    local function restyle(self)
        local on = self._selected and true or false
        local hov = self._hover and true or false
        showParts(self._pillOff, not on)
        showParts(self._pillOn, on)
        if on or hov then
            fs:SetTextColor(GT[1], GT[2], GT[3])
        else
            fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        end
        if self.rule then
            if on then self.rule:Show() else self.rule:Hide() end
        end
    end
    function b:SetSelected(on)
        self._selected = on and true or false
        restyle(self)
    end
    function b:SetActive(on) self:SetSelected(on) end
    function b:SetText(s)
        QG.SafeSetText(fs, s or "")
        local nw = pillWidth()
        self._fittedW = nw
        if self.SetWidth then self:SetWidth(nw) end
    end
    function b:FittedWidth()
        return self._fittedW or pillWidth()
    end
    b:SetScript("OnEnter", function(self) self._hover = true; restyle(self); tip(self) end)
    b:SetScript("OnLeave", function(self) self._hover = false; restyle(self); untip() end)
    b:SetScript("OnClick", onClick)
    b:SetSelected(false)
    return b
end

-- Fold +/- from our 3D toggle sheet (128x64: minus / plus, normal and
-- pressed). :SetFolded(true) shows the plus.
function QG:LitaToggle(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size or 16, size or 16)
    function b:SetFolded(folded)
        -- Top row (v 0-0.5): minus N, plus N, minus P, plus P.
        local ln = folded and 0.25 or 0
        local lp = folded and 0.75 or 0.50
        stateTex(self, "SetNormalTexture", "GetNormalTexture", "toggle", ln, ln + 0.25, 0, 0.5)
        stateTex(self, "SetPushedTexture", "GetPushedTexture", "toggle", lp, lp + 0.25, 0, 0.5)
    end
    b:SetFolded(false)
    return b
end

-- Recessed 3D checkbox from our check sheet (128x32: up, pushed,
-- checked, highlight). Same control our Settings rows use.
function QG:LitaCheck(parent, size)
    local c = CreateFrame("CheckButton", nil, parent)
    c:SetSize(size or 22, size or 22)
    stateTex(c, "SetNormalTexture", "GetNormalTexture", "check", 0, 0.25, 0, 1)
    stateTex(c, "SetPushedTexture", "GetPushedTexture", "check", 0.25, 0.50, 0, 1)
    stateTex(c, "SetCheckedTexture", "GetCheckedTexture", "check", 0.50, 0.75, 0, 1)
    stateTex(c, "SetHighlightTexture", "GetHighlightTexture", "check", 0.75, 1, 0, 1, true)
    return c
end

-- 3D scrollbar: carved track, raised thumb with a gem, raised arrow
-- plates from our own sheets. Only runs on scroll frames we created;
-- we never replace the game's own windows' scrollbars.
function QG:LitaScrollBar(sf)
    if not sf then return end
    local name = sf.GetName and sf:GetName()
    local bar = sf.ScrollBar or (name and _G[name .. "ScrollBar"])
    if not bar then return end
    local bname = bar.GetName and bar:GetName()
    local thumb = (bar.GetThumbTexture and bar:GetThumbTexture()) or bar.ThumbTexture
    if thumb and thumb.SetTexture then
        pcall(thumb.SetTexture, thumb, QG.MEDIA .. "sb_thumb")
        if thumb.SetTexCoord then pcall(thumb.SetTexCoord, thumb, 0, 1, 0, 1) end
        if thumb.SetVertexColor then pcall(thumb.SetVertexColor, thumb, 1, 1, 1, 1) end
    end
    if not bar._qgTrack then
        local tr = QG.SafeCreateTexture(bar, nil, "BACKGROUND", nil, 0)
        tr:SetTexture(QG.MEDIA .. "sb_track")
        -- Sit between the up and down buttons (each is typically 16-18).
        tr:SetPoint("TOPLEFT", 0, -16)
        tr:SetPoint("BOTTOMRIGHT", 0, 16)
        bar._qgTrack = tr
    end
    local function skinArrow(btn, isUp)
        if not btn then return end
        -- scroll.tga 128x64, 32x32 cells:
        -- top: up N, down N, up P, down P; bottom: up D, down D.
        local n1 = isUp and 0 or 0.25
        local p1 = isUp and 0.50 or 0.75
        local d1 = isUp and 0 or 0.25
        stateTex(btn, "SetNormalTexture", "GetNormalTexture", "scroll", n1, n1 + 0.25, 0, 0.50)
        stateTex(btn, "SetPushedTexture", "GetPushedTexture", "scroll", p1, p1 + 0.25, 0, 0.50)
        stateTex(btn, "SetDisabledTexture", "GetDisabledTexture", "scroll", d1, d1 + 0.25, 0.50, 1)
        if btn.SetHighlightTexture then
            btn:SetHighlightTexture(QG.MEDIA .. "btn_glow_black")
            local hi = btn.GetHighlightTexture and btn:GetHighlightTexture()
            if hi then
                if hi.SetBlendMode then hi:SetBlendMode("ADD") end
                if hi.SetAllPoints then hi:SetAllPoints() end
                if hi.SetTexCoord then hi:SetTexCoord(0, 1, 12 / 64, 52 / 64) end
            end
        end
    end
    local up = bar.ScrollUpButton or (bname and _G[bname .. "ScrollUpButton"])
    local down = bar.ScrollDownButton or (bname and _G[bname .. "ScrollDownButton"])
    skinArrow(up, true)
    skinArrow(down, false)
    return bar, up, down
end

-- Carved-in 3D input well from our input sheet (256x64, cap 20, v 0-40/64).
-- Hides the stock InputBox / SearchBox three-slice on *our* edit boxes
-- only; we never reskin a native window. Prompt and search icon are gold;
-- body text is white.
function QG:LitaInputSkin(eb, padX, padY)
    if not eb then return end
    if eb._qgInput then return eb end
    eb._qgInput = true
    local function hideSlice(tex)
        if not tex then return end
        if tex.SetAlpha then tex:SetAlpha(0) end
        if tex.Hide then tex:Hide() end
    end
    for _, k in ipairs({ "Left", "Right", "Middle", "Mid" }) do
        hideSlice(eb[k])
        local n = eb.GetName and eb:GetName()
        if n and _G[n .. k] then hideSlice(_G[n .. k]) end
    end
    local holder = CreateFrame("Frame", nil, eb)
    holder:SetPoint("TOPLEFT", -(padX or 6), padY or 5)
    holder:SetPoint("BOTTOMRIGHT", padX or 4, -(padY or 5))
    if holder.SetFrameLevel and eb.GetFrameLevel then
        pcall(holder.SetFrameLevel, holder, math.max(0, (eb:GetFrameLevel() or 1) - 1))
    end
    if QG.PassMouse then QG.PassMouse(holder) end
    local h = (eb.GetHeight and eb:GetHeight()) or 22
    h = h + 2 * (padY or 5)
    threeSlice(holder, "BACKGROUND", 0, "input", 0, 40 / 64, 20, 256, math.max(8, h / 2))
    eb._qgInputHolder = holder
    if eb.SetTextColor then pcall(eb.SetTextColor, eb, 1, 1, 1) end
    local icon = eb.searchIcon or eb.SearchIcon
    if icon and icon.SetVertexColor then
        icon:SetVertexColor(QG.COLORS.gold[1], QG.COLORS.gold[2], QG.COLORS.gold[3])
    end
    if eb.Instructions and eb.Instructions.SetTextColor then
        eb.Instructions:SetTextColor(QG.COLORS.gold[1], QG.COLORS.gold[2], QG.COLORS.gold[3])
    end
    return holder
end
