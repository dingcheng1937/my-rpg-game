extends Node2D
## A self-contained match. UI and input use the same fixed battlefield coordinates.
const Battle = preload("res://scenes/frontline/battle.gd")
const Opening = preload("res://scenes/frontline/first_wave.gd")
const Checks = preload("res://scenes/frontline/opening_checks.gd")
const Data = preload("res://scenes/wave_trial/wave_data.gd")
const Arena = preload("res://scenes/frontline/arena.gd")
const Actors = preload("res://scenes/frontline/actors.gd")
const Effects = preload("res://scenes/frontline/effects.gd")
const Hud = preload("res://scenes/frontline/hud.gd")
const SOUNDS := {
	"start":preload("res://Audio/Sounds/Menu/Accept3.wav"),
	"coin":preload("res://Audio/Sounds/Bonus/Coin.wav"),
	"bonus":preload("res://Audio/Sounds/Bonus/PowerUp1.wav"),
	"win":preload("res://Audio/Sounds/Magic & Skill/Heal.wav"),
	"loss":preload("res://Audio/Sounds/Menu/Cancel.wav"),
	"hit":preload("res://Audio/Sounds/Hit & Impact/Hit1.wav"),
	"bow":preload("res://Audio/Sounds/Whoosh & Slash/Launch.wav"),
}
const HEROES := ["ninja_mage","wind_hunter"]
const SKILL_KEYS := [KEY_Q,KEY_W,KEY_E,KEY_R]
const CLASSIC_KEYS := {
	"ninja_mage":[KEY_D,KEY_T,KEY_F,KEY_G],
	"wind_hunter":[KEY_Z,KEY_X,KEY_C,KEY_R],
}
const STEP := 1.0 / 60.0
const FIELD := Rect2(0,62,1280,504)
@export var opening := false
var preset := 1
var comparisons := []
var panel_index := 0
var sim
var arena := Arena.new()
var actors := Actors.new()
var fx := Effects.new()
var hud := Hud.new()
var hints := Node2D.new()
var voices: Array[AudioStreamPlayer] = []
var accumulator := 0.0
var muted := false
var quick := false
var classic := false
var overlay := ""
var _before_checks := ""
var cursor := Vector2.ZERO
var aiming := -1
var toast := ""
var toast_left := 0.0
var hover := {}
var time_fx := 0.0

func _ready() -> void:
	get_window().title = "烬林前线  ·  英雄对线"
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	if get_tree().current_scene == self:
		get_tree().auto_accept_quit = false
		get_window().close_requested.connect(_close,CONNECT_ONE_SHOT)
	var music := get_node_or_null("/root/SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	add_child(arena)
	add_child(hints)
	hints.draw.connect(_hints)
	add_child(actors)
	add_child(fx)
	add_child(hud)
	for i in 10:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)
	_reset(HEROES[1] if opening else HEROES[0])

func _close() -> void:
	# Allow the audio mixer to release outstanding playback before destroying the scene.
	set_process(false)
	set_process_input(false)
	muted = true
	for voice in voices: voice.stop()
	var end := Time.get_ticks_msec() + 100
	while Time.get_ticks_msec() < end: await get_tree().process_frame
	get_tree().quit()

func _reset(id: String) -> void:
	for voice in voices: voice.stop()
	sim = Opening.new(id,preset) if opening else Battle.new(id)
	arena.set_opening(opening)
	get_window().title = "烬林前线  ·  首波对线" if opening else "烬林前线  ·  英雄对线"
	sim.cue.connect(fx.cue)
	sim.audio.connect(_play)
	sim.message.connect(notify)
	actors.sync([], -1, -1, 0.0)
	fx.clear_all()
	hud.reset_panels()
	overlay = ""
	_before_checks = ""
	aiming = -1
	accumulator = 0
	time_fx = 0
	toast = ""
	comparisons.clear()
	panel_index = 0
	toast_left = 0
	_refresh(0.0)

func _play(kind: String) -> void:
	if muted: return
	var sound: AudioStream = SOUNDS.get(kind)
	if kind.begins_with("skill/"):
		sound = Data.SKILLS[kind.trim_prefix("skill/")].sfx
	if not sound: return
	for v in voices:
		if v.playing: continue
		v.stream = sound
		v.volume_db = -24 if kind in ["hit","bow"] else -14
		v.play()
		break

