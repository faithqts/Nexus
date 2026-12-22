if not Nexus.routesAvailable then return end
local _, addon = (...), Nexus.parts.routes

local draenor = "577-Faiths-DraenorIntro"
local oldKey, oldLabel = "84-Harldan-10-to-70", "Faiths 10-80"
local lastKey = addon.order[#addon.order]
addon.legacyCount = addon.legacyCount + 1
addon.legacy[addon.legacyCount] = { key = lastKey, step = #addon.sections[lastKey].route.steps }

function addon.NextSection(key, level)
    local section = addon.sections[key]
    if not section or level >= 80 then return nil end
    if (section.early or section.starter) and level >= 61 then return section.draenor or draenor end
    return section.route.nextRoute[1]
end

-- APR normally asks which nextRoute to use. Our linear itinerary has exactly
-- one next section; queue it immediately before APR finalizes completion.
local suggestNextRoutes = APR.SuggestNextRoutes
function APR:SuggestNextRoutes(key, onComplete)
    if not addon.sections[key] then return suggestNextRoutes(self, key, onComplete) end
    local nextKey = addon.NextSection(key, UnitLevel("player"))
    local function finish(nextKey)
    if nextKey then
        local path = APRCustomPath[self.PlayerID]
        local label = addon.sections[nextKey].route.label
        -- Keep unrelated user routes in order, moving an existing successor
        -- to the next position rather than creating a duplicate.
        for index = #path, 2, -1 do
            if path[index] == label then table.remove(path, index) end
        end
        table.insert(path, 2, label)
    end
    if onComplete then onComplete() end
    end
    if addon.OfferHandoff(key, nextKey, finish) then return end
    finish(nextKey)
end

function addon.MigrateLegacy()
    local player = APR.PlayerID
    local path = player and APRCustomPath and APRCustomPath[player]
    local saved = player and APRData and APRData[player]
    if not path or not saved then return false end
    local changed = false
    if not saved["APR-Faiths-Cleanup-1"] then
        for key, mapping in pairs(addon.sectionRemap) do
            local oldStep = tonumber(saved[key])
            if oldStep and mapping[oldStep] then
                saved[key] = mapping[oldStep]
                changed = true
            end
        end
        saved["APR-Faiths-Cleanup-1"] = true
    end
    for index, label in ipairs(path) do
        if label == oldLabel then
            local position = tonumber(saved[oldKey]) or 1
            local target = addon.legacy[position] or addon.legacy[addon.legacyCount]
            local key, step = target.key, target.step
            if UnitLevel("player") >= 61 and addon.sections[key].early then
                key, step = draenor, 1
            end
            path[index] = addon.sections[key].route.label
            saved[key] = saved[key] or step
            changed = true
        end
    end
    return changed
end

function addon.CheckLevel(level)
    local section = addon.sections[APR.ActiveRoute]
    if not section then return end
    local cutoff = section.starter and 10 or (section.early and 61 or 80)
    if level < cutoff then return end
    if APR.IsTemporaryRouteActive and APR:IsTemporaryRouteActive() then return end
    local saved = APRData and APRData[APR.PlayerID]
    if not saved then return end
    saved[APR.ActiveRoute] = #section.route.steps
    APR:UpdateStep()
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LEVEL_UP")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(_, event, level)
    C_Timer.After(0, function()
        addon.RestoreHandoff()
        local migrated = addon.MigrateLegacy()
        if migrated or addon.migrationPending then
            addon.migrationPending = false
            APR.routeconfig:SendMessage("APR_Custom_Path_Update")
        end
        addon.CheckLevel(event == "PLAYER_LEVEL_UP" and level or UnitLevel("player"))
    end)
end)

-- APR's dependency has normally initialized saved data already. Migrate now,
-- before login-time route lookup sees the retired combined route label.
addon.migrationPending = addon.MigrateLegacy()
