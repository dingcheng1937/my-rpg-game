extends "res://scenes/rpg/tests/survival_transfer_test.gd"
## Click and drag through the shipped panel. A filtered cell must never act
## on another instance merely because it shares a name or a display index.


func _initialize() -> void:
	await process_frame
	_spawn(true)
	for test in [_roster,_carry_selection,_fallen,_latest,_replace,_filtered,_confirm_actions,_armlet,_purchase_for_member]:
		_check(test.call()==true,test.get_method()+" completed")
	game.queue_free()
	await process_frame
	print("Survival inventory: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _drag_item(from: Rect2, to: Rect2) -> void:
	_button(from.get_center(),true)
	_motion(to.get_center())
	_button(to.get_center(),false)


func _roster() -> bool:
	for size in [1,3,6]:
		var b = _start(size)
		var g = game.gear
		_key(KEY_1,true)
		var selection: Array = game.selected.duplicate()
		var groups: Dictionary = game.groups.duplicate(true)
		var first: int = b.hero.party_index
		var time: float = b.clock
		_key(KEY_B)
		_check(g.visible and g.owner_index==first and g._data==b.loadout,"B starts at primary hero")
		_click(g._member_rect(size-1))
		_check(g.owner_index==size-1 and g._data==b.party.back().build,"last portrait in this team")
		_key(KEY_F1)
		_key(KEY_F6)
		_check(g.owner_index==(5 if size==6 else 0),"only listed F keys allowed")
		if size==6:
			_key(KEY_F4)
			_check(g.recipient=="F4 卫士" and g._wearer()=="F4 卫士","distinguish the second warden")
		game._process(2.0)
		_key(KEY_B)
		_check(not g.visible and b.clock==time and b.hero.party_index==first,"time and active member unchanged")
		_check(game.selected==selection and game.groups==groups and b.order_log.is_empty(),"B never changes command groups")
	return true


func _carry_selection() -> bool:
	var b = _start(6)
	var g = game.gear
	for i in 20: b.loadout.claim(42)
	var piece: Dictionary = b.loadout.bag.back()
	var first: Array = b.loadout.gear.duplicate()
	_key(KEY_B)
	_click(g._tab_rect(2))
	_click(g._page_button(1))
	_click(g._bag_rect(2))
	_click(g._member_rect(2))
	_key(KEY_F4)
	_check(g._filter==2 and g._page==1 and g._selected==Vector2i(g.BAG,20),"keep the same filtered shared item through portrait and key")
	_check(g._wearer()=="F4 卫士" and g._comparison(g._selected,Vector2i(g.GEAR,4)).heading.contains("F4 卫士"),"preview names actual wearer")
	_click(g._gear_rect(4))
	_check(is_same(b.party[3].build._worn[4],piece) and _copies(piece)==1 and first==b.loadout.gear,"click first, switch, equip exact instance")
	_click(g._gear_rect(4))
	_key(KEY_F1)
	_check(g._selected==g.EMPTY and b.hero.party_index==0,"personal slot selection never leaks")
	_key(KEY_B)
	return true


func _fallen() -> bool:
	var b = _start()
	var g = game.gear
	var l = b.party[1].build
	b.party[1].hp = 0
	var worn: Array = l._worn.duplicate(true)
	var bag: Array = l.bag.duplicate(true)
	var gold: int = l.gold
	_key(KEY_B)
	_button(g._bag_rect(0).get_center(),true)
	_motion(g._gear_rect(0).get_center())
	_check(g._drag.x==g.BAG,"live member can drag")
	_key(KEY_F2)
	_button(g._gear_rect(0).get_center(),false)
	_check(g._read_only() and g._drag==g.EMPTY and g._selected==g.EMPTY,"F2 clears a live drag when entering a fallen view")
	_drag_item(g._gear_rect(2),g._bag_rect(0))
	_drag_item(g._bag_rect(0),g._gear_rect(0))
	_click(g._gear_rect(3))
	_click(g.SELL_BUTTON)
	_click(g.YES)
	_click(g.SWITCH)
	_key(KEY_C)
	_check(not g.forge.active and not g._confirm and g._selected==g.EMPTY,"dead member cannot trade, shop or select")
	_check(l._worn==worn and l.bag==bag and l.gold==gold,"read-only includes the shared stash")
	_motion(g._gear_rect(2).get_center())
	_check(g._item(g._hit())==l.gear[2],"fallen gear still has tooltips")
	_click(g._member_rect(0))
	_click(g._bag_rect(0))
	_click(g.SELL_BUTTON)
	_check(g._confirm==g.SELL,"live member can request sale")
	_key(KEY_F2)
	_click(g.YES)
	_check(not g._confirm and l.bag==bag and l.gold==gold,"switching cancels old confirmation")
	_key(KEY_ESCAPE)
	return true


func _latest() -> bool:
	var b = _start(6)
	var g = game.gear
	var l = b.loadout
	_fill(l)
	for i in 37: l.claim(42)
	var original: Array = l._worn.duplicate(true)
	_chest(b.hero.pos,[42,107,18])
	_key(KEY_F)
	_key(KEY_1)
	var piece: Dictionary = l.bag.back()
	var index: int = l.bag.size()-1
	_key(KEY_B)
	_check(g._page==2 and g._recent==index and g._selected==g.EMPTY,"open on page three without silently selecting")
	var at: Rect2 = g._bag_rect(index%g.PER_PAGE)
	_motion(at.get_center())
	_check(g._hit()==Vector2i(g.BAG,index) and l.bag[g._hit().y].uid==b.loot.recent_uid,"highlight is the real most recent copy")
	_click(g._page_button(-1))
	_check(g._page==1 and g._cell(0).y==18,"previous page uses absolute index")
	_click(g._page_button(1))
	_click(g._tab_rect(1))
	_check(g._indices.is_empty() and g._page==0 and g._pages()==1,"empty filter clamps the page")
	_click(g._tab_rect(0))
	_key(KEY_B)
	_key(KEY_B)
	_key(KEY_F3)
	_check(g._recent==index and g._page==2 and l._worn==original,"filtering, paging and changing wearer leave equipment alone")
	_click(at)
	_click(g._gear_rect(4))
	_check(is_same(b.party[2].build._worn[4],piece) and _copies(piece)==1,"wear the highlighted copy on F3")
	_check(g._recent==-1 and l._worn==original and b.hero.party_index==0,"no stale highlight or active hero change")
	_key(KEY_B)
	b = _start()
	_key(KEY_B)
	_check(g._recent==-1 and g._page==0 and g.owner_index==0,"new run clears the old serial and page")
	_key(KEY_B)
	return true


func _replace() -> bool:
	var b = _start()
	var g = game.gear
	var l = b.loadout
	_fill(l)
	l.claim(42,-1,true)
	l.claim(107)
	var index: int = l.bag.size()-2
	var mail: Dictionary = l.bag[index]
	var ring: Dictionary = l._worn[4]
	var before: float = l.stats.armor
	_key(KEY_B)
	_click(g._bag_rect(index))
	_click(g.ACTION)
	_check(_copies(mail)==1 and l._worn[4]==ring and g._notice.contains("已满"),"full manual equip waits for a slot")
	_motion(g._gear_rect(4).get_center())
	var view: Dictionary = g._comparison(g._selected,g._hit())
	var change: String = g._change_text(42,4,index)
	_check(view.heading.contains("F1 卫士") and view.heading.contains("守护指环") and view.stats.armor==before+2,"prospective wearer, removed item and net armor")
	_check(change.contains("N 格") and change.contains("旧物回到原背包格") and change.contains("护甲 +2"),"destination and net gain before clicking")
	_check(l.stats.armor==before and is_same(l._worn[4],ring),"preview never commits")
	_click(g._gear_rect(4))
	_check(l.stats==view.stats and is_same(l._worn[4],mail) and is_same(l.bag[index],ring),"actual replacement keeps original bag position")
	_drag_item(g._gear_rect(4),g._bag_rect(index))
	_check(is_same(l._worn[4],ring) and is_same(l.bag[index],mail) and l.stats.armor==before,"reverse drag places both exact pieces")
	_click(g._member_rect(2))
	var mage = b.party[2].build
	var base: float = mage.stats.armor
	_button(g._bag_rect(index).get_center(),true)
	_motion(g._gear_rect(4).get_center())
	view = g._comparison(g._drag,g._hit())
	_check(view.heading.contains("F3 火女") and view.stats.armor==base+5,"same mail, full bonus on a free slot")
	_button(g._gear_rect(4).get_center(),false)
	_check(mage.stats==view.stats and is_same(mage._worn[4],mail) and l.stats.armor==before,"only mage receives armor")
	_drag_item(g._gear_rect(4),g._member_rect(0))
	_check(is_same(mage._worn[4],mail) and g.owner_index==2,"portrait is not an invisible unequip area")
	_drag_item(g._gear_rect(4),g._gear_rect(1))
	_check(is_same(mage._worn[1],mail) and mage.gear[4]==-1,"gear to gear drag")
	_drag_item(g._gear_rect(1),g._bag_rect(17))
	_check(is_same(l.bag.back(),mail) and mage.stats.armor==base and _copies(mail)==1,"empty cell stows the same mail")
	_key(KEY_B)
	return true


func _filtered() -> bool:
	var b = _start()
	var g = game.gear
	var l = b.loadout
	l.claim(42)
	l.claim(l.Shop.DRUM_SCROLL)
	var scroll: Dictionary = l.bag.back()
	l.claim(179)
	var drum: Dictionary = l.bag.back()
	drum.cd = 17.5
	drum.charges = 2
	l.claim(188)
	var courier: Dictionary = l.bag.back()
	_key(KEY_B)
	_click(g._tab_rect(3))
	_check(g._indices==[2] and g._item(g._cell(0))==scroll.item,"pure recipe only")
	var before: Array = l._worn.duplicate(true)
	_drag_item(g._bag_rect(0),g._gear_rect(2))
	_check(g._notice.contains("配方卷轴") and l._worn==before,"cannot replace gear with a recipe")
	_drag_item(g._gear_rect(2),g._bag_rect(0))
	_check(l._worn==before and _copies(scroll)==1,"reverse drag also protects recipe")
	_click(g._bag_rect(0))
	_click(g.ACTION)
	_check(g.forge.active and g.forge.selected==scroll.item,"recipe opens the right shop page")
	_key(KEY_C)
	_click(g._tab_rect(2))
	_check(g._indices==[0,1],"passives omit actives and pure scrolls")
	_click(g._tab_rect(1))
	_check(g._indices==[3,4],"active courier scroll is a usable item")
	_drag_item(g._bag_rect(1),g._bag_rect(0))
	_check(is_same(l.bag[3],courier) and is_same(l.bag[4],drum) and is_same(l.bag[2],scroll),"swap two filtered items without touching hidden ones")
	_click(g._bag_rect(0))
	_click(g.ACTION)
	_check(is_same(l._worn[0],courier) and g._indices==[3],"active scroll gets first active slot")
	_click(g._bag_rect(0))
	_check(g._description(g._selected).contains("17.5") and g._description(g._selected).contains("剩余 2 次"),"inventory tooltip shows remaining state")
	_click(g._gear_rect(1))
	_check(is_same(l._worn[1],drum) and drum.cd==17.5 and drum.charges==2 and g._indices.is_empty(),"filtered equip keeps cooldown and charges")
	_key(KEY_B)
	return true


func _confirm_actions() -> bool:
	var b = _start()
	var l = b.loadout
	var g = game.gear
	var gold: int = l.gold
	var potions: Array = l.potions.duplicate()
	l.claim(l.Shop.DRUM_SCROLL)
	l.claim(179)
	l.claim(179)
	var first: Dictionary = l.bag[2]
	var second: Dictionary = l.bag[3]
	second.charges = 1
	second.cd = 9
	_key(KEY_B)
	_click(g._tab_rect(1))
	_click(g._bag_rect(1))
	_click(g.REFILL_BUTTON)
	_check(g._confirm==g.REFILL and first.charges==6 and second.charges==1,"refill requires confirmation")
	_click(g.NO)
	_check(l.bag.size()==4 and second.charges==1,"cancel refill keeps scroll")
	_click(g.REFILL_BUTTON)
	_click(g.YES)
	_check(g._indices==[1,2] and second.charges==6 and second.cd==9 and l.gold==gold,"refill consumes one scroll and refreshes indices")
	_click(g._bag_rect(1))
	var refund: int = l.resale(2)
	_click(g.SELL_BUTTON)
	_check(g._confirm==g.SELL and l.gold==gold,"no optimistic sale")
	_key(KEY_ESCAPE)
	_check(g.visible and l.gold==gold and _copies(second)==1,"Esc cancels the sale")
	_click(g._bag_rect(1))
	_click(g.SELL_BUTTON)
	_click(g.YES)
	_check(l.gold==gold+refund and _copies(second)==0 and _copies(first)==1 and g._indices==[1],"sell only the chosen instance")
	_click(g._bag_rect(0))
	_click(g.TRADE)
	_check(g._confirm==g.SALVAGE and l.potions==potions,"salvage requires confirmation")
	_click(g.NO)
	_click(g.TRADE)
	_click(g.YES)
	_check(l.potions==[potions[0]+1,potions[1]+1] and _copies(first)==0 and g._indices.is_empty(),"one pair of potions and no phantom row")
	_key(KEY_B)
	return true


func _armlet() -> bool:
	var b = _start()
	var a = b.actors[0]
	var l = a.loadout
	var g = game.gear
	l.claim(161,0)
	var piece: Dictionary = l._worn[0]
	piece.toggle = true
	a.refresh_equipment()
	var boosted: Dictionary = l.stats.duplicate()
	var hp: float = a.hero.hp
	_key(KEY_B)
	_click(g._gear_rect(0))
	var off: Dictionary = g._comparison(g._selected,g.EMPTY).stats
	_check(off.max_hp==boosted.max_hp-475 and l.stats==boosted and a.hero.hp==hp,"preview removes active armlet bonus without changing hp")
	_click(g.ACTION)
	_check(l.stats==off and not a.item_effects._armlet and piece.toggle,"unequipping matches the preview without resetting the toggle")
	_click(g._bag_rect(g._recent))
	var on: Dictionary = g._comparison(g._selected,Vector2i(g.GEAR,0)).stats
	_check(on==boosted and l.stats==off and not a.item_effects._armlet,"preview re-equipping the toggled armlet is pure")
	_click(g._gear_rect(0))
	_check(l.stats==boosted and a.item_effects._armlet and _copies(piece)==1,"re-equipping restores exactly the preview")
	_key(KEY_B)
	return true


func _purchase_for_member() -> bool:
	var b = _start()
	var g = game.gear
	var f = g.forge
	var first = b.loadout
	var buyer = b.party[2].build
	first.claim(42,4)
	var spare: Dictionary = first._worn[4]
	first.gold = 2300
	_key(KEY_B)
	_key(KEY_F3)
	_key(KEY_C)
	_click(f._entry_rect(2))
	_check(f._order.price==2300 and f._order.options.size()==1 and f._order.options[0].uid==spare.uid,"teammate's armor visible but protected")
	_click(f.WORN)
	_check(f._order.price==1750 and f._order.slots.is_empty() and f._order.chosen==[spare.uid],"explicit discount never hands product to donor")
	_click(f.BUY)
	_click(f.CANCEL_EQUIP)
	_check(first.gold==2300 and is_same(first._worn[4],spare),"cancel cross-hero payment")
	_click(f._entry_rect(0))
	_click(f.BUY)
	_key(KEY_F1)
	_check(g.owner_index==0 and f._pending.is_empty() and first.gold==2300,"switch invalidates earlier offer")
	_click(f._buyer_rect(2))
	_click(f.BUY)
	_check(g.owner_index==2 and f._pending_slot==4,"buy for inspected member")
	_click(f.EQUIP)
	_check(buyer.gear[4]==42 and first.gold==1750 and is_same(first._worn[4],spare),"new mail belongs to the inspected mage")
	_key(KEY_C)
	_key(KEY_C)
	_click(f._entry_rect(2))
	_check(f._order.price==2300 and f._order.slots.is_empty(),"fresh visit never opts into worn materials")
	_click(f.WORN)
	_check(f._choosing and f._order.options.size()==2,"list distinguishes both pieces of mail")
	_click(f._option_rect(1))
	_click(f.APPLY)
	_click(f.BUY)
	_check(f._pending.price==1750 and f._pending.slots==[4] and buyer.gear[4]==42,"mail credited only with confirmation")
	_click(f.YES)
	_key(KEY_C)
	_check(g.visible and g.owner_index==2 and first.gold==0 and buyer.gear[4]==107 and g.gear_keys[4]=="N","confirmed recipe stays on the viewed hero's fifth key")
	_check(is_same(first._worn[4],spare) and b.hero.party_index==0,"buyer and commander stay separate")
	_key(KEY_B)
	_fill(first)
	first.gold = 550
	for i in 18: first.claim(18)
	_key(KEY_G)
	_click(f.BUY)
	_click(f.YES)
	_key(KEY_C)
	_check(not f.active and g._page==1 and g._recent==first.bag.size()-1 and first.bag.back().item==42,"full buyer's purchase located on return from shop")
	_key(KEY_B)
	return true
