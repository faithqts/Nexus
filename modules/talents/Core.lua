local _, A = (...), Nexus.parts.talents

A.state = 'Starting'
A.MUTATION_CUTOFF_LEVEL = 90
local function SelectionMatches(node, entryID)
    return node and node.activeEntry and node.activeEntry.entryID == entryID
end
local function IsHeroSelectionNode(node)
    local nodeTypes = Enum and Enum.TraitNodeType
    return node and nodeTypes and node.type == nodeTypes.SubTreeSelection
end
function A:Say(text) Nexus:Print('Talents: ' .. tostring(text)) end
function A:Status(text)
    local routine = text == 'Ready' or text == 'Waiting for commit confirmation.'
        or text == 'Waiting for staged changes to clear.'
        or text == 'No legal target purchase with available currency.'
    local levelBlocker = self.levelUpLevel and text == 'No legal target purchase with available currency.'
    if self.state ~= text and (NexusTalentDB.debug or not routine or levelBlocker) then self:Say(text) end
    self.state = text
end
function A:GateReason()
    if not NexusTalentDB or not NexusTalentDB.enabled then return 'Disabled.' end
    if UnitLevel('player') >= A.MUTATION_CUTOFF_LEVEL or self.cutoff then return 'Level 90 cutoff: mutation disabled.' end
    if UnitLevel('player') < 10 then return 'Waiting until level 10.' end
    if not select(1, GetBuildInfo()):match('^12%.1%.') then return 'Unsupported client: requires Retail 12.1.' end
    if InCombatLockdown() then return 'Waiting until combat ends.' end
end
function A:Gate()
    local level = UnitLevel('player')
    return NexusTalentDB and NexusTalentDB.enabled and level >= 10 and level < A.MUTATION_CUTOFF_LEVEL
        and not self.cutoff and select(1, GetBuildInfo()):match('^12%.1%.') ~= nil
        and not InCombatLockdown()
end
function A:Clear()
    self.pending, self.transaction, self.recovery, self.budget, self.levelUpLevel = nil, nil, nil, 0, nil
    self.recoveryAttempts = 0
    if self.timer then self.timer:Cancel(); self.timer = nil end
end
local talentLockFrame, talentLockTarget
function A:RefreshTalentLock()
    local talentFrame = talentLockTarget
    if not talentFrame or not talentLockFrame then return end
    local enabled = NexusTalentDB and NexusTalentDB.enabled
        and UnitLevel('player') < self.MUTATION_CUTOFF_LEVEL
    local visible = talentFrame.IsVisible and talentFrame:IsVisible() or talentFrame:IsShown()
    local parentVisible = not PlayerSpellsFrame or not PlayerSpellsFrame.IsVisible
        or PlayerSpellsFrame:IsVisible()
    talentLockFrame:SetShown(enabled and visible and parentVisible)
end
function A:InstallTalentLock()
    local talentFrame = PlayerSpellsFrame and PlayerSpellsFrame.TalentsFrame
    if not talentFrame then return end
    if talentLockTarget == talentFrame then self:RefreshTalentLock(); return end
    talentLockTarget = talentFrame
    -- Keep the lock outside the talent frame's child hierarchy. Blizzard's
    -- scroll/content children can otherwise render above a child overlay.
    talentLockFrame = CreateFrame('Frame', nil, UIParent)
    talentLockFrame:SetPoint('TOPLEFT', talentFrame, 'TOPLEFT')
    talentLockFrame:SetPoint('BOTTOMRIGHT', talentFrame, 'BOTTOMRIGHT')
    talentLockFrame:SetFrameStrata('DIALOG')
    talentLockFrame:SetFrameLevel(1000)
    talentLockFrame:EnableMouse(true)
    talentLockFrame:SetScript('OnMouseDown', function() end)
    talentLockFrame:SetScript('OnMouseUp', function() end)
    local shade = talentLockFrame:CreateTexture(nil, 'BACKGROUND')
    shade:SetAllPoints(talentLockFrame)
    shade:SetColorTexture(0, 0, 0, 0.5)
    local label = talentLockFrame:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
    label:SetPoint('CENTER')
    label:SetTextScale(2)
    label:SetText('Nexus is choosing your talents')
    talentFrame:HookScript('OnShow', function() A:RefreshTalentLock() end)
    talentFrame:HookScript('OnHide', function() if talentLockFrame then talentLockFrame:Hide() end end)
    self:RefreshTalentLock()
