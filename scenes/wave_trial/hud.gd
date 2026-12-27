extends Node2D
## All regions use the same 1280 x 720 coordinate system as pointer commands.
const Battle = preload("res://scenes/wave_trial/battle.gd")
const Data = preload("res://scenes/wave_trial/wave_data.gd")
const MONEY := preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Money.png")
const INK := Color("0a131f")
const PANEL := Color("132532")
const LIFT := Color("233d4c")
const RULE := Color("46626b")
const TRIM := Color("ab854c")
const GOLD := Color("ffcf74")
const LIGHT := Color("fff4cf")
const TEXT := Color("e7f0e8")
const MUTED := Color("a5bebf")
const AQUA := Color("62eed2")
const SKY := Color("86caff")
const RED := Color("ff9074")
var font := SystemFont.new()
var g
var b
var buttons: Array = []
var tip: Array = []

func _ready() -> void:
	g = get_parent()
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","SimHei","Noto Sans CJK SC"])
	texture_filter = TEXTURE_FILTER_NEAREST

func _draw() -> void:
	b = g.sim
	buttons.clear()
	tip.clear()
	_top()
	_footer()
	match b.phase:
		"ready": _ready_prompt()
		"break": _market()
		"victory","defeat": _result()
		"lab": _lab()
		"fight": _combat_info()
	if g.paused:
		buttons.clear()
		tip.clear()
		_help()
	if g.toast_left>0 and not g.paused:
		_notice(g.toast,RED if g.toast.contains("不足") else LIGHT)
	elif g.aiming>=0 and not g.paused:
		var label := "攻击移动  ·  选择位置"
		if g.aiming < 4:
			var skill: Dictionary = b.skill(g.aiming)
			label = skill.name + "  ·  " + {"direction":"选择方向", "ground":"选择区域", "enemy":"选择敌人"}[skill.target]
		_notice(label + "    左键确认 / 右键取消", AQUA)
	if not tip.is_empty() and not g.paused: _tooltip()

func action_at(p: Vector2) -> Array:
	for j in range(buttons.size()-1,-1,-1):
		if buttons[j][0].has_point(p): return [buttons[j][1],buttons[j][2]]
	return []

func _region(r: Rect2, a: String, i := -1) -> bool:
	buttons.append([r,a,i])
	return r.has_point(g.cursor) and (not g.paused or a in ["pause","new","quick","screen"])

func _txt(s: String, x: float, y: float, size := 16, color := TEXT, center := false) -> void:
	var start := x
	if center: start -= font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*0.5
	var p := Vector2(start,y+(font.get_ascent(size)-font.get_descent(size))*0.5).round()
	draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func _fit(s: String, x: float, y: float, width: float, size: int, color: Color, centered := false) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if w > width:
		size = maxi(12, floori(size * width / w))
		while s.length() > 1 and font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
			s = s.left(-2) + "…"
	_txt(s, x, y, size, color, centered)

func _box(r: Rect2, color: Color, cut := 5) -> void:
	var a := r.position
	var z := r.end
	draw_colored_polygon(PackedVector2Array([
		a+Vector2(cut,0),Vector2(z.x-cut,a.y),Vector2(z.x,a.y+cut),z-Vector2(0,cut),
		z-Vector2(cut,0),Vector2(a.x+cut,z.y),Vector2(a.x,z.y-cut),a+Vector2(0,cut)
	]),color)

func _panel(r: Rect2, fill := PANEL, rim := TRIM, cut := 6) -> void:
	_box(Rect2(r.position+Vector2(0,3),r.size),Color("04101aba"),cut)
	_box(r,INK,cut)
	_box(r.grow(-2),rim,cut-1)
	_box(r.grow(-3),fill,cut-2)
	draw_rect(Rect2(r.position+Vector2(cut,3),Vector2(r.size.x-2*cut,1)),Color("ffffff1f"))

