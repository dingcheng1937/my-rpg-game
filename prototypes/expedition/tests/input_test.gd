extends "res://prototypes/combat/tests/input_test.gd"
## Drive every decision and battle through the viewport. The only fixture is
## the seed on the two route comparisons; no injected results or stat changes.

const Expedition = preload("res://prototypes/expedition/expedition.tscn")
const Run = preload("res://prototypes/expedition/run.gd")
const Phase = Run.Phase
const Stage = Run.Stage
var run: Run
var b: Run.Field


func _ticks(n: int) -> void:
	super._ticks(n)
	game.menus._process(n * DT)


func _run() -> void:
	game = Expedition.instantiate()
	root.add_child(game)
	run = game.run
	b = run.field
	game.set_physics_process(false)
	game.units_view.set_process(false)
	game.hud.set_process(false)
	game.menus.set_process(false)
	await process_frame
	_check(run.phase == Phase.TITLE and not game.world.visible, "title")
	await _capture("title")
	_click(Vector2(239, 453))
	_ticks(20)
	_check(b.party == 3 and game.selected == [0,1,2] and not b.started, "click to begin")
	_key(KEY_F1)
	_key(KEY_F3)
	_key(KEY_F4)
	_key(KEY_R)
	_check(b.stage == Stage.OUTPOST and b.units.size() == 5 and not b.started, "no training shortcuts")
	await _capture("outpost")
	_key(KEY_Q)
	_key(KEY_ESCAPE)
	_check(game.pointing == -1 and not game.paused, "cancel spell before pausing")
	_click(_unit(3), MOUSE_BUTTON_RIGHT)
	_click(Vector2(872, 50))
	_ticks(60)
	_check(game.slow and is_equal_approx(b.elapsed, 0.5), "half speed uses 30 whole ticks")
	_key(KEY_V)
	_key(KEY_P)
	_key(KEY_1)
	_click(_unit(3), MOUSE_BUTTON_RIGHT)
	_ticks(90)
	_check(game.paused and is_equal_approx(b.elapsed, 0.5) and game.selected == [0,1,2], "pause blocks commands")
	_key(KEY_ESCAPE)
	_ticks(3)
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_check(game.paused and is_equal_approx(b.elapsed, 0.55), "focus loss pauses combat")
	_click(game.menus.choice(1).get_center())
	_check(game.confirming and game.paused and b.started, "abandon needs confirmation")
	_ticks(18)
	_click(game.menus.choice(1).get_center())
	_ticks(18)
	_check(not b.started and not game.paused and not game.confirming, "fresh start after abandon")
	_click(_unit(3), MOUSE_BUTTON_RIGHT)
	_key(KEY_S)
	_ticks(1800)
	_check(run.phase == Phase.DEFEAT and run.health == [0,0,0], "wipe by standing still")
	await _capture("loss")
	_key(KEY_R)
	_ticks(20)
	_check(run.phase == Phase.FIGHT and run.health == Run.Field.MAX_HP and not b.started, "retry after defeat")
	await _path(false)
	await _path(true)
	game.queue_free()
	await process_frame
	if DisplayServer.get_name() != "headless": await create_timer(0.25).timeout
	print("Expedition input: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _path(elite: bool) -> void:
	game._start(102)
	_ticks(20)
	await _fight(Stage.OUTPOST)
	if run.phase != Phase.REWARD: return
	_hover(game.menus.choice(0).get_center())
	await _capture("rewards")
	var kept := run.health.duplicate()
	_key(KEY_F2)
	_key(KEY_R)
	_click(_unit(3), MOUSE_BUTTON_RIGHT)
	_check(run.phase == Phase.REWARD and run.offers.size() == 3, "no reroll on loot screen")
	_click(game.menus.choice(0).get_center())
	_ticks(20)
	_check(run.boons.size() == 1 and not b.started and game.selected.size() == 3, "one click, one reward")
	for i in 3: _check(b.units[i].hp == kept[i], "per-member hp shown in next encounter")
	await _fight(Stage.CROSSING)
	if run.phase != Phase.REWARD: return
	_key(KEY_1)
	_key(KEY_2)
	_check(run.phase == Phase.FORK and run.boons.size() == 2, "no spillover into fork")
	_ticks(20)
	kept = run.health.duplicate()
	_key(KEY_RIGHT)
	await _capture("fork")
	if elite:
		_key(KEY_ENTER)
		_ticks(20)
		_check(run.route == Run.Route.ELITE and run.health == kept, "elite via keyboard")
		await _fight(Stage.ELITE)
		if run.phase != Phase.REWARD: return
		_key(KEY_1)
	else:
		_click(game.menus.choice(0).get_center())
		_check(run.route == Run.Route.FIRE and run.health == Run.Field.MAX_HP, "camp via click")
	_ticks(18)
	_check(run.boons.size() == (3 if elite else 2), "route reward count")
	_check(b.flank_remaining() == 3 and b.ready(0) and not b.started, "no countdown during route choice")
	_key(KEY_P)
	_ticks(20)
	await _capture("pause")
	_key(KEY_P)
	await _fight(Stage.PASS)
	_check(run.phase == Phase.VICTORY and run.logbook.size() == (4 if elite else 3), "win and report")
	print("Expedition path ", run.route, " perks ", run.boons, " final ", run.health)
	await _capture("elite-win" if elite else "camp-win")
	if elite: _click(game.menus.choice(0).get_center())
	else: _key(KEY_ENTER)
	_ticks(18)
	_check(run.phase == Phase.FIGHT and b.stage == Stage.OUTPOST and b.squad_status().hp == 470
			and run.boons.is_empty() and run.logbook.is_empty() and run.route == Run.Route.NONE,
			"play again without old damage, log or bonuses")


func _fight(stage: Run.Field.Stage) -> void:
	_check(run.phase == Phase.FIGHT and b.stage == stage and not b.started, "fresh fight " + str(stage))
	_click(_unit(3), MOUSE_BUTTON_RIGHT)
	for i in 1800:
		if run.phase != Phase.FIGHT: break
		if i == 10:
			_key(KEY_E)
			var aim: Vector2 = b.units[3].pos if stage == Stage.PASS else b.Course.PASS + Vector2(135, 0)
			_click(game.world.to_global(aim))
		if i == 50:
			_swords(3)
			_hover(Vector2(639, 460))
			await _capture("battle-%d" % stage)
		if i == 194 and stage == Stage.PASS:
			_check(b.units.size() == 6, "both flankers deployed")
			_key(KEY_A, true)
			_key(KEY_Q)
			_click(_unit(5))
			await _capture("flank")
		if i == 220 and stage == Stage.PASS: _swords(5)
		if i % 80 == 0 and i > 110:
			for j in range(3, b.units.size()):
				if b.units[j].hp <= 0: continue
				if b.well_left > 0: _swords(j)
				else:
					_key(KEY_A, true)
					_click(_unit(j), MOUSE_BUTTON_RIGHT)
				break
		_ticks(1)
	_ticks(20)
	_check(run.phase == (Phase.VICTORY if stage == Stage.PASS else Phase.REWARD), "win stage " + str(stage))


func _swords(target: int) -> void:
	for key in [KEY_2, KEY_3]:
		_key(key)
		_click(_unit(target), MOUSE_BUTTON_RIGHT)
