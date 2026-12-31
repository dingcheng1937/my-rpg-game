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
	const Symbols := preload("res://scenes/hero_lab/symbols.gd")
	var seen := {}
	var count := 0
	var tiles := Image.create_empty(28*42,16*42,false,Image.FORMAT_RGBA8)
	tiles.fill(Color("101c24"))
	for hero in Field.Book.HEROES.values():
		for s in hero.skills:
			check(Symbols.MOTIFS.has(s.id),s.id+" fallback")
			var bitmap := Symbols.new().tile(s.id)
			var h := hash(bitmap.get_data())
			check(not seen.has(h),s.id+" same artwork "+str(seen.get(h)))
			seen[h] = s.id
			tiles.blit_rect(bitmap,Rect2i(0,0,40,40),Vector2i((count%28)*42+1,(count/28)*42+1))
			count += 1
	check(count==448,"roster")
	for id in Symbols.MOTIFS:
		if not id in seen.values(): check(Symbols.icon(id)!=null,id+" extra")
	if "--capture" in OS.get_cmdline_user_args():
		var path := ProjectSettings.globalize_path("res://build/hero-lab-dev/symbols.png")
		check(tiles.save_png(path)==OK,"sheet")
	print("Symbol coverage ",count," skills and ",Symbols.MOTIFS.size()-count," auxiliary commands")
	print("symbols: failures=",failures)
	quit(int(failures>0))