func _icon(texture: Texture2D, x: float,y: float,side: float, mod := Color.WHITE) -> void:
	draw_texture_rect(texture,Rect2(x,y,side,side),false,mod)

func _gem(p: Vector2, r: int, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r),p+Vector2(-r,0)]),color)

func _button(r: Rect2, label: String, action: String, hot := false, size := 16) -> void:
	var over := _region(r,action)
	_panel(r,(Color("ffe59a") if over else Color("f2b74d")) if hot else (LIFT if over else PANEL),GOLD if hot or over else RULE)
	var p := r.get_center()
	if hot:
		draw_rect(Rect2(r.position.x+5,r.end.y-6,r.size.x-10,3),Color("c78737"))
		draw_rect(Rect2(r.position.x+5,r.position.y+3,r.size.x-10,2),LIGHT)
	_txt(label,p.x,p.y-1,size,INK if hot else (GOLD if over else TEXT),true)

func _top() -> void:
	_panel(Rect2(18,15,200,58))
	_gem(Vector2(53,44),23,TRIM)
	_gem(Vector2(53,44),20,INK)
	_gem(Vector2(53,44),14,AQUA)
	_gem(Vector2(53,44),9,Color("288081"))
	_gem(Vector2(53,44),4,LIGHT)
	_txt("烬 林 试 炼",88,43,22,GOLD)
	if b.phase=="ready":
		_button(Rect2(230,19,170,50),"难度    %s    D" % b.DIFFICULTIES[b.difficulty],"difficulty",false,17)
	elif b.phase!="lab" and g.trial_shop!=null:
		_button(Rect2(230,19,184,50),"结束试打    F3","return_shop")
	elif b.phase!="lab":
		_panel(Rect2(230,23,94,42),INK,RULE)
		_txt(b.DIFFICULTIES[b.difficulty],277,43,17,GOLD,true)
	_panel(Rect2(465,10,350,70))
	var title: String = "第 %d 波     /     %s" % [b.wave+1,Data.WAVES[b.wave].name]
	if b.phase=="lab": title="练 习 场     /     伤害测试"
	elif g.trial_shop!=null:
		title="%s试打   /   第 %d 波   %.1f 秒" % ["空装" if g.trial_bare else "带装",b.wave+1,b.wave_time]
	_fit(title,640,36,280,21,LIGHT,true)
	var step := 275.0 / Data.WAVES.size()
	for j in Data.WAVES.size():
		var x := 505.0 + step * j
		var tint := AQUA if j<b.wave or b.phase=="victory" else (GOLD if b.wave==j else RULE)
		if b.phase=="lab": tint = SKY
		draw_rect(Rect2(x,58,maxf(1.0,step-minf(5.0,step*0.15)),6),tint)
	_gem(Vector2(488,38),5,TRIM)
	_gem(Vector2(792,38),5,TRIM)
	_panel(Rect2(950,17,123,52))
	_icon(MONEY,962,25,36)
	_txt(str(b.coins),1031,42,21,GOLD,true)
	_button(Rect2(1082,17,78,52),"静音" if g.muted else "音效","audio")
	_button(Rect2(1168,17,94,52),"暂停  Ⅱ","pause")

func _bar(x: int,y: int,w: int, value: float, cap: float, high: Color, low: Color) -> void:
	draw_rect(Rect2(x,y,w,23),INK)
	var extent := roundi((w-4)*clampf(value/cap,0,1))
	if extent>0:
		draw_rect(Rect2(x+2,y+2,extent,19),low)
		draw_rect(Rect2(x+2,y+2,extent,9),high)
		draw_rect(Rect2(x+2,y+2,extent,2),Color("ffffff30"))
	for i in mini(int(cap/100), w / 3):
		draw_rect(Rect2(x+2+roundf((i+1)*100*(w-4)/cap),y+2,1,5),Color("040d1f85"))
	var label := "%d  /  %d" % [ceili(value),roundi(cap)]
	_txt(label,x+w/2.0,y+12,15,INK,true)
	_txt(label,x+w/2.0,y+11,15,Color.WHITE,true)

