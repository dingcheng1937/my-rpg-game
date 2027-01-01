extends "res://prototypes/combat/ground.gd"
## Give the four stops distinct landmarks without changing walkable ground.
## Every surface uses the lab's two-pixel grid, obstacles and battle camera.

const Stage = preload("res://prototypes/expedition/field.gd").Stage
const MID := Vector2i(Course.PASS * 0.5)
const TOWERS = preload("res://Sprites/Backgrounds/Tilesets/TilesetTowers.png")
var _stage := Stage.OUTPOST
var _grounds := {}


func show_stage(stage: int, obstacles: Array) -> void:
	if not _ground or stage == _stage: return
	_grounds[_stage] = _ground
	_stage = stage
	if _grounds.has(stage):
		_ground = _grounds[stage]
		queue_redraw()
	else:
		generate(Course.SIZE, obstacles)


func _trails() -> void:
	if _stage == Stage.ELITE:
		super._trails()
		return
	var dirt := [Color("899951"), Color("b99c60"), Color("d3a566"), Color("dfb275")]
	for band in dirt.size():
		for x in range(0, _size.x, 5):
			var dx := float(x - MID.x)
			var y := MID.y + roundi(12 * sin(dx * 0.025) + 7 * sin(dx * 0.051))
			var extent := 39 + roundi(36 * exp(-dx * dx / 19900.0)) - 3 * band
			_patch(Vector2i(x, y), 27, extent, dirt[band], 3)
			if _stage == Stage.OUTPOST and x % 10 == 0:
				var at := Vector2i(x, y + (extent + _rng.randi_range(2, 15)) * (1 if x % 20 else -1))
				_foliage(at, 3, x % 30 == 0)
	for i in 260:
		var p := MID + Vector2i(_rng.randi_range(-260, 260), _rng.randi_range(-45, 45))
		var c := _img.get_pixelv(p)
		if c.r > c.g:
			_patch(p, _rng.randi_range(2, 14), 2, c.lightened(0.06) if i % 2 else c.darkened(0.035))


func _details() -> void:
	super._details()
	if _stage == Stage.CROSSING: _ford()
	if _stage == Stage.PASS: _paving()


func _ford() -> void:
	# Shallow water, with a level, open crossing. No ornamental rail suggests
	# a blocker or interrupts a charge, blink or projectile.
	for y in range(0, _size.y, 2):
		var middle := MID.x + roundi(11 * sin(y * 0.057) - 16 * cos(y * 0.023))
		var radius := 112 + roundi(10 * sin(y * 0.063)) + _rng.randi_range(0, 3)
		for band in 5:
			var width: int = radius - [0, 6, 9, 11, 20][band]
			var c: Color = [Color("a09961"), Color("d5bf84"), Color("b1edcb"),
					Color("61bbb1"), Color("479eaa")][band]
			_img.fill_rect(Rect2i(middle - width, y, width * 2, 2), c)
		for i in 7:
			var x := middle + _rng.randi_range(-91, 84)
			var ripple := Color("55b5b6") if i % 3 else Color("398fa1")
			if i == 1 and y % 6 == 0: ripple = Color("99ded0")
			_img.fill_rect(Rect2i(x, y, _rng.randi_range(3, 14), 1), ripple)
		if y % 12 == 0:
			_chip(Rect2i(240, 288, 16, 16), Vector2i(middle + (radius - 3) * (1 if y % 24 else -1), y), 12)
	var start := MID - Vector2i(144, 61)
	_img.fill_rect(Rect2i(start + Vector2i(-2, 2), Vector2i(292, 126)), Color("534438"))
	for i in 24:
		var corner := start + Vector2i(12 * i, _rng.randi_range(-1, 1))
		var board := Color("c08a55").lightened(_rng.randf_range(0.0, 0.13))
		_img.fill_rect(Rect2i(corner, Vector2i(12, 122)), board.darkened(0.15))
		_img.fill_rect(Rect2i(corner, Vector2i(11, 120)), board)
		for j in 9:
			var knot := corner + Vector2i(_rng.randi_range(1, 10), _rng.randi_range(0, 98))
			_img.fill_rect(Rect2i(knot, Vector2i(1, _rng.randi_range(2, 21))), board.darkened(0.07))
		for y in [4, 113]:
			_img.fill_rect(Rect2i(corner + Vector2i(4, y), Vector2i(2, 2)), Color("735347"))


func _paving() -> void:
	# The road from the north gate marks the direction of the final flank.
	for row in range(-20, 20):
		for col in range(-14, 15):
			var at := Vector2i(20 * col + (10 if row % 2 else 0), 12 * row)
			var border := maxi(91 - absi(at.x), 78 - absi(at.y))
			if border < _rng.randi_range(-4, 6): continue
			var p := MID + at - Vector2i(10, 6)
			var stone := Color("ac9f88").lightened(_rng.randf_range(0.0, 0.12))
			if border < 8: stone = Color("8c806d")
			_img.fill_rect(Rect2i(p, Vector2i(20, 12)), Color("827769"))
			_img.fill_rect(Rect2i(p + Vector2i.RIGHT, Vector2i(19, 11)), stone)
			_img.fill_rect(Rect2i(p + Vector2i(2, 0), Vector2i(17, 1)), stone.lightened(0.18))
			_img.fill_rect(Rect2i(p + Vector2i(_rng.randi_range(2, 11), _rng.randi_range(2, 9)),
					Vector2i(_rng.randi_range(2, 7), 1)), stone.darkened(0.08))
	for i in 360:
		var n := Vector2.from_angle(deg_to_rad(i))
		if i % 45 < 4: continue
		for radius in [59, 63]:
			_dot(MID + Vector2i(n * Vector2(radius, radius * 0.65)), 2, Color("d7b776"))
	for x in range(-37, 38):
		var y := roundi(0.61 * (37 - absi(x)))
		for s in [-1, 1]: _dot(MID + Vector2i(x, y * s), 2, Color("dbbc7f"))


func _draw() -> void:
	super._draw()
	if _stage == Stage.PASS:
		for side in [-1, 1]:
			var foot := Course.PASS + Vector2(288 * side, -222)
			draw_texture_rect_region(TOWERS, Rect2(foot - Vector2(56, 108), Vector2(112, 112)),
					Rect2(96, 0, 32, 32))
