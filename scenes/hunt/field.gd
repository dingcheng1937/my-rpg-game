extends "res://scenes/arena_trial/field.gd"
## Everything here, including the cursor and hit numbers, uses world coordinates.
## Only the camera owner knows which part of the screen is available under its HUD.
const Goods = preload("res://scenes/hunt/items.gd")
const Book = preload("res://scenes/hunt/skill_book.gd")
const RangerPose = preload("res://scenes/hunt/ranger_pose.gd")
const Terrain = preload("res://scenes/hunt/terrain.gd")
const HuntBattle = preload("res://scenes/hunt/battle.gd")
const GUARD_SKIN := {
	"idle": preload("res://Sprites/Hunt/Guard/Idle.png"),
	"walk": preload("res://Sprites/Hunt/Guard/Walk.png"),
	"attack": preload("res://Sprites/Hunt/Guard/Attack.png"),
}
const BAZAAR := preload("res://Sprites/Backgrounds/Tilesets/TilesetHouse.png")
const MERCHANT := preload("res://Sprites/Actor/Characters/Sultan/SeparateAnim/Idle.png")
const PENNANT := preload("res://Sprites/Backgrounds/Animated/Flag/FlagYellow16x16.png")
const SMALL := preload("res://Sprites/Items/Treasure/LittleTreasureChest.png")
const LARGE := preload("res://Sprites/Items/Treasure/BigTreasureChest.png")
const LOOT_COLORS := preload("res://scenes/hunt/gear_panel.gd").TINT
const Threat = preload("res://scenes/hunt/enemy_ai.gd")
const THREATS := {"rush":"冲锋 · 侧移", "snipe":"狙击 · 预瞄", "heal":"治疗 · 打断", "curse":"魔爆 · 离圈", "slam":"重击 · 离圈"}

var hunt_art := false
var _main_hunt := false
var _archer: RangerPose
var screen_rect := Rect2()
var item_slot := -1
var map_rect := Rect2()
var _view := Rect2()
var _map := Rect2()


func _make_terrain() -> Terrain:
	return Terrain.new()


func _ready() -> void:
	# Install the wilderness instead of building the arena backdrop. Keep the
	# shared actor sheets, silhouettes, font and effect atlas.
	_grove.free()
	_grove = _make_terrain()
	super._ready()
	_grove.position = Vector2.ZERO


func bind(battle) -> void:
	# Classic also enables hunt_art but binds a different battle subclass.
	_main_hunt = hunt_art and battle.get_script() == HuntBattle
	if _main_hunt and not _masks.has(GUARD_SKIN.idle):
		_cache_skin_masks([GUARD_SKIN])
	if hunt_art:
		if not _archer: _archer = RangerPose.new()
		_archer.reset()
	(_grove as Terrain).generate(battle.WORLD_SIZE, battle.obstacles)
	_traces.clear()
	_poses.clear()
	reset()
	super.bind(battle)


func _camera() -> Rect2:
	var rect := screen_rect if screen_rect.has_area() else get_viewport_rect()
	return Rect2(rect.position - position,rect.size)


func map_overlay() -> Rect2:
	if not map_rect.has_area(): return Rect2()
	return map_rect.grow(7).grow_side(SIDE_BOTTOM, b.boss_count*43.0 + 35.0 + b.exploration.active_challenges()*32.0)


func advance(dt: float) -> void:
	if b == null: return
	_time += dt
	_process(dt)
	for i in range(_traces.size()-1,-1,-1):
		var trace := _traces[i]
		trace.t += dt / trace.duration
		if trace.t >= 1: _traces.remove_at(i)
	# Keep visible pose state bounded even in a long session with replacements.
	var visible_world := _camera().grow(128)
	_units.clear()
	if b.hero.hp > 0: _units.append(b.hero)
	for u: Dictionary in b.enemies:
		if u.hp > 0 and (visible_world.has_point(u.pos) or u.cast in THREATS) and b.visible_at(u.pos):
			_units.append(u)
	_units.sort_custom(func(a,other): return a.pos.y < other.pos.y)
	var poses := {}
	for u in _units:
		var hp: float = u.hp / float(u.max_hp)
		var pose: Dictionary = _poses.get(u.id,{"hp":hp,"timer":0.0,"recovery":0.0,"swing":0.0})
		pose.hp = maxf(hp,move_toward(pose.hp,hp,dt*0.8))
		pose.swing = maxf(0.0,pose.swing-dt)
		# Cancelling a windup is not a hit. Use the actual launch/release.
		if u.id == 0:
			pose.swing = maxf(0.0,0.23-(b.clock-u.get("released_at",-1.0)))
		elif (u.timer > pose.timer or u.recovery > pose.recovery) and u.stun <= 0:
			pose.swing = 0.23
		pose.timer = u.timer
		pose.recovery = u.recovery
		poses[u.id] = pose
	_poses = poses
	queue_redraw()


