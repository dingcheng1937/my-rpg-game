extends SceneTree
## Godot --headless --path . --script res://scenes/frontline/tests/shop_test.gd
const Shop = preload("res://scenes/frontline/shop.gd")
const ShopPanel = preload("res://scenes/frontline/shop_panel.gd")
var checks := 0
var failed := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music:
		music.stop()
		# Let the audio thread release the project's autoplay stream on short runs.
		for frame in 12: await physics_frame
	for test in [_catalogue, _recipes, _branches, _attributes, _capacity, _sale, _pages, _routes,
			_attribute_routes, _scepter, _variants, _storage, _courier_and_peaches]:
		_check(test.call() == true, "%s completed" % test.get_method())
	print("Frontline shop: %d checks, %d failure(s)" % [checks,failed])
	quit(1 if failed else 0)


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(reason)


func _catalogue() -> bool:
	var seen := {}
	for category in Shop.CATEGORIES.size():
		var listing := Shop.in_category(category)
		_check(not listing.is_empty(), "Category has entries: "+Shop.CATEGORIES[category])
		for index in listing:
			_check(not seen.has(index), "A catalogue item appears on one page")
			seen[index] = true
	_check(seen.size() == Shop.ITEMS.size() - 2, "All buyable items reachable from catalogue")
	var ids := {}
	for i in Shop.ITEMS.size():
		var item: Dictionary = Shop.ITEMS[i]
		_check(seen.has(i) == Shop.quote([],i).available, "Visible catalogue agrees with purchase availability")
		_check(not ids.has(item.id) and item.icon and not item.desc.is_empty(), "Item metadata for "+item.name)
		ids[item.id] = true
		_check(item.parts.is_empty() != Shop.PRODUCTS.has(i), "Only completed equipment has a recipe")
		var total := 0
		for part in item.parts:
			_check(Shop.upgrades(part).has(i), "Reverse link for "+item.name)
			total += Shop.ITEMS[part].price
		if not item.parts.is_empty():
			_check(item.parts.size() >= 2 and item.parts.size() <= 6 and total == item.price, "Recipe total for "+item.name)
	_check(Shop.ITEMS.size() == 192 and Shop.PRODUCTS.size() == 88, "Catalogue and recipe counts")
	_check(Shop.search("A 杖") == [Shop.SCEPTER] and Shop.search("BKB") == [Shop.BKB], "Common aliases")
	_check(Shop.search("dAgOn") == [118,119,120,121,122] and Shop.search("无此装备").is_empty(), "Search grouped levels")
	return true


func _recipes() -> bool:
	for product in Shop.PRODUCTS:
		var item: Dictionary = Shop.ITEMS[product]
		var bag := []
		var order := Shop.quote(bag,product)
		_check(order.price == item.price and bag.is_empty(), "No mutation on quote for "+item.name)
		var purchase := Shop.buy(bag,item.price,product)
		if not order.available:
			_check(product == Shop.GREATER_PEACH and not purchase.ok and bag.is_empty(), "Special-mode recipe is display only")
			continue
		_check(purchase.ok and purchase.coins == 0 and bag == [product], "Buy finished "+item.name)
		# Reverse small recipes to exercise scroll-first purchases. Large upgrades
		# must finish intermediate tiers before more than six pieces accumulate.
		var parts: Array = order.missing.duplicate()
		if parts.size() <= Shop.SLOTS: parts.reverse()
		var coins: int = item.price
		bag.clear()
		for part in parts:
			purchase = Shop.buy(bag,coins,part)
			_check(purchase.ok,"Buy ingredient of "+item.name)
			coins = purchase.coins
		_check(bag == [product] and coins == 0, "Automatic assembly of "+item.name)
	return true


