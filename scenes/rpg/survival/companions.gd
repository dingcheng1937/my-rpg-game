extends RefCounted
## Temporary bodies have their own feet, attack cycle and orders. They never
## own a hero build. Only their damage credit refers back to a party member.
const Core = preload("res://combat/core.gd")
const Combat = preload("res://scenes/hunt/combat.gd")
const TITLES := {"illusion":"幻象","melee":"战士","archer":"射手","tamed":"驯兽",
	"wolf":"狼","ward":"治疗守卫","infernal":"地狱火"}
const Allies = preload("res://scenes/rpg/survival/rogue_allies.gd")
const ACTIONS := ["move","attack_move","attack","guard","stance","stop"]


static func make(b, owner, index: int, kind: String, power: float, duration: float) -> Dictionary:
	var h: Dictionary = owner.hero
	var facing := Vector2.from_angle((index-b.MAX_MEMBERS+1)*2.4)
	var pos: Vector2 = _spawn(b,h.pos,facing)
	var s: Dictionary = b._actor(-index-1,kind,pos)
	var ranged: bool = kind=="archer" or (kind=="illusion" and not h.build.melee)
	var life := 240.0 if ranged else 360.0
	if kind=="illusion": life = h.max_hp*0.40
	s.merge({"party_index":index,"owner_index":h.party_index,"name":TITLES[kind],
		"temporary":true,"until":b.clock+duration,"duration":duration,"power":power,
		"hp":life,"max_hp":life,"immune":0.0,"swing":0.0,"range":162.0 if ranged else 58.0,
		"ranged":ranged,"attack_point":0.25 if ranged else 0.30,"turn_rate":18.0,
		"order":"idle","target_id":-1,"goal":pos,"hold":false,"stopped":false,
		"strict_stop":false,
		"orders":0,"attacks":0,"dealt":0.0,"taken":0.0})
	s.dir = h.dir
	return s


static func _spawn(b, origin: Vector2, facing: Vector2) -> Vector2:
	var units: Array = b.command_units()
	for ring in range(1,5):
		for i in 12:
			var point := origin+facing.rotated(TAU*i/12)*ring*72
			if not point.is_equal_approx(b._outside(point,origin)): continue
			if b.Groups.spaced(point,units,65.0): return point
	return b._outside(origin+facing*48,origin)


static func command(b, s: Dictionary, action: String, point: Vector2, target: int) -> void:
	if not (action=="attack" and target==s.target_id): s.windup = -1.0
	s.hold = action in ["guard","stance"]
	s.strict_stop = action=="stance" # H: strict stop; guard keeps in-range auto-attack.
	s.stopped = action in ["stop","stance"]
	s.moving = false
	s.target_id = target if action=="attack" else -1
	s.order = "idle" if s.hold or s.stopped else action
	s.goal = b._outside(point,s.pos) if action in ["move","attack_move"] else s.pos


static func wound(b, s: Dictionary, amount: float, source: Dictionary) -> void:
	if s.hp<=0: return
	if s.get("squad_armor",0)>0: amount *= Core.armor_multiplier(s.squad_armor)
	if Allies.active(s,Allies.R.GRAVE,b.clock): amount = minf(amount,maxf(0,s.hp-1.0))
	s.taken += b.combat_core.damage(s,amount)
	s.flash = 0.16
	b.cue.emit("hurt",s.pos,s.pos,amount)
	if s.hold or s.stopped or s.order!="idle" or source.is_empty(): return
	if s.hp>0 and source.hp>0 and b.visible_at(source.pos) and b.command_queue.plans_for(s.party_index).is_empty():
		s.target_id = source.id
		s.order = "attack"


static func damage(b, s: Dictionary, u: Dictionary, amount: float) -> void:
	if u.hp<=0 or u.get("item_invulnerable",false): return
	var owner = b.actors[s.owner_index]
	s.dealt += owner.deal(u,amount,"physical")