func _on_cue(kind: String, pos: Vector2, to: Vector2, value: float) -> void:
	# Capture the skill while it is still casting. Once the cue returns the
	# slot can be emptied or rebound, even with the effect still on screen.
	if hunt_art and kind == "starshot":
		match b.skill_id(b.SPELL_KEYS.find(b.hero.cast)):
			Book.FROST: kind = "frost"
			Book.VORTEX: kind = "vortex"
	if hunt_art and b.loadout.ranger:
		if kind == "arrow": _archer.release(b.clock,to)
		elif kind in ["pierce","starshot"]: _archer.release(b.clock,pos.direction_to(to))
	match kind:
		"seal_hit": super._on_cue("w",pos,pos,value)
		"lightning": super._on_cue("r",to,pos,value)
		"cast_e": burst("wave",pos+Vector2.UP*28)
		"pierce","vault","starshot","frost","vortex":
			_traces.append({"kind":kind, "pos":pos, "end":to, "radius":value,
				"t":0.0, "duration":0.23 if kind=="pierce" else 0.40})
		"slam":
			if value == Threat.RING_RADIUS:
				_traces.append({"kind":"shock_ring","pos":to,"t":0.0,"duration":0.34})
			else: super._on_cue(kind,pos,to,value)
		"hit","magic","hurt","heal":
			burst("damage" if kind == "hit" else kind,pos,to,value)
			if kind != "heal":
				burst("hit",pos + Vector2.UP*28,b.hero.pos,value)
				_active.back().tint = FROST if kind=="magic" else (ROSE if kind=="hurt" else EMBER)
		"critical":
			for i in range(_active.size()-1,-1,-1):
				var fx: Dictionary = _active[i]
				if fx.t>0 or fx.kind!="damage" or fx.pos!=pos: continue
				fx.critical = true
				break
			burst("hit",pos+Vector2.UP*28,to,180.0)
			_active.back().tint = GOLD
		"fell":
			(_grove as Terrain).generate(b.WORLD_SIZE,b.obstacles)
			burst("hit",pos)
		"gold":
			_traces.append({"kind":kind,"pos":pos,"amount":int(value),"t":0.0,"duration":0.9})
		"level":
			burst("buff",pos+Vector2.UP*28)
			_traces.append({"kind":kind,"pos":pos,"level":int(value),"t":0.0,"duration":1.1})
		_: super._on_cue(kind,pos,to,value)


func _draw() -> void:
	if b == null: return
	_view = _camera()
	_map = map_overlay()
	_map.position -= position
	var visible_world := _view.grow(96)
	_occupied.clear()
	if _map.has_area(): _occupied.append(_map.grow(4))
	for u in _units:
		var size := Vector2(98,80) if u.kind == "boss" else Vector2(54,53)
		_occupied.append(Rect2(_ground_pos(u)-Vector2(size.x*0.5,size.y),size))
	_fireflies()
	_landmarks()
	draw_texture_rect(b.exploration.fog(),Rect2(Vector2.ZERO,b.WORLD_SIZE),false)
	_event_labels()
	_ground_markers()
	_draw_supplies()
	# Player area effects stay underneath incoming warnings, actors and HP.
	if hunt_art:
		for trace in _traces:
			if trace.kind in ["frost","vortex"]: _spell_trace(trace)
			elif trace.kind == "starshot": _ranger_trace(trace)
	for unit in b.item_effects.summons:
		if visible_world.has_point(unit.pos): _ally(unit)
	var nearest: Dictionary = b.nearest_chest()
	for chest: Dictionary in b.chests:
		if visible_world.has_point(chest.pos) and b.visible_at(chest.pos):
			_chest(chest,nearest.get("id",-1) == chest.id)
	for u in _units:
		_base(u)
		if u.get("captain",false) and u.id != b.target_id and u.id != hover_id:
			_ring(u.pos,49 if u.kind == "boss" else 28,GOLD if not u.boss else ROSE)
		if u.cast in THREATS: _telegraph(u)
	if b.phase == "fight" and aim_slot >= 0 and _view.has_point(aim_point) and not _map.has_point(aim_point):
		_draw_aim()
	for u in _units:
		if not _airborne(u): _character(u)
	if _airborne(b.hero): _character(b.hero)
	for bolt: Dictionary in b.bolts:
		if not visible_world.has_point(bolt.pos) or not b.visible_at(bolt.pos): continue
		_hunt_bolt(bolt)
	for spell: Dictionary in b.effects: _skill(spell)
	# Give threats, the player and captains the first choice of label positions.
	for pass_no in 3:
		for u in _units:
			var center := _ground_pos(u)-Vector2(0,23)
			if not _view.has_point(center):
				if pass_no == 0 and u.cast in THREATS and _view.grow(Threat.SHOT_RANGE).has_point(center):
					_cast_bar(u,_place_label(Rect2(center-Vector2(78,11),Vector2(156,22))))
				continue
			if _map.has_point(center) and u.id != 0 and u.cast not in THREATS: continue
			var priority := 0 if u.id == 0 or u.cast in THREATS else (1 if u.captain or u.id == b.target_id else 2)
			if priority == pass_no: _bar(u)
	for trace in _traces:
		if hunt_art and trace.kind in ["frost","vortex","starshot"]: continue
		if trace.kind in ["gold","shock_ring"] and not b.visible_at(trace.pos): continue
		if trace.kind == "shock_ring":
			var radius := lerpf(Threat.RING_SAFE,Threat.RING_RADIUS,trace.t)
			draw_circle(trace.pos,radius,Color(EMBER,1.0-trace.t),false,16)
			draw_circle(trace.pos,radius+7,Color(GOLD,1.0-trace.t),false,3)
		elif trace.kind == "gold":
			_text(trace.pos+Vector2(48,-10-27*trace.t),"+%d 金" % trace.amount,Color(GOLD,1.0-trace.t*trace.t),14)
		elif trace.kind == "level":
			_text(trace.pos+Vector2.UP*(115+24*trace.t),"Lv.%d" % trace.level,Color(GOLD,1.0-trace.t*trace.t),23)
		elif trace.kind in ["pierce","vault","starshot"]: _ranger_trace(trace)
		else: _trace(trace)
	_draw_impacts()


