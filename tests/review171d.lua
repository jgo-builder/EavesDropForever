-- 1.7.1 review round 3: a feed move interrupted by combat returns to the start.
local function savedPos(addonNS)
  local pos = addonNS.db and addonNS.db.pos
  if type(pos) ~= "table" then return nil end
  return { point = pos[1], rel = pos[2], x = pos[3], y = pos[4] }
end

return function(check, Stub, here, addonNS)
  local frame = addonNS.frame
  addonNS.Profile().locked = false
  addonNS.SetFeedLayout("list")
  addonNS.Refresh()

  frame:ClearAllPoints()
  frame:SetPoint("CENTER", UIParent, "CENTER", 30, 40)
  if frame.scripts and frame.scripts.OnDragStart then frame.scripts.OnDragStart(frame) end
  if frame.scripts and frame.scripts.OnDragStop then frame.scripts.OnDragStop(frame) end
  local startPoint, _, startRel, startX, startY = frame:GetPoint()
  local startW = frame:GetWidth()
  local start = frame.scripts and frame.scripts.OnDragStart
  local stop = frame.scripts and frame.scripts.OnDragStop
  check("feed can start a move", start ~= nil and stop ~= nil)
  if start then start(frame) end
  frame:ClearAllPoints()
  frame:SetPoint("CENTER", UIParent, "CENTER", 150, 160)
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  local _, _, _, midX, midY = frame:GetPoint()
  check("combat restores the feed move", midX == startX and midY == startY,
    tostring(midX) .. "," .. tostring(midY))
  check("combat stops the feed move", not frame.moving)
  if stop then stop(frame) end
  local saved = savedPos(addonNS)
  check("releasing the feed in combat does not save the interrupted spot",
    saved and saved.x == startX and saved.y == startY,
    tostring(saved and saved.x) .. "," .. tostring(saved and saved.y))
  local _, _, _, endX, endY = frame:GetPoint()
  check("the feed stays at the starting spot after the interrupted move",
    endX == startX and endY == startY, tostring(endX) .. "," .. tostring(endY))
  Stub.combatLock = false
  Stub.Fire("PLAYER_REGEN_ENABLED")

  frame:ClearAllPoints()
  frame:SetPoint("CENTER", UIParent, "CENTER", 30, 40)
  if start then start(frame) end
  frame:ClearAllPoints()
  frame:SetPoint("CENTER", UIParent, "CENTER", 80, 90)
  if stop then stop(frame) end
  local moved = savedPos(addonNS)
  check("a normal feed move saves the new position",
    moved and moved.x == 80 and moved.y == 90,
    tostring(moved and moved.x) .. "," .. tostring(moved and moved.y))
  check("a normal feed move leaves the width alone", frame:GetWidth() == startW,
    tostring(frame:GetWidth()))
  check("a normal feed move keeps the saved point",
    moved and moved.point == startPoint and moved.rel == startRel,
    tostring(moved and moved.point))

  local tab = nil
  for i = 1, #(Stub.frames or {}) do
    local f = Stub.frames[i]
    if f.scripts and f.scripts.OnDragStart == start and f ~= frame then tab = f break end
  end
  frame:ClearAllPoints()
  frame:SetPoint("CENTER", UIParent, "CENTER", 30, 40)
  if tab and tab.scripts.OnDragStart then tab.scripts.OnDragStart(tab) end
  frame:ClearAllPoints()
  frame:SetPoint("CENTER", UIParent, "CENTER", 150, 160)
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  if tab and tab.scripts.OnDragStop then tab.scripts.OnDragStop(tab) end
  local _, _, _, tabX, tabY = frame:GetPoint()
  check("a title-tab move interrupted by combat returns to the start",
    tabX == 30 and tabY == 40, tostring(tabX) .. "," .. tostring(tabY))
  Stub.combatLock = false

  addonNS.Refresh()
end
