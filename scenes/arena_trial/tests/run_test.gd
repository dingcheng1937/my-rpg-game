extends SceneTree
## Main-scene integration. The combat suite plays a separate uninterrupted campaign.
const Main = preload("res://scenes/arena_trial/main.tscn")
var game
var failures := 0
var checks := 0
var path := "res://build/arena-test-%d.tmp" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("_test")

func _check(ok: bool, name_: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(name_)

func _key(code: Key) -> void:
	var press := InputEventKey.new()
	press.keycode = code
	press.pressed = true
	if game.gear.visible: game.gear._input(press)
	else: game._input(press)

func _tap(x: float, y: float, right := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	e.position = Vector2(x,y)
	e.pressed = true
	if game.gear.visible: game.gear._input(e)
	else: game._input(e)

func _spawn() -> void:
	game = Main.instantiate()
	game.record_path = path
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.muted = true
	game._process(0.01)

func _test() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	await process_frame
	_spawn()
	for i in 4: await process_frame
	_check(await _orders() == true, "player commands")
	game.new_run()
	for i in 2: await process_frame
	_check(await _first() == true, "first scene flow")
	_check(_endings() == true, "endings completed")
	game.queue_free()
	await process_frame
	_spawn()
	_check(game.best == 15 and game.won_before and game.discovered.size()==5, "read records")
	_check(game.cleared == 0 and game.loadout.gold==625 and game.loadout.bag.is_empty(), "no state across sessions")
	game.queue_free()
	for i in 3: await process_frame
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Arena scene: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _orders() -> bool:
	var b = game.battle
	var l = game.loadout
	_key(KEY_Q)
	_tap(1150,330)
	_check(l.melee and l.ranks[0] == 1 and b.hero.name == "铁誓卫士","select fighter, keep skills")
	_key(KEY_H)
	_check(not l.melee and b.hero.max_mp == 351, "return to mage")
	_key(KEY_SPACE)
	_key(KEY_H)
	_check(not l.melee and b.phase == "fight","cannot change hero in combat")
	var p: Vector2 = b.enemies[2].pos - Vector2(0,24)
	_tap(p.x,p.y,true)
	game._process(0.1)
	_check(b.target_id == 3 and b.chasing and b.hero.pos.x > b.START.x,"right click chases")
	_key(KEY_Q)
	_key(KEY_ESCAPE)
	_check(game.screen == "" and game.aim_slot == -1 and b.chasing,"Esc leaves previous order intact")
	_key(KEY_Q)
	_key(KEY_R)
	_check(game.aim_slot == -1,"unlearned skill must not leave a different skill armed")
	_key(KEY_Q)
	_tap(425,515,true)
	_check(game.aim_slot == -1 and b.moving and not b.chasing,"one click cancels and retreats")
	var old_x: float = b.hero.pos.x
	game._process(0.1)
	_check(b.hero.pos.x < old_x and b.hero.mp == b.hero.max_mp and b.hero.cd[0] == 0,"free cancel")
	_key(KEY_Q)
	_tap(p.x,p.y,true)
	_check(b.chasing and game.aim_slot == -1 and not b.moving,"one click cancels and attacks")
	_key(KEY_S)
	_check(not b.chasing and not b.moving, "stop chase")
	_key(KEY_Q)
	_tap(420,360)
	_check(b.hero.cast == "q" and b.hero.dir.x < -0.99 and b.target_id == 3,"aim independently of focus")
	_tap(440,477,true)
	_check(b.hero.cast == "" and b.hero.cd[0] == 0, "interrupt before release")
	b.hero.hp = 0.4 * b.hero.max_hp
	b.hero.mp = 0.2 * b.hero.max_mp
	_key(KEY_3)
	_key(KEY_4)
	_check(l.potions == [1,2] and is_equal_approx(b.hero.hp,0.7*b.hero.max_hp),"potion hotkeys and shared timer")
	_key(KEY_ESCAPE)
	game._process(0.1)
	_check(b.potion_cd == 8.0,"pause freezes cooldown")
	_key(KEY_ESCAPE)
	b.potion_cd = 0.0
	for i in 2: await process_frame
	_tap(1230,625)
	_check(l.potions == [1,1] and is_equal_approx(b.hero.mp,0.5*b.hero.max_mp),"click mana potion")
	return true

func _first() -> bool:
	_check(game.battle.phase=="ready" and game.battle.wave==1,"ready at 1")
	_key(KEY_F1)
	_check(game.screen=="help","open manual")
	_key(KEY_ESCAPE)
	_key(KEY_B)
	for i in 2: await process_frame
	_check(game.gear.visible,"open bag")
	_tap(1093,635)
	for i in 2: await process_frame
	_tap(160,638)
	_key(KEY_B)
	_check(not game.gear.visible and game.loadout.gold==155 and game.loadout.gear.has(26),"buy, equip, return")
	for i in 2: await process_frame
	_tap(529,648)
	_check(game.loadout.ranks[1]==1,"learn W")
	_tap(121,224)
	_check(game.battle.target_id==2,"choose healer in preview")
	_tap(161,493)
	_check(game.battle.phase=="fight" and game.battle.target_id==2,"start focused")
	_key(KEY_ESCAPE)
	game._process(0.1)
	_check(game.screen=="pause" and game.battle.clock==0.0,"freeze battle")
	_key(KEY_G)
	_key(KEY_ESCAPE)
	_check(game.screen=="pause","return from codex")
	_key(KEY_ESCAPE)
	for i in 81: game._process(1.0/60)
	_key(KEY_W)
	_check(game.aim_slot == 1 and game.battle.hero.cast == "","W waits for a click")
	_tap(1155,477)
	_check(game.aim_slot == 1 and game.battle.hero.cast == "" and not game.battle.moving,"out of range retries without walking")
	_tap(710,202)
	_check(game.aim_slot == -1 and game.battle.hero.cast == "w","confirm ground spell")
	for i in 300:
		game._process(0.1)
		if game.battle.phase!="fight": break
	_check(game.cleared==1 and game.battle.wave==2,"first round victory")
	_check(game.reward_line.contains("+200") and game.loadout.gold==355,"paid exactly once")
	_check(game.drops.size()==1 and game.loadout.bag.size()==1,"automatic pickup")
	_check(game.loadout.level==3 and game.loadout.points==2,"two skills")
	var hp: float = game.battle.hero.hp
	_check(hp < game.battle.hero.max_hp,"first wave leaves a wound")
	_key(KEY_B)
	_key(KEY_B)
	_check(is_equal_approx(game.battle.hero.hp,hp),"shop does not heal")
	return true

func _endings() -> bool:
	# Isolate the result, carryover and save boundaries from combat balance.
	for wave in range(2,16):
		while game.loadout.points>0:
			var spent := false
			for i in [3,1,0,2]:
				if game.loadout.upgrade(i):
					spent = true
					break
			if not spent: break
		game._process(0.1)
		var before: float = game.battle.hero.hp
		_key(KEY_SPACE)
		if game.battle.phase!="fight": return false
		_check(is_equal_approx(game.battle.hero.hp,before),"starting another wave preserves health")
		game.battle.hero.hp = 0.2 * game.battle.hero.max_hp
		game.battle.hero.mp = 0.1 * game.battle.hero.max_mp
		if wave in [5,10,15]: _check(game.loadout.level=={5:6,10:11,15:16}[wave],"boss level")
		for u in game.battle.enemies: game.battle._hit(u,10000,true)
		game._process(0.1)
		var health: float = game.battle.hero.hp / game.battle.hero.max_hp
		var mana: float = game.battle.hero.mp / game.battle.hero.max_mp
		_check(absf(health-0.50)<0.001 and absf(mana-0.40)<0.001,"single heal, percentages after levelling")
		_check(game.cleared==wave and game.drops.size()==(2 if wave%5 in [3,0] else 1),"clear and loot %d"%wave)
		for i in 4: game._process(0.1)
	_check(game.screen=="victory" and game.won_before,"win recorded before choice")
	var old_loadout = game.loadout
	var old_gold: int = old_loadout.gold
	_key(KEY_SPACE)
	_check(game.battle.wave==16 and game.loadout==old_loadout and game.loadout.gold==old_gold,"continue endless")
	_check(absf(game.battle.hero.hp / game.battle.hero.max_hp-0.50)<0.001,"no double recovery on endless")
	_key(KEY_SPACE)
	_key(KEY_TAB)
	_check(game.battle.target_id>0,"cycle target")
	_tap(1090,339,true)
	game._process(0.1)
	_check(game.battle.moving,"move order")
	_key(KEY_S)
	_check(not game.battle.moving,"stop")
	game.battle.hero.hp = 0
	game._process(0.1)
	_check(game.screen=="lost" and game.won_before and game.best==15,"endless loss preserves clear")
	for i in 4: game._process(0.1)
	_key(KEY_SPACE)
	_check(game.screen=="" and game.battle.wave==1 and game.loadout.points==1,"restart")
	game._show("victory")
	game._act("summary")
	_check(game.screen=="summary","cash out")
	return true
