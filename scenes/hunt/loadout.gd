extends "res://scenes/arena_trial/loadout.gd"

const Items = preload("res://scenes/hunt/items.gd")
const Profiles = preload("res://scenes/hunt/hero_profiles.gd")
const Book = preload("res://scenes/hunt/skill_book.gd")

# The four cast keys are a projection of the run's book. The last two
# positions are passive sockets, never indices into the cast timers.
var profile: Dictionary
var hero_id := ""
var souls := 0
var weakened := false
var armor_loss := 0
var skill_rows: Array = Book.ALL
var group_count := Book.ALL.size()
var free_build := false
var known := {}
var slots := [-1, -1, -1, -1, -1, -1]
var pending_levels: Array[int] = []
var choices: Array[int] = []
var fresh_skill := -1
var _choice_rng := RandomNumberGenerator.new()
var reroll_enabled := true
var rerolls_left := 0
var _reroll_rng := RandomNumberGenerator.new()


var boost := {}
var supply_bonus := {}
var ranger := false
var uses_secret_shop := false
var near_shop := false
var shop_hint := "随处购买装备和补齐材料"
var loot_sale_percent := 50


func _init(is_melee := false) -> void:
	super(is_melee)
	_catalogue.clear()
	for id in Items.IDS:
		if id not in Items.REFERENCE: _catalogue[id] = true


func roster() -> Array:
	return Profiles.WOODS


func _rows_for(_profile: Dictionary) -> Array:
	return Book.ALL


func set_hero(index: int) -> void:
	hero_id = roster()[index]
	profile = Profiles.ALL[hero_id]
	base = Profiles.stats(profile)
	melee = base.projectile_speed <= 0.0
	ranger = profile.style == "ranger"
	skill_rows = _rows_for(profile).duplicate()
	for id in profile.get("casts",{}):
		var row: Dictionary = skill_rows[id].duplicate()
		row.windup = profile.casts[id]
		skill_rows[id] = row
	_embers = 0
	souls = 0
	armor_loss = 0
	weakened = false
	if not free_build:
		_rebuild()
		return
	known.clear()
	slots.fill(-1)
	for slot in profile.opening.size():
		var id: int = profile.opening[slot]
		slots[slot] = id
		known[group_for(id)] = 1
	sync_skills()


func set_melee(value: bool) -> void:
	set_hero(1 if value else 0)


func start_build(index: int, run_seed := -1) -> void:
	free_build = true
	points = 0
	pending_levels.clear()
	choices.clear()
	fresh_skill = -1
	rerolls_left = 1 if reroll_enabled else 0
	if run_seed < 0: _choice_rng.randomize()
	else: _choice_rng.seed = run_seed
	# A redraw must not advance the level-up, chest or world random streams.
	_reroll_rng.seed = _choice_rng.seed ^ 0x3DF12AC5
	set_hero(index)


func can_upgrade(slot: int) -> bool:
	return not free_build and super(slot)


func skill_rank(id: int) -> int:
	if free_build: return learned_rank(id) if equipped(id) else 0
	var slot: int = profile.groups.find(group_for(id))
	return ranks[slot] if slot >= 0 else 0


func portrait_override() -> Texture2D:
	return profile.get("portrait")


func hero_title() -> String:
	return profile.name


func attack_text() -> String:
	if is_equal_approx(stats.dmg_min,stats.dmg_max):
		return str(snappedf(stats.dmg,0.1))
	return "%s–%s" % [snappedf(stats.dmg_min,0.1),snappedf(stats.dmg_max,0.1)]


func group_for(id: int) -> int:
	for group in Book.ACTION_GROUPS:
		if id in Book.ACTION_GROUPS[group]: return group
	return id


func learned_rank(id: int) -> int:
	return known.get(group_for(id),0) if free_build else skill_rank(id)


func equipped(id: int) -> bool:
	for action in Book.ACTION_GROUPS.get(id,[id]):
		if action in slots: return true
	return false


func library_actions() -> Array:
	var actions := []
	for group in known:
		actions.append_array(Book.ACTION_GROUPS.get(group,[group]))
	return actions


func sync_skills() -> void:
	for i in 4: ranks[i] = learned_rank(slots[i])
	if Book.EMBERS not in slots: _embers = 0
	if Book.SOUL not in slots: souls = 0
	_rebuild()


