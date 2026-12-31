-- Spell labels for outgoing hits. See docs/MATCHER-DESIGN.md.
-- Work runs on casts and hits only.
local _, ns = ...
local Logic = ns.Logic

local CAST_CAP = 16
local AURA_CAP = 12
local TARGET_CAP = 4
local FACT_CAP = 64
local PERIOD_KEEP = 5

local PHYS_WINDOW = 0.45
local SPELL_WINDOW = 1.70
local SCHOOL_COMMIT = 3
local SCHOOL_CHANGE = 4
local SCHOOL_LEAD = 2
local PERIOD_MIN = 0.90
local PERIOD_MAX = 5.50
local SLACK_FRAC = 0.28
local SLACK_MIN = 0.30
local SLACK_MAX = 0.70
local WIDE_SLACK = 1.15
local DEFAULT_LIFE = 30
local SIZE_BLEND = 0.35

local SCHOOL_WORD = {
  physical = 1, holy = 2, fire = 4, nature = 8,
  frost = 16, shadow = 32, arcane = 64,
}

local casts = {}
local castCount = 0
local auras = {}
local auraCount = 0
local facts = {}
local factCount = 0
local lastSchool = {}
local lastHeal = nil
local periodBags = {}
local learnedReady = false

local function secret(v)
  return Logic.IsSecret(v)
end

local function plainNumber(v)
  if v == nil or secret(v) then return nil end
  return tonumber(v)
end

local function plainString(v)
  if v == nil or secret(v) or type(v) ~= "string" then return nil end
  return v
end

local function nowTime(entry)
  local t = entry and plainNumber(entry.hitTime)
  if t then return t end
  t = entry and plainNumber(entry.time)
  if t then return t end
  return GetTime()
end

local function spellName(id)
  if ns.SpellName then return ns.SpellName(id) end
  return nil
end

local function spellIcon(id)
  if ns.SpellIcon then return ns.SpellIcon(id) end
  return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function capLearned()
  if ns.db and ns.db.learned then
    Logic.CapLearned(ns.db.learned, Logic.LEARNED_CAP)
  end
end

local function learnedTable()
  if not ns.db then return nil end
  ns.db.learned = ns.db.learned or {}
  return ns.db.learned
end

local function sanitizeLearned()
  local learned = learnedTable()
  if not learned then return end
  for id, slot in pairs(learned) do
    if type(slot) ~= "table" then
      learned[id] = nil
    else
      if slot.school ~= nil and plainNumber(slot.school) == nil then
        slot.school = nil
      end
      if type(slot.tally) ~= "table" then
        slot.tally = {}
        if type(slot.votes) == "table" then
          for school, n in pairs(slot.votes) do
            local s, c = plainNumber(school), plainNumber(n)
            if s and c and c > 0 then slot.tally[s] = c end
          end
        end
      end
      if slot.period ~= nil and plainNumber(slot.period) == nil then
        slot.period = nil
      end
      if slot.tick ~= nil and plainNumber(slot.tick) == nil then
        slot.tick = nil
      end
      if slot.duration ~= nil and plainNumber(slot.duration) == nil then
        slot.duration = nil
      end
    end
  end
  capLearned()
  learnedReady = true
end

local function slotFor(id)
  local learned = learnedTable()
  if not learned then return nil end
  if not learnedReady then sanitizeLearned() end
  local slot = learned[id]
  if type(slot) ~= "table" then
    slot = { tally = {} }
    learned[id] = slot
    capLearned()
    slot = learned[id]
  end
  if slot and type(slot.tally) ~= "table" then slot.tally = {} end
  return slot
end

local function committedSchool(id)
  local learned = ns.db and ns.db.learned
  local slot = learned and learned[id]
  if type(slot) ~= "table" then return nil end
  return plainNumber(slot.school)
end

local function learnedPeriod(id)
  local learned = ns.db and ns.db.learned
  local slot = learned and learned[id]
  if type(slot) ~= "table" then return nil end
  return plainNumber(slot.period)
end

local function learnedTick(id)
  local learned = ns.db and ns.db.learned
  local slot = learned and learned[id]
  if type(slot) ~= "table" then return nil end
  return plainNumber(slot.tick)
end

local function learnedDuration(id)
  local learned = ns.db and ns.db.learned
  local slot = learned and learned[id]
  if type(slot) ~= "table" then return nil end
  return plainNumber(slot.duration)
end

