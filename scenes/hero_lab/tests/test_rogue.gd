extends SceneTree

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


func _auto_fight_stage(r: RogueRun, max_seconds := 65.0) -> void:
	var f = r.field
	var ticks := 0
	var limit := int(max_seconds * 60.0)
	while r.phase == "combat" and ticks < limit:
		if ticks % 18 == 0:
			if r.bottle > 0 and (float(f.hero.hp) < float(f.hero.max_hp) * 0.58 or float(f.hero.mp) < float(f.hero.max_mp) * 0.25):
				r.drink_bottle()
			var foes := Enemies.living_enemies(f)
			if not foes.is_empty():
				var target: Dictionary = foes[0]
				# Prioritize healer or boss
				for foe in foes:
					if foe.get("creep_id", "") == "troll_priest":
						target = foe
						break
				# Trigger active items when useful
				for i in f.hero.items.size():
					var id: String = f.hero.items[i].id
					if id in ["bkb", "mek", "pipe", "shiva", "blademail", "satanic", "phase", "arcane", "wand"]:
						r.use_item(i, target.pos, target)
					elif id in ["dagon", "dagon5", "ethereal", "orchid", "hex", "diffusal"]:
						r.use_item(i, target.pos, target)
				# Cast ready active spells (only when not mid-windup!)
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
	# 1. Deterministic draft + full 8-stage playthrough with Lina (H004)
	var r := RogueRun.new()
	check(r.phase == "draft" and r.draft_choices.size() == 3, "draft offers 3 heroes")
	check(r.start_run("H004", 683) and r.phase == "combat" and r.stage == 0, "start run enters stage 1")

	var buy_plan := ["arcane", "eul", "scepter", "bkb", "ethereal", "shiva", "dagon"]
	for s in 8:
		check(r.stage == s and r.phase == "combat", "combat stage %d" % (s + 1))
		_auto_fight_stage(r, 90.0)
		if r.phase == "defeat":
			break
		if s < 7:
			check(r.phase == "reward" and r.reward_offers.size() >= 2, "reward phase after stage %d" % (s + 1))
			check(r.claim_reward(0) and r.reward_claimed, "claim reward %d" % (s + 1))
			check(not r.claim_reward(1), "cannot double claim reward")
			# Buy from plan with upgrade discount
			for item_id in buy_plan:
				if item_id in r.field.hero_items: continue
				var q := GearData.upgrade_cost(item_id, r.field.hero_items)
				if r.gold >= int(q.cost) and (not q.consumed.is_empty() or r.field.hero_items.size() < 6):
					check(r.buy_item(item_id), "buy " + item_id)
			check(r.next_stage(), "advance to stage %d" % (s + 2))

	print("Lina seed 683: phase=", r.phase, " stage=", r.stage + 1, " lv=", r.level,
		" gold=", r.gold, " items=", r.field.hero_items, " time=%.1fs" % r.total_time)
	check(r.phase == "victory" and r.stage_log.size() == 8, "Lina completes all 8 stages")
	check(r.level >= 15 and r.total_kills >= 20, "meaningful progression across 8 stages")

	# 2. Verify Aegis revival and Defeat flow
	var r2 := RogueRun.new()
	r2.start_run("Nfir", 101)
	r2.aegis_ready = true
	r2.boons.append("aegis")
	r2.field.hero.hp = 1.0
	r2.field.hit(r2.field.hero, 500.0, "致命测试", 2)
	r2.step(1)
	check(r2.phase == "combat" and not r2.aegis_ready and r2.field.alive(r2.field.hero), "aegis revives hero once")
	r2.field.hero.hp = 1.0
	r2.field.hit(r2.field.hero, 500.0, "再次致命", 2)
	r2.step(1)
	check(r2.phase == "defeat" and r2.stage_log.size() == 1, "second death ends run in defeat")

	# 3. Verify upgrade discount synthesis, selling, and lab snapshot export
	var r3 := RogueRun.new()
	r3.start_run("Opgh", 202)
	for foe in Enemies.living_enemies(r3.field):
		r3.field.hit(foe, 99999.0, "测试清场", 3)
	r3.step(1)
	check(r3.phase == "reward", "cleared stage 1 into reward")
	r3.gold = 3000
	check(r3.buy_item("boots") and r3.gold == 2550, "buy boots (-450)")
	check(r3.buy_item("phase") and r3.gold == 1650 and "boots" not in r3.field.hero_items and "phase" in r3.field.hero_items,
		"upgrade boots->phase with 450 discount")
	check(r3.sell_item(0) and r3.gold == 1650 + 675 and r3.field.hero_items.is_empty(), "sell phase for 50% refund")
	r3.gold = 5000
	check(r3.buy_item("scepter"), "buy scepter")
	var snap := r3.export_lab_snapshot()
	check(snap.code == "Opgh" and snap.scepter and "scepter" in snap.items and snap.level == r3.level, "export lab snapshot matches state")

	print("rogue: full 8-stage run, aegis/defeat, upgrade/sell, lab snapshot, failures=", failures)
	quit(1 if failures else 0)
