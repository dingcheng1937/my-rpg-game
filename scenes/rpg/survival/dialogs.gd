extends "res://scenes/rpg/survival/hud.gd"
## All overlays use the same hit boxes for rendering and for input.
const BEGIN := Rect2(104,469,324,56)
const ALT := Rect2(98,415,336,42)
const CLOSE_BOOK := Rect2(963,90,120,40)
const BACK := Rect2(532,550,216,43)
const CONTINUE := Rect2(822,544,218,48)
const ABANDON := Rect2(242,544,154,48)
const SOUND := Rect2(406,544,189,48)
const BINDINGS := Rect2(605,544,207,48)
const AGAIN := Rect2(500,555,280,52)
const CANCEL := Rect2(439,406,183,43)
const ACCEPT := Rect2(658,406,183,43)


func _size_button(i: int) -> Rect2:
	return Rect2(146+46*i,205,41,33)


func _role_button(i: int) -> Rect2:
	var count: int = game.battle.party.size()
	var pitch := minf(120,floorf(378.0/count))
	return Rect2(266+pitch*(i-count/2.0)+2,250,pitch-4,88)


func _card(i: int) -> Rect2:
	return Rect2(165+323*i,171,304,285)


func _recipient(i: int) -> Rect2:
	var count: int = game.battle.party.size()
	var pitch := floorf(969.0/maxi(3,count))
	return Rect2(640+pitch*(i-count/2.0)+6,475,pitch-12,89)


func _replace(i: int, count: int) -> Rect2:
	return Rect2(640-120*count+i*240+8,453,224,80)


func _rescue(i: int) -> Rect2:
	var count: int = game.battle.party.size()
	var pitch := floorf(750.0/maxi(3,count))
	return Rect2(640+pitch*(i-count/2.0)+6,295,pitch-12,133)


func _reader(i: int) -> Rect2:
	var pitch := floorf(564.0/maxi(3,game.battle.party.size()))
	return Rect2(193+i*pitch,155,pitch-10,43)


func _book(i: int) -> Rect2:
	return Rect2(192+61*(i%9),221+61*floori(i/9.0),55,55)


func _holder(i: int) -> Rect2:
	return Rect2(270+i*126,463,112,83)


func action_at(p: Vector2) -> Array:
	var b = game.battle
	match game.panel:
		"": return super(p)
		"start":
			if BEGIN.has_point(p): return ["begin"]
			if ALT.has_point(p) and game.unlocked: return ["seal"]
			for i in b.MAX_MEMBERS:
				if _size_button(i).has_point(p): return ["size",i+1]
			for i in b.party.size():
				if _role_button(i).has_point(p): return ["role",i]
		"help":
			if CONTINUE.has_point(p): return ["back"]
			if ABANDON.has_point(p): return ["abandon"]
			if SOUND.has_point(p): return ["sound"]
			if BINDINGS.has_point(p): return ["bindings"]
		"bindings": return game.bindings.action_at(p)
		"abandon":
			if ACCEPT.has_point(p): return ["reset"]
			if CANCEL.has_point(p): return ["back"]
		"rest":
			if ACCEPT.has_point(p): return ["confirm_rest"]
			if CANCEL.has_point(p): return ["back"]
		"result":
			if AGAIN.has_point(p): return ["reset"]
		"rescue":
			for i in b.party.size():
				if _rescue(i).has_point(p): return ["rescue",i]
		"draft":
			if game.learner>=0:
				var slots: Array = b.growth.sockets(game.chosen)
				for i in slots.size():
					if _replace(i,slots.size()).has_point(p): return ["replace",slots[i]]
				if BACK.has_point(p): return ["back"]
			else:
				for i in b.growth.choices.size():
					if _card(i).has_point(p): return ["card",b.growth.choices[i]]
				if game.chosen>=0:
					for i in b.party.size():
						if _recipient(i).has_point(p): return ["learn",i]
		"library":
			if CLOSE_BOOK.has_point(p): return ["close"]
			for i in b.party.size():
				if _reader(i).has_point(p): return ["reader",i]
			var known: Array = b.loadout.library_actions()
			for i in known.size():
				if _book(i).has_point(p): return ["book",known[i]]
			for i in 6:
				if _holder(i).has_point(p): return ["slot",i]
	return []