end
function A:Queue(fresh)
    if not self:Gate() then
        if UnitLevel('player') >= A.MUTATION_CUTOFF_LEVEL or self.cutoff or not NexusTalentDB.enabled then self:Clear() end
        self:Status(self:GateReason() or 'Waiting for client data.')
        return
    end
    if fresh then self.budget = 128; self.retries = 0 end
    if self.timer then return end
    self.timer = C_Timer.NewTimer(0.25, function() self.timer = nil; self:Process() end)
end
function A:Retry()
    self.retries = (self.retries or 0) + 1
    if self.retries <= 3 then self:Queue(false) end
end
function A:Mutate(s, fn, ...)
    if not self:Gate() or C_ClassTalents.GetActiveConfigID() ~= s.config
        or C_SpecializationInfo.GetSpecializationInfo(C_SpecializationInfo.GetSpecialization()) ~= s.spec then return false end
    if C_ClassTalents.GetLastSelectedSavedConfigID(s.spec) ~= s.saved then return false end
    local ok, result = pcall(fn, ...)
    if not ok then self:Status('Client rejected talent operation: ' .. tostring(result)); return false end
    return result == true
end
local function StartCommit(self, s, t)
    local canChange, canAdd = C_ClassTalents.CanChangeTalents()
    -- A Hero-only selection is a valid staged config even when the class-talent
    -- API reports no ordinary rank changes to add. The shared trait API is the
    -- authoritative readiness check for this selection-only commit.
    local heroReady = t.heroSelection and C_Traits.IsReadyForCommit
        and C_Traits.IsReadyForCommit() == true
    if not canChange and not canAdd and not heroReady then
        self:Status(t.heroSelection and 'Waiting for Hero Talent commit availability.'
            or 'Commit unavailable. Apply staged talent using the talent UI.')
        self:Retry()
        return false
    end
    t.started = true
    if not self:Mutate(s, C_ClassTalents.CommitConfig, s.saved) then
        t.failed = true
        self:Status('Commit rejected. Use Apply Changes in the talent UI.')
        self:Queue(false)
        return false
    end
    local transaction = self.transaction
    C_Timer.After(5, function()
        if self.transaction == transaction and transaction and not transaction.confirmed then
            transaction.failed = true; self:Status('Commit confirmation timed out. Inspect talents and /nx talents process.'); self:Queue(false)
        end
    end)
    return true
end
local function RecoveryFailed(self, text)
    self.recovery = nil
    self.transaction = nil
    self:Status(text)
end
local function QueueRecovery(self)
    local recovery = self.recovery
    recovery.retries = (recovery.retries or 0) + 1
    if recovery.retries <= 5 then
        self:Queue(false)
    else
        RecoveryFailed(self, 'Talent recovery could not become ready. Use the talent UI, then /nx talents process.')
    end
end
local function BeginRecovery(self, s, reason)
    if self.recovery then return end
    if (self.recoveryAttempts or 0) >= 1 then
        if C_Traits.ConfigHasStagedChanges(s.config) and C_Traits.RollbackConfig then
            pcall(C_Traits.RollbackConfig, s.config)
        end
        self.transaction = nil
        self:Status('Talent recovery failed twice. Use the talent UI, then /nx talents process.')
        return
    end
    self.recoveryAttempts = (self.recoveryAttempts or 0) + 1
    self.transaction = nil
    self.recovery = { config = s.config, spec = s.spec, saved = s.saved, tree = s.tree,
        phase = 'rollback', reason = reason, retries = 0, confirmed = false }
    self:Status('Talent apply failed; resetting talents for one-by-one recovery.')
    self:Queue(false)
