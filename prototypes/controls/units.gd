extends Node2D

const Course = preload("res://prototypes/controls/course.gd")
const SKINS := [
	[preload("res://Sprites/Hunt/Guard/Idle.png"), preload("res://Sprites/Hunt/Guard/Walk.png")],
	[preload("res://Sprites/Actor/Characters/NinjaRed/SeparateAnim/Idle.png"), preload("res://Sprites/Actor/Characters/NinjaRed/SeparateAnim/Walk.png")],
	[preload("res://Sprites/Actor/Characters/KnightGold/SeparateAnim/Idle.png"), preload("res://Sprites/Actor/Characters/KnightGold/SeparateAnim/Walk.png")],
	[preload("res://Sprites/Actor/Characters/SamuraiBlue/SeparateAnim/Idle.png"), preload("res://Sprites/Actor/Characters/SamuraiBlue/SeparateAnim/Walk.png")],
	[preload("res://Sprites/Actor/Characters/NinjaGreen/SeparateAnim/Idle.png"), preload("res://Sprites/Actor/Characters/NinjaGreen/SeparateAnim/Walk.png")],
	[preload("res://Sprites/Actor/Characters/Knight/SeparateAnim/Idle.png"), preload("res://Sprites/Actor/Characters/Knight/SeparateAnim/Walk.png")],
]
const BLUE := preload("res://Sprites/Backgrounds/Animated/Flag/FlagBlue16x16.png")
const GOLD := preload("res://Sprites/Backgrounds/Animated/Flag/FlagYellow16x16.png")
const INK := Color("102c32")
const MINT := Color("76ffce")
const AMBER := Color("ffdd77")
const PING := 0.42
var game
var _time := 0.0
var _ping := 0.0
var _point := Vector2.ZERO
var _color := MINT


func reset() -> void:
	_ping = 0.0


func confirm(appended: bool) -> void:
	_ping = PING
	_color = AMBER if appended else MINT
	_point = Vector2.ZERO
	for i in game.selected:
		var plans: Array = game.squad.queue.plans_for(i)
		_point += game.squad.units[i].goal if plans.is_empty() else plans.back().point
	_point /= game.selected.size()


func _process(delta: float) -> void:
	_time += delta
	_ping = maxf(0.0, _ping - delta)
	queue_redraw()


func _ring(p: Vector2, radius: float, color: Color, width := 2.0) -> void:
	draw_set_transform(p.round(), 0, Vector2(1, 0.51))
	draw_circle(Vector2.ZERO, radius, INK, false, width + 3)
	draw_circle(Vector2.ZERO, radius, color, false, width)
	draw_set_transform(Vector2.ZERO)


func _flag(p: Vector2, sheet: Texture2D) -> void:
	draw_texture_rect_region(sheet, Rect2(p - Vector2(18, 62), Vector2(64, 64)),
		Rect2(int(_time * 7) % 4 * 16, 0, 16, 16))


func _orders(u: Dictionary, primary: bool) -> void:
	if u.order == "idle": return
	if primary:
		var origin: Vector2 = u.pos
		for p in u.path:
			draw_dashed_line(origin, p, Color(INK, 0.58), 4.0, 7)
			draw_dashed_line(origin, p, MINT, 2.0, 7)
			origin = p
	_ring(u.goal, 9, MINT, 2)
	var last: Vector2 = u.goal
	for order in game.squad.queue.plans_for(u.id):
		if primary: draw_dashed_line(last, order.point, AMBER, 2.5, 5)
		_ring(order.point, 8, AMBER, 2)
		last = order.point


func _unit(u: Dictionary, active: bool, hover: bool) -> void:
	var p: Vector2 = u.pos.round()
	var dir: Vector2 = u.dir
	draw_set_transform(p, 0, Vector2(1, 0.43))
	draw_circle(Vector2.ZERO, 20, Color("142d36a6"))
	draw_set_transform(Vector2.ZERO)
	if u.team != 0: _ring(p, 26 if active or hover else 21, Color("ff705a"), 3)
	if active or hover:
		var color := Color.WHITE if hover else MINT
		_ring(p, 21, color, 3)
		var tip := p + dir * Vector2(29, 17)
		var side := dir.orthogonal() * 5
		var arrow := PackedVector2Array([tip + dir * 6, tip - dir * 3 + side, tip - dir * 3 - side])
		draw_colored_polygon(arrow, color)
		draw_polyline(arrow + PackedVector2Array([arrow[0]]), INK, 1.5)
	var col := 0 if dir.y >= 0 else 1
	if absf(dir.x) > absf(dir.y): col = 3 if dir.x > 0 else 2
	var row := int(u.distance / 15.0) % 4 if u.walking else 0
	var skin: Texture2D = SKINS[u.id][int(u.walking)]
	var rect := Rect2(p - Vector2(24, 46), Vector2(48, 48))
	if not u.walking: rect.position.y -= roundf(sin(_time * 3.2 + u.id))
	var region := Rect2(col * 16, row * 16, 16, 16)
	for offset in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_texture_rect_region(skin, Rect2(rect.position + offset, rect.size), region, Color("142234"))
	draw_texture_rect_region(skin, rect, region)


func _draw() -> void:
	if not game: return
	_flag(Course.START + Vector2(-93, -78), BLUE)
	_flag(Course.EAST + Vector2(-93, -78), GOLD)
	_flag(Course.PASS + Vector2(-32, -84), BLUE)
	_flag(Course.PASS + Vector2(-32, 111), GOLD)
	for i in game.selected: _orders(game.squad.units[i], i == game.selected.front())
	if _ping > 0:
		for angle in [0.0, PI * 0.5, PI, PI * 1.5]:
			var dir := Vector2.from_angle(angle)
			var center := _point + dir * (12 + 23 * pow(_ping / PING, 2))
			var corners := PackedVector2Array([center + dir.rotated(-0.8) * 12, center, center + dir.rotated(0.8) * 12])
			draw_polyline(corners, INK, 6)
			draw_polyline(corners, _color, 3)
	var ordered: Array = game.squad.units.duplicate()
	ordered.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	var over: int = -1 if game.hud.covers(game.pointer) else game.pick(game.cursor())
	var preview: bool = game.boxing and game.box().size.length() * game.zoom >= 6.0
	for u in ordered:
		var active: bool = u.id in game.selected
		if preview: active = (game.extending and active) or game.in_box(u)
		_unit(u, active, not preview and u.id == over)
	if game.boxing:
		var bounds: Rect2 = game.box()
		draw_rect(bounds, Color(MINT, 0.16))
		draw_rect(bounds, INK, false, 3.0 / game.zoom)
		draw_rect(bounds, MINT, false, 1.5 / game.zoom)
