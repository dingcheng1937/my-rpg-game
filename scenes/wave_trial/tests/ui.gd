extends SceneTree
## Input-level smoke test. Optional -- --capture=<existing-directory> saves gameplay frames.
const Trial := preload("res://scenes/wave_trial/main.tscn")
const Data := preload("res://scenes/wave_trial/wave_data.gd")
var game
var out_dir := ""
var failures := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): out_dir=arg.trim_prefix("--capture=")
	call_deferred("_run")

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	root.push_input(event,true)

func _click(pos: Vector2, right := false) -> void:
	var event := InputEventMouseButton.new()
	event.position = pos
	event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event,true)

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _frame(file: String) -> void:
	for i in 3: await process_frame
	if out_dir.is_empty(): return
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_png(out_dir.path_join("wave-"+file+".png"))
	_check(err==OK,"Capture "+file)

func _selection() -> bool:
	var first: String = Data.RULES.default_hero
	_check(game.hud.portrait() == Data.HEROES[first].tex.face, "Initial portrait")
	if game.hero_ids.size() > 1:
		var other: String = game.hero_ids[1]
		var h: Dictionary = Data.HEROES[other]
		_key(KEY_RIGHT)
		await _frame("hero")
		_check(game.sim.hero_id == other and game.hud.portrait() == h.tex.face, "Right selects hero and portrait")
		_key(KEY_LEFT)
		await _frame("hero-back")
		_check(game.sim.hero_id == first, "Left returns to first hero")
		_click(Vector2(930,270))
		await _frame("hero-click")
		_check(game.sim.hero_id == other, "Click on second hero card")
		_key(KEY_SPACE)
		_key(KEY_LEFT)
		await _frame("hero-fight")
		_check(game.sim.phase == "fight" and game.sim.hero_id == other and game.hud.portrait() == h.tex.face, "Hero locked on start")
		for slot in 4:
			var s: Dictionary = Data.SKILLS[h.skills[slot]]
			_check(game.hud.skill_tip(slot)[0].begins_with(s.name) and game.sim.skill(slot).icon == s.icon, "Skill bar follows hero")
		_key(KEY_F2)
		await _frame("hero-lab")
		_check(game.sim.hero_id == other and game.hud.portrait() == h.tex.face, "Practice uses selected hero")
		_key(KEY_N)
		await _frame("dummy")
		_check(game.sim.units[1].kind == game.dummy_ids[1] and game.sim.units[1].kind != Data.RULES.lab_dummy, "Practice cycles enemies")
		_key(KEY_T)
		_check(game.sim.units[1].kind == game.dummy_ids[1], "Reset retains practice enemy")
		_key(KEY_B)
		_check(game.sim.hero_id == other and game.sim.skill_ids == h.skills, "Practice loadout retains hero")
		if other == "wind_hunter":
			_check(await _practice_hunter() == true, "Hunter practice actions complete")
		_key(KEY_F2)
		game.sim._damage(game.sim.hero, 9999999)
		game.sim.step(1.0/60)
		_key(KEY_SPACE)
		await _frame("hero-replay")
		_check(game.sim.phase == "ready" and game.sim.hero_id == other, "Restart retains hero")
		_key(KEY_LEFT)
		await _frame("hero-default")
		_check(game.sim.hero_id == first and game.hud.portrait() == Data.HEROES[first].tex.face, "Default hero restored")
	_key(KEY_F2)
	await _frame("default-lab")
	_click(Vector2(152,481))
	await _frame("dummy-click")
	_check(game.sim.units[1].kind == game.dummy_ids[1], "Mouse selects next dummy")
	for i in range(2, game.dummy_ids.size() + 1):
		var id: String = game.dummy_ids[i % game.dummy_ids.size()]
		_key(KEY_N)
		await _frame("dummy-" + id)
		_check(game.sim.units[1].kind == id and game.sim.phase == "lab", "Practice dummy " + id)
	_check(game.sim.units[1].kind == Data.RULES.lab_dummy, "The dummy list wraps around")
	_key(KEY_F2)
	await _frame("ready-again")
	return true

func _practice_hunter() -> bool:
	var run = game.sim
	var point: Vector2 = run.center(run.units[1])
	_key(KEY_Q)
	_check(game.aiming == 0, "Projectile asks for a direction")
	_click(point)
	for i in 20: run.step(1.0 / 60.0)
	await _frame("arrow")
	for i in 35: run.step(1.0 / 60.0)
	_check(run.total_damage == 165.0 and run.total_cost == 100, "Q hits the chosen dummy once")
	var initial: float = run.hero.ias
	_key(KEY_W)
	_check(game.aiming == -1 and run.cast_slot == 1, "W starts without a click")
	for i in 15: run.step(1.0 / 60.0)
	await _frame("buff")
	_check(run.hero.ias == initial + 40, "W applies attack speed")
	_key(KEY_X)
	_check(run.hero.hp < run.hero.max_hp, "Lab can lower health to test healing")
	_key(KEY_R)
	for i in 18: run.step(1.0 / 60.0)
	await _frame("heal")
	_check(run.hero.hp == run.hero.max_hp and run.total_cost == 325, "R heals without exceeding maximum HP")
	for i in 310: run.step(1.0 / 60.0)
	_check(run.hero.ias == initial, "W expires")
	return true

