extends "res://prototypes/controls/ground.gd"
## Fixed practice markings, baked into the same two-pixel forest as the pass.

func _trails() -> void:
	var c := Vector2i(Course.PASS * 0.5)
	var bands := [Color("819956"), Color("ab9557"), Color("b7864e"), Color("d49f60"), Color("dfb471")]
	for band in bands.size():
		for x in range(0, _size.x, 5):
			var y := c.y + roundi(12 * sin(x * 0.034))
			_patch(Vector2i(x, y), 32, 31 - band * 3, bands[band], 3)
		_patch(c, 253 - band * 6, 126 - band * 5, bands[band], 4)
	# Drift and wear inside the ring.
	for i in 410:
		var a := _rng.randf() * TAU
		var p := Vector2i(Vector2.from_angle(a) * _rng.randf() * Vector2(220, 96))
		var tint := Color("e6ba7c") if i % 2 else Color("dcac68")
		_patch(c + p, _rng.randi_range(3, 17), _rng.randi_range(1, 4), tint, 2)
	for i in 720:
		var n := Vector2.from_angle(i * TAU / 720)
		if i % 90 > 4:
			_dot(c + Vector2i(n * Vector2(215, 94)), 2, Color("f8d593"))
		if i % 45 < 29:
			_dot(c + Vector2i(n * Vector2(221, 99)), 1, Color("f3c77d"))
		if i % 180 > 8 and i % 180 < 172:
			_dot(c + Vector2i(n * Vector2(43, 29)), 1, Color("f5ca87"))
	for i in 8:
		var n := Vector2.from_angle(i * PI / 4)
		var p := c + Vector2i(n * Vector2(215, 94))
		_patch(p, 5, 4, Color("b58550"))
		_patch(p, 4, 3, Color("ffdf9b"))
		_patch(p, 2, 1, Color("ce9859"))
	# Muted central compass. The bright colors are reserved for combat cues.
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			for x in range(31):
				var y := 19 - roundi(19.0 * x / 30)
				_dot(c + Vector2i(sx * x, sy * y), 1, Color("c99758"))
				_dot(c + Vector2i(sx * x, sy * (y + 2)), 1, Color("f6cc8c"))
	for y in range(-11, 12):
		var dx := roundi((11 - abs(y)) * 1.4)
		_img.fill_rect(Rect2i(c.x - dx, c.y + y, dx * 2 + 1, 1), Color("f1c784"))


func _dot(p: Vector2i, w: int, tint: Color) -> void:
	_img.fill_rect(Rect2i(p, Vector2i(w, w)), tint)
