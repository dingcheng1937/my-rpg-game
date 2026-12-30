extends "res://scenes/auto_battle/paint.gd"
## Rows are logical IDs. Map them to screen space only here, for drawing and hit-testing.
const X := [225, 464, 816, 1055]
const SLASH := preload("res://Sprites/FX/SlashFx/Cut/SpriteSheet.png")
const SPARK := preload("res://Sprites/FX/Magic/Spark/SpriteSheet.png")
const FLAME := preload("res://Sprites/FX/Elemental/Flam/SpriteSheet.png")
const ARROW := preload("res://Sprites/FX/Projectile/Arrow.png")
const ZOOM := [6.0, 7.0, 7.0, 5.0, 3.5]
const FEET := [[373], [466], [254,466], [211,344,477], [185,282,379,488]]
const UP := Rect2(1180,151,66,45)
const DOWN := Rect2(1180,334,66,45)
const ADD_Y := 531
const EFFECT_US := 390_000
const MOVE_US := 190_000
const DANGER := Color("ff9980")

var _inspect_id := -1
var _recent: Array = []
var _hits := {}
var _strikes := {}
var _order: Dictionary = {}


func _visible(row: int) -> bool:
	return row in game.visible_rows


func _count() -> int:
	return game.visible_rows.size()


func foot(col: int, row: int) -> Vector2:
	var slot: int = game.visible_rows.find(row)
	if slot < 0 and game.rows > 0: return Vector2(-400,-400)
	return Vector2(X[col], FEET[_count()][maxi(0,slot)])


func _divider() -> float:
	return [0,0,314,380,411][_count()]


func _row_at(y: float) -> int:
	if game.rows == 0: return 0
	var feet: Array = FEET[_count()]
	for i in _count()-1:
		var end: float = _divider() if i == _count()-2 else feet[i]+33
		if y < end: return game.visible_rows[i]
	return game.rows - 1


func slot_at(p: Vector2) -> Vector2i:
	if game.phase != "edit" or game.help_open or p.y < 112 or p.y >= 548: return game.NONE
	if game.rows <= 1 and p.y < FEET[_count()][0]-145: return game.NONE
	for col in 4:
		if absf(p.x - X[col]) > 99: continue
		var n: int = game.formation[col].size()
		if p.y >= ADD_Y - 13:
			if game.rows > 0 and n == game.rows and n < game.column_capacity:
				return Vector2i(col,n)
			return game.NONE
		var row := _row_at(p.y)
		if row < n or (row == n and n < game.column_capacity): return Vector2i(col,row)
	return game.NONE


func scroll_button_at(p: Vector2) -> String:
	if game.phase == "result" or game.max_scroll() == 0: return ""
	if UP.has_point(p) and game.scroll > 0: return "up"
	if DOWN.has_point(p) and game.scroll < game.max_scroll(): return "down"
	return ""


func _draw() -> void:
	_lanes()
	for col in 4:
		_column_heading(col)
		if game.phase == "edit": _empty_cells(col)
	_collect_effects()
	_inspect_id = inspected_unit().get("id",-1)
	for unit in game.battle.units:
		if _visible(unit.row) and unit.hp > 0: _unit(unit)
	if game.phase == "fight":
		_effects()
		_tactics()
	if game.max_scroll() > 0 and game.phase != "result": _scroll_controls()


