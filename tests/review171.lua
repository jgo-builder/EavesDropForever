-- 1.7.1: Options mirrors feed state changed from outside the options window.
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

  addonNS.Profile().locked = false
  addonNS.Profile().userWidth = false
  addonNS.Profile().width = 280
  addonNS.Profile().rows = 12
  addonNS.Profile().scale = 1
  addonNS.Profile().alpha = 0.5
  addonNS.Profile().frameStyle = addonNS.Profile().frameStyle or {}
  addonNS.Profile().frameStyle.feed = nil
  addonNS.SetFeedLayout("list")
  addonNS.Refresh()
  addonNS.OpenOptions()
  check("options can open the Display page", clickCategory("Display"))

  local grip = _G.EavesDropForeverGrip
  addonNS.frame:SetSize(320, addonNS.frame:GetHeight() or 260)
  if grip and grip.scripts and grip.scripts.OnMouseUp then grip.scripts.OnMouseUp(grip) end
  check("options width follows the resize grip", addonNS.OptionsLabel("Width") == "Width: 320",
    tostring(addonNS.OptionsLabel("Width")))
  check("options rows follow the resize grip", addonNS.OptionsLabel("Rows") == "Rows: " .. tostring(addonNS.Profile().rows),
    tostring(addonNS.OptionsLabel("Rows")))
  check("options height follows the resize grip",
    addonNS.OptionsLabel("Height") == "Height: " .. tostring(math.floor((addonNS.frame:GetHeight() or 0) + 0.5)),
    tostring(addonNS.OptionsLabel("Height")))

  addonNS.SetFeedLayout("columns")
  check("options layout follows a layout switch", addonNS.OptionsLabel("Feed layout") == "Feed layout: columns",
    tostring(addonNS.OptionsLabel("Feed layout")))
  check("options width follows a layout switch",
    addonNS.OptionsLabel("Width") == "Width: " .. tostring(addonNS.FeedWidth()),
    tostring(addonNS.OptionsLabel("Width")))

  SlashCmdList.EAVESDROP("rows 9")
  check("options rows follow the rows slash command", addonNS.OptionsLabel("Rows") == "Rows: 9",
    tostring(addonNS.OptionsLabel("Rows")))

  addonNS.Profile().frameStyle.feed = { scale = 1.2, alpha = 0.8 }
  addonNS.Fire("ED_PROFILE")
  SlashCmdList.EAVESDROP("scale 1.1")
  check("slash scale updates the live feed scale", addonNS.frame:GetScale() == 1.1,
    tostring(addonNS.frame.GetScale and addonNS.frame:GetScale()))
  check("options scale follows the slash command", addonNS.OptionsLabel("Scale") == "Scale: 1.1",
    tostring(addonNS.OptionsLabel("Scale")))
  SlashCmdList.EAVESDROP("alpha 0.4")
  check("options alpha follows the slash command", addonNS.OptionsLabel("Background alpha") == "Background alpha: 0.4",
    tostring(addonNS.OptionsLabel("Background alpha")))

  SlashCmdList.EAVESDROP("lock")
  check("options lock follows the lock slash command", addonNS.OptionsLabel("Lock frame") == "Lock frame: on",
    tostring(addonNS.OptionsLabel("Lock frame")))
  SlashCmdList.EAVESDROP("lock")

  addonNS.SetFeedLayout("columns")
  addonNS.Profile().locked = false
  addonNS.Profile().columnWidths = { incoming = 0.5, outgoing = 0.5 }
  addonNS.Fire("ED_PROFILE")
  local before = addonNS.OptionsLabel("Incoming column")
  if addonNS.DragDivider then addonNS.DragDivider(1, 90) end
  local divider = _G.EavesDropForeverDivider1
  if divider and divider.scripts and divider.scripts.OnMouseUp then divider.scripts.OnMouseUp(divider) end
  local incoming = addonNS.OptionsLabel("Incoming column")
  check("options column width follows a divider drag",
    type(incoming) == "string" and incoming ~= before and incoming:find("Incoming column:", 1, true) == 1,
    tostring(before) .. " -> " .. tostring(incoming))

  addonNS.Profile().locked = false
  addonNS.frame:SetSize(600, addonNS.frame:GetHeight() or 260)
  if grip and grip.scripts and grip.scripts.OnMouseUp then grip.scripts.OnMouseUp(grip) end
  check("options width follows a grip resize past 480", addonNS.OptionsLabel("Width") == "Width: 600",
    tostring(addonNS.OptionsLabel("Width")))
  local widthRow = _G.EavesDropForeverOptions and _G.EavesDropForeverOptions.widthRow
  if widthRow and widthRow.scripts and widthRow.scripts.OnMouseUp then
    widthRow.scripts.OnMouseUp(widthRow, "RightButton")
  end
  check("lowering Width from 600 stays above the old 480 cap", (addonNS.frame:GetWidth() or 0) == 590,
    tostring(addonNS.frame:GetWidth()))
  check("options width follows a Width click past 480", addonNS.OptionsLabel("Width") == "Width: 590",
    tostring(addonNS.OptionsLabel("Width")))

  addonNS.Profile().frameStyle = addonNS.Profile().frameStyle or {}
  addonNS.Profile().frameStyle.feed = { theme = "ember" }
  addonNS.Fire("ED_PROFILE")
  local graphite
  for i = 1, #(Stub.frames or {}) do
    local f = Stub.frames[i]
    if f.themeId == "graphite" and f.scripts and f.scripts.OnClick then graphite = f end
  end
  if graphite then graphite.scripts.OnClick(graphite) end
  check("a theme button updates a per-feed theme",
    addonNS.Profile().theme == "graphite" and addonNS.Profile().frameStyle.feed.theme == "graphite",
    tostring(addonNS.Profile().theme) .. " / " .. tostring(addonNS.Profile().frameStyle.feed.theme))

  addonNS.Profile().farmStats = true
  addonNS.Profile().farmWindow = true
  addonNS.Fire("ED_PROFILE")
  addonNS.OpenFarm()
  check("farm window opens when allowed", _G.EavesDropForeverFarm and _G.EavesDropForeverFarm:IsShown())
  addonNS.Profile().farmWindow = false
  addonNS.Fire("ED_PROFILE")
  check("farm window hides when the switch is off", _G.EavesDropForeverFarm and not _G.EavesDropForeverFarm:IsShown())
  addonNS.OpenFarm()
  check("farm window stays closed when the switch is off",
    not (_G.EavesDropForeverFarm and _G.EavesDropForeverFarm:IsShown()))
  addonNS.Profile().farmStats = false
  addonNS.Profile().farmWindow = true
  addonNS.Fire("ED_PROFILE")

  local savedWidth = addonNS.Profile().width
  Stub.combatLock = true
  addonNS.frame:SetSize(640, addonNS.frame:GetHeight() or 260)
  if grip and grip.scripts and grip.scripts.OnMouseUp then grip.scripts.OnMouseUp(grip) end
  check("a grip resize during combat lockdown does not save the width", addonNS.Profile().width == savedWidth,
    tostring(addonNS.Profile().width))
  local widthsBefore = addonNS.Profile().columnWidths and addonNS.Profile().columnWidths.incoming
  addonNS.SetFeedLayout("columns")
  if addonNS.DragDivider then addonNS.DragDivider(1, 40) end
  check("a divider drag during combat lockdown leaves column widths",
    (addonNS.Profile().columnWidths and addonNS.Profile().columnWidths.incoming) == widthsBefore,
    tostring(addonNS.Profile().columnWidths and addonNS.Profile().columnWidths.incoming))
  Stub.combatLock = false

  SlashCmdList.EAVESDROP("reset")
  check("options width follows a profile reset", addonNS.OptionsLabel("Width") == "Width: 280",
    tostring(addonNS.OptionsLabel("Width")))
  check("options lock follows a profile reset", addonNS.OptionsLabel("Lock frame") == "Lock frame: off",
    tostring(addonNS.OptionsLabel("Lock frame")))
  check("options rows follow a profile reset", addonNS.OptionsLabel("Rows") == "Rows: 12",
    tostring(addonNS.OptionsLabel("Rows")))

  local opt = _G.EavesDropForeverOptions
  if opt then opt:Hide() end
  addonNS.SetFeedLayout("list")
  addonNS.Refresh()
end
