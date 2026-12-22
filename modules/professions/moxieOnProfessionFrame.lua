-- Shows how much Moxie each of your professions has on the crafting window.
local NX = Nexus
NX.MoxieOnProfessionFrame = NX.MoxieOnProfessionFrame or {}
local M = NX.MoxieOnProfessionFrame
local FN = NX.Functions

local FONT_SIZE, ICON_SIZE = 13, 12
local ICON_GAP, SEGMENT_GAP = 3, 8

local MOXIE_BY_SKILL_LINE = {
    [171] = 3256, -- Alchemy
    [164] = 3257, -- Blacksmithing
    [333] = 3258, -- Enchanting
    [202] = 3259, -- Engineering
    [182] = 3260, -- Herbalism
    [773] = 3261, -- Inscription
    [755] = 3262, -- Jewelcrafting
    [165] = 3263, -- Leatherworking
    [186] = 3264, -- Mining
    [393] = 3265, -- Skinning
    [197] = 3266, -- Tailoring
}

local frame, display, hooked
local segments = {}

local function getSegment(index)
    local segment = segments[index]
    if segment then return segment end
    segment = CreateFrame("Frame", nil, display)
    segment.icon = segment:CreateTexture(nil, "ARTWORK")
    segment.icon:SetSize(ICON_SIZE, ICON_SIZE)
    segment.icon:SetPoint("LEFT")
    segment.text = segment:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    segment.text:SetPoint("LEFT", segment.icon, "RIGHT", ICON_GAP, 0)
    segment.text:SetTextColor(1, 0.93, 0.75)
    segment.text:SetShadowOffset(1, -1)
    segment.text:SetShadowColor(0, 0, 0, 0.9)
    segments[index] = segment
    return segment
end

local function update()
    if not NX:IsModuleEnabled("moxieFrame") or not ProfessionsFrame:IsShown() then return end
    local page = ProfessionsFrame.CraftingPage
    if not display then
        display = CreateFrame("Frame", nil, page.SchematicForm)
        display:SetPoint("RIGHT", page.CreateAllButton, "LEFT", -6, 0)
    end

    local count, x = 0, 0
    local first, second = GetProfessions()
    for _, profession in pairs({ first, second }) do
        local name, _, _, _, _, _, skillLine = GetProfessionInfo(profession)
        local info = MOXIE_BY_SKILL_LINE[skillLine] and C_CurrencyInfo.GetCurrencyInfo(MOXIE_BY_SKILL_LINE[skillLine])
        if info then
            count = count + 1
            local segment = getSegment(count)
            FN:ApplyAddonFont(segment.text, FONT_SIZE, "OUTLINE")
            segment.text:SetText(("%d %s"):format(info.quantity, name))
            segment.icon:SetTexture(info.iconFileID)
            local width = ICON_SIZE + ICON_GAP + math.ceil(segment.text:GetStringWidth())
            segment:SetSize(width, FONT_SIZE)
            segment:SetPoint("LEFT", x, 0)
            segment:Show()
            x = x + width + SEGMENT_GAP
        end
    end
    for index = count + 1, #segments do segments[index]:Hide() end
    display:SetSize(math.max(1, x - SEGMENT_GAP), FONT_SIZE)
    display:SetShown(count > 0)
end

-- Events are only used while the window is open.
local function onShow()
    if not NX:IsModuleEnabled("moxieFrame") then return end
    frame:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
    frame:RegisterEvent("SKILL_LINES_CHANGED")
    C_Timer.After(0, update)
end

local function hook()
    if not hooked then
        hooked = true
        ProfessionsFrame:HookScript("OnShow", onShow)
        ProfessionsFrame:HookScript("OnHide", function() frame:UnregisterAllEvents() end)
    end
    if ProfessionsFrame:IsShown() then onShow() end
end

function M:Enable()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", update)
    end
    FN:OnAddOnLoaded("Blizzard_Professions", hook)
end

function M:Disable()
    frame:UnregisterAllEvents()
    if display then display:Hide() end
end

function M:Refresh()
    if ProfessionsFrame then update() end
end

NX:RegisterModule({
    key = "moxieFrame", page = "moxie", title = "Moxie on the crafting window",
    option = "professions.moxieOnProfessionFrame.enabled", object = M,
})
