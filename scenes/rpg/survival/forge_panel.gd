extends "res://scenes/hunt/forge_panel.gd"
## Keep the solo catalogue and its search/navigation. The buyer, sources,
## confirmation snapshot and the commit belong to the current squad.
const TeamForge = preload("res://scenes/rpg/survival/team_forge.gd")
const BUYER := 50
const COMPONENT := 51
const CHOICE_PAGE := 52
const DONE := 53
const BACK_TO_QUOTE := 54
const OPTIONS_PER_PAGE := 8
const APPLY := Rect2(706,536,226,43)
const DISCARD := Rect2(365,536,192,43)
var _choosing := false
var _previous := []
var _choice_page := 0
var _approved := []


func _battle():
	return _ui.get_parent().battle


func _choose(id: int) -> void:
	_approved.clear()
	super(id)


func close() -> void:
	_choosing = false
	_previous.clear()
	_approved.clear()
	super()


func _quote() -> void:
	_order = TeamForge.quote(_battle(),_ui.owner_index,selected,_approved)
	if _order.is_empty():
		_order = {"rows":[],"price":0,"slots":[],"options":[],"chosen":[],"restricted":[],"free":-1}
	_approved = _order.chosen.duplicate()
	_row_page = 0


func _buyer(index: int) -> void:
	# A rejected switch must disarm a payment already held down, too.
	_pressed = EMPTY
	var b = _battle()
	if index<0 or index>=b.party.size(): return
	if b.party[index].hp<=0:
		_notice = b.Loot.label(b.party[index])+" 已倒地，穿戴件只读"
		_ui.queue_redraw()
		return
	if index==_ui.owner_index: return
	search.release_focus()
	_choosing = false
	_previous.clear()
	_approved.clear()
	super._act(Vector2i(CANCEL,0))
	_ui._switch_member(index)
	_quote()
	_notice = "当前买家  "+_ui._wearer()+"    ·    已重新核对材料和价格"


func _mark(i: int) -> void:
	var part: Dictionary = _order.options[i]
	if part.locked:
		_notice = "队员已倒地，这件装备只能查看"
		return
	_notice = ""
	if part.uid in _approved:
		_approved.erase(part.uid)
	else:
		var before := _approved.duplicate()
		_approved.append(part.uid)
		_quote()
		if part.uid not in _approved or _approved.size()!=before.size()+1:
			_approved = before
			_quote()
			_notice = "已有材料覆盖了这一项。如要换用另一件，请先取消原来的勾选"
		return
	_quote()


func _show_choices() -> void:
	_previous = _approved.duplicate()
	_choice_page = 0
	_choosing = true
	search.hide()


func _hide_choices(accept: bool) -> void:
	if not accept:
		_approved = _previous.duplicate()
		_quote()
	_previous.clear()
	_notice = ""
	_choosing = false
	_pressed = EMPTY
	search.show()
	_ui.queue_redraw()


func _hit() -> Vector2i:
	var p: Vector2 = _ui._cursor
	for i in _battle().party.size():
		if _buyer_rect(i).has_point(p): return Vector2i(BUYER,i)
	if _choosing:
		if APPLY.has_point(p): return Vector2i(DONE,0)
		if DISCARD.has_point(p): return Vector2i(BACK_TO_QUOTE,0)
		if _order.options.size()>OPTIONS_PER_PAGE:
			for delta in [-1,1]:
				if _choice_nav(delta).has_point(p): return Vector2i(CHOICE_PAGE,delta)
		var offset := _choice_page*OPTIONS_PER_PAGE
		for i in mini(OPTIONS_PER_PAGE,_order.options.size()-offset):
			if _option_rect(i).has_point(p): return Vector2i(COMPONENT,i+offset)
		return EMPTY
	var hit := super()
	if hit.x==TOGGLE and _order.options.is_empty(): return EMPTY
	return hit


