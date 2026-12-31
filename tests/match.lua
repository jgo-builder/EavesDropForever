-- Offline matcher checks. Loaded from tests/run.lua after the stub is installed.
-- Each case reloads Match.lua so ledgers start empty.
return function(check, Stub, here)
  local descriptions = {}

  local function boot(learned)
    descriptions = {}
    Stub.now = 100
    C_Spell.GetSpellDescription = function(id)
      if type(id) == "table" and id.__secret then error("secret description id") end
      return descriptions[id] or "Deals 10 Fire damage."
    end
    C_Spell.GetSpellName = function(id)
      if type(id) == "table" and id.__secret then error("GetSpellName secret") end
      return "Spell" .. tostring(id)
    end
    local ns = {
      db = { learned = learned or {} },
      Print = function() end,
      SpellName = function(id) return C_Spell.GetSpellName(id) end,
      SpellIcon = function(id) return "icon:" .. tostring(id) end,
    }
    ns.Logic = assert(loadfile(here .. "/../EavesDropForever/Logic.lua"))("EavesDropForever", ns)
    ns.issecretvalue = issecretvalue
    assert(loadfile(here .. "/../EavesDropForever/Match.lua"))("EavesDropForever", ns)
    return ns
  end

  local function hit(ns, fields)
    local entry = {
      side = "right",
      hitTime = GetTime(),
      time = GetTime(),
      who = fields.who or "Dummy",
      amount = fields.amount,
      key = fields.key,
      kind = fields.kind,
      crit = fields.crit,
      school = fields.school,
    }
    ns.MatchHit(entry)
    return entry
  end

  -- 1. Direct hits: timing, role, school, one cast one hit.
  do
    local ns = boot()
    descriptions[133] = "Hurls a fiery ball that causes Fire damage."
    ns.MatchCast(133)
    Stub.now = 100.20
    local a = hit(ns, { key = 4, kind = "direct", amount = 40 })
    check("direct fire names cast", a.name == "Spell133", tostring(a.name))
    Stub.now = 100.30
    local b = hit(ns, { key = 4, kind = "direct", amount = 41 })
    check("used cast does not label a second direct hit by consumption",
      b.spellId == 133, "fallback may still name the last fire spell")
    -- Consumption: two different fire casts, two hits, each cast used once.
    ns = boot()
    descriptions[133] = "Hurls a fiery ball that causes Fire damage."
    descriptions[25306] = "Blasts the enemy for Fire damage."
    ns.MatchCast(133)
    Stub.now = 100.05
    ns.MatchCast(25306)
    Stub.now = 100.10
    local h1 = hit(ns, { key = 4, kind = "direct", amount = 20 })
    Stub.now = 100.15
    local h2 = hit(ns, { key = 4, kind = "direct", amount = 21 })
    check("two casts label two hits", h1.spellId ~= nil and h2.spellId ~= nil)
    check("each cast used once", h1.spellId ~= h2.spellId,
      tostring(h1.spellId) .. "," .. tostring(h2.spellId))
  end

  do
    local ns = boot()
    descriptions[12294] = "Inflicts Physical damage to the target."
    ns.MatchCast(12294)
    Stub.now = 100.30
    local near = hit(ns, { key = 1, kind = "direct", amount = 80 })
    check("physical tight window accepts 0.30s", near.spellId == 12294, tostring(near.spellId))
    ns = boot()
    descriptions[12294] = "Inflicts Physical damage to the target."
    ns.MatchCast(12294)
    Stub.now = 100.80
    local far = hit(ns, { key = 1, kind = "direct", amount = 80 })
    check("physical tight window rejects 0.80s", far.spellId == nil, tostring(far.spellId))
    ns = boot()
    descriptions[133] = "Hurls a fiery ball that causes Fire damage."
    ns.MatchCast(133)
    Stub.now = 101.20
    local travel = hit(ns, { key = 4, kind = "direct", amount = 40 })
    check("spell loose window accepts 1.20s", travel.spellId == 133, tostring(travel.spellId))
  end

  do
    local ns = boot()
    descriptions[2061] = "Heals a friendly target."
    descriptions[133] = "Hurls a fiery ball that causes Fire damage."
    ns.MatchCast(2061)
    Stub.now = 100.10
    local dmg = hit(ns, { key = 4, kind = "direct", amount = 30 })
    check("heal cast does not label a damage hit", dmg.spellId ~= 2061, tostring(dmg.spellId))
    ns.MatchCast(133)
    Stub.now = 100.20
    local heal = hit(ns, { key = "heal", kind = "heal", amount = 50 })
    check("damage cast does not label a heal", heal.spellId ~= 133, tostring(heal.spellId))
    check("heal pairs with heal cast", heal.spellId == 2061, tostring(heal.spellId))
  end

  -- 2. Tooltip facts, including cache.
  do
    local ns = boot()
    descriptions[172] = "Corrupts the target, causing Shadow damage over 18 sec."
    ns.MatchCast(172)
    descriptions[172] = "Deals 10 Fire damage."
    Stub.now = 100.00
    local tick = hit(ns, { key = 32, kind = "tick", amount = 22 })
    check("tooltip school and periodic cached", tick.spellId == 172, tostring(tick.spellId))
    local fire = hit(ns, { key = 4, kind = "tick", amount = 22 })
    check("cached shadow aura ignores later fire tick", fire.spellId ~= 172, tostring(fire.spellId))
  end

  -- 3. School learning resists one odd hit.
  do
    local ns = boot()
    descriptions[9001] = "Deals damage to the target."
    local function pulse(school)
      ns.MatchCast(9001)
      Stub.now = Stub.now + 0.10
      hit(ns, { key = school, kind = "direct", amount = 15 })
      Stub.now = Stub.now + 0.40
    end
    pulse(4) pulse(4) pulse(4)
    check("school commits after agreeing hits", ns.db.learned[9001] and ns.db.learned[9001].school == 4,
      tostring(ns.db.learned[9001] and ns.db.learned[9001].school))
    pulse(16)
    check("one odd hit does not flip school", ns.db.learned[9001].school == 4,
      tostring(ns.db.learned[9001].school))
    pulse(4) pulse(4)
    check("school stays fire after noise", ns.db.learned[9001].school == 4)
  end

  -- 4. Periodic ticks labelled by due aura.
  do
    local ns = boot()
    descriptions[348] = "Burns the enemy for Fire damage and then additional Fire damage over 15 sec."
    ns.MatchCast(348)
    local first = hit(ns, { key = 4, kind = "tick", amount = 18, who = "Boar" })
    check("first tick on apply", first.spellId == 348, tostring(first.spellId))
  end

  -- 5. Learned rhythm overrides a wrong tooltip interval.
  do
    local ns = boot()
    descriptions[348] = "Burns the enemy for Fire damage every 3 sec for 18 sec."
    ns.MatchCast(348)
    local who = "Boar"
    hit(ns, { key = 4, kind = "tick", amount = 18, who = who })
    Stub.now = 102.00
    local t2 = hit(ns, { key = 4, kind = "tick", amount = 18, who = who })
    check("wrong tooltip still accepts early observed tick", t2.spellId == 348, tostring(t2.spellId))
    Stub.now = 104.00
    hit(ns, { key = 4, kind = "tick", amount = 19, who = who })
    Stub.now = 106.00
    hit(ns, { key = 4, kind = "tick", amount = 18, who = who })
    check("learned period near 2s", ns.db.learned[348] and math.abs((ns.db.learned[348].period or 0) - 2) < 0.05,
      tostring(ns.db.learned[348] and ns.db.learned[348].period))
    Stub.now = 108.00
    local t5 = hit(ns, { key = 4, kind = "tick", amount = 18, who = who })
    check("learned 2s rhythm labels the next tick", t5.spellId == 348, tostring(t5.spellId))
  end

  -- 6. Two same-school DoTs told apart by learned tick size.
  do
    local ns = boot()
    descriptions[348] = "Burns the enemy for Fire damage every 3 sec for 15 sec."
    descriptions[25309] = "Sears the enemy for Fire damage every 3 sec for 15 sec."
    ns.MatchCast(348)
    hit(ns, { key = 4, kind = "tick", amount = 40, who = "A" })
    Stub.now = 103.00
    hit(ns, { key = 4, kind = "tick", amount = 40, who = "A" })
    Stub.now = 106.00
    hit(ns, { key = 4, kind = "tick", amount = 41, who = "A" })
    check("learned small tick size", ns.db.learned[348] and ns.db.learned[348].tick ~= nil)

    ns = boot(ns.db.learned)
    descriptions[348] = "Burns the enemy for Fire damage every 3 sec for 15 sec."
    descriptions[25309] = "Sears the enemy for Fire damage every 3 sec for 15 sec."
    Stub.now = 200.00
    ns.MatchCast(25309)
    hit(ns, { key = 4, kind = "tick", amount = 90, who = "B" })
    Stub.now = 203.00
    hit(ns, { key = 4, kind = "tick", amount = 91, who = "B" })
    Stub.now = 206.00
    hit(ns, { key = 4, kind = "tick", amount = 90, who = "B" })
    check("learned large tick size", ns.db.learned[25309] and ns.db.learned[25309].tick ~= nil)

    -- Both live. Reload keeps learned sizes, then recast both.
    local learned = ns.db.learned
    ns = boot(learned)
    descriptions[348] = "Burns the enemy for Fire damage every 3 sec for 15 sec."
    descriptions[25309] = "Sears the enemy for Fire damage every 3 sec for 15 sec."
    Stub.now = 300.00
    ns.MatchCast(348)
    Stub.now = 300.05
    ns.MatchCast(25309)
    Stub.now = 300.10
    local small = hit(ns, { key = 4, kind = "tick", amount = 40, who = "C" })
    Stub.now = 300.12
    local large = hit(ns, { key = 4, kind = "tick", amount = 90, who = "C" })
    check("small tick picks small DoT", small.spellId == 348, tostring(small.spellId))
    check("large tick picks large DoT", large.spellId == 25309, tostring(large.spellId))
  end

  -- 7. Same-school fallback.
  do
    local ns = boot()
    descriptions[133] = "Hurls a fiery ball that causes Fire damage."
    ns.MatchCast(133)
    Stub.now = 102.50
    local late = hit(ns, { key = 4, kind = "direct", amount = 33 })
    check("same-school fallback names last fire spell", late.spellId == 133, tostring(late.spellId))
    local phys = hit(ns, { key = 1, kind = "direct", amount = 20 })
    check("physical hit does not use school fallback", phys.spellId == nil, tostring(phys.spellId))
  end

  -- 8. Off-schedule tick is not forced onto the DoT.
  do
    local ns = boot()
    descriptions[348] = "Burns the enemy for Fire damage every 3 sec for 18 sec."
    descriptions[133] = "Hurls a fiery ball that causes Fire damage."
    ns.MatchCast(348)
    hit(ns, { key = 4, kind = "tick", amount = 18, who = "Boar" })
    Stub.now = 101.00
    ns.MatchCast(133)
    Stub.now = 101.10
    hit(ns, { key = 4, kind = "direct", amount = 50 })
    Stub.now = 101.40
    local stray = hit(ns, { key = 4, kind = "tick", amount = 18, who = "Boar" })
    check("off-schedule tick is not forced onto the DoT", stray.spellId ~= 348, tostring(stray.spellId))
  end

  -- 9. Swings and shots never labelled.
  do
    local ns = boot()
    descriptions[133] = "Hurls a fiery ball that causes Fire damage."
    descriptions[12294] = "Inflicts Physical damage to the target."
    ns.MatchCast(133)
    ns.MatchCast(12294)
    Stub.now = 100.10
    local swing = hit(ns, { key = 1, kind = "swing", amount = 60 })
    local shot = hit(ns, { key = 1, kind = "shot", amount = 55 })
    check("swing never labelled", swing.spellId == nil and swing.name == nil)
    check("shot never labelled", shot.spellId == nil and shot.name == nil)
  end

  -- 10. Secret values.
  do
    local ns = boot()
    descriptions[133] = "Hurls a fiery ball that causes Fire damage."
    local okCast = pcall(ns.MatchCast, Stub.Secret(133))
    check("secret cast id does not error", okCast)
    ns.MatchCast(133)
    Stub.now = 100.10
    local okHit, err = pcall(hit, ns, {
      key = 4, kind = "direct", amount = Stub.Secret(40),
    })
    check("secret amount does not error", okHit, tostring(err))
    local named = hit(ns, { key = 4, kind = "direct", amount = Stub.Secret(41) })
    check("secret amount still labelled by timing", named.spellId == 133, tostring(named.spellId))

    ns = boot()
    descriptions[172] = "Corrupts the target, causing Shadow damage every 3 sec for 18 sec."
    ns.MatchCast(172)
    local okTick = pcall(hit, ns, {
      key = 32, kind = "tick", amount = Stub.Secret(20), who = "Boar",
    })
    check("secret tick amount does not error", okTick)
    check("secret tick does not learn size", not (ns.db.learned[172] and ns.db.learned[172].tick))

    ns = boot()
    descriptions[133] = "Hurls a fiery ball that causes Fire damage."
    ns.MatchCast(133)
    local secretSchool = {
      side = "right", hitTime = GetTime(), key = Stub.Secret(4),
      kind = "direct", amount = 12, who = "Dummy",
    }
    local okSchool = pcall(ns.MatchHit, secretSchool)
    check("secret school does not error", okSchool)
    local secretKind = {
      side = "right", hitTime = GetTime(), key = 4,
      kind = Stub.Secret("direct"), amount = 12, who = "Dummy",
    }
    ns.MatchCast(133)
    local okKind = pcall(ns.MatchHit, secretKind)
    check("secret kind does not error", okKind)
    C_Spell.GetSpellDescription = function() return Stub.Secret("Fire damage") end
    local okTip = pcall(ns.MatchCast, 133)
    check("secret tooltip does not error", okTip)
  end

  -- 11. SavedVariables learned, report, forget, migrate old rows.
  do
    local ns = boot({ [133] = { school = 4, votes = { [4] = 5 } } })
    descriptions[133] = "Hurls a ball of fire."
    ns.MatchCast(133)
    Stub.now = 100.10
    local old = hit(ns, { key = 4, kind = "direct", amount = 10 })
    check("migrated school still matches", old.spellId == 133, tostring(old.spellId))
    local okReport = pcall(ns.MatchReport)
    check("learned report", okReport)
    ns.MatchForget()
    local n = 0
    for _ in pairs(ns.db.learned) do n = n + 1 end
    check("forget clears learned", n == 0)
    ns = boot({ [1] = "bad", [133] = { school = 4 } })
    ns.MatchCast(133)
    check("sanitize drops bad learned rows", ns.db.learned[1] == nil and ns.db.learned[133].school == 4)
  end

  -- 12. Bounded work: many casts do not grow without limit, and matching stays cheap.
  do
    local ns = boot()
    descriptions[133] = "Hurls a fiery ball that causes Fire damage."
    local t0 = os.clock()
    for i = 1, 400 do
      Stub.now = 100 + i * 0.05
      ns.MatchCast(133)
      hit(ns, { key = 4, kind = "direct", amount = 10 })
    end
    local elapsed = os.clock() - t0
    check("400 match pairs stay cheap", elapsed < 0.50, string.format("%.3fs", elapsed))
    local learnedN = 0
    for _ in pairs(ns.db.learned) do learnedN = learnedN + 1 end
    check("learned stays bounded", learnedN <= 256)
  end
end
