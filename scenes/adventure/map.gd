@tool
extends Node2D
## The map is a design document. The game snapshots its direct children once per load.
const Site = preload("res://scenes/adventure/site.gd")
@export var title := ""
## 完成多少个不同的目标后解锁首领。不可超过本图的目标数。
@export_range(1,6) var required := 2


func _ready() -> void:
	set_process(Engine.is_editor_hint())
	if Engine.is_editor_hint() or get_parent() != get_tree().root: return
	# F6 on an individual map plays only this map. The launcher can register several.
	var game = load("res://scenes/adventure/main.gd").new()
	game.maps.append(load(scene_file_path))
	add_child(game)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint(): return
	var bounds := Rect2(0,0,4800,3300)
	draw_rect(bounds,Color("163636"))
	draw_rect(bounds,Color("538879"),false,5)
	for site in get_children():
		if not site is Site: continue
		for other in site.roads:
			var end := get_node_or_null(NodePath(other))
			if end is Site:
				draw_line(site.position,end.position,Color("9d805b"),32)
				draw_dashed_line(site.position,end.position,Color("dcc791"),3,28)
