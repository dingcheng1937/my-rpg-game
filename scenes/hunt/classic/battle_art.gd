extends RefCounted
## World-space effects for both hunt fields. The field owns the clock, fog
## and draw order, this helper keeps only textures and short-lived flashes.
const A = preload("res://scenes/hunt/classic/arsenal.gd")
const Art = A.Art
const ROUGE := Color("ff6557")
const FIRE_LIGHT := Color("ffae50")
const ALABASTER := Color("fff5cd")
const SHADE := Color("4c142e")
var _silhouettes := {}
var _flares: Array[Dictionary] = []


const Book = A.Book


func prepare() -> void:
	for id: String in Art.CELLS:
		_mask(Art.sprite(id))
		for pose: String in Art.CELLS[id]: _mask(Art.sprite(id,pose))


func _mask(tex: Texture2D) -> void:
	var img := tex.get_image()
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x,y).a>0: img.set_pixel(x,y,Color.WHITE)
	_silhouettes[tex] = ImageTexture.create_from_image(img)


func clear() -> void:
	_flares.clear()


func advance(b) -> void:
	for i in range(_flares.size()-1,-1,-1):
		if b.clock-_flares[i].at >= _flares[i].duration: _flares.remove_at(i)


func cue(b, kind: String, pos: Vector2, to: Vector2, value: float) -> bool:
	if kind in ["raze","red_raze","seal_hit","earth","lightning","requiem","soul"]:
		if b.visible_at(pos):
			_flares.append({"kind":kind,"pos":pos,"from":to,"size":value,"at":b.clock,
				"duration":0.24 if kind=="lightning" else 0.43})
		return true
	return false


func character(field, u: Dictionary, p: Vector2, marked: bool) -> bool:
	if not u.has("neutral") and (not u.has("hero_id") or u.build.profile.style!="opening"): return false
	var pose := u
	if u.has("hero_id") and (u.kind!="hero" or u.build.profile.sprite!=u.hero_id):
		pose = u.duplicate()
		pose.kind = "hero"
		pose.hero_id = u.build.profile.sprite
	var charge: float = maxf(0.0,u.windup)
	if u.cast!="": charge = clampf(1.0-u.cast_left/u.cast_time,0,1)
	var swing := clampf(1.0-(field.b.clock-u.get("released_at",-1.0))/0.24,0,1)
	Art.paint(field,pose,p,field.b.clock,charge,swing,marked,_silhouettes)
	if u.get("immune",0.0)>0: field.draw_circle(p+Vector2.UP*25,33,field.GOLD,false,2)
	return true


func bolt(field, bolt: Dictionary) -> void:
	var head: Vector2 = bolt.pos+Vector2.UP*25
	var fire: bool = bolt.style=="fire"
	for j in range(6,-1,-1):
		var p: Vector2 = head-bolt.dir*j*4.5
		var tint := FIRE_LIGHT if fire else ROUGE
		var size := 7.0-j*0.75
		field._gem(p.round(),size+2,Color(Color("932824") if fire else SHADE,1.0-0.1*j))
		field._gem(p.round(),size-1,Color(tint,1.0-0.1*j))
	field._gem(head,3,ALABASTER if fire else Color("29182a"))


func _indicator(field, p: Vector2, r: float, color: Color, progress: float) -> void:
	field.draw_circle(p,r,Color(color,0.13))
	field.draw_circle(p,r,Color(field.DARK,0.70),false,4)
	field.draw_circle(p,r,Color(color,0.8),false,2)
	field.draw_arc(p,r+3,-PI/2,TAU*clampf(progress,0.001,1.0)-PI/2,72,ALABASTER,3)
	for side in 4: field._gem(p+Vector2.from_angle(side*PI/2)*r,4,color)


func _preview(field, keys: Array) -> void:
	var p: Vector2 = field.b.hero.pos
	var dir: Vector2 = field.b.hero.dir
	var run: A = field.b.loadout
	var end: Vector2 = p+dir*A.Skills.RANGES[2]
	field.draw_dashed_line(p,end,Color(field.AQUA,0.85),2,6)
	for i in 3:
		var id: int = A.RAZES[i]
		var row: Dictionary = run.skill_rows[id]
		var point: Vector2 = p+dir*row.reach
		var slot := run.slots.find(id)
		var tint: Color = Color("adb9b5") if slot<0 else (field.AQUA if field.b.hero.cd[slot]<=0 else field.GOLD)
		field.draw_circle(point,row.radius,Color(tint,0.09))
		field.draw_circle(point,row.radius,Color(tint,0.86),false,2)
		field._gem(point,6,field.DARK)
		field._gem(point,4,tint)
		var label: String = field.b.SPELL_KEYS[slot].to_upper() if slot>=0 else "未装"
		if slot>=0 and slot<keys.size(): label = keys[slot]
		field._text(point+dir.orthogonal()*23,label+" "+str(roundi(row.reach/A.Skills.SCALE)),tint,14)


