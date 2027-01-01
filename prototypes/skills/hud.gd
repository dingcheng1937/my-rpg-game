extends "res://prototypes/controls/hud.gd"

const Arena = preload("res://prototypes/skills/arena.gd")
const Glyph = preload("res://prototypes/skills/glyphs.gd")
const TABS := Rect2(330, 18, 510, 54)
const MODE := Rect2(894, 18, 192, 54)
const SOUND := Rect2(1100, 18, 54, 54)
const BAR := Rect2(74, 548, 1132, 84)
const KEYS := ["q", "w", "e"]
const MUTED := Color("afc8c1")
const TIPS := ["沿直线钩回第一个单位，队友无伤", "短距瞬移，可越过障碍", "持续引导 2 秒，吸住范围内敌人"]
var _tabs := ["木桩练习", "追击走砍", "小队交战"]


func _tab(i: int) -> Rect2:
	var step := floorf((TABS.size.x - 12) / _tabs.size())
	return Rect2(TABS.position + Vector2(7 + step * i, 6), Vector2(step - 2, 42))


func _slot(i: int) -> Rect2:
	return Rect2(288 + 217 * i, 557, 209, 66)


func covers(p: Vector2) -> bool:
	for area in [TITLE, TABS, MODE, SOUND, RESET, BAR, FOOTER]:
		if area.has_point(p): return true
	return false


func button_at(p: Vector2) -> String:
	if RESET.has_point(p): return "reset"
	if ALL.has_point(p): return "all"
	if MODE.has_point(p): return "strafe" if game.arena.drill == Arena.Drill.DUMMY else "weapon"
	if SOUND.has_point(p): return "sound"
	for i in _tabs.size():
		if _tab(i).has_point(p): return str(i)
	for i in KEYS.size():
		if _slot(i).has_point(p): return KEYS[i]
	return ""


func _center(value: String, x: float, y: float, w: float, size: int, tint: Color) -> void:
	draw_string(_bold, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_CENTER, w, size, tint)


func _top(b: Arena, hover: String) -> void:
	_header(b, hover, "技能试炼", b.drill)


func _header(b: Arena, hover: String, title: String, index: int) -> void:
	_panel(TITLE)
	Glyph.icon(self, 0, Vector2(52, 45))
	_text("松风演武场", Vector2(83, 53), 21, LIGHT, true)
	_text(title, Vector2(206, 51), 15, MINT)
	_panel(TABS)
	for i in _tabs.size():
		var r := _tab(i)
		var active := index == i
		if active or hover == str(i): draw_rect(r, MINT if active else Color("375a58"))
		var origin := r.position + Vector2((r.size.x - 104) * 0.5, 0)
		_text("F%d" % (i + 1), origin + Vector2(0, 27), 15, INK if active else GOLD, true)
		_text(_tabs[i], origin + Vector2(34, 28), 17, INK if active else LIGHT, true)
	for area in [MODE, SOUND, RESET]:
		_panel(area)
		if area.has_point(game.pointer): draw_rect(area.grow(-6), Color("365154"))
	if b.drill == Arena.Drill.DUMMY:
		_text("T", Vector2(915, 51), 16, GOLD, true)
		_text("横移木桩", Vector2(946, 52), 16, LIGHT, true)
		_text("开" if b.moving_post else "关", Vector2(1040, 52), 16, MINT if b.moving_post else MUTED, true)
	else:
		_text("Tab", Vector2(915, 51), 16, GOLD, true)
		_text("选中弓手", Vector2(968, 52), 17, LIGHT, true)
	_center("静音" if game.muted else "音效", SOUND.position.x, 51, SOUND.size.x, 14, MUTED if game.muted else MINT)
	_center("R  重置", RESET.position.x, 51, RESET.size.x, 16, LIGHT)


func _skill(b: Arena, slot: int, hover: String) -> void:
	var rect := _slot(slot)
	var p := rect.position
	var tint: Color = Glyph.COLORS[slot]
	var ready := b.ready(slot)
	var active: bool = game.pointing == slot or b.casting == slot or (slot == 2 and b.well_left > 0)
	var fill := INK.lerp(tint, 0.26 if active else (0.15 if hover == KEYS[slot] else 0.06))
	draw_rect(rect, fill)
	draw_rect(rect, tint if active else fill.lightened(0.19), false, 2)
	draw_rect(Rect2(p + Vector2(7, 7), Vector2(50, 50)), INK)
	Glyph.icon(self, slot, p + Vector2(32, 32))
	draw_rect(Rect2(p + Vector2(65, 10), Vector2(24, 22)), tint if ready else MUTED)
	_center(KEYS[slot].to_upper(), p.x + 65, p.y + 27, 24, 15, INK)
	_text(Arena.NAMES[slot], p + Vector2(98, 28), 17, LIGHT, true)
	var label: String = ["方向  ·  拉回", "落点  ·  位移", "范围  ·  引导"][slot]
	var part := 1.0
	if b.casting == slot:
		label = "施法中"
		part = 1.0 - b.cast_left / Arena.WINDUP[slot]
	elif slot == 2 and b.well_left > 0:
		label = "引导  %.1f 秒" % b.well_left
		part = b.well_left / Arena.CHANNEL
	elif game.pointing == slot: label = "左键确认"
	elif not ready:
		part = 1.0 - b.cooldowns[slot] / Arena.COOLDOWN[slot]
		label = "冷却  %.1f 秒" % b.cooldowns[slot]
		if b.result != "": label = "练习结束"
		elif not b.friendly(0): label = "弓手已倒下"
	elif 0 not in game.selected: label = "Tab  选中弓手"
	_text(label, p + Vector2(66, 52), 14, tint if active else MUTED)
	draw_rect(Rect2(p + Vector2(2, 61), Vector2(205 * part, 3)), tint)


