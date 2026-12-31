-- Fuzz event and colour parsers with random and malformed input.
return function(check, Stub, here, addonNS)
  local Logic = addonNS.Logic
  math.randomseed(1700)
  local bad = 0
  for _ = 1, 200 do
    local r = math.random() * 2 - 0.5
    local g = math.random() * 2 - 0.5
    local b = math.random() * 2 - 0.5
    local ok, kind = pcall(Logic.KindOfColor, r, g, b)
    if not ok then bad = bad + 1 end
    if kind ~= nil and type(kind) ~= "string" then bad = bad + 1 end
  end
  check("colour parser survives random channels", bad == 0, "bad " .. bad)
  check("colour parser accepts a zero channel", Logic.KindOfColor(0, 0, 0) == nil)
  check("colour parser rejects a missing channel", Logic.KindOfColor(nil, 1, 1) == nil)
  check("colour parser rejects a secret channel", Logic.KindOfColor(Stub.Secret(1), 1, 1) == nil)

  local samples = {
    {}, { "" }, { "???" }, { string.rep("x", 400) }, { "Judgment\n\n20271" },
    { 12 }, { true },
  }
  local parseBad = 0
  for i = 1, #samples do
    local ok = pcall(Logic.ParseBlacklist, samples[i][1])
    if not ok then parseBad = parseBad + 1 end
  end
  check("blacklist parser survives malformed text", parseBad == 0)

  local events = {
    { nil, nil, nil, nil, nil },
    { "player", "WOUND", nil, 0, 0 },
    { "player", "NOPE", "WEIRD", -5, 99 },
    { "nobody", "HEAL", nil, 10, 2 },
    { Stub.Secret("player"), "WOUND", nil, 10, 1 },
    { "player", Stub.Secret("WOUND"), Stub.Secret("CRITICAL"), Stub.Secret(9), Stub.Secret(4) },
    { "target", "WOUND", "CRITICAL", 40, 4 },
  }
  local eventBad = 0
  for i = 1, #events do
    local e = events[i]
    local ok = pcall(Stub.Fire, "UNIT_COMBAT", e[1], e[2], e[3], e[4], e[5])
    if not ok then eventBad = eventBad + 1 end
  end
  check("combat events survive malformed payloads", eventBad == 0, "bad " .. eventBad)

  local textBad = 0
  local kinds = { "SPELL_AURA_START", "ENERGIZE", "FACTION", "HONOR_GAINED", "NOPE", "" }
  for i = 1, 40 do
    Stub.ctA = (i % 2 == 0) and Stub.Secret("x") or ("n" .. i)
    Stub.ctB = (i % 3 == 0) and Stub.Secret(3) or i
    local ok = pcall(Stub.Fire, "COMBAT_TEXT_UPDATE", kinds[(i % #kinds) + 1])
    if not ok then textBad = textBad + 1 end
  end
  check("combat text survives random kinds", textBad == 0, "bad " .. textBad)

  local lineBad = 0
  for i = 1, 30 do
    local ok = pcall(Stub.Fire, "COMBAT_LOG_MESSAGE", "unread", math.random(), math.random(), math.random(), i)
    if not ok then lineBad = lineBad + 1 end
  end
  check("log-line colours survive random input", lineBad == 0)
end
