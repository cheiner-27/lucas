# lucas

A wizard bullet heaven with slick movement: a first-person roguelite where you buildcraft spells across five schools of magic and clear screens full of enemies, moving like Mirror's Edge.

This repository currently holds the **movement prototype**: a sky-island playground with a nine-ring time trial built around sprinting, sliding, wall running, double jumping, blinking and mantling. It is made in **Godot 4.7** (why: [docs/ENGINE.md](docs/ENGINE.md)).

## Play it

1. Install [Godot 4.7.2](https://godotengine.org/download) (standard build).
2. Open `game/project.godot` and press **F5**.
3. Click to capture the mouse. WASD, Space, Shift, Ctrl or C, and E or right mouse to blink. F1 opens live movement tuning.

Controls, every move, tuning and tests: [docs/MOVEMENT.md](docs/MOVEMENT.md).

## Check it

```sh
godot --headless --path game --import                                       # once per fresh clone (the editor does this for you)
godot --headless --path game --fixed-fps 120 res://tests/test_runner.tscn   # 23 movement tests
godot --headless --path game --fixed-fps 120 res://tests/course_run.tscn    # a bot runs the whole course
```

## Layout

```
game/      Godot project (player, level, UI, audio, shaders, tests, tools)
docs/      Engine decision and movement guide
build/     Export output (ignored by git)
```
