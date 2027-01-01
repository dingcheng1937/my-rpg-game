extends "res://prototypes/skills/hud.gd"
## Draw at the same 1280x720 logical resolution as the combat HUD. Keyboard
## focus, hover and mouse hit-testing all share the same choice rectangles.

const Run = preload("res://prototypes/expedition/run.gd")
const Field = Run.Field
const Phase = Run.Phase
const Actors = preload("res://prototypes/combat/fighters.gd")
const FIRE = preload("res://Sprites/FX/Particle/Fire.png")
const ICONS := [
	preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Hook.png"),
	preload("res://Sprites/Ui/Skill Icon/Spell/Heal.png"),
	preload("res://Sprites/Ui/Skill Icon/Spell/OrbDarkness.png"),
	preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Guard.png"),
	preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Arrow.png"),
	preload("res://Sprites/Ui/Skill Icon/Spell/AttackUpgrade.png"),
	preload("res://Sprites/Ui/Skill Icon/Job & Action/Sing.png"),
	preload("res://Sprites/Ui/Skill Icon/Spell/Explosion.png")
]
const CORAL := Color("ff9e77")
const VIOLET := Color("d1b6ff")
const ACCENTS := [GOLD, MINT, VIOLET, MINT, GOLD, CORAL, VIOLET, CORAL]
const SHADE := Color("091d29")
const START := Rect2(112, 417, 310, 68)
const AGAIN := Rect2(482, 586, 316, 62)
var focus_index := 0
var _display := SystemFont.new()
var _time := 0.0
var _age := 0.0


func _ready() -> void:
	super._ready()
	_display.font_names = PackedStringArray(["STXingkai", "KaiTi", "STKaiti", "Microsoft YaHei", "Noto Serif CJK SC"])


func reset_focus() -> void:
	focus_index = 0
	_age = 0.0
	queue_redraw()


func count() -> int:
	if game.paused or game.run.phase == Phase.FORK: return 2
	return 3 if game.run.phase == Phase.REWARD else 1


func cycle(direction: int) -> void:
	focus_index = posmod(focus_index + direction, count())


func choice(i: int) -> Rect2:
	if game.paused: return Rect2(364 + i * 284, 522, 268, 58)
	match game.run.phase:
		Phase.TITLE: return START
		Phase.REWARD: return Rect2(128 + 347 * i, 181, 330, 304)
		Phase.FORK: return Rect2(212 + 440 * i, 181, 416, 304)
		_: return AGAIN


func choice_at(p: Vector2) -> int:
	for i in count():
		if choice(i).has_point(p): return i
	return -1


func _process(delta: float) -> void:
	if not visible: return
	_time += delta
	_age += delta
	queue_redraw()


func _diamond(p: Vector2, size: float, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p - Vector2(size, 0), p - Vector2(0, size),
			p + Vector2(size, 0), p + Vector2(0, size)]), tint)


func _button(index: int, label: String, key: String, tint := GOLD) -> void:
	var r := choice(index)
	var active := index == focus_index
	var fill := tint if active else Color("214047")
	var fg := SHADE if active else LIGHT
	draw_rect(Rect2(r.position + Vector2(0, 5), r.size), SHADE)
	draw_rect(r, SHADE)
	draw_rect(r.grow(-2), fill)
	draw_rect(r.grow(-6), fill.darkened(0.25) if active else Color("557579"), false, 2)
	draw_rect(Rect2(r.position + Vector2(3, 2), Vector2(r.size.x - 6, 3)), fill.lightened(0.4))
	var y := r.get_center().y
	var x := r.position.x
	if key:
		draw_rect(Rect2(x + 23, y - 14, 60, 28), Color(SHADE, 0.86))
		_center(key, x + 23, y + 6, 60, 15, tint)
		_center(label, x + 85, y + 8, r.size.x - 130, 21, fg)
	else:
		_center(label, x, y + 7, r.size.x, 19, fg)
	if active:
		var p := Vector2(r.end.x - 30 + roundf(3 * sin(_time * 4)), y)
		draw_polyline(PackedVector2Array([p - Vector2(6, 9), p + Vector2(3, 0), p - Vector2(6, -9)]), fg, 4)


