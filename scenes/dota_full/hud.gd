extends Control
## Full-screen HUD for the complete Dota 1 (6.83d) replica.
## All panels are drawn from the live Sim; main.gd routes pointer/keyboard input.

const Catalog = preload("res://scenes/dota_full/catalog.gd")
const Shop = preload("res://scenes/frontline/shop.gd")
const Sim = preload("res://scenes/dota_full/sim.gd")

var sim = null
var phase := "pick"
var sel := {}
var ui := {}
var font: Font = ThemeDB.fallback_font

const PANEL := Color(0.05, 0.07, 0.09, 0.90)
const EDGE := Color(0.62, 0.48, 0.24, 0.95)
const GOLD := Color(0.95, 0.78, 0.32)
const GREEN := Color(0.28, 0.82, 0.42)
const RED := Color(0.94, 0.34, 0.30)
const TEXT := Color(0.92, 0.92, 0.86)


func _draw() -> void:
	if phase == "pick":
		_draw_pick()
	elif sim != null:
		_draw_battle()
		if bool(ui.get("shop", false)): _draw_shop()
		if bool(ui.get("scores", false)): _draw_scores()
		if bool(ui.get("help", false)): _draw_help()
		if phase == "over": _draw_over()
		if bool(ui.get("paused", false)): _draw_banner("已暂停 · 按 P 继续")


func _panel(rect: Rect2, alpha := 0.90) -> void:
	draw_rect(rect, Color(0.05, 0.07, 0.09, alpha))
	draw_rect(rect, EDGE, false, 1.5)


func _label(pos: Vector2, text: String, size := 13, col: Color = TEXT, width := -1) -> void:
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, width, size, col)


func _button(rect: Rect2, text: String, active := false) -> void:
	draw_rect(rect, Color(0.22, 0.28, 0.22) if active else Color(0.11, 0.14, 0.17))
	draw_rect(rect, GOLD if active else EDGE, false, 1.5)
	_label(rect.position + Vector2(10, rect.size.y * 0.68), text, 13, GOLD if active else TEXT)


