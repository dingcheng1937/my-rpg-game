extends RefCounted
## The inventory owns the canvas and input. A native LineEdit keeps IME, paste
## and text selection intact. All prices and actual consumption come from offer().
const Items = preload("res://scenes/hunt/items.gd")
const ANVIL = preload("res://Sprites/Items/Tool/Anvil.png")
const PAGE_SIZE := 15
const LINKS := 6
const ROWS := 4
const FILTER := Rect2(483, 140, 145, 38)
const SECRET := Rect2(374, 140, 99, 38)
const SEARCH := Rect2(114, 140, 250, 38)
const BACK := Rect2(1065, 156, 78, 32)
const WORN := Rect2(950, 407, 193, 33)
const BUY := Rect2(918, 547, 224, 43)
const YES := Rect2(653, 530, 210, 45)
const NO := Rect2(417, 530, 210, 45)
const EQUIP := Rect2(734, 530, 174, 45)
const PACK := Rect2(553, 530, 174, 45)
const CANCEL_EQUIP := Rect2(372, 530, 174, 45)
const EMPTY := Vector2i.ZERO
enum { NONE, INVENTORY, CLOSE, PRODUCTS, GROUP, ITEM, PAGE, PART, UP, UP_PAGE,
	ROW, ROW_PAGE, PREVIOUS, TOGGLE, BUY_ITEM, ACCEPT, CANCEL, CLEAR, SECRET_FILTER, TO_BAG }

var active := false
var search := LineEdit.new()
var listing := []
var selected := -1
var page := 0
var _ui
var _pressed := EMPTY
var _terms := {}
var _parents := {}
var _history := []
var _group := -1
var _only_products := false
var _only_secret := false
var _include_worn := false
var _link_page := 0
var _row_page := 0
var _order := {}
var _pending := {}
var _pending_slot := -1
var recommendations: Array[int] = []
var _notice := ""
var _search_rect := SEARCH


func setup(panel) -> void:
	_ui = panel
	search.position = SEARCH.position + Vector2(10, 1)
	search.placeholder_text = "搜索名称、别名或属性"
	search.max_length = 48
	search.clear_button_enabled = true
	search.add_theme_font_override("font", panel._font)
	search.add_theme_font_size_override("font_size", 16)
	search.add_theme_color_override("font_color", panel.PAPER)
	search.add_theme_color_override("font_placeholder_color", panel.MUTED)
	for key in ["normal", "focus"]:
		search.add_theme_stylebox_override(key, StyleBoxEmpty.new())
	search.hide()
	panel.add_child(search)
	search.text_changed.connect(_filter)
	search.text_submitted.connect(func(_query): search.release_focus())
	for id in Items.IDS:
		_terms[id] = _normalize(Items.title(id) + "|" + Items.aliases(id) + "|" + Items.desc(id))
		for child in Items.parts(id):
			if not _parents.has(child): _parents[child] = []
			if id not in _parents[child]: _parents[child].append(id)


func open(id := -1, reset_filters := false) -> void:
	active = true
	_search_rect = SEARCH if _ui._data.uses_secret_shop else Rect2(SEARCH.position, SECRET.end - SEARCH.position)
	search.size = _search_rect.size - Vector2(20, 2)
	search.show()
	search.text = ""
	_only_products = false
	_only_secret = _ui._data.at_secret_shop() and id < 0 and not reset_filters
	_include_worn = false
	_group = -1
	_filter("")
	if id in listing: _choose(id)
	_ui.queue_redraw()


func close() -> void:
	active = false
	search.release_focus()
	search.hide()
	_pressed = EMPTY
	_pending = {}
	_pending_slot = -1


func _normalize(text: String) -> String:
	return text.to_lower().replace(" ", "").strip_edges()


