Nexus = Nexus or {}
local NX = Nexus
NX.routesAvailable = APR and APR.RouteQuestStepList and APR.EXPANSIONS and APR.CATEGORIES
    and LibStub("HereBeDragons-2.0", true) ~= nil

NX.name = "Nexus"

NexusSuiteDB = NexusSuiteDB or {}

local defaults = {
    common = {
        options = {
            quickReloadSlash = true,
            quickCdmSlash = true,
            quickWeakAurasCdmSlash = true,
            quickEditModeSlash = true,
            allowEscCloseCdmEditMode = true,
        },
    },

    settings = {
        panel = {
            moveSettingsPanel = true,
        },
    },

    media = {
        fonts = {
            addonFontPath = "Fonts\\FRIZQT__.TTF",
        },
    },

    dungeonsRaids = {
        greatVault = {
            enabled = false,
            anchorX = 0,
            anchorY = 0,
            fontSize = 48,
            flashing = true,
        },
    },

    automation = {
        mysteriousFortuneBags = {
            enabled = false,
        },
        achievementScreenshot = {
            enabled = false,
            delaySeconds = 0.5,
        },
        cinematics = {
            autoSkip = false,
            quickSkip = false,
            scenes = "never",
            movies = "never",
        },
    },

    combat = {
        crosshair = {
            show = false,
            size = 18,
            thickness = 2,
            color = "#FFFFFF",
            alpha = 1.0,
        },
        mouseCursor = {
            enabled = false,
            size = 32,
            alpha = 1.0,
            strata = "TOOLTIP",
            color = "#FFFFFF",
            hz = 120,
            texture = "circle.tga",
            animationsEnabled = false,
            pulsing = false,
            flashing = false,
            rotating = false,
            pulseSpeedHz = 2.2,
            flashSpeedHz = 4.0,
            rotateRps = 0.5,
        },
        extraActionArtwork = {
            enabled = false,
        },
    },

    interface = {
        lowDurability = {
            enabled = false,
            anchorX = 0,
            anchorY = 0,
            fontSize = 48,
            threshold = 20,
            flashing = true,
            color = "#FFFF00",
        },
        moneyFrameFix = {
            enabled = false,
        },
        motionSickness = {
            enabled = false,
        },
        skyridingEffects = {
            enabled = false,
        },
        alwaysSharpen = {
            enabled = false,
        },
        enhancedErrorText = {
            enabled = false,
            fontSize = 22,
            width = 800,
            height = 120,
            offsetY = 0,
            outline = true,
        },
        cleanObjectiveTracker = {
            enabled = false,
            hideBackground = true,
            hideTitle = true,
        },
        coordinates = {
            map = false,
            minimap = false,
        },
        waypointTracking = {
            autoTrackMapPins = true,
            unlimitedMapPinDistance = false,
            highlightedQuestMarker = false,
            highlightedQuestMarkerStyle = "default",
        },
        minimap = {
            zoomoutEnabled = false,
            zoomoutDelaySeconds = 3,
            zoomoutTargetZoom = 0,
        },
        clickableBuffs = {
            enabled = false,
            anchorX = 0,
            anchorY = 0,
            iconSize = 48,
            textSize = 18,
            iconZoomPct = 15,
            flashMissing = false,
        },
    },

    system = {
        autoPlaceSpells = {
            enabled = true,
        },
        catalyst = {
            enabled = true,
        },
        hideTalkingHead = {
            enabled = false,
        },
        luaErrors = {
            enabled = false,
        },
        tutorials = {
            disabled = false,
            hideMicroMenuPopups = false,
        },
        hideScreenshotStatus = {
            enabled = false,
        },
        deleteDialog = {
            enabled = false,
        },
        autoConfirmDialogs = {
            enabled = false,
            replaceEnchant = true,
            acceptSockets = true,
        },
        -- These follow Blizzard's CVars. A new profile copies the current CVar values.
        autoDismount = {
            enabled = true,
            flying = false,
        },
        questTrackerState = {
            enabled = false,
            collapsed = nil,
        },
        auctionHouse = {
            currentExpansionOnly = false,
        },
    },

    professions = {
        craftingOrderFilterDefaults = {
            enabled = true,
            showLearned = true,
            haveMaterials = false,
            showUnlearned = true,
            hasSkillUp = false,
            firstCraftBonus = false,
        },
        simpleFirstCraftBonus = {
            enabled = true,
        },
        autoWithdrawTreatise = {
            enabled = false,
        },
        artisanMoxieBags = {
            enabled = true,
            textSize = 22,
            anchorX = 0,
            anchorY = 220,
        },
        moxieOnProfessionFrame = {
            enabled = true,
        },
    },

    alerts = {
        bankWarboundItems = {
            enabled = false,
            textSize = 48,
            align = "CENTER",
            flashText = false,
            color = "#FFD133",
            anchorX = 0,
            anchorY = 300,
        },
    },

    statsPlus = {
        enabled = false,
        anchorX = 0,
        anchorY = 0,
        style = "VERTICAL",
        textAlignment = "LEFT",
        textGrowthDirection = "DOWN",
        fontSize = 14,
        showPrimaryStat = true,
        showHaste = true,
        showMastery = true,
        showCriticalStrike = true,
        showVersatility = true,
        showArmor = true,
        showMeleeAvoidance = true,
    },

    portals = {
        enabled = false,
        showLegacyPortals = true,
        anchorX = 0,
        anchorY = -35,
        topRowMax = 8,
        topRowHeightPct = 80,
        perRow = 12,
        smallRowHeightPct = 80,
        spacing = 2,
    },

    merchant = {
        sellJunk = false,
        repair = false,
    },

    turnIn = {
        enabled = false,
        quests = "daily",
        trivial = false,
        completeOnly = false,
        bypassKey = "SHIFT",
        share = false,
        showIcons = true,
        skippedQuests = {},
        skippedNPCs = {},
        rewardText = true,
        reward = "none",
        fallbackToValue = false,
        autoEquip = false,
        tournament = "purse",
        skipRelics = true,
        skipArtifactPower = true,
        weapon = {
            ["0"] = false,
            ["1"] = false,
            ["4"] = false,
            ["5"] = false,
            ["6"] = false,
            ["7"] = false,
            ["8"] = false,
            ["9"] = false,
            ["10"] = false,
            ["15"] = false,
            ranged = false,
        },
        armorType = "none",
        armor = { shield = false, jewelry = false, offhand = false, cloak = false },
        stat = {
            ITEM_MOD_STRENGTH_SHORT = false,
            ITEM_MOD_AGILITY_SHORT = false,
            ITEM_MOD_INTELLECT_SHORT = false,
        },
        secondary = {
            ITEM_MOD_CRIT_RATING_SHORT = false,
            ITEM_MOD_HASTE_RATING_SHORT = false,
            ITEM_MOD_MASTERY_RATING_SHORT = false,
            ITEM_MOD_VERSATILITY = false,
            ITEM_MOD_CR_LIFESTEAL_SHORT = false,
            ITEM_MOD_SPELL_POWER_SHORT = false,
        },
        darkmoonTravel = true,
        darkmoonCannon = true,
        darkmoonGames = true,
        healBattlePets = false,
        kyrianSteward = false,
        covenantSwap = false,
    },

    worldGold = true,
    delveWarningEnabled = true,
    delveWarning = {
        anchorX = 0,
        anchorY = 0,
    },
    layout = {},
}

