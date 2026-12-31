-- All-time high-value records. Readable amounts only. Secret amounts and
-- secret spell names are never ranked or stored. Off only when the player
-- turns keep-records off; the high-hit bang still follows highHits.
local _, ns = ...
local Logic = ns.Logic
local secret = ns.Secret

local win
local view = "out:damage"
local VIEWS = {
  { key = "out:damage", label = "Outgoing damage" },
  { key = "out:heal", label = "Outgoing heals" },
  { key = "in:damage", label = "Incoming damage" },
  { key = "in:heal", label = "Incoming heals" },
}

local function store()
  if not ns.db then return nil end
  ns.db.records = ns.db.records or {}
  local key = ns.CharKey and ns.CharKey() or "Unknown-Realm"
  ns.db.records[key] = ns.db.records[key] or { hidden = 0, spells = {} }
  return ns.db.records[key]
end

local function spellKey(entry)
  if not entry then return nil end
  if secret(entry.name) or secret(entry.spellId) then return nil end
  if type(entry.name) == "string" and entry.name ~= "" then return entry.name end
  if entry.spellId and not secret(entry.spellId) then return "spell:" .. tostring(entry.spellId) end
  if entry.key == "heal" then return "Heal" end
  if type(entry.key) == "number" and Logic.SCHOOL[entry.key] then
    return Logic.SCHOOL[entry.key].name
  end
  if type(entry.kind) == "string" then return entry.kind end
  return "Hit"
end

function ns.NoteRecord(entry)
  if not ns.On("keepRecords") then return end
  if not entry or entry.amount == nil then return end
  local bag = store()
  if not bag then return end
  if secret(entry.amount) or secret(entry.name) then
    bag.hidden = (bag.hidden or 0) + 1
    return
  end
  local name = spellKey(entry)
  if not name then
    bag.hidden = (bag.hidden or 0) + 1
    return
  end
  local heal = entry.key == "heal"
  local bucket = Logic.RecordBucket(entry.side, heal, entry.crit)
  bag.spells[name] = bag.spells[name] or { icon = entry.icon }
  local rec = bag.spells[name]
  rec.icon = rec.icon or entry.icon
  local isNew = Logic.ConsiderRecord(rec, bucket, entry.amount, entry.stamp or ns.NowStamp())
  if isNew and ns.On("highHits") then entry.high = true end
  if not rec[bucket] then
    Logic.ConsiderRecord(rec, bucket, entry.amount, entry.stamp or ns.NowStamp())
  end
end

function ns.ResetRecords()
  local bag = store()
  if bag then
    bag.spells = {}
    bag.hidden = 0
  end
  if win and win:IsShown() then ns.FillRecords() end
end

local function theme()
  if ns.ThemeColors then return ns.ThemeColors() end
  return { bg = { 0.07, 0.07, 0.08, 0.96 }, accent = { 0.78, 0.78, 0.8 }, text = { 0.92, 0.92, 0.93 } }
end

