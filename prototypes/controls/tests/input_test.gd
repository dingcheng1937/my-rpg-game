extends SceneTree
## Send events through the real viewport. Optional graphical captures go to
## the local import cache and are never needed to run the headless checks.

const Scene = preload("res://prototypes/controls/controls.tscn")
const Course = preload("res://prototypes/controls/course.gd")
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


func _mouse(point: Vector2, button: MouseButton, down: bool, shift := false) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = button
	event.pressed = down
	event.shift_pressed = shift
	root.push_input(event, true)


func _motion(point: Vector2, shift := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.shift_pressed = shift
	root.push_input(event, true)


func _click(point: Vector2, button := MOUSE_BUTTON_LEFT, shift := false) -> void:
	_mouse(point, button, true, shift)
	_mouse(point, button, false, shift)


func _key(code: Key, ctrl := false, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	event.ctrl_pressed = ctrl
	root.push_input(event, true)


func _screen(p: Vector2) -> Vector2:
	return game.world.to_global(p)


func _ticks(count: int) -> void:
	for tick in count: game._physics_process(DT)


func _capture(label: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args(): return
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	_check(img.save_png("res://.godot/controls-%s.png" % label) == OK, label)


func _run() -> void:
	game = Scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var s = game.squad
	_check(s.units.size() == 3 and game.selected == [0, 1, 2], "three selected on entry")
	await _capture("start")
	_click(Vector2(981, 45))
	_check(s.units.size() == 1 and game.selected == [0], "one-person setup")
	_click(Vector2(570, 314))
	_check(game.selected.is_empty(), "empty ground clears")
	_click(_screen(Course.EAST), MOUSE_BUTTON_RIGHT)
	_check(s.units[0].order == "idle", "no implicit order")
	_click(_screen(Course.START + Vector2.UP * 25))
	_check(game.selected == [0], "click sprite")
	_click(_screen(Course.EAST), MOUSE_BUTTON_RIGHT)
	_click(_screen(Course.START), MOUSE_BUTTON_RIGHT, true)
	_ticks(28)
	_check(s.units[0].pos.x > Course.START.x and s.queue.plans_for(0).size() == 1, "right click and shift")
	_key(KEY_S)
	var stopped: Vector2 = s.units[0].pos
	_ticks(60)
	_check(s.units[0].pos == stopped and s.queue.plans_for(0).is_empty(), "S clears future movement")
	_click(Vector2(1107, 46))
	_check(s.units.size() == 6 and game.selected.size() == 6, "six-person setup")
	_mouse(Vector2(366, 443), MOUSE_BUTTON_LEFT, true)
	_motion(Vector2(283, 230))
	await _capture("select")
	_mouse(Vector2(283, 230), MOUSE_BUTTON_LEFT, false)
	_check(game.selected == [0, 2, 4], "reverse selection box")
	var edge := _screen(s.units[1].pos) - Vector2(13, 1)
	_mouse(edge - Vector2(36, 45), MOUSE_BUTTON_LEFT, true, true)
	_motion(edge, true)
	_check(game.extending and game.in_box(s.units[1]), "preview intersects the visible edge of a sprite")
	_mouse(edge, MOUSE_BUTTON_LEFT, false, true)
	_check(game.selected == [0, 1, 2, 4], "shift box adds to the old selection")
	_click(_screen(s.units[1].pos), MOUSE_BUTTON_LEFT, true)
	_check(game.selected == [0, 2, 4], "shift removes member")
	_click(_screen(s.units[1].pos), MOUSE_BUTTON_LEFT, true)
	_check(game.selected == [0, 1, 2, 4], "shift adds member")
	_click(_screen(s.units[1].pos), MOUSE_BUTTON_LEFT, true)
	_key(KEY_1, true)
	_key(KEY_A, true)
	_check(game.selected.size() == 6, "select all")
	_key(KEY_1)
	_check(game.selected == [0, 2, 4], "recall saved group")
	_click(_screen(Course.EAST), MOUSE_BUTTON_RIGHT)
	_ticks(20)
	_check(s.units[0].pos.x > Course.START.x + 33 and s.units[1].order == "idle", "independent orders")
	_click(Vector2(90, 675))
	_check(game.selected.size() == 6, "select all button")
	_click(Vector2(1200, 48))
	_check(game.groups.is_empty() and s.units[0].order == "idle", "reset clears saved groups and paths")
	_click(_screen(Course.EAST), MOUSE_BUTTON_RIGHT)
	_click(_screen(Course.START), MOUSE_BUTTON_RIGHT, true)
	_ticks(78)
	await _capture("pass")
	var destination: Vector2 = s.units[0].goal
	var origin: Vector2 = game.camera
	_mouse(Vector2(680, 420), MOUSE_BUTTON_MIDDLE, true)
	_motion(Vector2(555, 380))
	_mouse(Vector2(555, 380), MOUSE_BUTTON_MIDDLE, false)
	_check(game.camera == origin + Vector2(125, 40) and destination == s.units[0].goal, "middle drag preserves goals")
	var before: Vector2 = game.cursor()
	_click(game.pointer, MOUSE_BUTTON_WHEEL_UP)
	_check(game.zoom > 1 and before.is_equal_approx(game.cursor()), "zoom about pointer")
	_click(_screen(s.units[0].pos + Vector2.UP * 18))
	_check(game.selected == [0], "pick in zoomed camera")
	_click(Vector2(720, 435), MOUSE_BUTTON_RIGHT)
	_check(_screen(s.units[0].goal).is_equal_approx(Vector2(720, 435)), "zoomed order lands under pointer")
	_click(Vector2(955, 674), MOUSE_BUTTON_RIGHT)
	_check(_screen(s.units[0].goal).is_equal_approx(Vector2(720, 435)), "footer consumes right click")
	_key(KEY_RIGHT)
	_ticks(130)
	_check(is_equal_approx(game.camera.x, Course.SIZE.x - 1280 / game.zoom), "world edge")
	_key(KEY_RIGHT, false, false)
	_key(KEY_SPACE)
	_check(_screen(s.units[0].pos).distance_to(Vector2(640, 360)) < 1, "space centers selection")
	_key(KEY_F2)
	_check(s.units.size() == 3 and game.zoom == 1 and game.camera == origin, "roster reset restores view")
	_mouse(Vector2(280, 360), MOUSE_BUTTON_LEFT, true)
	_motion(Vector2(370, 440))
	_mouse(Vector2(370, 440), MOUSE_BUTTON_RIGHT, true)
	_check(not game.boxing and game.selected.size() == 3, "cancel drag without moving")
	_click(_screen(Course.EAST), MOUSE_BUTTON_RIGHT)
	await _capture("order")
	_key(KEY_R)
	_check(s.units[0].order == "idle" and game.selected.size() == 3, "R resets")
	_mouse(Vector2(215, 272), MOUSE_BUTTON_LEFT, true)
	_key(KEY_LEFT)
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_ticks(8)
	_check(not game.boxing and game.camera == origin, "focus loss clears drag and held camera keys")
	_key(KEY_F4)
	_ticks(44)
	_check(game.selected == [0] and s.units[0].pos.distance_to(s.units[2].pos) < 2, "F4 passes straight through a teammate")
	_ticks(31)
	await _capture("collision")
	var closest := INF
	for tick in 130:
		_ticks(1)
		closest = minf(closest, s.units[0].pos.distance_to(s.units[1].pos))
	_check(closest >= Course.CONTACT - 0.01 and closest < 36 and s.units[0].pos == Course.EAST, "F4 takes a clear route past the opponent")
	_key(KEY_F4)
	_ticks(44)
	_key(KEY_S)
	stopped = s.units[0].pos
	_ticks(20)
	_check(s.units[0].pos == stopped and s.queue.plans_for(0).is_empty(), "emergency stop stays exact even during a crossing")
	_key(KEY_R)
	_check(game.selected.size() == 3 and s.units.all(func(u): return u.team == 0), "R restores an all-friendly squad")
	game.queue_free()
	await process_frame
	print("Controls input: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
