extends "res://scenes/rpg/survival/dialogs.gd"
const Valley = preload("res://scenes/trilane/valley.gd")
const Chart = preload("res://Sprites/Trilane/Map.png")
const Soil = preload("res://Sprites/Trilane/Valley.png")
const SQUARE := Rect2(1142,614,96,96)


func map_frame(area: Rect2) -> Rect2:
	return SQUARE if area.size == Valley.SIZE else MAP


func _map_background(b, area: Rect2) -> void:
	if not b.rogue:
		super(b,area)
		return
	# The same fog as the field, with the roads legible underneath.
	draw_texture_rect(Chart,SQUARE,false)
	for p: Vector2 in b.valley.felled:
		var at := SQUARE.position + p / Valley.SIZE * SQUARE.size
		var source := Rect2(p/Valley.SIZE*Soil.get_size()-Vector2.ONE*12,Vector2.ONE*24)
		draw_texture_rect_region(Soil,Rect2(at-Vector2.ONE*0.5,Vector2.ONE),source)
	draw_texture_rect(b.exploration.fog(),SQUARE,false,Color(1,1,1,0.59))
	draw_rect(SQUARE.grow(1),BRASS,false,1)
	for dx in [-1,1]:
		var p := MAP.get_center()+Vector2(dx*59,0)
		draw_line(p-Vector2(0,31),p+Vector2(0,31),Color(BRASS,0.42))
		_gem(p,5,BRASS)
		_gem(p,3,INK)


func _start(b) -> void:
	super(b)
	if not b.rogue: return
	# The static survey never reveals live enemy or loot positions.
	var area := Rect2(812,139,384,384)
	var center := area.get_center().x
	_frame(Rect2(794,86,420,490))
	_trim(Vector2(center,114),300)
	_plate(Rect2(center-88,98,176,32),SLATE,SLATE)
	_label("三 路 战 场",center,113,22,IVORY,true)
	draw_rect(area.grow(2),BRASS)
	draw_texture_rect(Chart,area,false)
	var previous: Vector2 = area.get_center()
	for i in 5:
		var point: Vector2 = area.position + b.squads[i].home/Valley.SIZE * area.size
		draw_line(previous,point,INK,4)
		draw_line(previous,point,GOLD,2)
		previous = point
	for i in 5:
		var point: Vector2 = area.position + b.squads[i].home/Valley.SIZE * area.size
		draw_circle(point,10,INK)
		draw_circle(point,10,MINT if i==0 else GOLD,false,1.5)
		_label(str(i+1),point.x,point.y,13,IVORY,true)
	_gem(area.get_center(),9,INK)
	_gem(area.get_center(),6,MINT)
	_label("篝火出发   ·   沿中路清五营   ·   塔和基地仅作地标",center,548,14,GOLD)
