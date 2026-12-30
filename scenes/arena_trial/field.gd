extends "res://scenes/wave_trial/effects.gd"
## One world-space layer. Combat owns targeting, telegraphs and impacts. Only pose,
## hit feedback and the arena's ambient animation advance on the rendering clock.
const Grove = preload("res://scenes/wave_trial/arena.gd")
const FLAME := preload("res://Sprites/FX/Elemental/Flam/SpriteSheet.png")
const STAFF := preload("res://Sprites/Items/Weapons/MagicWand/Sprite.png")
const BLADE := preload("res://Sprites/Items/Weapons/BigSword/Sprite.png")
const BOW := preload("res://Sprites/Items/Weapons/Bow/Sprite.png")
const SKINS := {
	"vanguard": {
		"idle": preload("res://Sprites/Actor/Characters/KnightGold/SeparateAnim/Idle.png"),
		"walk": preload("res://Sprites/Actor/Characters/KnightGold/SeparateAnim/Walk.png"),
		"attack": preload("res://Sprites/Actor/Characters/KnightGold/SeparateAnim/Attack.png")},
	"hero": {
		"idle": preload("res://Sprites/Actor/Characters/NinjaMageOrange/SeparateAnim/Idle.png"),
		"walk": preload("res://Sprites/Actor/Characters/NinjaMageOrange/SeparateAnim/Walk.png"),
		"attack": preload("res://Sprites/Actor/Characters/NinjaMageOrange/SeparateAnim/Attack.png")},
	"boss": {
		"idle": preload("res://Sprites/Actor/Boss/GiantRedSamurai/Idle.png"),
		"walk": preload("res://Sprites/Actor/Boss/GiantRedSamurai/Walk.png"),
		"charge_left": preload("res://Sprites/Actor/Boss/GiantRedSamurai/ChargeLeft.png"),
		"charge_right": preload("res://Sprites/Actor/Boss/GiantRedSamurai/ChargeRight.png"),
		"attack_left": preload("res://Sprites/Actor/Boss/GiantRedSamurai/AttackLeft.png"),
		"attack_right": preload("res://Sprites/Actor/Boss/GiantRedSamurai/AttackRight.png")},
	"guard": {
		"idle": preload("res://Sprites/Actor/Characters/Knight/SeparateAnim/Idle.png"),
		"walk": preload("res://Sprites/Actor/Characters/Knight/SeparateAnim/Walk.png"),
		"attack": preload("res://Sprites/Actor/Characters/Knight/SeparateAnim/Attack.png")},
	"sniper": {
		"idle": preload("res://Sprites/Actor/Characters/Hunter/SeparateAnim/Idle.png"),
		"walk": preload("res://Sprites/Actor/Characters/Hunter/SeparateAnim/Walk.png"),
		"attack": preload("res://Sprites/Actor/Characters/Hunter/SeparateAnim/Attack.png")},
	"healer": {
		"idle": preload("res://Sprites/Actor/Characters/Shaman/SeparateAnim/Idle.png"),
		"walk": preload("res://Sprites/Actor/Characters/Shaman/SeparateAnim/Walk.png"),
		"attack": preload("res://Sprites/Actor/Characters/Shaman/SeparateAnim/Attack.png")},
	"caster": {
		"idle": preload("res://Sprites/Actor/Characters/SorcererBlack/SeparateAnim/Idle.png"),
		"walk": preload("res://Sprites/Actor/Characters/SorcererBlack/SeparateAnim/Walk.png"),
		"attack": preload("res://Sprites/Actor/Characters/SorcererBlack/SeparateAnim/Attack.png")},
}
const DARK := Color("09151f")
const GOLD := Color("ffd16b")
const AQUA := Color("67f6e1")
const ROSE := Color("ff6858")
const LILAC := Color("e394ff")
const WARN := {
	"snipe": ["狙击 · 躲柱", ROSE],
	"heal": ["治疗 · 打断", MINT],
	"curse": ["魔爆 · 打断 / 魔免", LILAC],
	"slam": ["重击 · 离圈", EMBER],
}
const CAST_ICONS := {
	"snipe": preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Arrow.png"),
	"heal": preload("res://Sprites/Ui/Skill Icon/Spell/Heal.png"),
	"curse": preload("res://Sprites/Ui/Skill Icon/Spell/OrbDarkness.png"),
	"slam": preload("res://Sprites/Ui/Skill Icon/Spell/RockSpike.png"),
}
var hover_id := -1
var aim_slot := -1
var aim_point := Vector2.ZERO
var b
var _font := SystemFont.new()
var _time := 0.0
var _grove := Grove.new()
var _poses: Dictionary = {}
var _units: Array[Dictionary] = []
var _traces: Array[Dictionary] = []
var _masks: Dictionary = {}
var _last_wave := -1
var _occupied: Array[Rect2] = []


