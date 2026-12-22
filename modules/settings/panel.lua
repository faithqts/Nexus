-- One page per module. Pages that share a category share one entry in the settings window.
-- Categories, their pages and /nx help are sorted by name, so the order here does not matter.
local NX = Nexus
local S = NX.Settings
local FN = NX.Functions

local ALIGNMENTS = { { "LEFT", "Left" }, { "CENTER", "Center" }, { "RIGHT", "Right" } }

function NX.OpenLayout()
    if InCombatLockdown() then return NX:Print("The layout can't be edited in combat.") end
    if SettingsPanel and SettingsPanel:IsShown() then SettingsPanel:Close(true) end
    NX.EditAnchors()
end

local function sellOption(key, label, tip, extra)
    local db = NexusVendorDB
    local option = extra or {}
    option.variable, option.label, option.tip = "Nexus_" .. key, label, tip
    option.default = NX.AutoSell.defaults[key]
    option.get = function() return db[key] end
    option.set = option.set or function(value) db[key] = value end
    return option
end

-- Moving one end of a range past the other takes the other with it.
local function sellRange(b, low, high, label, maximum, format)
    local db = NexusVendorDB
    local function set(key, other, crossed)
        return function(value)
            db[key] = value
            if crossed(value, db[other]) then
                db[other] = value
                Settings.NotifyUpdate("Nexus_" .. other)
            end
        end
    end
    local tip = "Both ends of the range are included."
    b:Slider(sellOption(low, "Minimum " .. label, tip, { min = 0, max = maximum, format = format,
        set = set(low, high, function(value, other) return value > other end) }))
    b:Slider(sellOption(high, "Maximum " .. label, tip, { min = 0, max = maximum, format = format,
        set = set(high, low, function(value, other) return value < other end) }))
end

NX:RegisterPage({ key = "sell", category = "Merchants", title = "AutoSell", aliases = { "autosell", "vendor" },
    summary = "Sell chosen gear and items at merchants",
    build = function(b)
        b:Module("sell", "Nexus_vendorEnabled", "Allow the rules below to sell at merchants.")
        b:Section("Behaviour")
        b:Toggle(sellOption("vendorListed", "Sell listed items", "Sell full stacks of items on your account list. Gear must still pass the gear rules."))
        local gear = b:Toggle(sellOption("vendorGear", "Sell gear", "Saved sets, recipes and transmutation stones are always protected."))
        local auto = b:Toggle(sellOption("vendorAuto", "Sell when a merchant opens", "Sell up to 12 matching items once per visit."))
        b:Toggle(sellOption("vendorForce", "Keep selling until done", "Repeat until nothing matches. Only your last 12 sales can be bought back.", { parent = auto }))
        b:Toggle(sellOption("vendorButton", "Show merchant button", "Adds a button that sells one batch."))
        b:Toggle(sellOption("vendorSummary", "Show sale summary", "Report sales in chat."))
        b:Section("Gear rules")
        sellRange(b, "vendorMin", "vendorMax", "item level", 500)
        sellRange(b, "vendorMinQuality", "vendorMaxQuality", "quality", 4, function(value)
            return _G["ITEM_QUALITY" .. math.floor(value) .. "_DESC"]
        end)
        b:Toggle(sellOption("vendorProtect", "Protect upgrades", "Skip gear with a higher item level than yours, gear for empty slots, and anything that can't be compared.", { parent = gear }))
        b:Toggle(sellOption("vendorProtectProfession", "Protect profession gear", "Keep profession tools and accessories.", { parent = gear }))
        b:Toggle(sellOption("vendorBoe", "Include unbound gear", "Also sell bind-on-equip weapons and armour that you haven't equipped.", { parent = gear }))
        b:Section("Actions")
        b:Button("Item list", "Manage items", function() NX.ShowItemManager(true) end, "Choose which items to sell.")
    end })

NX:RegisterPage({ key = "deposit", category = "Warband Bank", title = "Bank Deposits", aliases = { "deposits" },
    summary = "Move chosen items to the Warband bank", commands = NX.Deposit.commands,
    build = function(b)
        b:Dropdown({ variable = "NexusSuite_DepositMode", label = "Start deposits", default = "manual",
            tip = "Choose when listed items move to the Warband bank.",
            choices = { { "manual", "With the Sync button" }, { "confirmation", "After asking" }, { "auto", "When the bank opens" } },
            get = function() return NexusDepositDB.syncMode end, set = NX.Deposit.SetMode })
        b:Section("Actions")
        b:Button("Item list", "Manage items", function() NX.ShowItemManager(false) end, "Choose which items to deposit.")
    end })

NX:RegisterPage({ key = "gold", category = "Warband Bank", title = "Bank Gold", summary = "Keep each character's gold at a target",
    build = function(b)
        b:Module("gold", "NexusSuite_Gold", "Moves gold to or from the Warband bank when you open it. Set a target first: a target of 0 deposits everything.")
        b:Section("Behaviour")
        b:Slider({ variable = "NexusGoldTarget", label = "Target gold", min = 0, max = 10000000, step = 1000, default = 0,
            tip = "Gold to carry on each character. Use /nx gold set for an exact amount.",
            format = function(value) return NX:FormatGoldNumber(value) end,
            get = function() return tonumber(NexusGoldDB.defaultDesiredGold) or 0 end,
            set = function(value) NexusGoldDB.defaultDesiredGold = value end })
        b:Section("Actions")
        b:Button("Status", "Show status", function() NX.Dispatch("gold status") end, "Show the target and the last result in chat.")
        b:Button("Character targets", "List characters", function() NX.Dispatch("gold list") end, "Use /nx gold add, remove or ignore to change them.")
    end })

