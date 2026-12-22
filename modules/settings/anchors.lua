local NX = Nexus
local editor, selected, controls
local previews = {}
local function clamp(v,lo,hi) return math.max(lo,math.min(hi,v)) end
local function round(v) return math.floor(v + 0.5) end
local function limit(x,y,w,h)
    local dx = math.max(0,(UIParent:GetWidth()-w)/2)
    local dy = math.max(0,(UIParent:GetHeight()-h)/2)
    return clamp(x,-dx,dx),clamp(y,-dy,dy)
end

function NX.PlaceAnchor(frame,db,name)
    local scale = NX.DB and NX.DB.layout and NX.DB.layout[name] or 1
    local x,y = limit(db.anchorX,db.anchorY,frame:GetWidth()*scale,frame:GetHeight()*scale)
    frame:SetScale(scale)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", x/scale, y/scale)
end

local function elements()
    local db = NX.DB
    return {
        {NX.Vault,db.dungeonsRaids.greatVault},
        {NX.Common.LowDurability,db.interface.lowDurability},
        {NX.BankWarboundItems,db.alerts.bankWarboundItems},
        {NX.ClickableBuffs,db.interface.clickableBuffs},
        {NX.StatsPlus,db.statsPlus},
        {NX.ArtisanMoxieBags,db.professions.artisanMoxieBags},
        {NX.DelveCompanion,db.delveWarning},
    }
end

local function cursor()
    local x,y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    return x/scale,y/scale
end

local function button(parent,label,x,y,w,callback)
    local b = CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",x,y)
    b:SetSize(w,24)
    b:SetText(label)
    b:SetScript("OnClick",callback)
    return b
end

local function highlight(p)
    if selected then selected.bg:SetColorTexture(.06,.18,.25,.85) end
    selected = p
    p.bg:SetColorTexture(.06,.43,.48,.95)
    p:SetFrameLevel(editor:GetFrameLevel()+5)
    controls.coords:SetText(("%s  %d × %d"):format(p.name,round(p:GetWidth()),round(p:GetHeight())))
    for key,field in pairs(controls.fields) do
        if not field:HasFocus() then field:SetText(tostring(round(key=="scale" and p.scale*100 or p[key]))) end
    end
end

local function snap(p,key,value,span)
    local best,dist = value,9
    local function candidate(v)
        local d = math.abs(value-v)
        if d < dist then best,dist = v,d end
    end
    candidate(0)
    local extent = ((key=="x" and UIParent:GetWidth() or UIParent:GetHeight())-span)/2
    candidate(extent)
    candidate(-extent)
    for _,other in ipairs(previews) do
        if p ~= other then
            local size = key=="x" and other:GetWidth() or other:GetHeight()
            candidate(other[key])
            for sign=-1,1,2 do
                candidate(other[key]+sign*(size+span)/2)
                candidate(other[key]+sign*(size-span)/2)
            end
        end
    end
    if dist > 8 and editor.grid then return round(value/8)*8 end
    return best
end

local function position(p,x,y,scale,drag)
    p.scale = clamp(scale,0.5,2)
    local w,h = p.w*p.scale,p.h*p.scale
    if drag and not IsAltKeyDown() then
        x,y = snap(p,"x",x,w),snap(p,"y",y,h)
    end
    p.x,p.y = limit(round(x),round(y),w,h)
    p:ClearAllPoints()
    p:SetSize(w,h)
    p:SetPoint("CENTER",editor,"CENTER",p.x,p.y)
    p.label:SetText(("%s\n%d, %d"):format(p.name,round(p.x),round(p.y)))
    highlight(p)
end

local function finish()
    editor:SetScript("OnUpdate",nil)
    editor.v:Hide()
    editor.h:Hide()
end

local function begin(p,sx,sy)
    highlight(p)
    local ox,oy = cursor()
    local x,y,scale = p.x,p.y,p.scale
    editor.v:Show()
    editor.h:Show()
    editor:SetScript("OnUpdate",function()
        if not IsMouseButtonDown("LeftButton") then finish() return end
        local mx,my = cursor()
        local dx,dy = mx-ox,my-oy
        if sx then
            position(p,x,y,scale+2*(sx*dx*p.w+sy*dy*p.h)/(p.w*p.w+p.h*p.h))
        else
            position(p,x+dx,y+dy,scale,true)
        end
        editor.v:SetPoint("CENTER",p,"CENTER")
        editor.h:SetPoint("CENTER",p,"CENTER")
    end)
end

local function preview(index)
    local p = CreateFrame("Frame",nil,editor)
    p.bg = p:CreateTexture(nil,"BACKGROUND")
    p.bg:SetAllPoints()
    p.label = p:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    p.label:SetPoint("CENTER")
    p:EnableMouse(true)
    p:SetScript("OnMouseDown",function(_,k) if k=="LeftButton" then begin(p) end end)
    for _,corner in ipairs({"TOPLEFT","TOPRIGHT","BOTTOMLEFT","BOTTOMRIGHT"}) do
        local handle = CreateFrame("Button",nil,p)
        handle:SetSize(14,14)
        handle:SetPoint(corner)
        local dot = handle:CreateTexture(nil,"ARTWORK")
        dot:SetAllPoints()
        dot:SetColorTexture(.4,1,.94,1)
        local sx,sy = corner:find("LEFT") and -1 or 1,corner:find("TOP") and 1 or -1
        handle:SetScript("OnMouseDown",function() begin(p,sx,sy) end)
    end
    p.selector = button(controls,p.name or "",12,-32-index*26,220,function() highlight(p) end)
    previews[index] = p
    return p
