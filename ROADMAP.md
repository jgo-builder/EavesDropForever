# Roadmap

1.5.0 rebuilds the periodic panel and the death recap, and adds saved fights with a picker, review, and replay. 1.4.1 kept the 1.4.0 list and tightened the periodic panel and the death recap. The second list is written down and not built. Each item there says what Darren should check in game.

1.0 behaviour stays. `EavesDropForeverDB` stays compatible. A 1.3 file loads, and a 0.7 file still migrates.

## Ship now

These items are low risk. They do not assume a new Forever API. The offline harness can check them.

Already in 1.4.0:

- A shared launcher registry. The launcher name stays `EavesDropForever`. If another addon already published a compatible registry, that one is used. If none is present, the feed still has one minimap button.
- Periodic effect panel, behind Periodic effect panel. Off by default. Drag to move. Click a row to target when the client allows it. A row leaves when the time ends or that target dies.
- Live meter totals, behind Live meter totals. Off by default. Secret totals are drawn and not added or abbreviated. After combat a readable total can replace the drawn value.
- Richer death recap, behind the existing Death recap switch. Killer, killing spell, and the recap hits when the recap provides them. Death history is optional and off by default.

Already in 1.3.0:

- Spell names on rows, behind Spell names.
- Target names on outgoing hits, behind Target names. Off by default.
- Incoming magic school names, behind Incoming school.
- A Pet mark on pet hits, behind Pet mark.
- Count-only merge when a tick amount is secret, behind Count secret ticks. The amount is not added.
- Glancing and Crushing as words, behind Glancing and crushing words. Off by default.
- `/ed last` reprints the last fight summary, behind Last fight recall.
- A taller blacklist box, behind Long blacklist box.
- One minimap launcher. LibDBIcon names the button `LibDBIcon10_EavesDropForever`. `/ed minimap` hides or shows it. Hide and position are saved. If the libraries cannot start, the older button is used instead.

Already in 1.1.0 and 1.2.0: the lean row paint, the history ring, the learned matcher, and the earlier option keys.

## Needs in-game testing first

Do not treat these as bugs until the check below has been done.

### NaowhForever top bar and minimap buttons

How to test: with NaowhForever 3.0.0 enabled, open `/nf` > Interface > Top Bar and add EavesDrop Forever with a side's +. The icon should appear on the bar. Left-click should show or hide the feed. Right-click should open the menu. Then turn on Minimap Buttons and confirm there is one EavesDrop button, not two. `/ed minimap` should hide it from the flyout as well.

### OpenMap MiniMap button tray

How to test: with OpenMap_MiniMap 2.3.0 enabled, look around the minimap and in the addon button tray. EavesDrop Forever should appear once. Drag it, `/reload`, and confirm the spot is kept. Turn Arrange addon buttons off and on, and say whether the button stays clickable.

### Secret hit amounts

How to test: fight in the open world and in a dungeon. Every hit should still show a number. If Count secret ticks is on, repeated ticks of one spell should show a count and should not throw a Lua error.

### Secret combat-text names

How to test: gain and lose a buff from another player. Watch for a Lua error. Note whether the name and icon appear.

### Colour filter after logout

How to test: log out with log line colours on, log in, and fight. Then turn colours off, log out, and log in. Report any blocked-action error.

### Same-frame match

How to test: in a group, hit the same target as another player of the same school. Note whether someone else's hit appears on the right.

### PLAYER_SWING

How to test: auto-attack and confirm `PLAYER_SWING` fires for main hand, off hand, and ranged. Note whether the following `UNIT_COMBAT` arrives in the same frame.

### Damage meter after combat

How to test: after a fight, see whether the top-spell summary appears. If it is empty, wait a few seconds.

### Death recap fields

How to test: die once and open `/ed death`. Say whether the killing blow names a spell and an attacker.

### Cooldowns at death

How to test: die with a defensive ready, and die with it on cooldown. The recap should not call a hidden cooldown ready.

### Killing blows and nameplates

How to test: kill a mob with nameplates off and on. Say whether the last hit is missing.

### AbbreviateLargeNumbers on a secret amount

How to test: if health is secret, `/dump AbbreviateLargeNumbers(UnitHealth("player"))`. A later version can use a short secret amount only if that dump works.

### Nameplate numbers, pinned DoT rows, live DPS

How to test, before any of these is built: in a pull with two mobs, note whether hits on the second mob appear. Cast a DoT and see whether ticks are named.

### Taint and protected frames

How to test: open options, drag the frame, die, and release spirit. Watch for `ADDON_ACTION_BLOCKED`.

### Login with the current saved variables

How to test: install 1.4 over 1.3 without deleting `EavesDropForeverDB`. Rows, learned data, and the minimap button position should still be there.

### Launcher with no other registry

How to test: enable EavesDrop Forever with no other addon that publishes launchers. Confirm one minimap button. Left-click shows or hides the feed. `/ed minimap`, `/reload`, and confirm the hide is kept. Then enable a top bar or button tray and confirm the same launcher appears once.

### Periodic effect panel

How to test: turn Periodic effect panel on. Cast a DoT and confirm one row with the spell, target, and remaining time. Wait for the duration to end and confirm the row goes away. Cast again, kill the target without changing target, and confirm the row goes away. Click a row out of combat and confirm the target changes. Click a row in combat and watch for a blocked-action error. Turn the switch off and confirm the panel is gone. If a target name is hidden, watch for a Lua error.

### Live meter totals

How to test: leave Live meter totals off and fight. Confirm the meter is not needed for the feed. Turn the switch on, fight, and watch for a Lua error if totals are hidden. After combat, confirm a readable total appears. The usual end-of-fight summary should still print.

### Death recap killer and release

How to test: die with Death recap on. Confirm the recap opens, names the killer when the game provides one, lists the recap hits, and leaves the release dialog working. `/ed death` should open the last recap. If the killer name or a hit amount is hidden, watch for a Lua error. Die once with the recap missing or empty and confirm the recorded hits still show.
