-- Custom options window: themes, search, pinned rows, pill toggles, credits.
local _, ns = ...
local Logic = ns.Logic

function ns.ThemeColors(id)
  local p = ns.Profile()
  local style = p and id and p.frameStyle and p.frameStyle[id]
  local name = (style and style.theme) or (p and p.theme) or "graphite"
  return Logic.Theme(name), name
end

local FEATURES = {
  { key = "incoming", cat = "Combat", label = "Incoming hits", desc = "Damage and misses on you, left side." },
  { key = "outgoing", cat = "Combat", label = "Outgoing hits", desc = "Your damage, right side." },
  { key = "heals", cat = "Combat", label = "Heals", desc = "Heals on you and heals you land." },
  { key = "misses", cat = "Combat", label = "Misses", desc = "Dodge, parry, block, resist, absorb, immune." },
  { key = "crits", cat = "Combat", label = "Crit emphasis", desc = "Larger text and a trailing bang." },
  { key = "pet", cat = "Combat", label = "Pet hits", desc = "Hits on your pet." },
  { key = "filter", cat = "Combat", label = "My-actions filter",
    desc = "Show an outgoing hit only when a combat-log line arrives with it. The line text is not read." },
  { key = "colors", cat = "Combat", label = "Log line colours",
    desc = "At logout, colour Blizzard combat-log lines by event type so the filter can classify them." },
  { key = "schoolColors", cat = "Combat", label = "School colours", desc = "Colour outgoing spell damage by school." },
  { key = "spellIcons", cat = "Combat", label = "Spell icons", desc = "Match outgoing hits to your recent casts." },
  { key = "merge", cat = "Combat", label = "Merge ticks", desc = "Combine readable DoT and HoT ticks that land close together." },
  { key = "highHits", cat = "Combat", label = "High hits", desc = "Mark a new personal high with a bang when the amount is readable." },
  { key = "kills", cat = "Combat", label = "Killing blows", desc = "A Kill line when a coloured party-kill line arrives." },
  { key = "interrupts", cat = "Combat", label = "Interrupts", desc = "UNIT_SPELLCAST_INTERRUPTED on you or your target." },
  { key = "healerNames", cat = "Combat", label = "Healer names",
    desc = "Attach a healer name from combat text when the client still shows it." },
  { key = "spellNames", cat = "Combat", label = "Spell names", desc = "Show the matched spell name on the row." },
  { key = "targetNames", cat = "Combat", label = "Target names", desc = "Show the victim name on outgoing hits." },
  { key = "incomingSchool", cat = "Combat", label = "Incoming school", desc = "Name the school on incoming magic hits." },
  { key = "petMark", cat = "Combat", label = "Pet mark", desc = "Mark hits on your pet with Pet." },
  { key = "mergeSecret", cat = "Combat", label = "Count secret ticks",
    desc = "When amounts are secret, merge matching ticks and show a count." },
  { key = "flagWords", cat = "Combat", label = "Glancing and crushing words",
    desc = "Write Glancing or Crushing instead of the short marks." },
  { key = "periodPanel", cat = "Combat", label = "Periodic effect panel",
    desc = "List your damage-over-time and heal-over-time effects. Off by default." },
  { key = "periodEnemies", cat = "Combat", label = "Periodic enemies", desc = "Show enemies on the periodic panel." },
  { key = "periodAllies", cat = "Combat", label = "Periodic allies", desc = "Show allies on the periodic panel." },
  { key = "periodPlayer", cat = "Combat", label = "Periodic self row", desc = "Show the player on the periodic panel." },
  { key = "periodSelf", cat = "Combat", label = "Periodic self heals", desc = "Show a heal-over-time on the player." },
  { key = "periodOnlyTarget", cat = "Combat", label = "Periodic current target",
    desc = "Show only the current target on the periodic panel." },
  { key = "periodClicks", cat = "Combat", label = "Periodic clicks",
    desc = "Click a periodic row to target that unit when the client allows it." },
  { key = "periodHealth", cat = "Combat", label = "Periodic health", desc = "Show a health bar on periodic rows." },
  { key = "periodTime", cat = "Combat", label = "Periodic time left", desc = "Show the time left on each periodic spell." },
  { key = "periodWarn", cat = "Combat", label = "Periodic warning colour",
    desc = "Use a warning colour when a periodic spell is near the end." },
  { key = "periodMissing", cat = "Combat", label = "Periodic missing marks", desc = "Keep a missing mark after a periodic spell ends." },
  { key = "periodMark", cat = "Combat", label = "Periodic combat mark",
    desc = "In combat, a click may mark an enemy when targeting is blocked." },
  { key = "periodLocked", cat = "Combat", label = "Lock periodic panel", desc = "Prevent dragging the periodic panel." },
  { key = "periodBackground", cat = "Combat", label = "Periodic background", desc = "Draw a background behind the periodic panel." },
  { key = "liveMeter", cat = "Notices", label = "Live meter totals", desc = "Show damage-meter totals during a fight. Off by default." },
  { key = "lastFight", cat = "Notices", label = "Last fight recall", desc = "Keep the last fight summary for /ed last." },
  { key = "longBlacklist", cat = "Display", label = "Long blacklist box",
    desc = "Use a taller blacklist box that can hold several lines." },
  { key = "combat", cat = "Notices", label = "Combat markers", desc = "+++Combat+++ and the end of the fight." },
  { key = "summary", cat = "Notices", label = "Combat summary",
    desc = "Damage, healing, DPS and HPS when amounts were readable, plus damage-meter spell totals." },
  { key = "buffs", cat = "Notices", label = "Buffs gained", desc = "SPELL_AURA_START." },
  { key = "debuffs", cat = "Notices", label = "Debuffs gained", desc = "SPELL_AURA_START_HARMFUL." },
  { key = "buffFades", cat = "Notices", label = "Buff fades", desc = "SPELL_AURA_END." },
  { key = "debuffFades", cat = "Notices", label = "Debuff fades", desc = "SPELL_AURA_END_HARMFUL." },
  { key = "power", cat = "Notices", label = "Power gains", desc = "Energize combat text." },
  { key = "xp", cat = "Notices", label = "Experience", desc = "XP gains and level ups, when UnitXP is readable." },
  { key = "reputation", cat = "Notices", label = "Reputation", desc = "Faction combat text." },
  { key = "honor", cat = "Notices", label = "Honor", desc = "Honor combat text." },
  { key = "skill", cat = "Notices", label = "Skill ups", desc = "CHAT_MSG_SKILL." },
  { key = "loot", cat = "Notices", label = "Loot", desc = "CHAT_MSG_LOOT. Off by default." },
  { key = "money", cat = "Notices", label = "Money", desc = "Copper gained. Off by default." },
  { key = "warnings", cat = "Notices", label = "Low health and mana",
    desc = "Only when health or mana is readable. Secret values are left alone." },
  { key = "deathRecap", cat = "Death", label = "Death recap", desc = "Record the hits and heals before you die." },
  { key = "deathAuto", cat = "Death", label = "Open recap on death", desc = "Show the recap window after you die." },
  { key = "deathHistory", cat = "Death", label = "Death history", desc = "Keep a short local list of full recaps. Off by default." },
  { key = "deathNotes", cat = "Death", label = "Death notes", desc = "Say why the death happened, such as a burst or several attackers." },
  { key = "deathAdvice", cat = "Death", label = "Death class advice", desc = "Add a short class tip on the death recap. Off by default." },
  { key = "deathHideRez", cat = "Death", label = "Hide recap on resurrection",
    desc = "Hide the death window after a real resurrection. Release alone does not hide it." },
  { key = "deathSound", cat = "Death", label = "Death sound", desc = "Play a sound when the death recap opens. Off by default." },
  { key = "deathDuel", cat = "Death", label = "Duel recap",
    desc = "After a duel that ends without a death, open a recap built from the meter. Off by default." },
  { key = "segmentSave", cat = "Fights", label = "Save fights", desc = "Save each fight the player takes part in. Off by default." },
  { key = "segmentMenu", cat = "Fights", label = "Fight menu",
    desc = "Pick the current fight, a past fight, or the combined total. Off by default." },
  { key = "segmentReview", cat = "Fights", label = "Review window",
    desc = "Review a saved fight as a summary with spell and target breakdowns. Off by default." },
  { key = "segmentReplay", cat = "Fights", label = "Replay window",
    desc = "Replay a saved fight with play, pause, speed, and seek. Off by default." },
  { key = "segmentBattleground", cat = "Fights", label = "Battleground as one fight",
    desc = "Keep one fight for a whole battleground match." },
  { key = "segmentCullOrdinary", cat = "Fights", label = "Remove ordinary fights",
    desc = "Drop ordinary dungeon and raid fights after two later fights. Off by default." },
  { key = "segmentCullWorld", cat = "Fights", label = "World fights as ordinary",
    desc = "Treat open-world fights as ordinary fights for automatic removal. Off by default." },
  { key = "segmentKeepBestWipe", cat = "Fights", label = "Keep the best wipe",
    desc = "Keep the wipe with the best readable progress even if it is the oldest." },
  { key = "segmentHoldBoss", cat = "Fights", label = "Hold view after a boss",
    desc = "After a boss fight, do not jump to the next ordinary fight for a short time." },
  { key = "segmentClearLogout", cat = "Fights", label = "Clear combined on logout",
    desc = "Clear the combined total when the player logs out. Off by default." },
  { key = "segmentClearRaidBoss", cat = "Fights", label = "Clear combined on raid boss",
    desc = "Clear the combined total when a different raid boss is engaged." },
  { key = "segmentClearMythic", cat = "Fights", label = "Clear combined on mythic run",
    desc = "Clear the combined total when a new mythic run starts." },
  { key = "segmentClearBG", cat = "Fights", label = "Clear combined in battleground",
    desc = "Clear the combined total when the player enters a battleground." },
  { key = "segmentMixAll", cat = "Fights", label = "Combined: every fight", desc = "Add every saved fight to the combined total." },
  { key = "segmentMixDungeonBoss", cat = "Fights", label = "Combined: dungeon bosses",
    desc = "Add dungeon boss fights to the combined total." },
  { key = "segmentMixDungeonTrash", cat = "Fights", label = "Combined: dungeon ordinary",
    desc = "Add ordinary dungeon fights to the combined total." },
  { key = "segmentMixRaidBoss", cat = "Fights", label = "Combined: raid bosses", desc = "Add raid boss fights to the combined total." },
  { key = "segmentMixRaidTrash", cat = "Fights", label = "Combined: raid ordinary",
    desc = "Add ordinary raid fights to the combined total." },
  { key = "sct", cat = "Display", label = "Floating combat text", desc = "Optional SCT-style numbers. Off by default." },
  { key = "fade", cat = "Display", label = "Fade old rows", desc = "Rows fade after the fade time." },
  { key = "fadeFrame", cat = "Display", label = "Fade idle frame", desc = "Dim the frame when nothing new has arrived." },
  { key = "timestamps", cat = "Display", label = "Timestamps", desc = "Show the time on each row." },
  { key = "tooltips", cat = "Display", label = "Row tooltips", desc = "Full detail on mouseover." },
  { key = "tooltipStamp", cat = "Display", label = "Time in tooltips", desc = "Put the timestamp in the tooltip." },
  { key = "flip", cat = "Display", label = "Flip sides", desc = "Incoming on the right, outgoing on the left." },
  { key = "locked", cat = "Display", label = "Lock frame", desc = "Prevent dragging." },
  { key = "hideTab", cat = "Display", label = "Hide tab", desc = "Hide the EavesDrop tab. /ed still opens options." },
  { key = "minimap", cat = "Display", label = "Minimap button", desc = "Show the minimap button." },
  { key = "clickThrough", cat = "Display", label = "Click through when locked", desc = "Ignore mouse while locked if tooltips are off." },
  { key = "keepRecords", cat = "Combat", label = "Keep records across sessions",
    desc = "Save the biggest readable hit and heal for each spell." },
  { key = "pauseFadeCombat", cat = "Display", label = "Keep rows visible in combat", desc = "Rows do not fade while you are in combat." },
  { key = "deathRow", cat = "Death", label = "Own death row", desc = "A middle notice when you die, with dagger marks around your name." },
  { key = "killVictim", cat = "Combat", label = "Name the kill victim", desc = "Put a readable victim name on the Kill line." },
  { key = "summaryHover", cat = "Notices", label = "Summary hover breakdown",
    desc = "Hover the end-of-fight summary for totals and rates." },
  { key = "powerTypeName", cat = "Notices", label = "Name the power type",
    desc = "Write Energy, Rage, or Mana on a power gain when the type is readable." },
  { key = "weaponBuffs", cat = "Notices", label = "Weapon buff notices",
    desc = "Notice a temporary weapon buff applied or faded, when the client reports it." },
  { key = "scrollButtons", cat = "Display", label = "Scroll buttons",
    desc = "Up and down arrows on the feed. Shift jumps, Ctrl jumps by combat." },
  { key = "staggerFade", cat = "Display", label = "Staggered row fade", desc = "Older rows begin fading before newer ones." },
  { key = "hoverHighlight", cat = "Display", label = "Row hover highlight", desc = "Lightly highlight the row under the mouse." },
  { key = "tabHover", cat = "Display", label = "Tab fades in on hover", desc = "Hide the tab until the mouse is over the feed." },
  { key = "historyIcon", cat = "Display", label = "History icon", desc = "A small icon beside the tab opens records." },
  { key = "altShortcuts", cat = "Display", label = "Alt-click shortcuts",
    desc = "Alt-left-click opens options. Alt-right-click opens records." },
  { key = "swingTimer", cat = "Combat", label = "Swing timer", desc = "Main-hand, off-hand, and ranged swing bars. Off by default." },
  { key = "swingLocked", cat = "Combat", label = "Lock swing timer", desc = "Prevent dragging the swing timer." },
  { key = "swingRangeTint", cat = "Combat", label = "Swing range tint", desc = "Tint a swing bar when the target is out of range." },
  { key = "procAlerts", cat = "Combat", label = "Proc alerts", desc = "Middle notices for procs and reactive abilities. Off by default." },
  { key = "procSwordSpec", cat = "Combat", label = "Sword Specialization alerts", desc = "Notice a Sword Specialization extra attack." },
  { key = "procWeapon", cat = "Combat", label = "Weapon and trinket procs",
    desc = "Notice a weapon or trinket proc from the spell overlay." },
  { key = "procRiposte", cat = "Combat", label = "Riposte ready", desc = "Notice Riposte after you dodge or parry." },
  { key = "procCooldown", cat = "Combat", label = "Cooldown ready alerts",
    desc = "Notice a ready cooldown only when the cooldown is readable." },
  { key = "fightExtras", cat = "Fights", label = "Fight breakdown extras",
    desc = "Avoidable damage, interrupts, dispels, and a LIVE / EXACT / FINAL badge. Off by default." },
  { key = "farmStats", cat = "Notices", label = "Farm stats",
    desc = "Gold per hour, XP per hour, kills, loot, and time to next level. Off by default." },
  { key = "farmWindow", cat = "Notices", label = "Farm stats window", desc = "Allow the farm stats window." },
  { key = "rogueUpkeep", cat = "Notices", label = "Rogue upkeep notices",
    desc = "Poison missing, expiring, or low charges, and Slice and Dice fading. Off by default." },
  { key = "soundCues", cat = "Display", label = "Sound cues",
    desc = "Play a sound for crits, kills, interrupts, procs, low health, and combat. Off by default." },
  { key = "soundCrit", cat = "Display", label = "Crit sound", desc = "Play a sound on a critical hit." },
  { key = "soundKill", cat = "Display", label = "Killing blow sound", desc = "Play a sound on a killing blow." },
  { key = "soundInterrupt", cat = "Display", label = "Interrupt sound", desc = "Play a sound on an interrupt." },
  { key = "soundProc", cat = "Display", label = "Proc sound", desc = "Play a sound on a proc alert." },
  { key = "soundLowHealth", cat = "Display", label = "Low health sound", desc = "Play a sound on a low health warning." },
  { key = "soundCombat", cat = "Display", label = "Combat start and end sound", desc = "Play a sound when combat starts or ends." },
  { key = "shareFight", cat = "Fights", label = "Share fight summary", desc = "Post a short fight summary after combat. Off by default." },
  { key = "hoverWho", cat = "Combat", label = "Hover a hit to see who",
    desc = "Show Blizzard's combat-log sentence on hover. Needs a reload after the Done To filter is written at logout. Off by default." },
  { key = "incomingCC", cat = "Combat", label = "Incoming crowd control warning",
    desc = "Warn when an enemy casts crowd control at you. Seen when the caster is your target, focus, or a nameplate. Off by default." },
  { key = "crowdControl", cat = "Combat", label = "Crowd control on you",
    desc = "Notice stuns, fears, roots, silences, and lockouts. Off by default." },
  { key = "crowdSound", cat = "Combat", label = "Crowd control sound",
    desc = "Play a sound once per new crowd control. Needs Crowd control on you." },
  { key = "procTracker", cat = "Combat", label = "Proc tracker",
    desc = "A row of proc icons with time left. Off by default. Needs the game's aura container when that is how the client draws auras." },
  { key = "procTrackerLocked", cat = "Combat", label = "Lock proc tracker", desc = "Prevent dragging the proc tracker." },
  { key = "procSpellChanges", cat = "Combat", label = "Procs shown by spell changes",
    desc = "Notice a proc that makes a spell instant, faster, or free. Off by default." },
  { key = "markUnsure", cat = "Combat", label = "Mark unsure hits",
    desc = "Dim an outgoing hit that may not be yours, and add a question mark. Off by default." },
  { key = "partialAmounts", cat = "Combat", label = "Resisted, blocked and absorbed amounts",
    desc = "Show partial resist, block, and absorb notes on hits and heals. Off by default." },
  { key = "dispelNotices", cat = "Combat", label = "Dispels you land",
    desc = "Notice a purge, cleanse, steal, or failed dispel. Needs log line colours. Off by default." },
  { key = "breakCC", cat = "Combat", label = "Your damage broke crowd control",
    desc = "Notice when your damage breaks crowd control. Needs log line colours. Off by default." },
  { key = "ccResisted", cat = "Combat", label = "Your crowd control resisted",
    desc = "Notice when your Gouge, Blind, or similar spell is resisted. Off by default." },
  { key = "interruptLockout", cat = "Combat", label = "Interrupt lockout countdown",
    desc = "Add the enemy name and lockout seconds to an interrupt notice. Off by default." },
  { key = "hideTracking", cat = "Notices", label = "Hide tracking buffs",
    desc = "Skip Find Herbs and other tracking buffs. In combat a hidden name can still show. Off by default." },
  { key = "joinGains", cat = "Notices", label = "Join close XP and money gains",
    desc = "Join experience or money gains that arrive within 2 seconds. Off by default." },
  { key = "columnWidthEdit", cat = "Display", label = "Edit column widths",
    desc = "Click a column width in options to change it. Divider drags still work." },
  { key = "layoutButton", cat = "Display", label = "Layout button",
    desc = "Show a title-bar button that cycles one list, two columns, and three columns." },
  { key = "resizeReadout", cat = "Display", label = "Resize readout",
    desc = "Show the feed width and height while the resize grip is dragged." },
  { key = "profileShare", cat = "Display", label = "Profile import and export",
    desc = "Copy or paste a profile string. History and secret values are never included." },
}

