-- Load EavesDrop Forever against the offline stub, paint sample windows,
-- and write a layout dump the preview renderer can turn into PNGs.
local here = arg[0]:match("^(.*)/") or "."
local root = here .. "/../.."
package.path = root .. "/tests/?.lua;" .. package.path

local Stub = dofile(root .. "/tests/wow_stub.lua")
local encode = dofile(here .. "/json.lua")

Stub.Install()

local function secretText(v)
  if type(v) == "table" and v.__secret then return tostring(v.value or "?") end
  return v
end

local serial = 0
local nodes = {}

local function nid(obj)
  if not obj then return nil end
  if not obj._pid then
    serial = serial + 1
    obj._pid = serial
  end
  return obj._pid
end

local function wrapRegion(r, parent, kind)
  r._kind = kind
  r._parent = parent
  r._points = r._points or {}
  nid(r)
  local rawPoint, rawAll, rawSize, rawShow, rawHide, rawTex, rawColor, rawFont, rawText =
    r.SetPoint, r.SetAllPoints, r.SetSize, r.Show, r.Hide, r.SetTexture, r.SetColorTexture, r.SetFont, r.SetText
  function r:SetPoint(a, b, c, d, e)
    self._points = self._points or {}
    self._points[#self._points + 1] = { a, b, c, d, e }
    if rawPoint then rawPoint(self, a, b, c, d, e) end
  end
  function r:ClearAllPoints()
    self._points = {}
  end
  function r:SetAllPoints(rel)
    self._all = true
    if rawAll then rawAll(self, rel) end
  end
  function r:SetSize(w, h)
    self.w, self.h = w, h
    if rawSize then rawSize(self, w, h) end
  end
  function r:SetWidth(w) self.w = w end
  function r:SetWordWrap(v) self.wordWrap = v end
  function r:SetHeight(h) self.h = h end
  function r:Show() self.shown = true if rawShow then rawShow(self) end end
  function r:Hide() self.shown = false if rawHide then rawHide(self) end end
  function r:SetTexture(t) self.texture = t if rawTex then rawTex(self, t) end end
  function r:SetColorTexture(r0, g, b, a) self.color = { r0, g, b, a or 1 } if rawColor then rawColor(self, r0, g, b, a) end end
  function r:SetFont(font, size, flags) self.font, self.fontSize, self.fontFlags = font, size, flags if rawFont then rawFont(self, font, size, flags) end end
  function r:SetText(t) self.text = secretText(t) if rawText then rawText(self, t) end end
  function r:SetTextColor(r0, g, b) self.r, self.g, self.b = r0, g, b end
  function r:IsShown() return self.shown ~= false end
  return r
end

local rawCreate = CreateFrame
CreateFrame = function(kind, name, parent, template)
  local f = rawCreate(kind, name, parent, template)
  f._kind = kind or "Frame"
  f._parent = parent
  f._name = name
  f._points = {}
  f._kids = {}
  nid(f)
  if parent and parent._kids then parent._kids[#parent._kids + 1] = f end
  local rawPoint, rawSize = f.SetPoint, f.SetSize
  function f:SetPoint(a, b, c, d, e)
    self._points[#self._points + 1] = { a, b, c, d, e }
    if rawPoint then rawPoint(self, a, b, c, d, e) end
  end
  function f:ClearAllPoints()
    self._points = {}
  end
  function f:SetSize(w, h)
    self.w, self.h = w, h
    if rawSize then rawSize(self, w, h) end
  end
  function f:SetWidth(w) self.w = w end
  function f:SetHeight(h) self.h = h end
  local rawCool = f.SetCooldown
  function f:SetCooldown(start, duration)
    self.cooldown = { start = start, duration = duration }
    if rawCool then rawCool(self, start, duration) end
  end
  local rawValue, rawMinMax, rawBar = f.SetValue, f.SetMinMaxValues, f.SetStatusBarColor
  function f:SetValue(v)
    self.value = v
    if rawValue then rawValue(self, v) end
  end
  function f:SetMinMaxValues(a, b)
    self.minv, self.maxv = a, b
    if rawMinMax then rawMinMax(self, a, b) end
  end
  function f:SetStatusBarColor(r0, g, b, a)
    self.barColor = { r0, g, b, a or 1 }
    if rawBar then rawBar(self, r0, g, b, a) end
  end
  local rawTex, rawFont = f.CreateTexture, f.CreateFontString
  function f:CreateTexture(...)
    local r = wrapRegion(rawTex(self, ...), self, "Texture")
    self._kids[#self._kids + 1] = r
    return r
  end
  function f:CreateFontString(...)
    local r = wrapRegion(rawFont(self, ...), self, "FontString")
    r.fontSize = 12
    self._kids[#self._kids + 1] = r
    return r
  end
  nodes[#nodes + 1] = f
  return f
end

local addonNS = {}
local files = {
  "Libs/LibStub.lua", "Libs/CallbackHandler-1.0.lua", "Libs/Broker.lua", "Libs/LibDBIcon-1.0.lua",
  "Logic.lua", "Credits.lua", "Core.lua", "Frames.lua", "Debug.lua", "Match.lua", "Display.lua",
  "Combat.lua", "Notices.lua", "Death.lua", "Period.lua", "Segments.lua", "Meter.lua", "SCT.lua",
  "Records.lua", "Swing.lua", "Alerts.lua", "Farm.lua", "Upkeep.lua", "Sounds.lua", "Share.lua", "Extras.lua",
  "LogLines.lua", "Crowd.lua", "Tracker.lua",
  "Options.lua", "Menu.lua", "Launcher.lua",
}
for _, file in ipairs(files) do
  assert(loadfile(root .. "/EavesDropForever/" .. file))("EavesDropForever", addonNS)
end

EavesDropForeverDB = nil
Stub.Fire("ADDON_LOADED", "EavesDropForever")
Stub.Fire("PLAYER_LOGIN")

local function paintFeed()
  addonNS.ClearHistory()
  local rows = {
    { side = "left", amount = 842, r = 1, g = 0.28, b = 0.28, icon = "Ability_Rogue_SinisterStrike", name = "Sinister Strike" },
    { side = "right", amount = 1260, name = "Backstab", r = 1, g = 1, b = 1, crit = true, icon = "Ability_Backstab" },
    { side = "left", amount = 310, r = 1, g = 0.28, b = 0.28, icon = "Ability_Rogue_Eviscerate", name = "Eviscerate" },
    { side = "mid", word = "+++Combat+++" },
    { side = "right", amount = 188, name = "Sinister Strike", r = 1, g = 1, b = 1, icon = "Ability_Rogue_SinisterStrike" },
    { side = "left", key = "heal", amount = 420, r = 0.25, g = 1, b = 0.35, icon = "heal" },
    { side = "right", amount = 96, name = "Rupture", r = 0.7, g = 0.5, b = 1, icon = "Ability_Rogue_Rupture" },
    { side = "left", word = "Dodge", miss = true, r = 1, g = 0.28, b = 0.28 },
  }
  for i = 1, #rows do addonNS.Push(rows[i]) end
  addonNS.Refresh()
end

local function dumpNode(obj, seen)
  if not obj or seen[obj] then return nil end
  seen[obj] = true
  local kids = {}
  for i = 1, #(obj._kids or {}) do
    local child = dumpNode(obj._kids[i], seen)
    if child then kids[#kids + 1] = child end
  end
  local points = {}
  for i = 1, #(obj._points or {}) do
    local p = obj._points[i]
    local relTo, relPoint, x, y
    if type(p[2]) == "table" then
      relTo = nid(p[2])
      relPoint = type(p[3]) == "string" and p[3] or p[1]
      x = type(p[4]) == "number" and p[4] or 0
      y = type(p[5]) == "number" and p[5] or 0
    elseif type(p[2]) == "string" then
      relPoint = p[2]
      x = type(p[3]) == "number" and p[3] or 0
      y = type(p[4]) == "number" and p[4] or 0
    else
      x = type(p[2]) == "number" and p[2] or 0
      y = type(p[3]) == "number" and p[3] or 0
    end
    points[i] = {
      point = type(p[1]) == "string" and p[1] or "TOPLEFT",
      relTo = relTo,
      rel = relPoint,
      x = x,
      y = y,
    }
  end
  return {
    id = obj._pid,
    parentId = obj._parent and nid(obj._parent) or nil,
    name = obj._name,
    kind = obj.cooldown and "Cooldown" or obj._kind,
    cooldown = obj.cooldown,
    shown = obj.shown ~= false and (not obj.IsShown or obj:IsShown()),
    w = obj.w, h = obj.h,
    wordWrap = obj.wordWrap,
    text = obj.text or obj._text,
    texture = obj.texture,
    color = obj.color,
    r = obj.r, g = obj.g, b = obj.b,
    fontSize = obj.fontSize,
    alpha = obj.alpha,
    bg = obj.bgColor,
    border = obj.borderColor,
    value = obj.value,
    minv = obj.minv,
    maxv = obj.maxv,
    barColor = obj.barColor,
    vscroll = obj.vscroll,
    points = points,
    kids = kids,
  }
end

local function dumpNamed(name)
  local f = _G[name]
  if not f then return nil end
  return dumpNode(f, {})
end

local scenes = {}

local function addScene(id, title, frameName, theme)
  scenes[#scenes + 1] = {
    id = id,
    title = title,
    theme = theme,
    frame = dumpNamed(frameName),
    now = Stub.now,
  }
end

-- Feed in each theme
for _, theme in ipairs({ "graphite", "ember", "moonwell", "frost", "grove", "dusk", "brass" }) do
  addonNS.Profile().theme = theme
  addonNS.Fire("ED_PROFILE")
  paintFeed()
  addScene("feed-" .. theme, "Combat feed, " .. theme, "EavesDropForeverFrame", theme)
end

addonNS.Profile().theme = "graphite"
addonNS.OpenOptions()
addScene("options", "Options", "EavesDropForeverOptions", "graphite")

-- Periodic panel
Stub.spellNames = {
  [1752] = "Sinister Strike", [53] = "Backstab", [2098] = "Eviscerate",
  [1943] = "Rupture", [703] = "Garrote",
  [5277] = "Evasion", [1856] = "Vanish", [2983] = "Sprint",
}
Stub.spellDesc = {
  [1943] = "Finishing move that causes damage over 16 sec.",
  [703] = "Garrote the target, causing damage over 18 sec.",
}
C_Spell.GetSpellDescription = function(id) return Stub.spellDesc[id] or "Deals 10 Physical damage." end
C_Spell.GetSpellName = function(id)
  if Stub.spellNames and Stub.spellNames[id] then return Stub.spellNames[id] end
  return "Spell" .. tostring(id)
end
addonNS.Profile().periodPanel = true
addonNS.Fire("ED_PROFILE")
Stub.targetName = "Riverpaw"
Stub.now = 500
Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 1943)
Stub.Fire("UNIT_SPELLCAST_SENT", "player", "Riverpaw", "Cast-2", 703)
Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 703)
Stub.now = 506
addonNS.PeriodRefresh()
addScene("period", "Periodic effects", "EavesDropForeverPeriod", addonNS.Profile().theme)

-- Death recap
addonNS.Profile().deathRecap = true
addonNS.Profile().deathAuto = true
addonNS.Profile().deathNotes = true
addonNS.Fire("ED_PROFILE")
Stub.playerClass = "ROGUE"
Stub.playerClassName = "Rogue"
Stub.targetClass = "ROGUE"
Stub.targetClassName = "Rogue"
Stub.targetName = "Riverpaw"
Stub.now = 12.4
Stub.meterTotal = 1840
Stub.recapEvents = {
  { sourceName = "Riverpaw", spellName = "Garrote", spellId = 703, amount = 140, event = "SPELL_PERIODIC_DAMAGE", timestamp = 8, currentHP = 860, sourceClass = "ROGUE" },
  { sourceName = "Riverpaw", spellName = "Backstab", spellId = 53, amount = 220, event = "SPELL_DAMAGE", timestamp = 10, currentHP = 640, sourceClass = "ROGUE" },
  { sourceName = "Riverpaw", spellName = "Eviscerate", spellId = 2098, amount = 280, event = "SPELL_DAMAGE", timestamp = 11, currentHP = 360, sourceClass = "ROGUE" },
  { sourceName = "Riverpaw", spellName = "Sinister Strike", spellId = 1752, amount = 400, event = "SPELL_DAMAGE", timestamp = 12, overkill = 36, currentHP = 0, critical = true, sourceClass = "ROGUE" },
}
addonNS.ShowDeathRecap()
addScene("death", "Death recap", "EavesDropForeverDeath", addonNS.Profile().theme)

-- Segments
addonNS.Profile().segmentSave = true
addonNS.Profile().segmentMenu = true
addonNS.Profile().segmentReview = true
addonNS.Profile().segmentReplay = true
addonNS.Fire("ED_PROFILE")
Stub.instanceType = "none"
Stub.meterTotal = 1840
Stub.now = 800
Stub.combatLock = true
Stub.Fire("PLAYER_REGEN_DISABLED")
addonNS.MatchCast(1752)
Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 420, 1)
Stub.now = 801
addonNS.MatchCast(53)
Stub.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 610, 1)
Stub.now = 802.4
Stub.Fire("UNIT_COMBAT", "player", "HEAL", nil, 180, 2)
Stub.now = 808
Stub.combatLock = false
Stub.Fire("PLAYER_REGEN_ENABLED")
local session = addonNS.SegmentList()
session[#session + 1] = {
  id = "preview-kill", name = "Hogger  Kill", boss = true, result = "kill",
  start = 700, stop = 742, damage = 4200, heal = 220, hidden = false, plain = true, filled = true,
  lines = {}, instance = "party",
}
session[#session + 1] = {
  id = "preview-wipe", name = "Hogger  Wipe #1", boss = true, result = "wipe",
  start = 640, stop = 668, damage = 2100, heal = 90, hidden = false, plain = true, filled = true,
  lines = {}, instance = "party",
}
addonNS.OpenSegmentMenu()
addScene("segments", "Fight picker", "EavesDropForeverSegments", addonNS.Profile().theme)

local fight
for i = 1, #addonNS.SegmentList() do
  local row = addonNS.SegmentList()[i]
  if row and not row.boss then fight = row end
end
if not fight then fight = addonNS.SegmentList()[#addonNS.SegmentList()] end
if fight then
  fight.hidden = false
  fight.plain = true
  fight.filled = true
  fight.damage = 1840
  fight.heal = 180
  fight.taken = 260
  fight.spells = {
    [1752] = {
      id = 1752, name = "Sinister Strike", hits = 4, crits = 1, total = 1260, max = 610, avg = 315,
      school = 1, hitsKnown = true,
      targets = { { name = "Riverpaw", amount = 900 }, { name = "Defias Thug", amount = 360 } },
    },
    [53] = {
      id = 53, name = "Backstab", hits = 2, crits = 1, total = 580, max = 310, avg = 290,
      school = 1, hitsKnown = true,
      targets = { { name = "Riverpaw", amount = 580 } },
    },
    [2098] = {
      id = 2098, name = "Eviscerate", hits = 1, crits = 0, total = 410, max = 410, avg = 410,
      school = 1, hitsKnown = true,
      targets = { { name = "Riverpaw", amount = 410 } },
    },
    [1943] = {
      id = 1943, name = "Rupture", hits = 3, crits = 0, total = 210, max = 80, avg = 70,
      school = 1, hitsKnown = true,
      targets = { { name = "Riverpaw", amount = 210 } },
    },
  }
  fight.targets = { Riverpaw = 2100, ["Defias Thug"] = 360 }
  fight.lines = {
    { t = 0.4, name = "Sinister Strike", amount = 420, heal = false, spellId = 1752, school = 1 },
    { t = 1.2, name = "Backstab", amount = 610, heal = false, crit = true, spellId = 53, school = 1 },
    { t = 2.4, heal = true, amount = 180, who = "Field Medic" },
    { t = 3.1, name = "Eviscerate", amount = 310, heal = false, spellId = 2098, school = 1 },
    { t = 3.6, name = "Rupture", amount = 80, heal = false, spellId = 1943, school = 1 },
  }
  fight.start = 800
  fight.stop = 808
  fight.name = "Riverpaw"
  addonNS.SegmentPick({ kind = "past", id = fight.id, fight = fight })
  local review = _G.EavesDropForeverReview
  if review and review.tabs and review.tabs[2] and review.tabs[2].scripts.OnClick then
    review.tabs[2].scripts.OnClick()
  end
  addScene("review", "Fight review", "EavesDropForeverReview", addonNS.Profile().theme)

  addonNS.OpenReplay(fight.id)
  addonNS.ReplayPlay()
  addonNS.ReplayPulse(2.6)
  addonNS.ReplayPause()
  addScene("replay", "Fight replay", "EavesDropForeverReplay", addonNS.Profile().theme)
end

-- Records, swing timer, farm stats, share box. Rogue sample data.
addonNS.Profile().keepRecords = true
addonNS.ResetRecords()
addonNS.NoteRecord({ side = "right", amount = 1260, name = "Sinister Strike", key = 1, crit = true, icon = "Interface\\Icons\\Ability_Rogue_SinisterStrike", stamp = "12:00:04" })
addonNS.NoteRecord({ side = "right", amount = 610, name = "Backstab", key = 1, crit = true, icon = "Interface\\Icons\\Ability_Backstab", stamp = "12:00:05" })
addonNS.NoteRecord({ side = "right", amount = 410, name = "Eviscerate", key = 1, icon = "Interface\\Icons\\Ability_Rogue_Eviscerate", stamp = "12:00:06" })
addonNS.OpenRecords()
local recordsWin = _G.EavesDropForeverRecords
if recordsWin then
  for _, child in ipairs(recordsWin._kids or {}) do
    if child._text == "Reset" or (child.GetText and child:GetText() == "Reset") then
      child:Show()
    end
  end
end
addScene("records", "Records", "EavesDropForeverRecords", addonNS.Profile().theme)

addonNS.Profile().swingTimer = true
addonNS.Fire("ED_PROFILE")
Stub.Fire("PLAYER_SWING", 2.4, 0)
Stub.Fire("PLAYER_SWING", 1.6, 1)
Stub.now = Stub.now + 0.8
if addonNS.SwingRefresh then addonNS.SwingRefresh() end
addScene("swing", "Swing timer", "EavesDropForeverSwing", addonNS.Profile().theme)

addonNS.Profile().farmStats = true
addonNS.Fire("ED_PROFILE")
addonNS.FarmReset()
Stub.now = Stub.now + 180
Stub.money = 0
Stub.Fire("PLAYER_MONEY")
Stub.money = 84200
Stub.Fire("PLAYER_MONEY")
addonNS.FarmNoteKill()
addonNS.FarmNoteKill()
Stub.instanceType = "party"
Stub.Fire("PLAYER_ENTERING_WORLD")
Stub.money = 120000
Stub.Fire("PLAYER_MONEY")
Stub.xp = 400
Stub.Fire("PLAYER_XP_UPDATE")
addonNS.FarmNoteKill()
addonNS.OpenFarm()
if addonNS.FarmPaint then addonNS.FarmPaint() end
addScene("farm", "Farm stats", "EavesDropForeverFarm", addonNS.Profile().theme)

addonNS.Profile().shareFight = true
local shareLine = "Riverpaw  8s  1.84k dmg  230 dps  |  Sinister Strike 1.26k, Backstab 580, Eviscerate 410"
addonNS.OpenShareCopy(shareLine)
local shareWin = _G.EavesDropForeverShare
if shareWin and shareWin.box then shareWin.box:SetText(shareLine) end
addScene("share", "Share fight", "EavesDropForeverShare", addonNS.Profile().theme)

addonNS.Profile().incomingCC = true
addonNS.Fire("ED_PROFILE")
Stub.castAtPlayer = true
Stub.plates = { nameplate1 = "Creature-Mage" }
Stub.plateNames = { nameplate1 = "Defias Mage" }
Stub.casts = {
  nameplate1 = { startMS = (Stub.now - 0.6) * 1000, endMS = (Stub.now + 0.9) * 1000, spellId = 118 },
}
Stub.Fire("UNIT_SPELLCAST_START", "nameplate1", "Cast-P", Stub.Secret(118))
addScene("ccwarn", "Incoming crowd control", "EavesDropForeverCCWarn", addonNS.Profile().theme)

addonNS.SetFeedLayout("columns")
addonNS.ClearHistory()
addonNS.Push({ side = "left", amount = 310, name = "Eviscerate", icon = "Interface\\Icons\\Ability_Rogue_Eviscerate", r = 1, g = 0.3, b = 0.3 })
addonNS.Push({ side = "right", amount = 842, name = "Sinister Strike", icon = "Interface\\Icons\\Ability_Rogue_SinisterStrike", r = 1, g = 0.92, b = 0.55 })
addonNS.Push({ side = "mid", word = "+++Combat+++", r = 0.85, g = 0.85, b = 0.85 })
addonNS.redraw()
addScene("columns", "Two-column feed", "EavesDropForeverFrame", addonNS.Profile().theme)
addonNS.SetFeedLayout("list")

addonNS.SetFeedLayout("three")
addonNS.SetScrollMode("linked")
addonNS.ClearHistory()
addonNS.Push({ side = "left", amount = 310, name = "Eviscerate", icon = "Interface\\Icons\\Ability_Rogue_Eviscerate", r = 1, g = 0.3, b = 0.3 })
addonNS.Push({ side = "left", amount = 86, name = "Sinister Strike", icon = "Interface\\Icons\\Ability_Rogue_SinisterStrike", r = 1, g = 0.45, b = 0.35 })
addonNS.Push({ side = "right", amount = 842, name = "Sinister Strike", icon = "Interface\\Icons\\Ability_Rogue_SinisterStrike", r = 1, g = 0.92, b = 0.55 })
addonNS.Push({ side = "right", amount = 1260, name = "Eviscerate", icon = "Interface\\Icons\\Ability_Rogue_Eviscerate", r = 1, g = 0.82, b = 0.2, crit = true })
addonNS.Push({ side = "mid", word = "+120 XP", colorKey = "xp", icon = "Interface\\Icons\\INV_Misc_Book_09", r = 0.8, g = 0.4, b = 1 })
addonNS.Push({ side = "mid", word = "+18 Gold", colorKey = "money", icon = "Interface\\Icons\\INV_Misc_Coin_01", r = 1, g = 0.82, b = 0.2 })
addonNS.Push({ side = "mid", word = "Swords 21", colorKey = "skill", icon = "Interface\\Icons\\INV_Sword_04", r = 0.7, g = 0.85, b = 1 })
addonNS.redraw()
addScene("three-linked", "Three columns, linked by time", "EavesDropForeverFrame", addonNS.Profile().theme)

addonNS.SetScrollMode("independent")
addonNS.redraw()
addScene("three-independent", "Three columns, independent scroll", "EavesDropForeverFrame", addonNS.Profile().theme)

addonNS.ClearHistory()
for i = 1, 16 do
  addonNS.Push({
    side = "left", amount = 40 + i, name = "Eviscerate",
    icon = "Interface\\Icons\\Ability_Rogue_Eviscerate", r = 1, g = 0.3, b = 0.3,
  })
  addonNS.Push({
    side = "right", amount = 80 + i, name = "Sinister Strike",
    icon = "Interface\\Icons\\Ability_Rogue_SinisterStrike", r = 1, g = 0.92, b = 0.55,
  })
end
local wheel = addonNS.frame.scripts and addonNS.frame.scripts.OnMouseWheel
if wheel then wheel(addonNS.frame, -1) end
Stub.health = { player = 100 }
Stub.healthMax = { player = 1000 }
if addonNS.PaintLowHealth then addonNS.PaintLowHealth() end
addonNS.redraw()
addScene("lowhealth", "Low health while a column is scrolled", "EavesDropForeverFrame", addonNS.Profile().theme)
Stub.health = nil
Stub.healthMax = nil
if addonNS.PaintLowHealth then addonNS.PaintLowHealth() end
addonNS.SetFeedLayout("list")
addonNS.SetScrollMode("linked")
paintFeed()

addonNS.Profile().locked = false
addonNS.Fire("ED_PROFILE")
addonNS.frame:SetSize(340, 260)
addScene("grip", "Resize grip in use", "EavesDropForeverFrame", addonNS.Profile().theme)

addonNS.Profile().locked = false
addonNS.Fire("ED_PROFILE")
addScene("unlocked", "Unlocked title strip", "EavesDropForeverFrame", addonNS.Profile().theme)
addonNS.Profile().locked = true
addonNS.Fire("ED_PROFILE")
addScene("locked", "Locked title strip", "EavesDropForeverFrame", addonNS.Profile().theme)
addonNS.Profile().locked = false
addonNS.Fire("ED_PROFILE")

addonNS.Profile().crowdControl = true
addonNS.Profile().crowdLook = "box"
addonNS.Fire("ED_PROFILE")
Stub.loc = {
  { displayText = "Stun", iconTexture = "Interface\\Icons\\Spell_Frost_Stun", startTime = Stub.now - 1, duration = 4 },
}
Stub.Fire("LOSS_OF_CONTROL_ADDED")
if addonNS.PaintCrowd then addonNS.PaintCrowd() end
addScene("cctimer", "Crowd control timers", "EavesDropForeverLoc", addonNS.Profile().theme)

-- 1.8.0 labeled scenes: resize readout, profile share, layout button, column widths.
addonNS.Profile().locked = false
addonNS.Profile().resizeReadout = true
addonNS.Profile().layoutButton = true
addonNS.Profile().columnWidthEdit = true
addonNS.Profile().profileShare = true
addonNS.SetFeedLayout("list")
addonNS.Fire("ED_PROFILE")
paintFeed()
local gripBtn = _G.EavesDropForeverGrip
if gripBtn and gripBtn.scripts and gripBtn.scripts.OnMouseDown then gripBtn.scripts.OnMouseDown(gripBtn) end
addonNS.frame:SetSize(360, 240)
if addonNS.frame.scripts and addonNS.frame.scripts.OnSizeChanged then
  addonNS.frame.scripts.OnSizeChanged(addonNS.frame, 360, 240)
end
addScene("readout", "Live resize readout", "EavesDropForeverFrame", addonNS.Profile().theme)
if gripBtn and gripBtn.scripts and gripBtn.scripts.OnMouseUp then gripBtn.scripts.OnMouseUp(gripBtn) end

addScene("layout", "Title-bar layout button", "EavesDropForeverFrame", addonNS.Profile().theme)

addonNS.OpenOptions()
local function clickOption(name)
  for i = 1, #(Stub.frames or {}) do
    local f = Stub.frames[i]
    if f.GetText and f:GetText() == name and f.scripts and f.scripts.OnClick then
      f.scripts.OnClick(f)
      return true
    end
  end
  return false
end
clickOption("Display")
addonNS.SetFeedLayout("columns")
addonNS.Fire("ED_PROFILE")
if addonNS.RefreshOptions then addonNS.RefreshOptions() end
local optScroll = _G.EavesDropForeverOptionsScroll
if optScroll and optScroll.SetVerticalScroll then optScroll:SetVerticalScroll(4600) end
addScene("colwidth", "Column width controls", "EavesDropForeverOptions", "graphite")

clickOption("Display")
if addonNS.ExportProfile then
  local text = addonNS.ExportProfile()
  if _G.EavesDropForeverExport and text then _G.EavesDropForeverExport:SetText(text) end
end
if _G.EavesDropForeverImport then _G.EavesDropForeverImport:SetText("EDF180|0|1|{}") end
if optScroll and optScroll.SetVerticalScroll then optScroll:SetVerticalScroll(4740) end
addScene("profile", "Profile export and import", "EavesDropForeverOptions", "graphite")
if optScroll and optScroll.SetVerticalScroll then optScroll:SetVerticalScroll(0) end
local opt = _G.EavesDropForeverOptions
if opt then opt:Hide() end
addonNS.SetFeedLayout("list")
addonNS.Fire("ED_PROFILE")

local outPath = arg[1] or (here .. "/dump.json")
local fh = assert(io.open(outPath, "w"))
fh:write(encode({ version = addonNS.VERSION, scenes = scenes }))
fh:close()
print("wrote " .. outPath .. " scenes " .. tostring(#scenes))
