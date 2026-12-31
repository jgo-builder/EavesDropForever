# Spell matcher design (EavesDrop Forever 1.2)

## Job

Forever tells the addon that the player hit something (`UNIT_COMBAT`: amount,
school, crit, sometimes secret) and that the player successfully cast a spell
(`UNIT_SPELLCAST_SUCCEEDED`). It does not name the spell on the hit. Combat-log
line colour, when the filter has been seen, can mark a hit as a direct spell,
a periodic tick, a heal, a HoT tick, a swing, or a shot. The matcher puts an
icon, a name, and a spell id on outgoing hits when it can make a sound guess.

## Runtime stores (fixed size, no per-frame work)

Work runs only when a cast succeeds or a hit is labelled.

| Store | Bound | Role |
| --- | --- | --- |
| Cast ledger | 16 slots, ring | Recent successful player casts. A direct hit may consume one slot. |
| Aura ledger | 12 slots | Periodic damage or heal spells still inside their duration. |
| Aura targets | 4 names per aura | Last tick time on that victim, used to measure rhythm. |
| Fact cache | 64 spells | Role, school, duration, and tick interval parsed from tooltip text. |
| School trail | 8 schools | Most recent spell used of each school, for fallback labels. |
| `learned` | 256 spells | Saved schools, tick rhythm, and typical tick size. |

When a ledger is full the oldest slot is reused. When `learned` is full,
`Logic.CapLearned` drops uncommitted rows first.

## Spell facts from tooltips

On first use of a spell id the matcher asks `C_Spell.GetSpellDescription`.
A secret or missing description yields empty facts; the spell can still be
matched by timing and later by a learned school.

Readable text is scanned for:

- Role: healing words versus damage words.
- School: Holy, Fire, Nature, Frost, Shadow, Arcane, Physical.
- Duration: phrases such as "over 15 sec" or "for 18 sec".
- Tick interval: phrases such as "every 3 sec".
- Periodic: an interval, "periodic", or damage/heal "over" a duration.

Facts are cached. A later readable description replaces an empty cache entry.

## Direct hits

A direct hit looks backward through unused casts inside a timing window:

- Physical school (`1`): 0.45 seconds. Melee abilities land quickly.
- Other schools, heals, and unknown school: 1.70 seconds. Spell travel and
  a short delay after the cast succeeded both fit here.

A cast is eligible when it has not already labelled a direct hit, its age is
inside the window, its role matches damage versus heal, and its school matches
when both sides know a school. Among eligible casts the matcher prefers a
known school match, then the smallest age. The chosen cast is marked used, so
one cast labels at most one direct hit.

After a confirmed pairing the hit's school is offered to the school learner.

If the line colour is missing, the matcher tries a direct pairing first, then
a tick pairing, then fallback.

## Periodic effects

Casting a spell whose facts say periodic opens or refreshes an aura slot:
spell id, role, school, start time, end time (`now + duration`, or 30 seconds
when duration is unknown), and the best interval known so far (learned rhythm,
else tooltip interval).

A tick or HoT line is offered to auras that match role and school (unknown
school on either side is allowed). For each aura the matcher predicts the next
tick from the last tick on this victim, or from the aura start if this victim
has not ticked yet. Both "ticks on apply" and "ticks after one interval" are
accepted as on-schedule for the first tick.

Slack around the predicted time is 28% of the interval, clamped to
0.30–0.70 seconds. If the rhythm is not learned yet and only one aura of that
school and role is active, slack widens to 1.15 seconds so a wrong tooltip
interval can still be observed and corrected.

If two auras are due, the matcher scores each one by timing error plus, when
the amount is a readable non-crit and a typical tick size is known, the
relative size error. The lower score wins.

If every matching aura is farther from its schedule than slack, the tick match
is rejected. Fallback may still name the hit.

A successful tick updates that victim's last-tick time and may teach rhythm
and size.

## Learning

### School

Only confirmed direct pairings vote. Secret schools are ignored.

Each spell keeps a tally per school. A school is committed once it has at
least 3 votes and strictly more votes than any other school. A single odd
hit cannot unseat a committed school: a new school must reach 4 votes and
lead the old school by at least 2. The committed school is what matching
uses when the tooltip did not name a school.

### Tick rhythm

After a tick is attributed, the gap from the previous tick of that spell on
the same victim is a candidate period when the gap is between 0.90 and
5.50 seconds. Shorter gaps look like stacked ticks; longer gaps look like a
missed tick or a new application. The last five accepted gaps are kept in
memory; their median is written to `learned[id].period` once two gaps exist.
A learned period overrides the tooltip interval on later predictions.

A secret victim name skips per-target rhythm learning.

### Tick size

A readable, non-crit tick amount updates an exponential average
(`0.65 * old + 0.35 * new`) stored as `learned[id].tick`. Crits and secret
amounts are ignored. Size is a tie-breaker for two live auras of the same
school, not a hard filter.

## Fallback

If a non-physical hit still has no spell, the matcher labels it with the most
recent spell the player used of that same school (or the most recent heal, for
a heal). A best guess is preferred to a blank icon. Physical hits do not use
this fallback.

## Swings and shots

`kind == "swing"` or `kind == "shot"` returns immediately. Those hits keep
the melee or bow icon Combat.lua already assigns. The matcher never writes a
spell onto them.

## Secret values

Every field that can be secret is checked with `issecretvalue` / `Logic.IsSecret`
before it is compared, used as a table key, or used in arithmetic: spell id,
amount, school, kind, crit, hit time, victim name, and tooltip text. Secret
amounts are still labelled by timing and school. They are not used to learn
tick size. Secret schools are treated as unknown.

## SavedVariables

`EavesDropForeverDB.learned` stays a map of spell id to a table.

- `school` — committed school bitmask, same meaning as 1.0 / 1.1.
- `tally` — vote counts. Older `votes` maps are read once and copied into
  `tally`.
- `period` — learned tick interval in seconds.
- `tick` — typical non-crit tick size.

On first matcher use the table is sanitised: non-table rows are dropped,
numeric schools are kept, and the 256 cap is applied. `/ed forget` clears the
map. `/ed learned` prints each remembered spell with school, rhythm, and tick
size when those values exist.

## Tuning constants

- Direct physical window: 0.45 s
- Direct spell / heal window: 1.70 s
- Cast ledger: 16
- Aura ledger: 12
- School commit: 3 agreeing votes
- School change: 4 votes and a lead of 2
- Period accept range: 0.90–5.50 s
- Tick slack: 28% of interval, 0.30–0.70 s
- Unlearned single-aura slack: 1.15 s
- Default aura lifetime without a duration: 30 s
