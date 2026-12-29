extends SceneTree
## Godot --headless --path . --script res://scenes/frontline/tests/battle_test.gd

const Battle = preload("res://scenes/frontline/battle.gd")
const DT := 1.0 / 60.0

var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music:
		music.stop()
	for i in 12: await physics_frame
	for test in [_lane, _retarget, _camps, _respawn, _economy, _siege, _casting, _archer, _symmetry, _victory, _defeat]:
		# A test interrupted by a script error must not be counted as a pass.
		_check(test.call() == true, "%s completed" % test.get_method())
	print("Frontline: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures else 0)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func _advance(b: Battle, seconds: float) -> void:
	for i in roundi(seconds / DT):
		b.step(DT)


func _find(b: Battle, kind: String, team: int) -> Dictionary:
	for u in b.units:
		if u.kind == kind and u.team == team and u.hp > 0: return u
	return {}


func _lane() -> bool:
	var b := Battle.new()
	_advance(b,0.2)
	_check(b.phase == "ready" and b.clock == 0, "Preview is frozen")
	b.start()
	var enemy := _find(b,"melee",1)
	var ally := _find(b,"melee",0)
	var core: Dictionary = b.cores[1]
	b._damage(b.hero,core,200)
	_check(core.hp == core.max_hp, "Core is shielded while the tower stands")
	_check(enemy.pos.x > 1000 and ally.pos.x < 280,"The first wave leaves both bases")
	_advance(b,6)
	_check(enemy.hp < enemy.max_hp and ally.hp < ally.max_hp, "Waves engage without the hero")
	b.hero.pos = Vector2(498,385)
	var ally_hp: float = ally.hp
	var foe_hp: float = enemy.hp
	b.learn(0)
	b.cast(0,b.center(enemy))
	for i in 36: b._casting(b.hero,DT)
	# Step only the projectile so an unrelated enemy attack cannot change the comparison.
	for i in 60: b._spell_step(DT)
	_check(enemy.hp <= foe_hp - b.power(0), "Q hits foes")
	_check(ally.hp == ally_hp,"Friendly soldiers ignore Q")
	b._reward(b.hero.pos,0,b.xp_needed)
	b.learn(1)
	b.cast(1,b.center(enemy))
	_advance(b,Battle.SEAL_DELAY + 0.55)
	_check(enemy.hp == 0 or enemy.stun > 0, "Delayed seal hits at the selected spot")
	b._damage(b.hero,b.towers[1],9999,true)
	_check(b.towers[1].hp == b.towers[1].max_hp, "Spells do not hit structures")
	b._damage(b.hero,b.towers[1],9999)
	b._damage(b.hero,core,200)
	_check(core.hp < core.max_hp, "Destroying the tower unlocks core damage")
	_check(b.towers[1] in b.units, "Ruins are retained")
	return true


func _retarget() -> bool:
	var b := Battle.new()
	b.start()
	var tower: Dictionary = b.towers[0]
	var melee := _find(b,"melee",1)
	var ranged := _find(b,"ranged",1)
	melee.pos = tower.pos + Vector2(80,0)
	ranged.pos = tower.pos + Vector2(120,0)
	b.step(DT)
	_check(tower.target == melee.id and tower.windup >= 0,"Tower locks onto the closest enemy soldier")
	b._damage(b.hero,melee,9999)
	b.step(DT)
	_check(tower.target == ranged.id,"Tower switches targets during wind-up")
	# Also cover an attacker whose target was removed at the very end of the previous frame.
	tower.target = melee.id
	tower.windup = 0.4
	b.step(DT)
	_check(tower.target == ranged.id,"An expired target ID does not freeze the tower")
	b.hero.pos = b.towers[1].pos - Vector2(105,0)
	var ally := _find(b,"melee",0)
	ally.pos = b.towers[1].pos - Vector2(150,0)
	_check(b._select(b.towers[1]).id == ally.id,"Friendly wave draws tower fire away from the hero")
	return true


func _camps() -> bool:
	var b := Battle.new()
	b.start()
	# Isolate the player's camp payout here. rival_test covers a contested camp.
	b.rival.stun = 90.0
	var slime := _find(b,"slime",2)
	b.learn(0)
	b.hero.pos = Vector2(410,405)
	b.cast(0,b.center(slime))
	_advance(b,0.5)
	_check(slime.hp == slime.max_hp and slime.pos == slime.home, "No camp farming from the road")
	b.issue(b.center(slime))
	_advance(b,3.0)
	_check(slime.hp < slime.max_hp, "Clicking a monster walks into its camp")
	b.issue(Vector2(410,405))
	_advance(b,4.5)
	_check(slime.hp == slime.max_hp and slime.pos == slime.home, "Disengaged monsters reset")
	b.hero.pos = Vector2(410,218)
	b.stop()
	var gold := b.coins
	var xp := b.xp
	var level: int = b.hero.level
	b._damage(b.hero,slime,9999)
	_check(b.camp_timers[0] == 0, "Only clearing the camp starts the timer")
	b._damage(b.hero,_find(b,"slime",2),9999)
	_check(b.camp_timers[0] > 0 and b.coins > gold and (b.xp > xp or b.hero.level > level), "Small camp rewards gold and experience")
	b.hero.pos = Vector2(791,219)
	b.stop()
	for group in [1,0,2,0,3]:
		b._reward(b.hero.pos,0,b.xp_needed)
		b.learn(group)
	var eye := _find(b,"eye",2)
	b.cast(1,b.center(eye))
	_advance(b,0.7)
	b.cast(0,b.center(eye))
	_advance(b,0.7)
	b.cast(3,b.center(eye))
	_advance(b,9)
	_check(b.camp_timers[1] > 0, "Elite defeated with a learned combo")
	_advance(b,b.next_wave + 0.1)
	_check(not b.siege_pending and not _find(b,"siege",0).is_empty(), "Escort on next allied wave")
	b.issue(Battle.BASE)
	_advance(b,b.camp_timers[0] + DT)
	_check(not _find(b,"slime",2).is_empty(), "Water camp refills")
	_advance(b,b.camp_timers[1] + DT)
	_check(not _find(b,"eye",2).is_empty(), "Elite camp refills")
	return true


func _respawn() -> bool:
	var b := Battle.new()
	b.start()
	b.issue(Vector2(380,410))
	_advance(b,2)
	var enemy := _find(b,"melee",1)
	b.recall()
	_check(b.recall_left > 0, "Recall began")
	b._damage(enemy,b.hero,30)
	_check(b.recall_left == 0, "Receiving damage cancels recall")
	b.recall()
	_advance(b,3.1)
	_check(b.at_base(), "Recall teleports to fountain")
	_advance(b,1)
	_check(b.hero.hp == b.hero.max_hp, "Base heals")
	_advance(b,b.next_wave - 1.0)
	b._damage(enemy,b.hero,9999)
	var wave := b.wave
	b.issue(Vector2(900,405))
	_advance(b,1.5)
	_check(b.respawn_left > 0 and b.wave > wave and b.phase == "fight", "New waves during death")
	_advance(b,b.respawn_left+DT)
	_check(b.deaths == 1 and b.hero.hp > 0 and b.at_base(), "Revived at base")
	return true


func _economy() -> bool:
	var b := Battle.new("wind_hunter")
	b.start()
	b.learn(1)
	b.buy(10)
	_check(b.inventory.is_empty(), "Cannot spend more than balance")
	b.coins = 9999
	var hp: float = b.hero.max_hp
	var dmg: float = b.hero.dmg
	for i in 6: b.buy(i)
	_check(b.hero.max_hp > hp and b.hero.dmg > dmg and b.hero.spell > 1.0, "Equipment modifies combat stats")
	var balance := b.coins
	b.buy(0)
	_check(b.inventory.size() == 6 and b.coins == balance, "Six slots only")
	b.buy(15)
	_check(b.inventory.size()==5 and b.inventory.has(9) and b.coins == balance-210,"Scroll completes a recipe in a full bag")
	_check(b.hero.dmg == dmg+24 and is_equal_approx(b.hero.leech,0.15),"Components stop granting stats on assembly")
	for u in b.units:
		if u.kind in Battle.LANE_UNITS: u.pos.x = 587 if u.team == 0 else 693
	b.hero.pos = Vector2(468,405)
	b.hero.hp -= 200
	var start: float = b.hero.hp
	var ally := _find(b,"melee",0)
	balance = b.coins
	b._damage(ally,_find(b,"melee",1),9999)
	_check(b.coins==balance and b.xp==62 and b.hero.hp==start,"Only experience for nearby creep deaths")
	b._damage(b.hero,_find(b,"melee",1),9999)
	_check(b.coins>=balance+38 and b.coins<=balance+48 and b.hero.hp>start and b.hero.souls==1,"Gold, charge and life steal on last hit")
	b.rival.pos = Vector2(730,405)
	balance = b.coins
	var rival_xp := b.rival_xp
	var rival_coins := b.rival_coins
	start = b.hero.hp
	b.issue(b.center(ally),true)
	_check(b.attack_target==-1,"Cannot attack full health allies")
	ally.hp = 15
	b.issue(b.center(ally),true)
	_check(b.attack_target==ally.id,"A-click targets allied creeps under half health")
	for i in 50:
		b._hero_step(DT)
		b._projectiles(DT)
	_check(ally.hp==0 and b.hero.denies==1 and b.hero.last_hits==1,"Deny counted separately")
	_check(b.rival_xp-rival_xp==20 and b.rival_coins==rival_coins and b.coins==balance,"No gold on deny and reduced opponent XP")
	_check(b.hero.hp==start and b.hero.souls==2,"Denies grant plumes without lifesteal")
	b._reward(b.hero.pos,0,b.xp_needed)
	_check(b.hero.level==2 and b.hero.points==1,"Level-up grants one skill point")
	var fresh := Battle.new(b.hero_id)
	_check(fresh.inventory.is_empty() and fresh.hero.level==1 and fresh.phase=="ready", "Fresh match has no previous growth")
	return true


func _siege() -> bool:
	var b := Battle.new()
	b.start()
	b.wave = 7
	b.siege_pending = true
	b._spawn_wave(false)
	for kind in Battle.LANE_UNITS:
		var left := b.units.filter(func(u): return u.team==0 and u.kind==kind)
		var right := b.units.filter(func(u): return u.team==1 and u.kind==kind)
		_check(left.size()==right.size() and left.back().hp==right.back().hp and left.back().dmg==right.back().dmg,"Identical late waves for "+kind)
	_check(b.siege_pending,"Earned siege is queued when a regular cart spawns")
	b.wave = 8
	b._spawn_wave(false)
	_check(not b.siege_pending and b.units.filter(func(u): return u.team==0 and u.kind=="siege").size()==2,"Earned cart joins following wave")
	var tower: Dictionary = b.towers[1]
	b.hero.pos = tower.pos+Vector2(-100,0)
	b.rival.pos = tower.pos+Vector2(-65,0)
	var guard := _find(b,"melee",1)
	guard.pos = tower.pos+Vector2(-88,16)
	b._attack(b.hero,b.rival,DT)
	_check(tower.target==b.hero.id and guard.target==b.hero.id,"Attacking a hero draws tower and creep aggro")
	b.stop()
	_check(b.hero.windup<0 and b.bolts.is_empty(),"Attack wind-up can be cancelled")
	return true


func _casting() -> bool:
	var b := Battle.new()
	b.start()
	b.rival.stun = 5
	var h := b.hero
	_check(not b.cast(3,b.center(b.rival)) and not b.learn(3),"No level-one ultimate")
	_check(b.learn(1) and not b.learn(0),"One opening skill point")
	var aim := b.center(h)+Vector2(315,0)
	var initial: Vector2 = h.pos
	var mana: float = h.mp
	b.cast(1,aim)
	_advance(b,0.45)
	_check(h.pos.x>initial.x and h.cast_left<0 and h.mp==mana,"Out-of-range target walks forward without committing")
	b.stop()
	_advance(b,0.3)
	_check(h.cast_slot==-1 and h.mp==mana and b.cooldowns[1]==0,"Stopping approach is free")
	b.cast(1,aim)
	_advance(b,1.18)
	_check(h.cast_progress>0 and h.mp==mana,"Wind-up is observable")
	b.issue(h.pos+Vector2(0,30))
	_check(h.cast_slot==-1 and h.mp==mana,"Movement cancels before release")
	b.cast(1,aim)
	_advance(b,0.49)
	_check(b.cooldowns[1]>0 and h.mp<mana and b._effects.size()==1,"Release spends once")
	b.stop()
	_check(not b._effects.is_empty() and b._effects[0].pos.is_equal_approx(aim),"Stop after release cannot move or cancel the delayed impact")
	b.rival.stun = 2
	b.rival.pos = aim+Vector2(0,21)
	_advance(b,Battle.SEAL_DELAY)
	_check(b.rival.hp<b.rival.max_hp and b._effects.is_empty(),"Fixed location hits after release")
	for group in [0,0,2,0,3]:
		b._reward(h.pos,0,b.xp_needed)
		b.learn(group)
	_check(b.rank(h,3)==1 and not b.can_learn(h,3),"Ultimate learned at 6")
	b.rival.pos = h.pos + Vector2(150,0)
	mana = h.mp
	_check(b.cast(3,b.center(b.rival)),"Valid unit can be targeted")
	b.rival.pos = Vector2(1180,395)
	_advance(b,0.2)
	_check(h.cast_slot<0 and h.mp>=mana and b.cooldowns[3]==0,"Loss of sight cancels targeted cast")
	b.rival.pos = h.pos+Vector2(130,0)
	# Isolate the delayed strike from projectiles fired during the approach.
	b.bolts.clear()
	for troop in b.units:
		if troop.kind in Battle.LANE_UNITS: troop.stun = 1.0
	b.cast(3,b.center(b.rival))
	var old_hp: float = b.rival.hp
	_advance(b,0.49)
	_check(h.stacks==1 and b.rival.hp>=old_hp,"Buff granted on release, delayed bolt not landed yet")
	b.stop()
	_advance(b,0.3)
	_check(b.rival.hp<old_hp and h.stacks==1,"Released bolt survives animation cancel")
	b._buffs(h,10.0)
	_check(h.stacks==0,"Buff expires")
	return true


func _archer() -> bool:
	var b := Battle.new("wind_hunter")
	b.start()
	var h := b.hero
	b.learn(0)
	_check(b.rank(h,2)==1 and h.ranks==[1,0,0,0],"Three ranges share one rank")
	h.pos = Vector2(560,490)
	b.rival.pos = h.pos + Vector2(140,0)
	b.rival.stun = 4
	var before: float = b.rival.hp
	b.cast(1,h.pos-Vector2(200,0))
	_advance(b,0.50)
	_check(b.cooldowns[1]==0 and h.cast_left>0,"No premature facing burst")
	_advance(b,0.20)
	_check(b.rival.hp<before and b.cooldowns[0]==0 and b.cooldowns[2]==0,"Facing, not cursor, determines independent mid strike")
	for group in [1,0,2,0,3]:
		b._reward(h.pos,0,b.xp_needed)
		b.learn(group)
	_check(b.armor_of(b.rival)<b.rival.armor,"Armor reduction in the aura")
	b._gain_plumes(h,19)
	_check(h.souls==15,"Rank limits charges")
	before = b.rival.hp
	b.cast(3,h.pos)
	_advance(b,2.35)
	_check(b.rival.hp<before and b.rival.slow>0,"Nova slows damaged hero")
	b._damage(b.rival,h,99999)
	_check(h.souls==8 and h.ranks[3]==1 and h.cast_slot<0,"Death halves charges but preserves skill ranks")
	return true


func _symmetry() -> bool:
	for id in ["wind_hunter","ninja_mage"]:
		var b := Battle.new(id)
		b.start()
		for u in [b.hero,b.rival]:
			var plan := Battle.Rival.MAGE_SKILLS if u.hero_id=="ninja_mage" else Battle.Rival.HUNTER_SKILLS
			for level in 16:
				if level>0: b._grant(u,u.pos,0,b.xp_needed if u.team==0 else b.rival_xp_needed)
				if level==14: continue
				_check(b.learn_for(u,plan[mini(level,14)]),"Legal skill at level %d"%(level+1))
			_check(u.points==0 and u.ranks==[4,4,4,3],"Both sides can max every skill without stranded points")
		_check(b.buy_for(b.hero,0) and b.buy_for(b.rival,0) and b.coins==b.rival_coins,"Same item and price on both teams")
	return true


func _play(hero_id: String, active: bool) -> bool:
	var b := Battle.new(hero_id)
	var results := []
	b.audio.connect(func(key):
		if key in ["win","loss"]: results.append(key)
	)
	var h := b.hero
	var pilot := preload("res://scenes/frontline/tests/match_pilot.gd").new(b)
	b.start()
	for frame in 60 * 1800:
		if b.phase != "fight": break
		if active: pilot.step(b,frame)
		b.step(DT)
	print("%s active=%s %s in %.1fs, wave %d, level %d, CS %d/%d, K/D %d/%d, bag %s, towers %d/%d, cores %d/%d" % [
		hero_id,active,b.phase,b.clock,b.wave,h.level,h.last_hits,h.denies,b.duel_kills,b.deaths,b.inventory,b.towers[0].hp,b.towers[1].hp,b.cores[0].hp,b.cores[1].hp])
	var final_time := b.clock
	_advance(b,2.0)
	b.start()
	_check(b.clock == final_time and results.size() == 1,"Result is final and only announced once")
	return b.phase == ("victory" if active else "defeat")


func _victory() -> bool:
	for id in ["ninja_mage","wind_hunter"]:
		_check(_play(id,true),id + " can win with advance, skills and purchases")
	return true


func _defeat() -> bool:
	_check(_play("ninja_mage",false),"An unattended base falls")
	return true