func _filter(query: String) -> void:
	var word := _normalize(query)
	listing.clear()
	for id in Items.IDS:
		if _only_secret and not _ui._data.secret_stock(id): continue
		if _only_products and Items.parts(id).is_empty(): continue
		if _group == 10 and not Items.active(id): continue
		if _group >= 0 and _group < 10 and Items.category(id) != _group: continue
		if word != "" and word not in _terms[id]: continue
		if _normalize(Items.title(id)) == word: listing.push_front(id)
		else: listing.append(id)
	if word.is_empty() and _group==-1:
		for i in range(recommendations.size()-1,-1,-1):
			var id := recommendations[i]
			if id in listing:
				listing.erase(id)
				listing.push_front(id)
	_history.clear()
	_choose(listing.front() if not listing.is_empty() else -1)
	_ui.queue_redraw()


func _choose(id: int) -> void:
	selected = id
	page = maxi(0, floori(listing.find(id) / float(PAGE_SIZE)))
	_link_page = 0
	_row_page = 0
	_notice = ""
	_quote()


func _quote() -> void:
	_order = _ui._data.offer(selected, _include_worn) if Items.price(selected) > 0 else {"rows":[], "slots":[], "price":0}
	_row_page = 0


func _jump(id: int) -> void:
	if selected == id: return
	_history.append([selected, page, _link_page, _row_page])
	if _history.size() > 32: _history.pop_front()
	var last_page := page
	_choose(id)
	# Preserve the catalogue and search context while inspecting a related item.
	if id not in listing: page = last_page


func _back() -> void:
	if _history.is_empty(): return
	var state: Array = _history.pop_back()
	_choose(state[0])
	page = state[1]
	_link_page = state[2]
	_row_page = mini(state[3], _pages(_order.rows.size(), ROWS) - 1)


func _pages(count: int, per_page: int) -> int:
	return maxi(1, ceili(count / float(per_page)))


func _upgrades() -> Array:
	return _parents.get(selected, [])


func _group_rect(i: int) -> Rect2:
	return Rect2(114 + i % 6 * 87, 188 + floori(i / 6.0) * 35, 79, 30)


func _entry_rect(i: int) -> Rect2:
	return Rect2(114 + i % 3 * 174, 265 + floori(i / 3.0) * 56, 166, 50)


func _link_rect(i: int, parent: bool) -> Rect2:
	return Rect2(778 + i * 47, 343 if parent else 286, 42, 42)


func _row_rect(i: int) -> Rect2:
	return Rect2(676 + i % 2 * 237, 448 + floori(i / 2.0) * 43, 230, 38)


func _pager(kind: int, delta: int) -> Rect2:
	match kind:
		UP_PAGE: return Rect2(1065 if delta < 0 else 1110, 348, 33, 31)
		ROW_PAGE: return Rect2(781 if delta < 0 else 862, 409, 31, 30)
	return Rect2(354 if delta < 0 else 542, 558, 86, 36)