func portrait() -> Texture2D:
	return Data.HEROES[b.hero_id].tex.face

func _footer() -> void:
	var h: Dictionary = b.hero
	draw_rect(Rect2(0,582,1280,138),INK)
	draw_rect(Rect2(0,584,1280,2),TRIM)
	draw_rect(Rect2(0,589,1280,131),PANEL)
	for x in [420,856]:
		draw_rect(Rect2(x,597,2,111),RULE)
		_gem(Vector2(x+1,605),5,GOLD)
		_gem(Vector2(x+1,700),5,GOLD)
	_panel(Rect2(18,601,97,99),Color("284659"),GOLD)
	draw_texture_rect(portrait(),Rect2(26,607,82,82),false)
	_panel(Rect2(38,675,60,34),INK,TRIM)
	_txt("Lv.%d" % h.level,68,691,16,GOLD,true)
	_fit(Data.HEROES[b.hero_id].name,130,608,119,19,LIGHT)
	_txt("攻击 %d–%d" % [maxf(0,h.dmg-9),h.dmg+9],256,609,16,GOLD)
	_bar(130,626,270,h.hp,h.max_hp,Color("2eac82"),Color("177457"))
	_bar(130,651,270,h.mp,h.max_mp,Color("3189ce"),Color("245495"))
	_txt("护甲 %.1f     攻速 %d     移速 %d" % [h.armor,h.ias,h.speed],132,692,15,MUTED)
	for i in 4: _spell(i)
	_txt("随身装备",880,611,18,LIGHT)
	_txt("%d / 6" % b.inventory.size(),971,612,15,MUTED)
	var stride := minf(32.0, 130.0 / maxi(b.boons.size(), 1))
	for i in b.boons.size():
		var boon: Dictionary = Data.BOONS[b.boons[i]]
		var x: float = 1032 + i * stride
		if Rect2(x,597,stride,28).has_point(g.cursor): tip=[boon.name,boon.desc,"本局强化"]
		var side := minf(25.0, stride)
		_icon(boon.icon,x,611 - side * 0.5,side)
	_button(Rect2(1165,593,99,35),"返回 F2" if b.phase=="lab" else "练习 F2","lab",false,15)
	for i in 6:
		var r := Rect2(879+65*i,634,58,55)
		var over := _region(r,"item",i)
		_panel(r,INK,GOLD if over else RULE,5)
		if i<b.inventory.size():
			var item: Dictionary = Data.ITEMS[b.inventory[i]]
			_icon(item.icon,r.position.x+5,r.position.y+4,48)
			if over: tip=[item.name,item.desc,"右键退回  %d 金币" % item.price if b.phase=="break" else "波间可全价退回"]
		else:
			_gem(r.get_center(),9,Color("294053"))
			_gem(r.get_center(),6,INK)
	_txt("右键装备全价退回" if b.phase=="break" else "F1  操作说明      F11  全屏",1070,704,14,MUTED,true)

func _spell(i: int) -> void:
	var x := 448+100*i
	var r := Rect2(x,598,82,76)
	var over := _region(Rect2(x,596,82,119),"skill",i)
	var up: bool = b.phase=="break" and b.points>0 and b.can_upgrade(i)
	var active: bool = g.aiming==i or b.cast_slot==i
	_panel(r,INK,AQUA if active or up else (GOLD if over else RULE))
	_icon(b.skill(i).icon,x+9,604,64)
	if b.cooldowns[i]>0:
		var grey: float = 64*b.cooldowns[i]/b.delay(i)
		draw_rect(Rect2(x+9,604,64,grey),Color("0a131fdc"))
		_txt("%.1f" % b.cooldowns[i],x+42,637,21,INK,true)
		_txt("%.1f" % b.cooldowns[i],x+41,635,21,Color.WHITE,true)
	elif b.hero.mp<b.cost(i):
		draw_rect(Rect2(x+9,604,64,64),Color("142e5e9a"))
	_box(Rect2(x-3,595,27,25),INK,3)
	_txt("QWER"[i],x+10,607,16,LIGHT,true)
	if up:
		_box(Rect2(x+57,595,27,26),AQUA,4)
		_txt("+",x+71,607,22,INK,true)
	var count: int = b.skill(i).power.size()
	var stride := minf(18.0, 80.0 / count)
	for j in count:
		draw_rect(Rect2(x+41-count*stride*0.5+j*stride,676,stride*0.84,4),GOLD if j<b.skills[i] else RULE)
	_fit(b.skill(i).name,x+41,697,94,16,AQUA if up else TEXT,true)
	if over: tip = skill_tip(i)