func ground(field, preview: bool, keys := []) -> void:
	if preview and field.b.loadout.learned_rank(A.RAZE)>0: _preview(field,keys)
	for u: Dictionary in field._units:
		if u.cast=="" or u.cast_time<=0: continue
		var progress: float = 1.0-u.cast_left/u.cast_time
		if u.get("stomp_left",-1.0)>=0:
			_indicator(field, u.pos,A.OPEN.stomp.radius*A.Skills.SCALE,ROUGE,progress)
		if not u.has("hero_id"): continue
		var id: int = u.action
		var row: Dictionary = u.build.skill_rows[id]
		var tint: Color = field.AQUA if u.id<=0 else ROUGE
		if id in A.RAZES:
			_indicator(field, u.pos+u.dir*row.reach,row.radius,tint,progress)
		elif id==Book.SEAL:
			_indicator(field, u.aim,row.radius,tint,progress*0.47)
		elif id==Book.WAVE:
			var tip: Vector2 = u.pos+u.dir*row.reach
			for sign_value in [-1,1]:
				var side: Vector2 = u.dir.orthogonal()*sign_value
				field.draw_dashed_line(u.pos+side*row.radius,tip+side*A.Skills.WAVE_END,Color(tint,0.8),2,6)
		elif id==Book.THUNDER:
			field.draw_dashed_line(u.pos+Vector2.UP*24,u.aim+Vector2.UP*24,tint,2,8)
		elif id==A.NOVA:
			_indicator(field, u.pos,A.Skills.NOVA_DEBUFF,tint,progress)
	for e: Dictionary in field.b.effects:
		if e.owner.id>0 and not field.b.visible_at(e.pos): continue
		var tint: Color = field.AQUA if e.owner.id<=0 else ROUGE
		if e.action==Book.SEAL:
			_indicator(field, e.pos,e.radius,tint,1.0-e.left*0.53/A.Skills.SEAL_DELAY)
			field._gem(e.pos,8,FIRE_LIGHT)
		elif e.action==Book.THUNDER:
			field._ring(e.target.pos,28,tint)
		elif e.action==Book.WAVE or e.action==A.NOVA:
			_stream(field, e)
	for fx in _flares: _flare(field, fx)


func souls(field, flights: Array) -> void:
	for soul: Dictionary in flights:
		if not field.b.visible_at(soul.pos): continue
		var p: Vector2 = soul.pos+Vector2.UP*17
		var dir := p.direction_to(soul.owner.pos+Vector2.UP*17)
		for j in 5: field._gem(p-dir*j*4,8-j,Color(SHADE,1.0-0.19*j))
		field._gem(p,5,ROUGE)
		field._gem(p,2,ALABASTER)


func _stream(field, e: Dictionary) -> void:
	var dir: Vector2 = e.origin.direction_to(e.dest)
	var normal := dir.orthogonal()
	var wave: bool = e.action==Book.WAVE
	var radius := lerpf(e.radius,e.end_radius,1-e.left/e.duration)
	var tint := FIRE_LIGHT if wave else ROUGE
	for i in range(-6,7):
		var t := i/6.0
		var p: Vector2 = e.pos+normal*t*radius-dir*(t*t*16)
		var tail := p-dir*(26.0+9.0*sin(i*5.1+field.b.clock*27))
		field.draw_line(tail,p,Color(ROUGE if wave else SHADE,0.77),radius*0.24)
		field.draw_line(tail.lerp(p,0.43),p,Color(tint,0.9),radius*0.15)
		field._gem(p,4 if wave else 3,ALABASTER)
		field._gem(tail-dir*9,2,tint)


func _flare(field, fx: Dictionary) -> void:
	var t: float = (field.b.clock-fx.at)/fx.duration
	var pos: Vector2 = fx.pos
	if fx.kind=="lightning":
		var start: Vector2 = fx.from+Vector2.UP*24
		var path := PackedVector2Array([start])
		for j in range(1,12):
			path.append(start.lerp(pos+Vector2.UP*25,j/12.0)+Vector2(sin(j*12.7+t*8),cos(j*3+t*9))*13)
		path.append(pos+Vector2.UP*25)
		field.draw_polyline(path,Color(ROUGE,(1-t)*0.72),13)
		field.draw_polyline(path,Color(ALABASTER,1-t),5)
		return
	if fx.kind=="soul":
		field._text(pos+Vector2(0,-64-17*t),"%d 魂" % fx.size,Color(ROUGE,1-t*t),15)
		return
	var earth: bool = fx.kind=="earth"
	var light: bool = fx.kind=="seal_hit" or earth
	var tint := FIRE_LIGHT if light else ROUGE
	var radius: float = fx.size if fx.size>0 else 88
	field.draw_circle(pos,radius*(0.77+0.23*t),Color(tint,0.25*(1-t)))
	field.draw_circle(pos,radius,Color(ALABASTER,1-t),false,3)
	for i in 19:
		var dir := Vector2.from_angle(i*2.39996)
		var p := pos+dir*radius*(0.23+0.66*fposmod(i*0.381,1.0))
		var height := (22+39*fposmod(i*0.76,1.0))*(0.6+sin(t*PI)*0.53)
		var tip := p+dir*15-Vector2(0,height*(0.35 if earth else 1.0))
		field.draw_line(p,tip,Color(FIRE_LIGHT if light else SHADE,1-t),8)
		field.draw_line(p,tip,Color(ALABASTER if light else ROUGE,1-t),3)
		field._gem(tip+dir*6-Vector2(0,t*16),3,Color(ALABASTER,1-t))


func cast_bar(field, u: Dictionary, box: Rect2) -> void:
	field.draw_rect(box,field.DARK)
	field.draw_rect(box,Color(ROUGE,0.17))
	field._text(box.get_center()+Vector2(0,-2),"%s  %.2f" % [u.cast,u.cast_left],ALABASTER,14)
	field.draw_rect(Rect2(box.position.x,box.end.y-3,box.size.x*(1-u.cast_left/u.cast_time),3),ROUGE)
