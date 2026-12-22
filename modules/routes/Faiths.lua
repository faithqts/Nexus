if not Nexus.routesAvailable then return end
local _, addon = (...), Nexus.parts.routes

addon.sections = {}
addon.order = {}
addon.legacy = {}
addon.legacyCount = 0
addon.sectionRemap = {}

-- Keep the recorded template intact for migration, but omit manual travel
-- acknowledgements from the playable sections. Useful guidance accompanies
-- the next quest action instead.
local removableNotes = {
    ["Fly to Marshal McBride"] = "",
    ["Northshire is finished."] = "",
    ["Duskwood is finished."] = "Skip Mor'ladim (26795); abandon it if already accepted.",
    ["Travel to the Valley of Kings."] = "Travel to the Valley of Kings. Complete all six Stolen Explorers' League Documents.",
    ["Loch Modan is finished."] = "Complete Slabchisel's Survey only.",
    ["Begin Warlords of Draenor"] = "",
    ["Set up your garrison"] = "Finish Starfall Outpost through Cleaning Up Gul'var, then leave that chain.",
    ["Fly into Talador"] = "Skip Fort Wrynn and Zangarra.",
    ["Continue to Gorgrond."] = "Choose the Sparring Ring at Highpass.",
}

local function cleanSteps(key, route)
    local result, mapping, pending = {}, {}, {}
    for index, step in ipairs(route.steps) do
        mapping[index] = #result + 1
        local remove = key == "48-Faiths-LochModan" and step.UseHS == 0
        for prefix, guidance in pairs(removableNotes) do
            if step.Note and step.Note:sub(1, #prefix) == prefix then
                remove = true
                if guidance ~= "" then pending[#pending + 1] = guidance end
                break
            end
        end
        if not remove then
            if #pending > 0 then
                step.ExtraLineTextFaiths = table.concat(pending, " ")
                pending = {}
            end
            result[#result + 1] = step
        end
    end
    mapping[#route.steps + 1] = #result + 1
    route.steps = result
    return mapping
end

function addon.RegisterSection(key, route, early)
    route.expansion = APR.EXPANSIONS.Custom
    route.category = APR.CATEGORIES.Leveling
    addon.PrepareNorthshire(route)
    local oldCount = #route.steps
    local mapping = cleanSteps(key, route)
    addon.sectionRemap[key] = mapping
    for index = 1, oldCount do
        addon.legacyCount = addon.legacyCount + 1
        addon.legacy[addon.legacyCount] = { key = key, step = mapping[index] }
    end
    for index, step in ipairs(route.steps) do
        step._index = index
        if step.Done then
            for _, quest in ipairs(step.Done) do
                if quest == 37112 then
                    local x, y = LibStub("HereBeDragons-2.0"):GetWorldCoordinatesFromZone(0.438, 0.658, 37)
                    assert(x and y, "APR-Faiths: cannot locate Innkeeper Farley")
                    step.Coord = { x = x, y = y }
                end
            end
        end
        if step.Zone == 539 then step.Zone = { 539, 582 } end
        step.ExtraLineTextProgress = nil
        step.ProgressZoneName = nil
    end
    route.steps[#route.steps + 1] = { RouteCompleted = true, _index = #route.steps + 1 }
    addon.sections[key] = { route = route, early = early }
    addon.order[#addon.order + 1] = key
    APR.RouteQuestStepList[key] = route
end
