extends "res://scenes/rpg/survival/hud.gd"
## All overlays use the same hit boxes for rendering and for input.
const BEGIN := Rect2(104,469,324,56)
const PRESET := Rect2(91,421,169,34)
const ALT := Rect2(270,421,171,34)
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
			if PRESET.has_point(p): return ["roster"]
			if ALT.has_point(p) and game.unlocked and 0 in b.roster: return ["seal"]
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
	_trim(Vector2(266,122),304)
	_plate(Rect2(159,104,214,36),SLATE,SLATE)
	_label("DOTA 6.83d  ·  小队生存",266,122,16,GOLD,true)
	_label("无 尽 追 猎",266,165,36,IVORY,true)
	_label("人数",114,221,16,IVORY,true)
	var count: int = b.party.size()
	for i in b.MAX_MEMBERS:
		_button(_size_button(i),str(i+1),true,i==count-1)
	var hint := "点头像或按 F1 – F%d 换人    ·    可重复选择" % count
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
		var skill: Dictionary = h.build.skill_rows[id]
		draw_texture_rect(skill.icon,badge.grow(-1),false)
		var caption: String = _short_name(h)
		var ability: String = "三段影压" if id==Book.RAZE else skill.name
		if b.rogue and count<=3:
			_label(h.name,x,319,15,GOLD if over else MINT,true)
			_label(ability,x,338,13,IVORY)
		else:
			if count<=3: caption += " · "+ability
			_label(caption,x,326,14,GOLD if over else MINT,true)
		if over:
			hint = "F%d %s   ·   攻击 %s   ·   射程 %d   ·   %s" % [i+1,h.name,h.build.attack_text(),h.build.stats.range,ability]
			if b.rogue: hint = "F%d  %s   ·   %s  ·  %d 法力" % [i+1,h.name,ability,skill.cost[0]]
	_label(hint,266,360 if b.rogue else 354,14,GOLD)
	_label("30 招随机搭配   ·   五营升六   ·   大招三选一" if b.rogue else "清营选技，开箱配装，逃过一轮又一轮追猎。",266,381,15,IVORY)
	_label("03:00  影魔    ·    06:00  火女    ·    此后轮换",266,403,15,AMBER,true)
	var next: Array = game.next_preset()
	_button(PRESET,"F8  "+("斧王与火枪" if next==b.ROGUE else ("影魔与火女" if next==b.EXPEDITION else "烬林三职业")))
	if game.unlocked and 0 in b.roster:
		_button(ALT,"Tab  术士 · "+("烬光阵" if game.seal else "炎潮"))
	else:
		_label("右键下令  ·  空格时停",356,438,15,MIST)
	_primary(BEGIN,"出发     Enter")
	_label("最佳生存   "+(_duration(game.best) if game.best>0 else "尚无记录"),266,548,13,GOLD)


func _skill_row(id: int) -> Dictionary:
	# Woodland mage variants share a learning group with Lina. Use the
	# actual recipient's icon, cast details and name once one is indicated.
	var b = game.battle
	if game.panel=="draft":
		if game.learner>=0: return b.party[game.learner].build.skill_rows[id]
		if game.chosen==id:
			for h in b.party:
				if _hover(_recipient(h.party_index)): return h.build.skill_rows[id]
		for h in b.party:
			if h.hp>0 and h.build.profile.style=="opening": return h.build.skill_rows[id]
		for h in b.party:
			if h.hp>0 and h.build.known.has(id): return h.build.skill_rows[id]
	return b.loadout.skill_rows[id]


func _tint(id: int) -> Color:
	if _skill_row(id).get("ultimate",false): return GOLD
	return PLUM if _skill_row(id).target=="passive" else MAGIC


func _ability_icon(id: int, p: Vector2, side: int) -> void:
	var r := Rect2(p-Vector2.ONE*(side*0.5),Vector2.ONE*side)
	_plate(r.grow(4),INK,_tint(id))
	draw_texture_rect(_skill_row(id).icon,r,false)


