-- Resizes the red error and objective messages near the top of the screen.
local NX = Nexus
NX.EnhancedErrorText = NX.EnhancedErrorText or {}
local ET = NX.EnhancedErrorText
local original

local function place(offsetY)
    UIErrorsFrame:ClearAllPoints()
    for _, point in ipairs(original.points) do
        UIErrorsFrame:SetPoint(point[1], point[2] or UIParent, point[3], point[4] or 0, (point[5] or 0) + offsetY)
    end
end

function ET:Enable()
    local font, size, flags = UIErrorsFrame:GetFont()
    original = {
        font = font, size = size, flags = flags,
        width = UIErrorsFrame:GetWidth(), height = UIErrorsFrame:GetHeight(), points = {},
    }
    for index = 1, UIErrorsFrame:GetNumPoints() do
        original.points[index] = { UIErrorsFrame:GetPoint(index) }
    end
    self:Refresh()
end

function ET:Refresh()
    local db = NX.DB.interface.enhancedErrorText
    NX.Functions:ApplyAddonFont(UIErrorsFrame, db.fontSize, db.outline and "OUTLINE" or original.flags)
    UIErrorsFrame:SetSize(db.width, db.height)
    place(db.offsetY)
end

function ET:Disable()
    UIErrorsFrame:SetFont(original.font, original.size, original.flags)
    UIErrorsFrame:SetSize(original.width, original.height)
    place(0)
    original = nil
end

function ET:TogglePreview()
    UIErrorsFrame:AddExternalWarningMessage(
        ("%s stood in bad, survived, then killed themselves: 1/1"):format(UnitName("player")))
end

NX:RegisterModule({
    key = "errors", title = "Larger error text",
    option = "interface.enhancedErrorText.enabled", object = ET,
})
