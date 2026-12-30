extends "res://scenes/team_battle/camp.gd"
const Report = preload("res://scenes/team_battle/report.gd")
const PLAN := {"camp":Rect2(749,581,138,44),"arrange":Rect2(749,642,138,44),
	"reset":Rect2(898,581,116,105),"go":Rect2(1036,587,206,91)}
const END := {"camp":Rect2(744,650,136,48),"back":Rect2(891,650,128,48),"go":Rect2(1036,644,208,60),
	"choose":Rect2(744,578,275,47)}
const GUIDE_CLOSE := Rect2(504,602,272,50)
const WARNING := Rect2(530,76,220,34)

func button_at(p: Vector2) -> String:
	if game.help_open: return "help" if GUIDE_CLOSE.has_point(p) else ""
	for key in TOP:
		if key == "speed" and game.phase in ["choose","camp"]: continue
		if TOP[key].has_point(p): return key
	if game.phase in ["choose","camp"]: return menu_hit(p)
	if game.phase in ["fight","edit"] and WARNING.has_point(p):
		if not game.offscreen_ally().is_empty() or not game.most_urgent().is_empty(): return "alert"
	var arrow: String = game.board.scroll_button_at(p)
	if not arrow.is_empty(): return arrow
	if game.log_scroll > 0 and LATEST.has_point(p): return "latest"
	var box := PLAN if game.phase == "edit" else (END if game.phase == "result" else FIGHT)
	for key in box:
		if box[key].has_point(p): return key
	return ""

func _draw() -> void:
	_banner()
	match game.phase:
		"choose": _choose_page()
		"camp": _camp_page()
		"edit":
			_dock_line()
			_signal_panel()
			_plan_panel()
		"fight":
			_dock_line()
			_signal_panel()
			_play_controls()
			var u: Dictionary = game.board.inspected_unit()
			if game.drag_id >= 0: _drag_panel()
			elif not u.is_empty(): _inspect(u)
			else: _log()
		"result":
			_dock_line()
			_log()
			_result()
	if game.help_open: _help()

func _dock_line() -> void:
	draw_rect(Rect2(0,548,1280,172),BG)
	draw_rect(Rect2(0,548,1280,3),INK)
	draw_rect(Rect2(0,551,1280,2),BRASS)
	rule(Vector2(721,575),Vector2(721,697),RIM)

func _banner() -> void:
	draw_rect(Rect2(0,0,1280,62),BG)
	draw_rect(Rect2(0,59,1280,3),BRASS)
	var mark := Vector2(48,30)
	gem(mark,26,BRASS)
	gem(mark,24,Color("203643"))
	for side in [-1,1]:
		draw_set_transform(mark,side*0.77)
		draw_texture_rect(SWORD,Rect2(-8,-25,16,51),false)
	draw_set_transform(Vector2.ZERO)
	gem(mark,6,INK)
	gem(mark,4,GOLD)
	text("烬林",Vector2(87,29),25,GOLD,true)
	gem(Vector2(155,31),3,BRASS)
	text("领军演武",Vector2(169,30),23,PAPER,true)
	if game.phase in ["choose","camp"]:
		var stage := 0 if game.phase=="choose" else 1
		for i in 4:
			var x := 437+135*i
			var color := GOLD if i==stage else (TEAM[0] if i < stage else MUTED)
			gem(Vector2(x,30),7,color if i==stage else RIM)
			gem(Vector2(x,30),3,INK if i==stage else color)
			text(["选将","招募","布阵","对战"][i],Vector2(x+18,29),17,color,true)
			if i<3: draw_line(Vector2(x+69,30),Vector2(x+109,30),RIM,2)
	else:
		var state := "布阵" if game.phase == "edit" else ("暂停" if game.paused else "交战")
		if game.phase == "result": state = "战报"
		frame(Rect2(288,16,71,28),Color("183632"),Color("386659"))
		text(state,Vector2(324,30),15,GOLD if game.paused else TEAM[0],true,true)
		for side in 2:
			var x := 452 if side == 0 else 828
			var n: int = game.battle.alive(side)
			text("%s    %d / %d" % [Report.SIDES[side],n,game.army.limit],Vector2(x,21),17,TEAM[side],true,true)
			var bar := Rect2(x-69,41,138,5)
			draw_rect(bar,RIM)
			var length: float = roundf(bar.size.x*n/game.army.limit)
			if side == 0: bar.position.x += bar.size.x-length
			bar.size.x = length
			draw_rect(bar,TEAM[side])
		var status := "士兵 %d 级" % game.army.level if game.phase=="edit" else "战斗  %.2f 秒" % game.battle.elapsed()
		frame(Rect2(549,10,182,41),Color("1e2a32"),BRASS,10)
		text(status,Vector2(640,30),18,GOLD,true,true)
		_small(TOP.speed,"%s ×" % game.SPEEDS[game.speed],17,game.speed==0)
	_small(TOP.help,"战斗规则  ?",16)
	_small(TOP.sound,"")
	var p := TOP.sound.get_center()
	var c := MUTED if game.muted else GOLD
	draw_rect(Rect2(p.x-12,p.y-4,6,8),c)
	draw_colored_polygon(PackedVector2Array([p+Vector2(-7,-4),p+Vector2(-1,-10),p+Vector2(-1,10),p+Vector2(-7,4)]),c)
	if game.muted:
		draw_line(p+Vector2(3,-4),p+Vector2(12,4),c,2)
		draw_line(p+Vector2(3,4),p+Vector2(12,-4),c,2)
	else:
		for r in [6,11]: draw_arc(p,r,-0.9,0.9,10,c,2,true)

