extends RefCounted
## One run. Gear exposes catalogue IDs to combat, while each physical item
## travels between the bag and the six slots with its own cooldown and charges.
const Shop = preload("res://scenes/frontline/shop.gd")
const Skills = preload("res://scenes/frontline/abilities.gd")
const Lane = preload("res://scenes/frontline/lane_data.gd")
const BASE := Skills.HEROES.ninja_mage
const FIGHTER := {
	"primary": "str", "str": 28, "str_gain": 2.3, "agi": 18, "agi_gain": 1.8,
	"intel": 20, "intel_gain": 1.8, "hp": 168.0, "mp": 0.0, "dmg": 32.0,
	"armor": 1.0, "ias": 100.0, "regen": 0.25, "hp_regen": 0.8, "magic_resist": 0.25,
	"speed": 310.0, "turn_rate": 18.0, "attack_range": 245.0, "projectile_speed": 0.0,
	"attack_period": 1.711, "attack_point": 0.413, "backswing": 0.48,
}
const PRODUCTS := [26, 24, 85, 83, 73, 74, Shop.DRUM, 91, Shop.BKB, Shop.SCEPTER]
const POTION_FRACTION := 0.30
const POTION_PRICE := 75
const POTION_NAMES := ["生命药剂", "法力药剂"]
const DROPS := {
	"basic": [18, 19, 21, 23, 36, 39, 44, 48],
	"elite": [31, 32, 33, 34, 41],
	"boss": [74, Shop.DRUM, Shop.BKB, Shop.SCEPTER],
}
const BREAK_CREDIT := 20.0
var melee := false
var base: Dictionary = BASE
var potions := [2, 2]
var level := 1
var points := 1
var xp := 0
# A solo loadout owns its stash. Party members may share the same instance
# without sharing their gear slots, charges, buffs or learned abilities.
class Stash:
	var gold: int = Lane.INCOME.start_gold
	var bag := []
	var serial := 0

var stash := Stash.new()
var gold: int:
	get: return stash.gold
	set(value): stash.gold = value
var ranks := [0, 0, 0, 0]
var gear := [-1, -1, -1, -1, -1, -1]
var bag: Array:
	get: return stash.bag
var stats := {}
var message := ""
var target := -1
var immune := 0.0
var drum_buff := 0.0
var _worn := [{}, {}, {}, {}, {}, {}]
var _bkb_uses := 0
var _embers := 0
var _cleared := 0
var _catalogue := {}


func _init(is_melee := false) -> void:
	for product in PRODUCTS:
		_catalogue[product] = true
		for part in Shop.ITEMS[product].parts:
			_catalogue[part] = true
	set_melee(is_melee)


func set_melee(value: bool) -> void:
	melee = value
	base = FIGHTER if melee else BASE
	_embers = 0
	_rebuild()


func buy_potion(index: int) -> bool:
	if index < 0 or index >= potions.size(): return _fail("药剂不存在")
	if gold < POTION_PRICE: return _fail("还差 %d 金" % (POTION_PRICE - gold))
	gold -= POTION_PRICE
	potions[index] += 1
	message = "购入%s · −%d 金 · 现有 %d 瓶" % [POTION_NAMES[index], POTION_PRICE, potions[index]]
	return true


static func payout(wave: int) -> Dictionary:
	if wave < 5: return {"xp": 500, "gold": 200}
	if wave < 10: return {"xp": 800, "gold": 400}
	return {"xp": 1500, "gold": 600}


func reward(wave: int) -> void:
	if wave <= _cleared: return
	_cleared = wave
	if wave % 3 == 0:
		for i in potions.size(): potions[i] += 1
	var prize := payout(wave)
	gold += prize.gold
	var thresholds: Array = Lane.EXPERIENCE.total_xp
	xp = mini(xp + prize.xp, thresholds.back())
	while level < Lane.MAX_LEVEL and xp >= thresholds[level]:
		level += 1
		if level <= 16 and level != 15: points += 1
	tick(BREAK_CREDIT)
	clear_buffs()
	message = ""
	_auto_craft()


