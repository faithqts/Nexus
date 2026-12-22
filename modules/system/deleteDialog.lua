-- Types the confirmation word when you destroy a protected item.
local NX = Nexus
NX.DeleteDialog = NX.DeleteDialog or {}
local M = NX.DeleteDialog

local function fill(dialog)
    local editBox = NX:IsModuleEnabled("deleteDialog") and dialog:GetEditBox()
    if not editBox then return end
    editBox:SetText(DELETE_ITEM_CONFIRM_STRING)
    editBox:ClearFocus()
end

function M:Enable()
    NX.Functions:OnDialogShown("DELETE_GOOD_ITEM", fill)
    NX.Functions:OnDialogShown("DELETE_GOOD_QUEST_ITEM", fill)
end

NX:RegisterModule({
    key = "deleteDialog", page = "dialogs", title = "Fill in \"DELETE\"",
    option = "system.deleteDialog.enabled", object = M,
})
