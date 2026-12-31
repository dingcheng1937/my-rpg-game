extends RefCounted
## Journey landmarks live below the fog and actors. All animation samples the
## field clock, so tactical pause freezes the fire, sparks and standards too.
const STONE := [Color("5f6468"), Color("8a7971"), Color("585f69")]
const FLAME := [Color("b73c29"), Color("f36324"), Color("ffb42e"), Color("fff398")]
const SHADE := Color("152031")
const HOUSE := preload("res://Sprites/Backgrounds/Tilesets/TilesetHouse.png")


static func draw(f) -> void:
	var b = f.b
	var visible: Rect2 = f._view.grow(230)
	if visible.has_point(b.fire_pos):
		_bivouac(f, b.fire_pos)
	if visible.has_point(b.camp_pos):
		_banner(f, b.camp_pos + Vector2(-139,-29), false)
		_sign(f, b.camp_pos + Vector2(127,72))
	if visible.has_point(b.elite_pos):
		for side: int in [-1,1]:
			_banner(f, b.elite_pos + Vector2(side*124,-72), true)
	_sign(f, b.fire_pos + Vector2(246,82))


static func _sign(f, p: Vector2) -> void:
	# Hand-painted trailhead arrow pointing east. No screen-space hit box.
	f.draw_rect(Rect2(p-Vector2(9,1),Vector2(29,6)),Color("243b2d8f"))
	f.draw_rect(Rect2(p-Vector2(5,47),Vector2(10,48)),SHADE)
	f.draw_rect(Rect2(p-Vector2(3,45),Vector2(5,45)),Color("966342"))
	for row in range(-4,5):
		var x := 11 - absi(row)
		var y := p.y-33+row*3
		f.draw_rect(Rect2(p.x-23,y,x*3+23,3),SHADE)
		if absi(row)<4:
			f.draw_rect(Rect2(p.x-20,y,x*3+16,3),Color("e8b468") if row==-3 else Color("a56439"))
		if absi(row)<3:
			f.draw_rect(Rect2(p.x+x*3-19,y,8,3),Color("fff0a6"))
	for x in [-15,-4]:
		f.draw_rect(Rect2(p.x+x,p.y-33,4,4),Color("553b32"))


static func _banner(f, p: Vector2, elite: bool) -> void:
	var height := 79 if elite else 61
	var top := p + Vector2.UP*height
	f.draw_rect(Rect2(p-Vector2(14,1),Vector2(45,7)),Color("20312899"))
	f.draw_rect(Rect2(top-Vector2(5,3),Vector2(10,height+5)),SHADE)
	f.draw_rect(Rect2(top-Vector2(3,0),Vector2(4,height)),Color("e5ad60"))
	for i in 2:
		f.draw_rect(Rect2(p-Vector2(7,8+i*6),Vector2(14,4)),Color("795044"))
	var sheet: Texture2D = f.FLAG if elite else f.PENNANT
	var src := Rect2(int(f._time*6)%4*16,0,16,16)
	var scale := 4 if elite else 3
	f.draw_texture_rect_region(sheet,Rect2(top-Vector2(3,2)*scale,Vector2.ONE*16*scale),src)
	f._gem(top,9,SHADE)
	f._gem(top,6,Color("ffe596"))
	if elite:
		f._gem(top,3,Color("c22033"))
		f.draw_rect(Rect2(top+Vector2(-11,14),Vector2(6,39)),Color("9d2034"))
		f.draw_rect(Rect2(top+Vector2(-11,47),Vector2(6,4)),Color("ffcf70"))


