local NX = Nexus

NX.AutoWithdrawTreatise = NX.AutoWithdrawTreatise or {}
do
    local M = NX.AutoWithdrawTreatise
    local frame
    Nexus.withdrawing = false

    local WITHDRAW_STEP_DELAY = 0.5
    local ACCOUNT_BANK_TYPE = Enum.BankType.Account

    local MIDNIGHT_TREATISE_BY_PROFESSION = {
        [171] = { itemID = 245755, questID = 95127, midnightSkillLineID = 2906, midnightSpellID = 471003 }, -- Alchemy
        [164] = { itemID = 245763, questID = 95128, midnightSkillLineID = 2907, midnightSpellID = 471004 }, -- Blacksmithing
        [333] = { itemID = 245759, questID = 95129, midnightSkillLineID = 2909, midnightSpellID = 471006 }, -- Enchanting
        [202] = { itemID = 245809, questID = 95138, midnightSkillLineID = 2910, midnightSpellID = 471007 }, -- Engineering
        [182] = { itemID = 245761, questID = 95130, midnightSkillLineID = 2912, midnightSpellID = 471009 }, -- Herbalism
        [773] = { itemID = 245757, questID = 95131, midnightSkillLineID = 2913, midnightSpellID = 471010 }, -- Inscription
        [755] = { itemID = 245760, questID = 95133, midnightSkillLineID = 2914, midnightSpellID = 471011 }, -- Jewelcrafting
        [165] = { itemID = 245758, questID = 95134, midnightSkillLineID = 2915, midnightSpellID = 471012 }, -- Leatherworking
        [186] = { itemID = 245762, questID = 95135, midnightSkillLineID = 2916, midnightSpellID = 471013 }, -- Mining
        [393] = { itemID = 245828, questID = 95136, midnightSkillLineID = 2917, midnightSpellID = 471014 }, -- Skinning
        [197] = { itemID = 245756, questID = 95137, midnightSkillLineID = 2918, midnightSpellID = 471015 }, -- Tailoring
    }

    function M:IsEnabled()
        return NX:IsModuleEnabled("treatises")
    end

    local function GetKnownProfessionTradeSkillLines()
        local known = {}
        for _, skillLineID in pairs(C_TradeSkillUI.GetAllProfessionTradeSkillLines() or {}) do
            known[skillLineID] = true
        end
        return known
    end

    local function GetKnownPrimaryProfessionInfoBySkillLine()
        local infoBySkillLine = {}
        local first, second = GetProfessions()
        for _, index in pairs({ first, second }) do
            local _, _, skillLevel, maxSkillLevel, _, _, skillLineID = GetProfessionInfo(index)
            if skillLineID then
                infoBySkillLine[skillLineID] = { skillLevel = skillLevel or 0, maxSkillLevel = maxSkillLevel or 0 }
            end
        end
        return infoBySkillLine
    end

    local function HasRequiredMidnightSkill(baseSkillLineID, treatiseData, knownSkillLines, infoBySkillLine, primaryInfoBySkillLine)
        local midnightSkillLineID = treatiseData and treatiseData.midnightSkillLineID
        local midnightSpellID = treatiseData and treatiseData.midnightSpellID
        if not midnightSkillLineID then
            return false
        end

        local hasMidnightSkillLine = knownSkillLines[midnightSkillLineID] == true
        local isMidnightLearnedBySpell = C_SpellBook.IsSpellKnown(midnightSpellID)
        local hasMidnightLearned = isMidnightLearnedBySpell or hasMidnightSkillLine
        local primaryProfessionInfo = primaryInfoBySkillLine[baseSkillLineID]

        if not hasMidnightLearned then
            return false
        end

        if not primaryProfessionInfo and not hasMidnightSkillLine then
            return false
        end

        local skillLevel

        if hasMidnightSkillLine then
            local professionInfo = infoBySkillLine[midnightSkillLineID]
            if professionInfo == nil then
                professionInfo = C_TradeSkillUI.GetProfessionInfoBySkillLineID(midnightSkillLineID) or false
                infoBySkillLine[midnightSkillLineID] = professionInfo
            end

            if professionInfo ~= false then
                skillLevel = professionInfo.skillLevel
            end
        end

        -- Match MKPT behavior: use GetProfessionInfo for live character skill values, then fallback to C_TradeSkillUI.
        if primaryProfessionInfo then
            if (primaryProfessionInfo.skillLevel or 0) > 0 then
                skillLevel = primaryProfessionInfo.skillLevel
            end
        end

        skillLevel = skillLevel or 0
        if skillLevel < 25 then
            return false
        end

        return true
    end

    local function FindEmptyBagSlot(reservedSlots)
        for bag = 0, 4 do
            local freeSlots = C_Container.GetContainerFreeSlots(bag)
            if type(freeSlots) == "table" and #freeSlots > 0 then
                for _, slot in ipairs(freeSlots) do
                    local key = bag .. "_" .. slot
                    if not reservedSlots or not reservedSlots[key] then
                        if reservedSlots then
                            reservedSlots[key] = true
                        end
                        return bag, slot
                    end
                end
            end
        end

        return nil, nil
    end

    local function ScanWarbankSlotsByItem(bankTabs, wantedItems)
        local slotsByItem = {}

        for _, bagID in ipairs(bankTabs) do
            local numSlots = C_Container.GetContainerNumSlots(bagID) or 0
            for slot = 1, numSlots do
                local info = C_Container.GetContainerItemInfo(bagID, slot)
                if info and info.itemID and wantedItems[info.itemID] then
                    local slots = slotsByItem[info.itemID]
                    if not slots then
                        slots = {}
                        slotsByItem[info.itemID] = slots
                    end

                    table.insert(slots, {
                        bagID = bagID,
                        slot = slot,
                        stackCount = info.stackCount or 1,
                    })
                end
            end
        end

        return slotsByItem
    end

    local function BuildTreatiseQueue(bankTabs)
        local queue = {}

        local knownSkillLines = GetKnownProfessionTradeSkillLines()
        local primaryInfoBySkillLine = GetKnownPrimaryProfessionInfoBySkillLine()
        if not next(knownSkillLines) and not next(primaryInfoBySkillLine) then
            return queue
        end

        local infoBySkillLine = {}
        local wantedItems = {}

        for baseSkillLineID, data in pairs(MIDNIGHT_TREATISE_BY_PROFESSION) do
            local hasPrimaryProfession = primaryInfoBySkillLine[baseSkillLineID] ~= nil
            local hasMidnightSkillLine = knownSkillLines[data.midnightSkillLineID] == true
            local hasMidnightLearned = hasMidnightSkillLine or C_SpellBook.IsSpellKnown(data.midnightSpellID)

            if hasPrimaryProfession or hasMidnightLearned then
                local hasRequiredSkill = HasRequiredMidnightSkill(baseSkillLineID, data, knownSkillLines, infoBySkillLine, primaryInfoBySkillLine)

                if hasRequiredSkill and not C_QuestLog.IsQuestFlaggedCompleted(data.questID) then
                    if C_Item.GetItemCount(data.itemID, false) < 1 then
                        wantedItems[data.itemID] = true
                    end
                end
            end
        end

        if not next(wantedItems) then
            return queue
        end

        local slotsByItem = ScanWarbankSlotsByItem(bankTabs, wantedItems)
        for itemID in pairs(wantedItems) do
            local slots = slotsByItem[itemID]

            if slots and #slots > 0 then
                local slotData = slots[1]
                table.insert(queue, {
                    bagID = slotData.bagID,
                    slot = slotData.slot,
                    amount = 1,
                    itemID = itemID,
                })
            end
        end

        return queue
    end

    function M:ProcessWithdrawal(retry)
        if Nexus.withdrawing then
            return
        end

        if not self:IsEnabled() then return end
        if Nexus.BankBusy() then
            Nexus.WhenBankReady(function() M:ProcessWithdrawal(retry) end)
            return
        end

        retry = retry or 0

        if not C_Bank.CanViewBank(ACCOUNT_BANK_TYPE) then
            if retry < 6 then
                C_Timer.After(0.5, function()
                    M:ProcessWithdrawal(retry + 1)
                end)
            end
            return
        end

        local bankTabs = C_Bank.FetchPurchasedBankTabIDs(ACCOUNT_BANK_TYPE)
        if not bankTabs or #bankTabs == 0 then
            return
        end

        local queue = BuildTreatiseQueue(bankTabs)
        if #queue == 0 then
            return
        end

        Nexus.withdrawing = true
        local reservedSlots = {}

        local function canContinue()
            return M:IsEnabled() and not InCombatLockdown() and BankFrame and BankFrame:IsShown()
                and not (MerchantFrame and MerchantFrame:IsShown()) and C_Bank.CanViewBank(ACCOUNT_BANK_TYPE)
        end
        local function ProcessQueue()
            if not canContinue() or CursorHasItem() then
                Nexus.withdrawing = false
                return
            end

            if #queue == 0 then
                Nexus.withdrawing = false
                return
            end

            local task = table.remove(queue, 1)
            local info = C_Container.GetContainerItemInfo(task.bagID, task.slot)

            if info and info.isLocked then
                task.retries = (task.retries or 0) + 1
                if task.retries > 20 then Nexus.withdrawing = false return end
                table.insert(queue, 1, task)
                C_Timer.After(0.1, ProcessQueue)
                return
            end

            if info and info.itemID == task.itemID then
                if task.amount >= info.stackCount then
                    C_Container.UseContainerItem(task.bagID, task.slot)
                    C_Timer.After(WITHDRAW_STEP_DELAY, ProcessQueue)
                    return
                end

                ClearCursor()
                C_Container.SplitContainerItem(task.bagID, task.slot, task.amount)

                local attempts = 0
                local function CheckCursor()
                    if not canContinue() then Nexus.withdrawing = false return end
                    local cursorType, cursorID = GetCursorInfo()
                    if cursorType == "item" and cursorID ~= task.itemID then Nexus.withdrawing = false return end
                    if cursorType == "item" then
                        local emptyBag, emptySlot = FindEmptyBagSlot(reservedSlots)
                        if emptyBag and emptySlot then
                            C_Container.PickupContainerItem(emptyBag, emptySlot)
                        else
                            PutItemInBackpack()
                        end

                        C_Timer.After(WITHDRAW_STEP_DELAY, ProcessQueue)
                    elseif attempts < 20 then
                        attempts = attempts + 1
                        C_Timer.After(0.05, CheckCursor)
                    else
                        ClearCursor()
                        C_Timer.After(WITHDRAW_STEP_DELAY, ProcessQueue)
                    end
                end

                CheckCursor()
                return
            end

            C_Timer.After(WITHDRAW_STEP_DELAY, ProcessQueue)
        end

        ProcessQueue()
    end

    function M:Enable(byUser)
        if not frame then
            frame = CreateFrame("Frame")
            frame:SetScript("OnEvent", function()
                C_Timer.After(0.5, function() M:ProcessWithdrawal(0) end)
            end)
        end
        frame:RegisterEvent("BANKFRAME_OPENED")
        if byUser and BankFrame and BankFrame:IsShown() then
            C_Timer.After(0.1, function() M:ProcessWithdrawal(0) end)
        end
    end

    function M:Disable()
        frame:UnregisterAllEvents()
    end

    NX:RegisterModule({
        key = "treatises", title = "Withdraw treatises",
        option = "professions.autoWithdrawTreatise.enabled", object = M,
    })
end
