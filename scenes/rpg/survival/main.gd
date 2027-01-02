extends "res://scenes/rpg/tactics/tactics.gd"
## All heroes share a clock. Menus capture every input while the clock
## is stopped. Player-issued tactical pause still allows planning orders.
const Survival = preload("res://scenes/rpg/survival/battle.gd")
const SurvivalHud = preload("res://scenes/rpg/survival/dialogs.gd")
const SurvivalField = preload("res://scenes/rpg/survival/field.gd")
const Gear = preload("res://scenes/rpg/survival/gear_panel.gd")
const Book = Survival.Book
const Items = Survival.Items
const Replay = preload("res://scenes/rpg/survival/replay.gd")
const Bindings = preload("res://scenes/rpg/survival/bindings.gd")
var bindings := Bindings.new()
const DOUBLE_TAP_MS := 330
const EDGE_WIDTH := 14.0
const ROGUE_ZOOM := 0.50 / 0.292
const REPAUSE_COOLDOWN := 1.0
const ORDER_CLICK = preload("res://Audio/Sounds/Menu/Move2.wav")
var rogue_zoom := ROGUE_ZOOM
var repause_cd_left := 0.0
var attack_aim := false
var _aim_started := 0
var _last_select := -1
var _last_tap := 0
var _map_drag := false
var _pointer_in_window := true
var _pan_fraction := Vector2.ZERO
var _clicked_at := -100
var gear := Gear.new()
var held := {}
var item_notice := ""
var panel := ""
var chosen := -1
var learner := -1
var seed_override := -1
var departure_roles: Array[int] = []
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
	var replay := DisplayServer.get_name()=="headless" and "--replay" in OS.get_cmdline_user_args()
	if replay: record_path = ""
	_read_record()
	for arg in OS.get_cmdline_user_args():
		if arg=="--preset=expedition": departure_roles.assign(Survival.EXPEDITION)
		if arg=="--preset=woodland": departure_roles.assign(Survival.WOODLAND)
		if arg.begins_with("--seed=") and arg.trim_prefix("--seed=").is_valid_int():
			seed_override = maxi(0,int(arg.trim_prefix("--seed=")))
	super()
	add_child(gear)
	gear.forge.recommendations.assign([42,104,107])
	gear.gear_keys = bindings.names(4,6)
	gear.closed.connect(_close_gear)
	get_window().title = "烬林 · 小队追猎   6.83d"
	print_verbose("EmberSurvival ready ",battle.mode," ",battle.party.size()," 6.83d ",
		" / ".join(battle.party.map(func(h): return h.name)),"  skills=",Survival.Rogue.SPECS.size() if battle.rogue else battle.loadout.group_count,
		"  items=",Items.IDS.size(),"  neutrals=",battle.wilds.camp.members.size())
	if replay:
		_muted = true
		set_process(false)
		_play_inputs.call_deferred()


func _play_inputs() -> void:
	var replay := Replay.new()
	get_tree().quit(0 if replay.play(self) else 1)


func _read_record() -> void:
	if record_path.is_empty(): return
	var cfg := ConfigFile.new()
	if cfg.load(record_path)==OK:
		best = maxi(0,int(cfg.get_value("survival","best",0)))
		unlocked = cfg.get_value("survival","seal",false) == true
	if cfg.load(record_path.get_basename()+"_controls.cfg")!=OK: return
	bindings.restore(cfg.get_value("controls","hotkeys",[]))
	bindings.pan_speed = clampi(int(cfg.get_value("controls","edge_speed",850)),400,1600)
	bindings.edge_enabled = cfg.get_value("controls","edge_enabled",true)==true
	_muted = cfg.get_value("controls","muted",false)==true


func _save_record() -> void:
	if record_path.is_empty(): return
	var cfg := ConfigFile.new()
	cfg.set_value("survival","best",best)
	cfg.set_value("survival","seal",unlocked)
	save_failed = cfg.save(record_path) != OK
	if save_failed: _notify("本机记录保存失败")


func _save_controls() -> void:
	if record_path.is_empty(): return
	var cfg := ConfigFile.new()
	cfg.set_value("controls","hotkeys",bindings.codes)
	cfg.set_value("controls","edge_speed",bindings.pan_speed)
	cfg.set_value("controls","edge_enabled",bindings.edge_enabled)
	cfg.set_value("controls","muted",_muted)
	if cfg.save(record_path.get_basename()+"_controls.cfg")!=OK:
		bindings.message = "设置仅本次生效，未能保存到本机"


