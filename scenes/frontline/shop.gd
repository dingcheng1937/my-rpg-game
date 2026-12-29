extends RefCounted
## Every transaction is quoted on a private copy. Inventories contain item indices.
const SLOTS := 6
const Forge = preload("res://scenes/frontline/forge_data.gd")
const MIN_PRICE := Forge.MIN_PRICE
const SCEPTER := 30
const BKB := 35
const DRUM := 179
const DRUM_SCROLL := 180
const SPELL_SHIELD := 128
const COURIER := 187
const FLIGHT := 188
const FLYING_COURIER := 189
const PEACH := 190
const GREATER_PEACH := 191
const TREADS := [72,73,74]
const CATEGORIES := Forge.CATEGORIES
const ALIASES := Forge.ALIASES
const ITEMS := Forge.ITEMS
const BASICS := [0,1,2,3,4,5]
const CORE_PRODUCTS := [6,7,8,9,10,11]
const ATTRIBUTE_BASES := [18,19,20,21,22,23]
const ATTRIBUTE_PRODUCTS := [24,25,26]
const ATTRIBUTE_SCROLLS := [27,28,29]
const PRODUCTS := Forge.PRODUCTS
const MAGE_ROUTE := [8,6,7,10,11,8,9]
const HUNTER_ROUTE := [9,6,7,11,10,9,8]


static func has_scepter(bag: Array) -> bool:
	return bag.has(SCEPTER)


static func in_category(category: int) -> Array:
	if category < 0 or category >= CATEGORIES.size(): return []
	var result := []
	for i in ITEMS.size():
		if ITEMS[i].category == category: result.append(i)
	return result


static func search(query: String) -> Array:
	var result := []
	var words := query.strip_edges().to_lower().replace(" ","")
	for i in ITEMS.size():
		var row: Dictionary = ITEMS[i]
		if words in row.name or words in row.desc or words in row.id or words in ALIASES.get(i,""):
			result.append(i)
	return result


static func upgrades(index: int) -> Array:
	var result := []
	for product in PRODUCTS:
		if ITEMS[product].parts.has(index): result.append(product)
	return result


## A pair of boots can take any of the three stat components. Keep the requested
## stat first for ties, but prefer a cheaper path when the player owns a component.
static func _variants(index: int) -> Array:
	var choices := [index]
	if index in TREADS:
		for alt in TREADS:
			if alt != index: choices.append(alt)
	return choices


static func recipes(index: int) -> Array:
	var paths := []
	if index < 0 or index >= ITEMS.size() or ITEMS[index].parts.is_empty(): return paths
	for craft in _variants(index): paths.append(ITEMS[craft].parts)
	return paths


## A completed intermediate item pays for its entire branch. Otherwise visit its
## ingredients. Remove matched entries as we go so duplicate parts count separately.
static func _reserve(stock: Array, item: int, missing: Array) -> int:
	var slot := stock.find(item)
	if slot != -1:
		stock.remove_at(slot)
		return 0
	var parts: Array = ITEMS[item].parts
	if parts.is_empty():
		missing.append(item)
		return ITEMS[item].price
	var due := 0
	for part in parts:
		due += _reserve(stock, part, missing)
	return due


## Only the newly arrived item can complete an outstanding recipe. Each merge
## consumes at least two pieces, so chains terminate regardless of catalogue order.
static func _assemble(stock: Array, item: int) -> int:
	stock.append(item)
	while stock.size() > 1:
		var before := stock.size()
		for product in upgrades(item):
			var parts: Array = ITEMS[product].parts
			if parts.size() > stock.size(): continue
			var remaining := stock.duplicate()
			for part in parts: remaining.erase(part)
			if remaining.size() != stock.size() - parts.size(): continue
			stock.assign(remaining)
			stock.append(product)
			item = product
			break
		if stock.size() == before: break
	return item


## Moving an owned item out of storage never pays for, or auto-buys, missing parts.
static func insert(bag: Array, index: int) -> bool:
	if index < 0 or index >= ITEMS.size(): return false
	var stock := bag.duplicate()
	_assemble(stock,index)
	if stock.size() > SLOTS: return false
	bag.assign(stock)
	return true


static func quote(bag: Array, index: int, variant := -1) -> Dictionary:
	if index < 0 or index >= ITEMS.size() or variant < -1: return {}
	var choices := _variants(index)
	if variant >= choices.size(): return {}
	if variant >= 0: return _price(bag,choices[variant],variant)
	var best := _price(bag,choices[0],0)
	for i in range(1,choices.size()):
		var other := _price(bag,choices[i],i)
		if (other.fits and not best.fits) or (other.fits == best.fits and other.price < best.price):
			best = other
	return best