func _title() -> void:
	_text("烬 林    /    三 人 小 队", Vector2(116, 137), 17, GOLD, true)
	draw_line(Vector2(303, 130), Vector2(461, 130), Color(GOLD, 0.68), 2)
	_diamond(Vector2(466, 130), 5, GOLD)
	var title := "松风远征"
	draw_string(_display, Vector2(103, 264), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 111, Color("080f1c"))
	draw_string_outline(_display, Vector2(103, 257), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 111, 3, LIGHT)
	draw_string(_display, Vector2(103, 257), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 111, LIGHT)
	_text("带着弓手与两名剑士，夺回北境隘口。", Vector2(114, 330), 21, LIGHT, true)
	_text("战后选取强化，带伤前行。全队阵亡则远征结束。", Vector2(114, 370), 17, MUTED)
	_button(0, "踏上远征", "Enter")
	_text("右键下令     Q W E  施法     P  暂停", Vector2(115, 530), 16, MUTED)
	_text("F11  全屏       M  " + ("开启音效" if game.muted else "静音"), Vector2(45, 677), 15, MUTED)


func _heading(title: String, subtitle: String, tint := LIGHT) -> void:
	for sign_x in [-1, 1]:
		var start := Vector2(640 + sign_x * 147, 81)
		_diamond(start, 6, GOLD)
		draw_line(start, start + Vector2(116 * sign_x, 0), Color(GOLD, 0.55), 2)
	_center(title, 0, 97, 1280, 39, tint)
	_center(subtitle, 0, 141, 1280, 18, LIGHT)


func _frame(index: int, tint: Color) -> void:
	var r := choice(index)
	var active := index == focus_index
	_panel(r)
	draw_rect(r.grow(-6), Color("203a42").lerp(tint, 0.075) if active else Color("162f38"))
	draw_rect(r.grow(-2), tint if active else Color("577074"), false, 3 if active else 1)
	if active:
		for dx in [1, -1]:
			for dy in [1, -1]:
				var p := r.get_center() + (r.size / 2 - Vector2(5, 5)) * Vector2(dx, dy)
				_diamond(p, 6, tint)
	var key := Rect2(r.position + Vector2(18, 18), Vector2(32, 32))
	draw_rect(key, tint if active else SHADE)
	_center(str(index + 1), key.position.x, key.position.y + 23, 32, 18, SHADE if active else LIGHT)
	var bar := Rect2(r.position.x + 14, r.end.y - 54, r.size.x - 28, 40)
	draw_rect(bar, tint if active else SHADE)
	var text := "选取强化" if game.run.phase == Phase.REWARD else ("前往营火" if index == 0 else "迎战精锐")
	_center(text, bar.position.x, bar.position.y + 27, bar.size.x, 17, SHADE if active else MUTED)


func _portrait(id: int, p: Vector2, side := 48) -> void:
	var skin: Texture2D = Actors.SKINS[id][0]
	draw_texture_rect_region(skin, Rect2(p, Vector2(side, side)), Rect2(0, 0, 16, 16))


func _squad(run: Run) -> void:
	_panel(Rect2(128, 511, 1024, 104))
	for i in 3:
		var x := 154 + i * 200
		_portrait(i, Vector2(x, 539))
		var hp := run.health[i]
		var cap: int = Field.MAX_HP[i]
		var tint := MINT if hp > cap * 0.35 else CORAL
		_text(["弓手", "剑士", "剑士"][i], Vector2(x + 57, 553), 16, LIGHT, true)
		_text("%d/%d" % [hp, cap], Vector2(x + 103, 553), 15, tint)
		draw_rect(Rect2(x + 57, 570, 116, 8), SHADE)
		draw_rect(Rect2(x + 57, 570, 116 * hp / float(cap), 8), tint)
	draw_line(Vector2(757, 531), Vector2(757, 595), Color("577074"))
	_text("已有强化", Vector2(784, 551), 15, MUTED)
	_text(_names(run), Vector2(784, 583), 18, GOLD, true)
	_center("数字键或点击选择      方向键切换  /  Enter 确认      过关时每人至少恢复至 30% 生命", 0, 666, 1280, 16, MUTED)


