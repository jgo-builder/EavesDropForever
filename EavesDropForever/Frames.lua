-- Shared drag, resize, lock, and saved size for movable windows.
-- StartMoving and StartSizing are skipped in combat so a drag cannot taint.
local _, ns = ...
local Logic = ns.Logic

local bound = {}

local function inLockdown()
  if not InCombatLockdown then return false end
  local ok, v = pcall(InCombatLockdown)
  return ok and v and true or false
end

local function profile()
  return ns.Profile and ns.Profile() or nil
end

local function store()
  local p = profile()
  if not p then return nil end
  p.frames = p.frames or {}
  return p.frames
end

local function boundsOf(spec)
  local named = spec.id and Logic.FRAME_BOUNDS[spec.id]
  return {
    minW = spec.minW or (named and named.minW) or 120,
    minH = spec.minH or (named and named.minH) or 40,
    maxW = spec.maxW or (named and named.maxW) or 800,
    maxH = spec.maxH or (named and named.maxH) or 640,
  }
end

local function lockedOf(spec)
  if spec.locked then return spec.locked() and true or false end
  local p = profile()
  return p and p.locked and true or false
end

local function saveFrame(frame, spec)
  local bag = store()
  if not bag or not spec.id then return end
  local point, _, rel, x, y = frame:GetPoint()
  bag[spec.id] = {
    point = point, rel = rel, x = x, y = y,
    w = frame:GetWidth(), h = frame:GetHeight(),
  }
  if spec.id == "feed" and ns.db then
    ns.db.pos = { point, rel, x, y }
    local p = profile()
    if p then
      p.width = frame:GetWidth()
      p.feedHeight = frame:GetHeight()
    end
  elseif spec.id == "tracker" and ns.db then
    ns.db.trackerSize = { frame:GetWidth(), frame:GetHeight() }
  end
end

local function restoreFrame(frame, spec)
  local bag = store()
  local saved = bag and spec.id and bag[spec.id]
  if not saved then return end
  if saved.w and saved.h and spec.id ~= "feed" then
    local w, h = Logic.ClampSize(saved.w, saved.h, boundsOf(spec))
    frame:SetSize(w, h)
  elseif saved.w and spec.id == "feed" then
    frame:SetWidth(Logic.Clamp(saved.w, boundsOf(spec).minW, boundsOf(spec).maxW))
  end
  if saved.point and not inLockdown() then
    frame:ClearAllPoints()
    frame:SetPoint(saved.point, UIParent, saved.rel or saved.point, saved.x or 0, saved.y or 0)
  end
end

local function paintGrip(frame, spec)
  local grip = frame._edGrip
  if not grip then return end
  local hide = lockedOf(spec)
  grip:SetShown(not hide)
  frame:SetMovable(not hide)
  if frame.SetResizable then frame:SetResizable(not hide) end
end

