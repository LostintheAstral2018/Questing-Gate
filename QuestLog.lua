-- Questing Gate - Quest log window ("LITA x Blizzard", approved v2 mockups).
-- The LITA frame (black marble, gold rails, jewel corners, medallion, plaque) with
-- the game's own control shapes rebuilt in gold and black (media\btn_*, check,
-- toggle, close, scroll, input). Map on the left, quest list / details on the
-- right. No tabs: click a quest for its details, Back (or right-click / Escape)
-- returns to the list. The stock Map & Quest Log is left untouched.
local _, QG = ...

local GOLD, SILVER = QG.COLORS.gold, QG.COLORS.silver
local GOLD_TEXT = QG.COLORS.goldText or { 1.00, 0.82, 0.00 }
local ICE = QG.COLORS.trivial or { 0.82, 0.90, 1.00 }
local RUBY = QG.COLORS.ruby or { 0.75, 0.10, 0.16 }
local DONE_GREEN = { 0.40, 0.88, 0.40 }
-- 2.0.0-beta.31: the list is wide enough for a full "Search quests"
-- placeholder, a complete filter-pill row, and un-truncated zone
-- names. The map keeps its 900 art width; the window grows a little
-- (1412 x 799 plus the crest) and still fits 1920x1080 and 2560x1440
-- at default UI scale. Collapsing the list still gives that width
-- to the map. The map toolbar is a hair taller than the list tools
-- so Zoom Out / My Zone / Map marks are not tight.
local MAP_W_OPEN = 900                       -- map art width (standard 1002 x 668 aspect)
local LIST_W_OPEN = 440                      -- 2.0.0-beta.31: was 310; search/pills/names were clipped
local MAP_W, LIST_W = MAP_W_OPEN, LIST_W_OPEN
local MAP_H = math.floor(MAP_W_OPEN * 668 / 1002)
local MARGIN, GAP = 26, 14                   -- inside the gold rails
local TOP_BAR = 104                          -- below the medallion and the "Quest Log" plaque
local TOOL_H = 24                            -- 1.1.9: native-size buttons (UIPanelButton 22 + gold rim)
local MAP_TOOL_H = 28                        -- 2.0.0-beta.31: roomier map toolbar
local MAP_TOP = TOP_BAR + MAP_TOOL_H + 12    -- toolbar row, then the map
local FOOTER = 24                            -- Hide list / help line under the map
local W = MARGIN + (MAP_W_OPEN + 6) + GAP + LIST_W_OPEN + MARGIN
local H = MAP_TOP + (MAP_H + 6) + FOOTER + MARGIN
local ATLAS_H, ATLAS_FOLDED_H = 168, 44
local GUTTER, OBJ_INDENT = 28, 36          -- 2.0.0-beta.30: 20px frameless icons, centred on the title
local ICON, CHECK_SZ, FOLD_SZ = 20, 16, 16
local TITLE_GAP = 6                          -- 2.0.0-beta.31: air after the title before objectives
local OBJ_GAP = 5                            -- between objective / "Ready" lines
local QUEST_GAP = 14                         -- between quests
local TRACK_ALL_SZ = 22                      -- frameless header "track all" check
local HBTN_H = TOOL_H
local BAND_H = 28                            -- zone name + frameless track-all icon
local win, list, details, listPool, detPool
local buildReady = false
local current, availableGroup = nil, nil
local helpQuest
local mapInset, listInset, applyLayout

local function U() return QG.QU end
local function charDB()
    QuestingGateCharDB.log = QuestingGateCharDB.log or {}
    local d = QuestingGateCharDB.log
    d.folded = d.folded or {}
    d.filters = d.filters or {}
    d.sort = d.sort or "zone"
    return d
end

local function listIsCollapsed()
    local d = QuestingGateCharDB and QuestingGateCharDB.log
    return d and d.listCollapsed and true or false
end

local function isGray(level)
    if not level or level <= 0 then return false end
    local green = GetQuestGreenRange and GetQuestGreenRange() or 8
    return (QG.SV(UnitLevel("player")) - level) > green
end

local DUNGEON_TAGS = { [81] = true, [62] = true, [88] = true, [89] = true }
local function isDungeon(questID)
    local ok, ti = pcall(C_QuestLog and C_QuestLog.GetQuestTagInfo, questID)
    return ok and ti and DUNGEON_TAGS[ti.tagID] or false
end

local function isTracked(questID)
    return C_QuestLog and C_QuestLog.GetQuestWatchType and C_QuestLog.GetQuestWatchType(questID) ~= nil
end
local function setTracked(questID, on)
    if on then pcall(C_QuestLog and C_QuestLog.AddQuestWatch, questID)
    else pcall(C_QuestLog and C_QuestLog.RemoveQuestWatch, questID) end
end

local function goldText(fs) fs:SetTextColor(GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3]) end
local function silverText(fs) fs:SetTextColor(SILVER[1], SILVER[2], SILVER[3]) end

-- Pools of fontstrings, textures and buttons on a scroll child.
local function makePool(host, onButton)
    local p = { fs = {}, tex = {}, btn = {}, hdr = {}, chain = {}, n = { fs = 0, tex = 0, btn = 0, hdr = 0, chain = 0 } }
    function p:begin()
        self.n.fs, self.n.tex, self.n.btn, self.n.hdr, self.n.chain = 0, 0, 0, 0, 0
        self.rows, self.cur = {}, nil
    end
    -- 1.1.8 rows: everything drawn between rowBegin/rowEnd is one row (a header or a quest);
    -- the list shows a row only when it fits completely in view, so nothing is ever half-cut.
    function p:rowBegin(top) self.cur = { top = top, els = {} }; table.insert(self.rows, self.cur) end
    function p:rowEnd(bottom) if self.cur then self.cur.bottom = bottom end; self.cur = nil end
    function p:own(e) if self.cur then table.insert(self.cur.els, e) end; return e end
    function p:FS(font, parent)
        self.n.fs = self.n.fs + 1
        local f = self.fs[self.n.fs]
        -- 2.0.0-beta.29: titles over a header plaque must be parented
        -- to the plaque frame on OVERLAY, or the child plaque paints
        -- over a FontString that lives on the parent (GG's bug).
        local owner = parent or host
        if not f then f = QG.CreateFontString(owner, "OVERLAY", font); self.fs[self.n.fs] = f end
        if f.SetParent then pcall(f.SetParent, f, owner) end
        if QG.SafeSetDrawLayer then QG.SafeSetDrawLayer(f, "OVERLAY", 7) end
        if font and _G[font] and QG.FontHasFace and QG.FontHasFace(_G[font]) then
            f:SetFontObject(font)
            if QG.EnsureFont then QG.EnsureFont(f, font) end
        end
        QG.EnsureFont(f, font)
        f:ClearAllPoints(); QG.SafeSetText(f, ""); f:SetTextColor(1, 1, 1, 1)
        f:SetJustifyH("LEFT"); f:SetJustifyV("TOP"); f:SetWordWrap(true); f:SetWidth(0); f:SetAlpha(1)
        if f.SetMaxLines then f:SetMaxLines(0) end
        f:Show()
        return self:own(f)
    end
    function p:TEX(w, h)
        self.n.tex = self.n.tex + 1
        local t = self.tex[self.n.tex]
        if not t then t = QG.SafeCreateTexture(host, nil, "OVERLAY"); self.tex[self.n.tex] = t end
        -- Forever rejects SetTexture(nil). Clear with a transparent color; the next real SetTexture replaces it.
        if QG.SafeSetColorTexture then QG.SafeSetColorTexture(t, 0, 0, 0, 0) elseif t.SetColorTexture then t:SetColorTexture(0, 0, 0, 0) end; t:SetTexCoord(0, 1, 0, 1); t:SetVertexColor(1, 1, 1, 1); t:SetAlpha(1)
        QG.SafeSetDrawLayer(t, "OVERLAY", 0); t:SetBlendMode("BLEND")
        t:SetSize(w, h or w); t:ClearAllPoints(); t:Show()
        return self:own(t)
    end
    function p:BTN()
        self.n.btn = self.n.btn + 1
        local b = self.btn[self.n.btn]
        if not b then
            b = CreateFrame("Button", nil, host)
            b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            local hl = QG.SafeCreateTexture(b, nil, "HIGHLIGHT")
            hl:SetAllPoints(); QG.NativeHighlight(hl, 0.55)
            b:SetScript("OnClick", onButton)
            b:SetScript("OnEnter", function(self) if self.tip then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); self.tip(GameTooltip); GameTooltip:Show() end end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            self.btn[self.n.btn] = b
        end
        b.kind, b.questID, b.zone, b.tip, b.data = nil, nil, nil, nil, nil
        b:ClearAllPoints(); b:SetFrameLevel(host:GetFrameLevel() + 2); b:Show()
        return self:own(b)
    end
    function p:HDR(w, h)
        self.n.hdr = self.n.hdr + 1
        local f = self.hdr[self.n.hdr]
        if not f then
            f = QG:HeaderStrip(host, h or (QG.INSET and QG.INSET.HEADER_H) or 26)
            self.hdr[self.n.hdr] = f
        end
        f:SetHeight(h or (QG.INSET and QG.INSET.HEADER_H) or 26)
        if w then f:SetWidth(w) end
        f:ClearAllPoints()
        f:Show()
        return self:own(f)
    end
    function p:detailButton(label, action)
        self.n.chain = self.n.chain + 1
        local b = self.chain[self.n.chain]
        if not b then
            b = QG:LitaButton(host, label, 140, 25, function(self)
                if self.action then self.action() end
            end, "purple")
            self.chain[self.n.chain] = b
        end
        b.action = action
        b:SetText(label)
        b:ClearAllPoints()
        b:Show()
        return self:own(b)
    end
    function p:finish()
        for k, items in pairs({ fs = self.fs, tex = self.tex, btn = self.btn, hdr = self.hdr, chain = self.chain }) do
            for i = self.n[k] + 1, #items do
                local e = items[i]; e:Hide(); e:ClearAllPoints()
                if e.SetParent then pcall(e.SetParent, e, host) end
                if e.SetText then QG.SafeSetText(e, "") end
            end
        end
    end
    return p
end

local function gather()
    local quests, header = {}, ""
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        -- GetNumQuestLogEntries returns (numEntries, numQuests). Passing
        -- both into tonumber(s, base) makes the count nil. Take the first
        -- return only, then coerce.
        local n = C_QuestLog.GetNumQuestLogEntries() or 0
        n = tonumber(n) or 0
        for i = 1, n do
            local info = QG.QuestLogInfo(i)
            if info then
                if info.isHeader then header = info.title or ""
                elseif info.questID and not info.isHidden then
                    info.logIndex, info.zone = i, header
                    table.insert(quests, info)
                end
            end
        end
        if #quests > 0 then return quests end
        -- Forever may expose C_QuestLog with a count but a GetInfo that
        -- returns nothing. Fall through so the list is never blank when
        -- the classic title API (which the tracker already uses in places)
        -- can still see quests.
    end
    local n = (GetNumQuestLogEntries and GetNumQuestLogEntries()) or 0
    n = tonumber(n) or 0
    for i = 1, n do
        if GetQuestLogTitle then
            local ok, title, level, _, isHeader, _, isComplete, _, questID = pcall(GetQuestLogTitle, i)
            if ok and title then
                if isHeader then
                    header = title
                elseif questID then
                    table.insert(quests, {
                        title = title, level = level, questID = questID,
                        isHeader = false, isComplete = isComplete,
                        logIndex = i, zone = header,
                    })
                end
            end
        end
    end
    return quests
end

local function matches(info, search, filters)
    local id = info.questID
    local complete = QG.QuestIsComplete(id)
    local any, ok = false, false
    if filters.ready then any = true; ok = ok or complete end
    if filters.progress then any = true; ok = ok or not complete end
    if filters.dungeon then any = true; ok = ok or isDungeon(id) end
    if filters.gray then any = true; ok = ok or isGray(info.level) end
    if any and not ok then return false end
    if search ~= "" then
        local hay = strlower((info.title or "") .. " " .. (info.zone or ""))
        for _, o in ipairs((QG.QuestObjectives and QG.QuestObjectives(id)) or {}) do hay = hay .. " " .. strlower(o.text or "") end
        if not hay:find(search, 1, true) then return false end
    end
    return true
end

local function distance(id)
    if not (C_QuestLog and C_QuestLog.GetDistanceSqToQuest) then return math.huge end
    local ok, d = pcall(C_QuestLog and C_QuestLog.GetDistanceSqToQuest, id)
    return (ok and d) or math.huge
end

-- Picks the best choice reward for this character's class and talent
-- tree (Forever / Classic has trees, not always a "spec" API). Usable
-- gear of your armour type and preferred stats first, then a usable
-- weapon, then the highest sell value. Returns 1-based index and a
-- short reason, or nil when there is nothing to pick.
local function plainV(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) then return nil end
    return v
end

-- 2.0.8: the class / talent-tree stat weights and armour type, shared by the
-- reward picker and auto-equip (one source, so both agree on "an upgrade").
function QG.GearProfile()
    local class
    if UnitClass then
        local ok, _, token = QG.SV(pcall(UnitClass, "player"))
        if ok then class = token end
    end
    class = class or "WARRIOR"
    local level = (UnitLevel and QG.SV(UnitLevel("player"))) or 1

    local ARMOR_FOR = {
        WARRIOR = function(l) return l >= 40 and 4 or 3 end,
        PALADIN = function(l) return l >= 40 and 4 or 3 end,
        DEATHKNIGHT = function() return 4 end,
        HUNTER = function(l) return l >= 40 and 3 or 2 end,
        SHAMAN = function(l) return l >= 40 and 3 or 2 end,
        EVOKER = function() return 3 end,
        ROGUE = function() return 2 end, DRUID = function() return 2 end,
        MONK = function() return 2 end, DEMONHUNTER = function() return 2 end,
        PRIEST = function() return 1 end, MAGE = function() return 1 end,
        WARLOCK = function() return 1 end,
    }
    local wantArmor = ARMOR_FOR[class] and ARMOR_FOR[class](level) or nil

    -- Talent-tree hint: the tree with the most points, or "generic".
    local tree = "generic"
    if GetNumTalentTabs and GetTalentTabInfo then
        local n = GetNumTalentTabs() or 0
        local bestP, bestN = -1, ""
        for i = 1, n do
            local ok, name, icon, points = pcall(GetTalentTabInfo, i)
            if ok then
                -- Some clients return (name, icon, points); others
                -- (id, name, desc, icon, points). Prefer a numeric points.
                local pts = tonumber(points)
                local nm = name
                if not pts and type(icon) == "number" and type(name) == "string" then
                    pts = icon
                end
                if type(name) == "number" and type(icon) == "string" then
                    nm = icon
                    pts = tonumber(points) or tonumber(select(5, GetTalentTabInfo(i))) or 0
                end
                pts = tonumber(pts) or 0
                if pts > bestP then bestP, bestN = pts, tostring(nm or "") end
            end
        end
        if bestP > 0 then
            local low = (QG.SafeLower and QG.SafeLower(bestN)) or (type(bestN) == "string" and bestN:lower()) or ""
            if low ~= "" then tree = low end
        end
    elseif GetSpecialization and GetSpecializationInfo then
        local ok, spec = pcall(GetSpecialization)
        if ok and spec then
            local ok2, _, name, _, _, role = pcall(GetSpecializationInfo, spec)
            if ok2 and name and not (QG.IsSecret and QG.IsSecret(name)) then tree = (QG.SafeLower and QG.SafeLower(name)) or tostring(name):lower()
            elseif ok2 and role and not (QG.IsSecret and QG.IsSecret(role)) then tree = (QG.SafeLower and QG.SafeLower(role)) or tostring(role):lower() end
        end
    end

    local function weights()
        -- higher is better. "generic" uses the class default.
        local W = {
            ITEM_MOD_STRENGTH_SHORT = 0, ITEM_MOD_AGILITY_SHORT = 0,
            ITEM_MOD_INTELLECT_SHORT = 0, ITEM_MOD_SPIRIT_SHORT = 0,
            ITEM_MOD_STAMINA_SHORT = 0.4, ITEM_MOD_ATTACK_POWER_SHORT = 0,
            ITEM_MOD_SPELL_POWER_SHORT = 0, ITEM_MOD_SP_SHORT = 0,
        }
        local function assignWeights(str, agi, int, spi, stam, ap, sp)
            W.ITEM_MOD_STRENGTH_SHORT = str or 0
            W.ITEM_MOD_AGILITY_SHORT = agi or 0
            W.ITEM_MOD_INTELLECT_SHORT = int or 0
            W.ITEM_MOD_SPIRIT_SHORT = spi or 0
            W.ITEM_MOD_STAMINA_SHORT = stam or 0.4
            W.ITEM_MOD_ATTACK_POWER_SHORT = ap or 0
            W.ITEM_MOD_SPELL_POWER_SHORT = sp or 0
        end
        if class == "WARRIOR" then
            if tree:find("protect") or tree:find("prot") then assignWeights(2.2, 0.2, 0, 0, 2.0, 0.4, 0)
            else assignWeights(2.5, 0.4, 0, 0, 0.8, 1.2, 0) end
        elseif class == "PALADIN" then
            if tree:find("holy") then assignWeights(0.2, 0, 2.5, 1.2, 0.8, 0, 1.5)
            elseif tree:find("protect") or tree:find("prot") then assignWeights(2.0, 0.2, 0.3, 0, 2.0, 0.3, 0)
            else assignWeights(2.5, 0.3, 0.2, 0, 0.8, 1.0, 0) end
        elseif class == "HUNTER" then assignWeights(0.3, 2.5, 0, 0, 0.6, 1.2, 0)
        elseif class == "ROGUE" then assignWeights(0.4, 2.5, 0, 0, 0.6, 1.2, 0)
        elseif class == "PRIEST" then assignWeights(0, 0, 2.5, 1.5, 0.7, 0, 1.6)
        elseif class == "SHAMAN" then
            if tree:find("enhanc") then assignWeights(1.4, 2.0, 0.3, 0.3, 0.7, 1.0, 0)
            else assignWeights(0.2, 0.2, 2.5, 1.2, 0.7, 0, 1.6) end
        elseif class == "MAGE" or class == "WARLOCK" then assignWeights(0, 0, 2.5, 1.0, 0.6, 0, 1.6)
        elseif class == "DRUID" then
            if tree:find("feral") or tree:find("combat") or tree:find("cat") or tree:find("bear") then
                assignWeights(0.8, 2.2, 0.2, 0.2, 1.0, 1.0, 0)
            else assignWeights(0.2, 0.2, 2.5, 1.4, 0.7, 0, 1.6) end
        elseif class == "DEATHKNIGHT" then assignWeights(2.5, 0.3, 0, 0, 1.0, 1.0, 0)
        elseif class == "MONK" then
            if tree:find("mist") or tree:find("wise") then assignWeights(0.2, 0.4, 2.2, 1.2, 0.7, 0, 1.4)
            else assignWeights(0.6, 2.2, 0.2, 0.2, 0.8, 1.0, 0) end
        else
            assignWeights(1.0, 1.0, 1.0, 0.6, 0.7, 0.5, 0.5)
        end
        return W
    end
    local W = weights()
    return { W = W, wantArmor = wantArmor, class = class, tree = tree, level = level }
end

function QG.GearStatScore(stats, W)
    W = W or QG.GearProfile().W
    local t = 0
    if type(stats) ~= "table" then return 0 end
    for k, v in pairs(stats) do
        local w = W[k]
        if w and type(v) == "number" then t = t + w * v end
    end
    return t
end

function QG:BestRewardChoice(choices)
    if type(choices) ~= "table" or #choices == 0 then return nil, nil end
    if #choices == 1 then return 1, "only choice" end
    local G = QG.GearProfile()
    local W, wantArmor = G.W, G.wantArmor
    local informationReady = true

    local function itemInfo(c)
        local sell, classID, subID, equipLoc, link = 0, nil, nil, nil, c.link
        local id = c.itemID
        local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        if fn and (id or link) then
            local ok, name, ilink, q, ilvl, minL, typ, sub, stack, loc, tex, price, cid, sid = pcall(fn, id or link)
            if ok then
                sell = tonumber(plainV(price)) or 0
                classID, subID, equipLoc = plainV(cid), plainV(sid), plainV(loc)
                link = link or plainV(ilink)
                c._known = (name ~= nil)
                c._ilvl = tonumber(plainV(ilvl))
            end
        end
        local stats
        local sfn = (C_Item and C_Item.GetItemStats) or GetItemStats
        if sfn and (link or id) then
            local ok, s = pcall(sfn, link or ("item:" .. tostring(id)))
            if ok and type(s) == "table" then stats = s end
        end
        if not c._known or (equipLoc and equipLoc ~= "" and type(stats) ~= "table") then informationReady = false end
        return sell, classID, subID, equipLoc, stats
    end

    local function statScore(stats)
        local t = 0
        if type(stats) ~= "table" then return 0 end
        for k, v in pairs(stats) do
            local w = W[k]
            if w and type(v) == "number" then t = t + w * v end
        end
        return t
    end

    -- 2.0.1: is a choice an upgrade over what you wear? true / false, or
    -- nil when we cannot tell (no equipment API, item not cached yet).
    local invLink = rawget(_G, "GetInventoryItemLink")
    local function equipped(slot)
        local ok, l = pcall(invLink, "player", slot)
        if not ok then informationReady = false; return nil end
        l = plainV(l)
        if not l then return false end            -- empty slot
        local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        local sfn = (C_Item and C_Item.GetItemStats) or GetItemStats
        local ilvl, st
        if fn then local ok2, nm, _, _, lv = pcall(fn, l); if ok2 and nm then ilvl = tonumber(plainV(lv)) or 0 end end
        if sfn then local ok3, t = pcall(sfn, l); if ok3 and type(t) == "table" then st = t end end
        if ilvl == nil or type(st) ~= "table" then informationReady = false; return nil end -- not cached: unknown
        return { ilvl = ilvl, score = statScore(st) }
    end
    local function upgradeFor(c, equipLoc, stats)
        if not c.isUsable then return false end
        local slotsFor = QG.REWARD_SLOTS[equipLoc or ""]
        if not slotsFor then return false end      -- not gear you wear
        if not invLink or not c._known then return nil end
        local mine, myLvl = statScore(stats), c._ilvl or 0
        local anyUnknown = false
        for _, slot in ipairs(slotsFor) do
            local e = equipped(slot)
            if e == false then return true end      -- empty slot: anything helps
            if e == nil then anyUnknown = true
            elseif (mine > 0 or e.score > 0) and mine > e.score then return true
            elseif mine == 0 and e.score == 0 and myLvl > e.ilvl then return true end
        end
        if anyUnknown then return nil end
        return false
    end

    local best, bestScore, reason = nil, -1, nil
    local anyUpgrade, anyUnknown = false, not invLink
    if not invLink then informationReady = false end
    local sells = {}
    for i, c in ipairs(choices) do
        local sell, classID, subID, equipLoc, stats = itemInfo(c)
        sells[i] = sell * (c.numItems or 1)
        local up = upgradeFor(c, equipLoc, stats)
        if up == nil then anyUnknown = true elseif up then anyUpgrade = true end
        local score, why = sell * (c.numItems or 1), "highest sell value"
        if c.isUsable then
            score = score + 1e9
            why = "a usable item"
            if classID == 4 then -- armour
                if subID == wantArmor or equipLoc == "INVTYPE_CLOAK" or subID == 0 then
                    score = score + 2e9
                    why = "your armor type"
                end
            elseif classID == 2 then -- weapon
                score = score + 1.5e9
                why = "a weapon you can use"
            end
            if type(stats) == "table" then
                local statScore = 0
                for k, v in pairs(stats) do
                    local w = W[k]
                    if w and type(v) == "number" then statScore = statScore + w * v end
                end
                if statScore > 0 then
                    score = score + statScore * 1e4
                    if why == "your armor type" or why == "a weapon you can use" then
                        why = why .. ", with stats for you"
                    else
                        why = "stats for your class"
                    end
                end
            end
        end
        if up then
            score = score + 4e9
            why = "an upgrade (" .. why .. ")"
        end
        if score > bestScore then best, bestScore, reason = i, score, why end
    end
    -- 2.0.1: nothing here is an upgrade (and we know that for sure):
    -- suggest the reward that sells to a vendor for the most gold.
    if not anyUpgrade and not anyUnknown and QG:Get("rewardSellFallback") then
        local si, sv = nil, 0
        for i = 1, #choices do
            if (sells[i] or 0) > sv then si, sv = i, sells[i] end
        end
        if si then
            local coins = (QG.Town and QG.Town.Coins and QG.Town.Coins(sv)) or (tostring(sv) .. "c")
            return si, "none is an upgrade, so the one that sells for the most (" .. coins .. ")", "sell", informationReady
        end
    end
    return best, reason, best and "best" or nil, informationReady
end

-- 2.0.1: where each kind of gear is worn (inventory slot ids).
QG.REWARD_SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 },
    INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 },
    INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
    INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16 }, INVTYPE_2HWEAPON = { 16 },
    INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 },
    INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 },
    INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}

