-- Hides the artwork around the extra action and zone ability buttons.
local NX = Nexus
NX.ExtraActionArtwork = NX.ExtraActionArtwork or {}
local M = NX.ExtraActionArtwork
local frame

local function apply()
    if InCombatLockdown() then
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    frame:UnregisterAllEvents()
    local hidden = NX:IsModuleEnabled("extraActionArt")
    -- Blizzard shows these textures again itself, so hide them by opacity.
    local alpha = hidden and 0 or 1
    if ExtraActionButton1 and ExtraActionButton1.style then ExtraActionButton1.style:SetAlpha(alpha) end
    if ZoneAbilityFrame and ZoneAbilityFrame.Style then ZoneAbilityFrame.Style:SetAlpha(alpha) end
    if ExtraActionBarFrame then ExtraActionBarFrame:EnableMouse(not hidden) end
end

function M:Enable()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", apply)
    end
    C_Timer.After(0, apply)
end

function M:Disable()
    apply()
end

NX:RegisterModule({
    key = "extraActionArt", page = "tweaks", title = "Hide extra action button artwork",
    option = "combat.extraActionArtwork.enabled", object = M,
})