end

local function save()
    if InCombatLockdown() then return end
    for _,p in ipairs(previews) do
        NX.DB.layout[p.name] = p.scale
        p.db.anchorX,p.db.anchorY = round(p.x),round(p.y)
        if p.target then NX.PlaceAnchor(p.target,p.db,p.name) end
    end
    editor:Hide()
end

local function create()
    editor = CreateFrame("Frame","NexusLayoutCanvas",UIParent)
    editor:SetAllPoints()
    editor:SetFrameStrata("FULLSCREEN_DIALOG")
    editor:EnableMouse(true)
    editor:EnableKeyboard(true)
    editor:SetPropagateKeyboardInput(false)
    editor:SetScript("OnHide",finish)
    editor.grid = true
    local bg = editor:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0,0,0,.52)
    for _,key in ipairs({"v","h"}) do
        local line = editor:CreateTexture(nil,"OVERLAY")
        line:SetSize(key=="v" and 1 or UIParent:GetWidth(),key=="h" and 1 or UIParent:GetHeight())
        line:SetColorTexture(.4,1,.9,.7)
        line:Hide()
        editor[key] = line
    end
    controls = CreateFrame("Frame",nil,editor,"BasicFrameTemplateWithInset")
    controls:SetFrameLevel(editor:GetFrameLevel()+20)
    controls:SetSize(245,406)
    controls:SetPoint("LEFT",20,0)
    controls:SetMovable(true)
    controls:SetClampedToScreen(true)
    controls:EnableMouse(true)
    controls:RegisterForDrag("LeftButton")
    controls:SetScript("OnDragStart",controls.StartMoving)
    controls:SetScript("OnDragStop",controls.StopMovingOrSizing)
    controls.TitleText:SetText("Nexus • Layout")
    controls.CloseButton:SetScript("OnClick",function() editor:Hide() end)
    controls.coords = controls:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    controls.coords:SetPoint("TOP",0,-34)
    controls.fields = {}
    for i,key in ipairs({"x","y","scale"}) do
        local field = CreateFrame("EditBox",nil,controls,"InputBoxTemplate")
        controls.fields[key] = field
        field:SetAutoFocus(false)
        field:SetSize(58,22)
        field:SetPoint("TOPLEFT",20+(i-1)*75,-265)
        local caption = controls:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        caption:SetPoint("BOTTOM",field,"TOP")
        caption:SetText(key=="scale" and "Scale %" or key:upper())
        field:SetScript("OnEnterPressed",function(self)
            local value = tonumber(self:GetText())
            self:ClearFocus()
            if value then
                local p = selected
                position(p,key=="x" and value or p.x,key=="y" and value or p.y,key=="scale" and value/100 or p.scale)
            end
        end)
    end
    button(controls,"Centre",12,-298,70,function() position(selected,0,0,selected.scale) end)
    button(controls,"Reset",85,-298,66,function() position(selected,0,0,1) end)
    button(controls,"Grid on",154,-298,78,function(b) editor.grid=not editor.grid b:SetText(editor.grid and "Grid on" or "Grid off") end)
    button(controls,"Cancel",12,-362,108,function() editor:Hide() end)
    button(controls,"Save",124,-362,108,save)
    local hint = controls:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    hint:SetPoint("TOP",0,-333)
    hint:SetText("Alt: free drag   •   Shift: 10px nudge")
    editor:SetScript("OnKeyDown",function(_,key)
        if key=="ESCAPE" then editor:Hide() return end
        local step = IsShiftKeyDown() and 10 or 1
        local p = selected
        if key=="LEFT" or key=="RIGHT" then position(p,p.x+(key=="LEFT" and -step or step),p.y,p.scale)
        elseif key=="UP" or key=="DOWN" then position(p,p.x,p.y+(key=="DOWN" and -step or step),p.scale) end
    end)
end

function NX.EditAnchors()
    if InCombatLockdown() then return end
    if not editor then create() end
    editor:Show()
    for i,pair in ipairs(elements()) do
        local obj,db = pair[1],pair[2]
        local p = previews[i] or preview(i)
        p.name,p.db,p.target = obj.AnchorDisplayName,db,obj.Anchor
        p.selector:SetText(p.name)
        p.w = math.max(120,p.target and p.target:GetWidth() or 230)
        p.h = math.max(40,p.target and p.target:GetHeight() or 60)
        position(p,db.anchorX or 0,db.anchorY or 0,NX.DB.layout[p.name] or 1)
    end
    highlight(previews[1])
end

local watcher = CreateFrame("Frame")
for _,event in ipairs({"PLAYER_LOGIN","PLAYER_REGEN_DISABLED","DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED","PLAYER_REGEN_ENABLED"}) do
    watcher:RegisterEvent(event)
end
watcher:SetScript("OnEvent",function(_,event)
    if editor then editor:Hide() end
    if not NX.DB or InCombatLockdown() then return end
    for _,pair in ipairs(elements()) do
        local obj,db = pair[1],pair[2]
        local frame = obj.Anchor
        if frame and db then NX.PlaceAnchor(frame,db,obj.AnchorDisplayName) end
    end
end)
