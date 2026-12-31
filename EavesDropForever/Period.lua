-- Periodic effect panel. One row per unit that currently has one of the
-- player's damage-over-time or heal-over-time effects. Off by default.
-- Separate from the combat feed. Does not read the combat log.
-- A secret name is drawn and is not compared, shortened, or used as a key.
local _, ns = ...
local Logic = ns.Logic
local secret = ns.Secret

local MAX_ROWS = 12
local MAX_SPELLS = 6
local TICK = 0.20
local GRACE = 0.75
local MISSING_HOLD = 3.0
local ROW_HOLD = 1.2
local WARN_AT = 3.0
local DEFAULT_LIFE = 18
local SAMPLE_LIFE = 9999

local panel, rows
local ticker
local watching = false
local built = false
local pendingBuild = false
local shownCount = 0
local moveMode = false
local units = {} -- array of unit records
local unitCount = 0
local seq = 0
local facts = {}
local pendingCast = nil
local bus = CreateFrame("Frame")

local function locked()
  if not InCombatLockdown then return false end
  local ok, v = pcall(InCombatLockdown)
  return ok and v and true or false
end

local function profile()
  if not ns.db or not ns.Profile then return {} end
  return ns.Profile() or {}
end

local function theme()
  if ns.ThemeColors then return ns.ThemeColors() end
  return { bg = { 0.07, 0.07, 0.08, 0.96 }, accent = { 0.78, 0.78, 0.8 }, text = { 0.92, 0.92, 0.93 } }
end

local function plainString(v)
  if v == nil or secret(v) or type(v) ~= "string" then return nil end
  return v
end

local function plainNumber(v)
  if v == nil or secret(v) then return nil end
  return tonumber(v)
end

local function plainGUID(unit)
  if not unit or secret(unit) or not UnitGUID then return nil end
  local guid = UnitGUID(unit)
  if guid == nil or secret(guid) or type(guid) ~= "string" then return nil end
  return guid
end

local function unitExists(unit)
  if not unit or secret(unit) or not UnitExists then return false end
  local exists = UnitExists(unit)
  if secret(exists) then return false end
  return exists and true or false
end

local function unitDead(unit)
  if not unitExists(unit) then return false end
  if UnitIsDead then
    local dead = UnitIsDead(unit)
    if not secret(dead) and dead then return true end
  end
  if UnitIsDeadOrGhost then
    local gone = UnitIsDeadOrGhost(unit)
    if not secret(gone) and gone then return true end
  end
  if UnitHealth then
    local hp = UnitHealth(unit)
    if not secret(hp) and hp == 0 then return true end
  end
  return false
end

local function unitName(unit)
  if not unitExists(unit) or not UnitName then return nil end
  return UnitName(unit)
end

local function isEnemy(unit)
  if not unit or unit == "player" or unit == "pet" then return false end
  if UnitCanAttack then
    local atk = UnitCanAttack("player", unit)
    if not secret(atk) then return atk and true or false end
  end
  if UnitIsFriend then
    local friend = UnitIsFriend("player", unit)
    if not secret(friend) then return not friend end
  end
  return true
end

local function isPlayerUnit(unit)
  if unit == "player" then return true end
  if UnitIsUnit then
    local same = UnitIsUnit(unit, "player")
    if not secret(same) and same then return true end
  end
  return false
end

local function paintValue(fs, value, fallback)
  if not fs then return end
  if value == nil then
    fs:SetText(fallback or "")
    return
  end
  if secret(value) then
    fs:SetText(value)
    return
  end
  fs:SetText(tostring(value))
end

