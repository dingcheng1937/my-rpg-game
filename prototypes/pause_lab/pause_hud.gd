extends "res://scenes/rpg/survival/dialogs.gd"
## Pause Lab HUD: keeps the complete real survival HUD + adds a top interactive
## lab strip to toggle Pause rules (2A/2B potions, 3A/3B re-pause CD, unit collision)
## and inject stun/damage/helix tests live without restarting!

const LAB_Y := 116.0
const LAB_H := 30.0
var _lab_buttons: Array[Dictionary] = []


func _build_lab_rects() -> Array[Dictionary]:
	var g = game
	var b = g.battle
	var ord = b.command_queue
	var instant_pot: bool = ord.instant_potion_on_pause
	var repause_cd: bool = g.repause_cd_enabled
	var no_col: bool = b.disable_unit_collision
	return [
		{"r": Rect2(14, LAB_Y, 198, LAB_H), "act": ["lab_potion_mode"], "on": not instant_pot,
			"text": "药剂: 2B 暂停直效" if instant_pot else "药剂: 2A 预回复预览", "col": MINT if not instant_pot else GOLD},
		{"r": Rect2(218, LAB_Y, 202, LAB_H), "act": ["lab_repause_mode"], "on": repause_cd,
			"text": "再停: 3A 交战1s冷却" if repause_cd else "再停: 3B 自由无限制", "col": GOLD if repause_cd else MINT},
		{"r": Rect2(426, LAB_Y, 152, LAB_H), "act": ["lab_collision"], "on": no_col,
			"text": "碰撞: 无单位推挤" if no_col else "碰撞: 原版推挤", "col": MINT if no_col else RED},
		{"r": Rect2(588, LAB_Y, 118, LAB_H), "act": ["lab_stun_f1"], "on": false, "text": "晕 F1 1.5s", "col": GOLD},
		{"r": Rect2(712, LAB_Y, 112, LAB_H), "act": ["lab_half_hp"], "on": false, "text": "全队扣半血", "col": RED},
		{"r": Rect2(830, LAB_Y, 128, LAB_H), "act": ["lab_helix"], "on": false, "text": "演反击螺旋", "col": Color("ff6557")},
		{"r": Rect2(964, LAB_Y, 108, LAB_H), "act": ["lab_reset"], "on": false, "text": "重置演示场", "col": IVORY},
	]


func action_at(p: Vector2) -> Array:
	if game.panel.is_empty() and not game.gear.visible:
		for btn in _lab_buttons:
			if btn.r.has_point(p):
				return btn.act
	return super(p)


func battle_overlays() -> Array[Rect2]:
	var boxes := super()
	if game.panel.is_empty() and not game.gear.visible:
		boxes.append(Rect2(12, LAB_Y - 2, 1066, LAB_H + 4))
	return boxes


func _draw() -> void:
	super()
	if game == null or game.battle == null:
		return
	if not game.panel.is_empty() or game.gear.visible:
		return
	var b = game.battle
	# Draw 3A re-pause cooldown fill bar on top-right PAUSE_RECT when cooling down
	if game.repause_cd_enabled and game.repause_cd_left > 0.0 and not game.tactical_pause:
		var frac: float = clampf(game.repause_cd_left / game.REPAUSE_COOLDOWN, 0.0, 1.0)
		draw_rect(Rect2(PAUSE_RECT.position + Vector2(2, 2), Vector2((PAUSE_RECT.size.x - 4) * (1.0 - frac), PAUSE_RECT.size.y - 4)), Color("385950cc"))
		_label("冷却 %.1fs" % game.repause_cd_left, PAUSE_RECT.get_center().x, PAUSE_RECT.get_center().y, 14, GOLD, true)

	# Draw 2A potion pre-heal preview badge cleanly in bottom-right of portrait card
	var ord = b.command_queue
	if ord.has_method("queued_potion"):
		for h in b.party:
			var pot: String = ord.queued_potion(h.party_index)
			if pot.is_empty() or h.hp <= 0:
				continue
			var card := _member(h.party_index, b.party.size())
			var badge := Rect2(card.end.x - 54, card.end.y - 21, 50, 17)
			var col := Color("6bff9c") if pot == "potion" else Color("7bc8ff")
			draw_rect(badge, INK)
			draw_rect(badge, col, false, 1.4)
			_label("待饮血" if pot == "potion" else "待饮蓝", badge.get_center().x, badge.get_center().y, 11, col, true)

	# Draw Pause Lab live toggle strip
	_lab_buttons = _build_lab_rects()
	for btn in _lab_buttons:
		var r: Rect2 = btn.r
		var over := r.has_point(game.cursor)
		var bg := Color("244a44ee") if btn.on else Color("10222aee")
		if over:
			bg = bg.lightened(0.14)
		_plate(r, bg, btn.col if btn.on or over else RIM)
		_label(btn.text, r.get_center().x, r.get_center().y, 13, IVORY if btn.on or over else btn.col, true)