func skill_tip(i: int) -> Array:
	var s: Dictionary = b.skill(i)
	var line := _spell_cost(s, b.skills[i])
	if b.phase == "break" and b.points > 0:
		if b.can_upgrade(i): line = "升级后    " + b.description(i, b.skills[i] + 1)
		elif b.skills[i] < s.power.size(): line = "下次升级需要英雄达到 %d 级" % s.level_req[b.skills[i]]
	return ["%s    等级 %d" % [s.name, b.skills[i]], b.description(i), line]

func _spell_cost(s: Dictionary, level: int) -> String:
	if s.target == "passive": return "被动技能  ·  普攻触发"
	var mode := "自身施放    " if s.target == "self" else ""
	return mode + "法力 %d     冷却 %s 秒" % [s.cost[level - 1], str(s.cd[level - 1]).trim_suffix(".0")]

func _ready_prompt() -> void:
	var total: int = g.hero_ids.size()
	if total > 1:
		var index: int = g.hero_ids.find(b.hero_id)
		var start := mini(index - index % 2, total - 2)
		_hero_card(202, start)
		_hero_card(838, start + 1)
		_panel(Rect2(508,388,264,46),INK,RULE)
		_button(Rect2(510,390,48,42),"←","hero_prev",false,21)
		_button(Rect2(722,390,48,42),"→","hero_next",false,21)
		_txt("选择英雄   %d / %d" % [index + 1, total],640,410,16,LIGHT,true)
	_button(Rect2(508,458,264,57),"迎战第 1 波     空格","go",true,21)
	if g.toast_left>0 or g.aiming>=0: return
	_panel(Rect2(398,528,484,42),INK,RULE)
	var keys := "指向鼠标快捷施法" if g.quick else "悬停技能查看说明"
	_txt("右键移动或攻击     ·     "+keys,640,548,17,LIGHT,true)

func _hero_card(x: float, index: int) -> void:
	var id: String = g.hero_ids[index]
	var h: Dictionary = Data.HEROES[id]
	var selected: bool = b.hero_id == id
	var rect := Rect2(x,237,240,139)
	var over := _region(rect, "hero", index)
	var trim := AQUA if selected else (GOLD if over else RULE)
	_panel(rect, Color("143938") if selected else (LIFT if over else PANEL), trim, 9)
	_panel(Rect2(x+14,249,60,60), Color("265057") if selected else INK, trim, 5)
	_icon(h.tex.face,x+17,252,54)
	_fit(h.name,x+86,264,91,20,LIGHT)
	_fit(h.title,x+86,293,138,15,AQUA if selected else MUTED)
	_box(Rect2(x+179,251,47,26),AQUA if selected else RULE,4)
	_txt("出战" if selected else "选择",x+202,264,14,INK if selected else TEXT,true)
	for i in 4:
		var skill: Dictionary = Data.SKILLS[h.skills[i]]
		var rank: int = h.skill_levels[i]
		var box := Rect2(x+15+i*54,318,48,46)
		_panel(box, INK, GOLD if box.has_point(g.cursor) else RULE, 5)
		_icon(skill.icon, box.position.x+5,box.position.y+4,38)
		if box.has_point(g.cursor):
			tip = ["%s    %s  ·  等级 %d" % ["QWER"[i], skill.name, rank],
				Battle.skill_description(skill, rank, h.base.spell), _spell_cost(skill, rank)]

