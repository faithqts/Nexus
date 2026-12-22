local NX = Nexus
NX.ClickableBuffs = NX.ClickableBuffs or {}
local CB = NX.ClickableBuffs
local FN = NX.Functions

-- EllesmereUI AuraBuff Reminders' detection/action model, adapted to
-- Nexus's existing tracked-buff set and out-of-combat display contract.

local BUTTON_SPACING = 4
local MAX_PER_ROW = 12
local TEXT_PADDING = 5
local ICON_BORDER_SIZE = 1
local AURA_SCAN_LIMIT = 255
local REFRESH_THROTTLE_SECONDS = 0.5

local isSecretValue = issecretvalue or function()
    return false
end

CB.Buttons = {}
CB.AnchorDisplayName = "Clickable Buffs"
CB.lastRefreshTime = 0
CB.bagCountsDirty = true

local function config()
    return NX.DB.interface.clickableBuffs
end

-- EllesmereUI's raid-buff model: cast spell and applied aura IDs are kept
-- separate, including alternate talent variants of the same group buff.
local RAID_BUFFS = {
    { key = "motw", class = "DRUID", spellID = 1126, spellName = "Mark of the Wild", text = "MotW", auraIDs = { 1126, 432661 } },
    { key = "battle_shout", class = "WARRIOR", spellID = 6673, spellName = "Battle Shout", text = "Battle\nShout", auraIDs = { 6673 }, benefit = "attackPower" },
    { key = "fortitude", class = "PRIEST", spellID = 21562, spellName = "Power Word: Fortitude", text = "Fort", auraIDs = { 21562 } },
    { key = "intellect", class = "MAGE", spellID = 1459, spellName = "Arcane Intellect", text = "Arcane\nIntellect", auraIDs = { 1459, 432778 }, benefit = "intellect" },
    {
        key = "bronze",
        class = "EVOKER",
        spellID = 364342,
        spellName = "Blessing of the Bronze",
        text = "Bronze",
        auraIDs = { 381732, 381741, 381746, 381748, 381749, 381750, 381751, 381752, 381753, 381754, 381756, 381757, 381758 },
    },
    { key = "skyfury", class = "SHAMAN", spellID = 462854, spellName = "Skyfury", text = "Skyfury", auraIDs = { 462854 } },
}

local PLAYER_AURAS = {
    {
        key = "devotion_aura",
        class = "PALADIN",
        spellID = 465,
        spellName = "Devotion Aura",
        text = "Devotion\nAura",
        auraIDs = { 465, 32223, 317920 },
        instanceAuraIDs = { 465 },
    },
}

local SHAMAN_IMBUES = {
    { spellID = 318038, spellName = "Flametongue Weapon", text = "Flametongue\nWeapon", enchantIDs = { 5400 } },
    { spellID = 33757, spellName = "Windfury Weapon", text = "Windfury\nWeapon", enchantIDs = { 5401 } },
}

local PALADIN_RITES = {
    { spellID = 433583, spellName = "Rite of Adjuration", text = "Adjuration", enchantIDs = { 7144 } },
    { spellID = 433568, spellName = "Rite of Sanctification", text = "Sanctification", enchantIDs = { 7143 } },
}

local ROGUE_POISONS = {
    { spellID = 2823, spellName = "Deadly Poison", text = "Deadly\nPoison", category = "lethal" },
    { spellID = 381664, spellName = "Amplifying Poison", text = "Amplifying\nPoison", category = "lethal" },
    { spellID = 315584, spellName = "Instant Poison", text = "Instant\nPoison", category = "lethal" },
    { spellID = 8679, spellName = "Wound Poison", text = "Wound\nPoison", category = "lethal" },
    { spellID = 5761, spellName = "Numbing Poison", text = "Numbing\nPoison", category = "nonlethal" },
    { spellID = 381637, spellName = "Atrophic Poison", text = "Atrophic\nPoison", category = "nonlethal" },
    { spellID = 3408, spellName = "Crippling Poison", text = "Crippling\nPoison", category = "nonlethal" },
}

local DRAGON_TEMPERED_BLADES_SPELL_ID = 381801

local FLASKS = {
    { spellID = 1239755, spellName = "Haranir Phial of Ingenuity", text = "Ingenuity", itemIDs = { 241313 } },
    { spellID = 1236763, spellName = "Haranir Phial of Perception", text = "Perception", itemIDs = { 241317 } },
    { spellID = 1236767, spellName = "Haranir Phial of Finesse", text = "Finesse", itemIDs = { 241311 } },
    { spellID = 1235110, spellName = "Flask of the Blood Knights", text = "Haste", itemIDs = { 241324, 241325, 245931, 245930 } },
    { spellID = 1235108, spellName = "Flask of the Magisters", text = "Mastery", itemIDs = { 241322, 241323, 245933, 245932 } },
    { spellID = 1235111, spellName = "Flask of the Shattered Sun", text = "Crit", itemIDs = { 241326, 241327, 245929, 245928 } },
    { spellID = 1235057, spellName = "Flask of Thalassian Resistance", text = "Vers", itemIDs = { 241320, 241321, 245926, 245927 } },
}

