extends "res://scenes/hunt/loadout.gd"
const Balance = preload("res://scenes/adventure/balance.gd")
var balance: Balance


func _init(config: Balance) -> void:
	balance = config
	super(false)
	reroll_enabled = false
	uses_secret_shop = true
	loot_sale_percent = 10
	shop_hint = "靠近神秘商店购买高级材料"


func item_description(id: int) -> String:
	return super(id) + balance.item_note(id)


func set_hero(index: int) -> void:
	super(index)
	# The parent selects the unmodified archetype each time, even after a switch.
	base = balance.hero_base(index, base)
	_rebuild()


func stats_for(equipped: Array) -> Dictionary:
	var result := super(equipped)
	balance.apply_items(result, equipped)
	return result