func _bar(b: Arena, hover: String) -> void:
	_panel(BAR)
	var i: int = game.selected.front() if not game.selected.is_empty() else 0
	var u := b.units[i]
	_text(u.name, Vector2(96, 578), 18, LIGHT, true)
	_text("%d / %d" % [u.hp, u.max_hp], Vector2(170, 577), 15, MUTED)
	draw_rect(Rect2(96, 587, 167, 6), INK)
	draw_rect(Rect2(96, 587, 167 * u.hp / float(u.max_hp), 6), MINT)
	var status := "准备就绪"
	if u.hp <= 0: status = "已倒下"
	elif b.result != "": status = "战斗结束"
	elif i == 0 and b.casting != -1: status = "施法  ·  " + Arena.NAMES[b.casting]
	elif i == 0 and b.well_left > 0: status = "持续引导中"
	elif b.hook.get("victim", -1) == i: status = "回拉中"
	elif u.windup > 0: status = "普攻前摇"
	elif u.timer > Arena.Core.TICK_EPS: status = "已出手  ·  可移动"
	elif u.walking: status = "移动中"
	elif u.intent == "stop": status = "已停止"
	_text(status, Vector2(96, 616), 14, GOLD if u.windup > 0 else MINT, true)
	for slot in 3: _skill(b, slot, hover)
	_stats(b)


func _stats(b: Arena) -> void:
	_center("钩中 / 出钩", 946, 580, 126, 14, MUTED)
	_center("%d / %d" % [b.catches, b.attempts], 946, 611, 126, 20, GOLD)
	draw_line(Vector2(1074, 567), Vector2(1074, 613), Color("446160"))
	_center("全队伤害", 1079, 580, 112, 14, MUTED)
	_center(str(b.damage), 1079, 611, 112, 20, LIGHT)


func _advice(b: Arena) -> String:
	if b.started: return ""
	return ["按 Q 后左键点木桩出钩，按 T 练横移预判", "用 W 拉开距离，再回身出钩", "Q 可拉回队友，E 可同时困住三名追兵"][b.drill]


func _guide(b: Arena, hover: String) -> void:
	var label := _advice(b)
	if _remaining > 0 and not _message.is_empty(): label = _message
	if hover in KEYS:
		var i := KEYS.find(hover)
		label = "%s    前摇 %.2f 秒    冷却 %.1f 秒" % [TIPS[i], Arena.WINDUP[i], Arena.COOLDOWN[i]]
	elif game.aiming: label = "攻击移动    左键确认    右键取消"
	elif game.pointing != -1: label = TIPS[game.pointing] + "    左键确认    右键取消"
	elif b.well_left > 0: label = "引导中    移动或按 S 可中断"
	if b.result != "": label = "%s    %.1f 秒    按 R 再来一局" % ["胜利" if b.result == "won" else "落败", b.elapsed]
	if label == "": return
	var w := _bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 42
	draw_rect(Rect2(640 - w / 2, 88, w, 39), Color(INK, 0.93))
	_center(label, 640 - w / 2, 113, w, 16, LIGHT)


func _draw() -> void:
	if not game: return
	var hover := button_at(game.pointer)
	_top(game.arena, hover)
	_bar(game.arena, hover)
	_panel(FOOTER)
	if hover == "all": draw_rect(ALL, Color("375a58"))
	_text("已选  %d / %d" % [game.selected.size(), game.arena.party], Vector2(47, 681), 18, MINT, true)
	draw_line(Vector2(174, 662), Vector2(174, 686), Color("617674"))
	_key(200, "左键", "选择 / 确认")
	_key(373, "右键", "移动 / 攻击")
	_key(548, "A", "攻击移动")
	_key(696, "S", "停止")
	_key(799, "Shift", "追加")
	_key(926, "Esc", "取消瞄准")
	_key(1101, "空格", "定位")
	_guide(game.arena, hover)
