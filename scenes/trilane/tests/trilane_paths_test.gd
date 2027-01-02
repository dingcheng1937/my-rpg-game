extends SceneTree
const Valley = preload("res://scenes/trilane/valley.gd")
const ROUTES := {
	"上路":[[86,418],[65,221],[63,97],[263,82],[438,95]],
	"中路":[[86,418],[163,335],[231,271],[256,256],[315,217],[369,158],[438,95]],
	"下路":[[86,418],[198,469],[419,455],[450,290],[438,95]],
	"河道":[[115,175],[167,183],[199,223],[231,271],[283,272],[367,259]],
	"横穿野区":[[114,232],[211,159],[253,203],[369,158],[367,259],[256,408]],
}
var checks := 0
var failures := 0


func _check(ok: bool, why: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(why)


func _leg(a: Vector2, b: Vector2) -> float:
	var path := Valley.path(a,b)
	_check(not path.is_empty() and path[-1] == b,"missing route %s → %s" % [a,b])
	var total := 0.0
	var start := a
	for point in path:
		_check(Valley.clear(start,point) and Valley.clear(point,start),"illegal shortcut %s → %s" % [start,point])
		var span := start.distance_to(point)
		# Sample independently of the grid ray traversal.
		var n := maxi(1,ceili(span/(Valley.CELL*0.25)))
		for i in n:
			if not Valley.space(Valley.cell(start.lerp(point,float(i)/n))):
				_check(false,"walk through wall from %s to %s" % [start,point])
				break
		total += span
		start = point
	return total


func _march(a: Vector2, b: Vector2) -> bool:
	var unit := {"pos":a}
	for frame in 7200:
		var next := Valley.waypoint(unit,b)
		var p: Vector2 = unit.pos.move_toward(next,300.0*Valley.Skills.SCALE/60.0)
		if not Valley.space(Valley.cell(p)) or p == unit.pos: return false
		unit.pos = p
		if p == b: return true
	return false


func _initialize() -> void:
	Valley.prepare()
	_check(Valley.SIZE.is_equal_approx(Vector2.ONE * 4784.128),"map scale")
	_check(Valley.clearance.size()==512*512 and Valley.clearance.count(0)==118121,"connected cells")
	var towers: PackedVector2Array = Valley.Atlas.get_meta("towers")
	var bases: PackedVector2Array = Valley.Atlas.get_meta("bases")
	_check(towers.size()==22 and bases.size()==2 and bases[0]==Vector2(80,448) and bases[1]==Vector2(418,104),"landmarks")
	for p in towers + bases:
		var q := p * Valley.CELL
		var edge := Valley.landing(q)
		_check(not Valley.space(Valley.cell(q)) and Valley.space(Valley.cell(edge))>0 and q.distance_to(edge)<100,"footprint %s" % p)
	for corner in [Vector2.ZERO,Vector2(1,0),Vector2.ONE,Vector2(0,1)]:
		var q := Valley.landing(corner*Valley.SIZE)
		_check(Valley.space(Valley.cell(q))>0,"edge %s" % corner)
		_leg(Valley.HOME,q)
	for key in ROUTES:
		var last := Vector2.INF
		var distance := 0.0
		for v in ROUTES[key]:
			var p := Valley.center(Vector2i(v[0],v[1]))
			if last.is_finite():
				distance += _leg(last,p)
				_leg(p,last)
				_check(_march(last,p) and _march(p,last),"walk both ways %s → %s" % [last,p])
			last = p
		print(key," · distance ",roundi(distance))
	var random := RandomNumberGenerator.new()
	random.seed = 683
	for i in 60:
		var a := Valley.landing(Vector2(random.randf(),random.randf())*Valley.SIZE)
		var b := Valley.landing(Vector2(random.randf(),random.randf())*Valley.SIZE)
		_leg(a,b)
		_check(_march(a,b),"follow path %s → %s" % [a,b])
	print("Trilane paths: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
