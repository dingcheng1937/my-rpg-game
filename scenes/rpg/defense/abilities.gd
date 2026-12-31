extends "res://scenes/rpg/hunt_battle.gd"
## Defense-only orders. The party queue calls can_command_for before replacing
## a paused plan and command_for again when the original actor can execute it.
const POST_RANGE := 120.0
const GUARD_RADIUS := 190.0
const SCOUT_SECONDS := 6.0
const MANA_DELAY := 6.0
const GUARD_ORDER := {
	"name":"驻防", "icon":preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Guard.png"),
	"target":"ground", "reach":POST_RANGE, "radius":GUARD_RADIUS, "windup":0.0,
	"cost":[0], "cd":[0.0], "power":[0],
	"desc":"指定据点附近的驻防点。优先拦截圈内攻城兵，离圈后归位。移动或停止可解除。",
}

var fire_pos := SPAWN + Vector2(-100,0)
var scout_pos := Vector2.INF
var scout_until := 0.0
var economy


class ScoutVision extends PartyVision:
	# Use the same sight radius and mask as a living member. Never add a fake
	# member to the simulation, selection, or the list of enemy targets.
	func update(b) -> void:
		var old: Vector2 = eyes.get("scout",Vector2.INF)
		eyes.erase("scout")
		super(b)
		if b.clock < b.scout_until:
			eyes.scout = b.scout_pos
			if b.scout_pos != old: _reveal(b.scout_pos,SIGHT)
		elif old != Vector2.INF:
			_dirty = true


class CastView extends View:
	func stun_enemy(u: Dictionary, seconds: float) -> void:
		world.stun_enemy(u,seconds)


class DefenseMagic extends PartyMagic:
	# Seal impacts are resolved after release against the current positions.
	# Use the original owner for damage, even if the player has switched heroes.
	func _impact(b, h: Dictionary, v: Dictionary, damage: float, _label: String,
			pure := false, stun := 0.0, _dying := false) -> void:
		if v.get("item_cyclone",false) or v.get("item_invulnerable",false): return
		var hit: float = b.strike(h,v,damage,"pure" if pure else "magic")
		if stun > 0 and hit > 0 and v.hp > 0: b.stun_enemy(v,stun)


func _init(kind := "defense", count := 3, seed_value := 18) -> void:
	super(kind,count,seed_value)
	magic = DefenseMagic.new()
	magic.effects = effects
	exploration = ScoutVision.new()
	exploration.init_fog()
	exploration.update(self)
	for h in party:
		h.guarding = false
		h.guard_pos = fire_pos
		h.recover_at = 0.0
		h.cast_slot = 0


func _build(index: int, seed_value: int):
	var run = super(index,seed_value)
	if run.hero_id != Profiles.GUARD:
		var action := Book.VAULT if run.hero_id == Profiles.RANGER else Book.SEAL
		run.known[action] = 1
		run.slots[1] = action
		run.sync_skills()
		# The shared skill table belongs to all modes.
		var row: Dictionary = run.skill_rows[action].duplicate()
		if action == Book.VAULT:
			row.desc = "跳至落点，震晕起点周围敌人 0.7 秒，重置普攻。起点保留 6 秒视野。"
		else:
			row.desc = "在目标位置布阵，出手 0.5 秒后造成魔法伤害并眩晕 1.6 秒。"
		run.skill_rows[action] = row
	return run


func _entry(i: int) -> Dictionary:
	if i == 1 and hero.hero_id == Profiles.GUARD: return GUARD_ORDER
	return super(i)


func reach(i: int) -> float:
	if i == 1 and hero.hero_id == Profiles.GUARD: return POST_RANGE
	return super(i)


func visible_at(p: Vector2) -> bool:
	return super(p) or (clock < scout_until and scout_pos.distance_to(p) <= Exploration.SIGHT)


func ability_point(h: Dictionary, point: Vector2) -> Vector2:
	if h.hero_id == Profiles.GUARD: return point
	var limit := Combat.reach(h.build,h.build.slots[1])
	return h.pos.move_toward(point,limit)


func _valid_ability(h: Dictionary, point: Vector2) -> bool:
	if not point.is_finite() or h.cd[1] > EPS: return false
	if h.hero_id == Profiles.GUARD:
		return fire_pos.distance_to(point) <= POST_RANGE and point.is_equal_approx(_outside(point,fire_pos))
	var action: int = h.build.slots[1]
	if not Core.can_pay(h, Combat.price(h.build,action,1)): return false
	if h.pos.distance_to(point) > Combat.reach(h.build,action)+0.001: return false
	if action == Book.VAULT:
		return h.get("item_root",0.0) <= 0 and not point.is_equal_approx(h.pos) and point.is_equal_approx(_outside(point,h.pos))
	return point == point.clamp(FIELD_MARGIN,WORLD_SIZE-FIELD_MARGIN)


