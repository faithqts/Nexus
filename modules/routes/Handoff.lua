if not Nexus.routesAvailable then return end
local _, addon = (...), Nexus.parts.routes

local key = "84-Faiths-NearbyTurnins"
local draenor = "577-Faiths-DraenorIntro"
local storage = "APR-Faiths-NearbyTurnins"
local route = {
    label = "Faiths - Nearby completed quests",
    expansion = APR.EXPANSIONS.Custom, category = APR.CATEGORIES.Leveling,
    mapID = 84, conditions = { Faction = "Alliance" },
    hiddenFromSelection = true, notSkippable = true,
    nextRoute = { draenor }, steps = { { RouteCompleted = true, _index = 1 } },
}
APR.RouteQuestStepList[key] = route
addon.sections[key] = { route = route, early = false }

function addon.RestoreHandoff()
    local saved = APRData and APRData[APR.PlayerID]
    if saved and saved[storage] then route.steps = saved[storage] end
end

function addon.NearbyTurnins()
    if not C_QuestLog or not UnitPosition then return {} end
    local map = C_Map.GetBestMapForUnit("player")
    local y, x = UnitPosition("player") -- APR's recorded coordinates use this order.
    if not map or not x or not y then return {} end
    local candidates, seen = {}, {}
    for _, sectionKey in ipairs(addon.order) do
        local section = addon.sections[sectionKey]
        if section.early then
            for _, step in ipairs(section.route.steps) do
                local coord = step.Coord
                if step.Done and step.Zone == map and coord then
                    local distance = (coord.x - x)^2 + (coord.y - y)^2
                    if distance <= 250^2 then
                        local quests = {}
                        for _, id in ipairs(step.DoneDB or step.Done) do
                            if not seen[id] and C_QuestLog.IsOnQuest(id)
                                and C_QuestLog.IsComplete(id)
                                and not C_QuestLog.IsQuestFlaggedCompleted(id) then
                                quests[#quests + 1] = id
                                seen[id] = true
                            end
                        end
                        if #quests > 0 then
                            candidates[#candidates + 1] = { distance = distance,
                                step = { Done = quests, Zone = map,
                                    Coord = { x = coord.x, y = coord.y }, SkipForLvl = 80,
                                    ExtraLineText = "Turn in this nearby completed quest before Draenor. Skip this step if you prefer to leave now." } }
                        end
                    end
                end
            end
        end
    end
    table.sort(candidates, function(a, b) return a.distance < b.distance end)
    local steps = {}
    for index, candidate in ipairs(candidates) do
        candidate.step._index = index
        steps[index] = candidate.step
    end
    return steps
end

function addon.OfferHandoff(completedKey, nextKey, choose)
    local section = addon.sections[completedKey]
    local level = UnitLevel("player")
    if not section or not section.early or level < 61 or level >= 80 or nextKey ~= draenor then
        return false
    end
    if addon.handoffPending then return true end
    local steps = addon.NearbyTurnins()
    if #steps == 0 then return false end
    addon.handoffPending = true
    local resolved = false
    local function finish(selected)
        if resolved then return end
        resolved = true
        addon.handoffPending = false
        if selected == key then
            steps[#steps + 1] = { RouteCompleted = true, _index = #steps + 1 }
            route.steps = steps
            local saved = APRData[APR.PlayerID]
            saved[storage] = steps
            saved[key] = 1
            saved[key .. "-SkippedStep"] = 0
            if APR.InvalidateEffectiveRouteStepsCache then APR:InvalidateEffectiveRouteStepsCache(key) end
        end
        choose(selected)
    end
    APR.questionDialog:CreateRouteTriggerPopup(
        "Before Draenor: nearby completed quests (within 250 yards)",
        { { key = key, label = "Turn in nearby completed quests first" },
          { key = draenor, label = "Continue directly to Draenor" } },
        function(selected) finish(selected.key) end,
        function() finish(draenor) end, nil)
    return true
end

addon.RestoreHandoff()
