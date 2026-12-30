extends SceneTree
## Headless verification for the complete Dota 1 6.83d replica.
## Godot --headless --path . --script res://scenes/dota_full/tests/full_sim_test.gd

const Catalog = preload("res://scenes/dota_full/catalog.gd")
const Sim = preload("res://scenes/dota_full/sim.gd")
const SkillEngine = preload("res://scenes/dota_full/skill_engine.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	for test in [_catalog, _all_heroes_spawn, _all_448_skills_cast, _full_match]:
		var ok: bool = test.call()
		_check(ok, test.get_method() + " failed")
	print("Dota 1 full replica: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _catalog() -> bool:
	_check(Catalog.heroes().size() == 112, "112 heroes")
	_check(Catalog.behaviors().size() == 448, "448 skill rules")
	_check(Catalog.shop().size() == 192, "192 shop items")
	_check(Catalog.recipes().size() == 92, "92 recipes")
	_check(Catalog.neutral_units().size() == 123, "123 neutral monsters")
	_check(Catalog.lane_creeps().size() == 3, "3 lane creep types")
	for hid in Catalog.heroes().keys():
		var h = Catalog.hero(hid)
		_check(h.skills.size() == 4, "4 skills for " + hid)
		for s in h.skills:
			_check(Catalog.behavior(s.id).has("ops"), "behavior for " + s.id)
	return true


func _all_heroes_spawn() -> bool:
	var ids: Array = Catalog.heroes().keys()
	for i in range(0, ids.size(), 10):
		var batch: Array = ids.slice(i, mini(i + 10, ids.size()))
		var s := Sim.new()
		s.setup(String(batch[0]), batch.slice(1, 5), batch.slice(5, 10), 683 + i)
		_check(s.heroes.size() == 10, "10 heroes spawned for batch %d" % i)
		for h in s.heroes:
			_check(h.skills.size() == 4, "compiled 4 skills for " + h.code)
			_check(h.max_hp > 100.0 and h.max_mp > 0.0 and h.speed > 0.0, "stats valid for " + h.code)
	return true


func _all_448_skills_cast() -> bool:
	var s := Sim.new()
	s.setup("Nfir", [], [], 683)
	var caster: Dictionary = s.player_hero
	var target: Dictionary = s.heroes[5]
	caster.pos = Vector2(400.0, 400.0)
	target.pos = Vector2(445.0, 400.0)
	caster.level = 16
	caster.mp = 99999.0
	caster.max_mp = 99999.0
	var cast_count := 0
	var fail := []
	for sid in Catalog.behaviors().keys():
		var rule: Dictionary = Catalog.behavior(sid).duplicate(true)
		caster.skills = [rule]
		caster.ranks = [4, 0, 0, 0]
		caster.cast_cd = [0.0, 0.0, 0.0, 0.0]
		caster.mp = 99999.0
		caster.stun = 0.0
		caster.silence = 0.0
		for u in s.heroes:
			u.hp = u.max_hp
			u.alive = true
			u.mp = u.max_mp
		caster.mp = 99999.0
		caster.max_mp = 99999.0
		var ok := s.engine.cast(s, caster, 0, target.pos, target)
		if ok: cast_count += 1
		else:
			fail.append(sid + "(" + s.engine.can_cast(s, caster, 0) + ")")
		s.queued_spells.clear()
		s.traps.clear()
		caster.buffs.clear()
		caster.buff_left.clear()
		caster.channel_left = 0.0
		caster.channel_rule = {}
		caster.bag.clear()
		s.refresh_stats(caster)
		caster.mp = 99999.0
	_check(cast_count == 448, "all 448 skills cast without error (failed: %s)" % str(fail.slice(0, 12)))
	_check(s.events.size() > 400, "skill logs recorded")
	return true


func _full_match() -> bool:
	var s := Sim.new()
	s.setup("Nfir", ["H004", "Opgh", "Hjai", "U00F"], ["N016", "E01B", "Ulic", "Opgh", "H004"], 683)
	var step := 1.0 / 30.0
	var casts := 0
	for i in range(30 * 180):
		s.step(step)
		casts += s.events.size()
		if s.winner != "": break
	_check(s.clock >= 179.0 or s.winner != "", "180s match ran without crash")
	_check(s.wave_number >= 5, "waves spawned: %d" % s.wave_number)
	var total_gold := 0
	var total_xp := 0
	var total_levels := 0
	var total_kills := 0
	for h in s.heroes:
		total_gold += int(h.gold)
		total_xp += int(h.xp)
		total_levels += int(h.level)
		total_kills += int(h.kills)
	_check(total_gold > 6030, "economy grew: %d" % total_gold)
	_check(total_levels > 10, "heroes leveled up: sum=%d" % total_levels)
	_check(s.events.size() > 30, "battle events logged: %d" % s.events.size())
	_check(s.units.size() > 10, "units active: %d" % s.units.size())
	var spent := 0
	for idx in [0, 1, 2, 3, 4, 5]:
		if s.buy_item(idx): spent += 1
	_check(spent > 0, "player shop purchase worked")
	print("  180s match: clock=%.1f wave=%d units=%d events=%d levels=%d kills=%d gold=%d" % [
		s.clock, s.wave_number, s.units.size(), s.events.size(), total_levels, total_kills, total_gold])
	return true