func _draw() -> void:
	super()
	if not game or not game.battle or game.panel.is_empty(): return
	var b = game.battle
	if game.panel == "start":
		_start(b)
		return
	draw_rect(Rect2(0,0,1280,720),Color("031018bf"))
	match game.panel:
		"draft":
			if game.learner < 0: _draft(b)
			else: _replacement(b)
		"library": _library(b)
		"help": _manual(b)
		"bindings": game.bindings.draw(self)
		"abandon": _confirm_reset()
		"rest": _rest(b)
		"rescue": _revive(b)
		"result": _report(b)


func _frame(r: Rect2) -> void:
	_plate(Rect2(r.position+Vector2(0,7),r.size),Color("0510189e"),Color("0510189e"),9)
	_plate(r,INK,BRASS,9)
	_plate(r.grow(-6),SLATE,Color("66573a"),7)
	for x in [r.position.x+8,r.end.x-8]:
		for y in [r.position.y+8,r.end.y-8]:
			_gem(Vector2(x,y),5,GOLD)
			_gem(Vector2(x,y),3,INK)


func _heading(title: String, subtitle: String, y: int) -> void:
	for dx in [-225,225]: _trim(Vector2(640+dx,y),132)
	_label(title,640,y,28,IVORY,true)
	_label(subtitle,640,y+40,16,MIST)


func _primary(r: Rect2, caption: String) -> void:
	var hot := r.has_point(game.cursor)
	_plate(r,Color("edbc70") if hot else Color("cf9451"),GOLD if hot else BRASS,6)
	var p := r.get_center()
	draw_rect(Rect2(r.position+Vector2(6,1),Vector2(r.size.x-12,2)),GOLD)
	_label(caption,p.x,p.y,19,INK,true)
	for dx in [-1,1]:
		var mark := p+Vector2(dx*(r.size.x/2-20),0)
		_gem(mark,5,Color("8c5939"))
		_gem(mark,2,GOLD)


func _start(b) -> void:
	_frame(Rect2(56,86,420,490))
	_trim(Vector2(266,122),254)
	_plate(Rect2(188,104,156,36),SLATE,SLATE)
	_label("小队战术  ·  生存",266,122,16,GOLD,true)
	_label("无 尽 追 猎",266,165,36,IVORY,true)
	_label("人数",114,221,16,IVORY,true)
	var count: int = b.party.size()
	for i in b.MAX_MEMBERS:
		_button(_size_button(i),str(i+1),true,i==count-1)
	var hint := "点击头像或按对应 F 键切换职业"
	for i in count:
		var h: Dictionary = b.party[i]
		var r := _role_button(i)
		var x := r.get_center().x
		var side := minf(58,r.size.x-4)
		var face := Rect2(x-side/2,252,side,side)
		var over := r.has_point(game.cursor)
		_plate(face.grow(2),WASH if over else INK,GOLD if over else BRASS)
		_face(h,face.grow(-2))
		var id: int = h.build.slots[0]
		var badge := Rect2(face.end-Vector2(21,21),Vector2(23,23))
		draw_rect(badge,GOLD)
		draw_texture_rect(Book.ALL[id].icon,badge.grow(-1),false)
		var caption: String = h.name.right(2)
		if count<=3: caption += " · "+Book.ALL[id].name
		_label(caption,x,326,14,GOLD if over else MINT,true)
		if over: hint = "F%d  %s   ·   %s   ·   点击换职业" % [i+1,h.name,Book.ALL[id].name]
	_label(hint,266,353,14,GOLD)
	_label("清营赚钱，买装备，迎战追来的首领。",266,383,17,IVORY)
	_label("每三分钟来一队，全队阵亡时结算。",266,405,15,MIST)
	if game.unlocked and 0 in b.roster:
		_button(ALT,"Tab  术士开局  ·  "+("烬光阵" if game.seal else "炎潮")+"    切换")
	else:
		_label("右键下令    ·    P 暂停    ·    Esc 帮助",266,436,15,MIST)
	_primary(BEGIN,"出发     Enter")
	_label("最佳生存   "+(_duration(game.best) if game.best>0 else "尚无记录"),266,548,13,GOLD)


