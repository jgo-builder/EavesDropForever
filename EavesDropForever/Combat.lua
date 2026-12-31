-- Live combat rows. Same sources as v0.7:
--   UNIT_COMBAT          amount, school, crit/miss flag, victim unit
--   COMBAT_LOG_MESSAGE   colour only, used to tell swing/shot/spell/tick/heal apart
--   UNIT_SPELLCAST_SUCCEEDED  player casts and enemy casts aimed at the player
local _, ns = ...
local Logic = ns.Logic
local secret = ns.Secret

local MELEE = "Interface\\Icons\\INV_Sword_04"
local SHOT = "Interface\\Icons\\INV_Weapon_Bow_07"
local HEAL = "Interface\\Icons\\Spell_Holy_FlashHeal"
local SKULL = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01"

local WINDOW = 0.25
local lines, pending, seenLine = {}, {}, false
local lineHead, pendHead = 1, 1
local enemyCast
local fight = { start = nil, din = 0, dout = 0, hin = 0, hout = 0, plain = true }
local highs = {}

ns.Fight = fight
ns.SeenLogLine = function() return seenLine end

local function filtering()
  return seenLine and ns.On("filter")
end

local present

local function prune()
  local now = GetTime()
  while lineHead <= #lines do
    local line = lines[lineHead]
    if line and now - line.time <= WINDOW then break end
    lines[lineHead] = nil
    lineHead = lineHead + 1
  end
  if lineHead > #lines then lines, lineHead = {}, 1 end
  while pendHead <= #pending do
    local entry = pending[pendHead]
    if entry and now - entry.time <= WINDOW then break end
    if entry then
      if ns.NoteOtherHit then ns.NoteOtherHit() end
      if (ns.Profile().othersHits or "hidden") == "grey" then
        entry.others = true
        present(entry)
      end
    end
    pending[pendHead] = nil
    pendHead = pendHead + 1
  end
  if pendHead > #pending then pending, pendHead = {}, 1 end
end

local function fits(entry, kind)
  if not kind then return true end
  return (entry.key == "heal") == (kind == "heal" or kind == "hot")
end

local function overrideColor(map, key)
  if type(map) ~= "table" or key == nil then return nil end
  local c = map[key] or map[tostring(key)]
  if type(c) == "table" and c[1] and c[2] and c[3] then return c[1], c[2], c[3] end
  return nil
end

local function rowColorKey(entry)
  if entry.colorKey then return entry.colorKey end
  if entry.miss then return "miss" end
  if entry.key == "heal" then
    return entry.side == "left" and "heal" or "outheal"
  end
  if entry.side == "left" then
    if entry.key and entry.key ~= 1 then return "spell" end
    return "incoming"
  end
  if entry.side == "right" then
    if entry.kind == "direct" or entry.kind == "tick" or (entry.key and entry.key ~= 1) then
      return "outspell"
    end
    return "outgoing"
  end
  return "misc"
end

local function colorFor(entry)
  local p = ns.Profile()
  local key = rowColorKey(entry)
  entry.colorKey = key
  local r, g, b = overrideColor(p.colorOverrides, key)
  if r then return r, g, b end
  if entry.key == "heal" then return 0.25, 1, 0.35 end
  if entry.side == "left" then return 1, 0.28, 0.28 end
  if p.schoolColors and entry.key and Logic.SCHOOL[entry.key] then
    local sr, sg, sb = overrideColor(p.schoolOverrides, entry.key)
    if sr then return sr, sg, sb end
    local c = Logic.SCHOOL[entry.key]
    return c.r, c.g, c.b
  end
  return 1, 0.92, 0.55
end

local function noteHigh(entry)
  if not ns.On("highHits") then return end
  if secret(entry.amount) then return end
  local n = tonumber(entry.amount)
  if not n or n <= 0 then return end
  local key = (entry.side or "") .. ":" .. tostring(entry.name or entry.key or entry.kind or "hit")
  if not highs[key] or n > highs[key] then
    if highs[key] then entry.high = true end
    highs[key] = n
  end
end

local function addFight(entry)
  if not fight.start then return end
  if secret(entry.amount) then
    fight.plain = false
    return
  end
  local n = tonumber(entry.amount)
  if not n then return end
  if entry.key == "heal" then
    if entry.side == "left" then fight.hin = fight.hin + n else fight.hout = fight.hout + n end
  elseif entry.side == "left" then
    fight.din = fight.din + n
  else
    fight.dout = fight.dout + n
  end
