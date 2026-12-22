-- Replaces Blizzard's tooltip money line, which can error on restricted values.
local NX = Nexus
NX.MoneyFrameFix = NX.MoneyFrameFix or {}
local M = NX.MoneyFrameFix

StaticPopupDialogs.NEXUS_RELOAD_MONEY_FRAME_FIX = {
    text = "This change needs a UI reload.",
    button1 = "Reload now",
    button2 = CANCEL,
    OnAccept = function() C_UI.Reload() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function M:Enable(byUser)
    if byUser then
        StaticPopup_Show("NEXUS_RELOAD_MONEY_FRAME_FIX")
        return
    end
    SetTooltipMoney = function(tooltip, money, _, prefix, suffix)
        if not tooltip or not tooltip.AddLine then return end
        tooltip:AddLine((prefix or "") .. "  " .. NX:FormatGoldCopper(money or 0) .. " " .. (suffix or ""), 0, 1, 1)
    end
end

function M:Disable()
    StaticPopup_Show("NEXUS_RELOAD_MONEY_FRAME_FIX")
end

NX:RegisterModule({
    key = "moneyFrame", page = "tweaks", title = "Tooltip money fix",
    option = "interface.moneyFrameFix.enabled", object = M,
})
