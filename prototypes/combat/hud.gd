extends "res://prototypes/controls/hud.gd"
## Keep the attack cue tied to the actual simulation, including early cancels.

const MODES := Rect2(345, 18, 510, 54)
const WEAPON := Rect2(913, 18, 175, 54)
const SOUND := Rect2(1100, 18, 54, 54)
const READOUT := Rect2(172, 562, 936, 70)
const CORAL := Color("ff9478")
const MUTED := Color("adc6bd")
const DRILLS := ["木桩练习", "追击走砍", "小队交战"]
const PROMPTS := [
	"右键木桩连续攻击，出箭后右键地面走位",
	"下令后追兵开始接近，边打边退避开攻击",
	"三人已全选，右键敌人集火，或按 A 再点地面",
]


func covers(point: Vector2) -> bool:
	for area in [TITLE, MODES, WEAPON, SOUND, RESET, FOOTER, READOUT]:
		if area.has_point(point): return true
	return false


func _tab(i: int) -> Rect2:
	return Rect2(352 + 166 * i, 24, 164, 42)


func button_at(point: Vector2) -> String:
	for i in 3:
		if _tab(i).has_point(point): return str(i)
	if WEAPON.has_point(point): return "weapon"
	if SOUND.has_point(point): return "sound"
	if RESET.has_point(point): return "reset"
	if ALL.has_point(point): return "all"
	return ""


func _center(value: String, x: float, y: float, w: float, size: int, tint: Color) -> void:
	draw_string(_bold, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_CENTER, w, size, tint)


func _bar(x: int, y: int, width: int, value: float, tint: Color) -> void:
	draw_rect(Rect2(x, y, width, 7), INK)
	draw_rect(Rect2(x, y, roundi(width * clampf(value, 0, 1)), 7), tint)


func _top(hover: String) -> void:
	_panel(TITLE)
	# Crossed blades, drawn on a three-pixel grid.
	for s in [-1, 1]:
		for i in range(-5, 6):
			var tint := GOLD if i < -2 else (MINT if s == 1 else LIGHT)
			draw_rect(Rect2(54 + i * s * 3, 44 - i * 3, 5, 5), tint)
		draw_rect(Rect2(39 if s == 1 else 61, 53, 12, 4), GOLD)
	_text("松风演武场", Vector2(86, 53), 21, LIGHT, true)
	_text("基础战斗", Vector2(206, 51), 15, MINT)
	_panel(MODES)
	for i in 3:
		var r := _tab(i)
		var active: bool = game.battle.drill == i
		if active or hover == str(i): draw_rect(r, MINT if active else Color("365154"))
		_text("F%d" % (i + 1), r.position + Vector2(24, 27), 15, INK if active else GOLD, true)
		_text(DRILLS[i], r.position + Vector2(61, 28), 17, INK if active else LIGHT, true)
	for item in [[WEAPON, "weapon"], [SOUND, "sound"], [RESET, "reset"]]:
		_panel(item[0])
		if hover == item[1]: draw_rect(item[0].grow(-6), Color("365154"))
	if game.battle.party == 1:
		_text("Tab", Vector2(938, 51), 16, GOLD, true)
		_text("弓手" if game.battle.bow else "剑士", Vector2(985, 52), 18, LIGHT, true)
		_text("⇄", Vector2(1043, 51), 20, MINT, true)
	else:
		_center("双剑士  ·  弓手", WEAPON.position.x, 51, WEAPON.size.x, 16, LIGHT)
	var c := Vector2(1125, 45)
	draw_rect(Rect2(c - Vector2(9, 4), Vector2(6, 8)), LIGHT)
	for i in 6: draw_rect(Rect2(c.x - 3 + i, c.y - 4 - i, 1, 8 + 2 * i), LIGHT)
	if game.muted:
		draw_line(c + Vector2(6, -4), c + Vector2(14, 4), CORAL, 2)
		draw_line(c + Vector2(6, 4), c + Vector2(14, -4), CORAL, 2)
	else:
		for r in [8, 13]: draw_arc(c, r, -0.72, 0.72, 8, MINT, 2)
	_text("R", Vector2(1184, 52), 17, GOLD, true)
	_text("重置", Vector2(1206, 52), 17, LIGHT, true)


