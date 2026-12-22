-- Shows coordinates on the world map and under the minimap.
local NX = Nexus
local map, minimap = {}, {}

local function readable(value)
    if not issecretvalue or not issecretvalue(value) then return value end
end

local function playerPosition()
    local mapID = readable(C_Map.GetBestMapForUnit("player"))
    local position = mapID and readable(C_Map.GetPlayerMapPosition(mapID, "player"))
    if not position then return end
    local x, y = position:GetXY()
    x, y = readable(x), readable(y)
    if x and y then return x * 100, y * 100 end
end

-- The game gives no position in instances, so the text is cleared there.
local function show(text, label, x, y)
    if x then
        text:SetFormattedText("%s%.1f / %.1f", label, x, y)
    else
        text:SetText("")
    end
end

local function cursorPosition()
    local x, y = WorldMapFrame:GetNormalizedCursorPosition()
    x, y = readable(x), readable(y)
    if x and y and x >= 0 and y >= 0 and x <= 1 and y <= 1 then return x * 100, y * 100 end
end

-- A hidden frame does no work, so the map version costs nothing while the map is closed.
local function throttle(frame, interval, update)
    local elapsed = interval
    frame:SetScript("OnUpdate", function(_, seconds)
        elapsed = elapsed + seconds
        if elapsed < interval then return end
        elapsed = 0
        update()
    end)
end

function map:Enable()
    if NX.TurnIn.legacyActive then return end
    if not self.frame then
        local frame = CreateFrame("Frame", nil, WorldMapFrame)
        frame:SetSize(300, 16)
        frame:SetPoint("LEFT", WorldMapFrame.BorderFrame, "BOTTOMLEFT", 6, 10)
        frame:SetFrameStrata("FULLSCREEN_DIALOG")
        local cursor = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        cursor:SetPoint("LEFT")
        local player = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        player:SetPoint("LEFT", frame, "LEFT", 150, 0)
        throttle(frame, 0.1, function()
            show(cursor, "Cursor ", cursorPosition())
            show(player, "You ", playerPosition())
        end)
        self.frame = frame
    end
    self.frame:Show()
end

function minimap:Enable()
    if NX.TurnIn.legacyActive then return end
    if not self.frame then
        local frame = CreateFrame("Frame", nil, Minimap)
        frame:SetSize(120, 14)
        frame:SetPoint("TOP", Minimap, "BOTTOM", 0, -5)
        local text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        text:SetPoint("CENTER")
        throttle(frame, 0.2, function() show(text, "", playerPosition()) end)
        self.frame = frame
    end
    self.frame:Show()
end

local function hide(self)
    if self.frame then self.frame:Hide() end
end
map.Disable, minimap.Disable = hide, hide

NX:RegisterModule({ key = "mapCoordinates", page = "coords", title = "World map", option = "interface.coordinates.map", object = map })
NX:RegisterModule({ key = "minimapCoordinates", page = "coords", title = "Minimap", option = "interface.coordinates.minimap", object = minimap })
