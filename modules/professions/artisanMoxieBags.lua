-- Lists the professions with enough moxie for a bag while you are in the Bazaar.
local NX = Nexus
NX.ArtisanMoxieBags = NX.ArtisanMoxieBags or {}
local M = NX.ArtisanMoxieBags
local FN = NX.Functions

local BAZAAR_MAP_ID = 2393
local REQUIRED_MOXIE = 600
local WIDTH, MIN_HEIGHT = 620, 72
local PADDING_X, PADDING_Y, SPACING = 12, 10, 4
local FALLBACK_ICON = 134400

local CURRENCIES = {
    { 3256, "Alchemy" },
    { 3260, "Herbalism" },
    { 3264, "Mining" },
    { 3258, "Enchanting" },
    { 3257, "Blacksmithing" },
    { 3265, "Skinning" },
    { 3266, "Tailoring" },
    { 3263, "Leatherworking" },
    { 3262, "Jewelcrafting" },
    { 3259, "Engineering" },
    { 3261, "Inscription" },
}
local TRACKED = {}
for _, entry in ipairs(CURRENCIES) do TRACKED[entry[1]] = true end

M.AnchorDisplayName = "Artisan Moxie Bags"

local frame, pending, preview
local lines = {}

local function config()
    return NX.DB.professions.artisanMoxieBags
end

local function inBazaar()
    return C_Map.GetBestMapForUnit("player") == BAZAAR_MAP_ID or GetSubZoneText() == "The Bazaar"
end

local function setLine(index, icon, profession)
    local line = lines[index]
    if not line then
        line = M.Anchor:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        line:SetJustifyH("LEFT")
        line:SetJustifyV("TOP")
        line:SetShadowOffset(1, -1)
        line:SetShadowColor(0, 0, 0, 0.9)
        lines[index] = line
    end
    local size = FN:ClampNumber(config().textSize, 10, 64)
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", PADDING_X, -(PADDING_Y + (index - 1) * (size + SPACING)))
    line:SetPoint("RIGHT", -PADDING_X, 0)
    FN:ApplyAddonFont(line, size, "OUTLINE")
    line:SetFormattedText("|T%d:17:17:0:0|t |cffffe8a6Collect Moxie Bag for|r |cffffffff%s|r", icon, profession)
    line:Show()
end

local function update()
    local count = 0
    local wanted = preview or (NX:IsModuleEnabled("moxiebags") and inBazaar())
    if wanted then
        for _, entry in ipairs(CURRENCIES) do
            local info = C_CurrencyInfo.GetCurrencyInfo(entry[1])
            if (info and info.quantity >= REQUIRED_MOXIE) or (preview and count == 0) then
                if not M.Anchor then M.Anchor = FN:CreateAnchorFrame(UIParent, WIDTH, MIN_HEIGHT, WIDTH, MIN_HEIGHT) end
                count = count + 1
                setLine(count, info and info.iconFileID or FALLBACK_ICON, entry[2])
            end
        end
    end
    if not M.Anchor then return end
    for index = count + 1, #lines do lines[index]:Hide() end
    M.Anchor:SetShown(count > 0)
    if count > 0 then
        local size = FN:ClampNumber(config().textSize, 10, 64)
        FN:SetAnchorSize(M.Anchor, WIDTH, PADDING_Y * 2 + count * (size + SPACING), WIDTH, MIN_HEIGHT)
        NX.PlaceAnchor(M.Anchor, config(), M.AnchorDisplayName)
    end
end

local function schedule(_, event, currencyID)
    if event == "CURRENCY_DISPLAY_UPDATE" and currencyID and not TRACKED[currencyID] then return end
    if pending then return end
    pending = true
    C_Timer.After(0.1, function()
        pending = nil
        update()
    end)
end

function M:Enable()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", schedule)
    end
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:RegisterEvent("ZONE_CHANGED")
    frame:RegisterEvent("ZONE_CHANGED_INDOORS")
    frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    frame:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
    schedule()
end

function M:Disable()
    frame:UnregisterAllEvents()
    preview = nil
    update()
end

function M:Refresh()
    update()
end

function M:TogglePreview()
    preview = not preview
    update()
end

function M:StopPreview()
    if not preview then return end
    preview = nil
    update()
end

NX:RegisterModule({
    key = "moxiebags", page = "moxie", title = "Moxie bag reminder",
    option = "professions.artisanMoxieBags.enabled", object = M,
})
