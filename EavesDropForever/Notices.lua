-- Notices that are not UNIT_COMBAT hits: auras, power, reputation, honor,
-- experience, skill, loot, money, interrupts, low health and low mana.
-- COMBAT_TEXT_UPDATE details come from C_CombatText.GetCurrentEventInfo and
-- may be secret. Secret text is stored and handed to FontString:SetText.
local _, ns = ...
local Logic = ns.Logic
local secret = ns.Secret

local AURA = {
  SPELL_AURA_START = { buffs = true, fmt = "+", r = 0.55, g = 0.85, b = 1 },
  SPELL_AURA_END = { buffFades = true, fmt = "-", r = 0.6, g = 0.6, b = 0.6 },
  SPELL_AURA_START_HARMFUL = { debuffs = true, fmt = "+", r = 1, g = 0.45, b = 0.75 },
  SPELL_AURA_END_HARMFUL = { debuffFades = true, fmt = "-", r = 0.6, g = 0.6, b = 0.6 },
  SPELL_ACTIVE = { buffs = true, fmt = "", r = 1, g = 0.82, b = 0, bang = true },
}

local lastXP, lastLevel
local lastHealthWarn, lastManaWarn = 0, 0
local money
local lastWeapon = { mh = false, oh = false }
local joinXP, joinXPAt = 0, 0
local joinMoney, joinMoneyAt = 0, 0
local skillRanks = {}
local skillReady = false
local lowWarn
local trackingIds = {}

local function showName(raw)
  local p = ns.Profile()
  if secret(raw) then return raw end
  return Logic.Shorten(raw, p.nameShorten, p.nameLimit)
end

local function auraSwitch(look)
  if look.buffFades then return "buffFades" end
  if look.debuffs then return "debuffs" end
  if look.debuffFades then return "debuffFades" end
  return "buffs"
end

local function pushAura(a, look)
  if ns.On("hideTracking") and not secret(a) then
    if trackingIds[a] or (type(a) == "string" and trackingIds[a:lower()]) then return end
  end
  if not (secret(a) or a) then return end
  local label = showName(a)
  local plain = not secret(label) and label
  ns.Push({
    side = "left",
    icon = ns.SpellIcon(a),
    name = a,
    word = nil,
    text = plain and ((look.bang and (label .. "!") or (look.fmt .. label))) or nil,
    amount = (secret(label) or not label) and label or nil,
    r = look.r, g = look.g, b = look.b,
    colorKey = (look.buffs or look.buffFades) and "buff" or "debuff",
  })
end

local function pushPower(a)
  if not ns.On("power") then return end
  if Logic.BelowMin(a, ns.Profile().minPower) then return end
  local suffix = " power"
  if ns.On("powerTypeName") and UnitPowerType then
    local ok, powerType, token = pcall(UnitPowerType, "player")
    if ok then
      local label = Logic.PowerLabel(powerType, token)
      if label then suffix = " " .. label end
    end
  end
  ns.Push({
    side = "left", icon = "Interface\\Icons\\INV_Potion_76",
    amount = a, prefix = "+", suffix = suffix,
    r = 0.3, g = 0.6, b = 1, name = "Power", colorKey = "power",
  })
end

local function notePartial(kind, a)
  local word = "absorbed"
  if kind == "DAMAGE_RESIST" then word = "resisted" end
  if kind == "DAMAGE_BLOCK" then word = "blocked" end
  ns.pendingPartial = { amount = a, word = word, at = GetTime() }
  local hist = ns.History and ns.History() or {}
  for i = 1, #hist do
    local row = hist[i]
    if row and row.side == "left" and not row.miss and row.hitTime
        and GetTime() - row.hitTime <= 0.5 and not row.partialNote and not row.partialAmount then
      if secret(a) then
        row.partialAmount = a
        row.partialWord = word
      elseif tonumber(a) then
        row.partialNote = "(" .. tostring(math.floor(tonumber(a))) .. " " .. word .. ")"
      end
      ns.pendingPartial = nil
      if ns.redraw then ns.redraw() end
      break
    end
  end
end

local PARTIAL = {
  DAMAGE_RESIST = true, DAMAGE_BLOCK = true, DAMAGE_ABSORB = true, HEAL_ABSORB = true, ABSORB = true,
}
local HEAL_NAME = {
  HEAL = true, PERIODIC_HEAL = true, HEAL_CRIT = true, PERIODIC_HEAL_CRIT = true,
}

