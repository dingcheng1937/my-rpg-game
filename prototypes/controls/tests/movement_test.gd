extends SceneTree

const Squad = preload("res://prototypes/controls/squad.gd")
const Course = Squad.Course
const DT := 1.0 / 60.0
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _initialize() -> void:
	_orders()
	for count in [1, 3, 6]: _pass(count)
	_stationary()
	_crossing()
	_opponents()
	_pocket()
	print("Controls movement: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _orders() -> void:
	var game := Squad.new(1)
	var u := game.units[0]
	var first := Course.START + Vector2(130, 0)
	game.move([0], first, false)
	game.step(DT)
	_check(u.pos.x > Course.START.x, "forward on first tick")
	game.move([0], Course.EAST, true)
	game.move([0], Course.START - Vector2(120, 0), false)
	var at_turn: Vector2 = u.pos
	game.step(DT)
	_check(u.pos == at_turn and u.dir.y != 0.0, "turn before reversing")
	_check(game.queue.plans_for(0).is_empty(), "replace cancels queued destinations")
	for i in 24: game.step(DT)
	_check(u.pos.x < at_turn.x, "last click wins")
	game.move([0], first, false)
	game.move([0], Course.EAST, true)
	var reached := false
	for i in 100:
		game.step(DT)
		if u.pos == first: reached = true
	_check(reached and u.goal == Course.EAST and u.pos.x > first.x, "visit appended points in order")
	game.move([0], Course.START, true)
	game.stop([0])
	var stopped: Vector2 = u.pos
	for i in 120: game.step(DT)
	_check(u.pos == stopped and u.order == "idle" and game.queue.plans_for(0).is_empty(), "stop clears path and queue")
	game.move([0], game.course.obstacles[0].pos, false)
	_check(u.goal.distance_to(game.course.obstacles[0].pos) >= 106 + Course.FOOT, "click inside rock snaps outside")
	_check(_settle(game), "rock edge is reachable")
	var edge: Vector2 = game.course.obstacles[0].pos + Vector2.DOWN * (106 + 12)
	game.move([0], edge, false)
	_check(_settle(game) and u.pos == edge, "12 px feet can follow the tighter rock edge")
	game.move([0], Vector2(-600, 4000), false)
	_check(u.goal == Vector2(Course.LIMITS.position.x, Course.LIMITS.end.y) and _settle(game), "bounded world")


func _settle(game: Squad, crossed := {}) -> bool:
	var rock := game.course.obstacles[0]
	var half_width: float = Course.PASS.y - rock.pos.y - rock.radius - Course.FOOT
	for tick in 720:
		game.step(DT)
		var done := true
		for u in game.units:
			if u.order != "idle": done = false
			if absf(u.pos.x - Course.PASS.x) < 3 and absf(u.pos.y - Course.PASS.y) <= half_width + 0.05:
				crossed[u.id] = true
			if game.course.project(u.pos, u.pos).distance_to(u.pos) > 0.2: return false
			for j in u.id:
				var other := game.units[j]
				if other.team != u.team and u.pos.distance_to(other.pos) < Course.CONTACT - 0.01:
					return false
		if done: return true
	print("stuck: ", game.units.map(func(u): return [u.id, u.pos, u.goal]))
	return false


func _pass(count: int) -> void:
	var game := Squad.new(count)
	var group: Array[int] = []
	group.assign(range(count))
	for p in [Course.EAST, Course.START]:
		var crossed := {}
		game.move(group, p, false)
		var slots := game.units.map(func(u): return u.goal)
		_check(_settle(game, crossed), "%d units arrive with clearance at %s" % [count, p])
		_check(crossed.size() == count, "all %d use pass %s" % [count, p])
		for u in game.units:
			_check(u.pos == slots[u.id] and u.pos.distance_to(p) < 90, "settled at assigned slot")
	game.move(group, Vector2(1220, 407), false)
	game.move(group, Vector2(514, 717), true)
	var targets := game.units.map(func(u): return game.queue.plans_for(u.id).back().point)
	_check(_settle(game), "queued detour for %d" % count)
	for u in game.units:
		_check(u.pos == targets[u.id] and u.pos.distance_to(Vector2(514, 717)) < 90, "return after detour")


func _stationary() -> void:
	var game := Squad.new(3)
	game.move([0], Course.PASS, false)
	_check(_settle(game), "one unit in the gap")
	var anchor: Vector2 = game.units[0].pos
	game.move([1, 2], Course.EAST, false)
	_check(_settle(game) and game.units[0].pos == anchor, "pass a stopped teammate without pushing")
	game.move([0], game.units[1].pos, false)
	_check(_settle(game) and game.units[0].pos.distance_to(game.units[1].pos) >= Squad.STOP_SPACING - 0.01, "finish beside an occupied target")


func _lineup(opposed := false) -> Squad:
	var game := Squad.new(3)
	var locations := [Course.START, Course.PASS, Course.EAST]
	for u in game.units:
		u.pos = locations[u.id]
		u.goal = u.pos
	if opposed: game.units[1].team = 1
	game.units[2].dir = Vector2.LEFT
	return game


func _crossing() -> void:
	var game := _lineup()
	var solo := Squad.new(1)
	solo.move([0], Course.EAST, false)
	game.move([0], Course.EAST, false)
	game.move([2], Course.START, false)
	var same_pace := true
	for tick in 180:
		solo.step(DT)
		game.step(DT)
		if game.units[0].pos != solo.units[0].pos: same_pace = false
	_check(same_pace and game.units[0].pos == Course.EAST, "cross allies at solo speed with no sidestep")
	_check(game.units[2].pos == Course.START, "two allies exchange positions")
	_check(game.units[1].pos == Course.PASS, "neither walker pushes the parked ally")
	game.move([0], Course.PASS, false)
	game.move([0], Course.START + Vector2.RIGHT * 80, true)
	_check(_settle(game) and absf(game.units[0].distance - 1360) < 0.1, "a parked ally does not offset an intermediate waypoint")


func _opponents() -> void:
	var game := _lineup(true)
	var runner := game.units[0]
	game.move([0], Course.EAST - Vector2.RIGHT * 90, false)
	_check(runner.path.size() > 1, "a stationary opponent blocks a direct path")
	_check(_settle(game) and runner.pos == Course.EAST - Vector2.RIGHT * 90, "walk around an enemy without clipping")
	_check(game.units[1].pos == Course.PASS, "a parked enemy is not pushed")
	game.move([1], runner.pos, false)
	_check(_settle(game) and absf(runner.pos.distance_to(game.units[1].pos) - Course.CONTACT) < 0.01, "a friendly unit also blocks an approaching enemy")
	_check(Course.hits_enemy(Course.START, Course.EAST, Course.PASS), "sweep catches a step crossing the entire opponent")

	# Both routes start clear. Neither unit may clip through a subsequent interception.
	var duel := _lineup(true)
	var east := Course.EAST - Vector2.RIGHT * 90
	var west := Course.START + Vector2.RIGHT * 90
	duel.units[1].pos = east + Vector2.RIGHT * 35
	duel.units[1].goal = duel.units[1].pos
	duel.units[1].dir = Vector2.LEFT
	duel.move([0], east, false)
	duel.move([1], west, false)
	_check(duel.units[0].path.size() == 1 and duel.units[1].path.size() == 1, "opposing orders start unobstructed")
	_check(_settle(duel) and duel.units[0].pos == east and duel.units[1].pos == west, "oncoming enemies yield and both finish")

	var late := _lineup(true)
	late.units[1].pos += Vector2.UP * 40
	late.units[1].goal = late.units[1].pos
	late.move([0], east, false)
	late.move([1], Course.PASS, false)
	_check(_settle(late) and late.units[0].pos == east and late.units[1].pos == Course.PASS, "reroute when an opponent walks into the pass")


func _pocket() -> void:
	# A six-person landing by the northwest tree. Only the last arrival
	# may move; the other five had already reached their slots.
	var game := Squad.new(6)
	var positions := [Vector2(706.88, 337.07), Vector2(702.11, 380.11), Vector2(670.98, 349.01),
		Vector2(748.79, 395.64), Vector2(702.08, 317.88), Vector2(733.21, 348.98)]
	for u in game.units:
		u.pos = positions[u.id]
		u.goal = u.pos
	var target := Vector2(748.72, 271.19)
	game.move([0], target, false)
	_check(_settle(game) and game.units[0].pos == target, "leave a pocket between parked units")
	for i in range(1, 6):
		_check(game.units[i].pos == positions[i], "parked teammates stay put")
