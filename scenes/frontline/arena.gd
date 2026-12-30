extends Node2D
## The Ford. Static pixel art is painted once, at half game resolution.
## The stream is shallow. Both the upper stepping stones and the lane cross it.

const FOREST := preload("res://Sprites/Backgrounds/Tilesets/TilesetNature.png")
const RUINS := preload("res://Sprites/Backgrounds/Tilesets/TilesetVillageAbandoned.png")
const FALLS := preload("res://Sprites/Backgrounds/Animated/Waterfall/MiddleSheet16x16.png")
const FOAM := preload("res://Sprites/Backgrounds/Animated/Waterfall/BottomSheet16x16.png")
const PARCEL := preload("res://Sprites/Items/Other/Letter.png")
const AIR_MAIL := preload("res://Sprites/Items/Other/Letter3.png")
const W := 640
const H := 288
const MID := 320
const LANE := 202
const CAMPS := [Vector2i(205, 97), Vector2i(435, 97)]
const LIGHTS := [Vector2i(277, 160), Vector2i(363, 160), Vector2i(277, 236), Vector2i(363, 236)]
const SIDE := [Color("5bb9b3"), Color("e38b56")]
const OCHRE := Color("eabb62")
const IRIS := Color("bc93f4")
const BANK := Color("244741")

static var _terrain: ImageTexture
static var _island: ImageTexture
var _opening := false
var _rng := RandomNumberGenerator.new()
var _map: Image
var _atlas := {}
var _chips := {}
var _time := 0.0
var _delivery := -1.0
var _destination := Vector2.ZERO
var _flying := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_opening(get_parent().get("opening") == true)


func set_opening(value: bool) -> void:
	_opening = value
	_time = 0.0
	queue_redraw()
	if (_island if value else _terrain) != null: return
	_paint()
	if value: _island = ImageTexture.create_from_image(_map)
	else: _terrain = ImageTexture.create_from_image(_map)
	_map = null
	_chips.clear()
	_atlas.clear()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func track_delivery(hero: Dictionary) -> void:
	_flying = hero.courier == 2
	_delivery = 1.0 - hero.delivery_left/(6.0 if _flying else 12.0) if hero.delivery_left>0 else -1.0
	_destination = hero.pos*0.5 + Vector2(-8,5)


func _parcel() -> void:
	var p := Vector2(50,228).lerp(_destination,_delivery)
	if _flying: p.y -= 33*sin(PI*_delivery)
	for i in 4:
		var offset := Vector2(-9-i*3,2*sin(_time*6+i))
		draw_rect(Rect2((p+offset).round(),Vector2(2,1)),Color("ffe09b",0.85-i*0.17))
	p = p.round()
	draw_circle(p,9,Color("0a1d2bd9"))
	draw_circle(p,8,Color("ffcd76"),false,1)
	draw_texture_rect(AIR_MAIL if _flying else PARCEL,Rect2(p-Vector2(6,6),Vector2(12,12)),false)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))
	draw_texture(_island if _opening else _terrain, Vector2.ZERO)
	var tick := int(_time * 8)
	for i in 2:
		var x := 304 + 16 * i
		var column := (tick + i * 2) % 5
		draw_texture_rect_region(FALLS, Rect2(x,31,16,17), Rect2(column*16,0,16,16), Color("83dabf"))
		draw_texture_rect_region(FOAM, Rect2(x,48,16,16), Rect2((tick+i)%3*16,0,16,16), Color("b5e9df"))
	for i in 26:
		var y := 60 + int(fposmod(i * 17.3 + _time * 8.0, H-60))
		if (y > 157 and y < 252) or absi(y-97)<(30 if _opening else 8): continue
		var x := _river_x(y) + roundi(sin(i * 13.0) * 13)
		draw_rect(Rect2(x-2,y,3+i%4,1), Color(0.83, 1, 0.94, 0.22 + 0.15 * sin(i+_time*3)))
	for p in LIGHTS:
		var phase: float = p.x + p.y + _time * 6
		var flare := sin(phase) + cos(phase*0.64)
		for r in range(20, 3, -4):
			draw_circle(Vector2(p),r+flare,Color(1,0.59,0.18,0.048))
		for i in 5:
			var h := 6 - absi(i-2)*2 + roundi(sin(phase+i))
			draw_rect(Rect2(p.x-2+i,p.y-h,1,h),Color("ff8e3d"))
		draw_rect(Rect2(p.x-1,p.y-3,3,3),Color("fff5ac"))
	for i in 48:
		var a := i * 0.67 + _time
		var light := sin(a * 1.6 + i)
		if light < 0.24: continue
		var at := Vector2(14 + i*157%612 + 6*cos(a), 50 + i*37%222 + 5*sin(a*0.6)).floor()
		draw_circle(at, 3, Color(0.93,1,0.56,0.07*light))
		draw_rect(Rect2(at, Vector2.ONE), Color(1,1,0.68,light*0.88))
	if _delivery >= 0: _parcel()


