-- Thousands of rows through the history ring and the feed redraw.
return function(check, Stub, here, addonNS)
  addonNS.Profile().historyCap = 800
  addonNS.ClearHistory()
  local t0 = os.clock()
  for i = 1, 3000 do
    Stub.now = Stub.now + 0.01
    local side = (i % 3 == 0) and "mid" or ((i % 2 == 0) and "right" or "left")
    addonNS.Push({
      side = side,
      amount = (side ~= "mid") and (i % 200) or nil,
      word = (side == "mid") and ("n" .. i) or nil,
      name = "Stress",
      key = 1,
    })
  end
  local elapsed = os.clock() - t0
  local n = addonNS.HistoryLen()
  check("stress keeps the history cap", n <= 800, "len " .. tostring(n))
  check("stress keeps a full ring", n >= 400, "len " .. tostring(n))
  local ok = pcall(addonNS.redraw)
  check("stress redraw succeeds", ok)
  addonNS.SetFeedLayout("three")
  local ok3 = pcall(addonNS.redraw)
  check("stress three-column redraw succeeds", ok3)
  addonNS.SetFeedLayout("list")
  check("stress finishes without a runaway", elapsed < 20, string.format("%.2fs", elapsed))
end
