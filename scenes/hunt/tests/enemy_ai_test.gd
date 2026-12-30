extends SceneTree
## Exercise each counter with the live hunt's cast, damage and interrupt paths.
const Battle = preload("res://scenes/hunt/battle.gd")
const Run = preload("res://scenes/hunt/loadout.gd")
const AI = preload("res://scenes/hunt/enemy_ai.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	_guard()
	_sniper()
	_caster()
	_healer()
	_boss()
	_champions()
	_teamwork()
	_wave_counters()
	_scaling()
	# Let the audio server release the stopped title track in fast headless runs.
	await create_timer(0.45).timeout
	print("Hunt enemy AI: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _fight():
	var b := Battle.new(Run.new(true),34)
	b.start()
	b.obstacles.clear()
	b._create_squad(b.SPAWN + Vector2(140,0),11,true)
	b.clock = 10.0
	return b


func _enemy(b, role: String, distance := 140.0) -> Dictionary:
	for u in b.squads.back().members:
		if u.kind == role:
			u.pos = b.hero.pos + Vector2(distance,0)
			return u
	return {}


func _resolve(b, u: Dictionary) -> void:
	for frame in 180:
		if u.cast == "": break
		b._mob_step(u,b.DT)
	_check(u.cast == "", u.kind+" resolves in three seconds")


func _guard() -> void:
	for dodge in [false,true]:
		var b = _fight()
		var guard := _enemy(b,"guard")
		_check(b._begin_threat(guard), "guard can wind up at medium distance")
		_check(not b._begin_threat(_enemy(b,"sniper")), "one wind-up per group")
		var mark: Vector2 = guard.aim
		if dodge: b.hero.pos.y += 65
		_resolve(b,guard)
		_check((b.hero.hp == b.hero.max_hp) == dodge,"step out of the lane to avoid charge")
		_check(guard.pos.is_equal_approx(mark) and guard.recovery > 1.0, "charge ends in a punish window")
		if not dodge:
			var expected: float = guard.dmg * AI.VETERAN_THREAT_SCALE * b.item_effects.physical_multiplier(b)
			_check(is_equal_approx(b.hero.max_hp-b.hero.hp,expected), "charge only hits once")
	var fight = _fight()
	var shield := _enemy(fight,"guard")
	fight.obstacles.append({"pos":fight.hero.pos+Vector2(60,0),"radius":20.0})
	_check(not fight._begin_threat(shield), "a rock blocks the charge")
	fight.obstacles.clear()
	_check(fight._begin_threat(shield), "clear lane allows the charge")
	fight.stun_enemy(shield,1.0)
	_check(shield.cast == "" and fight.interrupts == 1, "stun cancels charge")


func _sniper() -> void:
	for response in ["stay","sidestep","cover"]:
		var b = _fight()
		var u := _enemy(b,"sniper",220)
		_check(b._begin_threat(u),"sniper sees player")
		b.hero.pos.y += 70
		for frame in 74: b._mob_step(u,b.DT)
		_check(u.cast_left <= AI.SHOT_LOCK and u.dir.dot(u.pos.direction_to(b.hero.pos)) > 0.999,"tracks before lock")
		if response == "sidestep": b.hero.pos.y -= 70
		if response == "cover": b.obstacles.append({"pos":u.pos.lerp(b.hero.pos,0.5),"radius":24.0})
		_resolve(b,u)
		_check((b.hero.hp < b.hero.max_hp) == (response=="stay"),"locked shot "+response)
		_check(b.blocked_shots == (1 if response=="cover" else 0),"cover feedback")
	var fight = _fight()
	var sniper := _enemy(fight,"sniper",75)
	sniper.next_cast = 20.0
	fight._mob_step(sniper,0.1)
	_check(sniper.pos.distance_to(fight.hero.pos) > 75,"sniper breaks away")


func _caster() -> void:
	for dodge in [false,true]:
		var b = _fight()
		var caster := _enemy(b,"caster")
		_check(b._begin_threat(caster),"caster draws rune")
		if dodge: b.hero.pos.y += AI.RUNE_RADIUS + 1
		_resolve(b,caster)
		_check((b.hero.hp == b.hero.max_hp) == dodge,"rune targets original ground")


func _healer() -> void:
	for interrupt in [false,true]:
		var b = _fight()
		var healer := _enemy(b,"healer")
		var ally := _enemy(b,"guard",500)
		b.squads[0].members[0].hp = 1
		_check(b._patient(healer).is_empty(),"only heals its own squad")
		ally.hp *= 0.5
		var hp: float = ally.hp
		b._mob_step(healer,0.1)
		_check(healer.pos.x > b.hero.pos.x+140,"healer moves toward ally, away from hero")
		ally.pos = healer.pos + Vector2(40,0)
		_check(b._begin_threat(healer) and healer.cast_id==ally.id, "telegraph linked to injured ally")
		if interrupt: b.stun_enemy(healer,0.8)
		_resolve(b,healer)
		_check((ally.hp == hp) == interrupt, "interrupt prevents healing")
		if not interrupt:
			_check(is_equal_approx(ally.hp-hp,minf(healer.spell_power,ally.max_hp-hp)), "no bonus to healing")
		else:
			b.clock = b.squads.back().spell_at
			_check(b._begin_threat(_enemy(b,"guard",120)), "the next escort can act after a heal is interrupted")


func _boss() -> void:
	for distance in [60,130,200]:
		var b = _fight()
		var boss := _enemy(b,"boss",130)
		boss.hp *= 0.4
		_check(b._begin_threat(boss) and boss.ring,"low health opens shock ring")
		b.hero.pos.x = boss.pos.x-distance
		_resolve(b,boss)
		_check((b.hero.hp < b.hero.max_hp) == (distance == 130),"inside or outside ring is safe")
		b.clock += 12
		b.hero.pos = b.SPAWN
		_check(b._begin_threat(boss) and not boss.ring,"next attack returns to slam")
	for late in [false,true]:
		var b = _fight()
		var boss := _enemy(b,"boss")
		_check(b._begin_threat(boss) and not boss.ring,"opening slam")
		b.loadout.upgrade(1)
		_check(b.cast_at(1,b.hero.pos + Vector2(0,180)), "start actual vanguard leap")
		b.hero.cast_left = 0.35 if late else 0.12
		boss.cast_left = b.DT
		b._mob_step(boss,b.DT)
		_check((b.hero.stun>0) == late and (b.hero.hp < b.hero.max_hp) == late, "slam uses the animated ground position")


func _champions() -> void:
	var b = _fight()
	var elite_count := 0
	for group in b.squads:
		if group.id <= b.Groups.OPENING.size(): _check(not group.elite, "opening camps use ordinary leaders")
		if group.elite and not group.boss: elite_count += 1
		for u in group.members:
			_check(u.get("champion",false) == (group.elite and u.captain), "heroes only lead elite camps and hunts")
	_check(elite_count >= 6, "wilderness has roaming elite encounters")
	var group: Dictionary = b.squads.back()
	_check(group.boss and group.elite, "hunt is led by a champion")
	for kind in AI.CAPTAINS:
		var unit: Dictionary = b.Groups.stats(kind,8,true)
		unit.kind = kind
		var stats := unit.duplicate()
		AI.equip_captain(unit)
		_check(unit.hero_item in AI.Items.IDS and unit.hero_skill != "", kind+" loadout visible")
		_check(unit.max_hp>stats.max_hp or unit.dmg>stats.dmg or unit.armor>stats.armor or unit.period<stats.period, kind+" equipment is functional")
	var chief := _enemy(b,"boss",185.0)
	_check(b._begin_threat(chief) and chief.cast == "rush", "hunter chooses a charge outside slam reach")
	b.stun_enemy(chief,0.5)
	_check(chief.cast == "" and chief.stun > 0, "champion can be interrupted")
	b.clock += 12.0
	chief.stun = 0.0
	chief.pos = b.hero.pos+Vector2(90,0)
	_check(b._begin_threat(chief) and chief.cast == "slam", "same hunter changes skill at short range")


func _teamwork() -> void:
	var b = _fight()
	var group: Dictionary = b.squads.back()
	var guard := _enemy(b,"guard",120)
	var healer := _enemy(b,"healer",140)
	var boss := _enemy(b,"boss",150)
	boss.hp *= 0.25
	_check(not b._begin_threat(guard), "reserve the shared cooldown for a critical heal")
	healer.item_silence = 0.5
	_check(AI.choose(b,guard,group) == "rush", "silencing the healer releases the group cooldown")
	healer.item_silence = 0.0
	_check(b._begin_threat(healer) and healer.cast_id==boss.id, "the healer rescues its own captain")
	var before: Vector2 = guard.pos
	b._mob_step(guard,0.1)
	_check(guard.pos.distance_to(b.hero.pos)<before.distance_to(b.hero.pos) and guard.moving, "guard moves in front of channeling healer")
	b = _fight()
	group = b.squads.back()
	guard = _enemy(b,"guard",120)
	var shooter := _enemy(b,"sniper",175)
	_check(b._begin_threat(guard), "guard opens a charge lane")
	_check(AI.reposition(b,shooter,0.2) and absf(shooter.pos.y-b.hero.pos.y)>1.0, "sniper flanks the charge")
	b.clock = group.spell_at
	_check(not b._begin_threat(_enemy(b,"boss",130)), "sniper has priority for the follow-up")
	_check(b._begin_threat(shooter) and shooter.cast=="snipe", "follow-up has a visible shot warning")


func _wave_counters() -> void:
	# Swap just the ranged escort. Take the same step after the shot locks.
	for index in 3:
		for lineup in ["BGHS","BGHC"]:
			for step in [0,40,100]:
				var run := Run.new()
				run.set_hero(index)
				run.gain_xp(run.Lane.EXPERIENCE.total_xp[7])
				var b := Battle.new(run,104)
				b.start()
				b.obstacles.clear()
				var group := b._create_squad(b.SPAWN+Vector2.RIGHT*200,8,true,lineup)
				var shooter: Dictionary = group.members.back()
				shooter.pos = b.hero.pos + Vector2.RIGHT*200
				b.clock = 10.0
				var sniper: bool = lineup == "BGHS"
				_check(b._begin_threat(shooter) and shooter.cast == ("snipe" if sniper else "curse"),
					"ranged escort starts the advertised cast")
				_check(is_equal_approx(group.spell_at-b.clock,AI.VETERAN_CAST_GAP),"veteran team cast interval")
				if sniper:
					while shooter.cast_left > AI.SHOT_LOCK: b._mob_step(shooter,b.DT)
				b.hero.pos.y += step
				_resolve(b,shooter)
				var hit: bool = step == 0 or (not sniper and step == 40)
				var damage: float = shooter.spell_power*b.item_effects.physical_multiplier(b) if sniper else (
					shooter.spell_power+AI.VETERAN_RUNE_BONUS)*(1.0-run.stats.resistance)
				var amount := damage*AI.VETERAN_THREAT_SCALE if hit else 0.0
				_check(is_equal_approx(b.hero.max_hp-b.hero.hp,amount),
					"hero %d, %s, lateral step %d applies mitigation once" % [index,lineup,step])


func _scaling() -> void:
	var b := Battle.new(Run.new(),55)
	b.start()
	b.obstacles.clear()
	for group in b.squads:
		for u in group.members:
			var scale := AI.ELITE_THREAT_SCALE if group.elite else 1.0
			_check(u.get("threat_scale",1.0)==scale, "ordinary camps keep base damage")
	for fixed in [false,true]:
		var group := b._create_squad(b.SPAWN+Vector2.RIGHT*140,5,true,"BGHS",fixed)
		var shooter := _enemy(b,"sniper",200)
		var stats := b.Groups.stats("sniper",5,false)
		_check(shooter.dmg==stats.dmg and shooter.spell_power==stats.spell_power,"base attack and power preserved")
		b.clock += 10.0
		var hp: float = b.hero.hp
		_check(b._begin_threat(shooter),"opening sniper casts")
		_resolve(b,shooter)
		var scale := 1.0 if fixed else AI.ELITE_THREAT_SCALE
		_check(is_equal_approx(hp-b.hero.hp,stats.spell_power*scale*b.item_effects.physical_multiplier(b)),
			"only the roaming hunt gets the bonus")
		_check(is_equal_approx(group.spell_at-b.clock,b.Encounters.CAST_GAP),"original opening and fixed cast gap")
