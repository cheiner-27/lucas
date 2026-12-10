# All 56 spell combinations (working list)

A code is 3 presses from 6 elements, with order ignored but amounts counted: 6 pure + 30 ratio pairs + 20 triples = 56.
This is a brainstorm tracker. [SPELLS.md](SPELLS.md) and `spells/spell_book.gd` still describe the live 21-spell game.

Abbreviations: F Fire, W Water, G Ground, A Air, L Light, D Dark.
Status: **live** (in the game now), **idea**, **open** (nothing yet).

## Pure (6/6 filled)

| # | Code | Spell | Type | Status |
| --- | --- | --- | --- | --- |
| 1 | FFF | Fireball | active attack | live |
| 2 | WWW | Tidal Wave | active attack | live |
| 3 | GGG | Quake | active attack | live |
| 4 | AAA | Updraft | active movement | live |
| 5 | LLL | Sunlance | active attack | live |
| 6 | DDD | Black Hole | active attack | live |

## Ratio pairs (0/30 decided)

Each live pair spell currently answers both codes. "Live, side?" means it still has to pick FFW or FWW (say), and the other side gets a new spell.

| # | Pair | Heavy first (AAB) | Heavy second (ABB) | Live pair spell to place |
| --- | --- | --- | --- | --- |
| 7, 8 | F + W | FFW: open | FWW: open | Steam Jet (active movement) |
| 9, 10 | F + G | FFG: open | FGG: open | Meteor Dive (active movement) |
| 11, 12 | F + A | FFA: open | FAA: open | Blast Jump (active movement) |
| 13, 14 | F + L | FFL: open | FLL: open | Radiant Aura (passive attack) |
| 15, 16 | F + D | FFD: open | FDD: open | Kindled Souls (passive attack) |
| 17, 18 | W + G | WWG: open | WGG: open | Quagmire (active attack) |
| 19, 20 | W + A | WWA: open | WAA: open | Slipstream (passive movement) |
| 21, 22 | W + L | WWL: open | WLL: open | Mirage (passive movement) |
| 23, 24 | W + D | WWD: open | WDD: open | Undertow (active attack) |
| 25, 26 | G + A | GGA: open | GAA: open | Stone Spring (active movement) |
| 27, 28 | G + L | GGL: open | GLL: open | Crystal Sentry (active attack) |
| 29, 30 | G + D | GGD: open | GDD: open | Burrow (active movement) |
| 31, 32 | A + L | AAL: open | ALL: open | Flash Step (active movement) |
| 33, 34 | A + D | AAD: open | ADD: open | Void Tether (active movement) |
| 35, 36 | L + D | LLD: open | LDD: open | Eclipse Step (active movement) |

## Triples (0/20 filled)

| # | Code | Spell | Type | Status |
| --- | --- | --- | --- | --- |
| 37 | F W G | | | open |
| 38 | F W A | | | open |
| 39 | F W L | | | open |
| 40 | F W D | | | open |
| 41 | F G A | | | open |
| 42 | F G L | | | open |
| 43 | F G D | | | open |
| 44 | F A L | | | open |
| 45 | F A D | | | open |
| 46 | F L D | | | open |
| 47 | W G A | | | open |
| 48 | W G L | | | open |
| 49 | W G D | | | open |
| 50 | W A L | | | open |
| 51 | W A D | | | open |
| 52 | W L D | | | open |
| 53 | G A L | | | open |
| 54 | G A D | | | open |
| 55 | G L D | | | open |
| 56 | A L D | | | open |

## Mechanics already claimed

Check new ideas against this list so two spells don't end up doing the same job.

| Mechanic | Taken by |
| --- | --- |
| Projectile that explodes | Fireball |
| Instant piercing beam | Sunlance |
| Blast around you (ground) | Quake |
| Slam down from the air | Quake (in air) |
| Wave / push enemies away | Tidal Wave |
| Pull enemies to a point | Black Hole (thrown orb), Undertow (placed zone) |
| Slow zone | Quagmire |
| Turret / summon | Crystal Sentry |
| Burn aura around you | Radiant Aura |
| On-kill effect | Kindled Souls |
| Straight up launch | Updraft |
| Launch where you look | Blast Jump (burst), Steam Jet (sustained thrust) |
| Launch from a built object | Stone Spring |
| Leap to a target spot | Meteor Dive |
| Dash through enemies | Flash Step |
| Teleport to aim point | Eclipse Step |
| Travel underground | Burrow |
| Grapple | Void Tether |
| Slide buff (passive) | Slipstream |
| Blink buff + decoy (passive) | Mirage |

## Kit check

Any 4-element kit reaches 4 pure + 12 ratio pairs + 4 triples = 20 spells. The balance promise (every kit gets enough active movement and active attacks) gets re-checked once the list is done.

## Open questions to settle along the way

- Should AAB and ABB feel related (same idea, different emphasis) or be unrelated spells?
- Should triples be stronger "ultimates" (longer cooldowns) or ordinary spells?