NX:RegisterPage({ key = "buffs", category = "Buffs and Stats", title = "Buffs", summary = "Buttons for missing buffs and consumables",
    build = function(b)
        b:Module("buffs", "NEXUS_CLICKABLE_BUFFS_ENABLED", "Out of combat, shows a button for each missing buff you can cast or have the item for.")
        b:Section("Appearance")
        b:Toggle({ variable = "NEXUS_CLICKABLE_BUFFS_FLASH_MISSING", path = "interface.clickableBuffs.flashMissing", label = "Flash", tip = "Make the buttons pulse." })
        b:Slider({ variable = "NEXUS_CLICKABLE_BUFFS_ICON_SIZE", path = "interface.clickableBuffs.iconSize", label = "Button size", min = 24, max = 96, tip = "Size in pixels." })
        b:Slider({ variable = "NEXUS_CLICKABLE_BUFFS_TEXT_SIZE", path = "interface.clickableBuffs.textSize", label = "Font size", min = 10, max = 32, tip = "Size of the label under each button." })
        b:Slider({ variable = "NEXUS_CLICKABLE_BUFFS_ICON_ZOOM", path = "interface.clickableBuffs.iconZoomPct", label = "Icon zoom", min = 0, max = 100, step = 5, format = "percent", tip = "Crops the edge of each icon." })
        b:Section("Position")
        b:EditLayout()
    end })

NX:RegisterPage({ key = "cinematics", title = "Cinematics", aliases = { "cinematic" }, summary = "Skip cinematics",
    build = function(b)
        local function mode(option, variable, other, label, tip)
            b:Toggle({ variable = variable, path = "automation.cinematics." .. option, label = label, tip = tip,
                set = function(value) NX.Cinematics:SetMode(option, value) end,
                apply = function() Settings.NotifyUpdate(other) end })
        end
        mode("autoSkip", "NEXUS_CIN_AUTO", "NEXUS_CIN_QUICK", "Skip every cinematic", "Skips as soon as a cinematic starts, when the game allows it.")
        mode("quickSkip", "NEXUS_CIN_QUICK", "NEXUS_CIN_AUTO", "Skip without the prompt", "Press Esc, Space or Enter to skip straight away.")
        b:Section("Skip only some")
        local when = { { "never", "Never" }, { "instances", "In instances" }, { "always", "Everywhere" } }
        local function refresh() NX:SyncModule("cinematics", true) end
        b:Dropdown({ variable = "NEXUS_CIN_SCENES", path = "automation.cinematics.scenes", label = "In-game cinematics", choices = when, apply = refresh,
            tip = "Scenes drawn by the game. Skip every cinematic overrides this." })
        b:Dropdown({ variable = "NEXUS_CIN_MOVIES", path = "automation.cinematics.movies", label = "Movies", choices = when, apply = refresh,
            tip = "Recorded videos. Skip every cinematic overrides this. Use /nx cinematics replay to watch the last one." })
    end })

NX:RegisterPage({ key = "coords", category = "Maps", title = "Coordinates", aliases = { "coordinates" }, summary = "Your position on the world map and minimap",
    build = function(b)
        b:Module("mapCoordinates", "NEXUS_COORDS_MAP", "Shows your position and the cursor's at the bottom of the world map.")
        b:Module("minimapCoordinates", "NEXUS_COORDS_MINIMAP", "Shows your position under the minimap. The game hides it in instances.")
    end })

NX:RegisterPage({ key = "orders", category = "Professions", title = "Crafting Orders", aliases = { "craftingorders" }, summary = "Default filters for the crafting orders tab",
    build = function(b)
        b:Module("orders", "NEXUS_CRAFTING_ORDER_FILTER_DEFAULTS_ENABLED", "Applies the filters below each time you open the orders tab.")
        b:Section("Filters")
        for _, filter in ipairs({
            { "SHOW_LEARNED", "showLearned", "Learned recipes", "Show recipes you know." },
            { "SHOW_UNLEARNED", "showUnlearned", "Unlearned recipes", "Show recipes you don't know." },
            { "HAVE_MATERIALS", "haveMaterials", "Only with materials", "Show only recipes you have the materials for." },
            { "HAS_SKILL_UP", "hasSkillUp", "Only with skill-ups", "Show only recipes that can raise your skill." },
            { "FIRST_CRAFT_BONUS", "firstCraftBonus", "Only first crafts", "Show only recipes with a first craft bonus." },
        }) do
            b:Toggle({ variable = "NEXUS_CRAFTING_ORDER_FILTER_DEFAULTS_" .. filter[1],
                path = "professions.craftingOrderFilterDefaults." .. filter[2], label = filter[3], tip = filter[4] })
        end
    end })

NX:RegisterPage({ key = "crosshair", category = "Crosshair and Cursor", title = "Crosshair", summary = "A crosshair at the center of the screen",
    build = function(b)
        b:Module("crosshair", "NEXUS_CROSSHAIR_SHOW", "Shows a crosshair at the center of the screen.")
        b:Section("Appearance")
        b:Slider({ variable = "NEXUS_CROSSHAIR_SIZE", path = "combat.crosshair.size", label = "Size", min = 4, max = 48, tip = "Size in pixels." })
        b:Slider({ variable = "NEXUS_CROSSHAIR_THICKNESS", path = "combat.crosshair.thickness", label = "Thickness", min = 1, max = 10, tip = "Line width in pixels." })
        b:Color({ variable = "NEXUS_CROSSHAIR_COLOR", path = "combat.crosshair.color", label = "Colour" })
        b:Slider({ variable = "NEXUS_CROSSHAIR_ALPHA", path = "combat.crosshair.alpha", label = "Opacity", min = 0, max = 1, step = 0.01, format = "fraction" })
    end })

NX:RegisterPage({ key = "delves", category = "Dungeons and Delves", title = "Delves", aliases = { "delve" }, summary = "Warn when your companion has no role",
    build = function(b)
        b:Module("delves", "NexusSuite_DelveWarning", "In a delve, warns when your companion has no role. Hidden in combat.")
        b:Section("Position")
        b:EditLayout()
    end })

