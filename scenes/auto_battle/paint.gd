extends Node2D
## Shared palette and sharp, chamfered metal frames. Coordinates are in a 1280×720 canvas.
const GOLD := Color("ffd98b")
const PAPER := Color("fcf2dc")
const INK := Color("0a121d")
const MUTED := Color("a2b6bf")
const BRASS := Color("9e8557")
const TEAM := [Color("62ebc5"), Color("ff8b77")]
const BG := Color("101d28")
const RIM := Color("384e5a")
var game
var regular := SystemFont.new()
var bold := SystemFont.new()


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	regular.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","SimHei"])
	bold.font_names = regular.font_names
	bold.font_weight = 700


func text(value: String, at: Vector2, size := 16, color := PAPER, heavy := false, centered := false, outline := false) -> void:
	var font := bold if heavy else regular
	var pos := at
	if centered: pos.x -= font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x * 0.5
	pos.y += (font.get_ascent(size) - font.get_descent(size))*0.5
	pos = pos.round()
	if outline: draw_string_outline(font,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,4,Color(INK,color.a))
	draw_string(font,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)


func cut(r: Rect2, c: Color, bevel := 5.0) -> void:
	var a := r.position
	var b := r.end
	var dx := Vector2(bevel,0)
	var dy := Vector2(0,bevel)
	var tr := Vector2(b.x,a.y)
	var bl := Vector2(a.x,b.y)
	draw_colored_polygon(PackedVector2Array([a+dx,tr-dx,tr+dy,b-dy,b-dx,bl+dx,bl-dy,a+dy]),c)


func frame(r: Rect2, fill: Color, edge := RIM, bevel := 5.0) -> void:
	cut(r,edge,bevel)
	cut(r.grow(-1),fill,bevel-0.5)


func gem(p: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*radius,p+Vector2.RIGHT*radius,
		p+Vector2.DOWN*radius,p+Vector2.LEFT*radius]),color)


func rule(a: Vector2, b: Vector2, c := BRASS) -> void:
	draw_line(a,b,c)
	gem(a,3,c)
	gem(b,3,c)