func handle_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode>=KEY_F1 and event.keycode<=KEY_F6 and not search.has_ime_text():
			_buyer(event.keycode-KEY_F1)
			return
		if event.keycode==KEY_G and not _pending.is_empty():
			_act(Vector2i(CANCEL,0))
			return
		if _choosing:
			match event.keycode:
				KEY_ESCAPE,KEY_B,KEY_C,KEY_G: _hide_choices(false)
				KEY_ENTER,KEY_KP_ENTER: _hide_choices(true)
				KEY_PAGEUP: _act(Vector2i(CHOICE_PAGE,-1))
				KEY_PAGEDOWN: _act(Vector2i(CHOICE_PAGE,1))
			return
	if _choosing and event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			_hide_choices(false)
			return
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_act(Vector2i(CHOICE_PAGE,-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1))
			return
	super(event)


func _act(hit: Vector2i) -> void:
	_notice = ""
	match hit.x:
		CANCEL:
			_pressed = EMPTY
			super(hit)
		BUYER: _buyer(hit.y)
		TOGGLE:
			if _order.options.size()==1: _mark(0)
			elif not _order.options.is_empty(): _show_choices()
		COMPONENT: _mark(hit.y)
		DONE, BACK_TO_QUOTE: _hide_choices(hit.x==DONE)
		CHOICE_PAGE:
			_choice_page = posmod(_choice_page+hit.y,_pages(_order.options.size(),OPTIONS_PER_PAGE))
			_pressed = EMPTY
			_ui.queue_redraw()
		BUY_ITEM:
			# The balance and physical sources shown in the confirmation must
			# be the exact values validated on payment.
			var price: int = _order.price
			var approved := _approved.duplicate()
			_quote()
			if not _order.has("buyer") or price!=_order.price or approved!=_approved:
				_notice = "报价已变化，请重新核对"
				return
			super(hit)
		ACCEPT, TO_BAG:
			var wear := hit.x==ACCEPT and _pending_slot>=0
			if TeamForge.confirm(_battle(),_ui.owner_index,_pending,wear):
				_approved.clear()
			super._act(Vector2i(CANCEL,0))
			_notice = _ui._data.message
			_quote()
		_: super(hit)


func _owned() -> String:
	var count := 0
	for h in _battle().party: count += h.build.gear.count(selected)
	for piece in _ui._data.bag:
		if piece.item==selected: count += 1
	return "全队持有 %d" % count


func _worn_source(row: Dictionary) -> String:
	return "%s %s" % [_battle().Loot.label(_battle().party[row.owner]),_ui.gear_keys[row.slot]]


func _buyer_rect(i: int) -> Rect2:
	var pitch := mini(127,396/_battle().party.size())
	return Rect2(245+i*pitch,48,pitch-5,66)


func _buyers() -> void:
	var b = _battle()
	for i in b.party.size():
		var r := _buyer_rect(i)
		var focus: bool = r.has_point(_ui._cursor)
		if r.size.x>=120:
			_ui._member_tile(i,r,focus)
			continue
		var h: Dictionary = b.party[i]
		var active_buyer: bool = i==_ui.owner_index
		var edge: Color = _ui.GOLD if active_buyer else (_ui.JADE if focus else _ui.LINE)
		_ui._frame(r,Color("204540") if active_buyer or focus else _ui.WELL,edge)
		var p := r.get_center()
		var tint := Color.WHITE if h.hp>0 else Color("819598")
		_ui.draw_texture_rect(h.build.portrait_override(),Rect2(p-Vector2(18,28),Vector2(36,36)),false,tint)
		var state := "倒地" if h.hp<=0 else "%d/6" % (6-h.build.gear.count(-1))
		_ui._label("F%d %s" % [i+1,state],p.x,p.y+20,13,_ui.MUTED if h.hp>0 else _ui.RED,true,r.size.x-4)


