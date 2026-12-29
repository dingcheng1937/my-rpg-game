extends RefCounted
## The battle keeps running while this panel is open. Never cache coins or sale slots.
const Shop = preload("res://scenes/frontline/shop.gd")
const DEEP := Color("091a25")
const FOCUS := Color("193e45")
const COIN = preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Money.png")
const PER_PAGE := 12
const LINKS_PER_PAGE := 6
const SEARCH := Rect2(432,82,286,34)
var selected := -1
var sale_slot := -1
var sale_items := []
var category := 0
var page := 0
var query := ""
var listing := Shop.in_category(0)
var branch := -1
var history := []
var links := []
var link_page := 0
var show_upgrades := false
var _stock := []
var _quotes := {}


func page_count() -> int:
	return maxi(1,ceili(listing.size()/float(PER_PAGE)))


func turn(delta: int) -> void:
	if page_count() < 2: return
	page = posmod(page+delta,page_count())
	inspect(quick_item(0),false)
	history.clear()


func quick_item(slot: int) -> int:
	if slot < 0 or slot >= Shop.SLOTS: return -1
	return _entry(slot)


func _entry(slot: int) -> int:
	var index := page*PER_PAGE+slot
	return listing[index] if slot >= 0 and slot < PER_PAGE and index < listing.size() else -1


func browse(tab: int, text := "") -> void:
	category = tab
	query = text.strip_edges()
	listing = Shop.in_category(tab) if query.is_empty() else Shop.search(query)
	if not query.is_empty():
		# Ingredient descriptions often mention the item the player searched for.
		# Put the exact product first so a number-key purchase chooses that item.
		for id in listing:
			if Shop.ITEMS[id].name == query or Shop.ITEMS[id].id == query.to_lower():
				listing.erase(id)
				listing.push_front(id)
				break
	page = 0
	history.clear()
	if not listing.is_empty(): inspect(listing[0],false)
	else:
		selected = -1
		sale_slot = -1


func inspect(index: int, remember := true) -> void:
	if index < 0 or index >= Shop.ITEMS.size(): return
	if remember and selected >= 0 and selected != index:
		history.append([selected,branch,show_upgrades,link_page])
		if history.size() > 24: history.pop_front()
	selected = index
	branch = -1
	sale_slot = -1
	links = Shop.upgrades(index)
	link_page = 0
	show_upgrades = Shop.recipes(index).is_empty()


func back() -> void:
	if history.is_empty(): return
	var last: Array = history.pop_back()
	inspect(last[0],false)
	branch = last[1]
	show_upgrades = last[2]
	link_page = last[3]


func inspect_slot(slot: int, bag: Array) -> void:
	if slot < 0 or slot >= bag.size(): return
	inspect(bag[slot])
	sale_slot = slot
	sale_items = bag.duplicate()


func _quote(index: int, variant := -1) -> Dictionary:
	var key := Vector2i(index,variant)
	if not _quotes.has(key): _quotes[key] = Shop.quote(_stock,index,variant)
	return _quotes[key]


func local(b) -> bool:
	return b.phase == "ready" or b.hero.hp <= 0 or b.at_base()


func courier_status(h: Dictionary) -> String:
	if h.courier <= 0: return "无信使"
	if h.delivery_blocked: return "背包满，配送暂停"
	var label := "地面信使" if h.courier == 1 else "飞行信使"
	return label+"  %.1fs" % h.delivery_left if h.delivery_left > 0 else label


