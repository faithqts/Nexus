-- Draws a clear marker over whatever you are tracking.
local NX = Nexus
NX.WaypointHighlightQuestMarker = NX.WaypointHighlightQuestMarker or {}
local M = NX.WaypointHighlightQuestMarker

local HUNTERS_MARK = "Interface\\AddOns\\Nexus\\media\\textures\\waypoint\\huntersMark.tga"
local CHECK_SECONDS = 0.25
local frame, marker, ticker

local function setTexture(texture, size, red, green, blue)
    texture:ClearAllPoints()
    texture:SetPoint("CENTER")
    texture:SetSize(size, size)
    texture:SetVertexColor(red, green, blue)
end

local function applyStyle()
    if not marker then
        marker = CreateFrame("Frame", nil, UIParent)
        marker:SetSize(65, 65)
        marker:SetIgnoreParentAlpha(true)
        marker:SetFrameStrata("HIGH")
        marker:SetFrameLevel(30)
        marker:Hide()
        marker.icon = marker:CreateTexture(nil, "OVERLAY", nil, 7)
        marker.outline = marker:CreateTexture(nil, "OVERLAY", nil, 6)
        marker.outline:SetTexture(HUNTERS_MARK)
        setTexture(marker.outline, 74, 0, 0, 0)
    end
    local huntersMark = NX.DB.interface.waypointTracking.highlightedQuestMarkerStyle == "huntersMark"
    if huntersMark then
        marker.icon:SetTexture(HUNTERS_MARK)
        marker.icon:SetTexCoord(0, 1, 0, 1)
    else
        marker.icon:SetAtlas("charactercreate-ring-select")
    end
    marker.icon:SetBlendMode(huntersMark and "BLEND" or "ADD")
    marker.icon:SetDesaturated(not huntersMark)
    setTexture(marker.icon, huntersMark and 64 or 65, 1, huntersMark and 0.86 or 0.82, 0)
    marker.outline:SetShown(huntersMark)
    marker:ClearAllPoints()
    marker:SetPoint("CENTER", SuperTrackedFrame, "CENTER", 0, huntersMark and 48 or 0)
end

local function setShown(shown)
    if marker:IsShown() == shown then return end
    marker:SetShown(shown)
    SuperTrackedFrame.DistanceText:SetIgnoreParentAlpha(shown)
end

-- Blizzard fades its frame every frame without an event, so check it while tracking.
local function check()
    setShown(SuperTrackedFrame:IsVisible() and SuperTrackedFrame:GetAlpha() > 0.1)
end

local function stop()
    if ticker then ticker:Cancel() end
    ticker = nil
    if marker then setShown(false) end
end

local function onTrackingChanged()
    if not C_SuperTrack.IsSuperTrackingAnything() then return stop() end
    if not ticker then ticker = C_Timer.NewTicker(CHECK_SECONDS, check) end
end

function M:Enable()
    if not SuperTrackedFrame then return end
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", onTrackingChanged)
    end
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "SUPER_TRACKING_CHANGED", "NAVIGATION_FRAME_CREATED", "NAVIGATION_FRAME_DESTROYED" }) do
        frame:RegisterEvent(event)
    end
    applyStyle()
    onTrackingChanged()
end

function M:Disable()
    if not frame then return end
    frame:UnregisterAllEvents()
    stop()
end

function M:Refresh()
    if marker then applyStyle() end
end

NX:RegisterModule({
    key = "waypointMarker", page = "waypoints", title = "Highlight the tracked marker",
    option = "interface.waypointTracking.highlightedQuestMarker", object = M,
})
