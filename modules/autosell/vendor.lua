local sales = Nexus.AutoSell
local defaults = {
    vendorProtectProfession = true, vendorGear = false, vendorListed = false, vendorButton = true, vendorSummary = true,
    vendorEnabled = false, vendorAuto = false, vendorForce = false, vendorBoe = false, vendorProtect = false,
    vendorMin = 210, vendorMax = 270, vendorMinQuality = 0, vendorMaxQuality = 4,
}

local slots = {
    INVTYPE_HEAD = {1}, INVTYPE_NECK = {2}, INVTYPE_SHOULDER = {3}, INVTYPE_CHEST = {5},
    INVTYPE_ROBE = {5}, INVTYPE_WAIST = {6}, INVTYPE_LEGS = {7}, INVTYPE_FEET = {8},
    INVTYPE_WRIST = {9}, INVTYPE_HAND = {10}, INVTYPE_FINGER = {11, 12},
    INVTYPE_TRINKET = {13, 14}, INVTYPE_CLOAK = {15}, INVTYPE_WEAPONMAINHAND = {16},
    INVTYPE_WEAPONOFFHAND = {17}, INVTYPE_SHIELD = {17}, INVTYPE_HOLDABLE = {17},
    INVTYPE_WEAPON = {16, 17}, INVTYPE_2HWEAPON = {16, 17}, INVTYPE_RANGED = {16},
    INVTYPE_RANGEDRIGHT = {16},
}

local function readable(value)
    if not issecretvalue or not issecretvalue(value) then return value end
end

-- Transmutation tools remain protected even when profession gear sales are enabled.
local function protectedText(text)
    if issecretvalue and issecretvalue(text) then return true end
    if text == nil then return false end
    if type(text) ~= "string" then return true end
    text = text:lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return text:find("alchemical%s+transmutation") or text:find("philosopher.s stone")
        or text:find("alchemist.s stone")
end

local function safeTooltip(bag, slot)
    local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
    if not ok or not readable(data) or not readable(data.lines) or #data.lines == 0 then return false, true end
    for _, line in ipairs(data.lines) do
        if not readable(line) or protectedText(line.leftText) or protectedText(line.rightText) then return false end
    end
    return true
end

local function currentLevel(location)
    local value = readable(C_Item.GetCurrentItemLevel(location))
    if value and value > 0 then return value end
end

local function upgradeReason(equip, level)
    for _, slot in ipairs(slots[equip]) do
        local worn = ItemLocation:CreateFromEquipmentSlot(slot)
        local exists = readable(C_Item.DoesItemExist(worn))
        if exists == false and equip == "INVTYPE_WEAPON" and slot == 17 then
            -- A two-hander occupies both hands even though slot 17 has no item.
            local main = readable(GetInventoryItemLink("player", 16))
            if main then
                local _, _, _, kind = C_Item.GetItemInfoInstant(main)
                kind = readable(kind)
                if kind == "INVTYPE_2HWEAPON" or kind == "INVTYPE_RANGED" or kind == "INVTYPE_RANGEDRIGHT" then
                    return
                end
            end
        end
        if exists == false then return "empty equipment slot " .. slot end
        local current = exists and currentLevel(worn)
        if not current then return "equipment data unavailable for slot " .. slot, true end
        if level > current then return ("upgrade over slot %d (ilvl %d)"):format(slot, current) end
    end
end

