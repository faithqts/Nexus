if not Nexus.routesAvailable then return end
local _, addon = (...), Nexus.parts.routes

-- Human starters use class-specific quests. Visitors from other Alliance races
-- use the shared 29078-29082 versions instead of the class-variant DB lists.
local visitorQuests = {
    [28766] = 29078, -- Beating Them Back!
    [28774] = 29079, -- Lions for Lambs
    [28789] = 29080, -- Join the Battle!
    [28797] = 29081, -- They Sent Assassins
    [28813] = 29082, -- Fear No Evil
}

function addon.PrepareNorthshire(route)
    local _, race = UnitRace("player")
    if race == "Human" then return end

    local steps = {}
    for _, step in ipairs(route.steps) do
        local omit = false
        if step.ProgressZoneName == "Northshire Valley" then
            for _, field in ipairs({ "PickUp", "Done" }) do
                for index, questID in ipairs(step[field] or {}) do
                    -- The visitor sequence returns directly to the invasion
                    -- quests, without The Rear Is Clear's starter breadcrumb.
                    if questID == 28823 then omit = true end
                    if visitorQuests[questID] then
                        step[field][index] = visitorQuests[questID]
                        step[field .. "DB"] = nil
                    end
                end
            end
            for _, field in ipairs({ "Qpart", "Fillers" }) do
                if step[field] then
                    local objectives = {}
                    for questID, parts in pairs(step[field]) do
                        objectives[visitorQuests[questID] or questID] = parts
                    end
                    step[field] = objectives
                end
            end
            step.QpartDB = nil
        end
        if not omit then
            step._index = #steps + 1
            steps[#steps + 1] = step
        end
    end
    route.steps = steps
end
