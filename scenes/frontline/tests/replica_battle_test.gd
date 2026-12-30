extends SceneTree
## Godot --headless --path . --script res://scenes/frontline/tests/replica_battle_test.gd
const Battle = preload("res://scenes/frontline/replica_battle.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	var sim := Battle.new()
	sim.setup(7)
	var step := 1.0 / 60.0
	var limit := 180.0
	while sim.time < limit and sim.winner == "":
		sim.step(step)
	_check(sim.time < limit, "battle concludes within 180 seconds")
	_check(sim.winner != "", "a winner is decided")
	_check(sim.fighters[0].casts >= 3, "Crystal Maiden casts skills")
	_check(sim.fighters[1].casts >= 3, "Axe casts skills")
	_check(sim.fighters[0].damage_dealt > 0.0 and sim.fighters[1].damage_dealt > 0.0,
			"both heroes deal damage")
	var seen := {}
	for ev in sim.events:
		var text: String = ev.text
		for name in ["水晶新星", "冰封禁制", "极寒领域", "狂战士的怒吼", "战斗饥渴", "淘汰之刃", "反击螺旋"]:
			if text.contains(name): seen[name] = true
	for name in ["水晶新星", "冰封禁制", "极寒领域", "狂战士的怒吼", "战斗饥渴", "淘汰之刃"]:
		_check(seen.has(name), "skill triggered: " + name)
	print("Auto-battle: %s wins at %.1fs | casts %d vs %d | damage %.0f vs %.0f" % [
		sim.winner, sim.time, sim.fighters[0].casts, sim.fighters[1].casts,
		sim.fighters[0].damage_dealt, sim.fighters[1].damage_dealt])
	for ev in sim.events.slice(maxi(0, sim.events.size() - 12)):
		print("  %5.1fs  %s" % [ev.t, ev.text])
	print("Replica auto-battle: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
