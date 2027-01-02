extends "res://scenes/rpg/tests/survival_transfer_test.gd"
## Modal inputs, keyboard repeat and the tactical queue share a real viewport.


func _send(event: InputEvent) -> void:
	root.push_input(event,true)


func _initialize() -> void:
	await process_frame
	_spawn(true)
	game.set_process_input(true)
	for test in [_space,_held_pause,_panels,_focus_out,_pause_potions_and_rules,_focus_during_cooldown]:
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


func _pause_potions_and_rules() -> bool:
	var b = _start()
	var h: Dictionary = b.party[0]
	h.hp = h.max_hp * 0.5
	_key(KEY_SPACE)
	_check(game.tactical_pause, "paused for potion & stun rules test")
	var dest: Vector2 = h.pos + Vector2(60, 0)
	game._issue("move", dest, -1, false)
	_check(game.plans_for(0).size() == 1, "move queued while paused")
	var hp_before: float = h.hp
	_key(KEY_D)
	_check(b.command_queue.queued_potion(0) == "potion" and is_equal_approx(h.hp, hp_before), "2A potion queued as preview without mutating hp")
	_check(game.plans_for(0).size() == 1, "potion does not overwrite queued move")
	# Stunned hero can pre-queue order during pause
	h.stun = 0.25
	game._issue("move", h.pos + Vector2(40, 0), -1, false)
	_check(game.plans_for(0).size() == 1, "stunned hero accepts pre-queued order during pause")
	# Unpause -> potion waits for stun to expire, then heals cleanly
	b.in_combat = true
	_key(KEY_SPACE)
	_check(not game.tactical_pause and game.repause_cd_left > 0.9, "3A starts 1.0s combat re-pause cooldown")
	_key(KEY_SPACE)
	_check(not game.tactical_pause, "3A blocks immediate re-pause in combat")
	for i in 22: game._process(0.05)
	_check(h.hp > hp_before and game.repause_cd_left <= 0.001, "potion healed after unstun and 3A cooldown expired")
	_key(KEY_SPACE)
	_check(game.tactical_pause, "re-pause allowed once 1.0s combat cooldown expires")
	_key(KEY_SPACE)
	return not game.tactical_pause


func _focus_during_cooldown() -> bool:
	var b = _start()
	b.in_combat = true
	_key(KEY_SPACE)
	_check(game.tactical_pause and game.repause_cd_left <= 0.0,"manual pause itself does not start combat cooldown")
	_key(KEY_SPACE)
	_check(not game.tactical_pause and game.repause_cd_left > 0.9,"manual resume in combat starts 1.0s cooldown")
	_key(KEY_SPACE)
	_check(not game.tactical_pause and game.repause_cd_left > 0.0,"manual re-pause still obeys cooldown")
	var before: float = b.clock
	game._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_check(game.tactical_pause and game.repause_cd_left > 0.0,"focus loss freezes clock even during manual cooldown")
	game._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	for i in 66: game._process(1.0/60.0)
	_check(game.tactical_pause and b.clock == before,"clock stays frozen after focus returns")
	_key(KEY_SPACE)
	_check(not game.tactical_pause,"manual resume still works after focus pause")
	return true
