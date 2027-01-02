extends "res://scenes/rpg/tests/survival_rogue_route_test.gd"
const Trilane = preload("res://scenes/trilane/battle.gd")


func _pilot(seed_value: int) -> Pilot:
	return Pilot.new(seed_value,3,"trail",Trilane.new(seed_value))