func _draw_pick() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.04, 0.06, 0.08))
	_panel(Rect2(0, 0, 1280, 72))
	_label(Vector2(22, 34), "DOTA 1 全量复刻 · 6.83d · 112 英雄 / 448 技能 / 192 装备", 22, GOLD)
	var filters: Array = ["全部", "近卫", "天灾", "力量", "敏捷", "智力"]
	var fx := 610.0
	for f in filters:
		var r := Rect2(fx, 16, 78, 38)
		_button(r, f, str(sel.filter) == f)
		fx += 86.0
	_label(Vector2(22, 94), "点击任意英雄加入近卫军团，其余英雄由双方 AI 填充 · 共 5v5 三路对决", 13, Color(0.72, 0.76, 0.72))
	var list: Array = sel.get("filtered", [])
	var x0 := 22.0
	var y0 := 116.0
	var cw := 106.0
	var ch := 47.0
	var cols := 8
	for i in range(list.size()):
		var page: int = int(sel.get("page", 0))
		if i < page * 48 or i >= (page + 1) * 48: continue
		var k := i - page * 48
		var h: Dictionary = list[i]
		var r := Rect2(x0 + (k % cols) * cw, y0 + (k / cols) * ch, cw - 4, ch - 4)
		var picked: bool = h.id == sel.get("hero", "")
		var attr := _main_attr(h)
		var col := Color(0.85, 0.35, 0.30) if attr == "力量" else (Color(0.30, 0.78, 0.42) if attr == "敏捷" else Color(0.35, 0.62, 0.95))
		draw_rect(r, Color(0.13, 0.18, 0.15) if picked else Color(0.08, 0.11, 0.13))
		draw_rect(r, GOLD if picked else EDGE, false, 1.2 if picked else 0.7)
		draw_rect(Rect2(r.position.x + 3, r.position.y + 3, 5, r.size.y - 6), col)
		_label(r.position + Vector2(12, 18), str(h.name), 12, GOLD if picked else TEXT)
		_label(r.position + Vector2(12, 36), str(h.english), 9, Color(0.62, 0.66, 0.68))
	sel["cards"] = _cards_for_page(list, int(sel.get("page", 0)), x0, y0, cw, ch, cols)
	# Filter buttons rects
	var fr: Array = []
	fx = 610.0
	for f in filters:
		fr.append({"id": f, "rect": Rect2(fx, 16, 78, 38)})
		fx += 86.0
	sel["filter_rects"] = fr
	# Detail panel
	var dr := Rect2(890, 92, 372, 612)
	_panel(dr)
	var hero: Dictionary = Catalog.hero(str(sel.get("hero", "Nfir")))
	if hero.is_empty(): hero = Catalog.hero("Nfir")
	_label(dr.position + Vector2(18, 34), str(hero.name), 24, GOLD)
	_label(dr.position + Vector2(18, 60), str(hero.english) + "  ·  " + str(hero.get("tavern", "")), 11, Color(0.70, 0.75, 0.72))
	var s: Dictionary = hero.get("stats", {})
	var yy := 92.0
	for row in [
		["力量", s.get("str", 0), s.get("str_gain", 0)],
		["敏捷", s.get("agi", 0), s.get("agi_gain", 0)],
		["智力", s.get("intel", 0), s.get("intel_gain", 0)],
		["攻击力", s.get("attack_base", 0), ""],
		["护甲", s.get("armor", 0), ""],
		["移速", s.get("speed", 0), ""],
		["射程", s.get("attack_range", 0), ""],
		["攻击间隔", s.get("attack_period", 0), ""],
	]:
		_label(dr.position + Vector2(18, yy), str(row[0]), 12, Color(0.68, 0.72, 0.72))
		_label(dr.position + Vector2(95, yy), "%s  +%s" % [row[1], row[2]], 12, TEXT)
		yy += 22.0
	_label(dr.position + Vector2(18, 280), "技能组（6.83d）", 14, GOLD)
	var sy := 310.0
	for slot in hero.get("skills", []):
		var r: Dictionary = Catalog.behavior(slot.id)
		_label(dr.position + Vector2(18, sy), " [%s] %s" % ["QWER"[int(slot.index)], slot.name], 13, GOLD)
		_label(dr.position + Vector2(34, sy + 17), "蓝 %s  ·  冷却 %s  ·  距离 %s" % [
			str(r.get("mana", ["?"])[0]), str(r.get("cd", ["?"])[0]), str(r.get("range", 0))], 10, Color(0.66, 0.72, 0.72))
		sy += 44.0
	# Pagination & start
	_button(Rect2(906, 640, 72, 40), "上一页", int(sel.get("page", 0)) > 0)
	_button(Rect2(986, 640, 72, 40), "下一页", int(sel.get("page", 0)) < 2)
	sel["page_rects"] = {"prev": Rect2(906, 640, 72, 40), "next": Rect2(986, 640, 72, 40)}
	_button(Rect2(1070, 640, 178, 40), "开始 5v5 对局", true)
	sel["start_rect"] = Rect2(1070, 640, 178, 40)


func _cards_for_page(list: Array, page: int, x0: float, y0: float, cw: float, ch: float, cols: int) -> Array:
	var out: Array = []
	for i in range(list.size()):
		if i < page * 48 or i >= (page + 1) * 48: continue
		var k = i - page * 48
		out.append({"id": list[i].id, "rect": Rect2(x0 + (k % cols) * cw, y0 + (k / cols) * ch, cw - 4, ch - 4)})
	return out


static func _main_attr(h: Dictionary) -> String:
	var s: Dictionary = h.get("stats", {})
	var st := float(s.get("str", 0)) + float(s.get("str_gain", 0)) * 10.0
	var ag := float(s.get("agi", 0)) + float(s.get("agi_gain", 0)) * 10.0
	var inn := float(s.get("intel", 0)) + float(s.get("intel_gain", 0)) * 10.0
	if st >= ag and st >= inn: return "力量"
	if ag >= inn: return "敏捷"
	return "智力"


