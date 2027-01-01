extends "res://scenes/hunt/battle.gd"

const A = preload("res://scenes/hunt/classic/arsenal.gd")
const Encounters683 = preload("res://scenes/hunt/classic/encounters.gd")
const OPEN := Profiles.OPEN
var preview := false
var training := 0
## The opening level-five clearing is a persistent neutral camp. Its pack
## shares aggro locally, independently of ordinary roaming squads.
const STOMP := OPEN.stomp
var camp := {}
var camp_home := Vector2.ZERO
var repopulate_at := INF
var single_stomp := true
var stomps := 0
var camp_gold := 0
var camp_xp := 0


func _init(run, seed_value := 683) -> void:
	super(run,seed_value)
	camp_home = camp.home
	hero.dir = hero.pos.direction_to(squads[0].home)


func _create_squad(p: Vector2, level: int, boss: bool, lineup := "", fixed_camp := false) -> Dictionary:
	var neutral := not boss and ((squads.size()==2 and p==Groups.OPENING[2]) or lineup=="centaurs")
	var pack := super(p,level,boss,"GG" if neutral else lineup,fixed_camp)
	if not neutral: return pack
	camp = pack
	Encounters683.centaurs(pack,roll)
	return pack


func _queue_respawn(group: Dictionary) -> void:
	if group.has("separate_aggro"):
		camp = {}
		repopulate_at = clock+30.0
	else: super(group)


func _schedule() -> void:
	super()
	if clock+EPS>=repopulate_at and hero.pos.distance_to(camp_home)>OPEN.khan.acquire*SCALE:
		_create_squad(camp_home,5,false,"centaurs")
		repopulate_at = INF
	if camp.is_empty(): return
	var beyond := false
	for u: Dictionary in camp.members:
		u.stomp_cd = maxf(0.0,u.stomp_cd-DT)
		if u.pos.distance_to(u.home)>OPEN.guard_distance*SCALE: beyond = true
		if camp.state=="idle" and hero.pos.distance_to(u.pos)<=OPEN[u.kind].acquire*SCALE and sees(u,hero):
			_engage(camp)
	if not camp.active: return
	camp.outside = camp.outside + DT if beyond else 0.0
	if camp.outside+EPS < OPEN.return_time and not hero.get("item_hidden",false): return
	camp.active = false
	camp.state = "return"
	camp.outside = 0.0
	for u: Dictionary in camp.members:
		_cancel(u)
		u.stomp_left = -1.0


func _engage(group: Dictionary) -> void:
	if group.has("separate_aggro") and group.state=="return": return
	super(group)


func _defeated(u: Dictionary, group: Dictionary) -> void:
	if u.has("neutral") and not u.get("dominated",false) and not finishing:
		camp_xp += floori(u.camp_xp*2.5) if u.get("midas",false) else int(u.camp_xp)
		camp_gold += 190 if u.get("midas",false) else int(u.camp_gold)
	super(u,group)


func stun_enemy(u: Dictionary, seconds: float) -> void:
	if not (u.has("neutral") or u.has("hero_id")):
		super(u,seconds)
		return
	Encounters683.interrupt(self,u,seconds)


func _mob_step(u: Dictionary, dt: float) -> void:
	if not u.has("neutral"):
		super(u,dt)
		return
	u.moving = false
	if u.stun>0 or u.get("item_invulnerable",false): return
	var distance: float = u.pos.distance_to(hero.pos)
	var can_cast: bool = u.get("item_silence",0.0)<=0.0 and clock+EPS>=u.next_cast and u.mp>=STOMP.cost
	if u.stomp_left>=0.0:
		if not can_cast:
			_cancel(u)
			u.stomp_left = -1.0
			return
		u.stomp_left -= dt
		u.cast_left = u.stomp_left
		if u.stomp_left<=EPS:
			_cancel(u)
			u.stomp_left = -1.0
			u.stomp_cd = STOMP.cooldown
			Core.spend(u, STOMP.cost)
			stomps += 1
			cue.emit("earth",u.pos,hero.pos,STOMP.radius*SCALE)
			if distance <= STOMP.radius*SCALE and hero.immune<=0 and not hero.get("item_cyclone",false):
				stop()
				Core.extend_status(hero, "stun", STOMP.hero_stun)
				_hurt(STOMP.damage,"战争践踏",true)
		return
	if u.kind=="khan" and single_stomp and can_cast and u.stomp_cd<=EPS and hero.immune<=0 \
			and distance <= STOMP.radius*SCALE and sees(u,hero):
		u.windup = -1.0
		u.cast = "战争践踏"
		u.cast_time = STOMP.windup
		u.cast_left = STOMP.windup
		u.stomp_left = STOMP.windup
		cue.emit("warn",u.pos,u.pos,STOMP.windup)
		item_effects.on_threat(self,u)
		return
	# Hunt separates footprints at 46 px. Count attack reach from the
	# footprint edge so that separation never prevents a melee hit.
	if distance > u.range+26.0 or is_blocked(u.pos,hero.pos):
		u.windup = -1.0
		_walk(u,hero.pos,u.speed,dt)
	elif not u.get("item_disarm",false):
		u.dir = u.pos.direction_to(hero.pos)
		Combat.attack(self,u,hero,dt)
