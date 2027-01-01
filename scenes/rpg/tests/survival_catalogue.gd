extends "res://scenes/hunt/tests/catalogue.gd"
## Use the same party descriptions and default bindings as the in-game shop.
const Survival = preload("res://scenes/rpg/survival/battle.gd")
const Bindings = preload("res://scenes/rpg/survival/bindings.gd")


func _initialize() -> void:
	var build := Survival.TeamBuild.new()
	var keys := "、".join(Bindings.new().names(4,6))
	await _generate("小队追猎 6.83d","先用 **F1～F6** 选持有者，按 **G** 搜索物品。按 **B** 管理共享背包。",keys,"小队",build.item_description)
