extends SceneTree

const Field := preload("res://scenes/hero_lab/field.gd")
var failures := 0


func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", why)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var f := Field.new("H004", 6)
	for staff in [false, true]:
		f.scepter = staff
		f.reset()
		check(f.cast(3), "Laguna cast")
		f.advance(26)
		check(f.total == 0 and f.remaining("A01P") == 0, "before release")
		f.advance(1)
		check(f.hero.mp == (559 if staff else 279) and f.remaining("A01P") == 70, "map cost and cooldown")
		check(f.total == (450 if staff else 0), "scepter impact")
		f.advance(15)
		check(f.total == (450 if staff else 337.5), "map observed damage")
		check(not f.cast(3), "cooldown")
	f.scepter = false
	f.immune = true
	f.reset()
	check(not f.cast(3) and f.hero.mp == 559, "magic immunity")
	f.immune = false
	f.reset()
	f.cast(1)
	f.advance(26)
	f.stop()
	f.advance(50)
	check(f.hero.mp == 559 and f.total == 0, "cancelled spell")
	f.cast(1)
	f.advance(56)
	check(f.total == 0, "delayed stun")
	f.advance(1)
	check(f.total == 90.0 and f.has(f.dummy, "眩晕"), "stun damage")
	check(f.stat(f.hero, "ias") == 40 and f.stat(f.hero, "stacks") == 1, "fiery soul")
	f.reset()
	f.cast(1)
	f.advance(27)
	f.dummy.pos.y += 260
	f.advance(30)
	check(f.total == 0 and not f.has(f.dummy, "眩晕"), "dodge released ground spell")
	f.select("Nfir", 16, false)
	for i in 3:
		check(f.cast(i), "raze cast %d" % i)
		f.advance(40)
		check(f.hits == i, "raze delay")
		f.advance(1)
		check(f.hits == i + 1, "raze impact")
	check(f.total == 731.25 and f.cooldowns.size() == 3, "triple raze")
	f.reset(700)
	f.cast(0)
	f.advance(41)
	check(f.total == 0 and f.hero.mp == 549, "short raze misses")
	f.reset(200)
	f.Kits.set_souls(f, 36)
	check(f.stat(f.hero, "dmg") == 72 and is_equal_approx(f.armor(f.dummy), -0.38), "souls and aura")
	f.cast(3)
	f.advance(190)
	check(f.hits > 1 and f.total > 120, "requiem waves")
	f.reset()
	f.attack()
	f.advance(100)
	check(f.hits == 1 and f.total > 0, "one manual attack")
	f.reset(450)
	f.hit(f.dummy, 2000, "test", 2)
	f.advance(52)
	check(f.state.souls == 0, "souls in flight")
	f.advance(1)
	check(f.state.souls == 12, "hero souls arrive")
	f.select("H00U", 2, true)
	check(f.learn(3) and f.learn(0) and not f.learn(1), "learn budget")
	f.select("H00I", 2, true)
	check(not f.learn(3), "special learn gate")
	f.select("H004", 6, false)
	f.pack = true
	f.reset(450)
	f.cast(0)
	f.advance(90)
	check(f.hits == 1 and f.total == 187.5, "dragon wave")
	check(f.units[2].hp < 550 and f.units[3].hp < 550, "line reaches both creeps")
	f.advance(720)
	check(not f.has(f.hero, "炽魂"), "buff expiration")
	f.reset()
	print("field: timings, observed damage, cast cancellation, immunity, souls, learning and multi-target, failures=", failures)
	quit(1 if failures else 0)
