-- Right-click menu, minimap button, history copy window, slash commands.
local _, ns = ...
local Logic = ns.Logic

local menu
local function ensureMenu()
  if menu then return menu end
  menu = CreateFrame("Frame", "EavesDropForeverMenu", UIParent, "BackdropTemplate")
  menu:SetSize(180, 276)
  menu:SetFrameStrata("FULLSCREEN_DIALOG")
  menu:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
  menu:SetBackdropColor(0.06, 0.06, 0.07, 0.96)
  menu:SetBackdropBorderColor(0.7, 0.6, 0.3, 0.8)
  menu:Hide()
  local items = {
    { "Options", function() ns.OpenOptions() end },
    { "Lock frame", function() ns.Profile().locked = not ns.Profile().locked ns.Fire("ED_PROFILE") end },
    { "Unlock all frames", function() if ns.UnlockAllFrames then ns.UnlockAllFrames() end end },
    { "Reset positions", function() if ns.ResetFramePositions then ns.ResetFramePositions() end end },
    { "Clear history", function() ns.ClearHistory() end },
    { "History", function() ns.OpenHistory() end },
    { "Records", function() if ns.OpenRecords then ns.OpenRecords() end end },
    { "Farm stats", function() if ns.OpenFarm then ns.OpenFarm() end end },
    { "Death recap", function() ns.ShowDeathRecap() end },
    { "Fights", function() if ns.OpenSegmentMenu then ns.OpenSegmentMenu() end end },
    { "Test rows", function() ns.CombatTest() end },
    { "Hide", function() ns.frame:Hide() end },
  }
  for i, item in ipairs(items) do
    local b = CreateFrame("Button", nil, menu)
    b:SetSize(168, 20)
    b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 22)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", 6, 0)
    fs:SetText(item[1])
    b:SetScript("OnClick", function()
      menu:Hide()
      item[2]()
    end)
    b:SetScript("OnEnter", function()
      fs:SetTextColor(1, 0.82, 0.3)
    end)
    b:SetScript("OnLeave", function() fs:SetTextColor(1, 1, 1) end)
  end
  return menu
end

function ns.OpenMenu()
  local m = ensureMenu()
  local x, y = GetCursorPosition()
  local scale = UIParent:GetEffectiveScale()
  m:ClearAllPoints()
  m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
  m:Show()
end