func paint(hud) -> void:
	var b = hud.b
	if selected < 0 and query.is_empty():
		inspect(Shop.MAGE_ROUTE[0] if b.hero_id == "ninja_mage" else Shop.HUNTER_ROUTE[0])
	if sale_slot >= 0 and sale_items != b.inventory: sale_slot = -1
	var bag: Array = b.purchase_bag()
	if bag != _stock:
		_stock = bag.duplicate()
		_quotes.clear()
	hud._panel(Rect2(30,65,1220,633),hud.BASE,hud.BRASS,13)
	hud._cut(Rect2(36,71,1208,56),DEEP,9)
	hud._diamond(Vector2(72,99),15,hud.BRASS)
	hud._diamond(Vector2(72,99),12,hud.INK)
	hud._diamond(Vector2(72,99),7,hud.GOLD)
	hud._text("装备商店",101,98,22,hud.IVORY,false,true)
	var status := "出门准备" if b.phase == "ready" else "对局进行中"
	if b.respawn_left > 0: status = "%.1fs 复活  ·  V 买活" % b.respawn_left
	hud._text(status,219,100,15,hud.RED if b.phase == "fight" else hud.MINT,false,true)
	hud._text("送至装备栏" if local(b) else "送至储物箱",813,99,16,hud.MINT if local(b) else hud.GOLD,true,true)
	hud._icon(COIN,932,82,32)
	hud._text(str(b.coins),974,99,21,hud.GOLD,false,true)
	hud._button(Rect2(1112,78,108,42),"关闭  P","shop",false,15)
	for i in Shop.CATEGORIES.size():
		var r := Rect2(54+(i%5)*134,134+floori(i/5.0)*36,128,32)
		var active := category == i and query.is_empty()
		var over: bool = hud._hot(r,"category",i)
		hud._cut(r,FOCUS if active else (hud.LIFT if over else DEEP),5)
		hud._text(Shop.CATEGORIES[i],r.get_center().x,r.get_center().y-1,15,hud.GOLD if active else (hud.MINT if over else hud.TEXT),true,active)
		if active: hud.draw_rect(Rect2(r.position.x+6,r.end.y-2,116,2),hud.GOLD)
	for slot in PER_PAGE:
		var index := _entry(slot)
		if index >= 0: _card(hud,index,slot)
	if selected >= 0: _detail(hud)
	else:
		hud._text("没有匹配的装备",375,344,21,hud.IVORY,true,true)
		hud._text("试试属性名称，或点击分类返回商品列表",375,386,16,hud.DIM,true)
	hud._text("共 %d 件    ·    右键购买，数字键 1 – 6 购买标号装备" % listing.size(),58,531,14,hud.DIM)
	if page_count() > 1:
		hud._button(Rect2(517,513,54,36),"←","shop_page",false,18,-1)
		hud._text("%d / %d" % [page+1,page_count()],615,531,15,hud.IVORY,true,true)
		hud._button(Rect2(663,513,54,36),"→","shop_page",false,18,1)
	else:
		hud._text("点击商品查看配方",646,531,14,hud.DIM,true)
	_inventory(hud)


func _card(hud,index: int,slot: int) -> void:
	var item: Dictionary = Shop.ITEMS[index]
	var order := _quote(index)
	var x := 54 + 224*(slot%3)
	var y := 209 + 76*floori(slot/3.0)
	var r := Rect2(x,y,216,70)
	var over: bool = hud._hot(r,"inspect_item",index)
	var chosen: bool = selected>=0 and _quote(selected,branch).craft == index
	hud._panel(r,FOCUS if chosen else (hud.LIFT if over else DEEP),hud.GOLD if chosen else (hud.MINT if over else hud.EDGE),6)
	hud._icon(item.icon,x+10,y+13,44)
	_fit(hud,item.name,x+62,y+22,119 if slot<6 else 143,15,hud.IVORY)
	if slot < 6:
		hud._cut(Rect2(x+184,y+10,23,24),hud.INK,3)
		hud._text(str(slot+1),x+195,y+22,14,hud.DIM,true,true)
	var price := "%d 金" % order.price if order.get("available",true) else "非卖品"
	hud._text(price,x+62,y+49,15,hud.GOLD if order.price <= hud.b.coins else hud.DIM,false,true)
	var count := _stock.count(index)
	if count:
		hud._text("持有 ×%d" % count,x+171,y+49,13,hud.MINT,true)
	elif item.price > order.price:
		hud._text("已抵扣",x+173,y+49,13,hud.MINT,true)
	elif not item.parts.is_empty():
		hud._text("合成",x+179,y+49,13,hud.DIM,true)
	if chosen: hud._diamond(Vector2(x+3,y+35),5,hud.GOLD)


func _fit(hud,text: String,x: int,y: int,width: int,size: int,color: Color) -> void:
	while size > 11 and hud.bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x > width:
		size -= 1
	hud._text(text,x,y,size,color,false,true)


