extends "res://scenes/rpg/tactics/journey_hud.gd"
## The defense overlay keeps scouting, ordering and the shop independent.
## Moving the view to a point of interest never changes the command recipient.

const PANEL := Rect2(942,74,322,209)
const ALERT := Rect2(951,82,304,68)
const NEAR := Rect2(951,156,149,34)
const FAR := Rect2(1106,156,149,34)
const BOSS := Rect2(951,196,304,34)
const SHOP := Rect2(951,236,149,38)
const SUPPLY := Rect2(1106,236,149,38)
const FREEZE := Rect2(945,616,151,45)
const CENTER := Rect2(945,669,151,39)
const ACCEPT := Rect2(662,551,262,44)
const CLOSE := Rect2(356,551,262,44)
const MAIL_ID := 42
const ACTIVE_NAMES := {169:"原力",107:"梅肯",98:"散失",104:"风杖"}
const EFFECT := {
	169:"点地自推脱险，点敌将其推远",
	107:"为周围存活队员各恢复 250 生命",
	98:"点敌驱散护甲并减速，共 8 次",
	104:"点敌吹起打断，期间目标无敌",
}


func _session(b) -> void:
	if b.mode != "defense":
		super(b)
		return
	_label("队伍   %d 金" % b.economy.gold,638,30,17,GOLD,true)
	_label("守据点  ·  讨伐裂地领主",830,30,16,IVORY,true)


func _recipient(i: int, n: int) -> Rect2:
	if game.battle.mode != "defense": return super(i,n)
	return Rect2(248 + 264*i,167,256,75)


func _offer(i: int) -> Rect2:
	return Rect2(248,254 + i*46,784,42)


func _slot(i: int) -> Rect2:
	return Rect2(546 + i*79,616,73,92)


func action_at(p: Vector2) -> Array:
	var b = game.battle
	if b.mode != "defense" or game.paused or b.phase != "fight": return super(p)
	if game.journey_dialog != "":
		if CLOSE.has_point(p): return ["dismiss"]
		if ACCEPT.has_point(p): return ["purchase"]
		for i in b.party.size():
			if _recipient(i,3).has_point(p): return ["owner",i]
		if game.journey_dialog == "shop":
			for i in b.economy.IDS.size():
				if _offer(i).has_point(p): return ["offer",b.economy.IDS[i]]
			if _offer(4).has_point(p): return ["offer",MAIL_ID]
		return []
	if ALERT.has_point(p): return ["fire"]
	if NEAR.has_point(p): return ["near"]
	if FAR.has_point(p): return ["far"]
	if BOSS.has_point(p): return ["summon" if b.can_summon() else "boss"]
	if SHOP.has_point(p): return ["reward"]
	if SUPPLY.has_point(p): return ["rest"]
	if PANEL.has_point(p): return ["ignore"]
	if FREEZE.has_point(p): return ["tactical_pause"]
	if CENTER.has_point(p): return ["focus"]
	for i in 5:
		if _slot(i).has_point(p): return [["skill"],["ability"],["potion"],["item",0],["item",1]][i]
	# Consume gaps in the new strip, including the old size and pause widgets.
	if (p.x >= 545 and p.x < 1110 and p.y > 604) or LESS.has_point(p) or MORE.has_point(p): return []
	return super(p)


func map_region(b) -> Rect2:
	if b.mode != "defense": return super(b)
	var middle: Vector2 = (b.fire_pos+b.boss_pos)*0.5
	var area := Rect2(middle-MAP.size*10,MAP.size*20)
	if not area.has_point(VIEW.get_center()-game.field.position): return super(b)
	for h in b.party:
		if h.hp > 0 and not area.grow(-48).has_point(h.pos): return super(b)
	return area


func map_target(b, point: Vector2) -> Vector2:
	if b.mode == "defense":
		var area := map_region(b)
		for pos in [b.fire_pos,b.near_pos,b.far_pos,b.boss_pos]:
			if point.distance_to(_map_pos(area,pos)+PIN) <= 7: return pos
	return super(b,point)