func _tint(id: int) -> Color:
	if Book.ALL[id].get("ultimate",false): return GOLD
	return PLUM if Book.ALL[id].target=="passive" else MAGIC


func _ability_icon(id: int, p: Vector2, side: int) -> void:
	var r := Rect2(p-Vector2.ONE*(side*0.5),Vector2.ONE*side)
	_plate(r.grow(4),INK,_tint(id))
	draw_texture_rect(Book.ALL[id].icon,r,false)


func _skill_info(id: int, rank: int) -> String:
	var s: Dictionary = Book.ALL[id]
	var i := maxi(0,rank-1)
	if s.target=="passive":
		var unit := "%" if id in [Book.AMBUSH,Book.SPLASH,Book.GRIT,Book.SIPHON] else ""
		return "各级数值   "+" / ".join(s.power.map(func(v): return str(v)+unit))
	return "Lv.%d    ·    %d 法力    ·    %s 秒冷却" % [i+1,s.cost[i],s.cd[i]]


func _draft(b) -> void:
	_frame(Rect2(130,61,1020,598))
	var g = b.growth
	var caption := "选择一张牌，再指定一名学习者" if game.chosen<0 else "点选下方队员确认学习    ·    可先改选其他牌"
	_heading("小队升级    Lv.%d" % g.pending.front(),caption,106)
	for i in g.choices.size():
		var id: int = g.choices[i]
		var entry: Dictionary = Book.ALL[id]
		var r := _card(i)
		var x := r.get_center().x
		var active: bool = id == game.chosen
		var color := _tint(id)
		var over := r.has_point(game.cursor)
		_plate(r,Color("293d39") if active else (WASH if over else INK),GOLD if active or over else RIM,7)
		draw_rect(Rect2(x-88,r.position.y,176,3),color)
		_plate(Rect2(r.position+Vector2(14,12),Vector2(28,28)),SLATE,RIM)
		_label(str(i+1),r.position.x+28,197,15,GOLD,true)
		_ability_icon(id,Vector2(x,228),62)
		_label(entry.name,x,287,23,IVORY,true)
		var category: String = NAMES_BY_TYPE.get(entry.target,"主动")
		if entry.get("ultimate",false): category = "终极  ·  "+category
		_label(category,x,316,15,color,true)
		_wrap(entry.desc,x,348,266,16,MIST)
		_label(_skill_info(id,1),x,431,14,color)
	if game.chosen<0:
		_trim(Vector2(640,531),200)
		_label("全队共享一次选择    ·    按 1 / 2 / 3 选牌",640,577,18,GOLD,true)
	else:
		var id: int = game.chosen
		for i in b.party.size():
			var h: Dictionary = b.party[i]
			var r := _recipient(i)
			var x := r.get_center().x+33
			var rank: int = g.rank_after(h,id)
			var text := "新学  ·  Lv.1" if rank==1 else "升级至 Lv.%d" % rank
			if rank<=0:
				var need: int = h.build.next_requirement(id)
				text = "阵亡" if h.hp<=0 else ("已满级" if not need else "需要队伍 Lv.%d" % need)
			elif g.suggested(h,id)<0: text += "  ·  替换"
			_plate(r,WASH if rank else INK,GOLD if rank and r.has_point(game.cursor) else RIM)
			if b.party.size()>3:
				_face(h,Rect2(x-88,484,36,36))
				_label("%d  %s" % [i+1,h.name.right(2)],x-11,503,16,IVORY if rank else MIST,true)
				_label(text.replace("  ·  "," "),x-33,541,14,MINT if rank else RED,true)
				continue
			_face(h,Rect2(r.position+Vector2(11,13),Vector2(62,62)))
			_label("%d   %s" % [i+1,h.name],x,503,18,IVORY if rank else MIST,true)
			_label(text,x,536,16,MINT if rank else RED,true)
		_label("按队员编号确认学习者    ·    右键或 Esc 取消选中",640,595,16,GOLD)
	if g.pending.size()>1: _label("本次升级还可选 %d 次" % g.pending.size(),640,627,14,MIST)


