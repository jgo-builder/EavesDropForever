-- Death recap. Records incoming hits and heals from UNIT_COMBAT while the
-- feature is on. After PLAYER_DEAD it also asks C_DeathRecap, whose event
-- fields can be secret. Ready defensives are listed only when
-- C_Spell.GetSpellCooldown is readable. The Blizzard death dialog is left alone.
local _, ns = ...
local Logic = ns.Logic
local secret = ns.Secret

local RING = 48
local WAIT = 0.35
local WAIT_TRIES = 6
local HISTORY_CAP = 12
local ring, head = {}, 0
local lastDeath
local lastShownKey = nil
local deathSerial = 0
local revenge = nil
local win
local watching = false
local openSpell = nil

local DEFENSIVES = {
  WARRIOR = { 871, 12975, 2565 },
  PALADIN = { 642, 498, 1022 },
  HUNTER = { 5384 },
  ROGUE = { 5277, 1856, 2983 },
  PRIEST = { 586, 6346 },
  SHAMAN = { 30823 },
  MAGE = { 45438, 11958 },
  WARLOCK = { 6229, 7812 },
  DRUID = { 22812, 16689 },
}

local CLASS_ADVICE = {
  WARRIOR = "A ready Shield Wall or Last Stand can blunt a killing blow.",
  PALADIN = "Divine Shield or Divine Protection is the usual answer to a burst.",
  HUNTER = "Feign Death drops threat if the pull went wrong.",
  ROGUE = "Evasion or Vanish can break a melee chain.",
  PRIEST = "Fade or Fear Ward can buy a heal.",
  SHAMAN = "Shamanistic Rage is the short defensive.",
  MAGE = "Ice Block or Cold Snap is the panic button.",
  WARLOCK = "Shadow Ward helps against spell burst.",
  DRUID = "Barkskin is the short defensive.",
}

local DEFENSIVE_NAMES = {
  [871] = "Shield Wall", [12975] = "Last Stand", [2565] = "Shield Block",
  [642] = "Divine Shield", [498] = "Divine Protection", [1022] = "Blessing of Protection",
  [5384] = "Feign Death",
  [5277] = "Evasion", [1856] = "Vanish", [2983] = "Sprint",
  [586] = "Fade", [6346] = "Fear Ward",
  [30823] = "Shamanistic Rage",
  [45438] = "Ice Block", [11958] = "Cold Snap",
  [6229] = "Shadow Ward", [7812] = "Sacrifice",
  [22812] = "Barkskin", [16689] = "Nature's Grasp",
}

local CLASS_LABEL = {
  WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue",
  PRIEST = "Priest", SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock",
  DRUID = "Druid",
}

local CLASS_COUNTER = {
  WARRIOR = "Kite the charge and keep range while Mortal Strike is down.",
  PALADIN = "Dispel blessings and kite through Divine Shield.",
  HUNTER = "Close the gap and stay on the hunter through Feign Death.",
  ROGUE = "Keep them in front, use perception, and do not turn your back.",
  PRIEST = "Interrupt heals and pressure through Fade.",
  SHAMAN = "Purge and interrupt heals.",
  MAGE = "Kick the cast and close before Ice Block.",
  WARLOCK = "Interrupt Fear and kill the pet if it is holding you.",
  DRUID = "Bleed through Bear Form and stop the heal.",
}

local function theme()
  if ns.ThemeColors then return ns.ThemeColors() end
  return { bg = { 0.07, 0.07, 0.08, 0.96 }, accent = { 0.78, 0.78, 0.8 }, text = { 0.92, 0.92, 0.93 } }
end

local function plainNumber(v)
  if v == nil or secret(v) then return nil end
  return tonumber(v)
end

local function plainString(v)
  if v == nil or secret(v) or type(v) ~= "string" then return nil end
  return v
end

local function push(slot)
  head = head + 1
  if head > RING then head = 1 end
  ring[head] = slot
end

function ns.DeathRecord(entry)
  if not ns.On("deathRecap") then return end
  if not entry or entry.side ~= "left" then return end
  if entry.miss then return end
  local hp, mx = UnitHealth("player"), UnitHealthMax("player")
  push({
    t = GetTime(),
    kind = entry.key == "heal" and "heal" or "dmg",
    amount = entry.amount,
    name = entry.name,
    who = entry.who,
    school = entry.school,
    crit = entry.crit,
    flag = entry.flag,
    icon = entry.icon,
    periodic = entry.kind == "tick" or entry.kind == "hot",
    hp = (not secret(hp)) and hp or nil,
    hpMax = (not secret(mx)) and mx or nil,
  })
end

