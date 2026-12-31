-- Linked and independent scroll modes.
return function(check, Stub, here, addonNS)
  local Logic = addonNS.Logic
  check("scroll clamp floors a negative offset", Logic.ScrollClamp(-3, 20, 12) == 0)
  check("scroll clamp stops at the oldest row", Logic.ScrollClamp(40, 20, 12) == 8)
  check("newer count follows the offset", Logic.NewerCount(4) == 4)
  local slice = Logic.IndependentSlice({ "a", "b", "c", "d" }, 2, 1)
  check("independent slice skips newer rows", slice[1] == "b" and slice[2] == "c")

  addonNS.SetFeedLayout("three")
  addonNS.SetScrollMode("linked")
  addonNS.ClearHistory()
  for i = 1, 16 do
    addonNS.Push({ side = (i % 2 == 0) and "right" or "left", amount = i, name = "Hit" })
  end
  local wheel = addonNS.frame.scripts.OnMouseWheel
  check("feed listens for the mouse wheel", type(wheel) == "function")
  wheel(addonNS.frame, -1)
  local linked = addonNS.ColumnNewer()
  check("linked scroll moves every column together", linked.linked > 0, tostring(linked.linked))
  check("linked newer marker is shared", addonNS.ScrollOffset() == linked.linked)

  addonNS.SetScrollMode("independent")
  addonNS.ClearHistory()
  for i = 1, 16 do
    addonNS.Push({ side = "left", amount = i, name = "In" })
    addonNS.Push({ side = "right", amount = i, name = "Out" })
  end
  -- Stub cursor sits at 0, so the wheel lands on the left column.
  wheel(addonNS.frame, -1)
  local indie = addonNS.ColumnNewer()
  check("independent wheel scrolls the column under the mouse", indie.incoming > 0, tostring(indie.incoming))
  check("independent wheel leaves the other column", indie.outgoing == 0, tostring(indie.outgoing))
  addonNS.SetFeedLayout("list")
  addonNS.SetScrollMode("linked")
end
