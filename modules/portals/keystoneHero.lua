-- Dungeon portal buttons under the group finder window.
local NX = Nexus
NX.Portals = NX.Portals or {}
local P = NX.Portals
local FN = NX.Functions

local WIDTH = 565
local GLOBAL_COOLDOWN = 1.5

P.List = {
    { spellID = 1286807, spellName = "Path of the Worthy Aspirant", text = "DEN" },
    { spellID = 1286812, spellName = "Path of Venomous Evolution", text = "FANG" },
    { spellID = 1286801, spellName = "Path of the Blooming Verdure", text = "TBV" },
    { spellID = 1286804, spellName = "Path of the Brutal Combatant", text = "VSA" },
    { spellID = 1286828, spellName = "Path of the Sacred Temple", text = "TOS" },
    { spellID = 1286831, spellName = "Path of the Slumbering Conqueror", text = "KR" },
    { spellID = 1286809, spellName = "Path of the Devious Smuggler", text = "MR" },
    { spellID = 393256, spellName = "Path of the Clutch Defender", text = "RLP" },

    { spellID = 1254572, spellName = "Path of Devoted Magistry", text = "MGT" },
    { spellID = 1254559, spellName = "Path of Cavernous Depths", text = "MAIS" },
    { spellID = 1254563, spellName = "Path of the Fractured Core", text = "NPX" },
    { spellID = 1254400, spellName = "Path of the Windrunners", text = "WRS" },
    { spellID = 393273, spellName = "Path of the Draconic Diploma", text = "AA" },
    { spellID = 1254551, spellName = "Path of Dark Dereliction", text = "SOTT" },
    { spellID = 159898, spellName = "Path of the Skies", text = "SKY" },
    { spellID = 1254557, spellName = "Path of the Crowning Pinnacle", text = "SKY" },
    { spellID = 1254555, spellName = "Path of Unyielding Blight", text = "POS" },

    { spellID = 410080, spellName = "Path of Wind's Domain", text = "VP" },
    { spellID = 424197, spellName = "Path of Twisted Time", text = "DOTI" },
    { spellID = 393262, spellName = "Path of the Windswept Plains", text = "NO" },
    { spellID = 467546, spellName = "Path of the Waterworks", text = "WW" },
    { spellID = 1237215, spellName = "Path of the Eco-Dome", text = "EDA" },
    { spellID = 393222, spellName = "Path of the Watcher's Legacy", text = "ULD" },
    { spellID = 445441, spellName = "Path of the Warding Candles", text = "DFC" },
    { spellID = 159897, spellName = "Path of the Vigilant", text = "AUCH" },
    { spellID = 159901, spellName = "Path of the Verdant", text = "EB" },
    { spellID = 354467, spellName = "Path of the Undefeated", text = "TOP" },
    { spellID = 445424, spellName = "Path of the Twilight Fortress", text = "GB" },
    { spellID = 393283, spellName = "Path of the Titanic Reservoir", text = "HOI" },
    { spellID = 424142, spellName = "Path of the Tidehunter", text = "TOT" },
    { spellID = 367416, spellName = "Path of the Streetwise Merchant", text = "TAZA" },
    { spellID = 131205, spellName = "Path of the Stout Brew", text = "SB" },
    { spellID = 354469, spellName = "Path of the Stone Warden", text = "SD" },
    { spellID = 354465, spellName = "Path of the Sinful Soul", text = "HOA" },
    { spellID = 131206, spellName = "Path of the Shado-Pan", text = "SPM" },
    { spellID = 131225, spellName = "Path of the Setting Sun", text = "GSS" },
    { spellID = 373274, spellName = "Path of the Scrappy Prince", text = "MECH" },
    { spellID = 354468, spellName = "Path of the Scheming Loa", text = "DOS" },
    { spellID = 131229, spellName = "Path of the Scarlet Mitre", text = "SM" },
    { spellID = 131231, spellName = "Path of the Scarlet Blade", text = "SH" },
    { spellID = 445417, spellName = "Path of the Ruined City", text = "ARAK" },
    { spellID = 445416, spellName = "Path of Nerubian Ascension", text = "THREAD" },
    { spellID = 393267, spellName = "Path of the Rotting Woods", text = "BH" },
    { spellID = 354463, spellName = "Path of the Plagued", text = "PF" },
    { spellID = 393276, spellName = "Path of the Obsidian Hoard", text = "NELT" },
    { spellID = 410078, spellName = "Path of the Earth-Warder", text = "NL" },
    { spellID = 424163, spellName = "Path of the Nightmare Lord", text = "DHT" },
    { spellID = 131232, spellName = "Path of the Necromancer", text = "SCHO" },
    { spellID = 131222, spellName = "Path of the Mogu King", text = "MSP" },
    { spellID = 354464, spellName = "Path of the Misty Forest", text = "MISTS" },
    { spellID = 445444, spellName = "Path of the Light's Reverence", text = "PRIO" },
    { spellID = 131204, spellName = "Path of the Jade Serpent", text = "TJS" },
    { spellID = 159896, spellName = "Path of the Iron Prow", text = "ID" },
    { spellID = 393766, spellName = "Path of the Grand Magistrix", text = "COS" },
    { spellID = 424187, spellName = "Path of the Golden Tomb", text = "ATAL" },
    { spellID = 410071, spellName = "Path of the Freebooter", text = "FREE" },
    { spellID = 445440, spellName = "Path of the Flaming Brewery", text = "CBM" },
    { spellID = 445443, spellName = "Path of the Fallen Stormriders", text = "ROOK" },
    { spellID = 159900, spellName = "Path of the Dark Rail", text = "GRD" },
    { spellID = 159899, spellName = "Path of the Crescent Moon", text = "SBG" },
    { spellID = 354462, spellName = "Path of the Courageous", text = "NW" },
    { spellID = 445269, spellName = "Path of the Corrupted Foundry", text = "STONE" },
    { spellID = 1216786, spellName = "Path of the Circuit Breaker", text = "FLOOD" },
    { spellID = 159902, spellName = "Path of the Burning Mountain", text = "UBRS" },
    { spellID = 159895, spellName = "Path of the Bloodmaul", text = "BSM" },
    { spellID = 131228, spellName = "Path of the Black Ox", text = "NZAO" },
    { spellID = 445418, spellName = "Path of the Besieged Harbor", text = "BOR" },
    { spellID = 464256, spellName = "Path of the Besieged Harbor", text = "BOR" },
    { spellID = 467553, spellName = "Path of the Azerite Refinery", text = "ML" },
    { spellID = 467555, spellName = "Path of the Azerite Refinery", text = "ML" },
    { spellID = 354466, spellName = "Path of the Ascendant", text = "SOA" },
    { spellID = 445414, spellName = "Path of the Arathi Flagship", text = "DAWN" },
    { spellID = 393764, spellName = "Path of Proven Worth", text = "HOV" },
    { spellID = 424167, spellName = "Path of Heart's Bane", text = "WM" },
    { spellID = 410074, spellName = "Path of Festering Rot", text = "UNDER" },
    { spellID = 393279, spellName = "Path of Arcane Secrets", text = "AV" },
    { spellID = 424153, spellName = "Path of Ancient Horrors", text = "BRH" },

    { spellID = 373190, spellName = "Path of the Sire", text = "CN" },
    { spellID = 373191, spellName = "Path of the Tormented Soul", text = "SOD" },
    { spellID = 373192, spellName = "Path of the First Ones", text = "SEP" },
    { spellID = 432254, spellName = "Path of the Primal Prison", text = "VOTI" },
    { spellID = 432257, spellName = "Path of the Bitter Legacy", text = "ABER" },
    { spellID = 432258, spellName = "Path of the Scorching Dream", text = "AMIR" },
    { spellID = 1226482, spellName = "Path of the Full House", text = "LOU" },
    { spellID = 1239155, spellName = "Path of the All-Devouring", text = "MFO" },
}

