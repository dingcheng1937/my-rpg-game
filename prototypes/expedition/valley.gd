extends Node2D
## Four screen pixels per texel. Bake the mountain pass once and animate only
## the camp, distant pennant, birds and water. Never consume the expedition RNG.

const Actors = preload("res://prototypes/combat/fighters.gd")
const FLAME = preload("res://Sprites/FX/Particle/Fire.png")
const W := 320
const H := 180
const SUN := Vector2i(215, 56)
const NEAR := Color("102631")
var _rng := RandomNumberGenerator.new()
var _art: Image
var _view: ImageTexture
var _clock := 0.0


func _ready() -> void:
	if DisplayServer.get_name() == "headless": return
	_rng.seed = 74581
	_art = Image.create_empty(W, H, false, Image.FORMAT_RGB8)
	_sky()
	_ridges()
	_lake()
	_pass()
	_camp()
	_view = ImageTexture.create_from_image(_art)
	_art = null


func _rand(a: int, b: int) -> int:
	return _rng.randi_range(a, b)


func _box(x: int, y: int, width: int, height: int, c: Color) -> void:
	var r := Rect2i(x, y, width, height).intersection(Rect2i(0, 0, W, H))
	if r.has_area(): _art.fill_rect(r, c)


func _sky() -> void:
	var sky := Gradient.new()
	sky.colors = PackedColorArray([Color("2a536d"), Color("c07879"), Color("ffac6b"), Color("ffdd89")])
	sky.offsets = PackedFloat32Array([0, 0.40, 0.68, 1])
	for y in 110:
		var tint := sky.sample(y / 109.0)
		for x in W:
			var d := Vector2i(x, y).distance_to(SUN)
			var glow := 1.0 - smoothstep(17, 90, d)
			_art.set_pixel(x, y, tint.lerp(Color("ffd181"), floorf(glow * 24) / 32))
	for i in 90:
		var x := _rand(0, W)
		var y := _rand(0, 42)
		_box(x, y, 1, 1, _art.get_pixel(mini(x, W - 1), y).lightened(0.28))
	for layer in 2:
		if layer == 1:
			for y in range(-21, 22):
				var dx := roundi(sqrt(456 - y * y))
				_box(SUN.x - dx, SUN.y + y, dx * 2 + 1, 1, Color("fff3b4"))
		for i in (19 if layer == 0 else 9):
			var x := _rand(70, 336)
			var y := _rand(6, 52) if not layer else _rand(56, 78)
			var col := _art.get_pixel(clampi(x, 0, W - 1), y).lerp(Color("ffb779"), 0.5)
			for j in 7:
				var dx := _rand(-22, 19)
				var h := _rand(1, 8 if layer == 0 else 3)
				_box(x + dx, y - h, _rand(4, 24), h, col)
			_box(x - 24, y, _rand(19, 64), 1, col.lightened(0.26))
			_box(x + 2, y + 3, _rand(7, 32), 1, col)


func _pine(x: int, y: int, size: int, shade: Color, light: Color) -> void:
	_box(x, y - size, maxi(1, size / 24), size, shade)
	for i in range(1, size * 9 / 10):
		var ay := y - size + i
		var span := roundi((i * 0.20 + 1) * (0.72 - 0.28 * cos(i * 29.0 / size)))
		var left := _rand(0, maxi(1, span / 3))
		_box(x - span - left, ay, span * 2 + left + 1, 1, shade)
		if i % 3 == 0:
			_box(x + span - 1, ay, _rand(1, 3), 1, light)
			_box(x - span - left, ay + 1, 1, 1, shade)


func _ridges() -> void:
	var colors := [Color("df906d"), Color("b26a64"), Color("774f60"), Color("43435a"), Color("264051")]
	for layer in colors.size():
		var c: Color = colors[layer]
		var rough := 0.0
		for x in W:
			rough = clampf(0.9 * rough + _rand(-1, 1), -4, 4)
			var f := x + 71 * layer
			var y := 69 + layer * 11 + roundi(rough + sin(f * 0.043) * 9 + sin(f * 0.098) * 4
					- absf(x - 210.0) * 0.19)
			_box(x, y, 1, H - y, c)
			if layer < 3:
				for i in _rand(0, 5):
					_box(x + i, y + i * 2, 1, 4, c.lightened(0.085))
			elif _rand(0, 2) == 0:
				_pine(x, y + 5, _rand(6, 14), c, c)
		for i in 14:
			_box(_rand(98, 274), _rand(82, 110), _rand(5, 54), 1, c.lightened(0.14))


func _lake() -> void:
	for y in range(110, 151):
		var t := (y - 110.0) / 40.0
		var water := Color("df9673").lerp(Color("365366"), t)
		_box(0, y, W, 1, water)
		for i in 10:
			_box(_rand(145, 270), y, _rand(2, 13), 1, water.lightened(0.18))
		_box(215 + _rand(-18, 0), y, _rand(5, 23), 1, Color("ffdb8f").lerp(water, t))
	for x in W:
		var y := roundi(148 - absf(x - 205.0) * 0.51 + sin(x * 0.11) * 4)
		if y > 144: continue
		_box(x, y, 1, 146 - y, Color("203846"))
		if x % 3 == 0: _pine(x, y + 3, _rand(7, 27), Color("203846"), Color("455468"))


