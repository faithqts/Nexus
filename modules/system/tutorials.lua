local NX = Nexus
NX.Tutorials = NX.Tutorials or {}
local M = NX.Tutorials

NX:RegisterModule({
    key = "tutorials", page = "tweaks", title = "Disable tutorials",
    option = "system.tutorials.disabled", cvar = "showTutorials", inverted = true,
})

-- Blizzard's HelpTip:AreHelpTipsEnabled reads this CVar, but the client does not
-- create it, so it is registered here first.
local HELPTIPS = "hideHelptips"

local function hideHelptips(hidden)
    if NX.CVars:Get(HELPTIPS) == nil then pcall(C_CVar.RegisterCVar, HELPTIPS, "0") end
    NX.CVars:SetBool(HELPTIPS, hidden)
end

function M:Enable() hideHelptips(true) end
function M:Disable() hideHelptips(false) end

NX:RegisterModule({
    key = "microMenuPopups", page = "tweaks", title = "Hide micro menu popups",
    option = "system.tutorials.hideMicroMenuPopups", object = M,
})
