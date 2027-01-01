extends "res://scenes/rpg/tests/survival_transfer_test.gd"
const Forge = preload("res://scenes/rpg/survival/team_forge.gd")
const Items = preload("res://scenes/hunt/items.gd")


func _initialize() -> void:
	await process_frame
	_spawn(true)
	for test in [_all_recipes,_mail,_safety,_duplicates_in_storage,_charges,_shop_flow,_many_matches]:
		_check(test.call()==true,test.get_method()+" completed")
	game.queue_free()
	await process_frame
	print("Survival squad recipes: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _leaves(id: int) -> Array:
	if Items.parts(id).is_empty(): return [id]
	var result := []
	for part in Items.parts(id): result.append_array(_leaves(part))
	return result


func _empty(b) -> void:
	b.loadout.gold = 0
	b.loadout.bag.clear()
	for a in b.actors:
		for slot in 6: a.loadout._put(slot,{})
		a.loadout._rebuild()
		a.refresh_equipment()


func _all_recipes() -> bool:
	var b = _start(6)
	var count := 0
	for id in Items.IDS:
		if Items.price(id)<=0 or Items.parts(id).is_empty(): continue
		_empty(b)
		var leaves := _leaves(id)
		var chosen := []
		var equipment := 0
		var cash := Items.price(id)
		for part in leaves:
			var build = b.party[equipment%5].build
			var slot := -1 if build.material_only(part) else floori(equipment/5.0)
			if not build.claim(part,slot,true): return false
			if slot<0: cash -= Items.price(part)
			else:
				chosen.append(build._worn[slot].uid)
				equipment += 1
		var buyer = b.party[5].build
		var basic := Forge.quote(b,5,id)
		_check(basic.price==cash and basic.chosen.is_empty() and basic.options.size()==equipment,"all matching instances are listed but protected %d"%id)
		var order := Forge.quote(b,5,id,chosen)
		_check(order.price==0 and order.chosen.size()==equipment and order.rows.size()==leaves.size(),"full nested coverage %d"%id)
		_check(Forge.confirm(b,5,order,true),"combine from different teammates %d"%id)
		_check(buyer.gear.count(id)==1 and buyer.bag.is_empty() and b.loadout.gold==0,"finished on buyer %d"%id)
		for i in 5: _check(b.party[i].build.gear.count(-1)==6,"remove only the used components %d"%id)
		_check(not Forge.confirm(b,5,order,true),"confirmation cannot replay %d"%id)
		count += 1
	return count==80


func _mail() -> bool:
	var b = _start()
	var l = b.loadout
	var buyer = b.party[2].build
	var armor: float = l.stats.armor
	var target: float = buyer.stats.armor
	l.claim(42,4,true)
	l._worn[4].cd = 23.5
	var uid: int = l._worn[4].uid
	l.gold = 1749
	_check(Forge.quote(b,2,107).price==2300,"team mail is visible but not spent")
	var q := Forge.quote(b,2,107,[uid,uid])
	_check(q.price==1750 and q.slots.is_empty() and q.chosen==[uid] and q.free==0,"one credit, no donor slot destination")
	_check(not Forge.confirm(b,2,q,true) and l.gold==1749 and l._worn[4].uid==uid,"one gold short and no writes")
	l.gold = 1750
	q = Forge.quote(b,2,107,[uid])
	_check(Forge.confirm(b,2,q,true),"pay the exact remaining cost")
	_check(l.gold==0 and l.gear[4]==-1 and l.stats.armor==armor and buyer.stats.armor>target,"refresh both owners immediately")
	_check(buyer.gear[0]==107 and buyer._worn[0].cd==23.5 and buyer._worn[0].loot_value==550 and buyer.resale(0,true)==1150,"result inherits cooldown, value and correct sale price")
	return true


func _safety() -> bool:
	for fault in ["same-name","fallen","balance","buyer","full","other-slot","bag-copy"]:
		var b = _start()
		var buyer = b.party[2].build
		var l = b.loadout
		l.gold = 3000
		l.claim(42,4)
		l.claim(42,5)
		if fault=="bag-copy":
			l.claim(42)
			l.claim(42)
		var uid: int = l._worn[4].uid
		var q := Forge.quote(b,2,107,[uid])
		match fault:
			"same-name": l.swap_slots(4,5)
			"fallen": b.party[0].hp = 0
			"balance": l.gold += 1
			"buyer": b.party[2].hp = 0
			"full": _fill(buyer)
			"bag-copy": l.swap_bag(1,2)
		var before := [l._worn.duplicate(true),buyer._worn.duplicate(true),l.bag.duplicate(true),l.gold,l.stash.serial]
		_check(not Forge.confirm(b,1 if fault=="other-slot" else 2,q,true),"reject stale quote "+fault)
		_check(before==[l._worn,buyer._worn,l.bag,l.gold,l.stash.serial],"no partial debit "+fault)
		if fault=="fallen":
			var locked := Forge.quote(b,2,107,[uid])
			_check(locked.price==2300 and locked.options[0].locked and locked.chosen.is_empty(),"fallen shown, never used")
		if fault=="full":
			q = Forge.quote(b,2,107,[uid])
			_check(q.free==-1 and Forge.confirm(b,2,q,false) and buyer.bag.back().item==107 and l.gear[4]==-1 and l.gear[5]==42,"full buyer stows, exact donor consumed")
	return true


func _duplicates_in_storage() -> bool:
	var b = _start()
	var l = b.loadout
	l.gold = 2300
	l.claim(42,4)
	l.claim(42)
	var mail: Dictionary = l._worn[4]
	var q := Forge.quote(b,2,107,[mail.uid])
	_check(q.price==1750 and q.chosen.is_empty() and q.bag==[1],"shared copy wins over an equipped duplicate")
	_check(Forge.confirm(b,2,q,false) and is_same(l._worn[4],mail) and l.bag.back().item==107,"leave unnecessary armor alone")
	_empty(b)
	var recipe := -1
	for id in Items.IDS:
		if Items.price(id)<=0: continue
		for part in Items.parts(id):
			if Items.parts(part).is_empty() or l.material_only(part): continue
			recipe = id
			l.claim(part,4)
			for leaf in _leaves(id): l.claim(leaf)
			break
		if recipe>=0: break
	q = Forge.quote(b,2,recipe,[l._worn[4].uid])
	return q.price==0 and q.chosen.is_empty()


func _charges() -> bool:
	var b = _start()
	_empty(b)
	b.loadout.gold = Items.price(167)
	var ally = b.party[1].build
	ally.claim(70,2)
	ally._worn[2].charges = 7
	var q := Forge.quote(b,0,167,[ally._worn[2].uid])
	return Forge.confirm(b,0,q,false) and b.loadout.bag.back().charges==7


func _shop_flow() -> bool:
	var b = _start()
	var g = game.gear
	var f = g.forge
	var armor: float = b.loadout.stats.armor
	var buyer = b.party[2].build
	b.loadout.gold = 1750
	b.loadout.claim(42,4)
	var spare: Dictionary = b.loadout._worn[4]
	_key(KEY_G)
	_click(f._entry_rect(2))
	_click(f._buyer_rect(2))
	_check(g.owner_index==2 and f.selected==107 and f._order.options[0].uid==spare.uid and f._order.price==2300,"buyer changes without losing catalogue context")
	_click(f.WORN)
	_click(f.BUY)
	_check(f._pending.chosen==[spare.uid] and f._pending_slot==0 and f._pending.price==1750,"customer is offered their own slot")
	var hp: float = b.party[1].hp
	b.party[1].hp = 0
	_button(f.EQUIP.get_center(),true)
	_key(KEY_F2)
	_button(f.EQUIP.get_center(),false)
	_check(g.owner_index==2 and f._notice.contains("倒地") and not f._pending.is_empty() and b.loadout.gold==1750,"rejected buyer switch disarms the pressed payment button")
	b.party[1].hp = hp
	_key(KEY_G)
	_check(f.active and f._pending.is_empty() and is_same(b.loadout._worn[4],spare) and b.loadout.gold==1750,"G backs out of confirmation without charging or stripping")
	_click(f.BUY)
	_check(not f._pending.is_empty(),"cancel allows a new payment review")
	_key(KEY_F2)
	_check(g.owner_index==1 and f._pending.is_empty() and f._order.chosen.is_empty(),"buyer change cancels both quote and permission")
	_key(KEY_F3)
	_click(f.WORN)
	_click(f.BUY)
	_click(f.EQUIP)
	_check(b.loadout.gold==0 and b.loadout.stats.armor==armor and b.loadout.gear[4]==-1,"donor updates before leaving shop")
	_check(buyer.gear[0]==107 and b.hero.party_index==0 and f._owned()=="全队持有 1","product on caster and no command change")
	_key(KEY_C)
	_check(not f.active and g.owner_index==2 and g._data==buyer,"return to the buyer")
	_key(KEY_B)
	return true


func _many_matches() -> bool:
	var b = _start(6)
	var g = game.gear
	var f = g.forge
	b.loadout.gold = 1750
	for i in 5:
		for slot in [4,5]: b.party[i].build.claim(42,slot)
	b.party[0].hp = 0
	_key(KEY_F6)
	_key(KEY_G)
	_click(f._entry_rect(2))
	_click(f.WORN)
	_check(f._choosing and f._order.options.size()==10 and not f.search.visible,"10 identical pieces in two pages")
	_click(f._option_rect(0))
	_check(f._order.chosen.is_empty() and f._notice.contains("倒地"),"cannot choose a locked piece")
	_key(KEY_PAGEDOWN)
	_click(f._option_rect(1))
	var piece: Dictionary = b.party[4].build._worn[5]
	_check(f._order.chosen==[piece.uid] and f._order.price==1750,"page two chooses the exact piece")
	_click(f._option_rect(0))
	_check(f._order.chosen==[piece.uid],"overlapping approvals do not silently replace an earlier choice")
	_key(KEY_ESCAPE)
	_check(not f._choosing and f._order.chosen.is_empty() and f._order.price==2300 and f.search.visible,"escape rolls back draft choices")
	_click(f.WORN)
	_click(f._choice_nav(1))
	_click(f._option_rect(1))
	_key(KEY_ENTER)
	_click(f.BUY)
	_click(f.PACK)
	_check(_copies(piece)==0 and b.loadout.bag.back().item==107 and b.loadout.gold==0,"consume specified donor and explicitly stow")
	_check(b.party[4].build.gear[4]==42 and b.party[0].build.gear[4]==42,"other copies untouched")
	_key(KEY_G)
	return true