function ns.BindFrame(frame, spec)
  if not frame or type(spec) ~= "table" then return frame end
  spec = spec or {}
  frame._edSpec = spec
  bound[#bound + 1] = frame
  local b = boundsOf(spec)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  if frame.SetResizable then frame:SetResizable(true) end
  if frame.SetMinResize then frame:SetMinResize(b.minW, b.minH) end
  if frame.SetMaxResize then frame:SetMaxResize(b.maxW, b.maxH) end
  if frame.SetResizeBounds then frame:SetResizeBounds(b.minW, b.minH, b.maxW, b.maxH) end
  frame:SetClampedToScreen(true)

  frame:SetScript("OnDragStart", function(self)
    if lockedOf(spec) or inLockdown() then return end
    local point, _, rel, x, y = self:GetPoint()
    self._edMoving = true
    self._edMoveBefore = { point = point, rel = rel, x = x, y = y }
    self:StartMoving()
  end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if inLockdown() or not self._edMoving then
      local before = self._edMoveBefore
      self._edMoving = nil
      self._edMoveBefore = nil
      if before and before.point and not inLockdown() then
        self:ClearAllPoints()
        self:SetPoint(before.point, UIParent, before.rel or before.point, before.x or 0, before.y or 0)
      end
      return
    end
    self._edMoving = nil
    self._edMoveBefore = nil
    saveFrame(self, spec)
  end)

  if not frame._edGrip then
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(12, 12)
    grip:SetPoint("BOTTOMRIGHT", -1, 1)
    grip:SetFrameLevel((frame.GetFrameLevel and frame:GetFrameLevel() or 1) + 5)
    local tex = grip:CreateTexture(nil, "OVERLAY")
    tex:SetAllPoints()
    tex:SetColorTexture(0.85, 0.85, 0.88, 0.7)
    grip.tex = tex
    grip:SetScript("OnEnter", function(self)
      self.tex:SetColorTexture(1, 1, 1, 0.95)
      if GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Drag to resize")
        GameTooltip:Show()
      end
    end)
    grip:SetScript("OnLeave", function(self)
      self.tex:SetColorTexture(0.85, 0.85, 0.88, 0.7)
      if GameTooltip then GameTooltip:Hide() end
    end)
    grip:SetScript("OnMouseDown", function()
      if lockedOf(spec) or inLockdown() then return end
      frame._edSizing = true
      frame._edSizeBefore = { w = frame:GetWidth(), h = frame:GetHeight() }
      frame:StartSizing("BOTTOMRIGHT")
    end)
    grip:SetScript("OnMouseUp", function()
      frame:StopMovingOrSizing()
      if inLockdown() then
        local before = frame._edSizeBefore
        frame._edSizing = nil
        frame._edSizeBefore = nil
        if before then frame:SetSize(before.w, before.h) end
        return
      end
      frame._edSizing = nil
      frame._edSizeBefore = nil
      local w, h = Logic.ClampSize(frame:GetWidth(), frame:GetHeight(), boundsOf(spec))
      frame:SetSize(w, h)
      saveFrame(frame, spec)
      if spec.onResize then spec.onResize(w, h) end
    end)
    frame._edGrip = grip
  end

  frame:SetScript("OnSizeChanged", function(_, w, h)
    if spec.onResize then spec.onResize(w, h) end
  end)

  local point, _, rel, x, y = frame:GetPoint()
  spec.home = spec.home or { point = point, rel = rel, x = x, y = y, w = frame:GetWidth(), h = frame:GetHeight() }
  restoreFrame(frame, spec)
  paintGrip(frame, spec)
  ns.SkinPanel(frame)
  ns.ApplyFrameLook(frame, spec.id)
  return frame
end

local bars = {}

function ns.BarTexturePath()
  local p = profile()
  if p and p.barTexture == "shaded" then return "Interface\\TargetingFrame\\UI-StatusBar" end
  return "Interface\\Buttons\\WHITE8X8"
end

function ns.PaintBar(bar)
  if bar and bar.SetStatusBarTexture then bar:SetStatusBarTexture(ns.BarTexturePath()) end
end

function ns.TrackBar(bar)
  if not bar then return bar end
  if not bar._edTracked then
    bar._edTracked = true
    bars[#bars + 1] = bar
  end
  ns.PaintBar(bar)
  return bar
end

function ns.TrackedBars()
  return bars
end

function ns.ApplyBarTexture()
  for i = 1, #bars do ns.PaintBar(bars[i]) end
end

function ns.ApplyFrameLook(frame, id)
  local p = profile()
  if not frame or not p then return end
  local style = p.frameStyle and id and p.frameStyle[id] or {}
  frame:SetScale(style.scale or 1)
  frame:SetAlpha(style.alpha or 1)
  if frame.SetBackdropColor then
    local theme = Logic.Theme(style.theme or p.theme or "graphite")
    frame:SetBackdropColor(theme.bg[1], theme.bg[2], theme.bg[3], style.alpha or theme.bg[4] or 0.94)
    frame:SetBackdropBorderColor(theme.accent[1], theme.accent[2], theme.accent[3], 0.8)
  end
end

function ns.SkinPanel(frame)
  if not frame or not frame.SetBackdrop then return end
  frame:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 1,
  })
end

function ns.RefreshFrames()
  for i = 1, #bound do
    local frame = bound[i]
    local spec = frame._edSpec
    if spec then
      restoreFrame(frame, spec)
      paintGrip(frame, spec)
      ns.ApplyFrameLook(frame, spec.id)
    end
  end
  ns.ApplyBarTexture()
end

function ns.UnlockAllFrames()
  local p = profile()
  if not p then return end
  p.locked = false
  p.periodLocked = false
  p.swingLocked = false
  p.procTrackerLocked = false
  ns.Fire("ED_PROFILE")
  ns.RefreshFrames()
end

function ns.ResetFramePositions()
  local p = profile()
  if not p then return end
  p.frames = {}
  if ns.db then
    ns.db.pos = nil
    ns.db.swingPos = nil
    ns.db.trackerPos = nil
    ns.db.trackerSize = nil
  end
  p.periodPos = nil
  if inLockdown() then
    ns.Fire("ED_PROFILE")
    return
  end
  for i = 1, #bound do
    local frame = bound[i]
    local home = frame._edSpec and frame._edSpec.home
    if home and home.point then
      frame:ClearAllPoints()
      frame:SetPoint(home.point, UIParent, home.rel or home.point, home.x or 0, home.y or 0)
      if home.w and home.h and frame._edSpec.id ~= "feed" then frame:SetSize(home.w, home.h) end
    end
  end
  if ns.frame then
    ns.frame:ClearAllPoints()
    ns.frame:SetPoint("CENTER", 300, 0)
  end
  ns.Fire("ED_PROFILE")
end

function ns.CancelFrameGestures()
  for i = 1, #bound do
    local frame = bound[i]
    if frame.StopMovingOrSizing then frame:StopMovingOrSizing() end
    if frame._edSizing then
      local before = frame._edSizeBefore
      frame._edSizing = nil
      frame._edSizeBefore = nil
      if before and before.w and before.h then frame:SetSize(before.w, before.h) end
    end
    if frame._edMoving then
      local before = frame._edMoveBefore
      frame._edMoving = nil
      frame._edMoveBefore = nil
      if before and before.point then
        frame:ClearAllPoints()
        frame:SetPoint(before.point, UIParent, before.rel or before.point, before.x or 0, before.y or 0)
      end
    end
  end
end

function ns.FrameLocked(id)
  local p = profile()
  if not p then return false end
  if id == "period" then return p.periodLocked and true or false end
  if id == "swing" then return p.swingLocked and true or false end
  if id == "tracker" then return p.procTrackerLocked and true or false end
  return p.locked and true or false
end

ns.Listen("ED_PROFILE", function()
  ns.RefreshFrames()
end)