func _hit() -> Vector2i:
	var p: Vector2 = _ui._cursor
	if not _pending.is_empty():
		if _pending_slot>=0:
			if CANCEL_EQUIP.has_point(p): return Vector2i(CANCEL,0)
			if PACK.has_point(p): return Vector2i(TO_BAG,0)
			if EQUIP.has_point(p): return Vector2i(ACCEPT,0)
			return EMPTY
		if NO.has_point(p): return Vector2i(CANCEL, 0)
		if YES.has_point(p): return Vector2i(ACCEPT, 0)
		return EMPTY
	if _ui.SWITCH.has_point(p): return Vector2i(INVENTORY, 0)
	if _ui.EXIT.has_point(p): return Vector2i(CLOSE, 0)
	if FILTER.has_point(p): return Vector2i(PRODUCTS, 0)
	if _ui._data.uses_secret_shop and SECRET.has_point(p): return Vector2i(SECRET_FILTER, 0)
	for i in 12:
		if _group_rect(i).has_point(p): return Vector2i(GROUP, i - 1)
	if selected < 0:
		if Rect2(287, 423, 168, 42).has_point(p): return Vector2i(CLEAR, 0)
		return EMPTY
	for i in mini(PAGE_SIZE, listing.size() - page * PAGE_SIZE):
		if _entry_rect(i).has_point(p): return Vector2i(ITEM, listing[page * PAGE_SIZE + i])
	if not _history.is_empty() and BACK.has_point(p): return Vector2i(PREVIOUS, 0)
	if WORN.has_point(p) and not Items.parts(selected).is_empty(): return Vector2i(TOGGLE, 0)
	if BUY.has_point(p) and Items.price(selected) > 0 and _order.restricted.is_empty() and _order.price <= _ui._data.gold:
		return Vector2i(BUY_ITEM, 0)
	for d in [-1, 1]:
		if _pager(PAGE, d).has_point(p): return Vector2i(PAGE, d)
		if _upgrades().size() > LINKS and _pager(UP_PAGE, d).has_point(p): return Vector2i(UP_PAGE, d)
		if _order.rows.size() > ROWS and _pager(ROW_PAGE, d).has_point(p): return Vector2i(ROW_PAGE, d)
	for i in Items.parts(selected).size():
		if _link_rect(i, false).has_point(p): return Vector2i(PART, Items.parts(selected)[i])
	for i in mini(LINKS, _upgrades().size() - _link_page * LINKS):
		if _link_rect(i, true).has_point(p): return Vector2i(UP, _upgrades()[_link_page * LINKS + i])
	for i in mini(ROWS, _order.rows.size() - _row_page * ROWS):
		if _row_rect(i).has_point(p): return Vector2i(ROW, _order.rows[_row_page * ROWS + i].item)
	return EMPTY


func handle_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if search.has_focus():
			if event.keycode == KEY_ESCAPE and not search.has_ime_text(): search.release_focus()
			return
		if not _pending.is_empty():
			if event.keycode in [KEY_B, KEY_ESCAPE, KEY_C]: _act(Vector2i(CANCEL, 0))
			return
		match event.keycode:
			KEY_B: _ui._finish()
			KEY_G:
				if not _ui.recipient.is_empty(): _ui._finish()
			KEY_C, KEY_ESCAPE: _ui._return_to_bag()
			KEY_PAGEUP: _act(Vector2i(PAGE, -1))
			KEY_PAGEDOWN: _act(Vector2i(PAGE, 1))
		return
	if not event is InputEventMouse: return
	_ui._cursor = _ui.get_global_transform_with_canvas().affine_inverse() * event.position
	if not event is InputEventMouseButton: return
	if event.pressed and search.visible:
		if _search_rect.has_point(_ui._cursor):
			_pressed = EMPTY
			return
		search.release_focus()
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed = _hit()
		else:
			var target := _hit()
			if target == _pressed and target != EMPTY: _act(target)
			_pressed = EMPTY
	elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_pressed = EMPTY
		if not _pending.is_empty(): _act(Vector2i(CANCEL, 0))
		else: _back()
	elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and _pending.is_empty():
		var delta := -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		var kind := PAGE if _ui._cursor.x < 650 else (UP_PAGE if _ui._cursor.y < 400 else ROW_PAGE)
		_act(Vector2i(kind, delta))


func _act(hit: Vector2i) -> void:
	_notice = ""
	match hit.x:
		INVENTORY: _ui._return_to_bag()
		CLOSE: _ui._finish()
		CLEAR: open(-1, true)
		GROUP:
			_group = hit.y
			_filter(search.text)
		PRODUCTS:
			_only_products = not _only_products
			_filter(search.text)
		SECRET_FILTER:
			_only_secret = not _only_secret
			_filter(search.text)
		ITEM:
			_history.clear()
			_choose(hit.y)
		PAGE:
			var target := clampi(page + hit.y, 0, _pages(listing.size(), PAGE_SIZE) - 1)
			if target != page: _act(Vector2i(ITEM, listing[target * PAGE_SIZE]))
		UP_PAGE:
			_link_page = posmod(_link_page + hit.y, _pages(_upgrades().size(), LINKS))
		ROW_PAGE:
			if selected >= 0: _row_page = posmod(_row_page + hit.y, _pages(_order.rows.size(), ROWS))
		PART, UP, ROW: _jump(hit.y)
		PREVIOUS: _back()
		TOGGLE:
			_include_worn = not _include_worn
			_quote()
		BUY_ITEM:
			search.hide()
			_pending = _order.duplicate(true)
			_pending_slot = _free_slot()
		CANCEL:
			_pending = {}
			_pending_slot = -1
			search.show()
		ACCEPT, TO_BAG:
			var wear := hit.x==ACCEPT and _pending_slot>=0
			if _pending != _ui._data.offer(selected, _include_worn) or (wear and _free_slot()!=_pending_slot):
				_notice = "报价已变化，请重新核对。"
			else:
				# A recipe consuming worn components already replaces the first
				# component in forge(). Only a new bag item gets a free-slot choice.
				if _ui._data.forge(selected, _include_worn, true) and wear:
					_ui._data.equip(_ui._data.bag.size()-1,_pending_slot)
				_notice = _ui._data.message
			search.show()
			_pending = {}
			_pending_slot = -1
			_quote()


