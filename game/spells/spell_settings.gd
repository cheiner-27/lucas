class_name SpellSettings
extends Resource
## Every number for the built spells. Tune them live on the Spells tab of the
## F1 panel, then paste "Copy .tres" over res://spells/spell_default.tres to
## keep them. Units are meters, seconds and degrees.
##
## Your last spell stays in hand after a cast, so each spell's cooldown is what
## stops it being cast again straight away.

@export_group("Void Tether")
@export_range(0.0, 10.0, 0.05, "suffix:s") var tether_cooldown := 0.75
## How far the tether reaches.
@export_range(5.0, 80.0, 0.5, "suffix:m") var tether_range := 35.0
## Speed added toward the anchor the moment the tether hits.
@export_range(0.0, 30.0, 0.5, "suffix:m/s") var tether_boost := 9.0
## How hard the tether reels you in, up to Tether Speed.
@export_range(0.0, 200.0, 1.0, "suffix:m/s²") var tether_pull := 70.0
@export_range(5.0, 60.0, 0.5, "suffix:m/s") var tether_speed := 26.0
## How fast sideways drift dies out, so the pull heads straight for the
## anchor. 0 swings like a rope.
@export_range(0.0, 20.0, 0.1) var tether_straighten := 3.0
## Share of gravity that still pulls you down while reeling in.
@export_range(0.0, 1.0, 0.05) var tether_gravity := 0.25
## Sideways control with WASD while reeling in.
@export_range(0.0, 60.0, 1.0, "suffix:m/s²") var tether_steer := 12.0
## The pull ends this close to the anchor.
@export_range(0.5, 5.0, 0.1, "suffix:m") var tether_arrive_distance := 1.7
## Upward speed when you arrive, so you pop over a ledge lip.
@export_range(0.0, 15.0, 0.5, "suffix:m/s") var tether_arrive_hop := 5.0
## Upward speed added when you jump to let go early.
@export_range(0.0, 15.0, 0.5, "suffix:m/s") var tether_release_hop := 6.0
@export_range(0.2, 5.0, 0.05, "suffix:s") var tether_max_time := 2.0

@export_group("Eclipse Step")
@export_range(0.0, 10.0, 0.05, "suffix:s") var eclipse_cooldown := 1.5
## How far away you can arrive.
@export_range(5.0, 60.0, 0.5, "suffix:m") var eclipse_range := 25.0
## Share of your speed kept through the teleport.
@export_range(0.0, 1.0, 0.05) var eclipse_keep_speed := 1.0
## Aim at a wall up to this far below its top edge and you arrive on top.
@export_range(0.0, 4.0, 0.1, "suffix:m") var eclipse_ledge_assist := 1.6

@export_group("Fireball")
@export_range(0.0, 10.0, 0.05, "suffix:s") var fireball_cooldown := 0.6
@export_range(0.0, 300.0, 1.0) var fireball_damage := 45.0
## Radius of the explosion. Damage falls off to half at the edge.
@export_range(0.5, 15.0, 0.1, "suffix:m") var fireball_radius := 4.0
@export_range(5.0, 120.0, 1.0, "suffix:m/s") var fireball_speed := 38.0
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var fireball_knockback := 9.0

@export_group("Sunlance")
@export_range(0.0, 10.0, 0.05, "suffix:s") var sunlance_cooldown := 1.2
@export_range(0.0, 300.0, 1.0) var sunlance_damage := 70.0
@export_range(5.0, 120.0, 1.0, "suffix:m") var sunlance_range := 40.0
## Enemies this close to the beam's line are hit, all the way along it.
@export_range(0.1, 5.0, 0.05, "suffix:m") var sunlance_width := 1.0

@export_group("Quake")
@export_range(0.0, 15.0, 0.05, "suffix:s") var quake_cooldown := 3.0
@export_range(0.0, 300.0, 1.0) var quake_damage := 50.0
@export_range(1.0, 25.0, 0.1, "suffix:m") var quake_radius := 8.0
## Cast in the air, you slam down first; the blast grows this much per m/s
## of speed you land with.
@export_range(0.0, 1.0, 0.01, "suffix:m") var quake_radius_per_speed := 0.12
@export_range(10.0, 80.0, 1.0, "suffix:m/s") var quake_slam_speed := 32.0
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var quake_knockback := 14.0
## Upward speed given to enemies caught in the blast.
@export_range(0.0, 20.0, 0.5, "suffix:m/s") var quake_lift := 7.0

@export_group("Black Hole")
@export_range(0.0, 20.0, 0.05, "suffix:s") var black_hole_cooldown := 6.0
## The orb drifts forward this fast until it hits a wall or implodes.
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var black_hole_speed := 9.0
@export_range(0.5, 10.0, 0.1, "suffix:s") var black_hole_duration := 3.0
@export_range(1.0, 25.0, 0.5, "suffix:m") var black_hole_pull_radius := 9.0
## How fast enemies in reach are dragged toward the orb.
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var black_hole_pull_speed := 14.0
## Damage per second to enemies close to the orb (within a quarter of the pull radius).
@export_range(0.0, 200.0, 1.0) var black_hole_dps := 20.0
@export_range(0.0, 400.0, 1.0) var black_hole_implode_damage := 90.0
@export_range(0.5, 15.0, 0.1, "suffix:m") var black_hole_implode_radius := 5.0

@export_group("Stand-ins")
## Spells that are not built yet still have a cooldown, so they feel alike.
@export_range(0.0, 10.0, 0.05, "suffix:s") var stand_in_cooldown := 0.5


## Seconds before `spell_id` can be cast again.
func cooldown_for(spell_id: StringName) -> float:
	match spell_id:
		&"void_tether":
			return tether_cooldown
		&"eclipse_step":
			return eclipse_cooldown
		&"fireball":
			return fireball_cooldown
		&"sunlance":
			return sunlance_cooldown
		&"quake":
			return quake_cooldown
		&"black_hole":
			return black_hole_cooldown
	return stand_in_cooldown
