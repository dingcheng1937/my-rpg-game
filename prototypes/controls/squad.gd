extends RefCounted
## Standalone movement simulation. The existing formation and queue scripts
## only need the small command interface below, not a battle or a loadout.

const Course = preload("res://prototypes/controls/course.gd")
const Formation = preload("res://scenes/rpg/tactics/formation.gd")
const Orders = preload("res://scenes/rpg/tactics/command_queue.gd")
const SPEED := 244.0
const TURN := 6.0 * PI

signal notice(message: String)
var phase := "fight" # CommandQueue's active-input phase.
var course := Course.new()
var queue := Orders.new()
var units: Array[Dictionary] = []
var _forecast: Array[Dictionary] = []


func _init(count := 3) -> void:
	reset(count)


func reset(count: int) -> void:
	units.clear()
	queue = Orders.new()
	for i in count:
		var offset := Vector2.ZERO
		if count == 3: offset = [Vector2(34, 0), Vector2(-32, -38), Vector2(-32, 38)][i]
		if count == 6: offset = Vector2(33 - (i % 2) * 66, (floori(i / 2.0) - 1) * 62)
		var pos := Course.START + offset
		units.append({
			"id": i, "party_index": i, "hp": 1, "stun": 0, "name": str(i + 1),
			"pos": pos, "goal": pos, "dir": Vector2.RIGHT, "order": "idle",
			"path": PackedVector2Array(), "distance": 0.0, "walking": false, "wait": 0.0
		})


func command_units() -> Array[Dictionary]:
	return _forecast if not _forecast.is_empty() else units


func _outside(p: Vector2, origin: Vector2) -> Vector2:
	# Leave a lane behind the formation. A back rank parked flush against
	# a rock can otherwise trap an arriving (or departing) teammate.
	return course.project(p, origin, Course.GAP + Course.CELL)


func _vacant(p: Vector2, u: Dictionary) -> Vector2:
	# A single-unit order deliberately bypasses Formation's slot search.
	for ring in 6:
		var count := maxi(1, 8 * ring)
		for i in count:
			var candidate := course.project(p + Vector2.from_angle(i * TAU / count) * ring * 18, u.pos)
			var taken := false
			for other in units:
				if other.id == u.id: continue
				if candidate.distance_to(other.goal) < Course.SPACING:
					taken = true
					break
			if not taken: return candidate
	return u.pos


func move(selection: Array[int], point: Vector2, append: bool) -> void:
	if selection.is_empty(): return
	var actors: Array[Dictionary] = []
	if append:
		# Assign the next formation from the end of the preceding leg,
		# even if the player entered every waypoint on the same tick.
		for u in units:
			var plans := queue.plans_for(u.id)
			var future: Vector2 = u.goal if plans.is_empty() else plans.back().point
			_forecast.append({"id": u.id, "pos": future, "order": "idle", "hp": 1})
	for i in selection: actors.append(command_units()[i])
	var slots := Formation.destinations(self, actors, point)
	_forecast.clear()
	# The whole selection departs together. Only plan around parked neighbors.
	for i in selection: units[i].departing = true
	for i in selection:
		var u := units[i]
		var goal: Vector2 = slots[u.id]
		if actors.size() == 1: goal = _vacant(goal, u)
		queue.issue(self, u, {"action": "move", "point": goal, "target": -1}, append, false)
	for i in selection: units[i].erase("departing")


func stop(selection: Array[int]) -> void:
	for i in selection:
		queue.clear(i)
		_rest(units[i])


func _rest(u: Dictionary) -> void:
	u.path = PackedVector2Array()
	u.order = "idle"
	u.walking = false
	u.wait = 0.0
	u.goal = u.pos


func command_for(u: Dictionary, _action: String, point: Vector2, _target: int) -> bool:
	var waiting := PackedVector2Array()
	for other in units:
		if other.id != u.id and not other.has("departing") and other.order == "idle":
			waiting.append(other.pos)
	var route := course.path(u.pos, point, waiting)
	if route.is_empty(): route = course.path(u.pos, point)
	if route.is_empty(): return false
	u.order = "move"
	u.space = Course.SPACING
	u.goal = point
	u.path = route
	u.wait = 0.0
	return true


func step(dt: float) -> void:
	for u in units:
		if u.order == "move": _advance(u, dt)
	queue.advance(self)


func _advance(u: Dictionary, dt: float) -> void:
	u.walking = false
	var pos: Vector2 = u.pos
	var next: Vector2 = u.path[0]
	var turn: float = u.dir.angle_to(next - pos)
	u.dir = u.dir.rotated(clampf(turn, -TURN * dt, TURN * dt)).normalized()
	if absf(turn) > TURN * dt: return
	var candidate := pos.move_toward(next, SPEED * dt)
	for other in units:
		if u.id == other.id: continue
		if candidate.distance_squared_to(other.pos) < u.space * u.space:
			# Let a crossing unit pass. Replan around a stationary or blocked
			# neighbor; never push a stopped unit out of the way.
			u.wait += dt
			if u.wait > 0.12 + 0.02 * u.id: _detour(u)
			return
	u.wait = 0.0
	u.pos = candidate
	u.distance += pos.distance_to(candidate)
	u.walking = candidate != pos
	if candidate == next:
		u.path.remove_at(0)
		if u.path.is_empty(): _rest(u)


func _detour(u: Dictionary) -> void:
	var waiting := PackedVector2Array()
	var occupied := false
	for other in units:
		if u.id == other.id: continue
		if other.order == "idle" and u.goal.distance_to(other.pos) < Course.SPACING:
			u.goal = _vacant(u.goal, u)
		if u.goal.distance_to(other.pos) < Course.GAP: occupied = true
		waiting.append(other.pos)
	if occupied:
		# A teammate trying to leave our slot needs space to turn around.
		# Back up before retrying, without changing anyone else's order.
		var away: Vector2 = u.goal.direction_to(u.pos)
		for angle in [0.0, PI / 2, -PI / 2]:
			var back := course.project(u.pos + away.rotated(angle) * 40.0, u.pos)
			if back.distance_to(u.pos) > 24 and course.clear(u.pos, back, waiting, u.space):
				u.path = course.path(back, u.goal)
				u.path.insert(0, back)
				break
	else:
		var route := course.path(u.pos, u.goal, waiting, u.space)
		if route.is_empty() and u.space == Course.SPACING:
			u.space = Course.GAP
			route = course.path(u.pos, u.goal, waiting, u.space)
		if not route.is_empty(): u.path = route
	u.wait = 0.0
