if not Nexus.routesAvailable then return end
local _, addon = (...), Nexus.parts.routes

local HBD = LibStub("HereBeDragons-2.0")
local version = 1
local routes, keys = {}, {}
local regionIDs = {"EasternKingdoms", "Kalimdor", "Outland", "Northrend", "Pandaria", "DragonIsles", "KhazAlgar", "Midnight"}
local allKey = "23-Faiths-HallowsEnd-All"
local collectionText = "Collect the candy bucket and complete its quest. Arrival alone does not advance this step. Collection requires Hallow's End. Use Next Step if access is unavailable."
local access = {
    [17] = "If the bucket is missing in the current Blasted Lands phase, use Zidormi to visit the earlier version.",
    [18] = "If needed, use Zidormi to visit Tirisfal before the Battle for Lordaeron.",
    [90] = "Visit the earlier Undercity phase using Zidormi in Tirisfal if needed.",
    [57] = "Use the earlier Teldrassil phase; speak to Zidormi in Darkshore if needed.",
    [62] = "Use Zidormi's earlier Darkshore phase if needed.",
    [89] = "Use the earlier Darnassus phase via Darkshore if needed.",
    [81] = "Use Zidormi's earlier Silithus phase for Cenarion Hold if needed.",
    [249] = "Use the earlier Uldum phase if the assault phase hides the bucket.",
    [390] = "Use the earlier Vale phase if the assault phase hides the bucket.",
    [125] = "This is Northrend Dalaran, not Broken Isles Dalaran.",
    [126] = "Enter the Underbelly beneath Northrend Dalaran.",
    [201] = "Travel to Vashj'ir and use its underwater connections between subzones.",
    [204] = "Travel through Vashj'ir's underwater connections to Abyssal Depths.",
    [205] = "Travel through Vashj'ir's underwater connections to Shimmering Expanse.",
    [207] = "Reach Deepholm through an available portal to the Temple of Earth.",
    [2151] = "Reach the Forbidden Reach from the Dragon Isles.",
    [2133] = "Enter Zaralek Cavern through an available cavern entrance.",
    [2216] = "Enter the City of Threads and continue into the indicated district.",
    [2541] = "Enter the Arcantina using your unlocked access, such as the Personal Key to the Arcantina.",
    [2413] = "Use an unlocked Harandar connection; campaign progress may be required.",
    [2576] = "Enter The Den in Harandar.",
    [2405] = "Use an unlocked Voidstorm connection, including The Den's portal when available.",
    [2444] = "Continue into Slayer's Rise in Voidstorm; use your faction's bucket.",
}

local function reaction(rep)
    local data = rep and C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(rep)
    return data and data.reaction
end

local function allowed(rep)
    local standing = reaction(rep)
    -- Match Mapzeroth: an unknown standing is not proof of hostility.
    return not standing or standing >= 4
end

local function faction()
    return UnitFactionGroup and UnitFactionGroup("player") or APR.Faction
end

local function distance(a, b)
    return math.sqrt((a.x-b.x)^2 + (a.y-b.y)^2)
end

