# lucas

A wizard bullet heaven with slick movement: a first-person roguelite where you buildcraft spells across five schools of magic and clear screens full of enemies, moving like Mirror's Edge.

This repository currently holds the **movement prototype**: a sky-island playground with a nine-ring time trial built around sprinting, sliding, wall running, double jumping, blinking and mantling. On top of it sit three **spell crafting input prototypes**, a proposed spell list for review, and two working movement spells, a grapple and an aimed teleport ([docs/SPELLS.md](docs/SPELLS.md)). It is made in **Godot 4.7** (why: [docs/ENGINE.md](docs/ENGINE.md)) and also runs on Godot 4.5.

## Play it

1. Install [Godot 4.7.2](https://godotengine.org/download) (standard build).
2. Open `game/project.godot` and press **F5**.
3. Click to capture the mouse. WASD, Space, Shift, Ctrl or C, and E to blink. F1 opens live movement tuning. Spells: the keys are shown at the bottom left, F2 switches between the three crafting prototypes, and Esc picks your kit.

Controls, every move, tuning and tests: [docs/MOVEMENT.md](docs/MOVEMENT.md). Spell crafting: [docs/SPELLS.md](docs/SPELLS.md).

## Check it

```sh
godot --headless --path game --import                                       # once per fresh clone (the editor does this for you)
godot --headless --path game --fixed-fps 120 res://tests/test_runner.tscn   # 39 movement and spell tests
godot --headless --path game --fixed-fps 120 res://tests/course_run.tscn    # a bot runs the whole course
```

## Layout

```
game/      Godot project (player, spells, level, UI, audio, shaders, tests, tools)
docs/      Engine decision, movement guide and spell crafting
build/     Export output (ignored by git)
```