func _free_slot() -> int:
	if _ui.recipient.is_empty() or not _order.slots.is_empty(): return -1
	return _ui._data.free_slot(selected)


func _header() -> void:
	_ui.draw_texture_rect(ANVIL, Rect2(116, 58, 52, 52), false)
	var nearby: bool = _ui._data.at_secret_shop()
	var title := "购买与合成"
	var subtitle := "已有材料按全价抵扣"
	if _ui._data.uses_secret_shop:
		title = "神秘商店" if nearby else "基础商店"
		subtitle = "所有商品均可购买" if nearby else "材料齐全可随处合成"
	_ui._label(title, 186, 84, 28, _ui.GOLD if nearby else _ui.PAPER, false, 155, true)
	_ui._label(subtitle, 337, 85, 16, _ui.JADE if nearby else _ui.MUTED)
	_ui._wallet()


func draw() -> void:
	var hit := _hit()
	_header()
	_ui._button(_ui.SWITCH, "返回背包   C", hit.x == INVENTORY)
	_ui._button(_ui.EXIT, "返回   B", hit.x == CLOSE)
	_catalogue(hit)
	_ui._frame(Rect2(654, 139, 512, 462), _ui.PANEL, _ui.LINE, true)
	if selected < 0:
		_ui._label("没有符合条件的装备", 371, 379, 19, _ui.PAPER, true)
		_ui._button(Rect2(287, 423, 168, 42), "清除筛选", hit.x == CLEAR)
		_ui._label("可按名称、简称或属性搜索", 910, 369, 18, _ui.MUTED, true)
	else:
		_recipe(hit)
	var tip: String = _ui._data.shop_hint + "    ·    点击材料查看配方，右键返回上一级    ·    滚轮翻页"
	if not _ui.recipient.is_empty():
		tip = "点头像或按 F1～F6 切换买家    ·    共享材料优先，穿戴件需勾选    ·    右键返回配方    ·    G 关闭"
	if _ui._data.at_secret_shop(): tip = "取消勾选「神秘」可查看全部商品    ·    点击材料查看配方，右键返回上一级    ·    滚轮翻页"
	if hit.x == SECRET_FILTER:
		tip = "只显示神秘商店专售的物品，以及需要这些材料的装备。已有神秘材料时，可随处补购普通缺件。"
	if hit.x in [PART, UP, ROW, ITEM]:
		tip = "%s   ·   %s    %s" % [Items.title(hit.y), _price(hit.y), _ui._data.item_description(hit.y)]
	if search.has_focus(): tip = "输入中文或别名搜索    ·    回车结束输入    ·    清空搜索框可查看所有匹配分类"
	_ui._label(_notice if _notice != "" else tip, 640, 646, 16, _ui.JADE if _notice != "" else _ui.MUTED, true, 1040)
	if not _pending.is_empty(): _confirmation(hit)


func _price(id: int) -> String:
	if id in Items.REFERENCE: return "仅供查阅"
	if Items.price(id) <= 0: return "首领限定"
	return ("神秘  " if _ui._data.secret_stock(id) else "") + "%d 金" % Items.price(id)


