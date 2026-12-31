extends "res://scenes/hero_lab/paint.gd"

## Roguelike Trial UI overlay & sidebar companion for HeroLab.
const Book := preload("res://scenes/hero_lab/book.gd")
const Gear := preload("res://scenes/hero_lab/gear.gd")
const GearData := preload("res://scenes/hero_lab/gear_data.gd")
const EncounterData := preload("res://scenes/hero_lab/encounter_data.gd")
const Boons := preload("res://scenes/hero_lab/rogue/boons.gd")
const Stage := preload("res://scenes/hero_lab/stage.gd")

const PANEL_RECT := Rect2(304, 74, 960, 630)
var app
var run
var shop_cat := "全部"
var shop_page := 0
var buttons := []


func _ready() -> void:
	setup_font()
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func click(point: Vector2) -> bool:
	for b in buttons:
		if not b.r.has_point(point): continue
		_handle(b.action, b.value)
		return true
	return false


func _handle(action: String, value) -> void:
	if not app.rogue_mode: return
	match action:
		"start_hero", "start_current":
			if run.phase != "draft": return
			run.start_run(app.lab_field.code if action == "start_current" else value, run.seed_value)
			app.stage.aim = Vector2.INF
			app.accumulator = 0.0
		"reroll_seed":
			run.prepare_draft(run.seed_value + 17)
		"claim":
			if run.claim_reward(int(value)):
				app.notify(run.last_notice, 2.5)
		"shop_cat":
			shop_cat = value
			shop_page = 0
		"shop_page":
			shop_page = maxi(0, shop_page + int(value))
		"buy":
			run.buy_item(value)
			app.notify(run.last_notice, 2.2)
		"sell":
			run.sell_item(int(value))
			app.notify(run.last_notice, 2.0)
		"next_stage":
			run.next_stage()
			app.stage.aim = Vector2.INF
			app.accumulator = 0.0
		"retry_seed":
			run.start_run(run.hero_code, run.seed_value)
			app.stage.aim = Vector2.INF
			app.accumulator = 0.0
		"new_draft":
			run.prepare_draft(run.seed_value + 31)
			app.stage.aim = Vector2.INF
			app.accumulator = 0.0
		"to_lab":
			app.inspect_rogue_in_lab()
		"use_item":
			if not run.use_item(int(value), app.stage.aim, app.stage.locked):
				app.notify(app.field.message, 1.8)
		"bottle":
			if not run.drink_bottle():
				app.notify("魔瓶已空", 1.5)
	app.queue_redraw()
	queue_redraw()


func _btn(r: Rect2, label: String, action: String, value = 0, active := false, px := 14, primary := false) -> void:
	var hover: bool = r.has_point(app.mouse) and not app.modal.visible
	var fill := Color("274942") if active else (Color("29414c") if hover else PLATE)
	var tint := GREEN if active else (WHITE if hover else Color("cfdfdf"))
	var edge := Color("529f88") if active else (WASH if hover else HAIR)
	if primary:
		fill = Color("ffdd95") if hover else GOLD
		edge = fill
		tint = DARK
	panel(r, fill, edge)
	center(r.grow(-3), label, px, tint, primary)
	buttons.append({"r": r, "action": action, "value": value})


func _draw() -> void:
	if app == null or run == null or not app.rogue_mode: return
	buttons.clear()
	_draw_sidebar()
	match run.phase:
		"draft": _draw_draft()
		"reward": _draw_reward()
		"victory", "defeat": _draw_summary()