func _new_battle(_mode: String, size: int):
	return Survival.new(seed_override,unlocked and seal,size,departure_roles)


func next_preset() -> Array:
	if battle.rogue: return Survival.EXPEDITION
	if departure_roles==Survival.WOODLAND: return Survival.ROGUE
	return Survival.WOODLAND


func _preview_party(size: int, change := -1, switch_roster := false) -> void:
	if panel!="start" or size<1 or size>Survival.MAX_MEMBERS: return
	if switch_roster:
		departure_roles.assign(next_preset())
	elif change>=0 and change<battle.party.size():
		var pool: Array = Survival.Rogue.ROLES if battle.rogue else Survival.AVAILABLE
		var role: int = pool.find(departure_roles[change])
		departure_roles[change] = pool[(role+1)%pool.size()]
	elif size==battle.party.size(): return
	# Changing a slot is a preview of the same run, not a map reroll.
	var previous := seed_override
	seed_override = battle.seed_used
	start_run("survival",size)
	seed_override = previous


func _opening_hint(_mode: String) -> String:
	if battle!=null and battle.rogue: return "右键集火首营    ·    五营升六，必选大招"
	return "右键集火首营守卫    ·    Ctrl A 选中全队"


func start_run(_mode: String, size: int) -> void:
	held = {}
	var defaults: Array = Survival.ROGUE if departure_roles.is_empty() or departure_roles[0] in Survival.Rogue.ROLES else Survival.EXPEDITION
	while departure_roles.size()<Survival.MAX_MEMBERS:
		departure_roles.append(defaults[departure_roles.size()])
	initial_size = clampi(size,1,Survival.MAX_MEMBERS)
	panel = "start"
	chosen = -1
	learner = -1
	record_broken = false
	newly_unlocked = false
	_shift = false
	_ctrl = false
	_map_drag = false
	_last_select = -1
	attack_aim = false
	_pan_fraction = Vector2.ZERO
	super("survival",initial_size)
	# Tactics installs its ordinary queue after constructing the scene.
	var orders := Survival.Orders.new()
	orders.accepted.connect(_acknowledge)
	_queue = orders
	battle.command_queue = _queue
	repause_cd_left = 0.0
	battle.loot.received.connect(received)
	battle.loot.feedback.connect(_item_notice)
	_choose(range(battle.party.size()))
	_focus()
	_following = false
	toast = ""
	_render(0.0)


func zoom_level() -> float:
	return rogue_zoom if (battle != null and battle.rogue) else 1.0


func screen_to_world(p: Vector2) -> Vector2:
	return (p - field.position) / zoom_level()


func world_to_screen(p: Vector2) -> Vector2:
	return p * zoom_level() + field.position


func _pan(offset: Vector2) -> void:
	var z := zoom_level()
	field.scale = Vector2.ONE * z
	field.position = offset.clamp(VIEW.end - battle.world_extent * z, VIEW.position).round()


func _focus() -> void:
	_following = true
	_dragging = false
	_pan(VIEW.get_center() - battle.hero.pos * zoom_level())


func _finish_selection() -> void:
	var rect := selection_box()
	box_start = Vector2.INF
	var indices: Array[int] = []
	var closest := INF
	var z := zoom_level()
	for h in battle.command_units():
		if h.hp <= 0: continue
		var feet: Vector2 = world_to_screen(h.pos)
		var body := feet - Vector2(0, 22.0)
		if rect.has_area():
			if rect.has_point(body) or rect.has_point(feet): indices.append(h.party_index)
		elif VIEW.has_point(cursor):
			var d := cursor.distance_to(body)
			if d < closest and d < 35.0:
				closest = d
				indices.assign([h.party_index])
	if not indices.is_empty(): _choose(indices, _extend)


func _acknowledge(h: Dictionary, action: String, point: Vector2, target: int) -> void:
	if toast==_opening_hint("survival"): toast = ""
	if action in ["pickup","collect"]:
		var verb := "拾取" if target<0 else "开箱"
		_notify(Survival.Loot.label(h)+(" 已排队" if tactical_pause else " 前往")+verb)
	elif battle.loot.is_transfer(action):
		var task := "交给 "+Survival.Loot.label(battle.party[target]) if target>=0 else "放下物品"
		_item_notice(Survival.Loot.label(h)+"  ·  "+task)
	if not tactical_pause or action in ["stance","stop","potion","mana"]:
		var mark := -1 if action in ["pickup","collect"] or battle.loot.is_transfer(action) or action.begins_with("swap_") else target
		field.confirm(h,action,point,mark)
	var now := Time.get_ticks_msec()
	if _muted or now-_clicked_at < 85: return
	_clicked_at = now
	for voice in _voices:
		if voice.playing: continue
		voice.stream = ORDER_CLICK
		voice.volume_db = -26
		voice.play()
		return