func can_upgrade(slot: int) -> bool:
	if points <= 0 or slot < 0 or slot >= 4: return false
	var need := Skills.next_level({"ranks": ranks}, slot)
	return need > 0 and level >= need


func upgrade(slot: int) -> bool:
	if not can_upgrade(slot): return false
	ranks[slot] += 1
	points -= 1
	_rebuild()
	return true


func _rebuild() -> void:
	stats = stats_for(gear)


## Calculate the actual combat values on a proposed set of slots. A preview
## never changes item instances, charges, cooldowns or the synthesis plan.
func stats_for(slots: Array) -> Dictionary:
	var bonus := (2 if level >= 15 else 0) + maxi(level - 16, 0) * 2
	var a := {
		"str": floori(base.str + base.str_gain * (level - 1)) + bonus,
		"agi": floori(base.agi + base.agi_gain * (level - 1)) + bonus,
		"intel": floori(base.intel + base.intel_gain * (level - 1)) + bonus,
		"dmg": base.dmg, "hp": base.hp, "mp": base.mp, "armor": base.armor,
		"ias": base.ias, "regen": base.regen, "speed": 0.0, "speed_pct": 0.0, "mana_pct": 0.0,
	}
	for id in slots:
		if id < 0: continue
		var mods: Dictionary = Shop.ITEMS[id].mods
		for key in mods:
			if key == "speed": a.speed = maxf(a.speed, mods[key])
			# Extended passives are resolved by the mode that enables them.
			elif a.has(key): a[key] += mods[key]
	if drum_buff > 0:
		a.ias += 10
		a.speed_pct += 0.1
	if not melee and _embers > 0 and ranks[2] > 0:
		a.ias += Skills.MAGE[2].power[ranks[2] - 1] * _embers
		a.speed_pct += Skills.BURN_SPEED[ranks[2] - 1] * _embers
	var ias := clampf(a.ias + a.agi, 20.0, 600.0)
	return {
		"strength": a.str, "agility": a.agi, "intelligence": a.intel,
		"max_hp": a.hp + 19.0 * a.str, "max_mp": a.mp + 13.0 * a.intel,
		"dmg": a.dmg + a[base.primary], "armor": a.armor + a.agi / 7.0,
		"hp_regen": base.hp_regen + 0.03 * a.str,
		"regen": (a.regen + 0.04 * a.intel) * (1.0 + a.mana_pct),
		"resistance": base.magic_resist, "ias": ias,
		"speed": clampf((base.speed + a.speed) * (1.0 + a.speed_pct), 100, 522),
		"period": base.attack_period * 100.0 / ias, "attack_point": base.attack_point * 100.0 / ias,
		"range": base.attack_range, "scepter": Shop.has_scepter(slots),
	}


func item_effect(slot: int) -> String:
	if slot < 0 or slot >= gear.size() or gear[slot] < 0: return ""
	var remaining := gear.duplicate()
	remaining[slot] = -1
	var without := stats_for(remaining)
	var labels := {"max_hp":"生命", "max_mp":"法力", "dmg":"攻击", "armor":"护甲",
		"ias":"攻速", "speed":"移速", "hp_regen":"回血/秒", "regen":"回蓝/秒"}
	var changes := PackedStringArray()
	for key in labels:
		var delta: float = stats[key] - without[key]
		if delta > 0.001: changes.append("%s +%s" % [labels[key], String.num(delta, 2).trim_suffix(".0")])
	return "  ".join(changes) if changes.size() else "当前无额外属性收益"


func set_embers(count: int) -> void:
	var stacks := clampi(count, 0, Skills.BURN_MAX)
	if stacks == _embers: return
	_embers = stacks
	_rebuild()


func clear_buffs() -> void:
	_embers = 0
	immune = 0.0
	drum_buff = 0.0
	_rebuild()


