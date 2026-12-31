extends "res://scenes/hero_lab/paint.gd"

const Arena := preload("res://scenes/frontline/arena.gd")
const Art := preload("res://scenes/frontline/opening_art.gd")
const Book := preload("res://scenes/hero_lab/book.gd")
const Companions := preload("res://scenes/hero_lab/companions.gd")
const Costumes := preload("res://scenes/hero_lab/costumes.gd")
const PIXELS := {"Nfir":"wind_hunter", "H004":"ninja_mage", "H000":"khan"}
const CLASSIC := {"Nfir":"影魔", "H004":"火女", "H000":"半人马酋长"}
var opening := true
var arena := Arena.new()
var game
var reference
var focus := Vector2.ZERO
var zoom := 0.54
var locked := {}
var aim := Vector2.INF:
	get:
		return locked.pos if not locked.is_empty() and game.alive(locked) and locked in game.units else aim
	set(value):
		locked = {}
		aim = value
var hovered := -1
var positions := PackedVector2Array()


func _ready() -> void:
	setup_font()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	arena.position = Vector2((size.x - 1280) / 2, size.y * 0.595 - 404)
	arena.show_behind_parent = true
	arena.modulate = Color("c3cec8")
	add_child(arena)


func screen(p: Vector2) -> Vector2:
	return ((p - focus) * zoom * Vector2(1, 0.68) + size * Vector2(0.5, 0.60)).round()


func world(p: Vector2) -> Vector2:
	return (p - size * Vector2(0.5, 0.60)) / zoom / Vector2(1, 0.68) + focus


func mark(local: Vector2) -> String:
	aim = world(local)
	var closest := INF
	for u in game.units:
		if not game.alive(u): continue
		var size_px := _size_for(u)
		var at := _place(u)
		var rect := Rect2(at-Vector2(size_px*0.5,size_px-7),Vector2(size_px,size_px+7))
		if not rect.has_point(local): continue
		var d := rect.get_center().distance_to(local)
		if d<closest:
			locked = u
			closest = d
	if locked==game.dummy: aim = Vector2.INF
	if locked.is_empty(): return "瞄准靶子" if not aim.is_finite() else "已选落点 · Esc 恢复瞄准靶子"
	return "已选中 " + locked.name + " · Esc 恢复默认"


static func figure(id: String, pose := "") -> Texture2D:
	if PIXELS.has(id):
		if id=="H000" and pose in ["cast","out"]: pose = ""
		return Art.sprite(PIXELS[id],pose)
	return Costumes.sprite(id,pose)


func _size_for(u:Dictionary) -> int:
	if u==game.hero or u==game.dummy: return 88
	if u.player or u.kind in ["地卜师","幻象"]: return 56
	return Companions.size_for(u.name)


func _place(u:Dictionary) -> Vector2:
	var at := screen(u.pos)
	if u==game.hero or u==game.dummy or game.units.size()<=2: return at
	var i: int = game.units.find(u)
	return positions[i] if i>=0 and i<positions.size() else at


func _badge(u:Dictionary) -> Rect2:
	var at := screen(u.pos)
	var side := -1 if u==game.hero else 1
	if game.hero.pos.x>game.dummy.pos.x: side *= -1
	var anchor := size.x/2 + side*maxf(100,absf(at.x-size.x/2))
	return Rect2(clampf(anchor-86,4,size.x-176),maxf(6,at.y-151),172,71)


func _status_area(u:Dictionary) -> Rect2:
	var x := _badge(u).position.x
	if game.pack and u==game.hero: x += 28
	return Rect2(x-8,screen(u.pos).y+22,188,22)


