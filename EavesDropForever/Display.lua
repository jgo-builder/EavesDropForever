-- Main scrolling frame. Incoming on the left, outgoing on the right, notices
-- in the middle. Rows are pooled. The fade ticker runs only while a row is fading.
local _, ns = ...
local Logic = ns.Logic
local secret = ns.Secret

local MAX_ROWS = 30
-- Ring buffer. Newest entry is at `head`. History() rebuilds a newest-first view
-- only when something asks for it, so a hit does not shift the whole list.
local ring, head, count, cap = {}, 0, 0, 400
local view, viewDirty = {}, true
local offset = 0
local leftOff, rightOff, eventOff = 0, 0, 0
local linkedOff = 0
local newWhileScrolled = 0
local scrollNote
local rows = {}
local fadeTicker
local lastActivity = 0
local laidRows, laidHeight = 0, 0
local redraw

local win = CreateFrame("Frame", "EavesDropForeverFrame", UIParent)
win:SetMovable(true)
win:SetClampedToScreen(true)
win:EnableMouse(true)
win:EnableMouseWheel(true)
win:RegisterForDrag("LeftButton")
win:SetFrameStrata("MEDIUM")

local bg = win:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints()

local border = {}
for i = 1, 4 do
  border[i] = win:CreateTexture(nil, "BORDER")
  border[i]:SetColorTexture(0.85, 0.72, 0.35, 0.55)
end
border[1]:SetPoint("TOPLEFT") border[1]:SetPoint("TOPRIGHT") border[1]:SetHeight(1)
border[2]:SetPoint("BOTTOMLEFT") border[2]:SetPoint("BOTTOMRIGHT") border[2]:SetHeight(1)
border[3]:SetPoint("TOPLEFT") border[3]:SetPoint("BOTTOMLEFT") border[3]:SetWidth(1)
border[4]:SetPoint("TOPRIGHT") border[4]:SetPoint("BOTTOMRIGHT") border[4]:SetWidth(1)

local divider = win:CreateTexture(nil, "BORDER")
divider:SetWidth(1)
divider:SetColorTexture(1, 1, 1, 0.18)
local columnRule = win:CreateTexture(nil, "BORDER")
columnRule:SetHeight(1)
columnRule:SetColorTexture(1, 1, 1, 0.18)
columnRule:SetPoint("BOTTOMLEFT", 4, 22)
columnRule:SetPoint("BOTTOMRIGHT", -4, 22)
columnRule:Hide()
local midStrip = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
midStrip:SetPoint("BOTTOM", 0, 6)
midStrip:Hide()

local tab = CreateFrame("Button", "EavesDropForeverTab", win)
tab:SetSize(92, 18)
tab:SetPoint("BOTTOM", win, "TOP", 0, -1)
tab:RegisterForClicks("LeftButtonUp", "RightButtonUp")
tab:RegisterForDrag("LeftButton")
local tabBg = tab:CreateTexture(nil, "BACKGROUND")
tabBg:SetAllPoints()
tabBg:SetColorTexture(0.08, 0.07, 0.05, 0.9)
local tabText = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
tabText:SetPoint("CENTER")
tabText:SetText("EavesDrop")
tabText:SetTextColor(0.95, 0.82, 0.45)

local leftLabel = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
local rightLabel = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
local eventLabel = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
leftLabel:SetText("Incoming")
rightLabel:SetText("Outgoing")
eventLabel:SetText("Events")
eventLabel:Hide()
scrollNote = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
scrollNote:SetPoint("TOPRIGHT", -18, -3)
scrollNote:SetTextColor(1, 0.82, 0.3)
scrollNote:Hide()

local function inCombat()
  if UnitAffectingCombat then
    local ok, v = pcall(UnitAffectingCombat, "player")
    if ok and v and not secret(v) then return true end
  end
  if InCombatLockdown then
    local ok, v = pcall(InCombatLockdown)
    if ok and v then return true end
  end
  return false
end

local function scrollSound()
  if PlaySound then
    local kit = (SOUNDKIT and SOUNDKIT.IG_CHAT_SCROLL_UP) or 1115
    pcall(PlaySound, kit)
  end
end

local histAt, histLen

local function jumpCombat(dir)
  local i = offset + dir
  while histAt(i) do
    local row = histAt(i)
    if row.side == "mid" and type(row.word) == "string" and row.word:find("Combat") then
      offset = math.max(0, i - 1)
      return
    end
    i = i + dir
  end
end

local scrollUp = CreateFrame("Button", "EavesDropForeverScrollUp", win)
scrollUp:SetSize(14, 14)
scrollUp:SetPoint("TOPRIGHT", -2, -16)
scrollUp:RegisterForClicks("LeftButtonUp")
local scrollUpText = scrollUp:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
scrollUpText:SetPoint("CENTER")
scrollUpText:SetText("^")
local scrollDown = CreateFrame("Button", "EavesDropForeverScrollDown", win)
scrollDown:SetSize(14, 14)
scrollDown:SetPoint("BOTTOMRIGHT", -2, 4)
scrollDown:RegisterForClicks("LeftButtonUp")
local scrollDownText = scrollDown:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
scrollDownText:SetPoint("CENTER")
scrollDownText:SetText("v")

local histIcon = CreateFrame("Button", "EavesDropForeverHistoryIcon", win)
histIcon:SetSize(14, 14)
histIcon:SetPoint("RIGHT", tab, "LEFT", -2, 0)
histIcon:RegisterForClicks("LeftButtonUp")
local histIconTex = histIcon:CreateTexture(nil, "ARTWORK")
histIconTex:SetAllPoints()
histIconTex:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
histIcon:Hide()

local lockBtn = CreateFrame("Button", "EavesDropForeverLock", win)
lockBtn:SetSize(16, 16)
lockBtn:SetPoint("LEFT", tab, "RIGHT", 2, 0)
lockBtn:RegisterForClicks("LeftButtonUp")
local lockText = lockBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
lockText:SetPoint("CENTER")
lockText:SetText("")
lockText:Hide()
local lockTex = lockBtn:CreateTexture(nil, "ARTWORK")
lockTex:SetAllPoints()
lockTex:SetTexture("Interface\\Buttons\\LockButton-Unlocked-Up")
lockBtn.tex = lockTex

local linkBtn = CreateFrame("Button", "EavesDropForeverLink", win)
linkBtn:SetSize(16, 16)
linkBtn:SetPoint("LEFT", lockBtn, "RIGHT", 2, 0)
linkBtn:RegisterForClicks("LeftButtonUp")
local linkText = linkBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
linkText:SetPoint("CENTER")
linkText:SetText("=")

local layoutBtn = CreateFrame("Button", "EavesDropForeverLayout", win)
layoutBtn:SetSize(16, 16)
layoutBtn:SetPoint("LEFT", linkBtn, "RIGHT", 2, 0)
layoutBtn:RegisterForClicks("LeftButtonUp")
local layoutText = layoutBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
layoutText:SetPoint("CENTER")
layoutText:SetText("1")

local sizeReadout = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
sizeReadout:SetPoint("BOTTOM", win, "TOP", 0, 18)
sizeReadout:SetTextColor(1, 0.82, 0.3)
sizeReadout:Hide()

local grip = CreateFrame("Button", "EavesDropForeverGrip", win)
grip:SetSize(16, 16)
grip:SetPoint("BOTTOMRIGHT", -1, 1)
for i = 1, 3 do
  local line = grip:CreateTexture(nil, "OVERLAY")
  line:SetSize(8 - i, 1)
  line:SetPoint("BOTTOMRIGHT", -1, 2 + i * 2)
  line:SetColorTexture(0.9, 0.9, 0.92, 0.9)
end

local colNote = {}
for i = 1, 3 do
  colNote[i] = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  colNote[i]:SetTextColor(1, 0.82, 0.3)
  colNote[i]:Hide()
end

local heads = {}
for i = 1, 3 do
  heads[i] = CreateFrame("Button", nil, win)
  heads[i]:SetHeight(14)
  heads[i].text = heads[i]:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  heads[i].text:SetPoint("CENTER")
  heads[i]:Hide()
end

local dividers = {}
for i = 1, 2 do
  dividers[i] = CreateFrame("Button", "EavesDropForeverDivider" .. i, win)
  dividers[i]:SetWidth(6)
  dividers[i]:Hide()
end

ns.frame = win

local function inLockdown()
  if not InCombatLockdown then return false end
  local ok, v = pcall(InCombatLockdown)
  return ok and v and true or false
end

