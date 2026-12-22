-- One list of modules and settings pages. It drives start-up, /nx and the settings panel.
local NX = Nexus

local modules, moduleByKey = {}, {}
local pages, pageByToken = {}, {}
NX.Modules, NX.Pages = modules, pages

-- One failing module must not stop the others from starting.
local protect = securecallfunction or function(fn, ...) return fn(...) end

function NX:Print(message, ...)
    if select("#", ...) > 0 then message = message:format(...) end
    print("|cffffd200Nexus:|r " .. message)
end

-- Options are addressed by dotted path, so settings, defaults and commands share one name.
local function resolve(root, path)
    local parent, key = root, nil
    for part in path:gmatch("[^.]+") do
        if key then
            parent = parent and parent[key]
        end
        key = part
    end
    return parent, key
end

function NX:GetOption(path)
    local parent, key = resolve(self.DB, path)
    if parent then return parent[key] end
end

function NX:GetDefault(path)
    local parent, key = resolve(self.Defaults, path)
    if parent then return parent[key] end
end

function NX:SetOption(path, value)
    local parent, key = resolve(self.DB, path)
    parent[key] = value
end

--[[
Module fields:
  key, title      identity
  page            key of the settings page and /nx command it belongs to (default: key)
  option          path of its on/off option, or get/set functions for other storage
  cvar, inverted  option mirrors this CVar
  object          may define Enable(byUser), Disable(byUser), Refresh, TogglePreview, StopPreview
  commands        list of { name, handler(args, name), arguments, description }
  secure          true when it cannot be switched in combat
]]
function NX:RegisterModule(module)
    assert(not moduleByKey[module.key], module.key)
    module.page = module.page or module.key
    module.object = module.object or {}
    modules[#modules + 1] = module
    moduleByKey[module.key] = module
    return module
end

function NX:GetModule(key)
    return moduleByKey[key]
end

function NX:IsModuleEnabled(key)
    local module = moduleByKey[key]
    if module.get then return module.get() == true end
    return self:GetOption(module.option) == true
end

function NX:SyncModule(key, byUser)
    local module = moduleByKey[key]
    local object, enabled = module.object, self:IsModuleEnabled(key)
    if module.cvar and byUser then
        self.CVars:SetBool(module.cvar, enabled ~= (module.inverted == true))
    end
    if enabled ~= (module.active == true) then
        module.active = enabled
        local change = enabled and object.Enable or object.Disable
        if change then change(object, byUser) end
    elseif enabled and byUser and object.Refresh then
        object:Refresh()
    end
end

function NX:SetModuleEnabled(key, enabled)
    local module = moduleByKey[key]
    if module.secure and InCombatLockdown() then
        self:Print("%s can't be changed in combat.", module.title)
        return false
    end
    if module.set then module.set(enabled) else self:SetOption(module.option, enabled) end
    self:SyncModule(key, true)
    if module.variable then Settings.NotifyUpdate(module.variable) end
    return true
end

function NX:StartModules()
    for _, module in ipairs(modules) do
        protect(self.SyncModule, self, module.key)
    end
end

-- Font or colour changes that affect several modules.
function NX:RefreshModules()
    for _, module in ipairs(modules) do
        if module.active and module.object.Refresh then protect(module.object.Refresh, module.object) end
    end
end

function NX:StopPreviews()
    for _, module in ipairs(modules) do
        if module.object.StopPreview then protect(module.object.StopPreview, module.object) end
    end
end

--[[
Page fields: key, title, category, aliases, summary, build(builder), commands.
Pages with the same category are shown together in the settings window.
A page is also a /nx command. Its on/off commands act on its only switchable module.
]]
function NX:RegisterPage(page)
    pages[#pages + 1] = page
    local tokens = { page.key }
    for _, alias in ipairs(page.aliases or {}) do tokens[#tokens + 1] = alias end
    for _, token in ipairs(tokens) do
        assert(not pageByToken[token], token)
        pageByToken[token] = page
    end
end

function NX:GetPage(token)
    return pageByToken[token]
end

function NX:GetPageModules(page)
    local found = {}
    for _, module in ipairs(modules) do
        if module.page == page.key then found[#found + 1] = module end
    end
    return found
end

local function commandList(page)
    local list = {}
    local attached = NX:GetPageModules(page)
    for _, command in ipairs(page.commands or {}) do list[#list + 1] = command end
    for _, module in ipairs(attached) do
        for _, command in ipairs(module.commands or {}) do list[#list + 1] = command end
    end
    return list, attached
end

local function onOff(enabled)
    return enabled and "|cff40ff40on|r" or "|cffff6060off|r"
end

local function printStatus(attached)
    for _, module in ipairs(attached) do
        NX:Print("%s is %s.", module.title, onOff(NX:IsModuleEnabled(module.key)))
    end
end

local function help(token)
    token = token:lower()
    if token == "" then
        NX:Print("/nx opens the settings. /nx <module> opens that module's page.")
        local sorted = { unpack(pages) }
        table.sort(sorted, function(a, b) return a.key < b.key end)
        for _, page in ipairs(sorted) do
            NX:Print("|cffffffff/nx %s|r - %s", page.key, page.summary)
        end
        NX:Print("Use /nx help <module> to list its commands.")
        return
    end
    local page = pageByToken[token]
    if not page then
        NX:Print("There is no module called \"%s\". Use /nx help.", token)
        return
    end
    local list, attached = commandList(page)
    NX:Print("|cffffffff/nx %s|r - %s", page.key, page.summary)
    if page.aliases and #page.aliases > 0 then
        NX:Print("Also: /nx %s", table.concat(page.aliases, ", /nx "))
    end
    if #attached == 1 then NX:Print("|cffffffff/nx %s on, off, toggle|r", page.key) end
    local ownStatus
    for _, command in ipairs(list) do
        if command[1] == "status" then ownStatus = true end
        local usage = command[3] and command[1] .. " " .. command[3] or command[1]
        NX:Print("|cffffffff/nx %s %s|r - %s", page.key, usage, command[4])
    end
    if #attached > 0 and not ownStatus then
        NX:Print("|cffffffff/nx %s status|r - Show whether it is on", page.key)
    end
end

function NX.Dispatch(message)
    -- Only command words are lowered: talent export strings are case-sensitive.
    local token, rest = tostring(message or ""):match("^%s*(%S*)%s*(.-)%s*$")
    token = token:lower()
    if token == "" then return NX.Settings:Open() end
    if token == "help" or token == "?" then return help(rest) end

    local page = pageByToken[token]
    if not page then
        NX:Print("Unknown command \"%s\". Use /nx help.", token)
        return
    end
    local name, args = rest:match("^(%S*)%s*(.-)$")
    name = name:lower()
    if name == "" then return NX.Settings:Open(page.key) end
    if name == "help" or name == "?" then return help(page.key) end

    local list, attached = commandList(page)
    for _, command in ipairs(list) do
        if command[1] == name then return command[2](args, name) end
    end
    if name == "status" and #attached > 0 then return printStatus(attached) end
    if #attached == 1 and (name == "on" or name == "off" or name == "toggle") then
        local key = attached[1].key
        local enabled = name == "on" or (name == "toggle" and not NX:IsModuleEnabled(key))
        if NX:SetModuleEnabled(key, enabled) then printStatus(attached) end
        return
    end
    NX:Print("Unknown option \"%s\". Use /nx help %s.", name, page.key)
end

SLASH_NEXUS1 = "/nx"
SLASH_NEXUS2 = "/nexus"
SlashCmdList.NEXUS = NX.Dispatch