func _skill_info(id: int, rank: int) -> String:
	var s: Dictionary = _skill_row(id)
	var i := maxi(0,rank-1)
	if id==R.SHRAPNEL: return "每秒 %d 伤害   ·   50 法力   ·   3 发" % s.power[i]
	if id>=R.CALL:
		var unit: String = ["秒嘲讽","伤害","护甲","距离","伤害","伤害","射程","攻速 / 层",
			"个目标","伤害","% 当前生命","% 增伤","伤害","次弹跳","伤害","伤害",
			"点 / 秒","% 生命 / 秒","回蓝 / 秒","秒保护","只狼","攻速","攻速","伤害 / 秒",
			"斩杀线","伤害","秒眩晕","生命","秒保护","攻速"][id-R.CALL]
		if s.target=="passive": return "%s  %s" % [" / ".join(s.power.map(func(v): return str(v))),unit]
		return "%s %s   ·   %d 法力   ·   %s 秒" % [s.power[i],unit,s.cost[i],s.cd[i]]
	if s.target=="passive":
		var unit := "%" if id in [Book.AMBUSH,Book.SPLASH,Book.GRIT,Book.SIPHON] else ""
		return "各级数值   "+" / ".join(s.power.map(func(v): return str(v)+unit))
	return "Lv.%d    ·    %d 法力    ·    %s 秒冷却" % [i+1,s.cost[i],s.cd[i]]


func _draft(b) -> void:
	_frame(Rect2(130,61,1020,598))
	var g = b.growth
	var caption := "选择一张牌，再指定一名学习者" if game.chosen<0 else "点选下方队员确认学习    ·    可先改选其他牌"
	var ultimate: bool = b.rogue and g.pending.front() in R.ULT_LEVELS
	var title := "大招三选一" if ultimate else "小队升级"
	if ultimate and game.chosen<0: caption = "收割、团控、团队增益各一招    ·    任意存活队员均可学习"
	_heading("%s    Lv.%d" % [title,g.pending.front()],caption,106)
	var equipped: Dictionary = g.equipped_skills(b.party) if b.rogue else {}
	var combo := ""
	for i in g.choices.size():
		var id: int = g.choices[i]
		var entry: Dictionary = _skill_row(id)
		var r := _card(i)
		var x := r.get_center().x
		var active: bool = id == game.chosen
		var color := _tint(id)
		var over := r.has_point(game.cursor)
		var edge := GOLD if active or over else RIM
		if b.rogue and over and not active: edge = MINT
		_plate(r,Color("293d39") if active else (WASH if over else INK),edge,7)
		draw_rect(Rect2(x-88,r.position.y,176,3),color)
		if active and b.rogue:
			_plate(Rect2(r.end.x-70,r.position.y+12,54,28),GOLD,BRASS)
			_label("已选",r.end.x-43,197,14,INK,true)
		_plate(Rect2(r.position+Vector2(14,12),Vector2(28,28)),SLATE,RIM)
		_label(str(i+1),r.position.x+28,197,15,GOLD,true)
		_ability_icon(id,Vector2(x,228),62)
		_label(entry.get("group_name",entry.name),x,287,23,IVORY,true)
		var category: String = NAMES_BY_TYPE.get(entry.target,"主动")
		if entry.get("ultimate",false): category = "终极  ·  "+category
		if b.rogue:
			category = entry.school+"  ·  "+NAMES_BY_TYPE[entry.target]
			if id in equipped: category += "  ·  可升阶" if b.party.any(func(h): return g.rank_after(h,id)>1) else ""
			if active or over or combo.is_empty():
				var hint := R.combo(id,equipped)
				if not hint.is_empty(): combo = entry.name+"    "+hint
		if id in Book.SHADOW_GROUPS: category = "影魔  ·  "+category
		elif id in Book.MAGE_GROUPS and entry.icon!=Book.ALL[id].icon: category = "火女  ·  "+category
		_label(category,x,316,15,color,true)
		_wrap(entry.get("learning",entry.desc),x,344 if b.rogue else 348,264,15 if b.rogue else 16,MIST,4 if b.rogue else 3)
		var rank := 1
		if b.rogue:
			for h in b.party: rank = maxi(rank,g.rank_after(h,id))
		if active:
			for h in b.party:
				if _hover(_recipient(h.party_index)): rank = maxi(1,g.rank_after(h,id))
		_label(_skill_info(id,rank),x,431,14,color)
	if game.chosen<0:
		if b.rogue:
			if combo.is_empty(): combo = "大招可在 11、16 级升阶，也能分给其他队员。" if ultimate else "每人 4 个主动位、2 个被动位，换下的招式可在技能库找回。"
			_trim(Vector2(640,495),200)
			_label(combo,640,531,17,MINT,true)
		else: _trim(Vector2(640,531),200)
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
			var mana: bool = b.rogue and rank>0 and _skill_row(id).target!="passive"
			if mana:
				var cost: int = _skill_row(id).cost[rank-1]
				var center: float = x-33 if b.party.size()>3 else x
				var budget := "消耗 %d 法力" % cost if h.mp>=cost else "还缺 %d 法力" % ceili(cost-h.mp)
				_label(budget,center,551,13,MAGIC if h.mp>=cost else AMBER)
			if b.party.size()>3:
				_face(h,Rect2(x-88,484,36,36))
				_label("%d  %s" % [i+1,_short_name(h)],x-11,503,16,IVORY if rank else MIST,true)
				_label(text.replace("  ·  "," "),x-33,530 if mana else 541,14,MINT if rank else RED,true)
				continue
			_face(h,Rect2(r.position+Vector2(11,13),Vector2(62,62)))
			_label("%d   %s" % [i+1,h.name],x,503,18,IVORY if rank else MIST,true)
			_label(text,x,528 if mana else 536,16,MINT if rank else RED,true)
		var line := "按队员编号确认学习者    ·    右键或 Esc 取消选中"
		if b.rogue and not R.combo(id,equipped).is_empty(): line = R.combo(id,equipped)+"    ·    右键或 Esc 取消选中"
		if id==Book.RAZE: line = "新学先装近影压，脱战按 K 装中、远段    ·    已装备的影压同步升级"
		elif id in Book.MAGE_GROUPS and 0 in b.roster: line = "术士使用烬林版本。移到队员头像上查看技能，点选确认学习。"
		_label(line,640,595,16,GOLD)
	if g.pending.size()>1: _label("本次升级还可选 %d 次" % g.pending.size(),640,627,14,MIST)