local function savePos()
  -- A move saves position only. The live width may be the automatic three-column size.
  local point, _, rel, x, y = win:GetPoint()
  if ns.db then ns.db.pos = { point, rel, x, y } end
  local p = ns.Profile()
  if p then
    p.frames = p.frames or {}
    local prev = p.frames.feed or {}
    p.frames.feed = {
      point = point, rel = rel, x = x, y = y,
      w = prev.w, h = prev.h,
    }
  end
end

local movingFeed = false
local moveBefore
local moveCancelled = false

local function restoreFeedMove()
  if not moveBefore or not moveBefore.point then return end
  win:ClearAllPoints()
  win:SetPoint(moveBefore.point, UIParent, moveBefore.rel or moveBefore.point, moveBefore.x or 0, moveBefore.y or 0)
end

local function dragStart()
  if inLockdown() then return end
  if ns.Profile() and not ns.Profile().locked then
    local point, _, rel, x, y = win:GetPoint()
    movingFeed = true
    moveCancelled = false
    moveBefore = { point = point, rel = rel, x = x, y = y }
    win:StartMoving()
  end
end
local function dragStop()
  win:StopMovingOrSizing()
  if inLockdown() or moveCancelled then
    restoreFeedMove()
    movingFeed = false
    moveBefore = nil
    moveCancelled = false
    return
  end
  movingFeed = false
  moveBefore = nil
  savePos()
end
win:SetScript("OnDragStart", dragStart)
win:SetScript("OnDragStop", dragStop)
tab:SetScript("OnDragStart", dragStart)
tab:SetScript("OnDragStop", dragStop)

local function sideCell(parent, point, dir)
  local icon = parent:CreateTexture(nil, "ARTWORK")
  icon:SetSize(16, 16)
  icon:SetPoint(point, dir * 4, 0)
  icon:Hide()
  local text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  text:SetPoint(point, icon, point == "LEFT" and "RIGHT" or "LEFT", dir * 3, 0)
  text:SetJustifyH(point)
  return { icon = icon, text = text }
end

local function setText(fs, text)
  if fs._edText ~= text then
    fs._edText = text
    fs._edSecret = nil
    fs:SetText(text)
  end
end

local function setColor(fs, r, g, b)
  if fs._edR ~= r or fs._edG ~= g or fs._edB ~= b then
    fs._edR, fs._edG, fs._edB = r, g, b
    fs:SetTextColor(r, g, b)
  end
end

local function setFont(fs, font, size, outline)
  if fs._edFont ~= font or fs._edSize ~= size or fs._edOutline ~= outline then
    fs._edFont, fs._edSize, fs._edOutline = font, size, outline
    local ok, loaded = pcall(fs.SetFont, fs, font, size, outline)
    if (not ok or loaded == false) and font ~= "Fonts\\FRIZQT__.TTF" then
      fs._edFont = "Fonts\\FRIZQT__.TTF"
      fs:SetFont("Fonts\\FRIZQT__.TTF", size, outline)
    end
  end
end

local function setAlpha(frame, alpha)
  if frame._edAlpha ~= alpha then
    frame._edAlpha = alpha
    frame:SetAlpha(alpha)
  end
end

local function rowSuffix(entry, p)
  local suffix = ""
  if entry.crit then suffix = "!" end
  if entry.count and entry.count > 1 then suffix = suffix .. " x" .. entry.count end
  if entry.unsure and ns.On("markUnsure") then suffix = suffix .. " ?" end
  if entry.partialNote then suffix = suffix .. " " .. entry.partialNote end
  if entry.partialWord and entry.side == "right" then suffix = suffix .. " " .. entry.partialWord end
  if entry.lockEnds and not secret(entry.lockEnds) then
    local left = entry.lockEnds - GetTime()
    if left < 0 then left = 0 end
    suffix = suffix .. " " .. tostring(math.ceil(left)) .. "s"
  end
  if entry.caster and not secret(entry.caster) and type(entry.caster) == "string" then
    suffix = suffix .. " · " .. entry.caster
  end
  if not p.flagWords then
    if entry.flag == "CRUSHING" then suffix = suffix .. " ^" end
    if entry.flag == "GLANCING" then suffix = suffix .. " ~" end
  end
  return suffix
end

local function rowExtra(entry, p)
  if not (p.spellNames or p.targetNames or p.incomingSchool or p.petMark or p.flagWords) then
    return ""
  end
  local extra = Logic.JoinBits(Logic.RowBits(entry, p))
  if extra ~= "" then return " " .. extra end
  return ""
end

local function partialTail(entry)
  if entry.partialAmount ~= nil and secret(entry.partialAmount) then
    return " (%s " .. (entry.partialWord or "absorbed") .. ")"
  end
  return ""
end

local function drawnAmount(entry, shown, p)
  if shown then return shown end
  if p.abbreviate == "short" and AbbreviateNumbers then
    local ok, text = pcall(AbbreviateNumbers, entry.amount)
    if ok and text ~= nil then return text end
  elseif p.abbreviate == "comma" and BreakUpLargeNumbers then
    local ok, text = pcall(BreakUpLargeNumbers, entry.amount)
    if ok and text ~= nil then return text end
  end
  return entry.amount
end

local function paintAmount(fs, entry, prefix, suffix, extra, p)
  local shown, fmt = Logic.AmountText(
    entry.amount, (entry.prefix or "") .. prefix, (entry.suffix or "") .. suffix, p.abbreviate)
  local tail = partialTail(entry)
  if shown and tail == "" then
    setText(fs, shown .. extra)
    return
  end
  fs._edText = nil
  fs._edSecret = true
  local drawn = drawnAmount(entry, shown, p)
  local pattern = shown and "%s" or (fmt or "%s")
  if extra ~= "" then pattern = pattern .. extra:gsub("%%", "%%%%") end
  if tail ~= "" then
    fs:SetFormattedText(pattern .. tail, drawn, entry.partialAmount)
  else
    fs:SetFormattedText(pattern, drawn)
  end
end

local function paintText(fs, entry)
  local p = ns.Profile()
  local prefix = entry.high and "!" or ""
  local suffix = rowSuffix(entry, p)
  local extra = rowExtra(entry, p)
  if entry.text then
    setText(fs, entry.text)
  elseif entry.word then
    local text = entry.word .. suffix .. extra
    local tail = partialTail(entry)
    if tail ~= "" then
      fs._edText = nil
      fs._edSecret = true
      fs:SetFormattedText("%s" .. tail, text, entry.partialAmount)
    else
      setText(fs, text)
    end
  elseif entry.amount ~= nil then
    paintAmount(fs, entry, prefix, suffix, extra, p)
  else
    setText(fs, extra:match("^%s*(.-)%s*$") or "")
  end
  setColor(fs, entry.r or 1, entry.g or 1, entry.b or 1)
end

local function feedFont(p)
  local font = (p and p.font) or "Fonts\\FRIZQT__.TTF"
  if type(font) ~= "string" or font == "" then return "Fonts\\FRIZQT__.TTF" end
  if font:find("[\\/]") then return font end
  local media = LibStub and LibStub("LibSharedMedia-3.0", true)
  if media and media.Fetch then
    local path = media:Fetch("font", font, true)
    if type(path) == "string" and path ~= "" then return path end
  end
  return "Fonts\\FRIZQT__.TTF"
end

local function noticeColor(entry)
  local p = ns.Profile()
  if entry and not entry.colorKey and entry.side == "mid" then entry.colorKey = "misc" end
  local key = entry and entry.colorKey
  local map = p and p.colorOverrides
  local c = key and map and (map[key] or map[tostring(key)])
  if type(c) == "table" and c[1] and c[2] and c[3] then
    entry.r, entry.g, entry.b = c[1], c[2], c[3]
  end
end

histAt = function(i)
  if i < 1 or i > count then return nil end
  local idx = head - i + 1
  if idx < 1 then idx = idx + cap end
  return ring[idx]
end

local function heldEntry()
  for n = 1, count do
    local e = histAt(n)
    if e and e.hold and not e.gone then return e end
  end
  return nil
end

local shownCache, shownDirty = {}, true

local function rebuildShown()
  if not shownDirty then return shownCache end
  local held = heldEntry()
  local n = 0
  if held then
    n = 1
    shownCache[1] = held
  end
  for i = 1, count do
    local e = histAt(i)
    if e and not e.gone and e ~= held then
      n = n + 1
      shownCache[n] = e
    end
  end
  for i = n + 1, #shownCache do shownCache[i] = nil end
  shownDirty = false
  return shownCache
end

local function shownAt(i)
  local list = rebuildShown()
  return list[i]
end

histLen = function()
  return count
end