func _ready() -> void:
	super._ready()
	set_process(false)
	_font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","SimHei","Noto Sans CJK SC"])
	_grove.show_behind_parent = true
	_grove.position.y = 19 # Centre the stone compass on the altar's simulation point.
	add_child(_grove)
	_grove.set_process(false)
	_cache_skin_masks(SKINS.values())


func _cache_skin_masks(skins: Array) -> void:
	for skin: Dictionary in skins:
		for texture: Texture2D in skin.values():
			var alpha := texture.get_image()
			if alpha == null or alpha.is_empty(): continue
			if alpha.is_compressed() and alpha.decompress() != OK: continue
			var mask := Image.create_empty(alpha.get_width(),alpha.get_height(),false,Image.FORMAT_RGBA8)
			var white := Image.create_empty(alpha.get_width(),alpha.get_height(),false,Image.FORMAT_RGBA8)
			white.fill(Color.WHITE)
			mask.blit_rect_mask(white,alpha,Rect2i(Vector2i.ZERO,alpha.get_size()),Vector2i.ZERO)
			_masks[texture] = ImageTexture.create_from_image(mask)


func bind(battle) -> void:
	if b != null and b.cue.is_connected(_on_cue): b.cue.disconnect(_on_cue)
	b = battle
	b.cue.connect(_on_cue)
	_last_wave = -1
	hover_id = -1
	advance(0.0)


func advance(dt: float) -> void:
	if b == null: return
	if b.wave != _last_wave:
		_last_wave = b.wave
		_poses.clear()
		_traces.clear()
		reset()
	_time += dt
	_grove._process(dt)
	for i in range(_traces.size()-1,-1,-1):
		var e := _traces[i]
		e.t += dt / e.duration
		if e.t >= 1.0: _traces.remove_at(i)
	# Drive the inherited short-lived effects here so pause also freezes them.
	_process(dt)
	_units.clear()
	if b.hero.hp > 0: _units.append(b.hero)
	for u: Dictionary in b.enemies:
		if u.hp > 0: _units.append(u)
	_units.sort_custom(func(a,c): return a.pos.y < c.pos.y)
	for u in _units:
		var hp: float = u.hp / float(u.max_hp)
		var pose: Dictionary = _poses.get(u.id,{"hp":hp,"wind":false,"swing":0.0})
		pose.hp = maxf(hp, move_toward(pose.hp,hp,dt*0.8))
		pose.swing = maxf(0.0,pose.swing-dt)
		var wind: bool = u.windup >= 0 or u.cast != ""
		if pose.wind and not wind and u.stun <= 0: pose.swing = 0.23
		pose.wind = wind
		_poses[u.id] = pose
	queue_redraw()


func _on_cue(kind: String, pos: Vector2, to: Vector2, value: float) -> void:
	var body := pos + Vector2.UP*28
	match kind:
		"hit","magic","hurt","heal":
			# Route incoming damage off the melee stack. Give the numbers enough
			# vertical room to finish rising below the top HUD.
			var lift := Vector2(58,41) if kind=="hurt" else Vector2(0,-24)
			if kind=="heal": lift = Vector2.ZERO
			var origin := body + lift
			origin.y = maxf(203,origin.y)
			burst("damage" if kind == "hit" else kind,origin,to,value)
			if kind!="heal": burst("hit",body)
		"focus": burst("attack",pos)
		"move": burst("move",pos)
		"mana": burst("buff",body)
		"arc","swing","land","crush":
			_traces.append({"kind":kind, "pos":pos, "end":to, "radius":value,
				"t":0.0, "duration":0.26 if kind in ["arc","swing"] else 0.48})
		"buff","kill": burst(kind,body)
		"cast_q","cast_w","cast_r": burst("wave",body)
		"w": burst("seal",pos,to,value)
		"r": burst("strike",to+Vector2.UP*28)
		"slam": burst("boss",to,Vector2.ZERO,b.SLAM_RADIUS)
		"snipe","curse","interrupt","block":
			_traces.append({"kind":kind,"pos":body,"end":to+Vector2.UP*28,
				"t":0.0,"duration":0.32 if kind in ["snipe","curse"] else 0.85})


