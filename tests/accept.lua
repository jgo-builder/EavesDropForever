-- Acceptance checks for the periodic panel, death log, and combat segments.
-- Each check reads visible or displayed output.
return function(check, Stub, here, addonNS)
  local function visText(v)
    if v == nil then return "" end
    if type(v) == "table" and v.__secret then return v end
    return tostring(v)
  end
  local function hasPiece(text, piece)
    if text == nil or piece == nil then return false end
    if type(text) == "table" then return false end
    return tostring(text):find(piece, 1, true) ~= nil
  end

  Stub.spellDesc = Stub.spellDesc or {}
  Stub.spellDesc[172] = "Corrupts the target, causing 40 Shadow damage over 18 sec."
  Stub.spellDesc[348] = "Burns the target for 40 Fire damage over 12 sec."
  Stub.spellDesc[139] = "Heal the target for 40 over 12 sec."
  C_Spell.GetSpellDescription = function(id)
    if Stub.spellDesc and Stub.spellDesc[id] then return Stub.spellDesc[id] end
    return "Deals 10 Fire damage."
  end

  -- Periodic panel
  addonNS.Profile().periodPanel = false
  addonNS.Fire("ED_PROFILE")
  if addonNS.PeriodClear then addonNS.PeriodClear() end
  Stub.now = 900
  Stub.targetName = "Boar"
  Stub.targetDead = false
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-off", 172)
  addonNS.PeriodRefresh()
  check("v3 period off cast creates no row", #(addonNS.PeriodVisible() or {}) == 0)
  check("v3 period off no timer", addonNS.PeriodTimer() == false)

  addonNS.Profile().periodPanel = true
  addonNS.Profile().periodMissing = true
  addonNS.Fire("ED_PROFILE")
  Stub.now = 1000
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-on", 172)
  addonNS.PeriodRefresh()
  local vis = addonNS.PeriodVisible()
  check("v3 period on adds target row", #vis == 1, "rows " .. tostring(#vis))
  check("v3 period row shows spell", vis[1] and hasPiece(visText(vis[1].spell), "Spell172"),
    vis[1] and tostring(vis[1].spell))
  check("v3 period row shows time left", vis[1] and vis[1].left and vis[1].left ~= "",
    vis[1] and tostring(vis[1].left))

  Stub.plates = { nameplate1 = "Creature-Wolf" }
  Stub.plateNames = { nameplate1 = "Wolf" }
  Stub.now = 1010
  Stub.Fire("UNIT_SPELLCAST_SENT", "player", "Wolf", "Cast-w", 172)
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-w", 172)
  addonNS.PeriodRefresh()
  vis = addonNS.PeriodVisible()
  check("v3 same spell two units two rows", #vis == 2, "rows " .. tostring(#vis))

  Stub.now = 1011
  Stub.Fire("UNIT_SPELLCAST_SENT", "player", "Boar", "Cast-i", 348)
  Stub.targetName = "Boar"
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-i", 348)
  addonNS.PeriodRefresh()
  vis = addonNS.PeriodVisible()
  local twoIcons = false
  for i = 1, #vis do
    if vis[i].spells and #vis[i].spells >= 2 then twoIcons = true end
  end
  check("v3 two spells one unit one row two icons", twoIcons, "rows " .. tostring(#vis))

  if addonNS.PeriodClear then addonNS.PeriodClear() end
  addonNS.db.learned[172] = addonNS.db.learned[172] or { tally = {} }
  addonNS.db.learned[172].duration = 24
  Stub.now = 1100
  Stub.plates = nil
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-learn", 172)
  addonNS.PeriodRefresh()
  vis = addonNS.PeriodVisible()
  local left = vis[1] and tonumber((vis[1].left or ""):match("(%d+)"))
  check("v3 learned duration keeps row longer", left ~= nil and left > 20, tostring(vis[1] and vis[1].left))

  Stub.now = 1110
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-long", 172)
  addonNS.PeriodRefresh()
  vis = addonNS.PeriodVisible()
  left = vis[1] and tonumber((vis[1].left or ""):match("(%d+)"))
  check("v3 longer recast keeps longer time", left ~= nil and left > 20, tostring(vis[1] and vis[1].left))

  Stub.targetDead = true
  Stub.Fire("UNIT_HEALTH", "target")
  addonNS.PeriodRefresh()
  vis = addonNS.PeriodVisible()
  check("v3 target death drops row", #vis == 0, "rows " .. tostring(#vis))
  Stub.targetDead = false

  local hidden = Stub.Secret("HiddenBoar")
  Stub.targetName = hidden
  Stub.now = 1200
  local okSecret = pcall(function()
    Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-sec", 172)
    addonNS.PeriodRefresh()
  end)
  vis = addonNS.PeriodVisible()
  check("v3 secret target name no error", okSecret)
  check("v3 secret target row still appears", #vis >= 1, "rows " .. tostring(#vis))
  Stub.targetName = "Boar"

  addonNS.Profile().periodPanel = true
  addonNS.Fire("ED_PROFILE")
  Stub.now = 1210
  Stub.combatLock = false
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-click", 172)
  addonNS.PeriodRefresh()
  vis = addonNS.PeriodVisible()
  Stub.targeted = nil
  Stub.Click(vis[1] and vis[1].row)
  check("v3 out of combat click targets unit", Stub.targeted == "target", tostring(Stub.targeted))

  Stub.combatLock = true
  local okCombat = pcall(function()
    addonNS.PeriodRefresh()
    Stub.Click(vis[1] and vis[1].row)
  end)
  check("v3 combat click no blocked error", okCombat)
  Stub.combatLock = false

  addonNS.Profile().periodPos = { "TOP", "CENTER", -120, 40 }
  addonNS.Fire("ED_PROFILE")
  local panel = _G.EavesDropForeverPeriod
  local point, _, rel, x, y = panel:GetPoint()
  check("v3 profile change restores panel position",
    point == "TOP" and x == -120 and y == 40,
    tostring(point) .. " " .. tostring(x) .. " " .. tostring(y))

  addonNS.Profile().periodPanel = false
  addonNS.Fire("ED_PROFILE")
  panel = _G.EavesDropForeverPeriod
  check("v3 period off hides panel", not panel or panel:IsShown() == false)
  check("v3 period off unregisters events", addonNS.PeriodWatching() == false)
  check("v3 period off stops timer", addonNS.PeriodTimer() == false)

  -- Death log
  addonNS.Profile().deathRecap = true
  addonNS.Profile().deathAuto = true
  addonNS.Profile().deathHistory = false
  addonNS.Profile().deathHideRez = true
  addonNS.Fire("ED_PROFILE")
  if addonNS.db then addonNS.db.deaths = {} end
  Stub.playerDead = true
  Stub.recapEvents = {
    { sourceName = "Bandit", spellName = "Backstab", amount = 220, event = "SPELL_DAMAGE", timestamp = 20 },
    { sourceName = "Bandit", spellName = "Sinister Strike", amount = 400, event = "SPELL_DAMAGE", timestamp = 22, overkill = 40 },
  }
  local deathWin = _G.EavesDropForeverDeath
  if deathWin then deathWin:Hide() end
  Stub.Fire("PLAYER_DEAD")
  deathWin = _G.EavesDropForeverDeath
  local shown = addonNS.DeathVisible()
  check("v3 dying opens recap", deathWin and deathWin:IsShown() and shown.shown)
  check("v3 recap names killer", shown.kill and hasPiece(shown.kill, "Bandit"), tostring(shown.kill))
  check("v3 recap names killing spell", shown.kill and hasPiece(shown.kill, "Sinister Strike"), tostring(shown.kill))
  local firstHit = shown.rows[1] and tostring(shown.rows[1].text or "")
  local lastHit = shown.rows[#shown.rows] and tostring(shown.rows[#shown.rows].text or "")
  check("v3 hits in time order killing blow last",
    hasPiece(firstHit, "Backstab") and hasPiece(lastHit, "Sinister Strike"),
    firstHit .. " | " .. lastHit)

  Stub.holdTimers = true
  Stub.pending = {}
  Stub.recapEvents = nil
  if deathWin then deathWin:Hide() end
  Stub.Fire("PLAYER_DEAD")
  deathWin = _G.EavesDropForeverDeath
  check("v3 recap not ready waits", not deathWin or deathWin:IsShown() == false)
  Stub.recapEvents = {
    { sourceName = "Wolf", spellName = "Bite", amount = 90, event = "SPELL_DAMAGE", timestamp = 40 },
  }
  Stub.FlushTimers()
  deathWin = _G.EavesDropForeverDeath
  shown = addonNS.DeathVisible()
  check("v3 recap opens after wait", deathWin and deathWin:IsShown(), tostring(shown.kill))
  Stub.holdTimers = false

  local prevKey = 40
  Stub.recapEvents = {
    { sourceName = "Wolf", spellName = "Bite", amount = 90, event = "SPELL_DAMAGE", timestamp = prevKey },
  }
  addonNS.ShowDeathRecap()
  Stub.holdTimers = true
  Stub.pending = {}
  if deathWin then deathWin:Hide() end
  Stub.Fire("PLAYER_DEAD")
  Stub.FlushTimers()
  shown = addonNS.DeathVisible()
  local staleShown = shown.shown and shown.kill and hasPiece(shown.kill, "Wolf")
  -- Same death time as the previous recap must not be treated as the new death.
  check("v3 stale recap not shown as new death", not staleShown or (shown.summary and hasPiece(shown.summary, "not available")),
    tostring(shown.kill) .. " / " .. tostring(shown.summary))
  Stub.holdTimers = false

  local secretKiller = Stub.Secret("HiddenKiller")
  Stub.recapEvents = {
    { sourceName = secretKiller, spellName = "Fireball", amount = 900, event = "SPELL_DAMAGE", timestamp = 50 },
  }
  local okKiller = pcall(addonNS.ShowDeathRecap)
  shown = addonNS.DeathVisible()
  check("v3 secret killer no error", okKiller)
  check("v3 secret killer drawn or skipped", shown.kill ~= nil)

  local secretAmount = Stub.Secret(777)
  Stub.recapEvents = {
    { sourceName = "Bandit", spellName = "Fireball", amount = secretAmount, event = "SPELL_DAMAGE", timestamp = 51 },
  }
  addonNS.ShowDeathRecap()
  shown = addonNS.DeathVisible()
  local drewSecret, abbreviated = false, false
  for i = 1, #(shown.rows or {}) do
    if Stub.HasSecretArg(shown.rows[i].args) then drewSecret = true end
    if shown.rows[i].text and tostring(shown.rows[i].text):find("k", 1, true) then abbreviated = true end
  end
  check("v3 secret amount drawn", drewSecret)
  check("v3 secret amount not abbreviated", not abbreviated or drewSecret)

  Stub.recapEvents = nil
  addonNS.DeathRecord({
    side = "left", key = 4, amount = 333, name = "Flame Breath", who = "Emberwing", school = 4,
  })
  addonNS.ShowDeathRecap()
  shown = addonNS.DeathVisible()
  local hitText = ""
  for i = 1, #(shown.rows or {}) do hitText = hitText .. " " .. tostring(shown.rows[i].text or "") end
  check("v3 missing recap shows recorded hits",
    hasPiece(hitText, "Flame Breath") or hasPiece(hitText, "333") or hasPiece(hitText, "Emberwing"), hitText)
  check("v3 missing recap says unavailable", shown.summary and hasPiece(shown.summary, "not available"),
    tostring(shown.summary))

  StaticPopup1 = Stub.Frame()
  StaticPopup1:Show()
  addonNS.ShowDeathRecap()
  check("v3 release dialog stays visible", StaticPopup1:IsShown() == true)

  addonNS.Profile().deathRecap = false
  addonNS.Fire("ED_PROFILE")
  deathWin = _G.EavesDropForeverDeath
  if deathWin then deathWin:Hide() end
  Stub.Fire("PLAYER_DEAD")
  deathWin = _G.EavesDropForeverDeath
  check("v3 death switch off no window", not deathWin or deathWin:IsShown() == false)

  addonNS.Profile().deathRecap = true
  addonNS.Profile().deathAuto = true
  addonNS.Profile().deathHistory = false
  addonNS.Fire("ED_PROFILE")
  if addonNS.db then addonNS.db.deaths = {} end
  Stub.recapEvents = {
    { sourceName = "Bandit", spellName = "Sinister Strike", amount = 400, event = "SPELL_DAMAGE", timestamp = 60 },
  }
  addonNS.ShowDeathRecap()
  check("v3 history off stores no recap", #(addonNS.DeathHistory() or {}) == 0)

  addonNS.Profile().deathHistory = true
  addonNS.Fire("ED_PROFILE")
  addonNS.ShowDeathRecap()
  check("v3 history on saves recap", addonNS.DeathHistory()[1] ~= nil)
  if deathWin then deathWin:Hide() end
  addonNS.ShowSavedDeath(1)
  shown = addonNS.DeathVisible()
  check("v3 saved recap can be opened again", shown.shown == true)

  if deathWin then deathWin:Hide() end
  SlashCmdList.EAVESDROP("death")
  deathWin = _G.EavesDropForeverDeath
  check("v3 death command opens last recap", deathWin and deathWin:IsShown())

  Stub.playerDead = true
  Stub.playerGhost = true
  Stub.Fire("PLAYER_UNGHOST")
  check("v3 window stays after release", deathWin and deathWin:IsShown())
  Stub.playerGhost = false
  Stub.playerDead = false
  Stub.Fire("PLAYER_ALIVE")
  deathWin = _G.EavesDropForeverDeath
  check("v3 real resurrection hides window", not deathWin or deathWin:IsShown() == false)

  -- Combat segments
  addonNS.Profile().segmentSave = false
  addonNS.Profile().segmentMenu = true
  addonNS.Profile().segmentReview = true
  addonNS.Profile().segmentReplay = true
  addonNS.Fire("ED_PROFILE")
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 80, 4)
  Stub.combatLock = false
  Stub.Fire("PLAYER_REGEN_ENABLED")
  addonNS.OpenSegmentMenu()
  local lines = addonNS.SegmentMenuLines()
  local past = 0
  for i = 1, #lines do if lines[i].kind == "past" then past = past + 1 end end
  check("v3 saving off finished fight not in menu", past == 0, "past " .. tostring(past))

  addonNS.Profile().segmentSave = true
  addonNS.Fire("ED_PROFILE")
  Stub.holdTimers = true
  Stub.pending = {}
  Stub.now = 2000
  Stub.combatLock = true
  Stub.instanceType = "none"
  Stub.Fire("PLAYER_REGEN_DISABLED")
  check("v3 entering combat opens current fight", addonNS.SegmentCurrent() ~= nil)
  Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 120, 4)
  addonNS.OpenSegmentReview("current")
  local buildsBefore = addonNS.SegmentReviewBuilds()
  Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 40, 4)
  check("v3 live line does not rebuild review", addonNS.SegmentReviewBuilds() == buildsBefore,
    "builds " .. tostring(addonNS.SegmentReviewBuilds()) .. " before " .. tostring(buildsBefore))
  Stub.combatLock = false
  Stub.Fire("PLAYER_REGEN_ENABLED")
  check("v3 leave combat waits before save", addonNS.SegmentCurrent() ~= nil or #addonNS.SegmentList() == 0)
  Stub.now = Stub.now + 3
  Stub.FlushTimers()
  Stub.FlushTimers()
  check("v3 fight saved after meter wait", #addonNS.SegmentList() >= 1, "saved " .. tostring(#addonNS.SegmentList()))

  Stub.holdTimers = false
  Stub.now = 2100
  Stub.instanceType = "party"
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  Stub.Fire("ENCOUNTER_START", 1, "Hogger", 1, 5)
  Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 200, 4)
  Stub.combatLock = false
  Stub.Fire("ENCOUNTER_END", 1, "Hogger", 1, 5, true)
  Stub.Fire("PLAYER_REGEN_ENABLED")
  local namedBoss = false
  for i = 1, #addonNS.SegmentList() do
    local f = addonNS.SegmentList()[i]
    if f.boss and f.name and hasPiece(f.name, "Hogger") and (hasPiece(f.name, "Kill") or f.result == "kill") then
      namedBoss = true
    end
  end
  check("v3 boss encounter names fight and marks kill", namedBoss)

  Stub.now = 2200
  Stub.instanceType = "party"
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  Stub.now = Stub.now + 8
  Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 50, 4)
  Stub.combatLock = false
  Stub.Fire("PLAYER_REGEN_ENABLED")
  local ordinary = false
  for i = 1, #addonNS.SegmentList() do
    local f = addonNS.SegmentList()[i]
    if f.name == "Ordinary fight" then ordinary = true end
  end
  check("v3 dungeon non-boss named ordinary fight", ordinary)

  local beforeShort = #addonNS.SegmentList()
  Stub.now = 2300
  Stub.instanceType = "party"
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  Stub.now = Stub.now + 2
  Stub.combatLock = false
  Stub.Fire("PLAYER_REGEN_ENABLED")
  check("v3 short dungeon fight not saved", #addonNS.SegmentList() == beforeShort,
    "count " .. tostring(#addonNS.SegmentList()))

  local beforeWorld = #addonNS.SegmentList()
  Stub.now = 2400
  Stub.instanceType = "none"
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  Stub.now = Stub.now + 2
  Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 30, 4)
  Stub.combatLock = false
  Stub.Fire("PLAYER_REGEN_ENABLED")
  check("v3 short open-world fight saved", #addonNS.SegmentList() == beforeWorld + 1,
    "count " .. tostring(#addonNS.SegmentList()))

  Stub.holdTimers = true
  Stub.pending = {}
  Stub.now = 2500
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  local fightId = addonNS.SegmentCurrent() and addonNS.SegmentCurrent().id
  Stub.combatLock = false
  Stub.Fire("PLAYER_REGEN_ENABLED")
  Stub.now = Stub.now + 1
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  check("v3 settle keeps one fight", addonNS.SegmentCurrent() and addonNS.SegmentCurrent().id == fightId)
  Stub.combatLock = false
  Stub.Fire("PLAYER_REGEN_ENABLED")
  Stub.now = Stub.now + 4
  Stub.FlushTimers()
  Stub.FlushTimers()
  Stub.holdTimers = false

  addonNS.OpenSegmentMenu()
  lines = addonNS.SegmentMenuLines()
  check("v3 menu shows combined total", lines[1] and (lines[1].kind == "combined" or lines[2] and lines[2].kind == "combined"))
  local newestFirst = true
  local lastStop = nil
  for i = 1, #lines do
    if lines[i].kind == "past" and lines[i].fight then
      if lastStop and (lines[i].fight.stop or 0) > lastStop then newestFirst = false end
      lastStop = lines[i].fight.stop or 0
    end
  end
  check("v3 menu past fights newest first", newestFirst)

  local histBefore = addonNS.HistoryLen()
  local pastLine
  for i = 1, #lines do if lines[i].kind == "past" then pastLine = lines[i] break end end
  addonNS.SegmentPick(pastLine)
  local review = addonNS.SegmentReviewVisible()
  check("v3 picking past fight opens review", review.shown == true)
  check("v3 live feed unchanged by review", addonNS.HistoryLen() == histBefore)

  local spellLine
  for i = 1, #(review.lines or {}) do
    -- open damage page
  end
  addonNS.OpenSegmentReview(pastLine and pastLine.id)
  -- Force damage page by painting after pick; open first spell if present.
  local fight = pastLine and pastLine.fight
  if fight and fight.spells then
    local any
    for _, sp in pairs(fight.spells) do any = sp break end
    if any then
      -- Drive the review page through the public paint after setting viewing via pick.
      addonNS.SegmentPick(pastLine)
    end
  end
  review = addonNS.SegmentReviewVisible()
  check("v3 review summary shows duration or hidden",
    review.summary and (hasPiece(review.summary, "Duration") or hasPiece(review.summary, "hidden")
      or hasPiece(review.summary, "Current fight")),
    tostring(review.summary))

  -- Spell breakdown: fill a readable fight and open damage page via review internals.
  if fight then
    fight.hidden = false
    fight.plain = true
    fight.filled = true
    fight.spells = {
      [133] = {
        id = 133, name = "Fireball", hits = 4, crits = 1, total = 500, max = 180, avg = 125,
        targets = { { name = "Boar", amount = 500 } },
      },
    }
    fight.targets = { Boar = 500 }
    fight.damage = 500
    addonNS.SegmentPick(pastLine)
  end
  -- Click path: open spell then close.
  if addonNS.SegmentOpenSpell then
    -- Need damage page. Open review and call paint after setting page through a spell open
    -- from summary is not enough; call Open then OpenSpell after forcing page via a fake click.
  end

  -- Drive pages by opening review and using SegmentOpenSpell after we set the page
  -- through the review window tab scripts if present.
  local reviewWin = _G.EavesDropForeverReview
  if reviewWin and reviewWin.tabs and reviewWin.tabs[2] and reviewWin.tabs[2].scripts.OnClick then
    reviewWin.tabs[2].scripts.OnClick()
  end
  review = addonNS.SegmentReviewVisible()
  local spellText = table.concat(review.lines or {}, " | ")
  check("v3 spell line shows hits crits average maximum total percent",
    hasPiece(spellText, "hits") and hasPiece(spellText, "crits") and hasPiece(spellText, "avg")
      and hasPiece(spellText, "max") and hasPiece(spellText, "total") and hasPiece(spellText, "%"),
    spellText)

  if reviewWin and reviewWin.lines and reviewWin.lines[1] and reviewWin.lines[1].scripts.OnClick then
    reviewWin.lines[1].scripts.OnClick(reviewWin.lines[1])
  else
    addonNS.SegmentOpenSpell("Fireball")
  end
  review = addonNS.SegmentReviewVisible()
  local targetText = table.concat(review.lines or {}, " | ")
  check("v3 opening spell shows targets", hasPiece(targetText, "Boar") or hasPiece(review.note or "", "Fireball"),
    targetText .. " / " .. tostring(review.note))
  if reviewWin and reviewWin.back and reviewWin.back.scripts.OnClick then
    reviewWin.back.scripts.OnClick()
  else
    addonNS.SegmentCloseSpell()
  end
  review = addonNS.SegmentReviewVisible()
  spellText = table.concat(review.lines or {}, " | ")
  check("v3 closing spell returns to spell list", hasPiece(spellText, "Fireball") or hasPiece(spellText, "hits"),
    spellText)

  if fight then
    fight.hidden = true
    fight.plain = false
    fight.damage = Stub.Secret(999)
    addonNS.SegmentPick(pastLine)
    if reviewWin and reviewWin.tabs and reviewWin.tabs[2] then reviewWin.tabs[2].scripts.OnClick() end
    review = addonNS.SegmentReviewVisible()
    spellText = table.concat(review.lines or {}, " | ")
    check("v3 secret review amount not turned into percent or total",
      not hasPiece(spellText, "%") or hasPiece(spellText, "hidden") or hasPiece(review.summary or "", "hidden"),
      spellText .. " / " .. tostring(review.summary))
  end

  -- Meter fill-in
  Stub.meterTotal = 2500
  local last = addonNS.SegmentList()[#addonNS.SegmentList()]
  local filledAny = false
  for i = 1, #addonNS.SegmentList() do
    local f = addonNS.SegmentList()[i]
    if f.filled and not f.hidden and type(f.damage) == "number" then filledAny = true end
  end
  check("v3 readable meter totals replace hidden live totals", filledAny,
    last and tostring(last.filled) .. " " .. tostring(last.hidden) .. " " .. tostring(last.damage))

  Stub.meterMissing = true
  Stub.now = 2600
  Stub.instanceType = "none"
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, Stub.Secret(44), 4)
  Stub.combatLock = false
  Stub.Fire("PLAYER_REGEN_ENABLED")
  Stub.meterMissing = false
  last = addonNS.SegmentList()[#addonNS.SegmentList()]
  check("v3 hidden meter still saves fight", last ~= nil)
  addonNS.SegmentPick({ kind = "past", id = last.id, fight = last })
  review = addonNS.SegmentReviewVisible()
  check("v3 hidden meter summary says totals hidden",
    review.summary and hasPiece(review.summary, "hidden"), tostring(review.summary))

  -- Replay
  last = nil
  for i = #addonNS.SegmentList(), 1, -1 do
    if addonNS.SegmentList()[i].lines and #addonNS.SegmentList()[i].lines > 0 and not addonNS.SegmentList()[i].hidden then
      last = addonNS.SegmentList()[i]
      break
    end
  end
  if not last then last = addonNS.SegmentList()[#addonNS.SegmentList()] end
  if last then
    last.hidden = false
    last.plain = true
    last.lines = {
      { t = 0.2, name = "Fireball", amount = 100, heal = false },
      { t = 1.0, name = "Fireball", amount = 80, heal = false },
      { t = 2.0, name = "Heal", amount = 40, heal = true },
    }
    last.start = last.start or 0
    last.stop = (last.start or 0) + 3
    addonNS.OpenReplay(last.id)
    local rp = addonNS.ReplayVisible()
    check("v3 replay opens", rp.shown == true)
    addonNS.ReplayPlay()
    addonNS.ReplayPulse(0.3)
    rp = addonNS.ReplayVisible()
    local firstFeed = rp.feed[1]
    addonNS.ReplayPause()
    local pausedAt = addonNS.ReplayVisible().at
    addonNS.ReplayPulse(1)
    check("v3 pause stops the feed", addonNS.ReplayVisible().at == pausedAt)
    addonNS.ReplayPlay()
    check("v3 play resumes from same moment", addonNS.ReplayVisible().playing == true
      and addonNS.ReplayVisible().at == pausedAt)
    addonNS.ReplayPause()

    local function runToEnd(speed)
      addonNS.ReplaySeek(0)
      addonNS.ReplaySetSpeed(speed)
      addonNS.ReplayPlay()
      local steps = 0
      while addonNS.ReplayVisible().playing and steps < 400 do
        addonNS.ReplayPulse(0.1 * speed)
        steps = steps + 1
      end
      return steps
    end
    local slow = runToEnd(0.5)
    local normal = runToEnd(1)
    local fast = runToEnd(2)
    check("v3 faster speed reaches end sooner", fast < normal, "fast " .. fast .. " normal " .. normal)
    check("v3 slower speed takes longer", slow > normal, "slow " .. slow .. " normal " .. normal)

    addonNS.ReplaySeek(0)
    addonNS.ReplaySeek(1.0)
    rp = addonNS.ReplayVisible()
    check("v3 seek moves replay and meters match readable amounts",
      rp.at >= 1.0 and (rp.dmg or 0) > 0, tostring(rp.at) .. " dmg " .. tostring(rp.dmg))

    last.lines[#last.lines + 1] = { t = 2.5, name = "Fireball", hidden = true }
    addonNS.OpenReplay(last.id)
    addonNS.ReplaySeek(3)
    rp = addonNS.ReplayVisible()
    check("v3 replay secret amount drawn", #(rp.feed or {}) > 0)
    check("v3 replay secret not added and rate incomplete",
      rp.incomplete == true and rp.meters and hasPiece(rp.meters, "incomplete"),
      tostring(rp.meters))
  end

  local refused = false
  local oldPrint = addonNS.Print
  addonNS.Print = function(msg)
    if tostring(msg):find("combined", 1, true) then refused = true end
    if oldPrint then oldPrint(msg) end
  end
  addonNS.OpenReplay("combined")
  addonNS.Print = oldPrint
  check("v3 replay of combined total refused", refused or not addonNS.ReplayVisible().shown)

  local del = addonNS.SegmentList()[1]
  if del then
    addonNS.SegmentDelete(del.id)
    local still = false
    for i = 1, #addonNS.SegmentList() do
      if addonNS.SegmentList()[i].id == del.id then still = true end
    end
    check("v3 deleting one fight removes it", not still)
  else
    check("v3 deleting one fight removes it", false, "no fight")
  end

  addonNS.SegmentClear(false)
  check("v3 clearing all asks first", addonNS.segmentClearAsk == true)
  addonNS.SegmentClear(true)
  check("v3 clearing all empties menu and combined", #addonNS.SegmentList() == 0)

  -- Session limit: fill past the cap.
  for i = 1, 22 do
    Stub.now = 3000 + i * 10
    Stub.instanceType = "none"
    Stub.combatLock = true
    Stub.Fire("PLAYER_REGEN_DISABLED")
    Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 10, 1)
    Stub.combatLock = false
    Stub.Fire("PLAYER_REGEN_ENABLED")
  end
  check("v3 session limit drops oldest fight", #addonNS.SegmentList() <= 20,
    "count " .. tostring(#addonNS.SegmentList()))

  -- Save limit on login: persist trims.
  if addonNS.db then
    local packed = {}
    for i = 1, 12 do packed[i] = { id = "s" .. i, name = "Fight " .. i, lines = {}, start = i, stop = i + 1 } end
    addonNS.db.segments = packed
  end
  Stub.Fire("PLAYER_ENTERING_WORLD")
  check("v3 login keeps no more than save limit", #addonNS.SegmentList() <= 8,
    "count " .. tostring(#addonNS.SegmentList()))

  addonNS.Profile().segmentReview = false
  addonNS.Fire("ED_PROFILE")
  local reviewWin2 = _G.EavesDropForeverReview
  if reviewWin2 then reviewWin2:Hide() end
  SlashCmdList.EAVESDROP("review")
  reviewWin2 = _G.EavesDropForeverReview
  check("v3 review off command does not open window", not reviewWin2 or reviewWin2:IsShown() == false)

  addonNS.Profile().segmentReplay = false
  addonNS.Fire("ED_PROFILE")
  SlashCmdList.EAVESDROP("replay")
  local replayWin = _G.EavesDropForeverReplay
  check("v3 replay off command does not open window", not replayWin or replayWin:IsShown() == false)

  addonNS.Profile().segmentSave = false
  addonNS.Profile().segmentMenu = false
  addonNS.Profile().segmentReview = false
  addonNS.Profile().segmentReplay = false
  addonNS.Profile().deathHistory = false
  addonNS.Profile().periodPanel = false
  addonNS.Fire("ED_PROFILE")

  -- v4 acceptance: periodic panel
  addonNS.Profile().periodPanel = false
  addonNS.Fire("ED_PROFILE")
  if addonNS.PeriodClear then addonNS.PeriodClear() end
  Stub.now = 4000
  Stub.targetName = "Riverpaw"
  Stub.targetDead = false
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-v4-off", 1943)
  addonNS.PeriodRefresh()
  check("v4 period off cast creates no row", #(addonNS.PeriodVisible() or {}) == 0)

  addonNS.Profile().periodPanel = true
  addonNS.Fire("ED_PROFILE")
  Stub.spellDesc[1943] = "Finishing move that causes damage over 16 sec."
  Stub.spellDesc[703] = "Garrote the target, causing damage over 18 sec."
  Stub.now = 4010
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rup", 1943)
  Stub.Fire("UNIT_SPELLCAST_SENT", "player", "Riverpaw", "Cast-gar", 703)
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-gar", 703)
  addonNS.PeriodRefresh()
  vis = addonNS.PeriodVisible()
  local two = vis[1] and vis[1].spells and #vis[1].spells >= 2
  check("v4 two spells on one unit make one row with two icons", #vis == 1 and two,
    "rows " .. tostring(#vis) .. " icons " .. tostring(vis[1] and vis[1].spells and #vis[1].spells))

  hidden = Stub.Secret("HiddenRogue")
  Stub.targetName = hidden
  local okV4Secret = pcall(function()
    Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-v4-sec", 1943)
    addonNS.PeriodRefresh()
  end)
  check("v4 secret target name no lua error", okV4Secret)
  Stub.targetName = "Riverpaw"

  if addonNS.PeriodClear then addonNS.PeriodClear() end
  Stub.now = 4020
  Stub.combatLock = false
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-v4-click", 1943)
  addonNS.PeriodRefresh()
  vis = addonNS.PeriodVisible()
  Stub.targeted = nil
  Stub.Click(vis[1] and vis[1].row)
  check("v4 out of combat click targets unit", Stub.targeted == "target", tostring(Stub.targeted))

  Stub.combatLock = true
  local okV4Combat = pcall(function()
    addonNS.PeriodRefresh()
    Stub.Click(vis[1] and vis[1].row)
  end)
  check("v4 combat click no blocked-action error", okV4Combat)

  Stub.plates = { nameplate1 = "Creature-Wolf", nameplate2 = "Creature-Boar" }
  Stub.plateNames = { nameplate1 = "Wolf", nameplate2 = "Boar" }
  if addonNS.PeriodClear then addonNS.PeriodClear() end
  Stub.combatLock = false
  Stub.now = 4030
  Stub.Fire("UNIT_SPELLCAST_SENT", "player", "Wolf", "Cast-np1", 1943)
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-np1", 1943)
  Stub.Fire("UNIT_SPELLCAST_SENT", "player", "Boar", "Cast-np2", 703)
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-np2", 703)
  addonNS.PeriodRefresh()
  vis = addonNS.PeriodVisible()
  local firstRow = vis[1] and vis[1].row
  local bound = firstRow and firstRow.boundUnit
  Stub.combatLock = true
  Stub.deadUnits = { nameplate1 = true }
  Stub.Fire("UNIT_HEALTH", "nameplate1")
  addonNS.PeriodRefresh()
  vis = addonNS.PeriodVisible()
  Stub.targeted = nil
  local clickRow = vis[1] and vis[1].row
  if clickRow and clickRow.overlay and clickRow.overlay:IsShown() then
    Stub.Click(clickRow.overlay)
  elseif clickRow then
    Stub.Click(clickRow)
  end
  check("v4 combat unit change click does not target previous unit",
    Stub.targeted ~= bound, "targeted " .. tostring(Stub.targeted) .. " bound " .. tostring(bound)
      .. " now " .. tostring(clickRow and clickRow.unitToken))
  check("v4 combat click that cannot target lights nameplate",
    addonNS.PeriodLit and addonNS.PeriodLit() ~= nil, tostring(addonNS.PeriodLit and addonNS.PeriodLit()))
  Stub.deadUnits = nil
  Stub.combatLock = false
  Stub.plates = nil

  addonNS.Profile().periodPanel = false
  addonNS.Fire("ED_PROFILE")
  panel = _G.EavesDropForeverPeriod
  check("v4 period off hides panel unregisters events stops timer",
    (not panel or panel:IsShown() == false) and addonNS.PeriodWatching() == false
      and addonNS.PeriodTimer() == false)

  addonNS.Profile().periodPanel = true
  addonNS.Fire("ED_PROFILE")
  Stub.now = 4700
  Stub.combatLock = false
  Stub.targetName = "Riverpaw"
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-sweep", 1943)
  addonNS.PeriodRefresh()
  vis = addonNS.PeriodVisible()
  local sweep = vis[1] and vis[1].row and vis[1].row.cools and vis[1].row.cools[1]
  check("v4 periodic icon shows a cooldown sweep",
    sweep and sweep:IsShown() and sweep.cooldown and sweep.cooldown.duration,
    sweep and tostring(sweep.cooldown and sweep.cooldown.duration))
  addonNS.Profile().periodPanel = false
  addonNS.Fire("ED_PROFILE")

  -- v4 death polish
  addonNS.Profile().deathRecap = true
  addonNS.Profile().deathAuto = true
  addonNS.Profile().deathNotes = true
  addonNS.Fire("ED_PROFILE")
  Stub.playerClass = "ROGUE"
  Stub.playerClassName = "Rogue"
  Stub.targetClass = "ROGUE"
  Stub.targetClassName = "Rogue"
  Stub.targetName = "Riverpaw"
  Stub.recapEvents = {
    { sourceName = "Riverpaw", spellName = "Backstab", amount = 220, event = "SPELL_DAMAGE", timestamp = 70, currentHP = 640, sourceClass = "ROGUE" },
    { sourceName = "Riverpaw", spellName = "Sinister Strike", amount = 400, event = "SPELL_DAMAGE", timestamp = 72, overkill = 40, currentHP = 0, sourceClass = "ROGUE" },
  }
  addonNS.ShowDeathRecap()
  shown = addonNS.DeathVisible()
  check("v4 death window shows health strip", shown.healthStrip == true, tostring(shown.healthPct))
  check("v4 class note names killer class and counter",
    shown.classNote and hasPiece(shown.classNote, "Rogue") and hasPiece(shown.classNote, "Counter"),
    tostring(shown.classNote))
  check("v4 ready defensives show spell names",
    shown.ready and (hasPiece(shown.ready, "Evasion") or hasPiece(shown.ready, "Vanish")
      or hasPiece(shown.ready, "Sprint") or hasPiece(shown.ready, "none")
      or hasPiece(shown.ready, "hidden")),
    tostring(shown.ready))
  check("v4 ready defensives do not show raw ids",
    not (shown.ready and (hasPiece(shown.ready, "5277") or hasPiece(shown.ready, "1856")
      or hasPiece(shown.ready, "2983"))),
    tostring(shown.ready))
  local deathHits = ""
  for i = 1, #(shown.rows or {}) do deathHits = deathHits .. " " .. tostring(shown.rows[i].text or "") end
  check("v4 death preview shows full summary and hit lines",
    shown.summary and shown.summary ~= "" and hasPiece(deathHits, "Sinister Strike")
      and hasPiece(deathHits, "Backstab"),
    tostring(shown.summary) .. " / " .. deathHits)

  -- v4 segments
  addonNS.Profile().segmentSave = false
  addonNS.Profile().segmentMenu = true
  addonNS.Profile().segmentReview = true
  addonNS.Profile().segmentReplay = true
  addonNS.Profile().segmentHoldBoss = true
  addonNS.Profile().segmentKeepBestWipe = true
  addonNS.Fire("ED_PROFILE")
  if addonNS.SegmentClear then addonNS.SegmentClear(true) end
  Stub.holdTimers = false
  Stub.now = 4100
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 80, 1)
  Stub.combatLock = false
  Stub.Fire("PLAYER_REGEN_ENABLED")
  addonNS.OpenSegmentMenu()
  lines = addonNS.SegmentMenuLines()
  past = 0
  for i = 1, #lines do if lines[i].kind == "past" then past = past + 1 end end
  check("v4 saving off finished fight not in menu", past == 0, "past " .. tostring(past))

  addonNS.Profile().segmentSave = true
  addonNS.Fire("ED_PROFILE")
  Stub.now = 4200
  Stub.instanceType = "party"
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  Stub.Fire("ENCOUNTER_START", 1, "Hogger", 1, 5)
  Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 200, 1)
  Stub.combatLock = false
  Stub.Fire("ENCOUNTER_END", 1, "Hogger", 1, 5, true)
  Stub.Fire("PLAYER_REGEN_ENABLED")
  namedBoss = false
  for i = 1, #addonNS.SegmentList() do
    local f = addonNS.SegmentList()[i]
    if f.boss and f.name and hasPiece(f.name, "Hogger") and (hasPiece(f.name, "Kill") or f.result == "kill") then
      namedBoss = true
    end
  end
  check("v4 boss fight named and marked kill or wipe", namedBoss)

  beforeShort = #addonNS.SegmentList()
  Stub.now = 4300
  Stub.instanceType = "party"
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  Stub.now = Stub.now + 2
  Stub.combatLock = false
  Stub.Fire("PLAYER_REGEN_ENABLED")
  check("v4 short dungeon fight not saved", #addonNS.SegmentList() == beforeShort,
    "count " .. tostring(#addonNS.SegmentList()))

  beforeWorld = #addonNS.SegmentList()
  Stub.now = 4400
  Stub.instanceType = "none"
  Stub.meterSpells = { { spellID = 1752, totalAmount = 310 } }
  Stub.spellDesc[1752] = "An instant strike that causes Physical damage."
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  addonNS.MatchCast(1752)
  Stub.now = 4400.2
  Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 120, 1)
  Stub.now = 4400.4
  addonNS.MatchCast(1752)
  Stub.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 190, 1)
  Stub.now = 4402
  Stub.combatLock = false
  Stub.Fire("PLAYER_REGEN_ENABLED")
  last = addonNS.SegmentList()[#addonNS.SegmentList()]
  check("v4 short world fight saved", #addonNS.SegmentList() == beforeWorld + 1,
    "count " .. tostring(#addonNS.SegmentList()))
  addonNS.SegmentPick({ kind = "past", id = last.id, fight = last })
  reviewWin = _G.EavesDropForeverReview
  if reviewWin and reviewWin.tabs and reviewWin.tabs[2] and reviewWin.tabs[2].scripts.OnClick then
    reviewWin.tabs[2].scripts.OnClick()
  end
  review = addonNS.SegmentReviewVisible()
  spellText = table.concat(review.lines or {}, " | ")
  local fromLines = last and last.lines and #last.lines >= 2
  check("v4 meter fill spell line shows hits crits average maximum from saved lines",
    fromLines and hasPiece(spellText, "hits") and hasPiece(spellText, "crits")
      and hasPiece(spellText, "avg") and hasPiece(spellText, "max")
      and not hasPiece(spellText, "hits unknown"),
    spellText)
  check("v4 review window shows spell icon and bar on each spell row",
    review.rows and review.rows[1] and review.rows[1].icon and review.rows[1].bar,
    review.rows and review.rows[1] and tostring(review.rows[1].icon) .. " " .. tostring(review.rows[1].bar))

  addonNS.OpenSegmentMenu()
  local picker = addonNS.SegmentPickerVisible()
  check("v4 picker shows a bar on each fight row",
    picker.rows and picker.rows[1] and picker.rows[1].bar, picker.rows and picker.rows[1] and tostring(picker.rows[1].bar))

  local graphite = addonNS.SegmentPickerVisible().bg
  addonNS.Profile().theme = "ember"
  addonNS.Fire("ED_PROFILE")
  addonNS.OpenSegmentMenu()
  local ember = addonNS.SegmentPickerVisible().bg
  check("v4 switching theme changes window colors",
    graphite and ember and (graphite[1] ~= ember[1] or graphite[2] ~= ember[2] or graphite[3] ~= ember[3]),
    tostring(graphite and graphite[1]) .. " -> " .. tostring(ember and ember[1]))
  addonNS.Profile().theme = "graphite"
  addonNS.Fire("ED_PROFILE")

  -- Hold after boss
  Stub.now = 4500
  Stub.instanceType = "party"
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  Stub.Fire("ENCOUNTER_START", 2, "VanCleef", 1, 5)
  Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 90, 1)
  Stub.combatLock = false
  Stub.Fire("ENCOUNTER_END", 2, "VanCleef", 1, 8, true)
  Stub.Fire("PLAYER_REGEN_ENABLED")
  local bossId = addonNS.SegmentHoldId and addonNS.SegmentHoldId()
  addonNS.OpenSegmentReview()
  review = addonNS.SegmentReviewVisible()
  Stub.now = 4502
  Stub.instanceType = "none"
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  Stub.combatLock = false
  Stub.Fire("PLAYER_REGEN_ENABLED")
  addonNS.OpenSegmentReview()
  review = addonNS.SegmentReviewVisible()
  check("v4 after boss fight review stays on that fight for hold time",
    review.title and hasPiece(review.title, "VanCleef"), tostring(review.title) .. " hold " .. tostring(bossId))

  -- Keep-best wipe
  if addonNS.SegmentClear then addonNS.SegmentClear(true) end
  local progresses = { 10, 40, 20, 30, 15 }
  for i = 1, #progresses do
    Stub.now = 4600 + i * 20
    Stub.instanceType = "raid"
    Stub.combatLock = true
    Stub.Fire("PLAYER_REGEN_DISABLED")
    Stub.Fire("ENCOUNTER_START", 9, "Ragnaros", 1, 5)
    Stub.now = Stub.now + 8
    Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 50, 1)
    Stub.combatLock = false
    Stub.Fire("ENCOUNTER_END", 9, "Ragnaros", 1, progresses[i], false)
    Stub.Fire("PLAYER_REGEN_ENABLED")
  end
  local sawWeak, sawBest = false, false
  for i = 1, #addonNS.SegmentList() do
    local f = addonNS.SegmentList()[i]
    if f.encounter == "Ragnaros" and f.result == "wipe" then
      if f.progress == 10 then sawWeak = true end
      if f.progress == 40 then sawBest = true end
    end
  end
  check("v4 keep-best removes the weaker wipe", sawBest and not sawWeak,
    "best " .. tostring(sawBest) .. " weak " .. tostring(sawWeak) .. " n " .. tostring(#addonNS.SegmentList()))

  -- Replay seek and combined refuse
  last = addonNS.SegmentList()[#addonNS.SegmentList()]
  if last then
    last.lines = last.lines or {}
    if #last.lines == 0 then
    last.lines = {
      { t = 0.2, name = "Sinister Strike", amount = 100, heal = false },
      { t = 1.4, name = "Backstab", amount = 140, heal = false, crit = true },
      { t = 1.8, heal = true, amount = 40, who = "Field Medic" },
      { t = 2.2, name = "Eviscerate", amount = 220, heal = false },
    }
      last.start = last.start or 0
      last.stop = (last.start or 0) + 4
    end
    addonNS.OpenReplay(last.id)
    local rp = addonNS.ReplayVisible()
    check("v4 replay shows play pause speed and seek",
      rp.play and rp.pause and rp.speedBtn and rp.seek, tostring(rp.shown))
    local seek = addonNS.ReplaySeekControl and addonNS.ReplaySeekControl()
    local chosen = 1.4
    if seek and seek.SetValue then seek:SetValue(chosen) else addonNS.ReplaySeek(chosen) end
    rp = addonNS.ReplayVisible()
    check("v4 seek moves replay to the chosen moment",
      rp.at and math.abs(rp.at - chosen) < 0.05, tostring(rp.at))
    check("v4 seek control can choose a moment other than the middle",
      rp.seekMax and chosen < (rp.seekMax * 0.5) and rp.at < (rp.seekMax * 0.5),
      tostring(rp.at) .. " max " .. tostring(rp.seekMax))
    addonNS.ReplaySeek(2.0)
    rp = addonNS.ReplayVisible()
    local feed = table.concat(rp.feed or {}, " | ")
    check("v4 unnamed heal uses the source or Unknown heal",
      hasPiece(feed, "Field Medic") or hasPiece(feed, "Unknown heal"), feed)
  else
    check("v4 replay shows play pause speed and seek", false, "no fight")
    check("v4 seek moves replay to the chosen moment", false, "no fight")
    check("v4 seek control can choose a moment other than the middle", false, "no fight")
  end

  refused = false
  oldPrint = addonNS.Print
  addonNS.Print = function(msg)
    if tostring(msg):find("combined", 1, true) then refused = true end
    if oldPrint then oldPrint(msg) end
  end
  addonNS.OpenReplay("combined")
  addonNS.Print = oldPrint
  check("v4 replay of combined total refused", refused or not addonNS.ReplayVisible().shown)

  addonNS.Profile().segmentReview = false
  addonNS.Fire("ED_PROFILE")
  reviewWin2 = _G.EavesDropForeverReview
  if reviewWin2 then reviewWin2:Hide() end
  SlashCmdList.EAVESDROP("review")
  reviewWin2 = _G.EavesDropForeverReview
  check("v4 review off command does not open window", not reviewWin2 or reviewWin2:IsShown() == false)

  addonNS.Profile().segmentSave = false
  addonNS.Profile().segmentMenu = false
  addonNS.Profile().segmentReview = false
  addonNS.Profile().segmentReplay = false
  addonNS.Profile().deathHistory = false
  addonNS.Profile().periodPanel = false
  addonNS.Fire("ED_PROFILE")
end
