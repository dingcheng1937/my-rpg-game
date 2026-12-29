extends Node2D
## One run per battle + loadout pair. No references to the town save or inventory.
const Battle = preload("res://scenes/arena_trial/battle.gd")
const Loadout = preload("res://scenes/arena_trial/loadout.gd")
const Field = preload("res://scenes/arena_trial/field.gd")
const Hud = preload("res://scenes/arena_trial/hud.gd")
const Gear = preload("res://scenes/arena_trial/gear_panel.gd")
const Items = preload("res://scenes/frontline/forge_data.gd")
const STEP := 1.0 / 60.0
var record_path := "user://ember_oath_records.cfg"
const SOUNDS := {
	"start": preload("res://Audio/Sounds/Menu/Accept3.wav"),
	"pickup": preload("res://Audio/Sounds/Bonus/Coin.wav"),
	"upgrade": preload("res://Audio/Sounds/Bonus/PowerUp1.wav"),
	"win": preload("res://Audio/Sounds/Magic & Skill/Heal.wav"),
	"loss": preload("res://Audio/Sounds/Menu/Cancel.wav"),
	"hit": preload("res://Audio/Sounds/Hit & Impact/Hit1.wav"),
	"snipe": preload("res://Audio/Sounds/Whoosh & Slash/Launch.wav"),
	"warn": preload("res://Audio/Sounds/Menu/Cancel2.wav"),
	"slam": preload("res://Audio/Sounds/Whoosh & Slash/Slash.wav"),
	"cast_q": preload("res://Audio/Sounds/Magic & Skill/Magic1.wav"),
	"cast_w": preload("res://Audio/Sounds/Magic & Skill/Magic2.wav"),
	"cast_r": preload("res://Audio/Sounds/Magic & Skill/Magic3.wav"),
	"arc": preload("res://Audio/Sounds/Whoosh & Slash/Slash4.wav"),
	"swing": preload("res://Audio/Sounds/Whoosh & Slash/Sword2.wav"),
	"land": preload("res://Audio/Sounds/Hit & Impact/Hit1.wav"),
	"crush": preload("res://Audio/Sounds/Whoosh & Slash/Slash2.wav"),
	"interrupt": preload("res://Audio/Sounds/Menu/Accept3.wav"),
	"buff": preload("res://Audio/Sounds/Magic & Skill/Spirit.wav")
}
var battle
var loadout
var field := Field.new()
var hud := Hud.new()
var gear := Gear.new()
var cursor := Vector2.ZERO
var aim_slot := -1
var screen := "" # overlay; the simulation runs only while this is empty
var previous_screen := ""
var toast := ""
var toast_left := 0.0
var drops: Array[int] = []
var reward_line := ""
var cleared := 0
var kills := 0
var seconds := 0.0
var best := 0
var won_before := false
var discovered: Array = []
var muted := false
var persist := true
var _voices: Array[AudioStreamPlayer] = []
var _accumulator := 0.0
var _hit_delay := 0.0
var _result_delay := 0.0

