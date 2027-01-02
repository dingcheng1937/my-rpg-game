extends "res://scenes/rpg/survival/field.gd"
## Enhanced field renderer for Pause Lab:
## - Smaller, crisp 48px heroes with 4-stage windup animations (dota_anim.gd)
## - Full 30-skill RogueVFX (Counter Helix spinning slash, Cull, Gush, Arc, Static Field, etc.)
## - Rich tactical-pause previews (queued AoE circles, walk-to-range hints, stun-wait tags, potion preview)

const Anim = preload("res://prototypes/scale_lab/dota_anim.gd")
const PauseVFX = preload("res://prototypes/pause_lab/pause_vfx.gd")
const RBook = preload("res://scenes/rpg/survival/rogue_book.gd")

var vfx := PauseVFX.new()


func bind(battle) -> void:
	vfx.clear()
	super(battle)


func advance(dt: float) -> void:
	super(dt)
	if b != null:
		vfx.advance(b.clock)


func _on_cue(kind: String, pos: Vector2, to: Vector2, value: float) -> void:
	if vfx.on_cue(b, kind, pos, to, value):
		return
	# Suppress generic "earth" flare for skills that already have bespoke PauseVFX
	if kind == "earth" and not b.cue_actor.is_empty():
		var act: int = b.cue_actor.get("released_action", -1)
		if act in [RBook.HELIX, RBook.CALL, RBook.VACUUM, RBook.POLARITY, RBook.STORM]:
			return
	super(kind, pos, to, value)


func _character(s: Dictionary) -> void:
	var is_rogue_hero: bool = s.get("hero_id", "") in RBook.CODES or s.get("camp_hero", false)
	if is_rogue_hero:
		var p: Vector2 = _ground_pos(s).round()
		var code: String = s.get("camp_code", s.get("hero_id", ""))
		var sz := 48.0 if s.id <= 0 else 46.0
		var cast_t := -1.0
		if s.cast != "" and s.cast_time > 0.0:
			cast_t = clampf(1.0 - s.cast_left / s.cast_time, 0.0, 1.0)
		var swing_val: float = clampf(_poses.get(s.id, {}).get("swing", 0.0) / 0.23, 0.0, 1.0)
		var melee: bool = s.build.melee if s.has("build") else (code in ["Opgh", "U00K", "Ewar", "Ofar"])
		var accent := Color("ff6557") if code == "Opgh" else (Color("ffcf60") if code == "Usyl" else Color("ff9447"))
		Anim.draw_hero_animated(
			self, code, p, s.dir, sz, b.clock, s.moving,
			s.windup, swing_val, cast_t, s.stun, s.flash, melee, accent, s.id * 1.37
		)
		return
	super(s)


func _loot_body(source: Dictionary) -> Rect2:
	# Proportional to 48px heroes (instead of oversized 64px chests)
	var size := 28.0 if source.has("piece") else (44.0 if source.boss else 36.0)
	return Rect2(source.pos - Vector2(size * 0.5, size - 4), Vector2.ONE * size)


func _orders() -> void:
	super()
	vfx.draw_ground(self)
	_draw_pause_order_previews()


func _draw() -> void:
	super()
	if b != null:
		vfx.draw_over(self)


