extends "res://scenes/rpg/tests/survival_rogue_camps_test.gd"
const Trilane = preload("res://scenes/trilane/battle.gd")
const Valley = Trilane.Valley


class CountRoutes extends "res://scenes/trilane/camps.gd":
	var queries := 0

	func _travel(a: Vector2, b: Vector2) -> float:
		queries += 1
		return super(a,b)


func _initialize() -> void:
	await process_frame
	_check(_layout(),"all 60 starting formations")
	_warded_corner()
	for spot in [Vector2i(86,418),Vector2i(438,95),Vector2i(63,97),Vector2i(419,455),Vector2i(256,256)]:
		_check(_intercept(spot),"pursuer reaches %s" % spot)
	print("Trilane camps: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _opening(seed_value: int, size: int) -> B:
	var b := Trilane.new(seed_value,false,size)
	_check(b.world_extent == Valley.SIZE and b.spawn_point == Valley.HOME,"square world with central fire")
	_check(b.away_from_fire().is_empty() and b.party.all(func(h): return b.valley.space(Valley.cell(h.pos))>0),"safe deployment")
	_check(b.enemies.all(func(u): return b.valley.space(Valley.cell(u.pos))>0 and b.valley.clear(u.home,u.pos)),"all units on walkable tiles")
	_check(b.squads.all(func(g): return b.valley.space(Valley.cell(g.home))>=9),"clear escort rings")
	_check(not b.squads[6].ancient and b.squads[7].ancient and b.squads[6].level==b.squads[7].level,"paired optional ancient")
	_check(b.camps._alternate_near(b,b.squads[7].home,13),"opening bypass within walking distance")
	for wave in range(1,4):
		b.defeated_hunts = wave
		b.camps.refresh_map(b)
		_check(b.squads.size()==37 and b._pending.is_empty(),"no gap after tier %d" % wave)
		_check(b.enemies.all(func(u): return b.valley.space(Valley.cell(u.pos))>0 and not b.visible_at(u.pos)),"refill out of sight")
		var immune := b.squads.filter(func(g): return g.ancient)
		_check(not immune.is_empty() and immune.all(func(g): return b.camps._alternate_near(b,g.home,g.level)),"upgraded bypass %d · seed %d" % [wave,seed_value])
	# The original layout checks inspect a pristine run.
	return Trilane.new(seed_value,false,size)


func _warded_corner() -> void:
	# This corner used to trigger hundreds of long A* searches in one tick.
	var b := Trilane.new(100,false,5)
	var picker := CountRoutes.new()
	picker.valley = b.valley
	b.party[0].pos = Valley.center(Vector2i(491,417))
	var focus := b._squad_focus()
	_check(b.valley.space(Valley.cell(focus))>0,"corner focus reachable")
	for p in Valley.sites:
		if focus.distance_to(p)<=1200 and b._outside_sight(p,true):
			b.actors[0].supplies.wards.append({"pos":p,"item":200,"until":300.0})
	var at := picker.pick(b,true,Vector2.ZERO)
	_check(at!=Vector2.ZERO and at.distance_to(focus)>1200 and b._outside_sight(at,true),"pursuer outside covered ring")
	_check(picker.queries>0 and picker.queries<=5,"bounded detour comparisons")
	_check(not b.valley.path(at,focus).is_empty() and b.valley.space(Valley.cell(at))>=11,"distant escort still connected")


func _intercept(spot: Vector2i) -> bool:
	var b := Trilane.new(683,false,6)
	for i in b.party.size():
		b.party[i].pos = b.valley.landing(Valley.center(spot)+b._offset(i))
	b.party[5].pos = Valley.center(Vector2i(253,203))
	b.clock = 167.9
	b._schedule()
	_check(b.incoming==Vector2.ZERO and b.hunts==0,"no premature warning")
	b.clock = 168
	b._schedule()
	var first := b.incoming
	_check(first!=Vector2.ZERO and b._outside_sight(first,true) and b.hunts==0,"12 second warning")
	b.actors[5].supplies.wards.append({"pos":first,"item":200,"until":300.0})
	b.clock = 180
	b._schedule()
	_check(b.hunts==1 and b.boss_count==1 and b.next_boss_at==360,"wave on time")
	var wave: Dictionary = b.squads.back()
	_check(wave.boss and wave.home!=first and b._outside_sight(wave.home,true),"recheck new observer")
	_check(wave.members.all(func(u): return b.valley.space(Valley.cell(u.pos))>0 and u.pos.distance_to(first)>380),"entire escort out of sight")
	var lead: Dictionary = wave.members.front()
	for frame in 2400:
		b.clock += b.DT
		for a in b.actors: a.clock = b.clock
		b._mob_step(lead,b.DT)
		if not b.valley.space(Valley.cell(lead.pos)): return false
		for h in b.party:
			if h.pos.distance_to(lead.pos)<=b.Exploration.SIGHT and not b.is_blocked(lead.pos,h.pos):
				print("Intercept ",spot," in %.1fs" % (b.clock-180))
				return true
	return false
