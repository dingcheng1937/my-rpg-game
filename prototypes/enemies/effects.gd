extends "res://prototypes/skills/effects.gd"
## Warning bounds are drawn in world space from the same fixed endpoints
## and radii as the simulation. Only the progress and ornaments animate.

const Field = preload("res://prototypes/enemies/encounter.gd")
const HOOD := [
	preload("res://Sprites/Actor/Characters/NinjaRed/SeparateAnim/Idle.png"),
	preload("res://Sprites/Actor/Characters/NinjaRed/SeparateAnim/Walk.png"),
	preload("res://Sprites/Actor/Characters/NinjaRed/SeparateAnim/Attack.png")
]
const SCARLET := Color("ff5749")
const ORANGE := Color("ffab36")
const EDGE := Color("57222a")
const FLETCHING := [Vector2.ZERO, Vector2(-43, 12), Vector2(42, -16), Vector2(-16, -44), Vector2(24, 46)]
var _alarm: AudioStreamPlayer


func _ready() -> void:
	super._ready()
	if DisplayServer.get_name() == "headless": return
	_alarm = AudioStreamPlayer.new()
	_alarm.stream = preload("res://Audio/Sounds/Whoosh & Slash/Sword2.wav")
	_alarm.volume_db = -12
	add_child(_alarm)


func reset() -> void:
	super.reset()
	if _alarm: _alarm.stop()


func spell_effect(kind: String, at: Vector2) -> void:
	match kind:
		"brace", "aim":
			if _alarm and not game.muted:
				_alarm.pitch_scale = 0.78 if kind == "brace" else 1.26
				_alarm.play()
		"rush": _sound(FX.size())
		"loose": _sound(0)
		"rain":
			_sound(2)
			_effect("rain", at, ORANGE, 0.42)
		"broken", "evaded":
			var broken := kind == "broken"
			_effect("text", at, AMBER if broken else MINT, 0.80, "打断" if broken else "避开")
			_effect("burst", at, AMBER if broken else MINT, 0.28)
		_: super.spell_effect(kind, at)


func _skin(u: Dictionary, motion: int) -> Texture2D:
	if u.team == 1 and u.bow: return HOOD[motion]
	return super._skin(u, motion)


func _body(u: Dictionary, p: Vector2) -> void:
	if u.team == 1 and u.tell > 0:
		var pose := u.duplicate()
		pose.windup = 1.0 - u.tell / (Field.DRAW_TIME if u.bow else Field.RUSH_TIME)
		super._body(pose, p)
	else:
		super._body(u, p)


func _bar_at(u: Dictionary, used: Array[Rect2]) -> Vector2:
	# Reserve the whole countdown, target marker and health strip together.
	# Otherwise the back-row archer's warning can cover its own face.
	if game.battle.party > 1 and u.team == 1 and u.tell > 0:
		for offset in [Vector2(0, -58), Vector2(78, -4), Vector2(-78, -4), Vector2(0, 60)]:
			var at: Vector2 = u.pos.round() + offset
			var box := Rect2(at - Vector2(42, 50), Vector2(84, 62))
			if used.any(func(r): return box.intersects(r)): continue
			used.append(box)
			if offset.x != 0:
				draw_line(u.pos + Vector2(signf(offset.x) * 20, -15), at, Color(INK, 0.8), 1.5)
			return at
	return super._bar_at(u, used)


func _gauge(u: Dictionary, bar: Vector2, hover: bool, targeted: bool) -> void:
	var warning: bool = u.team == 1 and u.tell > 0
	var below: bool = bar.y >= u.pos.y and bar.y < u.pos.y + 30
	super._gauge(u, bar, hover and not warning and not below, targeted and not below)
	if below and targeted:
		var flag := bar + Vector2(0, 15)
		draw_colored_polygon(PackedVector2Array([flag + Vector2(-7, 7), flag, flag + Vector2(7, 7)]), RED)
	if not warning: return
	var p := bar - Vector2(0, 36 if targeted else 21)
	if below: p = bar + Vector2(0, 38)
	var tint := ORANGE if u.bow else SCARLET
	var label := "%s %.1f" % ["箭雨" if u.bow else "冲锋", ceilf(u.tell * 10.0) / 10.0]
	draw_rect(Rect2(p - Vector2(39, 12), Vector2(78, 24)), INK)
	draw_rect(Rect2(p - Vector2(38, 11), Vector2(4, 22)), tint)
	_label(p + Vector2(2, 6), label, IVORY, 15)


func _effects(underfoot: bool, occupied: Array[Rect2]) -> void:
	var b: Field = game.arena
	if underfoot:
		var left := b.flank_remaining()
		if left > 0:
			for i in Field.NORTH.size():
				_incoming(Field.NORTH[i], "冲锋兵" if i == 0 else "游弓手", left)
		for i in range(b.party, b.units.size()):
			var u := b.units[i]
			if u.tell <= 0 and not u.rushing: continue
			if u.bow: _target(u.lock, (u.tell + Field.FLIGHT) / (Field.DRAW_TIME + Field.FLIGHT))
			else: _lane(u)
		if not b.volley.is_empty(): _target(b.volley.to, b.volley.left / (Field.DRAW_TIME + Field.FLIGHT))
		for m in _markers:
			if m.kind == "rain": _landed(m)
	elif not b.volley.is_empty():
		_arrows_in_flight(b.volley)
	super._effects(underfoot, occupied)


