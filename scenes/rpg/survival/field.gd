extends "res://scenes/rpg/tactics/tactics_field.gd"
## The cursor always describes the currently selected caster, but particles
## are keyed to the actual source of a released spell.
const HuntArt = preload("res://scenes/hunt/classic/battle_art.gd")
var art := HuntArt.new()
const PING_TIME := 0.35
const Markers = preload("res://scenes/rpg/survival/markers.gd")
var marks: Array[Dictionary] = []
var _diamond := Markers.diamond()
var _mote := Markers.mote(GOLD)
var _rings := {}
var _offsets: Array[Vector2] = []


# Changing the departure roster only replaces the actors. Reuse this
# field's baked woodland until the per-run obstacle layout changes.
class SurvivalFloor extends RangeFloor:
	var _layout: Array = []
	func generate(world: Vector2, obstacles: Array) -> void:
		if _ground and _size==Vector2i(world*0.5) and _layout==obstacles: return
		_layout = obstacles.duplicate(true)
		super(world,obstacles)


func _make_terrain() -> Terrain:
	return SurvivalFloor.new()


func _firefly(p: Vector2, brightness: float) -> void:
	draw_texture(_mote,p-Vector2(6,6),Color(1,1,1,brightness))


func _gem(p: Vector2, r: float, color: Color) -> void:
	draw_texture_rect(_diamond,Rect2(p-Vector2.ONE*r,Vector2.ONE*(2*r)),false,color)


func _ring(p: Vector2, radius: float, tint: Color, depth := 0.4) -> void:
	# Keep a bounded set of foot rings. Animated skill ranges stay dynamic.
	if radius!=roundf(radius) or radius>60 or depth not in [0.4,0.45]:
		super(p,radius,tint,depth)
		return
	var dim := Vector2(radius,radius*depth)
	if not _rings.has(dim):
		var loop := PackedVector2Array()
		for i in 49: loop.append((Vector2.from_angle(i*TAU/48)*dim).round())
		_rings[dim] = loop
	draw_set_transform(p)
	draw_polyline(_rings[dim],Color(tint,0.14),10.0)
	draw_polyline(_rings[dim],Color(DARK,0.85),5.0)
	draw_polyline(_rings[dim],tint,2.0)
	draw_set_transform(Vector2.ZERO)


func _place_label(home: Rect2) -> Rect2:
	# Test the shared label grid in ascending cost order. Near a screen edge
	# use the full search, which considers clamped positions as well.
	if _offsets.is_empty():
		for y in LABEL_ROWS:
			for x in LABEL_COLUMNS: _offsets.append(Vector2(x,y))
		_offsets.sort_custom(func(a,c): return a.x*a.x+2*a.y*a.y<c.x*c.x+2*c.y*c.y)
	var safe := _view.grow(-5)
	var anchor := home.position.round()
	for offset in _offsets:
		var rect := Rect2(anchor+offset,home.size)
		if not safe.encloses(rect): continue
		var free := true
		for avoid in _occupied:
			if rect.intersects(avoid):
				free = false
				break
		if free:
			_occupied.append(rect)
			return rect
	return super(home)


func _ready() -> void:
	super()
	art.prepare()


func bind(battle) -> void:
	art.clear()
	marks.clear()
	super(battle)


func confirm(unit: Dictionary, action: String, point: Vector2, target: int) -> void:
	var tint := FRIEND
	if action in ["stop","stance","guard","potion","mana"]: point = unit.pos
	elif action in ["attack","attack_move"]: tint = HOSTILE
	elif action != "move": tint = AQUA
	if target>0:
		# A party focus order has a single reticle, even with six attackers.
		for i in range(marks.size()-1,-1,-1):
			if marks[i].target==target and marks[i].tint==tint: marks.remove_at(i)
	if marks.size() >= 18: marks.pop_front()
	marks.append({"point":point,"tint":tint,"target":target,"left":PING_TIME})
	queue_redraw()


func tick_feedback(dt: float) -> void:
	for mark in marks: mark.left -= dt
	while not marks.is_empty() and marks.front().left <= 0: marks.pop_front()