func _draw_sidebar() -> void:
	panel(Rect2(16, 74, 274, 630), PANEL, HAIR)
	write(28, 102, "6.83d 肉鸽试炼", 19, GOLD, 165, HORIZONTAL_ALIGNMENT_LEFT, true)
	write(194, 102, "种子 %d" % run.seed_value, 13, MUTED, 84, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(26, 114), Vector2(278, 114), HAIR)

	# Run metrics
	var hname: String = Book.HEROES[run.hero_code].name if run.phase != "draft" else "待选英雄"
	write(28, 138, "%s   Lv.%d" % [hname, run.level], 16, WHITE, 160)
	write(190, 138, "%d 金" % run.gold, 16, GOLD, 88, HORIZONTAL_ALIGNMENT_RIGHT)

	# 8-stage progress list
	write(28, 164, "试炼进度（8 关 · 3 幕）", 13, MUTED, 240)
	for i in EncounterData.STAGES.size():
		var st: Dictionary = EncounterData.STAGES[i]
		var y := 174 + i * 27
		var r := Rect2(26, y, 254, 24)
		var is_cur: bool = (run.phase in ["combat", "reward"] and i == run.stage)
		var cleared: bool = (run.phase == "victory") or (i < run.stage) or (run.phase == "reward" and i == run.stage)
		var bg := Color("23453d") if is_cur else (Color("17282f") if cleared else DARK)
		panel(r, bg, GREEN if is_cur else HAIR)
		var mark := "✓" if cleared else ("▶" if is_cur else str(i + 1))
		write(34, y + 17, mark, 13, GREEN if cleared else (GOLD if is_cur else MUTED), 20)
		write(56, y + 17, st.name, 13, WHITE if is_cur or cleared else MUTED, 175)
		var tag := "Boss" if st.kind in ["boss", "final"] else ("精英" if st.kind == "elite" else "")
		if tag != "":
			write(232, y + 17, tag, 12, RED if st.kind == "final" else GOLD, 42, HORIZONTAL_ALIGNMENT_RIGHT)

	# Equipped 6 slots (clickable to use active in combat or sell in reward)
	write(28, 412, "装备栏（%d / 6）· Alt+1~6" % app.field.hero.items.size(), 13, MUTED, 245)
	for i in 6:
		var col := i % 2
		var row := i / 2
		var sr := Rect2(26 + col * 129, 422 + row * 34, 124, 30)
		if i < app.field.hero.items.size():
			var slot: Dictionary = app.field.hero.items[i]
			var def: Dictionary = GearData.ITEMS[slot.id]
			var cd: float = Gear.remaining(app.field, slot)
			var text := "%d %s" % [i + 1, def.name.left(5)]
			if cd > 0.05: text = "%d %.0fs" % [i + 1, cd]
			var act := "use_item" if run.phase == "combat" else ("sell" if run.phase == "reward" else "")
			if act != "":
				_btn(sr, text, act, i, def.has("active") and cd <= 0.05, 12)
			else:
				panel(sr, PLATE, HAIR)
				center(sr, text, 12, WHITE)
		else:
			panel(sr, DARK, HAIR)
			center(sr, "空槽 %d" % (i + 1), 12, MUTED)

	# Active blessings summary
	var boon_names := PackedStringArray()
	for bid in run.boons:
		if Boons.POOL.has(bid): boon_names.append(Boons.POOL[bid].name)
	write(28, 544, "祝福：" + (" · ".join(boon_names) if not boon_names.is_empty() else "暂无"), 12, BLUE, 250)
	if run.aegis_ready:
		write(28, 564, "★ 不朽之守护就绪（阵亡自动复活）", 12, GOLD, 250)

	# Bottom sidebar shortcuts
	draw_line(Vector2(26, 582), Vector2(278, 582), HAIR)
	if run.phase != "draft":
		_btn(Rect2(26, 594, 254, 42), "带当前配置进训练场复核", "to_lab", 0, false, 14, true)
	_btn(Rect2(26, 646, 254, 42), "重选英雄 / 新开一局", "new_draft", 0, false, 14)


