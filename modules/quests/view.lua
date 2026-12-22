local _, ns = (...), Nexus.parts.quests

local view = {}
ns.view = view

local gap, inset, iconSize = 8, 6, 16
local panel
local totalBox
local totalHeight = 32
local loadingHeight, loadingOffset = 32, 0
local contentHeight = 0
local columns = {}
local renderedKey
local loadingBox
local progressTimer, finishTimer, startedAt, latestResult, latestExhausted
local hasDisplayed = false
local resolvedZones = {}
local defaultNames = { "Eversong Woods", "Zul'Aman", "Harandar", "Voidstorm", "Coiled Isle", "Silvermoon City", "Isle of Quel'Danas", "The Den", "Atal'Aman", "Arcantina", "Val", "Naigtal" }
local worldMode = false
local backdrop = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 32, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local function enlargeFont(label)
    local fontFile, height, flags = label:GetFont()
    if fontFile then
        label:SetFont(fontFile, height + 1, flags)
    end
end

local function hideTooltip(row)
    if GameTooltip:GetOwner() == row then
        GameTooltip:Hide()
    end
end

local function showTooltip(row)
    if ns.inCombat() then return end
    if not row.questID or ns.api.isEligible(row.questID) ~= true then
        hideTooltip(row)
        return
    end
    local timeLeft = ns.api.getTimeLeft(row.questID)
    if timeLeft and timeLeft <= 0 then
        hideTooltip(row)
        return
    end
    if type(GameTooltip_AddQuest) ~= "function" then
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        GameTooltip:AddLine("World quest tooltip is unavailable.")
        GameTooltip:Show()
        return
    end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip_AddQuest(row)
end

local function getRow(column, index)
    if column.rows[index] then
        return column.rows[index]
    end
    local row = CreateFrame("Button", nil, column.content)
    row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    enlargeFont(row.label)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(true)
    row.label:SetJustifyV("MIDDLE")
    row.questIcon = row:CreateTexture(nil, "ARTWORK")
    row.questIcon:SetSize(iconSize, iconSize)
    row.questIcon:SetPoint("LEFT", row, "LEFT", 2, 0)
    row.questIcon:SetAtlas("Worldquest-icon")
    row.highlight = row:CreateTexture(nil, "BACKGROUND")
    row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(1, 1, 1, 0.08)
    row.highlight:Hide()
    row:SetScript("OnEnter", function(self)
        if self.questID then
            self.highlight:Show()
            showTooltip(self)
        end
    end)
    row:SetScript("OnLeave", function(self)
        self.highlight:Hide()
        hideTooltip(self)
    end)
    row:SetScript("OnHide", function(self)
        self.highlight:Hide()
        hideTooltip(self)
    end)
    row:SetScript("OnClick", function(self, button)
        if not ns.inCombat() and button == "LeftButton" and self.questID and ns.api.isEligible(self.questID) == true then
            local seconds = ns.api.getTimeLeft(self.questID)
            if not seconds or seconds > 0 then C_SuperTrack.SetSuperTrackedQuestID(self.questID) end
        end
    end)
    row.UpdateTooltip = showTooltip
    column.rows[index] = row
    return row
end

