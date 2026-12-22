-- Shows which loot specialisation the Great Vault is about to be opened as.
local NX = Nexus
NX.Vault = NX.Vault or {}
local V = NX.Vault
local FN = NX.Functions

local VAULT_SPELL_ID = 449976
local FALLBACK_SECONDS = 5

V.AnchorDisplayName = "Great Vault"

local frame, hideTimer, preview

local function config()
    return NX.DB.dungeonsRaids.greatVault
end

local function isSecret(value)
    return issecretvalue ~= nil and issecretvalue(value)
end

local function bannerText()
    local specID = GetLootSpecialization()
    local name, icon, _
    if specID == 0 then
        local index = C_SpecializationInfo.GetSpecialization()
        if index then _, name, _, icon = C_SpecializationInfo.GetSpecializationInfo(index) end
    else
        _, name, _, icon = GetSpecializationInfoByID(specID)
    end
    local _, class = UnitClass("player")
    local color = class and RAID_CLASS_COLORS[class]
    icon = icon or 134400
    return ("|c%s|T%d:0|t OPENING GREAT VAULT AS %s |T%d:0|t|r"):format(
        color and color.colorStr or "ffffffff", icon, (name or "UNKNOWN"):upper(), icon)
end

local function castSecondsLeft()
    -- Cast details are secret in restricted content, where they can't be compared.
    if C_Secrets.ShouldUnitSpellCastBeSecret("player", VAULT_SPELL_ID) then return end
    local _, _, _, _, finish, _, _, _, spellID = UnitCastingInfo("player")
    if not finish then
        _, _, _, _, finish, _, _, spellID = UnitChannelInfo("player")
    end
    if not finish or isSecret(finish) or isSecret(spellID) or spellID ~= VAULT_SPELL_ID then return end
    return math.max(0, finish / 1000 - GetTime())
end

local function show()
    if not V.Anchor then V.Anchor = FN:CreateTextAlert(960, 96) end
    NX.PlaceAnchor(V.Anchor, config(), V.AnchorDisplayName)
    V.Anchor:SetStyle(FN:ClampNumber(config().fontSize, 1, 128), "#FFFFFF")
    V.Anchor:Display(bannerText(), config().flashing)
end

local function hide()
    if hideTimer then hideTimer:Cancel() end
    hideTimer = nil
    if V.Anchor and not preview then V.Anchor:Dismiss() end
end

local function onEvent(_, event, _, ...)
    if event == "PLAYER_LOOT_SPEC_UPDATED" or event == "PLAYER_SPECIALIZATION_CHANGED" then
        if V.Anchor and V.Anchor:IsShown() then V.Anchor.text:SetText(bannerText()) end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then return hide() end

    local spellID = select(event == "UNIT_SPELLCAST_SENT" and 3 or 2, ...)
    if isSecret(spellID) or spellID ~= VAULT_SPELL_ID then return end
    if event ~= "UNIT_SPELLCAST_SENT" then return hide() end

    -- The cast itself starts on the next frame.
    C_Timer.After(0, function()
        if preview or not NX:IsModuleEnabled("vault") then return end
        hide()
        show()
        local seconds = castSecondsLeft()
        hideTimer = C_Timer.NewTimer(seconds and seconds > 0 and seconds or FALLBACK_SECONDS, hide)
    end)
end

function V:Enable()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", onEvent)
    end
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:RegisterEvent("PLAYER_LOOT_SPEC_UPDATED")
    frame:RegisterUnitEvent("PLAYER_SPECIALIZATION_CHANGED", "player")
    frame:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
    frame:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
    frame:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")
end

function V:Disable()
    frame:UnregisterAllEvents()
    self:StopPreview()
    hide()
end

function V:Refresh()
    if self.Anchor and self.Anchor:IsShown() then show() end
end

function V:TogglePreview()
    if preview then return self:StopPreview() end
    preview = true
    show()
end

function V:StopPreview()
    if not preview then return end
    preview = nil
    hide()
end

NX:RegisterModule({
    key = "vault", title = "Great Vault warning",
    option = "dungeonsRaids.greatVault.enabled", object = V,
})
