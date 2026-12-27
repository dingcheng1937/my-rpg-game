extends Node2D

const Battle = preload("res://scenes/wave_trial/battle.gd")
const Data = preload("res://scenes/wave_trial/wave_data.gd")
const Arena = preload("res://scenes/wave_trial/arena.gd")
const Actors = preload("res://scenes/wave_trial/actors.gd")
const Effects = preload("res://scenes/wave_trial/effects.gd")
const Hud = preload("res://scenes/wave_trial/hud.gd")
const SOUNDS := {
	"start":preload("res://Audio/Sounds/Menu/Accept3.wav"),
	"coin":preload("res://Audio/Sounds/Bonus/Coin.wav"),
	"bonus":preload("res://Audio/Sounds/Bonus/PowerUp1.wav"),
	"win":preload("res://Audio/Sounds/Magic & Skill/Heal.wav"),
	"loss":preload("res://Audio/Sounds/Menu/Cancel.wav"),
	"hit":preload("res://Audio/Sounds/Hit & Impact/Hit1.wav"),
	"bow":preload("res://Audio/Sounds/Whoosh & Slash/Launch.wav"),
	"warn":preload("res://Audio/Sounds/Menu/Cancel2.wav"),
	"slam":preload("res://Audio/Sounds/Whoosh & Slash/Slash.wav"),
}
const STEP := 1.0/60
var sim := Battle.new()
var difficulty := 1
var hero_ids := Data.HEROES.keys()
var dummy_ids := Data.ENEMIES.keys()
var lab_dummy: String = Data.RULES.lab_dummy
var shop_page := 0
var trial_shop
var trial_bare := false
var records := {}
var saved_run
var lab_equipped := false
var saved_pause := false
var actors := Actors.new()
var fx := Effects.new()
var hints := Node2D.new()
var hud := Hud.new()
var voices: Array[AudioStreamPlayer] = []
var muted := false
var quick := false
var paused := false
var cursor := Vector2.ZERO
var aiming := -1 # 4 = attack move
var selected := -1
var hover := -1
var toast := ""
var toast_left := 0.0
var accumulator := 0.0

func _ready() -> void:
	get_window().title = "烬林试炼   /   英雄试炼"
	hero_ids.erase(Data.RULES.default_hero)
	hero_ids.push_front(Data.RULES.default_hero)
	# Put training-only enemies immediately after the default dummy.
	dummy_ids.erase(lab_dummy)
	var in_waves := {}
	for wave in Data.WAVES:
		for id in wave.enemies: in_waves[id] = true
	dummy_ids.sort_custom(func(a, b): return int(in_waves.has(a)) < int(in_waves.has(b)) if in_waves.has(a) != in_waves.has(b) else a < b)
	dummy_ids.push_front(lab_dummy)
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	if get_tree().current_scene==self:
		get_tree().auto_accept_quit = false
		get_window().close_requested.connect(_close,CONNECT_ONE_SHOT)
	var music := get_node_or_null("/root/SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	add_child(Arena.new())
	add_child(hints)
	hints.draw.connect(_draw_hints)
	add_child(actors)
	add_child(fx)
	add_child(hud)
	for i in 8:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)
	_bind_run(sim)

func _close() -> void:
	# Give the audio mixer time to release short sounds still playing on exit.
	set_process(false)
	set_process_input(false)
	muted = true
	for v in voices: v.stop()
	var end := Time.get_ticks_msec()+90
	while Time.get_ticks_msec()<end: await get_tree().process_frame
	get_tree().quit()

func _bind_run(b) -> void:
	sim = b
	if not sim.cue.is_connected(fx.burst):
		sim.cue.connect(fx.burst)
		sim.audio.connect(play)
		sim.message.connect(notify)
	fx.reset()
	aiming = -1
	selected = -1
	paused = false
	toast_left = 0
	accumulator = 0
	actors.sync([], -1,-1,0)
	_refresh(0.0)

func _select_hero(index: int) -> void:
	if paused or sim.phase != "ready": return
	var id: String = hero_ids[posmod(index, hero_ids.size())]
	if id == sim.hero_id: return
	var fresh := Battle.new(false, sim.rng.seed, difficulty, id)
	fresh.hero.pos = sim.hero.pos
	fresh.hero.dir = sim.hero.dir
	_bind_run(fresh)
	play("start")

func _practice(resist: float) -> void:
	var trial := Battle.new(true, 0, difficulty, saved_run.hero_id, lab_dummy)
	trial.test_resist = resist
	if lab_equipped: trial.equip_for_practice(saved_run)
	_bind_run(trial)

func _trial(bare: bool) -> void:
	if paused or sim.phase!="break" or trial_shop!=null: return
	if sim.chosen<0 or sim.points>0:
		notify("先选择强化并升级技能，再试打下一波")
		return
	if not bare and sim.inventory.is_empty():
		notify("请先购买装备")
		return
	trial_shop = sim
	trial_bare = bare
	var trial := Battle.new(false, 0, difficulty, sim.hero_id)
	trial.preview_wave(trial_shop,bare)
	_bind_run(trial)
	play("start")

