-- Marks recipes and orders that still give a first craft bonus.
local NX = Nexus
NX.SimpleFirstCraftBonus = NX.SimpleFirstCraftBonus or {}
local M = NX.SimpleFirstCraftBonus
local hooked
local icons = setmetatable({}, { __mode = "k" })

local function getRecipeID(row)
    local data = row.rowData or (row.GetElementData and row:GetElementData())
    if type(data) ~= "table" then return end
    data = data.data or data
    if data.recipeInfo then return data.recipeInfo.recipeID end
    local option = data.option or data
    if option.recipeID then return option.recipeID end
    if option.skillLineAbilityID then
        local info = C_TradeSkillUI.GetRecipeInfoForSkillLineAbility(option.skillLineAbilityID)
        return info and info.recipeID
    end
end

local function updateRow(row)
    local recipeID = NX:IsModuleEnabled("firstCraft") and getRecipeID(row)
    local shown = recipeID and C_TradeSkillUI.IsRecipeFirstCraft(recipeID)
    local icon = icons[row]
    if shown and not icon then
        icon = row:CreateTexture(nil, "OVERLAY", nil, 7)
        icon:SetAtlas("professions_icon_firsttimecraft", true)
        icon:SetScale(0.65)
        icons[row] = icon
    end
    if not icon then return end
    if shown then icon:SetPoint("LEFT", row.Count or row.Label or row.Name or row, "RIGHT", 5, -1) end
    icon:SetShown(shown == true)
end

local function lists()
    local browse = ProfessionsFrame.OrdersPage.BrowseFrame
    return { ProfessionsFrame.CraftingPage.RecipeList.ScrollBox, browse.RecipeList.ScrollBox, browse.OrderList.ScrollBox }
end

local function updateList(scrollBox)
    if scrollBox:GetView() then scrollBox:ForEachFrame(updateRow) end
end

local function hook()
    if not hooked then
        hooked = true
        for _, scrollBox in ipairs(lists()) do
            hooksecurefunc(scrollBox, "Update", function(self)
                if NX:IsModuleEnabled("firstCraft") then updateList(self) end
            end)
        end
    end
    for _, scrollBox in ipairs(lists()) do updateList(scrollBox) end
end

function M:Enable()
    NX.Functions:OnAddOnLoaded("Blizzard_Professions", hook)
end

function M:Disable()
    if hooked then hook() end
end

NX:RegisterModule({
    key = "firstCraft", page = "tweaks", title = "First craft bonus icons",
    option = "professions.simpleFirstCraftBonus.enabled", object = M,
})
