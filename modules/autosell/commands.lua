-- The AutoSell item list and its commands. The selling rules are in vendor.lua.
local NX, sales = Nexus, Nexus.AutoSell

local function changeList(command, input)
    local id = tonumber(input) or tonumber(input:match("item:(%d+)"))
    if not id or id < 1 or id ~= math.floor(id) then
        NX:Print("Enter an item ID or link.")
        return
    end
    if command == "add" then
        if NexusSellList[id] then
            NX:Print("That item is already listed.")
            return
        end
        local _, link, _, _, _, _, _, _, _, _, price = C_Item.GetItemInfo(id)
        if not link then
            C_Item.RequestLoadItemDataByID(id)
            NX:Print("Loading the item. Try again in a moment.")
            return
        end
        if issecretvalue(price) or not price or price <= 0 then
            NX:Print("That item has no vendor value.")
            return
        end
        if id == 9149 then
            NX:Print("That profession item is protected.")
            return
        end
        NexusSellList[id] = true
        NX.DB.lastSaleItem = id
        NX:Print("Added " .. link .. " to AutoSell.")
    else
        NexusSellList[id] = nil
        if NX.DB.lastSaleItem == id then NX.DB.lastSaleItem = nil end
        NX:Print("Removed item " .. id .. " from AutoSell.")
    end
    sales.stopSales()
    return true
end
NX.ChangeSaleItem = changeList

StaticPopupDialogs.NEXUS_CLEAR_SALES = {
    text = "Clear the account-wide AutoSell list?", button1 = YES, button2 = CANCEL,
    timeout = 0, hideOnEscape = true,
    OnAccept = function()
        sales.stopSales()
        wipe(NexusSellList)
        NX.DB.lastSaleItem = nil
        NX.RefreshSaleList()
    end,
}

local function change(args, name)
    changeList(name, args)
    NX.RefreshSaleList()
end

NX:RegisterModule({
    key = "sell", title = "AutoSell", object = sales,
    get = function() return NexusVendorDB.vendorEnabled end,
    set = function(enabled) NexusVendorDB.vendorEnabled = enabled end,
    commands = {
        { "list", function() NX.ShowItemManager(true) end, nil, "Choose which items to sell" },
        { "add", change, "<item ID or link>", "Add an item to the list" },
        { "remove", change, "<item ID or link>", "Remove an item from the list" },
        { "clear", function() StaticPopup_Show("NEXUS_CLEAR_SALES") end, nil, "Empty the list" },
        { "gear", function() sales.checkGear() end, nil, "Show which gear in your bags would sell, and why" },
        { "check", function() sales.checkSaleList() end, nil, "Show which listed items would sell, and why" },
    },
})
