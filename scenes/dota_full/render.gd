extends Node2D
## World renderer for the complete Dota 1 (6.83d) replica map.
## Draws the three lanes, river, jungle, towers, barracks, bases, creeps, heroes,
## runes, Roshan, spell effects and fog of war from a headless-safe Sim.

const Sim = preload("res://scenes/dota_full/sim.gd")

var sim = null
var show_fog := true
var _trees: Array = []
var _seed_init := false


func bind(s) -> void:
	sim = s
	if not _seed_init:
		_seed_init = true
		var r := RandomNumberGenerator.new()
		r.seed = 683
		# Tree clusters lining the lanes and jungle borders (world coordinates).
		for i in range(420):
			var x := r.randf_range(120.0, Sim.WORLD - 120.0)
			var y := r.randf_range(120.0, Sim.WORLD - 120.0)
			var on_lane := false
			for lane in Sim.LANES.keys():
				var path: Array = Sim.LANES[lane]
				for k in range(path.size() - 1):
					var a: Vector2 = path[k]
					var b: Vector2 = path[k + 1]
					if _dist_segment(Vector2(x, y), a, b) < 300.0:
						on_lane = true
						break
			if not on_lane and absf(x - y) > 250.0:
				_trees.append({"pos": Vector2(x, y), "r": r.randf_range(32.0, 56.0),
					"tone": r.randf_range(0.0, 1.0)})


static func _dist_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(0.001, ab.length_squared()), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _draw() -> void:
	if sim == null: return
	_draw_terrain()
	_draw_trees()
	_draw_structures()
	_draw_runes()
	_draw_traps()
	_draw_units()
	_draw_effects()
	if show_fog:
		_draw_fog()


func _draw_terrain() -> void:
	var m := Sim.WORLD
	draw_rect(Rect2(0, 0, m, m), Color(0.10, 0.18, 0.13))
	# Sentinel half (bottom-left) and Scourge half (top-right)
	var poly0 := PackedVector2Array([Vector2(0, 0), Vector2(0, m), Vector2(m, m)])
	var poly1 := PackedVector2Array([Vector2(0, 0), Vector2(m, 0), Vector2(m, m)])
	draw_colored_polygon(poly0, Color(0.10, 0.20, 0.14))
	draw_colored_polygon(poly1, Color(0.20, 0.12, 0.13))
	# River (top-left to bottom-right diagonal)
	draw_line(Vector2(0, 0), Vector2(m, m), Color(0.08, 0.26, 0.34), 340.0)
	draw_line(Vector2(0, 0), Vector2(m, m), Color(0.13, 0.36, 0.45), 210.0)
	# Three lanes
	for lane in Sim.LANES.keys():
		var path: Array = Sim.LANES[lane]
		for i in range(path.size() - 1):
			var a: Vector2 = path[i]
			var b: Vector2 = path[i + 1]
			draw_line(a, b, Color(0.34, 0.29, 0.21), 320.0)
			draw_line(a, b, Color(0.42, 0.36, 0.26), 235.0)
	# Roshan pit
	draw_circle(Sim.ROSHAN_SPOT, 240.0, Color(0.18, 0.14, 0.16))
	draw_arc(Sim.ROSHAN_SPOT, 240.0, 0.0, TAU, 32, Color(0.45, 0.34, 0.24), 14.0)
	# Base glows
	for team in [0, 1]:
		var c: Color = Color(0.15, 0.55, 0.30, 0.22) if team == 0 else Color(0.65, 0.18, 0.18, 0.22)
		draw_circle(Sim.FOUNTAIN[team], 180.0, c)
		draw_circle(Sim.FOUNTAIN[team], 55.0, Color(0.45, 0.82, 1.0, 0.5) if team == 0 else Color(1.0, 0.55, 0.45, 0.5))
	# Map border
	draw_rect(Rect2(0, 0, m, m), Color(0.45, 0.38, 0.26), false, 18.0)


func _draw_trees() -> void:
	for t in _trees:
		var c := Color(0.09, 0.28, 0.12) if t.tone < 0.5 else Color(0.13, 0.34, 0.15)
		draw_circle(t.pos, float(t.r), c)
		draw_circle(t.pos + Vector2(-10.0, -13.0), float(t.r) * 0.45, Color(0.20, 0.42, 0.19))


func _draw_structures() -> void:
	for u in sim.units:
		if u.kind in ["tower", "rax", "base", "fountain"]:
			var c := Color(0.22, 0.78, 0.42) if int(u.team) == 0 else Color(0.92, 0.30, 0.28)
			if not bool(u.alive):
				draw_circle(u.pos, float(u.radius), Color(0.22, 0.20, 0.18))
				continue
			var r := float(u.radius)
			if u.kind == "tower":
				draw_rect(Rect2(u.pos.x - r, u.pos.y - r, r * 2, r * 2), c)
				draw_rect(Rect2(u.pos.x - r + 2, u.pos.y - r + 2, r * 2 - 4, r * 2 - 4), Color(0.08, 0.08, 0.08))
				draw_circle(u.pos, r * 0.45, c)
			elif u.kind == "rax":
				draw_rect(Rect2(u.pos.x - r, u.pos.y - r * 0.7, r * 2, r * 1.4), c.darkened(0.2))
			elif u.kind == "base":
				draw_circle(u.pos, r * 1.2, c.darkened(0.15))
				draw_circle(u.pos, r * 0.65, c.lightened(0.2))
			else:
				draw_circle(u.pos, r * 0.9, Color(0.55, 0.85, 1.0, 0.75))
			_draw_hp(u.pos + Vector2(0, -r - 9), 44.0, float(u.hp) / maxf(1.0, float(u.max_hp)), c)


