-- Ticks "Current Expansion Only" each time the auction house opens.
local NX = Nexus
NX.AuctionHouse = NX.AuctionHouse or {}
local M = NX.AuctionHouse
local frame

local function apply()
    local bar = AuctionHouseFrame and AuctionHouseFrame.SearchBar
    local filters = bar and bar.FilterButton and bar.FilterButton.filters
    if not filters then return end
    filters[Enum.AuctionHouseFilter.CurrentExpansionOnly] = true
    if bar.UpdateClearFiltersButton then bar:UpdateClearFiltersButton() end
end

function M:Enable()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", function() C_Timer.After(0, apply) end)
    end
    frame:RegisterEvent("AUCTION_HOUSE_SHOW")
    apply()
end

function M:Disable()
    frame:UnregisterAllEvents()
end

NX:RegisterModule({
    key = "auctionHouse", page = "tweaks", title = "Auction house: current expansion only",
    option = "system.auctionHouse.currentExpansionOnly", object = M,
})
