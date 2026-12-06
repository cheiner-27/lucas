class_name RunSettings
extends Resource
## Numbers for the combat run: three stages back to back. Tune them live on
## the Run tab of the F1 panel, then paste "Copy .tres" over
## res://run/run_default.tres.

@export_group("Health")
@export_range(10.0, 500.0, 5.0) var max_health := 100.0
## After a hit you can't be hurt again for this long.
@export_range(0.0, 2.0, 0.05, "suffix:s") var hit_invulnerability := 0.5
## Health given back when a stage is cleared.
@export_range(0.0, 500.0, 5.0) var heal_between_stages := 35.0

@export_group("Stage 1: survive")
@export_range(5.0, 300.0, 5.0, "suffix:s") var survive_seconds := 60.0
@export_range(0, 2000, 10) var survive_enemies := 160

@export_group("Stage 2: race to the bottom")
## 0 for no limit.
@export_range(0.0, 600.0, 5.0, "suffix:s") var race_time_limit := 90.0
@export_range(0, 2000, 10) var race_enemies := 90
## Enemies left this far above you are recycled onto the spawn ring, so the
## ones you outrun come back ahead of you. 0 keeps them.
@export_range(0.0, 50.0, 1.0, "suffix:m") var race_cull_above := 12.0

@export_group("Stage 3: kill")
@export_range(1, 2000, 1) var kill_target := 120
@export_range(0, 2000, 10) var kill_enemies := 220

@export_group("Between stages")
## How long the STAGE CLEAR banner shows before the next stage starts.
@export_range(0.5, 10.0, 0.1, "suffix:s") var clear_pause := 3.0