end
local function StepRecovery(self, s)
    local recovery = self.recovery
    if recovery.config ~= s.config or recovery.spec ~= s.spec or recovery.saved ~= s.saved then
        RecoveryFailed(self, 'Talent recovery stopped because the configuration changed.')
        return
    end
    if recovery.phase == 'rollback' then
        if C_Traits.ConfigHasStagedChanges(s.config) then
            if not C_Traits.RollbackConfig or not self:Mutate(s, C_Traits.RollbackConfig, s.config) then
                RecoveryFailed(self, 'Talent recovery could not clear staged changes. Use the talent UI.')
                return
            end
        end
        recovery.phase = 'reset'
        self:Queue(false)
        return
    end
    if recovery.phase == 'reset' then
        if not C_Traits.ResetTree or not self:Mutate(s, C_Traits.ResetTree, s.config, s.tree) then
            RecoveryFailed(self, 'Talent recovery could not reset the talent tree. Use the talent UI.')
            return
        end
        -- C_Traits.ResetTree also clears Hero Talent ranks and selection; the
        -- native Class Talents UI avoids this API specifically to preserve Hero Talents.
        recovery.phase = 'reset_commit'
        self:Queue(false)
        return
    end
    if recovery.phase == 'reset_commit' then
        if not C_Traits.ConfigHasStagedChanges(s.config) then
            recovery.phase = 'apply'
            self:Queue(false)
            return
        end
        local canChange, canAdd = C_ClassTalents.CanChangeTalents()
        local ready = C_Traits.IsReadyForCommit and C_Traits.IsReadyForCommit() == true
        if not canChange and not canAdd and not ready then
            self:Status('Waiting for talent reset commit availability.')
            QueueRecovery(self)
            return
        end
        recovery.phase = 'reset_started'
        if not self:Mutate(s, C_ClassTalents.CommitConfig, s.saved) then
            RecoveryFailed(self, 'Talent reset commit was rejected. Use the talent UI.')
            return
        end
        local transaction = recovery
        C_Timer.After(5, function()
            if self.recovery == transaction and transaction.phase == 'reset_started'
                and not transaction.confirmed then
                transaction.failed = true
                self:Status('Talent reset confirmation timed out. Use the talent UI.')
                self:Queue(false)
            end
        end)
        return
    end
    if recovery.phase == 'reset_started' then
        if recovery.failed then
            RecoveryFailed(self, 'Talent reset commit failed. Use the talent UI, then /nx talents process.')
            return
        end
        if not recovery.confirmed then self:Status('Waiting for talent reset confirmation.'); return end
        if C_Traits.ConfigHasStagedChanges(s.config) then self:Status('Waiting for talent reset changes to clear.'); return end
        recovery.phase = 'apply'
        self:Queue(false)
        return
    end
    if recovery.phase == 'apply' then
        self.recovery = nil
        self.budget = 128
        self:Queue(false)
    end
end
function A:Process()
    if self.running or not self:Gate() then return end
    self.running = true
    local ok, err = pcall(self.Step, self)
    self.running = false
    if not ok then self:Status('Stopped: ' .. tostring(err)) end
