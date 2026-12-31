-- Combat segments. Saves each fight, reviews it, and replays timed lines.
-- The combat log is not read. Secret values are drawn and never stored,
-- summed, compared, or used as keys. Off by default.
-- Hits, crits, average, and maximum come from the addon's own recorded
-- UNIT_COMBAT and combat-text lines. The Forever meter supplies totals.
local _, ns = ...
local Logic = ns.Logic
local secret = ns.Secret

local SETTLE = 2.5
local METER_WAIT = 1.0
local MIN_INSTANCE = 6
local SESSION_CAP = 20
local SAVE_CAP = 8
local WIPE_CAP = 4
local LINE_CAP = 240
local COMBINED_MIN = 5
local HOLD_BOSS = 8
local UNKNOWN = "unknown"
local HIDDEN = "hidden"

local current = nil
local session = {}
local combined = nil
local watching = false
local settleAt = nil
local shortTold = false
local holdUntil = 0
local heldId = nil
local pinnedId = nil
local viewing = "current"
local reviewPage = "summary"
local openSpell = nil
local reviewBuilds = 0
local replay = {
  fight = nil, playing = false, speed = 1, at = 0, index = 1,
  dmg = 0, heal = 0, hits = 0, incomplete = false, ticker = nil,
  maxHit = 0, seeking = false,
}
local bus = CreateFrame("Frame")
local menu, review, replayWin

local SPEEDS = { 0.5, 1, 2, 4 }

local function themePack()
  local t, name
  if ns.ThemeColors then t, name = ns.ThemeColors() end
  t = t or { bg = { 0.07, 0.07, 0.08, 0.96 }, panel = { 0.12, 0.12, 0.13, 1 }, accent = { 0.78, 0.78, 0.8 }, text = { 0.92, 0.92, 0.93 } }
  t.panel = t.panel or t.bg
  t.kill = { 0.35, 0.85, 0.42 }
  t.wipe = { 0.95, 0.38, 0.32 }
  t.ordinary = t.text
  t.current = t.accent
  t.bar = t.accent
  t.hover = { math.min(1, t.accent[1] + 0.12), math.min(1, t.accent[2] + 0.12), math.min(1, t.accent[3] + 0.12) }
  t.press = { t.accent[1] * 0.7, t.accent[2] * 0.7, t.accent[3] * 0.7 }
  return t, name or "graphite"
end

local function theme()
  local t = themePack()
  return t
end

local function plainNumber(v)
  if v == nil or secret(v) then return nil end
  return tonumber(v)
end

local function plainString(v)
  if v == nil or secret(v) or type(v) ~= "string" then return nil end
  return v
end

local function inCombat()
  if InCombatLockdown then
    local ok, v = pcall(InCombatLockdown)
    if ok and v then return true end
  end
  if UnitAffectingCombat then
    local v = UnitAffectingCombat("player")
    if not secret(v) then return v and true or false end
  end
  return false
end

local function instanceKind()
  if not GetInstanceInfo then return "none", nil, nil end
  local name, kind, diff = GetInstanceInfo()
  if secret(name) then name = nil end
  if secret(kind) then kind = nil end
  if secret(diff) then diff = nil end
  return kind or "none", name, diff
end

local function isDummy()
  if not UnitExists or not UnitExists("target") then return false end
  local name = UnitName and UnitName("target")
  if secret(name) or type(name) ~= "string" then return false end
  return string.lower(name):find("dummy", 1, true) ~= nil
end

local function mythicRun()
  if C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive then
    local ok, v = pcall(C_ChallengeMode.IsChallengeModeActive)
    if ok and not secret(v) and v then return true end
  end
  return false
end

