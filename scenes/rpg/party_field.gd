extends "res://scenes/hunt/field.gd"
## The camera translates this one canvas. Each actor keeps its own pose even
## when the player switches hero between a windup and the projectile landing.

const SELECTED := Color("f8cb78")
const FRIEND := Color("75e4ca")
const HOSTILE := Color("ff846f")
const FLAG := preload("res://Sprites/Backgrounds/Animated/Flag/FlagRed16x16.png")
var _cast_releases := {}


class RangeFloor extends "res://scenes/hunt/terrain.gd":
	var practice := false
	var route := PackedVector2Array()

	# Bake worn earth and the practice circle into the original woodland floor.
	# Keep the tree and rock pass on top and use the same world coordinates.
	func _trails() -> void:
		if not route.is_empty():
			_forest_road()
			return
		super()
		if not practice: return
		var c := _size / 2
		for i in 3:
			_patch(c,183-i*9,86-i*6,[Color("829556"), Color("afa161"), Color("c6a16a")][i],5)
		for i in 780:
			var p := c + Vector2i(Vector2.from_angle(_rng.randf()*TAU)*Vector2(167,74)*sqrt(_rng.randf()))
			var tint := Color("cea96d") if i%3 else Color("b2955f")
			_img.fill_rect(Rect2i(p.x,p.y,_rng.randi_range(1,5),1),tint)
		for i in 480:
			if i%60 < 4 or i%19 == 0: continue
			var d := Vector2.from_angle(TAU*i/480.0)
			var p := c + Vector2i(d*Vector2(156,66))
			_img.fill_rect(Rect2i(p.x,p.y,2,2),Color("eacb85"))
		for i in 8:
			var p := c + Vector2i(Vector2.from_angle(TAU*i/8)*Vector2(156,66))
			_patch(p,5,4,Color("a3885a"))
			_patch(p,3,2,Color("f0d08a"))

	# Follow the authored landmarks instead of the random wilderness forks.
	# Everything here is baked once in the terrain's two-pixel texels.
	func _forest_road() -> void:
		var path: Array[Vector2i] = []
		for i in range(1, route.size()):
			var steps := ceili(route[i-1].distance_to(route[i])/9.0)
			for j in steps:
				var t := float(j)/steps
				var point := route[i-1].lerp(route[i], t)
				point.y += (28 if i == 1 else -23) * sin(PI*t) + 11*sin(TAU*t)
				path.append(Vector2i(point*0.5))
		var earth := [Color("789554"), Color("9f965c"), Color("b18b56"), Color("c49d64")]
		for band in earth.size():
			for p in path:
				var r := roundi(29 + 3*sin(p.x*0.044)) - band*4
				_patch(p, r, r, earth[band], 4)
			for point in route:
				_patch(Vector2i(point*0.5), 80-band*5, 50-band*4, earth[band], 4)
		for p in path:
			for side: int in [-1, 1]:
				var q := p + Vector2i(0, side*_rng.randi_range(7,12))
				_patch(q, _rng.randi_range(2,6), 1, Color("d1ad74"))
				if _rng.randf() < 0.10:
					_chip(Rect2i(240,288,16,16),p+Vector2i(0,side*19),12)
				if _rng.randf() < 0.12:
					_foliage(p+Vector2i(0,side*_rng.randi_range(34,55)),3,_rng.randf()<0.4)
		var fire := Vector2i(route[0]*0.5)
		var tent := fire + Vector2i(-96,-13)
		_patch(tent, 51, 27, Color("849253"), 3)
		_patch(tent, 41, 18, Color("987748"), 3)
		_foliage(tent+Vector2i(-37,11), 6, true)
		_foliage(tent+Vector2i(24,9), 4, false)
		_patch(fire, 38, 21, Color("a17850"), 2)
		_patch(fire, 30, 15, Color("784c37"), 2)


func _make_terrain() -> Terrain:
	return RangeFloor.new()


