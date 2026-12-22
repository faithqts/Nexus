-- Keeps the options that mirror a Blizzard CVar in step when it is changed elsewhere.
local NX = Nexus
NX.CVarStateSync = NX.CVarStateSync or {}
local M = NX.CVarStateSync

local byCVar = {}

local function copy(module)
    local current = NX.CVars:GetBool(module.cvar, NX:IsModuleEnabled(module.key) ~= (module.inverted == true))
    NX:SetOption(module.option, current ~= (module.inverted == true))
end

function M:Start()
    for _, module in ipairs(NX.Modules) do
        if module.cvar then
            byCVar[module.cvar] = module
            copy(module)
        end
    end
    local frame = CreateFrame("Frame")
    frame:RegisterEvent("CVAR_UPDATE")
    frame:SetScript("OnEvent", function(_, _, name)
        local module = byCVar[name]
        if not module then return end
        copy(module)
        NX:SyncModule(module.key)
        if module.variable then Settings.NotifyUpdate(module.variable) end
    end)
end
