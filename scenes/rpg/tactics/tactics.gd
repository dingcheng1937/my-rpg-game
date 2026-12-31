extends "res://scenes/rpg/main.gd"
## The camera, current caster and recipient set are independent. Party indices
## are stable for a run. The simulation owns each hero's current order.
const TacticsHud = preload("res://scenes/rpg/tactics/defense_hud.gd")
const Defense = preload("res://scenes/rpg/defense_battle.gd")
const Journey = preload("res://scenes/rpg/journey_battle.gd")
const TacticsField = preload("res://scenes/rpg/tactics/tactics_field.gd")
const Formation = preload("res://scenes/rpg/tactics/formation.gd")
const CommandQueue = preload("res://scenes/rpg/tactics/command_queue.gd")

var selected: Array[int] = []
var groups := {}
var tactical_pause := false
var journey_dialog := ""
var shop_owner := 0
var shop_choice := -1
var box_start := Vector2.INF
var _extend := false
var _shift := false
var _ctrl := false
var _queue := CommandQueue.new()

func _configure_views() -> void:
	modes = Hud.MODES + ["journey","defense"]
	field = TacticsField.new()
	hud = TacticsHud.new()

func _ready() -> void:
	_configure_views()
	super()
	get_window().title = "烬林小队 · 战术指挥"
	print_verbose("EmberTactics ready ",battle.mode," ",battle.party.size())

func _new_battle(mode: String, size: int):
	if mode == "defense": return Defense.new(3, SEED)
	if mode == "journey": return Journey.new(size, SEED)
	return super(mode, size)

func _opening_hint(mode: String) -> String:
	return ["框选英雄，右键移动    Ctrl + 数字编队    P 暂停布令",
		"清除右上方首营守卫    框选英雄 · 右键集火 · P 暂停",
		"击退追兵    P 暂停布令    Esc 查看操作",
		"Ctrl + A 全选    G 查看林道岗哨    右键前进    P 暂停布令",
		"W 点篝火旁让卫士驻防    G 查看野营    Esc 查看规则"][modes.find(mode)]

func start_run(mode: String, size: int) -> void:
	if not mode in modes or size < 1 or size > Practice.MAX_MEMBERS: return
	selected.assign([0])
	groups.clear()
	tactical_pause = false
	journey_dialog = ""
	shop_owner = 0
	shop_choice = -1
	box_start = Vector2.INF
	_queue = CommandQueue.new()
	super(mode,size)
	battle.command_queue = _queue

func plans_for(index: int) -> Array:
	return _queue.plans_for(index)

func _focus() -> void:
	super()
	_following = false

func _choose(indices: Array, extend := false) -> void:
	var next: Array[int] = []
	if extend: next.assign(selected)
	for i: int in indices:
		if battle.unit_at(i).get("hp",0) <= 0: continue
		if extend and next.has(i): next.erase(i)
		elif not next.has(i): next.append(i)
	if next.is_empty(): return
	var current: int = battle.hero.party_index
	selected = next
	aim_slot = -1
	battle.select_member(current if current in selected else selected.front())

func select_member(index: int) -> void:
	_choose([index])

func _cycle(backwards: bool) -> void:
	if selected.is_empty(): return
	var i := selected.find(battle.hero.party_index)
	aim_slot = -1
	battle.select_member(selected[posmod(i + (-1 if backwards else 1),selected.size())])

func _control_group(number: int, save: bool) -> void:
	if save:
		groups[number] = selected.duplicate()
		_notify("已保存编队 %d   ·   %d 人" % [number,selected.size()])
	elif groups.has(number):
		_choose(groups[number])
	else:
		_notify("编队 %d 为空    Ctrl + %d 保存选区" % [number,number])

func _prune() -> void:
	for i in range(selected.size()-1,-1,-1):
		if battle.unit_at(selected[i]).get("hp",0)<=0: selected.remove_at(i)
	for n in groups.keys():
		var group: Array = groups[n]
		for i in range(group.size()-1,-1,-1):
			if battle.unit_at(group[i]).get("hp",0)<=0: group.remove_at(i)
		if group.is_empty(): groups.erase(n)
	for h: Dictionary in battle.command_units():
		if h.hp<=0: _queue.clear(h.party_index)
	if battle.phase != "fight":
		aim_slot = -1
		box_start = Vector2.INF
		for h: Dictionary in battle.command_units(): _queue.clear(h.party_index)
		return
	if selected.is_empty(): selected.append(battle.hero.party_index)
	if not battle.hero.party_index in selected: battle.select_member(selected.front())

