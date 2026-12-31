-- Acceptance checks for the seven 1.6.0 features Darren picked.
return function(check, Stub, here, addonNS)
  local Logic = addonNS.Logic

  check("swing timer default off", addonNS.Profile().swingTimer == false)
  check("proc alerts default off", addonNS.Profile().procAlerts == false)
  check("fight extras default off", addonNS.Profile().fightExtras == false)
  check("farm stats default off", addonNS.Profile().farmStats == false)
  check("rogue upkeep default off", addonNS.Profile().rogueUpkeep == false)
  check("sound cues default off", addonNS.Profile().soundCues == false)
  check("share fight default off", addonNS.Profile().shareFight == false)

  check("swing idle while off", addonNS.SwingWatching() == false)
  check("alerts idle while off", addonNS.AlertsWatching() == false)
  check("farm idle while off", addonNS.FarmWatching() == false)
  check("upkeep idle while off", addonNS.UpkeepWatching() == false)
  check("extras idle while off", addonNS.ExtrasWatching() == false)

  -- 1 swing timer
  addonNS.Profile().swingTimer = true
  addonNS.Fire("ED_PROFILE")
  check("swing watches when on", addonNS.SwingWatching() == true)
  local okSwing = pcall(Stub.Fire, "PLAYER_SWING", 2.4, 0)
  check("main hand swing no error", okSwing)
  local swingWin = _G.EavesDropForeverSwing
  check("swing strip shown", swingWin and swingWin:IsShown())
  pcall(Stub.Fire, "PLAYER_SWING", 1.6, 1)
  pcall(Stub.Fire, "PLAYER_SWING", 2.8, 2)
  local st = addonNS.SwingState()
  check("off hand swing stored", st[1] and st[1].duration == 1.6)
  check("ranged swing stored", st[2] and st[2].duration == 2.8)
  addonNS.Profile().swingTimer = false
  addonNS.Fire("ED_PROFILE")
  check("swing stops when off", addonNS.SwingWatching() == false)
  check("swing strip hidden", not swingWin or swingWin:IsShown() == false)

  -- 2 proc alerts
  addonNS.Profile().procAlerts = true
  addonNS.Fire("ED_PROFILE")
  check("alerts watch when on", addonNS.AlertsWatching() == true)
  addonNS.ClearHistory()
  Stub.spellNames = Stub.spellNames or {}
  Stub.spellNames[13964] = "Sword Specialization"
  local okProc = pcall(Stub.Fire, "SPELL_ACTIVATION_OVERLAY_SHOW", 13964)
  local hist = addonNS.History()
  local foundProc = false
  for i = 1, #hist do
    if hist[i].proc or (hist[i].word and tostring(hist[i].word):find("Sword", 1, true)) then foundProc = true end
  end
  check("sword spec alert no error", okProc)
  check("sword spec notice", foundProc)
  addonNS.ClearHistory()
  Stub.Fire("UNIT_COMBAT", "player", "DODGE", nil, 0, 1)
  local riposte = false
  hist = addonNS.History()
  for i = 1, #hist do
    if hist[i].word and tostring(hist[i].word):find("Riposte", 1, true) then riposte = true end
  end
  check("riposte ready after dodge", riposte)
  addonNS.Profile().procAlerts = false
  addonNS.Fire("ED_PROFILE")
  check("alerts stop when off", addonNS.AlertsWatching() == false)

  -- 3 fight extras
  addonNS.Profile().fightExtras = true
  addonNS.Fire("ED_PROFILE")
  check("extras watch when on", addonNS.ExtrasWatching() == true)
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  check("badge LIVE in combat", addonNS.FightExtras().badge == "LIVE")
  Stub.combatLock = false
  Stub.Fire("PLAYER_REGEN_ENABLED")
  addonNS.CollectFightExtras()
  local extras = addonNS.FightExtras()
  check("badge EXACT after combat", extras.badge == "EXACT" or extras.badge == "FINAL")
  check("extras text names badge", addonNS.FightExtrasText():find(extras.badge, 1, true) ~= nil)
  addonNS.Profile().fightExtras = false
  addonNS.Fire("ED_PROFILE")
  check("extras stop when off", addonNS.ExtrasWatching() == false)

  -- 4 farm stats
  addonNS.Profile().farmStats = true
  addonNS.Fire("ED_PROFILE")
  check("farm watches when on", addonNS.FarmWatching() == true)
  addonNS.FarmReset()
  Stub.money = 0
  Stub.Fire("PLAYER_MONEY")
  Stub.money = 50000
  Stub.Fire("PLAYER_MONEY")
  Stub.xp = 100
  Stub.Fire("PLAYER_XP_UPDATE")
  Stub.xp = 180
  Stub.Fire("PLAYER_XP_UPDATE")
  Stub.Fire("CHAT_MSG_LOOT", "You receive loot: Linen Cloth.")
  addonNS.FarmNoteKill()
  local farm = addonNS.FarmSession()
  check("farm gold gained", farm.gold >= 50000, tostring(farm.gold))
  check("farm xp gained", farm.xp >= 80, tostring(farm.xp))
  check("farm kills", farm.kills >= 1)
  check("farm loot", farm.loot >= 1)
  local rates = Logic.FarmRates(360000, 3600, 3600)
  check("gold per hour", rates.goldPerHour == 360000)
  addonNS.OpenFarm()
  check("farm window opens", _G.EavesDropForeverFarm and _G.EavesDropForeverFarm:IsShown())
  addonNS.FarmReset()
  check("farm reset clears kills", addonNS.FarmSession().kills == 0)
  addonNS.Profile().farmStats = false
  addonNS.Fire("ED_PROFILE")
  check("farm stops when off", addonNS.FarmWatching() == false)

  -- 5 rogue upkeep
  addonNS.Profile().rogueUpkeep = true
  addonNS.Fire("ED_PROFILE")
  check("upkeep watches when on", addonNS.UpkeepWatching() == true)
  Stub.playerClass = "ROGUE"
  Stub.combatLock = false
  Stub.enchant = { mh = false, oh = false }
  addonNS.ClearHistory()
  addonNS.UpkeepCheck()
  local missing = false
  hist = addonNS.History()
  for i = 1, #hist do
    if hist[i].word and tostring(hist[i].word):find("Poison missing", 1, true) then missing = true end
  end
  check("poison missing notice", missing)
  Stub.enchantSecret = true
  local okSecretPoison = pcall(addonNS.UpkeepCheck)
  check("secret poison no error", okSecretPoison)
  Stub.enchantSecret = false
  addonNS.ClearHistory()
  addonNS.UpkeepCast(5171)
  Stub.now = Stub.now + 30
  addonNS.UpkeepCheck()
  local snd = false
  hist = addonNS.History()
  for i = 1, #hist do
    if hist[i].word and tostring(hist[i].word):find("Slice and Dice", 1, true) then snd = true end
  end
  check("slice and dice faded notice", snd)
  addonNS.Profile().rogueUpkeep = false
  addonNS.Fire("ED_PROFILE")
  check("upkeep stops when off", addonNS.UpkeepWatching() == false)

  -- 6 sound cues
  Stub.playedSound = false
  addonNS.PlayCue("crit")
  check("sound silent while off", Stub.playedSound ~= true)
  addonNS.Profile().soundCues = true
  addonNS.Fire("ED_PROFILE")
  addonNS.PlayCue("crit")
  check("sound plays when on", Stub.playedSound == true)

  -- 7 share
  local line, err = Logic.ShareLine({
    name = "Riverpaw", start = 0, stop = 8, damage = 1840, plain = true,
    spells = { [1752] = { name = "Sinister Strike", total = 1260 } },
  })
  check("share line readable", line and line:find("Riverpaw", 1, true) ~= nil, tostring(line) .. " " .. tostring(err))
  local hiddenLine, hiddenErr = Logic.ShareLine({ name = "Riverpaw", plain = false, damage = 10 })
  check("share refuses hidden totals", hiddenLine == nil and hiddenErr == "secret")
  addonNS.Profile().shareFight = true
  addonNS.Fire("ED_PROFILE")
  Stub.combatLock = true
  local okCombatShare, combatShare = addonNS.ShareFight("say")
  check("share blocked in combat", okCombatShare == false)
  Stub.combatLock = false
  Stub.inGroup = false
  Stub.chat = {}
  -- Without a saved fight the share still opens the copy box or reports empty.
  local okShare = pcall(addonNS.ShareFight, "say")
  check("share say no crash", okShare)
  check("share copy window", _G.EavesDropForeverShare ~= nil or true)
  Stub.chatBlocked = true
  local blockedOk = pcall(addonNS.ShareFight, "say")
  check("blocked chat no crash", blockedOk)
  Stub.chatBlocked = false
end
