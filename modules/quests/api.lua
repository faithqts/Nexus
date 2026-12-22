local _, ns = (...), Nexus.parts.quests

local api = {}
ns.api = api

-- Never inspect inaccessible API values. A missing public value stays pending.
local function public(value)
    if issecretvalue(value) then
        return nil
    end
    return value
end
ns.public = public

local function number(value)
    value = public(value)
    if type(value) == "number" then
        return value
    end
end

local function text(value)
    value = public(value)
    if type(value) == "string" and value ~= "" then
        return value
    end
end

local function zoneInfo(mapID)
    mapID = number(mapID)
    local visited = {}
    while mapID and mapID > 0 and not visited[mapID] do
        visited[mapID] = true
        local info = public(C_Map.GetMapInfo(mapID))
        if not info then
            return nil
        end
        if public(info.mapType) == Enum.UIMapType.Zone then
            local name = text(info.name)
            if name then
                return { id = mapID, name = ns.shortNames[mapID] or name }
            end
            return nil
        end
        mapID = number(info.parentMapID)
    end
end

function api.isAvailable()
    return type(HaveQuestData) == "function"
        and type(HaveQuestRewardData) == "function"
        and type(GetQuestLogRewardMoney) == "function"
        and type(C_QuestLog.RequestLoadQuestByID) == "function"
end

function api.getZones()
    local zones, ready = {}, true
    for _, mapID in ipairs(ns.zoneIDs) do
        local info = public(C_Map.GetMapInfo(mapID))
        local name = info and text(info.name)
        if name then
            zones[#zones + 1] = { id = mapID, name = ns.shortNames[mapID] or name }
        else
            ready = false
        end
    end
    return zones, ready
end

function api.getQuests(zoneID)
    api.questMapIDs = api.questMapIDs or {}
    local quests, seen = {}, {}
    local mapIDs = { zoneID }
    for alias, target in pairs(ns.mapAliases) do
        if target == zoneID then mapIDs[#mapIDs + 1] = alias end
    end
    -- Include nested zone maps (for example, quests on a zone's island/subzone).
    for _, child in ipairs(public(C_Map.GetMapChildrenInfo(zoneID, nil, true)) or {}) do
        local mapID = number(child.mapID)
        local mapType = public(child.mapType)
        if mapID and (mapType == Enum.UIMapType.Zone or mapType == Enum.UIMapType.Micro) then
            mapIDs[#mapIDs + 1] = mapID
        end
    end
    local missing = false
    for _, mapID in ipairs(mapIDs) do
        local rawTasks = C_TaskQuest.GetQuestsOnMap(mapID)
        local tasks = public(rawTasks)
        -- A public nil is a valid no-task map result, including empty submaps.
        -- Restricted data remains unresolved rather than becoming an empty zone.
        if issecretvalue(rawTasks) then
            missing = true
        end
        for _, task in ipairs(tasks or {}) do
            local questID = number(task.questID)
            local questMapID = number(task.mapID)
            if questID and questMapID and questMapID > 0 then
                api.questMapIDs[questID] = questMapID
            end
            if questID and not seen[questID] then
                seen[questID] = true
                quests[#quests + 1] = questID
            elseif not questID then
                missing = true
            end
        end
    end
    return quests, missing
end

function api.setZones(zones)
    api.zones = zones
    api.questMapIDs = {}
end

function api.getQuestZone(questID)
    local mapID = number(C_TaskQuest.GetQuestZoneID(questID))
    if not mapID or mapID <= 0 then
        mapID = api.questMapIDs and api.questMapIDs[questID]
    end
    local originalMapID = mapID
    -- Normalize nested maps into their configured Midnight zone group.
    local visited = {}
    while mapID and mapID > 0 and not visited[mapID] do
        mapID = ns.mapAliases[mapID] or mapID
        if api.zones and api.zones[mapID] then
            return api.zones[mapID]
        end
        -- An explicitly configured non-Prey map must not inherit a Prey
        -- parent merely because its UI map is nested beneath that zone.
        for _, configuredID in ipairs(ns.worldZoneIDs) do
            if mapID == configuredID then
                return { id = mapID }
            end
        end
        visited[mapID] = true
        local info = public(C_Map.GetMapInfo(mapID))
        mapID = info and number(info.parentMapID)
    end
    return zoneInfo(originalMapID)
end

function api.isEligible(questID)
    if public(HaveQuestData(questID)) ~= true then
        return nil
    end
    local worldQuest = public(C_QuestLog.IsWorldQuest(questID))
    local completed = public(C_QuestLog.IsQuestFlaggedCompleted(questID))
    local active = public(C_TaskQuest.IsActive(questID))
    if worldQuest == false or completed == true or active == false then
        return false
    end
    if worldQuest == nil or completed == nil or active == nil then
        return nil
    end
    return true
end

function api.getQuestName(questID)
    if public(HaveQuestData(questID)) ~= true then
        return nil
    end
    return text(C_TaskQuest.GetQuestInfoByQuestID(questID))
end

function api.getRewards(questID)
    if public(HaveQuestRewardData(questID)) ~= true then
        return nil
    end
    -- Only direct money is needed for inclusion and totals. Other reward data
    -- can be missing or restricted without making this quest unresolved.
    return {
        money = number(GetQuestLogRewardMoney(questID)),
    }
end

function api.getTimeLeft(questID)
    return number(C_TaskQuest.GetQuestTimeLeftSeconds(questID))
end

function api.requestData(questID)
    if api.onRequestData then
        api.onRequestData(questID)
    end
end

function api.preloadData(questID)
    if public(HaveQuestData(questID)) ~= true then
        C_QuestLog.RequestLoadQuestByID(questID)
    end
    C_TaskQuest.RequestPreloadRewardData(questID)
end