func _pass() -> void:
	var rock := Color("303346")
	var roof := Color("28283b")
	for x in range(235, W):
		var y := 82 + maxi(0, 21 - (x - 235)) + _rand(-1, 1)
		_box(x, y, 1, 127 - y, rock)
		if x % 4 < 2: _box(x, y, 1, _rand(4, 25), Color("6c4953"))
		if x % 3 == 0: _box(x, y, 2, 2, Color("cb765b"))
		if x % 5 == 1 and (x < 253 or x > 281): _pine(x, y + 4, _rand(9, 20), rock, Color("96575a"))
	# Three tiled roofs, upturned eaves and warm windows above the cliff.
	for level in 3:
		var base := 82 - 12 * level
		var width := 11 - level * 2
		_box(268 - width, base - 12, width * 2, 13, roof)
		_box(268 - width, base - 7, width, 7, Color("88434c"))
		for x in range(269 - width, 268 + width, 4):
			_box(x, base - 6, 2, 5, Color("ffac59"))
		for h in 7:
			var edge := width + 6 - roundi(sqrt(h / 6.0) * 11)
			_box(268 - edge, base - 8 - h, edge * 2 + 1, 2, roof)
			_box(267 - edge, base - 9 - h, 3, 1, Color("e88d5f"))
		for side in [-1, 1]:
			_box(267 + (width + 6) * side, base - 11, 2, 4, roof)
	_box(267, 31, 2, 15, roof)
	for x in range(244, 292, 4):
		_box(x, 79, 3, 5, roof)
	_box(245, 81, 47, 3, roof)
	for i in 18:
		_pine(_rand(282, 329), _rand(125, 159), _rand(33, 76), Color("172d39"), Color("343f4c"))


func _camp() -> void:
	for x in range(0, 156):
		var y := 63 + roundi(x * 0.56 + 5 * sin(x * 0.09))
		_box(x, y, 1, H - y, NEAR)
		if x % 5 == 0: _pine(x, y + 7, _rand(20, 69), NEAR, Color("334351"))
	for x in 166:
		for y in H:
			var t := (1.0 - smoothstep(70, 168, x)) * 0.82
			_art.set_pixel(x, y, _art.get_pixel(x, y).lerp(NEAR, t))
	# Warm rim along a mossy ledge, with fissures and clumps of grass.
	for x in W:
		var y := 142 + roundi(3 * sin(x * 0.036) + 1.6 * sin(x * 0.092)) + _rand(-1, 1)
		_box(x, y, 1, H - y, NEAR)
		_box(x, y, 1, _rand(1, 4), Color("496354"))
		if x % 3: _box(x, y, 1, 1, Color("be9657"))
		if _rand(0, 3) == 0: _box(x, y - _rand(1, 3), 1, 4, Color("658063"))
		if x % 5 == 0: _box(x, y + 15, 4, _rand(3, 23), Color("162e3a"))
	for i in 570:
		var x := _rand(0, W)
		var y := _rand(148, 165)
		var glow := 1.0 - clampf(absf(x - 229.0) / 54 + absf(y - 152.0) / 20, 0, 1)
		_box(x, y, _rand(1, 5), 1, Color("243d41").lerp(Color("da8351"), glow))
	for side in [0, 1]:
		for i in 7:
			_pine(_rand(0, 18) + 304 * side, _rand(152, 170), _rand(78, 151), Color("0d202b"), NEAR)
	for i in 70:
		var x := _rand(0, W)
		_pine(x, 193, _rand(14, 32), Color("0c202a"), Color("1d3839"))


func _process(delta: float) -> void:
	if not visible: return
	_clock += delta
	queue_redraw()


func _draw() -> void:
	if not _view: return
	draw_texture_rect(_view, Rect2(0, 0, 1280, 720), false)
	for i in 6:
		var p := Vector2(1072 + 4 * i, 124 + 4 * roundi(sin(_clock * 4 - i * 0.72)))
		draw_rect(Rect2(p, Vector2(4, 16 - 2 * i)), Color("c04033"))
	for i in 5:
		var x := 711 + 31 * i + 81 * sin(_clock * 0.13)
		var p := Vector2(x, 118 + 25 * sin(i * 3.6 + _clock * 0.2))
		var wing := 5 * sin(_clock * 3 + i)
		draw_polyline(PackedVector2Array([p + Vector2(-9, wing), p, p + Vector2(9, wing)]), Color("653e49"), 3)
	for i in 14:
		var offset := roundi(3 * sin(_clock * 1.8 + i)) * 4
		draw_rect(Rect2(837 + offset + (i % 4) * 9, 447 + 7 * i, 12 + offset, 3), Color("fff5b78c"))
	for i in 3:
		var p := Vector2(586 + i * 89, [603, 596, 606][i])
		draw_set_transform(p, 0, Vector2(1, 0.23))
		draw_circle(Vector2.ZERO, 42, Color("081d26cc"))
		draw_set_transform(Vector2.ZERO)
		var at := p - Vector2(48, 94 + 3 * roundi(sin(_clock * 3 + i)))
		draw_texture_rect_region(Actors.SKINS[i][0], Rect2(at, Vector2(96, 96)), Rect2(48, 0, 16, 16))
	for i in 5:
		draw_circle(Vector2(916, 581), 116 - i * 19 + sin(_clock * 4) * 4, Color("ff9c2c11"))
	for i in 9:
		draw_rect(Rect2(876 + i * 9, 606 + 3 * (i % 2), 12, 8), Color("a5694c"))
	for i in 3:
		var frame := (int(_clock * 10.0) + 3 * i) % 6
		var size := 96 if i == 1 else 60
		var area := Rect2(887 + i * 28 - size * 0.5, 612 - size, size, size)
		draw_texture_rect_region(FLAME, area, Rect2(frame * 8, 0, 8, 12))
	for i in 14:
		var t := fmod(_clock * 0.6 + 0.13 * i, 1.0)
		var p := Vector2(913 + sin(4 * t + i) * 24 + 38 * t, 579 - 109 * t)
		draw_rect(Rect2(p.round(), Vector2(4, 4)), Color(1, 0.81, 0.43, 1 - t))