func item_cd(slot: int) -> float:
	return _worn[slot].get("cd", 0.0) if slot >= 0 and slot < Shop.SLOTS else 0.0


func charges(slot: int) -> int:
	return _worn[slot].get("charges", 0) if slot >= 0 and slot < Shop.SLOTS else 0


func tick(dt: float, tick_bag := true) -> void:
	if dt <= 0.0: return
	immune = maxf(0.0, immune - dt)
	if drum_buff > 0.0:
		drum_buff = maxf(0.0, drum_buff - dt)
		if drum_buff == 0: _rebuild()
	for container in ([_worn, bag] if tick_bag else [_worn]):
		for piece in container:
			if not piece.is_empty() and piece.cd > 0.0:
				piece.cd = maxf(0.0, piece.cd - dt)


## Battle checks the hero is alive, in combat and not stunned.
func activate(slot: int) -> bool:
	if slot < 0 or slot >= 2 or gear[slot] not in [Shop.BKB, Shop.DRUM]:
		return _fail("请把主动装备放在第 1、2 格")
	var piece: Dictionary = _worn[slot]
	if piece.cd > 0: return _fail("装备冷却中，剩余 %.1f 秒" % piece.cd)
	if gear[slot] == Shop.BKB:
		if immune > 0: return _fail("魔免仍在生效")
		immune = maxf(5, 10 - _bkb_uses)
		_bkb_uses += 1
		piece.cd = 30 + immune * 5
		message = "魔法免疫 %d 秒" % immune
	else:
		if piece.charges <= 0: return _fail("行军鼓次数已用尽")
		if drum_buff > 0: return _fail("加速仍在生效")
		piece.charges -= 1
		piece.cd = 30.0
		drum_buff = 6.0
		_rebuild()
		message = "加速 6 秒 · 行军鼓剩余 %d 次" % piece.charges
	return true


func _fail(reason: String) -> bool:
	message = reason
	return false


func _instance(id: int) -> Dictionary:
	stash.serial += 1
	return {"uid": stash.serial, "item": id, "charges": 6 if id == Shop.DRUM else 0, "cd": 0.0}


func loot(grade: String) -> int:
	if not DROPS.has(grade): return -1
	var id: int = DROPS[grade].pick_random()
	add_item(id)
	return id


func add_item(id: int) -> bool:
	if not _catalogue.has(id): return false
	bag.append(_instance(id))
	return true


func _put(slot: int, piece: Dictionary) -> void:
	_worn[slot] = piece
	gear[slot] = piece.get("item", -1)


func free_slot(id: int) -> int:
	if id not in [Shop.DRUM, Shop.BKB]:
		var passive := gear.find(-1, 2)
		if passive >= 0: return passive
	return gear.find(-1)


func equip(index: int, slot := -1) -> bool:
	if index < 0 or index >= bag.size(): return _fail("背包中没有这件物品")
	if slot == -1: slot = free_slot(bag[index].item)
	if slot < 0 or slot >= Shop.SLOTS: return _fail("请选择要替换的装备格")
	var piece: Dictionary = bag.pop_at(index)
	if gear[slot] >= 0: bag.append(_worn[slot])
	_put(slot, piece)
	_rebuild()
	message = "已装备%s · 第 %d 格" % [Shop.ITEMS[piece.item].name, slot + 1]
	_auto_craft()
	return true


func swap_slots(a: int, b: int) -> bool:
	if a < 0 or b < 0 or a >= Shop.SLOTS or b >= Shop.SLOTS or a == b: return false
	var old: Dictionary = _worn[a]
	_put(a, _worn[b])
	_put(b, old)
	message = "已调整装备位置"
	return true


func unequip(slot: int) -> bool:
	if slot < 0 or slot >= Shop.SLOTS or gear[slot] < 0: return false
	message = "已卸下%s" % Shop.ITEMS[gear[slot]].name
	bag.append(_worn[slot])
	_put(slot, {})
	_rebuild()
	_auto_craft()
	return true


