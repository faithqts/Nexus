-- Icons and checkboxes that stop a quest or NPC being handled, and the window that lists them.
local NX = Nexus
local M = NX.TurnIn

local ICON = "common-icon-redx"
local active, installed
local icons, checks = {}, {}

local function config()
    return NX.DB.turnIn
end

function M:DescribeQuest(questID)
    local saved = config().skippedQuests[questID]
    local title = C_QuestLog.GetTitleForQuestID(questID) or (type(saved) == "string" and saved)
    return title and ("%s (%d)"):format(title, questID) or ("Quest %d"):format(questID)
end

local function toggleQuest(questID, title)
    local skipped = not M:IsQuestSkipped(questID)
    M:SetQuestSkipped(questID, skipped, title)
    NX:Print("%s will %s.", M:DescribeQuest(questID), skipped and "no longer be accepted or handed in for you" or "be handled automatically again")
end

local function showTooltip(owner, title, text)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine(title)
    GameTooltip:AddLine(text, 1, 1, 1, true)
    GameTooltip:Show()
end

local function hideTooltip()
    GameTooltip:Hide()
end

local function paintIcon(icon)
    local skipped = M:IsQuestSkipped(icon.questID)
    icon.texture:SetDesaturated(not skipped)
    icon.texture:SetAlpha(skipped and 1 or 0.45)
    icon:SetShown(active and config().showIcons or false)
end

local function createIcon(row)
    local icon = CreateFrame("Button", nil, row)
    icon:SetSize(16, 16)
    icon:SetPoint("RIGHT", row, "RIGHT", -2, 0)
    icon:SetFrameLevel(row:GetFrameLevel() + 2)
    icon.texture = icon:CreateTexture(nil, "OVERLAY")
    icon.texture:SetAllPoints()
    icon.texture:SetAtlas(ICON)
    icon:SetScript("OnClick", function(self)
        toggleQuest(self.questID, self.title)
        self:GetScript("OnEnter")(self)
    end)
    icon:SetScript("OnEnter", function(self)
        self.texture:SetAlpha(1)
        if M:IsQuestSkipped(self.questID) then
            showTooltip(self, "Skipped", "Nexus leaves this quest to you on every character. Click to handle it automatically again.")
        else
            showTooltip(self, "Skip this quest", "Click to stop Nexus accepting or handing in this quest on any character.")
        end
    end)
    icon:SetScript("OnLeave", function(self)
        hideTooltip()
        paintIcon(self)
    end)
    return icon
end

-- Blizzard reuses these rows, so an icon belongs to a row and is given its current quest.
local function attachIcon(row, questID, title)
    if not active or not questID then return end
    local icon = icons[row]
    if not icon then
        icon = createIcon(row)
        icons[row] = icon
    end
    icon.questID, icon.title = questID, title
    paintIcon(icon)
end

local function attachGossipIcon(row, data)
    if data and (data.buttonType == GOSSIP_BUTTON_TYPE_ACTIVE_QUEST or data.buttonType == GOSSIP_BUTTON_TYPE_AVAILABLE_QUEST) then
        attachIcon(row, data.info.questID, data.info.title)
    end
end

local function attachGreetingIcons()
    if not active or not QuestFrameGreetingPanel:IsShown() then return end
    for row in QuestFrameGreetingPanel.titleButtonPool:EnumerateActive() do
        local index = row:GetID()
        if row.isActive == 1 then
            attachIcon(row, GetActiveQuestID(index), (GetActiveTitle(index)))
        else
            attachIcon(row, (select(5, GetAvailableQuestInfo(index))), GetAvailableTitle(index))
        end
    end
end

