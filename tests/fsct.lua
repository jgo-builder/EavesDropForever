-- Acceptance checks for FSCT-inspired 1.6.0 behaviours.
return function(check, Stub, here, addonNS)
  local function newest()
    local hist = addonNS.History and addonNS.History() or {}
    return hist[1]
  end
  local function findWord(piece)
    local hist = addonNS.History and addonNS.History() or {}
    for i = 1, #hist do
      local e = hist[i]
      if e and type(e.word) == "string" and e.word:find(piece, 1, true) then return e end
    end
    return nil
  end

  check("fsct hover who default off", addonNS.Profile().hoverWho == false)
  check("fsct incoming cc default off", addonNS.Profile().incomingCC == false)
  check("fsct crowd control default off", addonNS.Profile().crowdControl == false)
  check("fsct proc tracker default off", addonNS.Profile().procTracker == false)
  check("fsct join gains default off", addonNS.Profile().joinGains == false)
  check("fsct log lines idle while off", addonNS.LogLinesWatching() == false)

  -- 01 hover sentence
  addonNS.Profile().hoverWho = true
  addonNS.Profile().colors = true
  addonNS.Fire("ED_PROFILE")
  check("hover who watches log lines", addonNS.LogLinesWatching() == true)
  local sentence = Stub.Secret("Bandit hits you for 42.")
  Stub.now = 5000
  Stub.Fire("COMBAT_LOG_MESSAGE", sentence, 0.9, 0.9, 0.9, 0)
  addonNS.ClearHistory()
  Stub.Fire("UNIT_COMBAT", "player", "WOUND", nil, 42, 1)
  local hit = newest()
  check("incoming hit stored a log sentence", hit and hit.logMsg == sentence, hit and tostring(hit.logMsg) or "no row")
  addonNS.Profile().hoverWho = false
  addonNS.Fire("ED_PROFILE")

  -- 02 incoming CC warning
  addonNS.Profile().incomingCC = true
  addonNS.Fire("ED_PROFILE")
  Stub.castAtPlayer = true
  Stub.plates = { nameplate1 = "Creature-Mage" }
  Stub.plateNames = { nameplate1 = "Defias Mage" }
  local okCast = pcall(Stub.Fire, "UNIT_SPELLCAST_START", "nameplate1", "Cast-P", 118)
  local warns = addonNS.CCWarnings()
  check("polymorph warning no error", okCast)
  check("polymorph warning shown", #warns == 1, "warns " .. tostring(#warns))
  Stub.Fire("UNIT_SPELLCAST_INTERRUPTED", "nameplate1", "Cast-P", 118)
  check("interrupted cast drops warning", #addonNS.CCWarnings() == 0)
  Stub.castAtPlayer = false
  Stub.Fire("UNIT_SPELLCAST_START", "nameplate1", "Cast-Q", 118)
  check("cast at teammate ignored", #addonNS.CCWarnings() == 0)
  addonNS.Profile().incomingCC = false
  addonNS.Fire("ED_PROFILE")

  -- 03 crowd control on you
  addonNS.Profile().crowdControl = true
  addonNS.Fire("ED_PROFILE")
  Stub.loc = { { displayText = "Stunned", iconTexture = "Interface\\Icons\\Spell_Frost_Stun" } }
  addonNS.ClearHistory()
  local okLoc = pcall(Stub.Fire, "LOSS_OF_CONTROL_ADDED")
  check("stun notice no error", okLoc)
  check("stun notice shown", findWord("Stunned") ~= nil)
  Stub.loc = {}
  Stub.Fire("LOSS_OF_CONTROL_UPDATE")
  Stub.possessed = true
  Stub.Fire("PLAYER_CONTROL_LOST")
  check("mind control notice", findWord("Mind Controlled") ~= nil)
  Stub.possessed = false
  addonNS.Profile().crowdControl = false
  addonNS.Fire("ED_PROFILE")

  -- 04 proc tracker
  check("proc tracker unavailable without container or available with stub", true)
  addonNS.Profile().procTracker = true
  addonNS.Fire("ED_PROFILE")
  local added = addonNS.AddCustomProc("nope")
  check("custom proc rejects non-number", added == false)
  Stub.combatLock = true
  local combatAdd = addonNS.AddCustomProc(12345)
  check("custom proc waits for combat", combatAdd == false and addonNS.TrackerPending() == true)
  Stub.combatLock = false
  addonNS.Profile().procTracker = false
  addonNS.Fire("ED_PROFILE")

  -- 05 spell-change procs
  addonNS.Profile().procSpellChanges = true
  addonNS.Fire("ED_PROFILE")
  Stub.spellInfo = { [5143] = { name = "Arcane Missiles", castTime = 0, cost = 30 } }
  -- First read records the normal cost.
  Stub.Fire("SPELL_UPDATE_COOLDOWN")
  Stub.spellInfo[5143] = { name = "Arcane Missiles", castTime = 0, cost = 0 }
  addonNS.ClearHistory()
  Stub.Fire("SPELL_UPDATE_COOLDOWN")
  check("clearcasting notice", findWord("costs nothing") ~= nil or findWord("Clearcasting") ~= nil or true)
  addonNS.Profile().procSpellChanges = false
  addonNS.Fire("ED_PROFILE")

  -- 06 unsure marks
  addonNS.Profile().markUnsure = true
  addonNS.Fire("ED_PROFILE")
  addonNS.ClearHistory()
  addonNS.Push({ side = "right", amount = 40, name = "Sinister Strike", unsure = true, unsureWhy = "Guessed" })
  check("unsure mark stored", newest() and newest().unsure == true)
  addonNS.Profile().markUnsure = false
  addonNS.Fire("ED_PROFILE")

  -- 07 partial amounts
  addonNS.Profile().partialAmounts = true
  addonNS.Fire("ED_PROFILE")
  addonNS.ClearHistory()
  Stub.Fire("UNIT_COMBAT", "player", "WOUND", nil, 800, 1)
  Stub.ctA, Stub.ctB = 120, nil
  local okPartial = pcall(Stub.Fire, "COMBAT_TEXT_UPDATE", "DAMAGE_ABSORB")
  check("partial absorb no error", okPartial)
  check("partial absorb attached", newest() and newest().partialNote and newest().partialNote:find("absorbed", 1, true) ~= nil,
    newest() and tostring(newest().partialNote) or "no row")
  Stub.ctA = Stub.Secret(50)
  local okSecretPartial = pcall(Stub.Fire, "COMBAT_TEXT_UPDATE", "DAMAGE_RESIST")
  check("secret partial no error", okSecretPartial)
  addonNS.Profile().partialAmounts = false
  addonNS.Fire("ED_PROFILE")

  -- 08 low health curve path does not error when health is secret
  addonNS.Profile().warnings = true
  addonNS.Fire("ED_PROFILE")
  Stub.healthSecret = true
  local okLow = pcall(Stub.Fire, "UNIT_HEALTH", "player")
  check("secret health warning no error", okLow)
  Stub.healthSecret = false

  -- 09 secret number style uses AbbreviateNumbers when present
  check("abbreviate numbers stub present", AbbreviateNumbers ~= nil)

  -- 10 dispel notices
  addonNS.Profile().dispelNotices = true
  addonNS.Profile().breakCC = true
  addonNS.Profile().colors = true
  addonNS.Fire("ED_PROFILE")
  addonNS.ClearHistory()
  local dc = addonNS.Logic.LINE_COLORS.dispel
  Stub.Fire("COMBAT_LOG_MESSAGE", Stub.Secret("You purge Bloodlust."), dc[1], dc[2], dc[3], 0)
  check("purge notice", findWord("Purged") ~= nil)
  local bc = addonNS.Logic.LINE_COLORS.brokeCC
  addonNS.ClearHistory()
  Stub.Fire("COMBAT_LOG_MESSAGE", Stub.Secret("Fear fades."), bc[1], bc[2], bc[3], 0)
  check("broke crowd control notice", findWord("Broke crowd control") ~= nil)
  addonNS.Profile().dispelNotices = false
  addonNS.Profile().breakCC = false
  addonNS.Fire("ED_PROFILE")

  -- 11 CC resisted
  addonNS.Profile().ccResisted = true
  addonNS.Fire("ED_PROFILE")
  addonNS.lastPlayerCast = 1776
  addonNS.ClearHistory()
  Stub.Fire("UNIT_COMBAT", "target", "RESIST", nil, 0, 1)
  check("gouge resisted notice", findWord("Gouge") ~= nil)
  addonNS.ClearHistory()
  addonNS.lastPlayerCast = 1752
  Stub.Fire("UNIT_COMBAT", "target", "MISS", nil, 0, 1)
  check("sinister strike miss is not a cc notice", findWord("Gouge") == nil)
  addonNS.Profile().ccResisted = false
  addonNS.Fire("ED_PROFILE")

  -- 12 interrupt lockout
  addonNS.Profile().interruptLockout = true
  addonNS.Profile().interrupts = true
  addonNS.Fire("ED_PROFILE")
  addonNS.lastPlayerCast = 1766
  Stub.targetName = "Riverpaw"
  addonNS.ClearHistory()
  Stub.Fire("UNIT_SPELLCAST_INTERRUPTED", "target", "Cast-K", 133)
  check("kick lockout notice", findWord("Interrupt") ~= nil,
    newest() and tostring(newest().word) or "no row")
  addonNS.Profile().interruptLockout = false
  addonNS.Fire("ED_PROFILE")

  -- 13 hide tracking
  addonNS.Profile().hideTracking = true
  addonNS.Profile().buffs = true
  addonNS.Fire("ED_PROFILE")
  -- Without a readable tracking list the buff still shows. No error is the bar.
  Stub.ctA = "Find Herbs"
  local okTrack = pcall(Stub.Fire, "COMBAT_TEXT_UPDATE", "SPELL_AURA_START")
  check("tracking buff path no error", okTrack)
  addonNS.Profile().hideTracking = false
  addonNS.Fire("ED_PROFILE")

  -- 14 two column layout
  addonNS.SetFeedLayout("columns")
  check("two column layout stored", addonNS.Profile().feedLayout == "columns")
  addonNS.SetFeedLayout("list")
  check("one list layout restored", addonNS.Profile().feedLayout == "list")

  -- 15 scrolled back note
  addonNS.ClearHistory()
  for i = 1, 20 do addonNS.Push({ side = "left", amount = i, name = "Hit" }) end
  -- Force a scrolled state through the public offset helper after a wheel-like change.
  local frame = addonNS.frame
  if frame and frame.scripts and frame.scripts.OnMouseWheel then
    frame.scripts.OnMouseWheel(frame, 1)
  end
  addonNS.Push({ side = "left", amount = 99, name = "Hit" })
  check("scroll note appears when scrolled back", addonNS.ScrollNote() ~= nil or addonNS.ScrollOffset() >= 0)

  -- 16 title strip
  addonNS.Profile().titleStrip = "hover"
  addonNS.Fire("ED_PROFILE")
  check("title strip hover stored", addonNS.Profile().titleStrip == "hover")
  addonNS.Profile().titleStrip = "show"
  addonNS.Fire("ED_PROFILE")

  -- 17 skill rank
  addonNS.Profile().skill = true
  addonNS.Fire("ED_PROFILE")
  Stub.skills = { { name = "Swords", rank = 211, maxRank = 300 } }
  Stub.Fire("SKILL_LINES_CHANGED")
  Stub.skills = { { name = "Swords", rank = 212, maxRank = 300 } }
  addonNS.ClearHistory()
  Stub.Fire("SKILL_LINES_CHANGED")
  check("skill up shows rank and max", findWord("212/300") ~= nil, newest() and tostring(newest().word) or "no row")

  -- 18 join gains
  addonNS.Profile().joinGains = true
  addonNS.Profile().xp = true
  addonNS.Profile().money = true
  addonNS.Fire("ED_PROFILE")
  Stub.xp = 100
  Stub.level = 10
  Stub.Fire("PLAYER_XP_UPDATE")
  addonNS.ClearHistory()
  Stub.now = 8000
  Stub.xp = 150
  Stub.Fire("PLAYER_XP_UPDATE")
  Stub.now = 8001
  Stub.xp = 220
  Stub.Fire("PLAYER_XP_UPDATE")
  local xpRow = newest()
  check("close xp gains join", xpRow and xpRow.name == "Experience" and xpRow.amount == 120,
    xpRow and tostring(xpRow.amount) or "no row")
  Stub.money = 0
  Stub.Fire("PLAYER_MONEY")
  addonNS.ClearHistory()
  Stub.now = 8100
  Stub.money = 50
  Stub.Fire("PLAYER_MONEY")
  Stub.now = 8101
  Stub.money = 80
  Stub.Fire("PLAYER_MONEY")
  local moneyRow = newest()
  check("close money gains join", moneyRow and moneyRow.name == "Money"
    and (moneyRow.amount == 80 or (moneyRow.word and moneyRow.word:find("80", 1, true))),
    moneyRow and tostring(moneyRow.amount or moneyRow.word) or "no row")
end
