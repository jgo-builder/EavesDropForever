-- Luacheck config for EavesDrop Forever.
-- Run from the repo root: luacheck EavesDropForever
std = "lua51"
max_line_length = 140
max_cyclomatic_complexity = 25
unused_args = true
allow_defined_top = true
codes = true
exclude_files = {
  "EavesDropForever/Libs/",
  "Libs/",
}

-- Addon saved variables and slash-command globals the client looks up by name.
globals = {
  "EavesDropForeverDB",
  "SLASH_EAVESDROP1",
  "SLASH_EAVESDROP2",
  "SLASH_EAVESDROP3",
  "SlashCmdList",
  "UISpecialFrames",
}

read_globals = {
  -- Frame and widget constructors
  "CreateFrame", "UIParent", "Minimap", "GameTooltip",
  "BackdropTemplate", "UIPanelButtonTemplate", "UIPanelCloseButton",
  "UIPanelScrollFrameTemplate", "InputBoxTemplate", "SecureActionButtonTemplate",
  "GameFontNormal", "GameFontNormalSmall", "GameFontNormalLarge",
  "GameFontHighlight", "GameFontHighlightSmall", "GameFontDisableSmall",
  "ColorPickerFrame", "GetActionInfo", "UnitCastingInfo",
  "GetInventoryItemID", "LoadAddOn",

  -- Events, time, and chat
  "GetTime", "date", "time",
  "print",
  "SendChatMessage", "ChatEdit_InsertLink",
  "IsShiftKeyDown", "IsControlKeyDown", "IsAltKeyDown",
  "GetCursorPosition", "PlaySound", "SOUNDKIT",
  "InCombatLockdown", "issecretvalue",

  -- Units
  "UnitAura", "UnitName", "UnitExists", "UnitGUID", "UnitClass", "UnitIsUnit",
  "UnitCanAttack", "UnitIsFriend", "UnitIsPlayer", "UnitIsDead",
  "UnitIsDeadOrGhost", "UnitAffectingCombat", "UnitHealth", "UnitHealthMax",
  "UnitPower", "UnitPowerMax", "UnitPowerType", "UnitXP", "UnitXPMax",
  "UnitLevel", "GetComboPoints",
  "TargetUnit",
  "GetRealmName", "GetMoney", "GetZoneText", "GetInstanceInfo",
  "IsInRaid", "IsInGroup", "IsInGuild",
  "GetWeaponEnchantInfo",
  "SetRaidTarget", "SetPortraitTexture",

  -- Spells, auras, combat text, meter, death recap
  "C_Spell", "C_SpellBook", "C_Item", "C_Timer", "C_CombatText",
  "C_CombatLog", "C_DamageMeter", "C_DeathRecap", "C_NamePlate",
  "C_UnitAuras", "C_ChatInfo", "C_AddOns",
  "C_ChallengeMode",
  "C_LossOfControl", "C_CurveUtil", "C_DurationUtil",
  "C_Minimap", "C_SkillInfo", "AbbreviateNumbers", "BreakUpLargeNumbers",
  "UnitHealthPercent", "UnitCastingInfo",
  "UnitIsCharmed", "UnitIsPossessed", "AuraContainer",
  "Enum",

  -- Combat log colouring (logout only; message text is never read)
  "Blizzard_CombatLog_Filters",

  -- Options and libraries that other addons may already have loaded
  "Settings", "InterfaceOptions_AddCategory",
  "LibStub",

  -- Shared media, when another addon provides it
  "LibSharedMedia",
  "RAID_CLASS_COLORS",
}