NX:RegisterPage({ key = "dialogs", category = "Blizzard Tweaks", title = "Dialogs", aliases = { "dialog" }, summary = "Fill in or confirm dialogs for you",
    build = function(b)
        b:Module("deleteDialog", "NEXUS_DELETE_DIALOG", "Types the confirmation word when you destroy a protected item. You still have to confirm.")
        b:Module("autoConfirm", "NEXUS_AUTOCONFIRM_ENABLED", "Accepts the dialogs chosen below.")
        b:Toggle({ variable = "NEXUS_AUTOCONFIRM_REPLACEENCHANT", path = "system.autoConfirmDialogs.replaceEnchant", label = "Replace an enchant", tip = "Accepts the warning that an enchant will be replaced." })
        b:Toggle({ variable = "NEXUS_AUTOCONFIRM_ACCEPTSOCKETS", path = "system.autoConfirmDialogs.acceptSockets", label = "Replace a gem", tip = "Accepts the warning that a gem will be destroyed." })
    end })

NX:RegisterPage({ key = "durability", category = "Warnings", title = "Durability", summary = "Warn when your gear needs repair",
    build = function(b)
        b:Module("durability", "NEXUS_LOWDURABILITY_ENABLED", "Shows a warning when your gear needs repair.")
        b:Section("Behaviour")
        b:Slider({ variable = "NEXUS_LOWDURABILITY_THRESHOLD", path = "interface.lowDurability.threshold", label = "Warn at", min = 1, max = 100, format = "percent", tip = "Warn when any equipped item is at or below this durability." })
        b:Section("Appearance")
        b:Toggle({ variable = "NEXUS_LOWDURABILITY_FLASHING", path = "interface.lowDurability.flashing", label = "Flash", tip = "Make the text flash." })
        b:Slider({ variable = "NEXUS_LOWDURABILITY_FONTSIZE", path = "interface.lowDurability.fontSize", label = "Font size", min = 1, max = 128 })
        b:Color({ variable = "NEXUS_LOWDURABILITY_COLOR", path = "interface.lowDurability.color" })
        b:Section("Position")
        b:EditLayout()
        b:Section("Actions")
        b:Preview()
    end })

NX:RegisterPage({ key = "errors", category = "Warnings", title = "Error Text", aliases = { "error" }, summary = "Resize the red error and objective messages",
    build = function(b)
        b:Module("errors", "NEXUS_ENHANCED_ERRTEXT_ENABLED", "Changes the size and place of error and objective messages.")
        b:Section("Appearance")
        b:Slider({ variable = "NEXUS_ENHANCED_ERRTEXT_FONTSIZE", path = "interface.enhancedErrorText.fontSize", label = "Font size", min = 8, max = 72 })
        b:Toggle({ variable = "NEXUS_ENHANCED_ERRTEXT_OUTLINE", path = "interface.enhancedErrorText.outline", label = "Outline", tip = "Draw a dark outline around the text." })
        b:Section("Position")
        b:Slider({ variable = "NEXUS_ENHANCED_ERRTEXT_WIDTH", path = "interface.enhancedErrorText.width", label = "Width", min = 200, max = 2000, step = 10 })
        b:Slider({ variable = "NEXUS_ENHANCED_ERRTEXT_HEIGHT", path = "interface.enhancedErrorText.height", label = "Height", min = 40, max = 400, step = 5 })
        b:Slider({ variable = "NEXUS_ENHANCED_ERRTEXT_OFFSETY", path = "interface.enhancedErrorText.offsetY", label = "Vertical offset", min = -600, max = 600, tip = "Moves the text up or down from where Blizzard puts it." })
        b:Section("Actions")
        b:Preview()
    end })

NX:RegisterPage({ key = "vault", category = "Dungeons and Delves", title = "Great Vault", summary = "Show your loot specialization as you open the vault",
    build = function(b)
        b:Module("vault", "NEXUS_VAULT_ENABLED", "Shows your loot specialization while you open the Great Vault.")
        b:Section("Appearance")
        b:Toggle({ variable = "NEXUS_VAULT_FLASHING", path = "dungeonsRaids.greatVault.flashing", label = "Flash", tip = "Make the text flash." })
        b:Slider({ variable = "NEXUS_VAULT_FONTSIZE", path = "dungeonsRaids.greatVault.fontSize", label = "Font size", min = 1, max = 128 })
        b:Section("Position")
        b:EditLayout()
        b:Section("Actions")
        b:Preview()
    end })

NX:RegisterPage({ key = "merchant", category = "Merchants", title = "Merchants", aliases = { "merchants", "junk", "repair" }, summary = "Sell junk and repair at merchants",
    build = function(b)
        b:Module("sellJunk", "NEXUS_SELL_JUNK", "Sells grey items when a merchant opens, using the game's own junk settings for each bag.")
        b:Module("autoRepair", "NEXUS_AUTO_REPAIR", "Repairs everything when a merchant can. Uses guild funds first if you may.")
    end })

NX:RegisterPage({ key = "minimap", category = "Maps", title = "Minimap", summary = "Return the minimap to your preferred zoom",
    build = function(b)
        b:Module("minimap", "NEXUS_MINIMAP_ZOOMOUT_ENABLED", "Resets the zoom a few seconds after you change it.")
        b:Section("Behaviour")
        b:Slider({ variable = "NEXUS_MINIMAP_ZOOMOUT_DELAY_SECONDS", path = "interface.minimap.zoomoutDelaySeconds", label = "Delay", min = 1, max = 30, format = function(value) return value .. " s" end, tip = "Seconds to wait before the zoom resets." })
        b:Slider({ variable = "NEXUS_MINIMAP_ZOOMOUT_TARGET_ZOOM", path = "interface.minimap.zoomoutTargetZoom", label = "Zoom level", min = 0, max = 5, tip = "0 is fully zoomed out." })
    end })

