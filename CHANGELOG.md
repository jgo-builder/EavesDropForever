# Changelog

## 1.8.0

- Options can edit each column width. Click raises it by 1%, right-click lowers it, and a divider drag updates the same numbers. Each column stays at least 12% and the shares still add up to 100%.
- A title-bar button cycles one list, two columns, and three columns. Its tooltip names the current layout.
- While the resize grip is dragged, the feed shows its width and height. The readout hides when the drag ends.
- Options can export the current profile as a copyable string and import a pasted string. A bad, damaged, or older string is rejected with a message. Positions are included only when that choice is on. History and secret values are never included.
- Edit column widths, the layout button, the resize readout, and profile import and export each have their own switch.
- The shipped credits match the public release wording. Repo-only research notes stay out of the addon zip.
- Profile import checks every setting before it changes anything. A bad type is rejected, and sizes stay inside the frame limits. The profile string is read without running code. Import waits until combat ends. Imported positions move the windows. Export leaves out secret values, and the minimap position unless positions are included. The Profile import and export switch blocks both actions.
- Periodic timer labels have space between them.
- Profile export keeps newlines, tabs, quotes, and backslashes. Import checks nested settings, including column order, before it changes anything.

## 1.7.1

- Options stays open and updates Width, Height, Rows, Scale, Background alpha, Lock frame, layout, and column widths when the feed changes from the resize grip, a layout switch, a slash command, or reset.
- Scale and Background alpha change the feed even after a per-feed scale or alpha was set. Each option row shows its description on hover.
- `/ed` help says that width, layout, and column widths are in options.
- The Width option can go up to the feed maximum of 780. A theme button changes the feed even after a per-feed theme was set. Farm stats window hides the farm window. Resize, column drag, and divider drag stop if combat starts.
- If combat starts during a grip resize, divider drag, or column drag, the feed returns to the size and order from before the drag. Width, height, Rows, the saved values, and Options agree afterward.
- Feature rows accept the mouse on a freshly opened Combat page, so their tooltips appear. Each switch and pin has its own tooltip, and the mouse wheel still scrolls the options list.
- The proc tracker and the other windows restore their pre-drag size if combat starts during a resize, and that interrupted size is not saved. Option rows reused from section headers keep a mouse-wheel handler.
- If combat starts while the feed is being moved, the feed returns to the position from before the drag, and releasing the mouse does not save the interrupted spot. A finished move still saves only the position.

## 1.7.0

- Frames can be dragged, resized from a bottom-right grip, and locked. Size and position are saved per profile. Locking hides the grip and stops dragging. Combat lockdown skips a move or resize that would taint.
- The feed can show one list, two columns, or three columns. Three columns are incoming, outgoing, and non-combat events. Columns can be reordered, dividers set the widths, and options can send each event type to another column.
- Scroll mode is Linked by time or Independent. Linked is the default. A title-strip control switches the mode. Each column shows how many newer rows are hidden when you scroll back.
- Frost, Grove, Dusk, and Brass join Graphite, Ember, and Moonwell. Options include a theme preview and per-frame display controls.
- `/ed debug` opens a copyable debug log. `/ed debug clear` empties it. The log is off until `/ed debug on`, and it never stores secret values.
- Saved settings from 1.5.1 and 1.6.0 still load.
- Returning to the one-list layout restores each row's cells. Column text stays inside its column. The locked title fits the title button. The low-health warning sits above the feed. Bar texture applies to every status bar, and the other windows have their own alpha, scale, and theme.
- Three-column mode uses a wider default feed so ability names stay readable. Overflow is shortened from the measured text width. The low-health warning stays clear of the column newer notes.
- A width chosen with the Width option or the resize grip stays in use, including widths below 280 px. The 480 px three-column size applies only when no width was chosen. Moving the feed saves its position and leaves that chosen width alone. The Width option shows the width the feed is using.

## 1.6.0

