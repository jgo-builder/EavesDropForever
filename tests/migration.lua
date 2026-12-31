-- Saved-variable migration from 1.5.1 and 1.6.0.
return function(check, Stub, here, addonNS)
  local Logic = addonNS.Logic
  local old151 = {
    dbVersion = 1,
    profileMode = "shared",
    profiles = {
      shared = {
        rows = 10, scale = 1.1, alpha = 0.4, theme = "ember",
        locked = true, periodPanel = true, deathRecap = true,
      },
    },
    pos = { "CENTER", "CENTER", 40, 12 },
  }
  local m151 = Logic.Migrate(old151)
  check("1.5.1 keeps rows", m151.profiles.shared.rows == 10)
  check("1.5.1 keeps theme", m151.profiles.shared.theme == "ember")
  check("1.5.1 fills 1.7 scroll mode", m151.profiles.shared.scrollMode == "linked")
  check("1.5.1 fills three-column order", m151.profiles.shared.columnOrder[1] == "incoming")
  check("1.5.1 moves the feed position", m151.profiles.shared.frames.feed ~= nil)
  check("1.5.1 db version is 2", m151.dbVersion == 2)

  local old160 = {
    dbVersion = 1,
    profileMode = "character",
    profiles = {
      shared = { rows = 14, feedLayout = "columns", swingTimer = true, crowdControl = true },
      ["Ann-Realm"] = { rows = 8, feedLayout = "list", procTracker = true },
    },
    swingPos = { "CENTER", "CENTER", 0, -160 },
    trackerPos = { "CENTER", "CENTER", 0, 120 },
    trackerSize = { 160, 36 },
  }
  local m160 = Logic.Migrate(old160)
  check("1.6.0 keeps two-column layout", m160.profiles.shared.feedLayout == "columns")
  check("1.6.0 keeps the swing timer switch", m160.profiles.shared.swingTimer == true)
  check("1.6.0 keeps a character profile", m160.profiles["Ann-Realm"].rows == 8)
  check("1.6.0 fills debug log off", m160.profiles.shared.debugLog == false)
  check("1.6.0 moves swing position", m160.profiles.shared.frames.swing ~= nil)
  check("1.6.0 keeps tracker size", m160.profiles.shared.frames.tracker.w == 160)
  check("1.6.0 character profile gains new defaults", m160.profiles["Ann-Realm"].scrollMode == "linked")

  local again = Logic.Migrate(m160)
  check("second migrate keeps 1.6 layout", again.profiles.shared.feedLayout == "columns")

  local narrow = Logic.Migrate({
    dbVersion = 1,
    profileMode = "shared",
    profiles = { shared = { width = 240, feedLayout = "three" } },
  })
  check("migration keeps a saved width below 280", narrow.profiles.shared.width == 240,
    tostring(narrow.profiles.shared.width))
  check("migration marks a saved narrow width as chosen", narrow.profiles.shared.userWidth == true,
    tostring(narrow.profiles.shared.userWidth))
end
