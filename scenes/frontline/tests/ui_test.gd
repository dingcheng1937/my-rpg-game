extends SceneTree
## Runs on a real viewport or headless. Use -- --capture=<folder> to keep rendered frames.
const Game = preload("res://scenes/frontline/main.tscn")
const Shop = preload("res://scenes/frontline/shop.gd")
var game
var folder := ""
var checks := 0
var errors := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): folder = arg.trim_prefix("--capture=")
	call_deferred("_run")

func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(text)

func _key(code: Key, ctrl := false) -> void:
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = code
	ev.ctrl_pressed = ctrl
	root.push_input(ev,true)

func _click(pos: Vector2, right := false) -> void:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	ev.position = pos
	root.push_input(ev,true)

func _frame(label := "") -> void:
	game._refresh(1.0/60.0)
	for i in 2: await process_frame
	if folder != "" and label != "":
		await RenderingServer.frame_post_draw
		var result := root.get_texture().get_image().save_png(folder.path_join(label+".png"))
		_check(result == OK,"Screenshot "+label)

func _advance(frames: int) -> void:
	for i in frames:
		game._process(1.0/60)
		if game.fx.is_processing(): game.fx._process(1.0/60)

func _shop_tabs() -> void:
	var strength: int = game.sim.hero.strength
	_key(KEY_P)
	await _frame()
	_click(Vector2(286,136))
	_key(KEY_2)
	_check(game.sim.inventory==[19] and game.sim.hero.strength==strength+3,"Attribute page buys the second component and updates strength")
	_key(KEY_F2)
	_key(KEY_F3)
	_check(not game.classic and not game.quick,"Shopping does not remap combat keys")
	await _frame()
	_click(Vector2(645,410))
	await _frame("attributes")
	_check(game.hud.shop_panel.selected==26,"Inspect the intelligence item on the second page")
	_click(Vector2(165,136))
	_check(game.hud.shop_panel.quick_item(0)==0,"Return to the original number shortcuts")
	var panel = game.hud.shop_panel
	_click(Vector2(105,188))
	await _frame("scepter")
	_check(panel.selected == Shop.SCEPTER,"Browse spell items")
	_click(Vector2(830,337))
	await _frame()
	_check(panel.selected == 31 and panel.show_upgrades and panel.links.has(Shop.SCEPTER),"Drill into a component and see its upgrades")
	_click(Vector2(1160,171))
	await _frame()
	_check(panel.selected == Shop.SCEPTER and not panel.show_upgrades,"Go back to the parent recipe")
	_click(Vector2(395,149))
	_key(KEY_RIGHT)
	_check(panel.page==1 and panel.quick_item(0)==panel.listing[12],"Material pagination updates shortcut mappings")
	await _frame("materials")
	_key(KEY_LEFT)
	_check(panel.page==0,"Previous catalog page")
	_key(KEY_F,true)
	_check(game.hud.search.has_focus(),"Ctrl+F enters the native search control")
	game.hud.search.text="神杖"
	game.hud.search.text_changed.emit("神杖")
	_key(KEY_P)
	_check(game.overlay=="shop" and panel.listing.has(Shop.SCEPTER),"Search spans categories and consumes normal hotkeys")
	_key(KEY_ENTER)
	_click(Vector2(382,187))
	await _frame()
	_check(panel.selected in Shop.TREADS and panel.query=="","Choosing a category clears search")
	_click(Vector2(1100,291))
	await _frame("branches")
	_check(panel.branch==1,"Cycle alternative boot recipes")
	game.sim.coins=3000
	var craft: int = Shop.quote(game.sim.inventory,panel.selected,panel.branch).craft
	_click(Vector2(1010,510))
	_check(game.sim.inventory.has(craft),"Purchase exactly the chosen branch")
	_key(KEY_P)
	await _frame()

