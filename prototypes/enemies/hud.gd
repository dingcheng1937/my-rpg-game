extends "res://prototypes/skills/hud.gd"

const Field = preload("res://prototypes/enemies/encounter.gd")
const OBJECTIVE := Rect2(20, 84, 267, 82)
const REPORT := Rect2(238, 442, 804, 90)
const RETRY := Rect2(REPORT.position + Vector2(674, 22), Vector2(108, 46))
const INTRO := [
	"右键点冲锋兵开战    红线出现后，向侧面移动或闪烁",
	"右键点游弓手开战    走出橙圈，或趁拉弓时出钩",
	"两名冲锋兵掩护游弓手    用 E 打断蓄力，指挥剑士切入后排",
	"右键点冲锋兵开战    按 1、2、3 分别指挥队员"
]


func _init() -> void:
	_tabs = ["直线冲锋", "定点箭雨", "混编小队", "隘口夹击"]


func covers(p: Vector2) -> bool:
	if game.arena.lesson == Field.Lesson.PINCER:
		if game.arena.result == "" and OBJECTIVE.has_point(p): return true
		if game.arena.result != "" and REPORT.has_point(p): return true
	return super.covers(p)


func button_at(p: Vector2) -> String:
	if game.arena.lesson == Field.Lesson.PINCER and game.arena.result != "" and RETRY.has_point(p):
		return "reset"
	return super.button_at(p)


func _top(b: Arena, hover: String) -> void:
	_header(b, hover, "攻防试炼", (b as Field).lesson)


func _guide(b: Arena, hover: String) -> void:
	var field := b as Field
	if field.lesson == Field.Lesson.PINCER:
		if field.result != "":
			_report(field)
			return
		_objective(field)
	super._guide(b, hover)


func _objective(field: Field) -> void:
	var defeated := 0
	for i in range(field.party, field.units.size()):
		if field.units[i].hp <= 0: defeated += 1
	var left := field.flank_remaining()
	var tint := GOLD if left > 1 else Color("ff947a")
	_panel(OBJECTIVE)
	_text("击败敌军", Vector2(40, 114), 16, LIGHT, true)
	_center("%d / %d" % [defeated, 1 + Field.NORTH.size()], 185, 114, 86, 18, MINT)
	if left > 0:
		_text("北侧来敌" if field.started else "开战后北侧来敌", Vector2(40, 143), 15, tint, true)
		_center("%.1f 秒" % (ceilf(left * 10) / 10), 185, 143, 86, 17, tint)
		draw_rect(Rect2(40, 151, 227, 4), INK)
		draw_rect(Rect2(40, 151, 227 * left / Field.FLANK_AT, 4), tint)
	else:
		_text("战斗用时", Vector2(40, 146), 15, MUTED)
		_center("%.1f 秒" % field.elapsed, 185, 146, 86, 17, LIGHT)


func _report(field: Field) -> void:
	var squad := field.squad_status()
	var won := field.result == "won"
	var y := REPORT.position.y
	_panel(REPORT)
	_center("隘口夹击", 248, y + 31, 138, 15, MUTED)
	_center("胜利" if won else "落败", 248, y + 67, 138, 26, MINT if won else Color("ff947a"))
	var values := ["%.2f 秒" % field.elapsed, "%d / %d" % [squad.alive, field.party],
			"%d / %d" % [squad.hp, squad.max_hp]]
	for i in values.size():
		var x := 392 + 168 * i
		draw_line(Vector2(x, y + 21), Vector2(x, y + 69), Color("496562"))
		_center(["战斗用时", "小队存活", "全队剩余生命"][i], x, y + 31, 168, 15, MUTED)
		_center(values[i], x, y + 65, 168, 22, LIGHT)
	draw_rect(RETRY, LIGHT if RETRY.has_point(game.pointer) else GOLD)
	_center("R  再战", RETRY.position.x, RETRY.position.y + 29, RETRY.size.x, 17, INK)


func _stats(b: Arena) -> void:
	var field := b as Field
	var values := [field.dodges, field.interrupts, field.strikes]
	for i in 3:
		var x := 951 + i * 80
		if i: draw_line(Vector2(x, 567), Vector2(x, 613), Color("446160"))
		_center(["避开", "打断", "中招"][i], x, 580, 80, 15, MUTED)
		_center(str(values[i]), x, 611, 80, 21, [MINT, GOLD, Color("ff947a")][i])


func _advice(b: Arena) -> String:
	var field := b as Field
	if not field.started: return INTRO[field.lesson]
	if field.lesson in [Field.Lesson.MIXED, Field.Lesson.PINCER]: return ""
	if not field.volley.is_empty(): return "箭已离弦    离开橙圈"
	var foe := field.units[1]
	if foe.tell > 0:
		return "箭雨蓄力    离开橙圈，或用 Q / E 打断" if foe.bow else "冲锋蓄力    侧移避开红线，或用 Q / E 打断"
	if foe.rushing: return "冲锋中    向侧面闪烁"
	return ""
