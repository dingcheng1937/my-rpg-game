extends "res://scenes/hunt/main.gd"
## Isolated launcher. Both authored maps use the same input, combat and gear systems.
const AdventureBattle = preload("res://scenes/adventure/battle.gd")
const AdventureLoadout = preload("res://scenes/adventure/loadout.gd")
const AdventureField = preload("res://scenes/adventure/field.gd")
const AdventureHud = preload("res://scenes/adventure/hud.gd")
const Scenario = preload("res://scenes/adventure/scenario.gd")
const Balance = preload("res://scenes/adventure/balance.gd")

@export var maps: Array[PackedScene] = []
var map_index := 0
var scenarios: Array[Scenario] = []
var balance := Balance.new()


func _ready() -> void:
	# Adventure results must not replace the best survival time in Hunt.
	persist = false
	var issues := balance.read_tables()
	if maps.is_empty(): issues.append("请在 Maps 中添加一张地图")
	for map in maps:
		var scenario := Scenario.new()
		for problem in scenario.read_scene(map):
			issues.append("%s · %s" % [map.resource_path if map else "地图",problem])
		scenarios.append(scenario)
	if not issues.is_empty():
		set_process(false)
		set_process_input(false)
		var label := Label.new()
		label.position = Vector2(48,48)
		label.size = Vector2(1184,620)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text = "地图配置有误，请修正后重试\n\n" + "\n".join(issues)
		push_error(label.text)
		add_child(label)
		return
	super()


func _build_views() -> void:
	field = AdventureField.new()
	hud = AdventureHud.new()


func _new_loadout():
	return AdventureLoadout.new(balance)


func _new_battle(seed_value: int):
	var map := scenarios[map_index]
	get_window().title = "烬林 · " + map.title
	return AdventureBattle.new(loadout,map,seed_value)


func next_map_title() -> String:
	return scenarios[(map_index+1)%scenarios.size()].title


func _act(action: String, index := -1) -> void:
	if action == "switch_map":
		if screen == "" and battle.phase == "ready" and maps.size() > 1:
			map_index = (map_index + 1) % maps.size()
			new_run()
		return
	super(action,index)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		if battle != null and battle.phase == "ready" and not gear.visible:
			_act("switch_map")
			return
	super(event)


func _click(button: int) -> void:
	if button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and screen == "" and battle.phase == "fight" and field.map_rect.has_point(cursor):
		var points: Array[Vector2] = []
		for goal in battle.adventure.objectives: points.append(goal.pos)
		var boss: Dictionary = battle.enemy(battle.adventure.boss_id)
		if not boss.is_empty(): points.append(boss.pos)
		var distance := 12.0
		var target := Vector2.INF
		for point in points:
			var d := cursor.distance_to(hud._map_pos(point))
			if d < distance:
				distance = d
				target = point
		if target != Vector2.INF:
			_toward_chest = -1
			_clear_aim()
			# Stop in front of the counter so the hero does not cover the merchant.
			if target == battle.adventure.shop_pos:
				target += Vector2.DOWN * 70.0
			battle.move_to(target)
			return
	super(button)
