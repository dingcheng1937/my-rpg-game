extends Node2D
## Arena-local visuals. All variation is deterministic and independent of gameplay RNG.

const LIFETIME := {
	"move": 0.44, "attack": 0.50, "hit": 0.23, "kill": 0.52,
	"damage": 0.77, "hurt": 0.75, "magic": 0.82, "gold": 1.0, "heal": 0.75,
	"wave": 0.22, "seal": 0.57, "strike": 0.54, "boss": 0.62,
	"projectile": 0.21, "buff": 0.58,
}
const INK := Color("192039")
const FROST := Color("68faff")
const EMBER := Color("ffb737")
const MINT := Color("66ffbf")
const PINK := Color("ff55ce")
const NUMBERS := {
	"damage": Color("fff7d7"), "hurt": Color("ff7564"), "magic": FROST,
	"gold": Color("ffe366"), "heal": MINT,
}

# Five-bit rows, one cell per digit followed by the plus sign.
const GLYPHS := [
	[14, 17, 19, 21, 25, 17, 14], [4, 12, 4, 4, 4, 4, 14],
	[14, 17, 1, 6, 8, 16, 31], [30, 1, 1, 14, 1, 1, 30],
	[2, 6, 10, 18, 31, 2, 2], [31, 16, 16, 30, 1, 1, 30],
	[14, 16, 16, 30, 17, 17, 14], [31, 1, 2, 4, 8, 8, 8],
	[14, 17, 17, 14, 17, 17, 14], [14, 17, 17, 15, 1, 1, 14],
	[0, 4, 4, 31, 4, 4, 0],
]

var bolts: Array = []
var spells: Array = []
var _active: Array[Dictionary] = []
var _digits: ImageTexture
var _had_bolts := false

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	var image := Image.create_empty(7 * GLYPHS.size(), 9, false, Image.FORMAT_RGBA8)
	for glyph in GLYPHS.size():
		for y in 7:
			for x in 5:
				if GLYPHS[glyph][y] & (16 >> x):
					var px := 7 * glyph + x + 1
					for dx in range(-1, 2):
						for dy in range(-1, 2):
							if image.get_pixel(px + dx, y + 1 + dy).a == 0.0:
								image.set_pixel(px + dx, y + 1 + dy, INK)
					image.set_pixel(px, y + 1, Color.WHITE)
	_digits = ImageTexture.create_from_image(image)

func burst(kind: String, pos: Vector2, dest: Vector2 = Vector2.ZERO, amount: float = 0.0) -> void:
	if not LIFETIME.has(kind):
		return
	var lane := 0
	if NUMBERS.has(kind) and amount != 0.0:
		for other in _active:
			if NUMBERS.has(other.kind) and other.t < 0.48 and pos.distance_squared_to(other.pos) < 2304:
				lane += 1
	_active.append({"kind": kind, "pos": pos, "dest": dest, "amount": amount, "t": 0.0, "lane": lane})
	queue_redraw()

func reset() -> void:
	_active.clear()
	bolts = []
	spells = []
	_had_bolts = false
	queue_redraw()

func _process(delta: float) -> void:
	if _active.is_empty() and bolts.is_empty() and spells.is_empty() and not _had_bolts:
		return
	_had_bolts = not bolts.is_empty() or not spells.is_empty()
	for i in range(_active.size() - 1, -1, -1):
		var fx := _active[i]
		fx.t += delta / LIFETIME[fx.kind]
		if fx.t >= 1.0:
			_active.remove_at(i)
	queue_redraw()

