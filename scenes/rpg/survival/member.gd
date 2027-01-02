extends "res://scenes/hunt/battle.gd"
## A private Hunt action context, sharing the party's world by reference.
## Only the party advances time, enemies, pursuit, drops and victory checks.
const TeamMagic = preload("res://scenes/rpg/survival/team_magic.gd")
const Encounters683 = preload("res://scenes/hunt/classic/encounters.gd")
const TeamItems = preload("res://scenes/rpg/survival/party_items.gd")
const R = preload("res://scenes/rpg/survival/rogue_book.gd")
const RogueMagic = preload("res://scenes/rpg/survival/rogue_magic.gd")
var _new_target := -1
var _party: WeakRef
var _resume_alert := false
var _item_order := {}
var delivery := {}


func _setup_world() -> void:
	# Supply actions can update the local observer on the frame of placement.
	exploration.init_fog()


func _init(world, h: Dictionary, seed_value: int) -> void:
	super(h.build,seed_value,SPAWN)
	combat_core = world.combat_core
	_party = weakref(world)
	hero = h
	item_effects = TeamItems.new()
	magic = TeamMagic.new()
	magic.effects = effects
	enemies = world.enemies
	_by_id = world._by_id
	_by_squad = world._by_squad
	squads = world.squads
	chests = world.chests
	obstacles = world.obstacles
	bolts = world.bolts
	damage_taken = world.damage_taken
	destination = h.pos
	sync_stats()
	phase = "fight"
	cue.connect(world.member_cue.bind(h))
	notice.connect(world.notice.emit)


func team():
	return _party.get_ref()


func sync_stats() -> void:
	super()
	if loadout.hero_id in R.CODES and loadout.melee:
		# Close-quarters 90u (45px @ 0.50 px/u) melee start range without old push-buffer hull,
		# preserving any Take Aim bonus range.
		hero.range = 90.0 * R.SCALE + loadout.skill_rank(R.AIM) * 100.0 * R.SCALE


func visible_at(p: Vector2) -> bool:
	return team().visible_at(p)


func sees(owner: Dictionary, target: Dictionary) -> bool:
	# A scout can reveal a target, but a targeted cast still needs a clear
	# line from its caster until release. Do not alter travelling projectiles.
	if owner.id==hero.id and owner.cast!="" and owner.cast_id==target.id and is_blocked(owner.pos,target.pos):
		return false
	return super(owner,target)


func _mobility_spell(i: int) -> bool:
	return skill_id(i)==R.BLINK or super(i)


func can_aim(i: int) -> bool:
	if skill_id(i)==R.SHRAPNEL and hero.get("ammo",3)<=0:
		return _reject("榴霰弹补充中  ·  %.1f 秒" % maxf(0,hero.reload_at-clock))
	return super(i)


func _recipient(id: int) -> Dictionary:
	return team().members.get(id,{}) if id<=0 else enemy(id)


func aim_error(i: int, point: Vector2, id: int) -> String:
	var action := skill_id(i)
	if action<R.CALL: return super(i,point,id)
	if not point.is_finite(): return "请选择有效位置"
	if action==R.BLINK:
		# Vector2 stores float32 components while reach() is float64. Clamping
		# to the exact reach can round up (2670.1-2400.0 > 270.1) and trip the
		# shared mobility range check, so keep a sub-pixel safety margin.
		point = hero.pos.move_toward(point,maxf(0.0,reach(i)-0.01))
		return super(i,point,id)
	var mode: String = _entry(i).target
	if mode in ["ally","unit","enemy"]:
		var u := _recipient(id)
		if u.get("hp",0)<=0 or (mode=="ally" and id>0) or (mode=="enemy" and id<=0):
			return "请选择友军或敌人" if mode=="unit" else ("请选择存活友军" if mode=="ally" else "请选择一名敌人")
		if u.get("item_invulnerable",false): return "目标暂时无敌"
		if id>0:
			if not visible_at(u.pos): return "目标已离开视野"
			if RogueMagic.immune(u) and action!=R.CULL: return "目标魔免"
		return ""
	return super(i,point,id)


