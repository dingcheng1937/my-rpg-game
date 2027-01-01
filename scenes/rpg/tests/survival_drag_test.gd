extends "res://scenes/rpg/tests/survival_transfer_test.gd"
## Exercise the rendered drag anchor and the actual viewport input path.
## A center-to-center mouse test alone misses an offset drag icon.


func _initialize() -> void:
	await process_frame
	_spawn(true)
	game.set_process_input(true)
	for test in [_bag_edges,_drop_preview,_rewards,_battle_slots,_interrupt_drag]:
		_check(test.call()==true,test.get_method()+" completed")
	game.queue_free()
	await process_frame
	print("Survival drag: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _send(event: InputEvent) -> void:
	root.push_input(event,true)


func _edges(r: Rect2) -> Array:
	var points := []
	for x in [r.position.x+1,r.get_center().x,r.end.x-1]:
		for y in [r.position.y+1,r.get_center().y,r.end.y-1]:
			points.append(Vector2(x,y))
	return points


func _bag_edges() -> bool:
	var b = _start()
	var g = game.gear
	for i in 17: b.loadout.claim(42)
	_key(KEY_B)
	var original: Dictionary = b.loadout.bag[0]
	var from: Vector2 = g._bag_rect(0).get_center()
	_button(from,true)
	for i in 6:
		var r: Rect2 = g._gear_rect(i)
		for p in _edges(r):
			_motion(p)
			_check(g.drag_rect(g._cursor,44).get_center()==p and g._hit()==Vector2i(g.GEAR,i),"inventory edge under icon")
		if i>0:
			_motion(Vector2(r.position.x-3,r.position.y+1))
			_check(g._hit()==Vector2i(g.GEAR,i),"inventory gap snaps right")
	for i in g.PER_PAGE:
		var cell: Rect2 = g._bag_rect(i)
		_motion(cell.position-Vector2(3 if i%6 else -1,3 if i>=6 else -1))
		_check(g._hit()==g._cell(i),"bag gap at row and column "+str(i))
	var end: Vector2 = g._gear_rect(4).position+Vector2(-2,1)
	_motion(end)
	_button(end,false)
	_check(is_same(b.loadout._worn[4],original),"actual placement matches highlighted gap")
	_button(end+Vector2(5,0),true)
	var other: Dictionary = b.loadout.bag[7]
	var back: Vector2 = g._bag_rect(7).position-Vector2(3,3)
	_button(back,false)
	_check(is_same(b.loadout.bag[7],original) and is_same(b.loadout._worn[4],other),"fast reverse drag uses release coordinates")
	_key(KEY_B)
	return true


func _drop_preview() -> bool:
	var b = _start()
	var g = game.gear
	b.loadout.claim(42,4)
	var piece: Dictionary = b.loadout._worn[4]
	_key(KEY_B)
	_button(g._gear_rect(4).get_center(),true)
	_motion(g._gear_rect(5).get_center())
	var key: String = g.gear_keys[5]+" 格"
	_check(key in g._drop_hint(g._hit()) and key in g._comparison(g._drag,g._hit()).heading,"move preview shows the destination key")
	_motion(Vector2(900,463))
	_check("保留原位" in g._drop_hint(g._hit()),"outside a grid the hint promises no move")
	_motion(g._bag_rect(8).get_center())
	_check("卸下" in g._drop_hint(g._hit()),"empty storage can receive a worn item")
	_button(g._cursor,false)
	_check(is_same(b.loadout.bag.back(),piece) and b.loadout.gear[4]==-1,"released item stored intact")
	_key(KEY_B)
	return true


func _rewards() -> bool:
	var b = _start()
	var g = game.gear
	_chest(b.hero.pos,[42,18,107])
	_key(KEY_F)
	var from: Vector2 = g._card(0).get_center()
	_button(from,true)
	for i in 6:
		var r: Rect2 = g._gear_rect(i)
		for p in _edges(r):
			_motion(p)
			_check(g._hit()==Vector2i(g.GEAR,i),"chest edge")
		var hint: String = g._reward_drop_hint(g._hit())
		_check(g.gear_keys[i]+" 格" in hint and ("替换" in hint)==(b.loadout.gear[i]>=0),"card shows the highlighted slot and action")
		if i<5:
			_motion(Vector2(r.end.x+4,r.end.y-1))
			_check(g._hit()==Vector2i(g.GEAR,i),"chest gap snaps left")
	var outside: Vector2 = g._gear_rect(5).end+Vector2(12,0)
	_button(outside,false)
	_check(g.visible and b.loot.claimed==0 and b.chests.size()==1,"outside leaves offer open")
	_button(from,true)
	_button(g._gear_rect(1).position+Vector2(-3,1),false)
	_check(not g.visible and b.loadout.gear[1]==42 and b.loot.claimed==1,"quick release counts once")
	return true


func _battle_slots() -> bool:
	var b = _start()
	b.loadout.claim(179,0)
	var item: Dictionary = b.loadout._worn[0]
	_button(_slot(0),true)
	for i in 6:
		var r: Rect2 = game.hud._socket(i,true)
		for p in _edges(r):
			_motion(p)
			_check(game.gear.drag_rect(game.cursor,34).get_center()==p and game.placement().get("slot",-1)==i,"field edge under icon")
		if i>0:
			_motion(Vector2(r.position.x-2,r.end.y-2))
			_check(game.placement().get("slot",-1)==i,"field gap snaps right")
	_button(game.cursor,false)
	_check(is_same(b.loadout._worn[5],item) and item.charges==6 and item.cd==0,"no charge spent on drag")
	_click(_slot(5),true)
	_click(Vector2(552,683))
	_check(is_same(b.loadout._worn[0],item) and _copies(item)==1,"right-lift also uses snapped target")
	return true


func _interrupt_drag() -> bool:
	var b = _start()
	var g = game.gear
	var piece: Dictionary = b.loadout.bag[0]
	_key(KEY_B)
	for cancel in ["focus","esc","right","outside"]:
		_button(g._bag_rect(0).get_center(),true)
		var end: Vector2 = g._gear_rect(0).get_center()
		_motion(end)
		match cancel:
			"focus": game._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			"esc": _key(KEY_ESCAPE)
			"right": _click(end,true)
			"outside": end = Vector2(20,666)
		_button(end,false)
		_check(g.visible and g._pressed==g.EMPTY and g._drag==g.EMPTY and is_same(b.loadout.bag[0],piece) and _copies(piece)==1,"cancel drag "+cancel)
	_key(KEY_B)
	return true