func _ready() -> void:
	get_window().title = "烬林 · 守誓"
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var music := get_node_or_null("/root/SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	if DisplayServer.get_name() == "headless": muted = true
	if persist: _load_profile()
	add_child(field)
	hud.game = self
	add_child(hud)
	gear.visible = false
	add_child(gear)
	gear.closed.connect(_return_from_gear)
	for i in 8:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	new_run()

func _load_profile() -> void:
	var config := ConfigFile.new()
	if config.load(record_path) != OK: return
	best = maxi(0, int(config.get_value("arena", "best", 0)))
	won_before = config.get_value("arena", "cleared", false) == true
	var saved = config.get_value("arena", "enemies", [])
	if saved is Array: discovered = saved
	muted = muted or config.get_value("options", "muted", false) == true

func _save_profile() -> void:
	if not persist: return
	var config := ConfigFile.new()
	config.set_value("arena", "best", best)
	config.set_value("arena", "cleared", won_before)
	config.set_value("arena", "enemies", discovered)
	config.set_value("options", "muted", muted)
	if config.save(record_path) != OK:
		notify("记录未能写入磁盘，本次仍可继续挑战")

func new_run() -> void:
	cleared = 0
	kills = 0
	seconds = 0.0
	_accumulator = 0
	_result_delay = 0
	reward_line = ""
	drops.clear()
	var was_melee: bool = loadout != null and loadout.melee
	loadout = Loadout.new(was_melee)
	battle = Battle.new(loadout)
	battle.notice.connect(notify)
	battle.cue.connect(_cue)
	battle.killed.connect(_killed)
	battle.prepare(1)
	field.bind(battle)
	_show("")

func _show(value: String) -> void:
	aim_slot = -1
	field.aim_slot = -1
	screen = value
	toast_left = 0
	hud.buttons.clear()
	hud.queue_redraw()

func _return_from_gear() -> void:
	gear.visible = false
	battle.sync_stats()
	_show("")

func _killed(_id: int, _kind: String, grade: String) -> void:
	kills += 1
	if grade.is_empty(): return
	var index: int = loadout.loot(grade)
	if index >= 0:
		drops.append(index)
		notify("已拾取  ·  " + Items.ITEMS[index].name)
		play("pickup")

func _cue(kind: String, _p: Vector2, _to: Vector2, _value: float) -> void:
	if loadout.melee and kind.begins_with("cast_"): return
	if kind == "hit":
		if _hit_delay > 0: return
		_hit_delay = 0.15
	play(kind)

func notify(msg: String) -> void:
	toast = msg
	toast_left = 1.9

func play(kind: String) -> void:
	if muted or not SOUNDS.has(kind): return
	for v in _voices:
		if v.playing: continue
		v.stream = SOUNDS[kind]
		v.volume_db = -23 if kind == "hit" else -14
		v.pitch_scale = 0.8 if kind in ["warn","loss"] else 1.0
		v.play()
		return

func _begin() -> void:
	if loadout.points > 0:
		for i in 4:
			if loadout.can_upgrade(i):
				notify("还有技能点  ·  点击下方带 + 的技能后再开战")
				return
	battle.sync_stats()
	drops.clear()
	reward_line = ""
	_accumulator = 0.0
	var changed := false
	for u in battle.enemies:
		if not discovered.has(u.kind):
			discovered.append(u.kind)
			changed = true
	if changed: _save_profile()
	battle.start()
	_show("")
	play("start")

func _settle() -> void:
	_result_delay = 0.35
	if battle.phase == "lost":
		_show("lost")
		play("loss")
		return
	cleared = battle.wave
	best = maxi(best, cleared)
	var old_gold: int = loadout.gold
	var old_level: int = loadout.level
	loadout.reward(cleared)
	battle.sync_stats()
	reward_line = "第 %d 波获胜   +%d 金" % [cleared, loadout.gold - old_gold]
	if loadout.level != old_level:
		reward_line += "   Lv.%d → %d" % [old_level, loadout.level]
	if cleared == 15: won_before = true
	_save_profile()
	play("win")
	if cleared == 15:
		_show("victory")
	else:
		_prepare_next()

func _prepare_next() -> void:
	_result_delay = 0.0
	battle.prepare(cleared + 1)
	_show("")

func _process(delta: float) -> void:
	cursor = get_global_mouse_position()
	var dt := minf(delta, 0.15)
	_hit_delay = maxf(0, _hit_delay - dt)
	toast_left = maxf(0, toast_left - dt)
	_result_delay = maxf(0, _result_delay - dt)
	if gear.visible: return
	if screen == "":
		field.hover_id = battle.pick(cursor) if cursor.y > 74 and cursor.y < 586 else -1
		field.aim_slot = aim_slot
		field.aim_point = cursor
		if battle.phase == "ready": battle.step(dt)
		if battle.phase == "fight":
			_accumulator += dt
			while _accumulator >= STEP:
				_accumulator -= STEP
				seconds += STEP
				battle.step(STEP)
				if battle.phase in ["won","lost"]:
					_settle()
					break
		field.advance(dt)
	hud.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and battle != null:
		if battle.phase == "fight" and screen == "": _show("pause")

func _act(action: String, index := -1) -> void:
	match action:
		"sound":
			muted = not muted
			if muted:
				for v in _voices: v.stop()
			else: play("start")
			_save_profile()
		"screen":
			var win := get_window()
			win.mode = Window.MODE_WINDOWED if win.mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN] else Window.MODE_FULLSCREEN
		"help", "book":
			if screen == action: _show(previous_screen)
			else:
				if screen not in ["book","help"]: previous_screen = screen
				_show(action)
		"back":
			if aim_slot >= 0:
				aim_slot = -1
				return
			match screen:
				"help","book": _show(previous_screen)
				"confirm": _show("pause")
				"pause": _show("")
				"": _show("pause")
		"restart":
			if screen in ["lost","summary","confirm"]: new_run()
			elif screen == "pause": _show("confirm")
		"go":
			if _result_delay > 0: return
			match screen:
				"victory": _prepare_next()
				"lost","summary": new_run()
				"pause": _show("")
				"":
					if battle.phase == "ready": _begin()
		"summary":
			if screen == "victory": _show("summary")
		"focus":
			if screen == "": battle.focus(index)
		"hero":
			if screen != "": return
			if battle.wave != 1 or battle.phase != "ready":
				notify("只能在第一波开战前更换英雄")
				return
			loadout.set_melee(not loadout.melee)
			battle.sync_stats()
			field.advance(0.0)
			play("upgrade")
		"potion":
			if screen == "" and battle.use_potion(index): play("buff")
		"gear":
			if screen == "" and battle.phase == "ready":
				hud.buttons.clear()
				gear.open(loadout)
			elif screen == "": notify("战斗中不能换装，清场后按 B 整备")
		"skill":
			if screen != "": return
			if battle.phase == "ready":
				if loadout.upgrade(index):
					battle.sync_stats()
					play("upgrade")
					notify("%s  ·  等级 %d" % [battle.abilities()[index].name, loadout.ranks[index]])
				else: notify("当前没有可用技能点，或未达到技能等级要求")
			elif battle.phase == "fight":
				aim_slot = -1
				if battle.can_aim(index):
					aim_slot = index
					toast_left = 0.0
		"item":
			if battle.phase == "ready": _act("gear")
			elif index < 2: battle.use_item(index)
			else: notify("只有前两格可启用主动道具")

