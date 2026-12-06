class_name EnemySettings
extends Resource
## Numbers for the swarm sandbox. Tune them live on the Enemies tab of the F1
## panel, then paste "Copy .tres" over res://enemies/enemy_default.tres.

@export_group("Swarm")
## How many enemies the sandbox keeps alive. = and - change it in game.
@export_range(0, 4000, 10) var target_count := 300
## New enemies per second while below the target.
@export_range(1.0, 2000.0, 1.0, "suffix:/s") var spawn_rate := 150.0
## Enemies appear on a ring around you, this far away.
@export_range(5.0, 80.0, 0.5, "suffix:m") var spawn_distance_min := 22.0
@export_range(5.0, 120.0, 0.5, "suffix:m") var spawn_distance_max := 45.0
## How many times a second enemy movement is worked out. They are drawn
## smoothly in between, so lower is cheaper but looks the same.
@export_range(10.0, 120.0, 1.0, "suffix:Hz") var sim_rate := 30.0
## Enemies more than this far above you are taken away, to come back on the
## spawn ring: in the spiral race they could only trail after you. 0 keeps them.
@export_range(0.0, 100.0, 1.0, "suffix:m") var cull_above := 0.0

@export_group("Enemy")
@export_range(1.0, 500.0, 1.0) var health := 30.0
@export_range(0.5, 15.0, 0.1, "suffix:m/s") var speed := 5.5
@export_range(1.0, 100.0, 1.0, "suffix:m/s²") var accel := 20.0
## Enemies closer together than this push apart.
@export_range(0.2, 3.0, 0.05, "suffix:m") var spacing := 1.1
## How hard they push apart.
@export_range(0.0, 60.0, 0.5) var separation := 16.0
## How close an enemy gets before it counts as touching you.
@export_range(0.3, 3.0, 0.05, "suffix:m") var contact_range := 1.0

@export_group("Getting over things")
## Walls up to this high are jumped; higher ones are climbed.
@export_range(0.5, 6.0, 0.1, "suffix:m") var jump_height := 2.2
## Walls higher than this can't be climbed. Takes effect on the next level load.
@export_range(0.0, 40.0, 0.5, "suffix:m") var climb_height := 20.0
@export_range(0.5, 10.0, 0.1, "suffix:m/s") var climb_speed := 3.5

@export_group("Damage")
## Health a touch takes from you.
@export_range(0.0, 50.0, 0.5) var contact_damage := 2.0
