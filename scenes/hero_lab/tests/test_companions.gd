extends SceneTree

const Field := preload("res://scenes/hero_lab/field.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	const Companions := preload("res://scenes/hero_lab/companions.gd")
	var seen := {}
	var count := 0
	var tiles := Image.create_empty(400,120,false,Image.FORMAT_RGBA8)
	tiles.fill(Color("182733"))
	for label in Companions.TYPES:
		for pose in ["","out","up"]:
			var bitmap := Companions.new().frame(label,pose)
			check(bitmap.get_used_rect().get_area()>=250,label+" missing sprite")
			if pose!="": continue
			var h := hash(bitmap.get_data())
			check(not seen.has(h),label+" overlaps "+str(seen.get(h)))
			seen[h] = label
			tiles.blit_rect(bitmap,Rect2i(0,0,40,40),Vector2i((count%10)*40,(count/10)*40))
			count += 1
	check(count>=30,"unit coverage")
	if "--capture" in OS.get_cmdline_user_args():
		tiles.resize(1200,360,Image.INTERPOLATE_NEAREST)
		var path := ProjectSettings.globalize_path("res://build/hero-lab-dev/companions.png")
		check(tiles.save_png(path)==OK,"sheet")
	print("Companion coverage ",count)
	print("companions: failures=",failures)
	quit(int(failures>0))