func _signal_panel() -> void:
	var u: Dictionary = game.offscreen_ally()
	var hidden := not u.is_empty()
	if not hidden:
		u = game.most_urgent()
		hidden = not u.is_empty() and u.row not in game.visible_rows
	var mid := WARNING.get_center()
	if game.drag_id >= 0 or (u.is_empty() and game.phase=="fight"):
		_field_status()
		return
	if u.is_empty():
		frame(WARNING,Color("112834ec"),Color("47726d"),8)
		text("开局 3 秒  ·  暂无阵亡",mid,15,TEAM[0],true,true)
		return
	var hit: Dictionary = game.battle.danger(u)
	var status: String = "危急" if hit.is_empty() else "致命"
	var msg := "%d 行   %s   %s" % [u.row+1,u.name,status]
	if WARNING.has_point(game.cursor): msg = "点击定位" + ("并暂停" if game.phase=="fight" else "") + "   ·   第 %d 行" % (u.row+1)
	frame(WARNING,Color("4f2825"),TEAM[1],8)
	text("!",mid-Vector2(94,0),18,GOLD,true,true)
	text(msg,mid,15,PAPER,true,true)
	if hidden: text("↑" if u.row < game.scroll else "↓",mid+Vector2(93,0),18,GOLD,true,true)

func _plan_panel() -> void:
	_small(PLAN.camp,"返回招募")
	_small(PLAN.arrange,"自动布阵")
	_small(PLAN.reset,"还原上局" if not game.current.is_empty() else "还原布阵",16)
	_primary(PLAN.go,"开始战斗")
	var unit: Dictionary = game.board.pointed()
	if not unit.is_empty() and game.chosen.is_empty():
		_inspect(unit)
	elif game.chosen != "":
		text("调整站位    "+game.book[game.chosen].name,Vector2(33,585),19,GOLD,true)
		text("点选或拖到我方另一名角色，前后排可以互换。",Vector2(33,632),17,PAPER)
		text("虚线位置可以补入。右键取消选择。",Vector2(33,676),16,MUTED)
	else:
		var urgent: Dictionary = game.most_urgent()
		text("开局推演",Vector2(34,583),19,GOLD,true)
		text("前 3 秒   ·   金冠为英雄   ·   敌方阵容锁定",Vector2(156,584),15,MUTED)
		if not urgent.is_empty():
			var h: Dictionary = game.battle.danger(urgent)
			var a: Dictionary = game.battle.units[h.actor]
			var path := "  ·  贯穿前后排" if h.path.size()>1 else ""
			text("%.2f 秒    %s的%s将击倒%s%s" % [h.time_us/1000000.0,a.name,h.skill,urgent.name,path],Vector2(34,628),18,TEAM[1],true)
		else: text("暂未发现致命来袭，悬停任意角色查看出手和受击。",Vector2(34,628),17,TEAM[0],true)
		text("拖动我方角色调整站位    ·    悬停看详情    ·    滚轮翻行    ·    右键撤下",Vector2(34,680),15,MUTED)
	if game.chosen!="" and game.cursor.y<545:
		game.actors.draw_face(self,game.chosen,Rect2(game.cursor+Vector2(13,8),Vector2(45,45)))
	if game.toast_time>0:
		frame(Rect2(456,483,368,42),INK,BRASS)
		text(game.toast,Vector2(640,504),17,GOLD,true,true)

