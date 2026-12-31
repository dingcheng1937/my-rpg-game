extends Control

const BG := Color("0d151c")
const PANEL := Color("15232b")
const PLATE := Color("1c3037")
const HAIR := Color("324851")
const WHITE := Color("f1f3e9")
const GOLD := Color("f3cf84")
const MUTED := Color("a0b4bb")
const WASH := Color("6d8995")
const GREEN := Color("75e2bd")
const BLUE := Color("89c9fd")
const RED := Color("ff9378")
const DARK := Color("071016")
const ACCENT := {"力量":Color("f59076"), "敏捷":Color("8dd7a7"), "智力":Color("8cc9ff")}
var font: Font


func setup_font() -> void:
	var system := SystemFont.new()
	system.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"])
	font = system
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func panel(r: Rect2, fill: Color, edge := Color.TRANSPARENT, line_width := 1.0) -> void:
	draw_rect(r, fill)
	if edge.a > 0: draw_rect(r.grow(-line_width * 0.5), edge, false, line_width)


func write(x: float, y: float, value: String, size_px := 16, tint := WHITE,
		width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT, weight := false) -> void:
	var at := Vector2(roundf(x), roundf(y))
	if width > 0:
		while size_px > 11 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > width:
			size_px -= 1
	if weight:
		draw_string_outline(font, at, value, align, width, size_px, 1, Color(tint, 0.62))
	draw_string(font, at, value, align, width, size_px, tint)


func center(r: Rect2, value: String, size_px := 16, tint := WHITE, weight := false) -> void:
	write(r.position.x, r.get_center().y + size_px * 0.36, value, size_px, tint, r.size.x, HORIZONTAL_ALIGNMENT_CENTER, weight)


func diamond(p: Vector2, radius: float, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(0,-radius), p + Vector2(radius,0),
		p + Vector2(0,radius), p + Vector2(-radius,0)]), tint)


func crest(p: Vector2, attribute: String, radius: float) -> void:
	var c: Color = ACCENT[attribute]
	diamond(p, radius, c.darkened(0.58))
	diamond(p, radius - 2, c.darkened(0.79))
	draw_set_transform(p, 0, Vector2.ONE * (radius / 16))
	match attribute:
		"力量":
			draw_colored_polygon(PackedVector2Array([Vector2(-6,-6),Vector2(6,-6),Vector2(6,2),Vector2(0,9),Vector2(-6,2)]), c)
			draw_colored_polygon(PackedVector2Array([Vector2(0,-4),Vector2(4,-4),Vector2(4,2),Vector2(0,6)]), c.darkened(0.5))
		"敏捷":
			draw_colored_polygon(PackedVector2Array([Vector2(-7,7),Vector2(-2,-4),Vector2(8,-8),Vector2(5,2)]), c)
			draw_line(Vector2(-6,6), Vector2(3,-3), c.darkened(0.56), 1.5, true)
		"智力":
			diamond(Vector2.ZERO, 7, c)
			diamond(Vector2.ZERO, 3, c.darkened(0.65))
			draw_line(Vector2(0,-10), Vector2(0,10), c, 1)
	draw_set_transform(Vector2.ZERO)


func draw_picture(texture: Texture2D, r: Rect2, tint := Color.WHITE, flip := false) -> void:
	if texture == null: return
	if flip:
		draw_set_transform(r.get_center(),0,Vector2(-1,1))
		draw_texture_rect(texture, Rect2(-r.size/2, r.size), false, tint)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(texture, r, false, tint)