func _combat_info() -> void:
	var total: int = Data.WAVES[b.wave].enemies.size()
	var info := "已击败   %d / %d" % [b.wave_kills,total]
	if b.units.size()==1 and not b.pending.is_empty():
		info="增援将至   %.1f 秒" % b.next_spawn
	_panel(Rect2(531,84,218,37),INK,RULE)
	_txt(info,640,102,16,TEXT,true)
	if not b.marks.is_empty():
		_panel(Rect2(913,85,346,37),INK,TRIM)
		_fit("%s 即将重击，离开红圈！" % b.marks[0].source,1086,103,320,16,RED,true)
	elif g.selected>=0:
		var mob: Dictionary = b.enemy(g.selected)
		if not mob.is_empty():
			_panel(Rect2(17,82,187,38),INK,RULE)
			_txt("敌方生命  %d / %d" % [ceili(mob.hp),roundi(mob.max_hp)],110,100,14,RED,true)
	if b.wave==0 and b.wave_time<7.0 and g.aiming<0 and g.toast_left<=0:
		_panel(Rect2(424,535,432,36),INK,RULE)
		_txt("进入射程自动普攻    ·    A 攻击移动    ·    S 停止",640,552,15,TEXT,true)

func _notice(s: String, c: Color) -> void:
	var width := maxf(230,font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+52)
	_panel(Rect2(640-width*0.5,528,width,46),INK,RULE)
	_txt(s,640,550,17,c,true)

func _market() -> void:
	draw_rect(Rect2(0,80,1280,502),Color("06132688"))
	_panel(Rect2(113,88,1054,433),PANEL,TRIM,10)
	_txt("清场 %.1f 秒   ·   余血 %d%%   ·   +%d 金币" % [b.wave_time,maxi(1,roundi(b.end_hp*100)),b.earned],144,119,19,GOLD)
	_fit("英雄 +%d 级      生命和法力 +%d%%      冷却减少 %s 秒" % [
		Data.RULES.clear_levels, roundi(Data.RULES.clear_recover * 100),
		str(Data.RULES.clear_cd_refund).trim_suffix(".0")],680,119,455,17,AQUA)
	draw_rect(Rect2(144,144,990,1),RULE)
	_txt("选择一项强化" if b.chosen<0 else "已获得强化",145,166,17,LIGHT)
	_txt("本局持续生效",282,166,15,MUTED)
	for i in 3:
		var choice: Dictionary = Data.BOONS[b.offer[i]]
		var r := Rect2(141+i*335,185,325,88)
		var over := _region(r,"boon",i)
		var active: bool = b.chosen==i
		var available: bool = b.chosen<0 or active
		_panel(r,Color("19403f") if active else (LIFT if available else INK),AQUA if active else (GOLD if available and over else RULE))
		var x := r.position.x
		_icon(choice.icon,x+14,205,48,Color.WHITE if available else Color("778188"))
		_txt(choice.name+("   ·   已选" if active else ""),x+74,211,18,AQUA if active else (GOLD if available else MUTED))
		_fit(choice.desc,x+74,245,240,14,TEXT if available else MUTED)
		if over: tip = [choice.name, choice.desc, "本局强化"]
	_txt("补给商店",145,299,17,LIGHT)
	_txt("左键购买，右键下方装备可退回",245,299,15,MUTED)
	if Data.ITEMS.size() > 6:
		_button(Rect2(507,280,164,35),"翻页    %d / %d" % [g.shop_page + 1, ceili(Data.ITEMS.size()/6.0)],"page",false,15)
	var enemies: Array = Data.WAVES[b.wave+1].enemies
	var focus: String = enemies[0]
	for id in enemies:
		if Data.ENEMIES[id].threat > Data.ENEMIES[focus].threat: focus = id
	var label: String = "下波 %s   %d 生命" % [Data.ENEMIES[focus].name,ceili(b.enemy_health(focus,b.wave+1))]
	for slot in 4:
		if _is_damage_spell(slot):
			label += "    ·    当前 %s 伤害 %d" % ["QWER"[slot],roundi(b.power(slot)*b.hero.spell)]
			break
	_fit(label,939,299,398,15,AQUA,true)
	var start: int = g.shop_page * 6
	for i in range(start, mini(start + 6, Data.ITEMS.size())):
		var item: Dictionary = Data.ITEMS[i]
		var r := Rect2(141+(i-start)*167.5,319,157,101)
		var over := _region(r,"shop",i)
		_panel(r,LIFT if over else INK,GOLD if over else RULE)
		_icon(item.icon,r.position.x+15,333,42)
		_fit(item.name,r.position.x+65,343,85,16,TEXT)
		_txt("%d 金" % item.price,r.position.x+65,368,15,GOLD if b.coins>=item.price else MUTED)
		_fit(item.desc,r.get_center().x,397,143,13,MUTED,true)
		if over: tip = [item.name, item.desc, "左键购买    %d 金币" % item.price]
	draw_rect(Rect2(144,439,990,1),RULE)
	var text := "点击下方带 + 的技能升级" if b.points>0 else "可试打下一波，胜负不影响进度"
	if b.chosen<0: text="先选一项强化，再升级下方技能" if b.points>0 else "再选一项强化即可开战"
	_txt(text,149,477,17,AQUA)
	_button(Rect2(458,453,161,49),"空装试打","bare")
	_button(Rect2(631,453,161,49),"带装试打","equipped")
	_button(Rect2(822,453,309,49),"迎战第 %d 波    空格" % [b.wave+2],"go",b.points==0 and b.chosen>=0,18)
	if g.toast_left<=0:
		if g.records.is_empty():
			_notice("试打保留等级、技能和强化，结束后自动返回商店",MUTED)
		else:
			_trial_record(true,142)
			_trial_record(false,645)