local SLIDERS = {
  { key = "rows", label = "Rows", min = 5, max = 30, step = 1 },
  { key = "rowHeight", label = "Row height", min = 14, max = 28, step = 1 },
  { key = "width", label = "Width", min = 200, max = 780, step = 10 },
  { key = "scale", label = "Scale", min = 0.6, max = 1.6, step = 0.05 },
  { key = "alpha", label = "Background alpha", min = 0, max = 1, step = 0.05 },
  { key = "fontSize", label = "Font size", min = 9, max = 18, step = 1 },
  { key = "fadeTime", label = "Fade after (sec)", min = 3, max = 40, step = 1 },
  { key = "minDamage", label = "Min damage", min = 0, max = 500, step = 5 },
  { key = "minHeal", label = "Min heal", min = 0, max = 500, step = 5 },
  { key = "minPower", label = "Min power", min = 0, max = 200, step = 5 },
  { key = "mergeWindow", label = "Merge window", min = 0.4, max = 4, step = 0.1 },
  { key = "lowHealth", label = "Low health %", min = 10, max = 60, step = 1 },
  { key = "lowMana", label = "Low mana %", min = 5, max = 50, step = 1 },
  { key = "historyCap", label = "History lines", min = 50, max = 800, step = 10 },
  { key = "rowSpacing", label = "Row spacing", min = 0, max = 8, step = 1 },
  { key = "iconSize", label = "Icon size", min = 10, max = 28, step = 1 },
  { key = "periodRows", label = "Periodic rows", min = 3, max = 12, step = 1 },
  { key = "periodIcon", label = "Periodic icon size", min = 10, max = 28, step = 1 },
  { key = "procIconSize", label = "Proc icon size", min = 16, max = 48, step = 2 },
  { key = "periodOpacity", label = "Periodic opacity", min = 0.2, max = 1, step = 0.05 },
  { key = "deathSize", label = "Death window size", min = 0.7, max = 1.4, step = 0.05 },
  { key = "deathOpacity", label = "Death window opacity", min = 0.3, max = 1, step = 0.05 },
}

