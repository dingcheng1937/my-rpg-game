extends SceneTree
## Drive the same scene, hotkeys, pointer hit boxes and simulation as the
## exported expedition. Stage a casualty and a clear to isolate UI behavior.
const Scene = preload("res://scenes/rpg/tactics/journey.tscn")
const DT := 1.0 / 60.0
var game
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	game = Scene.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	_modes()
	_map()
	_rest()
	_reward()
	_finish()
	game.queue_free()
	await process_frame
	print("RPG journey UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label)


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		game._input(e)


func _click(button: Rect2, right := false) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = button.get_center()
		e.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
		e.pressed = down
		game._input(e)


func _centered(p: Vector2) -> bool:
	return (p + game.field.position).distance_to(game.VIEW.get_center()) < 2


func _modes() -> void:
	_check(game.battle.mode == "journey" and game.battle.party.size() == 3, "expedition opens with three heroes")
	for i in 4:
		_click(game.hud._tab(i))
		_check(game.battle.mode == ["practice","hunt","pressure","journey"][i], "tab %d" % (i+1))
	_key(KEY_F3)
	_key(KEY_F4)
	var b = game.battle
	_check(b.mode == "journey" and b.clock == 0, "F4 starts a new journey")
	_key(KEY_G)
	_check(_centered(b.camp_pos), "G shows the outpost first")
	_click(game.hud.FIRE)
	_check(_centered(b.fire_pos) and b.order_log.is_empty(), "clicking the fire label only pans")
	_key(KEY_ESCAPE)
	_key(KEY_F)
	_check(game.paused and game.journey_dialog == "", "help captures F")
	_key(KEY_ESCAPE)


func _map() -> void:
	var b = game.battle
	var hud = game.hud
	var road: Rect2 = hud.map_region(b)
	_check(road.size.x < b.WORLD_SIZE.x/2 and road.has_point(b.fire_pos) and road.has_point(b.elite_pos), "road covers both encounters at higher zoom")
	var dot: Vector2 = hud._map_pos(road,b.fire_pos)+hud.PIN
	_click(Rect2(dot,Vector2.ZERO),true)
	_check(b.hero.goal.distance_to(b.fire_pos) < 1, "raised fire pin still orders a move to the actual fire")
	dot = hud._map_pos(road,b.camp_pos)+hud.PIN
	_click(Rect2(dot,Vector2.ZERO))
	_check(_centered(b.camp_pos), "pin click pans to camp")
	var click: Vector2 = hud.MAP.position + hud.MAP.size*Vector2(0.7,0.8)
	_click(Rect2(click,Vector2.ZERO))
	_check(_centered(road.position+road.size*Vector2(0.7,0.8)), "road map preserves free camera clicks")
	game._pan(game.VIEW.position)
	_check(hud.map_region(b).size == b.WORLD_SIZE, "panning away restores the overview")
	_key(KEY_B)
	b.hero.pos = Vector2(100,100)
	_check(hud.map_region(b).size == b.WORLD_SIZE, "a distant hero remains on the chart")
	for count in [3,6]:
		game.start_run("journey",count)
		b = game.battle
		_clear(b.camp)
		for h in b.party: h.pos += Vector2.RIGHT*380
		game._choose(range(count))
		var elite: Vector2 = hud._map_pos(road,b.elite_pos)+hud.PIN
		_click(Rect2(elite,Vector2.ZERO))
		_check(_centered(b.elite_pos), "elite pin moves camera")
		dot = hud._map_pos(road,b.fire_pos)+hud.PIN
		_click(Rect2(dot,Vector2.ZERO),true)
		for i in 400:
			game._process(DT)
			if b.rest_blocker().is_empty(): break
		_check(b.rest_blocker().is_empty(), "one fire pin order gathers %d heroes" % count)
	game.start_run("journey",3)


func _rest() -> void:
	var b = game.battle
	_key(KEY_P)
	_key(KEY_F)
	_check(game.tactical_pause and game.journey_dialog == "" and b.rests == 0, "pause cannot trigger rest")
	_key(KEY_P)
	b.party[1].pos = b.fire_pos + Vector2.LEFT * (b.FIRE_RADIUS+5)
	_click(game.hud.REST)
	_check(game.journey_dialog == "" and game.toast == b.rest_blocker(), "explain which hero is missing")
	b.party[1].hp = 0
	b.party[0].hp -= 90
	game._process(DT)
	var before: float = b.clock
	_click(game.hud.REST)
	_check(game.journey_dialog == "rest" and b.rests == 0, "requires confirmation")
	_key(KEY_R)
	_key(KEY_P)
	_key(KEY_Z)
	_click(game.hud._tab(0))
	game._process(0.25)
	_check(b == game.battle and b.clock == before and b.hero.potions == 2, "rest modal captures world and UI input")
	_key(KEY_ESCAPE)
	_check(game.journey_dialog == "" and b.rests == 0 and b.party[1].dead, "cancel keeps the casualty")
	_key(KEY_F)
	_click(game.hud.CONFIRM)
	_key(KEY_ENTER)
	_check(game.journey_dialog == "" and b.rests == 1 and b == game.battle, "confirmed rest fires once, without restarting")
	_check(game.selected.size() == 3 and b.party[1].hp > 0, "revived hero rejoins the selection")
	_click(game.hud._member(1,3))
	_check(b.hero.party_index == 1 and b.hero.hp == b.hero.max_hp, "revived hero can be selected")


func _clear(group: Dictionary) -> void:
	for u in group.members.duplicate():
		game.battle.strike(game.battle.hero,u,u.max_hp*10,"pure")
	game._process(DT)


func _reward() -> void:
	var b = game.battle
	_key(KEY_E)
	_check(game.journey_dialog == "", "reward locked before clear")
	_clear(b.camp)
	_check(b.reward_available() and b.phase == "fight", "first clear unlocks reward without ending run")
	_click(game.hud.GOAL)
	_check(_centered(b.elite_pos), "goal now points to the elite camp")
	_key(KEY_B)
	_check(_centered(b.fire_pos), "B locates the fire")
	_click(game.hud.REWARD)
	_check(game.journey_dialog == "reward", "reward button opens hero chooser")
	_click(game.hud.MAP,true)
	_check(b.reward_available() and game.journey_dialog == "" and b.order_log.is_empty(), "right click cancels without moving")
	_key(KEY_F)
	_key(KEY_ENTER)
	_check(b.rests == 2 and b.reward_available(), "Enter confirms rest without losing deferred mail")
	b.party[2].hp = 0
	game._process(DT)
	_key(KEY_E)
	_key(KEY_3)
	_check(game.journey_dialog == "reward" and b.reward_owner == -1, "dead hero cannot receive the mail")
	var owner: int = b.hero.party_index
	_click(game.hud._recipient(1,3))
	_check(b.reward_owner == 1 and b.hero.party_index == owner and game.journey_dialog == "", "reward follows clicked portrait, not focus")
	_key(KEY_E)
	_check(game.journey_dialog == "", "no second copy")


func _finish() -> void:
	var old = game.battle
	_key(KEY_R)
	var b = game.battle
	_check(old != b and b.rests == 0 and b.reward_owner < 0 and not b.camp_cleared, "R clears run progress")
	_clear(b.camp)
	_key(KEY_E)
	_key(KEY_1)
	_check(b.reward_owner == 0 and game.journey_dialog == "", "number selects the matching portrait")
	_clear(b.elite)
	_key(KEY_F)
	_check(b.phase == "won" and b.rests == 0 and game.journey_dialog == "", "victory blocks rest")
	_click(game.hud.RETRY)
	_check(game.battle != b and game.battle.mode == "journey", "retry returns to expedition")
	for h in game.battle.party: h.hp = 0
	game._process(DT)
	_key(KEY_F)
	_check(game.battle.phase == "lost" and game.journey_dialog == "", "wipe cannot be reversed from the dialog")
	_key(KEY_F1)
	_check(game.battle.mode == "practice", "practice remains available after loss")
