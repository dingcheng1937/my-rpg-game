extends SceneTree
## Simulate scene-independent state changes. The viewport replay also wins both
## paths without manipulating health, time, offers or battle results.

const Run = preload("res://prototypes/expedition/run.gd")
const Field = Run.Field
const Stage = Field.Stage
const Phase = Run.Phase
const Boon = Field.Boon
const DT := 1.0 / 60.0

var run := Run.new()
var b := run.field
var checks := 0
var failures := 0


func _initialize() -> void:
	_carry_over()
	_routes()
	_boons()
	_endings()
	print("Expedition run: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _tick(n := 1) -> void:
	for i in n: b.step(DT)


func _clear() -> void:
	b.started = true
	for enemy in b.units:
		if enemy.team == 1: b._hit(enemy, 999)
	_tick()
	_check(run.resolve(), "fight resolves once")
	_check(not run.resolve(), "repeated ticks cannot score twice")


func _carry_over() -> void:
	_check(run.phase == Phase.TITLE and not run.resolve(), "title")
	run.begin(152)
	_check(b.party == 3 and b.units.size() == 5 and b.total_enemies == 2, "three against two")
	_check(not run.claim(0) and not run.travel(Run.Route.FIRE), "no skips")
	b._hit(b.units[0], 200)
	b._hit(b.units[1], 174)
	b._hit(b.units[2], 25)
	b.cooldowns[0] = 2
	_clear()
	_check(run.logbook[0].health == [0,1,150] and run.logbook[0].hp == 151, "log before recovery")
	_check(run.health == [36,53,150], "one floor, including the fallen archer")
	var offers := run.offers.duplicate()
	_check(not run.claim(-1) and not run.claim(3) and run.offers == offers, "invalid choice")
	_check(run.claim(1) and not run.claim(1) and run.boons == [offers[1]], "exactly one choice")
	_check(b.stage == Stage.CROSSING and b.ready(0) and not b.started, "new fight, fresh spells")
	_check(b.units[0].hp == 36 and b.units[1].hp == 53 and b.units[2].hp == 150, "per-unit hp")
	_check(b.boons == run.boons and b.total_enemies == 3, "apply the selected boon")
	_clear()
	run.claim(0)
	_check(run.phase == Phase.FORK and not run.travel(Run.Route.NONE), "fork waits for route")
	run.travel(Run.Route.FIRE)
	_check(b.squad_status().hp == 470 and run.boons.size() == 2, "camp heals everyone")
	_check(run.logbook[0].health == [0,1,150], "camp did not rewrite report")
	run.begin(152)
	_clear()
	_check(run.offers == offers, "same seed reproduces offers")


func _routes() -> void:
	var seen := {}
	for seed_value in 40:
		run.begin(seed_value)
		for n in 3:
			if n == 2:
				var carried := run.health.duplicate()
				_check(run.travel(Run.Route.ELITE) and not run.travel(Run.Route.FIRE), "route locks")
				_check(b.stage == Stage.ELITE and b.squad_status().hp == carried[0] + carried[1] + carried[2],
						"elite preserves injuries")
			b._hit(b.units[0], 22)
			_clear()
			var distinct := {}
			for choice in run.offers:
				distinct[choice] = true
				seen[choice] = true
				_check(choice not in run.boons, "no repeats from previous rewards")
			_check(distinct.size() == 3 and run.offers.size() == 3, "three distinct options")
			_check(run.claim((n + seed_value) % 3), "can take each slot")
		_check(b.stage == Stage.PASS and run.boons.size() == 3, "extra boon only after victory")
		_check(b.units.size() == 4 and b.flank_remaining() == 3.0, "new reserves")
	_check(seen.size() == Field.BOONS.size(), "all rewards reachable")
	_check(Field.BLADE.damage == 30 and Field.BOW.damage == 20, "no edits to shared stats")


func _boons() -> void:
	b.prepare(Stage.OUTPOST, [120,175,175], [Boon.GUARD, Boon.EDGE, Boon.AMBUSH])
	b._hit(b.units[1], 34)
	b._hit(b.units[1], 34)
	b._hit(b.units[2], 18)
	_check(b.units[1].hp == 139 and b.units[2].hp == 175, "per-sword one-hit guard")
	var foe := b.units[3]
	b._release(b.units[1], foe)
	b._release(b.units[2], foe)
	_check(foe.hp == foe.max_hp - 96, "two sharpened hits, only one opener")

	b.prepare(Stage.OUTPOST, [60,120,0], [Boon.FEAST, Boon.SPRING, Boon.NOVA])
	b.cast(Field.Spell.BLINK, b.units[0].pos + Vector2.RIGHT * 90)
	_tick(8)
	_check(b.units[0].hp == 76 and b.units[1].hp == 136 and b.units[2].hp == 0, "blink heals living only")
	b.cast(Field.Spell.WELL, b.units[3].pos)
	_tick(17)
	_check(b.units[3].hp == b.units[3].max_hp - 36, "nova precedes first pulse")
	b._hit(b.units[3], 999)
	b._hit(b.units[3], 999)
	_check(b.units[0].hp == 85 and b.units[1].hp == 145 and b.units[2].hp == 0, "one heal per kill")

	b.prepare(Stage.OUTPOST, [120,175,175], [Boon.CHAIN, Boon.SALVO])
	foe = b.units[3]
	b.stop([1,2])
	b.cast(Field.Spell.HOOK, foe.pos)
	for i in 88:
		_tick()
		if foe.has("bound_until"): break
	_check(foe.get("bound_until", 0.0) > b.elapsed, "hook landed and marked enemy")
	var before := int(foe.hp)
	b._release(b.units[1], foe)
	_check(foe.hp == before - 54, "marked target takes bonus damage")
	b.elapsed += 3.1
	before = int(foe.hp)
	b._release(b.units[1], foe)
	_check(foe.hp == before - 30, "mark expires")
	b.prepare(Stage.CROSSING, [120,175,175], [Boon.SALVO])
	for i in 3: b._release(b.units[0], b.units[3])
	_check(b.arrows[1].damage == 20 and b.arrows[2].damage == 75, "salvo stays on third arrow")


func _endings() -> void:
	run.begin(7)
	_clear()
	run.claim(0)
	_clear()
	run.claim(1)
	run.travel(Run.Route.FIRE)
	b.started = true
	b._hit(b.units[3], 999)
	_tick(179)
	_check(not run.resolve() and b.result == "", "killing the front does not skip reinforcements")
	_tick()
	_check(b.units.size() == 6 and b.flank_remaining() == 0.0, "reinforcements arrive")
	_clear()
	_check(run.phase == Phase.VICTORY and run.offers.is_empty() and run.logbook.size() == 3, "no terminal loot")
	run.begin(8)
	_check(run.health == Field.MAX_HP and run.route == Run.Route.NONE and run.logbook.is_empty()
			and run.boons.is_empty() and b.boons.is_empty() and b.flank_remaining() == 0, "clean restart")
	b.started = true
	b.volley = {"to": b.units[0].pos, "left": 0.2}
	for i in b.units.size():
		b._hit(b.units[i], 100 if i == 0 else 999)
	_tick()
	_check(not run.resolve(), "arrows still in flight")
	_tick(18)
	_check(run.resolve() and run.phase == Phase.DEFEAT and run.health == [0,0,0], "last shot wipes squad")
	_check(run.offers.is_empty() and not run.claim(0) and not run.travel(Run.Route.FIRE), "no heal after wipe")
