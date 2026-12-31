-- Review fixes for 1.7.0.
return function(check, Stub, here, addonNS)
  local Logic = addonNS.Logic

  local moved = Logic.MoveDivider({ incoming = 0.34, outgoing = 0.33, events = 0.33 },
    { "incoming", "outgoing", "events" }, 1, 0.25, 0.12)
  check("divider 1 lands on 25 percent", math.abs(moved.incoming - 0.25) < 0.001, tostring(moved.incoming))
  moved = Logic.MoveDivider(moved, { "incoming", "outgoing", "events" }, 1, 0.50, 0.12)
  check("divider 1 lands on 50 percent", math.abs(moved.incoming - 0.50) < 0.001, tostring(moved.incoming))
  moved = Logic.MoveDivider(moved, { "incoming", "outgoing", "events" }, 1, 0.70, 0.12)
  check("divider 1 lands on 70 percent", math.abs(moved.incoming - 0.70) < 0.001, tostring(moved.incoming))
  local second = Logic.MoveDivider({ incoming = 0.30, outgoing = 0.35, events = 0.35 },
    { "incoming", "outgoing", "events" }, 2, 0.62, 0.12)
  check("divider 2 lands on 62 percent", math.abs((second.incoming + second.outgoing) - 0.62) < 0.001,
    tostring(second.incoming + second.outgoing))
  local two = Logic.MoveDivider({ incoming = 0.5, outgoing = 0.5 }, { "incoming", "outgoing" }, 1, 0.30, 0.12)
  check("two column divider lands on 30 percent", math.abs(two.incoming - 0.30) < 0.001, tostring(two.incoming))
  local clamped = Logic.MoveDivider({ incoming = 0.5, outgoing = 0.5 }, { "incoming", "outgoing" }, 1, 0.02, 0.12)
  check("divider clamps to the minimum column", math.abs(clamped.incoming - 0.12) < 0.001, tostring(clamped.incoming))
  local rel = Logic.CursorRel(200, 2, 10, 400, 4)
  check("cursor math uses scale, left, and padding", math.abs(rel - ((100 - 10 - 4) / 392)) < 0.001, tostring(rel))

  addonNS.SetFeedLayout("three")
  addonNS.Profile().locked = false
  addonNS.frame:SetSize(400, 300)
  addonNS.DragDivider(1, 100)
  local w = addonNS.Profile().columnWidths
  local order = addonNS.Profile().columnOrder or { "incoming", "outgoing", "events" }
  local expect = Logic.CursorRel(100, 1, addonNS.frame:GetLeft() or 0, 400, 4)
  check("live divider 1 follows the cursor", math.abs(w[order[1]] - expect) < 0.02, tostring(w[order[1]]))
  addonNS.SetFeedLayout("columns")
  addonNS.frame:SetSize(400, 300)
  addonNS.DragDivider(1, 120)
  expect = Logic.CursorRel(120, 1, addonNS.frame:GetLeft() or 0, 400, 4)
  check("live two-column divider follows the cursor",
    math.abs(addonNS.Profile().columnWidths.incoming - expect) < 0.02,
    tostring(addonNS.Profile().columnWidths.incoming))

  addonNS.OpenHistory()
  local hist = _G.EavesDropForeverHistory
  check("history window exists", hist ~= nil)
  if hist then
    hist:ClearAllPoints()
    hist:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 12, -12)
  end
  addonNS.frame:ClearAllPoints()
  addonNS.frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 8, -8)
  addonNS.ResetFramePositions()
  local point = addonNS.frame:GetPoint()
  check("reset returns the feed", point == "CENTER")
  if hist then
    local hp = hist:GetPoint()
    check("reset returns history", hp ~= "TOPLEFT", tostring(hp))
  end

  addonNS.Profile().procTracker = true
  addonNS.Fire("ED_PROFILE")
  if addonNS.TrackerFrame then addonNS.TrackerFrame() end
  local tracker = _G.EavesDropForeverTracker
  if tracker and tracker.grip and tracker.grip.scripts and tracker.grip.scripts.OnMouseDown then
    tracker.sizing = false
    Stub.combatLock = true
    local old = InCombatLockdown
    InCombatLockdown = function() return true end
    tracker.grip.scripts.OnMouseDown(tracker.grip)
    check("tracker grip stays put in combat", tracker.sizing ~= true)
    InCombatLockdown = old
    Stub.combatLock = false
  else
    check("tracker grip stays put in combat", false, "no grip")
  end

  addonNS.Profile().rows = 8
  addonNS.Profile().frames = addonNS.Profile().frames or {}
  addonNS.Profile().frames.feed = { w = 280, h = 400 }
  addonNS.Fire("ED_PROFILE")
  local short = addonNS.frame:GetHeight()
  addonNS.Profile().rows = 16
  addonNS.Fire("ED_PROFILE")
  check("rows option still changes feed height after a resize", addonNS.frame:GetHeight() > short,
    tostring(short) .. " -> " .. tostring(addonNS.frame:GetHeight()))

  addonNS.SetFeedLayout("list")
  addonNS.redraw()
  local labels = addonNS.FeedLabels and addonNS.FeedLabels() or {}
  check("list shows Incoming", labels.incoming == "Incoming")
  check("list shows Outgoing", labels.outgoing == "Outgoing")
  addonNS.SetFeedLayout("columns")
  addonNS.ClearHistory()
  addonNS.Push({ side = "mid", word = "+++Combat+++" })
  addonNS.redraw()
  labels = addonNS.FeedLabels()
  check("two column Incoming is placed", labels.incomingPoint == "TOPLEFT", tostring(labels.incomingPoint))
  check("two column Outgoing is placed", labels.outgoingPoint == "TOPLEFT", tostring(labels.outgoingPoint))
  check("middle notice stays off the column labels", labels.midPoint == "BOTTOM", tostring(labels.midPoint))
  addonNS.SetFeedLayout("three")
  addonNS.Profile().columnOrder = { "events", "outgoing", "incoming" }
  addonNS.redraw()
  labels = addonNS.FeedLabels()
  check("reordered Incoming follows its column", labels.incomingX ~= nil and labels.outgoingX ~= nil
    and labels.incomingX > labels.outgoingX, tostring(labels.incomingX) .. "/" .. tostring(labels.outgoingX))
  addonNS.Profile().columnOrder = { "incoming", "outgoing", "events" }

  check("incoming hit default column", Logic.DefaultColumn("incomingHit") == "incoming")
  check("outgoing hit default column", Logic.DefaultColumn("outgoingHit") == "outgoing")
  check("xp default column", Logic.DefaultColumn("xp") == "events")
  check("routing uses the real default", Logic.ColumnFor({ side = "left", key = 4 }, Logic.DefaultProfile()) == "incoming")

  addonNS.Profile().borderStyle = "soft"
  addonNS.Fire("ED_PROFILE")
  check("soft border is thicker than a line", (addonNS.BorderSize and addonNS.BorderSize() or 0) == 2,
    tostring(addonNS.BorderSize and addonNS.BorderSize()))
  addonNS.Profile().borderStyle = "line"
  addonNS.Profile().barTexture = "shaded"
  addonNS.Fire("ED_PROFILE")
  check("shaded bars use the shaded texture", addonNS.BarTexturePath and addonNS.BarTexturePath():find("StatusBar", 1, true) ~= nil)
  addonNS.Profile().barTexture = "flat"
  addonNS.Profile().frameStyle = { feed = { theme = "frost", alpha = 0.8, scale = 1.2 } }
  addonNS.Fire("ED_PROFILE")
  check("per-frame feed scale applies", math.abs((addonNS.frame.scale or 1) - 1.2) < 0.001, tostring(addonNS.frame.scale))

  addonNS.SetFeedLayout("three")
  addonNS.SetScrollMode("independent")
  addonNS.Profile().columnOrder = { "events", "incoming", "outgoing" }
  addonNS.ClearHistory()
  for i = 1, 8 do addonNS.Push({ side = "mid", word = "XP", colorKey = "xp" }) end
  addonNS.DragDivider(1, 80)
  -- scroll the events column, which is now first
  local wheel = addonNS.frame.scripts.OnMouseWheel
  local oldCursor = GetCursorPosition
  GetCursorPosition = function() return 20, 40 end
  wheel(addonNS.frame, -1)
  GetCursorPosition = oldCursor
  local note = addonNS.NewerNote and addonNS.NewerNote(1)
  check("newer note follows the reordered column", note ~= nil and note:find("newer", 1, true) ~= nil, tostring(note))
  addonNS.SetFeedLayout("list")
  addonNS.SetScrollMode("linked")
  addonNS.Profile().columnOrder = { "incoming", "outgoing", "events" }
  addonNS.Profile().frameStyle = {}
end
