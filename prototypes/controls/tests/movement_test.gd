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
	game.move([0], Vector2(-600, 4000), false)
	_check(u.goal == Vector2(Course.LIMITS.position.x, Course.LIMITS.end.y) and _settle(game), "bounded world")


func _settle(game: Squad, crossed := {}) -> bool:
	for tick in 720:
		game.step(DT)
		var done := true
		for u in game.units:
			if u.order != "idle": done = false
			if absf(u.pos.x - Course.PASS.x) < 3 and absf(u.pos.y - Course.PASS.y) < 44:
				crossed[u.id] = true
			if game.course.project(u.pos, u.pos).distance_to(u.pos) > 0.2: return false
			for j in u.id:
				if u.pos.distance_to(game.units[j].pos) < Course.GAP - 0.01: return false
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
	_check(_settle(game) and game.units[0].pos.distance_to(game.units[1].pos) >= Course.GAP, "occupied single target")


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