func _detail(hud) -> void:
	var b = hud.b
	var order := _quote(selected,branch)
	var item: Dictionary = Shop.ITEMS[order.craft]
	var variants: Array = Shop.recipes(selected)
	var parts: Array = order.selected_parts
	hud._panel(Rect2(739,133,487,416),DEEP,hud.EDGE,8)
	hud._panel(Rect2(755,145,62,62),hud.INK,hud.BRASS,6)
	hud._icon(item.icon,761,151,50)
	_fit(hud,item.name,833,160,267,20,hud.IVORY)
	hud._text("总价 %d 金" % item.price if order.available else "特殊模式",834,190,15,hud.GOLD)
	if order.price < item.price:
		hud._text("已抵 %d 金" % (item.price-order.price),982,190,15,hud.MINT)
	if not history.is_empty():
		hud._button(Rect2(1115,149,93,42),"← 上级","recipe_back",false,14)
	_description(hud,item)
	hud.draw_rect(Rect2(757,267,451,1),hud.EDGE)
	if not parts.is_empty():
		_tab(hud,757,"所需部件",false)
	if not links.is_empty():
		_tab(hud,757 if parts.is_empty() else 863,"可合成",true)
	if show_upgrades:
		if links.size()>LINKS_PER_PAGE:
			var pages := ceili(links.size()/float(LINKS_PER_PAGE))
			hud._button(Rect2(1065,273,142,32),"更多  %d / %d  →" % [link_page+1,pages],"upgrade_page",false,14,(link_page+1)%pages)
		for i in LINKS_PER_PAGE:
			var j := i+link_page*LINKS_PER_PAGE
			if j<links.size(): _part(hud,links[j],i,-1)
		if links.is_empty():
			hud._text("独立装备，无需合成",980,387,16,hud.DIM,true)
	else:
		if variants.size()>1:
			hud._button(Rect2(1016,273,191,32),"切换配方   %d / %d   →" % [order.variant+1,variants.size()],"recipe_variant",false,14,(order.variant+1)%variants.size())
		else:
			hud._text("点部件查配方，点价格买入" if order.available else "点击部件查看详情",1115,288,13,hud.DIM,true)
		for i in parts.size(): _part(hud,parts[i],i,order.parts_due[i])
	var action := "购买" if parts.is_empty() else "补齐并合成"
	if order.result != order.craft: action = "合成" + Shop.ITEMS[order.result].name
	var label := "%s   ·   %d 金" % [action,order.price]
	if not order.get("available",true):
		hud._panel(Rect2(755,487,455,47),hud.INK,hud.EDGE)
		hud._text("特殊配方 · 暂不出售",982,510,16,hud.DIM,true)
		return
	if not order.fits:
		label = "装备栏已满" if local(b) else "储物箱已满"
	elif order.price>b.coins:
		label += "    差 %d 金" % (order.price-b.coins)
	hud._button(Rect2(755,487,455,47),label,"buy_selected",order.fits and order.price<=b.coins,16,selected)


func _tab(hud,x: int,label: String,upgrades: bool) -> void:
	var r := Rect2(x,273,101,32)
	var over: bool = hud._hot(r,"recipe_links",int(upgrades))
	var active := show_upgrades==upgrades
	hud._cut(r,FOCUS if active else (hud.LIFT if over else hud.BASE),4)
	hud._text(label,x+50,288,14,hud.GOLD if active else hud.MINT,true,active)


