extends Node2D
## Isolated Demo Scene 1: DOTA 1 (6.83d) Spatial Proportion, Speed, Collision & Melee Reach Lab.
## All world coordinates are authored in authentic DOTA 1 units (War3 units) and
## projected by the active preset's px/unit SCALE so the user can live-compare
## proportions, movement speed, hero-enemy collision, melee reach (90/100/128/150u),
## DOTA 2 attack motion buffer, and 4-stage windup animations.

const Anim = preload("res://prototypes/scale_lab/dota_anim.gd")
const Guards = preload("res://scenes/rpg/survival/rogue_guard_sprites.gd")
const Creatures = preload("res://scenes/hero_lab/companions.gd")
const OpeningArt = preload("res://scenes/frontline/opening_art.gd")
const Items = preload("res://scenes/hunt/items.gd")
const SmallChest = preload("res://Sprites/Items/Treasure/LittleTreasureChest.png")
const LargeChest = preload("res://Sprites/Items/Treasure/BigTreasureChest.png")

const VIEW := Rect2(0, 88, 1280, 520)
const WORLD_U := Vector2(4200.0, 2600.0) # Authentic DOTA 1 units
const SPAWN_U := Vector2(1500.0, 1300.0)

const PRESETS := [
	{
		"name": "1 纯正 DOTA 1",
		"scale": 0.50,
		"hero_u": 96.0,    # 48 px at 0.50
		"prop_mult": 1.0,
		"note": "视口 2560×1040 u · 纵深精确对标 War3/DOTA 1 · 290速=145px/s(8.8s穿屏)",
	},
	{
		"name": "2 宽屏战术",
		"scale": 0.42,
		"hero_u": 105.0,   # 44 px at 0.42
		"prop_mult": 1.0,
		"note": "视口 3048×1238 u · 视野更宽适合多人操 · 290速=122px/s(10.5s穿屏)",
	},
	{
		"name": "3 紧凑近景",
		"scale": 0.58,
		"hero_u": 93.0,    # 54 px at 0.58
		"prop_mult": 1.0,
		"note": "视口 2207×897 u · 动作与抬手最醒目 · 290速=168px/s(7.6s穿屏)",
	},
	{
		"name": "4 现行原版对照",
		"scale": 0.292,
		"hero_u": 260.274, # exact 76 px at 0.292
		"prop_mult": 1.45,
		"note": "现行游戏原比例 · 英雄76px(折合260u巨人!) · 290速仅85px/s(15.1s穿屏)",
	},
]

const SPEEDS := [
	{"label": "裸鞋 290", "ms": 290.0},
	{"label": "草鞋 340", "ms": 340.0},
	{"label": "相位 400", "ms": 400.0},
	{"label": "极速 522", "ms": 522.0},
]

# Melee range presets (center-to-center in DOTA units, paired with DOTA 2 motion buffer)
const MELEE_PRESETS := [
	{"label": "近战 90u (45px贴身)", "range_u": 90.0, "buffer_u": 150.0},
	{"label": "近战 100u (50px野怪)", "range_u": 100.0, "buffer_u": 150.0},
	{"label": "近战 128u (64pxDOTA1)", "range_u": 128.0, "buffer_u": 200.0},
	{"label": "近战 150u (75pxDOTA2)", "range_u": 150.0, "buffer_u": 250.0},
]

# 3 collision modes: 0=None (free pass), 1=DOTA2 compact hull (48u hero-enemy only), 2=Legacy heavy push
const COLLISION_LABELS := [
	"碰撞: 全关 C",
	"碰撞: 仅敌我48u C",
	"碰撞: 老版全推挤 C",
]

const RINGS_U := [
	[300.0, "300 怒吼/螺旋", Color("ff6557")],
	[475.0, "475 榴霰弹", Color("ffba60")],
	[550.0, "550 火枪1级", Color("75e4ca")],
	[670.0, "670 火女射程", Color("ff9666")],
	[950.0, "950 满级瞄准", Color("67f6e1")],
	[1200.0, "1200 跳刀", Color("ce9cff")],
]

const INK := Color("08151d")
const SLATE := Color("11272f")
const WASH := Color("1c3940")
const RIM := Color("416168")
const BRASS := Color("a28755")
const GOLD := Color("f8cb78")
const IVORY := Color("fff2d8")
const MIST := Color("b4cbc9")
const MINT := Color("75e4ca")
const RED := Color("ff6858")
const AQUA := Color("67f6e1")

var preset_index := 0
var speed_index := 0
var melee_index := 0 # Default 90u (45px) crisp contact + DOTA 2 motion buffer!
var collision_mode := 0 # 0=off, 1=enemy-only 48u, 2=legacy all-unit push
var motion_buffer_on := true # DOTA 2 attack motion buffer (prevents chase-swing cancel)
var enemies_chase := false # Toggle patrolling/chasing enemy test
var hero_size_bias := 0.0
var show_rings := true
var follow_camera := true

var clock := 0.0
var cam_u := SPAWN_U
var cursor := Vector2(640, 360)
var box_start := Vector2.INF
var dragging_cam := false

var heroes: Array[Dictionary] = []
var selected: Array[int] = [0]
var lead := 0
var dummies: Array[Dictionary] = []
var showcase: Array[Dictionary] = []
var trees: Array[Dictionary] = []
var props: Array[Dictionary] = []
var bolts: Array[Dictionary] = []
var vfx: Array[Dictionary] = []

# 1000-unit runway stopwatch
var runway_start_x := SPAWN_U.x - 100.0
var runway_end_x := SPAWN_U.x + 900.0
var runway_y := SPAWN_U.y - 260.0
var run_active := false
var run_t := 0.0
var last_run_t := 0.0
var last_run_ms := 290.0
var toast := "按 C 切换3种敌我碰撞 · 按 V 切换近战距离(90/100/128/150u) · 按 M 让敌人追击测试贴身与风筝!"
var toast_left := 14.0

var _buttons: Array[Dictionary] = []
var _plain := SystemFont.new()
var _bold := SystemFont.new()