func _draw_battle() -> void:
	var h: Dictionary = sim.player_hero
	_panel(Rect2(0, 0, 1280, 40))
	var mm: int = int(sim.clock) / 60
	var ss: int = int(sim.clock) % 60
	_label(Vector2(16, 27), "近卫 %d" % sim.score[0].kills, 16, GREEN)
	_label(Vector2(110, 27), "%02d:%02d" % [mm, ss], 17, GOLD)
	_label(Vector2(190, 27), "天灾 %d" % sim.score[1].kills, 16, RED)
	_label(Vector2(290, 27), "第 %d 波  ·  塔 %d:%d  ·  %s" % [
		sim.wave_number, sim.score[0].towers, sim.score[1].towers,
		"夜晚" if (sim.night_left > 0.0 or fmod(sim.clock, 360.0) >= 240.0) else "白天"], 12, Color(0.75, 0.80, 0.78))
	if not h.is_empty():
		_label(Vector2(800, 27), "金币 %d   补刀 %d   击杀 %d/%d   等级 %d" % [
			int(h.gold), int(h.last_hit), int(h.kills), int(h.deaths), int(h.level)], 13, GOLD)
	# Hero status panel
	_panel(Rect2(10, 578, 470, 134))
	if not h.is_empty():
		_label(Vector2(22, 598), "%s  Lv.%d" % [h.name, h.level], 15, GOLD)
		if int(h.skill_points) > 0:
			_label(Vector2(150, 598), "技能点 %d（按 Q/W/E/R 学习）" % h.skill_points, 12, Color(1.0, 0.85, 0.35))
		_bar(Rect2(22, 606, 190, 10), float(h.hp) / maxf(1.0, float(h.max_hp)), Color(0.20, 0.75, 0.30), "%.0f/%.0f" % [h.hp, h.max_hp])
		_bar(Rect2(22, 619, 190, 10), float(h.mp) / maxf(1.0, float(h.max_mp)), Color(0.25, 0.50, 0.92), "%.0f/%.0f" % [h.mp, h.max_mp])
		_bar(Rect2(22, 632, 190, 6), float(h.xp) / maxf(1.0, float(sim.xp_needed(int(h.level)))), Color(0.85, 0.72, 0.28), "")
		_label(Vector2(22, 654), "力 %.0f  敏 %.0f  智 %.0f  攻 %.0f  甲 %.0f  移 %.0f" % [
			h.str, h.agi, h.int, h.dmg, sim.armor_of(h), sim.speed_of(h)], 11, Color(0.8, 0.84, 0.82))
		# Skill slots
		var skill_rects: Array = []
		for i in range(mini(4, h.skills.size())):
			var r := Rect2(226 + i * 60, 594, 54, 50)
			var rank := int(h.ranks[i])
			draw_rect(r, Color(0.14, 0.18, 0.22))
			draw_rect(r, GOLD if int(h.skill_points) > 0 and rank < (4 if i < 3 else 3) else EDGE, false, 1.2)
			_label(r.position + Vector2(6, 17), "QWER"[i], 16, GOLD)
			_label(r.position + Vector2(6, 38), "%d/%s" % [rank, "4" if i < 3 else "3"], 10, TEXT)
			if float(h.cast_cd[i]) > 0.0:
				draw_rect(r, Color(0.0, 0.0, 0.0, 0.55))
				_label(r.position + Vector2(8, 30), "%.0fs" % h.cast_cd[i], 12, Color(1.0, 0.5, 0.4))
			skill_rects.append(r)
		ui["skill_rects"] = skill_rects
		# Inventory
		var bag_rects: Array = []
		for i in range(6):
			var r := Rect2(226 + i * 40, 656, 36, 42)
			draw_rect(r, Color(0.10, 0.13, 0.16))
			draw_rect(r, EDGE, false, 1.0)
			if i < h.bag.size():
				var item: Dictionary = Shop.ITEMS[int(h.bag[i])]
				_label(r.position + Vector2(3, 17), str(item.name).substr(0, 3), 10, GOLD)
			bag_rects.append(r)
		ui["bag_rects"] = bag_rects
	# Buttons
	var btns := [
		{"id": "shop", "rect": Rect2(496, 678, 84, 32), "text": "商店 B"},
		{"id": "scores", "rect": Rect2(584, 678, 84, 32), "text": "战绩 Tab"},
		{"id": "help", "rect": Rect2(672, 678, 84, 32), "text": "帮助 H"},
		{"id": "pause", "rect": Rect2(760, 678, 84, 32), "text": "暂停 P"},
		{"id": "restart", "rect": Rect2(848, 678, 84, 32), "text": "重开 F9"},
	]
	for b in btns:
		_button(b.rect, b.text, bool(ui.get(b.id, false)))
	ui["buttons"] = btns
	# Minimap
	var mr := Rect2(1084, 496, 186, 186)
	_panel(mr)
	ui["minimap"] = mr
	_draw_minimap(mr)
	# Combat log
	_panel(Rect2(980, 48, 290, 208))
	_label(Vector2(992, 66), "战况日志", 13, GOLD)
	var ly := 84.0
	for ev in sim.events.slice(maxi(0, sim.events.size() - 10)):
		_label(Vector2(992, ly), "[%02d] %s" % [int(ev.t), str(ev.text).substr(0, 26)], 10, Color(0.80, 0.83, 0.80))
		ly += 17.0


