extends "res://scenes/hunt/battle.gd"
## A private Hunt action context, sharing the party's world by reference.
## Only the party advances time, enemies, pursuit, drops and victory checks.
const TeamItems = preload("res://scenes/rpg/survival/party_items.gd")
var _party: WeakRef


func _setup_world() -> void:
	# Supply actions can update the local observer on the frame of placement.
	exploration.init_fog()


func _init(world, h: Dictionary, seed_value: int) -> void:
	super(h.build,seed_value,SPAWN)
	combat_core = world.combat_core
	_party = weakref(world)
	hero = h
	item_effects = TeamItems.new()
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


func visible_at(p: Vector2) -> bool:
	return team().visible_at(p)


func _shoot(u: Dictionary, target: Dictionary, amount: float, speed: float) -> void:
	super(u,target,amount,speed)
	bolts.back().attacker = u
	bolts.back().target_id = target.id
	bolts.back().source_id = u.id


func _apply_damage(u: Dictionary, amount: float, kind: String) -> float:
	var dealt := super(u,amount,kind)
	hero.dealt += dealt
	return dealt


func _defeated(u: Dictionary, group: Dictionary) -> void:
	team().credit(self,u,group)


func _take_wound(amount: float, source: String, spell: bool, normal: bool) -> void:
	var before: float = hero.hp
	super(amount,source,spell,normal)
	hero.taken += maxf(0.0,before-hero.hp)
	team().last_event = hero.name+"  ·  "+last_event


func advance_status(dt: float) -> void:
	loadout.tick(dt,hero.party_index == 0)
	potion_cd = maxf(0.0,potion_cd-dt)
	_tick_actor(hero,dt)
	Combat.tick_skills(hero,dt)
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
	var target := enemy(target_id)
	if target.is_empty() or not visible_at(target.pos):
		if chasing: hero.windup = -1.0
		chasing = false
		target_id = -1
	_hero_step(dt)
	project_order()


func project_order() -> void:
	hero.goal = destination
	hero.target_id = target_id
	hero.potions = loadout.potions[0]
	hero.potion_left = potion_cd
	hero.stopped = halted
	if not approach.is_empty() or hero.cast != "" or not queued_cast.is_empty():
		hero.order = "cast"
		hero.goal = approach.get("point",hero.aim)
	elif moving: hero.order = "attack_move" if _attack_move else "move"
	elif chasing: hero.order = "attack"
	elif supplies.channel>0 or hero.get("item_teleport",0.0)>clock: hero.order = "channel"
	else: hero.order = "idle"


func die() -> void:
	stop()
	target_id = -1
	hero.item_teleport = 0.0
	supplies.channel = 0.0
	supplies.recovery.clear()
	item_effects.summons.clear()
	hero.stacks = 0
	loadout.set_embers(0)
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
