local NX = Nexus
NX.Functions = NX.Functions or {}
local FN = NX.Functions

FN.restricted = FN.restricted or {
    inRaidEncounter = false,
    inChallengeRun = false,
    challengeInactiveSince = nil,
}

FN.CHALLENGE_SELF_HEAL_SECONDS = FN.CHALLENGE_SELF_HEAL_SECONDS or 300
FN.CHALLENGE_SELF_HEAL_TICK_SECONDS = FN.CHALLENGE_SELF_HEAL_TICK_SECONDS or 15
FN._challengeSelfHealTicker = FN._challengeSelfHealTicker or nil

FN.DEFAULT_FONT_PATH = FN.DEFAULT_FONT_PATH or "Fonts\\FRIZQT__.TTF"
FN.DEFAULT_FONT_NAME = FN.DEFAULT_FONT_NAME or "FrizQT"
FN.ANCHOR_MIN_WIDTH = FN.ANCHOR_MIN_WIDTH or 350
FN.ANCHOR_MIN_HEIGHT = FN.ANCHOR_MIN_HEIGHT or 1
-- The palette offered by every colour setting.
FN.COLORS = {
    { hex = "#FF0000", name = "Red" },
    { hex = "#FF8000", name = "Orange" },
    { hex = "#FFFF00", name = "Yellow" },
    { hex = "#80FF00", name = "Lime Green" },
    { hex = "#00FF00", name = "Green" },
    { hex = "#00FF80", name = "Spring Green" },
    { hex = "#00FFFF", name = "Cyan" },
    { hex = "#0080FF", name = "Dodge Blue" },
    { hex = "#0000FF", name = "Blue" },
    { hex = "#8000FF", name = "Purple" },
    { hex = "#FF00FF", name = "Violet" },
    { hex = "#FF0080", name = "Magenta" },
    { hex = "#FF8888", name = "Coral" },
    { hex = "#FFCC88", name = "Light Salmon" },
    { hex = "#FFFF88", name = "Pale Yellow" },
    { hex = "#CCFF88", name = "Pale Green" },
    { hex = "#88FF88", name = "Pale Turquoise" },
    { hex = "#88FFCC", name = "Aquamarine" },
    { hex = "#88FFFF", name = "Light Cyan" },
    { hex = "#88CCFF", name = "Sky Blue" },
    { hex = "#8888FF", name = "Slate Blue" },
    { hex = "#CC88FF", name = "Medium Purple" },
    { hex = "#FF88FF", name = "Orchid" },
    { hex = "#FF88CC", name = "Light Pink" },
    { hex = "#FFBBBB", name = "Light Salmon Pink" },
    { hex = "#FFDDBB", name = "Peach" },
    { hex = "#FFFFBB", name = "Pale Yellow (Soft)" },
    { hex = "#DDFFBB", name = "Pale Green (Soft)" },
    { hex = "#BBFFBB", name = "Pale Turquoise (Soft)" },
    { hex = "#BBFFDD", name = "Light Sea Green" },
    { hex = "#BBFFFF", name = "Light Cyan (Soft)" },
    { hex = "#BBDDFF", name = "Light Sky Blue" },
    { hex = "#BBBBFF", name = "Light Steel Blue" },
    { hex = "#DDBBFF", name = "Lavender" },
    { hex = "#FFBBFF", name = "Light Pink (Soft)" },
    { hex = "#FFBBDD", name = "Misty Rose" },
    { hex = "#AA5555", name = "Indian Red" },
    { hex = "#AA7755", name = "Copper" },
    { hex = "#AAAA55", name = "Olive Drab" },
    { hex = "#77AA55", name = "Dark Olive Green" },
    { hex = "#55AA55", name = "Forest Green" },
    { hex = "#55AA77", name = "Cadet Blue" },
    { hex = "#55AAAA", name = "Medium Aquamarine" },
    { hex = "#5577AA", name = "Light Slate Gray" },
    { hex = "#5555AA", name = "Medium Slate Blue" },
    { hex = "#7755AA", name = "Slate Blue (Deep)" },
    { hex = "#AA55AA", name = "Medium Orchid" },
    { hex = "#AA5577", name = "Rose" },
}

function FN:InRestrictiveEnvironment()
    self:ReconcileChallengeRestrictionState()
    return self.restricted.inRaidEncounter or self.restricted.inChallengeRun
end

function FN:GetChallengeModeActiveNow()
    return C_ChallengeMode.IsChallengeModeActive() == true
end