func advance(dt: float) -> void:
	super(dt)
	if b == null: return
	art.advance(b)
	if b.item_effects.summons.is_empty(): return
	for unit: Dictionary in b.item_effects.summons:
		if unit.id!=b.hero.id: _units.append(unit)
	_units.sort_custom(func(a,c): return a.pos.y<c.pos.y)


func _orders() -> void:
	super()
	var preview: bool = not b.hero.get("temporary",false) and b.hero.hp>0 and b.hero.id<=0 \
		and b.loadout.slots.any(func(id): return id in Book.RAZES) and aim_slot<0 and get_parent().panel.is_empty()
	art.ground(self,preview,get_parent().bindings.names(0,4) if preview else [])
	for a in b.actors: art.souls(self,a.magic.flights)


func _warning_cast(u: Dictionary) -> bool:
	return super(u) or (u.id>0 and u.cast!="" and (u.has("hero_id") or u.has("neutral")))


func _warning(u: Dictionary, box: Rect2, direction := Vector2.ZERO) -> void:
	if u.cast in THREATS: super(u,box,direction)
	else: art.cast_bar(self,u,box)


func _skill(e: Dictionary) -> void:
	if e.action in [Book.HAIL,Book.METEOR]: super(e)


func _hunt_bolt(bolt: Dictionary) -> void:
	if bolt.has("style"): art.bolt(self,bolt)
	else: super(bolt)


func _character(s: Dictionary) -> void:
	if not s.get("temporary",false):
		var marked: bool = s.id>0 and (s.id==b.hero.target_id or s.id==hover_id)
		if art.character(self,s,_ground_pos(s),marked): return
		super(s)
		return
	var p: Vector2 = s.pos.round()
	var owner = b.party[s.owner_index].build
	var key := "sniper" if s.ranged else "guard"
	if s.kind=="illusion": key = "sniper" if owner.ranger else ("vanguard" if owner.melee else "hero")
	elif s.kind=="tamed": key = "healer"
	var skin: Dictionary = SKINS[key]
	var d: Vector2 = s.dir
	var col := 1 if d.y<0 else 0
	if absf(d.x)>absf(d.y): col = 2 if d.x<0 else 3
	var sheet: Texture2D = skin.idle
	var row := 0
	if s.swing>0 or s.windup>0.3: sheet = skin.attack
	elif s.moving:
		sheet = skin.walk
		row = int(_time*10)%4
	var size := 54 if s.kind=="illusion" else 46
	var rect := Rect2(p-Vector2(size*0.5,size),Vector2(size,size))
	draw_texture_rect_region(sheet,rect,Rect2(col*16,row*16,16,16),Color.WHITE if s.flash>0 else Color("89f6ffda"))


func _reticle(at: Vector2, radius: float, tint: Color) -> void:
	for axis in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
		var tip: Vector2 = at+axis*radius
		for side in [-1,1]:
			var base: Vector2 = tip+axis.rotated(side*0.65)*8
			draw_line(tip,base,Color(DARK,tint.a),5,true)
			draw_line(tip,base,tint,2,true)


func _draw() -> void:
	super()
	if b == null: return
	for mark in marks:
		var target: Dictionary = b.enemy(mark.target)
		var locked: bool = not target.is_empty() and b.visible_at(target.pos)
		var at: Vector2 = target.pos-Vector2(0,24) if locked else mark.point
		if not _view.has_point(at): continue
		var life: float = mark.left/PING_TIME
		_reticle(at,(27 if locked else 3)+18*life*life,Color(mark.tint,minf(life*3,1)))
	var game = get_parent()
	if game.attack_aim and _view.has_point(aim_point) and game.hud.action_at(game.cursor).is_empty():
		_reticle(aim_point,7,HOSTILE)


func _base(u: Dictionary) -> void:
	if u.get("temporary",false):
		var p: Vector2 = u.pos.round()
		var selected: bool = u.party_index in get_parent().selected
		var color := SELECTED if u.id==b.hero.id else FRIEND
		_ring(p,24 if selected else 18,color if selected else Color(AQUA,0.46),0.45)
		if selected:
			for side in [-1,1]: _gem(p+Vector2(side*24,0),4,color)
		return
	super(u)
	if u.id>0 or u.party_index not in get_parent().selected: return
	# The facing pip stays attached to the feet throughout a turn.
	var d := Vector2(u.dir.x,u.dir.y*0.47)
	var tip: Vector2 = _ground_pos(u)+d*39
	var tint := SELECTED if u.id==b.hero.id else FRIEND
	_gem(tip,5,DARK)
	_gem(tip,3,tint)


