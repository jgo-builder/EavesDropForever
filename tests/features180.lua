-- 1.8.0: column width edits, layout button, resize readout, profile share.
return function(check, Stub, here, addonNS)
  local Logic = addonNS.Logic

  local widths = Logic.SetColumnShare({ incoming = 0.5, outgoing = 0.5 }, { "incoming", "outgoing" }, "incoming", 0.62, 0.12)
  check("column share raises incoming", math.abs(widths.incoming - 0.62) < 0.001, tostring(widths.incoming))
  check("column share keeps the minimum", Logic.SetColumnShare(widths, { "incoming", "outgoing" }, "incoming", 0.01, 0.12).incoming >= 0.12)
  check("column shares still sum to 1", math.abs((widths.incoming + widths.outgoing) - 1) < 0.001)

  addonNS.Profile().columnWidthEdit = true
  addonNS.Profile().layoutButton = true
  addonNS.Profile().resizeReadout = true
  addonNS.Profile().profileShare = true
  addonNS.Profile().sharePositions = false
  addonNS.SetFeedLayout("columns")
  addonNS.Profile().columnWidths = { incoming = 0.5, outgoing = 0.5 }
  addonNS.Fire("ED_PROFILE")
  addonNS.OpenOptions()
  local function clickCategory(name)
    for i = 1, #(Stub.frames or {}) do
      local f = Stub.frames[i]
      if f.GetText and f:GetText() == name and f.scripts and f.scripts.OnClick then
        f.scripts.OnClick(f)
        return true
      end
    end
    return false
  end
  clickCategory("Display")
  local before = addonNS.OptionsLabel("Incoming column")
  local row
  for i = 1, #(Stub.frames or {}) do
    local f = Stub.frames[i]
    if f.label and f.label.GetText and f.label:GetText() == before and f.scripts and f.scripts.OnMouseUp then row = f end
  end
  if row then row.scripts.OnMouseUp(row, "LeftButton") end
  local after = addonNS.OptionsLabel("Incoming column")
  check("options can raise a column width", type(after) == "string" and after ~= before, tostring(before) .. " -> " .. tostring(after))
  local raised = addonNS.Profile().columnWidths.incoming
  if addonNS.DragDivider then addonNS.DragDivider(1, 40) end
  local divider = _G.EavesDropForeverDivider1
  if divider and divider.scripts and divider.scripts.OnMouseUp then divider.scripts.OnMouseUp(divider) end
  check("options column width follows a later divider drag",
    addonNS.OptionsLabel("Incoming column") ~= after, tostring(addonNS.OptionsLabel("Incoming column")))
  check("divider drag changed the stored incoming share", addonNS.Profile().columnWidths.incoming ~= raised,
    tostring(addonNS.Profile().columnWidths.incoming))

  addonNS.Profile().columnWidthEdit = false
  addonNS.Fire("ED_PROFILE")
  local lockedShare = addonNS.Profile().columnWidths.incoming
  clickCategory("Display")
  local lockedLabel = addonNS.OptionsLabel("Incoming column")
  for i = 1, #(Stub.frames or {}) do
    local f = Stub.frames[i]
    if f.label and f.label.GetText and f.label:GetText() == lockedLabel and f.scripts and f.scripts.OnMouseUp then
      f.scripts.OnMouseUp(f, "LeftButton")
    end
  end
  check("column width edit off leaves the share alone", addonNS.Profile().columnWidths.incoming == lockedShare,
    tostring(addonNS.Profile().columnWidths.incoming))

  addonNS.SetFeedLayout("list")
  local layoutBtn = _G.EavesDropForeverLayout
  check("layout button exists", layoutBtn ~= nil)
  if layoutBtn and layoutBtn.scripts and layoutBtn.scripts.OnClick then layoutBtn.scripts.OnClick(layoutBtn) end
  check("layout button switches to two columns", addonNS.Profile().feedLayout == "columns", tostring(addonNS.Profile().feedLayout))
  if layoutBtn and layoutBtn.scripts and layoutBtn.scripts.OnEnter then
    layoutBtn.scripts.OnEnter(layoutBtn)
    check("layout button has a tooltip", GameTooltip.lines and GameTooltip.lines[1] == "Feed layout",
      tostring(GameTooltip.lines and GameTooltip.lines[1]))
  end
  addonNS.Profile().layoutButton = false
  addonNS.Fire("ED_PROFILE")
  check("layout button hides when turned off", layoutBtn and not layoutBtn:IsShown())
  addonNS.Profile().layoutButton = true
  addonNS.Fire("ED_PROFILE")

  addonNS.Profile().locked = false
  addonNS.Profile().resizeReadout = true
  addonNS.Refresh()
  local grip = _G.EavesDropForeverGrip
  if grip and grip.scripts and grip.scripts.OnMouseDown then grip.scripts.OnMouseDown(grip) end
  addonNS.frame:SetSize(333, 222)
  if addonNS.frame.scripts and addonNS.frame.scripts.OnSizeChanged then
    addonNS.frame.scripts.OnSizeChanged(addonNS.frame, 333, 222)
  end
  check("resize readout shows width and height while dragging",
    addonNS.SizeReadout and addonNS.SizeReadout() == "333 x 222",
    tostring(addonNS.SizeReadout and addonNS.SizeReadout()))
  if grip and grip.scripts and grip.scripts.OnMouseUp then grip.scripts.OnMouseUp(grip) end
  check("resize readout hides on release", addonNS.SizeReadout and addonNS.SizeReadout() == nil,
    tostring(addonNS.SizeReadout and addonNS.SizeReadout()))
  addonNS.Profile().resizeReadout = false
  addonNS.Fire("ED_PROFILE")
  if grip and grip.scripts and grip.scripts.OnMouseDown then grip.scripts.OnMouseDown(grip) end
  check("resize readout stays hidden when turned off", addonNS.SizeReadout and addonNS.SizeReadout() == nil)
  if grip and grip.scripts and grip.scripts.OnMouseUp then grip.scripts.OnMouseUp(grip) end
  addonNS.Profile().resizeReadout = true

  local exported = Logic.ExportProfile(addonNS.Profile(), false)
  check("export starts with the 1.8 marker", type(exported) == "string" and exported:sub(1, 6) == "EDF180", tostring(exported and exported:sub(1, 12)))
  check("export omits history", exported and not exported:find("[\"history\"]", 1, true))
  local imported, withPos = Logic.ImportProfile(exported)
  check("export round-trips", type(imported) == "table" and imported.rows == addonNS.Profile().rows)
  check("export without positions says so", withPos == false)
  local bad, badMsg = Logic.ImportProfile("not a profile")
  check("bad profile string is rejected", bad == nil and type(badMsg) == "string", tostring(badMsg))
  local old, oldMsg = Logic.ImportProfile("EDF171|0|1|{[\"rows\"]=12}")
  check("old profile string is rejected", old == nil and oldMsg:find("older", 1, true) ~= nil, tostring(oldMsg))
  local damaged = exported:gsub("EDF180|0|%d+|", "EDF180|0|1|", 1)
  local hurt, hurtMsg = Logic.ImportProfile(damaged)
  check("damaged profile string is rejected", hurt == nil and type(hurtMsg) == "string", tostring(hurtMsg))

  addonNS.Profile().rows = 9
  local packed = Logic.ExportProfile(addonNS.Profile(), false)
  addonNS.Profile().rows = 12
  check("import applies the exported rows", addonNS.ImportProfile(packed) and addonNS.Profile().rows == 9,
    tostring(addonNS.Profile().rows))

  addonNS.Profile().profileShare = false
  addonNS.Fire("ED_PROFILE")
  check("profile share boxes hide when turned off",
    _G.EavesDropForeverExport and not _G.EavesDropForeverExport:IsShown())
  addonNS.Profile().profileShare = true
  addonNS.Profile().columnWidthEdit = true
  addonNS.SetFeedLayout("list")
  addonNS.Refresh()
  local opt = _G.EavesDropForeverOptions
  if opt then opt:Hide() end
end