func _map(b) -> void:
	super(b)
	if b.mode != "defense": return
	var area := map_region(b)
	var tint := [GOLD,MINT if b.near_cleared else IVORY,MINT if b.far_cleared else IVORY,RED]
	var pins := [b.fire_pos,b.near_pos,b.far_pos,b.boss_pos]
	for i in pins.size():
		var p := _map_pos(area,pins[i])+PIN
		_gem(p,6,INK)
		_gem(p,4,tint[i])
		if i in [1,2]: _gem(p,2,INK)


func _actions(b) -> void:
	if b.mode != "defense":
		super(b)
		return
	var h: Dictionary = b.hero
	var spells: Array = b.abilities()
	for i in 2:
		_tile(_slot(i),spells[i].icon,"Q" if i == 0 else "W",spells[i].name,h.cd[i],game.aim_slot == i)
	_tile(_slot(2),HEALTH,"Z","药剂 ×%d" % h.potions,h.potion_left)
	for slot in 2:
		var id: int = b.economy.item_id(h,slot)
		var box := _slot(3+slot)
		var key := "X" if slot == 0 else "C"
		if id < 0:
			_plate(box,WASH if _hover(box) else INK,RIM)
			_label(key,box.get_center().x,645,20,MIST,true)
			_label("待合成",box.get_center().x,688,14,MIST)
		else:
			var worn: Dictionary = h.build._worn[slot]
			var label: String = ACTIVE_NAMES[id]
			if id == 98: label += " ×%d" % worn.charges
			_tile(box,Items.icon(id),key,label,worn.cd,game.aim_slot == slot+2)
	_button(FREEZE,"P   继续战斗" if game.tactical_pause else "P   战术暂停",true,true)
	_button(CENTER,"空格   回到主控")


func _threat_label(b) -> String:
	if b.boss_dead: return "领主已倒下    正在结算在途攻击"
	var eta := ceili(maxf(0.0,b.threat_eta()))
	var enemy := "重袭" if b.next_heavy() else "步兵"
	var n: int = b.wave + 1
	var first := INF
	for u in b.enemies:
		if u.hp <= 0 or not u.get("siege",false): continue
		var remaining: float = (u.pos.distance_to(b.fire_pos)-u.range)/u.speed
		if remaining >= first: continue
		first = remaining
		n = b._by_squad[u.squad_id].wave
		enemy = "重袭" if u.get("heavy",false) else "步兵"
	var time := "已抵达" if eta <= 0 else "约 %d 秒抵达" % eta
	return "东侧  ·  第 %d 波%s  ·  %s" % [n,enemy,time]


func _defense_route(b) -> void:
	_plate(PANEL,Color("08151df2"),BRASS)
	var urgent: bool = b.threat_eta() <= 15 and not b.boss_dead
	_plate(ALERT,Color("49272a") if urgent else WASH,GOLD if _hover(ALERT) else (RED if urgent else RIM))
	_label("B  据点",992,101,15,GOLD,true)
	_bar(Rect2(1032,93,209,17),b.base_hp,b.BASE_HP,Color("b24037" if urgent else "207d60"),true)
	_label(_threat_label(b),1103,130,15,RED if urgent else IVORY,true)
	_waypoint(NEAR,"近","已清除" if b.near_cleared else "锁子甲",b.near_pos-b.hero.pos,MINT if b.near_cleared else IVORY)
	_waypoint(FAR,"远","已清除" if b.far_cleared else "削弱重袭",b.far_pos-b.hero.pos,MINT if b.far_cleared else IVORY)
	if b.can_summon():
		_button(BOSS,"T    提前引战 · 裂地领主",true,true)
	else:
		var target := "裂地领主已现身" if not b.boss.is_empty() else "裂地领主 · 第九波现身"
		if b.boss_dead: target = "裂地领主已击败"
		_waypoint(BOSS,"旗",target,b.boss_pos-b.hero.pos,RED)
	var mail: bool = b.near_cleared and b.economy.mail_owner < 0
	_button(SHOP,"E   合成 · 领甲" if mail else "E   合成装备",true,mail)
	_button(SUPPLY,"F   补给 / 复活")