func sell(index: int, equipped := false) -> bool:
	if index < 0: return false
	var id: int
	if equipped:
		if index >= Shop.SLOTS or gear[index] < 0: return false
		id = gear[index]
		_put(index, {})
		_rebuild()
	else:
		if index >= bag.size(): return false
		id = bag.pop_at(index).item
	gold += Shop.refund(id)
	message = "已出售%s · +%d 金" % [Shop.ITEMS[id].name, Shop.refund(id)]
	return true


func recharge(index: int, equipped := false) -> bool:
	var container := _worn if equipped else bag
	if index < 0 or index >= container.size(): return false
	var piece: Dictionary = container[index]
	if piece.get("item", -1) != Shop.DRUM or piece.charges == 6: return false
	var scroll := bag.find_custom(func(p): return p.item == Shop.DRUM_SCROLL)
	var cost: int = 0 if scroll >= 0 else Shop.ITEMS[Shop.DRUM_SCROLL].price
	if gold < cost: return _fail("还差 %d 金" % (cost - gold))
	if scroll >= 0: bag.remove_at(scroll)
	gold -= cost
	piece.charges = 6
	message = "行军鼓已补满 6 次"
	return true


## Quote concrete bag indices and worn slots without mutating them. Visit
## intermediates before their ingredients, so a bracer pays for its whole branch.
func quote(id: int, include_worn := false) -> Dictionary:
	if not _catalogue.has(id): return {}
	var order := {"item": id, "price": 0, "bag": [], "slots": [], "missing": [], "rows": []}
	var parts: Array = Shop.ITEMS[id].parts
	if parts.is_empty():
		order.price = Shop.ITEMS[id].price
		order.missing.append(id)
	else:
		for part in parts: _reserve(part, order, include_worn)
	return order


func _reserve(id: int, order: Dictionary, include_worn: bool) -> void:
	var row := {"item": id, "source": "missing", "slot": -1}
	for i in bag.size():
		if bag[i].item == id and i not in order.bag:
			order.bag.append(i)
			row.source = "bag"
			order.rows.append(row)
			return
	if include_worn:
		for i in gear.size():
			if gear[i] == id and i not in order.slots:
				order.slots.append(i)
				row.source = "gear"
				row.slot = i
				order.rows.append(row)
				return
	if Shop.ITEMS[id].parts.is_empty():
		order.price += Shop.ITEMS[id].price
		order.missing.append(id)
		order.rows.append(row)
	else:
		for child in Shop.ITEMS[id].parts: _reserve(child, order, include_worn)


func buy(id: int, include_worn := false, confirmed := false) -> bool:
	var order := quote(id, include_worn)
	if order.is_empty(): return _fail("此配方不可用")
	if gold < order.price: return _fail("还差 %d 金" % (order.price - gold))
	if not order.slots.is_empty() and not confirmed: return _fail("请确认替换已装备部件")
	gold -= order.price
	order.bag.sort()
	order.bag.reverse()
	for i in order.bag: bag.remove_at(i)
	if order.slots.is_empty():
		add_item(id)
	else:
		for slot in order.slots: _put(slot, {})
		_put(order.slots.front(), _instance(id))
		_rebuild()
	message = "%s%s · −%d 金" % ["合成" if id in PRODUCTS else "购入", Shop.ITEMS[id].name, order.price]
	if id == target: target = -1
	_auto_craft()
	return true


func plan(id: int) -> void:
	target = id if id in PRODUCTS else -1
	message = "已取消合成计划" if target < 0 else "集齐背包材料后自动合成%s" % Shop.ITEMS[id].name
	_auto_craft()


func _auto_craft() -> void:
	if target < 0 or quote(target).price > 0: return
	var id := target
	if buy(id): message = "已自动合成%s · 放入背包" % Shop.ITEMS[id].name