local function visibleUnits()
  local list = { "player", "target", "focus", "mouseover", "pet" }
  for i = 1, 4 do list[#list + 1] = "party" .. i end
  for i = 1, 40 do list[#list + 1] = "nameplate" .. i end
  local out = {}
  for i = 1, #list do
    if unitExists(list[i]) then out[#out + 1] = list[i] end
  end
  return out
end

local function findUnitByGUID(guid)
  if not guid then return nil end
  local vis = visibleUnits()
  for i = 1, #vis do
    if plainGUID(vis[i]) == guid then return vis[i] end
  end
  return nil
end

local function namedUnit(plain)
  if not plain or plain == "" then return nil, false end
  local hits, last = 0, nil
  local vis = visibleUnits()
  for i = 1, #vis do
    local name = unitName(vis[i])
    if name ~= nil and not secret(name) and name == plain then
      hits = hits + 1
      last = vis[i]
    end
  end
  if hits == 1 then return last, false end
  if hits > 1 then return nil, true end
  return nil, false
end

local healGuess, damageGuess

local function resolveCastUnit(castName, role)
  -- Prefer a named dest when it can be told apart. Never guess among twins.
  -- A mouseover or focus cast lands on that unit when the name is unique.
  if castName == "mouseover" or castName == "focus" or castName == "target" or castName == "player" then
    if unitExists(castName) then return castName end
  end
  local plain = plainString(castName)
  local named, many = namedUnit(plain)
  if many then return nil end
  if named then return named end

  if role == "heal" then return healGuess() end
  return damageGuess(plain)
end

healGuess = function()
  if unitExists("mouseover") and not isEnemy("mouseover") then return "mouseover" end
  if unitExists("focus") and not isEnemy("focus") then return "focus" end
  if unitExists("target") and not isEnemy("target") then return "target" end
  return "player"
end

damageGuess = function(plain)
  if unitExists("mouseover") and isEnemy("mouseover") and not plain then return "mouseover" end
  if unitExists("focus") and isEnemy("focus") and not plain then return "focus" end
  if unitExists("target") then return "target" end
  if unitExists("mouseover") and isEnemy("mouseover") then return "mouseover" end
  if unitExists("focus") and isEnemy("focus") then return "focus" end
  return nil
end

local function parseFacts(id)
  if facts[id] then return facts[id] end
  local info = { periodic = false, trap = false }
  if C_Spell and C_Spell.GetSpellDescription then
    local ok, text = pcall(C_Spell.GetSpellDescription, id)
    if ok and type(text) == "string" and not secret(text) then
      local lower = string.lower(text)
      local heal = lower:find("heal", 1, true) ~= nil
      local damage = lower:find("damage", 1, true) ~= nil
      if heal and not damage then info.role = "heal"
      elseif damage then info.role = "damage"
      elseif heal then info.role = "heal" end
      local over = lower:match("over%s+(%d+%.?%d*)%s*sec")
      local dur = over or lower:match("for%s+(%d+%.?%d*)%s*sec")
      if dur then info.duration = tonumber(dur) end
      if lower:find("periodic", 1, true) or over then info.periodic = true end
      if lower:find("trap", 1, true) or lower:find("whoever", 1, true) then
        info.trap = true
      end
    end
  end
  facts[id] = info
  return info
end

local function learnedDuration(id)
  local learned = ns.db and ns.db.learned
  local slot = learned and learned[id]
  if type(slot) ~= "table" then return nil end
  return plainNumber(slot.duration)
end

local function durationFor(id)
  local info = parseFacts(id)
  local tip = plainNumber(info.duration)
  local learned = learnedDuration(id)
  if learned and (not tip or learned > tip) then return learned end
  if tip then return tip end
  return learned or DEFAULT_LIFE
end

local function findUnit(guid, token)
  for i = 1, unitCount do
    local u = units[i]
    if u then
      if guid and u.guid and u.guid == guid then return u end
      if (not guid) and token and u.token == token and not u.guid then return u end
    end
  end
  return nil
end

local function addUnit(token, guid, who, enemy)
  seq = seq + 1
  unitCount = unitCount + 1
  local u = {
    token = token,
    guid = guid,
    who = who,
    enemy = enemy and true or false,
    player = isPlayerUnit(token),
    seq = seq,
    spells = {},
    spellCount = 0,
    seenAura = false,
    holdUntil = nil,
  }
  units[unitCount] = u
  return u
end

local function dropUnitAt(index)
  table.remove(units, index)
  unitCount = unitCount - 1
end

local function findSpell(u, id)
  for i = 1, u.spellCount do
    if u.spells[i] and u.spells[i].id == id then return u.spells[i] end
  end
  return nil
end

local function applySpell(u, id, now, life, role)
  local spell = findSpell(u, id)
  local ends = now + life
  if spell then
    -- A later, longer application is not cut short by an earlier short one.
    if spell.ends and spell.ends > ends then ends = spell.ends end
    spell.started = now
    spell.duration = life
    spell.ends = ends
    spell.missing = false
    spell.missingAt = nil
    spell.role = role or spell.role
    u.holdUntil = nil
    return spell
  end
  if u.spellCount >= MAX_SPELLS then return nil end
  u.spellCount = u.spellCount + 1
  spell = {
    id = id,
    name = ns.SpellName and ns.SpellName(id) or ("Spell" .. tostring(id)),
    icon = ns.SpellIcon and ns.SpellIcon(id) or nil,
    started = now,
    duration = life,
    ends = ends,
    role = role,
    missing = false,
  }
  u.spells[u.spellCount] = spell
  u.holdUntil = nil
  return spell
end

local function trackCast(spellId, destName)
  if not ns.On("periodPanel") then return end
  if spellId == nil or secret(spellId) then return end
  local id = plainNumber(spellId) or spellId
  if secret(id) then return end
  local info = parseFacts(id)
  if info.trap then return end
  if not info.periodic and not info.duration then
    -- Still allow a learned duration to mark a known periodic spell.
    if not learnedDuration(id) then return end
  end
  local role = info.role or "damage"
  local p = profile()
  local token = resolveCastUnit(destName, role)
  if not token then return end
  if role == "heal" and isPlayerUnit(token) and p.periodSelf == false then return end
  if role == "heal" and not isPlayerUnit(token) and isEnemy(token) then return end
  local guid = plainGUID(token)
  local who = unitName(token)
  local u = findUnit(guid, token)
  if not u then
    u = addUnit(token, guid, who, isEnemy(token))
  else
    u.token = token
    if who ~= nil then u.who = who end
    u.enemy = isEnemy(token)
    u.player = isPlayerUnit(token)
  end
  applySpell(u, id, GetTime(), durationFor(id), role)
end

local function noteTick(entry)
  if not ns.On("periodPanel") or not entry then return end
  local id = entry.spellId
  if id == nil or secret(id) then return end
  id = plainNumber(id) or id
  local who = entry.who
  local token = nil
  if entry.side == "left" and entry.key == "heal" then
    token = "player"
  elseif plainString(who) then
    token = resolveCastUnit(who, entry.key == "heal" and "heal" or "damage")
  elseif unitExists("target") then
    token = "target"
  end
  if not token then return end
  local guid = plainGUID(token)
  local u = findUnit(guid, token)
  if not u then return end
  local spell = findSpell(u, id)
  if not spell then return end
  local now = GetTime()
  local span = now - (spell.started or now)
  if span > 0 then
    local observed = span + 1
    if observed > (spell.duration or 0) then
      spell.duration = observed
      spell.ends = (spell.started or now) + observed
    end
  end
end

function ns.PeriodNoteTick(entry)
  noteTick(entry)
end

local function readAuras(unit)
  if not unitExists(unit) then return nil, false end
  local found = {}
  local readable = false
  local function take(filter)
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
      for i = 1, 40 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
        if not ok or aura == nil then break end
        if secret(aura) then return false end
        readable = true
        if type(aura) == "table" then
          local fromPlayer = aura.isFromPlayerOrPlayerPet
          if secret(fromPlayer) then fromPlayer = nil end
          local source = aura.sourceUnit
          if secret(source) then source = nil end
          local mine = fromPlayer == true or source == "player" or source == "pet"
          local spellId = aura.spellId
          if mine and spellId ~= nil and not secret(spellId) then
            found[spellId] = aura
          end
        end
      end
    elseif UnitAura then
      for i = 1, 40 do
        local name, icon, _, _, duration, expiration, source, _, _, spellId = UnitAura(unit, i, filter)
        if name == nil then break end
        readable = true
        if not secret(spellId) and spellId and (source == "player" or source == "pet") then
          found[spellId] = {
            spellId = spellId, name = name, icon = icon,
            duration = duration, expirationTime = expiration, sourceUnit = source,
          }
        end
      end
    end
    return true
  end
  if take("HARMFUL|PLAYER") == false then return nil, false end
  if take("HELPFUL|PLAYER") == false then return nil, false end
  return found, readable
end

local function applyAuraTimes(spell, aura)
  local exp = aura.expirationTime
  local dur = aura.duration
  if exp ~= nil and not secret(exp) and tonumber(exp) then spell.ends = tonumber(exp) end
  if dur ~= nil and not secret(dur) and tonumber(dur) then spell.duration = tonumber(dur) end
  if aura.icon and not secret(aura.icon) then spell.icon = aura.icon end
end

local function syncAuras()
  local now = GetTime()
  for i = 1, unitCount do
    local u = units[i]
    if u and u.token and unitExists(u.token) then
      local live = findUnitByGUID(u.guid) or u.token
      if live and unitExists(live) then u.token = live end
      local auras, readable = readAuras(u.token)
      if readable then
        u.seenAura = true
        for s = 1, u.spellCount do
          local spell = u.spells[s]
          if spell and not spell.sample then
            local aura = auras and auras[spell.id]
            if aura then
              spell.missing = false
              spell.missingAt = nil
              spell.absentAt = nil
              applyAuraTimes(spell, aura)
              if aura.name ~= nil then spell.name = aura.name end
            else
              spell.absentAt = spell.absentAt or now
              if now - spell.absentAt >= GRACE then
                if not spell.missing then
                  spell.missing = true
                  spell.missingAt = now
                end
              end
            end
          end
        end
      end
    end
  end
end

local function dropDead()
  local i = 1
  while i <= unitCount do
    local u = units[i]
    local token = u and (findUnitByGUID(u.guid) or u.token)
    if u and token and unitDead(token) then
      dropUnitAt(i)
    else
      if u and token then u.token = token end
      i = i + 1
    end
  end
end

local function prune(now)
  local i = 1
  while i <= unitCount do
    local u = units[i]
    if not u then
      dropUnitAt(i)
    else
      local s = 1
      local live = 0
      while s <= u.spellCount do
        local spell = u.spells[s]
        local left = spell and Logic.Remain(spell.ends, now)
        local ended = spell and ((left ~= nil and left <= 0) or spell.missing)
        if spell and spell.sample then
          live = live + 1
          s = s + 1
        elseif ended then
          local endedAt = spell.ends or now
          if profile().periodMissing ~= false then
            spell.missing = true
            spell.missingAt = spell.missingAt or endedAt
            u.lastEnd = math.max(u.lastEnd or 0, spell.missingAt + MISSING_HOLD)
            if now - spell.missingAt > MISSING_HOLD then
              table.remove(u.spells, s)
              u.spellCount = u.spellCount - 1
            else
              live = live + 1
              s = s + 1
            end
          else
            u.lastEnd = math.max(u.lastEnd or 0, endedAt)
            table.remove(u.spells, s)
            u.spellCount = u.spellCount - 1
          end
        else
          live = live + 1
          s = s + 1
        end
      end
      if live == 0 then
        u.holdUntil = u.holdUntil or ((u.lastEnd or now) + ROW_HOLD)
        if now >= u.holdUntil then
          dropUnitAt(i)
        else
          i = i + 1
        end
      else
        u.holdUntil = nil
        i = i + 1
      end
    end
  end
end

local function allowed(u)
  local p = profile()
  if p.periodOnlyTarget then
    local guid = plainGUID("target")
    if u.guid and guid then return u.guid == guid end
    return u.token == "target"
  end
  if u.player then return p.periodPlayer ~= false end
  if u.enemy then return p.periodEnemies ~= false end
  return p.periodAllies ~= false
end

local function orderedUnits()
  local list = {}
  for i = 1, unitCount do
    local u = units[i]
    if u and allowed(u) then list[#list + 1] = u end
  end
  table.sort(list, function(a, b)
    if a.enemy ~= b.enemy then return a.enemy end
    return (a.seq or 0) < (b.seq or 0)
  end)
  return list
end

local function savePos()
  if not (panel and ns.Profile) then return end
  local point, _, rel, x, y = panel:GetPoint()
  -- Keep the top edge so the top does not move as rows come and go.
  local top = y
  if point and type(point) == "string" and point:find("BOTTOM", 1, true) then
    top = (y or 0) + (panel.GetHeight and panel:GetHeight() or 0)
  elseif point == "CENTER" or point == "LEFT" or point == "RIGHT" then
    top = (y or 0) + ((panel.GetHeight and panel:GetHeight() or 0) / 2)
  end
  ns.Profile().periodPos = { "TOP", rel or "CENTER", x or -280, top or 80 }
end

local function restorePos()
  if not panel then return end
  local pos = profile().periodPos or (ns.db and ns.db.periodPos)
  panel:ClearAllPoints()
  if pos then
    panel:SetPoint(pos[1] or "TOP", UIParent, pos[2] or "CENTER", pos[3] or -280, pos[4] or 80)
  else
    panel:SetPoint("TOP", UIParent, "CENTER", -280, 80)
  end
end

local function bindRow(row, unit)
  if not row or locked() then return end
  if not row.SetAttribute then return end
  pcall(row.SetAttribute, row, "type", "target")
  if unit and not secret(unit) and type(unit) == "string" then
    pcall(row.SetAttribute, row, "unit", unit)
    row.boundUnit = unit
  else
    pcall(row.SetAttribute, row, "unit", "none")
    row.boundUnit = nil
  end
end

local function lightNameplate(unit)
  if not unit or secret(unit) or type(unit) ~= "string" then return end
  ns.periodLit = unit
  ns.periodLitUntil = GetTime() + 3
  local plate
  if C_NamePlate and C_NamePlate.GetNamePlateForUnit then
    local ok, found = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if ok then plate = found end
  end
  if plate then
    plate.edLit = true
    if plate.CreateTexture and not plate.edGlow then
      local glow = plate:CreateTexture(nil, "OVERLAY")
      plate.edGlow = glow
      if glow.SetAllPoints then glow:SetAllPoints(plate) end
      if glow.SetColorTexture then glow:SetColorTexture(1, 0.82, 0.15, 0.45) end
    end
    if plate.edGlow and plate.edGlow.Show then plate.edGlow:Show() end
  end
end

local function clickRow(row)
  local p = profile()
  if p.periodClicks == false then return end
  local unit = row.unitToken
  if locked() then
    -- In combat a click must not reconfigure secure buttons, and must never
    -- target the unit this row showed earlier. Light the current nameplate.
    if unit and not secret(unit) and type(unit) == "string" then
      if row.boundUnit and row.boundUnit ~= unit then
        lightNameplate(unit)
        row.pointed = unit
      elseif not row.secure then
        lightNameplate(unit)
        row.pointed = unit
      end
      if p.periodMark and row.enemy and SetRaidTarget then
        pcall(SetRaidTarget, unit, 8)
        row.marked = true
      end
    end
    return
  end
  if unit and not secret(unit) and type(unit) == "string" and TargetUnit then
    pcall(TargetUnit, unit)
  end
end

local function armRowClick(row, token)
  if not row then return end
  local stale = locked() and row.boundUnit and token and row.boundUnit ~= token
  if row.overlay then
    if stale then
      row.overlay.unitToken = token
      row.overlay.enemy = row.enemy
      row.overlay.boundUnit = row.boundUnit
      row.overlay:Show()
      if row.overlay.EnableMouse then row.overlay:EnableMouse(true) end
      if row.EnableMouse then row:EnableMouse(false) end
    else
      row.overlay:Hide()
      if row.overlay.EnableMouse then row.overlay:EnableMouse(false) end
      if row.EnableMouse then row:EnableMouse(true) end
    end
  end
end

local function makeRow(parent, index)
  local row
  if not locked() then
    local ok, btn = pcall(CreateFrame, "Button", nil, parent, "SecureActionButtonTemplate")
    if ok and btn then row = btn end
  end
  if not row then
    row = CreateFrame("Button", nil, parent)
    row.insecure = true
  else
    row.secure = true
  end
  row:SetSize(268, 26)
  row:SetPoint("TOPLEFT", 8, -22 - (index - 1) * 28)
  if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp") end
  if row.secure then bindRow(row, nil) end
  row.portrait = row:CreateTexture(nil, "ARTWORK")
  row.portrait:SetSize(18, 18)
  row.portrait:SetPoint("LEFT", 0, 0)
  row.health = CreateFrame("StatusBar", nil, row)
  row.health:SetSize(40, 4)
  row.health:SetPoint("BOTTOMLEFT", row.portrait, "BOTTOMRIGHT", 4, 0)
  if ns.TrackBar then ns.TrackBar(row.health)
  elseif row.health.SetStatusBarTexture then
    row.health:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  end
  row.who = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.who:SetPoint("LEFT", 24, 4)
  row.who:SetWidth(70)
  row.who:SetJustifyH("LEFT")
  row.mark = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  row.mark:SetPoint("LEFT", 94, 4)
  row.mark:SetText("")
  row.icons = {}
  row.times = {}
  row.miss = {}
  for s = 1, MAX_SPELLS do
    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(16, 16)
    icon:SetPoint("LEFT", 108 + (s - 1) * 28, 2)
    icon:Hide()
    row.icons[s] = icon
    local cool = CreateFrame("Cooldown", nil, row)
    cool:SetSize(16, 16)
    cool:SetPoint("CENTER", icon, "CENTER")
    if cool.SetHideCountdownNumbers then cool:SetHideCountdownNumbers(true) end
    cool:Hide()
    row.cools = row.cools or {}
    row.cools[s] = cool
    local left = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    left:SetPoint("TOP", icon, "BOTTOM", 0, 0)
    row.times[s] = left
    local miss = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    miss:SetPoint("CENTER", icon, "CENTER", 0, 0)
    miss:SetText("")
    row.miss[s] = miss
  end
  -- Compatibility fields used by older visible-row checks: first spell.
  row.icon = row.icons[1]
  row.spell = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.spell:Hide()
  row.left = row.times[1]
  if row.HookScript then
    row:HookScript("OnClick", function(self) clickRow(self) end)
  elseif row.SetScript then
    row:SetScript("OnClick", function(self) clickRow(self) end)
  end
  -- Insecure overlay catches a combat click after the row's unit has changed,
  -- so the secure button cannot fire at the unit bound earlier.
  local overlay = CreateFrame("Button", nil, row)
  if overlay.SetAllPoints then overlay:SetAllPoints(row) end
  overlay:Hide()
  overlay:EnableMouse(false)
  overlay:SetScript("OnClick", function(self)
    self.unitToken = row.unitToken
    self.enemy = row.enemy
    self.boundUnit = row.boundUnit
    self.secure = false
    clickRow(self)
  end)
  row.overlay = overlay
  row:Hide()
  return row
end

local function applyChrome()
  if not panel then return end
  local p = profile()
  local t = theme()
  local opacity = tonumber(p.periodOpacity) or 0.9
  if panel.SetBackdrop then
    if p.periodBackground == false then
      panel:SetBackdrop(nil)
    else
      panel:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
      })
      panel:SetBackdropColor(t.bg[1], t.bg[2], t.bg[3], opacity)
      panel:SetBackdropBorderColor(t.accent[1], t.accent[2], t.accent[3], 0.85)
    end
  end
  if panel.title then
    panel.title:SetText(moveMode and "Periodic effects  (move)" or "Periodic effects")
    panel.title:SetTextColor(t.accent[1], t.accent[2], t.accent[3])
  end
  local rowsN = math.max(1, math.min(MAX_ROWS, tonumber(p.periodRows) or 8))
  local iconSize = math.max(10, math.min(28, tonumber(p.periodIcon) or 16))
  local step = math.max(36, iconSize + 18)
  panel:SetSize(math.max(284, 120 + 6 * step), 28 + rowsN * 28)
end

local function ensure()
  if built and panel then return panel end
  if locked() then
    pendingBuild = true
    return panel
  end
  local ok, frame = pcall(CreateFrame, "Frame", "EavesDropForeverPeriod", UIParent, "BackdropTemplate")
  panel = (ok and frame) or CreateFrame("Frame", "EavesDropForeverPeriod", UIParent)
  panel:SetSize(284, 28 + 8 * 28)
  panel:SetMovable(true)
  panel:EnableMouse(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", function(self)
    if locked() then return end
    if profile().periodLocked and not moveMode then return end
    self:StartMoving()
  end)
  panel:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    savePos()
    restorePos()
  end)
  if ns.BindFrame then
    ns.BindFrame(panel, {
      id = "period",
      locked = function()
        local p = profile()
        return (p.periodLocked or p.locked) and not moveMode
      end,
      onResize = function(_, h)
        local p = profile()
        p.periodRows = math.max(3, math.min(12, math.floor((h - 28) / 28)))
      end,
    })
  end
  panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  panel.title:SetPoint("TOPLEFT", 8, -6)
  panel.done = CreateFrame("Button", nil, panel)
  panel.done:SetSize(40, 14)
  panel.done:SetPoint("TOPRIGHT", -6, -4)
  panel.done.text = panel.done:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  panel.done.text:SetPoint("CENTER")
  panel.done.text:SetText("Done")
  panel.done:SetScript("OnClick", function() ns.PeriodMoveMode(false) end)
  panel.done:Hide()
  rows = {}
  for i = 1, MAX_ROWS do rows[i] = makeRow(panel, i) end
  panel.rows = rows
  panel:Hide()
  restorePos()
  built = true
  pendingBuild = false
  applyChrome()
  return panel
end

local function stopTicker()
  if ticker and ticker.Cancel then ticker:Cancel() end
  ticker = nil
end

local function hideAll()
  stopTicker()
  shownCount = 0
  ns.periodRows = 0
  if rows then
    for i = 1, #rows do rows[i]:Hide() end
  end
  if panel then panel:Hide() end
end

local function paintPortrait(row, unit)
  if not row.portrait then return end
  if unit and unitExists(unit) and SetPortraitTexture then
    pcall(SetPortraitTexture, row.portrait, unit)
    row.portrait:Show()
  elseif unit and unitExists(unit) then
    row.portrait:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    row.portrait:Show()
  else
    row.portrait:Hide()
  end
end

local function paintHealth(row, unit)
  if not row.health then return end
  if profile().periodHealth == false or not unit or not unitExists(unit) then
    row.health:Hide()
    return
  end
  local hp = UnitHealth and UnitHealth(unit)
  local mx = UnitHealthMax and UnitHealthMax(unit)
  -- Secret health is handed to the bar. Addon math does not turn it into a percent.
  if row.health.SetMinMaxValues and mx ~= nil then
    if secret(mx) then
      pcall(row.health.SetMinMaxValues, row.health, 0, mx)
    else
      row.health:SetMinMaxValues(0, tonumber(mx) or 1)
    end
  end
  if row.health.SetValue and hp ~= nil then
    if secret(hp) then
      pcall(row.health.SetValue, row.health, hp)
    else
      row.health:SetValue(tonumber(hp) or 0)
    end
  end
  row.health:Show()
end

local paintPeriodRow

local function refresh()
  if not ns.On("periodPanel") then
    hideAll()
    return
  end
  local f = ensure()
  if not f or not rows then return end
  applyChrome()
  dropDead()
  if not moveMode then
    syncAuras()
    prune(GetTime())
  end
  local list = orderedUnits()
  local now = GetTime()
  local p = profile()
  local cap = math.max(1, math.min(MAX_ROWS, tonumber(p.periodRows) or 8))
  local iconSize = math.max(10, math.min(28, tonumber(p.periodIcon) or 16))
  local shown = 0
  local targetGUID = plainGUID("target")
  for i = 1, MAX_ROWS do
    local row = rows[i]
    local u = i <= cap and list[i] or nil
    if not u then
      row.unitToken = nil
      row:Hide()
      if not locked() then bindRow(row, nil) end
    else
      shown = shown + 1
      paintPeriodRow(row, u, now, p, iconSize, targetGUID)
    end
  end
  shownCount = shown
  ns.periodRows = shown
  if shown == 0 and not moveMode then
    f:Hide()
    stopTicker()
  else
    f:Show()
    if panel.done then panel.done:SetShown(moveMode and true or false) end
    if not ticker and C_Timer and C_Timer.NewTicker then
      ticker = C_Timer.NewTicker(TICK, function()
        if ns.On("periodPanel") then refresh() end
      end)
    end
  end
end

local function paintPeriodSpell(row, s, spell, icon, cool, now, p)
  icon:Show()
  if spell.icon then icon:SetTexture(spell.icon) end
  if cool then
    local start = spell.started
    local dur = spell.duration
    if spell.ends and dur and start == nil then start = spell.ends - dur end
    if cool.SetCooldown and start and dur and dur > 0 then
      pcall(cool.SetCooldown, cool, start, dur)
      cool:Show()
    else
      cool:Hide()
    end
  end
  if s == 1 then
    row.spellText = spell.name
    paintValue(row.spell, spell.name)
  end
  local left = Logic.Remain(spell.ends, now)
  if spell.missing then
    row.miss[s]:SetText(p.periodMissing ~= false and "x" or "")
    row.times[s]:SetText("")
    return
  end
  row.miss[s]:SetText("")
  if p.periodTime ~= false and left then
    row.times[s]:SetText(string.format("%.0fs", left))
    if s == 1 then row.leftText = row.times[s]:GetText() end
    if p.periodWarn ~= false and left <= WARN_AT then
      row.times[s]:SetTextColor(1, 0.35, 0.2)
    else
      row.times[s]:SetTextColor(0.8, 0.8, 0.8)
    end
  else
    row.times[s]:SetText("")
  end
end

paintPeriodRow = function(row, u, now, p, iconSize, targetGUID)
      row:Show()
      local token = findUnitByGUID(u.guid) or u.token
      row.unitToken = token
      row.enemy = u.enemy
      paintValue(row.who, u.who, "")
      paintPortrait(row, token)
      paintHealth(row, token)
      local isTarget = false
      if targetGUID and u.guid then isTarget = targetGUID == u.guid
      elseif token == "target" then isTarget = true end
      row.mark:SetText(isTarget and ">" or "")
      row.spellText = nil
      row.leftText = nil
      for s = 1, MAX_SPELLS do
        local spell = u.spells[s]
        local icon = row.icons[s]
        icon:SetSize(iconSize, iconSize)
        icon:ClearAllPoints()
        icon:SetPoint("LEFT", 108 + (s - 1) * math.max(36, iconSize + 18), 2)
        if row.cools and row.cools[s] then row.cools[s]:SetSize(iconSize, iconSize) end
        local cool = row.cools and row.cools[s]
        if not spell then
          icon:Hide()
          if cool then cool:Hide() end
          row.times[s]:SetText("")
          row.miss[s]:SetText("")
        else
          paintPeriodSpell(row, s, spell, icon, cool, now, p)
        end
      end
      if not locked() then bindRow(row, token) end
      armRowClick(row, token)
end

function ns.PeriodRefresh()
  refresh()
end

function ns.PeriodRows()
  return shownCount
end

function ns.PeriodTimer()
  return ticker ~= nil
end

function ns.PeriodVisible()
  local out = {}
  if not panel or not panel:IsShown() or not rows then return out end
  for i = 1, #rows do
    local row = rows[i]
    if row:IsShown() then
      local spells = {}
      for s = 1, MAX_SPELLS do
        if row.icons[s] and row.icons[s]:IsShown() then
          spells[#spells + 1] = {
            left = row.times[s] and row.times[s]:GetText(),
            missing = row.miss[s] and row.miss[s]:GetText(),
          }
        end
      end
      out[#out + 1] = {
        spell = row.spellText or (row.spell and row.spell:GetText()),
        who = row.who and row.who:GetText(),
        left = row.leftText or (row.left and row.left:GetText()),
        mark = row.mark and row.mark:GetText(),
        spells = spells,
        row = row,
      }
    end
  end
  return out
end

function ns.PeriodMoveMode(on)
  if on and not ns.On("periodPanel") then return end
  moveMode = on and true or false
  if moveMode then
    units, unitCount, seq = {}, 0, 0
    local samples = {
      { token = "target", who = "Riverpaw", enemy = true, spells = { { id = 1943, name = "Rupture", left = 14 }, { id = 703,
        name = "Garrote", left = 9 } } },
    }
    for i = 1, #samples do
      local s = samples[i]
      local u = addUnit(s.token, "sample-" .. i, s.who, s.enemy)
      u.player = s.player
      for k = 1, #s.spells do
        local sp = s.spells[k]
        applySpell(u, sp.id, GetTime(), SAMPLE_LIFE, "damage")
        local spell = findSpell(u, sp.id)
        if spell then
          spell.name = sp.name
          spell.sample = true
          spell.ends = GetTime() + sp.left
        end
      end
    end
  else
    local i = 1
    while i <= unitCount do
      if units[i] and units[i].guid and tostring(units[i].guid):find("sample-", 1, true) then
        dropUnitAt(i)
      else
        i = i + 1
      end
    end
  end
  refresh()
end

function ns.PeriodMoving()
  return moveMode
end

local function dropDeadUnit(unit)
  if not (unit and not secret(unit) and unitDead(unit)) then return end
  local guid = plainGUID(unit)
  local i = 1
  while i <= unitCount do
    local u = units[i]
    if u and ((guid and u.guid == guid) or u.token == unit) then
      dropUnitAt(i)
    else
      i = i + 1
    end
  end
end

local function onEvent(_, event, unit, a2, a3, a4)
  if event == "PLAYER_REGEN_DISABLED" then
    if moveMode then ns.PeriodMoveMode(false) end
    return
  end
  if event == "PLAYER_REGEN_ENABLED" then
    if pendingBuild or (ns.On("periodPanel") and not built) then ensure() end
    if ns.On("periodPanel") then refresh() end
    return
  end
  if not ns.On("periodPanel") then return end
  if event == "UNIT_SPELLCAST_SENT" then
    if secret(unit) or unit ~= "player" then return end
    pendingCast = { dest = a2, spellId = a4 or a3 }
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    if secret(unit) or unit ~= "player" then return end
    local spellId = a3 or a2
    local dest = pendingCast and pendingCast.dest or nil
    pendingCast = nil
    trackCast(spellId, dest)
    refresh()
  elseif event == "UNIT_HEALTH" or event == "UNIT_AURA" then
    dropDeadUnit(unit)
    refresh()
  elseif event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED" then
    refresh()
  elseif event == "PLAYER_TARGET_CHANGED" then
    refresh()
  end
end

bus:SetScript("OnEvent", onEvent)

local EVENTS = {
  "UNIT_SPELLCAST_SUCCEEDED",
  "UNIT_SPELLCAST_SENT",
  "UNIT_HEALTH",
  "UNIT_AURA",
  "NAME_PLATE_UNIT_ADDED",
  "NAME_PLATE_UNIT_REMOVED",
  "PLAYER_REGEN_ENABLED",
  "PLAYER_REGEN_DISABLED",
  "PLAYER_TARGET_CHANGED",
}

local function setWatch(on)
  if on and not watching then
    for i = 1, #EVENTS do pcall(bus.RegisterEvent, bus, EVENTS[i]) end
    watching = true
  elseif (not on) and watching then
    for i = 1, #EVENTS do pcall(bus.UnregisterEvent, bus, EVENTS[i]) end
    watching = false
  end
end

function ns.SyncPeriod()
  local on = ns.On("periodPanel")
  setWatch(on)
  ns.periodWatching = on and true or false
  if not on then
    if moveMode then
      moveMode = false
      units, unitCount = {}, 0
    end
    hideAll()
    units, unitCount = {}, 0
    return
  end
  ensure()
  refresh()
end

function ns.PeriodWatching()
  return watching
end

function ns.PeriodEvents()
  local list = {}
  if bus.events then
    for event in pairs(bus.events) do list[#list + 1] = event end
  end
  return list
end

function ns.PeriodClear()
  units, unitCount = {}, 0
end

function ns.PeriodLit()
  if ns.periodLitUntil and GetTime() > ns.periodLitUntil then return nil end
  return ns.periodLit
end

ensure()

ns.Listen("ED_LOGIN", function()
  ensure()
  restorePos()
  ns.SyncPeriod()
end)
ns.Listen("ED_PROFILE", function()
  restorePos()
  ns.SyncPeriod()
end)