func _names(run: Run) -> String:
	if run.boons.is_empty(): return "尚未获得"
	var names := PackedStringArray()
	for id in run.boons: names.append(Field.BOONS[id][0])
	return "   ·   ".join(names)


func _reward(run: Run) -> void:
	var last: Dictionary = run.logbook.back()
	_heading("挑选强化", "%s胜利    ·    %.1f 秒    ·    战后剩余 %d 生命    ·    选一项带到本局结束" % [
			Field.STAGES[last.stage], last.seconds, last.hp])
	for i in 3:
		var id := run.offers[i]
		var info: Array = Field.BOONS[id]
		var tint: Color = ACCENTS[id]
		var r := choice(i)
		var x := r.position.x
		var center := Vector2(r.get_center().x, 258)
		_frame(i, tint)
		_center(info[1], x + 241, 220, 76, 15, tint)
		if focus_index == i:
			center.y += roundf(3 * sin(_time * 3))
			_diamond(center, 63, Color(tint, 0.09))
			for sign_x in [-1, 1]:
				_diamond(center + Vector2(sign_x * 71, 0), 4, tint)
		draw_texture_rect(ICONS[id], Rect2(center - Vector2(36, 36), Vector2(72, 72)), false)
		_center(info[0], x, 341, r.size.x, 26, tint)
		_center(info[2], x, 379, r.size.x, 17, MUTED)
		_center(info[3], x, 407, r.size.x, 17, LIGHT)
	_squad(run)


func _fork(run: Run) -> void:
	_heading("山路分岔", "前方就是隘口。整队休息，或带伤挑战精锐，多拿一项强化。")
	var missing := 0
	for i in 3: missing += Field.MAX_HP[i] - run.health[i]
	for i in 2:
		var r := choice(i)
		var x := r.position.x
		var tint := MINT if i == 0 else CORAL
		_frame(i, tint)
		if i == 0:
			var frame := int(_time * 9) % 6
			draw_texture_rect_region(FIRE, Rect2(x + 168, 205, 80, 102), Rect2(frame * 8, 0, 8, 12))
		else:
			_portrait(3, Vector2(x + 160, 210 + 2 * roundf(sin(_time * 4))), 96)
		_center("松林营火" if i == 0 else "赤旗精锐", x, 341, r.size.x, 26, tint)
		var healing := "全队回满生命，共回复 %d 点" % missing if missing else "小队已满血，无需再战"
		_center(healing if i == 0 else "保留当前生命，迎战两翼伏兵", x, 379, r.size.x, 17, LIGHT)
		_center("带两项强化，直接进入决战" if i == 0 else "胜利后再选一项强化，然后决战", x, 407, r.size.x, 17, LIGHT)
	_squad(run)


