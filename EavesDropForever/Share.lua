-- Share a fight summary after combat, when totals are readable.
-- Chat restrictions fail gracefully. A copy box holds the Discord line.
local _, ns = ...
local Logic = ns.Logic

local copyWin

local CHANNEL = {
  party = "PARTY", guild = "GUILD", say = "SAY", raid = "RAID",
}

local function inCombat()
  if InCombatLockdown then
    local ok, v = pcall(InCombatLockdown)
    if ok and v then return true end
  end
  return false
end

local function currentFight()
  if ns.SegmentList then
    local list = ns.SegmentList()
    if list and list[#list] then return list[#list] end
  end
  if ns.Fight and ns.Fight.start then
    local elapsed = math.max(1, GetTime() - ns.Fight.start)
    return {
      name = "Last fight",
      start = ns.Fight.start,
      stop = GetTime(),
      elapsed = elapsed,
      damage = ns.Fight.dout,
      dout = ns.Fight.dout,
      plain = ns.Fight.plain,
      spells = {},
    }
  end
  if ns.lastFightElapsed and ns.Fight then
    return {
      name = "Last fight",
      elapsed = ns.lastFightElapsed,
      damage = ns.Fight.dout,
      dout = ns.Fight.dout,
      plain = ns.Fight.plain,
      spells = {},
    }
  end
  return nil
end

function ns.ShareText(fight)
  fight = fight or (ns.ReviewFight and ns.ReviewFight()) or currentFight()
  return Logic.ShareLine(fight)
end

local function ensureCopy()
  if copyWin then return copyWin end
  copyWin = CreateFrame("Frame", "EavesDropForeverShare", UIParent, "BackdropTemplate")
  copyWin:SetSize(420, 120)
  copyWin:SetPoint("CENTER", 0, 80)
  copyWin:SetFrameStrata("DIALOG")
  copyWin:SetMovable(true)
  copyWin:EnableMouse(true)
  copyWin:RegisterForDrag("LeftButton")
  if ns.BindFrame then
    ns.BindFrame(copyWin, { id = "share", locked = function() return ns.Profile().locked end })
  end
  copyWin:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
  copyWin:SetBackdropColor(0.06, 0.06, 0.07, 0.96)
  copyWin:Hide()
  copyWin.title = copyWin:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  copyWin.title:SetPoint("TOPLEFT", 12, -10)
  copyWin.title:SetText("Share fight")
  local close = CreateFrame("Button", nil, copyWin, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  local box = CreateFrame("EditBox", nil, copyWin, "InputBoxTemplate")
  box:SetSize(390, 20)
  box:SetPoint("TOPLEFT", 16, -40)
  box:SetAutoFocus(false)
  copyWin.box = box
  copyWin.line = copyWin:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  copyWin.line:SetPoint("TOPLEFT", 16, -40)
  copyWin.line:SetPoint("RIGHT", -16, 0)
  copyWin.line:SetJustifyH("LEFT")
  copyWin.note = copyWin:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  copyWin.note:SetPoint("TOPLEFT", 16, -68)
  copyWin.note:SetText("Copy this line for Discord.")
  if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "EavesDropForeverShare" end
  return copyWin
end

function ns.OpenShareCopy(text)
  local f = ensureCopy()
  f:Show()
  f.box:SetText(text or "")
  if f.line then f.line:SetText(text or "") end
  f.box:HighlightText()
  f.box:SetFocus()
end

function ns.ShareFight(channel)
  if not ns.On("shareFight") then
    ns.Print("share fight is off.")
    return false, "off"
  end
  if inCombat() then
    ns.Print("cannot share during combat.")
    return false, "combat"
  end
  local line, err = ns.ShareText()
  if not line then
    ns.Print(err == "secret" and "fight totals are hidden." or "no fight to share.")
    ns.OpenShareCopy("")
    return false, err or "empty"
  end
  ns.OpenShareCopy(line)
  channel = (channel or "party"):lower()
  local chat = CHANNEL[channel]
  if not chat then
    ns.Print("use party, guild, say, or raid.")
    return false, "channel"
  end
  if chat == "PARTY" and IsInGroup and not IsInGroup() then
    ns.Print("you are not in a party. The copy box is ready.")
    return false, "channel"
  end
  if chat == "RAID" and IsInRaid and not IsInRaid() then
    ns.Print("you are not in a raid. The copy box is ready.")
    return false, "channel"
  end
  if chat == "GUILD" and IsInGuild and not IsInGuild() then
    ns.Print("you are not in a guild. The copy box is ready.")
    return false, "channel"
  end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  if not send then
    ns.Print("chat is not available. The copy box is ready.")
    return false, "chat"
  end
  local ok = pcall(send, line, chat)
  if not ok then
    ns.Print("the game blocked the post. The copy box is ready.")
    return false, "blocked"
  end
  ns.Print("shared: " .. line)
  return true, line
end
