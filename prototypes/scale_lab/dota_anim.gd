extends "res://scenes/hero_lab/costumes.gd"
## Isolated prototype animation generator for DOTA 1 scale & pause demos.
## Adds unmistakable 4-stage combat poses (idle / walk / windup / strike / cast)
## and fixes Axe's previously static axe without modifying production costumes.gd.

static var _proto_cache := {}
var _pose_name := ""


static func proto_sprite(id: String, pose := "") -> Texture2D:
	var key := id + "." + pose
	if _proto_cache.has(key):
		return _proto_cache[key]
	if not Wardrobe.has(id):
		return null
	var maker = new()
	var img: Image = maker.proto_frame(id, pose)
	_proto_cache[key] = ImageTexture.create_from_image(img)
	return _proto_cache[key]


func proto_frame(id: String, pose: String) -> Image:
	_pose_name = pose
	var parts: PackedStringArray = Wardrobe[id].split(" ")
	body = parts[0]
	face = parts[1]
	weapon = parts[2]
	coat = Color(parts[3])
	gem = Color(parts[4])
	skin = Color(parts[5])
	pixels = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	match pose:
		"windup":
			swing = -4
			step = -1
			lift = -3
		"out":
			swing = 6
			step = 2
			lift = 2
		"cast":
			swing = -3
			step = 0
			lift = -4
		"left":
			swing = 0
			step = -3
			lift = -1
		"right":
			swing = 0
			step = 3
			lift = -1
		_:
			swing = 0
			step = 0
			lift = 0
	match body:
		"wisp":
			orb(20, 20 + lift, 8)
		"drake", "hydra", "phoenix", "fairy":
			flying()
		"bug", "spider":
			insect()
		_:
			back()
			base()
			var shift := 5 if body == "short" else 0
			if body == "ogre":
				head(12, 13 + lift, face, 5)
				head(23, 12 + lift, "pilot" if id == "N01I" else "tusk", 6)
			elif body in ["copter", "cart"]:
				head(15, 14 + lift, face, 5)
				if body == "cart":
					head(25, 16 + lift, "imp", 5)
			else:
				head(20 + clampi(swing / 2, -2, 3), 13 + lift + shift, face, 7)
			_proto_arms(id)
			_proto_weapon(id)
	if pose == "cast":
		for i in 8:
			var ang := i * TAU / 8.0
			var cx := roundi(20 + cos(ang) * 14)
			var cy := roundi(14 + sin(ang) * 10)
			dot(cx, cy, gem)
			dot(cx, cy - 1, PEARL)
	outline()
	return pixels


func _proto_arms(id: String) -> void:
	if id == "Opgh":
		# Axe lifts both muscular arms overhead on windup and slams forward on strike.
		if _pose_name == "windup":
			stroke(11, 18 + lift, 8, 8 + lift, 5, skin)
			stroke(25, 18 + lift, 18, 7 + lift, 5, skin)
			ball(15, 7 + lift, 3, 3, skin)
			return
		elif _pose_name == "out":
			stroke(12, 20 + lift, 22, 23 + lift, 5, skin)
			stroke(24, 19 + lift, 33, 25 + lift, 5, skin)
			ball(33, 25 + lift, 3, 3, skin)
			return
		elif _pose_name == "cast":
			stroke(12, 19 + lift, 5, 11 + lift, 5, skin)
			stroke(25, 19 + lift, 34, 11 + lift, 5, skin)
			ball(5, 11 + lift, 3, 3, skin)
			ball(34, 11 + lift, 3, 3, skin)
			return
	arms()


func _proto_weapon(id: String) -> void:
	if id == "Opgh":
		_draw_axe()
		return
	if id == "Usyl":
		_draw_rifle()
		return
	if id == "E01C":
		_draw_warlock_staff()
		return
	equipment()
	# Add unmistakable raised/cleave glint on other heroes (SK, CM, PA, Tide, etc.)
	if _pose_name == "windup":
		var hx := 22
		var hy := 7
		stroke(hx, hy, hx - 7, hy - 3, 3, gem)
		ball(hx - 6, hy - 3, 2, 2, PEARL)
	elif _pose_name == "out":
		for i in 5:
			stroke(30, 12 + i * 3, 38, 18 + i * 3, 2, PEARL if i % 2 == 0 else gem)


