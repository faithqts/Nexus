local NX = Nexus
NX.MotionSickness = NX.MotionSickness or {}
NX.CVars:Hold(NX.MotionSickness, "interface.motionSickness", "motionSicknessLandscapeDarkening", false)

NX:RegisterModule({
    key = "motionSickness", page = "tweaks", title = "Stop landscape darkening",
    option = "interface.motionSickness.enabled", object = NX.MotionSickness,
})
