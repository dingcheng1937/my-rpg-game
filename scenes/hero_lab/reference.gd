extends RefCounted

const Book := preload("res://scenes/hero_lab/book.gd")
const ICON_BYTES := 64 * 64 * 4

var folder: String
var icons := {}
var pid := 0


func _init() -> void:
	if OS.has_feature("editor"):
		folder = ProjectSettings.globalize_path("res://".path_join("build/HeroLab-683d"))
	else:
		folder = OS.get_executable_path().get_base_dir()
	_load_icons()


func _load_icons() -> void:
	var path := folder.path_join("icons.bin")
	if not FileAccess.file_exists(path): return
	var stream := FileAccess.open(path, FileAccess.READ)
	if stream == null or stream.get_length() != 4 + 217 * (4 + ICON_BYTES): return
	if stream.get_buffer(4).get_string_from_ascii() != "D1I1": return
	for i in 217:
		var key := stream.get_buffer(4).get_string_from_ascii()
		var pixels := stream.get_buffer(ICON_BYTES)
		var bitmap := Image.create_from_data(64, 64, false, Image.FORMAT_RGBA8, pixels)
		icons[key] = ImageTexture.create_from_image(bitmap)


func available() -> bool:
	return OS.get_name() == "Windows" and FileAccess.file_exists(folder.path_join("Reference.exe"))


func running() -> bool:
	return pid > 0 and OS.is_process_running(pid)


func launch_field(f, dry_run := false) -> String:
	if not Book.HEROES.has(f.target_code) or f.distance not in [200,450,700]: return "请重新选择靶子和站距"
	var options := PackedStringArray(["--target="+f.target_code,"--gap="+str(f.distance)])
	if f.scepter: options.append("--staff")
	var extra_items := PackedStringArray()
	for slot in f.hero.get("items", []):
		if slot.id != "scepter" and extra_items.size() < 5:
			extra_items.append(slot.id)
	if not extra_items.is_empty():
		options.append("--items=" + ",".join(extra_items))
	for field in ["pack","immune","counter","night"]:
		if f.get(field): options.append("--"+field)
	if f.code=="Nfir": options.append("--souls="+str(f.state.souls))
	if f.manual:
		var points := PackedStringArray()
		for value in f.ranks+[f.bonus]: points.append(str(value))
		options.append("--skills="+",".join(points))
	return launch(f.code,f.level,f.manual,dry_run,options)


func launch(code: String, level: int, manual: bool, dry_run := false, options := PackedStringArray()) -> String:
	if not Book.HEROES.has(code) or level < 1 or level > 25: return "英雄或等级无效"
	if not available(): return "未安装本机对照工具，可继续在训练场练习"
	if running(): return "请先退出上一次的 Warcraft III 单人练习"
	var args := PackedStringArray([code, str(level)])
	if dry_run: args.append("--build-only")
	if manual: args.append("--manual")
	args.append_array(options)
	var output := []
	var status := OS.execute(folder.path_join("Reference.exe"), args, output, true)
	var result := "".join(output).strip_edges()
	if status != 0:
		if "already running" in result: return "请先退出正在运行的 Warcraft III"
		if "Unrecognized map" in result: return "练习地图已被修改，未覆盖原文件"
		return "本机原图启动失败，请检查地图和客户端路径"
	if not dry_run:
		pid = result.to_int()
		if pid <= 0: return "没有收到客户端进程编号"
	return ""
