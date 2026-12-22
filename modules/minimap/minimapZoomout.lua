-- Returns the minimap to your preferred zoom after you change it.
local NX = Nexus
NX.Minimap = NX.Minimap or {}
local M = NX.Minimap
local FN = NX.Functions
local frame, timer

local function config()
    return NX.DB.interface.minimap
end

local function targetZoom()
    return math.floor(FN:ClampNumber(config().zoomoutTargetZoom, 0, 5) + 0.5)
end

local function apply()
    timer = nil
    Minimap:SetZoom(targetZoom())
end

local function cancel()
    if timer then timer:Cancel() end
    timer = nil
end

local function onZoomChanged()
    cancel()
    if Minimap:GetZoom() == targetZoom() then return end
    timer = C_Timer.NewTimer(FN:ClampNumber(config().zoomoutDelaySeconds, 1, 30), apply)
end

function M:Enable()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", onZoomChanged)
    end
    frame:RegisterEvent("MINIMAP_UPDATE_ZOOM")
    onZoomChanged()
end

function M:Disable()
    frame:UnregisterAllEvents()
    cancel()
end

M.Refresh = onZoomChanged

local function setNumber(option, minimum, maximum, label)
    return function(args)
        local value = tonumber(args)
        if not value then return NX:Print("Use a number from %d to %d.", minimum, maximum) end
        config()[option] = math.floor(FN:ClampNumber(value, minimum, maximum) + 0.5)
        NX:Print("%s is now %d.", label, config()[option])
        NX:SyncModule("minimap", true)
    end
end

NX:RegisterModule({
    key = "minimap", title = "Minimap zoom reset",
    option = "interface.minimap.zoomoutEnabled", object = M,
    commands = {
        { "delay", setNumber("zoomoutDelaySeconds", 1, 30, "Delay in seconds"), "<1-30>", "Seconds before the zoom resets" },
        { "target", setNumber("zoomoutTargetZoom", 0, 5, "Zoom level"), "<0-5>", "Zoom level to return to" },
        { "test", apply, nil, "Reset the zoom now" },
    },
})
