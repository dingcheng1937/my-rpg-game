extends "res://prototypes/combat/combat.gd"
## All skill inputs address the selected archer, never the other selected units.

const Arena = preload("res://prototypes/skills/arena.gd")
const HOTKEYS := [KEY_Q, KEY_W, KEY_E]
var arena := Arena.new()
var pointing := -1


func _ready() -> void:
	battle = arena
	super._ready()
	get_window().title = "烬林 · 松风演武场 | 技能试炼"
	arena.effect.connect(units_view.spell_effect)
	print_verbose("SkillsLab ready ", arena.units[0].name, " ", Arena.NAMES[0])


func _launch(drill: int) -> void:
	pointing = -1
	super._launch(drill)


func _trim() -> void:
	super._trim()
	if 0 not in selected or arena.result != "": pointing = -1


func _toggle_weapon() -> void:
	if not arena.friendly(0): return
	_cancel_drag()
	selected.assign([0])
	aiming = false
	pointing = -1
	hud.hint("已选中弓手")


func _strafe() -> void:
	if arena.drill != Arena.Drill.DUMMY: return
	arena.moving_post = not arena.moving_post
	arena.started = true
	hud.hint("横移木桩  ·  试着瞄准前方" if arena.moving_post else "木桩已停下")


func _prepare(slot: int) -> void:
	if arena.result != "": return
	if 0 not in selected or not arena.friendly(0):
		hud.hint("按 Tab 选中弓手" if arena.friendly(0) else "弓手已倒下")
		return
	if not arena.ready(slot):
		hud.hint("%s  ·  冷却 %.1f 秒" % [Arena.NAMES[slot], arena.cooldowns[slot]], 0.65)
		return
	_cancel_drag()
	aiming = false
	pointing = -1 if pointing == slot else slot
	hud.hint("")


func _key(event: InputEventKey) -> void:
	if event.pressed and not event.echo:
		var key := event.keycode
		if key in HOTKEYS:
			_prepare(HOTKEYS.find(key))
			return
		if key == KEY_T:
			_strafe()
			return
		if key == KEY_ESCAPE and pointing != -1:
			pointing = -1
			return
		if key in [KEY_A, KEY_S] or (key >= KEY_1 and key <= KEY_9): pointing = -1
	super._key(event)


func _button_action(button: String) -> void:
	match button:
		"q", "w", "e": _prepare(["q", "w", "e"].find(button))
		"strafe": _strafe()
		_:
			if button == "all": pointing = -1
			super._button_action(button)


func aim_point() -> Vector2:
	var p := cursor()
	if pointing == Arena.Spell.HOOK:
		# Clicking the body aims through the feet at confirmation time.
		# The chain does not home in once this world position is recorded.
		var i := enemy_at(p)
		if i == -1: i = pick(p)
		if i > 0: return arena.units[i].pos
	return p


func _mouse(event: InputEventMouseButton) -> void:
	if pointing != -1 and event.pressed and not panning:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			pointing = -1
			return
		if event.button_index == MOUSE_BUTTON_LEFT and not hud.covers(pointer):
			if 0 in selected and arena.cast(pointing, aim_point(), event.shift_pressed):
				pointing = -1
			else:
				hud.hint("请换一个落点")
			return
	super._mouse(event)
	_trim()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT: pointing = -1
