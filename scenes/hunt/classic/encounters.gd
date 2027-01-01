extends RefCounted
## The solo and squad hunts share one source for neutral stats, hero builds
## and spell decisions. Each world picks the victim and advances its own clock.
const A = preload("res://scenes/hunt/classic/arsenal.gd")
const Combat = preload("res://scenes/hunt/combat.gd")
const Core = Combat.Core
const Profiles = A.Profiles
const Book = A.Book
const SCALE := A.Skills.SCALE
const OPEN := Profiles.OPEN
const EPS := Combat.EPS
const THINK := 0.18


static func centaurs(camp: Dictionary, roll: RandomNumberGenerator) -> void:
	camp.separate_aggro = true
	camp.elite = false
	camp.outside = 0.0
	for i in 2:
		var u: Dictionary = camp.members[i]
		var kind := "khan" if i==0 else "outrunner"
		var profile: Dictionary = OPEN[kind]
		u.kind = kind
		u.name = "半人马可汗" if i==0 else "半人马先行者"
		u.level = profile.level
		u.max_hp = float(profile.hp)
		u.hp = u.max_hp
		u.max_mp = float(profile.mp)
		u.mp = u.max_mp
		u.armor = profile.armor
		u.dmg = profile.base + profile.dice*(profile.sides+1)*0.5
		u.period = profile.period
		u.range = profile.reach*SCALE
		u.speed = profile.speed*SCALE
		u.attack_point = profile.point
		u.roll = profile
		u.projectile_speed = 0.0
		u.hit_recovery = 0.0
		u.neutral = true
		u.stomp_left = -1.0
		u.stomp_cd = 0.0
		u.next_cast = 0.0
		u.special = ""
		u.camp_xp = profile.xp
		u.camp_gold = profile.gold
		for die in profile.gold_dice: u.camp_gold += roll.randi_range(1,profile.gold_sides)


static func interrupt(b, u: Dictionary, seconds: float) -> void:
	if u.cast!="":
		b.interrupts += 1
		b.last_event = "打断了%s的%s" % [u.name,u.cast]
		b.notice.emit(b.last_event)
		b.cue.emit("interrupt",u.pos,u.pos,0.0)
	b._cancel(u)
	u.stomp_left = -1.0
	Core.extend_status(u, "stun", seconds)


static func equip_plan(run: A, slots: Array) -> void:
	for i in slots.size():
		run.slots[i] = slots[i] if run.learned_rank(slots[i])>0 else -1
	run.sync_skills()


static func captain(group: Dictionary, turn: int, level: int, clock: float) -> Dictionary:
	var u: Dictionary = group.members[0]
	var key_id: String = Profiles.PURSUERS[(turn-1)%Profiles.PURSUERS.size()]
	var run := A.new()
	run.start_build(run.roster().find(key_id),group.id)
	run.level = mini(25,level)
	run.xp = run.Lane.EXPERIENCE.total_xp[run.level-1]
	var setup: Dictionary = run.profile.pursuit
	var plan: Array = setup.order
	var groups: Array = run.profile.groups
	run.known.clear()
	for i in mini(plan.size(),mini(run.level,14)+(1 if run.level>=16 else 0)):
		var key: int = groups[plan[i]]
		run.known[key] = run.known.get(key,0)+1
	equip_plan(run,setup.slots)
	# Real inventory bonuses only. Do not add the v4 boss's base health
	# or elite warning damage multiplier on top of a hero spell.
	var equipment: Array = setup.early if turn<3 else setup.late
	for i in equipment.size(): run.claim(equipment[i],i)
	group.wave = turn
	group.level = run.level
	group.title = run.hero_title()
	u.build = run
	u.hero_id = run.hero_id
	u.name = group.title
	u.hero_item = equipment[0]
	u.hero_skill = setup.skills
	u.hero_tip = setup.tip
	u.level = run.level
	u.champion = true
	u.melee = run.melee
	u.cd = [0.0,0.0,0.0,0.0]
	u.stacks = 0
	u.stack_left = 0.0
	u.immune = 0.0
	u.fired = 0
	u.next_cast = clock+0.5
	u.think_at = 0.0
	u.threat_scale = 1.0
	u.special = ""
	u.max_hp = run.stats.max_hp
	u.max_mp = run.stats.max_mp
	u.hp = u.max_hp
	u.mp = u.max_mp
	_sync_pursuer(u)
	u.record = {"hero":u.name,"level":u.level,"at":clock,"gear":equipment,
		"hp":u.max_hp,"spells":[],"defeated_at":-1.0,"cleared_at":-1.0}
	group.record = u.record
	return u


