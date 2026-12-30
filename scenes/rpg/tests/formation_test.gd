extends SceneTree
## Exercise the actual practice map, party movement and collisions at 60 Hz.
const Party = preload("res://scenes/rpg/party_battle.gd")
const Formation = preload("res://scenes/rpg/tactics/formation.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	_placement()
	for size in [3, 6]:
		_passage(size)
		_detour(size)
	print("RPG formation: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _placement() -> void:
	var b := Party.new("practice", 6, 18)
	var rock: Vector2 = b.obstacles[0].pos
	_check(Formation.destinations(b, [], rock).is_empty(), "empty selection")
	_check(Formation.destinations(b, [b.hero], rock) == {b.hero.id: rock}, "single order unchanged")
	for point in [Vector2.ZERO, b.WORLD_SIZE, rock, b.SPAWN, b.party[5].pos]:
		for size in range(2, 7):
			var group := b.party.slice(0, size)
			var goals := Formation.destinations(b, group, point)
			var label := "%d at %s" % [size, point]
			_check(goals.size() == size, label + " one goal per member")
			group.reverse()
			_check(goals == Formation.destinations(b, group, point), label + " stable for reversed selection")
			var clear := true
			var near := true
			for h in group:
				var pos: Vector2 = goals[h.id]
				if pos != b._outside(pos, h.pos): clear = false
				if pos.distance_to(b._outside(point, h.pos)) > 180: near = false
				for other in b.party:
					if other.id == h.id: continue
					if pos.distance_to(goals.get(other.id, other.pos)) < 34.0: clear = false
			_check(clear, label + " legal, separate destinations")
			_check(near, label + " stay near the click")
	_check(b.order_log.is_empty(), "planning does not issue commands")
	var regroup := b.SPAWN + Vector2(700, 0)
	for i in [0, 1, 2]:
		b.select_member(i)
		b.command("move", regroup + Vector2(0, 40 * (i - 1)))
	var other_group := Formation.destinations(b, b.party.slice(3), regroup)
	for pos: Vector2 in other_group.values():
		for i in 3:
			_check(pos.distance_to(b.party[i].goal) >= 34, "respect another group's orders")


func _passage(size: int) -> void:
	var b := Party.new("practice", size, 18)
	for x in [615, 70]:
		var label := "%d members to %d" % [size, x]
		var goals := Formation.destinations(b, b.party, b.SPAWN + Vector2(x, 0))
		for i in size:
			b.select_member(i)
			_check(b.command("move", goals[b.hero.id]), label + " move %d" % i)
		var crossed := {}
		var closest := INF
		var clearance := INF
		for tick in 600:
			b.step(DT)
			for i in size:
				var pos: Vector2 = b.party[i].pos
				var local := pos - b.SPAWN
				if absf(local.x - 430) < 3 and absf(local.y) < 41:
					crossed[i] = true
				for obstacle in b.obstacles:
					clearance = minf(clearance, pos.distance_to(obstacle.pos) - obstacle.radius)
				for j in i:
					closest = minf(closest, pos.distance_to(b.party[j].pos))
		_check(crossed.size() == size, label + " all passed through the gap " + str(crossed))
		_check(closest > 28, label + " separate in transit (min %.2f)" % closest)
		_check(clearance >= b.FOOT_CLEARANCE - 0.01, label + " no terrain penetration")
		for h in b.party:
			_check(h.order == "idle" and h.pos.distance_to(goals[h.id]) < 2,
				label + " %d stopped at its slot (%s vs %s)" % [h.id, h.pos - b.SPAWN, goals[h.id] - b.SPAWN])


func _detour(size: int) -> void:
	var b := Party.new("practice", size, 18)
	var point := b.SPAWN + Vector2(635, 150)
	var goals := Formation.destinations(b, b.party, point)
	for i in size:
		b.select_member(i)
		_check(b.command("move", goals[b.hero.id]), "detour order %d" % i)
	b.step(11.0)
	for h in b.party:
		_check(h.order == "idle" and h.pos.distance_to(goals[h.id]) < 2,
			"detour %d actors, unit %d stopped at %s goal %s" % [size, h.id, h.pos - b.SPAWN, goals[h.id] - b.SPAWN])
