-- Hides the objective tracker's header background and title.
local NX = Nexus
NX.CleanObjectiveTracker = NX.CleanObjectiveTracker or {}
local OT = NX.CleanObjectiveTracker
local frame

local function setShown(background, title)
    local header = ObjectiveTrackerFrame and ObjectiveTrackerFrame.Header
    if not header then return end
    if header.Background then header.Background:SetShown(background) end
    if header.Text then header.Text:SetShown(title) end
end

function OT:Refresh()
    local db = NX.DB.interface.cleanObjectiveTracker
    setShown(not db.hideBackground, not db.hideTitle)
end

function OT:Enable()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", function() OT:Refresh() end)
    end
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    self:Refresh()
end

function OT:Disable()
    frame:UnregisterAllEvents()
    setShown(true, true)
end

NX:RegisterModule({
    key = "tracker", title = "Clean objective tracker",
    option = "interface.cleanObjectiveTracker.enabled", object = OT,
})
