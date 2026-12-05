class_name SpellSettings
extends Resource
## Every spell's numbers. Tune them live on the Spells tab of the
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

@export_group("Tidal Wave")
@export_range(0.0, 15.0, 0.05, "suffix:s") var tidal_cooldown := 2.5
@export_range(1.0, 20.0, 0.5, "suffix:m") var tidal_width := 6.0
## How far the wave rolls before it breaks.
@export_range(5.0, 60.0, 0.5, "suffix:m") var tidal_range := 20.0
@export_range(2.0, 40.0, 0.5, "suffix:m/s") var tidal_speed := 16.0
## Enemies the wave catches are carried along this fast.
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var tidal_push := 18.0
## Damage per second to enemies while the wave carries them.
@export_range(0.0, 200.0, 1.0) var tidal_dps := 30.0

@export_group("Updraft")
@export_range(0.0, 15.0, 0.05, "suffix:s") var updraft_cooldown := 2.0
## How high the wind throws you.
@export_range(1.0, 30.0, 0.5, "suffix:m") var updraft_height := 9.0

@export_group("Steam Jet")
@export_range(0.0, 15.0, 0.05, "suffix:s") var steam_cooldown := 3.0
@export_range(0.1, 5.0, 0.05, "suffix:s") var steam_duration := 1.2
## Speed the jet drives you at, toward where you look.
@export_range(2.0, 40.0, 0.5, "suffix:m/s") var steam_speed := 16.0
## How quickly the jet bends your motion toward where you look.
@export_range(5.0, 200.0, 1.0, "suffix:m/s²") var steam_accel := 50.0
## Enemies this close to the exhaust under you are scalded.
@export_range(0.5, 8.0, 0.1, "suffix:m") var steam_radius := 2.5
@export_range(0.0, 200.0, 1.0) var steam_dps := 45.0

@export_group("Meteor Dive")
@export_range(0.0, 15.0, 0.05, "suffix:s") var meteor_cooldown := 4.0
## How far away you can aim the dive.
@export_range(5.0, 60.0, 0.5, "suffix:m") var meteor_range := 30.0
## Horizontal speed of the dive.
@export_range(5.0, 60.0, 0.5, "suffix:m/s") var meteor_speed := 24.0
## Even short dives take this long, so they arc up first.
@export_range(0.1, 1.5, 0.05, "suffix:s") var meteor_min_time := 0.45
@export_range(0.0, 300.0, 1.0) var meteor_damage := 60.0
@export_range(1.0, 15.0, 0.1, "suffix:m") var meteor_radius := 5.0
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var meteor_knockback := 12.0

@export_group("Blast Jump")
@export_range(0.0, 15.0, 0.05, "suffix:s") var blast_cooldown := 2.5
## Speed the blast throws you toward where you look (or your own, if faster).
@export_range(5.0, 50.0, 0.5, "suffix:m/s") var blast_speed := 20.0
## Upward speed you always get, so a flat or downward blast still lifts you.
@export_range(0.0, 20.0, 0.5, "suffix:m/s") var blast_min_up := 6.0
@export_range(0.0, 300.0, 1.0) var blast_damage := 35.0
@export_range(0.5, 15.0, 0.1, "suffix:m") var blast_radius := 4.0
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var blast_knockback := 10.0

@export_group("Radiant Aura")
## Damage per second to enemies inside the aura.
@export_range(0.0, 200.0, 1.0) var aura_dps := 15.0
@export_range(0.5, 15.0, 0.1, "suffix:m") var aura_radius_still := 3.0
@export_range(0.5, 20.0, 0.1, "suffix:m") var aura_radius_fast := 7.0
## Speed at which the aura reaches its full size.
@export_range(1.0, 50.0, 0.5, "suffix:m/s") var aura_full_speed := 20.0

@export_group("Kindled Souls")
@export_range(0.0, 300.0, 1.0) var souls_damage := 30.0
@export_range(0.5, 10.0, 0.1, "suffix:m") var souls_radius := 3.0
## Pause before each kill explodes, so chains ripple outward.
@export_range(0.0, 1.0, 0.01, "suffix:s") var souls_delay := 0.12

@export_group("Quagmire")
@export_range(0.0, 20.0, 0.05, "suffix:s") var quag_cooldown := 5.0
## How far away you can aim the mud.
@export_range(5.0, 60.0, 0.5, "suffix:m") var quag_range := 30.0
@export_range(1.0, 20.0, 0.5, "suffix:m") var quag_radius := 7.0
@export_range(0.5, 20.0, 0.5, "suffix:s") var quag_duration := 6.0
## Share of their speed enemies lose in the mud.
@export_range(0.0, 1.0, 0.05) var quag_slow := 0.6

@export_group("Slipstream")
## Enemies this close to you while you slide are knocked aside.
@export_range(0.3, 5.0, 0.1, "suffix:m") var slip_radius := 1.6
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var slip_knockback := 10.0
## Damage per second to enemies a slide plows through.
@export_range(0.0, 300.0, 1.0) var slip_dps := 60.0