func selection_box() -> Rect2:
	if box_start == Vector2.INF or box_start.distance_to(cursor) < 5: return Rect2()
	return Rect2(box_start,cursor-box_start).abs().intersection(VIEW)

func _finish_selection() -> void:
	var rect := selection_box()
	box_start = Vector2.INF
	var indices: Array[int] = []
	var closest := INF
	for h: Dictionary in battle.command_units():
		if h.hp <= 0: continue
		var feet: Vector2 = h.pos + field.position
		var body := feet - Vector2(0,22)
		if rect.has_area():
			if rect.has_point(body) or rect.has_point(feet): indices.append(h.party_index)
		elif VIEW.has_point(cursor):
			var d := cursor.distance_to(body)
			if d < closest and d < 35:
				closest = d
				indices.assign([h.party_index])
	if not indices.is_empty(): _choose(indices,_extend)

func _issue(action: String, point := Vector2.ZERO, target := -1, append := false) -> void:
	if paused or battle.phase != "fight": return
	aim_slot = -1
	var actors: Array[Dictionary] = []
	if action in ["cast","potion","ability","item_0","item_1"]:
		actors.append(battle.hero)
	else:
		for i in selected:
			var unit: Dictionary = battle.unit_at(i)
			if unit.get("hp",0)>0: actors.append(unit)
	if actors.is_empty(): return
	var slots := {}
	if action in ["move","attack_move"]:
		slots = Formation.destinations(battle,actors,point)
	var accepted := 0
	for h in actors:
		var order := {"action":action, "point":slots.get(h.id,point), "target":target}
		if slots.size()>1: order.formation = true
		if _queue.issue(battle,h,order,append,tactical_pause): accepted += 1
	if not accepted:
		if action in ["item_0","item_1"]:
			_notify(battle.economy.use_blocker(battle,battle.hero,0 if action == "item_0" else 1,point,target))
		elif action == "ability":
			_notify("请在篝火附近选择驻防点" if battle.hero.party_index == 0 else "落点无效或技能尚未就绪")
		else:
			_notify("满血、受控或药剂不可用" if action == "potion" else "当前无法执行指令")
	elif accepted < actors.size():
		_notify("部分英雄受控，无法执行指令")

func _toggle_pause() -> void:
	box_start = Vector2.INF
	super()

func _open_dialog(kind: String) -> void:
	if tactical_pause:
		_notify("请先按 P 恢复战斗")
		return
	if battle.mode == "defense":
		kind = "supply" if kind == "rest" else "shop"
		shop_owner = battle.hero.party_index
		shop_choice = -1
	elif kind == "rest":
		var reason: String = battle.rest_blocker()
		if reason != "":
			_notify(reason)
			return
	elif not battle.reward_available():
		_notify("已分配锁子甲" if battle.reward_owner >= 0 else "清空林道岗哨并脱战后可分配锁子甲")
		return
	journey_dialog = kind
	aim_slot = -1
	box_start = Vector2.INF
	_dragging = false
	toast = ""

func purchase_blocker() -> String:
	var e = battle.economy
	if journey_dialog == "supply": return e.rest_blocker(battle,shop_owner)
	if shop_choice == e.MAIL: return e.mail_blocker(battle,shop_owner)
	if shop_choice < 0: return "点选装备查看差价，确认后立即穿戴。每种主动装备全队限一件。"
	return e.buy_blocker(battle,shop_owner,shop_choice)

func _purchase() -> void:
	if not journey_dialog in ["shop","supply"] or not purchase_blocker().is_empty(): return
	var e = battle.economy
	if journey_dialog == "supply":
		if not e.rest(battle,shop_owner): return
	elif shop_choice == e.MAIL:
		if not e.claim_mail(battle,shop_owner): return
	elif not e.buy(battle,shop_owner,shop_choice): return
	journey_dialog = ""

