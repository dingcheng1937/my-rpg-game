extends Node2D
## World-space presentation. No combat decisions or animation timers live on the units.

const Data = preload("res://scenes/wave_trial/wave_data.gd")
const Art = preload("res://scenes/frontline/opening_art.gd")
const Rules = preload("res://scenes/frontline/lane_rules.gd")
const SQUADS := {
	"melee": [
		{"walk": preload("res://Sprites/Actor/Characters/GladiatorBlue/SeparateAnim/Walk.png"),
		"attack": preload("res://Sprites/Actor/Characters/GladiatorBlue/SeparateAnim/Attack.png")},
		{"walk": preload("res://Sprites/Actor/Characters/RedGladiator/SeparateAnim/Walk.png"),
		"attack": preload("res://Sprites/Actor/Characters/RedGladiator/SeparateAnim/Attack.png")},
	],
	"ranged": [
		{"walk": preload("res://Sprites/Actor/Characters/NinjaBlue/SeparateAnim/Walk.png"),
		"attack": preload("res://Sprites/Actor/Characters/NinjaBlue/SeparateAnim/Attack.png")},
		{"walk": preload("res://Sprites/Actor/Characters/NinjaRed/SeparateAnim/Walk.png"),
		"attack": preload("res://Sprites/Actor/Characters/NinjaRed/SeparateAnim/Attack.png")},
	],
}
const INK := Color("#141c2a")
const GOLD := Color("#ffcf65")
const PALE := Color("#fff4c5")
const TEAM := [Color("#42ede7"), Color("#ff6646"), GOLD]
const FLAGS := [
	[Color("#1a4166"),Color("#117bab"),Color("#16c6dc"),Color("#7ffcf6"),Color("#e1ffef")],
	[Color("#692340"),Color("#ae2740"),Color("#f45534"),Color("#ffac51"),Color("#fff5a3")],
]
const STONE := {
	"x": INK, "d": Color("#2d374b"), "s": Color("#526077"), "m": Color("#828b96"),
	"l": Color("#c0c5b8"), "h": Color("#f8f4cc"), "b": Color("#874338"),
	"g": Color("#c47a42"), "y": Color("#ffce6f"), "w": Color("#fffdde"),
}
# Half-sprites, mirrored about the final column. Digits select team colours.
const TOWER := [
	" xx   xxx    ", "xygx xyygx   ", "xlgx xmgdx   ", "xmsxxxmsdxxxx",
	"xllmmmmllllll", "xssddgsdggggg", " xxxxxxxxxxxx", " xyyggbyyyyyy",
	"  xgdbxggxbyg", "  xssdxgdxggg", "   xdxgbx0001", "   xsdxbx0122",
	"   xmsxbx1223", "   xdsxbx1123", "   xssxbx1122", "   xmsxbx1121",
	"   xssxgbx111", "  xlddsxgbx01", "  xmsmdsxgbx0", "  xsddsddxgbx",
	"  xxxxxxxxbbb", " xygbyyyyyyyy", " xgdbgggggggg", " xxxxxxxxxxxx",
	"xlmlldmlllldm", "xmsmsdsssmmds", "xsddddddddddd", "xxxxxxxxxxxxx",
]
const CORE := [
	"    x              ", "   xyx             ", "  xhygx            ",
	"  xy2gx            ", "  xg2bx            ", "  xg1bx   xx       ",
	"  xg0bxxxxygx      ", "  xgxbxygbxgbxxxxxx", "  xygyxgbdxsxyyyyyy",
	" xlhmgxsddxsxgggggg", " xmsdbxgbyxxxxxxxxx", " xssxdxyggggyyyyyyy",
	" xddxdbxbbbbggggggg", " xygbyxxxxxxbxxxxxx", " xggbxllmmmsxgxxxxg",
	" xbdxmsdsdddxg0xx02", " xllmxdddsdsxg10023", " xmsdxxygxmdxg21123",
	" xssdxg1bxsdxg11112", " xygyxg0bxddxgb0111", "xyggbxxxxxggdxgb000",
	"xgddbxllllllllxxxxb", "xlmmsxmsmmsddsyyyym", "xmsddxssdddddxggggg",
	"xddddddxxxxxddddddd", "xxxxxxxxxxxxxxxxxxx",
]
const CRYSTAL := [
	"       x       ", "      x4x      ", "     x443x     ", "    x4w331x    ",
	"   x44w3321x   ", "  x344w33221x  ", " x3444w332221x ", "x3444443322210x",
	"x344wwww332210x", "x2333444332210x", " x23334432210x ", " x12334322210x ",
	"  x123432210x  ", "  x122322110x  ", "   x1222110x   ", "   x1122110x   ",
	"    x11210x    ", "     x121x     ", "      x1x      ", "       x       ",
]
const CART := [
	"                  xxx  ", "                xxyygx ", "             xxxxmmmgx ",
	"          xxxygsssdxgx ", "       xxxxllgssddxxbx ", "    xxxlmmgsddxxxx  x  ",
	"   xllmssdbxxx         ", " xyyggbbbbgyx   xx     ", " xygbxyyygbgxxxxygx    ",
	" xg21xg00bxgyyyy2bx    ", " xg12xg21bxggggg1bx    ", " xgbbgg11ggbbbbbbbx    ",
	" xddxxxxbbbbbxxxxxx    ", "   xyggbx   xyggbx     ", "   xgxybx   xgxybx     ",
	"   xgbgbx   xgbgbx     ", "    xxxx     xxxx      ",
]
const RUIN := [
	"    xx       ", "   xmsx xx   ", "   xsdxxmdx  ", " xxsdxggxdxxx",
	"xlmxsxbbxddmd", "xsddxxsdxmmss", " xdsdmdsdsddd", "  xxxxxxxxxxx",
]
const BAR_SIZES := {
	"khan":Vector3(54,5,68), "outrunner":Vector3(39,4,43),
	"hero":Vector3(54,5,63), "tower":Vector3(66,5,106), "core":Vector3(84,6,125),
	"siege":Vector3(38,4,45), "eye":Vector3(50,4,67), "slime":Vector3(28,3,37),
}

