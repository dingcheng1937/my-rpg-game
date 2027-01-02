extends SceneTree
const Pilot = preload("res://scenes/rpg/tests/rogue_pilot.gd")
const SEEDS := [683,3558,1,2,3,4,5,6,7,8]
var checks := 0
var failures := 0


func _check(ok: bool, why: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(why)


func _pilot(seed_value: int) -> Pilot:
	return Pilot.new(seed_value,3,"trail")


func _initialize() -> void:
	await process_frame
	for seed_value in SEEDS:
		var p := _pilot(seed_value)
		for i in 850:
			if not p.tick() or p.first_ult>0: break
		print(p.report())
		_check(p.trail_xp==[230,500,900,1400,2000],"exact XP per clear")
		_check(p.trail_levels==[2,3,4,5,6] and p.b.growth.picks==5,"level per clear")
		_check(p.seen.size()>=5 and p.seen[4].map(Pilot.R.school)==[6,7,8],"three ultimates")
		_check(p.first_ult>p.first_five and p.first_ult<168 and p.b.phase=="fight","cast before first warning")
		_check(not p.duplicate and p.kills_paid.size()==p.b.kills,"each kill paid once")
	print("Survival rogue trail: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
