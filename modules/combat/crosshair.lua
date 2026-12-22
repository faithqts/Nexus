-- Draws a crosshair in the middle of the screen.
local NX = Nexus
NX.Crosshair = NX.Crosshair or {}
local XH = NX.Crosshair
local FN = NX.Functions

local TEXTURE = "Interface/Buttons/WHITE8x8"
local frame, horizontal, vertical

local function createLine()
    local line = frame:CreateTexture(nil, "OVERLAY", nil, 7)
    line:SetTexture(TEXTURE)
    line:SetPoint("CENTER")
    return line
end

function XH:Refresh()
    local db = NX.DB.combat.crosshair
    local size = FN:ClampNumber(db.size, 0, 48)
    local thickness = FN:ClampNumber(db.thickness, 1, 10)
    local r, g, b = FN:HexToRGB(db.color)
    local alpha = FN:ClampNumber(db.alpha, 0, 1)

    horizontal:SetSize(size, thickness)
    horizontal:SetVertexColor(r, g, b, alpha)
    vertical:SetSize(thickness, size)
    vertical:SetVertexColor(r, g, b, alpha)
end

function XH:Enable()
    if not frame then
        frame = CreateFrame("Frame", "NEXUSCrosshairFrame", UIParent)
        frame:SetFrameStrata("TOOLTIP")
        frame:SetFrameLevel(9999)
        frame:EnableMouse(false)
        frame:SetPoint("CENTER")
        frame:SetSize(64, 64)
        horizontal, vertical = createLine(), createLine()
    end
    self:Refresh()
    frame:Show()
end

function XH:Disable()
    frame:Hide()
end

NX:RegisterModule({
    key = "crosshair", title = "Crosshair",
    option = "combat.crosshair.show", object = XH,
})