local function combatText(kind)
  if secret(kind) or not (C_CombatText and C_CombatText.GetCurrentEventInfo) then return end
  local a, b = C_CombatText.GetCurrentEventInfo()
  local look = AURA[kind]
  if look then
    if ns.On(auraSwitch(look)) then pushAura(a, look) end
  elseif kind == "ENERGIZE" or kind == "PERIODIC_ENERGIZE" then
    pushPower(a)
  elseif kind == "FACTION" then
    if ns.On("reputation") and (secret(b) or b ~= nil) then
      ns.Push({
        side = "mid", icon = "Interface\\Icons\\INV_Misc_Note_01",
        amount = b, suffix = " rep", name = a,
        r = 0.55, g = 0.55, b = 1, colorKey = "rep",
      })
    end
  elseif kind == "HONOR_GAINED" then
    if not ns.On("honor") then return end
    ns.Push({
      side = "mid", icon = "Interface\\Icons\\INV_BannerPVP_02",
      amount = a, prefix = "+", suffix = " honor",
      r = 1, g = 0.7, b = 0.3, name = "Honor", colorKey = "honor",
    })
  elseif ns.On("partialAmounts") and PARTIAL[kind] then
    notePartial(kind, a)
  elseif HEAL_NAME[kind] and ns.On("healerNames") then
    if not secret(a) and type(a) == "string" and a ~= "" and ns.NoteHealer then
      ns.NoteHealer(a, b)
    end
  end
end

local function xp()
  if not ns.On("xp") then
    lastXP, lastLevel = UnitXP("player"), UnitLevel("player")
    return
  end
  local now, level = UnitXP("player"), UnitLevel("player")
  if secret(now) or secret(level) then return end
  if lastXP and level == lastLevel and now > lastXP then
    local gained = now - lastXP
    local t = GetTime()
    if ns.On("joinGains") and joinXPAt > 0 and t - joinXPAt <= 2 then
      joinXP = joinXP + gained
      local hist = ns.History and ns.History() or {}
      if hist[1] and hist[1].name == "Experience" then
        hist[1].amount = joinXP
        hist[1].stamp = ns.NowStamp()
        if ns.redraw then ns.redraw() end
      else
        ns.Push({
          side = "mid", icon = "Interface\\Icons\\INV_Misc_Book_09",
          amount = joinXP, prefix = "+", suffix = " XP",
          r = 0.8, g = 0.4, b = 1, name = "Experience", colorKey = "xp",
        })
      end
    else
      joinXP = gained
      ns.Push({
        side = "mid", icon = "Interface\\Icons\\INV_Misc_Book_09",
        amount = gained, prefix = "+", suffix = " XP",
        r = 0.8, g = 0.4, b = 1, name = "Experience", colorKey = "xp",
      })
    end
    joinXPAt = t
  elseif lastLevel and level > lastLevel then
    ns.Push({ side = "mid", word = "Level " .. level })
  end
  lastXP, lastLevel = now, level
end

local lastSkillNotice = 0
local pendingSkillChat = nil
local function skill(msg)
  if not ns.On("skill") or secret(msg) or type(msg) ~= "string" then return end
  if GetTime() - lastSkillNotice < 1 then return end
  pendingSkillChat = msg
  local function showChat()
    if pendingSkillChat ~= msg then return end
    if GetTime() - lastSkillNotice < 1 then
      pendingSkillChat = nil
      return
    end
    pendingSkillChat = nil
    ns.Push({
      side = "mid", icon = "Interface\\Icons\\INV_Misc_Note_02",
      word = msg, name = msg, r = 0.7, g = 0.85, b = 1, colorKey = "skill",
    })
  end
  if C_Timer and C_Timer.After then C_Timer.After(1.5, showChat) else showChat() end
end

local function noteSkillUp(name, rank, prev, mx)
  local word = "+" .. tostring(rank - prev) .. " " .. name
  if mx and not secret(mx) then word = word .. " (" .. tostring(rank) .. "/" .. tostring(mx) .. ")" end
  lastSkillNotice = GetTime()
  if pendingSkillChat then
    local hist = ns.History and ns.History() or {}
    for n = 1, #hist do
      if hist[n].colorKey == "skill" and hist[n].word == pendingSkillChat then
        hist[n].gone = true
      end
    end
  end
  pendingSkillChat = nil
  return word
