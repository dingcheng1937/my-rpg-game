extends Control
## Modal inventory and chest draft. Only a completed action mutates the loadout.
signal closed

const Items = preload("res://scenes/hunt/items.gd")
const Forge = preload("res://scenes/hunt/forge_panel.gd")
const COIN = preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Money.png")
const MAGE = preload("res://Sprites/Actor/Characters/NinjaMageOrange/Faceset.png")
const WARDEN = preload("res://Sprites/Actor/Characters/KnightGold/Faceset.png")
const Ranger = preload("res://scenes/hunt/ranger.gd")
const PACK = preload("res://Sprites/Bag.png")
const CHEST = preload("res://Sprites/Items/Treasure/BigTreasureChest.png")
const POTIONS = [preload("res://Sprites/Items/Potion/LifePot.png"), preload("res://Sprites/Items/Potion/WaterPot.png")]

const INK := Color("081619")
const PANEL := Color("10282d")
const WELL := Color("07171c")
const LINE := Color("315056")
const GOLD := Color("f6ce86")
const BRASS := Color("ad8652")
const PAPER := Color("faf3db")
const MUTED := Color("a1bdbd")
const JADE := Color("70f2c0")
const RED := Color("ff9b78")
const TINT := [Color("c0d6cf"), Color("7ddcf7"), Color("cfacff"), Color("ffbd62")]
const GRADES := ["基础", "进阶", "精良", "珍稀"]
const ATTRS := [["dmg","攻击"], ["armor","护甲"], ["max_hp","生命"], ["max_mp","法力"],
	["ias","攻速"], ["speed","移速"], ["hp_regen","回血 / 秒"], ["regen","回蓝 / 秒"]]

# A hit is a (kind, index) pair. Bag indices are absolute even while paging.
enum { NONE, GEAR, BAG, OFFER, STOW, CLOSE, PAGE, TOGGLE, SALVAGE, ACCEPT, CANCEL, SELL, BROWSE, REFILL }
const PER_PAGE := 18
const BAG_GRID := Rect2(118, 338, 574, 260)
const EXIT := Rect2(1024, 62, 140, 44)
const SWITCH := Rect2(842, 62, 163, 44)
const ACTION := Rect2(755, 547, 99, 40)
const TRADE := Rect2(865, 547, 121, 40)
const SELL_BUTTON := Rect2(997, 547, 148, 40)
const REFILL_BUTTON := Rect2(1033, 205, 107, 35)
const YES := Rect2(652, 390, 174, 46)
const NO := Rect2(454, 390, 174, 46)
const EMPTY := Vector2i.ZERO

var _font := SystemFont.new()
var _bold := SystemFont.new()
var _data
var _offers := []
var _tier := 0
var _level := 1
var _page := 0
var _cursor := Vector2(-100, -100)
var _pressed := EMPTY
var _origin := Vector2.ZERO
var _drag := EMPTY
var _selected := EMPTY
var _confirm := NONE
var _notice := ""
var forge: Forge
var gear_keys := Items.KEYS
var recipient := ""


func _init(shop: Forge = null) -> void:
	forge = shop if shop!=null else Forge.new()


func _ready() -> void:
	_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC"])
	_bold.font_names = _font.font_names
	_bold.font_weight = 700
	texture_filter = TEXTURE_FILTER_NEAREST
	size = Vector2(1280, 720)
	forge.setup(self)
	hide()


func open_inventory(loadout) -> void:
	forge.close()
	_data = loadout
	_offers.clear()
	_page = 0
	_reset()
	_cursor = get_local_mouse_position()
	_notice = ""
	show()
	queue_redraw()


func open_forge(loadout) -> void:
	open_inventory(loadout)
	_browse()


func _browse() -> void:
	var id := _item(_selected)
	_reset()
	forge.open(id)


func _return_to_bag() -> void:
	forge.close()
	_reset()
	_page = mini(_page, _pages() - 1)
	_notice = ""
	queue_redraw()


func open_chest(loadout, choices: Array, tier: int, level: int) -> void:
	open_inventory(loadout)
	_offers = choices.duplicate()
	_tier = clampi(tier, 0, 3)
	_level = level


