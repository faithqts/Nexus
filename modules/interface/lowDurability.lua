-- Warns when any equipped item is close to breaking.
local NX = Nexus
NX.Common = NX.Common or {}
NX.Common.LowDurability = NX.Common.LowDurability or {}
local LD = NX.Common.LowDurability
local FN = NX.Functions

LD.AnchorDisplayName = "Low Durability"

local frame, preview

local function config()
    return NX.DB.interface.lowDurability
end

local function isLow()
    local threshold = FN:ClampNumber(config().threshold, 1, 100) / 100
    for slot = INVSLOT_FIRST_EQUIPPED or 1, INVSLOT_LAST_EQUIPPED or 19 do
        local current, maximum = GetInventoryItemDurability(slot)
        if current and maximum and maximum > 0 and current / maximum <= threshold then
            return true
        end
    end
    return false
end

local function update()
    local wanted = preview or (NX:IsModuleEnabled("durability") and isLow())
    if not wanted then
        if LD.Anchor then LD.Anchor:Dismiss() end
        return
    end
    if LD.Anchor and LD.Anchor:IsShown() then return end
    if not LD.Anchor then LD.Anchor = FN:CreateTextAlert(800, 96) end
    NX.PlaceAnchor(LD.Anchor, config(), LD.AnchorDisplayName)
    LD.Anchor:SetStyle(FN:ClampNumber(config().fontSize, 1, 128), config().color)
    LD.Anchor:Display("Durability Low", config().flashing)
end

function LD:Enable()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", update)
    end
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:RegisterEvent("UPDATE_INVENTORY_DURABILITY")
    frame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    update()
end

function LD:Disable()
    frame:UnregisterAllEvents()
    preview = nil
    update()
end

function LD:Refresh()
    if self.Anchor then self.Anchor:Dismiss() end
    update()
end

function LD:TogglePreview()
    preview = not preview
    self:Refresh()
end

function LD:StopPreview()
    if not preview then return end
    preview = nil
    update()
end

NX:RegisterModule({
    key = "durability", title = "Low durability warning",
    option = "interface.lowDurability.enabled", object = LD,
})
