-- Rogue upkeep notices. Poison state comes from GetWeaponEnchantInfo when
-- those values are readable. Slice and Dice is estimated from the player's
-- own cast, because auras cannot be read in combat. Off by default.
local _, ns = ...
local secret = ns.Secret

local watching = false
local lastPoisonWarn = 0
local sndEnds = nil
local sndWarned = false
local SND = 5171
local LOW_CHARGES = 3
local EXPIRE_MS = 60000

local function rogue()
  if not UnitClass then return false end
  local _, class = UnitClass("player")
  if secret(class) then return false end
  return class == "ROGUE"
end

local function inCombat()
  if InCombatLockdown then
    local ok, v = pcall(InCombatLockdown)
    if ok and v then return true end
  end
  return false
end

local function notice(word)
  ns.Push({
    side = "mid", word = word, name = word,
    icon = "Interface\\Icons\\Ability_Poisons",
    r = 0.4, g = 0.9, b = 0.4,
  })
end

local function readEnchant()
  if not GetWeaponEnchantInfo then return nil end
  local ok, mh, mhExp, mhCharges, _, oh, ohExp, ohCharges = pcall(GetWeaponEnchantInfo)
  if not ok then return nil end
  if secret(mh) or secret(oh) or secret(mhExp) or secret(ohExp) or secret(mhCharges) or secret(ohCharges) then
    return nil
  end
  return {
    mh = mh and true or false, mhExp = tonumber(mhExp), mhCharges = tonumber(mhCharges),
    oh = oh and true or false, ohExp = tonumber(ohExp), ohCharges = tonumber(ohCharges),
  }
end

local function checkPoison()
  if not ns.On("rogueUpkeep") or not rogue() then return end
  local info = readEnchant()
  if not info then return end
  local now = GetTime()
  if now - lastPoisonWarn < 8 then return end
  if not info.mh and not info.oh then
    lastPoisonWarn = now
    notice("Poison missing")
    return
  end
  if (info.mh and info.mhExp and info.mhExp > 0 and info.mhExp < EXPIRE_MS)
      or (info.oh and info.ohExp and info.ohExp > 0 and info.ohExp < EXPIRE_MS) then
    lastPoisonWarn = now
    notice("Poison expiring")
    return
  end
  if (info.mhCharges and info.mhCharges > 0 and info.mhCharges <= LOW_CHARGES)
      or (info.ohCharges and info.ohCharges > 0 and info.ohCharges <= LOW_CHARGES) then
    lastPoisonWarn = now
    notice("Poison charges low")
  end
end

local function sndDuration()
  local cp = 0
  if GetComboPoints then
    local ok, n = pcall(GetComboPoints, "player", "target")
    if ok and not secret(n) then cp = tonumber(n) or 0 end
  end
  if cp < 1 then cp = 1 end
  if cp > 5 then cp = 5 end
  return 9 + 3 * cp
end

function ns.UpkeepCast(spellID)
  if not ns.On("rogueUpkeep") then return end
  if secret(spellID) then return end
  if tonumber(spellID) ~= SND then return end
  sndEnds = GetTime() + sndDuration()
  sndWarned = false
end

local function checkSnd()
  if not ns.On("rogueUpkeep") or not sndEnds then return end
  local left = sndEnds - GetTime()
  if left <= 0 then
    notice("Slice and Dice faded")
    sndEnds = nil
    sndWarned = false
  elseif left <= 3 and not sndWarned then
    notice("Slice and Dice fading")
    sndWarned = true
  end
end

local bus = CreateFrame("Frame")
local ticker

local function setWatch(on)
  if on and not watching then
    pcall(bus.RegisterEvent, bus, "UNIT_INVENTORY_CHANGED")
    pcall(bus.RegisterEvent, bus, "PLAYER_REGEN_ENABLED")
    pcall(bus.RegisterEvent, bus, "PLAYER_ENTERING_WORLD")
    watching = true
    if C_Timer and C_Timer.NewTicker then
      ticker = C_Timer.NewTicker(1, function()
        checkPoison()
        checkSnd()
      end)
    end
  elseif (not on) and watching then
    pcall(bus.UnregisterEvent, bus, "UNIT_INVENTORY_CHANGED")
    pcall(bus.UnregisterEvent, bus, "PLAYER_REGEN_ENABLED")
    pcall(bus.UnregisterEvent, bus, "PLAYER_ENTERING_WORLD")
    watching = false
    if ticker then ticker:Cancel() ticker = nil end
  end
end

bus:SetScript("OnEvent", function(_, event, unit)
  if not ns.On("rogueUpkeep") then return end
  if event == "UNIT_INVENTORY_CHANGED" and unit and unit ~= "player" then return end
  -- Poison notices fire out of combat, or as a safe notice when values are readable.
  if inCombat() and event ~= "PLAYER_REGEN_ENABLED" then
    checkSnd()
    return
  end
  checkPoison()
  checkSnd()
end)

function ns.SyncUpkeep()
  setWatch(ns.On("rogueUpkeep"))
end

function ns.UpkeepWatching()
  return watching
end

function ns.UpkeepCheck()
  checkPoison()
  checkSnd()
end

ns.Listen("ED_LOGIN", ns.SyncUpkeep)
ns.Listen("ED_PROFILE", ns.SyncUpkeep)
