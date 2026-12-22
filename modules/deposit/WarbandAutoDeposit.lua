-- Addon: Warband Auto Deposit
-- Focus: Track bag items and auto-deposit them into the warband bank.

local addonName, ns = (...), Nexus.parts.deposit

local frame = CreateFrame("Frame")
local TRANSFER_POLL_INTERVAL = 0.05
local TRANSFER_STALL_TIMEOUT = 10.0
local TRANSFER_STEP_DELAY = 0.12
local LOCK_RETRY_INTERVAL = 0.12
local LOCKED_TASK_RETRY_BASE_DELAY = 0.20
local LOCKED_TASK_RETRY_STEP_DELAY = 0.10
local ITEM_LOCK_ERROR_GRACE_WINDOW = 0.40
local MAX_LOCK_RETRIES_PER_TASK = 6
local ACCOUNT_BANK_TYPE = Enum and Enum.BankType and Enum.BankType.Account
local REAGENT_BAG_INDEX = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag

-------------------------------------------------------------------------------
-- Public State API
-------------------------------------------------------------------------------
-- Other addons can use WarbandAutoDepositAPI:GetState() or read
-- WarbandAutoDepositAPI.state. NexusDepositDB.state and the legacy-style
-- WarbandAutoDepositState global mirror the same value for simple consumers.
local WARBAND_STATES = {
    OPEN = "Warband Open",
    DEPOSITING = "Warband Depositing",
    FINISHED = "Warband Finished",
    CLOSED = "Warband Closed",
}

local publicAPI = type(_G.WarbandAutoDepositAPI) == "table" and _G.WarbandAutoDepositAPI or {}
_G.WarbandAutoDepositAPI = publicAPI
publicAPI.States = {
    OPEN = WARBAND_STATES.OPEN,
    DEPOSITING = WARBAND_STATES.DEPOSITING,
    FINISHED = WARBAND_STATES.FINISHED,
    CLOSED = WARBAND_STATES.CLOSED,
}

local currentWarbandState = WARBAND_STATES.CLOSED

local function SetWarbandState(state)
    if state ~= WARBAND_STATES.OPEN
        and state ~= WARBAND_STATES.DEPOSITING
        and state ~= WARBAND_STATES.FINISHED
        and state ~= WARBAND_STATES.CLOSED then
        return
    end

    currentWarbandState = state
    publicAPI.state = state
    _G.WarbandAutoDepositState = state

    if type(_G.NexusDepositDB) == "table" then
        _G.NexusDepositDB.state = state
    end
end

function publicAPI.GetState()
    return currentWarbandState
end

SetWarbandState(WARBAND_STATES.CLOSED)

-------------------------------------------------------------------------------
-- 1. Database Initialization
-------------------------------------------------------------------------------
-- Default configuration structures
local defaultGlobalDB = {
    scale = 1.0,           -- UI Scale
    syncMode = "manual",     -- "manual"|"confirmation"|"auto"
    items = {},            -- Account-wide deposit item list (array of itemIDs)
    lastAddedItemID = nil, -- Last item dragged into the drop box
}

local SYNC_MODE_MANUAL = "manual"
local SYNC_MODE_CONFIRMATION = "confirmation"
local SYNC_MODE_AUTO = "auto"
local PRE_SYNC_SORT_DELAY = 0.85
local ProcessWithdrawal
local activeSyncRunID = 0
local syncInProgress = false
local pendingSyncConfirmations = {}
local preSyncSortCompletedRuns = {}
local lastItemLockedErrorAt = -math.huge

local function StartNewSyncRun()
    activeSyncRunID = activeSyncRunID + 1
    syncInProgress = true
    lastItemLockedErrorAt = -math.huge
    return activeSyncRunID
end

local function IsCurrentSyncRun(runID)
    return syncInProgress and runID and runID == activeSyncRunID
end

local function CompleteSyncRun(runID)
    pendingSyncConfirmations[runID] = nil
    preSyncSortCompletedRuns[runID] = nil
    if runID == activeSyncRunID and syncInProgress then
        syncInProgress = false
        SetWarbandState(WARBAND_STATES.FINISHED)
    end
end

local function AbortSyncRun(runID, message)
    if runID == activeSyncRunID and syncInProgress then
        pendingSyncConfirmations[runID] = nil
        preSyncSortCompletedRuns[runID] = nil
        if type(StaticPopup_Hide) == "function" then
            StaticPopup_Hide("WAD_SYNC_CONFIRM")
        end
        syncInProgress = false
        activeSyncRunID = activeSyncRunID + 1
        if BankFrame and BankFrame:IsShown() then
            SetWarbandState(WARBAND_STATES.OPEN)
        else
            SetWarbandState(WARBAND_STATES.CLOSED)
        end
        if message then
            Nexus:Print(message)
        end
    end
end

local function IsWarbankAccessible()
    if not BankFrame or not BankFrame:IsShown() then
        return false
    end
    return C_Bank and C_Bank.CanViewBank and C_Bank.CanViewBank(ACCOUNT_BANK_TYPE)
end

local function EnsureSyncCanContinue(runID)
    if not IsCurrentSyncRun(runID) then
        return false
    end

    if InCombatLockdown and InCombatLockdown() then
        AbortSyncRun(runID, "In combat. Sync stopped.")
        ClearCursor()
        return false
    end

    if (MerchantFrame and MerchantFrame:IsShown()) or not IsWarbankAccessible() then
        AbortSyncRun(runID, "Bank closed. Sync stopped.")
        ClearCursor()
        return false
    end

    return true
end

