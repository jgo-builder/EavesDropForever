-- Session and farm stats. Gold, XP, kills, loot, and time to next level.
-- Secret values are skipped. Off by default. A small window and a reset button.
local _, ns = ...
local Logic = ns.Logic
local secret = ns.Secret

local win
local watching = false
local session = {
  start = nil, gold = 0, xp = 0, kills = 0, loot = 0, money = nil, lastXP = nil, lastLevel = nil,
}
local run = {
  start = nil, gold = 0, xp = 0, kills = 0, loot = 0, active = false,
}

local function now()
  return GetTime()
end

local function elapsed(bag)
  if not bag.start then return 1 end
  return math.max(1, now() - bag.start)
end

local function snapshot(bag)
  local rates = Logic.FarmRates(bag.gold, bag.xp, elapsed(bag))
  local xp, xpMax = UnitXP and UnitXP("player"), UnitXPMax and UnitXPMax("player")
  local ttl
  if not secret(xp) and not secret(xpMax) then
    ttl = Logic.TimeToLevel(xp, xpMax, rates.xpPerHour)
  end
  return {
    gold = bag.gold, xp = bag.xp, kills = bag.kills, loot = bag.loot,
    seconds = elapsed(bag),
    goldPerHour = rates.goldPerHour, xpPerHour = rates.xpPerHour,
    timeToLevel = ttl,
  }
end

function ns.FarmSession()
  return snapshot(session)
end

function ns.FarmRun()
  return snapshot(run)
end

function ns.FarmReset()
  session = {
    start = now(), gold = 0, xp = 0, kills = 0, loot = 0,
    money = GetMoney and GetMoney() or 0,
    lastXP = UnitXP and UnitXP("player"),
    lastLevel = UnitLevel and UnitLevel("player"),
  }
  run = { start = now(), gold = 0, xp = 0, kills = 0, loot = 0, active = run.active }
  if win and win:IsShown() then ns.FarmPaint() end
end

function ns.FarmNoteKill()
  if not ns.On("farmStats") then return end
  session.kills = session.kills + 1
  if run.active then run.kills = run.kills + 1 end
  if win and win:IsShown() then ns.FarmPaint() end
end

local function addGold(n)
  session.gold = session.gold + n
  if run.active then run.gold = run.gold + n end
end

local function addXP(n)
  session.xp = session.xp + n
  if run.active then run.xp = run.xp + n end
end

local bus = CreateFrame("Frame")

local function setWatch(on)
  local events = {
    "PLAYER_MONEY", "PLAYER_XP_UPDATE", "CHAT_MSG_LOOT",
    "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
  }
  if on and not watching then
    for i = 1, #events do pcall(bus.RegisterEvent, bus, events[i]) end
    watching = true
    if not session.start then ns.FarmReset() end
  elseif (not on) and watching then
    for i = 1, #events do pcall(bus.UnregisterEvent, bus, events[i]) end
    watching = false
    if win then win:Hide() end
  end
end

local function inDungeon()
  if not GetInstanceInfo then return false end
  local _, kind = GetInstanceInfo()
  if secret(kind) then return false end
  return kind == "party" or kind == "raid"
end

bus:SetScript("OnEvent", function(_, event, msg)
  if not ns.On("farmStats") then return end
  if event == "PLAYER_MONEY" then
    local nowMoney = GetMoney and GetMoney()
    if secret(nowMoney) or not nowMoney then return end
    if session.money and nowMoney > session.money then
      addGold(nowMoney - session.money)
    end
    session.money = nowMoney
  elseif event == "PLAYER_XP_UPDATE" then
    local xp, level = UnitXP("player"), UnitLevel("player")
    if secret(xp) or secret(level) then return end
    if session.lastXP and level == session.lastLevel and xp > session.lastXP then
      addXP(xp - session.lastXP)
    end
    session.lastXP, session.lastLevel = xp, level
  elseif event == "CHAT_MSG_LOOT" then
    if secret(msg) then return end
    session.loot = session.loot + 1
    if run.active then run.loot = run.loot + 1 end
  elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    local dungeon = inDungeon()
    if dungeon and not run.active then
      run = { start = now(), gold = 0, xp = 0, kills = 0, loot = 0, active = true }
    elseif (not dungeon) and run.active then
      run.active = false
    end
  end
  if win and win:IsShown() then ns.FarmPaint() end
end)

