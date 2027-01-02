extends "res://scenes/hunt/gear_panel.gd"
## Keep the active hero, inventory viewer and chest recipient independent.
const TeamShop = preload("res://scenes/rpg/survival/forge_panel.gd")
const VIEWER := 30
const FILTER := 31
const TABS := ["全部","主动","被动","配方"]

var owner_index := -1
var _filter := 0
var _indices: Array[int] = []
var _recent := -1
var _before_shop := -1


func _init() -> void:
	super(TeamShop.new())


# Six columns in all three views. Split only the gaps at their midpoints.
# A pointer outside the grid must never snap across a button or portrait.
static func grid_slot(point: Vector2, first: Rect2, pitch: Vector2, rows := 1) -> int:
	if not Rect2(first.position,first.size+pitch*Vector2(5,rows-1)).has_point(point): return -1
	var relative := point-first.get_center()
	var column := floori(relative.x/pitch.x+0.5)
	var row := 0 if rows==1 else floori(relative.y/pitch.y+0.5)
	return row*6+column


static func drag_rect(point: Vector2, side: float) -> Rect2:
	return Rect2(point-Vector2.ONE*side*0.5,Vector2.ONE*side)


func cancel_pointer() -> void:
	_pressed = EMPTY
	_drag = EMPTY
	forge._pressed = EMPTY
	queue_redraw()


func view_member(index: int) -> void:
	var b = get_parent().battle
	owner_index = index
	_data = b.party[index].build
	recipient = b.Loot.short_name(b.party[index])
	if b.roster.count(b.roster[index])>1: recipient = b.Loot.label(b.party[index])


func _wearer() -> String:
	var b = get_parent().battle
	return b.Loot.label(b.party[owner_index])


func _read_only() -> bool:
	return get_parent().battle.party[owner_index].hp<=0


func _switch_member(index: int) -> void:
	var b = get_parent().battle
	if index<0 or index>=b.party.size(): return
	var keep := _selected.x==BAG and _drag==EMPTY and not _confirm and _item(_selected)>=0
	var selected := _selected if keep else EMPTY
	_reset()
	if not _offers.is_empty() and b.party[index].hp<=0:
		_notice = b.Loot.label(b.party[index])+" 已倒地，请选择存活的队员"
		queue_redraw()
		return
	_notice = ""
	view_member(index)
	if not _read_only(): _selected = selected
	queue_redraw()


func open_inventory(loadout) -> void:
	super(loadout)
	_reindex(true)


func _browse() -> void:
	if _read_only(): return
	_before_shop = _data.stash.serial
	super()


func _return_to_bag() -> void:
	var uid: int = get_parent().battle.loot.recent_uid
	_reindex(uid>_before_shop)
	super()


