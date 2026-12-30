extends Node2D
## The input layer always sends world coordinates and addresses one member.
const Practice = preload("res://scenes/rpg/party_battle.gd")
const Hunt = preload("res://scenes/rpg/hunt_battle.gd")
const Field = preload("res://scenes/rpg/party_field.gd")
const Hud = preload("res://scenes/rpg/party_hud.gd")
const VIEW := Hud.VIEW
const SEED := 18
const SLOW_BUDGET := 6.0
const SOUNDS := {
	"hit": preload("res://Audio/Sounds/Hit & Impact/Hit1.wav"),
	"hurt": preload("res://Audio/Sounds/Hit & Impact/Hit6.wav"),
	"magic": preload("res://Audio/Sounds/Hit & Impact/Impact2.wav"),
	"arrow": preload("res://Audio/Sounds/Whoosh & Slash/Launch.wav"),
	"bolt": preload("res://Audio/Sounds/Whoosh & Slash/Whoosh2.wav"),
	"pierce": preload("res://Audio/Sounds/Whoosh & Slash/Slash3.wav"),
	"warn": preload("res://Audio/Sounds/Menu/Cancel2.wav"),
	"slam": preload("res://Audio/Sounds/Whoosh & Slash/Slash.wav"),
	"arc": preload("res://Audio/Sounds/Whoosh & Slash/Slash4.wav"),
	"heal": preload("res://Audio/Sounds/Magic & Skill/Heal.wav"),
	"pickup": preload("res://Audio/Sounds/Bonus/Coin.wav")
}

@export_enum("practice","hunt","pressure","journey","defense") var initial_mode := "practice"
@export_range(1,6) var initial_size := 3
var modes := Hud.MODES
var battle
var field: Field
var hud: Hud
var cursor := VIEW.get_center()
var slow_left := SLOW_BUDGET
var slowing := false
var paused := false
var aim_slot := -1
var toast := ""
var _toast_left := 0.0
var _dragging := false
var _following := true
var _muted := false
var _voices: Array[AudioStreamPlayer] = []
var _last_sound := {}