local function createCheck(parent, label, x, onClick, getTip)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(20, 20)
    check:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -21)
    check:SetFrameLevel(parent:GetFrameLevel() + 10)
    check:SetMotionScriptsWhileDisabled(true)
    check.label = check:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    check.label:SetPoint("LEFT", check, "RIGHT", 1, 0)
    check.label:SetText(label)
    check:SetScript("OnClick", onClick)
    check:SetScript("OnEnter", function(self) showTooltip(self, label, getTip(self)) end)
    check:SetScript("OnLeave", hideTooltip)
    check:Hide()
    checks[#checks + 1] = check
    return check
end

local function createNPCCheck(parent)
    return createCheck(parent, "Skip this NPC", 62, function(self)
        M:SetNPCSkipped(self.npcID, self:GetChecked() and true or false, self.npcName)
    end, function(self)
        if M.Data.ignoredNPCs[self.npcID] then return "This NPC's quests need a choice, so Nexus always leaves them to you." end
        return "Nexus will not accept quests, hand them in or choose options at this NPC on any character."
    end)
end

local function install()
    if installed then return end
    installed = true
    M.gossipNPC = createNPCCheck(GossipFrame)
    M.questNPC = createNPCCheck(QuestFrame)
    M.questCheck = createCheck(QuestFrame, "Skip this quest", 192, function(self) toggleQuest(self.questID, self.title) end,
        function() return "Nexus will not accept or hand in this quest on any character." end)

    local list = GossipFrame.GreetingPanel.ScrollBox
    ScrollUtil.AddInitializedFrameCallback(list, function(_, row, data) attachGossipIcon(row, data) end, M)
    -- Blizzard runs this both from the panel's script and directly by name.
    QuestFrameGreetingPanel:HookScript("OnShow", attachGreetingIcons)
    hooksecurefunc("QuestFrameGreetingPanel_OnShow", attachGreetingIcons)
end

function M:RefreshControls()
    for _, icon in pairs(icons) do paintIcon(icon) end
    for _, check in ipairs(checks) do
        if check.npcID then
            check:SetChecked(self:IsNPCSkipped(check.npcID))
            check:SetEnabled(not self.Data.ignoredNPCs[check.npcID])
        elseif check.questID then
            check:SetChecked(self:IsQuestSkipped(check.questID))
        end
    end
    if self.skipList and self.skipList:IsShown() then self:FillSkipList() end
end

-- page is "gossip", "greeting" or "quest".
function M:UpdateControls(page)
    if not active then return end
    local npcID, name = self:GetNPC(), UnitName("npc")
    if issecretvalue and issecretvalue(name) then name = nil end
    local npcCheck = page == "gossip" and self.gossipNPC or self.questNPC
    npcCheck.npcID, npcCheck.npcName = npcID, name
    npcCheck:SetShown(npcID ~= nil)
    if page ~= "gossip" then
        local questID = page == "quest" and GetQuestID() or 0
        self.questCheck.questID, self.questCheck.title = questID ~= 0 and questID or nil, questID ~= 0 and GetTitleText() or nil
        self.questCheck:SetShown(questID ~= 0)
    end
    self:RefreshControls()
end

function M:EnableControls()
    install()
    active = true
    if GossipFrame:IsShown() then
        GossipFrame.GreetingPanel.ScrollBox:ForEachFrame(attachGossipIcon)
        self:UpdateControls("gossip")
    end
    attachGreetingIcons()
end

function M:DisableControls()
    active = false
    for _, icon in pairs(icons) do icon:Hide() end
    for _, check in ipairs(checks) do check:Hide() end
end

-- The list window
local ROW_HEIGHT = 22

local function createSkipList()
    local window = CreateFrame("Frame", "NexusSkipList", UIParent, "BasicFrameTemplateWithInset")
    window:SetSize(420, 440)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window.TitleText:SetText("Skipped quests and NPCs")
    tinsert(UISpecialFrames, "NexusSkipList")

    local label = window:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("TOPLEFT", 16, -38)
    label:SetText("Quest ID")
    local input = CreateFrame("EditBox", nil, window, "InputBoxTemplate")
    input:SetSize(90, 22)
    input:SetPoint("LEFT", label, "RIGHT", 14, 0)
    input:SetAutoFocus(false)
    input:SetNumeric(true)
    local function submit()
        local questID = tonumber(input:GetText())
        if questID and questID > 0 then M:SetQuestSkipped(questID, true) end
        input:SetText("")
        input:ClearFocus()
    end
    input:SetScript("OnEnterPressed", submit)
    local add = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    add:SetSize(80, 22)
    add:SetPoint("LEFT", input, "RIGHT", 10, 0)
    add:SetText("Skip")
    add:SetScript("OnClick", submit)

    local scroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 14, -68)
    scroll:SetPoint("BOTTOMRIGHT", -34, 14)
    window.content = CreateFrame("Frame", nil, scroll)
    window.content:SetSize(360, ROW_HEIGHT)
    scroll:SetScrollChild(window.content)
    window.rows = {}

    -- Names of quests the client has not seen yet arrive later.
    window:SetScript("OnEvent", function(_, _, questID)
        if config().skippedQuests[questID] then M:FillSkipList() end
    end)
    window:SetScript("OnShow", function(self)
        self:RegisterEvent("QUEST_DATA_LOAD_RESULT")
        for questID in pairs(config().skippedQuests) do
            if not C_QuestLog.GetTitleForQuestID(questID) then C_QuestLog.RequestLoadQuestByID(questID) end
        end
        M:FillSkipList()
    end)
    window:SetScript("OnHide", function(self) self:UnregisterAllEvents() end)
    window:Hide()
    return window
end

local function getRow(window, index)
    local row = window.rows[index]
    if row then return row end
    row = CreateFrame("Frame", nil, window.content)
    row:SetSize(360, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
    row.text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.text:SetPoint("LEFT", 4, 0)
    row.text:SetWidth(270)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.remove = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.remove:SetSize(76, 20)
    row.remove:SetPoint("RIGHT", -2, 0)
    row.remove:SetText("Remove")
    row.remove:SetScript("OnClick", function() row.onRemove() end)
    window.rows[index] = row
    return row
end

function M:FillSkipList()
    local entries = {}
    for questID in pairs(config().skippedQuests) do
        entries[#entries + 1] = { text = self:DescribeQuest(questID), remove = function() M:SetQuestSkipped(questID, false) end }
    end
    for npcID, name in pairs(config().skippedNPCs) do
        entries[#entries + 1] = { text = ("NPC: %s (%d)"):format(type(name) == "string" and name or "Unknown", npcID),
            remove = function() M:SetNPCSkipped(npcID, false) end }
    end
    table.sort(entries, function(a, b) return a.text < b.text end)
    if #entries == 0 then entries[1] = { text = "Nothing is skipped." } end

    local window = self.skipList
    for index, entry in ipairs(entries) do
        local row = getRow(window, index)
        row.text:SetText(entry.text)
        row.onRemove = entry.remove
        row.remove:SetShown(entry.remove ~= nil)
        row:Show()
    end
    for index = #entries + 1, #window.rows do window.rows[index]:Hide() end
    window.content:SetHeight(#entries * ROW_HEIGHT)
end

function M:ShowSkipList()
    self.skipList = self.skipList or createSkipList()
    self.skipList:Show()
end
