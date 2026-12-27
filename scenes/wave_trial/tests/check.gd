extends SceneTree
## Run from the project root with Godot --headless --script res://scenes/wave_trial/tests/check.gd
const Battle = preload("res://scenes/wave_trial/battle.gd")
const DT := 1.0 / 60.0
const SEED := 4317

var _checks := 0
var _failures := 0


func _initialize() -> void:
	# The project's music autoload is not part of the simulation. Keep its
	# autoplay instance from surviving an immediate headless shutdown.
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music:
		music.stop()
	await process_frame
	# Require each case to return normally. An unexpected GDScript error must not
	# silently skip the remaining checks in a test and report success.
	var cases := [_movement, _casting, _interrupt, _shop, _waves, _defeat, _bot, _comparison]
	for test in cases:
		if test.call() != true:
			_check(false, "%s did not finish" % test.get_method())
	print("Wave Trial: %d checks, %d failure(s)" % [_checks, _failures])
	quit(1 if _failures else 0)


func _check(passed: bool, description: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
		push_error(description)


func _tick(b: Battle, frames: int) -> void:
	for frame in frames:
		b.step(DT)


func _movement() -> bool:
	var b := Battle.new(true, SEED)
	_check(b.phase == "lab" and b.units.size() >= 2, "Lab has a training target")
	var target: Dictionary = b.units[1]
	var start: Vector2 = b.hero.pos
	var destination := start - Vector2(210, 0)
	b.issue(destination)
	_tick(b, 50)
	var midway: Vector2 = b.hero.pos
	_check(midway.distance_to(destination) < start.distance_to(destination), "Ground command moves toward destination")
	b.stop()
	_tick(b, 15)
	_check(midway.is_equal_approx(b.hero.pos), "Stop cancels movement")
	var hp: float = target.hp
	b.stop("hold")
	_tick(b, 60)
	_check(midway.is_equal_approx(b.hero.pos) and target.hp == hp, "Hold never chases an out-of-range target")
	b.issue(b.center(target))
	_tick(b, 180)
	_check(target.hp < hp and b.hero.pos.distance_to(target.pos) <= b.hero.range, "Target command closes distance and attacks")
	b.issue(Vector2(-100, -100))
	_tick(b, 240)
	_check(Battle.BOUNDS.has_point(b.hero.pos) and Battle.BOUNDS.position.distance_to(b.hero.pos) < 1.0,
			"Ground destination stays inside the arena")
	hp = target.hp
	b.issue(Vector2(960, 350), true)
	_tick(b, 290)
	_check(target.hp < hp and b.hero.pos.distance_to(Vector2(960, 350)) > 100.0, "Attack-move halts for an enemy in range")
	return true


func _casting() -> bool:
	var b := Battle.new(true, SEED)
	var dummy: Dictionary = b.units[1]
	var point := b.center(dummy)
	var before: float = dummy.hp
	b.cast(2, point)
	b.cast(3, b.hero.pos)
	_check(b.cast_slot == -1, "Passive and untargeted ultimate do not start a cast")
	for slot in [0, 1, 3]:
		b.cast(slot, point)
		_tick(b, 60)
		_check(b.cooldowns[slot] > 0.0, "Successful spell %d triggers cooldown" % slot)
		if slot == 1:
			_check(dummy.stun > 0.0, "Seal stuns enemies")
		b.cast(slot, point)
		_check(b.cast_slot == -1, "Spell %d cannot be recast on cooldown" % slot)
	_check(is_equal_approx(before - dummy.hp, 615.0) and is_equal_approx(b.total_damage, 615.0),
			"Q3 + W1 + R1 deals 615 damage at 25% magic resistance")
	_check(b.total_cost == 510 and is_equal_approx(b.hero.mp, b.hero.max_mp - 510.0), "Combo costs 510 mana")
	_tick(b, 550)
	b.cast(0, point)
	_check(b.cooldowns[0] == 0 and b.cast_slot == -1, "Insufficient mana blocks a ready spell")
	return true


func _interrupt() -> bool:
	var b := Battle.new(true, SEED)
	var point := b.center(b.units[1])
	b.issue(point)
	_tick(b, 20)
	_check(b.hero.windup > 0, "Basic attack has a windup")
	b.stop()
	_tick(b, 75)
	_check(b.total_damage == 0 and b.bolts.is_empty(), "Stop before release cancels attack")
	b.cast(3, point)
	_tick(b, 24)
	_check(b.cast_wait > 0 and b.total_cost == 0, "R waits 0.45 seconds before spending mana")
	b.issue(b.hero.pos + Vector2(0, 40))
	_tick(b, 75)
	_check(b.total_damage == 0 and b.total_cost == 0 and b.cooldowns[3] == 0, "Move before R release cancels cleanly")
	b.cast(3, point)
	_tick(b, 29)
	_check(b.total_cost == 280 and b.total_damage == 0, "R spends mana on release before impact")
	b.stop()
	_tick(b, 20)
	_check(is_equal_approx(b.total_damage, 337.5), "Stop after release does not erase R")
	b.stop("hold")
	_tick(b, 90)
	_check(b.total_damage > 337.5, "Hold attacks enemies within range")
	return true


# Bypass time-to-kill for progression tests. Real damage, rewards, cleanup and
# spawn timing still run, and the separate bot plays with no simulation overrides.
func _clear_present(b: Battle) -> void:
	for u in b.units:
		if u.id != 0:
			b._damage(u, 100000.0)
	b.step(DT)


func _clear_wave(b: Battle) -> void:
	for frame in 1200:
		if b.phase != "fight":
			break
		if b.units.size() > 1:
			_clear_present(b)
		else:
			b.step(DT)


func _shop() -> bool:
	var b := Battle.new(false, SEED)
	b.start()
	_clear_wave(b)
	_check(b.phase == "break" and b.coins == 190, "First wave pays for four mice and two rexes")
	var base: float = b.hero.dmg
	b.buy(0)
	_check(b.inventory == [0] and b.hero.dmg == base + 24 and b.coins == 25, "Sword purchase applies damage")
	b.buy(0)
	_check(b.inventory == [0] and b.coins == 25, "Insufficient gold rejects purchase")
	b.sell(0)
	b.sell(0)
	_check(b.inventory.is_empty() and b.hero.dmg == base and b.coins == 190, "Selling refunds once and reverts stats")
	b.upgrade(3)
	_check(b.points == 1 and b.skills[3] == 1, "Level gate blocks ultimate without spending a point")
	b.upgrade(0)
	b.upgrade(1)
	_check(b.points == 0 and b.skills == [4, 1, 1, 1] and b.power(0) == 320, "One upgrade per break")
	b.start()
	_check(b.phase == "break", "A boon must be chosen before advancing")
	b.choose(0)
	b.choose(1)
	_check(b.boons == [b.offer[0]], "Only one boon applies per break")
	b.start()
	b.buy(0)
	_check(b.phase == "fight" and b.inventory.is_empty() and b.coins == 190, "Shop closed in combat")
	return true


func _waves() -> bool:
	var b := Battle.new(false, SEED)
	_tick(b, 200)
	_check(b.phase == "ready" and b.clock == 0 and b.hero.hp == b.hero.max_hp, "No combat before start")
	b.start()
	for index in 5:
		_check(b.phase == "fight" and b.wave == index, "Wave %d started" % (index + 1))
		_clear_present(b)
		_check(b.phase == "fight" and b.units.size() == 1 and not b.pending.is_empty() and b.points == 0
				and b.hero.level == 6 + index * 3 and b.boons.size() == index,
				"Wave %d cannot pay out while reinforcements remain" % (index + 1))
		_clear_wave(b)
		_check(b.pending.is_empty() and b.wave_kills == Battle.wave_enemies(index).size(), "Count all kills in wave %d" % (index + 1))
		if index == 4:
			break
		_check(b.phase == "break" and b.offer.size() == 3, "Three offers at wave end")
		var seen := b.boons.duplicate()
		for boon in b.offer:
			_check(not seen.has(boon), "No duplicate or already owned boon")
			seen.append(boon)
		b.choose(0)
		b.start()
		_check(b.phase == "break", "Unspent point blocks next wave")
		b.upgrade([0, 3, 1, 3][index])
		b.start()
	_check(b.phase == "victory" and b.kill_count == 39 and b.boons.size() == 4, "Final victory after 39 enemies")
	_check(b.hero.level == 18 and b.skills == [4, 2, 1, 3], "Level and ultimate thresholds advance")
	return true


func _defeat() -> bool:
	var b := Battle.new(false, SEED)
	b.start()
	b.stop()
	_tick(b, 3600)
	_check(b.phase == "defeat" and b.hero.hp == 0.0, "Undefended hero dies")
	var end_time := b.clock
	b.start()
	_tick(b, 10)
	_check(b.phase == "defeat" and b.clock == end_time, "Defeat is terminal")
	var fresh := Battle.new(false, SEED)
	_check(fresh.hero.level == 6 and fresh.hero.hp == fresh.hero.max_hp and fresh.wave == 0 and fresh.inventory.is_empty(),
			"New run starts clean")
	return true


func _comparison() -> bool:
	var shop := Battle.new(false, SEED)
	var easy := Battle.new(false, SEED, 0)
	var hard := Battle.new(false, SEED, 2)
	_check(shop.difficulty==1 and easy.units[1].hp==hard.units[1].hp, "Keep the opener unchanged")
	_check(easy.enemy_health("eye",2)<shop.enemy_health("eye",2) and shop.enemy_health("eye",2)<hard.enemy_health("eye",2),
			"Later waves scale with difficulty")
	shop.start()
	_clear_wave(shop)
	shop.upgrade(0)
	for i in 3:
		if shop.offer[i] not in [1,2]:
			shop.choose(i)
			break
	shop.buy(5)
	var hp := shop.enemy_health("rex",1)
	_check(shop.coins==0 and shop.power(0)<hp and shop.power(0)*shop.hero.spell>=hp, "First book crosses Q4 threshold")
	shop.sell(0)
	shop.buy(0)
	var mouse_hp := shop.enemy_health("mouse",1)
	_check(2*(shop.hero.dmg-9)>=mouse_hp and 2*(shop.hero.dmg-24+9)<mouse_hp, "Sword crosses two-hit threshold")
	shop.sell(0)
	shop.buy(2)
	shop.hero.hp *= 0.65
	shop.hero.mp *= 0.80
	shop.cooldowns[3]=12.0
	var bare := Battle.new()
	var full := Battle.new()
	bare.preview_wave(shop,true)
	full.preview_wave(shop,false)
	_check(bare.hero.max_hp+175==full.hero.max_hp and bare.inventory.is_empty() and full.inventory==[2], "Only equipment is removed")
	_check(bare.boons==full.boons and bare.skills==full.skills and bare.hero.level==full.hero.level and bare.cooldowns==full.cooldowns,
			"Trials preserve the same build progression")
	_check(is_equal_approx(bare.hero.hp/bare.hero.max_hp,0.65) and is_equal_approx(full.hero.hp/full.hero.max_hp,0.65),
			"Armor preserves starting health fraction")
	var pre_rng := shop.rng.state
	var pre_spawns := shop.spawn_rng.state
	var pre_offer := shop.offer_rng.state
	for i in 23: bare.rng.randf()
	_clear_wave(bare)
	_clear_wave(full)
	_check(bare.offer==full.offer and bare.spawn_rng.state==full.spawn_rng.state, "Attack randomness cannot reroll offers or spawns")
	_check(shop.wave==0 and shop.coins==0 and shop.points==0 and shop.phase=="break" and shop.kill_count==6 and shop.cooldowns[3]==12.0,
			"Trial rewards, mana and cooldowns cannot carry over")
	_check([shop.rng.state,shop.spawn_rng.state,shop.offer_rng.state]==[pre_rng,pre_spawns,pre_offer], "Preview does not advance actual RNG")
	shop.start()
	_clear_wave(shop)
	_check(shop.offer==full.offer and shop.spawn_rng.state==full.spawn_rng.state and shop.coins==full.coins,
			"Preview and real run use the same next wave")
	return true


func _simulate(use_spells: bool) -> Battle:
	var b := Battle.new(false, SEED)
	var shopping := [0, 4, 1, 0, 0, 0]
	b.start()
	for frame in 60 * 300:
		if b.phase == "break":
			for index in range(b.inventory.size(), shopping.size()):
				var item: int = shopping[index]
				if b.coins < Battle.item_price(item):
					break
				b.buy(item)
			var pick := 0
			for boon in [1, 6, 0, 5, 4, 2, 3, 7]:
				if b.offer.has(boon):
					pick = b.offer.find(boon)
					break
			b.choose(pick)
			b.upgrade([0, 3, 1, 3][b.wave])
			b.start()
		if b.phase != "fight":
			break
		if use_spells and frame % 10 == 0 and b.cast_slot < 0:
			var target := b.nearest(b.hero.pos, 270.0)
			if not target.is_empty():
				var point := b.center(target)
				if target.kind == "boss" and b.cooldowns[3] <= 0 and b.hero.mp >= b.cost(3):
					b.cast(3, point)
				elif b.cooldowns[0] <= 0 and b.hero.mp >= b.cost(0):
					b.cast(0, point)
				elif b.cooldowns[1] <= 0 and b.hero.mp >= b.cost(1):
					b.cast(1, point)
		b.step(DT)
	var label := "Spells" if use_spells else "Basic only"
	print("%s bot: %s at wave %d, %d kills, %.1f seconds, %.0f HP" % [label, b.phase, b.wave + 1, b.kill_count, b.clock, b.hero.hp])
	return b


func _bot() -> bool:
	var basic := _simulate(false)
	_check(basic.phase in ["victory", "defeat"] and basic.total_cost == 0, "Basic-only run reaches a terminal state")
	var b := _simulate(true)
	_check(b.phase == "victory", "Seeded player can finish all five waves using real actions")
	return true