func notify(line: String) -> void:
	toast = line
	toast_left = 1.85

func _process(delta: float) -> void:
	cursor = get_global_mouse_position()
	delta = minf(0.15,delta)
	time_fx += delta
	toast_left = maxf(0, toast_left - delta)
	var active := overlay not in ["pause","checks"]
	if active and sim.phase == "fight":
		accumulator += delta
		while accumulator + 0.00000001 >= STEP:
			sim.step(STEP)
			accumulator -= STEP
			if sim.phase != "fight": break
		if sim.hero.hp <= 0 or sim.phase != "fight":
			aiming = -1
		if sim.phase != "fight" and overlay == "shop": _toggle("shop")
	_refresh(delta if active else 0.0)

func _refresh(dt: float) -> void:
	hover = sim.pick(cursor,aiming == 4) if FIELD.has_point(cursor) and overlay.is_empty() else {}
	arena.track_delivery(sim.hero)
	actors.sync(sim.units, sim.attack_target, hover.get("id",-1), dt)
	fx.bolts = sim.bolts.filter(func(bolt): return sim.visible_at(0,bolt.pos))
	fx.sync_opening(sim)
	fx.set_process(overlay not in ["pause","checks"])
	hints.queue_redraw()
	hud.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and sim != null:
		if sim.phase == "fight" and overlay not in ["pause","checks"]: _toggle("pause")

func _toggle(panel: String) -> void:
	if panel == "checks":
		if overlay == panel:
			overlay = _before_checks
			_before_checks = ""
		else:
			_before_checks = overlay
			overlay = panel
	else:
		overlay = "" if overlay == panel else panel
	hud.search.visible = overlay == "shop"
	aiming = -1
	toast_left = 0
	hud.buttons.clear()
	hud.queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_key(event.keycode,event.ctrl_pressed)
	elif event is InputEventMouseButton and event.pressed:
		cursor = event.position
		_pointer(event.button_index)

func casting_keys(id: String) -> Array:
	return CLASSIC_KEYS[id] if classic else SKILL_KEYS

func casting_labels(id: String) -> PackedStringArray:
	var labels := PackedStringArray()
	for code in casting_keys(id): labels.append(OS.get_keycode_string(code))
	return labels

func _key(code: Key, ctrl := false) -> void:
	if opening and code in [KEY_F9,KEY_F10,KEY_K] and not ctrl:
		_action({KEY_F9:"retry", KEY_F10:"swap", KEY_K:"checks"}[code])
		return
	if code == KEY_F4 and (sim.phase == "ready" or overlay == "pause"):
		_action("mode")
		return
	if overlay == "shop":
		if ctrl and code == KEY_F:
			hud.search.grab_focus()
			hud.search.select_all()
			return
		if hud.search.has_focus() and code != KEY_ESCAPE:
			if code in [KEY_ENTER,KEY_KP_ENTER]: hud.search.release_focus()
			return
		if code in [KEY_LEFT,KEY_RIGHT,KEY_PAGEUP,KEY_PAGEDOWN]:
			hud.shop_panel.turn(1 if code in [KEY_RIGHT,KEY_PAGEDOWN] else -1)
			return
		if code == KEY_BACKSPACE:
			hud.shop_panel.back()
			return
		if code == KEY_SPACE:
			_toggle("pause")
			return
		if code == KEY_V and sim.phase=="fight" and sim.hero.hp <= 0:
			_toggle("shop")
			_action("buyback")
			return
	match code:
		KEY_M: _action("mute")
		KEY_F11: _action("screen")
		KEY_F2, KEY_F3:
			if overlay != "shop" and sim.phase in ["ready","fight"]:
				_action("layout" if code == KEY_F2 else "quick")
		KEY_ESCAPE, KEY_F1, KEY_SPACE:
			if overlay != "": _toggle(overlay)
			elif aiming >= 0: aiming = -1
			elif code == KEY_SPACE and sim.phase == "ready": _action("start")
			elif sim.phase in ["defeat","victory"]: _action("new")
			else: _toggle("pause")
		KEY_P:
			if overlay != "pause": _action("shop")
		_:
			if overlay == "shop" and code >= KEY_1 and code <= KEY_6:
				var item: int = hud.shop_panel.quick_item(code - KEY_1)
				if item >= 0: _action("buy",item)
				return
			if overlay != "": return
			# Training always addresses four groups, even with the three facing spells.
			if ctrl:
				if code in SKILL_KEYS: _action("learn",SKILL_KEYS.find(code))
				return
			if code == KEY_C and not classic:
				_action("quick")
				return
			if sim.phase == "ready":
				if opening and code >= KEY_1 and code <= KEY_3:
					_action("preset",Opening.PRESETS[code - KEY_1])
				if code == KEY_LEFT or code == KEY_RIGHT:
					_action("hero",1-HEROES.find(sim.hero_id))
				return
			if sim.phase != "fight": return
			if code == KEY_V and sim.hero.hp <= 0: _action("buyback")
			if sim.hero.hp <= 0: return
			if code >= KEY_1 and code <= KEY_6:
				_action("use_item",code-KEY_1)
				return
			match code:
				KEY_A: aiming = 4
				KEY_S,KEY_H:
					aiming = -1
					sim.stop()
				KEY_B: _action("recall")
				_:
					var slot := casting_keys(sim.hero_id).find(code)
					if slot >= 0: _skill(slot,quick and FIELD.has_point(cursor))

