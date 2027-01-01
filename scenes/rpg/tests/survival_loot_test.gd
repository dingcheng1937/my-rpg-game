extends "res://scenes/rpg/tests/survival_ui_test.gd"
## Keep tests on the same input path as a real player. Only the isolated
## fixture supplies missing chests, item rolls and exceptional combat states.


func _initialize() -> void:
	await process_frame
	_spawn(true)
	for test in [_walk_to_one,_recipient,_defer,_overflow,_couriers,_interrupt,_concurrent,_priority,_overlap]:
		_check(test.call()==true,test.get_method()+" completed")
	game.queue_free()
	await process_frame
	print("Survival loot: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _start(size := 3):
	game.start_run("survival",size)
	_key(KEY_ENTER)
	return game.battle


func _chest(point: Vector2, cards := [], tier := 0) -> Dictionary:
	var box := {"id":2000+game.battle.chests.size(),"tier":tier,"level":11,"boss":tier==3,"pos":point}
	if not cards.is_empty(): box.cards = cards.duplicate()
	game.battle.chests.append(box)
	return box


func _screen(source: Dictionary) -> Vector2:
	return game.field.position+source.pos-Vector2(0,16)


func _button(pos: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = pos
	e.pressed = down
	_send(e)


func _motion(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	_send(e)


func _walk_to_one() -> bool:
	var b = _start()
	_key(KEY_F3)
	_key(KEY_A,true)
	var a = b.actors[2]
	var h: Dictionary = a.hero
	var other := _chest(h.pos+Vector2(0,62))
	var box := _chest(h.pos+Vector2(38,166),[42,107,18])
	b.command_for(b.party[0],"guard")
	var selected: Array = game.selected.duplicate()
	_click(_screen(box),true)
	_check(selected.size()==3 and selected==game.selected and h.order=="move","only the primary hero walks")
	_check(b.party[0].hold and b.party[1].orders==0 and a.delivery.get("id")==box.id,"other orders unchanged")
	_key(KEY_F1)
	for i in 30:
		game._process(0.1)
		if game.gear.visible: break
	_check(game.gear.visible and b.hero.party_index==0 and game.gear._data==h.build,"arriving hero owns draft after switch")
	if not game.gear.visible: return false
	var then: float = b.clock
	var armor: float = h.build.stats.armor
	game._process(2)
	_check(game.gear._destination(42)=="F3 火女  →  N 格" and game.gear._destination(107).ends_with("Z 格"),"actual passive and active keys")
	_check(b.clock==then and b.hero.party_index==0 and b.chests.size()==2,"reward modal freezes selection, clock and source")
	_key(KEY_1)
	_check(h.build.gear[4]==42 and h.build.stats.armor==armor+5 and b.hero.build.gear[4]<0,"only the walker gains armor")
	_check(game.toast.contains("F3 火女") and game.toast.contains("N 格") and b.chests==[other],"feedback and exact source")
	return true


func _recipient() -> bool:
	var b = _start(6)
	var g = game.gear
	var opener = b.actors[0]
	var wear = b.actors[2]
	wear.hero.pos += Vector2.RIGHT*530
	var armor: float = wear.loadout.stats.armor
	var opener_gear: Array = opener.loadout.gear.duplicate()
	var before: Array = game.selected.duplicate()
	var box := _chest(opener.hero.pos,[42,18,204],3)
	var cards: Array = box.cards.duplicate()
	b.party[4].hp = 0
	_key(KEY_F)
	_check(g._price_text(42)=="标价 550 金    ·    可售 275 金" and g._price_text(18).contains("82 金"),"display shop and rounded sale values")
	_check(g._price_text(204).contains("不可出售") and g._price_text(205).contains("不可出售"),"no bogus zero price for boss rewards")
	_key(KEY_F3)
	_check(g._data==wear.loadout and g._destination(42)=="F3 火女  →  N 格" and b.loot.opened.owner==0,"changed recipient without changing opener")
	_click(g._member_rect(4))
	_check(g.owner_index==2 and g._notice.contains("倒地") and b.loot.claim(b,0,-2,4).is_empty(),"fallen cannot receive")
	_check(b.loot.claim(b,0,-2,6).is_empty() and b.loot.claim(b,0,-2,-3).is_empty(),"invalid party indices")
	_key(KEY_ESCAPE)
	_key(KEY_F)
	_check(g.owner_index==0 and g._offers==cards and b.loot.claimed==0,"reopening resets receiver only")
	_button(g._card(0).get_center(),true)
	_motion(g._gear_rect(0).get_center())
	_key(KEY_F2)
	_button(g._gear_rect(0).get_center(),false)
	_check(g.visible and g._drag==g.EMPTY and g.owner_index==1 and b.chests==[box],"changing recipients cancels the old drag")
	_click(g._member_rect(2))
	_key(KEY_1)
	_check(wear.loadout.gear[4]==42 and wear.loadout.stats.armor==armor+5 and wear.loadout.resale(4,true)==275,"intended receiver gains actual armor and sale amount")
	_check(opener.loadout.gear==opener_gear and b.hero==opener.hero and before==game.selected,"battle selection and walking hero unchanged")
	_check(b.loot.claimed==1 and b.chests.is_empty() and game.toast.contains("F3 火女") and game.toast.contains("N 格"),"only receiver named on a single claim")
	_fill(wear.loadout)
	var slots: Array = wear.loadout._worn.duplicate(true)
	_chest(opener.hero.pos,cards)
	_key(KEY_F)
	_click(g._member_rect(2))
	_click(g._card(0))
	_check(wear.loadout._worn==slots and opener.loadout.gear==opener_gear and wear.loadout.bag.back().item==42,"full recipient stows without displacing anyone")
	_chest(opener.hero.pos,cards)
	_key(KEY_F)
	_key(KEY_F3)
	var old: Dictionary = wear.loadout._worn[0]
	_button(g._card(2).get_center(),true)
	_button(g._gear_rect(0).get_center(),false)
	_check(wear.loadout.gear[0]==204 and is_same(wear.loadout.bag.back(),old) and b.loot.claimed==3,"explicit drag uses the selected full hero")
	return true


func _defer() -> bool:
	var b = _start(1)
	var first := _chest(b.hero.pos+Vector2.RIGHT*35,[],3)
	var second := _chest(b.hero.pos+Vector2.LEFT*65)
	var rng := RandomNumberGenerator.new()
	rng.state = b.loot_roll.state
	var cards: Array = b.Items.choices(first.tier,rng,first.level)
	var next: Array = b.Items.choices(second.tier,rng,second.level)
	_motion(_screen(first))
	_key(KEY_F)
	_check(game.gear._offers==cards and cards[2] in b.Items.BOSS_PRIZES,"boss prize and original order")
	_button(game.gear._card(0).get_center(),true)
	_motion(game.gear._gear_rect(2).get_center())
	_key(KEY_ESCAPE)
	_check(game.gear.visible and game.gear._drag==Vector2i.ZERO,"first Esc cancels only the drag")
	_button(game.gear._gear_rect(2).get_center(),false)
	for attempt in 2:
		_key(KEY_ESCAPE)
		game._process(0.1)
		_check(not game.gear.visible and b.chests.size()==2 and b.loot.claimed==0,"defer does not pay, count or reappear")
		_key(KEY_F)
		_check(game.gear._offers==cards,"same roll on every reopen")
	_check(b.loot.claim(b,3).is_empty() and b.loot.claim(b,0,6).is_empty() and b.chests.size()==2,"bad choice or slot keeps draft")
	_click(game.gear._stow(2))
	_check(b.loot.claimed==1 and b.loot.claim(b,0).is_empty() and b.loadout.bag.back().item==cards[2],"claim once even after two dismissals")
	_key(KEY_F)
	_check(game.gear._offers==next and b.loot_roll.state==rng.state,"no extra RNG draws")
	_key(KEY_ESCAPE)
	return true


func _fill(l) -> void:
	for slot in 6:
		if l.gear[slot]<0: l.claim(48,slot)


func _overflow() -> bool:
	for keyboard in [true,false]:
		var b = _start(6)
		_key(KEY_F4)
		var l = b.loadout
		_fill(l)
		var gear: Array = l._worn.duplicate(true)
		var stats: Dictionary = l.stats.duplicate()
		var count: int = l.bag.size()
		_chest(b.hero.pos,[42,107,18])
		_key(KEY_F)
		_check(game.gear._wearer()=="F4 卫士" and game.gear._destination(42)=="自动存入共享背包","full repeated role preview")
		if keyboard: _key(KEY_1)
		else: _click(game.gear._card(0))
		_check(l._worn==gear and l.stats==stats and l.bag.size()==count+1,"full never replaces or applies stats")
		_check(b.loot.recent_uid==l.bag.back().uid and l.bag.back().loot_value==550 and game.toast.contains("锁子甲已入包，未装备"),"shared item identity, value and feedback")
		_chest(b.hero.pos,[42,107,18])
		_key(KEY_F)
		var previous: Dictionary = l._worn[4]
		_button(game.gear._card(0).get_center(),true)
		_motion(game.gear._gear_rect(4).get_center())
		_check(game.gear._replacement(42,4).contains("护甲 +2"),"net delta before deliberate replacement")
		_button(game.gear._gear_rect(4).get_center(),false)
		_check(l.gear[4]==42 and is_same(l.bag.back(),previous) and l.stats.armor==stats.armor+2,"explicit replacement stows the old piece")
	return true


func _couriers() -> bool:
	for tier in [1,2]:
		var b = _start()
		var a = b.actors[0]
		a.supplies.courier = tier
		var point: Vector2 = a.hero.pos+Vector2.UP*(250 if tier==1 else 480)
		var box := _chest(point)
		_key(KEY_F2)
		_key(KEY_F)
		_check(not game.gear.visible,"courier belongs to opener")
		_key(KEY_F1)
		_key(KEY_F)
		_check(game.gear.visible and a.supplies.delivery==0,"courier exact limit, no payment for preview")
		_key(KEY_ESCAPE)
		_key(KEY_F)
		var start: Vector2 = a.hero.pos
		a.hero.pos += Vector2.DOWN
		_key(KEY_1)
		_check(game.gear.visible and b.chests.has(box) and a.supplies.delivery==0,"recheck distance on claim")
		a.hero.pos = start
		_key(KEY_F3)
		_key(KEY_1)
		_check(a.supplies.delivery==(12.0 if tier==1 else 6.0) and b.loot.claimed==1 and b.actors[2].supplies.delivery==0,"only opener's courier pays once")
		_check(game.toast.contains("F3 火女"),"courier delivered to chosen teammate")
		_chest(point)
		_key(KEY_F)
		_check(not game.gear.visible,"distant box blocked on cooldown")
		_chest(start+Vector2.UP*86)
		_key(KEY_F)
		_key(KEY_2)
		_check(b.loot.claimed==2 and b.chests.size()==1,"nearby F remains available on cooldown")
	return true


func _interrupt() -> bool:
	for action in ["stop","replace","vanish","death","rest","stuck"]:
		var b = _start()
		var a = b.current()
		var box := _chest(a.hero.pos+Vector2(24,-160))
		_click(_screen(box),true)
		_check(not a.delivery.is_empty(),"active approach before "+action)
		match action:
			"stop": _key(KEY_S)
			"replace": _click(a.hero.pos+game.field.position+Vector2(0,80),true)
			"vanish": b.chests.clear()
			"death": a.hero.hp = 0
			"rest": _check(b.rest(),"return to fire interrupts")
			"stuck":
				b.obstacles.append({"pos":box.pos,"radius":118.0})
				for i in 75: game._process(0.1)
		game._process(0.1)
		_check(a.delivery.is_empty() and not game.gear.visible and b.loot.claimed==0,"approach interrupted by "+action)
	return true


func _concurrent() -> bool:
	for accept in [false,true]:
		var b = _start()
		var point: Vector2 = b.hero.pos+Vector2(-34,-30)
		var first := _chest(point)
		var second := _chest(point+Vector2(32,0))
		var n: int = b.loadout.bag.size()
		_key(KEY_P)
		for key in [KEY_F1,KEY_F2]:
			_key(key)
			_click(_screen(first),true)
		_click(_screen(first),true,true)
		game._process(0.3)
		_check(b.clock==0 and not game.gear.visible and game.plans_for(1).size()==2,"pause and append record targets")
		_key(KEY_P)
		game._process(0.1)
		_check(game.gear.visible and b.loot.opened.owner==0,"two heroes, one draft in deterministic order")
		if accept: _click(game.gear._stow(0))
		else: _key(KEY_ESCAPE)
		game._process(0.2)
		_check(game.plans_for(1).is_empty() and not game.gear.visible and b.chests.has(second),"loser stops, never falls through")
		_check(b.loot.claimed==int(accept) and b.loadout.bag.size()==n+int(accept) and b.chests.has(first)!=accept,"no duplicate payment")
	return true


func _priority() -> bool:
	var b = _start()
	var chest := _chest(b.hero.pos)
	b.command_for(b.hero,"pickup",chest.pos,chest.id)
	b.party[1].hp = 0
	b._check_party()
	b.rescues = 1
	b.growth.pending.append(2)
	b.growth.deal(b.party)
	game._check_events()
	_check(game.panel=="rescue" and not chest.has("cards"),"rescue before rolling chest")
	_key(KEY_2)
	_check(game.panel=="draft" and not chest.has("cards"),"draft before chest")
	_key(KEY_1)
	_key(KEY_1)
	_check(game.gear.visible and b.loot.opened.owner==0,"recheck after both menus")
	_key(KEY_ESCAPE)
	var scout: Dictionary = b.add_companion(b.current(),"illusion",1.0,6.0)
	game._choose([scout.party_index])
	_click(_screen(chest),true)
	_key(KEY_F)
	_check(not game.gear.visible and b.nearest_chest().is_empty() and b.open_chest(chest.id).is_empty(),"no borrowed inventory")
	return true


func _overlap() -> bool:
	var b = _start()
	var first := _chest(b.hero.pos+Vector2(10,6))
	var second := _chest(b.hero.pos+Vector2(59,6))
	_motion(_screen(second))
	_key(KEY_F)
	_check(is_same(b.loot.opened.source,second),"F chooses pointed nearby target")
	_key(KEY_ESCAPE)
	_motion(Vector2(800,171))
	_key(KEY_F)
	_check(is_same(b.loot.opened.source,first),"fallback is closest")
	_key(KEY_ESCAPE)
	first.pos = b.enemies.front().pos
	second.pos = first.pos
	_click(_screen(first),true)
	_check(b.hero.target_id==b.enemies.front().id and b.current().delivery.is_empty(),"enemy body wins over chest")
	var field = game.field
	field._view = Rect2(-field.position,Vector2(1280,600))
	for chest in [first,second]:
		field._reserve_loot(chest,Rect2(chest.pos-Vector2(24,43),Vector2(48,48)),119)
	_check(not field.loot_labels[first.id].intersects(field.loot_labels[second.id]),"separate labels at identical location")
	_click(field.loot_labels[second.id].get_center()+field.position,true)
	_check(b.current().delivery.get("id")==second.id,"label addresses its exact chest")
	return true
