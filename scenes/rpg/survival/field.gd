extends "res://scenes/rpg/tactics/tactics_field.gd"
## The cursor always describes the currently selected caster, but particles
## are keyed to the actual source of a released spell.
const HuntArt = preload("res://scenes/hunt/classic/battle_art.gd")
const RogueArt = preload("res://scenes/rpg/survival/rogue_art.gd")
const RogueVFX = preload("res://scenes/rpg/survival/rogue_vfx.gd")
const RBook = preload("res://scenes/rpg/survival/rogue_book.gd")
var art := HuntArt.new()
var rogue_vfx := RogueVFX.new()
const PING_TIME := 0.35
const Markers = preload("res://scenes/rpg/survival/markers.gd")
var marks: Array[Dictionary] = []
var _diamond := Markers.diamond()
var _mote := Markers.mote(GOLD)
var _star := Markers.stun_star()
var _stuns: Dictionary[int,Rect2] = {}
var _orbits: Array[Rect2] = []
var _rings := {}
var _offsets: Array[Vector2] = []
var loot_labels := {}
var _highlight := -1
var _pointed := -1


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


func _camera() -> Rect2:
	var rect := screen_rect if screen_rect.has_area() else get_viewport_rect()
	var z := maxf(0.01, scale.x)
	return Rect2((rect.position - position) / z, rect.size / z)