func _input(event: InputEvent) -> void:
	if gear.visible or battle == null: return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: _act("back")
			KEY_F1: _act("help")
			KEY_F11: _act("screen")
			KEY_M: _act("sound")
			KEY_G: _act("book")
			KEY_SPACE, KEY_ENTER: _act("go")
			KEY_B: _act("gear")
			KEY_H: _act("hero")
			KEY_3, KEY_4: _act("potion",0 if event.keycode == KEY_3 else 1)
			KEY_Q, KEY_W, KEY_E, KEY_R: _act("skill", [KEY_Q,KEY_W,KEY_E,KEY_R].find(event.keycode))
			KEY_1, KEY_2:
				if screen == "": _act("item", 0 if event.keycode == KEY_1 else 1)
			KEY_TAB:
				if screen == "": battle.cycle_target()
			KEY_S:
				if screen == "" and battle.phase == "fight":
					aim_slot = -1
					battle.stop()
	elif event is InputEventMouseButton and event.pressed:
		cursor = event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			var button: Array = hud.action_at(cursor)
			if not button.is_empty():
				_act(button[0], button[1])
				return
		if screen != "" or cursor.y < 74 or cursor.y >= 586: return
		if battle.phase == "ready" and cursor.x < 340: return
		var id: int = battle.pick(cursor)
		if event.button_index == MOUSE_BUTTON_RIGHT:
			aim_slot = -1
			if id >= 0: battle.pursue(id)
			elif battle.phase == "fight": battle.move_to(cursor)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if aim_slot >= 0:
				if battle.cast_at(aim_slot,cursor,id):
					aim_slot = -1
					toast_left = 0.0
			elif id >= 0 and battle.phase == "ready": battle.focus(id)