local function ensure()
  if win then return win end
  win = CreateFrame("Frame", "EavesDropForeverFarm", UIParent, "BackdropTemplate")
  win:SetSize(260, 210)
  win:SetPoint("CENTER", -280, 40)
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", win.StopMovingOrSizing)
  if ns.BindFrame then
    ns.BindFrame(win, { id = "farm", locked = function() return ns.Profile().locked end })
  end
  win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
  win:Hide()
  win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  win.title:SetPoint("TOPLEFT", 10, -8)
  win.title:SetText("Farm stats")
  win.body = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  win.body:SetPoint("TOPLEFT", 10, -28)
  win.body:SetWidth(240)
  win.body:SetHeight(150)
  win.body:SetJustifyH("LEFT")
  local reset = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  reset:SetSize(70, 18)
  reset:SetPoint("BOTTOMRIGHT", -8, 8)
  reset:SetText("Reset")
  reset:SetScript("OnClick", function() ns.FarmReset() end)
  local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "EavesDropForeverFarm" end
  return win
end

function ns.FarmPaint()
  local f = ensure()
  local t = ns.ThemeColors and ns.ThemeColors() or { bg = { 0.07, 0.07, 0.08 }, accent = { 0.78, 0.78, 0.8 } }
  f:SetBackdropColor(t.bg[1], t.bg[2], t.bg[3], 0.94)
  f:SetBackdropBorderColor(t.accent[1], t.accent[2], t.accent[3], 0.8)
  local s = snapshot(session)
  local r = snapshot(run)
  local ttl = s.timeToLevel and (tostring(math.floor(s.timeToLevel / 60)) .. " min") or "unknown"
  local lines = {
    "Session  " .. tostring(math.floor(s.seconds)) .. "s",
    "Gold  " .. (Logic.Abbreviate(s.gold / 10000, "short") or "0") .. "g   /h "
      .. (Logic.Abbreviate(s.goldPerHour / 10000, "short") or "0") .. "g",
    "XP  " .. (Logic.Abbreviate(s.xp, "short") or "0") .. "   /h " .. (Logic.Abbreviate(s.xpPerHour, "short") or "0"),
    "Kills  " .. tostring(s.kills) .. "   Loot  " .. tostring(s.loot),
    "Next level  " .. ttl,
  }
  if run.active or (r.kills or 0) > 0 or (r.gold or 0) > 0 or (r.xp or 0) > 0 then
    lines[#lines + 1] = "Run  " .. tostring(math.floor(r.seconds)) .. "s"
    lines[#lines + 1] = "Run gold  " .. (Logic.Abbreviate(r.gold / 10000, "short") or "0")
      .. "g   /h " .. (Logic.Abbreviate((r.goldPerHour or 0) / 10000, "short") or "0") .. "g"
    lines[#lines + 1] = "Run XP  " .. (Logic.Abbreviate(r.xp, "short") or "0")
      .. "   /h " .. (Logic.Abbreviate(r.xpPerHour, "short") or "0")
    lines[#lines + 1] = "Run kills " .. tostring(r.kills) .. "  loot " .. tostring(r.loot)
  end
  f.body:SetText(table.concat(lines, "\n"))
end

function ns.OpenFarm()
  if not ns.On("farmStats") then
    ns.Print("farm stats are off.")
    return
  end
  if not ns.On("farmWindow") then
    ns.Print("farm stats window is off.")
    return
  end
  local f = ensure()
  f:Show()
  ns.FarmPaint()
end

function ns.SyncFarm()
  setWatch(ns.On("farmStats"))
  if win and (not ns.On("farmStats") or not ns.On("farmWindow")) then win:Hide() end
end

function ns.FarmWatching()
  return watching
end

ns.Listen("ED_LOGIN", ns.SyncFarm)
ns.Listen("ED_PROFILE", ns.SyncFarm)