NX:RegisterPage({ key = "mouse", category = "Crosshair and Cursor", title = "Mouse Cursor", aliases = { "cursor" }, summary = "A marker that follows your mouse",
    build = function(b)
        local path = "combat.mouseCursor."
        b:Module("mouse", "NEXUS_MOUSE_CURSOR_ENABLED", "Shows a marker around your mouse cursor.")
        b:Section("Appearance")
        b:Dropdown({ variable = "NEXUS_MOUSE_CURSOR_TEXTURE", path = path .. "texture", label = "Shape", choices = { { "circle.tga", "Circle" }, { "spiked.tga", "Spiked" } } })
        b:Slider({ variable = "NEXUS_MOUSE_CURSOR_SIZE", path = path .. "size", label = "Size", min = 0, max = 100, step = 2, tip = "Size in pixels." })
        b:Color({ variable = "NEXUS_MOUSE_CURSOR_COLOR", path = path .. "color", label = "Colour" })
        b:Slider({ variable = "NEXUS_MOUSE_CURSOR_ALPHA", path = path .. "alpha", label = "Opacity", min = 0, max = 1, step = 0.1, format = "fraction" })
        b:Slider({ variable = "NEXUS_MOUSE_CURSOR_HZ", path = path .. "hz", label = "Updates per second", min = 30, max = 600, step = 5, tip = "Lower values use less processor time." })
        b:Section("Animation")
        local animated = b:Toggle({ variable = "NEXUS_MOUSE_CURSOR_ANIMATIONS_ENABLED", path = path .. "animationsEnabled", label = "Animate", tip = "Allow the effects below." })
        local function effect(suffix, key, label, tip, speedSuffix, speedKey, speedLabel, minimum, maximum)
            local parent = b:Toggle({ variable = "NEXUS_MOUSE_CURSOR_" .. suffix, path = path .. key, label = label, tip = tip, parent = animated })
            b:Slider({ variable = "NEXUS_MOUSE_CURSOR_" .. speedSuffix, path = path .. speedKey, label = speedLabel,
                min = minimum, max = maximum, step = 0.1, format = "decimal", tip = "Times per second.", parent = parent })
        end
        effect("PULSING", "pulsing", "Pulse", "Grow and shrink slightly.", "PULSE_SPEED_HZ", "pulseSpeedHz", "Pulse speed", 0.2, 8)
        effect("FLASHING", "flashing", "Flash", "Fade in and out.", "FLASH_SPEED_HZ", "flashSpeedHz", "Flash speed", 0.2, 12)
        effect("ROTATING", "rotating", "Rotate", "Spin around the cursor.", "ROTATE_RPS", "rotateRps", "Rotation speed", 0.1, 5)
    end })

NX:RegisterPage({ key = "moxie", category = "Professions", title = "Moxie", summary = "Artisan's Moxie reminders and totals",
    build = function(b)
        b:Module("moxieFrame", "NEXUS_MOXIE_ON_PROFESSION_FRAME_ENABLED", "Shows the Moxie for your two professions on the crafting window.")
        b:Module("moxiebags", "NEXUS_ARTISAN_MOXIE_BAGS_ENABLED", "In The Bazaar, reminds you to collect a bag when you have 600 or more of any Moxie.")
        b:Slider({ variable = "NEXUS_ARTISAN_MOXIE_BAGS_TEXT_SIZE", path = "professions.artisanMoxieBags.textSize", label = "Font size", min = 10, max = 64 })
        b:Section("Position")
        b:EditLayout()
        b:Section("Actions")
        b:Preview()
    end })

NX:RegisterPage({ key = "tracker", category = "Quests", title = "Objective Tracker", aliases = { "objectives" }, summary = "Tidy the objective tracker",
    build = function(b)
        b:Module("questTrackerState", "NEXUS_QT_STATE", "Keeps the tracker open or collapsed the way you left it.")
        b:Module("tracker", "NEXUS_CLEAN_OT_ENABLED", "Hides the parts of the header chosen below.")
        b:Toggle({ variable = "NEXUS_CLEAN_OT_BG", path = "interface.cleanObjectiveTracker.hideBackground", label = "Hide header background" })
        b:Toggle({ variable = "NEXUS_CLEAN_OT_TITLE", path = "interface.cleanObjectiveTracker.hideTitle", label = "Hide header title" })
    end })

NX:RegisterPage({ key = "portals", category = "Dungeons and Delves", title = "Portals", aliases = { "portal" }, summary = "Dungeon portal buttons under the group finder",
    build = function(b)
        b:Module("portals", "NEXUS_PORTALS_ENABLED", "Shows dungeon portal buttons under the group finder window.")
        b:Section("Behaviour")
        b:Toggle({ variable = "NEXUS_PORTALS_SHOW_LEGACY", path = "portals.showLegacyPortals", label = "Show older portals", tip = "Also show portals you know from past seasons." })
        b:Section("Appearance")
        b:Slider({ variable = "NEXUS_PORTALS_TOP_ROW_MAX", path = "portals.topRowMax", label = "Buttons in the top row", min = 6, max = 8 })
        b:Slider({ variable = "NEXUS_PORTALS_TOP_ROW_HEIGHT", path = "portals.topRowHeightPct", label = "Top row height", min = 1, max = 100, format = "percent", tip = "Button height as a share of its width." })
        b:Slider({ variable = "NEXUS_PORTALS_PER_ROW", path = "portals.perRow", label = "Buttons in other rows", min = 8, max = 12 })
        b:Slider({ variable = "NEXUS_PORTALS_SMALL_ROW_HEIGHT", path = "portals.smallRowHeightPct", label = "Other row height", min = 1, max = 100, format = "percent", tip = "Button height as a share of its width." })
        b:Slider({ variable = "NEXUS_PORTALS_SPACING", path = "portals.spacing", label = "Spacing", min = 0, max = 5, step = 0.2, format = "decimal" })
        b:Section("Position")
        b:Slider({ variable = "NEXUS_PORTALS_ANCHOR_X", path = "portals.anchorX", label = "Horizontal offset", min = -500, max = 500, tip = "Measured from the group finder window." })
        b:Slider({ variable = "NEXUS_PORTALS_ANCHOR_Y", path = "portals.anchorY", label = "Vertical offset", min = -500, max = 500, tip = "Measured from the group finder window." })
    end })

