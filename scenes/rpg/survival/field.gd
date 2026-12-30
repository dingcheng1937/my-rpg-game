extends "res://scenes/rpg/tactics/tactics_field.gd"
## The cursor always describes the currently selected caster, but particles
## are keyed to the actual source of a released spell.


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