local hist
function ns.OpenHistory()
  if not hist then
    hist = CreateFrame("Frame", "EavesDropForeverHistory", UIParent, "BackdropTemplate")
    hist:SetSize(460, 360)
    hist:SetPoint("CENTER", -40, 20)
    hist:SetFrameStrata("DIALOG")
    hist:SetMovable(true)
    hist:EnableMouse(true)
    hist:RegisterForDrag("LeftButton")
    hist:SetScript("OnDragStart", hist.StartMoving)
    hist:SetScript("OnDragStop", hist.StopMovingOrSizing)
    if ns.BindFrame then
      ns.BindFrame(hist, { id = "history", locked = function() return ns.Profile().locked end })
    end
    hist:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    hist:SetBackdropColor(0.05, 0.05, 0.06, 0.95)
    hist:SetBackdropBorderColor(0.7, 0.6, 0.3, 0.8)
    local title = hist:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText("History")
    local close = CreateFrame("Button", nil, hist, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    local search = CreateFrame("EditBox", nil, hist, "InputBoxTemplate")
    search:SetSize(200, 20)
    search:SetPoint("TOPLEFT", 16, -32)
    search:SetAutoFocus(false)
    hist.search = search
    local box = CreateFrame("EditBox", nil, hist)
    box:SetMultiLine(true)
    box:SetFontObject(GameFontHighlightSmall)
    box:SetPoint("TOPLEFT", 16, -58)
    box:SetPoint("BOTTOMRIGHT", -16, 16)
    box:SetAutoFocus(false)
    hist.box = box
    search:SetScript("OnTextChanged", function() ns.FillHistory() end)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "EavesDropForeverHistory" end
  end
  if ns.ApplyFrameLook then ns.ApplyFrameLook(hist, "history") end
  hist:Show()
  ns.FillHistory()
end

function ns.FillHistory()
  if not hist then return end
  local q = hist.search:GetText() or ""
  local hits = Logic.HistorySearch(ns.History(), q)
  -- HistorySearch returns newest first. ExportHistory reverses that for the copy box.
  hist.box:SetText(Logic.ExportHistory(hits))
  hist.box:HighlightText()
  hist.box:SetFocus()
end

-- Minimap button
local mini
local function placeMini()
  if not mini then return end
  local angle = math.rad(ns.Profile().minimapAngle or 200)
  local r = 80
  mini:ClearAllPoints()
  mini:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function ensureMini()
  if mini or not Minimap then return end
  mini = CreateFrame("Button", "EavesDropForeverMinimap", Minimap)
  mini:SetSize(31, 31)
  mini:SetFrameStrata("MEDIUM")
  mini:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  mini:RegisterForDrag("LeftButton")
  local icon = mini:CreateTexture(nil, "BACKGROUND")
  icon:SetSize(20, 20)
  icon:SetPoint("CENTER")
  icon:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_03")
  local border = mini:CreateTexture(nil, "OVERLAY")
  border:SetSize(52, 52)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  mini:SetScript("OnClick", function(_, button)
    if button == "RightButton" then ns.OpenMenu() else ns.ToggleOptions() end
  end)
  mini:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local px, py = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      px, py = px / scale, py / scale
      ns.Profile().minimapAngle = math.deg(math.atan2(py - my, px - mx))
      placeMini()
    end)
  end)
  mini:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  mini:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("EavesDrop Forever")
    GameTooltip:AddLine("Left-click options. Right-click menu.", 1, 1, 1)
    GameTooltip:Show()
  end)
  mini:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function ns.SyncMinimap()
  if ns.launcherReady or (ns.StartLauncher and ns.StartLauncher()) then
    if mini then mini:Hide() end
    return
  end
  ensureMini()
  if not mini then return end
  mini:SetShown(ns.On("minimap"))
  placeMini()
end

ns.Listen("ED_LOGIN", ns.SyncMinimap)
ns.Listen("ED_PROFILE", ns.SyncMinimap)

local function help()
  ns.Print("/ed  options")
  ns.Print("/ed show | hide | toggle | lock | clear | test | death | history")
  ns.Print("/ed status | learned | forget | last | deaths | minimap | reset")
  ns.Print("/ed segments | review | replay | period | revenge")
  ns.Print("/ed records | farm | share [party|guild|say|raid]")
  ns.Print("/ed rows N | scale N | alpha N")
  ns.Print("Width, layout, and column widths are in options. /ed config opens that window.")
  ns.Print("/ed debug | debug on | debug off | debug clear")
  ns.Print("/eavesdrop and /edf do the same.")
end

local function slashDebug(value)
  if value == "clear" then
    if ns.DebugClear then ns.DebugClear() end
    ns.Print("debug log cleared.")
  elseif value == "on" then
    ns.Profile().debugLog = true
    ns.Print("debug log on.")
  elseif value == "off" then
    ns.Profile().debugLog = false
    ns.Print("debug log off.")
  elseif ns.OpenDebug then
    ns.OpenDebug()
  end
end

local function slashPeriod(value)
  if value == "move" and ns.PeriodMoveMode then ns.PeriodMoveMode(true)
  elseif value == "done" and ns.PeriodMoveMode then ns.PeriodMoveMode(false)
  else ns.Print("periodic panel " .. (ns.On("periodPanel") and "on" or "off")) end
end

local function slashSegments(value)
  if value == "clear" then
    if ns.SegmentClear then ns.SegmentClear(false) end
  elseif value == "clear confirm" then
    if ns.SegmentClear then ns.SegmentClear(true) end
  elseif ns.OpenSegmentMenu then
    ns.OpenSegmentMenu()
  end
end

