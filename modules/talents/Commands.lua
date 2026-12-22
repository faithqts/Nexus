local A = Nexus.parts.talents

local function ActiveSpec()
    local index = C_SpecializationInfo.GetSpecialization()
    return index and C_SpecializationInfo.GetSpecializationInfo(index)
end

local function Process()
    if UnitLevel('player') >= A.MUTATION_CUTOFF_LEVEL or A.cutoff then
        return A:Say('Level 90 cutoff: talent mutation disabled.')
    end
    if A.transaction and A.transaction.failed then A.transaction = nil end
    A:Queue(true)
    A:Say(A.state)
end

local function ResetBuilds()
    A:Clear()
    NexusTalentDB.builds = {}
    A.state = 'Every specialization now uses its shipped Wowhead build.'
    A:Say(A.state)
end

-- Export strings are case-sensitive, so args is used exactly as typed.
local function Build(args)
    if args:lower() == 'default' then
        local spec = ActiveSpec()
        if not spec then return A:Say('Waiting for specialization data.') end
        A:Clear()
        NexusTalentDB.builds[spec] = nil
        A:Say('Specialization ' .. spec .. ' now uses its shipped Wowhead build.')
        return A:Queue(true)
    end
    local s, err = A:Snapshot()
    if not s then return A:Say(err) end
    local target, why = A.Resolver.Decode(args, s.spec, C_Traits.GetLoadoutSerializationVersion(), C_Traits.GetTreeHash(s.tree), s.ids, s.nodes)
    if not target then return A:Say(why) end
    NexusTalentDB.builds[s.spec] = args
    A:Say('Build saved for ' .. s.spec .. '.')
    A:Queue(true)
end

local function Status()
    A:Say('enabled=' .. tostring(NexusTalentDB.enabled) .. ' level=' .. UnitLevel('player') .. ' pending=' .. tostring(A.transaction ~= nil or A.timer ~= nil))
    A:Say(A.state)
    local s, err = A:Snapshot()
    if not s then return A:Say(err) end
    A:Say('spec=' .. s.spec .. ' config=' .. s.config .. ' build=' .. (NexusTalentDB.builds[s.spec] and 'user override' or (A:GetBuild(s.spec) and 'default' or 'unresolved')))
    local saved = C_ClassTalents.GetLastSelectedSavedConfigID(s.spec)
    local info = saved and C_Traits.GetConfigInfo(saved)
    A:Say('saved loadout=' .. (info and info.name or 'none') .. ' (id=' .. tostring(saved)
        .. '), starter build=' .. tostring(C_ClassTalents.GetStarterBuildActive()))
    local default = A.defaults[s.spec]
    if not NexusTalentDB.builds[s.spec] and default and default.importString then
        A:Say((default.provider or 'Archon') .. ': ' .. (default.buildName or default.spec) .. ' (' .. default.retrievedAt .. ')')
    end
    for id, quantity in pairs(s.currencies) do A:Say('currency=' .. id .. ' unspent=' .. quantity) end
end

local function ListNodes(_, name)
    local s, err = A:Snapshot()
    if not s then return A:Say(err) end
    local target
    if name == 'target' then
        local why
        target, why = A:Resolve(s)
        if not target then return A:Say(why) end
    end
    local ids = {}
    for id in pairs(s.nodes) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local n, t = s.nodes[id], target and target[id]
        if (name == 'dump' and n.activeRank > 0) or t then
            local entry = t and t.entry or (n.activeEntry and n.activeEntry.entryID)
            A:Say(id .. ': ' .. A:NodeName(s.config, n, entry) .. ' (rank ' .. (t and t.rank or n.ranksPurchased) .. '/' .. n.maxRanks .. ', entry ' .. tostring(entry) .. ')')
        end
    end
end

local function Debug()
    NexusTalentDB.debug = not NexusTalentDB.debug
    A:Say('Debug: ' .. tostring(NexusTalentDB.debug))
end

A.ProcessNow, A.ShowStatus, A.ShowNodes = Process, Status, ListNodes

Nexus:RegisterModule({
    key = 'talents', title = 'Talents', object = A,
    get = function() return NexusTalentDB.enabled end,
    set = function(enabled) NexusTalentDB.enabled = enabled end,
    commands = {
        { 'status', Status, nil, 'Show the current build and what it is waiting for' },
        { 'target', ListNodes, nil, 'List the talents in the target build' },
        { 'process', Process, nil, 'Try to spend talent points now' },
        { 'build', Build, '<export string or default>', 'Set the build for this specialization' },
        { 'resetbuilds', ResetBuilds, nil, 'Use the shipped build for every specialization' },
        { 'dump', ListNodes, nil, 'List the talents you have now' },
        { 'debug', Debug, nil, 'Turn extra chat detail on or off' },
    },
})
