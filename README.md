# EavesDrop Forever 1.8.0

The classic EavesDrop, resurrected for Forever, with new features.

A combat feed for **WoW Forever** (Interface 16001). Incoming events sit on the left, outgoing events on the right, and notices sit in the middle. The look follows Grayhoof's classic EavesDrop. The data path follows Darren's working 0.7 build, because Forever does not give addons the old combat log.

Drop the `EavesDropForever` folder into `Interface/AddOns`. Saved variables stay in `EavesDropForeverDB`. A 0.7 file is migrated on login: rows, scale, alpha, buffs, XP, combat markers, summary, lock, the outgoing filter, log colours, position, learned schools, and the combat-log colour backup are kept.

## What it reads

Forever restricts `COMBAT_LOG_EVENT_UNFILTERED` and `CombatLogGetCurrentEventInfo`. This addon never registers them.

| Source | Used for |
| --- | --- |
| `UNIT_COMBAT` | Amount, school, crit or miss, and which unit was hit |
| `COMBAT_LOG_MESSAGE` | Line colour only, after this addon colours the log by event type. The message text is not read |
| `UNIT_SPELLCAST_SUCCEEDED` | Your casts, and enemy casts aimed at you |
| `COMBAT_TEXT_UPDATE` and `C_CombatText.GetCurrentEventInfo` | Buffs, debuffs, fades, power, reputation, honor. Values may be secret |
| `PLAYER_XP_UPDATE`, `CHAT_MSG_SKILL`, `CHAT_MSG_LOOT`, `PLAYER_MONEY` | Experience, skills, loot, money |
| `C_DamageMeter` | Spell totals after a fight, and live fight totals when that switch is on |
| `C_DeathRecap` | Extra death detail when the recap fields are readable |
| `PLAYER_DEAD` | Opens the death recap |

A secret amount is drawn with `SetFormattedText`. It is not compared, added, or abbreviated. Minimum-damage filters and tick merging apply only when the amount is readable.

Spell names on outgoing hits are inferred from your recent casts, the spell description, the combat-log line colour, and what the matcher has learned: school, tick rhythm, and typical tick size. A non-physical hit that cannot be paired still takes the most recent spell of that school. White swings and shots stay unlabelled. The guess can be wrong in a crowd.

## Slash commands

`/ed`, `/eavesdrop`, and `/edf` are the same command.

| Command | What it does |
| --- | --- |
| `/ed` | Open or close options |
| `/ed config` | Open or close options |
| `/ed show` | Show the frame |
| `/ed hide` | Hide the frame |
| `/ed toggle` | Show or hide the frame |
| `/ed lock` | Lock or unlock dragging |
| `/ed debug` | Open the debug log. `/ed debug on`, `/ed debug off`, and `/ed debug clear` control it |
| `/ed clear` | Clear history |
| `/ed test` | Add sample incoming and outgoing rows |
| `/ed death` | Open the last death recap |
| `/ed death test` | Build a sample death recap |
| `/ed history` | Open the search and copy window |
| `/ed status` | Say whether combat-log lines have been seen, and which profile mode is active |
| `/ed learned` | List remembered spells, schools, tick rhythm, and tick size |
| `/ed forget` | Forget remembered spell data |
| `/ed last` | Print the last fight summary |
| `/ed deaths` | Print recent deaths when death history is on |
| `/ed segments` | Open the fight picker |
| `/ed review` | Open the fight review window |
| `/ed replay` | Replay the selected saved fight |
| `/ed period move` | Show sample rows and move the periodic panel |
| `/ed revenge` | Target the last readable killer when the client allows it |
| `/ed records` | Open the all-time records window |
| `/ed farm` | Open farm stats. `/ed farm reset` clears the session |
| `/ed share [party\|guild\|say\|raid]` | Post a short fight summary after combat, and open a copy box |
| `/ed minimap` | Hide or show the minimap button |
| `/ed reset` | Reset the active profile |
| `/ed rows N` | Visible rows, 5 to 30 |
| `/ed scale N` | Frame scale, 0.5 to 2 |
| `/ed alpha N` | Background alpha, 0 to 1 |

## Mouse

- Drag the tab or the frame to move it, unless it is locked.
- Drag the bottom-right grip to resize a window. Locking hides the grip.
- The title strip has a lock button and a scroll-mode button. Linked by time is the default.
- Right-click the tab for options. Left-click the tab for the menu.
- Mouse wheel scrolls history. Shift-wheel jumps to the top or bottom. Ctrl-wheel jumps to the previous or next combat marker.
- Shift-click a row to put that line in the chat box.
- Minimap button: left-click shows or hides the feed, right-click opens the menu, drag to move.
- Top bars and button trays can find the launcher named `EavesDropForever`.
- Periodic panel: drag to move. Click a row to target that unit when the client allows it. A row leaves when its time ends or that target dies.

