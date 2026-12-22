-- Short commands such as /rl and /cdm, and closing Blizzard's editors with Escape.
local NX = Nexus
NX.Common = NX.Common or {}
local CM = NX.Common

local ESCAPE_FRAMES = { "CooldownViewerSettings", "EditModeManagerFrame", "EditModeSystemSettingsDialog" }

local function setEscClosable(name, enabled)
    -- Edit the list in place. Assigning the global again would taint it.
    for index = #UISpecialFrames, 1, -1 do
        if UISpecialFrames[index] == name then
            if enabled then return end
            table.remove(UISpecialFrames, index)
        end
    end
    if enabled then table.insert(UISpecialFrames, name) end
end

function CM:SyncEscCloseCdmEditMode()
    local enabled = NX.DB.common.options.allowEscCloseCdmEditMode
    for _, name in ipairs(ESCAPE_FRAMES) do setEscClosable(name, enabled) end
end

local function outOfCombat(run)
    return function()
        if InCombatLockdown() then return NX:Print("You can't do that in combat.") end
        run()
    end
end

local toggleCooldownManager = outOfCombat(function()
    if not CooldownViewerSettings then return NX:Print("The Cooldown Manager isn't available.") end
    CooldownViewerSettings:SetShown(not CooldownViewerSettings:IsShown())
end)

local openEditMode = outOfCombat(function()
    ShowUIPanel(EditModeManagerFrame)
end)

CM.Shortcuts = {
    { option = "quickReloadSlash", token = "NEXUS_RL", aliases = { "/rl" }, title = "Reload the UI",
        run = function() C_UI.Reload() end },
    { option = "quickCdmSlash", token = "NEXUS_CD", aliases = { "/cd", "/cdm" }, title = "Cooldown Manager",
        run = toggleCooldownManager },
    { option = "quickWeakAurasCdmSlash", token = "NEXUS_WA_CDM", aliases = { "/wa" }, title = "Cooldown Manager (WeakAuras habit)",
        run = toggleCooldownManager },
    { option = "quickEditModeSlash", token = "NEXUS_EDITMODE", aliases = { "/em", "/edit", "/editmode", "/editmenu" }, title = "Edit Mode",
        run = openEditMode },
}

-- Commands that Blizzard or another addon already uses. In 12.1.7 Blizzard has its own /cdm, and /cd starts a countdown.
local function takenAliases()
    local taken = {}
    for token in pairs(SlashCmdList) do
        local index = 1
        local alias = _G["SLASH_" .. token .. index]
        while alias do
            taken[tostring(alias):lower()] = token
            index = index + 1
            alias = _G["SLASH_" .. token .. index]
        end
    end
    return taken
end

-- Claims the commands nobody else uses and returns the ones left alone.
function CM:SyncShortcut(shortcut)
    local skipped = {}
    if shortcut.registered or not NX.DB.common.options[shortcut.option] then return skipped end
    shortcut.registered = true
    local taken, count = takenAliases(), 0
    for _, alias in ipairs(shortcut.aliases) do
        if taken[alias] then
            skipped[#skipped + 1] = alias
        else
            count = count + 1
            _G["SLASH_" .. shortcut.token .. count] = alias
        end
    end
    if count == 0 then return skipped end
    SlashCmdList[shortcut.token] = function()
        if NX.DB.common.options[shortcut.option] then
            shortcut.run()
        else
            NX:Print("%s is turned off in the settings.", shortcut.title)
        end
    end
    return skipped
end

function CM:Init()
    for _, shortcut in ipairs(self.Shortcuts) do self:SyncShortcut(shortcut) end
    self:SyncEscCloseCdmEditMode()
end
