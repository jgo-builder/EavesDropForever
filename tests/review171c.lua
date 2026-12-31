-- 1.7.1 review round 2: tracker resize cancels in combat, and reused option rows scroll.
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

  local function shownOptionRows()
    local found = {}
    for i = 1, #(Stub.frames or {}) do
      local f = Stub.frames[i]
      if f.pill and f.pin and f:IsShown() and f.label and f.label.GetText then
        found[#found + 1] = f
      end
    end
    return found
  end

  local function missingWheel(rows)
    local miss = 0
    for i = 1, #rows do
      local r = rows[i]
      if r.mouseWheel and not (r.scripts and r.scripts.OnMouseWheel) then miss = miss + 1 end
    end
    return miss
  end

  addonNS.OpenOptions()
  check("options can reopen the Combat page", clickCategory("Combat"))
  local combatRows = shownOptionRows()
  local combatFeatures = 0
  for i = 1, #combatRows do
    if combatRows[i].pill:IsShown() and combatRows[i].desc and combatRows[i].desc:GetText() ~= "" then
      combatFeatures = combatFeatures + 1
    end
  end
  check("Combat page still shows 58 feature rows", combatFeatures == 58, tostring(combatFeatures))
  check("every shown Combat option row has a wheel handler", missingWheel(combatRows) == 0,
    tostring(missingWheel(combatRows)))

  local reused
  for i = 1, #combatRows do
    local r = combatRows[i]
    if r.pill:IsShown() and r.mouseWheel and r.scripts and r.scripts.OnMouseWheel then
      reused = r
      break
    end
  end
  local scroll = _G.EavesDropForeverOptionsScroll
  if scroll and scroll.SetVerticalScroll then scroll:SetVerticalScroll(0) end
  if reused and reused.scripts and reused.scripts.OnMouseWheel then reused.scripts.OnMouseWheel(reused, -1) end
  check("a reused Combat row scrolls the options list", scroll and (scroll:GetVerticalScroll() or 0) > 0,
    tostring(scroll and scroll:GetVerticalScroll()))

  check("options can open the Display page", clickCategory("Display"))
  local displayRows = shownOptionRows()
  check("Display page shows its option rows", #displayRows > 0, tostring(#displayRows))
  check("every shown Display option row has a wheel handler", missingWheel(displayRows) == 0,
    tostring(missingWheel(displayRows)) .. " of " .. tostring(#displayRows))
  local headerish
  for i = 1, #displayRows do
    if displayRows[i].mouseWheel and displayRows[i].scripts and displayRows[i].scripts.OnMouseWheel then
      headerish = displayRows[i]
      break
    end
  end
  if scroll and scroll.SetVerticalScroll then scroll:SetVerticalScroll(0) end
  if headerish then headerish.scripts.OnMouseWheel(headerish, -1) end
  check("a Display row that can take the wheel also scrolls", scroll and (scroll:GetVerticalScroll() or 0) > 0,
    tostring(scroll and scroll:GetVerticalScroll()))

  local opt = _G.EavesDropForeverOptions
  if opt then opt:Hide() end

  addonNS.Profile().procTracker = true
  addonNS.Profile().procTrackerLocked = false
  addonNS.Profile().locked = false
  addonNS.Fire("ED_PROFILE")
  local tracker = addonNS.TrackerFrame and addonNS.TrackerFrame()
  check("proc tracker frame exists", tracker ~= nil)
  if tracker then tracker:SetSize(160, 36) end
  local grip = tracker and tracker._edGrip
  check("proc tracker uses the shared resize grip", grip ~= nil and grip.scripts and grip.scripts.OnMouseDown ~= nil)
  local startW = tracker and tracker:GetWidth() or 0
  local startH = tracker and tracker:GetHeight() or 0
  if grip and grip.scripts and grip.scripts.OnMouseDown then grip.scripts.OnMouseDown(grip) end
  if tracker then tracker:SetSize(260, 136) end
  Stub.combatLock = true
  Stub.Fire("PLAYER_REGEN_DISABLED")
  check("combat restores the tracker width", tracker and tracker:GetWidth() == startW,
    tostring(tracker and tracker:GetWidth()) .. " vs " .. tostring(startW))
  check("combat restores the tracker height", tracker and tracker:GetHeight() == startH,
    tostring(tracker and tracker:GetHeight()) .. " vs " .. tostring(startH))
  if grip and grip.scripts and grip.scripts.OnMouseUp then grip.scripts.OnMouseUp(grip) end
  check("releasing the tracker grip in combat does not save the interrupted size",
    tracker and tracker:GetWidth() == startW and tracker:GetHeight() == startH,
    tostring(tracker and tracker:GetWidth()) .. "x" .. tostring(tracker and tracker:GetHeight()))
  local saved = addonNS.Profile().frames and addonNS.Profile().frames.tracker
  check("interrupted tracker resize is not written to the profile",
    not saved or saved.w == nil or (saved.w == startW and saved.h == startH),
    tostring(saved and saved.w) .. "x" .. tostring(saved and saved.h))
  Stub.combatLock = false
  Stub.Fire("PLAYER_REGEN_ENABLED")

  local farm = _G.EavesDropForeverFarm
  if not farm and addonNS.OpenFarm then
    addonNS.Profile().farmStats = true
    addonNS.Profile().farmWindow = true
    addonNS.Fire("ED_PROFILE")
    addonNS.OpenFarm()
    farm = _G.EavesDropForeverFarm
  end
  if farm and farm._edGrip and farm._edGrip.scripts then
    local farmW, farmH = farm:GetWidth(), farm:GetHeight()
    farm._edGrip.scripts.OnMouseDown(farm._edGrip)
    farm:SetSize(farmW + 40, farmH + 30)
    Stub.combatLock = true
    Stub.Fire("PLAYER_REGEN_DISABLED")
    check("combat restores another window resized from its grip",
      farm:GetWidth() == farmW and farm:GetHeight() == farmH,
      tostring(farm:GetWidth()) .. "x" .. tostring(farm:GetHeight()))
    farm._edGrip.scripts.OnMouseUp(farm._edGrip)
    check("releasing that grip in combat keeps the restored size",
      farm:GetWidth() == farmW and farm:GetHeight() == farmH,
      tostring(farm:GetWidth()) .. "x" .. tostring(farm:GetHeight()))
    Stub.combatLock = false
  else
    check("combat restores another window resized from its grip", false, "farm grip missing")
    check("releasing that grip in combat keeps the restored size", false, "farm grip missing")
  end

  addonNS.Profile().procTracker = false
  addonNS.Profile().farmStats = false
  addonNS.Fire("ED_PROFILE")
end
