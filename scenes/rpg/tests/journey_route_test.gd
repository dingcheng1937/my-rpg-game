extends SceneTree
## Two live replays from the same seed. Every move, hit and potion use goes
## through the party command API. The first camp is played identically.
const Journey = preload("res://scenes/rpg/journey_battle.gd")
const Formation = preload("res://scenes/rpg/tactics/formation.gd")
const SEED := 18
const DT := 1.0 / 60.0
var checks := 0
var failures := 0


func _initialize() -> void:
	var direct := _play(false)
	var rested := _play(true)
	_check(not direct.is_empty() and not rested.is_empty(), "both routes completed")
	if not direct.is_empty() and not rested.is_empty():
		_check(direct.first == rested.first, "identical state at the fork")
		_check(direct.elite.time < rested.elite.time, "return trip and refreshed guards cost time")
		_check(direct.elite.potions[1] == 1 and rested.elite.potions[1] == 2, "ranger's potion changes with route")
	print("RPG journey routes: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
	return ok


func _record(b: Journey, label: String) -> Dictionary:
	var hp := b.party.map(func(h): return snappedf(h.hp, 0.1))
	var potions := b.party.map(func(h): return h.potions)
	print("Journey %s at %.2fs: hp=%s potions=%s kills=%d rests=%d" % [label, b.clock, hp, potions, b.kills, b.rests])
	return {"time": b.clock, "hp": hp, "potions": potions}


func _move(b: Journey, point: Vector2) -> void:
	var heroes := b.party.filter(func(h): return h.hp > 0)
	var goals := Formation.destinations(b, heroes, point)
	for h in heroes:
		b.command_for(h, "move", goals[h.id])


func _approach(b: Journey, group: Dictionary) -> bool:
	_move(b, group.home)
	for i in 1200:
		b.step(DT)
		if group.active: return true
		if b.phase != "fight": break
	return false


func _fight(b: Journey, group: Dictionary) -> bool:
	for i in 2700:
		if b.phase == "lost": return false
		if group.members.is_empty() and not b.in_combat: return true
		if i % 12 == 0 and not group.members.is_empty():
			var target := {}
			for foe: Dictionary in group.members:
				if not b.visible_at(foe.pos): continue
				if target.is_empty(): target = foe
				if foe.kind in ["healer", "sniper"]:
					target = foe
					break
			for h in b.party:
				if h.hp <= 0 or h.order == "cast": continue
				if h.hp < h.max_hp * 0.55: b.command_for(h, "potion")
				if target.is_empty(): continue
				var reach := 90.0 if h.build.melee else 260.0
				if h.pos.distance_to(target.pos) <= reach and b.command_for(h, "cast", target.pos):
					continue
				b.command_for(h, "attack", target.pos, target.id)
		b.step(DT)
	return false


func _play(rest: bool) -> Dictionary:
	var b := Journey.new(3, SEED)
	var route := "rest" if rest else "direct"
	var guard := b.party[0]
	var ranger := b.party[1]
	# Send the ranger ahead to scout, then bring up the rest of the party.
	# On the return trip we instead arrive in formation and cast at once.
	b.command_for(ranger, "move", b.camp_pos)
	b.step(0.5)
	if not _check(_approach(b, b.camp), "engage first camp"): return {}
	b.step(2.5)
	_check(b.command_for(ranger, "potion"), "ranger drinks after taking a hit")
	if not _check(_fight(b, b.camp) and b.reward_available(), "first camp clear and safe"): return {}
	var armor: float = guard.build.stats.armor
	_check(b.give_reward(0) and guard.build.stats.armor > armor, "equip the vanguard")
	var first := _record(b, route + " first")
	_check(guard.hp < guard.max_hp and ranger.potions == 1, "first battle leaves wounds and costs one potion")
	_check(b.party.all(func(h): return h.fired > 0), "all three heroes cast before the reward")
	_check(b.party.all(func(h): return h.mp == h.max_mp and h.cd[0] == 0), "skills ready after disengagement")
	if rest:
		_move(b, b.fire_pos)
		for i in 900:
			b.step(DT)
			if b.rest_blocker().is_empty(): break
		if not _check(b.rest() and b.rests == 1, "walk back and rest"): return {}
		_record(b, route + " fire")
		_check(b.party.all(func(h): return h.hp == h.max_hp and h.potions == 2), "refilled party")
		if not _check(_approach(b, b.camp) and _fight(b, b.camp), "clear the refreshed guards"): return {}
		_check(not b.reward_available(), "no second reward")
	if not _check(_approach(b, b.elite), "reach the elite camp"): return {}
	var elite := _record(b, route + " elite")
	_check(b.reward_owner == 0 and guard.build.gear.count(Journey.MAIL) == 1, "still wearing exactly one chain mail")
	if not rest:
		_check(elite.hp == first.hp and elite.potions == first.potions, "direct route preserves losses")
	if not _check(_fight(b, b.elite) and b.phase == "won", "defeat elite on " + route): return {}
	_record(b, route + " won")
	return {"first": first, "elite": elite}
