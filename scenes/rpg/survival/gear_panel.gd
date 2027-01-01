extends "res://scenes/hunt/gear_panel.gd"
## Keep the active hero, inventory viewer and chest recipient independent.
var owner_index := -1


func view_member(index: int) -> void:
	var b = get_parent().battle
	owner_index = index
	_data = b.party[index].build
	recipient = b.party[index].name.right(2)
	if b.roster.count(b.roster[index])>1: recipient = b.Loot.label(b.party[index])


func _wearer() -> String:
	var b = get_parent().battle
	return b.Loot.label(b.party[owner_index])


func handle_input(event: InputEvent) -> void:
	if not visible: return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		if not _offers.is_empty() and _pressed==EMPTY and _drag==EMPTY:
			_finish()
			return
	super(event)


func _take(index: int, slot := -2) -> void:
	var game = get_parent()
	var result: Dictionary = game.battle.loot.claim(game.battle,index,slot)
	if result.is_empty():
		_notice = "未领取，请检查距离与装备格，或按 Esc 暂缓"
		return
	_finish()
	game.received(result)


func _destination(item: int) -> String:
	var slot: int = _data.free_slot(item)
	if slot<0: return "自动存入共享背包"
	return "%s  →  %s 格" % [_wearer(),gear_keys[slot]]


func _rewards(hot: Vector2i) -> void:
	for i in _offers.size():
		var item: int = _offers[i]
		var r := _card(i)
		var x := r.position.x
		var center := Vector2(r.get_center().x,214)
		var tint: Color = TINT[Items.tier(item)]
		var focus := _drag.y==i if _drag!=EMPTY else hot.y==i and hot.x in [OFFER,STOW]
		_frame(r,Color("133537") if focus else PANEL,JADE if focus else tint,true)
		for j in 6: _gem(center,68-7*j,Color(tint,0.05))
		for side in [-1,1]: _spark(center+Vector2(85*side,-8*side),tint)
		_icon(item,center,84)
		_label(GRADES[Items.tier(item)],x+22,171,16,tint)
		_frame(Rect2(x+274,155,36,32),INK,LINE)
		_label(str(i+1),x+292,171,17,PAPER,true,30,true)
		_label(Items.title(item),center.x,285,23,PAPER,true,296,true)
		_lines(_data.item_description(item),center.x,348,17,MUTED,296,3)
		if _data.free_slot(item)<0:
			_button(Rect2(x+22,398,292,42),_destination(item),focus,true)
		else:
			_button(Rect2(x+22,398,150,42),_destination(item),focus and hot.x!=STOW,true)
			_button(_stow(i),"收入背包",hot==Vector2i(STOW,i))
	_label(_wearer()+" 的装备",640,487,18,GOLD,true,440,true)
	for i in 6:
		var rect := _gear_rect(i)
		_slot(Vector2i(GEAR,i),rect,hot)
		_label(gear_keys[i],rect.get_center().x,599,14,GOLD,true,64,true)
	_label("共享背包",960,534,16,MUTED,true)
	_label("%d 件" % _data.bag.size(),960,564,17,PAPER,true)
	var help := "点击或按 1、2、3 领取    ·    拖到指定格替换    ·    Esc 暂缓，保留原三件"
	if _drag!=EMPTY:
		help = _replacement(_item(_drag),hot.y) if hot.x==GEAR else "拖到装备格穿戴，旧物入包    ·    右键或 Esc 取消拖动"
	elif hot.x==GEAR and _item(hot)>=0:
		help = Items.title(_item(hot))+"    ·    "+_description(hot)
	elif hot.x==STOW or (hot.x==OFFER and _data.free_slot(_item(hot))<0):
		help = "存入共享背包，暂不生效    ·    B 可定位新物品    ·    Esc 暂缓"
	_note(help)


func _replacement(id: int, slot: int) -> String:
	if _material_only(id): return "配方卷轴只能存入共享背包"
	var text := "%s  ·  %s 格    " % [_wearer(),gear_keys[slot]]
	text += super(id,slot)
	if _data.gear[slot]>=0:
		text += "    ·    旧物入包" if not _offers.is_empty() else "    ·    旧物回到原背包格"
	return text
