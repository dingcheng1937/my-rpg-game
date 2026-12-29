extends "res://scenes/arena_trial/hud.gd"
## The strip, draft and library share the same book and socket numbering.
const Book = preload("res://scenes/hunt/skill_book.gd")
const SOCKET_NAMES := ["Q","W","E","R","被动 1","被动 2"]
const TARGET_LABELS := {"ground":"指定地点","direction":"指定方向","enemy":"指定敌人","self":"自身","passive":"被动"}
const PLATE := Color("0b1d28")


func _kind(id: int) -> String:
	var row: Dictionary = Book.ALL[id]
	if row.target == "passive": return "被动"
	return "大招" if row.get("ultimate",false) else "主动"


func _stat(id: int, rank: int) -> String:
	var amount := str(Book.ALL[id].power[rank-1])
	if id in [Book.SIPHON,Book.AMBUSH,Book.SPLASH,Book.GRIT]: amount += "%"
	return amount


func _amount(id: int, rank: int) -> String:
	var title: String = {
		Book.EMBERS:"每层攻速",Book.SIPHON:"普攻吸血",Book.BLOOM:"基础治疗",Book.BARRIER:"护盾",
		Book.HAIL:"每波伤害",Book.METEOR:"每轮伤害",Book.AMBUSH:"额外伤害",Book.SPLASH:"溅射",
		Book.FOCUS:"回复法力",Book.GRIT:"减伤",Book.REAP:"击杀回血",Book.ECHO:"额外伤害",
	}.get(id,"基础伤害")
	return title + "  " + _stat(id,rank)


func _details(id: int, rank: int) -> String:
	var row: Dictionary = Book.ALL[id]
	if row.target == "passive": return "被动   ·   " + _amount(id,rank)
	var cost: int = row.cost[rank-1]
	var slot: int = l.slots.find(id)
	if slot in [0,1,2,3] and rank == l.known.get(id,0): cost = b.cost(slot)
	return "%s   ·   %d 法力   ·   %s 秒冷却" % [TARGET_LABELS[row.target],cost,str(float(row.cd[rank-1])).trim_suffix(".0")]


func _skill_bar() -> void:
	_button(Rect2(396,589,101,31),"技能库  K","library",false,14)
	var state := "快速施法" if game.quick_cast else "手动施法"
	if not b.queued_cast.is_empty(): state = "待施放 · " + b.abilities()[b.queued_cast.slot].name
	elif game.rest_left() > 0: state = "换装需脱战  %.1f 秒" % game.rest_left()
	elif b.phase == "fight": state = "可自由换装"
	_label(state,509,605,14,SUB,false,false,146)
	_label("被动技能",706,605,14,TEAL,true,true)
	draw_rect(Rect2(643,624,1,81),HAIR)
	for i in 6:
		var x := 396+i*61+(14 if i>=4 else 0)
		var id: int = l.slots[i]
		var r := Rect2(x,624,55,57)
		var over := _hit(r,"skill",i)
		var edge := TEAL if i>=4 else GOLD
		var selected: bool = game.aim_slot == i
		_panel(r,INNER if over else INK,TEAL if over or selected else (HAIR if id<0 else (TRIM if i<4 else Color("438878"))))
		if id >= 0:
			var row: Dictionary = Book.ALL[id]
			var rank: int = l.known[id]
			_icon(row.icon,x+5,629,45)
			if i<4 and b.hero.cd[i] > 0:
				draw_rect(r.grow(-4),Color("06101ecb"))
				_label(str(ceili(b.hero.cd[i])),x+28,652,19,PAPER,true,true)
			elif i<4 and b.hero.mp < b.cost(i): draw_rect(r.grow(-4),Color("173e7880"))
			for j in row.power.size():
				draw_rect(Rect2(x+6+j*11,674,9,4),edge if rank>j else HAIR)
			var name_text: String = row.name
			if id == Book.VOLLEY: name_text += " " + str(b.hero.get("plumes",0))
			if id == Book.EMBERS: name_text += " " + str(b.hero.stacks)
			_label(name_text,x+27,698,14,TEXT,true,false,58)
			if over:
				var extra := "" if i>=4 else ("  ·  " + _amount(id,rank))
				_tip = [row.name + "   Lv.%d"%rank + extra,_details(id,rank),row.desc]
		else:
			_gem(r.get_center(),7,HAIR)
			_gem(r.get_center(),4,INK)
			_label("空位" if i<4 else SOCKET_NAMES[i],x+27,698,13,SUB,true)
			if over: _tip = ["空" + ("主动技能位" if i<4 else "被动技能位"),"点击或按 K 打开技能库","升级时从三项中选择新技能或强化已装备的技能。"]
		if i<4:
			draw_rect(Rect2(x-1,621,19,20),INK)
			_label(SOCKET_NAMES[i],x+8,630,14,PAPER,true,true)


