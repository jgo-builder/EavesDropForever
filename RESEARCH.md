# Research for EavesDrop Forever

WoW Forever (Interface 16001) does not give addons the combat log the original EavesDrop used. This note records what the original addon did, what public forks added, how Forever addons get combat data now, and which features shipped.

## The 0.7 starting point

Darren's 0.7 build already works in game. It does not call `CombatLogGetCurrentEventInfo`.

- `UNIT_COMBAT` supplies the victim unit, action, flag, amount, and school. Amounts may be secret, so 0.7 draws them with `SetFormattedText` and never does arithmetic on them.
- `COMBAT_LOG_MESSAGE` is registered. The message text is ignored. The line colour is compared with a palette that 0.7 writes into `Blizzard_CombatLog_Filters` at logout, so a line can be classed as swing, shot, direct spell, tick, heal, HoT, shield, or kill.
- Outgoing hits wait up to 0.25 seconds for a matching coloured line when the filter has seen at least one line.
- `Matching.lua` named outgoing hits from recent player casts, spell descriptions, and remembered schools.
- `COMBAT_TEXT_UPDATE` plus `C_CombatText.GetCurrentEventInfo` supplied buffs, debuffs, fades, procs, power, reputation, and honor.
- `PLAYER_XP_UPDATE` and `UnitXP` supplied experience when the values were readable.
- `C_DamageMeter.GetCombatSessionSourceFromType` supplied the end-of-fight spell summary.
- Enemy `UNIT_SPELLCAST_SUCCEEDED` supplied an icon for incoming spell damage when the cast had just finished and was aimed at the player.
- Slash commands were `/edf`.

1.0 keeps that path. It does not register `COMBAT_LOG_EVENT_UNFILTERED` or `COMBAT_LOG_EVENT`.

## Forever API check

Read from Gethe `wow-ui-source`, branch `forever`, and from Forever addon notes:

- `CombatLogDocumentation.lua`: `COMBAT_LOG_EVENT` and `COMBAT_LOG_EVENT_UNFILTERED` are `HasRestrictions`. `C_CombatLog.IsCombatLogRestricted` exists. `SetFilteredEventsEnabled` is available.
- `CombatLogSecureDocumentation.lua`: `COMBAT_LOG_MESSAGE` carries a `|K`-wrapped message plus colour and order. The text is not a usable addon string. 0.7's colour trick matches this payload.
- `CombatTextDocumentation.lua`: `COMBAT_TEXT_UPDATE` carries `combatTextType`. `C_CombatText.GetCurrentEventInfo` is `SecretReturns`.
- `DamageMeterDocumentation.lua`: session reads are `SecretWhenInCombat`. Spell rows include `spellID`, `totalAmount`, and `amountPerSecond`. There is no per-hit list.
- `DeathRecapDocumentation.lua`: `C_DeathRecap.GetRecapEvents`, `HasRecapEvents`, `GetRecapMaxHealth`, and `GetRecapLink` exist. The generated `DeathRecapEventInfo` table has an empty field list in the documentation file, so field names used by other addons still need an in-game check.
- `SpellDocumentation.lua`: `C_Spell.GetSpellCooldown` is `SecretWhenCooldownsRestricted`.
- `UNIT_COMBAT` payload on Forever is `unitTarget`, `event`, `flagText`, `amount`, `schoolMask`. The event names the victim, not the attacker or the spell.
- Secret-value rule: addon code may store a secret and pass it to a widget that accepts one. Comparing, adding, or taking the length of a secret errors. `issecretvalue` is the guard. `UnitHealth` and `UnitPower` are often secret, including outside combat in some reports.

## How other Forever addons get combat data

- Haste's Super Tweaks, Death Recap: records `UNIT_COMBAT` on the player. Skips a hit when the action or amount is secret. Reads health only after `IsSecret`. Uses combat text for healer names and defensive fades. Treats a hidden cooldown as unknown rather than ready. Does not read the combat log.
- Haste's Super Tweaks, Better Scrolling Combat Text: `UNIT_COMBAT` on the player, pet, and target. Notices come from `COMBAT_TEXT_UPDATE`. The module notes that Forever hides combat-text details. Features unregister events when turned off.
- Recount Revived and Details-style Forever ports: read `C_DamageMeter`. They can show damage, healing, absorbs, deaths, interrupts, and dispels as meter totals. Recount's Forever notes say overhealing, healing taken, and DoT uptime are not available from the meter.
- NameplateSCT's Forever notes: the combat log is unavailable, so the addon uses `UNIT_COMBAT` and treats the amount as a value it may display and must not do maths on.
- Tarolg's Forever Combat Text: pairs a hit with the player's own casts, swings, and combat-log lines, because the client does not say which Frostbolt was yours. Its Combat Feed is a left/right history inspired by EavesDrop. The current CurseForge license is All Rights Reserved.
- GaruCombatText: describes the same Forever limit and credits Tarolg's MIT inference notes for timing windows.
- AKForeverCombatTimers: measured `UNIT_COMBAT` as readable in the open world and noted that the combat log is forbidden.
- ForeverPlusPlus API notes and the forever-addon-kit: `COMBAT_LOG_EVENT_UNFILTERED` does not fire for addons; `UNIT_COMBAT` and `C_DamageMeter` are the replacements.
- HonorLog: uses `C_DeathRecap` for death sources because the combat log is restricted, and retries because the recap can lag the death.

