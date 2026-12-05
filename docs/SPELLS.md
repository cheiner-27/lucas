# Spell crafting

**Status:** all 21 spells work, so any kit has something to experiment with. Try the attacks on the enemies in the swarm sandbox ([SWARM.md](SWARM.md)). The list itself is still a proposal: names, numbers and rules are open (see the decisions below). The three ways of typing a code are all playable.

## How crafting works

- **Six elements:** Fire, Water, Ground, Air, Light, Dark.
- **Kit:** at the start of a run you pick 4 of them. The order you pick them in sets their keys: 1, 2, 3, 4 for the number code, and up, right, down, left for the radial and the arrow keys.
- **Code:** one to three presses, each adding an element from your kit. **Left click confirms**, casting whatever the code makes at that moment, so a pair spell needs only its two elements.
- **The spell stays in hand.** After a cast, a left click with no code typed casts the same spell again. Typing a new code and clicking swaps it.
- **Cooldowns.** Each spell has its own cooldown, shown as a sweep around the crosshair ring and as "READY IN 0.4 s". A click during it is refused. Switching a passive on has a 0.5 s cooldown.
- **What a code makes** depends only on which elements are in it:
  - One element (pressed once or more) makes that element's **pure spell**. Fire is Fireball.
  - Two different elements, in any order or amount, make their **pair spell**. Fire, Air and Air, Fire are both Blast Jump.
  - Three different elements make nothing yet, and fizzle when clicked (see the decisions below).
- A fourth press starts a new code.
- **Active** spells fire on the click. **Passive** spells stay on: you have one passive slot, and casting another passive replaces it.
- **Aimed** spells (Void Tether, Eclipse Step, Meteor Dive, Quagmire and Undertow) need something in range under the crosshair. With nothing in range the click is refused and the code is kept, so you can aim and click again. Burrow and Stone Spring need ground (see below) and are refused the same way.

So any kit can make 10 spells: 4 pure spells and 6 pair spells.

## The spells

Numbers are the defaults in `spells/spell_settings.gd`; every one is on the Spells tuning page. For scale: blink is 9 m, a jump is 1.4 m, sprint is 12 m/s, and basic enemies have 30 health.

### Pure spells (one element)

| Code | Spell | Type | What it does |
| --- | --- | --- | --- |
| Fire | **Fireball** | Active, attack | A bolt flies at 38 m/s to whatever is under the crosshair and explodes on the first wall or enemy: 45 damage in a 4 m blast (half at the edge), knocking enemies back. 0.6 s cooldown. The everyday attack: the middle of the blast kills. |
| Water | **Tidal Wave** | Active, attack | A 6 m wide wave rolls 20 m forward at 16 m/s. Enemies it meets are picked up and carried along with it, taking 30 damage a second. It breaks on walls. 2.5 s cooldown. Push a crowd away, or into a line for Sunlance. |
| Ground | **Quake** | Active, attack | On the ground: 50 damage in an 8 m blast around you, throwing enemies back and up. In the air you slam down at 32 m/s first, and the blast grows with how hard you land (+0.12 m per m/s). 3 s cooldown. |
| Air | **Updraft** | Active, movement | Wind throws you 9 m straight up, from the ground or in mid-air. You keep your horizontal speed. 2 s cooldown. |
| Light | **Sunlance** | Active, attack | An instant beam along the crosshair, out to 40 m or the first wall: 70 damage to every enemy within 1 m of the line. 1.2 s cooldown. |
| Dark | **Black Hole** | Active, attack | An orb drifts forward at 9 m/s, stopping at walls, and drags every enemy within 9 m toward it for 3 s, hurting the ones close in. Then it implodes: 90 damage in 5 m. 6 s cooldown. |

### Pair spells (two elements, any order)