static func _fire(b, s: Dictionary, u: Dictionary, dt: float) -> void:
	if not Combat.face(s,s.pos.direction_to(u.pos),dt) or s.timer>b.EPS: return
	var owner = b.actors[s.owner_index]
	var rate := 1.2 if 154 in owner.loadout.gear else 1.0
	rate += s.get("squad_ias",0)*0.01
	if not Core.attack(s,dt,s.attack_point/rate,s.get("period",1.15)/rate,1.0-Core.TICK_EPS,true): return
	s.swing = 0.2
	s.attacks += 1
	s.released_at = b.clock
	var factor := 1.0
	if owner.item_effects._sharing: factor += 0.1
	if 152 in owner.loadout.gear: factor += 0.15
	if owner.loadout.drum_buff > 0: factor += 0.1
	if s.ranged:
		b._shoot(s,u,s.power*factor,450.0)
		b.cue.emit("arrow",s.pos,s.dir,0.0)
	else:
		damage(b,s,u,s.power*factor)
		b.cue.emit("swing",s.pos,u.pos,28.0)


static func waypoint(b, s: Dictionary, goal: Vector2) -> Vector2:
	# Pass a held frontliner and keep scouts from pushing their owners.
	# Steer to the nearer side before the separation pass.
	var from: Vector2 = s.pos
	var nearest := 78.0
	var waypoint := goal
	for other in b.command_units():
		if other.id==s.id or other.hp<=0 or other.order!="idle": continue
		if not other.hold and not s.get("temporary",false) and not other.get("temporary",false): continue
		var p: Vector2 = other.pos
		var distance := p.distance_to(from)
		if distance>=nearest or (p-from).dot(goal-from)<=0 or goal.distance_to(p)<34: continue
		if Geometry2D.get_closest_point_to_segment(p,from,goal).distance_to(p)>=35.0: continue
		var d := p.direction_to(from)
		var sign_turn := -1.0 if d.angle_to(goal-p)<0 else 1.0
		var turn := d.rotated(sign_turn*0.65)
		var candidate := p+turn*41
		if not candidate.is_equal_approx(b._outside(candidate,from)): continue
		waypoint = candidate
		nearest = distance
	return waypoint


static func step(b, s: Dictionary, dt: float) -> void:
	if s.hp<=0: return
	b._tick_actor(s,dt)
	s.swing = maxf(0,s.swing-dt)
	s.moving = false
	if s.strict_stop or s.stopped or s.stun>0:
		s.stopped = false
		s.windup = -1.0
		return
	var speed: float = s.get("speed",135)*(1.0+s.get("squad_speed",0.0))
	if s.kind=="ward":
		if s.order=="move":
			var wp: Vector2 = s.goal if b.rogue else waypoint(b,s,s.goal)
			b._walk(s,wp,speed,dt)
			if s.pos.distance_to(s.goal)<0.05: s.order = "idle"
		return
	var foe: Dictionary = b.enemy(s.target_id)
	if foe.is_empty() or foe.hp<=0 or not b.visible_at(foe.pos) or foe.get("item_invulnerable",false):
		s.target_id = -1
		s.windup = -1.0
		if s.order=="attack": s.order = "idle"
		foe = {}
	if s.order!="move" and foe.is_empty():
		foe = b.march_target(s,s.order=="attack_move")
		s.target_id = foe.get("id",-1)
	if not foe.is_empty():
		if s.pos.distance_to(foe.pos)<=s.range and not b.is_blocked(s.pos,foe.pos):
			_fire(b,s,foe,dt)
			return
		s.windup = -1.0
		if s.order in ["attack","attack_move"]:
			var wp: Vector2 = foe.pos if b.rogue else waypoint(b,s,foe.pos)
			b._walk(s,wp,speed,dt)
			return
		s.target_id = -1
	if s.order in ["move","attack_move"]:
		var wp2: Vector2 = s.goal if b.rogue else waypoint(b,s,s.goal)
		b._walk(s,wp2,speed,dt)
		if s.pos.distance_to(s.goal)<0.05: s.order = "idle"
