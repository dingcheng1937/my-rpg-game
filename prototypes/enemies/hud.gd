extends "res://prototypes/skills/hud.gd"

const Field = preload("res://prototypes/enemies/encounter.gd")
const INTRO := [
	"右键点冲锋兵开战    红线出现后，向侧面移动或闪烁",
	"右键点游弓手开战    走出橙圈，或趁拉弓时出钩",
	"两名冲锋兵掩护游弓手    用 E 打断蓄力，指挥剑士切入后排"
]


func _top(b: Arena, hover: String) -> void:
	_header(b, hover, "攻防试炼", ["直线冲锋", "定点箭雨", "混编小队"], (b as Field).lesson)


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
	if field.lesson == Field.Lesson.MIXED: return ""
	if not field.volley.is_empty(): return "箭已离弦    离开橙圈"
	var foe := field.units[1]
	if foe.tell > 0:
		return "箭雨蓄力    离开橙圈，或用 Q / E 打断" if foe.bow else "冲锋蓄力    侧移避开红线，或用 Q / E 打断"
	if foe.rushing: return "冲锋中    向侧面闪烁"
	return ""