func handle_input(event: InputEvent) -> void:
	if not visible: return
	if forge.active:
		super(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode>=KEY_F1 and event.keycode<=KEY_F6:
			_switch_member(event.keycode-KEY_F1)
			return
		if not _offers.is_empty() and event.keycode==KEY_ESCAPE and _pressed==EMPTY and _drag==EMPTY:
			_finish()
			return
	super(event)
	# Inspect a fallen member's equipment without starting a drag or selection.
	if visible and _offers.is_empty() and _read_only() and _pressed.x in [GEAR,BAG]:
		_pressed = EMPTY
	if event is InputEventMouseMotion and _selected.x==BAG and _hit().x==GEAR:
		_notice = ""


func _member_rect(i: int) -> Rect2:
	if not _offers.is_empty(): return Rect2(228+i*158,420,150,62)
	return Rect2(103,181+i*71,132,64)


func _card(i: int) -> Rect2:
	return Rect2(115+i*357,139,336,266)


func _stow(i: int) -> Rect2:
	return Rect2(_card(i).position.x+188,347,129,41)


func _gear_rect(i: int) -> Rect2:
	if not _offers.is_empty(): return super(i)
	return Rect2(246+i*75,195,67,76)


func _bag_rect(i: int) -> Rect2:
	return Rect2(246+i%6*75,339+floori(i/6.0)*88,67,80)


func _tab_rect(i: int) -> Rect2:
	return Rect2(363+i*46,294,43,32)


func _page_button(delta: int) -> Rect2:
	return Rect2(553 if delta<0 else 653,294,37,32)


func _pages() -> int:
	return maxi(1,ceili(_indices.size()/float(PER_PAGE)))


# Filtering only changes this view. Every action uses an absolute bag index.
func _reindex(locate := false) -> void:
	if locate: _filter = 0
	var recent: int = get_parent().battle.loot.recent_uid
	_indices.clear()
	_recent = -1
	for i in _data.bag.size():
		var piece: Dictionary = _data.bag[i]
		if piece.uid==recent: _recent = i
		if _filter!=0:
			var kind := 1 if Items.active(piece.item) else (3 if _material_only(piece.item) else 2)
			if kind!=_filter: continue
		_indices.append(i)
	if locate and _recent>=0: _page = floori(_recent/float(PER_PAGE))
	_page = mini(_page,_pages()-1)


func _cell(offset: int) -> Vector2i:
	var pos := _page*PER_PAGE+offset
	var index: int = _indices[pos] if pos<_indices.size() else _data.bag.size()+offset
	return Vector2i(BAG,index)


func _hit() -> Vector2i:
	if forge.active: return EMPTY
	if _confirm: return super()
	if _drag!=EMPTY:
		var first := _gear_rect(0)
		var slot := grid_slot(_cursor,first,_gear_rect(1).position-first.position)
		if slot>=0: return Vector2i(GEAR,slot)
		if _offers.is_empty():
			first = _bag_rect(0)
			var cell := grid_slot(_cursor,first,_bag_rect(7).position-first.position,3)
			if cell>=0: return _cell(cell)
		return EMPTY
	for i in get_parent().battle.party.size():
		if _member_rect(i).has_point(_cursor): return Vector2i(VIEWER,i)
	if not _offers.is_empty(): return super()
	if _cursor.x<246: return EMPTY
	for i in TABS.size():
		if _tab_rect(i).has_point(_cursor): return Vector2i(FILTER,i)
	var hit := super()
	if hit.x==BROWSE and _read_only(): return EMPTY
	if hit.x==BAG and hit.y>=0: return _cell(hit.y%PER_PAGE)
	return hit


func _click(hit: Vector2i) -> void:
	if hit.x==VIEWER:
		_switch_member(hit.y)
		return
	if not _offers.is_empty():
		super(hit)
		return
	match hit.x:
		FILTER:
			_reset()
			_filter = hit.y
			_page = 0
			_reindex()
		_:
			if _read_only() and hit.x not in [CLOSE,PAGE]: return
			super(hit)
			if hit.x==ACCEPT:
				get_parent().battle.actors[owner_index].refresh_equipment()
				_reindex()


func _drop(source: Vector2i, target: Vector2i) -> void:
	if target.x not in [GEAR,BAG]:
		_notice = "未放入物品格，物品留在原处"
		return
	if not _offers.is_empty():
		super(source,target)
		return
	if _read_only() or source==target: return
	if source.x==BAG and target.x==BAG and _item(target)<0:
		_notice = "共享背包自动紧排，拖到另一件物品上可交换位置"
		return
	var gear := source if source.x==GEAR else target
	var bag := source if source.x==BAG else target
	var previous := -1
	if gear.x==GEAR and bag.x==BAG:
		if _item(bag)>=0 and _material_only(_item(bag)):
			_notice = "配方卷轴只能存入共享背包，点「看配方」查看合成"
			return
		previous = _data._worn[gear.y].get("uid",-1)
	super(source,target)
	if _notice.is_empty(): return
	if gear.x==GEAR: get_parent().battle.actors[owner_index].refresh_equipment()
	if previous>=0:
		get_parent().battle.loot.recent_uid = previous
		if _data.gear[gear.y]>=0: _notice += "    ·    旧物已回原背包格"
	_reindex(previous>=0)


func _draw_drag(hot: Vector2i) -> void:
	var legal := hot!=EMPTY and hot!=_drag
	if hot.x==GEAR and _drag.x!=GEAR and _material_only(_item(_drag)): legal = false
	if hot.x==BAG and _drag.x==GEAR and _item(hot)>=0 and _material_only(_item(hot)): legal = false
	if hot.x==BAG and _drag.x==BAG and _item(hot)<0: legal = false
	var tint := JADE if legal else (MUTED if hot==EMPTY or hot==_drag else RED)
	var r := drag_rect(_cursor,44)
	_frame(r,Color(INK,0.9),tint)
	draw_texture_rect(Items.icon(_item(_drag)),r.grow(-3),false,Color(1,1,1,0.92))
	if hot.x==GEAR:
		draw_rect(_gear_rect(hot.y).grow(1),tint,false,3)
	elif hot.x==BAG:
		for i in PER_PAGE:
			if _cell(i)==hot:
				draw_rect(_bag_rect(i).grow(1),tint,false,3)
				break


func _take(index: int, slot := -2) -> void:
	var game = get_parent()
	var result: Dictionary = game.battle.loot.claim(game.battle,index,slot,owner_index)
	if result.is_empty():
		_notice = "未领取，请检查距离与装备格，或按 Esc 暂缓"
		return
	_finish()


func _destination(item: int) -> String:
	var slot: int = _data.free_slot(item)
	if slot<0: return "自动存入共享背包"
	return "%s  →  %s 格" % [_wearer(),gear_keys[slot]]


func _reward_drop_hint(hot: Vector2i) -> String:
	if _material_only(_item(_drag)): return "配方卷轴只能收入背包"
	if hot.x!=GEAR: return "拖到装备格，松手领取"
	var action := "替换" if _item(hot)>=0 else "穿到"
	return "松手%s %s 的 %s 格" % [action,_wearer(),gear_keys[hot.y]]


func _chest_hint() -> String:
	return "点头像或按 F1～F6 选择收件人"


func _price_text(item: int) -> String:
	var price := Items.price(item)
	if price<=0: return "首领限定    ·    不可出售"
	return "标价 %d 金    ·    可售 %d 金" % [price,_data.resale_value(item,price)]


func _member_tile(i: int, r: Rect2, focus: bool) -> void:
	var b = get_parent().battle
	var h: Dictionary = b.party[i]
	var at := r.position
	var current := i==owner_index
	var color := GOLD if current else (JADE if focus else LINE)
	_frame(r,Color("204540") if current or focus else WELL,color)
	var tint := Color.WHITE if h.hp>0 else Color("819598")
	draw_texture_rect(h.build.portrait_override(),Rect2(at+Vector2(6,9),Vector2(44,44)),false,tint)
	var free: int = h.build.gear.count(-1)
	var state := "%d / 6" % (6-free) if free>0 else "已满 6/6"
	if h.hp<=0: state = "倒地 只读"
	_label(b.Loot.label(h),at.x+56,at.y+19,16,GOLD if current else PAPER,false,r.size.x-60,true)
	_label(state,at.x+56,at.y+43,14,MUTED if h.hp>0 else RED,false,r.size.x-60)


func _rewards(hot: Vector2i) -> void:
	for i in _offers.size():
		var item: int = _offers[i]
		var r := _card(i)
		var x := r.position.x
		var center := r.get_center().x
		var tint: Color = TINT[Items.tier(item)]
		var focus := _drag.y==i if _drag!=EMPTY else hot.y==i and hot.x in [OFFER,STOW]
		_frame(r,Color("133537") if focus else PANEL,JADE if focus else tint,true)
		_frame(Rect2(x+20,157,74,74),INK,tint)
		_icon(item,Vector2(x+57,194),62)
		_label(GRADES[Items.tier(item)],x+111,176,16,tint)
		_frame(Rect2(x+277,158,37,32),INK,LINE)
		_label(str(i+1),x+295,174,17,PAPER,true,30,true)
		_label(Items.title(item),x+110,211,22,PAPER,false,209,true)
		_label(_price_text(item),center,252,17,GOLD,true,296,true)
		_lines(_data.item_description(item),center,301,16,MUTED,296,3)
		if _drag!=EMPTY and focus:
			var valid := hot.x==GEAR and not _material_only(item)
			_button(Rect2(x+19,347,298,41),_reward_drop_hint(hot),valid,true,valid)
		elif _data.free_slot(item)<0:
			_button(Rect2(x+19,347,298,41),_destination(item),focus,true)
		else:
			_button(Rect2(x+19,347,159,41),_destination(item),focus and hot.x!=STOW,true)
			_button(_stow(i),"收入背包",hot==Vector2i(STOW,i))
	_label("收件人",124,451,20,GOLD,false,94,true)
	for i in get_parent().battle.party.size():
		_member_tile(i,_member_rect(i),hot==Vector2i(VIEWER,i))
	_label(_wearer(),285,535,18,GOLD,true,142,true)
	_label("随身装备",285,561,15,MUTED,true)
	for i in 6: _slot(Vector2i(GEAR,i),_gear_rect(i),hot)
	_label("共享背包",962,535,16,MUTED,true)
	_label("%d 件" % _data.bag.size(),962,561,17,PAPER,true)
	var help := "点击或按 1、2、3 领取    ·    拖到指定格替换    ·    Esc 暂缓，保留原三件"
	if _drag!=EMPTY:
		help = _replacement(_item(_drag),hot.y) if hot.x==GEAR else "此处松手不领取    ·    右键或 Esc 取消拖动"
	elif hot.x==GEAR and _item(hot)>=0:
		help = Items.title(_item(hot))+"    ·    "+_description(hot)
	elif hot.x==STOW or (hot.x==OFFER and _data.free_slot(_item(hot))<0):
		help = "存入共享背包，暂不生效    ·    B 可定位新物品    ·    Esc 暂缓"
	_note(help)


func _button(r: Rect2, text: String, hot: bool, primary := false, enabled := true) -> void:
	if r==SWITCH and _read_only():
		super(r,"倒地  ·  只读",false,false,false)
	elif r==SWITCH:
		super(r,"全部合成   C",hot,primary,enabled)
	else:
		super(r,text,hot,primary,enabled)


func _inventory(hot: Vector2i) -> void:
	var b = get_parent().battle
	var locked := _read_only()
	_label("小队",110,157,18,PAPER,false,93,true)
	var keys := "F1" if b.party.size()==1 else "F1–F%d" % b.party.size()
	_label(keys,207,157,13,MUTED,true,45)
	for i in b.party.size():
		_member_tile(i,_member_rect(i),hot==Vector2i(VIEWER,i))
	_label(_wearer()+"  ·  随身装备",246,157,20,GOLD,false,306,true)
	_label("倒地只读" if locked else "穿戴后生效",631,157,15,RED if locked else MUTED,true,116)
	for i in 6: _slot(Vector2i(GEAR,i),_gear_rect(i),hot)
	_label("共享背包  %d" % _data.bag.size(),246,310,17,PAPER,false,112,true)
	for i in TABS.size():
		_button(_tab_rect(i),TABS[i],hot==Vector2i(FILTER,i),i==_filter)
	for d in [-1,1]:
		var enabled: bool = _page+d>=0 and _page+d<_pages()
		_button(_page_button(d),"‹" if d<0 else "›",enabled and hot==Vector2i(PAGE,d),false,enabled)
	_label("%d / %d" % [_page+1,_pages()],622,310,15,MUTED,true,57)
	for i in PER_PAGE:
		var cell := _cell(i)
		var rect := _bag_rect(i)
		_slot(cell,rect,hot)
		if cell.y==_recent:
			draw_rect(rect.grow(2),GOLD,false,2)
			draw_rect(Rect2(rect.position,Vector2(22,21)),GOLD)
			_label("新",rect.position.x+11,rect.position.y+10,14,INK,true,20,true)
	if _indices.is_empty() and _drag.x!=GEAR:
		_frame(Rect2(292,441,350,51),PANEL,LINE)
		_label("背包为空，领取战利品后可在这里整理" if _filter==0 else "没有这类物品",467,466,16,MUTED,true,320)
	_details(hot)
	var help := "点头像切换队员    ·    拖动换位或卸下    ·    点背包物品再点装备格穿戴    ·    滚轮翻页"
	if locked: help = "倒地队员只能查看    ·    点击存活队员的头像可继续整理或合成"
	elif _drag!=EMPTY:
		help = _drop_hint(hot)
	elif _selected.x==BAG and hot.x==GEAR:
		help = _change_text(_item(_selected),hot.y,_selected.y)
	elif _selected.x==BAG:
		help = "仅用于合成，不能穿戴" if _material_only(_item(_selected)) else "点装备格穿戴，换下的物品回到原背包格    ·    右键取消选择"
	_note(help)


func _drop_hint(hot: Vector2i) -> String:
	if hot==EMPTY or hot==_drag: return "松手保留原位    ·    拖到其他物品格移动    ·    右键或 Esc 取消"
	var item := _item(hot)
	if _drag.x==BAG:
		if hot.x==GEAR: return _change_text(_item(_drag),hot.y,_drag.y)
		if item<0: return "共享背包自动紧排，拖到另一件物品上可交换位置"
		return "松手与背包中的%s交换位置" % Items.title(item)
	if hot.x==GEAR:
		var move := "移到 %s 格" % gear_keys[hot.y]
		if item>=0: move += "，与%s交换" % Items.title(item)
		return "%s    ·    %s%s" % [_wearer(),Items.title(_item(_drag)),move]
	if item<0: return "松手卸下%s，存入共享背包" % Items.title(_item(_drag))
	var change := _change_text(item,_drag.y,hot.y)
	return change if _material_only(item) else "换上%s    ·    " % Items.title(item)+change


func _description(ref: Vector2i) -> String:
	var piece: Dictionary = _data._worn[ref.y] if ref.x==GEAR else _data.bag[ref.y]
	var text := super(ref)
	var cd: float = _data.item_cd(ref.y) if ref.x==GEAR else piece.cd
	if piece.has("toggle"): text = ("已开启  " if piece.toggle else "已关闭  ")+text
	if piece.charges>0 and piece.item!=_data.Shop.DRUM: text = "剩余 %d 次  " % piece.charges+text
	if cd>0: text = "冷却 %.1f 秒  " % cd+text
	return text


func _comparison(ref: Vector2i, hot: Vector2i) -> Dictionary:
	var view := {"heading":_wearer()+"  ·  当前属性","stats":_data.stats}
	var id := _item(ref)
	if id<0 or _read_only(): return view
	var slot := ref.y
	var bag := ref.y
	if ref.x==GEAR:
		if _drag!=EMPTY and hot.x==GEAR and hot!=ref:
			view.heading = "%s  ·  %s 格 → %s 格" % [_wearer(),gear_keys[ref.y],gear_keys[hot.y]]
		if _drag!=EMPTY and hot.x!=BAG: return view
		id = _item(hot) if _drag!=EMPTY else -1
		bag = hot.y
	else:
		if _drag!=EMPTY and hot.x!=GEAR: return view
		slot = hot.y if hot.x==GEAR else _data.free_slot(id)
	if id>=0 and _material_only(id):
		view.heading = "配方卷轴只能存入共享背包"
	elif slot<0:
		view.heading = _wearer()+" 六格已满，指向要替换的格子"
	else:
		view.stats = _preview(id,slot,bag)
		var old: int = _data.gear[slot]
		var action := "卸下后" if id<0 else "穿戴后"
		if old>=0 and id>=0: action = "替换%s，旧物回背包原格" % Items.title(old)
		view.heading = "%s  ·  %s 格  ·  %s" % [_wearer(),gear_keys[slot],action]
	return view


func _preview(id: int, slot: int, bag: int) -> Dictionary:
	var toggled: bool = id==161 and bag>=0 and _data.bag[bag].get("toggle",false)
	return get_parent().battle.actors[owner_index].preview_slot(slot,id,toggled)


func _replacement(id: int, slot: int) -> String:
	return _change_text(id,slot,-1)


func _change_text(id: int, slot: int, bag: int) -> String:
	if _material_only(id): return "配方卷轴只能存入共享背包"
	var old: int = _data.gear[slot]
	var text := "%s  ·  %s 格    " % [_wearer(),gear_keys[slot]]
	text += "穿戴"+Items.title(id) if old<0 else "替换"+Items.title(old)
	var preview := _preview(id,slot,bag)
	for pair in ATTRS:
		var delta: float = preview[pair[0]]-_data.stats[pair[0]]
		if absf(delta)>=0.005: text += "    %s %s" % [pair[1],_signed(delta)]
	if old>=0:
		text += "    ·    旧物入包" if not _offers.is_empty() else "    ·    旧物回到原背包格"
	return text