func _replacement(b) -> void:
	var id: int = game.chosen
	var h: Dictionary = b.party[game.learner]
	var slots: Array = b.growth.sockets(id)
	_frame(Rect2(133,111,1014,505))
	_heading("替换一个技能",h.name+"的技能槽已满。被换下的技能仍保留在技能库中。",163)
	_ability_icon(id,Vector2(640,267),74)
	_label(Book.ALL[id].name,640,335,25,IVORY,true)
	_wrap(Book.ALL[id].desc,640,373,610,17,MIST,2)
	for i in slots.size():
		var r := _replace(i,slots.size())
		var old: int = h.build.slots[slots[i]]
		_plate(r,WASH,GOLD if r.has_point(game.cursor) else RIM)
		_ability_icon(old,r.position+Vector2(38,40),44)
		_label("%d   换下 %s" % [i+1,_ability_key(slots[i])],r.get_center().x+30,477,15,MIST)
		_label(Book.ALL[old].name,r.get_center().x+30,507,18,IVORY,true)
	_button(BACK,"返回原牌面  Esc")


func _library(b) -> void:
	_frame(Rect2(153,65,974,583))
	_label("小队技能库",270,115,26,IVORY,true)
	_label("每人四个主动位、两个被动位",606,115,16,MIST)
	_button(CLOSE_BOOK,"返回  K")
	for i in b.party.size():
		var h: Dictionary = b.party[i]
		_button(_reader(i),"%d  %s" % [i+1,h.name.right(2) if b.party.size()>3 else h.name],h.hp>0,h.id==b.hero.id)
	var l = b.loadout
	var known: Array = l.library_actions()
	var preview: int = game.chosen if game.chosen>=0 else known.front()
	for i in known.size():
		var id: int = known[i]
		var r := _book(i)
		if r.has_point(game.cursor): preview = id
		_plate(r,INK,GOLD if game.chosen==id or _hover(r) else RIM)
		draw_texture_rect(Book.ALL[id].icon,r.grow(-5),false)
		if l.equipped(id): _gem(r.end-Vector2(8,8),6,MINT)
	for i in 6:
		var id: int = l.slots[i]
		var r := _holder(i)
		var p := r.get_center()
		var valid: bool = not b.in_combat and game.chosen>=0 and l.fits_slot(game.chosen,i)
		_plate(r,WASH if valid else INK,GOLD if valid and _hover(r) else (MINT if valid else RIM))
		if id>=0:
			draw_texture_rect(Book.ALL[id].icon,Rect2(p-Vector2(18,31),Vector2(36,36)),false)
			if _hover(r): preview = id
		_label(_ability_key(i),p.x-42,p.y-25,14,GOLD,true)
		_label(Book.ALL[id].name if id>=0 else "空槽",p.x,p.y+23,14,IVORY if id>=0 else RIM)
	_plate(Rect2(760,155,323,264),INK,RIM)
	var row: Dictionary = Book.ALL[preview]
	var rank: int = l.learned_rank(preview)
	_ability_icon(preview,Vector2(921,201),48)
	_label(row.name+"   Lv.%d" % rank,921,257,20,_tint(preview),true)
	_wrap(row.desc,921,293,287,16,IVORY,4)
	_label(_skill_info(preview,rank),921,393,14,MIST)
	_trim(Vector2(640,440),355)
	_label("正在交战，脱战后可换槽" if b.in_combat else "先选上方技能，再点下方槽位。绿色菱形表示已装配。",640,591,17,RED if b.in_combat else MIST)