func _pointer(button: int) -> void:
	if overlay == "shop":
		if hud.search.get_rect().has_point(cursor): return
		if button in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			hud.shop_panel.turn(1 if button==MOUSE_BUTTON_WHEEL_DOWN else -1)
			return
		hud.search.release_focus()
		if button == MOUSE_BUTTON_RIGHT:
			var target := hud.action_at(cursor)
			if not target.is_empty() and target[0] in ["inspect_item","buy","buy_selected"]:
				_action("buy_selected" if target[0]=="buy_selected" else "buy",target[1])
			else: _toggle("shop")
			return
	if button == MOUSE_BUTTON_RIGHT:
		if overlay != "": _toggle(overlay)
		elif aiming >= 0: aiming = -1
		elif sim.phase == "fight" and sim.hero.hp > 0 and FIELD.has_point(cursor):
			sim.issue(cursor)
		return
	if button != MOUSE_BUTTON_LEFT: return
	var action := hud.action_at(cursor)
	if not action.is_empty():
		_action(action[0],action[1])
		return
	if overlay != "" or sim.phase != "fight" or not FIELD.has_point(cursor) or sim.hero.hp <= 0: return
	if aiming == 4: sim.issue(cursor,true)
	elif aiming >= 0: sim.cast(aiming,cursor)
	else: sim.issue(cursor)
	aiming = -1

func _skill(i: int, instant: bool) -> void:
	if sim.phase != "fight" or sim.hero.hp <= 0: return
	var s: Dictionary = sim.skill(i)
	if sim.rank(sim.hero,i) == 0:
		var group := 0 if s.target == "facing" else i
		aiming = -1
		notify("尚未学习 · 点击下方加点按钮，或按 Ctrl + "+OS.get_keycode_string(SKILL_KEYS[group]))
		return
	if s.target == "passive":
		aiming = -1
		notify(s.name+"是被动技能，自动生效")
		return
	var error: String = sim.cast_error(sim.hero,i)
	if not error.is_empty():
		aiming = -1
		notify(error)
		return
	toast_left = 0
	if instant or s.target in ["self","facing"]:
		aiming = -1
		sim.cast(i,cursor)
	else:
		aiming = -1 if aiming == i else i