func _draw_draft() -> void:
	panel(PANEL_RECT, PANEL, HAIR)
	panel(Rect2(304, 74, 960, 3), GOLD)
	write(334, 118, "选择出战英雄 · 6.83d 肉鸽试炼", 24, WHITE, 520, HORIZONTAL_ALIGNMENT_LEFT, true)
	write(334, 148, "8 关 3 幕实战验证：野怪技能打断、魔免远古、6.83d 敌方英雄首领与 33 件核心装备合成。", 15, MUTED, 760)
	_btn(Rect2(1070, 96, 166, 38), "换一批种子 (%d)" % run.seed_value, "reroll_seed", 0, false, 14)

	for i in range(run.draft_choices.size()):
		var code: String = run.draft_choices[i]
		var h: Dictionary = Book.HEROES[code]
		var card := Rect2(334 + i * 308, 178, 290, 360)
		panel(card, PLATE, ACCENT[h.attribute])
		draw_picture(Stage.figure(code, ""), Rect2(card.position.x + 95, card.position.y + 18, 100, 100))
		center(Rect2(card.position.x + 12, card.position.y + 124, 266, 28), h.name, 20, WHITE, true)
		center(Rect2(card.position.x + 12, card.position.y + 150, 266, 22), "%s · %s · %s" % [h.attribute, h.team, h.title], 13, ACCENT[h.attribute])
		for si in 4:
			var sk: Dictionary = h.skills[si]
			var sy := card.position.y + 184 + si * 28
			draw_picture(app.skill_icon(sk.id), Rect2(card.position.x + 20, sy, 22, 22))
			write(card.position.x + 50, sy + 16, sk.name, 14, WHITE, 170)
			write(card.position.x + 225, sy + 16, sk.key if sk.key != "" else "被动", 13, GOLD if sk.key != "" else MUTED, 45, HORIZONTAL_ALIGNMENT_RIGHT)
		_btn(Rect2(card.position.x + 26, card.end.y - 54, 238, 40), "选择 %s 出战" % h.name, "start_hero", code, false, 15, i == 0)

	# Option to launch with ANY hero currently selected in Training Lab
	var cur: Dictionary = Book.HEROES[app.lab_field.code]
	panel(Rect2(334, 560, 906, 114), DARK, HAIR)
	write(356, 596, "想验证全部 112 名英雄中的特定角色？", 16, GOLD, 480)
	write(356, 626, "可先切回「训练场」选定任意英雄，再点右侧按钮直接带入 8 关试炼（3 级起步 + 625 金）。", 14, MUTED, 580)
	_btn(Rect2(954, 590, 262, 54), "用当前训练英雄（%s）开局" % cur.name, "start_current", 0, true, 15)


func _draw_reward() -> void:
	panel(PANEL_RECT, PANEL, HAIR)
	panel(Rect2(304, 74, 960, 3), GREEN)
	var st: Dictionary = EncounterData.STAGES[run.stage]
	write(332, 112, "%s · 通关整备" % st.name, 22, GREEN, 520, HORIZONTAL_ALIGNMENT_LEFT, true)
	write(860, 112, "Lv.%d   |   持有 %d 金   |   装备 %d/6" % [run.level, run.gold, app.field.hero.items.size()], 16, GOLD, 380, HORIZONTAL_ALIGNMENT_RIGHT)
	write(332, 138, run.last_notice, 14, WHITE, 880)

	# Section 1: 3-choice reward (boons or free item drop)
	write(332, 168, "一、战利品三选一" + ("（已领取）" if run.reward_claimed else "（免费选 1 项）"), 15, GOLD, 400)
	for i in range(run.reward_offers.size()):
		var off: Dictionary = run.reward_offers[i]
		var r := Rect2(332 + i * 308, 178, 294, 92)
		panel(r, DARK if run.reward_claimed else PLATE, HAIR if run.reward_claimed else GREEN)
		write(r.position.x + 12, r.position.y + 24, off.title, 15, GOLD if off.kind == "item" else GREEN, 270, HORIZONTAL_ALIGNMENT_LEFT, true)
		write(r.position.x + 12, r.position.y + 46, off.desc.left(26), 12, WHITE, 270)
		if off.desc.length() > 26:
			write(r.position.x + 12, r.position.y + 64, off.desc.substr(26, 26), 12, MUTED, 270)
		if not run.reward_claimed:
			_btn(Rect2(r.end.x - 76, r.end.y - 34, 66, 26), "领取", "claim", i, true, 13)

	# Section 2: 6.83d Shop with upgrade discount synthesis
	write(332, 296, "二、6.83d 商店（支持散件自动补差价合成 · 点左侧装备栏可 50% 出售）", 15, BLUE, 700)
	for ci in GearData.CATEGORIES.size():
		var c: String = GearData.CATEGORIES[ci]
		_btn(Rect2(332 + ci * 96, 308, 90, 28), c, "shop_cat", c, shop_cat == c, 13)
	var pool := GearData.list(shop_cat)
	var per_page := 8
	var pages := maxi(1, ceili(pool.size() / float(per_page)))
	shop_page = clampi(shop_page, 0, pages - 1)
	var start_i := shop_page * per_page
	if pages > 1:
		if shop_page > 0: _btn(Rect2(1062, 308, 56, 28), "上页", "shop_page", -1, false, 12)
		center(Rect2(1122, 308, 56, 28), "%d/%d" % [shop_page + 1, pages], 13, MUTED)
		if shop_page < pages - 1: _btn(Rect2(1182, 308, 56, 28), "下页", "shop_page", 1, false, 12)

	for idx in mini(per_page, pool.size() - start_i):
		var id: String = pool[start_i + idx]
		var def: Dictionary = GearData.ITEMS[id]
		var quote := GearData.upgrade_cost(id, app.field.hero_items)
		var cost: int = int(quote.cost)
		var can_buy: bool = run.gold >= cost and (not quote.consumed.is_empty() or app.field.hero_items.size() < 6)
		var col := idx % 2
		var row := idx / 2
		var r := Rect2(332 + col * 462, 344 + row * 68, 448, 60)
		panel(r, PLATE, GREEN if can_buy else HAIR)
		write(r.position.x + 12, r.position.y + 22, def.name, 15, WHITE, 160, HORIZONTAL_ALIGNMENT_LEFT, true)
		var price_text := "%d 金%s" % [cost, "（抵扣）" if not quote.consumed.is_empty() else ""]
		write(r.position.x + 178, r.position.y + 22, price_text, 13, GOLD if can_buy else MUTED, 145)
		write(r.position.x + 12, r.position.y + 44, def.desc, 12, MUTED, 354)
		_btn(Rect2(r.end.x - 74, r.position.y + 12, 64, 34), "购买" if quote.consumed.is_empty() else "合成", "buy", id, can_buy, 13)

	# Next stage launch button
	var next_st: Dictionary = EncounterData.STAGES[run.stage + 1]
	write(332, 666, "下一关：%s — %s" % [next_st.name, next_st.hint], 13, GOLD, 640)
	_btn(Rect2(1010, 636, 232, 50), "进入第 %d 关  →" % (run.stage + 2), "next_stage", 0, false, 16, true)


