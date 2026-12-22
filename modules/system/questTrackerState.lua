-- Remembers whether the objective tracker was collapsed.
local NX = Nexus
NX.QuestTrackerState = NX.QuestTrackerState or {}
local M = NX.QuestTrackerState
local frame, hooked

local function config()
    return NX.DB.system.questTrackerState
end

local function restore()
    local tracker = ObjectiveTrackerFrame
    if not tracker or not tracker.SetCollapsed then return end
    if not hooked then
        hooked = true
        hooksecurefunc(tracker, "SetCollapsed", function(_, collapsed)
            if config().enabled then config().collapsed = collapsed and true or false end
        end)
    end
    local collapsed = tracker:IsCollapsed() and true or false
    if config().collapsed == nil then
        config().collapsed = collapsed
    elseif config().collapsed ~= collapsed then
        tracker:SetCollapsed(config().collapsed)
    end
end

function M:Enable(byUser)
    -- Start from what is on screen instead of an old saved state.
    if byUser then config().collapsed = nil end
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", function() C_Timer.After(0, restore) end)
    end
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    C_Timer.After(0, restore)
end

function M:Disable()
    frame:UnregisterAllEvents()
end

NX:RegisterModule({
    key = "questTrackerState", page = "tracker", title = "Remember collapsed state",
    option = "system.questTrackerState.enabled", object = M,
})