end
function A:Step()
    if not self:Gate() then return end
    local s, err = self:Snapshot()
    if not s then self:Status(err); self:Retry(); return end
    -- nil commits the default working config; named saves require the Auto Talent Leveler loadout.
    local saved = C_ClassTalents.GetLastSelectedSavedConfigID(s.spec)
    s.saved = saved
    local savedInfo = saved and C_Traits.GetConfigInfo(saved)
    if C_ClassTalents.GetStarterBuildActive() then
        self:Status('Starter Build is active. Select Default Loadout or Auto Talent Leveler in the talent UI.'); return
    end
    if saved and (not savedInfo or savedInfo.name ~= 'Auto Talent Leveler') then
        self:Status('Select Default Loadout or a loadout named Auto Talent Leveler in the talent UI.'); return
    end
    if self.recovery then StepRecovery(self, s); return end
    if self.transaction then
        local t = self.transaction
        if t.config ~= s.config or t.spec ~= s.spec or t.saved ~= saved then
            self.transaction = nil; self:Status('Configuration changed; pending work stopped.'); return
        end
        if t.failed then BeginRecovery(self, s, 'commit'); return end
        if not t.started then
            if not C_Traits.ConfigHasStagedChanges(s.config) then
                self:Status('Hero Talent selection was not staged. Inspect talents and /nx talents process.')
                self.transaction = nil
                return
            end
            StartCommit(self, s, t)
            return
        end
        if not t.confirmed then self:Status('Waiting for commit confirmation.'); return end
        if C_Traits.ConfigHasStagedChanges(s.config) then self:Status('Waiting for staged changes to clear.'); return end
        local n = s.nodes[t.node]
        local selectionConfirmed = t.choice and SelectionMatches(n, t.entry)
        if not n or (n.ranksPurchased <= t.before and not selectionConfirmed) then
            self:Status('Commit made no confirmed rank progress.'); self.transaction = nil; return
        end
        local learnedName = self:NodeName(s.config, n, t.entry)
        local learnedSpellID = self:NodeSpellID(s.config, n, t.entry)
        self:Say((t.level and ('Level ' .. t.level .. ': ') or '') .. 'Learned ' .. learnedName .. '.')
        if t.level and self.ShowLearnedTalent then
            self:ShowLearnedTalent(learnedName, learnedSpellID, t.level)
        end
        self.transaction = nil
    end
    if C_Traits.ConfigHasStagedChanges(s.config) then self:Status('Existing staged edits: apply or undo them in the talent UI.'); return end
    local target; target, err = self:Resolve(s)
    if not target then self:Status(err); return end
    local nextNode, reason, total = self.Resolver.Next(target, s.nodes)
    self:Status(reason)
    if NexusTalentDB.debug then self:Say('config=' .. s.config .. ' tree=' .. s.tree .. ' purchased=' .. total) end
    if not nextNode or (self.budget or 0) <= 0 then self.levelUpLevel = nil; return end
    self.budget = self.budget - 1
    local id, t, n = nextNode.id, nextNode.target, nextNode.node
    if NexusTalentDB.debug then self:Say('node=' .. id .. ' entry=' .. t.entry .. ' rank=' .. n.ranksPurchased .. '/' .. t.rank .. ' eligible=true') end
    local success
    if not self:Gate() then return end
    self:Say((self.levelUpLevel and ('Level ' .. self.levelUpLevel .. ': ') or '')
        .. 'Picking ' .. self:NodeName(s.config, n, t.entry) .. ' (rank ' .. (n.ranksPurchased + 1) .. '/' .. t.rank .. ').')
    if t.choice and (not n.activeEntry or n.activeEntry.entryID ~= t.entry) then
        success = self:Mutate(s, C_Traits.SetSelection, s.config, id, t.entry)
    else
        success = self:Mutate(s, C_Traits.PurchaseRank, s.config, id)
    end
    if not success then
        BeginRecovery(self, s, 'purchase')
        return
    end
    local after = C_Traits.GetNodeInfo(s.config, id)
    local selectionChanged = t.choice and SelectionMatches(after, t.entry)
    -- SetSelection can stage a Hero Talent choice before GetNodeInfo reflects it.
    -- Keep the transaction alive and let the post-commit confirmation verify it.
    local heroSelection = t.choice and IsHeroSelectionNode(n)
    if not after or (after.ranksPurchased <= n.ranksPurchased and not selectionChanged and not heroSelection) then
        BeginRecovery(self, s, 'no progress')
        return
    end
    if not self:Gate() then self:Clear(); return end
    self.transaction = { config = s.config, spec = s.spec, saved = saved, node = id, entry = t.entry,
        choice = t.choice, heroSelection = heroSelection, before = n.ranksPurchased, level = self.levelUpLevel }
    StartCommit(self, s, self.transaction)
