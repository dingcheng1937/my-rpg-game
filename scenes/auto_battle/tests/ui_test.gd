extends SceneTree
## Drive the real scene. Optional -- --capture=<existing-directory> saves reproducible checkpoints.
const Scene = preload("res://scenes/auto_battle/main.tscn")
var game
var capture := ""
var checks := 0
var failures := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture = arg.trim_prefix("--capture=")
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)


func _button(p: Vector2, down: bool, right := false) -> void:
	var e := InputEventMouseButton.new()
	e.pressed = down
	e.position = p
	e.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	root.push_input(e,true)


func _click(p: Vector2, right := false) -> void:
	_button(p,true,right)
	_button(p,false,right)


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	root.push_input(e,true)


func _frame(label: String, at := Vector2.ZERO) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	root.push_input(e,true)
	game.board.queue_redraw()
	game.hud.queue_redraw()
	await process_frame
	if capture.is_empty(): return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.get_width() != 1280: img.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	_check(img.save_png(capture.path_join(label+".png")) == OK, "capture "+label)


func _wheel(down: bool, at := Vector2(640,300)) -> void:
	var e := InputEventMouseButton.new()
	e.pressed = true
	e.position = at
	e.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
	root.push_input(e,true)
	e.pressed = false
	root.push_input(e,true)


func _slot(col: int, row: int) -> Vector2:
	return game.board.foot(col,row) - Vector2(0,20)


