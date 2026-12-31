extends "res://scenes/rpg/hunt_battle.gd"
## A single open world. The Hunt contexts own actions, never world ticks.
const Member = preload("res://scenes/rpg/survival/member.gd")
const Growth = preload("res://scenes/rpg/survival/growth.gd")
const Items = preload("res://scenes/hunt/items.gd")
const Orders = preload("res://scenes/rpg/survival/orders.gd")
const WARNING_SECONDS := 12.0
const TRAVEL_SPEED := 6
var actors: Array[Member] = []
var growth: Growth
var seed_used: int
var hunts := 0
var defeated_hunts := 0
var rescues := 0
var _reward_count := 0
var _retry_at := 0.0
var incoming := Vector2.ZERO
var fast_travel := false
var loot_roll := RandomNumberGenerator.new()
var _opening_seal := false


class TeamBuild extends Build:
	func item_description(id: int) -> String:
		var text := super(id)
		if id in [78,83,107,158,171,179]: return "主动惠及 260 范围内的队友。"+text
		return text


func _init(seed_value := -1, opening_seal := false) -> void:
	seed_used = randi() if seed_value < 0 else seed_value
	_opening_seal = opening_seal
	growth = Growth.new(seed_used)
	loot_roll.seed = seed_used ^ 0x4C4F4F54
	super("survival",3,seed_used)
	command_queue = Orders.new()
	objective = {}
	for h in party:
		actors.append(Member.new(self,h,seed_used+7919*(h.party_index+1)))
		actors.back().project_order()
	exploration.update(self)


func _build(index: int, seed_value: int):
	var run := TeamBuild.new()
	run.start_build(ROLES[index],seed_value)
	if index > 0: run.stash = party[0].build.stash
	if index == 2 and _opening_seal:
		run.slots[0] = Book.SEAL
		run.known = {Book.SEAL:1}
		run.sync_skills()
	run.claim(36,2)
	run.claim(18,3)
	if index == 0: run.claim(48)
	return run


func current() -> Member:
	return actors[hero.party_index]


func member_cue(kind: String, pos: Vector2, to: Vector2, value: float, h: Dictionary) -> void:
	cue_actor = h
	cue.emit(kind,pos,to,value)
	cue_actor = {}


func blocked() -> bool:
	return phase != "fight" or not growth.pending.is_empty() or rescues > 0


func can_speed_up() -> bool:
	if blocked() or in_combat or boss_count>0 or clock+EPS>=next_boss_at-WARNING_SECONDS: return false
	for h in party:
		if h.hp>0 and h.order in ["attack","cast","channel"]: return false
	return true


func credit(member: Member, u: Dictionary, group: Dictionary) -> void:
	if not _by_id.has(u.id): return
	_dirty = true
	_by_id.erase(u.id)
	if u.get("dominated",false): return
	kills += 1
	if u.captain:
		group.captain_id = -1
		if group.boss: boss_kills += 1
		else: captain_kills += 1
		chests.append({"id":group.id,"pos":u.pos,"tier":group.tier,"level":u.level,
			"squad_id":group.id,"boss":group.boss})
		cue.emit("pickup",u.pos,u.pos,0.0)
	member._award_kill(u)
	growth.share(self,member.loadout)


func _sweep() -> void:
	_dirty = false
	for i in range(enemies.size()-1,-1,-1):
		var u := enemies[i]
		if u.hp>0: continue
		var group: Dictionary = _by_squad[u.squad_id]
		group.members.erase(u)
		enemies.remove_at(i)
		if not group.members.is_empty(): continue
		_by_squad.erase(group.id)
		squads.erase(group)
		cleared_squads += 1
		if group.boss:
			boss_count -= 1
			defeated_hunts += 1
			_reward_count += 1
			notice.emit("追兵已肃清  ·  继续探索")
		else: _queue_respawn(group)
		for h in party:
			if h.hp <= 0: continue
			Core.restore(h, h.max_hp*0.055)
			Core.restore(h, h.max_mp*0.12, true)
			if cleared_squads % 3 == 0:
				for j in 2: h.build.potions[j] += 1


func _living() -> Array[Dictionary]:
	return party.filter(func(h): return h.hp>0)


func rescue(index: int) -> bool:
	if phase != "fight" or rescues <= 0 or index < 0 or index >= party.size(): return false
	if not party[index].dead or hero.hp <= 0: return false
	actors[index].revive(hero.pos)
	rescues -= 1
	exploration.update(self)
	notice.emit("%s 已归队" % party[index].name)
	return true


func _check_party() -> void:
	for h in party:
		if h.hp<=0 and not h.dead:
			command_queue.clear(h.party_index)
			actors[h.party_index].die()
	super()
	if phase == "lost":
		growth.choices.clear()
		growth.pending.clear()
		rescues = 0
		_reward_count = 0


