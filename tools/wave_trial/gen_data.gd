extends SceneTree
## --headless --script res://tools/wave_trial/gen_data.gd [-- --check]
const Schema = preload("res://tools/wave_trial/schema.gd")
const SOURCE := "res://design/wave_trial"
const OUTPUT := "res://scenes/wave_trial/wave_data.gd"


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	await process_frame
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args != PackedStringArray(["--check"]):
		printerr("用法：gen_data.gd [-- --check]")
		quit(2)
		return
	quit(0 if generate(SOURCE, OUTPUT, "--check" in args) else 1)


static func generate(folder: String, output: String, check: bool, report := true) -> bool:
	var schema := Schema.new()
	var data := schema.read(folder)
	if data.is_empty():
		if report:
			for error in schema.errors: printerr(error)
			printerr("校验失败，共 %d 处错误。未修改生成物。" % schema.errors.size())
		return false
	var code := render(data)
	if code.is_empty(): return false
	var bytes := code.to_utf8_buffer()
	var same := FileAccess.file_exists(output) and FileAccess.get_file_as_bytes(output) == bytes
	if check and not same:
		if report: printerr("wave_data.gd 与设计表不一致，请运行 tools/wave_trial/build_data.ps1 重新生成。")
		return false
	if not same:
		# 校验生成代码本身和所有 preload，避免写入无法运行的文件。
		var script := GDScript.new()
		script.source_code = code
		if script.reload() != OK:
			printerr("生成代码未通过加载检查，请确认资源已导入。未修改生成物。")
			return false
		var temp := output + ".%d.tmp" % OS.get_process_id()
		var file := FileAccess.open(temp, FileAccess.WRITE)
		if not file or not file.store_buffer(bytes):
			printerr("无法写入临时文件 " + temp)
			return false
		file.close()
		if FileAccess.get_file_as_bytes(temp) != bytes or DirAccess.rename_absolute(temp, output) != OK:
			printerr("无法完整写入或替换 " + output)
			return false
	if report:
		print("%s wave_data.gd  ·  %d 名英雄，%d 个技能，%d 种敌人，%d 波，%d 件装备，%d 项强化" % [
			"已核对" if same else "已生成", data.HEROES.size(), data.SKILLS.size(), data.ENEMIES.size(),
			data.WAVES.size(), data.ITEMS.size(), data.BOONS.size()])
	return true


static func render(data: Dictionary) -> String:
	var lines := PackedStringArray([
		"# 自动生成，勿手改。来源 design/wave_trial/*.csv  生成器 tools/wave_trial/gen_data.gd",
		"extends RefCounted",
	])
	for section in data:
		var value: Variant = data[section]
		lines.append("")
		if value is Array:
			lines.append("const %s := [" % section)
			for row in value: lines.append("\t" + _literal(row) + ",")
			lines.append("]")
		else:
			lines.append("const %s := {" % section)
			var keys: Array = value.keys()
			keys.sort()
			for id in keys:
				lines.append("\t%s: %s," % [_literal(id), _literal(value[id])])
			lines.append("}")
	return "\n".join(lines) + "\n"


static func _literal(value: Variant) -> String:
	match typeof(value):
		TYPE_STRING_NAME:
			return "preload(%s)" % JSON.stringify(String(value))
		TYPE_STRING:
			return JSON.stringify(value)
		TYPE_DICTIONARY:
			var fields := PackedStringArray()
			var keys: Array = value.keys()
			keys.sort()
			for key in keys:
				fields.append(JSON.stringify(String(key)) + ": " + _literal(value[key]))
			return "{" + ", ".join(fields) + "}"
		TYPE_ARRAY:
			var items := PackedStringArray()
			for item in value: items.append(_literal(item))
			return "[" + ", ".join(items) + "]"
		TYPE_FLOAT:
			return JSON.stringify(value, "", false, true)
		_:
			return var_to_str(value)
