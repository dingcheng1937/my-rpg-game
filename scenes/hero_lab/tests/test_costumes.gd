extends SceneTree

const Stage := preload("res://scenes/hero_lab/stage.gd")
const Paint := preload("res://scenes/hero_lab/paint.gd")
var failures := 0
var palette
var poses := ["","left","right","cast","out"]


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	var seen := {}
	for id in Stage.Book.HEROES:
		for pose in poses:
			var tex := Stage.figure(id,pose)
			if not tex:
				failures += 1
				printerr("Missing ",id,pose)
				continue
			if Stage.PIXELS.has(id): continue
			var bitmap := Stage.Costumes.new().frame(id,pose)
			var h := hash(bitmap.get_data())
			if bitmap.get_used_rect().get_area()<250 or (pose=="" and seen.has(h)):
				printerr("Bad figure ",id,pose)
				failures += 1
			if pose=="": seen[h] = id
	if "--capture" in OS.get_cmdline_user_args():
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
		palette = Paint.new()
		root.add_child(palette)
		palette.size = Vector2(1280,720)
		palette.setup_font()
		for pose in ["","out","cast"]:
			var callback := draw_all.bind(pose)
			palette.draw.connect(callback)
			palette.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			var dest: String = "res://build/hero-lab-dev/figures"+pose+".png"
			if root.get_texture().get_image().save_png(ProjectSettings.globalize_path(dest)) != OK: failures += 1
			palette.draw.disconnect(callback)
		palette.queue_free()
		await process_frame
	print("Figures: ",seen.size()," distinct costumes, ",Stage.PIXELS.size()," project sets, 5 poses each, failures=",failures)
	quit(int(failures>0))


func draw_all(pose: String) -> void:
	palette.draw_rect(Rect2(0,0,1280,720),Color("14222e"))
	var i := 0
	for id in Stage.Book.HEROES:
		var x := 3+(i%14)*91
		var y := (i/14)*90
		palette.draw_picture(Stage.figure(id,pose),Rect2(x+8,y,74,74))
		palette.center(Rect2(x,y+71,90,17),Stage.Book.HEROES[id].name,12,Color("eef4e7"))
		i += 1
