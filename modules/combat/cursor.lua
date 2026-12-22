-- Draws a ring around the mouse cursor.
local NX = Nexus
NX.MouseCursor = NX.MouseCursor or {}
local M = NX.MouseCursor
local FN = NX.Functions

local TEXTURE_FOLDER = "Interface\\AddOns\\" .. (...) .. "\\media\\textures\\mouse\\"
local TEXTURES = { circle = "circle.tga", spiked = "spiked.tga" }
local PULSE_SCALE = 0.08
local FLASH_MINIMUM = 0.35
local TURN = math.pi * 2

local frame, texture
local accumulated, effectTime = 0, 0
local lastX, lastY
-- Worked out when a setting changes, so the per-frame code only does arithmetic.
local step, size, alpha, red, green, blue
local pulseRate, flashRate, rotateRate

local function config()
    return NX.DB.combat.mouseCursor
end

local function applyEffects()
    if pulseRate then
        local scaled = size * (1 + PULSE_SCALE * math.sin(effectTime * TURN * pulseRate))
        texture:SetSize(scaled, scaled)
    end
    if flashRate then
        local wave = 0.5 + 0.5 * math.sin(effectTime * TURN * flashRate)
        texture:SetAlpha(alpha * (FLASH_MINIMUM + (1 - FLASH_MINIMUM) * wave))
    end
    if rotateRate then
        texture:SetRotation((effectTime * TURN * rotateRate) % TURN)
    end
end

local function onUpdate(_, elapsed)
    accumulated = accumulated + elapsed
    if accumulated < step then return end
    if pulseRate or flashRate or rotateRate then
        effectTime = effectTime + accumulated
        applyEffects()
    end
    accumulated = accumulated % step

    local x, y = GetCursorPosition()
    if x == lastX and y == lastY then return end
    lastX, lastY = x, y
    local scale = UIParent:GetEffectiveScale()
    frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
end

function M:Refresh()
    local db = config()
    local hexAlpha
    red, green, blue, hexAlpha = FN:HexToRGB(db.color)
    alpha = FN:ClampNumber(db.alpha, 0, 1) * hexAlpha
    size = FN:ClampNumber(db.size, 0, 100)
    step = 1 / FN:ClampNumber(db.hz, 30, 600)
    pulseRate = db.animationsEnabled and db.pulsing and FN:ClampNumber(db.pulseSpeedHz, 0.2, 8) or nil
    flashRate = db.animationsEnabled and db.flashing and FN:ClampNumber(db.flashSpeedHz, 0.2, 12) or nil
    rotateRate = db.animationsEnabled and db.rotating and FN:ClampNumber(db.rotateRps, 0.1, 5) or nil

    frame:SetSize(size, size)
    frame:SetFrameStrata(db.strata)
    local known = db.texture == TEXTURES.spiked and TEXTURES.spiked or TEXTURES.circle
    texture:SetTexture(TEXTURE_FOLDER .. known)
    texture:SetSize(size, size)
    texture:SetVertexColor(red, green, blue)
    texture:SetAlpha(alpha)
    texture:SetRotation(0)
end

function M:Enable()
    if not frame then
        frame = CreateFrame("Frame", "NEXUSMouseCursorFrame", UIParent)
        frame:EnableMouse(false)
        frame:SetFrameLevel(9999)
        texture = frame:CreateTexture(nil, "OVERLAY")
        texture:SetPoint("CENTER")
    end
    self:Refresh()
    lastX, lastY = nil, nil
    frame:SetScript("OnUpdate", onUpdate)
    frame:Show()
end

function M:Disable()
    frame:SetScript("OnUpdate", nil)
    frame:Hide()
end

local function setNumber(key, minimum, maximum, increment)
    return function(args, name)
        local value = tonumber(args)
        if not value then
            NX:Print("Use /nx mouse %s <%s-%s>.", name, minimum, maximum)
            return
        end
        value = math.floor(FN:ClampNumber(value, minimum, maximum) / increment + 0.5) * increment
        config()[key] = value
        NX:SyncModule("mouse", true)
        NX:Print("Mouse cursor %s is now %s.", name, value)
    end
end

local function setColor(args)
    local hex = args:gsub("^#", ""):upper()
    if not hex:match("^%x+$") or (#hex ~= 6 and #hex ~= 8) then
        NX:Print("Use /nx mouse color #RRGGBB or #RRGGBBAA.")
        return
    end
    config().color = "#" .. hex
    NX:SyncModule("mouse", true)
    NX:Print("Mouse cursor color is now #%s.", hex)
end

local function setTexture(args)
    local file = TEXTURES[args:lower():gsub("%.tga$", "")]
    if not file then
        NX:Print("Use /nx mouse texture circle or spiked.")
        return
    end
    config().texture = file
    NX:SyncModule("mouse", true)
    NX:Print("Mouse cursor texture is now %s.", args:lower())
end

NX:RegisterModule({
    key = "mouse", title = "Mouse cursor",
    option = "combat.mouseCursor.enabled", object = M,
    commands = {
        { "size", setNumber("size", 0, 100, 2), "<0-100>", "Set the size in pixels" },
        { "alpha", setNumber("alpha", 0, 1, 0.1), "<0-1>", "Set the opacity" },
        { "color", setColor, "<#RRGGBB>", "Set the color" },
        { "hz", setNumber("hz", 30, 600, 5), "<30-600>", "Set the updates per second" },
        { "texture", setTexture, "<circle|spiked>", "Set the shape" },
    },
})
