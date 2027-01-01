extends SceneTree
## The exported scene is the test fixture. Route clicks through hit testing,
## down/up through _input, and progression through the shared battle clock.
const Scene = preload("res://scenes/rpg/survival/survival.tscn")
const Book = preload("res://scenes/hunt/skill_book.gd")
var game
var checks := 0
var failures := 0
var path: String


func _check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label)


func _spawn(expedition := false) -> void:
	game = Scene.instantiate()
	# These scenarios explicitly exercise the two original presets.
	game.departure_roles.assign(game.Survival.EXPEDITION if expedition else game.Survival.WOODLAND)
	game.record_path = path
	game.seed_override = 18
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)


func _initialize() -> void:
	await process_frame
	path = "user://survival-ui-%d.cfg" % Time.get_ticks_usec()
	_spawn()
	for test in [_entry,_tactical,_camera,_sight,_targeting,_travel,_opening,_sockets,_aim_items,_forge,_outcome]:
		_check(test.call()==true,test.get_method()+" completed")
	game.queue_free()
	await process_frame
	_spawn()
	_check(game.unlocked and game.best==252 and not game.seal,"read back separate profile after restart")
	_click(game.hud.ALT)
	_key(KEY_ENTER)
	var mage = game.battle.party[2].build
	_check(mage.known=={Book.SEAL:1} and mage.slots[0]==Book.SEAL,"alternate start replaces, never adds")
	game.seed_override = -1
	game.start_run("survival",3)
	var first: int = game.battle.seed_used
	game.start_run("survival",3)
	_check(game.battle.seed_used!=first and game.battle.party[2].build.known=={Book.SEAL:1},"normal restart rerolls map")
	_bindings()
	game.queue_free()
	await process_frame
	_spawn()
	_check(game.bindings.label(0)=="U" and game.bindings.label(4)=="N7" and not game.bindings.edge_enabled,"saved combat controls reload")
	_check(game.best==252 and game.unlocked,"key settings preserve existing unlocks and score")
	game.queue_free()
	await process_frame
	print("Survival UI: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _bindings() -> void:
	_key(KEY_ENTER)
	_key(KEY_ESCAPE)
	_click(game.hud.BINDINGS)
	var keys = game.bindings
	_check(game.panel=="bindings","settings in help")
	_click(keys.CLASSIC_BUTTON)
	_click(keys._button(0))
	_key(KEY_A)
	_check(not keys.message.is_empty() and keys.capture==0 and not game.attack_aim,"reserve attack command")
	_key(KEY_KP_7)
	_check(keys.capture==0 and keys.label(0)=="Q","no duplicate bindings")
	_key(KEY_U)
	_click(keys.EDGE)
	_check(keys.label(0)=="U" and game.gear.gear_keys[0]=="N7","ability and keypad labels")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	var before: Vector2 = game.field.position
	game.cursor = Vector2(0,320)
	game._process(0.1)
	_check(game.field.position==before,"disable edge scrolling")
	_key(KEY_Q)
	_check(game.aim_slot<0,"old key unbound")
	_key(KEY_U)
	_check(game.aim_slot==0,"custom ability key targets")
	_key(KEY_ESCAPE)
	game.battle.hero.build.claim(104,0)
	_key(KEY_KP_7)
	_check(game.aim_slot==4 and not game.groups.has(7),"classic item key does not recall group")
	_key(KEY_ESCAPE)
	_key(KEY_7,true)
	_check(game.groups.has(7),"number row remains a group shortcut")


func _send(event: InputEvent) -> void:
	game._input(event)


func _key(code: Key, ctrl := false, shift := false) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		e.ctrl_pressed = ctrl
		e.shift_pressed = shift
		_send(e)


func _click(rect, right := false, shift := false) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = rect.get_center() if rect is Rect2 else rect
		event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
		event.pressed = down
		event.shift_pressed = shift
		_send(event)


func _entry() -> bool:
	var b = game.battle
	_check(game.panel=="start" and b.mode=="survival" and b.seed_used==18,"independent entry")
	_key(KEY_TAB)
	_click(Vector2(700,400),true)
	game._process(1.0)
	_check(not game.seal and b.order_log.is_empty() and b.clock==0,"lobby protects input and time")
	_click(game.hud.BEGIN)
	_check(game.selected==[0,1,2] and game.panel=="","begin in formation")
	_click(game.hud.GUIDE)
	_key(KEY_R)
	_click(game.hud.ABANDON)
	_check(game.panel=="abandon" and b.clock==0,"restart is confirmed")
	_key(KEY_ESCAPE)
	_click(game.hud.CONTINUE)
	_check(game.panel=="" and game.battle==b,"cancel abandon")
	_click(game.hud.NEXT)
	_check(not game._following,"pan to nearest camp")
	_key(KEY_HOME)
	_check(game._following and b.hero.pos+game.field.position==game.VIEW.get_center(),"restore follow")
	return true


func _tactical() -> bool:
	var b = game.battle
	_key(KEY_P)
	_key(KEY_F1)
	_click(game.hud._member(2,3),false,true)
	_key(KEY_3,true)
	_key(KEY_A,true)
	_check(game.selected==[0,1,2] and game.groups[3]==[0,2],"assign and recall subsets")
	_key(KEY_3)
	_check(game.selected==[0,2],"recall")
	_click(Vector2(665,337),true)
	_click(Vector2(700,400),true,true)
	_check(game.plans_for(0).size()==2 and game.plans_for(2).size()==2 and game.plans_for(1).is_empty(),"formation + append while paused")
	_key(KEY_F2)
	_key(KEY_Q)
	_check(game.aim_slot==0,"prepare arrow")
	_click(Vector2(900,260),true)
	_check(game.aim_slot==-1 and game.plans_for(1).is_empty(),"cancel targeting")
	_click(game.hud._socket(0))
	_click(Vector2(900,250))
	_check(game.plans_for(1).size()==1 and game.plans_for(1).front().get("skill",-1)==Book.ARROW,"paused cast assigned to archer")
	_key(KEY_A,true)
	_key(KEY_TAB)
	game._process(1.2)
	_check(b.clock==0 and b.order_log.is_empty(),"pause freezes all")
	_click(game.hud.PAUSE_RECT)
	game._process(0.5)
	_check(b.clock>0.45 and b.party[1].mp<b.party[1].max_mp and b.party[2].mp==b.party[2].max_mp,"cast paid by archer")
	_check(b.party[0].orders>0 and b.party[2].orders>0,"formation resumes")
	return true


func _camera() -> bool:
	game.start_run("survival",3)
	_key(KEY_ENTER)
	_key(KEY_P)
	var b = game.battle
	var origin: Vector2 = game.field.position
	_check(not game._following,"free camera from departure")
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(1279,310)
	game._input(motion)
	game._process(0.04)
	_check(game.field.position.x<origin.x and b.clock==0,"edge scroll during planning")
	var old: Vector2 = game.field.position
	motion.position = Vector2(711,300)
	game._input(motion)
	_key(KEY_F3)
	game._process(0.04)
	_check(b.hero==b.party[2] and game.field.position==old,"first tap leaves the camera alone")
	_key(KEY_F3)
	_check(b.hero.pos+game.field.position==game.VIEW.get_center() and not game._following,"double tap centers once")
	_key(KEY_HOME)
	_key(KEY_F2)
	old = game.field.position
	game._process(0.04)
	_check(game.field.position==old and not game._following,"selection releases explicit following")
	var mid := InputEventMouseButton.new()
	mid.button_index = MOUSE_BUTTON_MIDDLE
	mid.position = motion.position
	mid.pressed = true
	game._input(mid)
	motion.relative = Vector2(50,-12)
	game._input(motion)
	mid.pressed = false
	game._input(mid)
	_check(game.field.position==old+motion.relative and not game._dragging,"middle drag")
	var map: Rect2 = game.hud.MAP
	_click(map)
	_check(game.field.position==origin,"map click centers without an order")
	_click(map.get_center()+Vector2(22,0),true)
	_check(game.plans_for(1).size()==1 and game.plans_for(1)[0].point.x>b.hero.pos.x,"map right click translates to a world command")
	_key(KEY_ESCAPE)
	old = game.field.position
	game.cursor = Vector2(0,250)
	game._process(0.04)
	_check(game.field.position==old and b.clock==0,"dialog locks camera and orders")
	return true


func _sight() -> bool:
	var b = game.battle
	var area: Rect2 = game.hud.map_region(b)
	var bounds: Rect2 = game.hud._map_sight(b,area)
	_check(not bounds.has_point(b.SPAWN+Vector2(1350,0)),"distant camps can be skipped")
	b.party[0].pos = b.SPAWN-Vector2(1200,0)
	var copy: Dictionary = b.add_companion(b.current(),"illusion",50,15)
	copy.pos = b.SPAWN+Vector2(1200,0)
	var ward := {"item":200,"pos":b.SPAWN+Vector2(0,-1050),"until":b.clock+10}
	b.current().supplies.wards.append(ward)
	b._project_views()
	bounds = game.hud._map_sight(b,area)
	for p in [b.party[0].pos-Vector2(b.Exploration.SIGHT,0),copy.pos+Vector2(b.Exploration.SIGHT,0),ward.pos-Vector2(0,b.Exploration.WARD_SIGHT)]:
		_check(bounds.has_point(p) and b.visible_at(p),"keep the last visible pixel for every kind of observer")
	var unseen: Vector2 = b.SPAWN+Vector2(640,-740)
	_check(bounds.has_point(unseen) and not b.visible_at(unseen),"the space between scouts stays hidden")
	var f = game.field
	f._view = Rect2(0,0,1280,540)
	f._occupied.clear()
	var home := Rect2(550,200,88,22)
	var first: Rect2 = f._place_label(home)
	var second: Rect2 = f._place_label(home)
	var edge: Rect2 = f._place_label(Rect2(-11,-7,88,22))
	_check(first==home and not second.intersects(first) and f._view.encloses(edge),"nearby tags never stack or spill off screen")
	return true


func _targeting() -> bool:
	game.start_run("survival",3)
	_key(KEY_ENTER)
	var b = game.battle
	var h: Dictionary = b.hero
	var point := Vector2(878,380)
	_key(KEY_F1)
	_key(KEY_A)
	_check(game.attack_aim and b.order_log.is_empty(),"A waits for confirmation")
	_click(point,true)
	_check(not game.attack_aim and b.order_log.is_empty(),"right click aborts without moving")
	_key(KEY_A)
	_key(KEY_ESCAPE)
	_check(not game.attack_aim and game.panel=="","escape only clears targeting")
	_click(game.hud.MARCH)
	_click(point)
	_check(h.order=="attack_move" and h.goal==point-game.field.position and game.selected==[0],"attack ground has no selection side effect")
	_check(game.field.marks.size()==1 and game.field.marks[0].point==h.goal and b.clock==0,"immediate visible marker before any combat tick")
	_check(game.toast.is_empty() and game.hud.battle_overlays().front().encloses(game.hud.STOP),"first command dismisses the hint, keeping the command strip clear")
	var foe: Dictionary = b.enemies[0]
	_key(KEY_A)
	_click(foe.pos+game.field.position+Vector2.UP*20)
	_check(h.order=="attack" and h.target_id==foe.id and not game.attack_aim,"A on unit locks that enemy")
	_key(KEY_A,true)
	_click(foe.pos+game.field.position+Vector2.UP*20,true)
	_check(b.party.all(func(unit): return unit.target_id==foe.id) and game.field.marks.filter(func(m): return m.target==foe.id).size()==1,"repeat group focus draws just one target marker")
	_key(KEY_F1)
	_key(KEY_H)
	_check(h.hold and h.order=="idle" and h.target_id<0,"H holds")
	_click(game.hud.STOP)
	_check(not h.hold and h.stopped,"stop button cancels hold")
	var count: int = b.order_log.size()
	_key(KEY_Q)
	_click(game.hud.NEXT)
	_click(game.hud.HOME,true)
	_click(game.hud.HOME,true)
	_check(game.aim_slot<0 and count==b.order_log.size(),"HUD cannot leak casts or right clicks")
	_click(game.hud.HOME)
	_key(KEY_P)
	_key(KEY_A)
	_click(point)
	_click(point+Vector2.DOWN*42,true,true)
	_check(game.plans_for(0).size()==2 and game.plans_for(0)[0].action=="attack_move","queue march and withdrawal")
	game._process(0.5)
	_check(game.field.marks.is_empty() and b.clock==0 and h.stopped,"marker fades on wall time without advancing queued actions")
	return true


func _opening() -> bool:
	game.start_run("survival",3)
	_key(KEY_ENTER)
	var b = game.battle
	for u in b.squads.front().members.duplicate():
		_click(u.pos+game.field.position+Vector2.UP*18,true)
		for t in 400:
			game._process(0.05)
			if u.hp<=0: break
		_check(u.hp<=0,"right-click target killed")
	_check(b.kills==3 and b.loadout.xp==230 and game.panel=="draft","open a single draft")
	if game.panel!="draft": return false
	var hand: Array = b.growth.choices.duplicate()
	var before: float = b.clock
	_click(game.hud._card(1))
	_key(KEY_F3)
	_key(KEY_G)
	_key(KEY_P)
	game._process(1.8)
	_check(game.chosen==hand[1] and not game.gear.visible and b.clock==before and not game.tactical_pause,"draft captures input")
	_key(KEY_ESCAPE)
	_check(game.chosen==-1 and b.growth.choices==hand,"cancel keeps original three cards")
	_key(KEY_1)
	_click(game.hud._recipient(2))
	_check(game.panel=="" and b.party[2].build.learned_rank(hand[0])==1 and b.growth.picks==1,"clicked recipient gets skill")
	var drop: Dictionary = b.chests.front()
	b.party[1].pos = drop.pos
	_key(KEY_F1)
	b.hero.pos = drop.pos+Vector2.RIGHT*120
	var count: int = b.loadout.bag.size()
	_key(KEY_F)
	_check(not game.gear.visible and b.chests.size()==1,"F cannot borrow a distant party member's pickup range")
	_key(KEY_F2)
	_key(KEY_F)
	_check(game.gear.visible and not game.gear._offers.is_empty() and game.gear._data==b.party[1].build,"nearby primary opens own draft")
	_click(game.gear._stow(0))
	_check(not game.gear.visible and b.chests.is_empty() and b.loadout.bag.size()==count+1,"stow reward once")
	_key(KEY_F)
	_check(not game.gear.visible,"cannot reopen")
	return true


func _travel() -> bool:
	game.start_run("survival",3)
	_key(KEY_ENTER)
	var b = game.battle
	_click(game.hud.TRAVEL)
	game._process(0.2)
	_check(b.fast_travel and is_equal_approx(b.clock,1.2),"optional 6x fixed steps")
	_key(KEY_P)
	_key(KEY_L)
	game._process(1.0)
	_check(not b.fast_travel and is_equal_approx(b.clock,1.2),"tactical pause outranks travel")
	_key(KEY_P)
	_key(KEY_L)
	b.clock = 167.5
	game._process(0.8)
	_check(not b.fast_travel and absf(b.clock-168.0)<0.02 and b.incoming!=Vector2.ZERO,"prealert stops accelerated time on exact tick")
	game.start_run("survival",3)
	b = game.battle
	_key(KEY_ENTER)
	_key(KEY_L)
	_click(b.squads[0].home+game.field.position+Vector2(0,53),true)
	game._process(1.0)
	_check(not b.fast_travel and b.clock<5.0 and b.in_combat,"movement stops speeding at contact")
	var before: float = b.clock
	_key(KEY_L)
	_check(not b.fast_travel,"cannot accelerate under attack")
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	game._process(1.0)
	_check(game.tactical_pause and b.clock==before,"window focus loss freezes time")
	return true


func _sockets() -> bool:
	_key(KEY_F1)
	var b = game.battle
	var l = b.loadout
	for id in [Book.LEAP,Book.HUSH,Book.WAVE]:
		l.known[id] = 1
		l.slots[l.slots.find(-1)] = id
	l.sync_skills()
	b.growth.pending.append(3)
	b.growth.choices.assign([Book.SEAL,Book.SPLASH,Book.GRIT])
	game._check_events()
	_key(KEY_1)
	_key(KEY_1)
	_check(game.learner==0 and not l.known.has(Book.SEAL),"full active bar needs replacement")
	_key(KEY_ESCAPE)
	_check(b.growth.choices.size()==3 and game.learner<0,"cancel replacement returns to hand")
	_key(KEY_1)
	_click(game.hud._replace(1,4))
	_check(l.slots[1]==Book.SEAL and l.known.has(Book.LEAP),"retain unbound skill")
	b.in_combat = true
	_key(KEY_K)
	_click(game.hud._book(l.library_actions().find(Book.LEAP)))
	_click(game.hud._holder(1))
	_check(l.slots[1]==Book.SEAL,"no swaps in combat")
	b.in_combat = false
	_click(game.hud._holder(1))
	_check(l.slots[1]==Book.LEAP,"restore learned skill")
	_key(KEY_K)
	_key(KEY_E)
	_click(Vector2(100,100))
	_check(game.aim_slot==2,"enemy skill rejects an empty point")
	_key(KEY_ESCAPE)
	_key(KEY_R)
	_check(game.aim_slot==3 and b==game.battle,"R casts, never restarts")
	_key(KEY_ESCAPE)
	return true


func _aim_items() -> bool:
	for quick in [false,true]:
		game.start_run("survival",3)
		_key(KEY_ENTER)
		_key(KEY_F3)
		var b = game.battle
		var h: Dictionary = b.hero
		h.build.claim(104,0)
		b.current().sync_stats()
		h.mp = h.max_mp
		var start: Vector2 = h.pos
		_click(start+game.field.position+Vector2.DOWN*112,true)
		_key(KEY_Z)
		_click(Vector2(140,120),false,true)
		_check(game.aim_slot==4 and game.plans_for(2).is_empty(),"a missed staff click stays in targeting and never queues a location")
		if quick: _key(KEY_Z,false,true)
		else: _click(start+game.field.position-Vector2(0,24),false,true)
		_check(game.aim_slot<0 and game.plans_for(2).size()==1 and h.order=="move","self target queued without cancelling movement")
		_key(KEY_F2)
		for i in 90: game._process(1.0/60)
		_check(h.pos.distance_to(start)>80 and h.get("item_cyclone",false) and h.build.item_cd(0)>0,"staff follows original caster after walking away")
		_check(not b.hero.get("item_cyclone",false) and game.plans_for(2).is_empty(),"self cast cannot transfer to new selection")
		_key(KEY_A)
		b.hero.hp = 0
		game._process(0.05)
		_check(not game.attack_aim and game.aim_slot<0,"losing the selected unit clears targeting")
	return true


func _forge() -> bool:
	game.start_run("survival",3)
	_key(KEY_ENTER)
	var b = game.battle
	var l = b.loadout
	l.claim(42,1)
	l.gold = 1750
	_key(KEY_G)
	var f = game.gear.forge
	_check(game.gear.visible and f.active and game.gear._data==l,"forge opens for guard")
	_click(f.FILTER)
	var products: Array = f.listing.filter(func(id): return id not in b.Items.REFERENCE)
	_check(products.size()==80,"all 80 live recipes in shop filter")
	f._filter("梅肯斯姆")
	_check(f.selected==107 and f._order.price==2300,"search with worn items protected")
	_click(f.WORN)
	_click(f.BUY)
	_check(f._pending.get("price",0)==1750 and l.gold==1750,"confirm discounted quote")
	_click(f.NO)
	_check(l.gear[1]==42 and l.gold==1750 and f._pending.is_empty(),"cancel preserves mail")
	_click(f.BUY)
	_click(f.YES)
	_key(KEY_B)
	_check(not game.gear.visible and l.gear[1]==107 and b.party[2].build.gold==0 and b.clock==0,"single payment to owner")
	var ally: Dictionary = b.party[2]
	ally.hp -= 300
	var hp: float = ally.hp
	_key(KEY_X)
	_check(l.item_cd(1)>0 and ally.hp>hp,"X activates second item and heals allies")
	_click(game.hud._member(2,3))
	_key(KEY_B)
	_check(game.gear.recipient=="术士" and game.gear._data==ally.build,"inventory shows new recipient")
	_key(KEY_B)
	_check(not game.gear.visible and l.item_cd(1)>0,"switching never resets cooldown")
	var mage = ally.build
	mage.claim(83,0)
	mage.claim(77)
	_key(KEY_P)
	_key(KEY_Z)
	_check(game.plans_for(2).size()==1 and game.plans_for(2).front().get("item",-1)==83,"track queued equipment")
	_key(KEY_B)
	_click(game.gear._bag_rect(mage.bag.size()-1))
	_click(game.gear._gear_rect(0))
	_key(KEY_B)
	_key(KEY_P)
	game._process(0.1)
	_check(mage.gear[0]==77 and mage.item_cd(0)==0 and game.plans_for(2).is_empty(),"swapping via UI skips stale queued use")
	return true


func _outcome() -> bool:
	var b = game.battle
	b.defeated_hunts = 1
	b.party[0].hp = 0.0
	b._check_party()
	b.rescues = 1
	game._check_events()
	_check(game.panel=="rescue" and game.unlocked,"clear unlocks alternative and offers rescue")
	_key(KEY_2)
	_check(b.rescues==1,"cannot revive living party member")
	_click(game.hud._rescue(0))
	_check(b.party[0].hp==b.party[0].max_hp/2 and b.rescues==0 and game.panel=="","return once")
	b.clock = 252.0
	for h in b.party: h.hp = 0
	game._process(0.04)
	_check(game.panel=="result" and game.best==252 and game.record_broken and not game.save_failed,"wipe opens record")
	var record := ConfigFile.new()
	_check(record.load(path)==OK and record.get_sections().size()==1 and record.get_section_keys("survival").size()==2,"only record and unlock stored")
	_key(KEY_R)
	_check(game.panel=="result","R cannot accidentally skip report")
	_click(game.hud.AGAIN)
	b = game.battle
	_check(game.panel=="start" and b.loadout.gold==625 and b.loadout.level==1 and b.growth.picks==0 and b.party[0].build.gear[1]==-1,"restart clears build")
	_key(KEY_ENTER)
	for h in b.party: h.hp = 0
	game._process(0.04)
	_check(game.best==252 and not game.record_broken,"failed retry retains best")
	return true