func _report(run: Run) -> void:
	var won := run.phase == Phase.VICTORY
	var elite := run.route == Run.Route.ELITE
	var route: String = ["未至岔路", "营火休整", "挑战精锐"][run.route]
	var total := 0.0
	for entry in run.logbook: total += entry.seconds
	var title := "夺旗凯旋" if elite else "隘口大捷"
	_heading(title if won else "远征落败", "%s    ·    共 %d 战    ·    战斗用时 %.1f 秒" % [
			route, run.logbook.size(), total], GOLD if won else CORAL)
	var box := Rect2(163, 179, 954, 369)
	_panel(box)
	var columns := [193, 380, 500, 630, 722, 814, 904]
	var widths := [186, 112, 128, 90, 90, 90, 174]
	var headings := ["关卡", "战果", "用时", "避开", "打断", "中招", "战后生命"]
	for j in columns.size(): _center(headings[j], columns[j], 224, widths[j], 16, MUTED)
	for i in run.logbook.size():
		var entry := run.logbook[i]
		var y := 271 + i * 50
		if i % 2 == 0: draw_rect(Rect2(181, y - 30, 918, 46), Color("142d34"))
		var values := [Field.STAGES[entry.stage], "胜利" if entry.won else "团灭", "%.2f 秒" % entry.seconds,
			str(entry.dodges), str(entry.interrupts), str(entry.strikes), "%d / 470" % entry.hp]
		for j in columns.size():
			var tint := LIGHT if j != 1 else (MINT if entry.won else CORAL)
			_center(values[j], columns[j], y, widths[j], 18, tint)
	draw_line(Vector2(194, 455), Vector2(1084, 455), Color("496467"))
	_text("本局强化", Vector2(215, 507), 17, MUTED)
	_text(_names(run), Vector2(325, 507), 19, GOLD, true)
	_text("种子  %d" % run.seed_value, Vector2(860, 506), 15, MUTED)
	_button(0, "再来一局", "Enter")
	var lesson := [
		"等两名冲锋兵靠近，按 E 后左键点在他们中间。按 V 可切换半速。",
		"用飞钩把游弓手拉到队伍身边，再按 Ctrl + A 集火。",
		"赤旗精锐从两侧突进。黑洞拦住一侧，另一侧靠走位躲开。",
		"留一招给北侧援军。箭雨离弦后仍会落下，用闪烁离开橙圈。"
	]
	_center("重新出发将清空战损和强化，重新抽取奖励" if won else lesson[run.field.stage], 0, 687, 1280, 16, MUTED)


func _pause_menu(run: Run) -> void:
	_panel(Rect2(248, 86, 784, 553))
	_center("放弃本局？" if game.confirming else "战斗暂停", 248, 162, 784, 32, GOLD)
	_center("放弃后将清空战损、路线和强化" if game.confirming else Field.STAGES[run.field.stage],
			248, 202, 784, 18, LIGHT)
	var tips := [
		"右键移动或集火    1 / 2 / 3 选人    Ctrl + A 全选    Tab 选回弓手",
		"Q 飞钩拉回    W 闪烁躲招    E 黑洞聚怪    左键确认    右键取消",
		"V 切换半速    M 音效    F11 全屏    P 或 Esc 继续"
	]
	for i in tips.size(): _center(tips[i], 248, 249 + i * 34, 784, 17, LIGHT)
	draw_line(Vector2(306, 344), Vector2(974, 344), Color("496467"))
	if run.boons.is_empty():
		_center("前哨战后可以挑选第一项强化", 248, 423, 784, 18, MUTED)
	for i in run.boons.size():
		var id := run.boons[i]
		var info: Array = Field.BOONS[id]
		var y := 389 + 43 * i
		draw_texture_rect(ICONS[id], Rect2(326, y - 25, 32, 32), false)
		_text(info[0], Vector2(380, y), 17, ACCENTS[id], true)
		_text(info[2] + "，" + info[3], Vector2(471, y), 16, LIGHT)
	_button(0, "继续战斗", "")
	_button(1, "确认重新出发" if game.confirming else "放弃并重开", "", CORAL)


func _draw() -> void:
	if not game: return
	var run: Run = game.run
	if game.paused:
		draw_rect(Rect2(0, 0, 1280, 720), Color(SHADE, 0.73))
		_pause_menu(run)
		return
	if run.phase == Phase.TITLE:
		_title()
		return
	draw_rect(Rect2(0, 0, 1280, 720), Color(SHADE, 0.78))
	match run.phase:
		Phase.REWARD: _reward(run)
		Phase.FORK: _fork(run)
		Phase.VICTORY, Phase.DEFEAT: _report(run)
	if _age < 0.16:
		draw_rect(Rect2(0, 0, 1280, 720), Color(SHADE, 0.5 * (1.0 - _age / 0.16)))