func can_command_for(h: Dictionary, action: String, point: Vector2, victim: int) -> bool:
	if action not in ["ability","item_0","item_1"]: return super(h,action,point,victim)
	if phase != "fight" or h.hp <= 0 or h.stun > 0: return false
	if action == "ability": return h.order != "cast" and _valid_ability(h,point)
	return economy != null and economy.can_use(self,h,0 if action=="item_0" else 1,point,victim)


func command_for(h: Dictionary, action: String, point := Vector2.ZERO, victim := -1) -> bool:
	if action not in ["ability","item_0","item_1"]:
		if not super(h,action,point,victim): return false
		if action == "cast": h.cast_slot = 0
		if action in ["move","attack_move","attack","stop","guard","stance"]: h.guarding = false
		return true
	if action != "ability":
		if economy == null or not economy.use(self,h,0 if action=="item_0" else 1,point,victim): return false
	elif not can_command_for(h,action,point,victim):
		return false
	elif h.hero_id == Profiles.GUARD:
		_idle(h)
		h.guarding = true
		h.guard_pos = point
		h.fired += 1
		cue.emit("move",point,point,0.0)
	else:
		_idle(h)
		h.order = "cast"
		h.cast_slot = 1
		h.goal = point
	_record(h,action,point,victim)
	if h.id == hero.id: _project_selection()
	return true


func _cast_member(h: Dictionary, dt: float) -> void:
	if h.cast_slot != 1:
		super(h,dt)
		return
	if not _valid_ability(h,h.goal):
		_idle(h)
		return
	var action: int = h.build.slots[1]
	if h.cast == "":
		if not Combat.face(h,h.pos.direction_to(h.goal),dt): return
		Combat.begin(self,h,1,action,h.goal,-1)
		h.cast = "w"
	if not Core.advance_cast(h, dt, EPS): return
	var price := Combat.price(h.build,action,1)
	combat_core.release(h, h.cd, 1, price, h.build.skill_rows[action].cd[0])
	h.mana_spent += price
	if action == Book.VAULT:
		scout_pos = h.pos
		scout_until = clock + SCOUT_SECONDS
	cue_actor = h
	cue.emit("cast_w",h.pos,h.aim,0.0)
	magic.release(CastView.new(self,h),h,action,{})
	cue_actor = {}
	h.recovery = h.build.base.backswing
	_idle(h)


func _idle(h: Dictionary) -> void:
	super(h)
	if h.hp <= 0: h.guarding = false


func _intercept(h: Dictionary) -> void:
	var best := {}
	var score := INF
	if h.pos.distance_to(h.guard_pos) <= GUARD_RADIUS:
		for u in enemies:
			if u.hp <= 0 or u.get("item_invulnerable",false): continue
			if u.pos.distance_to(h.guard_pos) > GUARD_RADIUS: continue
			var distance: float = u.pos.distance_to(h.guard_pos)
			if not u.get("siege",false): distance += GUARD_RADIUS+1
			if distance >= score: continue
			best = u
			score = distance
	if not best.is_empty():
		h.order = "attack"
		h.target_id = best.id
	elif h.pos.distance_to(h.guard_pos) > 1:
		h.target_id = -1
		h.goal = h.guard_pos
		h.order = "move"
	elif h.order != "idle":
		_idle(h)


func _member_step(h: Dictionary, dt: float) -> void:
	if h.guarding and h.order != "cast" and h.stun <= 0: _intercept(h)
	super(h,dt)
	# A distant skirmish must not suppress recovery here. Spells, recent hits,
	# incoming arrows and nearby active enemies all count as local danger.
	if h.flash > 0 or h.stun > 0 or h.order == "cast" or h.get("released_at",-1.0) == clock:
		h.recover_at = clock + MANA_DELAY
	if h.mp >= h.max_mp or clock < h.recover_at: return
	for u in _active:
		if u.hp > 0 and u.pos.distance_to(h.pos) <= Exploration.SIGHT: return
	for bolt in bolts:
		if not bolt.friendly and bolt.target_id == h.id: return
	Core.restore(h, (h.build.stats.regen+h.max_mp*0.019)*dt, true)