func _replacement(b) -> void:
	var id: int = game.chosen
	var h: Dictionary = b.party[game.learner]
	var slots: Array = b.growth.sockets(id)
	_frame(Rect2(133,111,1014,505))
	_heading("替换一个技能",h.name+"的技能槽已满。被换下的技能仍保留在技能库中。",163)
	_ability_icon(id,Vector2(640,267),74)
	_label(h.build.skill_rows[id].name,640,335,25,IVORY,true)
	_wrap(h.build.skill_rows[id].desc,640,373,610,17,MIST,2)
	for i in slots.size():
		var r := _replace(i,slots.size())
		var old: int = h.build.slots[slots[i]]
		_plate(r,WASH,GOLD if r.has_point(game.cursor) else RIM)
		_ability_icon(old,r.position+Vector2(38,40),44)
		_label("%d   换下 %s" % [i+1,_ability_key(slots[i])],r.get_center().x+30,477,15,MIST)
		_label(h.build.skill_rows[old].name,r.get_center().x+30,507,18,IVORY,true)
	_button(BACK,"返回原牌面  Esc")


func _library(b) -> void:
	_frame(Rect2(153,65,974,583))
	_label("小队技能库",270,115,26,IVORY,true)
	_label("每人四个主动位、两个被动位",606,115,16,MIST)
	_button(CLOSE_BOOK,"返回  K")
	for i in b.party.size():
		var h: Dictionary = b.party[i]
		_button(_reader(i),"%d  %s" % [i+1,_short_name(h) if b.party.size()>3 else h.name],h.hp>0,h.id==b.hero.id)
	var l = b.loadout
	var known: Array = l.library_actions()
	var preview: int = game.chosen if game.chosen>=0 else known.front()
	for i in known.size():
		var id: int = known[i]
		var r := _book(i)
		if r.has_point(game.cursor): preview = id
		_plate(r,INK,GOLD if game.chosen==id or _hover(r) else RIM)
		draw_texture_rect(l.skill_rows[id].icon,r.grow(-5),false)
		if id in l.slots: _gem(r.end-Vector2(8,8),6,MINT)
	for i in 6:
		var id: int = l.slots[i]
		var r := _holder(i)
		var p := r.get_center()
		var valid: bool = not b.in_combat and game.chosen>=0 and l.fits_slot(game.chosen,i)
		_plate(r,WASH if valid else INK,GOLD if valid and _hover(r) else (MINT if valid else RIM))
		if id>=0:
			draw_texture_rect(l.skill_rows[id].icon,Rect2(p-Vector2(18,31),Vector2(36,36)),false)
			if _hover(r): preview = id
		_label(_ability_key(i),p.x-42,p.y-25,14,GOLD,true)
		_label(l.skill_rows[id].name if id>=0 else "空槽",p.x,p.y+23,14,IVORY if id>=0 else RIM)
	_plate(Rect2(760,155,323,264),INK,RIM)
	var row: Dictionary = l.skill_rows[preview]
	var rank: int = l.learned_rank(preview)
	_ability_icon(preview,Vector2(921,201),48)
	_label(row.name+"   Lv.%d" % rank,921,257,20,_tint(preview),true)
	_wrap(row.desc,921,293,287,16,IVORY,4)
	_label(_skill_info(preview,rank),921,393,14,MIST)
	_trim(Vector2(640,440),355)
	_label("正在交战，脱战后可换槽" if b.in_combat else "先选上方技能，再点下方槽位。绿色菱形表示已装配。",640,591,17,RED if b.in_combat else MIST)


