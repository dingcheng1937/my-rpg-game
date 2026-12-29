extends Node2D
## Full-screen preparation overlay in the same 1280 × 720 space as combat.
signal closed
const Loadout = preload("res://scenes/arena_trial/loadout.gd")
const Shop = Loadout.Shop
const ITEMS = Shop.ITEMS
const COIN = preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Money.png")
const POTIONS := [preload("res://Sprites/Items/Potion/LifePot.png"), preload("res://Sprites/Items/Potion/WaterPot.png")]
const BAG_PAGE := 12
const STAT_ROWS := [
	["max_hp", "生命上限", "基础生命 + 装备生命 + 力量 × 19"],
	["max_mp", "法力上限", "基础法力 + 装备法力 + 智力 × 13"],
	["dmg", "普攻伤害", "基础攻击 %s + 装备攻击 %s + %s %d"],
	["armor", "护甲", "基础护甲 + 装备护甲 + 敏捷 ÷ 7"],
	["hp_regen", "回血/秒", "基础回复 + 力量 × 0.03"],
	["regen", "回蓝/秒", "（基础回复 + 装备回复 + 智力 × 0.04）× 回蓝倍率"],
	["ias", "攻速", "基础攻速 + 敏捷 + 装备攻速，最高 600"],
	["period", "间隔/秒", "基础攻击间隔 × 100 ÷ 攻速，越短越快"],
	["speed", "移速", "（基础移速 + 最高固定加成）× 移速倍率，最高 522"],
	["attack_point", "抬手/秒", "基础抬手 × 100 ÷ 攻速，越短越快"],
	["strength", "力量", "等级属性 + 装备力量"],
	["agility", "敏捷", "等级属性 + 装备敏捷"],
	["intelligence", "智力", "等级属性 + 装备智力"],
]
const INK := Color("0a141d")
const PANEL := Color("132531")
const INSET := Color("0c1b26")
const HOVER := Color("234554")
const SELECTED := Color("214144")
const RULE := Color("365361")
const BRASS := Color("aa8550")
const GOLD := Color("f1c47b")
const JADE := Color("69dec7")
const TEXT := Color("f4edd7")
const MUTED := Color("a1bcc5")
const CORAL := Color("ff9f82")
var loadout: Loadout
var _font := SystemFont.new()
var _cursor := Vector2(-1, -1)
var _actions := []
var _selected := 26
var _index := -1
var _equipped := false
var _moving := false
var _use_gear := false
var _pending := {}
var _notice := ""
var _hover_note := ""
var _bag_page := 0
var _hover_slot := -1
var _hover_item := -1
var _details := false
var _compare_slot := -1


func _ready() -> void:
	_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC"])
	texture_filter = TEXTURE_FILTER_NEAREST
	if not loadout: hide()


func open(data: Loadout) -> void:
	loadout = data
	_selected = data.target if data.target >= 0 else (24 if data.melee else 26)
	_index = -1
	_bag_page = 0
	_details = false
	_compare_slot = -1
	_moving = false
	_use_gear = false
	_pending.clear()
	_actions.clear()
	_notice = "只有穿戴的装备生效。开局赠送两种药剂各 2 瓶，每过 3 波各补充 1 瓶。"
	show()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not loadout: return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_B]:
			get_viewport().set_input_as_handled()
			_command("close")
	elif event is InputEventMouse:
		_cursor = get_global_transform_with_canvas().affine_inverse() * event.position
		queue_redraw()
		if event is InputEventMouseButton and event.pressed:
			get_viewport().set_input_as_handled()
			if event.button_index != MOUSE_BUTTON_LEFT: return
			for hit in _actions:
				if hit[0].has_point(_cursor):
					_command(hit[1], hit[2])
					return