func _defense_hint(b) -> String:
	if _hover(ALERT): return "查看据点   ·   领主出现前，清空来袭敌人可按 N 提前迎战下一波"
	if _hover(NEAR): return "近营   ·   首清获得 2,000 金和一件锁子甲，按 E 分配"
	if _hover(FAR): return "远营   ·   首清获得 2,000 金，下一次重袭少一名攻城手"
	if _hover(BOSS): return "清完双营，第七波起可按 T 引战    ·    撤出赤旗边界后首领恢复"
	if _hover(SHOP): return "按 E 合成主动装备    ·    全队共享金币，每种限一件"
	if _hover(SUPPLY): return "按 F 在安全据点花 %d 金补满一人，或复活一人" % b.economy.REST_PRICE
	if _hover(FREEZE): return "战术暂停时可选人、移镜、布令，按 P 继续"
	if _hover(MAP): return "小地图左键查看，右键移动选中队员    ·    金色为据点，红色为赤旗"
	if _hover(_slot(2)): return "主控喝药恢复 35% 生命    ·    每人独立消耗"
	if _hover(_slot(0)) or game.aim_slot == 0: return "%s   ·   %d 法力   ·   左键确认方向，右键取消" % [b.abilities()[0].name,b.cost(0)]
	if _hover(_slot(1)) or game.aim_slot == 1:
		var desc := ["点篝火蓝圈内驻防，移动或停止可解除","向前跳，眩晕起点周围敌人并保留视野","延时范围眩晕，可打断治疗和重击"]
		return "%s   ·   %d 法力   ·   %s" % [b.abilities()[1].name,b.cost(1),desc[b.hero.party_index]]
	for i in 2:
		if not _hover(_slot(i+3)) and game.aim_slot != i+2: continue
		var id: int = b.economy.item_id(b.hero,i)
		if id < 0: return "按 E 查看可合成的主动装备"
		return "%s   ·   %d 法力   ·   %s" % [Items.title(id),Items.cost(id),EFFECT[id]]
	for u in b.party:
		if not _hover(_member(u.party_index,3)): continue
		var orders := PackedStringArray()
		var plans: Array = game.plans_for(u.party_index)
		for i in mini(6,plans.size()): orders.append(COMMANDS[plans[i].action])
		var state := _status(u) if orders.is_empty() else " → ".join(orders)
		return "%s   ·   %s    药剂剩余 %d 瓶    阵亡 %d 次" % [u.name,state,u.potions,u.deaths]
	return game.toast


func _prompt(b) -> void:
	if b.mode != "defense":
		super(b)
		return
	if game.journey_dialog != "":
		_panel(b)
		return
	_defense_route(b)
	var hint := _selection_info(b)
	if game.tactical_pause:
		_plate(Rect2(504,77,272,38),Color("231e16f2"),GOLD)
		_label("战术暂停   ·   按 P 执行指令",640,96,17,GOLD,true)
	if hint.is_empty(): hint = _defense_hint(b)
	if hint.is_empty(): return
	var w := _plain.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x + 40
	_plate(Rect2(640-floorf(w/2),557,w,37),Color("08151df2"),BRASS)
	_label(hint,640,575,16,IVORY)