func _manual(b) -> void:
	_frame(Rect2(183,79,914,563))
	_heading("战斗已暂停","清营升级、合成装备。每三分钟加入一队追兵，清完一队可救回一人。",130)
	var lines := [
		["右键  /  A 再左键","移动或集火  /  沿途迎敌或锁定"],
		["框选  /  Ctrl A","框选或全选，双击选同屏同类"],
		["Tab  /  F1 – F6","组内轮换  /  单按选人，双按回中"],
		["Ctrl 数字  /  数字","编队或召回，Shift 数字追加"],
		["P  /  Shift","暂停布令  /  追加指令"],
		["S  /  H","取消前摇  /  守位攻击，不追击"],
		[" ".join(game.bindings.names(0,4)),"主控施法，右键取消瞄准"],
		[" ".join(game.bindings.names(4,6)),"主控使用对应槽的装备"],
		["D  /  T  /  F","血药  /  蓝药  /  开箱"],
		["B  /  G  /  K","背包  /  商店  /  技能库"],
		["中键  /  空格","拖图或边缘推屏  /  跟随主控"],
		["小地图","左键查看，右键指挥前往"]]
	for i in lines.size():
		var x := 221+433*floori(i/6.0)
		var y := 223+(i%6)*45
		_plate(Rect2(x,y-17,142,34),INK,RIM)
		_label(lines[i][0],x+71,y,14,GOLD,true)
		_label(lines[i][1],x+277,y,15,IVORY)
	_label("脱战重置技能冷却。L 快进赶路，预警时自动减速。全员回到火圈后按 J 休整、复活。",640,501,16,MINT)
	_button(ABANDON,"放弃本局")
	_button(SOUND,"音效已关闭" if game._muted else "音效已开启")
	_button(BINDINGS,"键位与镜头")
	_primary(CONTINUE,"继续    Esc")
	_label("种子 %d     ·     最佳生存 %s" % [b.seed_used,_duration(game.best)],640,615,13,MIST)


func _rest(b) -> void:
	_frame(Rect2(330,191,620,294))
	_label("在篝火旁休整？",640,242,27,IVORY,true)
	var fallen: int = b.party.size()-b._living().size()
	_label("复活 %d 人，回满生命和法力，各类药剂补至两瓶。" % fallen,640,298,18,MINT)
	_label("清空英雄指令，保留装备、等级和营地进度。",640,334,16,MIST)
	_label("追兵出发时间不变   ·   还剩 "+_duration(maxi(0,ceili(b.next_boss_at-b.clock))),640,369,17,AMBER,true)
	_button(CANCEL,"返回    Esc")
	_primary(ACCEPT,"休整    Enter")


func _confirm_reset() -> void:
	_frame(Rect2(363,223,554,266))
	_label("放弃本局？",640,278,28,IVORY,true)
	_label("装备、等级和本局所学的技能会全部重置。",640,336,17,MIST)
	_label("主动放弃不会更新生存纪录。",640,367,16,RED)
	_button(CANCEL,"返回    Esc")
	_button(ACCEPT,"确认放弃",true,true)