func _command(action: String, arg := -1) -> void:
	_actions.clear()
	queue_redraw()
	match action:
		"close":
			if _details:
				_details = false
				_compare_slot = -1
				return
			if not _pending.is_empty():
				_pending.clear()
				return
			hide()
			closed.emit()
		"catalogue":
			_selected = arg
			_index = -1
			_moving = false
			_use_gear = false
		"potion":
			loadout.buy_potion(arg)
			_notice = loadout.message
		"page":
			_bag_page = arg
			_index = -1
			_moving = false
		"details":
			_details = true
		"compare":
			_compare_slot = arg
		"bag":
			_index = -1 if _index == arg and not _equipped else arg
			_equipped = false
			_moving = false
		"cycle":
			if _index < 0 or _equipped: return
			var group := _group(loadout.bag[_index].item)
			_index = group[(group.find(_index) + 1) % group.size()]
		"slot":
			if _index >= 0 and not _equipped:
				if loadout.equip(_index, arg): _select_worn(arg)
				_notice = loadout.message
			elif _index >= 0 and _moving:
				if loadout.swap_slots(_index, arg): _notice = loadout.message
				_select_worn(arg)
			else:
				_select_worn(-1 if _equipped and arg == _index else arg)
		"move":
			_moving = not _moving
		"equip":
			if loadout.equip(_index): _index = -1
			_notice = loadout.message
		"remove", "sell", "charge":
			if action == "remove": loadout.unequip(_index)
			elif action == "sell": loadout.sell(_index, _equipped)
			else: loadout.recharge(_index, _equipped)
			_notice = loadout.message
			_index = -1
			_moving = false
		"toggle":
			_index = -1
			_moving = false
			_use_gear = not _use_gear
		"plan":
			var last := loadout.bag.size()
			loadout.plan(-1 if loadout.target == _selected else _selected)
			_notice = loadout.message
			if last != loadout.bag.size(): _select_purchase()
		"part":
			if loadout.buy(arg): _select_purchase()
			_notice = loadout.message
		"buy":
			var order := loadout.quote(_selected, _use_gear)
			if not order.slots.is_empty():
				_pending = order
			else:
				if loadout.buy(_selected): _select_purchase()
				_notice = loadout.message
		"confirm":
			if _pending.is_empty(): return
			if _pending != loadout.quote(_selected, true):
				_notice = "材料已变化，请重新确认"
			else:
				if loadout.buy(_selected, true, true):
					_select_worn(_pending.slots.front())
					_use_gear = false
				_notice = loadout.message
			_pending.clear()


func _select_purchase() -> void:
	_index = loadout.bag.size() - 1
	_equipped = false
	_moving = false
	if _index >= 0:
		var ids := _bag_groups().keys()
		_bag_page = floori(ids.find(loadout.bag[_index].item) / float(BAG_PAGE))


func _select_worn(slot: int) -> void:
	_index = slot if slot >= 0 and loadout.gear[slot] >= 0 else -1
	_equipped = true
	_moving = false


func _group(id: int) -> Array:
	var indices := []
	for i in loadout.bag.size():
		if loadout.bag[i].item == id: indices.append(i)
	return indices


func _bag_groups() -> Dictionary:
	var groups := {}
	for i in loadout.bag.size():
		var id: int = loadout.bag[i].item
		if not groups.has(id): groups[id] = []
		groups[id].append(i)
	return groups


func _draw() -> void:
	if not loadout: return
	_actions.clear()
	_hover_note = ""
	_hover_slot = -1
	_hover_item = -1
	draw_rect(Rect2(0, 0, 1280, 720), INK)
	draw_rect(Rect2(0, 0, 1280, 4), BRASS)
	_diamond(Vector2(51, 46), 17, GOLD)
	_diamond(Vector2(51, 46), 14, INK)
	_diamond(Vector2(51, 46), 8, JADE)
	_text("行装与锻造", 82, 44, 26, TEXT)
	_text("力量主属性" if loadout.melee else "智力主属性", 235, 47, 15, GOLD)
	var stats := loadout.stats
	_text("生命上限 %d     法力上限 %d     攻击 %.1f     护甲 %.2f" % [
		stats.max_hp, stats.max_mp, stats.dmg, stats.armor], 373, 46, 17, JADE, false, 553)
	_icon(COIN, 952, 28, 36)
	_text(str(loadout.gold), 1000, 46, 22, GOLD)
	_button(Rect2(1112, 24, 134, 44), "返回   B", "close")
	_panel(Rect2(34, 88, 438, 584), PANEL, RULE)
	_panel(Rect2(486, 88, 270, 584), PANEL, RULE)
	_panel(Rect2(770, 88, 476, 584), PANEL, BRASS)
	_inventory()
	_catalogue()
	_recipe()
	var preview := _preview()
	_comparison(preview)
	_text(_notice if _hover_note.is_empty() else _hover_note, 640, 695, 15, JADE, true, 1190)
	if not _pending.is_empty():
		_actions.clear()
		_confirmation()
	elif _details:
		_actions.clear()
		_stat_sheet(preview)


