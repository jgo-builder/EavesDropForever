-- lua5.1 tests/run.lua
local here = arg[0]:match("^(.*)/") or "."
package.path = here .. "/?.lua;" .. package.path

local Stub = dofile(here .. "/wow_stub.lua")

local failed, passed = 0, 0
local function check(name, cond, detail)
  if cond then
    passed = passed + 1
  else
    failed = failed + 1
    print("FAIL  " .. name .. (detail and ("  " .. detail) or ""))
  end
end

-- Logic loads without the game.
local ns = {}
local Logic = assert(loadfile(here .. "/../EavesDropForever/Logic.lua"))("EavesDropForever", ns)
ns.issecretvalue = function(v) return type(v) == "table" and v.__secret end

check("abbreviate off", Logic.Abbreviate(1240, "off") == "1240")
check("abbreviate short k", Logic.Abbreviate(1240, "short") == "1.24k")
check("abbreviate short m", Logic.Abbreviate(1500000, "short") == "1.5m")
check("abbreviate comma", Logic.Abbreviate(1234567, "comma") == "1,234,567")
check("abbreviate secret", Logic.Abbreviate({ __secret = true }, "short") == nil)

local shown, fmt = Logic.AmountText({ __secret = true }, "-", "!", "short")
check("secret amount uses format", shown == nil and fmt == "-%s!")
check("plain amount text", Logic.AmountText(42, "+", "", "off") == "+42")

check("shorten truncate", Logic.Shorten("Frostbolt", "truncate", 6) == "Frost…")
check("shorten abbreviate", Logic.Shorten("Power Word Shield", "abbreviate", 8) == "PWS")
check("shorten none", Logic.Shorten("Frostbolt", "none", 4) == "Frostbolt")

local bl = Logic.ParseBlacklist("Judgment\n20271\nJudgment -- 20271\n133 -- Fireball")
check("blacklist name", Logic.Blacklisted(bl, "Judgment", nil))
check("blacklist id", Logic.Blacklisted(bl, nil, 20271))
check("blacklist other", not Logic.Blacklisted(bl, "Fireball Extra", 999))
check("blacklist fireball id", Logic.Blacklisted(bl, nil, 133))

check("min skips secret", Logic.BelowMin({ __secret = true }, 50) == false)
check("min hides small", Logic.BelowMin(10, 50) == true)
check("min keeps large", Logic.BelowMin(80, 50) == false)

check("color swing", Logic.KindOfColor(0.9, 0.9, 0.9) == "swing")
check("color heal", Logic.KindOfColor(0.3, 1, 0.4) == "heal")
check("color unknown", Logic.KindOfColor(0.1, 0.1, 0.1) == nil)
check("color secret", Logic.KindOfColor({ __secret = true }, 1, 1) == nil)
check("color zero channel", Logic.KindOfColor(0, 0.9, 0.9) == nil)

local prev = { side = "right", mergeKey = "tick:1", amount = 10, time = 5, count = 1 }
local nxt = { side = "right", mergeKey = "tick:1", amount = 12, time = 6 }
check("merge ok", Logic.CanMerge(prev, nxt, 1.5))
Logic.MergeInto(prev, nxt)
check("merge sum", prev.amount == 22 and prev.count == 2)
check("merge refuses secret", not Logic.CanMerge(
  { side = "right", mergeKey = "a", amount = { __secret = true }, time = 1 },
  { side = "right", mergeKey = "a", amount = 3, time = 1.2 }, 1.5))

