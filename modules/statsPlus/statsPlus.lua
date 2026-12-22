-- Shows your combat stats as movable lines of text.
local NX = Nexus
NX.StatsPlus = NX.StatsPlus or {}
local SP = NX.StatsPlus
local FN = NX.Functions

local ANCHOR_WIDTH, ANCHOR_HEIGHT = 560, 180
local PADDING_X, PADDING_Y = 12, 10
local LINE_SPACING = 2
local UPDATE_SECONDS = 0.25

local STAT_NAMES = { [1] = "Strength", [2] = "Agility", [4] = "Intellect" }
local COLOR = {
    PRIMARY = "|cff4FE7F4",
    CRIT = "|cffE35A5A",
    HASTE = "|cff2ECC71",
    MASTERY = "|cffF1C40F",
    VERS = "|cff4F79FF",
    ARMOR = "|cffB07CFF",
    AVOID = "|cff6FA8DC",
}

SP.AnchorDisplayName = "Stats+"

local frame
local fontStrings = {}
local styledLines, updateQueued

local function config()
    return NX.DB.statsPlus
end

-- Secret values can be shown but not calculated with, so results that need
-- arithmetic keep their last readable value while stats are secret.
local lastArmorPct, lastAvoidance, lastVersDone, lastVersTaken = 0, 0, 0, 0

local function versatility()
    if not C_Secrets.ShouldUnitStatsBeSecret() then
        lastVersDone = GetCombatRatingBonus(CR_VERSATILITY_DAMAGE_DONE)
            + GetVersatilityBonus(CR_VERSATILITY_DAMAGE_DONE)
        lastVersTaken = GetCombatRatingBonus(CR_VERSATILITY_DAMAGE_TAKEN)
            + GetVersatilityBonus(CR_VERSATILITY_DAMAGE_TAKEN)
    end
    return lastVersDone, lastVersTaken
end

local function armorReduction(armor)
    if not C_Secrets.ShouldUnitStatsBeSecret() then
        lastArmorPct = C_PaperDollInfo.GetArmorEffectiveness(armor, UnitLevel("player")) * 100
    end
    return lastArmorPct
end

local function avoidance()
    if not C_Secrets.ShouldUnitStatsBeSecret() then
        lastAvoidance = math.min(100, GetDodgeChance() + GetParryChance() + GetBlockChance())
    end
    return lastAvoidance
end

local function buildLines()
    local db, lines = config(), {}
    local spec = C_SpecializationInfo.GetSpecialization()
    local role, primary
    if spec then role, primary = select(5, C_SpecializationInfo.GetSpecializationInfo(spec)) end

    local function add(color, format, ...)
        lines[#lines + 1] = color .. format:format(...) .. "|r"
    end

    if db.showPrimaryStat then
        if not STAT_NAMES[primary] then primary = 1 end
        local _, value = UnitStat("player", primary)
        add(COLOR.PRIMARY, "%s: %d", STAT_NAMES[primary], value)
    end
    if db.showHaste then
        add(COLOR.HASTE, "Haste: %d - %.2f%%", GetCombatRating(CR_HASTE_SPELL), UnitSpellHaste("player"))
    end
    if db.showMastery then
        add(COLOR.MASTERY, "Mastery: %d - %.2f%%", GetCombatRating(CR_MASTERY), (GetMasteryEffect()))
    end
    if db.showCriticalStrike then
        add(COLOR.CRIT, "Crit: %d - %.2f%%", GetCombatRating(CR_CRIT_SPELL), GetCritChance())
    end
    if db.showVersatility then
        add(COLOR.VERS, "Vers: %d - %.2f%% / %.2f%%", GetCombatRating(CR_VERSATILITY_DAMAGE_DONE), versatility())
    end
    if role == "TANK" then
        if db.showArmor then
            local _, armor = UnitArmor("player")
            add(COLOR.ARMOR, "Armor: %d - %.2f%%", armor, armorReduction(armor))
        end
        if db.showMeleeAvoidance then
            add(COLOR.AVOID, "Melee Avoidance: %.2f%%", avoidance())
        end
    end

    if db.style == "HORIZONTAL" and #lines > 1 then
        local joined = lines[1]
        for index = 2, #lines do joined = joined .. " | " .. lines[index] end
        return { joined }
    end
    return lines
end

local function styleLines(count)
    styledLines = count
    local db = config()
    local size = math.max(1, db.fontSize)
    local up = db.textGrowthDirection == "UP"
    local side = db.textAlignment == "CENTER" and "" or db.textAlignment
    local point = (up and "BOTTOM" or "TOP") .. side
    local x = side == "LEFT" and PADDING_X or side == "RIGHT" and -PADDING_X or 0
    for index = 1, count do
        local line = fontStrings[index]
        if not line then
            line = SP.Anchor:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            fontStrings[index] = line
        end
        local slot = up and count - index or index - 1
        local y = PADDING_Y + slot * (size + LINE_SPACING)
        line:ClearAllPoints()
        line:SetPoint(point, SP.Anchor, point, x, up and y or -y)
        line:SetJustifyH(db.textAlignment)
        line:SetJustifyV(up and "BOTTOM" or "TOP")
        FN:ApplyAddonFont(line, size, "OUTLINE")
        line:Show()
    end
    for index = count + 1, #fontStrings do fontStrings[index]:Hide() end
end

local function update()
    updateQueued = nil
    if not NX:IsModuleEnabled("stats") then return end
    local lines = buildLines()
    if styledLines ~= #lines then styleLines(#lines) end
    for index, text in ipairs(lines) do fontStrings[index]:SetText(text) end
end

local function queueUpdate()
    if updateQueued then return end
    updateQueued = true
    C_Timer.After(UPDATE_SECONDS, update)
end

function SP:Enable()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", queueUpdate)
        self.Anchor = FN:CreateAnchorFrame(UIParent, ANCHOR_WIDTH, ANCHOR_HEIGHT)
    end
    for _, event in ipairs({
        "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "PLAYER_ROLES_ASSIGNED", "COMBAT_RATING_UPDATE", "MASTERY_UPDATE",
    }) do
        frame:RegisterEvent(event)
    end
    for _, event in ipairs({ "PLAYER_SPECIALIZATION_CHANGED", "UNIT_AURA", "UNIT_STATS", "UNIT_RESISTANCES" }) do
        frame:RegisterUnitEvent(event, "player")
    end
    self.Anchor:Show()
    self:Refresh()
end

function SP:Disable()
    frame:UnregisterAllEvents()
    self.Anchor:Hide()
end

function SP:Refresh()
    NX.PlaceAnchor(self.Anchor, config(), self.AnchorDisplayName)
    styledLines = nil
    queueUpdate()
end

NX:RegisterModule({
    key = "stats", title = "Stats+",
    option = "statsPlus.enabled", object = SP,
})