- Classic EavesDrop habits return: all-time records, rows that stay visible in combat, your own death line, kill lines that name the victim, a summary hover breakdown, power gains that name Energy or Rage, weapon-buff notices, scroll arrows, staggered fade, colour pickers, row hover, tooltip placement, a tab that can wait for hover, font choice, and Alt-click shortcuts.
- New optional tools, each off until you turn them on: a swing timer, proc alerts, fight breakdown extras with a LIVE / EXACT / FINAL badge, farm stats, rogue upkeep notices, sound cues, and a share line for a finished fight.
- `/ed records`, `/ed farm`, and `/ed share` open those tools. Saved settings from 1.5 still load.
- More optional feed tools, each off until you turn them on: hover a hit to see Blizzard's combat-log sentence, incoming crowd-control warnings, crowd control on you, a proc tracker, unsure-hit marks, partial resist notes, dispel and break notices, resisted crowd control, interrupt lockouts, hidden tracking buffs, and joined XP or money gains. The feed can also show a scrolled-back note, a title-strip choice, skill ranks, and short numbers for hidden amounts.
- Review fixes: real colour pickers, two-column scrolling, tracking-list hiding, live crowd-control and lockout countdowns, fight extras kept with each saved fight, farm rates for a dungeon run, and a Share button on the fight review.

## 1.5.1

- Fight review takes hits, crits, average, and maximum from the addon's own recorded lines. A meter row that only has a total no longer shows those figures as zero. A missing figure says unknown.
- The fight picker draws each fight as a bar, with kill, wipe, and ordinary colours, a selected mark, and a hover tooltip. The review window shows spell icons, school colours, share bars, and a wrapping header. Replay has play, pause, speed, a seek slider, live rate bars, and a damage graph.
- The periodic panel keeps a combat click from targeting the unit a row showed earlier, and lights that unit's nameplate when targeting is blocked. Sample rows use Rogue spells.
- The death recap draws a health strip, names the killer's class with a counter, and lists ready defensives by spell name.
- Periodic icons show a cooldown sweep. A recorded heal with no spell name uses the source, or Unknown heal.

## 1.5.0

- The periodic effect panel lists one row per unit, with each of your spells and the time left. Enemies stay above allies. A learned duration, a longer recast, readable aura times, death, and a missing mark all change the row. Clicking targets the unit out of combat. The panel stays off until you turn it on.
- The death recap waits for the game recap, lists hits from earliest to latest, and names the killing blow last. A missing recap still shows the hits this addon recorded. History keeps a full recap when that switch is on. The release dialog is left alone.
- Saved fights can be picked from a menu, reviewed by spell and target, and replayed with play, pause, speed, and seek. Live damage and healing rates update during replay. Saving, the menu, review, and replay each have their own switch and start off.
- `/ed segments`, `/ed review`, `/ed replay`, `/ed period`, and `/ed revenge` open those windows or commands.

## 1.4.1

- The periodic effect panel drops a row when that target dies, even if you did not change target. Remaining time still uses a learned duration when the tooltip duration was short. A secret target name is drawn and not compared.
- Clicking a periodic row targets that unit when the client allows it. The row buttons are created and configured out of combat, so a click in combat does not reconfigure them.
- The panel does not refresh on every combat hit. Turning the switch off hides the panel, unregisters its events, and stops its timer.
- The death recap lists the hits from the game's recap when those hits are provided, and still names the killer and the killing spell when the recap provides them. A missing recap still shows the hits this addon recorded. A secret killer, spell, or amount is drawn or skipped.
- Death history stays optional and off by default. `/ed death` still opens the last recap. The release dialog is left alone.

## 1.4.0

- The minimap launcher uses a small shared registry. If another addon already published a compatible registry, that one is used and is not replaced. The launcher name stays `EavesDropForever`. If the registry cannot start, the older minimap button is used.
- A periodic effect panel lists your own damage-over-time and heal-over-time effects, the target, and the remaining time. Off by default. Remaining time uses a learned duration when the tooltip duration was short. A secret target name is drawn and not compared.
- Live meter totals can show the damage meter's current fight totals. Off by default. A secret total is drawn and not added, compared, or abbreviated. After combat a readable total can replace it. The end-of-fight summary is unchanged.
- The death recap can name the killer and the killing spell when the game's recap provides them. A missing recap still shows the hits this addon recorded. A secret killer name is drawn or skipped. Death history is optional and off by default. `/ed death` still opens the last recap. The release dialog is left alone.

