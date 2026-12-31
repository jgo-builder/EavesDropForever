-- Offline checks for the 1.4 launcher registry, periodic panel, meter totals,
-- and death recap. Loaded from tests/run.lua after the stub has logged in.
return function(check, Stub, here, addonNS)
  local Logic = addonNS.Logic

  check("period panel default off", addonNS.Profile().periodPanel == false)
  check("live meter default off", addonNS.Profile().liveMeter == false)
  check("death history default off", addonNS.Profile().deathHistory == false)
  check("period idle while off", addonNS.PeriodWatching and addonNS.PeriodWatching() == false)
  check("meter idle while off", addonNS.MeterWatching and addonNS.MeterWatching() == false)

  -- Launcher registry
  local ldb = LibStub and LibStub("LibDataBroker-1.1", true)
  local launcher = ldb and ldb:GetDataObjectByName("EavesDropForever")
  check("display finds launcher", launcher ~= nil)
  check("launcher label", launcher and launcher.label == "EavesDrop Forever")
  check("launcher icon", launcher and launcher.icon ~= nil)
  local shown = addonNS.frame and addonNS.frame:IsShown()
  local okClick, clickErr = pcall(function()
    launcher.OnClick(nil, "LeftButton")
  end)
  check("left click toggles feed", okClick and addonNS.frame:IsShown() ~= shown, tostring(clickErr))
  if addonNS.frame and shown then addonNS.frame:Show() end

  local again = ldb:NewDataObject("EavesDropForever", { type = "launcher", icon = launcher.icon })
  check("duplicate publish refused", again == nil)
  local seen = 0
  for name in ldb:DataObjectIterator() do
    if name == "EavesDropForever" then seen = seen + 1 end
  end
  check("one launcher after republish", seen == 1)
  check("missing name is empty", ldb:GetDataObjectByName("NoSuchLauncher") == nil)

  local oldIcon = launcher.icon
  launcher.icon = "Interface\\Icons\\INV_Misc_QuestionMark"
  check("icon change visible later", ldb:GetDataObjectByName("EavesDropForever").icon
    == "Interface\\Icons\\INV_Misc_QuestionMark")
  launcher.icon = oldIcon

  local beforeLib = ldb
  assert(loadfile(here .. "/../EavesDropForever/Libs/Broker.lua"))("EavesDropForever", {})
  check("existing registry kept", LibStub("LibDataBroker-1.1", true) == beforeLib)

  local iconLib = LibStub("LibDBIcon-1.0", true)
  local button = iconLib and iconLib.GetMinimapButton and iconLib:GetMinimapButton("EavesDropForever")
  check("minimap button exists", button ~= nil)
  addonNS.Profile().minimap = false
  if addonNS.db.minimap then addonNS.db.minimap.hide = true end
  addonNS.SyncLauncher()
  check("hide saved", EavesDropForeverDB.minimap and EavesDropForeverDB.minimap.hide == true)
  check("button hidden", button and button:IsShown() == false)
  addonNS.SyncLauncher()
  check("hide survives reload sync", button and button:IsShown() == false
    and EavesDropForeverDB.minimap.hide == true)
  addonNS.Profile().minimap = true
  addonNS.db.minimap.hide = false
  addonNS.SyncLauncher()

  -- Missing registry: older button still appears. Separate process so LibStub is empty.
  local missing = os.tmpname()
  local script = io.open(missing, "w")
  script:write(string.format([[
    local here = %q
    package.path = here .. "/?.lua;" .. package.path
    local Stub = dofile(here .. "/wow_stub.lua")
    Stub.Install()
    local ns = {}
    local files = {
      "Logic.lua", "Credits.lua", "Core.lua", "Frames.lua", "Debug.lua", "Match.lua", "Display.lua",
      "Combat.lua", "Notices.lua", "Death.lua", "Period.lua", "Meter.lua",
      "SCT.lua", "Options.lua", "Menu.lua", "Launcher.lua",
    }
    for _, file in ipairs(files) do
      assert(loadfile(here .. "/../EavesDropForever/" .. file))("EavesDropForever", ns)
    end
    EavesDropForeverDB = nil
    Stub.Fire("ADDON_LOADED", "EavesDropForever")
    Stub.Fire("PLAYER_LOGIN")
    local mini = _G.EavesDropForeverMinimap
    local ldbBtn = _G.LibDBIcon10_EavesDropForever
    if mini and mini:IsShown() and not ldbBtn then os.exit(0) end
    os.exit(1)
  ]], here))
  script:close()
  local missingOk = os.execute("lua5.1 " .. missing)
  os.remove(missing)
  check("minimap button without registry", missingOk == 0 or missingOk == true)

  -- Periodic panel
  Stub.spellDesc = Stub.spellDesc or {}
  Stub.spellDesc[172] = "Corrupts the target, causing 40 Shadow damage over 18 sec."
  C_Spell.GetSpellDescription = function(id)
    if Stub.spellDesc and Stub.spellDesc[id] then return Stub.spellDesc[id] end
    return "Deals 10 Fire damage."
  end
  Stub.targetName = "Boar"
  addonNS.Profile().periodPanel = true
  addonNS.Fire("ED_PROFILE")
  check("period watches when on", addonNS.PeriodWatching() == true)
  local okCast, castErr = pcall(Stub.Fire, "UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 172)
  check("periodic cast no error", okCast, tostring(castErr))
  addonNS.PeriodRefresh()
  check("periodic cast adds one row", addonNS.PeriodRows() == 1, "rows " .. tostring(addonNS.PeriodRows()))

  Stub.now = Stub.now + 26
  addonNS.PeriodRefresh()
  check("row gone after duration", addonNS.PeriodRows() == 0, "rows " .. tostring(addonNS.PeriodRows()))

  Stub.now = 200
  addonNS.db.learned[172] = addonNS.db.learned[172] or { tally = {} }
  addonNS.db.learned[172].duration = 24
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 172)
  addonNS.PeriodRefresh()
  local effects = addonNS.MatchEffects()
  local learnedLeft = effects[1] and Logic.Remain(effects[1].ends, GetTime())
  check("learned duration used", learnedLeft ~= nil and learnedLeft > 20, tostring(learnedLeft))

  Stub.targetName = Stub.Secret("Hidden")
  local okSecretName, secretNameErr = pcall(function()
    Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", 172)
    addonNS.PeriodRefresh()
  end)
  check("secret target name no error", okSecretName, tostring(secretNameErr))
  Stub.targetName = "Boar"

  addonNS.Profile().periodPanel = false
  addonNS.Fire("ED_PROFILE")
  check("period stops when off", addonNS.PeriodWatching() == false)
  check("period rows cleared", addonNS.PeriodRows() == 0)
  local panel = _G.EavesDropForeverPeriod
  check("period panel hidden", not panel or panel:IsShown() == false)

  -- Live meter totals
  addonNS.Profile().liveMeter = false
  addonNS.Fire("ED_PROFILE")
  Stub.meterReads = 0
  Stub.combatLock = true
  local okCombat, combatErr = pcall(function()
    Stub.Fire("PLAYER_REGEN_DISABLED")
  end)
  check("meter silent while off", okCombat and (Stub.meterReads or 0) == 0, tostring(combatErr)
    .. " reads " .. tostring(Stub.meterReads))
  Stub.Fire("PLAYER_REGEN_ENABLED")
  Stub.combatLock = false

  addonNS.Profile().liveMeter = true
  addonNS.Fire("ED_PROFILE")
  check("meter watches when on", addonNS.MeterWatching() == true)
  Stub.meterTotal = Stub.Secret(4321)
  Stub.combatLock = true
  local okSecretMeter, secretMeterErr = pcall(function()
    Stub.Fire("PLAYER_REGEN_DISABLED")
    addonNS.MeterRefresh(true)
  end)
  check("secret meter total no error", okSecretMeter, tostring(secretMeterErr))
  check("secret meter drawn", addonNS.meterDamage ~= nil)

  Stub.meterTotal = 2500
  Stub.combatLock = false
  local okAfter, afterErr = pcall(function()
    Stub.Fire("PLAYER_REGEN_ENABLED")
    addonNS.MeterRefresh(false)
  end)
  check("readable total after combat", okAfter and addonNS.meterDamage == 2500, tostring(afterErr))

  local savedMeter = C_DamageMeter
  C_DamageMeter = nil
  local okMissing, missingErr = pcall(function() addonNS.MeterRefresh(false) end)
  check("missing meter no error", okMissing, tostring(missingErr))
  C_DamageMeter = savedMeter

  addonNS.Profile().liveMeter = false
  addonNS.Fire("ED_PROFILE")
  check("meter stops when off", addonNS.MeterWatching() == false)

  -- Death recap
  addonNS.Profile().deathRecap = true
  addonNS.Profile().deathAuto = true
  addonNS.Fire("ED_PROFILE")
  Stub.recapEvents = {}
  local deathWin = _G.EavesDropForeverDeath
  if deathWin then deathWin:Hide() end
  local okDeath, deathErr = pcall(Stub.Fire, "PLAYER_DEAD")
  deathWin = _G.EavesDropForeverDeath
  check("death opens recap", okDeath and deathWin and deathWin:IsShown(), tostring(deathErr))

  Stub.recapEvents = nil
  local okEmpty, emptyErr = pcall(addonNS.ShowDeathRecap)
  check("missing recap no error", okEmpty, tostring(emptyErr))

  Stub.recapEvents = {
    { sourceName = Stub.Secret("Killer"), spellName = "Fireball", amount = 900, event = "SPELL_DAMAGE" },
  }
  local okKiller, killerErr = pcall(addonNS.ShowDeathRecap)
  check("secret killer no error", okKiller, tostring(killerErr))

  StaticPopup1 = Stub.Frame()
  StaticPopup1:Show()
  addonNS.ShowDeathRecap()
  check("release dialog stays", StaticPopup1:IsShown() == true)

  check("death sentence skips secret", Logic.DeathSentence({
    name = "Fireball", who = Stub.Secret("Killer"), amount = 10,
  }) == nil)

  addonNS.Profile().deathHistory = true
  addonNS.Fire("ED_PROFILE")
  Stub.recapEvents = {
    { sourceName = "Bandit", spellName = "Sinister Strike", amount = 400, event = "SPELL_DAMAGE" },
  }
  addonNS.ShowDeathRecap()
  check("death history saved locally", addonNS.DeathHistory()[1] ~= nil)

  addonNS.Profile().deathRecap = false
  addonNS.Fire("ED_PROFILE")
  deathWin = _G.EavesDropForeverDeath
  if deathWin then deathWin:Hide() end
  Stub.Fire("PLAYER_DEAD")
  check("death recap idle while off", not deathWin or deathWin:IsShown() == false)
  addonNS.Profile().deathRecap = true
  addonNS.Profile().deathAuto = true
  addonNS.Fire("ED_PROFILE")
end
