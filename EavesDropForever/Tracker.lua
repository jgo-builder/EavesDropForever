-- Proc tracker icons and proc notices worked out from spell cost or cast time.
-- If the client has no aura container, the tracker option stays unavailable.
local _, ns = ...
local secret = ns.Secret

local win
local watching = false
local pendingApply = false
local bus = CreateFrame("Frame")

local ROGUE_PROCS = {
  { id = 14143, name = "Remorseless Attacks" },
  { id = 14144, name = "Remorseless Attacks" },
  { id = 14177, name = "Cold Blood" },
  { id = 14251, name = "Riposte" },
}
local WEAPON_PROCS = {
  { id = 20007, name = "Holy Strength" },
}

local SPELL_CHANGE = {
  { proc = 12536, spell = 5143, kind = "free", note = "costs nothing", length = 15 }, -- Clearcasting / Arcane Missiles
  { proc = 16870, spell = 5185, kind = "free", note = "costs nothing", length = 15 },
  { proc = 16166, spell = 403, kind = "instant", note = "is instant", length = 15 },
  { proc = 48108, spell = 11366, kind = "instant", note = "is instant", length = 15 },
  { proc = 64343, spell = 133, kind = "faster", note = "casts faster", length = 10 },
}

local normal = {}
local lastAnnounce = {}
local activeProc = {}
local activeNotice = {}

local function loadContainerAddon()
  if AuraContainer then return true end
  if C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer") end
  if not AuraContainer and LoadAddOn then pcall(LoadAddOn, "Blizzard_AuraContainer") end
  return AuraContainer ~= nil
end

local function containerAvailable()
  -- Forever's AuraContainer is used when the client provides it.
  return loadContainerAddon()
end

function ns.ProcTrackerAvailable()
  return containerAvailable()
end

local function ensure()
  if win then return win end
  win = CreateFrame("Frame", "EavesDropForeverTracker", UIParent, "BackdropTemplate")
  win:SetSize(160, 36)
  win:SetPoint("CENTER", 0, 120)
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", function(self)
    if not ns.On("procTrackerLocked") then self:StartMoving() end
  end)
  win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint()
    if ns.db then ns.db.trackerPos = { point, rel, x, y } end
  end)
  win:SetResizable(true)
  local grip = CreateFrame("Button", nil, win)
  grip:SetSize(12, 12)
  grip:SetPoint("BOTTOMRIGHT", 0, 0)
  grip:SetScript("OnMouseDown", function()
    if ns.On("procTrackerLocked") then return end
    if InCombatLockdown and InCombatLockdown() then return end
    win:StartSizing("BOTTOMRIGHT")
  end)
  grip:SetScript("OnMouseUp", function()
    win:StopMovingOrSizing()
    if ns.db then ns.db.trackerSize = { win:GetWidth(), win:GetHeight() } end
  end)
  win.grip = grip
  win._edGrip = grip
  win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
  win.icons = {}
  for i = 1, 6 do
    local icon = win:CreateTexture(nil, "ARTWORK")
    icon:SetSize(28, 28)
    icon:SetPoint("LEFT", 4 + (i - 1) * 30, 0)
    icon:Hide()
    win.icons[i] = icon
  end
  win.note = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  win.note:SetPoint("BOTTOM", 0, -12)
  win:Hide()
  if ns.BindFrame then
    ns.BindFrame(win, {
      id = "tracker",
      locked = function() return ns.On("procTrackerLocked") or ns.Profile().locked end,
    })
  end
  return win
end

function ns.TrackerFrame()
  return ensure()
end

local function sample()
  local f = ensure()
  local size = (ns.Profile() and ns.Profile().procIconSize) or 28
  for i = 1, 3 do
    f.icons[i]:SetSize(size, size)
    f.icons[i]:SetTexture("Interface\\Icons\\Ability_Rogue_SliceDice")
    f.icons[i]:Show()
  end
  for i = 4, 6 do f.icons[i]:Hide() end
  f:Show()
end

function ns.TrackerUnlock(on)
  ns.Profile().procTrackerLocked = not on
  if on then sample() end
  ns.Fire("ED_PROFILE")
end

local function spellInfo(id)
  if secret(id) or not id then return nil end
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, info = pcall(C_Spell.GetSpellInfo, id)
    if ok and info and not secret(info) then return info end
  end
  return nil
end

