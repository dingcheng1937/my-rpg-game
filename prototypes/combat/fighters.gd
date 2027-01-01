extends Node2D
## Combat animation is sampled from facing, distance, windup and release.
## No animation callback can deal damage or change the attack clock.

const SKINS := [
	[
		preload("res://Sprites/Actor/Characters/Hunter/SeparateAnim/Idle.png"),
		preload("res://Sprites/Actor/Characters/Hunter/SeparateAnim/Walk.png"),
		preload("res://Sprites/Actor/Characters/Hunter/SeparateAnim/Attack.png"),
	],
	[
		preload("res://Sprites/Hunt/Guard/Idle.png"),
		preload("res://Sprites/Hunt/Guard/Walk.png"),
		preload("res://Sprites/Hunt/Guard/Attack.png"),
	],
	[
		preload("res://Sprites/Actor/Characters/KnightGold/SeparateAnim/Idle.png"),
		preload("res://Sprites/Actor/Characters/KnightGold/SeparateAnim/Walk.png"),
		preload("res://Sprites/Actor/Characters/KnightGold/SeparateAnim/Attack.png"),
	],
	[
		preload("res://Sprites/Actor/Characters/DemonRed/SeparateAnim/Idle.png"),
		preload("res://Sprites/Actor/Characters/DemonRed/SeparateAnim/Walk.png"),
		preload("res://Sprites/Actor/Characters/DemonRed/SeparateAnim/Attack.png"),
	],
]
const FLAGS := [preload("res://Sprites/Backgrounds/Animated/Flag/FlagBlue16x16.png"),
	preload("res://Sprites/Backgrounds/Animated/Flag/FlagRed16x16.png")]
const FX := [preload("res://Audio/Sounds/Whoosh & Slash/Launch.wav"),
	preload("res://Audio/Sounds/Whoosh & Slash/Slash.wav"),
	preload("res://Audio/Sounds/Hit & Impact/Impact4.wav")]
const INK := Color("112634")
const MINT := Color("65ffcc")
const IVORY := Color("fff6cf")
const AMBER := Color("ffce61")
const RED := Color("ff7054")
var game
var _time := 0.0
var _markers: Array[Dictionary] = []
var _voices: Array[AudioStreamPlayer] = []


func _ready() -> void:
	if DisplayServer.get_name() == "headless": return
	for i in FX.size():
		var voice := AudioStreamPlayer.new()
		voice.stream = FX[i]
		voice.max_polyphony = 4
		voice.volume_db = [-3, -12, -15][i]
		add_child(voice)
		_voices.append(voice)


func reset() -> void:
	_markers.clear()
	for voice in _voices: voice.stop()


func _sound(index: int) -> void:
	if not game.muted and not _voices.is_empty(): _voices[index].play()


func _effect(kind: String, point: Vector2, tint: Color, duration: float, text := "") -> void:
	_markers.append({"kind": kind, "point": point, "tint": tint, "life": duration, "age": 0.0, "text": text})


func release(u: Dictionary) -> void:
	_sound(0 if u.bow else 1)
	if u.team == 0:
		_effect("pulse", u.pos, MINT, 0.25)


func hit(victim: Dictionary, amount: float) -> void:
	_sound(2)
	var p: Vector2 = victim.pos - Vector2(0, 31)
	_effect("hit", p, AMBER if victim.team == 1 else RED, 0.53, "−%d" % int(amount))


func cancel(u: Dictionary) -> void:
	_effect("text", u.pos - Vector2(0, 29), Color("ff9d83"), 0.45, "取消")


func mark(pos: Vector2) -> void:
	_effect("mark", pos, RED, 0.42)


func confirm(appended: bool, attacking: bool) -> void:
	var center := Vector2.ZERO
	for i in game.selected:
		var plans: Array = game.battle.queue.plans_for(i)
		center += game.battle.units[i].goal if plans.is_empty() else plans.back().point
	_effect("mark", center / game.selected.size(), RED if attacking else (AMBER if appended else MINT), 0.4)


func _process(dt: float) -> void:
	_time += dt
	for i in range(_markers.size() - 1, -1, -1):
		var m := _markers[i]
		m.age += dt
		if m.age >= m.life: _markers.remove_at(i)
	queue_redraw()


func _ring(p: Vector2, radius: float, tint: Color, thick := 2.0) -> void:
	draw_set_transform(p.round(), 0, Vector2(1, 0.51))
	draw_circle(Vector2.ZERO, radius, Color(INK, tint.a), false, thick + 3)
	draw_circle(Vector2.ZERO, radius, tint, false, thick)
	draw_set_transform(Vector2.ZERO)


