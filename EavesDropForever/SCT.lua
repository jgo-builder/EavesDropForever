-- Optional floating combat text. Off by default. The animation ticker runs
-- only while a floating line is alive.
local _, ns = ...
local Logic = ns.Logic

local pool, live = {}, {}
local ticker
local host

local function ensure()
  if host then return end
  host = CreateFrame("Frame", "EavesDropForeverSCT", UIParent)
  host:SetSize(1, 1)
  host:SetPoint("CENTER")
  host:EnableMouse(false)
end

local function acquire()
  local fs = table.remove(pool)
  if not fs then
    ensure()
    fs = host:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  end
  fs:Show()
  return fs
end

local function release(item)
  item.fs:Hide()
  item.fs:SetText("")
  pool[#pool + 1] = item.fs
end

local function step()
  local now = GetTime()
  local i = 1
  while live[i] do
    local item = live[i]
    local age = now - item.born
    if age >= item.life then
      release(item)
      table.remove(live, i)
    else
      local rise = age * 28
      item.fs:ClearAllPoints()
      item.fs:SetPoint("CENTER", host, "CENTER", item.x, item.y + rise)
      item.fs:SetAlpha(1 - age / item.life)
      i = i + 1
    end
  end
  if #live == 0 and ticker then
    ticker:Cancel()
    ticker = nil
  end
end

function ns.SCTShow(entry)
  if not ns.On("sct") or not entry then return end
  if entry.side == "mid" and not entry.word then return end
  ensure()
  local fs = acquire()
  local p = ns.Profile()
  fs:SetFont(p.font or "Fonts\\FRIZQT__.TTF", entry.crit and 20 or 16, "OUTLINE")
  if entry.word then
    fs:SetText(entry.word)
  elseif entry.text then
    fs:SetText(entry.text)
  elseif entry.amount ~= nil then
    local shown, fmt = Logic.AmountText(entry.amount, entry.side == "left" and "-" or "", entry.crit and "!" or "", p.abbreviate)
    if shown then fs:SetText(shown) else fs:SetFormattedText(fmt or "%s", entry.amount) end
  else
    fs:SetText("")
  end
  fs:SetTextColor(entry.r or 1, entry.g or 1, entry.b or 1)
  local x = 0
  if entry.side == "left" then x = -160 elseif entry.side == "right" then x = 160 end
  local y = -20 + (#live % 5) * 4
  live[#live + 1] = { fs = fs, born = GetTime(), life = 1.4, x = x, y = y }
  fs:ClearAllPoints()
  fs:SetPoint("CENTER", host, "CENTER", x, y)
  if not ticker and C_Timer and C_Timer.NewTicker then
    ticker = C_Timer.NewTicker(0.03, step)
  end
end

function ns.SyncSCT()
  if host then host:SetShown(ns.On("sct")) end
end

ns.Listen("ED_LOGIN", ns.SyncSCT)
ns.Listen("ED_PROFILE", ns.SyncSCT)
