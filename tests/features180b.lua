-- 1.8.0 review fixes: profile validation, safe parse, combat, positions, export scrub.
return function(check, Stub, here, addonNS)
  local Logic = addonNS.Logic

  local function resign(payload, flag)
    local sum = 0
    for i = 1, #payload do sum = (sum + payload:byte(i) * i) % 1000003 end
    return "EDF180|" .. (flag or "0") .. "|" .. tostring(sum) .. "|" .. payload
  end

  addonNS.Profile().profileShare = true
  addonNS.Profile().sharePositions = false
  addonNS.Profile().rows = 12
  addonNS.Profile().width = 280

  local typed = Logic.Copy(addonNS.Profile())
  typed.rows = { 12 }
  local typedText = Logic.ExportProfile(typed, false)
  local beforeRows = addonNS.Profile().rows
  local okTyped, typedErr = pcall(addonNS.ImportProfile, typedText)
  check("table rows do not throw", okTyped == true, tostring(typedErr))
  check("table rows are rejected", addonNS.Profile().rows == beforeRows, tostring(addonNS.Profile().rows))
  check("table rows leave a message", type(typedErr) == "string" or addonNS.Profile().rows == beforeRows)

  local wide = Logic.Copy(addonNS.Profile())
  wide.width = 1000000
  wide.feedHeight = 1000000
  local wideText = Logic.ExportProfile(wide, false)
  local importedWide = Logic.ImportProfile(wideText)
  check("huge width is clamped to the feed maximum", importedWide and importedWide.width == Logic.FRAME_BOUNDS.feed.maxW,
    tostring(importedWide and importedWide.width))
  check("huge height is clamped to the feed maximum", importedWide and importedWide.feedHeight == Logic.FRAME_BOUNDS.feed.maxH,
    tostring(importedWide and importedWide.feedHeight))

  local mixed = Logic.Copy(addonNS.Profile())
  mixed.rows = 18
  mixed.scale = "big"
  addonNS.Profile().rows = 12
  check("one bad setting rejects the whole import", addonNS.ImportProfile(Logic.ExportProfile(mixed, false)) == false)
  check("a rejected import changes nothing", addonNS.Profile().rows == 12, tostring(addonNS.Profile().rows))

  local exported = Logic.ExportProfile(addonNS.Profile(), false)
  local oldLoad = loadstring
  local usedLoad = false
  loadstring = function()
    usedLoad = true
    error("loadstring used")
  end
  local parsed = Logic.ImportProfile(exported)
  loadstring = oldLoad
  check("profile parse does not execute code", parsed ~= nil and usedLoad == false)

  local long = string.rep("x", Logic.PROFILE_MAX + 1)
  local longValue, longMsg = Logic.ImportProfile(long)
  check("overlong profile string is rejected", longValue == nil and type(longMsg) == "string", tostring(longMsg))

  local deep = "{[\"rows\"]=12}"
  for _ = 1, 10 do deep = "{[\"n\"]=" .. deep .. "}" end
  local deepValue, deepMsg = Logic.ImportProfile(resign(deep))
  check("deep profile string is rejected", deepValue == nil and deepMsg:find("deep", 1, true) ~= nil, tostring(deepMsg))

  local trailValue, trailMsg = Logic.ImportProfile(resign("{[\"rows\"]=12}junk"))
  check("trailing profile data is rejected", trailValue == nil and trailMsg:find("trailing", 1, true) ~= nil, tostring(trailMsg))

  local keyValue, keyMsg = Logic.ImportProfile(resign("{[true]=1,[\"rows\"]=12}"))
  check("malformed profile key is rejected", keyValue == nil and type(keyMsg) == "string", tostring(keyMsg))

  local fuzz = {
    "",
    "EDF180",
    "EDF180|0|1|",
    resign("{[\"rows\"]=}"),
    resign("{[\"rows\"]=12"),
    resign("{[\"rows\"]=\"12\"}"),
    resign("return {rows=12}"),
    resign("{[\"rows\"]=12,[\"nope\"]=1}"),
    resign("{[\"blacklistText\"]=\"\\q\"}"),
  }
  for i = 1, #fuzz do
    local ok, value, msg = pcall(Logic.ImportProfile, fuzz[i])
    check("fuzz profile " .. i .. " stays quiet", ok == true and value == nil and type(msg) == "string", tostring(msg or value))
  end

  addonNS.Profile().rows = 14
  local packed = Logic.ExportProfile(addonNS.Profile(), false)
  addonNS.Profile().rows = 12
  Stub.combatLock = true
  local combatOk, combatErr = addonNS.ImportProfile(packed)
  check("combat refuses a profile import", combatOk == false and addonNS.Profile().rows == 12, tostring(combatErr))
  check("combat import explains the refusal", type(combatErr) == "string" and combatErr:find("combat", 1, true) ~= nil, tostring(combatErr))
  Stub.combatLock = false
  check("import works again after combat", addonNS.ImportProfile(packed) and addonNS.Profile().rows == 14,
    tostring(addonNS.Profile().rows))

  addonNS.frame:ClearAllPoints()
  addonNS.frame:SetPoint("CENTER", UIParent, "CENTER", 10, 20)
  if addonNS.db then addonNS.db.pos = { "CENTER", "CENTER", 10, 20 } end
  addonNS.Profile().frames = addonNS.Profile().frames or {}
  addonNS.Profile().frames.feed = { point = "CENTER", rel = "CENTER", x = 123, y = 456, w = 300, h = 200 }
  addonNS.Profile().frames.swing = { point = "CENTER", rel = "CENTER", x = 40, y = 50, w = 160, h = 48 }
  addonNS.Profile().periodPos = { "TOP", "CENTER", -200, 60 }
  addonNS.Profile().minimapAngle = 77
  addonNS.Profile().sharePositions = true
  local placed = addonNS.ExportProfile()
  addonNS.frame:ClearAllPoints()
  addonNS.frame:SetPoint("CENTER", UIParent, "CENTER", 10, 20)
  if addonNS.db then addonNS.db.pos = { "CENTER", "CENTER", 10, 20 } end
  addonNS.Profile().sharePositions = true
  check("position import succeeds", addonNS.ImportProfile(placed) == true)
  check("imported feed position is saved", addonNS.db and addonNS.db.pos and addonNS.db.pos[3] == 123 and addonNS.db.pos[4] == 456,
    tostring(addonNS.db and addonNS.db.pos and addonNS.db.pos[3]))
  local point, _, _, x, y = addonNS.frame:GetPoint()
  check("imported feed position moves the feed", x == 123 and y == 456, tostring(point) .. " " .. tostring(x) .. "," .. tostring(y))
  check("imported swing position is saved", addonNS.db and addonNS.db.swingPos and addonNS.db.swingPos[3] == 40,
    tostring(addonNS.db and addonNS.db.swingPos and addonNS.db.swingPos[3]))
  check("imported period position is saved", addonNS.Profile().periodPos and addonNS.Profile().periodPos[3] == -200,
    tostring(addonNS.Profile().periodPos and addonNS.Profile().periodPos[3]))

  local secretProfile = Logic.Copy(addonNS.Profile())
  secretProfile.blacklistText = Stub.Secret("hidden-name")
  secretProfile.colorOverrides = { swing = Stub.Secret(1) }
  secretProfile.minimapAngle = 88
  local bare = Logic.ExportProfile(secretProfile, false)
  check("export strips a secret string", bare and not bare:find("hidden-name", 1, true))
  check("export leaves out the minimap position", bare and not bare:find("minimapAngle", 1, true))
  local placedExport = Logic.ExportProfile(secretProfile, true)
  check("export with positions keeps the minimap angle", placedExport and placedExport:find("minimapAngle", 1, true) ~= nil)

  addonNS.Profile().profileShare = false
  addonNS.Profile().rows = 12
  local blockedExport, exportErr = addonNS.ExportProfile()
  check("export checks the profile switch", blockedExport == nil and type(exportErr) == "string", tostring(exportErr))
  local blockedImport, importErr = addonNS.ImportProfile(packed)
  check("import checks the profile switch", blockedImport == false and addonNS.Profile().rows == 12, tostring(importErr))
  addonNS.Profile().profileShare = true

  addonNS.Profile().periodPanel = true
  addonNS.Fire("ED_PROFILE")
  if addonNS.PeriodRefresh then addonNS.PeriodRefresh() end
  local period = _G.EavesDropForeverPeriod
  check("period panel is wide enough for spaced timers", period and period:GetWidth() >= 284, tostring(period and period:GetWidth()))

  addonNS.OpenOptions()
  for i = 1, #(Stub.frames or {}) do
    local f = Stub.frames[i]
    if f.GetText and f:GetText() == "Display" and f.scripts and f.scripts.OnClick then f.scripts.OnClick(f) end
  end
  local shownCols = 0
  for i = 1, #(Stub.frames or {}) do
    local f = Stub.frames[i]
    if f:IsShown() and f.label and f.label.GetText and tostring(f.label:GetText()):find("Incoming column", 1, true) then
      shownCols = shownCols + 1
    end
  end
  check("display paints one incoming column row", shownCols == 1, tostring(shownCols))
  local opt = _G.EavesDropForeverOptions
  if opt then opt:Hide() end
end
