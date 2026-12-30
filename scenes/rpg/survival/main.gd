extends "res://scenes/rpg/tactics/tactics.gd"
## The three heroes share a clock. Menus capture every input while the clock
## is stopped. Player-issued tactical pause still allows planning orders.
const Survival = preload("res://scenes/rpg/survival/battle.gd")
const SurvivalHud = preload("res://scenes/rpg/survival/dialogs.gd")
const SurvivalField = preload("res://scenes/rpg/survival/field.gd")
const Gear = preload("res://scenes/hunt/gear_panel.gd")
const Book = Survival.Book
const Items = Survival.Items
const CAST_KEYS := [KEY_Q,KEY_W,KEY_E,KEY_R]
const USE_KEYS := [KEY_Z,KEY_X,KEY_C,KEY_V,KEY_N,KEY_M]
var gear := Gear.new()
var panel := ""
var chosen := -1
var learner := -1
var seed_override := -1
var record_path := "user://ember_survival_records.cfg"
var best := 0
var unlocked := false
var seal := false
var record_broken := false
var newly_unlocked := false
var save_failed := false


func _configure_views() -> void:
	modes = ["survival"]
	field = SurvivalField.new()
	hud = SurvivalHud.new()


func _ready() -> void:
	_read_record()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed=") and arg.trim_prefix("--seed=").is_valid_int():
			seed_override = maxi(0,int(arg.trim_prefix("--seed=")))
	super()
	add_child(gear)
	gear.gear_keys = SurvivalHud.GEAR_KEYS
	gear.closed.connect(_close_gear)
	get_window().title = "烬林小队 · 无尽生存"
	print_verbose("EmberSurvival ready ",battle.mode," ",battle.party.size())


func _read_record() -> void:
	var cfg := ConfigFile.new()
	if record_path.is_empty() or cfg.load(record_path) != OK: return
	best = maxi(0,int(cfg.get_value("survival","best",0)))
	unlocked = cfg.get_value("survival","seal",false) == true


func _save_record() -> void:
	if record_path.is_empty(): return
	var cfg := ConfigFile.new()
	cfg.set_value("survival","best",best)
	cfg.set_value("survival","seal",unlocked)
	save_failed = cfg.save(record_path) != OK
	if save_failed: _notify("本机记录保存失败")


func _new_battle(_mode: String, _size: int):
	return Survival.new(seed_override,unlocked and seal)


func _opening_hint(_mode: String) -> String:
	return "全队已选中    ·    右键集火第一营的守卫"


func start_run(_mode: String, _size: int) -> void:
	panel = "start"
	chosen = -1
	learner = -1
	record_broken = false
	newly_unlocked = false
	_shift = false
	_ctrl = false
	super("survival",3)
	# Tactics installs its ordinary queue after constructing the scene.
	_queue = Survival.Orders.new()
	battle.command_queue = _queue
	_choose([0,1,2])
	_focus()
	toast = ""
	_render(0.0)


func _focus() -> void:
	super()
	_following = true


func _render(simulated: float) -> void:
	super(simulated)
	field.item_slot = aim_slot-4 if aim_slot >= 4 else -1
	if field.item_slot >= 0: field.aim_slot = -1


func _show(kind: String) -> void:
	battle.fast_travel = false
	panel = kind
	aim_slot = -1
	chosen = -1
	learner = -1
	box_start = Vector2.INF
	_dragging = false
	toast = ""
	_render(0.0)


func _check_events() -> void:
	if not unlocked and battle.defeated_hunts > 0:
		unlocked = true
		newly_unlocked = true
		_save_record()
		if not save_failed: _notify("已解锁术士开局技能 · 烬光阵")
	if battle.phase == "lost":
		if panel == "result": return
		record_broken = floori(battle.clock) > best
		best = maxi(best,floori(battle.clock))
		_save_record()
		_show("result")
	elif battle.rescues > 0:
		if panel != "rescue": _show("rescue")
	elif not battle.growth.choices.is_empty():
		if panel != "draft": _show("draft")
	elif panel in ["rescue","draft"]: _show("")


func _process(dt: float) -> void:
	if not panel.is_empty() or gear.visible:
		hud.queue_redraw()
		return
	super(dt)
	_check_events()


