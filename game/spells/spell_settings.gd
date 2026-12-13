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

@export_group("Stone Spring")
@export_range(0.0, 20.0, 0.05, "suffix:s") var spring_cooldown := 4.0
## How tall the pyramid rises (its base is twice as wide, so its sides are
## 45 degrees: a floor you can slide down). You need ground within this
## (plus 1 m) below.
@export_range(1.0, 10.0, 0.1, "suffix:m") var spring_height := 3.0
## Upward speed of the launch. Your horizontal speed is kept.
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var spring_up := 14.0
## How long the pyramid stands.
@export_range(0.5, 30.0, 0.5, "suffix:s") var spring_duration := 5.0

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

@export_group("Meteor")
@export_range(0.0, 20.0, 0.05, "suffix:s") var strike_cooldown := 3.0
## How far away you can aim it.
@export_range(5.0, 80.0, 0.5, "suffix:m") var strike_range := 40.0
## Seconds from the cast until it lands.
@export_range(0.1, 5.0, 0.05, "suffix:s") var strike_delay := 0.8
@export_range(0.0, 400.0, 1.0) var strike_damage := 80.0
@export_range(0.5, 20.0, 0.1, "suffix:m") var strike_radius := 5.0
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var strike_knockback := 10.0

@export_group("Lightning Bolt")
@export_range(0.0, 20.0, 0.05, "suffix:s") var bolt_cooldown := 1.0
@export_range(5.0, 150.0, 1.0, "suffix:m/s") var bolt_speed := 60.0
@export_range(0.0, 300.0, 1.0) var bolt_damage := 40.0
## How many more enemies it jumps to after the first.
@export_range(0, 20, 1) var bolt_bounces := 4
## How far each jump reaches.
@export_range(1.0, 30.0, 0.5, "suffix:m") var bolt_bounce_range := 7.0

@export_group("Eruption")
@export_range(0.0, 60.0, 0.05, "suffix:s") var eruption_cooldown := 14.0
## The countdown before it goes off, wherever you are then.
@export_range(0.5, 30.0, 0.5, "suffix:s") var eruption_delay := 10.0
@export_range(0.0, 1000.0, 1.0) var eruption_damage := 200.0
@export_range(1.0, 40.0, 0.5, "suffix:m") var eruption_radius := 12.0
@export_range(0.0, 60.0, 0.5, "suffix:m/s") var eruption_knockback := 18.0

@export_group("Dragon Breath")
@export_range(0.0, 20.0, 0.05, "suffix:s") var breath_cooldown := 2.5
@export_range(1.0, 30.0, 0.5, "suffix:m") var breath_range := 9.0
## The cone's full width.
@export_range(5.0, 180.0, 1.0, "suffix:°") var breath_angle := 50.0
## Burn damage per second on every enemy set ablaze.
@export_range(0.0, 200.0, 1.0) var breath_dps := 25.0
@export_range(0.5, 20.0, 0.5, "suffix:s") var breath_burn_time := 4.0

@export_group("Quicksand")
@export_range(0.0, 20.0, 0.05, "suffix:s") var quicksand_cooldown := 5.0
@export_range(5.0, 60.0, 0.5, "suffix:m") var quicksand_range := 30.0
@export_range(1.0, 20.0, 0.5, "suffix:m") var quicksand_radius := 6.0
@export_range(0.5, 20.0, 0.5, "suffix:s") var quicksand_duration := 6.0
## Share of their speed enemies lose in it.
@export_range(0.0, 1.0, 0.05) var quicksand_slow := 0.6
@export_range(0.0, 200.0, 1.0) var quicksand_dps := 15.0

@export_group("Geyser")
@export_range(0.0, 20.0, 0.05, "suffix:s") var geyser_cooldown := 5.0
@export_range(5.0, 60.0, 0.5, "suffix:m") var geyser_range := 30.0
## Seconds before it starts throwing.
@export_range(0.0, 3.0, 0.05, "suffix:s") var geyser_delay := 0.5
## How long it keeps throwing after that.
@export_range(0.5, 20.0, 0.5, "suffix:s") var geyser_duration := 4.0
@export_range(0.5, 6.0, 0.1, "suffix:m") var geyser_radius := 1.6
## How high it throws you. Your horizontal speed is kept.
@export_range(1.0, 40.0, 0.5, "suffix:m") var geyser_height := 12.0
## Upward speed it throws enemies at.
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var geyser_enemy_up := 16.0

