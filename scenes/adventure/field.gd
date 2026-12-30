extends "res://scenes/hunt/field.gd"
## Keep Hunt's combat, fog, selection and effects layers. Terrain comes from
## the player's authored map; only the landmark lights and pennants animate.

const WorldTerrain = preload("res://scenes/adventure/world_terrain.gd")
const RUIN_SHEET := preload("res://Sprites/Backgrounds/Tilesets/TilesetVillageAbandoned.png")
const BLUE_FLAG := preload("res://Sprites/Backgrounds/Animated/Flag/FlagBlue16x16.png")
const RED_FLAG := preload("res://Sprites/Backgrounds/Animated/Flag/FlagRed16x16.png")
const MOSS := Color("c4d6bc")


func _make_terrain() -> Terrain:
	return WorldTerrain.new()


func bind(battle) -> void:
	(_grove as WorldTerrain).adventure = battle.adventure
	super.bind(battle)


func _landmarks() -> void:
	var map = b.adventure
	var visible := _view.grow(240)
	if visible.has_point(map.spawn):
		_waypoint(map.spawn)
	if visible.has_point(map.boss_pos):
		_sanctuary(map.boss_pos, map.unlocked)
	for site: Dictionary in map.sites.values():
		if not visible.has_point(site.pos): continue
		match site.kind:
			"ruin": _ruins(site.pos)
			"camp": _encampment(site.pos)
	super._landmarks()
	for i in map.objectives.size():
		var goal: Dictionary = map.objectives[i]
		var p: Vector2 = goal.pos
		if not visible.has_point(p) or not b.visible_at(p): continue
		var tint := AQUA if goal.done else GOLD
		if p == map.shop_pos:
			# The merchant already has a name and a contextual shop prompt.
			var badge := p + Vector2(0,-85)
			_gem(badge,16,DARK)
			_gem(badge,14,tint)
			_gem(badge,12,DARK)
			_text(badge,str(i+1),tint,14)
		else:
			var caption := "%d  %s" % [i+1,goal.title]
			if goal.done: caption += "  ✓"
			_landmark_label(p + Vector2.UP*151,caption,tint)


func _decoration(tex: Texture2D, src: Rect2, foot: Vector2, tint := Color.WHITE) -> void:
	var size := src.size * 2
	draw_texture_rect_region(tex,Rect2(foot.round() - Vector2(size.x*0.5,size.y),size),src,tint)


func _flag(p: Vector2, tex: Texture2D) -> void:
	draw_rect(Rect2(p - Vector2(3,59), Vector2(6,60)), DARK)
	draw_rect(Rect2(p - Vector2(1,59), Vector2(2,59)), Color("cd9552"))
	_decoration(tex, Rect2(int(_time*6)%4*16,0,16,16), p + Vector2(8,-34))
	_gem(p + Vector2(0,-62),5,DARK)
	_gem(p + Vector2(0,-62),3,GOLD)


