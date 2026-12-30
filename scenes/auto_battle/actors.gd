extends RefCounted
## The archer retains the Hunt portrait. A green hood distinguishes the enemy sniper.
const SKINS := {
	"ranger": {
		"face": preload("res://Sprites/Actor/Characters/Hunter/Faceset.png"),
		"idle": preload("res://Sprites/Actor/Characters/Hunter/SeparateAnim/Idle.png"),
		"walk": preload("res://Sprites/Actor/Characters/Hunter/SeparateAnim/Walk.png"),
		"attack": preload("res://Sprites/Actor/Characters/Hunter/SeparateAnim/Attack.png")
	},
	"mage": {
		"face": preload("res://Sprites/Actor/Characters/NinjaMageOrange/Faceset.png"),
		"idle": preload("res://Sprites/Actor/Characters/NinjaMageOrange/SeparateAnim/Idle.png"),
		"walk": preload("res://Sprites/Actor/Characters/NinjaMageOrange/SeparateAnim/Walk.png"),
		"attack": preload("res://Sprites/Actor/Characters/NinjaMageOrange/SeparateAnim/Attack.png")
	},
	"vanguard": {
		"face": preload("res://Sprites/Actor/Characters/KnightGold/Faceset.png"),
		"idle": preload("res://Sprites/Actor/Characters/KnightGold/SeparateAnim/Idle.png"),
		"walk": preload("res://Sprites/Actor/Characters/KnightGold/SeparateAnim/Walk.png"),
		"attack": preload("res://Sprites/Actor/Characters/KnightGold/SeparateAnim/Attack.png")
	},
	"guard": {
		"face": preload("res://Sprites/Actor/Characters/Knight/Faceset.png"),
		"idle": preload("res://Sprites/Actor/Characters/Knight/SeparateAnim/Idle.png"),
		"walk": preload("res://Sprites/Actor/Characters/Knight/SeparateAnim/Walk.png"),
		"attack": preload("res://Sprites/Actor/Characters/Knight/SeparateAnim/Attack.png")
	},
	"healer": {
		"face": preload("res://Sprites/Actor/Characters/Shaman/Faceset.png"),
		"idle": preload("res://Sprites/Actor/Characters/Shaman/SeparateAnim/Idle.png"),
		"walk": preload("res://Sprites/Actor/Characters/Shaman/SeparateAnim/Walk.png"),
		"attack": preload("res://Sprites/Actor/Characters/Shaman/SeparateAnim/Attack.png")
	},
	"sniper": {
		"face": preload("res://Sprites/Actor/Characters/CamouflageGreen/Faceset.png"),
		"idle": preload("res://Sprites/Actor/Characters/CamouflageGreen/SeparateAnim/Idle.png"),
		"walk": preload("res://Sprites/Actor/Characters/CamouflageGreen/SeparateAnim/Walk.png"),
		"attack": preload("res://Sprites/Actor/Characters/CamouflageGreen/SeparateAnim/Attack.png")
	}
}
const SWORD := preload("res://Sprites/Items/Weapons/BigSword/Sprite.png")
const WAND := preload("res://Sprites/Items/Weapons/MagicWand/Sprite.png")
const LONGBOW := preload("res://Sprites/Items/Weapons/Bow2/Sprite.png")
const BOW := preload("res://Sprites/Items/Weapons/Bow/Sprite.png")
const INK := Color("101924")


func draw_face(canvas: CanvasItem, kind: String, rect: Rect2) -> void:
	canvas.draw_texture_rect(SKINS[kind].face, rect, false)


func draw_actor(canvas: CanvasItem, kind: String, foot: Vector2, side: int,
		zoom: float, time: float, attack: float = 0.0, hurt: float = 0.0,
		moving: bool = false, fade: float = 1.0) -> void:
	if fade <= 0.0:
		return
	var facing := 1.0 if side == 0 else -1.0
	var striking := attack > 0.0 and attack < 1.0
	var sheet: Texture2D = SKINS[kind].attack if striking else (
		SKINS[kind].walk if moving else SKINS[kind].idle)
	var frame := int(time * 10.0) % 4 if moving and not striking else 0
	var region := Rect2(48 if side == 0 else 32, frame * 16, 16, 16)
	var breath := 0.0 if moving else sin(time * 3.2) * 0.32
	var drive := sin(PI * attack) if striking else 0.0
	var base := (foot + Vector2(facing * (drive * 1.4 - hurt), breath - drive * 0.5) * zoom).round()
	var rect := Rect2((base - Vector2(8, 16) * zoom).round(), Vector2.ONE * 16 * zoom)
	for offset: Vector2 in [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT]:
		var edge := Rect2(rect.position + offset * maxf(1, roundf(zoom * 0.4)), rect.size)
		canvas.draw_texture_rect_region(sheet, edge, region, Color(INK, fade))
	var tint := Color.WHITE.lerp(Color(3.0, 1.85, 1.5), hurt)
	canvas.draw_texture_rect_region(sheet, rect, region, Color(tint, fade))

	# The weapon socket follows the outstretched hand in the attack frame.
	var hand := (base + Vector2(facing * (5.3 + drive * 2.6), -3.9 - drive) * zoom).round()
	var scale := Vector2(zoom * facing, zoom)
	var color := Color(Color.WHITE, fade)
	match kind:
		"vanguard":
			var swing := smoothstep(0.18, 0.56, attack) - smoothstep(0.61, 1.0, attack)
			canvas.draw_set_transform(hand, facing * (0.33 - 0.65 * drive + swing * 1.8), scale)
			canvas.draw_texture_rect(SWORD, Rect2(-2.35, -8.7, 4.7, 10.75), false, color)
		"guard":
			canvas.draw_set_transform(hand, -0.13 * facing * (1.0 - drive), scale)
			_shield(canvas, fade)
		"ranger", "sniper":
			var bow := LONGBOW if kind == "ranger" else BOW
			canvas.draw_set_transform(hand, -facing * PI * 0.5, scale)
			canvas.draw_texture_rect(bow, Rect2(-5.3, -0.5, 10.6, 4.95), false, color)
		"mage", "healer":
			canvas.draw_set_transform(hand, facing * (0.18 + 0.95 * drive), scale)
			canvas.draw_texture_rect(WAND, Rect2(-1.65, -8.6, 3.3, 11.88), false, color)
			var gem := Color("52f7a7") if kind == "healer" else Color("ff9145")
			canvas.draw_rect(Rect2(-0.94, -7.94, 1.88, 1.32), Color(gem, fade))
			canvas.draw_rect(Rect2(-0.94, -7.94, 0.66, 0.66), color)
	canvas.draw_set_transform(Vector2.ZERO)


func _shield(canvas: CanvasItem, alpha: float) -> void:
	var rim := PackedVector2Array([Vector2(-3, -4), Vector2(3, -4), Vector2(3, 0.9),
		Vector2(2, 2), Vector2(0, 3.5), Vector2(-2, 2), Vector2(-3, 0.9)])
	canvas.draw_colored_polygon(rim, Color("355578", alpha))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(0, -4), Vector2(3, -4),
		Vector2(3, 0.9), Vector2(2, 2), Vector2(0, 3.5)]), Color("1e324e", alpha))
	rim.append(rim[0])
	canvas.draw_polyline(rim, Color(INK, alpha), 1.2)
	canvas.draw_polyline(rim, Color("f5ce7e", alpha), 0.57)
	canvas.draw_rect(Rect2(-0.4, -2.75, 0.8, 4.7), Color("ffdf94", alpha))
	canvas.draw_rect(Rect2(-1.75, -1.4, 3.5, 0.8), Color("ffdf94", alpha))