func _trial_record(bare: bool, x: int) -> void:
	_panel(Rect2(x,530,490,43),INK,RULE)
	var title := "空装" if bare else "带装"
	var info: Dictionary = g.records.get(bare,{})
	if info.is_empty():
		_txt(title+"    尚未试打",x+245,551,16,MUTED,true)
		return
	_txt(title,x+17,551,16,GOLD)
	var summary := "%.1f 秒清场    余血 %d%%" % [info.time,maxi(1,roundi(info.hp*100))]
	if not info.cleared: summary = "%.1f 秒阵亡    击败 %d" % [info.time,info.kills]
	_txt(summary,x+79,551,16,AQUA if info.cleared else RED)
	for j in info.gear.size():
		_icon(Data.ITEMS[info.gear[j]].icon,x+305+j*29,538,26)

func _is_damage_spell(slot: int) -> bool:
	return b.skill(slot).behavior in ["line_sweep", "area_delayed", "target_strike", "projectile"]

func _lab() -> void:
	_panel(Rect2(24,91,268,476))
	var preset := "本局配置" if g.lab_equipped else "初始配置"
	_txt("%s    /    等级 %d" % [preset,b.hero.level],47,135,19,LIGHT)
	_txt("固定靶    ·    不自动回蓝",48,169,15,MUTED)
	_txt("伤害   %.1f" % b.total_damage,48,211,20,AQUA)
	_txt("耗蓝   %d" % b.total_cost,48,244,19,SKY)
	draw_rect(Rect2(48,268,218,1),RULE)
	for i in b.log_lines.size(): _txt(b.log_lines[i],49,292+27*i,16,TEXT)
	_button(Rect2(45,367,224,39),"切换至初始配置   B" if g.lab_equipped else "切换至本局配置   B","build")
	_button(Rect2(45,416,224,39),"靶子魔抗   %d%%   切换" % [roundi(b.test_resist*100)],"resist")
	_button(Rect2(45,465,224,39),"换靶   %s    N" % Data.ENEMIES[g.lab_dummy].name,"dummy")
	_button(Rect2(45,514,224,39),"重置测试    T","reset",true)
	var dmg := 0.0
	var mana := 0
	var keys := PackedStringArray()
	for i in 4:
		if _is_damage_spell(i):
			dmg += b.power(i) * b.hero.spell * (1.0 - b.test_resist)
			mana += b.cost(i)
			keys.append("QWER"[i])
		elif b.skill(i).behavior == "heal":
			_button(Rect2(960,475,268,42),"练习治疗    扣 30% 生命    X","wound")
	if not keys.is_empty():
		_panel(Rect2(345,475,590,42),INK,RULE)
		_txt("施放 %s    ·    预期伤害 %.1f    ·    耗蓝 %d" % ["、".join(keys),dmg,mana],640,496,16,LIGHT,true)
	if g.aiming<0 and g.toast_left<=0: _notice("F2 返回原对局    ·    C 切换施法方式",MUTED)