func _on_cue(kind: String, pos: Vector2, to: Vector2, value: float) -> void:
	if art.cue(b,kind,pos,to,value): return
	var h: Dictionary = b.cue_actor
	if not h.is_empty() and kind.begins_with("cast_"): _cast_releases[h.id] = b.clock
	if kind == "starshot" and not h.is_empty():
		var id: int = b.actors[h.party_index].skill_id(b.SPELL_KEYS.find(h.cast))
		if id == Book.FROST: kind = "frost"
		if id == Book.VORTEX: kind = "vortex"
	super(kind,pos,to,value)


func _draw_aim() -> void:
	_draw_hunt_aim()


func _landmarks() -> void:
	if not _view.grow(175).has_point(b.FIRE_POS): return
	# Keep the formation centre clear. The pit sits inside the actual
	# rest radius, on the side opposite the ranged starting positions.
	JourneyArt.fire_ring(self,b.FIRE_POS)
	JourneyArt.fire_pit(self,b.FIRE_POS+Vector2(83,72))


func _event_labels() -> void:
	for overlay: Rect2 in get_parent().hud.battle_overlays():
		_occupied.append(Rect2(overlay.position-position,overlay.size).grow(3))
	if _view.has_point(b.FIRE_POS) and not b.in_combat and get_parent().panel.is_empty():
		_waypoint(b.FIRE_POS+Vector2(81,109),"篝火  J",GOLD)
	# An opening objective and drops persist through hero/camera changes.
	if b.cleared_squads == 0 and not b.squads.is_empty():
		var camp: Dictionary = b.squads.front()
		if not camp.active: _waypoint(camp.home+Vector2(0,102),"首营  ·  右键集火",GOLD)
	for g in b.squads:
		if not g.boss or g.members.is_empty(): continue
		var captain: Dictionary = g.members.front()
		if _view.grow(-16).has_point(captain.pos) and b.visible_at(captain.pos): continue
		var d := _view.get_center().direction_to(captain.pos)
		var edge := _view.size*0.5-Vector2(76,60)
		var scale_to_edge := minf(edge.x/maxf(absf(d.x),0.001),edge.y/maxf(absf(d.y),0.001))
		var p := _view.get_center()+d*scale_to_edge
		var text := "%s  Lv.%d" % [g.get("title","追兵"),captain.level] if g.captain_id >= 0 else "残兵"
		var box := _place_label(Rect2(p-Vector2(51,13),Vector2(102,26)))
		draw_rect(box,Color(DARK,0.92))
		_text(box.get_center(),text,HOSTILE,15)
		var tip := p+d*34
		draw_colored_polygon(PackedVector2Array([tip+d*10,tip-d*6+d.orthogonal()*8,tip-d*6-d.orthogonal()*8]),HOSTILE)


func _bar(u: Dictionary) -> void:
	if u.get("temporary",false):
		var lead: bool = u.id==b.hero.id
		var color := SELECTED if lead else FRIEND
		var lift := 68 if u.kind=="illusion" else 60
		var health := _place_label(Rect2(u.pos-Vector2(23,lift),Vector2(46,10)))
		draw_rect(health,DARK)
		draw_rect(Rect2(health.position+Vector2(2,2),Vector2(42*u.hp/u.max_hp,4)),color)
		draw_rect(Rect2(health.position+Vector2(2,7),Vector2(42*(u.until-b.clock)/u.duration,1)),Color.WHITE)
		if lead: _gem(health.get_center()+Vector2.UP*10,5,color)
		return
	super(u)
	if u.id <= 0: return
	var text := ""
	if u.get("cyclone_left",0.0)>0: text = "吹起"
	elif u.stun>0: text = "眩晕"
	elif u.get("item_silence",0.0)>0: text = "沉默"
	if text.is_empty(): return
	var box := _place_label(Rect2(u.pos-Vector2(27,99),Vector2(54,21)))
	draw_rect(box,Color(DARK,0.9))
	_text(box.get_center(),text,AQUA,14)