func _draw_summary() -> void:
	var won: bool = (run.phase == "victory")
	panel(PANEL_RECT, PANEL, GREEN if won else RED)
	panel(Rect2(304, 74, 960, 4), GREEN if won else RED)
	var h: Dictionary = Book.HEROES[run.hero_code]
	write(334, 122, "试炼通关！" if won else "试炼阵亡", 28, GREEN if won else RED, 300, HORIZONTAL_ALIGNMENT_LEFT, true)
	write(334, 154, "%s · Lv.%d · 种子 %d · 总用时 %.1f 秒 · 击杀 %d · 施法 %d · 用装 %d" % [
		h.name, run.level, run.seed_value, run.total_time, run.total_kills, run.total_casts, run.total_item_uses
	], 15, WHITE, 880)

	# Per-stage breakdown
	write(334, 192, "逐关验证记录", 16, GOLD, 200)
	for i in range(run.stage_log.size()):
		var row: Dictionary = run.stage_log[i]
		var y: int = 206 + i * 42
		panel(Rect2(334, y, 900, 36), PLATE, HAIR)
		write(348, y + 24, row.name, 14, WHITE, 240)
		write(600, y + 24, row.result, 14, GREEN if row.result == "通关" else RED, 70)
		write(680, y + 24, "耗时 %.1f 秒" % float(row.time), 14, MUTED, 120)
		write(810, y + 24, "余血 %d%%" % int(row.hp_pct), 14, GREEN if int(row.hp_pct) >= 40 else RED, 100)
		write(920, y + 24, "承伤 %.0f" % float(row.received), 14, BLUE, 120)
		if row.has("gold"):
			write(1050, y + 24, "+%d 金 / +%d 经" % [int(row.gold), int(row.xp)], 13, GOLD, 170)

	_btn(Rect2(334, 626, 200, 50), "同种子重开", "retry_seed", 0, true, 16)
	_btn(Rect2(554, 626, 220, 50), "换英雄新开一局", "new_draft", 0, false, 16)
	_btn(Rect2(794, 626, 260, 50), "带本局配置进训练场复核", "to_lab", 0, false, 15, true)