end

local function readSkills()
  if not ns.On("skill") then return end
  if not (C_SkillInfo and C_SkillInfo.GetSkillLines) then return end
  local ok, lines = pcall(C_SkillInfo.GetSkillLines)
  if not ok or type(lines) ~= "table" or secret(lines) then return end
  local announce = skillReady
  for i = 1, #lines do
    local line = lines[i]
    if line and not secret(line) and not line.isHeader and not line.parent then
      local name = line.name
      local rank, mx = line.rank, line.maxRank
      if not secret(name) and not secret(rank) and type(name) == "string" then
        local prev = skillRanks[name]
        skillRanks[name] = rank
        if announce and prev and rank > prev then
          local word = noteSkillUp(name, rank, prev, mx)
          ns.Push({
            side = "mid", icon = "Interface\\Icons\\INV_Misc_Note_02",
            word = word, name = name, r = 0.7, g = 0.85, b = 1, colorKey = "skill",
          })
        end
      end
    end
  end
  skillReady = true
end

local function loot(msg)
  if not ns.On("loot") or secret(msg) or type(msg) ~= "string" then return end
  ns.Push({
    side = "mid", icon = "Interface\\Icons\\INV_Misc_Bag_10",
    word = msg, name = msg, r = 0.9, g = 0.9, b = 0.7,
  })
end

local function moneyChange()
  if not ns.On("money") then
    money = GetMoney and GetMoney()
    return
  end
  local now = GetMoney and GetMoney()
  if secret(now) or not now then return end
  if money and now > money then
    local gained = now - money
    local t = GetTime()
    if ns.On("joinGains") and joinMoneyAt > 0 and t - joinMoneyAt <= 2 then
      joinMoney = joinMoney + gained
      local hist = ns.History and ns.History() or {}
      if hist[1] and hist[1].name == "Money" then
        hist[1].amount = joinMoney
        hist[1].word = "+" .. (Logic.MoneyText(joinMoney) or tostring(joinMoney))
        hist[1].stamp = ns.NowStamp()
        if ns.redraw then ns.redraw() end
      else
        ns.Push({
          side = "mid", icon = "Interface\\Icons\\INV_Misc_Coin_01",
          word = "+" .. (Logic.MoneyText(joinMoney) or tostring(joinMoney)),
          r = 1, g = 0.84, b = 0.2, name = "Money",
        })
      end
    else
      joinMoney = gained
      ns.Push({
        side = "mid", icon = "Interface\\Icons\\INV_Misc_Coin_01",
        amount = gained, prefix = "+", suffix = " copper",
        r = 1, g = 0.84, b = 0.2, name = "Money",
      })
    end
    joinMoneyAt = t
  end
  money = now
end

local function paintLowCurve()
  if not ns.On("warnings") then
    if lowWarn then lowWarn:Hide() end
    return
  end
  if not lowWarn then
    lowWarn = ns.frame and ns.frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if lowWarn then
      -- Above the title strip and the column "N newer" notes, and outside the rows.
      lowWarn:SetPoint("BOTTOMLEFT", ns.frame, "TOPLEFT", 4, 48)
      lowWarn._edAnchor = "BOTTOMLEFT"
      lowWarn._edLift = 48
      lowWarn:SetText("Low health")
      lowWarn:SetTextColor(1, 0.2, 0.2)
    end
  end
  if not lowWarn then return end
  if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then
    lowWarn:Hide()
    return
  end
  if UnitHealthPercent and C_CurveUtil and C_CurveUtil.CreateCurve then
    local ok, curve = pcall(C_CurveUtil.CreateCurve)
    if ok and curve and curve.AddPoint then
      local threshold = (ns.Profile().lowHealth or 35) / 100
      pcall(curve.AddPoint, curve, 0, 1)
      pcall(curve.AddPoint, curve, threshold, 1)
      pcall(curve.AddPoint, curve, threshold + 0.001, 0)
      pcall(curve.AddPoint, curve, 1, 0)
      local okp, alpha = pcall(UnitHealthPercent, "player", true, curve)
      if okp and alpha ~= nil then
        if not secret(alpha) and (type(alpha) ~= "number" or alpha <= 0) then
          lowWarn:Hide()
          return
        end
        lowWarn:Show()
        pcall(lowWarn.SetAlpha, lowWarn, alpha)
        return
      end
    end
  end
  lowWarn:Hide()
