extends "res://scenes/rpg/tests/survival_rogue_refresh_test.gd"
const Trilane = preload("res://scenes/trilane/battle.gd")


func _battle(seed_value: int) -> B:
	return Trilane.new(seed_value)