func _description(hud,item: Dictionary) -> void:
	var lines: Array = []
	var current := ""
	for stat in item.desc.split(" · "):
		var add: String = stat if current.is_empty() else current+" · "+stat
		if hud.face.get_string_size(add,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x>445 and not current.is_empty():
			lines.append(current)
			current = stat
		else: current = add
	if not current.is_empty(): lines.append(current)
	if item.id=="ward_sigil": lines.append("开局后点击装备使用，免疫魔法 10 至 5 秒，冷却 80 秒")
	if selected in Shop.TREADS: lines.append("对局中点击装备，可切换力量、敏捷或智力。")
	if lines.size() < 2 and (item.mods.has("str") or item.mods.has("agi") or item.mods.has("intel")):
		lines.append(attribute_summary(hud.b.hero_id,item.mods))
	for i in mini(lines.size(),3):
		var size := 13 if i>0 or lines.size()>=3 else 15
		while size>11 and hud.face.get_string_size(lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>447: size -= 1
		hud._text(lines[i],759,216+i*18 if lines.size()>=3 else 224+i*23,size,hud.TEXT if i==0 else hud.MINT)


## Totals for the whole item, including its flat damage and the hero's primary stat.
func attribute_summary(hero_id: String, mods: Dictionary) -> String:
	var strength: int = mods.get("str",0)
	var agility: int = mods.get("agi",0)
	var intellect: int = mods.get("intel",0)
	var damage: int = mods.get("dmg",0) + (intellect if hero_id == "ninja_mage" else agility)
	var totals := PackedStringArray()
	if strength: totals.append("生命+%d" % (19*strength+mods.get("hp",0)))
	if intellect:
		totals.append("法力+%d" % (13*intellect+mods.get("mp",0)))
		totals.append("回蓝+%.2f/秒" % (0.04*intellect+mods.get("regen",0)))
	if agility:
		totals.append("攻速+%d" % (agility+mods.get("ias",0)))
		totals.append("护甲+%.2f" % (agility/7.0+mods.get("armor",0)))
	if damage: totals.append("攻击+%d" % damage)
	return " ".join(totals)



func _part(hud,index: int,row: int,due: int) -> void:
	var item: Dictionary = Shop.ITEMS[index]
	var x := 755+(row%2)*230
	var y := 311+floori(row/2.0)*57
	var r := Rect2(x,y,225,52)
	var over: bool = hud._hot(r,"inspect_item",index)
	hud._cut(r,hud.LIFT if over else hud.BASE,5)
	hud._icon(item.icon,x+6,y+8,36)
	_fit(hud,item.name,x+48,y+25,102,14,hud.IVORY)
	if not _quote(index).get("available",true):
		hud._text("特殊材料",x+187,y+25,13,hud.DIM,true)
	elif due == 0:
		hud._text("已备齐",x+187,y+25,13,hud.MINT,true,true)
	elif due < 0:
		hud._text("查看  ›",x+187,y+25,13,hud.MINT,true)
	else:
		hud._button(Rect2(x+151,y+6,69,40),"%d 金" % due,"buy",false,13,index)


func _inventory(hud) -> void:
	var b = hud.b
	var here := local(b)
	hud._cut(Rect2(52,557,1174,37),DEEP,5)
	var notice := "在泉水可半价出售，集齐配件自动合成" if here else "远程购买会存入储物箱，回到泉水后自动取回，届时可出售装备"
	if b.hero.courier > 0 and not here:
		notice = "远购装备由信使自动配送，出售装备需回到泉水"
	if hud.game.toast_left > 0: notice = hud.game.toast
	hud._text(notice,640,575,15,hud.MINT if hud.game.toast_left>0 else hud.DIM,true)
	hud._text(courier_status(b.hero),1093,575,14,hud.MINT if b.hero.courier>0 else hud.DIM,true)
	for area in 2:
		var bag: Array = b.inventory if area==0 else b.stash
		var start := 60+area*460
		var color: Color = hud.MINT if here==(area==0) else hud.DIM
		hud._text("装备栏" if area==0 else "储物箱",start,624,16,color,false,true)
		hud._text("%d / 6" % bag.size(),start+2,651,15,color)
		for i in Shop.SLOTS:
			var x := start+73+i*60
			var r := Rect2(x,610,54,54)
			var over := false
			if i<bag.size():
				over = hud._hot(r,"inspect_slot" if area==0 else "inspect_stash",i if area==0 else bag[i])
			hud._panel(r,hud.INK,hud.GOLD if (area==0 and i==sale_slot) or over else hud.EDGE,6)
			if i<bag.size(): hud._icon(Shop.ITEMS[bag[i]].icon,x+5,615,44)
			else:
				hud._diamond(r.get_center(),6,hud.EDGE)
				hud._diamond(r.get_center(),4,hud.INK)
	if sale_slot >= 0 and here:
		hud._button(Rect2(979,611,241,52),"出售   +%d 金" % Shop.refund(selected),"sell",false,16,sale_slot)
	else:
		hud._text("点选装备以出售" if here else "回到泉水可出售装备",1094,636,15,hud.DIM,true)
