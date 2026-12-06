class_name MovementSettings
extends Resource
## Every number that shapes how the wizard moves.
##
## Edit res://player/movement_default.tres in the inspector, or press F1 in game
## to tune live. Units are meters, seconds and degrees.

@export_group("Ground")
## Default movement speed. This game is fast: "run" is the baseline, not walking.
@export_range(1.0, 25.0, 0.1, "suffix:m/s") var run_speed := 8.5
@export_range(1.0, 30.0, 0.1, "suffix:m/s") var sprint_speed := 12.0
## Sprint only counts when the input points within this angle of forward.
@export_range(10.0, 90.0, 1.0, "suffix:°") var sprint_max_angle := 50.0
@export_range(1.0, 10.0, 0.1, "suffix:m/s") var crouch_speed := 4.5
## How fast you reach target speed. High = snappy, low = floaty.
@export_range(5.0, 250.0, 1.0, "suffix:m/s²") var ground_accel := 80.0
@export_range(5.0, 250.0, 1.0, "suffix:m/s²") var ground_decel := 60.0
## When you carry extra momentum (blink, slide, falls), speed bleeds back to
## the target this slowly instead of snapping. This is what makes chaining feel good.
@export_range(0.0, 60.0, 0.5, "suffix:m/s²") var overspeed_decel := 7.0
## How fast you can steer while above target speed (per second).
@export_range(0.5, 30.0, 0.5) var overspeed_turn_rate := 8.0
## Ledges up to this height are climbed instantly while walking.
@export_range(0.0, 0.8, 0.01, "suffix:m") var step_height := 0.45

@export_group("Jump and air")
@export_range(1.0, 80.0, 0.5, "suffix:m/s²") var gravity := 24.0
## Extra gravity while falling gives a snappier arc than a pure parabola.
@export_range(1.0, 3.0, 0.05) var fall_gravity_multiplier := 1.3
@export_range(5.0, 100.0, 1.0, "suffix:m/s") var max_fall_speed := 45.0
@export_range(0.2, 5.0, 0.05, "suffix:m") var jump_height := 1.4
@export_range(0.0, 5.0, 0.05, "suffix:m") var double_jump_height := 1.2
@export_range(0, 3, 1) var air_jumps := 1
## 0 keeps your momentum direction on a double jump, 1 snaps it to your input.
@export_range(0.0, 1.0, 0.05) var double_jump_redirect := 0.85
## A double jump with a direction held sends you that way at least this fast.
@export_range(0.0, 30.0, 0.1, "suffix:m/s") var double_jump_speed := 10.0
## Source-style air strafing (Half-Life 2, Counter-Strike): how hard your
## input pushes you in the air, like Source's sv_airaccelerate.
@export_range(0.0, 100.0, 0.5) var air_strafe_accel := 10.0
## Only the part of your velocity along your input that is below this gets
## pushed. It is tiny, so holding forward adds nothing once you are moving,
## while strafing and turning with it adds speed every tick. Source uses 30
## units/s (about 0.76 m/s at its player scale, 1 unit to the inch) at 66
## ticks a second; 0.57 gives the same speed gain at this game's 120. Raise
## it for more direct air control.
@export_range(0.0, 20.0, 0.01, "suffix:m/s") var air_strafe_cap := 0.57
## Air acceleration while you are touching a surf ramp (a slope too steep to
## stand on), like the high sv_airaccelerate of Source surf servers: holding
## the strafe key into the ramp cancels the slide down its face in a few
## ticks, so you stick to it, even after a hard landing.
@export_range(0.0, 300.0, 1.0) var surf_accel := 60.0
## Grace period to still jump after running off a ledge.
@export_range(0.0, 0.4, 0.01, "suffix:s") var coyote_time := 0.12
## A jump pressed this long before landing still fires on landing.
@export_range(0.0, 0.4, 0.01, "suffix:s") var jump_buffer_time := 0.13

@export_group("Slide")
@export_range(1.0, 20.0, 0.1, "suffix:m/s") var slide_start_speed := 6.5
## Speed added when a slide starts (once per cooldown).
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var slide_boost := 3.5
@export_range(5.0, 30.0, 0.5, "suffix:m/s") var slide_boost_max_speed := 15.5
@export_range(0.0, 5.0, 0.05, "suffix:s") var slide_boost_cooldown := 0.9
@export_range(0.0, 40.0, 0.5, "suffix:m/s²") var slide_friction := 5.0
## For this long after a slide starts there is no friction, so it carries
## its full speed, boost included, before slowing down.
@export_range(0.0, 3.0, 0.05, "suffix:s") var slide_glide_time := 0.75
## Crouch this soon after landing and the slide starts from the speed you
## landed with (what the ground bled off meanwhile comes back) and gets the
## boost even inside its cooldown, so slide-hop chains keep it.
@export_range(0.0, 0.5, 0.01, "suffix:s") var slide_land_window := 0.2
## How strongly slopes pull you along while sliding (1 = real gravity).
## Above 1 so downhill slides feel like a real speed boost.
@export_range(0.0, 3.0, 0.05) var slide_slope_gravity := 1.6
@export_range(0.0, 20.0, 0.1) var slide_steer := 2.5
@export_range(5.0, 50.0, 0.5, "suffix:m/s") var slide_max_speed := 28.0
@export_range(0.5, 10.0, 0.1, "suffix:m/s") var slide_end_speed := 4.5

