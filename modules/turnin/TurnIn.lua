-- Accepts and hands in quests. Based on AutoTurnIn by Alex Shubert.
local NX = Nexus
local M = NX.TurnIn
local Data = M.Data

local DARKMOON_ISLAND = 407
local RETRY_SECONDS = 1
local frame, paused
-- The open page, a number that changes with every page, and what has been tried on it.
local page, visit, acted, retried = nil, 0, false, false
local closed, continuesUntil, rewardsSeen = false, 0, false
local recurring = {}

local function config()
    return NX.DB.turnIn
end

local function readable(value)
    if not issecretvalue or not issecretvalue(value) then return value end
end

-- Returns the NPC's ID, or nil for objects, items and players.
function M:GetNPC()
    local guid = readable(UnitGUID("npc"))
    local kind, id = (guid or ""):match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end

function M:IsQuestSkipped(questID)
    return config().skippedQuests[questID] ~= nil
end

-- The title is kept so the list can name quests the client has not loaded.
function M:SetQuestSkipped(questID, skipped, title)
    config().skippedQuests[questID] = skipped and (title or C_QuestLog.GetTitleForQuestID(questID) or true) or nil
    self:RefreshControls()
end

function M:IsNPCSkipped(npcID)
    return npcID ~= nil and (Data.ignoredNPCs[npcID] or config().skippedNPCs[npcID]) ~= nil
end

function M:SetNPCSkipped(npcID, skipped, name)
    config().skippedNPCs[npcID] = skipped and (name or true) or nil
    self:RefreshControls()
end

local KEYS = {
    ALT = function() return IsAltKeyDown() end,
    CTRL = function() return IsControlKeyDown() end,
    SHIFT = function() return IsShiftKeyDown() end,
}

-- Holding the bypass key pauses the whole conversation, not only the page that was open.
local function isAllowed()
    if InCombatLockdown() then return false end
    local isDown = KEYS[config().bypassKey]
    if isDown and isDown() then paused = true end
    return not paused and not M:IsNPCSkipped(M:GetNPC())
end

-- Accepting or handing in a quest by hand usually leads back to the NPC's list. Keep the pause for that.
local function noteContinuing()
    continuesUntil = GetTime() + 1
end

local PAGES = { GOSSIP_SHOW = "gossip", QUEST_GREETING = "greeting", QUEST_DETAIL = "quest", QUEST_PROGRESS = "quest", QUEST_COMPLETE = "quest" }
-- While a page is open these can change what may be done on it.
local CHANGES = { "QUEST_LOG_UPDATE", "QUEST_ITEM_UPDATE", "PLAYER_REGEN_ENABLED" }

local function isPageOpen()
    if not page then return false end
    return PAGES[page] == "gossip" and GossipFrame:IsShown() or PAGES[page] ~= "gossip" and QuestFrame:IsShown()
end

local function act(action, ...)
    acted = true
    -- The game sometimes drops a request, so ask once more if the page has not moved on.
    if not retried then
        local current = visit
        C_Timer.After(RETRY_SECONDS, function()
            if visit ~= current or not isPageOpen() then return end
            acted, retried = false, true
            M:Retry()
        end)
    end
    action(...)
end

local function setPage(event)
    if (event ~= nil) ~= (page ~= nil) then
        for _, change in ipairs(CHANGES) do
            if event then frame:RegisterEvent(change) else frame:UnregisterEvent(change) end
        end
    end
    page, visit, acted, retried = event, visit + 1, false, false
end

local function openPage(event)
    -- A pause lasts for one conversation.
    if closed and GetTime() >= continuesUntil then paused = nil end
    closed = false
    setPage(event)
end

local function closePage(kind, continuing)
    -- The next page can open before the last one reports that it closed.
    if not page or (PAGES[page] == "gossip") ~= (kind == "gossip") then return end
    closed = not continuing
    setPage(nil)
end

local function isRecurring(questID, info)
    if info and (info.repeatable or (info.frequency or 0) > 0) then recurring[questID] = true end
    if recurring[questID] or C_QuestLog.IsRepeatableQuest(questID) then return true end
    local index = C_QuestLog.GetLogIndexForQuestID(questID)
    local entry = index and C_QuestLog.GetInfo(index)
    return entry ~= nil and (entry.frequency or 0) > 0