function FN:ReconcileChallengeRestrictionState()
    if self.restricted.inRaidEncounter then
        if IsInInstance then
            local ok, inInstance, instanceType = pcall(IsInInstance)
            if (not ok) or (not inInstance) or instanceType ~= "raid" then
                self.restricted.inRaidEncounter = false
            end
        else
            self.restricted.inRaidEncounter = false
        end
    end

    if not self.restricted.inChallengeRun then
        self.restricted.challengeInactiveSince = nil
        return
    end

    if self:GetChallengeModeActiveNow() then
        self.restricted.challengeInactiveSince = nil
        return
    end

    if IsInInstance then
        local ok, inInstance, instanceType = pcall(IsInInstance)
        if ok and ((not inInstance) or instanceType ~= "party") then
            self.restricted.inChallengeRun = false
            self.restricted.challengeInactiveSince = nil
            return
        end
    end

    local now = GetTime and GetTime() or 0
    if not self.restricted.challengeInactiveSince then
        self.restricted.challengeInactiveSince = now
        return
    end

    if (now - self.restricted.challengeInactiveSince) >= self.CHALLENGE_SELF_HEAL_SECONDS then
        self.restricted.inChallengeRun = false
        self.restricted.challengeInactiveSince = nil
    end
end

function FN:EnsureChallengeSelfHealTicker()
    if self._challengeSelfHealTicker then
        return
    end

    if not C_Timer or not C_Timer.NewTicker then
        return
    end

    self._challengeSelfHealTicker = C_Timer.NewTicker(self.CHALLENGE_SELF_HEAL_TICK_SECONDS, function()
        FN:ReconcileChallengeRestrictionState()
        if not FN.restricted.inChallengeRun then
            FN._challengeSelfHealTicker:Cancel()
            FN._challengeSelfHealTicker = nil
        end
    end)
end

function FN:IsMythicPlusChallengeActive()
    if self:GetChallengeModeActiveNow() then
        return true
    end

    return self.restricted.inChallengeRun == true
end

function FN:PassesCommonNonCombatRules()
    return not InCombatLockdown()
        and not UnitAffectingCombat("player")
        and not self:InRestrictiveEnvironment()
        and not self:IsMythicPlusChallengeActive()
end

function FN:ClampNumber(value, minValue, maxValue)
    local minNum = tonumber(minValue) or 0
    local maxNum = tonumber(maxValue) or minNum
    local n = tonumber(value) or minNum

    if minNum > maxNum then
        minNum, maxNum = maxNum, minNum
    end

    if n < minNum then
        return minNum
    end
    if n > maxNum then
        return maxNum
    end
    return n
end

function FN:HandleRestrictionEvent(event, ...)
    if event == "ENCOUNTER_START" then
        self.restricted.inRaidEncounter = true
        return
    end

    if event == "ENCOUNTER_END" then
        self.restricted.inRaidEncounter = false
        return
    end

    if event == "CHALLENGE_MODE_START" then
        self.restricted.inChallengeRun = true
        self.restricted.challengeInactiveSince = nil
        self:EnsureChallengeSelfHealTicker()
        return
    end

    if event == "CHALLENGE_MODE_COMPLETED" or event == "CHALLENGE_MODE_RESET" then
        self.restricted.inChallengeRun = false
        self.restricted.challengeInactiveSince = nil
        return
    end
end

local restrictionFrame = CreateFrame("Frame")
for _, event in ipairs({
    "ENCOUNTER_START", "ENCOUNTER_END",
    "CHALLENGE_MODE_START", "CHALLENGE_MODE_COMPLETED", "CHALLENGE_MODE_RESET",
}) do
    restrictionFrame:RegisterEvent(event)
end
restrictionFrame:SetScript("OnEvent", function(_, event)
    FN:HandleRestrictionEvent(event)
end)

