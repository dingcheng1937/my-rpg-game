extends "res://scenes/frontline/tests/ui_test.gd"
## Exercise the real game scene with viewport input, including pause, key maps
## and renderer speed. Optional captures come from Godot's own viewport.

const First := preload("res://scenes/frontline/first_wave.tscn")


func _run() -> void:
	if folder != "":
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
		DirAccess.make_dir_recursive_absolute(folder)
	game = First.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.muted = true
	game.cursor = Vector2.ZERO
	await _frame("ready")
	_check(game.opening and game.sim.hero_id=="wind_hunter","Dedicated scene starts at hero selection")
	_check(game.hud.action_at(Vector2(600,500))[0]=="start","Central start")
	_click(Vector2(680,335))
	_check(game.sim.hero_id=="ninja_mage","Select Lina")
	_key(KEY_2)
	await _frame()
	_check(game.sim.hero.level==6 and game.sim.hero.ranks==[3,1,1,1],"Legal six")
	_click(Vector2(785,412))
	await _frame("preset")
	_check(game.sim.hero.level==16 and game.sim.rival.level==16,"Max skills")
	_click(Vector2(584,503))
	_check(game.sim.phase=="fight","Mouse start")
	_click(Vector2(540,447),true)
	_advance(272)
	_check(game.sim.hero.pos.x>455,"Walk to front through ally wave")
	_key(KEY_W)
	_click(Vector2(659,380))
	_advance(16)
	_check(game.sim.hero.cast_slot==1,"Windup in progress")
	await _frame("windup")
	_key(KEY_F9)
	_check(game.sim.hero.cast_slot==-1 and game.sim.hero.level==16 and game.sim.clock==0 and game.sim.phase=="fight","Mid-cast rematch")
	_check(game.fx.telegraphs.is_empty() and game.fx.shots.is_empty() and game.fx.souls.is_empty() and game.fx.pulses.is_empty(),"Clean effects")
	_key(KEY_F2)
	_key(KEY_T)
	_click(Vector2(328,409))
	_advance(31)
	_check(game.sim.cooldowns[1]>0 and game.sim.hero.stacks==1 and not game.fx.telegraphs.is_empty(),"Classic T releases LSA")
	_key(KEY_F10)
	_check(game.sim.hero_id=="wind_hunter" and game.sim.rival.hero_id=="ninja_mage" and game.classic,"Swap preserves controls")
	_check(game.sim.hero.stacks==0 and game.sim.hero.souls==0 and game.sim.bolts.is_empty() and game.sim._effects.is_empty(),"Swap resets resources and attacks")
	_key(KEY_X)
	_advance(44)
	_check(game.sim.cooldowns[1]>0 and game.sim.cooldowns[0]==0,"Classic X middle raze")
	_key(KEY_F2)
	_key(KEY_P)
	_check(game.overlay=="" and game.sim.inventory.is_empty(),"Loadout locked")
	_key(KEY_K)
	await _frame("checks")
	var before: float = game.sim.clock
	_advance(30)
	_check(game.overlay=="checks" and game.sim.clock==before and game.comparisons.size()==7,"Isolated checks pause")
	for row in game.comparisons: _check(row[3],"Live panel "+row[0])
	_click(Vector2(452,124))
	await _frame("experience")
	_check(game.panel_index==1 and game.comparisons.size()==7 and game.sim.clock==before,"Lane comparison is isolated")
	for row in game.comparisons: _check(row[3],"Lane panel "+row[0])
	_click(Vector2(620,590))
	_check(game.overlay=="","Close checks")
	_key(KEY_F1)
	await _frame("pause")
	_key(KEY_K)
	_key(KEY_ESCAPE)
	_advance(30)
	_check(game.overlay=="pause" and game.sim.clock==before,"A measurement launched while paused returns to pause")
	await _frame()
	_click(Vector2(885,505))
	_check(game.sim.phase=="ready" and game.overlay=="" and game.preset==16,"Reselect preset without leaving practice")
	_key(KEY_F4)
	await _frame()
	_check(not game.opening and game.sim.camp_timers.size()==2,"Back to continuous scene")
	_key(KEY_SPACE)
	_advance(1810)
	_check(game.sim.wave==2 and game.sim.next_wave>28,"Original lane rolls into wave 2")
	_key(KEY_F1)
	_key(KEY_F4)
	_key(KEY_1)
	await _frame()
	_check(game.opening and game.sim.phase=="ready" and game.sim.hero.level==1,"Open practice again")
	for id in ["wind_hunter","ninja_mage"]:
		await _play(id)
	for id in ["wind_hunter","ninja_mage"]:
		var baseline := _replay(id,60)
		for fps in [30,60,120]:
			_check(_replay(id,fps)==baseline,"Render-independent replay "+id+" at %d"%fps)
			_verify_release(id,fps)
	await _encounter()
	print("Opening UI: %d checks, %d failures" % [checks,errors])
	game.queue_free()
	await process_frame
	quit(1 if errors else 0)