end

local function isWantedKind(questID, info)
    local kind = config().quests
    return kind == "all" or (kind == "daily") == isRecurring(questID, info)
end

local function isIgnored(questID, title)
    if M:IsQuestSkipped(questID) or Data.ignoredQuests[questID] or Data.neverAccept[title] then return true end
    for _, start in ipairs(Data.ignoredTitles) do
        if title and title:sub(1, #start) == start then return true end
    end
    return false
end

local function hasEnough(title)
    local need = Data.needs[title]
    if not need then return true end
    local item, amount = need[1], need[2]
    if type(item) == "number" then
        local info = C_CurrencyInfo.GetCurrencyInfo(item)
        return info ~= nil and info.quantity >= amount
    end
    return C_Item.GetItemCount(item, false, true) >= amount
end

local function canHandIn(quest)
    return quest.isComplete and not quest.isIgnored and not M:IsQuestSkipped(quest.questID)
        and isWantedKind(quest.questID, quest) and hasEnough(quest.title)
end

local function canAccept(quest)
    return not config().completeOnly and not quest.isIgnored and (not quest.isTrivial or config().trivial)
        and not isIgnored(quest.questID, quest.title) and isWantedKind(quest.questID, quest) and hasEnough(quest.title)
end

local function selectOption(index, confirmed)
    local option = C_GossipInfo.GetOptions()[index]
    if not option or not option.gossipOptionID then return false end
    if confirmed then
        C_GossipInfo.SelectOption(option.gossipOptionID, "", true)
    else
        C_GossipInfo.SelectOption(option.gossipOptionID)
    end
    return true
end

local function isOnDarkmoonIsland()
    return C_Map.GetBestMapForUnit("player") == DARKMOON_ISLAND or GetRealZoneText() == "Darkmoon Island"
end

local gossip = {
    first = function() selectOption(1) end,
    firstOfTwo = function() if #C_GossipInfo.GetOptions() == 2 then selectOption(1) end end,
    darkmoonTravel = function()
        if config().darkmoonTravel and not isOnDarkmoonIsland() and C_GossipInfo.GetNumAvailableQuests() == 0
            and selectOption(1, true) then
            NX:Print("Travelling to Darkmoon Island.")
        end
    end,
    darkmoonCannon = function()
        if config().darkmoonCannon and selectOption(1, true) then NX:Print("Teleporting to the cannon.") end
    end,
    kyrianSteward = function() if config().kyrianSteward then selectOption(5) end end,
    covenant = function() if config().covenantSwap then selectOption(1, true) end end,
}

local function handleOptions(hadQuests)
    if hadQuests and config().darkmoonGames and isOnDarkmoonIsland() then
        for _, option in ipairs(C_GossipInfo.GetOptions()) do
            -- Playing a game is the option that shows its token cost in blue.
            if option.gossipOptionID and option.name:lower():find("|cff0008e8(", 1, true) then
                return C_GossipInfo.SelectOption(option.gossipOptionID)
            end
        end
    end
    local handler = gossip[Data.gossip[M:GetNPC()]]
    if handler then return handler() end
    if config().healBattlePets then
        for index, option in ipairs(C_GossipInfo.GetOptions()) do
            if option.name == "I'd like to heal and revive my battle pets." then return selectOption(index, true) end
        end
    end
end

local handlers = {}

-- One quest at a time: the list opens again after each one.
function handlers.GOSSIP_SHOW(retrying)
    if not isAllowed() then return end
    local active = C_GossipInfo.GetActiveQuests()
    for _, quest in ipairs(active) do
        if canHandIn(quest) then return act(C_GossipInfo.SelectActiveQuest, quest.questID) end
    end
    for _, quest in ipairs(C_GossipInfo.GetAvailableQuests()) do
        if canAccept(quest) then return act(C_GossipInfo.SelectAvailableQuest, quest.questID) end
    end
    -- Conversation options are chosen once, when the page opens.
    if not retrying then handleOptions(#active > 0) end
end

-- The older quest list, used by NPCs that have quests and no conversation.
function handlers.QUEST_GREETING()
    if not isAllowed() then return end
    for index = 1, GetNumActiveQuests() do
        local title, isComplete = GetActiveTitle(index)
        if canHandIn({ questID = GetActiveQuestID(index), title = title, isComplete = isComplete }) then
            return act(SelectActiveQuest, index)
        end
    end
    for index = 1, GetNumAvailableQuests() do
        local isTrivial, frequency, isRepeatable, _, questID = GetAvailableQuestInfo(index)
        if canAccept({ questID = questID, title = GetAvailableTitle(index), isTrivial = isTrivial,
            frequency = frequency, repeatable = isRepeatable }) then
            return act(SelectAvailableQuest, index)
        end
    end
end

function handlers.QUEST_DETAIL()
    local questID = GetQuestID()
    if not questID or questID == 0 then return end
    if QuestIsDaily() or QuestIsWeekly() then recurring[questID] = true end
    if not isAllowed() or M:IsQuestSkipped(questID) then return end
    -- The game has already accepted these. Only the window is left.
    if QuestGetAutoAccept() then return act(CloseQuest) end
    if canAccept({ questID = questID, title = GetTitleText(), isTrivial = C_QuestLog.IsQuestTrivial(questID) }) then
        act(AcceptQuest)
    end
end

-- Quests that cost gold are always left to the player.
local function canFinish(questID)
    return isAllowed() and not M:IsQuestSkipped(questID) and (GetQuestMoneyToGet() or 0) == 0
        and (Data.wantedQuests[questID] or isWantedKind(questID))
end

function handlers.QUEST_PROGRESS()
    if IsQuestCompletable() and canFinish(GetQuestID()) then act(CompleteQuest) end
end

function handlers.QUEST_COMPLETE()
    rewardsSeen, M.rewardsLoading = false, nil
    if canFinish(GetQuestID()) then
        rewardsSeen = true
        M:ChooseReward()
    end
end

function handlers.QUEST_ACCEPTED(questID)
    if not config().share or not IsInGroup() or not C_QuestLog.IsPushableQuest(questID) then return end
    local index = C_QuestLog.GetLogIndexForQuestID(questID)
    if index then
        C_QuestLog.SetSelectedQuest(questID)
        QuestLogPushQuest(index)
    end
end

function handlers.GOSSIP_CLOSED(continuing) closePage("gossip", continuing) end
function handlers.QUEST_FINISHED() closePage("quest") end

-- Tries the open page again after something changed.
function M:Retry()
    if acted or paused or not isPageOpen() then return end
    -- Rewards are looked at again only if they were still loading, so a choice left to the player stays theirs.
    if page == "QUEST_COMPLETE" and rewardsSeen and not self.rewardsLoading then return end
    handlers[page](true)
end

function M:Enable()
    -- AutoTurnIn would answer the same windows. Nexus takes over once it is off.
    if self.legacyActive then return end
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", function(_, event, ...)
            if PAGES[event] then
                openPage(event)
                handlers[event]()
                M:UpdateControls(PAGES[event])
            elseif handlers[event] then
                handlers[event](...)
            else
                M:Retry()
            end
        end)
        hooksecurefunc("AcceptQuest", noteContinuing)
        hooksecurefunc("GetQuestReward", noteContinuing)
    end
    for event in pairs(handlers) do frame:RegisterEvent(event) end
    self:EnableControls()
end

function M:Disable()
    if not frame then return end
    frame:UnregisterAllEvents()
    paused, page, closed = nil, nil, false
    self:DisableControls()
    self:StopEquipping()
end

function M:Refresh()
    self:RefreshControls()
end

local function skipCommand(args, name)
    local questID = tonumber(args)
    if not questID or questID < 1 or questID ~= math.floor(questID) then
        return NX:Print("Use /nx turnin %s <quest ID>.", name)
    end
    M:SetQuestSkipped(questID, name == "skip")
    NX:Print("%s will %s automatically.", M:DescribeQuest(questID), name == "skip" and "no longer be handled" or "be handled")
end

NX:RegisterModule({
    key = "turnin", title = "Quest automation", option = "turnIn.enabled", object = M,
    commands = {
        { "skip", skipCommand, "<quest ID>", "Never accept or hand in a quest automatically" },
        { "unskip", skipCommand, "<quest ID>", "Handle that quest again" },
        { "list", function() M:ShowSkipList() end, nil, "Show skipped quests and NPCs" },
    },
})