local function newFight(kind)
  local now = GetTime()
  local inst, place, diff = instanceKind()
  return {
    id = tostring(now) .. "-" .. tostring(#session + 1),
    start = now,
    stop = nil,
    kind = kind or "world",
    instance = inst,
    place = place,
    diff = diff,
    boss = false,
    encounter = nil,
    result = nil,
    mythic = mythicRun(),
    dummy = isDummy(),
    lines = {},
    lineCount = 0,
    trimmed = false,
    gaps = {},
    damage = 0,
    heal = 0,
    taken = 0,
    plain = true,
    hidden = false,
    filled = false,
    spells = {},
    targets = {},
    takenSpells = {},
    healSpells = {},
    name = nil,
    attempt = nil,
  }
end

local function placeholder(v)
  if v == nil then return nil end
  if secret(v) then return false end
  return v
end

local function noteSchool(entry)
  if entry.school ~= nil and not secret(entry.school) then return entry.school end
  if entry.key ~= nil and not secret(entry.key) and type(entry.key) == "number" then return entry.key end
  return nil
end

function ns.SegmentNote(entry)
  if not ns.On("segmentSave") then return end
  if not current or not entry then return end
  local line = {
    t = GetTime() - (current.start or GetTime()),
    side = entry.side,
    kind = entry.kind,
    crit = entry.crit and true or false,
    heal = entry.key == "heal",
    school = noteSchool(entry),
    spellId = (entry.spellId ~= nil and not secret(entry.spellId)) and entry.spellId or nil,
    icon = (entry.icon ~= nil and not secret(entry.icon)) and entry.icon or nil,
  }
  local amount = placeholder(entry.amount)
  if amount == false then
    line.hidden = true
    current.plain = false
  else
    line.amount = amount
    local n = plainNumber(amount)
    if n then
      if line.heal then current.heal = current.heal + n
      elseif entry.side == "left" then current.taken = current.taken + n
      else current.damage = current.damage + n end
    end
  end
  local name = placeholder(entry.name)
  if name == false then line.nameHidden = true else line.name = name end
  local who = placeholder(entry.who)
  if who == false then line.whoHidden = true else line.who = who end
  current.lineCount = current.lineCount + 1
  if current.lineCount > LINE_CAP then
    table.remove(current.lines, 1)
    current.trimmed = true
  end
  current.lines[#current.lines + 1] = line
end

function ns.SegmentEarlier()
  return current and current.gaps and #current.gaps > 0
end

local function readMeter()
  if not (C_DamageMeter and Enum and Enum.DamageMeterType and Enum.DamageMeterSessionType) then
    return nil, true
  end
  local guid = UnitGUID and UnitGUID("player")
  if secret(guid) then guid = nil end
  local sessionType = Enum.DamageMeterSessionType.Current
  local function source(kind)
    local ok, data = pcall(C_DamageMeter.GetCombatSessionSourceFromType,
      sessionType, Enum.DamageMeterType[kind], guid)
    if not ok or data == nil then return nil, true end
    if secret(data) then return nil, true end
    if type(data) ~= "table" then return nil, true end
    if secret(data.totalAmount) then return nil, true end
    return data, false
  end
  local dmg, dHide = source("DamageDone")
  local heal, hHide = source("HealingDone")
  local taken = source("DamageTaken")
  if dHide and hHide then return nil, true end
  local out = {
    damage = dmg and plainNumber(dmg.totalAmount) or 0,
    heal = heal and plainNumber(heal.totalAmount) or 0,
    taken = taken and plainNumber(taken.totalAmount) or 0,
    spells = {},
    healSpells = {},
    takenSpells = {},
  }
  local function takeSpells(data, dest)
    if not data or type(data.combatSpells) ~= "table" or secret(data.combatSpells) then return end
    for i = 1, #data.combatSpells do
      local sp = data.combatSpells[i]
      if type(sp) == "table" and not secret(sp) and sp.spellID and not secret(sp.spellID) then
        local total = plainNumber(sp.totalAmount)
        if total then
          dest[sp.spellID] = {
            id = sp.spellID,
            name = ns.SpellName(sp.spellID) or tostring(sp.spellID),
            total = total,
            icon = ns.SpellIcon and ns.SpellIcon(sp.spellID) or nil,
          }
        end
      end
    end
  end
  takeSpells(dmg, out.spells)
  takeSpells(heal, out.healSpells)
  takeSpells(taken, out.takenSpells)
  return out, false
end

local function healLabel(line)
  if line.name and line.name ~= "" and line.name ~= "Heal" then return line.name end
  if line.who and not line.whoHidden and line.who ~= "" then return line.who end
  return "Unknown heal"
end

local function spellKey(line)
  if line.spellId then return line.spellId end
  if line.nameHidden then return "Hidden" end
  if line.heal then return healLabel(line) end
  if line.name then return line.name end
  return "Hit"
end

local function blankSpell(key, line)
  return {
    id = line and line.spellId or (type(key) == "number" and key or nil),
    name = (line and line.name) or (type(key) == "string" and key) or "Spell",
    icon = line and line.icon or nil,
    school = line and line.school or nil,
    hits = 0,
    crits = 0,
    total = 0,
    max = nil,
    avg = nil,
    hidden = false,
    hitsKnown = true,
    targets = {},
  }
end

local function addLineToSpell(slot, line)
  slot.hits = (slot.hits or 0) + 1
  if line.crit then slot.crits = (slot.crits or 0) + 1 end
  if line.icon and not slot.icon then slot.icon = line.icon end
  if line.school and not slot.school then slot.school = line.school end
  if line.spellId and not slot.id then slot.id = line.spellId end
  if line.name and not slot.name then slot.name = line.name end
  if line.hidden or line.amount == nil then
    slot.hidden = true
  else
    local n = plainNumber(line.amount)
    if n then
      slot.total = (slot.total or 0) + n
      if slot.max == nil or n > slot.max then slot.max = n end
    else
      slot.hidden = true
    end
  end
  if line.who and not line.whoHidden then
    local found
    for i = 1, #slot.targets do
      if slot.targets[i].name == line.who then found = slot.targets[i] break end
    end
    if not found then
      found = { name = line.who, amount = 0 }
      slot.targets[#slot.targets + 1] = found
    end
    local n = plainNumber(line.amount)
    if n then found.amount = (found.amount or 0) + n end
  end
end

local function finishSpell(slot)
  if slot.hits and slot.hits > 0 and not slot.hidden and slot.total then
    slot.avg = slot.total / slot.hits
  elseif slot.hitsKnown == false then
    slot.avg = nil
  end
  if slot.id and not slot.icon and ns.SpellIcon then slot.icon = ns.SpellIcon(slot.id) end
  if slot.id and (not slot.name or slot.name == "Spell") and ns.SpellName then
    slot.name = ns.SpellName(slot.id) or slot.name
  end
end

local function fillFromLines(fight)
  local damage, taken, heal = {}, {}, {}
  local targets = {}
  local hits = 0
  for i = 1, #(fight.lines or {}) do
    local line = fight.lines[i]
    hits = hits + 1
    local key = spellKey(line)
    local dest
    if line.heal then dest = heal
    elseif line.side == "left" then dest = taken
    else dest = damage end
    local slot = dest[key] or blankSpell(key, line)
    addLineToSpell(slot, line)
    dest[key] = slot
    if line.who and not line.whoHidden and not line.heal and line.side ~= "left" then
      local n = plainNumber(line.amount) or 0
      targets[line.who] = (targets[line.who] or 0) + n
    end
  end
  for _, bag in pairs({ damage, taken, heal }) do
    for _, slot in pairs(bag) do finishSpell(slot) end
  end
  fight.hitCount = hits
  fight.lineSpells = damage
  fight.lineTaken = taken
  fight.lineHeal = heal
  if not fight.filled then
    fight.spells = damage
    fight.takenSpells = taken
    fight.healSpells = heal
    fight.targets = targets
  end
  return damage, taken, heal, targets
end

local function mergeMeterSpells(meterBag, lineBag)
  local out = {}
  local seen = {}
  for key, line in pairs(lineBag or {}) do
    local row = {
      id = line.id, name = line.name, icon = line.icon, school = line.school,
      hits = line.hits, crits = line.crits, max = line.max, avg = line.avg,
      total = line.total, hidden = line.hidden, hitsKnown = true,
      targets = line.targets or {},
    }
    local meter = line.id and meterBag and meterBag[line.id]
    if meter and meter.total then row.total = meter.total end
    if meter then seen[line.id] = true end
    out[key] = row
    finishSpell(row)
  end
  -- A meter row that only has a total can still take hit stats from a
  -- recorded spell whose readable total matches, when that match is unique.
  for id, meter in pairs(meterBag or {}) do
    if not seen[id] then
      local matchKey, matchN = nil, 0
      for key, row in pairs(out) do
        if row.hitsKnown ~= false and row.total and meter.total and row.total == meter.total
            and (not row.id or row.id == id) then
          matchN = matchN + 1
          matchKey = key
        end
      end
      if matchN == 1 and matchKey then
        local row = out[matchKey]
        row.id = id
        row.name = meter.name or row.name
        row.icon = meter.icon or row.icon
        row.total = meter.total
        seen[id] = true
        finishSpell(row)
      else
        out[id] = {
          id = id,
          name = meter.name,
          icon = meter.icon,
          total = meter.total,
          hits = nil,
          crits = nil,
          max = nil,
          avg = nil,
          hitsKnown = false,
          targets = {},
        }
      end
    end
  end
  return out
end

local function nameFight(fight)
  if fight.boss and fight.encounter then
    local tag = fight.result == "kill" and "Kill" or (fight.result == "wipe" and "Wipe" or "Boss")
    local extra = ""
    if fight.attempt and fight.result == "wipe" then extra = " #" .. tostring(fight.attempt) end
    fight.name = fight.encounter .. "  " .. tag .. extra
    return
  end
  if fight.kind == "arena" then
    fight.name = (fight.place or "Arena") .. "  Arena"
    return
  end
  if fight.kind == "battleground" then
    fight.name = (fight.place or "Battleground")
    return
  end
  if fight.dummy then
    fight.name = "Dummy fight"
    return
  end
  if fight.instance == "party" or fight.instance == "raid" then
    fight.name = "Ordinary fight"
    return
  end
  local best, bestAmt = nil, -1
  for who, amt in pairs(fight.targets or {}) do
    if type(who) == "string" and type(amt) == "number" and amt > bestAmt then
      best, bestAmt = who, amt
    end
  end
  fight.name = best or ("Fight " .. tostring(#session + 1))
end

local function durationOf(fight)
  if not fight then return 0 end
  if fight.combined then return fight.duration or 0 end
  local stop = fight.stop or GetTime()
  return math.max(0, stop - (fight.start or stop))
end

local function wipeCount(encounter, diff)
  local n = 0
  for i = 1, #session do
    local f = session[i]
    if f.boss and f.encounter == encounter and f.result == "wipe" and f.diff == diff then
      n = n + 1
    end
  end
  return n
end

local function dropWeakerWipe(encounter, diff)
  if ns.On("segmentKeepBestWipe") then
    local weakIdx, weakProg = nil, nil
    for i = 1, #session do
      local f = session[i]
      if f.boss and f.encounter == encounter and f.result == "wipe" and f.diff == diff then
        local prog = plainNumber(f.progress)
        if prog == nil then prog = 0 end
        if weakProg == nil or prog < weakProg or (prog == weakProg and (not weakIdx or i < weakIdx)) then
          weakProg, weakIdx = prog, i
        end
      end
    end
    if weakIdx then table.remove(session, weakIdx) end
    return
  end
  for i = 1, #session do
    local f = session[i]
    if f.boss and f.encounter == encounter and f.result == "wipe" and f.diff == diff then
      table.remove(session, i)
      return
    end
  end
end

local function cullOrdinary()
  if not ns.On("segmentCullOrdinary") then return end
  local later = 0
  for i = #session, 1, -1 do
    local f = session[i]
    local ordinary = (f.instance == "party" or f.instance == "raid") and not f.boss and not f.mythic
    if ns.On("segmentCullWorld") and f.kind == "world" and not f.boss then ordinary = true end
    if ordinary then
      later = later + 1
      if later > 2 then table.remove(session, i) end
    end
  end
end

local function rebuildCombined()
  local mixAll = ns.On("segmentMixAll")
  local sum = {
    damage = 0, heal = 0, taken = 0, duration = 0, fights = 0, leftOut = 0,
    spells = {}, healSpells = {}, takenSpells = {}, targets = {},
    hidden = false, plain = true, name = "Combined total", combined = true,
  }
  for i = 1, #session do
    local f = session[i]
    local dur = durationOf(f)
    local include = false
    if mixAll then include = true
    elseif f.instance == "party" and f.boss and ns.On("segmentMixDungeonBoss") then include = true
    elseif f.instance == "party" and not f.boss and ns.On("segmentMixDungeonTrash") then include = true
    elseif f.instance == "raid" and f.boss and ns.On("segmentMixRaidBoss") then include = true
    elseif f.instance == "raid" and not f.boss and ns.On("segmentMixRaidTrash") then include = true
    end
    if include then
      if dur < COMBINED_MIN or f.hidden or not f.filled then
        sum.leftOut = sum.leftOut + 1
      else
        sum.fights = sum.fights + 1
        sum.damage = sum.damage + (f.damage or 0)
        sum.heal = sum.heal + (f.heal or 0)
        sum.taken = sum.taken + (f.taken or 0)
        sum.duration = sum.duration + dur
        local function merge(dst, src)
          for id, sp in pairs(src or {}) do
            local row = dst[id] or {
              name = sp.name, id = sp.id, icon = sp.icon, school = sp.school,
              hits = 0, crits = 0, total = 0, max = nil, hitsKnown = sp.hitsKnown ~= false, targets = {},
            }
            if sp.hitsKnown == false or sp.hits == nil then
              row.hitsKnown = false
              row.hits, row.crits, row.max, row.avg = nil, nil, nil, nil
            elseif row.hitsKnown ~= false then
              row.hits = (row.hits or 0) + (sp.hits or 0)
              row.crits = (row.crits or 0) + (sp.crits or 0)
              if sp.max and (row.max == nil or sp.max > row.max) then row.max = sp.max end
            end
            row.total = (row.total or 0) + (sp.total or 0)
            dst[id] = row
            finishSpell(row)
          end
        end
        merge(sum.spells, f.spells)
        merge(sum.healSpells, f.healSpells)
        merge(sum.takenSpells, f.takenSpells)
      end
    end
  end
  combined = sum
end

local function persist()
  if not ns.db then return end
  local ordered = {}
  for i = #session, 1, -1 do ordered[#ordered + 1] = session[i] end
  local saved = {}
  for i = 1, #ordered do
    if #saved < SAVE_CAP then saved[#saved + 1] = ordered[i] end
  end
  if #saved == SAVE_CAP then
    local hasBossSaved, droppedBoss = false, nil
    for i = 1, #saved do if saved[i].boss then hasBossSaved = true end end
    if not hasBossSaved then
      for i = 1, #ordered do
        if ordered[i].boss then droppedBoss = ordered[i] break end
      end
      if droppedBoss then saved[SAVE_CAP] = droppedBoss end
    end
  end
  local out = {}
  for i = 1, #saved do
    local f = saved[i]
    out[i] = {
      id = f.id, start = f.start, stop = f.stop, kind = f.kind, instance = f.instance,
      place = f.place, boss = f.boss, encounter = f.encounter, result = f.result,
      mythic = f.mythic, dummy = f.dummy, lines = f.lines, trimmed = f.trimmed,
      gaps = f.gaps, damage = f.damage, heal = f.heal, taken = f.taken,
      plain = f.plain, hidden = f.hidden, filled = f.filled, spells = f.spells,
      targets = f.targets, takenSpells = f.takenSpells, healSpells = f.healSpells,
      name = f.name, attempt = f.attempt, progress = f.progress, diff = f.diff,
    }
  end
  ns.db.segments = out
  ns.db.segmentCombined = combined
end

local function loadSaved()
  session = {}
  if not ns.db then return end
  local raw = ns.db.segments
  if raw == nil then
    rebuildCombined()
    return
  end
  if type(raw) ~= "table" then
    ns.db.segments = {}
    ns.Print("saved fights were reset.")
    rebuildCombined()
    return
  end
  for i = 1, #raw do
    if type(raw[i]) == "table" then session[#session + 1] = raw[i] end
  end
  while #session > SAVE_CAP do table.remove(session, 1) end
  combined = ns.db.segmentCombined
  rebuildCombined()
end

local function holdActive()
  return ns.On("segmentHoldBoss") and heldId and GetTime() < holdUntil
end

local function finishSave(fight)
  fight.stop = fight.stop or GetTime()
  local lineDmg, lineTaken, lineHeal, lineTargets = fillFromLines(fight)
  local meter, hidden = readMeter()
  if meter and not hidden then
    fight.damage = meter.damage or fight.damage
    fight.heal = meter.heal or fight.heal
    fight.taken = meter.taken or fight.taken
    fight.spells = mergeMeterSpells(meter.spells, lineDmg)
    fight.healSpells = mergeMeterSpells(meter.healSpells, lineHeal)
    fight.takenSpells = mergeMeterSpells(meter.takenSpells, lineTaken)
    fight.targets = lineTargets
    fight.filled = true
    fight.hidden = false
    fight.plain = fight.plain ~= false
  else
    fight.spells = lineDmg
    fight.takenSpells = lineTaken
    fight.healSpells = lineHeal
    fight.targets = lineTargets
    fight.filled = false
    fight.hidden = true
    fight.plain = false
  end
  if ns.StoreFightExtras then ns.StoreFightExtras(fight) end
  nameFight(fight)
  local dur = durationOf(fight)
  local inst = fight.instance
  local first = #session == 0
  if (inst == "party" or inst == "raid") and dur < MIN_INSTANCE and not fight.boss and not first then
    if not shortTold then
      ns.Print("a short fight was ignored.")
      shortTold = true
    end
    current = nil
    return
  end
  session[#session + 1] = fight
  while #session > SESSION_CAP do table.remove(session, 1) end
  if fight.boss and fight.result == "wipe" then
    fight.attempt = wipeCount(fight.encounter, fight.diff)
    nameFight(fight)
    if wipeCount(fight.encounter, fight.diff) > WIPE_CAP then
      dropWeakerWipe(fight.encounter, fight.diff)
    end
  end
  cullOrdinary()
  rebuildCombined()
  persist()
  if fight.boss and ns.On("segmentHoldBoss") then
    holdUntil = GetTime() + HOLD_BOSS
    heldId = fight.id
    viewing = fight.id
    pinnedId = fight.id
  end
  current = nil
  if ns.SegmentMenuRefresh then ns.SegmentMenuRefresh() end
  if review and review:IsShown() then ns.SegmentReviewPaint() end
end

local function openFight(kind)
  if not ns.On("segmentSave") then return end
  if current then return end
  current = newFight(kind)
  if holdActive() then
    viewing = heldId
    pinnedId = heldId
  else
    viewing = (pinnedId == nil) and "current" or viewing
  end
  if ns.ReplayPauseForFight then ns.ReplayPauseForFight() end
  if ns.SegmentMenuRefresh then ns.SegmentMenuRefresh() end
end

local function closeFight()
  if not current then return end
  if ns.On("fightExtras") and ns.CollectFightExtras then
    ns.CollectFightExtras()
    if ns.MarkFightFinal then ns.MarkFightFinal() end
  end
  current.stop = GetTime()
  local fight = current
  if C_Timer and C_Timer.After then
    C_Timer.After(METER_WAIT, function()
      finishSave(fight)
    end)
  else
    finishSave(fight)
  end
end

local function onRegenDisabled()
  if not ns.On("segmentSave") then return end
  if current and settleAt then
    current.gaps[#current.gaps + 1] = { at = GetTime() - current.start }
    settleAt = nil
    current.stop = nil
    return
  end
  openFight("world")
end

local function onRegenEnabled()
  if not current then return end
  settleAt = GetTime()
  if C_Timer and C_Timer.After then
    C_Timer.After(SETTLE, function()
      if settleAt and current and not inCombat() then
        settleAt = nil
        closeFight()
      end
    end)
  else
    settleAt = nil
    closeFight()
  end
end

-- UI helpers --------------------------------------------------------------

local function paintChrome(frame)
  local t = theme()
  if frame.SetBackdrop then
    frame:SetBackdrop({
      bgFile = "Interface\\Buttons\\WHITE8X8",
      edgeFile = "Interface\\Buttons\\WHITE8X8",
      edgeSize = 1,
    })
    frame:SetBackdropColor(t.bg[1], t.bg[2], t.bg[3], 0.96)
    frame:SetBackdropBorderColor(t.accent[1], t.accent[2], t.accent[3], 0.95)
  end
  if frame.title then
    frame.title:SetTextColor(t.accent[1], t.accent[2], t.accent[3])
  end
  frame.themeBg = { t.bg[1], t.bg[2], t.bg[3], 0.96 }
end

local function skinButton(b, label)
  local t = theme()
  if b.SetNormalTexture then b:SetNormalTexture("Interface\\Buttons\\WHITE8X8") end
  if b.SetHighlightTexture then b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8") end
  if b.SetPushedTexture then b:SetPushedTexture("Interface\\Buttons\\WHITE8X8") end
  if not b.bg then
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints(b)
  end
  if b.bg.SetColorTexture then
    b.bg:SetColorTexture(t.panel[1], t.panel[2], t.panel[3], 1)
  end
  if not b.text then
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER")
  end
  if label then b.text:SetText(label) end
  b.text:SetTextColor(t.text[1], t.text[2], t.text[3])
  b:SetScript("OnEnter", function(self)
    self.hover = true
    if self.bg and self.bg.SetColorTexture then
      self.bg:SetColorTexture(t.hover[1], t.hover[2], t.hover[3], 0.35)
    end
    if self.tip then
      if GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.tip)
        GameTooltip:Show()
      end
    end
  end)
  b:SetScript("OnLeave", function(self)
    self.hover = false
    if self.bg and self.bg.SetColorTexture then
      self.bg:SetColorTexture(t.panel[1], t.panel[2], t.panel[3], 1)
    end
    if GameTooltip then GameTooltip:Hide() end
  end)
  b:SetScript("OnMouseDown", function(self)
    self.pressed = true
    if self.bg and self.bg.SetColorTexture then
      self.bg:SetColorTexture(t.press[1], t.press[2], t.press[3], 0.8)
    end
  end)
  b:SetScript("OnMouseUp", function(self)
    self.pressed = false
  end)
  return b
end

local function makeBar(parent, w, h)
  local bar = CreateFrame("StatusBar", nil, parent)
  bar:SetSize(w, h)
  if ns.TrackBar then ns.TrackBar(bar) elseif bar.SetStatusBarTexture then bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8") end
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(0)
  bar.bg = bar:CreateTexture(nil, "BACKGROUND")
  bar.bg:SetAllPoints(bar)
  if bar.bg.SetColorTexture then bar.bg:SetColorTexture(0.05, 0.05, 0.06, 0.8) end
  return bar
end

local function setBar(bar, value, maxv, hidden)
  if not bar then return end
  if hidden then
    bar:Hide()
    return
  end
  bar:Show()
  local t = theme()
  bar:SetMinMaxValues(0, math.max(maxv or 1, 0.0001))
  bar:SetValue(math.max(0, value or 0))
  if bar.SetStatusBarColor then
    bar:SetStatusBarColor(t.bar[1], t.bar[2], t.bar[3], 0.85)
  end
end

local function shownAmount(v, hidden)
  if hidden or v == nil then return HIDDEN end
  if secret(v) then return nil end
  return Logic.Abbreviate(v, "short") or tostring(v)
end

local function knownOrUnknown(v, hidden)
  if hidden then return HIDDEN end
  if v == nil then return UNKNOWN end
  return tostring(v)
end

local function schoolColor(school)
  if school and Logic.SCHOOL and Logic.SCHOOL[school] then
    local c = Logic.SCHOOL[school]
    return c.r, c.g, c.b
  end
  local t = theme()
  return t.text[1], t.text[2], t.text[3]
end

local function fightById(id)
  if id == "current" then return current, true end
  if id == "combined" then return combined, false end
  for i = 1, #session do
    if session[i].id == id then return session[i], false end
  end
  return nil, false
end

function ns.ReviewFight()
  if not review or not review:IsShown() then return nil end
  return fightById(viewing)
end

local function resultWord(fight)
  if not fight then return nil end
  if fight.combined then return "combined" end
  if fight.boss and fight.result == "kill" then return "kill" end
  if fight.boss and fight.result == "wipe" then return "wipe" end
  if fight.boss then return "boss" end
  return "ordinary"
end

local function titleFor(windowName, fight)
  local bits = { windowName }
  if fight and fight.name then bits[#bits + 1] = fight.name end
  local result = resultWord(fight)
  if result and result ~= "ordinary" then bits[#bits + 1] = result end
  return table.concat(bits, "  ·  ")
end

-- Picker ------------------------------------------------------------------

local function menuLines()
  local lines = {}
  if current then
    lines[#lines + 1] = {
      id = "current", text = "Current fight", kind = "current",
      duration = durationOf(current), damage = current.damage, heal = current.heal,
      hidden = current.plain == false, tag = "current",
    }
  end
  lines[#lines + 1] = {
    id = "combined", text = "Combined total", kind = "combined",
    duration = combined and combined.duration or 0,
    damage = combined and combined.damage, heal = combined and combined.heal,
    hidden = false, tag = "combined", fight = combined,
  }
  for i = #session, 1, -1 do
    local f = session[i]
    local dur = math.floor(durationOf(f) + 0.5)
    local tag = resultWord(f)
    lines[#lines + 1] = {
      id = f.id,
      text = (f.name or "Fight") .. "  " .. tostring(dur) .. "s  " .. tag,
      kind = "past",
      fight = f,
      duration = durationOf(f),
      damage = f.damage,
      heal = f.heal,
      hidden = f.hidden or f.plain == false,
      tag = tag,
    }
  end
  return lines
end

function ns.SegmentMenuLines()
  return menuLines()
end

local function ensureMenu()
  if menu then return menu end
  menu = CreateFrame("Frame", "EavesDropForeverSegments", UIParent, "BackdropTemplate")
  menu:SetSize(360, 320)
  menu:SetPoint("CENTER", -220, 40)
  menu:SetFrameStrata("DIALOG")
  menu:SetMovable(true)
  menu:EnableMouse(true)
  menu:RegisterForDrag("LeftButton")
  menu:SetScript("OnDragStart", menu.StartMoving)
  menu:SetScript("OnDragStop", menu.StopMovingOrSizing)
  if ns.BindFrame then
    ns.BindFrame(menu, { id = "segments", locked = function() return ns.Profile().locked end })
  end
  menu.title = menu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  menu.title:SetPoint("TOPLEFT", 12, -10)
  menu.title:SetPoint("RIGHT", -12, 0)
  menu.title:SetJustifyH("LEFT")
  menu.rows = {}
  for i = 1, 10 do
    local b = CreateFrame("Button", nil, menu)
    b:SetSize(336, 24)
    b:SetPoint("TOPLEFT", 12, -34 - (i - 1) * 26)
    b.bar = makeBar(b, 336, 24)
    b.bar:SetAllPoints(b)
    if b.bar.SetFrameLevel and b.SetFrameLevel then
      b.bar:SetFrameLevel((b.GetFrameLevel and b:GetFrameLevel() or 1))
    end
    b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.name:SetPoint("LEFT", 8, 0)
    b.name:SetWidth(180)
    b.name:SetJustifyH("LEFT")
    b.meta = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    b.meta:SetPoint("RIGHT", -8, 0)
    b.meta:SetJustifyH("RIGHT")
    b.mark = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.mark:SetPoint("LEFT", 2, 0)
    skinButton(b)
    b:Hide()
    menu.rows[i] = b
  end
  menu:Hide()
  if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "EavesDropForeverSegments" end
  return menu
end

local function menuColor(t, tag)
  if tag == "kill" then return t.kill end
  if tag == "wipe" then return t.wipe end
  if tag == "current" or tag == "combined" then return t.current end
  return t.ordinary
end

function ns.SegmentMenuRefresh()
  if not menu or not menu:IsShown() then return end
  paintChrome(menu)
  local fight = fightById(viewing)
  menu.title:SetText(titleFor("Fights", fight))
  local lines = menuLines()
  local maxDmg = 1
  for i = 1, #lines do
    local n = (not lines[i].hidden) and plainNumber(lines[i].damage) or nil
    if n and n > maxDmg then maxDmg = n end
  end
  local t = theme()
  for i = 1, #menu.rows do
    local row = menu.rows[i]
    local line = lines[i]
    if not line then
      row:Hide()
    else
      row:Show()
      row.line = line
      local selected = (line.id == viewing) or (line.kind == "current" and viewing == "current")
      row.mark:SetText(selected and ">" or "")
      row.name:SetText(line.fight and (line.fight.name or line.text) or line.text)
      local dur = math.floor((line.duration or 0) + 0.5)
      row.meta:SetText(tostring(dur) .. "s  " .. (line.tag or ""))
      local color = menuColor(t, line.tag)
      row.name:SetTextColor(1, 1, 1)
      row.meta:SetTextColor(color[1], color[2], color[3])
      if line.hidden then
        row.bar:Hide()
        row.meta:SetText(tostring(dur) .. "s  hidden")
      else
        setBar(row.bar, plainNumber(line.damage) or 0, maxDmg, false)
        if row.bar.SetStatusBarColor then
          row.bar:SetStatusBarColor(color[1], color[2], color[3], 0.35)
        end
      end
      row.tip = string.format("Duration %.1fs   Damage %s   Healing %s%s",
        line.duration or 0,
        shownAmount(line.damage, line.hidden),
        shownAmount(line.heal, line.hidden),
        line.hidden and "   totals hidden" or "")
      row:SetScript("OnEnter", function(self)
        self.hover = true
        if GameTooltip then
          GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
          GameTooltip:SetText(self.line and (self.line.text or "Fight") or "Fight")
          if GameTooltip.AddLine and self.tip then GameTooltip:AddLine(self.tip) end
          GameTooltip:Show()
        end
      end)
      row:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
      end)
      row:SetScript("OnClick", function(self)
        ns.SegmentPick(self.line)
      end)
    end
  end
end

function ns.OpenSegmentMenu()
  if not ns.On("segmentMenu") then
    ns.Print("fight menu is off.")
    return
  end
  local m = ensureMenu()
  paintChrome(m)
  m:Show()
  ns.SegmentMenuRefresh()
end

function ns.SegmentPickerVisible()
  local out = { shown = false, title = nil, rows = {}, bg = nil }
  if not menu or not menu:IsShown() then return out end
  out.shown = true
  out.title = menu.title and menu.title:GetText()
  out.bg = menu.bgColor or menu.themeBg
  for i = 1, #(menu.rows or {}) do
    local row = menu.rows[i]
    if row:IsShown() then
      out.rows[#out.rows + 1] = {
        name = row.name and row.name:GetText(),
        meta = row.meta and row.meta:GetText(),
        mark = row.mark and row.mark:GetText(),
        bar = row.bar and row.bar:IsShown(),
        value = row.bar and row.bar.value,
        tip = row.tip,
        r = row.name and row.name.r,
        g = row.name and row.name.g,
        b = row.name and row.name.b,
      }
    end
  end
  return out
end

-- Review ------------------------------------------------------------------

local function ensureReview()
  if review then return review end
  review = CreateFrame("Frame", "EavesDropForeverReview", UIParent, "BackdropTemplate")
  review:SetSize(560, 460)
  review:SetPoint("CENTER", 40, 20)
  review:SetFrameStrata("DIALOG")
  review:SetMovable(true)
  review:EnableMouse(true)
  review:RegisterForDrag("LeftButton")
  review:SetScript("OnDragStart", review.StartMoving)
  review:SetScript("OnDragStop", review.StopMovingOrSizing)
  if ns.BindFrame then
    ns.BindFrame(review, { id = "review", locked = function() return ns.Profile().locked end })
  end
  review.title = review:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  review.title:SetPoint("TOPLEFT", 12, -10)
  review.title:SetPoint("RIGHT", -36, 0)
  review.title:SetJustifyH("LEFT")
  local close = CreateFrame("Button", nil, review, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  review.figs = {}
  local labels = { "Duration", "Damage done", "Damage taken", "Healing", "Damage per second", "Healing per second" }
  for i = 1, 6 do
    local fs = review:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local col = (i - 1) % 3
    local row = math.floor((i - 1) / 3)
    fs:SetPoint("TOPLEFT", 12 + col * 180, -36 - row * 18)
    fs:SetWidth(174)
    fs:SetJustifyH("LEFT")
    fs.label = labels[i]
    review.figs[i] = fs
  end
  review.summary = review:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  review.summary:SetPoint("TOPLEFT", 12, -36)
  review.summary:SetPoint("RIGHT", -12, 0)
  review.summary:SetJustifyH("LEFT")
  review.summary:Hide()
  review.note = review:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  review.note:SetPoint("TOPLEFT", 12, -90)
  review.note:SetWidth(530)
  review.note:SetPoint("RIGHT", -12, 0)
  review.note:SetJustifyH("LEFT")
  local pages = { "summary", "damage", "taken", "heal", "targets" }
  local labelsTab = { summary = "Summary", damage = "Damage", taken = "Taken", heal = "Healing", targets = "Targets" }
  review.tabs = {}
  for i = 1, #pages do
    local b = CreateFrame("Button", nil, review)
    b:SetSize(100, 20)
    b:SetPoint("TOPLEFT", 12 + (i - 1) * 106, -108)
    skinButton(b, labelsTab[pages[i]])
    local page = pages[i]
    b.page = page
    b:SetScript("OnClick", function()
      reviewPage = page
      openSpell = nil
      ns.SegmentReviewPaint()
    end)
    review.tabs[i] = b
  end
  review.lines = {}
  for i = 1, 10 do
    local b = CreateFrame("Button", nil, review)
    b:SetSize(536, 26)
    b:SetPoint("TOPLEFT", 12, -136 - (i - 1) * 28)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(18, 18)
    b.icon:SetPoint("LEFT", 4, 0)
    b.bar = makeBar(b, 110, 10)
    b.bar:SetPoint("LEFT", 148, 0)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", 26, 0)
    b.text:SetWidth(118)
    b.text:SetJustifyH("LEFT")
    b.stats = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    b.stats:SetPoint("RIGHT", -6, 0)
    b.stats:SetWidth(268)
    b.stats:SetJustifyH("RIGHT")
    skinButton(b)
    b:Hide()
    review.lines[i] = b
  end
  review.back = CreateFrame("Button", nil, review)
  review.back:SetSize(80, 20)
  review.back:SetPoint("BOTTOMLEFT", 12, 10)
  skinButton(review.back, "Back")
  review.back:SetScript("OnClick", function()
    openSpell = nil
    ns.SegmentReviewPaint()
  end)
  review.menuBtn = CreateFrame("Button", nil, review)
  review.menuBtn:SetSize(80, 20)
  review.menuBtn:SetPoint("BOTTOMRIGHT", -12, 10)
  skinButton(review.menuBtn, "Fights")
  review.menuBtn:SetScript("OnClick", function() ns.OpenSegmentMenu() end)
  review.shareBtn = CreateFrame("Button", nil, review)
  review.shareBtn:SetSize(80, 20)
  review.shareBtn:SetPoint("BOTTOM", 0, 10)
  skinButton(review.shareBtn, "Share")
  review.shareBtn:SetScript("OnClick", function()
    if ns.ShareFight then ns.ShareFight("party") end
  end)
  review:Hide()
  if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "EavesDropForeverReview" end
  return review
end

local function spellRows(fight, page)
  local src
  if page == "damage" then src = fight.spells
  elseif page == "taken" then src = fight.takenSpells
  elseif page == "heal" then src = fight.healSpells
  else src = fight.spells end
  local list, total = {}, 0
  local hidden = fight.hidden or not fight.plain
  for _, sp in pairs(src or {}) do
    list[#list + 1] = sp
    if not hidden and not sp.hidden and sp.total then total = total + sp.total end
  end
  table.sort(list, function(a, b)
    local ah, bh = a.hidden or hidden, b.hidden or hidden
    if ah ~= bh then return not ah end
    if ah then return tostring(a.name or "") < tostring(b.name or "") end
    return (a.total or 0) > (b.total or 0)
  end)
  return list, total, hidden
end

local function paintHeader(fight, hidden, dur)
  local dps = (not hidden and dur > 0) and ((fight.damage or 0) / dur) or nil
  local hps = (not hidden and dur > 0) and ((fight.heal or 0) / dur) or nil
  local values = {
    string.format("%.1fs", dur),
    shownAmount(fight.damage, hidden),
    shownAmount(fight.taken, hidden),
    shownAmount(fight.heal, hidden),
    shownAmount(dps, hidden),
    shownAmount(hps, hidden),
  }
  local bits = {}
  for i = 1, 6 do
    local text = review.figs[i].label .. "  " .. tostring(values[i] or HIDDEN)
    review.figs[i]:SetText(text)
    review.figs[i]:Show()
    bits[#bits + 1] = text
  end
  if fight.gaps and #fight.gaps > 0 then
    bits[#bits + 1] = "Combat dropped and resumed. The gap is part of this fight."
  end
  if hidden then bits[#bits + 1] = "Totals were hidden." end
  if fight.combined and fight.leftOut and fight.leftOut > 0 then
    bits[#bits + 1] = tostring(fight.leftOut) .. " fights were left out of the combined total."
  end
  if fight.trimmed then bits[#bits + 1] = "Replay lines were trimmed." end
  if ns.On("fightExtras") and ns.FightExtrasText then
    bits[#bits + 1] = ns.FightExtrasText(fight)
  end
  review.summary:SetText(table.concat(bits, "\n"))
end

local tipAmount

local function spellTip(sp, hidden)
  local avg = sp.avg
  if avg == nil and sp.hits and sp.hits > 0 and sp.total and not sp.hidden then
    avg = sp.total / sp.hits
  end
  local hide = hidden or sp.hidden
  return string.format("%s  hits %s  crits %s  avg %s  max %s  total %s",
    sp.name or "Spell",
    knownOrUnknown(sp.hitsKnown == false and nil or sp.hits, hide),
    knownOrUnknown(sp.hitsKnown == false and nil or sp.crits, hide),
    tipAmount(avg, hide),
    tipAmount(sp.max, hide),
    shownAmount(sp.total, hide))
end

tipAmount = function(n, hide)
  if hide then return HIDDEN end
  if n then return Logic.Abbreviate(n, "short") or UNKNOWN end
  return UNKNOWN
end

local paintOpenSpell, paintTargetPage, paintSpellPage, paintSpellRow

function ns.SegmentReviewPaint()
  if not review then return end
  reviewBuilds = reviewBuilds + 1
  ns.reviewBuilds = reviewBuilds
  -- A player pick stays in viewing. The hold only chooses the fight when review opens.
  local fight = fightById(viewing)
  paintChrome(review)
  review.title:SetText(titleFor("Review", fight))
  local t = theme()
  for i = 1, #review.tabs do
    local tab = review.tabs[i]
    if tab.page == reviewPage then
      tab.text:SetTextColor(t.accent[1], t.accent[2], t.accent[3])
      tab.selected = true
    else
      tab.text:SetTextColor(t.text[1], t.text[2], t.text[3])
      tab.selected = false
    end
  end
  if not fight then
    for i = 1, 6 do review.figs[i]:SetText("") end
    review.summary:SetText("No fight selected.")
    review.note:SetText("")
    return
  end
  if viewing == "current" and current then
    for i = 1, 6 do review.figs[i]:SetText("") end
    review.summary:SetText("Current fight is still open. The live feed is unchanged.")
    review.note:SetText("Open a saved fight to see the finished summary.")
    for i = 1, #review.lines do review.lines[i]:Hide() end
    return
  end
  local dur = durationOf(fight)
  local hidden = fight.hidden or fight.plain == false
  paintHeader(fight, hidden, dur)
  review.note:SetText("")
  for i = 1, #review.lines do review.lines[i]:Hide() end
  review.back:SetShown(openSpell ~= nil or reviewPage ~= "summary")
  if reviewPage == "summary" and not openSpell then return end
  if openSpell then
    paintOpenSpell(fight, hidden)
    return
  end
  if reviewPage == "targets" then
    paintTargetPage(fight, hidden)
    return
  end
  paintSpellPage(fight, reviewPage)
end

paintOpenSpell = function(fight, hidden)
    local list = spellRows(fight, reviewPage == "targets" and "damage" or reviewPage)
    local spell
    for i = 1, #list do
      if list[i].name == openSpell or tostring(list[i].id) == openSpell then spell = list[i] end
    end
    review.note:SetText((openSpell or "") .. "  Back returns to the spell list.")
    local targets = spell and spell.targets or {}
    local maxAmt = 1
    for i = 1, #targets do
      if (targets[i].amount or 0) > maxAmt then maxAmt = targets[i].amount end
    end
    for i = 1, math.min(#review.lines, #targets) do
      local row = review.lines[i]
      local tgt = targets[i]
      row:Show()
      row.icon:Hide()
      row.text:SetText(tgt.name or "Target")
      local share = ""
      if spell and spell.total and spell.total > 0 and tgt.amount and not hidden then
        share = string.format("%.0f%%", tgt.amount / spell.total * 100)
      elseif hidden then
        share = HIDDEN
      end
      row.stats:SetText(shownAmount(tgt.amount, hidden) .. "  " .. share)
      setBar(row.bar, tgt.amount or 0, maxAmt, hidden)
      row:SetScript("OnClick", function() end)
    end
end

paintTargetPage = function(fight, hidden)
    local total = hidden and 0 or (fight.damage or 0)
    local list = {}
    for name, amt in pairs(fight.targets or {}) do
      list[#list + 1] = { name = name, amount = amt }
    end
    table.sort(list, function(a, b) return (a.amount or 0) > (b.amount or 0) end)
    local maxAmt = 1
    for i = 1, #list do if (list[i].amount or 0) > maxAmt then maxAmt = list[i].amount end end
    for i = 1, math.min(#review.lines, #list) do
      local row = review.lines[i]
      local tgt = list[i]
      row:Show()
      row.icon:Hide()
      row.text:SetText(tgt.name or "Target")
      local pct = ""
      if not hidden and total > 0 then pct = string.format("%.0f%%", (tgt.amount or 0) / total * 100)
      elseif hidden then pct = HIDDEN end
      row.stats:SetText(shownAmount(tgt.amount, hidden) .. "  " .. pct)
      setBar(row.bar, tgt.amount or 0, maxAmt, hidden)
    end
end

paintSpellPage = function(fight, page)
  local list, total, pageHidden = spellRows(fight, page)
  if pageHidden then
    review.note:SetText("A hidden figure cannot be sorted. The page still lists the spells.")
  end
  local maxTotal = 1
  for i = 1, #list do
    if list[i].total and list[i].total > maxTotal then maxTotal = list[i].total end
  end
  for i = 1, math.min(#review.lines, #list) do
    paintSpellRow(review.lines[i], list[i], total, maxTotal, pageHidden)
  end
end

local function spellLine(sp, total, pageHidden, row, maxTotal)
  if pageHidden or sp.hidden then
    setBar(row.bar, 0, 1, true)
    return "hits " .. knownOrUnknown(sp.hits, false) .. "  hidden"
  end
  local pct = (total > 0 and sp.total) and (sp.total / total * 100) or 0
  local avg = sp.avg
  if avg == nil and sp.hits and sp.hits > 0 and sp.total then avg = sp.total / sp.hits end
  local hitsText = (sp.hitsKnown == false or sp.hits == nil) and UNKNOWN or tostring(sp.hits)
  local critText = (sp.hitsKnown == false or sp.crits == nil) and UNKNOWN or tostring(sp.crits)
  setBar(row.bar, sp.total or 0, maxTotal, false)
  return string.format("hits %s  crits %s  avg %s  max %s  total %s  %.0f%%",
    hitsText, critText, tipAmount(avg, false), tipAmount(sp.max, false),
    Logic.Abbreviate(sp.total or 0, "short") or "0", pct)
end

paintSpellRow = function(row, sp, total, maxTotal, pageHidden)
    row:Show()
    if not sp.icon and sp.id and ns.SpellIcon then sp.icon = ns.SpellIcon(sp.id) end
    if sp.icon then row.icon:SetTexture(sp.icon) row.icon:Show() else row.icon:Hide() end
    row.text:SetText(sp.name or "Spell")
    local r, g, b = schoolColor(sp.school)
    row.text:SetTextColor(r, g, b)
    row.stats:SetText(spellLine(sp, total, pageHidden, row, maxTotal))
    row.spellName = sp.name
    row.tip = spellTip(sp, pageHidden)
    row:SetScript("OnEnter", function(self)
      if GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.tip or "")
        GameTooltip:Show()
      end
    end)
    row:SetScript("OnLeave", function()
      if GameTooltip then GameTooltip:Hide() end
    end)
    row:SetScript("OnClick", function(self)
      openSpell = self.spellName
      ns.SegmentReviewPaint()
    end)
end

function ns.OpenSegmentReview(id)
  if not ns.On("segmentReview") then
    ns.Print("review window is off.")
    return
  end
  if holdActive() and (id == nil or id == "current") then
    viewing = heldId
    pinnedId = heldId
  elseif id then
    viewing = id
  end
  local f = ensureReview()
  f:Show()
  ns.SegmentReviewPaint()
end

function ns.SegmentPick(line)
  if not line then return end
  if line.kind == "past" or line.kind == "combined" then
    pinnedId = line.id
    viewing = line.id
    if ns.On("segmentReview") then ns.OpenSegmentReview(line.id) end
  else
    if holdActive() then
      viewing = heldId
      pinnedId = heldId
    else
      pinnedId = nil
      viewing = "current"
    end
    if ns.On("segmentReview") then ns.OpenSegmentReview(viewing) end
  end
end

function ns.SegmentReviewVisible()
  local out = { shown = false, summary = nil, lines = {}, note = nil, title = nil, figs = {}, rows = {} }
  if not review or not review:IsShown() then return out end
  out.shown = true
  out.summary = review.summary and review.summary:GetText()
  out.note = review.note and review.note:GetText()
  out.title = review.title and review.title:GetText()
  out.bg = review.bgColor or review.themeBg
  for i = 1, #(review.figs or {}) do
    out.figs[#out.figs + 1] = review.figs[i]:GetText()
  end
  for i = 1, #(review.lines or {}) do
    if review.lines[i]:IsShown() then
      local text = review.lines[i].text and review.lines[i].text:GetText() or ""
      local stats = review.lines[i].stats and review.lines[i].stats:GetText() or ""
      out.lines[#out.lines + 1] = (text ~= "" and (text .. "  " .. stats) or stats)
      out.rows[#out.rows + 1] = {
        name = text,
        stats = stats,
        icon = review.lines[i].icon and review.lines[i].icon:IsShown(),
        bar = review.lines[i].bar and review.lines[i].bar:IsShown(),
        tip = review.lines[i].tip,
      }
    end
  end
  return out
end

function ns.SegmentReviewBuilds()
  return reviewBuilds
end

function ns.SegmentOpenSpell(name)
  openSpell = name
  if reviewPage == "summary" then reviewPage = "damage" end
  ns.SegmentReviewPaint()
end

function ns.SegmentCloseSpell()
  openSpell = nil
  ns.SegmentReviewPaint()
end

function ns.SegmentHoldId()
  if holdActive() then return heldId end
  return nil
end

-- Replay ------------------------------------------------------------------

local function stopReplayTicker()
  if replay.ticker and replay.ticker.Cancel then replay.ticker:Cancel() end
  replay.ticker = nil
end

local function replayRate()
  local fight = replay.fight
  if not fight then return 0, 0, false end
  local elapsed = math.max(0.1, replay.at)
  return replay.dmg / elapsed, replay.heal / elapsed, replay.incomplete
end

local function ensureReplay()
  if replayWin then return replayWin end
  replayWin = CreateFrame("Frame", "EavesDropForeverReplay", UIParent, "BackdropTemplate")
  replayWin:SetSize(520, 420)
  replayWin:SetPoint("CENTER", 80, -40)
  replayWin:SetFrameStrata("DIALOG")
  replayWin:SetMovable(true)
  replayWin:EnableMouse(true)
  replayWin:RegisterForDrag("LeftButton")
  replayWin:SetScript("OnDragStart", replayWin.StartMoving)
  replayWin:SetScript("OnDragStop", replayWin.StopMovingOrSizing)
  if ns.BindFrame then
    ns.BindFrame(replayWin, { id = "replay", locked = function() return ns.Profile().locked end })
  end
  replayWin.title = replayWin:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  replayWin.title:SetPoint("TOPLEFT", 12, -10)
  replayWin.title:SetPoint("RIGHT", -36, 0)
  replayWin.title:SetJustifyH("LEFT")
  local close = CreateFrame("Button", nil, replayWin, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  close:SetScript("OnClick", function() ns.CloseReplay() end)
  replayWin.meters = replayWin:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  replayWin.meters:SetPoint("TOPLEFT", 12, -34)
  replayWin.meters:SetPoint("RIGHT", -12, 0)
  replayWin.meters:SetJustifyH("LEFT")
  replayWin.dpsBar = makeBar(replayWin, 200, 10)
  replayWin.dpsBar:SetPoint("TOPLEFT", 12, -52)
  replayWin.hpsBar = makeBar(replayWin, 200, 10)
  replayWin.hpsBar:SetPoint("TOPLEFT", 230, -52)
  replayWin.stats = replayWin:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  replayWin.stats:SetPoint("TOPLEFT", 12, -68)
  replayWin.stats:SetPoint("RIGHT", -12, 0)
  replayWin.stats:SetJustifyH("LEFT")
  replayWin.graph = {}
  for i = 1, 24 do
    local col = replayWin:CreateTexture(nil, "ARTWORK")
    col:SetSize(16, 8)
    col:SetPoint("BOTTOMLEFT", 12 + (i - 1) * 18, 78)
    if col.SetColorTexture then col:SetColorTexture(0.7, 0.7, 0.75, 0.9) end
    replayWin.graph[i] = col
  end
  replayWin.marker = replayWin:CreateTexture(nil, "OVERLAY")
  replayWin.marker:SetSize(2, 48)
  replayWin.marker:SetPoint("BOTTOMLEFT", 12, 78)
  if replayWin.marker.SetColorTexture then replayWin.marker:SetColorTexture(1, 0.85, 0.3, 1) end
  replayWin.feed = {}
  replayWin.feedRows = {}
  for i = 1, 8 do
    local row = CreateFrame("Frame", nil, replayWin)
    row:SetSize(496, 18)
    row:SetPoint("TOPLEFT", 12, -92 - (i - 1) * 20)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(14, 14)
    row.icon:SetPoint("LEFT", 0, 0)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", 18, 0)
    row.text:SetWidth(220)
    row.text:SetJustifyH("LEFT")
    row.bar = makeBar(row, 140, 8)
    row.bar:SetPoint("RIGHT", -4, 0)
    replayWin.feedRows[i] = row
    replayWin.feed[i] = row.text
  end
  local function btn(label, x, fn)
    local b = CreateFrame("Button", nil, replayWin)
    b:SetSize(70, 22)
    b:SetPoint("BOTTOMLEFT", x, 12)
    skinButton(b, label)
    b:SetScript("OnClick", fn)
    return b
  end
  replayWin.playBtn = btn("Play", 12, function() ns.ReplayPlay() end)
  replayWin.pauseBtn = btn("Pause", 88, function() ns.ReplayPause() end)
  replayWin.speedBtn = btn("Speed", 164, function() ns.ReplayCycleSpeed() end)
  replayWin.seek = CreateFrame("Slider", nil, replayWin)
  replayWin.seek:SetSize(180, 16)
  replayWin.seek:SetPoint("BOTTOMLEFT", 244, 14)
  replayWin.seek:SetMinMaxValues(0, 1)
  replayWin.seek:SetValueStep(0.1)
  if replayWin.seek.SetThumbTexture then replayWin.seek:SetThumbTexture("Interface\\Buttons\\WHITE8X8") end
  replayWin.seek:SetScript("OnValueChanged", function(_, value)
    if replay.seeking then return end
    ns.ReplaySeek(value)
  end)
  replayWin.speed = replayWin:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  replayWin.speed:SetPoint("BOTTOMRIGHT", -12, 16)
  replayWin.speed:SetJustifyH("RIGHT")
  replayWin:Hide()
  if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "EavesDropForeverReplay" end
  return replayWin
end

local function graphBuckets(fight)
  local buckets = {}
  for i = 1, 24 do buckets[i] = 0 end
  if not fight then return buckets, 1 end
  local dur = math.max(0.1, durationOf(fight))
  local peak = 1
  for i = 1, #(fight.lines or {}) do
    local line = fight.lines[i]
    if not line.heal and not line.hidden then
      local n = plainNumber(line.amount)
      if n then
        local idx = math.floor(((line.t or 0) / dur) * 23) + 1
        if idx < 1 then idx = 1 end
        if idx > 24 then idx = 24 end
        buckets[idx] = buckets[idx] + n
        if buckets[idx] > peak then peak = buckets[idx] end
      end
    end
  end
  return buckets, peak
end

local function paintReplayGraph(fight)
  local buckets, peak = graphBuckets(fight)
  local t = theme()
  for i = 1, 24 do
    local h = math.max(4, math.floor((buckets[i] / peak) * 44))
    replayWin.graph[i]:SetSize(16, h)
    if replayWin.graph[i].SetColorTexture then
      replayWin.graph[i]:SetColorTexture(t.bar[1], t.bar[2], t.bar[3], 0.9)
    end
  end
end

local paintReplayFeed

local function paintReplay()
  if not replayWin then return end
  local fight = replay.fight
  paintChrome(replayWin)
  replayWin.title:SetText(titleFor("Replay", fight))
  local dps, hps, incomplete = replayRate()
  local meter = string.format("DPS %s   HPS %s",
    Logic.Abbreviate(dps, "short") or "0",
    Logic.Abbreviate(hps, "short") or "0")
  if incomplete then meter = meter .. "  incomplete" end
  replayWin.meters:SetText(meter)
  local peakRate = math.max(dps, hps, 1)
  setBar(replayWin.dpsBar, dps, peakRate, false)
  setBar(replayWin.hpsBar, hps, peakRate, false)
  local stats = string.format("Damage %s   Healing %s   Hits %d",
    Logic.Abbreviate(replay.dmg, "short") or "0",
    Logic.Abbreviate(replay.heal, "short") or "0",
    replay.hits)
  if replay.incomplete then stats = stats .. "  sum incomplete" end
  if fight and fight.trimmed then stats = stats .. "  start trimmed" end
  replayWin.stats:SetText(stats)
  replayWin.speed:SetText(string.format("%.1fx  %.1fs", replay.speed, replay.at))
  local dur = fight and durationOf(fight) or 1
  replay.seeking = true
  replayWin.seek:SetMinMaxValues(0, math.max(dur, 0.1))
  replayWin.seek:SetValue(replay.at)
  replay.seeking = false
  paintReplayGraph(fight)
  local markX = 12 + ((dur > 0) and (replay.at / dur) or 0) * 420
  replayWin.marker:ClearAllPoints()
  replayWin.marker:SetPoint("BOTTOMLEFT", markX, 78)
  paintReplayFeed(fight)
end

paintReplayFeed = function(fight)
  local shown = {}
  if fight then
    for i = 1, replay.index - 1 do
      shown[#shown + 1] = fight.lines[i]
    end
  end
  local start = math.max(1, #shown - 7)
  for i = 1, 8 do
    local line = shown[start + i - 1]
    local row = replayWin.feedRows[i]
    if not line then
      row:Hide()
    else
      row:Show()
      if line.icon then row.icon:SetTexture(line.icon) row.icon:Show()
      elseif line.spellId and ns.SpellIcon then row.icon:SetTexture(ns.SpellIcon(line.spellId)) row.icon:Show()
      else row.icon:Hide() end
      if line.hidden then
        if line.nameHidden then
          row.text:SetText("hidden")
        elseif line.name then
          row.text:SetFormattedText("%s  %s", line.name, "hidden")
        else
          row.text:SetFormattedText("%s", "hidden amount")
        end
        row.bar:Hide()
      else
        local amt = line.amount ~= nil and (Logic.Abbreviate(line.amount, "short") or tostring(line.amount)) or ""
        local label = line.name
        if line.heal and (not label or label == "" or label == "Heal") then
          label = healLabel(line)
        end
        row.text:SetText((label or "Hit") .. "  " .. amt)
        local n = plainNumber(line.amount) or 0
        if n > replay.maxHit then replay.maxHit = n end
        setBar(row.bar, n, math.max(replay.maxHit, 1), false)
      end
    end
  end
end

local function applyLine(line, addTime)
  replay.hits = replay.hits + 1
  if line.hidden or line.amount == nil then
    replay.incomplete = true
  else
    local n = plainNumber(line.amount)
    if n then
      if line.heal then replay.heal = replay.heal + n else replay.dmg = replay.dmg + n end
      if n > replay.maxHit then replay.maxHit = n end
    else
      replay.incomplete = true
    end
  end
  if addTime then replay.index = replay.index + 1 end
end

local function rebuildTo(moment)
  replay.dmg, replay.heal, replay.hits = 0, 0, 0
  replay.incomplete = false
  replay.index = 1
  replay.at = 0
  replay.maxHit = 0
  local fight = replay.fight
  if not fight then return end
  while replay.index <= #fight.lines do
    local line = fight.lines[replay.index]
    if (line.t or 0) > moment then break end
    applyLine(line, true)
    replay.at = line.t or replay.at
  end
  replay.at = moment
end

function ns.ReplayPulse(dt)
  if not replay.playing or not replay.fight then return end
  dt = dt or (0.1 * replay.speed)
  replay.at = replay.at + dt
  local fight = replay.fight
  while replay.index <= #fight.lines do
    local line = fight.lines[replay.index]
    if (line.t or 0) > replay.at then break end
    applyLine(line, true)
  end
  if replay.index > #fight.lines then
    replay.playing = false
    stopReplayTicker()
  end
  paintReplay()
end

local function armReplay()
  stopReplayTicker()
  if not replay.playing then return end
  if C_Timer and C_Timer.NewTicker then
    replay.ticker = C_Timer.NewTicker(0.10 / math.max(replay.speed, 0.1), function()
      ns.ReplayPulse(0.10 * replay.speed)
    end)
  end
end

function ns.ReplayPlay()
  if not replay.fight then return end
  replay.playing = true
  armReplay()
  paintReplay()
end

function ns.ReplayPause()
  replay.playing = false
  stopReplayTicker()
  paintReplay()
end

function ns.ReplayPauseForFight()
  if replayWin and replayWin:IsShown() then
    ns.ReplayPause()
  end
end

function ns.ReplayCycleSpeed()
  local nextSpeed = SPEEDS[1]
  for i = 1, #SPEEDS do
    if SPEEDS[i] == replay.speed then nextSpeed = SPEEDS[i + 1] or SPEEDS[1] break end
  end
  replay.speed = nextSpeed
  if replay.playing then armReplay() end
  paintReplay()
end

function ns.ReplaySetSpeed(speed)
  replay.speed = speed or 1
  if replay.playing then armReplay() end
  paintReplay()
end

function ns.ReplaySeek(moment)
  moment = tonumber(moment) or 0
  if moment < 0 then moment = 0 end
  local fight = replay.fight
  local dur = fight and durationOf(fight) or 0
  if dur > 0 and moment > dur then moment = dur end
  if moment < replay.at then
    rebuildTo(moment)
  else
    if fight then
      while replay.index <= #fight.lines do
        local line = fight.lines[replay.index]
        if (line.t or 0) > moment then break end
        applyLine(line, true)
      end
    end
    replay.at = moment
  end
  paintReplay()
end

function ns.ReplaySeekControl()
  return replayWin and replayWin.seek or nil
end

function ns.OpenReplay(id)
  if not ns.On("segmentReplay") then
    ns.Print("replay window is off.")
    return
  end
  if id == "combined" or viewing == "combined" and id == nil then
    ns.Print("the combined total cannot be replayed.")
    return
  end
  local fight = fightById(id or viewing)
  if not fight or fight.combined then
    ns.Print("the combined total cannot be replayed.")
    return
  end
  if not fight.lines or #fight.lines == 0 then
    ns.Print("this fight has no timed lines to replay.")
    return
  end
  replay.fight = fight
  replay.speed = 1
  replay.playing = false
  rebuildTo(0)
  local w = ensureReplay()
  w:Show()
  paintReplay()
end

function ns.CloseReplay()
  replay.playing = false
  stopReplayTicker()
  replay.fight = nil
  if replayWin then replayWin:Hide() end
end

function ns.ReplayVisible()
  local out = {
    shown = false, meters = nil, stats = nil, feed = {}, at = replay.at,
    playing = replay.playing, speed = replay.speed, title = nil,
    play = false, pause = false, speedBtn = false, seek = false,
    seekMin = nil, seekMax = nil, seekValue = nil, timeText = nil,
  }
  if not replayWin or not replayWin:IsShown() then return out end
  out.shown = true
  out.meters = replayWin.meters and replayWin.meters:GetText()
  out.stats = replayWin.stats and replayWin.stats:GetText()
  out.title = replayWin.title and replayWin.title:GetText()
  out.incomplete = replay.incomplete
  out.dmg = replay.dmg
  out.heal = replay.heal
  out.play = replayWin.playBtn and replayWin.playBtn:IsShown()
  out.pause = replayWin.pauseBtn and replayWin.pauseBtn:IsShown()
  out.speedBtn = replayWin.speedBtn and replayWin.speedBtn:IsShown()
  out.seek = replayWin.seek and replayWin.seek:IsShown() ~= false
  out.seekMin = replayWin.seek and replayWin.seek.minv
  out.seekMax = replayWin.seek and replayWin.seek.maxv
  out.seekValue = replayWin.seek and replayWin.seek.value
  out.timeText = replayWin.speed and replayWin.speed:GetText()
  out.bg = replayWin.bgColor or replayWin.themeBg
  for i = 1, #(replayWin.feed or {}) do
    local t = replayWin.feed[i]:GetText()
    if t and t ~= "" then out.feed[#out.feed + 1] = t end
  end
  return out
end

function ns.SegmentList()
  return session
end

function ns.SegmentCurrent()
  return current
end

function ns.SegmentCombined()
  return combined
end

function ns.SegmentDelete(id)
  for i = 1, #session do
    if session[i].id == id then
      table.remove(session, i)
      rebuildCombined()
      persist()
      ns.SegmentMenuRefresh()
      return true
    end
  end
  return false
end

function ns.SegmentClear(confirmed)
  if not confirmed then
    ns.segmentClearAsk = true
    ns.Print("clear all saved fights? /ed segments clear confirm")
    return false
  end
  session = {}
  combined = nil
  rebuildCombined()
  persist()
  ns.segmentClearAsk = false
  ns.SegmentMenuRefresh()
  ns.Print("saved fights cleared.")
  return true
end

function ns.SyncSegments()
  local want = ns.On("segmentSave")
  local events = {
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
    "ENCOUNTER_START", "ENCOUNTER_END", "ZONE_CHANGED_NEW_AREA",
    "CHALLENGE_MODE_START", "PLAYER_LOGOUT",
  }
  if want and not watching then
    for i = 1, #events do pcall(bus.RegisterEvent, bus, events[i]) end
    watching = true
    if inCombat() then openFight("world") end
  elseif (not want) and watching then
    for i = 1, #events do pcall(bus.UnregisterEvent, bus, events[i]) end
    watching = false
    current = nil
    settleAt = nil
  end
  if not ns.On("segmentReview") and review then review:Hide() end
  if not ns.On("segmentReplay") then ns.CloseReplay() end
  if not ns.On("segmentMenu") and menu then menu:Hide() end
  if menu and menu:IsShown() then ns.SegmentMenuRefresh() end
  if review and review:IsShown() then ns.SegmentReviewPaint() end
  if replayWin and replayWin:IsShown() then paintReplay() end
end

local function onEnterWorld()
  loadSaved()
  if inCombat() then openFight("world") end
  local kind, place = instanceKind()
  if kind == "pvp" and ns.On("segmentBattleground") then
    if ns.On("segmentClearBG") then combined = nil rebuildCombined() end
    if not current then openFight("battleground") current.place = place end
  elseif kind == "arena" then
    if not current then openFight("arena") current.place = place end
  end
end

local function onEncounterEnd(...)
  if not current then return end
  current.boss = true
  local _, _, _, progress, success = ...
  if success == nil then success = progress end
  if not secret(success) then
    current.result = success and "kill" or "wipe"
  else
    current.result = "wipe"
  end
  if progress ~= nil and not secret(progress) and type(progress) == "number" then
    current.progress = progress
  end
  if not inCombat() then
    settleAt = nil
    closeFight()
  end
end

bus:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGOUT" then
    if ns.On("segmentClearLogout") then
      combined = nil
      rebuildCombined()
    end
    persist()
    return
  end
  if not ns.On("segmentSave") then return end
  if event == "PLAYER_REGEN_DISABLED" then
    onRegenDisabled()
  elseif event == "PLAYER_REGEN_ENABLED" then
    onRegenEnabled()
  elseif event == "PLAYER_ENTERING_WORLD" then
    onEnterWorld()
  elseif event == "ENCOUNTER_START" then
    if not current then openFight("world") end
    if current then
      current.boss = true
      local _, name, diff = ...
      if secret(name) then name = nil end
      current.encounter = plainString(name) or current.encounter or "Boss"
      current.diff = diff
      if ns.On("segmentClearRaidBoss") and current.instance == "raid" then
        combined = nil
        rebuildCombined()
      end
    end
  elseif event == "ENCOUNTER_END" then
    onEncounterEnd(...)
  elseif event == "CHALLENGE_MODE_START" then
    if ns.On("segmentClearMythic") then combined = nil rebuildCombined() end
    if current then current.mythic = true end
  elseif event == "ZONE_CHANGED_NEW_AREA" then
    local kind = instanceKind()
    if current and current.kind == "battleground" and kind ~= "pvp" then
      closeFight()
    end
  end
end)

ns.Listen("ED_LOGIN", function()
  if ns.db and ns.db.segmentsReset then
    ns.Print("saved fights were reset.")
    ns.db.segmentsReset = nil
  end
  loadSaved()
  ns.SyncSegments()
end)
ns.Listen("ED_PROFILE", function()
  ns.SyncSegments()
  if menu and menu:IsShown() then ns.SegmentMenuRefresh() end
  if review and review:IsShown() then ns.SegmentReviewPaint() end
  if replayWin and replayWin:IsShown() then paintReplay() end
end)

function ns.SegmentWatching()
  return watching
end
