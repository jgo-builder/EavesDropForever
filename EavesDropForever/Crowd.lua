-- Incoming crowd-control cast warnings, crowd control on you, resisted
-- crowd control, and interrupt lockout countdowns. Secret spell ids are
-- handed to widgets. They are not compared by addon code.
local _, ns = ...
local Logic = ns.Logic
local secret = ns.Secret

local CC_IDS = {
  118, 12824, 12825, 12826, -- Polymorph
  5782, 6213, 6215, -- Fear
  6358, -- Seduction
  605, -- Mind Control
  339, 1062, 5195, 5196, 9852, 9853, -- Entangling Roots
  2637, 18657, 18658, -- Hibernate
  1513, 14326, 14327, -- Scare Beast
}

local CC_NAMES = {
  [118] = "Polymorph", [12824] = "Polymorph", [12825] = "Polymorph", [12826] = "Polymorph",
  [5782] = "Fear", [6213] = "Fear", [6215] = "Fear",
  [6358] = "Seduction", [605] = "Mind Control",
  [339] = "Entangling Roots", [1062] = "Entangling Roots", [5195] = "Entangling Roots",
  [5196] = "Entangling Roots", [9852] = "Entangling Roots", [9853] = "Entangling Roots",
  [2637] = "Hibernate", [18657] = "Hibernate", [18658] = "Hibernate",
  [1513] = "Scare Beast", [14326] = "Scare Beast", [14327] = "Scare Beast",
}

local ROGUE_CC = {
  [1776] = "Gouge", [2094] = "Blind", [408] = "Kidney Shot",
  [1833] = "Cheap Shot", [6770] = "Sap",
}

local INTERRUPT_LOCK = {
  [1766] = 5, -- Kick
  [6552] = 4, -- Pummel
  [2139] = 6, -- Counterspell
}

local warnings = {}
local warnTicker
local warnHost
local locHost
local locTicker
local locRows = {}
local lastCaster, lastCasterAt
local lastResist = {}
local lastInterrupt = 0
local watchingCC, watchingLoc, watchingResist, watchingLock = false, false, false, false
local bus = CreateFrame("Frame")

local function theme(id)
  if ns.ThemeColors then return ns.ThemeColors(id) end
  return { bg = { 0.07, 0.07, 0.08, 0.96 }, accent = { 0.95, 0.55, 0.15 }, text = { 0.92, 0.92, 0.93 } }
end

local function hostile(unit)
  if not unit or secret(unit) then return false end
  local enemy = UnitCanAttack and UnitCanAttack("player", unit)
  if secret(enemy) then return false end
  return enemy and true or false
end

local function aimedAtMe(unit)
  if not unit then return false end
  local token = unit .. "target"
  if unit == "target" then token = "targettarget" end
  if unit == "focus" then token = "focustarget" end
  local same = UnitIsUnit and UnitIsUnit(token, "player")
  if secret(same) then return same end
  if same then return true end
  return false
end

local function plateFor(unit)
  if not unit or not C_NamePlate or not C_NamePlate.GetNamePlateForUnit then return nil end
  local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
  if ok then return plate end
  return nil
end

local function watchUnit(unit)
  if unit == "target" or unit == "focus" then
    if plateFor(unit) then return false end
    return true
  end
  return type(unit) == "string" and unit:match("^nameplate%d+$") ~= nil
end

local function ensureWarn()
  if warnHost then return warnHost end
  warnHost = CreateFrame("Frame", "EavesDropForeverCCWarn", UIParent)
  warnHost:SetSize(260, 120)
  warnHost:SetPoint("TOP", 0, -80)
  warnHost:SetMovable(true)
  warnHost:EnableMouse(true)
  warnHost:RegisterForDrag("LeftButton")
  warnHost:SetScript("OnDragStart", warnHost.StartMoving)
  warnHost:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint()
    if ns.db then ns.db.ccWarnPos = { point, rel, x, y } end
  end)
  warnHost:Hide()
  if ns.BindFrame then
    ns.BindFrame(warnHost, { id = "ccwarn", locked = function() return ns.Profile().locked end })
  end
  return warnHost