func bind(battle) -> void:
	_cast_releases.clear()
	var floor_art := _grove as RangeFloor
	floor_art.practice = battle.mode == "practice"
	floor_art.route.clear()
	if battle.mode == "journey":
		floor_art.route = PackedVector2Array([battle.fire_pos, battle.camp_pos, battle.elite_pos])
	elif battle.mode == "defense":
		var post: Vector2 = battle.fire_pos
		var fork_a := Vector2(battle.near_pos.x,post.y)
		var fork_b := Vector2(battle.far_pos.x,post.y)
		floor_art.route = PackedVector2Array([post,fork_a,battle.near_pos,fork_a,
			fork_b,battle.far_pos,fork_b,battle.boss_pos])
	hunt_art = true
	super(battle)
	if not _masks.has(GUARD_SKIN.idle): _cache_skin_masks([GUARD_SKIN])


func _skin_for(u: Dictionary) -> Dictionary:
	# The practice partner is a one-man squad. Keep the familiar infantry
	# silhouette there, and retain Hunt's different skin for camp captains.
	if u.kind=="guard" and (b.mode=="practice" or not u.get("captain",false)):
		return GUARD_SKIN
	return super(u)


func map_overlay() -> Rect2:
	return map_rect.grow(4) if map_rect.has_area() else Rect2()


func advance(dt: float) -> void:
	if b == null: return
	var previous := _poses
	super(dt)
	for u: Dictionary in b.party:
		if u.hp <= 0: continue
		if u.id != b.hero.id: _units.append(u)
		var hp := clampf(u.hp / float(u.max_hp),0,1)
		var old: float = previous.get(u.id,{}).get("hp",hp)
		var at := maxf(u.get("released_at",-1.0),_cast_releases.get(u.id,-1.0))
		_poses[u.id] = {
			"hp":maxf(hp,move_toward(old,hp,dt*0.8)),
			"timer":u.timer, "recovery":u.recovery,
			"swing":0.0 if u.moving else clampf(0.23-(b.clock-at),0,0.23),
		}
	_units.sort_custom(func(a,c): return a.pos.y < c.pos.y)


func _on_cue(kind: String, pos: Vector2, to: Vector2, value: float) -> void:
	# A second ranger can fire while the first is still drawing. The cue
	# already contains the endpoints, so never consult the selected loadout.
	if kind=="cast_q" and not b.cue_actor.is_empty(): _cast_releases[b.cue_actor.id] = b.clock
	if kind == "arrow": return
	if kind in ["pierce","starshot"]:
		_traces.append({"kind":kind,"pos":pos,"end":to,"radius":value,
			"t":0.0,"duration":0.23 if kind=="pierce" else 0.40})
		return
	super(kind,pos,to,value)
	if kind in ["hit","magic"] and not _active.is_empty() and not b.cue_actor.is_empty():
		_active.back().dest = b.cue_actor.pos


func _hunt_bolt(bolt: Dictionary) -> void:
	var p: Vector2 = bolt.pos + Vector2.UP*28
	var source: Dictionary = bolt.get("attacker",{})
	if bolt.friendly and source.has("build") and source.build.ranger:
		_arrow(p,bolt.dir,bolt.get("charged",false))
	else:
		_bolt(p,bolt.dir,bolt.friendly)


func _airborne(u: Dictionary) -> bool:
	return u.id <= 0 and u.cast != "" and u.cast_time > 0 and u.get("action",-1) == Book.LEAP