func _catalogue(hit: Vector2i) -> void:
	_ui._frame(_search_rect, _ui.WELL, _ui.JADE if search.has_focus() else _ui.LINE)
	if _ui._data.uses_secret_shop: _toggle(SECRET, "神秘", _only_secret, hit.x == SECRET_FILTER)
	_toggle(FILTER, "只看合成装备", _only_products, hit.x == PRODUCTS)
	for i in 12:
		var label: String = "全部" if i == 0 else ("主动" if i == 11 else Items.CATEGORIES[i - 1])
		_ui._button(_group_rect(i), label, hit == Vector2i(GROUP, i - 1), _group == i - 1)
	for i in mini(PAGE_SIZE, listing.size() - page * PAGE_SIZE):
		var id: int = listing[page * PAGE_SIZE + i]
		var r := _entry_rect(i)
		var focus := hit == Vector2i(ITEM, id) or id == selected
		var border: Color = _ui.JADE if focus else _ui.LINE
		_ui._frame(r, Color("1d4040") if focus else _ui.WELL, border)
		var x := r.position.x
		var y := r.get_center().y
		_ui._icon(id, Vector2(x + 26, y), 40)
		var label := Items.title(id)
		var price := _price(id)
		var secret: bool = _ui._data.secret_stock(id)
		if Items.scroll(id) and label.ends_with("卷轴"):
			label = label.trim_suffix("卷轴")
			price = ("秘卷  %d 金" % Items.price(id)) if secret else "卷轴  " + price
		var inset := 48 if _ui._font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > 106 else 53
		_ui._label(label, x + inset, y - 10, 15, _ui.PAPER, false, 162 - inset)
		_ui._label(price, x + 53, y + 10, 14, Color("d6b6fa") if secret else _ui.GOLD, false, 107)
	_ui._label("共 %d 件" % listing.size(), 116, 577, 16, _ui.MUTED)
	_ui._label("%d / %d" % [page + 1, _pages(listing.size(), PAGE_SIZE)], 491, 576, 16, _ui.PAPER, true)
	for d in [-1, 1]:
		var enabled: bool = page + d >= 0 and page + d < _pages(listing.size(), PAGE_SIZE)
		_ui._button(_pager(PAGE, d), "上页" if d < 0 else "下页", enabled and hit == Vector2i(PAGE, d), false, enabled)


func _toggle(rect: Rect2, label: String, checked: bool, hot: bool) -> void:
	_ui._frame(rect, Color("20413f") if checked or hot else _ui.WELL, _ui.JADE if hot or checked else _ui.LINE)
	var origin := rect.position + Vector2(12, roundf(rect.size.y * 0.5) - 7)
	_ui.draw_rect(Rect2(origin, Vector2(14, 14)), _ui.JADE if checked else _ui.MUTED, checked)
	_ui._label(label, origin.x + 24, origin.y + 7, 15, _ui.JADE if checked else _ui.PAPER)


func _owned() -> String:
	var count: int = _ui._data.gear.count(selected)
	for piece in _ui._data.bag:
		if piece.item == selected: count += 1
	return "持有 %d" % count


func _worn_toggle(hit: Vector2i) -> void:
	_toggle(WORN, "计入已穿戴的材料", _include_worn, hit.x == TOGGLE)