local function rewardData(questID, logIndex)
    local r = { choices = {}, fixed = {}, xp = 0, money = 0 }
    pcall(C_QuestLog and C_QuestLog.SetSelectedQuest, questID)
    local nC = GetNumQuestLogChoices and select(2, pcall(GetNumQuestLogChoices, questID, true)) or 0
    for i = 1, (tonumber(nC) or 0) do
        local ok, name, tex, num, quality, usable, itemID = pcall(GetQuestLogChoiceInfo, i)
        if ok and name then table.insert(r.choices, { i = i, name = name, texture = tex, numItems = num, quality = quality, isUsable = usable, itemID = itemID, kind = "choice" }) end
    end
    local nR = GetNumQuestLogRewards and select(2, pcall(GetNumQuestLogRewards, questID)) or 0
    for i = 1, (tonumber(nR) or 0) do
        local ok, name, tex, num, quality, usable, itemID = pcall(GetQuestLogRewardInfo, i, questID)
        if ok and name then table.insert(r.fixed, { i = i, name = name, texture = tex, numItems = num, quality = quality, isUsable = usable, itemID = itemID, kind = "reward" }) end
    end
    if GetQuestLogRewardXP then
        -- beta.34: a secret XP value is treated as unknown (0), never compared
        local ok, v = pcall(GetQuestLogRewardXP, questID)
        r.xp = (ok and not (QG.IsSecret and QG.IsSecret(v)) and tonumber(v)) or 0
    end
    if QG.QuestXP and QG.QuestXP.Note then QG.QuestXP.Note(questID, r.xp) end
    if GetQuestLogRewardMoney then local ok, v = pcall(GetQuestLogRewardMoney, questID); r.money = ok and v or 0 end
    return r
end



------------------------------------------------------------------------
-- LITA widgets (Art.lua kit) used by the log
------------------------------------------------------------------------
local function inset(parent) return QG:LitaInset(parent, 0.55) end

-- Stock scroll frame (UIPanelScrollFrameTemplate) with a child; the scroll bar is reskinned gold.
local nScroll = 0
local function makeScroll(parent)
    nScroll = nScroll + 1
    local sf = CreateFrame("ScrollFrame", "QuestingGateLogScroll" .. nScroll, parent, "UIPanelScrollFrameTemplate")
    local child = CreateFrame("Frame", nil, sf)
    child:SetSize(10, 10)
    sf:SetScrollChild(child)
    local bar = sf.ScrollBar or _G[sf:GetName() .. "ScrollBar"]
    local _, upBtn, downBtn = QG:LitaScrollBar(sf)
    sf.child = child
    function sf.update() if sf.UpdateScrollChildRect then sf:UpdateScrollChildRect() end end
    local function maxScroll() return math.max(0, (child:GetHeight() or 0) - (sf:GetHeight() or 0)) end
    function sf.scrollTo(v)
        sf.update()
        v = math.max(0, math.min(maxScroll(), v or 0))
        if sf.snaps and #sf.snaps > 0 then v = math.min(sf.nearest(v), maxScroll()) end
        if bar and bar.SetValue then bar:SetValue(v) end
        sf:SetVerticalScroll(v)
        if sf.edges then sf.edges() end
    end
    sf:HookScript("OnSizeChanged", function(_, w) child:SetWidth(w) end)

    -- 1.1.9 soft edges: a black fade over the bottom edge while more content continues
    -- below (a row cut by the edge sinks into it instead of looking chopped), and for the
    -- details text the same at the top while scrolled. Mouse passes straight through.
    local fx = CreateFrame("Frame", nil, sf)
    fx:SetAllPoints(sf)
    fx:SetFrameLevel(child:GetFrameLevel() + 30)
    local bot = QG.SafeCreateTexture(fx, nil, "OVERLAY"); bot:SetTexture(QG.MEDIA .. "fade")
    bot:SetPoint("BOTTOMLEFT"); bot:SetPoint("BOTTOMRIGHT"); bot:SetHeight(26)
    local top = QG.SafeCreateTexture(fx, nil, "OVERLAY"); top:SetTexture(QG.MEDIA .. "fade"); top:SetTexCoord(0, 1, 1, 0)
    top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(14)
    sf.fadeTop, sf.fadeBot = top, bot
    function sf.edges()
        local off, vh = sf:GetVerticalScroll() or 0, sf:GetHeight() or 0
        local content = sf.contentH or child:GetHeight() or 0
        top:SetShown(sf.topFade and off > 0.5 or false)
        bot:SetShown(content > off + vh + 1)
    end

    -- 1.1.9 whole-row scrolling (the list sets sf.snaps = sorted row tops): every scroll
    -- position starts flush on a row, so the top edge never shows a gap or a half row.
    function sf.nearest(v)
        local s = sf.snaps
        if not s or #s == 0 then return v end
        local best = maxScroll()
        local bd = math.abs(best - v)
        for _, p in ipairs(s) do local d = math.abs(p - v); if d < bd then best, bd = p, d end end
        return best
    end
    function sf.step(dir)
        local s, off = sf.snaps, sf:GetVerticalScroll() or 0
        if not s or #s == 0 then sf.scrollTo(off + dir * math.max(20, (sf:GetHeight() or 0) / 3)); return end
        if dir > 0 then
            for _, p in ipairs(s) do if p > off + 0.5 then sf.scrollTo(math.min(p, maxScroll())); return end end
            sf.scrollTo(maxScroll())
        else
            for i = #s, 1, -1 do if s[i] < off - 0.5 then sf.scrollTo(s[i]); return end end
            sf.scrollTo(0)
        end
    end
    sf:SetScript("OnMouseWheel", function(_, delta) sf.step(delta > 0 and -1 or 1) end)
    if bar and bar.HookScript then
        bar:HookScript("OnValueChanged", function(self, v)
            if not sf.snapping and sf.snaps and #sf.snaps > 0 then
                local n = math.min(sf.nearest(v), maxScroll())
                if math.abs(n - v) > 0.5 then
                    sf.snapping = true; self:SetValue(n); sf:SetVerticalScroll(n); sf.snapping = false
                end
            end
            sf.edges()
        end)
    end
    for dir, b in pairs({ [-1] = upBtn, [1] = downBtn }) do
        if b and b.SetScript then b:SetScript("OnClick", function() sf.step(dir) end) end
    end
    sf:HookScript("OnVerticalScroll", function() sf.edges() end)
    sf:HookScript("OnSizeChanged", function() sf.edges() end)
    return sf
end

-- Gilt divider rule from our own gold_divider art (bevelled, fading ends).
local function giltRule(P, w)
    local t = P:TEX(w, 4)
    t:SetTexture(QG.MEDIA .. ((QG.INSET and QG.INSET.DIVIDER) or "gold_divider"))
    return t
end


------------------------------------------------------------------------
-- The list (rows laid out exactly like the tracker)
------------------------------------------------------------------------
local showDetails, refreshList, drawDetails, applyScale
local checks, nCheck, folds, nFold, hbtns, nHbtn = {}, 0, {}, 0, {}, 0

local function CHECK(parent)
    nCheck = nCheck + 1
    local c = checks[nCheck]
    if not c then
        c = QG:LitaCheck(parent, CHECK_SZ)
        c:SetScript("OnClick", function(self) if self.questID then setTracked(self.questID, self:GetChecked() and true or false) end end)
        c:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            QG.SafeTooltipSetText(GameTooltip, self:GetChecked() and "Tracked" or "Not tracked", 1, 1, 1)
            QG.SafeAddLine(GameTooltip, "Click to show or hide it in the tracker.", SILVER[1], SILVER[2], SILVER[3], true)
            GameTooltip:Show()
        end)
        c:SetScript("OnLeave", function() GameTooltip:Hide() end)
        checks[nCheck] = c
    end
    c:SetFrameLevel(parent:GetFrameLevel() + 5); c:ClearAllPoints(); c:Show()
    return listPool:own(c)
end
local ROUTE_KEY = "__qgRoute"
local function foldZone(zone)
    if zone == ROUTE_KEY and not (QG.Route and QG.Route.Enabled()) then return end
    local d = charDB()
    d.folded[zone] = not d.folded[zone] or nil
    refreshList()
end
local function FOLD(parent)
    nFold = nFold + 1
    local f = folds[nFold]
    if not f then
        f = QG:LitaToggle(parent, FOLD_SZ)
        f:SetScript("OnClick", function(self)
            foldZone(self.zone)
        end)
        folds[nFold] = f
    end
    f:SetFrameLevel(parent:GetFrameLevel() + 5); f:ClearAllPoints(); f:Show()
    return listPool:own(f)
end
-- 2.0.0-beta.31: icon-only frameless "Track all" / "Untrack all".
-- A gold check (the frameless tick from check.tga), no 3D button
-- box, so the zone name gets the full header. The tooltip (and
-- GetText, for the QA harness) still say Track / Untrack all.
local function HBTN(parent)
    nHbtn = nHbtn + 1
    local b = hbtns[nHbtn]
    if not b then
        b = CreateFrame("Button", nil, parent)
        b:SetSize(TRACK_ALL_SZ, TRACK_ALL_SZ)
        local ic = QG.SafeCreateTexture(b, nil, "ARTWORK")
        -- check.tga cell 3 (0.50-0.75) is the frameless gold tick.
        ic:SetTexture(QG.MEDIA .. "check")
        ic:SetTexCoord(0.50, 0.75, 0, 1)
        ic:SetAllPoints()
        b.icon = ic
        -- Hidden label so GetText / the harness still see "Track all".
        local fs = QG.CreateFontString(b, "OVERLAY", "QGLogButton")
        if fs.SetAlpha then fs:SetAlpha(0) end
        fs:SetPoint("CENTER")
        b.label = fs
        function b:SetText(t) QG.SafeSetText(fs, t or "") end
        function b:GetText() return (fs.GetText and fs:GetText()) or "" end
        b:SetScript("OnClick", function(self)
            if self.data then
                for _, id in ipairs(self.data.ids) do setTracked(id, self.data.anyUntracked) end
            end
        end)
        b:SetScript("OnEnter", function(self)
            if self.icon and self.icon.SetAlpha then self.icon:SetAlpha(1) end
            if self.tip then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                self.tip(GameTooltip)
                GameTooltip:Show()
            end
        end)
        b:SetScript("OnLeave", function(self)
            if self.icon and self.data and self.icon.SetAlpha then
                self.icon:SetAlpha(self.data.anyUntracked and 1 or 0.55)
            end
            GameTooltip:Hide()
        end)
        hbtns[nHbtn] = b
    end
    b:SetFrameLevel(parent:GetFrameLevel() + 5); b:ClearAllPoints(); b:Show()
    return listPool:own(b)
end

local function onListButton(self)
    if self.kind == "header" then
        foldZone(self.zone)
    elseif self.kind == "quest" then
        if IsShiftKeyDown() then setTracked(self.questID, not isTracked(self.questID)); return end
        showDetails(self.questID)
    elseif self.kind == "party-quests" and QG.PartyPlan then
        QG.PartyPlan.Toggle()
    elseif self.kind == "planner-screen" and QG.Planner.ShowRecommendations then
        QG.Planner.ShowRecommendations()
    elseif self.kind == "packing-screen" and QG.Dungeons.ShowPackingList then
        QG.Dungeons.ShowPackingList(self.data)
    elseif self.kind == "guide-book" and QG.GuideViewer and QG.GuideViewer.Show then
        QG.GuideViewer.Show()
    elseif self.kind == "hub" and self.data and QG.Planner then
        QG.Planner.ShowOnMap(self.data)
    elseif self.kind == "routeview" and QG.Route then
        QG.Route.ToggleView()
    elseif self.kind == "dgpick" and self.data and QG.Dungeons then
        QG.Dungeons.ShowEntry(self.data.entry, self.data.dungeon)
    elseif self.kind == "dgview" and self.data and QG.Dungeons then
        QG.Dungeons.SetView(QG.Dungeons.view ~= self.data.key and self.data.key or nil)
    elseif self.kind == "dgentrance" and self.data and QG.Dungeons then
        QG.Dungeons.ShowEntrance(self.data)
    elseif self.kind == "routestop" and self.data and QG.Route then
        QG.Route.ClickStop(self.data)
    end
end

local function questIcon(icon, info, complete)
    -- Our own HD frameless glyphs (128px, soft #000000 drop shadow
    -- and a subtle gold glow — no beveled box). Never a grey native
    -- "?" — complete is the gold "?" ; in-progress is silver.
    if complete then
        icon:SetTexture(QG.MEDIA .. "qicon_complete")
    else
        icon:SetTexture(QG.MEDIA .. "q_progress")
    end
end

-- Same row layout as the tracker: 18px icon in a 22px gutter, title font, +3 gap,
-- objective lines at 34px with a dash or check, +2 gaps, 9px between quests.
-- Stretch the rails without distorting the rounded corners on long quests.
local questCardUV = { 0, 18 / 64, 46 / 64, 1 }
local function drawQuestCard(P, top, width, height, emphasized)
    local cap = 12
    local dx = { 0, cap, width - cap, width }
    local dy = { 0, cap, height - cap, height }
    for row = 1, 3 do
        for col = 1, 3 do
            local piece = P:TEX(dx[col + 1] - dx[col], dy[row + 1] - dy[row])
            piece:SetTexture(QG.MEDIA .. (emphasized and "atlas_quest_card_ready" or "atlas_quest_card"))
            piece:SetTexCoord(questCardUV[col], questCardUV[col + 1], questCardUV[row], questCardUV[row + 1])
            QG.SafeSetDrawLayer(piece, "BACKGROUND", 0)
            piece:SetPoint("TOPLEFT", 2 + dx[col], -top - dy[row])
            piece:SetAlpha(emphasized and 1 or 0.88)
        end
    end
end

local function drawQuest(P, info, y, inner)
    local id = info.questID
    local complete = QG.QuestIsComplete(id)
    local top = y
    P:rowBegin(y - 6)
    local right = CHECK_SZ + 10
    local sel, selLines
    if id == current then
        -- 2.0.0-beta.32: selected row uses the game's own quest-title glow
        -- (tinted gold) between two gilt divider rules, like the stock
        -- quest log selection. No flat wash, no 1px web outline.
        sel = P:TEX(inner + 6, 10)
        QG.NativeHighlight(sel, 0.80)
        QG.SafeSetDrawLayer(sel, "BACKGROUND", 1)
        sel:SetPoint("TOPLEFT", -4, -y + 5)
        selLines = { giltRule(P, inner + 6), giltRule(P, inner + 6) }
        for _, l in ipairs(selLines) do QG.SafeSetDrawLayer(l, "BACKGROUND", 2) end
    end
    local pinNo = not complete and QG.LogMap.pinNumber and QG.LogMap.pinNumber[id]
    local icon = P:TEX(ICON)
    icon:SetPoint("TOPLEFT", 2, -y)
    questIcon(icon, info, complete)
    if pinNo then
        -- Number sits in the centre of the frameless "?", outlined,
        -- so it never collides with a frame corner.
        local n = P:FS("QGFontPinSmall"); n:SetJustifyH("CENTER")
        if n.SetJustifyV then pcall(n.SetJustifyV, n, "MIDDLE") end
        n:SetWidth(ICON)
        n:SetPoint("CENTER", icon, "CENTER", 0, -1); QG.SafeSetText(n, tostring(pinNo))
    end
    local c = CHECK(list.child)
    c.questID = id; c:SetChecked(isTracked(id))
    c:SetPoint("TOPRIGHT", list.child, "TOPRIGHT", -2, -y + 1)
    -- 1.1.5: no stock yellow warning triangle for low-level quests; the silver title says it,
    -- and hovering the row explains it (tooltip below).
    local gray = isGray(info.level)
    local tags = U().tagsFor(id, info)
    local title = QG.AsText(info.title or (QG.QuestTitle and QG.QuestTitle(id)) or ("Quest " .. id))
    if #tags > 0 then title = title .. " (" .. table.concat(tags, ", ") .. ")" end
    local t = P:FS("QGFontQuest")
    local fullTitle = (info.level and info.level > 0 and ("[" .. info.level .. "] ") or "") .. title
    local titleW = inner - GUTTER - right
    t:SetTextColor(U().difficultyColor(info.difficultyLevel or info.level))
    t:SetPoint("TOPLEFT", GUTTER, -y)
    if QG.Ellipsize then QG.Ellipsize(t, fullTitle, titleW) else
        QG.SafeSetText(t, fullTitle)
        if t.SetWordWrap then t:SetWordWrap(false) end
        t:SetWidth(titleW)
    end
    -- Vertically centre the 20px glyph on the title line.
    local th = (t.GetStringHeight and t:GetStringHeight()) or 14
    local dy = math.floor((th - ICON) / 2 + 0.5)
    icon:ClearAllPoints(); icon:SetPoint("TOPLEFT", 2, -y - dy)
    y = y + math.max(th, ICON) + TITLE_GAP
    -- 2.0.0-beta.32: experience line (gold), level-up note (bright gold)
    -- or low-level note (metallic silver). Never grey.
    local xpText, xpCol = nil, nil
    if QG.QuestXP then xpText, xpCol = QG.QuestXP.Line(id, info.level) end
    if xpText then
        local xf = P:FS("QGLogObjective")
        xf:SetTextColor(xpCol[1], xpCol[2], xpCol[3])
        QG.SafeSetText(xf, xpText)
        xf:SetPoint("TOPLEFT", GUTTER, -y); xf:SetWidth(inner - GUTTER - right)
        y = y + xf:GetStringHeight() + OBJ_GAP
    end
    -- 2.0.0-beta.33: party members on this quest ("Also on: Amy 2/5")
    local partyText = QG.Party and QG.Party.Line and QG.Party.Line(id)
    if partyText then
        local pf = P:FS("QGLogObjective")
        local pc = QG.Party.COLOR
        pf:SetTextColor(pc[1], pc[2], pc[3])
        QG.SafeSetText(pf, partyText)
        pf:SetPoint("TOPLEFT", GUTTER, -y); pf:SetWidth(inner - GUTTER - right)
        y = y + pf:GetStringHeight() + OBJ_GAP
    end
    if complete then
        local r = P:FS("QGLogObjective"); goldText(r)
        QG.SafeSetText(r, READY_TO_TURN_IN or "Ready to turn in")
        r:SetPoint("TOPLEFT", GUTTER, -y); r:SetWidth(inner - GUTTER - right)
        y = y + r:GetStringHeight() + OBJ_GAP
        local ok, text = pcall(GetQuestLogCompletionText, info.logIndex)
        if ok and text and text ~= "" then
            local ct = P:FS("QGLogObjective"); silverText(ct); QG.SafeSetText(ct, text)
            ct:SetPoint("TOPLEFT", GUTTER, -y); ct:SetWidth(inner - GUTTER - right)
            y = y + ct:GetStringHeight() + OBJ_GAP
        end
    else
        for _, obj in ipairs((QG.QuestObjectives and QG.QuestObjectives(id)) or {}) do
            local o = P:FS("QGLogObjective")
            -- beta.33: "0/15" without the game font's gap before a "1"
            local pre, rest, kern = QG.SplitObjectiveCount(obj.text or "")
            local pf
            if pre then
                pf = P:FS("QGLogObjective")
                if pf.SetWordWrap then pf:SetWordWrap(false) end
                QG.SafeSetText(pf, pre)
                pf:SetPoint("TOPLEFT", OBJ_INDENT, -y)
                local pw = math.ceil(pf:GetStringWidth() or 0)
                pf:SetWidth(pw + 2)
                QG.SafeSetText(o, rest)
                o:SetPoint("TOPLEFT", OBJ_INDENT + pw + kern, -y); o:SetWidth(inner - OBJ_INDENT - pw - kern - right)
            else
                QG.SafeSetText(o, obj.text or "")
                o:SetPoint("TOPLEFT", OBJ_INDENT, -y); o:SetWidth(inner - OBJ_INDENT - right)
            end
            if pf then
                if obj.finished then pf:SetTextColor(DONE_GREEN[1], DONE_GREEN[2], DONE_GREEN[3]) else pf:SetTextColor(1, 1, 1) end
            end
            if obj.finished then
                o:SetTextColor(DONE_GREEN[1], DONE_GREEN[2], DONE_GREEN[3])
                local ck = P:TEX(12); ck:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
                ck:SetPoint("TOPLEFT", OBJ_INDENT - 14, -y)
            else
                o:SetTextColor(1, 1, 1)
                local dash = P:FS("QGLogObjective"); dash:SetTextColor(1, 1, 1)
                dash:SetJustifyH("RIGHT"); dash:SetWidth(8); QG.SafeSetText(dash, "-")
                dash:SetPoint("TOPLEFT", OBJ_INDENT - 12, -y)
            end
            y = y + o:GetStringHeight() + OBJ_GAP
        end
    end
    if sel then
        local hgt = y - top + 6
        sel:SetHeight(hgt)
        selLines[1]:SetPoint("CENTER", sel, "TOP", 0, 0); selLines[2]:SetPoint("CENTER", sel, "BOTTOM", 0, 0)
    end
    drawQuestCard(P, top - 6, inner - 4, y - top + 11, complete or id == current)
    local b = P:BTN()
    b.kind, b.questID = "quest", id
    b:SetPoint("TOPLEFT", list.child, "TOPLEFT", -4, -top + 2)
    b:SetSize(inner - right, (y - top) + 2)
    do
        local tipTitle = fullTitle
        local tr, tg, tb = U().difficultyColor(info.difficultyLevel or info.level)
        local isGray = gray
        b.tip = function(tt)
            QG.SafeTooltipSetText(tt, tipTitle, tr, tg, tb)
            if xpText then QG.SafeAddLine(tt, xpText, xpCol[1], xpCol[2], xpCol[3], true) end
            if QG.Party and QG.Party.AddTooltip then QG.Party.AddTooltip(tt,id) end
            if isGray then
                QG.SafeAddLine(tt, "Low-level quest: little or no experience.", QG.COLORS.trivial[1], QG.COLORS.trivial[2], QG.COLORS.trivial[3], true)
            end
            if QG.Chain then QG.Chain.AddToTooltip(tt, id) end
            QG.SafeAddLine(tt, "Click to open details.", 1, 1, 1, true)
        end
    end
    P:rowEnd(y + 5)
    return y + QUEST_GAP