NX:RegisterPage({ key = "turnin", category = "Quests", title = "Quest Automation", aliases = { "autoturnin", "au" }, summary = "Accept and hand in quests for you",
    build = function(b)
        b:Module("turnin", "NEXUS_TURNIN_ENABLED", "Accepts and hands in quests when you talk to an NPC. Pauses in combat. Quests that cost gold are left to you.")
        b:Section("Behaviour")
        b:Dropdown({ variable = "NEXUS_TURNIN_QUESTS", path = "turnIn.quests", label = "Quests to handle",
            choices = { { "all", "All" }, { "daily", "Repeatable only" }, { "nondaily", "All except repeatable" } },
            tip = "Repeatable means daily, weekly and other quests that come back." })
        b:Dropdown({ variable = "NEXUS_TURNIN_KEY", path = "turnIn.bypassKey", label = "Bypass key",
            choices = { { "NONE", "None" }, { "ALT", "Alt" }, { "CTRL", "Ctrl" }, { "SHIFT", "Shift" } },
            tip = "Hold this as you talk to an NPC to do it yourself. It stays paused until you close the window." })
        b:Toggle({ variable = "NEXUS_TURNIN_ICONS", path = "turnIn.showIcons", label = "Show skip icons",
            tip = "Adds an icon beside each quest in an NPC's list. Click it to stop Nexus handling that quest on any character." })
        b:Toggle({ variable = "NEXUS_TURNIN_COMPLETE_ONLY", path = "turnIn.completeOnly", label = "Hand in only", tip = "Never accept quests." })
        b:Toggle({ variable = "NEXUS_TURNIN_TRIVIAL", path = "turnIn.trivial", label = "Accept low-level quests", tip = "Also accept grey quests." })
        b:Toggle({ variable = "NEXUS_TURNIN_SHARE", path = "turnIn.share", label = "Share with your group", tip = "Offers each quest you accept to your group." })
        b:Section("Conversations")
        for _, option in ipairs({
            { "TRAVEL", "darkmoonTravel", "Travel to Darkmoon Island", "Takes the mage's portal once you have no quests left to accept there." },
            { "CANNON", "darkmoonCannon", "Teleport back to the cannon", "At the Darkmoon Faire teleportologist." },
            { "GAMES", "darkmoonGames", "Start Darkmoon games", "Pays the token when you have the game's quest." },
            { "PETS", "healBattlePets", "Heal battle pets", "Pays the stable master's small fee." },
            { "STEWARD", "kyrianSteward", "Dismiss the Kyrian Steward" },
            { "COVENANT", "covenantSwap", "Finish the covenant swap conversation" },
        }) do
            b:Toggle({ variable = "NEXUS_TURNIN_" .. option[1], path = "turnIn." .. option[2], label = option[3], tip = option[4] })
        end
        b:Section("Actions")
        b:Button("Skipped quests", "Manage list", function() NX.TurnIn:ShowSkipList() end, "See, add and remove the quests and NPCs that Nexus leaves to you.")
        b:Button("Rewards", "Quest Rewards", function() S:Open("rewards") end, "Choose what happens when a quest offers a choice of rewards.")
    end })

NX:RegisterPage({ key = "rewards", title = "Quest Rewards", aliases = { "reward" }, summary = "Which quest rewards to take",
    build = function(b)
        local function group(title, prefix, path, choices)
            b:Section(title)
            for _, choice in ipairs(choices) do
                b:Toggle({ variable = "NEXUS_REWARD_" .. prefix .. "_" .. choice[1]:upper(), path = path .. choice[1], label = choice[2] })
            end
        end
        b:Section("Behaviour")
        b:Dropdown({ variable = "NEXUS_REWARD_MODE", path = "turnIn.reward", label = "When there is a choice",
            choices = { { "none", "Let me choose" }, { "value", "Take the most valuable" }, { "rules", "Use the rules below" } },
            tip = "Quest Automation must be on. Quests with one reward or none are always handed in." })
        b:Toggle({ variable = "NEXUS_REWARD_FALLBACK", path = "turnIn.fallbackToValue", label = "If no rule matches, take the most valuable" })
        b:Toggle({ variable = "NEXUS_REWARD_EQUIP", path = "turnIn.autoEquip", label = "Equip better rewards", tip = "Equips a reward that matches the rules and is at least as good as what you wear." })
        b:Toggle({ variable = "NEXUS_REWARD_TEXT", path = "turnIn.rewardText", label = "Show the NPC's text in chat", tip = "Prints what the NPC says when a quest is handed in." })
        b:Toggle({ variable = "NEXUS_REWARD_RELICS", path = "turnIn.skipRelics", label = "Leave artifact relics to me" })
        b:Toggle({ variable = "NEXUS_REWARD_ARTIFACT_POWER", path = "turnIn.skipArtifactPower", label = "Leave artifact power to me" })
        b:Dropdown({ variable = "NEXUS_REWARD_TOURNAMENT", path = "turnIn.tournament", label = "Argent Tournament",
            choices = { { "writ", "Champion's Writ" }, { "purse", "Champion's Purse" } } })
        group("Weapon rules", "WEAPON", "turnIn.weapon.", {
            { "0", "One-handed axes" },
            { "1", "Two-handed axes" },
            { "4", "One-handed maces" },
            { "5", "Two-handed maces" },
            { "7", "One-handed swords" },
            { "8", "Two-handed swords" },
            { "6", "Polearms" },
            { "9", "Warglaives" },
            { "10", "Staves" },
            { "15", "Daggers" },
            { "ranged", "Bows, guns and crossbows" },
        })
        b:Section("Armour rules")
        b:Dropdown({ variable = "NEXUS_REWARD_ARMOR_TYPE", path = "turnIn.armorType", label = "Armour type",
            choices = { { "none", "None" }, { "1", "Cloth" }, { "2", "Leather" }, { "3", "Mail" }, { "4", "Plate" } } })
        for _, choice in ipairs({ { "shield", "Shields" }, { "jewelry", "Rings and necklaces" }, { "offhand", "Held in off-hand" }, { "cloak", "Cloaks" } }) do
            b:Toggle({ variable = "NEXUS_REWARD_ARMOR_" .. choice[1]:upper(), path = "turnIn.armor." .. choice[1], label = choice[2] })
        end
        group("Main stats", "STAT", "turnIn.stat.", {
            { "ITEM_MOD_STRENGTH_SHORT", "Strength" },
            { "ITEM_MOD_AGILITY_SHORT", "Agility" },
            { "ITEM_MOD_INTELLECT_SHORT", "Intellect" },
        })
        group("Other stats", "STAT", "turnIn.secondary.", {
            { "ITEM_MOD_CRIT_RATING_SHORT", "Critical strike" },
            { "ITEM_MOD_HASTE_RATING_SHORT", "Haste" },
            { "ITEM_MOD_MASTERY_RATING_SHORT", "Mastery" },
            { "ITEM_MOD_VERSATILITY", "Versatility" },
            { "ITEM_MOD_CR_LIFESTEAL_SHORT", "Leech" },
            { "ITEM_MOD_SPELL_POWER_SHORT", "Spell power" },
        })
    end })