func _inventory() -> void:
	_text("已装备", 54, 116, 20, TEXT)
	_text("第 1、2 格可触发主动", 293, 116, 15, GOLD)
	var place := _index >= 0 and (not _equipped or _moving)
	for slot in Shop.SLOTS:
		var x := 54 + slot * 68
		var id: int = loadout.gear[slot]
		var r := Rect2(x, 143, 58, 58)
		var hot := _hit(r, "slot", slot)
		if hot: _hover_slot = slot
		var chosen := _equipped and slot == _index
		var edge := GOLD if chosen else (JADE if hot or place else (BRASS if slot < 2 else RULE))
		_panel(r, SELECTED if hot or chosen else INSET, edge)
		if id >= 0:
			_icon(ITEMS[id].icon, x + 7, 150, 44)
			if hot: _describe(id)
			if loadout.item_cd(slot) > 0:
				_badge("%ds" % ceili(loadout.item_cd(slot)), r.end, CORAL)
			elif id == Shop.DRUM: _badge("×%d" % loadout.charges(slot), r.end, JADE)
		else:
			_diamond(r.get_center(), 4, RULE)
		draw_rect(Rect2(x + 1, 144, 18, 18), INK)
		_text(str(slot + 1), x + 10, 153, 13, GOLD if slot < 2 else MUTED, true)
	draw_rect(Rect2(54, 220, 398, 1), RULE)
	_text("背包", 54, 247, 20, TEXT)
	_text("共 %d 件" % loadout.bag.size(), 114, 248, 15, MUTED)
	var groups := _bag_groups()
	var ids := groups.keys()
	var pages := maxi(1, ceili(ids.size() / float(BAG_PAGE)))
	_bag_page = clampi(_bag_page, 0, pages - 1)
	if pages > 1:
		_button(Rect2(280, 231, 54, 30), "上页", "page", (_bag_page + pages - 1) % pages)
		_text("%d / %d" % [_bag_page + 1, pages], 366, 246, 14, TEXT, true)
		_button(Rect2(398, 231, 54, 30), "下页", "page", (_bag_page + 1) % pages)
	else:
		_text("同类物品已归组", 338, 248, 15, MUTED)
	for i in BAG_PAGE:
		var r := Rect2(54 + i % 6 * 68, 268 + floori(i / 6.0) * 46, 58, 42)
		var offset := _bag_page * BAG_PAGE + i
		if offset >= ids.size():
			_panel(r, INSET, Color("213744"))
			continue
		var id: int = ids[offset]
		var group: Array = groups[id]
		var selected := not _equipped and _index in group
		var hot := _hit(r, "bag", _index if selected else group.front())
		_panel(r, SELECTED if selected or hot else INSET, GOLD if selected else (JADE if hot else RULE))
		_icon(ITEMS[id].icon, r.position.x + 13, r.position.y + 5, 32)
		if group.size() > 1: _badge("×%d" % group.size(), r.end, GOLD)
		if hot:
			_hover_item = id
			_describe(id)
	if loadout.bag.is_empty():
		_panel(Rect2(114, 292, 278, 40), PANEL, RULE)
		_text("掉落与购入的物品会放在这里", 253, 312, 16, MUTED, true)
	draw_rect(Rect2(54, 523, 398, 1), RULE)
	if _index < 0:
		_text("选中背包物品后，指向装备格预览替换效果。", 54, 556, 16, TEXT)
		_text("点击装备格确认穿戴。已装备的物品可卸下或出售。", 54, 587, 15, MUTED)
		_text("战斗和整备均可用药，两种药剂共用 8 秒冷却。", 54, 620, 15, GOLD)
		_text("返回战场后，按 3 回血，按 4 回蓝。", 54, 645, 15, MUTED)
		return
	_selection()