func _draw() -> void:
	if b == null: return
	_occupied.clear()
	if b.phase == "fight":
		if b.target_id > 0: _occupied.append(Rect2(10,78,310,56))
		if b.hero.immune>0 or b.hero.drum>0: _occupied.append(Rect2(1029,78,231,56))
		if b.wave <= 2 or aim_slot >= 0: _occupied.append(Rect2(346,540,588,40))
	else:
		_occupied.append(Rect2(20,90,319,469))
		_occupied.append(Rect2(398,529,483,49))
		_occupied.append(Rect2(882,287,380,95))
	for u in _units:
		# Keep the entire body, not just the health bar, visible in melee.
		var size := Vector2(96,76) if u.kind=="boss" else Vector2(58,55)
		_occupied.append(Rect2(u.pos-Vector2(size.x*0.5,size.y),size))
	if b.info.altar: _altar()
	for col: Vector2 in b.PILLARS: _column(col)
	for u in _units:
		_base(u)
		if u.cast in WARN: _telegraph(u)
	if b.phase == "fight" and aim_slot >= 0 and aim_point.y >= 74 and aim_point.y < 586:
		_draw_aim()
	for u in _units:
		if not _airborne(u): _character(u)
	if _airborne(b.hero): _character(b.hero)
	for bolt: Dictionary in b.bolts: _bolt(bolt.pos + Vector2.UP*28,bolt.dir,bolt.friendly)
	for spell: Dictionary in b.effects: _skill(spell)
	super._draw()
	# Reserve cast and health space for imminent threats before ordinary units.
	for priority in [true,false]:
		for u in _units:
			if (u.cast in WARN) == priority: _bar(u)
	for trace in _traces: _trace(trace)


func _draw_aim() -> void:
	var origin: Vector2 = b.hero.pos
	var direction := origin.direction_to(aim_point)
	if direction.is_zero_approx(): direction = Vector2.UP
	var spell: Dictionary = b.abilities()[aim_slot]
	var limit: float = b.reach(aim_slot)
	var tint := AQUA if b.aim_error(aim_slot,aim_point,hover_id).is_empty() else ROSE
	var point := aim_point
	draw_circle(origin,limit,Color(AQUA,0.05))
	draw_circle(origin,limit,Color(DARK,0.8),false,4)
	draw_circle(origin,limit,Color(AQUA,0.7),false,1.5)
	if aim_slot == 0:
		var shape := PackedVector2Array()
		point = origin + direction*limit
		if b.loadout.melee:
			shape.append(origin)
			for i in 37:
				var angle: float = b.Vanguard.HALF_ARC * (i / 18.0 - 1.0)
				shape.append(origin + direction.rotated(angle)*limit)
		else:
			# Use the same start/end radii as the travelling wave.
			for i in 25:
				shape.append(origin + direction.rotated(PI/2+i*PI/24) * spell.radius)
			for i in 25:
				shape.append(point + direction.rotated(-PI/2+i*PI/24) * b.Skills.WAVE_END)
		draw_colored_polygon(shape,Color(tint,0.19))
		shape.append(shape[0])
		draw_polyline(shape,tint,2)
		for side in [-1,1]:
			draw_line(point,point-direction.rotated(side*0.48)*18,tint,4)
	elif aim_slot == 3:
		var target: Dictionary = b.enemy(hover_id)
		if not target.is_empty():
			point = target.pos
			_ring(point,35,tint)
			for i in 4:
				var angle := i*PI/2+_time*1.6
				draw_arc(point+Vector2.UP*26,39,angle,angle+0.85,16,tint,3)
	if aim_slot != 0 and spell.radius > 0:
		draw_circle(point,spell.radius,Color(tint,0.2))
		draw_circle(point,spell.radius,Color(DARK,0.8),false,5)
		draw_circle(point,spell.radius,tint,false,2)
		for i in 8: _gem(point+Vector2.from_angle(i*PI/4)*spell.radius,4,tint)
	draw_dashed_line(origin,point,Color(tint,0.88),2,7)
	_gem(point,7,DARK)
	_gem(point,5,tint)
	_gem(point,2,Color.WHITE)


