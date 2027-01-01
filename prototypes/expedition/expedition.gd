extends "res://prototypes/skills/skills.gd"
## Keep the existing camera, targeting and squad input in fights. Only one
## input owner is active at a time, even on the tick a fight ends.

const Run = preload("res://prototypes/expedition/run.gd")
const Phase = Run.Phase
const Stage = Run.Stage
const PICK = preload("res://Audio/Sounds/Menu/Accept3.wav")
const REWARD = preload("res://Audio/Sounds/Bonus/Bonus2.wav")
const WIN = preload("res://Audio/Sounds/Bonus/PowerUp1.wav")
const LOSS = preload("res://Audio/Sounds/Menu/Cancel2.wav")
const LIGHTING := [Color.WHITE, Color("e3efef"), Color("ffcfad"), Color("dfcee9")]

@onready var menus := $Pages/Menus
@onready var valley := $Pages/Valley
var run := Run.new()
var paused := false
var slow := false
var confirming := false
var _grace := 0.0
var _ending := 0.0
var _held := -1
var _half_tick := false


func _init() -> void:
	arena = run.field


func _ready() -> void:
	super._ready()
	get_window().title = "烬林 · 松风远征"
	menus.game = self
	run.field.boon_triggered.connect(units_view.boon_effect)
	_show_phase()
	print_verbose("Expedition ready 松风远征")


func _cue(sample: AudioStream) -> void:
	if muted or DisplayServer.get_name() == "headless": return
	$Cue.stream = sample
	$Cue.play()


func _show_phase() -> void:
	_cancel_drag()
	_held = -1
	aiming = false
	pointing = -1
	var combat := run.phase == Phase.FIGHT
	world.visible = combat
	hud.visible = combat
	menus.visible = not combat or paused
	valley.visible = not combat
	menus.reset_focus()
	if not combat or paused: return
	selected.assign(range(arena.party))
	groups.clear()
	zoom = 1.0
	var offset := 44 if run.field.stage == Stage.PASS else (14 if run.field.stage == Stage.ELITE else 0)
	_pan(Course.PASS - VIEW / 2 - Vector2(0, offset))
	$World/Ground.show_stage(run.field.stage, battle.course.obstacles)
	$World/Ground.modulate = LIGHTING[run.field.stage]
	units_view.reset()
	hud.hint("")
	_half_tick = false
	_ending = 0.0


func _start(value: int) -> void:
	paused = false
	confirming = false
	run.begin(value)
	_show_phase()
	_cue(PICK)


func _choose(index: int) -> void:
	_grace = 0.18
	if paused:
		if index == 0:
			confirming = false
			_pause(false)
		elif confirming:
			_start(randi())
		else:
			confirming = true
			menus.reset_focus()
		return
	match run.phase:
		Phase.TITLE, Phase.VICTORY, Phase.DEFEAT:
			_start(randi())
			return
		Phase.REWARD:
			if not run.claim(index): return
		Phase.FORK:
			if not run.travel(Run.Route.FIRE if index == 0 else Run.Route.ELITE): return
		_: return
	_cue(PICK)
	_show_phase()


func _pause(on: bool) -> void:
	if run.phase != Phase.FIGHT or arena.result != "": return
	paused = on
	confirming = false
	_cancel_drag()
	_held = -1
	aiming = false
	pointing = -1
	menus.visible = on
	menus.reset_focus()


func _physics_process(delta: float) -> void:
	_grace = maxf(0.0, _grace - delta)
	if paused or run.phase != Phase.FIGHT: return
	if arena.result == "":
		# Slow motion runs fewer whole steps without changing combat timings.
		if slow:
			_half_tick = not _half_tick
			if _half_tick: return
		super._physics_process(delta)
		if arena.result == "": return
		_cancel_drag()
		_ending = 0.46
	_ending -= delta
	if _ending <= 0 and run.resolve():
		_grace = 0.2
		_show_phase()
		match run.phase:
			Phase.REWARD: _cue(REWARD)
			Phase.VICTORY: _cue(WIN)
			Phase.DEFEAT: _cue(LOSS)


func _button_action(button: String) -> void:
	match button:
		"pause": _pause(true)
		"speed": slow = not slow
		"all", "sound", "q", "w", "e", "weapon": super._button_action(button)


func _key(event: InputEventKey) -> void:
	if event.keycode in [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_R]: return
	if event.pressed and not event.echo:
		if event.keycode == KEY_V:
			_button_action("speed")
			return
		if event.keycode == KEY_P or (event.keycode == KEY_ESCAPE and not aiming
				and pointing < 0 and not boxing and not panning):
			_pause(true)
			return
	super._key(event)


func _menu_key(event: InputEventKey) -> void:
	if not event.pressed or event.echo or event.ctrl_pressed: return
	var code := event.keycode
	if paused and code in [KEY_P, KEY_ESCAPE]:
		_pause(false)
		return
	if _grace > 0: return
	match code:
		KEY_LEFT, KEY_UP: menus.cycle(-1)
		KEY_RIGHT, KEY_DOWN, KEY_TAB: menus.cycle(1)
		KEY_ENTER, KEY_KP_ENTER: _choose(menus.focus_index)
		KEY_1, KEY_2, KEY_3:
			var index := code - KEY_1
			if not paused and run.phase in [Phase.REWARD, Phase.FORK] and index < menus.count():
				_choose(index)
		KEY_R:
			if run.phase in [Phase.VICTORY, Phase.DEFEAT]: _choose(0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11:
			var window := get_window()
			window.mode = Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			return
		if event.keycode == KEY_M:
			_button_action("sound")
			return
	if not menus.visible:
		if arena.result == "" and _grace <= 0: super._unhandled_input(event)
		return
	if event is InputEventKey:
		_menu_key(event)
	elif event is InputEventMouse:
		pointer = event.position
		var index: int = menus.choice_at(pointer)
		if event is InputEventMouseMotion:
			if index >= 0: menus.focus_index = index
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_held = index if _grace <= 0 else -1
			else:
				if _held >= 0 and index == _held: _choose(index)
				_held = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_node_ready():
		_held = -1
		if arena.started: _pause(true)