end

local paintSlotCurve, paintWarnBar

local function warnPct(w)
  if w.duration and not secret(w.duration) and w.start and not secret(w.start) and w.duration > 0 then
    return math.min(1, (GetTime() - w.start) / w.duration)
  end
  return 0
end

local function paintSecretSlots(f, w)
  f:SetBackdrop(nil)
  f.icon:Hide()
  f.name:Hide()
  f.who:Hide()
  f.bar:Hide()
  for i = 1, #f.slots do
    local slot = f.slots[i]
    slot:SetAlpha(0)
    slot:Hide()
    if w.caster ~= nil and not secret(w.caster) then
      slot.who:SetText(tostring(w.caster))
    elseif w.caster ~= nil then
      slot.who:SetFormattedText("%s", w.caster)
    else
      slot.who:SetText("")
    end
    slot.fill:SetValue(warnPct(w))
    pcall(slot.bar.SetValue, slot.bar, w.spellId)
    paintSlotCurve(slot, w.spellId)
  end
end

paintSlotCurve = function(slot, spellId)
  if not (C_CurveUtil and C_CurveUtil.CreateCurve) then return end
  local ok, curve = pcall(C_CurveUtil.CreateCurve)
  if not (ok and curve and curve.AddPoint) then return end
  local id = slot.id
  pcall(curve.AddPoint, curve, id - 0.5, 0)
  pcall(curve.AddPoint, curve, id, 1)
  pcall(curve.AddPoint, curve, id + 0.5, 0)
  if not curve.Evaluate then return end
  local okA, alpha = pcall(curve.Evaluate, curve, spellId)
  if not (okA and alpha ~= nil) then return end
  pcall(slot.SetAlpha, slot, alpha)
  if secret(alpha) then
    slot:Show()
  elseif alpha > 0 then
    slot:Show()
  else
    slot:Hide()
  end
end

local function paintWarnFace(w, n, host)
  local f = w.frame
  local t = theme("ccwarn")
  f:ClearAllPoints()
  f:SetPoint("TOP", host, "TOP", 0, -((n - 1) * 40))
  f:Show()
  local shownName = "Crowd control"
  if w.spellId ~= nil and not secret(w.spellId) then
    shownName = CC_NAMES[w.spellId] or ns.SpellName(w.spellId) or w.plainName
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f:SetBackdropColor(t.bg[1], t.bg[2], t.bg[3], 0.94)
    f:SetBackdropBorderColor(0.95, 0.5, 0.12, 0.95)
    f.icon:Show()
    f.name:Show()
    f.who:Show()
    f.bar:Show()
    f.icon:SetTexture(ns.SpellIcon(w.spellId))
    for i = 1, #f.slots do f.slots[i]:SetAlpha(0) end
    if CC_NAMES[w.spellId] == nil then f:Hide() end
  else
    paintSecretSlots(f, w)
  end
  if secret(w.aim) then
    local ok = pcall(f.aimGate.SetShown, f.aimGate, w.aim)
    if not ok then f.aimGate:Hide() end
  else
    f.aimGate:Show()
  end
  f.name:SetText((shownName or "Crowd control") .. " at you")
  if w.caster ~= nil and secret(w.caster) then
    f.who:SetFormattedText("%s", w.caster)
  elseif w.caster ~= nil then
    f.who:SetText(tostring(w.caster))
  else
    f.who:SetText("")
  end
  paintWarnBar(f, w)
end