func _fit(line: String, at: Vector2, pixels: int, width: float, color: Color, heavy := false, mid := false) -> void:
	var f := bold if heavy else regular
	while pixels > 12 and f.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x > width: pixels -= 1
	text(line,at,pixels,color,heavy,mid)

func _inspect(u: Dictionary) -> void:
	var side: Color = TEAM[u.team]
	var icon := Rect2(28,567,76,76)
	frame(icon,Color("1a2c37"),side.darkened(0.38))
	game.actors.draw_face(self,u.kind,icon.grow(-4))
	text(u.name,Vector2(120,579),19,side,true)
	text("%s  %s  ·  %d 级" % [Report.SIDES[u.team],game.Battle.position_label(u),u.level],Vector2(227,580),14,MUTED)
	var stat := "攻击 %s   护甲 %s   魔抗 %d%%   %.2f 秒" % [Data.number(u.dmg),Data.number(u.armor),roundi(100*u.resistance),u.period]
	_fit(stat,Vector2(397,580),14,308,MUTED)
	var hp := "生命  %s / %d" % [Data.number(u.hp),roundi(u.max_hp)]
	_fit(hp,Vector2(120,614),15,159,TEAM[1] if game.battle.critical(u) else PAPER,true)
	if u.max_mp>0:
		text("法力 %d / %d" % [floori(u.mp),u.max_mp],Vector2(284,614),14,Color("95ccff"))
	else: text("招募序号  %d" % u.serial,Vector2(284,614),14,MUTED)
	var status: String = "就绪"
	var cd: int = maxi(u.ready_us,0 if u.hero else game.battle.group_ready[u.team])
	if u.mp<u.cost: status = "法力不足"
	elif cd>game.battle.now_us:
		status = ("队伍" if cd>u.ready_us else "冷却")+" %.2fs" % ((cd-game.battle.now_us)/1000000.0)
	elif game.phase == "edit":
		status = "冷却 %ss" % Data.number(u.cooldown)
		if u.hero: status += "  耗蓝 %d" % u.cost
	draw_texture_rect(u.icon,Rect2(404,600,28,28),false)
	_fit("%s %s  ·  %s" % [u.skill,Data.number(u.power),status],Vector2(440,614),15,260,GOLD,true)
	var action: Dictionary = game.battle.next_action(u)
	var line := "预测窗口内没有出手机会"
	var incoming: Dictionary = game.battle.next_threat(u)
	var danger: Dictionary = game.battle.danger(u)
	if action.is_empty():
		if not danger.is_empty(): line = "预计在出手前阵亡"
	elif action.targets.is_empty(): line = "近战被己方前排挡住，将等待下次出手"
	else:
		var targets := PackedStringArray()
		for i in action.targets.size():
			var t: Dictionary = game.battle.units[action.targets[i]]
			var num := Data.number(absf(action.amounts[i]))
			var side_note := "（屏外）" if t.row not in game.visible_rows else ""
			targets.append(t.name+side_note+" "+("+" if action.type=="治疗" else "−")+num)
		var tag: String = action.skill if action.type=="治疗" else action.skill+"·"+action.type
		line = "%.2f 秒后  %s → %s" % [(action.time_us-game.battle.now_us)/1000000.0,tag,"、".join(targets)]
	var warn := "未来 3 秒尚无来袭"
	if not incoming.is_empty():
		var title: String = game.battle.units[incoming.actor].name+" "+incoming.skill
		if incoming.count>1: title = "%d 人同时攻击" % incoming.count
		warn = "%.2f 秒后  %s  −%s" % [(incoming.time_us-game.battle.now_us)/1000000.0,title,Data.number(incoming.damage)]
		if incoming.heal>0: warn += "  治疗 +"+Data.number(incoming.heal)
		if incoming.lethal: warn += "   ·   首击致命"
		elif not danger.is_empty(): warn += "   ·   %.2f 秒后阵亡" % ((danger.time_us-game.battle.now_us)/1000000.0)
		else: warn += "   ·   余 "+Data.number(incoming.hp)
	text("预计出手",Vector2(32,662),15,GOLD,true)
	_fit(line,Vector2(120,662),16,581,PAPER,true)
	text("预计来袭",Vector2(32,693),15,TEAM[1],true)
	_fit(warn,Vector2(120,693),16,581,MUTED if incoming.is_empty() else TEAM[1],true)