| Code | Spell | Type | What it does |
| --- | --- | --- | --- |
| Fire + Water | **Steam Jet** | Active, movement | 1.2 s of thrust toward where you look, up to 16 m/s and no more than a little downward, with gravity held off; it lifts you off the ground. The exhaust under and behind you scalds enemies within 2.5 m for 45 a second. 3 s cooldown. |
| Fire + Ground | **Meteor Dive** | Active, movement | Aim at a spot up to 30 m away and you leap there on an arc (24 m/s across, at least 0.45 s, so short dives still arc up), then explode on landing: 60 damage in 5 m with knockback. While you aim, a ring shows the blast. The dive is committed: no steering, mantles or wall runs on the way. 4 s cooldown. |
| Fire + Air | **Blast Jump** | Active, movement | An explosion at your feet throws you where you look at 20 m/s (or faster, if you were already going faster that way), always at least 6 m/s upward. Enemies where you stood take 35 in a 4 m blast. 2.5 s cooldown. Look up for a rocket jump, level for a long dash. |
| Fire + Light | **Radiant Aura** | Passive, attack | Enemies near you burn for 15 a second. The aura grows with your speed: 3 m standing still, 7 m at 20 m/s. A ring on the ground shows its size. |
| Fire + Dark | **Kindled Souls** | Passive, attack | Every enemy you kill explodes 0.12 s later: 30 damage in 3 m, half at the edge. Kills from those explosions explode too, so wounded crowds burn in chains. |
| Water + Ground | **Quagmire** | Active, attack | Aim at the ground up to 30 m away: a 7 m mud pool for 6 s. Enemies in it move 60% slower. While you aim, a ring shows the pool. 5 s cooldown. |
| Water + Air | **Slipstream** | Passive, movement | Slides lose no speed on flat ground (slopes still pull), and the slide boost has no cooldown, so crouch again to top a slide up. Enemies within 1.6 m of a slide are knocked aside and take 60 a second. |
| Water + Light | **Mirage** | Passive, movement | One extra blink charge (3 in all). Each blink leaves a decoy where it began, and enemies chase the decoy instead of you for 2 s. |
| Water + Dark | **Undertow** | Active, attack | Aim at the ground up to 30 m away: a whirlpool reaching 8 m out, for 4 s, that drags enemies to its middle at 8 m/s and hurts everything in it for 15 a second. While you aim, a ring shows it. 6 s cooldown. |
| Ground + Air | **Stone Spring** | Active, movement | A stone pillar, 2.4 m wide and 3 m tall, bursts up under you and throws you forward (10 m/s, or faster if you were already going faster) and up (14 m/s). It stands for 5 s: land on it, mantle it, or wall run and wall jump off its sides. Needs ground within 4 m below you. 4 s cooldown. |
| Ground + Light | **Crystal Sentry** | Active, attack | Plants a crystal 2 m in front of you that shoots the nearest enemy it can see within 25 m every 0.35 s, for 20 damage, for 10 s. Two at most: a third makes the oldest crumble. 8 s cooldown. |
| Ground + Dark | **Burrow** | Active, movement | From the ground: sink in and come up 15 m ahead (or the farthest spot from 4 m out with room to stand) 0.45 s later, passing through anything with your eyes at ground level. Enemies can't touch you while you are under. You burst out with a hop: 30 damage in 4 m, throwing enemies 10 m/s up. While you aim, a ring shows where you will come up. 4 s cooldown. |
| Air + Light | **Flash Step** | Active, movement | A 15 m dash in 0.15 s, where you look (the blink's direction rules), straight through enemies: 40 damage to every enemy within 1.5 m of your path. It stops at walls, leaves you at sprint speed or faster, and does not use blink charges. 2.5 s cooldown. |
| Air + Dark | **Void Tether** | Active, movement | Latches onto the surface under the crosshair, up to 35 m away, and reels you in: a 9 m/s kick toward the anchor, then pulling up to 26 m/s, with sideways drift fading out and a quarter of normal gravity. It ends when you arrive (popping you up 5 m/s to clear a ledge lip), after 2 s, if you get snagged, or when you crouch. Jump to let go early: you keep all your speed and get a 6 m/s hop. Your double jump is refilled when the tether latches. 0.75 s cooldown. |
| Light + Dark | **Eclipse Step** | Active, movement | Teleports you to the spot under the crosshair, up to 25 m away, keeping your speed. Aim at a floor to stand on it; at a wall up to 1.6 m below its top to land on top of it; at a taller wall to arrive on the floor in front of it; at open sky to arrive in mid-air. If the body doesn't fit where you aim, it backs off along your line of sight until it does. A ring, a body-sized column and a beam show where you would arrive. 1.5 s cooldown. |

While your code makes an aimed spell, a marker shows the target: an orb where the tether would latch, the arrival marker for the teleport, or a ring on the ground for Meteor Dive, Quagmire, Undertow and Burrow. The crosshair says **NO TARGET IN RANGE** when there is nothing to aim at.

**Not done yet:** enemies walk through Stone Spring's pillar (their map of walls is fixed when the level loads), and Kindled Souls only chains through enemies that are already hurt, because its blast falls off to half at the edge. Mud and whirlpools only matter on the ground, where the enemies are.

**Tuning:** press F1 and open the **Spells** tab (Movement and, in the sandbox, Enemies have their own tabs). Every spell has its own group there, cooldown included, and changes apply while you play. "Copy .tres" copies the changes in the format of `spells/spell_default.tres`, which holds the defaults.

### Balance at a glance

- 21 spells: 11 movement (9 active, 2 passive) and 10 attack (8 active, 2 passive).
- Every possible kit gets at least 2 active movement spells and at least 3 active attacks. A test checks this for all 15 kits.
- What each element is for: **Fire** explodes and burns. **Water** pushes, pulls, slows and slides. **Ground** slams, builds and burrows. **Air** is the movement element: all its spells move you. **Light** is beams, speed and decoys. **Dark** is gravity, teleporting and chain reactions.

## Decisions for you

1. **Should order matter?** This list uses ingredients only. The options:
   - *Ingredients* (this list): order and amounts do not matter. Easiest to learn; 21 spells cover every kit.
   - *Ratios*: amounts matter, so 2 Fire + 1 Air and 1 Fire + 2 Air are different spells. 36 spells; more depth, more to learn. With the click to confirm, this would also mean pressing Fire twice makes a stronger Fireball.
   - *Exact codes*, like Helldivers: each spell has one exact sequence and every other sequence does nothing. Memorizing is the skill; only hand-picked codes work.
2. **Three different elements** (for example Fire, Water, Air) currently fizzle. They could become 20 rare "ultimate" spells later.
3. **Passives:** one slot (this list), or more?
4. **Limits:** now that your spell stays in hand, typing is no longer the limit, so each spell has a cooldown (tunable). Is a cooldown per spell right, or would a shared mana bar feel better?
5. **Kit size:** 4 is assumed from the 1 to 4 digits.

## The input prototypes

Three ways to type a code, to find out which feels best. Switch between them with **F2**, or in the Esc menu, where you also pick your kit.

| Prototype | How it works | Movement while crafting |
| --- | --- | --- |
| **A. Number code** (default) | Right click opens the mix menu, which lists every spell your kit makes and the keys for it. Press 1 to 3 digits, then left click to cast; the menu closes. Right click again closes it without casting. With the menu closed, left click casts the spell in hand. | Full, and you can aim while the menu is open. Right click no longer blinks in this mode (E and mouse button 4 still do). |
| **B. Radial** | Hold Tab and flick the mouse toward an element. Each pick opens the next wheel further out in that direction, and every direction is labeled with the spell it would make. Directions that would make nothing cannot be picked. Let go of Tab when the label says what you want: the wheel closes and the code stays, so you can aim, then left click to cast. Tapping Tab clears the code. | Full, but the mouse cannot turn you while the wheel is open. |
| **C. Arrow keys** | Press 1 to 3 arrow keys at any time; a recipe list appears while you type. Left click casts. The code waits for the click with no time limit, so you can aim first. | WASD only; the arrow keys stop moving you in this mode. |

**Radial sensitivity.** A pick needs the mouse movement that would turn your view 14 degrees at your mouse sensitivity (about 200 counts at the default 0.07), so it feels the same at any mouse DPI. After each pick the mouse is ignored for 0.15 s, so the end of a flick cannot pick again in the next wheel. Both numbers are constants at the top of `spells/spell_crafter.gd`.

In every prototype, the crosshair shows what a left click would cast (the code being typed, or else the spell in hand, with its cooldown) and the staff crystal takes that spell's color. The kit bar at the bottom left shows the spell in hand and the passive.

Gamepad (mapped, but not yet tried with a controller): the left bumper opens the mix menu (A) or the radial (B), the D-pad types the code (A and C) or picks in the radial (B, which also takes the right stick), and the right trigger casts.

## Tests

`tests/test_runner.gd` has 34 spell tests and 7 swarm tests alongside the 30 movement tests.

- **Crafting:** the table has one pure spell per element and one spell per pair; codes ignore order and repeats; every one of the 15 kits keeps the balance promise above.
- **In hand and cooldowns:** a cast spell stays in hand and recasts with a click, a click during its cooldown is refused, a passive doesn't replace it, a new code swaps it, and a kit that can no longer make it drops it.
- **Each prototype's input flow:** this includes the radial's pick distance, the pause after a pick, release to keep and tap to clear.
- **Aimed spells:** a click with nothing in range is refused and keeps the code.
- **Resets:** pausing, or switching prototype or kit, starts clean.
- **Bindings:** right click and the arrow keys follow the live prototype.
- **Casting path:** a spell requested by the crafter reaches the player on the next tick.
- **Void Tether:** reels you to the anchor at full speed, keeps your speed when you jump off, and does nothing out of range.
- **Eclipse Step:** lands you on floors, on ledges and in front of tall walls, keeping your speed. A random-aim test in a room full of boxes checks it never leaves you inside geometry or outside the room.
- **Quake:** goes off at once on the ground; in the air it slams you down and goes off on landing.
- **Damage spells on a swarm:** a Fireball bursts in a crowd and kills the middle of it, a Sunlance kills a whole row and misses enemies beside it, Quake kills a ring of enemies 4 m out and spares one 14 m out, and a Black Hole drags enemies in and then implodes.
- **One test for each of the other 15 spells**, checking what the list above promises:
  - Updraft reaches 9 m and keeps your speed.
  - Blast Jump throws you at 20 m/s and hits the ring around you.
  - Steam Jet keeps you airborne for over 12 m forward and scalds what is under it.
  - Meteor Dive lands within 1.5 m of its target and kills the crowd there; aiming at the sky is refused.
  - Stone Spring launches you; its pillar is solid at 3 m, then gone after 5 s.
  - Burrow comes up 15 m ahead with no touches on the way and hits the ring at the exit.
  - Flash Step cuts down a row of 10, spares the two beside it, and keeps your blink charges.
  - Tidal Wave carries a row of enemies over 10 m.
  - Quagmire slows enemies in it to under half the speed of one outside, then dries up.
  - Undertow drags a ring of enemies to its middle and hurts them.
  - Crystal Sentry keeps firing, kills, and crumbles on time.
  - Radiant Aura burns the near enemy, spares the far one, and grows with speed.
  - Kindled Souls leaves a lone kill alone with the passive off, and burns a whole crowd with it on.
  - Slipstream keeps a slide's speed, knocks an enemy aside, and boosts back-to-back slides.
  - Mirage adds a blink charge, enemies chase its decoy, and the decoy fades on time.
- **The swarm itself:** enemies find their way round a wall, a crowd keeps its spacing, and blasts, beams and pulls hit exactly the enemies they should.

## Code map

| Path | What it is |
| --- | --- |
| `spells/spell_book.gd` | The elements and the spell list above, and the rule that turns a code into a spell. Change the list here and in this document together. |
| `spells/spell_crafter.gd` | Your kit, the code being typed, the spell in hand, cooldowns and the passive slot. Reads input for whichever prototype is active and reports a cast. |
| `player/player.gd` | Carries out every spell that moves you, under "Spells": the GRAPPLE and BURROW states, the teleport, Quake's slam, Updraft, Blast Jump, Steam Jet, Meteor Dive, Stone Spring's launch and Flash Step (a dash in the BLINK state). Also Slipstream's slides and Mirage's extra charge. Casts arrive in the `InputFrame` like any other button, so tests and the demo bot use the same path. |
| `spells/spell_combat.gd` | Carries out the attacks (Fireball, Tidal Wave, Sunlance, Black Hole, Quagmire, Undertow, Crystal Sentry, Quake's blast) and what the movement spells hit or leave behind: their explosions, Steam Jet's exhaust, Stone Spring's pillar, Burrow's burst and Flash Step's cut. Hits go to the swarm when the level has one. |
| `spells/spell_passives.gd` | Radiant Aura, Kindled Souls, Slipstream's knock-aside and Mirage's decoys. |
| `spells/spell_settings.gd`, `spells/spell_default.tres` | Every spell's numbers, cooldowns included: the Spells tab of the F1 panel, and its defaults. |
| `ui/spell_hud.gd` | The mix menu, the radial's wheels, the code strip by the crosshair and the kit bar. |
| `spells/spell_fx.gd`, `audio/spell_audio.gd` | The tether, the aim markers, the teleport bursts, Updraft's wind, Meteor Dive's trail and Burrow's dirt, and synthesized sounds for every spell. |
| `core/game_settings.gd` | Saves the live prototype and your kit, and swaps the two shared bindings (right click, arrow keys) when the prototype changes. |
| `ui/pause_menu.gd` | The prototype picker and kit picker in the Esc menu. |
