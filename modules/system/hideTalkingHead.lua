local NX = Nexus
NX.HideTalkingHead = NX.HideTalkingHead or {}
local M = NX.HideTalkingHead
local hooked

function M:Enable()
    if not TalkingHeadFrame then return end
    TalkingHeadFrame:Hide()
    if hooked then return end
    hooked = true
    hooksecurefunc(TalkingHeadFrame, "PlayCurrent", function(frame)
        if NX:IsModuleEnabled("talkingHead") then frame:Hide() end
    end)
end

NX:RegisterModule({
    key = "talkingHead", page = "tweaks", title = "Hide the talking head",
    option = "system.hideTalkingHead.enabled", object = M,
})