func _ready() -> void:
	_plain.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "SimHei"])
	_bold.font_names = _plain.font_names
	_bold.font_weight = 700
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_window().title = "DOTA 1 比例、移速、敌我碰撞与近战距离试验场 (隔离 Demo 1)"
	_setup_scene()


func _preset() -> Dictionary:
	return PRESETS[preset_index]


func _melee_preset() -> Dictionary:
	return MELEE_PRESETS[melee_index]


func _scale() -> float:
	return float(_preset().scale)


func _hero_px() -> float:
	return clampf(float(_preset().hero_u) * _scale() + hero_size_bias, 24.0, 110.0)


func _u_to_s(u: Vector2) -> Vector2:
	return VIEW.get_center() + (u - cam_u) * _scale()


func _s_to_u(s: Vector2) -> Vector2:
	return cam_u + (s - VIEW.get_center()) / _scale()


func _setup_scene() -> void:
	heroes = [
		{
			"id": 0, "code": "Opgh", "name": "斧王", "melee": true,
			"pos": SPAWN_U + Vector2(0, 0), "goal": SPAWN_U, "dir": Vector2.RIGHT,
			"range_u": _melee_preset().range_u, "attack_point": 0.50, "period": 1.35, "proj_speed": 0.0,
			"moving": false, "windup": -1.0, "swing": 0.0, "timer": 0.0, "cast_t": -1.0, "cast_dur": 0.35,
			"target": -1, "accent": Color("ff6557"),
		},
		{
			"id": 1, "code": "Usyl", "name": "矮人狙击手", "melee": false,
			"pos": SPAWN_U + Vector2(-110, -75), "goal": SPAWN_U + Vector2(-110, -75), "dir": Vector2.RIGHT,
			"range_u": 550.0, "attack_point": 0.17, "period": 1.25, "proj_speed": 3000.0,
			"moving": false, "windup": -1.0, "swing": 0.0, "timer": 0.0, "cast_t": -1.0, "cast_dur": 0.35,
			"target": -1, "accent": Color("ffcf60"),
		},
		{
			"id": 2, "code": "E01C", "name": "DOTA 术士", "melee": false,
			"pos": SPAWN_U + Vector2(-110, 75), "goal": SPAWN_U + Vector2(-110, 75), "dir": Vector2.RIGHT,
			"range_u": 600.0, "attack_point": 0.30, "period": 1.40, "proj_speed": 1200.0,
			"moving": false, "windup": -1.0, "swing": 0.0, "timer": 0.0, "cast_t": -1.0, "cast_dur": 0.40,
			"target": -1, "accent": Color("ff9447"),
		},
	]
	dummies = [
		{
			"id": 101, "name": "站桩碰撞靶 (测敌我碰撞与近战贴身)", "kind": "centaur_khan",
			"pos": SPAWN_U + Vector2(260, -45), "home": SPAWN_U + Vector2(260, -45),
			"flash": 0.0, "u_size": 106.0, "patrol": false, "speed": 280.0, "phase": 0.0, "dir": Vector2.LEFT,
		},
		{
			"id": 102, "name": "移动风筝靶 (测追砍缓冲)", "kind": "hellbear",
			"pos": SPAWN_U + Vector2(460, 75), "home": SPAWN_U + Vector2(460, 75),
			"flash": 0.0, "u_size": 102.0, "patrol": true, "speed": 240.0, "phase": 0.0, "dir": Vector2.RIGHT,
		},
		{
			"id": 103, "name": "追击护卫 A (按 M 贴脸推挤测试)", "kind": "satyr_tormenter",
			"pos": SPAWN_U + Vector2(360, -145), "home": SPAWN_U + Vector2(360, -145),
			"flash": 0.0, "u_size": 96.0, "patrol": false, "speed": 300.0, "phase": 1.5, "dir": Vector2.LEFT,
		},
		{
			"id": 104, "name": "追击护卫 B (按 M 围堵测试)", "kind": "kobold_leader",
			"pos": SPAWN_U + Vector2(360, 145), "home": SPAWN_U + Vector2(360, 145),
			"flash": 0.0, "u_size": 84.0, "patrol": false, "speed": 320.0, "phase": 3.0, "dir": Vector2.LEFT,
		},
		{
			"id": 105, "name": "超远标靶 (950u)", "kind": "wildkin",
			"pos": SPAWN_U + Vector2(950, 0), "home": SPAWN_U + Vector2(950, 0),
			"flash": 0.0, "u_size": 98.0, "patrol": false, "speed": 0.0, "phase": 0.0, "dir": Vector2.LEFT,
		},
	]
	# Unit scale comparison lineup (South of spawn, generous spacing)
	var line_y := SPAWN_U.y + 340.0
	var line_x := SPAWN_U.x - 720.0
	showcase = [
		{"label": "狗头人", "type": "guard", "key": "kobold_leader", "u_size": 78.0, "pos": Vector2(line_x + 0, line_y)},
		{"label": "巨魔牧师", "type": "guard", "key": "troll_priest", "u_size": 84.0, "pos": Vector2(line_x + 155, line_y)},
		{"label": "半人马可汗", "type": "opening", "key": "khan", "u_size": 106.0, "pos": Vector2(line_x + 320, line_y)},
		{"label": "枭兽", "type": "guard", "key": "wildkin", "u_size": 98.0, "pos": Vector2(line_x + 485, line_y)},
		{"label": "影魔", "type": "opening", "key": "wind_hunter", "u_size": 96.0, "pos": Vector2(line_x + 635, line_y)},
		{"label": "火女", "type": "opening", "key": "ninja_mage", "u_size": 96.0, "pos": Vector2(line_x + 785, line_y)},
		{"label": "远古黑龙", "type": "guard", "key": "black_dragon", "u_size": 124.0, "pos": Vector2(line_x + 950, line_y)},
		{"label": "狼", "type": "creature", "key": "狼", "u_size": 74.0, "pos": Vector2(line_x + 1110, line_y)},
		{"label": "治疗守卫", "type": "creature", "key": "治疗守卫", "u_size": 72.0, "pos": Vector2(line_x + 1255, line_y)},
		{"label": "地狱火", "type": "creature", "key": "地狱火", "u_size": 116.0, "pos": Vector2(line_x + 1410, line_y)},
	]
	# DOTA 1 Tree corridor (clearly separated from runway & item gallery!)
	trees = [
		{"pos": SPAWN_U + Vector2(-660, -240), "r_u": 42.0, "kind": "tree"},
		{"pos": SPAWN_U + Vector2(-660, -100), "r_u": 42.0, "kind": "tree"},
		{"pos": SPAWN_U + Vector2(-790, -170), "r_u": 42.0, "kind": "tree"},
		{"pos": SPAWN_U + Vector2(-660, 120), "r_u": 42.0, "kind": "tree"},
		{"pos": SPAWN_U + Vector2(-780, 180), "r_u": 42.0, "kind": "rock"},
		{"pos": SPAWN_U + Vector2(-280, 190), "r_u": 44.0, "kind": "rock"},
		{"pos": SPAWN_U + Vector2(360, -400), "r_u": 42.0, "kind": "tree"},
		{"pos": SPAWN_U + Vector2(520, -400), "r_u": 42.0, "kind": "tree"},
	]
	# DOTA 1 Props & Ground Items gallery (West of spawn)
	var px := SPAWN_U.x - 320.0
	var py := SPAWN_U.y - 20.0
	props = [
		{"kind": "chest_small", "label": "普通宝箱 (68u)", "pos": Vector2(px, py - 90), "u_size": 68.0},
		{"kind": "chest_boss", "label": "首领箱 (84u)", "pos": Vector2(px, py + 10), "u_size": 84.0},
		{"kind": "item", "item_id": 192, "label": "跳刀 (52u)", "pos": Vector2(px - 110, py - 60), "u_size": 52.0},
		{"kind": "item", "item_id": 107, "label": "梅肯 (52u)", "pos": Vector2(px - 110, py + 10), "u_size": 52.0},
		{"kind": "item", "item_id": 42, "label": "锁子甲 (52u)", "pos": Vector2(px - 110, py + 80), "u_size": 52.0},
		{"kind": "item", "item_id": 200, "label": "假眼 (52u)", "pos": Vector2(px - 200, py - 20), "u_size": 52.0},
		{"kind": "fire", "label": "篝火 (260u圈)", "pos": SPAWN_U + Vector2(-240, -180), "u_size": 260.0},
	]


