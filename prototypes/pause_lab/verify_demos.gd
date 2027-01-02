extends SceneTree
## Headless verification for both isolated prototype demo scenes:
## 1) prototypes/scale_lab/scale_lab.tscn (DOTA 1 scale, speed, windup)
## 2) prototypes/pause_lab/pause_lab.tscn (tactical pause sandbox)

var checks := 0
var failures := 0


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + msg)


func _initialize() -> void:
	await process_frame
	await _test_scale_lab()
	await _test_pause_lab()
	print("Demo verification: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _test_scale_lab() -> void:
	var scene: PackedScene = load("res://prototypes/scale_lab/scale_lab.tscn")
	_check(scene != null, "scale_lab.tscn loads")
	var lab = scene.instantiate()
	root.add_child(lab)
	await process_frame
	_check(lab.heroes.size() == 3 and lab.dummies.size() == 5 and lab.props.size() >= 6, "scale lab populated with moving & chasing enemy targets")
	_check(is_equal_approx(lab._scale(), 0.50) and is_equal_approx(lab._hero_px(), 48.0), "default preset is pure DOTA 1 (0.50 px/u, 48px hero)")
	_check(is_equal_approx(lab._melee_preset().range_u, 90.0), "default melee reach is 90u (45px contact)")
	# Switch melee presets (90 / 100 / 128 / 150)
	for m_i in 4:
		lab._handle_button(["melee"])
	_check(is_equal_approx(lab._melee_preset().range_u, 90.0), "melee presets cycle cleanly")
	# Test hero-enemy collision separation in Mode 1 (48u DOTA2 compact hull)
	lab.collision_mode = 1
	lab.heroes[0].pos = lab.dummies[0].pos + Vector2(-10, 0)
	lab.heroes[0].goal = lab.heroes[0].pos
	lab._process(1.0 / 60.0)
	_check(lab.heroes[0].pos.distance_to(lab.dummies[0].pos) >= 35.0, "mode 1 enforces hero-enemy collision hull")
	lab.collision_mode = 0
	# Test DOTA 2 motion buffer preserves windup when target steps beyond base 90u
	lab.heroes[0].pos = lab.dummies[0].pos + Vector2(-85, 0)
	lab.heroes[0].target = lab.dummies[0].id
	lab.heroes[0].timer = 0.0
	lab.heroes[0].windup = -1.0
	lab._process(0.1)
	_check(lab.heroes[0].windup > 0.0, "melee windup starts inside 90u")
	lab.heroes[0].pos = lab.dummies[0].pos + Vector2(-130, 0) # beyond 90u, inside 90+150u buffer
	lab._process(0.05)
	_check(lab.heroes[0].windup > 0.0, "DOTA 2 motion buffer prevents windup cancel on small target retreat")
	lab.heroes[0].target = -1
	lab.heroes[0].windup = -1.0
	# Switch through all 4 presets
	for idx in 4:
		lab._handle_button(["preset", idx])
		lab._process(0.05)
	_check(is_equal_approx(lab._scale(), 0.292) and is_equal_approx(lab._hero_px(), 76.0), "preset 4 matches original 0.292 / 76px")
	lab._handle_button(["preset", 0])
	# Test 1000u runway stopwatch at 290 u/s (~3.45s)
	lab._start_runway_test()
	for i in 240:
		lab._process(1.0 / 60.0)
	_check(lab.last_run_t > 3.2 and lab.last_run_t < 3.7, "1000u runway stopwatch matches 1000/290s (got %.2fs)" % lab.last_run_t)
	# Test windup -> strike animation against melee dummy
	lab.heroes[0].pos = lab.dummies[0].pos + Vector2(-80, 0)
	lab.heroes[0].target = lab.dummies[0].id
	var saw_windup := false
	var saw_swing := false
	for i in 60:
		lab._process(1.0 / 60.0)
		if lab.heroes[0].windup >= 0.0:
			saw_windup = true
		if lab.heroes[0].swing > 0.0:
			saw_swing = true
	_check(saw_windup and saw_swing, "hero transitions cleanly through windup and strike")
	# Test Q/W/E skill demos
	lab._trigger_demo_skill("call")
	lab._trigger_demo_skill("shrapnel")
	lab._trigger_demo_skill("blink")
	_check(lab.vfx.size() >= 3, "scale lab skill demos spawn vfx")
	lab.queue_free()
	await process_frame


func _test_pause_lab() -> void:
	var scene: PackedScene = load("res://prototypes/pause_lab/pause_lab.tscn")
	_check(scene != null, "pause_lab.tscn loads")
	var game = scene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	var b = game.battle
	var ord = b.command_queue
	_check(game.panel == "" and b.party.size() == 3, "pause lab enters live sandbox with 3 heroes")
	_check(b.chests.size() == 2 and b.loot.ground.size() == 4 and b.enemies.size() >= 9, "interactive objects populated")
	for h in b.party:
		_check(h.build.level == 16, "%s is lv16" % h.name)
		_check(not (-1 in h.build.slots), "%s has all 6 skill slots filled" % h.name)
		_check(not (-1 in h.build.gear), "%s has all 6 gear slots filled" % h.name)

	# Pause and test Mode 2A potion preview does NOT overwrite queued move/skill
	game._action(["tactical_pause"])
	_check(game.tactical_pause, "entered tactical pause")
	var axe: Dictionary = b.party[0]
	game._choose([0])
	var dest: Vector2 = axe.pos + Vector2(60, 0)
	game._issue("move", dest, -1, false)
	_check(game.plans_for(0).size() == 1, "move queued while paused")
	var hp_before: float = axe.hp
	game._action(["potion"])
	_check(ord.queued_potion(0) == "potion" and is_equal_approx(axe.hp, hp_before), "2A queues preview potion without changing hp yet")
	_check(game.plans_for(0).size() == 1, "2A potion NEVER overwrites main queued move")
	# Unpause -> potion executes on first tick AND move proceeds
	game._action(["tactical_pause"])
	game._process(0.05)
	_check(axe.hp > hp_before and ord.queued_potion(0) == "", "2A potion heals on first unpaused tick")

	# Test Mode 2B instant potion during pause
	game._action(["lab_potion_mode"])
	_check(ord.instant_potion_on_pause, "switched to 2B instant potion")
	b.actors[0].potion_cd = 0.0
	game.repause_cd_left = 0.0
	axe.hp = axe.max_hp * 0.4
	var hp_2b: float = axe.hp
	game._action(["tactical_pause"])
	game._issue("move", axe.pos + Vector2(40, 0), -1, false)
	game._action(["potion"])
	_check(axe.hp > hp_2b and b.actors[0].potion_cd > 0.0, "2B heals immediately while paused and starts CD")
	_check(game.plans_for(0).size() == 1, "2B potion preserves main queued order")

	# Test cumulative mana pre-check on Shift-queue
	axe.mp = 150.0 # Call costs ~110, Polarity costs ~200 -> second Shift-queued skill must be rejected
	game._personal("skill_0", axe.pos, -1, false) # Call
	var count_after_call: int = game.plans_for(0).size()
	game._personal("skill_2", axe.pos, -1, true)  # Shift + Polarity (too much mana)
	_check(game.plans_for(0).size() == count_after_call, "cumulative mana pre-check rejects over-budget Shift skill")

	# Test pre-queueing order for STUNNED hero while paused
	b.debug_stun_axe()
	_check(axe.stun > 1.0, "axe stunned for test")
	var blink_dest: Vector2 = axe.pos + Vector2(80, 0)
	game._personal("skill_1", blink_dest, -1, false) # Blink queued while stunned!
	_check(game.plans_for(0).size() == 1, "stunned hero accepted pre-queued blink during pause")

	# Test 3A re-pause cooldown in combat
	b.in_combat = true
	game._action(["tactical_pause"]) # unpause during combat -> starts 1.0s CD
	_check(not game.tactical_pause and game.repause_cd_left > 0.9, "3A starts 1.0s combat re-pause cooldown")
	game._action(["tactical_pause"]) # try immediate re-pause -> blocked
	_check(not game.tactical_pause, "3A blocks immediate re-pause during 1.0s cooldown")
	# Advance 1.05s -> 3A cooldown expires and allows pausing again
	for step_i in 21:
		game._process(0.05)
	_check(game.repause_cd_left <= 0.001, "3A cooldown expires after 1.0s combat time")
	game._action(["tactical_pause"])
	_check(game.tactical_pause, "3A allows re-pause once cooldown finishes")
	game._action(["tactical_pause"])
	# Switch to 3B -> immediate re-pause works even with combat active
	game._action(["lab_repause_mode"])
	game._action(["tactical_pause"])
	_check(game.tactical_pause, "3B allows immediate re-pause")
	game._action(["tactical_pause"])

	# Test Counter Helix VFX trigger
	var bursts_before: int = game.field.vfx.bursts.size()
	b.trigger_demo_helix()
	_check(game.field.vfx.bursts.size() > bursts_before, "Counter Helix emits bespoke helix VFX burst")

	game.queue_free()
	await process_frame