## Options

The options window has Graphite, Ember, Moonwell, Frost, Grove, Dusk, and Brass themes, a theme preview, a search box, All on, All off, and a pin on each feature. The feed layout can be one list, two columns, or three columns. Categories are All, Combat, Notices, Death, Display, and Credits. The same window opens from the game's addon settings list.

Every switch below is stored in the active profile. A feature that is off does not keep its events registered.

### Combat

- Incoming hits, outgoing hits, heals, misses, crit emphasis, pet hits
- My-actions filter, log line colours, school colours, spell icons
- Merge ticks, count secret ticks, high hits, killing blows, interrupts, healer names
- Spell names, target names, incoming school, pet mark, glancing and crushing words
- Periodic effect panel (off by default), with separate switches for enemies, allies, the player, health, time left, and missing marks
- All-time records, kill victim names, swing timer (off by default), proc alerts (off by default)
- Hover a hit to see who, incoming crowd-control warnings, crowd control on you, proc tracker, unsure-hit marks, partial resist notes, dispel and break notices, crowd-control resists, and interrupt lockout (all off by default)

### Fights

- Save fights, fight menu, review window, replay window (all off by default)
- Fight breakdown extras and share fight summary (off by default)
- Battleground as one fight, keep the best wipe, hold the view after a boss
- Combined-total clears and mix switches

### Notices

- Combat markers, combat summary
- Live meter totals (off by default)
- Buffs gained, debuffs gained, buff fades, debuff fades
- Power gains, experience, reputation, honor, skill ups
- Loot and money (off by default)
- Low health and low mana, only when those values are readable
- Power type names, weapon buff notices, summary hover breakdown
- Farm stats and rogue upkeep notices (off by default)
- Hide tracking buffs, join close XP and money gains (off by default)
- Skill ups can show the new rank and maximum

### Death

- Death recap
- Open recap on death
- Own death row
- Death history (off by default)

The recap shows a killing-blow sentence, damage in the last 2.5 seconds when amounts and max health are readable, time since the last heal, defensives that were ready when cooldowns are readable, and a timeline with relative time, icon, and a health percent when health was readable. When the game's recap provides hits, those hits are listed, and the killer and killing spell are named when the recap provides them. A secret recap field is drawn or skipped. If the recap is empty, the recorded hits still show. It does not replace the game's release dialog.

### Display

- Floating combat text (off by default)
- Fade old rows, fade idle frame, timestamps, row tooltips, time in tooltips
- Keep rows visible in combat, staggered fade, scroll buttons, hover highlight
- Tooltip anchor, font choice, colour pickers, tab hover, history icon, Alt-click shortcuts
- Sound cues (off by default)
- Feed layout, title strip, scrolled-back note, secret number style, and a low-health warning that can follow a health curve
- Flip sides, lock frame, hide tab, minimap button, click through when locked
- Rows, row height, width, scale, background alpha, font size, fade time
- Minimum damage, minimum heal, minimum power
- Merge window, low health percent, low mana percent, history lines

Number abbreviation defaults to short form (`1.24k`) when the amount is readable. The Display page can switch that to comma form or full numbers, and can set the font outline and name shortening. Profiles are shared by default. The options window can switch to a per-character profile. Reset restores the active profile.

The blacklist box is on the options window. Type one spell name or id and press Enter. That replaces the saved blacklist. These forms are all understood:

```
Judgment
20271
Judgment -- 20271
```

The box is one line. Several spells can be stored by putting a newline between them in `blacklistText` in the saved variables. The parser already accepts that.

A secret amount is still drawn in full. Short numbers apply only when the amount is readable.

## Performance

1.1 lays out the rows when the frame size changes. A new hit updates the text that changed. History is a ring, so the saved file does not store the combat lines. `lua5.1 tests/bench.lua` prints the offline counts.

## Roadmap

[ROADMAP.md](ROADMAP.md) lists what shipped in 1.1 and what still needs an in-game check.

## Defaults kept from 0.7

The frame starts near the centre, 12 rows, scale 1, background alpha 0.5. Buffs, XP, combat markers, the summary, the outgoing filter, and log line colours start on. Loot, money, floating text, the periodic panel, live meter totals, and death history start off.

## Screenshots

