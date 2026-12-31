extends RefCounted
## The first four slots are abilities, the next six are equipment. Number-row
## groups, hero keys and battlefield commands must work in either layout.
const GRID := [KEY_Q,KEY_W,KEY_E,KEY_R,KEY_Z,KEY_X,KEY_C,KEY_V,KEY_N,KEY_M]
const CLASSIC := [KEY_Q,KEY_W,KEY_E,KEY_R,KEY_KP_7,KEY_KP_8,KEY_KP_4,KEY_KP_5,KEY_KP_1,KEY_KP_2]
const COMMANDS := [KEY_A,KEY_H,KEY_S,KEY_P,KEY_B,KEY_F,KEY_G,KEY_K,KEY_L,KEY_D,KEY_T,KEY_J]
const STANDARD_BUTTON := Rect2(300,195,318,44)
const CLASSIC_BUTTON := Rect2(631,195,350,44)
const EDGE := Rect2(304,447,234,42)
const SLOWER := Rect2(585,447,60,42)
const FASTER := Rect2(921,447,60,42)
const BACK := Rect2(513,554,254,46)
var codes := GRID.duplicate()
var capture := -1
var message := ""
var pan_speed := 850
var edge_enabled := true


static func allowed(code: int) -> bool:
	return (code>=KEY_A and code<=KEY_Z and code not in COMMANDS) or (code>=KEY_KP_0 and code<=KEY_KP_9)


static func short_name(code: int) -> String:
	if code>=KEY_KP_0 and code<=KEY_KP_9: return "N%d" % (code-KEY_KP_0)
	return OS.get_keycode_string(code)


func label(slot: int) -> String:
	return short_name(codes[slot])


func names(start: int, count: int) -> Array:
	var result := []
	for i in range(start,start+count): result.append(label(i))
	return result


func restore(saved) -> void:
	if not saved is Array or saved.size()!=GRID.size(): return
	var valid := []
	for code in saved:
		if not code is int or not allowed(code) or code in valid: return
		valid.append(code)
	codes = valid


func bind(code: Key) -> bool:
	if capture<0 or capture>=codes.size(): return false
	if not allowed(code):
		message = "该键用于战场指令或系统操作，请换一个字母或小键盘数字"
		return false
	var old := codes.find(code)
	if old>=0 and old!=capture:
		message = "快捷键已占用，请先更换原来的槽位"
		return false
	codes[capture] = code
	capture = -1
	message = ""
	return true


func preset(classic: bool) -> void:
	codes = CLASSIC.duplicate() if classic else GRID.duplicate()
	capture = -1
	message = ""


func _button(i: int) -> Rect2:
	return Rect2(310+i*168,271,156,52) if i<4 else Rect2(310+(i-4)*112,357,101,52)


func action_at(p: Vector2) -> Array:
	if STANDARD_BUTTON.has_point(p): return ["preset",false]
	if CLASSIC_BUTTON.has_point(p): return ["preset",true]
	if BACK.has_point(p): return ["back"]
	if EDGE.has_point(p): return ["edge"]
	if SLOWER.has_point(p): return ["speed",-150]
	if FASTER.has_point(p): return ["speed",150]
	for i in codes.size():
		if _button(i).has_point(p): return ["capture",i]
	return []


func draw(ui) -> void:
	ui._frame(Rect2(172,77,936,563))
	ui._heading("键位与镜头","点选一个槽位，再按字母或小键盘数字。N7 代表小键盘 7。",121)
	ui._button(STANDARD_BUTTON,"默认    Q W E R  ·  字母道具",true,codes==GRID)
	ui._button(CLASSIC_BUTTON,"经典    Q W E R  ·  小键盘道具",true,codes==CLASSIC)
	ui._label("技能",241,296,18,ui.MAGIC,true)
	ui._label("道具",241,383,18,ui.GOLD,true)
	for i in codes.size():
		var name := "按键…" if capture==i else label(i)
		var slot := i+1 if i<4 else i-3
		ui._button(_button(i),"%d   %s" % [slot,name],true,i==capture)
	ui._button(EDGE,"边缘推屏    开" if edge_enabled else "边缘推屏    关",true,edge_enabled)
	ui._button(SLOWER,"−",edge_enabled and pan_speed>400)
	ui._button(FASTER,"+",edge_enabled and pan_speed<1600)
	ui._label("推屏速度    %d 像素 / 秒" % pan_speed,783,467,16,ui.MIST)
	var hint := "数字编队、英雄键和战场指令保留。设置会自动保存。"
	if capture>=0: hint = "等待新按键    ·    Esc 取消"
	ui._label(hint if message.is_empty() else message,640,520,16,ui.MIST if message.is_empty() else ui.RED)
	ui._primary(BACK,"返回    Esc")