func _incoming(p: Vector2, label: String, left: float) -> void:
	# Hollow beacons mark the entries, not units or a damage radius.
	var tint := AMBER if left > 1 else SCARLET
	var bounce := roundf(sin(_time * (5 if left > 1 else 10)) * 3)
	draw_set_transform(p, 0, Vector2(1, 0.48))
	draw_circle(Vector2.ZERO, 28, Color(INK, 0.42))
	for i in 4:
		var angle := i * PI / 2
		draw_arc(Vector2.ZERO, 28, angle + 0.15, angle + 1.42, 12, INK, 7)
		draw_arc(Vector2.ZERO, 28, angle + 0.15, angle + 1.42, 12, tint, 3)
	draw_set_transform(Vector2.ZERO)
	for i in 2:
		var tip := p + Vector2(0, bounce - 9 - 11 * i)
		var arrow := PackedVector2Array([tip - Vector2(11, 7), tip, tip + Vector2(11, -7)])
		draw_polyline(arrow, INK, 8)
		draw_polyline(arrow, tint, 4)
	_label(p - Vector2(0, 40), label, IVORY, 15)


func _lane(u: Dictionary) -> void:
	var a: Vector2 = u.pos
	var end: Vector2 = u.lock
	var d: Vector2 = u.dir
	var n := d.orthogonal()
	var radius := Field.RUSH_WIDTH
	var progress: float = 1.0 - u.tell / Field.RUSH_TIME
	var shape := PackedVector2Array()
	for i in 13: shape.append(end + d.rotated(-PI / 2 + PI * i / 12) * radius)
	for i in 13: shape.append(a + d.rotated(PI / 2 + PI * i / 12) * radius)
	draw_colored_polygon(shape, Color("b12033", 0.32 + 0.2 * progress))
	shape.append(shape[0])
	draw_polyline(shape, EDGE, 5)
	draw_polyline(shape, SCARLET, 2.5)
	for s in [-1, 1]:
		var side: Vector2 = n * (radius - 4) * s
		draw_line(a + side, a.lerp(end, progress) + side, IVORY, 3)
	for i in range(36, int(a.distance_to(end)), 48):
		var p := a + d * i
		var chevron := PackedVector2Array([p - n * 12, p + d * 12, p + n * 12])
		draw_polyline(chevron, EDGE, 7)
		draw_polyline(chevron, IVORY if i < a.distance_to(end) * progress else SCARLET, 3)
	if u.rushing:
		for i in 7:
			var p := a + n * (i * 6 - 18) - Vector2(0, 16)
			var length := minf(56 + i % 3 * 17, a.distance_to(u.origin))
			draw_line(p, p - d * length, Color(IVORY if i % 2 else SCARLET, 0.78), 3)


func _target(p: Vector2, left: float) -> void:
	var r := Field.BLAST
	draw_circle(p, r, Color("b8400e", 0.32 + 0.12 * (1 - left)))
	draw_circle(p, r, EDGE, false, 6)
	draw_circle(p, r, ORANGE, false, 3)
	draw_circle(p, r * left, Color(IVORY, 0.78), false, 2)
	draw_arc(p, r - 4, -PI / 2, -PI / 2 + TAU * (1 - left), 64, IVORY, 3)
	for i in 4:
		var d := Vector2.from_angle(i * PI / 2)
		var tip := p + d * (r - 17)
		var v := d.orthogonal() * 8
		var base := p + d * (r - 2)
		var tri := PackedVector2Array([base + v, tip, base - v])
		draw_colored_polygon(tri, ORANGE)
		draw_polyline(tri, EDGE, 2)
		draw_line(p + d * 5, p + d * 17, IVORY, 2)


func _arrows_in_flight(shot: Dictionary) -> void:
	var t: float = 1.0 - shot.left / Field.FLIGHT
	var start: Vector2 = shot.from - Vector2(0, 25)
	for offset: Vector2 in FLETCHING:
		var end: Vector2 = shot.to + offset
		var p := start.lerp(end, t) - Vector2.DOWN * 4 * t * (1 - t) * 114
		var d := (end - start - Vector2.DOWN * 456 * (1 - 2 * t)).normalized()
		draw_line(p - d * 53, p, Color(ORANGE, 0.78), 4)
		_arrow(p, d, 30)


func _landed(m: Dictionary) -> void:
	var t: float = m.age / m.life
	var tint := Color(ORANGE, 1 - t)
	draw_circle(m.point, Field.BLAST, Color(IVORY, 0.34 * (1 - t)))
	draw_circle(m.point, Field.BLAST * (0.7 + 0.3 * t), tint, false, 4)
	for offset: Vector2 in FLETCHING:
		var p: Vector2 = m.point + offset
		draw_line(p, p + Vector2(5, -25) * (1 - t), Color(INK, 1 - t), 5)
		draw_line(p, p + Vector2(5, -25) * (1 - t), tint, 2)
		for side in [-1, 1]:
			var ray := Vector2(19 * side, -19)
			draw_line(p + ray * t, p + ray * (0.5 + t), Color(IVORY, 1 - t), 3)
