# Swarm sandbox

A walled arena where enemies spawn and chase you, to find out how the game runs with the "hundreds of enemies" the design calls for. It also gives the damage spells something to hit.

## Getting there

Press Esc in the time trial and click **Swarm sandbox** (the same button says **Time trial** to go back). You can also open `game/arena.tscn` in the editor and press F6.

| Key | What it does |
| --- | --- |
| `=` / `-` | More or fewer enemies: 0, 50, 100, 200, 300, 500, 750, 1000, 1500, 2000, 3000, 4000 |
| `K` | Clear the arena (they spawn back up to the count) |
| F1, Enemies tab | Count, spawn rate and distance, speed, health, spacing, how often they move |

The readout at the top right shows the enemy count, what the swarm costs each tick and each frame, the frame rate, kills, and how often enemies touched you. Touching does no damage yet: there is no player health.

The arena has a 16 m tower to grapple, two long walls to wall run, a ring of pillars, raised decks with ramps, and low walls to vault. Enemies can't climb, so a deck is a safe spot. That is useful for watching them, and a gap to close once enemies can reach you there.

## How the swarm works

This follows the plan in [ENGINE.md](ENGINE.md): no physics body or script per enemy. All of it is `game/enemies/enemy_swarm.gd`, in GDScript.

- **Packed arrays.** Position, velocity, health and so on for every enemy live in a handful of arrays. A dead enemy's slot is filled with the last one, so the live enemies always come first.
- **Flow field.** The arena is a grid of 2 m cells. A search outward from your cell gives every cell its walking distance to you around obstacles. Each cell's direction is the downhill slope of those distances, so paths are smooth. The search only reruns when you reach a new cell, at most every 0.3 s, and it is spread over several physics ticks so no single frame pays for it. Within 6 m enemies head straight for you.
- **Solid grid.** A finer grid of 0.5 m cells keeps enemies out of obstacles; they slide along walls.
- **Spatial hash.** Enemies are sorted by 1.5 m cell (one native sort), so each one only checks its neighbors to keep its spacing. Bodies closer than 0.8 m are also pushed straight apart, so dense crowds don't sink into each other. Spells use the same lookup for hit tests.
- **Moving in groups.** Each enemy moves 30 times a second. With 120 physics ticks a second the enemies are split into 4 groups and one group moves each tick, so the work is spread evenly. Between moves they are drawn smoothly at whatever the frame rate is.
- **What spells can do to them.** Besides blasts, beams and pulls, there are burns over time (Radiant Aura, Steam Jet, Undertow), a moving band that picks enemies up and carries them (Tidal Wave), slow zones (Quagmire's mud: the speed check is a short loop over the few zones down), and a decoy they chase instead of you (Mirage). While you are burrowed they can't touch you.
- **One draw.** A single MultiMesh draws every enemy. The script writes all of their transforms into one buffer per frame.

## How it runs

Measured on this machine: Windows 10, NVIDIA GeForce RTX 3070 Ti, Godot 4.5.1 and 4.7.2.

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

Not measured yet: enemies that attack, enemy projectiles, more than one enemy type, and co-op.

## Code map

| Path | What it is |
| --- | --- |
| `arena.tscn` | The sandbox scene: the same main.gd wiring as the time trial, plus the swarm. |
| `level/arena.gd` | Builds the arena in code from the playground's materials, and tells the swarm where it can walk. |
| `enemies/enemy_swarm.gd` | The swarm: state, flow field, spacing, drawing, and what spells can do to it: blasts, beams, pulls, burns over time, waves that carry enemies, mud that slows them, and decoys they chase instead of you. |
| `enemies/enemy_settings.gd`, `enemies/enemy_default.tres` | The Enemies tuning page and its defaults. |
| `ui/swarm_hud.gd` | The readout. |
| `tests/swarm_bench.tscn` | The benchmark: `godot --headless --path game --fixed-fps 120 res://tests/swarm_bench.tscn` (add `-- --counts=250,500` to choose). |