func _arrange() -> void:
	positions.clear()
	var busy: Array[Rect2] = []
	for u in [game.hero,game.dummy]:
		if game.alive(u):
			busy.append(_badge(u))
			if not u.buffs.is_empty(): busy.append(_status_area(u))
		busy.append(Rect2(screen(u.pos)-Vector2(36,78),Vector2(72,88)))
	# Reserve screen space for distance and life bars. Offsetting a sprite
	# never changes the simulation's positions, AoE or cast distance.
	if screen(game.hero.pos).distance_to(screen(game.dummy.pos))>110:
		busy.append(Rect2(size.x*0.5-30,size.y*0.6+51,60,26))
	for i in game.units.size():
		var u: Dictionary = game.units[i]
		var at := screen(u.pos)
		var draw_at := at
		if i>1 and game.alive(u):
			var w := _size_for(u)*0.88
			var best := INF
			for k in range(57):
				var pt := at
				if k>0:
					var level := 1 if k<=8 else (2 if k<=20 else (3 if k<=36 else 4))
					var count := 4*(1+level)
					pt += (Vector2.from_angle((k-1)*TAU/count)*Vector2(32,28)*level).round()
				var cost := at.distance_squared_to(pt)
				if cost>=best: continue
				var box := Rect2(pt.x-w/2,pt.y-w,w,w+5)
				if box.position.y<1 or box.end.y>=size.y-1: cost += 16000
				for other in busy:
					if other.intersects(box): cost += other.intersection(box).get_area()*35
					if cost>=best: break
				if cost<best:
					draw_at = pt
					best = cost
				if cost==0: break
			busy.append(Rect2(draw_at.x-w/2,draw_at.y-w,w,w+5))
		positions.append(draw_at)


func _web(at:Vector2) -> void:
	var c := Color("c6dbea55")
	var r := 900*zoom
	for i in 12:
		var a := Vector2.from_angle(i*TAU/12)*Vector2(r,r*0.68)
		var b := Vector2.from_angle((i+1)*TAU/12)*Vector2(r,r*0.68)
		draw_line(at,at+a,c,1.2,true)
		for factor in [0.14,0.30,0.53,0.78,1.0]:
			var joint: Vector2 = at+(a+b)*factor*0.46
			draw_line(at+a*factor,joint,c,1.2,true)
			draw_line(joint,at+b*factor,c,1.2,true)


func _deployments() -> void:
	var grouped := {}
	for u in game.units:
		if u.team!=0 or u.player or u.name=="近战兵" or not game.alive(u): continue
		var title: String = "幻象" if u.kind=="幻象" else u.name
		if not grouped.has(title): grouped[title] = {"amount":0,"end":u.until}
		var row: Dictionary = grouped[title]
		row.amount += 1
		row.end = minf(u.until,row.end)
	if grouped.is_empty(): return
	var y := 14
	for key in grouped:
		var row: Dictionary = grouped[key]
		var ext := "%d 秒" % ceili(row.end-game.clock) if row.end>0 and row.end-game.clock<500 else ""
		panel(Rect2(11,y,154,23),Color(DARK,0.78))
		write(17,y+16,"%s ×%d" % [key,row.amount],13,GREEN,89)
		write(105,y+16,ext,12,MUTED,54,HORIZONTAL_ALIGNMENT_RIGHT)
		y += 25
		if y>114: break


