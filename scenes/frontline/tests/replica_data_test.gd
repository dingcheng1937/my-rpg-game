extends SceneTree
## Godot --headless --path . --script res://scenes/frontline/tests/replica_data_test.gd
const Replica = preload("res://scenes/frontline/replica_data.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	for test in [_counts, _heroes, _abilities_and_units, _items_and_creeps]:
		_check(test.call() == true, "%s completed" % test.get_method())
	print("Dota 1 replica catalog: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _counts() -> bool:
	_check(Replica.COUNTS.heroes == 112, "112 heroes")
	_check(Replica.COUNTS.abilities == 4374, "4374 abilities")
	_check(Replica.COUNTS.units == 1923, "1923 units")
	_check(Replica.COUNTS.items == 997, "997 raw items")
	_check(Replica.COUNTS.shop == 192, "192 shop items")
	_check(Replica.COUNTS.recipes == 92, "92 recipes")
	_check(Replica.COUNTS.lane_creeps == 3, "3 lane creep types")
	_check(Replica.COUNTS.neutral_units > 100, "neutral monster catalog")
	return true


func _heroes() -> bool:
	var sf := Replica.hero("Nfir")
	var lina := Replica.hero("H004")
	_check(sf.name == "影魔" and sf.skills.size() == 4, "Shadow Fiend record")
	_check(int(sf.stats.speed) == 305 and int(sf.stats.attack_range) == 500, "Shadow Fiend stats")
	_check(lina.name == "秀逗魔导士" and int(lina.stats.speed) == 295, "Lina record")
	_check(Replica.hero_skills("Nfir")[0].id == "A0FU", "skill slot order matches 6.83d")
	_check(Replica.hero("nope").is_empty(), "missing hero returns empty")
	return true


func _abilities_and_units() -> bool:
	var razes := Replica.ability("A0EY")
	_check(razes.fields.has("amcs") and razes.fields.has("acdn"), "ability numeric fields")
	var mana: Variant = razes.get("semantic", {}).get("mana_cost", {})
	_check(int(mana.get("1", 0)) == 75, "Shadowraze mana cost")
	_check(int(razes.semantic.cooldown.get("1", 0)) == 10, "Shadowraze cooldown")
	var centaur := Replica.unit("n00L")
	_check(centaur.kind == "neutral", "neutral unit classified")
	_check(centaur.stats.get("ulev", centaur.fields.get("ulev")) == 30, "ancient neutral level")
	return true


func _items_and_creeps() -> bool:
	_check(Replica.item("I000").fields.has("ipri"), "raw item parsed")
	_check(Replica.shop().size() == 192, "shop catalog parsed")
	_check(Replica.recipes().size() == 92, "recipe rules parsed")
	_check(int(Replica.lane_creep("melee").hp) == 550, "melee creep hp")
	_check(int(Replica.lane_creep("ranged").attack_range) == 500, "ranged creep range")
	_check(int(Replica.lane_creep("siege").attack_period * 10) == 27, "siege attack period")
	_check(Replica.neutral_units().size() == Replica.COUNTS.neutral_units, "neutral monster list")
	return true
