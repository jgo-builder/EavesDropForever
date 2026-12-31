-- 1.8.0 round 2: escaped profile strings and nested setting schemas.
return function(check, Stub, here, addonNS)
  local Logic = addonNS.Logic

  local function resign(payload)
    local sum = 0
    for i = 1, #payload do sum = (sum + payload:byte(i) * i) % 1000003 end
    return "EDF180|0|" .. tostring(sum) .. "|" .. payload
  end

  local function exportWith(key, value)
    local profile = Logic.Copy(addonNS.Profile())
    profile[key] = value
    return Logic.ExportProfile(profile, false)
  end

  addonNS.Profile().profileShare = true
  addonNS.Profile().blacklistText = "Judgment\n20271"
  local packed = Logic.ExportProfile(addonNS.Profile(), false)
  check("multiline blacklist export has no raw newline", packed and not packed:find("\n", 1, true), packed and packed:sub(1, 24))
  local imported = Logic.ImportProfile(packed)
  check("multiline blacklist round-trips", imported and imported.blacklistText == "Judgment\n20271",
    tostring(imported and imported.blacklistText))

  local samples = {
    "line\nbreak",
    "tab\there",
    "return\rhere",
    "quote\"here",
    "slash\\here",
    "pipe|and|bars",
    "EDF180|0|1|not-a-split",
  }
  for i = 1, #samples do
    local text = exportWith("blacklistText", samples[i])
    local value = Logic.ImportProfile(text)
    check("escaped string round-trips " .. i, value and value.blacklistText == samples[i],
      tostring(value and value.blacklistText))
  end

  addonNS.Profile().blacklistText = "keep-me"
  addonNS.Profile().columnOrder = { "incoming", "outgoing", "events" }
  local badOrder = exportWith("columnOrder", { 1, 2, 3 })
  local okOrder, orderErr = pcall(addonNS.ImportProfile, badOrder)
  check("numeric column order does not throw", okOrder == true, tostring(orderErr))
  check("numeric column order is rejected", addonNS.Profile().columnOrder[1] == "incoming",
    tostring(addonNS.Profile().columnOrder[1]))
  local refreshed, refreshErr = pcall(addonNS.Refresh)
  check("refresh stays quiet after a rejected column order", refreshed == true, tostring(refreshErr))

  local cases = {
    { "columnOrder", { "incoming", "incoming", "events" }, "duplicate column order" },
    { "columnOrder", { "incoming", "outgoing" }, "short column order" },
    { "columnOrder", { "incoming", "outgoing", "middle" }, "unknown column order" },
    { "columnWidths", { incoming = 0.5, outgoing = "half", events = 0.2 }, "text column share with a missing neighbour" },
    { "columnWidths", { incoming = 0.4, outgoing = 0.3, events = "wide" }, "text column share" },
    { "columnWidths", { incoming = 0.4, outgoing = 0.3, events = 0.3, extra = 0.1 }, "unknown column share" },
    { "eventColumn", { incomingHit = "middle" }, "bad event route" },
    { "eventColumn", { notAnEvent = "incoming" }, "unknown event route" },
    { "frameStyle", { feed = { theme = "neon" } }, "bad window theme" },
    { "frameStyle", { nope = { alpha = 1 } }, "unknown window override" },
    { "frameStyle", { feed = { glow = 1 } }, "unknown window style" },
    { "colorOverrides", { incoming = { 2, 0, 0 } }, "colour out of range is clamped later" },
    { "colorOverrides", { incoming = "red" }, "bad colour override" },
    { "colorOverrides", { laser = { 1, 0, 0 } }, "unknown colour key" },
    { "schoolOverrides", { [4] = { r = 1 } }, "bad school colour" },
    { "pinned", { "notAFeature" }, "unknown pin" },
    { "pinned", { "rows" }, "pin that is not a feature switch" },
    { "customProcs", { "14177" }, "text custom buff" },
    { "procTicks", { [1784] = "yes" }, "bad proc tick" },
  }
  -- Colour channels are clamped, so the out-of-range colour case is accepted.
  for i = 1, #cases do
    local key, value, label = cases[i][1], cases[i][2], cases[i][3]
    local before = Logic.Copy(addonNS.Profile()[key])
    local text = exportWith(key, value)
    local ok, result = pcall(addonNS.ImportProfile, text)
    if label == "colour out of range is clamped later" then
      check(label, ok and result == true and addonNS.Profile().colorOverrides.incoming[1] == 1,
        tostring(addonNS.Profile().colorOverrides and addonNS.Profile().colorOverrides.incoming and addonNS.Profile().colorOverrides.incoming[1]))
    else
      check(label .. " does not throw", ok == true, tostring(result))
      check(label .. " is rejected", result == false, tostring(result))
      local after = addonNS.Profile()[key]
      local same = true
      if type(before) == "table" and type(after) == "table" then
        same = before[1] == after[1]
      else
        same = before == after
      end
      check(label .. " changes nothing", same, tostring(after and after[1]))
    end
    addonNS.Profile()[key] = before
  end

  addonNS.Profile().columnOrder = { "events", "incoming", "outgoing" }
  addonNS.Profile().columnWidths = { incoming = 0.5, outgoing = 0.3, events = 0.2 }
  addonNS.Profile().eventColumn = { incomingHit = "outgoing" }
  addonNS.Profile().frameStyle = { feed = { theme = "ember", alpha = 0.4, scale = 1.1 } }
  addonNS.Profile().colorOverrides = { incoming = { 0.2, 0.3, 0.4 } }
  addonNS.Profile().schoolOverrides = { [4] = { 1, 0.5, 0.1 } }
  addonNS.Profile().pinned = { "deathRecap", "summary" }
  addonNS.Profile().customProcs = { 14177 }
  addonNS.Profile().procTicks = { [1784] = false }
  local good = Logic.ExportProfile(addonNS.Profile(), false)
  addonNS.Profile().columnOrder = { "incoming", "outgoing", "events" }
  check("valid nested settings import", addonNS.ImportProfile(good) == true)
  check("valid column order is kept", addonNS.Profile().columnOrder[1] == "events", tostring(addonNS.Profile().columnOrder[1]))
  check("valid event route is kept", addonNS.Profile().eventColumn.incomingHit == "outgoing")
  check("valid window theme is kept", addonNS.Profile().frameStyle.feed.theme == "ember")

  local raw = resign("{[\"rows\"]=12,[\"blacklistText\"]=\"a\nb\"}")
  local rawValue, rawMsg = Logic.ImportProfile(raw)
  check("raw newline inside a profile string is rejected", rawValue == nil and type(rawMsg) == "string", tostring(rawMsg))
end
