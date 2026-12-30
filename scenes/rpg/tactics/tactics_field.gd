extends "res://scenes/rpg/party_field.gd"
## Selection and pending paths are drawn in world space, so moving the camera
## while paused never shifts an order's target.

const JourneyArt = preload("res://scenes/rpg/tactics/journey_art.gd")

func _landmarks() -> void:
	if b.mode != "journey":
		super()
		return
	JourneyArt.draw(self)

func _event_labels() -> void:
	if b.mode != "journey":
		super()
		return
	_occupied.append(Rect2(Vector2(943,70)-position,Vector2(324,106)))
	_occupied.append(Rect2(Vector2(332,552)-position,Vector2(616,44)))
	_occupied.append(Rect2(b.fire_pos-Vector2(47,64),Vector2(94,88)))
	_waypoint(b.fire_pos + Vector2(-45,64), "篝火", GOLD)
	if not b.camp.active:
		var text := "林道岗哨" if not b.camp.members.is_empty() else "岗哨已清"
		_waypoint(b.camp_pos + Vector2(-44,103), text, FRIEND if b.camp.members.is_empty() else Color("fff1c6"))
	if not b.elite.is_empty() and not b.elite.active:
		_waypoint(b.elite_pos + Vector2(0,123), "赤旗营地", HOSTILE)
		if not b.visible_at(b.elite_pos) and _view.grow(-128).has_point(b.elite_pos):
			var center: Vector2 = b.elite_pos
			_ring(center,28+2*sin(_time*4),HOSTILE,0.55)
			_gem(center,10,DARK)
			_gem(center,7,HOSTILE)
			_gem(center,3,DARK)
			_landmark_label(center + Vector2.UP*49, "按 A 攻击移动", Color("fff1c6"))

func _waypoint(p: Vector2, text: String, tint: Color) -> void:
	if not _view.grow(-18).has_point(p): return
	var area := Rect2(p-Vector2(51,15),Vector2(102,30))
	if not _view.encloses(area): return
	for box in _occupied:
		if box.intersects(area): return
	_landmark_label(p,text,tint)

func _chest(chest: Dictionary, near: bool) -> void:
	if b.mode != "journey":
		super(chest,near)
		return
	var p: Vector2 = chest.pos.round()
	var ready: bool = b.reward_available()
	var tint := GOLD if ready else Color("adb5bd")
	var body := Rect2(p-Vector2(24,42+roundf(sin(_time*4)*2)),Vector2(48,48))
	_ring(p,29,tint)
	draw_texture_rect_region(SMALL,body.grow(3),Rect2(0,0,16,SMALL.get_height()),DARK)
	draw_texture_rect_region(SMALL,body,Rect2(0,0,16,SMALL.get_height()))
	_occupied.append(body)
	if not _view.has_point(p): return
	var box := _place_label(Rect2(p.x-53,p.y-66,106,23))
	draw_rect(box,Color(DARK,0.9))
	_text(box.get_center(),"E  分配锁子甲" if ready else "脱战后分配",tint,14)

func _base(u: Dictionary) -> void:
	if u.id <= 0 and not u.party_index in get_parent().selected:
		var feet := _ground_pos(u).round()
		draw_set_transform(feet,0,Vector2(1.0,0.45))
		draw_circle(Vector2.ZERO,24,Color("07162499"))
		draw_circle(Vector2.ZERO,24,Color(FRIEND,0.48),false,2)
		draw_set_transform(Vector2.ZERO)
		return
	super(u)
	if b.mode == "journey" and u.id > 0:
		var elite: bool = not b.elite.is_empty() and u.squad_id == b.elite.id
		var at := _ground_pos(u).round()+Vector2.DOWN*18
		for i in (2 if elite else 1):
			_gem(at,7,DARK)
			_gem(at,5,HOSTILE if elite else Color("fff1c6"))
			_gem(at,2,DARK)
			at.y += 10
	if b.mode == "hunt" and u.get("squad_id",-1) == b.objective.id:
		var marker := _ground_pos(u).round() + Vector2.DOWN*20
		_gem(marker,7,DARK)
		_gem(marker,5,HOSTILE)
		_gem(marker,2,Color.WHITE)
	if u.id > 0 or u.id == b.hero.id: return
	if u.party_index in get_parent().selected:
		var p := _ground_pos(u).round()
		_ring(p,32,FRIEND,0.45)
		for side in [-1,1]:
			_gem(p+Vector2(side*32,0),6,DARK)
			_gem(p+Vector2(side*32,0),4,FRIEND)