func _location(boss: bool, old: Vector2) -> Vector2:
	# Tie the spawn roll to a stable living roster, never to UI selection.
	var living := _living()
	var anchor := living[hunts % living.size()]
	var context := {"hero":anchor,"squads":squads,"obstacles":obstacles}
	for attempt in 12:
		var p := Groups.location(context,_rng,boss,old)
		if p == Vector2.ZERO: continue
		if Groups.spaced(p,living,620.0 if boss else 425.0): return p
	return Vector2.ZERO


func _retire_hunt() -> void:
	var oldest := {}
	for g in squads:
		if not g.boss: continue
		if oldest.is_empty(): oldest = g
		if g.captain_id == -1:
			oldest = g
			break
	if oldest.is_empty(): return
	for u in oldest.members:
		u.hp = 0.0
		_by_id.erase(u.id)
		enemies.erase(u)
	for i in range(bolts.size()-1,-1,-1):
		var bolt := bolts[i]
		if not bolt.friendly and bolt.attacker.squad_id == oldest.id: bolts.remove_at(i)
	_by_squad.erase(oldest.id)
	squads.erase(oldest)
	boss_count -= 1


func _schedule() -> void:
	if clock+EPS >= next_boss_at-WARNING_SECONDS and clock >= _retry_at:
		_schedule_hunt()
	for i in range(_pending.size()-1,-1,-1):
		var entry := _pending[i]
		if clock < entry.at: continue
		var p := _location(false,entry.from)
		if p == Vector2.ZERO: entry.at = clock+1.0
		else:
			_create_squad(p,Groups.level_for(self,_rng,false),false)
			_pending.remove_at(i)


func _schedule_hunt() -> void:
	# Reserve a real point before the deadline. Recheck after movement and
	# camp respawns, keeping the old hunters alive if no safe site is left.
	if incoming!=Vector2.ZERO and (not Groups.spaced(incoming,_living(),620.0)
			or not Groups.spaced(incoming,squads,200.0,"home")
			or not Groups.spaced(incoming,squads,185.0)):
		incoming = Vector2.ZERO
	if incoming == Vector2.ZERO:
		incoming = _location(true,Vector2.ZERO)
		if incoming == Vector2.ZERO:
			_retry_at = clock+1.0
			return
		if clock+EPS < next_boss_at: cue.emit("warn",hero.pos,incoming,0)
	if clock+EPS < next_boss_at: return
	if boss_count >= BOSS_LIMIT: _retire_hunt()
	var group := _create_squad(incoming,Groups.level_for(self,_rng,true),true)
	group.departure = clock
	hunts += 1
	next_boss_at += BOSS_INTERVAL
	incoming = Vector2.ZERO


func visible_at(point: Vector2) -> bool:
	if super(point): return true
	for ward in supplies.wards:
		if ward.item == 200 and point.distance_to(ward.pos) <= Exploration.WARD_SIGHT: return true
	return false


func march_target(h: Dictionary) -> Dictionary:
	if h.get("item_hidden",false) or h.get("item_disarm",false): return {}
	var best := {}
	# Melee must notice the pack before walking straight through its front rank.
	var limit := maxf(h.range,ALERT_RANGE)
	var nearest := limit*limit
	for u in enemies:
		if u.hp <= 0 or u.get("item_invulnerable",false): continue
		var d: float = h.pos.distance_squared_to(u.pos)
		if d > nearest or is_blocked(h.pos,u.pos) or not visible_at(u.pos): continue
		nearest = d
		best = u
	return best


func _victim(u: Dictionary) -> Dictionary:
	var best := {}
	var distance := INF
	for h in party:
		if h.hp<=0: continue
		var d: float = h.pos.distance_to(u.pos)
		if not u.boss and (h.get("item_hidden",false) or actors[h.party_index].supplies.smoked(actors[h.party_index])): continue
		if not u.boss and (d>Exploration.SIGHT or is_blocked(u.pos,h.pos)): continue
		if u.get("victim",-1)==h.id: return h
		if d < distance:
			best = h
			distance = d
	return best


func _mob_step(u: Dictionary, dt: float) -> void:
	u.moving = false
	if u.stun>0 or u.recovery>0: return
	if u.cast!="":
		_advance_threat(u,dt)
		return
	var v := _victim(u)
	if v.is_empty():
		u.windup = -1.0
		if u.has("trail"): _walk(u,u.trail,u.speed,dt)
		return
	u.victim = v.id
	u.trail = v.pos
	if is_blocked(u.pos,v.pos) or u.pos.distance_to(v.pos)>Exploration.SIGHT:
		u.windup = -1.0
		_walk(u,v.pos,u.speed,dt)
		return
	var actor := actors[v.party_index]
	if u.get("item_silence",0.0)<=0 and actor._begin_threat(u):
		u.rush_contacts = {}
		for other in actors:
			if other != actor and other.hero.hp>0: other.item_effects.on_threat(other,u)
		return
	if EnemyAI.reposition(actor,u,dt): return
	if u.pos.distance_to(v.pos)>u.range:
		u.windup = -1.0
		_walk(u,v.pos,u.speed,dt)
	elif u.get("item_disarm",0.0)<=0: _attack(u,v,dt)