local function recent(seconds)
  local now = GetTime()
  local out = {}
  for i = 1, RING do
    local s = ring[i]
    if s and now - s.t <= seconds then out[#out + 1] = s end
  end
  table.sort(out, function(a, b) return a.t < b.t end)
  return out
end

local function cooldownReady(info, start, dur)
  return (not info.isActive) or (not start) or start == 0 or (dur and dur <= 1.5)
end

local function defensiveLabel(id)
  local label = ns.SpellName(id)
  if not label or label == ("Spell" .. tostring(id)) then
    label = DEFENSIVE_NAMES[id] or label
  end
  return label or DEFENSIVE_NAMES[id] or "Defensive"
end

local function readyDefensives()
  local ready, hidden = {}, false
  local _, class = UnitClass("player")
  if secret(class) then return ready, true, class end
  local list = DEFENSIVES[class]
  if not list then return ready, false, class end
  for _, id in ipairs(list) do
    local known = true
    if C_SpellBook and C_SpellBook.IsSpellKnown then
      local ok, v = pcall(C_SpellBook.IsSpellKnown, id)
      known = ok and not secret(v) and v
    end
    if known and C_Spell and C_Spell.GetSpellCooldown then
      local ok, info = pcall(C_Spell.GetSpellCooldown, id)
      if not ok or secret(info) then
        hidden = true
      elseif type(info) == "table" then
        local start, dur = info.startTime, info.duration
        if secret(start) or secret(dur) then
          hidden = true
        elseif cooldownReady(info, start, dur) then
          ready[#ready + 1] = defensiveLabel(id)
        end
      end
    end
  end
  return ready, hidden, class
end

local function recapHas()
  if not (C_DeathRecap and C_DeathRecap.HasRecapEvents) then return false end
  local ok, has = pcall(C_DeathRecap.HasRecapEvents)
  if not ok then return false end
  if secret(has) then return true end
  return has and true or false
end

local function recapKey()
  if C_DeathRecap and C_DeathRecap.GetRecapEvents then
    local ok, events = pcall(C_DeathRecap.GetRecapEvents)
    if ok and type(events) == "table" and not secret(events) and events[1] then
      local ev = events[1]
      if type(ev) == "table" and not secret(ev) then
        local t = ev.timestamp or ev.deathTime
        if t ~= nil and not secret(t) then return tostring(t) end
      end
    end
  end
  if ns._recapDeathTime ~= nil and not secret(ns._recapDeathTime) then
    return tostring(ns._recapDeathTime)
  end
  return nil
end

local function eventKind(ev)
  local name = ev.event
  if name ~= nil and not secret(name) and type(name) == "string" then
    if name == "HEAL" or name == "SPELL_HEAL" or name == "SPELL_PERIODIC_HEAL" then return "heal" end
    if name == "SWING_DAMAGE" then return "melee" end
    if name == "RANGE_DAMAGE" then return "ranged" end
    if name == "SPELL_PERIODIC_DAMAGE" then return "periodic" end
    if name == "ENVIRONMENTAL_DAMAGE" then return "environment" end
    if name:find("HEAL", 1, true) then return "heal" end
    if name:find("PERIODIC", 1, true) then return "periodic" end
    if name:find("SWING", 1, true) then return "melee" end
    if name:find("RANGE", 1, true) then return "ranged" end
    if name:find("ENVIRONMENT", 1, true) then return "environment" end
  end
  return "spell"
end

local function spellLabel(ev)
  if ev.spellName ~= nil then return ev.spellName end
  if ev.spellId ~= nil and not secret(ev.spellId) then
    return ns.SpellName(ev.spellId) or ev.spellId
  end
  if ev.spellID ~= nil and not secret(ev.spellID) then
    return ns.SpellName(ev.spellID) or ev.spellID
  end
  if ev.spellId ~= nil then return ev.spellId end
  return ev.event
end

local function sourceName(ev)
  if ev.sourceName ~= nil then return ev.sourceName end
  if ev.srcName ~= nil then return ev.srcName end
  return ev.who
end

local function plainOrNil(v)
  if v ~= nil and not secret(v) then return v end
  return nil
end

local function recapIcon(ev)
  if ev.spellId ~= nil and not secret(ev.spellId) then return ns.SpellIcon(ev.spellId) end
  if ev.spellID ~= nil and not secret(ev.spellID) then return ns.SpellIcon(ev.spellID) end
  return nil
end

local function recapRow(ev, kind)
  return {
    t = plainOrNil(ev.timestamp),
    name = spellLabel(ev),
    who = sourceName(ev),
    amount = ev.amount,
    overkill = ev.overkill,
    school = plainOrNil(ev.school),
    crit = plainOrNil(ev.critical),
    glance = plainOrNil(ev.glancing),
    crush = plainOrNil(ev.crushing),
    absorb = ev.absorbed or ev.absorb,
    resist = ev.resisted or ev.resist,
    block = ev.blocked or ev.block,
    kind = kind,
    hp = ev.currentHP,
    hpBefore = ev.healthBefore,
    icon = recapIcon(ev),
    sourceGUID = plainOrNil(ev.sourceGUID),
    playerSource = ev.sourceIsPlayer,
    sourceClass = plainOrNil(ev.sourceClass) or plainOrNil(ev.class),
  }
end

local function readBlizzardRecap()
  if not ns.On("deathRecap") then return nil end
  if not (C_DeathRecap and C_DeathRecap.GetRecapEvents) then return nil end
  if not recapHas() then return nil end
  local ok, events = pcall(C_DeathRecap.GetRecapEvents)
  if not ok or secret(events) or type(events) ~= "table" then return nil end
  local rows = {}
  for i = 1, #events do
    local ev = events[i]
    if type(ev) == "table" and not secret(ev) then
      local kind = eventKind(ev)
      rows[#rows + 1] = recapRow(ev, kind)
    end
  end
  if #rows == 0 then return nil end
  local timed = true
  for i = 1, #rows do
    if rows[i].t == nil then timed = false break end
  end
  if timed then
    table.sort(rows, function(a, b) return a.t < b.t end)
  end
  return rows
end

local function killingBlow(rows)
  local lastDmg, lastOver = nil, nil
  for i = 1, #rows do
    local row = rows[i]
    if row.kind ~= "heal" then
      lastDmg = row
      local over = plainNumber(row.overkill)
      if over and over > 0 then lastOver = row end
    end
  end
  return lastOver or lastDmg
end

local function healthAfter(row, prevAfter)
  local hp = row.hp
  if hp == nil or secret(hp) then return nil end
  local n = tonumber(hp)
  if not n then return nil end
  local amount = plainNumber(row.amount)
  -- If the recap stored health from before the hit, show health after the hit.
  if row.hpBefore and not secret(row.hpBefore) then
    if amount then
      if row.kind == "heal" then return n + amount end
      return math.max(0, n - amount)
    end
  end
  if prevAfter and amount and not secret(prevAfter) then
    if n == prevAfter then
      if row.kind == "heal" then return n + amount end
      return math.max(0, n - amount)
    end
  end
  return n
end

local function kindWord(kind)
  if kind == "heal" then return "Heal" end
  if kind == "melee" then return "Melee" end
  if kind == "ranged" then return "Ranged" end
  if kind == "periodic" then return "Periodic" end
  if kind == "environment" then return "Environment" end
  return "Spell"
end

local function flagBits(row)
  local bits = {}
  if row.crit then bits[#bits + 1] = "crit" end
  if row.glance then bits[#bits + 1] = "glance" end
  if row.crush then bits[#bits + 1] = "crush" end
  local over = plainNumber(row.overkill)
  if over and over > 0 then bits[#bits + 1] = "overkill " .. tostring(over) end
  local absorb = plainNumber(row.absorb)
  if absorb and absorb > 0 then bits[#bits + 1] = "absorb " .. tostring(absorb) end
  local resist = plainNumber(row.resist)
  if resist and resist > 0 then bits[#bits + 1] = "resist " .. tostring(resist) end
  local block = plainNumber(row.block)
  if block and block > 0 then bits[#bits + 1] = "block " .. tostring(block) end
  if #bits == 0 then return "" end
  return "  " .. table.concat(bits, " ")
end

local function paintSecretLine(font, row)
  local amount, name, who = row.amount, row.name, row.who
  local heal = row.kind == "heal"
  if amount ~= nil and name ~= nil and who ~= nil then
    font:SetFormattedText(heal and "+%s  %s  %s" or "-%s  %s  %s", amount, name, who)
  elseif amount ~= nil and name ~= nil then
    font:SetFormattedText(heal and "+%s  %s" or "-%s  %s", amount, name)
  elseif amount ~= nil and who ~= nil then
    font:SetFormattedText(heal and "+%s  %s" or "-%s  %s", amount, who)
  elseif amount ~= nil then
    font:SetFormattedText(heal and "+%s" or "-%s", amount)
  elseif name ~= nil and secret(name) then
    font:SetText(name)
  elseif who ~= nil and secret(who) then
    font:SetText(who)
  elseif name ~= nil and not secret(name) then
    font:SetText(tostring(name))
  else
    font:SetText(row.fallback or "")
  end
end

local function paintKill(font, recap)
  if recap.killWho ~= nil and secret(recap.killWho) then
    if recap.killSpell ~= nil then
      font:SetFormattedText("Killed by %s (%s)", recap.killWho, recap.killSpell)
    else
      font:SetFormattedText("Killed by %s", recap.killWho)
    end
    return
  end
  if recap.killSpell ~= nil and secret(recap.killSpell) then
    if recap.killWho ~= nil then
      font:SetFormattedText("Killed by %s (%s)", recap.killWho, recap.killSpell)
    else
      font:SetFormattedText("Killed by %s", recap.killSpell)
    end
    return
  end
  if recap.killAmount ~= nil and secret(recap.killAmount) then
    if recap.killWho ~= nil and recap.killSpell ~= nil then
      font:SetFormattedText("Killed by %s (%s) %s", recap.killWho, recap.killSpell, recap.killAmount)
    elseif recap.killSpell ~= nil then
      font:SetFormattedText("Killed by %s %s", recap.killSpell, recap.killAmount)
    else
      font:SetFormattedText("%s", recap.killAmount)
    end
    return
  end
  font:SetText(recap.sentence or "You died.")
end

local function inBattleground()
  if GetInstanceInfo then
    local _, kind = GetInstanceInfo()
    if kind == "pvp" or kind == "arena" then return true end
  end
  return false
end

local function playerKill(rows)
  if inBattleground() then return true end
  for i = 1, #(rows or {}) do
    local row = rows[i]
    if row.playerSource and not secret(row.playerSource) and row.playerSource then return true end
    local guid = row.sourceGUID
    if type(guid) == "string" and guid:find("^Player%-") then return true end
  end
  if UnitExists and UnitExists("target") and UnitIsPlayer then
    local p = UnitIsPlayer("target")
    if not secret(p) and p then return true end
  end
  return false
end

local function addTaken(s, attackers, spells)
  if secret(s.amount) or not tonumber(s.amount) then return nil end
  local n = tonumber(s.amount)
  local who = plainString(s.who) or "?"
  attackers[who] = (attackers[who] or 0) + n
  local spell = plainString(s.name) or "Hit"
  local slot = spells[spell] or { hits = 0, crits = 0, max = 0, sum = 0 }
  slot.hits = slot.hits + 1
  if s.crit then slot.crits = slot.crits + 1 end
  if n > slot.max then slot.max = n end
  slot.sum = slot.sum + n
  spells[spell] = slot
  return n
end

local function summarize(rows, deathAt)
  local taken, hits, crits, biggest = 0, 0, 0, 0
  local plain = true
  local first, last = nil, nil
  local attackers = {}
  local spells = {}
  local periodic = false
  for i = 1, #rows do
    local s = rows[i]
    if s.t then
      first = first or s.t
      last = s.t
    end
    if s.kind ~= "heal" then
      hits = hits + 1
      if s.crit then crits = crits + 1 end
      if s.kind == "periodic" then periodic = true end
      local n = addTaken(s, attackers, spells)
      if n then
        taken = taken + n
        if n > biggest then biggest = n end
      else
        plain = false
      end
    end
  end
  local window = 0
  if first and last then window = math.max(0.1, (deathAt or last) - first) end
  if window == 0 and #rows > 0 then window = 1 end
  local enemyN = 0
  local top = {}
  for who, amt in pairs(attackers) do
    enemyN = enemyN + 1
    top[#top + 1] = { who = who, amount = amt }
  end
  table.sort(top, function(a, b) return a.amount > b.amount end)
  local spellList = {}
  for name, slot in pairs(spells) do
    spellList[#spellList + 1] = {
      name = name, hits = slot.hits, crits = slot.crits, max = slot.max,
      avg = slot.hits > 0 and (slot.sum / slot.hits) or 0, total = slot.sum,
    }
  end
  table.sort(spellList, function(a, b) return a.total > b.total end)
  return {
    plain = plain, taken = taken, hits = hits, crits = crits, biggest = biggest,
    window = window, enemies = enemyN, dps = window > 0 and (taken / window) or 0,
    top = top, spells = spellList, periodic = periodic,
  }
end

local function notesFor(stats, kill, remain)
  if not ns.On("deathNotes") then return "" end
  local notes = {}
  if stats.plain and stats.window > 0 and stats.window <= 2.5 and stats.taken > 0 then
    notes[#notes + 1] = "A burst of damage landed in a short window."
  end
  if stats.enemies and stats.enemies >= 2 then
    notes[#notes + 1] = "Several attackers hit during the death window."
  end
  if stats.periodic then
    notes[#notes + 1] = "Periodic damage was part of the death."
  end
  local killAmt = kill and plainNumber(kill.amount)
  if killAmt and remain and remain > 0 and killAmt > remain * 1.5 then
    notes[#notes + 1] = "The killing blow was much larger than the remaining health."
  end
  return table.concat(notes, " ")
end

local function meterFight()
  if not (C_DamageMeter and Enum and Enum.DamageMeterType and Enum.DamageMeterSessionType) then
    return nil
  end
  local guid = UnitGUID and UnitGUID("player")
  if secret(guid) then guid = nil end
  local session = Enum.DamageMeterSessionType.Current
  local function read(kind)
    local ok, data = pcall(C_DamageMeter.GetCombatSessionSourceFromType,
      session, Enum.DamageMeterType[kind], guid)
    if not ok or data == nil or secret(data) then return nil end
    if type(data) ~= "table" then return nil end
    if secret(data.totalAmount) then return nil, true end
    return plainNumber(data.totalAmount)
  end
  local dmg, dHidden = read("DamageDone")
  local heal, hHidden = read("HealingDone")
  if dHidden or hHidden then return { hidden = true } end
  if dmg == nil and heal == nil then return nil end
  return { damage = dmg or 0, healing = heal or 0 }
end

local function rememberDeath(recap)
  if not ns.On("deathHistory") then return end
  if not ns.db then return end
  ns.db.deaths = ns.db.deaths or {}
  local row = {
    when = recap.when,
    sentence = (recap.sentence ~= nil and not secret(recap.sentence) and recap.sentence) or "You died.",
    recap = recap.saved,
  }
  if recap.killWho ~= nil and not secret(recap.killWho) then row.who = recap.killWho end
  if recap.killSpell ~= nil and not secret(recap.killSpell) then row.spell = recap.killSpell end
  table.insert(ns.db.deaths, 1, row)
  while #ns.db.deaths > HISTORY_CAP do ns.db.deaths[#ns.db.deaths] = nil end
end

local function classToken(v)
  local s = plainString(v)
  if not s then return nil end
  local up = string.upper(s)
  if CLASS_LABEL[up] then return up end
  for token, label in pairs(CLASS_LABEL) do
    if label == s then return token end
  end
  return nil
end

local function killerClassOf(kill, rows)
  if kill and kill.sourceClass then
    local token = classToken(kill.sourceClass)
    if token then return token end
  end
  for i = 1, #(rows or {}) do
    local token = classToken(rows[i].sourceClass)
    if token then return token end
  end
  local who = kill and plainString(kill.who)
  if who and UnitExists and UnitName and UnitClass then
    local units = { "target", "focus", "mouseover" }
    for i = 1, 40 do units[#units + 1] = "nameplate" .. i end
    for i = 1, #units do
      if UnitExists(units[i]) then
        local name = UnitName(units[i])
        if name ~= nil and not secret(name) and name == who then
          local _, class = UnitClass(units[i])
          local token = classToken(class)
          if token then return token end
        end
      end
    end
  end
  return nil
end

local function classNoteFor(kill, rows)
  local token = killerClassOf(kill, rows)
  if not token then
    return "Killer class: unknown."
  end
  local label = CLASS_LABEL[token] or token
  local counter = CLASS_COUNTER[token] or "Use your ready defensive and reset the fight."
  return "Killer class: " .. label .. ". Counter: " .. counter
end

local function lastHealthPct(rows, maxHealth)
  local pct
  for i = 1, #(rows or {}) do
    local row = rows[i]
    if row.pct then pct = row.pct end
  end
  if pct then return pct end
  if maxHealth and not secret(maxHealth) and maxHealth > 0 then
    local hp = UnitHealth and UnitHealth("player")
    if hp ~= nil and not secret(hp) then return (tonumber(hp) or 0) / maxHealth * 100 end
  end
  return nil
end

local function killerSeenBefore(who)
  if not ns.On("deathHistory") then return false end
  local name = plainString(who)
  if not name then return false end
  local list = ns.db and ns.db.deaths or {}
  for i = 1, #list do
    if list[i].who == name then return true end
  end
  return false
end

local function ensure()
  if win then return win end
  win = CreateFrame("Frame", "EavesDropForeverDeath", UIParent, "BackdropTemplate")
  win:SetSize(520, 680)
  win:SetPoint("CENTER", 0, 40)
  win:SetFrameStrata("DIALOG")
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", win.StopMovingOrSizing)
  win:Hide()
  if ns.BindFrame then
    ns.BindFrame(win, { id = "death", locked = function() return ns.Profile().locked end })
  end
  if win.SetBackdrop then
    win:SetBackdrop({
      bgFile = "Interface\\Buttons\\WHITE8X8",
      edgeFile = "Interface\\Buttons\\WHITE8X8",
      edgeSize = 1,
    })
  end
  local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -14)
  title:SetText("You died")
  win.title = title
  local meta = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  meta:SetPoint("TOPRIGHT", -36, -16)
  win.meta = meta
  local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  local strip = CreateFrame("StatusBar", nil, win)
  strip:SetPoint("TOPLEFT", 16, -36)
  strip:SetPoint("TOPRIGHT", -16, -36)
  strip:SetHeight(10)
  if ns.TrackBar then ns.TrackBar(strip) elseif strip.SetStatusBarTexture then strip:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8") end
  strip:SetMinMaxValues(0, 100)
  strip:SetValue(100)
  win.healthStrip = strip
  local stripText = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  stripText:SetPoint("TOPRIGHT", -16, -48)
  win.healthStripText = stripText
  local kill = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  kill:SetPoint("TOPLEFT", 16, -62)
  kill:SetPoint("RIGHT", -16, 0)
  kill:SetJustifyH("LEFT")
  win.kill = kill
  local classNote = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  classNote:SetPoint("TOPLEFT", 16, -84)
  classNote:SetPoint("RIGHT", -16, 0)
  classNote:SetJustifyH("LEFT")
  if classNote.SetWidth then classNote:SetWidth(488) end
  if classNote.SetHeight then classNote:SetHeight(32) end
  win.classNote = classNote
  local summary = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  summary:SetPoint("TOPLEFT", 16, -112)
  summary:SetPoint("RIGHT", -16, 0)
  summary:SetJustifyH("LEFT")
  if summary.SetHeight then summary:SetHeight(88) end
  win.summary = summary
  local extra = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  extra:SetPoint("TOPLEFT", 16, -214)
  extra:SetPoint("RIGHT", -16, 0)
  extra:SetJustifyH("LEFT")
  if extra.SetHeight then extra:SetHeight(96) end
  win.extra = extra
  local ready = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ready:SetPoint("TOPLEFT", 16, -316)
  ready:SetPoint("RIGHT", -16, 0)
  ready:SetJustifyH("LEFT")
  win.ready = ready
  local scroll = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 12, -340)
  scroll:SetPoint("BOTTOMRIGHT", -30, 14)
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(470, 400)
  scroll:SetScrollChild(child)
  win.child = child
  win.lines = {}
  win.spells = {}
  if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "EavesDropForeverDeath" end
  return win
end

local function applyLook()
  if not win then return end
  local p = ns.Profile() or {}
  local t = theme()
  local scale = tonumber(p.deathSize) or 1
  local opacity = tonumber(p.deathOpacity) or 0.94
  win:SetScale(scale)
  if win.SetBackdropColor then
    win:SetBackdropColor(t.bg[1], t.bg[2], t.bg[3], opacity)
    win:SetBackdropBorderColor(t.accent[1], t.accent[2], t.accent[3], 1)
  end
  if win.title then win.title:SetTextColor(0.95, 0.35, 0.3) end
end

local function paintHit(line, row)
  if row.text ~= nil and not secret(row.amount) and not secret(row.name) and not secret(row.who) then
    line.text:SetText(row.text)
  elseif secret(row.amount) or secret(row.name) or secret(row.who) then
    paintSecretLine(line.text, row)
  elseif row.amount ~= nil then
    paintSecretLine(line.text, row)
  else
    line.text:SetText(row.fallback or "")
  end
end

local function paintHealth(f, pct)
  if not f.healthStrip then return end
  if pct == nil then
    f.healthStrip:Hide()
    if f.healthStripText then f.healthStripText:SetText("") end
    return
  end
  f.healthStrip:Show()
  f.healthStrip:SetMinMaxValues(0, 100)
  f.healthStrip:SetValue(pct)
  local g = pct / 100
  if f.healthStrip.SetStatusBarColor then
    f.healthStrip:SetStatusBarColor(1 - g, g, 0.15, 1)
  end
  if f.healthStripText then
    f.healthStripText:SetText(math.floor(pct + 0.5) .. "%")
  end
end

local function paint(recap)
  local f = ensure()
  applyLook()
  local zone = GetZoneText and GetZoneText() or ""
  if secret(zone) then zone = "" end
  f.meta:SetText((recap.when or "") .. "  " .. zone)
  paintKill(f.kill, recap)
  if f.classNote then f.classNote:SetText(recap.classNote or "") end
  f.summary:SetText(recap.summary or "")
  f.extra:SetText(recap.extra or "")
  f.ready:SetText(recap.readyText or "")
  paintHealth(f, recap.healthPct)
  local child = f.child
  for i = 1, math.max(#f.lines, #recap.rows) do
    local line = f.lines[i]
    if not line then
      line = CreateFrame("Frame", nil, child)
      line:SetSize(460, 22)
      line.icon = line:CreateTexture(nil, "ARTWORK")
      line.icon:SetSize(16, 16)
      line.icon:SetPoint("LEFT", 36, 0)
      line.text = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      line.text:SetPoint("LEFT", line.icon, "RIGHT", 4, 0)
      line.text:SetPoint("RIGHT", -120, 0)
      line.text:SetJustifyH("LEFT")
      line.bar = CreateFrame("StatusBar", nil, line)
      line.bar:SetSize(56, 8)
      line.bar:SetPoint("RIGHT", -4, 0)
      if ns.TrackBar then ns.TrackBar(line.bar) else line.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8") end
      line.pct = line:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
      line.pct:SetPoint("RIGHT", line.bar, "LEFT", -2, 0)
      line.rel = line:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
      line.rel:SetPoint("LEFT", 2, 0)
      f.lines[i] = line
    end
    local row = recap.rows[i]
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", 0, -(i - 1) * 22)
    if not row then
      line:Hide()
    else
      line:Show()
      line.rel:SetText(row.rel or "")
      if row.icon then
        line.icon:SetTexture(row.icon)
        line.icon:Show()
        line.text:ClearAllPoints()
        line.text:SetPoint("LEFT", line.icon, "RIGHT", 4, 0)
        line.text:SetPoint("RIGHT", -120, 0)
      else
        line.icon:Hide()
        line.text:ClearAllPoints()
        line.text:SetPoint("LEFT", 36, 0)
        line.text:SetPoint("RIGHT", -120, 0)
      end
      paintHit(line, row)
      line.text:SetTextColor(row.r or 1, row.g or 1, row.b or 1)
      if row.pct then
        line.bar:SetMinMaxValues(0, 100)
        line.bar:SetValue(row.pct)
        local g = row.pct / 100
        line.bar:SetStatusBarColor(1 - g, g, 0.15)
        line.pct:SetText(math.floor(row.pct + 0.5) .. "%")
        line.bar:Show()
      else
        line.bar:Hide()
        line.pct:SetText("")
      end
    end
  end
  child:SetHeight(math.max(40, #recap.rows * 22))
  f:Show()
  if ns.On("deathSound") and PlaySound then pcall(PlaySound, 8959) end
end

local function rowRel(s, killAt, deathAt)
  if s.t and killAt and not secret(s.t) and not secret(killAt) then
    return string.format("%.1fs", math.max(0, killAt - s.t))
  end
  if s.t and deathAt then return string.format("%+.1fs", s.t - deathAt) end
  return ""
end

local function rowText(s)
  if secret(s.amount) or secret(s.name) or secret(s.who) or not tonumber(s.amount) then return nil end
  local label = (s.name ~= nil and tostring(s.name)) or kindWord(s.kind)
  if type(s.name) ~= "string" and s.name ~= nil then label = kindWord(s.kind) end
  local who = (s.who ~= nil and ("  " .. tostring(s.who))) or ""
  local prefix = s.kind == "heal" and "+" or "-"
  return prefix .. (Logic.Abbreviate(s.amount, "short") or s.amount) .. "  "
    .. kindWord(s.kind) .. "  " .. label .. who .. flagBits(s)
end

local function rowPct(s, after, maxHealth)
  if after and maxHealth and not secret(after) and not secret(maxHealth) and maxHealth > 0 then
    return after / maxHealth * 100
  end
  if s.hp and s.hpMax and not secret(s.hp) and not secret(s.hpMax) and s.hpMax > 0 then
    return s.hp / s.hpMax * 100
  end
  return nil
end

local function paintRows(src, deathAt, maxHealth)
  local painted = {}
  local prevAfter = nil
  local killAt = deathAt
  local kill = killingBlow(src)
  if kill and kill.t then killAt = kill.t end
  for i = 1, #src do
    local s = src[i]
    local rel = rowRel(s, killAt, deathAt)
    local r, g, b = 1, 0.35, 0.3
    if s.kind == "heal" then r, g, b = 0.35, 0.9, 0.4 end
    local text = rowText(s)
    local after = healthAfter(s, prevAfter)
    if after then prevAfter = after end
    local pct = rowPct(s, after, maxHealth)
    painted[#painted + 1] = {
      rel = rel, text = text, amount = s.amount, name = s.name, who = s.who, kind = s.kind,
      icon = s.icon, r = r, g = g, b = b, pct = pct,
      fallback = kindWord(s.kind),
    }
  end
  return painted
end

local function recordedRows(seconds)
  local rows = recent(seconds or 12)
  local out = {}
  for i = 1, #rows do
    local s = rows[i]
    out[#out + 1] = {
      t = s.t, name = s.name, who = s.who, amount = s.amount, kind = s.kind == "heal" and "heal"
        or (s.periodic and "periodic" or "spell"),
      crit = s.crit, icon = s.icon, hp = s.hp, hpMax = s.hpMax, school = s.school,
    }
  end
  return out
end

local function buildSummaryText(stats, recapMissing, meter, earlier, playerKillFlag, notes, advice, again, fromMeter)
  local lines = {}
  if recapMissing then
    lines[#lines + 1] = "The game recap was not available."
  end
  if fromMeter then
    lines[#lines + 1] = "The totals came from the meter."
  end
  if stats.plain then
    lines[#lines + 1] = string.format(
      "Damage taken %s over %.1fs from %d enemies, %s per second. Biggest hit %s, crits %d.",
      Logic.Abbreviate(stats.taken, "comma") or "0",
      stats.window or 0, stats.enemies or 0,
      Logic.Abbreviate(stats.dps, "short") or "0",
      Logic.Abbreviate(stats.biggest, "short") or "0",
      stats.crits or 0)
  else
    lines[#lines + 1] = "Damage totals are hidden by the game."
  end
  if meter and meter.hidden then
    lines[#lines + 1] = "Fight damage and healing are hidden."
  elseif meter then
    local bit = string.format("Your fight: damage %s, healing %s.",
      Logic.Abbreviate(meter.damage, "short") or "0",
      Logic.Abbreviate(meter.healing, "short") or "0")
    if earlier then bit = bit .. " Includes an earlier part of the same fight." end
    lines[#lines + 1] = bit
  end
  if playerKillFlag == false then
    lines[#lines + 1] = "Not a player kill."
  end
  if again then
    lines[#lines + 1] = "This killer has killed you before."
  end
  if notes and notes ~= "" then lines[#lines + 1] = notes end
  if advice and advice ~= "" then lines[#lines + 1] = advice end
  return table.concat(lines, "\n")
end

local function extraText(stats, kill)
  if not stats.plain then return "" end
  local bits = {}
  if stats.top[1] then
    bits[#bits + 1] = "Top attackers:"
    for i = 1, math.min(3, #stats.top) do
      bits[#bits + 1] = string.format("  %s  %s", stats.top[i].who,
        Logic.Abbreviate(stats.top[i].amount, "short") or "")
    end
  end
  local killer = kill and plainString(kill.who)
  if killer then
    bits[#bits + 1] = "Killer spells:"
    for i = 1, math.min(4, #stats.spells) do
      local sp = stats.spells[i]
      if openSpell == sp.name then
        bits[#bits + 1] = string.format("  %s  hits %d  crits %d  max %s  avg %s",
          sp.name, sp.hits, sp.crits,
          Logic.Abbreviate(sp.max, "short") or "",
          Logic.Abbreviate(sp.avg, "short") or "")
      else
        bits[#bits + 1] = "  " .. sp.name
      end
    end
  end
  return table.concat(bits, "\n")
end

local function savedCopy(recap)
  local rows = {}
  for i = 1, #(recap.rows or {}) do
    local r = recap.rows[i]
    rows[i] = {
      rel = r.rel, text = r.text, kind = r.kind, pct = r.pct,
      amount = (r.amount ~= nil and not secret(r.amount)) and r.amount or nil,
      name = plainString(r.name), who = plainString(r.who),
    }
  end
  return {
    when = recap.when, sentence = recap.sentence, summary = recap.summary,
    extra = recap.extra, readyText = recap.readyText, classNote = recap.classNote,
    healthPct = recap.healthPct, rows = rows,
    killWho = plainString(recap.killWho), killSpell = plainString(recap.killSpell),
  }
end

local function recapMaxHealth()
  if C_DeathRecap and C_DeathRecap.GetRecapMaxHealth then
    local ok, mx = pcall(C_DeathRecap.GetRecapMaxHealth)
    if ok and not secret(mx) then return mx end
  end
  local mx = UnitHealthMax and UnitHealthMax("player")
  if mx ~= nil and not secret(mx) then return mx end
  return nil
end

function ns.ShowDeathRecap(opts)
  opts = opts or {}
  if not ns.On("deathRecap") then
    if win then win:Hide() end
    return
  end
  local deathAt = GetTime()
  local official = readBlizzardRecap()
  local recapMissing = not official
  local src = official or recordedRows(12)
  local maxHealth = recapMaxHealth()
  local kill = killingBlow(src)
  local stats = summarize(src, deathAt)
  local remain = nil
  if kill and maxHealth then
    local after = healthAfter(kill, nil)
    remain = after
  end
  local meter = meterFight()
  local earlier = ns.SegmentEarlier and ns.SegmentEarlier() or false
  local pk = playerKill(src)
  local again = kill and killerSeenBefore(kill.who)
  local notes = notesFor(stats, kill, remain)
  local advice = ""
  if ns.On("deathAdvice") then
    local _, class = UnitClass("player")
    if not secret(class) and CLASS_ADVICE[class] then advice = CLASS_ADVICE[class] end
  end
  local ready, hidden = readyDefensives()
  local readyText
  if hidden and #ready == 0 then
    readyText = "Ready at death: cooldowns are hidden right now."
  elseif #ready == 0 then
    readyText = "Ready at death: none of the tracked defensives were ready."
  else
    readyText = "Ready at death: " .. table.concat(ready, ", ")
  end

  local recap = {
    when = date("%H:%M:%S"),
    rows = paintRows(src, deathAt, maxHealth),
    recorded = src,
  }
  if kill then
    recap.killWho = kill.who
    recap.killSpell = kill.name
    recap.killAmount = kill.amount
    local sentence = Logic.DeathSentence({
      name = kill.name, who = kill.who, amount = kill.amount, school = kill.school,
    })
    if sentence then recap.sentence = sentence end
    if plainString(kill.who) then revenge = kill.who end
  else
    recap.sentence = "You died."
  end
  recap.summary = buildSummaryText(stats, recapMissing, meter, earlier, pk, notes, advice, again, opts.fromMeter)
  recap.extra = extraText(stats, kill)
  recap.readyText = readyText
  recap.classNote = classNoteFor(kill, src)
  recap.healthPct = lastHealthPct(recap.rows, maxHealth)
  recap.saved = savedCopy(recap)
  rememberDeath(recap)
  lastDeath = recap
  lastShownKey = recapKey() or lastShownKey
  paint(recap)
end

function ns.ShowSavedDeath(index)
  local list = ns.DeathHistory()
  local row = list[index or 1]
  if not row then return end
  if row.recap then
    lastDeath = row.recap
    paint(row.recap)
  else
    ns.ShowDeathRecap()
  end
end

function ns.DeathHistory()
  return (ns.db and ns.db.deaths) or {}
end

function ns.LastDeath()
  return lastDeath
end

function ns.DeathVisible()
  local out = { shown = false, kill = nil, rows = {}, summary = nil }
  if not win or not win:IsShown() then return out end
  out.shown = true
  out.kill = win.kill and win.kill:GetText()
  out.killArgs = win.kill and win.kill.fmtArgs
  out.summary = win.summary and win.summary:GetText()
  out.extra = win.extra and win.extra:GetText()
  out.ready = win.ready and win.ready:GetText()
  out.classNote = win.classNote and win.classNote:GetText()
  out.healthStrip = win.healthStrip and win.healthStrip:IsShown()
  out.healthPct = win.healthStrip and win.healthStrip.value
  for i = 1, #(win.lines or {}) do
    local line = win.lines[i]
    if line:IsShown() then
      out.rows[#out.rows + 1] = {
        text = line.text and line.text:GetText(),
        args = line.text and line.text.fmtArgs,
        amount = line.text and line.text.secretAmount,
        rel = line.rel and line.rel:GetText(),
      }
    end
  end
  return out
end

function ns.RevengeTarget()
  return revenge
end

local function lockedCombat()
  if not InCombatLockdown then return false end
  local ok, v = pcall(InCombatLockdown)
  return ok and v and true or false
end

function ns.TargetRevenge()
  if not revenge then
    ns.Print("no revenge target.")
    return
  end
  if lockedCombat() then
    ns.Print("cannot target during combat.")
    return
  end
  if TargetUnit then
    -- Target by name only when the client allows targeting.
    pcall(TargetUnit, revenge)
  end
  ns.Print("revenge target " .. revenge)
end

function ns.OpenDeathSpell(name)
  openSpell = name
  if lastDeath then
    lastDeath.extra = lastDeath.extra
    paint(lastDeath)
  end
end

local frame = CreateFrame("Frame")

local lastDeathRow = 0
function ns.NoteOwnDeath()
  if not ns.On("deathRow") then return end
  local now = GetTime()
  if now - lastDeathRow < 2 then return end
  lastDeathRow = now
  local name = UnitName and UnitName("player")
  local word = "†You†"
  if name ~= nil and not secret(name) and type(name) == "string" then
    word = "†" .. name .. "†"
  elseif name ~= nil and secret(name) then
    word = "†You†"
  end
  local r, g, b = 0.7, 0.1, 0.1
  if UnitClass then
    local _, class = UnitClass("player")
    if not secret(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] then
      local c = RAID_CLASS_COLORS[class]
      r, g, b = c.r, c.g, c.b
    end
  end
  ns.Push({
    side = "mid", word = word, name = "Death", deathRow = true, colorKey = "death",
    r = r, g = g, b = b, stamp = ns.NowStamp(),
  })
end

function ns.SyncDeathEvents()
  local want = ns.On("deathRecap") or ns.On("deathRow")
  if want and not watching then
    frame:RegisterEvent("PLAYER_DEAD")
    pcall(frame.RegisterEvent, frame, "PLAYER_ALIVE")
    pcall(frame.RegisterEvent, frame, "PLAYER_UNGHOST")
    pcall(frame.RegisterEvent, frame, "DUEL_FINISHED")
    watching = true
  elseif (not want) and watching then
    frame:UnregisterEvent("PLAYER_DEAD")
    pcall(frame.UnregisterEvent, frame, "PLAYER_ALIVE")
    pcall(frame.UnregisterEvent, frame, "PLAYER_UNGHOST")
    pcall(frame.UnregisterEvent, frame, "DUEL_FINISHED")
    watching = false
    if win then win:Hide() end
  end
end

local function recapStale()
  local key = recapKey()
  if key and lastShownKey and key == lastShownKey then return true end
  return false
end

local function openWhenReady(attempt, serial)
  attempt = attempt or 1
  if serial and serial ~= deathSerial then return end
  if not ns.On("deathRecap") or not ns.On("deathAuto") then return end
  local ready = recapHas()
  if ready and recapStale() then
    ready = false
  end
  if ready or attempt >= WAIT_TRIES then
    ns.ShowDeathRecap()
    return
  end
  if C_Timer and C_Timer.After then
    C_Timer.After(WAIT * attempt, function() openWhenReady(attempt + 1, serial) end)
  else
    ns.ShowDeathRecap()
  end
end

local function reallyAlive()
  if UnitIsDeadOrGhost then
    local dead = UnitIsDeadOrGhost("player")
    if secret(dead) then return false end
    return not dead
  end
  if UnitIsDead then
    local dead = UnitIsDead("player")
    if secret(dead) then return false end
    return not dead
  end
  return false
end

frame:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_DEAD" then
    if ns.NoteOwnDeath then ns.NoteOwnDeath() end
  end
  if event == "PLAYER_DEAD" and ns.On("deathRecap") then
    deathSerial = deathSerial + 1
    if ns.On("deathAuto") then
      local serial = deathSerial
      if C_Timer and C_Timer.After then
        C_Timer.After(WAIT, function() openWhenReady(1, serial) end)
      else
        openWhenReady(1, serial)
      end
    end
  elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
    -- Release alone does not count as resurrection.
    if ns.On("deathHideRez") and reallyAlive() and win then
      win:Hide()
    end
  elseif event == "DUEL_FINISHED" and ns.On("deathRecap") and ns.On("deathDuel") then
    local dead = UnitIsDead and UnitIsDead("player")
    if not secret(dead) and not dead then
      ns.ShowDeathRecap({ fromMeter = true })
    end
  end
end)

ns.Listen("ED_LOGIN", ns.SyncDeathEvents)
ns.Listen("ED_PROFILE", function()
  ns.SyncDeathEvents()
  applyLook()
end)

function ns.DeathTest()
  ns.DeathRecord({ side = "left", key = 1, amount = 420, name = "Sinister Strike", who = "Riverpaw", school = 1, crit = false })
  ns.DeathRecord({ side = "left", key = 1, amount = 610, name = "Backstab", who = "Riverpaw", school = 1, crit = true })
  ns.DeathRecord({ side = "left", key = "heal", amount = 180, who = "Healer", icon = "Interface\\Icons\\Spell_Holy_FlashHeal" })
  ns.ShowDeathRecap()
end