func _branches() -> bool:
	var bag := [2]
	var order := Shop.quote(bag,7)
	_check(order.parts_due == [0,140,200] and order.price == 340,"One armor cannot count twice")
	_check(Shop.buy(bag,340,7).ok and bag == [7],"Second armor and scroll are purchased together")
	bag = [3,4,16]
	order = Shop.quote(bag,10)
	_check(order.parts_due == [335,0,0] and order.missing == [5,14], "Credit a partly assembled branch")
	_check(Shop.buy(bag,335,10).ok and bag == [10], "Nested upgrade consumes all reserved parts")
	bag = [4,16,3,14]
	_check(Shop.buy(bag,125,5).ok and bag == [10],"Last ingredient triggers two upgrades")
	bag = [9,0,0,4]
	_check(Shop.buy(bag,325,11).ok and bag == [0,4,11],"Only the required quantities are consumed")
	return true


func _attributes() -> bool:
	var prices := [165,150,150,150,50,500,525,485,470,210,170,155]
	var lowest: int = Shop.ITEMS[0].price
	for item in Shop.ITEMS:
		if item.price > 0: lowest = mini(lowest,item.price)
	_check(Shop.MIN_PRICE == lowest, "Shop highlight matches the cheapest item")
	for i in prices.size():
		_check(Shop.ITEMS[18+i].price == prices[i], "Attribute price for index %d" % (18+i))
	_check(Shop.ITEMS[18].mods == {"str":2,"agi":2,"intel":2}, "Shared ring grants two of each stat")
	_check(Shop.ITEMS[22].mods == {"str":1,"agi":1,"intel":1}, "Branch grants one of each stat")
	_check(Shop.ITEMS[23].mods == {"ias":15}, "Attack speed glove grants 15")
	for i in 3:
		var item: Dictionary = Shop.ITEMS[24+i]
		var primary: String = ["str","agi","intel"][i]
		var expected := {"str":3,"agi":3,"intel":3,"dmg":3}
		expected[primary] = 6
		_check(item.mods == expected and Shop.ITEMS[19+i].mods[primary] == 3, "Primary stat for "+item.name)
		_check(item.parts == [18,19+i,27+i], "Ring, primary stat and matching scroll for "+item.name)
		var bag := [18,18,19+i]
		var order := Shop.quote(bag,24+i)
		_check(order.missing == [27+i] and order.price == prices[9+i], "Deduct exactly one ring and component")
		_check(Shop.buy(bag,order.price,27+i).ok and bag == [18,24+i], "Preserve spare ring on assembly")
		_check(Shop.sell(bag,0,1).coins == floori(item.price*0.5), "Finished item refunds half rounded down")
	return true


func _capacity() -> bool:
	var bag := [2,2,3,4,4,5]
	var original := bag.duplicate()
	for index in [-1,0,6,Shop.ITEMS.size()]:
		var result := Shop.buy(bag,1000,index)
		_check(not result.ok and result.coins == 1000 and bag == original, "Invalid or full purchase is atomic")
	var denied := Shop.buy(bag,199,7)
	_check(not denied.ok and denied.coins == 199 and bag == original, "No consumed parts on insufficient funds")
	_check(Shop.buy(bag,200,13).ok and bag == [3,4,4,5,7], "Full inventory accepts combining scroll")
	bag = [0,0,2,2,3,4]
	_check(Shop.buy(bag,265,6).ok and bag == [0,2,2,3,4,6], "Full inventory can upgrade one part")
	bag = [19,27,20,28,22,23]
	original = bag.duplicate()
	_check(not Shop.buy(bag,164,18).ok and bag == original, "Shared ring cannot consume either branch if short")
	_check(Shop.buy(bag,165,18).ok and bag == [20,28,22,23,24], "Single ring completes only the first matching recipe")
	bag = [22,22,22,22,22,21]
	_check(Shop.buy(bag,320,26).ok and bag == [22,22,22,22,22,26], "Finish attribute item at full capacity")
	return true


func _sale() -> bool:
	var bag := [0,2,0]
	for slot in [-1,3]:
		var refused := Shop.sell(bag,117,slot)
		_check(not refused.ok and refused.coins == 117 and bag == [0,2,0],"Bad sale slot keeps inventory")
	var sale := Shop.sell(bag,117,2)
	_check(sale.ok and sale.coins == 169 and bag == [0,2], "Remove selected slot and round half price down")
	return true


