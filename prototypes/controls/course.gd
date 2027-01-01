extends RefCounted
## Obstacles, walkable limits and route finding share world coordinates.
## Grid points are only waypoints. A clear click keeps its exact coordinates.

const SIZE := Vector2(1792, 1088)
const START := Vector2(536, 544)
const PASS := Vector2(896, 544)
const EAST := Vector2(1256, 544)
const FOOT := 15.0
# Separate shoulder spacing from the footprint between passing units.
const SPACING := 28.0
const GAP := 18.0
const CELL := 8
const LIMITS := Rect2(64, 120, 1664, 864)

var obstacles: Array[Dictionary] = []
var _grid := AStarGrid2D.new()


func _init() -> void:
	_grid.region = Rect2i(Vector2i(LIMITS.position / CELL), Vector2i(LIMITS.size / CELL) + Vector2i.ONE)
	_grid.cell_size = Vector2.ONE * CELL
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	# 116 px between the boulders, 86 px between the two foot-clearance lines.
	_add(PASS + Vector2(0, -164), 106, "rock")
	_add(PASS + Vector2(0, 164), 106, "rock")
	_add(Vector2(349, 331), 78, "tree")
	_add(Vector2(615, 262), 60, "tree")
	_add(Vector2(591, 772), 64, "rock")
	_add(Vector2(281, 824), 81, "tree")
	_add(Vector2(1210, 337), 65, "rock")
	_add(Vector2(1482, 260), 82, "tree")
	_add(Vector2(1183, 834), 73, "tree")
	_add(Vector2(1435, 729), 70, "tree")


func _add(p: Vector2, radius: float, kind: String) -> void:
	obstacles.append({"pos": p, "radius": radius, "kind": kind})
	_stamp(p, radius + FOOT, [])


func project(point: Vector2, from: Vector2, extra := 0.0) -> Vector2:
	var bounds := LIMITS.grow(-extra)
	var p := point.clamp(bounds.position, bounds.end)
	for rock in obstacles:
		var radius: float = rock.radius + FOOT + extra
		if p.distance_squared_to(rock.pos) >= radius * radius: continue
		var normal: Vector2 = p - rock.pos
		if normal.is_zero_approx(): normal = from - rock.pos
		if normal.is_zero_approx(): normal = Vector2.RIGHT
		return rock.pos + normal.normalized() * (radius + 0.1)
	return p


func clear(a: Vector2, b: Vector2, waiting: PackedVector2Array, space := SPACING) -> bool:
	for rock in obstacles:
		var p := Geometry2D.get_closest_point_to_segment(rock.pos, a, b)
		if p.distance_to(rock.pos) < rock.radius + FOOT - 0.01: return false
	for center in waiting:
		var p := Geometry2D.get_closest_point_to_segment(center, a, b)
		if p.distance_squared_to(center) < space * space - 0.01: return false
	return true


func _stamp(center: Vector2, radius: float, marked: Array[Vector2i]) -> void:
	var cell := Vector2i((center / CELL).round())
	var span := ceili((radius + 3) / CELL)
	for y in range(cell.y - span, cell.y + span + 1):
		for x in range(cell.x - span, cell.x + span + 1):
			var id := Vector2i(x, y)
			if not _grid.is_in_boundsv(id) or _grid.is_point_solid(id): continue
			if center.distance_to(Vector2(id * CELL)) >= radius + 1.0: continue
			_grid.set_point_solid(id)
			marked.append(id)


func _anchor(p: Vector2, waiting: PackedVector2Array, space: float) -> Vector2i:
	var cell := Vector2i((p / CELL).round())
	for r in 4:
		var best := Vector2i.ZERO
		var distance := INF
		for y in range(cell.y - r, cell.y + r + 1):
			for x in range(cell.x - r, cell.x + r + 1):
				var id := Vector2i(x, y)
				if not _grid.is_in_boundsv(id) or _grid.is_point_solid(id): continue
				var q := Vector2(id * CELL)
				if p.distance_squared_to(q) < distance and clear(p, q, waiting, space):
					distance = p.distance_squared_to(q)
					best = id
		if best != Vector2i.ZERO: return best
	return Vector2i.ZERO


func path(a: Vector2, b: Vector2, waiting := PackedVector2Array(), space := SPACING) -> PackedVector2Array:
	if clear(a, b, waiting, space): return PackedVector2Array([b])
	# Mark only free cells so removing temporary blockers preserves the rocks.
	var marked: Array[Vector2i] = []
	for center in waiting: _stamp(center, space, marked)
	var start := _anchor(a, waiting, space)
	var end := _anchor(b, waiting, space)
	var points := PackedVector2Array()
	if start != Vector2i.ZERO and end != Vector2i.ZERO:
		points = _grid.get_point_path(start, end)
	for id in marked: _grid.set_point_solid(id, false)
	if points.is_empty():
		# A gap between two parked feet can fall entirely between grid
		# samples. Try a short, continuous sidestep out of that pocket.
		if space == GAP:
			for i in 16:
				var side := project(a + Vector2.from_angle(TAU * i / 16) * FOOT, a)
				if clear(a, side, waiting, space) and clear(side, b, waiting, space):
					return PackedVector2Array([side, b])
		return points
	points.append(b)
	var result := PackedVector2Array()
	var origin := a
	var i := 0
	while i < points.size():
		var last := points.size() - 1
		while last > i and not clear(origin, points[last], waiting, space): last -= 1
		origin = points[last]
		result.append(origin)
		i = last + 1
	return result