local function ensure()
  if win then return win end
  win = CreateFrame("Frame", "EavesDropForeverRecords", UIParent, "BackdropTemplate")
  win:SetSize(420, 360)
  win:SetPoint("CENTER", 40, 20)
  win:SetFrameStrata("DIALOG")
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", win.StopMovingOrSizing)
  if ns.BindFrame then
    ns.BindFrame(win, { id = "records", locked = function() return ns.Profile().locked end })
  end
  win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
  win:Hide()
  win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  win.title:SetPoint("TOPLEFT", 12, -10)
  win.title:SetText("Records")
  local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  win.tabs = {}
  for i, item in ipairs(VIEWS) do
    local b = CreateFrame("Button", nil, win)
    b:SetSize(96, 18)
    b:SetPoint("TOPLEFT", 10 + (i - 1) * 100, -32)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER")
    b.text:SetText(item.label)
    b.key = item.key
    b:SetScript("OnClick", function()
      view = item.key
      ns.FillRecords()
    end)
    win.tabs[i] = b
  end
  win.note = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  win.note:SetPoint("TOPLEFT", 12, -54)
  win.note:SetPoint("RIGHT", -12, 0)
  win.note:SetJustifyH("LEFT")
  win.rows = {}
  for i = 1, 10 do
    local row = CreateFrame("Button", nil, win)
    row:SetSize(396, 22)
    row:SetPoint("TOPLEFT", 12, -74 - (i - 1) * 24)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(16, 16)
    row.icon:SetPoint("LEFT", 2, 0)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", 22, 0)
    row:SetScript("OnEnter", function(self)
      if not self.tip then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(self.tipTitle or "Record")
      GameTooltip:AddLine(self.tip, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    win.rows[i] = row
  end
  local reset = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  reset:SetSize(80, 20)
  reset:SetPoint("BOTTOMLEFT", 12, 10)
  reset:SetText("Reset")
  reset.label = reset:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  reset.label:SetPoint("CENTER")
  reset.label:SetText("Reset")
  reset:SetScript("OnClick", function()
    if win.confirm then
      ns.ResetRecords()
      win.confirm = false
      ns.Print("records cleared.")
    else
      win.confirm = true
      ns.Print("click Reset again to clear records.")
    end
  end)
  win.scroll = 0
  win:EnableMouseWheel(true)
  win:SetScript("OnMouseWheel", function(self, delta)
    self.scroll = math.max(0, (self.scroll or 0) - delta)
    ns.FillRecords()
  end)
  if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "EavesDropForeverRecords" end
  return win
end

function ns.FillRecords()
  local f = ensure()
  local t = theme()
  f:SetBackdropColor(t.bg[1], t.bg[2], t.bg[3], 0.96)
  f:SetBackdropBorderColor(t.accent[1], t.accent[2], t.accent[3], 0.8)
  for _, tab in ipairs(f.tabs) do
    if tab.key == view then
      tab.text:SetTextColor(t.accent[1], t.accent[2], t.accent[3])
    else
      tab.text:SetTextColor(1, 1, 1)
    end
  end
  local bag = store() or { spells = {}, hidden = 0 }
  if (bag.hidden or 0) > 0 then
    f.note:SetText("Some hits could not be ranked because their values were hidden.")
  else
    f.note:SetText("")
  end
  local list = {}
  for name, rec in pairs(bag.spells or {}) do
    local normal = rec[view .. ":normal"]
    local crit = rec[view .. ":crit"]
    if normal or crit then
      list[#list + 1] = { name = name, rec = rec, normal = normal, crit = crit }
    end
  end
  table.sort(list, function(a, b)
    local av = (a.crit and a.crit.amount) or (a.normal and a.normal.amount) or 0
    local bv = (b.crit and b.crit.amount) or (b.normal and b.normal.amount) or 0
    return av > bv
  end)
  local scroll = f.scroll or 0
  if scroll > math.max(0, #list - #f.rows) then scroll = math.max(0, #list - #f.rows) end
  f.scroll = scroll
  for i = 1, #f.rows do
    local row = f.rows[i]
    local item = list[i + scroll]
    if item then
      row:Show()
      row.icon:SetTexture(item.rec.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
      local n = item.normal and (Logic.Abbreviate(item.normal.amount, "short") or "?") or "-"
      local c = item.crit and (Logic.Abbreviate(item.crit.amount, "short") or "?") or "-"
      row.text:SetText(item.name .. "   " .. n .. "   crit " .. c)
      row.tipTitle = item.name
      local whenN = item.normal and item.normal.stamp or "none"
      local whenC = item.crit and item.crit.stamp or "none"
      row.tip = "Best normal set " .. tostring(whenN) .. ". Best crit set " .. tostring(whenC) .. "."
    else
      row:Hide()
      row.tip = nil
    end
  end
end

function ns.OpenRecords()
  local f = ensure()
  f:Show()
  ns.FillRecords()
end

function ns.RecordsVisible()
  local bag = store() or { spells = {}, hidden = 0 }
  local n = 0
  for _ in pairs(bag.spells or {}) do n = n + 1 end
  return { count = n, hidden = bag.hidden or 0, view = view, shown = win and win:IsShown() }
end

ns.Listen("ED_LOGIN", function()
  store()
end)