func _play(kind: String, p: Vector2, to: Vector2, amount: float) -> void:
	if kind == "swing": kind = "arc"
	elif kind.begins_with("cast_"): kind = "bolt"
	super(kind,p,to,amount)


func _choose(indices: Array, extend := false) -> void:
	var previous: int = battle.hero.id
	super(indices,extend)
	if previous != battle.hero.id: _following = false
	attack_aim = false


func _cycle(backwards: bool) -> void:
	_following = false
	attack_aim = false
	super(backwards)


func _hot_select(key: Key, indices: Array) -> void:
	var now := Time.get_ticks_msec()
	var center := key == _last_select and now-_last_tap <= DOUBLE_TAP_MS
	_choose(indices)
	if center and battle.hero.party_index in indices:
		_focus()
		_following = false
	_last_select = -1 if center else int(key)
	_last_tap = now


func _group_key(key: Key) -> void:
	var number := int(key)-KEY_0
	if _ctrl:
		_last_select = -1
		_control_group(number,true)
	elif _shift:
		_last_select = -1
		var merged: Array = groups.get(number,[]).duplicate()
		for index in selected:
			if index not in merged: merged.append(index)
		groups[number] = merged
		_notify("编队 %d 已合并选区  ·  %d 个单位" % [number,merged.size()])
	elif groups.has(number): _hot_select(key,groups[number])
	else: _control_group(number,false)


func _select_kind(point: Vector2, extend: bool) -> bool:
	# Only pick bodies in this camera. An illusion is always its own type,
	# even though it borrows the appearance of the hero that spawned it.
	var nearby: Array[Dictionary] = []
	var closest := 35.0
	var hit := {}
	for h in battle.command_units():
		var screen: Vector2 = world_to_screen(h.pos)-Vector2(0,22)
		if h.hp<=0 or not VIEW.has_point(screen): continue
		nearby.append(h)
		if screen.distance_to(point)<closest:
			closest = screen.distance_to(point)
			hit = h
	if hit.is_empty(): return false
	var indices: Array = selected.duplicate() if extend else []
	for h in nearby:
		if h.kind!=hit.kind or h.get("hero_id","")!=hit.get("hero_id",""): continue
		if h.kind=="illusion" and battle.party[h.owner_index].hero_id!=battle.party[hit.owner_index].hero_id: continue
		if h.party_index not in indices: indices.append(h.party_index)
	box_start = Vector2.INF
	_choose(indices)
	return true


func _edge_scroll(dt: float) -> void:
	if not bindings.edge_enabled: return
	if _dragging or _map_drag or not _pointer_in_window or box_start != Vector2.INF: return
	var size := Vector2(VIEW.size.x,720)
	if not Rect2(Vector2.ZERO,size).has_point(cursor) or Hud.MAP.has_point(cursor): return
	var inset := Vector2.ONE*EDGE_WIDTH
	var velocity := (cursor.clamp(inset,size-inset)-cursor)/EDGE_WIDTH
	if velocity.is_zero_approx():
		_pan_fraction = Vector2.ZERO
		return
	if not hud.action_at(cursor).is_empty(): return
	_following = false
	var delta := velocity.limit_length()*bindings.pan_speed*minf(dt,0.05)+_pan_fraction
	_pan_fraction = delta-delta.round()
	_pan(field.position+delta.round())


func _render(simulated: float) -> void:
	if _following: _focus()
	field.scale = Vector2.ONE * zoom_level()
	field.aim_slot = aim_slot
	field.aim_point = screen_to_world(cursor)
	field.hover_id = battle.pick(field.aim_point) if VIEW.has_point(cursor) else -1
	field.item_slot = aim_slot-4 if aim_slot >= 4 else -1
	if field.item_slot >= 0: field.aim_slot = -1
	if not hud.action_at(cursor).is_empty():
		field.aim_slot = -1
		field.item_slot = -1
		field.hover_id = -1
	field.advance(simulated)
	hud.queue_redraw()