var _art := {}
var _masks := {}
var _time := 0.0
var _units: Array = []
var _poses := {}
var _hover := -1
var _target := -1
var _guarded := [false, false]
var _level_font := SystemFont.new()


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	_level_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Arial"])
	_level_font.font_weight = 700
	for team in 2:
		_art[team] = {
			"tower": _sprite(TOWER, team, true), "core": _sprite(CORE, team, true),
			"gem": _sprite(CRYSTAL, team), "siege": _sprite(CART, team),
			"ruin": _sprite(RUIN, team, true),
		}
	for def in Data.HEROES.values():
		for key in ["walk","idle","attack"]: _make_mask(def.tex[key])
	for id in Art.CELLS:
		_make_mask(Art.sprite(id))
		for pose in Art.CELLS[id]: _make_mask(Art.sprite(id,pose))
	for def in Data.ENEMIES.values():
		if def.tex.has("grid"): _make_mask(def.tex.grid)
	for pair in SQUADS.values():
		for def in pair:
			for sheet in def.values(): _make_mask(sheet)


func _sprite(rows: Array, team: int, mirror := false) -> Texture2D:
	var w: int = rows[0].length()
	var image := Image.create_empty(w * 2 - 1 if mirror else w, rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			var code: String = rows[y][x]
			if code == " ": continue
			var color: Color = FLAGS[team][int(code)] if code.is_valid_int() else STONE[code]
			image.set_pixel(x, y, color)
			if mirror and x < w-1:
				image.set_pixel(w*2-2-x, y, color.darkened(0.17) if code!="x" else INK)
	var texture := ImageTexture.create_from_image(image)
	_make_mask(texture)
	return texture


func _make_mask(texture: Texture2D) -> void:
	if _masks.has(texture): return
	var source := texture.get_image()
	if source == null or source.is_empty(): return
	if source.is_compressed() and source.decompress() != OK: return
	var white := Image.create_empty(source.get_width(),source.get_height(),false,Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	var mask := Image.create_empty(source.get_width(),source.get_height(),false,Image.FORMAT_RGBA8)
	mask.blit_rect_mask(white,source,Rect2i(Vector2i.ZERO,source.get_size()),Vector2i.ZERO)
	_masks[texture] = ImageTexture.create_from_image(mask)


func sync(units: Array, target_id: int, hover_id: int, delta: float) -> void:
	if units.is_empty(): _time = 0.0
	_time += delta
	_target = target_id
	_hover = hover_id
	_units = units.filter(func(u): return u.seen)
	_units.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	_guarded.fill(false)
	var current := {}
	for u in _units:
		if u.kind == "tower" and u.hp > 0: _guarded[u.team] = true
		var hp := clampf(u.hp / float(u.max_hp), 0, 1)
		var pose: Dictionary = _poses.get(u.id, {"hp":hp,"windup":-1.0,"swing":0.0,"ruin":0.0})
		pose.hp = maxf(hp, move_toward(pose.hp, hp, delta*0.75))
		pose.swing = maxf(0,pose.swing-delta)
		if pose.get("fired",u.fired) != u.fired and u.stun <= 0: pose.swing = 0.19
		if u.first_wave:
			pose.swing = 0.19 * u.swing_left / maxf(0.001,u.swing_time) if not u.moving and u.windup < 0 and u.get("cast_slot",-1) < 0 else 0.0
		pose.fired = u.fired
		pose.ruin = pose.ruin + delta if hp <= 0 else 0.0
		current[u.id] = pose
	_poses = current
	queue_redraw()


func _draw() -> void:
	var heroes := []
	# Only exposed after the opposing caster has turned and started winding up.
	for u in _units:
		if u.team != 1 or u.kind != "hero" or u.hp <= 0 or u.cast_left < 0 or u.first_wave: continue
		if u.cast_slot == 1 and u.book[1].target == "ground":
			var at: Vector2 = u.cast_pos
			var radius: float = u.book[1].radius
			draw_circle(at,radius,Color("f8493038"))
			for n in 24:
				var start := n * TAU/24.0
				draw_arc(at,radius,start,start+0.16,4,INK,4.0)
				draw_arc(at,radius,start,start+0.16,4,Color("ff9972"),2.0)
			draw_arc(at,radius-4,-PI/2,u.cast_progress*TAU-PI/2,48,Color("fff4bf"),2.0)
	for u in _units:
		if u.kind in ["tower","core"]: _building(u)
	for u in _units:
		if u.hp <= 0 or u.kind in ["tower","core"]: continue
		if u.kind == "hero":
			heroes.append(u)
			continue
		var radius := 21 if u.kind in ["eye","siege","khan"] else 13
		_base(u,radius)
		_actor(u, _poses[u.id].swing/0.19)
	var opening: bool = not _units.is_empty() and _units.front().first_wave
	if not opening:
		for u in _units:
			if u.hp > 0 and u.kind != "hero": _bar(u)
	# Both heroes stay in front of troops. Draw their bars last, even in a melee.
	for hero in heroes: _base(hero,21)
	for hero in heroes: _actor(hero,_poses[hero.id].swing/0.19)
	if opening:
		_opening_bars(heroes)
		return
	if heroes.size() == 2:
		var gap: Vector2 = (heroes[0].pos - heroes[1].pos).abs()
		if gap.x < 82 and gap.y < 65:
			# Fit two nameplates side by side above the higher of the two heroes.
			var mid := clampf((heroes[0].pos.x + heroes[1].pos.x)*0.5,81,1199)
			var left := 0 if heroes[0].pos.x < heroes[1].pos.x else 1
			var high: float = heroes[0].pos.y
			for i in 2:
				var anchor := Vector2(mid + (-41 if i == left else 41),high)
				_bar(heroes[i],anchor - heroes[i].pos)
			return
	for hero in heroes: _bar(hero)


func _opening_bars(heroes: Array) -> void:
	# Reserve the hero plates, then lift a crowded creep's bar only as far as
	# necessary. All bars render above sprites, including the selected creep.
	var occupied: Array[Rect2] = []
	var order := heroes.duplicate()
	var shifts := {}
	for u in _units:
		if u.hp > 0 and u.kind != "hero": order.append(u)
	for u in order:
		var size: Vector3 = BAR_SIZES.get(u.kind,Vector3(26,3,37))
		var shift := Vector2.ZERO
		var rect := Rect2(u.pos.x-size.x/2-3,u.pos.y-size.z-2,size.x+6,size.y+5)
		if u.kind == "hero":
			rect = Rect2(u.pos.x-42,u.pos.y-69,84,21)
		elif u.kind=="khan": rect.size.y += 4
		for pass_id in range(occupied.size()+1):
			var overlap := false
			for reserved in occupied:
				if not reserved.intersects(rect): continue
				var offset := reserved.position.y - rect.end.y - 1
				if rect.position.y + offset < 66:
					shift.x += reserved.end.x - rect.position.x + 1
					rect.position.x = reserved.end.x + 1
				else:
					shift.y += offset
					rect.position.y += offset
				overlap = true
			if not overlap: break
		occupied.append(rect)
		shifts[u.id] = shift
		if shift.length()>6:
			var anchor: Vector2 = u.pos-Vector2(0,size.z-2)
			draw_line(anchor,anchor+shift,INK,3)
			draw_line(anchor,anchor+shift,TEAM[u.team],1)
	for u in order: _bar(u,shifts[u.id])


func _base(u: Dictionary, radius: float) -> void:
	var p: Vector2 = u.pos.round()
	var shadow := Color("#0b172580")
	draw_rect(Rect2(p-Vector2(radius,3), Vector2(radius*2,6)), shadow)
	for sign_y in [-1,1]:
		draw_rect(Rect2(p+Vector2(-radius*0.72,3 if sign_y>0 else -5), Vector2(radius*1.44,2)), shadow)
	var marked: bool = u.id == _target or u.id == _hover
	if not marked and u.kind != "hero": return
	var tint: Color = TEAM[u.team] if u.kind == "hero" else GOLD
	var ring := PackedVector2Array()
	for i in 33:
		ring.append(p+(Vector2.from_angle(TAU*i/32.0)*Vector2(radius+6,radius*0.46)).round())
	draw_polyline(ring,Color(tint,0.18),7)
	draw_polyline(ring,INK,4)
	draw_polyline(ring,tint,2)
	for side in [-1,1]: _spark(p+Vector2(side*(radius+6),0),4 if marked else 3,GOLD if marked else tint)


func _spark(p: Vector2, r: float, c: Color) -> void:
	draw_rect(Rect2(p-Vector2(r,1),Vector2(2*r,2)),c)
	draw_rect(Rect2(p-Vector2(1,r),Vector2(2,2*r)),c)
	draw_rect(Rect2(p-Vector2.ONE,Vector2(2,2)),PALE)


func _building(u: Dictionary) -> void:
	var p: Vector2 = u.pos.round()
	var core: bool = u.kind == "core"
	var texture: Texture2D = _art[u.team][u.kind if u.hp>0 else "ruin"]
	var size := texture.get_size() * (4 if core and u.hp<=0 else 3)
	var rect := Rect2(p+Vector2(-floorf(size.x/2.0),5-size.y),size)
	_base(u,54 if core else 37)
	draw_texture_rect(texture,rect,false)
	var tint: Color = TEAM[u.team]
	if u.hp<=0:
		var age: float = _poses[u.id].ruin
		var fade := clampf(1-age/2.5,0,1)
		if fade>0:
			for i in 16:
				var debris := Vector2(sin(8.3*i)*30, -age*(10+i*1.5)-9)
				draw_rect(Rect2(p+debris.round(),Vector2.ONE*(2+i%4)), Color(GOLD if i%3==0 else INK,fade))
		return
	if u.flash>0: draw_texture_rect(_masks[texture],rect,false,Color(1,1,0.92,u.flash*0.65))
	var phase: float = _time*3.0 + u.id
	var center := p + Vector2(0,(-78 if core else -74)+roundf(sin(phase)*2))
	var gem: Texture2D = _art[u.team].gem
	var gem_size := gem.get_size()*(3 if core else 1)
	for i in 3:
		draw_circle(center,gem_size.x*(0.95-i*0.23),Color(tint,0.10+i*0.08))
	var gem_rect := Rect2((center-gem_size/2).round(),gem_size)
	draw_texture_rect(gem,gem_rect,false)
	if u.windup>0: draw_texture_rect(_masks[gem],gem_rect,false,Color(1,1,0.9,u.windup*0.9))
	if core:
		for i in 6:
			var t := fposmod(_time*0.55+i*0.69,1.0)
			var offset := Vector2(cos(i*2.71+t)*34,-46-58*t)
			_spark(p+offset.round(),2+roundf(2*sin(PI*t)),tint)


func _actor(u: Dictionary, swing: float) -> void:
	var p: Vector2 = u.pos
	var phase: float = _time + u.id*0.637
	var facing: Vector2 = u.dir
	var hero: bool = u.kind == "hero"
	var charge: float = maxf(u.windup,0)
	if hero:
		var point: Vector2 = p + Vector2(0,-21)
		if u.hero_id == "wind_hunter":
			var tip := point + facing * 37
			var side := facing.orthogonal()*4.0
			var wing := tip - facing*7
			draw_polyline(PackedVector2Array([wing+side,tip,wing-side]),INK,5)
			draw_polyline(PackedVector2Array([wing+side,tip,wing-side]),TEAM[u.team],2)
		if u.immune > 0:
			draw_arc(point, 31, 0, TAU, 36, Color("ffce59"), 2.0)
			draw_arc(point, 33, phase*3, phase*3+1.8, 18, Color("ffefab"), 2.5)
		elif u.spell_shield and u.shield_left <= 0:
			draw_arc(point, 31, -2.8, -0.35, 26, Color("9cbeff"), 2.0)
		if u.cast_slot >= 0 and u.cast_left >= 0:
			charge = u.cast_progress
			var arc_tint := GOLD if u.team == 0 else Color("ff7363")
			draw_arc(point,29,-PI/2,TAU-PI/2,32,INK,4.0)
			draw_arc(point,29,-PI/2,TAU*charge-PI/2,32,arc_tint,3.0)
			_spark(point+Vector2.from_angle(TAU*charge-PI/2)*29,4.0,PALE)
		if u.stacks > 0:
			for i in u.stacks:
				_spark(point + Vector2.from_angle(phase*2 + TAU*i/u.stacks)*Vector2(24,15),3,GOLD)
	if u.slow > 0:
		var shade := Color("64ddf0")
		for dx in [-7, 7]:
			var at := p + Vector2(dx, 5 + sin(phase*9)*2)
			var mark := PackedVector2Array([at-Vector2(4,3),at+Vector2(0,1),at+Vector2(4,-3)])
			draw_polyline(mark,INK,5.0)
			draw_polyline(mark,shade,2.0)
	if u.stun>0:
		charge = 0
		swing = 0
	if u.team == 2 and not u.moving and charge == 0 and swing == 0 and u.hp == u.max_hp:
		facing = Vector2.DOWN
	p += facing*(swing*5-charge*3)
	if u.first_wave and (hero or u.team == 2):
		Art.paint(self,u,p,phase,charge,swing,u.id==_target or u.id==_hover,_masks)
		return
	var texture: Texture2D
	var region: Rect2
	var pixels := 3 if hero else 2
	var reversed := false
	if u.kind == "siege":
		texture = _art[u.team].siege
		region = Rect2(Vector2.ZERO,texture.get_size())
		reversed = facing.x<0
		if u.moving: p.y -= int(phase*12)%2
	else:
		var col := 1 if facing.y<0 else 0
		if absf(facing.x)>absf(facing.y): col = 2 if facing.x<0 else 3
		var row := 0
		if hero or SQUADS.has(u.kind):
			var sheets: Dictionary = Data.HEROES[u.hero_id].tex if hero else SQUADS[u.kind][u.team]
			if charge>0.4 or swing>0:
				texture = sheets.attack
			elif u.moving:
				texture = sheets.walk
				row = int(phase*10)%4
			else:
				texture = sheets.get("idle",sheets.walk)
				p.y -= sin(phase*3.6)
		else:
			texture = Data.ENEMIES[u.kind].tex.grid
			row = int(phase*(7.0 if u.moving else 3.0))%(texture.get_height()>>4)
			if u.kind=="eye":
				pixels = 3
				p.y -= 7+sin(phase*4)*3
		region = Rect2(col*16,row*16,16,16)
	var size := region.size*pixels
	var origin := (p-Vector2(size.x/2,size.y)).round()
	if reversed: size.x *= -1
	var marked: bool = u.id==_target or u.id==_hover
	var mask: Texture2D = _masks.get(texture,texture)
	if marked or hero:
		var border := Color("#8f2333") if hero and u.team==1 else INK
		for offset in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			draw_texture_rect_region(mask,Rect2(origin+offset*2,size),region,GOLD if marked else border)
	var rect := Rect2(origin,size)
	draw_texture_rect_region(texture,rect,region,Color("#adbeed") if u.stun>0 else Color.WHITE)
	if u.flash>0: draw_texture_rect_region(mask,rect,region,Color(1,0.98,0.88,u.flash*0.82))
	elif charge>0: draw_texture_rect_region(mask,rect,region,Color(TEAM[u.team],charge*0.36))
	if u.kind=="melee":
		var side := -1 if facing.x<0 else 1
		var hand := p.round()+Vector2(10*side,-9)
		var tip := hand+Vector2(6*side,-13)
		if swing>0:
			tip = hand+(facing*14).round()
			var a := facing.angle()
			draw_arc(p+Vector2(0,-14),20,a-0.8,a+0.8,6,Color(PALE,swing),3)
		draw_line(hand,tip,INK,6)
		draw_line(hand,tip,Color("#e7f5f1"),3)
		draw_rect(Rect2(hand-Vector2(5,1),Vector2(10,3)),GOLD)
		draw_rect(Rect2(p.round()+Vector2(-6,-27),Vector2(12,3)),TEAM[u.team])


func _bar(u: Dictionary, shift := Vector2.ZERO) -> void:
	var size: Vector3 = BAR_SIZES.get(u.kind,Vector3(26,3,37))
	var ratio := clampf(u.hp/float(u.max_hp),0,1)
	var hero: bool = u.kind=="hero"
	var p: Vector2 = (u.pos+shift-Vector2(size.x/2,size.z)).round()
	if hero: p.x += 9 if u.team==0 else -9
	var tint: Color = TEAM[u.team]
	draw_rect(Rect2(p,Vector2(size.x,size.y+(4 if hero else 0))).grow(2),INK)
	draw_rect(Rect2(p,Vector2(size.x,size.y)),Color("#553439"))
	draw_rect(Rect2(p,Vector2(ceilf(size.x*_poses[u.id].hp),size.y)),PALE)
	draw_rect(Rect2(p,Vector2(ceilf(size.x*ratio),size.y)),tint)
	draw_rect(Rect2(p,Vector2(ceilf(size.x*ratio),1)),Color(1,1,1,0.5))
	if hero:
		var mana := clampf(u.mp / maxf(1.0,u.max_mp),0.0,1.0)
		draw_rect(Rect2(p+Vector2(0,size.y+1),Vector2(ceilf(size.x*mana),3)),Color("#6397ff"))
		if u.first_wave and u.windup > 0:
			# Leave the bar empty on release. Its disappearance is the move cue.
			draw_rect(Rect2(p+Vector2(0,10),Vector2(size.x,4)),INK)
			draw_rect(Rect2(p+Vector2(1,11),Vector2(ceilf((size.x-2)*u.windup),2)),GOLD)
		# Mirrored badges give each team a stable cue independent of bar colour.
		var badge := p + Vector2(-20 if u.team==0 else size.x+2,-4)
		draw_rect(Rect2(badge-Vector2.ONE,Vector2(20,19)),INK)
		draw_rect(Rect2(badge,Vector2(18,17)),tint)
		draw_rect(Rect2(badge+Vector2.ONE,Vector2(16,15)),FLAGS[u.team][0])
		draw_string(_level_font,badge+Vector2(0,13),str(u.level),HORIZONTAL_ALIGNMENT_CENTER,18,12,PALE)
	if u.kind=="khan":
		draw_rect(Rect2(p+Vector2(0,size.y+1),Vector2(size.x,3)),INK)
		draw_rect(Rect2(p+Vector2(0,size.y+1),Vector2(size.x*u.mp/u.max_mp,3)),Color("#6397ff"))
	if u.kind in ["melee","ranged","siege"] and u.team == 0 and Rules.can_deny(u.hp,u.max_hp):
		draw_rect(Rect2(p+Vector2(-6,0),Vector2(4,4)),INK)
		draw_rect(Rect2(p+Vector2(-5,1),Vector2(2,2)),GOLD)
	if u.kind=="core" and _guarded[u.team]:
		var lock := p+Vector2(size.x*0.5,-8)
		draw_rect(Rect2(lock-Vector2(6,5),Vector2(12,10)),INK)
		draw_rect(Rect2(lock-Vector2(3,8),Vector2(6,7)),INK)
		draw_rect(Rect2(lock-Vector2(4,3),Vector2(8,6)),GOLD)
		draw_rect(Rect2(lock-Vector2(2,6),Vector2(4,4)),GOLD,1)
		draw_rect(Rect2(lock-Vector2(1,1),Vector2(2,3)),INK)
	if u.stun>0:
		for i in 3:
			var orbit := Vector2.from_angle(_time*5+i*TAU/3)*Vector2(11,3)
			_spark(p+Vector2(size.x/2,-9)+orbit.round(),3,GOLD)
	elif u.id==_target or u.id==_hover:
		var tip := p+Vector2(size.x/2,-5-roundf(sin(_time*4.8)*2))
		draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-6,-6),tip+Vector2(6,-6)]),GOLD)