func begin_drag(slot: int, point: Vector2) -> void:
	if slot < 0 or slot >= 6 or _data.gear[slot] < 0: return
	_drag = Vector2i(GEAR, slot)
	_pressed = _drag
	_cursor = point
	queue_redraw()


func _reset() -> void:
	_pressed = EMPTY
	_drag = EMPTY
	_selected = EMPTY
	_confirm = NONE


func _finish() -> void:
	forge.close()
	_reset()
	hide()
	closed.emit()


func _pages() -> int:
	return maxi(1, ceili(_data.bag.size() / float(PER_PAGE)))


func _gear_rect(i: int) -> Rect2:
	return Rect2(118 + i * 97, 197, 82, 82) if _offers.is_empty() else Rect2(400 + i * 82, 514, 70, 70)


func _bag_rect(i: int) -> Rect2:
	return Rect2(118 + i % 6 * 97, 338 + floori(i / 6.0) * 90, 82, 80)


func _card(i: int) -> Rect2:
	return Rect2(115 + i * 357, 140, 336, 320)


func _stow(i: int) -> Rect2:
	return Rect2(_card(i).position.x + 184, 398, 130, 42)


func _page_button(delta: int) -> Rect2:
	return Rect2(482 if delta < 0 else 634, 294, 52, 32)


func _hit() -> Vector2i:
	if _confirm:
		if YES.has_point(_cursor): return Vector2i(ACCEPT, 0)
		if NO.has_point(_cursor): return Vector2i(CANCEL, 0)
		return EMPTY
	for i in 6:
		if _gear_rect(i).has_point(_cursor): return Vector2i(GEAR, i)
	if not _offers.is_empty():
		for i in _offers.size():
			if _stow(i).has_point(_cursor): return Vector2i(STOW, i)
			if _card(i).has_point(_cursor): return Vector2i(OFFER, i)
		return EMPTY
	if EXIT.has_point(_cursor): return Vector2i(CLOSE, 0)
	if SWITCH.has_point(_cursor): return Vector2i(BROWSE, 0)
	if _selected != EMPTY and SELL_BUTTON.has_point(_cursor) and _refund() > 0: return Vector2i(SELL, 0)
	if _can_refill() and REFILL_BUTTON.has_point(_cursor): return Vector2i(REFILL, 0)
	if _selected != EMPTY and ACTION.has_point(_cursor): return Vector2i(TOGGLE, 0)
	if _selected.x == BAG and TRADE.has_point(_cursor): return Vector2i(SALVAGE, 0)
	for delta in [-1, 1]:
		if _page_button(delta).has_point(_cursor): return Vector2i(PAGE, delta)
	if BAG_GRID.has_point(_cursor):
		for i in PER_PAGE:
			if _bag_rect(i).has_point(_cursor):
				return Vector2i(BAG, i + _page * PER_PAGE)
		# Dropping between bag cells also unequips a worn item.
		if _drag.x == GEAR: return Vector2i(BAG, -1)
	return EMPTY


func _item(ref: Vector2i) -> int:
	if ref.y < 0: return -1
	match ref.x:
		GEAR: return _data.gear[ref.y]
		BAG: return _data.bag[ref.y].item if ref.y < _data.bag.size() else -1
		OFFER, STOW: return _offers[ref.y]
	return -1


