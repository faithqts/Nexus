-- Accepts chosen confirmation dialogs for you.
local NX = Nexus
NX.AutoConfirmDialogs = NX.AutoConfirmDialogs or {}
local M = NX.AutoConfirmDialogs

local function accept(option)
    return function(dialog)
        local config = NX.DB.system.autoConfirmDialogs
        local button = config.enabled and config[option] and dialog:GetButton(1)
        if button then button:Click() end
    end
end
local acceptEnchant, acceptSockets = accept("replaceEnchant"), accept("acceptSockets")

function M:Enable()
    NX.Functions:OnDialogShown("REPLACE_ENCHANT", acceptEnchant)
    NX.Functions:OnDialogShown("CONFIRM_ACCEPT_SOCKETS", acceptSockets)
end

NX:RegisterModule({
    key = "autoConfirm", page = "dialogs", title = "Confirm dialogs automatically",
    option = "system.autoConfirmDialogs.enabled", object = M,
})