local win, rows, searchText = nil, {}, ""
local category = "All"

local ABBREV = { "short", "comma", "off" }
local SHORTEN = { "none", "truncate", "abbreviate" }
local OUTLINE = { "", "OUTLINE", "THICKOUTLINE" }
local OUTLINE_LABEL = { [""] = "none", OUTLINE = "outline", THICKOUTLINE = "thick" }
local function fontList()
  local list = {
    "Fonts\\FRIZQT__.TTF", "Fonts\\ARIALN.TTF", "Fonts\\MORPHEUS.TTF",
    "Fonts\\SKURRI.TTF", "Fonts\\2002.TTF",
  }
  local media = LibStub and LibStub("LibSharedMedia-3.0", true)
  if media and media.List then
    local ok, names = pcall(media.List, media, "font")
    if ok and type(names) == "table" then
      for i = 1, #names do
        local path = media.Fetch and media:Fetch("font", names[i], true)
        if path then list[#list + 1] = path end
      end
    end
  end
  return list
end
local ANCHORS = { "right", "left", "above", "below", "cursor" }
local PALETTE = {
  { 1, 0.28, 0.28 }, { 1, 0.92, 0.55 }, { 0.25, 1, 0.35 }, { 0.3, 0.6, 1 },
  { 1, 0.5, 0.1 }, { 0.7, 0.5, 1 }, { 1, 1, 1 },
}

local function colourLabel(map, key)
  local c = type(map) == "table" and (map[key] or map[tostring(key)])
  if type(c) ~= "table" then return "theme" end
  return string.format("%.2f %.2f %.2f", c[1] or 0, c[2] or 0, c[3] or 0)
end

local function cycleOverride(field, key)
  local p = ns.Profile()
  p[field] = p[field] or {}
  local cur = p[field][key] or p[field][tostring(key)]
  local nextColour = PALETTE[1]
  if type(cur) == "table" then
    for i, c in ipairs(PALETTE) do
      if math.abs((cur[1] or 0) - c[1]) < 0.01 and math.abs((cur[2] or 0) - c[2]) < 0.01 then
        nextColour = PALETTE[i + 1]
        break
      end
    end
  end
  if nextColour then
    p[field][key] = { nextColour[1], nextColour[2], nextColour[3] }
  else
    p[field][key] = nil
  end
  ns.Fire("ED_PROFILE")
end

local function cycle(list, current)
  for i, value in ipairs(list) do
    if value == current then return list[i + 1] or list[1] end
  end
  return list[1]
end

local function theme()
  local name = ns.Profile() and ns.Profile().theme or "graphite"
  return Logic.Theme(name), name
end

local function scrollRows(_, delta)
  local scroll = win and win.scroll
  if not scroll or not scroll.GetVerticalScroll then return end
  local cur = scroll:GetVerticalScroll() or 0
  local range = scroll.GetVerticalScrollRange and scroll:GetVerticalScrollRange() or 0
  local nextScroll = cur - (delta or 0) * 44
  if nextScroll < 0 then nextScroll = 0 end
  if range > 0 and nextScroll > range then nextScroll = range end
  scroll:SetVerticalScroll(nextScroll)
end

local function tip(frame, title, text)
  if not frame or not frame.SetScript then return end
  frame:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(title)
    if text and text ~= "" then GameTooltip:AddLine(text, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function()
    if GameTooltip then GameTooltip:Hide() end
  end)
end

local function applyTheme()
  if not win then return end
  local t = theme()
  win:SetBackdropColor(t.bg[1], t.bg[2], t.bg[3], t.bg[4])
  win:SetBackdropBorderColor(t.accent[1], t.accent[2], t.accent[3], 0.8)
  win.title:SetTextColor(t.accent[1], t.accent[2], t.accent[3])
  if win.preview then
    win.preview:SetBackdropColor(t.bg[1], t.bg[2], t.bg[3], 1)
    win.preview:SetBackdropBorderColor(t.accent[1], t.accent[2], t.accent[3], 0.9)
    win.preview.text:SetTextColor(t.text[1], t.text[2], t.text[3])
  end
end

local function setKey(key, value)
  ns.Profile()[key] = value
  ns.Fire("ED_PROFILE")
end

local function pill(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(36, 18)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.knob = b:CreateTexture(nil, "ARTWORK")
  b.knob:SetSize(14, 14)
  function b:SetOn(on)
    local t = theme()
    if on then
      self.bg:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], 0.95)
      self.knob:ClearAllPoints()
      self.knob:SetPoint("RIGHT", -2, 0)
      self.knob:SetColorTexture(1, 1, 1, 1)
    else
      self.bg:SetColorTexture(0.25, 0.25, 0.27, 1)
      self.knob:ClearAllPoints()
      self.knob:SetPoint("LEFT", 2, 0)
      self.knob:SetColorTexture(0.75, 0.75, 0.75, 1)
    end
    self.on = on
  end
  return b