StaticPopupDialogs["WAD_SYNC_CONFIRM"] = {
    text = "Do you want to perform warbank sync?",
    button1 = "Okay",
    button2 = "Cancel",
    OnAccept = function(_, data)
        local runID = tonumber(data)
        local startSync = runID and pendingSyncConfirmations[runID]
        if startSync then
            pendingSyncConfirmations[runID] = nil
            startSync()
        end
    end,
    OnCancel = function(_, data)
        local runID = tonumber(data)
        if runID and pendingSyncConfirmations[runID] then
            pendingSyncConfirmations[runID] = nil
            AbortSyncRun(runID, "Sync cancelled.")
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

local function PromptSyncConfirmation(runID, onAccept)
    if not IsCurrentSyncRun(runID) then
        return
    end

    if type(onAccept) ~= "function" then
        AbortSyncRun(runID, "Internal sync error. Sync cancelled.")
        return
    end

    pendingSyncConfirmations[runID] = onAccept
    local dialog = StaticPopup_Show("WAD_SYNC_CONFIRM", nil, nil, runID)
    if not dialog then
        pendingSyncConfirmations[runID] = nil
        AbortSyncRun(runID, "Could not open sync confirmation popup. Sync cancelled.")
    end
end

local function NormalizeSyncMode(mode)
    local normalized = string.lower(tostring(mode or SYNC_MODE_AUTO))
    if normalized ~= SYNC_MODE_MANUAL and normalized ~= SYNC_MODE_CONFIRMATION and normalized ~= SYNC_MODE_AUTO then
        normalized = SYNC_MODE_AUTO
    end
    return normalized
end

local function NormalizeItemID(itemID)
    local normalized = math.floor(tonumber(itemID) or 0)
    if normalized <= 0 then
        return nil
    end
    return normalized
end

local function BuildNormalizedItemList(rawItems)
    local normalizedList = {}
    local seen = {}

    local function AddItem(rawValue)
        local id = NormalizeItemID(rawValue)
        if id and not seen[id] then
            seen[id] = true
            table.insert(normalizedList, id)
        end
    end

    if type(rawItems) ~= "table" then
        return normalizedList
    end

    -- Preferred structure: array of itemIDs.
    for _, value in ipairs(rawItems) do
        if type(value) == "table" then
            AddItem(value.itemID or value.id or value[1])
        else
            AddItem(value)
        end
    end

    -- Legacy support: keyed maps or old object entries.
    for key, value in pairs(rawItems) do
        if type(value) == "table" then
            AddItem(value.itemID or value.id or value[1] or key)
        elseif value == true then
            AddItem(key)
        elseif type(value) == "number" or type(value) == "string" then
            if not (type(key) == "number" and key >= 1 and key <= #rawItems) then
                AddItem(key)
            end
        end
    end

    table.sort(normalizedList)
    return normalizedList
end

local function BuildItemLookup(items)
    local lookup = {}
    for _, id in ipairs(items or {}) do
        lookup[id] = true
    end
    return lookup
end

local function AddTrackedItem(itemID)
    if not NexusDepositDB then
        return false
    end

    local normalizedID = NormalizeItemID(itemID)
    if not normalizedID then
        return false
    end

    NexusDepositDB.items = NexusDepositDB.items or {}
    local trackedLookup = BuildItemLookup(NexusDepositDB.items)
    if trackedLookup[normalizedID] then
        return false
    end

    table.insert(NexusDepositDB.items, normalizedID)
    table.sort(NexusDepositDB.items)
    return true
end

local function RemoveTrackedItem(itemID)
    if not NexusDepositDB or type(NexusDepositDB.items) ~= "table" then
        return false
    end

    local normalizedID = NormalizeItemID(itemID)
    if not normalizedID then
        return false
    end

    for i, value in ipairs(NexusDepositDB.items) do
        if value == normalizedID then
            table.remove(NexusDepositDB.items, i)
            return true
        end
    end

    return false
end

local function QueueNextTransferStep(callback, delay)
    local stepDelay = tonumber(delay) or TRANSFER_STEP_DELAY
    if stepDelay < 0 then
        stepDelay = 0
    end

    C_Timer.After(stepDelay, callback)
end

local function GetTransferStallMessage()
    return string.format("No transfer progress for %.1f sec. Sync stopped.", TRANSFER_STALL_TIMEOUT)
end

local function GetItemLockRetryLimitMessage()
    return string.format("Item remained locked after %d retries. Sync stopped.", MAX_LOCK_RETRIES_PER_TASK)
end

local function MarkItemLockedError()
    if type(GetTime) == "function" then
        lastItemLockedErrorAt = GetTime()
    end
end

local function SawRecentItemLockedError()
    if type(GetTime) ~= "function" then
        return false
    end

    return (GetTime() - lastItemLockedErrorAt) <= ITEM_LOCK_ERROR_GRACE_WINDOW
end

local function GetCurrentTimeSeconds()
    if type(GetTime) == "function" then
        return GetTime()
    end

    return 0
end

local function SawItemLockedErrorSince(startTime)
    if type(startTime) ~= "number" then
        return SawRecentItemLockedError()
    end

    return lastItemLockedErrorAt >= startTime and SawRecentItemLockedError()
end

local function WaitForSourceSlotUnlocked(runID, bagID, slot, itemID, onDone)
    local elapsed = 0

    local function Poll()
        if not EnsureSyncCanContinue(runID) then
            return
        end

        local info
        if C_Container and C_Container.GetContainerItemInfo then
            info = C_Container.GetContainerItemInfo(bagID, slot)
        end

        if not info then
            onDone(true, nil)
            return
        end

        if info.itemID ~= itemID then
            onDone(true, info)
            return
        end

        if not info.isLocked then
            onDone(true, info)
            return
        end

        elapsed = elapsed + LOCK_RETRY_INTERVAL
        if elapsed >= TRANSFER_STALL_TIMEOUT then
            onDone(false, info)
            return
        end

        C_Timer.After(LOCK_RETRY_INTERVAL, Poll)
    end

    Poll()
end

local function WaitForSourceSlotMovement(runID, bagID, slot, itemID, baselineCount, minDecrease, onDone)
    local elapsed = 0
    local requiredDecrease = tonumber(minDecrease) or 1
    if requiredDecrease < 1 then
        requiredDecrease = 1
    end

    local expectedMaxCount = math.max((tonumber(baselineCount) or 0) - requiredDecrease, 0)

    local function SourceSlotMoved()
        if not C_Container or not C_Container.GetContainerItemInfo then
            return true
        end

        local slotInfo = C_Container.GetContainerItemInfo(bagID, slot)
        if not slotInfo then
            return true
        end

        if slotInfo.itemID ~= itemID then
            return true
        end

        return (slotInfo.stackCount or 0) <= expectedMaxCount
    end

    local function Poll()
        if not EnsureSyncCanContinue(runID) then
            return
        end

        if SourceSlotMoved() then
            onDone(true)
            return
        end

        elapsed = elapsed + TRANSFER_POLL_INTERVAL
        if elapsed >= TRANSFER_STALL_TIMEOUT then
            onDone(false)
            return
        end

        C_Timer.After(TRANSFER_POLL_INTERVAL, Poll)
    end

    C_Timer.After(TRANSFER_POLL_INTERVAL, Poll)
end

-- 2. UI Frame Setup (opened by /nx deposit list)
-------------------------------------------------------------------------------
-- ElvUI Style Flat Frame
-- Both managers use the original deposit frame. Only the visible mode accepts bag gestures.
local selling = false
local function GetPanelScale()
    return selling and (Nexus.DB.saleListScale or 1) or NexusDepositDB.scale
end
local function SavePanelScale(value)
    if selling then Nexus.DB.saleListScale = value else NexusDepositDB.scale = value end
end
local uiFrame = CreateFrame("Frame", "WAD_MainFrame", UIParent, "BackdropTemplate")
uiFrame:SetSize(380, 480)
uiFrame:SetPoint("CENTER")
uiFrame:SetMovable(true)
uiFrame:EnableMouse(true)
uiFrame:RegisterForDrag("LeftButton")
uiFrame:SetScript("OnDragStart", uiFrame.StartMoving)
uiFrame:SetScript("OnDragStop", uiFrame.StopMovingOrSizing)
uiFrame:SetResizable(true)
uiFrame:SetResizeBounds(380, 480, 800, 1000)
uiFrame:Hide()

-- Apply Flat Dark Styling
uiFrame:SetBackdrop({
    bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
    edgeFile = "Interface\\ChatFrame\\ChatFrameBackground",
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 }
})
uiFrame:SetBackdropColor(0.1, 0.1, 0.1, 0.95)
uiFrame:SetBackdropBorderColor(0, 0, 0, 1)

-- Keep addon windows out of Blizzard's shared CloseSpecialWindows traversal.
-- Keyboard propagation changes are restricted in combat: leave keyboard handling
-- disabled then, and retain the ordinary close button.
local function EnableLocalEscapeClose(panel)
    panel:EnableKeyboard(false)
    panel:RegisterEvent("PLAYER_REGEN_DISABLED")
    panel:RegisterEvent("PLAYER_REGEN_ENABLED")
    panel:RegisterEvent("PLAYER_ENTERING_WORLD")
    panel:HookScript("OnShow", function(self)
        if InCombatLockdown() then
            self:EnableKeyboard(false)
        else
            self:SetPropagateKeyboardInput(true)
            self:EnableKeyboard(true)
        end
    end)
    panel:HookScript("OnEvent", function(self, event)
        if event == "PLAYER_ENTERING_WORLD" then
            self:Hide()
        elseif event == "PLAYER_REGEN_DISABLED" then
            self:EnableKeyboard(false)
        elseif event == "PLAYER_REGEN_ENABLED" then
            self:SetPropagateKeyboardInput(true)
            self:EnableKeyboard(true)
        end
    end)
    panel:SetScript("OnKeyDown", function(self, key)
        if InCombatLockdown() then return end
        self:SetPropagateKeyboardInput(key ~= "ESCAPE")
        if key == "ESCAPE" then self:Hide() end
    end)
end


-- Close Button (Top Right)
local closeBtn = CreateFrame("Button", nil, uiFrame, "UIPanelCloseButton")
closeBtn:SetPoint("TOPRIGHT", uiFrame, "TOPRIGHT", -2, -2)

-- Scale + Button
local scalePlusBtn = CreateFrame("Button", nil, uiFrame, "UIPanelButtonTemplate")
scalePlusBtn:SetSize(22, 22)
scalePlusBtn:SetPoint("RIGHT", closeBtn, "LEFT", -5, 0)
scalePlusBtn:SetText("+")
scalePlusBtn:SetScript("OnClick", function()
    local newScale = math.floor((GetPanelScale() + 0.2) * 10 + 0.5) / 10
    if newScale > 3.0 then newScale = 3.0 end
    SavePanelScale(newScale)
    uiFrame:SetScale(newScale)
end)

-- Scale - Button
local scaleMinusBtn = CreateFrame("Button", nil, uiFrame, "UIPanelButtonTemplate")
scaleMinusBtn:SetSize(22, 22)
scaleMinusBtn:SetPoint("RIGHT", scalePlusBtn, "LEFT", -2, 0)
scaleMinusBtn:SetText("-")
scaleMinusBtn:SetScript("OnClick", function()
    local newScale = math.floor((GetPanelScale() - 0.2) * 10 + 0.5) / 10
    if newScale < 0.4 then newScale = 0.4 end
    SavePanelScale(newScale)
    uiFrame:SetScale(newScale)
end)

-- Resize Grip (Bottom Right)
local resizeBtn = CreateFrame("Button", nil, uiFrame)
resizeBtn:SetSize(16, 16)
resizeBtn:SetPoint("BOTTOMRIGHT", uiFrame, "BOTTOMRIGHT", -2, 2)
resizeBtn:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
resizeBtn:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
resizeBtn:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
resizeBtn:SetScript("OnMouseDown", function(self, button)
    if button == "LeftButton" then
        uiFrame:StartSizing("BOTTOMRIGHT")
    end
end)
resizeBtn:SetScript("OnMouseUp", function() uiFrame:StopMovingOrSizing() end)

-- Title
uiFrame.title = uiFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
uiFrame.title:SetPoint("TOP", 0, -10)
uiFrame.title:SetText("Warband Auto Deposit")

local instruction
local syncModeDropdown
local syncModeOrder = {
    SYNC_MODE_MANUAL,
    SYNC_MODE_CONFIRMATION,
    SYNC_MODE_AUTO,
}
local syncModeDisplayText = {
    [SYNC_MODE_MANUAL] = "Manual",
    [SYNC_MODE_CONFIRMATION] = "Confirmation",
    [SYNC_MODE_AUTO] = "Auto",
}
local syncModeInstructionText = {
    [SYNC_MODE_MANUAL] = "Manual mode: Click the bank-panel Sync button to start a warbank sync.",
    [SYNC_MODE_CONFIRMATION] = "Confirmation mode: You must click the confirmation popup to start sync.",
    [SYNC_MODE_AUTO] = "Auto mode: Sync starts automatically when the Warband bank is available.",
}

local function GetCurrentSyncMode()
    if not NexusDepositDB then
        return SYNC_MODE_AUTO
    end
    return NormalizeSyncMode(NexusDepositDB.syncMode)
end

local function ApplySyncModeSelectionState(mode)
    if selling then
        local setting = Settings.GetSetting("Nexus_vendorListed")
        syncModeDropdown:SetDefaultText(setting:GetValue() and "Enabled" or "Disabled")
        syncModeDropdown:GenerateMenu()
        return
    end
    local normalized = NormalizeSyncMode(mode)
    if syncModeDropdown then
        syncModeDropdown:SetDefaultText(syncModeDisplayText[normalized] or normalized)
        syncModeDropdown:GenerateMenu()
    end
end

local function RefreshSyncModeInstructionText()
    if instruction then
        if selling then
            instruction:SetText("Alt-click or drop a bag item to add it to AutoSell.")
            return
        end
        instruction:SetText(syncModeInstructionText[GetCurrentSyncMode()] or syncModeInstructionText[SYNC_MODE_AUTO])
    end
end

local SetSyncModeFromUI

local syncModeLabel = uiFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
syncModeLabel:SetPoint("TOPLEFT", 20, -35)
syncModeLabel:SetText("Deposit Mode")

-- Retail menu descriptions avoid legacy shared dropdown globals.
syncModeDropdown = CreateFrame("DropdownButton", nil, uiFrame, "WowStyle1DropdownTemplate")
syncModeDropdown:SetPoint("TOPLEFT", syncModeLabel, "BOTTOMLEFT", 0, -4)
syncModeDropdown:SetWidth(160)
syncModeDropdown:SetDefaultText(syncModeDisplayText[GetCurrentSyncMode()])
syncModeDropdown:SetupMenu(function(_, rootDescription)
    if selling then
        local setting = Settings.GetSetting("Nexus_vendorListed")
        for _, value in ipairs({true, false}) do
            rootDescription:CreateRadio(value and "Enabled" or "Disabled",
                function() return setting:GetValue() == value end,
                function()
                    setting:SetValue(value)
                    ApplySyncModeSelectionState()
                end)
        end
        return
    end
    for _, mode in ipairs(syncModeOrder) do
        rootDescription:CreateRadio(syncModeDisplayText[mode], function(value)
            return GetCurrentSyncMode() == value
        end, function(value)
            if SetSyncModeFromUI then SetSyncModeFromUI(value) end
        end, mode)
    end
end)

-- Item Drop Slot (drag materials here to track for deposit)
local itemDropBtn = CreateFrame("Button", nil, uiFrame, "BackdropTemplate")
itemDropBtn:SetSize(52, 52)
itemDropBtn:SetPoint("LEFT", syncModeDropdown, "RIGHT", 34, 0)
itemDropBtn:RegisterForClicks("AnyUp")
itemDropBtn:RegisterForDrag("LeftButton")
itemDropBtn:SetNormalTexture("Interface\\Buttons\\UI-Quickslot2")
itemDropBtn:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
itemDropBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

local itemDropBg = itemDropBtn:CreateTexture(nil, "BACKGROUND")
itemDropBg:SetAllPoints()
itemDropBg:SetTexture("Interface\\Buttons\\UI-EmptySlot-White")
itemDropBg:SetVertexColor(0.1, 0.1, 0.1, 0.8)
local dropLabel = itemDropBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
dropLabel:SetPoint("BOTTOM", itemDropBtn, "TOP", 0, 2)
dropLabel:SetText("Add Item")

local itemDropIcon = itemDropBtn:CreateTexture(nil, "ARTWORK")
-- Inset the icon slightly so it sits nicely inside the border
itemDropIcon:SetPoint("TOPLEFT", itemDropBtn, "TOPLEFT", 6, -6)
itemDropIcon:SetPoint("BOTTOMRIGHT", itemDropBtn, "BOTTOMRIGHT", -6, 6)
itemDropIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
itemDropIcon:Hide()

-- Keep the frame textures exactly aligned to the icon bounds.
local ITEM_DROP_BORDER_TEX_INSET = 0.30
local itemDropNormal = itemDropBtn:GetNormalTexture()
if itemDropNormal then
    itemDropNormal:ClearAllPoints()
    itemDropNormal:SetPoint("TOPLEFT", itemDropIcon, "TOPLEFT", 0, 0)
    itemDropNormal:SetPoint("BOTTOMRIGHT", itemDropIcon, "BOTTOMRIGHT", 0, 0)
    itemDropNormal:SetDrawLayer("OVERLAY", 1)
    itemDropNormal:SetTexCoord(
        ITEM_DROP_BORDER_TEX_INSET,
        1 - ITEM_DROP_BORDER_TEX_INSET,
        ITEM_DROP_BORDER_TEX_INSET,
        1 - ITEM_DROP_BORDER_TEX_INSET
    )
end

local itemDropPushed = itemDropBtn:GetPushedTexture()
if itemDropPushed then
    itemDropPushed:ClearAllPoints()
    itemDropPushed:SetPoint("TOPLEFT", itemDropIcon, "TOPLEFT", 0, 0)
    itemDropPushed:SetPoint("BOTTOMRIGHT", itemDropIcon, "BOTTOMRIGHT", 0, 0)
    itemDropPushed:SetDrawLayer("OVERLAY", 1)
    itemDropPushed:SetTexCoord(
        ITEM_DROP_BORDER_TEX_INSET,
        1 - ITEM_DROP_BORDER_TEX_INSET,
        ITEM_DROP_BORDER_TEX_INSET,
        1 - ITEM_DROP_BORDER_TEX_INSET
    )
end

local itemDropHighlight = itemDropBtn:GetHighlightTexture()
if itemDropHighlight then
    itemDropHighlight:ClearAllPoints()
    itemDropHighlight:SetPoint("TOPLEFT", itemDropIcon, "TOPLEFT", 0, 0)
    itemDropHighlight:SetPoint("BOTTOMRIGHT", itemDropIcon, "BOTTOMRIGHT", 0, 0)
    itemDropHighlight:SetDrawLayer("OVERLAY", 2)
    itemDropHighlight:SetTexCoord(
        ITEM_DROP_BORDER_TEX_INSET,
        1 - ITEM_DROP_BORDER_TEX_INSET,
        ITEM_DROP_BORDER_TEX_INSET,
        1 - ITEM_DROP_BORDER_TEX_INSET
    )
end

local addStatusText = uiFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
addStatusText:SetPoint("TOP", uiFrame, "TOP", 0, -112)
addStatusText:SetWidth(340)
addStatusText:SetJustifyH("CENTER")
addStatusText:SetWordWrap(false)
addStatusText:SetText("")

local SaveItemFromUI
local RefreshLastAddedItemIcon
local altClickHookInstalled = false

local function FindItemLocationForCursorItem(itemID)
    local normalizedID = NormalizeItemID(itemID)
    if not normalizedID
        or not ItemLocation
        or not C_Container
        or type(C_Container.GetContainerItemInfo) ~= "function"
        or type(C_Container.GetContainerNumSlots) ~= "function" then
        return nil
    end

    local function ScanBagRange(requireLocked)
        local maxBagIndex = NUM_BAG_SLOTS or 4
        local bagIDs = {}

        for bagID = 0, maxBagIndex do
            table.insert(bagIDs, bagID)
        end

        if REAGENT_BAG_INDEX and REAGENT_BAG_INDEX > maxBagIndex then
            table.insert(bagIDs, REAGENT_BAG_INDEX)
        end

        for _, bagID in ipairs(bagIDs) do
            local slotCount = C_Container.GetContainerNumSlots(bagID) or 0
            for slot = 1, slotCount do
                local info = C_Container.GetContainerItemInfo(bagID, slot)
                if info and info.itemID == normalizedID and (not requireLocked or info.isLocked) then
                    local itemLocation = ItemLocation:CreateFromBagAndSlot(bagID, slot)
                    if itemLocation and itemLocation.IsValid and itemLocation:IsValid() then
                        return itemLocation
                    end
                end
            end
        end

        return nil
    end

    -- When dragging from a bag slot, that source slot is usually locked.
    return ScanBagRange(true) or ScanBagRange(false)
end

local function IsItemLocationSoulbound(itemLocation)
    if not itemLocation or not itemLocation.IsValid or not itemLocation:IsValid() then
        return false
    end

    if itemLocation.IsBagAndSlot
        and itemLocation:IsBagAndSlot()
        and C_TooltipInfo
        and type(C_TooltipInfo.GetBagItem) == "function" then
        local bagID, slot = itemLocation:GetBagAndSlot()
        if bagID and slot then
            local tooltipData = C_TooltipInfo.GetBagItem(bagID, slot)
            if tooltipData then
                local soulboundBinding = Enum and Enum.TooltipDataItemBinding and Enum.TooltipDataItemBinding.Soulbound or 3
                if tooltipData.bonding ~= nil then
                    return tooltipData.bonding == soulboundBinding or tooltipData.bonding == 3
                end
            end
        end
    end

    -- Fallback if TooltipInfo data is unavailable.
    if C_Item and type(C_Item.IsBound) == "function" and C_Item.IsBound(itemLocation) then
        if type(C_Item.IsBoundToAccountUntilEquip) == "function" and C_Item.IsBoundToAccountUntilEquip(itemLocation) then
            return false
        end
        if type(C_Item.IsItemBindToAccount) == "function" and type(C_Item.GetItemLink) == "function" then
            local itemLink = C_Item.GetItemLink(itemLocation)
            if itemLink and C_Item.IsItemBindToAccount(itemLink) then
                return false
            end
        end
        return true
    end

    return false
end

local function InstallAltClickAddHook()
    if altClickHookInstalled then
        return
    end

    if type(hooksecurefunc) ~= "function" or type(HandleModifiedItemClick) ~= "function" then
        return
    end

    hooksecurefunc("HandleModifiedItemClick", function(itemLink, itemLocation)
        if not uiFrame or not uiFrame:IsShown() then
            return
        end

        if not (IsAltKeyDown and IsAltKeyDown()) then
            return
        end

        if (IsControlKeyDown and IsControlKeyDown()) or (IsShiftKeyDown and IsShiftKeyDown()) then
            return
        end

        -- Limit this behavior to bag-slot items to avoid accidental adds from chat links/tooltips.
        if not itemLocation or not itemLocation.IsBagAndSlot or not itemLocation:IsBagAndSlot() then
            return
        end

        local bag = itemLocation:GetBagAndSlot()
        if not bag or bag < 0 or bag > NUM_TOTAL_EQUIPPED_BAG_SLOTS then return end
        local itemID
        if C_Item and C_Item.GetItemID then
            local ok, value = pcall(C_Item.GetItemID, itemLocation)
            if ok then
                itemID = NormalizeItemID(value)
            end
        end

        if not itemID and type(itemLink) == "string" then
            itemID = NormalizeItemID((C_Item.GetItemInfoInstant(itemLink)))
        end

        if itemID and SaveItemFromUI then
            SaveItemFromUI(itemID, true, itemLocation)
        end
    end)

    altClickHookInstalled = true
end

local iconGeneration = 0
RefreshLastAddedItemIcon = function()
    iconGeneration = iconGeneration + 1
    local generation = iconGeneration
    local lastItemID
    if selling then lastItemID = Nexus.DB.lastSaleItem
    else lastItemID = NexusDepositDB and NormalizeItemID(NexusDepositDB.lastAddedItemID) end
    if not lastItemID then
        itemDropIcon:Hide()
        return
    end

    local item = Item:CreateFromItemID(lastItemID)
    item:ContinueOnItemLoad(function()
        if generation ~= iconGeneration then return end
        itemDropIcon:SetTexture(item:GetItemIcon())
        itemDropIcon:Show()
    end)
end

-- Instruction Text (Bottom)
instruction = uiFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
instruction:SetPoint("BOTTOM", 0, 15)
RefreshSyncModeInstructionText()

-- Drag & Drop Logic for the Item Slot
local function HandleItemDrop()
    local cursorType, itemID = GetCursorInfo()
    if cursorType == "item" and itemID then
        if SaveItemFromUI then
            SaveItemFromUI(itemID, true)
        end
        ClearCursor() -- Drops the item safely back in the bag
    end
end
itemDropBtn:SetScript("OnReceiveDrag", HandleItemDrop)
itemDropBtn:SetScript("OnClick", HandleItemDrop)

-------------------------------------------------------------------------------
-- 3. Visual List Setup (ScrollFrame)
-------------------------------------------------------------------------------
local scrollFrame = CreateFrame("ScrollFrame", "WAD_ScrollFrame", uiFrame, "UIPanelScrollFrameTemplate")
scrollFrame:SetPoint("TOPLEFT", 20, -152)
scrollFrame:SetPoint("BOTTOMRIGHT", -40, 45)

local scrollChild = CreateFrame("Frame")
scrollFrame:SetScrollChild(scrollChild)
scrollChild:SetSize(300, 10)

local listRows = {}

-------------------------------------------------------------------------------
-- Logic: Bank & Profession Handling
-------------------------------------------------------------------------------
local function GetTrackedDepositItems()
    local tracked = {}
    local sortedIDs = {}

    if not NexusDepositDB or type(NexusDepositDB.items) ~= "table" then
        return tracked, sortedIDs
    end

    for _, id in ipairs(NexusDepositDB.items) do
        local normalizedID = NormalizeItemID(id)
        if normalizedID and not tracked[normalizedID] then
            tracked[normalizedID] = true
            table.insert(sortedIDs, normalizedID)
        end
    end

    table.sort(sortedIDs)
    return tracked, sortedIDs
end

local function RefreshItemList()
    -- Hide old rows
    for _, row in ipairs(listRows) do row:Hide() end

    local yOffset = 0
    local rowIndex = 1
    local tracked, sortedIDs
    if selling then
        tracked, sortedIDs = NexusSellList, {}
        for id in pairs(tracked) do sortedIDs[#sortedIDs+1] = id end
        table.sort(sortedIDs)
    else
        tracked, sortedIDs = GetTrackedDepositItems()
    end

    for _, id in ipairs(sortedIDs) do
        local row = listRows[rowIndex]
        if not row then
            row = CreateFrame("Frame", nil, scrollChild)
            row:SetSize(300, 32)

            local icon = row:CreateTexture(nil, "ARTWORK")
            icon:SetSize(24, 24)
            icon:SetPoint("LEFT", 5, 0)
            -- Add a simple border to the icon for the ElvUI feel
            icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            row.icon = icon

            local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            text:SetPoint("LEFT", icon, "RIGHT", 10, 0)
            text:SetWidth(225)
            text:SetJustifyH("LEFT")
            text:SetWordWrap(false)
            row.text = text

            local removeBtn = CreateFrame("Button", nil, row, "UIPanelCloseButton")
            removeBtn:SetSize(24, 24)
            removeBtn:SetPoint("RIGHT", 0, 0)
            row.removeBtn = removeBtn

            listRows[rowIndex] = row
        end

        row.itemID = id
        row.text:SetText("Loading item " .. id)
        row.icon:SetTexture(134400)
        row:SetPoint("TOPLEFT", 0, yOffset)
        row:Show()

        -- Load Item Data (Icon and Name)
        local item = Item:CreateFromItemID(id)
        if item:IsItemEmpty() then
            row.text:SetText("Unknown Item ID: " .. id)
            row.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        else
            item:ContinueOnItemLoad(function()
                if row.itemID ~= id then return end
                local label = item:GetItemName() or ("ID: " .. id)
                if selling then
                    local _, link, _, _, _, _, _, _, _, _, price = C_Item.GetItemInfo(id)
                    if link and not (issecretvalue and issecretvalue(price)) and price then label = link .. "  " .. Nexus:FormatGoldCopper(price) end
                end
                row.text:SetText(label)
                row.icon:SetTexture(item:GetItemIcon())
            end)
        end

        -- Handle Remove Button
        if tracked[id] then
            row.removeBtn:Show()
            row.removeBtn:SetScript("OnClick", function()
                if selling then
                    Nexus.ChangeSaleItem("remove", tostring(id))
                    Nexus.RefreshSaleList()
                    return
                end
                if RemoveTrackedItem(id) then
                    if NexusDepositDB and NexusDepositDB.lastAddedItemID == id then
                        NexusDepositDB.lastAddedItemID = NexusDepositDB.items[#NexusDepositDB.items]
                        RefreshLastAddedItemIcon()
                    end
                    Nexus:Print("Removed Item ID " .. id .. " from auto deposit.")
                end
                RefreshItemList()
            end)
        else
            row.removeBtn:Hide() -- Only user-defined rows are removable
        end

        yOffset = yOffset - 36
        rowIndex = rowIndex + 1
    end

    scrollChild:SetHeight(math.abs(yOffset))
end

local function GetScannableBagIDs()
    local bagIDs = {}
    local maxBagIndex = NUM_BAG_SLOTS or 4

    for bag = 0, maxBagIndex do
        table.insert(bagIDs, bag)
    end

    -- Include reagent bag for scanning when present.
    if REAGENT_BAG_INDEX
        and REAGENT_BAG_INDEX > maxBagIndex
        and C_Container
        and C_Container.GetContainerNumSlots then
        local ok, slots = pcall(C_Container.GetContainerNumSlots, REAGENT_BAG_INDEX)
        if ok and type(slots) == "number" and slots > 0 then
            table.insert(bagIDs, REAGENT_BAG_INDEX)
        end
    end

    return bagIDs
end

local function FindEmptyWarbankSlot(bankTabs)
    for _, bagID in ipairs(bankTabs) do
        local numSlots = C_Container.GetContainerNumSlots(bagID) or 0
        for slot = 1, numSlots do
            local info = C_Container.GetContainerItemInfo(bagID, slot)
            if not info then
                return bagID, slot
            end
        end
    end

    return nil, nil
end

local function ScanBagSlotsByItem(itemID)
    local slots = {}

    for _, bag in ipairs(GetScannableBagIDs()) do
        local numSlots = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, numSlots do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID == itemID and info.stackCount and info.stackCount > 0 then
                table.insert(slots, {
                    bagID = bag,
                    slot = slot,
                    stackCount = info.stackCount,
                })
            end
        end
    end

    return slots
end

local function FindStackableWarbankSlot(itemID, bankTabs)
    for _, bagID in ipairs(bankTabs) do
        local numSlots = C_Container.GetContainerNumSlots(bagID) or 0
        for slot = 1, numSlots do
            local info = C_Container.GetContainerItemInfo(bagID, slot)
            if info and info.itemID == itemID and info.stackCount and info.stackCount > 0 then
                local maxStack

                if ItemLocation and ItemLocation.CreateFromBagAndSlot and C_Item and C_Item.GetItemMaxStackSize then
                    local itemLocation = ItemLocation:CreateFromBagAndSlot(bagID, slot)
                    if itemLocation and C_Item.DoesItemExist and C_Item.DoesItemExist(itemLocation) then
                        maxStack = C_Item.GetItemMaxStackSize(itemLocation)
                    end
                end

                if not maxStack or maxStack <= 0 then
                    local _, _, _, _, _, _, _, stackSize = C_Item.GetItemInfo(itemID)
                    maxStack = stackSize
                end

                if not maxStack or maxStack <= 0 or info.stackCount < maxStack then
                    return bagID, slot
                end
            end
        end
    end

    return nil, nil
end

local function IsBagItemAllowedInWarbank(bagID, slot)
    if not C_Bank
        or not C_Bank.IsItemAllowedInBankType
        or not ItemLocation
        or not ItemLocation.CreateFromBagAndSlot
        or not ACCOUNT_BANK_TYPE then
        return true
    end

    local itemLocation = ItemLocation:CreateFromBagAndSlot(bagID, slot)
    if not itemLocation then
        return false
    end

    return C_Bank.IsItemAllowedInBankType(ACCOUNT_BANK_TYPE, itemLocation)
end

local function FindWarbankSortButton()
    local candidates = {
        _G.ElvUI_BankContainerFrameSortButton,
        _G.BankItemAutoSortButton,
        _G.AccountBankPanel and _G.AccountBankPanel.AutoSortButton,
        _G.AccountBankPanelAutoSortButton,
        _G.BankPanel and _G.BankPanel.AutoSortButton,
        _G["BankPanelAutoSortButton"],
    }

    for _, button in ipairs(candidates) do
        if button and button.Click then
            return button
        end
    end

    return nil
end

local function TriggerWarbankSort()
    local sortButton = FindWarbankSortButton()
    if sortButton then
        if not sortButton.IsEnabled or sortButton:IsEnabled() then
            local clicked = pcall(sortButton.Click, sortButton)
            if clicked then
                return true
            end
        end
    end

    if C_Container and C_Container.SortBank then
        local sorted = false
        if ACCOUNT_BANK_TYPE then
            sorted = pcall(C_Container.SortBank, ACCOUNT_BANK_TYPE)
        end
        if not sorted then
            sorted = pcall(C_Container.SortBank)
        end
        if sorted then
            return true
        end
    end

    return false
end

local function RunPreSyncSort(runID, onComplete)
    if type(onComplete) ~= "function" then
        return
    end

    if runID and not IsCurrentSyncRun(runID) then
        return
    end

    if runID and preSyncSortCompletedRuns[runID] then
        onComplete(true)
        return
    end

    if not TriggerWarbankSort() then
        AbortSyncRun(runID, "Unable to trigger warbank sort. Sync stopped.")
        return
    end

    C_Timer.After(PRE_SYNC_SORT_DELAY, function()
        if runID and not IsCurrentSyncRun(runID) then
            return
        end
        if runID then
            preSyncSortCompletedRuns[runID] = true
        end
        onComplete(true)
    end)
end

local function StartSyncWhenWarbankReady(runID)
    if runID and not IsCurrentSyncRun(runID) then
        return
    end

    if InCombatLockdown and InCombatLockdown() then
        if runID then
            AbortSyncRun(runID, "Cannot sync while in combat.")
        else
            Nexus:Print("Cannot sync while in combat.")
        end
        return
    end

    local attempts = 0
    local maxAttempts = 20

    local function TryStart()
        if runID and not IsCurrentSyncRun(runID) then
            return
        end

        attempts = attempts + 1
        if not BankFrame or not BankFrame:IsShown() then
            if runID then
                AbortSyncRun(runID, "Bank closed. Sync stopped.")
            end
            return
        end

        local canView = C_Bank and C_Bank.CanViewBank and C_Bank.CanViewBank(ACCOUNT_BANK_TYPE)
        local tabs = C_Bank and C_Bank.FetchPurchasedBankTabIDs and C_Bank.FetchPurchasedBankTabIDs(ACCOUNT_BANK_TYPE)
        if canView and tabs and #tabs > 0 then
            RunPreSyncSort(runID, function(sorted)
                if not sorted then
                    return
                end
                if not EnsureSyncCanContinue(runID) then
                    return
                end
                ProcessWithdrawal({ count = 0, runID = runID })
            end)
            return
        end

        if attempts < maxAttempts then
            C_Timer.After(0.25, TryStart)
        else
            if runID then
                AbortSyncRun(runID, "Warbank did not become ready in time. Open the Warband tab and try again.")
            else
                Nexus:Print("Warbank did not become ready in time. Open the Warband tab and try again.")
            end
        end
    end

    C_Timer.After(0.05, TryStart)
end

local function StartSyncRun(runID)
    if not IsCurrentSyncRun(runID) then
        return
    end

    if Nexus.BankBusy() then
        AbortSyncRun(runID, "Bank busy")
        return
    end
    SetWarbandState(WARBAND_STATES.DEPOSITING)
    Nexus:Print("Starting bank sync...")
    StartSyncWhenWarbankReady(runID)
end

local function RequestSyncStart()
    if syncInProgress then
        Nexus:Print("Sync already pending or in progress.")
        return
    end

    local runID = StartNewSyncRun()
    local mode = NormalizeSyncMode(NexusDepositDB and NexusDepositDB.syncMode)
    local needsConfirmation = mode == SYNC_MODE_CONFIRMATION

    if needsConfirmation then
        PromptSyncConfirmation(runID, function()
            StartSyncRun(runID)
        end)
        return
    end

    StartSyncRun(runID)
end

ProcessWithdrawal = function(retry)
    if not ACCOUNT_BANK_TYPE
        or not C_Bank
        or not C_Bank.CanViewBank
        or not C_Bank.FetchPurchasedBankTabIDs
        or not C_Container
        or not C_Container.GetContainerItemInfo
        or not C_Container.GetContainerNumSlots
        or not C_Container.PickupContainerItem
        or not C_Container.UseContainerItem
        or not C_Item then
        return
    end

    local runID
    local retryCount = 0
    if type(retry) == "table" then
        runID = retry.runID
        retryCount = tonumber(retry.count) or 0
    else
        retryCount = tonumber(retry) or 0
    end

    retry = retryCount

    if not runID then
        runID = StartNewSyncRun()
    end

    if not IsCurrentSyncRun(runID) then
        return
    end

    if not EnsureSyncCanContinue(runID) then
        return
    end

    if not preSyncSortCompletedRuns[runID] then
        RunPreSyncSort(runID, function(sorted)
            if not sorted then
                return
            end
            if not EnsureSyncCanContinue(runID) then
                return
            end
            ProcessWithdrawal({ count = retry, runID = runID })
        end)
        return
    end

    local bankTabs = C_Bank.FetchPurchasedBankTabIDs(ACCOUNT_BANK_TYPE)
    if not bankTabs or #bankTabs == 0 then
        if retry < 12 then
            C_Timer.After(0.35, function()
                ProcessWithdrawal({ count = retry + 1, runID = runID })
            end)
        else
            AbortSyncRun(runID, "Unable to access Warbank tabs. Open the Warband tab and try again.")
        end
        return
    end

    local _, trackedItems = GetTrackedDepositItems()
    local queue = {}

    for _, itemID in ipairs(trackedItems) do
        local bagSlots = ScanBagSlotsByItem(itemID)
        for _, slotData in ipairs(bagSlots) do
            table.insert(queue, {
                bagID = slotData.bagID,
                slot = slotData.slot,
                amount = slotData.stackCount,
                itemID = itemID,
                lockRetries = 0,
            })
        end
    end

    -- Process the queue asynchronously and safely
    local function ProcessQueue()
        if not EnsureSyncCanContinue(runID) then
            return
        end

        if #queue == 0 then
            CompleteSyncRun(runID)
            Nexus:Print("Bank sync complete.")
            return
        end

        local function RetryTaskAfterLock(taskData)
            taskData.lockRetries = (tonumber(taskData.lockRetries) or 0) + 1
            if taskData.lockRetries > MAX_LOCK_RETRIES_PER_TASK then
                ClearCursor()
                AbortSyncRun(runID, GetItemLockRetryLimitMessage())
                return
            end

            table.insert(queue, 1, taskData)
            local retryDelay = LOCKED_TASK_RETRY_BASE_DELAY
                + ((taskData.lockRetries - 1) * LOCKED_TASK_RETRY_STEP_DELAY)
            QueueNextTransferStep(ProcessQueue, retryDelay)
        end

        local function ContinueAfterTransfer(taskData, originalStackCount, minDecrease, failureMessage)
            WaitForSourceSlotMovement(
                runID,
                taskData.bagID,
                taskData.slot,
                taskData.itemID,
                originalStackCount,
                minDecrease,
                function(moved)
                    if not moved then
                        if SawRecentItemLockedError() then
                            RetryTaskAfterLock(taskData)
                            return
                        end
                        AbortSyncRun(runID, failureMessage or "Transfer did not complete. Sync stopped.")
                        return
                    end
                    QueueNextTransferStep(ProcessQueue)
                end
            )
        end

        local task = table.remove(queue, 1)

        WaitForSourceSlotUnlocked(runID, task.bagID, task.slot, task.itemID, function(unlocked, info)
            if not unlocked then
                RetryTaskAfterLock(task)
                return
            end

            if not EnsureSyncCanContinue(runID) then
                return
            end

            if not info or info.itemID ~= task.itemID then
                -- Item moved, changed, or no longer exists at this slot.
                QueueNextTransferStep(ProcessQueue)
                return
            end

            -- Deposit this bag slot into account bank using Blizzard's bank-aware API path.
            local originalStackCount = info.stackCount or 0
            local useStartedAt = GetCurrentTimeSeconds()
            C_Container.UseContainerItem(task.bagID, task.slot, nil, ACCOUNT_BANK_TYPE, false)
            if SawItemLockedErrorSince(useStartedAt) then
                RetryTaskAfterLock(task)
                return
            end

            -- Fallback: if the stack did not move, try explicit pickup/place into a warbank slot.
            C_Timer.After(0.2, function()
                if not EnsureSyncCanContinue(runID) then
                    return
                end

                local postInfo = C_Container.GetContainerItemInfo(task.bagID, task.slot)
                local unchanged = postInfo
                    and postInfo.itemID == task.itemID
                    and postInfo.stackCount == originalStackCount
                    and not postInfo.isLocked

                if unchanged then
                    if not IsBagItemAllowedInWarbank(task.bagID, task.slot) then
                        AbortSyncRun(runID, "Item cannot be deposited into Warband bank. Sync stopped.")
                        return
                    end

                    local targetBankBag, targetBankSlot = FindStackableWarbankSlot(task.itemID, bankTabs)
                    if not targetBankBag or not targetBankSlot then
                        targetBankBag, targetBankSlot = FindEmptyWarbankSlot(bankTabs)
                    end

                    if targetBankBag and targetBankSlot then
                        ClearCursor()
                        local pickupFromBagStartedAt = GetCurrentTimeSeconds()
                        C_Container.PickupContainerItem(task.bagID, task.slot)
                        if SawItemLockedErrorSince(pickupFromBagStartedAt) then
                            ClearCursor()
                            RetryTaskAfterLock(task)
                            return
                        end
                        if GetCursorInfo() == "item" then
                            local placeIntoBankStartedAt = GetCurrentTimeSeconds()
                            C_Container.PickupContainerItem(targetBankBag, targetBankSlot)
                            if SawItemLockedErrorSince(placeIntoBankStartedAt) then
                                ClearCursor()
                                RetryTaskAfterLock(task)
                                return
                            end
                            if GetCursorInfo() == "item" then
                                ClearCursor()
                            end
                        else
                            ClearCursor()
                        end
                    end
                end

                ContinueAfterTransfer(task, originalStackCount, 1, GetTransferStallMessage())
            end)
        end)
    end

    if #queue > 0 then
        ProcessQueue()
    else
        CompleteSyncRun(runID)
    end
end

-------------------------------------------------------------------------------
-- Manual Get Button (Attached to BankFrame)
-------------------------------------------------------------------------------
local manualGetBtn

local function ElevateManualButtonAbove(referenceBtn)
    if not manualGetBtn or not referenceBtn then
        return
    end

    local referenceParent = referenceBtn.GetParent and referenceBtn:GetParent()
    if referenceParent and manualGetBtn:GetParent() ~= referenceParent then
        manualGetBtn:SetParent(referenceParent)
    end

    if referenceBtn.GetFrameStrata then
        manualGetBtn:SetFrameStrata(referenceBtn:GetFrameStrata())
    elseif BankFrame and BankFrame.GetFrameStrata then
        manualGetBtn:SetFrameStrata(BankFrame:GetFrameStrata())
    end

    local refLevel = (referenceBtn.GetFrameLevel and referenceBtn:GetFrameLevel()) or 1
    manualGetBtn:SetFrameLevel(refLevel + 5)
end

local function FindWarbandReferenceButton()
    local candidates = {
        _G.AccountBankPanel and _G.AccountBankPanel.WithdrawButton,
        _G.AccountBankPanel and _G.AccountBankPanel.DepositButton,
        _G.WarbandBankPanel and _G.WarbandBankPanel.WithdrawButton,
        _G.WarbandBankPanel and _G.WarbandBankPanel.DepositButton,
        _G.BankPanel and _G.BankPanel.WithdrawButton,
        _G.BankPanel and _G.BankPanel.DepositButton,
        _G["AccountBankPanelWithdrawButton"],
        _G["AccountBankPanelDepositButton"],
        _G["WarbandBankPanelWithdrawButton"],
        _G["WarbandBankPanelDepositButton"],
    }

    for _, button in ipairs(candidates) do
        if button and button.GetObjectType and button:GetObjectType() == "Button" then
            return button
        end
    end

    return nil
end

local function PositionManualGetButton()
    if not manualGetBtn or not BankFrame then
        return
    end

    manualGetBtn:ClearAllPoints()

    local elvDepositButton = _G.ElvUI_BankContainerFrameDepositButton
    if elvDepositButton and elvDepositButton.GetObjectType and elvDepositButton:GetObjectType() == "Button" then
        ElevateManualButtonAbove(elvDepositButton)
        local width, height = elvDepositButton:GetSize()
        if width and width > 0 and height and height > 0 then
            manualGetBtn:SetSize(width, height)
        else
            manualGetBtn:SetSize(110, 22)
        end
        manualGetBtn:SetPoint("LEFT", elvDepositButton, "RIGHT", 8, 0)
        return
    end

    local referenceBtn = FindWarbandReferenceButton()
    if referenceBtn then
        ElevateManualButtonAbove(referenceBtn)
        local width, height = referenceBtn:GetSize()
        if width and width > 0 and height and height > 0 then
            manualGetBtn:SetSize(width, height)
        else
            manualGetBtn:SetSize(110, 22)
        end
        manualGetBtn:SetPoint("RIGHT", referenceBtn, "LEFT", -8, 0)
        return
    end

    -- Fallback when warband controls are not yet available.
    if manualGetBtn:GetParent() ~= BankFrame then
        manualGetBtn:SetParent(BankFrame)
    end
    if BankFrame and BankFrame.GetFrameStrata then
        manualGetBtn:SetFrameStrata(BankFrame:GetFrameStrata())
    end
    local bankLevel = (BankFrame and BankFrame.GetFrameLevel and BankFrame:GetFrameLevel()) or 1
    manualGetBtn:SetFrameLevel(bankLevel + 10)
    manualGetBtn:SetSize(110, 22)
    manualGetBtn:SetPoint("BOTTOMLEFT", BankFrame, "BOTTOMLEFT", 4, 6)
end

local function EnsureManualGetButton()
    if manualGetBtn then
        return manualGetBtn
    end

    if _G.WAD_ManualGetButton then
        manualGetBtn = _G.WAD_ManualGetButton
        return manualGetBtn
    end

    if not BankFrame then
        return nil
    end

    manualGetBtn = CreateFrame("Button", "WAD_ManualGetButton", BankFrame, "UIPanelButtonTemplate")
    manualGetBtn:SetSize(110, 22)
    manualGetBtn:SetPoint("BOTTOMLEFT", BankFrame, "BOTTOMLEFT", 4, 6)
    manualGetBtn:SetText("Sync")
    manualGetBtn:Hide() -- Hidden by default

    manualGetBtn:SetScript("OnClick", function()
        RequestSyncStart()
    end)

    PositionManualGetButton()

    return manualGetBtn
end

local function RefreshManualSyncButtonVisibility()
    local btn = EnsureManualGetButton()
    if not btn then
        return
    end

    if BankFrame and BankFrame:IsShown() then
        PositionManualGetButton()
        btn:SetShown(GetCurrentSyncMode() == SYNC_MODE_MANUAL)
        return
    end

    btn:Hide()
end

SetSyncModeFromUI = function(mode)
    if not NexusDepositDB then
        return
    end

    local normalized = NormalizeSyncMode(mode)
    NexusDepositDB.syncMode = normalized
    ApplySyncModeSelectionState(normalized)
    RefreshSyncModeInstructionText()
    Nexus:Print("Deposit mode set to: " .. (syncModeDisplayText[normalized] or normalized))
    RefreshManualSyncButtonVisibility()
end

SaveItemFromUI = function(overrideItemID, triggeredByDrag, sourceItemLocation)
    local id = NormalizeItemID(overrideItemID)

    if not id then
        Nexus:Print("Please drop a valid item.")
        return
    end

    if selling then
        local added = Nexus.ChangeSaleItem("add", tostring(id))
        addStatusText:SetText(added and ("Added Item ID " .. id .. " to AutoSell.") or "Item not added. See chat for details.")
        Nexus.RefreshSaleList()
        return
    end

    local itemLocation = sourceItemLocation
    if not itemLocation and triggeredByDrag then
        itemLocation = FindItemLocationForCursorItem(id)
    end

    if itemLocation and IsItemLocationSoulbound(itemLocation) then
        addStatusText:SetText("Cannot add soulbound items to auto deposit.")
        Nexus:Print("Soulbound items cannot be added to auto deposit.")
        return
    end

    local added = AddTrackedItem(id)
    NexusDepositDB.lastAddedItemID = id
    RefreshLastAddedItemIcon()

    if not added then
        addStatusText:SetText("Item ID " .. id .. " is already in auto deposit.")
        if not triggeredByDrag then
            Nexus:Print("Item ID " .. id .. " is already in auto deposit.")
        end
    else
        addStatusText:SetText("Added Item ID " .. id .. " to auto deposit.")
        Nexus:Print("Added Item ID " .. id .. " to auto deposit.")
    end

    RefreshItemList()
end

function Nexus.RefreshSaleList()
    if selling and uiFrame:IsShown() then
        RefreshLastAddedItemIcon()
        RefreshItemList()
    end
end

local function RenderPanel()
    uiFrame.title:SetText(selling and "AutoSell" or "Warband Auto Deposit")
    syncModeLabel:SetText(selling and "Sell listed items" or "Deposit Mode")
    uiFrame:SetScale(GetPanelScale())
    scrollFrame:SetVerticalScroll(0)
    InstallAltClickAddHook()
    ApplySyncModeSelectionState(GetCurrentSyncMode())
    RefreshSyncModeInstructionText()
    RefreshLastAddedItemIcon()
    addStatusText:SetText("")
    RefreshItemList()
end
uiFrame:SetScript("OnShow", RenderPanel)

-------------------------------------------------------------------------------
-- Local Escape handling is attached after the window scripts are installed.
EnableLocalEscapeClose(uiFrame)

-- 5. Event Registration
-------------------------------------------------------------------------------
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("BANKFRAME_OPENED")
frame:RegisterEvent("BANKFRAME_CLOSED")

frame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        local loadedAddonName = ...
        if loadedAddonName ~= addonName then
            return
        end

        -- Unregister to save CPU, as ADDON_LOADED fires for every single addon
        self:UnregisterEvent("ADDON_LOADED")

        NexusDepositDB = NexusDepositDB or {}
        if not NexusDepositDB.importedWarbandItems and type(NexusDepositImport) == "table" then
            local items = BuildNormalizedItemList(NexusDepositImport.items)
            if #items > 0 then
                for _, id in ipairs(BuildNormalizedItemList(NexusDepositDB.items)) do
                    items[#items + 1] = id
                end
                NexusDepositDB.items = items
                NexusDepositDB.syncMode = NormalizeSyncMode(NexusDepositImport.syncMode)
                NexusDepositDB.scale = math.max(0.4, math.min(3, tonumber(NexusDepositImport.scale) or 1))
                NexusDepositDB.lastAddedItemID = NexusDepositDB.lastAddedItemID or NexusDepositImport.lastAddedItemID
                NexusDepositDB.importedWarbandItems = true
            end
        end
        NexusDepositImport = nil
        NexusDepositDB.scale = NexusDepositDB.scale or defaultGlobalDB.scale
        NexusDepositDB.syncMode = NexusDepositDB.syncMode or SYNC_MODE_MANUAL
        NexusDepositDB.syncMode = NormalizeSyncMode(NexusDepositDB.syncMode)
        NexusDepositDB.items = BuildNormalizedItemList(NexusDepositDB.items)
        NexusDepositDB.lastAddedItemID = NormalizeItemID(NexusDepositDB.lastAddedItemID)
        if NexusDepositDB.lastAddedItemID and not BuildItemLookup(NexusDepositDB.items)[NexusDepositDB.lastAddedItemID] then
            NexusDepositDB.lastAddedItemID = NexusDepositDB.items[#NexusDepositDB.items]
        end
        NexusDepositDB.autoWithdraw = nil
        NexusDepositDB.withdrawDelay = nil
        SetWarbandState(WARBAND_STATES.CLOSED)


        uiFrame:SetScale(NexusDepositDB.scale)

        ApplySyncModeSelectionState(NexusDepositDB.syncMode)
        RefreshSyncModeInstructionText()
        RefreshLastAddedItemIcon()
        InstallAltClickAddHook()
    elseif event == "BANKFRAME_OPENED" then
        self:RegisterEvent("PLAYER_REGEN_DISABLED")
        self:RegisterEvent("UI_ERROR_MESSAGE")
        SetWarbandState(WARBAND_STATES.OPEN)
        RefreshManualSyncButtonVisibility()
        C_Timer.After(0, RefreshManualSyncButtonVisibility)

        local syncMode = GetCurrentSyncMode()
        if syncMode == SYNC_MODE_AUTO or syncMode == SYNC_MODE_CONFIRMATION then
            RequestSyncStart()
        end
    elseif event == "BANKFRAME_CLOSED" then
        self:UnregisterEvent("PLAYER_REGEN_DISABLED")
        self:UnregisterEvent("UI_ERROR_MESSAGE")
        AbortSyncRun(activeSyncRunID, "Bank closed. Sync stopped.")
        SetWarbandState(WARBAND_STATES.CLOSED)

        if manualGetBtn then
            manualGetBtn:Hide()
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        AbortSyncRun(activeSyncRunID, "In combat. Sync stopped.")
    elseif event == "UI_ERROR_MESSAGE" and ERR_ITEM_LOCKED then
        for i = 1, select("#", ...) do
            local value = select(i, ...)
            if type(value) == "string" and value == ERR_ITEM_LOCKED then
                MarkItemLockedError()
                break
            end
        end
    end
end)

-------------------------------------------------------------------------------
-- 6. Commands
-------------------------------------------------------------------------------
function Nexus.ShowItemManager(saleMode)
    if InCombatLockdown() then return Nexus:Print("The item list can't be opened in combat.") end
    if SettingsPanel and SettingsPanel:IsShown() then SettingsPanel:Close(true) end
    selling = saleMode
    if uiFrame:IsShown() then RenderPanel() else uiFrame:Show() end
end

local Deposit = {}
Nexus.Deposit = Deposit
Deposit.SetMode = SetSyncModeFromUI

function Deposit.ToggleList()
    if uiFrame:IsShown() and not selling then uiFrame:Hide() else Nexus.ShowItemManager(false) end
end

Deposit.commands = {
    { "list", Deposit.ToggleList, nil, "Choose which items to deposit" },
    { "mode", function(args)
        local mode = args:lower()
        if not syncModeDisplayText[mode] then return Nexus:Print("Use manual, confirmation or auto.") end
        SetSyncModeFromUI(mode)
    end, "<manual, confirmation or auto>", "Choose when deposits start" },
    { "status", function()
        Nexus:Print("Deposit mode is %s, with %d items listed.",
            syncModeDisplayText[GetCurrentSyncMode()], #NexusDepositDB.items)
    end, nil, "Show the mode and number of listed items" },
}