func _ready() -> void:
	if field == null: field = Field.new()
	if hud == null: hud = Hud.new()
	get_window().title = "烬林 · 小队试炼"
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var music := get_node_or_null("/root/SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	if DisplayServer.get_name() != "headless":
		for i in 6:
			var voice := AudioStreamPlayer.new()
			add_child(voice)
			_voices.append(voice)
	field.screen_rect = VIEW
	field.map_rect = Hud.MAP
	add_child(field)
	hud.game = self
	add_child(hud)
	if initial_mode not in modes: initial_mode = modes[0]
	for mode in modes:
		if ("--"+mode) in OS.get_cmdline_user_args(): initial_mode = mode
	start_run(initial_mode,initial_size)
	print_verbose("EmberSquad ready ",battle.mode," ",battle.party.size())

func _play(kind: String, _p: Vector2, _to: Vector2, _value: float) -> void:
	if _muted or not SOUNDS.has(kind) or battle.clock-_last_sound.get(kind,-1.0)<0.10: return
	_last_sound[kind] = battle.clock
	for voice in _voices:
		if voice.playing: continue
		voice.stream = SOUNDS[kind]
		voice.volume_db = -19
		voice.play()
		return

func _new_battle(mode: String, size: int):
	return Practice.new(mode,size,SEED) if mode=="practice" else Hunt.new(mode,size,SEED)

func _opening_hint(mode: String) -> String:
	return ["右键下令    1 – 6 切人    Q 瞄准    Esc 查看操作",
		"清除右上方第一营的三名守卫", "压力测试  ·  从第 180 秒的第一波追兵开始"][modes.find(mode)]

func start_run(mode: String, size: int) -> void:
	if not mode in modes or size < 1 or size > Practice.MAX_MEMBERS: return
	if battle != null:
		battle.cue.disconnect(_play)
		battle.notice.disconnect(_notify)
	battle = _new_battle(mode,size)
	paused = false
	aim_slot = -1
	slow_left = SLOW_BUDGET
	slowing = false
	_last_sound.clear()
	battle.notice.connect(_notify)
	battle.cue.connect(_play)
	field.bind(battle)
	_focus()
	_notify(_opening_hint(mode))
	_render(0.0)

func _notify(message: String) -> void:
	toast = message
	_toast_left = 3.0

func _pan(offset: Vector2) -> void:
	field.position = offset.clamp(VIEW.end-battle.WORLD_SIZE,VIEW.position).round()

func _focus() -> void:
	_following = true
	_dragging = false
	_pan(VIEW.get_center()-battle.hero.pos)

func select_member(index: int) -> void:
	if not battle.select_member(index): return
	aim_slot = -1
	_focus()

func _toggle_pause() -> void:
	paused = not paused
	_dragging = false
	slowing = false
	aim_slot = -1

func _action(action: Array) -> void:
	if action.is_empty(): return
	var size: int = battle.party.size()
	match action[0]:
		"mode": start_run(modes[action[1]],size)
		"restart": start_run(battle.mode,size)
		"size": start_run(battle.mode,size+action[1])
		"help","resume": _toggle_pause()
		"focus": _focus()
		"select": select_member(action[1])
		"skill":
			if aim_slot == 0: aim_slot = -1
			elif battle.hero.stun>0: _notify("受控中，暂时无法施法")
			elif battle.hero.cd[0]>0 or battle.hero.order=="cast": _notify("技能尚未就绪")
			elif battle.hero.mp<battle.cost(0): _notify("法力不足")
			else: aim_slot = 0
		"stop","stance","potion":
			aim_slot = -1
			if not battle.command(action[0]): _notify("满血、受控或药剂不可用")

func _keyboard(key: Key) -> void:
	if key == KEY_ESCAPE:
		if aim_slot >= 0: aim_slot = -1
		elif battle.phase == "fight": _toggle_pause()
		return
	if paused: return
	if key == KEY_R: _action(["restart"])
	elif key >= KEY_F1 and key < KEY_F1 + modes.size(): _action(["mode",key-KEY_F1])
	elif key in [KEY_EQUAL,KEY_PLUS,KEY_KP_ADD]: _action(["size",1])
	elif key in [KEY_MINUS,KEY_KP_SUBTRACT]: _action(["size",-1])
	elif battle.phase != "fight": return
	elif key >= KEY_1 and key <= KEY_6: select_member(key-KEY_1)
	else:
		match key:
			KEY_Q: _action(["skill"])
			KEY_S: _action(["stop"])
			KEY_H: _action(["stance"])
			KEY_Z: _action(["potion"])
			KEY_SPACE: _focus()
			KEY_A:
				if VIEW.has_point(cursor):
					aim_slot = -1
					battle.command("attack_move",cursor-field.position)
			KEY_M:
				_muted = not _muted
				_notify("音效已关闭" if _muted else "音效已开启")
			KEY_SHIFT:
				if slow_left <= 0: _notify("本局慢时已用尽")
				elif _can_slow(): slowing = true
				else: _notify("进入战斗后可使用慢时")

func _input(event: InputEvent) -> void:
	if battle == null: return
	if event is InputEventKey:
		if event.keycode == KEY_SHIFT and not event.pressed: slowing = false
		if event.pressed and not event.echo: _keyboard(event.keycode)
		return
	if not event is InputEventMouse: return
	cursor = event.position
	if event is InputEventMouseMotion:
		if _dragging: _pan(field.position+event.relative)
		return
	if not event is InputEventMouseButton: return
	if event.button_index == MOUSE_BUTTON_MIDDLE:
		_dragging = event.pressed and VIEW.has_point(cursor) and not paused and battle.phase=="fight"
		if _dragging: _following = false
		return
	if not event.pressed or _dragging: return
	var left: bool = event.button_index == MOUSE_BUTTON_LEFT
	var right: bool = event.button_index == MOUSE_BUTTON_RIGHT
	if left:
		var action: Array = hud.action_at(cursor)
		if not action.is_empty():
			_action(action)
			return
	if paused or battle.phase!="fight": return
	if right and aim_slot >= 0:
		aim_slot = -1
		return
	if Hud.MAP.has_point(cursor):
		var dest := hud.map_target(battle,cursor)
		if left:
			_following = false
			_pan(VIEW.get_center()-dest)
		elif right: battle.command("move",dest)
		return
	if not VIEW.has_point(cursor): return
	var point := cursor-field.position
	if left and aim_slot >= 0:
		if not battle.command("cast",point): _notify("当前无法施法")
		aim_slot = -1
	elif right:
		var target: int = battle.pick(point)
		battle.command("move" if target == -1 else "attack",point,target)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_dragging = false
		slowing = false

func _can_slow() -> bool:
	return battle.mode=="practice" or battle.in_combat

func _process(dt: float) -> void:
	if not paused and battle.phase=="fight":
		_toast_left -= dt
		if _toast_left<=0: toast = ""
		var spent := minf(slow_left,dt) if slowing and _can_slow() else 0.0
		slow_left = maxf(0.0,slow_left-spent)
		if slow_left<0.00001: slow_left = 0.0
		var before: float = battle.clock
		var selected: int = battle.hero.id
		battle.step(dt-0.75*spent)
		if selected != battle.hero.id:
			aim_slot = -1
			_focus()
		if battle.phase!="fight" or not _can_slow() or slow_left<=0: slowing = false
		if battle.phase!="fight": aim_slot = -1
		_render(battle.clock-before)
	else: hud.queue_redraw()

func _render(simulated: float) -> void:
	if _following: _focus()
	field.aim_slot = aim_slot
	field.aim_point = cursor-field.position
	field.hover_id = battle.pick(field.aim_point) if VIEW.has_point(cursor) else -1
	field.advance(simulated)
	hud.queue_redraw()
