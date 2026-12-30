extends SceneTree
## Same start, no stat changes or scripted kills. Each decision is made
## four times per second, combat still runs at 60 Hz.
const Battle = preload("res://scenes/rpg/defense_battle.gd")
const Route = preload("res://scenes/rpg/tests/defense_route.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	var together := _play(false)
	var split := _play(true)
	var quick := _play(false,true)
	if together.phase=="won" and split.phase=="won":
		_check(together.economy.acquired[0].at<split.economy.acquired[0].at,"group obtains its first item earlier")
		_check(split.base_hp>together.base_hp,"holding the line saves base health")
		_check(split.economy.rests>together.economy.rests,"expedition trades supplies for safety")
		_check(quick.clock<together.clock,"challenging early saves time")
	print("RPG defense routes: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _play(split: bool, early := false) -> Battle:
	var b := Battle.new(3,18)
	var route := Route.new(split,early)
	var name := "early" if early else ("split" if split else "group")
	var guard_hits := -1
	var held_during_boss := false
	for i in 3600:
		route.decide(b)
		if split and route.stage=="flag" and not b.boss_dead:
			if guard_hits<0: guard_hits = b.party[0].attacks
			if b.party[0].guarding and b.party[0].attacks>guard_hits and b.objective.active:
				held_during_boss = true
		b.step(0.25)
		if b.phase!="fight": break
	print("Defense %s %s %.2fs base=%d/1200 rests=%d  potions=%s  gear=%s" %
		[name,b.phase,b.clock,b.base_hp,b.economy.rests,b.party.map(func(h): return h.potions_used),b.economy.acquired])
	if b.phase!="won":
		for line in route.log_lines: print(line)
	_check(b.phase=="won" and b.boss_dead and b.base_hp>0,name+" legal victory")
	if early:
		_check(b.wave<9 and b.wave>=7,"uses the early challenge")
		_check(not route.used_heal and b.economy.gold==0 and b.economy.rests==0,"no group healing or refill")
		_check(b.economy.item_id(b.party[2],0)==104 and b.economy.item_id(b.party[1],0)==98,"control and purge")
	else:
		_check(b.clock>=600.0 and b.clock<=900.0,name+" standard route duration")
		_check(b.wave>=9 and route.used_heal,name+" ninth wave and healing")
	_check(b.near_cleared and b.far_cleared,name+" both camps")
	_check(b.party.all(func(h):return h.hp>0),name+" three survivors")
	_check(b.economy.acquired.size()==2,name+" two purchases")
	var total: int = b.economy.gold + b.economy.rests*b.economy.REST_PRICE
	for entry in b.economy.acquired:
		_check(entry.uses>0 and entry.at<b.clock and entry.owner in [1,2],name+" gear record")
		total += entry.price
	_check(total==6000,name+" gold conservation")
	_check(b.interrupts>0,name+" successful interrupt")
	if split:
		_check(route.defended_while_away and held_during_boss,"defended during camps and boss")
		_check(b.party[0].pos.distance_to(b.fire_pos)<350,"guard not needed for the kill")
	return b
