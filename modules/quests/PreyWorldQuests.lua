local _, ns = (...), Nexus.parts.quests

local api, core, view = ns.api, ns.core, ns.view
local eventFrame = CreateFrame("Frame")
local mapFrame
local hookedFrames = {}
local worldMode = false
local refreshTimer, retryTimer, expiryTimer
local active = false
local retries = 0
local requests = {}
local cache = {}
local recentlyCompleted = {}
local originalIsEligible = api.isEligible
api.isEligible = function(questID)
    local untilTime = recentlyCompleted[questID]
    if untilTime and GetTime() < untilTime then return false end
    recentlyCompleted[questID] = nil
    return originalIsEligible(questID)
end
local cacheLifetime = 60
local function inCombat()
    -- Blizzard's live UI uses the global; the documented namespace may not
    -- exist in the installed client. Never call either without checking it.
    local check = InCombatLockdown
    if type(check) ~= "function" then
        check = C_RestrictedActions and C_RestrictedActions.InCombatLockdown
    end
    if type(check) ~= "function" then return true end
    local value = check()
    if issecretvalue(value) then return true end
    return not not value
end
ns.inCombat = inCombat
local retryDelays = { 0.1, 0.2, 0.4, 0.8, 1.2, 1.2, 1.2, 1.2, 1.2, 1.2 }
-- Includes the initial collection and coalesced refresh after each retry.
ns.loadingTimeout = 0.1 * (#retryDelays + 1)
for _, delay in ipairs(retryDelays) do ns.loadingTimeout = ns.loadingTimeout + delay end

local function cancelTimer(timer)
    if timer then
        timer:Cancel()
    end
end

local function stop()
    active = false
    cancelTimer(refreshTimer)
    cancelTimer(retryTimer)
    cancelTimer(expiryTimer)
    refreshTimer, retryTimer, expiryTimer = nil, nil, nil
    api.zones = nil
    api.questMapIDs = nil
    requests = {}
    view.hide()
end

api.onRequestData = function(questID)
    -- Event bursts must not consume all requests before a timed retry runs.
    if active and not inCombat() and requests[questID] ~= retries then
        requests[questID] = retries
        api.preloadData(questID)
    end
end

local refresh
local start
local function chooseMap()
    if inCombat() then return end
    if WorldMapFrame and WorldMapFrame:IsShown() then return WorldMapFrame, true end
    local prey = CovenantMissionFrame or AdventureMapFrame
    if prey and prey:IsShown() and ns.public(C_AdventureMap.GetAdventureMapTextureKit()) == "midnight" then
        return prey, false
    end
end
local function scheduleRefresh()
    if inCombat() or not active or refreshTimer then
        return
    end
    refreshTimer = C_Timer.NewTimer(0.1, function()
        refreshTimer = nil
        refresh()
    end)
end

refresh = function()
    if inCombat() then stop(); return end
    local owner, world = chooseMap()
    if owner ~= mapFrame or world ~= worldMode then start(); return end
    if not active or not owner then
        stop()
        return
    end
    local result = core.collect(api)
    if not result.unavailable and (not core.isLoadingPending(result) or retries >= #retryDelays) then
        cache[worldMode and "world" or "prey"] = { result = result, time = GetTime() }
    end
    view.place(mapFrame)
    view.render(result, retries >= #retryDelays)
    cancelTimer(expiryTimer)
    expiryTimer = nil
    if result.nextExpiry then
        expiryTimer = C_Timer.NewTimer(result.nextExpiry + 0.1, function()
            expiryTimer = nil
            scheduleRefresh()
        end)
    end
    if core.isLoadingPending(result) and not retryTimer and retries < #retryDelays then
        retryTimer = C_Timer.NewTimer(retryDelays[retries + 1], function()
            retryTimer = nil
            retries = retries + 1
            scheduleRefresh()
        end)
    elseif not core.isLoadingPending(result) then
        cancelTimer(retryTimer)
        retryTimer = nil
    end
end

local function pruneCache(entry, completedID)
    local result = entry.result
    result.questCount, result.totalMoney = 0, 0
    local groups = {}
    for _, group in ipairs(result.groups) do
        local quests = {}
        for _, quest in ipairs(group.quests) do
            local eligible = api.isEligible(quest.id)
            local seconds = api.getTimeLeft(quest.id)
            if eligible == nil or seconds == nil then entry.time = -cacheLifetime end
            if quest.id ~= completedID and eligible ~= false and (not seconds or seconds > 0) then
                quests[#quests + 1] = quest
                result.questCount = result.questCount + 1
                result.totalMoney = result.totalMoney + quest.rewards.money
            end
        end
        group.quests = quests
        if #quests > 0 then groups[#groups + 1] = group end
    end
    result.groups = groups
end

local function scheduleCacheRefresh(entry)
    cancelTimer(expiryTimer)
    local delay = math.max(0.1, cacheLifetime - (GetTime() - entry.time))
    for _, group in ipairs(entry.result.groups) do
        for _, quest in ipairs(group.quests) do
            local seconds = api.getTimeLeft(quest.id)
            delay = math.min(delay, seconds and math.max(0.1, seconds + 0.1) or 30)
        end
    end
    expiryTimer = C_Timer.NewTimer(delay, function()
        expiryTimer = nil
        scheduleRefresh()
    end)
end

start = function()
    if not Nexus:IsModuleEnabled("quests") then stop() return end
    if inCombat() then return end
    local owner, world = chooseMap()
    if not owner then stop(); mapFrame = nil; return end
    if owner ~= mapFrame or world ~= worldMode then
        stop()
        mapFrame, worldMode = owner, world
        ns.zoneIDs = world and ns.worldZoneIDs or ns.preyZoneIDs
        view.setMode(world)
    end
    if not active then
        active = true
        retries = 0
        requests = {}
        view.place(mapFrame)
        local entry = cache[worldMode and "world" or "prey"]
        if entry then
            pruneCache(entry)
            view.render(entry.result, true)
            if not core.isLoadingPending(entry.result) and GetTime() - entry.time < cacheLifetime then
                scheduleCacheRefresh(entry)
                return
            end
        else
            view.render({ groups = {}, pending = true, questCount = 0 }, false)
        end
    end
    local entry = cache[worldMode and "world" or "prey"]
    if entry and not core.isLoadingPending(entry.result) and GetTime() - entry.time < cacheLifetime then return end
    scheduleRefresh()
end

local function hookMap()
    if inCombat() then return end
    for _, frame in pairs({ prey = CovenantMissionFrame or AdventureMapFrame, world = WorldMapFrame }) do
        if not hookedFrames[frame] then
            hookedFrames[frame] = true
            frame:HookScript("OnShow", start)
            frame:HookScript("OnHide", start)
            frame:HookScript("OnSizeChanged", function()
                if not inCombat() and active and frame == mapFrame then view.place(mapFrame); scheduleRefresh() end
            end)
        end
    end
    start()
end

local EVENTS = {
    "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "ADVENTURE_MAP_OPEN", "ADVENTURE_MAP_CLOSE",
    "ADVENTURE_MAP_UPDATE_POIS", "ADVENTURE_MAP_UPDATE_INSETS", "ADVENTURE_MAP_QUEST_UPDATE",
    "QUEST_LOG_UPDATE", "QUEST_DATA_LOAD_RESULT", "QUEST_TURNED_IN", "QUEST_ACCEPTED",
    "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
}

eventFrame:SetScript("OnEvent", function(_, event, questID)
    if event == "PLAYER_REGEN_DISABLED" then
        for _, entry in pairs(cache) do entry.time = -cacheLifetime end
        stop()
        return
    end
    if inCombat() then
        for _, entry in pairs(cache) do entry.time = -cacheLifetime end
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then hookMap(); return end
    if event == "QUEST_TURNED_IN" then
        questID = ns.public(questID)
        if type(questID) == "number" then recentlyCompleted[questID] = GetTime() + 600 end
        for _, entry in pairs(cache) do pruneCache(entry, questID); entry.time = -cacheLifetime end
        local entry = cache[worldMode and "world" or "prey"]
        if active and entry then view.render(entry.result, true) end
    elseif event == "QUEST_LOG_UPDATE" or event == "QUEST_DATA_LOAD_RESULT" or event == "QUEST_ACCEPTED" then
        for _, entry in pairs(cache) do entry.time = -cacheLifetime end
    end
    if event == "ADDON_LOADED" or event == "PLAYER_ENTERING_WORLD" then
        hookMap()
    elseif event == "ADVENTURE_MAP_OPEN" then
        hookMap()
        start()
    elseif event == "ADVENTURE_MAP_CLOSE" then
        start()
    elseif event == "ADVENTURE_MAP_UPDATE_POIS" or event == "ADVENTURE_MAP_QUEST_UPDATE" then
        start()
        if active then
            scheduleRefresh()
        end
    elseif event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then
        if active then
            view.place(mapFrame)
            scheduleRefresh()
        end
    else
        scheduleRefresh()
    end
end)

local WorldGold = {}

function WorldGold:Enable()
    for _, event in ipairs(EVENTS) do eventFrame:RegisterEvent(event) end
    hookMap()
end

function WorldGold:Disable()
    eventFrame:UnregisterAllEvents()
    -- Hidden maps may have changed by the next time this is on.
    for _, entry in pairs(cache) do entry.time = -cacheLifetime end
    stop()
end

Nexus:RegisterModule({
    key = "quests", title = "World quest gold",
    option = "worldGold", object = WorldGold,
})