func _hunt_bolt(bolt: Dictionary) -> void:
	if bolt.friendly and b.loadout.ranger:
		_arrow(bolt.pos+Vector2.UP*28,bolt.dir,bolt.get("charged",false))
	else:
		_bolt(bolt.pos+Vector2.UP*28,bolt.dir,bolt.friendly)


func _skin_for(u: Dictionary) -> Dictionary:
	if _main_hunt and u.id > 0 and u.kind == "guard" and not u.get("captain",true):
		return GUARD_SKIN
	return super(u)


func _character(u: Dictionary) -> void:
	if u.id != 0:
		if u.flash > 0.0:
			# Render-only recoil. Collision, aiming and combat never move.
			u = u.duplicate()
			var kick: float = sin(PI*u.flash/0.16)*u.flash/0.16
			u.pos += b.hero.pos.direction_to(u.pos)*kick*(5 if u.kind == "boss" else 10)
		super(u)
		if hunt_art and u.cast in ["rush","snipe","curse"]: _windup_pose(u)
		return
	var p: Vector2 = _ground_pos(u)
	if b.loadout.ranger and hunt_art:
		var jump := 0.0
		if _airborne(u):
			_ring(u.aim,_landing_radius(),GOLD,1.0)
			jump = 48.0*sin(PI*u.cast_left/u.cast_time)
		_archer.paint(self,p,jump)
		if u.immune > 0: draw_circle(p+Vector2.UP*28,38,GOLD,false,2)
	elif b.loadout.ranger:
		# Only the render pose borrows the sniper's bow and hunter sheets.
		var pose := u.duplicate()
		pose.kind = "sniper"
		var tail := p - Vector2(u.dir.x * 23.0, 27.0)
		for i in 2:
			var tip := tail + Vector2(-u.dir.x * (20 + i*9), 8 + 5*i + sin(_time*7+i)*3)
			draw_line(p + Vector2.UP*32, tip, Color("992728") if i else ROSE, 5)
			draw_line(tip, tip + Vector2(2,3), GOLD, 3)
		super(pose)
		if u.immune > 0: draw_circle(p+Vector2.UP*28,38,GOLD,false,2)
	else: super(u)
	if b.loadout.skill_rank(Book.VOLLEY) > 0:
		for i in 2:
			var pip := p + Vector2(-6+12*i, 9)
			_gem(pip,6,DARK)
			_gem(pip,4,GOLD if u.plumes > i else Color("547375"))


func _windup_pose(u: Dictionary) -> void:
	var progress: float = 1.0-u.cast_left/u.cast_time
	var hand: Vector2 = (u.pos-u.dir*3*progress+Vector2(-19 if u.dir.x<0 else 19,-19)).round()
	match u.cast:
		"rush":
			# Shield catches the light on the side that will move forward.
			var angle: float = u.dir.angle()
			var center: Vector2 = u.pos+Vector2.UP*22
			draw_arc(center,31,angle-0.8,angle+0.8,14,DARK,7)
			draw_arc(center,31,angle-0.8,angle+0.8,14,EMBER,4)
			draw_arc(center,31,angle-0.8*progress,angle+0.8*progress,14,GOLD,3)
			if u.rushing:
				for side in [-1,1]:
					var edge: Vector2 = center+u.dir.orthogonal()*side*17
					draw_line(edge,edge-u.dir*36,GOLD,3)
		"snipe":
			var locked: bool = u.cast_left <= Threat.SHOT_LOCK
			var nock: Vector2 = hand-u.dir*progress*19
			var tip: Vector2 = hand+u.dir*(35-progress*15)
			for side in [-1,1]:
				draw_line(hand+u.dir.orthogonal()*side*16,nock,Color("fff0c7"),1)
			draw_line(nock,tip,DARK,5)
			draw_line(nock,tip,ROSE if locked else GOLD,2)
			_gem(tip,5 if locked else 3,Color.WHITE)
		"curse":
			var orb := hand+Vector2.UP*27
			for i in 3:
				var crystal := orb+Vector2.from_angle(i*TAU/3+progress*TAU)*(18-9*progress)
				_gem(crystal,5,DARK)
				_gem(crystal,3,LILAC)
			_gem(orb,4+4*progress,Color.WHITE)


func _airborne(u: Dictionary) -> bool:
	return u.id == 0 and b.leaping()


func _landing_radius() -> float:
	return Book.ALL[Book.LEAP].radius


func _draw_aim() -> void:
	_draw_hunt_aim()


