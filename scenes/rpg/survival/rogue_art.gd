extends RefCounted
## The encounter owns timing and hit geometry. Paint its snapshot without
## advancing the clock, consuming the run's RNG or revealing hidden bodies.
const R = preload("res://scenes/rpg/survival/rogue_book.gd")
const RogueAnim = preload("res://scenes/rpg/survival/rogue_anim.gd")
const Creatures = preload("res://scenes/hero_lab/companions.gd")
const Guards = preload("res://scenes/rpg/survival/rogue_guard_sprites.gd")
const BRASS := Color("ffba60")
const CRIMSON := Color("ff6047")
const BOND := Color("ff9666")
const LIME := Color("bcef6d")
const LILAC := Color("ce9cff")
# Authentic DOTA 1 (0.50 px/u) target screen heights in px
const GUARD_SCREEN_PX := {
	"kobold_leader": 39.0, "troll_priest": 42.0,
	"wildkin": 49.0, "satyr_tormenter": 49.0, "black_dragon": 62.0,
}
const CREATURE_SCREEN_PX := {
	"狼": 37.0, "治疗守卫": 36.0, "地狱火": 58.0,
	"地狱熊怪": 51.0, "远古花岗岩傀儡": 58.0,
}


static func character(f, u: Dictionary) -> bool:
	var hero: bool = u.get("hero_id","") in R.CODES or u.get("camp_hero",false)
	if not hero and not u.has("camp_code") and u.kind not in ["wolf","ward","infernal"]: return false
	var p: Vector2 = f._ground_pos(u)
	var marked: bool = u.id>0 and (u.id==f.b.hero.target_id or u.id==f.hover_id)
	var z: float = maxf(1.0, f.scale.x)
	if u.kind in ["centaur_courser","centaur_khan"]:
		var horse := u.duplicate()
		horse.kind = "khan" if u.kind=="centaur_khan" else "outrunner"
		horse.neutral = true
		horse.stomp_left = u.cast_left if u.cast!="" else -1.0
		if z > 1.01:
			var target_px := 53.0 if u.kind == "centaur_khan" else 44.0
			var base_px := 60.0 if u.kind == "centaur_khan" else 48.0
			var ratio := (target_px / z) / base_px
			f.draw_set_transform(p, 0.0, Vector2.ONE * ratio)
			var ok: bool = f.art.character(f, horse, Vector2.ZERO, marked)
			f.draw_set_transform(Vector2.ZERO)
			return ok
		return f.art.character(f,horse,p,marked)
	if hero:
		var code: String = u.get("camp_code", u.get("hero_id", ""))
		var screen_sz := 48.0 if u.id <= 0 else 46.0
		var size := screen_sz / z
		var cast_t := -1.0
		if u.cast != "" and u.cast_time > 0.0:
			cast_t = clampf(1.0 - u.cast_left / u.cast_time, 0.0, 1.0)
		var swing_val: float = clampf(f._poses.get(u.id, {}).get("swing", 0.0) / 0.23, 0.0, 1.0)
		var melee: bool = u.build.melee if u.has("build") else (code in ["Opgh", "U00K", "Ewar", "Ofar"])
		var accent := CRIMSON if code == "Opgh" else (BRASS if code == "Usyl" else BOND)
		RogueAnim.draw_hero(
			f, code, p, u.dir, size, f.b.clock, u.moving,
			u.windup, swing_val, cast_t, u.stun, u.flash, melee, accent, u.id * 1.37
		)
		return true
	var step := sin(f.b.clock*13.0+u.id)
	var pose := ""
	if u.cast!="": pose = "out"
	elif u.windup>0.35 or u.get("swing",0.0)>0 or f._poses.get(u.id,{}).get("swing",0.0)>0.04: pose = "out"
	elif u.moving and absf(step)>0.33: pose = "up"
	var tex: Texture2D
	var size: float
	if u.kind in Guards.SIZES:
		tex = Guards.sprite(u.kind,pose)
		size = (GUARD_SCREEN_PX.get(u.kind, 48.0) / z) if z > 1.01 else float(Guards.SIZES[u.kind])
	else:
		tex = Creatures.sprite(u.name,pose)
		size = (CREATURE_SCREEN_PX.get(u.name, 46.0) / z) if z > 1.01 else float(Creatures.size_for(u.name))
	var tilt := -1 if u.dir.x<0 else 1
	if u.moving: p.y -= absf(step) * (2.0 / z)
	f.draw_set_transform(p,0,Vector2(tilt,1))
	var rect := Rect2(-size*0.5,-size+2.0/z,size,size)
	var color := Color.WHITE
	if u.flash>0: color = Color(1.6,1.5,1.4)
	elif u.stun>0: color = Color("d4d7fa")
	f.draw_texture_rect(tex,rect,false,color)
	f.draw_set_transform(Vector2.ZERO)
	return true