func _play(id: String) -> void:
	game._reset(id)
	var b = game.sim
	var mage := id == "ninja_mage"
	_key(KEY_Q if mage else KEY_W,true)
	_key(KEY_SPACE)
	_click(Vector2(520,426),true)
	_advance(254)
	await _frame("lane_"+id)
	if mage:
		_key(KEY_Q)
		_click(Vector2(707,391))
		_advance(40)
		_check(game.fx.spells.size()==1 and game.fx.spells[0].pos==b._effects[0].pos,"Dragon Slave and collision share a position")
		await _frame("dragon")
	for i in 34:
		if not mage and i==21:
			_click(Vector2(382,452),true)
		var target := {}
		for u in b.units:
			if u.kind not in ["melee","ranged"] or not u.seen or u.team!=1 or u.hp<=0: continue
			# Use the short-range hero from behind his creeps. Lina can pursue.
			if not mage and b.hero.pos.distance_to(u.pos)>b.hero.range+6: continue
			if target.is_empty() or u.hp < target.hp: target = u
		if (mage or i<21) and not target.is_empty() and target.id != b.attack_target and b.hero.windup<0:
			_click(b.center(target),true)
		_advance(30)
		if i==6: await _frame("battle_"+id)
		if i==18: await _frame("after_"+id)
	_check(b.hero.fired>0 and b.rival.fired>0,"Both sides acted "+id)
	if mage: _click(Vector2(561,250),true)
	_advance(200)
	await _frame("camp_"+id)
	_advance(640)
	# A ranged survivor may still be trading with a pulled centaur at 30 s.
	while b.clock < 60 and b.units.any(func(u): return u.kind in b.LANE_UNITS):
		_advance(60)
	print("INPUT ",id," t=",b.ticks," level=",b.hero.level," gold=",b.coins," scores=",b.hero.last_hits,"/",b.hero.denies," deaths=",b.deaths," hp=",int(b.hero.hp),
			" ai=",b.rival.last_hits,"/",b.rival.denies," income=",b.records," camp=",b.rival_state," units=",b.units.size())
	_check(b.clock>30 and b.wave==1,"Play through 30 s "+id)
	_check(not b.units.any(func(u):return u.kind in b.LANE_UNITS),"The entire wave was resolved "+id)
	_check(b.hero.last_hits>0 and b.records[0].lane>0,"Secure a last hit with player input "+id)
	_check(b.hero.level>=2 and b.records[0].xp>=200,"Earn a level with proximity XP "+id)
	_key(KEY_F9)
	_check(game.sim.hero.points==1 and game.sim.hero.ranks==[0,0,0,0] and game.sim.units.size()==16,"Level one reset "+id)


func _replay(id: String, fps: int) -> Array:
	game.preset = 6
	game._reset(id)
	_key(KEY_SPACE)
	_click(Vector2(514,453),true)
	for i in 9*fps:
		if i==4*fps:
			_key(KEY_Q)
			if id=="ninja_mage": _click(Vector2(699,413))
		if i==5*fps: _click(Vector2(657,395),true)
		game._process(1.0/fps)
	var b = game.sim
	_check(b.ticks==540,"Fixed combat clock")
	var snapshot := [b.ticks,b.coins,b.rival_coins,b.xp,b.rival_xp,b.cooldowns,b.rival_cooldowns,b._roll.state]
	for u in b.units:
		snapshot.append([u.id,u.hp,u.pos,u.dir,u.target,u.fired,u.windup,u.timer,u.stun,u.get("mp",0)])
	return snapshot


func _verify_release(id: String, fps: int) -> void:
	game.preset=6
	game._reset(id)
	_key(KEY_SPACE)
	var mage := id=="ninja_mage"
	var b = game.sim
	var release := 27 if mage else 41
	_key(KEY_W)
	if mage: _click(b.center(b.hero)+Vector2.RIGHT*80)
	var exposed := false
	var landed := false
	var synced := true
	for frame in fps:
		game._process(1.0/fps)
		if b.ticks<release:
			synced = synced and b.cooldowns[1]==0 and game.fx.telegraphs.is_empty() and game.fx.pulses.is_empty()
			continue
		if not exposed:
			exposed = true
			synced = synced and b.ticks<=release+1 and b.cooldowns[1]>0 and b.hero.cast_slot<0
			if not mage: synced = synced and game.fx.pulses.any(func(effect):return effect.kind=="gale")
		if mage and b.ticks<release+30:
			synced = synced and game.fx.telegraphs.size()==1 and game.fx.telegraphs[0].t==b._effects[0].left
		elif mage and not landed:
			landed=true
			synced = synced and b.ticks<=release+31 and game.fx.telegraphs.is_empty() and b._effects.is_empty()
	_check(synced and exposed and (not mage or landed),"First display frame reflects release/landing %s %d FPS"%[id,fps])


func _encounter() -> void:
	game.preset = 16
	game._reset("wind_hunter")
	_key(KEY_SPACE)
	_click(Vector2(541,415),true)
	_advance(250)
	_key(KEY_W)
	_advance(45)
	await _frame("raze")
	_advance(28)
	_click(Vector2(600,236),true)
	_advance(137)
	await _frame("neutrals")
	_key(KEY_F10)
	_click(Vector2(510,413),true)
	_advance(241)
	_key(KEY_W)
	_click(Vector2(647,393))
	_advance(37)
	_check(game.fx.telegraphs.size()>=1 and game.fx.telegraphs[0].t==game.sim._effects[0].left,"Exact seal timer in display and battle")
	await _frame("seal")
	_advance(22)
	await _frame("stun")