paintWarnBar = function(f, w)
  if w.startMS and w.endMS and (secret(w.startMS) or secret(w.endMS)) then
    if f.bar.SetTimerDuration then
      pcall(f.bar.SetTimerDuration, f.bar, w.startMS, w.endMS)
    elseif C_DurationUtil and C_DurationUtil.CreateDuration then
      local ok, dur = pcall(C_DurationUtil.CreateDuration)
      if ok and dur then pcall(f.bar.SetValue, f.bar, dur) end
    end
  else
    f.bar:SetValue(warnPct(w))
  end
  f.bar:SetStatusBarColor(0.95, 0.5, 0.12, 0.9)
end

local function paintWarnings()
  local host = ensureWarn()
  local n = 0
  for _, w in pairs(warnings) do
    n = n + 1
    if not w.frame then
      local f = CreateFrame("Frame", nil, host, "BackdropTemplate")
      f:SetSize(250, 36)
      -- Visible content hangs off the aim gate, so a hidden aimed-at-you answer can hide all of it.
      f.aimGate = CreateFrame("Frame", nil, f)
      f.aimGate:SetSize(250, 36)
      f.aimGate:SetPoint("TOPLEFT", 0, 0)
      f.aimGate:Hide()
      local face = f.aimGate
      f.icon = face:CreateTexture(nil, "ARTWORK")
      f.icon:SetSize(28, 28)
      f.icon:SetPoint("LEFT", 4, 0)
      f.name = face:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      f.name:SetPoint("LEFT", 36, 6)
      f.who = face:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      f.who:SetPoint("LEFT", 36, -8)
      f.bar = CreateFrame("StatusBar", nil, face)
      f.bar:SetSize(250, 4)
      f.bar:SetPoint("BOTTOMLEFT", 0, 0)
      if ns.TrackBar then ns.TrackBar(f.bar) else f.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8") end
      f.bar:SetMinMaxValues(0, 1)
      f.slots = {}
      for i, id in ipairs(CC_IDS) do
        local slot = CreateFrame("Frame", nil, face, "BackdropTemplate")
        slot:SetSize(250, 36)
        slot:SetPoint("TOPLEFT", 0, 0)
        slot:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        slot:SetBackdropColor(0.07, 0.07, 0.08, 0.94)
        slot:SetBackdropBorderColor(0.95, 0.5, 0.12, 0.95)
        slot:SetAlpha(0)
        slot.icon = slot:CreateTexture(nil, "ARTWORK")
        slot.icon:SetSize(28, 28)
        slot.icon:SetPoint("LEFT", 4, 0)
        slot.icon:SetTexture(ns.SpellIcon(id))
        slot.name = slot:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        slot.name:SetPoint("LEFT", 36, 6)
        slot.name:SetText((CC_NAMES[id] or "Crowd control") .. " at you")
        slot.who = slot:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        slot.who:SetPoint("LEFT", 36, -8)
        slot.bar = CreateFrame("StatusBar", nil, slot)
        slot.bar:SetMinMaxValues(id - 0.4, id + 0.4)
        slot.bar:SetSize(1, 1)
        slot.fill = CreateFrame("StatusBar", nil, slot)
        slot.fill:SetMinMaxValues(0, 1)
        slot.fill:SetSize(250, 4)
        slot.fill:SetPoint("BOTTOMLEFT", 0, 0)
        if ns.TrackBar then ns.TrackBar(slot.fill) else slot.fill:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8") end
        slot.fill:SetStatusBarColor(0.95, 0.5, 0.12, 0.9)
        slot.id = id
        f.slots[i] = slot
      end
      w.frame = f
    end
    paintWarnFace(w, n, host)
  end
  host:SetShown(n > 0)
  host:SetHeight(math.max(40, n * 40))
  if n > 0 and not warnTicker and C_Timer and C_Timer.NewTicker then
    warnTicker = C_Timer.NewTicker(0.1, function()
      if not next(warnings) then
        if warnTicker then warnTicker:Cancel() warnTicker = nil end
        return
      end
      paintWarnings()
    end)
  end
end