func _pages() -> bool:
	var panel := ShopPanel.new()
	_check(panel.quick_item(-1) == -1 and panel.quick_item(6) == -1, "No out-of-page shortcuts")
	for slot in 6: _check(panel.quick_item(slot) == slot, "Default shop shortcuts")
	panel.browse(1)
	for slot in 6: _check(panel.quick_item(slot) == 18+slot, "Attribute page shortcuts")
	panel.inspect_slot(0,[28])
	_check(panel.sale_slot == 0 and panel.quick_item(1) == 19, "Attribute scroll keeps page and sale selection")
	panel.browse(0)
	_check(panel.sale_slot == -1 and panel.quick_item(1) == 1, "Changing pages clears sale selection")
	var mods: Dictionary = Shop.ITEMS[25].mods
	var summary := panel.attribute_summary("wind_hunter",mods)
	_check(summary.contains("生命+57") and summary.contains("法力+39") and summary.contains("护甲+0.86")
			and summary.contains("回蓝+0.12/秒"),
			"Derived stats are shown for the entire item")
	_check(summary.contains("攻击+9") and panel.attribute_summary("ninja_mage",mods).contains("攻击+6"),
			"Primary attack and flat attack are both counted once")
	return true


func _routes() -> bool:
	for hero in ["ninja_mage","wind_hunter"]:
		var bag := []
		var coins := 150
		_check(Shop.next_purchase(hero,bag,0) == -1, "AI cannot spend money it lacks")
		for step in 150:
			var index := Shop.next_purchase(hero,bag,coins)
			if index != -1:
				var tx := Shop.buy(bag,coins,index)
				_check(tx.ok and tx.coins >= 0 and bag.size() <= Shop.SLOTS,"AI uses legal transactions")
				coins = tx.coins
			coins += 35
		bag.sort()
		_check(bag == Shop.CORE_PRODUCTS, "Original AI completes the core loadout for "+hero)
		_check(Shop.next_purchase(hero,bag,coins) == -1, "AI stops after completing its route")
	return true


func _attribute_routes() -> bool:
	for hero in ["ninja_mage","wind_hunter"]:
		var mage: bool = hero == "ninja_mage"
		var opening := [21,18,29] if mage else [20,18,28]
		var bag := []
		for piece in opening:
			var price: int = Shop.ITEMS[piece].price
			_check(Shop.next_purchase(hero,bag,price-1,true) == -1, "Save for the next opening component")
			_check(Shop.next_purchase(hero,bag,price,true) == piece, "Primary attribute before ring and scroll")
			_check(Shop.buy(bag,price,piece).ok, "Opening uses normal transaction rules")
		_check(bag == [26 if mage else 25], "Opening combines into one slot")
		var coins := 0
		for step in 150:
			coins += 35
			var index := Shop.next_purchase(hero,bag,coins,true)
			if index == -1: continue
			var tx := Shop.buy(bag,coins,index)
			_check(tx.ok and tx.coins >= 0 and bag.size() <= Shop.SLOTS, "Attribute route respects capacity and income")
			coins = tx.coins
		bag.sort()
		var goal := [6,7,8,10,11,26] if mage else [6,7,9,10,11,25]
		_check(bag == goal and Shop.next_purchase(hero,bag,9999,true) == -1, "No stalled upgrades in "+hero+" loadout")
	_check(Shop.next_purchase("ninja_mage",[22,22,2,2,22,23],200,true) == 13, "Skip unavailable slots and upgrade held armor")
	return true


