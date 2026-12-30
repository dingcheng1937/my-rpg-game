extends "res://scenes/rpg/party_hud.gd"
## Selection and pending orders stay visible while the battle clock is frozen.

const PAUSE := Rect2(850, 616, 246, 47)
const COMMANDS := {
	"move": "移动", "attack": "集火", "attack_move": "攻移", "cast": "施法",
	"stop": "停止", "stance": "警戒", "guard": "警戒", "potion": "用药",
	"ability": "技能", "item_0": "装备X", "item_1": "装备C",
}


func action_at(p: Vector2) -> Array:
	if not game.paused and game.battle.phase == "fight":
		if PAUSE.has_point(p): return ["tactical_pause"]
		var keys := _group_keys()
		for slot in keys.size():
			if _group_box(slot).has_point(p): return ["group", keys[slot]]
	return super(p)


func _group_keys() -> Array:
	var keys: Array = game.groups.keys()
	keys.sort()
	return keys


func _group_box(slot: int) -> Rect2:
	return Rect2(152 + 34 * slot, 78, 30, 30)


func _status(u: Dictionary) -> String:
	if u.hp <= 0: return super(u)
	var plans: Array = game.plans_for(u.party_index)
	if plans.is_empty():
		if u.get("guarding",false) and u.stun <= 0: return "驻防"
		if u.order == "idle" and u.stun <= 0 and not u.stopped and u.target_id <= 0:
			return "警戒"
		return super(u)
	var count := "" if plans.size() == 1 else "+%d" % (plans.size() - 1)
	if plans.size() > 100: count = "…"
	return "待%s%s" % [COMMANDS[plans[0].action], count]


func _portrait_role(u: Dictionary, active: bool) -> String:
	if active: return "主控"
	return "同选" if u.party_index in game.selected else "未选"


func _portrait(u: Dictionary, box: Rect2, active: bool, compact: bool) -> void:
	super(u, box, active, compact)
	if u.hp <= 0: return
	if not active and u.party_index in game.selected:
		draw_rect(Rect2(box.position + Vector2(5, 0), Vector2(box.size.x - 10, 3)), MINT)
		_gem(Vector2(box.get_center().x, box.position.y), 5, MINT)
	if not game.plans_for(u.party_index).is_empty():
		_gem(Vector2(box.end.x - 11, box.position.y + 11), 5, GOLD)


func _actions(b) -> void:
	var h: Dictionary = b.hero
	var q: Dictionary = b.abilities()[0]
	_tile(SKILL, q.icon, "Q", q.name, h.cd[0], game.aim_slot == 0)
	_tile(POTION, HEALTH, "Z", "药剂 ×%d" % h.potions, h.potion_left)
	_tile(STANCE, HOLD, "H", "原地警戒", 0.0, h.order == "idle" and not h.stopped)
	var frozen: bool = game.tactical_pause
	var fill := Color("493e29") if frozen else Color("214c48")
	var accent := GOLD if frozen or _hover(PAUSE) else MINT
	_plate(PAUSE, fill.lightened(0.10) if _hover(PAUSE) else fill, accent)
	if frozen:
		draw_colored_polygon(PackedVector2Array([
			Vector2(874, 631), Vector2(888, 639), Vector2(874, 647)]), GOLD)
	else:
		for x in [874, 882]: draw_rect(Rect2(x, 631, 5, 16), accent)
	_label("继续战斗" if frozen else "战术暂停", 973, 639, 18, IVORY, true)
	_plate(Rect2(1047, 625, 29, 29), INK, accent)
	_label("P", 1062, 639, 15, accent, true)
	_button(FOCUS, "回到主控  ·  空格")