func _paint() -> void:
	_rng.seed = 276015
	_map = Image.create_empty(W,H,false,Image.FORMAT_RGBA8)
	_meadow()
	if not _opening: _trails()
	_stream()
	_edges()
	if _opening: _ford()
	_road()
	if _opening:
		_camp(Vector2i(MID,105),OCHRE)
	else:
		_camp(CAMPS[0], OCHRE)
		_camp(CAMPS[1], IRIS)
	_sunlight()


func _ford() -> void:
	# Two equal approaches to a single dry island. The river remains fordable.
	for layer in range(3,-1,-1):
		var tone: Color = [Color("b29258"),Color("998657"),Color("7c804e"),Color("456d44")][layer]
		for sign_x in [-1,1]:
			for i in range(0,98,2):
				var x: int = MID + sign_x * roundi(30 + 84 * smoothstep(0,1,i/122.0))
				_oval(x,103+i,11+layer*3,8+layer,tone)
		_oval(MID,105,47+layer*3,26+layer*2,tone)
	for i in 1350:
		var x := _rng.randi_range(185,455)
		var y := _rng.randi_range(70,181)
		var c := _map.get_pixel(x,y)
		if c.r > c.g:
			_box(x,y,_rng.randi_range(1,4),1,c.lightened(0.09) if i%3 else c.darkened(0.1))
	for side in [-1,1]:
		for i in 7:
			var y := 118+i*9
			var x: int = MID+side*roundi(30+84*smoothstep(0,1,(y-96)/122.0))
			_stone(x-3+_rng.randi_range(-3,3),y,7,5,Color("968e6f"))
		for i in 32:
			var x: int = MID+side*_rng.randi_range(72,184)
			var y := _rng.randi_range(75,151)
			if _map.get_pixel(x,y).g > _map.get_pixel(x,y).r: _sprig(x,y)


func _box(x: int, y: int, width: int, height: int, color: Color) -> void:
	if width < 1 or height < 1: return
	var area := Rect2i(x,y,width,height).intersection(Rect2i(0,0,W,H))
	if area.has_area(): _map.fill_rect(area,color)


func _oval(x: int, y: int, rx: int, ry: int, color: Color) -> void:
	for v in range(-ry,ry+1):
		var half := roundi(rx*sqrt(1.0 - float(v*v)/(ry*ry+0.5)))
		_box(x-half,y+v,half*2+1,1,color)


func _stamp(src: Rect2i, x: int, y: int, shade := 1, tex := FOREST) -> void:
	# Match the woodland palette across the village and wilderness tilesets.
	var key := Vector4i(src.position.x,src.position.y,shade,0 if tex==FOREST else 1)
	if not _chips.has(key):
		if not _atlas.has(tex):
			var atlas := tex.get_image()
			if not atlas: return
			if atlas.is_compressed() and atlas.decompress() != OK: return
			atlas.convert(Image.FORMAT_RGBA8)
			_atlas[tex] = atlas
		var chip: Image = _atlas[tex].get_region(src)
		for j in chip.get_height():
			for i in chip.get_width():
				var c := chip.get_pixel(i,j)
				if c.a < 0.1: continue
				var out := c
				if c.g > c.b + 0.04 and c.g > c.r*0.99:
					var amount := clampf((c.g-0.27)*2.0,0.0,1.0)
					out = Color("123d40").lerp(Color("7baa51"),amount*amount)
				elif c.r > c.g * 1.2:
					out = Color("203439").lerp(Color("be8957"),c.r*c.r)
				else:
					out = Color("122e35").lerp(Color("a5b5a4"),pow(c.g,1.6))
				match shade:
					0: out = out.lerp(Color("102738"),0.45)
					1: out = out.lerp(Color("133b3d"),0.20)
					3: out = out.lerp(Color("c4e565"),0.13)
				chip.set_pixel(i,j,Color(out,c.a))
		_chips[key] = chip
	var piece: Image = _chips[key]
	_map.blend_rect(piece,Rect2i(Vector2i.ZERO,piece.get_size()),Vector2i(x,y))