@export_group("Wall run")
@export_range(1.0, 25.0, 0.1, "suffix:m/s") var wallrun_speed := 13.0
@export_range(0.0, 15.0, 0.1, "suffix:m/s") var wallrun_min_speed := 5.0
@export_range(0.0, 100.0, 1.0, "suffix:m/s²") var wallrun_accel := 25.0
@export_range(0.0, 60.0, 1.0, "suffix:m/s²") var wallrun_decel := 12.0
@export_range(0.2, 5.0, 0.05, "suffix:s") var wallrun_duration := 1.7
## Gravity scale at the start and end of a wall run. The curve between them
## gives the classic flat-then-sagging arc.
@export_range(0.0, 1.0, 0.01) var wallrun_gravity_start := 0.0
@export_range(0.0, 1.5, 0.01) var wallrun_gravity_end := 0.85
## Vertical speed is clamped into this range when you hit the wall.
@export_range(-10.0, 10.0, 0.1, "suffix:m/s") var wallrun_entry_min_vy := 0.8
@export_range(0.0, 15.0, 0.1, "suffix:m/s") var wallrun_entry_max_vy := 4.5
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var wallrun_max_slide_speed := 5.0
## Distance from your body to a wall that still counts as touching it.
@export_range(0.05, 1.5, 0.05, "suffix:m") var wallrun_detect_distance := 0.6
@export_range(0.0, 3.0, 0.05, "suffix:m") var wallrun_min_height := 0.6
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var walljump_push := 7.0
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var walljump_up := 8.0
## How much a wall jump bends toward where you are looking.
@export_range(0.0, 1.0, 0.05) var walljump_look_influence := 0.5
@export_range(0.0, 0.5, 0.01, "suffix:s") var walljump_coyote_time := 0.18

@export_group("Blink")
@export_range(1.0, 30.0, 0.5, "suffix:m") var blink_distance := 9.0
@export_range(0.02, 0.5, 0.01, "suffix:s") var blink_duration := 0.12
@export_range(1, 5, 1) var blink_charges := 2
## Seconds to refill one charge.
@export_range(0.1, 10.0, 0.05, "suffix:s") var blink_recharge_time := 1.8
@export_range(0.0, 2.0, 0.05, "suffix:s") var blink_cooldown := 0.25
## Speed you leave a blink with (or your old speed, if that was faster).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var blink_exit_speed := 15.0
@export_range(0.0, 20.0, 0.5, "suffix:m/s") var blink_exit_max_up := 6.0
@export_range(0.0, 89.0, 1.0, "suffix:°") var blink_max_up_angle := 40.0
@export_range(0.0, 89.0, 1.0, "suffix:°") var blink_max_down_angle := 30.0

@export_group("Mantle")
## Highest ledge (above your feet) you can grab and climb.
@export_range(0.5, 4.0, 0.05, "suffix:m") var mantle_max_height := 2.4
## Ledges up to this height are vaulted without jumping when you run into them.
@export_range(0.0, 2.0, 0.05, "suffix:m") var vault_max_height := 1.25
@export_range(0.05, 1.5, 0.01, "suffix:s") var mantle_duration := 0.26
@export_range(0.1, 1.5, 0.05, "suffix:m") var mantle_reach := 0.55
## Climbing is paid for out of your speed: speed out² = speed in² - (2 ×
## gravity × height climbed × this - rising speed²). 1 charges the full
## potential energy of the climb, 0 makes it free. Rising speed pays first,
## so jumping into a ledge costs little; vaulting or falling onto one, more.
@export_range(0.0, 1.5, 0.05) var mantle_climb_cost := 1.0

@export_group("Camera feel")
@export_range(0.0, 40.0, 0.5, "suffix:°") var speed_fov_boost := 14.0
## Speed at which the full speed FOV boost applies.
@export_range(5.0, 50.0, 0.5, "suffix:m/s") var fov_full_speed := 20.0
@export_range(0.0, 40.0, 0.5, "suffix:°") var blink_fov_kick := 16.0
@export_range(0.0, 30.0, 0.5, "suffix:°") var wallrun_camera_tilt := 13.0
@export_range(0.0, 10.0, 0.1, "suffix:°") var strafe_tilt := 1.5
@export_range(0.0, 0.2, 0.005, "suffix:m") var head_bob_height := 0.045
@export_range(0.0, 1.0, 0.01) var landing_dip := 0.22