local function openRoutes()
    if NX.routesAvailable and SlashCmdList.APR then return SlashCmdList.APR("") end
    NX:Print("Routes need the Azeroth Pilot Reloaded addon.")
end

NX:RegisterPage({ key = "routes", category = "Leveling", title = "Routes", aliases = { "route" }, summary = "Leveling routes for Azeroth Pilot Reloaded",
    commands = { { "open", openRoutes, nil, "Open Azeroth Pilot Reloaded" } },
    build = function(b)
        b:Button("Faiths routes", NX.routesAvailable and "Open APR" or "APR required", openRoutes,
            "Nexus adds its routes to Azeroth Pilot Reloaded.")
    end })

NX:RegisterPage({ key = "stats", category = "Buffs and Stats", title = "Stats+", summary = "Your combat stats as text",
    build = function(b)
        b:Module("stats", "NEXUS_STATSPLUS_ENABLED", "Shows your combat stats on screen.")
        b:Section("Behaviour")
        for _, stat in ipairs({
            { "showPrimaryStat", "Primary stat" }, { "showHaste", "Haste" }, { "showMastery", "Mastery" },
            { "showCriticalStrike", "Critical strike" }, { "showVersatility", "Versatility" },
            { "showArmor", "Armour (tanks)" }, { "showMeleeAvoidance", "Melee avoidance (tanks)" },
        }) do
            b:Toggle({ variable = "NEXUS_STATSPLUS_" .. stat[1]:upper(), path = "statsPlus." .. stat[1], label = stat[2] })
        end
        b:Section("Appearance")
        b:Dropdown({ variable = "NEXUS_STATSPLUS_STYLE", path = "statsPlus.style", label = "Style", choices = { { "VERTICAL", "One stat per line" }, { "HORIZONTAL", "All on one line" } } })
        b:Dropdown({ variable = "NEXUS_STATSPLUS_ALIGNMENT", path = "statsPlus.textAlignment", label = "Alignment", choices = ALIGNMENTS })
        b:Dropdown({ variable = "NEXUS_STATSPLUS_GROWTH_DIRECTION", path = "statsPlus.textGrowthDirection", label = "Growth", choices = { { "DOWN", "Down" }, { "UP", "Up" } } })
        b:Slider({ variable = "NEXUS_STATSPLUS_FONTSIZE", path = "statsPlus.fontSize", label = "Font size", min = 0, max = 100, step = 2 })
        b:Section("Position")
        b:EditLayout()
    end })

NX:RegisterPage({ key = "talents", category = "Leveling", title = "Talents", aliases = { "talent" }, summary = "Spend talent points as you level",
    build = function(b)
        local talents = NX.parts.talents
        b:Module("talents", "NexusSuite_Talents", "Spends talent points from level 10 to 89. Check the target build before you turn this on.")
        b:Section("Actions")
        b:Button("Status", "Show status", talents.ShowStatus, "Show the current build in chat.")
        b:Button("Target build", "List talents", function() talents.ShowNodes(nil, "target") end, "List the target build in chat. Use /nx talents build to change it.")
        b:Button("Spend points", "Spend now", talents.ProcessNow, "Try again after a problem.")
    end })

NX:RegisterPage({ key = "treatises", category = "Professions", title = "Treatises", aliases = { "treatise" }, summary = "Take this week's treatises from the Warband bank",
    build = function(b)
        b:Module("treatises", "NEXUS_AUTO_WITHDRAW_TREATISE_ENABLED", "When you open the bank, takes one Midnight treatise for each profession that still needs it this week.")
    end })

