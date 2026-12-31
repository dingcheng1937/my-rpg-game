extends SceneTree

const Reference := preload("res://scenes/hero_lab/reference.gd")

func _init() -> void:
	var ref := Reference.new()
	var ok := not ref.launch("none", 1, false, true).is_empty()
	ok = ok and not ref.launch("H004", 26, true, true).is_empty()
	print("local reference: ", ref.folder, " icons=", ref.icons.size(), " available=", ref.available())
	if "--local" in OS.get_cmdline_user_args():
		ok = ok and ref.icons.size() == 217 and ref.icons.has("A0BR")
		ok = ok and ref.available() and ref.launch("H004", 6, false, true).is_empty()
		ok = ok and ref.launch("H00U", 25, true, true).is_empty()
		ok = ok and not ref.running()
	quit(0 if ok else 1)