func _action(action: String, i := -1) -> void:
	match action:
		"mode":
			if sim.phase == "ready" or overlay == "pause":
				opening = not opening
				_reset(sim.hero_id)
		"preset":
			if opening and sim.phase == "ready" and i in Opening.PRESETS and preset != i:
				preset = i
				_reset(sim.hero_id)
		"swap", "retry":
			if not opening: return
			var resume: bool = sim.phase != "ready"
			_reset(HEROES[1-HEROES.find(sim.hero_id)] if action == "swap" else sim.hero_id)
			if resume: sim.start()
		"checks":
			if not opening: return
			if overlay != "checks":
				panel_index = 0
				comparisons = Checks.run()
			_toggle("checks")
		"compare":
			if overlay == "checks" and i != panel_index:
				panel_index = i
				comparisons = Checks.run() if i == 0 else Checks.lane()
		"hero":
			if sim.phase == "ready" and sim.hero_id != HEROES[i]:
				_reset(HEROES[i])
				_play("start")
		"start":
			if sim.phase == "ready":
				hud.buttons.clear()
				toast_left = 0
				sim.start()
		"new": _reset(sim.hero_id)
		"pause": _toggle("pause")
		"shop":
			if opening: notify("首波对线  ·  双方固定裸装，按 K 查看技能对照")
			elif sim.phase in ["ready","fight"]: _toggle("shop")
		"buy":
			if overlay == "shop": sim.buy(i)
		"buy_selected":
			if overlay == "shop" and i == hud.shop_panel.selected: sim.buy(i,hud.shop_panel.branch)
		"category":
			toast_left = 0
			hud.search.text = ""
			hud.shop_panel.browse(i)
		"shop_page": hud.shop_panel.turn(i)
		"recipe_back": hud.shop_panel.back()
		"recipe_variant": hud.shop_panel.branch = i
		"recipe_links":
			hud.shop_panel.show_upgrades = i==1
			hud.shop_panel.link_page = 0
		"upgrade_page": hud.shop_panel.link_page = i
		"use_item":
			if overlay == "" and sim.phase == "fight" and sim.hero.hp > 0: sim.use_item(i)
		"buyback":
			if overlay == "" and sim.phase == "fight" and sim.hero.hp <= 0: sim.buyback()
		"sell":
			if overlay == "shop" and hud.shop_panel.sale_items == sim.inventory: sim.sell(i)
		"inspect_item","inspect_stash":
			if overlay == "shop": hud.shop_panel.inspect(i)
		"inspect_slot":
			if overlay == "shop": hud.shop_panel.inspect_slot(i,sim.inventory)
		"learn":
			if overlay == "" and sim.phase in ["ready","fight"]: sim.learn(i)
		"skill": _skill(i,false)
		"recall":
			aiming = -1
			if sim.phase == "fight" and sim.hero.hp > 0: sim.recall()
		"mute":
			muted = not muted
			if muted:
				for voice in voices: voice.stop()
			else: _play("start")
		"quick":
			aiming = -1
			quick = not quick
			notify("快捷施法已开启" if quick else "手动瞄准，左键确认")
		"layout":
			aiming = -1
			classic = not classic
			var keys := " / ".join(casting_labels(sim.hero_id))
			notify(("传统键位    " if classic else "通用键位    ")+keys+"    ·    Ctrl + QWER 加点")
		"screen":
			get_window().mode = Window.MODE_FULLSCREEN if get_window().mode == Window.MODE_WINDOWED else Window.MODE_WINDOWED

func _ring(p: Vector2, r: float, color: Color, alpha := 0.07) -> void:
	hints.draw_circle(p,r,Color(color,alpha))
	hints.draw_circle(p,r,Color(color,0.84),false,2.0,true)

func _wave_hint(origin: Vector2, target: Vector2, tint: Color) -> void:
	var reach: float = sim.reach(0)
	var dir := origin.direction_to(target)
	if dir.is_zero_approx(): dir = sim.hero.dir
	var start := origin + dir*maxf(0.0,origin.distance_to(target)-reach)
	var end := start+dir*reach
	var side := Vector2(-dir.y,dir.x)
	var a: Vector2 = side*sim.skill(0).radius
	var z := side*Battle.Skills.WAVE_END
	hints.draw_colored_polygon(PackedVector2Array([start+a,end+z,end-z,start-a]),Color(tint,0.15))
	hints.draw_line(start+a,end+z,tint,1.5)
	hints.draw_line(start-a,end-z,tint,1.5)
	hints.draw_dashed_line(start,end,tint,2,8)
	if start != origin: hints.draw_dashed_line(origin,start,Color("ffce72"),2,6)
	_ring(end,Battle.Skills.WAVE_END,tint)

