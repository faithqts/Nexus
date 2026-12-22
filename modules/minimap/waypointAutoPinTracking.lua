-- Tracks a map pin as soon as you place it.
local NX = Nexus
NX.WaypointAutoPinTracking = NX.WaypointAutoPinTracking or {}
local M = NX.WaypointAutoPinTracking
local frame

local function track()
    if not C_Map.HasUserWaypoint() then return end
    C_Timer.After(0, function() C_SuperTrack.SetSuperTrackedUserWaypoint(true) end)
end

function M:Enable(byUser)
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", track)
    end
    frame:RegisterEvent("USER_WAYPOINT_UPDATED")
    if byUser then track() end
end

function M:Disable()
    frame:UnregisterAllEvents()
end

NX:RegisterModule({
    key = "waypointTracking", page = "waypoints", title = "Track new map pins",
    option = "interface.waypointTracking.autoTrackMapPins", object = M,
})