func _run() -> void:
	if not out_dir.is_empty():
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
		root.move_to_center()
	game = Trial.instantiate()
	root.add_child(game)
	game.muted = true
	await _frame("ready")
	if await _selection() != true: _check(false, "Hero selection did not finish")
	_key(KEY_D)
	_check(game.sim.difficulty==2,"Difficulty cycles on ready screen")
	_key(KEY_D)
	_key(KEY_D)
	_click(Vector2(645,483))
	_check(game.sim.phase=="fight","Click starts the fight")
	_key(KEY_D)
	_check(game.sim.difficulty==1,"Difficulty locks during a run")
	_click(Vector2(523,351),true)
	_check(game.sim.intent=="move","Mouse move order")
	_key(KEY_A)
	_click(Vector2(673,280))
	_check(game.sim.intent=="advance","Attack move order")
	_key(KEY_S)
	_check(game.sim.intent=="idle","Stop")
	_key(KEY_H)
	_check(game.sim.intent=="hold","Hold")
	_key(KEY_F1)
	await _frame("pause")
	_check(game.paused,"Pause")
	_key(KEY_ESCAPE)
	_key(KEY_Q)
	_click(Vector2(275,430))
	_check(game.sim.cast_slot==0,"Left click confirms skill")
	for i in 40: game.sim.step(1.0/60)
	await _frame("fight")
	var old = game.sim
	var cd: float = old.cooldowns[0]
	var hp: float = old.hero.hp
	_key(KEY_F2)
	await _frame("lab")
	_check(game.sim.phase=="lab","Enter lab")
	_key(KEY_W)
	_click(Vector2(748,315))
	for i in 65: game.sim.step(1.0/60)
	_check(game.sim.total_damage==90.0,"Stun via key and mouse")
	_key(KEY_T)
	_check(game.sim.total_damage==0.0,"Lab reset")
	_click(Vector2(112,435))
	_key(KEY_T)
	_check(game.sim.test_resist==0.0,"Reset preserves resistance")
	_key(KEY_F2)
	_check(game.sim==old and cd==old.cooldowns[0] and old.hero.hp==hp,"Return to frozen run")
	for i in 7:
		for u in old.units:
			if u.id>0: old._damage(u,99999)
		old.next_spawn = 0.0
		old.step(1.0/60)
	await _frame("market")
	_check(old.phase=="break","Reached the wave shop")
	if Data.ITEMS.size() > 6:
		_click(Vector2(585,297))
		await _frame("market-more")
		_check(game.hud.action_at(Vector2(207,362)) == ["shop",6], "Second shop page starts with item 6")
		if old.item_price(6) <= old.coins:
			_click(Vector2(207,362))
			_check(old.inventory == [6], "Second page buys the correct item")
			_click(Vector2(900,662),true)
			_check(old.inventory.is_empty(), "Selling before returning to first page")
		for page in ceili(Data.ITEMS.size() / 6.0) - 1:
			_click(Vector2(585,297))
			await process_frame
		_check(game.shop_page == 0, "Shop pages wrap around")
		await _frame("market-first")
	_click(Vector2(234,226))
	_click(Vector2(207,362))
	_click(Vector2(480,630))
	_check(old.chosen==0 and old.points==0 and old.inventory==[0],"Reward and upgrade buttons")
	_key(KEY_F2)
	_key(KEY_B)
	_check(game.sim.hero.dmg==old.hero.dmg and game.sim.skills==old.skills and game.sim.hero.level==9,"Lab copies gear, boons and skill upgrades")
	_key(KEY_C)
	game.cursor = Vector2(748,315)
	_key(KEY_Q)
	for i in 60: game.sim.step(1.0/60)
	_check(is_equal_approx(game.sim.total_damage,320.0*0.75*old.hero.spell),"Quick cast reflects Q upgrade and equipment")
	_key(KEY_F2)
	await _frame("upgraded")
	_click(Vector2(532,472))
	_check(game.sim!=old and game.sim.wave==1 and game.sim.inventory.is_empty(),"Start a gearless trial")
	await _frame("trial")
	_key(KEY_F2)
	_key(KEY_F3)
	_check(game.sim.phase=="lab","Practice cannot overwrite the trial checkpoint")
	_key(KEY_F2)
	_key(KEY_F3)
	_check(game.sim==old and game.records.is_empty(),"Abort without recording a result")
	await _frame("abort")
	_click(Vector2(532,472))
	game.sim._damage(game.sim.hero,2000)
	await _frame("trial_loss")
	_check(game.sim==old and not game.records[true].cleared and old.coins==25,"Losing a trial returns to the shop")
	_click(Vector2(691,472))
	_check(game.sim!=old and game.sim.inventory==[0],"Start the equipped trial")
	for i in 12:
		for u in game.sim.units:
			if u.id>0: game.sim._damage(u,99999)
		game.sim.next_spawn = 0.0
		game.sim.step(1.0/60)
	await _frame("trial_results")
	_check(game.sim==old and game.records[false].cleared and old.coins==25 and old.kill_count==6, "Trial wins never farm rewards")
	_click(Vector2(900,662),true)
	_check(old.inventory.is_empty(),"Right-click sells gear")
	_key(KEY_SPACE)
	_check(old.phase=="fight" and old.wave==1 and game.records.is_empty(),"Advance")
	old._damage(old.hero,2000)
	old.step(1.0/60)
	await _frame("end")
	_key(KEY_SPACE)
	_check(game.sim.phase=="ready" and game.sim!=old,"Replay")
	print("UI smoke test completed with %d failure(s)" % failures)
	quit(1 if failures>0 else 0)