## Original EavesDrop

Grayhoof's EavesDrop, WoWInterface file 5332, last Grayhoof release 2.59 for Legion. Idea by Bant, with coding help from Andalia's SideCombatLog and CombatChat.

It showed incoming events on the left, outgoing on the right, and misc events in the middle. Spell icons, school colours, crits, heals, buffs and debuffs gained and faded, power, honor, reputation, skill, experience, kills, combat start and stop, timestamps, tooltips, high-hit tracking, a combat summary, mouse-wheel history, shift-click copy, filters, fade, and an options panel. Later versions used Ace3 profiles and LibSharedMedia fonts.

Options groups in the maintained source: Events, Colors, Frame, Misc. Event switches included combat, power, buffs, debuffs, fades, experience, honor, reputation, skills, pet, spell colours, overhealing, healer id, healing absorbs, and the combat summary. Misc included minimum heal, damage, and power, a spell blacklist, lock, hide tab, and buff-name shortening.

## GitHub EavesDrop repositories

Search for `eavesdrop` returns many unrelated projects. The WoW addon repositories found:

| Repository | What it adds |
| --- | --- |
| [spamwax/EavesDrop](https://github.com/spamwax/EavesDrop) | Current maintained Grayhoof addon for Classic, TBC, Wrath, and retail before Midnight. Blacklist, high hits, combat summary, profiles, `/ed`. README says it cannot work on Midnight because the combat-log building blocks were removed. |
| [domzae/EavesDrop](https://github.com/domzae/EavesDrop) | 8.0.1 fix of the 2.1/2.59 line. Power-gain type was a known gap. |
| [vbhayden/EavesDrop](https://github.com/vbhayden/EavesDrop) | Mirror of the Grayhoof 2.59 tree. |
| [ryantkerr/EavesDrop-Classic](https://github.com/ryantkerr/EavesDrop-Classic) | Classic 1.13.2 port of the domzae line. |
| [Broxxa/EavesDrop-Classic](https://github.com/Broxxa/EavesDrop-Classic) | Fork of the ryantkerr Classic port. No separate feature set. |
| [shoestare/EavesDropClassic](https://github.com/shoestare/EavesDropClassic) | Classic release packaging of the same port. `/eavesdrop` and the addon options panel. |
| [vbhayden/EavesdropClassic](https://github.com/vbhayden/EavesdropClassic) | Another Classic packaging of the same addon. |
| [laytya/EavesDrop](https://github.com/laytya/EavesDrop) | Vanilla port of the TBC-era addon. Library updates only. |
| [Linae-Kronos/EavesDrop](https://github.com/Linae-Kronos/EavesDrop) | Same Vanilla port lineage. |
| [ahakola/EavesDrop](https://github.com/ahakola/EavesDrop) | BfA update of 2.59, including energy gains and a stats-file global leak fix. |
| [mycourseqazsedc00-boop/EavesDrop](https://github.com/mycourseqazsedc00-boop/EavesDrop) | Fork of laytya's 1.12 combat log. No new Forever work. |
| [fxpw/EavesDrop_ru](https://github.com/fxpw/EavesDrop_ru) | Russian packaging listed by GitHub search. No separate feature notes reviewed beyond the listing. |
| [Raenore/Eavesdropper](https://github.com/Raenore/Eavesdropper) | Not the combat log. Roleplay chat history. Not used. |

None of these repositories is a Forever port. They all assume the old combat log.

## Other combat text and meters reviewed

- MikScrollingBattleText: separate scroll areas, per-event colours, school colours, partial resists and absorbs, overheal, merge, loot, power, honor, reputation, skill, XP, killing blows, low-health triggers.
- Parrot and Parrot 3: scroll areas, triggers, minimap button, profiles, hide full overheals.
- SCT and SCTD: simple floating damage, miss words, school colours, optional nameplate placement.
- xCT+: merge of spammy hits, filters, frames for crits, loot, and power, profiles, test mode.
- NameplateSCT: numbers on the nameplate that was hit, school colours, icons, filters, profiles. Forever build uses `UNIT_COMBAT`.
- Blizzard floating combat text: still the source of `COMBAT_TEXT_UPDATE` notices. This addon does not hide Blizzard's combat text, to avoid the taint problems other Forever SCT addons have reported around those CVars.
- Details! and Recount: fight totals and death information. On Forever they read the damage meter rather than the combat log.
- Haste's Super Tweaks promo and README: death recap layout, scrolling-text lanes, options with themes, search, pins, and pill toggles. Benchmark panel, loot toasts, and the cursor GCD ring were noted and not built. Super Tweaks is MPL-2.0 on GitHub; the CurseForge listing says All Rights Reserved. Ideas only, no code copied.

## What shipped

- The 0.7 Forever data path, including the colour filter and the outgoing wait.
- Classic EavesDrop layout: left, right, middle, icons, school colours, crits, heals, misses, buffs, debuffs, fades, power, XP, honor, reputation, skills, kills, combat markers, summary, wheel history, tooltips, fade.
- Original spell matcher using cast time, spell description, and line colour.
- Toggleable extras: merge when amounts are readable, high hits, interrupts, healer names when combat text still shows them, loot, money, low health and mana when readable, history search and copy, profiles, optional floating text.
- Death recap from the recorded incoming ring, with `C_DeathRecap` used when its fields are readable, and ready defensives only when cooldowns are readable.
- Custom options with themes, search, pins, and pill toggles, plus a Credits category.
- Slash commands `/ed`, `/eavesdrop`, and `/edf`.
- Migration of 0.7 saved variables.
- Offline Lua 5.1 tests.

## Deferred, and why

- Full combat-log lines, attacker names on every hit, spell ids on every hit, absorb/block/resist amounts, and overheal amounts. Those fields came from `CombatLogGetCurrentEventInfo`, which addons cannot use on Forever. `UNIT_COMBAT` can show a miss word such as Absorb or Resist, without the partial amount.
- Exact healer identity on every heal. `UNIT_COMBAT` does not name the healer. Combat text sometimes still shows a name, and that name is attached when it is readable.
- Damage-meter spell totals during the fight. Meter reads are secret in combat, so the summary waits until combat ends.
- Low health and mana warnings while those values are secret. The warning is skipped rather than guessed.
- Death-recap health bars in restricted content when `UnitHealth` is secret. The row still shows the hit; the percent is omitted.
- Replacing the Blizzard death dialog, Release button, or resurrection buttons. Those are protected. The recap is a separate window.
- Hiding or rewriting Blizzard combat text CVars. Other Forever addons have reported taint from that path.
- Nameplate-anchored numbers, a benchmark panel, loot toasts, and a cursor GCD ring. Useful, and outside this combat feed.
- Ace3 and LibSharedMedia. Not required. Fonts are the game's own font files.
- A multi-line blacklist editor. 1.1 adds a one-line box. Several spells can still be stored by separating them with a newline in the saved variable, and the parser already accepts that.
- Perfect outgoing attribution in a group. Without the combat log, a hit on the target can belong to someone else. The colour filter reduces that when combat-log lines are flowing. It does not prove every hit.

## In-game checks still needed

- Login with a real 0.7 `EavesDropForeverDB`.
- A fight in the open world, and a fight in a dungeon, watching for Lua errors and `ADDON_ACTION_BLOCKED`.
- Whether `COMBAT_LOG_MESSAGE` colours still match after the logout colour write and a reload.
- Whether secret damage amounts draw, and whether secret aura names draw.
- Whether `C_DeathRecap` fields are readable after `PLAYER_DEAD`.
- Whether cooldown reads for the defensive list are secret at the moment of death.
- Spell-name accuracy for the class Darren plays.
- Minimap drag, options clicks, and the history copy box.

## After 1.0

Read again on 2026-12-29, while 1.0 was installed for in-game testing.

- Warcraft Wiki, Patch 1.60.1 API changes, and wowhelm: since build 1.60.1.70755 on 2026-11-03, the `UNIT_COMBAT` amount is a secret value. 1.0 already drew a secret amount and refused maths on it. Live DPS, minimum filters, merge, and high hits therefore stay idle whenever the amount is secret.
- Tarolg, Forever Simple Scrolling Combat Text 0.53.0 on 2026-12-27, and the October Reddit posts: combat-text details are secret, `GetSpellTexture` errors on a secret name, the player's own combat-log line lands in the same frame as the hit, and `C_CombatLog.ApplyFilterSettings` from addon code is forbidden. 1.1 stops the icon lookup for a secret name. The 0.25 second colour wait is unchanged until the same-frame rule is checked in game.
- GaruCombatText, NameplateSCT, Forever Combat Text by Morpster, BattleText Forever, CombatScroll, Combat Scroll Text Forever, Reborn Combat Text, and WombatUI all describe the same Forever feed: `UNIT_COMBAT`, secret amounts drawn and not added, spell names guessed from the player's casts. Several count hits when they cannot add them. That count-only merge is listed in ROADMAP.md and is not in 1.1, because it would change what a secret tick looks like.
- Forever Meter, Metails, TomoDamageMeter, DeathHistory, Second Wind, and GearInsight read `C_DamageMeter` and `C_DeathRecap`. Meter numbers can be drawn in combat and compared only later. Death-recap field names are still not in the generated documentation.
- `PLAYER_SWING` is documented on Forever and has been measured firing for the player's swings. 1.1 does not use it yet.
- `AbbreviateLargeNumbers` is documented as accepting a secret number. 1.1 does not call it yet.
- Eternadex, reviewed 2026-12-12, still lists the original EavesDrop and MSBT as not working on Forever. GitHub search still finds no Forever port of Grayhoof's addon. The maintained EavesDrop pages still say Midnight removed the combat log.
- Wago, CurseForge, WoWInterface, Reddit, and the public pages above were searched. No public Discord log added a combat API beyond the 2026-09-16 note, quoted by Wowdee, that Forever shares Midnight's addon restrictions.

New sources are listed in CREDITS.md. What to ship, and what Darren should test, is in ROADMAP.md.

## After 1.2

Read again on 2026-12-29 for 1.3. Public pages, GitHub READMEs, and library licenses. No All Rights Reserved source was copied.

### Combat text and meters found this pass

- BattleText Forever (Severd8, MIT, updated 2026-12-28): school-tinted hits, spell names, merge counts, incoming school names, fight summary, `/btf last`.
- MikScrollingBattleText_Forever, MrGanksBattleText, Combat Text Forever, FallenCombatText, Forever Simple Scrolling Combat Text, and Combat Scroll Text Forever: public feature lists only. Several of those listings are All Rights Reserved.
- GaruCombatText (MIT): while amounts are secret, a row can count hits and show the last amount. After the fight the damage meter can replace the guess.
- CombatScroll (MIT): `UNIT_COMBAT` on player, pet, and target. Secret amounts are shown and not added.
- NameplateSCT and PlateSCT: nameplate numbers from `UNIT_COMBAT`.
- Wallop (MIT, 2026-12-26): separate places for damage, heals, and killing blows. Ideas only.
- Skada 2.11.2, Recount Revived 1.24.1, Details! Forever build, Forever Meter, TomoDamageMeter, Forever Combat Meter, Damage Meter Forever, LH TinyDPS, and Totals: all read `C_DamageMeter`. In combat, names and amounts can be drawn and not compared.
- Swing timers that use `PLAYER_SWING`: SimpleSwing, Swinger, Swingline, SuperSwingTimer, PlayerFrame Swing Timer.
- Death logs: BattleRecap, Auto Death Recap, Warlords Forever. `C_DeathRecap` field names are still thin in the generated docs.
- WoWInterface: Floating Combat Text Fix, Battle Aura, NiceDamage, Inked.

### Minimap and top bar

- NaowhForever 3.0 (upstream naowh-gaming/NaowhForever, and the jgo-builder fork): the Top Bar adds any LibDataBroker launcher the player picks. Minimap Buttons gathers LibDBIcon buttons by the library list, and also gathers other named buttons parented to the minimap. A LibDBIcon button is named `LibDBIcon10_<launcher>`.
- OpenMap - MiniMap 2.3.0 (SteplockedStudios, All Rights Reserved): public notes say addon buttons line up around the minimap and can be gathered into a tray. Late buttons are placed too. Source was not copied.
- LibStub is public domain. CallbackHandler-1.0 is BSD. LibDBIcon-1.0 is Ace3 Style BSD. LibDataBroker-1.1 is listed as All Rights Reserved, so that library source is not shipped. This addon registers a launcher named `EavesDropForever` through a small registry of its own, and uses a real LibDataBroker if another addon already loaded one.

### Shipped in 1.3 from this pass

Spell names, target names, incoming school names, pet marks, count-only merge for secret ticks, glancing and crushing words, `/ed last`, a taller blacklist box, and the minimap launcher. Each has its own toggle.