func _bar(r: Rect2, ratio: float, col: Color, text: String) -> void:
	draw_rect(r, Color(0.04, 0.04, 0.04))
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x * clampf(ratio, 0.0, 1.0), r.size.y), col)
	draw_rect(r, EDGE, false, 0.8)
	if text != "":
		_label(r.position + Vector2(4, r.size.y - 1), text, 9, Color(1, 1, 1), int(r.size.x))


func _draw_minimap(r: Rect2) -> void:
	var k: float = r.size.x / Sim.WORLD
	var origin := r.position
	for lane in Sim.LANES.keys():
		var path: Array = Sim.LANES[lane]
		for i in range(path.size() - 1):
			draw_line(origin + path[i] * k, origin + path[i + 1] * k, Color(0.40, 0.36, 0.27), 2.0)
	draw_line(origin, origin + Vector2(r.size.x, r.size.y), Color(0.15, 0.42, 0.52), 3.0)
	for u in sim.units:
		if not bool(u.alive): continue
		var p: Vector2 = origin + u.pos * k
		var c := Color(0.25, 0.85, 0.40) if int(u.team) == 0 else (Color(0.95, 0.30, 0.28) if int(u.team) == 1 else Color(0.95, 0.75, 0.25))
		if u.kind == "hero": draw_rect(Rect2(p.x - 2.5, p.y - 2.5, 5, 5), c)
		elif u.kind in ["tower", "base", "rax"]: draw_rect(Rect2(p.x - 2, p.y - 2, 4, 4), c)
		elif u.kind == "creep": draw_circle(p, 1.2, c)
	for rune in sim.runes:
		if rune.kind != "": draw_circle(origin + rune.pos * k, 2.5, Color(1, 0.9, 0.3))
	if not sim.player_hero.is_empty():
		var hp: Vector2 = origin + sim.player_hero.pos * k
		draw_arc(hp, 6.0, 0.0, TAU, 16, Color(1, 1, 1), 1.2)


func _draw_shop() -> void:
	var r := Rect2(190, 70, 900, 580)
	_panel(r)
	_label(r.position + Vector2(20, 30), "商店 · 192 件装备 / 92 条合成配方", 19, GOLD)
	var cats: Array = Shop.CATEGORIES
	var cx := 210.0
	var cat_rects: Array = []
	for i in range(cats.size()):
		var cr := Rect2(cx, 108, 92, 30)
		_button(cr, str(cats[i]), int(ui.get("shop_cat", 0)) == i)
		cat_rects.append({"id": i, "rect": cr})
		cx += 98.0
	ui["shop_cat_rects"] = cat_rects
	var ids: Array = []
	var cat := int(ui.get("shop_cat", 0))
	for i in range(Shop.ITEMS.size()):
		if cat < 0 or int(Shop.ITEMS[i].category) == cat:
			ids.append(i)
	var item_rects: Array = []
	var h: Dictionary = sim.player_hero
	for i in range(mini(40, ids.size())):
		var idx: int = ids[i]
		var it: Dictionary = Shop.ITEMS[idx]
		var col := i % 5
		var row := i / 5
		var ir := Rect2(210 + col * 172, 152 + row * 88, 164, 80)
		var afford: bool = not h.is_empty() and int(h.gold) >= int(it.price)
		draw_rect(ir, Color(0.10, 0.14, 0.16))
		draw_rect(ir, GOLD if afford else EDGE, false, 1.0)
		_label(ir.position + Vector2(8, 20), str(it.name), 13, GOLD if afford else TEXT)
		_label(ir.position + Vector2(8, 40), "%d 金" % it.price, 11, Color(0.85, 0.80, 0.55))
		_label(ir.position + Vector2(8, 58), str(it.desc).substr(0, 20), 10, Color(0.70, 0.75, 0.72))
		item_rects.append({"id": idx, "rect": ir})
	ui["shop_item_rects"] = item_rects
	_button(Rect2(1000, 590, 76, 38), "关闭", false)
	ui["shop_close"] = Rect2(1000, 590, 76, 38)