func _show(kind: String) -> void:
	held = {}
	battle.fast_travel = false
	panel = kind
	aim_slot = -1
	attack_aim = false
	_map_drag = false
	_last_select = -1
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
		if not save_failed: _notify("已解锁烬林术士开局技能 · 烬光阵")
	if battle.phase == "lost":
		if panel == "result": return
		record_broken = floori(battle.clock) > best
		best = maxi(best,floori(battle.clock))
		_save_record()
		_show("result")
	elif battle.rescues > 0:
		if battle.hero.get("temporary",false): _choose([battle.hero.owner_index])
		if panel != "rescue": _show("rescue")
	elif not battle.growth.choices.is_empty():
		if panel != "draft": _show("draft")
	else:
		if panel in ["rescue","draft"]: _show("")
		if not tactical_pause: battle.loot.resolve(battle)
		if not gear.visible and not battle.loot.opened.is_empty():
			var opened: Dictionary = battle.loot.opened
			var chest: Dictionary = opened.source
			_show("")
			gear.view_member(opened.owner)
			gear.open_chest(gear._data,chest.cards,chest.tier,chest.level)


func _process(dt: float) -> void:
	if not panel.is_empty() or gear.visible:
		hud.queue_redraw()
		return
	_edge_scroll(dt)
	field.tick_feedback(dt)
	var lead: int = battle.hero.id
	var before_clock: float = battle.clock
	super(dt)
	if not tactical_pause and repause_cd_left > 0.0:
		var sim_dt: float = maxf(0.0, battle.clock - before_clock)
		repause_cd_left = maxf(0.0, repause_cd_left - sim_dt)
	if lead != battle.hero.id: attack_aim = false
	if not held.is_empty() and not _still_held(): held = {}
	_check_events()


func _pointed_loot() -> Dictionary:
	if not VIEW.has_point(cursor) or Hud.MAP.has_point(cursor) or not hud.action_at(cursor).is_empty(): return {}
	return field.loot_at(screen_to_world(cursor))


func nearby_loot() -> Dictionary:
	return battle.loot.nearest(battle,_pointed_loot().get("id",-1))


func _open_gear(kind: String) -> void:
	if not _hero_selected(): return
	if kind == "chest":
		var near := nearby_loot()
		if near.is_empty():
			_notify("主控附近没有可取物品    ·    右键宝箱或物品可走近拾取")
			return
		if tactical_pause or _shift:
			_personal("collect",near.pos,near.id,_shift)
		elif near.has("piece"):
			battle.loot.recover(battle,battle.current(),near)
		elif not battle.open_chest(near.id).is_empty():
			_check_events()
		return
	_show("")
	gear.view_member(battle.hero.party_index)
	match kind:
		"forge": gear.open_forge(battle.loadout)
		_: gear.open_inventory(battle.loadout)


func _item_notice(message: String) -> void:
	item_notice = message
	_notify(message)


func received(result: Dictionary) -> void:
	var who := Survival.Loot.label(battle.party[result.owner])
	var title := Items.title(result.item)
	if result.slot<0:
		_item_notice("%s  ·  %s已入包，未装备    ·    B 查看" % [who,title])
	else:
		_item_notice("%s  ·  %s已装备到 %s 格" % [who,title,gear.gear_keys[result.slot]]+("，旧物入包" if result.replaced else ""))
	hud.queue_redraw()


func _close_gear() -> void:
	battle.loot.close(battle)
	for a in battle.actors:
		if a.hero.hp<=0: continue
		a.refresh_equipment()
	_shift = false
	_ctrl = false
	_render(0.0)


func _learn(index: int, slot := -1) -> void:
	if chosen < 0 or index < 0 or index >= battle.party.size(): return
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
		"help","rest": _show("")
		"bindings":
			bindings.message = ""
			if bindings.capture>=0: bindings.capture = -1
			else: _show("help")
		"abandon": _show("help")


func _menu_action(action: Array) -> void:
	match action[0]:
		"back": _back()
		"size": _preview_party(action[1])
		"roster": _preview_party(initial_size,-1,true)
		"role": _preview_party(initial_size,action[1])
		"seal":
			if not unlocked or 0 not in battle.roster: return
			seal = not seal
			for i in battle.roster.size():
				if battle.roster[i]!=0: continue
				var mage = battle.party[i].build
				mage.slots[0] = Book.SEAL if seal else Book.WAVE
				mage.known = {mage.slots[0]:1}
				mage.sync_skills()
				battle.actors[i].skill_changed()
		"begin":
			_show("")
			_notify(_opening_hint("survival"))
		"reset": start_run("survival",initial_size)
		"confirm_rest":
			_show("")
			if not battle.rest(): _notify(battle.rest_blocker())
			_render(0.0)
		"abandon": _show("abandon")
		"sound":
			_muted = not _muted
			_save_controls()
		"bindings": _show("bindings")
		"capture":
			bindings.capture = action[1]
			bindings.message = ""
		"preset":
			bindings.preset(action[1])
			gear.gear_keys = bindings.names(4,6)
			_save_controls()
		"edge":
			bindings.edge_enabled = not bindings.edge_enabled
			_save_controls()
		"speed":
			if bindings.edge_enabled:
				bindings.pan_speed = clampi(bindings.pan_speed+action[1],400,1600)
				_save_controls()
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
	attack_aim = false
	if not _hero_selected(): return
	var order := {"action":action,"point":point,"target":target}
	var old := toast
	if not _queue.issue(battle,battle.hero,order,append,tactical_pause):
		if toast == old: _notify("当前无法使用，请检查目标与冷却")
		return
	_prune()
	_check_events()