local function rebuildView()
  if not viewDirty then return view end
  for i = 1, count do view[i] = histAt(i) end
  for i = count + 1, #view do view[i] = nil end
  viewDirty = false
  return view
end

local function ensureCap()
  local want = (ns.Profile() and ns.Profile().historyCap) or 400
  want = math.max(50, math.min(800, math.floor(want)))
  if want == cap and count <= cap then return end
  local keep = math.min(count, want)
  local newest = {}
  for i = 1, keep do newest[i] = histAt(i) end
  ring, head, count, cap = {}, 0, 0, want
  for i = keep, 1, -1 do
    head = head + 1
    if head > cap then head = 1 end
    count = count + 1
    ring[head] = newest[i]
  end
  viewDirty = true
  shownDirty = true
end

local function histPush(entry)
  ensureCap()
  if count < cap then count = count + 1 end
  head = head + 1
  if head > cap then head = 1 end
  ring[head] = entry
  viewDirty = true
  shownDirty = true
end

local function histClear()
  ring, head, count = {}, 0, 0
  viewDirty = true
  shownDirty = true
end

local function tipLine(v)
  if v == nil then return end
  if secret(v) then
    pcall(GameTooltip.AddLine, GameTooltip, v)
  else
    GameTooltip:AddLine(tostring(v), 1, 1, 1, true)
  end
end

local function tipAnchor()
  local anchor = (ns.Profile() and ns.Profile().tooltipAnchor) or "right"
  if anchor == "left" then return "ANCHOR_LEFT" end
  if anchor == "above" then return "ANCHOR_TOP" end
  if anchor == "below" then return "ANCHOR_BOTTOM" end
  if anchor == "cursor" then return "ANCHOR_CURSOR" end
  return "ANCHOR_RIGHT"
end

local function columnEntry(self)
  local layout = ns.Profile() and ns.Profile().feedLayout
  if layout ~= "columns" and layout ~= "three" then
    return shownAt(self.index + offset)
  end
  local e = self.midEntry or self.leftEntry or self.rightEntry or self.eventEntry
  local x = GetCursorPosition and select(1, GetCursorPosition()) or 0
  local scale = win.GetEffectiveScale and win:GetEffectiveScale() or 1
  if self.GetLeft and self:GetLeft() and self:GetRight() then
    local midX = ((self:GetLeft() + self:GetRight()) / 2) * scale
    if x < midX then return self.leftEntry or e end
    return self.rightEntry or self.eventEntry or e
  end
  return e
end

local function tipWho(e)
  local incoming = e.side == "left" and e.key ~= "heal" and (e.amount ~= nil or e.miss)
  if ns.HoverWhoOn and ns.HoverWhoOn() then
    if e.logMsg ~= nil then
      GameTooltip:AddLine("Combat log:", 0.8, 0.8, 0.8)
      pcall(GameTooltip.AddLine, GameTooltip, e.logMsg, e.logR or 1, e.logG or 1, e.logB or 1, true)
    elseif incoming then
      GameTooltip:AddLine("No combat-log line came with this hit, so who hit you is unknown.", 0.6, 0.6, 0.6, true)
    end
  elseif incoming then
    GameTooltip:AddLine("The game does not tell addons who hit you. Turn on Hover a hit to see who.", 0.6, 0.6, 0.6, true)
  end
end