func _panel(b) -> void:
	var shop: bool = game.journey_dialog == "shop"
	var owner: int = game.shop_owner
	var h: Dictionary = b.party[owner]
	var e = b.economy
	draw_rect(Rect2(0,0,1280,720),Color("020c17b8"))
	_plate(Rect2(222,91,836,526),SLATE,BRASS,8)
	_label("合成与分配" if shop else "据点补给",348,127,24,GOLD,true)
	_label("点选队员或按 1 – 3    ·    战斗已暂停",654,128,16,MIST)
	_label("共有 %d 金" % e.gold,953,128,17,GOLD,true)
	for member in b.party:
		var r := _recipient(member.party_index,3)
		var selected: bool = member.party_index == owner
		var dead: bool = member.hp <= 0
		var cx := r.get_center().x
		_plate(r,Color("3b382c") if selected else (WASH if _hover(r) else INK),GOLD if selected or _hover(r) else RIM)
		draw_texture_rect(member.build.portrait_override(),Rect2(r.position+Vector2(9,9),Vector2(56,56)),false,MIST.darkened(0.5) if dead else Color.WHITE)
		_label("%d  %s" % [member.party_index+1,member.name],cx+24,188,17,RED if dead else IVORY,true)
		var line := "生命 %d%%    药剂 ×%d" % [ceili(100*member.hp/member.max_hp),member.potions]
		if shop:
			var gear := PackedStringArray()
			for id in member.build.gear:
				if id == MAIL_ID: gear.append("锁子甲")
				if id in ACTIVE_NAMES: gear.append(ACTIVE_NAMES[id])
			line = "暂无主动装备" if gear.is_empty() else " · ".join(gear)
		_label("阵亡" if dead else line,cx+25,219,14,RED if dead else MINT)
	var reason: String = game.purchase_blocker()
	var selection: int = game.shop_choice
	var caption := "确认补给"
	var status := "%s   ·   支付 %d 金" % [h.name,e.REST_PRICE]
	if shop:
		_shop_offers(b,owner)
		if selection == MAIL_ID:
			caption = "确认分配"
			status = "将锁子甲交给%s    ·    分配后不可转交" % h.name
		elif selection in e.IDS:
			caption = "确认合成"
			var cost: int = e.price(b,owner,selection)
			var discount := Items.price(selection)-cost
			var payment := "支付 %d 金" % cost
			if discount > 0: payment = "消耗已穿锁子甲抵 %d 金，补 %d 金" % [discount,cost]
			status = "%s    ·    %s    ·    %s" % [h.name,Items.title(selection),payment]
		else:
			caption = "确认合成"
			status = ""
	else:
		if h.hp <= 0: caption = "确认复活"
		_supply_info(b,owner)
	if reason != "": status = reason
	_plate(Rect2(248,494,784,43),INK,RIM)
	_label(status,640,515,16,RED if reason != "" and selection >= 0 else GOLD,true)
	_button(CLOSE,"取消    Esc")
	_button(ACCEPT,caption + "    Enter",reason == "",reason == "")


func _shop_offers(b,owner: int) -> void:
	var e = b.economy
	for i in 5:
		var id: int = MAIL_ID if i == 4 else e.IDS[i]
		var row := _offer(i)
		var y := row.get_center().y
		var selected: bool = id == game.shop_choice
		_plate(row,Color("264843") if selected else (WASH if _hover(row) else INK),GOLD if selected or _hover(row) else RIM)
		draw_texture_rect(Items.icon(id),Rect2(259,y-16,32,32),false)
		_label(Items.title(id),364,y,16,IVORY,true)
		if id == MAIL_ID:
			_label("近营奖励    ·    合成梅肯可抵 550 金",615,y,15,MIST)
			var availability := "可分配" if b.near_cleared else "尚未清营"
			if e.mail_owner >= 0: availability = "已分配给%s" % b.party[e.mail_owner].name
			_label(availability,941,y,15,GOLD,true)
			continue
		_label(EFFECT[id],566,y,15,MIST)
		_label("%d 蓝   /   %d 秒" % [Items.cost(id),Items.cooldown(id)],789,y,14,MINT)
		var cost: int = e.price(b,owner,id)
		var price_label := ("补 %d 金" if cost < Items.price(id) else "%d 金") % cost
		for entry in e.acquired:
			if entry.id == id: price_label = "%s已装备" % b.party[entry.owner].name
		_label(price_label,949,y,16,GOLD if cost <= e.gold else MIST,true)


func _supply_info(b,owner: int) -> void:
	var h: Dictionary = b.party[owner]
	var fallen: bool = h.hp <= 0
	_plate(Rect2(248,261,784,214),INK,RIM)
	_label("在篝火旁复活%s" % h.name if fallen else "补满%s的生命、法力和药剂" % h.name,640,299,20,GOLD,true)
	_label("生命  %d / %d       法力  %d / %d       药剂  %d / 2" % [
		ceili(maxf(0,h.hp)),roundi(h.max_hp),ceili(h.mp),roundi(h.max_mp),h.potions],640,347,17,MINT,true)
	_label("补给需要本人到场。复活需要任一存活队员到场。",640,396,16,IVORY)
	_label("据点安全时可用，每次仅恢复一人。装备冷却不变。",640,432,16,MIST)


