extends Node2D

const INK := Color("11262c")
const LIGHT := Color("fff3ce")
const MINT := Color("70e5c0")
const GOLD := Color("ffcf77")
const TITLE := Rect2(20, 18, 267, 54)
const SIZE_BAR := Rect2(943, 18, 211, 54)
const RESET := Rect2(1166, 18, 94, 54)
const FOOTER := Rect2(20, 646, 1240, 56)
const ALL := Rect2(26, 652, 144, 44)

var game
var _plain := SystemFont.new()
var _bold := SystemFont.new()
var _message := ""
var _remaining := 0.0


func _ready() -> void:
	_plain.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "SimHei"])
	_bold.font_names = _plain.font_names
	_bold.font_weight = 700


func covers(point: Vector2) -> bool:
	return TITLE.has_point(point) or SIZE_BAR.has_point(point) or RESET.has_point(point) or FOOTER.has_point(point)


func _size_button(i: int) -> Rect2:
	return Rect2(SIZE_BAR.position + Vector2(6 + 67 * i, 6), Vector2(65, 42))


func button_at(point: Vector2) -> String:
	if RESET.has_point(point): return "reset"
	if ALL.has_point(point): return "all"
	for i in 3:
		if _size_button(i).has_point(point): return str(game.SIZES[i])
	return ""


func hint(text: String, duration := 1.4) -> void:
	_message = text
	_remaining = duration


func _process(delta: float) -> void:
	_remaining -= delta
	queue_redraw()


func _panel(r: Rect2) -> void:
	# Beveled pixel corners, with a single thin highlight on the inside.
	draw_rect(Rect2(r.position + Vector2(0, 4), r.size), Color("0b1b2492"))
	draw_rect(r, INK)
	draw_rect(r.grow(-2), Color("62736b"), false, 1)
	draw_rect(r.grow(-5), Color("19343a"))
	for x in [r.position.x + 3, r.end.x - 6]:
		for y in [r.position.y + 3, r.end.y - 6]:
			draw_rect(Rect2(x, y, 3, 3), GOLD)


func _text(value: String, p: Vector2, size: int, color: Color, bold := false) -> void:
	draw_string(_bold if bold else _plain, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _key(x: int, key: String, description: String) -> void:
	var w := maxi(29, ceili(_bold.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x) + 15)
	draw_rect(Rect2(x, 661, w, 28), INK)
	draw_rect(Rect2(x, 659, w, 27), Color("365154"))
	draw_line(Vector2(x, 659), Vector2(x + w, 659), Color("6d8280"))
	draw_string(_bold, Vector2(x, 678), key, HORIZONTAL_ALIGNMENT_CENTER, w, 15, GOLD)
	_text(description, Vector2(x + w + 8, 680), 16, LIGHT)


func _draw() -> void:
	if not game: return
	var hover := button_at(game.pointer)
	_panel(TITLE)
	# Tiny two-peak pass emblem.
	for i in 7:
		draw_rect(Rect2(36 + i * 3, 53 - i * 3, 3, 3), MINT)
		draw_rect(Rect2(54 + i * 3, 35 + i * 3, 3, 3), MINT)
		if i < 4: draw_rect(Rect2(56 + i * 3, 53 - i * 3, 3, 3), GOLD)
	draw_rect(Rect2(41, 32, 6, 6), GOLD)
	_text("松风隘口", Vector2(85, 53), 21, LIGHT, true)
	draw_line(Vector2(184, 35), Vector2(184, 55), Color("617674"))
	_text("操控试验场", Vector2(195, 51), 15, MINT)
	_panel(SIZE_BAR)
	for i in 3:
		var count: int = game.SIZES[i]
		var r := _size_button(i)
		var active: bool = game.squad.units.size() == count
		if active or hover == str(count): draw_rect(r, MINT if active else Color("375a58"))
		draw_string(_bold, r.position + Vector2(0, 28), "%d 人" % count, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 17, INK if active else LIGHT)
	_panel(RESET)
	if hover == "reset": draw_rect(RESET.grow(-6), Color("375a58"))
	_text("R", Vector2(1184, 52), 17, GOLD, true)
	_text("重置", Vector2(1206, 52), 17, LIGHT)
	_panel(FOOTER)
	if hover == "all": draw_rect(ALL, Color("375a58"))
	var n: int = game.selected.size()
	_text("已选  %d / %d" % [n, game.squad.units.size()], Vector2(47, 681), 18, MINT, true)
	draw_line(Vector2(174, 662), Vector2(174, 686), Color("617674"))
	_key(198, "左键", "选择 / 框选")
	_key(352, "右键", "移动")
	_key(465, "Shift", "追加")
	_key(584, "S", "停止")
	_key(678, "Ctrl + 数字", "编队")
	_key(844, "中键", "拖动")
	_key(959, "滚轮", "缩放")
	_key(1071, "空格", "定位队员")
	var label := _message if _remaining > 0 else ""
	if TITLE.has_point(game.pointer): label = "F4    演示队友通行和敌我阻挡"
	elif hover == "all": label = "全选队员    Ctrl + A"
	elif hover == "reset": label = "重置队形和镜头"
	elif hover != "": label = "重置为 %s 人小队" % hover
	if label != "":
		var width := _plain.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 40
		draw_rect(Rect2(640 - width / 2, 588, width, 40), Color(INK, 0.94))
		_text(label, Vector2(660 - width / 2, 615), 17, LIGHT)