local function tipBody(e)
  if ns.On("tooltipStamp") and e.stamp then GameTooltip:SetText(e.stamp) end
  tipLine(e.name)
  tipLine(e.who)
  if e.kind then GameTooltip:AddLine(e.kind, 0.8, 0.8, 0.8) end
  if e.school and Logic.SCHOOL[e.school] then
    GameTooltip:AddLine(Logic.SCHOOL[e.school].name, 0.8, 0.8, 0.8)
  end
  if e.crit then GameTooltip:AddLine("Critical", 1, 0.82, 0) end
  if e.flag then GameTooltip:AddLine(e.flag, 1, 0.82, 0) end
  if e.healer then tipLine(e.healer) end
  if e.amount ~= nil then tipLine(e.amount) end
  if e.unsure and e.unsureWhy then
    GameTooltip:AddLine(e.unsureWhy, 0.8, 0.8, 0.5, true)
  elseif e.likely then
    GameTooltip:AddLine("Likely yours", 0.8, 0.8, 0.5)
  end
  tipWho(e)
  if e.kind == "kill" and e.logMsg ~= nil then
    GameTooltip:AddLine("The killing swing amount is not known. The combat-log sentence has it.", 0.7, 0.7, 0.7, true)
  end
  GameTooltip:AddLine("Shift-click to copy", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

local function tooltip(self)
  if not ns.On("tooltips") then return end
  local e = columnEntry(self)
  if not e then return end
  GameTooltip:SetOwner(self, tipAnchor())
  if e.summary and ns.On("summaryHover") then
    local tips = Logic.SummaryTip(e.fight, e.elapsed, e.hidden)
    GameTooltip:SetText(tips[1] or "Fight summary")
    for i = 2, #tips do GameTooltip:AddLine(tips[i], 1, 1, 1, true) end
    GameTooltip:Show()
    return
  end
  if e.deathRow then
    GameTooltip:SetText(e.stamp or "")
    GameTooltip:AddLine("You died.", 1, 1, 1)
    GameTooltip:Show()
    return
  end
  if ns.HoverWhoOn and ns.HoverWhoOn() then
    GameTooltip:SetOwner(win, "ANCHOR_RIGHT")
  end
  tipBody(e)
end

local function scrolledBack()
  return offset > 0 or linkedOff > 0 or leftOff > 0 or rightOff > 0 or eventOff > 0
end

local function rowClick(self, button)
  if ns.On("altShortcuts") and IsAltKeyDown and IsAltKeyDown() then
    if button == "LeftButton" and ns.OpenOptions then ns.OpenOptions() return end
    if button == "RightButton" then
      if ns.OpenRecords then ns.OpenRecords() elseif ns.OpenHistory then ns.OpenHistory() end
      return
    end
  end
  if scrolledBack() and button == "LeftButton" and not IsShiftKeyDown() then
    offset, linkedOff, leftOff, rightOff, eventOff = 0, 0, 0, 0, 0
    newWhileScrolled = 0
    redraw()
    return
  end
  if button == "RightButton" and ns.OpenMenu then ns.OpenMenu() return end
  if IsShiftKeyDown() and ChatEdit_InsertLink then
    local e = columnEntry(self)
    if e then ChatEdit_InsertLink(Logic.ExportLine(e)) end
  end
end

for i = 1, MAX_ROWS do
  local f = CreateFrame("Button", nil, win)
  f:SetHeight(20)
  f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", dragStart)
  f:SetScript("OnDragStop", dragStop)
  local hi = f:CreateTexture(nil, "HIGHLIGHT")
  hi:SetAllPoints()
  hi:SetColorTexture(1, 1, 1, 0.12)
  hi:Hide()
  f.highlight = hi
  f:SetScript("OnEnter", function(self)
    if ns.On("hoverHighlight") and self.highlight then self.highlight:Show() end
    tooltip(self)
  end)
  f:SetScript("OnLeave", function(self)
    if self.highlight then self.highlight:Hide() end
    GameTooltip:Hide()
  end)
  f:SetScript("OnClick", function(self, button)
    rowClick(self, button)
  end)
  f.index = i
  local mid = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  mid:SetPoint("CENTER")
  local stamp = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  stamp:SetPoint("CENTER", 0, 0)
  local cool = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
  cool:SetSize(16, 16)
  cool:SetPoint("LEFT", 4, 0)
  cool:Hide()
  local locBar = CreateFrame("StatusBar", nil, f)
  locBar:SetSize(60, 4)
  locBar:SetPoint("RIGHT", -8, 0)
  if ns.TrackBar then ns.TrackBar(locBar) else locBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8") end
  locBar:SetMinMaxValues(0, 1)
  locBar:Hide()
  local secs = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  secs:SetPoint("RIGHT", locBar, "LEFT", -4, 0)
  local event = sideCell(f, "LEFT", 1)
  rows[i] = {
    frame = f, mid = mid, stamp = stamp, cool = cool, locBar = locBar, secs = secs,
    left = sideCell(f, "LEFT", 1), right = sideCell(f, "RIGHT", -1), event = event,
  }
end

local function visibleRows()
  local p = ns.Profile()
  return math.max(5, math.min(MAX_ROWS, p and p.rows or 12))
end

local function layoutRows()
  local p = ns.Profile()
  if not p then return end
  local n = visibleRows()
  local h = p.rowHeight or 20
  local spacing = math.max(0, tonumber(p.rowSpacing) or 0)
  local layoutKey = (p.feedLayout or "list") .. n .. spacing
  if laidRows == layoutKey and laidHeight == h then return end
  for i = 1, MAX_ROWS do
    local row = rows[i]
    row.frame:ClearAllPoints()
    local lift = (p.feedLayout == "columns" or p.feedLayout == "three") and h or 0
    local step = h + spacing
    row.frame:SetPoint("BOTTOMLEFT", 2, 4 + lift + (i - 1) * step)
    row.frame:SetPoint("BOTTOMRIGHT", -2, 4 + lift + (i - 1) * step)
    row.frame:SetHeight(h)
    row.frame:SetShown(i <= n)
  end
  laidRows, laidHeight = layoutKey, h
end

local function clearCell(cell)
  if cell.icon._edShown ~= false then
    cell.icon._edShown = false
    cell.icon:Hide()
  end
  setText(cell.text, "")
end

local function columnOf(entry)
  return Logic.ColumnFor(entry, ns.Profile())
end

local function sideHist(side)
  local list = {}
  local shown = rebuildShown()
  for i = 1, #shown do
    local e = shown[i]
    if e and e.side == side then list[#list + 1] = e end
  end
  return list
end

local function columnHist(column)
  local list = {}
  local shown = rebuildShown()
  for i = 1, #shown do
    local e = shown[i]
    if e and columnOf(e) == column then list[#list + 1] = e end
  end
  return list
end

local fitCellText

local function paintCell(cell, entry, font, fontSize, outline, icons, iconSize)
  if cell.text.Show then cell.text:Show() end
  if not entry then
    clearCell(cell)
    return
  end
  if entry.icon and icons then
    if cell.icon._edTex ~= entry.icon then
      cell.icon._edTex = entry.icon
      cell.icon:SetTexture(entry.icon)
    end
    cell.icon:SetSize(iconSize, iconSize)
    if cell.icon._edShown ~= true then
      cell.icon._edShown = true
      cell.icon:Show()
    end
  elseif cell.icon._edShown ~= false then
    cell.icon._edShown = false
    cell.icon:Hide()
  end
  setFont(cell.text, font, (entry.crit and fontSize + 2) or fontSize, outline)
  paintText(cell.text, entry)
  fitCellText(cell.text)
end

local function stringWidth(fs)
  if fs.GetStringWidth then
    local ok, width = pcall(fs.GetStringWidth, fs)
    if ok and type(width) == "number" then return width end
  end
  local text = fs.GetText and fs:GetText() or fs._edText
  if type(text) ~= "string" then return 0 end
  return #text * ((fs._edSize or 12) * 0.55)
end

local function prevChar(text, index)
  index = index - 1
  while index > 0 do
    local b = text:byte(index)
    if not b or b < 128 or b >= 192 then return index end
    index = index - 1
  end
  return 0
end

-- Shorten only when the current font's measured width exceeds the cell.
-- Secret strings stay as the client drew them.
fitCellText = function(fs)
  if fs._edSecret then return end
  local shown = fs._edText
  if type(shown) ~= "string" or shown == "" or secret(shown) then return end
  local width = fs.w or 0
  if (not width or width <= 0) and fs.GetWidth then width = fs:GetWidth() or 0 end
  if not width or width <= 0 then return end
  if stringWidth(fs) <= width then return end
  local cut = #shown
  while cut > 1 do
    cut = prevChar(shown, cut)
    if cut < 1 then break end
    local candidate = shown:sub(1, cut) .. "…"
    fs:SetText(candidate)
    if stringWidth(fs) <= width then
      fs._edText = candidate
      return
    end
  end
  fs._edText = "…"
  fs:SetText("…")
end

local function placeColumnCells(row, order, pixels, width)
  local x = 0
  local cells = { incoming = row.left, outgoing = row.right, events = row.event }
  for i = 1, #order do
    local key = order[i]
    local cell = cells[key]
    local w = pixels[key] or math.floor(width / #order)
    cell.icon:ClearAllPoints()
    cell.text:ClearAllPoints()
    if key == "outgoing" then
      cell.icon:SetPoint("RIGHT", row.frame, "LEFT", x + w - 4, 0)
      cell.text:SetPoint("RIGHT", cell.icon, "LEFT", -3, 0)
      cell.text:SetJustifyH("RIGHT")
    else
      cell.icon:SetPoint("LEFT", row.frame, "LEFT", x + 4, 0)
      cell.text:SetPoint("LEFT", cell.icon, "RIGHT", 3, 0)
      cell.text:SetJustifyH("LEFT")
    end
    local iconSize = 16
    if cell.icon.GetWidth then
      local measured = cell.icon:GetWidth()
      if measured and measured > 0 then iconSize = measured end
    end
    cell.text:SetWidth(math.max(12, w - iconSize - 12))
    if cell.text.Show then cell.text:Show() end
    if cell.text.SetWordWrap then cell.text:SetWordWrap(false) end
    x = x + w
  end
end

local function newestMid()
  for i = 1, count do
    local e = histAt(i)
    if e and e.side == "mid" and not e.gone then return e end
  end
  return nil
end

local function linkedEntries(n)
  local shown = rebuildShown()
  local rowsOut = {}
  for i = 1, n do rowsOut[i] = shown[i + linkedOff] end
  return rowsOut
end

local function newerFor(column, p)
  if (p.scrollMode or "linked") == "linked" then return linkedOff end
  if column == "incoming" then return leftOff end
  if column == "outgoing" then return rightOff end
  return eventOff
end

local function paintNotes(p, layout, order)
  order = order or { "incoming", "outgoing", "events" }
  local show = layout == "three" and 3 or 2
  for i = 1, 3 do
    local key = order[i]
    local n = key and newerFor(key, p) or 0
    if i <= show and n > 0 then
      colNote[i]:SetText(tostring(n) .. " newer")
      colNote[i]:Show()
    else
      colNote[i]:Hide()
    end
  end
end

local function columnSlot(layout, e)
  if not e then return nil end
  if layout == "three" then return columnOf(e) end
  if e.side == "right" then return "outgoing" end
  if e.side == "left" then return "incoming" end
  return "events"
end

local function paintColumnRow(row, i, p, layout, pack)
  local incomingE, outgoingE, eventsE
  if pack.linked then
    local e = pack.timed[i]
    local col = columnSlot(layout, e)
    if col == "incoming" then incomingE = e
    elseif col == "outgoing" then outgoingE = e
    else eventsE = e end
  else
    incomingE = pack.lists.incoming[i + leftOff]
    outgoingE = pack.lists.outgoing[i + rightOff]
    eventsE = layout == "three" and pack.lists.events[i + eventOff] or nil
  end
  row.frame.leftEntry, row.frame.rightEntry, row.frame.eventEntry = incomingE, outgoingE, eventsE
  setText(row.mid, "")
  clearCell(row.event)
  paintCell(row.left, incomingE, pack.font, pack.fontSize, pack.outline, pack.icons, pack.iconSize)
  paintCell(row.right, outgoingE, pack.font, pack.fontSize, pack.outline, pack.icons, pack.iconSize)
  if layout == "three" then
    paintCell(row.event, eventsE, pack.font, pack.fontSize, pack.outline, pack.icons, pack.iconSize)
  end
  local born = (incomingE and incomingE.born) or (outgoingE and outgoingE.born) or (eventsE and eventsE.born)
  local alpha = 1
  if p.fade and born and not scrolledBack() then
    local paused = p.pauseFadeCombat and inCombat()
    alpha = Logic.FadeAlpha(GetTime() - born, p.fadeTime or 12, i, p.staggerFade, paused)
  end
  setAlpha(row.frame, alpha)
  local stamp = (incomingE and incomingE.stamp) or (outgoingE and outgoingE.stamp) or (eventsE and eventsE.stamp)
  if p.timestamps and stamp then setText(row.stamp, stamp) else setText(row.stamp, "") end
end

local function placeFeedLabels(layout, order, pixels)
  local labels = { incoming = leftLabel, outgoing = rightLabel, events = eventLabel }
  leftLabel:Hide()
  rightLabel:Hide()
  eventLabel:Hide()
  if layout == "list" or not order then
    leftLabel:ClearAllPoints()
    leftLabel:SetPoint("TOPLEFT", 8, -3)
    leftLabel._edPoint, leftLabel._edX = "TOPLEFT", 8
    leftLabel:SetText("Incoming")
    leftLabel:Show()
    rightLabel:ClearAllPoints()
    rightLabel:SetPoint("TOPRIGHT", -8, -3)
    rightLabel._edPoint, rightLabel._edX = "TOPRIGHT", -8
    rightLabel:SetText("Outgoing")
    rightLabel:Show()
    return
  end
  local x = 4
  for i = 1, #order do
    local key = order[i]
    local fs = labels[key]
    if fs then
      fs:ClearAllPoints()
      fs:SetPoint("TOPLEFT", x + 4, -3)
      fs._edPoint, fs._edX = "TOPLEFT", x + 4
      fs:SetText(key == "incoming" and "Incoming" or (key == "outgoing" and "Outgoing" or "Events"))
      fs:Show()
    end
    x = x + (pixels[key] or 80)
  end
end

local function paintColumnChrome(p, layout, order, pixels)
  if columnRule then
    columnRule:ClearAllPoints()
    columnRule:SetPoint("BOTTOMLEFT", 4, 4 + (p.rowHeight or 20))
    columnRule:SetPoint("BOTTOMRIGHT", -4, 4 + (p.rowHeight or 20))
    columnRule:Show()
  end
  if layout == "columns" then
    local mid = newestMid()
    if mid then paintText(midStrip, mid) midStrip:Show() else midStrip:Hide() end
  else
    midStrip:Hide()
  end
  local x = 4
  for i = 1, #order do
    local key = order[i]
    heads[i]:ClearAllPoints()
    heads[i]:SetPoint("TOPLEFT", x, -2)
    heads[i]:SetSize(pixels[key] or 80, 14)
    heads[i].text:SetText("")
    heads[i].column = key
    heads[i]:Show()
    colNote[i]:ClearAllPoints()
    colNote[i]:SetPoint("TOP", heads[i], "TOP", 0, 28)
    x = x + (pixels[key] or 80)
    if i < #order then
      dividers[i]:ClearAllPoints()
      dividers[i]:SetPoint("TOP", win, "TOPLEFT", x, -16)
      dividers[i]:SetPoint("BOTTOM", win, "BOTTOMLEFT", x, 4)
      dividers[i]:Show()
    end
  end
  for i = #order + 1, 3 do heads[i]:Hide() end
  for i = #order, 2 do dividers[i]:Hide() end
  paintNotes(p, layout, order)
  placeFeedLabels(layout, order, pixels)
end

function ns.PaintColumns(p, n, layout)
  local order = layout == "three" and (p.columnOrder or { "incoming", "outgoing", "events" })
    or { "incoming", "outgoing" }
  local width = win:GetWidth() or p.width or 280
  local pixels = Logic.ColumnPixels(width - 8, p.columnWidths, order)
  local linked = (p.scrollMode or "linked") == "linked"
  local pack = {
    linked = linked,
    font = feedFont(p),
    fontSize = p.fontSize or 12,
    outline = p.outline or "",
    icons = p.spellIcons ~= false,
    iconSize = math.max(10, tonumber(p.iconSize) or 16),
    timed = linked and linkedEntries(n) or nil,
    lists = {
      incoming = linked and nil or (layout == "three" and columnHist("incoming") or sideHist("left")),
      outgoing = linked and nil or (layout == "three" and columnHist("outgoing") or sideHist("right")),
      events = linked and nil or columnHist("events"),
    },
  }
  for i = 1, n do
    placeColumnCells(rows[i], order, pixels, width)
    paintColumnRow(rows[i], i, p, layout, pack)
  end
  paintColumnChrome(p, layout, order, pixels)
end

local function paintLoc(row, e)
  if not (e and e.loc and e.locData) then
    row.cool:Hide()
    row.locBar:Hide()
    setText(row.secs, "")
    return
  end
  row.cool:Show()
  row.locBar:Show()
  local data = e.locData
  if data.startTime and data.duration and not secret(data.startTime) and not secret(data.duration) then
    pcall(row.cool.SetCooldown, row.cool, data.startTime, data.duration)
    local left = data.startTime + data.duration - GetTime()
    if left < 0 then left = 0 end
    row.secs:SetText(tostring(math.ceil(left)))
    row.locBar:SetValue(data.duration > 0 and (left / data.duration) or 0)
  elseif data.durationObject then
    pcall(row.cool.SetCooldownFromDurationObject, row.cool, data.durationObject)
    pcall(row.locBar.SetValue, row.locBar, data.durationObject)
    pcall(row.secs.SetFormattedText, row.secs, "%s", data.durationObject)
  end
end

local function listAlpha(e, i, p)
  local alpha = 1
  if e and e.hold then
    alpha = 1
  elseif e and p.fade and e.born and offset == 0 then
    local paused = p.pauseFadeCombat and inCombat()
    alpha = Logic.FadeAlpha(GetTime() - e.born, p.fadeTime or 12, i, p.staggerFade, paused)
  end
  if e and e.unsure and ns.On("markUnsure") then alpha = math.min(alpha, 0.5) end
  if e and e.others and p.othersHits == "grey" then alpha = math.min(alpha, 0.45) end
  return alpha
end

local function placeListCells(row)
  row.left.icon:ClearAllPoints()
  row.left.icon:SetPoint("LEFT", row.frame, "LEFT", 4, 0)
  row.left.icon._edPoint = "LEFT"
  row.left.text:ClearAllPoints()
  row.left.text:SetPoint("LEFT", row.left.icon, "RIGHT", 3, 0)
  row.left.text:SetJustifyH("LEFT")
  row.left.text:SetWidth(0)
  row.right.icon:ClearAllPoints()
  row.right.icon:SetPoint("RIGHT", row.frame, "RIGHT", -4, 0)
  row.right.icon._edPoint = "RIGHT"
  row.right.text:ClearAllPoints()
  row.right.text:SetPoint("RIGHT", row.right.icon, "LEFT", -3, 0)
  row.right.text:SetJustifyH("RIGHT")
  row.right.text:SetWidth(0)
  if row.event then
    clearCell(row.event)
    row.event.icon:ClearAllPoints()
    row.event.text:ClearAllPoints()
    row.event.text:SetText("")
    row.event.text:Hide()
  end
end

local function paintListRow(row, i, p, font, fontSize, outline, icons)
  placeListCells(row)
  if row.event then clearCell(row.event) end
  local e = shownAt(i + offset)
  setAlpha(row.frame, listAlpha(e, i, p))
  if e and e.side == "mid" then
    paintText(row.mid, e)
    paintLoc(row, e)
  else
    setText(row.mid, "")
    paintLoc(row, nil)
  end
  if p.timestamps and e and e.stamp then setText(row.stamp, e.stamp) else setText(row.stamp, "") end
  local iconSize = math.max(10, tonumber(p.iconSize) or 16)
  if e and e.side == "left" then
    paintCell(row.left, e, font, fontSize, outline, icons, iconSize)
    clearCell(row.right)
  elseif e and e.side == "right" then
    paintCell(row.right, e, font, fontSize, outline, icons, iconSize)
    clearCell(row.left)
  else
    clearCell(row.left)
    clearCell(row.right)
  end
end

redraw = function()
  local p = ns.Profile()
  if not p then return end
  layoutRows()
  local n = visibleRows()
  local layout = p.feedLayout or "list"
  if layout == "columns" or layout == "three" then
    ns.PaintColumns(p, n, layout)
    return
  end
  placeFeedLabels("list")
  if columnRule then columnRule:Hide() end
  if midStrip then midStrip:Hide() end
  for i = 1, 3 do
    if heads[i] then heads[i]:Hide() end
    if colNote[i] then colNote[i]:Hide() end
  end
  for i = 1, 2 do if dividers[i] then dividers[i]:Hide() end end
  local font = feedFont(p)
  local fontSize = p.fontSize or 12
  local outline = p.outline or ""
  local icons = p.spellIcons ~= false
  for i = 1, n do
    paintListRow(rows[i], i, p, font, fontSize, outline, icons)
  end
end

local function anyFading()
  local p = ns.Profile()
  if not p or not p.fade or offset ~= 0 then return false end
  local now = GetTime()
  if p.pauseFadeCombat and inCombat() then return false end
  local n = visibleRows()
  for i = 1, n do
    local e = histAt(i)
    if e and e.born then
      local startAt = p.fadeTime or 12
      if p.staggerFade then startAt = math.max(1, startAt - (i - 1) * 2) end
      if now - e.born > startAt then return true end
    end
  end
  return false
end

local function armFade()
  if fadeTicker then return end
  if not anyFading() then return end
  if not (C_Timer and C_Timer.NewTicker) then return end
  fadeTicker = C_Timer.NewTicker(0.25, function()
    redraw()
    if not anyFading() then
      fadeTicker:Cancel()
      fadeTicker = nil
    end
  end)
end

local function noteScroll(p, entry)
  local layout = p and p.feedLayout
  local linked = not p or (p.scrollMode or "linked") == "linked"
  if p and (layout == "columns" or layout == "three") then
    if linked then
      if linkedOff > 0 then
        linkedOff = linkedOff + 1
        newWhileScrolled = newWhileScrolled + 1
      else
        newWhileScrolled = 0
      end
    else
      local col = layout == "three" and columnOf(entry) or (entry.side == "right" and "outgoing" or "incoming")
      if col == "incoming" and leftOff > 0 then leftOff = leftOff + 1 end
      if col == "outgoing" and rightOff > 0 then rightOff = rightOff + 1 end
      if col == "events" and eventOff > 0 then eventOff = eventOff + 1 end
    end
    return
  end
  if offset > 0 then
    offset = math.min(offset + 1, math.max(0, histLen() - visibleRows()))
    newWhileScrolled = newWhileScrolled + 1
  else
    newWhileScrolled = 0
  end
end

function ns.Push(entry)
  if not entry then return end
  noticeColor(entry)
  local p = ns.Profile()
  entry.stamp = entry.stamp or ns.NowStamp()
  entry.born = GetTime()
  entry.time = entry.time or entry.born

  if p and p.merge and entry.mergeKey == nil and (entry.kind == "tick" or entry.kind == "hot") then
    local tag = Logic.SafeText(entry.spellId) or Logic.SafeText(entry.name) or Logic.SafeText(entry.kind) or "tick"
    entry.mergeKey = (entry.side or "") .. ":" .. tag
  end
  local prev = histAt(1)
  if p and p.merge and Logic.CanMerge(prev, entry, p.mergeWindow) then
    Logic.MergeInto(prev, entry)
    viewDirty = true
    shownDirty = true
    redraw()
    armFade()
    if ns.SCTShow then ns.SCTShow(prev) end
    return
  end
  if p and p.mergeSecret and Logic.CanMergeCount(prev, entry, p.mergeWindow) then
    Logic.MergeCount(prev, entry)
    viewDirty = true
    shownDirty = true
    redraw()
    armFade()
    if ns.SCTShow then ns.SCTShow(prev) end
    return
  end

  histPush(entry)
  noteScroll(p, entry)
  lastActivity = GetTime()
  if p and p.fadeFrame then win:SetAlpha(1) end
  redraw()
  armFade()
  if ns.SCTShow then ns.SCTShow(entry) end
end

function ns.ClearHistory()
  histClear()
  offset, leftOff, rightOff, eventOff, linkedOff = 0, 0, 0, 0, 0
  newWhileScrolled = 0
  redraw()
end

function ns.History()
  return rebuildView()
end

function ns.HistoryLen()
  return histLen()
end

-- Three columns need more room than the one-list default, or ability names collapse.
local THREE_WIDTH = 480
local autoWidth

local function feedWidth(p)
  local w = tonumber(p.width) or 280
  -- 480 is only the three-column default. A width the player chose stays in use.
  if p.feedLayout == "three" and not p.userWidth then
    autoWidth = THREE_WIDTH
    return THREE_WIDTH
  end
  autoWidth = nil
  return w
end

function ns.FeedWidth()
  local p = ns.Profile()
  if not p then return 280 end
  return feedWidth(p)
end

function ns.ChooseFeedWidth(w)
  local p = ns.Profile()
  if not p then return end
  local bounds = Logic.FRAME_BOUNDS.feed
  w = Logic.Clamp(tonumber(w) or 280, bounds.minW, bounds.maxW)
  p.userWidth = true
  p.width = w
  autoWidth = nil
  ns.Fire("ED_PROFILE")
end

local function refreshSize(p)
  local n = visibleRows()
  local h = p.rowHeight or 20
  local w = feedWidth(p)
  local extra = (p.feedLayout == "columns" or p.feedLayout == "three") and h or 0
  local spacing = math.max(0, tonumber(p.rowSpacing) or 0)
  -- Rows owns the height. A grip drag updates Rows, so a later Rows change still resizes the feed.
  local height = n * (h + spacing) + 22 + extra + 14
  win:SetSize(w, height)
  divider:ClearAllPoints()
  divider:SetPoint("TOP", 0, -16)
  divider:SetPoint("BOTTOM", 0, 4)
  divider:SetHeight(n * h)
  if p.feedLayout == "columns" then divider:Show() else divider:Hide() end
end

local function paintLayoutButton(p)
  layoutBtn:SetShown(p.layoutButton ~= false and not p.hideTab)
  local layout = p.feedLayout or "list"
  if layout == "three" then layoutText:SetText("3")
  elseif layout == "columns" then layoutText:SetText("2")
  else layoutText:SetText("1") end
end

local function refreshLook(p)
  tabText:SetText("EavesDrop")
  tab:SetWidth(p.locked and 108 or 92)
  lockText:SetText("")
  if lockBtn.tex then
    lockBtn.tex:SetTexture(p.locked and "Interface\\Buttons\\LockButton-Locked-Up" or "Interface\\Buttons\\LockButton-Unlocked-Up")
  end
  linkText:SetText((p.scrollMode or "linked") == "linked" and "=" or "|")
  grip:SetShown(not p.locked)
  paintLayoutButton(p)
  local style = p.frameStyle and p.frameStyle.feed or {}
  win:SetScale(style.scale or p.scale or 1)
  local theme = Logic.Theme(style.theme or p.theme or "graphite")
  local alpha = style.alpha or p.alpha or 0.5
  if theme then
    bg:SetColorTexture(theme.bg[1], theme.bg[2], theme.bg[3], alpha)
    tabBg:SetColorTexture(theme.panel[1], theme.panel[2], theme.panel[3], 0.92)
    tabText:SetTextColor(theme.accent[1], theme.accent[2], theme.accent[3])
      local edge = (p.borderStyle == "soft") and 0.28 or 0.7
    local thick = (p.borderStyle == "soft") and 2 or 1
    for i = 1, 4 do
      border[i]:SetColorTexture(theme.accent[1], theme.accent[2], theme.accent[3], edge)
      if i <= 2 then border[i]:SetHeight(thick) else border[i]:SetWidth(thick) end
    end
  else
    bg:SetColorTexture(0, 0, 0, p.alpha or 0.5)
  end
end

local function refreshTab(p)
  local hideTab = p.hideTab or (p.titleStrip == "hide" and p.locked)
  tab:SetShown(not hideTab)
  if (p.tabHover or p.titleStrip == "hover") and not hideTab then
    tab:SetAlpha((win:IsMouseOver() or tab:IsMouseOver()) and 1 or 0)
  else
    tab:SetAlpha(1)
  end
  if not p.locked and p.titleStrip == "hide" then
    tab:SetShown(true)
    tab:SetAlpha(1)
  end
end

local function refreshScroll(p)
  if scrolledBack() then
    if newWhileScrolled > 0 then
      scrollNote:SetText(tostring(newWhileScrolled) .. " new · click to jump")
    else
      scrollNote:SetText("scrolled back · click to jump")
    end
    scrollNote:Show()
  else
    scrollNote:Hide()
  end
  histIcon:SetShown(p.historyIcon and not p.hideTab and (tab:IsMouseOver() or histIcon:IsMouseOver() or not p.tabHover))
  local showScroll = p.scrollButtons ~= false
  scrollUp:SetShown(showScroll and histLen() > visibleRows() and offset < math.max(0, histLen() - visibleRows()))
  scrollDown:SetShown(showScroll and offset > 0)
  win:EnableMouse(not (p.locked and p.clickThrough and not p.tooltips))
end

function ns.Refresh()
  local p = ns.Profile()
  if not p then return end
  refreshSize(p)
  refreshLook(p)
  refreshTab(p)
  refreshScroll(p)
  laidRows, laidHeight = 0, 0
  ensureCap()
  if not inLockdown() then
    if ns.db and ns.db.pos then
      local pos = ns.db.pos
      win:ClearAllPoints()
      win:SetPoint(pos[1] or "CENTER", UIParent, pos[2] or "CENTER", pos[3] or 300, pos[4] or 0)
    else
      win:ClearAllPoints()
      win:SetPoint("CENTER", 300, 0)
    end
  end
  redraw()
end

local function columnUnderMouse(p)
  local x = GetCursorPosition and select(1, GetCursorPosition()) or 0
  local scale = win.GetEffectiveScale and win:GetEffectiveScale() or 1
  local left = win.GetLeft and win:GetLeft() or 0
  local right = win.GetRight and win:GetRight() or (left + (win:GetWidth() or 280))
  local rel = ((x / scale) - left) / math.max(1, right - left)
  if p.feedLayout == "three" then
    local order = p.columnOrder or { "incoming", "outgoing", "events" }
    local widths = Logic.NormalizeWidths(p.columnWidths, order)
    local acc = 0
    for i = 1, #order do
      acc = acc + (widths[order[i]] or 0)
      if rel <= acc then return order[i] end
    end
    return order[#order]
  end
  if rel < 0.5 then return "incoming" end
  return "outgoing"
end

win:SetScript("OnMouseWheel", function(_, delta)
  local p = ns.Profile()
  if p and (p.feedLayout == "columns" or p.feedLayout == "three") then
    if (p.scrollMode or "linked") == "linked" then
      linkedOff = math.max(0, linkedOff - delta)
      offset = linkedOff
    else
      local col = columnUnderMouse(p)
      if col == "incoming" then leftOff = math.max(0, leftOff - delta)
      elseif col == "outgoing" then rightOff = math.max(0, rightOff - delta)
      else eventOff = math.max(0, eventOff - delta) end
    end
    redraw()
    return
  end
  local step = 3
  if IsShiftKeyDown() then
    offset = delta > 0 and math.max(0, histLen() - visibleRows()) or 0
  elseif IsControlKeyDown() then
    jumpCombat(delta > 0 and 1 or -1)
  else
    offset = math.max(0, math.min(offset - delta * step, math.max(0, histLen() - visibleRows())))
  end
  if offset == 0 then newWhileScrolled = 0 end
  redraw()
end)

scrollUp:SetScript("OnClick", function()
  if IsShiftKeyDown() then
    offset = math.max(0, histLen() - visibleRows())
  elseif IsControlKeyDown() then
    jumpCombat(1)
  else
    offset = math.max(0, math.min(offset + 3, math.max(0, histLen() - visibleRows())))
  end
  scrollSound()
  redraw()
end)
scrollDown:SetScript("OnClick", function()
  if IsShiftKeyDown() then
    offset = 0
  elseif IsControlKeyDown() then
    jumpCombat(-1)
  else
    offset = math.max(0, offset - 3)
  end
  scrollSound()
  redraw()
end)

histIcon:SetScript("OnClick", function()
  if ns.OpenRecords then ns.OpenRecords() elseif ns.OpenHistory then ns.OpenHistory() end
end)
histIcon:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:SetText("Records")
  GameTooltip:Show()
end)
histIcon:SetScript("OnLeave", function() GameTooltip:Hide() end)

local function tabHoverTick()
  local p = ns.Profile()
  if not p then return end
  if p.hideTab then
    tab:SetAlpha(0)
    histIcon:Hide()
    return
  end
  if p.tabHover or p.titleStrip == "hover" then
    local over = win:IsMouseOver() or tab:IsMouseOver() or histIcon:IsMouseOver()
    tab:SetAlpha(over and 1 or 0)
    histIcon:SetShown(p.historyIcon and over)
  else
    tab:SetAlpha(1)
    histIcon:SetShown(p.historyIcon and true or false)
  end
end
win:SetScript("OnEnter", tabHoverTick)
win:SetScript("OnLeave", tabHoverTick)
tab:HookScript("OnEnter", tabHoverTick)
tab:HookScript("OnLeave", tabHoverTick)

tab:SetScript("OnClick", function(_, button)
  if button == "RightButton" then
    if ns.OpenOptions then ns.OpenOptions() end
  elseif ns.OpenMenu then
    ns.OpenMenu()
  end
end)
tab:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:SetText("EavesDrop Forever")
  GameTooltip:AddLine("Left-drag to move. Right-click for options.", 1, 1, 1)
  GameTooltip:AddLine("Wheel scrolls history. Shift-wheel jumps. Ctrl-wheel jumps by combat.", 0.8, 0.8, 0.8, true)
  GameTooltip:Show()
end)
tab:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- Frame fade uses a slow ticker only while the option is on and the frame is idle.
local idleTicker
local function armIdle()
  if idleTicker or not (C_Timer and C_Timer.NewTicker) then return end
  idleTicker = C_Timer.NewTicker(0.5, function()
    local p = ns.Profile()
    if not p or not p.fadeFrame then
      win:SetAlpha(1)
      idleTicker:Cancel()
      idleTicker = nil
      return
    end
    if GetTime() - lastActivity > 8 and not win:IsMouseOver() then
      win:SetAlpha(0.15)
    else
      win:SetAlpha(1)
    end
  end)
end

ns.Listen("ED_LOGIN", function()
  ns.Refresh()
  win:Show()
  if ns.Profile().fadeFrame then armIdle() end
end)
ns.Listen("ED_PROFILE", function()
  ns.Refresh()
  if ns.Profile().fadeFrame then armIdle() end
end)

function ns.ResetFadeClock()
  local now = GetTime()
  for i = 1, count do
    local e = histAt(i)
    if e then e.born = now end
  end
  redraw()
end

function ns.RowAlpha(index)
  local row = rows[index]
  return row and row.frame and row.frame._edAlpha
end

function ns.ScrollOffset()
  if linkedOff > 0 then return linkedOff end
  return offset
end

function ns.ScrollNote()
  return scrollNote and scrollNote:IsShown() and scrollNote:GetText() or nil
end

function ns.SetFeedLayout(layout)
  if layout == "columns" or layout == "three" then
    ns.Profile().feedLayout = layout
  else
    ns.Profile().feedLayout = "list"
  end
  offset, leftOff, rightOff, eventOff, linkedOff = 0, 0, 0, 0, 0
  newWhileScrolled = 0
  ns.Fire("ED_PROFILE")
end

function ns.SetScrollMode(mode)
  ns.Profile().scrollMode = mode == "independent" and "independent" or "linked"
  ns.Fire("ED_PROFILE")
end

function ns.ColumnNewer()
  return { incoming = leftOff, outgoing = rightOff, events = eventOff, linked = linkedOff }
end

function ns.NoteHealer(name)
  -- Attach the healer to the newest incoming heal if it has none yet.
  local e = histAt(1)
  if e and e.side == "left" and e.key == "heal" and not e.healer then
    e.healer = name
    e.who = e.who or name
  end
end

lockBtn:SetScript("OnClick", function()
  ns.Profile().locked = not ns.Profile().locked
  ns.Fire("ED_PROFILE")
end)
lockBtn:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:SetText(ns.Profile().locked and "Unlock frames" or "Lock frames")
  GameTooltip:AddLine("Locking hides the resize grip and stops dragging.", 1, 1, 1, true)
  GameTooltip:Show()
end)
lockBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

linkBtn:SetScript("OnClick", function()
  local p = ns.Profile()
  p.scrollMode = (p.scrollMode or "linked") == "linked" and "independent" or "linked"
  ns.Fire("ED_PROFILE")
end)
linkBtn:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  local linked = (ns.Profile().scrollMode or "linked") == "linked"
  GameTooltip:SetText(linked and "Linked by time" or "Independent")
  GameTooltip:AddLine(linked
    and "All columns scroll together, with rows lined up by time."
    or "Each column scrolls on its own. Best when the event column is sparse.", 1, 1, 1, true)
  GameTooltip:Show()
end)
linkBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

local sizingFeed = false

layoutBtn:SetScript("OnClick", function()
  local p = ns.Profile()
  if not p or p.layoutButton == false then return end
  local cur = p.feedLayout or "list"
  local nextLayout = (cur == "list" and "columns") or (cur == "columns" and "three") or "list"
  if ns.SetFeedLayout then ns.SetFeedLayout(nextLayout) end
end)
layoutBtn:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  local layout = (ns.Profile() and ns.Profile().feedLayout) or "list"
  GameTooltip:SetText("Feed layout")
  GameTooltip:AddLine("Now showing " .. layout .. ". Click to cycle one list, two columns, and three columns.", 1, 1, 1, true)
  GameTooltip:Show()
end)
layoutBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

