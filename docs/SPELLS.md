# Spell crafting

**Status:** the spell list below is a proposal for review. Six spells are built: two movement spells, **Void Tether** (the grapple) and **Eclipse Step** (an aimed teleport), and four damage spells, **Fireball**, **Sunlance**, **Quake** and **Black Hole**, which you can try on enemies in the swarm sandbox ([SWARM.md](SWARM.md)). The other 15 play a stand-in effect until the list is agreed. The three ways of typing a code are all playable.

## How crafting works

- **Six elements:** Fire, Water, Ground, Air, Light, Dark.
- **Kit:** at the start of a run you pick 4 of them. The order you pick them in sets their keys: 1, 2, 3, 4 for the number code, and up, right, down, left for the radial and the arrow keys.
- **Code:** one to three presses, each adding an element from your kit. **Left click confirms**, casting whatever the code makes at that moment, so a pair spell needs only its two elements.
- **The spell stays in hand.** After a cast, a left click with no code typed casts the same spell again. Typing a new code and clicking swaps it.
- **Cooldowns.** Each spell has its own cooldown, shown as a sweep around the crosshair ring and as "READY IN 0.4 s". A click during it is refused. Spells that are not built yet share a 0.5 s cooldown.
- **What a code makes** depends only on which elements are in it:
  - One element (pressed once or more) makes that element's **pure spell**. Fire is Fireball.
  - Two different elements, in any order or amount, make their **pair spell**. Fire, Air and Air, Fire are both Blast Jump.
  - Three different elements make nothing yet, and fizzle when clicked (see the decisions below).
- A fourth press starts a new code.
- **Active** spells fire on the click. **Passive** spells stay on: you have one passive slot, and casting another passive replaces it.
- **Aimed** spells (Void Tether and Eclipse Step) need something in range under the crosshair. With nothing in range the click is refused and the code is kept, so you can aim and click again.

So any kit can make 10 spells: 4 pure spells and 6 pair spells.

## The built spells

| Spell | Code | What it does | How to use it |
| --- | --- | --- | --- |
| **Void Tether** | Air + Dark | Latches onto the surface under the crosshair, up to 35 m away, and reels you in: a 9 m/s kick toward the anchor, then pulling up to 26 m/s, with sideways drift fading out and a quarter of normal gravity. It ends when you arrive (popping you up 5 m/s to clear a ledge lip), after 2 s, if you get snagged, or when you crouch. | Jump to let go early: you keep all your speed and get a 6 m/s hop. Your double jump is refilled when the tether latches. Hold W as you arrive at a ledge and the mantle takes over. |
| **Eclipse Step** | Light + Dark | Teleports you to the spot under the crosshair, up to 25 m away, keeping your speed. Aim at a floor to stand on it; at a wall up to 1.6 m below its top to land on top of it; at a taller wall to arrive on the floor in front of it; at open sky to arrive in mid-air. If the body doesn't fit where you aim, it backs off along your line of sight until it does. | A marker shows where you would arrive: a ring, a body-sized column and a beam of light. Use it to cross gaps, climb onto ledges, or keep a slide going somewhere else. |
| **Fireball** | Fire | A bolt flies at 38 m/s to whatever is under the crosshair and explodes on the first wall or enemy it meets: 45 damage in a 4 m blast, falling off to half at the edge, knocking enemies back. 0.6 s cooldown. | The everyday attack. Basic enemies have 30 health, so the middle of the blast kills. |
| **Sunlance** | Light | An instant beam along the crosshair, out to 40 m or the first wall: 70 damage to every enemy within 1 m of the line. 1.2 s cooldown. | Line up a column of enemies and go through all of them. |
| **Quake** | Ground | On the ground: 50 damage in an 8 m blast around you, throwing enemies back and up. In the air: you slam down at 32 m/s first, and the blast grows with how hard you land (+0.12 m per m/s). 3 s cooldown. | Jump, cast it at the top, and land in the middle of a crowd. |
| **Black Hole** | Dark | An orb drifts forward at 9 m/s, stopping at walls, and drags every enemy within 9 m toward it for 3 s, hurting the ones close in. Then it implodes: 90 damage in 5 m. 6 s cooldown. | Pull a spread-out swarm into a knot, then follow up with Fireball or Quake. |

While your code makes one of them, a marker shows the target: an orb where the tether would latch, or the arrival marker for the teleport. The crosshair says **NO TARGET IN RANGE** when there is nothing to aim at.

**Tuning:** press F1 and open the **Spells** tab (Movement and, in the sandbox, Enemies have their own tabs). Every built spell has its own group there, cooldown included, and changes apply while you play. "Copy .tres" copies the changes in the format of `spells/spell_default.tres`, which holds the defaults.

## The list

Numbers are starting guesses for tuning. For scale: blink is 9 m, a jump is 1.4 m, sprint is 12 m/s. **Built** marks the six that work.

### Pure spells (one element)

