extends SceneTree
## --headless --script res://tools/wave_trial/scan_assets.gd
const Assets = preload("res://tools/wave_trial/assets.gd")
const CSV = preload("res://tools/wave_trial/csv_table.gd")
const OUT := "res://design/wave_trial/_catalog"
var assets := Assets.new()
var failed := false


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	await process_frame
	if DirAccess.make_dir_recursive_absolute(OUT) != OK:
		printerr("无法创建 " + OUT)
		quit(1)
		return
	_catalog("characters", "sprite_dir", "hero", _folders(Assets.HERO_DIR))
	_catalog("monsters", "sprite", "grid", _files(Assets.GRID_DIR, ".png", ["Faceset.png"]))
	_catalog("bosses", "sprite", "boss", _folders(Assets.BOSS_DIR))
	_catalog("skill_icons", "icon", "icon", _files(Assets.ICON_DIR, ".png", ["Preview.png"]))
	var sounds := []
	for path in _files(Assets.SOUND_DIR, ".wav"):
		sounds.append([path.trim_prefix(Assets.SOUND_DIR).trim_suffix(".wav"), path])
	_save("sounds", ["sfx", "path"], sounds)
	quit(1 if failed else 0)


func _folders(folder: String) -> Array:
	var paths := []
	for child in DirAccess.get_directories_at("res://" + folder):
		paths.append(folder.path_join(child))
	return paths


func _files(folder: String, suffix: String, skip := []) -> Array:
	var paths := []
	for file in DirAccess.get_files_at("res://" + folder):
		if file.ends_with(suffix) and file not in skip:
			paths.append(folder.path_join(file))
	for child in _folders(folder):
		paths.append_array(_files(child, suffix, skip))
	paths.sort()
	return paths


func _catalog(table: String, column: String, mode: String, paths: Array) -> void:
	var rows := []
	var valid := 0
	for path: String in paths:
		var report := assets.describe(path, mode)
		var ok: bool = report.problems.is_empty()
		if ok: valid += 1
		var entry := path.trim_prefix(Assets.ICON_DIR).trim_suffix(".png") if mode == "icon" else path
		rows.append([entry, "是" if ok else "否", "; ".join(report.sizes), "；".join(report.problems)])
	_save(table, [column, "compatible", "dimensions", "issues"], rows)
	print("  %s 布局可用 %d / %d" % [mode, valid, rows.size()])


func _save(table: String, header: PackedStringArray, rows: Array) -> void:
	var path := OUT.path_join(table + ".csv")
	if rows.is_empty() or CSV.write_table(path, header, rows) != OK:
		printerr("没有扫描结果或无法写入 " + path)
		failed = true
	else:
		print("%s: %d" % [table, rows.size()])
