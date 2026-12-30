extends "res://scenes/auto_battle/paint.gd"
const SWORD := preload("res://Sprites/Items/Weapons/BigSword/Sprite.png")
const TOP := {"speed":Rect2(972,13,74,36), "sound":Rect2(1056,13,48,36), "help":Rect2(1114,13,140,36)}
const EDIT := {"small":Rect2(696,602,125,39), "legion":Rect2(832,602,128,39),
	"reset":Rect2(696,652,125,39), "skills":Rect2(832,652,128,39), "go":Rect2(986,602,263,88)}
const LATEST := Rect2(574,565,119,30)
const ALERT := Rect2(534,75,212,37)
const FIGHT := {"back":Rect2(748,647,126,54),"step":Rect2(887,647,114,54),"pause":Rect2(1015,644,234,60)}
const RESULT := {"back":Rect2(748,607,215,72),"go":Rect2(979,607,270,72)}
const CLOSE := Rect2(530,579,220,49)
const CARD_TINT := [Color("b88a46"),Color("b65337"),Color("7956a2"),Color("486d92"),Color("398a80"),Color("769041")]


func buttons() -> Dictionary:
	if game.phase == "edit": return EDIT
	return RESULT if game.phase == "result" else FIGHT


func button_at(p: Vector2) -> String:
	if game.help_open: return "help" if CLOSE.has_point(p) else ""
	if ALERT.has_point(p) and not game.offscreen_ally().is_empty(): return "alert"
	var arrow: String = game.board.scroll_button_at(p)
	if not arrow.is_empty(): return arrow
	if game.log_scroll > 0 and LATEST.has_point(p): return "latest"
	for area in [TOP,buttons()]:
		for key in area:
			if area[key].has_point(p): return key
	return ""


func card_rect(index: int) -> Rect2:
	return Rect2(30+index*104,603,93,101)


func card_at(p: Vector2) -> String:
	if game.phase != "edit" or game.help_open: return ""
	for i in 6:
		if card_rect(i).has_point(p): return game.KINDS[i]
	return ""


func _draw() -> void:
	_top_bar()
	_dock()
	if game.phase == "edit":
		_roster()
		_edit_controls()
		_hover_info()
	elif game.phase == "fight":
		_field_status()
		_play_controls()
		var u: Dictionary = game.board.inspected_unit()
		if game.drag_id >= 0:
			_drag_panel()
		elif not u.is_empty():
			_inspect(u)
		else:
			_log()
	else:
		_log()
		_result()
	if game.toast_time > 0 and game.phase == "edit":
		frame(Rect2(453,480,374,44),INK,BRASS)
		text(game.toast,Vector2(640,502),17,GOLD,true,true)
	if game.help_open: _help()


func _top_bar() -> void:
	draw_rect(Rect2(0,0,1280,62),BG)
	draw_rect(Rect2(0,58,1280,7),Color("070e18a5"))
	draw_rect(Rect2(0,58,1280,2),BRASS)
	draw_rect(Rect2(0,60,1280,1),INK)
	var emblem := Vector2(52,30)
	gem(emblem,26,BRASS)
	gem(emblem,24,Color("1f3441"))
	for side in [-1,1]:
		draw_set_transform(emblem,0.76*side)
		draw_texture_rect(SWORD,Rect2(-8,-26,16,54),false)
	draw_set_transform(Vector2.ZERO)
	gem(emblem,6,INK)
	gem(emblem,4,GOLD)
	text("烬林",Vector2(93,29),26,GOLD,true)
	gem(Vector2(161,31),3,BRASS)
	text("演武场",Vector2(177,29),25,PAPER,true)
	var badge := "战术换位" if game.phase == "edit" else ("暂停" if game.paused else "实时")
	if game.phase == "result": badge = "结算"
	frame(Rect2(278,17,84,27),Color("163532"),Color("316359"),7)
	text(badge,Vector2(320,30),14,GOLD if game.paused else TEAM[0],true,true)
	for side in 2:
		var tint: Color = TEAM[side]
		var x := 462 if side == 0 else 818
		var alive: int = game.battle.alive(side)
		var total: int = game.column_capacity * 2 if game.phase == "edit" else game.count(side)
		var label := "我方" if side == 0 else "敌方"
		text("%s   %d / %d" % [label,alive,total],Vector2(x,23),17,tint,true,true)
		var bar := Rect2(x-70,42,140,5)
		draw_rect(bar,RIM)
		var fill := roundf(bar.size.x*alive/maxi(1,total))
		if side == 0: bar.position.x += bar.size.x-fill
		bar.size.x = fill
		draw_rect(bar,tint)
	var status := "布 阵"
	if game.phase != "edit":
		status = "战斗 %.2f 秒" % game.battle.elapsed()
	frame(Rect2(565,9,150,45),Color("1e2a32"),BRASS,14)
	text(status,Vector2(640,31),18 if game.phase != "edit" else 20,GOLD,true,true)
	_small(TOP.speed,"%s ×" % game.SPEEDS[game.speed],17,game.speed == 0)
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


