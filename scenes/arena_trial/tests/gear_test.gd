extends SceneTree
## godot --headless --path . --script res://scenes/arena_trial/tests/gear_test.gd
const Loadout = preload("res://scenes/arena_trial/loadout.gd")
const GearPanel = preload("res://scenes/arena_trial/gear_panel.gd")
const Shop = Loadout.Shop
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	for test in [_growth, _stats, _heroes, _potions, _catalogue, _transactions, _automatic, _copies]:
		_check(test.call() == true, "%s reached the end" % test.get_method())
	_check(await _panel() == true, "equipment panel reached the end")
	print("Arena loadout: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(reason)


func _growth() -> bool:
	var l := Loadout.new()
	_check(l.level == 1 and l.points == 1 and l.gold == 625, "fresh run")
	_check(not l.upgrade(-1) and not l.upgrade(3) and not l.upgrade(4), "invalid or locked skill")
	_check(l.upgrade(0) and not l.upgrade(1), "one initial point")
	for wave in range(1, 36):
		var before := l.gold
		l.reward(wave)
		l.reward(wave)
		_check(l.gold == before + Loadout.payout(wave).gold, "one reward per wave")
		if wave == 1:
			_check(l.upgrade(0) and not l.upgrade(0), "second basic rank at 3, third at 5")
		if wave in [4, 9, 14]:
			var stage := [4, 9, 14].find(wave)
			_check(l.level == [6, 11, 16][stage], "boss level")
			_check(l.xp == [2000, 6000, 13500][stage], "cumulative XP")
			_check(l.gold == [1425, 3425, 6425][stage], "cumulative gold")
			_check(l.upgrade(3) and not l.upgrade(3), "ultimate rank available once")
	_check(l.level == 25 and l.xp == 32400, "endless XP capped")
	_check(l.points == 10, "15 total skill points, 5 spent")
	for slot in 3:
		while l.can_upgrade(slot): l.upgrade(slot)
	_check(l.points == 0 and l.ranks == [4, 4, 4, 3], "all skills maxed")
	return true


func _stats() -> bool:
	var l := Loadout.new()
	_check(l.stats.max_hp == 492 and l.stats.max_mp == 351, "mage base stats")
	_check(l.stats.dmg == 43.5 and l.stats.speed == 295, "mage damage and movement")
	l.upgrade(2)
	l.set_embers(10)
	_check(l.stats.ias == 236 and is_equal_approx(l.stats.speed, 339.25), "ember stacks capped at three")
	l.clear_buffs()
	_check(l.stats.ias == 116 and l.stats.speed == 295, "buff expiration")
	for i in [74, 36, Shop.SCEPTER, 85, 44, 24]: l.add_item(i)
	_check(l.stats.max_hp == 492 and not l.stats.scepter, "bag has no stat bonuses")
	for i in 6: _check(l.equip(0), "wear supported gear")
	_check(l.stats.scepter and l.stats.speed == 345, "scepter and unique boot speed")
	_check(l.stats.max_hp == 996 and l.stats.max_mp == 774, "flat and attribute bonuses")
	_check(is_equal_approx(l.stats.regen, 3.87), "additive and percentage mana regeneration")
	var prior := l.stats.duplicate()
	for grade in ["basic", "elite", "boss"]:
		for i in 20:
			_check(l.loot(grade) in Loadout.DROPS[grade], "loot grade")
	_check(l.bag.size() == 60 and l.stats == prior, "unlimited bag, no auto-equip")
	_check(not l.equip(0) and l.bag.size() == 60, "full slots require explicit replacement")
	_check(l.equip(0, 1) and l.bag.size() == 60, "swap with a full loadout")
	return true


func _heroes() -> bool:
	var l := Loadout.new(true)
	_check(l.melee and l.base.primary == "str", "fighter is strength based")
	_check(l.stats.max_hp == 700 and l.stats.max_mp == 260, "fighter resources")
	_check(l.stats.dmg == 60 and l.stats.speed == 310 and l.stats.range == 245, "fighter reach and damage")
	_check(is_equal_approx(l.stats.period, 1.45) and is_equal_approx(l.stats.attack_point, 0.35), "fighter attack pacing")
	l.upgrade(2)
	l.set_embers(3)
	_check(l.stats.ias == 118, "fighter does not gain mage stacks")
	for id in [83, 73, 91]:
		_check(l.add_item(id) and l.equip(0), "wear fighter gear")
	_check(l.stats.dmg == 96 and l.stats.max_hp == 1194, "strength and direct weapon damage")
	_check(l.stats.speed == 360 and l.stats.ias == 150 and l.stats.armor > 8, "boots and shield")
	var snapshot := l.stats.duplicate()
	l.set_melee(false)
	_check(not l.melee and l.stats.dmg == 55.5 and l.ranks[2] == 1, "switch changes primary and keeps ranks")
	l.set_melee(true)
	_check(l.stats == snapshot and l.gear[4] == 91, "switch retains inventory and bonuses")
	l = Loadout.new()
	var proposed := l.stats_for([26])
	_check(l.stats.dmg == 43.5 and proposed.dmg == 52.5, "preview has no side effects")
	l.buy(26)
	l.equip(0)
	_check(l.stats == proposed and l.stats.max_hp == 549 and l.stats.max_mp == 429, "prediction equals actual gear effect")
	_check("攻击 +9" in l.item_effect(2), "tooltip includes direct and primary attack gain")
	l.add_item(74)
	l.equip(0)
	l.add_item(36)
	l.equip(0)
	_check("无额外" in l.item_effect(4), "duplicate boot speed is not counted twice")
	return true


func _potions() -> bool:
	var l := Loadout.new()
	_check(l.potions == [2, 2], "two free bottles of each type")
	l.gold = Loadout.POTION_PRICE
	_check(not l.buy_potion(-1) and not l.buy_potion(2), "invalid potion index")
	_check(l.buy_potion(0) and l.gold == 0 and not l.buy_potion(1), "payment checked before delivery")
	_check(l.potions == [3, 2] and l.bag.is_empty() and l.gear.count(-1) == 6, "potions use separate storage")
	for wave in range(1, 7):
		l.reward(wave)
		l.reward(wave)
		var rewards := floori(wave / 3.0)
		_check(l.potions == [3 + rewards, 2 + rewards], "replenish every third wave once")
	return true


func _catalogue() -> bool:
	for id in Loadout.PRODUCTS:
		var l := Loadout.new()
		var p: int = Shop.ITEMS[id].price
		var order := l.quote(id)
		_check(order.price == p, "ingredients add up to catalogue price")
		l.gold = p
		for part in order.missing:
			_check(l.buy(part), "available component")
		_check(l.gold == 0 and l.quote(id).price == 0, "exact price paid")
		_check(l.buy(id) and l.bag.size() == 1 and l.bag[0].item == id, "craft exactly one")
		_check(l.sell(0) and l.gold == floori(p * 0.5), "half-price refund")
		_check(not l.sell(0), "cannot sell twice")
	return true


func _transactions() -> bool:
	var l := Loadout.new()
	l.add_item(41)
	l.add_item(41)
	_check(l.quote(Shop.BKB).price == 2375, "one 1600 hammer credit")
	l.gold = 2374
	var before := l.bag.duplicate(true)
	_check(not l.buy(Shop.BKB) and not l.buy(191) and not l.buy(-1), "insufficient or unsupported")
	_check(l.gold == 2374 and l.bag == before, "failed purchases have no side effects")
	l.gold += 1
	_check(l.buy(Shop.BKB) and l.gold == 0 and l.bag[0].item == 41, "only one hammer consumed")
	l = Loadout.new()
	for id in [24, 39, 18, 21, 31, 36]:
		l.add_item(id)
		l.equip(0)
	l.add_item(180)
	var order := l.quote(Shop.DRUM, true)
	_check(order.price == 0 and order.slots == [3, 2], "intermediate bracer and robe credited once")
	_check(l.quote(Shop.DRUM).price == 975, "worn gear excluded by default")
	_check(not l.buy(Shop.DRUM, true) and l.gear[3] == 39 and l.bag.size() == 1, "explicit confirmation")
	_check(l.buy(Shop.DRUM, true, true) and l.gear[3] == Shop.DRUM, "replace first consumed slot")
	_check(l.gear[2] == -1 and l.bag.is_empty(), "all reserved components consumed")
	_check(not l.activate(3), "only first two slots are active")
	_check(l.sell(3, true) and l.gear[3] == -1 and l.gold == 1550, "sell directly from slot")
	return true


func _automatic() -> bool:
	var l := Loadout.new()
	l.add_item(18)
	l.equip(0, 0)
	l.plan(26)
	l.add_item(21)
	l.add_item(29)
	l.reward(1)
	_check(l.gear[0] == 18 and l.bag.size() == 2, "automatic crafting never consumes equipped parts")
	l.add_item(18)
	_check(l.bag.size() == 3, "collect during combat without crafting")
	l.reward(2)
	_check(l.bag.size() == 1 and l.bag[0].item == 26 and l.target == -1, "craft once at preparation")
	l.plan(85)
	l.buy(48)
	l.buy(44)
	_check(l.bag.size() == 2 and l.bag[1].item == 85, "auto craft after a purchase")
	return true


func _copies() -> bool:
	var l := Loadout.new()
	for id in [Shop.DRUM, Shop.DRUM, Shop.BKB]:
		l.add_item(id)
	l.equip(0, 0)
	l.equip(1, 1)
	var base_speed: float = l.stats.speed
	_check(l.activate(0) and not l.activate(0) and l.charges(0) == 5, "drum spends one charge")
	_check(l.stats.speed > base_speed and l.drum_buff == 6, "drum buff")
	_check(l.activate(1) and l.immune == 10 and l.item_cd(1) == 80, "immunity first use")
	l.tick(6)
	_check(l.stats.speed == base_speed and l.immune == 4, "buff timers separate")
	l.unequip(0)
	l.equip(0, 0)
	_check(l.charges(0) == 6 and l.item_cd(0) == 0, "second drum is independent")
	l.reward(1)
	l.equip(0, 0)
	_check(l.charges(0) == 5 and l.item_cd(0) == 4, "bag cooldown and break credit retained")
	_check(l.item_cd(1) == 54 and l.immune == 0, "credit once per wave")
	l.add_item(180)
	_check(l.recharge(0, true) and l.item_cd(0) == 4 and l.charges(0) == 6, "scroll keeps cooldown")
	_check(not l.recharge(0, true) and l.gold == 825, "no charge for a full drum")
	l.swap_slots(0, 1)
	_check(not l.activate(0) and l.item_cd(0) == 54, "moving keeps cooldown")
	l.tick(54)
	_check(l.activate(0) and l.immune == 9 and l.item_cd(0) == 75, "second immunity")
	return true


func _panel() -> bool:
	var l := Loadout.new()
	var view := GearPanel.new()
	root.add_child(view)
	view.open(l)
	await process_frame
	await process_frame
	_check(view.visible and not view._actions.is_empty(), "draw shop")
	_check(view._preview().stats.dmg == 52.5, "catalogue preview includes primary attribute")
	await _click(view, 400, 380)
	_check(view._details and view._actions.size() == 7, "stat sheet captures input")
	await _click(view, 1110, 603)
	_check(view._preview().slot == 5 and l.gear[5] == -1, "compare slot without equipping")
	await _click(view, 1084, 78)
	_check(not view._details and view.visible, "return from sheet to shop")
	await _click(view, 1093, 635)
	await _click(view, 160, 638)
	_check(l.gear[2] == 26 and l.gold == 155, "buy and equip in shop")
	await _click(view, 219, 171)
	_check(view._preview().stats.dmg == 43.5, "preview removal of the selected item")
	await _click(view, 211, 638)
	await _click(view, 424, 172)
	_check(l.gear[2] == -1 and l.gear[5] == 26, "move into empty gear slot")
	await _click(view, 101, 638)
	_check(l.gear[5] == -1 and l.bag.size() == 1, "remove via panel")
	await _click(view, 84, 301)
	await _click(view, 357, 638)
	_check(l.bag.is_empty() and l.gold == 390, "sell from bag via panel")
	await _click(view, 1100, 635)
	_check(l.bag.is_empty() and l.gold == 390, "insufficient funds via panel")
	await _click(view, 865, 635)
	await _click(view, 1142, 314)
	_check(l.target == 26 and l.gold == 225 and l.bag[0].item == 18, "set plan and buy a material")
	await _click(view, 865, 635)
	_check(l.target == -1, "cancel plan")
	l.add_item(41)
	l.equip(1, 0)
	l.gold = 2375
	await _click(view, 603, 485)
	await _click(view, 1090, 264)
	var preview := view._preview()
	_check(not preview.selectable and preview.stats.dmg == l.stats.dmg, "craft preview deducts the equipped hammer")
	await _click(view, 1100, 635)
	_check(not view._pending.is_empty() and l.gear[0] == 41, "wait for explicit confirmation")
	await _click(view, 523, 516)
	_check(view.visible and l.gold == 2375, "dismiss confirmation without paying")
	await _click(view, 1100, 635)
	await _click(view, 740, 519)
	_check(l.gold == 0 and l.gear[0] == Shop.BKB, "confirm replacement")
	_check(l.stats == preview.stats, "craft stats match preview")
	await _click(view, 369, 638)
	_check(l.gold == 1987 and l.gear[0] == -1, "sell from equipped slot")
	await _click(view, 532, 618)
	await _click(view, 654, 618)
	_check(l.potions == [3, 3] and l.gold == 1987 - Loadout.POTION_PRICE * 2, "buy either potion in shop")
	for id in l._catalogue: l.add_item(id)
	l.add_item(Shop.DRUM)
	view.queue_redraw()
	await process_frame
	await process_frame
	await _click(view, 427, 248)
	await _click(view, 427, 248)
	_check(view._bag_page == 2, "all item types reachable through pages")
	await _click(view, 78, 290)
	_check(view._index >= 0 and l.bag[view._index].item == view._bag_groups().keys()[24], "item on third page selectable")
	view._command("bag", view._group(Shop.DRUM).front())
	await process_frame
	await process_frame
	await _click(view, 389, 545)
	_check(view._index == l.bag.size() - 1, "inspect a specific duplicate")
	await _click(view, 83, 164)
	_check(l.gear[0] == Shop.DRUM, "swap specific copy into a chosen active slot")
	l.activate(0)
	view.queue_redraw()
	await process_frame
	await process_frame
	await _click(view, 364, 598)
	_check(l.charges(0) == 6 and l.item_cd(0) == 30.0, "recharge from the panel")
	for id in Loadout.PRODUCTS:
		view._command("catalogue", id)
		await process_frame
		await process_frame
		_check(view._preview().id == id, "preview follows each recipe")
	await _click(view, 1170, 48)
	_check(not view.visible, "return to ready")
	view.open(Loadout.new(true))
	await process_frame
	await process_frame
	_check(view._preview().id == 24 and view._preview().stats.dmg == 69, "fighter uses strength preview")
	_check("碎阵锤" in view._description(Shop.SCEPTER), "fighter-specific scepter description")
	view.queue_free()
	await process_frame
	return true


func _click(view: GearPanel, x: float, y: float) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = view.get_global_transform_with_canvas() * Vector2(x, y)
	view._input(event)
	await process_frame
	await process_frame
