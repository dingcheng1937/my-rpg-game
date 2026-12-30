extends Node2D
## One run per battle + loadout pair. No references to the town save or inventory.
const Battle = preload("res://scenes/hunt/battle.gd")
const Loadout = preload("res://scenes/hunt/loadout.gd")
const Field = preload("res://scenes/hunt/field.gd")
const Hud = preload("res://scenes/hunt/hud.gd")
const Gear = preload("res://scenes/hunt/gear_panel.gd")
const Items = preload("res://scenes/hunt/items.gd")
const Book = preload("res://scenes/hunt/skill_book.gd")
const SLOT_KEYS := [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_1, KEY_2]
const STEP := 1.0 / 60.0
const VIEW := Rect2(0, 60, 1280, 524)
const RECORD := "user://ember_hunt_records.cfg"
const SOUNDS := {
	"start": preload("res://Audio/Sounds/Menu/Accept3.wav"),
	"pickup": preload("res://Audio/Sounds/Bonus/Coin.wav"),
	"upgrade": preload("res://Audio/Sounds/Bonus/PowerUp1.wav"),
	"win": preload("res://Audio/Sounds/Magic & Skill/Heal.wav"),
	"loss": preload("res://Audio/Sounds/Menu/Cancel.wav"),
	"hit": preload("res://Audio/Sounds/Hit & Impact/Hit1.wav"),
	"magic": preload("res://Audio/Sounds/Hit & Impact/Impact2.wav"),
	"critical": preload("res://Audio/Sounds/Hit & Impact/Impact4.wav"),
	"hurt": preload("res://Audio/Sounds/Hit & Impact/Hit6.wav"),
	"arrow": preload("res://Audio/Sounds/Whoosh & Slash/Launch.wav"),
	"bolt": preload("res://Audio/Sounds/Whoosh & Slash/Whoosh2.wav"),
	"pierce": preload("res://Audio/Sounds/Whoosh & Slash/Slash3.wav"),
	"vault": preload("res://Audio/Sounds/Whoosh & Slash/Whoosh.wav"),
	"starshot": preload("res://Audio/Sounds/Hit & Impact/Impact5.wav"),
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
@export_file("*.tscn") var other_mode := ""
var record_path := RECORD
var battle
var loadout
var field: Field
var hud: Hud
var gear: Gear
var cursor := Vector2.ZERO
var aim_slot := -1
var item_slot := -1
var screen := ""
var selected_skill := -1
var reroll_pending := -1
var toast := ""
var toast_left := 0.0
var muted := false
var quick_cast := false
var hero_index := 0
var persist := true
var best := 0
var drag_slot := -1
var _pressed_slot := -1
var _origin := Vector2.ZERO
var _toward_chest := -1
var _voices: Array[AudioStreamPlayer] = []
var _accumulator := 0.0
var _last_sound := {}
var _draft := RandomNumberGenerator.new()


func _build_views() -> void:
	field = Field.new()
	field.hunt_art = true
	hud = Hud.new()


func _ready() -> void:
	get_window().title = "烬林 · 荒野追猎 v4"
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var music := get_node_or_null("/root/SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	var config := ConfigFile.new()
	if persist and config.load(record_path) == OK:
		best = maxi(0, int(config.get_value("hunt","best",0)))
		muted = config.get_value("hunt","muted",false) == true
		quick_cast = config.get_value("hunt","quick_cast",false) == true
	if DisplayServer.get_name() == "headless": muted = true
	_draft.randomize()
	_build_views()
	field.screen_rect = VIEW
	add_child(field)
	hud.game = self
	add_child(hud)
	gear = Gear.new()
	add_child(gear)
	gear.closed.connect(_return_from_gear)
	for i in 8:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	new_run()


func _save_profile() -> void:
	if not persist: return
	var config := ConfigFile.new()
	config.set_value("hunt", "best", best)
	config.set_value("hunt", "muted", muted)
	config.set_value("hunt", "quick_cast", quick_cast)
	if config.save(record_path) != OK: notify("记录未能写入磁盘")


func _new_loadout():
	return Loadout.new()


func _new_battle(seed_value: int):
	return Battle.new(loadout,seed_value)


func new_run(seed_value := -1) -> void:
	loadout = _new_loadout()
	loadout.start_build(hero_index,seed_value)
	selected_skill = -1
	_last_sound.clear()
	loadout.claim(36, 2)
	loadout.claim(18, 3)
	loadout.claim(48)
	battle = _new_battle(seed_value)
	battle.notice.connect(notify)
	battle.cue.connect(_cue)
	_accumulator = 0
	_toward_chest = -1
	gear.hide()
	_show("")
	field.bind(battle)
	_camera()
	field.advance(0)


func _clear_aim() -> void:
	aim_slot = -1
	item_slot = -1
	field.aim_slot = -1
	field.item_slot = -1


func _show(value: String) -> void:
	_clear_aim()
	reroll_pending = -1
	screen = value
	toast_left = 0
	_pressed_slot = -1
	drag_slot = -1
	hud.buttons.clear()
	hud.queue_redraw()


func _return_from_gear() -> void:
	battle.sync_stats()
	_show("")
	if loadout.message != "": notify(loadout.message)
	field.advance(0)


func _cue(kind: String, _p: Vector2, _to: Vector2, _value: float) -> void:
	if kind.begins_with("cast_"):
		var id: int = battle.skill_id(battle.SPELL_KEYS.find(kind.right(1)))
		if id < 0 or id in [Book.SLASH,Book.LEAP,Book.HAMMER,Book.ARROW,Book.VAULT,Book.STAR]: return
		var row: Dictionary = loadout.skill_rows[id]
		play("cast_r" if row.get("ultimate",false) else ("cast_q" if row.target == "direction" else "cast_w"))
		return
	if kind in ["hit","magic","hurt","critical","warn"]:
		if battle.clock-_last_sound.get(kind,-1.0) < (0.14 if kind == "hurt" else 0.065): return
		_last_sound[kind] = battle.clock
	play("upgrade" if kind == "level" else kind)

func notify(msg: String) -> void:
	toast = msg
	toast_left = 1.9

func play(kind: String) -> void:
	if muted or not SOUNDS.has(kind): return
	for v in _voices:
		if v.playing: continue
		v.stream = SOUNDS[kind]
		v.volume_db = -19 if kind in ["hit","magic","arrow","bolt","swing"] else -14
		if kind == "hurt": v.volume_db = -22
		v.pitch_scale = 0.8 if kind in ["warn","loss"] else 1.0
		v.play()
		return


func _camera() -> void:
	var offset: Vector2 = VIEW.get_center() - battle.hero.pos
	field.position = offset.clamp(VIEW.end - Battle.WORLD_SIZE, VIEW.position).round()
	field.map_rect = Hud.MAP
	if field.map_overlay().grow(74).has_point(battle.hero.pos + field.position):
		field.map_rect.position.x = 21


func _open_chest(id: int) -> bool:
	if not loadout.pending_levels.is_empty() or loadout.fresh_skill >= 0:
		_toward_chest = id
		_next_choice()
		return true
	var chest: Dictionary = battle.open_chest(id)
	if chest.is_empty(): return false
	if _toward_chest == id: battle.stop()
	_toward_chest = -1
	_show("")
	play("pickup")
	loadout.message = ""
	gear.open_chest(loadout, Items.choices(chest.tier, _draft, chest.level), chest.tier, chest.level)
	return true


func _next_choice() -> void:
	_accumulator = 0.0
	selected_skill = loadout.fresh_skill
	if selected_skill >= 0:
		_show("equip_pick")
	elif not loadout.pending_levels.is_empty():
		loadout.draft_skills()
		_show("draft")
	else:
		_show("")
		if _toward_chest >= 0: _open_chest(_toward_chest)


func rest_left() -> float:
	return maxf(0.0,battle._danger_until-battle.clock)


func _library() -> void:
	if screen != "" or battle.phase == "lost": return
	selected_skill = -1
	_show("library")


func _put_skill(slot: int, remove := false) -> void:
	if screen not in ["equip_pick","library"] or slot < 0 or slot >= 6: return
	if selected_skill < 0 and not remove:
		selected_skill = loadout.slots[slot]
		return
	if not loadout.assign_skill(-1 if remove else selected_skill,slot,rest_left() <= 0): return
	battle.skill_changed()
	field.advance(0)
	play("upgrade")
	if screen == "equip_pick": _next_choice()
	else:
		selected_skill = -1
		hud.buttons.clear()


func _skill_action(action: String, index: int) -> void:
	if reroll_pending >= 0:
		if action not in ["reroll_confirm","reroll_cancel"]: return
		var pending := reroll_pending
		reroll_pending = -1
		hud.buttons.clear()
		if action == "reroll_confirm" and screen == "draft":
			if loadout.reroll_skill(pending):
				notify("换入「%s」  ·  从三张卡中选择一张" % loadout.skill_rows[loadout.choices[pending]].name)
				play("pickup")
			else: notify(loadout.reroll_blocker(pending))
		return
	match action:
		"reroll":
			if screen != "draft" or not loadout.reroll_enabled: return
			var reason: String = loadout.reroll_blocker(index)
			if not reason.is_empty():
				notify(reason)
				return
			reroll_pending = index
			toast_left = 0
			hud.buttons.clear()
		"choose":
			if screen != "draft" or not loadout.choose_skill(index): return
			battle.sync_stats()
			play("upgrade")
			_next_choice()
		"store":
			if screen != "equip_pick": return
			loadout.fresh_skill = -1
			_next_choice()
		"select_skill":
			if loadout.learned_rank(index) > 0: selected_skill = index
		"put_skill": _put_skill(index)
		"remove_skill": _put_skill(loadout.slots.find(selected_skill),true)
		"close_book":
			if screen == "library": _show("")


func _skill_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.keycode
		if screen == "draft":
			if reroll_pending >= 0:
				if key in [KEY_ENTER,KEY_KP_ENTER]: _skill_action("reroll_confirm",-1)
				elif key == KEY_ESCAPE: _skill_action("reroll_cancel",-1)
			elif key in [KEY_1, KEY_2, KEY_3]:
				_skill_action("reroll" if event.shift_pressed and loadout.reroll_enabled else "choose",key-KEY_1)
		elif key in SLOT_KEYS:
			_put_skill(SLOT_KEYS.find(key))
		elif key == KEY_ESCAPE or (key == KEY_K and screen == "library"):
			_skill_action("store" if screen == "equip_pick" else "close_book",-1)
		elif key == KEY_DELETE and screen == "library":
			_skill_action("remove_skill",-1)
	elif event is InputEventMouse:
		cursor = event.position
		if event is InputEventMouseButton and event.pressed:
			if reroll_pending >= 0 and event.button_index == MOUSE_BUTTON_RIGHT:
				_skill_action("reroll_cancel",-1)
				hud.queue_redraw()
				return
			var hit: Array = hud.action_at(cursor)
			if hit.is_empty(): return
			if event.button_index == MOUSE_BUTTON_LEFT: _skill_action(hit[0],hit[1])
			elif event.button_index == MOUSE_BUTTON_RIGHT and screen == "library" and hit[0] == "put_skill":
				_put_skill(hit[1],true)
	hud.queue_redraw()


func _process(delta: float) -> void:
	if gear.visible: return
	cursor = get_global_mouse_position()
	var dt := minf(delta, 0.15)
	toast_left = maxf(0, toast_left - dt)
	if screen == "" and drag_slot < 0:
		if battle.phase == "fight":
			_accumulator += dt
			if not loadout.pending_levels.is_empty(): _next_choice()
			while screen == "" and _accumulator >= STEP:
				_accumulator -= STEP
				battle.step(STEP)
				if battle.phase == "won":
					_show("won")
					play("win")
					break
				if battle.phase == "lost":
					_record_result()
					_show("lost")
					play("loss")
					_save_profile()
					break
				if not loadout.pending_levels.is_empty():
					_next_choice()
					break
				if _toward_chest >= 0:
					if _open_chest(_toward_chest): break
					if not battle.moving: _toward_chest = -1
		_camera()
		var point := cursor - field.position
		field.hover_id = battle.pick(point) if VIEW.has_point(cursor) and not field.map_overlay().has_point(cursor) else -1
		field.aim_slot = aim_slot
		if item_slot >= 0 and not Items.active(loadout.gear[item_slot]): item_slot = -1
		field.item_slot = item_slot
		field.aim_point = point
		field.advance(dt)
	hud.queue_redraw()


func _record_result() -> void:
	best = maxi(best, int(battle.clock))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and battle != null:
		if battle.phase == "fight" and screen == "" and not gear.visible: _show("pause")


func _act(action: String, index := -1) -> void:
	match action:
		"mode":
			if other_mode.is_empty() or screen != "" or battle.phase != "ready": return
			if get_tree().change_scene_to_file(other_mode) != OK:
				notify("无法打开另一种追猎模式")
		"sound":
			muted = not muted
			if muted:
				for v in _voices: v.stop()
			else: play("start")
			_save_profile()
		"screen":
			var win := get_window()
			win.mode = Window.MODE_WINDOWED if win.mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN] else Window.MODE_FULLSCREEN
		"back":
			if aim_slot >= 0 or item_slot >= 0: _clear_aim()
			elif screen == "confirm": _show("pause")
			elif screen == "pause": _show("")
			elif screen == "": _show("pause")
		"restart":
			if screen in ["lost","won","confirm"]: new_run()
			elif screen == "pause": _show("confirm")
		"go":
			if screen in ["lost","won"]: new_run()
			elif screen == "pause": _show("")
			elif screen == "" and battle.phase == "ready":
				_show("")
				battle.start()
				play("start")
		"hero":
			if battle.phase == "ready" and screen == "":
				var size: int = loadout.roster().size()
				hero_index = index if index>=0 and index<size else (hero_index+1)%size
				loadout.set_hero(hero_index)
				battle.skill_changed()
				field.advance(0)
				play("upgrade")
		"quick":
			quick_cast = not quick_cast
			_clear_aim()
			_save_profile()
			notify("快速施法已开启  ·  按键直接施放" if quick_cast else "快速施法已关闭  ·  左键确认")
		"gear", "forge":
			if screen != "": return
			_show("")
			loadout.message = ""
			if action == "forge": gear.open_forge(loadout)
			else: gear.open_inventory(loadout)
		"potion":
			if screen == "" and battle.use_potion(index): play("buff")
		"library": _library()
		"skill":
			if screen != "": return
			_clear_aim()
			if index >= 4 or loadout.slots[index] < 0:
				_library()
			elif battle.phase == "fight":
				aim_slot = index if battle.can_aim(index) else -1
				if aim_slot >= 0: toast_left = 0
				if aim_slot >= 0 and battle.abilities()[index].target in ["self","facing"]:
					_cast(battle.hero.pos,-1)
					_clear_aim()
		"item":
			if screen != "": return
			var item: int = loadout.gear[index]
			_clear_aim()
			if battle.phase == "ready" or item < 0: _act("gear")
			elif not Items.active(item): notify("被动装备  ·  按 C 查看合成路线")
			elif loadout.item_cd(index) > 0: notify("还需冷却 %.1f 秒" % loadout.item_cd(index))
			elif battle.hero.mp < Items.cost(item): notify("法力不足")
			elif Items.target(item) == "self": _trigger(index,Vector2.INF,-1)
			else:
				toast_left = 0
				item_slot = index
		"open":
			if screen != "" or battle.phase != "fight": return
			var near: Dictionary = battle.nearest_chest()
			if near.is_empty() and loadout.at_secret_shop(): _act("forge")
			elif near.is_empty(): notify("靠近宝箱后按 F，或左键点击宝箱")
			else: _open_chest(near.id)


func _trigger(slot: int, point: Vector2, target: int) -> void:
	var id: int = loadout.gear[slot]
	if not battle.use_item(slot,point,target): return
	_clear_aim()
	_toward_chest = -1
	var extra := ""
	if id in [85,134,161,186]: extra = " · 开启" if loadout._worn[slot].get("toggle",false) else " · 关闭"
	if id in [72,73,74]: id = loadout.gear[slot]
	notify(Items.title(id) + extra)
	_camera()
	field.advance(0)


func _input(event: InputEvent) -> void:
	if battle == null: return
	if gear.visible:
		gear.handle_input(event)
		return
	if screen == "" and battle.phase == "fight" and not loadout.pending_levels.is_empty():
		_next_choice()
		return
	if screen in ["draft","equip_pick","library"]:
		_skill_input(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if _pressed_slot >= 0:
			if event.keycode == KEY_ESCAPE: _show("")
			return
		match event.keycode:
			KEY_ESCAPE, KEY_F1: _act("back")
			KEY_F4: _act("mode")
			KEY_F11: _act("screen")
			KEY_M: _act("sound")
			KEY_SPACE, KEY_ENTER: _act("go")
			KEY_B: _act("gear")
			KEY_C: _act("forge")
			KEY_K: _act("library")
			KEY_H: _act("hero")
			KEY_T: _act("quick")
			KEY_A:
				if _on_field():
					_clear_aim()
					_toward_chest = -1
					battle.attack_move(cursor-field.position)
			KEY_F: _act("open")
			KEY_3, KEY_4: _act("potion",0 if event.keycode == KEY_3 else 1)
			KEY_Q, KEY_W, KEY_E, KEY_R:
				var slot := SLOT_KEYS.find(event.keycode)
				if screen == "" and loadout.slots[slot] < 0:
					notify("此位置还没有技能  ·  按 K 打开技能库")
					return
				_act("skill", slot)
				if quick_cast and not event.ctrl_pressed and aim_slot >= 0:
					if _on_field():
						var point := cursor-field.position
						_cast(point,battle.pick(point))
					_clear_aim()
			KEY_1, KEY_2, KEY_Z, KEY_X, KEY_V, KEY_N:
				_act("item", [KEY_1,KEY_2,KEY_Z,KEY_X,KEY_V,KEY_N].find(event.keycode))
			KEY_TAB:
				if screen == "": battle.cycle_target()
			KEY_S:
				if screen == "" and battle.phase == "fight":
					_clear_aim()
					_toward_chest = -1
					battle.stop()
	elif event is InputEventMouse:
		cursor = event.position
		if _pressed_slot >= 0:
			_drag_input(event)
		elif event is InputEventMouseButton and event.pressed:
			_click(event.button_index)


func _on_field() -> bool:
	return screen == "" and battle.phase == "fight" and VIEW.has_point(cursor) and not field.map_overlay().has_point(cursor)


func _cast(point: Vector2, id: int) -> void:
	if battle.cast_at(aim_slot,point,id):
		_toward_chest = -1
		_clear_aim()
		toast_left = 0


func _drag_input(event: InputEventMouse) -> void:
	if cursor.distance_to(_origin) >= 6:
		_clear_aim()
		drag_slot = _pressed_slot
		if cursor.y < VIEW.end.y and event is InputEventMouseMotion:
			var slot := drag_slot
			_act("gear")
			gear.begin_drag(slot, cursor)
			return
	if not event is InputEventMouseButton: return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		_show("")
	elif event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var source := _pressed_slot
		var drag := drag_slot >= 0
		_pressed_slot = -1
		drag_slot = -1
		var hit: Array = hud.action_at(cursor)
		if hit.is_empty(): return
		if not drag and hit == ["item", source]: _act("item", source)
		elif drag and hit[0] == "item": loadout.swap_slots(source, hit[1])
		elif drag and hit[0] == "gear" and loadout.unequip(source):
			battle.sync_stats()
			notify(loadout.message)


func _click(button: int) -> void:
	if button not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]: return
	var left := button == MOUSE_BUTTON_LEFT
	var hit: Array = hud.action_at(cursor)
	if left and not hit.is_empty():
		if hit[0] == "item" and loadout.gear[hit[1]] >= 0:
			_pressed_slot = hit[1]
			_origin = cursor
		else: _act(hit[0], hit[1])
		return
	if screen != "" or not VIEW.has_point(cursor) or battle.phase != "fight": return
	_toward_chest = -1
	if field.map_rect.has_point(cursor):
		_clear_aim()
		battle.move_to((cursor - field.map_rect.position) / field.map_rect.size * Battle.WORLD_SIZE)
		return
	if field.map_overlay().has_point(cursor): return
	var point := cursor - field.position
	var id: int = battle.pick(point)
	if not left:
		_clear_aim()
		if id >= 0: battle.pursue(id)
		else: battle.move_to(point)
	elif item_slot >= 0:
		_trigger(item_slot,point,id)
	elif aim_slot >= 0:
		_cast(point,id)
	else:
		for chest in battle.chests:
			if not battle.visible_at(chest.pos): continue
			if point.distance_to(chest.pos + Vector2.UP * 12) < 30:
				if not _open_chest(chest.id):
					_toward_chest = chest.id
					battle.move_to(chest.pos)
				return
		if id >= 0: battle.focus(id)