func _draw_hunt_aim() -> void:
	var id: int = b.skill_id(aim_slot)
	if id < 0: return
	var skill: Dictionary = b.loadout.skill_rows[id]
	var p: Vector2 = b.hero.pos
	var aim := aim_point
	var valid: bool = b.aim_error(aim_slot,aim,hover_id).is_empty()
	var color := AQUA if valid else ROSE
	var radius: float = b.radius(aim_slot)
	var reach: float = b.reach(aim_slot)
	draw_circle(p,reach,Color(AQUA,0.06))
	draw_circle(p,reach,Color(AQUA,0.75),false,2)
	var dir := p.direction_to(aim)
	if dir.is_zero_approx(): dir = Vector2.UP
	if id == Book.ARROW:
		aim = b.Ranger.arrow_tip(b,dir)
		draw_line(p,aim,Color(color,0.16),radius*2)
		for side in [-1,1]:
			var offset: Vector2 = dir.orthogonal()*radius*side
			draw_line(p+offset,aim+offset,color,2)
			draw_line(aim,aim-dir.rotated(side*0.48)*18,color,4)
		draw_arc(aim,radius,dir.angle()-PI/2,dir.angle()+PI/2,24,color,2)
	elif skill.target == "direction":
		var shape := PackedVector2Array()
		aim = p + dir*reach
		if id == Book.SLASH:
			shape.append(p)
			for i in 37: shape.append(p + dir.rotated(b.Vanguard.HALF_ARC * (i/18.0-1.0))*reach)
		else:
			for i in 25: shape.append(p + dir.rotated(PI/2+i*PI/24)*radius)
			for i in 25: shape.append(aim + dir.rotated(-PI/2+i*PI/24)*b.Skills.WAVE_END)
		draw_colored_polygon(shape,Color(color,0.19))
		shape.append(shape[0])
		draw_polyline(shape,color,2)
	else:
		if skill.target == "enemy" and valid: aim = b.enemy(hover_id).pos
		var center := p if id == Book.VAULT else aim
		if radius > 0:
			draw_circle(center,radius,Color(color,0.16))
			draw_circle(center,radius,color,false,2)
		_ring(aim,30,color)
	draw_dashed_line(p,aim,color,2,7)
	_gem(aim,5,color)


func _arrow(p: Vector2, dir: Vector2, charged: bool) -> void:
	var tail := p-dir*(49 if charged else 26)
	var tint := GOLD if charged else AQUA
	draw_line(p,tail,Color(tint,0.38),9 if charged else 6)
	draw_line(p,tail,Color.WHITE,2)
	for side in [-1,1]:
		draw_line(p,p-dir.rotated(side*0.6)*10,tint,3)
		draw_line(tail+dir*8,tail+dir.orthogonal()*side*4,ROSE,3)


func _ranger_trace(e: Dictionary) -> void:
	var a: Vector2 = e.pos
	var z: Vector2 = e.end
	var fade: float = 1.0 - e.t
	match e.kind:
		"pierce":
			var lift := Vector2.UP*24
			draw_line(a+lift,z+lift,Color(GOLD,fade*0.55),15*fade)
			draw_line(a+lift,z+lift,Color(Color.WHITE,fade),4*fade)
			_sparks(z+lift,e.t,31,GOLD,7)
		"vault":
			_impact(a,e.t,e.radius,AQUA,GOLD)
			for i in 3:
				var offset := Vector2.UP*(13+i*10)
				draw_line(a.lerp(z,e.t)+offset,z+offset,Color(AQUA,fade),3)
		"starshot":
			draw_line(a+Vector2.UP*24,z+Vector2.UP*24,Color(GOLD,fade),5*fade)
			_impact(z,e.t,e.radius,ROSE,GOLD)
			_sparks(z,e.t,e.radius,ROSE,20)


func _spell_trace(e: Dictionary) -> void:
	var center: Vector2 = e.end
	var fade: float = 1.0-e.t
	var radius: float = e.radius
	if e.kind == "frost":
		# Branching ice crystals grow out from the point of impact.
		var ice := Color(FROST,fade)
		var length := radius*(1.0-0.66*fade*fade)
		draw_circle(center,radius,Color(FROST,0.14*fade))
		draw_circle(center,radius,ice,false,2)
		for i in 6:
			var dir := Vector2.from_angle(i*TAU/6-PI/6)
			draw_line(center,center+dir*length,ice,4)
			for side in [-1,1]:
				var branch := center+dir*(length*0.55)
				draw_line(branch,branch+dir.rotated(side*0.8)*length*0.35,ice,3)
			_gem(center+dir*length,5,Color(Color.WHITE,fade))
	else:
		# The shrinking arms show the inward displacement of a vortex.
		draw_circle(center,radius,Color("56479f",0.22*fade))
		for i in 4:
			var points := PackedVector2Array()
			for j in 17:
				var ratio := j/16.0
				var angle: float = i*TAU/4+e.t*3.3+ratio*2.0
				points.append(center+Vector2.from_angle(angle)*radius*(1-ratio)*(1.0-0.65*e.t))
			draw_polyline(points,Color("463278",fade),8)
			draw_polyline(points,Color("c8a1ff",fade),4)
			_gem(points[3],4,Color(Color.WHITE,fade))
		draw_circle(center,15*fade,DARK)
		draw_circle(center,15*fade,Color(LILAC,fade),false,3)


func _landmarks() -> void:
	var chart = b.exploration
	if chart.shop_found and _view.grow(150).has_point(chart.shop):
		_bazaar(chart.shop,chart.near_shop)
	for event in chart.events:
		if not event.found or event.state in ["done","failed"]: continue
		var p: Vector2 = event.pos
		if not _view.grow(135).has_point(p): continue
		var tint := LILAC if event.timed else GOLD
		_ring(p,102,tint,0.66)
		for i in 8:
			var q := p+Vector2.from_angle(i*TAU/8.0+_time*0.12)*Vector2(102,67)
			_gem(q,6,DARK)
			_gem(q,4,tint)
		var flag := Rect2(p+Vector2(-25,-122),Vector2(48,48))
		draw_texture_rect_region(PENNANT,flag,Rect2(int(_time*6)%4*16,0,16,16),tint)