| Code | Spell | Type | What it does |
| --- | --- | --- | --- |
| Fire | Fireball | Active, attack | **Built.** A bolt that explodes where it hits, 4 m blast. |
| Water | Tidal Wave | Active, attack | A 6 m wide wave rolls 20 m forward, shoving enemies back. |
| Ground | Quake | Active, attack | **Built.** A shockwave around you (8 m) knocks enemies down. Cast in the air, you slam down first. |
| Air | Updraft | Active, movement | A column of wind throws you about 9 m straight up. You keep your horizontal speed. |
| Light | Sunlance | Active, attack | **Built.** A beam that pierces everything in a line, out to 40 m. |
| Dark | Black Hole | Active, attack | **Built.** A slow orb that pulls enemies into a knot for 3 s, then implodes. |

### Pair spells (two elements, any order)

| Code | Spell | Type | What it does |
| --- | --- | --- | --- |
| Fire + Water | Steam Jet | Active, movement | A jet-pack burst: 1.2 s of thrust toward where you look (about 16 m/s), scalding what you pass over. |
| Fire + Ground | Meteor Dive | Active, movement | Dive at a spot you aim at, up to 30 m away, and explode on landing. From the ground it is a leaping slam. |
| Fire + Air | Blast Jump | Active, movement | An explosion under your feet throws you toward where you look at about 20 m/s and hurts enemies where you stood. |
| Fire + Light | Radiant Aura | Passive, attack | Enemies near you burn. The aura grows with your speed: 3 m standing still, 7 m at 20 m/s. |
| Fire + Dark | Kindled Souls | Passive, attack | Enemies you kill explode, so a swarm burns in chains. |
| Water + Ground | Quagmire | Active, attack | Turns a 7 m patch into mud for 6 s. Enemies in it move 60% slower. |
| Water + Air | Slipstream | Passive, movement | Slides keep their speed on flat ground and the slide boost has no cooldown. Sliding into enemies knocks them aside. |
| Water + Light | Mirage | Passive, movement | One extra blink charge. Each blink leaves a decoy that enemies chase for 2 s. |
| Water + Dark | Undertow | Active, attack | A whirlpool where you aim drags enemies to its center for 4 s and hurts them while they are in it. |
| Ground + Air | Stone Spring | Active, movement | A pillar bursts up under you and launches you forward and up. It stays for 5 s and you can wall run on it. |
| Ground + Light | Crystal Sentry | Active, attack | Plant a crystal that shoots light bolts at the nearest enemy for 10 s. |
| Ground + Dark | Burrow | Active, movement | Sink into the ground and come up 15 m ahead, untouchable while under. Bursting out knocks enemies up. |
| Air + Light | Flash Step | Active, movement | Dash 15 m in a straight line, through enemies, hurting them. You leave at sprint speed or faster. |
| Air + Dark | Void Tether | Active, movement | **Built.** A grapple: see above. |
| Light + Dark | Eclipse Step | Active, movement | **Built.** An aimed teleport: see above. |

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

In every prototype, the crosshair shows what a left click would cast (the code being typed, or else the spell in hand, with its cooldown) and the staff crystal takes that spell's color. The kit bar at the bottom left shows the spell in hand and the passive. Casting a spell that is not built yet plays a stand-in: a bolt for attacks, a ring at your feet for movement, and a passive fills the passive slot shown at the bottom left.

Gamepad (mapped, but not yet tried with a controller): the left bumper opens the mix menu (A) or the radial (B), the D-pad types the code (A and C) or picks in the radial (B, which also takes the right stick), and the right trigger casts.

## Tests

`tests/test_runner.gd` has 19 spell tests and 7 swarm tests alongside the 23 movement tests.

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
- **The swarm itself:** enemies find their way round a wall, a crowd keeps its spacing, and blasts, beams and pulls hit exactly the enemies they should.

## Code map

| Path | What it is |
| --- | --- |
| `spells/spell_book.gd` | The elements and the spell list above, and the rule that turns a code into a spell. Change the list here and in this document together. |
| `spells/spell_crafter.gd` | Your kit, the code being typed, the spell in hand, cooldowns and the passive slot. Reads input for whichever prototype is active and reports a cast. |
| `player/player.gd` | Carries out the movement half of the built spells: the GRAPPLE state, the teleport and Quake's slam, under "Spells". Casts arrive in the `InputFrame` like any other button, so tests and the demo bot use the same path. |
| `spells/spell_combat.gd` | Carries out the damage spells: Fireball, Sunlance, Black Hole, and Quake's blast. Hits go to the swarm when the level has one. |
| `spells/spell_settings.gd`, `spells/spell_default.tres` | Every built spell's numbers, cooldowns included: the Spells tab of the F1 panel, and its defaults. |
| `ui/spell_hud.gd` | The mix menu, the radial's wheels, the code strip by the crosshair and the kit bar. |
| `spells/spell_fx.gd`, `audio/spell_audio.gd` | The tether, the aim markers, the teleport bursts, the stand-ins for unbuilt spells, and synthesized sounds. |
| `core/game_settings.gd` | Saves the live prototype and your kit, and swaps the two shared bindings (right click, arrow keys) when the prototype changes. |
| `ui/pause_menu.gd` | The prototype picker and kit picker in the Esc menu. |
