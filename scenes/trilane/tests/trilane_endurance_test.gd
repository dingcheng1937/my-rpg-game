extends "res://scenes/rpg/tests/survival_rogue_endurance_test.gd"
const Trilane = preload("res://scenes/trilane/battle.gd")


func _pilot(seed_value: int, count: int, style: String) -> Pilot:
	return Pilot.new(seed_value,count,style,Trilane.new(seed_value,false,count))