func _event_labels() -> void:
	# A discovered event is public map information. The leading characters
	# of its trigger condition can extend beyond the current sight radius.
	var chart = b.exploration
	for event in chart.events:
		if not event.found or event.state in ["done","failed"]: continue
		var p: Vector2 = event.pos
		if not _view.grow(135).has_point(p): continue
		var tint := LILAC if event.timed else GOLD
		var title := "守卫宝藏  ·  清剿整队"
		if event.timed:
			title = chart.challenge_text(event,b.clock)
			if event.state == "waiting": title = "靠近或惊动守卫即开始  ·  " + title
		var y := p.y-137 if p.y-151 >= _view.position.y else p.y+88
		var margin := _font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x*0.5 + 22
		_landmark_label(Vector2(clampf(p.x,_view.position.x+margin,_view.end.x-margin),y),title,tint)


func _bazaar(p: Vector2, near: bool) -> void:
	var tint := AQUA if near else GOLD
	draw_circle(p,b.exploration.SHOP_RANGE,Color(tint,0.08))
	draw_circle(p,b.exploration.SHOP_RANGE,Color(tint,0.8),false,2)
	_ring(p,85,GOLD,0.42)
	# A tiled storefront, merchant, silk rug and a pair of lanterns.
	draw_texture_rect_region(BAZAAR,Rect2(p-Vector2(64,120),Vector2(128,96)),Rect2(304,0,64,48))
	draw_texture_rect_region(BAZAAR,Rect2(p-Vector2(16,30),Vector2(32,64)),Rect2(352,320,16,32))
	draw_texture_rect_region(MERCHANT,Rect2(p-Vector2(24,54),Vector2(48,48)),Rect2(0,0,16,16))
	for side in [-1,1]:
		var lamp := p+Vector2(64*side,-31)
		draw_line(lamp,lamp+Vector2.DOWN*34,DARK,6)
		draw_line(lamp,lamp+Vector2.DOWN*34,Color("da9956"),2)
		draw_circle(lamp,23+sin(_time*3)*2,Color(GOLD,0.23))
		_gem(lamp,11,DARK)
		_gem(lamp,8,GOLD)
		_gem(lamp,4,Color.WHITE)
	_landmark_label(p+Vector2(0,-137),"神秘商店  ·  F / C" if near else "神秘商店",tint)


func _landmark_label(p: Vector2, title: String, tint: Color) -> void:
	var width := _font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+34.0
	var r := Rect2(p-Vector2(width/2,13),Vector2(width,26))
	if not _view.intersects(r) or _map.intersects(r): return
	_occupied.append(r)
	draw_rect(r,Color(DARK,0.94))
	for x in [r.position.x+7,r.end.x-7]: _gem(Vector2(x,p.y),3,tint)
	_text(p,title,tint)


func _draw_supplies() -> void:
	for ward in b.supplies.wards:
		if not _view.grow(40).has_point(ward.pos): continue
		_ring(ward.pos,14,GOLD if ward.item==200 else AQUA)
		draw_texture_rect(Goods.icon(ward.item),Rect2(ward.pos-Vector2(14,30),Vector2(28,28)),false)
	if b.supplies.channel>0:
		draw_arc(b.hero.pos,39,-PI/2,-PI/2+TAU*clampf(1.0-(b.supplies.channel-b.clock)/3.0,0,1),40,AQUA,4)
	if b.hero.get("item_hidden",false) or b.supplies.smoked(b):
		_ring(b.hero.pos,38,LILAC,0.7)
	if item_slot<0 or not _view.has_point(aim_point) or _map.has_point(aim_point): return
	var id: int = b.loadout.gear[item_slot]
	var reach := Goods.reach(id)
	var p: Vector2 = b.hero.pos
	var to := aim_point
	var target: Dictionary = b.enemy(hover_id)
	var valid := true
	if Goods.target(id) == "enemy":
		if not target.is_empty(): to = target.pos
		elif id in [104,174,178] and (p+Vector2.UP*24).distance_to(aim_point)<33: to = p
		else: valid = false
	if reach>0:
		draw_circle(p,reach,Color(AQUA,0.06))
		draw_circle(p,reach,Color(AQUA,0.8),false,1.5)
		valid = valid and p.distance_to(to)<=reach
	var tint := AQUA if valid else ROSE
	draw_dashed_line(p,to,tint,2,6)
	_ring(to,28,tint)
	if id in [181,200,201]:
		var radius := 175.2 if id==181 else (260.0 if id==201 else 380.0)
		draw_circle(to,radius,Color(tint,0.09))
		draw_circle(to,radius,tint,false,2)
	_gem(to,5,tint)


func _ally(unit: Dictionary) -> void:
	var key := "sniper" if unit.kind=="archer" else "guard"
	if unit.kind=="illusion": key = "sniper" if b.loadout.ranger else ("vanguard" if b.loadout.melee else "hero")
	elif unit.kind=="tamed": key = "healer"
	var skin: Dictionary = SKINS[key]
	var d: Vector2 = unit.dir
	var col := 1 if d.y<0 else 0
	if absf(d.x)>absf(d.y): col = 2 if d.x<0 else 3
	var row := 0
	var sheet: Texture2D = skin.idle
	if unit.swing>0: sheet = skin.attack
	elif unit.moving:
		sheet = skin.walk
		row = int(_time*10)%4
	var p: Vector2 = unit.pos.round()
	_ring(p,21,AQUA,0.8)
	var size := 54 if unit.kind=="illusion" else 46
	var rect := Rect2(p-Vector2(size*0.5,size),Vector2(size,size))
	draw_texture_rect_region(sheet,rect,Rect2(col*16,row*16,16,16),Color("92ffffd9"))
	_gem(p+Vector2.UP*(size+4),4,AQUA)


