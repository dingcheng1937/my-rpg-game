extends "res://scenes/rpg/survival/main.gd"
## The survival scene and old input files remain independently runnable.
const Trilane = preload("res://scenes/trilane/battle.gd")
const ValleyHud = preload("res://scenes/trilane/hud.gd")
const ValleyField = preload("res://scenes/trilane/field.gd")


func _configure_views() -> void:
	modes = ["survival"]
	field = ValleyField.new()
	hud = ValleyHud.new()


func _ready() -> void:
	record_path = "user://ember_trilane_records.cfg"
	super()
	get_window().title = "烬林小队 · 三路追猎   6.83d"
	print_verbose("EmberTrilane ready ",battle.rogue," camps=",battle.squads.size()," size=",battle.world_extent)


func _new_battle(mode: String, size: int):
	if not departure_roles.is_empty() and departure_roles[0] in Survival.Rogue.ROLES:
		return Trilane.new(seed_override,unlocked and seal,size,departure_roles)
	return super(mode,size)


func _menu_action(action: Array) -> void:
	super(action)
	if action[0] == "begin" and battle.rogue:
		# Leave room below the command strip for the sixth hero's health
		# bar without rescaling the battlefield or moving any combatants.
		var shift := Vector2(-122,15 if battle.party.size()==6 else -20)
		_pan(field.position+shift)


func _play_inputs() -> void:
	var replay := Replay.new()
	get_tree().quit(0 if replay.play(self,"trilane-replay.txt") else 1)