func _help() -> void:
	if game.battle.mode != "defense":
		super()
		return
	draw_rect(Rect2(0,0,1280,720),Color("020c17b8"))
	_plate(Rect2(183,62,914,522),SLATE,BRASS,8)
	_label("守备与远征   ·   据点未破，至少一人存活，击败裂地领主",640,98,21,GOLD,true)
	var rows := [
		["B   /   G","B 查看据点，G 查看目标。重袭先拦攻城手。全队撤出红圈后领主恢复。"],
		["N  /  T","N 提前迎战下一波。双营清除后第七波可按 T 引战，第九波领主自动出现。"],
		["左键   /   Ctrl + A","点选、框选或全选，Shift 增减成员。Ctrl + 数字编队，数字召回。"],
		["右键   /   A   /   H","右键移动或集火。A 攻击移动，H 原地警戒，S 停止。"],
		["Tab   /   Q   /   W","Tab 切换主控。Q、W 瞄准，左键确认，右键取消。Z 喝个人药剂。"],
		["W   三种能力","卫士点据点附近驻防，游侠短跳留视野，术士布阵打断治疗或重击。"],
		["E   /   X   /   C","按 E 合成装备或分配近营锁子甲。X、C 使用主控的装备，梅肯立即群疗。"],
		["F   补给","在安全据点花 400 金补满一人或复活一人。清远营可削弱下一次重袭。"],
		["P   战术暂停","暂停布令，Shift 追加命令，按 P 执行。合成、补给和引战需要先继续。"],
		["中键   /   空格","中键拖动镜头，空格回主控。小地图左键查看，右键指挥选区前往。"],
		["F1 – F5   /   R","切换模式或按 R 重开会清空本局。M 开关音效。"],
	]
	for i in rows.size():
		var y := 143+i*31
		draw_rect(Rect2(209,y-16,862,1),WASH)
		_label(rows[i][0],306,y,15,MINT,true)
		_label(rows[i][1],720,y,15,IVORY)
	_button(RESUME,"返回战场    Esc",true,true)


func _result(b) -> void:
	if b.mode != "defense":
		super(b)
		return
	var won: bool = b.phase == "won"
	var alive := 0
	for h in b.party:
		if h.hp > 0: alive += 1
	draw_rect(Rect2(0,64,1280,656),Color("020c17ba"))
	_plate(Rect2(213,82,854,507),SLATE,BRASS,8)
	_label("守住据点 · 领主已击败" if won else b.loss_reason,640,119,25,GOLD if won else RED,true)
	_label("战斗用时 %s      存活 %d / 3      据点耐久 %d / %d      第 %d 波" % [
		_time(b),alive,ceili(maxf(0,b.base_hp)),b.BASE_HP,b.wave],640,161,17,IVORY)
	var objectives := [b.near_cleared,b.far_cleared,b.boss_dead]
	for i in 3:
		var title: String = ["近营","远营","裂地领主"][i]
		_label(title+("   已完成" if objectives[i] else "   未完成"),412+228*i,195,16,MINT if objectives[i] else MIST,true)
	var xs := [343,475,568,679,798,947]
	var headers := ["队员","状态","阵亡","用药 / 余量","伤害","承伤"]
	for j in headers.size(): _label(headers[j],xs[j],232,15,MIST)
	for h in b.party:
		var y: int = 265+h.party_index*37
		draw_rect(Rect2(244,y-17,792,34),WASH if h.party_index%2==0 else INK)
		draw_texture_rect(h.build.portrait_override(),Rect2(269,y-15,30,30),false)
		var fields := [h.name,"存活" if h.hp > 0 else "阵亡",str(h.deaths),"%d / %d" % [h.potions_used,h.potions],str(roundi(h.dealt)),str(roundi(h.taken))]
		for j in fields.size(): _label(fields[j],xs[j],y,16,RED if j==1 and h.hp<=0 else IVORY)
	var e = b.economy
	_label("补给 %d 次    复活 %d 次    共花费 %d 金        队伍剩余 %d 金" % [
		e.rests-e.revives,e.revives,e.rests*e.REST_PRICE,e.gold],640,383,16,GOLD,true)
	if e.acquired.is_empty():
		_label("本局未合成主动装备",640,451,16,MIST)
	for i in e.acquired.size():
		var entry: Dictionary = e.acquired[i]
		var seconds := floori(entry.at)
		var y: int = 426+40*i
		draw_texture_rect(Items.icon(entry.id),Rect2(331,y-15,30,30),false)
		_label("%02d:%02d    %s  获得  %s      支付 %d 金      使用 %d 次" % [
			floori(seconds/60.0),seconds%60,b.party[entry.owner].name,Items.title(entry.id),entry.price,entry.uses],663,y,16,IVORY)
	_button(RETRY,"再试一次    R",true,true)
