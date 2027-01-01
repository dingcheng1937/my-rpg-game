extends SceneTree
## Exercise the actual viewport. --capture is optional and needs a display.
const Scene = preload("res://prototypes/combat/combat.tscn")
const DT := 1.0 / 60.0
var game
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _key(code: Key, ctrl := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.ctrl_pressed = ctrl
	event.pressed = true
	root.push_input(event, true)


func _mouse(p: Vector2, button: MouseButton, down: bool, shift := false) -> void:
	var event := InputEventMouseButton.new()
	event.position = p
	event.button_index = button
	event.pressed = down
	event.shift_pressed = shift
	root.push_input(event, true)


func _click(p: Vector2, button := MOUSE_BUTTON_LEFT, shift := false) -> void:
	_mouse(p, button, true, shift)
	_mouse(p, button, false, shift)


func _hover(p: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = p
	root.push_input(event, true)


func _unit(i: int) -> Vector2:
	return game.world.to_global(game.battle.units[i].pos - Vector2(0, 22))


func _ticks(n: int) -> void:
	for i in n:
		game._physics_process(DT)
		game.units_view._process(DT)
		game.hud._process(DT)


func _capture(label: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args(): return
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	_check(img.save_png("res://.godot/combat-%s.png" % label) == OK, "capture " + label)


func _circle_with_one_sword() -> void:
	_key(KEY_F3)
	_click(_unit(3), MOUSE_BUTTON_RIGHT)
	_ticks(35)
	_key(KEY_3)
	var b = game.battle
	var sword: Dictionary = b.units[1]
	var only_runner := true
	# Lead the focused raider around the court with the lower swordsman.
	for i in 22:
		var point := Vector2(640, 360) + Vector2.from_angle(2.0 - i * PI / 7) * 160
		_click(point, MOUSE_BUTTON_RIGHT)
		if game.selected != [2] or b.units[2].intent != "move": only_runner = false
		_ticks(20)
	_check(only_runner and b.units[2].distance > 1000, "single swordsman leads a moving target around the court")
	_check(sword.shots >= 8 and b.cancels == 0, "other swordsman keeps striking instead of restarting every swing")


func _run() -> void:
	game = Scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.units_view.set_process(false)
	game.hud.set_process(false)
	await process_frame
	var b = game.battle
	_check(b.party == 1 and b.bow and b.drill == 0 and game.selected == [0], "start ready to shoot")
	await _capture("start")
	_click(_unit(1))
	_check(game.selected.is_empty(), "left click cannot control an enemy")
	_click(_unit(1), MOUSE_BUTTON_RIGHT)
	_check(not b.started, "no selection, no order")
	_key(KEY_A, true)
	_check(game.selected == [0] and not game.aiming, "Ctrl+A selects only living allies")
	_click(_unit(1), MOUSE_BUTTON_RIGHT)
	_hover(Vector2(606, 435))
	_ticks(8)
	_check(b.units[0].windup > 0 and b.hits == 0, "right click starts windup")
	await _capture("windup")
	_ticks(14)
	_check(b.arrows.size() == 1 and b.hits == 0, "arrow in flight")
	await _capture("arrow")
	_click(Vector2(374, 410), MOUSE_BUTTON_RIGHT)
	_ticks(21)
	_check(b.hits == 1 and b.units[0].walking and b.units[0].timer > 0, "walk after release, still deal damage")
	await _capture("hit")
	_key(KEY_R)
	_click(_unit(1), MOUSE_BUTTON_RIGHT)
	_ticks(6)
	_click(Vector2(618, 392), MOUSE_BUTTON_RIGHT)
	_ticks(3)
	_check(b.cancels == 1 and b.arrows.is_empty(), "early movement cancels")
	_key(KEY_S)
	_ticks(60)
	_check(b.hits == 0 and b.units[0].order == "idle", "S stops attacking")
	_click(Vector2(1000, 49))
	_check(not b.bow and not b.started, "click weapon to change to sword")
	_click(_unit(1), MOUSE_BUTTON_RIGHT)
	_hover(Vector2(528, 407))
	for i in 120:
		_ticks(1)
		if b.hits: break
	_ticks(3)
	_check(b.damage == 30 and b.arrows.is_empty(), "sword closes to strike")
	await _capture("blade")
	_key(KEY_TAB)
	_check(b.bow and not b.started, "Tab changes back")
	_key(KEY_A)
	_hover(Vector2(844, 385))
	await _capture("aim")
	_click(Vector2(844, 385), MOUSE_BUTTON_RIGHT)
	_check(not game.aiming and not b.started, "right click cancels attack cursor")
	_key(KEY_A)
	_key(KEY_ESCAPE)
	_check(not game.aiming and game.selected == [0], "Escape preserves selection when aiming")
	_key(KEY_A)
	_click(Vector2(844, 385))
	_ticks(2)
	_check(b.units[0].intent == "attack_move" and b.units[0].target == 1, "A then left ground acquires dummy")
	_click(Vector2(400, 360), MOUSE_BUTTON_RIGHT, true)
	_check(b.queue.plans_for(0).size() == 1, "Shift append")
	_key(KEY_S)
	_check(b.queue.plans_for(0).is_empty(), "S clears queued movement")
	_click(Vector2(800, 585), MOUSE_BUTTON_RIGHT)
	_check(b.units[0].order == "idle", "readout consumes orders")
	_key(KEY_R)
	_click(Vector2(638, 377), MOUSE_BUTTON_WHEEL_UP)
	_click(_unit(1), MOUSE_BUTTON_RIGHT)
	_check(b.units[0].target == 1 and game.zoom > 1, "right click after zoom")

	_click(Vector2(599, 46))
	_check(b.drill == 1 and game.zoom == 1 and not b.started, "pursuit button resets the view")
	_click(_unit(1), MOUSE_BUTTON_RIGHT)
	var next := -1
	for i in 840:
		if i == next: _click(_unit(1), MOUSE_BUTTON_RIGHT)
		var prev: int = b.units[0].shots
		_ticks(1)
		if b.result != "": break
		if b.units[0].shots > prev:
			_key(KEY_SPACE)
			_click(game.world.to_global(b.units[0].pos + Vector2.LEFT * 135), MOUSE_BUTTON_RIGHT)
			next = i + 20
	_check(b.result == "won" and b.hits == 12 and b.cancels == 0, "win pursuit entirely through viewport attack and move orders")
	_ticks(35)
	await _capture("pursuit")
	_click(Vector2(1194, 43))
	_check(b.drill == 1 and not b.started and b.result == "", "restart after victory")
	_key(KEY_F3)
	_check(b.party == 3 and game.selected == [0, 1, 2], "F3 selects the team")
	_mouse(Vector2(1010, 495), MOUSE_BUTTON_LEFT, true)
	_hover(Vector2(288, 222))
	_mouse(Vector2(288, 222), MOUSE_BUTTON_LEFT, false)
	_check(game.selected == [0, 1, 2], "boxing across both sides selects only allies")
	_key(KEY_2)
	_key(KEY_4, true)
	_click(Vector2(95, 677))
	_check(game.selected == [0, 1, 2], "select all button")
	_key(KEY_4)
	_check(game.selected == [1], "recall group")
	_key(KEY_A, true)
	_click(_unit(4), MOUSE_BUTTON_RIGHT)
	_ticks(20)
	_check(b.units[0].target == 4 and b.units[2].target == 4, "focus marked opponent")
	_key(KEY_1)
	_key(KEY_A)
	_click(_unit(5))
	_check(b.units[0].target == 5 and b.units[2].target == 4, "A then click a second target")
	_key(KEY_A, true)
	_hover(Vector2(620, 448))
	_ticks(61)
	await _capture("squad")
	_key(KEY_M)
	_check(game.muted, "mute")
	_click(Vector2(1124, 42))
	_check(not game.muted, "unmute")
	_circle_with_one_sword()
	_key(KEY_F2)
	_key(KEY_F1)
	_check(b.drill == 0 and not b.started and game.groups.is_empty() and b.hits == 0, "back to a fresh dummy")
	_key(KEY_A)
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_check(not game.aiming, "loss of focus disarms attack cursor")
	game.queue_free()
	await process_frame
	# The graphical replay can submit a full fight in a single render frame.
	# Give the audio mixer time to release its last stopped WAV voices.
	if DisplayServer.get_name() != "headless": await create_timer(0.25).timeout
	print("Combat input: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
