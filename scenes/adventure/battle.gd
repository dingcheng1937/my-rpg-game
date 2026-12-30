extends "res://scenes/hunt/battle.gd"

const Adventure = preload("res://scenes/adventure/adventure.gd")
const Scenario = preload("res://scenes/adventure/scenario.gd")
var adventure: Adventure
var scenario: Scenario


func _init(run, map: Scenario, seed_value := -1) -> void:
	scenario = map
	adventure = Adventure.new(map)
	super(run,seed_value,adventure.spawn)


func _setup_world() -> void:
	obstacles = scenario.obstacles.duplicate(true)
	exploration.place_at(adventure.shop_pos, Color("0b202b",0.82))
	next_boss_at = INF
	for site in adventure.sites.values():
		if site.kind == "camp": adventure.camps[site.id] = _place(site,false)
	exploration.update(self)


func _place(site: Dictionary, boss: bool) -> Dictionary:
	var group := _create_squad(site.pos,site.level,boss,site.lineup,true)
	for unit in group.members:
		loadout.balance.tune_enemy(unit)
	return group


func spawn_guardian() -> void:
	var guard := _place(scenario.landmarks.boss,true)
	adventure.boss_id = guard.captain_id
	guard.members[0].name = adventure.boss_name


func cost(i: int) -> int:
	return loadout.balance.skill_cost(skill_id(i),super(i))


func _tick(dt: float) -> void:
	super(dt)
	if phase != "fight": return
	adventure.evaluate(self)
	if adventure.unlocked and enemy(adventure.boss_id).is_empty():
		_finish(true)
