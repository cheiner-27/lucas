# Combat run and swarm

A first cut of the core loop: three stages back to back on one health bar, against swarms of enemies that jump, climb and drop to get at you. It started as a sandbox to find out how the game runs with the "hundreds of enemies" the design calls for, and it gives the damage spells something to hit.

## Getting there

Press Esc in the surf time trial and click **Combat run** (the same button says **Surf time trial** to go back). You can also open `game/arena.tscn` in the editor and press F6.

## The run

| Stage | Level | Goal | Enemies |
| --- | --- | --- | --- |
| 1 SURVIVE | The arena | Stay alive for 60 seconds | 160 |
| 2 RACE TO THE BOTTOM | The spiral | Get out of the bottom within 90 seconds | 90 |
| 3 KILL | The arena | Kill 120 enemies | 220 |

You have 100 health. An enemy touching you takes 2, and after a hit nothing can hurt you for 0.5 s, so a crowd takes at most 4 a second. Clearing a stage puts up a STAGE CLEAR banner for 3 seconds, clears the enemies in a puff of smoke and gives you back 35 health. Dying, or running out of time in the race, ends the run; R (or the pause menu) starts a new one from stage 1.

The health bar is at the top left; it flashes and shakes on a hit, and the part you just lost drains away behind it. The stage and its goal (time left, or kills) are at the top middle, and the screen edges flush red when you are hurt.

Every number above is on the **Run** tab of F1, and saved in `game/run/run_default.tres`. Contact damage and how enemies get over things are on the **Enemies** tab.

| Key | What it does |
| --- | --- |
| `=` / `-` | More or fewer enemies for the rest of the stage: 0, 50, 100, 200, 300, 500, 750, 1000, 1500, 2000, 3000, 4000 |
| `K` | Clear the enemies (they spawn back up to the count) |
| F3 | The swarm readout at the top right (with the movement debug readout): enemy count, what the swarm costs each tick and each frame, the frame rate, kills, and touches |

### The arena (stages 1 and 3)

A walled arena with a 16 m tower to grapple, two long walls to wall run, a ring of pillars, raised decks with ramps, and low walls to vault. Nowhere is safe: enemies jump the low walls, climb the decks, pillars and tower, and drop off ledges after you.

### The spiral (stage 2)

`level/spiral_layout.gd`: a square hallway, 9 m wide, that spirals down four laps around a solid core. Each lap drops 10 m (2.5 m along each side, flat at the corners) and is the ceiling of the one below, so the only way down is along it. You start in a dead end at the top and leave through a gap in the outer wall at the bottom, out to a finish gate.

The core is a wall-run wall, but every side breaks the run up: a fin off the outer wall, an obstacle across the middle and a fin off the core. The middle obstacles are a barrier to vault, a slot to slide under, blocks to hop or weave through, and a row of pillars, in an order that shifts each lap. A crude scripted runner (sprint, face the next point, jump when blocked) gets down in about 41 seconds.

Enemies spawn on the floors around you, from 14 m below to 5 m above, so most of them come up the spiral at you. Any left more than 12 m above you are recycled onto the spawn ring, so the ones you outrun come back ahead of you.

## How the swarm works

This follows the plan in [ENGINE.md](ENGINE.md): no physics body or script per enemy. All of it is GDScript: `game/enemies/enemy_swarm.gd` moves and draws them, and `game/enemies/swarm_nav.gd` works out where they can go.

- **Packed arrays.** Position, velocity, health and so on for every enemy live in a handful of arrays. A dead enemy's slot is filled with the last one, so the live enemies always come first.
- **A map of floors.** The level's box colliders are rasterized into columns 0.5 m square, each holding the floors stacked in it (a floor needs 1.3 m of headroom) and the ceiling above each. Boxes are grown sideways by an enemy's radius first, so enemies keep clear of walls by testing a single point. This is what lets the spiral's laps sit on top of each other.
- **Getting over things.** Patches of floor that connect at walking height are grouped into nodes (per 2 m column in the arena, 1 m in the spiral), and nodes are linked by the ways an enemy can move between them: walk (steps up to 0.6 m), drop off a ledge, jump a wall up to 2.2 m, or climb one up to 20 m at 3.5 m/s. Each link costs the time it takes, so a long walk round can beat a slow climb.
- **Flow field.** A search outward from your node gives every node its travel time to you (Dijkstra with a bucket queue, one bucket per twentieth of a second). Each node's direction is the time-weighted downhill slope to its walkable neighbors, so paths are smooth; where the quickest way is up, it points straight at the wall to jump or climb. The search only reruns when you reach a new node, at most every 0.3 s, and it is spread over several physics ticks so no single frame pays for it. Within 6 m, on about your level, enemies head straight for you.
- **Moving.** On the ground an enemy steers along the field, steps up and down small rises, and is stopped by walls on the axis it hits them. At a wall the field says to go up it jumps (low walls) or climbs (high ones); off a ledge it falls with gravity. Enemies falling out of the level are removed.
- **Spatial hash.** Enemies are sorted by 1.5 m cell (one native sort), so each one only checks its neighbors to keep its spacing; ones more than a body's height above or below don't count. Bodies closer than 0.8 m are also pushed straight apart, so dense crowds don't sink into each other. Spells use the same lookup for hit tests.
- **Moving in groups.** Each enemy moves 30 times a second. With 120 physics ticks a second the enemies are split into 4 groups and one group moves each tick, so the work is spread evenly. Between moves they are drawn smoothly at whatever the frame rate is.
- **What spells can do to them.** Besides blasts, beams and pulls, there are burns in an area (Steam Jet, Life Drain, Firestorm, Rip Current), a moving band that picks enemies up and carries them (Tidal Wave), slow zones (Quicksand: the speed check is a short loop over the few zones down), a decoy they chase instead of you (Decoy), and walls they can't walk through (Obsidian Wall: also a short loop, only while one stands). Spells can also find enemies in a sphere, a cone or along a line and then change each one: stun or freeze it, make it flee, oil it, put damage over time on it (poison, burning, a Parasite), throw it, or lift and hold it in the air (Crush). Those statuses tick in one pass over the enemies, skipped while none are running. During Void Form every enemy wanders instead of chasing, and while you are burrowed, rolling or ethereal they can't touch you; with Diamond Skin an enemy that reaches you is knocked back instead.
- **One draw.** A single MultiMesh draws every enemy. The script writes all of their transforms into one buffer per frame.

