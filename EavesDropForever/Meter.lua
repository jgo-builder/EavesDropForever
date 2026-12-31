-- Live meter totals. During a fight the feed can show the damage meter's
-- current totals as the game hands them over. Secret totals are drawn and
-- not added, compared, or abbreviated. Off by default. No saved history.
local _, ns = ...
local Logic = ns.Logic
local secret = ns.Secret

local bar, dmgText, healText
local watching = false
local bus = CreateFrame("Frame")
ns.meterReads = 0

local function meterReady()
  return C_DamageMeter and Enum and Enum.DamageMeterType and Enum.DamageMeterSessionType
end

local function readTotal(kind)
  if not meterReady() then return nil end
  ns.meterReads = (ns.meterReads or 0) + 1
  local session = Enum.DamageMeterSessionType.Current
  local guid = UnitGUID and UnitGUID("player")
  if secret(guid) then guid = nil end
  local ok, data = pcall(C_DamageMeter.GetCombatSessionSourceFromType,
    session, Enum.DamageMeterType[kind], guid)
  if not ok or data == nil then return nil end
  if secret(data) then return data end
  if type(data) ~= "table" then return nil end
  return data.totalAmount
end

local function paintAmount(fs, amount, live)
  if not fs then return end
  if amount == nil then
    fs:SetText("")
    return
  end
  if secret(amount) or live then
    -- During a fight, draw the total as handed over. No abbreviate or compare.
    fs:SetFormattedText("%s", amount)
    return
  end
  local text = Logic.MeterText(amount, (ns.Profile() and ns.Profile().abbreviate) or "short")
  if text then
    fs:SetText(text)
  else
    fs:SetFormattedText("%s", amount)
  end
end

local function ensure()
  if bar then return bar end
  bar = CreateFrame("Frame", "EavesDropForeverMeter", UIParent)
  bar:SetSize(200, 18)
  if ns.frame then
    bar:SetPoint("TOP", ns.frame, "BOTTOM", 0, -2)
  else
    bar:SetPoint("CENTER", 300, -80)
  end
  dmgText = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  dmgText:SetPoint("LEFT", 4, 0)
  healText = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  healText:SetPoint("RIGHT", -4, 0)
  bar:Hide()
  return bar
end

local function clear()
  if dmgText then dmgText:SetText("") end
  if healText then healText:SetText("") end
  if bar then bar:Hide() end
end

local function showTotals(live)
  if not ns.On("liveMeter") then
    clear()
    return
  end
  if not meterReady() then
    ensure()
    clear()
    return
  end
  local dmg = readTotal("DamageDone")
  local heal = readTotal("HealingDone")
  if dmg == nil and heal == nil then
    clear()
    return
  end
  local f = ensure()
  f:Show()
  paintAmount(dmgText, dmg, live)
  paintAmount(healText, heal, live)
  if dmgText and dmg ~= nil and not secret(dmg) then
    local prefix = live and "Damage " or "Damage "
    local body = dmgText:GetText() or ""
    dmgText:SetText(prefix .. body)
  elseif dmgText and secret(dmg) then
    dmgText:SetFormattedText("Damage %s", dmg)
  end
  if healText and heal ~= nil and not secret(heal) then
    local body = healText:GetText() or ""
    healText:SetText("Healing " .. body)
  elseif healText and secret(heal) then
    healText:SetFormattedText("Healing %s", heal)
  end
  ns.meterDamage = dmg
  ns.meterHealing = heal
end

function ns.MeterRefresh(live)
  showTotals(live and true or false)
end

function ns.MeterReads()
  return ns.meterReads or 0
end

local function onEvent(_, event)
  if not ns.On("liveMeter") then return end
  if event == "PLAYER_REGEN_DISABLED" then
    showTotals(true)
  elseif event == "DAMAGE_METER_CURRENT_SESSION_UPDATED" then
    local live = true
    if InCombatLockdown then
      local ok, v = pcall(InCombatLockdown)
      if ok then live = v and true or false end
    end
    showTotals(live)
  elseif event == "PLAYER_REGEN_ENABLED" then
    showTotals(false)
    if C_Timer and C_Timer.After then
      C_Timer.After(1, function()
        if ns.On("liveMeter") then showTotals(false) end
      end)
    end
  end
end

bus:SetScript("OnEvent", onEvent)

local function setWatch(on)
  local events = {
    "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED",
    "DAMAGE_METER_CURRENT_SESSION_UPDATED",
  }
  if on and not watching then
    for i = 1, #events do pcall(bus.RegisterEvent, bus, events[i]) end
    watching = true
  elseif (not on) and watching then
    for i = 1, #events do pcall(bus.UnregisterEvent, bus, events[i]) end
    watching = false
  end
end

function ns.SyncMeter()
  local on = ns.On("liveMeter")
  setWatch(on)
  ns.meterWatching = on and true or false
  if not on then
    clear()
    return
  end
end

function ns.MeterWatching()
  return watching
end

ns.Listen("ED_LOGIN", ns.SyncMeter)
ns.Listen("ED_PROFILE", ns.SyncMeter)