func _recipe(hit: Vector2i) -> void:
	var parts := Items.parts(selected)
	var tint: Color = _ui.TINT[Items.tier(selected)]
	_ui._frame(Rect2(677, 157, 68, 68), _ui.WELL, tint)
	_ui._icon(selected, Vector2(711, 191), 58)
	_ui._label(Items.title(selected), 761, 174, 21, _ui.PAPER, false, 294, true)
	if not _history.is_empty(): _ui._button(BACK, "上一级", hit.x == PREVIOUS)
	var detail := "%s    ·    %s" % [_price(selected), _owned()]
	if Items.active(selected):
		detail += "    ·    主动"
		if Items.cost(selected) > 0: detail += "   %d 蓝" % Items.cost(selected)
		if Items.cooldown(selected) > 0: detail += "   冷却 %d 秒" % Items.cooldown(selected)
	_ui._label(detail, 761, 207, 16, _ui.GOLD, false, 370)
	_ui._lines(_ui._data.item_description(selected), 909, 249, 15, _ui.PAPER, 465, 2)
	_ui._rule(678, 275, 464)
	_links(Items.parts(selected), false, hit)
	_links(_upgrades(), true, hit)
	_ui._rule(678, 397, 464)
	_ui._label("实际用料", 680, 424, 16, _ui.PAPER, false, 96, true)
	if Items.price(selected) == 0:
		var info := "仅保留原始配方记录" if selected in Items.REFERENCE else "击败首领后有机会从宝箱获得"
		_ui._label(info, 910, 486, 17, _ui.MUTED, true)
		_ui._button(BUY, _price(selected), false, false, false)
		return
	if parts.is_empty():
		var info := "仅在野外神秘商店出售" if not _order.restricted.is_empty() else "购买后放入背包"
		if _free_slot()>=0: info = "可直接装备给%s，或放入共享背包" % _ui.recipient
		_ui._label(info, 910, 486, 17, _ui.MUTED, true)
	else:
		_worn_toggle(hit)
		if _order.rows.size() > ROWS:
			_nav(ROW_PAGE, hit)
			_ui._label("%d/%d" % [_row_page + 1, _pages(_order.rows.size(), ROWS)], 837, 424, 14, _ui.MUTED, true)
		for i in mini(ROWS, _order.rows.size() - _row_page * ROWS):
			var row: Dictionary = _order.rows[_row_page * ROWS + i]
			_material(_row_rect(i), row, hit == Vector2i(ROW, row.item))
	var afford: bool = _order.price <= _ui._data.gold
	var label := "购买" if parts.is_empty() else ("补齐并合成" if _order.price else "合成")
	var total := "%s    %d 金" % [label, _order.price] if _order.price else "材料齐全  ·  合成"
	var summary := "放入背包"
	if _free_slot()>=0: summary = "%s  ·  空位 %s 或背包" % [_ui.recipient,_ui.gear_keys[_free_slot()]]
	if not _order.slots.is_empty(): summary = "替换第 %d 格" % (_order.slots.front() + 1)
	if not afford: summary = "还差 %d 金" % (_order.price - _ui._data.gold)
	if not _order.restricted.is_empty():
		afford = false
		summary = "需到店购入「%s」" % Items.title(_order.restricted.front())
		total = "神秘商店  ·  %d 金" % _order.price
	_ui._label(summary, 681, 569, 17, _ui.JADE if afford else _ui.RED, false, 225)
	_ui._button(BUY, total, hit.x == BUY_ITEM, afford, afford)


func _links(ids: Array, parent: bool, hit: Vector2i) -> void:
	var y := 364 if parent else 307
	var label := "可合成为" if parent else "合成需要"
	_ui._label(label, 680, y, 16, _ui.MUTED)
	if ids.is_empty():
		_ui._label("无后续配方" if parent else "无需合成", 783, y, 15, _ui.MUTED)
		return
	var first := _link_page * LINKS if parent else 0
	for i in mini(ids.size() - first, LINKS):
		var rect := _link_rect(i, parent)
		var id: int = ids[first + i]
		var hot := hit == Vector2i(UP if parent else PART, id)
		_ui._frame(rect, _ui.WELL, _ui.JADE if hot else _ui.TINT[Items.tier(id)])
		_ui._icon(id, rect.get_center(), 36)
	if parent and ids.size() > LINKS:
		_nav(UP_PAGE, hit)
		_ui._label("%d/%d" % [_link_page + 1, _pages(ids.size(), LINKS)], 1104, 333, 13, _ui.MUTED, true)


