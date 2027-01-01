extends RefCounted

const Core = preload("res://combat/core.gd")
## Shared 60 Hz resolution for hero orders. The player and AI supply targets;
## neither the caller nor the actor's identity selects a timing implementation.
const Build = preload("res://scenes/hunt/loadout.gd")
const B = Build.Book
const S = Build.Skills
const EPS := 0.00001


static func face(u: Dictionary, direction: Vector2, dt: float) -> bool:
	if direction.is_zero_approx(): return true
	var angle: float = u.dir.angle_to(direction)
	var limit: float = u.build.base.turn_rate*dt if u.has("build") else PI
	if u.has("turn_rate"): limit = u.turn_rate*dt
	if absf(angle) <= limit+EPS:
		u.dir = direction.normalized()
		return true
	u.dir = u.dir.rotated(clampf(angle,-limit,limit))
	return false


static func tick_skills(u: Dictionary, dt: float) -> void:
	Core.tick_cooldowns(u.cd, dt)
	if u.stacks>0:
		u.stack_left = maxf(0.0,u.stack_left-dt)
		if u.stack_left<=EPS:
			u.stacks = 0
			u.build.set_embers(0)


static func price(run: Build, action: int, rank: int) -> int:
	if action==B.THUNDER and run.stats.scepter: return S.SCEPTER_COST[rank-1]
	return run.skill_rows[action].cost[rank-1]


static func reach(run: Build, action: int) -> float:
	if action==B.THUNDER and run.stats.scepter: return S.SCEPTER_REACH
	return run.skill_rows[action].reach


static func begin(b, u: Dictionary, slot: int, action: int, point: Vector2, target_id: int) -> void:
	var row: Dictionary = u.build.skill_rows[action]
	u.cast = b.SPELL_KEYS[slot] if u.id==b.hero.id else row.name
	u.cast_id = target_id if row.target=="enemy" else -1
	u.cast_slot = slot
	u.action = action
	u.cast_time = row.windup
	u.cast_left = row.windup
	u.was_scepter = u.build.stats.scepter
	u.aim = point
	if row.target=="facing": u.aim = u.pos+u.dir*row.reach
	elif row.target=="self": u.aim = u.pos
	u.moving = false
	u.windup = -1.0


# Return true once, on release. Payment, cooldown, passive stacks and
# delayed effects are committed together. Cancelled casts create none.
static func cast_step(b, u: Dictionary, dt: float) -> bool:
	var slot: int = u.cast_slot
	var action: int = u.action
	var run: Build = u.build
	var player: bool = u.id==b.hero.id
	var victim: Dictionary = {}
	# -1 is ground/no target. A squad member's own action context can
	# represent a hero with ID 0 or any of the other (negative) party IDs.
	if u.cast_id!=-1:
		victim = b.hero if u.cast_id==b.hero.id else b.enemy(u.cast_id)
		if victim.is_empty() or not b.sees(u,victim) or victim.get("item_invulnerable",false):
			b._cancel(u)
			return false
		u.aim = victim.pos
	if u.stun>0 or u.get("item_silence",0.0)>0 or (run.free_build and run.slots[slot]!=action):
		b._cancel(u)
		return false
	if not Core.advance_cast(u, dt, EPS, true): return false
	var rank: int = run.ranks[slot]
	if rank<=0:
		b._cancel(u)
		return false
	var cost: int = b.cost(slot) if player else price(run,action,rank)
	var blocked: bool = action==B.THUNDER and (u.was_scepter!=run.stats.scepter or (not run.stats.scepter and victim.get("immune",0.0)>0))
	if not Core.can_pay(u, cost) or blocked or (player and b._mobility_spell(slot) and u.get("item_root",0.0)>0):
		b._cancel(u)
		return false
	b.combat_core.release(u, u.cd, slot, cost, run.skill_rows[action].cd[rank-1])
	if player: b.cue.emit("cast_"+u.cast,u.pos,u.aim,0.0)
	else: b.item_effects.on_threat(b,u)
	b.magic.release(b,u,action,victim)
	b._cancel(u)
	u.recovery = run.base.backswing
	if player: b.item_effects.on_cast(b,slot)
	return true


static func damage(rng: RandomNumberGenerator, profile: Dictionary, average: float) -> float:
	return Core.roll_damage(rng, profile, average)


static func attack(b, u: Dictionary, target: Dictionary, dt: float) -> void:
	if u.get("attack_id",-1)!=target.id:
		u.attack_id = target.id
		u.windup = -1.0
	if not face(u,u.pos.direction_to(target.pos),dt) or u.timer>EPS: return
	var is_hero := u.has("build")
	var stats: Dictionary = u.build.stats if is_hero else u
	var speed: float = u.get("item_attack_speed",1.0)
	var point: float = stats.attack_point
	if not Core.attack(u, dt, point, stats.period, 1.0-Core.TICK_EPS, true, speed): return
	u.released_at = b.clock
	var roll: Dictionary = u.build.profile.roll if is_hero else u.roll
	var amount := damage(b.roll,roll,stats.dmg)
	if u.get("weak_until",0.0)>b.clock: amount *= S.NOVA_DAMAGE_FACTOR
	var projectile: float = u.build.base.projectile_speed*S.SCALE if is_hero else u.projectile_speed
	if projectile>0:
		b._shoot(u,target,amount,projectile)
		var bolt: Dictionary = b.bolts.back()
		bolt.launched = b.clock
		if is_hero and u.build.profile.has("bolt"): bolt.style = u.build.profile.bolt
	elif u.id==b.hero.id:
		b._hit(target,amount,false)
		b.cue.emit("swing",u.pos,target.pos,0.0)
	else:
		b._hurt(amount,u.name+"普攻",false)
		u.recovery = u.get("hit_recovery",0.0)
	if u.id==b.hero.id:
		b.shots += 1
		if projectile>0: b.cue.emit(u.build.profile.get("sound","bolt"),u.pos,u.dir,0.0)
