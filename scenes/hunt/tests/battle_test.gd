extends SceneTree
## Godot --headless --path . --script res://scenes/hunt/tests/battle_test.gd
const Battle = preload("res://scenes/hunt/battle.gd")
const Run = preload("res://scenes/hunt/loadout.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	for test in [_placement, _routes, _commands, _squad_life, _hunters, _isolation, _gear,
			_damage_curve, _earnings, _field_supplies, _shadow_attacks, _survival, _late_game]:
		_check(test.call()==true, test.get_method()+" completed")
	print("Hunt battle: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+label)


func _opening(melee: bool):
	var run := Run.new(melee)
	run.claim(36,2)
	run.claim(18,3)
	run.claim(48)
	run.upgrade(0)
	return run


func _placement() -> bool:
	for seed_value in 16:
		var b := Battle.new(Run.new(),seed_value)
		_check(b.phase == "ready" and b.hero.pos == b.SPAWN,"centre")
		_check(b.squads.size() == b.Groups.CAMPS,"full population")
		for g in b.squads:
			var count := 0
			var legal := true
			for u in g.members:
				if u.captain: count += 1
				if b._outside(u.pos,u.pos) != u.pos: legal = false
			_check(count == 1 and legal,"one captain, accessible spawn")
		b.start()
		b.step(0.25)
		_check(b._active.is_empty(),"no immediate aggro")
		# Straight through a disk's centre is the hardest avoidance case.
		var o := b.obstacles[0]
		b.hero.pos = o.pos - Vector2(128,0)
		var dest: Vector2 = o.pos + Vector2(128,0)
		var legal_path := true
		for i in 270:
			b._walk(b.hero,dest,100.0,b.DT)
			if b.hero.pos.distance_to(o.pos)<o.radius+b.FOOT_CLEARANCE-0.01: legal_path = false
		_check(legal_path and b.hero.pos.distance_to(dest)<1.0,"detour around cover")
	return true


func _routes() -> bool:
	for seed_value in 6:
		var b := Battle.new(Run.new(),seed_value)
		for corner in [Vector2(0,0),Vector2(3200,2200),Vector2(0,2200),Vector2(3200,0)]:
			var goal := b._outside(corner,b.hero.pos)
			for frame in 2200:
				b._walk(b.hero,goal,218.0,b.DT)
				if b.hero.pos.distance_to(goal)<0.1: break
			_check(b.hero.pos.distance_to(goal)<0.1, "route %s, seed %d" % [corner, seed_value])
	return true


func _commands() -> bool:
	for melee in [false,true]:
		var run = _opening(melee)
		var b := Battle.new(run,2)
		b.start()
		var captain: Dictionary = b.squads[0].members[0]
		b.pursue(captain.id)
		b.step(0.5)
		_check(b.hero.moving and b.hero.pos != b.SPAWN, "pursue")
		var mana: float = b.hero.mp
		b.cast_at(0,captain.pos)
		b.step(0.1)
		b.stop()
		_check(b.hero.mp == mana and b.hero.cd[0] == 0, "cancel windup")
		b.pursue(captain.id)
		for i in 300:
			b.step(0.1)
			if b.phase=="lost" or b.cleared_squads>0: break
			if not b.moving and b.hero.cast=="":
				var closest := b._nearest()
				if closest.is_empty(): break
				if b.hero.pos.distance_to(closest.pos)<b.reach(0) and b.can_aim(0):
					b.cast_at(0,closest.pos)
				if not b.chasing: b.pursue(closest.id)
		_check(b.phase=="fight" and b.cleared_squads>0 and run.level>=2,"first squad playable")
	return true


func _squad_life() -> bool:
	var b := Battle.new(Run.new(),18)
	b.start()
	var g := b.squads[0]
	var captain: Dictionary = g.members[0]
	b._hit(captain,9999,true)
	b._hit(captain,9999,true)
	b.step(b.DT)
	_check(b.enemy(captain.id).is_empty() and b.kills==1 and b.captain_kills==1,"one kill per actor")
	_check(b.chests.size()==1 and g.active and g.members.size()==2, "captain drops independently")
	_check(b.open_chest(g.id).is_empty() and b.nearest_chest().is_empty(),"remote chest stays")
	b.hero.pos = captain.pos
	_check(b.nearest_chest().id==g.id and not b.open_chest(g.id).is_empty(),"loot before clearing guards")
	_check(b.open_chest(g.id).is_empty(),"no duplicate reward")
	for u in g.members: b._hit(u,9999,true)
	b.step(b.DT)
	_check(b.squads.size()==b.Groups.CAMPS-1 and b._pending.size()==1,"all guards required")
	b.hero.pos = b.SPAWN
	b.step(31)
	var fresh := b.squads.back() as Dictionary
	_check(fresh.id>g.id and b.squads.size()==b.Groups.CAMPS and fresh.home.distance_to(g.home)>500,"relocated camp")
	_check(b.enemy(fresh.captain_id).captain and b.enemy(captain.id).is_empty(),"no stale target references")
	b.clock = 1200
	for squad in b.squads: squad.level = 24
	_check(b.Groups.level_for(b,b._rng,false)<=b.loadout.level+1, "catch-up group")
	b.loadout.gain_xp(3200)
	for squad in b.squads: squad.level = 1
	_check(absi(b.Groups.level_for(b,b._rng,false)-b.loadout.level)<=1, "old trivial camps do not replace near-level groups")
	for i in 3: b.squads[i].level = b.loadout.level
	_check(b.Groups.level_for(b,b._rng,false)>b.loadout.level+1, "return to timed growth after three near-level camps")
	return true


func _hunters() -> bool:
	var b := Battle.new(Run.new(),23)
	b.start()
	b.clock = 179.9
	b.step(0.08)
	_check(b.boss_count==0,"respects first deadline")
	b.step(0.1)
	var hunters: Dictionary = b.squads.back()
	var boss := b.enemy(hunters.captain_id)
	var old_hp: float = boss.max_hp
	_check(hunters.boss and b.boss_count==1,"first pursuit")
	_check(hunters.level == 5 and hunters.members.map(func(u): return u.kind) ==
		["boss","guard","healer","sniper"],"first hunt brings a sniper")
	b.clock = 359.99
	b.step(0.1)
	_check(b.boss_count==2 and boss.max_hp==old_hp and b.squads.back().level>boss.level,"frozen hunter strength")
	var second: Dictionary = b.squads.back()
	_check(second.level == 8 and second.members.map(func(u): return u.kind) ==
		["boss","guard","healer","caster"],"second hunt replaces only the sniper")
	_check(second.members.back().pos.distance_to(b.hero.pos)<second.home.distance_to(b.hero.pos),
		"caster approaches on a forward flank")
	b._hit(boss,99999,false)
	b.step(0.1)
	_check(b.boss_kills==1 and b.boss_count==2 and b.chests[0].tier==3,"surviving escort holds slot")
	var follower: Dictionary = hunters.members[0]
	var before: float = follower.pos.distance_to(b.hero.pos)
	b.step(2.0)
	_check(hunters.active and follower.pos.distance_to(b.hero.pos)<before,"escort pursues across the map")
	b.clock = 539.99
	b.step(0.1)
	_check(b.next_boss_at==720 and b.boss_count==2,"full deadline skipped")
	for u in hunters.members: b._hit(u,99999,true)
	b.step(0.1)
	_check(b.boss_count==1 and b.next_boss_at==720,"no queued replacement")
	b.clock = 719.99
	b.step(0.1)
	_check(b.boss_count==2 and b.next_boss_at==900,"next timed departure")
	_check(b.squads.back().members.map(func(u): return u.kind) ==
		["boss","guard","guard","caster","healer","sniper"],"late hunts keep six enemies after a skipped wave")
	return true


func _isolation() -> bool:
	var b := Battle.new(Run.new(),24)
	b.start()
	var g := b.squads[0]
	b.hero.pos = g.home
	b.step(0.2)
	_check(g.active and not b.squads[1].active,"local aggro")
	g.members[0].hp -= 10
	b.hero.pos = Vector2(550,1100)
	b.step(0.4)
	_check(not g.active, "ordinary enemies leash")
	b.squads[1].members[0].hp = 1
	_check(b._patient(g.members[1]).is_empty(),"no cross-squad healing")
	return true


func _gear() -> bool:
	var b := Battle.new(_opening(false),21)
	b.start()
	b.loadout.claim(141,4)
	b.loadout.claim(131,5)
	_check(is_equal_approx(b.loadout.stats.evasion,0.35) and is_equal_approx(b.loadout.stats.crit,2.4),"butterfly and critical blade equipped")
	var u := b.enemies[0]
	var hp: float = b.hero.hp
	b.loadout.stats.evasion = 1.0
	b._hurt(100,"盾卫普攻",false)
	_check(b.hero.hp==hp,"evasion applies to normal attacks")
	b.loadout.stats.crit = 2.0
	b.loadout.stats.crit_chance = 1.0
	var before: float = u.hp
	b._hit(u,20,false)
	_check(is_equal_approx(before-u.hp,40.0/(1.0+0.06*u.armor)),"critical hit")
	return true


func _one_blow(b, level: int, captain := false) -> float:
	var guard := Battle.Groups.stats("guard",level,captain)
	b.hero.hp = b.hero.max_hp
	b._hurt(guard.dmg,"盾卫普攻",false)
	return b.hero.max_hp-b.hero.hp


func _damage_curve() -> bool:
	for melee in [false,true]:
		var run = _opening(melee)
		var b := Battle.new(run,54)
		b.start()
		var raw: float = Battle.Groups.guard_damage(2)
		var first := _one_blow(b,1)
		var hit := _one_blow(b,2)
		var leader := _one_blow(b,2,true)
		var dangerous := _one_blow(b,6)
		_check(hit > first*2 and leader>hit*1.25 and dangerous>hit*1.25,"high level camps punish direct trades")
		var guard: Dictionary = b.squads[1].members[1]
		b.hero.hp = b.hero.max_hp
		guard.pos = b.hero.pos + Vector2(56,0)
		b._mob_step(guard,0.26)
		_check(is_equal_approx(b.hero.max_hp-b.hero.hp,hit),"spawned guard actually lands the budgeted hit")
		guard.pos = guard.home
		var without := Battle.new(Run.new(melee),54)
		without.start()
		var naked := _one_blow(without,2)
		without.loadout.claim(59,0)
		without.sync_stats()
		var plated := _one_blow(without,2)
		_check(plated<naked*0.7 and hit<naked, "plate and attribute armour reduce real attack damage")
		print("%s: level 1/2/6 guards %.1f/%.1f/%.1f HP, level 2 captain %.1f, level 2 raw %.1f, naked %.1f, plate %.1f" % [
			b.hero.name,first,hit,dangerous,leader,raw,naked,plated])
		var unchanged: float = b.squads[1].members[0].dmg
		for level in range(1,26):
			run.gain_xp(run.Lane.EXPERIENCE.total_xp[level-1]-run.xp)
			b.sync_stats()
			var ratio: float = _one_blow(b,level+1)/b.hero.max_hp
			_check(ratio >= 0.085 and ratio <= 0.145,"guard one level higher, hero level %d" % level)
			_check(b.squads[1].members[0].dmg==unchanged,"no scaling a live enemy with the hero")
		# Taking damage locks out the extra resting bonus.
		var hp: float = b.hero.hp
		b.step(3)
		_check(absf(b.hero.hp-hp-3.0*run.stats.hp_regen)<0.05,"no free percentage healing in combat")
	return true


func _earnings() -> bool:
	var b := Battle.new(Run.new(),23)
	b.start()
	var first := b.squads[0]
	var before: int = b.loadout.gold
	b.deal(first.members[1],9999,"pure")
	b.deal(first.members[1],9999,"pure")
	_check(b.loadout.gold==before+11,"a grunt pays once")
	b.deal(first.members[0],9999,"pure")
	_check(b.loadout.gold==before+11+34,"captain payout")
	b._create_squad(b.SPAWN+Vector2(700,0),5,true)
	b.deal(b.squads.back().members[0],9999,"pure")
	_check(b.loadout.gold==before+11+34+300,"boss payout")
	b.step(b.DT)
	_check(b.squads[0].members.size()==1 and b.boss_count==1,"kill credit does not end a squad")
	var survivor: Dictionary = first.members[0]
	var old_xp: int = b.loadout.xp
	var old_gold: int = b.loadout.gold
	b.hero.pos = survivor.pos
	b.loadout.claim(101,0)
	_check(b.use_item(0,survivor.pos,survivor.id),"dominate a surviving guard")
	b.step(b.DT)
	_check(b.kills==3 and b.loadout.xp==old_xp and b.loadout.gold==old_gold and b.cleared_squads==1,
		"converting a last guard clears the squad without a kill payout")
	return true


func _field_supplies() -> bool:
	var run = _opening(false)
	run.claim(195,0)
	run.claim(110,1)
	var b := Battle.new(run,56)
	b.start()
	var u := b.enemies[1]
	u.pos = b.hero.pos+Vector2(120,0)
	_check(not b._nearest(true).is_empty(),"a default attack is possible before channeling")
	_check(b.use_item(0) and b.supplies.channel>0,"teleport channel starts")
	b.step(0.75)
	_check(b.hero.windup<0 and b.bolts.is_empty() and u.hp==u.max_hp,"no automatic attacks while channeling")
	b.move_to(b.SPAWN-Vector2(120,0))
	b.step(0.1)
	_check(b.supplies.channel==0 and b.hero.pos!=b.SPAWN,"movement interrupts teleport")
	var marksman := {}
	for candidate in b.enemies:
		if candidate.kind=="sniper" and not candidate.captain:
			marksman = candidate
			break
	_check(not marksman.is_empty() and b.supplies.camouflaged(b,marksman),"camouflaged sniper on the field")
	# Reuse the same evasion roll to compare a miss with a true strike.
	var roll := b._rng.state
	while b._rng.randf()>=0.25: roll = b._rng.state
	b._rng.state = roll
	b._hit(marksman,5,false)
	_check(marksman.hp==marksman.max_hp and not marksman.get("afflictions",{}).has("desolator"),
		"a missed attack cannot apply armour reduction")
	run.claim(133,4)
	b._rng.state = roll
	b._hit(marksman,5,false)
	_check(marksman.hp<marksman.max_hp and marksman.get("afflictions",{}).has("desolator"),
		"true strike bypasses camouflage")
	return true


func _shadow_attacks() -> bool:
	var run = _opening(false)
	run.claim(117,0)
	var b := Battle.new(run,41)
	b.start()
	var guard := b.enemies[1]
	var other := b.enemies[2]
	_check(b.use_item(0) and b.hero.item_hidden,"activate shadow blade")
	b._shoot(b.hero,guard,10.0,500)
	_check(not b.hero.item_hidden and b.bolts[0].bonus==175.0,"bonus belongs to the first projectile")
	b.deal(guard,999,"pure")
	b._shoot(b.hero,other,10.0,500)
	b._advance_bolts(1.0)
	_check(b.bolts.is_empty() and is_equal_approx(other.max_hp-other.hp,10.0/(1.0+0.06*other.armor)),
		"a projectile losing its target cannot transfer the bonus")
	var warrior = _opening(true)
	warrior.claim(117,0)
	var melee := Battle.new(warrior,41)
	melee.start()
	_check(melee.use_item(0),"activate shadow blade for a melee hero")
	melee._hit(melee.enemies[1],10.0,false)
	_check(melee.enemies[1].hp==0 and not melee.hero.item_hidden,"melee bonus applied immediately")
	return true


func _survival() -> bool:
	var b := Battle.new(_opening(false),32)
	b.start()
	b.step(181.0)
	_check(b.boss_count==1 and b.phase=="fight","a real three-minute timer")
	b.step(120.0)
	_check(b.phase=="lost","hunters can find and defeat an idle hero")
	var final_time := b.clock
	b.step(1.0)
	_check(b.clock == final_time,"death freezes the survival clock")
	return true


func _isolated_hunt(melee: bool, level: int):
	var run = _opening(melee)
	run.gain_xp(3200 if level==5 else 32400)
	while run.points>0:
		var learned := false
		for slot in [3,0,1,2]:
			if run.upgrade(slot):
				learned = true
				break
		if not learned: break
	if level==5:
		run.claim(24,0)
		run.claim(23,1)
		run.claim(25,4)
		run.claim(26,5)
	else:
		run.claim(35,0)
		run.claim(179,1)
		run.claim(131,3)
		run.claim(141,4)
		run.claim(30,5)
	var b := Battle.new(run,254)
	b.squads.clear()
	b.enemies.clear()
	b._by_squad.clear()
	b._by_id.clear()
	b._create_squad(b.SPAWN + Vector2(328,0),level,true)
	b.start()
	return b


func _late_game() -> bool:
	for melee in [false,true]:
		for level in [5,26,95]:
			# One full squad without other camps interfering. Aim at escorts
			# first and use ready abilities. No evasive manoeuvres.
			var b = _isolated_hunt(melee,level)
			for i in 500:
				if b.phase=="lost" or b.boss_count==0: break
				var target: Dictionary = b.enemy(b.target_id)
				if target.is_empty():
					for u in b.enemies:
						if target.is_empty() or (target.captain and not u.captain) or u.kind=="healer": target=u
					b.pursue(target.id)
				if b.hero.cast=="":
					if b.hero.hp<b.hero.max_hp*0.55: b.use_potion(0)
					if b.hero.mp<b.hero.max_mp*0.25: b.use_potion(1)
					for slot in [1,0,3]:
						if b.hero.pos.distance_to(target.pos)<=b.reach(slot) and b.cast_at(slot,target.pos,target.id): break
				b.step(0.2)
			print("L%d hunt, %s: %d kills, %.1fs, %d/%d HP" % [level,b.hero.name,b.kills,b.clock,b.hero.hp,b.hero.max_hp])
			_check(b.phase=="lost" or b.boss_count==0,"late fight resolves")
			if level<=26: _check(b.boss_count==0,"geared hero can take a level %d squad" % level)
		var chase = _isolated_hunt(melee,95)
		var boss: Dictionary = chase.enemies[0]
		chase.move_to(Vector2(500,1100))
		chase.step(6.0)
		_check(chase.hero.pos.distance_to(boss.pos)>450 and chase.hero.hp==chase.hero.max_hp,
			"escape remains possible after many departures")
	return true