func _impact_text(hits: Array) -> String:
	if hits.is_empty(): return "两人均未受击"
	var lines := PackedStringArray()
	for h in hits:
		var hp := "余 "+Data.number(h.hp) if h.hp>0 else "阵亡"
		lines.append("%s −%s  %s" % [game.battle.units[h.id].name,Data.number(h.damage),hp])
	return "    ".join(lines)

func _drag_panel() -> void:
	super._drag_panel()
	if not game.swap_preview.is_empty() and not game.swap_preview.blocked.is_empty():
		var hint := "换后被前排挡住    "+"、".join(game.swap_preview.blocked)
		frame(Rect2(404,516,472,29),Color("482727"),TEAM[1])
		text(hint,Vector2(640,530),15,TEAM[1],true,true)

func _lines(report: Dictionary) -> Array:
	var survivors := []
	for side in 2:
		var names: Array = report.survivors[side]
		if not names.is_empty(): survivors.append(Report.SIDES[side]+"  "+"、".join(names))
	var times := "%.2f 秒   ·   %d 次行动   ·   换位 %d 次" % [report.time,report.actions,report.swaps]
	var people := "我方 %d 人  /  %s 生命      敌方 %d 人  /  %s 生命" % [report.alive[0],Data.number(report.hp[0]),report.alive[1],Data.number(report.hp[1])]
	var order := "无换位指令"
	if not report.orders.is_empty():
		var last: Dictionary = report.orders.back()
		order = "%.2f 秒  %s" % [last.time,last.log]
	return [times,people,"    ".join(survivors) if not survivors.is_empty() else "双方全灭",
			report.first,report.key_hit,order,"我方 %s   ·   敌方 %s" % [Data.number(report.heals[0]),Data.number(report.heals[1])]]