-- Every aura that counts as a flask, including older ones.
local FLASK_AURA_IDS = {
    1239355, 1235113, 1235114, 1235115, 1235116,
    432473, 432021, 431974, 431973, 431972, 431971,
}
for _, flask in ipairs(FLASKS) do FLASK_AURA_IDS[#FLASK_AURA_IDS + 1] = flask.spellID end
for _, poison in ipairs(ROGUE_POISONS) do poison.auraIDs = { poison.spellID } end

local FOODS = {
    { itemID = 242273, spellName = "Blooming Feast", text = "Stat" },
    { itemID = 255846, spellName = "Harandar Celebration", text = "Primary" },
    { itemID = 242272, spellName = "Quel'dorei Medley", text = "Stat" },
    { itemID = 255845, spellName = "Silvermoon Parade", text = "Primary" },
    { itemID = 242275, spellName = "Royal Roast", text = "Primary" },
    { itemID = 255847, spellName = "Impossibly Royal Roast", text = "Primary" },
    { itemID = 255848, spellName = "Flora Frenzy", text = "Stat" },
    { itemID = 242274, spellName = "Champion's Bento", text = "Stat" },
    { itemID = 242745, spellName = "Hearty Blooming Feast", text = "Hearty\nStat" },
    { itemID = 266996, spellName = "Hearty Harandar Celebration", text = "Hearty\nPrimary" },
    { itemID = 242744, spellName = "Hearty Quel'dorei Medley", text = "Hearty\nStat" },
    { itemID = 266986, spellName = "Hearty Quel'dorei Medley", text = "Hearty\nStat" },
    { itemID = 266985, spellName = "Hearty Silvermoon Parade", text = "Hearty\nPrimary" },
    { itemID = 242747, spellName = "Hearty Royal Roast", text = "Hearty\nPrimary" },
    { itemID = 268679, spellName = "Hearty Impossibly Royal Roast", text = "Hearty\nPrimary" },
    { itemID = 267000, spellName = "Hearty Flora Frenzy", text = "Hearty\nStat" },
    { itemID = 268680, spellName = "Hearty Flora Frenzy", text = "Hearty\nStat" },
    { itemID = 242746, spellName = "Hearty Champion's Bento", text = "Hearty\nStat" },
}

local WEAPON_ENCHANT_ITEMS = {
    { itemID = 237367, spellName = "Refulgent Weightstone", weaponType = "BLUNT" },
    { itemID = 237369, spellName = "Refulgent Weightstone", weaponType = "BLUNT" },
    { itemID = 237370, spellName = "Refulgent Whetstone", weaponType = "BLADED" },
    { itemID = 237371, spellName = "Refulgent Whetstone", weaponType = "BLADED" },
    { itemID = 237372, spellName = "Refulgent Razorstone", weaponType = "BLADED" },
    { itemID = 257749, spellName = "Laced Zoomshots", weaponType = "RANGED" },
    { itemID = 257750, spellName = "Laced Zoomshots", weaponType = "RANGED" },
    { itemID = 257751, spellName = "Weighted Boomshots", weaponType = "RANGED" },
    { itemID = 257752, spellName = "Weighted Boomshots", weaponType = "RANGED" },
    { itemID = 243733, spellName = "Thalassian Phoenix Oil", weaponType = "NEUTRAL" },
    { itemID = 243734, spellName = "Thalassian Phoenix Oil", weaponType = "NEUTRAL" },
    { itemID = 243735, spellName = "Oil of Dawn", weaponType = "NEUTRAL" },
    { itemID = 243736, spellName = "Oil of Dawn", weaponType = "NEUTRAL" },
    { itemID = 243737, spellName = "Smuggler's Enchanted Edge", weaponType = "NEUTRAL" },
    { itemID = 243738, spellName = "Smuggler's Enchanted Edge", weaponType = "NEUTRAL" },
    { itemID = 222503, spellName = "Ironclaw Whetstone", weaponType = "BLADED" },
}

-- Kept as an array for compatibility with callers that inspected the original
-- Nexus list; named collections expose the new category-aware model as well.
CB.tracked_spells_items = {}
for _, collection in ipairs({ RAID_BUFFS, PLAYER_AURAS, SHAMAN_IMBUES, PALADIN_RITES, ROGUE_POISONS, FLASKS, FOODS, WEAPON_ENCHANT_ITEMS }) do
    for _, entry in ipairs(collection) do
        CB.tracked_spells_items[#CB.tracked_spells_items + 1] = entry
    end
end
CB.tracked_spells_items.raidBuffs = RAID_BUFFS
CB.tracked_spells_items.playerAuras = PLAYER_AURAS
CB.tracked_spells_items.shamanImbues = SHAMAN_IMBUES
CB.tracked_spells_items.paladinRites = PALADIN_RITES
CB.tracked_spells_items.roguePoisons = ROGUE_POISONS
CB.tracked_spells_items.flasks = FLASKS
CB.tracked_spells_items.foods = FOODS
CB.tracked_spells_items.weaponEnchants = WEAPON_ENCHANT_ITEMS

local BUFF_BENEFICIARIES = {
    intellect = {
        MAGE = true, WARLOCK = true, PRIEST = true, DRUID = true,
        SHAMAN = true, MONK = true, EVOKER = true, PALADIN = true,
    },
    attackPower = {
        WARRIOR = true, ROGUE = true, HUNTER = true, DEATHKNIGHT = true,
        PALADIN = true, MONK = true, DRUID = true, DEMONHUNTER = true, SHAMAN = true,
    },
}

local function IsSpellKnownForPlayer(spellID)
    return C_SpellBook.IsSpellKnown(spellID)
end

local function AurasAreRestricted()
    return C_Secrets.ShouldAurasBeSecret()
end

-- Returns hasAura, verifiable. An unreadable aura never becomes a false
-- "missing" reminder; this is the important Midnight behavior from EUI.
local function GetUnitAuraState(unit, spellIDs)
    local verifiable = true
    local isPlayer = UnitIsUnit(unit, "player")
    for _, spellID in ipairs(spellIDs) do
        if C_Secrets.ShouldSpellAuraBeSecret(spellID) then
            verifiable = false
        else
            local aura
            if isPlayer then
                aura = C_UnitAuras.GetPlayerAuraBySpellID(spellID)
            else
                aura = C_UnitAuras.GetUnitAuraBySpellID(unit, spellID)
            end
            if aura ~= nil then
                if not isSecretValue(aura) then return true, true end
                verifiable = false
            end
        end
    end
    return false, verifiable
end

local function UnitCanReceiveRaidBuff(unit, benefit)
    if not benefit then
        return true
    end

    local _, class = UnitClass(unit)
    if class == nil or isSecretValue(class) then
        return false
    end

    local classSet = BUFF_BENEFICIARIES[benefit]
    if not classSet or not classSet[class] then
        return false
    end

    local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit)
    if role ~= nil and not isSecretValue(role) then
        if benefit == "intellect" then
            if (class == "PALADIN" or class == "MONK") and (role == "DAMAGER" or role == "TANK") then
                return false
            end
            if class == "DRUID" and role == "TANK" then
                return false
            end
        elseif benefit == "attackPower" and role == "HEALER" then
            if class == "PALADIN" or class == "MONK" or class == "DRUID" or class == "SHAMAN" then
                return false
            end
        end
    end

    return true
end

local function UnitIsAvailableForBuff(unit)
    if not UnitExists(unit) or not UnitIsConnected(unit) or UnitIsDeadOrGhost(unit) then
        return false
    end

    if UnitIsUnit(unit, "player") then
        return true
    end

    if UnitInRange then
        local inRange, checked = UnitInRange(unit)
        if not isSecretValue(inRange) and not isSecretValue(checked) and checked then
            return inRange == true
        end
    end

    if UnitIsVisible then
        local visible = UnitIsVisible(unit)
        if not isSecretValue(visible) then
            return visible == true
        end
    end

    return true
end

local function GetRaidBuffCoverage(entry)
    local have, total = 0, 0

    local function CheckUnit(unit)
        if not UnitIsAvailableForBuff(unit) or not UnitCanReceiveRaidBuff(unit, entry.benefit) then
            return
        end

        local hasAura, verifiable = GetUnitAuraState(unit, entry.auraIDs)
        if not verifiable then
            return
        end

        total = total + 1
        if hasAura then
            have = have + 1
        end
    end

    if IsInRaid and IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            CheckUnit("raid" .. i)
        end
    elseif IsInGroup and IsInGroup() then
        CheckUnit("player")
        for i = 1, GetNumSubgroupMembers() do
            CheckUnit("party" .. i)
        end
    else
        CheckUnit("player")
    end

    return have, total
end

local function RebuildBagCounts()
    CB.bagCounts = CB.bagCounts or {}
    wipe(CB.bagCounts)
    CB.bagCountsDirty = false
    for bag = 0, 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                CB.bagCounts[info.itemID] = (CB.bagCounts[info.itemID] or 0) + (info.stackCount or 1)
            end
        end
    end
end

local function GetBagItemCount(itemID)
    if CB.bagCountsDirty then RebuildBagCounts() end
    return CB.bagCounts[itemID] or 0
end

local function FindOwnedItem(itemIDs)
    if type(itemIDs) ~= "table" then
        return nil
    end

    for _, itemID in ipairs(itemIDs) do
        if GetBagItemCount(itemID) > 0 then
            return itemID
        end
    end
    return nil
end

local function GetWeaponEnchant(slotID)
    local info = C_PaperDollInfo.GetTemporaryEnchantmentInfo(slotID)
    return { active = info ~= nil, enchantID = info and info.enchantID }
end

local BLADED_WEAPONS = {}
local BLUNT_WEAPONS = {}
local RANGED_WEAPONS = {}
do
    local weapon = (Enum and Enum.ItemWeaponSubclass) or {}
    local function Add(target, ...)
        for i = 1, select("#", ...) do
            local value = select(i, ...)
            if value ~= nil then
                target[value] = true
            end
        end
    end

    Add(BLADED_WEAPONS, weapon.Axe1H, weapon.Axe2H, weapon.Sword1H, weapon.Sword2H, weapon.Dagger, weapon.Polearm, weapon.Warglaive)
    Add(BLUNT_WEAPONS, weapon.Mace1H, weapon.Mace2H, weapon.Staff, weapon.Fist)
    Add(RANGED_WEAPONS, weapon.Bow, weapon.Gun, weapon.Crossbow, weapon.Wand)
end

local function GetWeaponCategory(slotID)
    local itemID = GetInventoryItemID and GetInventoryItemID("player", slotID)
    if not itemID then
        return nil
    end

    local _, _, _, equipLoc, _, classID, subClassID = C_Item.GetItemInfoInstant(itemID)
    local weaponClass = (Enum and Enum.ItemClass and Enum.ItemClass.Weapon) or 2
    if classID ~= weaponClass or equipLoc == "INVTYPE_SHIELD" or equipLoc == "INVTYPE_HOLDABLE" then
        return nil
    end

    if BLADED_WEAPONS[subClassID] then return "BLADED" end
    if BLUNT_WEAPONS[subClassID] then return "BLUNT" end
    if RANGED_WEAPONS[subClassID] then return "RANGED" end
    return "NEUTRAL"
end

local function FindOwnedWeaponEnchant(category)
    if not category then
        return nil
    end

    for _, entry in ipairs(WEAPON_ENCHANT_ITEMS) do
        if (entry.weaponType == "NEUTRAL" or entry.weaponType == category) and GetBagItemCount(entry.itemID) > 0 then
            return entry
        end
    end
    return nil
end

local function EnchantMatches(enchantID, enchantIDs)
    if not enchantID or type(enchantIDs) ~= "table" then
        return false
    end

    for _, wantedID in ipairs(enchantIDs) do
        if enchantID == wantedID then
            return true
        end
    end
    return false
end

local function GetSpellVisual(spellID, fallbackName)
    return C_Spell.GetSpellName(spellID) or fallbackName, C_Spell.GetSpellTexture(spellID) or 134400
end

local function GetItemVisual(itemID, fallbackName)
    return C_Item.GetItemNameByID(itemID) or fallbackName, C_Item.GetItemIconByID(itemID) or 134400
end

local function ShouldSuppressReminders()
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then
        return true
    end
    if IsResting and IsResting() then
        return true
    end
    if UnitInVehicle and UnitInVehicle("player") then
        return true
    end
    if IsMounted and IsFlying and IsMounted() and IsFlying() then
        return true
    end
    return false
end

function CB:GetButtonSize()
    return FN:ClampNumber(config().iconSize, 24, 96)
end

function CB:GetTextSize()
    return FN:ClampNumber(config().textSize, 10, 32)
end

function CB:GetIconZoomPct()
    return FN:ClampNumber(config().iconZoomPct, 0, 100)
end

local function ApplyTextureZoom(texture, zoomPct)
    if not texture or not texture.SetTexCoord then
        return
    end

    local pct = tonumber(zoomPct) or 0
    if pct < 0 then pct = 0 end
    if pct > 100 then pct = 100 end

    local zoomFactor = 1 + (pct / 100)
    local margin = (1 - (1 / zoomFactor)) * 0.5
    texture:SetTexCoord(margin, 1 - margin, margin, 1 - margin)
end

local function EnsureFlashAnimation(btn)
    if not btn or btn._nxFlashAnim then
        return
    end

    local ag = btn:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")

    local alpha = ag:CreateAnimation("Alpha")
    alpha:SetFromAlpha(1)
    alpha:SetToAlpha(0.35)
    alpha:SetDuration(0.55)
    alpha:SetSmoothing("IN_OUT")

    btn._nxFlashAnim = ag
end

function CB:SetButtonFlashing(btn, enabled)
    if not btn then
        return
    end

    if enabled then
        EnsureFlashAnimation(btn)
        if btn._nxFlashAnim and not btn._nxFlashAnim:IsPlaying() then
            btn._nxFlashAnim:Play()
        end
        return
    end

    if btn._nxFlashAnim and btn._nxFlashAnim:IsPlaying() then
        btn._nxFlashAnim:Stop()
    end
    btn:SetAlpha(1)
end

function CB:ApplyAnchorPoint()
    if self.Anchor then NX.PlaceAnchor(self.Anchor, config(), self.AnchorDisplayName) end
end

function CB:IsEnabled()
    return NX:IsModuleEnabled("buffs")
end

function CB:GetAnchorBaseSize()
    local buttonSize = self:GetButtonSize()
    local height = buttonSize + TEXT_PADDING + self:GetTextSize()
    local width = buttonSize
    return FN:ClampAnchorSize(width, height)
end

function CB:HideAll()
    local inCombat = InCombatLockdown and InCombatLockdown()

    if self.Anchor then
        if inCombat then
            self.Anchor:SetAlpha(0)
            self._hiddenViaCombat = true
        else
            self.Anchor:Hide()
        end
    end

    for _, btn in ipairs(self.Buttons) do
        self:SetButtonFlashing(btn, false)
        if not inCombat then
            btn:SetAttribute("nx-ooc-shown", false)
            btn:Hide()
        end
    end
end

function CB:EnsureAnchor()
    if self.Anchor then
        self:ApplyAnchorPoint()
        return self.Anchor
    end

    local baseWidth, baseHeight = self:GetAnchorBaseSize()
    local anchor = FN:CreateAnchorFrame(UIParent, baseWidth, baseHeight)
    self.Anchor = anchor
    self:ApplyAnchorPoint()
    return anchor
end

local function InRealInstancedContent()
    if not IsInInstance then
        return false
    end

    local inInstance, instanceType = IsInInstance()
    return inInstance and (instanceType == "party" or instanceType == "raid" or instanceType == "scenario"
        or instanceType == "arena" or instanceType == "pvp")
end

local function PlayerHasFlask()
    -- As in EllesmereUI, an unreadable consumable state is treated as present.
    if AurasAreRestricted() then
        return true
    end
    local hasAura, verifiable = GetUnitAuraState("player", FLASK_AURA_IDS)
    return hasAura or not verifiable
end

local function PlayerHasWellFed()
    if AurasAreRestricted() or not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then
        return true
    end

    local sawReadableIcon = false
    for index = 1, AURA_SCAN_LIMIT do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, "HELPFUL")
        if not ok then
            return true
        end
        if not aura then
            break
        end
        if isSecretValue(aura) then
            return true
        end

        local icon = aura.icon
        if icon ~= nil and not isSecretValue(icon) then
            sawReadableIcon = true
            if icon == 136000 then
                return true
            end
        end
    end

    return not sawReadableIcon