func _draw() -> void:
	if game == null: return
	if not locked.is_empty() and (not game.alive(locked) or locked not in game.units): aim = Vector2.INF
	var left: Vector2 = game.hero.pos
	var right: Vector2 = game.dummy.pos
	focus = (left + right) * 0.5
	zoom = minf(0.58, minf(670.0 / maxf(1, absf(right.x-left.x)), 180.0 / maxf(1, absf(right.y-left.y))))
	arena.modulate = Color("808fb3") if game.is_night() else Color("c3cec8")
	_arrange()
	var a := screen(left)
	var b := screen(right)
	var eyes := []
	for side in game.spell_sets():
		for point in side.state.get("webs",[]): _web(screen(point))
		eyes.append_array(side.state.get("eyes",[]))
	for tree in game.state.get("trees",[]): _tree(screen(tree),tree in eyes)
	for i in 18:
		var shade := Color(DARK, 0.58 * (1.0-i/18.0) * (1.0-i/18.0))
		draw_rect(Rect2(0, i*3, size.x, 3), shade)
		draw_rect(Rect2(0, size.y-i*3-3, size.x, 3), shade)
	for effect in game.visuals:
		if effect.kind in ["warn","wave","ring","cast","strip","zone"]: _effect(effect)
	if a.distance_to(b) > 110:
		var delta := a.direction_to(b)
		var u := a + delta * 32 + Vector2(0, 64)
		var v := b - delta * 32 + Vector2(0, 64)
		draw_dashed_line(u, v, Color(WHITE, 0.68), 1.5, 5)
		for at in [u, v]:
			diamond(at, 4, GOLD)
		var where := (u+v)*0.5
		panel(Rect2(where.x-29, where.y-12, 58, 24), Color(DARK, 0.86))
		center(Rect2(where.x-29, where.y-12, 58, 24), str(roundi(game.gap())), 14, GOLD)
	if aim.is_finite() and locked.is_empty():
		var marker := screen(aim)
		draw_arc(marker, 11, 0, TAU, 36, GOLD, 2, true)
		draw_circle(marker, 2, GOLD)
	if game.walking:
		var marker := screen(game.move_to)
		draw_arc(marker, 10, 0, TAU, 20, GREEN, 2)
		diamond(marker, 3, GREEN)
	if hovered >= 0 and hovered < game.casts.size():
		var s: Dictionary = game.casts[hovered]
		if s.has("offset"):
			_ellipse(screen(left + game.hero.dir * s.offset), 275 * zoom, GOLD, 0.12)
		elif s.reach > 0 and s.reach * zoom < size.x * 2:
			_ellipse(a, s.reach * zoom, GREEN, 0.04)
	for unit in game.units:
		if unit == game.hero or unit == game.dummy: continue
		_actor(unit, false)
	_actor(game.dummy, true)
	_actor(game.hero, true)
	if not locked.is_empty() and aim.is_finite():
		_ellipse(_place(locked),49 if locked==game.hero else 33,GOLD,0.08)
		if locked!=game.hero: _target_status(locked)
	for i in game.state.orbs.size():
		var orb: int = game.state.orbs[i]
		var pos := a + Vector2.from_angle(i * TAU / 3.0 + game.clock*2.0)*Vector2(55,19) - Vector2(0,44)
		var glow: Color = [Color("73dbff"),Color("c798ff"),Color("ff9051")][orb]
		draw_circle(pos,16,Color(glow,0.23))
		draw_circle(pos,12,DARK)
		draw_arc(pos,11,0,TAU,24,glow,2,true)
		center(Rect2(pos.x-10,pos.y-10,20,20),["冰","雷","火"][orb],13,glow,true)
	if game.state.has("tracer"):
		var trace: Dictionary = game.state.tracer
		var sec: float = game.clock-trace.at
		var spot := screen(trace.origin+trace.dir*1500*sec)
		_ellipse(spot,minf(1000,275+50*sec)*zoom,Color("7ee7ff"),0.10)
		var marker := spot.clamp(Vector2(42,30),size-Vector2(42,30))
		draw_circle(marker,13,Color("8eeaff"))
		draw_circle(marker,7,WHITE)
		center(Rect2(marker.x-50,marker.y+9,100,22),str(roundi(1500*sec)),15,WHITE,true)
	for slug in game.state.flights:
		draw_circle(screen(slug.pos), 5.0, Color("d996ff"))
	for effect in game.visuals:
		if effect.kind not in ["warn","wave","ring","cast","strip","zone"]: _effect(effect)
	if minf(a.x,b.x)>260: _deployments()
	if game.paused:
		panel(Rect2(0,0,size.x,size.y), Color(DARK,0.48))
		center(Rect2(0,0,size.x,size.y), "已暂停     空格继续", 22, WHITE, true)
	draw_rect(Rect2(Vector2.ZERO,size).grow(-0.5), HAIR, false, 1)