func _text(pos: Vector2, words: String, color: Color, size := 15) -> void:
	var z := maxf(1.0, scale.x)
	if z <= 1.01:
		super(pos, words, color, size)
		return
	var inv_z := 1.0 / z
	var x := _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	var p := Vector2(-x, (_font.get_ascent(size) - _font.get_descent(size)) * 0.5).round()
	draw_set_transform(pos, 0.0, Vector2.ONE * inv_z)
	draw_string_outline(_font, p, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(DARK, color.a))
	draw_string(_font, p, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	draw_set_transform(Vector2.ZERO)


func bind(battle) -> void:
	art.clear()
	rogue_vfx.clear()
	marks.clear()
	loot_labels.clear()
	super(battle)


func loot_at(point: Vector2) -> Dictionary:
	if b.chests.is_empty() and b.loot.ground.is_empty(): return {}
	# Labels are placed around bodies. A click on an enemy itself always
	# focuses it, even when it is standing on the requested chest.
	for id in loot_labels:
		if not loot_labels[id].has_point(point): continue
		var source: Dictionary = b.loot.find(b,id)
		if not source.is_empty() and b.visible_at(source.pos): return source
	if b.pick(point)>=0: return {}
	var nearest := {}
	var distance := INF
	for source in b.loot.sources(b):
		var body := _loot_body(source)
		if not body.has_point(point): continue
		var d := body.get_center().distance_squared_to(point)
		if d<distance and b.visible_at(source.pos):
			nearest = source
			distance = d
	return nearest


func _loot_body(source: Dictionary) -> Rect2:
	var z := maxf(1.0, scale.x)
	if z > 1.01:
		var screen_sz := 28.0 if source.has("piece") else (44.0 if source.boss else 36.0)
		var size := screen_sz / z
		return Rect2(source.pos - Vector2(size * 0.5, size - 3.0 / z), Vector2.ONE * size)
	var size := 38.0 if source.has("piece") else (64.0 if source.boss else 48.0)
	return Rect2(source.pos-Vector2(size*0.5,size-5),Vector2.ONE*size)


func _draw_supplies() -> void:
	super()
	for source in b.loot.ground:
		if not _view.grow(40).has_point(source.pos) or not b.visible_at(source.pos): continue
		var body := _loot_body(source)
		var tint: Color = LOOT_COLORS[source.tier]
		_ring(source.pos,23,GOLD if source.id==_highlight else tint)
		draw_rect(body,DARK)
		draw_rect(body,tint,false,1.5)
		draw_texture_rect(b.Items.icon(source.piece.item),body.grow(-3),false)
		var title: String = b.Items.title(source.piece.item)
		_reserve_loot(source,body,maxi(88,ceili(_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+40))


func _chest(chest: Dictionary, _near: bool) -> void:
	var p: Vector2 = chest.pos.round()
	var body := _loot_body(chest)
	var size := body.size.x
	var phase: float = _time*3.8+chest.id
	var image := LARGE if chest.tier>=2 else SMALL
	var region := Rect2(0,0,16,image.get_height())
	var tint: Color = LOOT_COLORS[chest.tier]
	draw_circle(body.get_center(),size*0.8,Color(tint,0.12))
	_ring(p,size*0.61,tint)
	if chest.id==_highlight: _ring(p,size*0.72,Color.WHITE)
	var floating := body
	floating.position.y -= roundf(sin(phase)*2)
	draw_texture_rect_region(image,floating.grow(3),region,Color(DARK,0.85))
	draw_texture_rect_region(image,floating,region)
	for i in 6:
		var t := fposmod(phase*0.23+i/6.0,1.0)
		_gem(p+Vector2(sin(phase+i*3.6)*size*0.58,-t*size*1.5),3,Color(tint,sin(PI*t)))
	_reserve_loot(chest,body,119)


func _reserve_loot(source: Dictionary, body: Rect2, width: int) -> void:
	var z := maxf(1.0, scale.x)
	var w := width / z
	var h := 24.0 / z
	_occupied.append(body)
	if not _view.has_point(body.get_center()) or _map.has_point(body.get_center()): return
	var home := Rect2(source.pos.x - w * 0.5, body.position.y - h - 4.0 / z, w, h)
	loot_labels[source.id] = _place_label(home)


func _loot_names() -> void:
	# Reserve before health bars, paint after sprites. The same rectangles
	# serve the click path even when several drops share a single position.
	var labels := []
	for id in loot_labels:
		var source: Dictionary = b.loot.find(b,id)
		var box: Rect2 = loot_labels[id]
		var title: String = b.Items.title(source.piece.item) if source.has("piece") else "Lv.%d %s" % [source.level,"首领箱" if source.boss else "宝箱"]
		var tint: Color = LOOT_COLORS[source.tier]
		labels.append([id,box,title,tint])
		var point: Vector2 = source.pos-Vector2(0,25)
		if box.get_center().distance_to(point)>70:
			draw_line(point,box.get_center(),Color(DARK,0.8),3.0)
			draw_line(point,box.get_center(),Color(tint,0.8))
	for label in labels:
		var box: Rect2 = label[1]
		var ready: bool = label[0]==_highlight
		var tint: Color = GOLD if ready else label[3]
		var edge := GOLD if ready else (AQUA if label[0]==_pointed else Color(tint,0.6))
		draw_rect(box,Color(DARK,0.97))
		draw_rect(box,edge,false,1.5)
		_text(box.get_center(),("F  " if ready else "")+label[2],tint,14)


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
	rogue_vfx.advance(b.clock)
	if b.item_effects.summons.is_empty(): return
	for unit: Dictionary in b.item_effects.summons:
		if unit.id!=b.hero.id: _units.append(unit)
	_units.sort_custom(func(a,c): return a.pos.y<c.pos.y)


func _orders() -> void:
	super()
	var z := maxf(1.0, scale.x)
	if not b.chests.is_empty() or not b.loot.ground.is_empty():
		_occupied.append(Rect2((Vector2(0,70)-position)/z,Vector2(1280,45)/z))
		for u in _units:
			if u.id<=0: _occupied.append(Rect2(_ground_pos(u)-Vector2(37,83)/z,Vector2(74,87)/z))
	var preview: bool = not b.hero.get("temporary",false) and b.hero.hp>0 and b.hero.id<=0 \
		and b.loadout.slots.any(func(id): return id in Book.RAZES) and aim_slot<0 and get_parent().panel.is_empty()
	art.ground(self,preview,get_parent().bindings.names(0,4) if preview else [])
	if b.rogue:
		RogueArt.ground(self)
		rogue_vfx.draw_ground(self)
	_draw_pause_order_previews()
	for a in b.actors: art.souls(self,a.magic.flights)


func _warning_cast(u: Dictionary) -> bool:
	return super(u) or (u.id>0 and u.cast!="" and (u.has("hero_id") or u.has("neutral") or u.has("camp_code")))


func _warning(u: Dictionary, box: Rect2, direction := Vector2.ZERO) -> void:
	if u.cast in THREATS: super(u,box,direction)
	else: art.cast_bar(self,u,box)


func _skill(e: Dictionary) -> void:
	if e.action in [Book.HAIL,Book.METEOR]: super(e)


func _hunt_bolt(bolt: Dictionary) -> void:
	if bolt.has("style"): art.bolt(self,bolt)
	else: super(bolt)


func _character(s: Dictionary) -> void:
	if b.rogue and RogueArt.character(self,s): return
	var z := maxf(1.0, scale.x)
	if not s.get("temporary",false):
		var marked: bool = s.id>0 and (s.id==b.hero.target_id or s.id==hover_id)
		if z > 1.01:
			var p: Vector2 = _ground_pos(s)
			var ratio := (46.0 if s.kind == "boss" else 42.0) / (64.0 * z)
			var local := s.duplicate()
			local.pos = Vector2.ZERO
			draw_set_transform(p, 0.0, Vector2.ONE * ratio)
			if not art.character(self, local, Vector2.ZERO, marked):
				super(local)
			draw_set_transform(Vector2.ZERO)
			return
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
	var size := (42.0 if s.kind=="illusion" else 36.0) / z if z > 1.01 else (54.0 if s.kind=="illusion" else 46.0)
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
	if b!=null:
		_pointed = get_parent()._pointed_loot().get("id",-1)
		_highlight = b.loot.nearest(b,_pointed).get("id",-1)
	loot_labels.clear()
	super()
	if b == null: return
	if b.rogue:
		RogueArt.links(self)
		rogue_vfx.draw_over(self)
	if not _stuns.is_empty():
		for u in _units:
			if _stuns.has(u.id): _stun_ring(u)
	_loot_names()
	for mark in marks:
		var target: Dictionary = b.enemy(mark.target)
		var locked: bool = not target.is_empty() and b.visible_at(target.pos)
		var at: Vector2 = target.pos-Vector2(0,24) if locked else mark.point
		if not _view.has_point(at): continue
		var life: float = mark.left/PING_TIME
		_reticle(at,(27 if locked else 3)+18*life*life,Color(mark.tint,minf(life*3,1)))
	var game = get_parent()
	if game.held.get("active",false):
		var dest: Dictionary = game.placement()
		if dest.has("point"):
			var tint := AQUA if dest.error.is_empty() else HOSTILE
			if dest.target<0:
				_ring(dest.point,20,tint)
				_reticle(dest.point,13,tint)
			elif _view.has_point(dest.point):
				_reticle(dest.point-Vector2(0,26),36,tint)
		return
	if game.attack_aim and _view.has_point(aim_point) and game.hud.action_at(game.cursor).is_empty():
		_reticle(aim_point,7,HOSTILE)


func _base(u: Dictionary) -> void:
	var z := maxf(1.0, scale.x)
	if z > 1.01:
		var p: Vector2 = _ground_pos(u)
		var inv_z := 1.0 / z
		if u.get("temporary", false):
			var selected: bool = u.party_index in get_parent().selected
			var color := SELECTED if u.id == b.hero.id else FRIEND
			_ring(p, (18.0 if selected else 14.0) * inv_z, color if selected else Color(AQUA, 0.46), 0.45)
			return
		var radius := (26.0 if u.kind == "boss" else (21.0 if u.id <= 0 else 17.0)) * inv_z
		draw_set_transform(p, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, radius, Color("07162488"))
		if u.id > 0:
			var marked: bool = u.id == b.hero.target_id or u.id == hover_id
			var color := Color.WHITE if u.id == hover_id else HOSTILE
			if marked or u.get("captain", false):
				draw_circle(Vector2.ZERO, radius + 3.0 * inv_z, color, false, 1.8 * inv_z)
		else:
			var selected: bool = u.party_index in get_parent().selected
			var lead: bool = u.id == b.hero.id
			var tint := SELECTED if lead else (FRIEND if selected else Color(FRIEND, 0.45))
			draw_circle(Vector2.ZERO, radius + (2.0 * inv_z if lead else 0.0), tint, false, (2.2 if selected else 1.3) * inv_z)
			if u.immune > 0:
				draw_circle(Vector2.ZERO, radius + 5.0 * inv_z, GOLD, false, 1.8 * inv_z)
		draw_set_transform(Vector2.ZERO)
		if u.id <= 0 and u.party_index in get_parent().selected:
			var d := Vector2(u.dir.x, u.dir.y * 0.47)
			var tip: Vector2 = p + d * (24.0 * inv_z)
			var tint := SELECTED if u.id == b.hero.id else FRIEND
			_gem(tip, 4.0 * inv_z, DARK)
			_gem(tip, 2.5 * inv_z, tint)
		return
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
	if b.rogue and rogue_vfx.on_cue(b, kind, pos, to, value): return
	if kind=="chain" and b.rogue: kind = "lightning"
	if art.cue(b,kind,pos,to,value): return
	var h: Dictionary = b.cue_actor
	if not h.is_empty() and kind.begins_with("cast_"): _cast_releases[h.id] = b.clock
	if kind == "starshot" and not h.is_empty():
		var id: int = b.actors[h.party_index].skill_id(b.SPELL_KEYS.find(h.cast))
		if id == Book.FROST: kind = "frost"
		if id == Book.VORTEX: kind = "vortex"
	super(kind,pos,to,value)


func _draw_pause_order_previews() -> void:
	var game = get_parent()
	if b == null or game == null: return
	var z := maxf(1.0, scale.x)
	var inv_z := 1.0 / z
	var orders = b.command_queue
	for h: Dictionary in b.command_units():
		if h.hp <= 0: continue
		var idx: int = h.party_index
		if orders != null and orders.has_method("queued_potion"):
			var pot: String = orders.queued_potion(idx)
			if not pot.is_empty():
				var p_col := Color("6bff9c") if pot == "potion" else Color("7bc8ff")
				var tag := "+血药待饮" if pot == "potion" else "+蓝药待饮"
				var bp: Vector2 = h.pos + Vector2(0, -64.0 * inv_z)
				if _view.has_point(bp):
					var box := Rect2(bp - Vector2(36, 10) * inv_z, Vector2(72, 20) * inv_z)
					draw_rect(box, Color(DARK, 0.92))
					draw_rect(box, p_col, false, 1.4 * inv_z)
					_text(bp, tag, p_col, 12)
		var plans: Array = game.plans_for(idx)
		if plans.is_empty(): continue
		var from_p: Vector2 = h.pos
		var step_no := 0
		for order: Dictionary in plans:
			step_no += 1
			var act: String = order.action
			var dest: Vector2 = order.point
			if order.target > 0:
				var foe: Dictionary = b.enemy(order.target)
				if not foe.is_empty(): dest = foe.pos
			elif order.target <= 0 and act.begins_with("skill_") and not h.get("temporary", false):
				var slot := int(act.get_slice("_", 1))
				if slot >= 0 and slot < 4 and h.build.slots[slot] >= 0:
					var row: Dictionary = h.build.skill_rows[h.build.slots[slot]]
					if row.target in ["ally", "unit"] and b.members.has(order.target):
						dest = b.members[order.target].pos
			var radius := 0.0
			var reach := 0.0
			var label := ""
			var tint := SELECTED
			if act == "cast" or act.begins_with("skill_"):
				var slot := 0 if act == "cast" else int(act.get_slice("_", 1))
				if not h.get("temporary", false) and slot >= 0 and slot < 4 and h.build.slots[slot] >= 0:
					var a = b.actors[idx]
					var sid: int = h.build.slots[slot]
					var row: Dictionary = h.build.skill_rows[sid]
					radius = a.radius(slot)
					reach = a.reach(slot)
					label = row.name
					if row.target == "self": dest = from_p
					elif sid == RBook.BLINK:
						dest = from_p.move_toward(dest, reach)
						tint = Color("ce9cff")
			elif act.begins_with("item_"):
				var slot := int(act.get_slice("_", 1))
				if not h.get("temporary", false) and slot >= 0 and slot < 6 and h.build.gear[slot] >= 0:
					var item_id: int = h.build.gear[slot]
					label = b.Items.title(item_id)
					reach = b.Items.Effects.reach(item_id)
					tint = AQUA
					if b.Items.target(item_id) == "self":
						dest = from_p
						if item_id in [78, 83, 107, 158, 171, 179]: radius = 260.0
			elif act in ["pickup", "collect"]:
				label = "拾取/开箱"
				tint = GOLD
			elif act.begins_with("give_") or act.begins_with("drop_"):
				label = "交接物品" if act.begins_with("give_") else "放下物品"
				tint = GOLD
			else:
				if act in ["move", "attack_move", "attack"]: from_p = dest
				continue
			if radius > 0.0 and _view.grow(radius).has_point(dest):
				draw_circle(dest, radius, Color(tint, 0.13))
				draw_circle(dest, radius, Color(tint, 0.85), false, 1.8 * inv_z)
			var need_walk := reach > 0.0 and from_p.distance_to(dest) > reach + 2.0
			if need_walk:
				var stop_p := dest.move_toward(from_p, reach)
				draw_dashed_line(from_p, stop_p, Color(GOLD, 0.85), 1.8 * inv_z, 5.0 * inv_z)
				_ring(stop_p, 8.0 * inv_z, GOLD)
			var prefix := "F%d·#%d " % [idx + 1, step_no]
			var note := label
			if need_walk: note += " (需走近)"
			if h.stun > 0.0 and step_no == 1: note += " [解控后执行]"
			if _view.has_point(dest) and not label.is_empty():
				var tag_p := dest + Vector2(0, (-30 - (step_no - 1) * 18) * inv_z)
				var w := (_font.get_string_size(prefix + note, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14.0) * inv_z
				var box := Rect2(tag_p - Vector2(w * 0.5, 10.0 * inv_z), Vector2(w, 20.0 * inv_z))
				draw_rect(box, Color(DARK, 0.92))
				draw_rect(box, tint, false, 1.3 * inv_z)
				_text(tag_p, prefix + note, tint, 12)
			if act == "skill_1" and not h.get("temporary", false) and h.build.slots[1] == RBook.BLINK:
				from_p = dest


func _draw_aim() -> void:
	if b.rogue: RogueArt.aim(self)
	else: _draw_hunt_aim()


func _landmarks() -> void:
	if not _view.grow(175).has_point(b.spawn_point): return
	# Keep the formation centre clear. The pit sits inside the actual
	# rest radius, on the side opposite the ranged starting positions.
	JourneyArt.fire_ring(self,b.spawn_point)
	var z := maxf(1.0, scale.x)
	if z > 1.01:
		var pit_pos: Vector2 = b.spawn_point + Vector2(83, 72)
		draw_set_transform(pit_pos, 0.0, Vector2.ONE / z)
		JourneyArt.fire_pit(self, Vector2.ZERO)
		draw_set_transform(Vector2.ZERO)
	else:
		JourneyArt.fire_pit(self,b.spawn_point+Vector2(83,72))


func _waypoint(p: Vector2, text: String, tint: Color) -> void:
	var z := maxf(1.0, scale.x)
	if z <= 1.01:
		super(p, text, tint)
		return
	var inv_z := 1.0 / z
	if not _view.grow(-18.0 * inv_z).has_point(p): return
	var w := (_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 28.0) * inv_z
	var h := 24.0 * inv_z
	var box := Rect2(p - Vector2(w * 0.5, h * 0.5), Vector2(w, h))
	if not _view.encloses(box): return
	for occ in _occupied:
		if occ.intersects(box): return
	draw_rect(box, Color(DARK, 0.88))
	draw_rect(box, Color(tint, 0.6), false, 1.2 * inv_z)
	_text(p, text, tint, 14)


func _event_labels() -> void:
	_reserve_overlays()
	if _view.has_point(b.spawn_point) and not b.in_combat and get_parent().panel.is_empty():
		_waypoint(b.spawn_point+Vector2(81,109),"篝火  J",GOLD)
	# An opening objective and drops persist through hero/camera changes.
	if b.rogue and b.loadout.level<6:
		for trail in b.squads:
			if not trail.has("trail_index") or trail.members.is_empty(): continue
			if not trail.active and b.visible_at(trail.home):
				var i: int = trail.trail_index
				_waypoint(trail.home+Vector2(0,86),"第 %d 营  ·  %d 经验" % [i,b.Camps.REWARDS[i-1]],GOLD)
			break
	elif b.cleared_squads == 0 and not b.squads.is_empty():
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


static func _cycloned(u: Dictionary) -> bool:
	# Eul's reuses stun for the lockout. Enemy item effects store their
	# duration in afflictions, not in the encounter-specific countdown.
	return u.get("item_cyclone",false) or u.get("cyclone_left",0.0)>0 or u.get("afflictions",{}).has("cyclone")


func _reserve_overlays() -> void:
	var z := maxf(1.0, scale.x)
	var inv_z := 1.0 / z
	var avoid: Array[Rect2] = [_map]
	var faces: Array[Rect2] = []
	for overlay: Rect2 in get_parent().hud.battle_overlays():
		var panel := Rect2((overlay.position-position)/z,overlay.size/z).grow(3.0*inv_z)
		_occupied.append(panel)
		avoid.append(panel)
	# _units is already filtered for fog. Reserve space close to every head
	# before placing names, cast warnings, loot labels and health bars.
	_stuns.clear()
	var homes: Dictionary[int,Vector2] = {}
	for u in _units:
		if u.stun<=0 or u.hp<=0 or _cycloned(u): continue
		var feet := _ground_pos(u)
		var center := feet-Vector2(0,23.0*inv_z)
		if not _view.has_point(center) or _map.has_point(center): continue
		homes[u.id] = feet-Vector2(0,(94.0 if u.kind=="boss" else 64.0)*inv_z)
	if homes.is_empty(): return
	for actor in _units:
		var top := (80.0 if actor.kind=="boss" else 52.0)*inv_z
		faces.append(Rect2(_ground_pos(actor)-Vector2(18.0*inv_z,top),Vector2(36.0,24.0)*inv_z))
	for id in homes:
		var crowded := false
		for other in homes:
			if other!=id and homes[id].distance_squared_to(homes[other])<40*40:
				crowded = true
				break
		var box := _stun_box(homes[id],avoid,faces,crowded)
		_stuns[id] = box
		avoid.append(box)


func _orbit_positions(size: Vector2, columns: Array, rows: Array) -> void:
	var offsets: Array[Vector2] = []
	for dx in columns:
		for dy in rows:
			var offset := Vector2(dx,dy)
			if offset.length_squared()<40*40: offsets.append(offset)
	offsets.sort_custom(func(a,c): return a.length_squared()<c.length_squared())
	for offset in offsets: _orbits.append(Rect2(offset-size*0.5,size))


func _stun_box(home: Vector2, avoid: Array[Rect2], faces: Array[Rect2], crowded: bool) -> Rect2:
	# Keep stars close even in melee. Try a full orbit, then a smaller
	# one, always testing the nearest positions first.
	if _orbits.is_empty():
		_orbit_positions(Vector2(52,28),[0,-12,12],[0,-10,-20])
		_orbit_positions(Vector2(34,20),range(-36,37,6),[0,4,-6,-12,-18,-24,-30,-36])
	var safe := _view.grow(-5)
	var best := Rect2()
	var overlap := INF
	for orbit in _orbits:
		var compact := orbit.size.x<52
		if crowded and not compact: continue
		var box := Rect2(home+orbit.position,orbit.size)
		if not safe.encloses(box): continue
		if avoid.any(func(block): return block.intersects(box)): continue
		var inner := box.grow(-5) if compact else box
		var covered := 0.0
		for face in faces:
			if face.intersects(inner): covered += face.intersection(inner).get_area()
		if covered==0:
			best = box
			break
		# In a pile-up allow a compact orbit to graze the least possible
		# face area, never a HUD button or another stun.
		if compact and covered<overlap:
			overlap = covered
			best = box
	if not best.has_area(): return _place_label(Rect2(home-Vector2(17,10),Vector2(34,20)))
	_occupied.append(best)
	return best


func _stun_ring(u: Dictionary) -> void:
	var box := _stuns[u.id]
	var anchor := _ground_pos(u).round()-Vector2(0,80 if u.kind=="boss" else 55)
	var center := box.get_center()
	var compact := box.size.x<52
	var radius := 11.0 if compact else 17.0
	var half := Vector2.ONE*(5 if compact else 7)
	if absf(center.x-anchor.x)>8 or absf(center.y-anchor.y)>22:
		var start := center+center.direction_to(anchor)*5
		draw_line(start,anchor,DARK,3)
		draw_line(start,anchor,GOLD,1)
		_gem(anchor,3,DARK)
		_gem(anchor,2,GOLD)
	_ring(center,radius,Color("ffbd34"))
	for i in 3:
		var offset := Vector2.from_angle(b.clock*4.5+i*TAU/3.0)*Vector2(radius,radius*0.4)
		draw_texture_rect(_star,Rect2(center+offset.round()-half,half*2),false)


func _bar(u: Dictionary) -> void:
	var z := maxf(1.0, scale.x)
	if z > 1.01:
		var inv_z := 1.0 / z
		var p: Vector2 = _ground_pos(u)
		var ally: bool = u.id <= 0
		var temp: bool = u.get("temporary", false)
		var lead: bool = u.id == b.hero.id
		var marked: bool = u.id == b.hero.target_id or u.id == hover_id
		var tint := (SELECTED if lead else FRIEND) if ally else HOSTILE
		var w := (46.0 if temp else (58.0 if ally else (64.0 if marked or u.get("captain", false) else 44.0))) * inv_z
		var h_bar := 5.0 * inv_z
		var lift := (62.0 if u.kind == "boss" else (54.0 if ally else 50.0)) * inv_z
		var bx := p.x - w * 0.5
		var by := p.y - lift
		var hp := clampf(u.hp / maxf(1.0, float(u.max_hp)), 0.0, 1.0)
		var late: float = _poses.get(u.id, {}).get("hp", hp)
		if ally and not temp:
			var badge_sz := 16.0 * inv_z
			draw_rect(Rect2(bx - badge_sz - 2.0 * inv_z, by - 3.0 * inv_z, badge_sz, badge_sz), DARK)
			draw_rect(Rect2(bx - badge_sz - 1.0 * inv_z, by - 2.0 * inv_z, badge_sz - 2.0 * inv_z, badge_sz - 2.0 * inv_z), tint, false, 1.4 * inv_z)
			_text(Vector2(bx - badge_sz * 0.5 - 2.0 * inv_z, by + badge_sz * 0.5 - 3.0 * inv_z), str(u.party_index + 1), tint, 12)
			draw_rect(Rect2(bx - 1.5 * inv_z, by - 1.5 * inv_z, w + 3.0 * inv_z, 11.0 * inv_z), DARK)
			var mp := clampf(u.mp / maxf(1.0, u.max_mp), 0.0, 1.0)
			draw_rect(Rect2(bx, by + 6.0 * inv_z, w, 2.5 * inv_z), Color("28395f"))
			draw_rect(Rect2(bx, by + 6.0 * inv_z, w * mp, 2.5 * inv_z), Color("6ebafa"))
			if u.windup >= 0.0 or (u.cast != "" and u.cast_time > 0.0):
				var ch: float = u.windup if u.cast == "" else 1.0 - u.cast_left / u.cast_time
				draw_rect(Rect2(bx, by + 9.5 * inv_z, w * clampf(ch, 0.0, 1.0), 2.5 * inv_z), SELECTED)
		else:
			draw_rect(Rect2(bx - 1.5 * inv_z, by - 1.5 * inv_z, w + 3.0 * inv_z, h_bar + 3.0 * inv_z), DARK)
		draw_rect(Rect2(bx, by, w, h_bar), Color("53262e"))
		draw_rect(Rect2(bx, by, w * late, h_bar), Color("ffe09e"))
		draw_rect(Rect2(bx, by, w * hp, h_bar), tint)
		if temp:
			draw_rect(Rect2(bx, by + h_bar + 1.0 * inv_z, w * clampf((u.until - b.clock) / maxf(0.01, u.duration), 0.0, 1.0), 1.5 * inv_z), Color.WHITE)
		if not ally:
			if _warning_cast(u):
				var cbox := Rect2(p.x - 56.0 * inv_z, by - 22.0 * inv_z, 112.0 * inv_z, 19.0 * inv_z)
				_warning(u, cbox)
			elif marked or u.get("captain", false):
				_text(Vector2(p.x, by - 10.0 * inv_z), u.name, Color("fff2d6"), 12)
			var st := ""
			if _cycloned(u): st = "吹起"
			elif u.stun > 0:
				if _stuns.size() == 1 or u.id == hover_id or u.id == b.hero.target_id: st = "眩晕"
			elif u.get("taunt_until", 0.0) > b.clock: st = "嘲讽"
			elif u.get("item_silence", 0.0) > 0 or u.get("sealed_until", 0.0) > b.clock: st = "沉默"
			elif u.get("magic_immune", false): st = "魔免"
			if not st.is_empty():
				_text(Vector2(p.x, by - 24.0 * inv_z), st, AQUA, 12)
		return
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
	if _cycloned(u): text = "吹起"
	elif u.stun>0:
		if _stuns.size()==1 or u.id==hover_id or u.id==b.hero.target_id: text = "眩晕"
	elif u.get("taunt_until",0.0)>b.clock: text = "嘲讽"
	elif u.get("item_silence",0.0)>0 or u.get("sealed_until",0.0)>b.clock: text = "沉默"
	elif u.get("magic_immune",false): text = "魔免"
	if text.is_empty(): return
	var box := _place_label(Rect2(u.pos-Vector2(27,99),Vector2(54,21)))
	draw_rect(box,Color(DARK,0.9))
	_text(box.get_center(),text,AQUA,14)
