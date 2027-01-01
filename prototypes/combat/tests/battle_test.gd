extends SceneTree
## Exactly the same fixed-rate inputs drive the practice window and these drills.
const Battle = preload("res://prototypes/combat/battle.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures := 0
var b := Battle.new()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _ticks(count: int) -> void:
	for i in count: b.step(DT)


func _initialize() -> void:
	_timing()
	_melee()
	_follow_swing()
	_kiting()
	_orders()
	_sight()
	_squad()
	print("Combat battle: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _timing() -> void:
	var u := b.units[0]
	var post := b.units[1]
	_ticks(300)
	_check(not b.started and b.hits == 0, "wait for the first order")
	b.attack([0], 1)
	_ticks(11)
	_check(u.windup > 0.9 and u.shots == 0, "bow windup lasts twelve ticks")
	b.move([0], u.pos + Vector2.RIGHT * 12, false)
	_ticks(90)
	_check(u.shots == 0 and b.hits == 0 and b.cancels == 1, "movement before release cancels without phantom damage")
	for i in 12:
		b.attack([0], 1)
		_ticks(1)
	_check(u.shots == 1 and b.arrows.size() == 1 and post.hp == post.max_hp, "repeated attack clicks do not reset draw or hit early")
	var at_shot: Vector2 = u.pos
	b.move([0], u.pos + Vector2.RIGHT * 40, false)
	_ticks(1)
	_check(u.pos.x > at_shot.x and u.swing == 0 and u.timer > 0, "first recovery tick permits movement")
	b.attack([0], 1)
	_ticks(46)
	_check(b.hits == 1 and b.damage == 20 and u.shots == 1, "travel hits once, move and retarget cannot bypass attack interval")
	_ticks(1)
	_check(u.shots == 2 and absf(u.gap - 0.8) < 0.00001, "release-to-release cadence is 48 ticks")
	b.stop([0])
	_ticks(120)
	_check(b.hits == 2 and u.shots == 2 and b.cancels == 1, "stop preserves the arrow in flight and suppresses auto-attack")
	b.attack([0], 1)
	_ticks(12)
	b.start(Battle.Drill.DUMMY, true)
	_ticks(80)
	_check(b.arrows.is_empty() and b.damage == 0 and b.elapsed == 0.0, "reset removes in-flight attacks")
	b.attack([0], 1)
	_ticks(4800)
	_check(b.hits == 100 and b.damage == 2000 and b.units[1].hp == 400, "100 shots without rate drift, double hits or a dead dummy")


func _melee() -> void:
	b.start(Battle.Drill.DUMMY, false)
	var u := b.units[0]
	var post := b.units[1]
	var start: Vector2 = u.pos
	b.attack([0], 1)
	for i in 120:
		_ticks(1)
		if u.windup > 0: break
	_check(u.pos.x > start.x and u.pos.distance_to(post.pos) <= Battle.BLADE.reach, "approach before melee windup")
	_ticks(7)
	_check(b.hits == 0, "melee does not hit on frame eight")
	b.stop([0])
	_ticks(20)
	_check(b.cancels == 1 and b.hits == 0, "stop cancels pending melee")
	b.attack([0], 1)
	_ticks(9)
	_check(b.hits == 1 and b.damage == 30 and b.arrows.is_empty(), "melee contact on frame nine")
	_ticks(39)
	_check(b.hits == 2 and absf(u.gap - 0.65) < 0.00001, "39-tick melee cadence")
	b.move([0], start, false)
	_ticks(18)
	_check(u.pos.x < post.pos.x - Battle.BLADE.reach and b.hits == 2, "back away during melee recovery")


func _follow_swing() -> void:
	b.start(Battle.Drill.DUMMY, false)
	var u := b.units[0]
	var post := b.units[1]
	post.pos = u.pos + Vector2.RIGHT * Battle.BLADE.reach
	b.attack([0], 1)
	var legal := true
	# Move the target at raider speed after each windup tick.
	for i in 9:
		if i > 0: post.pos += Vector2.RIGHT * Battle.CHASE_SPEED * DT
		var before: Vector2 = u.pos
		_ticks(1)
		if u.pos.distance_to(before) > Battle.SPEED * DT + 0.001: legal = false
		if i < 8 and b.hits != 0: legal = false
	_check(legal and b.hits == 1 and b.cancels == 0, "follow a moving target at normal speed and strike on tick nine")
	_check(u.pos.distance_to(post.pos) <= Battle.BLADE.reach, "following a swing never extends melee reach")
	_ticks(38)
	post.pos += Vector2.RIGHT * 12
	_ticks(1)
	_check(b.hits == 1 and b.cancels == 1 and u.windup == 0, "a target beyond one step still escapes the swing")


func _kiting() -> void:
	for kite in [false, true]:
		b.start(Battle.Drill.CHASE, true)
		var u := b.units[0]
		var foe := b.units[1]
		var next := -1
		var closest := INF
		var legal := true
		b.attack([0], 1)
		for i in 900:
			if i == next: b.attack([0], 1)
			var shots: int = u.shots
			_ticks(1)
			closest = minf(closest, u.pos.distance_to(foe.pos))
			if b.result != "": break
			if u.shots > shots:
				if shots > 0 and u.gap < 0.79999: legal = false
				if kite:
					b.move([0], u.pos + Vector2.LEFT * 135, false)
					next = i + 20
		_check(legal and closest >= Battle.Course.CONTACT - 0.01, "pursuit respects attack rate and enemy collision")
		if kite:
			_check(b.result == "won" and u.hp > 0 and b.hits == 12 and b.cancels == 0, "kite to win without clipping an attack")
		else:
			_check(b.result == "lost" and u.hp == 0 and foe.hp > 0, "standing still loses to the same pursuer")
		print("Pursuit kite=", kite, " result=", b.result, " hp=", u.hp, " hits=", b.hits)


func _orders() -> void:
	b.start(Battle.Drill.DUMMY, true)
	var u := b.units[0]
	var post := b.units[1]
	var home: Vector2 = u.pos
	b.attack([0], 1)
	b.move([0], home + Vector2.DOWN * 80, true)
	_ticks(12)
	_check(u.shots == 1 and u.order == "move", "shift queues movement at release")
	_ticks(80)
	_check(b.hits == 1 and u.pos == home + Vector2.DOWN * 80, "queued move completes with no extra shot")
	b.move([0], home, false)
	b.attack([0], 1, true)
	_ticks(90)
	_check(u.pos == home and b.hits >= 2, "queued attack after walking")
	b.move([0], home - Vector2.RIGHT * 200, false)
	b.stop([0])
	_ticks(90)
	_check(u.pos == home and u.target == -1 and b.queue.plans_for(0).is_empty(), "stop clears target and queued intent")
	b.move([0], post.pos + Vector2.RIGHT * 110, false, "attack_move")
	_ticks(90)
	_check(u.target == 1 and u.intent == "attack_move" and u.pos == home, "attack-move acquires without walking past an in-range target")
	b.stop([0])
	var prev: int = u.shots
	_ticks(180)
	_check(u.shots == prev and u.target == -1, "stop keeps the bow lowered")


func _sight() -> void:
	b.start(Battle.Drill.DUMMY, true)
	var rock := b.course.obstacles[2]
	var u := b.units[0]
	var post := b.units[1]
	u.pos = rock.pos - Vector2(110, 0)
	post.pos = rock.pos + Vector2(110, 0)
	b.attack([0], 1)
	_ticks(12)
	_check(u.shots == 0 and u.order == "move", "even within reach the bow must find a clear shot")
	for i in 240:
		_ticks(1)
		if u.shots > 0: break
	_check(u.shots == 1 and b.course.clear(u.pos, post.pos, PackedVector2Array()), "walk around a boulder to shoot")


func _squad() -> void:
	b.start(Battle.Drill.SQUAD, true)
	var group: Array[int] = [0, 1, 2]
	b.attack(group, 3)
	_ticks(20)
	_check(b.units[0].target == 3 and b.units[1].target == 3 and b.units[2].target == 3, "focus fire shares one target")
	b.attack([1], 5)
	_check(b.units[1].target == 5 and b.units[0].target == 3, "independent target switch")
	b.attack([0], 2)
	_check(b.units[0].target == 3, "ignore friendly target")
	_ticks(900)
	_check(b.result == "won" and b.damage == 3 * Battle.RAIDER.hp, "finish three targets without overkill or a dead target loop")
	b.start(Battle.Drill.SQUAD, true)
	b.move(group, Battle.Course.EAST, false, "attack_move")
	_ticks(900)
	_check(b.result == "won" and b.damage == 3 * Battle.RAIDER.hp, "group attack-move acquires and switches enemies")
	b.start(Battle.Drill.SQUAD, true)
	var end: Vector2 = Battle.Course.START
	b.move(group, end, false)
	_ticks(10)
	b.stop(group)
	_ticks(1200)
	_check(b.result == "lost" and b.hits == 0, "idle enemies wake on movement and stopped units do not retaliate")
