extends "res://scenes/hunt/terrain.gd"
## Reuse only the forest painter. The trail, landmarks and collisions are
## fixed so successive runs can be compared on precisely the same course.

const Course = preload("res://prototypes/controls/course.gd")


func _trails() -> void:
	var west := Vector2i(Course.START / 2)
	var east := Vector2i(Course.EAST / 2)
	var colors := [Color("8ea356"), Color("b7a462"), Color("cea868"), Color("dcb779")]
	for band in colors.size():
		for x in range(0, _size.x, 4):
			var y := west.y + roundi(9 * sin(x * 0.035) + 6 * sin(x * 0.06))
			var radius := 32 - 4 * band + roundi(4 * sin(x * 0.08))
			_patch(Vector2i(x, y), radius, radius, colors[band], 3)
		for c: Vector2i in [west, east]:
			_patch(c, 90 - 6 * band, 67 - 4 * band, colors[band], 4)
	# Low, broken rings mark two identical practice spots without blocking them.
	for c: Vector2i in [west, east]:
		for i in 240:
			if i % 30 < 3: continue
			var normal := Vector2.from_angle(i * TAU / 240.0)
			var p := c + Vector2i(normal * Vector2(62, 44))
			_img.fill_rect(Rect2i(p, Vector2i(2, 2)), Color("efcf91"))
		for i in 8:
			var p := c + Vector2i(Vector2.from_angle(i * PI / 4) * Vector2(62, 44))
			_patch(p, 3, 2, Color("fae4a8"))


func _details() -> void:
	for i in 12800:
		var p := _random_point()
		var shade := _img.get_pixelv(p)
		var tint := shade.darkened(0.12) if i % 3 else shade.lightened(0.12)
		_img.fill_rect(Rect2i(p, Vector2i(_rng.randi_range(1, 5), 1)), tint)
		if shade.g > shade.r and i % 7 == 0:
			_img.fill_rect(Rect2i(p.x + 1, p.y - 2, 1, 3), tint)
			_img.fill_rect(Rect2i(p.x + 3, p.y - 1, 1, 2), tint)
		if i % 66 == 0 and shade.g > shade.r:
			_foliage(p, _rng.randi_range(1, 3), i % 5 == 0)


func _light_and_shade(obstacles: Array) -> void:
	var shade := _glow(210, 158, Color("0c3740", 0.53))
	var light := _glow(215, 142, Color("fff3a1", 0.22))
	for o: Dictionary in obstacles:
		var p := Vector2i(o.pos * 0.5)
		_img.blend_rect(shade, Rect2i(0, 0, 210, 158), p - Vector2i(87, 66))
	for p in [Course.START, Course.EAST, Course.PASS]:
		_img.blend_rect(light, Rect2i(0, 0, 215, 142), Vector2i(p / 2) - Vector2i(107, 71))