## 1.3.0

- Rows can show the spell name, the target name, the incoming school, and a Pet mark. Each of those has its own switch.
- When tick amounts are secret, matching ticks can merge by count. The amount is not added.
- Glancing and crushing hits can say the word instead of the short mark.
- `/ed last` reprints the last fight summary.
- The blacklist box can hold several lines.
- The minimap button is a LibDataBroker launcher. LibDBIcon places it, saves its position, and names it so button trays can find it. `/ed minimap` hides or shows it. If those libraries cannot start, the older button is used.

## 1.2.0

- Outgoing spell labels now learn each periodic spell's real tick rhythm from consecutive ticks on the same target, and use that rhythm when a tooltip interval is missing or wrong.
- Learned the typical non-crit tick size of each periodic spell, and used it with timing to tell apart two live effects of the same school.
- When a non-physical hit cannot be paired with a cast or a due tick, the feed labels it with the most recent spell of that same school.
- Direct hits still pair with a recent unused cast. Physical hits use a tight timing window; spell hits use a looser one. Each cast labels at most one direct hit.
- Spell role, school, duration, and tick interval are read from the spell description when that text is readable, then cached.
- School learning waits for several agreeing direct hits, so one odd hit does not flip a remembered school. The learned set stays capped.
- A tick that is far off every live effect's schedule is left unmatched by the tick picker. White swings and shots are never given a spell name.
- Secret values are skipped for compares, arithmetic, and learning. `/ed learned` and `/ed forget` still report and clear remembered data.
- Saved `learned` rows keep their schools. Older vote maps are accepted, and unreadable rows are dropped.

## 1.1.0

- Laid out combat rows only when the frame size changes, and skipped repeat font, colour, icon, and alpha writes.
- Stored history in a ring so a new line does not shift the whole list. Search, tooltips, and copy still see the newest line first.
- Stopped wrapping every secret-value check in `pcall`, and stopped building a second table for each death-recap hit.
- Capped remembered spell schools at 256 so `learned` cannot grow without bound.
- Skipped `GetSpellTexture` when an aura name is secret, and skipped a death-recap compare when a field is secret.
- Added options for the spell blacklist, number style, font outline, and name shortening. These keys were already saved.
- `/ed status` now prints the version and the history length.
- Kept 1.0 behaviour and `EavesDropForeverDB` compatibility, including 0.7 migration.

Offline harness, 2000 hits, before and after:

| Case | 1.0.0 | 1.1.0 |
| --- | --- | --- |
| Plain hits, time | 0.300 s | 0.105 s |
| Plain hits, widget calls | 898695 | 99191 |
| Plain hits, row reanchors | 60000 | 0 |
| Secret hits, time | 0.279 s | 0.085 s |
| Secret hits, garbage | 1203 KB | 520 KB |
| 200 redraws, time | 0.023 s | 0.005 s |
| SavedVariables estimate | 1118 bytes | 1118 bytes |

The harness is not the game client. It counts Lua work and stub widget calls.

## 1.0.0

- Rebuilt EavesDrop Forever on the 0.7 Forever data path: `UNIT_COMBAT`, combat-log line colour, combat text, and the damage meter.
- Migrates a 0.7 `EavesDropForeverDB` and keeps learned schools, frame position, and the combat-log colour backup.
- Added a skinned frame, tab, minimap button, right-click menu, and a custom options window with themes, search, pins, and pill toggles.
- Added per-feature switches. A feature that is off unregisters its events.
- Added filters, school colours, crit marks, miss words, tick merging when amounts are readable, high-hit marks, killing blows, interrupts, loot, money, skill ups, and low health or mana warnings when those values are readable.
- Added a combat summary with DPS and HPS when the fight's amounts were readable, plus damage-meter spell totals after the fight.
- Added a death recap window, history search and copy, shared or per-character profiles, and optional floating combat text.
- Named outgoing hits from recent casts, spell descriptions, and remembered schools.
- Added an offline Lua 5.1 test harness.

## 0.7

- Darren's working Forever build: incoming left, outgoing right, learned spell matching, combat-log colour filter, buffs, XP, combat markers, and a damage-meter summary.
