-- A session-only report draft. Nothing is sent or read from diagnostics.
local _, QG = ...
local Feedback = {}
QG.Feedback = Feedback

local kinds = {
    {label = "Bug report", fields = {"Steps to reproduce", "Expected result", "What happened"}},
    {label = "Feature request", fields = {"What are you trying to do?", "What would you like?", "What happens today? (optional)"}},
    {label = "Other feedback", fields = {"Context", "What would you like to share?", "Anything else? (optional)"}},
}
local function metadata(value)
    value = QG.Plain(value)
    if type(value) == "number" then value = tostring(value) end
    if type(value) == "string" and #value <= 48 and value:match("^%d[%w.%-]*$") then return value end
    return "unavailable"
end

local function plainText(value)
    value = QG.Plain(value)
    if type(value) ~= "string" then return "" end
    return (value:gsub("\r\n", "\n"):gsub("\r", "\n"):gsub("[%z\1-\8\11\12\14-\31\127]", "")
        :gsub("^%s+", ""):gsub("%s+$", ""))
end

function Feedback.Format(kind, values)
    local spec = kinds[kind]
    if not spec then return nil, "Choose a report type." end
    values = type(values) == "table" and values or {}
    local fields = {}
    for i, title in ipairs(spec.fields) do
        local value = plainText(values[i])
        if value == "" and (kind == 1 or i < 3) then
            return nil, "Complete “" .. title .. "” before previewing."
        end
        if value ~= "" then
            fields[#fields + 1] = (title:gsub(" %(optional%)$", "")) .. "\n" .. value
        end
    end
    local version, build, interface
    if GetBuildInfo then
        local ok, clientVersion, clientBuild, _, clientInterface = pcall(GetBuildInfo)
        if ok then version, build, interface = clientVersion, clientBuild, clientInterface end
    end
    return table.concat({
        "Questing Gate feedback — " .. spec.label,
        "Questing Gate: " .. metadata(QG.VERSION),
        "WoW client: " .. metadata(version) .. " (build " .. metadata(build) .. ", interface " .. metadata(interface) .. ")",
        "",
        table.concat(fields, "\n\n"),
    }, "\n")
end

local window
local function build()
    local W, H = 592, 520
    local f = CreateFrame("Frame", "QuestingGateFeedback", UIParent)
    f:SetSize(W, H)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    QG:Decorate(f, {
        scale = 0.3, title = "Questing Gate feedback", crest = false,
        titleFont = "QGLogPlaque", titleColor = QG.COLORS.goldText,
    })
    local close = QG:LitaClose(f, 20, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", -12, -10)
    local function label(parent, text, font)
        local fs = QG:Label(parent, text, font)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
        return fs
    end
    local hint = label(f, "", "QGSetHelp")
    hint:SetPoint("TOPLEFT", 26, -49)
    hint:SetPoint("TOPRIGHT", -26, -49)
    local compose = CreateFrame("Frame", nil, f)
    compose:SetPoint("TOPLEFT", 24, -106)
    compose:SetPoint("BOTTOMRIGHT", -24, 58)
    local category, previewText = 1, ""
    local typeButtons, labels, fields = {}, {}, {}
    local function choose(i)
        category = i
        for j, entry in ipairs(typeButtons) do entry:SetActive(i == j) end
        for j, fs in ipairs(labels) do QG.SafeSetText(fs, kinds[i].fields[j]) end
    end
    for i, entry in ipairs(kinds) do
        local tab = QG:LitaTab(compose, entry.label, 151, 26, function() choose(i) end, "QGSetButton")
        if i == 1 then tab:SetPoint("TOPLEFT")
        else tab:SetPoint("LEFT", typeButtons[i - 1], "RIGHT", 8, 0) end
        typeButtons[i] = tab
    end
    local function textBox(parent, key, maxLetters, inset)
        local scroll = CreateFrame("ScrollFrame", "QuestingGateFeedback" .. key .. "Scroll", parent, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 8, -7)
        scroll:SetPoint("BOTTOMRIGHT", -28, 7)
        if QG.LitaScrollBar then pcall(QG.LitaScrollBar, QG, scroll) end
        local box = CreateFrame("EditBox", nil, scroll)
        box:SetMultiLine(true)
        box:SetSize(W - inset, 20)
        box:SetAutoFocus(false)
        QG.SafeSetFontObject(box, "QGSetLabel")
        box:SetMaxLetters(maxLetters)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        scroll:SetScrollChild(box)
        if scroll.EnableMouseWheel then scroll:EnableMouseWheel(true) end
        local measurement = label(scroll, "", "QGSetLabel")
        measurement:SetWidth(W - inset)
        measurement:Hide()
        local function fit()
            QG.SafeSetText(measurement, (QG.SafeGetText(box) or "") .. " ")
            box:SetHeight(math.max(scroll:GetHeight(), measurement:GetStringHeight() + 6))
            if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
        end
        scroll:HookScript("OnSizeChanged", fit)
        box:SetScript("OnTextChanged", fit)
        box:SetScript("OnCursorChanged", function(_, _, y, _, cursorHeight)
            local top = math.max(0, -y)
            local current = scroll:GetVerticalScroll()
            local visible = scroll:GetHeight()
            local target = top < current and top or top + cursorHeight - visible
            if top < current or target > current then scroll:SetVerticalScroll(math.max(0, target)) end
        end)
        fit()
        return box, scroll
    end
    for i = 1, 3 do
        local y = -38 - (i - 1) * 99
        local fs = label(compose, "", "QGSetLabel")
        fs:SetPoint("TOPLEFT", 2, y)
        fs:SetPoint("TOPRIGHT", -2, y)
        labels[i] = fs
        local well = QG:LitaWell(compose)
        well:SetPoint("TOPLEFT", 0, y - 22)
        well:SetPoint("TOPRIGHT", 0, y - 22)
        well:SetHeight(67)
        fields[i] = textBox(well, "Field" .. i, 1000, 86)
        local input = fields[i]
        input:SetScript("OnTabPressed", function(self)
            local backwards = IsShiftKeyDown and IsShiftKeyDown()
            local nextIndex = (i - 1 + (backwards and -1 or 1)) % #fields + 1
            self:ClearFocus()
            fields[nextIndex]:SetFocus()
        end)
    end
    local preview = QG:LitaWell(f)
    preview:SetPoint("TOPLEFT", 24, -106)
    preview:SetPoint("BOTTOMRIGHT", -24, 58)
    local output, outputScroll = textBox(preview, "Preview", 15000, 86)
    output:HookScript("OnTextChanged", function(self, userInput)
        if userInput then self:SetText(previewText) end
    end)
    local status = label(f, "", "QGSetHelp")
    status:SetPoint("BOTTOMLEFT", 26, 47)
    status:SetPoint("BOTTOMRIGHT", -26, 47)
    local edit, selectAll, clear, showPreview
    local function mode(isPreview)
        compose:SetShown(not isPreview)
        preview:SetShown(isPreview)
        showPreview:SetShown(not isPreview)
        clear:SetShown(not isPreview)
        edit:SetShown(isPreview)
        selectAll:SetShown(isPreview)
        if isPreview then
            QG.SafeSetText(hint, "Review the report and remove private details before sharing. Select the text and use Ctrl+C to copy it. Questing Gate never submits it.")
        else
            output:ClearFocus()
            output:SetText("")
            previewText = ""
            QG.SafeSetText(hint, "Describe the issue or idea without character names or private details. Your draft lasts until reload or logout, and nothing is sent.")
        end
        QG.SafeSetText(status, "")
    end
    showPreview = QG:LitaButton(f, "Preview report", 142, 26, function()
        local values = {}
        for i, input in ipairs(fields) do values[i] = QG.SafeGetText(input) end
        local report, errorText = Feedback.Format(category, values)
        if not report then QG.SafeSetText(status, errorText); return end
        for _, input in ipairs(fields) do input:ClearFocus() end
        previewText = report
        mode(true)
        output:SetText(report)
        outputScroll:SetVerticalScroll(0)
    end, "purple")
    showPreview:SetPoint("BOTTOMLEFT", 24, 17)
    clear = QG:LitaButton(f, "Clear draft", 112, 26, function()
        for _, input in ipairs(fields) do input:SetText(""); input:ClearFocus() end
        choose(1)
        QG.SafeSetText(status, "Draft cleared.")
    end)
    clear:SetPoint("LEFT", showPreview, "RIGHT", 10, 0)
    edit = QG:LitaButton(f, "Back to draft", 142, 26, function() mode(false) end)
    edit:SetPoint("BOTTOMLEFT", 24, 17)
    selectAll = QG:LitaButton(f, "Select report", 144, 26, function()
        output:SetFocus()
        output:HighlightText()
    end, "purple")
    selectAll:SetPoint("LEFT", edit, "RIGHT", 10, 0)
    f:SetScript("OnShow", function(self)
        self:SetScale(math.max(0.1, math.min(1, (UIParent:GetWidth() - 38) / W, (UIParent:GetHeight() - 38) / H)))
    end)
    f:SetScript("OnHide", function()
        for _, input in ipairs(fields) do input:ClearFocus() end
        mode(false)
    end)
    if UISpecialFrames then table.insert(UISpecialFrames, "QuestingGateFeedback") end
    choose(1)
    mode(false)
    f:Hide()
    return f
end

function Feedback.Open()
    if not window then window = build() end
    window:Show()
    if window.Raise then window:Raise() end
    return window
end
