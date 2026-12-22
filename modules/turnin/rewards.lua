-- Chooses quest rewards, and equips them if asked. Based on AutoTurnIn by Alex Shubert.
local NX = Nexus
local M = NX.TurnIn

local HEIRLOOM = 7
local TOURNAMENT = { [46114] = true, [45724] = true }
local RANGED = { [2] = true, [3] = true, [18] = true }
local JEWELRY = { INVTYPE_FINGER = true, INVTYPE_NECK = true }
local EQUIP_SECONDS = 30

local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 },
    INVTYPE_RANGED = { 16 }, INVTYPE_RANGEDRIGHT = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
}

local function config()
    return NX.DB.turnIn
end

local function any(rules)
    for _, chosen in pairs(rules) do
        if chosen then return true end
    end
    return false
end

-- Returns nil until the client has loaded the item.
local function describe(link)
    if not link then return end
    local name, _, quality, _, _, _, _, _, equip, _, price, class, subclass = C_Item.GetItemInfo(link)
    if not name then return end
    local level = C_Item.GetDetailedItemLevelInfo(link) or 0
    return {
        link = link, equip = equip, price = price or 0, class = class, subclass = subclass,
        id = C_Item.GetItemInfoInstant(link), level = quality == HEIRLOOM and math.huge or level,
    }
end

local function isWantedType(item)
    local rules = config()
    if item.class == Enum.ItemClass.Weapon then
        return not any(rules.weapon) or rules.weapon[tostring(item.subclass)] == true
            or (rules.weapon.ranged and RANGED[item.subclass]) == true
    end
    local armor = rules.armor
    if rules.armorType == "none" and not any(armor) then return true end
    return rules.armorType == tostring(item.subclass) or (armor.shield and item.equip == "INVTYPE_SHIELD")
        or (armor.offhand and item.equip == "INVTYPE_HOLDABLE") or (armor.cloak and item.equip == "INVTYPE_CLOAK")
        or (armor.jewelry and JEWELRY[item.equip]) or false
end

-- 0 means the item is the wrong type.
local function score(item)
    if not isWantedType(item) then return 0 end
    local rules, points = config(), 1000
    for stat, value in pairs(C_Item.GetItemStats(item.link) or {}) do
        if rules.stat[stat] then points = points + 5 * value end
        if rules.secondary[stat] then points = points + value end
    end
    return points
end

--[[
Compares a reward with what you wear.
Returns its points and the slot it belongs in, nil if it is not wanted,
or false if the player has to decide.
]]
local function rate(link)
    local item = describe(link)
    if not item then
        M.rewardsLoading = true
        return false
    end
    if item.equip == "INVTYPE_TRINKET" then
        NX:Print("One reward is a trinket. Choose it yourself.")
        return false
    end
    if item.class ~= Enum.ItemClass.Weapon and item.class ~= Enum.ItemClass.Armor then return nil end
    local slots = SLOTS[item.equip]
    if not slots then return nil end

    local rules = config()
    local typed = item.class == Enum.ItemClass.Weapon and any(rules.weapon)
        or item.class == Enum.ItemClass.Armor and (rules.armorType ~= "none" or any(rules.armor))
    if not typed and not any(rules.stat) and not any(rules.secondary) then
        NX:Print("No reward rules are set. Choose them on the Quest Rewards page.")
        return nil
    end

    local points = score(item)
    if points == 0 then return nil end
    -- An off-hand can't be used with a two-handed weapon.
    if slots[1] == 17 then
        local main = describe(GetInventoryItemLink("player", 16))
        if main and main.equip == "INVTYPE_2HWEAPON" then return nil end
    end

    -- Rings and one-handed weapons replace the weaker of the two.
    local worstSlot, worstPoints, worstLevel
    for index, slot in ipairs(slots) do
        local wornLink = GetInventoryItemLink("player", slot)
        local worn = describe(wornLink)
        if not wornLink then
            if index == 1 or item.equip == "INVTYPE_FINGER" then return points, slot end
        elseif worn and (index == 1 or worn.equip == item.equip) then
            local wornPoints = score(worn)
            if not worstSlot or wornPoints < worstPoints or (wornPoints == worstPoints and worn.level < worstLevel) then
                worstSlot, worstPoints, worstLevel = slot, wornPoints, worn.level
            end
        end
    end
    if worstSlot and points >= worstPoints and item.level >= worstLevel then return points, worstSlot end
    return nil
end

-- Rewards reach the bags a moment after the quest is handed in.
local waiting, equipFrame = {}, nil

