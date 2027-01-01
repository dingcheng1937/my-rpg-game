extends "res://scenes/rpg/tests/survival_loot_test.gd"
## Ownership checks use object identity, in addition to distinct serials,
## so a return to the same slot cannot hide a recreated or duplicate copy.


func _initialize() -> void:
	await process_frame
	_spawn(true)
	for test in [_slots,_give,_failed_give,_drop,_redirect,_duplicates,_race,_temporary,_toggles,_planning]:
		_check(test.call()==true,test.get_method()+" completed")
	game.queue_free()
	await process_frame
	print("Survival transfers: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _slot(i: int) -> Vector2:
	return game.hud._socket(i,true).get_center()


func _owner(i: int) -> Rect2:
	return game.hud._member(i,game.battle.party.size())


func _copies(piece: Dictionary) -> int:
	var count := 0
	var b = game.battle
	for a in b.actors:
		for p in a.loadout._worn:
			if p.get("uid",-1)==piece.uid: count += 1
	for drop in b.loot.ground:
		if drop.piece.uid==piece.uid: count += 1
	for p in b.loadout.bag:
		if p.uid==piece.uid: count += 1
	return count


func _slots() -> bool:
	var b = _start()
	var l = b.loadout
	l.claim(179,0,true)
	l.claim(42,1)
	var piece: Dictionary = l._worn[0]
	_click(_slot(0),true)
	_check(game.held.active and piece.charges==6 and piece.cd==0,"right click only lifts")
	_key(KEY_ESCAPE)
	_check(game.held.is_empty() and game.panel.is_empty(),"Esc returns original without opening help")
	_click(_slot(0),true)
	_click(game.VIEW.get_center(),true)
	_check(game.held.is_empty() and b.order_log.is_empty(),"right cancel does not move")
	_button(_slot(0),true)
	_motion(_slot(1))
	_button(_slot(1),false)
	_check(l.gear[0]==42 and is_same(l._worn[1],piece) and piece.charges==6,"left drag never activates the drum")
	_click(_slot(1))
	_check(piece.charges==5 and piece.cd>0,"normal click still activates")
	var left: float = piece.cd
	_click(_slot(1),true)
	_click(_slot(5))
	_check(l.gear[1]<0 and is_same(l._worn[5],piece) and piece.cd==left and piece.charges==5,"move to empty slot, keep cooldown and charges")
	_check(_copies(piece)==1 and l.resale(5,true)==b.Items.price(179)/2,"one physical copy retains value")
	_click(_slot(5),true)
	_key(KEY_F2)
	_check(game.held.is_empty() and l.gear[5]==179,"switching while lifted cancels the cursor")
	return true


func _give() -> bool:
	for portrait in [true,false]:
		var b = _start()
		var a = b.actors[0]
		var ally = b.actors[2]
		ally.hero.pos = a.hero.pos+Vector2(-18,177)
		b.command_for(ally.hero,"guard")
		a.loadout.claim(179,0,true)
		a.sync_stats()
		var hp: float = a.hero.max_hp
		var max_after: float = ally.hero.max_hp
		var piece: Dictionary = a.loadout._worn[0]
		piece.cd = 12.0
		piece.charges = 3
		_click(_slot(0),true)
		_click(_owner(2) if portrait else ally.hero.pos+game.field.position-Vector2(0,22))
		_check(a.delivery.get("uid")==piece.uid and is_same(a.loadout._worn[0],piece),"no early removal in transit")
		_check(game.selected==[0,1,2] and ally.hero.hold and ally.hero.orders==1,"give preserves recipient order and selection")
		_key(KEY_F2)
		for i in 45:
			game._process(0.05)
			if a.delivery.is_empty(): break
		_check(a.hero.pos.distance_to(ally.hero.pos)<=86.1 and a.loadout.gear[0]<0,"giver approaches before transfer")
		_check(is_same(ally.loadout._worn[0],piece) and _copies(piece)==1 and piece.charges==3,"recipient gets the exact drum")
		_check(is_equal_approx(piece.cd,12-b.clock) and piece.loot_value==b.Items.price(179),"one clock and intact loot value")
		_check(a.hero.max_hp<hp and ally.hero.max_hp>max_after,"both owners refresh stats on arrival")
		_check(b.hero.party_index==1 and game.toast.contains("F3 火女"),"switching does not steal a delivery")
	return true


func _failed_give() -> bool:
	for reason in ["full","dies","stop","rest","moved","already_full","dead","giver_dead"]:
		var b = _start()
		var a = b.actors[0]
		var ally = b.actors[1]
		ally.hero.pos = a.hero.pos+Vector2(0,132)
		a.loadout.claim(42,4,true)
		var piece: Dictionary = a.loadout._worn[4]
		if reason=="already_full": _fill(ally.loadout)
		if reason=="dead": ally.hero.hp = 0
		_click(_slot(4),true)
		_click(_owner(1))
		if reason not in ["already_full","dead"]: _check(not a.delivery.is_empty(),"walking before "+reason)
		match reason:
			"full": _fill(ally.loadout)
			"dies": ally.hero.hp = 0
			"stop": _key(KEY_S)
			"rest": _check(b.rest(),"rest accepted")
			"moved": a.loadout.swap_slots(4,5)
			"giver_dead": a.hero.hp = 0
		game._process(0.15)
		var slot := 5 if reason=="moved" else 4
		_check(a.delivery.is_empty() and is_same(a.loadout._worn[slot],piece) and _copies(piece)==1,"no loss or automatic stow when "+reason)
		_check(b.loot.ground.is_empty() and game.held.is_empty(),"no unintended ground drop when "+reason)
	return true


func _drop() -> bool:
	var b = _start()
	var a = b.current()
	a.loadout.claim(179,0,true)
	a.sync_stats()
	var piece: Dictionary = a.loadout._worn[0]
	piece.cd = 15.0
	piece.charges = 2
	var price: int = a.loadout.resale(0,true)
	_click(_slot(0),true)
	_click(b.obstacles[0].pos+game.field.position)
	_check(a.delivery.is_empty() and b.loot.ground.is_empty() and is_same(piece,a.loadout._worn[0]),"unreachable obstacle rejected")
	_click(_slot(0),true)
	_click(game.hud.MAP.get_center())
	_check(a.delivery.is_empty() and is_same(piece,a.loadout._worn[0]),"minimap cannot become a drop")
	var point: Vector2 = a.hero.pos+Vector2(25,-175)
	_key(KEY_P)
	_click(_slot(0),true)
	_motion(point+game.field.position)
	_check(game.placement().point==point and game.placement().target==-1,"preview exact landing")
	_click(point+game.field.position)
	game._process(1.5)
	_check(game.plans_for(0).size()==1 and b.loot.ground.is_empty() and piece.cd==15.0,"tactical pause queues without spending")
	_key(KEY_P)
	game._process(0.15)
	_check(not a.delivery.is_empty() and b.loot.ground.is_empty() and _copies(piece)==1,"walking does not unequip")
	for i in 40:
		game._process(0.05)
		if not b.loot.ground.is_empty(): break
	if b.loot.ground.is_empty(): return false
	var drop: Dictionary = b.loot.ground[0]
	_check(a.hero.pos.distance_to(point)<=86 and drop.pos==point and is_same(drop.piece,piece),"drop at preview, same instance")
	_check(a.loadout.gear[0]<0 and b.chests.is_empty() and _copies(piece)==1,"only loose item remains")
	game._process(0.25)
	var left: float = piece.cd
	_key(KEY_B)
	game._process(1.0)
	_key(KEY_B)
	_key(KEY_P)
	game._process(1.0)
	_key(KEY_P)
	_check(piece.cd==left and is_equal_approx(left,15-b.clock),"ground clock once, pauses freeze")
	_key(KEY_F3)
	var ally = b.current()
	ally.supplies.courier = 2
	_motion(_screen(drop))
	_key(KEY_F)
	_check(_copies(piece)==1 and b.loot.ground.size()==1 and not game.gear.visible,"courier never fetches loose items")
	_click(_screen(drop),true)
	for i in 70:
		game._process(0.05)
		if b.loot.ground.is_empty(): break
	_check(b.loot.ground.is_empty() and is_same(ally.loadout._worn[0],piece) and _copies(piece)==1,"walk and reclaim original")
	_check(ally.loadout.resale(0,true)==price and is_equal_approx(piece.cd,15-b.clock) and piece.charges==2,"charge, price and cooldown after return")
	_check(b.loot.claimed==0 and ally.supplies.delivery==0 and not b.loot.recover(b,ally,drop),"no chest counter, courier fee or duplicate")
	return true


func _redirect() -> bool:
	var b = _start()
	var a = b.current()
	_key(KEY_F1)
	a.loadout.claim(179,0)
	var drum: Dictionary = a.loadout._worn[0]
	_click(_slot(0),true)
	_click(a.hero.pos+game.field.position+Vector2(0,70))
	var box := _chest(a.hero.pos+Vector2(75,-143))
	_click(_screen(box),true)
	_click(a.hero.pos+game.field.position+Vector2(-115,0),true,true)
	_check(a.delivery.get("id")==box.id and game.plans_for(0).size()==1,"walking to chest with an explicit follow-up")
	_key(KEY_F)
	_check(a.delivery.is_empty() and is_same(a.loadout._worn[0],drum),"F collects the loose drum instead of continuing to the distant chest")
	_check(game.plans_for(0).size()==1 and b.loot.claimed==0,"redirect preserves explicit Shift order")
	game._process(0.1)
	_check(game.plans_for(0).is_empty() and a.hero.order=="move" and a.delivery.is_empty(),"only the queued move runs")
	_click(_screen(box),true)
	_key(KEY_F)
	_check(a.delivery.get("id")==box.id,"unavailable F target cannot cancel a valid order")
	b.party[1].pos = a.hero.pos+Vector2(0,178)
	var boots: Dictionary = a.loadout._worn[2]
	_click(_slot(2),true)
	_click(_owner(1))
	_check(a.delivery.get("uid")==boots.uid,"new handoff supersedes the previous pickup")
	_click(_slot(3))
	_check(a.delivery.get("uid")==boots.uid,"passive click does not interrupt a handoff")
	_click(_slot(0))
	_check(drum.charges==5 and a.delivery.is_empty() and game.toast.contains("取消"),"instant use explicitly cancels a pending handoff")
	_check(is_same(a.loadout._worn[2],boots) and _copies(boots)==1 and b.chests==[box],"interrupted item and skipped chest both survive")
	return true


func _duplicates() -> bool:
	for operation in ["give","drop","use"]:
		var b = _start()
		var l = b.loadout
		l.claim(179,0,true)
		l.claim(179,1)
		var original: Dictionary = l._worn[0]
		var duplicate: Dictionary = l._worn[1]
		original.charges = 1
		_key(KEY_P)
		if operation=="use": _key(KEY_Z)
		else:
			_click(_slot(0),true)
			if operation=="give": _click(_owner(2))
			else: _click(b.hero.pos+game.field.position+Vector2.RIGHT*69)
		_check(game.plans_for(0).size()==1 and game.plans_for(0)[0].piece==original.uid,"queued identity "+operation)
		_key(KEY_B)
		_button(game.gear._gear_rect(0).get_center(),true)
		_motion(game.gear._gear_rect(1).get_center())
		_button(game.gear._gear_rect(1).get_center(),false)
		_key(KEY_B)
		_key(KEY_P)
		game._process(0.25)
		_check(is_same(l._worn[1],original) and is_same(l._worn[0],duplicate) and b.current().delivery.is_empty(),"stale "+operation+" skipped")
		_check(original.charges==1 and duplicate.charges==6 and _copies(original)==1 and _copies(duplicate)==1,"identical names never substitute")
	return true


func _race() -> bool:
	var b = _start()
	var a = b.current()
	a.loadout.claim(42,4,true)
	var piece: Dictionary = a.loadout._worn[4]
	var point: Vector2 = a.hero.pos+Vector2(62,-40)
	_click(_slot(4),true)
	_motion(point+game.field.position)
	_check(game.placement().get("target")==-1,"race begins with an actual ground target")
	_click(point+game.field.position)
	if b.loot.ground.size()!=1: return false
	var drop: Dictionary = b.loot.ground[0]
	_fill(a.loadout)
	_key(KEY_P)
	for key in [KEY_F1,KEY_F2]:
		_key(key)
		_click(_screen(drop),true)
	_key(KEY_P)
	game._process(0.3)
	_check(b.loot.ground.is_empty() and is_same(a.loadout.bag.back(),piece) and _copies(piece)==1,"ground race pays once to full bag")
	_check(b.loot.recent_uid==piece.uid and game.toast.contains("未装备") and b.actors[1].delivery.is_empty(),"loser stops and recent UID follows winner")
	_check(b.loot.claimed==0 and a.loadout.gear.find(42)==-1,"no accidental replacement or counting")
	return true


func _temporary() -> bool:
	var b = _start()
	var scout: Dictionary = b.add_companion(b.current(),"illusion",1.0,6.0)
	var piece: Dictionary = b.loadout._worn[2]
	_click(_slot(2),true)
	_click(game.hud._companion_box(0))
	_check(b.hero.party_index==0 and b.loadout._worn[2]==piece and b.loot.ground.is_empty(),"no gift to a summon")
	_click(_slot(2),true)
	_click(scout.pos+game.field.position-Vector2(0,22))
	_check(b.current().delivery.is_empty() and _copies(piece)==1,"world summon is not a landing point")
	return true


func _toggles() -> bool:
	var b = _start()
	var a = b.actors[0]
	var other = b.actors[1]
	other.hero.pos = a.hero.pos+Vector2.RIGHT*70
	a.loadout.claim(161,0,true)
	var piece: Dictionary = a.loadout._worn[0]
	piece.toggle = true
	a.refresh_equipment()
	_check(a.item_effects._armlet and not other.item_effects._armlet,"toggle owned by sender")
	_click(_slot(0),true)
	_click(_owner(1))
	_check(not a.item_effects._armlet and other.item_effects._armlet and piece.toggle,"toggle and effect move immediately")
	other.item_effects.share_cooldown(other,179,8)
	a.loadout.claim(179,0)
	_click(_slot(0),true)
	_click(_owner(1))
	_check(other.loadout.item_cd(1)==8,"same family cooldown respected on receipt")
	return true


func _planning() -> bool:
	var b = _start()
	var a = b.current()
	var l = b.loadout
	l.claim(179,0)
	l.claim(42,1)
	var drum: Dictionary = l._worn[0]
	_key(KEY_P)
	_click(_slot(0),true)
	_click(_slot(1))
	_check(is_same(l._worn[0],drum) and game.plans_for(0).size()==1,"paused swap is only planned")
	_key(KEY_P)
	game._process(0.05)
	_check(is_same(l._worn[1],drum) and l.gear[0]==42,"swap executes once on resume")
	_key(KEY_P)
	_click(_slot(1),true)
	_click(_slot(0))
	l.unequip(0)
	l.claim(42,0)
	_key(KEY_P)
	game._process(0.05)
	_check(is_same(l._worn[1],drum) and l.gear[0]==42,"replacement in target slot also invalidates swap")
	_key(KEY_F1)
	_click(a.hero.pos+game.field.position+Vector2.RIGHT*101,true)
	var goal: Vector2 = a.hero.goal
	_click(_slot(1),true)
	_click(_owner(2),false,true)
	_check(game.plans_for(0).size()==1 and a.hero.goal==goal and a.delivery.is_empty(),"Shift appends gift after march")
	for i in 55:
		game._process(0.1)
		if a.loadout.gear[1]<0: break
	_check(is_same(b.party[2].build._worn[0],drum) and _copies(drum)==1,"queued delivery follows original plan")
	_click(_slot(0),true)
	game.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_check(game.held.is_empty() and game.tactical_pause and l.gear[0]==42,"focus loss cancels held gesture without loss")
	return true
