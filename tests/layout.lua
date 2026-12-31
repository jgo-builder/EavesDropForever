-- Layout and resize math.
return function(check, Stub, here, addonNS)
  local Logic = addonNS.Logic
  local w, h = Logic.ClampSize(10, 10, Logic.FRAME_BOUNDS.feed)
  check("resize clamps to the feed minimum", w == 200 and h == 80)
  w, h = Logic.ClampSize(2000, 2000, Logic.FRAME_BOUNDS.feed)
  check("resize clamps to the feed maximum", w == 780 and h == 640)
  w, h = Logic.ClampSize(320, 240, Logic.FRAME_BOUNDS.feed)
  check("resize keeps a size inside the bounds", w == 320 and h == 240)

  local widths = Logic.NormalizeWidths({ incoming = 0.5, outgoing = 0.5, events = 0.5 })
  local sum = widths.incoming + widths.outgoing + widths.events
  check("column widths normalize to 1", math.abs(sum - 1) < 0.001, tostring(sum))
  local px = Logic.ColumnPixels(300, { incoming = 0.5, outgoing = 0.25, events = 0.25 })
  check("column pixels fill the frame", px.incoming + px.outgoing + px.events == 300,
    tostring(px.incoming + px.outgoing + px.events))
  check("wider column gets more pixels", px.incoming > px.outgoing)

  check("resize grows the row count", Logic.ResizeRows(262, 20, 0, 22) == 12)
  check("resize keeps at least five rows", Logic.ResizeRows(40, 20, 0, 22) == 5)
  check("resize caps at thirty rows", Logic.ResizeRows(2000, 20, 0, 22) == 30)
  check("row spacing lowers the row count", Logic.ResizeRows(262, 20, 4, 22) < 12)

  addonNS.Profile().locked = false
  addonNS.frame:SetSize(360, 280)
  local grip = _G.EavesDropForeverGrip
  check("feed has a resize grip", grip ~= nil)
  if grip and grip.scripts and grip.scripts.OnMouseUp then
    grip.scripts.OnMouseUp(grip)
  end
  check("grip release keeps the feed inside its bounds",
    addonNS.frame:GetWidth() >= 200 and addonNS.frame:GetWidth() <= 780)
end