func _toast(msg: String) -> void:
	toast = msg
	toast_left = 5.0


func _current_ms() -> float:
	return float(SPEEDS[speed_index].ms)


func _outside_u(p: Vector2, prev: Vector2) -> Vector2:
	p = p.clamp(Vector2(100, 100), WORLD_U - Vector2(100, 100))
	for t in trees:
		var lim: float = t.r_u + 24.0
		if p.distance_to(t.pos) < lim:
			var d: Vector2 = t.pos.direction_to(p)
			if d.is_zero_approx():
				d = t.pos.direction_to(prev)
			p = t.pos + d * lim
	return p


func _process(dt: float) -> void:
	clock += dt
	toast_left = maxf(0.0, toast_left - dt)
	var ms := _current_ms()
	var mp := _melee_preset()
	heroes[0].range_u = mp.range_u

	# Move patrolling / chasing enemies so user can test enemy collision & chase-swing feel!
	var lh := heroes[lead]
	for d in dummies:
		d.flash = maxf(0.0, d.flash - dt)
		if enemies_chase and d.speed > 0.0 and d.id in [103, 104]:
			var stop_dist := 48.0 if collision_mode == 1 else (90.0 if collision_mode == 2 else 36.0)
			if d.pos.distance_to(lh.pos) > stop_dist:
				var next_e := _outside_u(d.pos.move_toward(lh.pos, d.speed * dt), d.pos)
				d.dir = d.pos.direction_to(next_e)
				d.pos = next_e
		elif d.patrol:
			# Oscillates horizontally so Axe can chase-attack and test DOTA 2 motion buffer!
			var goal_x: float = d.home.x + sin(clock * 1.15) * 240.0
			var target_p := Vector2(goal_x, d.home.y)
			if d.pos.distance_to(target_p) > 2.0:
				var next_p := _outside_u(d.pos.move_toward(target_p, d.speed * dt), d.pos)
				d.dir = d.pos.direction_to(next_p)
				d.pos = next_p
		elif not enemies_chase and d.id in [103, 104] and d.pos.distance_to(d.home) > 4.0:
			d.pos = _outside_u(d.pos.move_toward(d.home, d.speed * dt), d.pos)

	for h in heroes:
		h.timer = maxf(0.0, h.timer - dt)
		h.swing = maxf(0.0, h.swing - dt / 0.22)
		if h.cast_t >= 0.0:
			h.cast_t += dt / h.cast_dur
			if h.cast_t >= 1.0:
				h.cast_t = -1.0
				h.swing = 1.0
			h.moving = false
			continue
		if h.target >= 0:
			var d := _dummy(h.target)
			if not d.is_empty():
				var dist: float = h.pos.distance_to(d.pos)
				# DOTA 2 Attack Motion Buffer: once windup started, allow target to move up to
				# range + buffer_u without cancelling the swing!
				var effective_range: float = h.range_u
				if h.windup >= 0.0 and motion_buffer_on:
					effective_range += (mp.buffer_u if h.melee else 250.0)
				if dist > effective_range:
					h.windup = -1.0
					_walk_hero(h, d.pos, ms, dt)
				else:
					h.moving = false
					h.dir = h.pos.direction_to(d.pos)
					if h.timer <= 0.0:
						if h.windup < 0.0:
							h.windup = 0.0
						h.windup += dt / h.attack_point
						if h.windup >= 1.0:
							h.windup = -1.0
							h.swing = 1.0
							h.timer = h.period
							if h.proj_speed > 0.0:
								bolts.append({"pos": h.pos, "target": d.id, "speed": h.proj_speed, "color": h.accent})
							else:
								d.flash = 0.22
								vfx.append({"kind": "hit", "pos": d.pos, "t": 0.0, "dur": 0.24, "color": h.accent})
				continue
		if h.pos.distance_to(h.goal) > 2.0:
			h.windup = -1.0
			_walk_hero(h, h.goal, ms, dt)
		else:
			h.moving = false

	_resolve_unit_collisions()

	for i in range(bolts.size() - 1, -1, -1):
		var b := bolts[i]
		var d := _dummy(b.target)
		if d.is_empty():
			bolts.remove_at(i)
			continue
		b.pos = b.pos.move_toward(d.pos, b.speed * dt)
		if b.pos.distance_to(d.pos) < 8.0:
			d.flash = 0.22
			vfx.append({"kind": "hit", "pos": d.pos, "t": 0.0, "dur": 0.22, "color": b.color})
			bolts.remove_at(i)
	for i in range(vfx.size() - 1, -1, -1):
		vfx[i].t += dt / vfx[i].dur
		if vfx[i].t >= 1.0:
			vfx.remove_at(i)

	# 1000-unit runway stopwatch tracking lead hero
	if absf(lh.pos.y - runway_y) <= 100.0:
		if not run_active and lh.pos.x >= runway_start_x and lh.pos.x < runway_start_x + 40.0 and lh.moving and lh.dir.x > 0.4:
			run_active = true
			run_t = 0.0
			last_run_ms = ms
		elif run_active:
			run_t += dt
			if lh.pos.x >= runway_end_x:
				run_active = false
				last_run_t = run_t
				_toast("1000u 跑道实测：%.2f 秒（理论 1000/%.0f = %.2f 秒）" % [last_run_t, last_run_ms, 1000.0 / last_run_ms])
	else:
		run_active = false

	if follow_camera:
		cam_u = lh.pos.clamp(Vector2(200, 200), WORLD_U - Vector2(200, 200))
	queue_redraw()