func _fireflies() -> void:
	# Phase comes from the world cell. Scrolling cannot spawn a new random swarm.
	for ix in range(floori(_view.position.x/108)-1,ceili(_view.end.x/108)+1):
		for iy in range(floori(_view.position.y/104)-1,ceili(_view.end.y/104)+1):
			var phase := ix*213.57 + iy*139.3
			var brightness := sin(phase*4 + _time*1.7)
			if brightness < 0.15: continue
			var p := Vector2(ix*108+45*sin(phase)+11*cos(phase+_time),
					iy*104+56*cos(phase*1.7)+6*sin(phase+_time*0.7)).round()
			_firefly(p,brightness)


func _firefly(p: Vector2, brightness: float) -> void:
	draw_circle(p,6,Color(GOLD,brightness*0.15))
	draw_rect(Rect2(p,Vector2(3,3)),Color("fffab6",brightness*0.9))


func _ground_markers() -> void:
	if b.phase != "fight": return
	if not b.approach.is_empty():
		var point: Vector2 = b.approach.point
		draw_dashed_line(b.hero.pos,point,Color(AQUA,0.76),2,7)
		_ring(point,22,AQUA)
	if b.moving and _view.has_point(b.destination):
		var r := 13.0 + sin(_time*5.0)*2
		_ring(b.destination,r,AQUA,0.65)
		_gem(b.destination,4,Color.WHITE)
	var target: Dictionary = b.enemy(b.target_id)
	if not target.is_empty() and b.chasing and b.visible_at(target.pos):
		var p: Vector2 = b.hero.pos
		if p.distance_to(target.pos) > b.hero.range:
			draw_dashed_line(p.move_toward(target.pos,28),Vector2(target.pos).move_toward(p,28),Color(GOLD,0.7),2,8)
	if aim_slot >= 0:
		for obstacle: Dictionary in b.obstacles:
			if _view.grow(obstacle.radius).has_point(obstacle.pos) and b.visible_at(obstacle.pos):
				draw_circle(obstacle.pos,obstacle.radius,Color(DARK,0.65),false,3)
				draw_circle(obstacle.pos,obstacle.radius,Color(GOLD,0.85),false,1)


func _telegraph(u: Dictionary) -> void:
	var progress: float = 1.0 - u.cast_left / u.cast_time
	match u.cast:
		"rush":
			_lane(u,Threat.RUSH_WIDTH,EMBER,true,progress)
		"snipe":
			var blocked: bool = b.is_blocked(u.pos,Threat.feet(b))
			_lane(u,Threat.SHOT_WIDTH,AQUA if blocked else ROSE,u.cast_left<=Threat.SHOT_LOCK,progress)
		"curse":
			draw_circle(u.aim,Threat.RUNE_RADIUS,Color(LILAC,0.17))
			draw_circle(u.aim,Threat.RUNE_RADIUS,LILAC,false,3)
			draw_arc(u.aim,Threat.RUNE_RADIUS-6,-PI/2,TAU*progress-PI/2,64,GOLD,3)
			for i in 6:
				var d := Vector2.from_angle(_time*1.8+i*TAU/6.0)
				_gem(u.aim+d*Threat.RUNE_RADIUS*(1.0-progress),5,LILAC)
		"slam":
			if not u.ring:
				super._telegraph(u)
				return
			draw_arc(u.aim,(Threat.RING_SAFE+Threat.RING_RADIUS)/2,0,TAU,96,
				Color(ROSE,0.23),Threat.RING_RADIUS-Threat.RING_SAFE)
			draw_circle(u.aim,Threat.RING_RADIUS,ROSE,false,4)
			draw_circle(u.aim,Threat.RING_SAFE,AQUA,false,3)
			draw_arc(u.aim,Threat.RING_RADIUS-6,-PI/2,TAU*progress-PI/2,96,GOLD,3)
		_: super._telegraph(u)


func _lane(u: Dictionary, radius: float, tint: Color, locked: bool, progress: float) -> void:
	var start: Vector2 = u.pos
	var end: Vector2 = u.aim
	var normal := start.direction_to(end).orthogonal()
	var fill := Color(tint,0.23 if locked else 0.10)
	draw_line(start,end,fill,2.0*radius)
	for p in [start,end]: draw_circle(p,radius,fill)
	for side in [-1,1]:
		var edge: Vector2 = normal * radius * side
		if locked: draw_line(start+edge,end+edge,tint,2)
		else: draw_dashed_line(start+edge,end+edge,tint,2,8)
		draw_line(end-u.dir*19+edge*0.6,end,tint,3)
	draw_line(start,start.lerp(end,progress),Color(GOLD,0.9),3)


