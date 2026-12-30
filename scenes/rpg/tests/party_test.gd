extends SceneTree
## Deterministic practice encounters. Commands use the same units, timing,
## projectiles, Hunt skill implementations and targeting as the live scene.
const Party = preload("res://scenes/rpg/party_battle.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	for test in [_duplicates, _passage, _attack_point, _stances, _spells, _casualties]:
		_check(test.call() == true, "%s completed" % test.get_method())
	print("RPG practice: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _duplicates() -> bool:
	var b := Party.new("practice", 6, 18)
	for i in 3:
		var first := b.party[i]
		var second := b.party[i + 3]
		_check(first.hero_id == second.hero_id and first.id != second.id, "separate IDs for %s" % first.name)
		_check(first.build != second.build and not is_same(first.cd, second.cd), "independent kit and timers for %s" % first.name)
		b.select_member(i + 3)
		b.wound(second, 50, "test", false)
		_check(b.command("potion") and second.potions == 1 and first.potions == 2, "independent supplies for %s" % first.name)
		_check(b.command("cast", second.pos + Vector2.UP * 90), "second %s accepts Q" % first.name)
		b.select_member(i)
		b.command("stop")
		b.step(0.7)
		_check(second.fired == 1 and second.cd[0] > 0 and first.fired == 0 and first.cd[0] == 0, "independent Q for %s" % first.name)
		_check(b.hero.id == first.id and b.loadout == first.build, "no implicit reselection on release")
	return true


func _passage() -> bool:
	# Two columns of individuals crossing the real gap between the range's
	# rocks. A distinct destination avoids asking anyone to stand on a peer.
	for size in [1, 3, 6]:
		var b := Party.new("practice", size, 18)
		_check(b.party.size() == size, "practice party of %d" % size)
		if size == 1:
			_check(b.hero.build.ranger, "solo starts as ranger")
		var goals: Array[Vector2] = []
		for i in size:
			var lane := Vector2(42 * (i >> 1), -22 if i % 2 == 0 else 22)
			b.party[i].pos = b.SPAWN + Vector2(565, 0) + lane
			goals.append(b.SPAWN + Vector2(278, 0) + lane)
			b.select_member(i)
			_check(b.command("move", goals[i]), "order %d/%d through gap" % [i + 1, size])
		var crossing := {}
		var closest := INF
		var clearance := INF
		for tick in 360:
			b.step(DT)
			for i in size:
				var pos: Vector2 = b.party[i].pos
				var local := pos - b.SPAWN
				if absf(local.x - 430) < 3 and absf(local.y) < 41:
					crossing[i] = true
				for rock in b.obstacles:
					if rock.kind == "rock":
						clearance = minf(clearance, pos.distance_to(rock.pos) - rock.radius)
				for j in i:
					closest = minf(closest, pos.distance_to(b.party[j].pos))
		_check(crossing.size() == size, "all %d pass between the rocks" % size)
		_check(clearance >= b.FOOT_CLEARANCE - 0.01, "no terrain penetration for %d" % size)
		if size > 1:
			_check(closest > 28, "no stacked units for %d (closest %.1f)" % [size, closest])
		for i in size:
			var h := b.party[i]
			_check(h.pos.distance_to(goals[i]) < 2 and h.order == "idle", "arrival %d/%d" % [i + 1, size])
	return true


func _stage(b, role: int, distance: float) -> Dictionary:
	# Only the tested member may act. The stationary dummy starts straight
	# ahead, so measuring the release tick excludes turning and approach.
	for i in b.party.size():
		b.select_member(i)
		b.command("stance")
	b.select_member(role)
	var target: Dictionary = b.enemies[0]
	b.hero.pos = target.pos - Vector2.RIGHT * distance
	b.hero.dir = Vector2.RIGHT
	return target


func _attack_point() -> bool:
	for role in 3:
		for before in [true, false]:
			var b := Party.new("practice", 3, 18)
			var target := _stage(b, role, 55 if role == 0 else 110)
			var h := b.hero
			var ticks := ceili(h.build.stats.attack_point / DT - b.EPS)
			var label := "%s stop %s release" % [h.name, "before" if before else "after"]
			_check(b.command("attack", target.pos, target.id), label)
			b.step((ticks - int(before)) * DT)
			if before:
				_check(h.windup > 0 and h.attacks == 0, label + " winding up")
			else:
				_check(h.attacks == 1 and is_equal_approx(h.released_at, ticks * DT), label + " exact tick")
				if not h.build.melee:
					_check(b.bolts.size() == 1 and b.bolts[0].source_id == h.id and b.bolts[0].target_id == target.id, label + " missile IDs")
			b.command("stop")
			b.select_member((role + 1) % 3)
			b.step(0.8)
			_check(h.attacks == int(not before) and b.bolts.is_empty(), label + " no extra shots")
			_check(b.hits == int(not before) and (target.hp == target.max_hp) == before, label + " damage boundary")
	return true


func _stances() -> bool:
	var b := Party.new("practice", 3, 18)
	var target := _stage(b, 1, 110)
	var h := b.hero
	var start: Vector2 = h.pos
	b.wound(h, 100, "test", false)
	b.select_member(0)
	b.step(1.0)
	_check(h.hold and h.attacks == 0 and h.pos == start, "hold means no attack or movement")
	b.select_member(1)
	b.command("stance")
	b.select_member(0)
	b.step(0.8)
	_check(not h.hold and h.attacks == 1 and h.dealt > 0, "idle companion attacks a nearby target")
	target.pos = start + Vector2.RIGHT * (h.range + 35)
	b.step(2.0)
	_check(h.attacks == 1 and h.pos == start and h.target_id == -1, "auto attack never pursues")
	_check(h.potions == 2 and h.fired == 0 and h.mp == h.max_mp, "auto attack never spends a skill or potion")
	b.select_member(1)
	b.command("attack", target.pos, target.id)
	b.select_member(2)
	b.step(0.3)
	_check(h.pos.x > start.x and h.order == "attack", "explicit chase survives switching away")
	return true


func _spells() -> bool:
	for role in 3:
		var b := Party.new("practice", 3, 18)
		var target := _stage(b, role, 100)
		var h := b.hero
		var row: Dictionary = h.build.skill_rows[h.build.slots[0]]
		var label: String = row.name
		var frames := ceili(row.windup / DT - b.EPS)
		var mana: float = h.mp
		var damage: float = b.power(0) * (1 + h.build.stats.spell)
		if role != 2: damage /= 1.0 + 0.06 * target.armor
		b.command("cast", target.pos)
		b.step((frames - 1) * DT)
		_check(h.cast == "q" and h.mp == mana and h.cd[0] == 0, label + " no payment during windup")
		b.command("stop")
		b.step(0.5)
		_check(h.fired == 0 and h.mp == mana and h.cd[0] == 0 and target.hp == target.max_hp, label + " cancelled")
		_check(b.command("cast", target.pos), label + " reissued")
		b.select_member((role + 1) % 3)
		b.step(frames * DT)
		_check(h.fired == 1 and h.mp == mana - row.cost[0] and h.cd[0] == row.cd[0], label + " costs once on release")
		_check(b.hero.fired == 0 and b.hero.mp == b.hero.max_mp and b.hero.cd[0] == 0, label + " selected member unaffected")
		if role == 2:
			_check(target.hp == target.max_hp and b.effects.size() == 1, "wave travels after release")
		b.select_member(role)
		_check(not b.command("cast", target.pos), label + " cooldown blocks repeat")
		b.command("stop")
		b.step(0.9)
		_check(is_equal_approx(target.max_hp - target.hp, damage) and is_equal_approx(h.dealt, damage), label + " damage and ownership")
		_check(is_equal_approx(h.cd[0], row.cd[0] - 0.9) and h.fired == 1, label + " cooldown follows the caster")
	return true


func _casualties() -> bool:
	var b := Party.new("practice", 3, 18)
	b.select_member(1)
	var scout := b.hero
	scout.pos = b.SPAWN + Vector2(940, 0)
	b.step(DT)
	_check(b.exploration.eyes.size() == 3 and b.exploration.eyes[scout.id] == scout.pos, "isolated scout contributes sight")
	b.command("cast", scout.pos + Vector2.RIGHT * 90)
	b.step(DT)
	b.wound(scout, 100000, "test", false)
	b.step(0.5)
	_check(scout.dead and scout.order == "idle" and scout.fired == 0, "death cancels the scout's cast")
	_check(b.exploration.eyes.size() == 2 and not b.exploration.eyes.has(scout.id), "dead scout no longer contributes sight")
	_check(b.phase == "fight" and b.hero.hp > 0 and not b.select_member(1), "only live members selectable")
	b.wound(b.hero, 100000, "test", false)
	b.step(DT)
	_check(b.phase == "fight" and b.hero.hp > 0 and b.exploration.eyes.size() == 1, "last survivor can continue alone")
	b.wound(b.hero, 100000, "test", false)
	b.step(DT)
	_check(b.phase == "lost" and not b.command("move", b.SPAWN), "wipe blocks further orders")
	return true
