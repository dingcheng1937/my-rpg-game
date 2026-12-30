extends "res://scenes/hunt/main.gd"
## A self-contained mode. A restart reproduces the map, rolls, loot and draft.
const Arsenal = preload("res://scenes/hunt/classic/arsenal.gd")
const Hunt = preload("res://scenes/hunt/classic/battle.gd")
const Woodland = preload("res://scenes/hunt/classic/field.gd")
const Interface = preload("res://scenes/hunt/classic/hud.gd")
const TRIAL_SEED := 683
const TEST_SEEDS := [TRIAL_SEED,55,104]
var run_seed := TRIAL_SEED
var _seed_picker := RandomNumberGenerator.new()


func _ready() -> void:
	_seed_picker.randomize()
	record_path = "user://ember_hunt_683d.cfg"
	super()
	get_window().title = "烬林 · 荒野追猎  |  6.83d"


func _build_views() -> void:
	field = Woodland.new()
	field.hunt_art = true
	hud = Interface.new()


func _new_loadout():
	var run := Arsenal.new()
	run.preview_draft = run_seed == TRIAL_SEED
	return run


func _new_battle(seed_value: int):
	return Hunt.new(loadout,seed_value)


func new_run(seed_value := -1) -> void:
	if seed_value >= 0: run_seed = seed_value
	_draft.seed = run_seed ^ 0x611244
	super(run_seed)


func _record_result() -> void:
	if battle.training == 0: super()


func _camera() -> void:
	super()
	if battle.training>0:
		# Leave room above the duel for both the cast bar and overhead label.
		field.position.y = minf(VIEW.position.y,field.position.y+70)


func _show(value: String) -> void:
	battle.preview = false
	super(value)


func _restart(drill: int, swap := false) -> void:
	if swap: hero_index = posmod(hero_index-1,loadout.roster().size())
	new_run()
	if drill in [1,2]:
		battle.prepare_drill(drill)
		play("start")
		notify("练习  ·  上方来敌，按 1 使用黑皇杖，F9 重试")
	else:
		_act("go")
	field.advance(0)


func _act(action: String, index := -1) -> void:
	match action:
		"seed":
			if battle.phase == "ready" and screen == "":
				var next := TEST_SEEDS.find(run_seed)+1
				new_run(TEST_SEEDS[next] if next<TEST_SEEDS.size() else _seed_picker.randi_range(1000,9999))
		"wave_one": _restart(1)
		"wave_two": _restart(2)
		"retry": _restart(battle.training)
		"swap": _restart(battle.training,true)
		_: super(action,index)


func _skill_input(event: InputEvent) -> void:
	if screen=="equip_pick" and loadout.fresh_skill==Arsenal.RAZE and event is InputEventKey:
		if event.pressed and not event.echo and event.keycode in [KEY_LEFT, KEY_RIGHT]:
			var i := Arsenal.RAZES.find(selected_skill)
			selected_skill = Arsenal.RAZES[posmod(i+(1 if event.keycode==KEY_RIGHT else -1),3)]
			hud.queue_redraw()
			return
	super(event)


func _input(event: InputEvent) -> void:
	if battle != null and event is InputEventKey and not event.echo:
		if event.keycode == KEY_SPACE and not event.pressed:
			battle.preview = false
		if event.pressed and not gear.visible:
			match event.keycode:
				KEY_F7: _act("wave_one")
				KEY_F8: _act("wave_two")
				KEY_F9: _act("retry")
				KEY_F10: _act("swap")
				KEY_F3: _act("seed")
				KEY_LEFT, KEY_RIGHT:
					if screen=="" and battle.phase=="ready":
						var offset := 1 if event.keycode==KEY_RIGHT else -1
						_act("hero",posmod(hero_index+offset,loadout.roster().size()))
					else: super(event)
				KEY_SPACE:
					if screen=="" and battle.phase=="fight":
						battle.preview = true
					else: super(event)
				_: super(event)
			return
	super(event)