func _hero_selected() -> bool:
	if not battle.hero.get("temporary",false): return true
	_notify("请先选择英雄    ·    Tab 切换主控")
	return false


func _friendly_aim() -> bool:
	if aim_slot<0 or aim_slot>=4 or battle.hero.get("temporary",false): return false
	return battle.current()._entry(aim_slot).target in ["ally","unit"]


func spell_target(point: Vector2) -> int:
	# Ally-only spells ignore enemy bodies. Dual-use spells prefer the
	# closer of the two hit centres. Use the same test in the preview.
	var target: int = battle.pick(point)
	if not _friendly_aim(): return target
	var index := _unit_under_cursor(point)
	if index<0: return target
	var ally: Dictionary = battle.unit_at(index)
	if target<0 or battle.current()._entry(aim_slot).target=="ally": return ally.id
	# Match the screen-space hit centres used by _unit_under_cursor and
	# battle.pick so aiming, preview and actual cast agree at every zoom.
	var foe: Dictionary = battle.enemy(target)
	var friendly := point.distance_squared_to(ally.pos-Vector2(0,22.0/zoom_level()))
	var hostile := point.distance_squared_to(foe.pos-Vector2(0,battle.pick_height(foe)))
	return ally.id if friendly<hostile else target


func _aim_at_member(index: int, append: bool) -> void:
	var h: Dictionary = battle.unit_at(index)
	if h.get("hp",0)<=0:
		_notify("请选择存活友军")
		return
	_personal("skill_%d"%aim_slot,h.pos,h.id,append)


func _prime(slot: int) -> void:
	attack_aim = false
	if not _hero_selected(): return
	var h: Dictionary = battle.hero
	if tactical_pause and h.stun > 0.0:
		var saved_stun: float = h.stun
		h.stun = 0.0
		_prime_body(slot)
		h.stun = saved_stun
		return
	_prime_body(slot)


func _prime_body(slot: int) -> void:
	var h: Dictionary = battle.hero
	if aim_slot == slot:
		if _friendly_aim() and Time.get_ticks_msec()-_aim_started<=DOUBLE_TAP_MS:
			_aim_at_member(h.party_index,_shift)
			return
		aim_slot = -1
		if slot>=4 and Time.get_ticks_msec()-_aim_started<=DOUBLE_TAP_MS and Items.Effects.can_self_cast(h.build.gear[slot-4]):
			_personal("item_%d" % (slot-4),h.pos,-1,_shift)
		return
	aim_slot = -1
	if slot < 4:
		var id: int = h.build.slots[slot]
		if id < 0:
			_notify("主动位空缺  ·  升级学新招，按 K 调整技能")
			return
		if not battle.current().can_aim(slot): return
		if h.build.skill_rows[id].target in ["self","facing"]:
			_personal("skill_%d" % slot,h.pos,-1,_shift)
			return
	else:
		var id: int = h.build.gear[slot-4]
		if id < 0 or not Items.active(id):
			_notify("装备位空缺  ·  按 B 穿戴或按 G 购买" if id < 0 else "被动装备  ·  穿戴即生效")
			return
		if Items.target(id) == "self":
			_personal("item_%d" % (slot-4),h.pos,-1,_shift)
			return
	_aim_started = Time.get_ticks_msec()
	aim_slot = slot


