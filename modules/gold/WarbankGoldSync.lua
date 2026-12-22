-- Keeps your carried gold at a target by moving gold to or from the Warband bank.
local NX = Nexus
local f = CreateFrame("Frame")

NexusGoldDB = NexusGoldDB or {
  defaultDesiredGold = 0,
  ignoreListNames = "",
  overrideCharactersNameRealmTable = {},
  enabled = false,
}

local function NormalizeNameRealm(s)
  s = tostring(s or "")
  s = s:gsub("[ %']", "")
  s = s:lower()
  return s
end

local function CurrentCharacterNameRealm()
  local name = GetUnitName("player")
  local realm = GetRealmName()
  return NormalizeNameRealm(name .. "-" .. realm)
end

local function BuildIgnoreTable(ignoreListNames)
  local t = {}
  ignoreListNames = tostring(ignoreListNames or "")
  for name in string.gmatch(ignoreListNames, "([^,]+)") do
    t[NormalizeNameRealm(name)] = true
  end
  return t
end

local function GetOverrideDesiredGold(db, charNameRealm)
  local overrides = db.overrideCharactersNameRealmTable
  if type(overrides) ~= "table" then return nil end

  for _, entry in ipairs(overrides) do
    if type(entry) == "table" then
      local key = NormalizeNameRealm(entry.characterNameRealm)
      if key == charNameRealm then
        local g = tonumber(entry.desiredGold)
        if g and g >= 0 then return math.floor(g) end
      end
    end
  end

  return nil
end

local account = Enum.BankType.Account
local session
local lastResult = "No bank visit yet"

local function readable(value)
  if not issecretvalue or not issecretvalue(value) then return value end
end

local function Target()
  local db = NexusGoldDB
  local char = CurrentCharacterNameRealm()
  local override = GetOverrideDesiredGold(db, char)
  local gold = override or tonumber(db.defaultDesiredGold)
  if not gold or gold < 0 or gold > 10000000 then return nil, "invalid target" end
  if BuildIgnoreTable(db.ignoreListNames)[char] then return nil, "character ignored" end
  return math.floor(gold) * 10000, override and "character override" or "account default"
end

local function Status()
  local target, source = Target()
  local wallet = readable(GetMoney())
  NX:Print("Bank gold is %s, target %s (%s), carried %s.",
    NexusGoldDB.enabled and "on" or "off", target and (target / 10000 .. "g") or "unavailable",
    source, wallet and NX:FormatGoldCopper(wallet) or "unavailable")
  NX:Print("Last visit: " .. lastResult)
end

local function Finish(visit, result, notify)
  if visit ~= session or visit.done then return end
  visit.done = true
  lastResult = result
  if visit.sent then
    Nexus.goldPending = false
  end
  if notify then NX:Print("Bank gold: " .. result) end
end

local function Confirm(visit, timeout)
  if session ~= visit or visit.done or not visit.sent then return end
  local wallet = readable(GetMoney())
  local bank = readable(C_Bank.FetchDepositedMoney(account))
  if wallet == visit.target and bank == visit.expectedBank then
    Finish(visit, "Synced to " .. (visit.target / 10000) .. "g", true)
  elseif timeout then
    Finish(visit, "Transfer unconfirmed. Check both balances before reopening.", true)
  end
end

local function Attempt(visit)
  if session ~= visit or visit.done or visit.sent then return end
  if not NexusGoldDB.enabled then return Finish(visit, "Sync disabled") end
  local target, source = Target()
  if not target then return Finish(visit, source) end
  if target ~= visit.target then return Finish(visit, "Target changed. Reopen the bank to sync.") end
  local function waitFor(reason)
    lastResult = reason
    if visit.retries >= 120 then return Finish(visit, reason, true) end
    visit.retries = visit.retries + 1
    C_Timer.After(0.25, function() Attempt(visit) end)
  end

  if Nexus.BankBusy() then return waitFor("Waiting for other bank operations") end
  if InCombatLockdown() or CursorHasItem() then return waitFor("In combat or holding an item") end
  if not readable(C_Bank.CanViewBank(account)) then return waitFor("Warbank unavailable") end
  local wallet = readable(GetMoney())
  local bank = readable(C_Bank.FetchDepositedMoney(account))
  if not wallet or not bank then return waitFor("Waiting for balances") end
  local delta = target - wallet
  if delta == 0 then return Finish(visit, "Already at target") end
  if delta > 0 then
    if bank < delta then return waitFor("Insufficient Warbank funds for target") end
    if not readable(C_Bank.CanWithdrawMoney(account)) then return waitFor("Withdrawal unavailable") end
  elseif not readable(C_Bank.CanDepositMoney(account)) then
    return waitFor("Deposit unavailable")
  end

  -- Retry readiness only. Never resubmit an unconfirmed money transfer.
  visit.sent, visit.expectedBank = true, bank - delta
  Nexus.goldPending = true
  lastResult = "Waiting for transfer confirmation"
  C_Timer.After(4, function() Confirm(visit, true) end)
  if delta > 0 then C_Bank.WithdrawMoney(account, delta)
  else C_Bank.DepositMoney(account, -delta) end