local function rememberDuration(id, seconds)
  seconds = plainNumber(seconds)
  if not id or not seconds or seconds < 1 or seconds > 120 then return end
  local slot = slotFor(id)
  if not slot then return end
  local prev = plainNumber(slot.duration)
  if not prev or seconds > prev then slot.duration = seconds end
end

local function parseFacts(text)
  local info = { periodic = false }
  if not text then return info end
  local lower = string.lower(text)
  local heal = lower:find("heal", 1, true) ~= nil
  local damage = lower:find("damage", 1, true) ~= nil
  if heal and not damage then
    info.role = "heal"
  elseif damage then
    info.role = "damage"
  elseif heal then
    info.role = "heal"
  end
  local schoolOrder = { "physical", "holy", "fire", "nature", "frost", "shadow", "arcane" }
  for i = 1, #schoolOrder do
    local word = schoolOrder[i]
    if lower:find(word, 1, true) then
      info.school = SCHOOL_WORD[word]
      break
    end
  end
  local every = lower:match("every%s+(%d+%.?%d*)%s*sec")
  if every then info.interval = tonumber(every) end
  local over = lower:match("over%s+(%d+%.?%d*)%s*sec")
  local dur = over or lower:match("for%s+(%d+%.?%d*)%s*sec")
  if dur then info.duration = tonumber(dur) end
  if info.interval or lower:find("periodic", 1, true) or (over and (damage or heal)) then
    info.periodic = true
  end
  return info
end

local function readDescription(id)
  if not (C_Spell and C_Spell.GetSpellDescription) then return nil, false end
  local ok, text = pcall(C_Spell.GetSpellDescription, id)
  if not ok then return nil, false end
  if secret(text) then return nil, false end
  if type(text) ~= "string" or text == "" then return nil, true end
  return text, true
end

local function factsFor(id)
  local cached = facts[id]
  if cached and cached.ready then return cached end
  local text, readable = readDescription(id)
  local info = parseFacts(text)
  info.ready = readable and text ~= nil
  if not facts[id] then
    factCount = factCount + 1
    if factCount > FACT_CAP then
      facts = {}
      factCount = 1
    end
  end
  facts[id] = info
  return info
end

local function knownSchool(id)
  return committedSchool(id) or (factsFor(id).school)
end

local function rememberSchool(id, school)
  school = plainNumber(school)
  if not id or not school then return end
  local slot = slotFor(id)
  if not slot then return end
  slot.tally[school] = (plainNumber(slot.tally[school]) or 0) + 1
  local best, bestN, secondN = nil, 0, 0
  for s, n in pairs(slot.tally) do
    local sn, nn = plainNumber(s), plainNumber(n)
    if sn and nn then
      if nn > bestN then
        secondN = bestN
        best, bestN = sn, nn
      elseif nn > secondN then
        secondN = nn
      end
    end
  end
  local current = plainNumber(slot.school)
  if not current then
    if best and bestN >= SCHOOL_COMMIT and bestN > secondN then
      slot.school = best
    end
  elseif best and best ~= current then
    local curN = plainNumber(slot.tally[current]) or 0
    if bestN >= SCHOOL_CHANGE and bestN >= curN + SCHOOL_LEAD then
      slot.school = best
    end
  elseif best == current then
    slot.school = current
  end
end

