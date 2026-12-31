-- Review round 4: keep a chosen feed width, and do not save the automatic three-column size.
return function(check, Stub, here, addonNS)
  local function clickDisplay()
    addonNS.OpenOptions()
    for i = 1, #(Stub.frames or {}) do
      local f = Stub.frames[i]
      if f.GetText and f:GetText() == "Display" and f.scripts and f.scripts.OnClick then
        f.scripts.OnClick(f)
        return
      end
    end
  end

  local function widthLabel()
    local opt = _G.EavesDropForeverOptions
    local row = opt and opt.widthRow
    return row and row.label and row.label:GetText() or ""
  end

  addonNS.Profile().userWidth = false
  addonNS.Profile().width = 280
  addonNS.SetFeedLayout("list")
  addonNS.Refresh()

  addonNS.ChooseFeedWidth(240)
  addonNS.SetFeedLayout("three")
  addonNS.Refresh()
  check("a chosen width of 240 stays in three columns", (addonNS.frame:GetWidth() or 0) == 240,
    tostring(addonNS.frame:GetWidth()))
  check("a chosen width of 240 stays saved", addonNS.Profile().width == 240, tostring(addonNS.Profile().width))

  addonNS.ChooseFeedWidth(260)
  addonNS.SetFeedLayout("list")
  addonNS.Refresh()
  addonNS.SetFeedLayout("three")
  addonNS.Refresh()
  check("a chosen width of 260 stays in three columns", (addonNS.frame:GetWidth() or 0) == 260,
    tostring(addonNS.frame:GetWidth()))

  addonNS.Profile().userWidth = false
  addonNS.Profile().width = 280
  addonNS.SetFeedLayout("three")
  addonNS.Refresh()
  check("three columns still open at 480 when no width was chosen", (addonNS.frame:GetWidth() or 0) == 480,
    tostring(addonNS.frame:GetWidth()))

  local grip = _G.EavesDropForeverGrip
  addonNS.frame:SetSize(240, addonNS.frame:GetHeight() or 260)
  if grip and grip.scripts and grip.scripts.OnMouseUp then grip.scripts.OnMouseUp(grip) end
  check("resizing three columns to 240 keeps 240", (addonNS.frame:GetWidth() or 0) == 240,
    tostring(addonNS.frame:GetWidth()))
  check("a grip resize marks the width as chosen", addonNS.Profile().userWidth == true,
    tostring(addonNS.Profile().userWidth))

  addonNS.frame:SetSize(280, addonNS.frame:GetHeight() or 260)
  if grip and grip.scripts and grip.scripts.OnMouseUp then grip.scripts.OnMouseUp(grip) end
  check("resizing three columns to 280 keeps 280", (addonNS.frame:GetWidth() or 0) == 280,
    tostring(addonNS.frame:GetWidth()))

  addonNS.Profile().userWidth = false
  addonNS.Profile().width = 280
  addonNS.SetFeedLayout("three")
  addonNS.Refresh()
  local stop = addonNS.frame.scripts and addonNS.frame.scripts.OnDragStop
  if stop then stop(addonNS.frame) end
  check("moving the default three-column feed does not save 480", addonNS.Profile().width == 280,
    tostring(addonNS.Profile().width))
  addonNS.SetFeedLayout("list")
  addonNS.Refresh()
  check("leaving three columns after a move returns to 280", (addonNS.frame:GetWidth() or 0) == 280,
    tostring(addonNS.frame:GetWidth()))

  addonNS.Profile().userWidth = false
  addonNS.Profile().width = 280
  addonNS.SetFeedLayout("three")
  addonNS.Refresh()
  clickDisplay()
  check("the Width option shows the three-column width in use", widthLabel() == "Width: 480", widthLabel())
  local opt = _G.EavesDropForeverOptions
  local row = opt and opt.widthRow
  if row and row.scripts and row.scripts.OnMouseUp then row.scripts.OnMouseUp(row, "RightButton") end
  check("lowering Width from the live three-column size uses 470", (addonNS.frame:GetWidth() or 0) == 470,
    tostring(addonNS.frame:GetWidth()))
  check("lowering Width saves the chosen size", addonNS.Profile().width == 470, tostring(addonNS.Profile().width))
  check("lowering Width updates the option label", widthLabel() == "Width: 470", widthLabel())

  addonNS.Profile().userWidth = false
  addonNS.Profile().width = 280
  addonNS.SetFeedLayout("list")
  addonNS.SetScrollMode("linked")
  addonNS.Refresh()
  if opt then opt:Hide() end
end