end

local function notePeriod(entry)
  if not ns.On("periodPanel") then return end
  if entry.side == "right" and entry.kind ~= "swing" and entry.kind ~= "shot" and entry.kind ~= "shield" then
    if not entry.spellId then ns.MatchHit(entry) end
  end
end

local function presentBlocked(entry, p)
  if entry.side == "left" and not p.incoming and entry.key ~= "heal" then return true end
  if entry.side == "right" and not p.outgoing and entry.key ~= "heal" then return true end
  if entry.others and (p.othersHits or "hidden") == "hidden" then return true end
  if entry.key == "heal" and not p.heals then return true end
  if entry.miss and not p.misses and entry.kind ~= "kill" then return true end
  if entry.pet and not p.pet then return true end
  local min = entry.key == "heal" and p.minHeal or p.minDamage
  if entry.amount ~= nil and Logic.BelowMin(entry.amount, min) then return true end
  local bl = ns.Blacklist or Logic.ParseBlacklist(p.blacklistText)
  if Logic.Blacklisted(bl, entry.name, entry.spellId) then return true end
  return false
end

local dressHit, attachPartial, fillCombatFlags, fillMiss

present = function(entry)
  local p = ns.Profile()
  notePeriod(entry)
  if presentBlocked(entry, p) then return end
  if entry.crit and not p.crits then entry.crit = false end

  -- Name the hit before the fight record stores it. Forever's meter does not
  -- provide hits, crits, or a maximum, so the saved lines are the source.
  if ns.On("segmentSave") and entry.side == "right" and not entry.spellId then
    if entry.kind ~= "swing" and entry.kind ~= "shot" and entry.kind ~= "shield" then
      ns.MatchHit(entry)
    end
  end

  -- Death recording uses the real side. Flip only changes which column is drawn.
  if ns.DeathRecord then ns.DeathRecord(entry) end
  if ns.PeriodNoteTick then ns.PeriodNoteTick(entry) end
  if ns.SegmentNote then ns.SegmentNote(entry) end
  if p.flip and (entry.side == "left" or entry.side == "right") then
    entry.side = entry.side == "left" and "right" or "left"
  end

  dressHit(entry, p)
  ns.Push(entry)
end

dressHit = function(entry, p)
  entry.r, entry.g, entry.b = colorFor(entry)
  if entry.others then entry.r, entry.g, entry.b = 0.55, 0.55, 0.55 end
  if entry.side == "right" and p.spellIcons then
    if entry.kind == "swing" then
      entry.icon = MELEE
    elseif entry.kind == "shot" then
      entry.icon = SHOT
    elseif entry.kind ~= "shield" and not entry.spellId then
      ns.MatchHit(entry)
    end
  end
  if not entry.icon then
    entry.icon = entry.key == "heal" and HEAL or (Logic.SCHOOL_ICON[entry.key] or MELEE)
  end
  noteHigh(entry)
  if ns.NoteRecord then ns.NoteRecord(entry) end
  addFight(entry)
  attachPartial(entry)
  if ns.AttachLogLine then ns.AttachLogLine(entry) end
  if entry.unsure and ns.On("markUnsure") then
    entry.suffix = (entry.suffix or "") .. " ?"
  end
  if entry.partialNote then
    entry.suffix = (entry.suffix or "") .. " " .. entry.partialNote
  end
  if entry.crit and ns.PlayCue then ns.PlayCue("crit") end
end

attachPartial = function(entry)
  if not (ns.pendingPartial and entry.side == "left" and not entry.miss) then return end
  if GetTime() - (ns.pendingPartial.at or 0) > 0.5 then return end
  local part = ns.pendingPartial
  if secret(part.amount) then
    entry.partialAmount = part.amount
    entry.partialWord = part.word
  elseif tonumber(part.amount) then
    entry.partialNote = "(" .. tostring(math.floor(tonumber(part.amount))) .. " " .. part.word .. ")"
  end
  ns.pendingPartial = nil
end

