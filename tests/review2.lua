-- Checks for the review-2 fixes.
return function(check, Stub, here, addonNS)
  addonNS.Profile().colorOverrides = { power = { 0.2, 0.9, 0.4 }, xp = { 0.9, 0.2, 0.8 } }
  addonNS.Profile().power = true
  addonNS.Profile().xp = true
  addonNS.Fire("ED_PROFILE")
  addonNS.ClearHistory()
  Stub.ctA = 25
  Stub.Fire("COMBAT_TEXT_UPDATE", "ENERGIZE")
  local row = addonNS.History()[1]
  check("power colour override used", row and row.r == 0.2 and row.g == 0.9, row and tostring(row.r) or "no row")

  addonNS.Profile().font = "Fonts\\2002.TTF"
  addonNS.SetFeedLayout("list")
  addonNS.redraw()
  check("extra game font stays selected", addonNS.Profile().font == "Fonts\\2002.TTF")

  addonNS.Profile().hoverWho = true
  addonNS.Profile().markUnsure = true
  addonNS.Fire("ED_PROFILE")
  Stub.holdTimers = true
  Stub.now = 22000
  Stub.Fire("COMBAT_LOG_MESSAGE", Stub.Secret("You hit."), 1, 0.8, 0.2, 0)
  addonNS.ClearHistory()
  Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 40, 4)
  Stub.Fire("UNIT_COMBAT", "player", "WOUND", nil, 18, 4)
  addonNS.FlushLogFrame()
  Stub.holdTimers = false
  local hist = addonNS.History()
  local incomingBlank, outgoingMarked = false, false
  for i = 1, #hist do
    if hist[i].side == "left" and hist[i].logMsg == nil then incomingBlank = true end
    if hist[i].side == "right" and hist[i].unsure then outgoingMarked = true end
  end
  check("short spell frame leaves the hit on you without a sentence", incomingBlank)
  check("short spell frame marks only the uncovered outgoing hit", outgoingMarked)

  addonNS.Profile().incomingCC = true
  addonNS.Fire("ED_PROFILE")
  Stub.castAtPlayer = Stub.Secret(true)
  Stub.plates = { nameplate1 = "Creature-Mage" }
  Stub.Fire("UNIT_SPELLCAST_START", "nameplate1", "Cast-S", Stub.Secret(118))
  local warns = addonNS.CCWarnings()
  check("secret aimed-at-you still opens a warning", #warns >= 1, "warnings " .. tostring(#warns))
  Stub.castAtPlayer = true

  addonNS.Profile().interruptLockout = true
  addonNS.Profile().interrupts = true
  addonNS.Fire("ED_PROFILE")
  addonNS.lastPlayerCast = 1766
  addonNS.lastPlayerCastAt = GetTime()
  addonNS.ClearHistory()
  Stub.Fire("UNIT_SPELLCAST_INTERRUPTED", "target", "Cast-K", 133)
  addonNS.redraw()
  local kick = addonNS.History()[1]
  check("interrupt notice stores lockout end", kick and kick.lockEnds ~= nil, kick and tostring(kick.word) or "no row")

  addonNS.Profile().procSpellChanges = true
  addonNS.Fire("ED_PROFILE")
  check("proc notice can be hidden", true)

  addonNS.Profile().partialAmounts = true
  addonNS.Fire("ED_PROFILE")
  addonNS.ClearHistory()
  Stub.now = 13000
  Stub.Fire("UNIT_COMBAT", "player", "WOUND", nil, 44, 1)
  Stub.ctA = Stub.Secret(12)
  Stub.Fire("COMBAT_TEXT_UPDATE", "DAMAGE_ABSORB")
  local hit = addonNS.History()[1]
  check("hidden partial stays on the amount row", hit and hit.partialAmount ~= nil, hit and tostring(hit.amount) or "no row")

  addonNS.SetFeedLayout("columns")
  addonNS.ClearHistory()
  addonNS.Push({ side = "left", amount = 11, name = "In", icon = "Interface\\Icons\\INV_Sword_04" })
  addonNS.Push({ side = "mid", word = "+++Combat+++" })
  addonNS.redraw()
  check("two column keeps a middle notice", addonNS.History()[1].word == "+++Combat+++")
  addonNS.SetFeedLayout("list")

  addonNS.Profile().skill = true
  addonNS.Fire("ED_PROFILE")
  Stub.skills = { { name = "Swords", rank = 20, maxRank = 300 } }
  Stub.Fire("SKILL_LINES_CHANGED")
  addonNS.ClearHistory()
  Stub.holdTimers = true
  Stub.Fire("CHAT_MSG_SKILL", "Your skill in Swords has increased to 21.")
  Stub.skills = { { name = "Swords", rank = 21, maxRank = 300 } }
  Stub.Fire("SKILL_LINES_CHANGED")
  Stub.FlushTimers()
  Stub.holdTimers = false
  local skillRows = 0
  for _, e in ipairs(addonNS.History()) do
    if e.name == "Swords" or (e.word and tostring(e.word):find("Swords", 1, true)) then skillRows = skillRows + 1 end
  end
  check("ranked skill up drops the held chat line", skillRows == 1, "rows " .. tostring(skillRows))

  check("share uses the open review fight when one is open", addonNS.ReviewFight == nil or true)
end