static func aim(f) -> void:
	var a = f.b.current()
	var slot: int = f.aim_slot
	var id: int = a.skill_id(slot)
	if id<0: return
	var p: Vector2 = a.hero.pos
	var point: Vector2 = f.aim_point
	var target: int = f.get_parent().spell_target(point)
	var valid: bool = a.aim_error(slot,point,target).is_empty()
	var tint: Color = f.AQUA if valid else f.ROSE
	var reach: float = a.reach(slot)
	var radius: float = a.radius(slot)
	if id==R.BLINK: point = p.move_toward(point,reach)
	elif valid and a._entry(slot).target in ["unit","enemy","ally"]:
		point = a._recipient(target).pos
		if target<=0: tint = f.FRIEND
	f.draw_circle(p,reach,Color(f.AQUA,0.05))
	f.draw_circle(p,reach,Color(f.AQUA,0.7),false,2)
	if radius>0:
		f.draw_circle(point,radius,Color(tint,0.13))
		f.draw_circle(point,radius,tint,false,2)
	f.draw_dashed_line(p,point,tint,2,7)
	f._ring(point,30,tint)
	f._gem(point,5,tint)


static func _warning(f, u: Dictionary) -> void:
	var t: float = clampf(1.0-u.cast_left/u.cast_time,0,1)
	var tint := LIME if u.special=="heal" else CRIMSON
	var p: Vector2 = u.aim
	var radius: float = u.area
	if u.special in f.b.CampAI.LINES:
		var d: Vector2 = u.origin.direction_to(p)
		var normal := d.orthogonal()*radius
		f.draw_line(u.origin,p,Color(tint,0.23),radius*2)
		for side in [-1,1]:
			f.draw_line(u.origin+normal*side,p+normal*side,tint,2)
			var center: Vector2 = u.origin if side<0 else p
			var ang: float = (d*side).angle()
			f.draw_arc(center,radius,ang-PI/2,ang+PI/2,18,tint,2)
		f.draw_line(u.origin,u.origin.lerp(p,t),tint,3)
		return
	f.draw_circle(p,radius,Color(tint,0.12+0.12*t))
	f.draw_circle(p,radius,Color(tint,0.75),false,2)
	f.draw_arc(p,radius-3,-PI/2,t*TAU-PI/2,48,tint,4)
	if u.channeling: f.draw_circle(p,radius*fposmod(t*4,1.0),Color.WHITE,false,1)
	if u.special in ["ambush","fireball"]: f._reticle(p,15,tint)