-- Only compare coordinates in the same world instance. Source indexes break ties.
local function order(stops)
    local best, bestCost
    for seed = 1, #stops do
        local path, used = {stops[seed]}, {[seed] = true}
        while #path < #stops do
            local nextIndex, nearest
            for i, stop in ipairs(stops) do
                if not used[i] then
                    local d = distance(path[#path], stop)
                    if not nearest or d < nearest then nextIndex, nearest = i, d end
                end
            end
            used[nextIndex] = true
            path[#path+1] = stops[nextIndex]
        end
        local improved = true
        while improved do
            improved = false
            for first = 1, #path-1 do
                for last = first+1, #path do
                    local old, new = 0, 0
                    if first > 1 then
                        old = old + distance(path[first-1],path[first])
                        new = new + distance(path[first-1],path[last])
                    end
                    if last < #path then
                        old = old + distance(path[last],path[last+1])
                        new = new + distance(path[first],path[last+1])
                    end
                    if new + 0.01 < old then
                        local left, right = first, last
                        while left < right do
                            path[left],path[right] = path[right],path[left]
                            left,right = left+1,right-1
                        end
                        improved = true
                    end
                end
            end
        end
        local cost = 0
        for i = 2, #path do cost = cost + distance(path[i-1],path[i]) end
        if not bestCost or cost < bestCost then best,bestCost = path,cost end
    end
    return best or {}
end
addon.OrderHallowsStops = order

local function buildRegion(region, own)
    local groups, byInstance = {}, {}
    for sourceIndex, stop in ipairs(region.stops) do
        if (stop.faction == "neutral" or stop.faction == own:lower()) and allowed(stop.rep)
            and not C_QuestLog.IsQuestFlaggedCompleted(stop.quest) then
            local x,y,instance = HBD:GetWorldCoordinatesFromZone(stop.x/100,stop.y/100,stop.map)
            if not x or not y or not instance then return nil end
            if not byInstance[instance] then
                byInstance[instance] = {}
                groups[#groups+1] = byInstance[instance]
            end
            local group = byInstance[instance]
            group[#group+1] = {x=x,y=y,stop=stop,id=sourceIndex}
        end
    end
    local steps, previousMap = {}, nil
    for groupIndex, group in ipairs(groups) do
        for _, point in ipairs(order(group)) do
            local stop = point.stop
            local mapInfo = C_Map.GetMapInfo(stop.map)
            local zoneName = mapInfo and mapInfo.name or ("Map " .. stop.map)
            local guidance = collectionText
            if previousMap ~= stop.map then
                guidance = "Travel to " .. zoneName .. ". " .. (access[stop.map] or "") .. " " .. guidance
            end
            if #steps == 0 then guidance = "Begin " .. region.name .. ". " .. guidance end
            if stop.rep then
                guidance = guidance .. " Requires at least Neutral with " .. (stop.rep == 932 and "The Aldor" or "The Scryers") .. ". Alternative inns share this collection quest."
            end
            steps[#steps+1] = {Treasure={questID=stop.quest}, Coord={x=point.x,y=point.y},
                Zone=stop.map, Range=0.5,
                Note=string.format("Candy Bucket - %s: %s (%.2f, %.2f)",zoneName,stop.name,stop.x,stop.y),
                ExtraLineText=guidance, HallowsID=region.name .. ":" .. point.id,
                HallowsRep=stop.rep, HallowsRegion=region.name, HallowsGroup=groupIndex}
            previousMap = stop.map
        end
    end
    return steps
end

local function register(key, label, first, last)
    local map, maps, seen = addon.hallowsRegions[first].stops[1].map, {}, {}
    for i = first,last do
        for _, stop in ipairs(addon.hallowsRegions[i].stops) do
            if not seen[stop.map] then maps[#maps+1],seen[stop.map] = stop.map,true end
        end
    end
    local route = {label="Hallow's End - " .. label, expansion=APR.EXPANSIONS.Custom,
        category=APR.CATEGORIES.Leveling, mapID=map, conditions={}, nextRoute={},
        steps={{Note="Loading Hallow's End bucket locations. Wait for character and map data.",Zone=maps,_index=1}}}
    routes[key] = {route=route,first=first,last=last,loading=route.steps}
    keys[#keys+1] = key
    APR.RouteQuestStepList[key] = route
end
for i, region in ipairs(addon.hallowsRegions) do
    register(region.stops[1].map .. "-Faiths-HallowsEnd-" .. regionIDs[i],region.name,i,i)
end
register(allKey,"All-in-One",1,#addon.hallowsRegions)
addon.hallowsRouteKeys = keys

local building = false
function addon.EnsureHallowsPlan(key)
    local entry = routes[key]
    local saved = APRData and APR.PlayerID and APRData[APR.PlayerID]
    local own = faction()
    if building or not entry or not saved or not own then return end
    building = true
    local stateKey = key .. "-Plan"
    local plan = saved[stateKey]
    if not plan or plan.version ~= version or plan.faction ~= own then
        local steps, ready = {}, true
        for i = entry.first,entry.last do
            local regionSteps = buildRegion(addon.hallowsRegions[i],own)
            if not regionSteps then ready = false; break end
            for _, step in ipairs(regionSteps) do steps[#steps+1] = step end
        end
        if ready then
            steps[#steps+1] = {RouteCompleted=true,HallowsID="complete"}
            for i, step in ipairs(steps) do step._index = i end
            plan = {version=version,faction=own,steps=steps}
            saved[stateKey] = plan
            saved[key],saved[key .. "-SkippedStep"] = 1,0
            saved[key .. "-TotalSteps"],saved[key .. "-RawTotalSteps"] = nil,#steps
            local signatures = APR.settings and APR.settings.profile and APR.settings.profile.routeSignatures
            if signatures then signatures[key] = nil end
            if APR.InvalidateEffectiveRouteStepsCache then APR:InvalidateEffectiveRouteStepsCache(key) end
        else
            plan = nil
            entry.route.steps = entry.loading
            if APR.InvalidateEffectiveRouteStepsCache then APR:InvalidateEffectiveRouteStepsCache(key) end
        end
    end
    if plan then entry.route.steps = plan.steps end
    building = false
end

local getRouteData = APR.GetRouteData
function APR:GetRouteData(key)
    if routes[key] then addon.EnsureHallowsPlan(key) end
    return getRouteData(self,key)
end
local getSignature = APR.GetRouteSignature
if getSignature then
    function APR:GetRouteSignature(key)
        if routes[key] then addon.EnsureHallowsPlan(key) end
        return getSignature(self,key)
    end
end
local resetRoute = APR.ResetRoute
function APR:ResetRoute(key)
    if routes[key] then
        local saved = APRData and APR.PlayerID and APRData[APR.PlayerID]
        if saved then saved[key .. "-Plan"] = nil end
        addon.EnsureHallowsPlan(key)
    end
    return resetRoute(self,key)
end

local updateStep = APR.UpdateStep
function APR:UpdateStep(...)
    local entry = routes[self.ActiveRoute]
    if entry and self.settings.profile.enableAddon ~= false then
        addon.EnsureHallowsPlan(self.ActiveRoute)
        local saved = APRData and APRData[self.PlayerID]
        local step = saved and entry.route.steps[saved[self.ActiveRoute]]
        -- Reputation changes must not reorder a saved plan, but inaccessible
        -- alternatives should stop blocking it immediately.
        if step and step.HallowsRep and not allowed(step.HallowsRep) then
            self:UpdateNextStep()
            return
        end
    end
    return updateStep(self,...)
end

local frame, pending = CreateFrame("Frame"), false
for _, event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","QUEST_LOG_UPDATE","QUEST_TURNED_IN","LOOT_CLOSED","UPDATE_FACTION"}) do
    frame:RegisterEvent(event)
end
frame:SetScript("OnEvent",function()
    if pending or not routes[APR.ActiveRoute] then return end
    pending = true
    C_Timer.After(0.2,function()
        pending = false
        if routes[APR.ActiveRoute] and APR.settings.profile.enableAddon ~= false then APR:UpdateStep() end
    end)
end)