func _action(action: Array, force_pause := false) -> void:
	if action.is_empty(): return
	if not panel.is_empty():
		_menu_action(action)
		hud.queue_redraw()
		return
	if battle.blocked(): return
	match action[0]:
		"help": _show("help")
		"fire":
			var reason: String = battle.rest_blocker()
			if reason.is_empty():
				_show("rest")
			else:
				_following = false
				_pan(VIEW.get_center()-battle.spawn_point*zoom_level())
				_notify(reason+"    ·    右键金色火圈归队，路上照常计时")
		"library":
			if _hero_selected(): _show("library")
		"travel":
			if battle.fast_travel: battle.fast_travel = false
			elif not tactical_pause and battle.can_speed_up(): battle.fast_travel = true
			else: _notify("恢复行动且脱离战斗后可快进，追兵预警时自动停下")
		"tactical_pause":
			# Only player-initiated pauses obey the 1.0s combat cooldown.
			# Losing window focus must always freeze the clock immediately.
			if not force_pause and not tactical_pause and battle.in_combat and repause_cd_left > 0.0:
				_notify("交战再暂停冷却中（%.1f 秒）" % repause_cd_left)
				return
			var was_paused := tactical_pause
			battle.fast_travel = false
			super(action)
			if was_paused and not tactical_pause and battle.in_combat:
				repause_cd_left = REPAUSE_COOLDOWN
		"bag","forge","chest": _open_gear(action[0])
		"prime": _prime(action[1])
		"team": _choose(battle.command_units().map(func(h): return h.party_index))
		"attack_aim": _keyboard(KEY_A)
		"warning":
			_following = false
			_pan(VIEW.get_center()-battle.incoming*zoom_level())
		"hunt":
			var g: Dictionary = battle._by_squad.get(action[1],{})
			if not g.is_empty() and not g.members.is_empty():
				_following = false
				_pan(VIEW.get_center()-g.members.front().pos*zoom_level())
		"stop","stance":
			attack_aim = false
			super(action)
		"potion","mana": _personal(action[0],battle.hero.pos,-1,_shift)
		"camp":
			var goal: Dictionary = hud.destination(battle)
			if not goal.is_empty():
				_following = false
				_pan(VIEW.get_center()-goal.pos*zoom_level())
				_notify("按 Home 回到主控")
		_: super(action)


func _menu_key(key: Key) -> void:
	if key == KEY_ESCAPE:
		_back()
		return
	var n := int(key)-KEY_1
	match panel:
		"bindings":
			if bindings.bind(key):
				gear.gear_keys = bindings.names(4,6)
				_save_controls()
		"start":
			if key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: _action(["begin"])
			elif key == KEY_F8: _action(["roster"])
			elif key == KEY_TAB: _action(["seal"])
			elif n>=0 and n<Survival.MAX_MEMBERS: _action(["size",n+1])
			elif key>=KEY_F1 and key<KEY_F1+battle.party.size(): _action(["role",int(key)-KEY_F1])
		"result":
			if key in [KEY_ENTER,KEY_KP_ENTER]: _action(["reset"])
		"rest":
			if key in [KEY_ENTER,KEY_KP_ENTER]: _action(["confirm_rest"])
		"rescue":
			if n >= 0 and n < battle.party.size(): _action(["rescue",n])
		"draft":
			if learner >= 0:
				var slots: Array = battle.growth.sockets(chosen)
				if n >= 0 and n < slots.size(): _action(["replace",slots[n]])
			elif n >= 0:
				if chosen >= 0: _action(["learn",n])
				elif n < battle.growth.choices.size(): _action(["card",battle.growth.choices[n]])
		"library":
			if key == KEY_K: _show("")
			elif n >= 0 and n < battle.party.size(): _action(["reader",n])
			elif key in bindings.codes.slice(0,4): _swap(bindings.codes.find(key))


func _keyboard(key: Key) -> void:
	if not panel.is_empty():
		_menu_key(key)
		return
	if battle.blocked(): return
	# Only the battlefield toggles time. Menus and the native shop search
	# have already consumed their keys. Keep a lifted item or aim intact.
	if key in [KEY_SPACE,KEY_P]:
		_last_select = -1
		_map_drag = false
		_action(["tactical_pause"])
		return
	if not held.is_empty() and key not in [KEY_SHIFT,KEY_CTRL]:
		held = {}
		if key==KEY_ESCAPE: return
	if key != _last_select and key not in [KEY_SHIFT,KEY_CTRL]: _last_select = -1
	if key == KEY_ESCAPE:
		if attack_aim: attack_aim = false
		elif aim_slot >= 0: aim_slot = -1
		else: _show("help")
	elif key == KEY_A:
		if _ctrl: _action(["team"])
		else:
			aim_slot = -1
			box_start = Vector2.INF
			attack_aim = true
	elif key in bindings.codes: _prime(bindings.codes.find(key))
	elif key >= KEY_F1 and key <= KEY_F6:
		var i := int(key)-KEY_F1
		if i < battle.party.size() and battle.party[i].hp > 0:
			if _shift:
				_last_select = -1
				_choose([i],true)
			else: _hot_select(key,[i])
	elif key >= KEY_0 and key <= KEY_9: _group_key(key)
	else:
		match key:
			KEY_F: _open_gear("chest")
			KEY_B: _open_gear("bag")
			KEY_G: _open_gear("forge")
			KEY_K: _action(["library"])
			KEY_L: _action(["travel"])
			KEY_J: _action(["fire"])
			KEY_D: _action(["potion"])
			KEY_T: _action(["mana"])
			KEY_HOME: _focus()
			KEY_TAB,KEY_H,KEY_S: super(key)