local function rememberPeriod(id, gap)
  gap = plainNumber(gap)
  if not id or not gap then return end
  if gap < PERIOD_MIN or gap > PERIOD_MAX then return end
  local bag = periodBags[id]
  if not bag then
    bag = {}
    periodBags[id] = bag
  end
  bag[#bag + 1] = gap
  while #bag > PERIOD_KEEP do table.remove(bag, 1) end
  if #bag < 2 then return end
  local copy = {}
  for i = 1, #bag do copy[i] = bag[i] end
  table.sort(copy)
  local mid = math.floor((#copy + 1) / 2)
  local median = copy[mid]
  local slot = slotFor(id)
  if slot then slot.period = median end
end

local function rememberTick(id, amount, crit)
  if crit then return end
  amount = plainNumber(amount)
  if not id or not amount or amount <= 0 then return end
  local slot = slotFor(id)
  if not slot then return end
  local prev = plainNumber(slot.tick)
  if prev then
    slot.tick = prev * (1 - SIZE_BLEND) + amount * SIZE_BLEND
  else
    slot.tick = amount
  end
end

local function pruneCasts(now)
  local keep = SPELL_WINDOW + 0.50
  local w = 1
  for i = 1, castCount do
    local c = casts[i]
    if c and (now - c.time) <= keep then
      casts[w] = c
      w = w + 1
    end
  end
  for i = w, castCount do casts[i] = nil end
  castCount = w - 1
end

local function pruneAuras(now)
  local w = 1
  for i = 1, auraCount do
    local a = auras[i]
    if a and now <= a.ends + 0.75 then
      auras[w] = a
      w = w + 1
    end
  end
  for i = w, auraCount do auras[i] = nil end
  auraCount = w - 1
end

local function pushCast(row)
  pruneCasts(row.time)
  if castCount >= CAST_CAP then
    table.remove(casts, 1)
    castCount = castCount - 1
  end
  castCount = castCount + 1
  casts[castCount] = row
end

local function intervalFor(id, info)
  return learnedPeriod(id) or (info and info.interval) or nil
end

local function durationFor(id, info)
  local tip = info and plainNumber(info.duration) or nil
  local learned = learnedDuration(id)
  -- Learned time fills in when the tooltip duration is missing, short, or wrong.
  if learned and (not tip or learned > tip) then
    return learned
  end
  if tip then return tip end
  return learned or DEFAULT_LIFE
end

local function plainGUID(unit)
  if not unit or secret(unit) or not UnitGUID then return nil end
  local guid = UnitGUID(unit)
  if guid == nil or secret(guid) or type(guid) ~= "string" then return nil end
  return guid
end

local function currentTarget()
  local unit = "target"
  if not UnitExists then return unit, nil, nil end
  local exists = UnitExists(unit)
  if secret(exists) or not exists then return nil, nil, nil end
  local name = UnitName and UnitName(unit)
  return unit, name, plainGUID(unit)
end

local function sameAura(a, id, guid)
  if not a or a.id ~= id then return false end
  if guid and a.guid and not secret(a.guid) and not secret(guid) then
    return a.guid == guid
  end
  return true
end

local function openAura(id, info, now)
  pruneAuras(now)
  local unit, who, guid = currentTarget()
  local life = durationFor(id, info)
  for i = 1, auraCount do
    local a = auras[i]
    if sameAura(a, id, guid) then
      a.started = now
      a.duration = life
      a.ends = now + life
      a.role = info.role or a.role
      a.school = knownSchool(id) or info.school or a.school
      a.interval = intervalFor(id, info)
      a.unit = unit or a.unit
      a.who = who or a.who
      a.guid = guid or a.guid
      a.targets = {}
      a.targetCount = 0
      return
    end
  end
  if auraCount >= AURA_CAP then
    table.remove(auras, 1)
    auraCount = auraCount - 1
  end
  auraCount = auraCount + 1
  auras[auraCount] = {
    id = id,
    started = now,
    duration = life,
    ends = now + life,
    role = info.role,
    school = knownSchool(id) or info.school,
    interval = intervalFor(id, info),
    unit = unit,
    who = who,
    guid = guid,
    targets = {},
    targetCount = 0,
  }
end

local function noteUse(id, info, now)
  local school = knownSchool(id) or (info and info.school)
  if school then lastSchool[school] = { id = id, time = now } end
  if info and info.role == "heal" then lastHeal = { id = id, time = now } end
end

local function slackFor(interval, wide)
  if wide then return WIDE_SLACK end
  if not interval then return WIDE_SLACK end
  local s = interval * SLACK_FRAC
  if s < SLACK_MIN then s = SLACK_MIN end
  if s > SLACK_MAX then s = SLACK_MAX end
  return s
end

local function targetKey(entry)
  local who = entry and plainString(entry.who)
  if who then return who end
  return "_"
end

local function lastTickOn(aura, key)
  local row = aura.targets[key]
  return row and row.time or nil
end

local function touchTarget(aura, key, now)
  local row = aura.targets[key]
  if row then
    row.time = now
    return
  end
  if aura.targetCount >= TARGET_CAP then
    local oldestKey, oldestTime = nil, nil
    for k, t in pairs(aura.targets) do
      if not oldestTime or t.time < oldestTime then
        oldestKey, oldestTime = k, t.time
      end
    end
    if oldestKey then
      aura.targets[oldestKey] = nil
      aura.targetCount = aura.targetCount - 1
    end
  end
  aura.targets[key] = { time = now }
  aura.targetCount = aura.targetCount + 1
end

local function predictError(aura, key, now)
  local interval = learnedPeriod(aura.id) or aura.interval
  local last = lastTickOn(aura, key)
  if last then
    if not interval then return math.abs(now - last), interval end
    local due = last + interval
    return math.abs(now - due), interval
  end
  -- First tick: on apply, or after one interval.
  local errApply = math.abs(now - aura.started)
  if not interval then return errApply, interval end
  local errWait = math.abs(now - (aura.started + interval))
  if errApply < errWait then return errApply, interval end
  return errWait, interval
end

local function roleOf(entry, kind)
  if entry.key == "heal" or kind == "heal" or kind == "hot" then return "heal" end
  return "damage"
end

local function schoolOf(entry)
  if entry.key == "heal" then return nil end
  if secret(entry.key) then return nil end
  return plainNumber(entry.key) or plainNumber(entry.school)
end

local function paint(entry, id)
  entry.spellId = id
  entry.name = spellName(id)
  entry.icon = spellIcon(id)
end

local function castFits(cast, role, school, window, now)
  if cast.used then return false end
  local age = now - cast.time
  if age < -0.05 or age > window then return false end
  local info = cast.info
  if info.role and info.role ~= role then return false end
  if role == "heal" and info.role == "damage" then return false end
  if role == "damage" and info.role == "heal" then return false end
  local cs = knownSchool(cast.id) or info.school
  if school and cs and school ~= cs then return false end
  if school == 1 and cs and cs ~= 1 then return false end
  if school and school ~= 1 and cs == 1 then return false end
  return true
end

local function pickCast(role, school, window, now)
  local best, bestScore = nil, nil
  for i = 1, castCount do
    local cast = casts[i]
    if cast and castFits(cast, role, school, window, now) then
      local cs = knownSchool(cast.id) or cast.info.school
      local schoolBonus = (school and cs and school == cs) and 0 or 1
      local age = now - cast.time
      local score = schoolBonus * 10 + age
      if not bestScore or score < bestScore then
        best, bestScore = cast, score
      end
    end
  end
  return best
end

local function auraFits(aura, role, school)
  if aura.role and aura.role ~= role then return false end
  if school and aura.school and school ~= aura.school then
    local learned = committedSchool(aura.id)
    if not learned or learned ~= school then return false end
  end
  return true
end

local function pickTick(entry, role, school, now)
  pruneAuras(now)
  local key = targetKey(entry)
  local amount = plainNumber(entry.amount)
  local crit = (not secret(entry.crit)) and entry.crit
  local matches = 0
  for i = 1, auraCount do
    if auras[i] and auraFits(auras[i], role, school) then
      matches = matches + 1
    end
  end
  local best, bestScore, bestErr, bestSlack = nil, nil, nil, nil
  for i = 1, auraCount do
    local aura = auras[i]
    if aura and auraFits(aura, role, school) then
      local err, interval = predictError(aura, key, now)
      local wide = (learnedPeriod(aura.id) == nil) and matches == 1
      local slack = slackFor(interval, wide)
      if err <= slack then
        local score = err / math.max(slack, 0.01)
        local typical = learnedTick(aura.id)
        if amount and typical and typical > 0 and not crit then
          score = score + math.abs(amount - typical) / typical
        end
        if not bestScore or score < bestScore then
          best, bestScore, bestErr, bestSlack = aura, score, err, slack
        end
      end
    end
  end
  if not best then return nil end
  if bestErr > bestSlack then return nil end
  return best, key
end

local function applyFallback(entry, role, school)
  if role == "heal" then
    if lastHeal then paint(entry, lastHeal.id) return true end
    return false
  end
  if not school or school == 1 then return false end
  local row = lastSchool[school]
  if not row then return false end
  paint(entry, row.id)
  return true
end

function ns.MatchCast(spellId)
  if spellId == nil or secret(spellId) then return end
  local id = plainNumber(spellId) or spellId
  if secret(id) then return end
  if not learnedReady then sanitizeLearned() end
  local now = GetTime()
  local info = factsFor(id)
  pushCast({
    id = id,
    time = now,
    used = false,
    info = info,
  })
  noteUse(id, info, now)
  if info.periodic then openAura(id, info, now) end
end

function ns.MatchHit(entry)
  if not entry then return end
  if secret(entry.side) then return end
  if entry.side and entry.side ~= "right" then return end
  if not secret(entry.kind) and (entry.kind == "swing" or entry.kind == "shot") then
    return
  end
  if not learnedReady then sanitizeLearned() end

  local kind = (not secret(entry.kind)) and entry.kind or nil
  local now = nowTime(entry)
  pruneCasts(now)
  pruneAuras(now)

  local role = roleOf(entry, kind)
  local school = schoolOf(entry)
  local window = (school == 1) and PHYS_WINDOW or SPELL_WINDOW

  local function tryDirect()
    local cast = pickCast(role, school, window, now)
    if not cast then return false end
    cast.used = true
    paint(entry, cast.id)
    if school then rememberSchool(cast.id, school) end
    return true
  end

  local function tryTick()
    local aura, key = pickTick(entry, role, school, now)
    if not aura then return false end
    local prev = lastTickOn(aura, key)
    paint(entry, aura.id)
    if prev then rememberPeriod(aura.id, now - prev) end
    touchTarget(aura, key, now)
    aura.interval = intervalFor(aura.id, factsFor(aura.id)) or aura.interval
    if entry.who then aura.who = entry.who end
    local span = now - (aura.started or now)
    if span > 0 then
      local interval = aura.interval or 0
      local observed = span + interval
      if observed > (aura.duration or 0) then
        aura.duration = observed
        rememberDuration(aura.id, observed)
      end
      aura.ends = (aura.started or now) + (aura.duration or DEFAULT_LIFE)
    end
    local crit = (not secret(entry.crit)) and entry.crit
    rememberTick(aura.id, entry.amount, crit)
    return true
  end

  if kind == "swing" or kind == "shot" then return end

  if kind == "tick" or kind == "hot" then
    if tryTick() then return end
    applyFallback(entry, role, school)
    return
  end

  if kind == "direct" or kind == "heal" then
    if tryDirect() then return end
    applyFallback(entry, role, school)
    return
  end

  if tryDirect() then return end
  if tryTick() then return end
  applyFallback(entry, role, school)
end

function ns.MatchEffects()
  local now = GetTime()
  pruneAuras(now)
  local out = {}
  for i = 1, auraCount do
    local a = auras[i]
    if a and not (a.ends and a.ends <= now) then
      local life = durationFor(a.id, factsFor(a.id))
      if a.duration and plainNumber(a.duration) and a.duration > life then
        life = a.duration
      end
      local ends = (a.started or now) + life
      if a.ends and a.ends > ends then ends = a.ends end
      out[#out + 1] = {
        id = a.id,
        name = spellName(a.id),
        icon = spellIcon(a.id),
        role = a.role,
        started = a.started,
        duration = life,
        ends = ends,
        unit = a.unit,
        who = a.who,
        guid = a.guid,
      }
    end
  end
  return out
end

function ns.MatchDropUnit(unit)
  if not unit or secret(unit) then return end
  local now = GetTime()
  local guid = plainGUID(unit)
  for i = 1, auraCount do
    local a = auras[i]
    if a then
      local drop = a.unit == unit
      if guid and a.guid and not secret(a.guid) and a.guid == guid then
        drop = true
      end
      if drop then a.ends = now end
    end
  end
end

function ns.MatchDropGUID(guid)
  if guid == nil or secret(guid) or type(guid) ~= "string" then return end
  local now = GetTime()
  for i = 1, auraCount do
    local a = auras[i]
    if a and a.guid and not secret(a.guid) and a.guid == guid then
      a.ends = now
    end
  end
end

function ns.MatchForget()
  if ns.db then ns.db.learned = {} end
  periodBags = {}
  learnedReady = true
end

function ns.MatchReport()
  if not learnedReady then sanitizeLearned() end
  local learned = (ns.db and ns.db.learned) or {}
  local ids = {}
  for id in pairs(learned) do ids[#ids + 1] = id end
  table.sort(ids, function(a, b) return tostring(a) < tostring(b) end)
  if #ids == 0 then
    ns.Print("no remembered spells.")
    return
  end
  ns.Print("remembered spells:")
  for i = 1, #ids do
    local id = ids[i]
    local slot = learned[id]
    local name = spellName(id) or tostring(id)
    local bits = { name }
    local school = type(slot) == "table" and plainNumber(slot.school)
    if school and Logic.SCHOOL[school] then
      bits[#bits + 1] = Logic.SCHOOL[school].name
    end
    local period = type(slot) == "table" and plainNumber(slot.period)
    if period then bits[#bits + 1] = string.format("%.2fs", period) end
    local tick = type(slot) == "table" and plainNumber(slot.tick)
    if tick then bits[#bits + 1] = string.format("tick %.0f", tick) end
    ns.Print("  " .. table.concat(bits, "  "))
  end
end
