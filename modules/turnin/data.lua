-- Quest and NPC lists from AutoTurnIn by Alex Shubert (https://github.com/lure/AutoTurnIn),
-- used under its terms: free for any purpose with the original author's statement kept.
-- Titles and gossip text are English, as in the original's English list.
local NX = Nexus
NX.TurnIn = NX.TurnIn or {}
local D = {}
NX.TurnIn.Data = D

-- NPCs whose quests need a choice, so they are never handled.
D.ignoredNPCs = {
    [87391] = "Fate-Twister Seress", [88570] = "Fate-Twister Tiklal", [15077] = "Riggle Bassbait",
    [119388] = "Chieftain Hatuun", [127037] = "Nabiru", [142063] = "Tezran", [141584] = "Zurvan",
    [111243] = "Archmage Lan'dalock",
}

-- "Aid the ..." quests: only one can be picked.
D.ignoredQuests = {}
for _, id in ipairs({ 80442, 81749, 80443, 80433, 80430, 80441, 80431, 80429, 81748, 80439, 80320, 83793,
    80427, 80426, 80444, 80438, 83795 }) do
    D.ignoredQuests[id] = true
end

-- Titles that start like this are never accepted.
D.ignoredTitles = {
    "A Marsh Lily for", "A Lovely Apple for", "A Jade Cat for", "A Blue Feather for", "A Ruby Shard for",
    "Supplies Needed: Starlight Roses", "City of Light",
}

-- Handed in whichever kind of quest is chosen.
D.wantedQuests = { [6941] = true, [6942] = true, [6943] = true }

-- NPCs with one obvious conversation option. The value names a handler in TurnIn.lua.
D.gossip = {
    [93188] = "first", [96782] = "first", [97004] = "first", [55267] = "first", [20142] = "first",
    [42391] = "first", [42384] = "first", [42383] = "first",
    [79815] = "firstOfTwo", [77377] = "firstOfTwo",
    [54334] = "darkmoonTravel", [55382] = "darkmoonTravel", [57850] = "darkmoonCannon",
    [166663] = "kyrianSteward",
    [171787] = "covenant", [171795] = "covenant", [171589] = "covenant", [171821] = "covenant",
}

-- Never accepted, by title.
D.neverAccept = {}
for _, title in ipairs({
    "Empty Stables",
    "Crystal Cluster",
    "Ivus the Forest Lord",
    "Call of Air - Ichman's Fleet",
    "Call of Air - Slidore's Fleet",
    "Call of Air - Vipore's Fleet",
    "Armor Scraps",
    "More Armor Scraps",
    "Ram Riding Harnesses",
    "A Gallon of Blood",
    "Lokholar the Ice Lord",
    "Call of Air - Guse's Fleet",
    "Call of Air - Jeztor's Fleet",
    "Call of Air - Mulverick's Fleet",
    "Enemy Booty",
    "More Booty!",
    "Ram Hide Harnesses",
    "Argus' Journal",
    "Beezil's Cog",
    "Fiona's Lucky Charm",
    "Gidwin's Weapon Oil",
    "Pamela's Doll",
    "Rimblat's Stone",
    "Tarenar's Talisman",
    "Vex'tul's Armbands",
    "Into the Fire",
    "The Forlorn Spire",
}) do
    D.neverAccept[title] = true
end

-- Only handled while you carry enough: { item name or currency ID, amount }.
D.needs = {
    ["Making Amends"] = { "Runecloth", 40 },
    ["War at Sea"] = { "Mageweave Cloth", 40 },
    ["Traitor to the Bloodsail"] = { "Silk Cloth", 40 },
    ["Mending Old Wounds"] = { "Linen Cloth", 40 },
    ["Feathers for Grazle"] = { "Deadwood Headdress Feather", 5 },
    ["Feathers for Nafien"] = { "Deadwood Headdress Feather", 5 },
    ["More Beads for Salfa"] = { "Winterfall Spirit Beads", 5 },
    ["Encrypted Twilight Texts"] = { "Encrypted Twilight Text", 10 },
    ["Still Believing"] = { "Encrypted Twilight Text", 10 },
    ["Favor Amongst the Brotherhood, Blood of the Mountain"] = { "Blood of the Mountain", 1 },
    ["Favor Amongst the Brotherhood, Core Leather"] = { "Core Leather", 2 },
    ["Favor Amongst the Brotherhood, Dark Iron Ore"] = { "Dark Iron Ore", 10 },
    ["Favor Amongst the Brotherhood, Fiery Core"] = { "Fiery Core", 1 },
    ["Favor Amongst the Brotherhood, Lava Core"] = { "Lava Core", 1 },
    ["Gaining Acceptance"] = { "Dark Iron Residue", 4 },
    ["Gaining Even More Acceptance"] = { "Dark Iron Residue", 100 },
    ["More Feathers"] = { "Arakkoa Feather", 30 },
    ["More Marks of Kil'jaeden"] = { "Mark of Kil'jaeden", 10 },
    ["More Marks of Sargeras"] = { "Mark of Sargeras", 10 },
    ["Fel Armaments"] = { "Fel Armaments", 10 },
    ["Single Mark of Kil'jaeden"] = { "Mark of Kil'jaeden", 1 },
    ["Single Mark of Sargeras"] = { "Mark of Sargeras", 1 },
    ["More Venom Sacs"] = { "Dreadfang Venom Sac", 8 },
    ["More Firewing Signets"] = { "Firewing Signet", 10 },
    ["More Sunfury Signets"] = { "Sunfury Signet", 10 },
    ["Arcane Tomes"] = { "Arcane Tome", 1 },
    ["Single Firewing Signet"] = { "Firewing Signet", 1 },
    ["Single Sunfury Signet"] = { "Sunfury Signet", 1 },
    ["More Basilisk Eyes"] = { "Dampscale Basilisk Eye", 8 },
    ["More Shadow Dust"] = { "Shadow Dust", 6 },
    ["Bring Me Another Shrubbery!"] = { "Sanguine Hibiscus", 5 },
    ["More Fertile Spores"] = { "Fertile Spores", 6 },
    ["More Glowcaps"] = { "Glowcap", 10 },
    ["More Spore Sacs"] = { "Mature Spore Sac", 10 },
    ["More Tendrils!"] = { "Bog Lord Tendril", 6 },
    ["Oshu'gun Crystal Powder"] = { "Oshu'gun Crystal Powder Sample", 10 },
    ["Hodir's Tribute"] = { "Relic of Ulduar", 10 },
    ["Remember Everfrost!"] = { "Everfrost Chip", 1 },
    ["Additional Armaments"] = { 416, 125 },
    ["Calling the Ancients"] = { 416, 125 },
    ["Filling the Moonwell"] = { 416, 125 },
    ["Fun for the Little Ones"] = { 393, 15 },
    ["Seeds of Fear"] = { "Dread Amber Shards", 5 },
    ["A Dish for Jogu"] = { "Sauteed Carrots", 5 },
    ["A Dish for Ella"] = { "Shrimp Dumplings", 5 },
    ["Valley Stir Fry"] = { "Valley Stir Fry", 5 },
    ["A Dish for Farmer Fung"] = { "Wildfowl Roast", 5 },
    ["A Dish for Fish"] = { "Twin Fish Platter", 5 },
    ["Swirling Mist Soup"] = { "Swirling Mist Soup", 5 },
    ["A Dish for Haohan"] = { "Charbroiled Tiger Steak", 5 },
    ["A Dish for Old Hillpaw"] = { "Braised Turtle", 5 },
    ["A Dish for Sho"] = { "Eternal Blossom Fish", 5 },
    ["A Dish for Tina"] = { "Fire Spirit Salmon", 5 },
    ["Replenishing the Pantry"] = { "Bundle of Groceries", 1 },
    ["Great Turtle Meat"] = { "Great Turtle Meat", 1 },
    ["Heavy Yak Flank"] = { "Heavy Yak Flank", 1 },
    ["Meaty Crane Leg"] = { "Meaty Crane Leg", 1 },
    ["Pristine Firestorm Egg"] = { "Pristine Firestorm Egg", 1 },
    ["Thick Tiger Haunch"] = { "Thick Tiger Haunch", 1 },
}