func _chest(chest: Dictionary, near: bool) -> void:
	var p: Vector2 = chest.pos.round()
	var tint: Color = LOOT_COLORS[chest.tier]
	var phase: float = _time*3.8 + chest.id
	var size := 64.0 if chest.boss else 48.0
	var body := Rect2(p - Vector2(size*0.5,size-5+roundf(sin(phase)*2)),Vector2.ONE*size)
	var texture := LARGE if chest.tier >= 2 else SMALL
	var src := Rect2(0,0,16,texture.get_height())
	draw_circle(body.get_center(),size*0.8,Color(tint,0.12))
	_ring(p,size*0.61,tint)
	if near: _ring(p,size*0.72,Color.WHITE)
	draw_texture_rect_region(texture,body.grow(3),src,Color(DARK,0.85))
	draw_texture_rect_region(texture,body,src)
	for i in 6:
		var t := fposmod(phase*0.23+i/6.0,1.0)
		var spark := p + Vector2(sin(phase+i*3.6)*size*0.58,-t*size*1.5)
		_gem(spark,3,Color(tint,sin(PI*t)))
	_occupied.append(body)
	if _view.has_point(body.get_center()) and not _map.has_point(body.get_center()):
		var box := _place_label(Rect2(p.x-41,body.position.y-23,82,22))
		draw_rect(box,Color(DARK,0.86))
		_text(box.get_center(),"Lv.%d 宝箱" % chest.level,tint,14)


const LABEL_ROWS := [0,-21,21,-42,42,-63,63,-84,84,110,140]
const LABEL_COLUMNS := [0,20,-20,44,-44,64,-64,88,-88,109,-109,136,-136,164,-164,198,-198]


func _place_label(home: Rect2) -> Rect2:
	var safe := _view.grow(-5)
	var best := home
	best.position = home.position.clamp(safe.position,safe.end-home.size)
	var score := INF
	for dy in LABEL_ROWS:
		if dy*dy*2 >= score: continue
		for dx in LABEL_COLUMNS:
			var test := Rect2(home.position + Vector2(dx,dy),home.size)
			test.position = test.position.clamp(safe.position,safe.end-test.size).round()
			# Prefer a label beside its owner over one above another actor.
			var cost := test.position.distance_squared_to(home.position) + pow(test.position.y-home.position.y,2)
			if cost >= score: continue
			for avoid in _occupied:
				if test.intersects(avoid):
					cost = INF
					break
			if cost < score:
				best = test
				score = cost
	_occupied.append(best)
	return best


func _bar(u: Dictionary) -> void:
	var hero: bool = u.id == 0
	var captain: bool = not hero and u.captain
	var boss: bool = u.kind == "boss"
	var marked: bool = not hero and (u.id == hover_id or u.id == b.target_id)
	var feet := _ground_pos(u)
	var color := AQUA if hero else (Color("ff956f") if boss else GOLD)
	var label := ""
	if u.stun > 0: label = "眩晕 %.1f" % u.stun
	elif u.get("item_invulnerable",false): label = "吹起"
	elif u.get("item_silence",0)>0: label = "沉默"
	elif u.get("item_disarm",false): label = "缴械"
	elif u.get("exposed_until",0.0) > b.clock: label = "硬直 %.1f" % (u.exposed_until-b.clock)
	elif u.get("champion",false): label = "Lv.%d %s · 英雄" % [u.level,u.name]
	elif captain or marked: label = "Lv.%d %s" % [u.level,u.name]
	elif u.kind=="sniper" and b.supplies.camouflaged(b,u): label = "伪装"
	var warning: bool = u.cast in THREATS or (not hero and u.has("hero_id") and u.cast!="") or u.get("stomp_left",-1.0)>=0
	var width := 106 if boss else (74 if hero or captain else 46)
	var show_mp: bool = hero or u.has("hero_id") or u.kind=="khan"
	var size := Vector2(width+6,16 if show_mp else 11)
	if label != "":
		size.x = maxf(size.x,_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+(30 if captain else 12))
		size.y += 21
	if warning:
		size.x = maxf(size.x,156.0)
		size.y += 24
	var lift := 88.0 if boss else (67.0 if hero or captain else 57.0)
	var home := Rect2(feet-Vector2(size.x/2,lift+size.y),size)
	var rect := _place_label(home)
	var center := rect.get_center().x
	var offset := rect.position.distance_to(home.position)
	var plain := not hero and not captain and not marked and not warning and label.is_empty()
	# A displaced, full-health minion bar can easily look like its captain's HP.
	if plain and offset > 26:
		_occupied.pop_back()
		if u.hp == u.max_hp: return
		rect = _place_label(Rect2(feet+Vector2(-size.x/2,6),size))
		center = rect.get_center().x
	if not plain and offset > 28:
		var anchor := feet-Vector2(0,28)
		var tail := anchor.clamp(rect.position,rect.end)
		draw_line(tail,anchor.move_toward(tail,33),Color(DARK,0.72),3)
		draw_line(tail,anchor.move_toward(tail,33),Color(color,0.75),1)
	var p := Vector2(center,rect.end.y-(13 if show_mp else 8)).round()
	var bar := Rect2(p-Vector2(width*0.5,0),Vector2(width,5))
	var ratio := clampf(u.hp / float(u.max_hp),0,1)
	draw_rect(bar.grow(2),DARK)
	draw_rect(bar,Color("53262e"))
	draw_rect(Rect2(bar.position,Vector2(ceilf(width*_poses[u.id].hp),5)),Color("ffe09e"))
	draw_rect(Rect2(bar.position,Vector2(ceilf(width*ratio),5)),AQUA if hero else ROSE)
	draw_rect(Rect2(bar.position,Vector2(ceilf(width*ratio),1)),Color("ffffff77"))
	if show_mp:
		draw_rect(Rect2(bar.position+Vector2(-2,6),Vector2(width+4,5)),DARK)
		draw_rect(Rect2(bar.position+Vector2(0,6),Vector2(ceilf(width*u.mp/u.max_mp),3)),Color("68affc"))
		if hero and (u.windup >= 0 or u.cast != ""):
			var progress: float = u.windup if u.cast == "" else 1.0-u.cast_left/u.cast_time
			draw_rect(Rect2(bar.position+Vector2(-2,11),Vector2(width+4,6)),DARK)
			draw_rect(Rect2(bar.position+Vector2(0,12),Vector2(width*progress,4)),GOLD)
		elif b.clock-u.get("released_at",-1.0) < 0.10:
			draw_rect(Rect2(bar.position+Vector2(0,12),Vector2(width,3)),AQUA)
	if hero:
		var tip := Vector2(center,rect.position.y-3)
		for i in 4:
			draw_rect(Rect2(tip.x-i*2-1,tip.y-i*2,2+i*4,2),AQUA)
	if marked:
		for side in [-1,1]: _gem(p+Vector2((width*0.5+6)*side,2),4,GOLD)
	if label != "":
		var label_pos := p+Vector2(0,-13)
		draw_rect(Rect2(rect.position.x,label_pos.y-10,rect.size.x,20),Color(DARK,0.9))
		if captain:
			if u.get("champion",false):
				draw_texture_rect(Goods.icon(u.hero_item),Rect2(rect.position.x+2,label_pos.y-9,18,18),false)
			else: _crown(Vector2(rect.position.x+11,label_pos.y),color)
			label_pos.x += 8
		_text(label_pos,label,color if captain or hero else Color("fff8d1"),14)
	if warning: _cast_bar(u,Rect2(rect.position,Vector2(rect.size.x,22)))


