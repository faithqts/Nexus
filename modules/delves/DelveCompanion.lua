-- Warns in a delve when your companion has no role.
local NX = Nexus
NX.DelveCompanion = NX.DelveCompanion or {}
local M = NX.DelveCompanion
M.AnchorDisplayName = "Delve Companion"

local MAX_TRIES = 20
local frame, retry
local tries = 0

local function setShown(shown)
    if not shown then
        if M.Anchor then M.Anchor:Dismiss() end
        return
    end
    if not M.Anchor then
        M.Anchor = NX.Functions:CreateTextAlert(900, 100)
        M.Anchor:SetFrameStrata("HIGH")
    end
    M.Anchor:SetStyle(32, "#FF1A1A")
    NX.PlaceAnchor(M.Anchor, NX.DB.delveWarning, M.AnchorDisplayName)
    M.Anchor:Display("Delve Companion Role Not Set", true)
end

-- nil means the data has not loaded yet, which is not the same as an empty role.
-- Omitting companionID uses the active companion, just as Blizzard's UI does.
local function isRoleUnset()
    local treeID = C_DelvesUI.GetTraitTreeForCompanion()
    local nodeID = C_DelvesUI.GetRoleNodeForCompanion()
    if not treeID or treeID <= 0 or not nodeID or nodeID <= 0 then return nil end
    local configID = C_Traits.GetConfigIDByTreeID(treeID)
    if not configID or configID <= 0 then return nil end
    local node = C_Traits.GetNodeInfo(configID, nodeID)
    if not node then return nil end
    local entry = node.activeEntry
    return not entry or not entry.entryID or entry.entryID <= 0
end

local function stopRetry()
    if retry then retry:Cancel() end
    retry = nil
end

local function evaluate()
    stopRetry()
    if InCombatLockdown() or not C_DelvesUI.HasActiveDelve() or not C_ScenarioInfo.IsTieredEntranceScenario() then
        return setShown(false)
    end
    local unset = isRoleUnset()
    setShown(unset == true)
    if unset == nil and tries < MAX_TRIES then
        tries = tries + 1
        retry = C_Timer.NewTimer(1, evaluate)
    end
end

local EVENTS = {
    "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "ZONE_CHANGED_NEW_AREA", "SCENARIO_UPDATE",
    "ACTIVE_DELVE_DATA_UPDATE", "WALK_IN_DATA_UPDATE", "DELVES_ACCOUNT_DATA_ELEMENT_CHANGED",
    "TRAIT_CONFIG_UPDATED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
}

local function onEvent(_, event)
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_LEAVING_WORLD" then
        stopRetry()
        return setShown(false)
    end
    tries = 0
    evaluate()
end

function M:Enable()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", onEvent)
    end
    for _, event in ipairs(EVENTS) do frame:RegisterEvent(event) end
    tries = 0
    evaluate()
end

function M:Disable()
    frame:UnregisterAllEvents()
    stopRetry()
    setShown(false)
end

NX:RegisterModule({
    key = "delves", title = "Delve companion role warning",
    option = "delveWarningEnabled", object = M,
})