func _resolve_unit_collisions() -> void:
	if collision_mode == 0:
		return
	# Mode 1: DOTA 2 compact hull (24u + 24u = 48u) ONLY between hero and enemy (allies pass freely)
	# Mode 2: Legacy heavy push (hero-hero 116u, hero-enemy 165u, enemy-enemy 185u)
	if collision_mode == 2:
		for i in heroes.size():
			for j in range(i + 1, heroes.size()):
				var a := heroes[i]
				var b := heroes[j]
				var gap: float = a.pos.distance_to(b.pos)
				if gap < 116.0:
					var axis: Vector2 = a.pos.direction_to(b.pos) if gap > 0.1 else Vector2.RIGHT
					var push := axis * (116.0 - gap) * 0.42
					a.pos = _outside_u(a.pos - push, a.pos)
					b.pos = _outside_u(b.pos + push, b.pos)
	var he_gap := 48.0 if collision_mode == 1 else 165.0
	for h in heroes:
		for d in dummies:
			var gap: float = h.pos.distance_to(d.pos)
			if gap < he_gap:
				var axis: Vector2 = d.pos.direction_to(h.pos) if gap > 0.1 else Vector2.LEFT
				var push := axis * (he_gap - gap)
				if d.id in [101, 105]:
					# Stationary target pushes hero out so you feel clear body-block!
					h.pos = _outside_u(h.pos + push * 0.85, h.pos)
				else:
					h.pos = _outside_u(h.pos + push * 0.5, h.pos)
					d.pos = _outside_u(d.pos - push * 0.5, d.pos)
	var ee_gap := 48.0 if collision_mode == 1 else 185.0
	for i in dummies.size():
		for j in range(i + 1, dummies.size()):
			var a := dummies[i]
			var b := dummies[j]
			if a.id in [101, 105] and b.id in [101, 105]:
				continue
			var gap: float = a.pos.distance_to(b.pos)
			if gap < ee_gap:
				var axis: Vector2 = a.pos.direction_to(b.pos) if gap > 0.1 else Vector2.RIGHT
				var push := axis * (ee_gap - gap) * 0.45
				if not (a.id in [101, 105]):
					a.pos = _outside_u(a.pos - push, a.pos)
				if not (b.id in [101, 105]):
					b.pos = _outside_u(b.pos + push, b.pos)


func _walk_hero(h: Dictionary, goal: Vector2, ms: float, dt: float) -> void:
	var next := _outside_u(h.pos.move_toward(goal, ms * dt), h.pos)
	h.moving = h.pos.distance_squared_to(next) > 0.01
	if h.moving:
		h.dir = h.pos.direction_to(next)
		h.pos = next


func _dummy(id: int) -> Dictionary:
	for d in dummies:
		if d.id == id:
			return d
	return {}


func _trigger_demo_skill(kind: String) -> void:
	var h := heroes[lead]
	match kind:
		"call":
			h.cast_t = 0.0
			h.cast_dur = 0.30
			vfx.append({"kind": "call", "pos": h.pos, "r_u": 300.0, "t": 0.0, "dur": 0.55})
			vfx.append({"kind": "helix", "pos": h.pos, "r_u": 300.0, "t": 0.0, "dur": 0.45})
			_toast("展示：狂战士怒吼 + 反击螺旋 (300u 半径 = %.0f px)" % (300.0 * _scale()))
		"shrapnel":
			var p: Vector2 = _s_to_u(cursor) if VIEW.has_point(cursor) else h.pos + h.dir * 550.0
			h.cast_t = 0.0
			h.cast_dur = 0.30
			h.dir = h.pos.direction_to(p)
			vfx.append({"kind": "shrapnel", "pos": p, "r_u": 475.0, "t": 0.0, "dur": 3.0})
			_toast("展示：榴霰弹覆盖圈 (475u 半径 = %.0f px)" % (475.0 * _scale()))
		"blink":
			var target_u: Vector2 = _s_to_u(cursor) if VIEW.has_point(cursor) else h.pos + h.dir * 1200.0
			var dest := _outside_u(h.pos.move_toward(target_u, 1200.0), h.pos)
			vfx.append({"kind": "blink", "from": h.pos, "pos": dest, "t": 0.0, "dur": 0.42})
			h.dir = h.pos.direction_to(dest)
			h.pos = dest
			h.goal = dest
			h.target = -1
			_toast("展示：跳刀闪烁 (最远 1200u = %.0f px，几乎半个屏宽！)" % (1200.0 * _scale()))


