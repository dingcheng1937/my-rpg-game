extends RefCounted
## CSV 读取与单元格解析（工具链专用，不参与打包）。
## - 支持 UTF-8 BOM、CRLF、双引号转义、"#" 开头的注释行、空行。
## - 多等级数值用 "|" 分隔；附加参数用 "键=值;键=值"，值内也可以写 "|" 列表。

## 读取一张表。返回 {"header": PackedStringArray, "rows": [{"_line": int, 列名: 原始文本}], "error": String}
static func read_table(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"header": PackedStringArray(), "rows": [], "error": "无法打开文件（%s）" % error_string(FileAccess.get_open_error())}
	var bytes := file.get_buffer(file.get_length())
	file.close()
	if bytes.slice(0, 3) == PackedByteArray([0xef, 0xbb, 0xbf]):
		bytes = bytes.slice(3)
	var text := bytes.get_string_from_utf8()
	if text.to_utf8_buffer() != bytes:
		return {"header": PackedStringArray(), "rows": [], "error": "文件编码有误，请另存为 CSV UTF-8（逗号分隔）"}
	text = text.replace("\r\n", "\n").replace("\r", "\n")
	var parse_errors: Array = []
	var records := parse(text, parse_errors)
	var header := PackedStringArray()
	var header_line := 1
	var rows: Array = []
	if not parse_errors.is_empty():
		return {"header": header, "rows": rows, "error": parse_errors[0].message, "line": parse_errors[0].line}
	for record: Dictionary in records:
		var cells: PackedStringArray = record.cells
		if cells.size() == 0 or (cells.size() == 1 and cells[0].strip_edges() == ""):
			continue
		if cells[0].strip_edges().begins_with("#"):
			continue
		if header.is_empty():
			header_line = record.line
			for c in cells:
				if c.strip_edges().begins_with("_"):
					return {"header": header, "rows": rows, "error": "表头不能使用保留列名 " + c, "line": header_line}
				header.append(c.strip_edges())
			continue
		var row := {"_line": record.line}
		for i in header.size():
			row[header[i]] = cells[i].strip_edges() if i < cells.size() else ""
		if cells.size() > header.size():
			for i in range(header.size(), cells.size()):
				if cells[i].strip_edges() != "":
					row["_extra"] = true
		rows.append(row)
	return {"header": header, "rows": rows, "error": "", "line": header_line}


## RFC 4180 风格解析，返回 [{"line": 起始行号(1 起), "cells": PackedStringArray}]
static func parse(text: String, errors: Array = []) -> Array:
	var out: Array = []
	var cells := PackedStringArray()
	var cell := ""
	var quoted := false
	var closed := false
	var line := 1
	var start_line := 1
	var i := 0
	var n := text.length()
	while i < n:
		var ch := text[i]
		if not quoted and cells.is_empty() and cell.strip_edges().is_empty() and ch == "#":
			# 注释中的引号和逗号不参与解析。
			i = text.find("\n", i)
			if i == -1:
				break
			ch = "\n"
		if closed and ch not in [",", "\n", "\r", " ", "\t"]:
			errors.append({"line": line, "message": "结束引号后应为逗号或换行"})
			return []
		if quoted:
			if ch == "\"":
				if i + 1 < n and text[i + 1] == "\"":
					cell += "\""
					i += 1
				else:
					quoted = false
					closed = true
			else:
				if ch == "\n":
					line += 1
				cell += ch
		else:
			match ch:
				"\"":
					if not cell.strip_edges().is_empty():
						errors.append({"line": line, "message": "单元格中的引号应写成两个双引号"})
						return []
					quoted = true
				",":
					closed = false
					cells.append(cell)
					cell = ""
				"\r":
					pass
				"\n":
					closed = false
					cells.append(cell)
					out.append({"line": start_line, "cells": cells})
					cells = PackedStringArray()
					cell = ""
					line += 1
					start_line = line
				_:
					cell += ch
		i += 1
	if quoted:
		errors.append({"line": start_line, "message": "双引号未闭合"})
		return []
	if cell != "" or cells.size() > 0 or closed:
		cells.append(cell)
		out.append({"line": start_line, "cells": cells})
	return out


## "a|b|c" -> ["a","b","c"]；空串 -> []
static func split_list(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	if text.strip_edges() == "":
		return out
	for part in text.split("|"):
		out.append(part.strip_edges())
	return out


## "k=v;k2=v2|v3" -> {"k": "v", "k2": "v2|v3"}（保持书写顺序）。格式错误时返回 {"_error": 说明}
static func split_kv(text: String) -> Dictionary:
	var out := {}
	if text.strip_edges() == "":
		return out
	for part in text.split(";"):
		var piece := part.strip_edges()
		if piece == "":
			continue
		var eq := piece.find("=")
		if eq <= 0:
			return {"_error": "参数“%s”缺少“键=值”格式" % piece}
		var key := piece.substr(0, eq).strip_edges()
		if key.is_empty() or key.begins_with("_"):
			return {"_error": "无效的参数键“%s”" % key}
		if out.has(key):
			return {"_error": "参数键“%s”重复" % key}
		out[key] = piece.substr(eq + 1).strip_edges()
	return out


static func is_number(text: String) -> bool:
	return text.is_valid_float() and is_finite(text.to_float())


## 写出 UTF-8 BOM CSV（供资产目录扫描使用）。
static func write_table(path: String, header: PackedStringArray, rows: Array) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var lines := PackedStringArray([_join(header)])
	for row in rows:
		lines.append(_join(PackedStringArray(row)))
	var ok := file.store_string("\uFEFF" + "\n".join(lines) + "\n")
	file.close()
	return OK if ok else ERR_FILE_CANT_WRITE


static func _join(cells: PackedStringArray) -> String:
	var parts := PackedStringArray()
	for c in cells:
		var s := str(c)
		if s.contains(",") or s.contains("\"") or s.contains("\n"):
			s = "\"" + s.replace("\"", "\"\"") + "\""
		parts.append(s)
	return ",".join(parts)
