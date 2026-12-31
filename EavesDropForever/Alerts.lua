-- Proc and reactive alerts as middle notices. Each kind has its own switch.
-- SPELL_ACTIVATION_OVERLAY_SHOW gives a plain spellID. Riposte uses UNIT_COMBAT
-- dodge or parry. Cooldown ready is shown only when the cooldown is readable.
local _, ns = ...
local secret = ns.Secret

local watching = false
local lastRiposte = 0
local riposteWasReady = true
local RIPOSTE = 14251
local SWORD_SPEC = {
  [13964] = true, [13965] = true, [16459] = true, [16460] = true, [16511] = true,
}

local bus = CreateFrame("Frame")

local function notice(word, spellId, icon)
  ns.Push({
    side = "mid",
    word = word,
    name = ns.SpellName(spellId) or word,
    spellId = spellId,
    icon = icon or ns.SpellIcon(spellId),
    r = 1, g = 0.82, b = 0.2,
    proc = true,
  })
  if ns.PlayCue then ns.PlayCue("proc") end
end

local function overlay(spellID)
  if secret(spellID) then return end
  local id = tonumber(spellID)
  if not id then return end
  if ns.On("procSwordSpec") and SWORD_SPEC[id] then
    notice("Sword Specialization", id)
    return
  end
  if ns.On("procWeapon") then
    notice((ns.SpellName(id) or "Proc") .. "!", id)
  end
end

local function riposte(unit, action)
  if not ns.On("procRiposte") then return end
  if secret(unit) or secret(action) then return end
  if unit ~= "player" then return end
  if action ~= "DODGE" and action ~= "PARRY" then return end
  local now = GetTime()
  if now - lastRiposte < 1 then return end
  lastRiposte = now
  notice("Riposte ready", RIPOSTE)
end

local function cooldownReady()
  if not ns.On("procCooldown") then return end
  if not (C_Spell and C_Spell.GetSpellCooldown) then return end
  local ok, info = pcall(C_Spell.GetSpellCooldown, RIPOSTE)
  if not ok or info == nil or secret(info) then return end
  if type(info) ~= "table" then return end
  if secret(info.duration) or secret(info.startTime) then return end
  local duration = tonumber(info.duration)
  local ready = not duration or duration <= 0
  if ready and not riposteWasReady then
    notice("Riposte ready", RIPOSTE)
  end
  riposteWasReady = ready
end

local function setWatch(on)
  if on and not watching then
    pcall(bus.RegisterEvent, bus, "SPELL_ACTIVATION_OVERLAY_SHOW")
    pcall(bus.RegisterEvent, bus, "UNIT_COMBAT")
    pcall(bus.RegisterEvent, bus, "SPELL_UPDATE_COOLDOWN")
    watching = true
  elseif (not on) and watching then
    pcall(bus.UnregisterEvent, bus, "SPELL_ACTIVATION_OVERLAY_SHOW")
    pcall(bus.UnregisterEvent, bus, "UNIT_COMBAT")
    pcall(bus.UnregisterEvent, bus, "SPELL_UPDATE_COOLDOWN")
    watching = false
  end
end

bus:SetScript("OnEvent", function(_, event, ...)
  if not ns.On("procAlerts") then return end
  if event == "SPELL_ACTIVATION_OVERLAY_SHOW" then
    overlay(...)
  elseif event == "UNIT_COMBAT" then
    local unit, action = ...
    riposte(unit, action)
  elseif event == "SPELL_UPDATE_COOLDOWN" then
    cooldownReady()
  end
end)

function ns.SyncAlerts()
  setWatch(ns.On("procAlerts"))
end

function ns.AlertsWatching()
  return watching
end

ns.Listen("ED_LOGIN", ns.SyncAlerts)
ns.Listen("ED_PROFILE", ns.SyncAlerts)
