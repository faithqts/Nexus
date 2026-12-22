local _, ns = (...), Nexus.parts.quests

local core = {}
ns.core = core

-- Map identities, not translated names, determine the preferred group order.
ns.zoneIDs = { 2395, 2437, 2413, 2405, 2512 }
ns.preyZoneIDs = ns.zoneIDs
ns.worldZoneIDs = { 2395, 2437, 2413, 2405, 2512, 2393, 2424, 2576, 2536, 2541, 2599, 2600 }
ns.mapAliases = { [2444] = 2405 }
ns.shortNames = { [2512] = "Coiled Isle" }
local zoneOrder = {}
for index, id in ipairs(ns.worldZoneIDs) do
    zoneOrder[id] = index
end

local function alphabetical(left, right)
    local leftName, rightName = string.lower(left.name), string.lower(right.name)
    if leftName == rightName then
        return left.id < right.id
    end
    return leftName < rightName
end

function core.isGoldReward(rewards)
    if not rewards or rewards.money == nil then
        return nil
    end
    -- Direct money qualifies even when the map's primary reward is an item or currency.
    return rewards.money > 0
end

function core.isLoadingPending(result)
    if result.loadingPending ~= nil then return result.loadingPending end
    return result.pending
end

function core.collect(api)
    local result = { groups = {}, pending = false, loadingPending = false, questCount = 0, zoneCount = 0, totalMoney = 0,
        pendingReasons = {}, zones = {}, zonePending = {} }
    local currentZoneID
    local function pending(reason, blocksZone)
        result.pending = true
        if blocksZone ~= false then result.loadingPending = true end
        if currentZoneID and blocksZone ~= false then result.zonePending[currentZoneID] = true end
        result.pendingReasons[reason] = (result.pendingReasons[reason] or 0) + 1
    end
    if not api.isAvailable() then
        result.unavailable = true
        return result
    end

    local availableZones, ready = api.getZones()
    if not availableZones or not ready then
        pending("zoneNames")
    end
    local zones = {}
    for _, zone in ipairs(availableZones or {}) do
        zones[zone.id] = zone
        result.zones[zone.id] = zone
    end
    for _, id in ipairs(ns.zoneIDs) do
        if not zones[id] then result.zonePending[id] = true end
    end
    api.setZones(zones)
    local seenQuests = {}
    for zoneID, zone in pairs(zones) do
        currentZoneID = zoneID
        result.zoneCount = result.zoneCount + 1
        local group = { id = zoneID, name = zone.name, quests = {} }
        local quests, missing = api.getQuests(zoneID)
        if not quests or missing then
            pending("mapQuests")
        end
        for _, questID in ipairs(quests or {}) do
            if not seenQuests[questID] then
                local eligible = api.isEligible(questID)
                if eligible == nil then
                    api.requestData(questID)
                    pending("questMetadata")
                elseif eligible then
                    local questZone = api.getQuestZone(questID)
                    if not questZone then
                        api.requestData(questID)
                        pending("questZones")
                    elseif questZone.id == zoneID then
                        seenQuests[questID] = true
                        local name = api.getQuestName(questID)
                        local rewards = api.getRewards(questID)
                        local gold = core.isGoldReward(rewards)
                        if gold == nil or (gold and not name) then
                            api.requestData(questID)
                            pending(gold == nil and "questRewards" or "questTitles")
                        elseif gold then
                            local seconds = api.getTimeLeft(questID)
                            if seconds == nil then
                                -- Eligibility already confirms an active quest. Missing
                                -- optional time must not hide its loaded money reward.
                                pending("questExpiry", false)
                                result.nextExpiry = math.min(result.nextExpiry or 30, 30)
                            end
                            if seconds == nil or seconds > 0 then
                                group.quests[#group.quests + 1] = { id = questID, name = name, rewards = rewards }
                                result.questCount = result.questCount + 1
                                result.totalMoney = result.totalMoney + rewards.money
                                if seconds then
                                    result.nextExpiry = math.min(result.nextExpiry or seconds, seconds)
                                end
                            end
                        end
                    end
                end
            end
        end
        if #group.quests > 0 then
            table.sort(group.quests, alphabetical)
            result.groups[#result.groups + 1] = group
        end
    end
    table.sort(result.groups, function(left, right)
        local leftOrder, rightOrder = zoneOrder[left.id] or 100, zoneOrder[right.id] or 100
        if leftOrder ~= rightOrder then
            return leftOrder < rightOrder
        end
        return alphabetical(left, right)
    end)
    return result
end

function core.statusText(result, exhausted)
    if result.unavailable or (result.pending and exhausted) then
        return "Some quest data is unavailable. Reopen the map to retry."
    elseif result.pending then
        return "Loading world quests..."
    elseif result.questCount == 0 then
        return "No gold world quests in the Midnight zones."
    end
end
