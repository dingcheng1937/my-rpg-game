extends SceneTree
const MainScene = preload("res://scenes/dota_full/main.tscn")
func _initialize() -> void:
	await process_frame
	var m = MainScene.instantiate()
	root.add_child(m)
	for i in range(5): await process_frame
	print("phase=", m.phase, " hud.phase=", m.hud.phase, " hud.visible=", m.hud.visible,
		" hud.size=", m.hud.size, " hud.modulate=", m.hud.modulate,
		" z=", m.hud.z_index)
	print("world.visible=", m.world.visible, " world.z=", m.world.z_index,
		" world.modulate=", m.world.modulate, " camera=", m.camera.position, " zoom=", m.camera.zoom)
	print("cards=", m.sel.get("cards", []).size(), " sim.clock=", m.sim.clock, " player=", m.sim.player_hero.get("name", ""))
	quit(0)