func _run() -> void:
	if not capture.is_empty():
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
		await process_frame
	game = Scene.instantiate()
	root.add_child(game)
	game.set_process(false)
	if not capture.is_empty():
		# Keep the fire and motes at the same instant on every capture run.
		for child in game.get_children():
			if child.get_script() == game.Grove: child.set_process(false)
	game.muted = true
	await process_frame
	await _formation()
	await _small()
	await _combat()
	await _orders()
	await _rescue()
	await _capacity()
	game.queue_free()
	await create_timer(0.5).timeout
	print("Realtime UI: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _formation() -> void:
	_check(game.phase == "edit" and game.formation == game.LEGION, "default 10v10")
	_check(game.SPEEDS[game.speed] == 0.5, "default half speed")
	_check(game.count(0)==10 and game.count(1)==10 and game.rows==5, "capacity")
	_check(game.visible_rows == [0,1,2,4], "three scrolling and one frozen")
	await _frame("rt-formation")
	await _frame("rt-unit-info",_slot(0,0))
	var frozen := _slot(3,4)
	_wheel(true)
	_check(game.visible_rows == [1,2,3,4] and _slot(3,4) == frozen, "wheel freezes row five")
	_check(game.board.slot_at(_slot(2,3)) == Vector2i(2,3), "row four mapping")
	await _frame("rt-scrolled")
	_wheel(true)
	_check(game.scroll == 1, "lower scroll bound")
	_click(game.board.UP.get_center())
	_check(game.scroll == 0, "scroll button up")
	_click(game.board.DOWN.get_center())
	_check(game.scroll == 1, "scroll button down")
	_key(KEY_PAGEUP)
	_check(game.scroll == 0, "keyboard up")
	_key(KEY_PAGEDOWN)
	_check(game.scroll == 1, "keyboard down")
	_click(game.hud.TOP.help.get_center())
	_wheel(false)
	_check(game.help_open and game.scroll == 1, "rules intercept scrolling")
	await _frame("rt-rules")
	_key(KEY_ESCAPE)
	_click(_slot(0,3))
	_click(frozen)
	_check(game.formation[0][3] == "sniper" and game.formation[3][4] == "mage", "click swap to pinned row")
	_button(frozen,true)
	_button(_slot(0,3),false)
	_check(game.formation == game.LEGION, "drag pinned row back")
	_wheel(false)
	_button(_slot(3,0),true)
	_wheel(true)
	_button(_slot(3,3),false)
	_check(game.formation[3][0] == "ranger" and game.formation[3][3] == "mage", "drag across wheel scroll")
	_key(KEY_R)
	var point := _slot(3,0)
	_button(point,true)
	_wheel(true,point)
	_button(point,false)
	_check(game.formation[3][0]=="healer" and game.formation[3][1]=="mage","same screen click during scroll")
	_key(KEY_R)
	_check(game.formation == game.LEGION and game.scroll == 0, "reset full preset")
	_click(_slot(2,1),true)
	_check(game.formation[2].size()==4 and game.visible_rows == [0,1,2,4], "one shorter column leaves pin")
	_check(game.formation[2][1]=="guard" and game.board.slot_at(_slot(2,4))==Vector2i(2,4), "only own column shifts")
	await _frame("rt-gap")
	_click(game.hud.card_rect(3).get_center())
	_click(_slot(2,4))
	_check(game.formation[2].size()==5 and game.count(1)==10, "refill pin from roster")
	_check(game.board.slot_at(Vector2(816,531)) == game.NONE, "full column has no sixth slot")
	_click(game.hud.card_rect(0).get_center())
	game._place(Vector2i(2,5))
	_check(game.count(1)==10 and game.toast_time > 0, "guard against invalid eleventh unit")
	_key(KEY_ESCAPE)
	_wheel(true)
	for col in 4: _click(_slot(col,4),true)
	_check(game.rows==4 and game.visible_rows==[0,1,2,3] and game.scroll==0, "pin follows new last row")
	_check(game.board.slot_at(_slot(2,3)) == Vector2i(2,3), "compacted pin remains clickable")
	await _frame("rt-four")
	_click(game.hud.EDIT.reset.get_center())
	_check(game.formation == game.LEGION, "reset button")


func _small() -> void:
	_click(game.hud.EDIT.small.get_center())
	_check(game.formation==game.SMALL and game.visible_rows==[0,1],"small preset")
	await _frame("rt-small")
	_click(_slot(1,1))
	_check(game.destination==Vector2i(1,1),"choose an empty position first")
	_click(game.hud.card_rect(0).get_center())
	_check(game.formation[1].size()==2,"apply selected spot")
	_click(_slot(1,1),true)
	_click(game.hud.card_rect(0).get_center())
	_click(_slot(1,1))
	_check(game.count(0)==4 and game.formation[1][1]=="vanguard","place duplicate")
	_check(game.battle.units[2].name != game.battle.units[3].name,"distinct duplicate names")
	_button(_slot(1,1),true)
	_button(Vector2(225,531),false)
	_check(game.rows==3 and game.formation[0].size()==3, "move into additional row")
	for n in [4,5]:
		_click(game.hud.card_rect(0).get_center())
		_click(Vector2(225,531))
		_check(game.rows == n and game.formation[0].size()==n, "grow column to %d" % n)
	_key(KEY_R)
	_check(game.formation==game.SMALL,"reset retains selected preset")
	for c in [1,0,0]: _click(_slot(c,0),true)
	_key(KEY_SPACE)
	_check(game.count(0)==0 and game.phase=="edit","empty team cannot fight")
	for c in [2,3,3]: _click(_slot(c,0),true)
	_check(game.rows == 0 and game.visible_rows.is_empty(), "empty board")
	_click(game.hud.card_rect(0).get_center())
	_click(_slot(1,0))
	_check(game.count(0)==1 and game.rows==1, "repopulate empty board")
	_key(KEY_R)
	_click(game.hud.EDIT.skills.get_center())
	_click(game.hud.EDIT.go.get_center())
	_check(game.phase=="fight" and game.history.is_empty(), "no instant attack")
	_key(KEY_RIGHT)
	_check(game.paused and game.history.size()==1 and game.history[0].skill=="普攻","basic-only step")
	_key(KEY_ESCAPE)
	_check(game.phase=="edit" and not game.skills,"return preserves settings")
	_click(game.hud.EDIT.skills.get_center())
	_click(game.hud.EDIT.legion.get_center())
	_check(game.formation == game.LEGION and game.skills, "return to legion")


func _combat() -> void:
	_key(KEY_SPACE)
	_check(game.battle.actions == 0 and game.history.is_empty(), "fresh realtime start")
	game.advance(0.8)
	_key(KEY_SPACE)
	var now: int = game.battle.now_us
	game._process(2.0)
	_check(game.paused and game.battle.now_us == now and game.history.is_empty(), "pause freezes timeline")
	_wheel(true)
	_check(game.scroll == 1 and game.battle.now_us == now, "pause still allows scrolling")
	_key(KEY_RIGHT)
	_check(game.history.size()==3 and game.battle.now_us==1145161, "step advances entire first volley")
	_check(game.history[0].targets == [10,15] and game.history[0].row == 0, "offscreen pierce hits real row")
	_check(game.battle.units[0].mp == game.battle.units[0].max_mp-50, "exact cost")
	var cd: int = game.battle.units[0].ready_us - game.battle.now_us
	game._process(3.0)
	_check(game.battle.units[0].ready_us-game.battle.now_us == cd, "paused cooldown")
	await _frame("rt-inspect",_slot(3,3))
	_check(game.board.inspected_unit().get("id")==18,"inspect row four after scrolling")
	_key(KEY_UP)
	await _frame("rt-inspect-first",_slot(0,0))
	_check(game.board.inspected_unit().get("id")==0,"inspect unscrolled ranger")
	_click(game.hud.FIGHT.pause.get_center())
	game.advance(0.07)
	await _frame("rt-pierce")
	_click(game.hud.FIGHT.step.get_center())
	_check(game.paused and game.battle.now_us==1450000,"step button advances next batch only")
	_key(KEY_SPACE)
	game.advance(0.105)
	await _frame("rt-combat")
	_click(game.hud.TOP.help.get_center())
	now = game.battle.now_us
	game._process(2.0)
	_check(game.battle.now_us == now and game.help_open, "help freezes simulation")
	_click(game.hud.CLOSE.get_center())
	_wheel(true)
	_check(game.scroll == 1 and not game.paused, "scroll live")
	game.advance(0.57)
	_wheel(false,Vector2(324,630))
	_check(game.log_scroll == 1 and game.scroll == 1, "scroll log independently")
	var end: int = game.history.size()-game.log_scroll
	game.advance(0.3)
	_check(game.history.size()-game.log_scroll == end, "reading an older log keeps anchor")
	_click(game.hud.LATEST.get_center())
	_check(game.log_scroll==0 and game.scroll==1,"latest button")
	now = game.battle.now_us
	game._process(0.25)
	_check(game.battle.now_us == now+125000, "half speed advances half a combat second per second")
	_click(game.hud.TOP.speed.get_center())
	_check(game.SPEEDS[game.speed] == 1, "click 1x")
	_key(KEY_TAB)
	_check(game.SPEEDS[game.speed] == 2, "tab 2x")
	now = game.battle.now_us
	game._process(0.125)
	_check(game.battle.now_us == now+250000, "twice the combat time")
	_key(KEY_TAB)
	_check(game.SPEEDS[game.speed] == 4, "tab 4x")
	_key(KEY_TAB)
	_check(game.SPEEDS[game.speed] == 0.5, "cycle 0.5x")
	var sizes := [game.rows]
	for frame in 3600:
		if game.phase == "result": break
		game._process(1.0/60)
		if game.rows != sizes.back():
			sizes.append(game.rows)
			_check(game.visible_rows.back()==game.battle.row_count()-1 and game.scroll==0, "pin after casualties")
			if game.rows==4: await _frame("rt-pinned")
			if game.rows==2: await _frame("rt-duel")
	_check(sizes == [5,4,3,2,1], "pin follows every surviving row count")
	_check(game.phase=="result" and game.battle.winner==0 and game.remaining_hp()==[9,0], "full default battle")
	_check(game.history.size()==game.battle.actions, "one log per action")
	var original: Array = game.history.duplicate()
	print("Legion result: %s, %d events, row counts %s" % [game.last_result,original.size(),sizes])
	await _frame("rt-result")
	_click(game.hud.RESULT.go.get_center())
	_check(game.phase=="fight" and game.history.is_empty() and game.battle.now_us==0, "rematch resets timeline")
	for i in 3: _key(KEY_TAB)
	for frame in 900:
		if game.phase == "result": break
		if frame%9==0: _wheel(frame%18==0)
		game._process(1.0/30)
	_check(game.phase=="result" and game.history==original, "4x 30fps with scrolling matches 0.5x 60fps")
	_check(not game.previous_result.is_empty() and game.previous_result==game.last_result,"rematch comparison")
	_click(game.hud.RESULT.back.get_center())
	_check(game.phase=="edit" and game.formation==game.LEGION,"back to formation")
	var restored := true
	for u in game.battle.units:
		restored = restored and u.hp==u.max_hp and u.ready_us==0
	_check(restored,"no persistent damage or cooldown")
	_button(_slot(3,0),true)
	_button(_slot(3,2),false)
	_key(KEY_SPACE)
	game.advance(500.0)
	_check(game.phase == "result" and game.battle.winner==1 and game.remaining_hp()==[0,33],"enemy rear swap flips victory")
	print("Swap result: %s, %d events" % [game.last_result,game.history.size()])
	await _frame("rt-comparison")
	_key(KEY_ESCAPE)


func _orders() -> void:
	_key(KEY_TAB)
	_key(KEY_R)
	_key(KEY_SPACE)
	_check(game.SPEEDS[game.speed]==0.5 and game.battle.can_grab(0), "start fresh with player skill")
	var src := _slot(0,0)
	var dst := _slot(1,0)
	var enemy := _slot(3,0)
	_button(enemy,true)
	_check(game.drag_id == -1 and not game.paused, "cannot start from enemy")
	_button(src,false)
	_button(src,true)
	_check(game.paused and game.drag_id==0,"grabbing a friendly freezes combat")
	_key(KEY_TAB)
	_key(KEY_RIGHT)
	_key(KEY_SPACE)
	game._process(8)
	_check(game.paused and game.battle.now_us==0 and game.speed==0,"drag blocks step, play and speed")
	_key(KEY_ESCAPE)
	_button(dst,false)
	_check(game.phase=="fight" and not game.paused and game.drag_id<0 and game.battle.swaps==0,"escape only cancels grab")
	for point in [src,enemy,Vector2(640,340),game.hud.FIGHT.back.get_center()]:
		_button(src,true)
		_button(point,false)
		_check(not game.paused and game.phase=="fight" and game.battle.swaps==0, "invalid drop rejected")
	_button(src,true)
	_click(dst,true)
	_button(dst,false)
	_check(game.drag_id<0 and not game.paused and game.battle.can_grab(0),"right click cancels")
	_button(src,true)
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_button(dst,false)
	_check(game.drag_id<0 and not game.paused and game.battle.swaps==0,"loss of focus cancels")
	game._process(2.4)
	await _frame("tx-live",src)
	_check(not game.paused and game.board.inspected_unit().get("id")==0, "live inspect")
	var at: int = game.battle.now_us
	_button(src,true)
	_wheel(true)
	await _frame("tx-scroll-drag",_slot(1,3))
	_check(game.scroll == 1 and game.drag_id==0 and game.drop_id==8, "original ID survives scrolling out")
	_button(_slot(1,3),false)
	_check(not game.paused and game.battle.now_us==at and game.battle.swaps==1,"restore running after commit")
	_check(game.battle.units[0].row==3 and game.battle.units[0].col==1 and game.battle.units[8].row==0,"cross-scroll placement")
	_check(game.history[0].col==0 and game.history[0].row==0,"projectile remembers launch slot")
	_key(KEY_UP)
	await _frame("tx-cast-history")
	_check(not game.board._strikes.has(0),"no replay of old attack at new position")
	_button(src,true)
	_check(not game.paused and game.drag_id==-1 and game.toast_time>0,"cooldown cannot freeze time")
	_button(dst,false)
	_click(game.hud.TOP.help.get_center())
	game._process(8.0)
	_check(game.battle.swap_remaining()==6,"help freezes player cooldown")
	_key(KEY_ESCAPE)
	game._process(11.999998)
	_check(game.battle.units[4].hp > 0 and not game.battle.can_grab(4) and game.battle.swap_ready_us==game.battle.now_us+1,"half-speed cooldown before boundary")
	game._process(0.000002)
	_check(game.battle.can_grab(4) and game.battle.swap_remaining()==0,"re-enabled at 12 real seconds")
	_check(game.battle.units[0].hp==0 and not game.battle.can_grab(0),"dead fighter remains unavailable after cooldown")
	_key(KEY_ESCAPE)
	_check(game.formation == game.LEGION and game.battle.swaps==0,"back to original formation")
	_click(game.hud.EDIT.small.get_center())
	_click(game.hud.EDIT.skills.get_center())
	_key(KEY_SPACE)
	_button(_slot(0,0),true)
	_button(_slot(1,0),false)
	_check(game.battle.swaps==1 and not game.skills,"player orders independent of automatic skills")
	await _frame("tx-blocked",_slot(0,0))
	_check(game.battle.next_action(game.board.inspected_unit()).skill=="等待","exposes melee block")
	_key(KEY_ESCAPE)
	_click(game.hud.EDIT.skills.get_center())
	_click(game.hud.EDIT.legion.get_center())


func _rescue() -> void:
	_key(KEY_SPACE)
	var frames := 0
	while game.phase=="fight" and frames < 3600:
		frames += 1
		game._process(1.0/60)
	_check(frames==3024 and game.battle.now_us==25193542 and game.battle.actions==180, "default 50.4s match at 60 fps")
	print("Default at 0.5x: %d frames at 60fps, %d events" % [frames,game.battle.actions])
	_key(KEY_SPACE)
	game.advance(5.8)
	_check(game.offscreen_ally().get("id")==8,"invisible low-health guard flagged at 5.80")
	await _frame("tx-alert")
	_click(game.hud.ALERT.get_center())
	_check(game.paused and game.scroll==1 and game.focus_id==8,"click centers alert and pauses")
	_check(game.visible_rows.back()==4 and game.board.inspected_unit().get("id")==8,"alert focus and pinned row")
	_check(game.battle.now_us == 5800000 and game.board.inspected_unit().hp == 48,"early alert leaves time to act")
	for i in 8:
		if game.battle.now_us >= 7200000: break
		_key(KEY_RIGHT)
	_check(game.battle.now_us==7200000 and game.board.inspected_unit().hp==12,"step from warning to intervention")
	await _frame("tx-locate")
	_key(KEY_RIGHT)
	_check(game.battle.units[8].hp==0 and game.focus_id==-1,"no order: guard dies as expected")
	await _frame("tx-no-swap")
	game.board._collect_effects()
	_check(game.board._hits.get(8,{}).get("damage")==12,"only the latest volley is shown")
	_check(game.board.unit_at(_slot(1,3)).get("id")==9 and game.board.unit_at(_slot(1,4)).is_empty(),"pause shows completed replacement")
	_key(KEY_SPACE)
	game._process(0.01)
	_check(game.board.unit_at(_slot(1,3)).get("id")==9,"resuming does not rewind replacement")
	_key(KEY_ESCAPE)
	_key(KEY_R)
	_key(KEY_SPACE)
	game.advance(7.2)
	_click(game.hud.ALERT.get_center())
	var src := _slot(1,3)
	var dst := _slot(0,4)
	await _frame("tx-threat",src)
	_button(src,true)
	_check(game.paused and game.drag_id==8,"grab correct fighter during attack")
	_button(src,false)
	_check(game.paused and game.battle.swaps==0,"cancel restores manual pause")
	_button(src,true)
	await _frame("tx-drag",Vector2(354,410))
	await _frame("tx-preview",dst)
	_check(game.drop_id==4 and game.swap_preview.get("time_us")==7250000, "preview at drop")
	_check(game.swap_preview.after[0].hp==290 and game.battle.units[4].hp==347,"preview non-destructive")
	_button(dst,false)
	_check(game.paused and game.battle.now_us==7200000 and game.battle.swap_remaining()==6,"restore paused after commit")
	_check(game.history.back().skill=="战术换位" and game.history.size()==game.battle.actions+1,"orders separate from attacks")
	await _frame("tx-swapped")
	game._process(20)
	_check(game.battle.swap_remaining()==6,"manual pause freezes cooldown")
	_key(KEY_RIGHT)
	_check(game.battle.now_us==7250000 and game.battle.units[4].hp==290 and game.battle.units[8].hp==12,"single step confirms rescue")
	_check(is_equal_approx(game.battle.swap_remaining(),5.95),"single-step cooldown")
	await _frame("tx-saved")
	await _frame("tx-protected",dst)
	_key(KEY_SPACE)
	game.advance(180.0)
	_check(game.phase=="result" and game.battle.actions==179 and game.battle.swaps==1,"modified battle finishes")
	_check(game.battle.now_us==25193542 and game.remaining_hp()==[168,0],"rescue improves final HP from 9 to 168")
	print("Tactical result: %s, %d attacks, %d orders" % [game.last_result,game.battle.actions,game.battle.swaps])
	await _frame("tx-result")
	_key(KEY_SPACE)
	_check(game.battle.can_grab(8) and game.battle.units[8].row==3 and game.battle.units[4].row==4,"rematch resets order")
	_check(game.history.is_empty() and not game.paused and game.battle.swaps==0,"clean rematch")
	_key(KEY_ESCAPE)


func _capacity() -> void:
	game.column_capacity = 8
	_click(game.hud.EDIT.legion.get_center())
	_check(game.rows==8 and game.count(1)==16 and game.visible_rows==[0,1,2,7],"future capacity")
	for i in 7: _wheel(true)
	_check(game.visible_rows == [4,5,6,7] and game.scroll == 4,"long scroll bounds")
	_check(game.board.slot_at(_slot(3,7)) == Vector2i(3,7),"eighth row addressable")
	_key(KEY_SPACE)
	_button(_slot(0,7),true)
	for i in 4: _wheel(false)
	_check(game.drag_id==7 and game.scroll==0 and game.visible_rows.back()==7,"long scrolling keeps source identity")
	_button(_slot(1,0),false)
	_check(game.battle.swaps==1 and game.battle.units[7].row==0 and game.battle.units[8].row==7, "eight-row exchange")
	game.advance(180)
	_check(game.phase=="result" and game.battle.winner != -1,"expanded army resolves")
	await process_frame
