local NX = Nexus
NX.SkyridingEffects = NX.SkyridingEffects or {}
NX.CVars:Hold(NX.SkyridingEffects, "interface.skyridingEffects", "DisableAdvancedFlyingFullScreenEffects", true)

NX:RegisterModule({
    key = "skyridingEffects", page = "tweaks", title = "Stop skyriding screen effects",
    option = "interface.skyridingEffects.enabled", object = NX.SkyridingEffects,
})
