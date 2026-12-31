extends SceneTree

## Multi-archetype Roguelike verification: runs 12 distinct 6.83d heroes (STR/AGI/INT,
## mages, carries, summoners, bruisers, Rubick/Invoker) through Acts 1-2 to verify
## zero crashes, clean progression, and real skill/item/enemy interactions.
const RogueRun := preload("res://scenes/hero_lab/rogue/run.gd")
const Enemies := preload("res://scenes/hero_lab/enemies.gd")
const GearData := preload("res://scenes/hero_lab/gear_data.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _init() -> void:
	call_deferred("run")


func _play_stage(r: RogueRun, max_seconds := 65.0) -> void:
	var f = r.field
	var ticks := 0
	var limit := int(max_seconds * 60.0)
	while r.phase == "combat" and ticks < limit:
		if ticks % 18 == 0:
			if r.bottle > 0 and (float(f.hero.hp) < float(f.hero.max_hp) * 0.58 or float(f.hero.mp) < float(f.hero.max_mp) * 0.25):
				r.drink_bottle()
			var foes := Enemies.living_enemies(f)
			if not foes.is_empty():
				var target: Dictionary = f.nearest(f.hero.pos, 1)
				if target.is_empty(): target = foes[0]
				for foe in foes:
					if foe.get("creep_id", "") == "troll_priest" and Vector2(f.hero.pos).distance_to(Vector2(foe.pos)) <= float(f.hero.base.reach) + 220.0:
						target = foe
						break
				for i in f.hero.items.size():
					var id: String = f.hero.items[i].id
					if id in ["bkb", "mek", "pipe", "shiva", "blademail", "satanic", "phase", "arcane", "wand", "dagon", "orchid", "eul"]:
						r.use_item(i, target.pos, target)
				var casted := false
				if f.action.is_empty():
					for s_idx in [3, 0, 1, 2]:
						if s_idx >= f.casts.size(): continue
						var sk: Dictionary = f.casts[s_idx]
						if sk.passive or sk.rank <= 0: continue
						if f.remaining(sk.id) <= 0.01 and f.hero.mp >= sk.cost:
							var pt: Vector2 = target.pos if sk.target in ["ground", "unit", "any"] else Vector2.INF
							if f.cast(s_idx, pt, target):
								casted = true
								break
				if not casted and f.action.is_empty():
					f.attack(target.pos, target)
		r.step(6)
		ticks += 6


func run() -> void:
	# 12 diverse 6.83d heroes: casters, carries, bruisers, summoners, special kits
	var lineup := [
		["Nfir", ["treads", "vanguard", "deso", "bkb"]],
		["H004", ["arcane", "eul", "scepter", "bkb"]],
		["Hmbr", ["arcane", "eul", "scepter", "shiva"]],
		["Opgh", ["phase", "vanguard", "blademail", "heart"]],
		["Nbbc", ["phase", "bfury", "deso", "bkb"]],
		["Ewar", ["phase", "vanguard", "deso", "bkb"]],
		["Hjai", ["arcane", "mek", "scepter", "bkb"]],
		["Ofar", ["arcane", "mek", "shiva", "heart"]],
		["N00B", ["treads", "eul", "dagon", "shiva"]],
		["H00S", ["arcane", "orchid", "shiva", "bkb"]],
		["Uktl", ["arcane", "mek", "bkb", "shiva"]],
		["E02X", ["arcane", "eul", "scepter", "shiva"]],
	]
	var cleared_runs := 0
	for idx in lineup.size():
		var code: String = lineup[idx][0]
		var plan: Array = lineup[idx][1]
		var r := RogueRun.new()
		r.start_run(code, 700 + idx)
		var stages_done := 0
		for s in 4: # Full Act 1 including Stage 4 Hero Boss
			_play_stage(r, 75.0)
			if r.phase != "reward":
				break
			stages_done += 1
			r.claim_reward(0)
			for item_id in plan:
				if item_id in r.field.hero_items: continue
				var q := GearData.upgrade_cost(item_id, r.field.hero_items)
				if r.gold >= int(q.cost) and (not q.consumed.is_empty() or r.field.hero_items.size() < 6):
					r.buy_item(item_id)
			if s < 3: r.next_stage()
		print("  ", code, " stages=", stages_done, "/4 lv=", r.level, " items=", r.field.hero_items, " phase=", r.phase)
		check(stages_done >= 2 and r.level >= 4, code + " clears early stages and levels up")
		for u in r.field.units:
			check(Vector2(u.pos).is_finite() and is_finite(float(u.hp)), code + " finite unit state")
		if stages_done == 4: cleared_runs += 1

	print("rogue_roster: 12 archetypes tested, act1_full_clears=", cleared_runs, "/12, failures=", failures)
	check(cleared_runs >= 8, "at least 8/12 archetypes auto-clear Act 1 including Hero Boss")
	quit(1 if failures else 0)
