extends "res://scenes/wave_trial/effects.gd"
## Keep delays and traveling spells visible even if the player opens the shop.
const Battle = preload("res://scenes/frontline/battle.gd")
const DANGER := Color("ff3846")
var pulses: Array[Dictionary] = []
var telegraphs: Array[Dictionary] = []
var souls: Array = []
var shots: Array = []
var requiem: Array = []
var _opening := false

func sync_opening(sim) -> void:
	_opening = sim.first_wave
	if not _opening: return
	# Render the sweep, delayed circle and Requiem from the current combat
	# step. A display frame may contain zero, one or several such steps.
	spells.clear()
	telegraphs.clear()
	requiem.clear()
	for spell in sim._effects:
		if spell.slot == 3: continue
		if spell.source.team != 0 and not sim.visible_at(0,spell.pos): continue
		match spell.slot:
			0:
				spells.append({"type":"line_sweep","fx":"wave","origin":spell.from,"pos":spell.pos,
					"dir":spell.from.direction_to(spell.dest),"length":spell.from.distance_to(spell.dest),
					"width":spell.radius,"duration":Battle.SPELL_TRAVEL,"t":spell.left})
			1:
				telegraphs.append({"pos":spell.pos,"radius":spell.radius,"t":spell.left,
					"duration":Battle.SEAL_DELAY,"hostile":spell.source.team == 1})
			4:
				requiem.append(spell)
	# Draw homing souls at the actual simulation positions, even during a turn.
	souls.clear()
	for flight in sim.soul_flights:
		if not sim.visible_at(0,flight.pos): continue
		var to: Vector2 = sim._ids[flight.dest].pos
		souls.append([flight.pos-Vector2(0,21),flight.pos.direction_to(to)])
	shots = bolts.filter(func(shot): return shot.style != "")
	bolts = bolts.filter(func(shot): return shot.style == "")
	queue_redraw()

func clear_all() -> void:
	reset()
	telegraphs.clear()
	pulses.clear()
	souls.clear()
	shots.clear()
	requiem.clear()
	_opening = false
	queue_redraw()

func cue(kind: String, pos: Vector2, dest: Vector2, amount: float) -> void:
	match kind:
		"wave", "projectile":
			if _opening and kind == "wave":
				burst("hit",pos,dest,amount)
				return
			spells.append({"type":"line_sweep" if kind == "wave" else "projectile",
				"fx":kind,"origin":pos,"pos":pos,"dir":pos.direction_to(dest),
				"length":pos.distance_to(dest),"width":amount,"radius":amount,
				"duration":Battle.SPELL_TRAVEL,"t":Battle.SPELL_TRAVEL})
			burst(kind,pos,dest,amount)
		"seal_aim", "enemy_seal_aim":
			# actors.gd draws the live warning, so a cancelled wind-up leaves no decal.
			return
		"blade", "plume":
			if _opening and kind == "blade": return
			pulses.append({"kind":kind, "pos":pos, "end":dest, "t":amount, "duration":amount})
			queue_redraw()
		"seal", "enemy_seal":
			if _opening: return
			var hostile := kind=="enemy_seal"
			var delay := Battle.SEAL_DELAY
			telegraphs.append({"pos":pos,"radius":maxf(1.0,amount),"t":delay,"duration":delay,"hostile":hostile})
			queue_redraw()
		"burst", "enemy_burst":
			var hostile := kind=="enemy_burst"
			# Clear a pending warning on the exact hit frame, even at low FPS.
			for i in telegraphs.size():
				if telegraphs[i].hostile == hostile and telegraphs[i].pos == pos:
					telegraphs.remove_at(i)
					break
			burst("boss" if hostile else "seal",pos,dest,amount)
		"gale", "nova", "deny", "stomp", "soul_arrive":
			var duration := 0.75 if kind == "deny" else (0.6 if kind == "nova" else 0.32)
			if _opening and kind == "gale": duration = 0.43
			pulses.append({"kind":kind,"pos":pos,"radius":amount,"t":duration,"duration":duration})
			queue_redraw()
		"level": burst("buff",pos,dest,amount)
		_: burst(kind,pos,dest,amount)

func _process(delta: float) -> void:
	delta = minf(delta,0.15) # Match main.gd's simulation catch-up limit.
	if not _opening: _advance_indicators(delta)
	for i in range(pulses.size()-1,-1,-1):
		pulses[i].t -= delta
		if pulses[i].t <= 0: pulses.remove_at(i)
		queue_redraw()
	super(delta)