local function showSizeReadout()
  local p = ns.Profile()
  if not p or p.resizeReadout == false or not sizingFeed then
    sizeReadout:Hide()
    return
  end
  local w = math.floor((win:GetWidth() or 0) + 0.5)
  local h = math.floor((win:GetHeight() or 0) + 0.5)
  sizeReadout:SetText(w .. " x " .. h)
  sizeReadout:Show()
end

local function hideSizeReadout()
  sizeReadout:Hide()
end

function ns.SizeReadout()
  if sizeReadout:IsShown() then return sizeReadout:GetText() end
  return nil
end

local sizeBefore
local divBefore
local dragCol
local dragDiv

local function restoreFeedSize()
  local p = ns.Profile()
  if not sizeBefore or not p then return end
  win:SetSize(sizeBefore.w, sizeBefore.h)
  p.width = sizeBefore.width
  p.rows = sizeBefore.rows
  p.userWidth = sizeBefore.userWidth
  p.frames = p.frames or {}
  p.frames.feed = p.frames.feed or {}
  p.frames.feed.w = sizeBefore.frameW
  p.frames.feed.h = sizeBefore.frameH
end

function ns.CancelFeedGesture()
  local changed = false
  if sizingFeed then
    win:StopMovingOrSizing()
    sizingFeed = false
    restoreFeedSize()
    sizeBefore = nil
    hideSizeReadout()
    changed = true
  else
    win:StopMovingOrSizing()
  end
  if movingFeed or moveBefore then
    movingFeed = false
    moveCancelled = true
    restoreFeedMove()
    changed = true
  end
  if dragDiv then
    dragDiv = nil
    local p = ns.Profile()
    if p and divBefore ~= nil then p.columnWidths = divBefore end
    divBefore = nil
    changed = true
  end
  if dragCol then
    dragCol = nil
    changed = true
  end
  if ns.CancelFrameGestures then ns.CancelFrameGestures() end
  if changed then ns.Fire("ED_PROFILE") end