NX:RegisterPage({ key = "gear", category = "Warband Bank", title = "Warbound Gear", aliases = { "warbank" }, summary = "Remind you to bank warbound gear",
    build = function(b)
        b:Module("gear", "NEXUS_BANK_WARBOUND_ITEMS_ENABLED", "Shows a reminder when your bags hold warbound gear.")
        b:Section("Appearance")
        b:Toggle({ variable = "NEXUS_BANK_WARBOUND_ITEMS_FLASH_TEXT", path = "alerts.bankWarboundItems.flashText", label = "Flash", tip = "Make the text flash." })
        b:Slider({ variable = "NEXUS_BANK_WARBOUND_ITEMS_TEXT_SIZE", path = "alerts.bankWarboundItems.textSize", label = "Font size", min = 12, max = 96 })
        b:Color({ variable = "NEXUS_BANK_WARBOUND_ITEMS_COLOR", path = "alerts.bankWarboundItems.color" })
        b:Dropdown({ variable = "NEXUS_BANK_WARBOUND_ITEMS_ALIGN", path = "alerts.bankWarboundItems.align", label = "Alignment", choices = ALIGNMENTS })
        b:Section("Position")
        b:EditLayout()
        b:Section("Actions")
        b:Preview()
    end })

NX:RegisterPage({ key = "waypoints", category = "Maps", title = "Waypoints", aliases = { "waypoint" }, summary = "Track and highlight map pins",
    build = function(b)
        b:Module("waypointTracking", "NEXUS_AUTO_TRACK_MAP_PINS", "Tracks a map pin as soon as you place it.")
        b:Module("waypointDistance", "NEXUS_UNLIMITED_MAP_PIN_DISTANCE", "Keeps the marker on screen however far away it is.")
        b:Module("waypointMarker", "NEXUS_HIGHLIGHTED_QUEST_MARKER", "Draws a clear marker over whatever you are tracking.")
        b:Dropdown({ variable = "NEXUS_HIGHLIGHTED_QUEST_MARKER_STYLE", path = "interface.waypointTracking.highlightedQuestMarkerStyle", label = "Marker style",
            choices = { { "default", "Circle" }, { "huntersMark", "Hunter's Mark" } } })
    end })

NX:RegisterPage({ key = "quests", category = "Quests", title = "World Quests", aliases = { "worldquests" }, summary = "List world quests that reward gold",
    build = function(b)
        b:Module("quests", "NexusSuite_WorldGold", "Lists gold rewards beside the world map and the Prey map.")
    end })

NX:RegisterPage({ key = "tweaks", category = "Blizzard Tweaks", title = "Blizzard Tweaks", summary = "Single switches for Blizzard's interface",
    build = function(b)
        b:Section("Actions")
        b:Module("autoPlaceSpells", "NEXUS_AUTOPLACE_SPELLS_ENABLED", "Put newly learned spells on your action bars.")
        b:Module("autoDismount", "NEXUS_AUTODISMOUNT", "Using an ability on the ground dismounts you.")
        b:Module("autoDismountFlying", "NEXUS_AUTODISMOUNT_FLY", "Using an ability while flying dismounts you. You will fall.")
        b:Module("fortuneBags", "NEXUS_MYSTERIOUS_FORTUNE_BAGS_ENABLED", "Opens Weathered and Pristine Mysterious Satchels while Winds of Mysterious Fortune is active. Pauses in combat.")
        b:Module("achievementScreenshot", "NEXUS_ACH_SCREENSHOT_ENABLED", "Takes a screenshot when you earn an achievement.")
        b:Slider({ variable = "NEXUS_ACH_SCREENSHOT_DELAY", path = "automation.achievementScreenshot.delaySeconds", label = "Screenshot delay", min = 0, max = 10, step = 0.1, format = "seconds" })
        b:Section("Windows")
        b:Module("auctionHouse", "NEXUS_AH_CUR_EXP", "Turns on the current expansion filter each time the auction house opens.")
        b:Module("catalyst", "NEXUS_CATALYST_ENABLED", "Adds a button that converts an item without the wait or confirmation.")
        b:Module("firstCraft", "NEXUS_SIMPLE_FIRST_CRAFT_BONUS", "Marks recipes and orders that still give a first craft bonus.")
        b:Module("moneyFrame", "NEXUS_MONEY_FRAME_FIX_ENABLED", "Replaces the money line in tooltips to avoid a Blizzard error. Needs a UI reload.")
        b:Section("Hide")
        b:Module("extraActionArt", "NEXUS_HIDE_EXTRA_ACTION_ART", "Hides the artwork around the extra action and zone ability buttons. The buttons stay.")
        b:Module("talkingHead", "NEXUS_HIDE_TALKING_HEAD", "Hides the talking head window.")
        b:Module("screenshotStatus", "NEXUS_HIDE_SCREENSHOT_STATUS", "Hides the message shown after a screenshot.")
        b:Module("tutorials", "NEXUS_DISABLE_TUTORIALS", "Turns off most tutorial popups.")
        b:Module("microMenuPopups", "NEXUS_HIDE_MICROMENU_POPUPS", "Hides Blizzard's help popups, including the ones that point at the micro menu.")
        b:Section("Graphics")
        b:Module("motionSickness", "NEXUS_MOTION_SICKNESS_ENABLED", "Stops the screen darkening used by the motion sickness option.")
        b:Module("skyridingEffects", "NEXUS_SKYRIDING_EFFECTS_ENABLED", "Stops full-screen effects while skyriding.")
        b:Module("alwaysSharpen", "NEXUS_ALWAYS_SHARPEN_ENABLED", "Sharpens the image even at full render scale.")
    end })

NX:RegisterPage({ key = "layout", category = "General", title = "Layout", aliases = { "anchors" }, summary = "Move and resize what Nexus shows",
    commands = { { "edit", function() NX.OpenLayout() end, nil, "Open the layout editor" } },
    build = function(b) b:EditLayout() end })

