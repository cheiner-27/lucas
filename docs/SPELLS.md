# Spell crafting

**Status:** all 56 spells work: every three-press code makes one. Try the attacks on the enemies in the combat run ([SWARM.md](SWARM.md)). The list is the one designed in the tracker, [spell_combos.html](spell_combos.html). Balance is not looked at yet: the numbers below are first guesses, all tunable. Three ways of typing a code and three ways of keeping spells are all playable, in any combination (see [the prototypes](#the-prototypes)).

## How crafting works

- **Six elements:** Fire, Water, Ground, Air, Light, Dark.
- **Kit:** at the start of a run you pick 4 of them. The order you pick them in sets their keys: element keys 1 to 4 (by default the keys 1, 2, 3, 4), and up, right, down, left in the radial.
- **Code:** three presses, each adding an element from your kit. **A click confirms** it: the spell goes into a slot and is not cast, so crafting works during the spell's cooldown and with nothing to aim at. A click on a code of one or two presses is refused and the code is kept, so you can finish it; the crosshair says how many presses are left.
- **The spell is kept.** A crafted spell goes into a slot (which one depends on the slot layout below), and a click with no code typed casts it.
- **Cooldowns.** Each spell has its own cooldown, shown as a sweep around the crosshair ring and as "READY IN 0.4 s". A cast during it is refused; crafting is not. Crafting starts no cooldown, so the passives' 0.5 s cooldown setting is unused for now.
- **What a code makes** depends on how many of each element it holds. Order doesn't matter:
  - The same element three times makes that element's **pure spell**. Fire, Fire, Fire is Fireball.
  - One element twice and another once makes a **ratio spell**. Fire, Fire, Air and Air, Fire, Fire are both Dragon Breath; Air, Air, Fire is a different spell, Blast Jump. The recipe lists show the doubled key first (1 1 2).
  - Three different elements make a **triple**. Fire, Water, Air in any order is Steam Vent. The recipe lists show its keys lowest first (1 2 3).
- A fourth press starts a new code.
- **Active** spells fire on the click. **Passive** spells stay on: with one or two hands you have one passive slot, and casting another passive replaces it; on the hotbar every passive in a slot is on.
- **Aimed** spells need something in range under the crosshair: Void Tether and Eclipse Step, and every spell placed on the ground where you aim (Meteor Dive, Meteor, Quicksand, Geyser, Blizzard, From the Depths, Crush, Starfall, Healing Spring, Rip Current, Recall Tower). With nothing in range the cast is refused; aim and click again. Crafting one needs no target. Burrow and Stone Spring need ground (see below) and are refused the same way.
- **Two clicks:** Crush and Recall Tower start on the first cast and finish on the next click of the same spell, which works even with nothing to aim at. Their cooldown starts when they finish (or Recall Tower's tower crumbles, or Crush lets go on its own).

So any kit can make 20 spells: 4 pure spells, 12 ratio spells and 4 triples.

## The spells

Numbers are the defaults in `spells/spell_settings.gd`; every one is on the Spells tuning page. For scale: blink is 9 m, a jump is 1.4 m, sprint is 12 m/s, and basic enemies have 30 health.

Some rules that cover many spells:

- **Area** spells (an "area" in the tables) grow with Ripple; **damage** spells hit harder with Forge and Steadfast.
- **Fire spells** are any with Fire in the code. An enemy covered by Oil Spray takes 2.5 times the damage from its first Fire hit, which washes the oil off.
- **Enemy states:** stunned or frozen enemies stop dead; fleeing enemies run straight away from you; neither can hurt you by touch. Enemies are tinted while a state or damage over time is on them: pale blue stunned or frozen, yellow fleeing, dark oiled, green poisoned, orange burning, teal with a Parasite.
- **Speed boosts** raise your top walking, sprinting, sliding and wall running speeds (Radiant Aura, Steadfast, From the Depths, Starfall). Storm's is a push instead. Nothing that moves you takes your speed away: launches keep your horizontal speed, and teleports keep all of it.

### Pure spells (one element, three times)

| Code | Spell | Type | What it does |
| --- | --- | --- | --- |
| FFF | **Fireball** | Active attack, area | A bolt flies at 38 m/s to whatever is under the crosshair and explodes on the first wall or enemy: 45 damage in a 4 m blast (half at the edge), knocking enemies back. 0.6 s cooldown. |
| WWW | **Tidal Wave** | Active attack, area | A 6 m wide wave rolls 20 m forward at 16 m/s. Enemies it meets are picked up and carried along with it, taking 30 damage a second. It breaks on walls. 2.5 s cooldown. |
| GGG | **Quake** | Active attack, area | On the ground: 50 damage in an 8 m blast around you, throwing enemies back and up. In the air you slam down at 32 m/s first, and the blast grows with how hard you land (+0.12 m per m/s). 3 s cooldown. |
| AAA | **Updraft** | Active movement | Wind throws you 9 m straight up, from the ground or in mid-air. You keep your horizontal speed. 2 s cooldown. |
| LLL | **Sunlance** | Active attack | An instant beam along the crosshair, out to 40 m or the first wall: 70 damage to every enemy within 1 m of the line. 1.2 s cooldown. |
| DDD | **Black Hole** | Active attack, area | An orb drifts forward at 9 m/s, stopping at walls, and drags every enemy within 9 m toward it for 3 s, hurting the ones close in. Then it implodes: 90 damage in 5 m. 6 s cooldown. |

### Ratio spells (one element twice, another once)

Written doubled element first: FFW is Fire, Fire, Water.

| Code | Spell | Type | What it does |
| --- | --- | --- | --- |
| FFW | **Scalding Wake** | Passive movement | While you sprint on the ground you leave a puff of steam every 0.8 m. Each lasts 2.5 s and burns enemies within 1.4 m for 40 a second. |
| WWF | **Steam Jet** | Active movement | 1.2 s of thrust toward where you look, up to 16 m/s and no more than a little downward, with gravity held off; it lifts you off the ground. The exhaust under and behind you scalds enemies within 2.5 m for 45 a second. 3 s cooldown. |
| FFG | **Meteor** | Active attack, aimed, area | Aim at the ground up to 40 m away: a ring marks the spot, and 0.8 s later a meteor lands there: 80 damage in 5 m with knockback. 3 s cooldown. |
| GGF | **Meteor Dive** | Active movement, aimed, area | Aim at a spot up to 30 m away and you leap there on an arc (24 m/s across, at least 0.45 s, so short dives still arc up), then explode on landing: 60 damage in 5 m with knockback. The dive is committed: no steering, mantles or wall runs on the way. 4 s cooldown. |
| FFA | **Dragon Breath** | Active attack, area | A 50 degree cone of fire, 9 m long, toward where you look: every enemy in it burns for 25 a second for 4 s. 2.5 s cooldown. |
| AAF | **Blast Jump** | Active movement, area | An explosion at your feet throws you where you look at 20 m/s (or faster, if you were already going faster that way), always at least 6 m/s upward. Enemies where you stood take 35 in a 4 m blast. 2.5 s cooldown. |
| FFL | **Radiant Aura** | Passive movement | Your top walking, sprinting, sliding and wall running speeds are 20% higher. |
| LLF | **Lightning Bolt** | Active attack | A bolt flies at 60 m/s toward the crosshair, like Fireball. The first enemy it hits takes 40, then it jumps to the nearest enemy within 7 m that it hasn't hit, 4 times. It fizzles on a wall. 1 s cooldown. |
| FFD | **Eruption** | Active attack, area | Starts a 10 s countdown (a ring around you closes in, pulsing faster). Then a huge blast goes off from wherever you are: 200 damage in 12 m, throwing enemies. 14 s cooldown. |
| DDF | **Haste** | Passive utility | Every spell you cast adds a stack for 6 s. Each stack cuts the cooldowns started meanwhile by 8%, up to 40%. |
| WWG | **Quicksand** | Active attack, aimed, area | Aim at the ground up to 30 m away: a 6 m puddle for 6 s. Enemies in it move 60% slower and take 15 a second. 5 s cooldown. |
| GGW | **Geyser** | Active movement, aimed | Aim at the ground up to 30 m away. After 0.5 s a geyser erupts there and keeps erupting for 4 s: anything standing within 1.6 m of it is thrown up, enemies at 16 m/s, and you 12 m high (keeping your speed) if you run onto it. 5 s cooldown. |
| WWA | **Body Surf** | Passive movement | Slides keep 85% of the speed they would lose to friction (slopes still pull as usual). |
| AAW | **Blizzard** | Active attack, aimed, area | Aim at the ground up to 35 m away: a 7 m storm of snow for 4 s. Every enemy in it, including ones that walk in later, is frozen while it is there, and takes 15 a second. 7 s cooldown. |
| WWL | **Splash Aura** | Passive attack | Every 3 s a splash around you knocks every enemy within 4.5 m back at 14 m/s. No damage. |
| LLW | **Afterimage** | Passive movement | One extra blink charge (3 in all). |
| WWD | **From the Depths** | Active attack, aimed, area | Aim at the ground up to 30 m away. After 1.2 s a leviathan rises there and eats every enemy within 4.5 m, however tough; as it rises your top speed goes up 30% for 3 s, wherever you are. 8 s cooldown. |
| DDW | **Life Drain** | Passive attack | Enemies within 5 m of you take 12 a second (a ring shows the reach), and you heal half the damage, at most 6 health a second. |
| GGA | **Stone Spring** | Active movement | A stone pyramid, 3 m tall with 45 degree sides, grows under you and throws you 14 m/s straight up, keeping your horizontal speed. It stands for 5 s: land on its sides and slide down them, or mantle it. Needs ground within 4 m below you. 4 s cooldown. |
| AAG | **Tornado** | Passive attack | Every 4 s a tornado circles you for 2 s, 4 m out, going round 0.75 times a second. Enemies it touches take 60 a second and are thrown away from you at 12 m/s. |
| GGL | **Diamond Skin** | Passive attack | An enemy that reaches you is knocked back at 12 m/s instead of hurting you, and takes 5 damage plus 3 for every m/s you are moving. |
| LLG | **Mirror Burst** | Active attack, area | A glowing panel, 4 m wide and 3 m tall, appears 3 m in front of you. 0.4 s later it bursts from both faces: enemies within 6 m of either face take 50 and are thrown away from it, and if you are within 5 m you are pushed back at 16 m/s too. 3 s cooldown. |
| GGD | **Rolling Boulder** | Active movement | Curled in a boulder, you roll straight ahead (the way you face when you cast it) at 18 m/s, or faster if you were already. You can't steer, but you can look around. It follows the ground and drops off ledges, and ends at a wall or after 2 s, leaving you with your speed. Enemies within 1.6 m take 40 and are thrown aside, and none can hurt you while you roll. 4 s cooldown. |
| DDG | **Burrow** | Active movement, area | From the ground: sink in and come up 15 m ahead (or the farthest spot from 4 m out with room to stand) 0.45 s later, passing through anything with your eyes at ground level. Enemies can't touch you while you are under. You burst out with a hop: 30 damage in 4 m, throwing enemies 10 m/s up. While you aim, a ring shows where you will come up. 4 s cooldown. |
| AAL | **Air Slash** | Active attack, area | Slices a 100 degree arc in front of you, 4.5 m out: 90 damage to every enemy in it. 1.2 s cooldown. |
| LLA | **Flash Step** | Active movement | A 15 m dash in 0.15 s, where you look (the blink's direction rules), straight through enemies: 40 damage to every enemy within 1.5 m of your path. It stops at walls, leaves you at sprint speed or faster, and does not use blink charges. 2.5 s cooldown. |
| AAD | **Crush** | Active attack, aimed, area, two clicks | Aim at the ground up to 30 m away: every enemy within 6 m is lifted 5 m into the air and held there. Click again (no aiming needed) to smash them down: each one hits the floor under it and deals 60 to everything within 1.5 m, itself included. Without a second click they come down by themselves after 3 s. 5 s cooldown, from the smash. |
| DDA | **Void Tether** | Active movement, aimed | Latches onto the surface under the crosshair, up to 35 m away, and reels you in: a 9 m/s kick toward the anchor, then pulling up to 26 m/s, with sideways drift fading out and a quarter of normal gravity. It ends when you arrive (popping you up 5 m/s to clear a ledge lip), after 2 s, if you get snagged, or when you crouch. Jump to let go early: you keep all your speed and get a 6 m/s hop. Your double jump is refilled when the tether latches. 0.75 s cooldown. |
| LLD | **Starfall** | Active attack, aimed, area | Aim at the ground up to 35 m away: for 4 s a star falls every 0.15 s on a random enemy within 7 m of the spot, 35 damage to that one enemy. While you are in the area your top speed is 35% higher. 6 s cooldown. |
| DDL | **Eclipse Step** | Active movement, aimed | Teleports you to the spot under the crosshair, up to 25 m away, keeping your speed. Aim at a floor to stand on it; at a wall up to 1.6 m below its top to land on top of it; at a taller wall to arrive on the floor in front of it; at open sky to arrive in mid-air. If the body doesn't fit where you aim, it backs off along your line of sight until it does. A ring, a body-sized column and a beam show where you would arrive. 1.5 s cooldown. |

### Triples (three different elements)

Written in element order: Fire, Water, Ground, Air, Light, Dark.

| Code | Spell | Type | What it does |
| --- | --- | --- | --- |
| FWA | **Steam Vent** | Active attack, area | For 3 s, six jets of steam shoot 8 m out from you toward the corners of a hexagon, one straight ahead as you cast it. The jets move with you and keep that heading. Enemies within 1.2 m of a jet take 40 a second and are pushed out along it. 5 s cooldown. |
| FWG | **Obsidian Wall** | Active attack | A wall of cooling lava, 8 m long and 3.5 m tall, rises 3 m in front of you, across your view, for 5 s. Enemies can't walk through it (ones standing where it rises are moved to the nearer side), and ones touching it take 40 a second. It is solid to you: wall run on it. 7 s cooldown. |
| FWL | **Decoy** | Active attack, area | A still copy of you appears where you stand. For 3 s enemies chase it instead of you, then it explodes: 80 damage in 5 m. 8 s cooldown. |
| FWD | **Oil Spray** | Active attack, area | A blob of oil flies toward the crosshair like Fireball and splashes where it lands: every enemy within 4 m is oiled for 8 s. An oiled enemy's first Fire hit does 2.5 times the damage and washes the oil off. 4 s cooldown. |
| FGA | **Steadfast** | Passive movement | Every 6 m you go in a straight line (turning less than 30 degrees a second) adds a stack, up to 8. Each stack adds 4% top speed and 6% damage. Stacks fall off at 0.3 a second going straight, and 0.05 more for every degree you turn, so a hard turn takes several at once. A stack counts until it has fully fallen off. |
| FGL | **Carbon Copy** | Active utility | Casts the last active spell you cast, whatever slot it was in, on half that spell's cooldown (Carbon Copy's own). Refused until you have cast something. The crosshair names the spell it would cast. |
| FGD | **Forge** | Active utility | Your next spell that deals damage deals 1.75 times as much. It waits through spells that deal none; casting Forge again while it waits doesn't stack. 6 s cooldown. |
| FAL | **Sunflare** | Active attack, area | A blinding flash stuns every enemy within 8 m of you for 2 s. No damage. 6 s cooldown. |
| FAD | **Firestorm** | Active attack, area | For 5 s, enemies within 4.5 m of you burn for 10 a second, plus 2 for every m/s you are moving. 8 s cooldown. |
| FLD | **Magic Missile** | Passive attack | Every 2.5 s, if an enemy is within 30 m, 3 missiles fan out from above you and home in on the nearest enemies, 25 damage each. |
| WGA | **Sand Blast** | Active attack, area | A 90 degree arc of sand in front of you, 6 m out: 30 damage, and every enemy hit runs away from you for 3 s. 3 s cooldown. |
| WGL | **Healing Spring** | Active utility, aimed | Aim at the ground up to 25 m away: a 2.5 m spring for 6 s that heals you 10 a second while you stand in it. 10 s cooldown. |
| WGD | **Parasite** | Active attack | A projectile flies toward the crosshair like Fireball. The enemy it hits takes 40 a second for 3 s; if it dies meanwhile, the Parasite bursts: 60 damage in 4 m. 4 s cooldown. |
| WAL | **Ripple** | Active utility | Your next area spell is 1.6 times as big. It waits through spells without an area; casting Ripple again while it waits doesn't stack. 6 s cooldown. |
| WAD | **Storm** | Active attack, area | A thunderstorm over where you cast it, 9 m across, for 5 s. Every 0.35 s lightning strikes a random target under it: an enemy (40 damage within 1.5 m), or you, if you are under it too, which pushes you 10 m/s faster the way you are going. 8 s cooldown. |
| WLD | **Rip Current** | Active attack, aimed, area | Aim at the ground up to 30 m away: a whirlpool 7 m across that drags enemies to its middle at 4 m/s (Black Hole: 14) and hurts everything in it for 10 a second. It stays until you cast another Rip Current. 3 s cooldown. |
| GAL | **Lightrail** | Active movement | Lays a strip of light, 25 m long and 2 m wide, along the ground ahead of you for 6 s. Sliding on it pushes you along at 30 m/s² up to 32 m/s. 5 s cooldown. |
| GAD | **Poison Cloud** | Active attack, area | Every enemy within 7 m of you when you cast it is poisoned: 12 damage a second for 5 s. 6 s cooldown. |
| GLD | **Recall Tower** | Active movement, aimed, two clicks | Aim at the ground up to 40 m away to place a tower there for 15 s. Click again (no aiming needed) to warp to it, keeping all your speed; that destroys it. 4 s cooldown, from the warp or when the tower crumbles. |
| ALD | **Void Form** | Active movement | For 3 s you are ethereal: no enemy can hurt you, and they lose track of you and wander about. 10 s cooldown. |

While the spell a left click would cast is aimed (or the right hand's, if only that one is), or the code you are typing makes one, a marker shows the target: an orb where the tether would latch, the arrival marker for the teleport, or a ring on the ground the size of what a ground spell would cover. The crosshair says **NO TARGET IN RANGE** when there is nothing to aim at, and, for example, **LMB AGAIN: FINISH CRUSH** (with your cast key) while a two-click spell waits.

**Not done yet:** enemies walk through Stone Spring's pyramid and can't climb it (their map of walls is fixed when the level loads; Obsidian Wall has its own check). Lightrail's strip is flat, at the height of the ground where you cast it. Pools only matter on the ground, where the enemies are. The tracker's open question stands: Fire, Water, Light, Dark gets only 2 active movement spells.

**Tuning:** press F1 and open the **Spells** tab (Movement and, in the combat run, Enemies and Run have their own tabs). Every spell has its own group there, cooldown included, and changes apply while you play. "Copy .tres" copies the changes in the format of `spells/spell_default.tres`, which holds the defaults.

### Balance at a glance

- 56 spells: 27 active attacks, 14 active movement, 4 active utility, and 11 passives (5 attack, 5 movement, 1 utility).
- Every kit makes 20 spells. Every one of the 15 kits gets at least 2 active movement spells (Fire, Water, Light, Dark has exactly 2) and at least 8 active attacks. A test checks this for all 15 kits.

## Decided

1. **Order doesn't matter, amounts do** (ratios): FFW and WWF are different spells; FWF is FFW.
2. **Three different elements** make the 20 triples.
3. **Next-spell buffs:** Forge waits for the next spell that deals damage, Ripple for the next one with an area. Oil Spray boosts any spell with Fire in its code. Carbon Copy copies the last spell you cast, in every slot layout. Haste's stacks run out.

## Decisions for you

1. **Passives:** one slot (one hand, two hands), or as many as you put on the hotbar? Both are playable now.
2. **Limits:** now that your spell stays in hand, typing is no longer the limit, so each spell has a cooldown (tunable). Is a cooldown per spell right, or would a shared mana bar feel better?
3. **Kit size:** 4 is assumed from the 1 to 4 digits.

## The prototypes

Two settings, switched separately, in the Esc menu or with **F2** (typing) and **F5** (slots). Any typing works with any slot layout.

### How you type a code

| Typing | How it works | Movement while crafting |
| --- | --- | --- |
| **Menu first** (default) | The menu key (Q) opens the mix menu, which lists every spell your kit makes and the keys for it. Press 3 element keys, then click to craft; the menu closes. The menu key again closes it without casting. With the menu closed, element keys do nothing and a click casts the spell you have ready. | Full, and you can aim while the menu is open. |
| **Keys always live** | Element keys type at any time; a recipe list appears while you type. The menu key shows or hides the recipe list and keeps the code. The code waits for the click with no time limit, so you can aim first. | Full. |
| **Radial** | Hold Tab and flick the mouse toward an element. Each pick opens the next wheel further out in that direction, and every direction is labeled with the spell it leads to, or with its element while it could still lead to more than one. (Every code of four kit elements makes a spell, so every direction can be picked.) The third pick closes the wheel. Let go of Tab when the label says what you want: the wheel closes and the code stays, then click to craft. Tapping Tab clears the code. | Full, but the mouse cannot turn you while the wheel is open. |

**Radial sensitivity.** A pick needs the mouse movement that would turn your view 14 degrees at your mouse sensitivity (about 200 counts at the default 0.07), so it feels the same at any mouse DPI. After each pick the mouse is ignored for 0.15 s, so the end of a flick cannot pick again in the next wheel. Both numbers are constants at the top of `spells/spell_crafter.gd`.

### Where crafted spells go

| Slots | What you have | Casting | What a new spell replaces |
| --- | --- | --- | --- |
| **One hand** (default) | One active spell in hand, one passive | Left click | An active replaces the one in hand; a passive replaces the passive |
| **Two hands** | Two active spells, one passive | Left click casts the left hand, right click the right | A new active replaces the older hand: left, then right, then left again, whichever click crafts it. A spell already in a hand stays put if crafted with that hand's click, and swaps hands with the other spell if crafted with the other click (the older spell is still replaced next). A passive replaces the passive and skips no hand |
| **Hotbar** | Four slots, each active or passive | Left click casts the selected slot (a passive slot casts nothing) | The first empty slot, otherwise the selected one. Every passive on the bar is on |

On the hotbar, Z, X, F and G select slots 1 to 4 and the mouse wheel steps through them, wrapping round. A crafted active spell becomes the selected slot, so the next click recasts it; a crafted passive leaves the selection where it was. A spell already on the bar can be crafted into a second slot. With two hands, right click casts instead of blinking (E and mouse button 4 still blink).

Switching slot layout or changing your kit empties every slot, passives included. In the game you keep one kit per run, so a kit only changes while trying kits out.

### Keys

Every keyboard and mouse key can be rebound in **Esc > Controls**: click an action, then press the key or mouse button you want (Esc cancels). Keys that two actions share are flagged in red, except right click on blink and the right hand, which share it on purpose. Bindings are saved with your settings; "Reset all to defaults" undoes them. Gamepad buttons are not rebindable yet.

| Action | Default |
| --- | --- |
| Cast (left hand, selected slot, or code) | Left click |
| Cast right hand (two hands only) | Right click |
| Spell menu | Q |
| Spell radial (hold) | Tab |
| Element keys 1 to 4 | 1, 2, 3, 4 |
| Hotbar slots 1 to 4 | Z, X, F, G |
| Hotbar next and previous | Mouse wheel down and up |
| Switch typing, switch slots | F2, F5 |

The crosshair shows what a click would do: craft the code being typed (and where it would go), how many presses it still needs, or else cast the spell ready, with its cooldown; with two hands, the right hand's spell is named under it. The staff crystal takes that spell's color. The bar at the bottom left shows your kit with its keys, then your slots: the hand and passive, or both hands with the one the next spell replaces marked NEXT. The hotbar is four boxes centered at the bottom, under the speed readout, which moves up to make room. Key names everywhere, the H help panel included, follow your bindings. The help panel leaves out moving, looking and the spell keys.

Gamepad (mapped, but not yet tried with a controller): the left bumper opens the mix menu or the radial, the D-pad types elements (up, right, down, left are elements 1 to 4) or picks in the radial (which also takes the right stick), the right trigger casts and the left trigger casts the right hand. The hotbar has no gamepad buttons yet.

## Tests

`tests/test_runner.gd` has 75 spell tests and 7 swarm tests alongside the 33 movement tests and 2 run tests.

- **Crafting:** the table has all 56 codes, each once (6 pure, 30 ratio, 20 triples), written the tracker's way, and a cooldown setting for every active spell; codes need exactly three presses, count elements and ignore order (FFA is Dragon Breath, AAF Blast Jump, FWA in any order Steam Vent); recipes list as 1 1 1, 1 1 2 and 1 2 3; every one of the 15 kits makes 20 spells and keeps the balance promise above.
- **In hand and cooldowns:** crafting puts a spell in hand without casting it, a click casts it and it stays in hand, a click during its cooldown is refused, crafting during the cooldown works, a passive doesn't replace it, a new code swaps it, and a new kit empties the hand and the passive slot.
- **Each typing's input flow:** a click on an unfinished code is refused and keeps it; the radial's pick distance, the pause after a pick, labels that name the one spell a pick leads to, release to keep and tap to clear.
- **Two hands:** new spells alternate left, right, left whichever click crafts them, a passive skips no hand, and each click casts its hand. Crafting a held spell with its own click changes nothing; with the other click it swaps the hands instead of copying it into both, and the older spell is still replaced next. A swap works during a cooldown. Right click is not a cast in the other layouts.
- **Hotbar:** spells fill empty slots, then replace the selected one; every passive on the bar is on, and goes off when replaced; slot keys and the wheel select, wrapping round; a click casts the selected slot, and nothing on a passive.
- **Aimed spells:** crafting needs no target; a cast with nothing in range is refused; the target markers follow the spell in hand.
- **Resets:** pausing, or switching typing, slots or kit, starts clean; slots and kit changes empty every slot, passives included.
- **Bindings:** right click blinks except with two hands, and the defaults (Q, Z X F G) are in place.
- **Rebinding:** a new key replaces an action's keyboard and mouse keys but keeps its gamepad button, the label follows, a key two actions share is flagged, a real key press reaches the crafter, and reset brings the defaults back.
- **Casting path:** a spell requested by the crafter reaches the player on the next tick.
- **Void Tether:** reels you to the anchor at full speed, keeps your speed when you jump off, and does nothing out of range.
- **Eclipse Step:** lands you on floors, on ledges and in front of tall walls, keeping your speed. A random-aim test in a room full of boxes checks it never leaves you inside geometry or outside the room.
- **Quake:** goes off at once on the ground; in the air it slams you down and goes off on landing.
- **Damage spells on a swarm:** a Fireball bursts in a crowd and kills the middle of it, a Sunlance kills a whole row and misses enemies beside it, Quake kills a ring of enemies 4 m out and spares one 14 m out, and a Black Hole drags enemies in and then implodes.
- **One test for each of the other spells**, checking what the list above promises:
  - Updraft reaches 9 m and keeps your speed. Blast Jump throws you at 20 m/s and hits the ring around you. Steam Jet keeps you airborne for over 12 m forward and scalds what is under it. Meteor Dive lands within 1.5 m of its target and kills the crowd there; aiming at the sky is refused. Burrow comes up 15 m ahead with no touches on the way and hits the ring at the exit. Flash Step cuts down a row of 10, spares the two beside it, and keeps your blink charges. Tidal Wave carries a row of enemies over 10 m.
  - Stone Spring throws you straight up keeping your speed; its pyramid's top is solid at 3 m and its sides slope at 45 degrees, then it is gone after 5 s.
  - Meteor does nothing until it lands, then kills the crowd there. From the Depths eats a crowd of very tough enemies only once it rises, and boosts your speed. Crush lifts the 9 enemies in its area, smashes them on the second click (sparing one outside), and smashes them on its own if you don't click.
  - Dragon Breath sets the three enemies in its cone burning and spares one behind you. Air Slash hits the enemy in front for its full damage and spares one behind. Sand Blast hurts and scares off the enemy in front, which gets further away and comes back after 3 s.
  - Lightning Bolt hits its first enemy and bounces 4 times along a row, never reaching one far off. Parasite takes hold of an enemy, and when its host dies it bursts on the four around it.
  - Eruption does nothing until its countdown ends, then kills the ring around you, where you are by then. Poison Cloud poisons the enemy near you at once, for the damage over time promised, and not the far one. Sunflare stuns the enemies near you, which don't move or touch you for 2 s, and not a far one.
  - Quicksand slows the enemy in it to under half the speed of one outside, hurts only it, then dries up. Blizzard freezes and hurts an enemy in it and one that walks in after the cast, and lets them go when it ends. Rip Current drags a ring of enemies to its middle and hurts them, is still there after 10 s, and is replaced by the next one.
  - Starfall's stars each hit one enemy, and standing in it speeds you up. Storm strikes you when no enemy is under it (a burst of speed), and the enemies once you leave.
  - Geyser throws an enemy up only after its delay, and then throws you about 12 m up when you run onto it.
  - Mirror Burst does nothing until it bursts, then hurts enemies on both sides, throws each away from the panel, and pushes you back.
  - Rolling Boulder rolls you at its speed, untouchable, doesn't turn when you look away, rams every enemy in its way aside and stops at a wall.
  - Steam Vent scalds and pushes an enemy on a jet, spares one between two jets, and stops after 3 s. Obsidian Wall is solid in front of you, keeps an enemy on the far side, burns it, and goes away on time. Decoy draws enemies to it while you walk off, then explodes among them.
  - Oil Spray oils the enemy it hits; a non-Fire hit leaves the oil on, the first Fire hit is multiplied and washes it off.
  - Firestorm with no base damage does nothing while you stand, and burns enemies as you run past. Healing Spring heals you at its rate in it, and not outside it. Lightrail speeds up a slide along it by over 5 m/s. Recall Tower is crafted from Ground, Light, Dark, stands with no cooldown yet, warps you back keeping your speed on the second click, is destroyed, and starts its cooldown then. Void Form makes you untouchable and sets enemies wandering, for its duration.
  - Forge waits through a spell without damage and boosts only the next damaging one; Ripple waits through a spell without an area; together they let a Quake reach an enemy past its normal radius. Carbon Copy is refused before anything is cast, then casts the last spell on half its cooldown.
  - Passives: Radiant Aura raises your sprint speed by its share; Body Surf slides lose far less speed; Afterimage adds a blink charge; Haste cuts cooldowns per cast up to its limit, and its stacks run out; Steadfast builds stacks going straight and loses them slowly standing, and fast turning; Scalding Wake leaves steam only when sprinting, and it burns an enemy on the trail; Splash Aura knocks an enemy back without hurting it; Tornado hits and throws every enemy on its circle, then dies down; Diamond Skin knocks back and hurts every enemy that reaches you, so none touch you, until it is off; Life Drain hurts the enemies near you and heals you up to its cap; Magic Missile fires a volley that finds an enemy off to the side.
- **The swarm itself:** enemies find their way round a wall, a crowd keeps its spacing, and blasts, beams and pulls hit exactly the enemies they should.

## Code map

| Path | What it is |
| --- | --- |
| `spells/spell_book.gd` | The elements and the spell list above (with each spell's flags: aimed, damage, area, two clicks), and the rule that turns a code into a spell. Change the list here, in this document and in [spell_combos.html](spell_combos.html) together. |
| `spells/spell_crafter.gd` | Your kit, the code being typed, the slots (hands, passive, hotbar), cooldowns and which passives are on. Reads input for the live typing and slot layout and reports a cast. Also Carbon Copy (what it casts and its cooldown), the second click of Crush and Recall Tower, and Haste's cut to cooldowns. |
| `player/player.gd` | Carries out every spell that moves you, under "Spells": the GRAPPLE, BURROW and ROLL (Rolling Boulder) states, the teleport, Quake's slam, Updraft, Blast Jump, Steam Jet, Meteor Dive, Stone Spring's launch and Flash Step (a dash in the BLINK state). The helpers spells in the world use to move you (Geyser, Mirror Burst, Storm, the speed boosts, Lightrail, Recall Tower, Void Form). The movement passives: Radiant Aura, Body Surf, Afterimage and Steadfast's stacks. Casts arrive in the `InputFrame` like any other button, so tests use the same path. |
| `spells/spell_node.gd` | What the three below share: their wiring, hits on the swarm that know whether they are Fire damage, and helpers for meshes, beams and flashes. |
| `spells/spell_mods.gd` | Forge, Ripple and Steadfast's damage: how hard and how wide each cast hits. |
| `spells/spell_combat.gd` | Every cast goes here first. Carries out the attacks that happen at once or fly (Fireball, Tidal Wave, Sunlance, Black Hole, Lightning Bolt, Parasite, Oil Spray, Air Slash, Dragon Breath, Sand Blast, Sunflare, Poison Cloud, Quake's blast) and what the movement spells hit or leave behind: their explosions, Steam Jet's exhaust, Stone Spring's pyramid, Burrow's burst, Flash Step's cut and Rolling Boulder's ramming. Hits go to the swarm when the level has one. |
| `spells/spell_areas.gd` | The spells that are placed or last: Meteor, Quicksand, Blizzard, Starfall, Storm, Rip Current, Healing Spring, Geyser, Lightrail, Obsidian Wall, Recall Tower, Crush, Decoy, From the Depths, Mirror Burst, Eruption, Firestorm, Steam Vent and Void Form. |
| `spells/spell_passives.gd` | Life Drain, Tornado, Diamond Skin, Splash Aura, Magic Missile, Scalding Wake and Haste's stacks. |
| `spells/spell_settings.gd`, `spells/spell_default.tres` | Every spell's numbers, cooldowns included: the Spells tab of the F1 panel, and its defaults. |
| `ui/spell_hud.gd` | The mix menu, the radial's wheels, the code strip by the crosshair (with Carbon Copy's target and a waiting second click), the kit bar and the slots (hands or hotbar). |
| `spells/spell_fx.gd`, `audio/spell_audio.gd` | The tether, the aim markers (a ring for every spell placed on the ground), the teleport bursts, Updraft's wind, Meteor Dive's trail and Burrow's dirt, and synthesized sounds for the spells. |
| `core/game_settings.gd` | Saves the live typing, slot layout, kit and key bindings; rebuilds the input map from your bindings, and takes right click off blink with two hands. |
| `ui/pause_menu.gd` | The typing, slots and kit pickers in the Esc menu. |
| `ui/controls_menu.gd` | The Controls list in the Esc menu, for rebinding keys. |
| `tools/setup_input_map.gd` | Writes the default bindings into `project.godot`. |