func _return_to_shop(finished: bool) -> void:
	if trial_shop==null or sim.phase=="lab": return
	if finished:
		records[trial_bare] = {
			"cleared": sim.phase!="defeat", "time":sim.wave_time,
			"hp":sim.end_hp, "kills":sim.wave_kills,
			"gear": sim.inventory.duplicate()
		}
	_bind_run(trial_shop)
	trial_shop = null

func notify(line: String) -> void:
	toast = line
	toast_left = 1.8

func play(kind: String) -> void:
	if muted: return
	var sound: AudioStream = SOUNDS.get(kind)
	if kind.begins_with("skill/"):
		sound = Data.SKILLS[kind.trim_prefix("skill/")].sfx
	if not sound: return
	for v in voices:
		if v.playing: continue
		v.stream = sound
		v.volume_db = -21 if kind in ["hit","bow"] else -13
		v.pitch_scale = 0.73 if kind in ["warn","loss"] else 1.0
		v.play()
		return

func _process(delta: float) -> void:
	cursor = get_global_mouse_position()
	delta = minf(delta,0.15)
	toast_left = maxf(0,toast_left-delta)
	if not paused:
		accumulator += delta
		while accumulator >= STEP:
			sim.step(STEP)
			accumulator -= STEP
			if trial_shop!=null and sim.phase in ["break","defeat","victory"]:
				_return_to_shop(true)
				break
		if sim.phase not in ["ready","fight","lab"]: aiming = -1
	_refresh(0.0 if paused else delta)

func _refresh(dt: float) -> void:
	hover = sim.pick(cursor).get("id",-1) if cursor.y<582 and not paused else -1
	var target: int = sim.order_id if sim.order_id>0 else sim.attack_target
	if selected>0 and sim.enemy(selected).is_empty(): selected = -1
	actors.sync(sim.units, target if target>0 else selected, hover, dt)
	fx.bolts = sim.bolts
	fx.spells = sim.effects
	fx.set_process(not paused)
	hud.queue_redraw()
	hints.queue_redraw()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and sim.phase=="fight":
		paused = true
		aiming = -1

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if aiming>=0: aiming = -1
				else: _act("pause")
			KEY_F1: _act("pause")
			KEY_F2: _act("lab")
			KEY_F3: _act("return_shop")
			KEY_D: _act("difficulty")
			KEY_LEFT: _act("hero_prev")
			KEY_RIGHT: _act("hero_next")
			KEY_N: _act("dummy")
			KEY_X: _act("wound")
			KEY_F11: _act("screen")
			KEY_M: _act("audio")
			KEY_C: _act("quick")
			KEY_SPACE, KEY_ENTER: _act("go")
			KEY_T: _act("reset")
			KEY_B: _act("build")
			KEY_S, KEY_H:
				if not paused and sim.phase in ["fight","ready","lab"]:
					aiming = -1
					sim.stop("hold" if event.keycode==KEY_H else "idle")
					notify("原地警戒" if event.keycode==KEY_H else "停止行动")
			KEY_Q,KEY_W,KEY_E,KEY_R,KEY_A:
				if paused: return
				var i := [KEY_Q,KEY_W,KEY_E,KEY_R,KEY_A].find(event.keycode)
				if sim.phase=="break":
					if i!=4: sim.upgrade(i)
				elif quick and i<4 and cursor.y<582 and sim.phase in ["lab","fight"]:
					aiming = -1
					sim.cast(i,cursor)
				else: _aim(i)
	elif event is InputEventMouseButton and event.pressed:
		cursor = event.position
		if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return
		var right: bool = event.button_index==MOUSE_BUTTON_RIGHT
		if right and aiming>=0:
			aiming = -1
			return
		var hit: Array = hud.action_at(cursor)
		if not hit.is_empty():
			if right and hit[0]=="item": sim.sell(hit[1])
			elif not right: _act(hit[0],hit[1])
			return
		if paused or cursor.y>=582 or sim.phase not in ["fight","ready","lab"]: return
		if sim.phase=="lab" and cursor.x<318: return
		if right:
			selected = -1
			sim.issue(cursor)
		elif aiming>=0:
			if aiming==4: sim.issue(cursor,true)
			else: sim.cast(aiming,cursor)
			aiming = -1
		else:
			selected = sim.pick(cursor).get("id",-1)

func _aim(i: int) -> void:
	if sim.phase=="ready" and i!=4:
		notify("空格开始战斗  ·  F2 进入练习场")
		return
	if sim.phase not in ["fight","lab","ready"]: return
	if i < 4 and (sim.skill(i).target in ["passive", "self"] or sim.cooldowns[i] > 0 or sim.hero.mp < sim.cost(i)):
		aiming = -1
		sim.cast(i,cursor)
		return
	aiming = i
	toast_left = 0