end

function ns.LowHealthAnchor()
  return lowWarn and lowWarn._edAnchor or nil
end

function ns.LowHealthLift()
  return lowWarn and lowWarn._edLift or nil
end

function ns.LowHealthShown()
  return lowWarn and lowWarn:IsShown() and lowWarn:GetText() or nil
end

function ns.PaintLowHealth()
  paintLowCurve()
end

local function warnHealth()
  paintLowCurve()
  if not ns.On("warnings") then return end
  local hp, mx = UnitHealth("player"), UnitHealthMax("player")
  if secret(hp) or secret(mx) then return end
  if not hp or not mx or mx <= 0 then return end
  local pct = hp / mx * 100
  local now = GetTime()
  if pct <= (ns.Profile().lowHealth or 35) and now - lastHealthWarn > 8 then
    lastHealthWarn = now
    ns.Push({ side = "mid", word = "Low health", r = 1, g = 0.2, b = 0.2 })
    if ns.PlayCue then ns.PlayCue("lowHealth") end
  end
end

local function warnMana()
  if not ns.On("warnings") then return end
  local powerType = 0
  local cur = UnitPower("player", powerType)
  local mx = UnitPowerMax("player", powerType)
  if secret(cur) or secret(mx) then return end
  if not cur or not mx or mx <= 0 then return end
  local pct = cur / mx * 100
  local now = GetTime()
  if pct <= (ns.Profile().lowMana or 20) and now - lastManaWarn > 8 then
    lastManaWarn = now
    ns.Push({ side = "mid", word = "Low mana", r = 0.3, g = 0.5, b = 1 })
  end
end

local function weaponBuffs(unit)
  if not ns.On("weaponBuffs") then return end
  if unit and unit ~= "player" then return end
  if not GetWeaponEnchantInfo then return end
  local ok, mh, _, _, _, oh = pcall(GetWeaponEnchantInfo)
  if not ok then return end
  if secret(mh) or secret(oh) then return end
  local function note(had, now, slot)
    if now and not had and ns.On("buffs") then
      ns.Push({
        side = "mid", word = "+Weapon buff", name = slot,
        icon = "Interface\\Icons\\INV_Stone_SharpeningStone_05",
        r = 0.55, g = 0.85, b = 1,
      })
    elseif had and not now and ns.On("buffFades") then
      ns.Push({
        side = "mid", word = "-Weapon buff", name = slot,
        icon = "Interface\\Icons\\INV_Stone_SharpeningStone_05",
        r = 0.6, g = 0.6, b = 0.6,
      })
    end
  end
  note(lastWeapon.mh, mh and true or false, "Main hand")
  note(lastWeapon.oh, oh and true or false, "Off hand")
  lastWeapon.mh = mh and true or false
  lastWeapon.oh = oh and true or false
end

local function interrupted(unit, _, spellID)
  if not ns.On("interrupts") or secret(unit) then return end
  if unit ~= "player" and unit ~= "target" then return end
  local name = ns.SpellName(spellID)
  local word = "Interrupt"
  if ns.On("interruptLockout") and unit ~= "player" and ns.lastPlayerCastAt
      and GetTime() - ns.lastPlayerCastAt <= 0.5 then
    local who = UnitName and UnitName(unit)
    if who ~= nil and not secret(who) then word = "Interrupt " .. tostring(who) end
  end
  local lock
  if ns.On("interruptLockout") and unit ~= "player" and ns.lastPlayerCast
      and ns.lastPlayerCastAt and GetTime() - ns.lastPlayerCastAt <= 0.5 then
    local locks = { [1766] = 5, [6552] = 4, [2139] = 6 }
    lock = locks[ns.lastPlayerCast]
  end
  ns.Push({
    side = unit == "player" and "left" or "right",
    icon = ns.SpellIcon(spellID),
    word = word,
    name = name,
    r = 1, g = 0.8, b = 0.2,
    lockout = lock,
    lockEnds = lock and (GetTime() + lock) or nil,
  })
  if ns.PlayCue then ns.PlayCue("interrupt") end
end

local frame = CreateFrame("Frame")
local on = {}

local function setEvent(event, want, unit)
  local key = event .. (unit or "")
  if want and not on[key] then
    if unit and frame.RegisterUnitEvent then
      pcall(frame.RegisterUnitEvent, frame, event, unit)
    else
      pcall(frame.RegisterEvent, frame, event)
    end
    on[key] = true
  elseif (not want) and on[key] then
    pcall(frame.UnregisterEvent, frame, event)
    on[key] = nil
  end
