extends RefCounted
## All positions outside this adapter use the original Hunt combat units.
## The atlas is immutable. Runs share the 512² search grid until a tree falls.
const Atlas = preload("res://scenes/trilane/valley.tres")
const Skills = preload("res://scenes/frontline/hero_data.gd")
const SIDE := 512
const CELL := 32.0 * Skills.SCALE
const SIZE := Vector2.ONE * (SIDE * CELL)
const HOME := SIZE * 0.5
const LIMIT := Vector2i(SIDE - 1, SIDE - 1)
static var _initial_clearance: PackedByteArray
static var _initial_cover: PackedByteArray
static var _initial_trees: Array[Dictionary] = []
static var _initial_grid: AStarGrid2D
static var sites := PackedVector2Array()
var grid: AStarGrid2D
var clearance: PackedByteArray
var cover: PackedByteArray
var trees: Array[Dictionary] = []
var felled := PackedVector2Array()


func _init() -> void:
	if not _initial_grid:
		_initial_clearance = _decode("clearance")
		_initial_cover = _decode("cover")
		_initial_grid = _build_grid(true)
		for art: Vector4 in Atlas.get_meta("trees"):
			var p := Vector2(art.x,art.y)*CELL
			_initial_trees.append({"pos":p,"kind":"tree","art":art})
	grid = _initial_grid
	clearance = _initial_clearance.duplicate()
	cover = _initial_cover.duplicate()
	trees = _initial_trees.duplicate()


static func _decode(key: StringName) -> PackedByteArray:
	var bytes := Marshalls.base64_to_raw(Atlas.get_meta(key)).decompress(SIDE*SIDE,FileAccess.COMPRESSION_DEFLATE)
	assert(bytes.size()==SIDE*SIDE)
	return bytes


static func _build_grid(collect_sites: bool) -> AStarGrid2D:
	var result := AStarGrid2D.new()
	result.region = Rect2i(0,0,SIDE,SIDE)
	result.cell_size = Vector2.ONE * CELL
	result.offset = result.cell_size * 0.5
	result.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	result.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	result.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	result.update()
	for y in SIDE:
		for x in SIDE:
			var free := _initial_clearance[y * SIDE + x]
			if free == 0:
				result.set_point_solid(Vector2i(x,y))
			elif free <= 2:
				# Prefer the middle of a pass without closing narrow paths.
				result.set_point_weight_scale(Vector2i(x,y),1.5 if free == 1 else 1.15)
			elif collect_sites and free >= 9 and x % 2 == 0 and y % 2 == 0:
				sites.append(center(Vector2i(x,y)))
	return result


func fell(point: Vector2) -> void:
	# Supplies already removed exactly one tree. Overlapping footprints retain
	# a reference count. A cliff or a building can never be opened by felling.
	felled.append(point)
	var trunk := Vector2i((point / CELL).round())
	var frontier: Array[int] = []
	for y in range(maxi(0,trunk.y-2),mini(SIDE,trunk.y+2)):
		for x in range(maxi(0,trunk.x-2),mini(SIDE,trunk.x+2)):
			var i := y*SIDE + x
			if cover[i] <= 1: continue
			cover[i] -= 1
			if cover[i] == 1 and (clearance[i-1] or clearance[i+1] or clearance[i-SIDE] or clearance[i+SIDE]):
				frontier.append(i)
	if frontier.is_empty(): return
	if grid == _initial_grid: grid = _build_grid(false)
	# Also open any previously enclosed pocket that now touches the main map.
	while not frontier.is_empty():
		var i: int = frontier.pop_back()
		if clearance[i]: continue
		clearance[i] = 1
		var tile := Vector2i(i%SIDE,floori(float(i)/SIDE))
		grid.set_point_solid(tile,false)
		for j in [i-1,i+1,i-SIDE,i+SIDE]:
			if cover[j] == 1 and not clearance[j]: frontier.append(j)


static func center(tile: Vector2i) -> Vector2:
	return (Vector2(tile) + Vector2(0.5,0.5)) * CELL


