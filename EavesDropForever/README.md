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
- Periodic effect panel (off by default)

### Notices

- Combat markers, combat summary
- Live meter totals (off by default)
- Buffs gained, debuffs gained, buff fades, debuff fades
- Power gains, experience, reputation, honor, skill ups
- Loot and money (off by default)
- Low health and low mana, only when those values are readable

### Death

- Death recap
- Open recap on death
- Death history (off by default)

The recap shows a killing-blow sentence, damage in the last 2.5 seconds when amounts and max health are readable, time since the last heal, defensives that were ready when cooldowns are readable, and a timeline with relative time, icon, and a health percent when health was readable. When the game's recap provides hits, those hits are listed, and the killer and killing spell are named when the recap provides them. A secret recap field is drawn or skipped. If the recap is empty, the recorded hits still show. It does not replace the game's release dialog.

### Display

- Floating combat text (off by default)
- Fade old rows, fade idle frame, timestamps, row tooltips, time in tooltips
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

## Tests

```sh
lua5.1 tests/run.lua
lua5.1 tests/bench.lua
```

The harness checks formatting, filters, history, migration, spell matching, the launcher registry, the periodic panel, live meter totals, the death recap, saved fights, and a stubbed login. Periodic, death, review, and replay checks read the visible row text. Hits, crits, and maximum come from recorded lines, because the Forever meter does not provide those fields. It cannot prove in-game secret values, taint, or live combat timing.

## Credits

See [CREDITS.md](CREDITS.md). Grayhoof wrote the original EavesDrop. Darren wrote the Forever 0.7 build this version keeps. Thank you to every author listed there.

Licensing, originality, and contact notes are in [CREDITS.md](CREDITS.md#licensing-originality-and-contact).
