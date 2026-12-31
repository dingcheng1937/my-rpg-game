extends "res://scenes/rpg/tests/survival_ui_test.gd"
## Sight and targeting use the whole team. No test depends on which
## portrait is selected or on camera position.
const Battle = preload("res://scenes/rpg/survival/battle.gd")


func _initialize() -> void:
	await process_frame
	_spawn()
	_clock_and_camera()
	_observers()
	_corner_pursuit()
	_rotation()
	_focus_and_cover()
	_rescue_timing()
	game.queue_free()
	await process_frame
	print("Survival hunters: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _clock_and_camera() -> void:
	_key(KEY_ENTER)
	var b = game.battle
	b.clock = 168.0-b.DT
	_key(KEY_P)
	game._process(40)
	_check(b.clock<168 and b.incoming==Vector2.ZERO,"pause before warning")
	_key(KEY_P)
	_key(KEY_G)
	game._process(20)
	_check(b.clock<168 and b.incoming==Vector2.ZERO,"shopping before warning")
	_key(KEY_G)
	game._process(b.DT)
	_check(is_equal_approx(b.clock,168) and b.incoming!=Vector2.ZERO,"warning exactly twelve seconds before")
	_click(game.hud.WARNING)
	_check(not game._following and b.order_log.is_empty(),"inspect arrival without ordering a move")
	b.clock = 180.0-b.DT
	_key(KEY_P)
	game._process(3)
	_check(b.hunts==0,"pause before departure")
	_key(KEY_P)
	game._process(b.DT)
	var g: Dictionary = b.squads.back()
	_check(g.boss and g.wave==1 and is_equal_approx(g.departure,180.0),"first pursuit leaves on time")
	_key(KEY_SPACE)
	var camera: Vector2 = game.field.position
	var selected: Array = game.selected.duplicate()
	_click(game.hud._hunt_box(0))
	_check(game.field.position!=camera and game.selected==selected and b.order_log.is_empty(),"hunt badge only moves camera")
	_key(KEY_L)
	_check(not b.fast_travel,"active pursuit prevents fast travel")
	_key(KEY_P)
	_key(KEY_F2)
	_key(KEY_H)
	game._process(10)
	_check(b.clock==g.departure and game.plans_for(1).size()==1,"plan while pursuit paused")
	_key(KEY_P)
	game._process(b.DT)
	_check(b.party[1].hold and b.clock>g.departure,"resume moves world and executes plan")


func _observers() -> void:
	var b := Battle.new(77)
	b.clock = 168
	b._schedule()
	var point := b.incoming
	var scout := b.add_companion(b.actors[0],"illusion",30.0,60.0)
	scout.pos = point
	b._schedule()
	_check(b.incoming!=Vector2.ZERO and b.incoming.distance_to(point)>620,"scout invalidates reservation")
	point = b.incoming
	var ward := {"pos":point+Vector2.RIGHT*415,"item":200,"until":600}
	b.actors[2].supplies.wards.append(ward)
	b._schedule()
	_check(b.incoming!=point and b.incoming!=Vector2.ZERO,"guard ring would cross newly placed ward vision")
	b._project_views()
	b.clock = 180
	b._schedule()
	for u in b.squads.back().members:
		_check(not b.visible_at(u.pos),"entire escort outside sight")
	_check(not b._outside_sight(ward.pos,false) and not b._outside_sight(scout.pos,false),"ordinary replacements respect scouts and wards")
	var cover := b.actors[1].supplies.wards
	for x in range(0,5100,450):
		for y in range(0,3700,450):
			cover.append({"pos":Vector2(x,y),"item":200,"until":800})
	b.clock = 360
	b._schedule()
	_check(b.hunts==1 and b.next_boss_at==360 and b.boss_count==1 and b.incoming==Vector2.ZERO,"no safe place holds the scheduled wave")
	cover.clear()
	b.clock += 0.5
	b._schedule()
	_check(b.hunts==1,"retry is throttled")
	b.clock += 0.5
	b._schedule()
	_check(b.hunts==2 and b.next_boss_at==540 and b.boss_count==2,"retry does not shift the next deadline")


func _corner_pursuit() -> void:
	# The first global placement pass used to put these waves more than
	# 2,000 px away, despite clear sites inside the normal pursuit ring.
	for scenario in [[1048,Vector2(369,258)],[1267,Vector2(370,2814)]]:
		var b := Battle.new(scenario[0],false,6)
		for h in b.party:
			h.pos = b._outside(scenario[1]+h.pos-b.SPAWN,b.SPAWN)
			b.command_for(h,"guard")
		var focus := b._squad_focus()
		b.clock = 168
		b._schedule()
		var site := b.incoming
		_check(site!=Vector2.ZERO and site.distance_to(focus)<=1020 and b._outside_sight(site,true),"nearby but unseen site at the map edge")
		# With every nearby site observed, keep the distant option. Extra
		# placement rolls must not advance the world's random stream.
		var covered := Battle.new(scenario[0],false,6)
		for h in covered.party: h.pos = b.party[h.party_index].pos
		for i in 12:
			var ward := focus+Vector2.from_angle(i*TAU/12)*820
			covered.actors[0].supplies.wards.append({"pos":ward,"until":200,"item":200})
		covered.clock = 168
		covered._schedule()
		var far := covered.incoming
		_check(far!=Vector2.ZERO and far.distance_to(focus)>1020 and covered._outside_sight(far,true),"distant fallback instead of revealing the escort")
		_check(covered._rng.state==b._rng.state,"placement retries leave subsequent rolls alone")
		var g := _launch(b,1)
		_check(g.boss and g.home==site and g.members.all(func(u): return not b.visible_at(u.pos)),"honor warning without spawning on screen")
		var leader: Dictionary = g.members.front()
		var target := b._victim(leader)
		var reached := false
		for i in 60*20:
			b.clock += b.DT
			b._update_groups(b.DT)
			if leader.pos.distance_to(target.pos)<=240 and not b.is_blocked(leader.pos,target.pos):
				reached = true
				break
		_check(reached,"pursuit passes obstacles and reaches the defending squad")


func _launch(b: Battle, wave: int) -> Dictionary:
	b.clock = wave*b.BOSS_INTERVAL
	b._schedule()
	return b.squads.back()


func _rotation() -> void:
	for fallen in [[],[0,1],[1]]:
		var b := Battle.new(3558)
		var first := _launch(b,1)
		var second := _launch(b,2)
		_check(first.members.map(func(u): return u.kind)==["boss","guard","healer","sniper"],"first roles")
		_check(second.members.map(func(u): return u.kind)==["boss","guard","healer","caster"],"second roles")
		for i in fallen:
			var g: Dictionary = [first,second][i]
			b.actors[0].deal(g.members[0],99999,"pure")
			b._sweep()
		_check(b.chests.size()==fallen.size() and not b.rescues and b.boss_count==2,"captain chest alone")
		var expected: Dictionary = second if fallen==[1] else first
		var survivor: Dictionary = first if fallen==[1] else second
		var missile: Dictionary = expected.members.back()
		b._shoot(missile,b.party[0],400,120)
		var progress := [b.kills,b.loadout.gold,b.loadout.xp,b.boss_kills,b.chests.size(),b.defeated_hunts]
		var wave := _launch(b,3)
		_check(b.boss_count==2 and not b._by_squad.has(expected.id) and b._by_squad.has(survivor.id),"oldest beheaded first %s" % [fallen])
		_check(b.bolts.is_empty() and b.enemy(missile.id).is_empty(),"retired shots and IDs removed")
		_check(wave.level==11 and wave.members.any(func(u):return u.kind=="sniper") and wave.members.any(func(u):return u.kind=="caster"),"third wave combined threats")
		_check(progress==[b.kills,b.loadout.gold,b.loadout.xp,b.boss_kills,b.chests.size(),b.defeated_hunts] and b.rescues==0,"retirement no credit")


func _focus_and_cover() -> void:
	var a := Battle.new(71)
	var b := Battle.new(71)
	for world in [a,b]:
		world.party[2].pos += Vector2(650,-380)
		_launch(world,1)
	b.select_member(2)
	var left := _launch(a,2)
	var right := _launch(b,2)
	var positions := func(u): return [u.pos,u.dir,u.kind,u.hp,u.dmg]
	_check(left.members.map(positions)==right.members.map(positions),"caster flank fixed across selection")
	var hunter: Dictionary = left.members[0]
	var target := a._victim(hunter)
	hunter.victim = target.id
	a.select_member(2)
	_check(a._victim(hunter)==target,"target pinned while switching portraits")
	target.hp = 0
	_check(a._victim(hunter).hp>0 and a._victim(hunter).id!=target.id,"retarget after death")
	var solo := Battle.new(71,false,1)
	var group := solo._create_squad(solo.SPAWN+Vector2(165,0),5,true,"S")
	var sniper: Dictionary = group.members[0]
	sniper.victim = solo.hero.id
	sniper.next_cast = 0
	group.spell_at = 0
	solo.hero.item_hidden = true
	solo._mob_step(sniper,solo.DT)
	_check(sniper.cast=="" and sniper.windup<0,"no offensive casts into invisibility")
	solo.hero.item_hidden = false
	_check(solo.EnemyAI.begin(solo.actors[0],sniper,group,solo.hero,"snipe"),"unobstructed lock")
	var hp: float = solo.hero.hp
	sniper.cast_left = 0.1
	solo.obstacles.append({"kind":"rock","pos":solo.SPAWN+Vector2(82,0),"radius":32.0})
	solo._advance_threat(sniper,0.1)
	_check(solo.blocked_shots==1 and solo.hero.hp==hp,"rock blocks the locked sniper shot")
	group.spell_at = 0
	sniper.next_cast = 0
	sniper.recovery = 0
	solo._mob_step(sniper,solo.DT)
	_check(sniper.windup<0 and sniper.cast=="","no new attack through rock")


func _rescue_timing() -> void:
	for wipe in [false,true]:
		var b := Battle.new(55)
		var g := _launch(b,1)
		b.actors[0].deal(g.members[2],99999,"pure")
		b._sweep()
		_check(g.captain_id>0 and g.active and b.chests.is_empty() and not b.rescues,"healer first")
		for u in g.members: b.actors[0].deal(u,99999,"pure")
		b._sweep()
		if wipe:
			for h in b.party: h.hp = 0
		b._tick(b.DT)
		_check(not b.rescues and b._reward_count==0,"no rescue bank")
		if wipe:
			_check(b.phase=="lost" and b.growth.pending.is_empty(),"simultaneous wipe wins over rescue")
		else:
			b.party[0].hp = 0
			b._check_party()
			_check(not b.rescue(0) and b.phase=="fight","cannot bank a future rescue")
