local _, A = (...), Nexus.parts.talents

local MUTATION_CUTOFF_LEVEL = A.MUTATION_CUTOFF_LEVEL or 90

-- Retail puts level-up rewards in a pooled EventToast frame.  We remove only
-- the talent-point toast from that queue and draw an equivalent toast here so
-- the addon can show the talent it actually purchased.

local function ShowSpellTooltip(button)
    if not button.spellID or not GameTooltip or not GameTooltip.SetSpellByID then return end
    GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
    GameTooltip:SetSpellByID(button.spellID)
    GameTooltip:Show()
end

local function HideSpellTooltip()
    if GameTooltip then GameTooltip:Hide() end
end

local function HasTalentText(value)
    return type(value) == 'string' and value:lower():find('talent', 1, true) ~= nil
end

local function IsLevelUpToast(info)
    if not info or not info.eventType then return true end
    local eventTypes = Enum and Enum.EventToastEventType
    if not eventTypes then return true end
    return info.eventType == eventTypes.LevelUp
        or info.eventType == eventTypes.LevelUpSpell
        or info.eventType == eventTypes.LevelUpDungeon
        or info.eventType == eventTypes.LevelUpRaid
        or info.eventType == eventTypes.LevelUpPvP
        -- Retail also uses LevelUpOther for the standalone talent-point
        -- notification ("New Talent Point Available").
        or info.eventType == eventTypes.LevelUpOther
end

local function IsTalentToast(info)
    if type(info) ~= 'table' then return false end

    -- English clients expose the title as "New Talent Point Available". The
    -- text check also catches localized clients when Blizzard's title fields
    -- contain the translated word, while the globals cover exact localization
    -- strings that are not English.
    if HasTalentText(info.title) or HasTalentText(info.subtitle)
        or HasTalentText(info.instructionText) or HasTalentText(info.link) then
        return true
    end

    if not IsLevelUpToast(info) then return false end
    for _, key in ipairs({
        'NEW_TALENT_POINT_AVAILABLE', 'NEW_TALENT_POINTS_AVAILABLE',
        'TALENT_POINT_AVAILABLE', 'TALENT_POINTS_AVAILABLE',
    }) do
        local text = _G[key]
        if text and (info.title == text or info.subtitle == text
            or info.instructionText == text or info.link == text) then
            return true
        end
    end
    return false
end

A.IsTalentToast = IsTalentToast

local function CreateNoticeFrame()
    if not UIParent or type(CreateFrame) ~= 'function' then return nil end

    local frame = CreateFrame('Button', nil, UIParent)
    frame:SetSize(418, 72)
    frame:SetFrameStrata('HIGH')
    if frame.SetToplevel then frame:SetToplevel(true) end
    frame:EnableMouse(true)
    frame.ignoreInLayout = true

    frame.background = frame:CreateTexture(nil, 'BACKGROUND')
    frame.background:SetAtlas('levelup-shadow-upper', true)
    frame.background:SetSize(326, 103)
    frame.background:SetPoint('BOTTOM', frame, 'BOTTOM', 0, 0)
    frame.background:SetAlpha(0.6)

    -- These are the same gold header/footer rulers used by the native toast.
    frame.headerRule = frame:CreateTexture(nil, 'BACKGROUND')
    frame.headerRule:SetAtlas('levelup-bar-gold', true)
    frame.headerRule:SetSize(418, 7)
    frame.headerRule:SetPoint('TOP', frame, 'TOP', 0, 0)

    frame.footerRule = frame:CreateTexture(nil, 'BACKGROUND')
    frame.footerRule:SetAtlas('levelup-bar-gold', true)
    frame.footerRule:SetSize(418, 7)
    frame.footerRule:SetPoint('BOTTOM', frame, 'BOTTOM', 0, 0)

    frame.icon = frame:CreateTexture(nil, 'ARTWORK')
    frame.icon:SetSize(36, 36)

    -- Match Blizzard's icon toast: the smaller green status line is above the
    -- larger yellow talent name, with the icon aligned to the left.
    frame.name = frame:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
    frame.name:SetJustifyH('LEFT')
    frame.name:SetTextColor(1.0, 0.82, 0.10)

    frame.header = frame:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
    frame.header:SetJustifyH('LEFT')
    frame.header:SetTextColor(0.0, 1.0, 0.0)

    -- Keep the notice visible while the pointer is over it, just like the
    -- native EventToast manager. On enter, restore full opacity in case the
    -- fade-out has already started. On leave, restart the normal timeout.
    frame:SetScript('OnEnter', function(self)
        if not self:IsShown() then return end
        self.hovered = true
        self.fadeState = 'hovered'
        self.fadeElapsed = 0
        self:SetAlpha(1)
        ShowSpellTooltip(self)
    end)
    frame:SetScript('OnLeave', function(self)
        self.hovered = false
        HideSpellTooltip()
        if not self:IsShown() then return end
        self.fadeState = 'delay'
        self.fadeElapsed = 0
        self:SetAlpha(1)
    end)
    frame:SetScript('OnHide', function(self)
        self.hovered = false
        self.fadeState = 'hidden'
        self.fadeElapsed = 0
        HideSpellTooltip()
    end)
    frame:SetScript('OnUpdate', function(self, elapsed)
        if self.hovered or not self:IsShown() then return end

        self.fadeElapsed = self.fadeElapsed + elapsed
        if self.fadeState == 'in' then
            self:SetAlpha(math.min(1, self.fadeElapsed / 0.5))
            if self.fadeElapsed >= 0.5 then
                self.fadeState = 'delay'
                self.fadeElapsed = 0
            end
        elseif self.fadeState == 'delay' then
            if self.fadeElapsed >= 3.5 then
                self.fadeState = 'out'
                self.fadeElapsed = self.fadeElapsed - 3.5
            end
        elseif self.fadeState == 'out' then
            self:SetAlpha(math.max(0, 1 - self.fadeElapsed / 0.5))
            if self.fadeElapsed >= 0.5 then
                self:Hide()
            end
        end
    end)

    frame:Hide()
    return frame