func handle_input(event: InputEvent) -> void:
	if not visible: return
	queue_redraw()
	if forge.active:
		forge.handle_input(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_B]:
			if _drag != EMPTY or _confirm or not _offers.is_empty():
				_reset()
			else:
				_finish()
		elif event.keycode == KEY_C and _offers.is_empty() and not _confirm and _pressed == EMPTY:
			_browse()
		elif not _confirm and _pressed == EMPTY and not _offers.is_empty():
			var index: int = event.keycode - KEY_1
			if index >= 0 and index < _offers.size(): _take(index)
		return
	if not event is InputEventMouse: return
	_cursor = get_global_transform_with_canvas().affine_inverse() * event.position
	if _drag == EMPTY and _item(_pressed) >= 0 and _origin.distance_to(_cursor) >= 6:
		if _offers.is_empty() or _pressed.x in [OFFER, STOW]: _drag = _pressed
	if not event is InputEventMouseButton: return
	var hit := _hit()
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_reset()
		_notice = ""
	elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed and _offers.is_empty() and not _confirm:
			_flip(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_notice = ""
			_pressed = hit
			_origin = _cursor
		else:
			var source := _drag
			var click := _pressed != EMPTY and _pressed == hit
			_pressed = EMPTY
			_drag = EMPTY
			if source != EMPTY: _drop(source, hit)
			elif click: _click(hit)


func _flip(delta: int) -> void:
	var next := clampi(_page + delta, 0, _pages() - 1)
	if next == _page: return
	_page = next
	if _drag == EMPTY: _pressed = EMPTY
	_selected = EMPTY
	_notice = ""


func _take(index: int, slot := -2) -> void:
	var item: int = _offers[index]
	if slot == -2: slot = _data.free_slot(item)
	if _data.claim(item, slot, true):
		_finish()
	else:
		_notice = "领取失败，请重新选择。"


func _click(hit: Vector2i) -> void:
	match hit.x:
		CLOSE: _finish()
		OFFER: _take(hit.y)
		STOW: _take(hit.y, -1)
		PAGE: _flip(hit.y)
		GEAR, BAG:
			if not _offers.is_empty(): return
			if hit.x == GEAR and _selected.x == BAG:
				_drop(_selected, hit)
			else:
				_selected = EMPTY if hit == _selected or _item(hit) < 0 else hit
		TOGGLE:
			if _selected.x == GEAR:
				_drop(_selected, Vector2i(BAG, -1))
			elif _material_only(_item(_selected)):
				_browse()
			else:
				var slot: int = _data.free_slot(_item(_selected))
				if slot < 0:
					_notice = "装备栏已满，请点选要替换的装备格。"
				else: _drop(_selected, Vector2i(GEAR, slot))
		BROWSE: _browse()
		SALVAGE, SELL, REFILL: _confirm = hit.x
		CANCEL: _confirm = NONE
		ACCEPT:
			match _confirm:
				SELL:
					_data.sell(_selected.y, _selected.x == GEAR)
					_notice = _data.message
				REFILL:
					_data.recharge(_selected.y, _selected.x == GEAR)
					_notice = _data.message
				SALVAGE:
					if _data.salvage(_selected.y):
						_notice = "已回收，获得生命药剂和法力药剂各一瓶。"
						_data.message = _notice
			_reset()
			_page = mini(_page, _pages() - 1)


func _drop(source: Vector2i, target: Vector2i) -> void:
	if source == target or _item(source) < 0: return
	if source.x in [OFFER, STOW]:
		if target.x == GEAR: _take(source.y, target.y)
		return
	if target.x not in [GEAR, BAG]: return
	var moved := false
	var name_ := Items.title(_item(source))
	if target.x == GEAR:
		moved = _data.equip(source.y, target.y) if source.x == BAG else _data.swap_slots(source.y, target.y)
		_notice = "%s  ·  已装备在第 %d 格" % [name_, target.y + 1]
	elif source.x == GEAR and _item(target) >= 0:
		var replacement := Items.title(_item(target))
		moved = _data.equip(target.y, source.y)
		_notice = "%s  ·  已替换%s" % [replacement, name_]
	elif source.x == GEAR:
		moved = _data.unequip(source.y)
		if moved: _page = _pages() - 1
		_notice = "%s  ·  已收入背包" % name_
	elif _item(target) >= 0:
		moved = _data.swap_bag(source.y, target.y)
		_notice = "已交换背包物品的位置。"
	if moved: _data.message = _notice
	else: _notice = ""
	_selected = EMPTY
	_page = mini(_page, _pages() - 1)

# All positions are in the HUD's 1280 × 720 canvas.
func _draw() -> void:
	if not _data: return
	var chest := not _offers.is_empty()
	var hot := _hit()
	draw_rect(Rect2(0, 0, 1280, 720), Color("041018c4"))
	_frame(Rect2(76, 36, 1128, 658), Color("030b0e95"), Color("030b0e95"))
	_frame(Rect2(76, 28, 1128, 658), INK, BRASS, true)
	_frame(Rect2(84, 36, 1112, 642), PANEL, Color("735e40"))
	draw_rect(Rect2(90, 123, 1100, 492), Color("0c2025"))
	for y in [122, 614]:
		_rule(100, y, 1080)
	if forge.active:
		forge.draw()
		return
	if chest:
		draw_texture_rect_region(CHEST, Rect2(113, 55, 64, 56), Rect2(16, 0, 16, 14))
		_label("选择一件战利品", 199, 83, 28, PAPER, false, 252, true)
		_label("Lv. %d   ·   %s宝箱" % [_level, "首领" if _tier == 3 else "队长"], 461, 85, 18, TINT[_tier])
		_label(_chest_hint(), 700, 85, 16, MUTED)
		_pause(1047)
		_rewards(hot)
	else:
		draw_texture_rect(PACK, Rect2(118, 58, 44, 50), false)
		_label("背包与装备", 186, 84, 28, PAPER, false, 220, true)
		for i in 2:
			draw_texture_rect(POTIONS[i], Rect2(365 + 86 * i, 69, 22, 28), false)
			_label("× %d" % _data.potions[i], 395 + 86 * i, 84, 17, PAPER, false, 53)
		_wallet()
		_button(SWITCH, "装备合成   C" if recipient.is_empty() else "小队商店   C", hot.x == BROWSE, true)
		_button(EXIT, "返回   B", hot.x == CLOSE)
		_inventory(hot)
	if _drag != EMPTY: _draw_drag(hot)
	if _confirm: _confirmation(hot)


func _chest_hint() -> String:
	return "材料全额抵扣  ·  战利品按标价 %d%% 出售" % _data.loot_sale_percent


func _draw_drag(_hot: Vector2i) -> void:
	var p := _cursor + Vector2(10, -66)
	_frame(Rect2(p, Vector2(62, 62)), INK, JADE)
	_icon(_item(_drag), p + Vector2(31, 31), 50)


func _wallet() -> void:
	draw_texture_rect(COIN, Rect2(553, 67, 34, 34), false)
	_label("%d 金" % _data.gold, 596, 84, 18, GOLD, false, 108, true)
	_pause(710)


func _pause(x: int) -> void:
	for dx in [0, 8]:
		draw_rect(Rect2(x + dx, 77, 4, 14), GOLD)
	_label("战斗已暂停" if recipient.is_empty() else recipient+" · 暂停", x + 24, 84, 16, GOLD, false, 105)


func _rewards(hot: Vector2i) -> void:
	var full: bool = -1 not in _data.gear
	for i in _offers.size():
		var r := _card(i)
		var x := r.position.x
		var cx := r.get_center().x
		var item: int = _offers[i]
		var grade := Items.tier(item)
		var tint: Color = TINT[grade]
		var focus := (_drag.y == i and _drag != EMPTY) or (_drag == EMPTY and hot.y == i and hot.x in [OFFER, STOW])
		var edge := JADE if focus else tint
		_frame(r, Color("133537") if focus else PANEL, edge, true)
		# Small stepped aureole and starbursts behind each prize.
		var center := Vector2(cx, 222)
		for j in 7:
			_gem(center, 73 - 7 * j, Color(tint, 0.045))
		for side in [-1, 1]:
			_spark(center + Vector2(91 * side, -8 * side), edge)
			_gem(center + Vector2(69 * side, 30 * side), 3, edge)
		_icon(item, center, 92)
		_label(GRADES[grade], x + 23, 174, 16, tint)
		_frame(Rect2(x + 274, 157, 36, 32), INK, LINE)
		_label(str(i + 1), x + 292, 173, 17, PAPER, true, 30, true)
		_label(Items.title(item), cx, 296, 24, PAPER, true, 290, true)
		_lines(_data.item_description(item), cx, 354, 17, MUTED, 290, 3)
		if full:
			_button(Rect2(x + 22, 398, 292, 42), "收入背包", focus, true)
		else:
			_button(Rect2(x + 22, 398, 150, 42), "立即穿戴", focus and hot.x != STOW, true)
			_button(_stow(i), "收入背包", hot == Vector2i(STOW, i))
	_label("当前装备", 346, 533, 18, PAPER, true, 100, true)
	_label("拖入换装", 346, 565, 15, GOLD, true)
	_label("背包", 944, 533, 17, MUTED, true)
	_label("%d 件" % _data.bag.size(), 944, 565, 16, PAPER, true)
	for i in 6: _slot(Vector2i(GEAR, i), _gear_rect(i), hot)
	var help := "按 1、2、3 选取并穿戴    ·    拖到指定装备格可替换，原装备收入背包"
	if full: help = "装备栏已满，按 1、2、3 选取并收入背包    ·    拖到指定装备格可直接替换"
	if _drag != EMPTY:
		if hot.x == GEAR:
			help = _replacement(_item(_drag), hot.y)
		else: help = "拖至下方装备格穿戴    ·    右键取消拖动"
	elif hot.x == GEAR and _item(hot) >= 0:
		help = "%s    ·    %s" % [Items.title(_item(hot)), _description(hot)]
	_note(help)


func _replacement(id: int, slot: int) -> String:
	var old: int = _data.gear[slot]
	var text := "穿戴到第 %d 格" % (slot + 1) if old < 0 else "替换%s" % Items.title(old)
	var slots: Array = _data.gear.duplicate()
	slots[slot] = id
	var preview: Dictionary = _data.stats_for(slots)
	for pair in ATTRS:
		var delta: float = preview[pair[0]] - _data.stats[pair[0]]
		if absf(delta) >= 0.005:
			text += "    %s %s" % [pair[1], _signed(delta)]
	return text


func _inventory(hot: Vector2i) -> void:
	_label("已装备", 118, 161, 21, PAPER, false, 120, true)
	_label("主动装备快捷键     "+"   ".join(gear_keys), 414, 163, 15, GOLD)
	for i in 6: _slot(Vector2i(GEAR, i), _gear_rect(i), hot)
	_label("背包", 118, 309, 20, PAPER, false, 70, true)
	_label("共 %d 件" % _data.bag.size(), 182, 311, 15, MUTED)
	for d in [-1, 1]:
		var enabled: bool = _page + d >= 0 and _page + d < _pages()
		_button(_page_button(d), "上页" if d < 0 else "下页", hot == Vector2i(PAGE, d) and enabled, false, enabled)
	_label("%d / %d" % [_page + 1, _pages()], 584, 310, 15, MUTED, true)
	for i in PER_PAGE: _slot(Vector2i(BAG, i + _page * PER_PAGE), _bag_rect(i), hot)
	if _data.bag.is_empty() and _drag == EMPTY:
		_frame(Rect2(208, 440, 387, 52), PANEL, LINE)
		_label("背包为空，开启宝箱可获得装备", 401, 466, 16, MUTED, true)
	_details(hot)
	var help := "拖动装备可换位或卸下    ·    选中背包物品后点装备格穿戴    ·    滚轮翻页"
	if _drag != EMPTY:
		help = "松手完成移动    ·    右键或 Esc 取消拖动"
		if _drag.x == BAG and hot.x == GEAR: help = _replacement(_item(_drag), hot.y)
		elif _drag.x == GEAR and hot.x == BAG and _item(hot) >= 0:
			help = "换上%s    ·    " % Items.title(_item(hot)) + _replacement(_item(hot), _drag.y)
	elif _selected.x == BAG:
		help = "点装备格穿戴，替换下来的物品会收入背包    ·    右键取消选择"
	_note(help)


func _details(hot: Vector2i) -> void:
	_frame(Rect2(730, 143, 438, 462), PANEL, LINE, true)
	var ref := _drag if _drag != EMPTY else _selected
	if ref == EMPTY and _item(hot) >= 0: ref = hot
	var id := _item(ref)
	if id < 0:
		var portrait: Texture2D = _data.portrait_override()
		if not portrait: portrait = Ranger.PORTRAIT if _data.ranger else (WARDEN if _data.melee else MAGE)
		draw_texture_rect(portrait, Rect2(763, 170, 76, 76), false)
		_label(_data.hero_title(), 861, 194, 24, PAPER, false, 270, true)
		_label("Lv. %d" % _data.level, 861, 228, 18, GOLD)
		_label("悬停查看装备效果，拖动时可预览属性变化。", 950, 290, 16, MUTED, true, 398)
	else:
		var tint: Color = TINT[Items.tier(id)]
		_frame(Rect2(758, 164, 86, 86), INK, tint)
		_icon(id, Vector2(801, 207), 68)
		_label(Items.title(id), 861, 190, 22, PAPER, false, 280, true)
		var kind: String = "卷轴" if Items.scroll(id) else ("主动" if Items.active(id) else GRADES[Items.tier(id)])
		if Items.price(id) == 0: kind = "首领限定"
		_label(kind + ("  ·  第 %d 格" % (ref.y + 1) if ref.x == GEAR else "  ·  背包"), 861, 225, 16, tint)
		if _can_refill(): _button(REFILL_BUTTON, "补充次数", hot.x == REFILL)
		_lines(_description(ref), 950, 291, 16, PAPER, 386, 3)
	var comparison := _comparison(ref,hot)
	var preview: Dictionary = comparison.stats
	_rule(760, 335, 378)
	_label(comparison.heading, 760, 360, 16, GOLD, false, 380, true)
	for i in ATTRS.size():
		var x := 760 + (i % 2) * 200
		var y := 396 + floori(i / 2.0) * 36
		var key: String = ATTRS[i][0]
		var value: float = preview[key]
		var diff: float = value - _data.stats[key]
		_label(ATTRS[i][1], x, y, 15, MUTED)
		_label(String.num(value, 2).trim_suffix(".0"), x + 71, y, 16, PAPER, false, 54)
		if absf(diff) >= 0.005:
			_label(_signed(diff), x + 129, y, 15, JADE if diff > 0 else RED, false, 62)
	if _selected == EMPTY:
		_label("仅穿戴中的装备生效", 950, 566, 16, GOLD, true)
	else:
		var bag := _selected.x == BAG
		var label := "穿戴" if bag else "卸下"
		if bag and _material_only(_item(_selected)): label = "看配方"
		_button(ACTION, label, hot.x == TOGGLE, true)
		if bag: _button(TRADE, "回收换药", hot.x == SALVAGE)
		if _refund() > 0: _button(SELL_BUTTON, "出售  %d 金" % _refund(), hot.x == SELL)
		else: _label("不可出售", 1071, 567, 16, MUTED, true)


func _comparison(ref: Vector2i, hot: Vector2i) -> Dictionary:
	var id := _item(ref)
	var heading := "当前属性"
	if id < 0: return {"heading":heading,"stats":_data.stats}
	var slots: Array = _data.gear.duplicate()
	if ref.x == GEAR:
		if _drag != EMPTY and hot.x == BAG and _item(hot) >= 0:
			heading = "换上%s后" % Items.title(_item(hot))
			slots[ref.y] = _item(hot)
		elif _drag == EMPTY or hot.x == BAG:
			heading = "卸下后"
			slots[ref.y] = -1
	else:
		var slot: int = hot.y if hot.x == GEAR else _data.free_slot(id)
		if slot >= 0:
			heading = "穿戴到第 %d 格后" % (slot + 1)
			slots[slot] = id
		elif _material_only(id): heading = "配方卷轴，拖到装备格也可穿戴"
		else: heading = "装备已满，指向替换格预览"
	return {"heading":heading,"stats":_data.stats_for(slots)}


func _refund() -> int:
	return _data.resale(_selected.y, _selected.x == GEAR)


func _material_only(id: int) -> bool:
	return Items.scroll(id) and not Items.active(id)


func _can_refill() -> bool:
	return _selected != EMPTY and _item(_selected) == _data.Shop.DRUM and _charges(_selected) < 6


func _confirmation(hot: Vector2i) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("040d12d9"))
	_frame(Rect2(392, 240, 496, 240), PANEL, GOLD, true)
	var action := "回收"
	var detail := "该物品将被消耗，获得生命药剂和法力药剂各一瓶。"
	if _confirm == SELL:
		action = "出售"
		var where := "第 %d 格装备" % (_selected.y + 1) if _selected.x == GEAR else "背包物品"
		detail = "移除%s，获得 %d 金。余额将为 %d 金。" % [where, _refund(), _data.gold + _refund()]
		var policy := "按物品标价的五折出售，金币向下取整。"
		if _data.loot_sale_percent != 50:
			policy = "购入部分按五折回收，宝箱材料按标价 %d%% 回收。" % _data.loot_sale_percent
		_label(policy, 640, 370, 15, MUTED, true, 442)
	elif _confirm == REFILL:
		action = "补充"
		var scroll: int = _data.Shop.DRUM_SCROLL
		var owned: bool = _data.bag.any(func(piece): return piece.item == scroll)
		var payment := "消耗 1 张背包中的卷轴" if owned else "支付 %d 金购买卷轴" % Items.price(scroll)
		detail = "%s，将韧鼓补满至 6 次。" % payment
	_label("%s「%s」？" % [action, Items.title(_item(_selected))], 640, 291, 24, GOLD, true, 430, true)
	_label(detail, 640, 342, 17, PAPER, true, 442)
	_button(NO, "取消", hot.x == CANCEL)
	_button(YES, "确认" + action, hot.x == ACCEPT, true)

