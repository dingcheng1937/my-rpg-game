extends "res://scenes/hunt/tests/gear_ui_test.gd"
## --headless --path . --script res://scenes/hunt/tests/forge_ui_test.gd
const Forge = preload("res://scenes/hunt/forge_panel.gd")
const Items = Forge.Items
var shop := ui.forge


func _run() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	root.add_child(ui)
	_check(_catalogue(), "catalogue completed")
	_check(_layout(), "descriptions fit")
	await _native_search()
	_check(_purchase(), "purchase flow completed")
	_check(_recipes(), "recipe flow completed")
	_check(_sell_and_refill(), "sale and refill flow completed")
	if "--preview" in OS.get_cmdline_user_args():
		await _preview()
	ui.queue_free()
	await create_timer(0.28).timeout
	print("Hunt forge UI: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures else 0)


func _search(query: String) -> void:
	shop.search.text = query
	shop.search.text_changed.emit(query)


func _layout() -> bool:
	var issues := []
	for id in Items.IDS:
		var text := Items.desc(id)
		var label := Items.title(id).trim_suffix("卷轴") if Items.scroll(id) else Items.title(id)
		if ui._font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > 114: issues.append(["name", id])
		if ui._wrapped(text, 13, 465).size() > 2: issues.append(["forge", id])
		if ui._wrapped(text, 13, 386).size() > 3: issues.append(["bag", id])
		if ui._wrapped(text, 13, 290).size() > 4: issues.append(["chest", id])
	_check(issues.is_empty(), "long descriptions: %s" % str(issues))
	return true


func _native_search() -> void:
	ui.open_forge(run)
	await process_frame
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = Forge.SEARCH.get_center()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		ui.handle_input(click)
		root.push_input(click, true)
	for character in "黑皇杖":
		var event := InputEventKey.new()
		event.pressed = true
		event.unicode = character.unicode_at(0)
		ui.handle_input(event)
		root.push_input(event, true)
	await process_frame
	_check(shop.search.text == "黑皇杖" and shop.selected == 35, "native Chinese text entry")
	_key(KEY_ESCAPE)
	_key(KEY_B)


func _catalogue() -> bool:
	ui.open_inventory(run)
	_key(KEY_C)
	_check(shop.active and shop.search.visible and shop.listing == Items.IDS, "C opens the entire catalogue")
	_click(shop._pager(Forge.PAGE, 1).get_center())
	_check(shop.page == 1, "next page")
	_button(shop._entry_rect(0).get_center(), true, MOUSE_BUTTON_WHEEL_UP)
	_check(shop.page == 0, "wheel pages catalogue")
	for i in 12:
		_click(shop._group_rect(i).get_center())
		var right := true
		for id in Items.IDS:
			var include: bool = Items.active(id) if i == 11 else (i == 0 or Items.category(id) == i - 1)
			if shop.listing.has(id) != include: right = false
		_check(right, "group %d" % i)
	_click(shop._group_rect(0).get_center())
	_click(Forge.SECRET.get_center())
	_check(60 in shop.listing and 134 in shop.listing and 47 not in shop.listing, "secret stock includes dependent recipes")
	_click(Forge.SECRET.get_center())
	_click(Forge.FILTER.get_center())
	_check(not shop.listing.is_empty() and shop.listing.all(func(id): return not Items.parts(id).is_empty()), "recipes only")
	_click(Forge.FILTER.get_center())
	_search("BKB")
	_check(shop.selected == 35, "alias search")
	_search("大根")
	_check(shop.listing.has(118) and shop.listing.has(122), "find all Dagon levels")
	_search("桃子")
	_click(Forge.BUY.get_center())
	_check(shop.selected==190 and shop._pending.is_empty() and Items.price(190)==0,"reference records unavailable")
	_search("护腕")
	_check(shop.selected == 24 and shop.listing.has(27), "exact Chinese result first")
	_search("不存在的物品")
	_check(shop.listing.is_empty() and shop.selected == -1, "no results")
	_click(Vector2(376,444))
	_check(shop.listing == Items.IDS, "reset filters")
	shop.search.edit()
	_key(KEY_B)
	_check(shop.active and ui.visible, "text focus suppresses hotkeys")
	_key(KEY_ESCAPE)
	_key(KEY_C)
	_check(ui.visible and not shop.active, "C returns to bag")
	_key(KEY_B)
	return true


func _purchase() -> bool:
	run = Loadout.new()
	ui.open_forge(run)
	_search("不朽之守护")
	_click(Forge.BUY.get_center())
	_check(shop._pending.is_empty(), "no purchase for boss loot")
	_search("圣剑")
	run.gold = 7000
	_click(Forge.BUY.get_center())
	_check(shop._pending.is_empty() and shop._order.restricted == [51,60], "remote purchase blocked with enough gold")
	run.near_shop = true
	ui.open_forge(run)
	_check(60 in shop.listing and 47 not in shop.listing, "walking up to the merchant highlights exclusive goods")
	_click(Forge.SECRET.get_center())
	_check(shop.listing == Items.IDS, "merchant still sells basics")
	_search("圣剑")
	_click(Forge.BUY.get_center())
	_check(not shop._pending.is_empty(), "vendor permits purchase")
	run.near_shop = false
	_click(Forge.YES.get_center())
	_check(run.gold == 7000 and run.bag.is_empty(), "leaving the vendor invalidates the quote")
	run.near_shop = true
	shop._quote()
	run.gold = 0
	_click(Forge.BUY.get_center())
	_check(shop._pending.is_empty(), "unaffordable orders are blocked")
	run.near_shop = false
	_search("速度之靴")
	run.gold = 600
	_click(Forge.BUY.get_center())
	_check(not shop._pending.is_empty() and run.gold == 600, "confirm before spending")
	_click(Forge.NO.get_center())
	_check(shop._pending.is_empty() and run.gold == 600 and run.bag.is_empty(), "cancel purchase")
	_click(Forge.BUY.get_center())
	_click(Forge.YES.get_center())
	_check(run.gold == 600 - Items.price(36) and run.bag.size() == 1 and run.bag.front().item == 36, "buy component")
	_key(KEY_C)
	_click(_bag(0))
	_click(GearPanel.SWITCH.get_center())
	_check(shop.selected == 36 and 77 in shop._upgrades(), "selected bag item opens its recipes")
	_click(shop._link_rect(0, true).get_center())
	_check(36 in Items.parts(shop.selected), "up to a product")
	_click(Forge.BACK.get_center())
	_check(shop.selected == 36, "go back")
	_key(KEY_B)
	_check(not ui.visible and not shop.active, "B closes shop")
	return true


func _recipes() -> bool:
	run = Loadout.new()
	run.gold = 10000
	run.claim(36, 3)
	run.claim(40)
	ui.open_forge(run)
	_search("相位鞋")
	_check(shop.selected == 77 and shop._order.missing.count(40) == 1, "uses only one copy of an owned part")
	_check(shop._order.slots.is_empty() and shop._order.missing.has(36), "worn slot protected")
	_click(Forge.WORN.get_center())
	_check(shop._order.slots == [3] and shop._order.price == Items.price(40), "take worn ingredient only with opt-in")
	_click(Forge.BUY.get_center())
	_key(KEY_ESCAPE)
	_check(run.gold == 10000 and run.bag.size() == 1 and run.gear[3] == 36, "cancel keeps all ingredients")
	_click(Forge.BUY.get_center())
	_click(Forge.YES.get_center())
	_check(run.gold == 10000 - Items.price(40) and run.gear[3] == 77 and run.bag.is_empty(), "replace worn slot on craft")
	_search(Items.title(122))
	_check(shop._order.missing.count(123) == 5 and shop._order.rows.size() > Forge.ROWS, "multi-tier materials")
	_click(shop._pager(Forge.ROW_PAGE, 1).get_center())
	_check(shop._row_page == 1, "page ingredient list")
	_click(shop._link_rect(0, false).get_center())
	_check(shop.selected == 121, "down to intermediate")
	_button(Vector2(200, 200), true, MOUSE_BUTTON_RIGHT)
	_check(shop.selected == 122 and shop._row_page == 1, "right click restores recipe page")
	_click(Forge.BUY.get_center())
	run.claim(123)
	_click(Forge.YES.get_center())
	_check(run.bag.size() == 1 and run.bag[0].item == 123, "changed quote requires new confirmation")
	var balance := run.gold
	_click(Forge.BUY.get_center())
	_click(Forge.YES.get_center())
	_check(run.gold == balance - Items.price(122) + Items.price(123) and run.bag.size() == 1 and run.bag[0].item == 122, "craft all missing tiers")
	return true


func _sell_and_refill() -> bool:
	run = Loadout.new()
	run.gold = 0
	run.claim(179, 0)
	run.claim(180)
	run.claim(205, 3)
	run.claim(18)
	run.activate(0)
	ui.open_inventory(run)
	_click(_gear(0))
	_click(GearPanel.REFILL_BUTTON.get_center())
	_click(GearPanel.YES.get_center())
	_check(run.bag.size() == 1 and run.charges(0) == 6 and run.gold == 0, "use owned scroll to recharge")
	_click(_gear(3))
	_click(GearPanel.SELL_BUTTON.get_center())
	_check(not ui._confirm and run.gear[3] == 205, "boss loot cannot be sold")
	_click(_bag(0))
	_click(GearPanel.SELL_BUTTON.get_center())
	_click(GearPanel.NO.get_center())
	_check(run.bag.size() == 1 and run.gold == 0, "cancel sale")
	_click(GearPanel.SELL_BUTTON.get_center())
	_click(GearPanel.YES.get_center())
	_check(run.bag.is_empty() and run.gold == floori(Items.price(18) * 0.5), "bag sale")
	_click(_gear(0))
	_click(GearPanel.SELL_BUTTON.get_center())
	_click(GearPanel.YES.get_center())
	_check(run.gear[0] == -1 and run.gold == floori(Items.price(18) * 0.5) + floori(Items.price(179) * 0.5), "equipped sale")
	return true


func _preview() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	run = Loadout.new()
	run.gold = 8388
	run.claim(179, 0)
	run.claim(36, 2)
	run.claim(18, 3)
	run.claim(40)
	run.claim(123)
	run.activate(0)
	ui.open_inventory(run)
	_click(_gear(0))
	await _snapshot("active")
	ui.open_forge(run)
	shop._choose(77)
	_click(Forge.WORN.get_center())
	_move(Vector2(55, 55))
	await _snapshot("forge")
	_search(Items.title(122))
	_click(Forge.BUY.get_center())
	await _snapshot("confirm")
	_click(Forge.NO.get_center())
	_search("达贡")
	await _snapshot("search")
	_search("弗拉迪米尔")
	await _snapshot("long")
	_search("守护指环")
	await _snapshot("links")
	ui.open_chest(run, [156, 161, 178], 3, 10)
	await _snapshot("extended")