local function eligible(config, bag, slot)
    local info = readable(C_Container.GetContainerItemInfo(bag, slot))
    if not info then return end
    local id = readable(info.itemID)
    if not id then return end
    local listed = config.vendorListed and NexusSellList and NexusSellList[id] == true
    if not listed and not config.vendorGear then return end
    if id == 9149 then return nil, nil, "profession item" end
    if readable(info.isLocked) ~= false then return nil, nil, "locked", true end
    if readable(info.hasNoValue) ~= false then return nil, nil, "no vendor value" end
    if readable(info.hasLoot) ~= false then return nil, nil, "contains loot" end
    local link = readable(info.hyperlink)
    if not link or not readable(info.stackCount) then return nil, nil, "bag data unavailable", true end
    local equippable = readable(C_Item.IsEquippableItem(link))
    if not listed and not equippable then return nil, nil, "not equippable" end
    local name, _, quality, _, _, _, _, _, equip, _, price, class, _, bind, _, _, reagent, description = C_Item.GetItemInfo(link)
    quality, equip, price, class, bind = readable(quality), readable(equip), readable(price), readable(class), readable(bind)
    if not class or not equip or not price or readable(reagent) == nil then
        return nil, nil, "item data unavailable", true
    end
    local profession = class == Enum.ItemClass.Profession or equip:find("^INVTYPE_PROFESSION")
    if profession then
        if config.vendorProtectProfession ~= false then return nil, nil, "profession gear protected" end
        local kind = readable(C_Item.GetItemInventoryTypeByID(link))
        if kind ~= Enum.InventoryType.IndexProfessionToolType and kind ~= Enum.InventoryType.IndexProfessionGearType then
            return nil, nil, "unknown profession slot"
        end
    end
    if class == Enum.ItemClass.Recipe
        or protectedText(name) or protectedText(description) then
        return nil, nil, "profession protection"
    end
    -- Resourceful Rebar is a stackable crafting reagent. Only sell by explicit ID.
    if reagent or class == Enum.ItemClass.Reagent or class == Enum.ItemClass.Tradegoods then
        if not (listed and id == 247725 and equippable == false) then
            return nil, nil, "crafting material protected"
        end
    end
    if price <= 0 then return nil, nil, "no vendor price" end
    if listed and not profession and class ~= Enum.ItemClass.Armor and class ~= Enum.ItemClass.Weapon
        and (equippable == false or equip == "INVTYPE_NON_EQUIP_IGNORE") then
        local safe, retry = safeTooltip(bag, slot)
        if not safe then return nil, nil, retry and "tooltip unavailable" or "protected tooltip", retry end
        local guid = readable(C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(bag, slot)))
        if not guid then return nil, nil, "item GUID unavailable", true end
        return guid, true
    end
    if not equippable then return nil, nil, "not equippable" end
    if not config.vendorGear then return nil, nil, "gear sales disabled" end
    if info.stackCount ~= 1 then return nil, nil, "stacked gear" end
    if not profession and ((class ~= Enum.ItemClass.Armor and class ~= Enum.ItemClass.Weapon)
        or not slots[equip]) then return nil, nil, "unsupported slot " .. equip end
    if not quality then return nil, nil, "quality unavailable", true end
    if quality < config.vendorMinQuality or quality > config.vendorMaxQuality then
        return nil, nil, "outside quality range (" .. quality .. ")"
    end
    local location = ItemLocation:CreateFromBagAndSlot(bag, slot)
    local level = currentLevel(location)
    if not level then return nil, nil, "level unavailable", true end
    if level < config.vendorMin or level > config.vendorMax then return nil, nil, "outside level range" end
    if readable(C_Container.GetContainerItemEquipmentSetInfo(bag, slot)) ~= false then return nil, nil, "equipment set" end
    if readable(C_Item.IsItemBindToAccount(link)) ~= false
        or readable(C_Item.IsBoundToAccountUntilEquip(location)) ~= false then return nil, nil, "account-bound" end
    local bound = readable(C_Item.IsBound(location))
    if bound ~= true and not (bound == false and config.vendorBoe == true and bind == Enum.ItemBind.OnEquip) then
        return nil, nil, bound == false and bind == Enum.ItemBind.OnEquip and "BoE disabled" or "not confirmed soulbound"
    end
    if config.vendorProtect and not profession then
        local reason, retry = upgradeReason(equip, level)
        if reason then return nil, nil, reason, retry end
    end
    local safe, retry = safeTooltip(bag, slot)
    if not safe then return nil, nil, retry and "tooltip unavailable" or "protected tooltip", retry end
    local guid = readable(C_Item.GetItemGUID(location))
    if not guid then return nil, nil, "item GUID unavailable", true end
    return guid
end

