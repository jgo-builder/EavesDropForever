-- Review round 2.
return function(check, Stub, here, addonNS)
  addonNS.SetFeedLayout("list")
  addonNS.redraw()
  addonNS.SetFeedLayout("three")
  addonNS.ClearHistory()
  addonNS.Push({ side = "left", amount = 310, name = "Eviscerate", icon = "Interface\\Icons\\Ability_Rogue_Eviscerate" })
  addonNS.Push({ side = "right", amount = 842, name = "Sinister Strike", icon = "Interface\\Icons\\Ability_Rogue_SinisterStrike" })
  addonNS.redraw()
  addonNS.SetFeedLayout("list")
  addonNS.redraw()
  local cells = addonNS.RowCells and addonNS.RowCells(1)
  local listWidths = addonNS.CellWidths and addonNS.CellWidths(1)
  check("list restores the left cell anchor", cells and cells.leftPoint == "LEFT", cells and tostring(cells.leftPoint))
  check("list restores the right cell anchor", cells and cells.rightPoint == "RIGHT", cells and tostring(cells.rightPoint))
  check("list hides the event cell", cells and cells.eventShown == false)
  check("list clears the left column width", listWidths and (listWidths.left or 0) == 0, listWidths and tostring(listWidths.left))
  check("list clears the right column width", listWidths and (listWidths.right or 0) == 0, listWidths and tostring(listWidths.right))

  addonNS.Profile().barTexture = "flat"
  addonNS.Profile().swingTimer = true
  addonNS.Profile().periodPanel = true
  addonNS.Profile().crowdControl = true
  addonNS.Fire("ED_PROFILE")
  if addonNS.SwingRefresh then addonNS.SwingRefresh() end
  if addonNS.PeriodRefresh then addonNS.PeriodRefresh() end
  if addonNS.PaintCrowd then addonNS.PaintCrowd() end
  local tracked = addonNS.TrackedBars and addonNS.TrackedBars() or {}
  check("status bars are tracked", #tracked > 0, tostring(#tracked))
  addonNS.Profile().barTexture = "shaded"
  addonNS.Fire("ED_PROFILE")
  local path = addonNS.BarTexturePath()
  local matched = #tracked > 0
  for i = 1, #tracked do
    if tracked[i].barTexture ~= path then matched = false end
  end
  check("bar texture helper reports shaded", path:find("StatusBar", 1, true) ~= nil)
  check("every existing status bar follows the shaded texture", matched, path)
  local period = _G.EavesDropForeverPeriod
  check("period bar follows the shaded texture",
    period and period.rows and period.rows[1] and period.rows[1].health
      and period.rows[1].health.barTexture == path,
    period and period.rows and period.rows[1] and period.rows[1].health and tostring(period.rows[1].health.barTexture))

  addonNS.Profile().locked = true
  addonNS.Fire("ED_PROFILE")
  local tab = _G.EavesDropForeverTab
  check("locked tab is wide enough for its text", tab and tab:GetWidth() >= 108, tab and tostring(tab:GetWidth()))
  addonNS.Profile().locked = false
  addonNS.Fire("ED_PROFILE")

  addonNS.SetFeedLayout("three")
  addonNS.SetScrollMode("independent")
  addonNS.Profile().width = 280
  addonNS.Profile().columnWidths = nil
  addonNS.frame:SetSize(280, 260)
  addonNS.redraw()
  local widths = addonNS.CellWidths and addonNS.CellWidths(1)
  local texts = addonNS.CellTexts and addonNS.CellTexts(1)
  check("outgoing cell text is clipped to its column", widths and widths.right and widths.right > 0 and widths.right < 140,
    widths and tostring(widths.right))
  check("incoming cell text is clipped to its column", widths and widths.left and widths.left > 0 and widths.left < 140,
    widths and tostring(widths.left))
  check("independent outgoing text fits its column",
    texts and widths and type(texts.right) == "string" and texts.right ~= "842 Sinister Strike"
      and texts.right:find("…", 1, true) ~= nil and (widths.right or 0) < 140,
    texts and tostring(texts.right))
  addonNS.SetScrollMode("linked")
  addonNS.Profile().width = 280
  addonNS.Profile().columnWidths = nil
  addonNS.frame:SetSize(280, 260)
  addonNS.redraw()
  widths = addonNS.CellWidths(1)
  texts = addonNS.CellTexts(1)
  check("linked outgoing text stays inside its column", widths and widths.right and widths.right > 0 and widths.right < 140,
    widths and tostring(widths.right))
  check("linked outgoing text fits its column",
    texts and widths and type(texts.right) == "string" and texts.right ~= "842 Sinister Strike"
      and texts.right:find("…", 1, true) ~= nil and (widths.right or 0) < 140,
    texts and tostring(texts.right))

  addonNS.Profile().warnings = true
  Stub.health = { player = 10 }
  Stub.healthMax = { player = 100 }
  if addonNS.PaintLowHealth then addonNS.PaintLowHealth() end
  local warn = addonNS.LowHealthAnchor and addonNS.LowHealthAnchor()
  check("low health warning sits outside the row area", warn == "BOTTOMLEFT", tostring(warn))

  addonNS.Profile().frameStyle = addonNS.Profile().frameStyle or {}
  addonNS.Profile().frameStyle.swing = { alpha = 0.6, scale = 1.2, theme = "frost" }
  addonNS.Fire("ED_PROFILE")
  local swing = _G.EavesDropForeverSwing
  check("swing window uses its own scale", swing and math.abs((swing.scale or 1) - 1.2) < 0.001, swing and tostring(swing.scale))
  check("swing window uses its own alpha", swing and math.abs((swing.alpha or 1) - 0.6) < 0.001, swing and tostring(swing.alpha))
  addonNS.SetFeedLayout("list")
  addonNS.SetScrollMode("linked")
end