func _revive(b) -> void:
	_frame(Rect2(229,134,822,413))
	_heading("救援队员","已消灭整支追兵。选择一名阵亡队员，半血回到%s身边。" % b.hero.name,204)
	for i in b.party.size():
		var h: Dictionary = b.party[i]
		var r := _rescue(i)
		var p := r.get_center()
		_plate(r,WASH if h.dead else INK,GOLD if h.dead else RIM)
		_face(h,Rect2(p-Vector2(33,55),Vector2(66,66)))
		_label("%d   %s" % [i+1,h.name.right(2) if b.party.size()>4 else h.name],p.x,p.y+28,17,IVORY,true)
		_label("救回" if h.dead else "存活",p.x,p.y+51,15,GOLD if h.dead else RIM,true)
	_label("点击队员或按对应数字    ·    可救援 %d 人" % b.rescues,640,478,16,MIST)


func _report(b) -> void:
	_frame(Rect2(135,50,1010,621))
	_heading("小队全灭","生存  %s      ·      斩杀 %d 名首领      ·      击杀 %d      ·      清剿 %d 队追兵" % [_time(b),b.boss_kills,b.kills,b.defeated_hunts],105)
	for i in b.party.size():
		var h: Dictionary = b.party[i]
		if b.party.size()>3:
			_compact_report(h,i)
			continue
		var y: int = 175+107*i+53*(3-b.party.size())
		_plate(Rect2(185,y,910,97),INK,RIM)
		_face(h,Rect2(199,y+11,75,75))
		_label(h.name,346,y+31,19,IVORY,true)
		_label("Lv.%d" % h.build.level,346,y+67,16,GOLD,true)
		_label("伤害  %d" % h.dealt,503,y+31,16,AMBER)
		_label("承伤  %d" % h.taken,503,y+65,16,MIST)
		_label("技能",646,y+27,15,MAGIC)
		_label("装备",646,y+69,15,MIST)
		for j in 6:
			var id: int = h.build.slots[j]
			var item: int = h.build.gear[j]
			var icon := Rect2(704+j*62,y+8,38,38)
			_plate(icon,SLATE,RIM)
			if id>=0:
				draw_texture_rect(Book.ALL[id].icon,icon.grow(-2),false)
				_label(str(h.build.learned_rank(id)),icon.end.x+7,icon.end.y-9,13,GOLD,true)
			icon.position.y += 42
			_plate(icon,SLATE,RIM)
			if item>=0: draw_texture_rect(Items.icon(item),icon.grow(-2),false)
	var record := "新纪录！" if game.record_broken else "最佳生存"
	if game.save_failed: record = "未能保存"
	_label("%s  %s    ·    种子 %d" % [record,_duration(game.best),b.seed_used],640,516,19,GOLD,true)
	_primary(AGAIN,"再来一局    Enter")
	_label("已解锁  ·  术士可用烬光阵开局" if game.newly_unlocked else "只保留最佳生存时间和已解锁的开局技能",640,635,15,MINT)


func _compact_report(h: Dictionary, i: int) -> void:
	var x := 172+474*(i%2)
	var y := 175+107*floori(i/2.0)
	_plate(Rect2(x,y,462,97),INK,RIM)
	_face(h,Rect2(x+10,y+17,62,62))
	_label("%d  %s  Lv.%d" % [i+1,h.name.right(2),h.build.level],x+142,y+21,16,IVORY,true)
	_label("伤害  %d" % h.dealt,x+142,y+50,15,AMBER)
	_label("承伤  %d" % h.taken,x+142,y+75,15,MIST)
	for j in 6:
		var id: int = h.build.slots[j]
		var item: int = h.build.gear[j]
		var icon := Rect2(x+222+j*39,y+11,33,33)
		_plate(icon,SLATE,RIM)
		if id>=0:
			draw_texture_rect(Book.ALL[id].icon,icon.grow(-1),false)
			draw_rect(Rect2(icon.end-Vector2(13,14),Vector2(14,15)),INK)
			_label(str(h.build.learned_rank(id)),icon.end.x-6,icon.end.y-7,12,GOLD,true)
		icon.position.y += 41
		_plate(icon,SLATE,RIM)
		if item>=0: draw_texture_rect(Items.icon(item),icon.grow(-1),false)
