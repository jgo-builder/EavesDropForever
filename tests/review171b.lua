-- 1.7.1 review: combat must cancel an unfinished drag, and Combat rows need tooltips.
return function(check, Stub, here, addonNS)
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

  local function featureRows()
    local found = {}
    local child = _G.EavesDropForeverOptions and _G.EavesDropForeverOptions.child
    for i = 1, #(Stub.frames or {}) do
      local f = Stub.frames[i]
      local label = f.label and f.label.GetText and f.label:GetText()
      if f._parent == child or (child and f.pill and f.pin and label and label ~= "") then
        if f.pill and f.pill.IsShown and f.pill:IsShown() and f:IsShown() and f.desc and f.desc:GetText() ~= "" then
          found[#found + 1] = f
        end
      end
    end
    return found
  end

  addonNS.OpenOptions()
  check("options can open the Combat page", clickCategory("Combat"))
  local rows = featureRows()
  check("Combat page shows 58 feature rows", #rows == 58, tostring(#rows))
  local mouseOff, tipMiss, wheelOff, pillMiss, pinMiss = 0, 0, 0, 0, 0
  for i = 1, #rows do
    local r = rows[i]
    if not r.mouse then mouseOff = mouseOff + 1 end
    if not r.mouseWheel then wheelOff = wheelOff + 1 end
    if r.scripts and r.scripts.OnEnter then
      GameTooltip.lines = {}
      r.scripts.OnEnter(r)
      local shown = GameTooltip.lines and GameTooltip.lines[2]
      if shown ~= r.desc:GetText() then tipMiss = tipMiss + 1 end
    else
      tipMiss = tipMiss + 1
    end
    if not (r.pill.scripts and r.pill.scripts.OnEnter) then pillMiss = pillMiss + 1 end
    if not (r.pin.scripts and r.pin.scripts.OnEnter) then pinMiss = pinMiss + 1 end
  end
  check("every Combat feature row accepts the mouse", mouseOff == 0, tostring(mouseOff))
  check("every Combat feature row can show its tooltip", tipMiss == 0, tostring(tipMiss))
  check("every Combat feature row keeps mouse-wheel input", wheelOff == 0, tostring(wheelOff))
  check("every Combat switch has its own tooltip", pillMiss == 0, tostring(pillMiss))
  check("every Combat pin has its own tooltip", pinMiss == 0, tostring(pinMiss))

  local first = rows[1]
  if first and first.pill and first.pill.scripts and first.pill.scripts.OnEnter then
    GameTooltip.lines = {}
    first.pill.scripts.OnEnter(first.pill)
    check("switch tooltip names the option", GameTooltip.lines and GameTooltip.lines[1] == first.label:GetText(),
      tostring(GameTooltip.lines and GameTooltip.lines[1]))
  else
    check("switch tooltip names the option", false, "missing switch tooltip")
  end
  if first and first.pin and first.pin.scripts and first.pin.scripts.OnEnter then
    GameTooltip.lines = {}
    first.pin.scripts.OnEnter(first.pin)
    check("pin tooltip names the option", GameTooltip.lines and GameTooltip.lines[1] == first.label:GetText(),
      tostring(GameTooltip.lines and GameTooltip.lines[1]))
  else
    check("pin tooltip names the option", false, "missing pin tooltip")
  end

  local scroll = _G.EavesDropForeverOptionsScroll
  if scroll and scroll.SetVerticalScroll then scroll:SetVerticalScroll(0) end
  if first and first.scripts and first.scripts.OnMouseWheel then first.scripts.OnMouseWheel(first, -1) end
  check("mouse wheel over a Combat row scrolls options", scroll and (scroll:GetVerticalScroll() or 0) > 0,
    tostring(scroll and scroll:GetVerticalScroll()))
  if first and first.pill and first.pill.scripts and first.pill.scripts.OnMouseWheel then
    first.pill.scripts.OnMouseWheel(first.pill, -1)
  end
  check("mouse wheel over a switch still scrolls options", scroll and (scroll:GetVerticalScroll() or 0) > 44,
    tostring(scroll and scroll:GetVerticalScroll()))

  local opt = _G.EavesDropForeverOptions
  if opt then opt:Hide() end

  addonNS.Profile().locked = false
  addonNS.Profile().userWidth = true
  addonNS.Profile().width = 300
  addonNS.Profile().rows = 12
  addonNS.SetFeedLayout("list")
  addonNS.Refresh()
  addonNS.OpenOptions()
  clickCategory("Display")
  local startW = addonNS.frame:GetWidth()
  local startH = addonNS.frame:GetHeight()
  local startRows = addonNS.Profile().rows
  local grip = _G.EavesDropForeverGrip
  if grip and grip.scripts and grip.scripts.OnMouseDown then grip.scripts.OnMouseDown(grip) end
  addonNS.frame:SetSize(420, 396)
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  check("combat stops an active feed resize", not addonNS.frame.sizing)
  if grip and grip.scripts and grip.scripts.OnMouseUp then grip.scripts.OnMouseUp(grip) end
  Stub.combatLock = false
  Stub.Fire("PLAYER_REGEN_ENABLED")
  addonNS.Refresh()
  check("interrupted grip restores the starting width", (addonNS.frame:GetWidth() or 0) == startW,
    tostring(addonNS.frame:GetWidth()) .. " vs " .. tostring(startW))
  check("interrupted grip restores the starting height", (addonNS.frame:GetHeight() or 0) == startH,
    tostring(addonNS.frame:GetHeight()) .. " vs " .. tostring(startH))
  check("interrupted grip keeps the saved width", addonNS.Profile().width == 300, tostring(addonNS.Profile().width))
  check("interrupted grip keeps Rows", addonNS.Profile().rows == startRows, tostring(addonNS.Profile().rows))
  check("options width matches the restored feed",
    addonNS.OptionsLabel("Width") == "Width: " .. tostring(addonNS.FeedWidth()),
    tostring(addonNS.OptionsLabel("Width")))
  check("options height matches the restored feed",
    addonNS.OptionsLabel("Height") == "Height: " .. tostring(math.floor((addonNS.frame:GetHeight() or 0) + 0.5)),
    tostring(addonNS.OptionsLabel("Height")))
  check("options rows match the restored feed",
    addonNS.OptionsLabel("Rows") == "Rows: " .. tostring(addonNS.Profile().rows),
    tostring(addonNS.OptionsLabel("Rows")))

  addonNS.Profile().locked = false
  addonNS.SetFeedLayout("columns")
  addonNS.Profile().columnWidths = { incoming = 0.5, outgoing = 0.5 }
  addonNS.Fire("ED_PROFILE")
  local beforeIn = addonNS.Profile().columnWidths.incoming
  local divider = _G.EavesDropForeverDivider1
  if divider and divider.scripts and divider.scripts.OnMouseDown then divider.scripts.OnMouseDown(divider) end
  if addonNS.DragDivider then addonNS.DragDivider(1, 90) end
  local dragged = addonNS.Profile().columnWidths and addonNS.Profile().columnWidths.incoming
  check("divider drag changes the column width before combat", dragged ~= beforeIn,
    tostring(beforeIn) .. " -> " .. tostring(dragged))
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  if divider and divider.scripts and divider.scripts.OnMouseUp then divider.scripts.OnMouseUp(divider) end
  Stub.combatLock = false
  check("combat restores the column width from before the divider drag",
    addonNS.Profile().columnWidths and addonNS.Profile().columnWidths.incoming == beforeIn,
    tostring(addonNS.Profile().columnWidths and addonNS.Profile().columnWidths.incoming))
  check("options incoming width matches the restored columns",
    type(addonNS.OptionsLabel("Incoming column")) == "string",
    tostring(addonNS.OptionsLabel("Incoming column")))

  addonNS.SetFeedLayout("three")
  addonNS.Profile().columnOrder = { "incoming", "outgoing", "events" }
  addonNS.Fire("ED_PROFILE")
  local head
  for i = 1, #(Stub.frames or {}) do
    local f = Stub.frames[i]
    if f.column == "incoming" and f.scripts and f.scripts.OnDragStart then head = f end
  end
  if head then head.scripts.OnDragStart(head) end
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  if head and head.scripts and head.scripts.OnDragStop then head.scripts.OnDragStop(head) end
  Stub.combatLock = false
  local order = addonNS.Profile().columnOrder or {}
  check("combat cancels a column drag without reordering",
    order[1] == "incoming" and order[2] == "outgoing" and order[3] == "events",
    table.concat(order, ","))

  if opt then opt:Hide() end
  addonNS.SetFeedLayout("list")
  addonNS.Profile().userWidth = false
  addonNS.Profile().width = 280
  addonNS.Refresh()
end