func _draft_cards() -> void:
	_label("选择技能",640,117,32,PAPER,true,true)
	var more := "    ·    还有 %d 次选择" % (l.pending_levels.size()-1) if l.pending_levels.size()>1 else ""
	_label("升至 Lv.%d    ·    战斗已暂停%s" % [l.pending_levels[0],more],640,157,16,GOLD,true)
	for i: int in l.choices.size():
		var id: int = l.choices[i]
		var row: Dictionary = Book.ALL[id]
		var rank: int = l.known.get(id,0)+1
		var x := 158 + 328*i
		var box := Rect2(x,193,308,348)
		var over := _hit(box,"choose",i)
		var tint := GOLD if rank > 1 else (TEAL if row.target=="passive" else SKY)
		var cx := x+154
		_panel(box,Color("1c3742") if over else PANEL,PAPER if over else tint)
		_cut(Rect2(x+17,210,30,28),tint)
		_label(str(i+1),x+32,224,17,INK,true,true)
		_label(("强化" if rank>1 else "新技能") + "   ·   " + _kind(id),cx,224,15,tint,true,true)
		_gem(Vector2(cx,291),49,Color(tint,0.16))
		_panel(Rect2(cx-36,255,72,72),INK,tint)
		_icon(row.icon,cx-30,261,60)
		_label(row.name+"   Lv.%d"%rank,cx,354,22,PAPER,true,true,264)
		_label(_details(id,rank),cx,384,14,SUB,true,false,263)
		draw_rect(Rect2(x+23,404,262,1),HAIR)
		var y := 430
		for line in _wrap(row.desc,260,15):
			_label(line,x+24,y,15,TEXT)
			y+=22
		var line_text := _amount(id,rank)
		if rank>1: line_text = _amount(id,rank-1) + "  →  " + _stat(id,rank)
		_cut(Rect2(x+19,489,270,35),tint if over else INK)
		_label(line_text,cx,506,16,INK if over else tint,true,true,255)
	_label("按 1 / 2 / 3 或点击卡片选择    ·    新技能可立即装配，也可留在本局技能库",640,568,16,TEXT,true)


func _socket(i: int, x: int, y: int) -> void:
	var rect := Rect2(x,y,150,68)
	var id: int = l.slots[i]
	var selected: int = game.selected_skill
	var can_change: bool = game.screen == "equip_pick" or game.rest_left()<=0
	var valid: bool = can_change and selected>=0 and l.fits_slot(selected,i) and selected!=id
	var over := _hit(rect,"put_skill",i)
	var tint := TEAL if i>=4 else GOLD
	_panel(rect,INNER if over else INK,tint if valid or over else HAIR)
	if id>=0: _icon(Book.ALL[id].icon,x+10,y+13,42)
	else: _gem(Vector2(x+30,y+34),6,HAIR)
	_label(SOCKET_NAMES[i],x+61,y+20,14,tint,false,true)
	_label("空位" if id<0 else Book.ALL[id].name,x+61,y+45,15,TEXT,false,false,83)