end

grip:SetScript("OnMouseDown", function()
  if ns.Profile().locked or inLockdown() then return end
  local p = ns.Profile()
  local saved = p.frames and p.frames.feed or {}
  sizingFeed = true
  sizeBefore = {
    w = win:GetWidth(),
    h = win:GetHeight(),
    width = p.width,
    rows = p.rows,
    userWidth = p.userWidth,
    frameW = saved.w,
    frameH = saved.h,
  }
  win:SetResizable(true)
  win:StartSizing("BOTTOMRIGHT")
  showSizeReadout()
end)
grip:SetScript("OnMouseUp", function()
  win:StopMovingOrSizing()
  hideSizeReadout()
  if inLockdown() then
    if sizingFeed then
      sizingFeed = false
      restoreFeedSize()
      sizeBefore = nil
      ns.Fire("ED_PROFILE")
    end
    return
  end
  sizingFeed = false
  sizeBefore = nil
  local w, h = Logic.ClampSize(win:GetWidth(), win:GetHeight(), Logic.FRAME_BOUNDS.feed)
  win:SetSize(w, h)
  local p = ns.Profile()
  p.userWidth = true
  p.width = w
  p.rows = Logic.ResizeRows(h, p.rowHeight or 20, p.rowSpacing or 0, 22)
  laidRows = 0
  savePos()
  p.frames = p.frames or {}
  p.frames.feed = p.frames.feed or {}
  p.frames.feed.w = w
  p.frames.feed.h = h
  ns.Fire("ED_PROFILE")
end)
grip:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:SetText("Drag to resize")
  GameTooltip:Show()