func _small(r: Rect2, label: String, size := 17, chosen := false) -> void:
	var hover: bool = r.has_point(game.cursor) and not game.help_open
	var tone := GOLD if hover else (TEAM[0] if chosen else PAPER)
	frame(r,Color("304654") if hover else (Color("183a39") if chosen else Color("1b2c39")),
		GOLD if hover else (Color("428d7d") if chosen else RIM))
	text(label,r.get_center(),size,tone,true,true)


func _primary(r: Rect2, label: String, pause_symbol := false) -> void:
	var over := r.has_point(game.cursor)
	var edge := Color("fff7c6") if over else GOLD
	cut(r.grow(4),INK,11)
	frame(r.grow(2),Color("715031"),edge,9)
	cut(r.grow(-3), Color("ac652e"),7)
	var panel := Rect2(r.position+Vector2(3,3),r.size-Vector2(6,11))
	cut(panel, Color("ffdc89") if over else Color("f5bc62"),7)
	cut(Rect2(panel.position,panel.size*Vector2(1,0.52)),Color("ffedaf4d"),6)
	draw_line(panel.position+Vector2(8,2),panel.position+Vector2(panel.size.x-8,2),Color("ffeda8"),2)
	var center := r.get_center()-Vector2(0,3)
	var dx := bold.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x*0.5
	var p := center - Vector2(dx+14,0)
	var brown := Color("41271f")
	if pause_symbol:
		for x in [-7,2]: draw_rect(Rect2(p.x+x,p.y-9,5,18),brown)
	else:
		draw_colored_polygon(PackedVector2Array([p+Vector2(-7,-10),p+Vector2(9,0),p+Vector2(-7,10)]),brown)
	text(label,center+Vector2(13,0),24,brown,true,true)
	for d in [-1,1]: gem(center+Vector2(d*(r.size.x*0.5-18),0),4,Color("8c5a2d"))


func _dock() -> void:
	draw_rect(Rect2(0,550,1280,170),BG)
	draw_rect(Rect2(0,548,1280,5),INK)
	draw_rect(Rect2(0,550,1280,2),BRASS)
	draw_rect(Rect2(0,554,1280,1),Color("504733"))
	draw_rect(Rect2(0,716,1280,4),INK)
	var x := 669 if game.phase == "edit" else 720
	rule(Vector2(x,575),Vector2(x,694),Color("47515a"))


func _roster() -> void:
	text("角色池",Vector2(31,578),19,GOLD,true)
	var hint := "点击角色与位置上阵   ·   拖动换位   ·   右键撤下"
	if game.destination != game.NONE:
		hint = "已选空位    点击下方角色上阵，右键取消"
	elif game.chosen != "":
		hint = "已选 "+game.book[game.chosen].name+"    点击空位或角色放置，右键取消"
	text(hint,Vector2(133,579),15,TEAM[0] if game.chosen != "" or game.destination != game.NONE else MUTED)
	for i in 6:
		var rect := card_rect(i)
		var kind: String = game.KINDS[i]
		var hot: bool = rect.has_point(game.cursor) or game.chosen == kind
		var accent: Color = GOLD if hot else CARD_TINT[i].lightened(0.18)
		if hot: rect.position.y -= 4
		frame(rect,Color("25343f") if hot else Color("192732"),accent if hot else RIM)
		var inner := Rect2(rect.position+Vector2(4,4),Vector2(85,68))
		cut(inner,CARD_TINT[i].darkened(0.48),4)
		gem(inner.get_center(),34,Color(CARD_TINT[i],0.70))
		game.actors.draw_face(self,kind,Rect2(inner.get_center()-Vector2(32,32),Vector2(64,64)))
		draw_line(inner.position+Vector2(0,68),inner.end,accent,2)
		text(game.book[kind].name,rect.position+Vector2(46,86),15,GOLD if hot else PAPER,true,true)