func _result() -> void:
	var cur: Dictionary = game.current
	var prev: Dictionary = game.previous
	var compare := not prev.is_empty()
	var tone: Color = GOLD if cur.winner==2 else TEAM[cur.winner]
	draw_rect(Rect2(0,62,1280,486),Color("05131d9d"))
	var outer := Rect2(68,84,1144,445)
	frame(outer.grow(4),INK,BRASS,14)
	frame(outer,Color("101f2afa"),tone.darkened(0.42),11)
	text(Report.TITLE[cur.winner],Vector2(103,126),30,tone,true)
	var difference := Report.changes(cur,prev,game.book)
	_fit(difference,Vector2(310,128),18,605,GOLD,true)
	text("%d 对 %d    ·    士兵 %d 级" % [game.army.limit,game.army.limit,game.army.level],Vector2(1065,129),17,MUTED,true,true)
	rule(Vector2(100,162),Vector2(1180,162),BRASS)
	var titles := ["战斗时间","存活与余血","幸存者","首次阵亡","关键一击","最后换位","有效治疗"]
	var now := _lines(cur)
	var old := _lines(prev) if compare else []
	text("战报对照",Vector2(104,191),17,MUTED,true)
	text("本局   #%d    %s" % [game.serial_number,Report.TITLE[cur.winner]],Vector2(461,191),18,tone,true,true)
	if compare:
		text("上局   #%d    %s" % [game.serial_number-1,Report.TITLE[prev.winner]],Vector2(942,191),18,PAPER,true,true)
	else:
		text("下一局建议",Vector2(942,191),18,GOLD,true,true)
	draw_line(Vector2(707,182),Vector2(707,496),RIM,1)
	for i in titles.size():
		var y := 229+i*42
		if i%2==0: draw_rect(Rect2(94,y-19,1092 if compare else 607,38),Color("ffffff09"))
		text(titles[i],Vector2(104,y),16,MUTED,true)
		var color := TEAM[0] if compare and now[i]!=old[i] else PAPER
		_fit(now[i],Vector2(462,y),16,462,color,true,true)
		if compare: _fit(old[i],Vector2(943,y),16,459,MUTED,false,true)
	if not compare:
		var info := ["原样再战，试一次战中换位。","返回布阵，只调两人的位置。","返回招募，只换一名士兵。"]
		for i in 3:
			var y := 259+i*58
			gem(Vector2(786,y),5,TEAM[0])
			text(info[i],Vector2(812,y),18,PAPER,true)
		text("保持同一敌阵，下一局就能对照战果。",Vector2(941,458),16,MUTED,false,true)
	_small(END.choose,"重新选将与挑战",17)
	_small(END.camp,"返回招募",16)
	_small(END.back,"调整布阵",16)
	text("敌阵保持不变",Vector2(1142,599),16,TEAM[0],true,true)
	_primary(END.go,"原样再战")

func _help() -> void:
	draw_rect(Rect2(0,0,1280,720),Color("040a12da"))
	frame(Rect2(218,44,844,631),BG,BRASS,15)
	text("领军演武  ·  战斗规则",Vector2(640,86),27,GOLD,true,true)
	rule(Vector2(258,119),Vector2(1022,119))
	var hints := [
		["选将","选 1 位英雄，招募 2 或 9 名士兵。敌军开战前可查看，重赛时锁定。"],
		["招募","兵种可重复。点击已招士兵再选兵种可原位替换，右键撤下。英雄始终在队。"],
		["数值","采用常规追猎的初始装备和普通兵属性。物理按护甲减伤，魔法按魔抗减伤。"],
		["布阵","拖动或依次点击两名友军调位。后排近战会被己方前排挡住。每列最多 5 人。"],
		["目标","同行先打前排再打后排。同行无人则攻最后有敌人的行。炎潮和穿林箭可贯穿。"],
		["施法","技能替代下一次普攻。士兵冷却 11 秒，全队士兵共用 3.2 秒施法间隔。"],
		["顺序","士兵同时就绪按招募顺序施法。治疗优先救生命比例最低且低于 85% 的其他队友。"],
		["预告","推演未来 3 秒。点顶部致命或危急提示定位，战中自动暂停。悬停看预计伤害。"],
		["换位","战中拖动友军即暂停，松手交换。右键或 Esc 取消。成功后全队冷却 6 战斗秒。"],
		["视野","滚轮或 ↑ ↓ 翻看四列。阵亡后同列补位，底部固定最后有人的一行。"],
		["胜负","同刻一起结算。英雄阵亡后继续作战，敌方全灭即胜。同归于尽或 180 秒超时判平。"],
		["再战","结算后可重打或调整。改动对手、规模或兵级将重开对照，不写冒险存档。"]
	]
	for i in hints.size():
		text(hints[i][0],Vector2(258,149+i*34),16,TEAM[0],true)
		_fit(hints[i][1],Vector2(334,149+i*34),16,699,PAPER)
	text("空格  继续 / 暂停     →  单步     Tab  倍速     M  音效     Esc  返回",Vector2(640,563),16,MUTED,false,true)
	_small(GUIDE_CLOSE,"返回演武场",18)