function view.ensure()
    if panel then
        return panel
    end
    panel = CreateFrame("Frame", "PreyWorldQuestsPanel", UIParent)
    panel:SetSize(900, 220)
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    totalBox = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    totalBox:SetBackdrop(backdrop)
    totalBox:SetBackdropColor(0.07, 0.07, 0.07, 1)
    totalBox:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
    totalBox:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, 0)
    totalBox:SetHeight(totalHeight)
    totalBox.label = totalBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    enlargeFont(totalBox.label)
    totalBox.label:SetPoint("CENTER", totalBox, "CENTER", 0, 0)
    totalBox.label:SetJustifyH("CENTER")
    panel.totalBox = totalBox
    loadingBox = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    loadingBox:SetBackdrop(backdrop)
    loadingBox:SetBackdropColor(0.07, 0.07, 0.07, 1)
    loadingBox:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
    loadingBox:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, 0)
    loadingBox:SetHeight(loadingHeight)
    loadingBox.bar = CreateFrame("StatusBar", nil, loadingBox)
    loadingBox.bar:SetPoint("TOPLEFT", loadingBox, "TOPLEFT", 4, -4)
    loadingBox.bar:SetPoint("BOTTOMRIGHT", loadingBox, "BOTTOMRIGHT", -4, 4)
    loadingBox.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    loadingBox.bar:SetStatusBarColor(0.15, 0.45, 0.75, 1)
    loadingBox.bar:SetMinMaxValues(0, 100)
    loadingBox.bar:SetValue(0)
    -- A higher frame level puts text above the fill within the panel's strata.
    loadingBox.textLayer = CreateFrame("Frame", nil, loadingBox)
    loadingBox.textLayer:SetAllPoints()
    loadingBox.textLayer:SetFrameLevel(loadingBox.bar:GetFrameLevel() + 1)
    loadingBox.label = loadingBox.textLayer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    loadingBox.label:SetPoint("CENTER", loadingBox.bar, "CENTER", 0, 0)
    loadingBox:Hide()
    panel.loadingBox = loadingBox
    loadingBox.label:SetText("Loading World Quests 0%")
    -- Reuse zone boxes across both owners; world mode hides empty groups.
    for index, mapID in ipairs(ns.worldZoneIDs) do
        local column = CreateFrame("Frame", nil, panel, "BackdropTemplate")
        column.mapID = mapID
        column.rows = {}
        column:SetBackdrop(backdrop)
        column:SetBackdropColor(0.07, 0.07, 0.07, 1)
        column.title = column:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        enlargeFont(column.title)
        column.title:SetPoint("TOPLEFT", inset, -10)
        column.title:SetPoint("TOPRIGHT", -inset, -10)
        column.title:SetJustifyH("CENTER")
        column.title:SetWordWrap(true)
        column.title:SetText(defaultNames[index])
        column.content = CreateFrame("Frame", nil, column)
        column.content:SetPoint("TOPLEFT", inset, -32)
        column.content:SetSize(150, 1)
        columns[index] = column
    end
    panel:Hide()
    return panel
end

function view.place(mapFrame)
    view.ensure()
    local scale = mapFrame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local width = ns.public(mapFrame:GetWidth())
    if not width then
        return
    end
    panel:SetWidth(math.min(width * scale, UIParent:GetWidth() - 24))
    panel:SetFrameLevel(mapFrame:GetFrameLevel() + 10)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", mapFrame, "BOTTOMLEFT", 0, -gap)
end

