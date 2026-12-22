-- Adds a button that converts an item at the Catalyst without the confirmation.
local NX = Nexus
NX.Catalyst = NX.Catalyst or {}
local M = NX.Catalyst

local CATALYST = Enum.PlayerInteractionType.ItemInteraction or 44
local frame, button

local function show()
    if not ItemInteractionFrame then return end
    if not button then
        button = CreateFrame("Button", nil, ItemInteractionFrame, "UIPanelButtonTemplate")
        button:SetSize(120, 28)
        button:SetText("Catalyst Now")
        button:SetPoint("RIGHT", ItemInteractionFrame.ButtonFrame.ActionButton, "LEFT", -28, 1)
        button:SetScript("OnClick", function() ItemInteractionFrame:CompleteItemInteraction() end)
    end
    button:Show()
end

local function onEvent(_, event, interaction)
    if event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and interaction == CATALYST then
        show()
    elseif button then
        button:Hide()
    end
end

function M:Enable()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", onEvent)
    end
    frame:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW")
    frame:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE")
    if C_PlayerInteractionManager.IsInteractingWithNpcOfType(CATALYST) then show() end
end

function M:Disable()
    frame:UnregisterAllEvents()
    if button then button:Hide() end
end

NX:RegisterModule({
    key = "catalyst", page = "tweaks", title = "\"Catalyst Now\" button",
    option = "system.catalyst.enabled", object = M,
})