func _start_runway_test() -> void:
	var h := heroes[lead]
	h.pos = Vector2(runway_start_x - 30.0, runway_y)
	h.goal = Vector2(runway_end_x + 40.0, runway_y)
	h.target = -1
	h.dir = Vector2.RIGHT
	run_active = false
	run_t = 0.0
	follow_camera = true
	_toast("已自动起跑 1000u 测速跑道 · 当前移速 %.0f u/s (%.0f px/s)" % [_current_ms(), _current_ms() * _scale()])


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4:
				preset_index = int(event.keycode) - KEY_1
				hero_size_bias = 0.0
				_toast("切换方案：%s — %s" % [_preset().name, _preset().note])
			KEY_B:
				speed_index = (speed_index + 1) % SPEEDS.size()
				_toast("移速切换：%s (%.0f px/s)" % [SPEEDS[speed_index].label, _current_ms() * _scale()])
			KEY_R:
				show_rings = not show_rings
			KEY_C:
				_handle_button(["collision"])
			KEY_V:
				_handle_button(["melee"])
			KEY_M:
				_handle_button(["chase"])
			KEY_N:
				_handle_button(["buffer"])
			KEY_F1:
				selected = [0]; lead = 0
			KEY_F2:
				selected = [1]; lead = 1
			KEY_F3:
				selected = [2]; lead = 2
			KEY_A:
				if event.ctrl_pressed:
					selected = [0, 1, 2]
			KEY_S:
				for i in selected:
					heroes[i].goal = heroes[i].pos
					heroes[i].target = -1
					heroes[i].windup = -1.0
			KEY_SPACE, KEY_HOME:
				follow_camera = true
				cam_u = heroes[lead].pos
			KEY_Q:
				_trigger_demo_skill("call")
			KEY_W:
				_trigger_demo_skill("shrapnel")
			KEY_E:
				_trigger_demo_skill("blink")
			KEY_T:
				_start_runway_test()
			KEY_EQUAL, KEY_KP_ADD:
				hero_size_bias = minf(20.0, hero_size_bias + 2.0)
			KEY_MINUS, KEY_KP_SUBTRACT:
				hero_size_bias = maxf(-12.0, hero_size_bias - 2.0)
		return
	if not event is InputEventMouse:
		return
	cursor = event.position
	if event is InputEventMouseMotion:
		if dragging_cam:
			follow_camera = false
			cam_u = (cam_u - event.relative / _scale()).clamp(Vector2(200, 200), WORLD_U - Vector2(200, 200))
		return
	if not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_MIDDLE:
		dragging_cam = event.pressed and VIEW.has_point(cursor)
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			for btn in _buttons:
				if btn.rect.has_point(cursor):
					_handle_button(btn.action)
					return
			if VIEW.has_point(cursor):
				box_start = cursor
		else:
			if box_start != Vector2.INF:
				_finish_box_select()
				box_start = Vector2.INF
	elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and VIEW.has_point(cursor):
		var click_u := _s_to_u(cursor)
		var hit_dummy := -1
		for d in dummies:
			if click_u.distance_to(d.pos) <= maxf(55.0, d.u_size * 0.65):
				hit_dummy = d.id
				break
		if hit_dummy >= 0:
			for i in selected:
				heroes[i].target = hit_dummy
			vfx.append({"kind": "ping", "pos": _dummy(hit_dummy).pos, "color": RED, "t": 0.0, "dur": 0.35})
		else:
			var offsets := [Vector2.ZERO, Vector2(-75, -55), Vector2(-75, 55)]
			for idx in selected.size():
				var hi := selected[idx]
				var dest := _outside_u(click_u + (offsets[idx % offsets.size()] if selected.size() > 1 else Vector2.ZERO), heroes[hi].pos)
				heroes[hi].target = -1
				heroes[hi].goal = dest
			vfx.append({"kind": "ping", "pos": click_u, "color": MINT, "t": 0.0, "dur": 0.35})


func _finish_box_select() -> void:
	var r := Rect2(box_start, cursor - box_start).abs()
	var picks: Array[int] = []
	if r.size.length() < 6.0:
		var best := 38.0
		var chosen := -1
		for h in heroes:
			var sp := _u_to_s(h.pos) - Vector2(0, _hero_px() * 0.45)
			var dist := sp.distance_to(cursor)
			if dist < best:
				best = dist
				chosen = h.id
		if chosen >= 0:
			picks.append(chosen)
	else:
		for h in heroes:
			var sp := _u_to_s(h.pos) - Vector2(0, _hero_px() * 0.4)
			if r.has_point(sp):
				picks.append(h.id)
	if not picks.is_empty():
		selected = picks
		if lead not in selected:
			lead = selected[0]


func _handle_button(action: Array) -> void:
	match action[0]:
		"preset":
			preset_index = action[1]
			hero_size_bias = 0.0
			_toast("切换方案：%s — %s" % [_preset().name, _preset().note])
		"speed":
			speed_index = action[1]
			_toast("移速切换：%s (%.0f px/s)" % [SPEEDS[speed_index].label, _current_ms() * _scale()])
		"rings":
			show_rings = not show_rings
		"collision":
			collision_mode = (collision_mode + 1) % COLLISION_LABELS.size()
			var notes := [
				"全关：友军与敌人均可自由穿行，战术走位零卡位",
				"仅敌我 48u (DOTA2 24+24 半径)：友军自由穿行，但和敌人贴身不重合、会挡路",
				"老版全推挤：复现之前友军/敌人大范围互推卡位效果",
			]
			_toast("单位碰撞 → %s" % notes[collision_mode])
		"melee":
			melee_index = (melee_index + 1) % MELEE_PRESETS.size()
			var mp := _melee_preset()
			heroes[0].range_u = mp.range_u
			_toast("近战起手距离 → %s（折合 %.0f px，右键点击木桩或移动靶试刀！）" % [mp.label, mp.range_u * _scale()])
		"buffer":
			motion_buffer_on = not motion_buffer_on
			_toast("DOTA 2 攻击缓冲：%s（起手后目标移动%s中断前摇）" % [
				"开启" if motion_buffer_on else "关闭",
				"不易" if motion_buffer_on else "会立刻",
			])
		"chase":
			enemies_chase = not enemies_chase
			_toast("追击护卫 A/B：%s（配合 C 切换碰撞体验敌人围堵/推挤！）" % ("开始追击主控" if enemies_chase else "返回原位"))
		"runway":
			_start_runway_test()
		"skill":
			_trigger_demo_skill(action[1])
		"size":
			hero_size_bias = clampf(hero_size_bias + action[1], -12.0, 20.0)