end)
grip:SetScript("OnLeave", function() GameTooltip:Hide() end)

win:SetResizable(true)
win:SetScript("OnSizeChanged", function(_, w)
  local p = ns.Profile()
  if not p or inLockdown() then return end
  if autoWidth and w == autoWidth then return end
  -- An automatic three-column size is not a width the player chose.
  if p.feedLayout == "three" and not p.userWidth then
    laidRows = 0
    if redraw then redraw() end
    return
  end
  if w and w > 0 then
    autoWidth = nil
    p.width = w
  end
  laidRows = 0
  if redraw then redraw() end
  showSizeReadout()
end)

for i = 1, 3 do
  heads[i]:RegisterForDrag("LeftButton")
  heads[i]:SetScript("OnDragStart", function(self)
    if ns.Profile().locked or inLockdown() then return end
    dragCol = self.column
  end)
  heads[i]:SetScript("OnDragStop", function()
    local p = ns.Profile()
    if inLockdown() or not dragCol or not p or p.feedLayout ~= "three" then dragCol = nil return end
    local over = columnUnderMouse(p)
    local order = p.columnOrder or { "incoming", "outgoing", "events" }
    local a, b
    for n = 1, #order do
      if order[n] == dragCol then a = n end
      if order[n] == over then b = n end
    end
    if a and b and a ~= b then
      order[a], order[b] = order[b], order[a]
      p.columnOrder = order
      ns.Fire("ED_PROFILE")
    end
    dragCol = nil
  end)