func _bar(u: Dictionary) -> void:
	if b.mode == "hunt" and u.id == b.objective.captain_id:
		var display := u.duplicate()
		display.name = "首营 · " + u.name
		super(display)
	else:
		super(u)

func _orders() -> void:
	var game = get_parent()
	# Keep labels away from the persistent command strip and the pause banner.
	_occupied.append(Rect2(Vector2(13,74)-position,Vector2(450,39)))
	if game.tactical_pause: _occupied.append(Rect2(Vector2(501,74)-position,Vector2(278,44)))
	if aim_slot >= 0:
		for o: Dictionary in b.obstacles:
			if _view.grow(o.radius).has_point(o.pos) and b.visible_at(o.pos):
				draw_circle(o.pos,o.radius,Color(DARK,0.65),false,3)
				draw_circle(o.pos,o.radius,Color(GOLD,0.85),false,1)
	for h: Dictionary in b.party:
		if h.hp <= 0: continue
		var p: Vector2 = h.pos
		if not b.command_queue.replaces_active(h.party_index):
			if h.order in ["move","attack_move"] or (h.order == "cast" and h.moving):
				var color := HOSTILE if h.order == "attack_move" else (SELECTED if h.id == b.hero.id else FRIEND)
				if p.distance_to(h.goal)>52 and h.party_index in game.selected:
					draw_dashed_line(p.move_toward(h.goal,34),h.goal.move_toward(p,16),Color(color,0.74),2,7)
				p = h.goal
				if _view.has_point(p):
					_ring(p,12+sin(_time*5)*2,color)
					_gem(p,3,Color.WHITE)
			elif h.order == "attack" and h.party_index in game.selected:
				var foe: Dictionary = b.enemy(h.target_id)
				if not foe.is_empty() and b.visible_at(foe.pos) and p.distance_to(foe.pos)>65:
					draw_dashed_line(p.move_toward(foe.pos,32),foe.pos.move_toward(p,31),Color(HOSTILE,0.8),2,8)
		for order: Dictionary in game.plans_for(h.party_index):
			var dest: Vector2 = order.point
			var tint := FRIEND
			match order.action:
				"attack":
					var target: Dictionary = b.enemy(order.target)
					if target.is_empty() or not b.visible_at(target.pos): continue
					dest = target.pos
					tint = HOSTILE
				"attack_move": tint = HOSTILE
				"cast": tint = SELECTED
				"move": pass
				_: continue
			if p.distance_to(dest) > 36:
				var a := p.move_toward(dest,21)
				var z := dest.move_toward(p,12)
				draw_dashed_line(a,z,Color(DARK,0.8),4,8)
				draw_dashed_line(a,z,tint,2,8)
			if _view.has_point(dest):
				_gem(dest,10,DARK)
				_gem(dest,8,tint)
				_gem(dest,5,DARK)
				_gem(dest,2,Color.WHITE)
			if order.action != "cast": p = dest

func _draw() -> void:
	super()
	var box: Rect2 = get_parent().selection_box()
	if not box.has_area(): return
	box.position -= position
	draw_rect(box,Color(FRIEND,0.13))
	draw_rect(box,Color(DARK,0.8),false,3)
	draw_rect(box,FRIEND,false,1)
