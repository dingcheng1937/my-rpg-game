extends SceneTree
## Verifies full-map camp refreshes after every defeated pursuer wave:
## zero low-level leftovers, chests/ground loot preserved, active/in-flight
## camps retire safely once disengaged, and new spawns stay outside sight.
const B = preload("res://scenes/rpg/survival/battle.gd")
const C = B.Camps
var checks := 0
var failures := 0


func _check(ok: bool, why: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(why)


func _initialize() -> void:
	await process_frame
	for test in [_refresh_waves,_preserves_loot_and_active,_respawn_stays_upgraded,_late_centaur_clear]:
		_check(test.call()==true,test.get_method()+" completed")
	print("Survival rogue refresh: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _wipe_pursuer(b: B, at_clock: float) -> void:
	b.clock = at_clock
	for a in b.actors: a.clock = b.clock
	b._schedule()
	var wave: Dictionary = b.squads.back()
	_check(wave.boss,"pursuer spawned at %.0f" % at_clock)
	for u in wave.members.duplicate():
		b.actors[0].deal(u,u.hp,"pure")
	b._sweep()


func _battle(seed_value: int) -> B:
	return B.new(seed_value,false,3,B.ROGUE)


func _refresh_waves() -> bool:
	var b := _battle(683)
	# Defeat Wave 1 (even before clearing trail camps 1-5!)
	_wipe_pursuer(b,180.0)
	_check(b.defeated_hunts==1 and b.camps.camp_tier==1 and b.camps.refreshes==1,"wave 1 triggers tier 1 refresh")
	_check(b.camps.next_trail(b).is_empty(),"all trail camps removed after wave 1")
	_check(b.wilds.camp.is_empty(),"southeast Lv.5 centaur camp cleared after wave 1")
	var min1 := b.camps.min_tier_level(1)
	_check(min1==9,"tier 1 floor is Lv.9")
	for g in b.squads:
		if g.boss: continue
		_check(g.level>=min1 and g.dota and g.get("camp_tier",0)==1,"tier 1 camp upgraded Lv.%d" % g.level)
		_check(b._outside_sight(g.home,false),"tier 1 spawn outside player sight")
	_check(b.squads.size()+b._pending.size()==37,"world stays bounded at 37 camps after wave 1")

	# Defeat Wave 2 -> Tier 2 (Lv.14+)
	_wipe_pursuer(b,360.0)
	_check(b.defeated_hunts==2 and b.camps.camp_tier==2 and b.camps.refreshes==2,"wave 2 triggers tier 2 refresh")
	var min2 := b.camps.min_tier_level(2)
	_check(min2==14,"tier 2 floor is Lv.14")
	for g in b.squads:
		if g.boss: continue
		_check(g.level>=min2 and g.get("camp_tier",0)==2,"tier 2 camp upgraded Lv.%d" % g.level)

	# Defeat Wave 3 -> Tier 3 (Lv.18+)
	_wipe_pursuer(b,540.0)
	_check(b.defeated_hunts==3 and b.camps.camp_tier==3 and b.camps.refreshes==3,"wave 3 triggers tier 3 refresh")
	var min3 := b.camps.min_tier_level(3)
	_check(min3==18,"tier 3 floor is Lv.18")
	for g in b.squads:
		if g.boss: continue
		_check(g.level>=min3 and g.get("camp_tier",0)==3,"tier 3 camp upgraded Lv.%d" % g.level)
	return true


func _preserves_loot_and_active() -> bool:
	var b := _battle(3558)
	# Kill first camp captain to drop a chest, keep camp 1 engaged, fire bolt at camp 2.
	var first: Dictionary = b.squads[0]
	var second: Dictionary = b.squads[1]
	b.actors[0].deal(first.members[0],first.members[0].hp,"pure")
	b._sweep()
	var chest_id: int = b.chests.front().id
	b._engage(first)
	b.actors[1]._shoot(b.party[1],second.members[0],10,342)
	b.bolts.back().launched = b.clock
	# Also drop a ground item via transfer/ground loot list.
	b.loot.ground.append({"id":9999,"pos":b.spawn_point+Vector2(60,0),"tier":1,"piece":{"item":42,"uid":999}})

	_wipe_pursuer(b,180.0)
	# Chests and ground loot are preserved; active and in-flight camps stay marked stale.
	_check(b.chests.any(func(c): return c.id==chest_id),"existing camp chest preserved")
	_check(b.chests.any(func(c): return c.boss),"pursuer boss chest preserved")
	_check(b.loot.ground.size()==1 and b.loot.ground[0].id==9999,"ground loot preserved")
	_check(b._by_squad.has(first.id) and first.get("stale",false),"active camp marked stale")
	_check(b._by_squad.has(second.id) and second.get("stale",false),"in-flight bolt camp marked stale")

	# Resolve bolt and disengage both stale camps -> they retire cleanly.
	b.clock += 3.0
	b._advance_bolts(3.0)
	first.active = false
	first.state = "return"
	second.active = false
	second.state = "return"
	b.camps.retire(b)
	_check(not b._by_squad.has(first.id) and not b._by_squad.has(second.id),"stale camps retired after disengage")
	return true


func _respawn_stays_upgraded() -> bool:
	var b := _battle(1)
	_wipe_pursuer(b,180.0)
	var min1 := b.camps.min_tier_level(1)
	# Clear one refreshed camp and advance time to trigger ordinary respawn.
	var victim: Dictionary = b.squads.filter(func(g): return not g.boss and not g.get("ancient",false)).front()
	for u in victim.members.duplicate():
		b.actors[0].deal(u,u.hp,"pure")
	b._sweep()
	b.clock += 35.0
	b._schedule()
	_check(b.squads.size()+b._pending.size()==37,"respawn restores camp count")
	for g in b.squads:
		if g.boss: continue
		_check(g.level>=min1,"subsequent respawn stays >= tier floor")
	return true


func _late_centaur_clear() -> bool:
	var b := _battle(3558)
	var centaurs := b.wilds.camp
	b._engage(centaurs)
	_wipe_pursuer(b,180.0)
	_check(centaurs.get("stale",false) and centaurs.active,"fighting centaurs survive the refresh")
	for u in centaurs.members.duplicate():
		b.actors[0].deal(u,u.hp,"pure")
	b._sweep()
	_check(b.wilds.camp.is_empty() and b._pending.size()==1,"defeated late, replacement pending")
	b.clock += 31.0
	b._schedule()
	_check(b.squads.size()==37 and b._pending.is_empty(),"late centaur slot refilled")
	_check(b.wilds.camp.is_empty() and b.squads.all(func(g): return g.level>=b.camps.min_tier_level()),"late respawn respects the new tier")
	return true
