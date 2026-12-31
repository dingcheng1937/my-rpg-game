extends SceneTree

const Lab := preload("res://scenes/hero_lab/main.tscn")
var failures := 0
var capture := false
var lab
var folder := "res://build/hero-lab-dev/"


func check(ok: bool, label: String) -> void:
	if ok: return
	printerr("FAIL ", label)
	failures += 1


func _init() -> void:
	call_deferred("run")


func snapshot(label: String) -> void:
	await process_frame
	await process_frame
	if not capture: return
	await RenderingServer.frame_post_draw
	var file := ProjectSettings.globalize_path(folder.path_join(label+".png"))
	check(root.get_texture().get_image().save_png(file) == OK, file)


func click(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = true
	lab._input(event)


func run() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	if capture:
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
		await process_frame
	lab = Lab.instantiate()
	root.add_child(lab)
	current_scene = lab
	await snapshot("entry")
	check(lab.filtered.size() == 112 and lab.field.code == "Nfir", "default roster")
	lab._key(KEY_F2)
	await snapshot("samples")
	click(Vector2(958,232))
	lab.field.advance(100)
	check(lab.field.code=="H004" and lab.field.total==337.5 and lab.Samples.result(lab.field)=="与样例一致","sample by click")
	await snapshot("compare")
	lab._key(KEY_F5)
	lab.field.advance(100)
	check(lab.field.total==0 and lab.field.state.has("trial"),"retest waits")
	lab._key(KEY_G)
	lab.field.advance(60)
	check(lab.field.total==337.5,"repeat with manual G")
	lab._key(KEY_ESCAPE)
	check(not lab.field.state.has("trial"),"exit comparison")
	lab._key(KEY_F2)
	await process_frame
	await process_frame
	click(Vector2(962,526))
	lab.field.advance(204)
	check(lab.field.state.souls==36 and lab.field.total==360 and lab.Samples.result(lab.field)=="与样例一致","launch eighth replay")
	await snapshot("requiem")
	lab._key(KEY_F5)
	check(lab.field.state.souls==36 and lab.field.hits==0,"manual retry restores 36 souls")
	lab._key(KEY_R)
	lab.field.advance(178)
	check(lab.field.hits==3 and lab.field.total==360,"manual requiem")
	lab.sample(1,false)
	check(lab.field.scepter,"staff scenario")
	lab.select("Nfir")
	check(not lab.field.scepter,"fresh equipment on changing heroes")
	lab._action("level",16)
	lab.select("N0MK")
	lab._key(KEY_D)
	lab.field.advance(55)
	check(lab.hotkey(4)=="5","double hotkey")
	lab._key(KEY_F2)
	check(lab.modal.visible and lab.modal.view=="samples","F2 keeps sample access")
	lab._key(KEY_ESCAPE)
	lab._key(KEY_5)
	check(lab.field.hero!=lab.field.state.body and lab.field.casts[3].id=="to_body","control double")
	await snapshot("double")
	lab._key(KEY_D)
	check(lab.field.hero==lab.field.state.body,"return to body")
	lab.select("H06S")
	lab._key(KEY_X)
	lab.field.advance(49)
	check(lab.hotkey(2)=="3" and lab.hotkey(4)=="X","return key")
	await snapshot("mark")
	lab._key(KEY_X)
	check(lab.field.casts.size()==4,"return by classic X")
	lab.select("Nfir")
	lab._key(KEY_X)
	lab.field.advance(42)
	check(lab.field.total == 243.75, "raze keyboard")
	await snapshot("raze")
	lab._action("distance",200)
	lab._action("souls")
	await snapshot("close")
	lab._action("distance",450)
	lab.search_box.text = "火女"
	lab.filter_roster()
	click(Vector2(906,105))
	check(lab.field.code == "H004" and lab.field.level == 6, "search hero and preset")
	click(Vector2(1150,535))
	lab.field.advance(44)
	check(lab.field.total == 337.5, "skill button")
	await snapshot("lina")
	click(Vector2(1198,104))
	lab._key(KEY_G)
	lab.field.advance(28)
	check(lab.field.scepter and lab.field.total == 450.0, "classic hotkey scepter")
	await snapshot("staff")
	lab._key(KEY_F5)
	lab._action("classic")
	lab._key(KEY_R)
	lab.field.advance(28)
	check(lab.field.total == 450.0, "modern key")
	lab.open_panel("skills")
	await snapshot("details")
	lab._key(KEY_ESCAPE)
	lab.open_panel("reference")
	await snapshot("map")
	lab._key(KEY_ESCAPE)
	lab.open_panel("learn")
	await snapshot("learn")
	click(Vector2(468,204))
	await process_frame
	await process_frame
	click(Vector2(933,270))
	check(lab.field.manual and lab.field.ranks == [1,0,0,0], "learn by mouse")
	lab._key(KEY_ESCAPE)
	lab._action("tab", "target")
	lab.search_box.text = "剑圣"
	lab.filter_roster()
	lab.search_box.text_submitted.emit("剑圣")
	check(lab.field.code == "H004" and lab.field.target_code == "Nbbc", "target selection")
	lab._action("tab","heroes")
	lab.field.manual = false
	lab._action("level",25)
	lab.select("H00U")
	lab._action("toggle","pack")
	for k in [KEY_E,KEY_E,KEY_E,KEY_R]: lab._key(k)
	lab.field.advance(302)
	for k in [KEY_W,KEY_Q,KEY_E,KEY_R]: lab._key(k)
	check(lab.field.casts.size()==6 and lab.field.casts[5].id=="A0VG","invocation bar")
	lab._key(KEY_6)
	lab.field.advance(40)
	await snapshot("invoker")
	lab.select("E02K")
	await process_frame
	var friend: Dictionary = lab.field.ally()
	click(lab.FIELD.position+lab.stage.screen(friend.pos)-Vector2(0,18))
	lab._key(KEY_2)
	lab.field.advance(65)
	check(lab.field.has(friend,"强攻") and not lab.field.has(lab.field.hero,"强攻"),"select friendly unit")
	await snapshot("target_friend")
	lab._key(KEY_F5)
	click(lab.FIELD.position+lab.stage.screen(lab.field.hero.pos)-Vector2(0,50))
	lab._key(KEY_2)
	lab.field.advance(65)
	check(lab.field.has(lab.field.hero,"强攻") and not lab.field.has(lab.field.ally(),"强攻"),"self cast in group")
	lab._key(KEY_ESCAPE)
	check(not lab.stage.aim.is_finite(),"escape clears unit aim")
	var add: Dictionary = lab.field.units[2]
	click(lab.FIELD.position+lab.stage.screen(add.pos)-Vector2(0,17))
	lab._key(KEY_A)
	lab.field.advance(180)
	check(add.hp<add.max_hp and lab.field.total==0,"attack selected creep")
	await snapshot("target_creep")
	lab.select("Hamg")
	lab._key(KEY_3)
	lab.field.advance(60)
	await snapshot("target_trees")
	lab.field.target_code = "H004"
	lab.reset_field()
	lab._key(KEY_F3)
	await snapshot("opponent")
	check(lab.field.opponent==null,"preview leaves target inactive")
	click(Vector2(932,397))
	lab.field.advance(75)
	check(lab.field.state.get("foe_last",{}).get("id","")=="A01P","issue target skill by click")
	lab.field.target_code = "E02X"
	lab.select("H004")
	lab._key(KEY_F3)
	await process_frame
	await process_frame
	click(Vector2(753,196))
	check(lab.field.opponent!=null and lab.field.resistance(lab.field.dummy)>0.25 and not lab.field.state.has("foe_last"),"activate target passives without spell")
	await snapshot("aura")
	lab._key(KEY_F3)
	await snapshot("active_target")
	lab._key(KEY_ESCAPE)
	lab._key(KEY_F5)
	check(lab.field.opponent==null and lab.field.resistance(lab.field.dummy)==0.25,"reset static dummy")
	lab.field.target_code = "E032"
	lab.select("H004")
	await snapshot("foe_trees")
	var tree: Vector2 = lab.field.state.trees[1]
	click(lab.FIELD.position+lab.stage.screen(tree)-Vector2(0,20))
	lab._key(KEY_F3)
	await snapshot("chain_panel")
	click(Vector2(930,300))
	lab.field.advance(100)
	check(lab.field.dummy.pos==tree and tree not in lab.field.state.trees,"F3 chain follows selected tree")
	check("准备出手" not in lab.field.message and "伐木锯链" in lab.field.message,"opponent status after release")
	await snapshot("chain")
	lab.field.target_code = "Nbbc"
	lab.reset_field()
	lab.select("N01O")
	lab._key(KEY_1)
	lab.field.advance(55)
	await snapshot("bear")
	lab.select("H00D")
	lab._key(KEY_3)
	lab.field.advance(35)
	lab._key(KEY_5)
	lab.field.advance(43)
	await snapshot("hawk")
	lab.select("H00R")
	lab._key(KEY_3)
	lab.field.advance(70)
	await snapshot("tomb")
	lab.select("U006")
	lab._key(KEY_2)
	lab.field.advance(66)
	await snapshot("web")
	lab.select("Orkn")
	lab._key(KEY_4)
	lab.field.advance(50)
	await snapshot("ward")
	lab.select("H004")
	lab.field.units[2].pos = lab.field.dummy.pos
	lab.field.units[3].pos = lab.field.dummy.pos
	await snapshot("crowd")
	var chosen: Dictionary = lab.field.units[2]
	click(lab.FIELD.position+lab.stage._place(chosen)-Vector2(0,20))
	check(is_same(lab.stage.locked,chosen),"picking overlapping creeps keeps exact actor")
	lab._key(KEY_4)
	lab.field.advance(60)
	check(not lab.field.alive(chosen) and lab.field.total==0 and lab.field.units[2].hp==550,"single-target selection does not switch to hero")
	lab.select("E00P")
	lab._key(KEY_4)
	lab.field.advance(75)
	await snapshot("fire_line")
	lab.select("N0HP")
	lab._key(KEY_4)
	lab.field.advance(32)
	await snapshot("ice_path")
	lab._key(KEY_4)
	lab.field.advance(70)
	lab._action("toggle","pack")
	lab._action("tab","heroes")
	lab.select("H004")
	lab._key(KEY_F1)
	await snapshot("help")
	lab._key(KEY_ESCAPE)
	lab.field.target_code = "H004"
	lab.reset_field()
	lab.cast_foe(3)
	lab.field.advance(60)
	lab._key(KEY_1)
	lab.field.advance(80)
	lab.open_panel("log")
	await snapshot("history")
	check(lab.field.received==337.5 and lab.field.total>0,"log separates incoming and target damage")
	lab._key(KEY_ESCAPE)
	for i in 70: lab.field.note("日志 "+str(i))
	lab.open_panel("log")
	await process_frame
	await process_frame
	click(Vector2(969,580))
	check(lab.modal.log_page==1,"page through older records")
	for i in 7: lab._key(KEY_PAGEDOWN)
	check(lab.modal.log_page==5 and lab.field.history.size()==60,"bounded log pages")
	lab._key(KEY_PAGEUP)
	check(lab.modal.log_page==4,"newer records")
	lab._key(KEY_ESCAPE)
	lab.open_panel("log")
	check(lab.modal.log_page==0,"reopen recent events")
	lab._key(KEY_ESCAPE)
	for id in lab.Book.HEROES:
		lab.select(id)
		check(lab.field.casts.size() >= 4, id + " buttons")
		for i in 4:
			check(lab.field.casts[i].label.length()>0, id + " names")
		await process_frame
	var start_id: String = lab.field.code
	lab._key(KEY_F4)
	check(lab.field.code == start_id and current_scene == lab, "no old mode shortcut")
	# Roguelike Trial UI flow: enter draft, launch hero, fight, reward, buy, and export back to Lab
	lab._key(KEY_F7)
	check(lab.rogue_mode and lab.rogue_run.phase == "draft", "enter rogue draft via F7")
	await snapshot("rogue_draft")
	lab.rogue_run.start_run("H004", 683)
	await snapshot("rogue_combat")
	for foe in lab.Enemies.living_enemies(lab.field):
		lab.field.hit(foe, 99999.0, "清关测试", 3)
	lab.rogue_run.step(1)
	check(lab.rogue_run.phase == "reward", "rogue clears stage into reward UI")
	await snapshot("rogue_reward")
	check(lab.rogue_run.claim_reward(0), "claim reward in UI")
	check(lab.rogue_run.buy_item("boots"), "buy boots in reward shop")
	lab.inspect_rogue_in_lab()
	check(not lab.rogue_mode and lab.field.code == "H004" and "boots" in lab.field.hero_items, "export rogue state back to training lab")
	print("UI: selection, inputs, targets, levels, all hero cards, map dialog, rogue flow, failures=",failures)
	lab.queue_free()
	await process_frame
	quit(1 if failures else 0)
