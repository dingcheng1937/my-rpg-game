extends "res://prototypes/combat/fighters.gd"

const Arena = preload("res://prototypes/skills/arena.gd")
const Glyph = preload("res://prototypes/skills/glyphs.gd")
const SAMPLES := [
	preload("res://Audio/Sounds/Whoosh & Slash/Whoosh.wav"),
	preload("res://Audio/Sounds/Hit & Impact/Hit6.wav"),
	preload("res://Audio/Sounds/Magic & Skill/Magic2.wav"),
	preload("res://Audio/Sounds/Magic & Skill/Spirit.wav")]
const PURPLE := Color("c797ff")


func _ready() -> void:
	super._ready()
	if DisplayServer.get_name() == "headless": return
	for sample in SAMPLES:
		var voice := AudioStreamPlayer.new()
		voice.stream = sample
		voice.volume_db = -10
		add_child(voice)
		_voices.append(voice)


func cancel(u: Dictionary) -> void:
	_effect("text", u.pos - Vector2(0, 29), Color("ff9d83"), 0.45, "普攻取消")


func spell_effect(kind: String, at: Vector2) -> void:
	match kind:
		"throw": _sound(FX.size())
		"catch":
			_sound(FX.size() + 1)
			_effect("burst", at, AMBER, 0.26)
		"land": _effect("pulse", at, AMBER, 0.32)
		"depart", "arrive":
			if kind == "arrive":
				_sound(FX.size() + 2)
			else:
				_effect("trail", at, MINT, 0.24)
				_markers.back().end = game.arena.units[0].pos
			_effect("rift", at, MINT, 0.36)
		"well": _sound(FX.size() + 3)
		"close":
			if not _voices.is_empty(): _voices.back().stop()
			_effect("burst", at, PURPLE, 0.32)


func _body(u: Dictionary, p: Vector2) -> void:
	var b: Arena = game.arena
	if u.id != 0 or (b.casting == -1 and b.well_left <= 0):
		super._body(u, p)
		return
	# Use the attack sprite without advancing the archer's actual windup.
	var pose := u.duplicate()
	pose.windup = 1.0 if b.casting == -1 else 1.0 - b.cast_left / Arena.WINDUP[b.casting]
	super._body(pose, p)


func _weapon(u: Dictionary, p: Vector2) -> void:
	var b: Arena = game.arena
	if u.id != 0 or (b.casting == -1 and b.well_left <= 0):
		super._weapon(u, p)
		return
	var hand: Vector2 = p + u.dir * 22 - Vector2(0, 20)
	if b.casting == Arena.Spell.HOOK:
		Glyph.hook(self, hand, u.dir.angle(), 0.82)
	else:
		var tint := PURPLE if b.casting != Arena.Spell.BLINK else MINT
		draw_circle(hand, 11, Color(tint, 0.32))
		draw_circle(hand, 7, tint)
		draw_circle(hand, 4, IVORY)


func _effects(underfoot: bool, occupied: Array[Rect2]) -> void:
	var b: Arena = game.arena
	if underfoot:
		if b.well_left > 0: _vortex(b.well_center)
		if game.pointing != -1 and not game.hud.covers(game.pointer):
			_preview(b, game.pointing, game.aim_point())
		elif b.casting != -1:
			_preview(b, b.casting, b.aim)
		if not b.hook.is_empty(): _chain(b.hook)
		for m in _markers:
			if m.kind == "burst" or m.kind == "rift": _burst(m)
			if m.kind == "trail": _afterglow(m)
	else:
		if b.casting != -1 or b.well_left > 0:
			var i := b.casting if b.casting != -1 else Arena.Spell.WELL
			var part: float = b.well_left / Arena.CHANNEL if b.well_left > 0 else 1 - b.cast_left / Arena.WINDUP[i]
			var p: Vector2 = b.units[0].pos - Vector2(0, 16)
			draw_arc(p, 34, -PI / 2, -PI / 2 + TAU * part, 40, INK, 6)
			draw_arc(p, 34, -PI / 2, -PI / 2 + TAU * part, 40, Glyph.COLORS[i], 3)
		if b.hook.get("victim", -1) != -1:
			var at: Vector2 = b.hook.pos - Vector2(0, 15)
			draw_arc(at, 25, -0.3, PI + 0.3, 16, INK, 6)
			draw_arc(at, 25, -0.3, PI + 0.3, 16, AMBER, 3)
			Glyph.hook(self, at + b.hook.dir * 15, b.hook.dir.angle(), 0.75)
	super._effects(underfoot, occupied)