func _live_shop() -> void:
	_click(Vector2(880,505))
	_key(KEY_LEFT)
	game.sim.coins=6000
	_key(KEY_P)
	await _frame()
	_click(Vector2(520,150))
	await _frame()
	_click(Vector2(144,239),true)
	_check(game.sim.inventory==[Shop.BKB],"Right-click purchases a catalog item")
	_key(KEY_P)
	_key(KEY_SPACE)
	_key(KEY_1)
	_check(game.sim.hero.immune>0 and game.sim.hero.bkb_left>0,"Slot shortcut activates spell immunity")
	game.sim.hero.pos=Vector2(380,416)
	game.sim.coins=5000
	_key(KEY_P)
	await _frame()
	_click(Vector2(105,187))
	_key(KEY_1)
	_advance(40)
	await _frame("stash")
	_check(game.sim.stash==[Shop.SCEPTER] and game.sim.inventory==[Shop.BKB],"Remote purchases are quoted and stored independently")
	_check(game.sim.clock>0.6,"The battle continues behind the shop")
	_key(KEY_SPACE)
	var clock: float = game.sim.clock
	_advance(20)
	_check(game.overlay=="pause" and game.sim.clock==clock and not game.hud.search.visible,"Space pauses from the shop and hides search")
	_key(KEY_ESCAPE)
	game.sim.hero.pos=game.Battle.BASE
	_advance(2)
	_check(game.sim.stash.is_empty() and game.sim.inventory.has(Shop.SCEPTER),"Fountain delivers stored equipment")
	game.sim.coins=3000
	game.sim._damage(game.sim.rival,game.sim.hero,99999)
	game.cursor=Vector2(640,174)
	await _frame("buyback")
	_check(game.sim.respawn_left>0 and game.hud.action_at(game.cursor)==["buyback",-1],"Death opens the buyback control")
	_key(KEY_V)
	_check(game.sim.hero.hp>0 and game.sim.buyback_left>0,"V buys back and starts the cooldown")
	game.sim.coins=5000
	_key(KEY_P)
	game.hud.search.text="仙桃"
	game.hud.search.text_changed.emit("仙桃")
	await _frame("special")
	_check(game.hud.shop_panel.selected==Shop.GREATER_PEACH and game.hud.action_at(Vector2(1020,509)).is_empty(),"Special recipe displays six components without a buy button")
	_key(KEY_1)
	_check(game.sim.inventory.size()==2,"Special recipes cannot be acquired via shortcut")
	game.hud.search.text="飞羽信使徽章"
	game.hud.search.text_changed.emit("飞羽信使徽章")
	_key(KEY_1)
	_key(KEY_P)
	_key(KEY_3)
	_check(game.sim.hero.courier==2 and game.sim.inventory.size()==2,"Activate the flying courier with an inventory shortcut")
	game.sim.buy(Shop.TREADS[0],0)
	await _frame()
	_click(Vector2(1036,661))
	_check(game.sim.inventory[2]==Shop.TREADS[1],"Click equipped boots to change their primary attribute")
	game.sim.hero.pos=Vector2(480,406)
	game.sim.buy(1)
	_advance(135)
	game.cursor=Vector2(785,276)
	await _frame("courier")
	_check(game.sim.hero.delivery_left>0 and game.sim.stash==[1],"Courier countdown and parcel are active")
	_advance(233)
	_check(game.sim.stash.is_empty() and game.sim.inventory.has(1),"Flying courier completes delivery on the lane")

func _classic_controls() -> void:
	_key(KEY_SPACE)
	await _frame()
	_click(Vector2(880,506))
	await _frame()
	_click(Vector2(450,455))
	_click(Vector2(812,455))
	_check(game.classic and not game.quick,"Click the two opening controls")
	game.sim.hero.level=6
	game.sim.hero.points=4
	for code in [KEY_Q,KEY_W,KEY_E,KEY_R]: _key(code,true)
	_check(game.sim.hero.ranks==[1,1,1,1],"Training keys remain Ctrl+QWER with traditional casting")
	_key(KEY_SPACE)
	_advance(1)
	game.cursor=Vector2(454,610)
	await _frame()
	_check(game.hud.tip_title.contains("D") and game.hud.cast_labels==PackedStringArray(["D","T","F","G"]),"Traditional mage HUD agrees with the controls")
	_key(KEY_T)
	_check(game.aiming==1,"T targets the ground")
	_key(KEY_F)
	_check(game.aiming==-1 and game.toast.contains("被动"),"F identifies the passive and cancels targeting")
	_key(KEY_G)
	_check(game.aiming==3,"G selects unit targeting")
	_key(KEY_F2)
	_check(not game.classic and game.aiming==-1,"A layout change clears targeting")
	_key(KEY_F2)
	var h: Dictionary = game.sim.hero
	var rival: Dictionary = game.sim.rival
	h.mp=0.0
	_key(KEY_D)
	_check(game.aiming==-1 and game.toast.contains("法力"),"A dry cast reports insufficient mana before targeting")
	h.mp=h.max_mp
	h.pos=Vector2(510,405)
	rival.pos=Vector2(760,405)
	rival.level=6
	rival.points=1
	game.sim.learn_for(rival,0)
	_key(KEY_D)
	_click(game.sim.center(rival))
	game.sim.try_cast(rival,2,game.sim.center(h))
	_advance(6)
	game.cursor=Vector2(750,21)
	await _frame("duel")
	_check(h.cast_slot==0 and rival.cast_slot==2 and game.hud._watching_rival(),"Both cast windows are visible in vision")
	game.cursor=Vector2(45,635)
	await _frame()
	_check(game.hud.tip.contains("攻击前摇") and game.hud.tip_title.contains("智力英雄"),"Portrait explains last-hit timing and primary attribute")
	_key(KEY_F1)
	await _frame("classic")
	_click(Vector2(880,506))
	_key(KEY_RIGHT)
	_check(game.classic and game.sim.hero_id=="wind_hunter","Keep the traditional preference when changing heroes")
	game.sim.hero.level=6
	game.sim.hero.points=4
	for code in [KEY_Q,KEY_W,KEY_E,KEY_R]: _key(code,true)
	_key(KEY_SPACE)
	_advance(1)
	_key(KEY_C)
	_check(not game.quick and game.sim.hero.cast_slot==2,"Traditional C casts far without toggling quick cast")
	_key(KEY_S)
	_key(KEY_X)
	_check(game.sim.hero.cast_slot==1,"X casts at the middle distance")
	_key(KEY_S)
	_key(KEY_Z)
	_check(game.sim.hero.cast_slot==0,"Z casts at the near distance")
	_key(KEY_S)
	_key(KEY_F3)
	_check(game.quick,"F3 is available even when C is a cast key")
	game.sim._gain_plumes(game.sim.hero,9)
	game.sim.hero.pos=Vector2(489,353)
	game.cursor=Vector2(705,611)
	await _frame()
	await _frame("plumes")
	_check(game.hud.tip.contains("羽刃 4 道"),"Odd charge count previews complete pairs only")
	_key(KEY_R)
	_check(game.sim.hero.cast_slot==3 and game.hud.cast_labels==PackedStringArray(["Z","X","C","R"]),"Traditional hunter ultimate")
	rival=game.sim.rival
	rival.level=6
	rival.points=1
	game.sim.learn_for(rival,1)
	rival.pos=Vector2(660,353)
	game.sim.try_cast(rival,1,game.sim.center(game.sim.hero))
	_advance(14)
	game.cursor=Vector2(926,238)
	await _frame("warning")
	_check(rival.cast_slot==1 and rival.cast_left>0 and rival.seen,"The visible enemy's ground stun has a warning period")
	_key(KEY_F1)
	await _frame()
	_click(Vector2(380,510))
	_click(Vector2(560,510))
	_check(not game.classic and not game.quick and game.overlay=="pause","Both help controls leave the match paused")

