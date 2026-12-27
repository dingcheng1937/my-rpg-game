extends SceneTree
## 错误注入只写入当前进程独有的测试目录，正式 CSV 和生成物只读。
const Gen = preload("res://tools/wave_trial/gen_data.gd")
const Schema = preload("res://tools/wave_trial/schema.gd")
const CSV = preload("res://tools/wave_trial/csv_table.gd")
var folder := "res://.godot/wave-trial-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var output := folder.path_join("wave_data.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	await preload("res://tools/wave_trial/headless.gd").silence(self)
	if _run() != true: _check(false, "测试未正常结束")
	for name in Schema.TABLES:
		DirAccess.remove_absolute(folder.path_join(name + ".csv"))
	DirAccess.remove_absolute(output)
	DirAccess.remove_absolute(folder)
	print("Generator: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		failures += 1


func _run() -> bool:
	if DirAccess.make_dir_recursive_absolute(folder) != OK: return false
	for name in Schema.TABLES:
		var path: String = name + ".csv"
		if DirAccess.copy_absolute(Gen.SOURCE.path_join(path), folder.path_join(path)) != OK: return false
	_check(not Gen.generate(folder, output, true, false) and not FileAccess.file_exists(output), "--check 不创建文件")
	_check(Gen.generate(folder, output, false, false), "从副本生成")
	var baseline := FileAccess.get_file_as_bytes(output)
	_check(baseline == FileAccess.get_file_as_bytes(Gen.OUTPUT), "稳定输出与正式生成物一致")
	_check(Gen.generate(folder, output, true, false), "--check 接受新鲜产物")
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string("手工改动")
	file.close()
	_check(not Gen.generate(folder, output, true, false) and FileAccess.get_file_as_string(output) == "手工改动", "拒绝手改且不覆盖")
	_check(Gen.generate(folder, output, false, false) and FileAccess.get_file_as_bytes(output) == baseline, "可恢复过期产物")
	var records := CSV.parse("# 备注 \"\n字段,文本\nfoo,\"含,逗号\"\"引号\n跨行\"\nbar,末行")
	_check(records.size() == 4 and records[2].cells[1] == "含,逗号\"引号\n跨行" and records[3].line == 5, "引号、注释、跨行与物理行号")
	for bad in [
		["heroes", "skills", "bad|bad|bad|bad"], ["heroes", "skill_levels", "99999|1|1|1"],
		["heroes", "sprite_dir", "Sprites/Actor/Characters/Child"], ["heroes", "hp", "NaN"],
		["skills", "behavior", "typo"], ["skills", "params", "bad=1"], ["skills", "cd", "a|b"],
		["skills", "icon", "Spell/DoesNotExist"], ["skills", "sfx", "Bad/Sound"], ["skills", "desc", "错误的 {pwer}"],
		["enemies", "sprite", "Sprites/Actor/Monsters/Mouse/Faceset.png"], ["enemies", "attack", "bad"],
		["waves", "enemies", "missing_mob"], ["waves", "index", "0"], ["items", "price", "-1"],
		["items", "mods", "hp=10;hp=12"], ["boons", "triggers", "invalid=50"],
	]:
		var name: String = bad[0]
		var col: String = bad[1]
		var path := folder.path_join(name + ".csv")
		var table := CSV.read_table(Gen.SOURCE.path_join(name + ".csv"))
		if col not in table.header: table.header.append(col)
		table.rows[0][col] = bad[2]
		_write(path, table)
		var schema := Schema.new()
		var data := schema.read(folder)
		var marker := "%s.csv:2:%d [%s]" % [name, table.header.find(col) + 1, col]
		_check(data.is_empty() and "\n".join(schema.errors).contains(marker), "中文报错包含 " + marker)
		_check(not Gen.generate(folder, output, false, false) and FileAccess.get_file_as_bytes(output) == baseline, "校验失败保留产物 " + col)
		if DirAccess.copy_absolute(Gen.SOURCE.path_join(name + ".csv"), path) != OK: return false
	var heroes := folder.path_join("heroes.csv")
	for invalid in ["id,_line\nbad,abc", "id,id\nbad,abc", "id,name\nbad,\"未闭合", "id,name\nbad,\"多余\"字"]:
		file = FileAccess.open(heroes, FileAccess.WRITE)
		file.store_string(invalid)
		file.close()
		_check(not Gen.generate(folder, output, false, false) and FileAccess.get_file_as_bytes(output) == baseline, "错误表头或引号不写入")
	file = FileAccess.open(heroes, FileAccess.WRITE)
	file.store_buffer(PackedByteArray([0x69, 0x64, 0, 0x0a]))
	file.close()
	_check(CSV.read_table(heroes).error.contains("UTF-8"), "错误编码提示")
	file = FileAccess.open(heroes, FileAccess.WRITE)
	var csv_text := FileAccess.get_file_as_string(Gen.SOURCE.path_join("heroes.csv")).trim_prefix("\uFEFF")
	file.store_string("# 注释中可以有 \" 符号\r\n\r\n" + csv_text.replace("\r\n", "\n").replace("\n", "\r\n"))
	file.close()
	_check(Gen.generate(folder, output, true, false), "无 BOM、CRLF 和注释不改变产物")
	var hero_table := CSV.read_table(Gen.SOURCE.path_join("heroes.csv"))
	hero_table.header.reverse()
	_write(folder.path_join("heroes.csv"), hero_table)
	_check(Gen.generate(folder, output, true, false), "按表头名读取，调整列顺序不影响输出")
	return true


func _write(path: String, table: Dictionary) -> void:
	var rows := []
	for r in table.rows:
		var row := []
		for col in table.header: row.append(r.get(col, ""))
		rows.append(row)
	_check(CSV.write_table(path, table.header, rows) == OK, "写测试副本 " + path)
