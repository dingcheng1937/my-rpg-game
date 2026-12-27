extends SceneTree
## Godot --headless --script res://scenes/wave_trial/tests/balance.gd -- 10 --difficulty=1
## The three bots differ only by purchases. Combat policy matches check.gd.
const Battle = preload("res://scenes/wave_trial/battle.gd")
const FIRST_SEED := 4317
const DT := 1.0 / 60.0
const BUILDS := {"no_shop": [], "physical": [0, 4, 1, 0, 0, 0], "caster": [5, 3, 5, 2, 5, 5]}

var difficulty := 1


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music:
		music.stop()
	await process_frame
	var count := 10
	for arg in OS.get_cmdline_user_args():
		if arg in ["--difficulty=0", "--difficulty=1", "--difficulty=2"]:
			difficulty = int(arg.get_slice("=", 1))
		elif arg.is_valid_int() and int(arg) > 0:
			count = int(arg)
		else:
			push_error("Expected a positive seed count and optional --difficulty=0, 1 or 2 after --")
			quit(2)
			return
	var results := {}
	var mismatch := 0
	for name in BUILDS:
		results[name] = []
	for seed_value in range(FIRST_SEED, FIRST_SEED + count):
		var paired: Array = []
		for name in BUILDS:
			var run := _play(seed_value, BUILDS[name])
			if run.get("phase", "") not in ["victory", "defeat"]:
				push_error("Unfinished %s seed %d" % [name, seed_value])
				quit(1)
				return
			for i in run.boons.size():
				if i == paired.size():
					paired.append(run.boons[i])
				elif run.boons[i] != paired[i]:
					mismatch += 1
			results[name].append(run)
	print("Seeds %d..%d, difficulty %d, stationary Q/W/R bot, boon mismatches: %d." % [
		FIRST_SEED, FIRST_SEED + count - 1, difficulty, mismatch])
	for name in BUILDS:
		_report(name, results[name])
	quit(1 if mismatch > 0 else 0)


func _play(seed_value: int, purchases: Array) -> Dictionary:
	var b := Battle.new(false, seed_value, difficulty)
	var waves: Array = []
	var low := 1.0
	b.start()
	for frame in 60 * 300:
		if b.phase == "break":
			for index in range(b.inventory.size(), purchases.size()):
				var item: int = purchases[index]
				if b.coins < Battle.item_price(item):
					break
				b.buy(item)
			for boon in [1, 6, 0, 5, 4, 2, 3, 7]:
				if b.offer.has(boon):
					b.choose(b.offer.find(boon))
					break
			b.upgrade([0, 3, 1, 3][b.wave])
			b.start()
			low = b.hero.hp / b.hero.max_hp
		if b.phase != "fight":
			break
		if frame % 10 == 0 and b.cast_slot < 0:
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
		low = minf(low, b.hero.hp / b.hero.max_hp)
		if b.phase != "fight":
			waves.append({"cleared": b.phase != "defeat", "time": b.wave_time, "low": minf(low, b.end_hp), "hp": b.end_hp})
	return {"phase": b.phase, "boons": b.boons, "waves": waves, "time": b.clock, "hp": b.hero.hp}


func _mean(total: float, count: int) -> String:
	return "%.1f" % (total / count) if count else "-"


func _report(label: String, runs: Array) -> void:
	var wins := 0
	var seconds := 0.0
	var hp := 0.0
	for run in runs:
		if run.phase == "victory":
			wins += 1
			seconds += run.time
			hp += run.hp
	print("%s: %d/%d wins; wins only: %s s, %s HP" % [label, wins, runs.size(), _mean(seconds, wins), _mean(hp, wins)])
	for wave in Battle.wave_count():
		var reached := 0
		var cleared := 0
		var elapsed := 0.0
		var health := 0.0
		var low := 0.0
		for run in runs:
			if wave >= run.waves.size():
				continue
			reached += 1
			var w: Dictionary = run.waves[wave]
			if w.cleared:
				cleared += 1
				elapsed += w.time
				low += w.low * 100.0
				health += w.hp * 100.0
		var metrics := "no clears"
		if cleared:
			metrics = "means over clears: %s s, %s%% min HP, %s%% end HP before recovery" % [
				_mean(elapsed, cleared), _mean(low, cleared), _mean(health, cleared)]
		print(" W%d reached %d cleared %d; %s" % [wave + 1, reached, cleared, metrics])