func _draw() -> void:
	for fx in _active:
		var p: Vector2 = fx.pos
		var t: float = fx.t
		match fx.kind:
			"move", "attack": _marker(p, t, fx.kind == "attack")
			"hit": _sparks(p, t, 28.0, EMBER, 7)
			"kill": _dissolve(p, t)
			"wave": _sparks(p, t, 25.0, FROST, 7)
			"projectile": _sparks(p, t, 31.0, MINT, 9)
			"buff": _buff(p, t)
			"seal": _impact(p, t, fx.amount if fx.amount > 0 else 90.0, EMBER, Color("ff652e"))
			"boss": _impact(p, t, fx.amount, Color("ff485d"), Color("8d3acc"))
			"strike": _lightning(p, t)
			"heal": _heal(p, t)
	for e in spells:
		if e.type in ["line_sweep", "projectile"]:
			if e.fx == "wave":
				_wave(e.origin, e.origin + e.dir * e.length, 1.0 - e.t / e.duration, e.get("width", e.get("radius", 1.0)))
			else:
				_projectile(e.pos, e.dir, e.get("radius", e.get("width", 1.0)))
		elif e.type == "self_buff":
			var center: Vector2 = e.pos + Vector2(0, 28)
			for i in 4:
				var d := Vector2.from_angle(i * PI * 0.5 - e.t * 4.0)
				var at := center + d * Vector2(31, 11)
				draw_line(at.round(), (at + d.orthogonal() * Vector2(13, 5)).round(), MINT, 3.0)
	for bolt in bolts:
		_bolt(bolt.pos, bolt.dir, bolt.friendly)
	# Keep values legible even during a spell flash.
	var occupied: Array[Rect2] = []
	for fx in _active:
		if NUMBERS.has(fx.kind) and fx.amount != 0.0:
			_number(fx,occupied)

func _number(fx: Dictionary, occupied: Array[Rect2]) -> void:
	var t: float = fx.t
	var tint: Color = NUMBERS[fx.kind]
	tint.a = 1.0 - smoothstep(0.65, 1.0, t)
	var digits := str(roundi(absf(fx.amount)))
	if fx.kind == "gold" or fx.kind == "heal":
		digits = "+" + digits
	var scale_px := 3 if t < 0.11 else 2
	var size := Vector2(7, 9) * scale_px
	var w := (digits.length() * 6 + 1) * scale_px
	var p: Vector2 = fx.pos
	p.x += [0, -44, 44][fx.lane % 3] - w * 0.5
	p.y -= 37.0 + (1.0 - pow(1.0 - t, 3.0)) * 39.0 + 9.0 * (fx.lane % 3) + size.y
	p = p.clamp(Vector2(3, 4), Vector2(1277 - w, 585 - size.y)).round()
	var rect := Rect2(p,Vector2(w,size.y))
	for i in occupied.size()+1:
		var moved := false
		for other in occupied:
			if rect.intersects(other):
				rect.position.y = other.end.y+2
				moved = true
		if not moved: break
	p.y = minf(580-size.y,rect.position.y)
	occupied.append(Rect2(p,rect.size))
	for c in digits:
		var idx := 10 if c == "+" else int(c)
		draw_texture_rect_region(_digits, Rect2(p, size), Rect2(7 * idx, 0, 7, 9), tint)
		p.x += 6 * scale_px

func _marker(p: Vector2, t: float, attack: bool) -> void:
	var hue := Color("ff5e51") if attack else MINT
	var a := 1.0 - smoothstep(0.44, 1.0, t)
	var r := (17.0 if attack else 8.0) + 13.0 * pow(1.0 - t, 3.0)
	draw_circle(p, r, Color(INK, 0.8 * a), false, 4.0)
	draw_circle(p, r, Color(hue, a), false, 2.0)
	for i in 4:
		var d := Vector2.RIGHT.rotated(i * PI / 2.0)
		var tip := p + d * (r - 2.0)
		var tail := p + d * (r + 6.0)
		var side := d.orthogonal() * 5.0
		var arrow := PackedVector2Array([tail - side, tip, tail + side])
		draw_polyline(arrow, Color(INK, a), 6.0)
		draw_polyline(arrow, Color(hue, a), 3.0)
	if not attack:
		draw_rect(Rect2(p.round() - Vector2(2, 2), Vector2(4, 4)), Color(Color.WHITE, a))

