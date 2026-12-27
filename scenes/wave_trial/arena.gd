extends Node2D
## Render the whole arena as a single low-resolution painting. Only motes and fires animate.

const NATURE := preload("res://Sprites/Backgrounds/Tilesets/TilesetNature.png")
const RUINS := preload("res://Sprites/Backgrounds/Tilesets/TilesetVillageAbandoned.png")
const W := 640
const H := 304
const CX := 320
const CY := 159
const LIGHTS := [Vector2i(42, 117), Vector2i(42, 184), Vector2i(598, 117), Vector2i(598, 184),
	Vector2i(280, 29), Vector2i(360, 29), Vector2i(280, 272), Vector2i(360, 272)]

static var _painting: ImageTexture
var _img: Image
var _rng := RandomNumberGenerator.new()
var _elapsed := 0.0
var _motes: Array[Vector2] = []
var _tiles: Dictionary = {}
var _atlases: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _painting == null:
		_paint()
		_painting = ImageTexture.create_from_image(_img)
		_img = null
		_tiles.clear()
		_atlases.clear()
	_rng.seed = 901
	for i in 58:
		_motes.append(Vector2(_rng.randf_range(22, W - 22), _rng.randf_range(30, H - 12)))


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(_painting, Rect2(0, 0, W * 2, H * 2), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))
	for p in LIGHTS:
		var phase: float = _elapsed * 5.0 + p.x * 10 + p.y
		var flicker := sin(phase) * 0.1 + cos(phase * 2.7) * 0.06
		for r in range(32, 0, -3):
			draw_circle(Vector2(p), r * (1 + flicker), Color(1, 0.53, 0.16, 0.025))
		for j in 3:
			var a := phase + j * 1.8
			var h := int(7 + sin(a * 1.7) * 2.5)
			var base: Vector2i = p + Vector2i((j - 1) * 2, 1)
			for y in h:
				var x := roundi(cos(a + y * 0.6) * y / 5.0)
				var c := Color("f45b27") if y > 3 else Color("ffad39")
				draw_rect(Rect2(base.x + x - 1, base.y - y, 1 if y >= h - 2 else 3, 1), c)
		draw_rect(Rect2(p.x - 1, p.y - 2, 3, 4), Color("fff4a3"))
		for j in 3:
			var life := fposmod(_elapsed * 0.8 + j / 3.0 + p.y * 0.01, 1.0)
			var pos := Vector2(p) + Vector2(sin(phase * 0.6 + j) * 5, -6 - life * 17)
			draw_rect(Rect2(pos.floor(), Vector2.ONE), Color(1, 0.87, 0.44, 1 - life))
	for i in _motes.size():
		var a := i * 0.71 + _elapsed
		var intensity := maxf(0, sin(a * 1.56 + i)) * 0.85
		if intensity < 0.1:
			continue
		var pos := (_motes[i] + Vector2(5 * cos(a * 0.59), 4 * sin(a * 0.31))).floor()
		var col := Color("b4ffcd") if i % 3 else Color("ffed93")
		draw_circle(pos, 3, Color(col, intensity * 0.09))
		draw_rect(Rect2(pos, Vector2.ONE), Color(col, intensity))


func _paint() -> void:
	_rng.seed = 198102
	_img = Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	_grass()
	_flagstones()
	_etch_disc()
	_light_pools()
	_border()
	_vignette()


func _rect(x: int, y: int, w: int, h: int, c: Color) -> void:
	if w <= 0 or h <= 0:
		return
	var area := Rect2i(x, y, w, h).intersection(Rect2i(0, 0, W, H))
	if area.has_area():
		_img.fill_rect(area, c)