func _draw() -> void:
	if b == null: return
	_view = _camera()
	_map = map_overlay()
	_map.position -= position
	_occupied.clear()
	if _map.has_area(): _occupied.append(_map)
	for u in _units:
		var size := Vector2(98,80) if u.kind=="boss" else Vector2(52,55)
		_occupied.append(Rect2(_ground_pos(u)-Vector2(size.x/2,size.y),size))
	_fireflies()
	if b.mode == "practice":
		_range_flags()
	else:
		_landmarks()
		draw_texture_rect(b.exploration.fog(),Rect2(Vector2.ZERO,b.world_extent),false)
		_event_labels()
	_orders()
	_draw_supplies()
	var visible_world := _view.grow(96)
	for ally: Dictionary in b.item_effects.summons:
		if ally.get("temporary",false): continue # Depth-sorted alongside heroes.
		if visible_world.has_point(ally.pos): _ally(ally)
	var nearest: Dictionary = b.nearest_chest()
	for chest: Dictionary in b.chests:
		if visible_world.has_point(chest.pos) and b.visible_at(chest.pos):
			_chest(chest,nearest.get("id",-1) == chest.id)
	for u in _units:
		_base(u)
		if u.cast in THREATS: _telegraph(u)
	if aim_slot >= 0 and _view.has_point(aim_point) and not _map.has_point(aim_point):
		_draw_aim()
	for u in _units:
		if not _airborne(u): _character(u)
	for u in _units:
		if _airborne(u): _character(u)
	for bolt: Dictionary in b.bolts:
		if visible_world.has_point(bolt.pos) and b.visible_at(bolt.pos): _hunt_bolt(bolt)
	for spell: Dictionary in b.effects: _skill(spell)
	for pass_no in 3:
		for u in _units:
			var casting: bool = _warning_cast(u)
			var priority := 0 if casting or u.id==b.hero.id else (1 if u.id<=0 else 2)
			if priority != pass_no: continue
			var center := _ground_pos(u)-Vector2(0,23)
			if _view.has_point(center) and not _map.has_point(center):
				_bar(u)
			elif casting:
				# Hunt keeps visible casters in _units even beyond the camera.
				# Place their countdown at the edge, without revealing fogged foes.
				var box := _place_label(Rect2(center-Vector2(68,12),Vector2(136,24)))
				_warning(u,box,box.get_center().direction_to(center))
	for e in _traces:
		match e.kind:
			"pierce","vault","starshot": _ranger_trace(e)
			"frost","vortex": _spell_trace(e)
			"shock_ring":
				if b.visible_at(e.pos):
					var r := lerpf(Threat.RING_SAFE,Threat.RING_RADIUS,e.t)
					draw_circle(e.pos,r,Color(EMBER,1.0-e.t),false,16)
					draw_circle(e.pos,r+7,Color(GOLD,1.0-e.t),false,3)
			"gold","level":
				if not b.visible_at(e.pos): continue
				var text := "+%d 金" % e.amount if e.kind=="gold" else "Lv.%d" % e.level
				_text(e.pos+Vector2(44,-44-e.t*32),text,Color(GOLD,1.0-e.t*e.t),16)
			_: _trace(e)
	_draw_impacts()


func _snipe_blocked(u: Dictionary) -> bool:
	var victim: Dictionary = b.members.get(u.get("victim",-1),{})
	return not victim.is_empty() and b.is_blocked(u.pos,_ground_pos(victim))


func _telegraph(u: Dictionary) -> void:
	if u.cast != "snipe":
		super(u)
		return
	# The shooter tracks one party member even across a camera/hero switch.
	var tint := AQUA if _snipe_blocked(u) else ROSE
	_lane(u,Threat.SHOT_WIDTH,tint,u.cast_left<=Threat.SHOT_LOCK,1.0-u.cast_left/u.cast_time)


func _warning_cast(u: Dictionary) -> bool:
	return u.cast in THREATS


