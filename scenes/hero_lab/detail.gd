extends "res://scenes/hero_lab/paint.gd"

const Book := preload("res://scenes/hero_lab/book.gd")
const GearData := preload("res://scenes/hero_lab/gear_data.gd")
const BOX := Rect2(235, 100, 810, 520)
const LABELS := {"samples":"对照样例","help":"训练场操作", "target_cast":"靶子施法", "reference":"6.83d 原图实测", "log":"本轮战斗日志", "learn":"技能加点", "skills":"英雄技能", "gear":"6.83d 核心装备栏"}
var view := ""
var target_preview
var app
var actions := []
var log_page := 0
var sample_page := 0
var gear_cat := "全部"
var gear_page := 0


func _ready() -> void:
	setup_font()
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_view(which: String) -> void:
	view = which
	log_page = 0
	sample_page = 0
	target_preview = app.Field.new(app.field.target_code,10) if which=="target_cast" and not app.field.opponent else null
	actions.clear()
	show()
	queue_redraw()


func browse(direction:int) -> void:
	log_page = clampi(log_page+direction,0,maxi(0,ceili(app.field.history.size()/10.0)-1))
	queue_redraw()


func click(point: Vector2) -> void:
	if not BOX.has_point(point):
		hide()
		return
	var f = app.field
	for b in actions:
		if not b.r.has_point(point): continue
		if app.rogue_mode and b.action not in ["close", "browse", "page", "gear_cat", "gear_page"]: return
		match b.action:
			"close": hide()
			"browse": browse(b.value)
			"sample_page":
				var spages := ceili(app.Samples.CASES.size() / 8.0)
				sample_page = clampi(sample_page + int(b.value), 0, maxi(0, spages - 1))
			"launch": app.launch_map()
			"demo", "practice": app.sample(b.value,b.action=="demo")
			"enable":
				hide()
				if not f.activate_target(): app.notify(f.message,1.8)
			"foe":
				hide()
				app.cast_foe(b.value)
			"auto", "manual":
				f.select(f.code, f.level, b.action == "manual")
				app.stage.aim = Vector2.INF
			"learn":
				if f.learn(b.value):
					app.stage.aim = Vector2.INF
			"rebuild": f.select(f.code, f.level, true)
			"page": show_view(b.value)
			"gear_cat":
				gear_cat = b.value
				gear_page = 0
			"gear_page":
				gear_page = maxi(0, gear_page + int(b.value))
			"gear_add":
				if not f.equip_item(b.value): app.notify(f.message, 1.8)
			"gear_del":
				f.unequip_item(int(b.value))
			"gear_clear":
				f.hero_items.clear()
				f.scepter = false
				f.reset()
		queue_redraw()
		return


func btn(r: Rect2, text: String, action: String, value = 0, active := false) -> void:
	var hover := r.has_point(app.mouse)
	panel(r,Color("285048") if active else PLATE,GREEN if active else (WASH if hover else HAIR))
	center(r.grow(-3),text,16,GREEN if active else WHITE)
	actions.append({"r":r,"action":action,"value":value})