@export_group("Body Surf")
## Share of the normal slide friction left.
@export_range(0.0, 1.0, 0.01) var surf_friction_share := 0.15

@export_group("Blizzard")
@export_range(0.0, 20.0, 0.05, "suffix:s") var blizzard_cooldown := 7.0
@export_range(5.0, 60.0, 0.5, "suffix:m") var blizzard_range := 35.0
@export_range(1.0, 20.0, 0.5, "suffix:m") var blizzard_radius := 7.0
@export_range(0.5, 20.0, 0.5, "suffix:s") var blizzard_duration := 4.0
@export_range(0.0, 200.0, 1.0) var blizzard_dps := 15.0

@export_group("Splash Aura")
@export_range(0.2, 20.0, 0.1, "suffix:s") var splash_interval := 3.0
@export_range(0.5, 15.0, 0.1, "suffix:m") var splash_radius := 4.5
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var splash_knockback := 14.0

@export_group("From the Depths")
@export_range(0.0, 30.0, 0.05, "suffix:s") var depths_cooldown := 8.0
@export_range(5.0, 60.0, 0.5, "suffix:m") var depths_range := 30.0
## Seconds before the leviathan rises.
@export_range(0.1, 5.0, 0.05, "suffix:s") var depths_delay := 1.2
## Every enemy this close to the middle is eaten.
@export_range(0.5, 15.0, 0.1, "suffix:m") var depths_radius := 4.5
## Extra top speed you get when it rises, as a share of normal.
@export_range(0.0, 2.0, 0.05) var depths_boost := 0.3
@export_range(0.1, 20.0, 0.1, "suffix:s") var depths_boost_time := 3.0

@export_group("Life Drain")
@export_range(0.5, 15.0, 0.1, "suffix:m") var drain_radius := 5.0
## Damage per second to each enemy in reach.
@export_range(0.0, 200.0, 1.0) var drain_dps := 12.0
## Share of the damage dealt that heals you.
@export_range(0.0, 1.0, 0.05) var drain_heal_share := 0.5
## Most health it can give back per second.
@export_range(0.0, 100.0, 0.5) var drain_heal_cap := 6.0

@export_group("Tornado")
## Seconds from one tornado to the next.
@export_range(0.5, 30.0, 0.1, "suffix:s") var tornado_interval := 4.0
## How long each tornado circles you.
@export_range(0.2, 10.0, 0.1, "suffix:s") var tornado_duration := 2.0
## How far from you it circles.
@export_range(0.5, 15.0, 0.1, "suffix:m") var tornado_orbit := 4.0
## Turns around you per second.
@export_range(0.05, 5.0, 0.05) var tornado_turns := 0.75
## The tornado's own reach.
@export_range(0.3, 6.0, 0.1, "suffix:m") var tornado_radius := 1.8
@export_range(0.0, 300.0, 1.0) var tornado_dps := 60.0
## Enemies it touches are thrown away from you this fast.
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var tornado_push := 12.0

@export_group("Diamond Skin")
## Damage to an enemy you touch, per m/s of your speed.
@export_range(0.0, 20.0, 0.1) var diamond_damage_per_speed := 3.0
## Damage even standing still.
@export_range(0.0, 200.0, 1.0) var diamond_min_damage := 5.0
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var diamond_knockback := 12.0

@export_group("Mirror Burst")
@export_range(0.0, 20.0, 0.05, "suffix:s") var mirror_cooldown := 3.0
## How far in front of you the panel appears.
@export_range(0.5, 15.0, 0.1, "suffix:m") var mirror_distance := 3.0
@export_range(0.05, 3.0, 0.05, "suffix:s") var mirror_delay := 0.4
@export_range(0.5, 15.0, 0.1, "suffix:m") var mirror_width := 4.0
@export_range(0.5, 10.0, 0.1, "suffix:m") var mirror_height := 3.0
## How far out from each face the burst reaches enemies.
@export_range(0.5, 20.0, 0.5, "suffix:m") var mirror_reach := 6.0
@export_range(0.0, 300.0, 1.0) var mirror_damage := 50.0
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var mirror_knockback := 16.0
## You are pushed back too if you are this close to the panel.
@export_range(0.5, 20.0, 0.5, "suffix:m") var mirror_self_range := 5.0
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var mirror_self_push := 16.0