func _lanes() -> void:
	if _count() > 1:
		var y := _divider()
		draw_rect(Rect2(0,y,1280,548-y),Color("e6b7570e"))
		draw_rect(Rect2(0,y-2,1280,5),Color("071b20a6"))
		rule(Vector2(36,y),Vector2(1244,y),Color("ddbd77cc"))
		for x in [620,660]: gem(Vector2(x,y),3,BRASS)
		gem(Vector2(640,y),7,INK)
		gem(Vector2(640,y),4,GOLD)
	for row in game.visible_rows:
		var fixed: bool = row == game.rows-1
		var y: float = foot(0,row).y - ZOOM[_count()]*6
		var color := GOLD if fixed else Color("b8d3ce")
		var edge := BRASS if fixed else Color("477570")
		frame(Rect2(31,y-16,82,32),Color("0d1d26e8"),edge,10)
		text("第 %d 行" % (row+1),Vector2(72,y),15,color,true,true)
		if fixed:
			var lock := Vector2(1213,y)
			frame(Rect2(lock-Vector2(43,17),Vector2(86,34)),Color("26251df2"),BRASS,8)
			draw_arc(lock+Vector2(-21,-3),4,PI,TAU,12,GOLD,2)
			draw_rect(Rect2(lock+Vector2(-27,-3),Vector2(12,10)),GOLD)
			draw_circle(lock+Vector2(-21,1),1.6,INK)
			text("固定",lock+Vector2(11,0),15,GOLD,true,true)


func _scroll_controls() -> void:
	frame(Rect2(1175,146,76,238),Color("0d1e27ef"),Color("4b726c"),10)
	for direction in [-1,1]:
		var rect := UP if direction < 0 else DOWN
		var enabled: bool = game.scroll > 0 if direction < 0 else game.scroll < game.max_scroll()
		var hover: bool = enabled and rect.has_point(game.cursor)
		frame(rect,Color("305146") if hover else Color("1c3237"),GOLD if hover else RIM,7)
		var tint := GOLD if enabled else RIM
		var center := rect.get_center()
		for side in [-1,1]:
			draw_line(center+Vector2(0,direction*5),center+Vector2(side*10,-direction*4),tint,3,true)
	var mid := Vector2(1213,265)
	text("滚轮",mid-Vector2(0,42),15,PAPER,true,true)
	text("%d–%d" % [game.scroll+1,game.scroll+game.SCROLL_ROWS],mid-Vector2(0,13),18,GOLD,true,true)
	var length: float = 48.0 * game.SCROLL_ROWS / (game.rows-1)
	draw_rect(Rect2(mid+Vector2(-24,6),Vector2(48,4)),RIM)
	draw_rect(Rect2(mid+Vector2(-24+48.0*game.scroll/(game.rows-1),6),Vector2(length,4)),GOLD)
	text("共 %d 行" % game.rows,mid+Vector2(0,36),14,MUTED,false,true)


func _column_heading(c: int) -> void:
	var x: int = X[c]
	var color: Color = TEAM[c >> 1]
	var p := Vector2(x,94)
	frame(Rect2(x-53,79,106,30), Color("0c1c23e8"),color.darkened(0.38),8)
	for d in [-1,1]:
		draw_line(p+Vector2(54*d,0),p+Vector2(69*d,0),Color(color,0.58),1)
		gem(p+Vector2(70*d,0),3,color)
		gem(p+Vector2(36*d,0),3,color)
	text("前 排" if c in [1,2] else "后 排",p,16,color,true,true)


func _empty_cells(c: int) -> void:
	var n: int = game.formation[c].size()
	if n >= game.column_capacity: return
	var tint: Color = TEAM[c >> 1]
	var active: bool = game.chosen != ""
	var hover: bool = game.hovered == Vector2i(c,n) or game.destination == Vector2i(c,n)
	if _visible(n) or game.rows == 0:
		var p := foot(c,n) - Vector2(0,13)
		var w: float = 10 * ZOOM[_count()]
		var color := GOLD if hover else tint
		_ground(p,w,color,active or hover,true)
		draw_line(p-Vector2(10,0),p+Vector2(10,0),Color(color,0.86),3)
		draw_line(p-Vector2(0,10),p+Vector2(0,10),Color(color,0.86),3)
	elif n == game.rows:
		var p := Vector2(X[c],ADD_Y)
		frame(Rect2(p-Vector2(49,12),Vector2(98,24)),Color("10212aed"),GOLD if hover else tint)
		text("+  加一行",p,13,GOLD if hover else tint,true,true)