func _edit_controls() -> void:
	text("快捷布阵",Vector2(696,578),18,GOLD,true)
	text("每列最多 %d 人" % game.column_capacity,Vector2(835,579),15,MUTED)
	var size: int = 2 * game.column_capacity
	_small(EDIT.small,"小队  3v3",16,not game.legion)
	_small(EDIT.legion,"军团  %dv%d" % [size,size],16,game.legion)
	_small(EDIT.reset,"重置阵容",16)
	_small(EDIT.skills,"技能开启" if game.skills else "仅普攻",16,game.skills)
	text("战中拖动友军换位  ·  自动暂停",Vector2(1117,579),15,TEAM[0],false,true)
	_primary(EDIT.go,"开始战斗")


func _hover_info() -> void:
	var kind := card_at(game.cursor)
	var unit: Dictionary = {}
	if kind != "": unit = game.book[kind]
	elif game.hovered != game.NONE:
		kind = game.occupant(game.hovered)
		if kind != "": unit = game.book[kind]
	if game.chosen != "":
		if game.cursor.y < 545:
			game.actors.draw_face(self,game.chosen,Rect2(game.cursor+Vector2(13,8),Vector2(45,45)))
		return
	if unit.is_empty(): return
	var x := clampf(game.cursor.x-145,18,939)
	var y := 393.0 if game.cursor.y > 552 else clampf(game.cursor.y-62,128,390)
	if game.cursor.y <= 552:
		x = game.cursor.x + 90 if game.cursor.x < 640 else game.cursor.x - 412
	var pos := Vector2(x,y)
	frame(Rect2(pos,Vector2(322,144)),Color("0a1620fa"),BRASS,7)
	text(unit.name,pos+Vector2(16,23),19,GOLD,true)
	text(("近战" if unit.melee else "远程") + "    攻击间隔 %.2f 秒" % unit.period,pos+Vector2(118,24),15,MUTED)
	text("生命 %d    攻击 %d    护甲 %.1f" % [unit.max_hp,unit.dmg,unit.armor],pos+Vector2(16,53),15)
	draw_texture_rect(unit.icon,Rect2(pos+Vector2(16,77),Vector2(45,45)),false)
	text("%s  %d  ·  冷却 %s 秒" % [unit.skill,unit.power,str(unit.cooldown)],pos+Vector2(74,87),16,TEAM[0],true)
	text(unit.desc,pos+Vector2(74,115),15)


func _field_status() -> void:
	var ally: Dictionary = game.offscreen_ally()
	var mid := ALERT.get_center()
	if not ally.is_empty():
		var hot := ALERT.has_point(game.cursor)
		frame(ALERT,Color("713527") if hot else Color("471f1e"),GOLD if hot else TEAM[1],8)
		gem(mid-Vector2(89,0),11,TEAM[1])
		text("!",mid-Vector2(89,1),15,INK,true,true)
		var label := "%d行  %s  %d血" % [ally.row+1,ally.name,ally.hp]
		if hot: label = "定位并暂停  ·  第 %d 行" % (ally.row+1)
		text(label,mid,14,PAPER,true,true)
		text("↑" if ally.row < game.scroll else "↓",mid+Vector2(89,0),20,GOLD,true,true)
		return
	if game.drag_id >= 0:
		frame(ALERT,Color("1b3132"),BRASS,8)
		text("换位中  ·  时间暂停",mid,16,GOLD,true,true)
		return
	var when: int = game.battle.LIMIT_US
	var count := 0
	for u in game.battle.units:
		if u.hp <= 0 or u.next_us > when: continue
		if u.next_us < when:
			when = u.next_us
			count = 0
		count += 1
	var left: float = (when - game.battle.now_us) / 1000000.0
	var next := "%.2f 秒后  ·  %d 人行动" % [left,count] if count else "即将到达时限"
	frame(ALERT.grow(-3),Color("0d2029e8"),Color("476261"),7)
	text(next,mid,15,PAPER,true,true)