end

local function matches(feat, q)
  if q == "" then return true end
  q = q:lower()
  return feat.label:lower():find(q, 1, true) or feat.desc:lower():find(q, 1, true)
    or feat.cat:lower():find(q, 1, true) or feat.key:lower():find(q, 1, true)
end

local function pinnedSet()
  local set = {}
  for _, key in ipairs(ns.Profile().pinned or {}) do set[key] = true end
  return set
end

local function paintCredits(row, header, y)
  header("Credits")
  for _, c in ipairs(ns.CREDITS) do
    local r = row()
    r.pill:Hide()
    r.pin:Hide()
    r.label:SetText(c.name .. "  —  " .. c.author)
    r.desc:SetText(c.note)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, y)
    y = y - 52
  end
  return y
end

local function feedStyle()
  local p = ns.Profile()
  return p and p.frameStyle and p.frameStyle.feed or {}
end

local function liveFeedScale()
  local p = ns.Profile() or {}
  return feedStyle().scale or p.scale or 1
end

local function liveFeedAlpha()
  local p = ns.Profile() or {}
  local alpha = feedStyle().alpha
  if alpha == nil then alpha = p.alpha end
  if alpha == nil then alpha = 0.5 end
  return alpha
end

local function syncFeedLook(key, value)
  local p = ns.Profile()
  if not p then return end
  p.frameStyle = p.frameStyle or {}
  p.frameStyle.feed = p.frameStyle.feed or {}
  if p.frameStyle.feed[key] ~= nil then p.frameStyle.feed[key] = value end
end