func _draw() -> void:
	if not visible or app == null: return
	actions.clear()
	panel(Rect2(0,0,1280,720),Color("04090fce"))
	panel(BOX,PANEL,Color("617a80"))
	panel(Rect2(235,100,810,3),GOLD)
	var title: String = LABELS[view]
	if app.rogue_mode:
		if view == "help": title = "试炼操作"
		if view == "gear": title = "试炼装备图鉴"
	write(267,145,title,24,WHITE,451,HORIZONTAL_ALIGNMENT_LEFT,true)
	btn(Rect2(925,117,93,37),"关闭   Esc","close")
	draw_line(Vector2(266,169),Vector2(1015,169),HAIR)
	var f = app.field
	var h: Dictionary = Book.HEROES[f.code]
	match view:
		"samples":
			write(267,199,"试放会自动发出指令。手动只载入条件，按对应经典键位重试。",15,WHITE,540)
			var total_cases: int = app.Samples.CASES.size()
			var spages := maxi(1, ceili(total_cases / 8.0))
			var start_idx := sample_page * 8
			if spages > 1:
				if sample_page > 0: btn(Rect2(796,177,64,28),"上页","sample_page",-1)
				center(Rect2(862,177,74,28),"%d / %d" % [sample_page + 1, spages],14,GOLD)
				if sample_page < spages - 1: btn(Rect2(938,177,72,28),"下页","sample_page",1)
			for row_i in mini(8, total_cases - start_idx):
				var i := start_idx + row_i
				var c: Dictionary = app.Samples.CASES[i]
				var y: int = 211+row_i*42
				panel(Rect2(267,y,744,39),PLATE)
				draw_picture(app.Stage.figure(c.hero),Rect2(274,y+1,36,36))
				write(318,y+27,c.title,16,WHITE,186)
				write(506,y+27,"Lv.%d" % c.lv,14,MUTED,44)
				write(554,y+27,str(c.gap)+" 距",14,MUTED,62)
				write(620,y+27,c.keys,14,GOLD,76)
				var src_tag: String = c.get("source","原图")
				write(700,y+27,src_tag + " " + app.Samples.expectation(c),13,GREEN if src_tag=="原图实测" else BLUE,150)
				btn(Rect2(854,y+3,68,33),"手动","practice",i)
				btn(Rect2(930,y+3,74,33),"试放","demo",i,true)
			write(267,569,"第 1 页 8 组来自本机 6.83d 客户端实测；后续页覆盖高频英雄与装备连招（可一键进原图复测）。",14,GOLD,744)
			write(267,596,"本轮用训练场实际结算。按 F5 重试，Esc 退出对照。右上角可进入原图复测。",14,MUTED,744)
		"target_cast":
			var side = f.opponent if f.opponent else target_preview
			write(268,207,"%s   ·   Lv. 10    魔法 %d / %d" % [f.dummy.name,f.dummy.mp,f.dummy.max_mp],19,GOLD,550)
			var ability_button := Rect2(674,178,143,36)
			if f.opponent: center(ability_button,"英雄能力已启用",15,GREEN)
			else: btn(ability_button,"启用英雄能力","enable")
			write(822,205,"Shift + 数字直接施放",15,MUTED,186,HORIZONTAL_ALIGNMENT_RIGHT)
			for i in mini(6,side.casts.size()):
				var s: Dictionary = side.casts[i]
				var y := 225+49*i
				panel(Rect2(267,y,743,45),PLATE)
				write(279,y+29,"⇧ %d" % (i+1),15,MUTED)
				draw_picture(app.skill_icon(s.id),Rect2(331,y+6,32,32))
				write(375,y+29,s.label,17,WHITE,153)
				write(536,y+29,"%d 级" % s.rank,15,MUTED)
				var left: float = side.remaining(s.id)
				if s.rank and not s.passive:
					write(616,y+29,"耗蓝 %d" % ceili(s.cost),15,BLUE)
					write(728,y+29,"冷却 %.1f 秒" % s.cd,15,MUTED,138)
				var status := "被动" if s.passive else ("未学习" if not s.rank else "")
				if status=="" and left>0.001: status = "%.1f 秒" % left
				if status=="" and f.dummy.mp<s.cost: status = "魔法不足"
				if status=="" and f.silenced(f.dummy): status = "沉默中"
				if status=="" and f.disabled(f.dummy): status = "被控制"
				if status=="":
					btn(Rect2(890,y+5,107,35),"施放","foe",i,true)
				else: center(Rect2(890,y,107,45),status,15,MUTED)
			write(268,551,"靶子默认瞄准你的英雄。左键先选落点，可指定地面技能的位置。Esc 恢复默认。",15,WHITE,747)
			write(268,581,"可单独开启被动和光环。首次施法也会启用英雄能力，F5 恢复普通靶子。",15,GOLD,747)
		"help":
			if app.rogue_mode:
				_lines([
					["切换模式","F7 往返训练场，离开期间试炼会冻结，返回后保留原来的暂停状态。"],
					["复核本关","点击带配置复核，把英雄、等级、技能和装备复制到训练场。"],
					["战斗","右键移动或攻击，左键选目标或落点，A 普攻，S 停止，空格暂停。"],
					["技能","升级自动加点，点击技能或按 1–6 施放，也可使用经典或 QWER 键位。"],
					["补给","按 ~ 使用魔瓶，每关两口。F6 查阅装备，按 Alt + 1–6 使用已有装备。"],
					["整备","通关后选择奖励，在商店购买或合成装备。点击左侧装备可半价出售。"],
				])
				write(267,579,"切换模式保留进度。选择「重选英雄 / 新开一局」会结束当前试炼。",16,GOLD)
				return
			_lines([
				["搜索与选择","按 / 搜索中文、英文、别名、技能或编号。滚轮翻页，方向键选人。"],
				["站位","右键移动，左键选自己、友军、敌人或落点。Esc 恢复默认。Tab 切换站距。"],
				["施放","点击技能、按对应字母或按 1–6。可在顶部切换经典与 QWER 键位。"],
				["取消与重试","A 普攻一次，S 停止，空格暂停。F5 重置血蓝、站位和战斗记录。"],
				["技能加点","选择自动或手动加点。手动加点在面板中完成，修改后重置训练。"],
				["实测范围","F3 选择靶子的技能。Shift + 1–6 让靶子施法。累计伤害只记录主靶失血。"],
				["原图对照","右上角可用本机 Warcraft III 运行单人练习，测试完整技能与原始模型。"],
			])
			write(267,579,"切换英雄、等级、距离、靶子或训练条件会重新开始当前练习。",16,GOLD)
		"reference":
			var local: bool = app.reference.available()
			write(268,210,"%s   ·   Lv. %d   ·   %s" % [h.name, f.level, "手动加点" if f.manual else "自动加点"],21,GOLD)
			if local:
				write(268,244,"将在本机打开 Warcraft III 单人练习副本。加载完成后按任意键。",16,WHITE)
			else:
				write(268,244,"本机未找到对照工具。可使用工具目录下的 practice/build.py 构建。",16,RED)
			var keys := []
			for skill in h.skills:
				keys.append("%s %s" % [skill.name,"被动" if skill.key == "" else skill.key])
			write(268,277,"      ".join(keys),16,BLUE,731)
			_lines([
				["-near   -lab   -far","单人聊天框调整距离至 200、450、700，同时恢复血蓝、刷新冷却。"],
				["-auto   -home","开启对靶子普攻，或返回泉水购买物品。"],
				["-scepter   -souls","获得神杖，或给学过支配死灵的影魔补满或清空魂数。"],
			],310,49,177)
			var conditions := PackedStringArray(["10 级 "+f.dummy.name,"%d 距离" % f.distance])
			for item in [["scepter","神杖"],["pack","群体"],["immune","魔免"],["counter","反击"],["night","夜晚"]]:
				if f.get(item[0]): conditions.append(item[1])
			if f.code=="Nfir": conditions.append("%d 魂" % f.state.souls)
			write(268,492,"本轮对照     "+"  ·  ".join(conditions),15,GOLD,730)
			write(268,518,"同步所选英雄、等级、技能与属性加点。原图独立运行，切换英雄前请退出客户端。",15,MUTED,734)
			if local: btn(Rect2(775,544,241,48),"启动单人练习   ↗","launch",0,true)
			else: btn(Rect2(775,544,241,48),"回到训练场","close")
		"learn":
			if app.rogue_mode:
				write(267,214,"试炼随等级自动加点，可在训练场尝试其他加点。",15,WHITE,400)
			else:
				btn(Rect2(267,187,142,39),"自动加点","auto",0,not f.manual)
				btn(Rect2(419,187,142,39),"手动加点","manual",0,f.manual)
			write(675,214,"Lv. %d       剩余点数   %d" % [f.level,f.free_points()],17,GOLD,332,HORIZONTAL_ALIGNMENT_RIGHT)
			for i in 5:
				var y := 250+i*55
				var skill: Dictionary = h.skills[i] if i<4 else {}
				var rank: int = f.ranks[i] if i<4 else f.bonus
				var maximum: int = skill.mp.size() if i<4 else 10
				var need := Book.need(skill,rank) if i<4 else (1+2*rank if rank<10 and f.code != "H00U" else 0)
				if i==4 and f.code=="H00U": continue
				if i<4: draw_picture(app.skill_icon(skill.id),Rect2(275,y+3,32,32))
				else: crest(Vector2(291,y+19),h.attribute,15)
				write(319,y+26,skill.name if i<4 else "属性附加  +2",17,WHITE,158)
				for j in maximum:
					panel(Rect2(488+j*18,y+14,14,10), GOLD if j<rank else HAIR)
				var hint := "已满级" if need==0 else ("需 %d 级" % need if need>f.level else "可学习")
				if not f.manual: hint = "自动" if i<4 else "保留点数"
				write(731,y+26,hint,15,MUTED)
				if not app.rogue_mode and f.manual and need > 0 and need<=f.level and f.free_points()>0:
					btn(Rect2(907,y,96,38),"+ 1", "learn",i,true)
			if not app.rogue_mode: btn(Rect2(267,542,152,45),"重置为未加点","rebuild")
			btn(Rect2(861,542,151,45),"完成","close",0,true)
		"skills":
			write(267,205,"%s   ·   %s   ·   %s" % [h.name,h.title,f.code],19,GOLD,720)
			for i in 4:
				var skill: Dictionary = h.skills[i]
				var y := 224+80*i
				panel(Rect2(267,y,743,72),PLATE)
				draw_picture(app.skill_icon(skill.id),Rect2(278,y+15,42,42))
				write(331,y+28,skill.name,17,WHITE,116)
				write(331,y+53,skill.id + "   " + (skill.key if skill.key else "被动"),14,MUTED,116)
				write(454,y+25,"耗蓝   " + series(skill.mp),15,BLUE,250)
				write(724,y+25,"冷却   " + series(skill.cd) + " 秒",15,GREEN,276)
				var line := "每级施法距离   " + series(skill.reach) if skill.reach.max()>0 else "学习等级   %d 级起，每 %d 级提升一次" % [skill.min_level,skill.step]
				if f.code == "Nfir":
					line = ["Z / X / C，前方 200、450、700，三段影压独立冷却。","击杀英雄获得 12 魂，小兵 1 魂。每魂 +2 攻击。","900 范围内护甲降低 3 / 4 / 5 / 6 点。","每两魂释放一道伤害波，单道伤害 80 / 120 / 160。"][i]
				elif f.casts[i].tip != "": line = f.casts[i].tip
				write(454,y+54,line,14,MUTED,540)
			write(268,582,"技能表按原图学习顺序排列。神杖与形态变化以实际技能栏为准。",15,MUTED,548)
			btn(Rect2(872,553,136,42),"查看加点" if app.rogue_mode else "调整加点","page","learn")
		"log":
			if f.history.is_empty():
				center(Rect2(260,300,760,80),"尚无记录，试着施放技能或普通攻击。",18,MUTED)
			var first := log_page*10
			for i in mini(10,f.history.size()-first):
				var row: Dictionary = f.history[first+i]
				var y := 205+i*36
				write(272,y,"%7.3f 秒" % row.when,14,MUTED)
				write(407,y,row.text,16,row.tint,583)
			write(268,587,"主靶命中 %d 次     主靶受伤 %.2f     自身受伤 %.2f" % [f.hits,f.total,f.received],16,GOLD,500)
			if f.history.size()>10:
				var pages := ceili(f.history.size()/10.0)
				if log_page>0: btn(Rect2(782,560,72,38),"较新","browse",-1)
				center(Rect2(854,560,85,38),"%d / %d" % [log_page+1,pages],15,MUTED)
				if log_page<pages-1: btn(Rect2(939,560,72,38),"较早","browse",1)
		"gear":
			var hint := "仅供查看，通关后可领取战利品、购买、合成或出售装备" if app.rogue_mode else "点槽卸下，战场按 Alt+1~6 触发主动"
			write(267,194,"已装备（%d / 6）· %s" % [f.hero.items.size(), hint],14,GOLD,625)
			if not app.rogue_mode and not f.hero.items.is_empty():
				btn(Rect2(905,176,105,28),"清空装备","gear_clear")
			for i in 6:
				var sr := Rect2(267 + i * 124, 210, 118, 34)
				if i < f.hero.items.size():
					var id: String = f.hero.items[i].id
					var label := "%d %s" % [i + 1, GearData.ITEMS[id].name.left(6)]
					if app.rogue_mode:
						panel(sr, DARK, HAIR)
						center(sr, label, 14, GREEN)
					else:
						btn(sr, label, "gear_del", i, true)
				else:
					panel(sr, DARK, HAIR)
					center(sr, "空槽 %d" % (i + 1), 13, MUTED)
			for ci in GearData.CATEGORIES.size():
				var c: String = GearData.CATEGORIES[ci]
				btn(Rect2(267 + ci * 102, 254, 96, 30), c, "gear_cat", c, gear_cat == c)
			var pool := GearData.list(gear_cat)
			var per_page := 10
			var pages := maxi(1, ceili(pool.size() / float(per_page)))
			gear_page = clampi(gear_page, 0, pages - 1)
			var start_i := gear_page * per_page
			for idx in mini(per_page, pool.size() - start_i):
				var id: String = pool[start_i + idx]
				var def: Dictionary = GearData.ITEMS[id]
				var col := idx % 2
				var row := idx / 2
				var r := Rect2(267 + col * 376, 294 + row * 52, 368, 46)
				panel(r, PLATE, HAIR)
				write(r.position.x + 10, r.position.y + 20, def.name, 15, WHITE, 145)
				write(r.position.x + 160, r.position.y + 20, "%d 金" % def.price, 13, GOLD, 64)
				write(r.position.x + 10, r.position.y + 39, def.desc, 12, MUTED, 348 if app.rogue_mode else 286)
				if not app.rogue_mode:
					btn(Rect2(r.end.x - 66, r.position.y + 7, 58, 32), "装备", "gear_add", id, id in f.hero_items)
				elif id in f.hero_items:
					write(r.end.x - 66, r.position.y + 20, "已装备", 13, GREEN, 54, HORIZONTAL_ALIGNMENT_RIGHT)
			if pages > 1:
				if gear_page > 0: btn(Rect2(782, 566, 72, 34), "上页", "gear_page", -1)
				center(Rect2(854, 566, 85, 34), "%d / %d" % [gear_page + 1, pages], 14, MUTED)
				if gear_page < pages - 1: btn(Rect2(939, 566, 72, 34), "下页", "gear_page", 1)


func _lines(items: Array, start_y := 189, height := 51, indent := 137) -> void:
	for i in items.size():
		var y := start_y + height*i
		write(268,y+22,items[i][0],16,GREEN,indent-10)
		write(268+indent,y+22,items[i][1],16,WHITE,740-indent)


func series(data: Array) -> String:
	var values := []
	for value in data: values.append(str(float(value)).trim_suffix(".0"))
	return " / ".join(values)
