-- Review round 3: readable column text and a low-health warning clear of scroll notes.
return function(check, Stub, here, addonNS)
  local function fillThree()
    addonNS.SetFeedLayout("three")
    addonNS.ClearHistory()
    addonNS.Push({ side = "left", amount = 310, name = "Eviscerate", icon = "Interface\\Icons\\Ability_Rogue_Eviscerate" })
    addonNS.Push({ side = "left", amount = 86, name = "Sinister Strike", icon = "Interface\\Icons\\Ability_Rogue_SinisterStrike" })
    addonNS.Push({ side = "right", amount = 842, name = "Sinister Strike", icon = "Interface\\Icons\\Ability_Rogue_SinisterStrike" })
    addonNS.Push({
      side = "right", amount = 1260, name = "Eviscerate", crit = true,
      icon = "Interface\\Icons\\Ability_Rogue_Eviscerate",
    })
    addonNS.redraw()
  end

  local function findText(side, want)
    for i = 1, 12 do
      local texts = addonNS.CellTexts(i)
      if texts and texts[side] == want then return texts[side] end
    end
    local texts = addonNS.CellTexts(1)
    return texts and texts[side] or ""
  end

  addonNS.Profile().userWidth = false
  addonNS.Profile().width = 280
  addonNS.SetScrollMode("linked")
  fillThree()
  addonNS.Refresh()
  check("three-column default width shows the full feed", (addonNS.frame:GetWidth() or 0) >= 480,
    tostring(addonNS.frame:GetWidth()))
  check("linked incoming keeps 310 Eviscerate", findText("left", "310 Eviscerate") == "310 Eviscerate",
    findText("left", "310 Eviscerate"))
  local critName = findText("right", "1.26k! Eviscerate")
  if critName ~= "1.26k! Eviscerate" then
    for i = 1, 12 do
      local texts = addonNS.CellTexts(i)
      if texts and type(texts.right) == "string" and texts.right:find("Eviscerate", 1, true)
        and texts.right:find("!", 1, true) and not texts.right:find("…", 1, true) then
        critName = texts.right
        break
      end
    end
  end
  check("linked outgoing keeps the crit name",
    type(critName) == "string" and critName:find("Eviscerate", 1, true) ~= nil and critName:find("…", 1, true) == nil,
    tostring(critName))
  check("linked outgoing keeps 842 Sinister Strike", findText("right", "842 Sinister Strike") == "842 Sinister Strike",
    findText("right", "842 Sinister Strike"))

  addonNS.SetScrollMode("independent")
  addonNS.redraw()
  check("independent incoming keeps 310 Eviscerate", findText("left", "310 Eviscerate") == "310 Eviscerate",
    findText("left", "310 Eviscerate"))
  check("independent outgoing keeps 842 Sinister Strike", findText("right", "842 Sinister Strike") == "842 Sinister Strike",
    findText("right", "842 Sinister Strike"))

  addonNS.SetFeedLayout("columns")
  addonNS.Profile().width = 280
  addonNS.Refresh()
  addonNS.ClearHistory()
  addonNS.Push({ side = "right", amount = 842, name = "Sinister Strike", icon = "Interface\\Icons\\Ability_Rogue_SinisterStrike" })
  addonNS.redraw()
  texts = addonNS.CellTexts(1)
  check("two-column keeps 842 Sinister Strike when it fits", texts and texts.right == "842 Sinister Strike",
    texts and tostring(texts.right))
  local widths = addonNS.CellWidths(1)
  check("two-column outgoing text is measured against its cell",
    widths and widths.right and widths.right > 0,
    widths and tostring(widths.right))

  fillThree()
  addonNS.SetScrollMode("independent")
  addonNS.Profile().width = 280
  addonNS.frame:SetSize(280, 260)
  addonNS.redraw()
  local shortened = ""
  for i = 1, 12 do
    local texts = addonNS.CellTexts(i)
    if texts and type(texts.left) == "string" and texts.left:find("…", 1, true) then
      shortened = texts.left
      break
    end
  end
  local widths = addonNS.CellWidths(1)
  check("a narrow column shortens only the overflow",
    type(shortened) == "string" and shortened:find("…", 1, true) ~= nil,
    tostring(shortened))
  check("shortened text reports a cell width", widths and (widths.left or 0) > 0, widths and tostring(widths.left))

  addonNS.Profile().width = 280
  addonNS.SetFeedLayout("list")
  addonNS.Refresh()
  check("leaving three columns restores the list width", (addonNS.frame:GetWidth() or 0) == 280,
    tostring(addonNS.frame:GetWidth()))

  addonNS.SetFeedLayout("three")
  addonNS.SetScrollMode("independent")
  addonNS.ClearHistory()
  for i = 1, 16 do
    addonNS.Push({ side = "left", amount = i, name = "Eviscerate" })
  end
  local wheel = addonNS.frame.scripts.OnMouseWheel
  wheel(addonNS.frame, -1)
  check("scrolled incoming column shows its newer note",
    addonNS.NewerNote and addonNS.NewerNote(1) ~= nil, tostring(addonNS.NewerNote and addonNS.NewerNote(1)))
  addonNS.Profile().warnings = true
  Stub.health = { player = 100 }
  Stub.healthMax = { player = 1000 }
  addonNS.PaintLowHealth()
  check("low health warning is visible while scrolled", addonNS.LowHealthShown() == "Low health",
    tostring(addonNS.LowHealthShown()))
  check("low health warning sits above the newer notes", (addonNS.LowHealthLift() or 0) >= 44,
    tostring(addonNS.LowHealthLift()))

  addonNS.SetFeedLayout("columns")
  addonNS.Profile().width = 220
  addonNS.Refresh()
  addonNS.ClearHistory()
  addonNS.Push({
    side = "right", amount = Stub.Secret(842), name = "Sinister Strike",
    icon = "Interface\\Icons\\Ability_Rogue_SinisterStrike",
  })
  addonNS.redraw()
  texts = addonNS.CellTexts(1)
  check("secret outgoing text is left untouched",
    texts and type(texts.right) == "string" and texts.right:find("…", 1, true) == nil,
    texts and tostring(texts.right))

  Stub.health = nil
  Stub.healthMax = nil
  addonNS.PaintLowHealth()
  check("healthy player hides the low health warning", addonNS.LowHealthShown() == nil,
    tostring(addonNS.LowHealthShown()))
  addonNS.Profile().width = 280
  addonNS.SetFeedLayout("list")
  addonNS.SetScrollMode("linked")
  addonNS.Refresh()
end