local rebuilding = false
local function rebuild()
  if not win or rebuilding then return end
  rebuilding = true
  win.shownLabels = {}
  local p = ns.Profile()
  local q = searchText or ""
  local pin = pinnedSet()
  local y = -4
  local child = win.child
  local used = 0

  local function row()
    used = used + 1
    local r = rows[used]
    if not r then
      r = CreateFrame("Frame", nil, child)
      r:SetSize(420, 52)
      r:EnableMouse(true)
      r:EnableMouseWheel(true)
      r:SetScript("OnMouseWheel", scrollRows)
      r.label = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      r.label:SetPoint("TOPLEFT", 8, -4)
      r.desc = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
      r.desc:SetPoint("TOPLEFT", 8, -18)
      r.desc:SetPoint("RIGHT", -90, 0)
      if r.desc.SetHeight then r.desc:SetHeight(24) end
      r.desc:SetJustifyH("LEFT")
      r.pill = pill(r)
      r.pill:SetPoint("RIGHT", -8, 0)
      r.pin = CreateFrame("Button", nil, r)
      r.pin:SetSize(18, 18)
      r.pin:SetPoint("RIGHT", r.pill, "LEFT", -6, 0)
      r.pin.text = r.pin:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      r.pin.text:SetPoint("CENTER")
      rows[used] = r
    end
    r:Show()
    r:EnableMouse(true)
    r:EnableMouseWheel(true)
    r:SetScript("OnMouseWheel", scrollRows)
    r:SetScript("OnMouseUp", nil)
    r:SetScript("OnEnter", function(self)
      local text = self.desc and self.desc.GetText and self.desc:GetText()
      if not GameTooltip or not text or text == "" then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(self.label and self.label:GetText() or "")
      GameTooltip:AddLine(text, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function()
      if GameTooltip then GameTooltip:Hide() end
    end)
    r.pill:Show()
    r.pin:Show()
    return r
  end

  local function header(text)
    used = used + 1
    local r = rows[used]
    if not r then
      r = CreateFrame("Frame", nil, child)
      r:SetSize(420, 22)
      r:EnableMouseWheel(true)
      r:SetScript("OnMouseWheel", scrollRows)
      r.label = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      r.label:SetPoint("LEFT", 4, 0)
      r.desc = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
      r.pill = pill(r)
      r.pill:Hide()
      r.pin = CreateFrame("Button", nil, r)
      r.pin:Hide()
      r.pin.text = r.pin:CreateFontString(nil, "OVERLAY")
      rows[used] = r
    end
    r:Show()
    r:EnableMouseWheel(true)
    r:SetScript("OnMouseWheel", scrollRows)
    r.pill:Hide()
    r.pin:Hide()
    r.desc:SetText("")
    r.label:SetText(text)
    local t = theme()
    r.label:SetTextColor(t.accent[1], t.accent[2], t.accent[3])
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, y)
    y = y - 22
  end

  local function addFeature(feat)
    local r = row()
    r.pill:Show()
    r.pin:Show()
    r.label:SetText(feat.label)
    r.desc:SetText(feat.desc)
    r.label:SetTextColor(1, 1, 1)
    if win.shownLabels then
      win.shownLabels[feat.label] = feat.label .. ": " .. ((p[feat.key] and true or false) and "on" or "off")
    end
    local blocked = feat.key == "procTracker" and ns.ProcTrackerAvailable and not ns.ProcTrackerAvailable()
    if blocked then
      r.label:SetTextColor(0.55, 0.55, 0.55)
      r.desc:SetText("This client has no aura container, so the proc tracker stays off.")
      r.pill:SetOn(false)
      r.pill:SetScript("OnClick", function() end)
    else
      r.pill:SetOn(p[feat.key] and true or false)
      r.pill:SetScript("OnClick", function()
        setKey(feat.key, not ns.Profile()[feat.key])
        rebuild()
      end)
    end
    r.pin.text:SetText(pin[feat.key] and "*" or "+")
    r.pill:EnableMouseWheel(true)
    r.pin:EnableMouseWheel(true)
    r.pill:SetScript("OnMouseWheel", scrollRows)
    r.pin:SetScript("OnMouseWheel", scrollRows)
    tip(r.pill, feat.label, (p[feat.key] and "On. " or "Off. ") .. "Click to turn this switch on or off.")
    tip(r.pin, feat.label, pin[feat.key] and "Pinned. Click to unpin this option." or "Click to pin this option.")
    r.pin:SetScript("OnClick", function()
      local list = ns.Profile().pinned or {}
      local found
      for i, key in ipairs(list) do if key == feat.key then found = i end end
      if found then table.remove(list, found) else list[#list + 1] = feat.key end
      ns.Profile().pinned = list
      rebuild()
    end)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, y)
    y = y - 52
  end

  if category == "Credits" then
    y = paintCredits(row, header, y)
  elseif category == "Display" then
    local paintExtras
    local function paintDisplay()
    header("Layout")
    do
      local r = row()
      r.pill:Hide()
      r.pin:Hide()
      local height = ns.frame and ns.frame.GetHeight and ns.frame:GetHeight() or 0
      r.label:SetText("Height: " .. tostring(math.floor((height or 0) + 0.5)))
      r.desc:SetText("Feed height follows Rows and the resize grip.")
      r:EnableMouse(true)
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 0, y)
      y = y - 52
      if win.shownLabels then win.shownLabels.Height = r.label:GetText() end
    end
    for _, s in ipairs(SLIDERS) do
      if q == "" or s.label:lower():find(q:lower(), 1, true) then
        local r = row()
        r.pill:Hide()
        r.pin:Hide()
        local value = p[s.key]
        if s.key == "width" and ns.FeedWidth then value = ns.FeedWidth() end
        if s.key == "scale" then value = liveFeedScale() end
        if s.key == "alpha" then value = liveFeedAlpha() end
        r.label:SetText(s.label .. ": " .. tostring(value))
        if win.shownLabels then win.shownLabels[s.label] = r.label:GetText() end
        r.desc:SetText("Click to raise, right-click to lower.")
        r:EnableMouse(true)
        if s.key == "width" then win.widthRow = r end
        r:SetScript("OnMouseUp", function(_, button)
          local cur = tonumber(ns.Profile()[s.key]) or s.min
          if s.key == "width" and ns.FeedWidth then cur = ns.FeedWidth() end
          if s.key == "scale" then cur = liveFeedScale() end
          if s.key == "alpha" then cur = liveFeedAlpha() end
          if button == "RightButton" then cur = cur - s.step else cur = cur + s.step end
          cur = Logic.Clamp(cur, s.min, s.max)
          if s.step >= 1 then cur = math.floor(cur + 0.5) end
          if s.key == "width" and ns.ChooseFeedWidth then
            ns.ChooseFeedWidth(cur)
          else
            if s.key == "scale" or s.key == "alpha" then syncFeedLook(s.key, cur) end
            setKey(s.key, cur)
          end
          rebuild()
        end)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, y)
        y = y - 52
      end
    end
    header("Display switches")
    for _, feat in ipairs(FEATURES) do
      if feat.cat == "Display" and matches(feat, q) then addFeature(feat) end
    end
    if q == "" or ("abbreviate numbers outline shorten blacklist layout scroll"):find(q:lower(), 1, true) then
      paintExtras()
    end
    end
    local function paintColumnWidths(cycleRow, profile)
      local order = profile.columnOrder or { "incoming", "outgoing", "events" }
      if (profile.feedLayout or "list") ~= "three" then order = { "incoming", "outgoing" } end
      local widths = Logic.NormalizeWidths(profile.columnWidths, order)
      local labels = { incoming = "Incoming column", outgoing = "Outgoing column", events = "Events column" }
      local function bump(key, button)
        if ns.Profile().columnWidthEdit == false then return end
        local nowOrder = ns.Profile().columnOrder or { "incoming", "outgoing", "events" }
        if (ns.Profile().feedLayout or "list") ~= "three" then nowOrder = { "incoming", "outgoing" } end
        local now = Logic.NormalizeWidths(ns.Profile().columnWidths, nowOrder)
        local delta = button == "RightButton" and -0.01 or 0.01
        ns.Profile().columnWidths = Logic.SetColumnShare(now, nowOrder, key, (now[key] or 0) + delta, 0.12)
        ns.Fire("ED_PROFILE")
      end
      for i = 1, #order do
        local key = order[i]
        local editable = profile.columnWidthEdit ~= false
        local desc = editable and "Click to raise this column by 1%. Right-click to lower it."
          or "Turn on Edit column widths to change this here. Divider drags still work."
        cycleRow(labels[key], desc, string.format("%.0f%%", (widths[key] or 0) * 100), function(button)
          bump(key, button)
        end)
      end
    end
    local function paintProfileShare(cycleRow, profile)
      if profile.profileShare == false then return end
      cycleRow("Include positions", "Click to include or leave out window positions in the export.",
        profile.sharePositions and "yes" or "no", function()
        ns.Profile().sharePositions = not ns.Profile().sharePositions
        ns.Fire("ED_PROFILE")
      end)
      cycleRow("Export profile", "Click to put a copyable profile string in the export box.", "export", function()
        local text = ns.ExportProfile and ns.ExportProfile()
        if win.exportBox and text then win.exportBox:SetText(text) end
      end)
      cycleRow("Import profile", "Click to import the string in the import box.", "import", function()
        local text = win.importBox and win.importBox:GetText() or ""
        if ns.ImportProfile then ns.ImportProfile(text) end
      end)
    end
    local function paintSoundRows(cycleRow, profile)
      local soundRows = {
        { "crit", "soundCritKit", "Crit sound" },
        { "kill", "soundKillKit", "Killing blow sound" },
        { "interrupt", "soundInterruptKit", "Interrupt sound" },
        { "proc", "soundProcKit", "Proc sound" },
        { "lowHealth", "soundLowHealthKit", "Low health sound" },
        { "combat", "soundCombatKit", "Combat sound" },
      }
      for _, item in ipairs(soundRows) do
        cycleRow(item[3], "Click to cycle a built-in sound and play it.", tostring(profile[item[2]] or 8959), function()
          if ns.CycleSound then ns.CycleSound(item[1]) end
        end)
      end
    end
    local function paintRouteRows(cycleRow, profile)
      local routeTypes = Logic.EVENT_TYPES
      for i = 1, #routeTypes do
        local kind = routeTypes[i]
        local current = (profile.eventColumn and profile.eventColumn[kind]) or Logic.DefaultColumn(kind)
        cycleRow(kind .. " column", "Click to send this event type to another column.", current, function()
          ns.Profile().eventColumn = ns.Profile().eventColumn or {}
          local now = ns.Profile().eventColumn[kind] or current
          ns.Profile().eventColumn[kind] = cycle({ "incoming", "outgoing", "events" }, now)
          ns.Fire("ED_PROFILE")
        end)
      end
    end
    local function paintProcRows(cycleRow)
      local procList = {}
      if ns.ROGUE_PROCS then for i = 1, #ns.ROGUE_PROCS do procList[#procList + 1] = ns.ROGUE_PROCS[i] end end
      if ns.WEAPON_PROCS then for i = 1, #ns.WEAPON_PROCS do procList[#procList + 1] = ns.WEAPON_PROCS[i] end end
      for _, proc in ipairs(procList) do
        local ticks = ns.Profile().procTicks or {}
        local on = ticks[proc.id] ~= false
        cycleRow(proc.name, "Click to show or hide this proc icon.", on and "shown" or "hidden", function()
          ns.Profile().procTicks = ns.Profile().procTicks or {}
          ns.Profile().procTicks[proc.id] = not on
          ns.Fire("ED_PROFILE")
        end)
      end
    end
    local function paintWindowLooks(cycleRow)
      local windows = {
        { "tracker", "Proc tracker" }, { "ccwarn", "CC warning" }, { "loc", "CC timers" },
        { "swing", "Swing timer" }, { "history", "History" },
      }
      for _, item in ipairs(windows) do
        local id, label = item[1], item[2]
        local style = ns.Profile().frameStyle and ns.Profile().frameStyle[id] or {}
        cycleRow(label .. " alpha", "Click to raise this window's alpha.", tostring(style.alpha or 1), function()
          ns.Profile().frameStyle = ns.Profile().frameStyle or {}
          ns.Profile().frameStyle[id] = ns.Profile().frameStyle[id] or {}
          local cur = tonumber(ns.Profile().frameStyle[id].alpha) or 1
          cur = cur - 0.1
          if cur < 0.3 then cur = 1 end
          ns.Profile().frameStyle[id].alpha = cur
          ns.Fire("ED_PROFILE")
        end)
        cycleRow(label .. " scale", "Click to raise this window's scale.", tostring(style.scale or 1), function()
          ns.Profile().frameStyle = ns.Profile().frameStyle or {}
          ns.Profile().frameStyle[id] = ns.Profile().frameStyle[id] or {}
          local cur = tonumber(ns.Profile().frameStyle[id].scale) or 1
          cur = cur + 0.1
          if cur > 1.6 then cur = 0.7 end
          ns.Profile().frameStyle[id].scale = cur
          ns.Fire("ED_PROFILE")
        end)
        cycleRow(label .. " theme", "Click to cycle this window's theme.", style.theme or "graphite", function()
          ns.Profile().frameStyle = ns.Profile().frameStyle or {}
          ns.Profile().frameStyle[id] = ns.Profile().frameStyle[id] or {}
          local cur = ns.Profile().frameStyle[id].theme or "graphite"
          ns.Profile().frameStyle[id].theme = cycle(Logic.THEME_ORDER, cur)
          ns.Fire("ED_PROFILE")
        end)
      end
    end
    local function paintLookRows(cycleRow, profile)
      paintRouteRows(cycleRow, profile)
      cycleRow("Title strip", "Click to cycle show, hover, or hide.", profile.titleStrip or "show", function()
        setKey("titleStrip", cycle({ "show", "hover", "hide" }, ns.Profile().titleStrip or "show"))
      end)
      paintWindowLooks(cycleRow)
    end
    paintExtras = function()
      header("Text")
      local function cycleRow(label, desc, shown, apply)
        local r = row()
        r.pill:Hide()
        r.pin:Hide()
        r.label:SetText(label .. ": " .. shown)
        if win.shownLabels then win.shownLabels[label] = r.label:GetText() end
        r.desc:SetText(desc)
        r:EnableMouse(true)
        r:SetScript("OnMouseUp", function(_, button)
          apply(button)
          rebuild()
        end)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, y)
        y = y - 52
      end
      cycleRow("Number style", "Click to cycle short, comma, or full numbers.", p.abbreviate or "short", function()
        setKey("abbreviate", cycle(ABBREV, ns.Profile().abbreviate or "short"))
      end)
      cycleRow("Font outline", "Click to cycle none, outline, or thick outline.", OUTLINE_LABEL[p.outline or ""] or "none", function()
        setKey("outline", cycle(OUTLINE, ns.Profile().outline or ""))
      end)
      cycleRow("Name shortening", "Click to cycle none, truncate, or initials.", p.nameShorten or "none", function()
        setKey("nameShorten", cycle(SHORTEN, ns.Profile().nameShorten or "none"))
      end)
      cycleRow("Feed font", "Click to cycle the fonts the game ships.", p.font or "Fonts\\FRIZQT__.TTF", function()
        setKey("font", cycle(fontList(), ns.Profile().font or fontList()[1]))
      end)
      cycleRow("Tooltip anchor", "Click to cycle right, left, above, below, or cursor.", p.tooltipAnchor or "right", function()
        setKey("tooltipAnchor", cycle(ANCHORS, ns.Profile().tooltipAnchor or "right"))
      end)
      local colourKeys = {
        { "incoming", "Incoming hits" }, { "miss", "Misses" }, { "heal", "Heals" },
        { "spell", "Incoming spells" }, { "power", "Power" }, { "buff", "Buffs" },
        { "debuff", "Debuffs" }, { "outgoing", "Outgoing hits" }, { "outspell", "Outgoing spells" },
        { "outheal", "Outgoing heals" }, { "death", "Death" }, { "misc", "Misc" },
        { "xp", "Experience" }, { "rep", "Reputation" }, { "honor", "Honor" }, { "skill", "Skill" },
      }
      local function pickColour(field, key)
        local pnow = ns.Profile()
        pnow[field] = pnow[field] or {}
        local cur = pnow[field][key] or { 1, 1, 1 }
        if ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow then
          ColorPickerFrame:SetupColorPickerAndShow({
            r = cur[1], g = cur[2], b = cur[3],
            swatchFunc = function()
              local r, g, b = ColorPickerFrame:GetColorRGB()
              ns.Profile()[field][key] = { r, g, b }
              ns.Fire("ED_PROFILE")
            end,
            cancelFunc = function() end,
          })
        else
          cycleOverride(field, key)
        end
      end
      for _, item in ipairs(colourKeys) do
        cycleRow(item[2]
          .. " colour", "Click to open the colour picker. Reset returns to the theme.", colourLabel(p.colorOverrides, item[1]), function()
          pickColour("colorOverrides", item[1])
        end)
      end
      for school, info in pairs(Logic.SCHOOL) do
        cycleRow(info.name .. " school colour", "Click to open the colour picker.", colourLabel(p.schoolOverrides, school), function()
          pickColour("schoolOverrides", school)
        end)
      end
      cycleRow("Reset colours", "Click to clear colour overrides and return to the theme.", "theme", function()
        ns.Profile().colorOverrides = {}
        ns.Profile().schoolOverrides = {}
        ns.Fire("ED_PROFILE")
      end)
      paintSoundRows(cycleRow, p)
      paintColumnWidths(cycleRow, p)
      paintProfileShare(cycleRow, p)
      cycleRow("Feed layout", "Click to cycle one list, two columns, or three columns.", p.feedLayout or "list", function()
        local nextLayout = cycle({ "list", "columns", "three" }, ns.Profile().feedLayout or "list")
        if ns.SetFeedLayout then ns.SetFeedLayout(nextLayout) else setKey("feedLayout", nextLayout) end
      end)
      cycleRow("Scroll mode", "Linked by time keeps columns together. Independent scrolls each column.", p.scrollMode or "linked",
        function()
        local nextMode = (ns.Profile().scrollMode == "independent") and "linked" or "independent"
        if ns.SetScrollMode then ns.SetScrollMode(nextMode) else setKey("scrollMode", nextMode) end
      end)
      cycleRow("Unlock all frames", "Click to unlock every movable window.", "unlock", function()
        if ns.UnlockAllFrames then ns.UnlockAllFrames() end
      end)
      cycleRow("Reset positions", "Click to restore default window positions.", "reset", function()
        if ns.ResetFramePositions then ns.ResetFramePositions() end
      end)
      cycleRow("Border style", "Click to cycle a 1px line or a soft edge.", p.borderStyle or "line", function()
        setKey("borderStyle", cycle({ "line", "soft" }, ns.Profile().borderStyle or "line"))
      end)
      cycleRow("Bar texture", "Click to cycle flat or shaded bars.", p.barTexture or "flat", function()
        setKey("barTexture", cycle({ "flat", "shaded" }, ns.Profile().barTexture or "flat"))
      end)
      local look = p.frameStyle and p.frameStyle.feed or {}
      cycleRow("Feed theme", "Click to cycle the feed theme.", look.theme or p.theme or "graphite", function()
        ns.Profile().frameStyle = ns.Profile().frameStyle or {}
        ns.Profile().frameStyle.feed = ns.Profile().frameStyle.feed or {}
        local cur = ns.Profile().frameStyle.feed.theme or ns.Profile().theme or "graphite"
        ns.Profile().frameStyle.feed.theme = cycle(Logic.THEME_ORDER, cur)
        ns.Fire("ED_PROFILE")
      end)
      cycleRow("Feed alpha", "Click to raise the feed background alpha.", tostring(look.alpha or p.alpha or 0.5), function()
        ns.Profile().frameStyle = ns.Profile().frameStyle or {}
        ns.Profile().frameStyle.feed = ns.Profile().frameStyle.feed or {}
        local cur = tonumber(ns.Profile().frameStyle.feed.alpha) or ns.Profile().alpha or 0.5
        cur = cur + 0.1
        if cur > 1 then cur = 0.2 end
        ns.Profile().frameStyle.feed.alpha = cur
        ns.Fire("ED_PROFILE")
      end)
      cycleRow("Feed scale", "Click to raise the feed scale.", tostring(look.scale or p.scale or 1), function()
        ns.Profile().frameStyle = ns.Profile().frameStyle or {}
        ns.Profile().frameStyle.feed = ns.Profile().frameStyle.feed or {}
        local cur = tonumber(ns.Profile().frameStyle.feed.scale) or ns.Profile().scale or 1
        cur = cur + 0.1
        if cur > 1.6 then cur = 0.7 end
        ns.Profile().frameStyle.feed.scale = cur
        ns.Fire("ED_PROFILE")
      end)
      paintLookRows(cycleRow, p)
      if ns.ProcTrackerAvailable and not ns.ProcTrackerAvailable() then
        cycleRow("Proc tracker", "This client has no aura container, so the proc tracker stays off.", "unavailable", function() end)
      end
      cycleRow("Show all procs", "Tick every class and weapon proc.", "all", function()
        ns.Profile().procTicks = {}
        ns.Fire("ED_PROFILE")
      end)
      paintProcRows(cycleRow)
      cycleRow("Add custom buff by id", "Adds Cold Blood, spell 14177. Other ids use the custom buff panel.", "add", function()
        if ns.AddCustomProc then ns.AddCustomProc(14177) end
      end)
      cycleRow("Add equipped trinket", "Adds the use spell of an equipped trinket.", "trinket", function()
        if ns.AddTrinketProc then ns.AddTrinketProc() end
      end)
      cycleRow("Add a buff on you", "Out of combat, adds the first buff currently on you.", "buff", function()
        if ns.AddCurrentBuffProc then ns.AddCurrentBuffProc() end
      end)
      cycleRow("Remove last custom buff", "Removes the last custom buff from the tracker.", "remove", function()
        local list = ns.Profile().customProcs or {}
        if ns.RemoveCustomProc and list[#list] then ns.RemoveCustomProc(list[#list]) end
      end)
      cycleRow("Others' hits on your target", "Click to cycle hidden or small grey.", p.othersHits or "hidden", function()
        setKey("othersHits", cycle({ "hidden", "grey" }, ns.Profile().othersHits or "hidden"))
      end)
      cycleRow("Crowd control look", "Click to cycle feed notice or boxed alert.", p.crowdLook or "feed", function()
        setKey("crowdLook", cycle({ "feed", "box" }, ns.Profile().crowdLook or "feed"))
      end)
    end
    paintDisplay()
  else
    if q == "" and category == "All" then
      header("Pinned")
      for _, feat in ipairs(FEATURES) do
        if pin[feat.key] then addFeature(feat) end
      end
    end
    local last
    for _, feat in ipairs(FEATURES) do
      local catOk = category == "All" or category == feat.cat
      if catOk and matches(feat, q) and not (q == "" and category == "All" and pin[feat.key]) then
        if feat.cat ~= last then header(feat.cat) last = feat.cat end
        addFeature(feat)
      end
    end
  end

  for i = used + 1, #rows do rows[i]:Hide() end
  child:SetHeight(math.max(100, -y + 8))
  if win.exportBox then
    local share = p.profileShare ~= false
    win.exportBox:SetShown(share)
    win.importBox:SetShown(share)
  end
  applyTheme()
  rebuilding = false
end

function ns.OptionsLabel(name)
  local opt = win
  return opt and opt.shownLabels and opt.shownLabels[name] or nil
end

function ns.RefreshOptions()
  if win and win:IsShown() then rebuild() end
end

local function ensure()
  if win then return win end
  win = CreateFrame("Frame", "EavesDropForeverOptions", UIParent, "BackdropTemplate")
  win:SetSize(560, 520)
  win:SetPoint("CENTER")
  win:SetFrameStrata("DIALOG")
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", win.StopMovingOrSizing)
  if ns.BindFrame then
    ns.BindFrame(win, { id = "options", locked = function() return false end })
  end
  win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
  win:Hide()

  win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  win.title:SetPoint("TOPLEFT", 14, -12)
  win.title:SetText("EavesDrop Forever")

  local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  close:SetSize(22, 22)
  close:SetPoint("TOPRIGHT", -4, -4)
  tip(close, "Close", "Close the options window.")

  local themeNames = Logic.THEME_ORDER
  local labels = {
    graphite = "Graphite", ember = "Ember", moonwell = "Moonwell",
    frost = "Frost", grove = "Grove", dusk = "Dusk", brass = "Brass",
  }
  win.themeButtons = {}
  for i, name in ipairs(themeNames) do
    local b = CreateFrame("Button", nil, win)
    b:SetSize(68, 18)
    local col = (i - 1) % 4
    local rowN = math.floor((i - 1) / 4)
    b:SetPoint("TOPLEFT", 14 + col * 72, -36 - rowN * 20)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER")
    b.text:SetText(labels[name])
    b.themeId = name
    b:SetScript("OnClick", function()
      syncFeedLook("theme", name)
      setKey("theme", name)
      rebuild()
    end)
    b:SetScript("OnEnter", function(self)
      if not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(labels[name])
      GameTooltip:AddLine("Use this theme for the feed and the options window.", 1, 1, 1, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
      if GameTooltip then GameTooltip:Hide() end
    end)
    win.themeButtons[i] = b
  end
  win.preview = CreateFrame("Frame", nil, win, "BackdropTemplate")
  win.preview:SetSize(200, 36)
  win.preview:SetPoint("TOPRIGHT", -28, -78)
  win.preview:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
  win.preview.text = win.preview:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  win.preview.text:SetPoint("LEFT", 8, 0)
  win.preview.text:SetText("Theme preview  -42")

  local search = CreateFrame("EditBox", nil, win, "InputBoxTemplate")
  search:SetSize(140, 20)
  search:SetPoint("TOPRIGHT", -28, -58)
  search:SetAutoFocus(false)
  search:SetScript("OnTextChanged", function(self)
    searchText = self:GetText() or ""
    rebuild()
  end)
  tip(search, "Search", "Filter options by name or description.")
  win.search = search

  local allOn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  allOn:SetSize(54, 18)
  allOn:SetPoint("RIGHT", search, "LEFT", -6, 0)
  allOn:SetText("All on")
  allOn:SetScript("OnClick", function()
    for _, feat in ipairs(FEATURES) do ns.Profile()[feat.key] = true end
    ns.Fire("ED_PROFILE")
    rebuild()
  end)
  tip(allOn, "All on", "Turn every feature switch on.")
  local allOff = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  allOff:SetSize(58, 18)
  allOff:SetPoint("RIGHT", allOn, "LEFT", -4, 0)
  allOff:SetText("All off")
  allOff:SetScript("OnClick", function()
    for _, feat in ipairs(FEATURES) do
      if feat.key ~= "locked" then ns.Profile()[feat.key] = false end
    end
    ns.Fire("ED_PROFILE")
    rebuild()
  end)
  tip(allOff, "All off", "Turn every feature switch off, except Lock frame.")

  local cats = { "All", "Combat", "Notices", "Death", "Fights", "Display", "Credits" }
  for i, name in ipairs(cats) do
    local b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
    b:SetSize(78, 20)
    b:SetPoint("TOPLEFT", 12, -96 - (i - 1) * 24)
    b:SetText(name)
    b:SetScript("OnClick", function()
      category = name
      rebuild()
    end)
    tip(b, name, "Show the " .. name .. " options.")
  end

  local scroll = CreateFrame("ScrollFrame", "EavesDropForeverOptionsScroll", win, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 100, -96)
  scroll:SetPoint("BOTTOMRIGHT", -28, 88)
  win.scroll = scroll
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(420, 400)
  scroll:SetScrollChild(child)
  win.child = child

  local reset = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  reset:SetSize(80, 20)
  reset:SetPoint("BOTTOMLEFT", 12, 10)
  reset:SetText("Reset")
  reset:SetScript("OnClick", function()
    ns.ResetProfile()
    rebuild()
  end)
  tip(reset, "Reset", "Restore this profile to the default settings.")

  local mode = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  mode:SetSize(150, 20)
  mode:SetPoint("LEFT", reset, "RIGHT", 8, 0)
  mode:SetScript("OnClick", function()
    local nextMode = ns.db.profileMode == "character" and "shared" or "character"
    ns.SetProfileMode(nextMode)
    rebuild()
  end)
  tip(mode, "Profile", "Switch between the shared profile and a profile for this character.")
  win.mode = mode

  local hint = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("BOTTOMRIGHT", -16, 14)
  hint:SetText("/ed")

  local blackLabel = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  blackLabel:SetPoint("BOTTOMLEFT", 280, 14)
  blackLabel:SetText("Blacklist")
  local black = CreateFrame("EditBox", nil, win, "InputBoxTemplate")
  black:SetSize(160, 20)
  black:SetPoint("LEFT", blackLabel, "RIGHT", 8, 0)
  black:SetAutoFocus(false)
  black:SetScript("OnEnterPressed", function(self)
    if ns.Profile().longBlacklist then return end
    ns.Profile().blacklistText = self:GetText() or ""
    ns.Fire("ED_PROFILE")
    self:ClearFocus()
  end)
  black:SetScript("OnEditFocusLost", function(self)
    ns.Profile().blacklistText = self:GetText() or ""
    ns.Fire("ED_PROFILE")
  end)
  tip(black, "Blacklist", "Hide matching spell names or ids from the feed.")
  win.black = black

  local exportBox = CreateFrame("EditBox", "EavesDropForeverExport", win, "InputBoxTemplate")
  exportBox:SetSize(220, 20)
  exportBox:SetPoint("BOTTOMLEFT", 12, 40)
  exportBox:SetAutoFocus(false)
  tip(exportBox, "Export profile", "Copy this profile string. It never includes history or secret values.")
  win.exportBox = exportBox

  local importBox = CreateFrame("EditBox", "EavesDropForeverImport", win, "InputBoxTemplate")
  importBox:SetSize(200, 20)
  importBox:SetPoint("LEFT", exportBox, "RIGHT", 8, 0)
  importBox:SetAutoFocus(false)
  importBox:SetScript("OnEnterPressed", function(self)
    ns.lastImport = self:GetText() or ""
    if ns.ImportProfile then ns.ImportProfile(ns.lastImport) end
    self:ClearFocus()
  end)
  tip(importBox, "Import profile", "Paste a profile string and press Enter. Bad or old strings are rejected.")
  win.importBox = importBox

  if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "EavesDropForeverOptions" end
  win:SetScript("OnShow", function()
    win.mode:SetText(ns.db.profileMode == "character" and "Profile: character" or "Profile: shared")
    if win.black then
      local tall = ns.Profile().longBlacklist
      win.black:SetMultiLine(tall and true or false)
      win.black:SetSize(tall and 200 or 160, tall and 48 or 20)
      win.black:SetText(ns.Profile().blacklistText or "")
    end
    rebuild()
  end)
  return win
end

function ns.OpenOptions()
  local f = ensure()
  f:Show()
  f.mode:SetText(ns.db.profileMode == "character" and "Profile: character" or "Profile: shared")
  if f.black then f.black:SetText(ns.Profile().blacklistText or "") end
  rebuild()
end

function ns.ToggleOptions()
  local f = ensure()
  if f:IsShown() then f:Hide() else ns.OpenOptions() end
end

-- Blizzard Settings / Interface Options: a small panel that opens the custom window.
local function registerBlizzard()
  local panel = CreateFrame("Frame")
  panel.name = "EavesDrop Forever"
  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("EavesDrop Forever")
  local body = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  body:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
  body:SetText("Open the EavesDrop options window.")
  local btn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  btn:SetSize(160, 22)
  btn:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -12)
  btn:SetText("Open options")
  btn:SetScript("OnClick", function() ns.OpenOptions() end)
  if Settings and Settings.RegisterCanvasLayoutCategory then
    local categoryObj = Settings.RegisterCanvasLayoutCategory(panel, "EavesDrop Forever")
    Settings.RegisterAddOnCategory(categoryObj)
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
  end
end

ns.Listen("ED_LOGIN", registerBlizzard)
ns.Listen("ED_PROFILE", function()
  ns.RefreshOptions()
end)
ns.FEATURES = FEATURES