func _draw_runes() -> void:
	for r in sim.runes:
		if r.kind != "":
			draw_circle(r.pos, 7.0, Color(1.0, 0.85, 0.25))
			draw_circle(r.pos, 3.0, Color(1.0, 1.0, 0.8))


func _draw_traps() -> void:
	for t in sim.traps:
		draw_circle(t.pos, 5.0, Color(0.9, 0.45, 0.9, 0.7))


func _draw_units() -> void:
	for u in sim.units:
		if not bool(u.alive) or u.kind in ["tower", "rax", "base", "fountain"]: continue
		if show_fog and int(u.team) >= 0 and int(u.team) != 0 and not bool(u.visible.get(0, true)):
			continue
		var c := Color(0.30, 0.85, 0.45)
		if int(u.team) == 1: c = Color(0.95, 0.35, 0.32)
		elif int(u.team) < 0: c = Color(0.95, 0.72, 0.25)
		if u.kind == "hero":
			c = c.lightened(0.2)
			if float(u.get("stealth", 0.0)) > 0.0:
				c.a = 0.35
			draw_circle(u.pos, 10.0, Color(0.05, 0.05, 0.05, 0.75))
			draw_circle(u.pos, 8.0, c)
			draw_arc(u.pos, 11.0, 0.0, TAU, 16, Color(1.0, 0.85, 0.35) if bool(u.player) else c, 1.6)
			_draw_hp(u.pos + Vector2(0, -17.0), 30.0, float(u.hp) / maxf(1.0, float(u.max_hp)), c)
			draw_string(ThemeDB.fallback_font, u.pos + Vector2(-18, 21), str(u.name) + " " + str(u.level),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.95, 0.95, 0.88))
		elif u.kind == "creep":
			draw_circle(u.pos, 5.5, c)
			_draw_hp(u.pos + Vector2(0, -10.0), 16.0, float(u.hp) / maxf(1.0, float(u.max_hp)), c)
		elif u.kind == "neutral" or u.kind == "roshan":
			var rr := 12.0 if u.kind == "roshan" else 7.0
			draw_circle(u.pos, rr, c)
			_draw_hp(u.pos + Vector2(0, -rr - 5.0), 24.0 if u.kind == "roshan" else 16.0,
				float(u.hp) / maxf(1.0, float(u.max_hp)), c)
		elif u.kind == "courier":
			draw_circle(u.pos, 4.0, Color(1.0, 0.85, 0.45))
		else:
			draw_circle(u.pos, 5.0, c.darkened(0.1))
	if bool(sim.roshan.get("alive", true)) and not sim.units.has(sim.roshan):
		pass


func _draw_hp(pos: Vector2, width: float, ratio: float, color: Color) -> void:
	var w := maxf(0.0, minf(1.0, ratio))
	draw_rect(Rect2(pos.x - width * 0.5 - 1, pos.y - 1, width + 2, 5), Color(0.04, 0.04, 0.04))
	draw_rect(Rect2(pos.x - width * 0.5, pos.y, width * w, 3), color)


func _draw_effects() -> void:
	for e in sim.effects:
		var a := clampf(float(e.life) / 0.6, 0.0, 1.0)
		var c := Color(0.9, 0.75, 0.35, a * 0.7)
		match str(e.kind):
			"warn": c = Color(1.0, 0.35, 0.2, a * 0.8)
			"stun": c = Color(1.0, 0.95, 0.4, a)
			"field": c = Color(0.45, 0.8, 1.0, a * 0.8)
			"death": c = Color(0.8, 0.2, 0.2, a * 0.5)
			"blink": c = Color(0.7, 0.55, 1.0, a * 0.8)
			"helix": c = Color(1.0, 0.55, 0.2, a)
			_ : c = Color(1.0, 0.85, 0.45, a * 0.5)
		draw_arc(e.pos, maxf(6.0, float(e.radius)), 0.0, TAU, 24, c, 2.0)
		if str(e.kind) in ["spell", "field", "warn", "helix"]:
			draw_circle(e.pos, maxf(4.0, float(e.radius) * 0.25), Color(c.r, c.g, c.b, a * 0.18))


func _draw_fog() -> void:
	# Enemy heroes are hidden when outside any friendly unit's sight; mark their
	# last known region lightly instead of drawing the whole map fog.
	var h: Dictionary = sim.player_hero
	if h.is_empty() or not bool(h.alive): return
	var sight: float = (h.sight_night if sim.night_left > 0.0 or fmod(sim.clock, 360.0) >= 240.0 else h.sight_day) / Sim.SCALE
	draw_arc(h.pos, sight, 0.0, TAU, 48, Color(0.75, 0.9, 0.75, 0.16), 6.0)