func _text(pos: Vector2, words: String, color: Color, size := 15) -> void:
	var x := _font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x * 0.5
	var p := (pos + Vector2(-x,(_font.get_ascent(size)-_font.get_descent(size))*0.5)).round()
	draw_string_outline(_font,p,words,HORIZONTAL_ALIGNMENT_LEFT,-1,size,4,Color(DARK,color.a))
	draw_string(_font,p,words,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)


func _gem(p: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p-Vector2(0,r),p+Vector2(r,0),p+Vector2(0,r),p-Vector2(r,0)]),color)


func _ring(p: Vector2, radius: float, tint: Color, depth := 0.4) -> void:
	var loop := PackedVector2Array()
	for i in 49:
		loop.append((p + Vector2.from_angle(i*TAU/48) * Vector2(radius,radius*depth)).round())
	draw_polyline(loop,Color(tint,0.14),10.0)
	draw_polyline(loop,Color(DARK,0.85),5.0)
	draw_polyline(loop,tint,2.0)


func _column(p: Vector2) -> void:
	# An octagonal plinth at the blocking radius, with a luminous runic keystone.
	var r: float = b.PILLAR_RADIUS
	draw_circle(p,r,Color("07162268"))
	draw_circle(p,r,Color("0d2729"),false,3)
	draw_circle(p,r-2,Color("b6c7a966"),false,1)
	draw_set_transform(p,0,Vector2(2,2))
	for i in 4:
		draw_rect(Rect2(-18+i,3-i*2,36-i*2,11+i*2),Color("101f2b"))
	for band in [
		[-16, 2,32,10,"31444a"],[-16, 2,32,6,"60817b"],[-14, 8,28,2,"202e37"],
		[-14,-1,28,6,"a3af8c"],[-13,-4,26,9,"152d35"],[-12,-3,24,6,"495e5b"],
		[-11,-28,22,29,"10272f"],[-10,-26,20,26,"2d4345"],[-10,-24,4,23,"70877b"],
		[-6,-24,2,23,"495f58"],[-3,-25,7,24,"193740"],[8,-23,1,22,"61776e"],
		[-10,-6,20,2,"203539"],[-9,-5,18,1,"b99050"],[-13,-30,26,9,"152831"],
		[-12,-29,24,6,"91774e"],[-12,-26,24,1,"d7ae67"],[-15,-33,30,8,"112631"],
		[-14,-32,28,5,"50675e"],[-14,-33,28,3,"93a58b"],[-11,-35,22,5,"c7bc8e"],
		[-9,-34,18,4,"2f4644"],[-7,-34,14,3,"162f38"],[-4,-31,8,2,"ccb270"],
	]:
		draw_rect(Rect2(band[0],band[1],band[2],band[3]),Color(band[4]))
	_gem(Vector2(0,-15),7,Color("122632"))
	_gem(Vector2(0,-15),6,Color("ce9f53"))
	_gem(Vector2(0,-15),5,Color("144249"))
	_gem(Vector2(0,-15),3,AQUA)
	_gem(Vector2(0,-16),1,Color.WHITE)
	var pulse := _time*2.8+p.x
	var spark := Vector2(0,-41+roundf(sin(pulse)))
	for i in 5: draw_circle(spark,4+i*3,Color(AQUA,0.057))
	_gem(spark,5,Color("17323a"))
	_gem(spark,4,Color("28dcbf"))
	_gem(spark-Vector2(0,1),2,Color("dffff6"))
	for i in 4:
		var t := fposmod(pulse*0.35+i*0.25,1.0)
		draw_rect(Rect2(roundf(sin(i+pulse)*7),-35-roundf(t*22),1,2),Color(AQUA,1.0-t))
	draw_set_transform(Vector2.ZERO)