func _ground(p: Vector2, w: float, tint: Color, lit: bool, empty := false) -> void:
	draw_set_transform(p,0,Vector2(1,0.315))
	draw_circle(Vector2.ZERO,w+4,Color(INK,0.53))
	draw_circle(Vector2.ZERO,w,Color(tint,0.26 if lit else 0.09))
	if lit:
		draw_circle(Vector2.ZERO,w+9+sin(game.clock*5)*3,Color(tint,0.40),false,3)
	for i in (18 if empty else 1):
		var angle := TAU*i/18.0
		draw_arc(Vector2.ZERO,w,angle,angle+(0.22 if empty else TAU),7 if empty else 48,
			Color(tint,1.0 if lit else 0.63),3)
	if not empty:
		draw_circle(Vector2.ZERO,w*0.64,Color(INK,0.62))
	draw_set_transform(Vector2.ZERO)


# Sum only the latest simultaneous hits per target. A previous volley can still
# be fading when the next one lands, especially while stepping through combat.
func _collect_effects() -> void:
	_recent.clear()
	_hits.clear()
	_strikes.clear()
	_order = {}
	if game.phase != "fight": return
	for i in range(game.history.size()-1,-1,-1):
		var ev: Dictionary = game.history[i]
		var age: int = game.battle.now_us - ev.time_us
		if age >= EFFECT_US: break
		if ev.skill == game.Battle.SWAP_SKILL:
			_order = ev
			continue
		if ev.targets.is_empty(): continue
		_recent.append(ev)
		var source: Dictionary = game.battle.units[ev.actor]
		if ev.col == source.col and ev.row == source.row:
			_strikes[ev.actor] = age / float(EFFECT_US)
		for j in ev.targets.size():
			var target: Dictionary = game.battle.units[ev.targets[j]]
			# Never merge damage at a fighter's old coordinates with hits after an order.
			if target.col != ev.target_cols[j] or target.row != ev.target_rows[j]: continue
			var id: int = target.id
			if not _hits.has(id):
				_hits[id] = {"damage":0,"heal":0,"age":age,"row":ev.target_rows[j],"col":ev.target_cols[j]}
			if _hits[id].age != age: continue
			if ev.amounts[j] < 0: _hits[id].heal -= ev.amounts[j]
			else: _hits[id].damage += ev.amounts[j]


func _moving(u: Dictionary) -> bool:
	return u.moved_us > game.settled_us and game.battle.now_us - u.moved_us < MOVE_US and _visible(u.old_row)


func _position(u: Dictionary) -> Vector2:
	var p := foot(u.col,u.row)
	if game.phase == "fight":
		if _moving(u):
			var shift: float = (game.battle.now_us - u.moved_us) / float(MOVE_US)
			p = foot(u.col,u.old_row).lerp(p,smoothstep(0.0,1.0,shift))
		if u.melee and _strikes.has(u.id):
			var lunge := 1.0-smoothstep(0.08,0.58,_strikes[u.id])
			p.x += (1 if u.team == 0 else -1)*ZOOM[_count()]*11*lunge
	return p


func unit_at(point: Vector2) -> Dictionary:
	if game.phase != "fight" or game.help_open or point.y < 112 or point.y >= 548: return {}
	var zoom: float = ZOOM[_count()]
	var nearest := {}
	var distance := INF
	for u in game.battle.units:
		if u.hp <= 0 or not _visible(u.row): continue
		var delta: Vector2 = point - _position(u)
		if absf(delta.x) > maxf(55,zoom*10) or delta.y < -zoom*16-13 or delta.y > 29: continue
		var d := (delta+Vector2(0,zoom*6)).length_squared()
		if d < distance:
			nearest = u
			distance = d
	return nearest


func inspected_unit() -> Dictionary:
	if game.phase != "fight" or game.help_open or game.drag_id >= 0: return {}
	if game.focus_id >= 0: return game.battle.units[game.focus_id]
	return unit_at(game.cursor)


