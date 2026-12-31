-- Minimal WoW stand-in for the offline harness. Not a game client.
local Stub = { now = 100, events = {} }

local function noop() end

local function region()
  local r = { shown = true, text = "", alpha = 1 }
  function r:SetAllPoints() end
  function r:SetPoint() end
  function r:ClearAllPoints() end
  function r:SetSize(w, h) self.w, self.h = w, h end
  function r:SetWidth(w) self.w = w end
  function r:SetHeight(h) self.h = h end
  function r:GetWidth() return self.w or 0 end
  function r:SetWordWrap(v) self.wordWrap = v end
  function r:SetColorTexture() end
  function r:SetTexture(t) self.texture = t end
  function r:GetTexture() return self.texture end
  function r:SetTexCoord() end
  function r:GetVertexColor() return 1, 1, 1 end
  function r:SetVertexColor() end
  function r:Show() self.shown = true end
  function r:Hide() self.shown = false end
  function r:IsShown() return self.shown end
  function r:SetText(t)
    self.text = t
    self.fmt = nil
    self.fmtArgs = nil
  end
  function r:SetFormattedText(fmt, ...)
    local raw = { ... }
    self.fmt = fmt
    self.fmtArgs = raw
    local args = { ... }
    for i = 1, #args do
      if type(args[i]) == "table" and args[i].__secret then args[i] = "?" end
    end
    self.text = string.format(fmt, unpack(args))
  end
  function r:SetTextColor(r, g, b) self.r, self.g, self.b = r, g, b end
  function r:SetJustifyH() end
  function r:SetFont(font, size, flags)
    self.font, self.fontSize, self.fontFlags = font, size, flags
  end
  function r:GetStringWidth()
    local text = self.text
    if type(text) ~= "string" or text == "" then return 0 end
    local size = tonumber(self.fontSize) or 12
    local scale = size / 12
    -- Liberation Sans advances at 12px, matching the preview renderer.
    local adv = {
      3.33,3.33,4.26,6.67,6.67,10.67,8.00,2.29,4.00,4.00,4.67,7.01,3.33,4.00,3.33,3.33,
      6.67,6.67,6.67,6.67,6.67,6.67,6.67,6.67,6.67,6.67,3.33,3.33,7.01,7.01,7.01,6.67,
      12.18,8.00,8.00,8.67,8.67,8.00,7.33,9.33,8.67,3.33,6.00,8.00,6.67,10.00,8.67,9.33,
      8.00,9.33,8.67,8.00,7.33,8.67,8.00,11.33,8.00,8.00,7.33,3.33,3.33,3.33,5.63,6.67,
      4.00,6.67,6.67,6.00,6.67,6.67,3.33,6.67,6.67,2.67,2.67,6.00,2.67,10.00,6.67,6.67,
      6.67,6.67,4.00,6.00,3.33,6.67,6.00,8.67,6.00,6.00,6.00,4.01,3.12,4.01,7.01,
    }
    local width = 0
    local i = 1
    while i <= #text do
      local b = text:byte(i)
      if b == 226 and text:byte(i + 1) == 128 and text:byte(i + 2) == 166 then
        width = width + 12
        i = i + 3
      elseif b >= 32 and b <= 126 then
        width = width + (adv[b - 31] or 6.67)
        i = i + 1
      elseif b < 128 then
        width = width + 6.67
        i = i + 1
      else
        width = width + 8
        i = i + 1
        while i <= #text do
          local c = text:byte(i)
          if not c or c < 128 or c >= 192 then break end
          i = i + 1
        end
      end
    end
    return width * scale
  end
  function r:SetAlpha(a) self.alpha = a end
  function r:GetText() return self.text end
  return r
end