func _play_controls() -> void:
	var drag: bool = game.drag_id >= 0
	var cooldown: float = game.battle.swap_remaining()
	var tint := GOLD if drag else (MUTED if cooldown > 0 else TEAM[0])
	if cooldown > 0 and game.toast_time > 0: tint = TEAM[1]
	var rect := Rect2(748,566,501,62)
	frame(rect,Color("183032") if cooldown <= 0 else Color("1a2935"),tint.darkened(0.5),8)
	var center := Vector2(781,596)
	gem(center,23,tint.darkened(0.54))
	gem(center,20,Color("10232d"))
	for side in [-1,1]:
		var end := center+Vector2(10*side,-4*side)
		draw_line(end-Vector2(20*side,0),end,tint,2)
		draw_line(end,end-Vector2(6*side,6*side),tint,2)
	text("战术换位",Vector2(822,596),19,PAPER,true)
	var status := "选择中" if drag else ("%.2f 秒" % maxf(0.01,cooldown) if cooldown > 0 else "已就绪")
	text(status,Vector2(954,596),17,tint,true,true)
	var hint := "按住友军拖动  ·  自动暂停"
	if drag: hint = "松手交换  ·  右键取消" if game.drop_id >= 0 else "拖到另一名友军身上"
	elif cooldown > 0: hint = "冷却中  ·  随战斗时间恢复"
	text(hint,Vector2(1121,596),15,MUTED,false,true)
	var progress: float = 1.0-cooldown*1000000.0/game.Battle.SWAP_CD_US
	draw_rect(Rect2(764,622,469,3),RIM)
	draw_rect(Rect2(764,622,469*progress,3),TEAM[0].darkened(0.26))
	if drag:
		text("滚轮切换行     ·     可跨前后排     ·     Esc 取消",Vector2(998,672),17,GOLD,true,true)
		return
	_small(FIGHT.back,"返回布阵")
	_small(FIGHT.step,"单步  →")
	_primary(FIGHT.pause,"继续战斗" if game.paused else "暂停战斗",not game.paused)


func _inspect(u: Dictionary) -> void:
	var tint: Color = TEAM[u.team]
	var panel := Rect2(31,571,76,76)
	frame(panel,Color("1e343b"),tint.darkened(0.32),7)
	game.actors.draw_face(self,u.kind,panel.grow(-5))
	text(u.name,Vector2(125,582),19,tint,true)
	text(("我方" if u.team == 0 else "敌方")+"  "+game.Battle.position_label(u),Vector2(255,583),15,MUTED)
	text("攻击 %d    护甲 %.1f    间隔 %.2f 秒" % [u.dmg,u.armor,u.period],Vector2(415,583),14,MUTED)
	text("生命 %d / %d" % [u.hp,u.max_hp],Vector2(125,616),16,TEAM[1] if game.battle.critical(u) else PAPER,true)
	if u.max_mp > 0:
		text("法力 %d / %d" % [u.mp,u.max_mp],Vector2(276,616),15,Color("95ccff"))
	var status := "就绪"
	if not game.skills: status = "仅普攻"
	elif u.mp < u.cost: status = "法力不足"
	elif u.ready_us > game.battle.now_us:
		status = "冷却 %.2f 秒" % ((u.ready_us-game.battle.now_us)/1000000.0)
	draw_texture_rect(u.icon,Rect2(426,603,26,26),false)
	text(u.skill+"  ·  "+status,Vector2(461,616),15,GOLD,true)
	var action: Dictionary = game.battle.next_action(u)
	var line := "已到战斗时限，无法再次出手"
	if not action.is_empty():
		var remaining: float = (u.next_us-game.battle.now_us)/1000000.0
		if action.targets.is_empty():
			line = "%.2f 秒后检查站位  ·  近战被己方前排挡住" % remaining
		else:
			var names := PackedStringArray()
			for id in action.targets:
				var target: Dictionary = game.battle.units[id]
				names.append(target.name + ("（屏外）" if target.row not in game.visible_rows else ""))
			line = "%.2f 秒后  %s  →  %s" % [remaining,action.skill,"、".join(names)]
	text("预计出手",Vector2(34,665),15,GOLD,true)
	text(line,Vector2(125,665),16,PAPER,true)
	var incoming: Dictionary = game.battle.next_threat(u)
	var threat := "当前未被锁定"
	if not incoming.is_empty():
		var attacker: Dictionary = game.battle.units[incoming.actor]
		var label: String = attacker.name+" "+incoming.skill
		if incoming.count > 1: label = "%d 人同时攻击" % incoming.count
		threat = "%.2f 秒后  %s   −%d" % [
			(incoming.time_us-game.battle.now_us)/1000000.0,label,incoming.damage]
		if incoming.heal > 0: threat += "   治疗 +%d" % incoming.heal
		if incoming.lethal: threat += "   ·   致命风险"
	text("预计来袭",Vector2(34,694),15,TEAM[1],true)
	text(threat,Vector2(125,694),15,MUTED if incoming.is_empty() else TEAM[1],true)