func _unit(u: Dictionary) -> void:
	var p := _position(u)
	var zoom: float = ZOOM[_count()]
	var attack := 0.0
	var hurt := 0.0
	var moving := false
	var tint: Color = TEAM[u.team]
	var cell := Vector2i(u.col,u.row)
	var selected: bool = game.source == cell or game.hovered == cell
	if game.phase == "fight":
		moving = _moving(u)
		if _strikes.has(u.id):
			var t: float = _strikes[u.id]
			attack = minf(1.0, 0.25 + t*1.3)
			if attack >= 1.0: attack = 0.0
		if _hits.has(u.id) and _hits[u.id].damage > 0:
			hurt = 1.0-smoothstep(0,125000,_hits[u.id].age)
	var lit: bool = selected or attack > 0 or _inspect_id == u.id or game.drag_id == u.id or game.drop_id == u.id
	if lit: tint = GOLD
	_ground(p-Vector2(0,3),zoom*10.5,tint,lit)
	game.actors.draw_actor(self,u.kind,p,u.team,zoom,game.clock + 0.57*u.id,attack,hurt,moving)
	_label(p,u,zoom,tint)


func _label(p: Vector2, u: Dictionary, zoom: float, tint: Color) -> void:
	var n := _count()
	var w: int = [0,116,116,100,90][n]
	var pos := p + Vector2(0,26 if n<=2 else (19 if n==3 else 15))
	var label_h := 25 if n<=2 else (20 if n==3 else 18)
	var plate := Rect2(pos.x-w*0.5,pos.y-label_h*0.5,w,label_h)
	frame(plate,Color("09171ff5"),tint.darkened(0.42),5)
	text(u.name,pos,17 if n<=2 else (14 if n==3 else 13),PAPER,true,true)
	var y := roundf(p.y-zoom*16.0 - (13 if n<=2 else 8))
	var bar := Rect2(p.x-w*0.5, y, w, 7 if n<=2 else 5)
	draw_rect(bar.grow(2), INK)
	draw_rect(bar,Color("4b3139"))
	var hp := Rect2(bar.position,Vector2(roundf(w*float(u.hp)/u.max_hp),bar.size.y))
	draw_rect(hp,TEAM[u.team])
	draw_rect(Rect2(hp.position,Vector2(hp.size.x,2)), Color("ffffff55"))
	if u.max_mp > 0 and game.skills:
		draw_rect(Rect2(bar.position+Vector2(-2,bar.size.y+1),Vector2(w+4,5)),INK)
		draw_rect(Rect2(bar.position+Vector2(0,bar.size.y+2),Vector2(roundf(w*float(u.mp)/u.max_mp),3)),Color("67b6ff"))
	if game.phase == "fight":
		var charge := clampf(1.0-(u.next_us-game.battle.now_us)/float(u.interval_us),0,1)
		var ride := Rect2(plate.position+Vector2(5,label_h-2),Vector2(w-10,2))
		draw_rect(ride,RIM)
		draw_rect(Rect2(ride.position,Vector2(roundf(ride.size.x*charge),2)),GOLD)
		if game.skills and u.mp >= u.cost and u.ready_us <= game.battle.now_us:
			var mark := plate.position + Vector2(-6,label_h*0.5)
			gem(mark,6,INK)
			gem(mark,4,GOLD)
		if game.battle.critical(u):
			var x := bar.end.x + 23 if u.team == 0 else bar.position.x - 23
			frame(Rect2(x-20,y-5,40,19),Color("361d21"),Color("bc5d4b"),4)
			text(str(u.hp),Vector2(x,y+4),13,DANGER,true,true)
			draw_rect(hp,DANGER)
		elif n <= 2:
			text(str(u.hp),Vector2(p.x,y-12),14,PAPER,true,true,true)