static func _sync_pursuer(u: Dictionary) -> void:
	var stats: Dictionary = u.build.stats
	u.speed = stats.speed*SCALE
	u.range = stats.range*SCALE
	u.dmg = stats.dmg
	u.armor = stats.armor
	u.period = stats.period


static func pursue(b, u: Dictionary, search_goal: Vector2, dt: float) -> void:
	var hero: Dictionary = b.hero
	var run: A = u.build
	u.moving = false
	Combat.tick_skills(u,dt)
	_sync_pursuer(u)
	Core.restore(u, run.stats.hp_regen*dt)
	Core.restore(u, run.stats.regen*dt, true)
	if u.stun>0 or u.get("item_invulnerable",false): return
	var visible: bool = b.sees(u,hero)
	if u.cast!="":
		if u.get("item_silence",0.0)>0 or (u.action==Book.THUNDER and not visible):
			b._cancel(u)
			return
		_enemy_cast_step(b,u,dt)
		return
	if not visible:
		u.windup = -1.0
		b._walk(u,search_goal,u.speed,dt)
		return
	var offset: Vector2 = hero.pos-u.pos
	var distance := offset.length()
	# Wait to use the shorter-range stun before the longer wave. Without
	# this step an approaching mage would spend Q at max range every time.
	var stun_slot := run.slots.find(Book.SEAL)
	if stun_slot>=0 and stun_slot<4 and u.cd[stun_slot]<=EPS and u.mp>=_mana(u,stun_slot) \
			and hero.stun<=0.1 and hero.immune<=0 and u.get("item_silence",0.0)<=0 \
			and distance>run.skill_rows[Book.SEAL].reach and u.windup<0:
		b._walk(u,hero.pos,u.speed,dt)
		return
	if u.think_at<=b.clock and u.next_cast<=b.clock and u.get("item_silence",0.0)<=0 and u.windup<0:
		var slot := _decide(u,hero,distance)
		if slot>=0:
			if not Combat.face(u,offset.normalized(),dt): return
			var id: int = run.slots[slot]
			Combat.begin(b,u,slot,id,hero.pos,hero.id)
			if b.visible_at(u.pos): b.cue.emit("warn",u.pos,u.aim,u.cast_left)
			_enemy_cast_step(b,u,dt)
			return
		u.think_at = b.clock+THINK
	if distance>u.range:
		u.windup = -1.0
		b._walk(u,hero.pos,u.speed,dt)
	elif not u.get("item_disarm",false) and u.recovery<=0:
		Combat.attack(b,u,hero,dt)


static func _mana(u: Dictionary, slot: int) -> int:
	return Combat.price(u.build,u.build.slots[slot],u.build.ranks[slot])


static func _decide(u: Dictionary, hero: Dictionary, gap: float) -> int:
	var run: A = u.build
	var chosen := -1
	var score := INF
	for slot in 4:
		var action: int = run.slots[slot]
		if action<0 or u.cd[slot]>EPS or _mana(u,slot)>u.mp: continue
		var scepter: bool = action==Book.THUNDER and run.stats.scepter
		if hero.immune>0 and not scepter: continue
		var row: Dictionary = run.skill_rows[action]
		if action in A.RAZES:
			var error := absf(gap-row.reach)
			if error<=row.radius*0.91 and error<score:
				chosen = slot
				score = error
		elif action==A.NOVA:
			if gap<94 and run.souls>0: return slot
		elif gap <= Combat.reach(run,action):
			if action == Book.SEAL and hero.stun<=0.1: return slot
			if action == Book.THUNDER and (hero.hp<hero.max_hp*0.42 or scepter and hero.immune>0): return slot
			if chosen<0 or action==Book.WAVE: chosen = slot
	return chosen


static func _enemy_cast_step(b, u: Dictionary, dt: float) -> void:
	var label: String = u.cast
	if not Combat.cast_step(b,u,dt): return
	u.next_cast = b.clock+0.26
	u.think_at = b.clock+THINK
	if u.record.spells.size()<32: u.record.spells.append(label)
