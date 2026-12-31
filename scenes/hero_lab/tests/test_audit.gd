extends SceneTree

## Runtime audit across all 112 heroes: verifies multiplicative magic resistance,
## dispel rules, and that active command metadata stays consistent with 6.83d roster data.
const Field := preload("res://scenes/hero_lab/field.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var f := Field.new("H004", 16)
	# 1. Multiplicative magic resistance checks
	check(is_equal_approx(f.resistance(f.hero), 0.25), "base 25% resist")
	f.buff(f.hero, "测试斗篷", 5.0, {"resist": 0.30})
	check(is_equal_approx(f.resistance(f.hero), 1.0 - 0.75 * 0.70), "cloak stacks multiplicatively (47.5%)")
	f.buff(f.hero, "失效力场", 5.0, {"resist": 0.20})
	check(is_equal_approx(f.resistance(f.hero), 1.0 - 0.75 * 0.70 * 0.80), "cloak + null field (58%)")
	f.buff(f.hero, "削弱魔抗", 5.0, {"base_resist_cut": 1.0})
	check(is_equal_approx(f.resistance(f.hero), 1.0 - 1.0 * 0.70 * 0.80), "natural order removes only base resist")
	f.buff(f.hero, "冰霜漩涡", 5.0, {"resist": -0.30})
	check(is_equal_approx(f.resistance(f.hero), 1.0 - 1.0 * 0.70 * 0.80 * 1.30), "negative resist stacks multiplicatively")

	# 2. Dispel tier checks (weak vs strong vs undispellable)
	f.reset()
	f.buff(f.hero, "减速", 5.0, {"move": -0.3})
	f.disable(f.hero, 2.0, "眩晕")
	f.buff(f.hero, "末日", 5.0)
	f.buff(f.hero, "魔免", 5.0)
	var weak_removed: int = f.purge(f.hero, false, true)
	check(weak_removed == 1 and not f.has(f.hero, "减速") and f.has(f.hero, "眩晕") and f.has(f.hero, "末日") and f.has(f.hero, "魔免"),
		"weak dispel removes slow only")
	var strong_removed: int = f.purge(f.hero, true, true)
	check(strong_removed == 1 and not f.has(f.hero, "眩晕") and f.has(f.hero, "末日") and f.has(f.hero, "魔免"),
		"strong dispel removes stun but never doom/bkb")

	# 3. 112-hero runtime command sanity against roster_data at levels 1, 6, 16, 25
	# Dynamic script-driven cost/cd overrides documented in tools/dota/practice/known_diffs.json.
	const DYNAMIC_COMMANDS := [
		"A0KX", "A0K9", "A2XQ", "A04W", "A083", "A2ZO", "A14O", "A1P8", "A2XI", "A02M", "A0P6", "A2ZS"
	]
	var checked := 0
	for id in f.Book.HEROES:
		var entry: Dictionary = f.Book.HEROES[id]
		for lv in [1, 6, 16, 25]:
			f.scepter = false
			f.select(id, lv, false)
			check(f.casts.size() >= 4 and f.casts.size() <= 6, id + " slot bounds")
			for i in 4:
				var sk: Dictionary = entry.skills[i]
				var cmd: Dictionary = f.casts[i]
				check(cmd.cost >= 0 and cmd.cd >= 0 and cmd.reach >= 0, id + " non-negative params")
				if id != "Nfir" and id != "H00U" and cmd.id == sk.id and cmd.rank > 0 and not cmd.passive and cmd.id not in DYNAMIC_COMMANDS:
					var r: int = clampi(cmd.rank - 1, 0, sk.mp.size() - 1)
					check(is_equal_approx(cmd.cost, float(sk.mp[r])) or cmd.has("mana_ratio"),
						"%s %s lv%d cost mismatch: runtime=%s roster=%s" % [id, cmd.id, lv, str(cmd.cost), str(sk.mp[r])])
					check(is_equal_approx(cmd.cd, float(sk.cd[r])),
						"%s %s lv%d cd mismatch: runtime=%s roster=%s" % [id, cmd.id, lv, str(cmd.cd), str(sk.cd[r])])
				checked += 1
	print("audit: checked ", checked, " runtime skill states across 112 heroes, failures=", failures)
	quit(1 if failures else 0)
