local NX = Nexus
NX.MysteriousFortuneBags = NX.MysteriousFortuneBags or {}
local MF = NX.MysteriousFortuneBags

local BUFF_ID = 1214848
local SATCHELS = {
    [236944] = true,
    [235911] = true,
    [235054] = true,
    [235052] = true,
}

function MF:CanOpen()
    -- Check combat before querying auras, which can be restricted in combat.
    if not self.active or InCombatLockdown() then return false end
    if C_Secrets.ShouldSpellAuraBeSecret(BUFF_ID) then return false end
    return C_UnitAuras.GetPlayerAuraBySpellID(BUFF_ID) ~= nil
end

function MF:Stop()
    if self.timer then
        self.timer:Cancel()
        self.timer = nil
    end
end

local function IsShown(frame)
    return frame and frame:IsShown()
end

-- The sixth value of both functions is never secret, unlike the spell's name.
local function isCasting()
    return select(6, UnitCastingInfo("player")) ~= nil or select(6, UnitChannelInfo("player")) ~= nil
end

function MF:OpenNext()
    if not self:CanOpen() then return end

    -- Item use at a merchant can sell the item. Wait for other item interactions too.
    if IsShown(MerchantFrame) or IsShown(BankFrame) or IsShown(TradeFrame)
        or IsShown(MailFrame) or GetNumLootItems() > 0 or CursorHasItem()
        or UnitIsDeadOrGhost("player") or isCasting() then
        self:Schedule()
        return
    end

    local waiting = false
    for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and SATCHELS[info.itemID] then
                local start, duration, enabled = C_Container.GetContainerItemCooldown(bag, slot)
                if not info.isLocked and enabled ~= 0 and (duration == 0 or start + duration <= GetTime()) then
                    -- Never reuse a queued bag/slot; scan fresh and gate every use.
                    if not self:CanOpen() then return end
                    C_Container.UseContainerItem(bag, slot)
                    -- Throttle unsuccessful opens as well as successful ones.
                    self:Schedule(2)
                    return
                end
                waiting = true
            end
        end
    end
    if waiting then self:Schedule() end
end

function MF:Schedule(delay)
    if not self:CanOpen() then
        self:Stop()
        return
    end
    if self.timer then return end
    self.timer = C_Timer.NewTimer(delay or 1, function()
        self.timer = nil
        self:OpenNext()
    end)
end

function MF:Enable()
    self.active = true
    if not self.frame then
        self.frame = CreateFrame("Frame")
        self.frame:SetScript("OnEvent", function(_, event)
            if event == "PLAYER_REGEN_DISABLED" then
                self:Stop()
            else
                self:Schedule()
            end
        end)
    end
    self.frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    self.frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    self.frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    self.frame:RegisterEvent("BAG_UPDATE_DELAYED")
    self.frame:RegisterUnitEvent("UNIT_AURA", "player")
    self:Schedule()
end

function MF:Disable()
    self.active = nil
    self.frame:UnregisterAllEvents()
    self:Stop()
end

NX:RegisterModule({
    key = "fortuneBags", page = "tweaks", title = "Open Mysterious Satchels",
    option = "automation.mysteriousFortuneBags.enabled", object = MF,
})