func _line(a: Vector2, b: Vector2, tint: Color, width: float) -> void:
	draw_line(a.round(), b.round(), INK, width + 3)
	draw_line(a.round(), b.round(), tint, width)


func _label(p: Vector2, text: String, tint: Color, size: int) -> void:
	var font: Font = game.hud._bold
	var at := p.round() - Vector2(70, 0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 140, size, 5, Color(INK, tint.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 140, size, tint)


func _effects(underfoot: bool, occupied: Array[Rect2]) -> void:
	for m in _markers:
		if (m.kind in ["mark", "pulse"]) != underfoot: continue
		var t: float = m.age / m.life
		var p: Vector2 = m.point
		var tint := Color(m.tint, minf(1, (1 - t) * 3))
		match m.kind:
			"pulse": _ring(p, 23 + 11 * t, Color(tint, 1 - t), 2)
			"mark":
				for i in 4:
					var d := Vector2.from_angle(i * TAU / 4)
					var c := p + d * (13 + 22 * pow(1 - t, 2))
					var v := PackedVector2Array([c + d.rotated(-0.85) * 10, c, c + d.rotated(0.85) * 10])
					draw_polyline(v, Color(INK, tint.a), 6)
					draw_polyline(v, tint, 3)
			"hit", "text":
				if m.kind == "hit" and t < 0.4:
					for i in 7:
						var d := Vector2.from_angle(i * TAU / 7 + 0.32)
						var tail := p + d * (4 + 90 * t)
						draw_line(tail, tail + d * (14 - 31 * t), IVORY if i % 2 else tint, 3)
				var at := p + Vector2(0, -68 - 28 * t)
				var area := Rect2(at - Vector2(22, 20), Vector2(44, 23))
				for i in 12:
					if not occupied.any(func(box): return area.intersects(box)): break
					area.position.y -= area.size.y
				occupied.append(area)
				_label(area.position + Vector2(22, 20), m.text, tint, 17)


func _post(p: Vector2, flash: float) -> void:
	# Cross-braced wooden stand with a laminated, painted target.
	for side in [-1, 1]:
		_line(p + Vector2(16 * side, 0), p + Vector2(6 * side, -36), Color("85502f"), 7)
	_line(p + Vector2(-16, -11), p + Vector2(16, -11), Color("ad7042"), 4)
	var center := p + Vector2(0, -38 + (2 if flash > 0.06 else 0))
	draw_circle(center + Vector2(0, 3), 27, INK)
	draw_circle(center, 27, INK)
	draw_circle(center, 25, Color("99532e"))
	for i in 20:
		var n := Vector2.from_angle(TAU * i / 20)
		draw_line(center + n * 21, center + n * 25, Color("e8ad54"), 4)
	for i in 5:
		var tint: Color = [Color("fce6ac"), Color("c54734"), Color("fff2c7"), Color("da4b31"), AMBER][i]
		draw_circle(center, 21 - 4.5 * i, tint.lightened(flash * 3.0))


func _arrow(p: Vector2, dir: Vector2, length: float) -> void:
	var end := p - dir * length
	var side := dir.orthogonal()
	_line(end, p - dir * 3, AMBER, 2)
	var head := PackedVector2Array([p + dir * 4, p - dir * 6 + side * 4, p - dir * 6 - side * 4])
	draw_colored_polygon(head, IVORY)
	draw_polyline(head + PackedVector2Array([head[0]]), INK, 1.5)
	for s in [-1, 1]:
		draw_line(end + dir * 4, end - dir * 2 + side * 3 * s, MINT, 2)


func _weapon(u: Dictionary, p: Vector2) -> void:
	var dir: Vector2 = u.dir
	var wind := maxf(0.0, u.windup)
	var follow := clampf(u.swing / 0.16, 0, 1)
	var hand := p + Vector2(0, -19) + dir * 13
	if u.bow:
		var n := dir.orthogonal()
		var grip := hand + dir * (14 + 3 * wind)
		var draw := grip - dir * (7 + 18 * wind)
		for side: int in [-1, 1]:
			var bend := grip + n * 11 * side - dir * 2
			var tip := grip + n * 20 * side - dir * 9
			draw_line(tip, draw, Color("ecdba8"), 1.5)
			_line(grip, bend, Color("ffb452"), 3)
			_line(bend, tip, Color("e38738"), 3)
			draw_rect(Rect2(tip - Vector2(2, 2), Vector2(4, 4)), IVORY)
		if wind > 0: _arrow(draw + dir * 32, dir, 32)
	else:
		var angle := -0.86 - 0.62 * wind
		if follow > 0.0:
			angle = 0.94 - 1.26 * follow
			var edge := RED if u.team == 1 else AMBER
			for i in 4:
				var fraction := 0.25 * i
				draw_arc(p - Vector2(0, 17), 43 + i * 2, dir.angle() + angle - 1.46,
					dir.angle() + angle, 12, Color(edge.lerp(IVORY, fraction), follow), 3)
		var blade := dir.rotated(angle)
		var normal := blade.orthogonal()
		var guard := hand + blade * 4
		_line(guard - blade * 9, guard, Color("9d533c"), 4)
		_line(guard, hand + blade * 30, Color("d6ebea") if u.team == 0 else Color("ffc19a"), 5)
		draw_line(guard + normal, hand + blade * 31 + normal, IVORY, 2)
		_line(guard - normal * 7, guard + normal * 7, AMBER, 3)


func _skin(u: Dictionary, motion: int) -> Texture2D:
	var role := 0 if u.bow else (3 if u.team == 1 else (2 if u.id == 2 else 1))
	return SKINS[role][motion]


func _body(u: Dictionary, p: Vector2) -> void:
	var dir: Vector2 = u.dir
	var col := 0 if dir.y >= 0 else 1
	if absf(dir.x) > absf(dir.y): col = 3 if dir.x > 0 else 2
	var motion := 2 if u.windup > 0 or u.swing > 0 else int(u.walking)
	var row := int(u.distance / 15.0) % 4 if motion == 1 else 0
	var skin := _skin(u, motion)
	var lean: Vector2 = dir * (u.swing * 36 - maxf(0, u.windup) * 4 - u.flash * 27)
	var at := p + lean.round()
	if motion == 0: at.y -= roundf(sin(_time * 3.2 + u.id))
	if col == 1: _weapon(u, at)
	var size := 48 if game.battle.party == 3 else 56
	var rect := Rect2(at - Vector2(size * 0.5, size - 2), Vector2(size, size))
	var region := Rect2(col * 16, row * 16, 16, 16)
	for offset in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_texture_rect_region(skin, Rect2(rect.position + offset, rect.size), region, INK)
	var light: float = 1.0 + u.flash * 14
	draw_texture_rect_region(skin, rect, region, Color(light, light, light))
	if col != 1: _weapon(u, at)


func _fighter(u: Dictionary, active: bool, hover: bool, targeted: bool) -> void:
	var p: Vector2 = u.pos.round()
	if u.hp <= 0:
		if u.fallen < 0.48:
			for i in 9:
				var d := Vector2.from_angle(i * TAU / 9)
				draw_rect(Rect2(p + d * u.fallen * 78 - Vector2(0, 18), Vector2(6, 6)), Color(AMBER, 1 - u.fallen * 2))
		return
	draw_set_transform(p, 0, Vector2(1, 0.47))
	draw_circle(Vector2.ZERO, 23, Color("142d3696"))
	draw_set_transform(Vector2.ZERO)
	var tint := MINT if u.team == 0 else RED
	if active or hover or targeted or u.team != 0:
		_ring(p, 24, IVORY if hover else tint, 3 if active or targeted else 1.5)
	if active:
		var tip: Vector2 = p + u.dir * Vector2(32, 20)
		var flank: Vector2 = u.dir.orthogonal() * 5
		var triangle := PackedVector2Array([tip + u.dir * 6, tip - u.dir * 3 + flank, tip - u.dir * 3 - flank])
		draw_colored_polygon(triangle, tint)
		draw_polyline(triangle + PackedVector2Array([triangle[0]]), INK, 1.5)
	if u.dummy: _post(p, u.flash)
	else: _body(u, p)


func _bar_at(u: Dictionary, used: Array[Rect2]) -> Vector2:
	var p: Vector2 = u.pos.round()
	if game.battle.party == 1: return p + Vector2(0, -76 if u.dummy else -64)
	# In the scrum, tuck the strip below the feet if it would cover a face.
	var side := -1 if u.team == 0 else 1
	for offset in [Vector2(0, -56), Vector2(0, 16), Vector2(side * 46, -44), Vector2(side * 46, 8)]:
		var at: Vector2 = p + offset
		var bounds := Rect2(at - Vector2(23, 3), Vector2(46, 15))
		if used.any(func(r): return bounds.intersects(r)): continue
		used.append(bounds)
		if offset.x != 0: draw_line(p + Vector2(side * 19, -15), at, Color(INK, 0.8), 1.5)
		return at
	return p + Vector2(0, -56)


func _gauge(u: Dictionary, bar: Vector2, hover: bool, targeted: bool) -> void:
	var tint := MINT if u.team == 0 else RED
	var w := 40 if game.battle.party == 3 else (76 if u.dummy else 58)
	draw_rect(Rect2(bar.x - w * 0.5 - 2, bar.y - 2, w + 4, 11), INK)
	draw_rect(Rect2(bar.x - w * 0.5, bar.y, w, 7), Color("613b38"))
	draw_rect(Rect2(bar.x - w * 0.5, bar.y, roundf(w * u.hp / u.max_hp), 7), IVORY if u.flash > 0.08 else tint)
	if u.windup > 0.0:
		draw_rect(Rect2(bar.x - w * 0.5 - 2, bar.y + 8, w + 4, 6), INK)
		draw_rect(Rect2(bar.x - w * 0.5, bar.y + 9, w * u.windup, 3), AMBER)
	if targeted:
		var top := bar - Vector2(0, 11 + roundf(2 * sin(7 * _time)))
		var arrow := PackedVector2Array([top - Vector2(8, 6), top + Vector2(8, -6), top + Vector2(0, 4)])
		draw_colored_polygon(arrow, RED)
		draw_polyline(arrow + PackedVector2Array([arrow[0]]), INK, 2)
	if hover and not targeted: _label(bar - Vector2(0, 18), "%s  %d" % [u.name, u.hp], IVORY, 14)


func _orders(u: Dictionary, primary: bool) -> void:
	if u.order == "idle": return
	var color := AMBER if u.intent == "attack_move" else MINT
	var last: Vector2 = u.pos
	for point in u.path:
		if primary:
			draw_dashed_line(last, point, Color(INK, 0.62), 4, 7)
			draw_dashed_line(last, point, color, 2, 7)
		last = point
	if not u.path.is_empty() and u.target < 0: _ring(u.goal, 9, color)
	for plan in game.battle.queue.plans_for(u.id):
		if primary: draw_dashed_line(last, plan.point, AMBER, 2, 5)
		_ring(plan.point, 8, AMBER)
		last = plan.point


func _draw() -> void:
	if not game: return
	var battle = game.battle
	for i in 2:
		for s in [-1, 1]:
			var p := Vector2(896 + (2 * i - 1) * 378, 544 + 154 * s)
			draw_texture_rect_region(FLAGS[i], Rect2(p - Vector2(18, 62), Vector2(64, 64)),
				Rect2(int(_time * 7) % 4 * 16, 0, 16, 16))
	var targets: Array[int] = []
	for i in game.selected:
		var u: Dictionary = battle.units[i]
		if game.aiming:
			draw_circle(u.pos, u.stats.reach, Color(MINT, 0.06))
			draw_circle(u.pos, u.stats.reach, Color(INK, 0.6), false, 3)
			draw_circle(u.pos, u.stats.reach, Color(MINT, 0.85), false, 1.5)
		_orders(u, i == game.selected.front())
		if u.target >= 0: targets.append(u.target)
	var hover := -1
	if not game.hud.covers(game.pointer):
		hover = game.enemy_at(game.cursor())
		if hover == -1: hover = game.pick(game.cursor())
	var ordered: Array = battle.units.duplicate()
	ordered.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	var preview: bool = game.boxing and game.box().size.length() * game.zoom >= 6.0
	var used: Array[Rect2] = []
	_effects(true, used)
	for u in ordered:
		var active: bool = u.id in game.selected
		if preview: active = (game.extending and active) or game.in_box(u)
		_fighter(u, active, not preview and hover == u.id, u.id in targets)
		if u.hp > 0: used.append(Rect2(u.pos - Vector2(18, 43), Vector2(36, 48)))
	for u in ordered:
		if u.hp > 0: _gauge(u, _bar_at(u, used), not preview and hover == u.id, u.id in targets)
	for arrow in battle.arrows:
		var remaining: float = arrow.pos.distance_to(battle.units[arrow.target].pos)
		var p: Vector2 = arrow.pos + arrow.dir * minf(54, 0.4 * remaining) - Vector2(0, 24)
		draw_line(p - arrow.dir * 46, p, Color(IVORY, 0.7), 3)
		_arrow(p, arrow.dir, 29)
	_effects(false, used)
	if game.boxing:
		var bounds: Rect2 = game.box()
		draw_rect(bounds, Color(MINT, 0.16))
		draw_rect(bounds, INK, false, 3.0 / game.zoom)
		draw_rect(bounds, MINT, false, 1.5 / game.zoom)
	elif game.aiming and not game.hud.covers(game.pointer):
		var p: Vector2 = game.cursor()
		draw_circle(p, 12, RED, false, 2)
		for i in 4:
			var d := Vector2.from_angle(i * PI * 0.5)
			_line(p + d * 8, p + d * 17, RED, 2)