-- Explicit pinned rotation; legacy portals remain available below the top row.
local PINNED_TELEPORT_SPELLS = {
    [1286807] = true, -- DEN
    [1286812] = true, -- FANG
    [1286801] = true, -- TBV
    [1286804] = true, -- VSA
    [1286828] = true, -- TOS
    [1286831] = true, -- KR
    [1286809] = true, -- MR
    [393256] = true, -- RLP
}

local buttons = {}
local frame, hookedHost, builtFor, updateQueued

local function config()
    return NX.DB.portals
end

local function isKnown(entry)
    return C_SpellBook.IsSpellKnown(entry.spellID)
end

-- Some dungeons have one portal per faction or expansion. Show the known one.
local function chooseEntries()
    local chosen, order = {}, {}
    for _, entry in ipairs(P.List) do
        local current = chosen[entry.text]
        if not current then
            chosen[entry.text] = entry
            order[#order + 1] = entry.text
        elseif not isKnown(current) and isKnown(entry) then
            chosen[entry.text] = entry
        end
    end

    local pinned, legacy = {}, {}
    for _, text in ipairs(order) do
        local entry = chosen[text]
        if PINNED_TELEPORT_SPELLS[entry.spellID] then
            pinned[#pinned + 1] = entry
        elseif config().showLegacyPortals and isKnown(entry) then
            legacy[#legacy + 1] = entry
        end
    end
    table.sort(pinned, function(a, b) return a.text < b.text end)
    while #pinned > config().topRowMax do
        local moved = table.remove(pinned)
        if isKnown(moved) then table.insert(legacy, 1, moved) end
    end
    return pinned, legacy
end

local function getButton(index)
    local button = buttons[index]
    if button then return button end
    button = CreateFrame("Button", nil, P.Anchor, "SecureActionButtonTemplate")
    button:EnableMouse(true)
    button:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    button:SetAttribute("type", "macro")
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(self.entry.spellID)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)

    button.Icon = button:CreateTexture(nil, "BACKGROUND")
    button.Icon:SetAllPoints()
    button.Cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    button.Cooldown:SetAllPoints()
    button.Cooldown:SetMouseClickEnabled(false)
    button.Cooldown:SetScript("OnCooldownDone", function() button.Text:Show() end)
    button.Text = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    button.Text:SetPoint("BOTTOM", 0, 2)
    button.Text:SetTextColor(1, 1, 1)
    button.Text:SetShadowColor(0, 0, 0)
    button.Text:SetShadowOffset(1, -1)
    buttons[index] = button
    return button
end

local function showEntry(index, entry, x, y, width, height)
    local button = getButton(index)
    button.entry, button.known = entry, isKnown(entry)
    local name = C_Spell.GetSpellName(entry.spellID) or entry.spellName
    button:SetAttribute("macrotext", "/cast [nocombat] " .. name)
    button.Icon:SetTexture(C_Spell.GetSpellTexture(entry.spellID) or 134400)
    button.Icon:SetDesaturated(not button.known)
    local shade = button.known and 1 or 0.55
    button.Icon:SetVertexColor(shade, shade, shade)
    FN:ApplyAddonFont(button.Text, 16, "OUTLINE")
    button.Text:SetText(entry.text)
    button:SetSize(width, height)
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", x, y)
    button:Show()
end

local function layout(pinned, legacy)
    local db = config()
    local spacing = db.spacing
    local topWidth = (WIDTH - (db.topRowMax - 1) * spacing) / db.topRowMax
    local topHeight = topWidth * db.topRowHeightPct / 100
    local smallWidth = (WIDTH - (db.perRow - 1) * spacing) / db.perRow
    local smallHeight = smallWidth * db.smallRowHeightPct / 100

    local start = (WIDTH - #pinned * topWidth - math.max(#pinned - 1, 0) * spacing) / 2
    for index, entry in ipairs(pinned) do
        showEntry(index, entry, start + (index - 1) * (topWidth + spacing), 0, topWidth, topHeight)
    end
    for index, entry in ipairs(legacy) do
        local row, column = math.floor((index - 1) / db.perRow), (index - 1) % db.perRow
        local count = math.min(db.perRow, #legacy - row * db.perRow)
        local left = (WIDTH - count * smallWidth - (count - 1) * spacing) / 2
        showEntry(#pinned + index, entry, left + column * (smallWidth + spacing),
            -(topHeight + spacing + row * (smallHeight + spacing)), smallWidth, smallHeight)
    end
    for index = #pinned + #legacy + 1, #buttons do buttons[index]:Hide() end

    local rows = math.ceil(#legacy / db.perRow)
    P.Anchor:SetSize(WIDTH, topHeight + rows * (smallHeight + spacing))
end

local function updateCooldowns()
    for _, button in ipairs(buttons) do
        if button:IsShown() then
            local info = button.known and not C_Secrets.ShouldSpellCooldownBeSecret(button.entry.spellID)
                and C_Spell.GetSpellCooldown(button.entry.spellID)
            if info and info.isActive and info.duration > GLOBAL_COOLDOWN then
                button.Cooldown:SetCooldown(info.startTime, info.duration, info.modRate)
                button.Text:Hide()
            else
                button.Cooldown:Clear()
                button.Text:Show()
            end
        end
    end
end

-- Buttons are only rebuilt when a known portal or a setting has changed.
local function signature(pinned, legacy)
    local parts = {}
    for _, entry in ipairs(pinned) do parts[#parts + 1] = entry.spellID .. (isKnown(entry) and "+" or "-") end
    parts[#parts + 1] = "|"
    for _, entry in ipairs(legacy) do parts[#parts + 1] = entry.spellID end
    return table.concat(parts, " ")
end

local function canShow()
    if not FN:PassesCommonNonCombatRules() then return false end
    local _, instanceType = IsInInstance()
    return instanceType ~= "raid"
end

local function setShown(shown)
    if not P.Anchor or P.shown == shown then return end
    P.shown = shown
    if shown then
        RegisterStateDriver(P.Anchor, "visibility", "[combat] hide; show")
    else
        UnregisterStateDriver(P.Anchor, "visibility")
        P.Anchor:Hide()
    end
end

function P:Update()
    -- The state driver hides the buttons in combat. PLAYER_REGEN_ENABLED brings us back here.
    if InCombatLockdown() then return end
    if not NX:IsModuleEnabled("portals") or not canShow() then return setShown(false) end

    if not self.Anchor then self.Anchor = CreateFrame("Frame", nil, PVEFrame) end
    local pinned, legacy = chooseEntries()
    local key = signature(pinned, legacy)
    if key ~= builtFor then
        self.Anchor:ClearAllPoints()
        self.Anchor:SetPoint("TOPLEFT", PVEFrame, "BOTTOMLEFT", config().anchorX, config().anchorY)
        layout(pinned, legacy)
        builtFor = key
    end
    setShown(true)
    updateCooldowns()
end

local function queueUpdate()
    if updateQueued then return end
    updateQueued = true
    C_Timer.After(0.1, function()
        updateQueued = nil
        if PVEFrame:IsShown() then P:Update() end
    end)
end

local function onEvent(_, event)
    if event == "SPELL_UPDATE_COOLDOWN" then
        if P.shown then updateCooldowns() end
    else
        queueUpdate()
    end
end

-- Nothing is built, and no events are used, until the window is open.
local function onHostShown()
    if not NX:IsModuleEnabled("portals") then return end
    for _, event in ipairs({ "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED", "SPELL_UPDATE_COOLDOWN" }) do
        frame:RegisterEvent(event)
    end
    P:Update()
end

function P:HookHost()
    if hookedHost then return end
    hookedHost = true
    PVEFrame:HookScript("OnShow", onHostShown)
    PVEFrame:HookScript("OnHide", function() frame:UnregisterAllEvents() end)
end

function P:Enable()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", onEvent)
    end
    FN:OnAddOnLoaded("Blizzard_GroupFinder", function()
        P:HookHost()
        if PVEFrame:IsShown() then onHostShown() end
    end)
end

function P:Disable()
    frame:UnregisterAllEvents()
    setShown(false)
end

function P:Refresh()
    builtFor = nil
    if PVEFrame and PVEFrame:IsShown() then self:Update() end
end

NX:RegisterModule({
    key = "portals", title = "Dungeon portals", secure = true,
    option = "portals.enabled", object = P,
})
