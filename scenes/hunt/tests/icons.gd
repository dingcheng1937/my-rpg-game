extends SceneTree
## Render the four illustrated index pages with the same UI and icons as the game.
const Items = preload("res://scenes/hunt/items.gd")
const OUT := "res://build/EmberHunt-v4-QA"


class Gallery extends "res://scenes/hunt/gear_panel.gd":
	var entries := []
	var sheet := 0

	func _draw() -> void:
		draw_rect(Rect2(0,0,1280,720),INK)
		var titles := ["属性与基础材料","战靴、兵器与法器","进阶装备与补给","合成卷轴"]
		_gem(Vector2(41,32),13,GOLD)
		_gem(Vector2(41,32),9,INK)
		_gem(Vector2(41,32),5,JADE)
		_label("烬林 · 荒野追猎",68,31,22,PAPER,false,250,true)
		_label(titles[sheet],640,31,23,GOLD,true,460,true)
		_label("装备图鉴     %02d   /   04" % (sheet+1),1082,31,17,MUTED)
		_rule(27,62,1226)
		for i in entries.size():
			var id: int = entries[i]
			var center := Vector2(109+(i%8)*152,112+floori(i/8.0)*99)
			var edge: Color = LINE if Items.scroll(id) else TINT[Items.tier(id)]
			_frame(Rect2(center-Vector2(34,34),Vector2(68,68)),WELL,edge,true)
			_icon(id,center,60)
			if Items.active(id):
				_gem(center+Vector2(32,28),8,INK)
				_gem(center+Vector2(32,28),5,JADE)
			var name_: String = Items.title(id)
			if Items.scroll(id): name_ = name_.trim_suffix("卷轴")
			_label(name_,center.x,center.y+47,15,PAPER if id not in Items.REFERENCE else MUTED,true,147)
		_rule(27,673,1226)
		_gem(Vector2(40,697),5,JADE)
		_label("可主动使用",57,696,15,JADE)
		_label("按 C 搜索名称、查看材料与升级路线",640,696,15,MUTED,true)
		_label("%d 件  ·  共 188 件" % entries.size(),1121,696,15,GOLD)


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var board := Gallery.new()
	root.add_child(board)
	board.show()
	var ids := Items.IDS.filter(func(id): return not Items.scroll(id))
	ids.append_array(Items.SCROLLS)
	var first := 0
	for sheet in 4:
		var end := [48,96,143,188][sheet] as int
		board.sheet = sheet
		board.entries = ids.slice(first,end)
		first = end
		board.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(OUT.path_join("items-%d.png" % (sheet+1))) != OK:
			push_error("Index page failed")
			quit(1)
			return
	board.queue_free()
	await process_frame
	print("Hunt gallery: %d icons" % first)
	quit()