func _dialog_action(action: Array) -> void:
	# The dialog freezes time and captures input. A click on its backdrop
	# must not spend a potion, move anyone, switch scenes or end a run.
	match action[0]:
		"dismiss":
			journey_dialog = ""
		"owner":
			if action[1] >= 0 and action[1] < battle.party.size(): shop_owner = action[1]
		"offer":
			if journey_dialog == "shop": shop_choice = action[1]
		"purchase":
			_purchase()
		"confirm_rest":
			if journey_dialog != "rest": return
			journey_dialog = ""
			if not battle.rest():
				_notify(battle.rest_blocker())
				return
			_choose(range(battle.party.size()))
			_focus()
			_notify("休整完毕    全队已集结    林道岗哨的守卫已返回")
		"equip":
			if journey_dialog != "reward": return
			var i: int = action[1]
			if i < 0 or i >= battle.party.size() or battle.party[i].hp <= 0: return
			if battle.give_reward(i):
				journey_dialog = ""
				_notify("%d 号 · %s 已装备锁子甲" % [i+1, battle.party[i].name])
	_render(0.0)

func _defense_action(action: Array) -> void:
	if paused or battle.phase != "fight": return
	var b = battle
	var h: Dictionary = b.hero
	match action[0]:
		"reward","rest":
			_open_dialog(action[0])
		"fire","near","far","boss","goal":
			var point: Vector2 = b.boss_pos
			if action[0] == "fire": point = b.fire_pos
			elif action[0] == "near": point = b.near_pos
			elif action[0] == "far": point = b.far_pos
			elif action[0] == "goal" and b.boss.is_empty():
				if not b.near_cleared: point = b.near_pos
				elif not b.far_cleared: point = b.far_pos
			_pan(VIEW.get_center()-point)
		"summon":
			if tactical_pause: _notify("请先按 P 恢复战斗")
			elif not b.summon_boss(): _notify("清除双营后，第七波起可提前引战")
			else: _pan(VIEW.get_center()-b.boss_pos)
		"wave":
			if tactical_pause: _notify("请先按 P 恢复战斗")
			elif not b.request_wave(): _notify("领主出现前，击退当前攻势后可提前迎战")
		"ability":
			if aim_slot == 1: aim_slot = -1
			elif h.stun > 0 or h.cd[1] > b.EPS or h.order == "cast": _notify("技能尚未就绪")
			elif h.mp < b.cost(1): _notify("法力不足")
			else: aim_slot = 1
		"item":
			var slot: int = action[1]
			var id: int = b.economy.item_id(h,slot)
			if aim_slot == slot+2: aim_slot = -1
			elif id < 0: _notify("主动装备格为空    按 E 合成装备")
			elif id == b.economy.MEK: _issue("item_%d" % slot,h.pos,-1,_shift)
			else: aim_slot = slot+2

func _action(action: Array) -> void:
	if action.is_empty(): return
	if journey_dialog != "":
		_dialog_action(action)
		return
	if battle.mode == "defense":
		if action[0] == "size": return
		if action[0] in ["fire","near","far","boss","summon","wave","goal","reward","rest","ability","item"]:
			_defense_action(action)
			return
	match action[0]:
		"rest","reward","fire","goal":
			if paused or battle.phase != "fight" or battle.mode != "journey": return
			if action[0] in ["rest", "reward"]:
				_open_dialog(action[0])
			else:
				var destination: Vector2 = battle.elite_pos if battle.camp_cleared else battle.camp_pos
				if action[0] == "fire": destination = battle.fire_pos
				_pan(VIEW.get_center()-destination)
		"tactical_pause":
			if paused or battle.phase != "fight": return
			tactical_pause = not tactical_pause
			box_start = Vector2.INF
			_dragging = false
			toast = ""
		"stop","stance","potion":
			_issue(action[0],Vector2.ZERO,-1,_shift)
		"select":
			_choose([action[1]],_shift)
		"group":
			_control_group(action[1],false)
		_: super(action)

