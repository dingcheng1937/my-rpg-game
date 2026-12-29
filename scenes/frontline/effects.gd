extends "res://scenes/wave_trial/effects.gd"
## Keep delays and traveling spells visible even if the player opens the shop.
const Battle = preload("res://scenes/frontline/battle.gd")
const DANGER := Color("ff3846")
var pulses: Array[Dictionary] = []
var telegraphs: Array[Dictionary] = []

func clear_all() -> void:
	reset()
	telegraphs.clear()
	pulses.clear()

func cue(kind: String, pos: Vector2, dest: Vector2, amount: float) -> void:
	match kind:
		"wave", "projectile":
			spells.append({"type":"line_sweep" if kind == "wave" else "projectile",
				"fx":kind,"origin":pos,"pos":pos,"dir":pos.direction_to(dest),
				"length":pos.distance_to(dest),"width":amount,"radius":amount,
				"duration":Battle.SPELL_TRAVEL,"t":Battle.SPELL_TRAVEL})
			burst(kind,pos,dest,amount)
		"seal_aim", "enemy_seal_aim":
			# actors.gd draws the live warning, so a cancelled wind-up leaves no decal.
			return
		"blade", "plume":
			pulses.append({"kind":kind, "pos":pos, "end":dest, "t":amount, "duration":amount})
			queue_redraw()
		"seal", "enemy_seal":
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
		"gale", "nova", "deny":
			var duration := 0.75 if kind == "deny" else (0.6 if kind == "nova" else 0.32)
			pulses.append({"kind":kind,"pos":pos,"radius":amount,"t":duration,"duration":duration})
			queue_redraw()
		"level": burst("buff",pos,dest,amount)
		_: burst(kind,pos,dest,amount)

func _process(delta: float) -> void:
	delta = minf(delta,0.15) # Match main.gd's simulation catch-up limit.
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
	for i in range(pulses.size()-1,-1,-1):
		pulses[i].t -= delta
		if pulses[i].t <= 0: pulses.remove_at(i)
		queue_redraw()
	super(delta)

func _draw() -> void:
	for fx in pulses:
		var p: Vector2 = fx.pos
		var t: float = 1.0 - fx.t/fx.duration
		if fx.kind == "deny":
			p.y -= 34 + 32*t
			draw_line(p+Vector2(0,4),p-Vector2(0,10),Color(INK,1-t),8)
			draw_line(p+Vector2(0,4),p-Vector2(0,10),Color(EMBER,1-t),4)
			draw_circle(p+Vector2(0,11),3,Color(EMBER,1-t))
		elif fx.kind == "nova":
			var extent: float = fx.radius * (1.0-pow(1.0-t,3))
			draw_circle(p,extent,Color(MINT,(1-t)*0.09))
			draw_circle(p,extent,Color("70e6fc",1-t),false,2.0)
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
