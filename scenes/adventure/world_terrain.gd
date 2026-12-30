extends "res://scenes/hunt/terrain.gd"
## Bake the authored paths and landmark floors into Hunt's terrain texture.
## All positions below are in half-resolution terrain pixels.

var adventure


func _trails() -> void:
	var samples: Array[Vector2i] = []
	for road: PackedVector2Array in adventure.paths:
		for k in range(1, road.size()):
			var a := road[k-1] * 0.5
			var z := road[k] * 0.5
			var steps := maxi(1, ceili(a.distance_to(z) / 5.0))
			for i in steps + 1:
				samples.append(Vector2i(a.lerp(z, float(i) / steps)))

	# Three concentric strokes give each fork a patchy verge and worn centre.
	for band in 3:
		var tint: Color = [Color("8ba357"), Color("aa8855"), Color("cfaa70")][band]
		for p in samples:
			var r := roundi(25 + 3 * sin(p.x * 0.047 + p.y * 0.033)) - band * 5
			_patch(p, r, roundi(r * 0.79), tint, 3)
	for p in samples:
		var q := p + Vector2i(_rng.randi_range(-14,14), _rng.randi_range(-11,11))
		_patch(q, _rng.randi_range(2,8), 1, Color("dcb77d"), 1)
		var edge := p + Vector2i(Vector2.from_angle(_rng.randf() * TAU) * Vector2(32,29))
		if not Rect2i(Vector2i.ZERO, _size).has_point(edge): continue
		var grass := _img.get_pixelv(edge)
		if grass.g > grass.r and _rng.randf() < 0.4:
			_foliage(edge, 2, _rng.randf() < 0.28)
		elif _rng.randf() < 0.25:
			_chip(Rect2i(240,288,16,16), q, 9)
	for site: Dictionary in adventure.sites.values():
		if site.kind in ["camp", "shop"]:
			var p := Vector2i(site.pos * 0.5)
			_patch(p, 55, 38, Color("9d9756"), 6)
			_patch(p, 48, 32, Color("bb935f"), 4)
			_patch(p, 41, 26, Color("ca9f69"), 3)


func _details() -> void:
	super._details()
	for site: Dictionary in adventure.sites.values():
		match site.kind:
			"spawn": _seal(Vector2i(site.pos * 0.5), 55, Color("4d8171"))
			"ruin": _seal(Vector2i(site.pos * 0.5), 46, Color("77765f"))
			"boss": _seal(Vector2i(site.pos * 0.5), 100, Color("545861"))


func _seal(center: Vector2i, radius: int, slate: Color) -> void:
	# Broken paving around an eight-point star. Inlay and joints are deliberately
	# dull so that spell warnings and the living stones read clearly above them.
	for i in 52:
		var d := Vector2.from_angle(i * TAU / 52.0) * Vector2(1,0.7)
		var p := center + Vector2i(d * (radius + _rng.randi_range(3,23)))
		if i % 3 == 0:
			_foliage(p, 3, i % 2 == 0)
			continue
		var w := _rng.randi_range(6,13)
		_img.fill_rect(Rect2i(p.x-w/2,p.y-2,w,6), slate.darkened(0.32))
		_img.fill_rect(Rect2i(p.x-w/2,p.y-3,w,5), slate)
		_img.fill_rect(Rect2i(p.x-w/2+1,p.y-3,w-2,1), slate.lightened(0.21))
	var bounds := Rect2i(Vector2i.ZERO, _size)
	var mortar := slate.darkened(0.53)
	var brass := Color("c8a766")
	for y in range(-radius, radius+1):
		for x in range(-radius, radius+1):
			var v := Vector2(x, y / 0.7)
			var r := v.length() / radius
			var p := center + Vector2i(x,y)
			if r > 1.0 or not bounds.has_point(p): continue
			var a := v.angle()
			var wedge := fposmod(a + PI/8, PI/4) - PI/8
			var tone := slate
			if r >= 0.80:
				# Staggered sectors in the outer course of masonry.
				var face := fposmod(a * 16.0 / PI, 1.0)
				tone = slate.lightened(0.06 + 0.08 * sin(floor(a*16.0/PI) * 51.0))
				if r > 0.97 or face < 0.075: tone = mortar
				elif r > 0.935 or face > 0.91: tone = slate.lightened(0.22)
			elif r > 0.76 or r < 0.14:
				tone = mortar
			elif r > 0.72 or absf(r - 0.16) < 0.018:
				tone = brass
			elif r * (cos(wedge) + 4.0 * absf(sin(wedge))) < (0.68 if cos(4*a)>0 else 0.49):
				tone = brass if wedge < 0 else brass.darkened(0.39)
			elif absf(r - 0.46) < 0.014 or absf(r - 0.65) < 0.018:
				tone = slate.lightened(0.21)
			elif (y % 8 == 0 or (x + floori(y / 8.0) * 9) % 19 == 0):
				tone = slate.darkened(0.16)
			if _rng.randf() < 0.13: tone = tone.darkened(0.10)
			_img.set_pixelv(p, tone)
