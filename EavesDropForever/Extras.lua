-- After-fight breakdown extras. Reads C_DamageMeter after combat, when
-- session data is readable. Off by default. LIVE / EXACT / FINAL marks
-- whether the totals are still in combat, readable, or saved.
local _, ns = ...
local secret = ns.Secret

local last = { badge = "FINAL", avoidable = nil, interrupts = nil, dispels = nil, deadly = {}, overkill = {} }

local function meterReady()
  return C_DamageMeter and Enum and Enum.DamageMeterType and Enum.DamageMeterSessionType
end

local function readKind(kind)
  if not meterReady() then return nil, true end
  local guid = UnitGUID and UnitGUID("player")
  if secret(guid) then guid = nil end
  local ok, data = pcall(C_DamageMeter.GetCombatSessionSourceFromType,
    Enum.DamageMeterSessionType.Current, Enum.DamageMeterType[kind], guid)
  if not ok or data == nil then return nil, true end
  if secret(data) then return nil, true end
  if type(data) ~= "table" then return nil, true end
  if secret(data.totalAmount) then return nil, true end
  return data, false
end

function ns.FightBadge(live, saved)
  if live then return "LIVE" end
  if saved then return "FINAL" end
  return "EXACT"
end

function ns.CollectFightExtras()
  if not ns.On("fightExtras") then return last end
  local live = false
  if InCombatLockdown then
    local ok, v = pcall(InCombatLockdown)
    if ok and v then live = true end
  end
  last.badge = ns.FightBadge(live, false)
  if live then
    last.avoidable, last.interrupts, last.dispels = nil, nil, nil
    last.hidden = true
    return last
  end
  last.hidden = false
  local avoid = readKind("AvoidableDamageTaken")
  local interrupts = readKind("Interrupts")
  local dispels = readKind("Dispels")
  last.avoidable = avoid and avoid.totalAmount or 0
  last.interrupts = interrupts and interrupts.totalAmount or 0
  last.dispels = dispels and dispels.totalAmount or 0
  last.deadly, last.overkill = {}, {}
  local dmg = readKind("DamageDone")
  if dmg and type(dmg.combatSpells) == "table" and not secret(dmg.combatSpells) then
    for i = 1, #dmg.combatSpells do
      local sp = dmg.combatSpells[i]
      if sp and not secret(sp) and not secret(sp.spellID) then
        if sp.isDeadly and not secret(sp.isDeadly) then
          last.deadly[#last.deadly + 1] = sp.spellID
        end
        if sp.overkillAmount and not secret(sp.overkillAmount) then
          last.overkill[sp.spellID] = sp.overkillAmount
        end
      end
    end
  end
  last.badge = "EXACT"
  return last
end

function ns.FightExtras()
  return last
end

function ns.MarkFightFinal()
  if last.badge ~= "LIVE" then last.badge = "FINAL" end
end

function ns.FightExtrasText(fight)
  if not ns.On("fightExtras") then return "" end
  local x = (fight and fight.extras) or last
  local bits = { x.badge or "EXACT" }
  if x.hidden then
    bits[#bits + 1] = "Breakdown hidden during combat."
    return table.concat(bits, "  ")
  end
  bits[#bits + 1] = "Avoidable " .. tostring(x.avoidable or 0)
  bits[#bits + 1] = "Interrupts " .. tostring(x.interrupts or 0)
  bits[#bits + 1] = "Dispels " .. tostring(x.dispels or 0)
  if x.deadly and #x.deadly > 0 then
    local names = {}
    for i = 1, #x.deadly do
      names[#names + 1] = (ns.SpellName and ns.SpellName(x.deadly[i])) or ("Spell " .. tostring(x.deadly[i]))
    end
    bits[#bits + 1] = "Deadly " .. table.concat(names, ", ")
  end
  if x.overkill then
    for id, amount in pairs(x.overkill) do
      if not secret(amount) then
        bits[#bits + 1] = ((ns.SpellName and ns.SpellName(id)) or "Spell") .. " overkill " .. tostring(amount)
      end
    end
  end
  return table.concat(bits, "  ")
end

function ns.StoreFightExtras(fight)
  if not fight or not ns.On("fightExtras") then return end
  ns.CollectFightExtras()
  fight.extras = {
    badge = "FINAL",
    avoidable = last.avoidable,
    interrupts = last.interrupts,
    dispels = last.dispels,
    deadly = last.deadly,
    overkill = last.overkill,
    hidden = last.hidden,
  }
end

local bus = CreateFrame("Frame")
local watching = false

function ns.SyncExtras()
  local on = ns.On("fightExtras")
  if on and not watching then
    pcall(bus.RegisterEvent, bus, "PLAYER_REGEN_ENABLED")
    pcall(bus.RegisterEvent, bus, "PLAYER_REGEN_DISABLED")
    watching = true
  elseif (not on) and watching then
    pcall(bus.UnregisterEvent, bus, "PLAYER_REGEN_ENABLED")
    pcall(bus.UnregisterEvent, bus, "PLAYER_REGEN_DISABLED")
    watching = false
  end
end

bus:SetScript("OnEvent", function(_, event)
  if not ns.On("fightExtras") then return end
  if event == "PLAYER_REGEN_DISABLED" then
    last.badge = "LIVE"
    last.hidden = true
  elseif event == "PLAYER_REGEN_ENABLED" then
    ns.CollectFightExtras()
    if C_Timer and C_Timer.After then
      C_Timer.After(1, function()
        if ns.On("fightExtras") then ns.CollectFightExtras() end
      end)
    end
  end
end)

function ns.ExtrasWatching()
  return watching
end

ns.Listen("ED_LOGIN", ns.SyncExtras)
ns.Listen("ED_PROFILE", ns.SyncExtras)