@export_group("Mirage")
## How long enemies chase each decoy.
@export_range(0.1, 10.0, 0.1, "suffix:s") var mirage_decoy_time := 2.0

@export_group("Undertow")
@export_range(0.0, 20.0, 0.05, "suffix:s") var undertow_cooldown := 6.0
## How far away you can aim the whirlpool.
@export_range(5.0, 60.0, 0.5, "suffix:m") var undertow_range := 30.0
@export_range(1.0, 20.0, 0.5, "suffix:m") var undertow_radius := 8.0
@export_range(0.5, 15.0, 0.5, "suffix:s") var undertow_duration := 4.0
## How fast enemies in reach are dragged to the middle.
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var undertow_pull := 8.0
## Damage per second to every enemy in the whirlpool.
@export_range(0.0, 200.0, 1.0) var undertow_dps := 15.0

@export_group("Stone Spring")
@export_range(0.0, 20.0, 0.05, "suffix:s") var spring_cooldown := 4.0
## How tall the pillar rises. You need ground within this (plus 1 m) below.
@export_range(1.0, 10.0, 0.1, "suffix:m") var spring_height := 3.0
## Upward speed of the launch.
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var spring_up := 14.0
## Forward speed of the launch (or your own, if faster).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var spring_forward := 10.0
## How long the pillar stands; you can wall run on it.
@export_range(0.5, 30.0, 0.5, "suffix:s") var spring_duration := 5.0

@export_group("Crystal Sentry")
@export_range(0.0, 30.0, 0.05, "suffix:s") var sentry_cooldown := 8.0
@export_range(1.0, 60.0, 0.5, "suffix:s") var sentry_duration := 10.0
## Seconds between shots.
@export_range(0.05, 3.0, 0.05, "suffix:s") var sentry_interval := 0.35
@export_range(2.0, 60.0, 0.5, "suffix:m") var sentry_range := 25.0
@export_range(0.0, 300.0, 1.0) var sentry_damage := 20.0

@export_group("Burrow")
@export_range(0.0, 20.0, 0.05, "suffix:s") var burrow_cooldown := 4.0
## How far ahead you come up (less if there is no room there).
@export_range(4.0, 40.0, 0.5, "suffix:m") var burrow_distance := 15.0
## Seconds under the ground.
@export_range(0.1, 3.0, 0.05, "suffix:s") var burrow_time := 0.45
@export_range(0.0, 300.0, 1.0) var burrow_damage := 30.0
@export_range(0.5, 15.0, 0.1, "suffix:m") var burrow_radius := 4.0
## Enemies around you when you burst out are thrown up this fast.
@export_range(0.0, 30.0, 0.5, "suffix:m/s") var burrow_lift := 10.0
## Upward speed you burst out with.
@export_range(0.0, 20.0, 0.5, "suffix:m/s") var burrow_pop := 6.0

@export_group("Flash Step")
@export_range(0.0, 20.0, 0.05, "suffix:s") var flash_cooldown := 2.5
@export_range(3.0, 40.0, 0.5, "suffix:m") var flash_distance := 15.0
@export_range(0.02, 1.0, 0.01, "suffix:s") var flash_duration := 0.15
@export_range(0.0, 300.0, 1.0) var flash_damage := 40.0
## Enemies this close to your path are hit.
@export_range(0.2, 5.0, 0.1, "suffix:m") var flash_width := 1.5

@export_group("Passives")
## After switching a passive on, it can't be switched on again for this long.
@export_range(0.0, 10.0, 0.05, "suffix:s") var passive_cooldown := 0.5

## Every spell's cooldown setting, by SpellBook id.
const COOLDOWNS := {
	&"fireball": "fireball_cooldown", &"tidal_wave": "tidal_cooldown", &"quake": "quake_cooldown",
	&"updraft": "updraft_cooldown", &"sunlance": "sunlance_cooldown", &"black_hole": "black_hole_cooldown",
	&"steam_jet": "steam_cooldown", &"meteor_dive": "meteor_cooldown", &"blast_jump": "blast_cooldown",
	&"radiant_aura": "passive_cooldown", &"kindled_souls": "passive_cooldown", &"quagmire": "quag_cooldown",
	&"slipstream": "passive_cooldown", &"mirage": "passive_cooldown", &"undertow": "undertow_cooldown",
	&"stone_spring": "spring_cooldown", &"crystal_sentry": "sentry_cooldown", &"burrow": "burrow_cooldown",
	&"flash_step": "flash_cooldown", &"void_tether": "tether_cooldown", &"eclipse_step": "eclipse_cooldown",
}


## Seconds before `spell_id` can be cast again.
func cooldown_for(spell_id: StringName) -> float:
	return float(get(COOLDOWNS.get(spell_id, "passive_cooldown")))