func next_requirement(id: int) -> int:
	id = group_for(id)
	var skill: Dictionary = skill_rows[id]
	var gates := [6,11,16] if skill.get("ultimate",false) else [1,3,5,7]
	var rank: int = known.get(id,0)
	return gates[rank] if rank < gates.size() else 0


func _draw_one(pool: Array[int]) -> void:
	choices.append(pool.pop_at(_choice_rng.randi_range(0,pool.size()-1)))


func _first_offer(_new: Array[int], _upgrades: Array[int], _stored: Array[int]) -> void:
	pass


func draft_skills() -> Array[int]:
	if pending_levels.is_empty() or fresh_skill != -1 or not choices.is_empty(): return choices
	var unlearned: Array[int] = []
	var upgrades: Array[int] = []
	var stored: Array[int] = []
	for id in group_count:
		var need := next_requirement(id)
		if need == 0 or need > pending_levels[0]: continue
		if not known.has(id): unlearned.append(id)
		elif equipped(id): upgrades.append(id)
		else: stored.append(id)
	_first_offer(unlearned,upgrades,stored)
	if not unlearned.is_empty() and (choices.is_empty() or known.has(choices[0])): _draw_one(unlearned)
	if not upgrades.is_empty() and (choices.is_empty() or not equipped(choices[0])): _draw_one(upgrades)
	unlearned.append_array(upgrades)
	while choices.size() < 3 and not unlearned.is_empty(): _draw_one(unlearned)
	while choices.size() < 3 and not stored.is_empty(): _draw_one(stored)
	# There are more learnable skills than picks. Treat an exhausted catalogue as a
	# configuration error instead of handing out duplicate or invalid ranks.
	assert(choices.size() == 3)
	# Avoid a fixed key always choosing a new skill over an upgrade.
	for i in range(choices.size()-1,0,-1):
		var j := _choice_rng.randi_range(0,i)
		var tmp := choices[i]
		choices[i] = choices[j]
		choices[j] = tmp
	return choices


func _reroll_pool(_index := -1) -> Array[int]:
	var pool: Array[int] = []
	if pending_levels.is_empty(): return pool
	for id in group_count:
		if id in choices or known.has(id): continue
		var gate := next_requirement(id)
		if gate > 0 and gate <= pending_levels[0]: pool.append(id)
	return pool


func reroll_blocker(index: int) -> String:
	if not reroll_enabled or not free_build: return "当前模式无法换牌"
	if rerolls_left <= 0: return "本局换牌已用完"
	if pending_levels.is_empty() or fresh_skill >= 0 or index < 0 or index >= choices.size():
		return "请先选择一张新技能卡"
	if known.has(choices[index]): return "强化卡不可更换"
	if _reroll_pool(index).is_empty(): return "没有可替换的新技能，次数保留"
	return ""


func reroll_skill(index: int) -> bool:
	if not reroll_blocker(index).is_empty(): return false
	var pool := _reroll_pool(index)
	choices[index] = pool[_reroll_rng.randi_range(0,pool.size()-1)]
	rerolls_left -= 1
	return true


func choose_skill(index: int) -> bool:
	if index < 0 or index >= choices.size() or pending_levels.is_empty(): return false
	var id := choices[index]
	if not known.has(id): fresh_skill = id
	known[id] = known.get(id,0) + 1
	choices.clear()
	pending_levels.pop_front()
	sync_skills()
	return true


func fits_slot(id: int, slot: int) -> bool:
	return slot >= 0 and slot < 6 and learned_rank(id) > 0 and (skill_rows[id].target == "passive") == (slot >= 4)


# A fresh pick permits exactly one replacement, even during an engagement.
# Moving an existing skill swaps two compatible positions.
func assign_skill(id: int, slot: int, resting: bool) -> bool:
	if not free_build or not choices.is_empty() or slot < 0 or slot >= 6: return false
	if fresh_skill >= 0:
		if group_for(id) != fresh_skill: return false
	elif not resting or not pending_levels.is_empty(): return false
	if id != -1 and not fits_slot(id,slot): return false
	if slots[slot] == id: return false
	var old := slots.find(id)
	if id >= 0 and old >= 0: slots[old] = slots[slot]
	slots[slot] = id
	fresh_skill = -1
	sync_skills()
	return true


func stats_for(slots: Array) -> Dictionary:
	return stats_with(slots,boost)