func _tree(at:Vector2,eye:bool) -> void:
	draw_rect(Rect2(at.x-5,at.y-23,10,24),Color("362922"))
	draw_rect(Rect2(at.x-2,at.y-23,4,21),Color("a67a52"))
	for c in [Vector2(-11,-27),Vector2(11,-26),Vector2(0,-41)]:
		var p: Vector2 = at+c
		for i in 7:
			var w := 17-3*absi(i-3)
			draw_rect(Rect2(p.x-w,p.y+4*i-13,2*w,4),Color("102e22"))
			draw_rect(Rect2(p.x-w+2,p.y+4*i-14,2*w-4,4),Color("508446") if i<4 else Color("255339"))
		draw_rect(Rect2(p.x-8,p.y-8,13,5),Color("86b65c"))
	if eye:
		draw_circle(at-Vector2(0,29),9,GOLD)
		draw_circle(at-Vector2(0,29),5,DARK)


func _target_status(u: Dictionary) -> void:
	var at := screen(u.pos)
	var x := minf(at.x-198,28) if at.x<size.x/2 else maxf(at.x+40,size.x-186)
	var y := clampf(at.y-53,8,size.y-64)
	var area := Rect2(clampf(x,8,size.x-166),y,158,55)
	var labels := PackedStringArray()
	for tag in u.buffs:
		if game.has(u,tag): labels.append(tag)
	var status := labels[-1] if not labels.is_empty() else ("我方" if u.team==0 else "敌方")
	panel(area,Color(DARK,0.94),Color(GOLD,0.7))
	x = area.position.x+10
	write(x,y+20,u.name,14,WHITE,138)
	write(x,y+41,"%d / %d" % [ceili(u.hp),roundi(u.max_hp)],13,GREEN if u.team==0 else RED,83)
	write(x+82,y+41,status,13,GOLD,56,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(x,y+47,138*u.hp/u.max_hp,3),GREEN if u.team==0 else RED)


func _ellipse(at: Vector2, radius: float, tint: Color, alpha: float) -> void:
	draw_set_transform(at, 0, Vector2(1,0.68))
	draw_circle(Vector2.ZERO, radius, Color(tint, alpha))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 64, Color(tint,0.72), 1.5, true)
	draw_set_transform(Vector2.ZERO)


