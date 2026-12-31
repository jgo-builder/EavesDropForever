-- Combat-log sentences for hover, unsure-hit marks, and dispel/break notices.
-- COMBAT_LOG_MESSAGE text is stored and handed to the tooltip. It is never
-- read, compared, searched, split, or used as a key.
local _, ns = ...
local Logic = ns.Logic
local secret = ns.Secret

local KEEP = 4
local lines = {}
local watching = false
local bus = CreateFrame("Frame")

local function prune()
  local now = GetTime()
  local keep = {}
  for i = 1, #lines do
    if now - lines[i].time <= KEEP then keep[#keep + 1] = lines[i] end
  end
  lines = keep
end

function ns.KeepLogLine(msg, r, g, b, order)
  local oldest = Enum and Enum.CombatLogMessageOrder and Enum.CombatLogMessageOrder.Oldest
  if oldest ~= nil and not secret(order) and order == oldest then return end
  local kind = Logic.KindOfColor(r, g, b)
  if kind == "auraChat" or kind == "castChat" then return end
  prune()
  lines[#lines + 1] = {
    msg = msg, r = r, g = g, b = b, time = GetTime(), kind = kind, used = false,
  }
end

local frameHits = {}
local frameAt = nil
local lastOtherHit = 0

function ns.NoteOtherHit()
  lastOtherHit = GetTime()
end

local function shareKind(entry)
  if entry.key == "heal" then return "heal" end
  if entry.kind == "tick" then return "tick" end
  if entry.kind == "shot" then return "shot" end
  if entry.kind == "swing" or entry.miss then return "swing" end
  if not entry.kind and (entry.key == 1 or entry.key == nil) then return "swing" end
  if entry.kind == "direct" then return "direct" end
  return "direct"
end

local assignBucket, groupHits, collectLines

function ns.FlushLogFrame()
  local hits = frameHits
  frameHits = {}
  frameAt = nil
  if #hits == 0 then return end
  prune()
  local now = GetTime()
  local frameStamp = now
  if hits[1] then frameStamp = hits[1].hitTime or hits[1].time or now end
  local kinds = groupHits(hits)
  collectLines(kinds, frameStamp, now)
  if kinds.swing then
    table.sort(kinds.swing.lines, function(a, b) return (a.time or 0) < (b.time or 0) end)
  end
  local grouped = IsInGroup and IsInGroup()
  for kind, bucket in pairs(kinds) do
    assignBucket(kind, bucket, grouped)
  end
end

groupHits = function(hits)
  local kinds = {}
  for i = 1, #hits do
    local kind = shareKind(hits[i])
    kinds[kind] = kinds[kind] or { incoming = {}, outgoing = {}, lines = {} }
    if hits[i].side == "left" then
      kinds[kind].incoming[#kinds[kind].incoming + 1] = hits[i]
    elseif hits[i].side == "right" then
      kinds[kind].outgoing[#kinds[kind].outgoing + 1] = hits[i]
    end
  end
  return kinds
end

collectLines = function(kinds, frameStamp, now)
  for i = 1, #lines do
    local line = lines[i]
    local sameFrame = line.time == frameStamp or line.time == now
    local earlySwing = line.kind == "swing" and line.time and now and (now - line.time) > 0 and (now - line.time) <= 0.15
    if not line.used and (sameFrame or earlySwing) then
      local kind = line.kind
      if kind == "hot" then kind = "heal" end
      if kind and kinds[kind] then
        kinds[kind].lines[#kinds[kind].lines + 1] = line
      elseif kind == "swing" then
        kinds.swing = kinds.swing or { incoming = {}, outgoing = {}, lines = {} }
        kinds.swing.lines[#kinds.swing.lines + 1] = line
      end
    end
  end
end

local takeLine, markUnsure

takeLine = function(entry, line)
  if not (line and not line.used) then return end
  line.used = true
  entry.logMsg = line.msg
  entry.logR, entry.logG, entry.logB = line.r, line.g, line.b
end

assignBucket = function(kind, bucket, grouped)
  local need = #bucket.incoming + #bucket.outgoing
  local have = #bucket.lines
  local short = have > 0 and have < need
  if have < need then
    for i = 1, #bucket.incoming do bucket.incoming[i].logMsg = nil end
  else
    for i = 1, #bucket.incoming do takeLine(bucket.incoming[i], bucket.lines[i]) end
  end
  local usedForIncoming = 0
  if have >= need then usedForIncoming = #bucket.incoming end
  for i = 1, #bucket.outgoing do
    local entry = bucket.outgoing[i]
    local line = bucket.lines[usedForIncoming + i]
    if have >= need or not short then takeLine(entry, line) end
    markUnsure(entry, kind, short, grouped)
  end
end

markUnsure = function(entry, kind, short, grouped)
  if ns.On("markUnsure") and short and not entry.logMsg then
    entry.unsure = true
    entry.unsureWhy = "Unsure: a hit on you landed in the same moment and the combat-log lines could not be shared out."
  end
  if ns.On("markUnsure") and grouped and kind == "swing" and not entry.logMsg
      and GetTime() - lastOtherHit < 1.5 then
    entry.unsure = true
    entry.guessed = true
    entry.unsureWhy = "Guessed: other players were hitting this enemy too, so this swing was told apart from theirs only by timing."
  end
end

function ns.AttachLogLine(entry)
  if not entry then return end
  local now = GetTime()
  if frameAt and now ~= frameAt then ns.FlushLogFrame() end
  frameAt = now
  frameHits[#frameHits + 1] = entry
  if C_Timer and C_Timer.After then
    C_Timer.After(0, function()
      if frameAt == now then ns.FlushLogFrame() end
    end)
  else
    ns.FlushLogFrame()
  end
end

function ns.HoverWhoOn()
  if ns.db and ns.db.hoverWho ~= nil then return ns.db.hoverWho and true or false end
  return ns.On("hoverWho")
end

function ns.SetHoverWho(on)
  if ns.db then ns.db.hoverWho = on and true or false end
  ns.Profile().hoverWho = on and true or false
  if on then
    ns.Print("reload after logout so the combat log can list hits done to you.")
    ns.Print("Or right-click the Combat Log tab, Settings, My actions, tick Me under Done To.")
  else
    ns.Print("combat-log Done To settings will be restored at logout.")
  end
  ns.Fire("ED_PROFILE")
end

local function noticeFromLine(kind, word)
  prune()
  local now = GetTime()
  for i = #lines, 1, -1 do
    local line = lines[i]
    if not line.used and line.kind == kind and now - line.time <= 0.4 then
      line.used = true
      ns.Push({
        side = "mid", word = word, name = word, kind = kind,
        logMsg = line.msg, logR = line.r, logG = line.g, logB = line.b,
        r = 0.4, g = 0.9, b = 0.9,
      })
      return true
    end
  end
  return false
end

function ns.OnDispelLine(kind)
  if kind == "dispel" or kind == "steal" or kind == "dispelFail" then
    if not ns.On("dispelNotices") then return end
    if not ns.On("colors") then return end
    if ns.RecentSelfChange and ns.RecentSelfChange() then return end
    local word = "Cleansed"
    if kind == "steal" then word = "Stolen"
    elseif kind == "dispelFail" then word = "Dispel failed"
    elseif kind == "dispel" then word = "Purged" end
    noticeFromLine(kind, word)
  elseif kind == "brokeCC" then
    if not ns.On("breakCC") then return end
    if not ns.On("colors") then return end
    if ns.RecentSelfChange and ns.RecentSelfChange() then return end
    noticeFromLine(kind, "Broke crowd control")
  end
end

local function setWatch(on)
  if on and not watching then
    pcall(bus.RegisterEvent, bus, "COMBAT_LOG_MESSAGE")
    watching = true
    ns.KeepLogLines()
  elseif (not on) and watching then
    pcall(bus.UnregisterEvent, bus, "COMBAT_LOG_MESSAGE")
    watching = false
  end
end

bus:SetScript("OnEvent", function(_, event, msg, r, g, b, order)
  if event ~= "COMBAT_LOG_MESSAGE" then return end
  if not (ns.HoverWhoOn() or ns.On("dispelNotices") or ns.On("breakCC") or ns.On("markUnsure")) then
    return
  end
  ns.KeepLogLine(msg, r, g, b, order)
  local kind = Logic.KindOfColor(r, g, b)
  if kind then ns.OnDispelLine(kind) end
end)

function ns.SyncLogLines()
  local on = ns.HoverWhoOn() or ns.On("dispelNotices") or ns.On("breakCC") or ns.On("markUnsure")
  setWatch(on)
end

function ns.LogLinesWatching()
  return watching
end

function ns.LogLineCount()
  prune()
  return #lines
end

ns.Listen("ED_LOGIN", function()
  if ns.db and ns.db.hoverWho == nil and ns.Profile() then
    ns.db.hoverWho = ns.Profile().hoverWho and true or false
  end
  ns.SyncLogLines()
end)
ns.Listen("ED_PROFILE", function()
  if ns.db and ns.Profile() then ns.db.hoverWho = ns.Profile().hoverWho and true or false end
  ns.SyncLogLines()
end)