end

local function NewSpellEntry(source)
    return {
        actionType = "spell",
        spellID = source.spellID,
        spellName = source.spellName,
        text = source.text,
    }
end

local function NewItemEntry(source, itemID)
    return {
        actionType = "item",
        itemID = itemID or source.itemID,
        spellID = source.spellID,
        spellName = source.spellName,
        text = source.text,
    }
end

function CB:BuildVisibilityState()
    return {
        weaponEnchants = { [16] = GetWeaponEnchant(16), [17] = GetWeaponEnchant(17) },
        mainWeaponCategory = GetWeaponCategory(16),
        offWeaponCategory = GetWeaponCategory(17),
        aurasRestricted = AurasAreRestricted(),
    }
end

function CB:BuildVisibleEntries()
    local visible = {}
    local _, playerClass = UnitClass("player")
    local state = self:BuildVisibilityState()

    -- Provider view: remind for the player's own raid buff when any reachable
    -- beneficiary is missing it, not merely when the player is missing it.
    for _, entry in ipairs(RAID_BUFFS) do
        if entry.class == playerClass and IsSpellKnownForPlayer(entry.spellID) then
            local have, total = GetRaidBuffCoverage(entry)
            if total > 0 and have < total then
                local reminder = NewSpellEntry(entry)
                reminder.groupHave = have
                reminder.groupTotal = total
                visible[#visible + 1] = reminder
            end
        end
    end

    for _, entry in ipairs(PLAYER_AURAS) do
        if entry.class == playerClass and IsSpellKnownForPlayer(entry.spellID) then
            local auraIDs = (InRealInstancedContent() and entry.instanceAuraIDs) or entry.auraIDs
            local hasAura, verifiable = GetUnitAuraState("player", auraIDs)
            if verifiable and not hasAura then
                visible[#visible + 1] = NewSpellEntry(entry)
            end
        end
    end

    if playerClass == "ROGUE" then
        local active = { lethal = 0, nonlethal = 0 }
        local known = { lethal = 0, nonlethal = 0 }
        local firstMissing = {}
        local unverifiable = {}

        for _, poison in ipairs(ROGUE_POISONS) do
            if IsSpellKnownForPlayer(poison.spellID) then
                local category = poison.category
                known[category] = known[category] + 1
                local hasAura, verifiable = GetUnitAuraState("player", poison.auraIDs)
                if not verifiable then
                    unverifiable[category] = true
                elseif hasAura then
                    active[category] = active[category] + 1
                elseif not firstMissing[category] then
                    firstMissing[category] = poison
                end
            end
        end

        local required = IsSpellKnownForPlayer(DRAGON_TEMPERED_BLADES_SPELL_ID) and 2 or 1
        for _, category in ipairs({ "lethal", "nonlethal" }) do
            local needed = math.min(known[category], required)
            if not unverifiable[category] and active[category] < needed and firstMissing[category] then
                visible[#visible + 1] = NewSpellEntry(firstMissing[category])
            end
        end
    elseif playerClass == "SHAMAN" then
        if state.mainWeaponCategory or state.offWeaponCategory then
            for _, imbue in ipairs(SHAMAN_IMBUES) do
                if IsSpellKnownForPlayer(imbue.spellID) then
                    local found = EnchantMatches(state.weaponEnchants[16].enchantID, imbue.enchantIDs)
                        or EnchantMatches(state.weaponEnchants[17].enchantID, imbue.enchantIDs)
                    if not found then
                        visible[#visible + 1] = NewSpellEntry(imbue)
                    end
                end
            end
        end
    elseif playerClass == "PALADIN" and state.mainWeaponCategory and not state.weaponEnchants[16].active then
        -- Rites are mutually exclusive; EllesmereUI presents the first known
        -- option rather than showing two buttons for the same empty hand.
        for _, rite in ipairs(PALADIN_RITES) do
            if IsSpellKnownForPlayer(rite.spellID) then
                visible[#visible + 1] = NewSpellEntry(rite)
                break
            end
        end
    end

    if not state.aurasRestricted then
        if not PlayerHasFlask() then
            for _, flask in ipairs(FLASKS) do
                local itemID = FindOwnedItem(flask.itemIDs)
                if itemID then
                    visible[#visible + 1] = NewItemEntry(flask, itemID)
                    break
                end
            end
        end

        if not PlayerHasWellFed() then
            for _, food in ipairs(FOODS) do
                if GetBagItemCount(food.itemID) > 0 then
                    visible[#visible + 1] = NewItemEntry(food)
                    break
                end
            end
        end
    end

    local hasClassImbue = false
    for _, entry in ipairs(SHAMAN_IMBUES) do
        if IsSpellKnownForPlayer(entry.spellID) then
            hasClassImbue = true
            break
        end
    end
    if not hasClassImbue then
        for _, entry in ipairs(PALADIN_RITES) do
            if IsSpellKnownForPlayer(entry.spellID) then
                hasClassImbue = true
                break
            end
        end
    end

    if not hasClassImbue then
        for _, slotID in ipairs({ 16, 17 }) do
            local category = slotID == 16 and state.mainWeaponCategory or state.offWeaponCategory
            local enchant = state.weaponEnchants[slotID]
            if category and enchant and not enchant.active then
                local item = FindOwnedWeaponEnchant(category)
                if item then
                    visible[#visible + 1] = {
                        actionType = "macro",
                        macroText = "/use item:" .. tostring(item.itemID) .. "\n/use " .. tostring(slotID),
                        itemID = item.itemID,
                        spellName = item.spellName,
                        text = slotID == 16 and "Main Hand" or "Off Hand",
                    }
                end
            end
        end
    end

    return visible
end

function CB:EnsureButton(index)
    local btn = self.Buttons[index]
    if btn then
        return btn
    end

    btn = CreateFrame("Button", nil, self.Anchor, "SecureActionButtonTemplate,SecureHandlerStateTemplate")
    btn:SetSize(self:GetButtonSize(), self:GetButtonSize())
    btn:EnableMouse(true)
    btn:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    btn:SetAttribute("useOnKeyDown", false)
    btn:SetAttribute("nx-ooc-shown", false)
    btn:SetAttribute("_onstate-combatlock", [[
        if newstate == "1" then
            self:SetAttribute("*type1", nil)
            self:Hide()
        else
            self:SetAttribute("*type1", self:GetAttribute("nx-ooc-type1"))
            if self:GetAttribute("nx-ooc-shown") then
                self:Show()
            else
                self:Hide()
            end
        end
    ]])
    if RegisterStateDriver then
        RegisterStateDriver(btn, "combatlock", "[combat] 1; 0")
    end

    if btn.SetPassThroughButtons then
        if securecallfunction then
            securecallfunction(btn.SetPassThroughButtons, btn, "RightButton", "MiddleButton")
        else
            btn:SetPassThroughButtons("RightButton", "MiddleButton")
        end
    end

    btn.BorderTop = btn:CreateTexture(nil, "BORDER")
    btn.BorderTop:SetColorTexture(0, 0, 0, 1)
    btn.BorderTop:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    btn.BorderTop:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, 0)
    btn.BorderTop:SetHeight(ICON_BORDER_SIZE)

    btn.BorderBottom = btn:CreateTexture(nil, "BORDER")
    btn.BorderBottom:SetColorTexture(0, 0, 0, 1)
    btn.BorderBottom:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
    btn.BorderBottom:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
    btn.BorderBottom:SetHeight(ICON_BORDER_SIZE)

    btn.BorderLeft = btn:CreateTexture(nil, "BORDER")
    btn.BorderLeft:SetColorTexture(0, 0, 0, 1)
    btn.BorderLeft:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    btn.BorderLeft:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
    btn.BorderLeft:SetWidth(ICON_BORDER_SIZE)

    btn.BorderRight = btn:CreateTexture(nil, "BORDER")
    btn.BorderRight:SetColorTexture(0, 0, 0, 1)
    btn.BorderRight:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, 0)
    btn.BorderRight:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
    btn.BorderRight:SetWidth(ICON_BORDER_SIZE)

    btn.Icon = btn:CreateTexture(nil, "BACKGROUND")
    btn.Icon:SetPoint("TOPLEFT", btn, "TOPLEFT", ICON_BORDER_SIZE, -ICON_BORDER_SIZE)
    btn.Icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -ICON_BORDER_SIZE, ICON_BORDER_SIZE)
    ApplyTextureZoom(btn.Icon, self:GetIconZoomPct())

    btn.Text = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    btn.Text:SetPoint("TOP", btn, "BOTTOM", 0, -TEXT_PADDING)
    btn.Text:SetTextColor(1, 1, 1, 1)
    FN:ApplyAddonFont(btn.Text, self:GetTextSize(), "OUTLINE")
    btn.Text:SetShadowColor(0, 0, 0, 1)
    btn.Text:SetShadowOffset(1, -1)

    btn:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()

        local entry = self.entry
        if not entry then
            GameTooltip:Hide()
            return
        end

        local usedNativeTooltip = false
        if entry.itemID and GameTooltip.SetItemByID then
            GameTooltip:SetItemByID(entry.itemID)
            usedNativeTooltip = true
        elseif entry.spellID and GameTooltip.SetSpellByID then
            GameTooltip:SetSpellByID(entry.spellID)
            usedNativeTooltip = true
        end

        if not usedNativeTooltip then
            GameTooltip:AddLine(entry.spellName or entry.text or "Unknown", 1, 1, 1, true)
        end
        if entry.groupTotal then
            GameTooltip:AddLine(string.format("Group coverage: %d/%d", entry.groupHave or 0, entry.groupTotal), 0.8, 0.8, 0.8)
        end
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)

    self.Buttons[index] = btn
    return btn
end

function CB:ApplyButtonEntry(btn, entry)
    if not btn or not entry then
        return
    end

    local label = entry.text or entry.spellName or "Buff"
    local displayName, icon
    local textSize = self:GetTextSize()

    if entry.itemID then
        displayName, icon = GetItemVisual(entry.itemID, entry.spellName)
    else
        displayName, icon = GetSpellVisual(entry.spellID, entry.spellName)
    end

    btn.entry = entry
    entry.spellName = displayName or entry.spellName
    btn.Text:SetText(label)

    FN:ApplyAddonFont(btn.Text, textSize, "OUTLINE")

    btn.Icon:SetTexture(icon)
    ApplyTextureZoom(btn.Icon, self:GetIconZoomPct())

    btn:SetAttribute("*type1", nil)
    btn:SetAttribute("*spell1", nil)
    btn:SetAttribute("*item1", nil)
    btn:SetAttribute("*macrotext1", nil)
    btn:SetAttribute("unit", nil)

    local actionType = entry.actionType
    if actionType == "spell" and entry.spellID then
        btn:SetAttribute("*spell1", entry.spellID)
        btn:SetAttribute("unit", "player")
    elseif actionType == "item" and entry.itemID then
        btn:SetAttribute("*item1", "item:" .. tostring(entry.itemID))
    elseif actionType == "macro" and entry.macroText then
        btn:SetAttribute("*macrotext1", entry.macroText)
    else
        actionType = nil
    end

    btn:SetAttribute("nx-ooc-type1", actionType)
    btn:SetAttribute("*type1", actionType)
    btn:SetAttribute("nx-ooc-shown", true)
    self:SetButtonFlashing(btn, config().flashMissing)
    btn:Show()
end

function CB:LayoutButtons(visibleEntries)
    local count = #visibleEntries
    local perRow = MAX_PER_ROW
    local buttonSize = self:GetButtonSize()
    local textSize = self:GetTextSize()
    local rows = math.max(1, math.ceil(math.max(count, 1) / perRow))
    local rowStride = buttonSize + TEXT_PADDING + textSize + BUTTON_SPACING
    local maxCols = math.min(perRow, math.max(count, 1))
    local width = (maxCols * buttonSize) + ((maxCols - 1) * BUTTON_SPACING)
    local height = (rows * (buttonSize + TEXT_PADDING + textSize)) + ((rows - 1) * BUTTON_SPACING)
    width, height = FN:ClampAnchorSize(width, height)

    FN:SetAnchorSize(self.Anchor, width, height)

    for i, entry in ipairs(visibleEntries) do
        local btn = self:EnsureButton(i)
        self:ApplyButtonEntry(btn, entry)

        local row = math.floor((i - 1) / perRow)
        local rowIndex = ((i - 1) % perRow) + 1
        local rowFirst = (row * perRow) + 1
        local rowRemaining = count - rowFirst + 1
        local rowCount = math.min(perRow, rowRemaining)
        local rowWidth = (rowCount * buttonSize) + ((rowCount - 1) * BUTTON_SPACING)
        local rowStartX = (width - rowWidth) * 0.5
        local x = rowStartX + ((rowIndex - 1) * (buttonSize + BUTTON_SPACING))
        local y = -row * rowStride

        btn:ClearAllPoints()
        btn:SetSize(buttonSize, buttonSize)
        btn:SetPoint("TOPLEFT", self.Anchor, "TOPLEFT", x, y)
    end

    for i = count + 1, #self.Buttons do
        self:SetButtonFlashing(self.Buttons[i], false)
        if not (InCombatLockdown and InCombatLockdown()) then
            self.Buttons[i]:SetAttribute("nx-ooc-shown", false)
            self.Buttons[i]:Hide()
        end
    end
end

function CB:UpdateAll()
    if InCombatLockdown() or not self:IsEnabled() or not FN:PassesCommonNonCombatRules() then
        self:HideAll()
        return
    end

    if self._hiddenViaCombat then
        self._hiddenViaCombat = false
        self.Anchor:SetAlpha(1)
    end

    local visibleEntries = ShouldSuppressReminders() and {} or self:BuildVisibleEntries()
    if #visibleEntries == 0 then
        self:HideAll()
        return
    end

    self:EnsureAnchor()
    self:LayoutButtons(visibleEntries)
    self.Anchor:Show()
end

function CB:CanProvideRaidBuff()
    if not self:IsEnabled() or self.inCombat or self.restricted or (InCombatLockdown and InCombatLockdown()) then
        return false
    end
    if FN:InRestrictiveEnvironment() or FN:IsMythicPlusChallengeActive() then return false end

    local _, playerClass = UnitClass("player")
    for _, entry in ipairs(RAID_BUFFS) do
        if entry.class == playerClass and IsSpellKnownForPlayer(entry.spellID) then
            return true
        end
    end
    return false
end

local groupUnits = {}
for index = 1, 4 do groupUnits["party" .. index] = true end
for index = 1, 40 do groupUnits["raid" .. index] = true end

-- Only gained or lost auras can change a reminder, not refreshed ones.
local function onAura(_, _, unit, info)
    if InCombatLockdown() or isSecretValue(unit) or (unit ~= "player" and not groupUnits[unit]) then return end
    if info and not isSecretValue(info) and not info.isFullUpdate
        and not info.addedAuras and not info.removedAuraInstanceIDs then
        return
    end
    CB:RequestRefresh()
end

function CB:UpdateAuraRegistration()
    local frame = self._auraFrame
    frame:UnregisterAllEvents()
    if not self:IsEnabled() or self.inCombat or self.restricted then return end
    if IsInGroup() and self:CanProvideRaidBuff() then
        -- Provider reminders need party/raid aura changes for coverage checks.
        frame:RegisterEvent("UNIT_AURA")
    else
        frame:RegisterUnitEvent("UNIT_AURA", "player")
    end
end

function CB:RequestRefresh()
    if self.refreshQueued then return end
    self.refreshQueued = true
    local wait = REFRESH_THROTTLE_SECONDS - (GetTime() - self.lastRefreshTime)
    C_Timer.After(math.max(0, wait), function()
        CB.refreshQueued = false
        CB.lastRefreshTime = GetTime()
        CB:UpdateAll()
    end)
end

local EVENTS = {
    "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "BAG_UPDATE_DELAYED",
    "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED", "GROUP_ROSTER_UPDATE",
    "ZONE_CHANGED_NEW_AREA", "PLAYER_UPDATE_RESTING", "PLAYER_DEAD", "PLAYER_ALIVE", "WEAPON_ENCHANT_CHANGED",
    "CHALLENGE_MODE_START", "CHALLENGE_MODE_COMPLETED", "CHALLENGE_MODE_RESET",
    "ENCOUNTER_START", "ENCOUNTER_END",
}
local UNIT_EVENTS = {
    "PLAYER_SPECIALIZATION_CHANGED", "UNIT_INVENTORY_CHANGED", "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE",
}
local AURA_EVENTS = {
    PLAYER_ENTERING_WORLD = true, SPELLS_CHANGED = true, PLAYER_TALENT_UPDATE = true,
    TRAIT_CONFIG_UPDATED = true, GROUP_ROSTER_UPDATE = true, PLAYER_SPECIALIZATION_CHANGED = true,
    ZONE_CHANGED_NEW_AREA = true,
}

local function onEvent(_, event)
    if event == "PLAYER_REGEN_DISABLED" or event == "ENCOUNTER_START" or event == "CHALLENGE_MODE_START" then
        if event == "PLAYER_REGEN_DISABLED" then CB.inCombat = true else CB.restricted = true end
        CB:HideAll()
        CB:UpdateAuraRegistration()
        return
    end

    if event == "PLAYER_REGEN_ENABLED" then
        CB.inCombat = false
        CB:UpdateAuraRegistration()
        CB:UpdateAll()
        return
    end
    if event == "BAG_UPDATE_DELAYED" or event == "PLAYER_ENTERING_WORLD" then
        CB.bagCountsDirty = true
    end
    if event == "ENCOUNTER_END" or event == "CHALLENGE_MODE_COMPLETED" or event == "CHALLENGE_MODE_RESET" then
        CB.restricted = false
        CB:UpdateAuraRegistration()
    elseif AURA_EVENTS[event] then
        if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
            CB.restricted = FN:InRestrictiveEnvironment() or FN:IsMythicPlusChallengeActive()
        end
        CB:UpdateAuraRegistration()
    end
    CB:RequestRefresh()
end

function CB:Enable()
    if not self._eventFrame then
        self._eventFrame = CreateFrame("Frame")
        self._eventFrame:SetScript("OnEvent", onEvent)
        self._auraFrame = CreateFrame("Frame")
        self._auraFrame:SetScript("OnEvent", onAura)
    end
    for _, event in ipairs(EVENTS) do self._eventFrame:RegisterEvent(event) end
    for _, event in ipairs(UNIT_EVENTS) do self._eventFrame:RegisterUnitEvent(event, "player") end
    self.inCombat = InCombatLockdown()
    self.restricted = FN:InRestrictiveEnvironment() or FN:IsMythicPlusChallengeActive()
    self.bagCountsDirty = true
    self:UpdateAuraRegistration()
    self:RequestRefresh()
end

function CB:Disable()
    self._eventFrame:UnregisterAllEvents()
    self._auraFrame:UnregisterAllEvents()
    self:HideAll()
end

function CB:Refresh()
    self:UpdateAll()
end

NX:RegisterModule({
    key = "buffs", title = "Clickable buffs", secure = true,
    option = "interface.clickableBuffs.enabled", object = CB,
})
