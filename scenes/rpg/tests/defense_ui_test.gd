extends SceneTree
## Use the same hotkeys and hit boxes as the exported scene. Stage a few combat
## states to isolate input behavior from progression and balance changes.
const Scene = preload("res://scenes/rpg/tactics/journey.tscn")
const DT := 1.0/60.0
var game
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	game = Scene.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	_entry()
	await _orders()
	await _shop()
	await _items()
	await _supply()
	await _endings()
	game.queue_free()
	await process_frame
	print("RPG defense UI: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label)


func _key(code: Key, ctrl := false) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		e.ctrl_pressed = ctrl
		game._input(e)


func _click(point: Vector2, right := false) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.pressed = down
		e.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
		game._input(e)


func _at(point: Vector2) -> bool:
	return (point+game.field.position).distance_to(game.VIEW.get_center()) < 2


func _entry() -> void:
	_check(game.battle.mode=="journey","journey remains default")
	_key(KEY_MINUS)
	_click(game.hud._tab(4).get_center())
	var b = game.battle
	_check(b.mode=="defense" and b.party.size()==3,"F5 tab selects fixed squad")
	_key(KEY_PLUS)
	_click(game.hud.LESS.get_center())
	_check(b==game.battle and b.party.size()==3,"size controls never restart defense")
	_key(KEY_G)
	_check(_at(b.near_pos),"G shows first camp")
	_click(game.hud.FAR.get_center())
	_check(_at(b.far_pos),"scout far camp")
	_click(game.hud.ALERT.get_center())
	_check(_at(b.fire_pos) and b.order_log.is_empty(),"alarm pans without issuing orders")
	var area: Rect2 = game.hud.map_region(b)
	var pin: Vector2 = game.hud._map_pos(area,b.near_pos)+game.hud.PIN
	_click(pin)
	_check(_at(b.near_pos),"raised minimap pin centers destination")
	_click(pin,true)
	_check(b.hero.goal==b.near_pos,"right click on pin moves to true location")
	_key(KEY_B)
	_check(_at(b.fire_pos) and b.hero.goal==b.near_pos,"B preserves the move")
	_key(KEY_F4)
	_check(game.battle.mode=="journey","return to F4")
	_key(KEY_F5)
	_check(game.battle.mode=="defense" and game.battle.order_log.is_empty(),"hotkey starts fresh")
	_key(KEY_P)
	_key(KEY_N)
	_check(game.battle.wave==0,"no early waves during tactical pause")
	_key(KEY_P)
	_key(KEY_E)
	_key(KEY_N)
	_check(game.battle.wave==0,"shop captures N")
	_key(KEY_ESCAPE)
	_key(KEY_N)
	_key(KEY_N)
	_check(game.battle.wave==1,"N starts exactly one wave")
	_key(KEY_R)


func _orders() -> void:
	var b = game.battle
	_key(KEY_A,true)
	_key(KEY_P)
	_key(KEY_E)
	_check(game.journey_dialog=="" and game.tactical_pause,"P does not allow purchases")
	_click(game.hud._slot(1).get_center())
	_check(game.aim_slot==1,"W tile starts personal aim")
	var p: Vector2 = b.fire_pos+Vector2.RIGHT*65
	game.cursor = p+game.field.position
	game._render(0.0)
	await process_frame
	_click(game.cursor)
	_check(game.plans_for(0).size()==1 and game.plans_for(1).is_empty() and game.plans_for(2).is_empty(),"only guard receives W")
	_key(KEY_TAB)
	_key(KEY_W)
	_key(KEY_TAB)
	_check(game.aim_slot==-1 and b.hero.party_index==2,"switching cancels W aim")
	_key(KEY_W)
	_click(b.hero.pos+Vector2.RIGHT*90+game.field.position)
	_check(game.plans_for(2).size()==1 and game.plans_for(0).size()==1,"separate paused W commands")
	_click(game.hud.ALERT.get_center())
	_check(b.hero.party_index==2 and game.selected.size()==3,"alarm preserves selection")
	game._process(1.0)
	_check(not b.party[0].guarding and b.clock==0,"pause freezes W")
	await process_frame
	_key(KEY_P)
	game._process(0.9)
	_check(b.party[0].guarding and b.party[0].guard_pos==p and b.party[2].fired==1,"paused abilities execute on original owners")
	_key(KEY_ESCAPE)
	_check(game.paused,"defense help")
	await process_frame
	_key(KEY_ESCAPE)
	_key(KEY_R)
	_check(not game.battle.hero.guarding and game.battle.clock==0,"restart clears defense orders")


func _shop() -> void:
	var b = game.battle
	var hud = game.hud
	var e = b.economy
	_key(KEY_E)
	_check(game.journey_dialog=="shop","shop opens")
	_click(hud._offer(0).get_center())
	_key(KEY_ENTER)
	_key(KEY_R)
	_click(hud._tab(0).get_center())
	game._process(2.0)
	_check(game.battle==b and b.clock==0 and e.gold==1200 and e.acquired.is_empty(),"no input leaks through unaffordable offer")
	_click(hud.CLOSE.get_center())
	b.near_cleared = true
	e.gold = 5200
	_click(hud.SHOP.get_center())
	_click(hud._recipient(2,3).get_center())
	_click(hud._offer(4).get_center())
	_check(game.shop_owner==2 and e.mail_owner==-1 and b.hero.party_index==0,"select recipient separately")
	_click(hud.ACCEPT.get_center())
	_check(e.mail_owner==2 and b.party[2].build.gear.has(42),"mail to chosen owner")
	_key(KEY_E)
	_key(KEY_3)
	_click(hud._offer(1).get_center())
	_check(game.shop_choice==107 and e.price(b,2,107)==1750,"component discount")
	await process_frame
	_key(KEY_ESCAPE)
	_check(e.gold==5200 and b.party[2].build.gear.has(42),"cancel keeps worn mail")
	_key(KEY_E)
	_key(KEY_3)
	_click(hud._offer(1).get_center())
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_check(e.gold==3450 and not b.party[2].build.gear.has(42) and e.acquired.size()==1,"confirm consumes once")
	_key(KEY_E)
	_key(KEY_3)
	_click(hud._offer(0).get_center())
	_click(hud.ACCEPT.get_center())
	_check(e.item_id(b.party[2],1)==169 and e.gold==1200,"second active occupies C")
	_check(game.journey_dialog=="" and b.hero.party_index==0,"purchases preserve control")


func _items() -> void:
	var b = game.battle
	var mage: Dictionary = b.party[2]
	mage.hp -= 100
	_key(KEY_A,true)
	_key(KEY_TAB)
	_key(KEY_TAB)
	_key(KEY_P)
	_key(KEY_X)
	_check(game.aim_slot==-1 and game.plans_for(2).size()==1 and game.plans_for(0).is_empty(),"instant group heal queued only by owner")
	_key(KEY_TAB)
	_key(KEY_P)
	game._process(DT)
	_check(mage.hp==mage.max_hp and b.economy.acquired[0].uses==1,"queued X works after switching")
	_click(game.hud._member(2,3).get_center())
	_key(KEY_C)
	var p: Vector2 = mage.pos
	var dest := p+Vector2.RIGHT*125
	_check(game.aim_slot==3,"C targets")
	_click(dest+game.field.position,true)
	_check(game.aim_slot==-1 and mage.pos==p,"right click cancels item aim")
	_click(game.hud._slot(4).get_center())
	game.cursor = dest+game.field.position
	game._render(0.0)
	await process_frame
	_click(game.cursor)
	_check(mage.pos.x>p.x+150 and b.economy.acquired[1].uses==1,"C tile pushes the caster")
	_key(KEY_R)
	b = game.battle
	b.economy.gold = 6000
	b.economy.buy(b,0,98)
	b.economy.buy(b,0,104)
	var foe: Dictionary = b.enemies.front()
	foe.pos = b.hero.pos+Vector2.RIGHT*100
	foe.ward = 6
	_key(KEY_X)
	_click(foe.pos+game.field.position)
	_check(foe.ward==0 and b.economy.acquired[0].uses==1,"item targets enemy id")
	_key(KEY_C)
	_click(foe.pos+game.field.position)
	_check(foe.cyclone_left>0,"cyclone targets enemy")
	game._render(0.0)
	await process_frame


func _supply() -> void:
	_key(KEY_R)
	var b = game.battle
	var e = b.economy
	b.party[1].hp = 0
	b.party[0].potions = 1
	game._process(DT)
	_key(KEY_F)
	_key(KEY_2)
	_check(game.journey_dialog=="supply" and game.shop_owner==1 and b.party[1].dead,"select casualty")
	await process_frame
	_click(game.hud.MAP.get_center(),true)
	_check(game.journey_dialog=="" and e.gold==1200 and b.party[1].dead,"right click cancels revival")
	_click(game.hud.SUPPLY.get_center())
	_click(game.hud._recipient(1,3).get_center())
	_key(KEY_ENTER)
	_check(not b.party[1].dead and e.gold==800 and e.revives==1 and b.party[1].deaths==1,"revive keeps death count")
	_key(KEY_F)
	_click(game.hud.ACCEPT.get_center())
	_check(e.gold==400 and e.rests==2 and b.party[0].potions==2,"resupply only selected member")


func _endings() -> void:
	var b = game.battle
	_key(KEY_T)
	_check(b.boss.is_empty(),"no premature summon")
	b.near_cleared = true
	b.far_cleared = true
	b.wave = b.EARLY_BOSS_WAVE
	_click(game.hud.BOSS.get_center())
	_check(not b.boss.is_empty() and b.boss.pos==b.boss_pos,"summon at red flag")
	b.base_hp = 0
	game._process(DT)
	_check(b.phase=="lost" and b.loss_reason=="据点陷落","defeat on breach")
	await process_frame
	_click(game.hud.RETRY.get_center())
	b = game.battle
	_check(b.base_hp==b.BASE_HP and b.economy.gold==1200 and b.wave==0,"retry resets the run")
	b.near_cleared = true
	b.far_cleared = true
	b.wave = b.EARLY_BOSS_WAVE
	_key(KEY_T)
	_check(not b.boss.is_empty(),"keyboard summon")
	b.economy.gold = 6000
	b.economy.buy(b,0,98)
	b.economy.buy(b,1,104)
	b.hero.pos = b.boss_pos
	b.strike(b.hero,b.boss,100000.0,"pure")
	game._process(DT)
	_check(b.phase=="won" and b.economy.acquired.size()==2,"victory with two acquisitions")
	await process_frame
	_key(KEY_R)
	for h in game.battle.party: h.hp = 0
	game._process(DT)
	_check(game.battle.loss_reason=="小队全员阵亡","party wipe has separate reason")
	await process_frame
	_key(KEY_F1)
	_check(game.battle.mode=="practice","leave result via F1")
