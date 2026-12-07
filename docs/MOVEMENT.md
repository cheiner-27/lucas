# Movement prototype

A first-person movement playground for the wizard roguelite: a surf map in the sky, in the spirit of Counter-Strike surf maps, with a seven-ring time trial. Everything here exists to answer one question: does moving feel good?

## Run it

1. Install [Godot 4.7.2](https://godotengine.org/download) (the standard build; the .NET build is not needed).
2. Open `game/project.godot` in the editor and press **F5**. Or from a terminal: `godot --path game`.
   On a fresh clone, run `godot --headless --path game --import` once before using the terminal. Godot keeps its class and import cache in `game/.godot/`, which is not in git, and opening the editor builds it for you.
3. Click the window to capture the mouse.

## Controls

| Input | Action |
| --- | --- |
| WASD or arrows, mouse | Move, look |
| Space | Jump. Press again in the air to double jump |
| Shift | Sprint (hold, toggle or always on: Esc menu) |
| Ctrl or C | Crouch. Slide when you are moving fast |
| E, right mouse or mouse button 4 | Blink (2 charges). Right mouse casts your right hand instead in the two hands spell layout |
| Left click, right click, Q, Tab, 1 to 4, Z X F G, mouse wheel | Spell crafting, depending on the input and slot layout: see [SPELLS.md](SPELLS.md) |
| F2, F5 | Switch how spells are typed, and how they are kept |
| Jump at a rune-marked blue wall, hold W | Wall run. Jump again to wall jump |
| Jump at a ledge, hold W | Mantle. Low ledges are vaulted just by running into them |
| R | Restart the run |
| Esc | Pause menu: player settings, spell kit, Controls (rebind any keyboard or mouse key), and the switch to the combat run ([SWARM.md](SWARM.md)) |
| F1 | Live tuning panel: Movement, Spells and (in the combat run) Enemies and Run tabs |
| H | Show or hide the help panel |
| F3 | Debug readout |
| F4 | Slow motion: 1x, 0.5x, 0.25x |
| Gamepad | Left stick move, right stick look, A jump, B crouch, RB blink, L3 sprint, Y restart, Start pause |

In the web build the slide is on C only, because Ctrl+W closes the browser tab and a page cannot stop it.

## The moves

Numbers are the defaults in `game/player/movement_default.tres`.

| Move | How it works | Main knobs |
| --- | --- | --- |
| Run and sprint | Running is 8.5 m/s, sprinting 12 m/s while your input is within 50° of forward. Speed above your target bleeds off slowly (7 m/s²) instead of snapping back, so speed from a slide, blink or fall carries into the next move. | `run_speed`, `sprint_speed`, `overspeed_decel` |
| Jump | 1.4 m high. Falling uses 1.3x gravity for a snappier arc. You can still jump 0.12 s after leaving a ledge (coyote time), and a jump pressed up to 0.13 s before landing fires on landing (jump buffer). | `jump_height`, `fall_gravity_multiplier`, `coyote_time`, `jump_buffer_time` |
| Double jump | 1.2 m. It redirects your momentum toward your input (85%), at 10 m/s at least, so it doubles as an air dodge. The camera does not kick on it. | `double_jump_height`, `double_jump_redirect`, `double_jump_speed`, `air_jumps` |
| Air strafing | Source-style, as in Half-Life 2 or Counter-Strike: only the part of your velocity along your input is pushed, and only up to 0.57 m/s. Holding W adds nothing once you are moving. Hold A or D and turn the mouse the same way, and every tick adds speed at right angles to your motion, so you curve and speed up; hop on each landing (the jump buffer makes that easy) to keep it. There is no speed cap. Raise the cap for more direct air control. | `air_strafe_accel`, `air_strafe_cap` |
| Surf | Slopes steeper than 50° can't be stood on. Land on one and you slide along its face: the part of your velocity into the ramp is taken away and the rest is kept, so gravity down the face turns into speed along it. Hold A or D toward the ramp and steer with the mouse to stay on it. While you touch a surf slope (and for 0.1 s after) air acceleration is 60 instead of 10, like the raised air acceleration of surf servers, so you can hold on even after a hard landing. | `surf_accel`, `air_strafe_cap` |
| Slide | Crouch above 6.5 m/s. You get a 3.5 m/s boost (once per 0.9 s, capped at 15.5 m/s), and for the first 0.75 s there is no friction. Slopes pull you at 1.6x gravity, so downhill slides build real speed. Jumping out keeps it. Crouch while landing, or within 0.2 s after, and the slide starts from the speed you landed with and always gets the boost, so slide hops keep their speed. | `slide_boost`, `slide_friction`, `slide_glide_time`, `slide_land_window`, `slide_slope_gravity` |
| Wall run | Jump at a wall marked with glowing runes and hold forward. You run at 13 m/s for up to 1.7 s on a flat-then-sagging arc. A wall jump pushes 7 m/s off the wall and 8 m/s up, bent halfway toward where you look. You cannot re-run the wall you just left until you touch the ground or another wall. | `wallrun_speed`, `wallrun_duration`, `walljump_push`, `walljump_look_influence` |
| Blink | A 9 m dash over 0.12 s. Two charges, 1.8 s to refill each. You leave it at 15 m/s or your previous speed, whichever is faster. Look up to 40° to blink onto ledges; it stops at walls. | `blink_distance`, `blink_charges`, `blink_recharge_time`, `blink_exit_speed` |
| Mantle and vault | Jump at a ledge up to 2.4 m above your feet while holding forward to climb it. Ledges up to 1.25 m are vaulted just by running into them, and curbs up to 0.45 m are stepped over without breaking stride. The climb is paid for out of your speed: the potential energy of the height you mount comes off your kinetic energy. Rising speed pays first, since your jump would carry you up that far anyway; what it can't cover comes off your forward speed, and a mantle never adds speed: speed out² = speed in² - (2 × gravity × height - rising speed²). From a sprint (12 m/s), jumping into a ledge leaves about 11.7 m/s at 1.5 m, 10.6 at 2 m and 9.6 at 2.4 m; double jump into a tall one to keep more. Vaulting without a jump, or grabbing the ledge on the way down after jumping too early, costs more: a 1 m vault leaves about 9.8 m/s. If a wall stopped you in the last 0.35 s, the mantle uses your speed from before the bump. | `mantle_max_height`, `vault_max_height`, `step_height`, `mantle_climb_cost` |

## The feel layer

The player script only moves the body. Everything you see and hear listens to its signals:

- **Camera** (`player/camera_rig.gd`): follows the interpolated body every rendered frame and applies mouse look per frame, so it is smooth at any refresh rate with no added input lag. Adds a speed FOV boost (up to +14° at 20 m/s), a blink FOV kick, a smaller kick on wall jumps (none on double jumps), wall-run tilt, strafe tilt, head bob, a landing dip and trauma-based shake.
- **Staff** (`player/viewmodel.gd`): sways behind your look, bobs with your steps and poses for each state. The motes orbiting the crystal are your blink charges.
- **Screen** (`ui/screen_fx.gd`, `fx/screen_fx.gdshader`): speed lines and vignette that grow with speed, and a radial blur with chromatic split during a blink.
- **Sound** (`audio/movement_audio.gd`): all synthesized at startup. Footsteps, jumps, landings, blink, mantle, wind that rises with speed, slide and wall-run loops, and ring chimes that climb a pentatonic scale through a clean run. The wind, slide and wall-run loops sit under the footsteps: at full, -38, -36 and -36 LUFS against -28 for a full-strength footstep (ITU-R BS.1770 loudness).
- **HUD** (`ui/hud.gd`): run timer and splits against your best, a waypoint to the next ring, a speed meter with run and sprint marks, blink charge arcs around the crosshair and a double-jump chevron.

## Tuning

- **In game:** press F1. The Movement tab gives every value in `MovementSettings` a slider, grouped like the inspector, and changes apply while you keep running. Names turn gold when they differ from the defaults. **Copy .tres** puts the tab's changed values on the clipboard; paste them over `game/player/movement_default.tres` to keep them. The Spells tab (and the Enemies and Run tabs in the combat run) works the same way with its own defaults file.
- **In the editor:** open `game/player/movement_default.tres` in the inspector. Every field has a tooltip.
- **Player settings** (Esc): mouse sensitivity in degrees per mouse count (0.07 matches Source games at 3.2), FOV, gamepad look speed, head bob, screen shake, invert Y, speed lines and sprint mode. Saved to `user://settings.cfg`.

After a tuning change, run the tests below.

## The time trial

The hub has three practice pieces: a small surf ramp, angled walls to wall run, and a kicker. Then the course, ring by ring (a STAGE ring is a warp gate to the next stage):

| Ring | Where it is |
| --- | --- |
| START | The hub's north edge: drop off it onto the long ramp, a 240 m surf ramp (stage 1). |
| STAGE 2 | At the end of the long ramp. Stage 2 is a zigzag of four ramps, each turning. |
| STAGE 3 | At the end of the zigzag. Stage 3 is wall running: |
| CANYON | a straight canyon to the first platform, |
| LEAN | then walls leaning out, on a bend, |
| STAGE 4 | then a funnel of overhanging walls, with the warp on the last platform. |
| FINISH | Slide the big drop, hit the kicker and fly the gap. A portal on the finish island takes you back to the hub. |

The HUD shows splits against your best run, which is saved to `user://records.cfg`. Fall and you respawn at the last ring you passed; R restarts at any time.

## Tests

From the repository root (after the one-time `--import` above, on a fresh clone):

```sh
# 83 tests: 33 movement tests in tiny generated arenas, driven by scripted
# input, then 37 spell tests (see SPELLS.md), 11 swarm tests and 2 for the
# combat run (see SWARM.md)
godot --headless --path game --fixed-fps 120 res://tests/test_runner.tscn
godot --headless --path game --fixed-fps 120 res://tests/test_runner.tscn -- --only=wall
```

The movement tests cover run and sprint speed, jump height, double jump, coyote time, jump buffer, bunny hops keeping momentum, holding forward in the air adding nothing, air strafing building speed, kickers launching you, surfing a ramp, holding onto a ramp after a hard landing, wall run, wall jump, the same-wall block, wall-run chains, blink distance, blink stopping at walls, blink recharge, upward blink, mantle, vault, mantles paying for the climb (matching the energy rule: jumping into the ledge keeps most of the speed, grabbing it on the way down costs more), a mantle after a wall bump keeping the speed from before it, step-up, slide, downhill slide, slide jump, slides gliding without friction at first, landing slides keeping the landing speed and getting the boost inside its cooldown, crouching under a ceiling, and a random-input fuzz test that checks you never clip out of the arena.

## Recording a video

Godot's movie maker records whatever you play:

```sh
godot --path game --resolution 1280x720 --fixed-fps 60 --write-movie demo.avi
ffmpeg -i demo.avi -c:v libx264 -crf 20 -pix_fmt yuv420p -c:a aac demo.mp4
```

## The level

`game/level/playground.tscn` is generated from greybox boxes by `game/tools/build_level.gd`; edit the script, then regenerate:

```sh
godot --headless --path game --script res://tools/build_level.gd
```

`game/tools/shots.gd` renders screenshots of preset views (`-- --out=DIR --only=overview,zigzag`).

## Web build

`python3 game/tools/build_web.py --godot /path/to/godot` exports the `Web` preset (it needs the Godot 4.7.2 export templates) into `build/web` and gzips the 40 MB engine to about 10 MB. The custom shell in `game/web/shell.html` draws the loading screen and unpacks the engine in the browser. Losing the mouse (Esc in a browser) pauses the game.

## Linux build

`python3 game/tools/build_linux.py --godot /path/to/godot-4.7.2` exports the `Linux` preset into `build/linux`: one 74 MB x86_64 file with the game data inside, so nobody needs Godot to play it. It then packs that file with `game/tools/linux_readme.txt` (run instructions and controls) into `wizard-movement-prototype-linux-x86_64.tar.xz`, about 20 MB. The archive marks the game as executable; a file copied straight off Windows would lose that.

- **Templates.** It needs `linux_release.x86_64` and `version.txt` from the official Godot 4.7.2 export templates (`.tpz` on the GitHub release; check it against `SHA512-SUMS.txt` from the same release), in `%APPDATA%/Godot/export_templates/4.7.2.stable/` on Windows. The Godot 4.5.1 .NET editor would need its own matching templates to use this preset.
- **What it runs on.** 64-bit x86 Linux with glibc 2.28 or newer. Forward+ needs Vulkan; without it the game switches to OpenGL by itself.
- **Checking a build.** The build includes `tests/` and `tools/` so the shipped file can be tested. Official templates refuse a scene path on the command line, so put an `override.cfg` next to the binary instead:

  ```ini
  [application]
  run/main_scene="res://tests/test_runner.tscn"
  ```

  Then run `./wizard-movement-prototype.x86_64 --headless --fixed-fps 120`, and delete `override.cfg` afterwards. Checked in Docker on Ubuntu 24.04 and Debian 10: the tests pass. On Ubuntu, under a virtual display with Mesa's software drivers, the window rendered with Vulkan, with forced OpenGL, and with no Vulkan driver (the automatic switch).

## Windows build

`python game/tools/build_windows.py --godot /path/to/godot-4.7.2` exports the `Windows` preset into `build/windows`: one .exe with the game data inside. It then zips that file with `game/tools/windows_readme.txt` (run instructions and controls) into `wizard-movement-prototype-windows-x86_64.zip`.

- **Templates.** It needs `windows_release_x86_64.exe` and `version.txt` from the same official Godot 4.7.2 export templates, in the same folder as the Linux ones.
- **Icon and signing.** The .exe keeps Godot's icon and file details (changing them needs rcedit, which the preset leaves off) and is not signed, so Windows SmartScreen asks first: "More info", then "Run anyway". The readme says so.
- **Checking a build.** The same `override.cfg` trick works: put it next to the .exe, run `wizard-movement-prototype.exe --headless --fixed-fps 120`, then delete it.

## Code map

| Path | What it is |
| --- | --- |
| `core/input_frame.gd` | One physics tick of input. Devices and tests both produce these. |
| `core/game_settings.gd` | Player preferences (autoload). |
| `player/player.gd` | The movement state machine: GROUND, AIR, WALL_RUN, SLIDE, BLINK, MANTLE, GRAPPLE for the Void Tether spell, and BURROW for Burrow. `simulate(frame, delta)` advances one tick. |
| `player/movement_settings.gd` | Every movement number, with ranges and tooltips. |
| `player/camera_rig.gd`, `player/viewmodel.gd` | Camera feel and the staff. |
| `level/time_trial.gd` | Rings, splits, checkpoints, records. |
| `spells/` | Spell crafting and the built spells: see [SPELLS.md](SPELLS.md). |
| `enemies/`, `run/`, `level/arena.gd`, `level/spiral_layout.gd`, `arena.tscn` | The combat run: see [SWARM.md](SWARM.md). |
| `ui/`, `fx/`, `audio/` | HUD, menus, tuning panel, shaders, synthesized sound. |
| `tools/` | Level builder, screenshots, web, Linux and Windows builds, input map setup. |
| `tests/` | Unit tests and the swarm benchmark. |
