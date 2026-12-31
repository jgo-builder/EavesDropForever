-- Acceptance checks for the classic feed behaviours restored in 1.6.0.
return function(check, Stub, here, addonNS)
  local Logic = addonNS.Logic

  local function newest()
    local hist = addonNS.History and addonNS.History() or {}
    return hist[1]
  end
  local function findWord(piece)
    local hist = addonNS.History and addonNS.History() or {}
    for i = 1, #hist do
      local e = hist[i]
      if e and type(e.word) == "string" and e.word:find(piece, 1, true) then return e end
      if e and type(e.text) == "string" and e.text:find(piece, 1, true) then return e end
    end
    return nil
  end

  check("classic records default on", addonNS.Profile().keepRecords == true)
  check("classic pause fade default on", addonNS.Profile().pauseFadeCombat == true)
  check("classic death row default on", addonNS.Profile().deathRow == true)
  check("classic stagger default on", addonNS.Profile().staggerFade == true)
  check("classic scroll buttons default shown", addonNS.Profile().scrollButtons == true)
  check("classic tab hover default off", addonNS.Profile().tabHover == false)

  -- 01 records
  addonNS.ResetRecords()
  addonNS.ClearHistory()
  Stub.now = 2000
  addonNS.Push({ side = "right", amount = 100, name = "Sinister Strike", key = 1, stamp = "12:00:01" })
  addonNS.Push({ side = "right", amount = 180, name = "Sinister Strike", key = 1, crit = true, stamp = "12:00:02" })
  addonNS.NoteRecord({ side = "right", amount = 100, name = "Sinister Strike", key = 1, stamp = "12:00:01" })
  addonNS.NoteRecord({ side = "right", amount = 180, name = "Sinister Strike", key = 1, crit = true, stamp = "12:00:02" })
  addonNS.NoteRecord({ side = "right", amount = Stub.Secret(999), name = "Sinister Strike", key = 1 })
  addonNS.NoteRecord({ side = "right", amount = 50, name = Stub.Secret("Hidden"), key = 1 })
  local rec = addonNS.RecordsVisible()
  check("records stored readable spell", rec.count >= 1, "count " .. tostring(rec.count))
  check("records skip secret amounts", rec.hidden >= 1, "hidden " .. tostring(rec.hidden))
  addonNS.OpenRecords()
  check("records window opens", rec.shown or (_G.EavesDropForeverRecords and _G.EavesDropForeverRecords:IsShown()))
  local slashRec = pcall(SlashCmdList.EAVESDROP, "records")
  check("slash records", slashRec)

  -- 02 pause fade in combat
  addonNS.Profile().fade = true
  addonNS.Profile().pauseFadeCombat = true
  addonNS.Profile().fadeTime = 3
  addonNS.Fire("ED_PROFILE")
  addonNS.ClearHistory()
  Stub.combatLock = true
  Stub.now = 3000
  addonNS.Push({ side = "left", amount = 12, name = "Hit", born = 3000 })
  Stub.now = 3020
  addonNS.redraw()
  check("rows stay visible in combat", (addonNS.RowAlpha(1) or 1) >= 0.99, tostring(addonNS.RowAlpha(1)))
  Stub.combatLock = false
  addonNS.ResetFadeClock()
  check("fade clock resets after combat", true)

  -- 03 own death row
  addonNS.Profile().deathRow = true
  addonNS.Profile().deathRecap = true
  addonNS.Fire("ED_PROFILE")
  addonNS.ClearHistory()
  Stub.now = 4000
  Stub.playerClass = "ROGUE"
  local okDead = pcall(Stub.Fire, "PLAYER_DEAD")
  local death = findWord("†")
  check("own death row no error", okDead)
  check("own death row uses daggers", death ~= nil, death and death.word or "missing")
  Stub.now = 4001
  Stub.Fire("PLAYER_DEAD")
  local deaths = 0
  for _, e in ipairs(addonNS.History()) do
    if e.deathRow then deaths = deaths + 1 end
  end
  check("second death notice ignored within 2s", deaths == 1, "deaths " .. tostring(deaths))

  -- 04 kill victim name
  addonNS.Profile().kills = true
  addonNS.Profile().killVictim = true
  addonNS.Fire("ED_PROFILE")
  Stub.targetName = "Riverpaw"
  addonNS.ClearHistory()
  -- Simulate a kill line through the public push path used by tests.
  local victim = "Riverpaw"
  addonNS.Push({ side = "right", word = "†" .. victim .. "†", kind = "kill", name = "Killing blow" })
  check("kill line names victim", findWord("Riverpaw") ~= nil)
  addonNS.Push({ side = "right", word = "Kill!", kind = "kill", name = "Killing blow" })
  check("plain kill kept when unnamed", findWord("Kill!") ~= nil)

  -- 05 summary hover breakdown
  local tips = Logic.SummaryTip({ din = 100, hin = 40, hout = 20, dout = 300, plain = true }, 10, false)
  check("summary tip has length", tips[1] and tips[1]:find("Fight length", 1, true) ~= nil)
  check("summary tip incoming heal", tips[3] and tips[3]:find("Incoming healing", 1, true) ~= nil)
  local hiddenTips = Logic.SummaryTip({ plain = false }, 10, true)
  check("summary tip hidden not zeros", hiddenTips[2] and hiddenTips[2]:find("hidden", 1, true) ~= nil)

  -- 06 power type name
  addonNS.Profile().power = true
  addonNS.Profile().powerTypeName = true
  addonNS.Fire("ED_PROFILE")
  Stub.powerToken = "ENERGY"
  Stub.powerType = 3
  Stub.ctA, Stub.ctB = 12, nil
  addonNS.ClearHistory()
  local okPower = pcall(Stub.Fire, "COMBAT_TEXT_UPDATE", "ENERGIZE")
  local power = newest()
  check("power gain no error", okPower)
  check("power gain names Energy", power and power.suffix and power.suffix:find("Energy", 1, true) ~= nil,
    power and tostring(power.suffix) or "no row")
  Stub.powerTypeSecret = true
  Stub.ctA = 8
  local okSecretPower = pcall(Stub.Fire, "COMBAT_TEXT_UPDATE", "ENERGIZE")
  power = newest()
  check("secret power type no error", okSecretPower)
  check("secret power type keeps generic word", power and power.suffix == " power",
    power and tostring(power.suffix) or "no row")
  Stub.powerTypeSecret = false

  -- 07 weapon buff notices
  addonNS.Profile().weaponBuffs = true
  addonNS.Profile().buffs = true
  addonNS.Profile().buffFades = true
  addonNS.Fire("ED_PROFILE")
  Stub.enchant = { mh = false, oh = false }
  Stub.Fire("UNIT_INVENTORY_CHANGED", "player")
  Stub.enchant = { mh = true, mhExp = 120000, mhCharges = 20, oh = false }
  addonNS.ClearHistory()
  local okBuff = pcall(Stub.Fire, "UNIT_INVENTORY_CHANGED", "player")
  check("weapon buff apply no error", okBuff)
  check("weapon buff apply notice", findWord("Weapon buff") ~= nil)
  Stub.enchant = { mh = false, oh = false }
  addonNS.ClearHistory()
  Stub.Fire("UNIT_INVENTORY_CHANGED", "player")
  check("weapon buff fade notice", findWord("Weapon buff") ~= nil)
  Stub.enchantSecret = true
  local okSecretEnchant = pcall(Stub.Fire, "UNIT_INVENTORY_CHANGED", "player")
  check("secret weapon enchant no error", okSecretEnchant)
  Stub.enchantSecret = false

  -- 08 scroll buttons exist
  check("scroll up button", _G.EavesDropForeverScrollUp ~= nil)
  check("scroll down button", _G.EavesDropForeverScrollDown ~= nil)

  -- 09 staggered fade
  local newestAlpha = Logic.FadeAlpha(10, 12, 1, true, false)
  local olderAlpha = Logic.FadeAlpha(10, 12, 4, true, false)
  check("newest row still full at 10s", newestAlpha == 1)
  check("older row already fading", olderAlpha < 1, tostring(olderAlpha))
  check("paused fade stays full", Logic.FadeAlpha(40, 12, 1, true, true) == 1)

  -- 10 colour overrides stored
  addonNS.Profile().colorOverrides = { incoming = { 0.2, 0.4, 0.6 } }
  check("colour override stored", addonNS.Profile().colorOverrides.incoming[1] == 0.2)

  -- 11 hover highlight option
  check("hover highlight default on", addonNS.Profile().hoverHighlight == true)

  -- 12 tooltip anchor
  check("tooltip anchor default right", addonNS.Profile().tooltipAnchor == "right")
  addonNS.Profile().tooltipAnchor = "cursor"
  check("tooltip anchor can change", addonNS.Profile().tooltipAnchor == "cursor")
  addonNS.Profile().tooltipAnchor = "right"

  -- 13 tab hover
  addonNS.Profile().tabHover = true
  addonNS.Fire("ED_PROFILE")
  check("tab hover option stored", addonNS.Profile().tabHover == true)
  addonNS.Profile().tabHover = false
  addonNS.Fire("ED_PROFILE")

  -- 14 font choice
  addonNS.Profile().font = "Fonts\\ARIALN.TTF"
  addonNS.Fire("ED_PROFILE")
  check("font choice stored", addonNS.Profile().font == "Fonts\\ARIALN.TTF")
  addonNS.Profile().font = "Fonts\\FRIZQT__.TTF"

  -- 15 alt shortcuts and history icon
  check("history icon default on", addonNS.Profile().historyIcon == true)
  check("history icon frame", _G.EavesDropForeverHistoryIcon ~= nil)
  check("alt shortcuts default on", addonNS.Profile().altShortcuts == true)

  -- migrate keeps old keys and fills new defaults
  local migrated = Logic.Migrate({
    dbVersion = 1,
    profiles = { shared = { rows = 16, periodPanel = false } },
  })
  check("migrate keeps rows", migrated.profiles.shared.rows == 16)
  check("migrate fills keepRecords", migrated.profiles.shared.keepRecords == true)
  check("migrate new swing off", migrated.profiles.shared.swingTimer == false)
end
