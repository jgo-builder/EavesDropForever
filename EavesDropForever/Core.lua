-- EavesDrop Forever 1.7.1
-- Built on Darren's v0.7 Forever path: UNIT_COMBAT for hits, combat-log line
-- colour for outgoing classification, COMBAT_TEXT_UPDATE for notices.
-- COMBAT_LOG_EVENT_UNFILTERED is restricted and is never registered.
local ADDON, ns = ...
ns.ADDON = ADDON
ns.Logic = ns.Logic
local Logic = ns.Logic

ns.issecretvalue = issecretvalue
ns.VERSION = Logic.VERSION

local function secret(v) return Logic.IsSecret(v) end
ns.Secret = secret

function ns.Print(msg)
  if secret(msg) then
    print("|cffd8b56aEavesDrop|r [hidden]")
    return
  end
  print("|cffd8b56aEavesDrop|r " .. tostring(msg))
end

function ns.CharKey()
  local name = UnitName and UnitName("player")
  local realm = GetRealmName and GetRealmName()
  if secret(name) or not name then name = "Unknown" end
  if secret(realm) or not realm then realm = "Realm" end
  return name .. "-" .. realm
end

function ns.Profile()
  if not ns.db then return Logic.DefaultProfile() end
  return Logic.ActiveProfile(ns.db, ns.CharKey())
end

function ns.On(key)
  return Logic.FeatureOn(ns.Profile(), key)
end

local listeners = {}
function ns.Listen(event, fn)
  listeners[event] = listeners[event] or {}
  listeners[event][#listeners[event] + 1] = fn
end

function ns.Fire(event, ...)
  local list = listeners[event]
  if not list then return end
  for i = 1, #list do list[i](...) end
end

-- Event registry. A feature that is off unregisters its events.
local bus = CreateFrame("Frame")
local wanted = {} -- event -> count of features
local unitWanted = {} -- event -> { unit -> count }

local function applyEvent(event)
  local n = wanted[event] or 0
  if n > 0 then
    pcall(bus.RegisterEvent, bus, event)
  else
    pcall(bus.UnregisterEvent, bus, event)
  end
end

function ns.NeedEvent(event)
  wanted[event] = (wanted[event] or 0) + 1
  applyEvent(event)
end

function ns.DropEvent(event)
  wanted[event] = math.max(0, (wanted[event] or 0) - 1)
  applyEvent(event)
end

function ns.NeedUnit(event, unit)
  unitWanted[event] = unitWanted[event] or {}
  unitWanted[event][unit] = (unitWanted[event][unit] or 0) + 1
  pcall(bus.RegisterEvent, bus, event)
end

bus:SetScript("OnEvent", function(_, event, ...)
  ns.Fire(event, ...)
end)
ns.bus = bus

local stampAt, stampText = nil, nil
function ns.NowStamp()
  local now = GetTime()
  if stampText and stampAt and now - stampAt < 1 then return stampText end
  stampAt = now
  stampText = date("%H:%M:%S")
  return stampText
end

function ns.SafeName(unit)
  if not unit or secret(unit) then return nil end
  local name = UnitName(unit)
  if secret(name) then return name end -- still displayable
  return name
end

function ns.SpellIcon(spell)
  -- A secret name must not be boolean-tested, and GetSpellTexture errors on one.
  if secret(spell) or spell == nil then
    return "Interface\\Icons\\INV_Misc_QuestionMark"
  end
  if C_Spell and C_Spell.GetSpellTexture then
    local ok, icon = pcall(C_Spell.GetSpellTexture, spell)
    if ok and icon and not secret(icon) then return icon end
  end
  return "Interface\\Icons\\INV_Misc_QuestionMark"
end

function ns.SpellName(spell)
  if secret(spell) or spell == nil then return nil end
  if C_Spell and C_Spell.GetSpellName then
    local ok, name = pcall(C_Spell.GetSpellName, spell)
    if ok then return name end
  end
  return nil
end

-- Colour the player's combat-log filter so COMBAT_LOG_MESSAGE colours mean
-- something. Written at logout, same as v0.7: a live filter change can break
-- Blizzard's log. The message text is never read.
local function copy(v) return Logic.Copy(v) end

function ns.WriteLogColors()
  local saved = Blizzard_CombatLog_Filters
  local filter = saved and saved.filters and saved.filters[saved.currentFilter or 1]
  if not filter or not ns.db then return end
  local profile = ns.Profile()
  if not profile.colors then
    local old = ns.db.backup and ns.db.backup[filter.name]
    if old then
      filter.settings, filter.colors = old.settings, old.colors
      ns.db.backup[filter.name] = nil
    end
    return
  end
  ns.db.backup = ns.db.backup or {}
  ns.db.backup[filter.name] = ns.db.backup[filter.name]
    or { settings = copy(filter.settings), colors = copy(filter.colors) }
  filter.settings = filter.settings or {}
  filter.settings.lineColoring = true
  filter.settings.lineColorPriority = 3
  filter.settings.lineHighlighting = false
  filter.colors = filter.colors or {}
  filter.colors.eventColoring = filter.colors.eventColoring or {}
  filter.colors.highlightedEvents = {}
  for event, kind in pairs(Logic.LINE_KINDS) do
    local c = Logic.LINE_COLORS[kind]
    filter.colors.eventColoring[event] = { r = c[1], g = c[2], b = c[3], a = 1 }
  end
  -- Done To: Me is written at logout only, never live.
  if ns.db.hoverWho then
    ns.db.doneToBackup = ns.db.doneToBackup or copy(filter.settings)
    filter.settings.doneToMe = true
  elseif ns.db.doneToBackup then
    filter.settings.doneToMe = ns.db.doneToBackup.doneToMe
    ns.db.doneToBackup = nil
  end
end

function ns.KeepLogLines()
  if C_CombatLog and C_CombatLog.SetFilteredEventsEnabled then
    pcall(C_CombatLog.SetFilteredEventsEnabled, true)
  end
end

local function ensureCharProfile()
  local key = ns.CharKey()
  if ns.db.profileMode == "character" and not ns.db.profiles[key] then
    ns.db.profiles[key] = Logic.Copy(ns.db.profiles.shared)
  end
end

function ns.SetProfileMode(mode)
  ns.db.profileMode = (mode == "character") and "character" or "shared"
  ensureCharProfile()
  ns.Fire("ED_PROFILE")
end

function ns.ResetProfile()
  local key = ns.db.profileMode == "character" and ns.CharKey() or "shared"
  ns.db.profiles[key] = Logic.DefaultProfile()
  ns.Fire("ED_PROFILE")
end

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:RegisterEvent("PLAYER_LOGOUT")
login:RegisterEvent("ADDON_LOADED")
login:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" and arg1 == ADDON then
    EavesDropForeverDB = Logic.Migrate(EavesDropForeverDB)
    ns.db = EavesDropForeverDB
  elseif event == "PLAYER_LOGIN" then
    EavesDropForeverDB = Logic.Migrate(EavesDropForeverDB or ns.db)
    ns.db = EavesDropForeverDB
    ensureCharProfile()
    ns.KeepLogLines()
    ns.Fire("ED_LOGIN")
    if ns.db.migratedFrom == "0.7" and not ns.db.migrateNote then
      ns.db.migrateNote = true
      ns.Print("settings from 0.7 were kept. /ed opens options.")
    end
  elseif event == "PLAYER_LOGOUT" then
    ns.WriteLogColors()
  end
end)