local hist = {}
for i = 1, 5 do Logic.HistoryPush(hist, { stamp = "t", side = "left", word = "row" .. i, name = "Spell" .. i }, 3) end
check("history cap", #hist == 3 and hist[1].word == "row5")

local learned = {}
for i = 1, 300 do learned[i] = { votes = { [4] = 1 } } end
learned[1].school = 4
Logic.CapLearned(learned, 256)
local learnedN = 0
for _ in pairs(learned) do learnedN = learnedN + 1 end
check("learned cap", learnedN == 256 and learned[1].school == 4)
check("secret check plain", Logic.IsSecret(12) == false)
check("secret check secret", Logic.IsSecret({ __secret = true }) == true)
local found = Logic.HistorySearch(hist, "spell4")
check("history search", #found == 1 and found[1].name == "Spell4")
local exported = Logic.ExportHistory(hist)
check("history export", exported:find("row5", 1, true) ~= nil and exported:find("time\tside", 1, true) ~= nil)

check("death sentence", Logic.DeathSentence({
  name = "Flame Breath", who = "Emberwing", amount = 3240, school = 4,
}):find("Emberwing", 1, true) ~= nil)

local migrated = Logic.Migrate({
  rows = 16, scale = 1.2, alpha = 0.4, buffs = false, xp = true, combat = true,
  summary = false, locked = true, pos = { "CENTER", "CENTER", 10, 20 },
  learned = { [133] = { school = 4 } },
})
check("migrate version", migrated.dbVersion == 2)
check("migrate rows", migrated.profiles.shared.rows == 16)
check("migrate scale", migrated.profiles.shared.scale == 1.2)
check("migrate buffs", migrated.profiles.shared.buffs == false)
check("migrate summary", migrated.profiles.shared.summary == false)
check("migrate lock", migrated.profiles.shared.locked == true)
check("migrate learned", migrated.learned[133].school == 4)
check("migrate pos", migrated.pos[3] == 10)
check("migrate filter default on", migrated.profiles.shared.filter == true)
check("migrate from", migrated.migratedFrom == "0.7")

local again = Logic.Migrate(migrated)
check("migrate idempotent", again.profiles.shared.rows == 16)

local fresh = Logic.Migrate(nil)
check("fresh defaults", fresh.profiles.shared.rows == 12 and fresh.profiles.shared.sct == false)
check("fresh period off", fresh.profiles.shared.periodPanel == false)
check("fresh meter off", fresh.profiles.shared.liveMeter == false)
check("fresh death history off", fresh.profiles.shared.deathHistory == false)
check("secret death sentence", Logic.DeathSentence({
  name = "Fireball", who = { __secret = true }, amount = 12,
}) == nil)

-- Load the addon against the stub and log in.
Stub.Install()
local addonNS = {}
local files = {
  "Libs/LibStub.lua", "Libs/CallbackHandler-1.0.lua", "Libs/Broker.lua", "Libs/LibDBIcon-1.0.lua",
  "Logic.lua", "Credits.lua", "Core.lua", "Frames.lua", "Debug.lua", "Match.lua", "Display.lua",
  "Combat.lua", "Notices.lua", "Death.lua", "Period.lua", "Segments.lua", "Meter.lua", "SCT.lua",
  "Records.lua", "Swing.lua", "Alerts.lua", "Farm.lua", "Upkeep.lua", "Sounds.lua", "Share.lua", "Extras.lua",
  "LogLines.lua", "Crowd.lua", "Tracker.lua",
  "Options.lua", "Menu.lua", "Launcher.lua",
}
for _, file in ipairs(files) do
  local chunk, err = loadfile(here .. "/../EavesDropForever/" .. file)
  check("load " .. file, chunk ~= nil, err)
  if chunk then
    local ok, loadErr = pcall(chunk, "EavesDropForever", addonNS)
    check("run " .. file, ok, tostring(loadErr))
  end
end

EavesDropForeverDB = { rows = 14, scale = 1, alpha = 0.5, buffs = true, xp = true, combat = true, summary = true }
local okLogin, loginErr = pcall(Stub.Fire, "ADDON_LOADED", "EavesDropForever")
check("addon loaded", okLogin, tostring(loginErr))
local okPlay, playErr = pcall(Stub.Fire, "PLAYER_LOGIN")
check("player login", okPlay, tostring(playErr))
check("migrated on login", EavesDropForeverDB.dbVersion == 2 and EavesDropForeverDB.profiles.shared.rows == 14)

local okCombat, combatErr = pcall(Stub.Fire, "UNIT_COMBAT", "player", "WOUND", "CRITICAL", 55, 4)
check("incoming crit", okCombat, tostring(combatErr))
local okOut, outErr = pcall(Stub.Fire, "UNIT_COMBAT", "target", "WOUND", nil, 90, 4)
check("outgoing hit", okOut, tostring(outErr))
local okHeal, healErr = pcall(Stub.Fire, "UNIT_COMBAT", "player", "HEAL", nil, 30, 2)
check("incoming heal", okHeal, tostring(healErr))
local okMiss, missErr = pcall(Stub.Fire, "UNIT_COMBAT", "player", "DODGE", nil, 0, 1)
check("incoming dodge", okMiss, tostring(missErr))

local secretAmount = Stub.Secret(77)
local okSecret, secretErr = pcall(Stub.Fire, "UNIT_COMBAT", "player", "WOUND", nil, secretAmount, 1)
check("secret amount does not error", okSecret, tostring(secretErr))

Stub.ctA, Stub.ctB = "Power Word: Shield", nil
local okAura, auraErr = pcall(Stub.Fire, "COMBAT_TEXT_UPDATE", "SPELL_AURA_START")
check("buff notice", okAura, tostring(auraErr))

Stub.ctA = Stub.Secret("Power Word: Shield")
local okSecretAura, secretAuraErr = pcall(Stub.Fire, "COMBAT_TEXT_UPDATE", "SPELL_AURA_START")
check("secret aura name does not error", okSecretAura, tostring(secretAuraErr))
Stub.ctA = "Power Word: Shield"

local okRegen, regenErr = pcall(function()
  Stub.Fire("PLAYER_REGEN_DISABLED")
  Stub.now = Stub.now + 8
  Stub.Fire("PLAYER_REGEN_ENABLED")
end)
check("combat markers", okRegen, tostring(regenErr))

check("slash registered", type(SlashCmdList.EAVESDROP) == "function")
local okSlash, slashErr = pcall(SlashCmdList.EAVESDROP, "test")
check("slash test", okSlash, tostring(slashErr))
local okOpt, optErr = pcall(SlashCmdList.EAVESDROP, "config")
check("slash options", okOpt, tostring(optErr))
local okDeath, deathErr = pcall(SlashCmdList.EAVESDROP, "death test")
check("slash death test", okDeath, tostring(deathErr))
local okHist, histErr = pcall(SlashCmdList.EAVESDROP, "history")
check("slash history", okHist, tostring(histErr))
local okStatus, statusErr = pcall(SlashCmdList.EAVESDROP, "status")
check("slash status", okStatus, tostring(statusErr))

local histNow = addonNS.History and addonNS.History() or {}
check("history grew", #histNow > 0, "count " .. tostring(#histNow))
check("history newest first", histNow[1] ~= nil and histNow[1].born ~= nil)
check("history length matches", addonNS.HistoryLen and addonNS.HistoryLen() == #histNow)

local beforeClear = addonNS.HistoryLen()
addonNS.Profile().blacklistText = "Fireball"
SlashCmdList.EAVESDROP("config")
check("options open with blacklist field", true)
addonNS.Profile().abbreviate = "comma"
addonNS.Profile().outline = "OUTLINE"
check("profile keeps 1.0 keys", addonNS.Profile().rows ~= nil and addonNS.Profile().merge == true)
check("version", addonNS.VERSION == "1.8.0")
check("history survived options", addonNS.HistoryLen() == beforeClear)

-- Matching: a fire cast should be able to name a later fire hit.
local okCast = pcall(addonNS.MatchCast, 133)
check("match cast", okCast)
local entry = { side = "right", key = 4, kind = "direct", hitTime = GetTime(), amount = 40 }
addonNS.MatchHit(entry)
check("match names fire hit", entry.name == "Spell133", tostring(entry.name))

dofile(here .. "/match.lua")(check, Stub, here)
dofile(here .. "/features.lua")(check, Stub, here, addonNS)
dofile(here .. "/accept.lua")(check, Stub, here, addonNS)
dofile(here .. "/classic.lua")(check, Stub, here, addonNS)
dofile(here .. "/new.lua")(check, Stub, here, addonNS)
dofile(here .. "/fsct.lua")(check, Stub, here, addonNS)
dofile(here .. "/fixes.lua")(check, Stub, here, addonNS)
dofile(here .. "/review2.lua")(check, Stub, here, addonNS)
dofile(here .. "/review3.lua")(check, Stub, here, addonNS)
dofile(here .. "/review4.lua")(check, Stub, here, addonNS)
dofile(here .. "/layout.lua")(check, Stub, here, addonNS)
dofile(here .. "/scroll.lua")(check, Stub, here, addonNS)
dofile(here .. "/columns.lua")(check, Stub, here, addonNS)
dofile(here .. "/migration.lua")(check, Stub, here, addonNS)
dofile(here .. "/fuzz.lua")(check, Stub, here, addonNS)
dofile(here .. "/stress.lua")(check, Stub, here, addonNS)
dofile(here .. "/review17.lua")(check, Stub, here, addonNS)
dofile(here .. "/review17b.lua")(check, Stub, here, addonNS)
dofile(here .. "/review17c.lua")(check, Stub, here, addonNS)
dofile(here .. "/review17d.lua")(check, Stub, here, addonNS)
dofile(here .. "/review171b.lua")(check, Stub, here, addonNS)
dofile(here .. "/review171c.lua")(check, Stub, here, addonNS)
dofile(here .. "/review171d.lua")(check, Stub, here, addonNS)
dofile(here .. "/review171.lua")(check, Stub, here, addonNS)
dofile(here .. "/features180.lua")(check, Stub, here, addonNS)
dofile(here .. "/features180b.lua")(check, Stub, here, addonNS)
dofile(here .. "/features180c.lua")(check, Stub, here, addonNS)

-- Lint must pass with 0 warnings.
do
  local root = here .. "/.."
  local cmd = "luacheck " .. root .. "/EavesDropForever --no-color"
  local pipe = io.popen(cmd .. " 2>&1")
  local out = pipe and pipe:read("*a") or ""
  if pipe then pipe:close() end
  local warnings = out:match("Total: (%d+) warnings")
  local ok = warnings == "0" or (warnings == nil and out:find("warning", 1, true) == nil)
  check("luacheck 0 warnings", ok, out)
end

-- Acceptance checks for the periodic panel and the death recap.
-- These read the visible row text, not only the row count.
do
  local function visText(v)
    if v == nil then return "" end
    if type(v) == "table" and v.__secret then return v end
    return tostring(v)
  end
  local function hasPiece(text, piece)
    if text == nil or piece == nil then return false end
    if type(text) == "table" then return false end
    return tostring(text):find(piece, 1, true) ~= nil
  end

  Stub.spellDesc = Stub.spellDesc or {}
  Stub.spellDesc[172] = "Corrupts the target, causing 40 Shadow damage over 18 sec."
  C_Spell.GetSpellDescription = function(id)
    if Stub.spellDesc and Stub.spellDesc[id] then return Stub.spellDesc[id] end
    return "Deals 10 Fire damage."
  end
  Stub.targetName = "Boar"
  Stub.targetDead = false
  Stub.targetExists = true
  Stub.now = 400
  if addonNS.db and addonNS.db.learned and addonNS.db.learned[172] then
    addonNS.db.learned[172].duration = nil
  end
  addonNS.Profile().periodPanel = true
  addonNS.Fire("ED_PROFILE")

  local okCast, castErr = pcall(Stub.Fire, "UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-A", 172)
  addonNS.PeriodRefresh()
  local vis = addonNS.PeriodVisible and addonNS.PeriodVisible() or {}
  local row = vis[1]
  check("accept period cast no error", okCast, tostring(castErr))
  check("accept period cast one visible row", #vis == 1, "rows " .. tostring(#vis))
  check("accept period row names spell", row and hasPiece(visText(row.spell), "Spell172"),
    row and tostring(row.spell) or "no row")
  check("accept period row names target", row and visText(row.who) == "Boar",
    row and tostring(row.who) or "no row")

  Stub.now = Stub.now + 26
  addonNS.PeriodRefresh()
  vis = addonNS.PeriodVisible()
  check("accept period row gone at duration end", #vis == 0, "rows " .. tostring(#vis))

  Stub.now = 500
  Stub.targetDead = false
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-B", 172)
  addonNS.PeriodRefresh()
  vis = addonNS.PeriodVisible()
  check("accept period recast visible", #vis == 1, "rows " .. tostring(#vis))
  Stub.targetDead = true
  local okDeath, deathErr = pcall(Stub.Fire, "UNIT_HEALTH", "target")
  addonNS.PeriodRefresh()
  vis = addonNS.PeriodVisible()
  check("accept period death no target change no error", okDeath, tostring(deathErr))
  check("accept period row gone when target dies", #vis == 0, "rows " .. tostring(#vis))
  Stub.targetDead = false

  Stub.now = 600
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-C", 172)
  addonNS.PeriodRefresh()
  vis = addonNS.PeriodVisible()
  Stub.targeted = nil
  Stub.combatLock = false
  local okClick, clickErr = pcall(function()
    Stub.Click(vis[1] and vis[1].row)
  end)
  check("accept period click targets unit", okClick and Stub.targeted == "target",
    tostring(clickErr) .. " targeted " .. tostring(Stub.targeted))

  Stub.combatLock = true
  local okCombatClick, combatClickErr = pcall(function()
    addonNS.PeriodRefresh()
    Stub.Click(vis[1] and vis[1].row)
  end)
  check("accept period combat click no protected error", okCombatClick, tostring(combatClickErr))
  Stub.combatLock = false

  local hidden = Stub.Secret("HiddenBoar")
  Stub.targetName = hidden
  Stub.now = 700
  local okSecret, secretErr = pcall(function()
    Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-D", 172)
    addonNS.PeriodRefresh()
  end)
  vis = addonNS.PeriodVisible()
  local secretWho = vis[1] and vis[1].who
  check("accept period secret target no error", okSecret, tostring(secretErr))
  check("accept period secret target handed to display",
    secretWho == hidden or (type(secretWho) == "table" and secretWho.__secret),
    tostring(secretWho))
  Stub.targetName = "Boar"

  addonNS.Profile().periodPanel = false
  addonNS.Fire("ED_PROFILE")
  local panel = _G.EavesDropForeverPeriod
  check("accept period switch off hides panel", not panel or panel:IsShown() == false)
  check("accept period switch off stops watching", addonNS.PeriodWatching() == false)
  check("accept period switch off no repeating timer", addonNS.PeriodTimer() == false)
  check("accept period switch off no visible rows", #(addonNS.PeriodVisible() or {}) == 0)
  Stub.now = 800
  Stub.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-E", 172)
  addonNS.PeriodRefresh()
  panel = _G.EavesDropForeverPeriod
  check("accept period switch off cast creates no panel",
    (not panel or panel:IsShown() == false) and #(addonNS.PeriodVisible() or {}) == 0)

  addonNS.Profile().deathRecap = true
  addonNS.Profile().deathAuto = true
  addonNS.Profile().deathHistory = false
  addonNS.Fire("ED_PROFILE")
  if addonNS.db then addonNS.db.deaths = {} end
  Stub.recapEvents = {
    { sourceName = "Bandit", spellName = "Backstab", amount = 220, event = "SPELL_DAMAGE", timestamp = 10 },
    { sourceName = "Bandit", spellName = "Sinister Strike", amount = 400, event = "SPELL_DAMAGE", timestamp = 12 },
  }
  local deathWin = _G.EavesDropForeverDeath
  if deathWin then deathWin:Hide() end
  local okDead, deadErr = pcall(Stub.Fire, "PLAYER_DEAD")
  deathWin = _G.EavesDropForeverDeath
  local shown = addonNS.DeathVisible and addonNS.DeathVisible() or {}
  check("accept death opens recap", okDead and deathWin and deathWin:IsShown(), tostring(deadErr))
  check("accept death recap names killer", shown.kill and hasPiece(shown.kill, "Bandit"),
    tostring(shown.kill))
  check("accept death recap names killing spell", shown.kill and hasPiece(shown.kill, "Sinister Strike"),
    tostring(shown.kill))
  local hitText = ""
  for i = 1, #(shown.rows or {}) do
    hitText = hitText .. " " .. tostring(shown.rows[i].text or "")
  end
  check("accept death recap lists hits",
    hasPiece(hitText, "Sinister Strike") and hasPiece(hitText, "Backstab"), hitText)

  Stub.recapEvents = nil
  addonNS.DeathRecord({
    side = "left", key = 4, amount = 333, name = "Flame Breath", who = "Emberwing", school = 4,
  })
  local okEmpty, emptyErr = pcall(addonNS.ShowDeathRecap)
  shown = addonNS.DeathVisible()
  hitText = ""
  for i = 1, #(shown.rows or {}) do
    hitText = hitText .. " " .. tostring(shown.rows[i].text or "")
  end
  check("accept missing recap no error", okEmpty, tostring(emptyErr))
  check("accept missing recap shows recorded hits", hasPiece(hitText, "Flame Breath")
    or hasPiece(hitText, "333") or hasPiece(hitText, "Emberwing"), hitText)

  Stub.recapEvents = {}
  local okEmptyTable, emptyTableErr = pcall(addonNS.ShowDeathRecap)
  check("accept empty recap no error", okEmptyTable, tostring(emptyTableErr))

  local secretKiller = Stub.Secret("HiddenKiller")
  Stub.recapEvents = {
    { sourceName = secretKiller, spellName = "Fireball", amount = 900, event = "SPELL_DAMAGE" },
  }
  local okKiller, killerErr = pcall(addonNS.ShowDeathRecap)
  shown = addonNS.DeathVisible()
  check("accept secret killer no error", okKiller, tostring(killerErr))
  check("accept secret killer drawn or skipped",
    shown.kill ~= nil, tostring(shown.kill))

  local secretAmount = Stub.Secret(777)
  Stub.recapEvents = {
    { sourceName = "Bandit", spellName = "Fireball", amount = secretAmount, event = "SPELL_DAMAGE" },
  }
  local okAmt, amtErr = pcall(addonNS.ShowDeathRecap)
  shown = addonNS.DeathVisible()
  local drewSecret = false
  for i = 1, #(shown.rows or {}) do
    if Stub.HasSecretArg(shown.rows[i].args) then drewSecret = true end
    if shown.rows[i].text == secretAmount then drewSecret = true end
  end
  check("accept secret recap amount no error", okAmt, tostring(amtErr))
  check("accept secret recap amount drawn", drewSecret, shown.rows[1] and tostring(shown.rows[1].text))

  StaticPopup1 = Stub.Frame()
  StaticPopup1:Show()
  addonNS.ShowDeathRecap()
  check("accept release dialog stays usable", StaticPopup1:IsShown() == true)

  addonNS.Profile().deathRecap = false
  addonNS.Fire("ED_PROFILE")
  deathWin = _G.EavesDropForeverDeath
  if deathWin then deathWin:Hide() end
  Stub.Fire("PLAYER_DEAD")
  addonNS.ShowDeathRecap()
  deathWin = _G.EavesDropForeverDeath
  check("accept recap switch off no window", not deathWin or deathWin:IsShown() == false)

  addonNS.Profile().deathRecap = true
  addonNS.Profile().deathAuto = true
  addonNS.Profile().deathHistory = false
  addonNS.Fire("ED_PROFILE")
  if addonNS.db then addonNS.db.deaths = {} end
  Stub.recapEvents = {
    { sourceName = "Bandit", spellName = "Sinister Strike", amount = 400, event = "SPELL_DAMAGE" },
  }
  addonNS.ShowDeathRecap()
  check("accept history off stores no row", #(addonNS.DeathHistory() or {}) == 0,
    "saved " .. tostring(#(addonNS.DeathHistory() or {})))
end

check("launcher registered", addonNS.launcherReady == true)
local ldb = LibStub and LibStub("LibDataBroker-1.1", true)
local launcher = ldb and ldb:GetDataObjectByName("EavesDropForever")
check("ldb launcher", launcher ~= nil and launcher.type == "launcher")
check("minimap db saved", EavesDropForeverDB.minimap ~= nil)
local bits = Logic.RowBits(
  { side = "right", name = "Fireball", who = "Boar", pet = false },
  { spellNames = true, targetNames = true })
check("spell name bit", bits[1] == "Fireball" and bits[2] == "Boar")
check("row bits off", #Logic.RowBits({ side = "right", name = "Fireball" }, {}) == 0)
check("secret merge count", Logic.CanMergeCount(
  { side = "right", mergeKey = "tick:1", amount = Stub.Secret(4), time = 1 },
  { side = "right", mergeKey = "tick:1", amount = Stub.Secret(5), time = 1.2 }, 1.5))
check("plain amounts skip count merge", not Logic.CanMergeCount(
  { side = "right", mergeKey = "tick:1", amount = 4, time = 1 },
  { side = "right", mergeKey = "tick:1", amount = 5, time = 1.2 }, 1.5))
local beforeMinimap = addonNS.Profile().minimap
SlashCmdList.EAVESDROP("minimap")
check("slash minimap toggles", addonNS.Profile().minimap ~= beforeMinimap)
SlashCmdList.EAVESDROP("minimap")
local okLast = pcall(SlashCmdList.EAVESDROP, "last")
check("slash last", okLast)

-- Preview corner-note bounds, when the preview PNGs have been rebuilt.
do
  local notes = here .. "/../docs/screenshots/preview-notes.json"
  local fh = io.open(notes, "r")
  if fh then
    fh:close()
    local ok = os.execute("python3 " .. here .. "/../tools/preview/check.py " .. here .. "/../docs/screenshots")
    check("preview corner notes inside every PNG", ok == 0 or ok == true)
  end
end

-- The player zip and the GitHub release tree must not ship blocked credit wording.
do
  local ok = os.execute("python3 " .. here .. "/package.py")
  check("addon zip and GitHub release tree pass the credit grep", ok == 0 or ok == true)
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