func _draw_axe() -> void:
	match _pose_name:
		"windup":
			# Giant double-bit axe raised HIGH behind the head (unmistakable windup silhouette)
			stroke(15, 8, 5, 2, 3, LEATHER)
			stroke(15, 8, 22, 16, 2, LEATHER)
			for i in 6:
				stroke(7 + i, 2, 3 + i, 9, 2, METAL)
				stroke(8 + i, 1, 13 + i, 7, 2, METAL)
			stroke(3, 5, 6, 1, 2, PEARL)
			stroke(13, 3, 16, 6, 1, BRASS)
		"out":
			# Heavy downward forward cleave with bright slash edge
			stroke(22, 22, 36, 30, 3, LEATHER)
			for i in 6:
				stroke(32, 23 + i, 38, 20 + i * 2, 2, METAL)
				stroke(31, 25 + i, 27, 29 + i, 2, METAL)
			stroke(37, 20, 38, 33, 2, PEARL)
			stroke(35, 13, 38, 22, 2, gem)
		"cast":
			# Axe held across chest / battlecry glow
			stroke(6, 12, 34, 12, 3, LEATHER)
			ball(33, 12, 5, 6, METAL)
			ball(33, 12, 3, 4, coat)
			rect(36, 8, 2, 8, PEARL)
		_:
			# Neutral shoulder-ready carry
			stroke(26, 26, 32, 9, 3, LEATHER)
			for i in 5:
				stroke(31, 10 + i, 36, 8 + 2 * i, 2, METAL)
				stroke(30, 10 + i, 26, 8 + 2 * i, 2, METAL)
			rect(36, 9, 1, 8, PEARL)


func _draw_rifle() -> void:
	match _pose_name:
		"windup":
			# Raised high-ready aiming stance with glowing sight glint
			stroke(10, 21, 34, 15, 4, LEATHER)
			stroke(18, 18, 36, 14, 3, METAL)
			rect(35, 12, 3, 4, BRASS)
			ball(37, 13, 2, 2, PEARL)
		"out":
			# Recoil back + bright muzzle blast
			stroke(8, 23, 31, 18, 4, LEATHER)
			stroke(16, 20, 33, 17, 3, METAL)
			ball(36, 16, 4, 4, gem)
			ball(36, 16, 2, 2, PEARL)
			stroke(36, 16, 39, 13, 1, PEARL)
			stroke(36, 16, 39, 19, 1, PEARL)
		"cast":
			# Barrel pitched sharply upward (Shrapnel / Assassinate flare)
			stroke(13, 26, 31, 7, 4, LEATHER)
			stroke(18, 20, 33, 5, 3, METAL)
			ball(34, 4, 3, 3, gem)
			dot(34, 4, PEARL)
		_:
			stroke(14, 26 + lift, 35, 20 + lift, 4, LEATHER)
			stroke(20, 23 + lift, 36, 19 + lift, 3, METAL)
			rect(33, 18 + lift, 3, 3, BRASS)


func _draw_warlock_staff() -> void:
	match _pose_name:
		"windup":
			# Staff tilted back & lifted high with charging ember orb
			stroke(22, 28, 14, 5, 3, LEATHER)
			ball(14, 5, 5, 5, gem)
			ball(14, 5, 2, 2, PEARL)
			stroke(10, 4, 8, 2, 1, gem)
			stroke(18, 4, 20, 2, 1, gem)
		"out":
			# Staff thrust sharply forward with released fire burst
			stroke(18, 26, 36, 14, 3, LEATHER)
			ball(36, 14, 5, 5, gem)
			ball(36, 14, 2, 2, PEARL)
			stroke(32, 10, 38, 8, 2, PEARL)
		"cast":
			# Staff raised straight overhead summoning dark flame
			stroke(28, 30, 31, 5, 3, LEATHER)
			ball(31, 5, 6, 6, gem)
			ball(31, 5, 3, 3, PEARL)
			for i in 4:
				stroke(31, 5, 31 + (i - 1) * 4, 1, 1, PEARL)
		_:
			stroke(27, 30 + lift, 31, 11 + lift, 3, LEATHER)
			ball(31, 10 + lift, 4, 4, gem)
			ball(31, 10 + lift, 2, 2, PEARL)