function M:StopEquipping()
    waiting = {}
    if equipFrame then equipFrame:UnregisterAllEvents() end
end

local function equipWaiting()
    if InCombatLockdown() then return end
    for itemID, entry in pairs(waiting) do
        if GetTime() > entry.expires then waiting[itemID] = nil end
    end
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local itemID = C_Container.GetContainerItemID(bag, slot)
            local entry = itemID and waiting[itemID]
            if entry then
                waiting[itemID] = nil
                local link = C_Container.GetContainerItemLink(bag, slot)
                NX:Print("Equipping %s.", link)
                C_Item.EquipItemByName(link, entry.slot)
            end
        end
    end
    if not next(waiting) then M:StopEquipping() end
end

local function equipLater(link, slot)
    local itemID = C_Item.GetItemInfoInstant(link)
    if not itemID then return end
    waiting[itemID] = { slot = slot, expires = GetTime() + EQUIP_SECONDS }
    if not equipFrame then
        equipFrame = CreateFrame("Frame")
        equipFrame:SetScript("OnEvent", equipWaiting)
    end
    equipFrame:RegisterEvent("BAG_UPDATE_DELAYED")
    equipFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
end

-- With one item to choose and one given anyway, only the better one for a slot is worn.
local function planEquip(choice)
    local best = {}
    for _, link in ipairs({ choice and GetQuestItemLink("choice", choice) or false,
        GetNumQuestRewards() > 0 and GetQuestItemLink("reward", 1) or false }) do
        if link then
            local item = describe(link)
            local points, slot
            if item and item.equip ~= "INVTYPE_TRINKET" then points, slot = rate(link) end
            if points and slot and (not best[slot] or item.level > best[slot].level) then
                best[slot] = { link = link, level = item.level }
            end
        end
    end
    for slot, item in pairs(best) do equipLater(item.link, slot) end
end

local function handIn(index, mayEquip)
    if config().rewardText then
        local text = GetRewardText()
        if text and text ~= "" then
            local name = UnitName("npc")
            if issecretvalue and issecretvalue(name) then name = nil end
            print(("|cffffd200%s:|r %s"):format(name or "Quest", text))
        end
    end
    if mayEquip and config().autoEquip then planEquip(GetNumQuestChoices() > 0 and index or nil) end
    GetQuestReward(index)
end

local function takeMostValuable(count)
    local best, price = nil, 0
    for index = 1, count do
        local item = describe(GetQuestItemLink("choice", index))
        if not item then
            M.rewardsLoading = true
            return
        end
        if item.price > price then best, price = index, item.price end
    end
    -- Reputation and currency rewards have no price, so the player chooses those.
    if best then handIn(best) end
end

-- Returns true when the rules settled the matter, even if that means leaving it to the player.
local function takeByRules(count)
    local found = {}
    for index = 1, count do
        local points = rate(GetQuestItemLink("choice", index))
        if points == false then return true end
        if points then found[#found + 1] = { index = index, points = points } end
    end
    table.sort(found, function(a, b) return a.points > b.points end)
    if #found == 0 then return false end
    if found[2] and found[1].points == found[2].points then
        NX:Print("Several rewards match equally well. Choose one yourself:")
        for _, reward in ipairs(found) do
            if reward.points == found[1].points then print("  " .. GetQuestItemLink("choice", reward.index)) end
        end
    else
        handIn(found[1].index, true)
    end
    return true
end

function M:ChooseReward()
    local count, rules = GetNumQuestChoices(), config()
    -- The index must be above 0 even when there is nothing to choose.
    if count <= 1 then return handIn(1, true) end

    for index = 1, count do
        local link = GetQuestItemLink("choice", index)
        local itemID = link and C_Item.GetItemInfoInstant(link)
        if index == 1 and TOURNAMENT[itemID] then return handIn(rules.tournament == "writ" and 1 or 2) end
        if itemID and rules.skipArtifactPower and C_Item.IsArtifactPowerItem(itemID) then
            return NX:Print("Left for you, because %s is artifact power.", link)
        end
        if itemID and rules.skipRelics and C_ItemSocketInfo.IsArtifactRelicItem(itemID) then
            return NX:Print("Left for you, because %s is an artifact relic.", link)
        end
    end

    if rules.reward == "value" then
        takeMostValuable(count)
    elseif rules.reward == "rules" and not takeByRules(count) then
        if rules.fallbackToValue then
            NX:Print("No reward matches your rules, so Nexus is taking the most valuable one.")
            takeMostValuable(count)
        else
            NX:Print("No reward matches your rules. Choose one yourself.")
        end
    end
end
