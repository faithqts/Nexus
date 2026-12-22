-- Keeps the on-screen waypoint visible at any distance.
local NX = Nexus
NX.WaypointUnlimitedPinDistance = NX.WaypointUnlimitedPinDistance or {}
local M = NX.WaypointUnlimitedPinDistance
local original

local function targetAlpha()
    if not NX.CVars:GetBool("showInGameNavigation") or not C_Navigation.HasValidScreenPosition() then return 0 end
    return 1
end

function M:Enable()
    if not SuperTrackedFrame then return end
    original = SuperTrackedFrame.GetTargetAlphaBaseValue
    SuperTrackedFrame.GetTargetAlphaBaseValue = targetAlpha
end

function M:Disable()
    if original then SuperTrackedFrame.GetTargetAlphaBaseValue = original end
end

NX:RegisterModule({
    key = "waypointDistance", page = "waypoints", title = "Show pins at any distance",
    option = "interface.waypointTracking.unlimitedMapPinDistance", object = M,
})