NX.Defaults = defaults

local function ApplyDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then
                dst[k] = {}
            end
            ApplyDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

NX.CVars = NX.CVars or {}
local CV = NX.CVars

function CV:Get(name)
    local ok, value = pcall(C_CVar.GetCVar, name)
    if ok then return value end
end

function CV:Set(name, value)
    value = tostring(value)
    if self:Get(name) ~= value then
        pcall(C_CVar.SetCVar, name, value)
    end
end

function CV:GetBool(name, fallback)
    local value = self:Get(name)
    if value == "1" then return true end
    if value == "0" then return false end
    return fallback and true or false
end

function CV:SetBool(name, enabled)
    self:Set(name, enabled and "1" or "0")
end

-- Gives a module Enable and Disable methods that hold a CVar at one value and
-- return it to the player's own value afterwards.
function CV:Hold(object, path, name, value)
    local frame

    function object:Enable(byUser)
        if byUser then NX:GetOption(path).previous = CV:GetBool(name) end
        if not frame then
            frame = CreateFrame("Frame")
            frame:SetScript("OnEvent", function(_, _, changed)
                if changed == name then CV:SetBool(name, value) end
            end)
        end
        frame:RegisterEvent("CVAR_UPDATE")
        CV:SetBool(name, value)
    end

    function object:Disable()
        frame:UnregisterAllEvents()
        local config = NX:GetOption(path)
        local previous = config.previous
        if previous == nil then
            local ok, default = pcall(C_CVar.GetCVarDefault, name)
            previous = ok and default == "1"
        end
        config.previous = nil
        CV:SetBool(name, previous)
    end
end

local function SeedCVarBackedDefaults(db)
    if not db or db._cvarSeeded then return end

    db.system = db.system or {}
    db.system.luaErrors = db.system.luaErrors or {}
    db.system.luaErrors.enabled = CV:GetBool("scriptErrors", db.system.luaErrors.enabled == true)

    db.system.tutorials = db.system.tutorials or {}
    local showTutorials = CV:GetBool("showTutorials", db.system.tutorials.disabled ~= true)
    db.system.tutorials.disabled = not showTutorials

    db.system.autoDismount = db.system.autoDismount or {}
    db.system.autoDismount.enabled = CV:GetBool("autoDismount", db.system.autoDismount.enabled ~= false)
    db.system.autoDismount.flying = CV:GetBool("autoDismountFlying", db.system.autoDismount.flying ~= false)

    db.system.autoPlaceSpells = db.system.autoPlaceSpells or {}
    db.system.autoPlaceSpells.enabled = CV:GetBool("AutoPushSpellToActionBar", db.system.autoPlaceSpells.enabled == true)

    db._cvarSeeded = true