func _draw_pause_order_previews() -> void:
	var game = get_parent()
	if b == null or game == null:
		return
	var orders = b.command_queue
	for h: Dictionary in b.command_units():
		if h.hp <= 0:
			continue
		var idx: int = h.party_index
		# Show queued preview potion badge in 2A mode
		if orders.has_method("queued_potion"):
			var pot: String = orders.queued_potion(idx)
			if not pot.is_empty():
				var p_col := Color("6bff9c") if pot == "potion" else Color("7bc8ff")
				var tag := "+血药待饮" if pot == "potion" else "+蓝药待饮"
				var bp: Vector2 = h.pos + Vector2(0, -68)
				if _view.has_point(bp):
					draw_rect(Rect2(bp - Vector2(36, 10), Vector2(72, 20)), Color(DARK, 0.92))
					draw_rect(Rect2(bp - Vector2(36, 10), Vector2(72, 20)), p_col, false, 1.4)
					_text(bp, tag, p_col, 12)
		var plans: Array = game.plans_for(idx)
		if plans.is_empty():
			continue
		var from_p: Vector2 = h.pos
		var step_no := 0
		for order: Dictionary in plans:
			step_no += 1
			var act: String = order.action
			var dest: Vector2 = order.point
			if order.target > 0:
				var foe: Dictionary = b.enemy(order.target)
				if not foe.is_empty():
					dest = foe.pos
			elif order.target <= 0 and act.begins_with("skill_") and not h.get("temporary", false):
				var slot := int(act.get_slice("_", 1))
				if slot >= 0 and slot < 4 and h.build.slots[slot] >= 0:
					var row: Dictionary = h.build.skill_rows[h.build.slots[slot]]
					if row.target in ["ally", "unit"] and b.members.has(order.target):
						dest = b.members[order.target].pos
			var radius := 0.0
			var reach := 0.0
			var label := ""
			var tint := SELECTED
			if act == "cast" or act.begins_with("skill_"):
				var slot := 0 if act == "cast" else int(act.get_slice("_", 1))
				if not h.get("temporary", false) and slot >= 0 and slot < 4 and h.build.slots[slot] >= 0:
					var a = b.actors[idx]
					var sid: int = h.build.slots[slot]
					var row: Dictionary = h.build.skill_rows[sid]
					radius = a.radius(slot)
					reach = a.reach(slot)
					label = row.name
					if row.target == "self":
						dest = from_p
					elif sid == RBook.BLINK:
						dest = from_p.move_toward(dest, reach)
						tint = Color("ce9cff")
			elif act.begins_with("item_"):
				var slot := int(act.get_slice("_", 1))
				if not h.get("temporary", false) and slot >= 0 and slot < 6 and h.build.gear[slot] >= 0:
					var item_id: int = h.build.gear[slot]
					label = b.Items.title(item_id)
					reach = b.Items.Effects.reach(item_id)
					tint = AQUA
					if b.Items.target(item_id) == "self":
						dest = from_p
						if item_id in [78, 83, 107, 158, 171, 179]:
							radius = 260.0
			elif act in ["pickup", "collect"]:
				label = "拾取/开箱"
				tint = GOLD
			elif act.begins_with("give_") or act.begins_with("drop_"):
				label = "交接物品" if act.begins_with("give_") else "放下物品"
				tint = GOLD
			elif act.begins_with("swap_"):
				label = "换格"
				tint = GOLD
			else:
				if act in ["move", "attack_move", "attack"]:
					from_p = dest
				continue

			# Draw AoE preview circle & walk-to-range indicator!
			if radius > 0.0 and _view.grow(radius).has_point(dest):
				draw_circle(dest, radius, Color(tint, 0.13))
				draw_circle(dest, radius, Color(tint, 0.85), false, 2.0)
			var need_walk := reach > 0.0 and from_p.distance_to(dest) > reach + 2.0
			if need_walk:
				var stop_p := dest.move_toward(from_p, reach)
				draw_dashed_line(from_p, stop_p, Color(GOLD, 0.85), 2.0, 6.0)
				_ring(stop_p, 10.0, GOLD)
			var prefix := "F%d·#%d " % [idx + 1, step_no]
			var note := label
			if need_walk:
				note += " (需走近)"
			if h.stun > 0.0 and step_no == 1:
				note += " [解控后执行]"
			if _view.has_point(dest) and not label.is_empty():
				var tag_p := dest + Vector2(0, -34 - (step_no - 1) * 18)
				var w := _font.get_string_size(prefix + note, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14
				var box := Rect2(tag_p - Vector2(w * 0.5, 10), Vector2(w, 20))
				draw_rect(box, Color(DARK, 0.92))
				draw_rect(box, tint, false, 1.3)
				_text(tag_p, prefix + note, tint, 12)
			if act == "skill_1" and not h.get("temporary", false) and h.build.slots[1] == RBook.BLINK:
				from_p = dest