func _preview(b: Arena, slot: int, point: Vector2) -> void:
	var origin: Vector2 = b.units[0].pos
	var tint: Color = Glyph.COLORS[slot]
	var reach: float = Arena.REACH[slot]
	if slot == Arena.Spell.HOOK:
		var dir := origin.direction_to(point)
		if dir.is_zero_approx(): return
		var tip := origin + dir * reach
		var side := dir.orthogonal() * Arena.CATCH
		draw_line(origin, tip, Color(tint, 0.16), Arena.CATCH * 2)
		for s in [-1, 1]:
			draw_line(origin + s * side, tip + s * side, Color(INK, 0.52), 3)
			draw_line(origin + s * side, tip + s * side, tint, 1)
		draw_dashed_line(origin, tip, Color(INK, 0.8), 3, 9)
		draw_dashed_line(origin, tip, IVORY, 1.4, 9)
		Glyph.hook(self, tip, dir.angle())
		var first := b.first_contact(origin, tip)
		if first != -1: _ring(b.units[first].pos, 32, AMBER if first >= b.party else MINT, 3)
	else:
		var end := b.blink_end(point) if slot == Arena.Spell.BLINK else b.well_end(point)
		var radius := 23.0 if slot == Arena.Spell.BLINK else Arena.RADIUS
		draw_circle(origin, reach, Color(INK, 0.5), false, 3)
		draw_circle(origin, reach, Color(tint, 0.8), false, 1.5)
		draw_dashed_line(origin, end, INK, 3, 6)
		draw_dashed_line(origin, end, tint, 1, 6)
		draw_circle(end, radius, Color(tint, 0.22))
		draw_circle(end, radius, INK, false, 4)
		draw_circle(end, radius, tint, false, 2)
		for i in 4:
			var d := Vector2.from_angle(i * PI / 2)
			_line(end + d * 5, end + d * 14, tint, 2)


func _chain(h: Dictionary) -> void:
	var a: Vector2 = h.origin - Vector2(0, 18)
	var tip: Vector2 = h.pos - Vector2(0, 18)
	var dir := a.direction_to(tip)
	var length := a.distance_to(tip)
	if length < 1: return
	# Alternating flat and edge-on links keep their size as the line retracts.
	draw_line(a + Vector2.DOWN * 15, tip + Vector2.DOWN * 15, Color(INK, 0.21), 5)
	draw_line(a, tip, INK, 6)
	draw_line(a, tip, Color("a36d39"), 3)
	for i in int(length / 16):
		var c := tip - dir * (i * 16 + 10)
		draw_set_transform(c.round(), dir.angle())
		draw_rect(Rect2(-6,-4,12,8), INK)
		draw_rect(Rect2(-5,-3,10,6), AMBER if h.back else Color("ffda8d"), false, 2)
		draw_line(Vector2(-4,-3), Vector2(3,-3), IVORY, 1)
	draw_set_transform(Vector2.ZERO)
	if h.victim == -1:
		Glyph.hook(self, tip, dir.angle(), 1.15)
		for i in [-1, 1]:
			var tail: Vector2 = tip + dir.orthogonal() * i * 14
			draw_line(tail, tail - dir * 32, Color(IVORY, 0.7), 2)


func _vortex(p: Vector2) -> void:
	var turn := _time * 3.2
	draw_circle(p, Arena.RADIUS, Color("3016509e"))
	for i in 9:
		draw_circle(p, 118 - 10 * i, Color("24184830"))
	for i in 6:
		var trail := PackedVector2Array()
		for j in 32:
			var f := j / 31.0
			var angle := turn + i * TAU / 6 - f * 2.8
			trail.append(p + Vector2.from_angle(angle) * (23 + 103 * f))
		draw_polyline(trail, Color("8543d0aa"), 11)
		draw_polyline(trail, Color("edc6ffbd"), 2)
		draw_arc(p, Arena.RADIUS, turn + i * TAU / 6, turn + i * TAU / 6 + 0.72, 15, PURPLE, 3)
	for i in 45:
		var t := fmod(i * 0.37 + _time * 0.8, 1.0)
		var at := p + Vector2.from_angle(i * 2.4 + t * 3.0) * (132 - t * 101)
		draw_rect(Rect2(at, Vector2(3,3)), IVORY if i % 3 else PURPLE)
	draw_circle(p, 29, Color("140c29"))
	draw_circle(p, 29, Color("eedfff"), false, 2)


func _afterglow(m: Dictionary) -> void:
	var t: float = m.age / m.life
	var side: Vector2 = m.point.direction_to(m.end).orthogonal()
	for i in 5:
		var offset := side * (i - 2) * (5 + 9 * t) - Vector2(0, 19)
		var a: Vector2 = m.point.lerp(m.end, t * 0.6 + i * 0.04) + offset
		var z: Vector2 = m.point.lerp(m.end, 1 - i * 0.04) + offset
		draw_line(a, z, Color(INK, (1 - t) * 0.28), 5)
		draw_line(a, z, Color(MINT if i % 2 else IVORY, (1 - t) * 0.9), 2)


func _burst(m: Dictionary) -> void:
	var t: float = m.age / m.life
	var c := Color(m.tint, 1.0 - t)
	_ring(m.point, 14 + 38 * t, c)
	for i in 12:
		var d := Vector2.from_angle(i * TAU / 12)
		var pos: Vector2 = m.point + d * (14 + 32 * t) - Vector2(0, 19)
		var ray := Vector2.UP * (22 + 11 * (i % 3)) if m.kind == "rift" else d * 22
		draw_line(pos + ray * t, pos + ray, c, 4)
		draw_line(pos + ray * t, pos + ray, Color(IVORY, 1 - t), 1)