func _warning(u: Dictionary, box: Rect2, direction := Vector2.ZERO) -> void:
	var icon: Texture2D = BLADE if u.cast=="rush" else CAST_ICONS[u.cast]
	var tint: Color = EMBER if u.cast=="rush" else WARN[u.cast][1]
	var title: String = THREATS[u.cast].split(" · ")[0]
	if u.cast=="snipe" and _snipe_blocked(u):
		title = "已遮挡"
		tint = AQUA
	elif u.cast=="rush" and u.rushing:
		title = "突进"
	elif u.cast=="slam" and u.ring:
		title = "震环"
	draw_rect(box,DARK)
	draw_rect(box,Color(tint,0.17))
	draw_texture_rect(icon,Rect2(box.position+Vector2(3,1),Vector2(18,18)),false)
	var offscreen := not direction.is_zero_approx()
	var offset := Vector2(1 if offscreen else 9,-2)
	_text(box.get_center()+offset,"%s %.1f 秒" % [title,u.cast_left],tint,14)
	if offscreen:
		var p := box.end-Vector2(12,13)
		var tip := p+direction*6
		draw_polyline(PackedVector2Array([tip-direction.rotated(0.55)*9,tip,tip-direction.rotated(-0.55)*9]),tint,3)
	var progress := clampf(1.0-u.cast_left/u.cast_time,0,1)
	draw_rect(Rect2(box.position.x,box.end.y-3,box.size.x*progress,3),tint)


func _range_flags() -> void:
	for side in [-1,1]:
		for row in [-1,1]:
			var p: Vector2 = b.SPAWN+Vector2(side*131,row*181)
			if not _view.grow(75).has_point(p): continue
			var texture: Texture2D = FLAG if side > 0 else PENNANT
			draw_rect(Rect2(p-Vector2(10,2),Vector2(26,5)),Color("24372680"))
			draw_rect(Rect2(p-Vector2(4,54),Vector2(8,56)),Color("43342c"))
			draw_rect(Rect2(p-Vector2(2,52),Vector2(3,50)),Color("c8904f"))
			draw_texture_rect_region(texture,Rect2(p-Vector2(10,62),Vector2(48,48)),
				Rect2(int(_time*6+row+2)%4*16,0,16,16))
			_gem(p+Vector2.UP*58,5,DARK)
			_gem(p+Vector2.UP*58,3,GOLD)


func _orders() -> void:
	for u: Dictionary in b.party:
		if u.hp <= 0: continue
		var selected: bool = u.id == b.hero.id
		var tint := SELECTED if selected else FRIEND
		if u.order in ["move","attack_move"] or (u.order=="cast" and u.moving):
			var p: Vector2 = u.goal
			if u.order == "attack_move": tint = HOSTILE
			if selected and u.pos.distance_to(p)>52:
				draw_dashed_line(u.pos.move_toward(p,34),p.move_toward(u.pos,16),Color(tint,0.74),2,7)
			if _view.has_point(p):
				_ring(p,13+sin(_time*5)*2 if selected else 10,tint)
				_gem(p,3,Color.WHITE)
		elif selected and u.order == "attack":
			var prey: Dictionary = b.enemy(u.target_id)
			if not prey.is_empty() and b.visible_at(prey.pos) and u.pos.distance_to(prey.pos)>u.range:
				draw_dashed_line(u.pos.move_toward(prey.pos,32),prey.pos.move_toward(u.pos,31),Color(SELECTED,0.72),2,8)
	if aim_slot < 0: return
	for o: Dictionary in b.obstacles:
		if _view.grow(o.radius).has_point(o.pos) and b.visible_at(o.pos):
			draw_circle(o.pos,o.radius,Color(DARK,0.65),false,3)
			draw_circle(o.pos,o.radius,Color(GOLD,0.85),false,1)