func _altar() -> void:
	var c: Vector2 = b.CENTER
	var r: float = b.ALTAR_RADIUS
	var alive := false
	for u in _units:
		if not u.get("captor",false): continue
		alive = true
	var inside := c.distance_to(b.hero.pos) <= r
	var danger: bool = b.capture_active()
	var hue := ROSE if danger else (AQUA if inside or not alive else GOLD)
	draw_circle(c,r,Color(hue,0.12+sin(_time*3.2)*0.03))
	draw_circle(c,r,Color(DARK,0.9),false,8)
	draw_circle(c,r,hue,false,2)
	if b.capture > 0.0 and alive:
		draw_arc(c,r,-PI/2,TAU*b.capture/b.CAPTURE_LIMIT-PI/2,96,ROSE,6.0)
	for i in 8:
		var p := c + Vector2.from_angle(i*PI/4)*r
		_gem(p,6,DARK)
		_gem(p,4,hue)
	var label := "祭坛争夺" if b.phase == "ready" else ("敌方夺点" if danger else "夺点暂停")
	if b.capture>=b.CAPTURE_LIMIT: label = "祭坛失守"
	elif not alive: label = "已守住祭坛"
	elif b.phase == "fight": label += "  %.1f / %d 秒" % [b.capture,b.CAPTURE_LIMIT]
	var tag := _place_label(Rect2(c.x-84,c.y+r+11,168,24))
	_text(tag.get_center(),label,hue)


func _telegraph(u: Dictionary) -> void:
	var source: Vector2 = u.pos
	var dest: Vector2 = u.aim
	var progress := clampf(1.0-u.cast_left / u.cast_time,0,1)
	match u.cast:
		"snipe":
			var blocked: bool = b.is_blocked(source,dest)
			var color := AQUA if blocked else ROSE
			# Draw the exact line tested by combat, from foot to foot.
			draw_line(source,dest,Color(color,0.25),8)
			draw_dashed_line(source,dest,color,2,10)
			draw_line(source,source.lerp(dest,progress),Color("fff0c0"),2)
			var r := 42.0-20.0*progress
			for i in 4:
				var a := i*PI/2 + _time*0.6
				draw_arc(dest,r,a,a+PI*0.34,12,color,3)
		"heal":
			var start := source + Vector2.UP*28
			var end := dest + Vector2.UP*28
			draw_line(start,end,Color(MINT,0.25),8)
			draw_line(start,end,MINT,2)
			for i in 4: _gem(start.lerp(end,fposmod(i*0.25+_time,1.0)),4,Color.WHITE)
			_ring(dest,31,MINT)
		"curse":
			draw_rect(Rect2(0,74,1280,512),Color(LILAC,0.04+0.05*progress))
			for i in 6:
				draw_rect(Rect2(0,74,1280,512).grow(-i*4),Color(LILAC,progress*0.3*(1.0-i/6.0)),false,4)
			_ring(b.hero.pos,34,LILAC)
			for i in 8:
				var offset := Vector2.from_angle(_time*1.8+i*PI/4)*Vector2(35,15)
				_gem(source+offset+Vector2.UP*progress*52,4,LILAC)
		"slam":
			draw_circle(dest,b.SLAM_RADIUS,Color(ROSE,0.23))
			draw_circle(dest,b.SLAM_RADIUS,ROSE,false,4)
			draw_circle(dest,b.SLAM_RADIUS*progress,Color(EMBER,0.36))
			draw_arc(dest,b.SLAM_RADIUS,-PI/2,TAU*progress-PI/2,80,GOLD,3)


func _airborne(u: Dictionary) -> bool:
	return u.id == 0 and b.loadout.melee and u.cast == "w"


func _landing_radius() -> float:
	return b.abilities()[1].radius


func _ground_pos(u: Dictionary) -> Vector2:
	if _airborne(u): return u.pos.lerp(u.aim,1.0-u.cast_left/u.cast_time)
	return u.pos


func _base(u: Dictionary) -> void:
	var p: Vector2 = _ground_pos(u).round()
	var radius := 49.0 if u.kind == "boss" else 23.0
	for j in range(-3,4):
		var w := radius * sqrt(1.0 - j*j/14.0)
		draw_rect(Rect2(p.x-w,p.y+j*2-1,w*2,2),Color("07162499"))
	if u.id == 0:
		_ring(p,radius+7,AQUA)
		if u.immune > 0: _ring(p,radius+10,GOLD)
		if u.drum > 0:
			for i in 3:
				var at := p + Vector2.from_angle(_time*4+i*TAU/3)*Vector2(37,14)
				_gem(at,4,MINT)
	elif u.id == b.target_id or hover_id == u.id:
		var tint := GOLD if u.id == b.target_id else Color.WHITE
		_ring(p,radius+6,tint)
		for side in [-1,1]: _gem(p + Vector2((radius+6)*side,0),4,tint)
	elif u.get("captor",false): _ring(p,radius+4,ROSE)