func _keyboard(key: Key) -> void:
	if journey_dialog != "":
		if key == KEY_ESCAPE: _action(["dismiss"])
		elif battle.mode == "defense":
			if key in [KEY_ENTER, KEY_KP_ENTER]: _action(["purchase"])
			elif key >= KEY_1 and key <= KEY_3: _action(["owner",key-KEY_1])
		elif key in [KEY_ENTER, KEY_KP_ENTER]: _action(["confirm_rest"])
		elif key >= KEY_1 and key <= KEY_6: _action(["equip",key-KEY_1])
		return
	if key == KEY_ESCAPE or battle.phase != "fight":
		super(key)
		return
	if paused: return
	if key >= KEY_1 and key <= KEY_9:
		_control_group(key-KEY_1+1,_ctrl)
		return
	match key:
		KEY_W: _action(["ability"])
		KEY_X: _action(["item",0])
		KEY_C: _action(["item",1])
		KEY_T: _action(["summon"])
		KEY_N: _action(["wave"])
		KEY_F: _action(["rest"])
		KEY_E: _action(["reward"])
		KEY_B: _action(["fire"])
		KEY_G: _action(["goal"])
		KEY_P: _action(["tactical_pause"])
		KEY_TAB: _cycle(_shift)
		KEY_A:
			if _ctrl: _choose(range(battle.party.size()))
			elif VIEW.has_point(cursor): _issue("attack_move",cursor-field.position,-1,_shift)
		KEY_SHIFT,KEY_CTRL: pass
		_: super(key)

func _input(event: InputEvent) -> void:
	if battle == null: return
	if event is InputEventKey:
		if event.keycode == KEY_SHIFT: _shift = event.pressed
		if event.keycode == KEY_CTRL: _ctrl = event.pressed
		if event.pressed and not event.echo:
			var held_ctrl := _ctrl
			var held_shift := _shift
			_ctrl = _ctrl or event.ctrl_pressed
			_shift = _shift or event.shift_pressed
			_keyboard(event.keycode)
			_ctrl = held_ctrl
			_shift = held_shift
		return
	if not event is InputEventMouse: return
	cursor = event.position
	if journey_dialog != "":
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_RIGHT: _action(["dismiss"])
			elif event.button_index == MOUSE_BUTTON_LEFT: _action(hud.action_at(cursor))
		return
	if event is InputEventMouseMotion:
		if _dragging: _pan(field.position+event.relative)
		return
	if not event is InputEventMouseButton: return
	if event.button_index == MOUSE_BUTTON_MIDDLE:
		box_start = Vector2.INF
		_dragging = event.pressed and VIEW.has_point(cursor) and not paused and battle.phase == "fight"
		return
	if _dragging: return
	var left: bool = event.button_index == MOUSE_BUTTON_LEFT
	var right: bool = event.button_index == MOUSE_BUTTON_RIGHT
	if not event.pressed:
		if left and box_start != Vector2.INF: _finish_selection()
		return
	var append: bool = _shift or event.shift_pressed
	if left:
		var action: Array = hud.action_at(cursor)
		if not action.is_empty():
			var held_shift := _shift
			_shift = append
			_action(action)
			_shift = held_shift
			return
	if paused or battle.phase != "fight": return
	if right and (aim_slot >= 0 or box_start != Vector2.INF):
		aim_slot = -1
		box_start = Vector2.INF
		return
	if right and battle.mode == "journey" and TacticsHud.ROUTE.has_point(cursor): return
	if right and battle.mode == "defense" and TacticsHud.PANEL.has_point(cursor): return
	if Hud.MAP.has_point(cursor):
		var dest := hud.map_target(battle,cursor)
		if left: _pan(VIEW.get_center()-dest)
		elif right: _issue("move",dest,-1,append)
		return
	if not VIEW.has_point(cursor): return
	var point := cursor-field.position
	if left and aim_slot >= 0:
		if aim_slot == 0: _issue("cast",point,-1,append)
		elif aim_slot == 1: _issue("ability",battle.ability_point(battle.hero,point),-1,append)
		else: _issue("item_%d" % (aim_slot-2),point,battle.pick(point),append)
	elif left:
		box_start = cursor
		_extend = append
	elif right:
		var target: int = battle.pick(point)
		_issue("move" if target == -1 else "attack",point,target,append)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_shift = false
		_ctrl = false
		box_start = Vector2.INF

func _process(dt: float) -> void:
	if paused or journey_dialog != "" or battle.phase != "fight":
		hud.queue_redraw()
		return
	_toast_left = maxf(0,_toast_left-dt)
	if _toast_left <= 0: toast = ""
	var before: float = battle.clock
	if not tactical_pause:
		var caster: int = battle.hero.id
		battle.step(dt)
		_prune()
		if caster != battle.hero.id: aim_slot = -1
	_render(battle.clock-before)
