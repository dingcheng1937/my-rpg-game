extends SceneTree
## Exercise the scene's keyboard and mouse handlers on a fixed wall clock.
## Only wounds and deaths are staged. Hunt uses its live opening encounter.
const Main = preload("res://scenes/rpg/main.tscn")
const VIEW := Rect2(0, 64, 1280, 540)
const DT := 1.0 / 60.0
var game
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	game = Main.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	var cases := [_selection, _orders, _map, _casting, _supplies, _time_and_camera,
			_pause, _roster, _casualties]
	if not "--practice" in OS.get_cmdline_user_args(): cases.append_array([_hunt,_disengage])
	for test in cases:
		# A script error in a case must not look like a successful early return.
		_check(test.call() == true, "%s completed" % test.get_method())
	game.queue_free()
	await process_frame
	print("RPG input: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _frames(count: int) -> void:
	for i in count:
		game._process(DT)


func _key(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	game._input(event)


func _motion(point: Vector2, drag := Vector2.ZERO) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.relative = drag
	if drag != Vector2.ZERO:
		event.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	game._input(event)


func _button(point: Vector2, button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = button
	event.pressed = down
	game._input(event)


func _click(point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_motion(point)
	_button(point, button, true)
	_button(point, button, false)


func _screen(world: Vector2) -> Vector2:
	return world + game.field.position


func _selection() -> bool:
	var b = game.battle
	_check(b.mode == "practice" and b.phase == "fight" and b.party.size() == 3, "practice opens with three members")
	_check(b.hero.party_index == 0 and b.hero.build.melee, "guard starts selected")
	_key(KEY_2)
	_check(b.hero.party_index == 1 and b.loadout == b.party[1].build and b.loadout.ranger, "2 selects ranger and build")
	var portrait := Vector2(443, 660)
	_check(game.hud.action_at(portrait) == ["select", 2], "third portrait hit region")
	_click(portrait)
	_check(b.hero.party_index == 2 and b.hero.id == b.party[2].id, "portrait selects mage")
	_key(KEY_6)
	_check(b.hero.party_index == 2, "empty number does not change selection")
	return true


func _orders() -> bool:
	game.start_run("practice", 3)
	var b = game.battle
	var guard: Dictionary = b.party[0]
	var archer: Dictionary = b.party[1]
	var mage_start: Vector2 = b.party[2].pos
	var goal: Vector2 = guard.pos + Vector2(-110, 158)
	_click(_screen(goal), MOUSE_BUTTON_RIGHT)
	_check(guard.order == "move" and guard.goal.distance_to(goal) < 2, "right click sets world destination")
	_key(KEY_2)
	_motion(_screen(archer.pos + Vector2(0, -140)))
	_key(KEY_A)
	_check(archer.order == "attack_move" and guard.order == "move", "A does not replace another member's move")
	_key(KEY_S)
	var start: Vector2 = guard.pos
	var stopped: Vector2 = archer.pos
	_frames(30)
	_check(archer.order == "idle" and archer.pos.is_equal_approx(stopped), "S stops only selected archer")
	_check(guard.pos.distance_to(start) > 10 and guard.goal.distance_to(goal) < 2, "guard keeps original world goal")
	_check(b.party[2].pos.is_equal_approx(mage_start), "no automatic following")
	return true


func _map() -> bool:
	game.start_run("practice", 3)
	var b = game.battle
	var rect: Rect2 = game.hud.MAP
	var click := rect.position + rect.size * Vector2(0.68,0.56)
	var goal: Vector2 = (click - rect.position) / rect.size * b.WORLD_SIZE
	_key(KEY_2)
	_click(click)
	_check(_screen(goal).distance_to(VIEW.get_center()) < 1, "map pans to world point")
	_check(b.order_log.is_empty(), "looking on map sends no orders")
	_click(click,MOUSE_BUTTON_RIGHT)
	_check(b.order_log.size()==1 and b.order_log[0].unit==b.party[1].id, "map right click sends exactly one order")
	_check(b.party[1].goal.distance_to(goal)<1, "map uses world destination")
	_key(KEY_3)
	_click(_screen(b.hero.pos+Vector2(33,-58)),MOUSE_BUTTON_RIGHT)
	_check(b.party[1].goal.distance_to(goal)<1 and b.party[0].orders==0 and b.party[2].orders==1,"map no longer owns focus")
	return true


func _casting() -> bool:
	game.start_run("practice", 3)
	var b = game.battle
	var archer: Dictionary = b.party[1]
	var mana: float = archer.mp
	_key(KEY_2)
	_key(KEY_Q)
	_check(game.aim_slot == 0, "Q enters aim mode")
	_key(KEY_1)
	_check(game.aim_slot == -1, "switch cancels unconfirmed aim")
	_click(_screen(b.hero.pos + Vector2(96, 70)))
	_frames(18)
	_check(archer.mp == mana and archer.cd[0] == 0 and b.hero.cd[0] == 0, "stale click spends neither member's skill")
	_key(KEY_2)
	_click(Vector2(592, 660))
	_check(game.aim_slot == 0, "HUD Q enters aim mode")
	_click(_screen(archer.pos + Vector2(160, 0)))
	_check(game.aim_slot == -1 and archer.order == "cast", "left click commits the ranger order")
	_key(KEY_3)
	_key(KEY_S)
	_frames(40)
	_check(archer.mp < mana and archer.cd[0] > 0, "committed Q releases after switch and S on mage")
	_check(b.hero.party_index == 2 and b.hero.cd[0] == 0 and b.party[0].cd[0] == 0, "no other member spends Q")
	return true


func _supplies() -> bool:
	game.start_run("practice", 3)
	var b = game.battle
	var guard: Dictionary = b.party[0]
	var archer: Dictionary = b.party[1]
	var initial: bool = guard.hold
	var stock: int = guard.potions
	var other: int = archer.potions
	_key(KEY_H)
	_check(guard.hold != initial, "H toggles stance")
	_click(Vector2(780, 660))
	_check(guard.hold == initial, "HUD toggles stance back")
	guard.hp -= 120.0
	var wounded: float = guard.hp
	_key(KEY_2)
	_frames(30)
	_check(guard.potions == stock, "injured companion saves its potion")
	_key(KEY_1)
	_key(KEY_Z)
	_frames(3)
	_check(guard.potions == stock - 1 and guard.hp > wounded, "Z heals and consumes one potion")
	_check(archer.potions == other, "potion count belongs to the user")
	return true


func _time_and_camera() -> bool:
	game.start_run("practice", 3)
	var b = game.battle
	var start: float = b.clock
	var charge: float = game.slow_left
	_key(KEY_SHIFT)
	_frames(60)
	_check(game.slowing and absf(b.clock - start - 0.25) < 0.02, "one real second advances one quarter battle second")
	_check(absf(game.slow_left - charge + 1.0) < 0.01, "charge drains on real time")
	var origin: Vector2 = game.field.position
	var center := VIEW.get_center()
	var delta := Vector2(124, 61)
	_button(center, MOUSE_BUTTON_MIDDLE, true)
	_motion(center + delta, delta)
	_button(center + delta, MOUSE_BUTTON_MIDDLE, false)
	_frames(1)
	_check(game.field.position.distance_to(origin + delta) < 2, "camera drag stays at full speed")
	var goal: Vector2 = b.hero.pos + Vector2(-58, 116)
	_click(_screen(goal), MOUSE_BUTTON_RIGHT)
	_check(b.hero.order == "move" and b.hero.goal.distance_to(goal) < 2, "panned view maps clicks to world")
	_key(KEY_2)
	_check(b.hero.party_index == 1 and game.slowing, "selection responds during slow time")
	_key(KEY_SPACE)
	_frames(1)
	_check(_screen(b.hero.pos).distance_to(center) < 2, "Space refocuses selected member")
	_frames(178)
	_check(absf(b.clock-start-1.0)<0.02 and absf(game.slow_left-2.0)<0.01,"four real seconds consume four seconds, advance one")
	_key(KEY_SHIFT, false)
	var remaining: float = game.slow_left
	start = b.clock
	_frames(30)
	_check(not game.slowing and absf(b.clock - start - 0.5) < 0.02, "release restores full speed")
	_check(game.slow_left == remaining, "idle time does not replenish charge")
	_key(KEY_SHIFT)
	_frames(320)
	_check(not game.slowing and game.slow_left <= 0.001, "slow time ends at zero")
	_key(KEY_SHIFT, false)
	return true


func _pause() -> bool:
	game.start_run("practice", 3)
	_key(KEY_ESCAPE)
	_check(game.paused, "Esc opens pause")
	var b = game.battle
	var frozen: float = b.clock
	var charge: float = game.slow_left
	_key(KEY_2)
	_key(KEY_SHIFT)
	_click(Vector2(390, 300), MOUSE_BUTTON_RIGHT)
	_frames(30)
	_key(KEY_SHIFT, false)
	_check(b.clock == frozen and game.slow_left == charge, "pause freezes battle and charge")
	_check(b.hero.party_index == 0 and b.hero.order == "idle", "pause blocks commands")
	_key(KEY_ESCAPE)
	_frames(3)
	_check(not game.paused and b.clock > frozen, "Esc resumes")
	return true


func _roster() -> bool:
	game.start_run("practice", 1)
	_key(KEY_2)
	_check(game.battle.party.size() == 1 and game.battle.hero.party_index == 0, "solo has no phantom members")
	_click(Vector2(696, 30))
	_check(game.battle.party.size() == 2, "HUD adds one member")
	_click(Vector2(580, 30))
	_check(game.battle.party.size() == 1, "HUD removes one member")
	game.start_run("practice", 6)
	var ids := {}
	for key in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]:
		_key(key)
		var u: Dictionary = game.battle.hero
		_check(u.party_index == ids.size() and not ids.has(u.id), "unique selection for key %d" % key)
		ids[u.id] = true
	_check(game.battle.party.size() == 6 and ids.size() == 6, "six independently selectable members")
	return true


func _casualties() -> bool:
	game.start_run("practice", 3)
	var b = game.battle
	_key(KEY_2)
	_key(KEY_Q)
	b.hero.hp = 0
	_frames(3)
	_check(b.phase == "fight" and b.hero.hp > 0 and game.aim_slot == -1, "death transfers focus without stale aim")
	_check(b.hero.party_index == 2, "advance to next survivor in roster order")
	var alive: int = b.hero.id
	_key(KEY_2)
	_click(Vector2(271, 660))
	_check(b.hero.id == alive, "dead member cannot be selected by number or portrait")
	for u in b.party:
		u.hp = 0
	_frames(3)
	_check(b.phase == "lost", "all members down ends run")
	_key(KEY_R)
	_check(game.battle != b and game.battle.phase == "fight" and game.battle.party.size() == 3, "R restarts same size after loss")
	return true


func _hunt() -> bool:
	_key(KEY_F2)
	var b = game.battle
	_check(b.mode == "hunt" and b.phase == "fight", "F2 enters Hunt")
	var camp: Dictionary = b.squads[0]
	var captain: Dictionary = camp.members[0]
	var home: Vector2 = camp.home
	_check(camp.level == 1 and camp.members.size() == 3 and captain.kind == "guard", "live first camp")
	_key(KEY_1)
	_click(_screen(captain.pos + Vector2.UP * 24), MOUSE_BUTTON_RIGHT)
	var guard: Dictionary = b.party[0]
	_check(guard.order == "attack" and guard.target_id == captain.id, "right click on captain orders pursuit")
	_key(KEY_2)
	_key(KEY_S)
	for i in 180:
		_frames(1)
		if camp.active: break
	_check(camp.active and b.hero.party_index == 1, "unselected guard engages real enemy AI")
	_key(KEY_R)
	_check(game.battle != b and game.battle.mode == "hunt" and game.battle.squads[0].home == home, "Hunt restart repeats opening")
	_key(KEY_F3)
	_check(game.battle.mode == "pressure", "F3 enters pressure encounter")
	_key(KEY_F1)
	_check(game.battle.mode == "practice", "F1 returns to practice")
	return true


func _disengage() -> bool:
	game.start_run("hunt",3)
	var b = game.battle
	_key(KEY_SHIFT)
	_check(not game.slowing, "no slow outside battle in Hunt")
	_key(KEY_SHIFT,false)
	for h in b.party: h.hold = true
	b.party[0].pos = b.objective.home + Vector2.LEFT*100
	b.party[1].pos = b.squads[1].home + Vector2.RIGHT*100
	_frames(12)
	_key(KEY_SHIFT)
	_frames(12)
	_check(game.slowing and b.in_combat, "slow during simultaneous pulls")
	b.party[0].pos = b.squads[1].home
	b.party[2].pos = b.squads[1].home + Vector2.UP*80
	_frames(36)
	_check(not b.objective.active and b.squads[1].active and game.slowing, "one pull remains")
	# Find a clearing outside BOTH leashes and every other camp's pull range.
	var safe := Vector2.ZERO
	for x in range(400,4400,100):
		for y in range(400,2900,100):
			var p := Vector2(x,y)
			if b.squads.any(func(g):return g.home.distance_to(p)<(550 if g.active else 340)): continue
			if b.obstacles.any(func(o):return o.pos.distance_to(p)<135): continue
			safe = p
			break
		if safe!=Vector2.ZERO: break
	_check(safe!=Vector2.ZERO,"safe clearing found in current world")
	for h in b.party: h.pos = safe+Vector2(40*(h.party_index-1),0)
	_frames(48)
	_check(not b.in_combat and not game.slowing, "last disengage ends slow time")
	var left: float = game.slow_left
	_key(KEY_2)
	_frames(60)
	_check(left>0 and left<6 and left==game.slow_left,"disengage and swap never refill")
	return true