@export_group("Rolling Boulder")
@export_range(0.0, 20.0, 0.05, "suffix:s") var boulder_cooldown := 4.0
## Rolling speed (or yours, if faster).
@export_range(2.0, 60.0, 0.5, "suffix:m/s") var boulder_speed := 18.0
## The roll ends after this long, or at a wall.
@export_range(0.2, 10.0, 0.1, "suffix:s") var boulder_time := 2.0
@export_range(0.0, 300.0, 1.0) var boulder_damage := 40.0
## Enemies this close to you are rammed.
@export_range(0.5, 5.0, 0.1, "suffix:m") var boulder_radius := 1.6
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var boulder_knockback := 14.0

@export_group("Air Slash")
@export_range(0.0, 20.0, 0.05, "suffix:s") var slash_cooldown := 1.2
@export_range(1.0, 15.0, 0.5, "suffix:m") var slash_range := 4.5
## The arc's full width.
@export_range(10.0, 360.0, 1.0, "suffix:°") var slash_angle := 100.0
@export_range(0.0, 400.0, 1.0) var slash_damage := 90.0
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var slash_knockback := 6.0

@export_group("Crush")
## Starts once you smash.
@export_range(0.0, 20.0, 0.05, "suffix:s") var crush_cooldown := 5.0
@export_range(5.0, 60.0, 0.5, "suffix:m") var crush_range := 30.0
@export_range(1.0, 20.0, 0.5, "suffix:m") var crush_radius := 6.0
## How high the enemies are lifted.
@export_range(0.5, 15.0, 0.5, "suffix:m") var crush_height := 5.0
## Without a second click they are smashed down after this long.
@export_range(0.5, 10.0, 0.1, "suffix:s") var crush_hold := 3.0
@export_range(0.0, 400.0, 1.0) var crush_damage := 60.0
## Each lifted enemy hits everything within this of where it lands.
@export_range(0.3, 5.0, 0.1, "suffix:m") var crush_splash := 1.5

@export_group("Starfall")
@export_range(0.0, 20.0, 0.05, "suffix:s") var starfall_cooldown := 6.0
@export_range(5.0, 60.0, 0.5, "suffix:m") var starfall_range := 35.0
@export_range(1.0, 20.0, 0.5, "suffix:m") var starfall_radius := 7.0
@export_range(0.5, 20.0, 0.5, "suffix:s") var starfall_duration := 4.0
## Seconds between stars.
@export_range(0.02, 2.0, 0.01, "suffix:s") var starfall_interval := 0.15
@export_range(0.0, 300.0, 1.0) var starfall_damage := 35.0
## Extra top speed while you are in the area, as a share of normal.
@export_range(0.0, 2.0, 0.05) var starfall_boost := 0.35

@export_group("Haste")
## Cooldown cut per spell you cast.
@export_range(0.0, 0.5, 0.01) var haste_per_cast := 0.08
## Most it can cut.
@export_range(0.0, 0.95, 0.01) var haste_max := 0.4
## How long each stack lasts.
@export_range(0.5, 30.0, 0.5, "suffix:s") var haste_stack_time := 6.0

@export_group("Scalding Wake")
@export_range(0.0, 200.0, 1.0) var wake_dps := 40.0
@export_range(0.3, 5.0, 0.1, "suffix:m") var wake_radius := 1.4
## How long each puff of steam lingers.
@export_range(0.2, 10.0, 0.1, "suffix:s") var wake_life := 2.5
## A new puff every this far you sprint.
@export_range(0.2, 5.0, 0.1, "suffix:m") var wake_spacing := 0.8

@export_group("Steam Vent")
@export_range(0.0, 20.0, 0.05, "suffix:s") var vent_cooldown := 5.0
@export_range(0.2, 10.0, 0.1, "suffix:s") var vent_duration := 3.0
## How far each of the six jets reaches.
@export_range(1.0, 20.0, 0.5, "suffix:m") var vent_length := 8.0
@export_range(0.2, 5.0, 0.1, "suffix:m") var vent_width := 1.2
@export_range(0.0, 200.0, 1.0) var vent_dps := 40.0
## Enemies in a jet are pushed out along it this fast.
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var vent_push := 10.0