func _manual(b) -> void:
	_frame(Rect2(183,79,914,563))
	_heading("战斗已暂停","03:00 影魔，06:00 火女，此后轮换。提前 12 秒预警，清完一队可救一人。",130)
	var lines := [
		["右键  /  A 再左键","移动或集火  /  沿途迎敌或锁定"],
		["框选  /  Ctrl A","框选或全选，双击选同屏同类"],
		["Tab  /  F1 – F6","组内轮换  /  单按选人，双按回中"],
		["Ctrl 数字  /  数字","编队或召回，Shift 数字追加"],
		["空格或 P  /  Shift","时停或继续  /  追加指令"],
		["S  /  H","取消前摇  /  守位攻击，不追击"],
		[" ".join(game.bindings.names(0,4)),"主控施法，右键取消瞄准"],
		[" ".join(game.bindings.names(4,6)),"主控使用对应槽的装备"],
		["D  /  T  /  F","血药  /  蓝药  /  主控近取"],
		["B  /  G  /  K","背包  /  商店  /  技能库"],
		["中键  /  Home","拖图或边缘推屏  /  跟随主控"],
		["小地图","左键查看，右键指挥前往"]]
	if b.rogue: lines[6][1] = "点队友头像施法，双按给自己"
	for i in lines.size():
		var x := 221+433*floori(i/6.0)
		var y := 223+(i%6)*45
		_plate(Rect2(x,y-17,142,34),INK,RIM)
		_label(lines[i][0],x+71,y,14,GOLD,true)
		_label(lines[i][1],x+277,y,15,IVORY)
	_label("右键宝箱或物品走近拾取。右键拿起装备，左键点格换位、点队友递交、点地放下。",640,483,16,GOLD)
	_label("脱战重置技能冷却。L 快进赶路，预警时自动减速。全员回到火圈后按 J 休整、复活。",640,510,16,MINT)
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
		_label("%d   %s" % [i+1,_short_name(h) if b.party.size()>4 else h.name],p.x,p.y+28,17,IVORY,true)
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
				draw_texture_rect(h.build.skill_rows[id].icon,icon.grow(-2),false)
				_label(str(h.build.learned_rank(id)),icon.end.x+7,icon.end.y-9,13,GOLD,true)
			icon.position.y += 42
			_plate(icon,SLATE,RIM)
			if item>=0: draw_texture_rect(Items.icon(item),icon.grow(-2),false)
	var record := "新纪录！" if game.record_broken else "最佳生存"
	if game.save_failed: record = "未能保存"
	_label("%s  %s    ·    种子 %d" % [record,_duration(game.best),b.seed_used],640,516,19,GOLD,true)
	_primary(AGAIN,"再来一局    Enter")
	_label("已解锁  ·  烬林术士可用烬光阵开局" if game.newly_unlocked else "只保留最佳生存时间和已解锁的开局技能",640,635,15,MINT)


func _compact_report(h: Dictionary, i: int) -> void:
	var x := 172+474*(i%2)
	var y := 175+107*floori(i/2.0)
	_plate(Rect2(x,y,462,97),INK,RIM)
	_face(h,Rect2(x+10,y+17,62,62))
	_label("%d  %s  Lv.%d" % [i+1,_short_name(h),h.build.level],x+142,y+21,16,IVORY,true)
	_label("伤害  %d" % h.dealt,x+142,y+50,15,AMBER)
	_label("承伤  %d" % h.taken,x+142,y+75,15,MIST)
	for j in 6:
		var id: int = h.build.slots[j]
		var item: int = h.build.gear[j]
		var icon := Rect2(x+222+j*39,y+11,33,33)
		_plate(icon,SLATE,RIM)
		if id>=0:
			draw_texture_rect(h.build.skill_rows[id].icon,icon.grow(-1),false)
			draw_rect(Rect2(icon.end-Vector2(13,14),Vector2(14,15)),INK)
			_label(str(h.build.learned_rank(id)),icon.end.x-6,icon.end.y-7,12,GOLD,true)
		icon.position.y += 41
		_plate(icon,SLATE,RIM)
		if item>=0: draw_texture_rect(Items.icon(item),icon.grow(-1),false)