func _selection() -> void:
	var id: int = loadout.gear[_index] if _equipped else loadout.bag[_index].item
	var cd: float = loadout.item_cd(_index) if _equipped else loadout.bag[_index].cd
	var charges: int = loadout.charges(_index) if _equipped else loadout.bag[_index].charges
	var info: String = ITEMS[id].name
	if id == Shop.DRUM: info += "  ·  %d 次" % charges
	if cd > 0: info += "  ·  冷却 %d 秒" % ceili(cd)
	_text(info, 54, 546, 17, GOLD, false, 273)
	if not _equipped:
		var group := _group(id)
		if group.size() > 1:
			_button(Rect2(332, 532, 120, 30), "切换 %d/%d" % [group.find(_index) + 1, group.size()], "cycle")
	_text(_description(id), 54, 573, 14, MUTED, false, 399)
	var action_hint := "点装备格指定位置或替换"
	if _equipped: action_hint = "点击目标格交换位置" if _moving else "已装备在第 %d 格" % (_index + 1)
	_text(action_hint, 54, 599, 14, JADE)
	if id == Shop.DRUM and charges < 6:
		var free := not _group(Shop.DRUM_SCROLL).is_empty()
		var cost: int = ITEMS[Shop.DRUM_SCROLL].price
		_button(Rect2(310, 584, 142, 29), "卷轴补满" if free else "补满 %d 金" % cost, "charge")
	if _equipped:
		_button(Rect2(54, 619, 100, 38), "卸下", "remove")
		_button(Rect2(162, 619, 100, 38), "取消" if _moving else "换位", "move")
	else:
		_button(Rect2(54, 619, 208, 38), "一键装备", "equip", -1, true)
	_button(Rect2(270, 619, 182, 38), "出售   +%d 金" % Shop.refund(id), "sell")


func _preview() -> Dictionary:
	var slots := loadout.gear.duplicate()
	var id := _selected
	var slot := _compare_slot
	var removing := _index >= 0 and _equipped
	var recipe := _index < 0
	if removing:
		slot = _index
		if _moving:
			return {"id":slots[slot], "slot":slot, "title":"调整装备位置 · 属性不变",
				"selectable":false, "stats":loadout.stats}
	elif _index >= 0:
		id = loadout.bag[_index].item
	if not _details and _pending.is_empty():
		if _hover_item >= 0:
			id = _hover_item
			recipe = false
			removing = false
			slot = -1
		elif _hover_slot >= 0 and (not removing or slots[_hover_slot] >= 0):
			slot = _hover_slot
			removing = slots[slot] >= 0 and (_index < 0 or _equipped)
	var title: String
	var selectable := false
	var spent: Array = loadout.quote(id, true).slots if recipe and _use_gear and not removing else []
	if removing:
		id = slots[slot]
		slots[slot] = -1
		title = "卸下第 %d 格 · %s" % [slot + 1, ITEMS[id].name]
	elif not spent.is_empty():
		for used in spent: slots[used] = -1
		slots[spent.front()] = id
		title = "合成%s · 消耗 %d 件穿戴物" % [ITEMS[id].name, spent.size()]
	else:
		selectable = true
		if slot < 0: slot = maxi(0, loadout.free_slot(id))
		title = "%s第 %d 格 · %s" % ["替换" if slots[slot] >= 0 else "穿戴到", slot + 1, ITEMS[id].name]
		slots[slot] = id
	return {"id":id, "slot":slot, "title":title, "selectable":selectable, "stats":loadout.stats_for(slots)}


func _number(value: float, digits := 3) -> String:
	return String.num(value, digits).trim_suffix(".0")


func _delta(value: float) -> String:
	if absf(value) < 0.0005: return "—"
	return ("+" if value > 0 else "") + _number(value)


func _change_color(key: String, diff: float) -> Color:
	if absf(diff) < 0.0005: return MUTED
	if key in ["period", "attack_point"]: diff = -diff
	return JADE if diff > 0 else CORAL


func _comparison(preview: Dictionary) -> void:
	_text("预览  " + preview.title, 54, 380, 15, GOLD, false, 290)
	_button(Rect2(355, 364, 97, 31), "属性明细", "details")
	for i in 10:
		var key: String = STAT_ROWS[i][0]
		var before: float = loadout.stats[key]
		var after: float = preview.stats[key]
		var x := 54 + 203 * (i % 2)
		var y := 409 + floori(i / 2.0) * 24
		var digits := 3 if key in ["period", "attack_point"] else 2
		_text(STAT_ROWS[i][1], x, y, 14, MUTED)
		if absf(after - before) < 0.0005:
			_text(_number(before, digits), x + 67, y, 14, MUTED)
		else:
			var change := "%s → %s" % [_number(before, digits), _number(after, digits)]
			_text(change, x + 67, y, 14, _change_color(key, after - before), false, 128)