func _open_gear(kind: String) -> void:
	var chest := {}
	if kind == "chest":
		var near: Dictionary = battle.nearest_chest()
		if near.is_empty():
			_notify("靠近宝箱后按 F，任意队员都能开箱")
			return
		chest = battle.open_chest(near.id)
		if chest.is_empty(): return
	_show("")
	gear.recipient = battle.hero.name.right(2)
	match kind:
		"chest": gear.open_chest(battle.loadout,chest.cards,chest.tier,chest.level)
		"forge": gear.open_forge(battle.loadout)
		_: gear.open_inventory(battle.loadout)


func _close_gear() -> void:
	battle.current().sync_stats()
	battle.current().project_order()
	_shift = false
	_ctrl = false
	_render(0.0)


func _learn(index: int, slot := -1) -> void:
	if chosen < 0 or index < 0 or index >= 3: return
	var h: Dictionary = battle.party[index]
	var choice = battle.growth
	if choice.rank_after(h,chosen) == 0: return
	if slot < 0 and choice.suggested(h,chosen) == -1:
		learner = index
		return
	if not choice.learn(battle,chosen,index,slot): return
	chosen = -1
	learner = -1
	panel = ""
	_check_events()
	_render(0.0)


func _swap(slot: int) -> void:
	if chosen < 0 or battle.in_combat: return
	if battle.loadout.assign_skill(chosen,slot,true):
		battle.current().skill_changed()
		chosen = -1


func _back() -> void:
	match panel:
		"draft":
			if learner >= 0: learner = -1
			else: chosen = -1
		"library":
			if chosen >= 0: chosen = -1
			else: _show("")
		"help": _show("")
		"abandon": _show("help")


func _menu_action(action: Array) -> void:
	match action[0]:
		"back": _back()
		"seal":
			if not unlocked: return
			seal = not seal
			var mage = battle.party[2].build
			mage.slots[0] = Book.SEAL if seal else Book.WAVE
			mage.known = {mage.slots[0]:1}
			mage.sync_skills()
			battle.actors[2].skill_changed()
		"begin":
			_show("")
			_notify(_opening_hint("survival"))
		"reset": start_run("survival",3)
		"abandon": _show("abandon")
		"sound": _muted = not _muted
		"card":
			if action[1] in battle.growth.choices:
				chosen = action[1]
				learner = -1
		"learn": _learn(action[1])
		"replace": _learn(learner,action[1])
		"rescue":
			if battle.rescue(action[1]):
				panel = ""
				_check_events()
				_render(0.0)
		"book": chosen = action[1]
		"slot": _swap(action[1])
		"reader":
			if battle.party[action[1]].hp > 0:
				_choose([action[1]])
				chosen = -1
		"close": _show("")


func _personal(action: String, point: Vector2, target := -1, append := false) -> void:
	aim_slot = -1
	var order := {"action":action,"point":point,"target":target}
	var old := toast
	if not _queue.issue(battle,battle.hero,order,append,tactical_pause):
		if toast == old: _notify("当前无法使用，请检查目标与冷却")
		return
	_check_events()


func _prime(slot: int) -> void:
	if aim_slot == slot:
		aim_slot = -1
		return
	aim_slot = -1
	var h: Dictionary = battle.hero
	if slot < 4:
		var id: int = h.build.slots[slot]
		if id < 0:
			_notify("主动位空缺  ·  升级学新招，按 K 调整技能")
			return
		if not battle.current().can_aim(slot): return
		if Book.ALL[id].target in ["self","facing"]:
			_personal("skill_%d" % slot,h.pos,-1,_shift)
			return
	else:
		var id: int = h.build.gear[slot-4]
		if id < 0 or not Items.active(id):
			_notify("装备位空缺  ·  按 B 穿戴或按 G 合成" if id < 0 else "被动装备  ·  穿戴即生效")
			return
		if Items.target(id) == "self":
			_personal("item_%d" % (slot-4),h.pos,-1,_shift)
			return
	aim_slot = slot