func _result() -> void:
	var win: bool = b.phase=="victory"
	draw_rect(Rect2(0,80,1280,502),Color("040e1b9a"))
	_panel(Rect2(355,145,570,340),PANEL,GOLD if win else TRIM,12)
	_txt("试 炼 完 成" if win else "试 炼 失 败",640,211,38,GOLD if win else RED,true)
	_txt("第 %d 波   ·   %s" % [b.wave+1,Data.WAVES[b.wave].name],640,270,21,TEXT,true)
	_txt("击败 %d    ·    总伤害 %d    ·    战斗用时 %.1f 秒" % [b.kill_count,roundi(b.total_damage),b.clock],640,326,18,AQUA,true)
	_button(Rect2(498,386,284,59),"再来一局     空格","new",true,20)

func _help() -> void:
	draw_rect(Rect2(0,0,1280,720),Color("031020bb"))
	_panel(Rect2(311,92,658,537),PANEL,TRIM,10)
	_txt("暂停   /   操作说明",640,139,26,LIGHT,true)
	var lines := [
		["右键","移动至地面或追击敌人"],
		["A + 左键","攻击移动，途中主动迎敌"],
		["S  /  H","停止当前指令  /  原地警戒"],
		["Q W E R","选择技能，左键确认指向，右键取消"],
		["←  /  →","开战前选英雄，自身技能按键即施放"],
		["空格","开启下一波。清场后选择强化，升级技能"],
		["F2  /  T","练习场与对局切换  /  重置练习场"],
		["M  /  F11","开关音效  /  切换全屏"]]
	for i in lines.size():
		_txt(lines[i][0],363,192+38*i,17,GOLD)
		_txt(lines[i][1],512,192+38*i,17,TEXT)
	_button(Rect2(351,503,276,44),"快捷施法  ·  %s     C" % ("开" if g.quick else "关"),"quick")
	_button(Rect2(644,503,278,44),"切换全屏    F11","screen")
	_button(Rect2(351,560,276,45),"重新开始本局","new")
	_button(Rect2(644,560,278,45),"继续    Esc","pause",true)

func _tooltip() -> void:
	var width := 356.0
	for line in tip:
		width = maxf(width, font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x + 44)
	width = minf(width, 620.0)
	var x := clampf(g.cursor.x - width * 0.5, 12, 1268 - width)
	var y := clampf(g.cursor.y - 134, 8, 454)
	_panel(Rect2(x,y,width,116),INK,TRIM)
	_fit(tip[0],x+18,y+25,width-36,18,GOLD)
	_fit(tip[1],x+18,y+58,width-36,16,TEXT)
	_fit(tip[2],x+18,y+91,width-36,15,AQUA)
