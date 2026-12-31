-- Pure helpers. No WoW frames. Safe to load from the offline test harness.
local _, ns = ...
ns = ns or {}

local Logic = {}
ns.Logic = Logic

Logic.VERSION = "1.8.0"
Logic.DB_VERSION = 2
Logic.LEARNED_CAP = 256

-- issecretvalue accepts any Lua value and does not throw. Calling it directly
-- avoids a pcall on every hit. A missing function means this is not a secret client.
function Logic.IsSecret(value)
  local check = ns.issecretvalue or issecretvalue
  if check == nil then return false end
  return check(value) and true or false
end

function Logic.Plain(value)
  if Logic.IsSecret(value) then return nil end
  return value
end

function Logic.Copy(value)
  if type(value) ~= "table" then return value end
  local out = {}
  for k, v in pairs(value) do out[k] = Logic.Copy(v) end
  return out
end

function Logic.Clamp(n, lo, hi)
  n = tonumber(n)
  if not n then return lo end
  if n < lo then return lo end
  if n > hi then return hi end
  return n
end

-- Abbreviate only plain numbers. Secret amounts must be shown with SetFormattedText.
function Logic.Abbreviate(amount, mode)
  if Logic.IsSecret(amount) then return nil end
  local n = tonumber(amount)
  if not n then return nil end
  local sign = n < 0 and "-" or ""
  n = math.abs(n)
  mode = mode or "short"
  if mode == "off" or n < 1000 then
    return sign .. tostring(math.floor(n + 0.5))
  end
  if mode == "comma" then
    local s = tostring(math.floor(n + 0.5))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
    return sign .. out
  end
  local div, suffix = 1000, "k"
  if n >= 1000000 then div, suffix = 1000000, "m" end
  local scaled = n / div
  local text
  if scaled >= 100 then
    text = tostring(math.floor(scaled + 0.5))
  elseif scaled >= 10 then
    text = string.format("%.1f", scaled):gsub("%.0$", "")
  else
    text = string.format("%.2f", scaled):gsub("0$", ""):gsub("%.$", "")
  end
  return sign .. text .. suffix
end

function Logic.AmountText(amount, prefix, suffix, mode)
  prefix, suffix = prefix or "", suffix or ""
  if Logic.IsSecret(amount) or amount == nil then
    return nil, prefix .. "%s" .. suffix
  end
  local body = Logic.Abbreviate(amount, mode)
  if not body then return nil, prefix .. "%s" .. suffix end
  return prefix .. body .. suffix
end

