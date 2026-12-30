extends SceneTree
## Real viewport inputs. Pass -- --capture=EXISTING_PATH in a graphical run.
const Scene=preload("res://scenes/team_battle/main.tscn")
var g
var capture := ""
var checks := 0
var errors := 0

func _check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	printerr("FAIL ",label)
	errors += 1

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture="): capture=a.trim_prefix("--capture=")
	call_deferred("_run")

func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode=code
	e.pressed=true
	root.push_input(e,true)

func _move(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position=pos
	root.push_input(e,true)

func _press(p: Vector2, down:=true, button:=MOUSE_BUTTON_LEFT, canceled:=false) -> void:
	var e := InputEventMouseButton.new()
	e.position=p
	e.button_index=button
	e.pressed=down
	e.canceled=canceled
	root.push_input(e,true)

func _click(p: Vector2, button:=MOUSE_BUTTON_LEFT) -> void:
	_move(p)
	_press(p,true,button)
	_press(p,false,button)

func _drag(a: Vector2,b: Vector2) -> void:
	_press(a)
	_move(b)
	_press(b,false)

func _slot(c: int,r: int) -> Vector2:
	return g.board.foot(c,r)-Vector2(0,24)

func _frame(label: String,p:=Vector2.ZERO) -> void:
	_move(p)
	g.board.queue_redraw()
	g.hud.queue_redraw()
	await process_frame
	if capture.is_empty(): return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_width()!=1280: image.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	_check(image.save_png(capture.path_join(label+".png"))==OK,"capture "+label)

func _new_game() -> void:
	if g: g.queue_free()
	g=Scene.instantiate()
	root.add_child(g)
	g.set_process(false)
	g.muted=true

func _run() -> void:
	if not capture.is_empty():
		root.mode=Window.MODE_WINDOWED
		root.size=Vector2i(1280,720)
		await process_frame
	_new_game()
	await process_frame
	await _small()
	_new_game()
	await process_frame
	await _army()
	await _custom()
	g.queue_free()
	await process_frame
	print("Teams UI: %d checks, %d failures" % [checks,errors])
	quit(1 if errors else 0)

func _small() -> void:
	var h = g.hud
	_check(g.phase=="choose" and g.hero=="ranger" and g.size_choice==3 and g.SPEEDS[g.speed]==0.5,"defaults")
	await _frame("choose")
	_click(h.TOP.help.get_center())
	_key(KEY_SPACE)
	_click(h.PICK.muster.get_center())
	_check(g.phase=="choose" and g.help_open,"guide intercepts keyboard and click")
	await _frame("guide")
	_click(h.GUIDE_CLOSE.get_center())
	_check(not g.help_open,"close guide")
	for i in 3:
		_click(h.hero_rect(i).get_center())
		_check(g.hero==g.Data.HEROES[i],"hero choice")
	_click(h.PICK.legion.get_center())
	_check(g.hero=="mage" and g.size_choice==10,"mode")
	_click(h.PICK.small.get_center())
	_key(KEY_1)
	_click(h.PICK.muster.get_center())
	_check(g.phase=="camp" and not g.army.full() and g.army.recruited()==0,"no implicit recruitment")
	_click(h.CAMP.deploy.get_center())
	_check(g.phase=="camp" and g.army.recruited()==0,"no incomplete battle")
	_click(h.troop_rect(0).get_center())
	_click(h.troop_rect(0).get_center())
	_check(g.army.roster==["ranger","guard","guard"],"repeat unit")
	_click(h.troop_rect(2).get_center())
	_check(g.army.roster[2]=="guard","no extra recruits")
	_click(h.minus_rect(0).get_center())
	_check(g.army.recruited()==1,"minus")
	_click(h.troop_rect(1).get_center())
	_click(h.recruit_rect(2).get_center())
	_check(g.selected_recruit==2,"select replace")
	await _frame("replace")
	_click(h.troop_rect(2).get_center())
	_check(g.army.roster==["ranger","guard","healer"],"replace")
	_click(h.recruit_rect(2).get_center(),MOUSE_BUTTON_RIGHT)
	_check(g.army.recruited()==1,"right click dismiss")
	_click(h.CAMP.fill.get_center())
	await _frame("small-roster")
	_click(h.CAMP.deploy.get_center())
	_check(g.phase=="edit" and g.formation==[["ranger","healer"],["guard"],["guard"],["mage","sniper"]],"formation")
	var state: Dictionary=g.army.snapshot()
	var enemy:=_slot(2,0)
	var ally:=_slot(1,0)
	var hero:=_slot(0,0)
	var heal:=_slot(0,1)
	await _frame("small")
	await _frame("check-target",enemy)
	_drag(enemy,ally)
	_drag(ally,enemy)
	_click(enemy,MOUSE_BUTTON_RIGHT)
	_key(KEY_DELETE)
	_check(g.army.snapshot()==state,"enemy cannot move or be removed")
	_click(hero,MOUSE_BUTTON_RIGHT)
	_check(g.phase=="edit" and g.army.snapshot()==state,"hero cannot be dismissed")
	_drag(ally,heal)
	_check(g.formation[1]==["healer"] and g.formation[0]==["ranger","guard"],"pre-battle drag")
	_click(h.PLAN.reset.get_center())
	_check(g.army.snapshot()==state,"restore starting lineup")
	_click(hero)
	_click(heal)
	_check(g.formation[0]==["healer","ranger"],"click to switch")
	_key(KEY_R)
	_check(g.army.snapshot()==state,"keyboard reset")
	_drag(heal,_slot(1,1))
	_check(g.formation[1]==["guard","healer"],"move to empty")
	_click(h.PLAN.arrange.get_center())
	_check(g.army.snapshot()==state,"auto-deploy")
	_click(ally,MOUSE_BUTTON_RIGHT)
	_check(g.phase=="camp" and g.army.recruited()==1,"dismiss during deployment")
	_key(KEY_1)
	_key(KEY_ENTER)
	_check(g.phase=="edit" and g.army.snapshot()==state,"return to vacated slot")
	_click(h.PLAN.go.get_center())
	_check(g.phase=="fight" and not g.paused,"start")
	_click(h.WARNING.get_center())
	_check(g.paused and g.focus_id==1,"warning pauses and locates")
	_click(h.TOP.help.get_center())
	_key(KEY_RIGHT)
	_check(g.help_open and g.battle.now_us==0,"help stops step")
	_key(KEY_ESCAPE)
	_key(KEY_SPACE)
	g.advance(0.2)
	_press(ally)
	_check(g.drag_id==1 and g.paused,"grab pauses")
	_move(heal)
	g.advance(1)
	_key(KEY_RIGHT)
	_check(g.battle.now_us==200000 and not g.swap_preview.is_empty(),"drag freezes clock and predicts")
	_key(KEY_ESCAPE)
	_check(g.drag_id==-1 and not g.paused and g.battle.swaps==0,"cancel and resume")
	_press(ally)
	_press(heal,true,MOUSE_BUTTON_RIGHT)
	_check(g.drag_id==-1 and g.battle.swaps==0,"right cancel")
	_press(ally)
	_press(heal,false,MOUSE_BUTTON_LEFT,true)
	_check(g.drag_id==-1 and not g.paused,"cancel event")
	_press(ally)
	g._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_check(g.drag_id==-1 and g.battle.swaps==0,"lost focus")
	_drag(ally,enemy)
	_drag(ally,ally)
	_drag(enemy,hero)
	_drag(ally,Vector2(100,680))
	_check(g.battle.swaps==0 and not g.paused,"invalid orders free")
	_key(KEY_RIGHT)
	_check(g.paused and g.battle.now_us==1126984,"first arrow single step")
	_press(ally)
	await _frame("blocked",hero)
	_check(g.swap_preview.blocked==["盾卫"],"blocked preview")
	_move(heal)
	await _frame("incoming-swap",heal)
	_check(g.swap_preview.before.front().id==1 and g.swap_preview.after.front().id==2,"predicted sacrifice")
	_press(heal,false)
	_check(g.battle.swaps==1 and g.paused and g.battle.swap_remaining()==6,"keeps previous pause state")
	_key(KEY_RIGHT)
	_check(g.battle.units[2].hp==0 and g.battle.units[1].hp==108,"matches warning")
	_drag(hero,heal)
	_check(g.battle.swaps==1,"cooldown enforced")
	_key(KEY_SPACE)
	g.advance(181)
	_check(g.phase=="result" and g.current.alive[0]==2 and g.current.orders.size()==1,"first result")
	await _frame("win")
	_click(h.END.go.get_center())
	_check(g.phase=="fight" and g.army.snapshot()==state and g.battle.swaps==0 and g.battle.now_us==0,"clean rematch")
	for u in g.battle.units:
		_check(u.hp==u.max_hp and u.mp==u.max_mp and u.ready_us==0,"regenerate max")
	g.advance(181)
	_check(g.previous.alive[0]==2 and g.current.alive[0]==1 and g.serial_number==2,"prior snapshot")
	await _frame("compare")
	_click(Vector2(410,628),MOUSE_BUTTON_WHEEL_UP)
	_check(g.log_scroll==1,"log scroll")
	_click(h.LATEST.get_center())
	_check(g.log_scroll==0,"latest")
	_click(h.END.camp.get_center())
	_click(h.recruit_rect(2).get_center())
	_key(KEY_2)
	_key(KEY_SPACE)
	_check(g.army.slots==state.slots and g.army.roster[2]=="sniper","one-variable change")
	_key(KEY_SPACE)
	g.advance(181)
	_check(g.Report.changes(g.current,g.previous,g.book)=="治疗者 → 狙击手","report detects single hire")
	await _frame("hire-compare")

func _army() -> void:
	var h = g.hud
	_click(h.PICK.legion.get_center())
	_check(g.hero=="mage" and g.rival=="vanguard","recommended challenge")
	_key(KEY_SPACE)
	_key(KEY_SPACE)
	_check(g.phase=="camp" and g.army.full(),"recommended fill")
	await _frame("legion-roster")
	_key(KEY_SPACE)
	_check(g.phase=="edit" and g.visible_rows==[0,1,2,4],"pinned fifth")
	await _frame("legion-start")
	_click(Vector2(600,300),MOUSE_BUTTON_WHEEL_DOWN)
	_check(g.visible_rows==[1,2,3,4],"wheel shows fourth and fifth")
	_drag(_slot(3,3),_slot(2,1))
	_check(g.army.slots[2]==[3,5,0,1,7],"still locked after scroll")
	_key(KEY_PAGEUP)
	_check(g.scroll==0,"page up")
	_key(KEY_SPACE)
	var original: Dictionary=g.army.snapshot()
	_press(_slot(1,0))
	_click(Vector2(640,330),MOUSE_BUTTON_WHEEL_DOWN)
	_move(_slot(0,3))
	_check(g.paused and g.drag_id==1 and g.drop_id==6 and g.scroll==1,"cross-screen targeting")
	await _frame("cross",_slot(0,3))
	_press(_slot(0,3),false)
	_check(g.battle.swaps==1 and g.battle.at_cell(0,3).id==1 and not g.paused,"cross-screen commit")
	_key(KEY_ESCAPE)
	_check(g.phase=="edit" and original==g.army.snapshot(),"cancel fight preserves starting order")
	_key(KEY_PAGEUP)
	_key(KEY_SPACE)
	_click(Vector2(643,300),MOUSE_BUTTON_WHEEL_DOWN)
	var shrunk:=false
	var found:=false
	while g.phase=="fight":
		_key(KEY_RIGHT)
		var risk:Dictionary=g.offscreen_ally()
		if not risk.is_empty() and not found:
			found=true
			await _frame("offscreen")
			_click(h.WARNING.get_center())
			_check(g.focus_id==risk.id and g.paused and risk.row in g.visible_rows,"offscreen alert navigation")
		if g.rows<5 and g.phase=="fight":
			shrunk=true
			_check(g.visible_rows.back()==g.rows-1 and g.scroll==0,"pin follows losses")
	_check(shrunk and found,"shrink and offscreen danger in control fight")
	_check(g.phase=="result" and g.current.time==24.6 and g.current.alive[0]==2,"army control")
	_key(KEY_SPACE)
	while g.battle.now_us<4100000 and g.phase=="fight": _key(KEY_RIGHT)
	_check(g.battle.now_us==4100000 and g.paused,"reachable rescue point")
	var first:=_slot(1,1)
	var second:=_slot(0,4)
	_check(g.battle.at_cell(1,1).id==3 and g.battle.at_cell(0,4).id==8,"rescue pair")
	await _frame("army-urgent",first)
	_press(first)
	await _frame("army-swap",second)
	_check(g.drop_id==8 and g.swap_preview.before.front().hp==0 and g.swap_preview.after.front().hp>0,"forecast actual lethal")
	_press(second,false)
	_key(KEY_RIGHT)
	_check(g.battle.units[3].hp>0 and g.battle.units[8].hp>0 and g.paused,"both survive")
	await _frame("saved")
	var rescue_alert:Dictionary=g.offscreen_ally()
	_check(rescue_alert.get("id")==9,"offscreen danger after swap")
	while g.phase=="fight":
		_key(KEY_RIGHT)
		_check(g.rows==g.battle.row_count() and (g.rows==0 or g.visible_rows.back()==g.rows-1),"pin follows last occupied")
	_check(g.rows==5 and g.visible_rows.back()==4,"survivors still occupy last row")
	_check(g.current.setup==g.previous.setup and g.current.alive[0]==5 and g.previous.alive[0]==2,"two legion reports")
	await _frame("army-compare")

func _custom() -> void:
	g._button("choose")
	var h=g.hud
	_click(h.PICK.rank.get_center())
	_click(h.PICK.rank.get_center())
	_click(h.PICK.enemy.get_center())
	_click(h.hero_rect(1).get_center())
	_key(KEY_SPACE)
	_check(g.current.is_empty() and g.previous.is_empty() and g.army.level==6 and g.hero=="vanguard","new challenge releases comparison")
	_click(h.CAMP.clear.get_center())
	_check(g.army.full(),"clear confirmation")
	_click(h.CAMP.clear.get_center())
	_check(g.army.recruited()==0,"clear army")
	for i in 9: _key(KEY_2)
	_key(KEY_ENTER)
	_check(g.phase=="edit" and g.battle.units.size()==20,"all ranged overflow")
	for u in g.battle.units:
		_check(u.level==(1 if u.hero else 6),"level both sides")
	for i in 4: _key(KEY_TAB)
	_check(g.SPEEDS[g.speed]==0.5,"speed wrap")
	_key(KEY_SPACE)
	for i in 6:
		_key(KEY_RIGHT)
		var u:Dictionary=g.battle.units[0]
		if u.hp>0: await _frame("dense"+str(i),_slot(u.col,u.row))
	_key(KEY_SPACE)
	g.advance(181)
	_check(g.phase=="result","non-default finish")
	await _frame("dense-result")
