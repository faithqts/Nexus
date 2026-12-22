-- Sells junk and repairs when a merchant opens.
local NX = Nexus
NX.Merchant = NX.Merchant or {}
local M = NX.Merchant
local junk, repair = {}, {}

local function money(amount)
    return C_CurrencyInfo.GetCoinTextureString(amount)
end

-- AutoSell waits while this is set, because it counts money to confirm its own sales.
local function holdAutoSell()
    M.busy = (M.busy or 0) + 1
    C_Timer.After(0.5, function()
        M.busy = M.busy > 1 and M.busy - 1 or nil
    end)
end

local function junkValue()
    local total = 0
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.quality == Enum.ItemQuality.Poor and not info.hasNoValue then
                total = total + (select(11, C_Item.GetItemInfo(info.hyperlink)) or 0) * info.stackCount
            end
        end
    end
    return total
end

-- Blizzard's own call, so bags you told the game to leave out are respected.
local function sellJunk()
    if not C_MerchantFrame.IsSellAllJunkEnabled() then return end
    local count = C_MerchantFrame.GetNumJunkItems()
    if count == 0 then return end
    local before = junkValue()
    holdAutoSell()
    C_Timer.After(0.5, function()
        local sold = before - junkValue()
        if sold > 0 then NX:Print("Sold junk for %s.", money(sold)) end
    end)
    C_MerchantFrame.SellAllJunkItems()
end

local function repairAll()
    if not CanMerchantRepair() then return end
    local cost, canRepair = GetRepairAllCost()
    if not canRepair or not cost or cost <= 0 then return end
    local useGuild = false
    if CanGuildBankRepair() then
        -- A negative limit means unlimited.
        local limit = GetGuildBankWithdrawMoney() or 0
        useGuild = (GetGuildBankMoney() or 0) >= cost and (limit < 0 or limit >= cost)
    end
    if not useGuild and GetMoney() < cost then
        return NX:Print("Repairs cost %s, which is more than you carry.", money(cost))
    end
    holdAutoSell()
    RepairAllItems(useGuild)
    NX:Print("Repaired for %s%s.", money(cost), useGuild and " from the guild bank" or "")
end

local function addSwitch(object, action)
    local frame
    function object:Enable()
        if NX.TurnIn.legacyActive then return end
        if not frame then
            frame = CreateFrame("Frame")
            frame:SetScript("OnEvent", action)
        end
        frame:RegisterEvent("MERCHANT_SHOW")
    end
    function object:Disable()
        if frame then frame:UnregisterAllEvents() end
    end
end
addSwitch(junk, sellJunk)
addSwitch(repair, repairAll)

NX:RegisterModule({ key = "sellJunk", page = "merchant", title = "Sell junk", option = "merchant.sellJunk", object = junk })
NX:RegisterModule({ key = "autoRepair", page = "merchant", title = "Repair", option = "merchant.repair", object = repair })