local function dropWarning(unit)
  local w = warnings[unit]
  if w and w.frame then w.frame:Hide() end
  warnings[unit] = nil
  paintWarnings()
end

function ns.CCWarnings()
  local list = {}
  for unit, w in pairs(warnings) do
    list[#list + 1] = { unit = unit, spellId = w.spellId, name = w.plainName, caster = w.caster }
  end
  return list
end

local function onCastStart(unit, _, spellID)
  if not ns.On("incomingCC") then return end
  if secret(unit) or not watchUnit(unit) then return end
  if not hostile(unit) then return end
  local aim = aimedAtMe(unit)
  if not secret(aim) and aim == false then return end
  local plainName
  if not secret(spellID) then
    local id = tonumber(spellID)
    if not id or not CC_NAMES[id] then return end
    plainName = CC_NAMES[id]
  end
  local caster = UnitName and UnitName(unit)
  local start, duration = GetTime(), 1.5
  local startMS, endMS
  if UnitCastingInfo then
    local ok, _, _, _, castStart, castEnd = pcall(UnitCastingInfo, unit)
    if ok then startMS, endMS = castStart, castEnd end
    if ok and castStart and castEnd and not secret(castStart) and not secret(castEnd) then
      start = (tonumber(castStart) or 0) / 1000
      duration = math.max(0.1, ((tonumber(castEnd) or 0) - (tonumber(castStart) or 0)) / 1000)
    end
  end
  warnings[unit] = {
    spellId = spellID, plainName = plainName, caster = caster,
    start = start, duration = duration, aim = aim,
    startMS = startMS, endMS = endMS,
  }
  lastCaster, lastCasterAt = caster, GetTime()
  paintWarnings()
end

local function onCastEnd(unit)
  if secret(unit) then return end
  if warnings[unit] then dropWarning(unit) end
end

local function ensureLoc()
  if locHost then return locHost end
  locHost = CreateFrame("Frame", "EavesDropForeverLoc", UIParent, "BackdropTemplate")
  locHost:SetSize(220, 80)
  locHost:SetPoint("TOP", 0, -140)
  locHost:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
  locHost:SetMovable(true)
  locHost:EnableMouse(true)
  locHost:RegisterForDrag("LeftButton")
  locHost:Hide()
  if ns.BindFrame then
    ns.BindFrame(locHost, { id = "loc", locked = function() return ns.Profile().locked end })
  end
  for i = 1, 4 do
    local row = CreateFrame("Frame", nil, locHost)
    row:SetSize(210, 18)
    row:SetPoint("TOPLEFT", 6, -4 - (i - 1) * 18)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(16, 16)
    row.icon:SetPoint("LEFT", 0, 0)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", 20, 0)
    row.cool = CreateFrame("Cooldown", nil, row, "CooldownFrameTemplate")
    row.cool:SetAllPoints(row.icon)
    row.bar = CreateFrame("StatusBar", nil, row)
    row.bar:SetSize(80, 4)
    row.bar:SetPoint("RIGHT", 0, 0)
    if ns.TrackBar then ns.TrackBar(row.bar) else row.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8") end
    row.bar:SetMinMaxValues(0, 1)
    row.secs = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.secs:SetPoint("RIGHT", row.bar, "LEFT", -4, 0)
    locRows[i] = row
  end
  return locHost
end

local function locData()
  local list = {}
  if C_LossOfControl and C_LossOfControl.GetActiveLossOfControlDataCount then
    local ok, n = pcall(C_LossOfControl.GetActiveLossOfControlDataCount)
    if ok and not secret(n) then
      for i = 1, tonumber(n) or 0 do
        local ok2, data = pcall(C_LossOfControl.GetActiveLossOfControlData, i)
        if ok2 and data then list[#list + 1] = data end
      end
    end
  end
  return list
end

local paintLocRow, paintLocTime

function ns.PaintCrowd()
  if not ns.On("crowdControl") then
    if locHost then locHost:Hide() end
    return
  end
  local list = locData()
  if #list == 0 then
    if locHost then locHost:Hide() end
    return
  end
  if not locTicker and C_Timer and C_Timer.NewTicker then
    locTicker = C_Timer.NewTicker(0.2, function()
      ns.PaintCrowd()
      if ns.redraw then ns.redraw() end
    end)
  end
  if ns.Profile().crowdLook == "box" then
    local host = ensureLoc()
    local t = theme("loc")
    host:SetBackdropColor(t.bg[1], t.bg[2], t.bg[3], 0.94)
    host:Show()
    for i = 1, #locRows do
      local row = locRows[i]
      local data = list[i]
      if data then
        paintLocRow(row, data)
      else
        row:Hide()
      end
    end
    return
  end
  if locHost then locHost:Hide() end
end

paintLocRow = function(row, data)
  row:Show()
  if data.iconTexture and not secret(data.iconTexture) then row.icon:SetTexture(data.iconTexture) end
  if secret(data.displayText) then
    row.text:SetFormattedText("%s", data.displayText)
  else
    row.text:SetText(tostring(data.displayText or "Crowd control"))
  end
  paintLocTime(row, data)
end

paintLocTime = function(row, data)
  local startTime = data.startTime
  local duration = data.duration
  if startTime and duration and not secret(startTime) and not secret(duration) then
    pcall(row.cool.SetCooldown, row.cool, startTime, duration)
    local left = (tonumber(startTime) or 0) + (tonumber(duration) or 0) - GetTime()
    if left < 0 then left = 0 end
    row.secs:SetText(tostring(math.ceil(left)))
    local pct = 0
    if tonumber(duration) and duration > 0 then pct = left / duration end
    row.bar:SetValue(pct)
    return
  end
  if data.durationObject or secret(startTime) or secret(duration) then
    local dur = data.durationObject
    if not dur and C_LossOfControl and C_LossOfControl.GetActiveLossOfControlDuration then
      local ok, got = pcall(C_LossOfControl.GetActiveLossOfControlDuration, data.index or 1)
      if ok then dur = got end
    end
    if dur then
      pcall(row.cool.SetCooldownFromDurationObject, row.cool, dur)
      pcall(row.bar.SetValue, row.bar, dur)
      if row.secs.SetFormattedText then pcall(row.secs.SetFormattedText, row.secs, "%s", dur) end
    end
    return
  end
  row.secs:SetText("")
  row.bar:SetValue(0)
end

local lastLocSound = 0
local locNotice = nil
local function sameLoc(data)
  if data.displayText ~= nil and not secret(data.displayText) and locNotice.locKey == data.displayText then
    return true
  end
  return secret(data.displayText) and locNotice.locHidden
end

local function announceLoc(data)
  if not ns.On("crowdControl") or not data then return end
  if locNotice and locNotice.locLive and sameLoc(data) then
    locNotice.locData = data
    ns.PaintCrowd()
    if ns.redraw then ns.redraw() end
    return
  end
  local words = data.displayText or "Crowd control"
  local entry = {
    side = "mid",
    icon = (not secret(data.iconTexture) and data.iconTexture) or "Interface\\Icons\\Spell_Frost_FrostShock",
    name = words,
    r = 1, g = 0.55, b = 0.15,
    loc = true,
  }
  if secret(words) then
    entry.amount = words
  else
    entry.word = tostring(words)
    if data.school and not secret(data.school) and Logic.SCHOOL[data.school] then
      entry.word = entry.word .. " · " .. Logic.SCHOOL[data.school].name
    end
  end
  if lastCaster and lastCasterAt and GetTime() - lastCasterAt <= 0.5 then
    entry.who = lastCaster
    entry.caster = lastCaster
  end
  if not secret(data.displayText) then entry.locKey = data.displayText else entry.locHidden = true end
  entry.locLive = true
  entry.hold = data.hold and true or nil
  entry.locData = data
  locNotice = entry
  ns.Push(entry)
  if ns.On("crowdSound") and GetTime() - lastLocSound > 0.4 then
    lastLocSound = GetTime()
    if PlaySound then pcall(PlaySound, 8959) end
  end
  ns.PaintCrowd()
end

local function charmCheck()
  if not ns.On("crowdControl") then return end
  local charmed = UnitIsCharmed and UnitIsCharmed("player")
  local possessed = UnitIsPossessed and UnitIsPossessed("player")
  if secret(charmed) or secret(possessed) then return end
  if possessed then
    announceLoc({ displayText = "Mind Controlled", iconTexture = "Interface\\Icons\\Spell_Shadow_ShadowWordDominate", hold = true })
  elseif charmed then
    announceLoc({ displayText = "Charmed", iconTexture = "Interface\\Icons\\Spell_Shadow_ShadowWordDominate", hold = true })
  end
end

local function resisted(unit, action)
  if not ns.On("ccResisted") then return end
  if secret(unit) or secret(action) then return end
  if unit == "player" or unit == "pet" then return end
  local miss = action == "MISS" or action == "DODGE" or action == "RESIST" or action == "IMMUNE" or action == "PARRY"
  if not miss then return end
  local spellId = ns.lastPlayerCast
  if not spellId or secret(spellId) then return end
  local name = ROGUE_CC[spellId] or CC_NAMES[spellId]
  if not name then return end
  local now = GetTime()
  if lastResist[spellId] and now - lastResist[spellId] < 1 then return end
  lastResist[spellId] = now
  local word = action:sub(1, 1) .. action:sub(2):lower()
  ns.Push({
    side = "mid", word = name .. " " .. word, name = name,
    icon = ns.SpellIcon(spellId), r = 1, g = 0.7, b = 0.2,
  })
end

local function schoolLockName()
  if not (C_Spell and C_Spell.GetSpellLossOfControlCooldownInfo and GetActionInfo) then return nil end
  local locked, free = {}, {}
  for slot = 1, 12 do
    local kind, id = GetActionInfo(slot)
    if kind == "spell" and id and not secret(id) then
      local ok, info = pcall(C_Spell.GetSpellLossOfControlCooldownInfo, id)
      if ok and info and not secret(info) then
        local school = info.school or (C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id) and C_Spell.GetSpellInfo(id).school)
        if school and not secret(school) then
          if info.isActive or (info.startTime and info.duration and info.duration > 0) then
            locked[school] = true
          else
            free[school] = true
          end
        end
      end
    end
  end
  local only, count = nil, 0
  for school in pairs(locked) do
    if not free[school] then
      count = count + 1
      only = school
    end
  end
  if count == 1 and Logic.SCHOOL[only] then return Logic.SCHOOL[only].name end
  return nil
end

local function noteSchoolLock()
  if not ns.On("crowdControl") then return end
  local tries = 0
  local function attempt()
    tries = tries + 1
    local school = schoolLockName()
    if school then
      local hist = ns.History and ns.History() or {}
      local row = hist[1]
      if row and row.loc and type(row.word) == "string" and not row.word:find(school, 1, true) then
        row.word = row.word .. " · " .. school
        if ns.redraw then ns.redraw() end
      end
      return
    end
    if tries < 4 and C_Timer and C_Timer.After then C_Timer.After(0.25, attempt) end
  end
  attempt()
end

local function interruptLock(unit)
  if not ns.On("interruptLockout") then return end
  if secret(unit) or unit == "player" then return end
  local cast = ns.lastPlayerCast
  local lock = cast and INTERRUPT_LOCK[cast]
  if not lock then return end
  if not ns.lastPlayerCastAt or GetTime() - ns.lastPlayerCastAt > 0.5 then return end
  local now = GetTime()
  if now - lastInterrupt < 0.5 then return end
  lastInterrupt = now
  local hist = ns.History and ns.History() or {}
  local row
  for i = 1, math.min(6, #hist) do
    local candidate = hist[i]
    if candidate and type(candidate.word) == "string" and candidate.word:find("Interrupt", 1, true) then
      row = candidate
      break
    end
  end
  if not row then return end
  local who = UnitName and UnitName(unit)
  row.lockout = lock
  row.lockEnds = now + lock
  if who ~= nil then row.who = who end
  if ns.redraw then ns.redraw() end
end

local registered = {}
local function setEvents()
  local function set(event, on)
    if on and not registered[event] then
      pcall(bus.RegisterEvent, bus, event)
      registered[event] = true
    elseif (not on) and registered[event] then
      pcall(bus.UnregisterEvent, bus, event)
      registered[event] = nil
    end
  end
  set("UNIT_SPELLCAST_START", ns.On("incomingCC"))
  set("UNIT_SPELLCAST_STOP", ns.On("incomingCC"))
  set("UNIT_SPELLCAST_FAILED", ns.On("incomingCC"))
  set("UNIT_SPELLCAST_INTERRUPTED", ns.On("incomingCC") or ns.On("interruptLockout"))
  set("UNIT_SPELLCAST_SUCCEEDED", ns.On("incomingCC"))
  set("UNIT_SPELLCAST_CHANNEL_START", ns.On("incomingCC"))
  set("NAME_PLATE_UNIT_REMOVED", ns.On("incomingCC"))
  watchingCC = ns.On("incomingCC")

  set("LOSS_OF_CONTROL_ADDED", ns.On("crowdControl"))
  set("LOSS_OF_CONTROL_UPDATE", ns.On("crowdControl"))
  set("PLAYER_CONTROL_LOST", ns.On("crowdControl"))
  set("PLAYER_CONTROL_GAINED", ns.On("crowdControl"))
  set("PLAYER_DEAD", ns.On("crowdControl"))
  watchingLoc = ns.On("crowdControl")

  set("UNIT_COMBAT", ns.On("ccResisted"))
  watchingResist = ns.On("ccResisted")
  watchingLock = ns.On("interruptLockout")
end

bus:SetScript("OnEvent", function(_, event, ...)
  if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then
    onCastStart(...)
  elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_FAILED"
      or event == "UNIT_SPELLCAST_SUCCEEDED" then
    local unit = ...
    onCastEnd(unit)
  elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
    local unit = ...
    onCastEnd(unit)
    interruptLock(...)
    if unit == "player" then noteSchoolLock() end
  elseif event == "NAME_PLATE_UNIT_REMOVED" then
    dropWarning(...)
  elseif event == "LOSS_OF_CONTROL_ADDED" or event == "LOSS_OF_CONTROL_UPDATE" then
    local list = locData()
    if list[1] then announceLoc(list[1]) else ns.PaintCrowd() end
  elseif event == "PLAYER_CONTROL_LOST" then
    charmCheck()
    if C_Timer and C_Timer.After then C_Timer.After(0.2, charmCheck) end
  elseif event == "PLAYER_CONTROL_GAINED" or event == "PLAYER_DEAD" then
    if locNotice then
      locNotice.locLive = nil
      locNotice.hold = nil
    end
    locNotice = nil
    if locHost then locHost:Hide() end
  elseif event == "UNIT_COMBAT" then
    local unit, action = ...
    resisted(unit, action)
  end
end)

function ns.SyncCrowd()
  setEvents()
  if not ns.On("incomingCC") then
    warnings = {}
    if warnHost then warnHost:Hide() end
  end
  if not ns.On("crowdControl") and locHost then locHost:Hide() end
end

function ns.CrowdWatching()
  return watchingCC or watchingLoc or watchingResist or watchingLock
end

ns.Listen("ED_LOGIN", ns.SyncCrowd)
ns.Listen("ED_PROFILE", ns.SyncCrowd)