func _slot(ref: Vector2i, r: Rect2, hot: Vector2i) -> void:
	var gear := ref.x == GEAR
	var id := _item(ref)
	var focused := hot == ref or ref == _selected
	var target := _drag != EMPTY and (gear or _drag.x == GEAR or id >= 0)
	var edge: Color = TINT[Items.tier(id)] if id >= 0 else LINE
	if target: edge = Color("478d7a")
	var p := r.get_center()
	_frame(r, Color("224440") if focused else WELL, JADE if focused else edge)
	if id < 0:
		_gem(p, 5, edge)
		_gem(p, 3, WELL)
	else:
		_icon(id, p, 54 if r.size.x < 80 else 60)
		var cd: float = _data.item_cd(ref.y) if gear else _data.bag[ref.y].cd
		if cd > 0 or Items.initial_charges(id) > 0 or _charges(ref) > 0:
			var badge := "%ds" % ceili(cd) if cd > 0 else "×%d" % _charges(ref)
			draw_rect(Rect2(r.end - Vector2(46, 21), Vector2(44, 19)), INK)
			_label(badge, r.end.x - 24, r.end.y - 12, 14, RED if cd > 0 else JADE, true)
	if gear:
		draw_rect(Rect2(r.position + Vector2(3, 3), Vector2(18, 18)), INK)
		var key: String = gear_keys[ref.y] if _offers.is_empty() or not recipient.is_empty() else str(ref.y + 1)
		_label(key, r.position.x + 12, r.position.y + 12, 14, GOLD if id >= 0 and Items.active(id) else MUTED, true)
	if _drag == ref: draw_rect(r.grow(-2), Color("06141ac0"))