local function showOutgoing(entry)
  if not filtering() then return present(entry) end
  prune()
  for i = lineHead, #lines do
    local line = lines[i]
    if line and fits(entry, line.kind) then
      lines[i] = nil
      entry.kind = line.kind
      return present(entry)
    end
  end
  entry.time = GetTime()
  pending[#pending + 1] = entry
end

local function victimName()
  if not ns.On("killVictim") then return nil end
  if not UnitExists or not UnitExists("target") then return nil end
  local dead = UnitIsDead and UnitIsDead("target")
  if secret(dead) then return nil end
  if dead == false then return nil end
  local name = UnitName and UnitName("target")
  if name ~= nil and not secret(name) and type(name) == "string" and name ~= "" then
    return name
  end
  return nil
end

local function onLine(kind)
  if kind == "kill" then
    if ns.On("kills") then
      local victim = victimName()
      local word = "Kill!"
      if victim then word = "†" .. victim .. "†" end
      ns.Push({
        side = "right", icon = SKULL, word = word, kind = "kill",
        r = 1, g = 0.82, b = 0, name = "Killing blow", who = victim,
      })
      if ns.PlayCue then ns.PlayCue("kill") end
      if ns.FarmNoteKill then ns.FarmNoteKill() end
    end
    return
  end
  seenLine = true
  prune()
  for i = pendHead, #pending do
    local entry = pending[i]
    if entry and fits(entry, kind) then
      pending[i] = nil
      entry.kind = kind
      return present(entry)
    end
  end
  lines[#lines + 1] = { time = GetTime(), kind = kind }
end

local MISS = {
  MISS = true, DODGE = true, PARRY = true, BLOCK = true, RESIST = true,
  ABSORB = true, IMMUNE = true, DEFLECT = true, EVADE = true, REFLECT = true,
  INTERRUPT = true,
}

local function combatUnitOk(unit, action)
  if secret(unit) or type(unit) ~= "string" then return false end
  local plate = unit:match("^nameplate%d+$") ~= nil
  local pet = unit == "pet"
  local group = unit:match("^party%d$") or unit:match("^raid%d+$")
  if unit ~= "player" and unit ~= "target" and not (plate or pet or group) then return false end
  if group then
    if not filtering() or secret(action) or action ~= "HEAL" then return false end
    if (unit:match("^party") ~= nil) == IsInRaid() then return false end
    for _, other in ipairs({ "player", "target" }) do
      local same = UnitIsUnit(unit, other)
      if secret(same) or same then return false end
    end
  end
  if plate then
    local same = UnitIsUnit(unit, "target")
    if secret(same) or same then return false end
  end
  if unit == "target" then
    local same = UnitIsUnit("target", "player")
    if not secret(same) and same then return false end
  end
  return true
end

local function plateOk(unit, heal)
  if heal then return false end
  if filtering() then return true end
  local onMe = UnitIsUnit(unit .. "target", "player")
  if secret(onMe) or not onMe then return false end
  return true
end

local function onCombat(unit, action, flag, amount, school)
  if not combatUnitOk(unit, action) then return end
  local plate = unit:match("^nameplate%d+$") ~= nil
  local pet = unit == "pet"
  local out = not (unit == "player" or pet)
  if secret(action) then action = "WOUND" end
  local heal = action == "HEAL"
  if out then
    local enemy = UnitCanAttack("player", unit)
    if not secret(enemy) and enemy == heal then return end
  end
  if plate and not plateOk(unit, heal) then return end

  local e = {
    side = out and "right" or "left",
    amount = amount,
    hitTime = GetTime(),
    time = GetTime(),
    pet = pet or nil,
    school = (not secret(school) and school) or nil,
  }
  if heal then e.key = "heal" elseif not secret(school) then e.key = school end
  fillCombatFlags(e, unit, pet, flag)
  if not fillMiss(e, action, flag, amount, heal) then return end
  if not out and not heal and e.key and e.key ~= 1 and enemyCast
      and GetTime() - enemyCast.time <= 1.5 then
    e.icon, e.name, e.spellId = enemyCast.icon, enemyCast.name, enemyCast.id
    enemyCast = nil
  end
  if out then showOutgoing(e) else present(e) end
end

fillCombatFlags = function(e, unit, pet, flag)
  local who = UnitName(unit)
  if secret(who) or who then e.who = who end
  if pet then e.who = "Your pet" end
  if secret(flag) then return end
  if flag == "CRITICAL" then e.crit = true end
  if flag == "CRUSHING" or flag == "GLANCING" then e.flag = flag end
  if not ns.On("partialAmounts") then return end
  if flag == "BLOCK" then e.partialWord = "blocked" end
  if flag == "RESIST" then e.partialWord = "resisted" end
  if flag == "ABSORB" then e.partialWord = "absorbed" end
end

fillMiss = function(e, action, flag, amount, heal)
  if action ~= "WOUND" and not heal then
    e.word = (_G and _G[action]) or action
    e.miss = MISS[action] or true
    e.amount = nil
    return true
  end
  if secret(amount) or amount ~= 0 then return true end
  if secret(flag) or flag == "" or flag == nil then return false end
  e.word = (_G and _G[flag]) or flag
  e.miss = true
  e.amount = nil
  return true
end

local function meterSummary()
  if not ns.On("summary") then return end
  if not (C_DamageMeter and Enum and Enum.DamageMeterType and Enum.DamageMeterSessionType) then
    return
  end
  local session = Enum.DamageMeterSessionType.Current
  local guid = UnitGUID and UnitGUID("player")
  for _, which in ipairs({ { "DamageDone", "damage" }, { "HealingDone", "healing" } }) do
    local ok, data = pcall(C_DamageMeter.GetCombatSessionSourceFromType,
      session, Enum.DamageMeterType[which[1]], guid)
    if ok and data and not secret(data) and data.combatSpells and data.combatSpells[1] then
      ns.Push({ side = "mid", word = "- top " .. which[2] .. " -" })
      local spells = data.combatSpells
      for i = 1, math.min(5, #spells) do
        local spell = spells[i]
        if not secret(spell) and spell then
          ns.Push({
            side = "right",
            icon = ns.SpellIcon(spell.spellID),
            amount = spell.totalAmount,
            name = ns.SpellName(spell.spellID),
            spellId = spell.spellID,
            r = 1, g = 0.82, b = 0,
          })
        end
      end
    end
  end
end

local function fightSummary()
  if not ns.On("summary") or not fight.start then return end
  local elapsed = math.max(1, GetTime() - fight.start)
  local summary = { ("-- end, %ds --"):format(elapsed) }
  ns.Push({ side = "mid", word = summary[1], summary = true, fight = fight, elapsed = elapsed })
  if fight.plain then
    local dps = fight.dout / elapsed
    local hps = fight.hout / elapsed
    summary[2] = ("out %s  in %s"):format(
      Logic.Abbreviate(fight.dout, "short") or "0",
      Logic.Abbreviate(fight.din, "short") or "0")
    summary[3] = ("dps %s  hps %s"):format(
      Logic.Abbreviate(dps, "short") or "0",
      Logic.Abbreviate(hps, "short") or "0")
    ns.Push({ side = "mid", word = summary[2], summary = true, fight = fight, elapsed = elapsed })
    ns.Push({ side = "mid", word = summary[3], summary = true, fight = fight, elapsed = elapsed })
  else
    summary[2] = "totals hidden this fight"
    ns.Push({ side = "mid", word = summary[2], summary = true, fight = fight, elapsed = elapsed, hidden = true })
  end
  if ns.On("lastFight") then ns.lastFight = summary end
  ns.lastFightElapsed = elapsed
  ns.lastFightDamage = fight.dout
  ns.lastFightPlain = fight.plain
  if C_Timer and C_Timer.After then
    C_Timer.After(1, meterSummary)
  else
    meterSummary()
  end
end

function ns.PrintLastFight()
  if not ns.On("lastFight") then
    ns.Print("last fight recall is off.")
    return
  end
  local summary = ns.lastFight
  if not summary or #summary == 0 then
    ns.Print("no fight summary yet.")
    return
  end
  for i = 1, #summary do ns.Print(summary[i]) end
end

local frame = CreateFrame("Frame")
local registered = {}

local function setEvent(event, on)
  if on and not registered[event] then
    pcall(frame.RegisterEvent, frame, event)
    registered[event] = true
  elseif (not on) and registered[event] then
    pcall(frame.UnregisterEvent, frame, event)
    registered[event] = nil
  end
end

function ns.SyncCombatEvents()
  local combat = ns.On("incoming") or ns.On("outgoing") or ns.On("heals") or ns.On("deathRecap")
  setEvent("UNIT_COMBAT", combat)
  setEvent("COMBAT_LOG_MESSAGE", (combat and (ns.On("filter") or ns.On("colors") or ns.On("kills")))
    or (ns.HoverWhoOn and ns.HoverWhoOn()) or ns.On("dispelNotices") or ns.On("breakCC") or ns.On("markUnsure"))
  setEvent("PLAYER_REGEN_DISABLED", ns.On("combat") or ns.On("summary") or combat)
  setEvent("PLAYER_REGEN_ENABLED", ns.On("combat") or ns.On("summary"))
  if combat then
    pcall(frame.RegisterEvent, frame, "UNIT_SPELLCAST_SUCCEEDED")
    registered.UNIT_SPELLCAST_SUCCEEDED = true
  elseif registered.UNIT_SPELLCAST_SUCCEEDED then
    pcall(frame.UnregisterEvent, frame, "UNIT_SPELLCAST_SUCCEEDED")
    registered.UNIT_SPELLCAST_SUCCEEDED = nil
  end
end

local function onCast(unit, spellID)
  if secret(unit) then return end
  if unit == "player" then
    if not secret(spellID) then
      ns.lastPlayerCast = spellID
      ns.lastPlayerCastAt = GetTime()
      ns.MatchCast(spellID)
      if ns.UpkeepCast then ns.UpkeepCast(spellID) end
    end
    return
  end
  if unit ~= "target" and not (type(unit) == "string" and unit:match("^nameplate%d+$")) then return end
  local hostile = UnitCanAttack("player", unit)
  if not secret(hostile) and not hostile then return end
  local onMe = UnitIsUnit(unit .. "target", "player")
  if not secret(onMe) and not onMe then return end
  enemyCast = { icon = ns.SpellIcon(spellID), name = ns.SpellName(spellID), id = spellID, time = GetTime() }
end

local function onRegen(enabled)
  if not enabled then
    ns.KeepLogLines()
    fight.start, fight.din, fight.dout, fight.hin, fight.hout, fight.plain =
      GetTime(), 0, 0, 0, 0, true
    if ns.On("combat") then ns.Push({ side = "mid", word = "+++Combat+++" }) end
    if ns.PlayCue then ns.PlayCue("combat") end
    return
  end
  if ns.On("summary") then
    fightSummary()
  elseif ns.On("combat") and fight.start then
    ns.Push({ side = "mid", word = ("---Combat--- %ds"):format(GetTime() - fight.start) })
  end
  if ns.PlayCue then ns.PlayCue("combat") end
  if ns.On("pauseFadeCombat") and ns.ResetFadeClock then ns.ResetFadeClock() end
  fight.start = nil
end

frame:SetScript("OnEvent", function(_, event, ...)
  if not ns.db then return end
  if event == "UNIT_COMBAT" then
    onCombat(...)
  elseif event == "COMBAT_LOG_MESSAGE" then
    local _, r, g, b, order = ...
    local oldest = Enum and Enum.CombatLogMessageOrder and Enum.CombatLogMessageOrder.Oldest
    if oldest == nil or secret(order) or order ~= oldest then
      onLine(Logic.KindOfColor(r, g, b))
    end
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    local unit, _, spellID = ...
    onCast(unit, spellID)
  elseif event == "PLAYER_REGEN_DISABLED" then
    onRegen(false)
  elseif event == "PLAYER_REGEN_ENABLED" then
    onRegen(true)
  end
end)

ns.Listen("ED_LOGIN", function()
  ns.Blacklist = Logic.ParseBlacklist(ns.Profile().blacklistText)
  ns.SyncCombatEvents()
  ns.KeepLogLines()
end)
ns.Listen("ED_PROFILE", function()
  ns.Blacklist = Logic.ParseBlacklist(ns.Profile().blacklistText)
  ns.SyncCombatEvents()
  if ns.Refresh then ns.Refresh() end
end)

function ns.CombatTest()
  present({
    side = "left", icon = MELEE, amount = 42, key = 1, hitTime = GetTime(), time = GetTime(),
    who = "Training Dummy",
  })
  present({
    side = "right", icon = Logic.SCHOOL_ICON[4], amount = 118, key = 4, crit = true,
    kind = "direct", hitTime = GetTime(), time = GetTime(), name = "Fireball",
  })
end