func stats_with(slots: Array, effects: Dictionary) -> Dictionary:
	var bonus := (2 if level >= 15 else 0) + maxi(level - 16, 0) * 2
	var a := {
		"str": floori(base.str + base.str_gain * (level - 1)) + bonus,
		"agi": floori(base.agi + base.agi_gain * (level - 1)) + bonus,
		"intel": floori(base.intel + base.intel_gain * (level - 1)) + bonus,
		"dmg": base.dmg, "hp": base.hp, "mp": base.mp, "armor": base.armor,
		"ias": base.ias, "regen": base.regen, "speed": 0.0, "speed_pct": 0.0, "mana_pct": 0.0, "hp_regen": base.hp_regen,
		"evasion":0.0, "crit":1.0, "crit_chance":0.0, "block":0.0, "leech":0.0,
		"resistance":base.magic_resist,"spell":0.0,"spell_leech":0.0,
	}
	# Apply conditional passives to the proposed loadout too, so removing a
	# broken pair of boots cannot leave a negative regeneration bonus behind.
	var flutter: bool = effects.get("flutter",false)
	for id in slots:
		if id < 0: continue
		var mods := Items.mods(id)
		for key in mods:
			if id == 152 and key == "leech" and not melee: continue
			var value: float = mods[key]
			if key == "block":
				value = 40.0 if id in [147,158] else 20.0
				if not melee: value *= 0.5
			if id == 79 and effects.get("broken_boots",false):
				if key == "speed": value -= 25
				if key == "hp_regen": continue
			if id == 141 and key == "evasion" and flutter:
				flutter = false
				continue
			match key:
				"speed","block","crit","crit_chance","leech": a[key] = maxf(a[key],value)
				"evasion": a.evasion = 1.0 - (1.0-a.evasion)*(1.0-value)
				"magic_resist": a.resistance = 1.0 - (1.0-a.resistance)*(1.0-value)
				_: a[key] += value
	for group in [effects,supply_bonus]:
		for key in group:
			if a.has(key): a[key] += group[key]
	if 152 in slots: a.dmg += 0.15*(base.dmg+a[base.primary])
	if drum_buff > 0:
		a.ias += 10
		a.speed_pct += 0.1
	var ember_rank := skill_rank(Book.EMBERS)
	if _embers > 0 and ember_rank > 0:
		a.ias += Skills.MAGE[2].power[ember_rank - 1] * _embers
		a.speed_pct += Skills.BURN_SPEED[ember_rank - 1] * _embers
	var ias := clampf(a.ias + a.agi, 20.0, 600.0)
	var spread: float = profile.roll.dice*(profile.roll.sides-1)*0.5
	var damage: float = a.dmg + a[base.primary] + souls*Skills.CHARGE_DAMAGE
	var speed: float = clampf((base.speed + a.speed) * (1.0 + a.speed_pct),100,522)
	if weakened: speed = clampf(speed*Skills.NOVA_MOVE_FACTOR,100,522)
	return {
		"strength": a.str, "agility": a.agi, "intelligence": a.intel,
		"max_hp": a.hp + 19.0 * a.str, "max_mp": a.mp + 13.0 * a.intel,
		"dmg": damage, "dmg_min": damage-spread, "dmg_max": damage+spread,
		"armor": a.armor + a.agi*Profiles.OPEN.armor_per_agi - armor_loss,
		"hp_regen": a.hp_regen + 0.03 * a.str,
		"regen": (a.regen + 0.04 * a.intel) * (1.0 + a.mana_pct),
		"resistance": a.resistance, "ias": ias,
		"crit":a.crit, "crit_chance":a.crit_chance, "block":a.block, "leech":a.leech,
		"evasion":clampf(a.evasion,0.0,1.0), "spell":a.spell, "spell_leech":a.spell_leech,
		"speed": speed,
		"period": base.attack_period * 100.0 / ias, "attack_point": base.attack_point * 100.0 / ias,
		"range": base.attack_range, "scepter": Shop.has_scepter(slots),
	}


func item_description(id: int) -> String:
	return Items.desc(id)