func _selection_info(b) -> String:
	var keys := _group_keys()
	var width := 214 if keys.is_empty() else 138 + 34 * keys.size()
	_plate(Rect2(16, 74, width, 38), Color("08151ddb"), RIM)
	_label("已选 %d 人" % game.selected.size(), 60, 93, 15, MINT, true)
	draw_rect(Rect2(104, 86, 1, 14), RIM)
	if keys.is_empty():
		_label("Ctrl + 数字编队", 166, 93, 14, IVORY)
		return ""
	_label("编队", 128, 93, 14, IVORY)
	var hint := ""
	for slot in keys.size():
		var box := _group_box(slot)
		var members: Array = game.groups[keys[slot]]
		var match_selection: bool = members.size() == game.selected.size() and members.all(func(i): return i in game.selected)
		var over := _hover(box)
		_plate(box, Color("3b382c") if match_selection else WASH, GOLD if match_selection or over else RIM)
		_label(str(keys[slot]), box.get_center().x, 93, 16, GOLD if match_selection else IVORY, true)
		if over:
			var names := PackedStringArray()
			for i in members: names.append("%d %s" % [i + 1, b.party[i].name])
			hint = "选择编队 %d    ·    %s" % [keys[slot], "    ".join(names)]
	return hint


func _route_hint(_b) -> String:
	return ""


func _prompt(b) -> void:
	var hint := _selection_info(b)
	if game.tactical_pause:
		_plate(Rect2(504, 77, 272, 38), Color("231e16f2"), GOLD)
		_label("战术暂停   ·   按 P 执行指令", 640, 96, 17, GOLD, true)
	if _hover(MAP): hint = "左键查看位置    右键移动选中的英雄"
	elif _hover(STANCE): hint = "选中的英雄原地警戒，自动攻击射程内的目标"
	elif _hover(PAUSE): hint = "恢复后各自执行指令" if game.tactical_pause else "暂停战斗，安排每位英雄的下一步行动"
	elif hint.is_empty() and not _route_hint(b).is_empty(): hint = _route_hint(b)
	else:
		for u in b.party:
			if not _hover(_member(u.party_index, b.party.size())): continue
			var plans: Array = game.plans_for(u.party_index)
			if plans.is_empty(): break
			var labels := PackedStringArray()
			for i in mini(6, plans.size()):
				labels.append(COMMANDS[plans[i].action])
			if plans.size() > 6: labels.append("…")
			hint = "%s   ·   待执行    %s" % [u.name, "  →  ".join(labels)]
			break
	if hint.is_empty():
		super(b)
		return
	var width := _plain.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 40
	_plate(Rect2(640 - floorf(width / 2), 557, width, 37), Color("08151df2"), BRASS)
	_label(hint, 640, 575, 16, IVORY)


func _help() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("020c17b8"))
	_plate(Rect2(240, 72, 800, 506), SLATE, BRASS, 8)
	_label("小队指挥", 640, 110, 25, GOLD, true)
	var rows := [
		["左键  /  Ctrl + A", "点选或框选，按住 Shift 增减成员。Ctrl + A 全选。"],
		["Ctrl + 数字  /  数字", "保存编队。按数字键或点左上角编队编号选队。"],
		["右键  /  A", "右键点地移动，点敌集火。按 A 向光标位置攻击移动。"],
		["S  /  H", "S 停下并停止攻击。H 原地警戒，自动攻击射程内的目标。"],
		["Tab  /  Q  /  Z", "Tab 切换金色标记的主控英雄，仅主控施放技能或喝药。"],
		["瞄准技能", "左键确认，右键或切人取消。确认后切人，技能仍由原英雄施放。"],
		["P  战术暂停", "暂停时可以移镜、选人和下令。再按 P 恢复，英雄各自行动。"],
		["Shift + 指令", "追加后续动作。直接下令会替换该英雄原有的计划。"],
		["中键拖动  /  空格", "拖动视角，空格回到主控。小地图左键查看，右键移动队伍。"],
		["F1 – F5  /  R  /  M", "换场、重开或开关音效。按 ＋ 或 － 调整人数并重开。"],
	]
	if game.battle.mode == "journey":
		rows.append(["G  /  B  /  E  /  F", "G 查看目标，B 查看篝火。E 分配锁子甲，F 全员到火旁后休整。"])
	var spacing := 31 if rows.size() > 10 else 34
	for i in rows.size():
		var y := 155 + i * spacing
		draw_rect(Rect2(266, y - 17, 748, 1), WASH)
		_label(rows[i][0], 364, y, 15, MINT, true)
		_label(rows[i][1], 730, y, 15, IVORY)
	_button(RESUME, "返回战场    Esc", true, true)


func _result_summary(b, survivors: int) -> String:
	return "存活 %d / %d 人      战斗用时 %s" % [survivors, b.party.size(), _time(b)]