local function announceChange(row)
  local now = GetTime()
  if lastAnnounce[row.proc] and now - lastAnnounce[row.proc] < 3 then return end
  lastAnnounce[row.proc] = now
  activeProc[row.proc] = true
  local spellName = ns.SpellName(row.spell) or "Spell"
  local word = (ns.SpellName(row.proc) or "Proc") .. " · " .. spellName .. " " .. row.note
  if row.length then word = word .. " · " .. tostring(row.length) .. "s" end
  local entry = {
    side = "mid",
    word = word,
    name = ns.SpellName(row.proc),
    icon = ns.SpellIcon(row.proc),
    r = 1, g = 0.82, b = 0.2,
    proc = true,
    procKey = row.proc,
  }
  activeNotice[row.proc] = entry
  ns.Push(entry)
end

local function changeActive(kind, cost, cast, base)
  if kind == "free" and tonumber(cost) == 0 and (base.cost or 0) > 0 then return true end
  if kind == "instant" and tonumber(cast) == 0 and (base.cast or 0) > 0 then return true end
  if kind == "faster" and tonumber(cast) and base.cast and tonumber(cast) < base.cast * 0.9 then return true end
  return false
end

local function checkSpellChanges()
  if not ns.On("procSpellChanges") then return end
  for i = 1, #SPELL_CHANGE do
    local row = SPELL_CHANGE[i]
    local info = spellInfo(row.spell)
    if info then
      local cost = info.cost or info.powerCost
      local cast = info.castTime
      if not secret(cost) and not secret(cast) then
        local key = row.spell
        if not normal[key] then
          normal[key] = { cost = tonumber(cost), cast = tonumber(cast) }
        else
          local on = changeActive(row.kind, cost, cast, normal[key])
          if on and not activeProc[row.proc] then
            announceChange(row)
          elseif (not on) and activeProc[row.proc] then
            activeProc[row.proc] = nil
            local notice = activeNotice[row.proc]
            if notice then
              notice.gone = true
              notice.word = ""
              activeNotice[row.proc] = nil
              if ns.redraw then ns.redraw() end
            end
          end
        end
      end
    end
  end
end