func _effects() -> void:
	var zoom: float = ZOOM[_count()]
	for ev in _recent:
		var actor: Dictionary = game.battle.units[ev.actor]
		var t: float = (game.battle.now_us - ev.time_us) / float(EFFECT_US)
		var heal: bool = ev.skill == "治疗"
		var magic: bool = actor.kind in ["mage","healer"]
		var hue: Color = TEAM[0] if heal else (Color("ff9855") if magic else GOLD)
		if not actor.melee and not heal and t <= 0.33 and _visible(ev.row):
			if _visible(ev.target_rows.back()):
				var lift := Vector2(0,zoom*7)
				_bolt(foot(ev.col,ev.row)-lift,foot(ev.target_cols.back(),ev.target_rows.back())-lift,
					t/0.33,hue,not magic,ev.skill=="穿林箭")
		if t > 0.55: continue
		for j in ev.targets.size():
			if not _visible(ev.target_rows[j]) or ev.amounts[j] == 0: continue
			var victim: Dictionary = game.battle.units[ev.targets[j]]
			if victim.col != ev.target_cols[j] or victim.row != ev.target_rows[j]: continue
			# Do not flash a newcomer that has already filled a casualty's place.
			if victim.hp == 0 and game.battle.occupied(victim.col,ev.target_rows[j]): continue
			var at := foot(ev.target_cols[j],ev.target_rows[j])-Vector2(0,zoom*7)
			var tex := SPARK if heal else (FLAME if actor.kind == "mage" else SLASH)
			_burst(at,tex,t/0.55,hue,zoom)
	for id in _hits:
		var hit: Dictionary = _hits[id]
		var u: Dictionary = game.battle.units[id]
		if not _visible(hit.row): continue
		var base := foot(hit.col,hit.row)
		var t: float = hit.age / float(EFFECT_US)
		if u.hp == 0 and not game.battle.occupied(u.col,hit.row):
			game.actors.draw_actor(self,u.kind,base+Vector2.DOWN*t*28,u.team,zoom,
				game.clock,0,1,false,maxf(0,1-t*2.4))
		var side := -1 if u.team == 0 else 1
		if _count() <= 3 and u.col in [0,3]: side = -side
		var label := base + Vector2(side*(zoom*8+42),-zoom*5-23*t)
		var alpha := 1.0-smoothstep(0.58,1.0,t)
		if u.hp == 0:
			# Identify the casualty even when its slot is already occupied again.
			if u.col in [1,2]: label.x += side * 25
			text("%s阵亡" % u.name,label+Vector2(0,21),13,Color(DANGER,alpha),true,true,true)
		if hit.damage > 0: text("-%d" % hit.damage,label,21,Color(GOLD,alpha),true,true,true)
		if hit.heal > 0:
			if hit.damage > 0: label.y -= 23
			text("+%d" % hit.heal,label,21,Color("7affab",alpha),true,true,true)


func _mark(u: Dictionary, color: Color) -> void:
	if not _visible(u.row) or u.hp <= 0: return
	var zoom: float = ZOOM[_count()]
	var p := _position(u) - Vector2(0,zoom*7)
	var radius := Vector2(maxf(45,zoom*9),zoom*7+1)
	for x in [-1,1]:
		for y in [-1,1]:
			var corner := p + radius * Vector2(x,y)
			var line := PackedVector2Array([corner-Vector2(11*x,0),corner,corner-Vector2(0,9*y)])
			draw_polyline(line,INK,5)
			draw_polyline(line,color,2)


func _tactics() -> void:
	if game.drag_id >= 0:
		_drag_hint()
		return
	if not _order.is_empty():
		var age: float = (game.battle.now_us - _order.time_us) / float(EFFECT_US)
		var tint := Color(GOLD,1.0-smoothstep(0.4,1.0,age))
		for id in [_order.actor,_order.targets[0]]:
			_mark(game.battle.units[id],tint)
	if _inspect_id == -1: return
	var u: Dictionary = game.battle.units[_inspect_id]
	_mark(u,GOLD)
	var ev: Dictionary = game.battle.next_action(u)
	if ev.is_empty(): return
	for id in ev.targets:
		var t: Dictionary = game.battle.units[id]
		if not _visible(t.row): continue
		var color: Color = TEAM[0] if t.team == u.team else DANGER
		_mark(t,color)
		var x := maxf(61,ZOOM[_count()]*11)
		var p := _position(t) - Vector2(x if t.team == 1 else -x,ZOOM[_count()]*5)
		draw_circle(p,8,INK)
		draw_arc(p,5,0,TAU,16,color,2,true)
		for dir in [Vector2.UP, Vector2.RIGHT]:
			draw_line(p-dir*8,p-dir*3,color,2)
			draw_line(p+dir*3,p+dir*8,color,2)


