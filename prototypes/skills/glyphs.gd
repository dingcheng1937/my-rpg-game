extends RefCounted
## Original silhouettes shared by the skill bar and the world effects.

const INK := Color("121e2d")
const LIGHT := Color("fff6cb")
const COLORS := [Color("ffbe59"), Color("63ead9"), Color("cfabff")]


static func hook(canvas: CanvasItem, p: Vector2, angle: float, size := 1.0) -> void:
	canvas.draw_set_transform(p, angle, Vector2.ONE * size)
	var edge := PackedVector2Array([Vector2(-11, -5), Vector2(3, -10), Vector2(12, -9),
		Vector2(17, -3), Vector2(17, 4), Vector2(11, 12), Vector2(-2, 13),
		Vector2(4, 4), Vector2(5, 8), Vector2(10, 5), Vector2(10, 0), Vector2(6, -3),
		Vector2(-9, 1)])
	canvas.draw_colored_polygon(edge, COLORS[0])
	canvas.draw_polyline(edge + PackedVector2Array([edge[0]]), INK, 2.5)
	canvas.draw_polyline(PackedVector2Array([Vector2(-8,-4), Vector2(4,-8), Vector2(11,-7), Vector2(15,-2)]), LIGHT, 2)
	canvas.draw_circle(Vector2(-12, -2), 6, INK)
	canvas.draw_circle(Vector2(-12, -2), 4, COLORS[0], false, 2)
	canvas.draw_set_transform(Vector2.ZERO)


static func icon(canvas: CanvasItem, slot: int, p: Vector2) -> void:
	if slot == 0:
		hook(canvas, p, -0.65)
	elif slot == 1:
		for i in 3:
			var x := p + Vector2(i * 10 - 14, 0)
			var line := PackedVector2Array([x + Vector2(-4, -13), x + Vector2(7, 0), x + Vector2(-4, 13)])
			canvas.draw_polyline(line, COLORS[1].darkened(0.55 - i * 0.275), 5)
		canvas.draw_line(p + Vector2(-9, -1), p + Vector2(16, -1), LIGHT, 2)
	else:
		canvas.draw_circle(p, 16, Color("6143a8"))
		for i in 3:
			var a := TAU * i / 3
			canvas.draw_arc(p + Vector2.from_angle(a) * 4, 10, a - 0.2, a + 2.4, 12, COLORS[2], 3)
		canvas.draw_circle(p, 7, INK)
		canvas.draw_arc(p, 8, PI, TAU, 16, LIGHT, 2)