function Logic.Shorten(name, mode, limit)
  if Logic.IsSecret(name) or type(name) ~= "string" then return name end
  limit = tonumber(limit) or 16
  if mode == "none" or #name <= limit then return name end
  if mode == "truncate" then
    return name:sub(1, math.max(1, limit - 1)) .. "…"
  end
  -- abbreviate: first letters of words, else prefix
  local letters = {}
  for word in name:gmatch("%S+") do
    letters[#letters + 1] = word:sub(1, 1):upper()
  end
  if #letters >= 2 then return table.concat(letters) end
  return name:sub(1, limit)
end

Logic.SCHOOL = {
  [1] = { name = "Physical", r = 1, g = 1, b = 1 },
  [2] = { name = "Holy", r = 1, g = 0.9, b = 0.5 },
  [4] = { name = "Fire", r = 1, g = 0.5, b = 0.1 },
  [8] = { name = "Nature", r = 0.3, g = 1, b = 0.3 },
  [16] = { name = "Frost", r = 0.5, g = 0.8, b = 1 },
  [32] = { name = "Shadow", r = 0.7, g = 0.5, b = 1 },
  [64] = { name = "Arcane", r = 1, g = 0.5, b = 1 },
}

Logic.SCHOOL_ICON = {
  [2] = "Interface\\Icons\\Spell_Holy_HolyBolt",
  [4] = "Interface\\Icons\\Spell_Fire_FlameBolt",
  [8] = "Interface\\Icons\\Spell_Nature_NatureTouchGrow",
  [16] = "Interface\\Icons\\Spell_Frost_FrostBolt02",
  [32] = "Interface\\Icons\\Spell_Shadow_ShadowBolt",
  [64] = "Interface\\Icons\\Spell_Nature_StarFall",
}

-- v0.7 combat-log line colours. The message text stays unread.
Logic.LINE_COLORS = {
  swing = { 0.9, 0.9, 0.9 },
  shot = { 0.9, 0.7, 0.4 },
  direct = { 1, 0.8, 0.2 },
  tick = { 0.7, 0.5, 1 },
  heal = { 0.3, 1, 0.4 },
  hot = { 0.2, 0.7, 0.7 },
  shield = { 1, 0.5, 0.2 },
  kill = { 1, 0.1, 0.8 },
  dispel = { 0.2, 0.9, 0.9 },
  steal = { 0.9, 0.4, 0.7 },
  dispelFail = { 0.5, 0.5, 0.2 },
  brokeCC = { 0.4, 0.9, 0.2 },
  interrupt = { 1, 0.6, 0.1 },
  auraChat = { 0.4, 0.4, 0.55 },
  castChat = { 0.55, 0.4, 0.4 },
  environmental = { 0.6, 0.35, 0.2 },
}

Logic.LINE_KINDS = {
  SWING_DAMAGE = "swing", SWING_MISSED = "swing",
  RANGE_DAMAGE = "shot", RANGE_MISSED = "shot",
  SPELL_DAMAGE = "direct", SPELL_MISSED = "direct",
  SPELL_PERIODIC_DAMAGE = "tick", SPELL_PERIODIC_MISSED = "tick",
  SPELL_HEAL = "heal", SPELL_PERIODIC_HEAL = "hot",
  PARTY_KILL = "kill",
  DAMAGE_SHIELD = "shield", DAMAGE_SHIELD_MISSED = "shield",
  SPELL_DISPEL = "dispel", SPELL_STOLEN = "steal", SPELL_DISPEL_FAILED = "dispelFail",
  SPELL_AURA_BROKEN_SPELL = "brokeCC", SPELL_INTERRUPT = "interrupt",
  SPELL_AURA_APPLIED = "auraChat", SPELL_CAST_SUCCESS = "castChat",
  ENVIRONMENTAL_DAMAGE = "environmental",
}

local COLOR_KINDS = {
  "swing", "shot", "direct", "tick", "heal", "hot", "shield", "kill",
  "dispel", "steal", "dispelFail", "brokeCC", "interrupt",
  "auraChat", "castChat", "environmental",
}

function Logic.KindOfColor(r, g, b)
  if Logic.IsSecret(r) or Logic.IsSecret(g) or Logic.IsSecret(b) then return nil end
  if r == nil or g == nil or b == nil then return nil end
  for i = 1, #COLOR_KINDS do
    local kind = COLOR_KINDS[i]
    local c = Logic.LINE_COLORS[kind]
    if math.abs(r - c[1]) < 0.02 and math.abs(g - c[2]) < 0.02 and math.abs(b - c[3]) < 0.02 then
      return kind
    end
  end
  return nil
end

function Logic.ParseBlacklist(text)
  local list = {}
  if type(text) ~= "string" then return list end
  for line in (text .. "\n"):gmatch("(.-)\n") do
    line = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    line = line:match("^%s*(.-)%s*$") or ""
    if line ~= "" then
      local id, name = line:match("^(%d+)%s*%-%-%s*(.+)$")
      if id then
        list[tonumber(id)] = true
        if name and name ~= "" then list[name:lower()] = true end
      elseif line:match("^%d+$") then
        list[tonumber(line)] = true
      else
        local onlyId = line:match("^(%d+)")
        local onlyName = line:match("%-%-%s*(.+)$")
        if onlyId and onlyName then
          list[tonumber(onlyId)] = true
          list[onlyName:lower()] = true
        else
          list[line:lower()] = true
        end
      end
    end
  end
  return list
end

function Logic.Blacklisted(list, name, spellId)
  if type(list) ~= "table" then return false end
  if spellId and not Logic.IsSecret(spellId) and list[spellId] then return true end
  if type(name) == "string" and not Logic.IsSecret(name) and list[name:lower()] then return true end
  return false
end

-- Minimum filters only apply when the amount is readable. A secret amount is shown.
function Logic.BelowMin(amount, minimum)
  minimum = tonumber(minimum) or 0
  if minimum <= 0 then return false end
  if Logic.IsSecret(amount) then return false end
  local n = tonumber(amount)
  if not n then return false end
  return n < minimum
end

function Logic.CanMerge(prev, entry, window)
  if not prev or not entry then return false end
  if prev.side ~= entry.side then return false end
  if prev.mergeKey == nil or prev.mergeKey ~= entry.mergeKey then return false end
  if Logic.IsSecret(prev.amount) or Logic.IsSecret(entry.amount) then return false end
  local a, b = tonumber(prev.amount), tonumber(entry.amount)
  if not a or not b then return false end
  local dt = (entry.time or 0) - (prev.time or 0)
  return dt >= 0 and dt <= (window or 1.5)
end

function Logic.MergeInto(prev, entry)
  prev.amount = (tonumber(prev.amount) or 0) + (tonumber(entry.amount) or 0)
  prev.count = (prev.count or 1) + 1
  prev.time = entry.time
  prev.stamp = entry.stamp or prev.stamp
  if entry.crit then prev.crit = true end
  return prev
end

-- Count-only merge for secret tick amounts. The amount is left unread.
function Logic.CanMergeCount(prev, entry, window)
  if not prev or not entry then return false end
  if prev.side ~= entry.side then return false end
  if prev.mergeKey == nil or prev.mergeKey ~= entry.mergeKey then return false end
  if not (Logic.IsSecret(prev.amount) or Logic.IsSecret(entry.amount)) then return false end
  local dt = (entry.time or 0) - (prev.time or 0)
  return dt >= 0 and dt <= (window or 1.5)
end

function Logic.MergeCount(prev, entry)
  prev.count = (prev.count or 1) + 1
  prev.time = entry.time
  prev.stamp = entry.stamp or prev.stamp
  if entry.crit then prev.crit = true end
  return prev
end

local function plainText(v)
  if v == nil or Logic.IsSecret(v) or type(v) ~= "string" or v == "" then return nil end
  return v
end

-- Extra row words. Each flag is off unless the profile turns it on.
function Logic.RowBits(entry, profile)
  local bits = {}
  if not entry or not profile then return bits end
  if profile.petMark and entry.pet then bits[#bits + 1] = "Pet" end
  if profile.spellNames then
    local name = plainText(entry.name)
    if name then bits[#bits + 1] = name end
  end
  if profile.targetNames and entry.side == "right" then
    local who = plainText(entry.who)
    if who then bits[#bits + 1] = who end
  end
  if profile.incomingSchool and entry.side == "left" and entry.key ~= "heal" then
    local school = entry.school
    if school and not Logic.IsSecret(school) and Logic.SCHOOL[school] and school ~= 1 then
      bits[#bits + 1] = Logic.SCHOOL[school].name
    end
  end
  if profile.flagWords and entry.flag and not Logic.IsSecret(entry.flag) then
    if entry.flag == "CRUSHING" then bits[#bits + 1] = "Crushing"
    elseif entry.flag == "GLANCING" then bits[#bits + 1] = "Glancing" end
  end
  return bits
end

function Logic.JoinBits(bits)
  if not bits or #bits == 0 then return "" end
  return table.concat(bits, " ")
end

function Logic.HistoryPush(history, entry, cap)
  table.insert(history, 1, entry)
  cap = cap or 400
  while #history > cap do history[#history] = nil end
  return history
end

-- Drop remembered schools once the saved table grows past the cap.
-- Entries that never reached two votes go first, then the rest in id order.
function Logic.CapLearned(learned, cap)
  if type(learned) ~= "table" then return learned end
  cap = cap or Logic.LEARNED_CAP
  local ids, n = {}, 0
  for id in pairs(learned) do
    n = n + 1
    ids[n] = id
  end
  if n <= cap then return learned end
  table.sort(ids, function(a, b)
    local sa = learned[a] and learned[a].school and 1 or 0
    local sb = learned[b] and learned[b].school and 1 or 0
    if sa ~= sb then return sa < sb end
    return tostring(a) < tostring(b)
  end)
  for i = 1, n - cap do learned[ids[i]] = nil end
  return learned
end

function Logic.HistorySearch(history, query)
  local hits = {}
  if type(query) ~= "string" or query == "" then
    for i = 1, #history do hits[i] = history[i] end
    return hits
  end
  local q = query:lower()
  for i = 1, #history do
    local e = history[i]
    local blob = table.concat({
      tostring(e.stamp or ""),
      tostring(Logic.Plain(e.name) or ""),
      tostring(Logic.Plain(e.who) or ""),
      tostring(e.word or ""),
      tostring(e.kind or ""),
      tostring(e.side or ""),
      tostring(Logic.Plain(e.amount) or ""),
    }, " "):lower()
    if blob:find(q, 1, true) then hits[#hits + 1] = e end
  end
  return hits
end

function Logic.ExportLine(entry)
  local amount = Logic.Plain(entry.amount)
  local shown = entry.word
  if not shown then
    if amount ~= nil then
      shown = Logic.Abbreviate(amount, "off") or tostring(amount)
    else
      shown = "?"
    end
  end
  local bits = { entry.stamp or "", entry.side or "", shown }
  local name = Logic.Plain(entry.name)
  local who = Logic.Plain(entry.who)
  if name then bits[#bits + 1] = name end
  if who then bits[#bits + 1] = who end
  if entry.crit then bits[#bits + 1] = "crit" end
  return table.concat(bits, "\t")
end

function Logic.ExportHistory(history)
  local lines = { "time\tside\tvalue\tname\twho\tflags" }
  for i = #history, 1, -1 do
    lines[#lines + 1] = Logic.ExportLine(history[i])
  end
  return table.concat(lines, "\n")
end

function Logic.DeathSentence(kill)
  if not kill then return "You died." end
  -- Secret fields are left for the widget to draw. This helper only joins plain text.
  if Logic.IsSecret(kill.name) or Logic.IsSecret(kill.who) or Logic.IsSecret(kill.amount)
      or Logic.IsSecret(kill.word) then
    return nil
  end
  local spell = Logic.Plain(kill.name) or Logic.Plain(kill.word) or "a hit"
  local who = Logic.Plain(kill.who)
  local amount = Logic.Plain(kill.amount)
  local school = kill.school and not Logic.IsSecret(kill.school)
    and Logic.SCHOOL[kill.school] and Logic.SCHOOL[kill.school].name
  local head = who and ("Killed by " .. who .. "'s " .. spell) or ("Killed by " .. spell)
  if amount then
    head = head .. " (" .. Logic.Abbreviate(amount, "comma")
    if school then head = head .. " " .. school end
    head = head .. ")"
  elseif school then
    head = head .. " (" .. school .. ")"
  end
  return head
end

function Logic.Remain(endsAt, now)
  if Logic.IsSecret(endsAt) or Logic.IsSecret(now) then return nil end
  local ends, t = tonumber(endsAt), tonumber(now)
  if not ends or not t then return nil end
  local left = ends - t
  if left < 0 then return 0 end
  return left
end

function Logic.MeterText(amount, mode)
  if amount == nil then return nil, nil end
  if Logic.IsSecret(amount) then return nil, "%s" end
  local text = Logic.Abbreviate(amount, mode or "short")
  if not text then return nil, "%s" end
  return text, nil
end

function Logic.DefaultProfile()
  return {
    rows = 12,
    rowHeight = 20,
    width = 280,
    userWidth = false,
    scale = 1,
    alpha = 0.5,
    locked = false,
    hideTab = false,
    fade = true,
    fadeTime = 12,
    fadeFrame = false,
    fontSize = 12,
    font = "Fonts\\FRIZQT__.TTF",
    outline = "",
    timestamps = false,
    abbreviate = "short",
    flip = false,
    tooltips = true,
    tooltipStamp = true,
    clickThrough = false,
    minimap = true,
    minimapAngle = 200,
    theme = "graphite",
    -- v0.7 toggles, kept under the same names where they still fit
    buffs = true,
    debuffs = true,
    buffFades = true,
    debuffFades = true,
    xp = true,
    combat = true,
    summary = true,
    filter = true,
    colors = true,
    incoming = true,
    outgoing = true,
    heals = true,
    misses = true,
    crits = true,
    pet = true,
    power = true,
    honor = true,
    reputation = true,
    skill = true,
    loot = false,
    money = false,
    kills = true,
    interrupts = true,
    warnings = true,
    merge = true,
    mergeWindow = 1.5,
    highHits = true,
    deathRecap = true,
    deathAuto = true,
    sct = false,
    schoolColors = true,
    spellIcons = true,
    healerNames = true,
    spellNames = true,
    targetNames = false,
    incomingSchool = true,
    petMark = true,
    mergeSecret = true,
    lastFight = true,
    flagWords = false,
    longBlacklist = true,
    periodPanel = false,
    periodEnemies = true,
    periodAllies = true,
    periodPlayer = true,
    periodSelf = true,
    periodOnlyTarget = false,
    periodClicks = true,
    periodHealth = true,
    periodTime = true,
    periodWarn = true,
    periodMissing = true,
    periodMark = false,
    periodLocked = false,
    periodRows = 8,
    periodIcon = 16,
    periodBackground = true,
    periodOpacity = 0.9,
    liveMeter = false,
    deathHistory = false,
    deathNotes = true,
    deathAdvice = false,
    deathHideRez = true,
    deathSound = false,
    deathDuel = false,
    deathSize = 1,
    deathOpacity = 0.94,
    segmentSave = false,
    segmentMenu = false,
    segmentReview = false,
    segmentReplay = false,
    segmentBattleground = true,
    segmentCullOrdinary = false,
    segmentCullWorld = false,
    segmentKeepBestWipe = true,
    segmentHoldBoss = true,
    segmentClearLogout = false,
    segmentClearRaidBoss = true,
    segmentClearMythic = true,
    segmentClearBG = true,
    segmentMixAll = true,
    segmentMixDungeonBoss = true,
    segmentMixDungeonTrash = true,
    segmentMixRaidBoss = true,
    segmentMixRaidTrash = true,
    minDamage = 0,
    minHeal = 0,
    minPower = 0,
    historyCap = 400,
    blacklistText = "",
    nameShorten = "none",
    nameLimit = 16,
    lowHealth = 35,
    lowMana = 20,
    -- Classic feed polish. Specs that name a default keep that default.
    keepRecords = true,
    pauseFadeCombat = true,
    deathRow = true,
    killVictim = true,
    summaryHover = true,
    powerTypeName = true,
    weaponBuffs = true,
    scrollButtons = true,
    staggerFade = true,
    hoverHighlight = true,
    tooltipAnchor = "right",
    tabHover = false,
    historyIcon = true,
    altShortcuts = true,
    colorOverrides = {},
    schoolOverrides = {},
    -- New 1.6.0 features. Each starts off.
    swingTimer = false,
    swingLocked = false,
    swingRangeTint = false,
    procAlerts = false,
    procSwordSpec = true,
    procWeapon = true,
    procRiposte = true,
    procCooldown = true,
    fightExtras = false,
    farmStats = false,
    farmWindow = true,
    rogueUpkeep = false,
    soundCues = false,
    soundCrit = true,
    soundKill = true,
    soundInterrupt = true,
    soundProc = true,
    soundLowHealth = true,
    soundCombat = true,
    soundCritKit = 8959,
    soundKillKit = 8959,
    soundInterruptKit = 856,
    soundProcKit = 857,
    soundLowHealthKit = 8959,
    soundCombatKit = 850,
    shareFight = false,
    -- FSCT-inspired 1.6.0 features. Each starts off unless the spec uses an existing switch.
    hoverWho = false,
    incomingCC = false,
    crowdControl = false,
    crowdSound = false,
    crowdLook = "feed",
    procTracker = false,
    procTrackerLocked = false,
    procIconSize = 28,
    procSpellChanges = false,
    markUnsure = false,
    othersHits = "hidden",
    partialAmounts = false,
    dispelNotices = false,
    breakCC = false,
    ccResisted = false,
    interruptLockout = false,
    hideTracking = false,
    feedLayout = "list",
    titleStrip = "show",
    joinGains = false,
    pinned = { "deathRecap", "summary", "filter" },
    -- 1.7.0 layout, frames, and display. Linked scroll is the default.
    scrollMode = "linked",
    columnOrder = { "incoming", "outgoing", "events" },
    columnWidths = { incoming = 0.34, outgoing = 0.33, events = 0.33 },
    eventColumn = {},
    debugLog = false,
    columnWidthEdit = true,
    layoutButton = true,
    resizeReadout = true,
    profileShare = true,
    sharePositions = false,
    frames = {},
    rowSpacing = 0,
    iconSize = 16,
    barTexture = "flat",
    borderStyle = "line",
    frameStyle = {},
  }
end

local function fill(dst, src)
  for k, v in pairs(src) do
    if dst[k] == nil then
      dst[k] = Logic.Copy(v)
    elseif type(v) == "table" and type(dst[k]) == "table" and k ~= "pinned" then
      fill(dst[k], v)
    end
  end
  return dst
end

-- A saved width other than the 280 px default is a choice the player already made.
-- Widths below 280 stay as saved, including in three-column mode.
local function keepChosenWidth(profile)
  if type(profile) ~= "table" then return end
  local w = tonumber(profile.width)
  if w and w ~= 280 then profile.userWidth = true end
end

local function adoptProfileDb(db)
  fill(db.profiles.shared, Logic.DefaultProfile())
  keepChosenWidth(db.profiles.shared)
  for _, profile in pairs(db.profiles) do
    if type(profile) == "table" then
      fill(profile, Logic.DefaultProfile())
      keepChosenWidth(profile)
    end
  end
  db.profileMode = db.profileMode or "shared"
  db.charChoice = db.charChoice or {}
  if db.learned then Logic.CapLearned(db.learned) end
  db.minimap = db.minimap or { hide = false, minimapPos = db.profiles.shared.minimapAngle or 200 }
  if db.periodPos and db.profiles.shared.periodPos == nil then
    db.profiles.shared.periodPos = Logic.Copy(db.periodPos)
  end
  if db.segments ~= nil and type(db.segments) ~= "table" then
    db.segments = nil
    db.segmentsReset = true
  end
  Logic.MigrateFrames(db)
  db.dbVersion = Logic.DB_VERSION
  return db
end

-- Accepts a fresh table, a 1.0/1.5/1.6 profile db, or a v0.7 flat EavesDropForeverDB.
function Logic.Migrate(db)
  db = type(db) == "table" and db or {}
  if type(db.profiles) == "table" and db.profiles.shared then
    return adoptProfileDb(db)
  end

  local profile = Logic.DefaultProfile()
  local map = {
    "rows", "scale", "alpha", "buffs", "xp", "combat", "summary",
    "locked", "filter", "colors",
  }
  for _, key in ipairs(map) do
    if db[key] ~= nil then profile[key] = db[key] end
  end
  -- v0.7 treated nil filter/colors as on
  if db.rows or db.scale or db.alpha or db.buffs ~= nil or db.learned then
    if db.filter == nil then profile.filter = true end
    if db.colors == nil then profile.colors = true end
  end

  local out = {
    dbVersion = Logic.DB_VERSION,
    profileMode = "shared",
    profiles = { shared = profile },
    charChoice = {},
    learned = Logic.CapLearned(db.learned),
    minimap = db.minimap or { hide = false, minimapPos = profile.minimapAngle or 200 },
    backup = db.backup,
    pos = db.pos,
    migratedFrom = (db.rows or db.learned or db.pos) and "0.7" or nil,
  }
  return Logic.MigrateFrames(out)
end

function Logic.ActiveProfile(db, charKey)
  if db.profileMode == "character" and charKey and db.profiles[charKey] then
    return db.profiles[charKey]
  end
  local choice = charKey and db.charChoice and db.charChoice[charKey]
  if choice and db.profiles[choice] then return db.profiles[choice] end
  return db.profiles.shared
end

function Logic.FeatureOn(profile, key)
  if not profile then return false end
  local v = profile[key]
  if v == nil then
    local d = Logic.DefaultProfile()
    return d[key] and true or false
  end
  return v and true or false
end

Logic.POWER_NAMES = {
  MANA = "Mana", RAGE = "Rage", FOCUS = "Focus", ENERGY = "Energy",
  COMBO_POINTS = "Combo points", RUNES = "Runes", RUNIC_POWER = "Runic power",
  SOUL_SHARDS = "Soul shards", LUNAR_POWER = "Astral power", HOLY_POWER = "Holy power",
  MAELSTROM = "Maelstrom", CHI = "Chi", INSANITY = "Insanity",
  ARCANE_CHARGES = "Arcane charges", FURY = "Fury", PAIN = "Pain", ESSENCE = "Essence",
}

Logic.POWER_BY_ID = {
  [0] = "Mana", [1] = "Rage", [2] = "Focus", [3] = "Energy",
  [4] = "Combo points", [5] = "Runes", [6] = "Runic power",
}

function Logic.PowerLabel(powerType, token)
  if Logic.IsSecret(powerType) or Logic.IsSecret(token) then return nil end
  if type(token) == "string" and Logic.POWER_NAMES[token] then
    return Logic.POWER_NAMES[token]
  end
  local id = tonumber(powerType)
  if id and Logic.POWER_BY_ID[id] then return Logic.POWER_BY_ID[id] end
  return nil
end

function Logic.FadeAlpha(age, fadeTime, rowIndex, staggered, paused)
  if paused then return 1 end
  fadeTime = tonumber(fadeTime) or 12
  age = tonumber(age) or 0
  local startAt = fadeTime
  if staggered then
    local idx = math.max(1, tonumber(rowIndex) or 1)
    startAt = math.max(1, fadeTime - (idx - 1) * 2)
  end
  if age <= startAt then return 1 end
  return math.max(0.15, 1 - (age - startAt) / 6)
end

function Logic.RecordBucket(side, heal, crit)
  local dir = (side == "left") and "in" or "out"
  local kind = heal and "heal" or "damage"
  local hit = crit and "crit" or "normal"
  return dir .. ":" .. kind .. ":" .. hit
end

function Logic.ConsiderRecord(store, key, amount, stamp)
  if type(store) ~= "table" or type(key) ~= "string" then return false end
  if Logic.IsSecret(amount) then return false end
  local n = tonumber(amount)
  if not n or n <= 0 then return false end
  local prev = store[key]
  if prev and prev.amount and n <= prev.amount then return false end
  store[key] = { amount = n, stamp = stamp }
  return true
end

function Logic.SummaryTip(fight, elapsed, hidden)
  local lines = {}
  elapsed = math.max(1, tonumber(elapsed) or 1)
  lines[#lines + 1] = "Fight length " .. tostring(math.floor(elapsed + 0.5)) .. "s"
  if hidden or not fight or fight.plain == false then
    lines[#lines + 1] = "Totals were hidden this fight."
    return lines
  end
  local function rate(total)
    total = tonumber(total) or 0
    return (Logic.Abbreviate(total, "short") or "0")
      .. "  (" .. (Logic.Abbreviate(total / elapsed, "short") or "0") .. "/s)"
  end
  lines[#lines + 1] = "Incoming damage  " .. rate(fight.din)
  lines[#lines + 1] = "Incoming healing  " .. rate(fight.hin)
  lines[#lines + 1] = "Outgoing healing  " .. rate(fight.hout)
  lines[#lines + 1] = "Outgoing damage  " .. rate(fight.dout)
  return lines
end

function Logic.ShareLine(fight)
  if not fight then return nil, "empty" end
  if fight.plain == false or fight.hidden then return nil, "secret" end
  local name = fight.name or "Fight"
  if Logic.IsSecret(name) then return nil, "secret" end
  local dur = math.max(1, (fight.stop or 0) - (fight.start or 0))
  if fight.elapsed then dur = math.max(1, fight.elapsed) end
  local dmg = fight.damage or fight.dout
  if Logic.IsSecret(dmg) then return nil, "secret" end
  dmg = tonumber(dmg) or 0
  local dps = dmg / dur
  local top = {}
  local spells = fight.spells or {}
  local list = {}
  for _, sp in pairs(spells) do
    if type(sp) == "table" and not Logic.IsSecret(sp.total) and not Logic.IsSecret(sp.name) then
      list[#list + 1] = sp
    end
  end
  table.sort(list, function(a, b) return (tonumber(a.total) or 0) > (tonumber(b.total) or 0) end)
  for i = 1, math.min(3, #list) do
    local sp = list[i]
    top[#top + 1] = tostring(sp.name or "Spell") .. " " .. (Logic.Abbreviate(sp.total, "short") or "0")
  end
  local line = string.format("%s  %ds  %s dmg  %s dps",
    tostring(name), math.floor(dur + 0.5),
    Logic.Abbreviate(dmg, "short") or "0",
    Logic.Abbreviate(dps, "short") or "0")
  if #top > 0 then line = line .. "  |  " .. table.concat(top, ", ") end
  return line
end

function Logic.FarmRates(gold, xp, seconds)
  seconds = math.max(1, tonumber(seconds) or 1)
  local hours = seconds / 3600
  gold = tonumber(gold) or 0
  xp = tonumber(xp) or 0
  return {
    goldPerHour = gold / hours,
    xpPerHour = xp / hours,
  }
end

function Logic.MoneyText(copper)
  if Logic.IsSecret(copper) then return nil end
  local n = math.floor(tonumber(copper) or 0)
  local gold = math.floor(n / 10000)
  local silver = math.floor((n % 10000) / 100)
  local cop = n % 100
  local bits = {}
  if gold > 0 then bits[#bits + 1] = gold .. "g" end
  if silver > 0 then bits[#bits + 1] = silver .. "s" end
  if cop > 0 or #bits == 0 then bits[#bits + 1] = cop .. "c" end
  return table.concat(bits, " ")
end

function Logic.TimeToLevel(xp, xpMax, xpPerHour)
  xp, xpMax, xpPerHour = tonumber(xp), tonumber(xpMax), tonumber(xpPerHour)
  if not xp or not xpMax or not xpPerHour or xpPerHour <= 0 then return nil end
  local left = xpMax - xp
  if left <= 0 then return 0 end
  return left / xpPerHour * 3600
end

Logic.THEMES = {
  graphite = { bg = { 0.07, 0.07, 0.08, 0.96 }, panel = { 0.12, 0.12, 0.13, 1 }, accent = { 0.78, 0.78, 0.8 }, text = { 0.92, 0.92,
    0.93 } },
  ember = { bg = { 0.09, 0.05, 0.04, 0.96 }, panel = { 0.16, 0.08, 0.05, 1 }, accent = { 0.95, 0.48, 0.16 }, text = { 0.98, 0.93, 0.88 } },
  moonwell = { bg = { 0.04, 0.06, 0.1, 0.96 }, panel = { 0.07, 0.1, 0.16, 1 }, accent = { 0.35, 0.58, 0.95 }, text = { 0.9, 0.94, 1 } },
  frost = { bg = { 0.05, 0.08, 0.1, 0.96 }, panel = { 0.08, 0.13, 0.16, 1 }, accent = { 0.55, 0.82, 0.9 }, text = { 0.9, 0.96, 0.98 } },
  grove = { bg = { 0.05, 0.08, 0.05, 0.96 }, panel = { 0.08, 0.13, 0.08, 1 }, accent = { 0.45, 0.78, 0.42 }, text = { 0.9, 0.96, 0.9 } },
  dusk = { bg = { 0.08, 0.05, 0.1, 0.96 }, panel = { 0.13, 0.08, 0.16, 1 }, accent = { 0.72, 0.52, 0.9 }, text = { 0.95, 0.9, 0.98 } },
  brass = { bg = { 0.08, 0.07, 0.04, 0.96 }, panel = { 0.14, 0.11, 0.06, 1 }, accent = { 0.86, 0.7, 0.32 }, text = { 0.97, 0.94, 0.86 } },
}

Logic.THEME_ORDER = { "graphite", "ember", "moonwell", "frost", "grove", "dusk", "brass" }

Logic.FRAME_BOUNDS = {
  feed = { minW = 200, minH = 80, maxW = 780, maxH = 640 },
  period = { minW = 180, minH = 60, maxW = 520, maxH = 480 },
  swing = { minW = 120, minH = 36, maxW = 360, maxH = 140 },
  tracker = { minW = 80, minH = 28, maxW = 420, maxH = 120 },
  ccwarn = { minW = 160, minH = 40, maxW = 480, maxH = 280 },
  loc = { minW = 160, minH = 40, maxW = 420, maxH = 220 },
  history = { minW = 280, minH = 180, maxW = 780, maxH = 640 },
  review = { minW = 320, minH = 220, maxW = 900, maxH = 720 },
  replay = { minW = 320, minH = 220, maxW = 900, maxH = 720 },
  records = { minW = 260, minH = 180, maxW = 720, maxH = 600 },
  death = { minW = 300, minH = 220, maxW = 820, maxH = 760 },
  farm = { minW = 180, minH = 120, maxW = 480, maxH = 400 },
  share = { minW = 260, minH = 90, maxW = 640, maxH = 280 },
  segments = { minW = 240, minH = 160, maxW = 640, maxH = 560 },
  options = { minW = 420, minH = 320, maxW = 900, maxH = 760 },
}

Logic.EVENT_TYPES = {
  "incomingHit", "incomingHeal", "outgoingHit", "outgoingHeal",
  "buff", "debuff", "power", "xp", "reputation", "honor", "loot",
  "money", "skill", "level", "combat", "summary", "death", "misc",
}

local DEFAULT_COLUMN = {
  incomingHit = "incoming", incomingHeal = "incoming", buff = "incoming",
  debuff = "incoming", power = "incoming",
  outgoingHit = "outgoing", outgoingHeal = "outgoing",
  xp = "events", reputation = "events", honor = "events", loot = "events",
  money = "events", skill = "events", level = "events", combat = "events",
  summary = "events", death = "events", misc = "events",
}

function Logic.Theme(name)
  return Logic.THEMES[name] or Logic.THEMES.graphite
end

function Logic.ClampSize(w, h, bounds)
  bounds = bounds or Logic.FRAME_BOUNDS.feed
  w = Logic.Clamp(w, bounds.minW, bounds.maxW)
  h = Logic.Clamp(h, bounds.minH, bounds.maxH)
  return w, h
end

function Logic.NormalizeWidths(widths, order)
  order = order or { "incoming", "outgoing", "events" }
  widths = type(widths) == "table" and widths or {}
  local sum = 0
  local out = {}
  for i = 1, #order do
    local key = order[i]
    local n = tonumber(widths[key]) or (1 / #order)
    if n < 0.12 then n = 0.12 end
    out[key] = n
    sum = sum + n
  end
  if sum <= 0 then sum = 1 end
  for i = 1, #order do
    out[order[i]] = out[order[i]] / sum
  end
  return out
end

function Logic.CursorRel(cursorX, scale, left, width, pad)
  scale = tonumber(scale) or 1
  if scale == 0 then scale = 1 end
  left = tonumber(left) or 0
  width = math.max(1, tonumber(width) or 1)
  pad = tonumber(pad) or 0
  local content = math.max(1, width - pad * 2)
  return ((tonumber(cursorX) or 0) / scale - left - pad) / content
end

-- Move one divider so it sits at `rel` of the content width.
-- Divider 1 sets the first column. Divider 2 keeps the first column and sets the second.
function Logic.MoveDivider(widths, order, divider, rel, minFrac)
  order = order or { "incoming", "outgoing" }
  minFrac = tonumber(minFrac) or 0.12
  widths = Logic.NormalizeWidths(widths, order)
  rel = tonumber(rel) or 0.5
  local n = #order
  if divider == 1 then
    local maxRel = 1 - minFrac * (n - 1)
    if rel < minFrac then rel = minFrac end
    if rel > maxRel then rel = maxRel end
    local rest = 1 - rel
    local oldRest = 0
    for i = 2, n do oldRest = oldRest + widths[order[i]] end
    widths[order[1]] = rel
    if oldRest <= 0 then oldRest = 1 end
    for i = 2, n do
      widths[order[i]] = rest * (widths[order[i]] / oldRest)
    end
  elseif divider == 2 and n >= 3 then
    local first = widths[order[1]]
    local minRel = first + minFrac
    local maxRel = 1 - minFrac
    if rel < minRel then rel = minRel end
    if rel > maxRel then rel = maxRel end
    widths[order[2]] = rel - first
    widths[order[3]] = 1 - rel
  end
  return widths
end

-- Set one column's share, keep every column at least minFrac, and renormalize.
function Logic.SetColumnShare(widths, order, key, share, minFrac)
  order = order or { "incoming", "outgoing", "events" }
  minFrac = tonumber(minFrac) or 0.12
  widths = Logic.NormalizeWidths(widths, order)
  local n = #order
  local maxShare = 1 - minFrac * (n - 1)
  share = tonumber(share) or widths[key] or (1 / n)
  if share < minFrac then share = minFrac end
  if share > maxShare then share = maxShare end
  local rest = 1 - share
  local oldRest = 0
  for i = 1, n do
    if order[i] ~= key then oldRest = oldRest + widths[order[i]] end
  end
  if oldRest <= 0 then oldRest = 1 end
  local out = {}
  for i = 1, n do
    local name = order[i]
    if name == key then
      out[name] = share
    else
      out[name] = rest * (widths[name] / oldRest)
    end
  end
  return Logic.NormalizeWidths(out, order)
end

function Logic.DefaultColumn(kind)
  return DEFAULT_COLUMN[kind] or "events"
end

function Logic.ColumnPixels(total, widths, order)
  widths = Logic.NormalizeWidths(widths, order)
  order = order or { "incoming", "outgoing", "events" }
  total = math.max(1, tonumber(total) or 1)
  local px, used = {}, 0
  for i = 1, #order do
    local key = order[i]
    local w = (i == #order) and (total - used) or math.floor(total * widths[key] + 0.5)
    if w < 24 then w = 24 end
    px[key] = w
    used = used + w
  end
  return px
end

function Logic.EventType(entry)
  if type(entry) ~= "table" then return "misc" end
  if entry.deathRow then return "death" end
  if entry.summary then return "summary" end
  local key = entry.colorKey
  if key == "buff" then return "buff" end
  if key == "debuff" then return "debuff" end
  if key == "power" then return "power" end
  if key == "xp" then return "xp" end
  if key == "rep" then return "reputation" end
  if key == "honor" then return "honor" end
  if key == "loot" then return "loot" end
  if key == "money" then return "money" end
  if key == "skill" then return "skill" end
  if entry.word and type(entry.word) == "string" and not Logic.IsSecret(entry.word) then
    if entry.word:find("Combat", 1, true) then return "combat" end
    if entry.word:find("^Level ") then return "level" end
  end
  if entry.side == "left" then
    if entry.key == "heal" then return "incomingHeal" end
    return "incomingHit"
  end
  if entry.side == "right" then
    if entry.key == "heal" then return "outgoingHeal" end
    return "outgoingHit"
  end
  return "misc"
end

function Logic.ColumnFor(entry, profile)
  local kind = Logic.EventType(entry)
  local map = profile and profile.eventColumn
  local chosen = map and map[kind]
  if chosen == "incoming" or chosen == "outgoing" or chosen == "events" then
    return chosen
  end
  return DEFAULT_COLUMN[kind] or "events"
end

function Logic.SafeText(value)
  if value == nil or Logic.IsSecret(value) then return nil end
  return tostring(value)
end

function Logic.ScrollClamp(offset, length, visible)
  offset = math.floor(tonumber(offset) or 0)
  length = math.max(0, math.floor(tonumber(length) or 0))
  visible = math.max(1, math.floor(tonumber(visible) or 1))
  local maxOff = math.max(0, length - visible)
  if offset < 0 then return 0 end
  if offset > maxOff then return maxOff end
  return offset
end

function Logic.LinkedRow(history, index, offset)
  if type(history) ~= "table" then return nil end
  index = math.floor(tonumber(index) or 0)
  offset = math.floor(tonumber(offset) or 0)
  return history[index + offset]
end

function Logic.IndependentSlice(list, visible, offset)
  local out = {}
  if type(list) ~= "table" then return out end
  visible = math.max(1, math.floor(tonumber(visible) or 1))
  offset = Logic.ScrollClamp(offset, #list, visible)
  for i = 1, visible do out[i] = list[i + offset] end
  return out
end

function Logic.NewerCount(offset)
  offset = math.floor(tonumber(offset) or 0)
  if offset < 0 then return 0 end
  return offset
end

function Logic.MigrateFrames(db)
  if type(db) ~= "table" or type(db.profiles) ~= "table" then return db end
  local shared = db.profiles.shared
  if type(shared) ~= "table" then return db end
  shared.frames = shared.frames or {}
  local function take(id, pos, size)
    if shared.frames[id] then return end
    if type(pos) ~= "table" and type(size) ~= "table" then return end
    shared.frames[id] = {
      point = pos and pos[1], rel = pos and pos[2], x = pos and pos[3], y = pos and pos[4],
      w = size and size[1], h = size and size[2],
    }
  end
  take("feed", db.pos)
  take("period", shared.periodPos or db.periodPos)
  take("swing", db.swingPos)
  take("tracker", db.trackerPos, db.trackerSize)
  return db
end

function Logic.ResizeRows(height, rowHeight, spacing, chrome)
  rowHeight = math.max(10, tonumber(rowHeight) or 20)
  spacing = math.max(0, tonumber(spacing) or 0)
  chrome = math.max(0, tonumber(chrome) or 22)
  height = math.max(rowHeight + chrome, tonumber(height) or 0)
  local n = math.floor((height - chrome) / (rowHeight + spacing))
  if n < 5 then n = 5 end
  if n > 30 then n = 30 end
  return n
end

Logic.PROFILE_MAX = 100000
Logic.PROFILE_DEPTH = 8

local NUMBER_RANGE = {
  rows = { 5, 30 }, rowHeight = { 14, 28 }, width = { 200, 780 },
  scale = { 0.6, 1.6 }, alpha = { 0, 1 }, fontSize = { 9, 18 },
  fadeTime = { 3, 40 }, minDamage = { 0, 500 }, minHeal = { 0, 500 },
  minPower = { 0, 200 }, mergeWindow = { 0.4, 4 }, lowHealth = { 10, 60 },
  lowMana = { 5, 50 }, historyCap = { 50, 800 }, rowSpacing = { 0, 8 },
  iconSize = { 10, 28 }, periodRows = { 3, 12 }, periodIcon = { 10, 28 },
  procIconSize = { 16, 48 }, periodOpacity = { 0.2, 1 }, deathSize = { 0.7, 1.4 },
  deathOpacity = { 0.3, 1 }, nameLimit = { 4, 40 }, minimapAngle = { -360, 360 },
  feedHeight = { 80, 640 },
  soundCritKit = { 1, 20000 }, soundKillKit = { 1, 20000 }, soundInterruptKit = { 1, 20000 },
  soundProcKit = { 1, 20000 }, soundLowHealthKit = { 1, 20000 }, soundCombatKit = { 1, 20000 },
}

local STRING_CHOICE = {
  abbreviate = { short = true, comma = true, off = true },
  nameShorten = { none = true, truncate = true, abbreviate = true },
  tooltipAnchor = { right = true, left = true, above = true, below = true, cursor = true },
  crowdLook = { feed = true, box = true },
  feedLayout = { list = true, columns = true, three = true },
  titleStrip = { show = true, hover = true, hide = true },
  scrollMode = { linked = true, independent = true },
  barTexture = { flat = true, shaded = true },
  borderStyle = { line = true, soft = true },
  othersHits = { hidden = true, grey = true },
  theme = { graphite = true, ember = true, moonwell = true, frost = true, grove = true, dusk = true, brass = true },
  outline = { [""] = true, OUTLINE = true, THICKOUTLINE = true },
}

local COLUMN_ID = { incoming = true, outgoing = true, events = true }
local COLOR_KEY = {
  incoming = true, miss = true, heal = true, spell = true, power = true, buff = true,
  debuff = true, outgoing = true, outspell = true, outheal = true, death = true, misc = true,
  xp = true, rep = true, honor = true, skill = true,
}
local STYLE_ID = {
  feed = true, period = true, swing = true, tracker = true, ccwarn = true, loc = true,
  history = true, review = true, replay = true, records = true, death = true, farm = true,
  share = true, segments = true, options = true,
}

local function finite(n)
  return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function exportCopy(value, depth)
  if Logic.IsSecret(value) then return nil, true end
  local kind = type(value)
  if kind == "number" then
    if not finite(value) then return nil, true end
    return value
  end
  if kind == "boolean" or kind == "string" then return value end
  if kind ~= "table" or depth > Logic.PROFILE_DEPTH then return nil, true end
  local out = {}
  for k, v in pairs(value) do
    local keyKind = type(k)
    if not Logic.IsSecret(k) and (keyKind == "string" or keyKind == "number") then
      local copied, skip = exportCopy(v, depth + 1)
      if not skip then out[k] = copied end
    end
  end
  return out
end

local function encodeString(value)
  local out = { '"' }
  for i = 1, #value do
    local byte = value:byte(i)
    local ch = value:sub(i, i)
    if ch == "\\" then
      out[#out + 1] = "\\\\"
    elseif ch == '"' then
      out[#out + 1] = "\\\""
    elseif ch == "\n" then
      out[#out + 1] = "\\n"
    elseif ch == "\r" then
      out[#out + 1] = "\\r"
    elseif ch == "\t" then
      out[#out + 1] = "\\t"
    elseif byte < 32 or byte == 127 then
      out[#out + 1] = string.format("\\%03d", byte)
    else
      out[#out + 1] = ch
    end
  end
  out[#out + 1] = '"'
  return table.concat(out)
end

local function encodeValue(value)
  local kind = type(value)
  if kind == "boolean" then return value and "true" or "false" end
  if kind == "number" then return string.format("%.6g", value) end
  if kind == "string" then return encodeString(value) end
  if kind ~= "table" then return "nil" end
  local parts, keys = {}, {}
  for k in pairs(value) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  for i = 1, #keys do
    local k = keys[i]
    parts[#parts + 1] = "[" .. encodeValue(k) .. "]=" .. encodeValue(value[k])
  end
  return "{" .. table.concat(parts, ",") .. "}"
end

local function checksum(text)
  local sum = 0
  for i = 1, #text do sum = (sum + text:byte(i) * i) % 1000003 end
  return sum
end

function Logic.ExportProfile(profile, includePositions)
  if type(profile) ~= "table" then return nil, "No profile to export." end
  local copy = exportCopy(profile, 1)
  if type(copy) ~= "table" then return nil, "No profile to export." end
  copy.history, copy.segments, copy.learned, copy.debugLog = nil, nil, nil, nil
  if not includePositions then
    copy.periodPos = nil
    copy.minimapAngle = nil
    if type(copy.frames) == "table" then
      for _, frame in pairs(copy.frames) do
        if type(frame) == "table" then
          frame.point, frame.rel, frame.x, frame.y = nil, nil, nil, nil
        end
      end
    end
  end
  local payload = encodeValue(copy)
  return "EDF180|" .. (includePositions and "1" or "0") .. "|" .. tostring(checksum(payload)) .. "|" .. payload
end

local ESCAPE = { n = "\n", r = "\r", t = "\t", ["\\"] = "\\", ['"'] = '"', ["'"] = "'" }

local function parseString(text, i)
  local out = {}
  i = i + 1
  while i <= #text do
    local ch = text:sub(i, i)
    if ch == '"' then return table.concat(out), i + 1 end
    if ch == "\\" then
      local digits = text:match("^%d%d?%d?", i + 1)
      if digits then
        local code = tonumber(digits)
        if not code or code > 255 then return nil, i, "bad string" end
        out[#out + 1] = string.char(code)
        i = i + 1 + #digits
      else
        local mapped = ESCAPE[text:sub(i + 1, i + 1)]
        if not mapped then return nil, i, "bad string" end
        out[#out + 1] = mapped
        i = i + 2
      end
    else
      if ch:byte() < 32 then return nil, i, "bad string" end
      out[#out + 1] = ch
      i = i + 1
    end
  end
  return nil, i, "unterminated string"
end

local parseValue

local function parseTable(text, i, depth)
  if depth > Logic.PROFILE_DEPTH then return nil, i, "too deep" end
  local out = {}
  i = i + 1
  if text:sub(i, i) == "}" then return out, i + 1 end
  while i <= #text do
    if text:sub(i, i) ~= "[" then return nil, i, "bad table" end
    local key, nextI, err = parseValue(text, i + 1, depth)
    if err then return nil, nextI, err end
    if type(key) ~= "string" and type(key) ~= "number" then return nil, nextI, "bad key" end
    i = nextI
    if text:sub(i, i) ~= "]" or text:sub(i + 1, i + 1) ~= "=" then return nil, i, "bad table" end
    local value
    value, i, err = parseValue(text, i + 2, depth + 1)
    if err then return nil, i, err end
    out[key] = value
    local sep = text:sub(i, i)
    if sep == "}" then return out, i + 1 end
    if sep ~= "," then return nil, i, "bad table" end
    i = i + 1
  end
  return nil, i, "unterminated table"
end

parseValue = function(text, i, depth)
  if text:sub(i, i + 3) == "true" then return true, i + 4 end
  if text:sub(i, i + 4) == "false" then return false, i + 5 end
  if text:sub(i, i + 2) == "nil" then return nil, i + 3 end
  if text:sub(i, i) == '"' then return parseString(text, i) end
  if text:sub(i, i) == "{" then return parseTable(text, i, depth or 1) end
  local num = text:match("^%-?%d+%.?%d*[eE][%+%-]?%d+", i) or text:match("^%-?%d+%.%d+", i) or text:match("^%-?%d+", i)
  if num then
    local value = tonumber(num)
    if not finite(value) then return nil, i, "bad number" end
    return value, i + #num
  end
  return nil, i, "bad value"
end

local function clampNumber(key, value)
  local range = NUMBER_RANGE[key]
  if not range then return value end
  return Logic.Clamp(value, range[1], range[2])
end

local function badSetting()
  return nil, "That profile string has a setting with the wrong type or range."
end

local function cleanFrames(frames)
  if type(frames) ~= "table" then return badSetting() end
  local out = {}
  for id, frame in pairs(frames) do
    if type(id) ~= "string" or type(frame) ~= "table" then return badSetting() end
    local bounds = Logic.FRAME_BOUNDS[id]
    if not bounds then return badSetting() end
    local saved = {}
    if frame.point ~= nil then
      if type(frame.point) ~= "string" or type(frame.rel) ~= "string" then return badSetting() end
      if not finite(frame.x) or not finite(frame.y) then return badSetting() end
      saved.point, saved.rel = frame.point, frame.rel
      saved.x = Logic.Clamp(frame.x, -4000, 4000)
      saved.y = Logic.Clamp(frame.y, -4000, 4000)
    end
    if frame.w ~= nil or frame.h ~= nil then
      if not finite(frame.w) or not finite(frame.h) then return badSetting() end
      saved.w, saved.h = Logic.ClampSize(frame.w, frame.h, bounds)
    end
    out[id] = saved
  end
  return out
end

local function cleanColumnOrder(value)
  if type(value) ~= "table" or #value ~= 3 then return badSetting() end
  local seen, out = {}, {}
  for i = 1, 3 do
    local id = value[i]
    if type(id) ~= "string" or not COLUMN_ID[id] or seen[id] then return badSetting() end
    seen[id] = true
    out[i] = id
  end
  for key in pairs(value) do
    if key ~= 1 and key ~= 2 and key ~= 3 then return badSetting() end
  end
  return out
end

local function cleanColumnWidths(value)
  if type(value) ~= "table" then return badSetting() end
  local out = {}
  for key, share in pairs(value) do
    if not COLUMN_ID[key] or not finite(share) then return badSetting() end
    out[key] = share
  end
  return Logic.NormalizeWidths(out, { "incoming", "outgoing", "events" })
end

local function cleanColour(value)
  if type(value) ~= "table" then return nil end
  local r, g, b = value[1], value[2], value[3]
  if not finite(r) or not finite(g) or not finite(b) then return nil end
  return { Logic.Clamp(r, 0, 1), Logic.Clamp(g, 0, 1), Logic.Clamp(b, 0, 1) }
end

local function cleanColourMap(value, keyOk)
  if type(value) ~= "table" then return badSetting() end
  local out = {}
  for key, colour in pairs(value) do
    if not keyOk(key) then return badSetting() end
    local cleaned = cleanColour(colour)
    if not cleaned then return badSetting() end
    out[key] = cleaned
  end
  return out
end

local function cleanEventColumn(value)
  if type(value) ~= "table" then return badSetting() end
  local known = {}
  for i = 1, #Logic.EVENT_TYPES do known[Logic.EVENT_TYPES[i]] = true end
  local out = {}
  for key, column in pairs(value) do
    if not known[key] or not COLUMN_ID[column] then return badSetting() end
    out[key] = column
  end
  return out
end

local function cleanFrameStyle(value)
  if type(value) ~= "table" then return badSetting() end
  local out = {}
  for id, style in pairs(value) do
    if not STYLE_ID[id] or type(style) ~= "table" then return badSetting() end
    local saved = {}
    for key, item in pairs(style) do
      if key == "alpha" or key == "scale" then
        if not finite(item) then return badSetting() end
        saved[key] = key == "alpha" and Logic.Clamp(item, 0, 1) or Logic.Clamp(item, 0.6, 1.6)
      elseif key == "theme" then
        if not STRING_CHOICE.theme[item] then return badSetting() end
        saved.theme = item
      else
        return badSetting()
      end
    end
    out[id] = saved
  end
  return out
end

local function cleanPinned(value)
  if type(value) ~= "table" then return badSetting() end
  local defaults = Logic.DefaultProfile()
  local out, seen = {}, {}
  for i = 1, #value do
    local key = value[i]
    if type(key) ~= "string" or type(defaults[key]) ~= "boolean" or seen[key] then return badSetting() end
    seen[key] = true
    out[i] = key
  end
  return out
end

local function cleanCustomProcs(value)
  if type(value) ~= "table" or #value > 12 then return badSetting() end
  local out = {}
  for i = 1, #value do
    local id = value[i]
    if not finite(id) or id < 1 or id ~= math.floor(id) then return badSetting() end
    out[i] = id
  end
  return out
end

local function cleanProcTicks(value)
  if type(value) ~= "table" then return badSetting() end
  local out = {}
  for key, on in pairs(value) do
    local id = tonumber(key)
    if not finite(id) or type(on) ~= "boolean" then return badSetting() end
    out[key] = on
  end
  return out
end

local function cleanTable(key, value)
  if key == "frames" then return cleanFrames(value) end
  if key == "periodPos" then
    if type(value) ~= "table" or type(value[1]) ~= "string" or type(value[2]) ~= "string" then return badSetting() end
    if not finite(value[3]) or not finite(value[4]) then return badSetting() end
    return { value[1], value[2], Logic.Clamp(value[3], -4000, 4000), Logic.Clamp(value[4], -4000, 4000) }
  end
  if key == "columnWidths" then return cleanColumnWidths(value) end
  if key == "columnOrder" then return cleanColumnOrder(value) end
  if key == "eventColumn" then return cleanEventColumn(value) end
  if key == "frameStyle" then return cleanFrameStyle(value) end
  if key == "pinned" then return cleanPinned(value) end
  if key == "customProcs" then return cleanCustomProcs(value) end
  if key == "procTicks" then return cleanProcTicks(value) end
  if key == "colorOverrides" then
    return cleanColourMap(value, function(name) return COLOR_KEY[name] == true end)
  end
  if key == "schoolOverrides" then
    return cleanColourMap(value, function(name) return Logic.SCHOOL[tonumber(name)] ~= nil end)
  end
  return badSetting()
end

local SKIP_IMPORT = { history = true, segments = true, learned = true, debugLog = true }
local EXTRA_IMPORT = { periodPos = true, feedHeight = true, customProcs = true, procTicks = true }

local function cleanOne(key, value, defaults)
  if SKIP_IMPORT[key] then return nil, nil, true end
  if key == "feedHeight" then
    if not finite(value) then return badSetting() end
    return clampNumber(key, value)
  end
  if EXTRA_IMPORT[key] or type(defaults[key]) == "table" then
    return cleanTable(key, value)
  end
  if defaults[key] == nil then
    return nil, "That profile string has a setting this version does not know."
  end
  if type(defaults[key]) == "boolean" then
    if type(value) ~= "boolean" then return badSetting() end
    return value
  end
  if type(defaults[key]) == "number" then
    if not finite(value) then return badSetting() end
    return clampNumber(key, value)
  end
  if type(defaults[key]) == "string" then
    if type(value) ~= "string" or #value > 4000 then return badSetting() end
    local choices = STRING_CHOICE[key]
    if choices and not choices[value] then return badSetting() end
    return value
  end
  return badSetting()
end

function Logic.ValidateProfile(incoming)
  if type(incoming) ~= "table" then return badSetting() end
  local defaults = Logic.DefaultProfile()
  local out = {}
  for key, value in pairs(incoming) do
    local cleaned, err, skip = cleanOne(key, value, defaults)
    if err then return nil, err end
    if not skip then out[key] = cleaned end
  end
  if out.width then
    out.width = Logic.Clamp(out.width, Logic.FRAME_BOUNDS.feed.minW, Logic.FRAME_BOUNDS.feed.maxW)
  end
  return out
end

function Logic.ImportProfile(text)
  if type(text) ~= "string" or text == "" then return nil, "Paste an exported profile string." end
  if #text > Logic.PROFILE_MAX then return nil, "That profile string is too long." end
  text = text:match("^%s*(.-)%s*$") or ""
  local ver, posFlag, sum, payload = text:match("^(EDF%d+)|([01])|(%d+)|(.+)$")
  if not ver then return nil, "That is not an EavesDrop profile string." end
  if ver ~= "EDF180" then return nil, "That profile string is from an older or unknown version." end
  if checksum(payload) ~= tonumber(sum) then return nil, "That profile string is damaged." end
  local ok, value, nextI, err = pcall(parseValue, payload, 1, 1)
  if not ok then return nil, "That profile string could not be read." end
  if err or type(value) ~= "table" then return nil, err == "bad key" and "That profile string has a malformed key."
    or (err == "too deep" and "That profile string is nested too deeply.")
    or "That profile string could not be read." end
  if nextI ~= #payload + 1 then return nil, "That profile string has trailing data." end
  if value.rows == nil and value.width == nil then return nil, "That profile string has no settings." end
  local clean, why = Logic.ValidateProfile(value)
  if not clean then return nil, why end
  return clean, posFlag == "1"
end

return Logic
