local NX = Nexus
NX.AlwaysSharpen = NX.AlwaysSharpen or {}
NX.CVars:Hold(NX.AlwaysSharpen, "interface.alwaysSharpen", "ResampleAlwaysSharpen", true)

NX:RegisterModule({
    key = "alwaysSharpen", page = "tweaks", title = "Always sharpen the image",
    option = "interface.alwaysSharpen.enabled", object = NX.AlwaysSharpen,
})
