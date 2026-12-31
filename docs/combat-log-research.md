# Classic combat-log detail on WoW Forever

Research for EavesDrop Forever 1.8.0. No new combat-log reader was added.

## What is not available

`COMBAT_LOG_EVENT_UNFILTERED` and `CombatLogGetCurrentEventInfo` are restricted. Registering the event is blocked for addons, and the event does not deliver a readable payload. `COMBAT_LOG_EVENT` is restricted the same way. This addon still does not register either event.

`COMBAT_LOG_MESSAGE` can fire, but the message text is wrapped and is not a usable addon string. The existing path uses the line colour only, after this addon writes the combat-log filter at logout.

## What is available

- `UNIT_COMBAT` reports the victim, the action, the flag, the amount, and the school. It does not name the attacker or the spell. Since later Forever builds the amount can be secret: it can be drawn, and it must not be added or compared.
- Player cast events and swing timing can be paired with a later hit on the current target. That names a spell by inference. It is wrong when several casts or another attacker land in the same window.
- `COMBAT_TEXT_UPDATE` and `C_CombatText.GetCurrentEventInfo` supply some notices. Several of those returns are secret.
- `C_DamageMeter` can supply fight totals and spell rows. Session reads are secret during combat and readable after the fight. The meter does not provide a per-hit list, so it cannot rebuild the classic scrolling combat log.
- Tooltip scraping does not recover a hidden combat-log line. A spell tooltip can describe a spell the addon already knows. It cannot say which hidden hit just landed.
- `C_DeathRecap` can name death sources after a death. It is not a live combat feed.

## Limits

Classic EavesDrop detail needs the attacker, the spell, the target, and the amount on each event. Forever gives the amount and school on `UNIT_COMBAT`, and gives spell totals only after combat through the meter. Live spell names stay inferred. Secret amounts cannot be summed into a live per-spell total.

## Plan

1. Keep the current path: `UNIT_COMBAT`, coloured `COMBAT_LOG_MESSAGE`, cast matching, and the post-fight meter. Effort already shipped.
2. After combat, copy readable `C_DamageMeter` spell totals onto the fight summary where the meter provides them. Do not treat those totals as a live hit list. Effort M.
3. Do not register restricted combat-log events, and do not scrape combat-log chat as a substitute. Effort none.
4. Recheck `C_DamageMeter` and `UNIT_COMBAT` secrecy after the next Forever build before changing the live feed. Effort S.
