-- Offline benchmark for EavesDrop Forever. lua5.1 tests/bench.lua
-- Counts widget calls, approximate allocations, and time. Not a game client.
local here = arg[0]:match("^(.*)/") or "."
local Stub = dofile(here .. "/wow_stub.lua")

local counts = {}
local function bump(name)
  counts[name] = (counts[name] or 0) + 1
end

local function wrap(obj, name)
  local fn = obj[name]
  if type(fn) ~= "function" then return end
  obj[name] = function(self, ...)
    bump(name)
    return fn(self, ...)
  end
end

local METHODS = {
  "SetText", "SetFormattedText", "SetFont", "SetTextColor", "SetPoint",
  "ClearAllPoints", "SetHeight", "SetShown", "Show", "Hide", "SetAlpha",
  "SetTexture", "SetWidth", "SetSize",
}

Stub.Install()

local rawCreate = CreateFrame
CreateFrame = function(...)
  local f = rawCreate(...)
  for _, name in ipairs(METHODS) do wrap(f, name) end
  local rawTex, rawFont = f.CreateTexture, f.CreateFontString
  function f:CreateTexture(...)
    local r = rawTex(self, ...)
    for _, name in ipairs(METHODS) do wrap(r, name) end
    return r
  end
  function f:CreateFontString(...)
    local r = rawFont(self, ...)
    for _, name in ipairs(METHODS) do wrap(r, name) end
    return r
  end
  return f
end

local addonNS = {}
local files = {
  "Libs/LibStub.lua", "Libs/CallbackHandler-1.0.lua", "Libs/Broker.lua", "Libs/LibDBIcon-1.0.lua",
  "Logic.lua", "Credits.lua", "Core.lua", "Frames.lua", "Debug.lua", "Match.lua", "Display.lua",
  "Combat.lua", "Notices.lua", "Death.lua", "SCT.lua",
  "Records.lua", "Swing.lua", "Alerts.lua", "Farm.lua", "Upkeep.lua", "Sounds.lua", "Share.lua", "Extras.lua",
  "LogLines.lua", "Crowd.lua", "Tracker.lua",
  "Options.lua", "Menu.lua",
  "Launcher.lua",
}
for _, file in ipairs(files) do
  assert(loadfile(here .. "/../EavesDropForever/" .. file))("EavesDropForever", addonNS)
end

EavesDropForeverDB = nil
Stub.Fire("ADDON_LOADED", "EavesDropForever")
Stub.Fire("PLAYER_LOGIN")

local function resetCounts()
  counts = {}
end

local function snapshot(label, elapsed, beforeKB)
  local after = collectgarbage("count")
  local calls = 0
  for _, n in pairs(counts) do calls = calls + n end
  print(string.format(
    "%s  time=%.4fs  gc_kb=%.1f  widget_calls=%d  SetText=%d  SetPoint=%d  SetFont=%d  ClearAllPoints=%d  SetShown=%d",
    label, elapsed, after - beforeKB, calls,
    counts.SetText or 0, counts.SetPoint or 0, counts.SetFont or 0,
    counts.ClearAllPoints or 0, counts.SetShown or 0))
end

local N = 2000

-- Plain amounts, the 1.0 open-world case the stub models.
collectgarbage("collect")
resetCounts()
local before = collectgarbage("count")
local t0 = os.clock()
for i = 1, N do
  Stub.now = Stub.now + 0.05
  if i % 2 == 0 then
    Stub.Fire("UNIT_COMBAT", "player", "WOUND", i % 7 == 0 and "CRITICAL" or nil, 40 + (i % 50), 4)
  else
    Stub.Fire("UNIT_COMBAT", "target", "WOUND", nil, 80 + (i % 30), 4)
  end
end
snapshot("plain_hits_" .. N, os.clock() - t0, before)

-- Secret amounts, the Forever launch case.
collectgarbage("collect")
resetCounts()
before = collectgarbage("count")
t0 = os.clock()
for i = 1, N do
  Stub.now = Stub.now + 0.05
  Stub.Fire("UNIT_COMBAT", "player", "WOUND", nil, Stub.Secret(50), 1)
end
snapshot("secret_hits_" .. N, os.clock() - t0, before)

-- Matcher lookups.
collectgarbage("collect")
resetCounts()
before = collectgarbage("count")
t0 = os.clock()
for i = 1, N do
  addonNS.MatchCast(133)
  addonNS.MatchHit({ side = "right", key = 4, kind = "direct", hitTime = GetTime(), amount = 40 })
end
snapshot("match_" .. N, os.clock() - t0, before)

-- Redraw only.
collectgarbage("collect")
resetCounts()
before = collectgarbage("count")
t0 = os.clock()
for _ = 1, 200 do addonNS.redraw() end
snapshot("redraw_200", os.clock() - t0, before)

local hist = addonNS.History()
print(string.format("history_len=%d  history_cap_profile=%s", addonNS.HistoryLen and addonNS.HistoryLen() or #hist, tostring(addonNS.Profile().historyCap)))

-- SavedVariables size estimate: serialize the migrated db.
local function sizeOf(v, seen)
  seen = seen or {}
  local t = type(v)
  if t == "string" then return #v + 2 end
  if t == "number" or t == "boolean" then return #tostring(v) end
  if t ~= "table" or seen[v] then return 0 end
  seen[v] = true
  local n = 2
  for k, val in pairs(v) do n = n + sizeOf(k, seen) + sizeOf(val, seen) + 2 end
  return n
end
print(string.format("savedvariables_bytes_est=%d", sizeOf(EavesDropForeverDB)))
print("version=" .. tostring(addonNS.VERSION))
