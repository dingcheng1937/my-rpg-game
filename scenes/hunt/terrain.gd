extends "res://scenes/wave_trial/arena.gd"
## Bake one two-pixel-per-texel forest floor per run. Camera motion and animation
## never rebuild terrain. All layout randomness is isolated from combat.

const GRASSES := [Color("569657"), Color("589858"), Color("639f59"),
	Color("649f57"), Color("6ba45a"), Color("54935a"), Color("508e55")]
const HERBS := [Vector2i(16,160), Vector2i(80,160), Vector2i(64,176),
	Vector2i(80,176), Vector2i(144,160), Vector2i(0,176), Vector2i(112,160)]
const BLOOMS := [Color("ffe278"),Color("fffbd3"),Color("ffad7b"),Color("ffe8fe"),Color("9cebee")]
const TREES := [Rect2i(0,32,64,48),Rect2i(64,32,64,48),Rect2i(256,32,64,48)]
var _ground: ImageTexture
var _size: Vector2i
var _nature: Image


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	set_process(false)


func generate(world: Vector2, obstacles: Array) -> void:
	_size = Vector2i(world * 0.5)
	_rng.seed = 94071
	_img = Image.create_empty(_size.x, _size.y, false, Image.FORMAT_RGBA8)
	_img.fill(Color("5d9957"))
	_nature = NATURE.get_image()
	if _nature.is_compressed(): _nature.decompress()
	_nature.convert(Image.FORMAT_RGBA8)
	_meadows()
	_trails()
	_details()
	_edges()
	_light_and_shade(obstacles)
	var ordered := obstacles.duplicate()
	ordered.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	for obstacle: Dictionary in ordered:
		_outcrop(Vector2i(obstacle.pos * 0.5), roundi(obstacle.radius * 0.5), obstacle.kind == "tree")
	_ground = ImageTexture.create_from_image(_img)
	_img = null
	_nature = null
	_tiles.clear()
	queue_redraw()


func _draw() -> void:
	if _ground:
		draw_texture_rect(_ground, Rect2(Vector2.ZERO, Vector2(_size)*2), false)


func _random_point() -> Vector2i:
	return Vector2i(_rng.randi_range(0,_size.x-1), _rng.randi_range(0,_size.y-1))


func _patch(p: Vector2i, w: int, h: int, color: Color, rough := 0) -> void:
	for y in range(-h, h+1, 2):
		var dx := roundi(w * sqrt(1.0 - float(y*y) / (h*h+1)))
		if rough: dx += _rng.randi_range(0, rough)
		_img.fill_rect(Rect2i(p.x-dx, p.y+y, 2*dx+1, 2), color)


func _meadows() -> void:
	# Feather the borders of the cool western forest and ochre eastern ruins.
	for x in range(0,_size.x,4):
		var u := float(x)/_size.x
		var grass := Color("427e64").lerp(Color("5d9957"),smoothstep(0.23,0.40,u))
		grass = grass.lerp(Color("a49c56"),smoothstep(0.60,0.77,u))
		_img.fill_rect(Rect2i(x,0,4,_size.y),grass)
	for i in 1440:
		var p := _random_point()
		var shade: Color = _img.get_pixelv(p).lerp(GRASSES[i % GRASSES.size()],0.44)
		for j in 6:
			var q := p + Vector2i(_rng.randi_range(-31,31),_rng.randi_range(-17,17))
			_patch(q, _rng.randi_range(13,42), _rng.randi_range(5,16), shade, 4)


func _trails() -> void:
	# Common centre, with several forks reaching the outside camps.
	var samples: Array[Vector2i] = []
	for i in range(0, _size.x, 5):
		var x := float(i) - _size.x * 0.5
		samples.append(Vector2i(i, _size.y*0.5 - sin(x*0.007)*48 + sin(x*0.021)*9))
	for j in range(0, _size.y, 5):
		var y := float(j) - _size.y * 0.5
		samples.append(Vector2i(_size.x*0.5 - sin(y*0.008)*62 - y*0.15 + sin(y*0.023)*9, j))
		if absf(y) > _size.y*0.29:
			samples.append(Vector2i(_size.x*0.5 + y*0.11 + sin(y*0.03)*14, j))
		for side in [-1, 1]:
			samples.append(Vector2i(_size.x*(0.5 + side*0.29) + cos(y*0.014)*39, j))
	for k in range(0, _size.x, 5):
		var x := float(k) - _size.x * 0.5
		for side in [-1, 1]:
			samples.append(Vector2i(k, _size.y*(0.5 + side*0.31) + sin(x*0.011)*37))
	for band in 3:
		var color: Color = [Color("86a358"),Color("b6995f"),Color("cca66a")][band]
		for p in samples:
			var r := roundi(24 + 4*sin(p.x*0.023+p.y*0.036)) - band*5
			_patch(p, r, int(r*0.8), color, 3)
	for p in samples:
		var q := p + Vector2i(_rng.randi_range(-21,21),_rng.randi_range(-14,14))
		if not Rect2i(Vector2i.ZERO,_size).has_point(q): continue
		if _rng.randf() < 0.5:
			_patch(q, _rng.randi_range(4,10), 2, _img.get_pixelv(q).lightened(0.055), 2)
		if _rng.randf() < 0.12:
			_chip(Rect2i(240,288,16,16), q, 12)


