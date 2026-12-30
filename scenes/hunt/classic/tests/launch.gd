extends SceneTree
## Exercise the actual two-way scene links. No preference or result is saved.
const ORIGINAL := "res://scenes/hunt/main.tscn"
const CLASSIC := "res://scenes/hunt/classic.tscn"
var errors := 0
var checks := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)


func _press(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode=code
	event.pressed=true
	root.push_input(event,true)
	event.pressed=false
	root.push_input(event,true)


func _initialize() -> void:
	await process_frame
	_check(change_scene_to_file(ORIGINAL)==OK,"open v4")
	await scene_changed
	await process_frame
	for turn in 4:
		var game = current_scene
		game.persist=false
		game.muted=true
		var classic := turn%2==1
		_check(game.scene_file_path==(CLASSIC if classic else ORIGINAL),"proper scene path")
		_check(game.loadout.group_count==(34 if classic else 30),"proper pool")
		_check(game.battle.phase=="ready" and game.screen=="","clean start")
		_check(game.record_path.ends_with("683d.cfg")==classic,"separate records")
		_check(game.hud.action_at(Vector2(326,462) if classic else Vector2(246,403))[0]=="mode","visible entry button")
		var roster := ["影魔","火女","烬林术士","铁誓卫士","赤羽游侠"] if classic else ["烬林术士","铁誓卫士","赤羽游侠"]
		for name in roster:
			_check(game.battle.hero.name==name and game.battle.hero.build==game.loadout,"cycle to "+name)
			_press(KEY_H)
		_check(game.hero_index==0,"wrap after the configured roster")
		_press(KEY_F4)
		await scene_changed
		await process_frame
	_check(current_scene.scene_file_path==ORIGINAL,"v4 round trip")
	print("6.83d mode switch: %d checks, %d failures" % [checks,errors])
	quit(1 if errors else 0)
