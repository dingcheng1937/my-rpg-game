extends "res://prototypes/enemies/hud.gd"
## The inherited skill bar and objective read the same combat state as the lab.
## No lesson tab or reset action is exposed in an expedition.

const Road = preload("res://prototypes/expedition/field.gd")
const Stage = Road.Stage
const PARTY := Rect2(302, 18, 506, 54)
const SPEED := Rect2(822, 18, 109, 54)
const ARCHER := Rect2(943, 18, 145, 54)
const BRIEF := [
	"三人已全选    右键点敌人集火    红线出现时按 E，再左键点敌群",
	"先解决游弓手    按 Q 后左键出钩，或用 E 同时打断三人",
	"两翼包抄    用黑洞拦住一侧，派剑士追击游弓手",
	"北侧有援军    留好飞钩或黑洞，先击败游弓手"
]


func covers(p: Vector2) -> bool:
	for area in [TITLE, PARTY, SPEED, ARCHER, SOUND, RESET, BAR, FOOTER]:
		if area.has_point(p): return true
	return game.run.field.flank_remaining() > 0 and OBJECTIVE.has_point(p)


func button_at(p: Vector2) -> String:
	if RESET.has_point(p): return "pause"
	if SPEED.has_point(p): return "speed"
	if ALL.has_point(p): return "all"
	if ARCHER.has_point(p): return "weapon"
	if SOUND.has_point(p): return "sound"
	for i in KEYS.size():
		if _slot(i).has_point(p): return KEYS[i]
	return ""


func _top(b: Arena, _hover: String) -> void:
	var field: Road = game.run.field
	_panel(TITLE)
	_text("第 %d 战" % (game.run.logbook.size() + 1), Vector2(42, 51), 16, GOLD, true)
	_text(Road.STAGES[field.stage], Vector2(121, 53), 22, LIGHT, true)
	_panel(PARTY)
	for i in 3:
		var u := field.units[i]
		var x := PARTY.position.x + 14 + 164 * i
		var tint := MINT if u.hp > u.max_hp * 0.35 else Color("ff947a")
		if i in game.selected: draw_rect(Rect2(x - 4, 25, 156, 39), Color("284e50"))
		_text(["1 弓手", "2 剑士", "3 剑士"][i], Vector2(x + 3, 45), 15, LIGHT, true)
		_center("%d / %d" % [u.hp, u.max_hp] if u.hp > 0 else "倒下", x + 62, 45, 90, 14, tint)
		draw_rect(Rect2(x + 3, 53, 141, 5), INK)
		draw_rect(Rect2(x + 3, 53, 141 * u.hp / float(u.max_hp), 5), tint)
	for area in [SPEED, ARCHER, SOUND, RESET]:
		_panel(area)
		if area.has_point(game.pointer): draw_rect(area.grow(-6), Color("365154"))
	_center("V  半速" if game.slow else "V  常速", SPEED.position.x, 51, SPEED.size.x, 16, GOLD if game.slow else LIGHT)
	_center("Tab  选弓手", ARCHER.position.x, 51, ARCHER.size.x, 16, LIGHT)
	_center("静音" if game.muted else "音效", SOUND.position.x, 51, SOUND.size.x, 14, MUTED if game.muted else MINT)
	_center("P  暂停", RESET.position.x, 51, RESET.size.x, 16, LIGHT)


func _advice(b: Arena) -> String:
	if not b.started: return BRIEF[game.run.field.stage]
	return ""


func _stats(b: Arena) -> void:
	var field: Road = game.run.field
	var defeated := 0
	for i in range(b.party, b.units.size()):
		if b.units[i].hp <= 0: defeated += 1
	_center("击败敌军", 942, 580, 114, 15, MUTED)
	_center("%d / %d" % [defeated, field.total_enemies], 942, 611, 114, 21, GOLD)
	draw_line(Vector2(1062, 566), Vector2(1062, 613), Color("446160"))
	_center("本场用时", 1068, 580, 120, 15, MUTED)
	_center("%.1f 秒" % b.elapsed, 1068, 611, 120, 19, LIGHT)


func _draw() -> void:
	if not game: return
	if game.arena.result != "":
		_top(game.arena, "")
		draw_rect(Rect2(486, 395, 308, 65), Color(INK, 0.95))
		var won: bool = game.arena.result == "won"
		_center("战斗胜利" if won else "全队阵亡", 486, 438, 308, 26, GOLD if won else Color("ff947a"))
		return
	super._draw()


func _objective(field: Field) -> void:
	if field.flank_remaining() > 0: super._objective(field)


func _guide(b: Arena, hover: String) -> void:
	if hover in ["speed", "pause", "all"]:
		hint({"speed": "按 V 切换常速与半速", "pause": "暂停并查看强化、操作与战术",
				"all": "Ctrl + A    全选存活队员"}[hover], 0.1)
	# Leave the northern charger's tell clear of the casting hint.
	if game.run.field.stage == Stage.ELITE: draw_set_transform(Vector2(0, -12))
	super._guide(b, hover)
	draw_set_transform(Vector2.ZERO)
	if not game.run.boons.is_empty():
		var names := PackedStringArray()
		for id in game.run.boons: names.append(Road.BOONS[id][0])
		var label := "强化    " + "   ·   ".join(names)
		var w := _bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 32
		draw_rect(Rect2(1260 - w, 84, w, 34), Color(INK, 0.93))
		_center(label, 1260 - w, 107, w, 15, GOLD)
