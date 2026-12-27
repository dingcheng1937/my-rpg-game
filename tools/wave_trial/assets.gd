extends RefCounted
## 扫描与校验共用同一套布局。只检查源文件，不依赖编辑器的导入缓存。
const HERO_DIR := "Sprites/Actor/Characters/"
const GRID_DIR := "Sprites/Actor/Monsters/"
const BOSS_DIR := "Sprites/Actor/Boss/"
const ICON_DIR := "Sprites/Ui/Skill Icon/"
const SOUND_DIR := "Audio/Sounds/"
const HERO := {
	"idle": ["SeparateAnim/Idle.png", 64, 16],
	"walk": ["SeparateAnim/Walk.png", 64, 64],
	"attack": ["SeparateAnim/Attack.png", 64, 16],
	"face": ["Faceset.png", 0, 0],
}
const BOSS := {
	"idle": ["Idle.png", 576, 48], "walk": ["Walk.png", 576, 48],
	"charge_left": ["ChargeLeft.png", 288, 96], "charge_right": ["ChargeRight.png", 288, 96],
	"attack_left": ["AttackLeft.png", 384, 96], "attack_right": ["AttackRight.png", 384, 96],
}

var _sizes := {}
var _entries := {}


# Windows 文件系统通常忽略大小写，打进 PCK 后路径必须完全一致。
func exists(path: String) -> bool:
	if path.contains("\\") or path.contains(":") or path.contains("\"") or path.contains("'"):
		return false
	var folder := "res://"
	for part in path.split("/"):
		if part.is_empty() or part in [".", ".."]:
			return false
		if not _entries.has(folder):
			_entries[folder] = DirAccess.get_directories_at(folder) + DirAccess.get_files_at(folder)
		if part not in _entries[folder]:
			return false
		folder = folder.path_join(part)
	return FileAccess.file_exists(folder)


func size(path: String) -> Vector2i:
	if not _sizes.has(path):
		var image := Image.new()
		var ok := exists(path) and image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://" + path)) == OK
		_sizes[path] = image.get_size() if ok else Vector2i.ZERO
	return _sizes[path]


func describe(path: String, mode: String) -> Dictionary:
	var result := {"tex": {}, "sizes": [], "problems": []}
	var layout: Dictionary
	match mode:
		"hero": layout = HERO
		"boss": layout = BOSS
		"grid": layout = {"grid": ["", 64, 0]}
		"icon": layout = {"icon": ["", 24, 24]}
		_: return {"tex": {}, "sizes": [], "problems": ["未知布局 " + mode]}
	for key in layout:
		var fmt: Array = layout[key]
		var file := path if fmt[0] == "" else path.path_join(fmt[0])
		var dims := size(file)
		result.sizes.append("%s=%d×%d" % [key, dims.x, dims.y])
		if dims == Vector2i.ZERO:
			result.problems.append("找不到或无法读取 %s，请核对路径和大小写" % file)
		elif mode == "grid" and (dims.x != 64 or dims.y % 16 != 0):
			result.problems.append("%s 应为 64×(16 的正整数倍)" % file)
		elif fmt[2] > 0 and dims != Vector2i(fmt[1], fmt[2]):
			result.problems.append("%s 应为 %d×%d，实际 %d×%d" % [file, fmt[1], fmt[2], dims.x, dims.y])
		# 仅工具内部的 StringName 会被渲染为 preload。普通 CSV 文本始终作为字符串转义。
		result.tex[key] = StringName("res://" + file)
	return result