func _actor(u: Dictionary, major: bool) -> void:
	var at := _place(u)
	if at.distance_to(screen(u.pos))>4:
		draw_line(screen(u.pos),at,Color(DARK,0.54),1.5,true)
	var accent := GREEN if u.team == 0 else RED
	var scale_px := _size_for(u)
	var tint := Color.WHITE if game.alive(u) else Color("9a9a9a80")
	var bob := sin(game.clock * 3.0 + u.team * 1.7) * 2
	var px := at + Vector2(0,bob)
	var order: Dictionary = game.action if u==game.hero else {}
	if game.opponent and u==game.dummy: order = game.opponent.action
	if game.copied and u==game.hero and not game.copied.action.is_empty(): order = game.copied.action
	var casting: bool = not order.is_empty() and order.has("release")
	var attack_pose := false
	for effect in game.visuals:
		if game.clock - effect.start < 0.22 and effect.a == u.pos:
			attack_pose = true
			break
	var pose := ""
	if casting: pose = "cast"
	elif attack_pose: pose = "out"
	elif u == game.hero and game.walking: pose = "left" if game.ticks % 18 < 9 else "right"
	draw_set_transform(at, 0, Vector2(1,0.42))
	draw_circle(Vector2.ZERO, scale_px*0.42, Color("07131296"))
	draw_arc(Vector2.ZERO, scale_px*0.42, 0, TAU, 45, accent, 3, true)
	draw_set_transform(Vector2.ZERO)
	var is_hero: bool = u.player or u.kind in ["地卜师","幻象"]
	if not is_hero and not attack_pose and bob>0: pose = "up"
	var tex := figure(u.code,pose) if is_hero else Companions.sprite(u.name,pose)
	if game.has(u,"元素分离"): tint.a *= 0.21
	if u.kind == "幻象": tint = Color("95cbffbb")
	if game.has(u,"隐身") or game.has(u,"幽灵漫步"): tint.a *= 0.55
	if game.has(u,"吹起") or game.has(u,"隔空取物"): px.y -= 23
	draw_picture(tex, Rect2(px.x-scale_px/2,px.y-scale_px+7,scale_px,scale_px), tint, u.dir.x < 0)
	if not game.alive(u):
		center(Rect2(px.x-48,px.y-60,96,28),"已倒下",16,RED,true)
		return
	if game.has(u, "魔免") or game.has(u, "无敌"):
		draw_arc(px-Vector2(0,scale_px*0.4),scale_px*0.55,0,TAU,54,GOLD if major else Color(GOLD,0.44),2 if major else 1,true)
	if major:
		var name0: String = CLASSIC.get(u.code, u.name) if u.player else u.name
		var badge := _badge(u)
		var x := badge.position.x
		var y := badge.position.y
		panel(Rect2(x,y,172,51),Color(DARK,0.87), Color(HAIR,0.86))
		write(x+8,y+18, name0, 14, WHITE, 114)
		write(x+118,y+18,("Lv. %d" % u.level) if u.player else u.kind,13,GOLD,46,HORIZONTAL_ALIGNMENT_RIGHT)
		for i in 2:
			var bar := Rect2(x+8,y+24+10*i,156,7)
			panel(bar, DARK)
			bar.size.x *= clampf(u.hp/u.max_hp if i == 0 else u.mp/maxf(1,u.max_mp), 0, 1)
			draw_rect(bar, accent if i == 0 else Color("5cb8fa"))
		var values := "%d / %d" % [ceili(u.hp), roundi(u.max_hp)] if u.team == 1 else "%d 生命    %d 魔法" % [ceili(u.hp), floori(u.mp)]
		var band := Rect2(x+13, y+50, 146, 21)
		panel(band, Color(DARK,0.80))
		center(band, values, 12, WHITE)
		if casting:
			var full := Rect2(at.x-64,at.y+12,128,6)
			panel(full,DARK)
			full.size.x *= clampf((game.clock-order.at)/maxf(0.01,order.delay),0,1)
			draw_rect(full,GOLD)
		var status := []
		for tag in u.buffs:
			if not game.has(u, tag): continue
			var remaining: float = u.buffs[tag].until - game.clock
			var suffix := " %.1f" % remaining if remaining<99 and u.buffs[tag].get("duration",1)>0.31 else ""
			if tag == "炽魂": suffix = " ×%d" % int(game.stat(u,"stacks")) + suffix
			if tag == "支配死灵": suffix = " ×%d" % game.state.souls
			if tag == "元素":
				for orb in game.state.orbs: suffix += ["冰","雷","火"][orb]
			status.append(tag + suffix)
		if not status.is_empty():
			var strip := _status_area(u)
			panel(strip, Color(DARK,0.82))
			center(strip, "  ".join(status.slice(-2)), 13, GOLD)
	else:
		var width := minf(48,scale_px*0.9)
		var bar := Rect2(at.x-width/2,at.y-scale_px+2,width,4)
		panel(bar,DARK)
		bar.size.x *= clampf(u.hp/u.max_hp,0,1)
		draw_rect(bar,accent)