func _charges(ref: Vector2i) -> int:
	return _data.charges(ref.y) if ref.x == GEAR else _data.bag[ref.y].charges


func _description(ref: Vector2i) -> String:
	var id := _item(ref)
	var desc: String = _data.item_description(id)
	if id == _data.Shop.DRUM:
		desc = desc.replace("共 6 次", "剩余 %d 次" % _charges(ref))
	return desc


func _button(r: Rect2, text: String, hot: bool, primary := false, enabled := true) -> void:
	var color := PAPER if enabled else Color("648084")
	var edge := JADE if hot else LINE
	var fill := Color("224843") if hot else WELL
	if primary:
		fill = JADE if hot else GOLD
		edge = PAPER if hot else GOLD
		color = INK
	_frame(r, fill, edge)
	var p := r.get_center()
	_label(text, p.x, p.y, 17 if r.size.y > 36 else 14, color, true, r.size.x - 9, primary)


func _frame(r: Rect2, fill: Color, edge: Color, ornate := false) -> void:
	var cut := 8 if ornate else 4
	var a := r.position
	var b := r.end
	var shape := PackedVector2Array([
		a + Vector2(cut, 0), Vector2(b.x - cut, a.y), Vector2(b.x, a.y + cut), b - Vector2(0, cut),
		b - Vector2(cut, 0), Vector2(a.x + cut, b.y), Vector2(a.x, b.y - cut), a + Vector2(0, cut),
	])
	draw_colored_polygon(shape, fill)
	shape.append(shape[0])
	draw_polyline(shape, edge, 2)
	if ornate:
		for sx in [-1, 1]:
			for sy in [-1, 1]:
				var p := Vector2(a.x if sx == 1 else b.x, a.y if sy == 1 else b.y)
				var d := Vector2(sx, sy)
				draw_polyline(PackedVector2Array([p + d * Vector2(6, 24), p + d * Vector2(6, 14),
					p + d * Vector2(14, 6), p + d * Vector2(24, 6)]), edge, 2)
				_gem(p + d * 6, 3, GOLD)