function Stub.Frame()
  local f = {
    shown = true, scripts = {}, events = {}, mouse = false, alpha = 1,
    w = 100, h = 100,
  }
  function f:SetSize(w, h) self.w, self.h = w, h end
  function f:SetWidth(w) self.w = w end
  function f:SetHeight(h) self.h = h end
  function f:SetAllPoints() end
  function f:SetPoint(point, rel, relPoint, x, y)
    if type(rel) == "string" or rel == nil then
      self.point = { point, rel, relPoint, x, y }
    else
      self.point = { point, relPoint or "CENTER", x, y }
    end
  end
  function f:ClearAllPoints() self.point = nil end
  function f:SetMovable() end
  function f:SetClampedToScreen() end
  function f:EnableMouse(v) self.mouse = v ~= false end
  function f:IsMouseEnabled() return self.mouse and true or false end
  function f:EnableMouseWheel(v) self.mouseWheel = v ~= false end
  function f:IsMouseWheelEnabled() return self.mouseWheel and true or false end
  function f:GetVerticalScroll() return self.vscroll or 0 end
  function f:SetVerticalScroll(v) self.vscroll = v or 0 end
  function f:GetVerticalScrollRange()
    local child = self.child
    local childH = child and (child.h or 0) or 0
    return math.max(0, childH - (self.h or 0))
  end
  function f:RegisterForDrag() end
  function f:RegisterForClicks() end
  function f:SetAttribute(k, v)
    if Stub.combatLock and self.secure then
      error("SetAttribute blocked in combat")
    end
    self.attrs = self.attrs or {}
    self.attrs[k] = v
  end
  function f:GetAttribute(k) return self.attrs and self.attrs[k] end
  function f:SetHighlightTexture(t) self.highlight = t end
  function f:SetNormalTexture(t) self.normalTex = t end
  function f:SetPushedTexture(t) self.pushedTex = t end
  function f:SetDisabledTexture(t) self.disabledTex = t end
  function f:UnlockHighlight() end
  function f:LockHighlight() end
  function f:SetFrameStrata() end
  function f:SetFrameLevel() end
  function f:SetFixedFrameStrata() end
  function f:SetFixedFrameLevel() end
  function f:HookScript(name, fn)
    local prev = self.scripts[name]
    self.scripts[name] = function(...)
      if prev then prev(...) end
      fn(...)
    end
  end
  function f:GetWidth() return self.w or 100 end
  function f:GetHeight() return self.h or 100 end
  function f:SetResizable(v) self.resizable = v ~= false end
  function f:StartSizing() self.sizing = true end
  function f:SetMinResize(w, h) self.minW, self.minH = w, h end
  function f:SetMaxResize(w, h) self.maxW, self.maxH = w, h end
  function f:SetResizeBounds(minW, minH, maxW, maxH)
    self.minW, self.minH, self.maxW, self.maxH = minW, minH, maxW, maxH
  end
  function f:GetFrameLevel() return self.level or 1 end
  function f:SetFrameLevel(n) self.level = n end
  function f:StopMovingOrSizing() end
  function f:GetEffectiveScale() return 1 end
  function f:CreateAnimationGroup()
    local g = {}
    function g:CreateAnimation()
      local a = {}
      function a:SetOrder() end
      function a:SetDuration() end
      function a:SetFromAlpha() end
      function a:SetToAlpha() end
      function a:SetStartDelay() end
      return a
    end
    function g:SetToFinalAlpha() end
    function g:Play() end
    function g:Stop() end
    return g
  end
  function f:SetMovable() end
  function f:CreateTexture()
    local r = region()
    r.parent = self
    function r:GetParent() return self.parent end
    return r
  end
  function f:CreateFontString() return region() end
  function f:SetScript(name, fn) self.scripts[name] = fn end
  function f:GetScript(name) return self.scripts[name] end
  function f:RegisterEvent(e) self.events[e] = true end
  function f:UnregisterEvent(e) self.events[e] = nil end
  function f:RegisterUnitEvent(e) self.events[e] = true end
  function f:UnregisterAllEvents() self.events = {} end
  function f:Show() self.shown = true end
  function f:Hide() self.shown = false end
  function f:SetShown(v)
    if type(v) == "table" and v.__secret then self.shown = v return end
    self.shown = v and true or false
  end
  function f:SetParent(p) self._parent = p end
  function f:IsShown() return self.shown end
  function f:StartMoving() self.moving = true self.sizing = false end
  function f:StartSizing() self.sizing = true self.moving = false end
  function f:StopMovingOrSizing() self.moving = false self.sizing = false end
  function f:GetPoint()
    local p = self.point
    if not p then return "CENTER", nil, "CENTER", 300, 0 end
    if type(p[2]) == "string" or p[2] == nil then
      return p[1], nil, p[2], p[3], p[4]
    end
    return p[1], p[2], p[3], p[4], p[5]
  end
  function f:SetScale(s) self.scale = s end
  function f:GetScale() return self.scale or 1 end
  function f:SetAlpha(a) self.alpha = a end
  function f:GetAlpha() return self.alpha end
  function f:EnableMouse(v) self.mouse = v ~= false end
  function f:IsMouseEnabled() return self.mouse and true or false end
  function f:EnableMouseWheel(v) self.mouseWheel = v ~= false end
  function f:IsMouseWheelEnabled() return self.mouseWheel and true or false end
  function f:SetBackdrop(v) self.backdrop = v end
  function f:SetBackdropColor(r, g, b, a) self.bgColor = { r, g, b, a } end
  function f:SetBackdropBorderColor(r, g, b, a) self.borderColor = { r, g, b, a } end
  function f:SetMultiLine() end
  function f:SetFontObject() end
  function f:SetAutoFocus() end
  function f:GetText() return self._text or "" end
  function f:SetText(t) self._text = t end
  function f:HighlightText() end
  function f:SetFocus() end
  function f:ClearFocus() end
  function f:SetScrollChild(c) self.child = c end
  function f:SetStatusBarTexture(t) self.barTexture = t end
  function f:SetMinMaxValues(a, b) self.minv, self.maxv = a, b end
  function f:SetValue(v)
    self.value = v
    local hook = self.scripts and self.scripts.OnValueChanged
    if hook then hook(self, v) end
  end
  function f:GetValue() return self.value or 0 end
  function f:SetValueStep(v) self.step = v end
  function f:SetObeyStepOnDrag() end
  function f:SetOrientation() end
  function f:SetThumbTexture(t) self.thumb = t end
  function f:SetStatusBarColor(r, g, b, a) self.barColor = { r, g, b, a or 1 } end
  function f:SetCooldown(start, duration) self.cooldown = { start = start, duration = duration } end
  function f:Clear() self.cooldown = nil end
  function f:SetHideCountdownNumbers() end
  function f:IsMouseOver() return false end
  function f:GetCenter() return 0, 0 end
  function f:GetLeft() return 0 end
  function f:GetRight() return self.w or 100 end
  function f:GetEffectiveScale() return 1 end
  function f:RegisterForDrag() end
  return f
