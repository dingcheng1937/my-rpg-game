extends "res://prototypes/enemies/effects.gd"

const Boon = preload("res://prototypes/expedition/field.gd").Boon


func boon_effect(id: int, at: Vector2, amount: int) -> void:
	var tint := AMBER
	var text := ""
	match id:
		Boon.CHAIN: text = "束缚 3 秒"
		Boon.GUARD:
			tint = MINT
			text = "抵挡 %d" % amount
		Boon.SPRING, Boon.FEAST:
			tint = MINT
			text = "+%d" % amount
		Boon.NOVA:
			tint = PURPLE
			text = "星陨"
		Boon.SALVO: text = "连珠"
		Boon.AMBUSH: text = "破阵"
	_effect("burst", at, tint, 0.26)
	_effect("text", at, tint, 0.72, text)


func _fighter(u: Dictionary, active: bool, hover: bool, targeted: bool) -> void:
	super._fighter(u, active, hover, targeted)
	if u.hp <= 0: return
	if u.get("guard", false):
		var p: Vector2 = u.pos.round() + Vector2(-21, -9)
		var shield := PackedVector2Array([p + Vector2(-6, -7), p + Vector2(6, -7),
			p + Vector2(6, 2), p + Vector2(0, 7), p + Vector2(-6, 2)])
		draw_colored_polygon(shield, MINT)
		draw_polyline(shield + PackedVector2Array([shield[0]]), INK, 2)
	elif u.get("bound_until", 0.0) > game.arena.elapsed:
		_ring(u.pos, 30.0, AMBER, 2.0)