The map of floors takes about a third of a second to build for each layout, so the run builds both when it loads and reuses them.

## How it runs

Measured on this machine: Windows 10, NVIDIA GeForce RTX 3070 Ti, Godot 4.5.1 and 4.7.2, before enemies could jump, climb and drop (they walked a flat grid then). See [Since 3D navigation](#since-3d-navigation) for what that changed.

### Scripts and physics only

`tests/swarm_bench.tscn`, headless, with the wizard sprinting laps so enemies chase and the flow field keeps rebuilding. A tick here is one physics tick plus one frame. Godot 4.5.1:

| Enemies | Movement per tick | Draw buffer per frame | Flow field rebuild (spread over ticks) | Whole tick, average | Whole tick, worst |
| --- | --- | --- | --- | --- | --- |
| 100 | 0.07 ms | 0.11 ms | 5.5 ms | 1.0 ms | 2.5 ms |
| 250 | 0.20 ms | 0.25 ms | 5.6 ms | 1.3 ms | 2.9 ms |
| 500 | 0.44 ms | 0.50 ms | 5.5 ms | 1.9 ms | 3.4 ms |
| 1000 | 1.19 ms | 0.98 ms | 5.4 ms | 3.2 ms | 5.1 ms |
| 2000 | 2.59 ms | 1.87 ms | 5.3 ms | 5.6 ms | 8.0 ms |

Godot 4.7.2 came out 5 to 10% faster across the board.

### With the GPU

A real window with vsync off. The enemies chase a marker in the middle of the arena while the camera watches from the south deck, so every one of them is on screen. Godot 4.5.1:

| Enemies | Frames per second | Frame time |
| --- | --- | --- |
| 250 | about 600 | 1.7 ms |
| 500 | about 470 | 2.1 ms |
| 1000 | about 315 | 3.2 ms |
| 2000 | about 98 | 10.2 ms |

### What this means

- **Hundreds are easy.** 500 enemies cost about 2 ms a frame in total, and 1000 about 3 ms: comfortably inside a 144 Hz frame (6.9 ms), with the frame rate in the hundreds.
- **2000 is where GDScript starts to hurt.** The cost is the movement loop (each enemy checking its neighbors) once the crowd gets dense, not the GPU. Two thousand enemies piled around one spot took about 5 ms a tick in the sandbox readout, against 2.6 ms in the benchmark where they are spread out.
- **The flow field costs the same at any count.** It is about 5 ms of work per rebuild, spread over several ticks, at most about three times a second.
- **The next step if the design wants thousands:** port the movement loop (and maybe the draw buffer fill) to C# or a GDExtension, as ENGINE.md planned. Everything else can stay as it is. Your Godot 4.5.1 install is the .NET build, so C# is already available there.

### Since 3D navigation

Not yet measured on the Windows machine. In a Linux cloud container (no GPU, Godot 4.7.2), the same benchmark before and after:

| Enemies | Movement per tick | Path rebuild (spread over ticks) | Whole tick, average |
| --- | --- | --- | --- |
| 250 | 0.24 → 0.43 ms | 5.7 → 10.8 ms | 1.36 → 1.71 ms |
| 1000 | 1.25 → 1.91 ms | 5.3 → 10.8 ms | 3.04 → 3.71 ms |

Moving costs about half as much again, for the floor lookups, jumping and climbing, and a path rebuild about twice as much work, still spread over ticks. The run uses at most 220 enemies, well inside the budget.

Not measured yet: enemy projectiles, more than one enemy type, and co-op.

## Code map

| Path | What it is |
| --- | --- |
| `arena.tscn` | The run's scene: the same main.gd wiring as the time trial, plus the swarm, health and the run. |
| `run/run_director.gd` | The stages, their goals, clearing, failing and restarting. |
| `run/run_settings.gd`, `run/run_default.tres` | The Run tuning page and its defaults. |
| `player/player_health.gd` | Health, and the break after a hit. |
| `level/arena.gd` | Builds either layout in code from the playground's materials: the arena, or the spiral (`level/spiral_layout.gd`). |
| `enemies/swarm_nav.gd` | The map of floors, the links between them, and the flow field. |
| `enemies/enemy_swarm.gd` | The swarm: state, moving, spacing, spawning, drawing, and what spells can do to it: blasts, beams, pulls, burns, waves that carry enemies, zones that slow them, decoys, walls, and per-enemy statuses (stun, flee, oil, damage over time, lifted). |
| `enemies/enemy_settings.gd`, `enemies/enemy_default.tres` | The Enemies tuning page and its defaults. |
| `ui/run_hud.gd`, `ui/swarm_hud.gd` | The health bar, stage and banners; the swarm readout. |
| `tests/swarm_bench.tscn` | The benchmark: `godot --headless --path game --fixed-fps 120 res://tests/swarm_bench.tscn` (add `-- --counts=250,500` to choose). |