func _equip_pick() -> void:
	var id: int = game.selected_skill
	var row: Dictionary = Book.ALL[id]
	var passive: bool = row.target == "passive"
	_panel(Rect2(273,148,734,424),PLATE,TRIM)
	_icon(row.icon,607,182,66)
	_label("学会了「%s」" % row.name,640,275,25,PAPER,true,true)
	var prompt := "按 1、2 选择被动位" if passive else "按 Q、W、E、R 选择主动位"
	_label(prompt+"，或点击下方位置。换下的技能会保留等级。",640,314,15,SUB,true)
	for i in (2 if passive else 4):
		_socket(i+4 if passive else i,(481 if passive else 313)+168*i,353)
	_button(Rect2(500,465,280,54),"先收入技能库    Esc","store",false,17)


func _skill_library() -> void:
	_panel(Rect2(102,61,1076,598),PLATE,TRIM)
	_label("本局技能库",143,112,26,PAPER,false,true)
	_label("已学  %d / %d" % [l.known.size(),Book.ALL.size()],310,114,16,GOLD)
	var locked: bool = game.rest_left()>0
	var hint := "选择技能，再点击下方位置装配。右键点击已装技能可卸下。"
	if locked: hint = "战斗已暂停  ·  返回战场后还需 %.1f 秒无伤害才能换装" % game.rest_left()
	elif game.selected_skill>=0:
		var id: int = game.selected_skill
		hint = "已选「%s」  ·  %s" % [Book.ALL[id].name,"按 1、2 或点击被动位" if Book.ALL[id].target=="passive" else "按 Q、W、E、R 或点击主动位"]
	_label(hint,462,113,15,RED if locked else SUB,false,false,521)
	_button(Rect2(994,89,145,45),"返回   K / Esc","close_book",false,15)
	draw_rect(Rect2(143,153,993,1),HAIR)
	var selected: int = game.selected_skill
	var preview := selected
	var index := 0
	for id: int in l.known:
		var x := 143 + 132 * (index%5)
		var y := 175 + 64 * (index/5)
		var r := Rect2(x,y,126,58)
		var over := _hit(r,"select_skill",id)
		var row: Dictionary = Book.ALL[id]
		var slot: int = l.slots.find(id)
		var tint := TEAL if row.target=="passive" else GOLD
		_panel(r,INNER if over or selected==id else INK,tint if selected==id or over else HAIR)
		_icon(row.icon,x+9,y+10,37)
		_label(row.name,x+52,y+18,14,TEXT,false,true,67)
		var note: String = SOCKET_NAMES[slot] if slot >= 0 else _kind(id)
		_label("%s · %d级" % [note,l.known[id]],x+52,y+40,13,tint if slot>=0 else SUB,false,false,68)
		if over and selected<0: preview = id
		index += 1
	if preview < 0: preview = l.known.keys()[0]
	_ability_info(preview,locked)
	draw_rect(Rect2(143,510,993,1),HAIR)
	_label("主动技能",143,539,15,GOLD,false,true)
	_label("被动技能",829,539,15,TEAL,false,true)
	for i in 6: _socket(i,143+i*162+(38 if i>=4 else 0),564)


func _ability_info(id: int, locked: bool) -> void:
	var row: Dictionary = Book.ALL[id]
	var rank: int = l.known[id]
	_panel(Rect2(818,175,320,314),PANEL,HAIR)
	_icon(row.icon,841,201,48)
	_label(row.name+"   Lv.%d"%rank,906,215,19,PAPER,false,true,217)
	_label(_kind(id) + "   ·   " + _amount(id,rank),906,239,14,GOLD,false,false,217)
	_label(_details(id,rank),841,277,14,TEAL,false,false,274)
	var y := 314
	for line in _wrap(row.desc,274,15):
		_label(line,841,y,15,TEXT)
		y+=22
	var gate: int = l.next_requirement(id)
	var next := "已满级"
	if gate>0:
		next = "下一级需要英雄达到 %d 级" % gate if l.level < gate else ("下一级  ·  " + _amount(id,rank+1))
	_label(next,841,396,14,SUB)
	if id == game.selected_skill and id in l.slots and not locked:
		_button(Rect2(841,427,274,41),"卸下技能   Del","remove_skill",false,15)
	else:
		_label("脱战后可换装" if locked else ("已装配" if id in l.slots else "未装配"),841,446,15,SUB)

