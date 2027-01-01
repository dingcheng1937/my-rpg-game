extends "res://scenes/rpg/tests/survival_transfer_test.gd"
## Modal inputs, keyboard repeat and the tactical queue share a real viewport.


func _send(event: InputEvent) -> void:
	root.push_input(event,true)


func _initialize() -> void:
	await process_frame
	_spawn(true)
	game.set_process_input(true)
	for test in [_space,_held_pause,_panels,_focus_out]:
		_check(test.call()==true,test.get_method()+" completed")
	game.queue_free()
	await process_frame
	print("Survival pause: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _space() -> bool:
	_key(KEY_SPACE)
	var b = game.battle
	_check(game.panel=="" and not game.tactical_pause,"space starts without pausing")
	_key(KEY_F1)
	_click(game.hud.NEXT)
	var p: Vector2 = game.field.position
	_key(KEY_L)
	_check(b.fast_travel,"travel enabled before pausing")
	_key(KEY_SPACE)
	_check(game.tactical_pause and not b.fast_travel and game.field.position==p,"space stops travel without recentering")
	var repeat := InputEventKey.new()
	repeat.keycode = KEY_SPACE
	repeat.echo = true
	repeat.pressed = true
	for i in 5: _send(repeat)
	_check(game.tactical_pause,"auto repeat ignored")
	_key(KEY_HOME)
	_check(game.tactical_pause and game._following and game.field.position+b.hero.pos==game.VIEW.get_center(),"Home follows during pause")
	_click(game.VIEW.get_center()+Vector2(52,10),true)
	game._process(1.0)
	_check(game.plans_for(0).size()==1 and b.clock==0 and b.order_log.is_empty(),"queue while time is stopped")
	_key(KEY_SPACE)
	game._process(0.1)
	_check(not game.tactical_pause and game.plans_for(0).is_empty() and b.clock>0 and b.hero.orders==1,"one unpause executes one order")
	_key(KEY_P)
	_key(KEY_SPACE)
	_check(not game.tactical_pause,"P and space toggle the same clock")
	return true


func _held_pause() -> bool:
	var b = _start()
	b.loadout.claim(179,0)
	var drum: Dictionary = b.loadout._worn[0]
	drum.cd = 6.0
	_click(_slot(0),true)
	_key(KEY_SPACE)
	_check(game.held.get("uid")==drum.uid,"space preserves the held item")
	_click(_slot(4))
	game._process(2.0)
	_check(drum.cd==6.0 and b.clock==0 and game.plans_for(0).size()==1 and b.loadout.gear[4]<0,"paused swap is queued")
	_key(KEY_P)
	game._process(0.1)
	_check(is_same(b.loadout._worn[4],drum) and drum.cd<6 and drum.charges==6,"resume moves original without casting")
	_key(KEY_F3)
	_key(KEY_Q)
	_key(KEY_SPACE)
	_check(game.aim_slot==0 and game.tactical_pause,"aim preserved")
	_key(KEY_ESCAPE)
	_key(KEY_SPACE)
	return not game.tactical_pause


func _panels() -> bool:
	var b = _start()
	for key in [KEY_B,KEY_K,KEY_ESCAPE]:
		_key(KEY_SPACE)
		_key(key)
		_key(KEY_SPACE)
		_check(game.tactical_pause and (game.gear.visible or not game.panel.is_empty()),"no toggle through panel "+str(key))
		_key(KEY_ESCAPE)
		_key(KEY_SPACE)
		_check(not game.tactical_pause and not game.gear.visible and game.panel.is_empty(),"return to battlefield "+str(key))
	_key(KEY_G)
	var f = game.gear.forge
	f.search.grab_focus()
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.unicode = 32
	space.pressed = true
	_send(space)
	_check(f.search.text==" " and not game.tactical_pause,"native search consumes space")
	_key(KEY_ESCAPE)
	_key(KEY_G)
	_chest(b.hero.pos,[42,18,107])
	_key(KEY_F)
	_key(KEY_SPACE)
	_check(game.gear.visible and not game.tactical_pause and b.loot.claimed==0,"no toggle or accidental claim")
	_key(KEY_ESCAPE)
	return not game.gear.visible and b.clock==0


func _focus_out() -> bool:
	var b = _start()
	game._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	game._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	game._process(1)
	_check(game.tactical_pause and b.clock==0,"focus in never restarts the clock")
	_key(KEY_SPACE)
	game._process(0.1)
	return b.clock>0 and not game.tactical_pause