end

-- 2.0.0-beta.34: "Where to quest next" + level-up time, above the quests.
-- A foldable section in the same dark-stone band as a zone header. Each
-- zone row: name (level range), "9 quests, about 12,400 XP"; hover lists
-- the quest names (nothing more); click opens that zone on the map.
local function openScreenRow(P, y, inner, title, screen, data)
    P:rowBegin(y - 2)
    local label = P:FS("QGLogQuest")
    goldText(label)
    label:SetWidth(inner - GUTTER - 8)
    label:SetPoint("TOPLEFT", GUTTER, -y)
    QG.SafeSetText(label, title)
    local height = math.max(24, label:GetStringHeight() + 8)
    local button = P:BTN()
    button.kind, button.data = screen, data
    button:SetPoint("TOPLEFT", list.child, "TOPLEFT", GUTTER - 4, -y + 2)
    button:SetSize(inner - GUTTER, height)
    button.tip = function(tt)
        QG.SafeTooltipSetText(tt, title, GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
        QG.SafeAddLine(tt, "Click to open.", 1, 1, 1, true)
    end
    P:rowEnd(y + height)
    return y + height + 5
end

local function drawGuideBook(P, y, inner)
    if QG:Get("guideQuestLog") ~= true then return y end
    local active, book = QG.ActiveGuide, QG.GuideViewer
    if not (active and active.IsBook() and book) then return y end
    local i, n, _, guide = book.Index()
    if not (i and n and guide) then return y end

    y = openScreenRow(P, y, inner, "Illustrated leveling guide", "guide-book")
    local visible = book.Visible(guide)
    local preview = book.routePreview
    local order = preview and preview.guide == guide and preview.visible == visible
        and preview.order[1] == i and preview.order
    for offset = 0, math.min(4, order and #order - 1 or n - i) do
        local index = order and order[offset+1] or i + offset
        local step = guide.steps[visible[index]]
        if step then
            local title, detail = book.StepText(step)
            if title == "Note" and detail then title = detail end
            P:rowBegin(y - 2)
            local label = P:FS("QGLogObjective")
            if offset == 0 then goldText(label) else label:SetTextColor(1, 1, 1) end
            label:SetWordWrap(true)
            label:SetPoint("TOPLEFT", GUTTER + 10, -y)
            label:SetWidth(inner - GUTTER - 18)
            QG.SafeSetText(label, (offset == 0 and "Now: " or (index .. ". ")) .. title)
            y = y + label:GetStringHeight() + 6
            P:rowEnd(y)
        end
    end
    return y + 4
end

local NEXT_KEY = "__qgNext"
local function drawPlanner(P, y, inner)
    local PL = QG.Planner
    if not PL then return y end
    if win and win.atlas and win.atlas:IsShown() then return y end
    if PL.ShowRecommendations then
        if QG:Get("nextHub") or (PL.LevelLines and #PL.LevelLines() > 0) then
            return openScreenRow(P, y, inner, "Where to quest next", "planner-screen")
        end
        return y
    end
    local hubs = QG:Get("nextHub") and PL.Hubs() or {}
    local lines = PL.LevelLines and PL.LevelLines() or {}
    if #hubs == 0 and #lines == 0 then return y end
    local d = charDB()
    local folded = d.folded[NEXT_KEY] and true or false
    y = y + 4
    P:rowBegin(y - 4)
    local band = P:TEX(inner + 6, BAND_H)
    if band.SetTexture then band:SetTexture((QG.BLIZZ and QG.BLIZZ.DIALOG_BG) or "Interface\\DialogFrame\\UI-DialogBox-Background") end
    QG.SafeSetDrawLayer(band, "BACKGROUND", 1)
    band:SetPoint("TOPLEFT", -4, -y + 4)
    local rule = P:TEX(inner + 6, 6)
    if rule.SetTexture then rule:SetTexture(QG.MEDIA .. ((QG.INSET and QG.INSET.DIVIDER) or "gold_divider")) end
    QG.SafeSetDrawLayer(rule, "ARTWORK", 1)
    rule:SetPoint("TOPLEFT", band, "BOTTOMLEFT"); rule:SetPoint("TOPRIGHT", band, "BOTTOMRIGHT")
    local mid = -y + 4 - BAND_H / 2
    local fb = FOLD(list.child); fb.zone = NEXT_KEY; fb:SetFolded(folded)
    fb:SetPoint("LEFT", list.child, "TOPLEFT", 3, mid)
    local h = P:FS("QGLogQuest"); goldText(h); h:SetWordWrap(false)
    h:SetPoint("LEFT", list.child, "TOPLEFT", GUTTER, mid); h:SetWidth(inner - GUTTER - 8)
    QG.SafeSetText(h, (#hubs > 0) and "Where to quest next" or "Leveling")
    local hb = P:BTN(); hb.kind, hb.zone = "header", NEXT_KEY
    hb:SetPoint("TOPLEFT", list.child, "TOPLEFT", GUTTER - 2, -y + 4); hb:SetSize(inner - GUTTER - 4, BAND_H)
    P:rowEnd(y + BAND_H - 3)
    y = y + BAND_H + 10
    if folded then return y + 4 end
    for _, ln in ipairs(lines) do
        P:rowBegin(y - 2)
        local f = P:FS("QGLogObjective")
        f:SetTextColor(ln[2], ln[3], ln[4]); QG.SafeSetText(f, ln[1])
        f:SetPoint("TOPLEFT", GUTTER, -y); f:SetWidth(inner - GUTTER - 4)
        y = y + f:GetStringHeight() + OBJ_GAP
        P:rowEnd(y)
    end
    if #lines > 0 and #hubs > 0 then y = y + 6 end
    for _, hub in ipairs(hubs) do
        local top = y
        P:rowBegin(y - 3)
        local name, detail = PL.HubLine(hub)
        local a = P:FS("QGLogQuest"); a:SetTextColor(1, 1, 1); a:SetWordWrap(false)
        a:SetPoint("TOPLEFT", GUTTER, -y); a:SetWidth(inner - GUTTER - 4)
        if QG.Ellipsize then QG.Ellipsize(a, name, inner - GUTTER - 4) else QG.SafeSetText(a, name) end
        y = y + a:GetStringHeight() + 2
        local b = P:FS("QGLogObjective"); goldText(b)
        QG.SafeSetText(b, detail)
        b:SetPoint("TOPLEFT", GUTTER, -y); b:SetWidth(inner - GUTTER - 4)
        y = y + b:GetStringHeight() + 6
        local btn = P:BTN(); btn.kind, btn.data = "hub", hub
        btn:SetPoint("TOPLEFT", list.child, "TOPLEFT", GUTTER - 4, -top + 3); btn:SetSize(inner - GUTTER + 4, y - top)
        btn.tip = function(tt)
            QG.SafeTooltipSetText(tt, name, GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
            QG.SafeAddLine(tt, detail, 1, 1, 1, true)
            local names = PL.HubQuestNames(hub, 10)
            if #names > 0 then
                QG.SafeAddLine(tt, " ")
                QG.SafeAddLine(tt, "Quests you can pick up:", GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
                for _, n in ipairs(names) do QG.SafeAddLine(tt, n, 1, 1, 1) end
                if hub.count > #names then QG.SafeAddLine(tt, "and " .. (hub.count - #names) .. " more", SILVER[1], SILVER[2], SILVER[3]) end
            end
            QG.SafeAddLine(tt, " ")
            QG.SafeAddLine(tt, "Click to show it on the map.", SILVER[1], SILVER[2], SILVER[3], true)
        end
        P:rowEnd(y)
    end
    return y + 8
end
QG._QuestLogDrawPlanner = drawPlanner

-- 2.0.0-beta.35: "Turn-in route": numbered stops in a sensible order with
-- rough travel times, flights when clearly faster, and a toggle that
-- shows the numbers on the maps. Same band style as a zone header.
local ROUTE_SHOWN = 8
local function drawRoute(P, y, inner)
    local RT = QG.Route
    if not (RT and RT.Enabled and RT.Enabled()) then return y end
    local r = RT.Get()
    if not (r and r.stops and #r.stops > 0) then return y end
    local d = charDB()
    local folded = d.folded[ROUTE_KEY] and true or false
    y = y + 4
    P:rowBegin(y - 4)
    local band = P:TEX(inner + 6, BAND_H)
    if band.SetTexture then band:SetTexture((QG.BLIZZ and QG.BLIZZ.DIALOG_BG) or "Interface\\DialogFrame\\UI-DialogBox-Background") end
    QG.SafeSetDrawLayer(band, "BACKGROUND", 1)
    band:SetPoint("TOPLEFT", -4, -y + 4)
    local rule = P:TEX(inner + 6, 6)
    if rule.SetTexture then rule:SetTexture(QG.MEDIA .. ((QG.INSET and QG.INSET.DIVIDER) or "gold_divider")) end
    QG.SafeSetDrawLayer(rule, "ARTWORK", 1)
    rule:SetPoint("TOPLEFT", band, "BOTTOMLEFT"); rule:SetPoint("TOPRIGHT", band, "BOTTOMRIGHT")
    local mid = -y + 4 - BAND_H / 2
    local fb = FOLD(list.child); fb.zone = ROUTE_KEY; fb:SetFolded(folded)
    fb:SetPoint("LEFT", list.child, "TOPLEFT", 3, mid)
    local h = P:FS("QGLogQuest"); goldText(h); h:SetWordWrap(false)
    h:SetPoint("LEFT", list.child, "TOPLEFT", GUTTER, mid); h:SetWidth(inner - GUTTER - 8)
    local n = #r.stops + (r.more or 0)
    local eta = RT.FormatETA(r.total)
    QG.SafeSetText(h, "Turn-in route  " .. QG.SILVER_HEX .. "(" .. n .. (n == 1 and " stop" or " stops") .. (eta and (", " .. eta) or "") .. ")|r")
    local hb = P:BTN(); hb.kind, hb.zone = "header", ROUTE_KEY
    hb:SetPoint("TOPLEFT", list.child, "TOPLEFT", GUTTER - 2, -y + 4); hb:SetSize(inner - GUTTER - 4, BAND_H)
    P:rowEnd(y + BAND_H - 3)
    y = y + BAND_H + 10
    if folded then return y + 4 end
    -- map toggle
    P:rowBegin(y - 2)
    local vt = P:FS("QGLogObjective"); vt:SetTextColor(SILVER[1], SILVER[2], SILVER[3])
    QG.SafeSetText(vt, RT.view and "Hide the route on the map" or "Show the route on the map")
    vt:SetPoint("TOPLEFT", GUTTER, -y); vt:SetWidth(inner - GUTTER - 4)
    local vb = P:BTN(); vb.kind = "routeview"
    vb:SetPoint("TOPLEFT", list.child, "TOPLEFT", GUTTER - 4, -y + 3); vb:SetSize(inner - GUTTER + 4, vt:GetStringHeight() + 6)
    vb.tip = function(tt)
        QG.SafeTooltipSetText(tt, RT.view and "Hide route numbers" or "Show route numbers", GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
        QG.SafeAddLine(tt, "Numbers 1, 2, 3 ... on the Quest Log map and the world map.", 1, 1, 1, true)
    end
    y = y + vt:GetStringHeight() + 8
    P:rowEnd(y)
    for i, st in ipairs(r.stops) do
        if i > ROUTE_SHOWN then break end
        local top = y
        P:rowBegin(y - 3)
        if st.flight then
            local ff = P:FS("QGLogObjective"); ff:SetTextColor(SILVER[1], SILVER[2], SILVER[3])
            QG.SafeSetText(ff, RT.FlightText(st.flight))
            ff:SetPoint("TOPLEFT", GUTTER, -y); ff:SetWidth(inner - GUTTER - 4)
            y = y + ff:GetStringHeight() + 2
        end
        local a = P:FS("QGLogQuest"); a:SetTextColor(1, 1, 1); a:SetWordWrap(false)
        a:SetPoint("TOPLEFT", GUTTER, -y)
        local txt = st.n .. ". " .. RT.StopText(st)
        if QG.Ellipsize then QG.Ellipsize(a, txt, inner - GUTTER - 4) else QG.SafeSetText(a, txt); a:SetWidth(inner - GUTTER - 4) end
        y = y + a:GetStringHeight() + 2
        local det = RT.StopDetail(st)
        if det ~= "" then
            local b = P:FS("QGLogObjective"); goldText(b)
            QG.SafeSetText(b, det)
            b:SetPoint("TOPLEFT", GUTTER + 14, -y); b:SetWidth(inner - GUTTER - 18)
            y = y + b:GetStringHeight()
        end
        y = y + 6
        local btn = P:BTN(); btn.kind, btn.data = "routestop", st
        btn:SetPoint("TOPLEFT", list.child, "TOPLEFT", GUTTER - 4, -top + 3); btn:SetSize(inner - GUTTER + 4, y - top)
        btn.tip = function(tt)
            QG.SafeTooltipSetText(tt, st.n .. ". " .. RT.StopText(st), GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
            if det ~= "" then QG.SafeAddLine(tt, det, 1, 1, 1, true) end
            QG.SafeAddLine(tt, "Click for an arrow and the map.", SILVER[1], SILVER[2], SILVER[3], true)
        end
        P:rowEnd(y)
    end
    local rest = #r.stops - ROUTE_SHOWN + (r.more or 0)
    if rest > 0 then
        P:rowBegin(y - 2)
        local m = P:FS("QGLogObjective"); m:SetTextColor(SILVER[1], SILVER[2], SILVER[3])
        QG.SafeSetText(m, "and " .. rest .. " more")
        m:SetPoint("TOPLEFT", GUTTER, -y); m:SetWidth(inner - GUTTER - 4)
        y = y + m:GetStringHeight() + 4
        P:rowEnd(y)
    end
    return y + 8
end
QG._QuestLogDrawRoute = drawRoute

-- 2.0.0-beta.37: "Dungeon packing list" for dungeons near your level.
-- One band; each dungeon is a line you can open (closed by default) with
-- ticks from your quest log and bags, and "Show on map" for pickups.
local DUNGEON_KEY = "__qgDungeons"
local dungeonRows = {}
local function sectionBand(P, y, inner, key, title, folded)
    y = y + 4
    P:rowBegin(y - 4)
    local band = P:TEX(inner + 6, BAND_H)
    if band.SetTexture then band:SetTexture((QG.BLIZZ and QG.BLIZZ.DIALOG_BG) or "Interface\\DialogFrame\\UI-DialogBox-Background") end
    QG.SafeSetDrawLayer(band, "BACKGROUND", 1)
    band:SetPoint("TOPLEFT", -4, -y + 4)
    local rule = P:TEX(inner + 6, 6)
    if rule.SetTexture then rule:SetTexture(QG.MEDIA .. ((QG.INSET and QG.INSET.DIVIDER) or "gold_divider")) end
    QG.SafeSetDrawLayer(rule, "ARTWORK", 1)
    rule:SetPoint("TOPLEFT", band, "BOTTOMLEFT"); rule:SetPoint("TOPRIGHT", band, "BOTTOMRIGHT")
    local mid = -y + 4 - BAND_H / 2
    local fb = FOLD(list.child); fb.zone = key; fb:SetFolded(folded)
    fb:SetPoint("LEFT", list.child, "TOPLEFT", 3, mid)
    local h = P:FS("QGLogQuest"); goldText(h); h:SetWordWrap(false)
    h:SetPoint("LEFT", list.child, "TOPLEFT", GUTTER, mid); h:SetWidth(inner - GUTTER - 8)
    QG.SafeSetText(h, title)
    local hb = P:BTN(); hb.kind, hb.zone = "header", key
    hb:SetPoint("TOPLEFT", list.child, "TOPLEFT", GUTTER - 2, -y + 4); hb:SetSize(inner - GUTTER - 4, BAND_H)
    P:rowEnd(y + BAND_H - 3)
    return y + BAND_H + 10
end

local function linkRow(P, y, inner, text, kind, data, tip, indent)
    indent = indent or 0
    P:rowBegin(y - 2)
    local vt = P:FS("QGLogObjective"); vt:SetTextColor(SILVER[1], SILVER[2], SILVER[3])
    QG.SafeSetText(vt, text)
    vt:SetPoint("TOPLEFT", GUTTER + indent, -y); vt:SetWidth(inner - GUTTER - 4 - indent)
    local vb = P:BTN(); vb.kind, vb.data = kind, data
    vb:SetPoint("TOPLEFT", list.child, "TOPLEFT", GUTTER - 4 + indent, -y + 3); vb:SetSize(inner - GUTTER + 4 - indent, vt:GetStringHeight() + 6)
    vb.tip = tip
    y = y + vt:GetStringHeight() + 6
    P:rowEnd(y)
    return y
end

local function drawDungeons(P, y, inner)
    if QG:Get("dungeonPackingLog") ~= true then return y end
    local DGm = QG.Dungeons
    if not (DGm and DGm.Enabled and DGm.Enabled()) then return y end
    if DGm.ShowPackingList then
        return openScreenRow(P, y, inner, "Dungeon packing list", "packing-screen")
    end
    local lists = DGm.List()
    if #lists == 0 then return y end
    local d = charDB()
    local folded = d.folded[DUNGEON_KEY] and true or false
    y = sectionBand(P, y, inner, DUNGEON_KEY, "Dungeon packing list  " .. QG.SILVER_HEX .. "(" .. #lists .. (#lists == 1 and " dungeon" or " dungeons") .. " near your level)|r", folded)
    if folded then return y + 4 end
    for _, r in ipairs(lists) do
        local g = r.dungeon
        dungeonRows[g.key] = y
        local openKey = "__qgDgOpen:" .. g.key
        local open = d.folded[openKey] and true or false
        -- dungeon line (click to open / close)
        local top = y
        P:rowBegin(y - 3)
        local fb = FOLD(list.child); fb.zone = openKey; fb:SetFolded(not open)
        -- Stack the name and readiness so each can wrap within the list.
        local width = inner - GUTTER - 8
        local name = P:FS("QGLogQuest")
        name:SetTextColor(1, 1, 1)
        name:SetPoint("TOPLEFT", GUTTER, -y)
        name:SetWidth(width)
        QG.SafeSetText(name, g.name)
        local nameHeight = name:GetStringHeight()
        fb:SetPoint("LEFT", list.child, "TOPLEFT", 3, -y - nameHeight / 2)
        y = y + nameHeight + 2

        local summary = P:FS("QGLogObjective")
        silverText(summary)
        summary:SetPoint("TOPLEFT", GUTTER, -y)
        summary:SetWidth(width)
        QG.SafeSetText(summary, g.min .. "-" .. g.max .. ", " .. DGm.SummaryText(r))
        y = y + summary:GetStringHeight() + 6
        local hb = P:BTN(); hb.kind, hb.zone = "header", openKey
        hb:SetPoint("TOPLEFT", list.child, "TOPLEFT", GUTTER - 4, -top + 3); hb:SetSize(inner - GUTTER + 4, y - top)
        hb.tip = function(tt)
            QG.SafeTooltipSetText(tt, g.name, GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
            QG.SafeAddLine(tt, open and "Click to close the list." or "Click to open the packing list.", 1, 1, 1, true)
        end
        P:rowEnd(y)
        if open then
            if #r.entries == 0 then
                P:rowBegin(y - 2)
                local m = P:FS("QGLogObjective"); m:SetTextColor(SILVER[1], SILVER[2], SILVER[3])
                local message = (r.knownQuestCount or 0) == 0
                    and "The database has no quest preparation data for this dungeon."
                    or "No preparation entries match your character's current quests and progress."
                QG.SafeSetText(m, message)
                m:SetPoint("TOPLEFT", GUTTER + 14, -y); m:SetWidth(inner - GUTTER - 18)
                y = y + m:GetStringHeight() + 6
                P:rowEnd(y)
            end
            for _, e in ipairs(r.entries) do
                local etop = y
                P:rowBegin(y - 2)
                if e.done then
                    local ck = P:TEX(12); ck:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
                    ck:SetPoint("TOPLEFT", GUTTER + 2, -y - 1)
                else
                    local dash = P:FS("QGLogObjective"); dash:SetTextColor(1, 1, 1)
                    dash:SetJustifyH("RIGHT"); dash:SetWidth(8); QG.SafeSetText(dash, "-")
                    dash:SetPoint("TOPLEFT", GUTTER + 2, -y)
                end
                local lab = (e.kind == "item" and "Bring: ") or (e.kind == "key" and "Key: ") or ""
                local t = P:FS("QGLogObjective")
                if e.done then t:SetTextColor(0.25, 0.85, 0.35) else t:SetTextColor(1, 1, 1) end
                QG.SafeSetText(t, lab .. e.text)
                t:SetPoint("TOPLEFT", GUTTER + 16, -y); t:SetWidth(inner - GUTTER - 20)
                y = y + t:GetStringHeight() + 1
                if e.where and not e.done then
                    local w = P:FS("QGLogObjective"); goldText(w)
                    QG.SafeSetText(w, e.where .. (e.spot and "  " .. QG.SILVER_HEX .. "(Show on map)|r" or ""))
                    w:SetPoint("TOPLEFT", GUTTER + 30, -y); w:SetWidth(inner - GUTTER - 34)
                    y = y + w:GetStringHeight()
                end
                y = y + 5
                if e.spot and not e.done then
                    local btn = P:BTN(); btn.kind, btn.data = "dgpick", { entry = e, dungeon = g }
                    btn:SetPoint("TOPLEFT", list.child, "TOPLEFT", GUTTER - 4, -etop + 3); btn:SetSize(inner - GUTTER + 4, y - etop)
                    btn.tip = function(tt)
                        QG.SafeTooltipSetText(tt, e.text, GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
                        if e.where then QG.SafeAddLine(tt, e.where, 1, 1, 1, true) end
                        QG.SafeAddLine(tt, "Click to show it on the map, with an arrow.", SILVER[1], SILVER[2], SILVER[3], true)
                    end
                end
                P:rowEnd(y)
            end
            local viewing = DGm.view == g.key
            y = linkRow(P, y, inner, viewing and "Hide pickups on the map" or "Show pickups on the map", "dgview", g, function(tt)
                QG.SafeTooltipSetText(tt, viewing and "Hide pickups" or "Show pickups", GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
                QG.SafeAddLine(tt, "Marks every quest you still need to pick up for " .. g.name .. " on the maps.", 1, 1, 1, true)
            end, 14)
            y = linkRow(P, y, inner, "Show the entrance on the map", "dgentrance", g, function(tt)
                QG.SafeTooltipSetText(tt, g.name, GOLD_TEXT[1], GOLD_TEXT[2], GOLD_TEXT[3])
                QG.SafeAddLine(tt, "Opens the map at the entrance and points the arrow there.", 1, 1, 1, true)
            end, 14)
            y = y + 4
        end
    end
    return y + 6
end
QG._QuestLogDrawDungeons = drawDungeons

local function packingDungeon(group)
    if QG:Get("dungeonPackingLog") ~= true then return nil end
    local DG = QG.Dungeons
    if not (DG and DG.ShowPackingList and DG.Enabled()) then return nil end
    for _, dungeon in ipairs(DG.LIST) do
        if dungeon.name == group.zone then return dungeon end
    end
    local found
    for _, quest in ipairs(group.quests) do
        local q = QG.Data and QG.Data.GetQuest and QG.Data.GetQuest(quest.questID)
        local dungeon = q and DG.AREA[tonumber(q.zoneOrSort)]
        if not dungeon or (found and found ~= dungeon) then return nil end
        found = dungeon
    end
    return found
end

local cleanupReview = false

refreshList = function()
    if not win or not win:IsShown() then return end
    if win.syncPills then win.syncPills() end
    if win.atlas and win.atlas:IsShown() then win.atlas:Refresh() end
    local P, d = listPool, charDB()
    P:begin(); nCheck, nFold, nHbtn = 0, 0, 0
    local inner = math.max(100, list:GetWidth() - 4)
    if list:GetWidth() > 0 then list.child:SetWidth(list:GetWidth()) end   -- never rely on OnSizeChanged alone
    local rawSearch = (QG.SafeGetText and QG.SafeGetText(win.search)) or (not (QG.IsSecret and QG.IsSecret(win.search:GetText())) and win.search:GetText()) or ""
    local search = strlower(strtrim(rawSearch or ""))
    local all = gather()
    local shownQ = {}
    local review = cleanupReview and QG.CleanupReview
    local guideQuests = review and review.GuideQuests()
    for _, info in ipairs(all) do
        local visible
        if review then
            local lvl = tonumber(QG.Plain(info.level))
            visible = review.Candidate(info, guideQuests, lvl and isGray(lvl) and not isDungeon(info.questID))
                and matches(info, search, {})
        else
            visible = matches(info, search, d.filters)
        end
        if visible then table.insert(shownQ, info) end
    end

    local n, max = U().questCount()
    QG.SafeSetText(win.count, n .. " / " .. max)
    if n >= max - 3 then win.count:SetTextColor(1, 0.35, 0.35) else win.count:SetTextColor(1, 1, 1) end
    win.setBar(max > 0 and n / max or 0)

    local y = 2
    local function header(text, zone, count, ids, anyUntracked, folded, first)
        if not first then y = y + 4 end
        y = y + 4
        P:rowBegin(y - 4)
        local band = P:TEX(inner + 6, BAND_H)
        -- Dark stone like a native Options / Objective Tracker section,
        -- not a LITA jewel band. Gold title already sits on top.
        if band.SetTexture then band:SetTexture((QG.BLIZZ and QG.BLIZZ.DIALOG_BG) or "Interface\\DialogFrame\\UI-DialogBox-Background") end
        QG.SafeSetDrawLayer(band, "BACKGROUND", 1)
        band:SetPoint("TOPLEFT", -4, -y + 4)
        local rule = P:TEX(inner + 6, 6)
        if rule.SetTexture then rule:SetTexture(QG.MEDIA .. ((QG.INSET and QG.INSET.DIVIDER) or "gold_divider")) end
        QG.SafeSetDrawLayer(rule, "ARTWORK", 1)
        rule:SetPoint("TOPLEFT", band, "BOTTOMLEFT")
        rule:SetPoint("TOPRIGHT", band, "BOTTOMRIGHT")
        local fb = FOLD(list.child)
        fb.zone = zone
        fb:SetFolded(folded)
        local mid = -y + 4 - BAND_H / 2                 -- vertical centre of the band
        fb:SetPoint("LEFT", list.child, "TOPLEFT", 3, mid)
        local tzb = HBTN(list.child)
        tzb.data = { ids = ids, anyUntracked = anyUntracked }
        tzb:SetText(anyUntracked and "Track all" or "Untrack all")
        if tzb.icon then
            tzb.icon:SetAlpha(anyUntracked and 1 or 0.55)
        end
        tzb:SetPoint("RIGHT", list.child, "TOPRIGHT", -4, mid)
        tzb.tip = function(tt)
            QG.SafeTooltipSetText(tt, (anyUntracked and "Track" or "Untrack") .. " every quest in " .. text, 1, 1, 1)
            QG.SafeAddLine(tt, anyUntracked and "Click to track every quest in this zone." or "Click to untrack every quest in this zone.", SILVER[1], SILVER[2], SILVER[3], true)
        end
        local zh = P:FS("QGLogQuest"); goldText(zh); zh:SetWordWrap(false)
        if zh.SetMaxLines then pcall(zh.SetMaxLines, zh, 1) end
        local ztitle = text .. "  " .. QG.SILVER_HEX .. "(" .. count .. ")|r"
        local zW = math.max(40, inner - GUTTER - TRACK_ALL_SZ - 14)
        zh:SetPoint("LEFT", list.child, "TOPLEFT", GUTTER, mid)
        zh:SetWidth(zW)
        if QG.Ellipsize then
            QG.Ellipsize(zh, ztitle, zW)
        else
            QG.SafeSetText(zh, ztitle)
        end
        local hb = P:BTN(); hb.kind, hb.zone = "header", zone
        hb:SetPoint("TOPLEFT", list.child, "TOPLEFT", GUTTER - 2, -y + 4); hb:SetSize(inner - GUTTER - TRACK_ALL_SZ - 12, BAND_H)
        P:rowEnd(y + BAND_H - 3)
        y = y + BAND_H + 10
    end
    if review then
        P:rowBegin(y)
        local note = P:FS("QGLogObjective")
        silverText(note)
        note:SetWordWrap(true)
        note:SetPoint("TOPLEFT", 4, -y)
        note:SetWidth(inner - 8)
        QG.SafeSetText(note, "Cleanup review: low-level quests with zero recorded progress. Check quest details before abandoning.")
        y = y + note:GetStringHeight() + 10
        P:rowEnd(y)
    end
    -- 2.0.0-beta.34: where to quest next / time to level (not while searching)
    if search == "" and not review and QG.PartyPlan and QG:Get("trackerPartyProgress")
        and IsInGroup and IsInGroup() and not (IsInRaid and IsInRaid()) then
        y = openScreenRow(P, y, inner, "Party quests", "party-quests")
    end
    if search == "" and not review then y = drawPlanner(P, y, inner) end
    -- 2.0.0-beta.35: turn-in route
    if search == "" and not review then y = drawGuideBook(P, y, inner) end
    -- 2.0.0-beta.37: dungeon packing list
    wipe(dungeonRows)
    if search == "" and not review then y = drawDungeons(P, y, inner) end
    if d.sort == "zone" and not review then
        local groups, idx = {}, {}
        for _, info in ipairs(shownQ) do
            local z = (QG.Plain and QG.Plain(info.zone)) or (not (QG.IsSecret and QG.IsSecret(info.zone)) and info.zone) or ""
            if type(z) ~= "string" then z = "" end
            if not idx[z] then table.insert(groups, { zone = z, quests = {} }); idx[z] = #groups end
            table.insert(groups[idx[z]].quests, info)
        end
        local here = ""
        if GetRealZoneText then
            local ok, z = QG.SV(pcall(GetRealZoneText))
            if ok then here = (QG.Plain and QG.Plain(z)) or "" end
        end
        table.sort(groups, function(a, b)
            local Eq = QG.SafeEqual or function(x, y) return x == y end
            local Less = QG.SafeLess or function(x, y) return x < y end
            local aHere = Eq(a.zone, here)
            local bHere = Eq(b.zone, here)
            if aHere and not bHere then return true end
            if bHere and not aHere then return false end
            return Less(a.zone, b.zone)
        end)
        for gi, g in ipairs(groups) do
            local folded = d.folded[g.zone] and true or false
            local ids, anyUntracked = {}, false
            for _, info in ipairs(g.quests) do
                table.insert(ids, info.questID)
                if not isTracked(info.questID) then anyUntracked = true end
            end
            header(g.zone ~= "" and g.zone or "Other", g.zone, #g.quests, ids, anyUntracked, folded, gi == 1)
            local dungeon = packingDungeon(g)
            if dungeon then
                y = openScreenRow(P, y, inner, "Packing list: " .. dungeon.name, "packing-screen", dungeon)
            end
            if not folded then for _, info in ipairs(g.quests) do y = drawQuest(P, info, y, inner) end end
        end
    elseif review then
        for _, info in ipairs(shownQ) do y = drawQuest(P, info, y, inner) end
    else
        if d.sort == "level" then
            table.sort(shownQ, function(a, b)
                local Less = QG.SafeLess or function(x, y) return x < y end
                return Less(a.level or 0, b.level or 0)
            end)
        elseif d.sort == "xp" then
            -- 2.0.0-beta.34: most experience first; quests not learned yet
            -- use the rough estimate so they still land in a sensible place.
            local val = {}
            for _, info in ipairs(shownQ) do
                local v = QG.QuestXP and QG.QuestXP.Get(info.questID)
                if v == nil and QG.Planner then v = QG.Planner.EstimateQuestXP(info.level) end
                val[info.questID] = v or 0
            end
            table.sort(shownQ, function(a, b)
                if val[a.questID] ~= val[b.questID] then return val[a.questID] > val[b.questID] end
                return (a.questID or 0) < (b.questID or 0)
            end)
        else
            local dist = {}
            for _, info in ipairs(shownQ) do dist[info.questID] = distance(info.questID) end
            table.sort(shownQ, function(a, b)
                local Less = QG.SafeLess or function(x, y) return x < y end
                return Less(dist[a.questID], dist[b.questID])
            end)
        end
        for _, info in ipairs(shownQ) do y = drawQuest(P, info, y, inner) end
    end
    if #shownQ == 0 then
        local e = P:FS("QGLogObjective"); silverText(e)
        QG.SafeSetText(e, review and "No quests meet the cleanup review criteria."
            or #all == 0 and "Your quest log is empty." or "No quests match your search or filter.")
        e:SetPoint("TOPLEFT", 4, -y); e:SetWidth(inner - 8)
        y = y + 20
    end
    P:finish()
    for i = nCheck + 1, #checks do checks[i]:Hide(); checks[i].questID = nil end
    for i = nFold + 1, #folds do folds[i]:Hide() end
    for i = nHbtn + 1, #hbtns do hbtns[i]:Hide(); hbtns[i].data = nil end
    list.contentH = math.max(1, y)
    list.child:SetHeight(list.contentH)
    list.update()
    list.clipRows()
end

------------------------------------------------------------------------
-- Details (mockup layout: title, objectives, description, reward cards
-- with the best pick marked, money and experience, then Track/Share/Abandon)
------------------------------------------------------------------------
local itemSlots, nSlot = {}, 0
-- 2.0.0-beta.29: each box is a fixed height that fits the icon, two
-- name lines, and one type line. Names cap at 2 lines with an ellipsis
-- (the full name is on the native item tooltip). The type label sits
-- on its own line and is never truncated to "Two-Han...".
local SLOT_ICON = 30
local SLOT_PAD_X, SLOT_PAD_Y, SLOT_ICON_GAP = 6, 6, 6
local SLOT_NAME_LINES = 2
local SLOT_H = 72
local function SLOT(parent)
    nSlot = nSlot + 1
    local s = itemSlots[nSlot]
    if not s then
        s = CreateFrame("Button", nil, parent)
        s:SetSize(150, SLOT_H)
        s.fill = QG.SafeCreateTexture(s, nil, "BACKGROUND", nil, 0)
        s.fill:SetPoint("TOPLEFT", 2, -2); s.fill:SetPoint("BOTTOMRIGHT", -2, 2)
        -- Quiet recessed well, not a second gold inset inside the details panel.
        s.glow = QG.SafeCreateTexture(s, nil, "BORDER", nil, 0)
        s.glow:SetTexture(QG.MEDIA .. "btn_glow_black"); s.glow:SetBlendMode("ADD"); s.glow:SetAllPoints()
        s.frameWell = QG:NineSlice(s, "panel_well", 8, 16, "BORDER", 2)
        s.icon = QG.SafeCreateTexture(s, nil, "ARTWORK"); s.icon:SetSize(SLOT_ICON, SLOT_ICON); s.icon:SetPoint("TOPLEFT", SLOT_PAD_X, -SLOT_PAD_Y)
        s.iconRing = CreateFrame("Frame", nil, s)
        s.iconRing:SetPoint("TOPLEFT", s.icon, "TOPLEFT", -3, 3); s.iconRing:SetPoint("BOTTOMRIGHT", s.icon, "BOTTOMRIGHT", 3, -3)
        QG:NineSlice(s.iconRing, "panel_well", 6, 16, "OVERLAY", 0)
        s.name = QG.CreateFontString(s, "OVERLAY", "QGLogItem")
        s.name:SetPoint("TOPLEFT", s.icon, "TOPRIGHT", SLOT_ICON_GAP, 0); s.name:SetPoint("RIGHT", -8, 0)
        s.name:SetJustifyH("LEFT"); s.name:SetJustifyV("TOP")
        if s.name.SetWordWrap then s.name:SetWordWrap(true) end
        if s.name.SetMaxLines then pcall(s.name.SetMaxLines, s.name, SLOT_NAME_LINES) end
        s.sub = QG.CreateFontString(s, "OVERLAY", "QGLogItemSub")
        s.sub:SetPoint("TOPLEFT", s.name, "BOTTOMLEFT", 0, -2); s.sub:SetPoint("RIGHT", -8, 0)
        s.sub:SetJustifyH("LEFT"); s.sub:SetJustifyV("TOP")
        if s.sub.SetWordWrap then s.sub:SetWordWrap(false) end
        s.sub:SetTextColor(SILVER[1], SILVER[2], SILVER[3])
        if s.sub.GetFont then s._subFont = { s.sub:GetFont() } end
        s.count = QG.CreateFontString(s, "OVERLAY", "NumberFontNormal"); s.count:SetPoint("BOTTOMRIGHT", s.icon, "BOTTOMRIGHT", -2, 2)
        s.best = QG.SafeCreateTexture(s, nil, "OVERLAY")
        s.best:SetSize(14, 14); s.best:SetPoint("TOPRIGHT", -4, -4)
        s:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local ok = self.data and pcall(GameTooltip.SetQuestLogItem, GameTooltip, self.data.kind, self.data.i)
            if not ok and self.data and self.data.itemID then pcall(GameTooltip.SetItemByID, GameTooltip, self.data.itemID) end
            -- Native GameTooltip (SetQuestLogItem / SetItemByID) — do not restyle it.
            -- The full item name is already on that tooltip; we only add our note.
            if self.isBest then
                local why = (QG.AsText and QG.AsText(self.why)) or tostring(self.why or "")
                QG.SafeAddLine(GameTooltip, "Best pick for you: " .. why, GOLD[1], GOLD[2], GOLD[3], true)
            end
            GameTooltip:Show()
        end)
        s:SetScript("OnLeave", function() GameTooltip:Hide() end)
        s:SetScript("OnClick", function(self)
            if self.data and IsModifiedClick and IsModifiedClick("CHATLINK") then
                local link = GetQuestLogItemLink and GetQuestLogItemLink(self.data.kind, self.data.i)
                if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
            end
        end)
        itemSlots[nSlot] = s
    end
    s:SetParent(parent); s:ClearAllPoints(); s:Show()
    return s
end
local function setBest(s, on)
    s.isBest = on
    local vr, vg, vb = 1, 1, 1
    if on then vr, vg, vb = 1, 0.92, 0.55 end
    if s.frameWell then
        for _, p in ipairs(s.frameWell) do
            if p.SetVertexColor then p:SetVertexColor(vr, vg, vb) end
        end
    end
    -- 2.0.0-beta.32: the best pick keeps its black well and lights up with
    -- the soft glow and gilt frame tint, not a flat gold wash.
    s.fill:SetColorTexture(0, 0, 0, 1)
    s.glow:SetShown(on); s.best:SetShown(on)
    -- Name/type RIGHT inset is applied in layoutRewardSlot so the
    -- two-line name block and the type line stay aligned.
end
local function itemSubtitle(it)
    if not it.itemID or not C_Item or not C_Item.GetItemInfo then return "" end
    local ok, _, _, _, _, _, itemType, subType, _, loc = pcall(C_Item and C_Item.GetItemInfo, it.itemID)
    if not ok then return "" end
    local function plain(v)
        if v == nil then return nil end
        if QG.IsSecret and QG.IsSecret(v) then return nil end
        return (QG.Plain and QG.Plain(v)) or v
    end
    itemType, subType, loc = plain(itemType), plain(subType), plain(loc)
    local slot = loc and loc ~= "" and _G[loc] or nil
    slot = plain(slot)
    if type(slot) ~= "string" then slot = nil end
    if type(subType) == "string" and slot and subType ~= slot then return subType .. "  ·  " .. slot end
    return (type(subType) == "string" and subType) or (type(itemType) == "string" and itemType) or ""
end

drawDetails = function(force)
    if not win then return end
    if not force and (not win:IsShown() or win.page ~= "details") then return end
    local P = detPool
    P:begin(); nSlot = 0
    -- Wrap to the visible panel, never wider. The parchment strip used
    -- to be much narrower than this, so text ran off it; with no
    -- parchment the wrap width IS the readable column.
    local scrollW = (details.GetWidth and details:GetWidth()) or 0
    local panelW = (details.GetParent and details:GetParent() and details:GetParent().GetWidth and details:GetParent():GetWidth()) or 0
    local cap = LIST_W_OPEN - 48
    if panelW and panelW > 40 then cap = panelW - 28 end
    if scrollW and scrollW > 0 then cap = math.min(cap, scrollW - 6) end
    local inner = math.max(100, cap)
    if scrollW > 0 then details.child:SetWidth(math.min(scrollW, inner + 6)) end
    details.innerWidth = inner
    win.detailsInnerWidth = inner
    win.detailsPanelWidth = panelW
    local y = 2
    local id = current
    local logIndex = id and QG.QuestLogIndex and QG.QuestLogIndex(id)

    -- 2.0.0-beta.4: database text can be a table of lines (QuestieDB
    -- objectivesText / description) or a number; Forever's SetText only
    -- takes a string. QG.AsText / QG.SafeSetText flatten tables (join
    -- lines), coerce numbers, and drop functions.
    local function asText(v)
        local s = QG.AsText and QG.AsText(v) or (type(v) == "string" and v) or (type(v) == "number" and tostring(v)) or ""
        return (s ~= "") and s or nil
    end
    local function heading(text)
        -- Engraved header plaque (same language as Guild Gate's JewelCard),
        -- not a 1px gold hairline under the title.
        y = y + 10
        local stripH = (QG.INSET and QG.INSET.HEADER_H) or 26
        local strip = P:HDR(inner, stripH)
        strip:SetPoint("TOPLEFT", 0, -y)
        -- Parent the title to the plaque itself on OVERLAY so the
        -- child header frame cannot paint over it.
        local h = P:FS("QGLogSection", strip); goldText(h); QG.SafeSetText(h, asText(text) or "")
        if QG.SafeSetDrawLayer then QG.SafeSetDrawLayer(h, "OVERLAY", 7) end
        if h.SetWordWrap then h:SetWordWrap(false) end
        if h.SetMaxLines then pcall(h.SetMaxLines, h, 1) end
        h:SetJustifyV("MIDDLE")
        h:SetPoint("LEFT", strip, "LEFT", 12, 0)
        h:SetPoint("RIGHT", strip, "RIGHT", -12, 0)
        h:SetPoint("TOP", strip, "TOP", 0, 0)
        h:SetPoint("BOTTOM", strip, "BOTTOM", 0, 0)
        y = y + stripH + 8
    end
    local function para(text, color, font, x)
        text = asText(text)
        if not text or text == "" then return end
        local p = P:FS(font or "QGLogBody"); QG.SafeSetText(p, text)
        if color then p:SetTextColor(color[1], color[2], color[3]) else p:SetTextColor(1, 1, 1) end
        if p.SetWordWrap then p:SetWordWrap(true) end
        p:SetPoint("TOPLEFT", x or 0, -y); p:SetWidth(inner - (x or 0))
        y = y + p:GetStringHeight() + 6
        return p
    end

    -- 1.6.4: available quests (clicked from a "!" pin) are not in the
    -- log. Render them from the database instead of the empty
    -- "Pick a quest from the list or the map." placeholder.
    local function chainButton(qid, questName)
        if not QG.ChainMap or not QG:Get("questChain") then return end
        local b = P:detailButton("Quest chain map", function() QG.ChainMap.Show(qid, asText(questName)) end)
        b:SetPoint("TOPLEFT", 0, -y)
        b:SetWidth(math.min(140, inner))
        y = y + 33
    end

    local function drawHelp(qid, inLog)
        local expanded = helpQuest == qid
        local b = P:detailButton(expanded and "Hide quest help" or "Stuck on this quest?", function()
            helpQuest = helpQuest ~= qid and qid or nil
            drawDetails()
        end)
        b:SetPoint("TOPLEFT", 0, -y)
        b:SetWidth(math.min(160, inner))
        if QG.AdventureGoals then
            local goal = P:detailButton("Track as goal", function() QG.AdventureGoals.Open(qid) end)
            local beside = inner >= 303
            goal:SetPoint("TOPLEFT", beside and 168 or 0, -(y + (beside and 0 or 31)))
            goal:SetWidth(math.min(132, inner))
            if not beside then y = y + 31 end
        end
        y = y + 31
        if expanded then para(QG.QuestHelp.Check(qid, inLog), ICE, "QGLogObjective") end
    end

    local function drawAvailable(qid)
        -- Never a blank page: even with no database row we show "Quest <id>"
        -- and "Available, not in your log." If several quests share a "!"
        -- (availableGroup), list all of them on this page.
        local ids, seen = {}, {}
        if type(availableGroup) == "table" then
            for _, id in ipairs(availableGroup) do
                if id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end
            end
        end
        if qid and not seen[qid] then
            -- Keep the clicked quest first if it was not already in the group.
            if #ids == 0 then ids[1] = qid; seen[qid] = true
            else
                -- already listed, or prepend
                local has
                for _, id in ipairs(ids) do if id == qid then has = true end end
                if not has then
                    local rest = ids
                    ids = { qid }
                    for _, id in ipairs(rest) do ids[#ids + 1] = id end
                end
            end
        end
        if #ids == 0 then return false end

        if win.empty then win.empty:Hide() end
        for _, b in ipairs(win.acts) do b:Hide() end

        local first = ids[1]
        local giver = QG.Data and QG.Data.QuestGiverSpot and QG.Data.QuestGiverSpot(first)
        local zone = (giver and giver.zone) or ""
        if win.zoneLabel then
            if QG.Ellipsize and (win.zoneLabel.GetWidth and win.zoneLabel:GetWidth() or 0) > 8 then QG.Ellipsize(win.zoneLabel, zone, win.zoneLabel:GetWidth())
            else QG.SafeSetText(win.zoneLabel, zone) end
        end
        QG.SafeSetText(win.where, "Available")
        y = 2

        if #ids > 1 then
            para("This giver has " .. tostring(#ids) .. " available quests.", GOLD, "QGLogObjective")
        end

        -- Giver name and location once, at the top. Click marks them on the map.
        do
            local gname = giver and giver.name
            local loc
            if giver and giver.x and giver.y then
                loc = string.format("%.1f, %.1f", giver.x * 100, giver.y * 100)
            end
            local line = "Quest giver: " .. (gname or "unknown")
            if zone ~= "" then line = line .. "  ·  " .. zone end
            if loc then line = line .. "  (" .. loc .. ")" end
            local label = para(line, GOLD, "QGLogObjective")
            local h = (label and label.GetStringHeight and label:GetStringHeight()) or 16
            local b = P:BTN()
            b.kind, b.questID = "showGiver", first
            b.tip = function(tt)
                QG.SafeTooltipSetText(tt, "Show the giver on the map", GOLD[1], GOLD[2], GOLD[3])
                if gname then QG.SafeAddLine(tt, gname, 1, 1, 1) end
                QG.SafeAddLine(tt, "Click to mark their location on the map to the left.", 1, 1, 1)
            end
            if label then
                b:SetPoint("TOPLEFT", label, "TOPLEFT", -2, 2)
                b:SetPoint("BOTTOMRIGHT", label, "BOTTOMRIGHT", 2, -2)
            else
                b:SetPoint("TOPLEFT", 0, -y); b:SetSize(inner, h)
            end
        end

        for qi, id in ipairs(ids) do
            if qi > 1 then y = y + 10 end
            local q = QG.Data and QG.Data.GetQuest and QG.Data.GetQuest(id)
            local icon = P:TEX(ICON); icon:SetPoint("TOPLEFT", 0, -y)
            icon:SetTexture(QG.MEDIA .. "qicon_available")
            local qname = asText(q and q.name)
            local title = ((q and q.level and q.level > 0) and ("[" .. q.level .. "] ") or "")
                .. ((qname and qname ~= "") and qname or ("Quest " .. tostring(id)))
            local tt = P:FS("QGLogTitle")
            QG.SafeSetText(tt, title)
            local lvl = (q and (q.level or q.requiredLevel)) or 0
            if U and U() and U().difficultyColor then
                tt:SetTextColor(U().difficultyColor(lvl))
            else
                tt:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
            end
            tt:SetPoint("TOPLEFT", ICON + 6, -y); tt:SetWidth(inner - ICON - 6)
            local ath = (tt.GetStringHeight and tt:GetStringHeight()) or 18
            local ady = math.floor((ath - ICON) / 2 + 0.5)
            icon:ClearAllPoints(); icon:SetPoint("TOPLEFT", 0, -y - ady)
            y = y + math.max(ath, ICON) + 2
            para("Available, not in your log.", GOLD, "QGLogObjective")
            chainButton(id, qname)
            drawHelp(id, false)
            if q and q.requiredLevel and q.requiredLevel > 0 then
                para("Required level: " .. tostring(q.requiredLevel)
                    .. ((q.level and q.level > 0) and ("   ·   Quest level: " .. tostring(q.level)) or ""),
                    SILVER, "QGLogObjective")
            elseif q and q.level and q.level > 0 then
                para("Quest level: " .. tostring(q.level), SILVER, "QGLogObjective")
            end
            local hasProse = q and ((asText(q.objectivesText) ~= nil) or (asText(q.description) ~= nil))
            if q and asText(q.objectivesText) then
                heading(QUEST_OBJECTIVES or "Quest Objectives")
                para(q.objectivesText)
            end
            local objs = (q and q.objectives) or {}
            local drewObj
            if #objs > 0 then
                if not asText(q.objectivesText) then
                    heading(QUEST_OBJECTIVES or "Quest Objectives")
                end
                local OX = 22
                y = y + 2
                for _, obj in ipairs(objs) do
                    local name = obj.text
                    if (not name or name == "") and obj.id and QG.Data then
                        local e
                        if obj.kind == "npc" then e = QG.Data.GetNpc and QG.Data.GetNpc(obj.id)
                        elseif obj.kind == "item" then e = QG.Data.GetItem and QG.Data.GetItem(obj.id)
                        elseif obj.kind == "object" then e = QG.Data.GetObject and QG.Data.GetObject(obj.id)
                        end
                        name = e and e.name
                    end
                    if not name or name == "" then
                        name = (obj.kind or "objective") .. " " .. tostring(obj.id or "")
                    end
                    if obj.count and obj.count > 0 and not tostring(name):find("%d") then
                        name = "0/" .. tostring(obj.count) .. " " .. name
                    end
                    local o = P:FS("QGLogBody"); QG.SafeSetText(o, name)
                    o:SetPoint("TOPLEFT", OX, -y); o:SetWidth(inner - OX)
                    o:SetTextColor(1, 1, 1)
                    local dash = P:FS("QGLogBody"); dash:SetTextColor(1, 1, 1); dash:SetJustifyH("RIGHT"); dash:SetWidth(12); QG.SafeSetText(dash, "-")
                    dash:SetPoint("TOPLEFT", OX - 18, -y)
                    y = y + o:GetStringHeight() + 5
                    drewObj = true
                end
            end
            if q and q.description and q.description ~= "" then
                heading(QUEST_DESCRIPTION or "Description")
                para(q.description)
            end
            if not hasProse then
                para("Full text isn't in the database.", nil, "QGLogObjective")
            end
        end

        details.contentH = math.max(1, y + 8)
        details.child:SetHeight(details.contentH)
        P:finish()
        for i = 1, #itemSlots do itemSlots[i]:Hide() end
        details.update(); details.edges()
        return true
    end

    if logIndex then
        if win.empty then win.empty:Hide() end
        for _, b in ipairs(win.acts) do b:Show() end
    else
        if drawAvailable(id) then
            return
        end
        if win.empty then win.empty:Show() end
        for _, b in ipairs(win.acts) do b:Hide() end
        if win.zoneLabel then QG.SafeSetText(win.zoneLabel, "") end
        QG.SafeSetText(win.where, "")
        P:finish(); for i = 1, #itemSlots do itemSlots[i]:Hide() end
        details.contentH = 1; details.child:SetHeight(1); details.update(); details.edges(); return
    end
    local info = (logIndex and QG.QuestLogInfo and QG.QuestLogInfo(logIndex)) or {}
    -- "Westfall  ·  Quest 4 of 8" (position in the current list order)
    local all, pos, zone = gather(), nil, nil
    for k, q in ipairs(all) do if q.questID == id then pos, zone = k, q.zone end end
    if win.zoneLabel then
        local z = (zone and zone ~= "") and zone or ""
        if z ~= "" and QG.Ellipsize and (win.zoneLabel.GetWidth and win.zoneLabel:GetWidth() or 0) > 8 then
            QG.Ellipsize(win.zoneLabel, z, win.zoneLabel:GetWidth())
        else QG.SafeSetText(win.zoneLabel, z) end
    end
    QG.SafeSetText(win.where, pos and ("Quest " .. pos .. " of " .. #all) or "")
    y = 2
    local tags = U().tagsFor(id, info)
    local complete = QG.QuestIsComplete(id)
    local qi = P:TEX(ICON); qi:SetPoint("TOPLEFT", 0, -y); questIcon(qi, info, complete)
    local t = P:FS("QGLogTitle")
    QG.SafeSetText(t, ((info.level and info.level > 0) and ("[" .. info.level .. "] ") or "") .. (info.title or (QG.QuestTitle and QG.QuestTitle(id)) or "")
        .. (#tags > 0 and (" (" .. table.concat(tags, ", ") .. ")") or ""))
    t:SetTextColor(U().difficultyColor(info.difficultyLevel or info.level))
    if t.SetWordWrap then t:SetWordWrap(true) end
    t:SetPoint("TOPLEFT", ICON + 6, -y); t:SetWidth(inner - ICON - 6)
    local dth = (t.GetStringHeight and t:GetStringHeight()) or 18
    local ddy = math.floor((math.min(dth, 22) - ICON) / 2 + 0.5)
    qi:ClearAllPoints(); qi:SetPoint("TOPLEFT", 0, -y - ddy)
    y = y + math.max(dth, ICON) + 2
    if isGray(info.level) or (info.suggestedGroup or 0) > 1 then
        para(((info.suggestedGroup or 0) > 1 and ("Suggested group: " .. info.suggestedGroup .. "   ") or "") .. (isGray(info.level) and "Low level: little or no experience" or ""), SILVER, "QGLogObjective")
    end
    -- 2.0.0-beta.37: escort / protect quests get a clear gold note.
    if QG.Escort and QG.Escort.IsEscort(id) then
        para(QG.Escort.TEXT, GOLD_TEXT, "QGLogObjective")
    end
    -- 2.0.0-beta.36: the whole chain as steps (names only); falls back
    -- to the old "Next in chain" line when the chain is unknown.
    chainButton(id, info.title or info.name)
    drawHelp(id, true)
    local chain = QG.Chain and QG.Chain.Lines(id)
    if chain then
        para(chain.header, GOLD, "QGLogObjective")
        for _, r in ipairs(chain.rows) do
            para("   " .. r.text, QG.Chain.COLORS[r.status] or SILVER, "QGLogObjective")
        end
        if chain.hint then para(chain.hint, GOLD, "QGLogObjective") end
    elseif QG:Get("mapChainTooltip") and QG.Data and QG.Data.NextQuests then
        local nexts = QG.Data.NextQuests(id)
        local names = {}
        for _, nq in ipairs(nexts or {}) do
            names[#names + 1] = (nq and nq.name) or ("Quest " .. tostring(nq and nq.id or nq))
        end
        if #names > 0 then
            para("Next in chain: " .. table.concat(names, ", "), GOLD, "QGLogObjective")
        end
    end

    pcall(C_QuestLog and C_QuestLog.SetSelectedQuest, id)
    local ok, desc, objText = pcall(GetQuestLogQuestText, logIndex)
    if not ok then desc, objText = nil, nil end
    heading(QUEST_OBJECTIVES or "Quest Objectives")
    if complete then
        para(READY_TO_TURN_IN or "Ready to turn in", GOLD)
        local ok2, ct = pcall(GetQuestLogCompletionText, logIndex)
        if ok2 then para(ct) end
    else
        para(objText)
    end
    -- 1.1.9: objectives in the details body font (same size as the description; they
    -- were a size smaller), white with a dash, green with a tick when done, a little air between lines.
    y = y + 2
    local OX = 22
    for _, obj in ipairs((QG.QuestObjectives and QG.QuestObjectives(id)) or {}) do
        local o = P:FS("QGLogBody"); QG.SafeSetText(o, obj.text or "")
        o:SetPoint("TOPLEFT", OX, -y); o:SetWidth(inner - OX)
        if obj.finished then
            o:SetTextColor(DONE_GREEN[1], DONE_GREEN[2], DONE_GREEN[3])
            local c = P:TEX(17); c:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready"); c:SetPoint("TOPLEFT", OX - 20, -y + 1)
        else
            o:SetTextColor(1, 1, 1)
            local dash = P:FS("QGLogBody"); dash:SetTextColor(1, 1, 1); dash:SetJustifyH("RIGHT"); dash:SetWidth(12); QG.SafeSetText(dash, "-")
            dash:SetPoint("TOPLEFT", OX - 18, -y)
        end
        y = y + o:GetStringHeight() + 5
    end
    heading(QUEST_DESCRIPTION or "Description")
    para(desc)

    local r = rewardData(id, logIndex)
    if #r.choices + #r.fixed > 0 or (r.xp or 0) > 0 or (r.money or 0) > 0 then
        heading(REWARDS or "Rewards")
        -- Blizzard-like layout: a heading on its own line, then a clean
        -- two-column grid of reward items, then "You will also receive:"
        -- on its own line, then fixed items / money / XP. Nothing shares
        -- a line with a heading, and y always advances by a real height
        -- (GetStringHeight can be 0 in a headless harness or at some scales).
        local gap, rowGap, notePad = 10, 10, 10
        local function fsH(fs, fallback)
            local h = fs and fs.GetStringHeight and fs:GetStringHeight() or 0
            if not h or h < 1 then h = fallback or 16 end
            return h
        end
        -- Type labels like "Two-Handed Swords  ·  Two-Handed Weapon"
        -- must fit in full. If a two-column card is too narrow, use
        -- one column per row rather than truncating to "Two-Han...".
        local function typeNeedW(fontSize)
            return 42 * 0.55 * (fontSize or 10) + SLOT_PAD_X + SLOT_ICON + SLOT_ICON_GAP + 8
        end
        local twoW = math.max(120, math.floor((inner - gap) / 2))
        local cols, colW
        if twoW >= typeNeedW(10) then
            cols, colW = 2, twoW
        else
            cols, colW = 1, inner
        end
        local function rewardBoxH(s)
            local nsz = 12
            if s and s.name and s.name.GetFont then
                local _, sz = s.name:GetFont()
                if sz and sz > 0 then nsz = sz end
            end
            local ssz = 10
            if s and s.sub and s.sub.GetFont then
                local _, sz = s.sub:GetFont()
                if sz and sz > 0 then ssz = sz end
            end
            local textH = SLOT_NAME_LINES * nsz * 1.25 + 2 + ssz * 1.3
            return math.max(SLOT_H, SLOT_PAD_Y + math.max(SLOT_ICON, textH) + SLOT_PAD_Y)
        end
        local boxH = rewardBoxH(itemSlots[1])
        local function headingLine(text)
            if not text or text == "" then return end
            local p = P:FS("QGLogObjective")
            p:SetTextColor(1, 1, 1)
            if p.SetWordWrap then p:SetWordWrap(true) end
            QG.SafeSetText(p, text)
            p:SetPoint("TOPLEFT", 0, -y)
            p:SetWidth(inner)
            y = y + fsH(p, 16) + 6
        end
        local function layoutRewardSlot(s, isBest, nameText, subText)
            s:SetSize(colW, boxH)
            s.icon:ClearAllPoints()
            s.icon:SetSize(SLOT_ICON, SLOT_ICON)
            s.icon:SetPoint("TOPLEFT", s, "TOPLEFT", SLOT_PAD_X, -SLOT_PAD_Y)
            local right = isBest and -24 or -8
            local textLeft = SLOT_PAD_X + SLOT_ICON + SLOT_ICON_GAP
            local textW = math.max(20, colW - textLeft - (isBest and 24 or 8))
            local nsz = 12
            if s.name.GetFont then
                local _, sz = s.name:GetFont()
                if sz and sz > 0 then nsz = sz end
            end
            local nameH = SLOT_NAME_LINES * nsz * 1.25
            s.name:ClearAllPoints()
            s.name:SetPoint("TOPLEFT", s, "TOPLEFT", textLeft, -SLOT_PAD_Y)
            s.name:SetPoint("RIGHT", s, "RIGHT", right, 0)
            s.name:SetHeight(nameH)
            if s.name.SetJustifyV then s.name:SetJustifyV("TOP") end
            if s.name.SetWordWrap then s.name:SetWordWrap(true) end
            if s.name.SetMaxLines then pcall(s.name.SetMaxLines, s.name, SLOT_NAME_LINES) end
            if QG.EllipsizeLines then
                QG.EllipsizeLines(s.name, nameText, textW, SLOT_NAME_LINES)
            else
                QG.SafeSetText(s.name, nameText)
            end
            -- Type on its own line, under the two-line name block.
            -- Restore any previously-shrunk font, then never ellipsize.
            if s._subFont and s.sub.SetFont then
                pcall(s.sub.SetFont, s.sub, s._subFont[1], s._subFont[2], s._subFont[3])
            end
            s.sub:ClearAllPoints()
            s.sub:SetPoint("TOPLEFT", s.name, "BOTTOMLEFT", 0, -2)
            s.sub:SetPoint("RIGHT", s, "RIGHT", right, 0)
            if s.sub.SetWordWrap then s.sub:SetWordWrap(false) end
            if s.sub.SetMaxLines then pcall(s.sub.SetMaxLines, s.sub, 1) end
            QG.SafeSetText(s.sub, subText or "")
            if subText and subText ~= "" and s.sub.GetStringWidth then
                local sw = s.sub:GetStringWidth() or 0
                if sw > textW + 0.5 and s.sub.GetFont and s.sub.SetFont then
                    local face, size, flags = s.sub:GetFont()
                    if face and size and size > 8 then
                        pcall(s.sub.SetFont, s.sub, face, math.max(8, size - 2), flags)
                        QG.SafeSetText(s.sub, subText)
                        sw = s.sub:GetStringWidth() or 0
                    end
                end
                -- If a type still will not fit (very long + narrow), wrap
                -- rather than truncate. One-column layout is chosen so
                -- this should not happen on the L window.
                if sw > textW + 0.5 then
                    if s.sub.SetWordWrap then s.sub:SetWordWrap(true) end
                    if s.sub.SetMaxLines then pcall(s.sub.SetMaxLines, s.sub, 2) end
                end
            end
        end
        local function slots(items, best, why)
            local col, rowTop, gridBottom = 0, y, y
            for i, it in ipairs(items) do
                local s = SLOT(details.child)
                s.data = it
                s:SetPoint("TOPLEFT", details.child, "TOPLEFT", col * (colW + gap), -rowTop)
                s.icon:SetTexture(it.texture or 134400)
                if it.isUsable == false then s.icon:SetVertexColor(0.9, 0.2, 0.2) else s.icon:SetVertexColor(1, 1, 1) end
                local qc = it.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.quality]
                if qc and it.quality ~= 0 then s.name:SetTextColor(qc.r, qc.g, qc.b) else s.name:SetTextColor(1, 1, 1) end
                local sub = itemSubtitle(it)
                s.why = why
                setBest(s, best == i)
                layoutRewardSlot(s, best == i, it.name or "", sub)
                QG.SafeSetText(s.count, (it.numItems or 1) > 1 and it.numItems or "")
                if best == i then U().setIcon(s.best, { "PetJournal-FavoritesIcon", "auctionhouse-icon-favorite" }, "Interface\\Common\\ReputationStar") end
                gridBottom = math.max(gridBottom, rowTop + boxH)
                col = col + 1
                if col == cols then
                    col = 0
                    rowTop = gridBottom + rowGap
                end
            end
            -- Anchor whatever follows (the Suggested note, or "You will
            -- also receive:") below the tallest row, with padding.
            y = gridBottom + notePad
            details._rewardGrid = { cols = cols, colW = colW, boxH = boxH, bottom = gridBottom, n = #items }
        end

        local hasMoney = (r.money or 0) > 0 and GetCoinTextureString
        local hasXP = (r.xp or 0) > 0
        local hasAlso = #r.fixed > 0 or hasMoney or hasXP
        if #r.choices > 0 then
            headingLine(#r.choices > 1 and "Choose one of these rewards:" or (REWARD_ITEMS_ONLY or "You will receive:"))
            local best, why, mode
            if #r.choices > 1 then best, why, mode = QG:BestRewardChoice(r.choices) end
            slots(r.choices, best, why)
            if best and why then
                local st = P:TEX(14)
                U().setIcon(st, { "PetJournal-FavoritesIcon", "auctionhouse-icon-favorite" }, "Interface\\Common\\ReputationStar")
                st:SetPoint("TOPLEFT", 0, -y)
                local note = P:FS("QGLogObjective")
                note:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
                if note.SetWordWrap then note:SetWordWrap(true) end
                local whyText = (QG.AsText and QG.AsText(why)) or tostring(why or "")
                QG.SafeSetText(note, (mode == "sell" and "Most gold: " or "Suggested: ") .. whyText .. (QG:Get("smartRewardPick") and QG:Get("autoTurnIn") and ". We will pick this when you turn the quest in." or ". Highlighted when you turn the quest in — you can still choose another."))
                note:SetPoint("TOPLEFT", 18, -y)
                note:SetWidth(inner - 18)
                y = y + math.max(16, fsH(note, 16)) + 8
            end
        end
        if hasAlso then
            if #r.choices > 0 then
                headingLine(REWARD_ITEMS or "You will also receive:")
            elseif #r.fixed > 0 or hasMoney or hasXP then
                headingLine(REWARD_ITEMS_ONLY or "You will receive:")
            end
            if #r.fixed > 0 then
                slots(r.fixed)
            end
            -- Money and XP sit on the line *below* the heading, never
            -- beside it (that is what overlapped "You will also receive:"
            -- with "1,600 Experience" and the "100" coin at his UI scale).
            if hasMoney or hasXP then
                local rowH = 18
                if hasMoney then
                    local m = P:FS("QGLogObjective")
                    m:SetTextColor(1, 1, 1)
                    if m.SetWordWrap then m:SetWordWrap(false) end
                    QG.SafeSetText(m, GetCoinTextureString(r.money))
                    m:SetPoint("TOPLEFT", 0, -y)
                    rowH = math.max(rowH, fsH(m, 16))
                end
                if hasXP then
                    local xp = P:FS("QGLogObjective")
                    xp:SetTextColor(1, 1, 1)
                    xp:SetJustifyH("LEFT")
                    if xp.SetWordWrap then xp:SetWordWrap(false) end
                    QG.SafeSetText(xp, (BreakUpLargeNumbers and BreakUpLargeNumbers(r.xp) or r.xp) .. " Experience")
                    -- Left of the right half, never overlapping the coin.
                    local xOff = hasMoney and math.floor(inner * 0.5) or 0
                    xp:SetPoint("TOPLEFT", xOff, -y)
                    xp:SetWidth(inner - xOff)
                    rowH = math.max(rowH, fsH(xp, 16))
                end
                y = y + rowH + 8
            end
        end
    end
    P:finish()
    for i = nSlot + 1, #itemSlots do itemSlots[i]:Hide() end
    details.contentH = math.max(1, y + 8)
    details.child:SetHeight(details.contentH)
    details.update(); details.edges()
    QG.SafeSetText(win.trackBtn, isTracked(id) and "Untrack" or "Track")
    local pushable = C_QuestLog and C_QuestLog.IsPushableQuest and C_QuestLog.IsPushableQuest(id)
    win.shareBtn:SetEnabled(pushable and IsInGroup() and true or false)
end

showDetails = function(questID, group, keepMap)
    if questID ~= current then helpQuest = nil end
    current = questID
    -- beta.33: the quest you open is the map's active quest (in-log only)
    if QG.SetActiveQuest and questID and not group then
        local idx = C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(questID)
        if idx and idx > 0 then QG.SetActiveQuest(questID) end
    end
    availableGroup = group
    -- Opening a quest from the map should reveal the details pane.
    if listIsCollapsed() then
        charDB().listCollapsed = false
        if applyLayout then applyLayout() end
    end
    if details then details.scrollTo(0) end
    if win then win:SetPage("details") end
    refreshList()
    if QG.LogMap and QG.LogMap.ShowQuest then QG.LogMap:ShowQuest(questID, keepMap) end
    if QG.MapIcons and QG.MapIcons.RefreshLog then QG.MapIcons:RefreshLog() end
end

-- beta.33: party progress arrived; redraw the list if it is open.
function QG.RefreshQuestLogList()
    if win and win.IsShown and win:IsShown() and refreshList then refreshList() end
end

QG:On("GUIDE_STEP", function()
    if QG:Get("guideQuestLog") == true then QG.RefreshQuestLogList() end
end)
QG:On("SETTING_CHANGED", function(key)
    if key == "guideQuestLog" or key == "*" then QG.RefreshQuestLogList() end
end)

-- Focus for the map: only when the details page is showing a quest, so
-- the list view still paints every mark in the zone.
function QG.GetSelectedQuest()
    if not current then return nil end
    if win and win:IsShown() and win.page == "details" then return current end
    return nil
end

-- Draw the details page for a quest (in-log or available-from-DB) without
-- requiring a click or a shown window. The 5,768-quest SetText sweep uses
-- this. group is an optional list of quest IDs sharing a "!" giver.
function QG.RenderQuestDetails(questID, group)
    if not questID then return false, "no quest" end
    if not win then
        -- First render runs the usual OnShow setup, then hides the window.
        QG:OpenQuestLog()
        if buildReady then win:Hide() end
    end
    if not buildReady then return false, "quest log unavailable" end
    current = questID
    availableGroup = group
    win.page = "details"
    if details and details.scrollTo then details.scrollTo(0) end
    local ok, err = pcall(drawDetails, true)
    if not ok then
        if QG.NoteInitError then QG:NoteInitError("quest details", err) end
        return false, err
    end
    return true
end

applyScale = function()
    if not win then return end
    local uh = (UIParent and UIParent.GetHeight and UIParent:GetHeight()) or H
    local uw = (UIParent and UIParent.GetWidth and UIParent:GetWidth()) or W
    uh, uw = tonumber(uh) or H, tonumber(uw) or W
    local height = win:GetHeight()
    local fit = math.min((uh - 60) / math.max(H, height), (uw - 40) / W)
    if not fit or fit ~= fit or fit <= 0 then fit = 1 end
    win:SetScale(math.max(0.4, math.min(QG:Get("questLogScale") or 1, fit)))
end

------------------------------------------------------------------------
-- Filter: a purple LITA panel button that opens the game's own menu
-- (MenuUtil on newer clients, UIDropDownMenu on classic-era clients).
------------------------------------------------------------------------
local FILTERS = { { "ready", "Ready to turn in" }, { "progress", "In progress" }, { "dungeon", "Dungeon and raid" }, { "gray", "Low level" } }
local SORTS = { { "zone", "Zone" }, { "level", "Level" }, { "distance", "Distance" }, { "xp", "Experience" } }
local function makeFilter(parent)
    local d = charDB
    local function toggleCleanup()
        cleanupReview = not cleanupReview
        refreshList()
    end
    local legacy
    local function openLegacy(owner)
        if not legacy then
            legacy = CreateFrame("Frame", "QuestingGateLogFilter", parent, "UIDropDownMenuTemplate")
            legacy:Hide()
            UIDropDownMenu_Initialize(legacy, function(_, level)
                local function add(t) UIDropDownMenu_AddButton(t, level) end
                add({ text = "Cleanup review", isNotRadio = true,
                    checked = function() return cleanupReview end, func = toggleCleanup })
                add({ text = "Show", isTitle = true, notCheckable = true })
                for _, f in ipairs(FILTERS) do
                    add({ text = f[2], isNotRadio = true, keepShownOnClick = true, checked = function() return d().filters[f[1]] end,
                        func = function() d().filters[f[1]] = not d().filters[f[1]] or nil; refreshList() end })
                end
                add({ text = "Sort by", isTitle = true, notCheckable = true })
                for _, s in ipairs(SORTS) do
                    add({ text = s[2], checked = function() return d().sort == s[1] end, func = function() d().sort = s[1]; refreshList() end })
                end
            end, "MENU")
        end
        ToggleDropDownMenu(1, nil, legacy, owner, 0, 0)
    end
    local b
    b = QG:LitaButton(parent, FILTER or "Filter", 76, TOOL_H, function(self)
        if MenuUtil and MenuUtil.CreateContextMenu then
            local ok = pcall(MenuUtil.CreateContextMenu, self, function(_, root)
                root:CreateCheckbox("Cleanup review", function() return cleanupReview end, toggleCleanup)
                root:CreateDivider()
                root:CreateTitle("Show")
                for _, f in ipairs(FILTERS) do
                    root:CreateCheckbox(f[2], function() return d().filters[f[1]] end,
                        function() d().filters[f[1]] = not d().filters[f[1]] or nil; refreshList() end)
                end
                root:CreateDivider()
                root:CreateTitle("Sort by")
                for _, s in ipairs(SORTS) do
                    root:CreateRadio(s[2], function() return d().sort == s[1] end, function() d().sort = s[1]; refreshList() end)
                end
            end)
            if ok then return end
        end
        if UIDropDownMenu_Initialize and ToggleDropDownMenu then openLegacy(self) end
    end, "purple", "down", "QGLogButton")
    if QG.LogButtonWidth then b:SetWidth(QG.LogButtonWidth(b)) end
    b.tip = function(t) QG.SafeTooltipSetText(t, "Filter and sort", 1, 1, 1) end
    return b
end

------------------------------------------------------------------------
-- Building the window: LITA frame (QG:Decorate) + LITA widgets
------------------------------------------------------------------------
local function savePos()
    local l, t = win:GetLeft(), win:GetTop()
    if l and t then charDB().pos = { l, t } end
end
local function applyPos()
    win:ClearAllPoints()
    local p = charDB().pos
    if p then win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2])
    else win:SetPoint("CENTER", UIParent, "CENTER", 0, 10) end
end

-- 2.0.0-beta.33.1: like the game's own quest log and watch frame, the
-- window sits beside the tracker, never on top of it. If the window
-- covers the tracker it slides sideways for this opening (your saved
-- spot is kept). Only on a screen too narrow for both does the tracker
-- draw above the window while it is open.
local function num(v)
    if v == nil or (QG.IsSecret and QG.IsSecret(v)) or type(v) ~= "number" then return nil end
    return v
end
local trackerRaisePending = false
local function trackerRaise(tr, on)
    if QG._inCombat or (InCombatLockdown and InCombatLockdown()) then trackerRaisePending = true; return end
    if not tr or not tr.SetFrameStrata then return end
    if on and not tr.qgRaised then
        tr.qgRaised = true; tr:SetFrameStrata("DIALOG")
    elseif not on and tr.qgRaised then
        tr.qgRaised = nil; tr:SetFrameStrata("LOW")
    end
end
local function clearOfTracker()
    local tr = _G.QuestingGateTracker
    if not win then return false end
    if not (tr and tr.IsShown and tr:IsShown()) then trackerRaise(tr, false); return false end
    local ws, ts = num(win:GetEffectiveScale()), num(tr:GetEffectiveScale())
    local us = num(UIParent:GetEffectiveScale()) or 1
    local wl, wr, wt, wb = num(win:GetLeft()), num(win:GetRight()), num(win:GetTop()), num(win:GetBottom())
    local tl, tR, tt, tb = num(tr:GetLeft()), num(tr:GetRight()), num(tr:GetTop()), num(tr:GetBottom())
    if not (ws and ts and wl and wr and wt and wb and tl and tR and tt and tb) then return false end
    wl, wr, wt, wb = wl * ws, wr * ws, wt * ws, wb * ws        -- screen pixels
    tl, tR, tt, tb = tl * ts, tR * ts, tt * ts, tb * ts
    local function overlaps(l, r) return r > tl and l < tR and wt > tb and wb < tt end
    if not overlaps(wl, wr) then trackerRaise(tr, false); return false end
    local gap, edge = 12 * us, 8 * us
    local screenW = (num(UIParent:GetRight()) or 0) * us
    local width = wr - wl
    local newL
    if (tl + tR) / 2 >= (wl + wr) / 2 then
        newL = math.max(edge, tl - gap - width)          -- tracker on the right: slide left
    else
        newL = math.min(screenW - edge - width, tR + gap) -- tracker on the left: slide right
        if newL < edge then newL = edge end
    end
    win:ClearAllPoints()
    win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", newL / ws, wt / ws)
    trackerRaise(tr, overlaps(newL, newL + width))
    return true
end
QG.QuestLogClearOfTracker = function()
    if win and win.IsShown and win:IsShown() then return clearOfTracker() end
    return false
end

local function makeAtlas(parent)
    local panel = inset(parent)
    panel:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", MARGIN, MARGIN)
    panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -MARGIN, MARGIN)
    if panel.qgInsetBorder and QG.NineSlice then
        panel.qgInsetBorder:Hide()
        QG:NineSlice(panel, "atlas_band_brass", 23, 23, "OVERLAY", 1)
    end
    local field = QG.SafeCreateTexture(panel, nil, "BACKGROUND", nil, -5)
    field:SetTexture(QG.MEDIA .. "atlas_engraved_header")
    field:SetPoint("TOPLEFT", 7, -7)
    field:SetPoint("BOTTOMRIGHT", -7, 7)
    field:SetVertexColor(0.49, 0.42, 0.59)
    local landscape = QG.SafeCreateTexture(panel, nil, "ARTWORK", nil, -4)
    landscape:SetPoint("BOTTOMLEFT", 9, 9)
    landscape:SetSize(180, 111)
    landscape:SetTexture(QG.MEDIA .. "approved_atlas_left")
    local rimScene = QG.SafeCreateTexture(panel, nil, "ARTWORK", nil, -4)
    rimScene:SetPoint("BOTTOMRIGHT", -10, 9)
    rimScene:SetSize(64, 121)
    rimScene:SetTexture(QG.MEDIA .. "approved_atlas_right")
    local veil = QG.SafeCreateTexture(panel, nil, "ARTWORK", nil, -3)
    veil:SetAllPoints(landscape)
    veil:SetTexture(QG.MEDIA .. "atlas_paint_fade")
    local separator = QG.SafeCreateTexture(panel, nil, "ARTWORK", nil, -1)
    separator:SetTexture(QG.MEDIA .. "atlas_paint_jewel")
    separator:SetSize(20, 124)
    separator:SetPoint("TOPLEFT", 402, -19)
    local compass = QG.SafeCreateTexture(panel, nil, "ARTWORK", nil, -2)
    compass:SetTexture(QG.MEDIA .. "atlas_compass")
    compass:SetSize(72, 72)
    compass:SetPoint("TOPLEFT", 22, -31)
    local title = QG:LitaButton(panel, "Where to quest next", 272, 32, function()
        if QG.Planner and QG.Planner.ShowRecommendations then QG.Planner.ShowRecommendations() end
    end, "gold", nil, "QGFontQuest")
    title:SetPoint("TOPLEFT", 108, -22)
    local fold = QG:LitaButton(panel, "Fold", 86, 24, function()
        local saved = charDB()
        saved.atlasCollapsed = not saved.atlasCollapsed
        if applyLayout then applyLayout() end
    end, "black", nil, "QGLogButton")
    fold:SetPoint("TOPRIGHT", -12, -6)

    local summary = QG.CreateFontString(panel, "OVERLAY", "QGFontObjective")
    summary:SetPoint("TOPLEFT", 110, -67)
    summary:SetWidth(300)
    summary:SetWordWrap(true)
    summary:SetJustifyH("LEFT")
    local note = QG.CreateFontString(panel, "OVERLAY", "QGFontHelp")
    note:SetPoint("TOPLEFT", summary, "BOTTOMLEFT", 0, -10)
    note:SetWidth(300)
    note:SetHeight(36)
    note:SetWordWrap(true)
    if note.SetJustifyV then note:SetJustifyV("TOP") end
    note:SetJustifyH("LEFT")
    local estimateNote = "Estimated quest XP. Travel time is not included."

    local cards = {}
    for i = 1, 2 do
        local card = inset(panel)
        card:SetPoint("TOPLEFT", 421 + (i - 1) * 421, -22)
        card:SetSize(405, 120)
        if card.qgInsetBorder and QG.NineSlice then
            card.qgInsetBorder:Hide()
            QG:NineSlice(card, "atlas_hub_brass", 18, 23, "BORDER", 1)
        end
        card.art = QG.SafeCreateTexture(card, nil, "ARTWORK")
        card.art:SetPoint("TOPLEFT", 12, -12)
        card.art:SetSize(112, 96)
        card.art:SetTexCoord(0.16, 0.84, 0, 1)
        card.title = QG.CreateFontString(card, "OVERLAY", "QGLogTitle")
        card.title:SetPoint("TOPLEFT", 136, -16)
        card.title:SetWidth(245)
        card.title:SetJustifyH("LEFT")
        card.title:SetWordWrap(false)
        goldText(card.title)
        card.count = QG.CreateFontString(card, "OVERLAY", "QGLogObjective")
        card.count:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)
        card.count:SetWidth(245)
        card.count:SetJustifyH("LEFT")
        local show = QG:LitaButton(card, "Show on map", 154, 27, function()
            local planner = QG.Planner
            if card.hub and planner and planner.ShowOnMap and not planner.ShowOnMap(card.hub) then
                QG:Print("Couldn't open that area on the quest map.")
            end
        end, "gold", nil, "QGFontQuest")
        show:SetPoint("BOTTOMLEFT", 136, 14)
        cards[i] = card
    end
    -- Keep the fold control above the second card's border.
    fold:SetFrameLevel(cards[2]:GetFrameLevel() + 12)

    function panel:Refresh()
        local folded = charDB().atlasCollapsed
        local caption = folded and "Expand" or "Fold"
        if fold.SetText then fold:SetText(caption) else QG.SafeSetText(fold.label, caption) end
        summary:SetShown(not folded)
        note:SetShown(not folded)
        landscape:SetShown(not folded)
        rimScene:SetShown(not folded)
        veil:SetShown(not folded)
        compass:SetShown(not folded)
        separator:SetShown(not folded)
        title:ClearAllPoints()
        title:SetPoint("TOPLEFT", folded and 16 or 108, folded and -4 or -22)
        local planner = QG.Planner
        local hubs, progress = {}, nil
        if not folded and planner then
            hubs = planner.Hubs and planner.Hubs() or {}
            progress = planner.QuestsToLevelText and planner.QuestsToLevelText()
            if not progress and planner.TimeToLevelText then progress = planner.TimeToLevelText() end
            local ready = QG.Data and QG.Data.indexed
            if ready and #hubs == 0 then
                QG.SafeSetText(summary, "No suitable areas found for your character.")
                QG.SafeSetText(note, progress or "")
            else
                QG.SafeSetText(summary, progress or (not ready and "Quest information is still loading."
                    or "Areas with quests you can pick up now."))
                QG.SafeSetText(note, estimateNote)
            end
        end
        for i, card in ipairs(cards) do
            local hub = hubs[i]
            card.hub = hub
            card:SetShown(hub ~= nil)
            if hub then
                local label, description = planner.HubLine(hub)
                QG.SafeSetText(card.title, label or "")
                QG.SafeSetText(card.count, description or "")
                local art, square = planner.HubArtwork(hub.mapID)
                card.art:SetTexture(QG.MEDIA .. (art or "atlas_compass"))
                card.art:ClearAllPoints()
                if art then
                    card.art:SetPoint("TOPLEFT", 12, -12)
                    card.art:SetSize(112, 96)
                    card.art:SetTexCoord(square and 0 or 0.16, square and 1 or 0.84, 0, 1)
                else
                    card.art:SetPoint("TOPLEFT", 40, -31)
                    card.art:SetSize(58, 58)
                    card.art:SetTexCoord(0, 1, 0, 1)
                end
            end
        end
    end
    return panel
end

local function buildUnsafe()
    local f = CreateFrame("Frame", "QuestingGateQuestLog", UIParent)
    win = f
    win:Hide()
    win:SetSize(W, H)
    win:SetFrameStrata("HIGH")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePos() end)
    applyPos()
    -- the approved LITA frame: black marble, gold rails, jewel corners, medallion, plaque
    QG:Decorate(win, { scale = 0.5, title = "Quest Log", crestSize = 110, titleFont = "QGLogPlaque", titleColor = GOLD_TEXT })
    local engraving = QG.SafeCreateTexture(win, nil, "BACKGROUND", nil, 0)
    engraving:SetTexture(QG.MEDIA .. "atlas_engraved_header")
    engraving:SetPoint("TOPLEFT", 12, -12)
    engraving:SetPoint("TOPRIGHT", -12, -12)
    engraving:SetHeight(TOP_BAR + MAP_TOOL_H - 10)
    engraving:SetVertexColor(0.62, 0.61, 0.64)
    win.close = QG:LitaClose(win, 28, function() win:Hide() end)
    win.close:SetPoint("CENTER", win, "TOPRIGHT", -37, -39)
    win.close:SetFrameLevel(win:GetFrameLevel() + 20)
    if QG.LitaHelp then
        win.help = QG:LitaHelp(win, 28)
        win.help:SetPoint("RIGHT", win.close, "LEFT", -6, 0)
        win.help:SetFrameLevel(win:GetFrameLevel() + 20)
        win.help.tip = function(tt)
            QG.SafeTooltipSetText(tt, "Quest Log", 1, 1, 1)
            QG.SafeAddLine(tt, "The list is on the right. Click a quest for its details, then Back (or right-click, or Escape) to return. Browse searches every quest, NPC or item. Hide list gives the map the full window. This window never opens the game's own map or quest log.", 1, 1, 1, true)
        end
    end

    -- map (left): toolbar row, gold inset, footer
    mapInset = inset(win)
    mapInset:SetPoint("TOPLEFT", MARGIN, -MAP_TOP)
    mapInset:SetSize(MAP_W + 6, MAP_H + 6)
    QG.LogMap:Build(win, mapInset, MARGIN, -TOP_BAR, MAP_W + 6, function(id) QG:OpenQuestLog(id, { keepMap = true }) end, MAP_TOOL_H)
    QG.LogMap.onPinsChanged = function() if win and win:IsShown() then refreshList() end end
    -- 2.0.0-beta.13: no coordinate readout here. Forever already shows
    -- coordinates under the minimap. Hide list stays in this footer.
    -- 2.0.0-beta.22: the "Game map" button is gone. Our L window is
    -- the quest log; it does not open the native map. RareScanner's
    -- pins now appear on this map. Hide list stays, always visible.
    local listToggle = QG:LitaButton(win, "Hide list", 90, TOOL_H, function()
        local d = charDB()
        d.listCollapsed = not d.listCollapsed
        if applyLayout then applyLayout() end
    end, "black", nil, "QGLogButton")
    listToggle:SetPoint("TOPLEFT", mapInset, "BOTTOMLEFT", 16, -5)
    if QG.LogButtonWidth then listToggle:SetWidth(QG.LogButtonWidth(listToggle)) end
    listToggle.tip = function(tt)
        QG.SafeTooltipSetText(tt, "Hide or show the quest list", 1, 1, 1)
        QG.SafeAddLine(tt, "Hides the list so the map can use the rest of this window. Opening a quest from the map brings the list back.", 1, 1, 1, true)
    end
    win.listToggle = listToggle
    local hint = QG.CreateFontString(win, "OVERLAY", "QGLogHelp")
    -- Vertically centred on the Hide-list button, right-aligned to the map.
    hint:SetPoint("RIGHT", mapInset, "BOTTOMRIGHT", -8, 0)
    hint:SetPoint("TOP", listToggle, "TOP")
    hint:SetPoint("BOTTOM", listToggle, "BOTTOM")
    if hint.SetJustifyV then hint:SetJustifyV("MIDDLE") end
    hint:SetTextColor(ICE[1], ICE[2], ICE[3])
    QG.SafeSetText(hint, "Click a zone to zoom in  ·  Right-click to zoom out")

    -- list / details panel (right)
    listInset = inset(win)
    listInset:SetPoint("TOPLEFT", mapInset, "TOPRIGHT", GAP, MAP_TOP - TOP_BAR)
    listInset:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -MARGIN, MARGIN)
    win.atlas = makeAtlas(win)
    win.atlas:Hide()

    applyLayout = function()
        if not (win and mapInset) then return end
        local collapsed = listIsCollapsed()
        local showAtlas = not collapsed and win.page ~= "details" and QG:Get("nextHub") and QG.Planner ~= nil
        local reserved = showAtlas and (charDB().atlasCollapsed and ATLAS_FOLDED_H or ATLAS_H) or 0
        if win:GetHeight() ~= H + reserved then
            win:SetHeight(H + reserved)
            applyScale()
        end
        win.atlas:SetShown(showAtlas and true or false)
        if showAtlas then
            win.atlas:SetHeight(reserved - 6)
            win.atlas:Refresh()
        end
        local mapW = MAP_W_OPEN
        if collapsed then mapW = MAP_W_OPEN + GAP + LIST_W_OPEN end
        MAP_W, LIST_W = mapW, (collapsed and 0 or LIST_W_OPEN)
        mapInset:SetSize(mapW + 6, MAP_H + 6)
        if QG.LogMap and QG.LogMap.Relayout then
            QG.LogMap:Relayout(mapW + 6)
        end
        if listInset then
            if collapsed then
                -- Clear the right-side anchor so a hidden inset cannot
                -- keep the map from growing; re-anchor when shown.
                listInset:Hide()
                if listInset.ClearAllPoints then listInset:ClearAllPoints() end
            else
                listInset:ClearAllPoints()
                listInset:SetPoint("TOPLEFT", mapInset, "TOPRIGHT", GAP, MAP_TOP - TOP_BAR)
                listInset:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -MARGIN, MARGIN + reserved)
                listInset:Show()
            end
        end
        local btn = win.listToggle
        if btn then
            local label = collapsed and "Show list" or "Hide list"
            if btn.label and QG.SafeSetText then
                if QG.EnsureFont then QG.EnsureFont(btn.label) end
                QG.SafeSetText(btn.label, label)
            elseif btn.SetText then
                pcall(btn.SetText, btn, label)
            end
            if QG.LogButtonWidth then btn:SetWidth(QG.LogButtonWidth(btn)) end
        end
        -- Hint sits at the map's bottom-right; keep it clear of the
        -- wider map when the list is hidden.
        if hint and hint.ClearAllPoints then
            hint:ClearAllPoints()
            hint:SetPoint("RIGHT", mapInset, "BOTTOMRIGHT", -8, 0)
            if win.listToggle then
                hint:SetPoint("TOP", win.listToggle, "TOP")
                hint:SetPoint("BOTTOM", win.listToggle, "BOTTOM")
            end
            if hint.SetJustifyV then hint:SetJustifyV("MIDDLE") end
        end
    end
    -- Honor a saved collapse from a previous session.
    if listIsCollapsed() then applyLayout() end

    -- quest list page: search + filter, count + bar, rule, list
    local listPage = CreateFrame("Frame", nil, listInset)
    listPage:SetAllPoints()
    local sok, sb = pcall(CreateFrame, "EditBox", "QuestingGateLogSearch", listPage, "SearchBoxTemplate")
    if not sok or not sb then sb = CreateFrame("EditBox", "QuestingGateLogSearch", listPage, "InputBoxTemplate") end
    if sb.SetAutoFocus then sb:SetAutoFocus(false) end
    sb:SetHeight(20)                                   -- 1.1.9: native-size search box
    if QG.SafeSetFontObject then QG.SafeSetFontObject(sb, "QGLogObjective")
    elseif sb.SetFontObject then sb:SetFontObject("QGLogObjective") end
    if sb.Instructions then
        if QG.SafeSetFontObject then QG.SafeSetFontObject(sb.Instructions, "QGLogHint")
        elseif sb.Instructions.SetFontObject then sb.Instructions:SetFontObject("QGLogHint") end
        if sb.Instructions.SetWordWrap then sb.Instructions:SetWordWrap(false) end
    end
    if sb.Instructions then
        QG.SafeSetText(sb.Instructions, "Search quests")       -- 2.0.0-beta.31: the 440-wide list shows this in full
        if sb.Instructions.ClearAllPoints and sb.Instructions.SetPoint then
            sb.Instructions:ClearAllPoints()
            sb.Instructions:SetPoint("LEFT", sb, "LEFT", 22, 0)
            sb.Instructions:SetPoint("RIGHT", sb, "RIGHT", -20, 0)
        end
        if sb.Instructions.SetJustifyH then sb.Instructions:SetJustifyH("LEFT") end
    end
    sb:HookScript("OnTextChanged", function() refreshList() end)
    local filter = makeFilter(listPage)
    filter:SetPoint("TOPRIGHT", listPage, "TOPRIGHT", -18, -18)
    local browse = QG:LitaButton(listPage, "Browse", 80, TOOL_H, function()
        if QG.Explore and QG.Explore.Toggle then QG.Explore.Toggle() end
    end, "black", nil, "QGLogButton")
    browse:SetPoint("RIGHT", filter, "LEFT", -8, 0)
    browse:SetWidth(QG.LogButtonWidth and QG.LogButtonWidth(browse) or 80)
    browse.tip = function(t)
        QG.SafeTooltipSetText(t, "Browse", 1, 1, 1)
        QG.SafeAddLine(t, "Search any quest, NPC or item, or list this zone's quests. /qg browse", 1, 1, 1, true)
    end
    QG:On("TEXT_SCALED", function()
        if QG.LogButtonWidth then
            browse:SetWidth(QG.LogButtonWidth(browse))
            if filter and QG.LogButtonWidth then filter:SetWidth(QG.LogButtonWidth(filter)) end
        end
        if win.layoutListChrome then win.layoutListChrome() end
    end)
    sb:SetPoint("LEFT", listPage, "TOPLEFT", 20, -18 - TOOL_H / 2)
    sb:SetPoint("RIGHT", browse, "LEFT", -12, 0)
    QG:LitaInputSkin(sb, 8, 4)
    win.search = sb
    -- Filter pills sit under the search row and toggle the same
    -- filters as the Filter menu. Four short labels fit the 440-wide
    -- list on one row; they wrap rather than clip if the pane is
    -- narrower. The Filter button is kept (sort + the same filters,
    -- and the QA harness clicks it by name).
    local pillSpecs = { { "ready", "Ready" }, { "progress", "Progress" }, { "dungeon", "Dungeon" }, { "gray", "Low" } }
    local pills, prevPill = {}, nil
    if QG.LitaPill then
        for _, spec in ipairs(pillSpecs) do
            local key, label = spec[1], spec[2]
            local pb = QG:LitaPill(listPage, label, function()
                local d = charDB()
                d.filters[key] = not d.filters[key] or nil
                if win.syncPills then win.syncPills() end
                refreshList()
            end, "QGLogButtonSmall")
            pb.filterKey = key
            pb:SetHeight(22)
            pills[#pills + 1] = pb
            prevPill = pb
        end
        function win.syncPills()
            local d = charDB()
            for _, pb in ipairs(pills) do
                if pb.SetSelected then pb:SetSelected(d.filters[pb.filterKey] and true or false) end
            end
        end
        win.syncPills()
    end
    local qlabel = QG.CreateFontString(listPage, "OVERLAY", "QGLogQuest")
    goldText(qlabel); QG.SafeSetText(qlabel, "Quests")
    win.count = QG.CreateFontString(listPage, "OVERLAY", "QGLogCount")
    win.count:SetJustifyH("RIGHT")
    local bar = CreateFrame("Frame", nil, listPage)
    bar:SetHeight(14)
    QG.ThreeSlice(bar, "BACKGROUND", 0, "input", 0, 40 / 64, 20, 256, 7)
    local fill = QG.SafeCreateTexture(bar, nil, "ARTWORK")
    fill:SetTexture(QG.MEDIA .. "bar_fill"); fill:SetPoint("TOPLEFT", 2, -2); fill:SetPoint("BOTTOMLEFT", 2, 2)
    function win.setBar(frac)
        local w = math.max(0, (bar:GetWidth() - 4) * math.max(0, math.min(1, frac or 0)))
        fill:SetWidth(math.max(1, w)); fill:SetShown(w >= 1)
    end
    local rule = QG:GoldDivider(listPage, 6)
    list = makeScroll(listPage)
    -- 2.0.0-beta.31: pills wrap onto a second row when they cannot
    -- fit the inner width, and the Quests bar / list follow. Nothing
    -- is clipped at the inset edge, and pills are never shrunk below
    -- the width their label needs inside the bevel.
    function win.layoutListChrome()
        local pw = (listPage.GetWidth and listPage:GetWidth()) or 0
        if not pw or pw < 50 then pw = LIST_W or LIST_W_OPEN end
        local inner = math.max(80, pw - 32)
        local startY = 18 + TOOL_H + 6
        local x, yOff, gap, ph = 0, 0, 6, 22
        if QG.LitaPill and pills and #pills > 0 then
            for _, pb in ipairs(pills) do
                local mw = (pb.FittedWidth and pb:FittedWidth()) or (pb.GetWidth and pb:GetWidth()) or 70
                if pb.SetWidth then pb:SetWidth(mw) end
                if x > 0 and x + mw > inner then
                    x = 0
                    yOff = yOff + ph + 4
                end
                pb:ClearAllPoints()
                pb:SetPoint("TOPLEFT", listPage, "TOPLEFT", 16 + x, -(startY + yOff))
                x = x + mw + gap
            end
        end
        local pillsH = (QG.LitaPill and pills and #pills > 0) and (yOff + 22) or 0
        local ROW = -(18 + TOOL_H + 6 + pillsH + 10)
        qlabel:ClearAllPoints(); qlabel:SetPoint("LEFT", listPage, "TOPLEFT", 18, ROW)
        win.count:ClearAllPoints(); win.count:SetPoint("RIGHT", listPage, "TOPRIGHT", -16, ROW)
        bar:ClearAllPoints()
        bar:SetPoint("LEFT", listPage, "TOPLEFT", 80, ROW)
        bar:SetPoint("RIGHT", listPage, "TOPRIGHT", -80, ROW)
        rule:ClearAllPoints()
        rule:SetPoint("TOPLEFT", listPage, "TOPLEFT", 16, ROW - 14)
        rule:SetPoint("TOPRIGHT", listPage, "TOPRIGHT", -16, ROW - 14)
        list:ClearAllPoints()
        list:SetPoint("TOPLEFT", listPage, "TOPLEFT", 16, ROW - 22)
        list:SetPoint("BOTTOMRIGHT", listPage, "BOTTOMRIGHT", -36, 18)
    end
    win.layoutListChrome()
    if listPage.SetScript then
        listPage:SetScript("OnSizeChanged", function()
            if win.layoutListChrome then win.layoutListChrome() end
        end)
    end
    listPool = makePool(list.child, onListButton)
    -- 1.1.9: rows are never hidden (1.1.8 hid cut rows, which left empty gaps at the top
    -- and bottom). Scrolling moves in whole rows instead, so the top edge is always flush;
    -- a row cut by the bottom edge sinks into the soft fade. The snap stops are the row
    -- tops (plus extra stops inside any row taller than the view), and the scroll child is
    -- padded so the last stop is reachable: at the very end the list ends with a row
    -- flush at the top and only the genuine end of the list below.
    function list.clipRows()
        local rows = listPool.rows or {}
        local vh = list:GetHeight() or 0
        local content = list.contentH or 0
        local snaps = { 0 }
        for _, r in ipairs(rows) do
            local t = math.max(0, math.floor(r.top + 0.5))
            if t > snaps[#snaps] + 4 then table.insert(snaps, t) end
            local b = r.bottom or r.top
            if vh > 80 and (b - t) > vh then
                local s2 = t + (vh - 40)
                while s2 < b - (vh - 40) do table.insert(snaps, math.floor(s2)); s2 = s2 + (vh - 40) end
            end
        end
        -- last stop: the first row top at or past "content - view" (none needed if it all fits)
        local last = 0
        if content > vh then
            last = snaps[#snaps]
            for _, p in ipairs(snaps) do if p >= content - vh - 0.5 then last = p; break end end
        end
        for k = #snaps, 1, -1 do if snaps[k] > last then table.remove(snaps, k) end end
        list.snaps = snaps
        list.child:SetHeight(math.max(1, content, last + vh))
        list.update()
        local off = list:GetVerticalScroll() or 0
        local n = list.nearest(off)
        if math.abs(n - off) > 0.5 then list.scrollTo(n) else list.edges() end
    end
    list:HookScript("OnSizeChanged", function() list.clipRows() end)

    -- details page: Back + position, scrolling details, Track / Share / Abandon
    local detPage = CreateFrame("Frame", nil, listInset)
    detPage:SetAllPoints()
    -- No parchment. The list inset's dark-stone dialog background shows
    -- through (same as the quest list). QuestBG is ivory, which breaks
    -- the no-ivory rule, and on Forever SetTexture also resets the
    -- texture to its native (~narrow) size, so body text ran off the
    -- strip onto the black. Body text is pure white, headers gold,
    -- wrapped to the full panel width.
    if QG.PassMouse then QG.PassMouse(detPage) end
    detPage:Hide()
    local back = QG:LitaButton(detPage, BACK or "Back", 72, TOOL_H, function() win:SetPage("list") end, "black", "left", "QGLogButton")
    back:SetPoint("TOPLEFT", detPage, "TOPLEFT", 18, -18)
    back.tip = function(t) QG.SafeTooltipSetText(t, "Back to the quest list", 1, 1, 1); QG.SafeAddLine(t, "Right-click the page or press Escape too.", ICE[1], ICE[2], ICE[3], true) end
    -- Zone name in polished gold, next to Back; "Quest N of M" (or
    -- "Available") in icy silver on the right — same toolbar row as
    -- the list's Search / Browse / Filter.
    win.zoneLabel = QG.CreateFontString(detPage, "OVERLAY", "QGLogQuest")
    goldText(win.zoneLabel)
    if win.zoneLabel.SetWordWrap then win.zoneLabel:SetWordWrap(false) end
    win.where = QG.CreateFontString(detPage, "OVERLAY", "QGLogHelp")
    win.where:SetPoint("RIGHT", detPage, "TOPRIGHT", -18, -18 - TOOL_H / 2); win.where:SetJustifyH("RIGHT")
    win.where:SetTextColor(ICE[1], ICE[2], ICE[3])
    if win.where.SetWordWrap then win.where:SetWordWrap(false) end
    win.zoneLabel:SetPoint("LEFT", back, "RIGHT", 10, 0)
    win.zoneLabel:SetPoint("RIGHT", win.where, "LEFT", -10, 0)
    win.zoneLabel:SetJustifyH("LEFT")
    -- Fading gold divider under the toolbar, matching the list page.
    local detRule = QG:GoldDivider(detPage, 6)
    detRule:SetPoint("TOPLEFT", detPage, "TOPLEFT", 16, -18 - TOOL_H - 8)
    detRule:SetPoint("TOPRIGHT", detPage, "TOPRIGHT", -16, -18 - TOOL_H - 8)
    details = makeScroll(detPage)
    -- Same 8px from the rule to the content as the list (rule at ROW-14, list at ROW-22).
    details:SetPoint("TOPLEFT", detPage, "TOPLEFT", 16, -18 - TOOL_H - 16)
    details:SetPoint("BOTTOMRIGHT", detPage, "BOTTOMRIGHT", -36, 18 + 26 + 10)
    details.topFade = true                             -- 1.1.9: soft top edge while scrolled
    details:EnableMouse(true)
    details:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then win:SetPage("list") end end)
    detPool = makePool(details.child, function(self)
        if self.kind == "showGiver" and self.questID and QG.LogMap and QG.LogMap.ShowQuest then
            QG.LogMap:ShowQuest(self.questID)
        end
    end)
    win.empty = QG.CreateFontString(detPage, "OVERLAY", "QGLogQuest"); silverText(win.empty)
    win.empty:SetPoint("CENTER"); QG.SafeSetText(win.empty, "Pick a quest from the list or the map.")

    local function detailButtonWidth()
        local pw = (detPage.GetWidth and detPage:GetWidth()) or LIST_W_OPEN
        if not pw or pw < 80 then pw = LIST_W_OPEN end
        local bw = math.floor((pw - 24 - 20) / 3)
        if bw < 54 then bw = 54 end
        if 3 * bw + 44 > pw then bw = math.max(50, math.floor((pw - 44) / 3)) end
        return bw
    end
    local bw = detailButtonWidth()
    local function act(text, color, fn) return QG:LitaButton(detPage, text, bw, 26, fn, color, nil, "QGLogButtonBig") end
    local function layoutDetailButtons()
        local w = detailButtonWidth()
        for _, b in ipairs(win.acts or {}) do
            if b and b.SetWidth then b:SetWidth(w) end
        end
    end
    win.layoutDetailButtons = layoutDetailButtons
    win.trackBtn = act(TRACK_QUEST_ABBREV or "Track", "blue", function(self, button)
        if button == "RightButton" then
            if current and QG.TomTom and QG.TomTom.Send then QG.TomTom.Send(current) end
            return
        end
        if current then setTracked(current, not isTracked(current)); drawDetails() end
    end)
    win.trackBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    win.shareBtn = act(SHARE_QUEST_ABBREV or "Share", "purple", function()
        if current and QG.TrackerMenu and QG.TrackerMenu.Share then QG.TrackerMenu.Share(current) end
    end)
    win.abandonBtn = act(ABANDON_QUEST_ABBREV or "Abandon", "crimson", nil)
    win.trackBtn:SetPoint("BOTTOMLEFT", detPage, "BOTTOMLEFT", 12, 12)
    win.shareBtn:SetPoint("LEFT", win.trackBtn, "RIGHT", 10, 0)
    win.abandonBtn:SetPoint("LEFT", win.shareBtn, "RIGHT", 10, 0)
    win.trackBtn.tip = function(t)
        QG.SafeTooltipSetText(t, "Show or hide this quest in the tracker", 1, 1, 1)
        QG.SafeAddLine(t, "Right-click: send one waypoint to TomTom, if it's installed. This is not a multi-quest route.", 1, 1, 1)
    end
    win.shareBtn.tip = function(t)
        if win.shareBtn:IsEnabled() then QG.SafeTooltipSetText(t, "Share with your group", 1, 1, 1)
        elseif IsInGroup() then QG.SafeTooltipSetText(t, "This quest can't be shared", 1, 1, 1)
        else QG.SafeTooltipSetText(t, "Join a group to share", 1, 1, 1) end
    end
    local armed
    win.abandonBtn:SetScript("OnClick", function(self)
        if not current then return end
        if armed ~= current then
            armed = current; QG.SafeSetText(self, "Sure?")
            QG.SafeAfter(3, function() if armed then armed = nil; QG.SafeSetText(self, ABANDON_QUEST_ABBREV or "Abandon") end end)
            return
        end
        armed = nil; QG.SafeSetText(self, ABANDON_QUEST_ABBREV or "Abandon")
        -- Reuse the tracker menu's verified selection and combat guard.
        -- A failed guard or Lua call leaves the current details available.
        if QG.TrackerMenu and QG.TrackerMenu.Abandon and QG.TrackerMenu.Abandon(current) then
            current = nil; win:SetPage("list")
        end
    end)
    win.abandonBtn.tip = function(t) QG.SafeTooltipSetText(t, "Abandon quest (click twice)", 1, 0.4, 0.4) end
    win.acts = { win.trackBtn, win.shareBtn, win.abandonBtn }
    if details and details.HookScript then
        details:HookScript("OnSizeChanged", function()
            if layoutDetailButtons then layoutDetailButtons() end
            if win and win.page == "details" and drawDetails then pcall(drawDetails, true) end
        end)
    end
    if detPage and detPage.HookScript then
        detPage:HookScript("OnSizeChanged", function()
            if layoutDetailButtons then layoutDetailButtons() end
        end)
    end

    -- No tabs: the list opens a quest's details; Back / right-click / Escape return.
    -- 1.6.2: use Show/Hide (SetShown is missing on some 1.12-style clients).
    -- Back lives on detPage, so it is only visible in the details view.
    -- Opening with no selected quest never falls through to details.
    function win:SetPage(page)
        if page ~= "list" and page ~= "details" then page = "list" end
        if page == "details" and not current then page = "list" end
        self.page = page
        if applyLayout then applyLayout() end
        if page == "list" then
            listPage:Show()
            detPage:Hide()
            availableGroup = nil
            for _, b in ipairs(win.acts) do b:Hide() end
            if win.empty then win.empty:Hide() end
        else
            listPage:Hide()
            detPage:Show()
            local ok, err = pcall(drawDetails)
            if not ok then
                if QG.NoteInitError then QG:NoteInitError("quest details", err) end
                if win.empty then
                    win.empty:Show()
                    if win.empty.SetText then
                        QG.SafeSetText(win.empty, "Couldn't draw this page. The rest of the addon is still running.")
                    end
                end
            end
        end
        if win.escProxy then
            if self:IsShown() then win.escProxy:Show() else win.escProxy:Hide() end
        end
    end

    -- Escape: from Details go back to the list, from the list close the window
    local esc = CreateFrame("Frame", "QuestingGateQuestLogEsc", UIParent)
    esc:Hide()
    tinsert(UISpecialFrames, "QuestingGateQuestLogEsc")
    esc:SetScript("OnHide", function()
        if not win:IsShown() then return end
        if win.page == "details" then
            win:SetPage("list")
            QG.SafeAfter(0, function() if win:IsShown() then esc:Show() end end)
        else
            win:Hide()
        end
    end)
    win.escProxy = esc

    win:SetScript("OnShow", function(self)
        -- Return the shared canvas before laying out L or asking for My Zone.
        if QG.CloseMapWindow then QG:CloseMapWindow() end
        -- 1.6.2: Put the list on screen first so a later error (map, scale,
        -- gather) can never leave the details page's "Back + Pick a quest"
        -- sitting on top of an un-drawn list. Don't auto-select the first
        -- quest — that leftover made a later open look like details.
        self:SetPage("list")
        pcall(applyScale)
        -- beta.33.1: back to your spot, then step clear of the tracker
        if not (self.IsDragging and self:IsDragging()) then pcall(applyPos); pcall(clearOfTracker) end
        esc:Show()
        if not self.openingQuest then
            pcall(function()
                QG.LogMap:OpenLogZone()
            end)
            pcall(refreshList)
        end
        if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.IG_QUEST_LOG_OPEN) end
    end)
    win:SetScript("OnHide", function()
        esc:Hide()
        -- beta.33.1: full opacity next time; the tracker goes back to its layer
        if win.SetAlpha then win:SetAlpha(1) end
        trackerRaise(_G.QuestingGateTracker, false)
        if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.IG_QUEST_LOG_CLOSE) end
        if QG.Compat and QG.Compat.HideRarePins then
            pcall(QG.Compat.HideRarePins, QG.Compat)
        end
    end)
    win:SetPage("list")
    win:Hide()
end

-- xpcall so a chrome or pin error becomes a captured diagnostic
-- instead of a silent "Lua Taint: QuestingGate" (Forever's default
-- handler) and a half-built window. Named frame is kept if we fail
-- mid-way, so we do not CreateFrame the same name twice.
local function build()
    if win then return end
    local ok, err = xpcall(buildUnsafe, function(e)
        local stack = ""
        if debugstack then
            local s_ok, s = pcall(debugstack, 2)
            if s_ok and type(s) == "string" then stack = s end
        elseif debug and debug.traceback then
            local s_ok, s = pcall(debug.traceback)
            if s_ok and type(s) == "string" then stack = s end
        end
        return tostring(e) .. (stack ~= "" and ("\n" .. stack) or "")
    end)
    buildReady = ok
    if not ok then
        -- A named frame cannot be recreated safely until reload.
        if win and win.Hide then pcall(win.Hide, win) end
        if QG.NoteInitError then QG:NoteInitError("QuestLog", err) end
        if QG.DiagDump then QG.DiagDump("questlog_build") end
    end
end

-- 2.0.0: the M window borrows the one map canvas, so it needs the log built.
function QG.BuildQuestLog()
    if not win then build() end
    if buildReady then return win end
end

function QG:OpenQuestLog(questID, extra)
    -- Our window always replaces the game's quest log. We never call
    -- the original ToggleQuestLog / OpenQuestLog from here.
    if not QG.BuildQuestLog() then return false end
    local raw = extra and (extra.members or extra)
    local group
    if type(raw) == "table" then
        local ids, seen = {}, {}
        for _, v in ipairs(raw) do
            local id = v
            if type(v) == "table" then id = v.questId or v.id end
            id = tonumber(id)
            if id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end
        end
        if #ids > 0 then group = ids end
    end
    -- Showing the log first returns the shared canvas from the World Map.
    -- Run the same selection path for a hidden log and an already open log.
    if not win:IsShown() then
        win.openingQuest = questID ~= nil
        win:Show()
        win.openingQuest = nil
    end
    if not win:IsShown() then return false end
    if questID then showDetails(questID, group, extra and extra.keepMap) end
    return true
end

-- Only report success once the shared map accepted the destination.
function QG:OpenQuestLogMap(mapID)
    if not mapID or self:OpenQuestLog() == false then return false end
    local map = self.LogMap
    if not (map and map.SetMap and map.GetMapID) then return false end
    local ok = pcall(map.SetMap, map, mapID)
    return ok and map:GetMapID() == mapID
end

function QG:OpenDungeonPackingList(dungeon)
    if not dungeon then return false end
    if self.Dungeons and self.Dungeons.ShowPackingList then
        return self.Dungeons.ShowPackingList(dungeon) ~= nil
    end
    if not self.BuildQuestLog() then return false end
    local saved = charDB()
    saved.folded[DUNGEON_KEY] = nil
    saved.folded["__qgDgOpen:" .. dungeon.key] = true
    if listIsCollapsed() then
        saved.listCollapsed = false
        applyLayout()
    end
    win:SetPage("list")
    win.search:SetText("")
    self:OpenQuestLog()
    refreshList()
    local offset = dungeonRows[dungeon.key]
    if offset then list.scrollTo(offset) end
    return offset ~= nil
end

function QG:ToggleQuestLog()
    if buildReady and win:IsShown() then
        win:Hide()
        return true
    end
    return self:OpenQuestLog()
end

-- The L key runs ToggleQuestLog from Blizzard's secure binding path.
-- 1.6.2 replaced the global (`_G.ToggleQuestLog = ourToggleQuestLog`).
-- That taints the secure binding and is the leading suspect for the
-- login "blocked from an action only available to the Blizzard UI"
-- popup that still fired on 1.6.2. We never assign that global.
--
-- 1.7.2: On Forever (and modern retail), ToggleQuestLog does not open a
-- standalone QuestLogFrame. It calls OpenQuestLog, which ShowUIPanel's
-- QuestMapFrame's parent — WorldMapFrame — titled "Map & Quest Log".
-- 1.6.3–1.7.1 only SetAlpha(0) on QuestLogFrame / QuestMapFrame, so the
-- parent window stayed on screen behind ours ("hitting L brings up both").
-- L hands off to the Questing Gate log when it can open. Leave the
-- original panel visible when the replacement cannot be built.
-- M opens the Questing Gate World Map unless the player disables that
-- replacement. L still opens Questing Gate. Both use secure hooks rather
-- than replacing bindings, and native panel changes wait out combat.
--
-- hooksecurefunc cannot swallow the original, so Blizzard's log still
-- opens for a moment and we close it after a successful handoff.
-- The optional "Toggle Questing Gate log" binding and /qg log open
-- our log directly.
-- We do not use SetOverrideBinding / SetOverrideBindingClick to steal L.
BINDING_NAME_QUESTINGGATE_TOGGLELOG = "Toggle Questing Gate log"
function QuestingGate_ToggleLogBinding()
    if QG.ToggleQuestLog then QG:ToggleQuestLog() end
end

local hookedToggle, hookedWorldMap, fromToggle, fromWorldMap = false, false, false, false
local blizzHooks = {}
local pendingDismiss = {}

-- Standalone quest-log frames (Classic / older clients). The combined
-- Forever "Map & Quest Log" is WorldMapFrame, found via QuestMapFrame's
-- parent. 2.0.0-beta: an M-key OnShow also dismisses that combined panel.
local STANDALONE_LOG_NAMES = {
    "QuestLogFrame", "QuestLogExFrame", "ClassicQuestLog", "QuestLogDetailFrame",
    "QuestLogPopupDetailFrame", "QuestWizard", "QuestLogPanel",
}

local function inCombat()
    return QG._inCombat or (InCombatLockdown and InCombatLockdown())
end

local function restoreBlizz(f)
    if not f then return end
    if inCombat() then pendingDismiss[f] = true; return end
    if f.SetAlpha then pcall(f.SetAlpha, f, 1) end
    if f.EnableMouse then pcall(f.EnableMouse, f, true) end
end

-- Forever / modern retail: OpenQuestLog does
--   ShowUIPanel(QuestMapFrame:GetParent())
-- and that parent is WorldMapFrame ("Map & Quest Log").
-- Classic has no QuestMapFrame; L opens QuestLogFrame alone.
local function combinedMapQuestPanel()
    local qmf = _G.QuestMapFrame
    if type(qmf) == "table" and qmf.GetParent then
        local p = qmf:GetParent()
        if type(p) == "table" and p ~= UIParent and p.IsShown then
            return p
        end
    end
    return nil
end

local function isUnder(f, ancestor)
    if not f or not ancestor then return false end
    if f == ancestor then return true end
    local seen, guard = {}, 0
    local p = f
    while p and guard < 12 do
        if seen[p] then break end
        seen[p] = true
        if p == ancestor then return true end
        p = p.GetParent and p:GetParent()
        guard = guard + 1
    end
    return false
end

local function standaloneLogFrames()
    local t, panel = {}, combinedMapQuestPanel()
    for _, n in ipairs(STANDALONE_LOG_NAMES) do
        local f = _G[n]
        if type(f) == "table" and f.IsShown and not isUnder(f, panel) then
            t[#t + 1] = f
        end
    end
    return t
end

-- Close a Blizzard quest-log panel without tainting the L binding.
-- Out of combat: restore visibility, then HideUIPanel (or :Hide).
-- In combat: leave the native frame untouched; finish closing after combat.
-- We never call HideUIPanel / :Hide in combat.
local function dismissBlizz(f, mapOnly)
    if not f or (mapOnly and not QG:Get("mapWindowEnabled")) then return end
    if inCombat() then
        -- Do not alter protected native frame interaction during lockdown.
        if pendingDismiss[f] ~= true then pendingDismiss[f] = mapOnly and "map" or true end
        return
    end
    pendingDismiss[f] = nil
    restoreBlizz(f)
    if HideUIPanel then pcall(HideUIPanel, f) end
    if f.IsShown and f:IsShown() and f.Hide then pcall(f.Hide, f) end
end

-- Hide only the native QUEST LOG half of "Map & Quest Log", leaving
-- the world map itself up. Used when Shift+M leaves the game's map
-- up. Combat-safe: never Hide in combat.
local pendingSide = {}
local function dismissQuestLogSide()
    local qmf = _G.QuestMapFrame
    if not qmf then return end
    -- Do not Hide a parent WorldMapFrame here.
    if inCombat() then
        pendingSide[qmf] = true
        return
    end
    pendingSide[qmf] = nil
    if qmf.SetAlpha then pcall(qmf.SetAlpha, qmf, 1) end
    if qmf.Hide then pcall(qmf.Hide, qmf) end
end

local function dismissOpenedByToggleQuestLog()
    local panel = combinedMapQuestPanel()
    if panel and panel.IsShown and panel:IsShown() then
        dismissBlizz(panel)
    end
    for _, f in ipairs(standaloneLogFrames()) do
        if f:IsShown() then dismissBlizz(f) end
    end
end

-- OnShow can run inside a native quest-log call. Give the quest hooks
-- time to handle it before treating this as a standalone map open.
function QG._onGameMapShown(self)
    if not QG:Get("mapWindowEnabled") then return end
    local function finish2()
        if not QG:Get("mapWindowEnabled") or fromToggle or fromWorldMap then return end
        if not self:IsShown() or pendingDismiss[self] then return end
        if win and win:IsShown() then return end
        if QG.OpenMapWindow and not (QG.MapWindow and QG.MapWindow.frame and QG.MapWindow.frame:IsShown()) then
            if QG:OpenMapWindow() ~= false then dismissBlizz(self, true) end
        end
    end
    local function finish()
        if fromToggle or fromWorldMap then return end
        if C_Timer and C_Timer.After then C_Timer.After(0, finish2) else finish2() end
    end
    if fromToggle or fromWorldMap then return end
    if C_Timer and C_Timer.After then C_Timer.After(0, finish) else finish() end
end

local function hookBlizzOnShow()
    local panel = combinedMapQuestPanel()
    if panel and panel.HookScript and not blizzHooks[panel] then
        blizzHooks[panel] = true
        pcall(panel.HookScript, panel, "OnShow", function(self) QG._onGameMapShown(self) end)
    end
    -- Classic-style clients have a separate frame for the world map.
    local wmf = _G.WorldMapFrame
    if wmf and wmf.HookScript and not blizzHooks[wmf] then
        blizzHooks[wmf] = true
        pcall(wmf.HookScript, wmf, "OnShow", function(self) QG._onGameMapShown(self) end)
    end
    -- Standalone Classic quest log: give the toggle hook first chance
    -- to handle the open before taking over a directly shown frame.
    for _, f in ipairs(standaloneLogFrames()) do
        if not blizzHooks[f] and f.HookScript then
            blizzHooks[f] = true
            pcall(f.HookScript, f, "OnShow", function(self)
                local function finish()
                    if QG._showGameMap or fromToggle or fromWorldMap or not self:IsShown() then return end
                    if QG:Get("questLog") and QG:OpenQuestLog() then dismissBlizz(self) end
                end
                if C_Timer and C_Timer.After then C_Timer.After(0, finish) else finish() end
            end)
        end
    end
end

local function hookToggleWorldMap()
    if hookedWorldMap then return end
    if type(_G.ToggleWorldMap) ~= "function" or not hooksecurefunc then return end
    hookedWorldMap = true
    -- Same pattern as ToggleQuestLog: original still runs (hooksecurefunc
    -- cannot swallow it), we dismiss Blizzard's panel and toggle ours.
    -- 2.0.0: M (and the minimap's map button, which calls ToggleWorldMap)
    -- opens our World Map when the replacement is enabled.
    hooksecurefunc("ToggleWorldMap", function()
        if not QG:Get("mapWindowEnabled") then return end
        QG._showGameMap = false
        fromWorldMap = true
        local panel = combinedMapQuestPanel() or _G.WorldMapFrame
        dismissBlizz(panel, true)
        if QG.ToggleMapWindow then QG:ToggleMapWindow() else QG:ToggleQuestLog() end
        local function finish()
            if QG._showGameMap then
                dismissQuestLogSide()
                fromWorldMap = false
                return
            end
            dismissBlizz(panel, true)
            fromWorldMap = false
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0, finish)
        else
            finish()
        end
    end)
end

local hookedOpenWorldMap = false
local function hookOpenWorldMap()
    if hookedOpenWorldMap or type(_G.OpenWorldMap) ~= "function" or not hooksecurefunc then return end
    hookedOpenWorldMap = true
    hooksecurefunc("OpenWorldMap", function(mapID)
        if not QG:Get("mapWindowEnabled") then return end
        fromWorldMap = true
        local panel = combinedMapQuestPanel() or _G.WorldMapFrame
        dismissBlizz(panel, true)
        local id = tonumber(mapID)
        if QG.OpenMapWindow then QG:OpenMapWindow(id) end
        local function finish()
            dismissBlizz(panel, true)
            fromWorldMap = false
        end
        if C_Timer and C_Timer.After then C_Timer.After(0, finish) else finish() end
    end)
end

local function hookToggleQuestLog()
    hookBlizzOnShow()
    hookToggleWorldMap()
    hookOpenWorldMap()
    if hookedToggle then return end
    if type(_G.ToggleQuestLog) ~= "function" or not hooksecurefunc then return end
    hookedToggle = true
    hooksecurefunc("ToggleQuestLog", function()
        fromToggle = true
        local handled = QG:Get("questLog") and QG:ToggleQuestLog()
        if handled then dismissOpenedByToggleQuestLog() end
        local function finish()
            -- Some clients show the panel on the next frame.
            if handled then dismissOpenedByToggleQuestLog() end
            fromToggle = false
        end
        if C_Timer and C_Timer.After then C_Timer.After(0, finish) else finish() end
    end)
    -- Some clients call OpenQuestLog/ShowQuestLog inside ToggleQuestLog.
    -- Defer those hooks so a single L press still toggles only once.
    local function afterNativeOpen(questID)
        if not QG:Get("questLog") then return end
        if QG._showGameMap then dismissQuestLogSide(); return end
        local function finish()
            if QG._showGameMap or fromToggle or fromWorldMap then return end
            if QG:OpenQuestLog(questID) then dismissOpenedByToggleQuestLog() end
        end
        if C_Timer and C_Timer.After then C_Timer.After(0, finish) else finish() end
    end
    if type(_G.OpenQuestLog) == "function" then
        hooksecurefunc("OpenQuestLog", afterNativeOpen)
    end
    if type(_G.ShowQuestLog) == "function" then
        hooksecurefunc("ShowQuestLog", function() afterNativeOpen() end)
    end
    if type(_G.QuestMapFrame_OpenToQuestDetails) == "function" then
        hooksecurefunc("QuestMapFrame_OpenToQuestDetails", function(questID)
            if not QG:Get("questLog") then return end
            if not QG:OpenQuestLog(questID) then return end
            local function dismiss()
                if not QG._showGameMap then dismissOpenedByToggleQuestLog() end
                dismissQuestLogSide()
            end
            dismiss()
            if C_Timer and C_Timer.After then C_Timer.After(0, dismiss) end
        end)
    end
end

-- Hook at file load (ToggleQuestLog exists after FrameXML) and again
-- at login in case the frame was not created yet.
hookToggleQuestLog()
QG:On("LOGIN", hookToggleQuestLog)
QG:On("SETTING_CHANGED", function(key)
    if (key == "mapWindowEnabled" or key == "*") and not QG:Get("mapWindowEnabled") then
        for f, reason in pairs(pendingDismiss) do
            if reason == "map" then pendingDismiss[f] = nil end
        end
    end
    if key == "questLog" or key == "*" then
        -- Older saved variables do not control native hook registration.
        hookToggleQuestLog()
    end
end)
QG:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    -- Tracker's combat flag may be cleared by a later handler for this event.
    -- Reconcile on the next frame, using the window's current visibility.
    local function finish()
        if inCombat() then return end
        if trackerRaisePending then
            trackerRaisePending = false
            if win and win.IsShown and win:IsShown() then clearOfTracker()
            else trackerRaise(_G.QuestingGateTracker, false) end
        end
        local list = {}
        for f, reason in pairs(pendingDismiss) do
            if reason ~= "map" or QG:Get("mapWindowEnabled") then list[#list + 1] = f end
        end
        for k in pairs(pendingDismiss) do pendingDismiss[k] = nil end
        for _, f in ipairs(list) do dismissBlizz(f) end
        for f in pairs(pendingSide) do
            pendingSide[f] = nil
            dismissQuestLogSide()
        end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, finish) else finish() end
end)
QG:On("SETTING_CHANGED", function(key)
    if key == "questLogScale" or key == "*" then applyScale() end
    if win and win:IsShown() then
        if (key == "nextHub" or key == "*") and applyLayout then applyLayout(); refreshList()
        elseif key == "dungeonPackingLog" then refreshList()
        elseif key == "questChain" then drawDetails() end
    end
end)
QG:RegisterEvent("UI_SCALE_CHANGED", function() applyScale() end)
QG:RegisterEvent("DISPLAY_SIZE_CHANGED", function() applyScale() end)
QG:On("TEXT_SCALED", function() if win and win:IsShown() then refreshList(); drawDetails() end end)

local pendingRefresh, lastListRefresh = false, nil
local function coldCanvasShown()
    return QG.MapCanvasShown and QG.MapCanvasShown()
        and not (QG.Data and QG.Data.IsReady and QG.Data.IsReady())
end
local function queue()
    -- Coalesce list updates and cold-provider native pins. M can own
    -- the shared canvas while the quest list itself is hidden.
    if pendingRefresh or not ((win and win:IsShown()) or coldCanvasShown()) then return end
    pendingRefresh = true
    local now = GetTime and GetTime()
    local delay = now and (lastListRefresh and math.max(0, 0.40 - (now - lastListRefresh)) or 0) or 0.40
    QG.SafeAfter(delay, function()
        pendingRefresh = false
        local logShown, refreshNative = win and win:IsShown(), coldCanvasShown()
        if not logShown and not refreshNative then return end
        lastListRefresh = GetTime and GetTime() or nil
        if logShown then refreshList(); drawDetails() end
        if refreshNative then QG.LogMap:RefreshPins() end
    end)
end
QG:On("QUEST_XP_UPDATED", queue)
for _, ev in ipairs({ "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "QUEST_ACCEPTED", "ZONE_CHANGED_NEW_AREA", "GET_ITEM_INFO_RECEIVED", "GROUP_ROSTER_UPDATE" }) do
    QG:RegisterEvent(ev, queue)
end

local function questLeftLog(id)
    if id and id == current then
        current, availableGroup, helpQuest = nil, nil, nil
        if win and win:IsShown() and win.page == "details" then win:SetPage("list") end
    end
    queue()
end
QG:RegisterEvent("QUEST_REMOVED", questLeftLog)
QG:RegisterEvent("QUEST_TURNED_IN", questLeftLog)

-- Bag changes can alter a displayed packing list without changing the quest log.
local function queuePackingList()
    if win and win.page == "list" and not listIsCollapsed() and QG.Dungeons and QG.Dungeons.Enabled() then
        queue()
    end
end
QG:RegisterEvent("BAG_UPDATE_DELAYED", queuePackingList)
QG:RegisterEvent("PLAYER_LEVEL_UP", queuePackingList)
QG:On("DATA_READY", function()
    queuePackingList()
    if win and win:IsShown() and win.atlas and win.atlas:IsShown() then queue() end
end)