end

function Stub.Install()
  _G = _G or getfenv(0)
  UIParent = Stub.Frame()
  Minimap = Stub.Frame()
  GameTooltip = Stub.Frame()
  GameTooltip.lines = {}
  function GameTooltip:SetOwner() self.lines = {} end
  function GameTooltip:AddLine(t)
    self.lines = self.lines or {}
    self.lines[#self.lines + 1] = t
  end
  function GameTooltip:SetText(t) self._text = t self.lines = { t } end
  function GameTooltip:Show() self.shown = true end
  function GameTooltip:Hide() self.shown = false end
  function GameTooltip:ClearLines() self.lines = {} end

  CreateFrame = function(_, name, _, template)
    if Stub.combatLock and type(template) == "string" and template:find("Secure", 1, true) then
      error("protected frame created in combat")
    end
    local f = Stub.Frame()
    if type(template) == "string" and template:find("Secure", 1, true) then
      f.secure = true
    end
    Stub.frames = Stub.frames or {}
    Stub.frames[#Stub.frames + 1] = f
    if name then
      f._name = name
      _G[name] = f
    end
    return f
  end

  GetTime = function() return Stub.now end
  date = function() return "12:00:00" end
  UnitName = function(unit)
    if Stub.unitName then return Stub.unitName(unit) end
    if unit == "target" then return Stub.targetName or "Target Dummy" end
    if unit == "mouseover" then return Stub.mouseName or "Mouse" end
    if unit == "focus" then return Stub.focusName or "Focus" end
    if Stub.plateNames and unit and Stub.plateNames[unit] then return Stub.plateNames[unit] end
    return "Darren"
  end
  UnitExists = function(unit)
    if Stub.unitExists then return Stub.unitExists(unit) end
    if unit == "target" then return Stub.targetExists ~= false end
    if unit == "mouseover" then return Stub.mouseExists and true or false end
    if unit == "focus" then return Stub.focusExists and true or false end
    if Stub.plates and Stub.plates[unit] then return true end
    return unit == "player" or unit == "pet"
  end
  TargetUnit = function(unit)
    if Stub.combatLock then error("ADDON_ACTION_BLOCKED") end
    Stub.targeted = unit
  end
  InCombatLockdown = function() return Stub.combatLock and true or false end
  GetRealmName = function() return "Forever" end
  UnitXP = function() return Stub.xp or 100 end
  UnitXPMax = function() return Stub.xpMax or 1000 end
  UnitLevel = function() return Stub.level or 10 end
  UnitPowerType = function()
    if Stub.powerTypeSecret then return Stub.Secret(3), Stub.Secret("ENERGY") end
    return Stub.powerType or 3, Stub.powerToken or "ENERGY"
  end
  GetComboPoints = function() return Stub.comboPoints or 5 end
  GetWeaponEnchantInfo = function()
    if Stub.enchantSecret then
      return Stub.Secret(true), Stub.Secret(1000), Stub.Secret(2)
    end
    local e = Stub.enchant or {}
    return e.mh, e.mhExp, e.mhCharges, e.mhId, e.oh, e.ohExp, e.ohCharges, e.ohId
  end
  UnitHealth = function(unit)
    if Stub.health and unit and Stub.health[unit] ~= nil then return Stub.health[unit] end
    if unit == "player" or unit == nil then return Stub.playerHealth or 800 end
    return Stub.targetHealth or 800
  end
  UnitHealthMax = function(unit)
    if Stub.healthMax and unit and Stub.healthMax[unit] ~= nil then return Stub.healthMax[unit] end
    return 1000
  end
  UnitIsDead = function(unit)
    if Stub.deadUnits and unit and Stub.deadUnits[unit] then return true end
    if unit == "player" then return Stub.playerDead and true or false end
    if unit == nil or unit == "target" then return Stub.targetDead and true or false end
    return false
  end
  UnitIsDeadOrGhost = function(unit)
    if unit == "player" and Stub.playerGhost then return true end
    return UnitIsDead(unit)
  end
  UnitAffectingCombat = function() return Stub.combatLock and true or false end
  UnitIsPlayer = function(unit)
    if Stub.playerUnits and unit and Stub.playerUnits[unit] then return true end
    return unit == "player"
  end
  UnitIsFriend = function(_, unit)
    if unit == "player" or unit == "pet" or (unit and unit:match("^party")) then return true end
    return false
  end
  UnitPower = function() return 400 end
  UnitPowerMax = function() return 1000 end
  UnitClass = function(unit)
    if Stub.unitClass then return Stub.unitClass(unit) end
    if unit == "target" and Stub.targetClass then
      return Stub.targetClassName or Stub.targetClass, Stub.targetClass
    end
    return Stub.playerClassName or "Mage", Stub.playerClass or "MAGE"
  end
  UnitGUID = function(unit)
    if Stub.unitGUID then return Stub.unitGUID(unit) end
    if unit == "target" then return Stub.targetGUID or "Creature-Boar" end
    if unit == "player" then return "Player-1" end
    if unit == "mouseover" then return Stub.mouseGUID or "Creature-Mouse" end
    if unit == "focus" then return Stub.focusGUID or "Creature-Focus" end
    if Stub.plates and unit and Stub.plates[unit] then return Stub.plates[unit] end
    return "Player-1"
  end
  UnitIsUnit = function(a, b)
    if Stub.unitIsUnit then return Stub.unitIsUnit(a, b) end
    if a == "targettarget" or a == "focustarget" then return Stub.castAtPlayer and true or false end
    if type(a) == "string" and a:match("^nameplate%d+target$") and b == "player" then
      return Stub.castAtPlayer and true or false
    end
    return false
  end
  UnitCanAttack = function(_, unit)
    if unit == "player" or unit == "pet" then return false end
    return true
  end
  IsInRaid = function() return false end
  GetMoney = function() return Stub.money or 0 end
  GetZoneText = function() return "Elwynn Forest" end
  GetCursorPosition = function() return 100, 100 end
  IsShiftKeyDown = function() return Stub.shift and true or false end
  IsControlKeyDown = function() return Stub.control and true or false end
  IsAltKeyDown = function() return Stub.alt and true or false end
  IsInGroup = function() return Stub.inGroup and true or false end
  IsInGuild = function() return Stub.inGuild and true or false end
  SendChatMessage = function(msg, channel)
    if Stub.chatBlocked then error("ADDON_ACTION_BLOCKED") end
    Stub.chat = Stub.chat or {}
    Stub.chat[#Stub.chat + 1] = { msg = msg, channel = channel }
  end
  C_ChatInfo = { SendChatMessage = function(msg, channel) SendChatMessage(msg, channel) end }
  SOUNDKIT = { IG_CHAT_SCROLL_UP = 1115, RAID_WARNING = 8959 }
  ChatEdit_InsertLink = function() end
  issecretvalue = function(v) return type(v) == "table" and v.__secret == true end
  strmatch = string.match
  sqrt = math.sqrt
  max = math.max
  min = math.min
  securecallfunction = function(fn, ...) return fn(...) end

  C_Timer = {
    After = function(delay, fn)
      if Stub.holdTimers then
        Stub.pending = Stub.pending or {}
        Stub.pending[#Stub.pending + 1] = { at = Stub.now + (delay or 0), fn = fn }
        return
      end
      fn()
    end,
    NewTicker = function(_, fn)
      local t = { cancelled = false, _fn = fn }
      function t:Cancel() self.cancelled = true end
      Stub.tickers = Stub.tickers or {}
      Stub.tickers[#Stub.tickers + 1] = t
      return t
    end,
  }
  C_NamePlate = {
    GetNamePlates = function()
      local out = {}
      if Stub.plates then
        for unit in pairs(Stub.plates) do
          out[#out + 1] = { namePlateUnitToken = unit }
        end
      end
      return out
    end,
    GetNamePlateForUnit = function(unit)
      if not unit then return nil end
      Stub.nameplates = Stub.nameplates or {}
      if Stub.plates and Stub.plates[unit] then
        Stub.nameplates[unit] = Stub.nameplates[unit] or Stub.Frame()
        return Stub.nameplates[unit]
      end
      if unit == "target" and Stub.targetExists ~= false then
        Stub.nameplates[unit] = Stub.nameplates[unit] or Stub.Frame()
        return Stub.nameplates[unit]
      end
      return Stub.nameplates[unit]
    end,
  }
  C_Spell = {
    GetSpellTexture = function(spell)
      if type(spell) == "table" and spell.__secret then error("GetSpellTexture secret") end
      local icons = {
        [1752] = "Interface\\Icons\\Ability_Rogue_SinisterStrike",
        [53] = "Interface\\Icons\\Ability_Backstab",
        [2098] = "Interface\\Icons\\Ability_Rogue_Eviscerate",
        [1943] = "Interface\\Icons\\Ability_Rogue_Rupture",
        [703] = "Interface\\Icons\\Ability_Rogue_Garrote",
        [5277] = "Interface\\Icons\\Spell_Shadow_ShadowWard",
        [1856] = "Interface\\Icons\\Ability_Vanish",
        [2983] = "Interface\\Icons\\Ability_Rogue_Sprint",
        [118] = "Interface\\Icons\\Spell_Nature_Polymorph",
      }
      if icons[spell] then return icons[spell] end
      if type(spell) == "string" and spell ~= "" then return spell end
      return "Interface\\Icons\\INV_Misc_QuestionMark"
    end,
    GetSpellName = function(id)
      if type(id) == "table" and id.__secret then error("GetSpellName secret") end
      if Stub.spellNames and Stub.spellNames[id] then return Stub.spellNames[id] end
      return "Spell" .. tostring(id)
    end,
    GetSpellDescription = function(id)
      if Stub.spellDesc and Stub.spellDesc[id] then return Stub.spellDesc[id] end
      return "Deals 10 Fire damage."
    end,
    GetSpellCooldown = function() return { startTime = 0, duration = 0, isActive = false } end,
  }
  C_SpellBook = { IsSpellKnown = function() return true end }
  C_CombatText = { GetCurrentEventInfo = function() return Stub.ctA, Stub.ctB end }
  C_CombatLog = { SetFilteredEventsEnabled = function() end }
  Blizzard_CombatLog_Filters = {
    currentFilter = 1,
    filters = { { name = "My actions", settings = { doneToMe = false }, colors = {} } },
  }
  C_LossOfControl = {
    GetActiveLossOfControlDataCount = function()
      return Stub.loc and #Stub.loc or 0
    end,
    GetActiveLossOfControlData = function(i)
      return Stub.loc and Stub.loc[i]
    end,
  }
  C_CurveUtil = {
    CreateCurve = function()
      local c = { points = {} }
      function c:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
      function c:Evaluate(value)
        local n = value
        if type(value) == "table" and value.__secret then n = value.value end
        if type(n) ~= "number" then return 0 end
        for i = 1, #self.points do
          if self.points[i][1] == n then return self.points[i][2] end
        end
        return 0
      end
      return c
    end,
  }
  UnitHealthPercent = function(_, _, curve)
    if Stub.healthSecret then return Stub.Secret(0.2) end
    local hp, mx = UnitHealth("player"), UnitHealthMax("player")
    local pct = (mx and mx > 0) and (hp / mx) or 1
    if curve and curve.points then
      local threshold = 0.35
      for i = 1, #curve.points do
        if curve.points[i][2] == 1 then threshold = curve.points[i][1] end
      end
      if pct < threshold then return 1 end
      return 0
    end
    return pct
  end
  AbbreviateNumbers = function(n)
    if type(n) == "table" and n.__secret then return "1.2k" end
    return tostring(n)
  end
  BreakUpLargeNumbers = function(n)
    if type(n) == "table" and n.__secret then return "1,240" end
    return tostring(n)
  end
  C_SkillInfo = {
    GetSkillLines = function()
      return Stub.skills or {}
    end,
  }
  C_Minimap = {
    GetTrackingInfo = function() return Stub.tracking end,
  }
  UnitIsCharmed = function() return Stub.charmed and true or false end
  UnitIsPossessed = function() return Stub.possessed and true or false end
  AuraContainer = Stub.auraContainer
  C_Spell.GetSpellInfo = function(id)
    if Stub.spellInfo and Stub.spellInfo[id] then return Stub.spellInfo[id] end
    return { name = "Spell" .. tostring(id), castTime = 1500, cost = 30 }
  end
  C_DamageMeter = {
    GetCombatSessionSourceFromType = function()
      Stub.meterReads = (Stub.meterReads or 0) + 1
      if Stub.meterMissing then return nil end
      local total = Stub.meterTotal
      if total == nil then total = 1234 end
      -- Forever meter rows carry spellID, totalAmount, and amountPerSecond.
      -- Hits, crits, and maximum are not provided.
      return {
        totalAmount = total,
        combatSpells = Stub.meterSpells or {
          { spellID = 1752, totalAmount = 500, amountPerSecond = 50, overkillAmount = 20, isDeadly = true },
        },
      }
    end,
    GetCombatSessionFromType = function()
      Stub.meterReads = (Stub.meterReads or 0) + 1
      if Stub.meterMissing then return nil end
      return { totalAmount = Stub.meterTotal or 1234, combatSources = {} }
    end,
  }
  C_DeathRecap = {
    HasRecapEvents = function()
      local ev = Stub.recapEvents
      return ev ~= nil and #ev > 0
    end,
    GetRecapEvents = function()
      if Stub.recapError then error("recap failed") end
      return Stub.recapEvents or {}
    end,
    GetRecapMaxHealth = function() return Stub.recapMaxHealth or 1000 end,
  }
  C_UnitAuras = {
    GetAuraDataByIndex = function(unit, index, filter)
      local list = Stub.auras and Stub.auras[unit]
      if not list then return nil end
      return list[index]
    end,
  }
  GetInstanceInfo = function()
    return Stub.instanceName or "Elwynn Forest", Stub.instanceType or "none", Stub.difficulty or 0
  end
  SetPortraitTexture = function(tex, unit)
    if tex and tex.SetTexture then tex:SetTexture("portrait:" .. tostring(unit)) end
  end
  SetRaidTarget = function(unit, mark) Stub.raidMark = { unit, mark } end
  PlaySound = function() Stub.playedSound = true end
  UnitGUID = UnitGUID
  Enum = {
    CombatLogMessageOrder = { Oldest = 1, Newest = 0 },
    DamageMeterType = {
      DamageDone = 1, HealingDone = 2, Interrupts = 5, Dispels = 6,
      DamageTaken = 7, AvoidableDamageTaken = 8,
    },
    DamageMeterSessionType = { Current = 1, Overall = 0, Expired = 2 },
    PlayerSwingType = { MainHand = 0, OffHand = 1, Ranged = 2 },
  }
  ColorPickerFrame = Stub.Frame()
  function ColorPickerFrame:GetColorRGB() return 0.2, 0.4, 0.8 end
  function ColorPickerFrame:SetColorRGB(r, g, b) self.r, self.g, self.b = r, g, b end
  function ColorPickerFrame:SetupColorPickerAndShow(info)
    self.info = info
    if info and info.swatchFunc then info.swatchFunc() end
    self:Show()
  end
  C_Minimap = C_Minimap or {}
  C_Minimap.GetNumTrackingTypes = function() return Stub.trackingCount or 0 end
  C_Minimap.GetTrackingInfo = function(i)
    local row = Stub.tracking and Stub.tracking[i]
    if not row then return nil end
    return row.name, nil, true, nil, nil, nil, row.spellID
  end
  GetActionInfo = function() return nil end
  GetInventoryItemID = function(_, slot) return Stub.trinket and (slot == 13 or slot == 14) and Stub.trinket or nil end
  UnitCastingInfo = function(unit)
    local cast = Stub.casts and Stub.casts[unit]
    if not cast then return nil end
    return cast.name, nil, nil, cast.startMS, cast.endMS, nil, nil, nil, cast.spellId
  end
  Settings = nil
  InterfaceOptions_AddCategory = function() end
  UISpecialFrames = {}
  SlashCmdList = {}
  GameFontNormal = {}
  GameFontNormalSmall = {}
  GameFontNormalLarge = {}
  GameFontHighlight = {}
  GameFontHighlightSmall = {}
  GameFontDisableSmall = {}
  STRINGS = {}
end

function Stub.Fire(event, ...)
  for _, f in ipairs(Stub.frames or {}) do
    if f.events[event] and f.scripts.OnEvent then
      f.scripts.OnEvent(f, event, ...)
    end
  end
end

function Stub.Secret(value)
  return { __secret = true, value = value }
end

function Stub.Click(frame, button)
  if not frame then error("click missing frame") end
  if frame.mouse == false then return end
  if frame.secure and frame.attrs and frame.attrs.type == "target" then
    local unit = frame.attrs.unit
    if unit and unit ~= "none" then
      Stub.targeted = unit
    end
  end
  local hook = frame.scripts and frame.scripts.OnClick
  if hook then hook(frame, button or "LeftButton") end
end

function Stub.FlushTimers()
  local pending = Stub.pending or {}
  Stub.pending = {}
  table.sort(pending, function(a, b) return (a.at or 0) < (b.at or 0) end)
  for i = 1, #pending do pending[i].fn() end
end

function Stub.HasSecretArg(args)
  if type(args) ~= "table" then return false end
  for i = 1, #args do
    if type(args[i]) == "table" and args[i].__secret then return true end
  end
  return false
end

return Stub