@export_group("Obsidian Wall")
@export_range(0.0, 30.0, 0.05, "suffix:s") var wall_cooldown := 7.0
@export_range(0.5, 20.0, 0.5, "suffix:s") var wall_duration := 5.0
## How far in front of you it rises.
@export_range(1.0, 15.0, 0.5, "suffix:m") var wall_distance := 3.0
@export_range(1.0, 30.0, 0.5, "suffix:m") var wall_length := 8.0
@export_range(1.0, 10.0, 0.1, "suffix:m") var wall_height := 3.5
## Damage per second to enemies touching it.
@export_range(0.0, 200.0, 1.0) var wall_dps := 40.0

@export_group("Decoy")
@export_range(0.0, 30.0, 0.05, "suffix:s") var decoy_cooldown := 8.0
## Enemies chase it this long, then it explodes.
@export_range(0.5, 15.0, 0.5, "suffix:s") var decoy_time := 3.0
@export_range(0.0, 400.0, 1.0) var decoy_damage := 80.0
@export_range(0.5, 15.0, 0.1, "suffix:m") var decoy_radius := 5.0

@export_group("Oil Spray")
@export_range(0.0, 20.0, 0.05, "suffix:s") var oil_cooldown := 4.0
@export_range(5.0, 100.0, 1.0, "suffix:m/s") var oil_speed := 30.0
## How far the oil splashes where the blob lands.
@export_range(0.5, 15.0, 0.1, "suffix:m") var oil_radius := 4.0
## Oil wears off after this long.
@export_range(0.5, 30.0, 0.5, "suffix:s") var oil_time := 8.0
## An oiled enemy's first Fire hit is multiplied by this.
@export_range(1.0, 10.0, 0.1) var oil_bonus := 2.5

@export_group("Steadfast")
## A stack for every this far you go.
@export_range(0.5, 30.0, 0.5, "suffix:m") var steadfast_distance := 6.0
@export_range(1, 50, 1) var steadfast_max := 8
## Extra top speed per stack, as a share of normal.
@export_range(0.0, 0.5, 0.01) var steadfast_speed := 0.04
## Extra damage per stack, as a share.
@export_range(0.0, 0.5, 0.01) var steadfast_damage := 0.06
## Stacks lost per second even going straight.
@export_range(0.0, 5.0, 0.05) var steadfast_decay := 0.3
## Stacks lost per degree you turn.
@export_range(0.0, 1.0, 0.005) var steadfast_turn_decay := 0.05

@export_group("Carbon Copy")
## Its cooldown, as a share of the copied spell's.
@export_range(0.0, 1.0, 0.05) var copy_share := 0.5

@export_group("Forge")
@export_range(0.0, 30.0, 0.05, "suffix:s") var forge_cooldown := 6.0
## Your next damaging spell's damage is multiplied by this.
@export_range(1.0, 5.0, 0.05) var forge_bonus := 1.75

@export_group("Ripple")
@export_range(0.0, 30.0, 0.05, "suffix:s") var ripple_cooldown := 6.0
## Your next area spell's size is multiplied by this.
@export_range(1.0, 4.0, 0.05) var ripple_bonus := 1.6

@export_group("Sunflare")
@export_range(0.0, 30.0, 0.05, "suffix:s") var sunflare_cooldown := 6.0
@export_range(1.0, 25.0, 0.5, "suffix:m") var sunflare_radius := 8.0
@export_range(0.1, 10.0, 0.1, "suffix:s") var sunflare_stun := 2.0

@export_group("Firestorm")
@export_range(0.0, 30.0, 0.05, "suffix:s") var firestorm_cooldown := 8.0
@export_range(0.5, 20.0, 0.5, "suffix:s") var firestorm_duration := 5.0
@export_range(0.5, 15.0, 0.1, "suffix:m") var firestorm_radius := 4.5
## Damage per second standing still.
@export_range(0.0, 200.0, 1.0) var firestorm_dps := 10.0
## Extra damage per second for each m/s of your speed.
@export_range(0.0, 20.0, 0.1) var firestorm_dps_per_speed := 2.0

@export_group("Magic Missile")
@export_range(0.2, 30.0, 0.1, "suffix:s") var missile_interval := 2.5
@export_range(1, 12, 1) var missile_count := 3
@export_range(2.0, 80.0, 1.0, "suffix:m/s") var missile_speed := 22.0
## How quickly a missile turns toward its target.
@export_range(0.5, 30.0, 0.5) var missile_turn := 6.0
@export_range(0.0, 300.0, 1.0) var missile_damage := 25.0
## Missiles only fly when an enemy is this close.
@export_range(2.0, 80.0, 1.0, "suffix:m") var missile_range := 30.0