func _meadow() -> void:
	_map.fill(Color("508553"))
	var palette := [Color("598b50"),Color("577f48"),Color("498250"),Color("41794e"),Color("538654")]
	for i in 600:
		var x := _rng.randi_range(0,W-1)
		var y := _rng.randi_range(25,H-1)
		for j in 12:
			_box(x+_rng.randi_range(-15,14),y+_rng.randi_range(-10,10),
				_rng.randi_range(4,16),_rng.randi_range(2,8),palette[i%5])
	for i in 6900:
		var x := _rng.randi_range(0,W-1)
		var y := _rng.randi_range(28,H-1)
		var c := _map.get_pixel(x,y)
		_box(x,y,1+i%4,1,c.lightened(0.065) if i%3 else c.darkened(0.1))
		if i%7: continue
		_box(x-1,y,5,1,c.darkened(0.21))
		for j in 3:
			var h := _rng.randi_range(1,3)
			_box(x+j,y-h,1,h,c.lightened(0.12))
			_box(x+2*j-1,y-h,1,1,c.lerp(Color("c3df78"),0.52))


func _trails() -> void:
	# Curving forks into the two clearings, and a shallower trail between them.
	for side in 2:
		var sign_x := 1 if side==0 else -1
		var cx: int = CAMPS[side].x
		var dirt := [Color("b09057"),Color("89874e"),Color("63884d")]
		for layer in range(2,-1,-1):
			var tint: Color = dirt[layer]
			var margin := 2*layer
			for i in range(0,100,2):
				var t := smoothstep(0,1,i/94.0)
				_oval(cx + roundi(sign_x * (20+52*t)), 93+i, 10+margin, 6+margin,tint)
				_oval(cx - roundi(sign_x * (27+90*t)), 91+i, 12+margin, 7+margin,tint)
			for i in range(0,115,3):
				_oval(cx+sign_x*i,97+roundi(sin(i*0.029)*5),7+margin,6+margin,tint)
			_oval(cx,97,46+margin,25+margin,tint)
		for i in 1300:
			var px := cx+_rng.randi_range(-133,118)
			var py := _rng.randi_range(71,178)
			var c := _map.get_pixel(px,py)
			_box(px,py,_rng.randi_range(1,4),1,c.lightened(0.08) if i%3 else c.darkened(0.12))
			if i%40==0 and c.g > c.r and py>92: _sprig(px,py)
		for i in range(6,84,10):
			var t := smoothstep(0,1,i/94.0)
			var dx := _rng.randi_range(-5,5)
			_stone(cx+dx+roundi(sign_x*(20+52*t))-3,92+i,7,5,Color("998e66"))
			_stone(cx-dx-roundi(sign_x*(27+90*t))-4,89+i,8,5,Color("9e986a"))


func _river_x(y: int) -> int:
	return MID + roundi(sin((y-35)*0.046)*4.0 + sin((y-32)*0.1)*2.0)


func _stream() -> void:
	for y in range(28,H):
		var x := _river_x(y)
		var rx := 20+roundi(cos(y*0.091)*3+sin(y*0.36))
		_box(x-rx-5,y,rx*2+10,1,Color("6b914e"))
		_box(x-rx-3,y,rx*2+6,1,BANK)
		_box(x-rx,y,rx*2,1,Color("3e9282"))
		_box(x-rx+2,y,rx*2-4,1,Color("4fafa2"))
		_box(x-rx+6,y,rx*2-12,1,Color("359da0"))
		_box(x-rx+8,y,rx*2-16,1,Color("287e8d"))
		for j in 2:
			_box(x+_rng.randi_range(-rx+3,rx-5),y,_rng.randi_range(2,6),1,
				Color("5bb1a6") if j%2 else Color("378a8f"))
		if y%5==0 and abs(y-97)>9:
			var k := x+(-rx-4 if _rng.randf()<0.5 else rx+1)
			_oval(k,y,4,2,BANK)
			_oval(k,y-1,3,2,Color("768b69"))
			_box(k-1,y-3,3,1,Color("a4b580"))
	for i in range(-2,3):
		_stone(MID + i*12 - 5,94 + _rng.randi_range(-2,2),11,8, Color("8c9e89"))
	for y in [68,78,119,138,151,257]:
		_sprig(_river_x(y)-28,y)
		_sprig(_river_x(y)+25,y+5)