func _grab(slot: int, right: bool, append: bool) -> void:
	if not _hero_selected() or battle.blocked(): return
	var piece: Dictionary = battle.loadout._worn[slot]
	if piece.is_empty():
		_notify("装备格空缺    ·    B 打开共享背包")
		return
	aim_slot = -1
	attack_aim = false
	box_start = Vector2.INF
	held = {"owner":battle.hero.party_index,"slot":slot,"uid":piece.uid,"item":piece.item,
		"click":right,"active":right,"origin":cursor,"append":append}
	toast = ""


func _still_held() -> bool:
	var h: Dictionary = battle.hero
	if h.hp<=0 or h.party_index!=held.owner: return false
	var piece: Dictionary = h.build._worn[held.slot]
	return piece.get("uid",-1)==held.uid and piece.item==held.item


func _unit_under_cursor(point: Vector2) -> int:
	var z := zoom_level()
	var best := 36.0 / z
	var index := -1
	for h in battle.command_units():
		var d: float = point.distance_to(h.pos - Vector2(0, 22.0 / z))
		if d<best:
			index = h.party_index
			best = d
	return index


func placement() -> Dictionary:
	# The preview and click share one hit test, including disabled targets.
	if held.is_empty() or not held.active: return {}
	var slot: int = hud.drop_slot(cursor)
	if slot>=0: return {"slot":slot}
	var hit: Array = hud.action_at(cursor)
	var point := screen_to_world(cursor)
	var target := -1
	if not hit.is_empty():
		if hit[0]!="select": return {}
		target = hit[1]
	elif VIEW.has_point(cursor) and not Hud.MAP.has_point(cursor):
		target = _unit_under_cursor(point)
		if target<0 and battle.pick(point)>=0: return {"error":"不能交给敌人"}
	else: return {}
	var action := ("give_" if target>=0 else "drop_")+str(held.slot)
	if target>=0: point = battle.unit_at(target).pos
	var reason: String = battle.loot.transfer_error(battle,battle.hero,action,point,target,held.uid)
	return {"action":action,"point":point,"target":target,"error":reason}


func _release(append: bool) -> void:
	var dest := placement()
	var source := held
	held = {}
	if dest.is_empty(): return
	if dest.has("slot"):
		if source.slot==dest.slot: return
		if tactical_pause or append:
			_personal("swap_%d" % source.slot,battle.hero.pos,dest.slot,append)
		else:
			battle.swap_gear(battle.hero,source.slot,dest.slot)
		return
	if not dest.error.is_empty():
		_item_notice(dest.error)
		return
	_personal(dest.action,dest.point,dest.target,append)


func _held_input(event: InputEventMouse) -> void:
	if not _still_held():
		held = {}
		return
	if cursor.distance_to(held.origin)>=6: held.active = true
	if not event is InputEventMouseButton: return
	if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		held = {}
		return
	if event.button_index!=MOUSE_BUTTON_LEFT or event.pressed!=held.click: return
	var append: bool = _shift or event.shift_pressed or held.append
	if held.active:
		_release(append)
	else:
		# Wait for button-up so a left drag never casts or spends a charge.
		var slot: int = held.slot
		held = {}
		if hud.action_at(cursor)!=["prime",slot+4]: return
		var before := _shift
		_shift = append
		_prime(slot+4)
		_shift = before


