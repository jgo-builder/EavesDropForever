-- Swing timer strip. PLAYER_SWING gives duration and hand. Values are not
-- treated as secret. Off by default. The strip is movable and lockable.
local _, ns = ...
local secret = ns.Secret

local win
local watching = false
local bars = {}
local state = {
  [0] = { label = "Main", start = nil, duration = nil },
  [1] = { label = "Off", start = nil, duration = nil },
  [2] = { label = "Shot", start = nil, duration = nil },
}
local ticker

local function theme()
  if ns.ThemeColors then return ns.ThemeColors("swing") end
  return { bg = { 0.07, 0.07, 0.08, 0.96 }, accent = { 0.78, 0.78, 0.8 }, text = { 0.92, 0.92, 0.93 } }
end

local function swingId(swingType)
  if secret(swingType) then return nil end
  if type(swingType) == "number" then return swingType end
  if Enum and Enum.PlayerSwingType then
    if swingType == Enum.PlayerSwingType.MainHand then return 0 end
    if swingType == Enum.PlayerSwingType.OffHand then return 1 end
    if swingType == Enum.PlayerSwingType.Ranged then return 2 end
  end
  return nil
end

local function ensure()
  if win then return win end
  win = CreateFrame("Frame", "EavesDropForeverSwing", UIParent, "BackdropTemplate")
  win:SetSize(180, 54)
  win:SetPoint("CENTER", 0, -160)
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", function(self)
    if not ns.On("swingLocked") then self:StartMoving() end
  end)
  win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint()
    if ns.db then ns.db.swingPos = { point, rel, x, y } end
  end)
  if ns.BindFrame then
    ns.BindFrame(win, {
      id = "swing",
      locked = function() return ns.On("swingLocked") or ns.Profile().locked end,
    })
  end
  win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
  win:Hide()
  for i, id in ipairs({ 0, 1, 2 }) do
    local bar = CreateFrame("StatusBar", nil, win)
    bar:SetSize(168, 14)
    bar:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 16)
    if ns.TrackBar then ns.TrackBar(bar) else bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8") end
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar.label = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.label:SetPoint("LEFT", 4, 0)
    bar.label:SetText(state[id].label)
    bars[id] = bar
  end
  return win
end

local function paint()
  if not win or not win:IsShown() then return end
  local t = theme()
  win:SetBackdropColor(t.bg[1], t.bg[2], t.bg[3], 0.92)
  win:SetBackdropBorderColor(t.accent[1], t.accent[2], t.accent[3], 0.8)
  local now = GetTime()
  local shown = 0
  for _, id in ipairs({ 0, 1, 2 }) do
    local bar = bars[id]
    local s = state[id]
    if s.start and s.duration and s.duration > 0 then
      local left = s.duration - (now - s.start)
      if left < 0 then left = 0 end
      local pct = 1 - (left / s.duration)
      bar:SetValue(pct)
      bar:Show()
      shown = shown + 1
      local r, g, b = t.accent[1], t.accent[2], t.accent[3]
      if ns.On("swingRangeTint") and s.outOfRange then r, g, b = 0.9, 0.25, 0.2 end
      bar:SetStatusBarColor(r, g, b, 0.9)
    else
      bar:Hide()
    end
  end
  win:SetHeight(math.max(22, 8 + shown * 16))
end

local function arm()
  if ticker or not (C_Timer and C_Timer.NewTicker) then return end
  ticker = C_Timer.NewTicker(0.05, paint)
end

local function disarm()
  if ticker then
    ticker:Cancel()
    ticker = nil
  end
end

local bus = CreateFrame("Frame")

local function setWatch(on)
  if on and not watching then
    pcall(bus.RegisterEvent, bus, "PLAYER_SWING")
    pcall(bus.RegisterEvent, bus, "PLAYER_SWING_RANGE_UPDATE")
    watching = true
  elseif (not on) and watching then
    pcall(bus.UnregisterEvent, bus, "PLAYER_SWING")
    pcall(bus.UnregisterEvent, bus, "PLAYER_SWING_RANGE_UPDATE")
    watching = false
  end
end

bus:SetScript("OnEvent", function(_, event, a, b)
  if not ns.On("swingTimer") then return end
  if event == "PLAYER_SWING" then
    local duration, swingType = a, b
    if secret(duration) then return end
    local id = swingId(swingType)
    local n = tonumber(duration)
    if not id or not n or n <= 0 then return end
    state[id].start = GetTime()
    state[id].duration = n
    ensure():Show()
    arm()
    paint()
  elseif event == "PLAYER_SWING_RANGE_UPDATE" then
    local id = swingId(a)
    if not id then return end
    if secret(b) then return end
    state[id].outOfRange = (b == false)
    paint()
  end
end)

function ns.SyncSwing()
  local on = ns.On("swingTimer")
  setWatch(on)
  if not on then
    disarm()
    if win then win:Hide() end
    return
  end
  local f = ensure()
  if ns.db and ns.db.swingPos then
    local pos = ns.db.swingPos
    f:ClearAllPoints()
    f:SetPoint(pos[1] or "CENTER", UIParent, pos[2] or "CENTER", pos[3] or 0, pos[4] or -160)
  end
  f:Show()
  arm()
  paint()
end

function ns.SwingWatching()
  return watching
end

function ns.SwingRefresh()
  paint()
end

function ns.SwingState()
  return state
end

function ns.SwingTest(duration, swingType)
  bus.scripts.OnEvent(bus, "PLAYER_SWING", duration or 2.4, swingType or 0)
end

ns.Listen("ED_LOGIN", ns.SyncSwing)
ns.Listen("ED_PROFILE", ns.SyncSwing)
