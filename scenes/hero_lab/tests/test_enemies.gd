extends SceneTree

const Field := preload("res://scenes/hero_lab/field.gd")
const Enemies := preload("res://scenes/hero_lab/enemies.gd")
const EncounterData := preload("res://scenes/hero_lab/encounter_data.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var f := Field.new("H004", 16)
	var rng := RandomNumberGenerator.new()
	rng.seed = 683

	# 1. Spawn all 8 stages and verify valid composition, boss activation, and clean reset
	for s in EncounterData.STAGES.size():
		var enc := Enemies.spawn_encounter(f, s, rng)
		var foes := Enemies.living_enemies(f)
		check(f.encounter_mode and foes.size() >= 2, "stage %d has >=2 enemies" % s)
		if EncounterData.STAGES[s].has("boss_pool"):
			check(f.opponent != null and f.dummy.get("is_boss", false), "stage %d activates hero boss" % s)
			check(not f.dummy.items.is_empty(), "stage %d boss carries 6.83d items" % s)
		if s == 5:
			check(f.has(f.dummy, "魔免"), "stage 6 ancient dragon is spell immune")
		check(enc.stage == s, "stage index recorded")

	# 2. Verify troll priest heals injured ally and can be interrupted by stun
	rng.seed = 42
	Enemies.spawn_encounter(f, 1, rng)
	f.buff(f.hero, "缴械", 10.0) # Isolate priest heal check from hero auto-attacks
	var priest := {}
	var ally := {}
	for u in Enemies.living_enemies(f):
		if u.get("creep_id", "") == "troll_priest": priest = u
		elif ally.is_empty(): ally = u
	check(not priest.is_empty() and not ally.is_empty(), "stage 2 has priest and ally")
	ally.hp = ally.max_hp * 0.4
	var low_hp: float = ally.hp
	priest.spell_cd_until = 0.0
	f.advance(90)
	check(ally.hp > low_hp + 50.0, "troll priest heals wounded ally")

	# Interrupt heal via stun
	ally.hp = ally.max_hp * 0.4
	low_hp = ally.hp
	priest.spell_cd_until = f.clock
	f.advance(12)
	f.disable(priest, 2.0, "眩晕")
	f.advance(60)
	check(is_equal_approx(ally.hp, low_hp), "stun interrupts troll priest heal")

	# 3. Verify boss casts real 6.83d spells and killing enemies awards gold/xp & retargets dummy
	rng.seed = 7
	f.select("Nfir", 16, false)
	f.hero_items = ["bkb", "deso"]
	var enc4 := Enemies.spawn_encounter(f, 3, rng)
	f.hero.hp = 8000.0
	f.hero.max_hp = 8000.0
	var boss_mp0: float = f.dummy.mp
	f.advance(180)
	check(f.dummy.mp < boss_mp0 or f.received > 0.0, "stage 4 hero boss casts or fights")
	# Kill all enemies and confirm bounty tracking & dummy retargeting
	for foe in Enemies.living_enemies(f):
		f.hit(foe, 99999.0, "测试斩杀", 3)
	check(Enemies.living_enemies(f).is_empty(), "all stage 4 enemies cleared")
	check(int(enc4.kills) >= 3 and int(enc4.gold) > 300 and int(enc4.xp) > 300, "bounties awarded on kill")

	# 4. Normal reset turns off encounter_mode cleanly
	f.reset()
	check(not f.encounter_mode and f.opponent == null, "reset restores normal lab mode")

	print("enemies: 8 stages, creep spells, stun interrupt, hero boss AI, bounties, failures=", failures)
	quit(1 if failures else 0)
