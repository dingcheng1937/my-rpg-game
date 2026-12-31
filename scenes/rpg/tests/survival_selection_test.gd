extends "res://scenes/rpg/tests/survival_ui_test.gd"
## Interactions that use the same mouse gesture in selection, targeting
## and portrait UI should never fall through into an extra order.

func _initialize() -> void:
	await process_frame
	_spawn()
	_key(KEY_6)
	_key(KEY_ENTER)
	_types()
	_groups()
	_aiming()
	game.queue_free()
	await process_frame
	print("Survival selection: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _select_click(p: Vector2, double := false, ctrl := false, shift := false) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.double_click = down and double
		e.ctrl_pressed = ctrl
		e.shift_pressed = shift
		game._input(e)


func _body(h: Dictionary) -> Vector2:
	return h.pos+game.field.position-Vector2(0,22)


func _types() -> void:
	var b = game.battle
	_select_click(_body(b.party[1]),true)
	_check(game.selected==[1,4],"double click both rangers")
	_select_click(_body(b.party[2]),false,true,true)
	_check(game.selected==[1,4,2,5],"Ctrl Shift click adds casters")
	_select_click(_body(b.party[2]),true,false,true)
	_check(game.selected==[1,4,2,5],"adding a type twice does not toggle it away")
	b.party[3].pos += Vector2(1200,0)
	_select_click(_body(b.party[0]),false,true)
	_check(game.selected==[0],"Ctrl click does not pull in offscreen heroes")
	_select_click(game.hud._member(3,6).get_center(),true)
	_check(game.selected==[3] and not game._following and b.party[3].pos+game.field.position==game.VIEW.get_center(),"double portrait centers distant hero")
	_key(KEY_F1)
	_key(KEY_SPACE)
	b.party[1].build.claim(115,0)
	b.actors[1].sync_stats()
	b.party[1].mp = b.party[1].max_mp
	b.command_for(b.party[1],"item_0",b.party[1].pos)
	game._process(b.DT)
	var illusions: Array = b.item_effects.summons
	_select_click(_body(illusions.front()),true)
	_check(game.selected==illusions.map(func(h):return h.party_index),"double click illusions leaves owner alone")
	_check(game.box_start==Vector2.INF and b.order_log.size()==1,"selection never creates extra commands")


func _groups() -> void:
	var b = game.battle
	_key(KEY_0,true)
	var saved: Array = game.selected.duplicate()
	_key(KEY_F3)
	_key(KEY_F6,false,true)
	_check(game.selected==[2,5],"Shift hero key toggles into selection")
	_key(KEY_F3,false,true)
	_check(game.selected==[5] and b.hero==b.party[5],"Shift hero key removes previous main")
	_key(KEY_0,false,true)
	_key(KEY_0,false,true)
	_check(game.groups[0]==saved+[5] and game.selected==[5],"append to control group without duplicates")
	_key(KEY_F1)
	_key(KEY_0)
	_check(game.selected==saved+[5],"zero group recall")
	_key(KEY_3,true)
	_key(KEY_F2)
	_key(KEY_3,false,true)
	_key(KEY_3)
	_check(game.selected==saved+[5,1] and game.groups[0]==saved+[5],"groups are independent copies")
	_key(KEY_P)
	_click(Vector2(723,344),true)
	_key(KEY_F4)
	_key(KEY_H)
	_check(game.plans_for(5).size()==1 and game.plans_for(0).is_empty() and game.plans_for(3).size()==1,"orders follow groups at input time")
	_key(KEY_P)
	for s in b.item_effects.summons: s.until = b.clock
	game._process(b.DT)
	_key(KEY_0)
	_check(game.selected==[5] and game.groups[3]==[5,1],"expiration prunes every saved group")


func _aiming() -> void:
	var b = game.battle
	_key(KEY_F1)
	_key(KEY_SPACE)
	_key(KEY_A)
	_select_click(_body(b.party[1]),true)
	_check(game.selected==[0] and not game.attack_aim and b.party[0].order=="attack_move","A target has priority over type selection")
	game.start_run("survival",3)
	_check(game.groups.is_empty() and game.selected==[0,1,2],"fresh run does not inherit old groups")