-- Reads "#RRGGBB" or "#RRGGBBAA" and returns red, green, blue and alpha from 0 to 1.
function FN:HexToRGB(hex, fallback)
    local text = tostring(hex or ""):gsub("%s+", ""):gsub("^#", "")
    if not text:match("^%x+$") or (#text ~= 6 and #text ~= 8) then
        text = tostring(fallback or "#FFFFFF"):gsub("^#", "")
    end
    local function channel(index)
        return (tonumber(text:sub(index, index + 1), 16) or 255) / 255
    end
    return channel(1), channel(3), channel(5), channel(7)
end

-- Runs a handler one frame after Blizzard shows the named dialog.
local dialogHandlers = {}
local dialogsHooked
function FN:OnDialogShown(which, handler)
    dialogHandlers[which] = handler
    if dialogsHooked then return end
    dialogsHooked = true
    for index = 1, 4 do
        local dialog = _G["StaticPopup" .. index]
        if dialog then
            dialog:HookScript("OnShow", function(self)
                local shown = self.which
                local run = dialogHandlers[shown]
                if not run then return end
                C_Timer.After(0, function()
                    if self:IsShown() and self.which == shown then run(self) end
                end)
            end)
        end
    end
end

-- Runs a callback once a load-on-demand Blizzard addon is available.
local addonFrame
local addonWaiters = {}
function FN:OnAddOnLoaded(addon, callback)
    if C_AddOns.IsAddOnLoaded(addon) then return callback() end
    addonWaiters[addon] = addonWaiters[addon] or {}
    table.insert(addonWaiters[addon], callback)
    if not addonFrame then
        addonFrame = CreateFrame("Frame")
        addonFrame:SetScript("OnEvent", function(frame, _, name)
            local waiting = addonWaiters[name]
            if not waiting then return end
            addonWaiters[name] = nil
            if not next(addonWaiters) then frame:UnregisterAllEvents() end
            for _, run in ipairs(waiting) do run() end
        end)
    end
    addonFrame:RegisterEvent("ADDON_LOADED")
end

-- Listing and sorting every shared font is slow, so keep the result until a font is added.
local fontEntries, fontPaths
local watchingFonts

local function buildFontList()
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
    if LSM and not watchingFonts then
        watchingFonts = true
        LSM.RegisterCallback(FN, "LibSharedMedia_Registered", function(_, mediaType)
            if mediaType == "font" then fontEntries, fontPaths = nil, nil end
        end)
    end

    fontEntries = { { path = FN.DEFAULT_FONT_PATH, name = FN.DEFAULT_FONT_NAME } }
    fontPaths = { [FN.DEFAULT_FONT_PATH] = true }
    if not LSM then return end
    for _, name in ipairs(LSM:List("font")) do
        local path = LSM:Fetch("font", name)
        if type(path) == "string" and path ~= "" and not fontPaths[path] then
            fontPaths[path] = true
            fontEntries[#fontEntries + 1] = { path = path, name = name }
        end
    end
end

function FN:GetAvailableFontEntries()
    if not fontEntries then buildFontList() end
    return fontEntries
end

function FN:GetAddonFontPath()
    if not fontPaths then buildFontList() end
    local selected = NX.DB and NX.DB.media.fonts.addonFontPath
    return fontPaths[selected or ""] and selected or self.DEFAULT_FONT_PATH
end

function FN:ApplyAddonFont(fontObject, fontSize, fontFlags)
    local size = math.max(1, math.floor(tonumber(fontSize) or 12))
    return fontObject:SetFont(self:GetAddonFontPath(), size, fontFlags)
        or fontObject:SetFont(self.DEFAULT_FONT_PATH, size, fontFlags)
end

function FN:ClampAnchorSize(width, height, minWidth, minHeight)
    local defaultMinWidth = math.max(1, math.floor(tonumber(self.ANCHOR_MIN_WIDTH) or 500))
    local defaultMinHeight = math.max(1, math.floor(tonumber(self.ANCHOR_MIN_HEIGHT) or 50))

    local minW = math.max(1, math.floor(tonumber(minWidth) or defaultMinWidth))
    local minH = math.max(1, math.floor(tonumber(minHeight) or defaultMinHeight))

    local w = math.floor(tonumber(width) or minW)
    local h = math.floor(tonumber(height) or minH)

    if w < minW then
        w = minW
    end
    if h < minH then
        h = minH
    end

    return w, h
end

function FN:SetAnchorSize(frame, width, height, minWidth, minHeight)
    local w, h = self:ClampAnchorSize(width, height, minWidth, minHeight)
    if frame and frame.SetSize then
        frame:SetSize(w, h)
    end
    return w, h
end

function FN:CreateAnchorFrame(parent, width, height, minWidth, minHeight)
    local anchorParent = parent or UIParent
    local frame = CreateFrame("Frame", nil, anchorParent)
    if frame.SetClampedToScreen then
        frame:SetClampedToScreen(false)
    end
    self:SetAnchorSize(frame, width, height, minWidth, minHeight)
    return frame
end

-- A large on-screen message that can be moved in the layout editor and can flash.
function FN:CreateTextAlert(width, height)
    local alert = CreateFrame("Frame", nil, UIParent)
    alert:SetSize(width, height)
    alert:Hide()

    local text = alert:CreateFontString(nil, "OVERLAY")
    text:SetPoint("CENTER")
    text:SetWidth(width)
    text:SetJustifyH("CENTER")
    text:SetJustifyV("MIDDLE")
    alert.text = text

    local flash = text:CreateAnimationGroup()
    flash:SetLooping("BOUNCE")
    local fade = flash:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.2)
    fade:SetDuration(0.5)

    local styleVersion = 0
    function alert:SetStyle(size, color, align)
        styleVersion = styleVersion + 1
        local version, tries = styleVersion, 0
        -- A custom font can fail until the client has loaded it.
        local function applyFont()
            if version ~= styleVersion then return end
            if text:SetFont(FN:GetAddonFontPath(), size, "OUTLINE") then return end
            text:SetFont(FN.DEFAULT_FONT_PATH, size, "OUTLINE")
            tries = tries + 1
            if tries < 5 then C_Timer.After(0, applyFont) end
        end
        applyFont()
        text:SetJustifyH(align or "CENTER")
        local r, g, b = FN:HexToRGB(color)
        text:SetTextColor(r, g, b)
    end

    function alert:Display(message, flashing)
        text:SetText(message)
        self:Show()
        if flashing then
            if not flash:IsPlaying() then flash:Play() end
        else
            flash:Stop()
            text:SetAlpha(1)
        end
    end

    function alert:Dismiss()
        flash:Stop()
        self:Hide()
    end

    return alert
end