func _stone(x: int, y: int, w: int, h: int, c: Color) -> void:
	var cut := _rng.randi_range(1,2)
	_box(x+1,y+2,w-1,h-1,Color("445950"))
	_box(x,y+cut,w,h-cut-1,c)
	_box(x+cut,y,w-2*cut,h-1,c)
	_box(x+cut,y,w-2*cut,1,c.lightened(0.13))
	_box(x+2,y+h-1,w-4,1,c.darkened(0.23))
	for i in 4:
		_box(x+_rng.randi_range(1,w-4), y+_rng.randi_range(2,h-3),1+i%2,1,c.darkened(0.09))


func _road() -> void:
	var slab := Color("818471")
	_box(0,LANE-29,W,59,Color("475b4c"))
	# Staggered stonework with thin, chipped edging.
	for row in range(-2,3):
		var start := -_rng.randi_range(6,20)
		while start < W:
			var width := _rng.randi_range(15,24)
			var c := slab.lerp(Color("c4b681") if _rng.randf()<0.5 else Color("525e53"),_rng.randf()*0.24)
			_stone(start,LANE+10*row-5,width-1,10,c)
			start += width
	for sign_y in [-1,1]:
		var edge: int = LANE + sign_y*28
		for x in range(0,W,16):
			var dx := absi(x+8-MID)
			if sign_y < 0 and (abs(dx-49)<14 or abs(dx-230)<19): continue
			_stone(x,edge-3,15,6,Color("7b8d74"))
			var tint: Color = SIDE[int(x>MID)]
			if dx>50 and dx<290:
				_box(x,edge-1,15,1,tint.lerp(slab,0.4))
			if _rng.randf()<0.62:
				for i in 5:
					_box(x+_rng.randi_range(0,10),edge+sign_y*_rng.randi_range(2,4),
						_rng.randi_range(2,6),1,Color("59864b"))
		for i in 80:
			var x := _rng.randi_range(16,624)
			if absi(x-MID)<56: continue
			var y: int = edge+sign_y*_rng.randi_range(6,15)
			_stone(x,y,7,5,Color("748567"))
	for side in 2:
		var m := 1 if side==0 else -1
		var origin := 0 if side==0 else W
		_plinth(origin + m*50,39,SIDE[side])
		_plinth(origin + m*155,29,SIDE[side])
		for x in [106,221]:
			for k in 2:
				for y in range(-7,8):
					var px: int = origin + m*(x+k*7-absi(y))
					_box(px,LANE+y,3,1,SIDE[side].lerp(slab,0.44))
	# Stone span across the stream. Warm lanterns mark both ends.
	for y in [LANE-37,LANE+29]:
		_box(278,y+3,85,10,Color("244344"))
		for i in 6:
			_stone(279+14*i,y,13,9,Color("778875"))
	for p in LIGHTS:
		_box(p.x-6,p.y+2,12,7,Color("263d3f"))
		_box(p.x-4,p.y+4,8,4,Color("566954"))
		_box(p.x-6,p.y,12,4,Color("b49962"))
		_box(p.x-4,p.y-1,8,3,Color("73503a"))
	# Worn brass crest in the crossing matches the HUD emblem.
	for dy in range(-21,22):
		for dx in range(-30,31):
			var distance := absf(dy*1.45)+absi(dx)
			if distance>29: continue
			var tint := _map.get_pixel(MID+dx,LANE+dy)
			if distance>27 or absf(distance-21)<1.2 or absf(distance-10)<1.4:
				tint=tint.lerp(Color("d4b66a"),0.54)
			elif distance>22 or distance<9:
				tint=tint.lerp(Color("335a5b"),0.54)
			_map.set_pixel(MID+dx,LANE+dy,tint)


func _plinth(x: int, radius: int, tint: Color) -> void:
	for v in range(-radius,radius+1):
		for u in range(-radius,radius+1):
			var p := Vector2(u, v*1.58)
			var d := p.length()
			if d>radius: continue
			var c := Color("6b796e")
			var seam := absf(sin(p.angle()*10))
			if radius-d<1.5 or absf(radius-d-8)<1 or (seam<0.17 and radius-d<8):
				c = Color("334e4b")
			elif radius-d<3: c = tint
			elif radius-d<8: c = Color("8e9279") if seam>0.44 else Color("a1a28b")
			_map.set_pixel(x+u,LANE+v,c)