end

local EVENTS = { "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYER_MONEY", "ACCOUNT_MONEY" }
f:SetScript("OnEvent", function(_, event)
  if event == "BANKFRAME_OPENED" then
    if session then return end
    local visit = {retries = 0, target = Target()}
    session = visit
    -- Let item deposits start and the bank APIs become available first.
    C_Timer.After(0, function() Attempt(visit) end)
  elseif event == "BANKFRAME_CLOSED" then
    if session then Finish(session, session.sent and "Closed before confirmation" or "Closed before sync") end
    session = nil
    if not NexusGoldDB.enabled then f:UnregisterAllEvents() end
  elseif session and session.sent and not session.done then
    Confirm(session)
  end
end)

local function RemoveOverrideByNameRealm(db, nameRealm)
  if type(db.overrideCharactersNameRealmTable) ~= "table" then
    db.overrideCharactersNameRealmTable = {}
    return false
  end

  local target = NormalizeNameRealm(nameRealm)
  local removed = false

  for i = #db.overrideCharactersNameRealmTable, 1, -1 do
    local entry = db.overrideCharactersNameRealmTable[i]
    if type(entry) == "table" then
      local key = NormalizeNameRealm(entry.characterNameRealm)
      if key == target then
        table.remove(db.overrideCharactersNameRealmTable, i)
        removed = true
      end
    end
  end

  return removed
end

local function ListOverrides()
  local overrides = NexusGoldDB.overrideCharactersNameRealmTable
  if type(overrides) ~= "table" or #overrides == 0 then return NX:Print("No character has its own target.") end
  for _, entry in ipairs(overrides) do
    NX:Print("%s: %d gold", tostring(entry.characterNameRealm or "unknown"), tonumber(entry.desiredGold) or 0)
  end
end

local function SetTarget(args)
  local gold = tonumber(args)
  if not gold or gold < 0 or gold > 10000000 then return NX:Print("Use /nx gold set <gold>, from 0 to 10000000.") end
  NexusGoldDB.defaultDesiredGold = math.floor(gold)
  NX:Print("The gold target is now %d.", NexusGoldDB.defaultDesiredGold)
  Settings.NotifyUpdate("NexusGoldTarget")
end

local function SetIgnored(args)
  NexusGoldDB.ignoreListNames = args
  NX:Print(args == "" and "No characters are ignored." or "Ignored characters: " .. args)
end

local function AddOverride(args)
  local nameRealm, gold = args:match("^(%S+)%s+(%d+)$")
  gold = tonumber(gold)
  if not nameRealm or not gold or gold > 10000000 then return NX:Print("Use /nx gold add <Name-Realm> <gold>.") end
  RemoveOverrideByNameRealm(NexusGoldDB, nameRealm)
  table.insert(NexusGoldDB.overrideCharactersNameRealmTable, {characterNameRealm = nameRealm, desiredGold = gold})
  NX:Print("%s now has a target of %d gold.", nameRealm, gold)
end

local function RemoveOverride(args)
  if not args:match("^%S+$") then return NX:Print("Use /nx gold remove <Name-Realm>.") end
  local removed = RemoveOverrideByNameRealm(NexusGoldDB, args)
  NX:Print(removed and "%s now uses the shared target." or "%s has no target of its own.", args)
end

local Gold = {}
NX.Gold = Gold

function Gold:Enable()
  for _, event in ipairs(EVENTS) do f:RegisterEvent(event) end
end

function Gold:Disable()
  -- A transfer already sent still has to be confirmed, so keep listening until the bank closes.
  if not session then f:UnregisterAllEvents() end
end

NX:RegisterModule({
  key = "gold", title = "Bank gold", object = Gold,
  get = function() return NexusGoldDB.enabled end,
  set = function(enabled) NexusGoldDB.enabled = enabled end,
  commands = {
    { "status", Status, nil, "Show the target and the last result" },
    { "set", SetTarget, "<gold>", "Gold to carry on each character" },
    { "ignore", SetIgnored, "<Name-Realm, Name-Realm>", "Characters to leave alone. Leave it empty to clear" },
    { "add", AddOverride, "<Name-Realm> <gold>", "Give one character its own target" },
    { "remove", RemoveOverride, "<Name-Realm>", "Return a character to the shared target" },
    { "list", ListOverrides, nil, "List characters with their own target" },
  },
})
