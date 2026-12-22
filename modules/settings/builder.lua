-- Adds options to a settings page. Every page uses these, so they all look and act alike.
local NX = Nexus
NX.Settings = NX.Settings or {}
local S = NX.Settings
local FN = NX.Functions

local Builder = {}
Builder.__index = Builder

-- Pages that share a category each start with their own heading.
function S.NewBuilder(page, category, layout, shared)
    local builder = setmetatable({ page = page, category = category, layout = layout, shared = shared }, Builder)
    if shared then builder:Heading(page.title) end
    return builder
end

function Builder:Heading(title)
    self.layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(title))
end

local COMMON = { Behaviour = true, Appearance = true, Position = true, Actions = true }

-- On a shared category, common sections follow on without a heading and the rest name their page.
function Builder:Section(title)
    if not self.shared then return self:Heading(title) end
    if COMMON[title] and not self.divided then return end
    self.divided = true
    self:Heading(self.page.title .. ": " .. title)
end

-- An option is usable when every option above it is on.
local function isUsable(node)
    while node do
        if not node.setting:GetValue() then return false end
        node = node.parent
    end
    return true
end

local function notifyChildren(node)
    for _, child in ipairs(node.children) do
        if #child.children > 0 then
            child.setting:NotifyUpdate()
            notifyChildren(child)
        end
    end
end

--[[
Option fields:
  variable   setting name, which must never change
  label, tip
  path       option path in the saved settings, or get, set and default
  parent     option that must be on (default: the page's Enable option, false for none)
  apply      runs after a change (default: refresh the current module)
]]
local function add(self, option, kind, create)
    local module = self.module
    local node = { children = {} }
    local get = option.get or function() return NX:GetOption(option.path) end
    local set = option.set or function(value) NX:SetOption(option.path, value) end
    local default = option.default
    if default == nil then default = NX:GetDefault(option.path) end

    node.setting = Settings.RegisterProxySetting(self.category, option.variable, kind, option.label, default, get,
        function(value)
            if option.clean then
                value = option.clean(value)
                -- The slider shows a rounded copy of finer values typed in chat. Keep the original.
                if value == option.clean(get()) then return end
            end
            set(value)
            if option.apply then
                option.apply(value)
            elseif module then
                NX:SyncModule(module.key, true)
            end
            notifyChildren(node)
        end)
    local initializer = create(node.setting)
    node.initializer = initializer

    if option.parent ~= false then node.parent = option.parent or self.master end
    if node.parent then
        table.insert(node.parent.children, node)
        initializer:SetParentInitializer(node.parent.initializer, function() return isUsable(node.parent) end)
    end
    return node
end

function Builder:Toggle(option)
    return add(self, option, Settings.VarType.Boolean, function(setting)
        return Settings.CreateCheckbox(self.category, setting, option.tip)
    end)
end

-- The switch for a whole module. Options added after it belong to that module.
function Builder:Module(key, variable, tip, default)
    local module = NX:GetModule(key)
    local alone = #NX:GetPageModules(self.page) == 1
    if default == nil and module.option then default = NX:GetDefault(module.option) end
    self.module, self.master = module, nil
    module.variable = variable
    self.master = self:Toggle({
        variable = variable,
        label = alone and "Enable" or module.title,
        tip = tip,
        default = default or false,
        parent = false,
        get = function() return NX:IsModuleEnabled(key) end,
        set = function(value)
            if not NX:SetModuleEnabled(key, value) then
                -- Refused in combat, so put the checkbox back.
                C_Timer.After(0, function() Settings.NotifyUpdate(variable) end)
            end
        end,
        apply = function() end,
    })
    return self.master
end

-- Options added after this don't belong to a module.
function Builder:NoModule()
    self.module, self.master = nil, nil
end

local FORMATS = {
    percent = function(value) return ("%d%%"):format(value) end,
    fraction = function(value) return ("%d%%"):format(value * 100 + 0.5) end,
    decimal = function(value) return ("%.1f"):format(value) end,
    seconds = function(value) return ("%.1f s"):format(value) end,
}

function Builder:Slider(option)
    local step = option.step or 1
    option.clean = function(value)
        return tonumber(("%.2f"):format(math.floor(value / step + 0.5) * step))
    end
    return add(self, option, Settings.VarType.Number, function(setting)
        local options = Settings.CreateSliderOptions(option.min, option.max, step)
        options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right,
            FORMATS[option.format] or option.format or tostring)
        return Settings.CreateSlider(self.category, setting, options, option.tip)
    end)
end

-- choices is a list of { value, text }, or a function that returns one.
function Builder:Dropdown(option)
    return add(self, option, Settings.VarType.String, function(setting)
        return Settings.CreateDropdown(self.category, setting, function()
            local container = Settings.CreateControlTextContainer()
            local choices = option.choices
            if type(choices) == "function" then choices = choices() end
            for _, choice in ipairs(choices) do container:Add(choice[1], choice[2]) end
            return container:GetData()
        end, option.tip)
    end)
end

function Builder:Color(option)
    option.label = option.label or "Font colour"
    option.choices = function()
        local choices, listed = {}, false
        local current = tostring(NX:GetOption(option.path)):upper()
        for _, color in ipairs(FN.COLORS) do
            listed = listed or color.hex:upper() == current
            choices[#choices + 1] = { color.hex, ("|cff%s%s|r"):format(color.hex:sub(2), color.name) }
        end
        if not listed then
            table.insert(choices, 1, { NX:GetOption(option.path), ("|cff%sCustom|r"):format(current:sub(2, 7)) })
        end
        return choices
    end
    return self:Dropdown(option)
end

function Builder:Button(name, text, click, tip)
    self.layout:AddInitializer(CreateSettingsButtonInitializer(name, text, click, tip, true))
end

function Builder:Preview()
    local object = self.module.object
    self:Button("Preview", "Preview", function() object:TogglePreview() end, "Show an example. Closing the settings hides it.")
end

function Builder:EditLayout()
    self:Button("Position", "Edit layout", NX.OpenLayout, "Move and resize everything Nexus shows on screen.")
end