NX:RegisterPage({ key = "shortcuts", category = "General", title = "Shortcuts", aliases = { "shortcut" }, summary = "Short commands such as /rl and /cdm",
    build = function(b)
        local variables = {
            quickReloadSlash = "NEXUS_QUICK_RELOAD_SLASH", quickCdmSlash = "NEXUS_QUICK_CDM_SLASH",
            quickWeakAurasCdmSlash = "NEXUS_QUICK_WA_CDM_SLASH", quickEditModeSlash = "NEXUS_QUICK_EDITMODE_SLASH",
        }
        for _, shortcut in ipairs(NX.Common.Shortcuts) do
            local commands = table.concat(shortcut.aliases, ", ")
            b:Toggle({ variable = variables[shortcut.option], path = "common.options." .. shortcut.option,
                label = shortcut.title, tip = "Use " .. commands .. ". Nexus leaves a command alone if Blizzard or another addon already uses it.",
                apply = function()
                    local skipped = NX.Common:SyncShortcut(shortcut)
                    if #skipped > 0 then
                        NX:Print("%s already does something else, so Nexus left it alone.", table.concat(skipped, ", "))
                    end
                end })
        end
    end })

NX:RegisterPage({ key = "general", category = "General", title = "General", summary = "Font, settings window and Lua errors",
    build = function(b)
        b:Dropdown({ variable = "NEXUS_ADDON_FONT_FAMILY", path = "media.fonts.addonFontPath", label = "Font",
            tip = "Used for all Nexus text.", apply = function() NX:RefreshModules() end,
            choices = function()
                local choices = {}
                for _, font in ipairs(FN:GetAvailableFontEntries()) do choices[#choices + 1] = { font.path, font.name } end
                return choices
            end })
        b:Toggle({ variable = "NEXUS_MOVE_SETTINGS_PANEL", path = "settings.panel.moveSettingsPanel", label = "Move the settings window",
            tip = "Drag the settings window. Its position is remembered.", apply = function() NX.Core:UpdateSettingsPanelMovable() end })
        b:Toggle({ variable = "NEXUS_ESC_CLOSE_CDM_EDITMODE", path = "common.options.allowEscCloseCdmEditMode", label = "Close editors with Esc",
            tip = "Esc closes the Cooldown Manager and Edit Mode.", apply = function() NX.Common:SyncEscCloseCdmEditMode() end })
        b:Module("luaErrors", "NEXUS_LUA_ERRORS", "Shows addon errors as they happen.")
    end })

local function byTitle(a, b)
    return a.title:lower() < b.title:lower()
end

-- Categories in the order the settings window shows them, each with its pages in order.
function S:GetCategories()
    local list, byName = {}, {}
    for _, page in ipairs(NX.Pages) do
        local name = page.category or page.title
        local category = byName[name]
        if not category then
            category = { title = name, pages = {} }
            byName[name] = category
            list[#list + 1] = category
        end
        category.pages[#category.pages + 1] = page
    end
    table.sort(list, byTitle)
    for _, category in ipairs(list) do table.sort(category.pages, byTitle) end
    return list
end

-- "On", "Off", or how many of a category's switches are on.
local function categoryStatus(category)
    local total, count = 0, 0
    for _, page in ipairs(category.pages) do
        for _, module in ipairs(NX:GetPageModules(page)) do
            total = total + 1
            if NX:IsModuleEnabled(module.key) then count = count + 1 end
        end
    end
    if total == 0 then return "" end
    local text = total > 1 and ("%d of %d on"):format(count, total) or count == 1 and "On" or "Off"
    return (count > 0 and "|cff40ff40%s|r" or "|cff999999%s|r"):format(text)
end

local function categorySummary(category)
    if #category.pages == 1 then return category.pages[1].summary end
    local titles = {}
    for index, page in ipairs(category.pages) do titles[index] = page.title end
    return table.concat(titles, ", ")
end

local ROW_HEIGHT = 26

local function createLanding(categories)
    local panel = CreateFrame("Frame")
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("Nexus")
    local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    hint:SetText("Choose a category, or type /nx help to list every command.")

    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 10, -64)
    scroll:SetPoint("BOTTOMRIGHT", -30, 6)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(600, #categories * ROW_HEIGHT)
    scroll:SetScrollChild(content)

    local statuses = {}
    for index, category in ipairs(categories) do
        local row = CreateFrame("Frame", nil, content)
        row:SetSize(600, ROW_HEIGHT)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
        local open = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        open:SetSize(160, 22)
        open:SetPoint("LEFT", 6, 0)
        open:SetText(category.title)
        open:SetScript("OnClick", function() S:OpenCategory(category.id) end)
        local status = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        status:SetPoint("LEFT", open, "RIGHT", 10, 0)
        status:SetWidth(76)
        status:SetJustifyH("LEFT")
        statuses[category] = status
        local summary = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        summary:SetPoint("LEFT", status, "RIGHT", 6, 0)
        summary:SetWidth(330)
        summary:SetJustifyH("LEFT")
        summary:SetText(categorySummary(category))
    end
    panel:SetScript("OnShow", function()
        for category, status in pairs(statuses) do status:SetText(categoryStatus(category)) end
    end)
    return panel
end

function S:Register()
    if self.categoryID then return end
    local categories = self:GetCategories()
    local parent = Settings.RegisterCanvasLayoutCategory(createLanding(categories), "Nexus")
    self.categoryID = parent:GetID()
    for _, entry in ipairs(categories) do
        local category, layout = Settings.RegisterVerticalLayoutSubcategory(parent, entry.title)
        entry.id = category:GetID()
        local shared = #entry.pages > 1
        for _, page in ipairs(entry.pages) do
            page.categoryID, page.heading = entry.id, shared and page.title or nil
            page.build(S.NewBuilder(page, category, layout, shared))
        end
    end
    Settings.RegisterAddOnCategory(parent)
    SettingsPanel:HookScript("OnHide", function() NX:StopPreviews() end)
end

function S:OpenCategory(categoryID, heading)
    if InCombatLockdown() then return NX:Print("The settings can't be opened in combat.") end
    Settings.OpenToCategory(categoryID or self.categoryID, heading)
end

function S:Open(pageKey)
    local page = pageKey and NX:GetPage(pageKey)
    if page then return self:OpenCategory(page.categoryID, page.heading) end
    self:OpenCategory()
end