func _advance_indicators(delta: float) -> void:
	for i in range(spells.size()-1,-1,-1):
		var e: Dictionary = spells[i]
		e.t -= delta
		e.pos = e.origin + e.dir*e.length*(1.0-e.t/e.duration)
		if e.t <= 0: spells.remove_at(i)
	for i in range(telegraphs.size()-1,-1,-1):
		var mark := telegraphs[i]
		mark.t -= delta
		if mark.t <= 0: telegraphs.remove_at(i)
		queue_redraw()

func _draw() -> void:
	for ray in requiem: _requiem(ray)
	for soul in souls: _orb(soul[0],soul[1],Color("8bf9d9"),3)
	for shot in shots:
		_orb(shot.pos,shot.dir,Color("ff4938") if shot.style=="wind_hunter" else Color("ffb436"),5)
	for fx in pulses:
		var p: Vector2 = fx.pos
		var t: float = 1.0 - fx.t/fx.duration
		if fx.kind == "soul_arrive":
			draw_circle(p,4+t*18,Color("8bf9d9",1-t),false,2)
		elif fx.kind == "stomp":
			_impact(p,t,fx.radius,Color("ffc974"),Color("b86437"))
		elif fx.kind == "deny":
			p.y -= 34 + 32*t
			draw_line(p+Vector2(0,4),p-Vector2(0,10),Color(INK,1-t),8)
			draw_line(p+Vector2(0,4),p-Vector2(0,10),Color(EMBER,1-t),4)
			draw_circle(p+Vector2(0,11),3,Color(EMBER,1-t))
		elif fx.kind == "nova":
			var extent: float = fx.radius * (1.0-pow(1.0-t,3))
			if _opening:
				draw_circle(p,extent,Color("4d122b",(1-t)*0.22))
				draw_circle(p,extent,Color("ff6144",1-t),false,3.0)
				draw_circle(p,extent*0.92,Color("ffdf8e",1-t),false,1.5)
			else:
				draw_circle(p,extent,Color(MINT,(1-t)*0.09))
				draw_circle(p,extent,Color("70e6fc",1-t),false,2.0)
		elif _opening and fx.kind == "gale":
			_raze(p,t,fx.radius)
		elif fx.kind in ["blade","plume"]:
			var axis: Vector2 = p.direction_to(fx.end)
			var tip: Vector2 = p.lerp(fx.end,t)
			var width := 5.0
			var tail := 31.0
			var tint := Color("34dbc3")
			if fx.kind == "plume":
				width = 3.0
				tail = 13.0
				tip.y -= sin(t*PI)*18.0
				tint = Color("ffd377")
			var side := axis.orthogonal() * width
			var wing := tip - axis * 12.0
			var shape := PackedVector2Array([tip, wing+side, tip-axis*tail, wing-side])
			draw_line(tip,tip-axis*tail,Color("213653",0.6),9)
			draw_colored_polygon(shape,tint)
			draw_line(tip,tip-axis*16,Color("f2fffe"),2)
		else:
			_impact(p,t,fx.radius,MINT,Color("5b47b8"))
			for i in 6:
				var offset: Vector2 = Vector2.from_angle(i*TAU/6 + t*0.5) * fx.radius * 0.68
				draw_line(p+offset,p+offset-Vector2(0,(1-t)*44),Color(MINT,1-t),3.0)
	for mark in telegraphs:
		var at: Vector2 = mark.pos
		var remaining: float = mark.t/mark.duration
		if mark.hostile:
			_danger(at,mark.radius,1.0-remaining)
			continue
		draw_circle(at,mark.radius,Color("ffce383b"))
		draw_circle(at,mark.radius,EMBER,false,2.0)
		draw_circle(at,mark.radius*remaining,Color("fff9bd"),false,2.0)
	super()