end

local function EnsureNoticeFrame(self)
    if self.learnedTalentNotice then return self.learnedTalentNotice end
    self.learnedTalentNotice = CreateNoticeFrame()
    return self.learnedTalentNotice
end

local function DisplayNotice(frame, name, spellID)
    frame:Hide()
    frame:SetParent(UIParent)
    frame:ClearAllPoints()
    local manager = _G.EventToastManagerFrame
    if manager then
        frame:SetPoint('TOP', manager, 'TOP', 0, 0)
    else
        frame:SetPoint('TOP', UIParent, 'TOP', 0, -190)
    end

    frame.header:SetText('Talent Purchased')
    frame.name:SetText(tostring(name or 'Unknown talent'))
    local textWidth = math.max(frame.header:GetStringWidth(), frame.name:GetStringWidth(), 120)
    local groupWidth = 36 + 10 + textWidth
    frame:SetWidth(418)
    frame.icon:ClearAllPoints()
    frame.icon:SetPoint('LEFT', frame, 'CENTER', -groupWidth / 2, 0)
    frame.name:ClearAllPoints()
    frame.name:SetPoint('BOTTOMLEFT', frame.icon, 'BOTTOMRIGHT', 10, 4)
    frame.header:ClearAllPoints()
    frame.header:SetPoint('BOTTOMLEFT', frame.name, 'TOPLEFT', 0, 1)

    local texture = spellID and C_Spell.GetSpellTexture(spellID)
    frame.spellID = spellID
    if texture then
        frame.icon:SetTexture(texture)
        frame.icon:Show()
    else
        frame.icon:Hide()
    end

    frame.fadeState = 'in'
    frame.fadeElapsed = 0
    frame:SetAlpha(0)
    frame:Show()
end

local pendingNotice
local pendingNoticeCheckScheduled = false
local pendingNoticeCheckAttempts = 0

local function NativeToastPending()
    local manager = _G.EventToastManagerFrame
    if manager then
        local active = manager.currentDisplayingToast
        if not active and type(manager.IsCurrentlyToasting) == 'function' then
            local ok, current = pcall(manager.IsCurrentlyToasting, manager)
            if ok then active = current end
        end
        if active then return true end
    end

    -- The queue contains all EventToast entries for the level-up sequence,
    -- including spell, dungeon, raid, PvP, and talent notifications. Waiting
    -- for an empty queue puts the replacement after the final native toast,
    -- rather than at the old talent-toast slot.
    if C_EventToastManager and C_EventToastManager.GetNextToastToDisplay then
        return C_EventToastManager.GetNextToastToDisplay() ~= nil
    end
    return false
