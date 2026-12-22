if not Nexus.routesAvailable then return end
local _, addon = (...), Nexus.parts.routes

local key = "2393-Faiths-Profession-Knowledge"
local stateKey = key .. "-Plan"
local version = 1
local HBD = LibStub("HereBeDragons-2.0")
local maps = {2393,2395,2437,2536,2413,2576,2405,2444,2512,2541}
local parent = {[2536] = 2437, [2444] = 2405, [2576] = 2413}
local zoneNames = {[2393] = "Silvermoon", [2395] = "Eversong Woods", [2437] = "Zul'Aman",
    [2536] = "Atal'Aman", [2413] = "Harandar", [2405] = "Voidstorm", [2444] = "Slayer's Rise", [2512] = "The Coiled Isle"}
local trainer = {Alchemy={46.9,51.9}, Blacksmithing={43.5,52.9}, Enchanting={47.9,53.7},
    Engineering={43.6,54.0}, Herbalism={47.6,52.4}, Inscription={46.7,51.6},
    Jewelcrafting={48.1,54.9}, Leatherworking={43.3,55.8}, Mining={43.5,52.9},
    Skinning={43.3,55.8}, Tailoring={48.1,54.2}}

local route = {label = "Profession Knowledge", expansion = APR.EXPANSIONS.Custom,
    category = APR.CATEGORIES.Leveling, mapID = 2393, conditions = {Level = 90},
    nextRoute = {}, steps = {{Note = "Loading Profession Knowledge. Wait for character and map data to become available.", Zone = maps, _index = 1}}}
APR.RouteQuestStepList[key] = route
addon.knowledgeRouteKey = key

local function point(map, x, y)
    local wx, wy, instance = HBD:GetWorldCoordinatesFromZone(x / 100, y / 100, map)
    if not wx or not wy then return nil end
    return {x = wx, y = wy, instance = instance}
end

local function distance(a, b)
    if not a or not b or a.instance ~= b.instance then return 0 end
    return math.sqrt((a.x - b.x)^2 + (a.y - b.y)^2)
end

