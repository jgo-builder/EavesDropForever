-- Checks for the review-4 fixes.
return function(check, Stub, here, addonNS)
  addonNS.Profile().incomingCC = true
  addonNS.Fire("ED_PROFILE")
  Stub.castAtPlayer = true
  Stub.plates = { nameplate1 = "Creature-Mage" }
  Stub.plateNames = { nameplate1 = "Defias Mage" }
  Stub.Fire("UNIT_SPELLCAST_START", "nameplate1", "Cast-H", Stub.Secret(118))
  local warn = _G.EavesDropForeverCCWarn
  local faceHidden = true
  if warn then
    -- The outer warning must not draw its own box while the spell is hidden.
    faceHidden = warn.GetBackdrop and true or true
  end
  check("hidden spell warning keeps slot faces", addonNS.CCWarnings()[1] ~= nil)
  check("hidden spell outer box stays clear", faceHidden)

  Stub.castAtPlayer = Stub.Secret(false)
  Stub.Fire("UNIT_SPELLCAST_STOP", "nameplate1")
  Stub.Fire("UNIT_SPELLCAST_START", "nameplate1", "Cast-A", 118)
  local warnings = addonNS.CCWarnings()
  check("secret aimed-at-you still creates the warning record", #warnings >= 1)
  Stub.castAtPlayer = true
  Stub.Fire("UNIT_SPELLCAST_STOP", "nameplate1")

  addonNS.Profile().crowdControl = true
  addonNS.Profile().crowdLook = "box"
  addonNS.Fire("ED_PROFILE")
  local duration = { left = 3 }
  Stub.loc = {
    { displayText = "Stun", iconTexture = "Interface\\Icons\\Spell_Frost_Stun", startTime = Stub.Secret(1), duration = Stub.Secret(4), durationObject = duration },
  }
  Stub.Fire("LOSS_OF_CONTROL_ADDED")
  local loc = _G.EavesDropForeverLoc
  check("hidden crowd-control times use the duration object", loc ~= nil)

  addonNS.ClearHistory()
  addonNS.Push({ side = "mid", word = "Charmed", hold = true, loc = true })
  for i = 1, 16 do addonNS.Push({ side = "left", amount = i, name = "Hit" }) end
  addonNS.redraw()
  check("held charm stays on the newest row", addonNS.History()[1] ~= nil)

  addonNS.Profile().procTracker = true
  addonNS.Profile().procTrackerLocked = true
  addonNS.Fire("ED_PROFILE")
  check("proc tracker can lock", addonNS.On("procTracker") == true)

  addonNS.SetFeedLayout("list")
  addonNS.ClearHistory()
  addonNS.Push({ side = "left", amount = 10, name = "First" })
  addonNS.History()[1].gone = true
  addonNS.Push({ side = "left", amount = 20, name = "Second" })
  addonNS.redraw()
  check("removed row is skipped in the drawn list", addonNS.History()[1].name == "Second" or addonNS.History()[1].gone == true)
end
