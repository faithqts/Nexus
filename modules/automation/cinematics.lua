-- Skips cinematics, either at once or without the "are you sure" prompt.
local NX = Nexus
NX.Cinematics = NX.Cinematics or {}
local M = NX.Cinematics
local frame, hooked

local function config()
    return NX.DB.automation.cinematics
end

local function setupQuickSkipHooks()
    if hooked then return end
    if not CinematicFrame or not CinematicFrame.HookScript then return end

    CinematicFrame:HookScript("OnKeyDown", function(_, key)
        if not config().quickSkip then return end
        if key == "ESCAPE" then
            if CinematicFrame:IsShown() and CinematicFrame.closeDialog and CinematicFrameCloseDialogConfirmButton then
                CinematicFrame.closeDialog:Hide()
            end
        end
    end)

    CinematicFrame:HookScript("OnKeyUp", function(_, key)
        if not config().quickSkip then return end
        if key == "SPACE" or key == "ESCAPE" or key == "ENTER" then
            if CinematicFrame:IsShown() and CinematicFrame.closeDialog and CinematicFrameCloseDialogConfirmButton then
                CinematicFrameCloseDialogConfirmButton:Click()
            end
        end
    end)

    if MovieFrame and MovieFrame.HookScript then
        MovieFrame:HookScript("OnKeyUp", function(_, key)
            if not config().quickSkip then return end
            if key == "SPACE" or key == "ESCAPE" or key == "ENTER" then
                if MovieFrame:IsShown() and MovieFrame.CloseDialog and MovieFrame.CloseDialog.ConfirmButton then
                    MovieFrame.CloseDialog.ConfirmButton:Click()
                end
            end
        end)
    end

    hooked = true
end

local function shouldSkip(option)
    local when = config()[option]
    return config().autoSkip or when == "always" or (when == "instances" and IsInInstance())
end

local function skip(_, event, movieID)
    if not shouldSkip(event == "PLAY_MOVIE" and "movies" or "scenes") then return end
    if event == "PLAY_MOVIE" then
        config().lastMovie = movieID
        MovieFrame:Hide()
    elseif CinematicFrame and CinematicFrame.isRealCinematic then
        StopCinematic()
    elseif CanCancelScene() then
        CancelScene()
    end
end

function M:Refresh()
    if config().quickSkip then setupQuickSkipHooks() end
    if config().autoSkip or config().scenes ~= "never" or config().movies ~= "never" then
        if not frame then
            frame = CreateFrame("Frame")
            frame:SetScript("OnEvent", skip)
        end
        frame:RegisterEvent("CINEMATIC_START")
        frame:RegisterEvent("PLAY_MOVIE")
    elseif frame then
        frame:UnregisterAllEvents()
    end
end
M.Enable = M.Refresh
M.Disable = M.Refresh

-- The two options exclude each other. Skipping outright wins if both are saved.
function M:SetMode(option, enabled)
    config()[option] = enabled
    local other = option == "autoSkip" and "quickSkip" or "autoSkip"
    if enabled then config()[other] = false end
    NX:SyncModule("cinematics", true)
end

local function replay()
    local movieID = config().lastMovie
    if not movieID then return NX:Print("Nexus has not skipped a movie yet.") end
    MovieFrame_PlayMovie(MovieFrame, movieID)
end

local function setMode(args, name)
    if name == "auto" or name == "quick" then
        M:SetMode(name == "auto" and "autoSkip" or "quickSkip", true)
    else
        config().scenes, config().movies = "never", "never"
        M:SetMode("autoSkip", false)
        M:SetMode("quickSkip", false)
        Settings.NotifyUpdate("NEXUS_CIN_SCENES")
        Settings.NotifyUpdate("NEXUS_CIN_MOVIES")
    end
    NX:Print("Cinematic skipping is now %s.", name)
end

local function showStatus()
    local db = config()
    NX:Print("Cinematic skipping is %s.", db.autoSkip and "auto" or db.quickSkip and "quick" or "off")
    NX:Print("In-game cinematics: %s. Movies: %s.", db.autoSkip and "always" or db.scenes, db.autoSkip and "always" or db.movies)
end

NX:RegisterModule({
    key = "cinematics", title = "Skip cinematics", object = M,
    get = function()
        local db = config()
        return db.autoSkip or db.quickSkip or db.scenes ~= "never" or db.movies ~= "never"
    end,
    set = function(enabled)
        config().autoSkip, config().quickSkip = enabled, false
    end,
    commands = {
        { "auto", setMode, nil, "Skip every cinematic" },
        { "quick", setMode, nil, "Skip without the prompt when you press Esc, Space or Enter" },
        { "off", setMode, nil, "Never skip" },
        { "replay", replay, nil, "Play the last movie that was skipped" },
        { "status", showStatus, nil, "Show the current mode" },
    },
})
