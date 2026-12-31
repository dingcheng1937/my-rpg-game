extends SceneTree

func _initialize() -> void:
	await process_frame
	var player = load("res://scenes/player/player.tscn").instantiate()
	player.damage = 10.0
	player.crit_chance = 100.0
	player.crit_damage = 50.0
	var hit: float = player.get_damage(2.0)
	player.free()
	print("@event ",var_to_bytes(hit).hex_encode())
	if hit != 18.0:
		quit(1)
		return
	var health := HealthComponent.new()
	root.add_child(health)
	var history := []
	health.on_health_changed.connect(func(value): history.append(value))
	health.on_dead.connect(func(): history.append("dead"))
	health.setup(100.0)
	health.take_damage(30.0)
	health.heal(80.0)
	health.take_damage(140.0)
	health.take_damage(1.0)
	print("@event ",var_to_bytes(history).hex_encode())
	quit(0 if history == [70.0,100.0,0.0,"dead"] else 1)