func _crown(p: Vector2, tint: Color) -> void:
	draw_rect(Rect2(p.x-6,p.y,12,5),tint)
	for x in [-6,0,6]:
		_gem(p+Vector2(x,-2 if x else -4),3,tint)
	_gem(p+Vector2(0,1),2,Color("a34235"))


func _cast_bar(u: Dictionary, box: Rect2) -> void:
	var name_text: String = THREATS[u.cast]
	var tint: Color = EMBER if u.cast == "rush" else WARN[u.cast][1]
	var icon: Texture2D = BLADE if u.cast == "rush" else CAST_ICONS[u.cast]
	if u.cast == "rush" and u.rushing:
		name_text = "突进中"
	elif u.cast == "snipe":
		if b.is_blocked(u.pos,Threat.feet(b)):
			name_text = "已遮挡"
			tint = AQUA
		elif u.cast_left <= Threat.SHOT_LOCK:
			name_text = "锁定 · 侧移"
	elif u.cast == "slam" and u.ring:
		name_text = "震环 · 贴身"
	draw_rect(box,DARK)
	draw_rect(box,Color(tint,0.16))
	draw_texture_rect(icon,Rect2(box.position+Vector2(4,1),Vector2(18,18)),false)
	_text(box.get_center()+Vector2(9,-2),name_text+" %.1f 秒" % u.cast_left,tint,14)
	draw_rect(Rect2(box.position.x,box.end.y-3,box.size.x*(1.0-u.cast_left/u.cast_time),3),tint)


func _draw_impacts() -> void:
	# The original effect layer clamps numbers to its arena. Here they must scroll
	# with their targets, and may only displace other labels inside the live view.
	for fx in _active:
		var p: Vector2 = fx.pos
		if fx.kind != "move" and not b.visible_at(p): continue
		var t: float = fx.t
		match fx.kind:
			"move", "attack": _marker(p,t,fx.kind=="attack")
			"hit":
				var tint: Color = fx.get("tint",EMBER)
				var size := clampf(24.0+sqrt(fx.amount)*1.6,29,54)
				_sparks(p,t,size,tint,7)
				if t < 0.58:
					var dir: Vector2 = fx.dest.direction_to(p+Vector2.DOWN*28)
					if dir.is_zero_approx(): dir = Vector2.RIGHT
					var flash := Color(tint,1.0-t/0.58)
					draw_line(p-dir*size*0.42,p+dir*size*(0.4+t),flash,4.0)
					draw_arc(p,7.0+size*t,dir.angle()-1.2,dir.angle()+1.2,12,flash,3)
			"kill": _dissolve(p,t)
			"wave": _sparks(p,t,25,FROST,7)
			"buff": _buff(p,t)
			"seal": _impact(p,t,fx.amount,EMBER,Color("ff652e"))
			"boss": _impact(p,t,fx.amount,ROSE,LILAC)
			"strike": _lightning(p,t)
			"heal": _heal(p+Vector2.UP*28,t)
	for fx in _active:
		if fx.kind not in NUMBERS or fx.amount == 0 or not _view.has_point(fx.pos) or _map.has_point(fx.pos): continue
		if not b.visible_at(fx.pos): continue
		var point: Vector2 = fx.pos + Vector2(49 if fx.kind == "hurt" else 0,-97-40*fx.t)
		var critical: bool = fx.get("critical",false)
		var extent := Vector2(92,32) if critical else Vector2(50,22)
		var tag := _place_label(Rect2(point-extent/2,extent))
		var value := str(roundi(absf(fx.amount)))
		if critical: value = "暴击 " + value
		if fx.kind in ["heal","gold"]: value = "+" + value
		var alpha := 1.0 - smoothstep(0.65,1.0,fx.t)
		var font_size := (22 if fx.t < 0.15 else 17) + (6 if critical else 0)
		_text(tag.get_center(),value,Color(GOLD if critical else NUMBERS[fx.kind],alpha),font_size)