func _drag_hint() -> void:
	var source: Dictionary = game.battle.units[game.drag_id]
	# Place eligibility markers beside names, clear of floating damage.
	var n := _count()
	var offset := Vector2([0,69,69,61,56][n],26 if n<=2 else (19 if n==3 else 15))
	for ally in game.battle.units:
		if ally.team == 0 and ally.hp > 0 and ally.id != source.id and _visible(ally.row):
			var point := _position(ally) + offset
			gem(point,6,INK)
			gem(point,4,TEAM[0])
	var cursor: Vector2 = game.cursor
	var to := cursor
	if game.drop_id >= 0:
		var dest: Dictionary = game.battle.units[game.drop_id]
		to = _position(dest)-Vector2(0,ZOOM[_count()]*6)
		_mark(dest,TEAM[0])
	if _visible(source.row):
		var start := _position(source)-Vector2(0,ZOOM[_count()]*6)
		var dir := start.direction_to(to)
		var trim := 50.0 if game.drop_id >= 0 else 10.0
		if start.distance_to(to) > 60+trim:
			var tip := to-dir*trim
			draw_dashed_line(start+dir*46,tip,INK,6,11,true,true)
			draw_dashed_line(start+dir*46,tip,GOLD,3,11,true,true)
			for sign_ in [-1,1]:
				draw_line(tip,tip-dir.rotated(0.58*sign_)*13,GOLD,3,true)
		_mark(source,GOLD)
	if cursor.y < 63 or cursor.y > 548: return
	var ghost := Vector2(clampf(cursor.x+82,35,1245),clampf(cursor.y-8,93,519))
	frame(Rect2(ghost-Vector2(24,24),Vector2(48,48)),BG,GOLD,6)
	game.actors.draw_face(self,source.kind,Rect2(ghost-Vector2(20,20),Vector2(40,40)))


func _bolt(start: Vector2, end: Vector2, t: float, hue: Color, arrow: bool, pierce: bool) -> void:
	var dir := start.direction_to(end)
	var tip := start.lerp(end+dir*26,0.4+0.6*smoothstep(0,0.8,t))
	var tail := start.lerp(tip,smoothstep(0.05,1,t))
	draw_line(tail,tip,Color(hue,0.24),12 if pierce else 7)
	draw_line(tail,tip,Color(hue,0.92),3 if pierce else 2)
	if arrow:
		draw_set_transform(tip,dir.angle())
		draw_texture_rect(ARROW,Rect2(-35,-6,38,12),false,Color(Color.WHITE,1-t))
		draw_set_transform(Vector2.ZERO)
	else:
		draw_circle(tip,10,Color(hue,0.65))
		draw_circle(tip,5,PAPER)


func _burst(at: Vector2, tex: Texture2D, t: float, hue: Color, zoom: float) -> void:
	var size := tex.get_height()
	var frame_no := floori(minf(t,0.9999)*tex.get_width()/size)
	var span := minf(140,zoom*22)
	draw_texture_rect_region(tex,Rect2(at-Vector2.ONE*span*0.5,Vector2.ONE*span),
		Rect2(frame_no*size,0,size,size),Color(hue,1-t))
	for j in 8:
		var dir := Vector2.from_angle(TAU*j/8.0)
		var point := at+dir*(12+span*0.43*t)+Vector2.DOWN*t*t*10
		draw_rect(Rect2(point,Vector2.ONE*(5-3*t)),Color(hue,1-t))