func _draw_scores() -> void:
	var r := Rect2(240, 90, 800, 540)
	_panel(r)
	_label(r.position + Vector2(20, 32), "战绩 · 5v5", 20, GOLD)
	_label(r.position + Vector2(20, 66), "阵营      英雄                  等级  击杀/死亡/助攻  补刀  金钱", 12, Color(0.72, 0.76, 0.74))
	var y := 96.0
	for hero in sim.heroes:
		var c := GREEN if int(hero.team) == 0 else RED
		_label(r.position + Vector2(20, y), "近卫" if int(hero.team) == 0 else "天灾", 12, c)
		_label(r.position + Vector2(88, y), "%s%s" % [hero.name, " (你)" if bool(hero.player) else ""], 12, GOLD if bool(hero.player) else TEXT, 150)
		_label(r.position + Vector2(258, y), "%d" % hero.level, 12, TEXT)
		_label(r.position + Vector2(310, y), "%d / %d / %d" % [hero.kills, hero.deaths, hero.assists], 12, TEXT)
		_label(r.position + Vector2(470, y), "%d" % hero.last_hit, 12, TEXT)
		_label(r.position + Vector2(540, y), "%d" % hero.gold, 12, GOLD)
		y += 34.0
	_button(Rect2(940, 580, 76, 38), "关闭", false)
	ui["scores_close"] = Rect2(940, 580, 76, 38)


func _draw_help() -> void:
	var r := Rect2(310, 100, 660, 520)
	_panel(r)
	_label(r.position + Vector2(22, 34), "操作说明", 20, GOLD)
	var lines := [
		"右键点击地面：移动 / 攻击移动；点击敌人：集火目标",
		"Q / W / E / R：施放技能（指向技能先按快捷键，再左键选目标或落点）",
		"有技能点时按 Q/W/E/R 学习对应技能；大招需 6 级",
		"B：打开商店；点击商品购买并自动合成；点击物品栏出售",
		"Tab：战绩表；H：帮助；P：暂停；F9：同英雄重开；F10：换英雄",
		"小地图点击：移动镜头 / 下达移动指令",
		"",
		"规则：三路推进、正反补、防御塔、兵营、野怪、神符、肉山、买活、",
		"战争迷雾、昼夜交替、192 件装备与 92 条合成配方。",
		"全部 112 名英雄与 448 个技能来自 OpenDotA 6.83d 全量数据表。",
	]
	var y := 76.0
	for line in lines:
		_label(r.position + Vector2(22, y), line, 13, TEXT)
		y += 32.0
	_button(Rect2(880, 560, 70, 38), "关闭", false)
	ui["help_close"] = Rect2(880, 560, 70, 38)


func _draw_over() -> void:
	_panel(Rect2(350, 200, 580, 300), 0.96)
	_label(Vector2(420, 260), sim.winner + " 获胜！", 32, GOLD)
	var h: Dictionary = sim.player_hero
	if not h.is_empty():
		_label(Vector2(420, 310), "你的战绩：击杀 %d / 死亡 %d / 助攻 %d / 补刀 %d / 金钱 %d" % [
			h.kills, h.deaths, h.assists, h.last_hit, h.gold], 14, TEXT)
	_label(Vector2(420, 350), "用时 %02d:%02d  ·  推塔 %d:%d" % [
		int(sim.clock) / 60, int(sim.clock) % 60, sim.score[0].towers, sim.score[1].towers], 13, Color(0.75, 0.80, 0.78))
	_button(Rect2(420, 410, 200, 48), "再来一局（F9）", true)
	ui["over_restart"] = Rect2(420, 410, 200, 48)


func _draw_banner(text: String) -> void:
	draw_rect(Rect2(440, 320, 400, 80), Color(0.05, 0.07, 0.09, 0.9))
	draw_rect(Rect2(440, 320, 400, 80), GOLD, false, 2.0)
	_label(Vector2(500, 368), text, 22, GOLD)
