extends "res://scenes/rpg/tactics/tactics_field.gd"
## The cursor always describes the currently selected caster, but particles
## are keyed to the actual source of a released spell.
const PING_TIME := 0.35
var marks: Array[Dictionary] = []


func bind(battle) -> void:
	marks.clear()
	super(battle)


func confirm(unit: Dictionary, action: String, point: Vector2, target: int) -> void:
	var tint := FRIEND
	if action in ["stop","stance","guard","potion","mana"]: point = unit.pos
	elif action in ["attack","attack_move"]: tint = HOSTILE
	elif action != "move": tint = AQUA
	if marks.size() >= 18: marks.pop_front()
	marks.append({"point":point,"tint":tint,"target":target,"left":PING_TIME})
	queue_redraw()


func tick_feedback(dt: float) -> void:
	for mark in marks: mark.left -= dt
	while not marks.is_empty() and marks.front().left <= 0: marks.pop_front()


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
	super(u)
	if u.id>0 or u.party_index not in get_parent().selected: return
	# The facing pip stays attached to the feet throughout a turn.
	var d := Vector2(u.dir.x,u.dir.y*0.47)
	var tip: Vector2 = _ground_pos(u)+d*39
	var tint := SELECTED if u.id==b.hero.id else FRIEND
	_gem(tip,5,DARK)
	_gem(tip,3,tint)


func _on_cue(kind: String, pos: Vector2, to: Vector2, value: float) -> void:
	var h: Dictionary = b.cue_actor
	if not h.is_empty() and kind.begins_with("cast_"): _cast_releases[h.id] = b.clock
	if kind == "starshot" and not h.is_empty():
		var id: int = b.actors[h.party_index].skill_id(b.SPELL_KEYS.find(h.cast))
		if id == Book.FROST: kind = "frost"
		if id == Book.VORTEX: kind = "vortex"
	super(kind,pos,to,value)


func _draw_aim() -> void:
	_draw_hunt_aim()


func _event_labels() -> void:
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
		var text := "追兵  Lv.%d" % g.level if g.captain_id >= 0 else "残兵"
		var box := _place_label(Rect2(p-Vector2(51,13),Vector2(102,26)))
		draw_rect(box,Color(DARK,0.92))
		_text(box.get_center(),text,HOSTILE,15)
		var tip := p+d*34
		draw_colored_polygon(PackedVector2Array([tip+d*10,tip-d*6+d.orthogonal()*8,tip-d*6-d.orthogonal()*8]),HOSTILE)


func _bar(u: Dictionary) -> void:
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