func _nav(kind: int, hit: Vector2i) -> void:
	for delta in [-1, 1]:
		_ui._button(_pager(kind, delta), "<" if delta < 0 else ">", hit == Vector2i(kind, delta))


func _worn_source(row: Dictionary) -> String:
	return "第 %d 格" % (row.slot + 1)


func _material(rect: Rect2, row: Dictionary, hot: bool) -> void:
	_ui._frame(rect, _ui.WELL, _ui.JADE if hot else _ui.LINE)
	var x := rect.position.x
	var y := rect.get_center().y
	_ui._icon(row.item, Vector2(x + 20, y), 30)
	var width := rect.size.x - 124
	var title := Items.title(row.item)
	if _ui._font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > width:
		var cut := title.length() - 2 if title.ends_with("卷轴") else title.length() - 4
		_ui._label(title.left(cut), x + 42, y - 8, 12, _ui.PAPER, false, width)
		_ui._label(title.substr(cut), x + 42, y + 8, 12, _ui.MUTED, false, width)
	else:
		_ui._label(title, x + 42, y, 15, _ui.PAPER, false, width)
	var source := "背包"
	var color: Color = _ui.JADE
	if row.source == "gear":
		source = _worn_source(row)
		color = _ui.RED
	elif row.source == "missing":
		source = "补 %d 金" % Items.price(row.item)
		color = _ui.GOLD
		if row.item in _order.restricted:
			source = "神秘商店"
			color = Color("d6b6fa")
	_ui._label(source, rect.end.x - 43, y, 14, color, true, 78)


func _confirmation(hit: Vector2i) -> void:
	_ui.draw_rect(Rect2(0, 0, 1280, 720), Color("02090ddc"))
	var rows: Array = [] if Items.parts(selected).is_empty() else _pending.rows
	var height := maxi(1, ceili(rows.size() / 2.0))
	var start := 259 - 20 * height
	_ui._frame(Rect2(342, start, 596, 610 - start), _ui.PANEL, _ui.GOLD, true)
	var action := "购买" if Items.parts(selected).is_empty() else "合成"
	_ui._label("确认%s「%s」" % [action, Items.title(selected)], 640, start + 44, 23, _ui.PAPER, true, 518, true)
	_ui._label("支付 %d 金    ·    余额 %d 金" % [_pending.price, _ui._data.gold - _pending.price],
		640, start + 86, 18, _ui.GOLD, true)
	var destination := "物品将放入背包"
	if not _pending.slots.is_empty():
		destination = "消耗标红的穿戴材料，成品装备到第 %d 格" % (_pending.slots.front() + 1)
		if not _ui.recipient.is_empty(): destination = _ui.recipient+"  ·  "+destination
	elif _pending_slot>=0:
		destination = "%s  ·  穿到第 %d 格  [ %s ]  或放入共享背包" % [_ui.recipient,_pending_slot+1,_ui.gear_keys[_pending_slot]]
	elif not rows.is_empty(): destination = "消耗下列材料，成品放入背包"
	if not _ui.recipient.is_empty() and _pending.slots.is_empty() and _pending_slot<0:
		destination = _ui.recipient+"  ·  成品收入共享背包"
	_ui._label(destination, 640, start + 124, 17, _ui.RED if not _pending.slots.is_empty() else _ui.JADE, true)
	if rows.is_empty():
		_ui._icon(selected, Vector2(640, 446), 82)
	else:
		var row_height := minf(44, (509.0 - start - 149) / height)
		for i in rows.size():
			var y := start + 149 + row_height * floori(i / 2.0)
			_material(Rect2(375 + i % 2 * 270, y, 260, row_height - 5), rows[i], false)
	if _pending_slot>=0:
		_ui._button(CANCEL_EQUIP,"取消",hit.x==CANCEL)
		_ui._button(PACK,"放入背包",hit.x==TO_BAG)
		_ui._button(EQUIP,action+"并穿戴",hit.x==ACCEPT,true)
	else:
		_ui._button(NO, "取消", hit.x == CANCEL)
		_ui._button(YES, "确认" + action, hit.x == ACCEPT, true)