func _input(event: InputEvent) -> void:
	if battle == null: return
	if gear.visible:
		gear.handle_input(event)
		return
	if event is InputEventMouse:
		_pointer_in_window = true
		cursor = event.position
		if not panel.is_empty():
			if event is InputEventMouseButton and event.pressed:
				if event.button_index == MOUSE_BUTTON_LEFT: _action(hud.action_at(cursor))
				elif event.button_index == MOUSE_BUTTON_RIGHT: _back()
			return
		if not held.is_empty():
			_held_input(event)
			return
		if _map_drag:
			if event is InputEventMouseMotion:
				var frame := hud.map_frame(hud.map_region(battle))
				if frame != Hud.MAP and not frame.has_point(cursor): return
				_pan(VIEW.get_center()-hud.map_target(battle,cursor)*zoom_level())
				return
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
				_map_drag = false
				if not event.pressed: return
		if event is InputEventMouseButton and event.pressed:
			if battle.rogue and VIEW.has_point(cursor) and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				var world_anchor := screen_to_world(cursor)
				var delta_z := 0.14 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.14
				rogue_zoom = clampf(rogue_zoom + delta_z, 1.0, 2.0)
				_pan(cursor - world_anchor * zoom_level())
				return
			_last_select = -1
			var left: bool = event.button_index == MOUSE_BUTTON_LEFT
			var right: bool = event.button_index == MOUSE_BUTTON_RIGHT
			if right and (attack_aim or aim_slot>=0):
				aim_slot = -1
				attack_aim = false
				return
			# Top-strip buttons overlap the world. Consume their clicks before
			# translating the same point into a spell or movement order.
			var action: Array = hud.action_at(cursor)
			if not action.is_empty():
				if left and action[0]=="select" and _friendly_aim():
					_aim_at_member(action[1],_shift or event.shift_pressed)
					return
				if (right or left) and action[0]=="prime" and action[1]>=4:
					_grab(action[1]-4,right,_shift or event.shift_pressed)
					return
				if left and event.double_click and action[0]=="select" and battle.unit_at(action[1]).get("hp",0)>0:
					_choose([action[1]])
					_focus()
					_following = false
					return
				if left: super(event)
				return
			if _dragging: return
			var on_map := Hud.MAP.has_point(cursor)
			if on_map and not hud.map_frame(hud.map_region(battle)).has_point(cursor): return
			if right and box_start==Vector2.INF and not battle.blocked():
				var source := _pointed_loot()
				if not source.is_empty():
					_personal("pickup",source.pos,source.id,_shift or event.shift_pressed)
					return
			if left and not attack_aim and aim_slot<0 and VIEW.has_point(cursor) and (_ctrl or event.ctrl_pressed or event.double_click):
				if _select_kind(cursor,_shift or event.shift_pressed): return
			if left and attack_aim and (VIEW.has_point(cursor) or on_map):
				var point: Vector2 = hud.map_target(battle,cursor) if on_map else screen_to_world(cursor)
				var target: int = -1 if on_map else battle.pick(point)
				attack_aim = false
				_issue("attack_move" if target<0 else "attack",point,target,_shift or event.shift_pressed)
				return
			if left and on_map:
				_map_drag = true
				_following = false
				_pan(VIEW.get_center() - hud.map_target(battle, cursor) * zoom_level())
				return
			if event.button_index == MOUSE_BUTTON_MIDDLE and VIEW.has_point(cursor):
				_following = false
			if left and aim_slot >= 0 and VIEW.has_point(cursor):
				var point := screen_to_world(cursor)
				var target := spell_target(point)
				var a = battle.current()
				var reason: String = a.aim_error(aim_slot,point,target) if aim_slot < 4 else a.item_aim_error(a.loadout.gear[aim_slot-4],point,target)
				if not reason.is_empty():
					_notify(reason)
					return
				if _friendly_aim() and target<=0: point = battle.members[target].pos
				var name_key := "skill_%d" % aim_slot if aim_slot < 4 else "item_%d" % (aim_slot-4)
				_personal(name_key,point,target,_shift or event.shift_pressed)
				return
			if right and not on_map and VIEW.has_point(cursor) and box_start == Vector2.INF and not battle.blocked() and zoom_level() != 1.0:
				var point := screen_to_world(cursor)
				var target: int = battle.pick(point)
				_issue("move" if target == -1 else "attack", point, target, _shift or event.shift_pressed)
				return
	super(event)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT: _pointer_in_window = false
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and battle != null:
		if gear.visible: gear.cancel_pointer()
		held = {}
		_dragging = false
		_map_drag = false
		_pointer_in_window = false
		_shift = false
		_ctrl = false
		attack_aim = false
		aim_slot = -1
		box_start = Vector2.INF
		if panel.is_empty() and not gear.visible and not battle.blocked() and not tactical_pause:
			aim_slot = -1
			_action(["tactical_pause"], true)