static func cell(point: Vector2) -> Vector2i:
	return Vector2i((point / CELL).floor())


func space(tile: Vector2i) -> int:
	if tile.x < 0 or tile.y < 0 or tile.x >= SIDE or tile.y >= SIDE: return 0
	return clearance[tile.y * SIDE + tile.x]


func landing(point: Vector2) -> Vector2:
	point = point.clamp(Vector2.ZERO,SIZE)
	var tile := cell(point).clamp(Vector2i.ZERO,LIMIT)
	if space(tile) > 0: return point
	# A click on a tree, tower or the map border lands on the nearest
	# reachable cell. Check just the contour of each expanding square.
	var best := INF
	var result := HOME
	for radius in range(1,SIDE):
		for i in range(-radius,radius+1):
			for offset in [Vector2i(i,-radius),Vector2i(i,radius),Vector2i(-radius,i),Vector2i(radius,i)]:
				var candidate: Vector2i = tile + offset
				if space(candidate) == 0: continue
				var p := center(candidate)
				var d := p.distance_squared_to(point)
				if d < best:
					best = d
					result = p
		if best <= radius * radius * CELL * CELL: break
	return result


func clear(a: Vector2, b: Vector2) -> bool:
	# Walk the grid boundaries in segment order. At an exact corner, both
	# adjacent cells must be passable, just as in AStarGrid2D.
	var here := cell(a)
	var end := cell(b)
	if space(here) == 0 or space(end) == 0: return false
	if here == end: return true
	var delta := b - a
	var step := (end - here).sign()
	# World positions use float32. A line through a corner can round to
	# either neighbour on interpolation, even with cell-centred endpoints.
	var epsilon := 0.002 / maxf(0.002,minf(absf(delta.x),absf(delta.y)))
	var tx := INF
	var ty := INF
	var dx := INF
	var dy := INF
	if step.x:
		dx = CELL / absf(delta.x)
		tx = ((here.x + int(step.x > 0)) * CELL - a.x) / delta.x
	if step.y:
		dy = CELL / absf(delta.y)
		ty = ((here.y + int(step.y > 0)) * CELL - a.y) / delta.y
	while here != end:
		if here.x == end.x or (here.y != end.y and ty < tx - epsilon):
			here.y += step.y
			ty += dy
		elif here.y == end.y or tx < ty - epsilon:
			here.x += step.x
			tx += dx
		else:
			if not space(here + Vector2i(step.x,0)) or not space(here + Vector2i(0,step.y)): return false
			here += step
			tx += dx
			ty += dy
		if not space(here): return false
	return true


func path(start: Vector2, goal: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	if clear(start,goal):
		result.append(goal)
		return result
	var raw := grid.get_point_path(cell(start),cell(goal))
	if raw.is_empty(): return result
	# Keep each segment independently walkable, including the *actual*
	# sub-cell start and end. A long order shouldn't turn at every tile.
	raw.append(goal)
	var anchor := start
	for i in range(1,raw.size()):
		if clear(anchor,raw[i]): continue
		anchor = raw[i-1]
		result.append(anchor)
	result.append(goal)
	return result


func waypoint(u: Dictionary, target: Vector2) -> Vector2:
	var p: Vector2 = u.pos
	var goal := landing(target)
	# Per-unit cursors survive repeated attack orders and expire with the unit.
	# A blink, push or a moving target can invalidate a previously clear leg.
	var route: Dictionary = u.get("valley_route",{})
	if not route.is_empty() and route.version == felled.size() and p.distance_squared_to(route.last) < CELL*CELL:
		var points: PackedVector2Array = route.points
		var i: int = route.index
		if p == points[i]: i += 1
		if i < points.size() and goal.distance_squared_to(points[-1]) < 4*CELL*CELL:
			if i < points.size()-1 or goal == points[-1]:
				route.index = i
				route.last = p
				return points[i]
	if clear(p,goal):
		u.erase("valley_route")
		return goal
	var next := path(p,goal)
	if next.is_empty(): return p
	u.valley_route = {"points":next,"index":0,"last":p,"version":felled.size()}
	return next[0]
