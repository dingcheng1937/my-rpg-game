extends Node
class_name HealthComponent

const Core = preload("res://combat/core.gd")
var combat_core: Core

signal on_health_changed(curr_health: float)
signal on_dead

var max_health: float
var curr_health: float

# Expose the existing storage to the same resolver as dictionary actors.
var hp: float:
	get: return curr_health
	set(value): curr_health = value
var max_hp: float:
	get: return max_health

func _enter_tree() -> void:
	combat_core = null
	var ancestor := get_parent()
	while ancestor != null:
		if ancestor.has_method("get_combat_core"):
			combat_core = ancestor.get_combat_core()
			return
		ancestor = ancestor.get_parent()
	_setup_local_core()

func _setup_local_core() -> void:
	combat_core = Core.new()
	combat_core.hit.connect(_changed)
	combat_core.killed.connect(_died)

func _changed(_target, _amount: float) -> void:
	on_health_changed.emit(curr_health)

func _died(_target) -> void:
	on_dead.emit()

func setup(value: float) -> void:
	max_health = value
	curr_health = value

func take_damage(value: float) -> void:
	if combat_core == null: _setup_local_core()
	combat_core.damage(self, value)

func heal(value: float) -> void:
	Core.restore(self, value)
	on_health_changed.emit(curr_health)