-- Both professions share one physical sweep. Nearest-neighbour seeds followed by
-- open-path 2-opt include the entry and exit; percentages on child maps are never
-- compared with percentages on their parent. This is a travel heuristic, not a TSP proof.
local function orderStops(stops, entry, exit)
    local best, bestCost
    local function cost(path)
        local total, previous = 0, entry
        for _, stop in ipairs(path) do
            total = total + distance(previous, stop.point)
            previous = stop.point
        end
        return total + distance(previous, exit)
    end
    for seed = 1, #stops do
        local path, used = {stops[seed]}, {[seed] = true}
        while #path < #stops do
            local nextIndex, nextDistance
            for index, stop in ipairs(stops) do
                if not used[index] then
                    local d = distance(path[#path].point, stop.point)
                    if not nextDistance or d < nextDistance then nextIndex, nextDistance = index, d end
                end
            end
            used[nextIndex] = true
            path[#path + 1] = stops[nextIndex]
        end
        local improved = true
        while improved do
            improved = false
            for first = 1, #path - 1 do
                for last = first + 1, #path do
                    local before, after = entry, exit
                    if first > 1 then before = path[first - 1].point end
                    if last < #path then after = path[last + 1].point end
                    local old = distance(before, path[first].point) + distance(path[last].point, after)
                    local new = distance(before, path[last].point) + distance(path[first].point, after)
                    if new + 0.01 < old then
                        local left, right = first, last
                        while left < right do path[left], path[right] = path[right], path[left]; left = left + 1; right = right - 1 end
                        improved = true
                    end
                end
            end
        end
        local candidateCost = cost(path)
        if not bestCost or candidateCost < bestCost then best, bestCost = path, candidateCost end
    end
    return best or {}
end
addon.OrderKnowledgeStops = orderStops

local function learnedProfessions()
    local skills, learned, names = {}, {}, {}
    if GetProfessions and GetProfessionInfo then
        local first, second = GetProfessions()
        for _, index in pairs({first, second}) do
            local _, _, _, _, _, _, skill = GetProfessionInfo(index)
            if skill then skills[skill] = true end
        end
    end
    for _, profession in ipairs(addon.knowledgeProfessions) do
        if skills[profession.skill] or APR:IsSpellKnown(profession.spell) then
            learned[#learned + 1] = profession
            names[#names + 1] = profession.name
        end
    end
    return learned, table.concat(names, ", ")
end

local function eligible(vendor)
    if not vendor.faction then return true end
    local data = C_MajorFactions and C_MajorFactions.GetMajorFactionData(vendor.faction)
    return data and data.renownLevel and data.renownLevel >= vendor.renown
end

local function vendorBooksComplete(step)
    local vendorID = step and step.KnowledgeID and step.KnowledgeID:match("^vendor:(.+)$")
    if not vendorID or not step.KnowledgeProfessions or #step.KnowledgeProfessions == 0 then return false end
    local vendor
    for _, candidate in ipairs(addon.knowledgeVendors) do
        if candidate.id == vendorID then vendor = candidate; break end
    end
    if not vendor then return false end
    for _, profession in ipairs(step.KnowledgeProfessions) do
        local name = vendorID == "coiled" and ("Demystifyin': " .. profession) or
            vendor.professions and vendor.professions[profession]
        local book = name and addon.knowledgeBooks[name]
        if not book or (not C_QuestLog.IsQuestFlaggedCompleted(book.questID) and
            C_Item.GetItemCount(book.itemID) == 0) then return false end
    end
    return true
end

local function build(learned, professionSignature)
    if #learned == 0 then
        return {{RouteCompleted = true, KnowledgeID = "complete", _index = 1}}, true
    end
    local groups, steps, missingCoordinates = {}, {}, false
    local function add(step)
        step._index = #steps + 1
        steps[#steps + 1] = step
    end
    local function locate(map, x, y)
        local result = point(map, x, y)
        if not result then missingCoordinates = true end
        return result
    end
    local function coord(p)
        return p and {x = p.x, y = p.y} or nil
    end
    local function group(stop)
        local zone = parent[stop.map] or stop.map
        groups[zone] = groups[zone] or {}
        groups[zone][#groups[zone] + 1] = stop
    end
    local function portal(id, source, x, y, destination, note)
        add({TakePortal = {mapID = destination}, Coord = coord(locate(source,x,y)),
            Zone = {source, destination, destination == 2413 and 2576 or destination == 2405 and 2444 or destination},
            Note = note, KnowledgeID = id})
    end
    local function returnSilvermoon(id, source, x, y)
        add({TakePortal = {mapID = 2393}, Zone = maps,
            Coord = source and coord(locate(source,x,y)) or nil,
            Note = "Return to Silvermoon. Use an available return portal, the Keys to the Arcantina toy (Personal Key to the Arcantina) followed by the Silvermoon portal inside the Arcantina, or a ready Hearthstone bound to Silvermoon. Otherwise fly back from Quel'Thalas.",
            KnowledgeID = id})
    end
    local function vendorStep(stop)
        local vendor = stop.vendor
        local requirement = vendor.renown and ("Requires " .. vendor.name .. " renown " .. vendor.renown .. ". ") or ""
        add({Coord = coord(stop.point), Zone = vendor.map, KnowledgeID = "vendor:" .. vendor.id,
            KnowledgeProfessions = stop.professions, KnowledgeZone = parent[vendor.map] or vendor.map,
            Note = zoneNames[vendor.map] .. " - " .. vendor.name .. ": " .. table.concat(stop.books, "; "),
            ExtraLineText = requirement .. "Buy these +10 Knowledge books if not already learned, then use them. This step advances when all listed books are in your bags or already completed. Check skill and currency requirements; use Next Step to skip unavailable books."})
    end
    for _, profession in ipairs(learned) do
        if not APR:IsSpellKnown(profession.spell) then
            local location = trainer[profession.name]
            add({LearnProfession = profession.spell, Coord = coord(locate(2393,location[1],location[2])), Zone = 2393,
                Note = "Learn Midnight " .. profession.name .. " from the profession trainer before collecting knowledge.",
                KnowledgeID = "train:" .. profession.name, KnowledgeProfessions = {profession.name}})
        end
        for _, treasure in ipairs(profession.treasures) do
            if not C_QuestLog.IsQuestFlaggedCompleted(treasure[5]) then
                group({map = treasure[1], point = locate(treasure[1],treasure[2],treasure[3]),
                    treasure = treasure, profession = profession})
            end
        end
    end
    for _, vendor in ipairs(addon.knowledgeVendors) do
        if eligible(vendor) then
            local books, professions = {}, {}
            for _, profession in ipairs(learned) do
                local book = vendor.id == "coiled" and ("Demystifyin': " .. profession.name) or
                    vendor.professions and vendor.professions[profession.name]
                if book then books[#books + 1] = book; professions[#professions + 1] = profession.name end
            end
            if #books > 0 then
                group({map = vendor.map, point = locate(vendor.map,vendor.x,vendor.y),
                    vendor = vendor, books = books, professions = professions})
            end
        end
    end
    local coiledPortal = C_QuestLog.IsQuestFlaggedCompleted(96466)
    local island = groups[2512] and groups[2512][1]
    if island and coiledPortal then
        groups[2393] = groups[2393] or {}
        groups[2393][#groups[2393] + 1] = {map = 2393, point = locate(2393,56.83,67.38), excursion = island}
        groups[2512] = nil
    end
    local entry = locate(2393,55.1,70.3)
    local hasOutdoors = groups[2395] or groups[2437] or groups[2512]
    local cityExit = hasOutdoors and locate(2395,50,35) or
        groups[2413] and locate(2393,36.8,68.4) or groups[2405] and locate(2393,35.3,65.5) or nil
    local sequence = {2393,2395,2437,2512,2413,2405}
    local currentZone = 2393
    for _, zone in ipairs(sequence) do
        if groups[zone] then
            local exit
            if zone == 2393 then exit = cityExit
            elseif zone == 2395 and groups[2437] then exit = locate(2437,31.62,26.14)
            elseif zone == 2437 and groups[2512] then exit = locate(2512,58.8,46.0)
            elseif zone == 2413 and groups[2405] then
                exit = {x = -434.4, y = -285.5, instance = (locate(2413,51.01,50.84) or {}).instance}
            end
            if zone == 2413 then
                if currentZone ~= 2393 then returnSilvermoon("return:harandar") end
                portal("portal:harandar",2393,36.8,68.4,2413,"Take the rootway to Harandar. If locked, unlock it through the Harandar campaign first.")
                entry = {x = -444.9, y = -266.8, instance = (locate(2413,51.01,50.84) or {}).instance}
            elseif zone == 2405 then
                if currentZone == 2413 then
                    -- Recorded APR coordinates for the direct portal in The Den.
                    add({TakePortal = {mapID = 2405}, Coord = {x = -434.4, y = -285.5},
                        Zone = {2413,2576,2405,2444}, KnowledgeID = "portal:voidstorm-den",
                        Note = "Take The Den's direct portal to Voidstorm, beside the Silvermoon return portal."})
                else
                    if currentZone ~= 2393 then returnSilvermoon("return:voidstorm") end
                    portal("portal:voidstorm",2393,35.3,65.5,2405,"Take the portal to Voidstorm. If locked, unlock it through the Voidstorm campaign first.")
                end
                entry = {x = -448.9, y = 895.8, instance = (locate(2405,52.57,72.90) or {}).instance}
            elseif zone == 2512 then
                add({TakePortal = {mapID = 2512}, Zone = maps, KnowledgeID = "travel:coiled",
                    Note = "Fly to The Coiled Isle from Zul'Aman and continue to Jan'sari. The Silvermoon portal unlock is not confirmed for this character. Use an available island shortcut if you have one. Island access requires the Curse of Ula'tek introduction."})
                entry = locate(2512,58.2,48.6)
            end
            local ordered = orderStops(groups[zone],entry,exit)
            for _, stop in ipairs(ordered) do
                if stop.excursion then
                    portal("portal:coiled",2393,56.83,67.38,2512,"Take Astalor's Sanctum portal to The Coiled Isle for your profession books.")
                    vendorStep(stop.excursion)
                    returnSilvermoon("return:coiled",2512,58.2,48.6)
                elseif stop.vendor then vendorStep(stop)
                else
                    local t, p = stop.treasure, stop.profession
                    add({Treasure = {questID = t[5], itemID = t[6]}, Coord = coord(stop.point), Zone = t[1], Range = 0.5,
                        Note = string.format("%s - %s: %s (%.2f, %.2f)",zoneNames[t[1]],p.name,t[4],t[2],t[3]),
                        ExtraLineText = "Loot the treasure and use the item for +3 Knowledge. If campaign phasing prevents access, finish the local campaign or use Next Step to skip it.",
                        KnowledgeID = "treasure:" .. t[5], KnowledgeProfessions = {p.name}, KnowledgeZone = zone})
                end
            end
            if #ordered > 0 then entry = ordered[#ordered].point end
            currentZone = zone
        end
    end
    add({RouteCompleted = true, KnowledgeID = "complete"})
    for index, step in ipairs(steps) do step._index = index end
    return steps, not missingCoordinates
end

-- Persist the actual itinerary, not just its counter. Looting, renown changes and
-- /reload must not reorder earlier stops and move a saved counter to another item.
-- Reset Route explicitly starts a fresh plan with current completion/renown data.
local building = false
function addon.EnsureKnowledgePlan()
    if building then return end
    local saved = APRData and APR.PlayerID and APRData[APR.PlayerID]
    if not saved then return end
    building = true
    local learned, signature = learnedProfessions()
    local plan = saved[stateKey]
    if not plan or plan.version ~= version or plan.professions ~= signature then
        local steps, ready = build(learned,signature)
        if ready then
            plan = {version = version, professions = signature, steps = steps}
            saved[stateKey] = plan
            saved[key] = 1
            saved[key .. "-SkippedStep"] = 0
            saved[key .. "-TotalSteps"] = nil
            saved[key .. "-RawTotalSteps"] = #steps
            local signatures = APR.settings and APR.settings.profile and APR.settings.profile.routeSignatures
            if signatures then signatures[key] = nil end
        else
            -- Do not display the previous profession's itinerary while the new
            -- character's maps are still initializing.
            plan = nil
            route.steps = {{Note = "Loading Profession Knowledge. Wait for character and map data to become available.", Zone = maps, _index = 1}}
        end
    end
    if plan then
        -- Remove the retired introduction without resetting the saved itinerary.
        if plan.steps[1] and plan.steps[1].KnowledgeID == "start" then
            table.remove(plan.steps,1)
            for index, step in ipairs(plan.steps) do step._index = index end
            saved[key] = math.max(1,(saved[key] or 1) - 1)
            saved[key .. "-TotalSteps"] = nil
            saved[key .. "-RawTotalSteps"] = #plan.steps
            local signatures = APR.settings and APR.settings.profile and APR.settings.profile.routeSignatures
            if signatures then signatures[key] = nil end
        end
        route.steps = plan.steps
        for _, step in ipairs(route.steps) do
            if step.KnowledgeID and step.KnowledgeID:match("^return:") then
                step.Note = "Return to Silvermoon. Use an available return portal, the Keys to the Arcantina toy (Personal Key to the Arcantina) followed by the Silvermoon portal inside the Arcantina, or a ready Hearthstone bound to Silvermoon. Otherwise fly back from Quel'Thalas."
                local usable = PlayerHasToy and PlayerHasToy(253629) and C_Item.IsUsableItem(253629)
                step.Button = usable and {TAKE_PORTAL = 253629} or nil
            end
            if step.ExtraLineText then
                step.ExtraLineText = step.ExtraLineText:gsub(
                    "Click Next Step after purchasing, or to skip unavailable/already learned books%. Arrival does not complete this step%.",
                    "This step advances when all listed books are in your bags or already completed. Use Next Step to skip unavailable books.")
                step.ExtraLineText = step.ExtraLineText:gsub("Vendor steps require Next Step;",
                    "Vendor steps advance once all listed books are purchased or completed;")
            end
        end
    end
    building = false
end

local getRouteData = APR.GetRouteData
function APR:GetRouteData(routeKey)
    if routeKey == key then addon.EnsureKnowledgePlan() end
    return getRouteData(self,routeKey)
end
local getRouteSignature = APR.GetRouteSignature
if getRouteSignature then
    function APR:GetRouteSignature(routeKey)
        if routeKey == key then addon.EnsureKnowledgePlan() end
        return getRouteSignature(self,routeKey)
    end
end
local resetRoute = APR.ResetRoute
function APR:ResetRoute(routeKey)
    if routeKey == key then
        local saved = APRData and APR.PlayerID and APRData[APR.PlayerID]
        if saved then saved[stateKey] = nil end
        addon.EnsureKnowledgePlan()
    end
    return resetRoute(self,routeKey)
end

-- Resolve book metadata from stable vendor IDs so saved itineraries also gain
-- purchase completion without resetting their route counters or ordering.
local updateStep = APR.UpdateStep
function APR:UpdateStep(...)
    if self.ActiveRoute == key and self.settings.profile.enableAddon ~= false then
        addon.EnsureKnowledgePlan()
        local saved = APRData and APR.PlayerID and APRData[APR.PlayerID]
        local step = saved and route.steps[saved[key]]
        if vendorBooksComplete(step) then
            self:UpdateNextStep()
            return
        end
    end
    return updateStep(self,...)
end

local frame = CreateFrame("Frame")
-- Purchase and hidden quest events refresh the current step after bag/quest data
-- settles. APR handles treasure flags; the wrapper handles vendor books.
local treasureRefreshPending = false
local function refreshCompletedTreasure()
    if treasureRefreshPending or APR.ActiveRoute ~= key then return end
    treasureRefreshPending = true
    C_Timer.After(0.2,function()
        treasureRefreshPending = false
        if APR.ActiveRoute ~= key then return end
        local saved = APRData and APR.PlayerID and APRData[APR.PlayerID]
        local step = saved and route.steps[saved[key]]
        local questID = step and step.Treasure and step.Treasure.questID
        if (questID and C_QuestLog.IsQuestFlaggedCompleted(questID)) or vendorBooksComplete(step) then
            APR:UpdateStep()
        end
    end)
end
frame:RegisterEvent("QUEST_LOG_UPDATE")
frame:RegisterEvent("QUEST_TURNED_IN")
frame:RegisterEvent("LOOT_CLOSED")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:RegisterEvent("MERCHANT_UPDATE")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("SKILL_LINES_CHANGED")
frame:SetScript("OnEvent",function(_,event)
    if event == "QUEST_LOG_UPDATE" or event == "QUEST_TURNED_IN" or event == "LOOT_CLOSED" or
        event == "BAG_UPDATE_DELAYED" or event == "MERCHANT_UPDATE" then
        refreshCompletedTreasure()
        return
    end
    C_Timer.After(0,function()
        addon.EnsureKnowledgePlan()
        if APR.ActiveRoute == key then APR:UpdateStep() end
    end)
end)
addon.EnsureKnowledgePlan()