func cast_at(i: int, point: Vector2, id := -1) -> bool:
	_new_target = id
	if skill_id(i)==R.BLINK: point = hero.pos.move_toward(point,maxf(0.0,reach(i)-0.01))
	return super(i,point,id)


func _position_for_spell(dt: float) -> void:
	if _entry(approach.slot).target in ["ally","unit"]:
		# Keep -1 as the shared Hunt cast sentinel. Allied IDs include both
		# zero and negative numbers and must never be looked up as enemies.
		var id: int = approach.get("recipient",_new_target)
		approach.recipient = id
		var u := _recipient(id)
		if not aim_error(approach.slot,approach.point,id).is_empty():
			approach.clear()
			return
		approach.point = u.pos
		if hero.pos.distance_to(u.pos)>reach(approach.slot)+EPS or is_blocked(hero.pos,u.pos):
			if dt>0: _walk(hero,u.pos,loadout.stats.speed*SCALE,dt)
			return
		if Combat.face(hero,hero.pos.direction_to(u.pos),dt):
			hero.recipient = id
			_begin_cast()
		return
	if approach.id>0:
		var target := enemy(approach.id)
		if not target.is_empty() and visible_at(target.pos) and not target.get("item_invulnerable",false) and is_blocked(hero.pos,target.pos):
			approach.point = target.pos
			if dt>0: _walk(hero,target.pos,loadout.stats.speed*SCALE,dt)
			return
	super(dt)


func _walk(u: Dictionary, goal: Vector2, speed: float, dt: float) -> void:
	if u.id==hero.id:
		var world = team()
		if not world.rogue:
			goal = world.Companions.waypoint(world,u,goal)
	super(u,goal,speed,dt)


func _engage(group: Dictionary) -> void:
	if group.has("separate_aggro") and group.state=="return": return
	super(group)


func stun_enemy(u: Dictionary, seconds: float) -> void:
	if u.has("neutral") or u.has("hero_id") or u.has("camp_code"):
		Encounters683.interrupt(self,u,seconds)
	else:
		super(u,seconds)


func _shoot(u: Dictionary, target: Dictionary, amount: float, speed: float) -> void:
	super(u,target,amount,speed)
	bolts.back().attacker = u
	bolts.back().target_id = target.id
	bolts.back().source_id = u.id
	if u.id==hero.id and team().rogue: bolts.back().headshot = loadout.skill_rank(R.HEADSHOT)


func _resolve_hit(u: Dictionary, amount: float, spell: bool, shot: Dictionary) -> void:
	var before: float = u.hp
	super(u,amount,spell,shot)
	if team().rogue and not spell and before>u.hp:
		team().rogue_magic.attack(self,u,shot.get("headshot",loadout.skill_rank(R.HEADSHOT)))


func _apply_damage(u: Dictionary, amount: float, kind: String) -> float:
	if kind=="magic" and not u.is_empty():
		if u.get("magic_immune",false): return 0.0
		if u.get("sealed_until",0.0)>clock: amount *= 1.0+u.seal_amp
		amount *= 1.0-u.get("camp_resist",0.0)
	var dealt := super(u,amount,kind)
	hero.dealt += dealt
	if team().rogue and kind!="bond" and dealt>0: team().rogue_magic.transfer(self,u,dealt)
	return dealt


func _defeated(u: Dictionary, group: Dictionary) -> void:
	team().credit(self,u,group)


func _take_wound(amount: float, source: String, spell: bool, normal: bool) -> void:
	var before: float = hero.hp
	super(amount,source,spell,normal)
	hero.taken += maxf(0.0,before-hero.hp)
	if team().rogue and normal and hero.hp>0: team().rogue_magic.counter(self)
	if before>0 and hero.hp<=0 and _attacker.has("hero_id"):
		magic.collect(_attacker,hero)
	team().last_event = hero.name+"  ·  "+last_event
	if hero.hp < before and hero.hp > 0 and not _attacker.is_empty():
		_retaliate(_attacker)