func _base(u: Dictionary) -> void:
	var p := _ground_pos(u).round()
	var radius := 48.0 if u.kind == "boss" else 23.0
	for j in range(-3,4):
		var w := radius * sqrt(1.0-j*j/14.0)
		draw_rect(Rect2(p.x-w,p.y+j*2-1,w*2,2),Color("07162499"))
	if u.id > 0:
		var marked: bool = u.id==b.hero.target_id or u.id==hover_id
		var color := Color.WHITE if u.id==hover_id else HOSTILE
		if marked or u.get("captain",false):
			_ring(p,radius+6,color)
			if marked:
				for side in [-1,1]: _gem(p+Vector2(side*(radius+6),0),5,color)
		return
	var selected: bool = u.id==b.hero.id
	var tint := SELECTED if selected else FRIEND
	_ring(p,34 if selected else 27,tint,0.45)
	if selected:
		for side in [-1,1]:
			var point := p + Vector2(side*35,0)
			_gem(point,7,DARK)
			_gem(point,5,SELECTED)
			_gem(point,2,Color.WHITE)
	if u.immune>0: _ring(p,39,GOLD)


func _character(u: Dictionary) -> void:
	if u.get("dummy",false):
		_target(u)
		return
	if u.id > 0:
		super(u)
		return
	var face: Vector2 = u.dir
	var p := _ground_pos(u)
	var draw: float = u.windup
	if u.cast != "" and u.cast_time > 0: draw = 1.0 - u.cast_left/u.cast_time
	var swing: float = _poses[u.id].swing/0.23
	if u.stun > 0:
		draw = -1.0
		swing = 0.0
	var phase: float = _time + u.party_index*0.637
	if _airborne(u):
		p.y -= 48.0*sin(PI*draw)
	elif draw > 0: p -= face*draw*3
	elif swing > 0: p += face*swing*5
	elif not u.moving: p.y -= roundf(sin(phase*3.8)*1.25)
	if u.build.ranger:
		_ranger(u,p,draw,swing,phase)
		return
	var col := 1 if face.y<0 else 0
	if absf(face.x) > absf(face.y): col = 2 if face.x<0 else 3
	var skin: Dictionary = SKINS.vanguard if u.build.melee else SKINS.hero
	var sheet: Texture2D = skin.idle
	var row := 0
	if swing>0 or draw>=0.3: sheet = skin.attack
	elif u.moving:
		sheet = skin.walk
		row = int(phase*10)%4
	var rect := Rect2((p-Vector2(32,64)).round(),Vector2(64,64))
	var region := Rect2(col*16,row*16,16,16)
	var mask: Texture2D = _masks.get(sheet,sheet)
	for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		draw_texture_rect_region(mask,Rect2(rect.position+d*2,rect.size),region,DARK)
	draw_texture_rect_region(sheet,rect,region,Color("a8a7d7") if u.stun>0 else Color.WHITE)
	if u.flash>0: draw_texture_rect_region(mask,rect,region,Color(Color.WHITE,clampf(u.flash*5,0,0.85)))
	elif draw>0: draw_texture_rect_region(mask,rect,region,Color(GOLD,draw*0.3))
	var side := -1 if face.x < 0 else 1
	var hand := (p+Vector2(side*19,-25 if swing>0 else -19)).round()
	if u.build.melee:
		var tilt := side*0.32
		if draw>=0: tilt = face.angle()+PI/2-side*draw*1.25
		elif swing>0: tilt = face.angle()+PI/2+side*(0.8-swing*1.1)
		draw_set_transform(hand,tilt)
		draw_texture_rect(BLADE,Rect2(-12,-42,24,54),false)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(STAFF,Rect2(hand-Vector2(6,31),Vector2(12,46)),false)
		hand.y -= 27
		draw_circle(hand,10+maxf(0,draw)*13,Color(EMBER,0.26))
		_gem(hand,5,EMBER)
		_gem(hand,2,Color.WHITE)


