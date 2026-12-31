extends SceneTree
const Core = preload("res://combat/core.gd")

func _initialize() -> void:
	var sim := Core.new()
	var u := {"hp":100.0, "max_hp":100.0, "mp":15.0, "windup":-1.0}
	var events := []
	sim.killed.connect(func(_actor): events.append("dead"))
	sim.hit.connect(func(_actor, n): events.append(n))
	sim.released.connect(func(_actor, slot, cost): events.append([slot,cost]))
	var cd := [0.0]
	sim.release(u,cd,0,5.0,8.5)
	Core.tick_cooldowns(cd,0.5)
	var ok: bool = u.mp == 10.0 and cd[0] == 8.0
	ok = ok and sim.damage(u,100.0,Core.Mitigation.ARMOR,10.0) == 62.5
	ok = ok and sim.damage(u,200.0,Core.Mitigation.RESISTANCE,0.25) == 37.5
	sim.damage(u,10.0)
	ok = ok and events == [[0,5.0],62.5,37.5,"dead"]
	Core.restore(u,120.0)
	ok = ok and u.hp == 100.0 and Core.armor_multiplier(-3.0) == 2.0-pow(0.94,3.0)
	ok = ok and not Core.attack(u,0.1,0.2,0.8,1.0,true)
	ok = ok and Core.attack(u,0.1,0.2,0.8,1.0,true) and is_equal_approx(u.timer,0.7)
	u.cast_left = 0.15
	u.stun = 1.5
	Core.extend_status(u, "stun", 0.5)
	Core.tick_status(u, "stun", 0.25)
	ok = ok and u.stun == 1.25 and not Core.can_pay(u, 10.0, 0.1)
	ok = ok and not Core.advance_cast(u, 0.1, 0.00001)
	ok = ok and Core.advance_cast(u, 0.1, 0.00001, true) and u.cast_left == 0.0
	# Cycle rounding differs near integer ticks in solo and squad battles.
	var solo := {"windup":0.0}
	var party := {"windup":0.0}
	Core.attack(solo,1.0,1.0,4.000005,1.0,true)
	Core.attack(party,1.0,1.0,4.000005,1.0,true,1.0,0.00001)
	ok = ok and solo.timer == 5.0 and party.timer == 4.0
	print("Combat core: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
