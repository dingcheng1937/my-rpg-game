extends SceneTree

# Use dedicated record paths, even if run outside the snapshot harness.
func _initialize() -> void:
	await process_frame
	var ok := true
	var town = load("res://scenes/town/town.tscn").instantiate()
	root.add_child(town)
	var health = root.get_node("Refs").player.health_component
	ok = ok and health.combat_core == town.combat_core
	var changes := []
	health.on_health_changed.connect(func(hp): changes.append(hp))
	var before: float = health.curr_health
	health.take_damage(1.0)
	ok = ok and changes == [before-1.0]
	town.free()
	for mode in ["arena_trial", "hunt", "rpg/survival"]:
		var scene := "survival" if mode == "rpg/survival" else "main"
		var game = load("res://scenes/%s/%s.tscn" % [mode,scene]).instantiate()
		var path := "user://core-fixture-%d.cfg" % Time.get_ticks_usec()
		var config := ConfigFile.new()
		# Schema in ba64239. Use distinguishable best values to catch wrong reads.
		config.set_value("arena","best",15)
		config.set_value("arena","cleared",true)
		config.set_value("hunt","best",123)
		config.set_value("hunt","quick_cast",true)
		config.set_value("survival","best",456)
		config.set_value("survival","seal",true)
		ok = config.save(path) == OK and ok
		game.record_path = path
		root.add_child(game)
		if mode == "hunt":
			ok = ok and game.best == 123 and game.quick_cast
		elif mode == "arena_trial":
			ok = ok and game.best == 15 and game.won_before
		else:
			ok = ok and game.best == 456 and game.unlocked
			for member in game.battle.actors:
				ok = ok and member.combat_core == game.battle.combat_core
		game.free()
	print("Combat integration: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