func _ranger(u: Dictionary, p: Vector2, draw: float, swing: float, phase: float) -> void:
	# Share the ranger's atlas and bow rig. Draw strength and recoil come from
	# this archer's own order, never a single global "last arrow" timestamp.
	var face: Vector2 = u.dir
	var col := 1 if face.y<0 else 0
	if absf(face.x)>0.55: col = 2 if face.x<0 else 3
	var side := -1 if face.x < -0.2 else 1
	var stride := sin(phase*17) if u.moving else 0.0
	p = (p-Vector2(0,absf(stride)*3)).round()
	var neck := p+Vector2.UP*20
	for i in 2:
		var end := neck + Vector2(-side*(37+10*i),1+12*i+sin(phase*6+i)*4)
		var fold := (neck+end)*0.5+Vector2.UP*(9-5*i)
		var points := PackedVector2Array([neck,fold.round(),end.round()])
		draw_polyline(points,RangerPose.INK,10)
		draw_polyline(points,RangerPose.SCARF if i==1 else Color("a52636"),6)
		draw_line(end,end.move_toward(fold,5),GOLD,5)
	for sign_x: int in [-1,1]:
		var toe := (p+Vector2(8*sign_x,-5-5*maxf(0,sign_x*stride))+face*stride*sign_x*5).round()
		draw_rect(Rect2(toe-Vector2(7,6),Vector2(14,11)),RangerPose.INK)
		draw_rect(Rect2(toe-Vector2(4,4),Vector2(8,6)),Color("885345"))
		draw_rect(Rect2(toe-Vector2(4,4),Vector2(8,2)),GOLD)
	var pulling := draw>=0 or swing>0
	var aim := face if pulling else Vector2(side,0.32).normalized()
	var pivot := neck+Vector2.DOWN*2
	if pulling: pivot.x += side*23*maxf(0,-aim.y)
	var grip := pivot+aim*(22+4*maxf(draw,swing)) if pulling else pivot+Vector2(side*24,0)
	var nock := grip-aim*(8+21*maxf(draw,0))
	var behind := (pulling and aim.y < -0.6) or (not pulling and col==1)
	if behind: _archer._weapon(self,pivot,grip,nock,aim,draw,swing)
	var body := Rect2(p-Vector2(27,60),Vector2(54,54))
	var src := Rect2(col*18,0,18,18)
	draw_texture_rect_region(_archer._sheet,body,src,Color("aaa7d7") if u.stun>0 else Color.WHITE)
	if u.flash>0: draw_texture_rect_region(_archer._flash,body,src,Color(Color.WHITE,u.flash*5))
	if not behind: _archer._weapon(self,pivot,grip,nock,aim,draw,swing)


func _target(u: Dictionary) -> void:
	var p: Vector2 = u.pos.round()
	var kick := sin(PI*clampf(u.flash/0.16,0,1))
	draw_set_transform(p,0.1*kick,Vector2(2,2))
	for side in [-1,1]:
		draw_line(Vector2(0,-14),Vector2(8*side,0),DARK,4)
		draw_line(Vector2(0,-14),Vector2(8*side,0),Color("ae7042"),2)
	draw_rect(Rect2(-3,-24,6,25),DARK)
	draw_rect(Rect2(-2,-23,4,23),Color("be854c"))
	draw_rect(Rect2(0,-23,2,23),Color("774732"))
	var center := Vector2(0,-18)
	var edge := HOSTILE if u.id == b.hero.target_id else (Color.WHITE if u.id==hover_id else DARK)
	var rings := [edge,Color("76452d"),Color("e3b268"),Color("ffefc3"),Color("b94733"),Color("ffefc3"),Color("be3a29")]
	var radii := [13,12,11,9,7,5,3]
	for i in rings.size():
		var r: int = radii[i]
		for y in range(-r+1,r):
			var w := roundi(sqrt(r*r-y*y))
			draw_rect(Rect2(-w,center.y+y,2*w,1),rings[i])
	if u.flash>0: draw_circle(center,12,Color(Color.WHITE,u.flash*4))
	draw_set_transform(Vector2.ZERO)


