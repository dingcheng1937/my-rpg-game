extends "res://scenes/auto_battle/board.gd"
## Same logical lanes and hit testing as the sandbox. Only friendly slots are editable.
const Data = preload("res://scenes/team_battle/roster.gd")

func slot_at(point: Vector2) -> Vector2i:
	var pos := super.slot_at(point)
	return pos if pos.x in [0,1] else game.NONE

func pointed() -> Dictionary:
	if game.phase != "edit" or game.help_open: return {}
	var pos := super.slot_at(game.cursor)
	if pos == game.NONE: return {}
	return game.battle.at_cell(pos.x,pos.y)

func _empty_cells(c: int) -> void:
	if c > 1 or game.chosen.is_empty(): return
	super._empty_cells(c)

func _draw() -> void:
	if game.phase in ["choose","camp"]: return
	super._draw()
	if game.phase not in ["edit","fight"] or game.help_open: return
	if game.phase == "edit":
		var hovered := pointed()
		if not hovered.is_empty(): _mark(hovered,GOLD)
		var victim: Dictionary = game.most_urgent()
		if not hovered.is_empty() and hovered.team == 0: victim = hovered
		if game.chosen.is_empty():
			if not hovered.is_empty() and hovered.team == 1:
				var ev: Dictionary = game.battle.next_action(hovered)
				if not ev.is_empty() and not ev.targets.is_empty() and ev.type != "治疗":
					_route({"actor":ev.actor,"path":ev.targets,"lethal":not ev.kills.is_empty()})
			elif not victim.is_empty():
				var warning: Dictionary = game.battle.danger(victim)
				if warning.is_empty(): warning = game.battle.next_threat(victim)
				if not warning.is_empty(): _route(warning)
	for u in game.battle.units:
		if u.hp <= 0 or not _visible(u.row) or u.team != 0 or game.drag_id >= 0: continue
		var hit: Dictionary = game.battle.danger(u)
		if not hit.is_empty(): _risk(u,hit)

func _route(hit: Dictionary) -> void:
	var attacker: Dictionary = game.battle.units[hit.actor]
	if not _visible(attacker.row): return
	var zoom: float = ZOOM[_count()]
	var a := _position(attacker)-Vector2(0,zoom*7)
	var col := DANGER if hit.lethal else GOLD
	for id in hit.path:
		var u: Dictionary = game.battle.units[id]
		if not _visible(u.row): break
		var b := _position(u)-Vector2(0,zoom*7)
		var v := a.direction_to(b)
		var t := b - v*(zoom*9+9)
		var s := a + v*(zoom*9+9)
		if (b-a).length() > 2*(zoom*9+10):
			draw_dashed_line(s,t,INK,5,9,true,true)
			draw_dashed_line(s,t,col,2,9,true,true)
			for sign_ in [-1,1]:
				draw_line(t,t-v.rotated(sign_*0.57)*10,col,3,true)
		a = b

func _collect_effects() -> void:
	super._collect_effects()
	# The inherited floating text uses integer formatting. Round its local copy only.
	for hit in _hits.values():
		if hit.damage > 0: hit.damage = maxi(1,roundi(hit.damage))
		if hit.heal > 0: hit.heal = maxi(1,roundi(hit.heal))

func _risk(u: Dictionary, hit: Dictionary) -> void:
	var n := _count()
	var p := _position(u) + Vector2(0,-ZOOM[n]*7)
	# Keep the warning outside the character silhouette even at five rows.
	var at := p - Vector2(87 if n<=2 else 71,0)
	var remain: float = (hit.time_us-game.battle.now_us)/1000000.0
	frame(Rect2(at-Vector2(26,17),Vector2(52,34)),Color("451f20"),Color("b54c3e"),5)
	text("致命",at-Vector2(0,7),12,DANGER,true,true)
	text("%.2fs" % remain,at+Vector2(0,7),12,PAPER,true,true)

func _label(p: Vector2,u: Dictionary,zoom: float,tint: Color) -> void:
	var n := _count()
	var w: int = [0,124,124,108,94][n]
	var pos := p + Vector2(0,24 if n<=2 else (19 if n==3 else 15))
	var h := 25 if n<=2 else (20 if n==3 else 18)
	var plate := Rect2(pos.x-w*0.5,pos.y-h*0.5,w,h)
	frame(plate,Color("09171ff5"),BRASS if u.hero else tint.darkened(0.42),5)
	text(u.name,pos,17 if n<=2 else (14 if n==3 else 13),GOLD if u.hero else PAPER,true,true)
	if u.hero: _crown(pos-Vector2(w*0.5-10,0))
	var y := roundf(p.y-zoom*16.0-(13 if n<=2 else 8))
	var bar := Rect2(p.x-w*0.5,y,w,7 if n<=2 else 5)
	draw_rect(bar.grow(2),INK)
	draw_rect(bar,Color("4b3139"))
	var hp := Rect2(bar.position,Vector2(maxf(1,roundf(w*float(u.hp)/u.max_hp)),bar.size.y))
	draw_rect(hp,TEAM[u.team] if not game.battle.critical(u) else DANGER)
	draw_rect(Rect2(hp.position,Vector2(hp.size.x,2)),Color("ffffff55"))
	if u.hero:
		draw_rect(Rect2(bar.position+Vector2(-2,bar.size.y+1),Vector2(w+4,5)),INK)
		draw_rect(Rect2(bar.position+Vector2(0,bar.size.y+2),Vector2(roundf(w*float(u.mp)/u.max_mp),3)),Color("67b6ff"))
	if game.phase == "fight":
		var charge := clampf(1.0-(u.next_us-game.battle.now_us)/float(u.interval_us),0,1)
		var ride := Rect2(plate.position+Vector2(5,h-2),Vector2(w-10,2))
		draw_rect(ride,RIM)
		draw_rect(Rect2(ride.position,Vector2(roundf(ride.size.x*charge),2)),GOLD)
		if u.mp >= u.cost and u.ready_us <= game.battle.now_us and (u.hero or game.battle.group_ready[u.team] <= game.battle.now_us):
			var mark := plate.position + Vector2(-6,h*0.5)
			gem(mark,6,INK)
			gem(mark,4,GOLD)
		if n <= 2 or game.battle.critical(u):
			var v := str(maxi(1,roundi(u.hp)))
			var at := Vector2(p.x,y-11)
			if n>2: at = Vector2(bar.end.x+19 if u.team==0 else bar.position.x-19,y+2)
			text(v,at,13,DANGER if game.battle.critical(u) else PAPER,true,true,true)

func _crown(p: Vector2) -> void:
	var points := PackedVector2Array()
	for d in [Vector2(-6,-4),Vector2(-2,-1),Vector2(0,-6),Vector2(2,-1),Vector2(6,-4),Vector2(4,3),Vector2(-4,3)]:
		points.append(p+d)
	draw_colored_polygon(points,GOLD)
	draw_line(p+Vector2(-4,5),p+Vector2(4,5),BRASS,1)