local function slashDeaths()
  if not ns.On("deathHistory") then
    ns.Print("death history is off.")
    return
  end
  local list = ns.DeathHistory and ns.DeathHistory() or {}
  if #list == 0 then
    ns.Print("no saved deaths.")
    return
  end
  for i = 1, math.min(5, #list) do
    ns.Print((list[i].when or "") .. "  " .. (list[i].sentence or "You died."))
  end
end

local function slashStatus()
  ns.Print("version " .. tostring(ns.VERSION))
  ns.Print("combat log lines " .. (ns.SeenLogLine() and "detected" or "not detected yet"))
  ns.Print("profile " .. tostring(ns.db.profileMode))
  ns.Print("history " .. tostring(ns.HistoryLen and ns.HistoryLen() or 0))
end

local SLASH = {
  [""] = function() ns.ToggleOptions() end,
  config = function() ns.ToggleOptions() end,
  options = function() ns.ToggleOptions() end,
  show = function() ns.frame:Show() end,
  hide = function() ns.frame:Hide() end,
  toggle = function() ns.frame:SetShown(not ns.frame:IsShown()) end,
  debug = slashDebug,
  lock = function()
    ns.Profile().locked = not ns.Profile().locked
    ns.Fire("ED_PROFILE")
    ns.Print(ns.Profile().locked and "locked" or "unlocked")
  end,
  clear = function() ns.ClearHistory() end,
  test = function() ns.CombatTest() end,
  death = function(value) if value == "test" then ns.DeathTest() else ns.ShowDeathRecap() end end,
  revenge = function() if ns.TargetRevenge then ns.TargetRevenge() end end,
  period = slashPeriod,
  segments = slashSegments,
  review = function() if ns.OpenSegmentReview then ns.OpenSegmentReview() end end,
  replay = function() if ns.OpenReplay then ns.OpenReplay() end end,
  history = function() ns.OpenHistory() end,
  records = function() if ns.OpenRecords then ns.OpenRecords() end end,
  farm = function(value)
    if value == "reset" and ns.FarmReset then ns.FarmReset()
    elseif ns.OpenFarm then ns.OpenFarm() end
  end,
  share = function(value) if ns.ShareFight then ns.ShareFight(value ~= "" and value or "party") end end,
  status = slashStatus,
  learned = function() ns.MatchReport() end,
  forget = function()
    ns.MatchForget()
    ns.Print("forgot remembered spell data.")
  end,
  last = function() if ns.PrintLastFight then ns.PrintLastFight() end end,
  deaths = slashDeaths,
  minimap = function() if ns.ToggleMinimap then ns.ToggleMinimap() end end,
  reset = function()
    ns.ResetProfile()
    ns.Print("profile reset.")
  end,
}

local function slashNumber(cmd, value)
  local n = tonumber(value)
  if not n then return false end
  if cmd == "rows" then n = math.floor(Logic.Clamp(n, 5, 30))
  elseif cmd == "scale" then n = Logic.Clamp(n, 0.5, 2)
  elseif cmd == "alpha" then n = Logic.Clamp(n, 0, 1)
  else return false end
  ns.Profile()[cmd] = n
  local feed = ns.Profile().frameStyle and ns.Profile().frameStyle.feed
  if feed and (cmd == "scale" or cmd == "alpha") and feed[cmd] ~= nil then feed[cmd] = n end
  ns.Fire("ED_PROFILE")
  return true
end

local function slash(msg)
  msg = (msg or ""):match("^%s*(.-)%s*$") or ""
  local cmd, value = msg:lower():match("^(%S*)%s*(.-)$")
  local fn = SLASH[cmd]
  if fn then
    fn(value)
  elseif not slashNumber(cmd, value) then
    help()
  end
end

SLASH_EAVESDROP1 = "/ed"
SLASH_EAVESDROP2 = "/eavesdrop"
SLASH_EAVESDROP3 = "/edf"
SlashCmdList.EAVESDROP = slash
ns.slashCommands = { SLASH_EAVESDROP1, SLASH_EAVESDROP2, SLASH_EAVESDROP3 }