func _scepter() -> bool:
	var bag := [31,33,34,22,22,22]
	var before := bag.duplicate()
	var order := Shop.quote(bag,Shop.SCEPTER)
	_check(order.price == 1000 and order.missing == [32] and order.parts_due == [0,1000,0,0], "Fourth scepter component")
	_check(not Shop.has_scepter(bag) and bag == before, "Parts alone do not empower the ultimate")
	_check(not Shop.buy(bag,999,Shop.SCEPTER).ok and bag == before, "Cannot spend unearned gold")
	_check(Shop.buy(bag,1000,32).ok and Shop.has_scepter(bag) and bag.size() == 4, "Fourth part assembles in full bag")
	var item: Dictionary = Shop.ITEMS[Shop.SCEPTER]
	_check(item.price == 4200 and item.mods == {"str":10,"agi":10,"intel":10,"hp":200,"mp":150}, "Scepter stats")
	_check(Shop.sell(bag,0,3).coins == 2100 and not Shop.has_scepter(bag), "Selling removes the upgrade")
	_check(Shop.ITEMS[Shop.BKB].price == 3975 and Shop.ITEMS[Shop.BKB].mods == {"str":10,"dmg":24}, "Immunity item")
	return true


func _variants() -> bool:
	var boots: int = Shop.TREADS[0]
	var paths := Shop.recipes(boots)
	_check(paths == [[36,37,23],[36,38,23],[36,39,23]], "Three component paths")
	for i in 3:
		var bag := [36,37+i,22,22,22,22]
		var order := Shop.quote(bag,boots)
		_check(order.price == 500 and order.variant == i and order.selected_parts == paths[i], "Prefer owned attribute")
		_check(Shop.buy(bag,500,boots).ok and bag.back() == Shop.TREADS[i], "Craft matching stat boots")
		bag = [36,37]
		var explicit := Shop.buy(bag,950,boots,i)
		_check(explicit.ok and bag.back() == Shop.TREADS[i], "Explicit recipe wins")
		_check(explicit.coins == (450 if i == 0 else 0), "Variant pricing only credits matching components")
	var untouched := [36,37]
	_check(not Shop.buy(untouched,5000,boots,3).ok and untouched == [36,37], "Invalid recipe is atomic")
	return true


func _storage() -> bool:
	var bag := [31,32,33,0,0,0]
	var before := bag.duplicate()
	for bad in [-1,Shop.ITEMS.size(),2]:
		_check(not Shop.insert(bag,bad) and bag == before, "No loss on refused storage transfer")
	_check(Shop.insert(bag,34) and bag == [0,0,0,Shop.SCEPTER], "Storage transfer may resolve a full bag")
	bag = [123,123,123,123,123,26]
	_check(Shop.insert(bag,34) and bag == [122], "One delivery triggers five tiers")
	bag = [106,157,44,47]
	_check(Shop.insert(bag,177) and bag == [156], "Recursive assembly does not depend on catalogue order")
	bag = [22,22,70,168]
	_check(Shop.quote(bag,167).missing == [22], "Repeated branch counted separately")
	_check(Shop.insert(bag,22) and bag == [167], "Five-part recipe with three matching materials")
	return true


func _courier_and_peaches() -> bool:
	var bag := [Shop.COURIER]
	var order := Shop.quote(bag,Shop.FLYING_COURIER)
	_check(order.price == 220 and order.missing == [Shop.FLIGHT], "Owned courier reduces cost to the flight scroll")
	_check(Shop.buy(bag,220,Shop.FLIGHT).ok and bag == [Shop.FLYING_COURIER], "Courier combines with upgrade")
	_check(Shop.search("桃") == [Shop.PEACH,Shop.GREATER_PEACH], "Special-mode notes are searchable")
	for i in [Shop.PEACH,Shop.GREATER_PEACH]:
		var result := Shop.buy(bag,1000,i)
		_check(not result.ok and result.coins == 1000 and bag == [Shop.FLYING_COURIER], "No special-mode purchases")
	for i in 5:
		_check(Shop.insert(bag,Shop.PEACH) and not bag.has(Shop.GREATER_PEACH), "Every peach is counted once")
	_check(Shop.insert(bag,Shop.PEACH) and bag == [Shop.FLYING_COURIER,Shop.GREATER_PEACH],
			"Sixth matching material triggers a full-bag merge")
	_check(Shop.ITEMS[Shop.SPELL_SHIELD].id == "sphere", "Spell shield points to the combined sphere")
	return true
