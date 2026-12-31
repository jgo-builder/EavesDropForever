-- Column routing for the three-column feed.
return function(check, Stub, here, addonNS)
  local Logic = addonNS.Logic
  local p = Logic.DefaultProfile()
  check("incoming hit routes left", Logic.ColumnFor({ side = "left", key = 4 }, p) == "incoming")
  check("incoming heal routes left", Logic.ColumnFor({ side = "left", key = "heal" }, p) == "incoming")
  check("buff on you routes left", Logic.ColumnFor({ side = "left", colorKey = "buff" }, p) == "incoming")
  check("debuff on you routes left", Logic.ColumnFor({ side = "left", colorKey = "debuff" }, p) == "incoming")
  check("outgoing hit routes middle", Logic.ColumnFor({ side = "right", key = 1 }, p) == "outgoing")
  check("outgoing heal routes middle", Logic.ColumnFor({ side = "right", key = "heal" }, p) == "outgoing")
  check("experience routes right", Logic.ColumnFor({ side = "mid", colorKey = "xp" }, p) == "events")
  check("reputation routes right", Logic.ColumnFor({ side = "mid", colorKey = "rep" }, p) == "events")
  check("honor routes right", Logic.ColumnFor({ side = "mid", colorKey = "honor" }, p) == "events")
  check("loot routes right", Logic.ColumnFor({ side = "mid", colorKey = "loot" }, p) == "events")
  check("money routes right", Logic.ColumnFor({ side = "mid", colorKey = "money" }, p) == "events")
  check("skill routes right", Logic.ColumnFor({ side = "mid", colorKey = "skill" }, p) == "events")
  check("level up routes right", Logic.ColumnFor({ side = "mid", word = "Level 12" }, p) == "events")

  p.eventColumn = { xp = "incoming" }
  check("options can move an event type", Logic.ColumnFor({ side = "mid", colorKey = "xp" }, p) == "incoming")

  addonNS.SetFeedLayout("three")
  check("three column layout stored", addonNS.Profile().feedLayout == "three")
  addonNS.Profile().columnOrder = { "events", "incoming", "outgoing" }
  check("column order can be rearranged", addonNS.Profile().columnOrder[1] == "events")
  addonNS.Profile().columnOrder = { "incoming", "outgoing", "events" }
  addonNS.SetFeedLayout("list")
end