func _beacon(foot: Vector2, tint: Color, lit: bool) -> void:
	# Small inlaid braziers flank the path. A cold gem marks a sealed beacon.
	var p := foot - Vector2(0,31)
	draw_rect(Rect2(foot - Vector2(15,7),Vector2(34,10)),Color(DARK,0.48))
	draw_rect(Rect2(foot - Vector2(13,11),Vector2(26,11)),DARK)
	draw_rect(Rect2(foot - Vector2(11,10),Vector2(22,7)),Color("758379"))
	draw_rect(Rect2(p + Vector2(-10,0),Vector2(20,25)),DARK)
	draw_rect(Rect2(p + Vector2(-8,3),Vector2(16,20)),Color("455758"))
	draw_rect(Rect2(p + Vector2(-8,3),Vector2(4,20)),Color("647b6e"))
	draw_rect(Rect2(p + Vector2(-14,-2),Vector2(28,9)),DARK)
	draw_rect(Rect2(p + Vector2(-12,0),Vector2(24,5)),Color("bb8947"))
	draw_rect(Rect2(p + Vector2(-12,0),Vector2(24,2)),Color("ffdc87"))
	_gem(p + Vector2(0,15),4,tint if lit else Color("253334"))
	if not lit: return
	var phase := _time * 5 + p.x * 0.13
	var flare := 1.0 + 0.1 * sin(phase)
	for i in 5:
		draw_circle(p-Vector2(0,8),(12 + i*9)*flare,Color(tint,0.07))
	for j in 3:
		var height := 14 + int(sin(phase*2 + j*7)*5) + (9 if j == 1 else 0)
		for y in range(0,height,2):
			var x := roundf(sin(phase*1.3 + y*0.19 + j)*y/6)
			var width := 6 if y < height-6 else 3
			var color := tint if y > 6 else tint.lightened(0.52)
			draw_rect(Rect2(p+Vector2((j-1)*5+x-width/2,-y-2),Vector2(width,2)),color)
		var life := fposmod(_time*0.8 + p.x*0.1 + j/3.0, 1.0)
		var mote := p + Vector2(8*sin(phase+j),-17-life*32)
		draw_rect(Rect2(mote.round(),Vector2(2,2)),Color(tint,1.0-life))


func _waypoint(p: Vector2) -> void:
	for side in [-1,1]:
		var stand := p + Vector2(side*111,-46)
		_decoration(RUIN_SHEET,Rect2(32,48,32,48),stand,MOSS)
		_flag(stand+Vector2(side*20,-22),BLUE_FLAG)
		_beacon(p + Vector2(side*99,59),AQUA,true)
	# Eight star points pick out the spokes of the paved compass.
	for i in 8:
		var q := p + Vector2.from_angle(i*TAU/8)*Vector2(96,67)
		_gem(q.round(),5,DARK)
		_gem(q.round(),3,AQUA)


func _encampment(p: Vector2) -> void:
	_decoration(BAZAAR,Rect2(0,112,48,64),p + Vector2(-75,-40))
	_decoration(BAZAAR,Rect2(256,288,32,32),p + Vector2(-108,-17))
	_flag(p + Vector2(-37,-42),RED_FLAG)
	_beacon(p + Vector2(91,-35), Color("ff873e"), true)


func _ruins(p: Vector2) -> void:
	_decoration(RUIN_SHEET,Rect2(0,0,64,48),p + Vector2(0,-49),MOSS)
	_decoration(RUIN_SHEET,Rect2(0,48,64,48),p + Vector2(-110,-2),MOSS)
	_decoration(RUIN_SHEET,Rect2(128,0,48,48),p + Vector2(100,30),MOSS)
	_beacon(p + Vector2(64,-34),LILAC,true)


func _sanctuary(p: Vector2, unlocked: bool) -> void:
	for side in [-1,1]:
		_decoration(RUIN_SHEET,Rect2(0,48,64,48),p + Vector2(side*188,-66),MOSS)
		_decoration(RUIN_SHEET,Rect2(128,0,48,48),p + Vector2(side*192,82),MOSS)
		_beacon(p + Vector2(side*145,-94), Color("ff944f"), unlocked)
		_beacon(p + Vector2(side*145,103), Color("ff944f"), unlocked)
		_flag(p + Vector2(side*213,-61), RED_FLAG)
	for i in 8:
		var q := p + Vector2.from_angle(i*TAU/8)*Vector2(178,125)
		var color := Color("ff9b4a") if unlocked else Color("8c999e")
		if unlocked: draw_circle(q,15 + sin(_time*4+i),Color(color,0.28))
		_gem(q.round(),9,DARK)
		_gem(q.round(),7,color)
		_gem(q.round(),4,Color("fff2b2") if unlocked else DARK)
	if not unlocked and b.visible_at(p):
		_landmark_label(p + Vector2.UP * 61, "星门封印  %d / %d" % [b.adventure.completed,b.adventure.required], GOLD)