func _grass() -> void:
	_img.fill(Color("215747"))
	# Dappled shade and drifts of small grasses. The palette is quieter around the footpath.
	var patch_colors := [Color("285f4e"), Color("265b49"), Color("235247"), Color("205045"), Color("234e45")]
	for i in 490:
		var x := _rng.randi_range(0, W)
		var y := _rng.randi_range(0, H)
		var c: Color = patch_colors[i % patch_colors.size()]
		for j in 13:
			_rect(x + _rng.randi_range(-13,13), y + _rng.randi_range(-8,8),
				_rng.randi_range(5,21), _rng.randi_range(3,9), c)
	for i in 7400:
		var x := _rng.randi_range(0, W - 1)
		var y := _rng.randi_range(0, H - 1)
		var c := _img.get_pixel(x,y).lightened(0.05) if i % 3 else _img.get_pixel(x,y).darkened(0.12)
		_rect(x, y, _rng.randi_range(1,4), 1, c)
		if i % 4 == 0:
			_rect(x-2, y-1, 2, 1, c)
	for i in 720:
		var x := _rng.randi_range(0, W)
		var y := _rng.randi_range(0, H)
		_rect(x-1, y, 6, 1, Color("183e39"))
		var c := Color("3e8057") if i % 3 else Color("36745c")
		for j in 3:
			var h := _rng.randi_range(1,3)
			_rect(x + j, y-h, 1, h, c)
			_rect(x + j * 2 - 1, y-h-1, 1, 1, c)
		if i % 13 == 0:
			_rect(x-1,y-3,1,1,Color("b3c274"))
			_rect(x+3,y-2,1,1,Color("cdb269"))
	for i in 75:
		var x := _rng.randi_range(0, W)
		var y := _rng.randi_range(0, H)
		if absi(x + 8 - CX) < 126 or absi(y + 8 - CY) < 48:
			continue
		if i % 2:
			_stamp("leaves", NATURE, Rect2i(144,160,16,16), x, y, 1)
		else:
			_stamp("fern", NATURE, Rect2i(64,176,16,16), x, y, 2)


func _flagstones() -> void:
	var stone := [Color("355b56"), Color("365e59"), Color("355856"), Color("315753"), Color("3a615d")]
	for row in range(-14,14):
		var x := -25 + _rng.randi_range(-6,6)
		var y := CY + row * 12 - 6
		while x < W:
			var w := _rng.randi_range(14,24)
			var dx := absf(x + w * 0.5 - CX)
			var dy := absf(y + 6 - CY)
			var dist := minf(minf(dx - 19, dy - 20), Vector2(dx, dy * 1.2).length() - 101)
			if dist < _rng.randf_range(-11,19):
				var c: Color = stone[_rng.randi_range(0,4)]
				var cut := _rng.randi_range(1,3)
				_rect(x+1, y+2, w-2, 10, Color("1e4140"))
				_rect(x, y+cut, w-1, 10-cut, c)
				_rect(x+cut, y, w-2*cut, 11, c)
				_rect(x+cut, y, w-2*cut, 1, c.lightened(0.075))
				_rect(x+1, y+10, w-3, 1, c.darkened(0.17))
				for j in 6:
					_rect(x + _rng.randi_range(2,w-5), y + _rng.randi_range(2,9), 2, 1, c.darkened(0.075))
				if _rng.randf() < 0.38:
					var k := _rng.randi_range(2, w-5)
					_rect(x+k,y,1,2,Color("27433e"))
					_rect(x+k+1,y+2,1,1,Color("27433e"))
					_rect(x+k+2,y+3,1,2,Color("27433e"))
				if dist > -18:
					for j in 5:
						_rect(x+_rng.randi_range(-2,4), y+_rng.randi_range(-1,4), 3, 2, Color("30654d"))
			elif dist < 58 and _rng.randf() < 0.16:
				var w2 := _rng.randi_range(4,9)
				_rect(x+1,y+2,w2,4,Color("1e453b"))
				_rect(x,y+2,w2,2,Color("355854"))
				_rect(x+1,y+1,w2-2,4,Color("355854"))
				_rect(x+2,y+1,w2-4,1,Color("467064"))
			x += w