func wound(victim: Dictionary, amount: float, label: String, spell: bool) -> void:
	var runtime := actors[victim.party_index]
	runtime._attacker = _attacker
	runtime._hurt(amount,label,spell)
	runtime._attacker = {}


func _advance_bolts(dt: float) -> void:
	for i in range(bolts.size()-1,-1,-1):
		var bolt := bolts[i]
		if bolt.launched == clock: continue
		var v: Dictionary = enemy(bolt.target_id) if bolt.friendly else members.get(bolt.target_id,{})
		if not v.is_empty() and v.hp>0:
			bolt.dir = bolt.pos.direction_to(v.pos)
			bolt.pos = bolt.pos.move_toward(v.pos,bolt.speed*dt)
			if bolt.pos.distance_to(v.pos)>0.1: continue
			if bolt.friendly:
				actors[bolt.attacker.party_index]._resolve_hit(v,bolt.amount,false,bolt)
			else:
				_attacker = bolt.attacker
				wound(v,bolt.amount,bolt.source+"普攻",false)
				_attacker = {}
		bolts.remove_at(i)


func _project_views() -> void:
	effects.clear()
	item_effects.summons.clear()
	supplies.wards.clear()
	for actor in actors:
		effects.append_array(actor.effects)
		item_effects.summons.append_array(actor.item_effects.summons)
		supplies.wards.append_array(actor.supplies.wards)
	_project_selection()
	exploration.update(self)


func step(dt: float) -> void:
	if blocked(): return
	if fast_travel and not can_speed_up(): fast_travel = false
	super(dt*TRAVEL_SPEED if fast_travel else dt)
	_project_views()


func _tick(dt: float) -> void:
	clock += dt
	_check_party()
	if phase != "fight": return
	for a in actors: a.clock = clock
	command_queue.advance(self)
	if _dirty: _sweep()
	_schedule()
	if clock >= _presence_check:
		_sense()
		_presence_check = clock+0.12
	for a in actors: a.advance_status(dt)
	_update_groups(dt)
	if _active.is_empty(): _separate()
	_advance_bolts(dt)
	for a in actors: a.act(dt)
	if _dirty: _sweep()
	_check_party()
	if phase != "fight": return
	in_combat = not _active.is_empty()
	if _reward_count>0:
		rescues = mini(_reward_count,party.size()-_living().size())
		_reward_count = 0
	growth.deal(party)
	if fast_travel and not can_speed_up():
		# Discard the unspent accelerated time before the next attack tick.
		fast_travel = false
		_remainder = 0.0
	if blocked(): _remainder = 0.0


func can_command_for(h: Dictionary, action: String, point: Vector2, victim: int) -> bool:
	if blocked() or h.hp<=0: return false
	var a := actors[h.party_index]
	if action in ["stop","guard","stance"]: return true
	if action.begins_with("item_"):
		var slot := int(action.get_slice("_",1))
		if slot<0 or slot>=6: return false
		var id: int = h.build.gear[slot]
		return Items.active(id) and (victim <= 0 or not enemy(victim).is_empty())
	if h.stun>0: return false
	if action in ["potion","mana"]: return a.potion_cd<=EPS
	if action == "cast" or action.begins_with("skill_"):
		var slot := 0 if action=="cast" else int(action.get_slice("_",1))
		return a.can_aim(slot) and a.aim_error(slot,point,victim).is_empty()
	if action == "attack":
		var foe := enemy(victim)
		return not foe.is_empty() and visible_at(foe.pos) and not foe.get("item_invulnerable",false)
	return action in ["move","attack_move"] and point.is_finite()


func command_for(h: Dictionary, action: String, point := Vector2.ZERO, victim := -1) -> bool:
	if not can_command_for(h,action,point,victim): return false
	var a := actors[h.party_index]
	match action:
		"guard","stance","stop": a.stand(action != "stop")
		"move","attack_move":
			a.move_to(point)
			a._attack_move = action == "attack_move"
		"attack": a.pursue(victim)
		"potion","mana":
			if not a.use_potion(0 if action == "potion" else 1): return false
			h.potions_used += 1
		_:
			var slot := 0 if action == "cast" else int(action.get_slice("_",1))
			if action.begins_with("item_"):
				if not a.order_item(slot,point,victim): return false
				# Instant item kills can level the team outside a physics tick.
				growth.deal(party)
			elif not a.cast_at(slot,point,victim): return false
	a.project_order()
	_record(h,action,point,victim)
	if h.id == hero.id: _project_selection()
	return true


func nearest_chest() -> Dictionary:
	var best := {}
	var distance := INF
	for a in actors:
		if a.hero.hp<=0: continue
		var chest := a.nearest_chest()
		if chest.is_empty(): continue
		var d: float = a.hero.pos.distance_to(chest.pos)
		if d < distance:
			best = chest
			distance = d
	return best


func open_chest(id: int) -> Dictionary:
	if blocked(): return {}
	for a in actors:
		var chest := a.open_chest(id)
		if not chest.is_empty():
			chest.cards = Items.choices(chest.tier,loot_roll,chest.level)
			return chest
	return {}
