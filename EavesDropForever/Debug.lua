-- Optional debug log. Off by default. Secret values are never stored.
local _, ns = ...
local Logic = ns.Logic

local CAP = 200
local buf, head, count = {}, 0, 0
local win

local function secret(v)
  return Logic.IsSecret(v)
end

local function plain(v)
  if v == nil then return "" end
  if secret(v) then return "[secret]" end
  local t = type(v)
  if t == "string" or t == "number" or t == "boolean" then return tostring(v) end
  return "[" .. t .. "]"
end

function ns.DebugOn()
  return ns.On and ns.On("debugLog")
end

function ns.Debug(kind, msg)
  if not ns.DebugOn() then return end
  kind = plain(kind)
  msg = plain(msg)
  local line = (ns.NowStamp and ns.NowStamp() or "") .. "  " .. kind .. "  " .. msg
  head = head + 1
  if head > CAP then head = 1 end
  if count < CAP then count = count + 1 end
  buf[head] = line
end

function ns.DebugClear()
  buf, head, count = {}, 0, 0
  if win and win.box then win.box:SetText("") end
end

function ns.DebugText()
  local lines = {}
  for i = 1, count do
    local idx = head - count + i
    if idx < 1 then idx = idx + CAP end
    lines[#lines + 1] = buf[idx]
  end
  if #lines == 0 then return "Debug log is empty." end
  return table.concat(lines, "\n")
end

function ns.DebugCount()
  return count
end

local function ensure()
  if win then return win end
  win = CreateFrame("Frame", "EavesDropForeverDebug", UIParent, "BackdropTemplate")
  win:SetSize(460, 280)
  win:SetPoint("CENTER", 0, 40)
  win:SetFrameStrata("DIALOG")
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", function(self)
    if InCombatLockdown and InCombatLockdown() then return end
    self:StartMoving()
  end)
  win:SetScript("OnDragStop", win.StopMovingOrSizing)
  win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
  win:SetBackdropColor(0.06, 0.06, 0.07, 0.96)
  win:SetBackdropBorderColor(0.7, 0.7, 0.72, 0.8)
  win:Hide()
  local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 12, -10)
  title:SetText("Debug log")
  local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  local box = CreateFrame("EditBox", nil, win)
  box:SetMultiLine(true)
  box:SetAutoFocus(false)
  box:SetFontObject(GameFontHighlightSmall)
  box:SetPoint("TOPLEFT", 12, -32)
  box:SetPoint("BOTTOMRIGHT", -12, 12)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  win.box = box
  if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "EavesDropForeverDebug" end
  if ns.BindFrame then
    ns.BindFrame(win, { id = "debug", minW = 280, minH = 160, maxW = 780, maxH = 600 })
  end
  return win
end

function ns.OpenDebug()
  local f = ensure()
  f.box:SetText(ns.DebugText())
  f.box:HighlightText()
  f:Show()
end

ns.Listen("ED_LOGIN", function()
  ns.Debug("login", "ready")
end)
ns.Listen("ED_PROFILE", function()
  ns.Debug("profile", "changed")
end)
