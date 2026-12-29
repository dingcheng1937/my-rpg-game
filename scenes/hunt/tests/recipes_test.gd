extends SceneTree
## godot --headless --path . --script res://scenes/hunt/tests/recipes_test.gd
const Items = preload("res://scenes/hunt/items.gd")
const Loadout = preload("res://scenes/hunt/loadout.gd")

var checks := 0
var failures := 0
var crafted := 0
var nested := 0
var repeated := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, reason: String) -> void:
	checks += 1
	if value: return
	failures += 1
	push_error(reason)


func _run() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	_check(_images(), "atlas checks reached the end")
	_check(Items.IDS.filter(func(id): return Items.active(id)).size()==69,"active item count including consumables")
	_check(Items.IDS.filter(func(id): return Items.price(id)>0).size()==182,"purchasable count")
	_check(Items.mods(67).is_empty() and Items.mods(70).is_empty() and not Items.mods(167).has("regen"),"proc items do not also grant lane bonuses")
	for i in 5:
		_check(Items.mods(118+i).intel==16+3*i,"Dagon intelligence includes all stats")
	for id in Items.IDS:
		if id in Items.REFERENCE:
			var run := Loadout.new()
			_check(run.offer(id).is_empty() and not run.forge(id) and not run.claim(id), "unavailable in normal play %d" % id)
			continue
		if Items.parts(id).is_empty():
			_check(_single(id), "item %d" % id)
		else:
			_check(_recipe(id), "recipe %d" % id)
	_check(crafted == 80 and nested > 0 and repeated > 0, "all live recipe types exercised")
	_vendors()
	_check(_resale(), "chest material accounting")
	print("Hunt recipes: %d items, %d crafted, %d multilevel, %d repeated, %d checks, %d failures" % [
		Items.IDS.size(), crafted, nested, repeated, checks, failures])
	await create_timer(0.28).timeout
	quit(1 if failures else 0)


func _vendors() -> void:
	var run := Loadout.new()
	run.gold = 100000
	_check(not run.near_shop, "fresh hero starts with only the field shop")
	_check(run.buy(47) and run.forge(197), "basic gear and consumables are always available")
	for id in [31,51,52,54,56,57,60,61,71,76,145,192,194]:
		var gold := run.gold
		_check(run.offer(id).restricted == [id] and not run.forge(id) and not run.buy(id), "restricted item %d" % id)
		_check(run.gold == gold, "declined order costs nothing")
	_check(run.quote(140).restricted == [61,61,31], "both copies and every restricted missing part are checked")
	_check(run.offer(156).restricted == [31] and not run.forge(156), "nested recipe may not bypass a merchant")
	run.claim(51, 1, true)
	var before := [run.bag.duplicate(true), run.gear.duplicate(), run.gold]
	_check(not run.buy(130, true, true) and before == [run.bag, run.gear, run.gold], "confirmation cannot bypass missing sacred relic")
	run.near_shop = true
	_check(run.offer(130,true).restricted.is_empty() and run.buy(60), "can buy the missing relic at the merchant")
	run.near_shop = false
	_check(run.forge(130,true,true) and run.gear[1]==130, "craft in the field with all ingredients")
	_check(run.claim(60) and run.forge(134), "only a normal scroll is missing")
	_check(run.claim(179,0) and run.activate(0), "use drum charge")
	var balance := run.gold
	_check(run.recharge(0,true) and run.gold == balance - Items.price(180), "ordinary drum scroll can be purchased remotely")


func _resale() -> bool:
	var run := Loadout.new()
	run.gold = 10000
	# A dropped Blades of Attack and a dropped Broadsword count in full toward
	# Crystalys. Buying the scroll must not turn the whole sword into cash.
	run.claim(40, 1, true)
	run.claim(49, -1, true)
	_check(run.offer(113, true).price == 500, "full chest credit on a recipe")
	_check(run.forge(113, true, true) and run.gold == 9500, "craft from bag and worn loot")
	_check(run.resale(1, true) == 415, "10 percent on 1650 loot plus half of 500 gold paid")
	_check(run.unequip(1) and run.resale(0) == 415, "moving a mixed item keeps its value")
	run.claim(51, -1, true)
	_check(run.forge(131) and run.gold == 8300, "upgrade using another dropped part")
	_check(run.resale(0) == 1255, "nested recipe preserves both sources")
	_check(run.sell(0) and run.gold == 9555, "no upgrade and sell arbitrage")
	run.near_shop = true
	_check(run.forge(130) and run.resale(0) == 3100, "gold-only purchase stays at half price")
	run = Loadout.new()
	run.gold = 0
	run.claim(51, -1, true)
	run.claim(60, -1, true)
	_check(run.forge(130) and run.resale(0) == 620, "all-loot recipe retains chest pricing")
	return true


