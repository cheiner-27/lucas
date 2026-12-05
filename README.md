# lucas

A wizard bullet heaven with slick movement: a first-person roguelite where you buildcraft spells across five schools of magic and clear screens full of enemies, moving like Mirror's Edge.

This repository currently holds the **movement prototype**: a sky-island playground with a nine-ring time trial built around sprinting, sliding, wall running, double jumping, blinking and mantling. On top of it sit three **spell crafting input prototypes**, and a proposed spell list for review whose 21 spells all work, from a grapple and a teleport to whirlpools, turrets and chain explosions ([docs/SPELLS.md](docs/SPELLS.md)). A **swarm sandbox** puts hundreds of enemies in an arena to see how the game runs with them ([docs/SWARM.md](docs/SWARM.md)). It is made in **Godot 4.7** (why: [docs/ENGINE.md](docs/ENGINE.md)) and also runs on Godot 4.5.

## Play it

1. Install [Godot 4.7.2](https://godotengine.org/download) (standard build).
2. Open `game/project.godot` and press **F5**.
3. Click to capture the mouse. WASD, Space, Shift, Ctrl or C, and E to blink. F1 opens live tuning. Spells: the keys are shown at the bottom left, F2 switches between the three crafting prototypes, and Esc picks your kit. The Esc menu also switches between the time trial and the swarm sandbox.

Controls, every move, tuning and tests: [docs/MOVEMENT.md](docs/MOVEMENT.md). Spell crafting: [docs/SPELLS.md](docs/SPELLS.md). Swarm sandbox and performance: [docs/SWARM.md](docs/SWARM.md).

## Check it

```sh
godot --headless --path game --import                                       # once per fresh clone (the editor does this for you)
godot --headless --path game --fixed-fps 120 res://tests/test_runner.tscn   # 71 movement, spell and swarm tests
godot --headless --path game --fixed-fps 120 res://tests/course_run.tscn    # a bot runs the whole course
godot --headless --path game --fixed-fps 120 res://tests/swarm_bench.tscn   # what 100 to 2000 enemies cost
```

Every function stays at or under cyclomatic complexity 12 and cognitive complexity 18. In Claude Code sessions a hook checks this on each commit and push ([CLAUDE.md](CLAUDE.md)).

## Layout

```
game/      Godot project (player, spells, enemies, levels, UI, audio, shaders, tests, tools)
docs/      Engine decision, movement guide, spell crafting and the swarm sandbox
build/     Export output (ignored by git)
```