func _hints() -> void:
	if sim == null or overlay != "" or sim.phase != "fight": return
	var h: Dictionary = sim.hero
	if h.hp <= 0: return
	var origin: Vector2 = sim.center(h)
	var mint := Color("65ffdf")
	var danger := Color("ff8759")
	var show := Input.is_key_pressed(KEY_TAB)
	if sim.recall_left > 0:
		_ring(h.pos,31+sin(time_fx*8)*3,mint,0.18)
		_ring(h.pos,30*minf(1,sim.recall_left/Battle.RECALL_TIME),Color("bcfffd"))
	if show or aiming == 4:
		_ring(h.pos,h.range,mint)
	if sim.rival.hp > 0 and sim.visible_to(0,sim.rival) and (show or hover.get("id",-1) == sim.rival.id):
		_ring(sim.rival.pos,sim.rival.range,danger,0.035)
	for tower in sim.towers:
		if tower.hp <= 0: continue
		var radius: float = tower.range
		if show or hover.get("id",-1) == tower.id or (tower.team == 1 and h.pos.distance_to(tower.pos) < radius+20):
			_ring(tower.pos,radius,danger if tower.team==1 else mint)
	if show:
		if opening:
			_ring(Opening.CAMP,Opening.OPEN.guard_distance*Battle.Skills.SCALE,Color("ffdb72"),0.02)
			_ring(h.pos,Battle.Rules.XP_RANGE*Battle.Skills.SCALE,Color("bfa2f9"),0.01)
		else:
			for point in Battle.CAMP_POS: _ring(point,Battle.CAMP_RANGE,Color("ffdb72"),0.02)
		_ring(sim.cores[0].pos,Battle.FIELD.base_range_px,mint)
	# The ranger's bursts depend on facing, never the mouse position.
	if sim.skill(0).target == "facing" and aiming < 0:
		var over: Array = hud.action_at(cursor)
		if h.cast_slot == 3 or over == ["skill",3]:
			# Keep the debuff radius and the number of preview rays in sync with combat.
			_ring(origin,Battle.Skills.NOVA_DEBUFF,mint)
			var count: int = sim.blade_count(h.souls)
			for i in count:
				var dir := Vector2.from_angle(sim.blade_angle(i,count))
				var end := origin+dir*Battle.Skills.NOVA_REACH
				hints.draw_dashed_line(origin+dir*18,end,Color("ffdb72ac"),1.5,7)
				hints.draw_circle(end,3,Color("ffdb72"))
		if h.ranks[2] > 0 and (show or over == ["learn",2]):
			_ring(h.pos,Battle.Skills.AURA_RANGE,Color("bd93ef"),0.035)
		for slot in 3:
			if show or h.cast_slot == slot or over == ["skill",slot]:
				var p: Vector2 = origin + h.dir * sim.reach(slot)
				var tint := mint if sim.cooldowns[slot] <= 0 else Color("b3c2c6")
				hints.draw_dashed_line(origin,p,tint,2,8)
				_ring(p,sim.skill(slot).radius,tint)
				hints.draw_circle(p,3,tint)
	if h.cast_slot >= 0:
		var casting: Dictionary = sim.skill(h.cast_slot)
		if casting.target == "direction": _wave_hint(origin,h.cast_pos,mint)
		if casting.target in ["ground","enemy"]:
			var aim: Vector2 = h.cast_pos
			_ring(aim,casting.radius if casting.target == "ground" else 21,mint)
			if h.cast_left < 0: hints.draw_dashed_line(origin,aim,mint,2,8)
	if aiming < 0 or not FIELD.has_point(cursor): return
	if aiming == 4:
		var deny: bool = not hover.is_empty() and sim.can_deny(h,hover)
		_ring(cursor,18,mint if deny else danger)
		return
	var target: String = sim.skill(aiming).target
	var reach: float = sim.reach(aiming)
	if target == "direction":
		_wave_hint(origin,cursor,mint)
	else:
		_ring(origin,reach,mint)
		if target == "ground":
			_ring(cursor,sim.skill(aiming).radius,mint)
			if origin.distance_to(cursor) > reach:
				hints.draw_dashed_line(origin,origin.move_toward(cursor,origin.distance_to(cursor)-reach),mint,2,8)
		else:
			var valid: bool = not hover.is_empty() and not hover.building and hover.kind != "siege"
			if hover.get("immune",0.0)>0 and not h.scepter: valid = false
			_ring(cursor,21,mint if valid else danger)