func _etch_disc() -> void:
	# Radial stone courses, cardinal inlay, and a weathered eight-point compass.
	var joint := Color("1a393a")
	var gold := Color("a69965")
	var bronze := Color("7a7850")
	var patina := Color("539587")
	var slate := Color("365957")
	for dy in range(-83,84):
		for dx in range(-98,99):
			var py := dy * 1.19
			var d := sqrt(float(dx * dx) + py * py)
			if d > 95.7:
				continue
			var theta := atan2(py,dx)
			var frac := absf(sin(theta * 16))
			var c := slate
			if d >= 94:
				c = joint
			elif d >= 82:
				if frac < 0.088:
					c = joint
				elif d > 92 or frac < 0.19:
					c = Color("53746a")
				elif d < 84:
					c = Color("274847")
				else:
					c = Color("42645e").darkened(0.07 * (1.0 + sin(floor(theta * 16 / PI) * 841.0)))
			elif d >= 80 or (d < 77 and d > 75):
				c = joint
			elif d >= 77:
				c = bronze if frac > 0.20 else gold
			elif d >= 61:
				var piece := absf(sin(theta * 8))
				c = Color("254b4a")
				if d >= 73 or d < 63:
					c = patina.darkened(0.2)
				elif piece < 0.075:
					c = joint
				elif (piece > 0.91 and absf(d-68) < (piece - 0.91) * 41.0):
					c = patina if piece < 0.99 else Color("7fc2a1")
				elif absf(d-68)<0.8 and piece > 0.22 and piece < 0.71:
					c = Color("48766c")
			elif d >= 59:
				c = joint
			else:
				var face := fposmod(theta + PI/8,PI/4) - PI/8
				var limit := 56.0 if cos(theta * 4.0) > 0 else 41.0
				var e := d*(cos(face) + 3.1*absf(sin(face)))
				if e < limit:
					c = Color("456e62") if face < 0 else Color("294a48")
					if e > limit-3:
						c = bronze
				elif absf(d-34) < 1 or absf(d-49) < 1:
					c = Color("547067")
				else:
					c = _img.get_pixel(dx+CX, dy+CY).lerp(slate, 0.64)
				if d < 19:
					c = Color("244544") if d < 17 else bronze
			if _rng.randf() < 0.21:
				c = c.darkened(0.085)
			_img.set_pixel(CX+dx, CY+dy, c)
	for i in 8:
		var a := i * PI/4
		var px := CX + roundi(cos(a) * 88)
		var py := CY + roundi(sin(a) * 74)
		for j in range(-7,8):
			var h := 7 - absi(j)
			_rect(px - h, py + j, 2*h+1, 1, joint)
			_rect(px - h+1, py + j, 2*h-1, 1, gold)
			_rect(px - h+2, py + j, 2*h-3, 1, Color("284d4a"))
			_rect(px - h+4, py + j, 2*h-7, 1, Color("65bda0"))


func _light_pools() -> void:
	# Low pools of moonlight on the clearing. Apply before the taller vegetation.
	for pos in [Vector2i(173,88), Vector2i(110,211), Vector2i(418,238), Vector2i(499,104)]:
		for dy in range(-59,60):
			for dx in range(-92,93):
				var y: int = pos.y + dy
				var x: int = pos.x + dx
				var sq := dx*dx / 8464.0 + dy*dy / 3481.0
				if sq >= 1.0:
					continue
				var light := (1.0 - sq) * (1.0 - sq)
				var c := _img.get_pixel(x,y)
				_img.set_pixel(x,y,c.lerp(Color("80d993"), light * 0.145))


func _stamp(key: String, tex: Texture2D, source: Rect2i, x: int, y: int, shade: int) -> void:
	var cache_key := key+str(shade)
	if not _tiles.has(cache_key):
		if not _atlases.has(tex):
			var atlas := tex.get_image()
			if atlas == null or atlas.is_empty():
				return
			if atlas.is_compressed() and atlas.decompress() != OK:
				return
			_atlases[tex] = atlas
		var chip: Image = _atlases[tex].get_region(source)
		chip.convert(Image.FORMAT_RGBA8)
		for v in chip.get_height():
			for u in chip.get_width():
				var c := chip.get_pixel(u,v)
				if c.a < 0.3:
					continue
				var result := Color("101f2b")
				if c.g > c.b * 1.15 and c.g > c.r * 0.95:
					var tone := clampf((c.g - 0.27) * 2.0,0,1)
					result = Color("102c38").lerp(Color("468d69"), tone * tone)
				elif c.r > 0.24:
					result = Color("132731").lerp(Color("83a198"), pow(c.r,2.5) * 0.82)
				match shade:
					0: result = result.lerp(Color("0b1930"), 0.57)
					1: result = result.lerp(Color("102337"), 0.25)
					3: result *= Color(1.2,1.1,0.88)
				chip.set_pixel(u,v,Color(result,c.a))
		_tiles[cache_key] = chip
	var block: Image = _tiles[cache_key]
	_img.blend_rect(block, Rect2i(Vector2i.ZERO,block.get_size()), Vector2i(x,y))


