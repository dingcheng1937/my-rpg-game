extends Node2D
## The scene owns input, presets and the viewport. The combat clock lives in Battle.
const Battle = preload("res://scenes/auto_battle/battle.gd")
const Roster = preload("res://scenes/auto_battle/roster.gd")
const Board = preload("res://scenes/auto_battle/board.gd")
const Hud = preload("res://scenes/auto_battle/hud.gd")
const Grove = preload("res://scenes/wave_trial/arena.gd")
const Actors = preload("res://scenes/auto_battle/actors.gd")
const SMALL := [["ranger","mage"], ["vanguard"], ["guard"], ["healer","sniper"]]
const LEGION := [
	["ranger","mage","healer","mage","sniper"],
	["vanguard","guard","vanguard","guard","vanguard"],
	["guard","vanguard","guard","vanguard","guard"],
	["mage","healer","ranger","ranger","sniper"]
]
const KINDS := ["vanguard", "ranger", "mage", "guard", "healer", "sniper"]
const SPEEDS := [0.5, 1, 2, 4]
const SCROLL_ROWS := 3
const NONE := Vector2i(-1, -1)
const SOUNDS := {
	"start":preload("res://Audio/Sounds/Menu/Accept3.wav"),
	"move":preload("res://Audio/Sounds/Menu/Accept.wav"),
	"hit":preload("res://Audio/Sounds/Hit & Impact/Hit1.wav"),
	"shot":preload("res://Audio/Sounds/Whoosh & Slash/Launch.wav"),
	"heal":preload("res://Audio/Sounds/Magic & Skill/Heal.wav"),
	"magic":preload("res://Audio/Sounds/Magic & Skill/Magic1.wav"),
	"loss":preload("res://Audio/Sounds/Menu/Cancel.wav"),
}

@export var column_capacity := 5
var board := Board.new()
var hud := Hud.new()
var actors := Actors.new()
var battle := Battle.new()
var book := {}
var formation: Array = []
var legion := true
var phase := "edit"
# Finish visible row transitions when paused. Resuming must not rewind a replacement.
var settled_us := -1
var paused := false:
	set(value):
		paused = value
		if value: settled_us = battle.now_us
var help_open := false
var muted := false
var skills := true
var speed := 0
var rows := 0
var scroll := 0
var visible_rows: Array[int] = []
var clock := 0.0
var history := []
var log_scroll := 0
var previous_result := ""
var last_result := ""
var cursor := Vector2(-100,-100)
var hovered := NONE
var source := NONE
var destination := NONE
var chosen := ""
var toast := ""
var toast_time := 0.0
# Track active combatants by ID, never by the screen slot under the pointer.
var drag_id := -1
var drop_id := -1
var focus_id := -1
var swap_preview := {}
var _paused_before_drag := false
var _grab_scroll := 0
var _voices: Array[AudioStreamPlayer] = []
var _pressed := false
var _origin := Vector2.ZERO
var _picked := false