func item_effect(slot: int) -> String:
	if slot < 0 or slot >= gear.size() or gear[slot] < 0: return ""
	var rest := gear.duplicate()
	rest[slot] = -1
	var without := stats_for(rest)
	var labels := {"max_hp":"生命","max_mp":"法力","dmg":"攻击","armor":"护甲","ias":"攻速",
		"speed":"移速","hp_regen":"回血/秒","regen":"回蓝/秒","block":"格挡",
		"evasion":"闪避","leech":"吸血","resistance":"魔抗","crit_chance":"暴击","crit":"暴伤倍率"}
	var changes := PackedStringArray()
	for key in labels:
		var delta: float = stats[key] - without[key]
		if absf(delta) < 0.001: continue
		var pct: bool = key in ["evasion","leech","resistance","crit_chance"]
		var number := String.num(delta * (100 if pct else 1),2).trim_suffix(".0")
		changes.append("%s %s%s%s"%[labels[key],"+" if delta>0 else "",number,"%" if pct else ""])
	return "  ".join(changes) if changes.size() else "当前无额外属性收益"


func gain_xp(amount: int) -> int:
	var before := level
	var thresholds: Array = Lane.EXPERIENCE.total_xp
	xp = mini(xp + maxi(0, amount), thresholds.back())
	while level < Lane.MAX_LEVEL and xp >= thresholds[level]:
		level += 1
		if free_build: pending_levels.append(level)
		elif level <= 16 and level != 15: points += 1
	if level != before: _rebuild()
	return level - before


func claim(id: int, slot: int = -1, from_chest := false) -> bool:
	if slot < -1 or slot >= gear.size() or not add_item(id): return false
	if from_chest: bag.back().loot_value = Items.price(id)
	if slot >= 0: return equip(bag.size() - 1, slot)
	message = "%s已收入背包" % Items.title(id)
	return true


func equip(index: int, slot := -1) -> bool:
	if index < 0 or index >= bag.size(): return false
	var id: int = bag[index].item
	if slot == -1: slot = free_slot(id)
	if slot < 0 or slot >= gear.size(): return _fail("请选择要替换的装备格")
	var previous: Dictionary = _worn[slot]
	_put(slot, bag[index])
	if previous.is_empty(): bag.remove_at(index)
	else: bag[index] = previous
	_rebuild()
	message = "已装备%s · 第 %d 格" % [Items.title(id), slot + 1]
	return true


func unequip(slot: int) -> bool:
	if slot < 0 or slot >= gear.size() or gear[slot] < 0: return false
	bag.append(_worn[slot])
	_put(slot,{})
	_rebuild()
	message = "已卸下%s" % Items.title(bag.back().item)
	return true


func _instance(id: int) -> Dictionary:
	var piece := super._instance(id)
	piece.charges = Items.initial_charges(id)
	return piece


func free_slot(id: int) -> int:
	if Items.scroll(id): return -1
	if not Items.active(id):
		var passive := gear.find(-1,2)
		if passive >= 0: return passive
	return gear.find(-1)


func activate(slot: int) -> bool:
	# Used by the equipment-only preview. Live play goes through Battle.use_item.
	var ok := super.activate(slot)
	message = message.replace("行军鼓",Items.title(Shop.DRUM))
	return ok


func consume(slot: int) -> void:
	_put(slot,{})
	_rebuild()


func resale(index: int, equipped := false) -> int:
	var items := _worn if equipped else bag
	if index < 0 or index >= items.size() or items[index].is_empty(): return 0
	var piece: Dictionary = items[index]
	return resale_value(piece.item, piece.get("loot_value", 0))


func resale_value(id: int, loot_value: int) -> int:
	var value := Items.price(id)
	var loot := mini(value, loot_value)
	# Hunt pays half the final price for all sources. Adventure discounts loot.
	return floori(((value - loot) * 50 + loot * loot_sale_percent) / 100.0)


func sell(index: int, equipped := false) -> bool:
	var items := _worn if equipped else bag
	if index < 0 or index >= items.size() or items[index].is_empty(): return false
	var id: int = items[index].item
	var refund := resale(index, equipped)
	if refund <= 0: return _fail("首领战利品无法出售")
	gold += refund
	if equipped: consume(index)
	else: bag.remove_at(index)
	message = "已出售%s  +%d 金" % [Items.title(id),refund]
	return true


func secret_stock(id: int) -> bool:
	return uses_secret_shop and Items.secret(id)


func at_secret_shop() -> bool:
	return uses_secret_shop and near_shop


func recharge(index: int, equipped := false) -> bool:
	var items := _worn if equipped else bag
	if index < 0 or index >= items.size(): return false
	var piece: Dictionary = items[index]
	if piece.get("item",-1) != Shop.DRUM or piece.charges >= 6: return _fail("无需补充次数")
	var scroll := bag.find_custom(func(p): return p.item == Shop.DRUM_SCROLL)
	if scroll < 0 and not near_shop and secret_stock(Shop.DRUM_SCROLL):
		return _fail("请到神秘商店补购卷轴")
	var price := 0 if scroll >= 0 else Items.price(Shop.DRUM_SCROLL)
	if gold < price: return _fail("还差 %d 金" % (price-gold))
	if scroll >= 0: bag.remove_at(scroll)
	gold -= price
	piece.charges = 6
	message = "韧鼓已补满 6 次"
	return true