func _skin_for(u: Dictionary) -> Dictionary:
	return SKINS[u.kind]


func _character(u: Dictionary) -> void:
	var p: Vector2 = u.pos
	var face: Vector2 = Vector2.DOWN if b.phase=="ready" and u.id==0 else u.dir
	var boss: bool = u.kind == "boss"
	var pose: Dictionary = _poses[u.id]
	var fighter: bool = u.id == 0 and b.loadout.melee
	var skin: Dictionary = SKINS["vanguard"] if fighter else _skin_for(u)
	var phase: float = _time + float(u.id)*0.637
	var swing: float = pose.swing / 0.23
	var charge: float = u.windup if u.cast == "" else 1.0-u.cast_left / u.cast_time
	if u.stun > 0:
		charge = -1.0
		swing = 0.0
	if _airborne(u):
		_ring(u.aim,_landing_radius(),GOLD,1.0)
		p = _ground_pos(u) + Vector2.UP * 48 * sin(PI*charge)
	elif charge >= 0: p -= face*charge*3.0
	elif swing > 0: p += face*swing*6.0
	elif not u.moving and not boss: p.y -= roundf(sin(phase*3.8)*1.25)
	var sheet: Texture2D
	var region: Rect2
	var pivot := Vector2(8,16)
	var zoom := 4.0 if u.id == 0 or u.get("grade","")=="elite" else 3.5
	if boss:
		zoom = 2.0
		var side := "left" if face.x<0 else "right"
		if charge >= 0 or swing>0:
			sheet = skin["charge_"+side] if charge >= 0 else skin["attack_"+side]
			var frame := mini(2,int(charge*3)) if charge >= 0 else mini(3,int((1.0-swing)*4))
			region = Rect2(frame*96,0,96,96)
			pivot = Vector2(48,77)
		else:
			sheet = skin.walk if u.moving else skin.idle
			region = Rect2((int(phase*(10 if u.moving else 6))%6)*96,0,96,48)
			pivot = Vector2(48,43)
	else:
		var col := 1 if face.y<0 else 0
		if absf(face.x)>absf(face.y): col = 2 if face.x<0 else 3
		var row := 0
		if swing>0 or charge>=0.3: sheet = skin.attack
		elif u.moving:
			sheet = skin.walk
			row = int(phase*10)%4
		else: sheet = skin.idle
		region = Rect2(col*16,row*16,16,16)
	var rect := Rect2((p - pivot*zoom).round(),region.size*zoom)
	var mask: Texture2D = _masks.get(sheet,sheet)
	var border := DARK
	if u.id == 0: border = GOLD if u.immune > 0 else Color("143445")
	elif u.id == b.target_id: border = GOLD
	elif u.id == hover_id: border = Color.WHITE
	for off: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		draw_texture_rect_region(mask,Rect2(rect.position+off*2.0,rect.size),region,border)
	draw_texture_rect_region(sheet,rect,region,Color("a8a7d7") if u.stun>0 else Color.WHITE)
	if u.flash > 0: draw_texture_rect_region(mask,rect,region,Color(Color.WHITE,clampf(u.flash*5,0,0.85)))
	elif charge > 0: draw_texture_rect_region(mask,rect,region,Color(GOLD,charge*0.28))
	if u.kind=="hero" and u.immune>0:
		draw_circle(p+Vector2.UP*28,38,Color(GOLD,0.21))
		draw_circle(p+Vector2.UP*28,38,GOLD,false,2)
	var hand := (p+Vector2(-19 if face.x<0 else 19,-19 if swing<=0 else -25)).round()
	if fighter:
		var side := -1.0 if face.x<0 else 1.0
		var tilt := side*0.32
		if charge>=0.0: tilt = face.angle()+PI/2 - side*charge*1.25
		elif swing>0.0: tilt = face.angle()+PI/2 + side*(0.8-swing*1.1)
		draw_set_transform(hand,tilt)
		draw_texture_rect(BLADE,Rect2(-12,-42,24,54),false)
		draw_set_transform(Vector2.ZERO)
		return
	match u.kind:
		"guard":
			var shield := PackedVector2Array([hand+Vector2(-10,-10),hand+Vector2(10,-10),
				hand+Vector2(10,3),hand+Vector2(0,12),hand+Vector2(-10,3),hand+Vector2(-10,-10)])
			draw_colored_polygon(shield,Color("365871"))
			draw_polyline(shield,DARK,6)
			draw_polyline(shield,Color("dac182"),3)
			_gem(hand,5,Color("f2b85f"))
		"healer","caster","hero":
			draw_texture_rect(STAFF,Rect2(hand-Vector2(6,31),Vector2(12,46)),false)
			var hue := MINT if u.kind=="healer" else (LILAC if u.kind=="caster" else EMBER)
			hand.y -= 27
			draw_circle(hand,9+maxf(0,charge)*12,Color(hue,0.22))
			_gem(hand,5,hue)
			_gem(hand,2,Color.WHITE)
		"sniper":
			draw_set_transform(hand,face.angle()-PI/2)
			draw_texture_rect(BOW,Rect2(-20,-8,40,18),false)
			draw_set_transform(Vector2.ZERO)