function ns.AddCustomProc(id)
  id = tonumber(id)
  if not id then
    ns.Print("custom buff needs a spell id.")
    return false
  end
  if InCombatLockdown then
    local ok, locked = pcall(InCombatLockdown)
    if ok and locked then
      pendingApply = true
      ns.Print("custom buff applies after combat.")
      return false
    end
  end
  ns.Profile().customProcs = ns.Profile().customProcs or {}
  local list = ns.Profile().customProcs
  if #list >= 12 then
    ns.Print("custom buff list is full.")
    return false
  end
  for i = 1, #list do
    if list[i] == id then
      ns.Print("that buff is already listed.")
      return false
    end
  end
  list[#list + 1] = id
  ns.Print("added Spell " .. id)
  return true
end

local function setWatch(on)
  if on and not watching then
    pcall(bus.RegisterEvent, bus, "UNIT_AURA")
    pcall(bus.RegisterEvent, bus, "SPELL_UPDATE_COOLDOWN")
    pcall(bus.RegisterEvent, bus, "PLAYER_REGEN_ENABLED")
    watching = true
  elseif (not on) and watching then
    pcall(bus.UnregisterEvent, bus, "UNIT_AURA")
    pcall(bus.UnregisterEvent, bus, "SPELL_UPDATE_COOLDOWN")
    pcall(bus.UnregisterEvent, bus, "PLAYER_REGEN_ENABLED")
    watching = false
  end
end

bus:SetScript("OnEvent", function(_, event, unit)
  if event == "UNIT_AURA" and unit and unit ~= "player" then return end
  if event == "PLAYER_REGEN_ENABLED" and pendingApply then
    pendingApply = false
    ns.Print("custom buff list applied.")
    ns.SyncTracker()
  end
  checkSpellChanges()
end)

local function trackedIds()
  local ids = {}
  local ticks = ns.Profile() and ns.Profile().procTicks
  local function add(id)
    if ticks and ticks[id] == false then return end
    ids[id] = true
  end
  for i = 1, #ROGUE_PROCS do add(ROGUE_PROCS[i].id) end
  for i = 1, #WEAPON_PROCS do add(WEAPON_PROCS[i].id) end
  local custom = ns.Profile() and ns.Profile().customProcs or {}
  for i = 1, #custom do ids[custom[i]] = true end
  return ids
end

local function applyContainer(f)
  if not f.container then return end
  local container = f.container
  if InCombatLockdown then
    local ok, locked = pcall(InCombatLockdown)
    if ok and locked then
      pendingApply = true
      return
    end
  end
  if container.SetUnit then pcall(container.SetUnit, container, "player") end
  if container.SetAllPoints then pcall(container.SetAllPoints, container, f) end
  if container.SetSize then pcall(container.SetSize, container, f:GetWidth(), f:GetHeight()) end
  local size = (ns.Profile() and ns.Profile().procIconSize) or 28
  if container.AddAuraGroup and not container._edGroup then
    pcall(container.AddAuraGroup, container, "procs", "HELPFUL", {
      maxFrameCount = 12,
      initializeFrame = function(button)
        if not button then return end
        if button.SetSize then button:SetSize(size, size) end
        button.icon = button.icon or button:CreateTexture(nil, "ARTWORK")
        button.icon:SetAllPoints()
        button.cool = button.cool or CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
        button.cool:SetAllPoints()
        button.count = button.count or button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        button.count:SetPoint("BOTTOMRIGHT", -1, 1)
        button.secs = button.secs or button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        button.secs:SetPoint("TOP", 0, -1)
        if button.SetIcon then pcall(button.SetIcon, button, button.icon) end
        if button.SetDurationCooldown then pcall(button.SetDurationCooldown, button, button.cool) end
        if button.SetDurationText then pcall(button.SetDurationText, button, button.secs, {}) end
        if button.SetApplicationCount then pcall(button.SetApplicationCount, button, button.count, {}) end
      end,
    })
    container._edGroup = true
  end
  if container.SetAuraGroupCandidateFilters then
    pcall(container.SetAuraGroupCandidateFilters, container, "procs", { includeSpellIDs = trackedIds() })
  end
  for i = 1, #f.icons do f.icons[i]:Hide() end
  f:Show()
end

function ns.RemoveCustomProc(id)
  id = tonumber(id)
  local list = ns.Profile().customProcs or {}
  for i = #list, 1, -1 do
    if list[i] == id then table.remove(list, i) end
  end
  ns.SyncTracker()
end

function ns.AddTrinketProc()
  if not GetInventoryItemID then return false end
  local item = GetInventoryItemID("player", 13) or GetInventoryItemID("player", 14)
  if not item or not (C_Item and C_Item.GetItemSpell) then return false end
  local _, spellID = C_Item.GetItemSpell(item)
  return ns.AddCustomProc(spellID)
end

local buffPick = 1
function ns.AddCurrentBuffProc()
  if InCombatLockdown then
    local ok, locked = pcall(InCombatLockdown)
    if ok and locked then
      ns.Print("current buffs can be picked out of combat.")
      return false
    end
  end
  if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return false end
  local aura = C_UnitAuras.GetAuraDataByIndex("player", buffPick, "HELPFUL")
  if not aura then
    buffPick = 1
    aura = C_UnitAuras.GetAuraDataByIndex("player", 1, "HELPFUL")
  end
  buffPick = buffPick + 1
  if not aura or secret(aura.spellId) then return false end
  return ns.AddCustomProc(aura.spellId)
end

function ns.SyncTracker()
  local tracker = ns.On("procTracker")
  if tracker and not containerAvailable() then
    if win then win:Hide() end
    ns.trackerUnavailable = true
  elseif tracker then
    ns.trackerUnavailable = false
    local f = ensure()
    if AuraContainer and not f.container then
      local ok, container = pcall(CreateFrame, "AuraContainer", nil, f, "CustomAuraContainerTemplate")
      if ok then f.container = container end
    end
    if not ns.On("procTrackerLocked") then sample() else applyContainer(f) end
  elseif win then
    win:Hide()
  end
  setWatch(tracker or ns.On("procSpellChanges"))
  checkSpellChanges()
end

function ns.TrackerWatching()
  return watching
end

function ns.TrackerPending()
  return pendingApply
end

ns.ROGUE_PROCS = ROGUE_PROCS
ns.WEAPON_PROCS = WEAPON_PROCS

ns.Listen("ED_LOGIN", ns.SyncTracker)
ns.Listen("ED_PROFILE", ns.SyncTracker)