func _act(action: String, i := -1) -> void:
	match action:
		"pause":
			paused = not paused
			aiming = -1
		"audio":
			muted = not muted
			if muted:
				for v in voices: v.stop()
			else: play("start")
		"screen":
			var window := get_window()
			window.mode = Window.MODE_WINDOWED if window.mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN] else Window.MODE_FULLSCREEN
		"quick":
			quick = not quick
			aiming = -1
			notify("快捷施法已开启" if quick else "普通施法 · 左键确认目标")
		"new":
			saved_run = null
			trial_shop = null
			records.clear()
			shop_page = 0
			_bind_run(Battle.new(false, 0, difficulty, sim.hero_id))
		"hero": _select_hero(i)
		"hero_prev": _select_hero(hero_ids.find(sim.hero_id) - 1)
		"hero_next": _select_hero(hero_ids.find(sim.hero_id) + 1)
		"dummy":
			if sim.phase == "lab" and not paused:
				lab_dummy = dummy_ids[(dummy_ids.find(lab_dummy) + 1) % dummy_ids.size()]
				_practice(sim.test_resist)
		"wound":
			if sim.phase == "lab" and not paused:
				sim.hero.hp = maxf(1.0, sim.hero.hp - sim.hero.max_hp * 0.3)
		"page":
			if sim.phase == "break" and not paused:
				shop_page = (shop_page + 1) % ceili(Data.ITEMS.size() / 6.0)
		"difficulty":
			if not paused and sim.phase=="ready":
				difficulty = (difficulty+1)%Battle.DIFFICULTIES.size()
				sim.difficulty = difficulty # the opening wave is common to all modes
				play("start")
		"bare": _trial(true)
		"equipped": _trial(false)
		"return_shop": _return_to_shop(false)
		"lab":
			if sim.phase=="lab":
				_bind_run(saved_run)
				paused = saved_pause
				saved_run = null
			else:
				saved_pause = paused
				saved_run = sim
				lab_equipped = false
				lab_dummy = Data.RULES.lab_dummy
				_practice(0.25)
		"build":
			if sim.phase=="lab" and not paused:
				lab_equipped = not lab_equipped
				_practice(sim.test_resist)
		"reset":
			if sim.phase=="lab" and not paused: _practice(sim.test_resist)
		"go":
			if paused: _act("pause")
			elif sim.phase in ["defeat","victory"]: _act("new")
			else:
				toast_left = 0
				sim.start()
				if sim.phase=="fight" and trial_shop==null: records.clear()
		"skill":
			if sim.phase=="break": sim.upgrade(i)
			else: _aim(i)
		"boon": sim.choose(i)
		"shop": sim.buy(i)
		"resist":
			if sim.phase=="lab":
				_practice(0.0 if sim.test_resist>0 else 0.25)

func _ring(p: Vector2, r: float, tint: Color, fill := 0.1) -> void:
	hints.draw_circle(p,r,Color(tint,fill))
	hints.draw_arc(p,r,0,TAU,72,tint,2.0,true)

func _draw_hints() -> void:
	for m in sim.marks:
		_ring(m.pos, m.radius, Color("ff505e"), 0.28)
		_ring(m.pos, m.radius * (1 - m.t / m.duration), Color("ff986c"), 0.25)
	for e in sim.effects:
		if e.type == "area_delayed": _ring(e.pos, e.radius, Color("ffd157"), 0.24)
	if sim.cast_slot >= 0 and sim.skill(sim.cast_slot).target == "ground":
		_ring(sim.cast_pos, sim.params(sim.cast_slot).radius, Color("ffd157"))
	if paused or aiming < 0 or cursor.y >= 582: return
	var origin := sim.center(sim.hero)
	var tint := Color("73ffe0")
	if aiming == 4:
		_ring(cursor, 21, Color("ff9857"))
		_ring(sim.hero.pos, sim.hero.range, tint, 0.0)
		return
	var s := sim.skill(aiming)
	var p := sim.params(aiming)
	if s.target == "direction":
		var length: float = p.get("length", s.cast_range)
		var width: float = p.get("width", p.get("radius", 1.0))
		var tip := origin + origin.direction_to(cursor) * length
		hints.draw_line(origin, tip, Color(tint, 0.22), width * 2.0)
		hints.draw_dashed_line(origin, tip, tint, 2.0, 8.0)
		_ring(tip, width, tint)
	else:
		_ring(origin, s.cast_range, tint, 0.04)
		var mob := sim.pick(cursor, 38)
		if s.target == "enemy" and not mob.is_empty():
			_ring(sim.center(mob), Data.ENEMIES[mob.kind].pick_radius + 2, Color("ff9370"))
		else: _ring(cursor, p.get("radius", 28.0), tint)