func _stats() -> void:
	_panel(READOUT)
	var b = game.battle
	var id: int = game.selected.front() if not game.selected.is_empty() else 0
	var u: Dictionary = b.units[id]
	_text(u.name, Vector2(195, 594), 17, LIGHT, true)
	_text("%d / %d" % [u.hp, u.max_hp], Vector2(248, 594), 15, MUTED)
	_bar(195, 607, 139, u.hp / float(u.max_hp), MINT)
	var label := "准备就绪"
	var tint := MINT
	var progress := 1.0
	# Core.attack includes the first tick of the next windup in its timer.
	var recovery := maxf(0, u.timer - 1.0 / Engine.physics_ticks_per_second)
	if u.hp <= 0:
		label = "已倒下"
		tint = CORAL
		progress = 0.0
	elif b.result != "":
		label = "练习结束"
	elif u.windup > 0:
		label = "前摇 · 蓄力" if u.bow else "前摇 · 举剑"
		tint = GOLD
		progress = u.windup
	elif u.timer > 0.000001:
		label = "已出箭 · 可移动" if u.bow else "已出剑 · 可移动"
		progress = 1.0 - recovery / (u.stats.period - u.stats.point)
	elif u.intent == "stop": label = "已停止"
	elif u.order == "move": label = "追击中" if u.target != -1 else "移动中"
	elif u.order == "attack": label = "瞄准中"
	_text(label, Vector2(380, 594), 16, tint, true)
	if b.result == "" and u.hp > 0:
		var remain: float = recovery if u.timer > 0.000001 else (1.0 - maxf(0.0, u.windup)) * u.stats.point
		var timing := "%.2f 秒" % remain
		if u.timer <= 0.000001 and u.windup <= 0: timing = "前摇 " + timing
		draw_string(_plain, Vector2(512, 594), timing, HORIZONTAL_ALIGNMENT_RIGHT, 102, 14, MUTED)
	_bar(380, 607, 234, progress, tint)
	for x in [357, 637]: draw_line(Vector2(x, 577), Vector2(x, 617), Color("446160"))
	var interval := "—" if u.gap == 0 else "%.2f 秒" % u.gap
	var labels := ["出手间隔", "命中", "伤害", "取消"]
	var values := [interval, str(b.hits), str(b.damage), str(b.cancels)]
	for i in 4:
		var x := 647 + 111 * i
		_center(labels[i], x, 589, 111, 13, MUTED)
		_center(values[i], x, 615, 111, 19, CORAL if i == 3 and b.cancels else LIGHT)


func _guide(hover: String) -> void:
	var b = game.battle
	var label := ""
	var tint := LIGHT
	if not b.started:
		label = PROMPTS[b.drill]
		if not b.bow and b.party == 1 and b.drill == 0: label = "右键木桩接近并攻击，出剑后点地后撤"
	if _remaining > 0 and _message != "": label = _message
	if game.aiming:
		label = "左键点地面沿路攻击，点敌人集火    右键取消"
		tint = GOLD
	if b.result != "":
		label = "%s    %.1f 秒    按 R 再来一局" % ["胜利" if b.result == "won" else "落败", b.elapsed]
		tint = MINT if b.result == "won" else CORAL
	if hover == "all": label = "全选队员    Ctrl + A"
	elif hover == "reset": label = "重新开始当前练习"
	elif hover == "weapon":
		label = "切换弓手或剑士，并重置本局" if b.party == 1 else "小队固定为一名弓手和两名剑士"
	elif hover == "sound": label = "音效开关    M"
	elif hover != "": label = PROMPTS[int(hover)]
	elif READOUT.has_point(game.pointer):
		label = "左侧为首位选中队员，右侧统计全队命中、伤害和前摇取消"
	if label == "": return
	var w := _bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 42
	draw_rect(Rect2(640 - w / 2, 88, w, 39), Color(INK, 0.93))
	_center(label, 640 - w / 2, 113, w, 16, tint)


func _draw() -> void:
	if not game: return
	var hover := button_at(game.pointer)
	_top(hover)
	_stats()
	_panel(FOOTER)
	if hover == "all": draw_rect(ALL, Color("375a58"))
	_text("已选  %d / %d" % [game.selected.size(), game.battle.party], Vector2(47, 681), 18, MINT, true)
	draw_line(Vector2(174, 662), Vector2(174, 686), Color("617674"))
	_key(195, "左键", "选择")
	_key(306, "右键", "移动 / 攻击")
	_key(466, "A + 左键", "攻击移动")
	_key(642, "Shift", "追加")
	_key(755, "S", "停止")
	_key(844, "Ctrl + 数字", "编队")
	_key(1013, "空格", "定位")
	_key(1140, "M", "音效")
	_guide(hover)