@export_group("Sand Blast")
@export_range(0.0, 20.0, 0.05, "suffix:s") var sandblast_cooldown := 3.0
@export_range(1.0, 20.0, 0.5, "suffix:m") var sandblast_range := 6.0
@export_range(10.0, 360.0, 1.0, "suffix:°") var sandblast_angle := 90.0
@export_range(0.0, 300.0, 1.0) var sandblast_damage := 30.0
## How long hit enemies run away from you.
@export_range(0.1, 15.0, 0.1, "suffix:s") var sandblast_flee := 3.0

@export_group("Healing Spring")
@export_range(0.0, 60.0, 0.05, "suffix:s") var heal_cooldown := 10.0
@export_range(5.0, 60.0, 0.5, "suffix:m") var heal_range := 25.0
@export_range(0.5, 10.0, 0.1, "suffix:m") var heal_radius := 2.5
@export_range(0.5, 30.0, 0.5, "suffix:s") var heal_duration := 6.0
## Health per second while you stand in it.
@export_range(0.0, 100.0, 0.5) var heal_rate := 10.0

@export_group("Parasite")
@export_range(0.0, 20.0, 0.05, "suffix:s") var parasite_cooldown := 4.0
@export_range(5.0, 120.0, 1.0, "suffix:m/s") var parasite_speed := 35.0
@export_range(0.0, 300.0, 1.0) var parasite_dps := 40.0
@export_range(0.2, 15.0, 0.1, "suffix:s") var parasite_time := 3.0
## If the host dies while it feeds, it bursts for this.
@export_range(0.0, 400.0, 1.0) var parasite_burst_damage := 60.0
@export_range(0.5, 15.0, 0.1, "suffix:m") var parasite_burst_radius := 4.0

@export_group("Storm")
@export_range(0.0, 30.0, 0.05, "suffix:s") var storm_cooldown := 8.0
@export_range(1.0, 25.0, 0.5, "suffix:m") var storm_radius := 9.0
@export_range(0.5, 20.0, 0.5, "suffix:s") var storm_duration := 5.0
## Seconds between strikes.
@export_range(0.05, 3.0, 0.05, "suffix:s") var storm_interval := 0.35
@export_range(0.0, 300.0, 1.0) var storm_damage := 40.0
@export_range(0.3, 5.0, 0.1, "suffix:m") var storm_strike_radius := 1.5
## Speed added along your motion when a strike hits you.
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var storm_burst := 10.0

@export_group("Rip Current")
@export_range(0.0, 20.0, 0.05, "suffix:s") var rip_cooldown := 3.0
@export_range(5.0, 60.0, 0.5, "suffix:m") var rip_range := 30.0
@export_range(1.0, 20.0, 0.5, "suffix:m") var rip_radius := 7.0
## How fast it drags enemies to its middle (Black Hole: 14).
@export_range(0.0, 40.0, 0.5, "suffix:m/s") var rip_pull := 4.0
@export_range(0.0, 200.0, 1.0) var rip_dps := 10.0

@export_group("Lightrail")
@export_range(0.0, 20.0, 0.05, "suffix:s") var rail_cooldown := 5.0
@export_range(2.0, 60.0, 0.5, "suffix:m") var rail_length := 25.0
@export_range(0.5, 6.0, 0.1, "suffix:m") var rail_width := 2.0
@export_range(0.5, 30.0, 0.5, "suffix:s") var rail_duration := 6.0
## Push along your slide while you slide on it.
@export_range(0.0, 200.0, 1.0, "suffix:m/s²") var rail_accel := 30.0
## Top speed the rail pushes you to.
@export_range(5.0, 80.0, 0.5, "suffix:m/s") var rail_max_speed := 32.0

@export_group("Poison Cloud")
@export_range(0.0, 30.0, 0.05, "suffix:s") var poison_cooldown := 6.0
@export_range(1.0, 25.0, 0.5, "suffix:m") var poison_radius := 7.0
@export_range(0.0, 200.0, 1.0) var poison_dps := 12.0
@export_range(0.5, 20.0, 0.5, "suffix:s") var poison_time := 5.0

@export_group("Recall Tower")
## Starts once you warp to the tower, or when it crumbles.
@export_range(0.0, 30.0, 0.05, "suffix:s") var tower_cooldown := 4.0
@export_range(5.0, 80.0, 0.5, "suffix:m") var tower_range := 40.0
@export_range(1.0, 60.0, 0.5, "suffix:s") var tower_duration := 15.0