static func _bivouac(f, p: Vector2) -> void:
	var tent := p+Vector2(-191,-27)
	f.draw_rect(Rect2(tent+Vector2(-52,-9),Vector2(125,14)),Color("243b2d80"))
	f.draw_texture_rect_region(HOUSE,Rect2(tent-Vector2(60,120),Vector2(120,120)),Rect2(0,112,48,48))
	f.draw_texture_rect_region(HOUSE,Rect2(tent+Vector2(-73,-29),Vector2(32,32)),Rect2(256,208,16,16))
	f.draw_texture_rect_region(HOUSE,Rect2(tent+Vector2(-51,-20),Vector2(32,32)),Rect2(272,208,16,16))
	var lamp := tent + Vector2(32,-22)
	f.draw_rect(Rect2(lamp-Vector2(3,21),Vector2(6,48)),SHADE)
	f.draw_rect(Rect2(lamp-Vector2(2,20),Vector2(3,45)),Color("b97844"))
	f.draw_circle(lamp, 19+sin(f._time*6)*2, Color("ffb6384a"))
	f._gem(lamp, 13, SHADE)
	f._gem(lamp, 10, Color("ff852e"))
	f._gem(lamp, 7, Color("ffda52"))
	f._gem(lamp, 4, Color("fffcc4"))
	fire_ring(f,p)
	fire_pit(f,p)


static func fire_ring(f, p: Vector2) -> void:
	# The broken ring marks the exact rest range, independent of selection.
	var r: float = f.b.FIRE_RADIUS
	var safe: bool = f.b.fire_safe() if f.b.mode == "defense" else f.b.rest_blocker().is_empty()
	var light := Color("ffd27e") if safe else Color("ecdca8")
	for i in 32:
		var angle := TAU*i/32.0
		var a := p + Vector2.from_angle(angle-0.063)*r
		var z := p + Vector2.from_angle(angle+0.063)*r
		f.draw_line(a,z,Color("452b2688"),4)
		f.draw_line(a,z,Color(light,0.8),2)
		if i%8==0:
			var tip := p + Vector2.from_angle(angle)*r
			f._gem(tip,7,SHADE)
			f._gem(tip,5,light)


static func fire_pit(f, p: Vector2) -> void:
	# Pixel art fire pit, drawn in a three-pixel grid.
	f.draw_set_transform(p,0,Vector2(3,3))
	var t: float = floorf(f._time*14.0)/14.0
	for radius in range(48,5,-3):
		f.draw_circle(Vector2(0,-6),radius+2*sin(t*8),Color(1.0,0.54,0.12,0.043))
	for y in range(-7,8):
		var span := roundi(17*sqrt(1.0-y*y/60.0))
		f.draw_rect(Rect2(-span,y,span*2,1),Color("362934"))
	for i in range(7,14): _stone(f,i)
	for side in [-1,1]:
		for i in range(-10,10):
			var y := roundi(i*side*0.4)
			f.draw_rect(Rect2(i,y-2,1,5),Color("321e28"))
			f.draw_rect(Rect2(i,y-1,1,3),Color("874231"))
			f.draw_rect(Rect2(i,y-1,1,1),Color("ffa240"))
	for i in 7: _stone(f,i)
	for layer in 4:
		for j in range(-1,2):
			var a := t*9 + j*2.3
			var h := roundi(16 + 3*sin(a) + 2*cos(1.6*a) - abs(j)*7 - layer*3)
			for y in h:
				var k := float(y)/h
				var dx := roundi(sin(a-y*0.33)*k*2.0) + j*(4-layer)
				var w := roundi((4.0-layer*0.48)*(1.0-k*k))
				f.draw_rect(Rect2(dx-w,-y-1,2*w+1,1),FLAME[layer])
	for i in 11:
		var life := fposmod(t*0.76+i/11.0,1.0)
		var q := Vector2(5*sin(7*life+i*4)+life*5,-6-24*life).round()
		f.draw_rect(Rect2(q,Vector2.ONE),Color("ffef98",sin(PI*life)))
	f.draw_set_transform(Vector2.ZERO)


static func _stone(f, i: int) -> void:
	var p := (Vector2.from_angle((i+0.5)*TAU/14)*Vector2(15,7)).round()
	f.draw_rect(Rect2(p-Vector2(3,2),Vector2(6,4)), SHADE)
	f.draw_rect(Rect2(p-Vector2(2,3),Vector2(4,6)), SHADE)
	f.draw_rect(Rect2(p-Vector2(2,2),Vector2(4,3)), STONE[i%3])
	f.draw_rect(Rect2(p-Vector2(2,2),Vector2(3,1)), Color("ffc67c"))