func _retaliate(attacker: Dictionary) -> void:
	# Being hit must never steal a manual move, hold, cast or queued order.
	if hero.hold or moving or chasing or halted or hero.windup >= 0 or not delivery.is_empty(): return
	if hero.cast != "" or not approach.is_empty() or not queued_cast.is_empty() or not _item_order.is_empty(): return
	if not team().command_queue.plans_for(hero.party_index).is_empty(): return
	if attacker.hp <= 0 or not visible_at(attacker.pos) or hero.get("item_hidden",false): return
	if supplies.smoked(self) or attacker.get("item_invulnerable",false): return
	target_id = attacker.id
	chasing = true


func stop() -> void:
	end_delivery(true)
	super()
	_resume_alert = false
	hero.hold = false
	_item_order.clear()


func open_chest(id: int) -> Dictionary:
	# Members share the chest array. Never pop it via single-hero Hunt.
	if team().hero.id!=hero.id: return {}
	return team().loot.open(team(),self,id)


func end_delivery(interrupted := false) -> void:
	if delivery.is_empty(): return
	if interrupted and delivery.has("uid"):
		var task := "递交" if delivery.to>=0 else "放下物品"
		var retained: bool = loadout._worn[delivery.slot].get("uid",-1)==delivery.uid
		team().loot.feedback.emit(team().Loot.label(hero)+" 已取消"+task+("，原物保留" if retained else ""))
	delivery = {}
	destination = hero.pos
	hero.moving = false
	project_order()


func preview_slot(slot: int, id: int, toggled := false) -> Dictionary:
	var slots: Array = loadout.gear.duplicate()
	slots[slot] = id
	var armlet := false
	for i in slots.size():
		if slots[i]==161 and (toggled if i==slot else loadout._worn[i].get("toggle",false)):
			armlet = true
	return loadout.stats_with(slots,item_effects.modifiers_at(clock,armlet))


func refresh_equipment() -> void:
	for piece: Dictionary in loadout._worn:
		if piece.is_empty(): continue
		piece.cd = maxf(piece.cd,item_effects.remaining(self,piece.item))
	item_effects._refresh(self)
	sync_stats()
	project_order()


func stand(hold: bool, strict := false) -> void:
	stop()
	target_id = -1
	hero.hold = hold
	if strict:
		# H is a strict stop: no auto-attack, no pursuit, no retaliation until
		# the next order. Keep hold=true so formation and push rules agree.
		halted = true
		_resume_alert = false
		hero.windup = -1.0
	else:
		# S discards this swing and gives the player a clean interrupt tick.
		# Guard stays planted and can immediately start a new swing in range.
		halted = not hold
		_resume_alert = not hold


func move_to(point: Vector2) -> void:
	super(point)
	target_id = -1


func pursue(id: int) -> void:
	end_delivery(true)
	# A new target cancels an unreleased spell. Repeated clicks on the same
	# enemy still go through the shared attack-progress check.
	if hero.cast != "" or not queued_cast.is_empty() or not approach.is_empty() or not _item_order.is_empty(): stop()
	if hero.windup >= 0 and hero.get("attack_id",-1)==id: target_id = id
	hero.hold = false
	_resume_alert = false
	super(id)


func _nearest(require_shot := false) -> Dictionary:
	if not require_shot or not _attack_move: return super(require_shot)
	if supplies.smoked(self): return {}
	return team().march_target(hero)


