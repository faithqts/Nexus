local NX = Nexus
NX.HideScreenshotStatus = NX.HideScreenshotStatus or {}
local M = NX.HideScreenshotStatus

local EVENTS = { "SCREENSHOT_STARTED", "SCREENSHOT_SUCCEEDED", "SCREENSHOT_FAILED" }

function M:Enable()
    for _, event in ipairs(EVENTS) do ActionStatus:UnregisterEvent(event) end
    ActionStatus:Hide()
end

function M:Disable()
    for _, event in ipairs(EVENTS) do ActionStatus:RegisterEvent(event) end
end

NX:RegisterModule({
    key = "screenshotStatus", page = "tweaks", title = "Hide the \"Screen Captured\" message",
    option = "system.hideScreenshotStatus.enabled", object = M,
})