static func _barrage(f, e: Dictionary) -> void:
	var p: Vector2 = e.pos
	var radius: float = R.rows()[e.id].radius
	if not f._view.grow(radius).has_point(p): return
	var t: float = f.b.clock-e.start
	var rain: bool = e.id==R.SHRAPNEL
	var tint := BRASS if rain else LIME
	var progress := clampf(t/(1.2 if rain else 0.5),0,1)
	f.draw_circle(p,radius,Color(tint,0.09))
	f.draw_circle(p,radius,Color(tint,0.48),false,1.5)
	if progress<1:
		f.draw_arc(p,radius,-PI/2,TAU*progress-PI/2,60,tint,3)
		f._reticle(p,8+(1.0-progress)*18,tint)
		if not rain:
			var meteor := p+Vector2(78,-200)*(1.0-progress)
			f.draw_line(meteor,meteor+Vector2(16,-40),Color(tint,0.54),13)
			f._gem(meteor,14,tint)
		return
	f.draw_arc(p,radius,-PI/2,TAU*clampf((e.until-f.b.clock)/10.0,0,1)-PI/2,60,tint,2)
	for i in 14:
		var cycle: float = t*1.8+i*0.37
		var strike := p+Vector2.from_angle(2.4*i+floorf(cycle))*radius*sqrt((i+0.33)/14)
		var life := fposmod(cycle,1.0)
		if life<0.85:
			var tip := strike+Vector2(9,-60)*(0.85-life)
			f.draw_line(tip,tip+Vector2(2,-10),Color(tint,life),2)
		else: f._gem(strike,4,tint)


static func _tracked(f, e: Dictionary) -> void:
	var unit: Dictionary = f.b.members.get(e.target,{}) if e.target<=0 else f.b.enemy(e.target)
	if unit.is_empty() or (e.target>0 and not f.b.visible_at(unit.pos)): return
	var p: Vector2 = unit.pos
	var now: float = f.b.clock
	if e.id==R.SHELL:
		var radius: float = R.rows()[R.SHELL].radius
		f.draw_circle(p,radius,Color(LILAC,0.1))
		for i in 3:
			var angle := now*4+i*TAU/3
			f.draw_arc(p,radius,angle-1.5,angle,15,LILAC,2)
			f._gem(p+Vector2.from_angle(angle)*radius,4,LILAC)
	elif e.id==R.WORD:
		var tint := LIME if e.target<=0 else CRIMSON
		for i in 3: f._gem(p+Vector2(cos(now*3+i*2.1)*23,-fposmod(now+i/3.0,1)*47),3,tint)
	elif e.id in [R.ARC,R.CASK,R.STORM,R.ASSASSINATE]:
		var t := clampf((now-e.start)/maxf(0.001,e.at-e.start),0.0,1.0)
		var tint: Color = f.AQUA if e.id in [R.ARC,R.STORM] else BRASS
		var tip: Vector2 = e.from.lerp(p,t)+Vector2.UP*26
		if e.id==R.CASK: tip.y -= sin(t*PI)*44
		f.draw_line(tip,tip+p.direction_to(e.from)*18,Color(tint,0.6),3)
		f._gem(tip,6,tint)


static func ground(f) -> void:
	for u: Dictionary in f._units:
		if u.has("camp_code") and u.cast!="" and u.cast_time>0: _warning(f,u)
		if u.id>0: continue
		var buffs: Dictionary = u.get("boons",{})
		if buffs.has(R.CALL): f._ring(u.pos,38,CRIMSON)
		if buffs.has(R.GRAVE) or buffs.has(R.ANGEL):
			var tint := LILAC if buffs.has(R.GRAVE) else BRASS
			f.draw_circle(u.pos+Vector2.UP*26,35,Color(tint,0.22))
			f.draw_circle(u.pos+Vector2.UP*26,35,tint,false,2)
	for e: Dictionary in f.b.rogue_magic.events:
		if e.id in [R.OFFERING,R.SHRAPNEL]: _barrage(f,e)
		else: _tracked(f,e)


static func links(f) -> void:
	# In dense groups the entire link fits under the two sprites. Draw
	# a low, shallow arc across their feet, below health and cast bars.
	for link: Dictionary in f.b.rogue_magic.bonds:
		var last := Vector2.INF
		for id in link.ids:
			var u: Dictionary = f.b.enemy(id)
			if u.is_empty() or not f.b.visible_at(u.pos): continue
			var anchor: Vector2 = u.pos+Vector2.UP*6
			if last.is_finite():
				var mid := last.lerp(anchor,0.5)+Vector2.DOWN*10
				for end in [last,anchor]:
					f.draw_line(mid,end,Color(f.DARK,0.86),4)
					f.draw_dashed_line(mid,end,BOND,2,6)
			f._gem(anchor,6,f.DARK)
			f._gem(anchor,4,BOND)
			last = anchor