These pictures are preview renders from the addon's own frame layout, sizes, fonts, colours, and theme values. They are not in-game screenshots. Each image is labelled in the corner: Preview render, not an in-game screenshot.

Rebuild them with `sh tools/preview/run.sh`. That tool stays outside the addon zip.

![Combat feed, Graphite](docs/screenshots/feed-graphite.png)
Combat feed in the Graphite theme.

![Combat feed, Ember](docs/screenshots/feed-ember.png)
Combat feed in the Ember theme.

![Combat feed, Moonwell](docs/screenshots/feed-moonwell.png)
Combat feed in the Moonwell theme.

![Combat feed, Frost](docs/screenshots/feed-frost.png)
Combat feed in the Frost theme.

![Combat feed, Grove](docs/screenshots/feed-grove.png)
Combat feed in the Grove theme.

![Combat feed, Dusk](docs/screenshots/feed-dusk.png)
Combat feed in the Dusk theme.

![Combat feed, Brass](docs/screenshots/feed-brass.png)
Combat feed in the Brass theme.

![Options](docs/screenshots/options.png)
The custom options window.

![Fight picker](docs/screenshots/segments.png)
The fight picker, with bars, duration, and kill or wipe colours.

![Fight review](docs/screenshots/review.png)
A saved fight in review, with spell icons, share bars, and a spell opened to its targets.

![Fight replay](docs/screenshots/replay.png)
Replay in mid-play, with live damage and healing rates, a seek slider, and a damage graph.

![Periodic effects](docs/screenshots/period.png)
The periodic effect panel, one row per unit.

![Death recap](docs/screenshots/death.png)
The death recap, with a health strip, the killer's class, and the killing blow last.

![Records](docs/screenshots/records.png)
All-time records for readable Rogue hits.

![Swing timer](docs/screenshots/swing.png)
The swing timer strip, with main-hand and off-hand bars.

![Farm stats](docs/screenshots/farm.png)
Session farm stats, with a reset button.

![Share fight](docs/screenshots/share.png)
The copy box for a fight summary.

![Incoming crowd control](docs/screenshots/ccwarn.png)
A crowd-control cast warning, with the caster name and a filling bar.

![Two-column feed](docs/screenshots/columns.png)
The feed in two columns, with incoming hits on the left and outgoing hits on the right.

![Three-column feed, linked](docs/screenshots/three-linked.png)
Three columns linked by time, with incoming hits, outgoing hits, and events.

![Three-column feed, independent](docs/screenshots/three-independent.png)
Three columns scrolling on their own, with incoming hits, outgoing hits, and events.

![Low health while scrolled](docs/screenshots/lowhealth.png)
The low-health warning above a scrolled column and its newer note.

![Resize grip](docs/screenshots/grip.png)
The feed with the resize grip visible.

![Unlocked title strip](docs/screenshots/unlocked.png)
The unlocked title strip, with the lock and scroll-mode buttons.

![Locked title strip](docs/screenshots/locked.png)
The locked title strip, with the lock button and no resize grip.

![Crowd control timers](docs/screenshots/cctimer.png)
Crowd control on you, with the remaining time and a filling bar.

![Live resize readout](docs/screenshots/readout.png)
The feed width and height while the resize grip is dragged.

![Title-bar layout button](docs/screenshots/layout.png)
The title-bar button that cycles one list, two columns, and three columns.

![Column width controls](docs/screenshots/colwidth.png)
Options controls for each column width.

![Profile export and import](docs/screenshots/profile.png)
The profile export box and the import box.

## Tests

```sh
lua5.1 tests/run.lua
lua5.1 tests/bench.lua
luacheck EavesDropForever
```

The harness checks formatting, filters, history, migration, spell matching, the launcher registry, the periodic panel, live meter totals, the death recap, saved fights, classic feed polish, the 1.6 features, and a stubbed login. Periodic, death, review, and replay checks read the visible row text. Hits, crits, and maximum come from recorded lines, because the Forever meter does not provide those fields. It cannot prove in-game secret values, taint, or live combat timing.

Contributors should run `luacheck EavesDropForever` before sending a change. The test runner also runs luacheck and fails on any warning. `.luacheckrc` lists the WoW and Forever API globals and the addon's intended globals. `Libs/` is excluded.

## Credits

See [CREDITS.md](CREDITS.md). Grayhoof wrote the original EavesDrop. Darren wrote the Forever 0.7 build this version keeps. Thank you to every author listed there.

Licensing, originality, and contact notes are in [CREDITS.md](CREDITS.md#licensing-originality-and-contact).