func _action(action: Array) -> void:
	if action.is_empty(): return
	if not panel.is_empty():
		_menu_action(action)
		hud.queue_redraw()
		return
	if battle.blocked(): return
	match action[0]:
		"help","library": _show(action[0])
		"travel":
			if battle.fast_travel: battle.fast_travel = false
			elif not tactical_pause and battle.can_speed_up(): battle.fast_travel = true
			else: _notify("恢复行动且脱离战斗后可快进，追兵预警时自动停下")
		"tactical_pause":
			battle.fast_travel = false
			super(action)
		"bag","forge","chest": _open_gear(action[0])
		"prime": _prime(action[1])
		"team": _choose([0,1,2])
		"potion","mana": _personal(action[0],battle.hero.pos,-1,_shift)
		"camp":
			var goal: Dictionary = hud.destination(battle)
			if not goal.is_empty():
				_following = false
				_pan(VIEW.get_center()-goal.pos)
				_notify("按空格回到主控")
		_: super(action)


func _menu_key(key: Key) -> void:
	if key == KEY_ESCAPE:
		_back()
		return
	var n := int(key)-KEY_1
	match panel:
		"start":
			if key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: _action(["begin"])
			elif key == KEY_TAB: _action(["seal"])
		"result":
			if key in [KEY_ENTER,KEY_KP_ENTER]: _action(["reset"])
		"rescue":
			if n >= 0 and n < 3: _action(["rescue",n])
		"draft":
			if learner >= 0:
				var slots: Array = battle.growth.sockets(chosen)
				if n >= 0 and n < slots.size(): _action(["replace",slots[n]])
			elif n >= 0 and n < 3:
				if chosen >= 0: _action(["learn",n])
				elif n < battle.growth.choices.size(): _action(["card",battle.growth.choices[n]])
		"library":
			if key == KEY_K: _show("")
			elif n >= 0 and n < 3: _action(["reader",n])
			elif key in CAST_KEYS: _swap(CAST_KEYS.find(key))


func _keyboard(key: Key) -> void:
	if not panel.is_empty():
		_menu_key(key)
		return
	if battle.blocked(): return
	if key == KEY_ESCAPE:
		if aim_slot >= 0: aim_slot = -1
		else: _show("help")
	elif key in CAST_KEYS: _prime(CAST_KEYS.find(key))
	elif key in USE_KEYS: _prime(USE_KEYS.find(key)+4)
	elif key >= KEY_F1 and key <= KEY_F3: _choose([int(key)-KEY_F1])
	elif key >= KEY_1 and key <= KEY_9: _control_group(key-KEY_1+1,_ctrl)
	else:
		match key:
			KEY_F: _open_gear("chest")
			KEY_B: _open_gear("bag")
			KEY_G: _open_gear("forge")
			KEY_K: _show("library")
			KEY_L: _action(["travel"])
			KEY_D: _action(["potion"])
			KEY_T: _action(["mana"])
			KEY_SPACE,KEY_P,KEY_TAB,KEY_A,KEY_H,KEY_S: super(key)


func _input(event: InputEvent) -> void:
	if battle == null: return
	if gear.visible:
		gear.handle_input(event)
		return
	if event is InputEventMouse:
		cursor = event.position
		if not panel.is_empty():
			if event is InputEventMouseButton and event.pressed:
				if event.button_index == MOUSE_BUTTON_LEFT: _action(hud.action_at(cursor))
				elif event.button_index == MOUSE_BUTTON_RIGHT: _back()
			return
		if event is InputEventMouseButton and event.pressed:
			var left: bool = event.button_index == MOUSE_BUTTON_LEFT
			if (left and Hud.MAP.has_point(cursor)) or (event.button_index == MOUSE_BUTTON_MIDDLE and VIEW.has_point(cursor)):
				_following = false
			if left and aim_slot >= 0 and VIEW.has_point(cursor):
				var point := cursor-field.position
				var target: int = battle.pick(point)
				if aim_slot < 4:
					var reason: String = battle.current().aim_error(aim_slot,point,target)
					if not reason.is_empty():
						_notify(reason)
						return
				var name_key := "skill_%d" % aim_slot if aim_slot < 4 else "item_%d" % (aim_slot-4)
				_personal(name_key,point,target,_shift or event.shift_pressed)
				return
	super(event)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and battle != null:
		_dragging = false
		if panel.is_empty() and not gear.visible and not battle.blocked() and not tactical_pause:
			aim_slot = -1
			_action(["tactical_pause"])