func _bar(u: Dictionary) -> void:
	var ally: bool = u.id <= 0
	var selected: bool = u.id == b.hero.id
	var marked: bool = u.id == b.hero.target_id or u.id == hover_id
	var captain: bool = u.get("captain",false) and not u.get("dummy",false)
	var tint := (SELECTED if selected else FRIEND) if ally else HOSTILE
	var label := ""
	var casting: bool = _warning_cast(u)
	if not ally and not casting:
		if u.get("dummy",false): label = "练习靶"
		elif marked or captain or b.mode=="practice": label = u.name
	var width := 64 if ally else (76 if captain or marked else 48)
	if label != "": width = maxi(width,ceili(_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+12)
	if casting: width = 112
	var extent := Vector2(width+24 if ally else width+6,22 if ally else (31 if label!="" else 11))
	if casting: extent.y += 24
	var feet := _ground_pos(u).round()
	var lift := 86 if u.kind=="boss" else (66 if ally or captain else 59)
	var home := Rect2(feet-Vector2(width/2.0+(21 if ally else 3),lift+extent.y),extent)
	var box := _place_label(home)
	if box.position.distance_to(home.position)>24:
		var anchor := feet-Vector2(0,30)
		var end := anchor.clamp(box.position,box.end)
		draw_line(end,anchor.move_toward(end,29),DARK,3)
		draw_line(end,anchor.move_toward(end,29),tint,1)
	var bar := box.position + Vector2(21,5) if ally else box.end-Vector2(width+3,8)
	var hp := clampf(u.hp/float(u.max_hp),0,1)
	var late: float = _poses[u.id].hp
	if ally:
		var badge := box.position+Vector2(10,11)
		draw_rect(Rect2(badge-Vector2(10,10),Vector2(21,20)),DARK)
		draw_rect(Rect2(badge-Vector2(8,8),Vector2(16,16)),tint,false,2)
		_text(badge,str(u.party_index+1),tint,14)
		if selected:
			var tip := box.position + Vector2(21+width*0.5,-2)
			for i in 4:
				draw_rect(Rect2(tip.x-i*2-2,tip.y-i*2,4+i*4,2),DARK)
				draw_rect(Rect2(tip.x-i*2-1,tip.y-i*2,2+i*4,2),SELECTED)
		draw_rect(Rect2(bar-Vector2(2,2),Vector2(width+4,15)),DARK)
		var mp := clampf(u.mp/maxf(1,u.max_mp),0,1)
		draw_rect(Rect2(bar+Vector2(0,7),Vector2(width,3)),Color("28395f"))
		draw_rect(Rect2(bar+Vector2(0,7),Vector2(roundf(width*mp),3)),Color("6ebafa"))
		if u.windup>=0 or (u.cast!="" and u.cast_time>0):
			var charge: float = u.windup if u.cast=="" else 1.0-u.cast_left/u.cast_time
			draw_rect(Rect2(bar+Vector2(-2,11),Vector2(width+4,5)),DARK)
			draw_rect(Rect2(bar+Vector2(0,12),Vector2(roundf(width*charge),3)),SELECTED)
	else:
		if casting:
			_warning(u,Rect2(box.position,Vector2(box.size.x,24)))
		elif label!="":
			draw_rect(Rect2(box.position+Vector2(1,1),Vector2(box.size.x-2,22)),Color(DARK,0.86))
			_text(bar+Vector2(width*0.5,-12),label,Color("fff2d6"),14)
		if marked:
			for side in [-1,1]:
				_gem(bar+Vector2(width*0.5+(width*0.5+6)*side,2),4,SELECTED)
	draw_rect(Rect2(bar-Vector2(2,2),Vector2(width+4,9)),DARK)
	draw_rect(Rect2(bar,Vector2(width,5)),Color("53262e"))
	draw_rect(Rect2(bar,Vector2(ceilf(width*late),5)),Color("ffe09e"))
	draw_rect(Rect2(bar,Vector2(ceilf(width*hp),5)),tint)
	draw_rect(Rect2(bar,Vector2(ceilf(width*hp),1)),Color("ffffff66"))