func _header() -> void:
	_ui._label("小队商店",113,68,24,_ui.PAPER,false,124,true)
	_ui._label("买家 "+_ui._wearer(),113,99,16,_ui.GOLD,false,124,true)
	_buyers()
	_ui.draw_texture_rect(_ui.COIN,Rect2(671,65,34,34),false)
	_ui._label("%d 金" % _ui._data.gold,713,83,18,_ui.GOLD,false,117,true)


func _worn_toggle(hit: Vector2i) -> void:
	var n: int = _order.options.size()
	if n==0:
		_ui._label("全队无匹配穿戴件",WORN.get_center().x,424,14,_ui.MUTED,true)
		return
	if n>1:
		_ui._button(WORN,"选择穿戴件  %d / %d  ›" % [_approved.size(),n],hit.x==TOGGLE,not _approved.is_empty())
		return
	var row: Dictionary = _order.options.front()
	var label := _worn_source(row)+" · "+Items.title(row.item)
	if row.locked: label = "倒地锁定  "+_worn_source(row)
	_toggle(WORN,"",not _approved.is_empty(),hit.x==TOGGLE)
	_ui._label(label,WORN.position.x+34,424,14,_ui.RED if row.locked else _ui.PAPER,false,WORN.size.x-39)


func _choice_nav(delta: int) -> Rect2:
	return Rect2(790 if delta<0 else 890,209,35,31)


func _option_rect(index: int) -> Rect2:
	return Rect2(324+index%2*321,253+floori(index/2.0)*58,310,51)


func _draw_choices() -> void:
	var hit := _hit()
	_ui.draw_rect(Rect2(0,0,1280,720),Color("02090de8"))
	_ui._frame(Rect2(297,142,686,462),_ui.PANEL,_ui.GOLD,true)
	_ui._label(_ui._wearer()+"  ·  合成"+Items.title(selected),640,180,22,_ui.PAPER,true,610,true)
	_ui._label("按件勾选，最终确认后才卸下",329,225,16,_ui.MUTED)
	var pages := _pages(_order.options.size(),OPTIONS_PER_PAGE)
	if pages>1:
		for delta in [-1,1]:
			_ui._button(_choice_nav(delta),"‹" if delta<0 else "›",hit==Vector2i(CHOICE_PAGE,delta))
		_ui._label("%d / %d" % [_choice_page+1,pages],856,225,14,_ui.MUTED,true)
	var first := _choice_page*OPTIONS_PER_PAGE
	for i in mini(OPTIONS_PER_PAGE,_order.options.size()-first):
		var part: Dictionary = _order.options[first+i]
		var rect := _option_rect(i)
		var p := rect.position
		_toggle(rect,"",part.uid in _approved,hit==Vector2i(COMPONENT,first+i))
		_ui._icon(part.item,p+Vector2(53,26),36)
		_ui._label(Items.title(part.item),p.x+82,p.y+15,15,_ui.PAPER,false,219,true)
		var label := _worn_source(part)+" 格    ·    "+("倒地锁定" if part.locked else "标价 %d 金" % Items.price(part.item))
		_ui._label(label,p.x+82,p.y+36,14,_ui.RED if part.locked else _ui.MUTED,false,219)
	var text := "已选 %d 件   ·   还需支付 %d 金" % [_approved.size(),_order.price]
	_ui._label(text if _notice.is_empty() else _notice,640,504,17,_ui.GOLD if _notice.is_empty() else _ui.RED,true,625,true)
	_ui._button(DISCARD,"取消   Esc",hit.x==BACK_TO_QUOTE)
	_ui._button(APPLY,"使用所选材料",hit.x==DONE,true)


func draw() -> void:
	super()
	if _choosing: _draw_choices()
	if _choosing or not _pending.is_empty(): _buyers()
	if not _pending.is_empty():
		var warning := _notice
		if warning.is_empty() and not _pending.chosen.is_empty():
			warning = "确认后会卸下并消耗标红的装备"
		if not warning.is_empty():
			_ui._frame(Rect2(112,624,1056,42),_ui.INK,_ui.LINE)
			_ui._label(warning,640,645,17,_ui.RED,true,1024,true)
