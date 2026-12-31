-- Minimap launcher. Uses LibDBIcon when the libraries loaded. Otherwise the
-- older button in Menu.lua stays in charge. Exactly one button is shown.
local _, ns = ...

local ICON = "Interface\\Icons\\INV_Misc_Spyglass_03"
local NAME = "EavesDropForever"

local function minimapDB()
  if not ns.db then return nil end
  ns.db.minimap = ns.db.minimap or {}
  local db = ns.db.minimap
  if db.minimapPos == nil then
    db.minimapPos = (ns.Profile() and ns.Profile().minimapAngle) or 200
  end
  db.hide = not ns.On("minimap")
  return db
end

local function tooltip(tip)
  tip:AddLine("EavesDrop Forever")
  tip:AddLine("Left-click shows or hides the feed.", 1, 1, 1)
  tip:AddLine("Right-click opens the menu.", 1, 1, 1)
  tip:AddLine("Version " .. tostring(ns.VERSION or ""), 0.8, 0.8, 0.8)
  if ns.SeenLogLine then
    tip:AddLine(ns.SeenLogLine() and "Combat-log lines seen." or "No combat-log line yet.", 0.8, 0.8, 0.8)
  end
end

local function click(_, button)
  if button == "RightButton" then
    if ns.OpenMenu then ns.OpenMenu() end
  elseif ns.frame then
    ns.frame:SetShown(not ns.frame:IsShown())
  end
end

function ns.StartLauncher()
  if ns.launcherReady then
    ns.SyncLauncher()
    return ns.launcherReady
  end
  if not (LibStub and Minimap) then return false end
  local ldb = LibStub("LibDataBroker-1.1", true)
  local icon = LibStub("LibDBIcon-1.0", true)
  if not (ldb and icon and ldb.NewDataObject and icon.Register) then return false end
  local db = minimapDB()
  if not db then return false end
  local obj = ldb:GetDataObjectByName(NAME) or ldb:NewDataObject(NAME, {
    type = "launcher",
    label = "EavesDrop Forever",
    icon = ICON,
    OnClick = click,
    OnTooltipShow = tooltip,
  })
  if not obj then return false end
  local ok = pcall(icon.Register, icon, NAME, obj, db)
  if not ok then return false end
  ns.launcherReady = true
  ns.launcherObject = obj
  ns.SyncLauncher()
  return true
end

function ns.SyncLauncher()
  if not ns.launcherReady then return false end
  local icon = LibStub and LibStub("LibDBIcon-1.0", true)
  local db = minimapDB()
  if not (icon and db) then return false end
  if db.hide then icon:Hide(NAME) else icon:Show(NAME) end
  return true
end

function ns.ToggleMinimap()
  local p = ns.Profile()
  p.minimap = not p.minimap
  if ns.db and ns.db.minimap then ns.db.minimap.hide = not p.minimap end
  ns.Fire("ED_PROFILE")
  ns.Print(p.minimap and "minimap button shown." or "minimap button hidden.")
end

ns.Listen("ED_LOGIN", function() ns.StartLauncher() end)
ns.Listen("ED_PROFILE", function()
  if ns.launcherReady then ns.SyncLauncher() end
end)
