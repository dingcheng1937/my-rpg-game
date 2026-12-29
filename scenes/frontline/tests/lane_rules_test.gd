extends SceneTree
## Godot --headless --path . --script res://scenes/frontline/tests/lane_rules_test.gd
const Rules = preload("res://scenes/frontline/lane_rules.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music:
		music.stop()
		for frame in 12: await physics_frame
	for test in [_waves, _growth, _combat, _experience, _gold, _death]:
		_check(test.call() == true, "%s completed" % test.get_method())
	print("Frontline lane rules: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _waves() -> bool:
	_check(Rules.WAVE_PERIOD == 30.0, "half-minute waves")
	for sample in [
		[1, 3, 1, 0], [6, 3, 1, 0], [7, 3, 1, 1], [8, 3, 1, 0], [14, 3, 1, 1],
		[34, 3, 1, 0], [35, 4, 1, 1], [67, 4, 1, 0], [68, 5, 1, 0],
		[90, 5, 1, 0], [91, 5, 2, 2], [92, 5, 2, 0], [100, 5, 2, 0], [101, 6, 2, 0],
	]:
		var counts := Rules.wave_counts(sample[0])
		_check([counts.melee, counts.ranged, counts.siege] == sample.slice(1), "wave %d" % sample[0])
	return true


func _growth() -> bool:
	var melee := Rules.creep("melee", 15)
	var ranged := Rules.creep("ranged", 15)
	var cart := Rules.creep("siege", 7)
	_check(melee.hp == 550 and melee.damage == 21.0 and melee.armor == 2, "melee base")
	_check(ranged.hp == 300 and ranged.damage == 23.5 and ranged.reach == 500, "ranged base")
	_check(cart.hp == 550 and cart.damage == 40.5 and cart.reach == 690, "siege base")
	_check(Rules.creep("melee", 16).hp == 560 and Rules.creep("melee", 16).damage == 22, "first upgrade")
	_check(Rules.creep("ranged", 31).hp == 320 and Rules.creep("ranged", 31).damage == 27.5, "second upgrade")
	_check(Rules.creep("melee", 500).hp == 850 and Rules.creep("ranged", 500).damage == 83.5, "upgrade cap")
	_check(Rules.creep("siege", 490) == cart, "siege does not grow")
	for u in [melee, ranged, cart]:
		_check(u.speed == 325 and u.period > 0, "creep speed and attack period")
	return true


func _combat() -> bool:
	_check(Rules.can_deny(274.99, 550), "below half")
	_check(not Rules.can_deny(275, 550) and not Rules.can_deny(0, 550), "half and dead")
	for sample in [
		["melee", 1.0, 0.75, 0.7], ["ranged", 1.5, 0.5, 0.35],
		["siege", 1.0, 0.75, 1.5], ["tower", 1.0, 0.75, 1.5], ["hero", 1.0, 1.0, 0.5],
	]:
		var source: String = sample[0]
		_check(Rules.attack_multiplier(source, "melee") == sample[1], source + " vs unarmored")
		_check(Rules.attack_multiplier(source, "hero") == sample[2], source + " vs hero")
		for target in ["tower", "core", "siege"]:
			_check(Rules.attack_multiplier(source, target) == sample[3], source + " vs " + target)
	return true


func _experience() -> bool:
	_check(Rules.XP_RANGE == 1325.0, "XP radius includes 25-unit tolerance")
	for kind in ["melee", "ranged", "siege"]:
		_check(Rules.creep_xp(kind, true) == 20, "ranged hero sees denied " + kind)
		_check(Rules.creep_xp(kind, true, true) == 31, "melee hero sees denied " + kind)
	_check(3 * Rules.creep_xp("melee", false) + Rules.creep_xp("ranged", false) == 227, "normal wave")
	_check(Rules.creep_xp("siege", false) == 88, "siege XP")
	_check(Rules.xp_needed(1) == 200 and Rules.xp_needed(2) == 300, "opening XP")
	_check(Rules.xp_needed(10) == 600 and Rules.xp_needed(11) == 2200, "uneven thresholds")
	var total := 0
	for level in range(1, 25):
		total += Rules.xp_needed(level)
	_check(total == 32400 and Rules.xp_needed(25) == 0, "level cap")
	_check(Rules.hero_xp(1) == 120 and Rules.hero_xp(4) == 300 and Rules.hero_xp(6) == 520, "solo XP")
	return true


func _gold() -> bool:
	_check(Rules.START_GOLD == 625, "manual pick with five shares")
	_check(Rules.passive_gold(0.59) == 0 and Rules.passive_gold(0.6) == 1, "first tick")
	_check(Rules.passive_gold(60) == 100 and Rules.passive_gold(121.2) == 202, "cumulative income")
	for sample in [["melee", 38, 48], ["ranged", 43, 53], ["siege", 66, 80]]:
		var loot := Rules.creep(sample[0], 35)
		_check(loot.gold_min == sample[1] and loot.gold_max == sample[2], "bounty " + sample[0])
	_check(Rules.hero_gold(1, true) == 406 and Rules.hero_gold(1) == 256, "first blood")
	_check(Rules.hero_gold(1, false, 0, false) == 209, "no nearby bonus")
	_check(Rules.hero_gold(6, false, 3) == 396 and Rules.hero_gold(6, false, 11) == 816, "streak reward")
	return true


func _death() -> bool:
	_check(Rules.death_loss(5, 100) == 100 and Rules.death_loss(5, 200) == 150, "loss cap")
	_check(Rules.respawn_time(1) == 8 and Rules.respawn_time(25) == 100, "respawn range")
	_check(Rules.buyback_cost(1, 0) == 150 and Rules.buyback_cost(10, 0) == 300, "stock price slots")
	_check(Rules.buyback_cost(1, 239.9) == 150 and Rules.buyback_cost(1, 240) == 200, "full minutes")
	_check(Rules.buyback_cost(25, 10800) == 3000, "maximum buyback price")
	_check(Rules.BUYBACK_COOLDOWN == 420 and Rules.buyback_penalty(19.8) == 4, "buyback timing")
	return true
