extends SceneTree

const Reference := preload("res://scenes/hero_lab/reference.gd")
const Field := preload("res://scenes/hero_lab/field.gd")

func _init() -> void:
	var ref := Reference.new()
	var ok := not ref.launch("none", 1, false, true).is_empty()
	ok = ok and not ref.launch("H004", 26, true, true).is_empty()
	var f := Field.new("H004",6,true)
	f.scepter = true
	f.target_code = "Ewar"
	f.pack = true
	f.reset(200)
	for index in [0,0,1,2,3,4]:
		ok = ok and f.learn(index)
	ok = ok and f.hero.max_hp == 1053 and f.hero.max_mp == 865
	f.cast(3)
	f.advance(28)
	ok = ok and f.total == 450 and f.state.last.after == 585
	f.reset(400)
	ok = ok and not ref.launch_field(f,true).is_empty()
	f.reset(200)
	print("local reference: ", ref.folder, " icons=", ref.icons.size(), " available=", ref.available())
	if "--local" in OS.get_cmdline_user_args():
		ok = ok and ref.icons.size() == 217 and ref.icons.has("A0BR")
		ok = ok and ref.available() and ref.launch("H004", 6, false, true).is_empty()
		ok = ok and ref.launch("H00U", 25, true, true).is_empty()
		ok = ok and ref.launch_field(f,true).is_empty()
		f.select("Nfir",16,false)
		f.Kits.set_souls(f,36)
		f.counter = true
		f.night = true
		f.immune = true
		ok = ok and ref.launch_field(f,true).is_empty()
		ok = ok and not ref.running()
	quit(0 if ok else 1)