func _icon(id: int, center: Vector2, side: int) -> void:
	var r := Rect2(center - Vector2.ONE * side * 0.5, Vector2.ONE * side)
	draw_texture_rect(Items.icon(id), r, false)


func _rule(x: int, y: int, w: int) -> void:
	draw_rect(Rect2(x, y, w, 1), LINE)
	for side in [-1, 1]:
		_gem(Vector2(x + w * 0.5 + side * 17, y), 3, BRASS)
	_gem(Vector2(x + w * 0.5, y), 6, GOLD)
	_gem(Vector2(x + w * 0.5, y), 3, INK)


func _gem(p: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2.UP * radius, p + Vector2.RIGHT * radius,
		p + Vector2.DOWN * radius, p + Vector2.LEFT * radius]), color)


func _spark(p: Vector2, color: Color) -> void:
	draw_rect(Rect2(p - Vector2(1, 8), Vector2(2, 16)), color)
	draw_rect(Rect2(p - Vector2(6, 1), Vector2(12, 2)), color)
	_gem(p, 4, color)


func _note(help: String) -> void:
	_label(help if _notice.is_empty() else _notice, 640, 646, 17, MUTED if _notice.is_empty() else JADE, true, 1040)


func _signed(value: float) -> String:
	return ("+" if value > 0 else "") + String.num(value, 2).trim_suffix(".0")