func _bolt(p: Vector2, d: Vector2, friendly: bool) -> void:
	var hue := FROST if friendly else Color("ff623e")
	var core := Color.WHITE if friendly else Color("ffef89")
	var side := d.orthogonal() * 4.0
	draw_circle(p, 10.0, Color(hue, 0.18))
	draw_line(p - d * 26.0, p, Color(hue, 0.36), 5.0)
	draw_line(p - d * 16.0, p, hue, 3.0)
	draw_colored_polygon(PackedVector2Array([p + d * 8.0, p + side, p - d * 10.0, p - side]), hue)
	draw_line(p - d * 5.0, p + d * 5.0, core, 3.0)

func _sparks(p: Vector2, t: float, r: float, hue: Color, count: int) -> void:
	var fade := 1.0 - t
	draw_circle(p, 2.0 + r * 0.22 * fade, Color(hue, 0.7 * fade))
	for i in count:
		var d := Vector2.RIGHT.rotated(i * 2.4 + p.x * 0.11)
		var length_px := r * (0.66 + (i % 4) * 0.13)
		var tip := p + d * length_px * (1.0 - 0.67 * fade * fade)
		var tail := tip - d * length_px * 0.37 * fade
		draw_line(tail.round(), tip.round(), Color(hue, fade), 4.0)
		draw_line(tail.round(), tip.round(), Color(Color.WHITE, fade), 2.0)

func _dissolve(p: Vector2, t: float) -> void:
	for i in 24:
		var d := Vector2.RIGHT.rotated(i * 2.4)
		var at := p + d * (6.0 + (i % 5 + 3) * t * 5.0) - Vector2(0, 32.0 * t)
		var s := maxf(2.0, roundf((9.0 - i % 6) * (1.0 - t)))
		var hue := EMBER if i % 4 == 0 else INK.lerp(PINK, (i % 3) * 0.23)
		draw_rect(Rect2(at.round(), Vector2(s, s)), Color(hue, 1.0 - t * t))

func _projectile(p: Vector2, d: Vector2, r: float) -> void:
	var side := d.orthogonal()
	var radius := clampf(r, 5.0, 24.0)
	draw_circle(p, radius * 1.2, Color(MINT, 0.22))
	for i in [-1, 1]:
		var wing: Vector2 = p - d * 10.0 + side * radius * 0.55 * i
		draw_line(wing.round(), (wing - d * 20.0).round(), Color(MINT, 0.6), 3.0)
	var head := p + d * radius
	draw_line(p - d * 42.0, head, Color(MINT, 0.28), 9.0)
	draw_line(p - d * 33.0, head, Color("efffbc"), 4.0)
	draw_polyline(PackedVector2Array([p + side * radius * 0.55, head, p - side * radius * 0.55]), MINT, 5.0)

func _buff(p: Vector2, t: float) -> void:
	for i in 6:
		var at := p + Vector2((i - 2.5) * 12.0, 36.0 - 65.0 * t - (i % 3) * 9.0)
		var tint := Color(MINT, sin(PI * t))
		draw_polyline(PackedVector2Array([at + Vector2(-4, 4), at, at + Vector2(4, 4)]), tint, 3.0)
		draw_line(at, at + Vector2(0, 14), tint, 3.0)