func _stat_sheet(preview: Dictionary) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("030a11df"))
	_panel(Rect2(101, 38, 1078, 644), PANEL, BRASS)
	_text("属性明细", 131, 79, 23, GOLD)
	_text(preview.title, 268, 79, 19, TEXT)
	_button(Rect2(1029, 59, 119, 38), "返回  Esc", "close")
	_text("物品词条    " + _description(preview.id), 131, 120, 16, JADE, false, 985)
	var x := [137, 257, 352, 448, 546, 642, 727]
	var headers := ["属性", "空装", "装备合计", "当前", "预览后", "变化", "预览值的计算方式"]
	for i in headers.size():
		_text(headers[i], x[i], 164, 15, GOLD, i > 0 and i < 6)
	var naked := loadout.stats_for([])
	for i in STAT_ROWS.size():
		var row: Array = STAT_ROWS[i]
		var key: String = row[0]
		var y := 197 + i * 29
		if i % 2 == 0: draw_rect(Rect2(124, y - 14, 1030, 28), INSET)
		var before: float = loadout.stats[key]
		var after: float = preview.stats[key]
		var color := _change_color(key, after - before)
		_text(row[1], x[0], y, 15, TEXT)
		_text(_number(naked[key]), x[1], y, 15, MUTED, true)
		_text(_delta(before - naked[key]), x[2], y, 15, JADE, true)
		_text(_number(before), x[3], y, 15, TEXT, true)
		_text(_number(after), x[4], y, 15, color, true)
		_text(_delta(after - before), x[5], y, 15, color, true)
		var rule: String = row[2]
		if key == "dmg":
			var primary: int = preview.stats.strength if loadout.melee else preview.stats.intelligence
			var direct: float = after - loadout.base.dmg - primary
			rule = rule % [_number(loadout.base.dmg), _number(direct), "力量" if loadout.melee else "智力", primary]
		_text(rule, x[6], y, 14, MUTED, false, 418)
	draw_rect(Rect2(130, 570, 1020, 1), RULE)
	if preview.selectable:
		_text("选择预览位置", 131, 606, 16, TEXT)
		for slot in 6:
			var id: int = loadout.gear[slot]
			var label := "%d  %s" % [slot + 1, ITEMS[id].name if id >= 0 else "空位"]
			_button(Rect2(278 + slot * 145, 587, 137, 38), label, "compare", slot, preview.slot == slot)
	elif _moving:
		_text("换位不改变面板属性。只有第 1、2 格能发动主动效果。", 131, 606, 16, TEXT)
	else:
		_text("预览已扣除将卸下或参与合成的装备。", 131, 606, 16, TEXT)
	_text("空装按当前等级计算。装备合计显示当前穿戴相对空装的变化。换装保留生命和法力比例。预览不消耗物品和金币。", 131, 649, 15, MUTED)