static func _price(bag: Array, index: int, variant: int) -> Dictionary:
	var stock := bag.duplicate()
	var missing := []
	var costs := []
	var price := 0
	if ITEMS[index].parts.is_empty():
		price = ITEMS[index].price
		missing.append(index)
	else:
		for part in ITEMS[index].parts:
			var due := _reserve(stock,part,missing)
			costs.append(due)
			price += due
	# Recharging an equipped drum consumes the scroll immediately, even in six slots.
	var result := DRUM if index == DRUM_SCROLL and DRUM in stock else _assemble(stock,index)
	return {"price":price, "parts_due":costs, "missing":missing, "bag":stock,
		"craft":index, "variant":variant, "selected_parts":ITEMS[index].parts,
		"available":ITEMS[index].get("category",0) >= 0,
		"result":result, "fits":stock.size() <= SLOTS}


static func buy(bag: Array, coins: int, index: int, variant := -1) -> Dictionary:
	var order := quote(bag,index,variant)
	if order.is_empty():
		return {"ok":false, "coins":coins, "message":"商品不存在"}
	if not order.available:
		return {"ok":false, "coins":coins, "message":"特殊模式配方，常规对局不出售"}
	if not order.fits:
		return {"ok":false, "coins":coins, "message":"装备栏已满，请合成或出售"}
	if coins < order.price:
		return {"ok":false, "coins":coins, "message":"还差 %d 金币" % (order.price - coins)}
	bag.assign(order.bag)
	var action := "已合成" if PRODUCTS.has(order.result) else "已购买"
	return {"ok":true, "coins":coins-order.price, "message":"%s %s  ·  −%d 金" % [action, ITEMS[order.result].name, order.price]}


static func refund(index: int) -> int:
	return floori(ITEMS[index].price * 0.5)


static func sell(bag: Array, coins: int, slot: int) -> Dictionary:
	if slot < 0 or slot >= bag.size():
		return {"ok":false, "coins":coins, "message":"请选择要出售的装备"}
	var item: int = bag[slot]
	bag.remove_at(slot)
	return {"ok":true, "coins":coins+refund(item), "message":"已出售 %s  ·  +%d 金" % [ITEMS[item].name, refund(item)]}


## Determine progress from held upgrades, never from number of occupied slots.
## When no slot is free the hero saves up to combine existing pieces directly.
static func next_purchase(hero_id: String, bag: Array, coins: int, attribute_start := false) -> int:
	var mage := hero_id == "ninja_mage"
	if attribute_start:
		var accessory := 26 if mage else 25
		if not bag.has(accessory):
			var opening := quote(bag,accessory)
			# Buy the hero's primary stat first, then the shared ring and scroll.
			if opening.fits:
				if bag.size() == SLOTS or opening.missing.is_empty():
					return accessory if opening.price <= coins else -1
				var primary: int = ITEMS[accessory].parts[1]
				var part: int = primary if opening.missing.has(primary) else opening.missing[0]
				return part if ITEMS[part].price <= coins else -1
	var route := MAGE_ROUTE if mage else HUNTER_ROUTE
	for i in route.size():
		var goal: int = route[i]
		if bag.has(goal): continue
		if i == 0 and bag.has(route[3]): continue
		var order := quote(bag,goal)
		if not order.fits: continue
		for part in order.missing:
			if ITEMS[part].price <= coins and quote(bag,part).fits: return part
		if order.price <= coins: return goal
		return -1
	return -1

## Build combat gear from the map-derived catalogue when playing the lane.
## Purchasing one missing piece at a time lets normal auto-combination run.
static func lane_purchase(hero_id: String, bag: Array, coins: int) -> int:
	var mage := hero_id == "ninja_mage"
	var route := [26,74,SCEPTER,BKB,113,SPELL_SHIELD] if mage else [25,72,186,BKB,113,141,SPELL_SHIELD]
	for goal in route:
		if goal in bag or (goal == 25 and 186 in bag): continue
		if goal in TREADS and bag.any(func(i): return i in TREADS): continue
		var order := quote(bag,goal)
		if not order.fits: continue
		if order.price <= coins: return goal
		for part in order.missing:
			if ITEMS[part].price <= coins and quote(bag,part).fits: return part
		break
	return -1