func _run() -> void:
	if folder != "":
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
	game = Game.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.muted = true
	await _frame("ready")
	_check(game.sim.phase == "ready" and not game.quick and not game.classic, "Ready on boot, default QWER and manual targeting")
	_check(game.sim.coins==625 and game.sim.next_wave==30 and game.Battle.siege_wave(7) and not game.Battle.siege_wave(6),"Starting gold, wave countdown and first siege schedule")
	await _shop_tabs()
	_click(Vector2(880,513))
	_check(game.sim.hero_id == "wind_hunter", "Select ranger by mouse")
	_key(KEY_W,true)
	_key(KEY_P)
	_key(KEY_1)
	_key(KEY_P)
	_check(game.sim.inventory==[0] and game.sim.hero.ranks[1]==1, "Prepare a starting item and passive before entering the lane")
	_key(KEY_LEFT)
	_check(game.sim.hero_id == "ninja_mage" and game.sim.inventory.is_empty(), "Select mage by keyboard and reset gear")
	game.cursor = Vector2(516,682)
	await _frame()
	_check(game.hud.tip.contains("基础伤害") and game.hud.tip_title.contains("Ctrl + Q"),"Talent tooltip shows damage progression and hotkey")
	_click(Vector2(615,512))
	_check(game.sim.phase == "fight","Start from the main action")
	_advance(1)
	game.cursor = Vector2(772,24)
	await _frame("start")
	_check(not game.hud._watching_rival() and not game.sim.rival.seen,"Unseen rival equipment is private")
	_key(KEY_R,true)
	_check(game.sim.hero.points == 1 and game.sim.hero.ranks[3] == 0, "Cannot learn ultimate at level one")
	_click(Vector2(550,682))
	_check(game.sim.hero.ranks[0]==1 and game.sim.hero.points==0,"Learn from first talent button")
	var goal: Vector2 = game.sim.hero.pos + Vector2(120,0)
	_click(goal,true)
	_advance(90)
	_check(game.sim.hero.pos.distance_to(goal)<4, "Right-click movement")
	_key(KEY_Q)
	_check(game.aiming==0,"Manual aim mode")
	game.cursor=Vector2(665,344)
	await _frame("aim")
	_click(Vector2(490,243),true)
	_check(game.aiming==-1,"Cancel aim")
	_key(KEY_Q)
	_click(goal+Vector2(160,-21))
	_advance(5)
	_check(game.sim.hero.cast_slot==0 and game.sim.cooldowns[0]==0,"Preview the pre-release window")
	_key(KEY_S)
	_check(game.sim.hero.cast_slot<0 and game.sim.cooldowns[0]==0,"Stop before release")
	_click(Vector2(514,405),true)
	_advance(145)
	await _frame()
	_click(Vector2(454,618))
	_check(game.aiming == 0, "Select Q from HUD")
	_click(Vector2(721,372))
	_advance(48)
	_check(game.sim.cooldowns[0] > 0 and game.aiming < 0,"Aim and release Q")
	await _frame("battle")
	_key(KEY_F1)
	var clock: float = game.sim.clock
	_advance(10)
	_check(game.overlay == "pause" and clock == game.sim.clock,"Help pauses play")
	await _frame("help")
	_key(KEY_ESCAPE)
	_key(KEY_B)
	_check(game.sim.recall_left>0,"Recall")
	_key(KEY_A)
	_click(Vector2(790,476))
	_check(game.sim.recall_left==0,"Cancel recall with an order")
	_key(KEY_SPACE)
	await _frame()
	_click(Vector2(820,506))
	await _frame()
	_check(game.sim.phase=="ready" and game.sim.clock==0,"Reset from pause")
	_key(KEY_RIGHT)
	_key(KEY_Q,true)
	_key(KEY_SPACE)
	_check(game.sim.rank(game.sim.hero,2)==1 and game.sim.hero.points==0,"Ctrl+Q teaches all three distances")
	game.cursor=Vector2(638,610)
	await _frame()
	_check(game.hud.tip.contains("700") and game.hud.tip.contains("0.67"), "Distance tooltip uses world units and real cast time")
	game.cursor=Vector2(611,689)
	await _frame()
	_check(game.hud.tip.contains("蓄羽上限"), "Passive tooltip shows growth")
	_key(KEY_W)
	_advance(48)
	_check(game.sim.cooldowns[1]>0 and game.sim.cooldowns[0]==0 and game.aiming<0,"Face cast releases without a target")
	game.sim.hero.level=2
	game.sim.hero.points=1
	_key(KEY_W,true)
	_check(game.sim.hero.ranks==[1,1,0,0],"Ctrl+W learns a passive separately")
	_key(KEY_C)
	_check(game.quick, "Optional quick cast")
	game.sim.coins=150
	_key(KEY_P)
	await _frame()
	_click(Vector2(180,239))
	await _frame()
	_click(Vector2(1010,501))
	_check(game.sim.coins==45 and game.sim.inventory==[0],"Inspect and buy item by click")
	_key(KEY_2)
	_check(game.sim.inventory.size()==1,"Reject purchase with insufficient funds")
	await _frame()
	_click(Vector2(156,633))
	await _frame()
	_click(Vector2(1050,615))
	_check(game.sim.inventory.is_empty() and game.sim.coins==97,"Sell the selected inventory slot")
	game.sim.coins=555
	_key(KEY_1)
	_click(Vector2(180,471))
	_advance(120)
	await _frame("shop")
	var funds: int = game.sim.coins
	_click(Vector2(1010,501))
	_check(game.sim.inventory==[9] and game.sim.coins==funds-345,"Buy missing parts from the recipe panel")
	_key(KEY_P)
	_check(game.overlay=="","Return to the lane")
	for unit in game.sim.units:
		if unit.team != 0 or unit.kind != "melee": continue
		unit.hp = 1
		_key(KEY_A)
		_click(game.sim.center(unit))
		_check(game.sim.attack_target == unit.id, "A and left click target a denyable ally")
		break
	game.sim._damage(game.sim.hero,game.sim.towers[1],99999)
	game.sim._damage(game.sim.hero,game.sim.cores[1],99999)
	await _frame()
	_check(game.sim.phase=="victory","Victory overlay")
	_key(KEY_SPACE)
	_check(game.sim.phase=="ready" and game.sim.inventory.is_empty(),"Clean rematch")
	_key(KEY_LEFT)
	_key(KEY_W,true)
	_key(KEY_SPACE)
	var seal := Vector2(522,380)
	game.cursor = seal
	_key(KEY_W)
	_advance(20)
	var hero: Dictionary = game.sim.hero
	_check(hero.cast_slot==1 and hero.cast_left<0 and hero.cast_pos==seal, "Quick ground cast keeps the clicked point outside range")
	_check(game.sim.cooldowns[1]==0 and hero.mp==hero.max_mp, "Walking into range spends nothing")
	_key(KEY_S)
	_check(hero.cast_slot<0, "Stop cancels the approach")
	game.cursor = seal
	_key(KEY_W)
	_advance(152)
	_check(game.sim.cooldowns[1]>0 and hero.mp<hero.max_mp,"Automatic approach releases after windup")
	await _classic_controls()
	await _live_shop()
	print("Frontline UI: %d checks, %d failures" % [checks,errors])
	game.queue_free()
	await process_frame
	quit(1 if errors else 0)
