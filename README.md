# lucas

A wizard bullet heaven with slick movement: a first-person roguelite where you buildcraft spells across five schools of magic and clear screens full of enemies, moving like Mirror's Edge.

This repository currently holds the **movement prototype**: a surf map in the sky, with a hub of practice pieces and four stages of surf ramps, angled walls and drops timed as one run, built around surfing, sprinting, sliding, wall running, double jumping, blinking and mantling. On top of it sit **spell crafting prototypes** (three ways to type a spell and three ways to keep them), and a list of 56 spells, one for every three-element code, that all work: from a grapple and a teleport to leviathans, lava walls and homing missiles ([docs/SPELLS.md](docs/SPELLS.md)). A **combat run** is a first cut of the core loop: three stages on one health bar, surviving 60 seconds in an arena, racing down a spiral hallway, then killing 120 enemies, with enemies that jump, climb and drop to reach you ([docs/SWARM.md](docs/SWARM.md)). It is made in **Godot 4.7** (why: [docs/ENGINE.md](docs/ENGINE.md)) and also runs on Godot 4.5.

## Play it

1. Install [Godot 4.7.2](https://godotengine.org/download) (standard build).
2. Open `game/project.godot` and press **F5**.
3. Click to capture the mouse. WASD, Space, Shift, Ctrl or C, and E to blink. F1 opens live tuning. Spells: the keys are shown at the bottom left, F2 and F5 switch between the crafting prototypes, Esc picks your kit, and Esc > Controls rebinds any key. The Esc menu also switches between the surf time trial and the combat run.

Playtesters without Godot: `game/tools/build_windows.py` and `game/tools/build_linux.py` make a zip or tar.xz with one runnable file and a readme ([docs/MOVEMENT.md](docs/MOVEMENT.md#windows-build)).

Controls, every move, tuning and tests: [docs/MOVEMENT.md](docs/MOVEMENT.md). Spell crafting: [docs/SPELLS.md](docs/SPELLS.md). Combat run, enemies and performance: [docs/SWARM.md](docs/SWARM.md).

## Check it

```sh
godot --headless --path game --import                                       # once per fresh clone (the editor does this for you)
godot --headless --path game --fixed-fps 120 res://tests/test_runner.tscn   # 117 movement, spell, swarm and run tests
godot --headless --path game --fixed-fps 120 res://tests/swarm_bench.tscn   # what 100 to 2000 enemies cost
```

Every function stays at or under cyclomatic complexity 12 and cognitive complexity 18. In Claude Code sessions a hook checks this on each commit and push ([CLAUDE.md](CLAUDE.md)).

## Layout

```
game/      Godot project (player, spells, enemies, levels, UI, audio, shaders, tests, tools)
docs/      Engine decision, movement guide, spell crafting and the combat run
build/     Export output (ignored by git)
```