static func draw_hero_animated(
	canvas: Node2D,
	code: String,
	pos: Vector2,
	dir: Vector2,
	size: float,
	clock: float,
	moving: bool,
	windup: float,
	swing: float,
	cast_t: float,
	stun: float,
	flash: float,
	melee: bool,
	tint_accent := Color("ffba60"),
	seed_offset := 0.0
) -> void:
	## Continuous 4-stage combat silhouette:
	## 1) cast_t >= 0: raised cast pose + leaning upward + gathering magic orb
	## 2) windup >= 0: unmistakable windup pull-back + raised weapon glint
	## 3) swing > 0: snappy forward lunge + strike arc / muzzle flash
	## 4) moving / idle: rhythmic 4-step walk or gentle breathing
	var step := sin(clock * 14.0 + seed_offset)
	var pose := ""
	var lean := Vector2.ZERO
	var tilt_angle := 0.0
	var sign_x := -1.0 if dir.x < -0.05 else 1.0
	if stun > 0.0:
		pose = ""
	elif cast_t >= 0.0:
		pose = "cast"
		lean = Vector2(-dir.x * 2.5 * cast_t, -3.5 * cast_t)
		tilt_angle = -sign_x * 0.12 * cast_t
	elif windup >= 0.0:
		pose = "windup"
		var w := clampf(windup, 0.0, 1.0)
		lean = -dir * (5.5 * w) + Vector2(0, -2.5 * w)
		tilt_angle = -sign_x * 0.22 * w
	elif swing > 0.0:
		pose = "out"
		var s := clampf(swing, 0.0, 1.0)
		lean = dir * (7.5 * s)
		tilt_angle = sign_x * 0.24 * s
	elif moving:
		if absf(step) > 0.30:
			pose = "left" if step < 0 else "right"
		lean = Vector2(0, -absf(step) * 3.0)
		tilt_angle = step * 0.05
	else:
		lean = Vector2(0, sin(clock * 3.4 + seed_offset) * 1.0)

	var p := (pos + lean).round()
	var tex: Texture2D = proto_sprite(code, pose)
	if tex == null:
		return
	var color := Color.WHITE
	if flash > 0.0:
		color = Color(1.6, 1.5, 1.4)
	elif stun > 0.0:
		color = Color("b6bce8")

	canvas.draw_set_transform(p, tilt_angle, Vector2(sign_x, 1.0))
	var rect := Rect2(-size * 0.5, -size + 3.0, size, size)
	canvas.draw_texture_rect(tex, rect, false, color)
	canvas.draw_set_transform(Vector2.ZERO)

	# Visual windup / strike accent so attack timing is readable even in a chaotic fight
	if stun <= 0.0:
		var body_center := p + Vector2(0, -size * 0.52)
		if cast_t >= 0.0:
			var orb_p := p + Vector2(sign_x * size * 0.26, -size * (0.78 + 0.14 * cast_t))
			var orb_r := 3.0 + 5.5 * cast_t
			canvas.draw_circle(orb_p, orb_r * 1.8, Color(tint_accent, 0.24 + 0.20 * cast_t))
			canvas.draw_circle(orb_p, orb_r, Color(tint_accent, 0.85))
			canvas.draw_circle(orb_p, orb_r * 0.45, Color("fff9d6"))
			canvas.draw_arc(pos, size * 0.44, -PI * 0.5, -PI * 0.5 + TAU * clampf(cast_t, 0.01, 1.0), 28, tint_accent, 2.5)
		elif windup >= 0.0:
			var w := clampf(windup, 0.0, 1.0)
			var glint := body_center - dir * (size * 0.28) + Vector2(0, -size * 0.34 * w)
			var r := 2.0 + 4.0 * w
			canvas.draw_circle(glint, r * 1.7, Color(tint_accent, 0.18 + 0.28 * w))
			canvas.draw_line(glint - Vector2(r * 1.5, 0), glint + Vector2(r * 1.5, 0), Color("fff7cf", 0.75 * w), 1.8)
			canvas.draw_line(glint - Vector2(0, r * 1.5), glint + Vector2(0, r * 1.5), Color("fff7cf", 0.75 * w), 1.8)
		elif swing > 0.0:
			var s := clampf(swing, 0.0, 1.0)
			if melee:
				# Crisp forward cleave arc in attack direction
				var base_ang := dir.angle()
				var arc_r := size * 0.68
				var span := 1.15
				var start_a := base_ang - span * 0.55
				var end_a := base_ang + span * 0.55
				canvas.draw_arc(body_center, arc_r, start_a, end_a, 14, Color(tint_accent, 0.55 * s), 5.0 * s)
				canvas.draw_arc(body_center, arc_r + 2.0, start_a + 0.12, end_a - 0.12, 12, Color("fff9dc", 0.90 * s), 2.2 * s)
			else:
				var muzzle := body_center + dir * (size * 0.45)
				canvas.draw_circle(muzzle, 8.0 * s, Color(tint_accent, 0.45 * s))
				canvas.draw_circle(muzzle, 3.5 * s, Color("fff9dc", 0.95 * s))