func _ready() -> void:
	column_capacity = maxi(2, column_capacity)
	get_window().title = "烬林 · 演武场  |  战术换位"
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var music := get_node_or_null("/root/SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	for kind in KINDS:
		book[kind] = Roster.make(kind)
	var grove := Grove.new()
	grove.position.y = 58
	grove.scale.y = 500.0 / 608.0
	add_child(grove)
	board.game = self
	hud.game = self
	add_child(board)
	add_child(hud)
	for i in 4:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -13
		add_child(voice)
		_voices.append(voice)
	_preset(true)


func sound(key: String) -> void:
	if muted or DisplayServer.get_name() == "headless": return
	for voice in _voices:
		if not voice.playing:
			voice.stream = SOUNDS[key]
			voice.play()
			break


func _process(delta: float) -> void:
	toast_time = maxf(0, toast_time - delta)
	if not help_open and not paused:
		if phase == "fight":
			advance(delta * SPEEDS[speed])
		else:
			clock += delta
	board.queue_redraw()
	hud.queue_redraw()


func _preset(full: bool) -> void:
	legion = full
	formation = SMALL.duplicate(true)
	if full:
		formation = [[], [], [], []]
		for col in 4:
			for row in column_capacity:
				formation[col].append(LEGION[col][row % LEGION[col].size()])
	scroll = 0
	_edit()


func _edit() -> void:
	_end_drag()
	phase = "edit"
	focus_id = -1
	paused = false
	settled_us = -1
	history.clear()
	log_scroll = 0
	toast_time = 0
	_clear_pick()
	battle.setup(formation, skills)
	_update_rows()


func max_scroll() -> int:
	return maxi(0, rows - 1 - SCROLL_ROWS)


func _update_rows() -> void:
	rows = battle.row_count()
	scroll = clampi(scroll, 0, max_scroll())
	visible_rows.clear()
	for i in range(mini(SCROLL_ROWS, rows - 1)):
		visible_rows.append(scroll + i)
	# One shared logical row across all four columns, even if only one cell is occupied.
	if rows > 0: visible_rows.append(rows - 1)
	hovered = board.slot_at(cursor)


func scroll_by(amount: int) -> void:
	if help_open or phase == "result": return
	scroll = clampi(scroll + amount, 0, max_scroll())
	focus_id = -1
	_update_rows()
	if drag_id >= 0: _drag_over()


func start() -> void:
	if count(0) == 0 or count(1) == 0:
		_note("双方至少各上阵一名角色")
		return
	_edit()
	phase = "fight"
	hovered = NONE
	clock = 0.0
	sound("start")


func advance(seconds: float) -> void:
	if phase != "fight" or paused or help_open: return
	_record(battle.advance(seconds))


func _step_action() -> void:
	if phase != "fight" or help_open or drag_id >= 0: return
	paused = true
	_record(battle.step())


func _record(events: Array) -> void:
	clock = battle.elapsed()
	if paused: settled_us = battle.now_us
	if not events.is_empty():
		if log_scroll > 0: log_scroll += events.size()
		history.append_array(events)
		if rows != battle.row_count(): _update_rows()
		if focus_id >= 0:
			var tracked: Dictionary = battle.units[focus_id]
			if tracked.hp <= 0 or tracked.row not in visible_rows: focus_id = -1
		# A volley shares its effects. Avoid stacking dozens of identical samples.
		var sounds := {}
		for ev in events:
			match ev.skill:
				"治疗": sounds.heal = true
				"穿林箭","狙击": sounds.shot = true
				"炎潮": sounds.magic = true
				Battle.SWAP_SKILL: sounds.move = true
				"等待": pass
				_: sounds.hit = true
		for key in sounds: sound(key)
	if battle.winner != -1:
		phase = "result"
		focus_id = -1
		previous_result = last_result
		var hp := remaining_hp()
		last_result = "%.2f 秒    我方 %d    敌方 %d" % [battle.elapsed(),hp[0],hp[1]]
		paused = false
		log_scroll = 0
		sound("heal" if battle.winner == 0 else "loss")


func remaining_hp() -> Array:
	var hp := [0,0]
	for unit in battle.units:
		hp[unit.team] += unit.hp
	return hp


func count(team: int) -> int:
	return formation[team * 2].size() + formation[team * 2 + 1].size()


func occupant(cell: Vector2i) -> String:
	if cell == NONE or cell.y >= formation[cell.x].size(): return ""
	return formation[cell.x][cell.y]


func _note(message: String) -> void:
	toast = message
	toast_time = 1.8


func _clear_pick() -> void:
	destination = NONE
	source = NONE
	chosen = ""
	_pressed = false
	_picked = false


func _remove(cell: Vector2i) -> void:
	if occupant(cell).is_empty(): return
	formation[cell.x].remove_at(cell.y)
	sound("move")
	_edit()


func _place(dest: Vector2i) -> void:
	if chosen.is_empty() or dest == NONE: return
	var old := occupant(dest)
	var moving := source != NONE
	var n: int = formation[dest.x].size()
	if old.is_empty() and (n >= column_capacity or dest.y != n):
		_note("每列最多 %d 人，已上阵的角色可以互换" % column_capacity)
		return
	if moving:
		if not old.is_empty(): formation[source.x][source.y] = old
		else: formation[source.x].remove_at(source.y)
	if old.is_empty(): formation[dest.x].append(chosen)
	else: formation[dest.x][dest.y] = chosen
	sound("move")
	_edit()


## Prefer the most endangered offscreen ally and keep row labels in logical coordinates.
func offscreen_ally() -> Dictionary:
	if phase != "fight" or drag_id >= 0 or max_scroll() == 0: return {}
	var best: Dictionary = {}
	for u in battle.units:
		if u.team != 0 or u.row in visible_rows or not battle.critical(u): continue
		if best.is_empty() or u.hp * best.max_hp < best.hp * u.max_hp:
			best = u
	return best


func _locate() -> void:
	var ally := offscreen_ally()
	if ally.is_empty(): return
	paused = true
	scroll = clampi(ally.row - 1,0,max_scroll())
	_update_rows()
	focus_id = ally.id
	sound("move")


func _begin_drag(u: Dictionary) -> void:
	if u.is_empty() or u.team != 0 or drag_id >= 0: return
	if not battle.can_grab(u.id):
		if battle.swap_remaining() > 0:
			_note("换位冷却中")
		return
	_origin = cursor
	_grab_scroll = scroll
	_paused_before_drag = paused
	paused = true
	drag_id = u.id
	focus_id = -1
	toast_time = 0


func _drag_over() -> void:
	var target: Dictionary = board.unit_at(cursor)
	var next_id: int = target.get("id",-1)
	if not battle.can_swap(drag_id,next_id): next_id = -1
	if drop_id == next_id: return
	drop_id = next_id
	swap_preview = battle.preview_swap(drag_id,drop_id)


func _end_drag(commit := false) -> void:
	if drag_id < 0: return
	var order: Dictionary = {}
	var dragged := cursor.distance_to(_origin) >= 6 or scroll != _grab_scroll
	if commit and dragged and phase == "fight" and not help_open:
		var released: Dictionary = board.unit_at(cursor)
		var released_id: int = released.get("id",-1)
		if drop_id < 0 or drop_id == released_id:
			order = battle.swap_allies(drag_id,released_id)
	drag_id = -1
	drop_id = -1
	swap_preview = {}
	paused = _paused_before_drag
	if not order.is_empty():
		_record([order])
		log_scroll = 0
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_end_drag()
		_clear_pick()


func _button(key: String) -> void:
	match key:
		"back": _edit()
		"small","legion","reset":
			_preset(legion if key == "reset" else key == "legion")
			sound("move")
		"skills":
			skills = not skills
			_edit()
		"go": start()
		"pause":
			paused = not paused
			focus_id = -1
		"alert": _locate()
		"step": _step_action()
		"up": scroll_by(-1)
		"down": scroll_by(1)
		"latest": log_scroll = 0
		"speed": speed = (speed + 1) % SPEEDS.size()
		"sound":
			muted = not muted
			if muted:
				for voice in _voices: voice.stop()
			else: sound("move")
		"help":
			_clear_pick()
			help_open = not help_open


func _key(code: Key) -> void:
	if drag_id >= 0:
		match code:
			KEY_ESCAPE: _end_drag()
			KEY_PAGEUP, KEY_UP: scroll_by(-1)
			KEY_PAGEDOWN, KEY_DOWN: scroll_by(1)
		return
	if code == KEY_ESCAPE:
		if help_open: help_open = false
		elif phase != "edit": _edit()
		else: _clear_pick()
		return
	if help_open: return
	match code:
		KEY_SPACE: _button("pause" if phase == "fight" else "go")
		KEY_RIGHT: _step_action()
		KEY_PAGEUP, KEY_UP: scroll_by(-1)
		KEY_PAGEDOWN, KEY_DOWN: scroll_by(1)
		KEY_M: _button("sound")
		KEY_TAB: _button("speed")
		KEY_R:
			if phase == "edit": _button("reset")
			else: _edit()
		KEY_DELETE:
			if phase == "edit": _remove(source if source != NONE else hovered)


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		_key(e.keycode)
		return
	if not (e is InputEventMouseMotion or e is InputEventMouseButton): return
	cursor = e.position
	if drag_id >= 0:
		if e is InputEventMouseButton:
			if e.canceled or (e.pressed and e.button_index == MOUSE_BUTTON_RIGHT):
				_end_drag()
			elif not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_end_drag(true)
			elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				scroll_by(1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		else:
			_drag_over()
			Input.set_default_cursor_shape(Input.CURSOR_CAN_DROP if drop_id >= 0 else Input.CURSOR_DRAG)
		return
	hovered = board.slot_at(cursor)
	var key := hud.button_at(cursor)
	var pick := hud.card_at(cursor)
	var unit: Dictionary = board.unit_at(cursor)
	var hand := not key.is_empty() or pick != "" or hovered != NONE
	if not unit.is_empty():
		focus_id = -1
		hand = unit.team == 0 and battle.can_grab(unit.id)
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hand else Input.CURSOR_ARROW)
	if not e is InputEventMouseButton or e.canceled: return
	if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if e.pressed and not help_open:
			var direction := 1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			if cursor.y >= 550 and cursor.x < 720 and phase != "edit":
				focus_id = -1
				log_scroll = clampi(log_scroll - direction, 0, maxi(0, history.size()-3))
			elif cursor.y >= 62 and cursor.y < 550:
				scroll_by(direction)
		return
	if e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		if help_open: help_open = false
		elif phase == "edit":
			if not chosen.is_empty() or destination != NONE: _clear_pick()
			else: _remove(hovered)
		return
	if e.button_index != MOUSE_BUTTON_LEFT: return
	if e.pressed and key != "":
		_button(key)
		return
	if phase == "fight" and not help_open and e.pressed:
		focus_id = -1
		_begin_drag(unit)
		return
	if help_open or phase != "edit": return
	if e.pressed:
		_origin = cursor
		_pressed = true
		_picked = false
		if pick != "":
			if destination != NONE:
				chosen = pick
				_place(destination)
				return
			source = NONE
			chosen = "" if chosen == pick else pick
			_picked = true
		elif hovered == NONE: _clear_pick()
		elif chosen.is_empty():
			chosen = occupant(hovered)
			if chosen.is_empty():
				destination = hovered if destination != hovered else NONE
			else:
				destination = NONE
				source = hovered
			_picked = true
	elif _pressed:
		_pressed = false
		if _picked and cursor.distance_to(_origin) < 6 and (source == NONE or source == hovered): return
		if hovered != NONE: _place(hovered)
		elif cursor.distance_to(_origin) >= 6: _clear_pick()