local function create(config)
    if config.vendorProtectProfession == nil then config.vendorProtectProfession = true end
    for key, default in pairs(defaults) do
        local value = config[key]
        if type(value) ~= type(default) or (type(default) == "number" and
            (value ~= math.floor(value) or value < 0 or value > (key:find("Quality") and 4 or 500))) then
            config[key], config.vendorEnabled = default, false
        end
    end
    if config.vendorMin > config.vendorMax or config.vendorMinQuality > config.vendorMaxQuality then
        config.vendorEnabled = false
        config.vendorMin, config.vendorMax = defaults.vendorMin, defaults.vendorMax
        config.vendorMinQuality, config.vendorMaxQuality = defaults.vendorMinQuality, defaults.vendorMaxQuality
    end
    local events = CreateFrame("Frame")
    local button, active, session, autoStarted, opening
    local function available()
        return session and config.vendorEnabled == true
            and MerchantFrame and MerchantFrame:IsShown() and MerchantFrame.selectedTab == 1
            and not InCombatLockdown() and not CursorHasItem() and not InRepairMode()
    end

    local function ready()
        return not active and not opening and available() or false
    end

    local function refresh()
        if button then
            button:SetShown(config.vendorButton and session and config.vendorEnabled == true and MerchantFrame.selectedTab == 1 or false)
            button:SetEnabled(ready())
        end
    end

    local function stop()
        if opening then opening:Cancel() opening = nil end
        local run = active
        active = nil
        if run and run.timer then run.timer:Cancel() end
        refresh()
        if run and config.vendorSummary and run.sold > 0 then
            Nexus:Print(("AutoSell: %d stacks for %s (gear %d, listed %d)"):format(run.sold,
                Nexus:FormatGoldCopper(run.earned or 0), run.sold - run.listed, run.listed))
        end
    end

    -- Re-read bag positions between batches and never submit a GUID twice.
    function sales.checkGear()
        Nexus:Print(("Gear=%s levels=%d-%d upgrades=%s profession protection=%s BoE=%s"):format(
            tostring(config.vendorGear), config.vendorMin, config.vendorMax, tostring(config.vendorProtect),
            tostring(config.vendorProtectProfession), tostring(config.vendorBoe)))
        for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
            for slot = 1, C_Container.GetContainerNumSlots(bag) do
                local info = readable(C_Container.GetContainerItemInfo(bag, slot))
                local link = info and readable(info.hyperlink)
                if link and readable(C_Item.IsEquippableItem(link)) then
                    local level = currentLevel(ItemLocation:CreateFromBagAndSlot(bag, slot))
                    local guid, _, reason = eligible(config, bag, slot)
                    Nexus:Print(("%s (%d/%d, ilvl %s) %s"):format(link, bag, slot, tostring(level or "?"),
                        guid and "eligible" or reason or "gear unavailable"))
                end
            end
        end
    end

    function sales.checkSaleList()
        Nexus:Print(("AutoSell enabled=%s auto=%s listed=%s"):format(
            tostring(config.vendorEnabled), tostring(config.vendorAuto), tostring(config.vendorListed)))
        local found = {}
        for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
            for slot = 1, C_Container.GetContainerNumSlots(bag) do
                local info = readable(C_Container.GetContainerItemInfo(bag, slot))
                local id = info and readable(info.itemID)
                if id and NexusSellList[id] then
                    local guid, listed, reason = eligible(config, bag, slot)
                    found[id] = true
                    Nexus:Print(("%d (%d/%d) %s"):format(id, bag, slot,
                        not config.vendorListed and "list disabled" or listed and "eligible" or
                        guid and "eligible as gear" or reason or "gear rules"))
                end
            end
        end
        for id in pairs(NexusSellList) do
            if not found[id] then Nexus:Print(id .. " is not in your bags") end
        end
    end

    local function scan(attempted)
        local items, gear, pending = {}, {}, false
        for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
            for slot = 1, C_Container.GetContainerNumSlots(bag) do
                local guid, listed, _, retry = eligible(config, bag, slot)
                if retry then pending = true end
                if guid and not attempted[guid] then
                    local queue = listed and items or gear
                    if #queue < 12 then
                        queue[#queue + 1] = {bag = bag, slot = slot, guid = guid, listed = listed}
                    end
                    if #items == 12 or (not config.vendorListed and #gear == 12) then break end
                end
            end
            if #items == 12 or (not config.vendorListed and #gear == 12) then break end
        end
        for i = 1, math.min(12 - #items, #gear) do items[#items+1] = gear[i] end
        return items, pending
    end

    local function advance(run)
        if active ~= run then return end
        if not available() then return stop() end
        while true do
            if run.index == #run.items then
                if not run.repeatBatches or run.sold == run.batchStart then return stop() end
                run.items = scan(run.attempted)
                if #run.items == 0 then return stop() end
                run.index, run.batchStart = 0, run.sold
            end
            run.index = run.index + 1
            local item = run.items[run.index]
            if not run.attempted[item.guid] and eligible(config, item.bag, item.slot) == item.guid then
                run.attempted[item.guid] = true
                run.waiting = item
                run.timer = C_Timer.NewTimer(4, function()
                    if active == run then stop() end
                end)
                C_Container.UseContainerItem(item.bag, item.slot)
                return
            end
        end
    end

    local function start(repeatBatches, retries)
        if not ready() then return end
        local money = readable(GetMoney())
        if not money then return end
        autoStarted = true
        local attempted = {}
        local items, pending = scan(attempted)
        if pending and retries and retries > 0 then
            opening = C_Timer.NewTimer(0.25, function()
                opening = nil
                refresh()
                if config.vendorAuto then start(repeatBatches, retries - 1) end
            end)
            return
        end
        active = {items = items, attempted = attempted, repeatBatches = repeatBatches,
            index = 0, listed = 0, sold = 0, batchStart = 0, money = money}
        refresh()
        advance(active)
    end

    sales.stopSales = stop

    local function openShop()
        if session or not MerchantFrame then return end
        session = true
        if not button then
            button = CreateFrame("Button", "NexusVendorGear", MerchantFrame, "UIPanelButtonTemplate")
            button:SetSize(132, 24)
            button:SetPoint("TOP", MerchantFrame, "BOTTOM", 0, -2)
            button:SetText("AutoSell")
            hooksecurefunc("MerchantFrame_Update", refresh)
            button:SetScript("OnClick", function() if ready() then start(false) end end)
        end
        refresh()
        -- Blizzard may still be opening the frame when MERCHANT_SHOW fires.
        local automatic = config.vendorAuto == true and config.vendorEnabled == true
        local attempts = 0
        local function onOpen()
            opening = nil
            refresh()
            if not automatic or not config.vendorAuto or autoStarted or not session then return end
            local waiting = Nexus.Merchant and Nexus.Merchant.busy
            if (waiting or not MerchantFrame:IsShown()) and attempts < 8 then
                attempts = attempts + 1
                opening = C_Timer.NewTimer(0.1, onOpen)
            elseif ready() then
                start(config.vendorForce == true, 6)
            end
        end
        opening = C_Timer.NewTimer(0, onOpen)
    end

    events:SetScript("OnEvent", function(_, event)
        if event == "MERCHANT_CLOSED" then
            session, autoStarted = false, false
            stop()
        elseif event == "PLAYER_REGEN_DISABLED" then
            stop()
        elseif event == "BAG_UPDATE_DELAYED" or event == "PLAYER_MONEY" then
            local run = active
            if not run or not run.waiting then return end
            if not available() then return stop() end
            local item = run.waiting
            local money = readable(GetMoney())
            if not money then return stop() end
            if C_Container.GetContainerItemInfo(item.bag, item.slot) or money <= run.money + (run.earned or 0) then return end
            run.earned = money - run.money
            if item.listed then run.listed = run.listed + 1 end
            run.sold = run.sold + 1
            run.waiting = nil
            run.timer:Cancel()
            run.timer = C_Timer.NewTimer(run.index == #run.items and 0.5 or 0.1, function() advance(run) end)
        elseif event == "MERCHANT_SHOW" then
            openShop()
        elseif session then
            refresh()
        end
    end)

    function sales:Enable()
        for _, event in ipairs({"MERCHANT_SHOW", "MERCHANT_CLOSED", "MERCHANT_UPDATE", "BAG_UPDATE_DELAYED",
            "PLAYER_MONEY", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "CURSOR_CHANGED"}) do
            events:RegisterEvent(event)
        end
        if MerchantFrame and MerchantFrame:IsShown() then openShop() end
    end

    function sales:Disable()
        events:UnregisterAllEvents()
        session, autoStarted = false, false
        stop()
    end

    sales.Refresh = stop
end

sales.defaults = defaults
function sales.Init()
    for key, value in pairs(defaults) do
        if NexusVendorDB[key] == nil then NexusVendorDB[key] = value end
    end
    create(NexusVendorDB)
end
