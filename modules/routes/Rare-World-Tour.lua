if not Nexus.routesAvailable then return end
-- Add future stops as { mapID, mapXPercent, mapYPercent, name } in travel order.
-- Map IDs match EasternKingdoms_Horde.lua: Silverpine = 21, Hillsbrad = 25.
local stops = {
    { 21, 61.2, 5.8, "Kree" },
    { 21, 57.8, 16.8, "Gorefang" },
    { 21, 53.2, 24.8, "Nightlash" },
    { 21, 50.0, 29.4, "Gnath" },
    { 21, 48.6, 24.6, "Bolgaff" },
    { 21, 38.0, 16.0, "Krethis" },
    { 21, 43.6, 50.8, "Berard" },
    { 21, 59.6, 40.8, "Wardog" },
    { 21, 59.4, 33.8, "Fenwick" },
    { 21, 58.0, 64.6, "Aquarius" },
    { 25, 31.6, 40.0, "Indigos" },
    { 21, 50.6, 59.8, "Thule" },
    { 21, 46.8, 69.8, "Effritus" },
    { 21, 49.4, 68.6, "Corpsefeeder" },
    { 25, 32.6, 79.8, "Scargil" },
    { 25, 35.0, 78.4, "Bjorn" },
    { 25, 37.0, 68.2, "Miasmiss" },
    { 25, 33.0, 55.0, "Prowler" },
    { 25, 47.0, 66.4, "Alitus" },
    { 25, 46.8, 76.0, "Carcinak" },
    { 25, 43.8, 74.4, "Creepthess" },
    { 25, 54.6, 76.6, "Zephris" },
    { 25, 58.6, 72.8, "Ro'Bark" },
    { 25, 28.6, 83.2, "Dustwing" },
    { 25, 56.2, 54.6, "Chordix" },
    { 25, 63.6, 52.6, "Samras" },
    { 25, 60.2, 28.8, "Maggarrak" },
    { 25, 57.6, 24.8, "Gravis Slipknot" },
    { 25, 49.8, 50.6, "Jimmy the Bleeder" },
    { 25, 44.2, 54.0, "Araga" },
    { 25, 45.6, 53.4, "Weevil" },
    { 25, 68.6, 56.0, "Lopex" },
}

local steps = {}
local HBD = LibStub("HereBeDragons-2.0")
for index, stop in ipairs(stops) do
    local zone, mapX, mapY, name = unpack(stop)
    local x, y = HBD:GetWorldCoordinatesFromZone(mapX / 100, mapY / 100, zone)
    assert(x and y, "Rare World Tour: cannot convert map " .. zone)
    local zoneName = C_Map.GetMapInfo(zone).name
    steps[index] = {
        -- Zero cannot match a completed quest. Never tie these
        -- stops to a rare's one-time quest flag: this tour can be replayed.
        Waypoint = 0,
        Coord = { x = x, y = y },
        Zone = zone,
        Range = 10,
        NonSkippableWaypoint = true,
        SingleWaypointDisplayDistance = true,
        Note = string.format("%s - %s (%.1f, %.1f)", name, zoneName, mapX, mapY),
        ExtraLineText = "Kill this rare if present. The arrow advances on arrival, not on a kill. Use Next Step if the rare is absent; do not wait for a respawn.",
        _index = index,
    }
end
steps[#steps + 1] = { RouteCompleted = true, _index = #steps + 1 }

APR.RouteQuestStepList["21-Rare-World-Tour"] = {
    label = "Rare World Tour",
    expansion = APR.EXPANSIONS.Custom,
    category = APR.CATEGORIES.Leveling,
    mapID = 21,
    conditions = {},
    nextRoute = {},
    steps = steps,
}