func _details() -> void:
	for i in 68000:
		var p := _random_point()
		var shade := _img.get_pixelv(p)
		var light := shade.lightened(0.10)
		var dark := shade.darkened(0.12)
		_img.fill_rect(Rect2i(p,Vector2i(_rng.randi_range(1,5),1)), dark if i % 3 else light)
		if i % 4 == 0:
			_img.fill_rect(Rect2i(p.x-2,p.y-1,2,1),light)
		if shade.g <= shade.r or i % 9: continue
		for j in 3:
			var height := _rng.randi_range(1,3)
			_img.fill_rect(Rect2i(p.x+j*2,p.y-height,1,height),light)
			_img.fill_rect(Rect2i(p.x+j*3-1,p.y-height-1,1,1),light)
	for i in 1280:
		var p := _random_point()
		var color := _img.get_pixelv(p)
		if color.r > color.g: continue
		_foliage(p, _rng.randi_range(1,4), i % 4 == 0)


func _light_and_shade(obstacles: Array) -> void:
	# Indirect canopy shadows and pools of sunlight are baked once. Soft light
	# sits under the sharp sprites so their silhouettes stay crisp when moving.
	var sun := _glow(196,127,Color("ffed7a",0.21))
	var cool := _glow(245,156,Color("11415d",0.24))
	var shadow := _glow(166,114,Color("052d46",0.44))
	var light_rng := RandomNumberGenerator.new()
	light_rng.seed = 50761
	for i in 230:
		var p := Vector2i(light_rng.randi_range(0,_size.x),light_rng.randi_range(0,_size.y))
		var brush := sun if i % 2 else cool
		_img.blend_rect(brush,Rect2i(Vector2i.ZERO,brush.get_size()),p-brush.get_size()/2)
	for obstacle: Dictionary in obstacles:
		var p := Vector2i(obstacle.pos*0.5) + Vector2i(15,8)
		_img.blend_rect(shadow,Rect2i(Vector2i.ZERO,shadow.get_size()),p-shadow.get_size()/2)


func _glow(w: int, h: int, tint: Color) -> Image:
	var shape := Image.create_empty(49,49,false,Image.FORMAT_RGBA8)
	for i in 49:
		for j in 49:
			var distance := Vector2(i-24,j-24).length_squared()/576.0
			shape.set_pixel(i,j,Color(tint,tint.a*pow(maxf(0,1.0-distance),2)))
	shape.resize(w,h,Image.INTERPOLATE_BILINEAR)
	return shape


func _chip(source: Rect2i, foot: Vector2i, width: int) -> void:
	var key := Vector3i(source.position.x,source.position.y,width)
	if not _tiles.has(key):
		var tile := _nature.get_region(source)
		if width != source.size.x:
			tile.resize(width,roundi(width*float(source.size.y)/source.size.x),Image.INTERPOLATE_NEAREST)
		_tiles[key] = tile
	var sprite: Image = _tiles[key]
	var corner := foot - Vector2i(sprite.get_width() >> 1,sprite.get_height())
	_img.blend_rect(sprite,Rect2i(Vector2i.ZERO,sprite.get_size()),corner)


func _foliage(p: Vector2i, count: int, blooms: bool) -> void:
	for i in count:
		var pos := p + Vector2i(_rng.randi_range(-15,15),_rng.randi_range(-6,6))
		var source: Vector2i = HERBS[_rng.randi_range(0,HERBS.size()-1)]
		_chip(Rect2i(source,Vector2i(16,16)), pos, _rng.randi_range(10,16))
	if not blooms: return
	var flower: Color = BLOOMS[_rng.randi_range(0,BLOOMS.size()-1)]
	for i in 7:
		var q := p + Vector2i(_rng.randi_range(-12,12),_rng.randi_range(-5,4))
		_img.fill_rect(Rect2i(q.x-2,q.y,5,1), Color("34764c"))
		_img.fill_rect(Rect2i(q.x,q.y-4,1,4), Color("266a49"))
		_img.fill_rect(Rect2i(q.x-2,q.y-2,2,1), Color("a5c546"))
		_img.fill_rect(Rect2i(q.x-1,q.y-4,3,2), flower.darkened(0.18))
		_img.fill_rect(Rect2i(q.x,q.y-5,1,2), flower)


func _outcrop(p: Vector2i, r: int, tree: bool) -> void:
	# A short, dark footprint keeps the trunk or rock tied to its blocking radius.
	_patch(p, r+10, r, Color("478758"),3)
	_patch(p, r+6, r-4, Color("367653"),2)
	_patch(p, r+3, r-9, Color("305c45"),2)
	var foot := p + Vector2i(0, r-11)
	_foliage(p+Vector2i(-r,3), 5, false)
	_foliage(p+Vector2i(r,5), 4, true)
	if tree:
		var grove: Rect2i = TREES[_rng.randi_range(0,TREES.size()-1)]
		if p.x > _size.x*0.67: grove = Rect2i(192,32,64,48)
		_chip(grove, foot, r*3)
		_chip(Rect2i(32,0,32,32), foot+Vector2i(-r+2,3), r+8)
	else:
		_chip(Rect2i(272,224,64,48), foot, r*2+8)
		_chip(Rect2i(240,224,32,32), foot+Vector2i(r-4,3), r+3)
	_foliage(foot + Vector2i(-r+4,8), 4, true)
	_foliage(foot + Vector2i(r-3,5), 3, false)
	_chip(Rect2i(144,208,16,16), foot+Vector2i(2,9), 15)


func _edges() -> void:
	for side in [0, _size.x]:
		for y in range(0,_size.y+38,19):
			var x: int = side + _rng.randi_range(-8,8)
			_chip(TREES[_rng.randi_range(0,2)],Vector2i(x,y),64)
	for x in range(0,_size.x+27,37):
		_chip(TREES[_rng.randi_range(0,2)], Vector2i(x,_rng.randi_range(30,48)), 64)
		_chip(TREES[_rng.randi_range(0,2)], Vector2i(x,_size.y+_rng.randi_range(9,22)), 64)