func item_aim_error(item: int, point: Vector2, id: int) -> String:
	if ItemEffects.target(item)!="enemy" and (item!=169 or id<=0): return ""
	if id<=0 and ItemEffects.aimed_at_self(item,hero.pos,point): return ""
	var target := enemy(id)
	if target.is_empty() or not visible_at(target.pos): return "请选择敌人或自己" if ItemEffects.can_self_cast(item) else "请选择一名敌人"
	if target.get("item_invulnerable",false): return "目标暂时无敌"
	return ""


func order_item(slot: int, point: Vector2, id: int) -> bool:
	var item: int = loadout.gear[slot]
	var target := enemy(id)
	if id > 0 and (ItemEffects.target(item) == "enemy" or item==169):
		if hero.pos.distance_to(target.pos) > ItemEffects.reach(item) or is_blocked(hero.pos,target.pos):
			var piece: Dictionary = loadout._worn[slot]
			var reason := item_effects._invalid(self,piece,point,target,false)
			if not reason.is_empty(): return _reject(reason)
			stop()
			halted = false
			target_id = id
			_item_order = {"slot":slot,"uid":piece.uid,"item":item,"target":id,"point":target.pos}
			return true
	if not use_item(slot,point,id): return false
	if not _item_order.is_empty():
		_item_order.clear()
		target_id = -1
	return true


func _approach_item(dt: float) -> void:
	hero.moving = false
	var order := _item_order
	var target := enemy(order.target)
	if target.is_empty() or target.hp <= 0 or not visible_at(target.pos) or target.get("item_invulnerable",false) \
			or loadout._worn[order.slot].get("uid",-1)!=order.uid or loadout.gear[order.slot]!=order.item:
		_item_order.clear()
		target_id = -1
		notice.emit(hero.name+" 的道具指令已失效")
		return
	if hero.stun > 0: return
	order.point = target.pos
	if hero.pos.distance_to(target.pos) > ItemEffects.reach(order.item) or is_blocked(hero.pos,target.pos):
		_walk(hero,target.pos,loadout.stats.speed*SCALE,dt)
		return
	if not Combat.face(hero,hero.pos.direction_to(target.pos),dt): return
	_item_order = {}
	use_item(order.slot,target.pos,order.target)
	target_id = -1


func advance_status(dt: float) -> void:
	loadout.tick(dt,hero.party_index == 0)
	potion_cd = maxf(0.0,potion_cd-dt)
	_tick_actor(hero,dt)
	Combat.tick_skills(hero,dt)
	if not magic.flights.is_empty(): magic._souls(self,dt)
	if hero.hp <= 0:
		item_effects._tick_debuffs(self)
		return
	supplies.tick(self,dt)
	item_effects.tick(self,dt)
	sync_stats()
	var resting := clock >= _danger_until
	Core.restore(hero, (loadout.stats.hp_regen+(hero.max_hp*0.006 if resting else 0.0))*dt)
	Core.restore(hero, (loadout.stats.regen+(hero.max_mp*0.019 if resting else 0.0))*dt, true)