func _images() -> bool:
	var pixels := {}
	var images := {}
	var tiles := {}
	for id in Items.IDS:
		var tile := Items.icon(id) as AtlasTexture
		if not tile or not tile.atlas: return false
		_check(not tiles.has(tile) and Items.icon(id) == tile, "independent cached icon %d" % id)
		tiles[tile] = id
		var rect := Rect2i(tile.region)
		_check(rect.has_area() and Rect2i(Vector2i.ZERO, tile.atlas.get_size()).encloses(rect), "in-bounds icon %d" % id)
		if not images.has(tile.atlas): images[tile.atlas] = tile.atlas.get_image()
		var chip: Image = images[tile.atlas].get_region(rect)
		_check(not chip.is_empty() and chip.get_used_rect().has_area(), "visible pixels %d" % id)
		var content := chip.get_data()
		_check(not pixels.has(content), "duplicate icon %d / %s" % [id, str(pixels.get(content))])
		pixels[content] = id
	_check(tiles.size() == 188 and pixels.size() == 188, "all 188 icons have distinct pixel data")
	return true


func _single(id: int) -> bool:
	var run := Loadout.new()
	run.near_shop = true
	run.gold = Items.price(id)
	if id in [204,205]:
		_check(not run.forge(id) and run.bag.is_empty(), "boss prizes not for sale")
		_check(run.claim(id) and not run.sell(0) and run.bag.size() == 1, "boss prize refund blocked")
		return true
	_check(run.gold > 0 and run.offer(id).price == run.gold, "base price %d" % id)
	_check(run.forge(id) and run.gold == 0 and run.bag.size() == 1 and run.bag.front().item == id, "direct purchase %d" % id)
	return true


func _leaves(id: int) -> Array:
	var parts := Items.parts(id)
	if parts.is_empty(): return [id]
	var result := []
	for part in parts: result.append_array(_leaves(part))
	return result


func _recipe(id: int) -> bool:
	var run := Loadout.new()
	run.near_shop = true
	var parts := Items.parts(id)
	var leaves := _leaves(id)
	var total := Items.price(id)
	if leaves != parts: nested += 1
	var duplicates := false
	for part in leaves:
		if leaves.count(part) > 1: duplicates = true
	if duplicates: repeated += 1
	var empty := run.offer(id)
	_check(empty.price == total and empty.missing == leaves, "expanded price and multiplicities %d" % id)
	run.gold = total - 1
	_check(not run.forge(id) and run.bag.is_empty() and run.gold == total - 1, "insufficient gold %d" % id)
	run.gold += 1
	_check(run.forge(id) and run.gold == 0 and run.bag.size() == 1 and run.bag.front().item == id, "buy full recipe %d" % id)

	run = Loadout.new()
	run.gold = 0
	for part in parts: run.add_item(part)
	var ready := run.offer(id)
	_check(ready.price == 0 and ready.bag.size() == parts.size() and ready.missing.is_empty(), "use completed branches %d" % id)
	_check(run.forge(id) and run.bag.size() == 1 and run.bag.front().item == id, "assemble from bag %d" % id)

	# Scatter the leaves over six slots and the bag. Every occurrence must
	# reduce the price once, including repeated copies and nested scrolls.
	run = Loadout.new()
	run.gold = 0
	var due := total
	for i in leaves.size():
		run.claim(leaves[i], 5 - i if i < 6 else -1)
		due -= Items.price(leaves[i])
		var quote := run.offer(id, true)
		_check(quote.price == due and quote.slots.size() + quote.bag.size() == i + 1,
			"reserve each physical item once %d part %d" % [id, i])
	_check(run.offer(id).slots.is_empty() and run.offer(id).price > 0, "default protects equipped parts %d" % id)
	var before := [run.bag.duplicate(true), run.gear.duplicate(), run.gold]
	_check(not run.forge(id, true) and before == [run.bag, run.gear, run.gold], "unconfirmed replacement %d" % id)
	var slot: int = run.offer(id, true).slots.front()
	_check(run.forge(id, true, true) and run.gear[slot] == id and run.gear.count(-1) == 5 and run.bag.is_empty() and run.gold == 0,
		"confirmed replacement leaves exactly one product %d" % id)
	crafted += 1
	return true
