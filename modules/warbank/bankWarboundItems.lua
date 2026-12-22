-- Reminds you in a capital city that your bags hold gear to put in the warband bank.
local NX = Nexus
NX.BankWarboundItems = NX.BankWarboundItems or {}
local WB = NX.BankWarboundItems
local FN = NX.Functions

local CITY_MAPS = {
    [84] = true, [85] = true, [86] = true, [1012] = true, [1264] = true,
    [1269] = true, [2339] = true, [2393] = true, [2443] = true,
}

WB.AnchorDisplayName = "Bank Warbound Gear"

local frame, preview, pending

local function config()
    return NX.DB.alerts.bankWarboundItems
end

local function hasWarboundGear()
    for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local itemID = C_Container.GetContainerItemID(bag, slot)
            if itemID and C_Item.IsEquippableItem(itemID) then
                local location = ItemLocation:CreateFromBagAndSlot(bag, slot)
                if location:IsValid() and C_Item.IsBoundToAccountUntilEquip(location)
                    and not C_Item.IsBound(location) then
                    return true
                end
            end
        end
    end
    return false
end

local function update()
    local enabled = NX:IsModuleEnabled("gear")
    local inCity = enabled and CITY_MAPS[C_Map.GetBestMapForUnit("player") or 0] or false
    if enabled then
        -- Bags only matter in a city.
        if inCity then
            frame:RegisterEvent("BAG_UPDATE_DELAYED")
        else
            frame:UnregisterEvent("BAG_UPDATE_DELAYED")
        end
    end
    if not preview and not (inCity and hasWarboundGear()) then
        if WB.Anchor then WB.Anchor:Dismiss() end
        return
    end
    if WB.Anchor and WB.Anchor:IsShown() then return end
    if not WB.Anchor then WB.Anchor = FN:CreateTextAlert(700, 120) end
    NX.PlaceAnchor(WB.Anchor, config(), WB.AnchorDisplayName)
    WB.Anchor:SetStyle(FN:ClampNumber(config().textSize, 12, 96), config().color, config().align)
    WB.Anchor:Display("Bank Warbound Gear", config().flashText)
end

local function schedule()
    if pending then return end
    pending = true
    C_Timer.After(0.1, function()
        pending = nil
        update()
    end)
end

function WB:Enable()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", schedule)
    end
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:RegisterEvent("ZONE_CHANGED")
    frame:RegisterEvent("ZONE_CHANGED_INDOORS")
    frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    schedule()
end

function WB:Disable()
    frame:UnregisterAllEvents()
    preview = nil
    update()
end

function WB:Refresh()
    if self.Anchor then self.Anchor:Dismiss() end
    update()
end

function WB:TogglePreview()
    preview = not preview
    self:Refresh()
end

function WB:StopPreview()
    if not preview then return end
    preview = nil
    update()
end

NX:RegisterModule({
    key = "gear", title = "Warbound gear reminder",
    option = "alerts.bankWarboundItems.enabled", object = WB,
})