func act(dt: float) -> void:
	magic.advance(self,dt)
	if hero.hp <= 0: return
	if not delivery.is_empty():
		team().loot.advance(team(),self,dt)
		project_order()
		return
	if not _item_order.is_empty():
		_approach_item(dt)
		project_order()
		return
	var target := enemy(target_id)
	if target.is_empty() or target.hp <= 0 or not visible_at(target.pos):
		if chasing: hero.windup = -1.0
		chasing = false
		target_id = -1
		if _attack_move: moving = true
	# Hunt converts attack-move to pursuit on acquisition. Keep the march
	# until the final waypoint, including while this target is being chased.
	var marching := _attack_move
	var casting: bool = hero.cast != "" or not approach.is_empty()
	var previous_shots := shots
	if hero.cast!="" and hero.action>=R.CALL:
		var mode: String = _entry(hero.cast_slot).target
		if mode in ["ally","unit","enemy"]:
			var id: int = hero.cast_id if mode=="enemy" else hero.recipient
			var u := _recipient(id)
			if not aim_error(hero.cast_slot,hero.aim,id).is_empty() or is_blocked(hero.pos,u.pos) \
					or (mode!="enemy" and hero.pos.distance_to(u.pos)>reach(hero.cast_slot)+EPS):
				_cancel(hero)
			else: hero.aim = u.pos
	# DOTA 2-style Attack Motion Buffer: once an attack windup has begun, allow the
	# target to step slightly further (+150u melee / +250u ranged) without cancelling it.
	var base_range: float = hero.range
	if team().rogue and hero.windup >= 0.0:
		hero.range = base_range + (150.0 if loadout.melee else 250.0) * R.SCALE
	_hero_step(dt)
	hero.range = base_range
	hero.attacks += shots-previous_shots
	if marching:
		# A melee hit can kill its target inside _hero_step itself.
		_attack_move = moving or chasing or hero.pos.distance_to(destination) >= 0.05
	if _resume_alert:
		halted = false
		_resume_alert = false
	if casting and hero.cast == "" and approach.is_empty() and queued_cast.is_empty() \
			and not team().command_queue.plans_for(hero.party_index).is_empty():
		# Shift after a spell should run on release, even if it interrupted a chase.
		chasing = false
		target_id = -1
	project_order()


func project_order() -> void:
	hero.goal = destination
	hero.target_id = target_id
	hero.potions = loadout.potions[0]
	hero.potion_left = potion_cd
	hero.stopped = halted
	if not delivery.is_empty():
		hero.order = "move"
		hero.goal = delivery.point
	elif not _item_order.is_empty():
		hero.order = "cast"
		hero.goal = _item_order.point
	elif not approach.is_empty() or hero.cast != "" or not queued_cast.is_empty():
		hero.order = "cast"
		hero.goal = approach.get("point",hero.aim)
	elif _attack_move: hero.order = "attack_move"
	elif moving: hero.order = "move"
	elif chasing: hero.order = "attack"
	elif supplies.channel>0 or hero.get("item_teleport",0.0)>clock: hero.order = "channel"
	else: hero.order = "idle"


func die() -> void:
	stop()
	hero.erase("boons")
	hero.erase("fervor")
	hero.erase("last_hit")
	magic.requiem(self,hero,true)
	target_id = -1
	hero.item_teleport = 0.0
	supplies.channel = 0.0
	supplies.recovery.clear()
	item_effects.summons.clear()
	hero.stacks = 0
	loadout.set_embers(0)
	project_order()


func use_potion(i: int) -> bool:
	if i in [0,1] and loadout.potions[i]<=0:
		return _reject("药剂已用完  ·  回篝火按 J 休整，或在背包分解装备")
	return super(i)


func has_pending_damage() -> bool:
	if not magic.effects.is_empty() or not magic.flights.is_empty() or item_effects.pending_damage(): return true
	return hero.hp>0 and (hero.cast!="" or hero.windup>=0)


func rest_at(point: Vector2) -> void:
	if hero.hp<=0:
		revive(point)
		hero.pos = point
	stop()
	halted = false
	hero.stun = 0.0
	hero.erase("formation_goal")
	hero.erase("settle_until")
	target_id = -1
	destination = hero.pos
	potion_cd = 0.0
	for i in loadout.potions.size(): loadout.potions[i] = maxi(2,loadout.potions[i])
	spells.refresh(self)
	sync_stats()
	hero.hp = hero.max_hp
	hero.mp = hero.max_mp
	project_order()


func revive(near: Vector2) -> void:
	hero.pos = _outside(near+Vector2.LEFT*48,near)
	hero.stun = 0.0
	hero.dead = false
	hero.hp = hero.max_hp*0.5
	hero.mp = hero.max_mp*0.5
	hero.erase("attack_id")
	hero.erase("bypass")
	halted = false
	destination = hero.pos
	project_order()
	cue.emit("heal",hero.pos,hero.pos,hero.hp)