func _catalogue() -> void:
	_text("装备商店", 506, 116, 20, TEXT)
	_text("背包补差", 674, 117, 15, MUTED)
	for i in Loadout.PRODUCTS.size():
		var id: int = Loadout.PRODUCTS[i]
		var item: Dictionary = ITEMS[id]
		var r := Rect2(501, 140 + i * 41, 240, 37)
		var hot := _hit(r, "catalogue", id)
		var chosen := _selected == id
		_panel(r, SELECTED if chosen else (HOVER if hot else INSET), GOLD if chosen else (JADE if hot else RULE))
		_icon(item.icon, 507, r.position.y + 4, 29)
		_text(item.name, 545, r.get_center().y, 16, TEXT)
		var price: int = loadout.quote(id).price
		_text("%d 金" % price if price > 0 else "可合成", 674, r.get_center().y, 15, GOLD if price <= loadout.gold else MUTED)
		if loadout.target == id:
			_text("计划", 627, r.get_center().y, 13, JADE)
		elif id in [Shop.DRUM, Shop.BKB]:
			_text("主动", 627, r.get_center().y, 13, JADE)
	_text("补给", 506, 567, 17, TEXT)
	_text("每瓶恢复上限的 30%", 594, 567, 14, MUTED)
	for i in 2:
		var r := Rect2(501 + 123 * i, 587, 117, 68)
		var hot := _hit(r, "potion", i)
		var tint := CORAL if i == 0 else Color("8ecbff")
		_panel(r, HOVER if hot else INSET, tint if hot else RULE)
		draw_texture_rect(POTIONS[i], Rect2(r.position + Vector2(9, 9), Vector2(18, 22)), false)
		_text("%s ×%d" % ["生命" if i == 0 else "法力", loadout.potions[i]], r.position.x + 35, 607, 16, tint, false, 76)
		_text("购买  %d 金" % Loadout.POTION_PRICE, r.get_center().x, 635, 14, GOLD if loadout.gold >= Loadout.POTION_PRICE else MUTED, true)
		if hot:
			_hover_note = "购买%s，返回后按 %d 使用。整备或战斗中恢复上限的 30%%，两种药剂共用 8 秒冷却。" % [Loadout.POTION_NAMES[i], i + 3]


func _recipe() -> void:
	var item: Dictionary = ITEMS[_selected]
	var order := loadout.quote(_selected, _use_gear)
	_icon(item.icon, 789, 110, 58)
	_text(item.name, 863, 125, 23, GOLD)
	_text("总价 %d 金" % item.price, 864, 157, 16, MUTED)
	_text(_description(_selected), 790, 193, 16, TEXT, false, 434)
	var detail := "点材料旁的价格单独购买，或直接补齐全部缺件。"
	match _selected:
		Shop.BKB: detail = "免疫魔法 10 至 5 秒，不能抵挡物理狙击。"
		Shop.DRUM: detail = "主动加速 6 秒，冷却 30 秒。共 6 次，可用卷轴补充。"
		Shop.SCEPTER: detail = "碎阵锤的溅射伤害由 50% 提升至 100%。" if loadout.melee else "霆火变为纯粹伤害，施法距离提升到 900。"
		73, 74: detail = "多双靴子只取最高的固定移速加成。"
	_text(detail, 790, 219, 14, JADE, false, 434)
	draw_rect(Rect2(790, 240, 436, 1), RULE)
	_text("所需材料", 790, 266, 17, TEXT)
	var toggle := Rect2(1039, 248, 186, 35)
	var hot := _hit(toggle, "toggle")
	_panel(toggle, SELECTED if _use_gear or hot else INSET, JADE if _use_gear else RULE)
	draw_rect(Rect2(1053, 258, 15, 15), JADE if _use_gear else MUTED, _use_gear)
	_text("计入已装备部件", 1081, 266, 15, JADE if _use_gear else MUTED)
	for i in order.rows.size():
		var row: Dictionary = order.rows[i]
		var part: Dictionary = ITEMS[row.item]
		var y: int = 294 + i * 46
		draw_rect(Rect2(790, y, 436, 42), INSET)
		_icon(part.icon, 797, y + 4, 34)
		_text(part.name, 845, y + 21, 15, TEXT)
		if Rect2(790, y, 280, 42).has_point(_cursor):
			_hover_item = row.item
			_describe(row.item)
		match row.source:
			"bag": _text("背包已有", 1150, y + 21, 15, JADE, true)
			"gear": _text("消耗第 %d 格" % (row.slot + 1), 1150, y + 21, 15, GOLD, true)
			"missing":
				_text("缺件", 1018, y + 21, 14, MUTED)
				_button(Rect2(1076, y + 3, 145, 36), "购买  %d 金" % part.price, "part", row.item)
	draw_rect(Rect2(790, 529, 436, 1), RULE)
	_text("还需支付", 790, 555, 16, MUTED)
	_text("%d 金" % order.price, 884, 554, 19, GOLD)
	if order.price > loadout.gold: _text("还差 %d 金" % (order.price - loadout.gold), 1129, 555, 15, CORAL, true)
	elif order.price < item.price: _text("已抵扣 %d 金" % (item.price - order.price), 1129, 555, 15, JADE, true)
	var note := "设置计划后，背包材料齐全时自动合成一件。"
	if loadout.target == _selected: note = "计划中 · 只消耗背包材料，整备时自动合成。"
	if not order.slots.is_empty(): note = "需要确认替换，成品将放在第 %d 格。" % (order.slots.front() + 1)
	_text(note, 790, 587, 15, MUTED)
	_button(Rect2(790, 613, 161, 44), "取消计划" if loadout.target == _selected else "设为计划", "plan")
	var action := "补齐并合成" if order.price > 0 else "立即合成"
	if not order.slots.is_empty(): action = "查看替换"
	_button(Rect2(961, 613, 265, 44), "%s   %d 金" % [action, order.price], "buy", -1, order.price <= loadout.gold)


