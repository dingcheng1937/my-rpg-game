extends Node2D
class_name Town

const Core = preload("res://combat/core.gd")
var combat_core := Core.new()

@export var player_scene: PackedScene

@onready var navigation: TileMapLayer = %Navigation

func get_combat_core() -> Core:
	return combat_core


func _enter_tree() -> void:
	combat_core.hit.connect(_on_hit)
	combat_core.killed.connect(_on_kill)


func _exit_tree() -> void:
	combat_core.hit.disconnect(_on_hit)
	combat_core.killed.disconnect(_on_kill)


func _on_hit(target: HealthComponent, _amount: float) -> void:
	target.on_health_changed.emit(target.curr_health)


func _on_kill(target: HealthComponent) -> void:
	target.on_dead.emit()


func _ready() -> void:
	EventBus.on_inventory_used_item.connect(_on_inventory_used_item)
	Refs.navigation = navigation
	create_player()

func create_player() -> void:
	var player: Player = player_scene.instantiate()
	add_child(player)
	player.setup()
	Refs.player = player
	EventBus.on_player_created.emit()

func _on_inventory_used_item(item: ItemData) -> void:
	match item.id:
		"hp_potion": Refs.player.health_component.heal(item.value)
		"mana_potion": Refs.player.add_mana(item.value)
