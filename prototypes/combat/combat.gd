extends "res://prototypes/controls/controls.gd"
## All aiming and selection use the controls lab's camera transform.

const Battle = preload("res://prototypes/combat/battle.gd")
var battle := Battle.new()
var aiming := false
var muted := false


func _ready() -> void:
	get_window().title = "烬林 · 松风演武场 | 基础战斗"
	var music := get_node_or_null("/root/SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	squad = battle
	units_view.game = self
	hud.game = self
	squad.notice.connect(hud.hint)
	battle.impact.connect(units_view.hit)
	battle.released.connect(units_view.release)
	battle.cancelled.connect(units_view.cancel)
	if DisplayServer.get_name() != "headless":
		$World/Ground.generate(Course.SIZE, battle.course.obstacles)
	_launch(Battle.Drill.DUMMY)
	print_verbose("CombatLab ready ", battle.units[0].name, " ", battle.units[1].name)


func _launch(drill: int) -> void:
	_cancel_drag()
	aiming = false
	battle.start(drill, battle.bow)
	selected.assign(range(battle.party))
	groups.clear()
	zoom = 1.0
	_pan(Course.PASS - VIEW / 2)
	units_view.reset()
	hud.hint("")


func _toggle_weapon() -> void:
	if battle.party > 1:
		hud.hint("小队固定为一名弓手和两名剑士")
		return
	battle.bow = not battle.bow
	_launch(battle.drill)


func _trim() -> void:
	for i in range(selected.size() - 1, -1, -1):
		if not battle.friendly(selected[i]): selected.remove_at(i)
	if selected.is_empty() or battle.result != "": aiming = false


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_trim()


func _pick_team(point: Vector2, team: int) -> int:
	var best := -1
	var distance := INF
	for u in battle.units:
		if u.team != team or u.hp <= 0: continue
		var d: float = (u.pos - Vector2(0, 26 if u.dummy else 19)).distance_to(point)
		if d < distance and d <= (37 if u.dummy else 29):
			best = u.id
			distance = d
	return best


func pick(point: Vector2) -> int:
	return _pick_team(point, 0)


func enemy_at(point: Vector2) -> int:
	return _pick_team(point, 1)


func in_box(u: Dictionary) -> bool:
	return battle.friendly(u.id) and super.in_box(u)


func _key(event: InputEventKey) -> void:
	if event.echo: return
	if not event.pressed:
		super._key(event)
		return
	match event.keycode:
		KEY_F1, KEY_F2, KEY_F3: _launch(event.keycode - KEY_F1)
		KEY_F4: return
		KEY_R: _launch(battle.drill)
		KEY_TAB: _toggle_weapon()
		KEY_M:
			muted = not muted
			hud.hint("音效已关闭" if muted else "音效已开启")
		KEY_A:
			if event.ctrl_pressed:
				selected.assign(range(battle.party))
			elif battle.result == "" and not selected.is_empty():
				_cancel_drag()
				aiming = not aiming
			else: hud.hint("先选择队员")
		KEY_ESCAPE:
			if aiming: aiming = false
			else: super._key(event)
		_:
			var n := event.keycode - KEY_0
			if n >= 1 and n <= 9 and not event.ctrl_pressed and not groups.has(n) and not battle.friendly(n - 1):
				return
			if event.keycode == KEY_S: aiming = false
			super._key(event)
	_trim()


func _button_action(button: String) -> void:
	match button:
		"weapon": _toggle_weapon()
		"reset": _launch(battle.drill)
		"all": selected.assign(range(battle.party))
		"sound":
			muted = not muted
		_: _launch(int(button))


func _mouse(event: InputEventMouseButton) -> void:
	var left := event.button_index == MOUSE_BUTTON_LEFT
	var right := event.button_index == MOUSE_BUTTON_RIGHT
	if left and not event.pressed and _button != "":
		if _button == hud.button_at(pointer): _button_action(_button)
		_button = ""
		_trim()
		return
	if event.pressed and not panning and not boxing:
		if right and aiming:
			aiming = false
			return
		if (right or (left and aiming)) and not hud.covers(pointer):
			if battle.result != "": return
			if selected.is_empty():
				hud.hint("先选择队员")
				return
			var enemy := enemy_at(cursor())
			hud.hint("")
			if enemy != -1:
				battle.attack(selected, enemy, event.shift_pressed)
				units_view.mark(battle.units[enemy].pos)
			else:
				var action := "attack_move" if aiming else "move"
				battle.move(selected, cursor(), event.shift_pressed, action)
				units_view.confirm(event.shift_pressed, aiming)
			aiming = false
			return
	super._mouse(event)
	_trim()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT: aiming = false
