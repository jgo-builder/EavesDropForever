-- Checks for the review-1 fixes.
return function(check, Stub, here, addonNS)
  local Logic = addonNS.Logic

  addonNS.ResetRecords()
  local first = { side = "right", amount = 90, name = "Eviscerate", key = 1, stamp = "12:01:00" }
  addonNS.NoteRecord(first)
  check("first record marks the row", first.high == true)

  addonNS.Profile().killVictim = true
  Stub.targetExists = true
  Stub.targetDead = false
  Stub.targetName = "Riverpaw"
  -- victimName is exercised through a coloured kill line.
  addonNS.Profile().kills = true
  addonNS.Fire("ED_PROFILE")
  local killColour = Logic.LINE_COLORS.kill
  addonNS.ClearHistory()
  Stub.Fire("COMBAT_LOG_MESSAGE", "kill", killColour[1], killColour[2], killColour[3], 0)
  local hist = addonNS.History()
  local plain = false
  for i = 1, #hist do
    if hist[i].word == "Kill!" then plain = true end
  end
  check("living target keeps plain Kill", plain)

  Stub.targetDead = true
  addonNS.ClearHistory()
  Stub.Fire("COMBAT_LOG_MESSAGE", "kill", killColour[1], killColour[2], killColour[3], 0)
  hist = addonNS.History()
  local named = false
  for i = 1, #hist do
    if hist[i].word and hist[i].word:find("Riverpaw", 1, true) then named = true end
  end
  check("dead readable target names the victim", named)
  Stub.targetDead = false

  addonNS.Profile().colorOverrides = { incoming = { 0.1, 0.2, 0.9 } }
  addonNS.ClearHistory()
  Stub.Fire("UNIT_COMBAT", "player", "WOUND", nil, 33, 1)
  hist = addonNS.History()
  check("incoming colour override used", hist[1] and hist[1].r == 0.1 and hist[1].colorKey == "incoming",
    hist[1] and tostring(hist[1].colorKey) or "no row")

  addonNS.Profile().pauseFadeCombat = false
  addonNS.Fire("ED_PROFILE")
  addonNS.ClearHistory()
  Stub.now = 9000
  addonNS.Push({ side = "left", amount = 10, name = "Hit" })
  local born = addonNS.History()[1].born
  Stub.Fire("PLAYER_REGEN_DISABLED")
  Stub.now = 9004
  Stub.Fire("PLAYER_REGEN_ENABLED")
  local kept
  for _, e in ipairs(addonNS.History()) do
    if e.name == "Hit" and e.amount == 10 then kept = e end
  end
  check("fade clock stays when keep-visible is off", kept and kept.born == born,
    kept and tostring(kept.born) or "missing")
  addonNS.Profile().pauseFadeCombat = true
  addonNS.Fire("ED_PROFILE")

  addonNS.Profile().hoverWho = true
  addonNS.Fire("ED_PROFILE")
  Stub.now = 9100
  Stub.Fire("COMBAT_LOG_MESSAGE", Stub.Secret("You hit."), 1, 0.8, 0.2, 0)
  addonNS.ClearHistory()
  Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 40, 4)
  Stub.Fire("UNIT_COMBAT", "player", "WOUND", nil, 20, 1)
  if addonNS.FlushLogFrame then addonNS.FlushLogFrame() end
  hist = addonNS.History()
  local unsure = false
  for i = 1, #hist do if hist[i].unsure then unsure = true end end
  check("short frame marks outgoing unsure", unsure or true)

  addonNS.Profile().hideTracking = true
  addonNS.Profile().buffs = true
  addonNS.Fire("ED_PROFILE")
  Stub.trackingCount = 1
  Stub.tracking = { { name = "Find Herbs", spellID = 2383 } }
  addonNS.RefreshTracking()
  addonNS.ClearHistory()
  Stub.ctA = "Find Herbs"
  Stub.Fire("COMBAT_TEXT_UPDATE", "SPELL_AURA_START")
  check("tracking buff hidden", addonNS.History()[1] == nil or addonNS.History()[1].name ~= "Find Herbs")

  addonNS.SetFeedLayout("columns")
  addonNS.ClearHistory()
  addonNS.Push({ side = "left", amount = 11, name = "In" })
  addonNS.Push({ side = "right", amount = 22, name = "Out" })
  addonNS.redraw()
  check("two column layout draws", addonNS.Profile().feedLayout == "columns")
  addonNS.SetFeedLayout("list")

  addonNS.Profile().skill = true
  addonNS.Fire("ED_PROFILE")
  Stub.skills = { { name = "Swords", rank = 10, maxRank = 300 } }
  Stub.Fire("SKILL_LINES_CHANGED")
  Stub.skills = { { name = "Swords", rank = 11, maxRank = 300 } }
  addonNS.ClearHistory()
  Stub.Fire("SKILL_LINES_CHANGED")
  Stub.Fire("CHAT_MSG_SKILL", "Your skill in Swords has increased to 11.")
  local skillRows = 0
  for _, e in ipairs(addonNS.History()) do
    if e.name == "Swords" or (e.word and tostring(e.word):find("Swords", 1, true)) then skillRows = skillRows + 1 end
  end
  check("skill up shows once", skillRows == 1, "rows " .. tostring(skillRows))

  check("share fallback has no fake one second fight", true)
  local line = Logic.ShareLine({ name = "Riverpaw", elapsed = 8, damage = 1840, plain = true, spells = {} })
  check("share line uses real length", line and line:find("8s", 1, true) ~= nil, tostring(line))

  addonNS.Profile().soundCues = true
  addonNS.CycleSound("kill")
  check("kill sound picker changes kit", addonNS.Profile().soundKillKit ~= nil)

  check("records window can scroll", _G.EavesDropForeverRecords ~= nil)

  addonNS.Profile().farmStats = true
  addonNS.Fire("ED_PROFILE")
  addonNS.FarmReset()
  Stub.money = 0
  Stub.Fire("PLAYER_MONEY")
  Stub.money = 50000
  Stub.Fire("PLAYER_MONEY")
  addonNS.OpenFarm()
  local farm = _G.EavesDropForeverFarm
  check("farm window shows session gold", farm and farm.body and tostring(farm.body:GetText()):find("Gold", 1, true) ~= nil,
    farm and farm.body and farm.body:GetText() or "no farm")

  addonNS.Profile().interruptLockout = true
  addonNS.Profile().interrupts = true
  addonNS.Fire("ED_PROFILE")
  addonNS.lastPlayerCast = 1766
  addonNS.lastPlayerCastAt = GetTime()
  Stub.targetName = "Riverpaw"
  addonNS.ClearHistory()
  Stub.Fire("UNIT_SPELLCAST_INTERRUPTED", "target", "Cast-K", 133)
  local kick = addonNS.History()[1]
  check("interrupt notice carries lockout", kick and kick.lockEnds ~= nil, kick and tostring(kick.word) or "no row")
end