end

local function MigrateLegacyGreatVault(db)
    if type(db) ~= "table" then
        return
    end

    local legacy = db.vault
    if type(legacy) ~= "table" then
        return
    end

    db.dungeonsRaids = db.dungeonsRaids or {}
    db.dungeonsRaids.greatVault = db.dungeonsRaids.greatVault or {}
    local target = db.dungeonsRaids.greatVault

    if target.enabled == nil and legacy.enabled ~= nil then
        target.enabled = legacy.enabled and true or false
    end
    if target.anchorX == nil and legacy.anchorX ~= nil then
        target.anchorX = legacy.anchorX
    end
    if target.anchorY == nil then
        if legacy.anchorY ~= nil then
            target.anchorY = legacy.anchorY
        elseif legacy.offsetY ~= nil then
            target.anchorY = legacy.offsetY
        end
    end
    if target.fontSize == nil and legacy.fontSize ~= nil then
        target.fontSize = legacy.fontSize
    end
    if target.flashing == nil and legacy.flashing ~= nil then
        target.flashing = legacy.flashing and true or false
    end
end

local function MigrateLegacyAddonFont(db)
    if type(db) ~= "table" then
        return
    end

    db.media = db.media or {}
    db.media.fonts = db.media.fonts or {}

    if type(db.media.fonts.addonFontPath) == "string" and db.media.fonts.addonFontPath ~= "" then
        return
    end

    local candidates = {
        db.dungeonsRaids and db.dungeonsRaids.greatVault and db.dungeonsRaids.greatVault.fontPath,
        db.interface and db.interface.lowDurability and db.interface.lowDurability.fontPath,
        db.vault and db.vault.fontPath,
    }

    for _, path in ipairs(candidates) do
        if type(path) == "string" and path ~= "" then
            db.media.fonts.addonFontPath = path
            return
        end
    end
end

local function InitDB()
    NexusSuiteDB = NexusSuiteDB or {}
    MigrateLegacyGreatVault(NexusSuiteDB)
    MigrateLegacyAddonFont(NexusSuiteDB)
    ApplyDefaults(NexusSuiteDB, defaults)
    SeedCVarBackedDefaults(NexusSuiteDB)
    -- Blizzard removed Minimap:SetBlipTexture, so resource icons no longer exist.
    NexusSuiteDB.interface.minimap.enhancedResourceIconsMode = nil
    NexusSuiteDB.interface.minimap.enhancedResourceIconsEnabled = nil
    NX.DB = NexusSuiteDB
end

NX.InitDB = InitDB
NX.Core = NX.Core or {}
local C = NX.Core

C._settingsMovableInit = C._settingsMovableInit or false

local function GetSettingsPanel()
    if _G.SettingsPanel then return _G.SettingsPanel end
    return nil
end

function C:UpdateSettingsPanelMovable()
    if not NX.DB then return end

    local panel = GetSettingsPanel()
    if not panel then return end

    if NX.DB.settings.panel.moveSettingsPanel then
        panel:SetMovable(true)
        panel:EnableMouse(true)
        panel:RegisterForDrag("LeftButton")

        if not self._settingsMovableInit then
            self._settingsMovableInit = true
            panel:HookScript("OnDragStart", function(p)
                if p:IsMovable() then
                    p:StartMoving()
                end
            end)

            panel:HookScript("OnDragStop", function(p)
                p:StopMovingOrSizing()
                local point, _, relPoint, x, y = p:GetPoint(1)
                NX.DB.settingsPanelPoint = point
                NX.DB.settingsPanelRelPoint = relPoint
                NX.DB.settingsPanelX = x
                NX.DB.settingsPanelY = y
            end)
        end

        local point = NX.DB.settingsPanelPoint
        local relPoint = NX.DB.settingsPanelRelPoint
        local x = NX.DB.settingsPanelX
        local y = NX.DB.settingsPanelY

        if point and relPoint and x and y then
            panel:ClearAllPoints()
            panel:SetPoint(point, UIParent, relPoint, x, y)
        end
    else
        panel:StopMovingOrSizing()
        panel:SetMovable(false)
        panel:RegisterForDrag()
        panel:EnableMouse(true)
    end
end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    InitDB()
    NX.Common:Init()
    NX.CVarStateSync:Start()
    NX.AutoSell.Init()
    NX.TurnIn:ImportLegacy()
    NX:StartModules()
    NX.Settings:Register()
    C:UpdateSettingsPanelMovable()
end)
