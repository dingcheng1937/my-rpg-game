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


func check_gear_catalog(label: String) -> void:
	var f = lab.field
	var gold: int = lab.rogue_run.gold
	var generation: int = f.generation
	var items: Array = f.hero_items.duplicate()
	var slots: Array = f.hero.items.duplicate(true)
	var attack: float = f.attack_damage(f.hero, f.hero.base.low)
	await snapshot(label)
	check(lab.modal.visible and lab.modal.view == "gear", label + " opens catalog")
	for button in lab.modal.actions:
		check(button.action not in ["gear_add", "gear_del", "gear_clear"], label + " hides free equipment controls")
	click(Vector2(970,368)) # Former free phase boots button
	click(Vector2(323,227)) # Former remove slot 1
	click(Vector2(956,190)) # Former clear equipment button
	check(f.hero_items == items and f.hero.items == slots and lab.rogue_run.gold == gold, label + " read only")
	check(f.generation == generation and f.attack_damage(f.hero, f.hero.base.low) == attack, label + " preserves stats")
	if label == "draft_gear":
		click(Vector2(968,585))
		check(lab.modal.gear_page == 1, "can page through trial catalog")
		click(Vector2(414,268))
		check(lab.modal.gear_cat == "鞋类" and lab.modal.gear_page == 0, "can filter trial catalog")
		click(Vector2(307,268))
	lab._key(KEY_ESCAPE)


func check_rogue_switches() -> void:
	var trial = lab.rogue_run
	lab.select("H004")
	var training = lab.field
	training.paused = true
	lab._key(KEY_F6)
	await snapshot("lab_gear")
	click(Vector2(970,368))
	check(training.hero_items == ["phase"], "training still allows free equipment")
	lab._key(KEY_F7)
	check(lab.rogue_mode and trial.phase == "draft", "enter rogue draft via F7")
	await snapshot("rogue_draft")
	click(Vector2(1176,30))
	await check_gear_catalog("draft_gear")
	click(Vector2(1080,612))
	var fight = trial.field
	check(fight != training and lab.field == fight and lab.stage.game == fight, "independent trial field")
	check(trial.phase == "combat" and trial.hero_code == "H004" and not fight.paused, "start with training hero only")
	check(trial.gold == 625 and fight.hero_items.is_empty(), "starting hero brings no training items")
	lab._key(KEY_F6)
	await check_gear_catalog("combat_gear")
	check(not trial.buy_item("phase") and not trial.sell_item(0), "no combat trading")
	lab._key(KEY_1)
	trial.step(75)
	lab._key(KEY_QUOTELEFT)
	var ticks: int = fight.ticks
	var cd: float = fight.remaining("A01F")
	check(cd > 0 and trial.bottle == 1, "combat has cooldown and spent bottle")
	lab._key(KEY_F7)
	check(lab.field == training and training.paused and not training.encounter_mode, "F7 restores paused practice")
	lab._key(KEY_F5)
	lab.select("Nfir")
	lab._process(0.2)
	lab._key(KEY_F7)
	check(lab.field == fight and fight.encounter_mode and fight.code == "H004" and not fight.paused, "resume running trial")
	check(fight.ticks == ticks and fight.remaining("A01F") == cd and trial.bottle == 1, "lab time leaves trial untouched")
	await snapshot("rogue_combat")
	click(Vector2(363,671))
	await check_gear_catalog("combat_gear_button")
	await check_rogue_shop()
	await check_paused_encounter()


func clear_stage() -> void:
	var fight = lab.rogue_run.field
	for foe in lab.Enemies.living_enemies(fight):
		fight.hit(foe, 99999.0, "清关测试", 3)
	lab.rogue_run.step(1)
	check(lab.rogue_run.phase == "reward", "rogue clears stage into reward UI")