func _border() -> void:
	# Overlapping bands of pines. Leave clear space between the gate pylons.
	for shade in 3:
		for i in range(-2,24):
			var x := i*30 + _rng.randi_range(-8,8)
			if absf(x - CX + 26) < 46:
				continue
			var y := -35 + 16*shade + _rng.randi_range(-5,5)
			_grove(x, y, shade)
			_grove(x, H - 43 + shade*14 + _rng.randi_range(-5,5), shade)
		for side in 2:
			for j in 12:
				var x := -1 - shade*18 if side == 0 else 576 + shade*18
				var y := -10 + j*25 + _rng.randi_range(-7,7)
				if absi(y+24-CY) > 52:
					_grove(x, y, 2-shade)
	# A ruined retaining wall along the north edge.
	for x in range(56, 580, 17):
		if absi(x - CX + 8) < 43:
			continue
		var y := _rng.randi_range(27,31)
		_rect(x, y+2,17,18,Color("1a383d"))
		_rect(x, y,16,15,Color("405e5d"))
		_rect(x+1, y+8,15,7,Color("2c494b"))
		_rect(x, y,16,2,Color("729084"))
		for v in 4:
			_rect(x+_rng.randi_range(1,13),y-1,3,_rng.randi_range(3,8),Color("33604c"))
	for x in [64,138,217,402,500,556]:
		_stamp("ruin", RUINS, Rect2i(0,48,64,48), x-18, 0, 2)
	for x in range(57,593,18):
		if absi(x-CX) < 49:
			continue
		if _rng.randi_range(0,2) != 0:
			_stamp("bush", NATURE, Rect2i(96,128,32,32), x, _rng.randi_range(261,274), _rng.randi_range(1,3))
	for i in 32:
		var y := _rng.randi_range(5,270)
		if absi(y-CY)<45:
			continue
		for x in [30,578]:
			_stamp("bush", NATURE, Rect2i(96,128,32,32), x+_rng.randi_range(-7,5), y, _rng.randi_range(1,3))
	for x in range(50,582,12):
		if absi(x-CX) > 51:
			_underbrush(x, _rng.randi_range(34,43))
			_underbrush(x, _rng.randi_range(259,269))
	for side in 2:
		for y in range(35,266,10):
			if absi(y-CY) > 52:
				var x := _rng.randi_range(40,52)
				_underbrush(x if side == 0 else 624-x, y)
	for spot in [
		Vector2i(69,55), Vector2i(56,79), Vector2i(185,51),
		Vector2i(381,52), Vector2i(509,49), Vector2i(577,81),
		Vector2i(57,227), Vector2i(84,259), Vector2i(216,261),
		Vector2i(399,265), Vector2i(558,263), Vector2i(582,235),
	]:
		_flowers(spot.x, spot.y)
	for p in LIGHTS:
		_pillar(p.x, p.y)


func _underbrush(x: int, y: int) -> void:
	var shade := _rng.randi_range(2,3)
	match _rng.randi_range(0,5):
		0: _stamp("pebbles", NATURE, Rect2i(144,208,16,16), x, y, 1)
		1: _stamp("shrub", NATURE, Rect2i(16,160,16,16), x, y, 1)
		2: _stamp("reed", NATURE, Rect2i(80,160,16,16), x, y, shade)
		3: _stamp("leaves", NATURE, Rect2i(144,160,16,16), x, y, shade)
		4: _stamp("fern", NATURE, Rect2i(64,176,16,16), x, y, shade)
		5: _stamp("shrub", NATURE, Rect2i(16,160,16,16), x, y, shade)


func _flowers(x: int, y: int) -> void:
	var violet := absi(x - CX) > 200
	for j in 7:
		var u := x + _rng.randi_range(-9,9)
		var v := y + _rng.randi_range(-3,4)
		_rect(u-2, v+2, 5, 1, Color("122f33"))
		_rect(u+1, v, 2, 2, Color("337158"))
		_rect(u-2, v-1, 2, 2, Color("489065"))
		_rect(u-1, v-3, 3, 2, Color("846da7") if violet else Color("c68e58"))
		_rect(u, v-4, 1, 2, Color("e9bfee") if violet else Color("f1dc87"))


func _grove(x: int, y: int, shade: int) -> void:
	var tile := 0 if _rng.randf() < 0.6 else 64
	_stamp("grove"+str(tile), NATURE, Rect2i(tile,32,64,48), x,y,shade)


func _pillar(x: int, y: int) -> void:
	_rect(x-12,y+14,26,8,Color("163331"))
	_rect(x-11,y+12,22,8,Color("10242d"))
	_rect(x-10,y+12,20,5,Color("58716a"))
	_rect(x-8,y+3,16,12,Color("1b343b"))
	_rect(x-7,y+3,13,11,Color("344a49"))
	_rect(x-7,y+3,2,9,Color("638277"))
	_rect(x-2,y+7,4,6,Color("ac8652"))
	_rect(x-10,y+2,20,6,Color("111f29"))
	_rect(x-9,y+2,18,4,Color("887653"))
	_rect(x-8,y+1,16,3,Color("d8b266"))
	_rect(x-6,y,12,3,Color("602f2f"))


func _vignette() -> void:
	for y in H:
		for x in W:
			var edge := maxf(absf(x-CX)/CX, absf(y-CY)/CY)
			var dark := clampf((edge-0.66)*1.15,0,0.42)
			if dark > 0:
				_img.set_pixel(x,y,_img.get_pixel(x,y).lerp(Color("071828"),dark))
