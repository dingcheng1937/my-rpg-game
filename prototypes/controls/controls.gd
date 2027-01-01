extends Node2D
## Scene-local input and camera. Orders and the first corner of a box
## selection stay in world coordinates even when the viewport moves.

const Squad = preload("res://prototypes/controls/squad.gd")
const Course = Squad.Course
const VIEW := Vector2(1280, 720)
const SIZES := [1, 3, 6]

@onready var world := $World
@onready var units_view := $World/Units
@onready var hud := $Hud
var squad := Squad.new()
var selected: Array[int] = []
var groups := {}
var camera := Vector2.ZERO
var zoom := 1.0
var pointer := Vector2(-1, -1)
var boxing := false
var anchor := Vector2.ZERO
var panning := false
var extending := false
var _arrows: Array[int] = []
var _button := ""


func _ready() -> void:
	get_window().title = "烬林 · 松风隘口 | 操控试验场"
	# F6 in the parent project also starts its music autoload.
	var music := get_node_or_null("/root/SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	units_view.game = self
	hud.game = self
	squad.notice.connect(hud.hint)
	if DisplayServer.get_name() != "headless":
		$World/Ground.generate(Course.SIZE, squad.course.obstacles)
	_restart(3)
	print_verbose("ControlsLab ready ", squad.units.size())


func _restart(count: int) -> void:
	_cancel_drag()
	squad.reset(count)
	groups.clear()
	selected.assign(range(count))
	zoom = 1.0
	_pan(Course.PASS - VIEW / 2)
	units_view.reset()
	hud.hint("")


func _collision_demo() -> void:
	_restart(3)
	var spots := [Course.START, Course.PASS, Course.START.lerp(Course.PASS, 0.5)]
	for u in squad.units:
		u.pos = spots[u.id]
		u.goal = u.pos
	squad.units[1].team = 1
	squad.units[1].dir = Vector2.LEFT
	selected.assign([0])
	# The first leg runs straight through an ally. The second meets the opponent.
	squad.move(selected, Course.START.lerp(Course.PASS, 0.7), false)
	squad.move(selected, Course.EAST, true)
	hud.hint("穿过队友，绕开红圈对手    F4 重播    R 恢复", 4.0)


func _pan(origin: Vector2) -> void:
	camera = origin.clamp(Vector2.ZERO, Course.SIZE - VIEW / zoom)
	world.scale = Vector2.ONE * zoom
	world.position = -camera * zoom


func _focus_selection() -> void:
	if selected.is_empty():
		_pan(Course.PASS - VIEW / (2 * zoom))
		return
	var center := Vector2.ZERO
	for i in selected: center += squad.units[i].pos
	_pan(center / selected.size() - VIEW / (2 * zoom))


func _physics_process(delta: float) -> void:
	squad.step(delta)
	var direction := Vector2(int(KEY_RIGHT in _arrows) - int(KEY_LEFT in _arrows),
			int(KEY_DOWN in _arrows) - int(KEY_UP in _arrows))
	if direction != Vector2.ZERO: _pan(camera + direction.normalized() * 670 * delta / zoom)


func cursor() -> Vector2:
	return camera + pointer / zoom


func box() -> Rect2:
	return Rect2(anchor, cursor() - anchor).abs()


func in_box(u: Dictionary) -> bool:
	return box().intersects(Rect2(u.pos - Vector2(15, 38), Vector2(30, 40)))


func pick(point: Vector2) -> int:
	var best := -1
	var distance := 29.0
	for u in squad.units:
		var d: float = (u.pos - Vector2(0, 19)).distance_to(point)
		if d < distance:
			best = u.id
			distance = d
	return best


func _select(extend: bool) -> void:
	var area := box()
	var hit := pick(cursor())
	if not extend: selected.clear()
	if area.size.length() * zoom < 6.0:
		if hit == -1: return
		if hit in selected: selected.erase(hit)
		else: selected.append(hit)
	else:
		for u in squad.units:
			if u.id in selected: continue
			if in_box(u): selected.append(u.id)
	selected.sort()


func _key(event: InputEventKey) -> void:
	var key := event.keycode
	if event.echo: return
	if key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		_arrows.erase(key)
		if event.pressed: _arrows.append(key)
	if not event.pressed: return
	match key:
		KEY_S:
			squad.stop(selected)
			units_view.reset()
		KEY_SPACE: _focus_selection()
		KEY_R: _restart(squad.units.size())
		KEY_F1, KEY_F2, KEY_F3: _restart(SIZES[key - KEY_F1])
		KEY_F4: _collision_demo()
		KEY_A:
			if event.ctrl_pressed: selected.assign(range(squad.units.size()))
		KEY_ESCAPE:
			if not boxing and not panning: selected.clear()
			_cancel_drag()
		_:
			if key < KEY_1 or key > KEY_9: return
			var n := key - KEY_0
			if event.ctrl_pressed:
				if selected.is_empty():
					groups.erase(n)
					hud.hint("已清除编队 %d" % n)
				else:
					groups[n] = selected.duplicate()
					hud.hint("已保存编队 %d" % n)
			elif groups.has(n):
				selected.assign(groups[n])
			elif n <= squad.units.size():
				selected.assign([n - 1])


func _mouse(event: InputEventMouseButton) -> void:
	var button: String = hud.button_at(pointer)
	if event.button_index == MOUSE_BUTTON_MIDDLE:
		panning = event.pressed
		return
	if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if boxing: _select(event.shift_pressed)
		elif _button != "" and button == _button:
			if button == "reset": _restart(squad.units.size())
			elif button == "all": selected.assign(range(squad.units.size()))
			else: _restart(int(button))
		_button = ""
		boxing = false
		return
	if not event.pressed or panning: return
	if event.button_index == MOUSE_BUTTON_RIGHT and boxing:
		_cancel_drag()
		return
	if hud.covers(pointer):
		if event.button_index == MOUSE_BUTTON_LEFT: _button = button
		return
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			anchor = cursor()
			boxing = true
		MOUSE_BUTTON_RIGHT:
			if selected.is_empty():
				hud.hint("先点选或框选队员")
				return
			squad.move(selected, cursor(), event.shift_pressed)
			units_view.confirm(event.shift_pressed)
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			var before := cursor()
			zoom = clampf(zoom + (0.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.25), 1.0, 2.0)
			_pan(before - pointer / zoom)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventWithModifiers: extending = event.shift_pressed
	if event is InputEventKey: _key(event)
	elif event is InputEventMouse:
		if event is InputEventMouseMotion and panning:
			_pan(camera - (event.position - pointer) / zoom)
		pointer = event.position
		if event is InputEventMouseButton: _mouse(event)


func _cancel_drag() -> void:
	boxing = false
	panning = false
	extending = false
	_button = ""
	_arrows.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT: _cancel_drag()