func check_rogue_shop() -> void:
	var trial = lab.rogue_run
	var fight = trial.field
	clear_stage()
	await snapshot("rogue_reward")
	var offers: Array = trial.reward_offers.duplicate(true)
	var gold: int = trial.gold
	check(gold == 1445 and not trial.sell_item(0) and trial.gold == gold, "no free phase boots to sell")
	click(Vector2(130,615))
	check(not lab.rogue_mode and lab.field.code == "H004" and lab.field.level == trial.level, "inspect reward build")
	lab._action("staff")
	lab._key(KEY_F7)
	check(trial.phase == "reward" and not trial.reward_claimed and trial.reward_offers == offers, "keep reward choices")
	check(trial.gold == gold and fight.hero_items.is_empty() and not fight.scepter, "lab gear does not enter shop")
	await snapshot("rogue_return_reward")
	click(Vector2(1198,249))
	check(trial.reward_claimed and fight.hero_items == ["boots"] and trial.gold == gold, "claim free boots")
	await snapshot("rogue_discount")
	click(Vector2(1198,438))
	check(fight.hero_items == ["phase"] and trial.gold == gold - 900, "pay difference to upgrade boots")
	check(not trial.buy_item("phase") and trial.gold == gold - 900, "insufficient gold for another pair")
	lab._key(KEY_F6)
	await check_gear_catalog("reward_gear")
	lab.inspect_rogue_in_lab()
	check(not lab.rogue_mode and lab.field.hero_items == ["phase"], "export purchased gear to training lab")
	lab._key(KEY_F6)
	await snapshot("lab_gear_edit")
	click(Vector2(956,190))
	check(lab.field.hero_items.is_empty(), "clear copied training build")
	lab._key(KEY_F7)
	check(trial.reward_claimed and not trial.claim_reward(1), "inspection does not reopen reward")
	check(fight.hero_items == ["phase"] and trial.gold == gold - 900, "training edits leave paid item intact")
	trial.next_stage()
	var use := InputEventKey.new()
	use.pressed = true
	use.alt_pressed = true
	use.keycode = KEY_1
	lab._input(use)
	check(fight.has(fight.hero, "相位移动") and trial.total_item_uses == 1, "Alt+1 activates purchased phase boots")
	clear_stage()
	await snapshot("rogue_sell")
	var balance: int = trial.gold
	click(Vector2(87,438))
	check(fight.hero_items.is_empty() and trial.gold == balance + 675, "sell paid phase boots for half price")
	check(not trial.sell_item(0) and trial.gold == balance + 675, "empty slot cannot refund twice")
	check(trial.buy_item("boots") and trial.gold == balance + 675 - 450, "normal shop purchase")


func check_paused_encounter() -> void:
	var trial = lab.rogue_run
	var fight = trial.field
	trial.next_stage()
	trial.step(90)
	lab._key(KEY_SPACE)
	await snapshot("rogue_paused")
	var enemies: Array = lab.Enemies.living_enemies(fight)
	check(trial.stage == 2 and enemies.size() == 3, "third encounter")
	var before := [fight.generation, fight.ticks, fight.hero.hp, fight.hero.mp, fight.hero.pos, fight.random.state, trial.gold]
	lab.classic = false
	lab.stage.locked = enemies.back()
	for k in [KEY_F5, KEY_TAB, KEY_DOWN, KEY_UP, KEY_SLASH, KEY_F2, KEY_F3]:
		lab._key(k)
		check(not lab.modal.visible and not lab.search_box.has_focus(), "training input blocked: " + OS.get_keycode_string(k))
	var foe_key := InputEventKey.new()
	foe_key.pressed = true
	foe_key.keycode = KEY_1
	foe_key.shift_pressed = true
	lab._input(foe_key)
	click(Vector2(1194,102))
	await snapshot("rogue_learn")
	check(lab.modal.visible and lab.modal.view == "learn", "inspect automatic skill build")
	click(Vector2(490,205))
	click(Vector2(344,564))
	check(not fight.manual and fight.encounter_mode, "skill inspection cannot rebuild encounter")
	lab._key(KEY_F7)
	check(not lab.modal.visible, "close trial panel on switch")
	lab.sample(1,false)
	lab._key(KEY_F7)
	await snapshot("rogue_resumed")
	check(fight.paused and fight.encounter_mode and fight.opponent == null, "F7 preserves pause and enemy AI")
	check(not lab.classic and lab.stage.game == fight and is_same(lab.stage.locked, enemies.back()), "restore key layout and selected enemy")
	click(Vector2(1150,466))
	check(not lab.rogue_mode and lab.field.code == "H004" and lab.field.hero_items == ["boots"], "combat review button copies build")
	lab.sample(0,true)
	lab._key(KEY_F7)
	check(before == [fight.generation, fight.ticks, fight.hero.hp, fight.hero.mp, fight.hero.pos, fight.random.state, trial.gold], "third stage stays frozen")
	check(fight.paused and lab.Enemies.living_enemies(fight) == enemies and fight.hero_items == ["boots"], "third stage foes and items survive review")
	lab._key(KEY_SPACE)
	trial.step(1)
	check(fight.ticks == before[1] + 1 and trial.phase == "combat", "resume exact next tick")
	await snapshot("rogue_running")
	click(Vector2(132,664))
	check(trial.phase == "draft" and trial.gold == 625 and fight.hero.items.is_empty(), "new draft clears previous equipment")
	var draft: Array = trial.draft_choices.duplicate()
	await snapshot("rogue_new_draft")
	click(Vector2(350,27))
	check(not lab.rogue_mode and lab.field == lab.lab_field and lab.field.state.has("trial"), "top tab restores training sample")
	await snapshot("lab_restored")
	click(Vector2(451,28))
	check(lab.rogue_mode and trial.phase == "draft" and trial.draft_choices == draft, "top tab keeps draft")
	lab._key(KEY_F1)
	await snapshot("rogue_help")
	lab._key(KEY_ESCAPE)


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
	await check_rogue_switches()
	print("UI: selection, inputs, targets, levels, all hero cards, map dialog, rogue flow, failures=",failures)
	lab.queue_free()
	await process_frame
	quit(1 if failures else 0)
