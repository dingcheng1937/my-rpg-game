extends RefCounted
## Standalone movement simulation. The existing formation and queue scripts
## only need the small command interface below, not a battle or a loadout.

const Course = preload("res://prototypes/controls/course.gd")
const Formation = preload("res://scenes/rpg/tactics/formation.gd")
const Orders = preload("res://scenes/rpg/tactics/command_queue.gd")
const SPEED := 244.0
const TURN := 6.0 * PI
const STOP_SPACING := 28.0

signal notice(message: String)
var phase := "fight" # CommandQueue's active-input phase.
var course: Course
var queue := Orders.new()
var units: Array[Dictionary] = []
var _forecast: Array[Dictionary] = []


func _init(count := 3, arena := Course.new()) -> void:
	course = arena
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
			"id": i, "party_index": i, "team": 0, "hp": 1, "stun": 0, "name": str(i + 1),
			"pos": pos, "goal": pos, "dir": Vector2.RIGHT, "order": "idle",
			"path": PackedVector2Array(), "distance": 0.0, "walking": false
		})


func command_units() -> Array[Dictionary]:
	return _forecast if not _forecast.is_empty() else units


func _outside(p: Vector2, origin: Vector2) -> Vector2:
	return course.project(p, origin)


func _occupant(point: Vector2, u: Dictionary, landing: bool) -> Dictionary:
	for other in units:
		if other.id == u.id or other.hp <= 0: continue
		var ally: bool = other.team == u.team
		if ally and (not landing or other.order == "move"): continue
		var spacing := STOP_SPACING if ally else Course.CONTACT
		if point.distance_squared_to(other.pos) < spacing * spacing - 0.01: return other
	return {}


func _vacant(point: Vector2, u: Dictionary, landing: bool) -> Vector2:
	# Reserve space beside an ally only at the last leg's end. A teammate
	# standing on the click may already be gone by the time we get there.
	var other := _occupant(point, u, landing)
	if other.is_empty(): return point
	var center: Vector2 = other.pos
	var approach := center.direction_to(u.pos)
	if approach.is_zero_approx(): approach = -u.dir
	var spacing := STOP_SPACING if other.team == u.team else Course.CONTACT
	for ring in range(1, 5):
		for i in 12 * ring:
			var offset := approach.rotated(i * TAU / (12 * ring)) * ring * spacing
			var candidate := course.project(center + offset, u.pos)
			if _occupant(candidate, u, landing).is_empty(): return candidate
	return u.pos


func move(selection: Array[int], point: Vector2, append: bool, action := "move") -> void:
	if selection.is_empty(): return
	var actors: Array[Dictionary] = []
	if append:
		# Assign the next formation from the end of the preceding leg,
		# even if the player entered every waypoint on the same tick.
		for u in units:
			var plans := queue.plans_for(u.id)
			var future: Vector2 = u.goal if plans.is_empty() else plans.back().point
			_forecast.append({"id": u.id, "pos": future, "order": "idle", "hp": u.hp})
	for i in selection: actors.append(command_units()[i])
	var slots := Formation.destinations(self, actors, point)
	_forecast.clear()
	for i in selection:
		var u := units[i]
		var goal := course.project(slots[u.id], u.pos)
		queue.issue(self, u, {"action": action, "point": goal, "target": -1}, append, false)


func stop(selection: Array[int]) -> void:
	for i in selection:
		queue.clear(i)
		_rest(units[i])


func _rest(u: Dictionary) -> void:
	u.path = PackedVector2Array()
	u.order = "idle"
	u.walking = false
	u.goal = u.pos


func command_for(u: Dictionary, _action: String, point: Vector2, _target: int) -> bool:
	return _route(u, _vacant(point, u, false))


func _route(u: Dictionary, goal: Vector2) -> bool:
	var enemies := PackedVector2Array()
	for other in units:
		if other.team != u.team and other.hp > 0: enemies.append(other.pos)
	var route := course.path(u.pos, goal, enemies)
	if route.is_empty(): return false
	u.order = "move"
	u.goal = goal
	u.path = route
	return true


func step(dt: float) -> void:
	for u in units:
		if u.order == "move": _advance(u, dt)
	queue.advance(self)


func _advance(u: Dictionary, dt: float) -> void:
	u.walking = false
	var pos: Vector2 = u.pos
	if u.path.size() == 1 and pos.distance_to(u.goal) <= 2 * STOP_SPACING and queue.plans_for(u.id).is_empty():
		var landing := _vacant(u.goal, u, true)
		if landing != u.goal and not _route(u, landing):
			_rest(u)
			return
	var next: Vector2 = u.path[0]
	var turn: float = u.dir.angle_to(next - pos)
	u.dir = u.dir.rotated(clampf(turn, -TURN * dt, TURN * dt)).normalized()
	if absf(turn) > TURN * dt: return
	var candidate := pos.move_toward(next, SPEED * dt)
	# An enemy can enter the route after the order was issued. Sweep the
	# entire step before moving, even if the endpoint is beyond the enemy.
	for other in units:
		if other.team == u.team or other.hp <= 0: continue
		if Course.hits_enemy(pos, candidate, other.pos):
			# Only one of two oncoming opponents should choose a detour.
			if other.order == "move" and u.id > other.id: return
			if not _route(u, _vacant(u.goal, u, false)): _rest(u)
			return
	u.pos = candidate
	u.distance += pos.distance_to(candidate)
	u.walking = candidate != pos
	if candidate == next:
		u.path.remove_at(0)
		if u.path.is_empty(): _rest(u)