func _raze(p: Vector2, t: float, radius: float) -> void:
	# Leave the centre readable. The perimeter always marks the tested area.
	var fade := 1.0 - smoothstep(0.26,1.0,t)
	var dark := Color("260e25",fade)
	var ember := Color("fb4531",fade)
	var hot := Color("ffd479",fade)
	draw_circle(p,radius,Color("420b22",0.24*fade))
	draw_circle(p,radius,Color("300f26",0.9*fade),false,5.0)
	draw_circle(p,radius,ember,false,2.0)
	for j in 10:
		var angle := (j+0.25)*TAU/10
		var out := Vector2.from_angle(angle)
		var base := (p+out*radius*(0.60+0.20*sin(j*4.1))).round()
		var split := (p+out.rotated(0.19)*radius*0.33).round()
		var crack := PackedVector2Array([(p+out*10).round(),split,base,(p+out*radius).round()])
		draw_polyline(crack,dark,5.0)
		draw_polyline(crack,ember,1.75)
		var h := (15.0+21.0*absf(sin(j*2.35))) * (1.0-t*t)
		if h < 1.0: continue
		var tip := (base+Vector2(7.0*sin(j),-h)).round()
		var foot := Vector2(6,0)
		draw_colored_polygon(PackedVector2Array([base-foot,tip,base+foot]),dark)
		draw_line(base+Vector2(2,0),tip,ember,3.0)
		draw_line(base,base.lerp(tip,0.4),hot,2.0)
		draw_rect(Rect2((tip+Vector2(3*sin(j),-t*55)).round(),Vector2(3,4)),hot)
	draw_circle(p,radius*minf(1.0,t*3.0),Color("fff3ae",1.0-smoothstep(0.05,0.35,t)),false,2.0)

func _requiem(ray: Dictionary) -> void:
	var dir: Vector2 = ray.from.direction_to(ray.dest)
	var tip: Vector2 = ray.pos
	var length := minf(55.0,tip.distance_to(ray.from))
	if length < 1.0: return
	var side := dir.orthogonal()
	var tail := tip-dir*length
	var wing := tip-dir*minf(length*0.4,14.0)
	draw_line(tail,tip,Color("37172fcc"),9)
	draw_colored_polygon(PackedVector2Array([tip,wing+side*9,tail,wing-side*9]),Color("e2312b"))
	draw_line(tip,tail.lerp(tip,0.3),Color("ffac42"),3)
	draw_rect(Rect2((tip-dir*7-Vector2(2,2)).round(),Vector2(4,4)),Color("fff5ca"))

func _orb(p: Vector2, dir: Vector2, hue: Color, size: int) -> void:
	var side := dir.orthogonal()*size
	draw_circle(p,size*2,Color(hue,0.3))
	draw_line(p,p-dir*18,INK,size+2)
	draw_colored_polygon(PackedVector2Array([p+dir*size,p+side,p-dir*19,p-side]),hue)
	draw_rect(Rect2(p.round()-Vector2(2,2),Vector2(4,4)),Color("fffde3"))

func _wave(p: Vector2, dest: Vector2, t: float, width: float) -> void:
	width = lerpf(width,Battle.Skills.WAVE_END,t)
	var forward := p.direction_to(dest)
	var front := p.lerp(dest,t)
	var fade := 1.0 - smoothstep(0.86,1.0,t)
	var ridge := PackedVector2Array()
	for i in range(-10,11):
		var f := i/10.0
		var tip := front + forward.orthogonal()*width*f - forward*16*f*f
		var length_px := 16 + 14*sin(i*1.5 - 32*t) + 31*(1.0-absf(f))
		var tail := tip - forward*length_px
		draw_line(tip,tail,Color("ff4325",0.68*fade),6.0)
		draw_line(tip,tip.lerp(tail,0.54),Color(EMBER,0.86*fade),4.0)
		if i%2 == 0: draw_rect(Rect2(tail.round() - forward*6,Vector2(3,3)),Color(EMBER,fade))
		ridge.append(tip.round())
	draw_polyline(ridge,Color("ff6622",0.35*fade),18.0)
	draw_polyline(ridge,Color(EMBER,fade),9.0)
	draw_polyline(ridge,Color("fffbd8",fade),4.0)


func _danger(at: Vector2, radius: float, progress: float) -> void:
	# The fixed perimeter is the hitbox. The inner ring reaches it on impact.
	draw_circle(at,radius,Color(DANGER,0.14+0.17*progress))
	draw_circle(at,radius,Color("571831"),false,5.0)
	draw_circle(at,radius,DANGER,false,3.0)
	draw_circle(at,maxf(1.0,radius*progress),Color("ffdfb7"),false,2.0)
	for i in 4:
		var out := Vector2.from_angle(i*PI*0.5)
		var side := out.orthogonal()*5.0
		var tip := at + out*radius
		var back := tip + out*(12.0-6.0*progress)
		var chevron := PackedVector2Array([back-side,tip,back+side])
		draw_polyline(chevron,Color("571831"),6.0)
		draw_polyline(chevron,DANGER,3.0)