func _label(text: String, x: float, y: float, px: int, color: Color, centered := false, width := 1280.0, bold := false) -> void:
	var font := _bold if bold else _font
	var length := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if length > width:
		px = maxi(12, floori(px * width / length))
		length = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if centered: x -= length * 0.5
	var at := Vector2(x, y + (font.get_ascent(px) - font.get_descent(px)) * 0.5)
	draw_string(font, at.round(), text, HORIZONTAL_ALIGNMENT_LEFT, width, px, color)


func _wrapped(text: String, px: int, width: float) -> PackedStringArray:
	# Keep the name and value of each stat together, even on a narrow card.
	var lines := PackedStringArray()
	var line := ""
	for part in text.split(" · "):
		var combined := part if line.is_empty() else line + " · " + part
		if _font.get_string_size(combined, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= width:
			line = combined
			continue
		if not line.is_empty(): lines.append(line)
		line = ""
		for ch in part:
			if _font.get_string_size(line + ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
				lines.append(line)
				line = ""
			line += ch
	if not line.is_empty(): lines.append(line)
	return lines


func _lines(text: String, x: float, y: float, px: int, color: Color, width: float, limit: int) -> void:
	var lines := _wrapped(text, px, width)
	if lines.size() > limit and px > 13:
		_lines(text, x, y, px - 1, color, width, limit)
		return
	var spacing := float(px + 6) if lines.size() <= limit else 17.0
	for i in lines.size():
		_label(lines[i], x, y + (i - (lines.size() - 1) * 0.5) * spacing, px, color, true, width)