@export_group("Void Form")
@export_range(0.0, 30.0, 0.05, "suffix:s") var void_cooldown := 10.0
@export_range(0.2, 15.0, 0.1, "suffix:s") var void_duration := 3.0

@export_group("Radiant Aura")
## Extra walk, sprint, slide and wall run speed, as a share of normal.
@export_range(0.0, 1.0, 0.01) var aura_speed_bonus := 0.2

@export_group("Passives")
## After switching a passive on, it can't be switched on again for this long.
@export_range(0.0, 10.0, 0.05, "suffix:s") var passive_cooldown := 0.5

## Every active spell's cooldown setting, by SpellBook id. Passives use
## passive_cooldown; Carbon Copy's comes from the spell it copies.
const COOLDOWNS := {
	&"fireball": "fireball_cooldown", &"tidal_wave": "tidal_cooldown", &"quake": "quake_cooldown",
	&"updraft": "updraft_cooldown", &"sunlance": "sunlance_cooldown", &"black_hole": "black_hole_cooldown",
	&"steam_jet": "steam_cooldown", &"meteor_dive": "meteor_cooldown", &"blast_jump": "blast_cooldown",
	&"stone_spring": "spring_cooldown", &"burrow": "burrow_cooldown", &"flash_step": "flash_cooldown",
	&"void_tether": "tether_cooldown", &"eclipse_step": "eclipse_cooldown",
	&"meteor": "strike_cooldown", &"lightning_bolt": "bolt_cooldown", &"eruption": "eruption_cooldown",
	&"dragon_breath": "breath_cooldown", &"quicksand": "quicksand_cooldown", &"geyser": "geyser_cooldown",
	&"blizzard": "blizzard_cooldown", &"from_the_depths": "depths_cooldown", &"mirror_burst": "mirror_cooldown",
	&"rolling_boulder": "boulder_cooldown", &"air_slash": "slash_cooldown", &"crush": "crush_cooldown",
	&"starfall": "starfall_cooldown", &"steam_vent": "vent_cooldown", &"obsidian_wall": "wall_cooldown",
	&"decoy": "decoy_cooldown", &"oil_spray": "oil_cooldown", &"forge": "forge_cooldown",
	&"ripple": "ripple_cooldown", &"sunflare": "sunflare_cooldown", &"firestorm": "firestorm_cooldown",
	&"sand_blast": "sandblast_cooldown", &"healing_spring": "heal_cooldown", &"parasite": "parasite_cooldown",
	&"storm": "storm_cooldown", &"rip_current": "rip_cooldown", &"lightrail": "rail_cooldown",
	&"poison_cloud": "poison_cooldown", &"recall_tower": "tower_cooldown", &"void_form": "void_cooldown",
}

## Spells placed on the ground where you aim: [range setting, radius setting
## or a fixed radius]. The range decides whether they can be cast, the
## radius the size of the ring that shows where they would land.
const AIM_AREAS := {
	&"meteor_dive": ["meteor_range", "meteor_radius"], &"meteor": ["strike_range", "strike_radius"],
	&"quicksand": ["quicksand_range", "quicksand_radius"], &"geyser": ["geyser_range", "geyser_radius"],
	&"blizzard": ["blizzard_range", "blizzard_radius"], &"from_the_depths": ["depths_range", "depths_radius"],
	&"crush": ["crush_range", "crush_radius"], &"starfall": ["starfall_range", "starfall_radius"],
	&"healing_spring": ["heal_range", "heal_radius"], &"rip_current": ["rip_range", "rip_radius"],
	&"recall_tower": ["tower_range", 1.0],
}


## Seconds before `spell_id` can be cast again (Carbon Copy: see SpellCrafter).
func cooldown_for(spell_id: StringName) -> float:
	return float(get(COOLDOWNS.get(spell_id, "passive_cooldown")))


## How far away a spell placed on the ground can land, or 0 if it is not one.
func aim_range(spell_id: StringName) -> float:
	var area: Array = AIM_AREAS.get(spell_id, [])
	return 0.0 if area.is_empty() else float(get(area[0]))


## The radius of a ground-placed spell's marker ring.
func aim_radius(spell_id: StringName) -> float:
	var area: Array = AIM_AREAS.get(spell_id, [])
	if area.is_empty():
		return 0.0
	return float(area[1]) if area[1] is float else float(get(area[1]))