func _confirmation() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("030a11df"))
	_panel(Rect2(382, 155, 516, 410), PANEL, GOLD)
	_text("确认消耗已装备的部件", 640, 193, 22, GOLD, true)
	_text("以下装备将被用于合成，确认后无法撤回。", 640, 232, 16, TEXT, true)
	for i in _pending.slots.size():
		var slot: int = _pending.slots[i]
		var item: Dictionary = ITEMS[loadout.gear[slot]]
		_icon(item.icon, 446, 255 + 37 * i, 32)
		_text("第 %d 格    %s" % [slot + 1, item.name], 502, 271 + i * 37, 16, TEXT)
	_text("支付 %d 金，%s换入第 %d 格" % [_pending.price, ITEMS[_selected].name, _pending.slots.front() + 1], 640, 464, 17, JADE, true)
	_button(Rect2(416, 495, 208, 44), "取消", "close")
	_button(Rect2(655, 495, 208, 44), "确认替换", "confirm", -1, true)


func _description(id: int) -> String:
	var description: String = ITEMS[id].desc
	if id == Shop.SCEPTER and loadout.melee:
		description = description.replace("强化术士大招", "强化碎阵锤")
	return description


func _describe(id: int) -> void:
	_hover_note = "%s   ·   %s" % [ITEMS[id].name, _description(id)]


func _hit(r: Rect2, action: String, arg := -1) -> bool:
	_actions.append([r, action, arg])
	return r.has_point(_cursor)


func _button(r: Rect2, text: String, action: String, arg := -1, primary := false) -> void:
	var over := _hit(r, action, arg)
	var fill := HOVER if over else INSET
	if primary: fill = Color("ffdc95") if over else GOLD
	_panel(r, fill, GOLD if over or primary else RULE)
	_text(text, r.get_center().x, r.get_center().y, 16 if r.size.y > 36 else 14, INK if primary else TEXT, true, r.size.x - 10)


func _panel(r: Rect2, fill: Color, edge: Color) -> void:
	var cut := 5
	var a := r.position
	var b := r.end
	var shape := PackedVector2Array([
		a + Vector2(cut, 0), Vector2(b.x - cut, a.y), Vector2(b.x, a.y + cut), b - Vector2(0, cut),
		b - Vector2(cut, 0), Vector2(a.x + cut, b.y), Vector2(a.x, b.y - cut), a + Vector2(0, cut),
	])
	draw_colored_polygon(shape, fill)
	shape.append(shape[0])
	draw_polyline(shape, edge, 1.2, true)


func _icon(texture: Texture2D, x: float, y: float, side: float) -> void:
	draw_texture_rect(texture, Rect2(x, y, side, side), false)


func _diamond(p: Vector2, side: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p - Vector2(0, side), p + Vector2(side, 0),
			p + Vector2(0, side), p - Vector2(side, 0)]), color)


func _badge(text: String, end: Vector2, color: Color) -> void:
	var w := minf(54, _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 8)
	draw_rect(Rect2(end.x - w - 1, end.y - 19, w, 18), INK)
	_text(text, end.x - w / 2 - 1, end.y - 10, 13, color, true, w)


func _text(text: String, x: float, y: float, size: int, color: Color, center := false, width := 1280.0) -> void:
	var length := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if length > width:
		size = maxi(12, floori(size * width / length))
		length = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if center: x -= length * 0.5
	var pos := Vector2(x, y + (_font.get_ascent(size) - _font.get_descent(size)) * 0.5).round()
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, width, size, color)