func _effect(e: Dictionary) -> void:
	var a := screen(e.a)
	var b := screen(e.b)
	var t := clampf((game.clock - e.start) / e.duration, 0, 1)
	var c := Color(e.tint, 1.0-t*t)
	var r: float = e.radius * zoom
	var offset := Vector2(0,-32)
	match e.kind:
		"text":
			var side := float(e.get("side", 1))
			var slot := float(e.radius)
			var at := a + Vector2(side * 96.0, -8.0 - slot * 22.0 - 32.0 * t)
			at.x = clampf(at.x, 40.0, size.x - 40.0)
			at.y = clampf(at.y, 20.0, size.y - 20.0)
			panel(Rect2(at.x-36,at.y-13,72,24),Color(DARK,0.78*c.a))
			center(Rect2(at.x-36,at.y-13,72,24),e.label,16,c,true)
		"warn":
			_ellipse(a,r,c,0.15)
			_ellipse(a,r*t,c,0.12)
		"ring", "cast":
			_ellipse(a,r*(0.22 + 0.78*sqrt(t)),c,0.17*c.a)
			for i in 14:
				var axis := Vector2.from_angle(i*TAU/14.0)
				var p := a + axis * r * sqrt(t) * Vector2(1,0.68)
				draw_line(p, p-Vector2(0,(13+i%4*10)*(1-t)), c, 3.0, true)
		"zone":
			_ellipse(a,r,e.tint,0.08)
			for i in 24:
				var axis := Vector2.from_angle(i*TAU/24)
				var edge := a+axis*r*Vector2(1,0.68)
				draw_line(edge,edge-Vector2(0,10+5*sin(game.clock*7+i)),e.tint,3,true)
		"strip":
			var axis := a.direction_to(b).orthogonal()
			var edge := axis*r*Vector2(1,0.68)
			var shade := Color(e.tint,0.36)
			var burning: bool = e.tint.r>e.tint.b
			draw_line(a+edge,b+edge,shade,2,true)
			draw_line(a-edge,b-edge,shade,2,true)
			for i in 90:
				var pt := a.lerp(b,float(i)/89.0)
				var foot := pt+edge*0.83*sin(i*4.73)
				var phase: float = fposmod(i*0.61+game.clock*1.9,1)
				var height := 9+26*absf(sin(i*3.9+game.clock*7))
				var top := foot+Vector2(6*sin(i+game.clock*9),-height)
				if burning:
					draw_circle(foot,15,Color("e04f2549"))
					draw_colored_polygon(PackedVector2Array([foot-Vector2(10,0),foot+Vector2(10,0),top]),Color("ff6220b9"))
					draw_line(foot,foot.lerp(top,0.5),Color("ffdf7390"),5)
					draw_rect(Rect2(top+Vector2(6,-20)*phase,Vector2(3,3)),Color(e.tint,1-phase))
				else:
					draw_line(foot,top,shade,8,true)
					draw_line(foot,top,e.tint,2,true)
					draw_circle(top,2,WHITE)
		"wave":
			var pos := a.lerp(b,t)
			draw_line(a,pos,Color(c,0.33*c.a),7,true)
			for i in 9:
				var pt := pos + Vector2.from_angle((b-a).angle()+PI/2) * (i-4)*r*0.12
				draw_circle(pt,4+sin(i+game.clock*8)*2,c)
				draw_circle(pt-Vector2(1,1),2.0,WHITE)
		"bolt":
			var start := a+offset
			for i in range(1,13):
				var pos := a.lerp(b,i/12.0) + offset
				if i < 12: pos.y += sin((game.ticks/3 + i*43.7)*16.3)*13
				draw_line(start,pos,Color(c,0.28*c.a),11,true)
				draw_line(start,pos,c,5,true)
				draw_line(start,pos,Color(WHITE,c.a),2,true)
				start=pos
		"shot", "slash":
			var pos := a.lerp(b,t)+offset
			draw_line(a.lerp(b,maxf(0,t-0.22))+offset,pos,c,4,true)
			draw_circle(pos,6,c)
			draw_circle(pos,3,WHITE)