end

local frame = CreateFrame('Frame')
A.frame = frame
local EVENTS = { 'PLAYER_ENTERING_WORLD', 'PLAYER_LEVEL_UP',
    'ACTIVE_PLAYER_SPECIALIZATION_CHANGED', 'ACTIVE_COMBAT_CONFIG_CHANGED', 'PLAYER_REGEN_ENABLED', 'TRAIT_CONFIG_UPDATED',
    'TRAIT_CONFIG_LIST_UPDATED', 'TRAIT_TREE_CHANGED', 'TRAIT_TREE_CURRENCY_INFO_UPDATED',
    'TRAIT_SUB_TREE_CHANGED', 'CONFIG_COMMIT_FAILED' }
frame:SetScript('OnEvent', function(_, event, arg)
    A:RefreshTalentLock()
    if event == 'PLAYER_LEVEL_UP' then
        A.levelUpLevel = arg
        -- Surface the outcome of each level-up even if the blocker is unchanged.
        A.state = 'Checking talents after level-up.'
    end
    if event == 'PLAYER_LEVEL_UP' and arg >= A.MUTATION_CUTOFF_LEVEL then
        A.cutoff = true
        frame:UnregisterAllEvents()
        A:Clear()
        A:Status('Level 90 cutoff: mutation disabled.')
        return
    end
    if event == 'ACTIVE_PLAYER_SPECIALIZATION_CHANGED' or event == 'ACTIVE_COMBAT_CONFIG_CHANGED' then A:Clear() end
    if A.transaction and arg == A.transaction.config then
        if event == 'CONFIG_COMMIT_FAILED' then A.transaction.failed = true end
        if event == 'TRAIT_CONFIG_UPDATED' then A.transaction.confirmed = true end
    end
    if A.recovery and arg == A.recovery.config and A.recovery.phase == 'reset_started' then
        if event == 'CONFIG_COMMIT_FAILED' then A.recovery.failed = true end
        if event == 'TRAIT_CONFIG_UPDATED' then A.recovery.confirmed = true end
    end
    local fresh = event == 'PLAYER_ENTERING_WORLD' or event == 'PLAYER_LEVEL_UP'
        or event == 'ACTIVE_PLAYER_SPECIALIZATION_CHANGED' or event == 'ACTIVE_COMBAT_CONFIG_CHANGED' or event == 'PLAYER_REGEN_ENABLED'
    A:Queue(fresh)
end)

-- There is nothing to do from level 90, so no events are used then.
function A:Enable()
    if UnitLevel('player') >= A.MUTATION_CUTOFF_LEVEL then
        self.state = self:GateReason()
        return
    end
    for _, event in ipairs(EVENTS) do frame:RegisterEvent(event) end
    self.InstallTalentToastSuppression()
    Nexus.Functions:OnAddOnLoaded('Blizzard_PlayerSpells', function() A:InstallTalentLock() end)
    self:Queue(true)
end

function A:Disable()
    frame:UnregisterAllEvents()
    self:Clear()
    self:RefreshTalentLock()
end

function A:Active()
    return NexusTalentDB.enabled and UnitLevel('player') < self.MUTATION_CUTOFF_LEVEL
end

local init = CreateFrame('Frame')
init:RegisterEvent('ADDON_LOADED')
init:SetScript('OnEvent', function(self, _, name)
    if name ~= 'Nexus' then return end
    self:UnregisterAllEvents()
    A:InitDB()
end)