func _camp(spot: Vector2i, accent: Color) -> void:
	var x := spot.x
	var y := spot.y
	# A broken stone circle with a low ring of patterned flags behind it.
	for i in 26:
		if i in [3,4,8,9,12,13,14,25,0]: continue
		var a := i*TAU/26
		var sx := x + roundi(cos(a)*46)
		var sy := y + roundi(sin(a)*25)
		_stone(sx-4,sy-3,9,6,Color("939573"))
		_box(sx-1,sy-2,3,1,accent)
	for side in [-1,1]:
		var sx: int = x+side*41
		var sy := y-10
		_oval(sx,sy,6,2,BANK)
		_box(sx-1,sy-23,3,23,Color("452f2a"))
		_box(sx,sy-22,1,21,Color("c59552"))
		_box(sx-6,sy-23,13,2,Color("482f30"))
		for i in 11:
			var height := 12+int(abs(i-5)*0.7)
			_box(sx+i-5,sy-21,1,height,accent.darkened(0.56))
			_box(sx+i-5,sy-20,1,height-2,accent.darkened(0.28))
		for j in range(-3,4):
			var a := 3-absi(j)
			_box(sx-a,sy-15+j,a*2+1,1,accent.lightened(0.45))
		_box(sx-1,sy-16,3,3,accent.darkened(0.42))
		_box(sx-1,sy-25,3,2,Color("ffcd74"))
	for i in 24:
		_box(x+_rng.randi_range(-34,33), y+_rng.randi_range(-14,14), 2,1,Color("bf9c63"))


func _edges() -> void:
	for j in 3:
		for i in range(-1,22):
			var x := i*31+_rng.randi_range(-9,9)
			if absi(x+32-MID)<46: continue
			_trees(x,-15+14*j+_rng.randi_range(-5,4),j)
			if j<2: _trees(x,251+j*12+_rng.randi_range(-4,7),1-j)
	for side in 2:
		for i in 12:
			var x := _rng.randi_range(-46,-35) if side==0 else _rng.randi_range(614,626)
			var y := i*20 + _rng.randi_range(-3,4)
			if abs(y+26-LANE)>28: _trees(x,y,1+i%2)
		var origin := 0 if side==0 else W
		var m := 1 if side==0 else -1
		for pos in [Vector2i(50,85),Vector2i(130,76),Vector2i(268,75),Vector2i(172,153),
				Vector2i(45,257),Vector2i(122,269),Vector2i(197,263),Vector2i(267,276)]:
			var x: int = origin + m*pos.x
			_stamp(Rect2i(96,128,32,32),x-16,pos.y-24,2)
		for pos in [Vector2i(30,96),Vector2i(122,78),Vector2i(263,63),Vector2i(271,258)]:
			_stamp(Rect2i(16,48,16,48),origin+m*pos.x-8,pos.y-44,2,RUINS)
		for j in 98:
			var x := _rng.randi_range(22,289)
			var y := _rng.randi_range(61,82) if j%2 else _rng.randi_range(251,281)
			if (j%2 and absi(x-205)<57) or (x>264 and y<257): continue
			_sprig(origin+m*x,y)
		for p in [Vector2i(40,115),Vector2i(88,91),Vector2i(135,78),Vector2i(265,85),
				Vector2i(204,148),Vector2i(58,250),Vector2i(144,257),Vector2i(251,261)]:
			var x: int = origin+m*p.x
			for k in 6:
				var fx := x+_rng.randi_range(-12,9)
				var fy: int = p.y+_rng.randi_range(-3,6)
				_sprig(fx,fy)
				_box(fx,fy,3,2,Color("fb9b50") if p.x%3 else Color("d995ea"))
				_box(fx+1,fy-1,2,2,Color("fdecb3"))


func _trees(x: int, y: int, shade: int) -> void:
	_stamp(Rect2i(64 if _rng.randf()<0.45 else 0,32,64,48),x,y,shade)


func _sprig(x: int, y: int) -> void:
	var chip: Vector2i = [Vector2i(16,160),Vector2i(64,176),Vector2i(144,160),Vector2i(80,160)][_rng.randi_range(0,3)]
	_stamp(Rect2i(chip,Vector2i(16,16)),x-8,y-12,_rng.randi_range(1,3))


func _sunlight() -> void:
	for y in range(29,H):
		var shade_y := clampf((absf(y-159)-89)/43.0,0.0,1.0)
		for x in W:
			var edge := maxf(shade_y,clampf((absi(x-MID)-255)/65.0,0.0,1.0))
			var ray := sin(x*0.047+y*0.034) + 0.7*sin(x*0.026-y*0.042)
			var glow := maxf(0,ray-0.42)*0.083
			var color := _map.get_pixel(x,y).lerp(Color("ffe789"),glow)
			_map.set_pixel(x,y,color.lerp(Color("092633"),edge*0.62))
