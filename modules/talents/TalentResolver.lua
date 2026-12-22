local _, A = (...), Nexus.parts.talents

A.Resolver = {}
local R = A.Resolver
local alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'

local function IsHeroSelectionNode(node)
    local nodeTypes = Enum and Enum.TraitNodeType
    return node and nodeTypes and node.type == nodeTypes.SubTreeSelection
end

-- Blizzard's bit stream is least-significant-bit first, including each base64 digit.
function R.Decode(text, spec, version, hash, ids, nodes)
    if type(text) ~= 'string' or #text > 8192 or text:find('[^A-Za-z0-9+/]') then
        return nil, 'Invalid import characters or length.'
    end
    local cursor = 0
    local function read(width)
        if cursor + width > #text * 6 then error('Truncated import string.') end
        local value = 0
        for bit = 0, width - 1 do
            local index = math.floor(cursor / 6) + 1
            local digit = alphabet:find(text:sub(index, index), 1, true) - 1
            value = value + (math.floor(digit / 2 ^ (cursor % 6)) % 2) * 2 ^ bit
            cursor = cursor + 1
        end
        return value
    end
    local ok, target, unresolved = pcall(function()
        if read(8) ~= version then error('Import serialization version mismatch.') end
        if read(16) ~= spec then error('Import specialization mismatch.') end
        local imported, empty = {}, true
        for i = 1, 16 do imported[i] = read(8); empty = empty and imported[i] == 0 end
        if not empty then
            for i = 1, 16 do if not hash or imported[i] ~= hash[i] then error('Import tree hash mismatch.') end end
        end
        local result, unresolved = {}, {}
        for _, id in ipairs(ids) do
            local n = nodes[id]
            if not n or not n.entryIDs or not n.maxRanks then error('Incomplete tree data.') end
            if read(1) == 1 then
                local rank, choice, entry = 0, false, n.entryIDs[1]
                if read(1) == 1 then
                    rank = read(1) == 1 and read(6) or n.maxRanks
                    choice = read(1) == 1
                    local choiceIndex
                    if choice then
                        choiceIndex = read(2)
                        entry = n.entryIDs[choiceIndex + 1]
                    end
                    -- Hero Talent selections can be present in a max-level export while
                    -- the character is below level 90. The client exposes those records
                    -- as zero-rank, entry-less placeholders until Hero Talents unlock.
                    if not n.entryIDs[1] or n.maxRanks < 1 then
                        unresolved[#unresolved + 1] = id
                    elseif rank < 1 or rank > n.maxRanks or not entry then
                        error(('Invalid target rank or entry: node=%s rank=%s max=%s totalMax=%s entry=%s entries=%s type=%s available=%s (bit=%s).')
                            :format(id, rank, n.maxRanks, tostring(n.totalMaxRanks), tostring(entry),
                                #n.entryIDs, tostring(n.type), tostring(n.isAvailable), cursor), 0)
                    else
                        result[id] = { rank = rank, entry = entry, choice = choice }
                    end
                elseif not n.entryIDs[1] then
                    unresolved[#unresolved + 1] = id
                end
                -- A granted rank is already supplied by the game and needs no purchase.
            end
        end
        if #text * 6 - cursor > 5 then error('Unexpected trailing import data.') end
        while cursor < #text * 6 do if read(1) ~= 0 then error('Invalid import padding.') end end
        return result, unresolved
    end)
    if not ok then return nil, tostring(target) end
    return target, nil, unresolved
end

-- Pure resolver: all eligibility and cost evidence is supplied by the client adapter.
function R.Next(target, nodes)
    local candidates, total = {}, 0
    for id, n in pairs(nodes) do
        local rank, t = n.ranksPurchased or 0, target[id]
        local heroSelection = IsHeroSelectionNode(n)
        total = total + rank
        if rank > 0 and (not t or (not heroSelection and (rank > t.rank or
            (t.choice and (not n.activeEntry or n.activeEntry.entryID ~= t.entry))))) then
            return nil, 'Target conflicts with purchased talents; reset manually or activate a clean loadout.', total
        end
    end
    for id, t in pairs(target) do
        local n = nodes[id]
        if not n then return nil, 'Incomplete tree data.', total end
        local heroSelection = IsHeroSelectionNode(n)
        local selectionNeeded = heroSelection and t.choice
            and (not n.activeEntry or n.activeEntry.entryID ~= t.entry)
        local rankNeeded = not heroSelection and (n.ranksPurchased or 0) < t.rank
        if (selectionNeeded or rankNeeded) and n.legal and n.affordable then
            candidates[#candidates + 1] = {
                id = id, target = t, node = n, heroSelection = heroSelection,
                heroNode = heroSelection or n.subTreeID ~= nil,
            }
        end
    end
    table.sort(candidates, function(a, b)
        -- The export/tree order is the client's class -> specialization order.
        -- Hero selections and Hero nodes are deliberately deferred until both
        -- ordinary trees have been processed.
        if a.heroNode ~= b.heroNode then return not a.heroNode end
        if a.heroNode and a.heroSelection ~= b.heroSelection then return a.heroSelection end
        if a.node.order and b.node.order and a.node.order ~= b.node.order then
            return a.node.order < b.node.order
        end
        local startedA, startedB = a.node.ranksPurchased > 0, b.node.ranksPurchased > 0
        if startedA ~= startedB then return startedA end
        if a.node.posY ~= b.node.posY then return a.node.posY < b.node.posY end
        if a.node.classCurrency ~= b.node.classCurrency then return a.node.classCurrency end
        return a.id < b.id
    end)
    return candidates[1], candidates[1] and 'Ready' or 'No legal target purchase with available currency.', total
end

function A:Snapshot()
    local index = C_SpecializationInfo.GetSpecialization()
    local spec = index and C_SpecializationInfo.GetSpecializationInfo(index)
    local config = C_ClassTalents.GetActiveConfigID()
    local info = config and C_Traits.GetConfigInfo(config)
    if not spec or not info or not info.treeIDs or #info.treeIDs == 0 then return nil, 'Waiting for specialization/config data.' end
    local tree = C_ClassTalents.GetTraitTreeForSpec(spec)
    if not tree then return nil, 'Waiting for talent tree.' end
    local s = { spec = spec, config = config, nodes = {}, currencies = {}, tree = tree }
    for _, treeID in ipairs(info.treeIDs) do
        local ids = C_Traits.GetTreeNodes(treeID)
        if not ids or #ids == 0 then return nil, 'Waiting for tree nodes.' end
        for _, id in ipairs(ids) do
            local node = C_Traits.GetNodeInfo(config, id)
            if not node then return nil, 'Waiting for node data.' end
            local copy = {}; for k, v in pairs(node) do copy[k] = v end
            s.nodes[id] = copy
        end
        for _, c in ipairs(C_Traits.GetTreeCurrencyInfo(config, treeID, false)) do s.currencies[c.traitCurrencyID] = c.quantity end
    end
    s.ids = C_Traits.GetTreeNodes(tree)
    if not s.ids or #s.ids == 0 then return nil, 'Waiting for serialization tree.' end
    for order, id in ipairs(s.ids) do
        if s.nodes[id] then s.nodes[id].order = order end
    end
    return s
end

function A:Resolve(s)
    local build = self:GetBuild(s.spec)
    if not build then return nil, 'No configured build for spec ' .. s.spec .. '.' end
    local target, err, unresolved = R.Decode(build, s.spec, C_Traits.GetLoadoutSerializationVersion(), C_Traits.GetTreeHash(s.tree), s.ids, s.nodes)
    if not target then return nil, err end
    s.unresolvedTarget = unresolved
    if NexusTalentDB.debug and unresolved and #unresolved > 0 then
        local ids = {}; for _, id in ipairs(unresolved) do ids[#ids + 1] = tostring(id) end
        A:Say('Deferred unavailable target nodes: ' .. table.concat(ids, ', ') .. '.')
    end
    for id, t in pairs(target) do
        local n = s.nodes[id]
        if IsHeroSelectionNode(n) then
            -- Hero spec activation is a free selection of a SubTreeSelection
            -- entry. It is not a rank purchase and has no node cost.
            local entry = C_Traits.GetEntryInfo(s.config, t.entry)
            n.legal = n.isAvailable and n.isVisible and entry and entry.isAvailable ~= false
            n.affordable, n.classCurrency = n.legal, false
        else
            n.legal = n.isAvailable and n.isVisible and C_Traits.CanPurchaseRank(s.config, id, t.entry)
            n.affordable, n.classCurrency = false, false
            local costs, hasCost, affordable = C_Traits.GetNodeCost(s.config, id), false, true
            for _, c in ipairs(costs) do
                if c.amount > 0 then
                    hasCost = true
                    affordable = affordable and (s.currencies[c.ID] or 0) >= c.amount
                    local flags = C_Traits.GetTraitCurrencyInfo(c.ID)
                    local classFlag = Enum.TraitCurrencyFlag.UseClassIcon
                    n.classCurrency = n.classCurrency or (flags and math.floor(flags / classFlag) % 2 == 1) or false
                end
            end
            n.affordable = hasCost and affordable
        end
    end
    return target
end

function A:NodeSpellID(config, node, entryID)
    local entry = entryID or (node.activeEntry and node.activeEntry.entryID) or node.entryIDs[1]
    local e = entry and C_Traits.GetEntryInfo(config, entry)
    local d = e and e.definitionID and C_Traits.GetDefinitionInfo(e.definitionID)
    return d and (d.overriddenSpellID or d.spellID)
end

function A:NodeName(config, node, entryID)
    local entry = entryID or (node.activeEntry and node.activeEntry.entryID) or node.entryIDs[1]
    local entryInfo = entry and C_Traits.GetEntryInfo(config, entry)
    if entryInfo and entryInfo.subTreeID and C_Traits.GetSubTreeInfo then
        local subTree = C_Traits.GetSubTreeInfo(config, entryInfo.subTreeID)
        if subTree and subTree.name then return subTree.name end
    end
    local spellID = self:NodeSpellID(config, node, entryID)
    local name = spellID and C_Spell.GetSpellName(spellID)
    return name or ('node ' .. node.ID)
end
