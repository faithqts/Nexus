Nexus = {AutoSell = {}, parts = {deposit={}, quests={}, delves={}, talents={}, routes={}}}
-- Independent namespaces prevent private addon tables from colliding under a single TOC.
local NX = Nexus
local init = CreateFrame("Frame")
init:RegisterEvent("ADDON_LOADED")
init:SetScript("OnEvent", function(self, _, name)
    if name ~= "Nexus" then return end
    self:UnregisterAllEvents()
    NexusVendorDB = NexusVendorDB or {}
    NexusSellList = NexusSellList or {}
    NexusSuiteDB = NexusSuiteDB or {}
    NexusSuiteDB.layout = NexusSuiteDB.layout or {}
end)

-- One bank operation at a time, including deferred item movement.
function NX.BankBusy()
    return NX.withdrawing or NX.goldPending or
        (WarbandAutoDepositAPI and WarbandAutoDepositAPI.GetState() == WarbandAutoDepositAPI.States.DEPOSITING)
end
function NX.WhenBankReady(work, attempt)
    attempt = attempt or 0
    if not BankFrame or not BankFrame:IsShown() then return end
    if not NX.BankBusy() and not CursorHasItem() and not InCombatLockdown() then return work() end
    if attempt < 120 then C_Timer.After(0.25, function() NX.WhenBankReady(work, attempt + 1) end) end
end

function NX:FormatGoldNumber(value)
    local text = ("%.0f"):format(value)
    local changed
    repeat text, changed = text:gsub("^(%d+)(%d%d%d)", "%1,%2") until changed == 0
    return text
end

function NX:FormatGoldCopper(copper, signed)
    local prefix = copper < 0 and "-" or (signed and copper > 0 and "+" or "")
    copper = math.abs(copper)
    return ("%s%s |TInterface\\MoneyFrame\\UI-GoldIcon:12:12|t %d |TInterface\\MoneyFrame\\UI-SilverIcon:12:12|t %d |TInterface\\MoneyFrame\\UI-CopperIcon:12:12|t"):format(
        prefix, self:FormatGoldNumber(math.floor(copper / 10000)), math.floor(copper / 100) % 100, copper % 100)
end

function Nexus_OnCompartmentClick()
    if NX.Settings and not InCombatLockdown() then NX.Settings:Open() end
end
