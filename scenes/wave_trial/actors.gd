extends Node2D
## The simulation owns the units. This layer only retains short-lived animation state.

const HERO_IDLE := preload("res://Sprites/Actor/Characters/NinjaMageOrange/SeparateAnim/Idle.png")
const HERO_WALK := preload("res://Sprites/Actor/Characters/NinjaMageOrange/SeparateAnim/Walk.png")
const HERO_CAST := preload("res://Sprites/Actor/Characters/NinjaMageOrange/SeparateAnim/Attack.png")
const MONSTERS := {
	"mouse": preload("res://Sprites/Actor/Monsters/Mouse/SpriteSheet.png"),
	"rex": preload("res://Sprites/Actor/Monsters/Grey Trex/SpriteSheet.png"),
	"eye": preload("res://Sprites/Actor/Monsters/Eye/Eye.png"),
	"dragon": preload("res://Sprites/Actor/Monsters/Dragon/SpriteSheet.png"),
}
const BOSS_IDLE := preload("res://Sprites/Actor/Boss/GiantRedSamurai/Idle.png")
const BOSS_WALK := preload("res://Sprites/Actor/Boss/GiantRedSamurai/Walk.png")
const BOSS_RAISE := [
	preload("res://Sprites/Actor/Boss/GiantRedSamurai/ChargeLeft.png"),
	preload("res://Sprites/Actor/Boss/GiantRedSamurai/ChargeRight.png"),
]
const BOSS_CUT := [
	preload("res://Sprites/Actor/Boss/GiantRedSamurai/AttackLeft.png"),
	preload("res://Sprites/Actor/Boss/GiantRedSamurai/AttackRight.png"),
]
const CYAN := Color("#5bf8f3")
const GOLD := Color("#f7c86a")
const INK := Color("#09141e")
const RIM_OFFSETS := [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

var _time := 0.0
var _target := -1
var _hover := -1
var _units: Array = []
var _poses := {}
var _masks := {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# One white silhouette per sheet for bright hit flashes and selection outlines.
	var sheets := [HERO_IDLE, HERO_WALK, HERO_CAST, BOSS_IDLE, BOSS_WALK]
	sheets.append_array(MONSTERS.values())
	sheets.append_array(BOSS_RAISE)
	sheets.append_array(BOSS_CUT)
	for sheet: Texture2D in sheets:
		var alpha := sheet.get_image()
		if alpha == null or alpha.is_empty():
			continue
		if alpha.is_compressed() and alpha.decompress() != OK:
			continue
		var white := Image.create_empty(alpha.get_width(), alpha.get_height(), false, Image.FORMAT_RGBA8)
		white.fill(Color.WHITE)
		var mask := Image.create_empty(alpha.get_width(), alpha.get_height(), false, Image.FORMAT_RGBA8)
		mask.blit_rect_mask(white, alpha, Rect2i(Vector2i.ZERO, alpha.get_size()), Vector2i.ZERO)
		_masks[sheet] = ImageTexture.create_from_image(mask)


func sync(units: Array, target_id: int, hover_id: int, delta: float) -> void:
	_time += delta
	_target = target_id
	_hover = hover_id
	_units = units.duplicate()
	_units.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.y < b.pos.y)
	var current := {}
	for u: Dictionary in _units:
		var hp := clampf(u.hp / float(u.max_hp), 0.0, 1.0)
		var pose: Dictionary = _poses.get(u.id, {"hp": hp, "windup": -1.0, "swing": 0.0})
		pose.hp = maxf(hp, move_toward(pose.hp, hp, delta * 0.8))
		pose.swing = maxf(0.0, pose.swing - delta)
		if pose.windup >= 0.0 and u.windup < 0.0 and u.stun <= 0.0:
			pose.swing = 0.2
		pose.windup = u.windup
		current[u.id] = pose
	_poses = current
	queue_redraw()


func _draw() -> void:
	for u: Dictionary in _units:
		_draw_base(u)
	for u: Dictionary in _units:
		_draw_actor(u, _poses[u.id])
	for u: Dictionary in _units:
		_draw_bar(u, _poses[u.id])


func _draw_base(u: Dictionary) -> void:
	var pos: Vector2 = u.pos.round()
	var hero: bool = u.kind == "hero"
	var boss: bool = u.kind == "boss"
	var radius := 55.0 if boss else (27.0 if hero else 20.0)
	var depth := roundf(radius * 0.32)
	var shadow := Color("05141d92")
	draw_rect(Rect2(pos.x - radius, pos.y - depth * 0.5, 2.0 * radius, depth), shadow)
	for edge in [-1, 1]:
		draw_rect(Rect2(pos.x - radius * 0.75, pos.y + edge * depth * 0.75 - depth * 0.25,
				radius * 1.5, depth * 0.5), shadow)
	if not hero and u.id != _target and u.id != _hover:
		return
	var tint := CYAN if hero else GOLD
	var rx := radius + 7.0
	var pulse := 0.5 + 0.5 * sin(_time * 4.5)
	var loop := PackedVector2Array()
	for i in 49:
		loop.append(pos + (Vector2.from_angle(i * TAU / 48.0) * Vector2(rx, rx * 0.39)).round())
	draw_polyline(loop, Color(tint, 0.09 + pulse * 0.05), 10.0)
	draw_polyline(loop, Color(INK, 0.7), 4.0)
	draw_polyline(loop, tint, 2.0)
	for side in [-1, 1]:
		_diamond(pos + Vector2(side * rx, 0), 4.0, tint)


func _draw_actor(u: Dictionary, pose: Dictionary) -> void:
	var pos: Vector2 = u.pos
	var facing: Vector2 = u.dir
	var phase := _time + float(u.id) * 0.637
	var hero: bool = u.kind == "hero"
	var boss: bool = u.kind == "boss"
	var charge: float = u.windup
	var swing: float = pose.swing / 0.2
	var stunned: bool = u.stun > 0.0
	if stunned:
		charge = -1.0
		swing = 0.0
	if charge >= 0.0:
		pos -= facing * (5.0 if boss else 3.0) * charge
	elif swing > 0.0:
		pos += facing * (10.0 if boss else 6.0) * swing
	if u.kind == "eye":
		pos.y -= 6.0 + sin(phase * 4.0) * 3.0
	elif not u.moving and not boss:
		pos.y -= sin(phase * 3.6) * 1.1

	var texture: Texture2D
	var region: Rect2
	var scale_px := 3.0
	var pivot := Vector2(8, 16)
	if boss:
		var side := 0 if facing.x < 0.0 else 1
		if charge >= 0.0 or swing > 0.0:
			texture = BOSS_RAISE[side] if charge >= 0.0 else BOSS_CUT[side]
			var frame := mini(2, int(charge * 3.0)) if charge >= 0.0 else mini(3, int((1.0 - swing) * 4.0))
			region = Rect2(frame * 96, 0, 96, 96)
			pivot = Vector2(48, 77)
		else:
			texture = BOSS_WALK if u.moving else BOSS_IDLE
			var frame := int(phase * (10.0 if u.moving else 6.0)) % 6
			region = Rect2(frame * 96, 0, 96, 48)
			pivot = Vector2(48, 43)
		scale_px = 2.5
	else:
		# The source sheets encode down/up/left/right in columns and steps in rows.
		var column := 1 if facing.y < 0.0 else 0
		if absf(facing.x) > absf(facing.y):
			column = 2 if facing.x < 0.0 else 3
		var row := 0
		if hero:
			scale_px = 4.0
			if swing > 0.0 or charge >= 0.5:
				texture = HERO_CAST
			elif u.moving:
				texture = HERO_WALK
				row = int(phase * 10.0) % 4
			else:
				texture = HERO_IDLE
		else:
			texture = MONSTERS[u.kind]
			row = int(phase * (8.0 if u.moving else 3.0)) % 4
			if u.kind == "mouse":
				scale_px = 3.5
		region = Rect2(column * 16, row * 16, 16, 16)
	var rect := Rect2((pos - pivot * scale_px).round(), region.size * scale_px)
	var silhouette: Texture2D = _masks.get(texture, texture)
	var marked: bool = not hero and (u.id == _hover or u.id == _target)
	var border := GOLD if marked else (Color("#174552") if hero else INK)
	for offset: Vector2 in RIM_OFFSETS:
		draw_texture_rect_region(silhouette, Rect2(rect.position + offset * 2.0, rect.size), region, border)
	draw_texture_rect_region(texture, rect, region, Color("#a7b4de") if stunned else Color.WHITE)
	if u.flash > 0.0:
		draw_texture_rect_region(silhouette, rect, region, Color(1, 0.98, 0.88, u.flash * 0.85))
	elif charge > 0.0:
		draw_texture_rect_region(silhouette, rect, region, Color(CYAN if hero else GOLD, charge * 0.32))


func _draw_bar(u: Dictionary, pose: Dictionary) -> void:
	var boss: bool = u.kind == "boss"
	var hero: bool = u.kind == "hero"
	var width := 100.0 if boss else (56.0 if hero else 38.0)
	var height := 6.0 if boss else (5.0 if hero else 4.0)
	var lift := 114.0 if boss else (76.0 if hero else 59.0)
	if u.kind == "eye" or u.kind == "mouse":
		lift += 6.0
	var pos := Vector2(roundf(u.pos.x - width * 0.5), maxf(4.0, roundf(u.pos.y - lift)))
	var ratio := clampf(u.hp / float(u.max_hp), 0.0, 1.0)
	var tint := CYAN if hero else (Color("#ff5254") if boss else Color("#fa7a69"))
	var bar := Rect2(pos, Vector2(width, height))
	draw_rect(bar.grow(2), INK)
	draw_rect(bar, Color("#522b36") if not hero else Color("#15344b"))
	draw_rect(Rect2(pos, Vector2(ceilf(width * pose.hp), height)), Color("#ffe9ac"))
	draw_rect(Rect2(pos, Vector2(ceilf(width * ratio), height)), tint)
	draw_rect(Rect2(pos, Vector2(ceilf(width * ratio), 1.0)), Color(1, 1, 1, 0.5))
	if boss:
		_diamond(pos + Vector2(-5, 3), 5.0, GOLD)
		_diamond(pos + Vector2(width + 5, 3), 5.0, GOLD)
	if u.stun > 0.0:
		for i in 3:
			var orbit := Vector2.from_angle(_time * 5.0 + i * TAU / 3.0) * Vector2(13, 4)
			_diamond(pos + Vector2(width * 0.5, -11) + orbit.round(), 3.0, GOLD)
	elif u.id == _target and not hero:
		var point := pos + Vector2(width * 0.5, -6.0 - roundf(sin(_time * 5.0) * 2.0))
		draw_colored_polygon(PackedVector2Array([point, point + Vector2(-6, -6), point + Vector2(6, -6)]), GOLD)


func _diamond(center: Vector2, radius: float, tint: Color) -> void:
	var half := roundf(radius * 0.5)
	draw_rect(Rect2(center.x - radius, center.y - half, radius * 2.0, half * 2.0), tint)
	draw_rect(Rect2(center.x - half, center.y - radius, half * 2.0, radius * 2.0), tint)
	draw_rect(Rect2(center - Vector2.ONE, Vector2(2, 2)), Color("#fffbd6"))