local function layoutColumns(groups)
    local visible = {}
    for _, column in ipairs(columns) do
        local allowed = false
        for _, id in ipairs(ns.zoneIDs) do if id == column.mapID then allowed = true end end
        if allowed and (not worldMode or groups[column.mapID]) then
            visible[#visible + 1] = column
            column:Show()
        else
            column:Hide()
        end
    end
    local count = math.min(5, #visible)
    if count == 0 then return end
    local width = (panel:GetWidth() - gap * (count - 1)) / count
    local y = totalHeight + gap
    for index, column in ipairs(visible) do
        local slot = (index - 1) % count
        if slot == 0 and index > 1 then
            local height = 0
            for previous = index - count, index - 1 do
                height = math.max(height, visible[previous]:GetHeight())
            end
            y = y + height + gap
        end
        column:ClearAllPoints()
        column.layoutX, column.layoutY = slot * (width + gap), y
        column:SetPoint("TOPLEFT", panel, "TOPLEFT", column.layoutX, -y - loadingOffset)
        column:SetWidth(width)
        column.content:SetWidth(math.max(40, width - inset * 2))
    end
end

function view.setMode(world)
    worldMode = world
end

-- Compare only visible content and layout. Timer/diagnostic changes do not
-- require hiding and rebuilding rows or disturbing an owned tooltip.
local function contentKey(result, exhausted)
    local parts = { tostring(worldMode), tostring(panel:GetWidth()), tostring(result.totalMoney or 0) }
    local function add(value)
        local text = tostring(value or "")
        parts[#parts + 1] = #text .. ":" .. text
    end
    for _, mapID in ipairs(ns.zoneIDs) do
        local zone = result.zones and result.zones[mapID]
        add(zone and zone.name)
        add(result.emptyStatuses and result.emptyStatuses[mapID])
    end
    for _, group in ipairs(result.groups) do
        add(group.id)
        add(group.name)
        for _, quest in ipairs(group.quests) do
            add(quest.id)
            add(quest.name)
            add("endQuest")
        end
        add("endGroup")
    end
    add((result.pending or result.unavailable) and ns.core.statusText(result, exhausted))
    return table.concat(parts, "|")
end

local function resolveDisplay(result)
    local groups = {}
    for _, group in ipairs(result.groups) do groups[group.id] = group end
    local display = { groups = {}, zones = {}, emptyStatuses = {}, totalMoney = 0 }
    for _, id in ipairs(ns.zoneIDs) do
        local pending = result.unavailable or (result.zonePending and result.zonePending[id])
            or (not result.zonePending and result.pending)
        local group, zone = groups[id], result.zones and result.zones[id]
        local previous = resolvedZones[id]
        if pending and previous and previous.group then
            local merged, seen = {}, {}
            for _, quest in ipairs(group and group.quests or {}) do
                merged[#merged + 1] = quest
                seen[quest.id] = true
            end
            for _, quest in ipairs(previous.group.quests) do
                if not seen[quest.id] and ns.api.isEligible(quest.id) ~= false then
                    local seconds = ns.api.getTimeLeft(quest.id)
                    if not seconds or seconds > 0 then merged[#merged + 1] = quest end
                end
            end
            if #merged > 0 then
                table.sort(merged, function(left, right)
                    local l, r = string.lower(left.name), string.lower(right.name)
                    if l == r then return left.id < right.id end
                    return l < r
                end)
                group = { id = id, name = (group and group.name) or previous.group.name, quests = merged }
                zone = zone or previous.zone
            end
        end
        resolvedZones[id] = { group = group, zone = zone }
        if pending and not group then
            display.emptyStatuses[id] = "Unavailable"
        end
        display.zones[id] = zone
        if group then
            display.groups[#display.groups + 1] = group
            for _, quest in ipairs(group.quests) do
                display.totalMoney = display.totalMoney + (quest.rewards and quest.rewards.money or 0)
            end
        end
    end
    display.pending = ns.core.isLoadingPending(result)
    display.unavailable = result.unavailable
    return display
end

local function setLoadingVisible(visible)
    loadingOffset = visible and hasDisplayed and (loadingHeight + gap) or 0
    if visible then loadingBox:Show() else loadingBox:Hide() end
    totalBox:ClearAllPoints()
    totalBox:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -loadingOffset)
    totalBox:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, -loadingOffset)
    if hasDisplayed then
        totalBox:Show()
        for _, column in ipairs(columns) do
            if column.layoutX then
                column:ClearAllPoints()
                column:SetPoint("TOPLEFT", panel, "TOPLEFT", column.layoutX, -column.layoutY - loadingOffset)
            end
        end
        panel:SetHeight(contentHeight + loadingOffset)
    else
        totalBox:Hide()
        panel:SetHeight(loadingHeight)
    end
end

local function setProgress(percent, message)
    loadingBox.bar:SetValue(percent)
    loadingBox.label:SetText(message or (percent >= 100 and "Complete"
        or ("Loading World Quests " .. math.floor(percent) .. "%")))
end

local function animateProgress()
    if not startedAt or ns.inCombat() then return end
    local elapsed = GetTime() - startedAt
    setProgress(math.min(99, elapsed / ns.loadingTimeout * 100))
    progressTimer = C_Timer.NewTimer(0.05, function()
        progressTimer = nil
        animateProgress()
    end)
end

function view.render(result, exhausted)
    if ns.inCombat() then return end
    view.ensure()
    panel.diagnostics = {
        zones = result.zoneCount or 0, goldQuests = result.questCount or 0,
        pending = result.pending, reasons = result.pendingReasons or {},
        unavailable = result.unavailable or false,
    }
    if finishTimer then
        latestResult, latestExhausted = result, exhausted
        return
    end
    local loadingPending = ns.core.isLoadingPending(result)
    local terminal = not loadingPending or exhausted or result.unavailable
    if startedAt and terminal then
        if progressTimer then progressTimer:Cancel(); progressTimer = nil end
        setProgress(100)
        latestResult, latestExhausted = result, exhausted
        finishTimer = C_Timer.NewTimer(0.5, function()
            finishTimer = nil
            startedAt = nil
            local finalResult, finalExhausted = latestResult, latestExhausted
            latestResult, latestExhausted = nil, nil
            view.render(finalResult, finalExhausted)
        end)
        return
    end
    if result.unavailable or (loadingPending and (not exhausted or #result.groups == 0)) then
        renderedKey = nil
        if hasDisplayed then
            for _, column in ipairs(columns) do
                for _, row in ipairs(column.rows) do
                    if row.questID then
                        local eligible = ns.api.isEligible(row.questID)
                        local seconds = ns.api.getTimeLeft(row.questID)
                        if eligible == false or (seconds and seconds <= 0) then
                            hideTooltip(row)
                            row:Hide()
                            row.questID = nil
                        end
                    end
                end
            end
        else
            for _, column in ipairs(columns) do
                column:Hide()
                for _, row in ipairs(column.rows) do
                    hideTooltip(row)
                    row:Hide()
                    row.questID = nil
                end
            end
        end
        if terminal then
            setProgress(100, "Quest data unavailable. Reopen the map to retry.")
        elseif not startedAt then
            startedAt = GetTime()
            animateProgress()
        end
        setLoadingVisible(true)
        panel:Show()
        return
    end
    hasDisplayed = true
    setLoadingVisible(false)
    result = resolveDisplay(result)
    local key = contentKey(result, exhausted)
    if key == renderedKey then
        local owner = GameTooltip:GetOwner()
        for _, column in ipairs(columns) do
            for _, row in ipairs(column.rows) do
                if owner == row and ns.public(row:IsMouseOver()) ~= true then
                    hideTooltip(row)
                end
            end
        end
        return
    end
    renderedKey = key
    local money = result.totalMoney or 0
    local gold = math.floor(money / 10000)
    local silver = math.floor(money / 100) % 100
    local copper = money % 100
    totalBox.label:SetText((result.pending and "Loaded Gold Available: " or "Total Gold Available: ")
        .. GOLD_AMOUNT_TEXTURE:format(gold, 0, 0) .. " "
        .. SILVER_AMOUNT_TEXTURE:format(silver, 0, 0) .. " "
        .. COPPER_AMOUNT_TEXTURE:format(copper, 0, 0)
        .. (result.pending and " (some data unavailable)" or ""))
    local oldOwner = GameTooltip:GetOwner()
    local hoveredQuestID
    local groups = {}
    for _, group in ipairs(result.groups) do
        groups[group.id] = group
    end
    layoutColumns(groups)
    for index, column in ipairs(columns) do
        local previousRows, rowsByID, retained = column.rows, {}, {}
        for _, row in ipairs(previousRows) do
            if row.questID then rowsByID[row.questID] = row end
            if oldOwner == row then hoveredQuestID = row.questID end
        end
        local desired = groups[column.mapID]
        for _, quest in ipairs(desired and desired.quests or {}) do
            local row = rowsByID[quest.id]
            if row then retained[row] = true end
        end
        local available = {}
        for _, row in ipairs(previousRows) do
            if not retained[row] then
                row:Hide()
                row.questID = nil
                available[#available + 1] = row
            end
        end
        column.rows = {}
        local spare = 1
        local group = groups[column.mapID]
        local zone = result.zones and result.zones[column.mapID]
        column.title:SetText((zone and zone.name) or (group and group.name) or defaultNames[index])
        local headerHeight = math.max(32, (ns.public(column.title:GetStringHeight()) or 18) + 14)
        column.content:ClearAllPoints()
        column.content:SetPoint("TOPLEFT", inset, -headerHeight)
        local offset, count = 0, 0
        for _, quest in ipairs(group and group.quests or {}) do
            count = count + 1
            local row = rowsByID[quest.id]
            if not row then
                row = available[spare]
                spare = spare + 1
            end
            if row then column.rows[count] = row else row = getRow(column, count) end
            row.questID, row.questName, row.worldQuest = quest.id, quest.name, true
            row:SetWidth(column.content:GetWidth())
            row.questIcon:Show()
            row.label:ClearAllPoints()
            row.label:SetPoint("LEFT", row, "LEFT", 22, 0)
            row.label:SetPoint("RIGHT", row, "RIGHT", -4, 0)
            row.label:SetJustifyH("LEFT")
            row.label:SetText(quest.name)
            local textHeight = ns.public(row.label:GetStringHeight()) or 16
            row.label:SetHeight(textHeight)
            local height = math.max(26, textHeight + 12)
            row:SetHeight(height)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", column.content, "TOPLEFT", 0, -offset)
            row:EnableMouse(true)
            row:Show()
            offset = offset + height
        end
        if count == 0 then
            column.rows[1] = available[spare]
            if column.rows[1] then spare = spare + 1 end
            local row = getRow(column, 1)
            row.questIcon:Hide()
            row:EnableMouse(false)
            row.label:ClearAllPoints()
            row.label:SetPoint("LEFT", row, "LEFT", 4, 0)
            row.label:SetPoint("RIGHT", row, "RIGHT", -4, 0)
            row.label:SetJustifyH("CENTER")
            row.label:SetText(result.emptyStatuses[column.mapID] or "None")
            row:SetWidth(column.content:GetWidth())
            local textHeight = ns.public(row.label:GetStringHeight()) or 16
            row.label:SetHeight(textHeight)
            offset = math.max(26, textHeight + 12)
            row:SetHeight(offset)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", column.content, "TOPLEFT", 0, 0)
            row:Show()
        end
        for index = spare, #available do column.rows[#column.rows + 1] = available[index] end
        column.content:SetHeight(math.max(1, offset))
        local height = headerHeight + offset + 8
        column:SetHeight(height)
    end
    layoutColumns(groups)
    local bottom = totalHeight
    local count, rowHeight = 0, 0
    for _, column in ipairs(columns) do
        if column:IsShown() then
            count = count + 1
            rowHeight = math.max(rowHeight, column:GetHeight())
            if count % 5 == 0 then bottom = bottom + gap + rowHeight; rowHeight = 0 end
        end
    end
    if count % 5 ~= 0 then bottom = bottom + gap + rowHeight end
    contentHeight = bottom
    panel:SetHeight(contentHeight + loadingOffset)
    panel:Show()
    if hoveredQuestID then
        for _, column in ipairs(columns) do
            for _, row in ipairs(column.rows) do
                if row.questID == hoveredQuestID and ns.public(row:IsMouseOver()) == true then
                    row.highlight:Show()
                    showTooltip(row)
                    return
                end
            end
        end
    end
end

function view.hide()
    if progressTimer then progressTimer:Cancel() end
    if finishTimer then finishTimer:Cancel() end
    progressTimer, finishTimer, startedAt, latestResult, latestExhausted = nil, nil, nil, nil, nil
    renderedKey = nil
    hasDisplayed = false
    loadingOffset = 0
    contentHeight = 0
    resolvedZones = {}
    if panel then
        for _, column in ipairs(columns) do
            for _, row in ipairs(column.rows) do hideTooltip(row) end
        end
        panel:Hide()
    end
end