func _label(s: String, x: float, y: float, size: int, color: Color, heavy := false) -> void:
	var f := _bold if heavy else _plain
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var baseline := y + (f.get_ascent(size) - f.get_descent(size)) * 0.5
	draw_string(f, Vector2(x - w * 0.5, baseline).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _outline_text(p: Vector2, s: String, size: int, color: Color) -> void:
	var w := _bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pt := (p + Vector2(-w * 0.5, (_bold.get_ascent(size) - _bold.get_descent(size)) * 0.5)).round()
	draw_string_outline(_bold, pt, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 3, INK)
	draw_string(_bold, pt, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _btn(r: Rect2, text: String, action: Array, active := false, accent := GOLD) -> void:
	_buttons.append({"rect": r, "action": action})
	var over := r.has_point(cursor)
	var bg := Color("2b574f") if active else (WASH.lightened(0.10) if over else WASH)
	var rim := accent if active or over else RIM
	draw_rect(r, rim)
	draw_rect(r.grow(-1.5), bg)
	_label(text, r.get_center().x, r.get_center().y, 12, IVORY if active or over else MIST, active)


func _draw() -> void:
	_buttons.clear()
	var sc := _scale()
	draw_rect(VIEW, Color("2d4732"))
	var tl_u := _s_to_u(VIEW.position)
	var br_u := _s_to_u(VIEW.end)
	var step_u := 250.0
	var x0 := floorf(tl_u.x / step_u) * step_u
	var y0 := floorf(tl_u.y / step_u) * step_u
	var gx := x0
	while gx <= br_u.x:
		var sx := _u_to_s(Vector2(gx, 0)).x
		if sx >= VIEW.position.x and sx <= VIEW.end.x:
			draw_line(Vector2(sx, VIEW.position.y), Vector2(sx, VIEW.end.y), Color("ffffff14"), 1.0)
		gx += step_u
	var gy := y0
	while gy <= br_u.y:
		var sy := _u_to_s(Vector2(0, gy)).y
		if sy >= VIEW.position.y and sy <= VIEW.end.y:
			draw_line(Vector2(VIEW.position.x, sy), Vector2(VIEW.end.x, sy), Color("ffffff14"), 1.0)
		gy += step_u

	_draw_runway(sc)
	_draw_props(sc)
	if show_rings:
		_draw_range_rings(sc)
	_draw_trees(sc)
	_draw_showcase(sc)
	_draw_dummies(sc)
	_draw_heroes(sc)
	_draw_bolts_and_vfx(sc)

	if box_start != Vector2.INF and box_start.distance_to(cursor) >= 5.0:
		var box := Rect2(box_start, cursor - box_start).abs().intersection(VIEW)
		draw_rect(box, Color(MINT, 0.14))
		draw_rect(box, MINT, false, 1.5)

	_draw_hud(sc)


func _draw_runway(sc: float) -> void:
	var a := _u_to_s(Vector2(runway_start_x, runway_y - 52))
	var b := _u_to_s(Vector2(runway_end_x, runway_y + 52))
	var rect := Rect2(a, b - a)
	draw_rect(rect, Color("8d7a5248"))
	draw_rect(rect, Color("e5c37e88"), false, 2.0)
	for m in [0, 250, 500, 750, 1000]:
		var sx := _u_to_s(Vector2(runway_start_x + m, runway_y)).x
		var col := GOLD if m == 0 or m == 1000 else Color("ffe8a688")
		draw_line(Vector2(sx, rect.position.y), Vector2(sx, rect.end.y), col, 2.5 if m in [0, 1000] else 1.2)
		_outline_text(Vector2(sx, rect.position.y - 12), "%du" % m, 12, col)
	var mid_x := (rect.position.x + rect.end.x) * 0.5
	var info := "1000 DOTA 单位标准测速跑道"
	if run_active:
		info += "  ·  计时中 %.2fs" % run_t
	elif last_run_t > 0.0:
		info += "  ·  上次 %.2fs (理论 %.2fs)" % [last_run_t, 1000.0 / last_run_ms]
	_outline_text(Vector2(mid_x, rect.end.y + 14), info, 13, GOLD)


func _draw_range_rings(sc: float) -> void:
	var lh := heroes[lead]
	var c := _u_to_s(lh.pos)
	# Active melee ring dynamically reflects selected melee preset (90/100/128/150u)!
	var mr: float = _melee_preset().range_u * sc
	draw_circle(c, mr, Color(GOLD, 0.85), false, 2.0)
	_outline_text(c + Vector2(mr * 0.72, -mr * 0.70), "%.0fu 近战" % _melee_preset().range_u, 11, GOLD)
	# DOTA 2 Bound Radius ring (24u) when collision mode 1 is active
	if collision_mode == 1:
		draw_circle(c, 24.0 * sc, Color(AQUA, 0.75), false, 1.5)
	for row in RINGS_U:
		var r_px: float = row[0] * sc
		var col: Color = row[2]
		draw_circle(c, r_px, Color(col, 0.35), false, 1.4)
		var pt := c + Vector2(r_px * 0.72, -r_px * 0.70)
		if VIEW.grow(-14).has_point(pt):
			_outline_text(pt, row[1], 11, col)


func _draw_trees(sc: float) -> void:
	var pm: float = float(_preset().prop_mult)
	for t in trees:
		var p := _u_to_s(t.pos)
		var r: float = t.r_u * sc * pm
		if not VIEW.grow(r * 2.5).has_point(p):
			continue
		if t.kind == "tree":
			draw_circle(p + Vector2(0, r * 0.25), r * 1.35, Color("07161a55"))
			draw_rect(Rect2(p.x - r * 0.28, p.y - r * 0.9, r * 0.56, r * 1.05), Color("5d3a28"))
			draw_circle(p + Vector2(0, -r * 1.05), r * 1.48, Color("1f4f2d"))
			draw_circle(p + Vector2(-r * 0.3, -r * 1.3), r * 1.05, Color("31703e"))
			draw_circle(p, r, Color("ffd16b44"), false, 1.0)
		else:
			draw_circle(p + Vector2(0, r * 0.2), r * 1.1, Color("07161a55"))
			draw_circle(p, r, Color("5a666f"))
			draw_circle(p + Vector2(-r * 0.2, -r * 0.25), r * 0.65, Color("7e8c96"))


func _draw_props(sc: float) -> void:
	var pm: float = float(_preset().prop_mult)
	for pr in props:
		var p := _u_to_s(pr.pos)
		var sz: float = pr.u_size * sc * pm
		if not VIEW.grow(sz).has_point(p):
			continue
		match pr.kind:
			"fire":
				draw_circle(p, sz * 0.5, Color("ffba6018"))
				draw_circle(p, sz * 0.5, Color("ffba6088"), false, 2.0)
				draw_circle(p, sz * 0.08, Color("ff6530"))
				draw_circle(p, sz * 0.045, Color("fff0a8"))
			"chest_small", "chest_boss":
				var tex: Texture2D = LargeChest if pr.kind == "chest_boss" else SmallChest
				var rect := Rect2(p - Vector2(sz * 0.5, sz - 4), Vector2(sz, sz))
				draw_circle(p, sz * 0.45, Color("08151d66"))
				draw_texture_rect_region(tex, rect, Rect2(0, 0, 16, tex.get_height()))
			"item":
				var rect := Rect2(p - Vector2(sz * 0.5, sz - 3), Vector2(sz, sz))
				draw_rect(rect.grow(1.5), GOLD)
				draw_rect(rect, INK)
				draw_texture_rect(Items.icon(pr.item_id), rect.grow(-2), false)
		_outline_text(p + Vector2(0, 14), pr.label, 11, MIST)


func _draw_showcase(sc: float) -> void:
	var unit_scale := _hero_px() / 96.0
	for s in showcase:
		var p := _u_to_s(s.pos)
		var sz: float = s.u_size * unit_scale
		if not VIEW.grow(sz).has_point(p):
			continue
		draw_circle(p, sz * 0.36, Color("08151d70"))
		var tex: Texture2D
		match s.type:
			"guard":
				tex = Guards.sprite(s.key, "")
			"opening":
				tex = OpeningArt.sprite(s.key, "")
			"creature":
				tex = Creatures.sprite(s.key, "")
		if tex:
			draw_texture_rect(tex, Rect2(p - Vector2(sz * 0.5, sz - 2), Vector2(sz, sz)), false)
		_outline_text(p + Vector2(0, 13), "%s (%.0fpx)" % [s.label, sz], 11, IVORY)


func _draw_dummies(sc: float) -> void:
	var unit_scale := _hero_px() / 96.0
	for d in dummies:
		var p := _u_to_s(d.pos)
		var sz: float = d.u_size * unit_scale
		if not VIEW.grow(sz).has_point(p):
			continue
		# Show collision hull circle when collision is enabled
		if collision_mode == 1:
			draw_circle(p, 24.0 * sc, Color(RED, 0.25))
			draw_circle(p, 24.0 * sc, RED, false, 1.8)
		elif collision_mode == 2:
			draw_circle(p, 82.0 * sc, Color(RED, 0.14))
			draw_circle(p, 82.0 * sc, Color(RED, 0.7), false, 1.4)
		else:
			draw_circle(p, sz * 0.38, Color(RED, 0.20))
			draw_circle(p, sz * 0.38, RED, false, 1.6)
		var tex: Texture2D = OpeningArt.sprite("khan", "") if d.kind == "centaur_khan" else (Guards.sprite(d.kind, "") if d.kind in Guards.SIZES else Creatures.sprite("地狱熊怪", ""))
		var col := Color(1.6, 1.5, 1.4) if d.flash > 0 else Color.WHITE
		if tex:
			draw_texture_rect(tex, Rect2(p - Vector2(sz * 0.5, sz - 2), Vector2(sz, sz)), false, col)
		_outline_text(p + Vector2(0, -sz - 8), d.name, 11, Color("ffd7c8"))


func _draw_heroes(sc: float) -> void:
	var sz := _hero_px()
	for h in heroes:
		var p := _u_to_s(h.pos)
		var is_sel: bool = h.id in selected
		var is_lead: bool = h.id == lead
		var col := GOLD if is_lead else (MINT if is_sel else Color(MINT, 0.45))
		draw_set_transform(p, 0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, sz * 0.46, Color("07162488"))
		draw_circle(Vector2.ZERO, sz * 0.46, col, false, 2.2 if is_sel else 1.2)
		draw_set_transform(Vector2.ZERO)
		if h.moving and h.pos.distance_to(h.goal) > 15.0:
			draw_dashed_line(p, _u_to_s(h.goal), Color(col, 0.65), 1.6, 6.0)
		Anim.draw_hero_animated(
			self, h.code, p, h.dir, sz, clock, h.moving,
			h.windup, h.swing, h.cast_t, 0.0, 0.0, h.melee, h.accent, h.id * 1.3
		)
		var state_tag := ""
		if h.cast_t >= 0.0:
			state_tag = " [施法抬手]"
		elif h.windup >= 0.0:
			state_tag = " [普攻抬手 %.0f%%]" % (h.windup * 100.0)
		elif h.swing > 0.0:
			state_tag = " [出手!]"
		_outline_text(p + Vector2(0, -sz - 10), "F%d %s%s" % [h.id + 1, h.name, state_tag], 12, col)


func _draw_bolts_and_vfx(sc: float) -> void:
	for b in bolts:
		var p := _u_to_s(b.pos) + Vector2(0, -_hero_px() * 0.45)
		draw_circle(p, 5.0, b.color)
		draw_circle(p, 2.5, Color.WHITE)
	for e in vfx:
		var t: float = e.t
		var p := _u_to_s(e.pos)
		match e.kind:
			"ping":
				draw_circle(p, 5.0 + 18.0 * (1.0 - t), Color(e.color, 1.0 - t), false, 2.0)
			"hit":
				draw_circle(p + Vector2(0, -18), 6.0 + 16.0 * t, Color(e.color, (1.0 - t) * 0.8), false, 2.5)
			"call":
				var r: float = e.r_u * sc * (0.25 + 0.75 * t)
				draw_circle(p, r, Color("ff6047", (1.0 - t) * 0.25))
				draw_circle(p, r, Color("ff9457", 1.0 - t), false, 3.0)
			"helix":
				var r: float = e.r_u * sc
				var ang := t * TAU * 2.4
				draw_circle(p, r, Color("d91e2a", (1.0 - t) * 0.14))
				draw_circle(p, r, Color("ff7a52", (1.0 - t) * 0.75), false, 2.0)
				for blade in 2:
					var base_a := ang + blade * PI
					var outer := PackedVector2Array()
					var inner := PackedVector2Array()
					for seg in 17:
						var f := seg / 16.0
						var a := base_a - f * 2.35
						var thick := sin(f * PI) * r * 0.24 * (1.0 - t * 0.35)
						outer.append(p + Vector2.from_angle(a) * r)
						inner.append(p + Vector2.from_angle(a) * (r - thick))
					inner.reverse()
					var poly := outer + inner
					draw_colored_polygon(poly, Color("ff3b2f" if blade == 0 else "ff8c38", (1.0 - t) * 0.78))
					draw_arc(p, r, base_a - 2.1, base_a, 16, Color("fff0c2", 1.0 - t), 2.8)
			"shrapnel":
				var r: float = e.r_u * sc
				draw_circle(p, r, Color("ffba60", 0.14))
				draw_circle(p, r, Color("ffba60", 0.8), false, 2.0)
			"blink":
				var f := _u_to_s(e.from)
				draw_line(f, p, Color("a58bff", (1.0 - t) * 0.85), 3.5)
				draw_circle(f, 22.0 * (1.0 - t), Color("7de4ff", (1.0 - t) * 0.8), false, 2.5)
				draw_circle(p, 10.0 + 36.0 * t, Color("ce9cff", 1.0 - t), false, 3.0)


func _draw_hud(sc: float) -> void:
	draw_rect(Rect2(0, 0, 1280, 88), SLATE)
	draw_rect(Rect2(0, 86, 1280, 2), BRASS)
	_label("DOTA 1 比例/碰撞/近战试验场", 122, 22, 15, GOLD, true)
	for i in PRESETS.size():
		_btn(Rect2(242 + i * 144, 8, 138, 30), PRESETS[i].name, ["preset", i], i == preset_index, GOLD)
	_btn(Rect2(822, 8, 96, 30), "距离圈 " + ("开R" if show_rings else "关R"), ["rings"], show_rings, AQUA)
	_btn(Rect2(924, 8, 146, 30), COLLISION_LABELS[collision_mode], ["collision"], collision_mode > 0, RED if collision_mode == 2 else AQUA)
	_btn(Rect2(1076, 8, 104, 30), "敌人追击 " + ("开M" if enemies_chase else "关M"), ["chase"], enemies_chase, RED)
	_btn(Rect2(1186, 8, 84, 30), "跑道测速T", ["runway"], run_active, MINT)

	# Row 2: Speeds + Melee Range + Motion Buffer + Skills
	for i in SPEEDS.size():
		_btn(Rect2(12 + i * 88, 48, 82, 30), SPEEDS[i].label, ["speed", i], i == speed_index, MINT)
	_btn(Rect2(370, 48, 162, 30), _melee_preset().label + " V", ["melee"], true, GOLD)
	_btn(Rect2(538, 48, 122, 30), "追砍缓冲: " + ("开N" if motion_buffer_on else "关N"), ["buffer"], motion_buffer_on, MINT)
	_btn(Rect2(666, 48, 96, 30), "Q 怒吼螺旋", ["skill", "call"], false, RED)
	_btn(Rect2(768, 48, 84, 30), "W 榴霰弹", ["skill", "shrapnel"], false, GOLD)
	_btn(Rect2(858, 48, 92, 30), "E 跳刀1200", ["skill", "blink"], false, Color("ce9cff"))
	_btn(Rect2(958, 48, 28, 30), "-", ["size", -2.0])
	_label("%.0fpx" % _hero_px(), 1012, 63, 12, IVORY, true)
	_btn(Rect2(1038, 48, 28, 30), "+", ["size", 2.0])

	var ms := _current_ms()
	var px_s := ms * sc
	var cross_w := VIEW.size.x / px_s
	_label("%.0fpx/s · 穿屏%.1fs" % [px_s, cross_w], 1172, 63, 13, GOLD, true)

	draw_rect(Rect2(0, 608, 1280, 112), SLATE)
	draw_rect(Rect2(0, 608, 1280, 2), BRASS)
	var vw_u := VIEW.size.x / sc
	var vh_u := VIEW.size.y / sc
	var pct := _hero_px() / VIEW.size.y * 100.0
	_label("方案:%s  |  %.3f px/u  |  视口 %.0f×%.0f u  |  英雄 %.0fpx(%.1f%%)  |  近战起手 %.0fu(%.0fpx) + 缓冲 %.0fu" % [
		_preset().name, sc, vw_u, vh_u, _hero_px(), pct, _melee_preset().range_u, _melee_preset().range_u * sc,
		_melee_preset().buffer_u if motion_buffer_on else 0.0
	], 640, 632, 13, GOLD, true)
	_label(_preset().note, 640, 658, 13, IVORY)
	var help := "右键点木桩或移动靶测试 90u/100u/128u/150u 近战贴身与追砍缓冲 · 按 M 让敌人追来 + 按 C 对比 3 种敌我碰撞 · 按 1~4 对比尺幅"
	_label(toast if toast_left > 0.0 else help, 640, 688, 13, MINT if toast_left > 0.0 else MIST)