end

local lastSelfChange = 0
function ns.RecentSelfChange()
  return GetTime() - lastSelfChange <= 0.5
end

function ns.RefreshTracking()
  if InCombatLockdown then
    local ok, locked = pcall(InCombatLockdown)
    if ok and locked then return end
  end
  trackingIds = {}
  if not C_Minimap then return end
  local count = 0
  if C_Minimap.GetNumTrackingTypes then
    local ok, n = pcall(C_Minimap.GetNumTrackingTypes)
    if ok and not secret(n) then count = tonumber(n) or 0 end
  end
  for i = 1, count do
    if C_Minimap.GetTrackingInfo then
      local ok, name, _, _, _, _, spellID = pcall(C_Minimap.GetTrackingInfo, i)
      if ok then
        if name and not secret(name) then trackingIds[name] = true trackingIds[name:lower()] = true end
        if spellID and not secret(spellID) then trackingIds[spellID] = true end
      end
    end
  end
end

function ns.SyncNoticeEvents()
  local text = ns.On("buffs") or ns.On("debuffs") or ns.On("buffFades") or ns.On("debuffFades")
    or ns.On("power") or ns.On("reputation") or ns.On("honor") or ns.On("healerNames")
    or ns.On("partialAmounts")
  setEvent("COMBAT_TEXT_UPDATE", text)
  setEvent("PLAYER_XP_UPDATE", ns.On("xp"))
  setEvent("PLAYER_LEVEL_UP", ns.On("xp"))
  setEvent("CHAT_MSG_SKILL", ns.On("skill"))
  setEvent("SKILL_LINES_CHANGED", ns.On("skill"))
  setEvent("PLAYER_ENTERING_WORLD", ns.On("warnings") or ns.On("skill") or ns.On("hideTracking"))
  setEvent("MINIMAP_UPDATE_TRACKING", ns.On("hideTracking"))
  setEvent("UNIT_AURA", ns.On("hideTracking") or ns.On("dispelNotices") or ns.On("breakCC"), "player")
  setEvent("CHAT_MSG_LOOT", ns.On("loot"))
  setEvent("PLAYER_MONEY", ns.On("money"))
  setEvent("UNIT_HEALTH", ns.On("warnings"), "player")
  setEvent("UNIT_POWER_UPDATE", ns.On("warnings"), "player")
  setEvent("UNIT_SPELLCAST_INTERRUPTED", ns.On("interrupts"))
  setEvent("UNIT_INVENTORY_CHANGED", ns.On("weaponBuffs") and (ns.On("buffs") or ns.On("buffFades")))
  if ns.On("xp") then xp() end
  if ns.On("money") then money = GetMoney and GetMoney() end
  if ns.On("skill") then readSkills() end
  if ns.On("hideTracking") then ns.RefreshTracking() end
  paintLowCurve()
end

frame:SetScript("OnEvent", function(_, event, ...)
  if not ns.db then return end
  if event == "COMBAT_TEXT_UPDATE" then
    combatText(...)
  elseif event == "PLAYER_XP_UPDATE" or event == "PLAYER_LEVEL_UP" then
    xp()
  elseif event == "CHAT_MSG_SKILL" then
    skill(...)
  elseif event == "SKILL_LINES_CHANGED" then
    readSkills()
  elseif event == "PLAYER_ENTERING_WORLD" then
    paintLowCurve()
    readSkills()
  elseif event == "CHAT_MSG_LOOT" then
    loot(...)
  elseif event == "PLAYER_MONEY" then
    moneyChange()
  elseif event == "UNIT_HEALTH" then
    warnHealth()
  elseif event == "UNIT_POWER_UPDATE" then
    warnMana()
  elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
    interrupted(...)
  elseif event == "UNIT_INVENTORY_CHANGED" then
    weaponBuffs(...)
  elseif event == "MINIMAP_UPDATE_TRACKING" or event == "PLAYER_ENTERING_WORLD" then
    ns.RefreshTracking()
  elseif event == "UNIT_AURA" then
    lastSelfChange = GetTime()
  end
end)

ns.Listen("ED_LOGIN", ns.SyncNoticeEvents)
ns.Listen("ED_PROFILE", ns.SyncNoticeEvents)
