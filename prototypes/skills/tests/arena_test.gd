extends SceneTree

const Arena = preload("res://prototypes/skills/arena.gd")
const DT := 1.0 / 60.0
const Q := Arena.Spell.HOOK
const W := Arena.Spell.BLINK
const E := Arena.Spell.WELL
var b := Arena.new()
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _ticks(n: int) -> void:
	for i in n: b.step(DT)


func _initialize() -> void:
	_hook()
	_aim()
	_team()
	_blink()
	_well()
	_orders()
	print("Skills arena: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _hook() -> void:
	b.start(Arena.Drill.DUMMY, true)
	var u := b.units[0]
	var post := b.units[1]
	var home: Vector2 = u.pos
	var start: Vector2 = post.pos
	_check(not b.cast(Q, home) and not b.started, "no zero-length direction")
	_check(b.cast(Q, start), "begin hook")
	_ticks(11)
	_check(b.hook.is_empty() and b.cooldowns[Q] == 0, "no projectile or cost before release")
	b.move([0], home, false)
	_ticks(2)
	_check(b.casting == -1 and b.attempts == 0 and b.ready(Q), "move to cancel cast")
	b.cast(Q, start)
	_ticks(12)
	_check(not b.hook.is_empty() and b.attempts == 1 and b.damage == 0, "release on twelfth tick")
	_check(not b.cast(Q, start) and b.cooldowns[Q] == Arena.COOLDOWN[Q], "cooldown starts on release")
	b.cast(W, home + Vector2.DOWN * 140)
	_ticks(33)
	_check(b.hook.victim == 1 and b.hits == 1 and b.damage == 50, "outbound hit exactly once")
	_ticks(34)
	_check(b.hook.is_empty() and post.pos == home + Vector2.RIGHT * 35, "blink after launch keeps the original anchor")
	_check(u.pos.y == home.y + 140 and b.catches == 1, "independent blink and hook")
	_ticks(60)
	_check(post.pos == start and b.damage == 50, "practice post resets without extra damage")
	_ticks(52)
	_check(not b.ready(Q), "one tick left on hook cooldown")
	_ticks(1)
	_check(b.ready(Q), "hook available after three seconds")
	b.cast(Q, home + Vector2.UP * 200)
	_ticks(65)
	_check(b.hook.back and b.hook.victim == -1, "miss returns from maximum range")
	post.pos = u.pos + Vector2.UP * 100
	_ticks(60)
	_check(b.hook.is_empty() and b.hits == 1, "return trip cannot catch a second target")


func _aim() -> void:
	b.start(Arena.Drill.DUMMY, true)
	var post := b.units[1]
	b.moving_post = true
	b.cast(Q, post.pos)
	_ticks(120)
	_check(b.catches == 0, "fixed direction does not home on the moving post")
	b.start(Arena.Drill.DUMMY, true)
	b.moving_post = true
	b.cast(Q, b.units[1].pos + Vector2.DOWN * 95)
	_ticks(90)
	_check(b.catches == 1 and b.damage == 50, "leading the moving post succeeds")
	b.start(Arena.Drill.SQUAD, true)
	var p: Vector2 = b.units[0].pos
	b.units[1].pos = p + Vector2(280, 0)
	b.units[5].pos = p + Vector2(150, 0)
	_check(b.first_contact(p, p + Vector2(400, 0)) == 5, "nearer enemy wins even when listed last")
	b.units[1].pos = p + Vector2(120, 0)
	_check(b.first_contact(p, p + Vector2(400, 0)) == 1, "ally can intercept an enemy hook")
	b.units[1].pos.y += Arena.CATCH + 0.1
	_check(b.first_contact(p, p + Vector2(400, 0)) == 5, "outside chain width is safe")
	b.units[5].hp = 0
	_check(b.first_contact(p, p + Vector2(300, 0)) == -1, "dead units cannot intercept")


func _team() -> void:
	b.start(Arena.Drill.SQUAD, true)
	var u := b.units[0]
	var friend := b.units[1]
	friend.pos = u.pos + Vector2.RIGHT * 145
	var before: int = friend.hp
	b.cast(Q, b.units[3].pos)
	_ticks(36)
	_check(b.catches == 1 and friend.hp == before and b.damage == 0, "rescue without friendly damage")
	_check(friend.pos.distance_to(u.pos) <= 36 and b.hook.is_empty(), "ally reaches caster")
	b.start(Arena.Drill.SQUAD, true)
	b.cast(Q, b.units[3].pos)
	_ticks(53)
	var victim := b.units[3]
	_check(b.hook.victim == 3 and victim.hp == victim.max_hp - 50 and victim.shots == 0, "chasing foe caught and disabled")
	b._hit(victim, 999)
	var grave: Vector2 = victim.pos
	_ticks(50)
	_check(b.hook.is_empty() and victim.pos == grave and victim.hp == 0, "dead victim is released")
	b.start(Arena.Drill.CHASE, true)
	b.cast(Q, b.units[1].pos)
	_ticks(25)
	b.stop([0])
	_ticks(44)
	_check(b.catches == 1 and b.units[0].shots == 0, "stop cannot revoke a released hook")


func _blink() -> void:
	b.start(Arena.Drill.DUMMY, true)
	var u := b.units[0]
	var start: Vector2 = u.pos
	b.cast(W, start + Vector2.RIGHT * 600)
	_ticks(5)
	_check(u.pos == start, "no partial blink")
	_ticks(1)
	_check(u.pos == start + Vector2.RIGHT * Arena.REACH[W], "blink clamps to its radius")
	var post := b.units[1]
	_check(b.blink_end(post.pos).distance_to(post.pos) >= Arena.Course.CONTACT - 0.01, "no landing in enemy")
	var rock := b.course.obstacles[0]
	u.pos = rock.pos + Vector2.RIGHT * 105
	var edge := b.blink_end(rock.pos)
	_check(edge != rock.pos and b.course.project(edge, u.pos) == edge, "solid landing moved to legal edge")
	_check(b.blink_end(rock.pos - Vector2.RIGHT * 110) == rock.pos - Vector2.RIGHT * 110, "blink crosses terrain")


func _well() -> void:
	b.start(Arena.Drill.SQUAD, true)
	var p := Arena.Course.PASS + Vector2(200, 0)
	b.cast(E, p)
	_ticks(14)
	_check(b.well_left == 0 and b.ready(E), "windup is not the active channel")
	_ticks(1)
	_check(b.well_left == Arena.CHANNEL and not b.ready(E), "channel and cooldown start together")
	var health: int = b.units[1].hp
	_ticks(48)
	var grouped := true
	for i in range(3, 6):
		var enemy := b.units[i]
		if not b.trapped(enemy) or enemy.hp != 276 or enemy.shots > 0 or enemy.pos.distance_to(p) > 52:
			grouped = false
	_check(grouped and b.units[1].hp == health, "two pulses group three enemies without damaging allies")
	b.stop([1])
	_check(b.well_left > 0, "teammate input cannot cancel the channel")
	b.move([0], b.units[0].pos + Vector2.LEFT * 80, false)
	var damage_before := b.damage
	_ticks(30)
	_check(b.well_left == 0 and not b.ready(E) and b.damage == damage_before, "move cancels channel, retains spent cooldown")
	b.start(Arena.Drill.DUMMY, true)
	b.cast(E, b.units[1].pos)
	_ticks(135)
	_check(b.hits == 5 and b.damage == 60 and b.well_left == 0, "exactly five pulses on a full channel")
	b.start(Arena.Drill.SQUAD, true)
	b.cast(E, p)
	_ticks(20)
	b._hit(b.units[0], 999)
	_ticks(1)
	_check(b.well_left == 0 and not b.ready(Q), "death ends channel")
	b.start(Arena.Drill.DUMMY, true)
	_check(not b.started and b.ready(E) and b.hook.is_empty() and b.attempts == 0, "reset clears effects and clocks")


func _orders() -> void:
	b.start(Arena.Drill.DUMMY, true)
	var u := b.units[0]
	b.attack([0], 1)
	_ticks(26)
	_check(u.shots == 1, "first shot released before a spell")
	b.cast(W, u.pos + Vector2.DOWN * 16)
	_ticks(6)
	_check(u.target == 1 and u.intent == "attack" and u.timer > 0, "cast preserves attack target and clock")
	_ticks(50)
	_check(u.shots == 2 and u.gap >= 0.79999, "normal cadence after spell")
	b.start(Arena.Drill.DUMMY, true)
	u = b.units[0]
	var end: Vector2 = u.pos + Vector2.LEFT * 75
	b.cast(Q, b.units[1].pos)
	b.move([0], end, true)
	_ticks(11)
	_check(u.order == "cast" and b.queue.plans_for(0).size() == 1, "queued retreat waits for hook")
	_ticks(1)
	_check(u.intent == "move" and b.queue.plans_for(0).is_empty(), "release immediately hands off to retreat")
	_ticks(30) # Turn around, then cover the 75-pixel retreat.
	_check(u.pos == end and b.attempts == 1, "retreat after release")
	b.cast(E, end)
	_ticks(12)
	b.stop([0])
	_check(b.ready(E) and b.casting == -1 and u.intent == "stop", "stop before release is free")