# Quote leaves separately. Each physical component can only be reserved once,
# even when the same branch appears in both halves of a multilevel recipe.
func offer(id: int, include_worn := false) -> Dictionary:
	var stock := []
	if include_worn:
		for i in gear.size():
			if gear[i]>=0: stock.append({"item":gear[i],"slot":i,"source":"gear"})
	return offer_from(id,stock)


# The caller chooses which physical pieces may be consumed. Use the same
# recipe walk for a solo hero and a squad's explicitly approved materials.
func offer_from(id: int, stock: Array) -> Dictionary:
	if not _catalogue.has(id) or Items.price(id) <= 0: return {}
	var available := stock.duplicate()
	var order := {"item":id,"price":0,"bag":[],"slots":[],"missing":[],"rows":[],"restricted":[]}
	if Items.parts(id).is_empty(): _missing(id,order)
	else:
		for child in Items.parts(id): _component(child,order,available)
	return order


func _missing(id: int, order: Dictionary) -> void:
	order.price += Items.price(id)
	order.missing.append(id)
	if not near_shop and secret_stock(id): order.restricted.append(id)
	order.rows.append({"item":id,"slot":-1,"source":"missing"})


func _component(id: int, order: Dictionary, available: Array) -> void:
	for i in bag.size():
		if bag[i].item == id and i not in order.bag:
			order.bag.append(i)
			order.rows.append({"item":id,"slot":i,"source":"bag"})
			return
	for i in available.size():
		if available[i].item==id:
			var part: Dictionary = available.pop_at(i)
			order.slots.append(part.slot)
			order.rows.append(part)
			return
	if Items.parts(id).is_empty(): _missing(id,order)
	else:
		for child in Items.parts(id): _component(child,order,available)


# Keep the inherited purchase and auto-crafting paths subject to the same
# vendor rules and physical-item accounting as the hunt's forge panel.
func quote(id: int, include_worn := false) -> Dictionary:
	return offer(id, include_worn)


func buy(id: int, include_worn := false, confirmed := false) -> bool:
	if not forge(id, include_worn, confirmed): return false
	if target == id: target = -1
	_auto_craft()
	return true


func forge(id: int, include_worn := false, confirmed := false) -> bool:
	var order := offer(id,include_worn)
	if order.is_empty(): return _fail("此物品不能购买")
	if not order.restricted.is_empty():
		return _fail("请到神秘商店购买「%s」" % Items.title(order.restricted.front()))
	if not order.slots.is_empty() and not confirmed: return _fail("需要确认使用已穿戴的材料")
	if gold < order.price: return _fail("还差 %d 金" % (order.price-gold))
	gold -= order.price
	order.bag.sort()
	order.bag.reverse()
	var used := []
	for i in order.bag: used.append(bag.pop_at(i))
	for slot in order.slots:
		used.append(_worn[slot])
		_put(slot,{})
	var result := crafted_item(id,used)
	if order.slots.is_empty(): bag.append(result)
	else: _put(order.slots.front(),result)
	_rebuild()
	message = "%s%s  ·  %s" % ["购入" if Items.parts(id).is_empty() else "合成",Items.title(id),
		"已收入背包" if order.slots.is_empty() else ("已穿到第 %d 格" % (order.slots.front()+1))]
	return true


func crafted_item(id: int, used: Array) -> Dictionary:
	var result := _instance(id)
	for part in used:
		result.cd = maxf(result.cd, part.cd)
		result.loot_value = result.get("loot_value", 0) + part.get("loot_value", 0)
		if id == 167 and part.item == 70: result.charges = part.charges
	return result


func swap_bag(a: int, b: int) -> bool:
	if a < 0 or b < 0 or a == b or a >= bag.size() or b >= bag.size(): return false
	var piece: Dictionary = bag[a]
	bag[a] = bag[b]
	bag[b] = piece
	return true


func salvage(index: int) -> bool:
	if index < 0 or index >= bag.size(): return false
	bag.remove_at(index)
	for i in potions.size(): potions[i] += 1
	return true