func _impact_text(hits: Array) -> String:
	if hits.is_empty(): return "两人均未受击"
	var items := PackedStringArray()
	for h in hits:
		var result := "余 %d" % h.hp if h.hp > 0 else "阵亡"
		items.append("%s  −%d  %s" % [game.battle.units[h.id].name,h.damage,result])
	return "     ".join(items)


func _drag_panel() -> void:
	var a: Dictionary = game.battle.units[game.drag_id]
	text("换位预览",Vector2(33,584),19,GOLD,true)
	game.actors.draw_face(self,a.kind,Rect2(143,565,38,38))
	text(a.name+"  "+game.Battle.position_label(a),Vector2(191,584),16,PAPER,true)
	if game.drop_id < 0:
		text("拖到另一名存活的我方角色身上",Vector2(34,635),19,TEAM[0],true)
		text("保留双方生命、法力与出手进度。取消不会消耗换位。",Vector2(34,677),16,MUTED)
		return
	var b: Dictionary = game.battle.units[game.drop_id]
	text("↔",Vector2(394,582),26,GOLD,true,true)
	game.actors.draw_face(self,b.kind,Rect2(426,565,38,38))
	text(b.name+"  "+game.Battle.position_label(b),Vector2(473,584),16,PAPER,true)
	var info: Dictionary = game.swap_preview
	if info.is_empty(): return
	if info.before.is_empty() and info.after.is_empty():
		text("预计未来 %.1f 秒内两人均不会受击" % ((info.time_us-game.battle.now_us)/1000000.0),Vector2(34,638),18,TEAM[0],true)
		text("换位保留各自的出手时间和技能冷却。",Vector2(34,679),15,MUTED)
		return
	text("预计 %.2f 秒" % (info.time_us/1000000.0),Vector2(33,652),16,GOLD,true)
	for i in 2:
		var hits: Array = info.before if i == 0 else info.after
		var y := 633+41*i
		var color: Color = TEAM[1] if i == 0 else TEAM[0]
		frame(Rect2(156,y-14,62,28),color.darkened(0.77),color.darkened(0.5),5)
		text("原位" if i==0 else "换后",Vector2(187,y),15,color,true,true)
		var detail := _impact_text(hits)
		text(detail,Vector2(234,y),15 if detail.length() > 26 else 18,PAPER,true)


func _log() -> void:
	text("战斗记录",Vector2(33,580),18,GOLD,true)
	var n: int = game.history.size()
	text("%d 次行动" % game.battle.actions,Vector2(135,581),15,MUTED)
	if n == 0:
		text("等待首次出手",Vector2(34,626),18,PAPER,true)
		text("金线蓄满时行动，金色菱形表示技能就绪" if game.skills else "金线蓄满时发动普攻",Vector2(34,663),15,MUTED)
		return
	var end: int = n-game.log_scroll
	var last: Dictionary = game.history[end-1]
	var same_time := 1
	while same_time < end and game.history[end-1-same_time].time_us == last.time_us \
			and last.skill != game.Battle.SWAP_SKILL and game.history[end-1-same_time].skill != game.Battle.SWAP_SKILL:
		same_time += 1
	if game.log_scroll > 0:
		_small(LATEST,"回到最新",14,true)
		text("正在回看  %d / %d" % [end,n],Vector2(310,581),14,GOLD)
	else:
		if same_time > 1:
			text("%d 人同时行动" % same_time,Vector2(255,581),15,TEAM[0],true)
		if game.battle.swaps > 0: text("换位 %d 次" % game.battle.swaps,Vector2(413,581),15,GOLD,true)
		if n > 3: text("滚轮回看记录",Vector2(590,581),14,MUTED)
	for i in mini(3,end):
		var ev: Dictionary = game.history[end-1-i]
		var at := Vector2(38,614+i*34)
		gem(at,4,TEAM[ev.team])
		text("%.2f 秒" % (ev.time_us / 1000000.0),at+Vector2(14,0),14,MUTED)
		if ev.skill == game.Battle.SWAP_SKILL:
			text(ev.skill,at+Vector2(94,0),15,GOLD,true)
		else:
			text("我方" if ev.team==0 else "敌方",at+Vector2(94,0),15,TEAM[ev.team],true)
			text("%d 行" % (ev.row+1),at+Vector2(145,0),14,MUTED)
		var size := 15 if ev.log.length() > 25 else 17
		text(ev.log,at+Vector2(200,0),size,PAPER if i==0 else MUTED,i==0)


