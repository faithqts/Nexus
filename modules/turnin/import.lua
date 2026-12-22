-- Copies settings from the AutoTurnIn addon the first time both are loaded.
local NX = Nexus
local M = NX.TurnIn

local QUESTS = { "all", "daily", "nondaily" }
local KEYS = { "NONE", "ALT", "CTRL", "SHIFT" }
local REWARDS = { "none", "value", "rules" }
local TOURNAMENT = { "writ", "purse" }
local SKIP = { "never", "instances", "always" }
local ARMOR = { SHIELD = "shield", Jewelry = "jewelry", HOLDABLE = "offhand", CLOAK = "cloak" }

local BOOLEANS = {
    trivial = "trivial", completeonly = "completeOnly", showrewardtext = "rewardText", autoequip = "autoEquip",
    greedifnothingfound = "fallbackToValue", questshare = "share", relictoggle = "skipRelics",
    artifactpowertoggle = "skipArtifactPower", todarkmoon = "darkmoonTravel", darkmoonteleport = "darkmoonCannon",
    darkmoonautostart = "darkmoonGames", reviveBattlePet = "healBattlePets", dismisskyriansteward = "kyrianSteward",
    covenantswapgossipcompletion = "covenantSwap",
}

local function copyList(from, to, builtIn)
    for id, name in pairs(type(from) == "table" and from or {}) do
        id = tonumber(id)
        if id and name and not builtIn[id] then to[id] = type(name) == "string" and name or true end
    end
end

local function copySettings(old, db)
    local new = db.turnIn
    for from, to in pairs(BOOLEANS) do
        if type(old[from]) == "boolean" then new[to] = old[from] end
    end
    new.enabled = old.enabled ~= false
    new.quests = QUESTS[old.all] or new.quests
    new.bypassKey = KEYS[old.togglekey] or new.bypassKey
    new.reward = REWARDS[old.lootreward] or new.reward
    new.tournament = TOURNAMENT[old.tournament] or new.tournament
    if type(old.armorType) == "number" and old.armorType >= 1 and old.armorType <= 4 then new.armorType = tostring(old.armorType) end

    -- AutoTurnIn saved weapon types by their translated names.
    local weapon = type(old.weapon) == "table" and old.weapon or {}
    for key in pairs(new.weapon) do
        local name = key == "ranged" and "Ranged" or C_Item.GetItemSubClassInfo(Enum.ItemClass.Weapon, tonumber(key))
        if name and weapon[name] then new.weapon[key] = true end
    end
    for from, to in pairs(ARMOR) do
        if type(old.armor) == "table" and old.armor[from] then new.armor[to] = true end
    end
    for _, group in ipairs({ "stat", "secondary" }) do
        for key in pairs(new[group]) do
            if type(old[group]) == "table" and old[group][key] then new[group][key] = true end
        end
    end

    copyList(old.questBlacklist, new.skippedQuests, {})
    copyList(old.IGNORED_QUEST, new.skippedQuests, M.Data.ignoredQuests)
    copyList(old.IGNORED_NPC, new.skippedNPCs, M.Data.ignoredNPCs)

    db.merchant.sellJunk = new.enabled and old.sell_junk == 2
    db.merchant.repair = new.enabled and old.auto_repair ~= false
    db.interface.coordinates.map = old.map_coords ~= false
    db.interface.coordinates.minimap = old.minimap_coords == true
    db.automation.cinematics.scenes = SKIP[old.skip_cinematics] or "never"
    db.automation.cinematics.movies = SKIP[old.skip_movies] or "never"
end

StaticPopupDialogs.NEXUS_AUTOTURNIN_IMPORTED = {
    text = "Nexus has copied your AutoTurnIn settings and skipped quests.\n\nTurn AutoTurnIn off on every character and reload now? Nexus takes over once it is off.",
    button1 = YES,
    button2 = NOT_NOW,
    OnAccept = function()
        C_AddOns.DisableAddOn("AutoTurnIn")
        C_AddOns.SaveAddOns()
        ReloadUI()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- Runs before the modules start.
function M:ImportLegacy()
    local _, loaded = C_AddOns.IsAddOnLoaded("AutoTurnIn")
    if not loaded then return end
    self.legacyActive = true
    local old = type(AutoTurnInDB) == "table" and AutoTurnInDB.global
    if type(old) == "table" and not NX.DB.turnIn.imported then
        copySettings(old, NX.DB)
        NX.DB.turnIn.imported = true
        StaticPopup_Show("NEXUS_AUTOTURNIN_IMPORTED")
    else
        NX:Print("AutoTurnIn is still on, so Nexus is leaving quests, repairs and coordinates to it. Turn it off in the addon list.")
    end
end
