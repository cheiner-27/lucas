class_name PlayerHealth
extends Node
## The wizard's health in the combat run. Hits come from enemies touching
## you; after one you can't be hurt again for a moment.

signal changed(health: float, max_health: float)
signal hurt(amount: float)
signal died

var max_health := 100.0
var health := 100.0
## Seconds you can't be hurt after a hit.
var invulnerability := 0.5
## While set, nothing hurts you (between stages, after the run ends).
var paused := false

var _safe_left := 0.0


func _physics_process(delta: float) -> void:
	_safe_left = maxf(_safe_left - delta, 0.0)


func is_dead() -> bool:
	return health <= 0.0


## Take `amount` unless just hit, paused or dead. True if it landed.
func damage(amount: float) -> bool:
	if paused or is_dead() or _safe_left > 0.0 or amount <= 0.0:
		return false
	health = maxf(health - amount, 0.0)
	_safe_left = invulnerability
	hurt.emit(amount)
	changed.emit(health, max_health)
	if is_dead():
		died.emit()
	return true


func heal(amount: float) -> void:
	if is_dead():
		return
	health = minf(health + amount, max_health)
	changed.emit(health, max_health)


## Full health, ready for a new run.
func reset() -> void:
	health = max_health
	_safe_left = 0.0
	paused = false
	changed.emit(health, max_health)