func _result() -> void:
	var winner: int = game.battle.winner
	var color: Color = GOLD if winner == 2 else TEAM[winner]
	var hp: Array = game.remaining_hp()
	draw_rect(Rect2(0,62,1280,486),Color("0610204d"))
	var r := Rect2(402,198,476,213 if game.previous_result.is_empty() else 256)
	frame(r.grow(5),INK,BRASS,14)
	frame(r,Color("10202bf8"),color.darkened(0.25),12)
	rule(Vector2(448,236),Vector2(527,236))
	rule(Vector2(753,236),Vector2(832,236))
	text(["我方胜利","敌方胜利","双方战平"][winner],Vector2(640,238),32,color,true,true)
	text("战斗 %.2f 秒   ·   %d 次行动   ·   换位 %d 次" % [game.battle.elapsed(),game.battle.actions,game.battle.swaps],Vector2(640,288),17,PAPER,true,true)
	for team in 2:
		var x := 533 + team * 214
		text("我方剩余生命" if team==0 else "敌方剩余生命",Vector2(x,332),16,MUTED,false,true)
		text(str(hp[team]),Vector2(x,370),28,TEAM[team],true,true)
	if not game.previous_result.is_empty():
		rule(Vector2(440,402),Vector2(840,402),RIM)
		text("上局对照    " + game.previous_result,Vector2(640,427),16,MUTED,false,true)
	_small(RESULT.back,"调整阵容",20)
	_primary(RESULT.go,"再战一场")


func _help() -> void:
	draw_rect(Rect2(0,0,1280,720),Color("040a12c9"))
	frame(Rect2(256,51,768,614),BG,BRASS,15)
	text("演武场规则",Vector2(640,98),28,GOLD,true,true)
	rule(Vector2(308,133),Vector2(972,133))
	var rules := [
		["布阵","每列最多 %d 人。点选或拖动角色上阵、交换，右键撤下，R 重置阵容。" % game.column_capacity],
		["视野","滚轮或 ↑ ↓ 同时翻看四列。底部固定最后有人的一行，屏外照常战斗。"],
		["补位","阵亡后同列向上补位。最下方整行空了，固定行随之上移。"],
		["选敌","优先攻击同行前排，再打后排。同行无人时攻击最下方有敌人的行。"],
		["近战","近战站在己方前排身后时等待。穿林箭可贯穿同一行的前后排。"],
		["行动","各自蓄满金线后出手。同一时刻的攻击和治疗一起结算。"],
		["技能","金色菱形表示技能就绪。技能替代下次普攻，治疗优先救助生命比例最低者。"],
		["换位","按住友军自动暂停，拖到另一名友军身上互换。右键或 Esc 取消。"],
		["冷却","全队共享 6 秒冷却，按战斗时间计算。默认半速约等 12 秒，暂停不计时。"],
		["预警","友军生命不高于 25% 时提示。点击屏外预警可暂停并定位。"],
		["预览","悬停查看预计出手和来袭，拖动预览受击变化。已结算的攻击无法躲避。"],
		["战报","在记录上滚轮回看，单步推进到下一次行动。换位不消耗普通攻击。"],
		["胜负","全灭对手即胜。双方同时全灭，或 180 秒仍未决出胜负，判平。"]
	]
	for i in rules.size():
		text(rules[i][0],Vector2(300,155+30*i),16,TEAM[0],true)
		text(rules[i][1],Vector2(364,155+30*i),15)
	text("空格  开战 / 暂停     →  单步     Tab  倍速     M  音效     Esc  返回",Vector2(640,551),16,MUTED,false,true)
	_small(CLOSE,"返回演武场",18)