end

local function FlushPendingNotice()
    if not pendingNotice then return true end

    -- Never carry a level-up notice past the hard mutation cutoff. This also
    -- prevents a delayed timer from showing stale UI after reaching level 90.
    if UnitLevel and UnitLevel('player') >= MUTATION_CUTOFF_LEVEL then
        pendingNotice = nil
        return true
    end
    if NativeToastPending() then return false end

    local notice = pendingNotice
    pendingNotice = nil
    local frame = EnsureNoticeFrame(A)
    if frame then DisplayNotice(frame, notice.name, notice.spellID) end
    return true
end

local function SchedulePendingNoticeCheck()
    if pendingNoticeCheckScheduled or not C_Timer or not C_Timer.After then return end
    pendingNoticeCheckScheduled = true
    local function check()
        pendingNoticeCheckScheduled = false
        if not pendingNotice then
            pendingNoticeCheckAttempts = 0
            return
        end
        if FlushPendingNotice() then
            pendingNoticeCheckAttempts = 0
            return
        end

        pendingNoticeCheckAttempts = pendingNoticeCheckAttempts + 1
        if pendingNoticeCheckAttempts >= 80 then
            -- Do not force the notice over a native toast or poll forever. A
            -- later EventToast transition will retry the final flush.
            pendingNoticeCheckAttempts = 0
            return
        end
        SchedulePendingNoticeCheck()
    end
    C_Timer.After(0.1, check)
end

function A:ShowLearnedTalent(name, spellID, level)
    if not level or not UIParent or type(CreateFrame) ~= 'function' then return end
    pendingNotice = { name = name, spellID = spellID, level = level }
    pendingNoticeCheckAttempts = 0
    if not FlushPendingNotice() then
        SchedulePendingNoticeCheck()
    end
end

local function InstallSideTalentToastSuppression()
    local side = _G.EventToastManagerSideDisplay
    if not side or side.atlTalentToastSuppressed then return end

    local original = side.DisplayToastAtIndex
    if type(original) ~= 'function' then return end

    side.atlTalentToastSuppressed = true
    side.atlOriginalDisplayToastAtIndex = original
    side.DisplayToastAtIndex = function(self, index)
        -- The side display receives a separate list when a level-up link is
        -- clicked in chat. Filter that list before its first frame is built.
        if A:Active() and type(self.toasts) == 'table' then
            for _ = 1, 32 do
                local info = self.toasts[index]
                if not IsTalentToast(info) then break end
                table.remove(self.toasts, index)
            end
        end
        return original(self, index)
    end
end

local function InstallTalentToastSuppression()
    local manager = _G.EventToastManagerFrame
    if manager and not manager.atlTalentToastSuppressed then
        local original = manager.DisplayToast
        if type(original) == 'function' and C_EventToastManager
            and C_EventToastManager.GetNextToastToDisplay then
            manager.atlTalentToastSuppressed = true
            manager.atlOriginalDisplayToast = original
            manager.DisplayToast = function(self, firstToast)
                if not A:Active() then return original(self, firstToast) end
                -- DisplayToast(false) normally removes the toast that just
                -- finished before reading the next one. Preserve that step
                -- before peeking so normal notifications keep their order.
                if not firstToast and C_EventToastManager.RemoveCurrentToast then
                    C_EventToastManager.RemoveCurrentToast()
                    firstToast = true
                end

                -- A level-up can enqueue more than one talent-point entry.
                -- Consume all matching entries before handing control back to
                -- Blizzard, otherwise the second one would still render.
                local removedTalentToast = false
                for _ = 1, 32 do
                    local info = C_EventToastManager.GetNextToastToDisplay()
                    if not IsTalentToast(info) then break end
                    C_EventToastManager.RemoveCurrentToast()
                    removedTalentToast = true
                end

                if removedTalentToast then
                    -- The queue may contain ordinary rewards after the talent
                    -- point; let Blizzard display those normally. The custom
                    -- notice is released only after the queue is exhausted.
                    original(self, true)
                else
                    original(self, firstToast)
                end

                -- When this call ended the final native toast, the manager
                -- has already hidden its frame, so the custom notice can be
                -- displayed at the same anchor without overlapping it.
                FlushPendingNotice()
            end
        end
    end

    InstallSideTalentToastSuppression()
end

A.InstallTalentToastSuppression = InstallTalentToastSuppression
