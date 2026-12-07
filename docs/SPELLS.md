# Spell crafting

**Status:** all 21 spells work, so any kit has something to experiment with. Try the attacks on the enemies in the combat run ([SWARM.md](SWARM.md)). The list itself is still a proposal: names, numbers and rules are open (see the decisions below). Three ways of typing a code and three ways of keeping spells are all playable, in any combination (see [the prototypes](#the-prototypes)).

## How crafting works

- **Six elements:** Fire, Water, Ground, Air, Light, Dark.
- **Kit:** at the start of a run you pick 4 of them. The order you pick them in sets their keys: element keys 1 to 4 (by default the keys 1, 2, 3, 4), and up, right, down, left in the radial.
- **Code:** three presses, each adding an element from your kit. **A click confirms** it: the spell goes into a slot and is not cast, so crafting works during the spell's cooldown and with nothing to aim at. A click on a code of one or two presses is refused and the code is kept, so you can finish it; the crosshair says how many presses are left.
- **The spell is kept.** A crafted spell goes into a slot (which one depends on the slot layout below), and a click with no code typed casts it.
- **Cooldowns.** Each spell has its own cooldown, shown as a sweep around the crosshair ring and as "READY IN 0.4 s". A cast during it is refused; crafting is not. Crafting starts no cooldown, so the passives' 0.5 s cooldown setting is unused for now.
- **What a code makes** depends only on which elements are in it:
  - The same element three times makes that element's **pure spell**. Fire, Fire, Fire is Fireball.
  - Two different elements, either one twice and in any order, make their **pair spell**. Fire, Fire, Air and Air, Fire, Air are both Blast Jump. The recipe lists show a pair as its first key twice, then the second (1 1 2).
  - Three different elements make nothing yet, and fizzle when clicked (see the decisions below).
- A fourth press starts a new code.
- **Active** spells fire on the click. **Passive** spells stay on: with one or two hands you have one passive slot, and casting another passive replaces it; on the hotbar every passive in a slot is on.
- **Aimed** spells (Void Tether, Eclipse Step, Meteor Dive, Quagmire and Undertow) need something in range under the crosshair. With nothing in range the cast is refused; aim and click again. Crafting one needs no target. Burrow and Stone Spring need ground (see below) and are refused the same way.

So any kit can make 10 spells: 4 pure spells and 6 pair spells.

## The spells

Numbers are the defaults in `spells/spell_settings.gd`; every one is on the Spells tuning page. For scale: blink is 9 m, a jump is 1.4 m, sprint is 12 m/s, and basic enemies have 30 health.

### Pure spells (one element, three times)

| Code | Spell | Type | What it does |
| --- | --- | --- | --- |
| Fire x3 | **Fireball** | Active, attack | A bolt flies at 38 m/s to whatever is under the crosshair and explodes on the first wall or enemy: 45 damage in a 4 m blast (half at the edge), knocking enemies back. 0.6 s cooldown. The everyday attack: the middle of the blast kills. |
| Water x3 | **Tidal Wave** | Active, attack | A 6 m wide wave rolls 20 m forward at 16 m/s. Enemies it meets are picked up and carried along with it, taking 30 damage a second. It breaks on walls. 2.5 s cooldown. Push a crowd away, or into a line for Sunlance. |
| Ground x3 | **Quake** | Active, attack | On the ground: 50 damage in an 8 m blast around you, throwing enemies back and up. In the air you slam down at 32 m/s first, and the blast grows with how hard you land (+0.12 m per m/s). 3 s cooldown. |
| Air x3 | **Updraft** | Active, movement | Wind throws you 9 m straight up, from the ground or in mid-air. You keep your horizontal speed. 2 s cooldown. |
| Light x3 | **Sunlance** | Active, attack | An instant beam along the crosshair, out to 40 m or the first wall: 70 damage to every enemy within 1 m of the line. 1.2 s cooldown. |
| Dark x3 | **Black Hole** | Active, attack | An orb drifts forward at 9 m/s, stopping at walls, and drags every enemy within 9 m toward it for 3 s, hurting the ones close in. Then it implodes: 90 damage in 5 m. 6 s cooldown. |

### Pair spells (two elements, either one twice, any order)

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

While the spell a left click would cast is aimed (or the right hand's, if only that one is), or the code you are typing makes one, a marker shows the target: an orb where the tether would latch, the arrival marker for the teleport, or a ring on the ground for Meteor Dive, Quagmire, Undertow and Burrow. The crosshair says **NO TARGET IN RANGE** when there is nothing to aim at.

**Not done yet:** enemies walk through Stone Spring's pillar (their map of walls is fixed when the level loads), and Kindled Souls only chains through enemies that are already hurt, because its blast falls off to half at the edge. Mud and whirlpools only matter on the ground, where the enemies are.

**Tuning:** press F1 and open the **Spells** tab (Movement and, in the combat run, Enemies and Run have their own tabs). Every spell has its own group there, cooldown included, and changes apply while you play. "Copy .tres" copies the changes in the format of `spells/spell_default.tres`, which holds the defaults.

### Balance at a glance

- 21 spells: 11 movement (9 active, 2 passive) and 10 attack (8 active, 2 passive).
- Every possible kit gets at least 2 active movement spells and at least 3 active attacks. A test checks this for all 15 kits.
- What each element is for: **Fire** explodes and burns. **Water** pushes, pulls, slows and slides. **Ground** slams, builds and burrows. **Air** is the movement element: all its spells move you. **Light** is beams, speed and decoys. **Dark** is gravity, teleporting and chain reactions.

## Decisions for you

1. **Should order matter?** This list uses ingredients only. The options:
   - *Ingredients* (this list): order does not matter, and a pair can use either element twice. Easiest to learn; 21 spells cover every kit.
   - *Ratios*: amounts matter, so Fire, Fire, Air and Fire, Air, Air are different spells. 36 spells; more depth, more to learn.
   - *Exact codes*, like Helldivers: each spell has one exact sequence and every other sequence does nothing. Memorizing is the skill; only hand-picked codes work.
2. **Three different elements** (for example Fire, Water, Air) currently fizzle. They could become 20 rare "ultimate" spells later.
3. **Passives:** one slot (one hand, two hands), or as many as you put on the hotbar? Both are playable now.
4. **Limits:** now that your spell stays in hand, typing is no longer the limit, so each spell has a cooldown (tunable). Is a cooldown per spell right, or would a shared mana bar feel better?
5. **Kit size:** 4 is assumed from the 1 to 4 digits.

## The prototypes

Two settings, switched separately, in the Esc menu or with **F2** (typing) and **F5** (slots). Any typing works with any slot layout.

### How you type a code

| Typing | How it works | Movement while crafting |
| --- | --- | --- |
| **Menu first** (default) | The menu key (Q) opens the mix menu, which lists every spell your kit makes and the keys for it. Press 3 element keys, then click to craft; the menu closes. The menu key again closes it without casting. With the menu closed, element keys do nothing and a click casts the spell you have ready. | Full, and you can aim while the menu is open. |
| **Keys always live** | Element keys type at any time; a recipe list appears while you type. The menu key shows or hides the recipe list and keeps the code. The code waits for the click with no time limit, so you can aim first. | Full. |
| **Radial** | Hold Tab and flick the mouse toward an element. Each pick opens the next wheel further out in that direction, and every direction is labeled with the spell it leads to, or with its element while it could still lead to more than one. Directions that would make nothing cannot be picked. The third pick closes the wheel. Let go of Tab when the label says what you want: the wheel closes and the code stays, then click to craft. Tapping Tab clears the code. | Full, but the mouse cannot turn you while the wheel is open. |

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

`tests/test_runner.gd` has 37 spell tests and 7 swarm tests alongside the 30 movement tests.

- **Crafting:** the table has one pure spell per element and one spell per pair; codes need exactly three presses and ignore order; a pair works with either element twice; recipes list as 1 1 1 and 1 1 2; every one of the 15 kits keeps the balance promise above.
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
| `spells/spell_crafter.gd` | Your kit, the code being typed, the slots (hands, passive, hotbar), cooldowns and which passives are on. Reads input for the live typing and slot layout and reports a cast. |
| `player/player.gd` | Carries out every spell that moves you, under "Spells": the GRAPPLE and BURROW states, the teleport, Quake's slam, Updraft, Blast Jump, Steam Jet, Meteor Dive, Stone Spring's launch and Flash Step (a dash in the BLINK state). Also Slipstream's slides and Mirage's extra charge. Casts arrive in the `InputFrame` like any other button, so tests use the same path. |
| `spells/spell_combat.gd` | Carries out the attacks (Fireball, Tidal Wave, Sunlance, Black Hole, Quagmire, Undertow, Crystal Sentry, Quake's blast) and what the movement spells hit or leave behind: their explosions, Steam Jet's exhaust, Stone Spring's pillar, Burrow's burst and Flash Step's cut. Hits go to the swarm when the level has one. |
| `spells/spell_passives.gd` | Radiant Aura, Kindled Souls, Slipstream's knock-aside and Mirage's decoys. |
| `spells/spell_settings.gd`, `spells/spell_default.tres` | Every spell's numbers, cooldowns included: the Spells tab of the F1 panel, and its defaults. |
| `ui/spell_hud.gd` | The mix menu, the radial's wheels, the code strip by the crosshair, the kit bar and the slots (hands or hotbar). |
| `spells/spell_fx.gd`, `audio/spell_audio.gd` | The tether, the aim markers, the teleport bursts, Updraft's wind, Meteor Dive's trail and Burrow's dirt, and synthesized sounds for every spell. |
| `core/game_settings.gd` | Saves the live typing, slot layout, kit and key bindings; rebuilds the input map from your bindings, and takes right click off blink with two hands. |
| `ui/pause_menu.gd` | The typing, slots and kit pickers in the Esc menu. |
| `ui/controls_menu.gd` | The Controls list in the Esc menu, for rebinding keys. |
| `tools/setup_input_map.gd` | Writes the default bindings into `project.godot`. |
