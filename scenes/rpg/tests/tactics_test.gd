extends SceneTree
## Exercise the tactics scene through real input events on a fixed wall clock.
## Staged damage, stun and casualties exercise the same commands as live combat.
const Main = preload("res://scenes/rpg/tactics/tactics.tscn")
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
	for test in [_selection, _hud_buttons, _map, _personal_orders, _cancel_aim, _pause, _freeze_projectile,
			_invalid_potion, _waypoints, _interrupted_queue, _stop_and_guard, _passage, _loss, _camp]:
		_check(test.call() == true, "%s completed" % test.get_method())
	game.queue_free()
	await process_frame
	print("RPG tactics: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _frames(count: int) -> void:
	for i in count:
		game._process(DT)


func _key(code: Key, ctrl := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		event.ctrl_pressed = ctrl
		game._input(event)


func _motion(point: Vector2, delta := Vector2.ZERO, shift := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.relative = delta
	event.shift_pressed = shift
	if delta != Vector2.ZERO:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(event)


func _button(point: Vector2, button: MouseButton, down: bool, shift := false) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = button
	event.pressed = down
	event.shift_pressed = shift
	if down:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT
	game._input(event)


func _click(point: Vector2, button := MOUSE_BUTTON_LEFT, shift := false) -> void:
	_motion(point, Vector2.ZERO, shift)
	_button(point, button, true, shift)
	_button(point, button, false, shift)


func _screen(world: Vector2) -> Vector2:
	return world + game.field.position


func _pick_hero(index: int, shift := false) -> void:
	_click(_screen(game.battle.party[index].pos) + Vector2.UP * 20, MOUSE_BUTTON_LEFT, shift)


func _box_all() -> void:
	var area := Rect2(_screen(game.battle.party[0].pos), Vector2.ZERO)
	for h in game.battle.party:
		area = area.expand(_screen(h.pos))
	area = area.grow(48)
	_motion(area.position)
	_button(area.position, MOUSE_BUTTON_LEFT, true)
	_motion(area.end, area.size)
	_button(area.end, MOUSE_BUTTON_LEFT, false)


func _highlight(index: int) -> void:
	for i in game.selected.size():
		if game.battle.hero.party_index == index:
			return
		_key(KEY_TAB)
	_check(false, "Tab could not reach hero %d" % index)


func _selection() -> bool:
	game.start_run("practice", 3)
	var b = game.battle
	var camera: Vector2 = game.field.position
	_check(game.selected == [0] and b.hero.party_index == 0, "initial selection is one hero")
	_pick_hero(2)
	_check(game.selected == [2] and b.hero.party_index == 2, "click a hero on the field")
	_box_all()
	_check(game.selected.size() == 3, "box selects the team")
	_pick_hero(1, true)
	_check(game.selected.size() == 2 and 0 in game.selected and 2 in game.selected, "Shift removes one")
	_key(KEY_3, true)
	_check(game.groups.has(3) and game.groups[3].size() == 2, "Ctrl+3 saves a pair")
	_pick_hero(1, true)
	_check(game.selected.size() == 3 and 1 in game.selected, "Shift restores one")
	_pick_hero(1)
	_key(KEY_3)
	_check(game.selected.size() == 2 and 0 in game.selected and 2 in game.selected, "3 recalls the saved pair")
	var first: int = b.hero.party_index
	_key(KEY_TAB)
	_check(first != b.hero.party_index and b.hero.party_index in game.selected, "Tab changes active hero")
	_key(KEY_TAB)
	_check(b.hero.party_index == first and game.selected.size() == 2, "Tab cycles without dropping selection")
	_frames(1)
	_check(game.field.position == camera, "selection and group recall leave the camera in place")
	return true


func _hud_buttons() -> bool:
	game.start_run("practice",3)
	_key(KEY_A,true)
	_check(game.selected == [0,1,2], "Ctrl+A selects all living heroes")
	_key(KEY_4,true)
	_pick_hero(2)
	_click(Vector2(167,93))
	_check(game.selected == [0,1,2] and game.battle.hero.party_index == 2,
			"click the saved group and keep the active caster")
	_click(Vector2(970,639))
	_check(game.tactical_pause, "HUD opens tactical pause")
	_motion(_screen(game.battle.SPAWN+Vector2(140,-110)))
	_key(KEY_A)
	_click(Vector2(970,639))
	_frames(1)
	for h in game.battle.party:
		_check(h.order == "attack_move" and h.orders == 1, "HUD resumes one attack-move per hero")
	return true


func _map() -> bool:
	game.start_run("practice", 3)
	var b = game.battle
	_pick_hero(1, true)
	var rect: Rect2 = game.hud.MAP
	var point := rect.position + rect.size * Vector2(0.68, 0.56)
	var world: Vector2 = (point - rect.position) / rect.size * b.WORLD_SIZE
	_click(point)
	_check(_screen(world).distance_to(game.hud.VIEW.get_center()) < 2, "map left click pans")
	_check(b.order_log.is_empty(), "looking at the map issues no orders")
	var camera: Vector2 = game.field.position
	_click(point, MOUSE_BUTTON_RIGHT)
	_frames(1)
	for i in [0, 1]:
		var h: Dictionary = b.party[i]
		_check(h.orders == 1 and h.order == "move" and h.goal.distance_to(world) < 120,
				"map sends one move near the world point for hero %d" % i)
	_check(b.party[2].orders == 0 and game.field.position == camera, "map move leaves bystander and camera alone")
	return true


func _personal_orders() -> bool:
	game.start_run("practice", 6)
	var b = game.battle
	_box_all()
	_check(game.selected.size() == 6, "six heroes selected together")
	_highlight(4)
	_key(KEY_Q)
	_key(KEY_TAB)
	_check(game.aim_slot == -1, "changing active hero cancels unconfirmed aim")
	_highlight(4)
	var caster: Dictionary = b.party[4]
	var mana: float = caster.mp
	_key(KEY_Q)
	_click(_screen(caster.pos + Vector2.RIGHT * 160))
	_key(KEY_TAB)
	_frames(45)
	_check(caster.fired == 1 and caster.mp < mana and caster.cd[0] > 0, "confirmed Q stays with its caster")
	_check(game.selected.size() == 6, "casting preserves selection")
	for h in b.party:
		h.hp -= 120.0
	var wounded: float = caster.hp
	_highlight(4)
	_key(KEY_Z)
	_frames(2)
	_check(caster.hp > wounded and caster.potions == 1, "only the active hero drinks a potion")
	for h in b.party:
		if h.id != caster.id:
			_check(h.fired == 0 and h.mp == h.max_mp and h.potions == 2,
					"hero %d keeps mana and supplies, even with the same class" % h.party_index)
	return true


func _cancel_aim() -> bool:
	game.start_run("practice", 3)
	var b = game.battle
	var guard: Dictionary = b.hero
	var goal: Vector2 = guard.pos + Vector2.UP * 135
	_click(_screen(goal), MOUSE_BUTTON_RIGHT)
	_key(KEY_Q)
	_check(game.aim_slot == 0, "Q starts aiming during movement")
	_click(_screen(guard.pos + Vector2.RIGHT * 150), MOUSE_BUTTON_RIGHT)
	_check(game.aim_slot == -1 and guard.goal == goal and guard.orders == 1,
			"right-click cancels Q without issuing a replacement move")
	_key(KEY_P)
	_key(KEY_Q)
	_key(KEY_ESCAPE)
	_check(not game.paused and game.tactical_pause and game.aim_slot == -1, "Esc cancels aim before opening help")
	_key(KEY_Q)
	_click(_screen(guard.pos + Vector2.RIGHT * 150), MOUSE_BUTTON_RIGHT)
	_check(game.aim_slot == -1 and game.plans_for(0).is_empty(), "cancelling Q in pause records no plan")
	_key(KEY_P)
	_frames(45)
	_check(guard.mp == guard.max_mp and guard.fired == 0 and guard.cd[0] == 0 and guard.orders == 1,
			"cancelled Q spends nothing and never fires on resume")
	return true


func _pause() -> bool:
	game.start_run("practice", 3)
	var b = game.battle
	var guard: Dictionary = b.party[0]
	var archer: Dictionary = b.party[1]
	var mage: Dictionary = b.party[2]
	var target: Dictionary = b.enemies[0]
	var start: Vector2 = guard.pos
	var retreat := start + Vector2(42, -152)
	var frozen: float = b.clock
	var mana: float = archer.mp
	_key(KEY_P)
	_check(game.tactical_pause and not game.paused, "P pauses combat without covering the field")
	_box_all()
	_click(_screen(target.pos + Vector2.UP * 24), MOUSE_BUTTON_RIGHT)
	for i in 3:
		var plan: Array = game.plans_for(i)
		_check(plan.size() == 1 and plan[0].action == "attack" and plan[0].target == target.id,
				"group focus fire planned for hero %d" % i)
	_highlight(1)
	_key(KEY_Q)
	_click(_screen(target.pos))
	_pick_hero(0)
	_click(_screen(retreat), MOUSE_BUTTON_RIGHT)
	_key(KEY_ESCAPE)
	_check(game.paused, "Esc opens help during tactical pause")
	_click(_screen(start + Vector2.RIGHT * 120), MOUSE_BUTTON_RIGHT)
	_frames(10)
	_key(KEY_ESCAPE)
	_check(not game.paused and game.tactical_pause, "closing help returns to tactical pause")
	for i in 3:
		var plan: Array = game.plans_for(i)
		_check(plan.size() == 1 and plan[0].action == ["move", "cast", "attack"][i],
				"replacement affects only its owner, hero %d" % i)
	_frames(60)
	_check(b.clock == frozen and guard.pos == start and b.order_log.is_empty(), "planning freezes combat")
	_check(archer.mp == mana and archer.cd[0] == 0 and archer.fired == 0, "planned Q has no cost yet")
	_key(KEY_P)
	_check(not game.tactical_pause and b.clock == frozen and b.order_log.is_empty(),
			"resume waits for a combat step")
	_frames(1)
	_check(b.order_log.size() == 3 and b.clock > frozen, "first step dispatches all three orders")
	_check(guard.order == "move" and guard.goal.distance_to(retreat) < 2, "help blocked the stray right click")
	_check(archer.order == "cast" and mage.order == "attack" and mage.target_id == target.id,
			"archer casts while mage keeps focus fire")
	_frames(59)
	_check(absf(b.clock - frozen - 1.0) < 0.02, "resume runs at full speed")
	_check(guard.pos.distance_to(start) > 10 and archer.fired == 1 and archer.mp < mana,
			"guard withdraws while archer releases one shot")
	for h in b.party:
		_check(h.orders == 1 and game.plans_for(h.party_index).is_empty(), "no repeated order for hero %d" % h.party_index)
	return true


func _freeze_projectile() -> bool:
	game.start_run("practice", 1)
	var b = game.battle
	var ranger: Dictionary = b.hero
	var dummy: Dictionary = b.enemies[0]
	# Aim Q away from the targets to start a cooldown. The following normal
	# shot must then be the sole source of damage to the stationary dummy.
	_key(KEY_Q)
	_click(_screen(ranger.pos + Vector2.UP * 160))
	for i in 120:
		_frames(1)
		if ranger.fired == 1: break
	_click(_screen(dummy.pos + Vector2.UP * 24), MOUSE_BUTTON_RIGHT)
	for i in 240:
		_frames(1)
		if not b.bolts.is_empty(): break
	_check(b.bolts.size() == 1 and ranger.cd[0] > 0, "a real ranged attack and Q cooldown overlap")
	if b.bolts.is_empty(): return false
	_key(KEY_S)
	ranger.hp -= 120.0
	var wounded: float = ranger.hp
	var stock: int = ranger.potions
	var cooldown: float = ranger.cd[0]
	var health: float = dummy.hp
	var frozen: float = b.clock
	var bolt: Dictionary = b.bolts.front()
	var pos: Vector2 = bolt.pos
	var hits: int = b.hits
	var orders: int = ranger.orders
	_key(KEY_P)
	_key(KEY_Z)
	_frames(90)
	_check(b.clock == frozen and ranger.cd[0] == cooldown, "pause freezes the clock and active skill cooldown")
	_check(b.bolts.size() == 1 and b.bolts.front().pos == pos and dummy.hp == health,
			"projectile remains suspended before impact")
	_check(ranger.hp == wounded and ranger.potions == stock and ranger.potion_left == 0,
			"planning a potion neither heals nor consumes it")
	_key(KEY_P)
	_frames(1)
	_check(bolt.pos != pos and ranger.cd[0] < cooldown, "projectile and cooldown advance again")
	_check(ranger.hp > wounded and ranger.potions == stock - 1 and ranger.potion_left > 0,
			"the potion activates on the first resumed step")
	_frames(90)
	_check(b.bolts.is_empty() and dummy.hp < health and b.hits == hits + 1, "exactly one projectile impact")
	_check(ranger.orders == orders + 1 and ranger.potions == stock - 1 and ranger.fired == 1,
			"no duplicate skill or potion after resume")
	return true


func _invalid_potion() -> bool:
	game.start_run("practice", 3)
	var hero: Dictionary = game.battle.hero
	var goal: Vector2 = hero.pos + Vector2.UP * 120
	_key(KEY_P)
	_click(_screen(goal), MOUSE_BUTTON_RIGHT)
	_key(KEY_Z)
	var plan: Array = game.plans_for(hero.party_index)
	_check(plan.size() == 1 and plan[0].action == "move" and plan[0].point == goal,
			"an unusable potion at full health preserves the planned move")
	_key(KEY_P)
	_frames(1)
	_check(hero.order == "move" and hero.goal == goal and hero.potions == 2 and hero.orders == 1,
			"only the preserved move is dispatched after resume")
	return true


func _waypoints() -> bool:
	game.start_run("practice", 3)
	var b = game.battle
	var h: Dictionary = b.party[0]
	var first: Vector2 = h.pos + Vector2(0, -125)
	var second := first + Vector2(130, 0)
	_click(_screen(first), MOUSE_BUTTON_RIGHT)
	_click(_screen(second), MOUSE_BUTTON_RIGHT, true)
	var reached := false
	for i in 360:
		_frames(1)
		if h.pos.distance_to(first) < 6:
			reached = true
		if h.orders == 2 and h.order == "idle":
			break
	_check(reached and h.pos.distance_to(second) < 3, "Shift appends a waypoint without skipping the first")
	_check(h.orders == 2 and game.plans_for(0).is_empty(), "both waypoints executed once")
	_key(KEY_P)
	_click(_screen(first), MOUSE_BUTTON_RIGHT)
	_click(_screen(second), MOUSE_BUTTON_RIGHT, true)
	for i in 3:
		_key(KEY_P)
		_key(KEY_P)
		_frames(12)
	_check(h.orders == 2 and game.plans_for(0).size() == 2, "pause toggles without a tick preserve the plan")
	_key(KEY_P)
	_frames(5)
	_check(h.orders == 3 and h.goal == first and game.plans_for(0).size() == 1, "only the first waypoint starts")
	_key(KEY_P)
	var final_point := second + Vector2.DOWN * 95
	_click(_screen(final_point), MOUSE_BUTTON_RIGHT, true)
	_frames(12)
	_check(h.goal == first and game.plans_for(0).size() == 2, "Shift in pause preserves the active and queued moves")
	_key(KEY_P)
	for i in 360:
		_frames(1)
		if h.orders == 5 and h.order == "idle": break
	_check(h.orders == 5 and b.order_log[3].point == second and h.pos.distance_to(final_point) < 3,
			"all queued moves run in sequence once after repeated pauses")
	return true


func _interrupted_queue() -> bool:
	game.start_run("practice",3)
	var b = game.battle
	var h: Dictionary = b.hero
	var target: Dictionary = b.enemies[0]
	var point: Vector2 = h.pos + Vector2(5,-125)
	_click(_screen(h.pos+Vector2.RIGHT*90),MOUSE_BUTTON_RIGHT)
	_click(_screen(target.pos+Vector2.UP*24),MOUSE_BUTTON_RIGHT,true)
	_click(_screen(point),MOUSE_BUTTON_RIGHT,true)
	h.stun = 0.5
	_frames(8)
	_check(game.plans_for(0).size() == 2 and h.orders == 1, "stun preserves queued follow-ups")
	b.strike(h,target,target.hp+1000,"pure")
	_frames(35)
	_check(h.order == "move" and h.goal == point and h.orders == 2,
			"skip a dead target, then execute the next waypoint once")
	_check(game.plans_for(0).is_empty(), "expired targets leave no stale queue")
	return true


func _stop_and_guard() -> bool:
	game.start_run("practice", 3)
	var b = game.battle
	_box_all()
	var archer: Dictionary = b.party[1]
	_click(_screen(b.enemies[0].pos + Vector2.UP * 24), MOUSE_BUTTON_RIGHT)
	_click(_screen(b.SPAWN + Vector2.UP * 150), MOUSE_BUTTON_RIGHT, true)
	for i in 180:
		_frames(1)
		if archer.attacks > 0: break
	_check(archer.attacks > 0, "ranger reaches attack range before group stop")
	_key(KEY_S)
	var position: Vector2 = archer.pos
	var attacks: int = archer.attacks
	_frames(120)
	for h in b.party:
		_check(h.stopped and h.order == "idle" and game.plans_for(h.party_index).is_empty(),
				"S stops hero %d and cancels queued movement" % h.party_index)
	_check(archer.pos == position and archer.attacks == attacks, "stopped hero does not fire at nearby targets")
	_key(KEY_H)
	_frames(120)
	_check(archer.pos == position and archer.attacks > attacks, "H re-enables ranged attacks without pursuit")
	for h in b.party:
		_check(not h.stopped and h.order == "idle", "group guard applies to hero %d" % h.party_index)
	return true


func _passage() -> bool:
	for size in [3, 6]:
		game.start_run("practice", size)
		var b = game.battle
		var goal: Vector2 = b.SPAWN + Vector2(615, 0)
		_box_all()
		_click(_screen(goal), MOUSE_BUTTON_RIGHT)
		var crossed := {}
		var closest := INF
		for tick in 600:
			_frames(1)
			for i in size:
				var pos: Vector2 = b.party[i].pos
				var local: Vector2 = pos - b.SPAWN
				if absf(local.x - 430) < 3 and absf(local.y) < 41:
					crossed[i] = true
				for j in i:
					closest = minf(closest, pos.distance_to(b.party[j].pos))
		_check(crossed.size() == size and closest > 28, "%d heroes cross between the rocks without stacking" % size)
		for h in b.party:
			_check(h.orders == 1 and h.order == "idle" and h.pos.distance_to(goal) < 95,
					"one right-click brings hero %d of %d to rest near the destination" % [h.party_index, size])
	return true


func _loss() -> bool:
	game.start_run("pressure", 3)
	var b = game.battle
	_pick_hero(1, true)
	_key(KEY_9, true)
	_highlight(1)
	_click(_screen(b.hero.pos + Vector2.LEFT * 125), MOUSE_BUTTON_RIGHT)
	_click(_screen(b.hero.pos + Vector2.LEFT * 210), MOUSE_BUTTON_RIGHT, true)
	_key(KEY_Q)
	_check(game.aim_slot == 0 and not game.plans_for(1).is_empty(), "active hero has aim and a queued move")
	b.party[1].hp = 0
	_frames(2)
	_check(b.phase == "fight" and b.hero.party_index == 0 and game.selected == [0], "surviving selected hero takes focus")
	_check(game.aim_slot == -1 and game.plans_for(1).is_empty(), "death clears aim and pending moves")
	_pick_hero(2)
	_key(KEY_9)
	_check(game.selected == [0], "group recall ignores casualties")
	for h in b.party:
		h.hp = 0
	_frames(2)
	_check(b.phase == "lost", "team wipe ends the encounter")
	_key(KEY_R)
	_check(game.battle != b and game.battle.mode == "pressure" and game.battle.phase == "fight", "R retries the encounter")
	_check(game.selected == [0] and not game.tactical_pause and not game.paused, "retry resets selection and pause")
	for i in 3:
		_check(game.plans_for(i).is_empty(), "no stale orders for hero %d after retry" % i)
	return true


func _camp() -> bool:
	game.start_run("hunt", 3)
	var b = game.battle
	var camp: Dictionary = b.objective
	var count: int = camp.members.size()
	_check(count > 1, "the first camp has several targets")
	_box_all()
	var last := -1
	var partial := false
	var planned := false
	for i in 1800:
		if b.phase != "fight" or camp.members.is_empty():
			break
		var target: Dictionary = camp.members.front()
		if target.id != last:
			_click(_screen(target.pos + Vector2.UP * 24), MOUSE_BUTTON_RIGHT)
			last = target.id
		_frames(1)
		if i == 0:
			for h in b.party:
				_check(h.order == "attack" and h.target_id == last, "hero %d focuses the first target" % h.party_index)
		if not planned and camp.active and target.hp > 0:
			planned = true
			var frozen: float = b.clock
			var foe_pos: Vector2 = target.pos
			_key(KEY_P)
			_highlight(1)
			_key(KEY_Q)
			_click(_screen(foe_pos))
			_key(KEY_TAB)
			_frames(60)
			_check(b.clock == frozen and target.pos == foe_pos and b.party[1].fired == 0,
					"tactical pause freezes live Hunt opponents")
			_key(KEY_P)
			_frames(1)
			_check(b.party[1].order == "cast" and b.party[0].target_id == last and b.party[2].target_id == last,
					"real camp resumes with one skill and two focus-fire orders")
		if b.phase == "fight" and camp.members.size() < count and not camp.members.is_empty():
			partial = true
	_check(planned and b.party[1].fired == 1, "planned ranger Q released once before victory")
	_check(partial and camp.members.is_empty() and b.phase == "won", "victory waits for the entire first camp")
	return true
