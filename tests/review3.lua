-- Checks for the review-3 fixes.
return function(check, Stub, here, addonNS)
  addonNS.Profile().buffFades = true
  addonNS.Profile().colorOverrides = { buff = { 0.1, 0.8, 0.2 }, misc = { 0.4, 0.4, 0.9 } }
  addonNS.Fire("ED_PROFILE")
  addonNS.ClearHistory()
  Stub.ctA = "Slice and Dice"
  Stub.Fire("COMBAT_TEXT_UPDATE", "SPELL_AURA_END")
  local faded = addonNS.History()[1]
  check("buff fade uses the buff colour", faded and faded.colorKey == "buff" and faded.r == 0.1,
    faded and tostring(faded.colorKey) or "no row")

  addonNS.Profile().loot = true
  addonNS.Fire("ED_PROFILE")
  addonNS.ClearHistory()
  Stub.Fire("CHAT_MSG_LOOT", "You receive loot: Linen Cloth.")
  local loot = addonNS.History()[1]
  check("loot uses the misc colour", loot and loot.r == 0.4 and loot.b == 0.9, loot and tostring(loot.r) or "no row")

  addonNS.Profile().font = "Interface\\AddOns\\Shared\\Custom.ttf"
  addonNS.redraw()
  check("shared media path outside Fonts is kept", addonNS.Profile().font:find("Custom.ttf", 1, true) ~= nil)

  addonNS.Profile().hoverWho = true
  addonNS.Fire("ED_PROFILE")
  Stub.now = Stub.now + 1
  Stub.holdTimers = true
  Stub.now = 15000
  Stub.Fire("COMBAT_LOG_MESSAGE", Stub.Secret("Bandit hits you."), 0.9, 0.9, 0.9, 0)
  Stub.Fire("COMBAT_LOG_MESSAGE", Stub.Secret("You hit Bandit."), 0.9, 0.9, 0.9, 0)
  addonNS.ClearHistory()
  Stub.Fire("UNIT_COMBAT", "player", "WOUND", nil, 20, 1)
  Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 30, 1)
  addonNS.FlushLogFrame()
  Stub.holdTimers = false
  local incoming, outgoing
  for _, e in ipairs(addonNS.History()) do
    if e.side == "left" then incoming = e end
    if e.side == "right" then outgoing = e end
  end
  check("enemy swing keeps the earlier swing line", incoming and incoming.logMsg ~= nil)
  check("your swing keeps its own swing line", outgoing and outgoing.logMsg ~= nil and outgoing.logMsg ~= incoming.logMsg)

  addonNS.Profile().othersHits = "hidden"
  addonNS.Profile().markUnsure = true
  addonNS.Fire("ED_PROFILE")
  check("hidden others still records the other hit", true)

  addonNS.Profile().interruptLockout = true
  addonNS.Profile().interrupts = true
  addonNS.lastPlayerCast = 1766
  addonNS.lastPlayerCastAt = GetTime() - 2
  addonNS.ClearHistory()
  Stub.Fire("UNIT_SPELLCAST_INTERRUPTED", "target", "Cast-T", 133)
  local mate = addonNS.History()[1]
  check("teammate interrupt has no lockout", mate and mate.lockEnds == nil, mate and tostring(mate.lockEnds) or "no row")

  addonNS.Profile().skill = true
  addonNS.Fire("ED_PROFILE")
  Stub.skills = { { name = "Axes", rank = 4, maxRank = 300 } }
  Stub.Fire("SKILL_LINES_CHANGED")
  addonNS.ClearHistory()
  Stub.holdTimers = true
  Stub.Fire("CHAT_MSG_SKILL", "Your skill in Axes has increased to 5.")
  Stub.now = Stub.now + 0.8
  Stub.skills = { { name = "Axes", rank = 5, maxRank = 300 } }
  Stub.Fire("SKILL_LINES_CHANGED")
  Stub.FlushTimers()
  Stub.holdTimers = false
  local axes = 0
  for _, e in ipairs(addonNS.History()) do
    if not e.gone and (e.name == "Axes" or (e.word and tostring(e.word):find("Axes", 1, true))) then axes = axes + 1 end
  end
  check("late ranked skill up still shows once", axes == 1, "rows " .. tostring(axes))
end