func _wave(p: Vector2, dest: Vector2, t: float, width: float) -> void:
	var d := p.direction_to(dest)
	if d == Vector2.ZERO:
		return
	var side := d.orthogonal()
	var front := p.lerp(dest, t)
	var a := 1.0 - smoothstep(0.85, 1.0, t)
	var crest := PackedVector2Array()
	for i in range(-14, 15):
		var f := i / 14.0
		var tip := front + side * width * f - d * 18.0 * f * f
		crest.append(tip.round())
		var trail := 24.0 + 16.0 * cos(2.0 * i + 31.0 * t) + 20.0 * (1.0 - absf(f))
		var back := tip - d * trail
		draw_line(tip.round(), back.round(), Color("207fff", 0.4 * a), 6.0)
		draw_line(tip.round(), tip.lerp(back, 0.6).round(), Color(FROST, 0.63 * a), 4.0)
		if i % 3 == 0:
			draw_rect(Rect2((back - d * 8.0).round(), Vector2(3, 3)), Color(FROST, a))
	draw_polyline(crest, Color(FROST, 0.31 * a), 21.0)
	draw_polyline(crest, Color(FROST, a), 9.0)
	draw_polyline(crest, Color(Color.WHITE, a), 4.0)

func _impact(p: Vector2, t: float, radius: float, hue: Color, rim: Color) -> void:
	var a := 1.0 - t
	var r := radius * (1.0 - 0.86 * pow(a, 5.0))
	draw_circle(p, radius, Color(rim, 0.21 * a))
	draw_circle(p, radius, Color(hue, 0.63 * a), false, 2.0)
	draw_circle(p, r, Color(rim, a * 0.46), false, 17.0)
	draw_circle(p, r, Color(hue, a), false, 6.0)
	draw_circle(p, maxf(0.1, r - 3.0), Color(Color.WHITE, a), false, 2.0)
	for i in 16:
		var d := Vector2.RIGHT.rotated(i * TAU / 16.0)
		var side := d.orthogonal() * (3.0 + a * 4.0)
		var base := p + d * r * 0.76
		var tip := p + d * (r + (23.0 if i % 2 == 0 else 11.0) * a)
		var pts := PackedVector2Array([p + d * r * 0.35, base + side, tip, base - side])
		draw_colored_polygon(pts, Color(hue, a * 0.8))
		draw_line(base.round(), tip.round(), Color(Color.WHITE, a), 2.0)
	_sparks(p, t, radius * 1.26, hue, 13)

func _lightning(p: Vector2, t: float) -> void:
	var a := 1.0 - smoothstep(0.19, 0.78, t)
	var flicker := floorf(t * 14.0)
	var path := PackedVector2Array([p.round()])
	for i in range(1, 22):
		var x := sin(i * 2.73 + flicker) * 19.0 + sin(i * 1.2) * 13.0
		var pt := (p + Vector2(x, -i * 30.0)).round()
		path.append(pt)
		if i % 3 == 1:
			var d := 1.0 if i % 2 == 0 else -1.0
			var fork := PackedVector2Array([pt, pt + Vector2(36 * d, 18),
				pt + Vector2(26 * d, 22), pt + Vector2(64 * d, 56)])
			draw_polyline(fork, Color(PINK, a), 4.0)
			draw_polyline(fork, Color(Color.WHITE, a), 1.0)
		if pt.y < -16.0:
			break
	draw_polyline(path, Color("b111fb", 0.24 * a), 34.0)
	draw_polyline(path, Color(PINK, a), 13.0)
	draw_polyline(path, Color(Color.WHITE, a), 5.0)
	draw_circle(p, 39.0, Color(PINK, 0.34 * a))
	draw_circle(p, 12.0 + 35.0 * t, Color(PINK, 1.0 - t), false, 4.0)
	_sparks(p, t, 63.0, PINK, 14)

func _heal(p: Vector2, t: float) -> void:
	var a := sin(PI * t)
	draw_circle(p, 20.0 + t * 16.0, Color(MINT, 0.28 * a))
	for i in 5:
		var pt := p + Vector2(12 * (i - 2), 18.0 - 56.0 * t - 11 * (i % 3))
		draw_rect(Rect2(pt.round() - Vector2(5, 1), Vector2(11, 3)), Color(MINT, a))
		draw_rect(Rect2(pt.round() - Vector2(1, 5), Vector2(3, 11)), Color(MINT, a))