end

for i = 1, 2 do
  dividers[i]:SetScript("OnMouseDown", function(self)
    if ns.Profile().locked or inLockdown() then return end
    local p = ns.Profile()
    divBefore = p and p.columnWidths and Logic.Copy(p.columnWidths) or p and p.columnWidths or {}
    dragDiv = self.index
  end)
  dividers[i]:SetScript("OnMouseUp", function()
    if inLockdown() then
      ns.CancelFeedGesture()
      return
    end
    dragDiv = nil
    divBefore = nil
    savePos()
    ns.Fire("ED_PROFILE")
  end)
  dividers[i].index = i
end

local function applyDivider(index, cursorX)
  local p = ns.Profile()
  if not p or p.locked or inLockdown() then return end
  local scale = win:GetEffectiveScale() or 1
  local left = win:GetLeft() or 0
  local width = math.max(1, win:GetWidth() or 280)
  local rel = Logic.CursorRel(cursorX, scale, left, width, 4)
  local order = p.feedLayout == "three" and (p.columnOrder or { "incoming", "outgoing", "events" })
    or { "incoming", "outgoing" }
  p.columnWidths = Logic.MoveDivider(p.columnWidths, order, index, rel, 0.12)
  laidRows = 0
  redraw()
end

function ns.DragDivider(index, cursorX)
  applyDivider(index, cursorX)
end

function ns.FeedLabels()
  return {
    incoming = leftLabel:IsShown() and leftLabel:GetText() or nil,
    outgoing = rightLabel:IsShown() and rightLabel:GetText() or nil,
    incomingPoint = leftLabel._edPoint,
    outgoingPoint = rightLabel._edPoint,
    incomingX = leftLabel._edX,
    outgoingX = rightLabel._edX,
    midPoint = midStrip.point and midStrip.point[1] or "BOTTOM",
  }
end

function ns.BorderSize()
  return border[1].h or 1
end

function ns.BarTexturePath()
  local p = ns.Profile()
  if p and p.barTexture == "shaded" then return "Interface\\TargetingFrame\\UI-StatusBar" end
  return "Interface\\Buttons\\WHITE8X8"
end

function ns.RowCells(index)
  local row = rows[index]
  if not row then return nil end
  local lp = row.left.icon.point
  local rp = row.right.icon.point
  return {
    leftPoint = row.left.icon._edPoint or (lp and lp[1]) or nil,
    rightPoint = row.right.icon._edPoint or (rp and rp[1]) or nil,
    eventShown = row.event and row.event.icon:IsShown() or false,
  }
end

function ns.CellWidths(index)
  local row = rows[index]
  if not row then return nil end
  return {
    left = row.left.text.w or row.left.text:GetWidth(),
    right = row.right.text.w or row.right.text:GetWidth(),
    event = row.event and (row.event.text.w or row.event.text:GetWidth()) or 0,
  }
end

function ns.CellTexts(index)
  local row = rows[index]
  if not row then return nil end
  return {
    left = row.left.text:GetText(),
    right = row.right.text:GetText(),
    event = row.event and row.event.text:GetText() or "",
  }
end

function ns.NewerNote(index)
  local note = colNote[index]
  if note and note:IsShown() then return note:GetText() end
  return nil
end

win:HookScript("OnUpdate", function()
  if not dragDiv then return end
  local x = GetCursorPosition and select(1, GetCursorPosition()) or 0
  applyDivider(dragDiv, x)
end)

for i = 1, 3 do
  heads[i].column = nil
end

local rawPaint = ns.PaintColumns
function ns.PaintColumns(p, n, layout)
  rawPaint(p, n, layout)
  local order = layout == "three" and (p.columnOrder or { "incoming", "outgoing", "events" })
    or { "incoming", "outgoing" }
  for i = 1, #order do heads[i].column = order[i] end
end

ns.Listen("ED_LOGIN", function()
  if ns.RefreshFrames then ns.RefreshFrames() end
end)

local regen = CreateFrame("Frame")
regen:RegisterEvent("PLAYER_REGEN_DISABLED")
regen:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_REGEN_DISABLED" then ns.CancelFeedGesture() end
end)

ns.redraw = redraw
