-- Takes a screenshot shortly after each achievement.
local NX = Nexus
NX.AchievementScreenshot = NX.AchievementScreenshot or {}
local AS = NX.AchievementScreenshot
local frame, timer
local queued = 0

local function takeNext()
    timer = nil
    if queued == 0 then return end
    timer = C_Timer.NewTimer(math.max(0, NX.DB.automation.achievementScreenshot.delaySeconds), function()
        queued = queued - 1
        Screenshot()
        takeNext()
    end)
end

function AS:Enable()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", function()
            queued = queued + 1
            if not timer then takeNext() end
        end)
    end
    frame:RegisterEvent("ACHIEVEMENT_EARNED")
end

function AS:Disable()
    frame:UnregisterAllEvents()
    if timer then timer:Cancel() end
    timer, queued = nil, 0
end

NX:RegisterModule({
    key = "achievementScreenshot", page = "tweaks", title = "Achievement screenshots",
    option = "automation.achievementScreenshot.enabled", object = AS,
})