# Keep overhead labels close to the unit, trying nearby open lanes in order
# of distance. Only a small number of actors share the arena.
func _place_label(home: Rect2) -> Rect2:
	var best := home
	var score := INF
	for row in [0,-1,1,-2,2,-3,3,-4,4]:
		var dy: float = row*32.0
		if dy*dy >= score: continue
		var side := home.size.x*0.5+34.0
		for dx: float in [0.0,12.0,-12.0,30.0,-30.0,side,-side,2*side,-2*side]:
			var candidate := Rect2(home.position+Vector2(dx,dy),home.size)
			candidate.position = candidate.position.clamp(Vector2(6,77),Vector2(1274,582)-home.size)
			var distance := candidate.position.distance_squared_to(home.position)
			if distance >= score: continue
			var free := true
			for avoid in _occupied:
				if candidate.intersects(avoid):
					free = false
					break
			if not free: continue
			best = candidate
			score = distance
			if score == 0: break
	_occupied.append(best)
	return best


func _bar(u: Dictionary) -> void:
	var boss: bool = u.kind == "boss"
	var hero: bool = u.id == 0
	var chosen: bool = not hero and u.id == b.target_id
	var warning: bool = u.cast in WARN
	var elite: bool = u.get("grade","")=="elite"
	var nameplate: String = u.name
	var shade := AQUA if hero else (GOLD if chosen or elite or boss else Color("ffe3c5"))
	if elite: nameplate = "精英"+nameplate
	if u.get("captor",false): nameplate += " · 夺点"
	if hero and b.phase == "fight": nameplate = ""
	if u.stun > 0:
		nameplate = "眩晕 %.1f" % u.stun
		shade = GOLD
	var half := maxf(57 if boss else 36,_font.get_string_size(nameplate,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x*0.5+8)
	var h := 32 if nameplate!="" else 15
	if warning:
		half = 96
		h += 29
	var lift := 87.0 if boss else (71.0 if hero or elite else 61.0)
	var home := Rect2(u.pos.x-half,u.pos.y-lift-h,half*2,h)
	if hero: home.position = _ground_pos(u)+Vector2(-half,15)
	var rect := _place_label(home)
	var shifted := home.position.distance_to(rect.position)>14
	if shifted:
		var anchor: Vector2 = _ground_pos(u) + Vector2(0,-26)
		var edge := anchor.clamp(rect.position,rect.end)
		var to := anchor.move_toward(edge,24)
		draw_line(edge,to,Color(DARK,0.75),3)
		draw_line(edge,to,Color(shade,0.8),1)
	var p := Vector2(rect.get_center().x,rect.end.y-8).round()
	var w := 96.0 if boss else (66.0 if hero or elite else 54.0)
	var ratio := clampf(u.hp/float(u.max_hp),0,1)
	var bar := Rect2(p.x-w/2,p.y,w,5)
	draw_rect(bar.grow(2),DARK)
	draw_rect(bar,Color("573033"))
	draw_rect(Rect2(bar.position,Vector2(ceilf(w*_poses[u.id].hp),5)),Color("ffe19e"))
	draw_rect(Rect2(bar.position,Vector2(ceilf(w*ratio),5)),AQUA if hero else ROSE)
	draw_rect(Rect2(bar.position,Vector2(ceilf(w*ratio),1)),Color("ffffff77"))
	if hero:
		draw_rect(Rect2(bar.position+Vector2(-2,6),Vector2(w+4,5)),DARK)
		draw_rect(Rect2(bar.position+Vector2(0,6),Vector2(ceilf(w*u.mp/u.max_mp),3)),Color("68affc"))
	if chosen or boss or elite:
		for sign_x in [-1,1]: _gem(p+Vector2(sign_x*(w/2+6),2),4,GOLD)
	if chosen and not shifted:
		var tip := p+Vector2(0,17+roundf(sin(_time*6)*2))
		draw_colored_polygon(PackedVector2Array([tip,tip-Vector2(6,7),tip+Vector2(6,-7)]),GOLD)
	if not nameplate.is_empty(): _text(p+Vector2(0,-12),nameplate,shade,14)
	if warning:
		var desc: String = WARN[u.cast][0]
		var tint: Color = WARN[u.cast][1]
		if u.cast=="snipe" and b.is_blocked(u.pos,u.aim):
			desc = "狙击 · 已遮挡"
			tint = AQUA
		var box := Rect2(p.x-half+3,rect.position.y,half*2-6,27)
		draw_rect(box,DARK)
		draw_rect(box,Color(tint,0.16))
		draw_texture_rect(CAST_ICONS[u.cast],Rect2(box.position+Vector2(4,2),Vector2(20,20)),false)
		_text(box.get_center()+Vector2(11,-2),desc+"  %.1f 秒" % u.cast_left,tint,14)
		draw_rect(Rect2(box.position.x,box.end.y-3,box.size.x*(1.0-u.cast_left/u.cast_time),3),tint)


func _skill(e: Dictionary) -> void:
	var progress := clampf(1.0-e.left/e.duration,0.0,1.0)
	var p: Vector2 = e.pos
	match e.kind:
		"q":
			var across: Vector2 = e.dir.orthogonal()
			for j in range(-3,4):
				var pos: Vector2 = p + across*e.radius*j/3.0 - e.dir*j*j*2 - Vector2(0,16)
				var f := (int(progress*11)+absi(j))%5
				draw_texture_rect_region(FLAME,Rect2(pos.round()-Vector2(25,30),Vector2(50,60)),Rect2(f*25,0,25,30))
		"w":
			draw_circle(p,e.radius,Color(GOLD,0.17))
			draw_circle(p,e.radius,GOLD,false,3)
			draw_circle(p,e.radius*(1-progress),Color.WHITE,false,2)
		"r":
			_ring(p,30*(1.0-progress)+9,LILAC)


func _trace(e: Dictionary) -> void:
	var p: Vector2 = e.pos
	var fade: float = 1.0-e.t
	match e.kind:
		"swing","arc":
			var angle := p.angle_to_point(e.end)
			var r: float = e.radius if e.kind=="arc" else p.distance_to(e.end)
			var tip := angle + lerpf(-0.55,1.12,e.t)
			var tail: float = angle - 1.05 + e.t*0.9
			var center := p+Vector2.UP*16
			draw_arc(center,r*0.84,tail,tip,28,Color(GOLD,fade*0.28),r*0.30)
			draw_arc(center,r,tail,tip,28,Color(GOLD,fade),6)
			draw_arc(center,r+2,tail,tip,28,Color(Color.WHITE,fade),2)
		"land","crush":
			var hue := GOLD if e.kind=="land" else EMBER
			_impact(e.end,e.t,e.radius,hue,AQUA)
			_sparks(e.end,e.t,e.radius,hue,16)
		"snipe","curse":
			var hue := LILAC if e.kind=="curse" else ROSE
			draw_line(p,e.end,Color(hue,fade*0.6),14.0*fade)
			draw_line(p,e.end,Color(Color.WHITE,fade),4.0*fade)
			_sparks(e.end,e.t,42,hue,10)
		"block","interrupt":
			var tag := _place_label(Rect2(p.x-40,p.y-97-e.t*25,80,26))
			_text(tag.get_center(),"打断！" if e.kind=="interrupt" else "挡下",Color(AQUA,1.0-e.t*e.t),20)
